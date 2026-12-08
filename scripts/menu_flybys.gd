extends Control
## Title-screen-only presentation. No match state, input or simulation.
const HULL_ART = preload("res://scripts/hull_art.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const BATCHES = preload("res://scripts/world_render_batches.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const MIN_GAP := 4.0
const MAX_GAP := 20.0
const STANDOFF := 76.0
const SHOT_TIME := 0.23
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

var mixer: SFX
var art := HULL_ART.new()
var batches := BATCHES.new()
var rng := RandomNumberGenerator.new()
var rotations: Array[String] = []
var fleets: Array[Fleet] = []
var phase := Phase.GAP
var gap_remaining: float
var phase_time := 0.0
var travel_time := 0.0
var clock := 0.0
var lane: Vector2
var departure_offset: Vector2
var ship_scale: float
var winning_side: int
var volley: int
var shot_delay: float
var shot_left := 0.0
var shot_from: Vector2
var shot_to: Vector2
var shot_tint: Color
var burst_left := 0.0
var burst_point: Vector2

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
	burst_left = maxf(0.0, burst_left - delta)
	var bounds := Rect2(Vector2.ZERO, size)
	var audio_reach := maxf(1.0, size.length() * 0.57)
	if mixer.world_center != bounds.get_center() or mixer.world_radius != audio_reach:
		mixer.set_world_view(bounds.get_center(), audio_reach, 1.0, 1.0)
	_place_fleets()
	match phase:
		Phase.PASS, Phase.DEPART:
			if phase_time >= travel_time:
				fleets.clear()
				phase = Phase.GAP
				gap_remaining = rng.randf_range(MIN_GAP, MAX_GAP)
		Phase.APPROACH:
			if phase_time >= travel_time:
				phase = Phase.SKIRMISH
				phase_time = 0.0
		Phase.SKIRMISH:
			_advance_fire(delta)
	_render(bounds, audio_reach)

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
	shot_left = 0.0
	burst_left = 0.0
	var anchor: Vector2
	var speed := rng.randf_range(155.0, 225.0)
	if event == "skirmish":
		phase = Phase.APPROACH
		lane = Vector2(rng.randf_range(0.74, 0.80), rng.randf_range(0.43, 0.62))
		anchor = size * lane
		fleets = [_make_fleet(heading, 1, rng.randi_range(3, 5)),
			_make_fleet(-heading, ECONOMY.PIRATE_OWNER, rng.randi_range(2, 4))]
		var approach := maxf(anchor.distance_to(_offscreen(anchor, heading)),
			anchor.distance_to(_offscreen(anchor, -heading))) - STANDOFF * ship_scale
		travel_time = maxf(1.0, approach / speed)
		winning_side = rng.randi_range(0, 1)
		volley = 0
		shot_delay = 0.30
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
		match phase:
			Phase.PASS:
				fleet.lead = _offscreen(anchor, -heading).lerp(_offscreen(anchor, heading), weight)
			Phase.APPROACH:
				fleet.lead = _offscreen(anchor, -heading).lerp(meeting, weight)
			Phase.SKIRMISH:
				var drift := sin(phase_time * 2.0) * 13.0 * ship_scale
				fleet.lead = meeting + heading.orthogonal() * drift
			Phase.DEPART:
				var start := anchor + departure_offset
				fleet.lead = start.lerp(_offscreen(start, heading), weight)

func _advance_fire(delta: float) -> void:
	if shot_left > 0.0:
		shot_left -= delta
		if shot_left <= 0.0:
			_land_shot()
		return
	shot_delay -= delta
	if shot_delay > 0.0:
		return
	var firing_side := volley % 2
	var attacker := fleets[firing_side]
	var defender := fleets[1 - firing_side]
	var slot := rng.randi_range(0, attacker.kinds.size() - 1)
	shot_from = attacker.point(slot, ship_scale) + attacker.heading * 10.0 * ship_scale
	shot_to = defender.point(defender.kinds.size() - 1, ship_scale)
	shot_tint = attacker.tint.lightened(0.55)
	shot_left = SHOT_TIME
	mixer.play_cue("blaster", 0.23, true, shot_from)

func _land_shot() -> void:
	var firing_side := volley % 2
	var defender := fleets[1 - firing_side]
	volley += 1
	shot_delay = rng.randf_range(0.16, 0.32)
	# Both sides trade opening shots; the picked winner always has an exit.
	if volley <= 2 or (firing_side != winning_side and defender.kinds.size() <= 1):
		return
	defender.offsets.remove_at(defender.offsets.size() - 1)
	defender.kinds.pop_back()
	defender.textures.pop_back()
	burst_left = BURST_TIME
	burst_point = shot_to
	mixer.play_cue("explosion_tiny", 0.17, true, burst_point)
	if not defender.kinds.is_empty():
		return
	var survivor := fleets[winning_side]
	fleets = [survivor]
	departure_offset = survivor.lead - size * lane
	travel_time = survivor.lead.distance_to(_offscreen(survivor.lead, survivor.heading)) / 225.0
	phase_time = 0.0
	phase = Phase.DEPART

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
	if shot_left > 0.0:
		var tip := shot_from.lerp(shot_to, 1.0 - shot_left / SHOT_TIME)
		var tail := tip - shot_from.direction_to(shot_to) * 14.0 * ship_scale
		batches.queue_beam(tail, tip, shot_tint, 3.0 * ship_scale)
		batches.queue_projectile(tip, 2.6 * ship_scale, Color("#fff1cc"))
	if burst_left > 0.0:
		var life := burst_left / BURST_TIME
		batches.queue_lamp_glow(burst_point, (11.0 + 24.0 * (1.0 - life)) * ship_scale, Color("#ff9b45"), life)
		batches.queue_projectile(burst_point, (4.0 + 10.0 * life) * ship_scale, Color(Color("#fff1cc"), life))
	var gain := 0.0
	if not fleets.is_empty():
		gain = 0.45 * (1.0 - smoothstep(0.10, 1.0, closest.distance_to(center) / audio_reach))
	mixer.set_thrust_gain(gain, closest if gain > 0.0 else null)
	batches.flush_world(clock, art)

func _exit_tree() -> void:
	if is_instance_valid(mixer) and is_instance_valid(mixer.thrust_player):
		mixer.stop_thrust()
		mixer.stop_world_cues()
