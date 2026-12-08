extends Control
## Title-screen-only presentation. No match state, input or simulation.
const HULL_ART = preload("res://scripts/hull_art.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const BATCHES = preload("res://scripts/world_render_batches.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const MIN_GAP := 4.0
const MAX_GAP := 20.0

var mixer: SFX
var art := HULL_ART.new()
var batches := BATCHES.new()
var rng := RandomNumberGenerator.new()
var rotations: Array[String] = []
var formation := PackedVector2Array()
var gap_remaining: float
var progress := 0.0
var clock := 0.0
var lane: float
var tilt: float
var speed: float
var scale_factor: float
var forward_sign: float
var kind: String
var tint: Color
var texture: Texture2D

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	rng.randomize()
	gap_remaining = rng.randf_range(MIN_GAP, MAX_GAP)
	batches.build(self)
	art.configure_variants({"map": {"seed": rng.randi()}, "starting_empires": [1]}, 1)

func _process(delta: float) -> void:
	clock += delta
	if formation.is_empty():
		gap_remaining -= delta
		if gap_remaining > 0.0:
			return
		_start_pass()
	var bounds := Rect2(Vector2.ZERO, size)
	var start := Vector2(-160.0 if forward_sign > 0.0 else size.x + 160.0, size.y * lane)
	var end := Vector2(size.x + 160.0 if forward_sign > 0.0 else -160.0, size.y * (lane + tilt))
	var heading := start.direction_to(end)
	progress += delta * speed
	batches.begin_frame()
	if progress >= 1.0:
		formation.clear()
		gap_remaining = rng.randf_range(MIN_GAP, MAX_GAP)
		mixer.set_thrust_gain(0.0)
	else:
		var lead := start.lerp(end, progress)
		var closest := lead
		var center := bounds.get_center()
		var light := Vector2(size.x * 0.76, -size.y * 0.18)
		batches.set_world_lights([[light, size.length(), Color("#b5cfff"), 0.85, 0.0]])
		for slot in range(formation.size()):
			var offset := formation[slot] * scale_factor
			var point := lead + heading * offset.x + heading.orthogonal() * offset.y
			if center.distance_squared_to(point) < center.distance_squared_to(closest):
				closest = point
			batches.queue_exhaust(kind, point, heading, scale_factor, 0.54, slot, bounds, tint)
			batches.queue_overview_hull(texture, point, heading.angle() + HULL_ART.sprite_heading_offset(kind), art.ui_radius(kind) * scale_factor)
		var audio_reach := maxf(1.0, size.x * 0.64)
		var gain := 0.45 * (1.0 - smoothstep(0.10, 1.0, closest.distance_to(center) / audio_reach))
		mixer.set_world_view(center, audio_reach, 1.0, 1.0)
		mixer.set_thrust_gain(gain, closest)
	batches.flush_world(clock, art)

func _start_pass() -> void:
	if rotations.is_empty():
		rotations = ["fighters", "fighters", "pirates", "scout"]
		for i in range(rotations.size() - 1, 0, -1):
			var other := rng.randi_range(0, i)
			var value := rotations[i]
			rotations[i] = rotations[other]
			rotations[other] = value
	var group: String = rotations.pop_back()
	progress = 0.0
	lane = rng.randf_range(0.21, 0.82)
	tilt = rng.randf_range(-0.15, 0.15)
	forward_sign = -1.0 if rng.randf() < 0.5 else 1.0
	speed = 1.0 / rng.randf_range(5.8, 8.5)
	scale_factor = clampf(minf(size.x, size.y) / 650.0, 0.7, 1.2)
	kind = "scout" if group == "scout" else "fighter"
	tint = Color("#d3a374") if group == "pirates" else Color("#7daac8")
	texture = art.hull_texture(kind, tint, true, ECONOMY.PIRATE_OWNER if group == "pirates" else 1)
	match group:
		"fighters":
			formation = PackedVector2Array([Vector2.ZERO, Vector2(-34, -32), Vector2(-34, 32), Vector2(-72, -64), Vector2(-72, 64)])
		"pirates":
			formation = PackedVector2Array([Vector2.ZERO, Vector2(-42, -44), Vector2(-75, 30)])
		_:
			formation = PackedVector2Array([Vector2.ZERO])

func _exit_tree() -> void:
	if is_instance_valid(mixer) and is_instance_valid(mixer.thrust_player):
		mixer.stop_thrust()
