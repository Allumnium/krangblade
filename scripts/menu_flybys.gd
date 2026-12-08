extends Control
## Title-screen-only flybys and lightweight combat. No live match state or input.
const HULL_ART = preload("res://scripts/hull_art.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const BATCHES = preload("res://scripts/world_render_batches.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const LOCOMOTION = preload("res://scripts/locomotion.gd")
const MIN_GAP := 4.0
const MAX_GAP := 20.0
const STANDOFF := 76.0
const COMBAT_SCALE := 0.29
const MAX_FIGHT_TIME := 18.0
const DEPART_SPEED := 225.0
const BURST_TIME := 0.42

enum Phase { GAP, PASS, APPROACH, SKIRMISH, DEPART }

class Fleet:
	var heading: Vector2
	var lead: Vector2
	var tint: Color
	var kinds: Array[String] = []
	var offsets := PackedVector2Array()
	var textures: Array[Texture2D] = []

	func point(slot: int, ship_scale: float) -> Vector2:
		var offset := offsets[slot] * ship_scale
		return lead + heading * offset.x + heading.orthogonal() * offset.y

class Combatant:
	var kind: String
	var side: int
	var tint: Color
	var texture: Texture2D
	var point: Vector2
	var heading: Vector2
	var velocity: Vector2
	var turn_speed := 0.0
	var hp: float
	var mount: Dictionary
	var blasters: int
	var profile: Dictionary
	var strafe: float
	var target: Combatant
	var target_point: Vector2
	var target_velocity: Vector2
	var cooldown: float
	var volley := 0
	var exit_heading: Vector2

class Shot:
	var kind: String
	var heading: Vector2
	var origin: Vector2
	var endpoint: Vector2
	var target: Combatant
	var tint: Color
	var damage: float
	var time_left := ECONOMY.BLASTER_TRAVEL

var mixer: SFX
var art := HULL_ART.new()
var batches := BATCHES.new()
var rng := RandomNumberGenerator.new()
var rotations: Array[String] = []
var fleets: Array[Fleet] = []
var combatants: Array[Combatant] = []
var shots: Array[Shot] = []
var bursts: Array[Vector3] = []
var phase := Phase.GAP
var gap_remaining: float
var phase_time := 0.0
var travel_time := 0.0
var clock := 0.0
var lane: Vector2
var ship_scale: float

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.randomize()
	gap_remaining = rng.randf_range(MIN_GAP, MAX_GAP)
	batches.build(self)
	art.configure_variants({"map": {"seed": rng.randi()}, "starting_empires": [1]}, 1)

func _process(delta: float) -> void:
	clock += delta
	if phase == Phase.GAP:
		gap_remaining -= delta
		if gap_remaining > 0.0:
			return
		_start_event(_next_event())
	phase_time += delta
	var bounds := Rect2(Vector2.ZERO, size)
	var audio_reach := maxf(1.0, size.length() * 0.57)
	if mixer.world_center != bounds.get_center() or mixer.world_radius != audio_reach:
		mixer.set_world_view(bounds.get_center(), audio_reach, 1.0, 1.0)
	_advance_effects(delta)
	match phase:
		Phase.PASS:
			_place_fleets()
			if phase_time >= travel_time:
				_finish_event()
		Phase.APPROACH:
			_place_fleets()
			if phase_time >= travel_time:
				_begin_skirmish()
		Phase.SKIRMISH:
			_advance_skirmish(delta, bounds)
		Phase.DEPART:
			_advance_departure(delta, bounds)
	_render(bounds, audio_reach)

func _finish_event() -> void:
	fleets.clear()
	combatants.clear()
	shots.clear()
	bursts.clear()
	phase = Phase.GAP
	gap_remaining = rng.randf_range(MIN_GAP, MAX_GAP)

func _next_event() -> String:
	if rotations.is_empty():
		rotations = ["patrol", "patrol", "patrol", "patrol", "patrol", "patrol",
			"pirates", "pirates", "pirates", "scout", "scout", "skirmish"]
		for i in range(rotations.size() - 1, 0, -1):
			var other := rng.randi_range(0, i)
			var value := rotations[i]
			rotations[i] = rotations[other]
			rotations[other] = value
	return rotations.pop_back()

func _start_event(event: String) -> void:
	var heading := Vector2.from_angle(rng.randf_range(0.0, TAU))
	ship_scale = clampf(minf(size.x, size.y) / 650.0, 0.7, 1.2)
	phase_time = 0.0
	gap_remaining = 0.0
	var anchor: Vector2
	var speed := rng.randf_range(155.0, 225.0)
	if event == "skirmish":
		phase = Phase.APPROACH
		lane = Vector2(rng.randf_range(0.73, 0.77), rng.randf_range(0.40, 0.61))
		anchor = size * lane
		fleets = [_make_fleet(heading, 1, rng.randi_range(3, 5), rng.randf() < 0.35),
			_make_fleet(-heading, ECONOMY.PIRATE_OWNER, rng.randi_range(2, 4))]
		var approach := maxf(anchor.distance_to(_offscreen(anchor, heading)),
			anchor.distance_to(_offscreen(anchor, -heading))) - STANDOFF * ship_scale
		travel_time = maxf(1.0, approach / speed)
		return
	phase = Phase.PASS
	lane = Vector2(rng.randf_range(0.32, 0.68), rng.randf_range(0.24, 0.79))
	anchor = size * lane
	var owner: int = ECONOMY.PIRATE_OWNER if event == "pirates" else 1
	var count := 1 if event == "scout" else rng.randi_range(2, 5 if event == "pirates" else 6)
	fleets = [_make_fleet(heading, owner, count, count == 1 or rng.randf() < 0.32)]
	travel_time = _offscreen(anchor, -heading).distance_to(_offscreen(anchor, heading)) / speed

func _make_fleet(heading: Vector2, owner: int, count: int, scout_lead: bool = false) -> Fleet:
	var fleet := Fleet.new()
	fleet.heading = heading
	var pirate := owner == ECONOMY.PIRATE_OWNER
	fleet.tint = Color("#d3a374") if pirate else Color("#7daac8")
	var spacing := rng.randf_range(0.84, 1.13)
	var echelon := rng.randf() < 0.25
	var side := -1.0 if rng.randf() < 0.5 else 1.0
	for slot in range(count):
		var rank := ceili(slot * 0.5)
		var offset := Vector2(-36.0 * rank, 32.0 * rank * side * (-1.0 if slot % 2 == 0 else 1.0))
		if echelon:
			offset = Vector2(-23.0, 19.0 * side) * slot
		var kind := "scout" if slot == 0 and scout_lead else "fighter"
		fleet.kinds.append(kind)
		fleet.offsets.append(offset * spacing)
		fleet.textures.append(art.hull_texture(kind, fleet.tint, true, owner))
	return fleet

func _offscreen(point: Vector2, direction: Vector2) -> Vector2:
	# Pad for the trailing slots and exhaust, not just the lead hull.
	var padded := Rect2(Vector2.ZERO, size).grow(200.0 * ship_scale)
	var x_edge := padded.end.x if direction.x > 0.0 else padded.position.x
	var y_edge := padded.end.y if direction.y > 0.0 else padded.position.y
	var x_distance := (x_edge - point.x) / direction.x if not is_zero_approx(direction.x) else INF
	var y_distance := (y_edge - point.y) / direction.y if not is_zero_approx(direction.y) else INF
	return point + direction * minf(x_distance, y_distance)

func _place_fleets() -> void:
	var anchor := size * lane
	var weight := clampf(phase_time / travel_time, 0.0, 1.0)
	for fleet in fleets:
		var heading := fleet.heading
		var meeting := anchor - heading * STANDOFF * ship_scale
		var destination := meeting if phase == Phase.APPROACH else _offscreen(anchor, heading)
		var progress := weight * (1.0 + weight * (1.0 - weight)) if phase == Phase.APPROACH else weight
		fleet.lead = _offscreen(anchor, -heading).lerp(destination, progress)

func _begin_skirmish() -> void:
	for side in range(fleets.size()):
		var fleet := fleets[side]
		for slot in range(fleet.kinds.size()):
			var ship := Combatant.new()
			ship.kind = fleet.kinds[slot]
			ship.side = side
			ship.tint = fleet.tint
			ship.texture = fleet.textures[slot]
			ship.point = fleet.point(slot, ship_scale)
			ship.heading = fleet.heading
			ship.exit_heading = fleet.heading
			ship.profile = ECONOMY.locomotion_profile(ship.kind)
			ship.velocity = fleet.heading * float(ship.profile["forward"]) * COMBAT_SCALE * ship_scale
			ship.hp = ECONOMY.ship_max_hp(ship.kind)
			ship.mount = ECONOMY.weapon_mounts(ship.kind)[0]
			ship.blasters = ECONOMY.blaster_count(ship.kind)
			ship.strafe = 0.0 if slot == 0 else (0.34 if slot % 2 == 0 else -0.34)
			ship.cooldown = rng.randf_range(0.05, 0.45)
			combatants.append(ship)
	fleets.clear()
	phase = Phase.SKIRMISH
	phase_time = 0.0

func _advance_skirmish(delta: float, bounds: Rect2) -> void:
	var sides := 0
	for ship in combatants:
		sides |= 1 << ship.side
	if sides != 3 or phase_time >= MAX_FIGHT_TIME:
		for ship in combatants:
			ship.target = null
		phase = Phase.DEPART
		return
	# Capture targeting and lead before updating any ship positions.
	for ship in combatants:
		var nearest: Combatant
		var best := INF
		for enemy in combatants:
			if enemy.side == ship.side:
				continue
			var distance := ship.point.distance_squared_to(enemy.point)
			if enemy == ship.target:
				distance *= 0.65
			if distance < best:
				best = distance
				nearest = enemy
		ship.target = nearest
		ship.target_point = nearest.point
		ship.target_velocity = nearest.velocity
	var arena := bounds.grow(-28.0 * ship_scale)
	var zoom := COMBAT_SCALE * ship_scale
	for ship in combatants:
		var offset := ship.target_point - ship.point
		var reach := float(ship.mount["range"]) * zoom
		var forward := offset.normalized() if not offset.is_zero_approx() else ship.heading
		var wanted := forward * (offset.length() - reach * ECONOMY.COMBAT_STANDOFF_RATIO) * 2.0
		wanted += ship.target_velocity.limit_length(reach * 0.3)
		wanted += forward.orthogonal() * ship.strafe * float(ship.profile["strafe"]) * zoom
		for ally in combatants:
			if ally == ship or ally.side != ship.side:
				continue
			var separation := ship.point - ally.point
			var clearance := 27.0 * ship_scale
			if separation.length_squared() < clearance * clearance:
				wanted += separation.normalized() * (clearance - separation.length()) * 4.0
		var goal := ship.point + wanted * 0.35
		wanted = (goal.clamp(arena.position, arena.end) - ship.point) / 0.35
		_steer(ship, forward, wanted, delta, zoom)
	for ship in combatants:
		_fire_blaster(ship, delta, zoom)

func _steer(ship: Combatant, facing: Vector2, desired: Vector2, delta: float, zoom: float, speed_limit: float = 0.0) -> void:
	var profile := ship.profile
	var turn := LOCOMOTION.angular_step(ship.heading.angle(), ship.turn_speed, facing.angle(), profile["turn_speed"], profile["turn_acceleration"], delta)
	ship.heading = Vector2.from_angle(turn.x)
	ship.turn_speed = turn.y
	var speed := maxf(speed_limit, float(profile["forward"]) * zoom)
	var wanted := LOCOMOTION.directional_limit(desired, ship.heading, speed, float(profile["reverse"]) * zoom, float(profile["strafe"]) * zoom)
	ship.velocity = LOCOMOTION.linear_step(ship.velocity, wanted, float(profile["acceleration"]) * zoom, float(profile["braking"]) * zoom, delta)
	ship.point += ship.velocity * delta

func _fire_blaster(ship: Combatant, delta: float, zoom: float) -> void:
	ship.cooldown = maxf(0.0, ship.cooldown - delta)
	var offset := ship.target.point - ship.point
	if ship.cooldown > 0.0 or not ECONOMY.mount_can_fire(ship.mount, ship.heading, offset / zoom):
		return
	ship.volley = (ship.volley + 1) % ECONOMY.BLASTER_SHOTS
	ship.cooldown = ECONOMY.BLASTER_SHOT_INTERVAL + (ECONOMY.BLASTER_PAUSE if ship.volley == 0 else 0.0)
	var shot := Shot.new()
	shot.target = ship.target
	shot.kind = ship.kind
	shot.heading = ship.heading
	shot.origin = ship.point
	shot.endpoint = shot.target.point
	shot.damage = float(ship.mount["damage"]) * ship.blasters
	shot.tint = ship.tint.lightened(0.45)
	shots.append(shot)
	mixer.play_cue("blaster", 0.19, true, shot.origin)

func _advance_effects(delta: float) -> void:
	for i in range(bursts.size() - 1, -1, -1):
		bursts[i].z -= delta
		if bursts[i].z <= 0.0:
			bursts.remove_at(i)
	for i in range(shots.size() - 1, -1, -1):
		var shot := shots[i]
		shot.time_left -= delta
		if shot.target.hp > 0.0:
			shot.endpoint = shot.target.point
		if shot.time_left > 0.0:
			continue
		if shot.target.hp > 0.0:
			shot.target.hp -= shot.damage
			if shot.target.hp <= 0.0:
				bursts.append(Vector3(shot.endpoint.x, shot.endpoint.y, BURST_TIME))
				mixer.play_cue("explosion_tiny", 0.17, true, shot.endpoint)
				shot.target.target = null
				combatants.erase(shot.target)
		shots.remove_at(i)

func _advance_departure(delta: float, bounds: Rect2) -> void:
	var exit_bounds := bounds.grow(90.0 * ship_scale)
	for i in range(combatants.size() - 1, -1, -1):
		var ship := combatants[i]
		_steer(ship, ship.exit_heading, ship.exit_heading * DEPART_SPEED, delta, COMBAT_SCALE * ship_scale, DEPART_SPEED)
		if not exit_bounds.has_point(ship.point) and ship.velocity.dot(ship.exit_heading) > 0.0:
			combatants.remove_at(i)
	if combatants.is_empty() and bursts.is_empty() and shots.is_empty():
		_finish_event()

func _render(bounds: Rect2, audio_reach: float) -> void:
	batches.begin_frame()
	var center := bounds.get_center()
	var closest := Vector2.INF
	var light := Vector2(size.x * 0.76, -size.y * 0.18)
	batches.set_world_lights([[light, size.length(), Color("#b5cfff"), 0.85, 0.0]])
	var visible_bounds := bounds.grow(55.0 * ship_scale)
	for side in range(fleets.size()):
		var fleet := fleets[side]
		for slot in range(fleet.kinds.size()):
			var point := fleet.point(slot, ship_scale)
			if center.distance_squared_to(point) < center.distance_squared_to(closest):
				closest = point
			if not visible_bounds.has_point(point):
				continue
			var kind := fleet.kinds[slot]
			batches.queue_exhaust(kind, point, fleet.heading, ship_scale, 0.54, side * 8 + slot, bounds, fleet.tint)
			var angle := fleet.heading.angle() + HULL_ART.sprite_heading_offset(kind)
			batches.queue_overview_hull(fleet.textures[slot], point, angle, art.ui_radius(kind) * ship_scale)
	for i in range(combatants.size()):
		var ship := combatants[i]
		if center.distance_squared_to(ship.point) < center.distance_squared_to(closest):
			closest = ship.point
		if not visible_bounds.has_point(ship.point):
			continue
		var thrust := clampf(ship.velocity.dot(ship.heading) / (COMBAT_SCALE * ship_scale * float(ship.profile["forward"])), 0.0, 1.0)
		batches.queue_exhaust(ship.kind, ship.point, ship.heading, ship_scale, thrust * 0.60, i, bounds, ship.tint)
		var angle := ship.heading.angle() + HULL_ART.sprite_heading_offset(ship.kind)
		batches.queue_overview_hull(ship.texture, ship.point, angle, art.ui_radius(ship.kind) * ship_scale)
	for shot in shots:
		var travel := 1.0 - shot.time_left / ECONOMY.BLASTER_TRAVEL
		batches.queue_blaster_volley(shot.kind, shot.origin, shot.endpoint, shot.heading, shot.tint, ship_scale, travel)
	for burst in bursts:
		var burst_point := Vector2(burst.x, burst.y)
		var life := burst.z / BURST_TIME
		batches.queue_lamp_glow(burst_point, (11.0 + 24.0 * (1.0 - life)) * ship_scale, Color("#ff9b45"), life)
		batches.queue_projectile(burst_point, (4.0 + 10.0 * life) * ship_scale, Color(Color("#fff1cc"), life))
	var gain := 0.0
	if closest.is_finite():
		gain = 0.45 * (1.0 - smoothstep(0.10, 1.0, closest.distance_to(center) / audio_reach))
	mixer.set_thrust_gain(gain, closest if gain > 0.0 else null)
	batches.flush_world(clock, art)

func _exit_tree() -> void:
	for ship in combatants:
		ship.target = null
	if is_instance_valid(mixer) and is_instance_valid(mixer.thrust_player):
		mixer.stop_thrust()
		mixer.stop_world_cues()
