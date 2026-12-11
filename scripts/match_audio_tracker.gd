extends RefCounted
## Per-match snapshot audio history. Reads authority snapshots; never mutates them.
## The controller supplies spatial context, visibility and the existing mixer.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const SFX = preload("res://scripts/match_sfx.gd")

var sound_elapsed: float = -1.0
var mining_points := PackedVector2Array()
var mining_snapshot_ms: int = -100000
var weapon_stamps: Dictionary = {}
var resource_pickup_counts: Dictionary = {}
var sound_destruction_sequence: int = 0
var sound_objectives: Dictionary = {}
var sound_hulls: Dictionary = {}
var sound_structures: Dictionary = {}
var known_queue_jobs: Dictionary = {}
var upgrade_audio_initialized: bool = false
var known_research_completed: Array = []
var known_construction_completions: Dictionary = {}
var last_upgrade_elapsed: float = -1.0

func sync_upgrade_audio(state: Dictionary, local_player: int, sound_mixer: Node, introduce_ship: Callable = Callable(), announce_completion: Callable = Callable()) -> void:
	var active: Dictionary = {}
	var structures: Dictionary = {}
	var added: bool = false
	var complete: bool = false
	for system_index in range(state["planets"].size()):
		var system: Dictionary = state["planets"][system_index]
		if int(system["owner"]) != local_player:
			continue
		for job in system["queue"]:
			active[int(job["id"])] = true
		for site_id in system.get("station_sites", []):
			active[int(site_id)] = true
		var level: int = int(system.get("warehouse_level", 0)) + int(system.get("habitation_level", 0)) + int(system.get("orbital_housing", 0)) + system.get("pds", {}).size()
		for yard in system.get("yards", []):
			level += int(yard["level"])
		for resource in ECONOMY.RESOURCES:
			level += int(system.get("levels", {}).get(resource, 0)) + int(system.get("buildings", {}).get(resource, 0))
		level += int(bool(system.get("station", {}).get("reinforced_plating", false))) + int(bool(system.get("station", {}).get("laser_matrix", false)))
		structures[system_index] = level
		if level > int(sound_structures.get(system_index, -1)):
			complete = true
	var hulls: Dictionary = {}
	var placed: bool = false
	var ship_ready: bool = false
	var commissioned: Array[Dictionary] = []
	for ship in state["ships"]:
		if int(ship["owner"]) == local_player:
			var id: int = int(ship["id"])
			hulls[id] = true
			if not sound_hulls.has(id):
				if ECONOMY.is_static_structure(ship):
					placed = placed or not ECONOMY.static_complete(ship)
				else:
					ship_ready = true
					if float(ship.get("commissioned_at", -INF)) + ECONOMY.EPS >= last_upgrade_elapsed:
						commissioned.append(ship)
	var completed: Array = ECONOMY.research_state_for(state, local_player).get("completed", [])
	var construction: Dictionary = state.get("construction_completions", {}).get(local_player, {})
	if upgrade_audio_initialized:
		for id in active:
			if not known_queue_jobs.has(id):
				added = true
				break
		for project in completed:
			if not known_research_completed.has(project):
				sound_mixer.play_cue("objective_complete")
				break
		if added:
			sound_mixer.play_cue("queueAdd")
		if placed:
			sound_mixer.play_cue("place")
		if complete:
			sound_mixer.play_cue("complete")
		if ship_ready:
			sound_mixer.play_cue("ship_ready")
		if announce_completion.is_valid():
			var cues: Array[String] = []
			for cue in construction:
				if int(construction[cue]) > int(known_construction_completions.get(cue, 0)):
					cues.append(cue)
			if not cues.is_empty():
				announce_completion.call(cues)
		if not commissioned.is_empty() and introduce_ship.is_valid():
			introduce_ship.call(commissioned)
	known_research_completed = completed.duplicate()
	known_construction_completions = construction.duplicate()
	known_queue_jobs = active
	sound_hulls = hulls
	sound_structures = structures
	last_upgrade_elapsed = float(state["elapsed"])
	upgrade_audio_initialized = true

