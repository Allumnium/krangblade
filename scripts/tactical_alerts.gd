extends RefCounted
## Client-only alert detection and cooldowns. No authority mutations.
## Presentation owns hit rectangles, drawing, and camera navigation.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const LIFETIME_MS: int = 10000
const REPEAT_MS: int = 15000
const ENGAGEMENT_QUIET_MS: int = 30000

# Read-only to the presentation layer; this tracker owns all alert mutations.
var alerts: Dictionary = {}
var voice_event: Callable
var _durability: Dictionary = {}
var _last_attack_damage: Dictionary = {}
var _attack_notified: Dictionary = {}
var _last_damage_sequence: int = 0
var _rogue_notice_total: int = 0
var _initialized: bool = false
var _selected_ids: Array = []

func reset() -> void:
	alerts.clear()
	_durability.clear()
	_last_attack_damage.clear()
	_attack_notified.clear()
	_last_damage_sequence = 0
	_rogue_notice_total = 0
	_initialized = false

func sync(state: Dictionary, player: int, now: int, off_camera: Callable, ship_kind_name: Callable, play_cue: Callable, selected_ids: Array = []) -> void:
	_selected_ids = selected_ids
	for key in alerts.keys():
		if now - int(alerts[key]["born"]) >= REPEAT_MS:
			alerts.erase(key)
	for id in _last_attack_damage.keys():
		if now - int(_last_attack_damage[id]) >= ENGAGEMENT_QUIET_MS:
			_last_attack_damage.erase(id)
			_attack_notified.erase(id)
	_sync_rogue(state, player, now, ship_kind_name, play_cue)
	_sync_damage_and_wages(state, player, now, off_camera, ship_kind_name, play_cue)

func _post(key: String, message: String, point: Vector2, now: int, play_cue: Callable, target_id: int = -1) -> void:
	var previous: Dictionary = alerts.get(key, {})
	if not previous.is_empty() and now - int(previous["born"]) < REPEAT_MS:
		if now - int(previous["born"]) < LIFETIME_MS:
			previous["text"] = message
			previous["point"] = point
			previous["target"] = target_id
		return
	alerts[key] = {"text": message, "point": point, "born": now, "target": target_id}
	play_cue.call("warning")

func _sync_rogue(state: Dictionary, player: int, now: int, ship_kind_name: Callable, play_cue: Callable) -> void:
	var rogue_event: Dictionary = state.get("rogue_events", {}).get(player, {})
	var total: int = int(rogue_event.get("total", 0))
	if total > _rogue_notice_total:
		var count: int = total - _rogue_notice_total
		_rogue_notice_total = total
		var message: String = "%s went rogue due to unpaid wages!  ›" % ship_kind_name.call(str(rogue_event["kind"])) if count == 1 else "%d ships went rogue due to unpaid wages!  ›" % count
		# New batches must not be suppressed by the ordinary warning cooldown.
		alerts["rogue_defection"] = {"text": message, "point": rogue_event["position"], "born": now, "target": -1}
		play_cue.call("warning")
		if voice_event.is_valid():
			voice_event.call("rogue")