# Compare each emitter's own shot timestamp, not a strict global elapsed
# cutoff: a blaster can fire exactly at the start of the next substep.
# Record hidden and initial shots too, to prevent replay when revealed.
static func new_weapon_shot(stamp: float, previous: float, previous_elapsed: float) -> bool:
	return stamp >= 0.0 and stamp > previous + ECONOMY.EPS and stamp + ECONOMY.EPS >= previous_elapsed

func _weapon_edge(key: String, stamp: float, observed: Dictionary, initial: bool) -> bool:
	if stamp < 0.0:
		return false
	observed[key] = stamp
	return not initial and new_weapon_shot(stamp, float(weapon_stamps.get(key, -1.0)), sound_elapsed)

static func mining_beam_active(ship: Dictionary) -> bool:
	return bool(ship.get("mining_active", false)) and ship.get("mining_mode", "") == "mining" and not ECONOMY.salvage_active(ship) and not bool(ship.get("holding", false)) and ship.has("mining_rock")

# Ship size follows the authoritative hull class. Fixed infrastructure
# uses a sound tier appropriate to its physical scale.
static func explosion_cue(kind: String) -> String:
	match kind:
		"probe": return "explosion_tiny"
		"wall_node": return "explosion_small"
		"wall_segment", "resource_depot", "defense_cannon", "pds": return "explosion_medium"
		"station", "shipyard", "pirate_base", "warp_gate": return "explosion_large"
	if ECONOMY.SHIP_KINDS.has(kind):
		return ["explosion_ship", "explosion_medium", "explosion_large"][clampi(ECONOMY.ship_size(kind) - 1, 0, 2)]
	return "explosion_small"