func _sync_damage_and_wages(state: Dictionary, player: int, now: int, off_camera: Callable, ship_kind_name: Callable, play_cue: Callable) -> void:
	var current: Dictionary = {}
	var team: int = ECONOMY._combat_group(state, player)
	var unpaid_count: int = 0
	var unpaid_example: Dictionary = {}
	for ship in state["ships"]:
		if int(ship["owner"]) == player and ship.has("unpaid_since"):
			unpaid_count += 1
			if unpaid_example.is_empty() or float(ship["unpaid_since"]) < float(unpaid_example["unpaid_since"]):
				unpaid_example = ship
		if ECONOMY._combat_group(state, int(ship["owner"])) != team:
			continue
		var id: int = int(ship["id"])
		var point: Vector2 = ship["position"]
		var health: Vector2 = Vector2(float(ship.get("hp", 0.0)), float(ship.get("shield", 0.0)))
		var previous: Vector2 = _durability.get(id, health)
		current[id] = health
		if _initialized and (health.x < previous.x - ECONOMY.EPS or health.y < previous.y - ECONOMY.EPS):
			_track_attack(id, "Unit under attack!  ›", point, now, off_camera, play_cue)
	# Stations and yards are not members of the hull roster.
	for index in range(state["planets"].size()):
		var system: Dictionary = state["planets"][index]
		if ECONOMY._combat_group(state, int(system["owner"])) != team:
			continue
		if ECONOMY.has_station(system):
			var id: int = ECONOMY.station_target_id(state, index)
			var station: Dictionary = system["station"]
			var point: Vector2 = ECONOMY.station_position(state, index, float(state["elapsed"]))
			_track_structure_damage(id, station, point, current, now, off_camera, play_cue)
		for slot in range(system["yards"].size()):
			var id: int = ECONOMY.shipyard_target_id(state, index, slot)
			var point: Vector2 = ECONOMY.shipyard_position(state, index, slot, float(state["elapsed"]))
			_track_structure_damage(id, system["yards"][slot], point, current, now, off_camera, play_cue)
	for event in state.get("ship_destructions", []):
		var sequence: int = int(event["sequence"])
		if sequence <= _last_damage_sequence:
			continue
		_last_damage_sequence = sequence
		if _selected_ids.has(int(event["ship"])):
			continue
		var point: Vector2 = event["position"]
		if _initialized and int(event["owner"]) == player:
			# A loss is distinct from an attack: always notify the owner, even on camera.
			var message: String = "%s destroyed!  ›" % ship_kind_name.call(str(event.get("kind", "ship")))
			_post("loss:%d" % sequence, message, point, now, play_cue)
			if voice_event.is_valid():
				var kind: String = str(event.get("kind", ""))
				voice_event.call("loss_" + kind if kind in ["ship", "fighter", "cruiser", "destroyer", "miner", "scout", "science_ship", "colony_ship", "railgun_ship"] else "loss")
		elif _initialized and ECONOMY._combat_group(state, int(event["owner"])) == team:
			_track_attack(int(event["ship"]), "Unit under attack!  ›", point, now, off_camera, play_cue, true)
	if unpaid_count > 0:
		if not alerts.has("unpaid_wages") and voice_event.is_valid():
			voice_event.call("unpaid")
		_post("unpaid_wages", "Insufficient GC: %d ship(s) unpaid  ›" % unpaid_count, unpaid_example["position"], now, play_cue, int(unpaid_example["id"]))
	else:
		alerts.erase("unpaid_wages")
	_durability = current
	_initialized = true

func _track_structure_damage(id: int, entity: Dictionary, point: Vector2, current: Dictionary, now: int, off_camera: Callable, play_cue: Callable) -> void:
	var health := Vector2(float(entity.get("hp", 0.0)), float(entity.get("shield", 0.0)))
	var previous: Vector2 = _durability.get(id, health)
	current[id] = health
	if _initialized and (health.x < previous.x - ECONOMY.EPS or health.y < previous.y - ECONOMY.EPS):
		_track_attack(id, "Structure under attack!  ›", point, now, off_camera, play_cue)

# Stable target identity survives movement between regional alert cells.
# Continuous damage renews the engagement even while the target is on camera.
func _track_attack(id: int, message: String, point: Vector2, now: int, off_camera: Callable, play_cue: Callable, destroyed: bool = false) -> void:
	if _selected_ids.has(id):
		return
	if not _last_attack_damage.has(id) and voice_event.is_valid():
		voice_event.call("structure_attack" if message.begins_with("Structure") else "attack")
	_last_attack_damage[id] = now
	if _attack_notified.has(id) or not off_camera.call(point):
		return
	_attack_notified[id] = true
	var cell := Vector2i(floori(point.x / 1500.0), floori(point.y / 1500.0))
	_post("attack:%s" % str(cell), message, point, now, play_cue, -1 if destroyed else id)