func sync_world_audio(state: Dictionary, local_player: int, center: Vector2, radius: float, zoom_level: float, ship_visible: Callable, sound_mixer: Node) -> void:
	var now: float = float(state["elapsed"])
	var initial: bool = sound_elapsed < 0.0
	var advanced: bool = not initial and now > sound_elapsed
	# Replicated success counter, not pile disappearance (which may be expiry).
	# Baseline on initial snapshots and record only locally owned hulls.
	var pickups: Dictionary = {}
	for ship in state["ships"]:
		if int(ship["owner"]) != local_player:
			continue
		var id: int = int(ship["id"])
		var count: int = int(ship.get("resource_pickup_count", 0))
		if not initial and count > int(resource_pickup_counts.get(id, 0)):
			var point: Vector2 = ship["position"]
			sound_mixer.offer("resource_pickup", _sound_gain(point, center, radius, zoom_level), point)
		if count > 0:
			pickups[id] = count
	resource_pickup_counts = pickups
	for event in state.get("ship_destructions", []):
		var sequence: int = int(event["sequence"])
		if sequence <= sound_destruction_sequence:
			continue
		sound_destruction_sequence = sequence
		if not initial:
			var gain: float = SFX.explosion_spatial_gain((event["position"] as Vector2).distance_to(center), radius, zoom_level)
			sound_mixer.offer(explosion_cue(str(event["kind"])), gain, event["position"])
	var notices: Dictionary = {}
	var reward_cue: String = ""
	for event in state.get("objective_events", []):
		var key: String = "%s:%s:%s" % [event["player"], event.get("objective", event.get("reward", "")), event["elapsed"]]
		notices[key] = true
		if not sound_objectives.has(key):
			var cue: String = SFX.objective_cue(event, local_player)
			reward_cue = SFX.stronger_objective_cue(reward_cue, cue)
	# A busy snapshot plays its most significant new reward once. Existing
	# notices and the initial snapshot must never replay a fanfare.
	if not reward_cue.is_empty() and not initial:
		sound_mixer.play_cue(reward_cue)
	sound_objectives = notices
	# Cache visible active emitters once per snapshot, not once per frame.
	mining_points.clear()
	mining_snapshot_ms = Time.get_ticks_msec()
	if int(state.get("time_speed", 1)) > 0 and state.get("match_result", {}).is_empty():
		for ship in state["ships"]:
			if mining_beam_active(ship) and ship_visible.call(state, ship):
				mining_points.append(ship["position"])
	if advanced or initial:
		var observed: Dictionary = {}
		# Timestamp edges, not visual-frame repeats. A sampled volley can
		# represent several actual shots between network snapshots.
		for ship in state["ships"]:
			var key: String = "h:%d:" % int(ship["id"])
			var laser: bool = _weapon_edge(key + "laser", float(ship.get("laser_until", -1.0)) - 0.2, observed, initial)
			var yard_laser: bool = _weapon_edge(key + "yard", float(ship.get("yard_laser_until", -1.0)) - 0.2, observed, initial)
			var cannon: bool = _weapon_edge(key + "cannon", float(ship.get("cannon_until", -1.0)) - 0.3, observed, initial)
			laser = laser or yard_laser or cannon
			var blaster: bool = _weapon_edge(key + "blaster", float(ship.get("blaster_fired", -1.0)), observed, initial)
			var missile: bool = _weapon_edge(key + "missile", float(ship.get("missile_until", -1.0)) - 0.65, observed, initial)
			var repair: bool = not initial and ship.has("repair_target")
			var tractor: bool = not initial and bool(ship.get("tractor_active", false))
			if not (laser or blaster or missile or repair or tractor) or not ship_visible.call(state, ship):
				continue
			var gain: float = _sound_gain(ship["position"], center, radius, zoom_level)
			var weapon_gain: float = SFX.weapon_spatial_gain((ship["position"] as Vector2).distance_to(center), radius, zoom_level)
			if laser:
				sound_mixer.offer("laser", weapon_gain, ship["position"])
			if blaster:
				sound_mixer.offer("blaster", weapon_gain, ship["position"])
			if missile:
				sound_mixer.offer("missile", weapon_gain, ship["position"])
			if repair:
				sound_mixer.offer("repair", gain, ship["position"])
			if tractor:
				sound_mixer.offer("tractor", gain, ship["position"])
		for index in range(state["planets"].size()):
			var system: Dictionary = state["planets"][index]
			var firing: bool = false
			var weapons: Array = system.get("station", {}).get("weapons", [])
			for slot in range(weapons.size()):
				if _weapon_edge("s:%d:%d" % [index, slot], float(weapons[slot].get("laser_until", -1.0)) - 0.2, observed, initial):
					firing = true
			for slot in system.get("pds", {}):
				var battery: Dictionary = system["pds"][slot]
				if _weapon_edge("p:%d:%d" % [index, int(slot)], float(battery.get("laser_until", -1.0)) - 0.2, observed, initial):
					firing = true
			if firing and ECONOMY.discovered(state, local_player, "planets", index):
				var point: Vector2 = ECONOMY.station_position(state, index, now)
				sound_mixer.offer("laser", SFX.weapon_spatial_gain(point.distance_to(center), radius, zoom_level), point)
		weapon_stamps = observed
	sound_elapsed = now
	sound_mixer.flush()

func sync_mining_view(center: Vector2, pixels_per_world_unit: float, sound_mixer: Node) -> void:
	var gain: float = 0.0
	var strongest: Variant = null
	if pixels_per_world_unit > SFX.MINING_MIN_PROJECTION and Time.get_ticks_msec() - mining_snapshot_ms <= 2500:
		for point in mining_points:
			var candidate: float = SFX.mining_spatial_gain(point.distance_to(center), pixels_per_world_unit)
			if candidate > gain:
				gain = candidate
				strongest = point
	sound_mixer.set_mining_gain(gain, strongest)

func _sound_gain(point: Vector2, center: Vector2, radius: float, zoom_level: float) -> float:
	return SFX.spatial_gain(point.distance_to(center), radius, zoom_level)
