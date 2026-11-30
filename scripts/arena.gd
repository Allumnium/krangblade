extends Control
## Client presentation only: read replicated arena, submit local controls.
const RULES = preload("res://scripts/arena_rules.gd")
const LOBBY = preload("res://scripts/lobby_rules.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const MARINE_ART = preload("res://scripts/marine_art.gd")
const MOTION_VIEW = preload("res://scripts/arena_motion_view.gd")
const MUSIC = preload("res://scripts/music_director.gd")
const MARINE_ART_SIZE: float = 48.0
const SHIELD_FLASH_MS: int = 220
const SHIELD_BREAK_FLASH_MS: int = 320
const CAMERA_VIEW_HEIGHT: float = 560.0
const CAMERA_VIEW_WIDTH: float = 850.0
const CAMERA_LOOK_AHEAD: float = 100.0
const INPUT_INTERVAL: float = 1.0 / 30.0
var session
var mixer
var music = MUSIC.new()
var status: Label
var roster: Label
var instructions: Label
var input_elapsed: float = 0.0
var last_audio_sequence: int = -1
var leave_button: Button
var dodge_requested: bool = false
var camera_position: Vector2 = Vector2.ZERO
var camera_initialized: bool = false
var display_positions: Dictionary = {}
var motion_view = MOTION_VIEW.new()
var local_aim: Vector2 = Vector2.ZERO
var previous_shot_counts: Dictionary = {}
var last_impact_sequence: int = 0
var impact_flashes: Array[Dictionary] = []
# Client-local motion samples, never written into the authority snapshot.
var marine_sample_positions: Dictionary = {}
var marine_sample_velocities: Dictionary = {}
var marine_sample_time: float = -1.0
var marine_travel: Dictionary = {}
var marine_previous_shields: Dictionary = {}
var marine_shield_flashes: Dictionary = {}

func _ready() -> void:
	theme = HUD.create()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	session = get_node("/root/GameSession")
	mixer = SFX.new()
	add_child(mixer)
	mixer.reset_arena_audio()
	var music_player := AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	music.configure(self, music_player, true)
	# Begin the preparation soundtrack during the scene loading barrier;
	# never wait on a replicated arena snapshot to start audio.
	music.advance_arena(0.0, "prepare", 0.0, 8, false)
	var header := HBoxContainer.new()
	header.position = Vector2(16.0, 12.0)
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	add_child(header)
	status = Label.new()
	status.add_theme_font_size_override("font_size", 24)
	header.add_child(status)
	leave_button = Button.new()
	leave_button.text = "Return" if session.is_solo or multiplayer.is_server() else "Leave"
	leave_button.position = Vector2(16.0, 48.0)
	leave_button.focus_mode = Control.FOCUS_NONE
	leave_button.pressed.connect(_leave)
	add_child(leave_button)
	roster = Label.new()
	roster.position = Vector2(16.0, 95.0)
	roster.add_theme_font_size_override("font_size", 15)
	add_child(roster)
	instructions = Label.new()
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instructions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	instructions.offset_top = -48.0
	instructions.offset_bottom = -8.0
	instructions.text = "WASD  Move     Shift  Walk     Mouse  Aim     LMB  Fire     Space  Dodge     E  Capture"
	add_child(instructions)
	session.arena_changed.connect(_sync)
	_sync()
	session.call_deferred("match_scene_loaded")

func _exit_tree() -> void:
	music.stop()

func _advance_music(delta: float) -> void:
	var state: Dictionary = session.arena
	if state.is_empty():
		return
	var active_count: int = 0
	for marine in state["marines"].values():
		if RULES.active(marine):
			active_count += 1
	music.advance_arena(delta, str(state["phase"]), float(state["elapsed"]), active_count, float(state["capture"]) >= 3.0)

func _leave() -> void:
	if session.is_solo:
		session.leave_solo()
	elif multiplayer.is_server():
		if session.phase == "loading":
			session.cancel_loading()
		else:
			session.return_to_lobby()
	else:
		session.leave_session()
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")

func _scale_factor() -> float:
	return maxf(0.05, minf(size.x / CAMERA_VIEW_WIDTH, size.y / CAMERA_VIEW_HEIGHT))

func _center() -> Vector2:
	return size * 0.5

func _screen_to_world(point: Vector2) -> Vector2:
	return camera_position + (point - _center()) / _scale_factor()

func _local_id() -> int:
	return 1 if session.is_solo else multiplayer.get_unique_id()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			dodge_requested = true

func _movement_input() -> Vector2:
	if not get_window().has_focus() and DisplayServer.get_name() != "headless":
		return Vector2.ZERO
	var movement := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return movement.limit_length(1.0) * (RULES.WALK_FRACTION if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)

func _process(delta: float) -> void:
	_advance_music(delta)
	_update_shield_flashes()
	_update_view(minf(delta, 0.05))
	_update_impacts()
	input_elapsed += delta
	if input_elapsed < INPUT_INTERVAL or session.phase != "match":
		return
	input_elapsed = 0.0
	var state: Dictionary = session.arena
	var marine: Dictionary = state.get("marines", {}).get(_local_id(), {})
	if marine.is_empty() or not RULES.active(marine):
		return
	if not get_window().has_focus() and DisplayServer.get_name() != "headless":
		var neutral_sequence: int = session.request_arena_input(Vector2.ZERO, Vector2.ZERO, false, false, false, false)
		motion_view.sent(neutral_sequence, Vector2.ZERO, Time.get_ticks_msec() * 0.001)
		dodge_requested = false
		return
	var fire: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not leave_button.get_global_rect().has_point(get_global_mouse_position())
	var movement: Vector2 = _movement_input()
	var sequence: int = session.request_arena_input(movement, local_aim, fire, false, dodge_requested or Input.is_physical_key_pressed(KEY_SPACE), Input.is_physical_key_pressed(KEY_E))
	motion_view.sent(sequence, movement, Time.get_ticks_msec() * 0.001)
	dodge_requested = false

# Render-only prediction and correction. Authority still owns every collision,
# projectile, damage and capture; no predicted state is sent to the server.
func _update_view(delta: float) -> void:
	var state: Dictionary = session.arena
	if state.is_empty():
		display_positions.clear()
		camera_initialized = false
		return
	var id: int = _local_id()
	var playing: bool = state["phase"] == "playing"
	var remote: bool = not session.is_solo and not multiplayer.is_server()
	var now: float = Time.get_ticks_msec() * 0.001
	for marine_id in state["marines"]:
		var marine: Dictionary = state["marines"][marine_id]
		var actual: Vector2 = marine["position"]
		var shown: Vector2 = display_positions.get(marine_id, actual)
		if not playing or not remote or shown.distance_to(actual) > 100.0:
			shown = actual
		elif marine_id == id and RULES.active(marine) and float(marine["dodge"]) <= 0.0:
			var movement: Vector2 = _movement_input()
			var predicted: Vector2 = motion_view.predicted_position(state, marine_id, actual, movement, now, input_elapsed + delta)
			var advanced: Vector2 = RULES.move_marine(state, marine_id, shown, movement * RULES.MOVE_SPEED * delta)
			var corrected: Vector2 = advanced.lerp(predicted, 1.0 - exp(-delta * 22.0))
			shown = RULES.move_marine(state, marine_id, actual, (corrected - actual).limit_length(MOTION_VIEW.MAX_LEAD))
		elif marine_id != id:
			shown = motion_view.remote_position(marine_id, actual, str(marine["status"]), now)
		else:
			shown = shown.lerp(actual, 1.0 - exp(-delta * 24.0))
		display_positions[marine_id] = shown
	var own: Dictionary = state["marines"].get(id, {})
	if not own.is_empty():
		var own_pos: Vector2 = display_positions.get(id, own["position"])
		if not camera_initialized:
			camera_position = own_pos
			camera_initialized = true
		var look: Vector2 = ((get_local_mouse_position() - _center()) / _scale_factor()).limit_length(CAMERA_LOOK_AHEAD)
		var target: Vector2 = own_pos + (look * 0.65 if RULES.active(own) else Vector2.ZERO)
		camera_position = camera_position.lerp(target, 1.0 - exp(-delta * 9.0))
		var aim: Vector2 = _screen_to_world(get_local_mouse_position()) - own_pos
		if aim.length_squared() > 1.0:
			local_aim = aim.normalized()
		else:
			local_aim = own["aim"]
	mixer.set_world_view(camera_position, CAMERA_VIEW_WIDTH * 0.55, 8.0, _scale_factor())
	queue_redraw()

func _sync() -> void:
	var state: Dictionary = session.arena
	if not session.is_solo and not multiplayer.is_server():
		motion_view.observe(state, _local_id(), Time.get_ticks_msec() * 0.001)
	else:
		motion_view.reset()
	_sample_marine_motion(state)
	_sample_shield_hits(state)
	_sample_weapon_audio(state)
	_sample_impacts(state)
	if state.is_empty():
		status.text = "Shield Contest  |  Waiting for players..."
		queue_redraw()
		return
	for event in state["events"]:
		var sequence: int = int(event["sequence"])
		if sequence > last_audio_sequence:
			mixer.play_arena_event(sequence, str(event["kind"]))
			last_audio_sequence = sequence
	match str(state["phase"]):
		"prepare":
			status.text = "Shield Contest  |  Prepare"
		"countdown":
			status.text = "Shield Contest  |  %.0f" % ceilf(float(state["phase_left"]))
		"finished":
			var winner: int = int(state["winner"])
			status.text = "Draw" if winner < 0 else "%s wins!" % str(state["marines"][winner]["name"])
			status.text += "  |  Returning in %.0fs" % maxf(0.0, 6.0 - float(state["result_time"]))
		_:
			status.text = "Shield Contest  |  %.0fs" % maxf(0.0, RULES.ROUND_SECONDS - float(state["elapsed"]))
	var lines: PackedStringArray = []
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var line: String = "%s%s — %s" % [str(marine["name"]), " (you)" if id == _local_id() else "", str(marine["status"]).capitalize()]
		if id == int(state["capture_id"]):
			line += "  %.1f / %.0fs" % [float(state["capture"]), RULES.CAPTURE_SECONDS]
		if id == _local_id() and RULES.active(marine):
			line += "\n  Shield %.0f  HP %.0f" % [marine["shield"], marine["hp"]]
			line += "  Dodge ready" if float(marine["dodge_cd"]) <= 0.0 else "  Dodge %.1fs" % float(marine["dodge_cd"])
		lines.append(line)
	roster.text = "\n".join(lines)
	queue_redraw()

func _sample_marine_motion(state: Dictionary) -> void:
	if state.get("phase", "") != "playing":
		marine_sample_positions.clear()
		marine_sample_velocities.clear()
		marine_travel.clear()
		marine_sample_time = -1.0
		return
	var elapsed: float = float(state["elapsed"])
	if elapsed <= marine_sample_time:
		return
	var dt: float = elapsed - marine_sample_time
	var positions: Dictionary = {}
	var velocities: Dictionary = {}
	var travel: Dictionary = {}
	for id in state["marines"]:
		var pos: Vector2 = state["marines"][id]["position"]
		var previous: Vector2 = marine_sample_positions.get(id, pos)
		positions[id] = pos
		var displacement: Vector2 = pos - previous
		var velocity: Vector2 = displacement / dt if marine_sample_time >= 0.0 else Vector2.ZERO
		velocities[id] = velocity
		var marine: Dictionary = state["marines"][id]
		var exiting: bool = not RULES.active(marine) and str(marine["status"]) in ["downed", "disqualified"] and marine["exit_dir"] != Vector2.ZERO
		var moving: bool = velocity.length_squared() > 64.0 and (exiting or (RULES.active(marine) and float(marine["dodge"]) <= 0.0))
		travel[id] = float(marine_travel.get(id, 0.0)) + displacement.length() if moving else 0.0
	marine_travel = travel
	marine_sample_positions = positions
	marine_sample_velocities = velocities
	marine_sample_time = elapsed

# Shield loss is already replicated. Compare detached scalar samples, not
# dictionary references (the host mutates its own state in place).
func _sample_shield_hits(state: Dictionary) -> void:
	if state.is_empty():
		marine_previous_shields.clear()
		marine_shield_flashes.clear()
		return
	var now: int = Time.get_ticks_msec()
	var shields: Dictionary = {}
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var shield: float = float(marine["shield"])
		var previous: float = float(marine_previous_shields.get(id, shield))
		shields[id] = shield
		if shield < previous - 0.001:
			var broken: bool = shield <= 0.0
			marine_shield_flashes[id] = {"start": now, "duration": SHIELD_BREAK_FLASH_MS if broken else SHIELD_FLASH_MS, "broken": broken}
	marine_previous_shields = shields

func _update_shield_flashes() -> void:
	if marine_shield_flashes.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	for id in marine_shield_flashes.keys():
		var flash: Dictionary = marine_shield_flashes[id]
		if now - int(flash["start"]) >= int(flash["duration"]):
			marine_shield_flashes.erase(id)
	# Redraw even on expiry; fade continuously between network snapshots.
	queue_redraw()

func _draw_shield_flash(pos: Vector2, radius: float, flash: Dictionary) -> void:
	if flash.is_empty():
		return
	var progress: float = clampf(float(Time.get_ticks_msec() - int(flash["start"])) / float(flash["duration"]), 0.0, 1.0)
	var intensity: float = 1.0 - progress
	var broken: bool = bool(flash["broken"])
	var pulse_radius: float = radius + lerpf(0.0, 13.0 if broken else 6.0, progress)
	draw_circle(pos, radius, Color(0.30, 0.82, 1.0, intensity * 0.18))
	draw_arc(pos, pulse_radius, 0.0, TAU, 48, Color(0.36, 0.85, 1.0, intensity * 0.8), 5.0, true)
	draw_arc(pos, pulse_radius, 0.0, TAU, 48, Color(0.94, 0.99, 1.0, intensity), 2.0, true)

func _sample_weapon_audio(state: Dictionary) -> void:
	if state.is_empty():
		previous_shot_counts.clear()
		return
	var counts: Dictionary = {}
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var count: int = int(marine.get("shots_fired", 0))
		var previous: int = int(previous_shot_counts.get(id, 0))
		counts[id] = count
		if count > previous:
			# Existing blaster MP3, through the shared spatial SFX pool. One
			# cue per received update even if multiple shots arrived together.
			var point: Vector2 = marine["position"]
			var gain: float = SFX.weapon_spatial_gain(point.distance_to(camera_position), CAMERA_VIEW_WIDTH * 0.55, 8.0)
			mixer.play_cue("blaster", gain, true, point)
	previous_shot_counts = counts

func _sample_impacts(state: Dictionary) -> void:
	if state.is_empty():
		last_impact_sequence = 0
		impact_flashes.clear()
		return
	var now: int = Time.get_ticks_msec()
	for impact in state.get("impacts", []):
		var sequence: int = int(impact["sequence"])
		if sequence <= last_impact_sequence:
			continue
		last_impact_sequence = sequence
		impact_flashes.append({"point": impact["point"], "kind": impact["kind"], "start": now})
		if impact_flashes.size() > 48:
			impact_flashes.pop_front()

func _update_impacts() -> void:
	var now: int = Time.get_ticks_msec()
	for index in range(impact_flashes.size() - 1, -1, -1):
		if now - int(impact_flashes[index]["start"]) >= 260:
			impact_flashes.remove_at(index)

func _draw_impacts() -> void:
	var now: int = Time.get_ticks_msec()
	for impact in impact_flashes:
		var age: float = clampf(float(now - int(impact["start"])) / 260.0, 0.0, 1.0)
		var point: Vector2 = impact["point"]
		var tint: Color = Color("#83eaff") if impact["kind"] == "shield" else Color("#ffd49a")
		for i in range(6):
			var direction: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / 6.0 + age * 0.3)
			var spark: Vector2 = point + direction * (4.0 + age * 19.0)
			draw_line(spark, spark + direction * (5.0 * (1.0 - age)), Color(tint, 1.0 - age), 2.0, true)
		draw_circle(point, 3.0 + age * 8.0, Color(tint, (1.0 - age) * 0.3))

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0a111d"))
	if not is_instance_valid(session) or session.arena.is_empty():
		return
	var state: Dictionary = session.arena
	var factor: float = _scale_factor()
	var center: Vector2 = _center()
	draw_set_transform(center - camera_position * factor, 0.0, Vector2.ONE * factor)
	var half: float = float(state["half"])
	_draw_stadium(state, half)
	_draw_cover(state)
	for shot in state["shots"]:
		var point: Vector2 = shot["position"]
		var direction: Vector2 = (shot["velocity"] as Vector2).normalized()
		var travelled: float = maxf(0.0, (RULES.SHOT_LIFETIME - float(shot["life"])) * RULES.SHOT_SPEED)
		var tail: Vector2 = point - direction * minf(24.0, travelled)
		draw_line(tail, point, Color(0.16, 0.73, 1.0, 0.25), 11.0, true)
		draw_line(tail, point, Color("#69d9ff"), 3.0, true)
		draw_circle(point, 6.5, Color(0.25, 0.76, 1.0, 0.35))
		draw_circle(point, 3.5, Color("#d9fcff"))
	var marines: Dictionary = state["marines"]
	var ordered: Array = marines.keys()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		var ay: float = (marines[a]["position"] as Vector2).y
		var by: float = (marines[b]["position"] as Vector2).y
		return a < b if ay == by else ay < by)
	var local_id: int = _local_id()
	for id in ordered:
		var shown: Vector2 = display_positions.get(id, marines[id]["position"])
		_draw_marine(state, id, marines[id], shown, id == local_id, state["phase"] == "playing", id == int(state["capture_id"]), marine_sample_velocities.get(id, Vector2.ZERO), float(marine_travel.get(id, 0.0)), marine_shield_flashes.get(id, {}))
	_draw_impacts()
	draw_set_transform(Vector2.ZERO)
	_draw_reticle(state, local_id)

# Original procedural placeholder art; no external assets or gameplay geometry.
func _draw_stadium(state: Dictionary, half: float) -> void:
	var outer: float = RULES.START_HALF
	draw_colored_polygon(RULES.polygon(outer + 145.0), Color("#0e1823"))
	for tier in range(3):
		var distance: float = outer + 35.0 + float(tier) * 29.0
		var ring: PackedVector2Array = RULES.polygon(distance)
		ring.append(ring[0])
		draw_polyline(ring, Color("#30404d"), 17.0, true)
		for normal in RULES.WALL_NORMALS:
			var tangent: Vector2 = normal.rotated(PI * 0.5)
			var seats: int = floori((RULES.wall_extent(distance) - 10.0) / 25.0)
			for seat in range(-seats, seats + 1):
				var seat_pos: Vector2 = normal * distance + tangent * float(seat) * 25.0
				var tint: Color = Color("#9b967d") if posmod(seat + tier, 5) == 0 else Color("#536a7a")
				draw_circle(seat_pos, 3.5, tint)
	draw_colored_polygon(RULES.polygon(outer), Color("#172431"))
	draw_colored_polygon(RULES.polygon(half), Color("#2b3a45"))
	for i in range(-8, 9):
		var axis: float = float(i) * 55.0
		if absf(axis) < half:
			# On an axis-aligned grid the diagonal faces clip the line ends.
			var extent: float = minf(half, half * sqrt(2.0) - absf(axis))
			draw_line(Vector2(axis, -extent), Vector2(axis, extent), Color("#364957"), 1.0)
			draw_line(Vector2(-extent, axis), Vector2(extent, axis), Color("#364957"), 1.0)
	for normal in RULES.WALL_NORMALS:
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var stripes: int = maxi(0, floori((RULES.wall_extent(half - 12.0) - 12.0) / 32.0))
		for stripe in range(-stripes, stripes + 1):
			var offset: float = float(stripe) * 32.0
			var point: Vector2 = normal * (half - 12.0) + tangent * offset
			draw_line(point - tangent * 7.0, point + tangent * 7.0 + normal * 6.0, Color("#c99b52"), 3.0)
	_draw_walls(state, half)
	draw_circle(Vector2.ZERO, RULES.CAPTURE_RADIUS, Color("#403e33"))
	draw_arc(Vector2.ZERO, RULES.CAPTURE_RADIUS, 0.0, TAU, 64, Color("#d6b66f"), 2.5, true)
	draw_circle(Vector2.ZERO, 25.0, Color("#101d28"))
	draw_arc(Vector2.ZERO, 23.0, 0.0, TAU, 40, Color("#647c8b"), 5.0, true)
	for i in range(8):
		var angle: float = TAU * float(i) / 8.0
		draw_line(Vector2.RIGHT.rotated(angle) * 15.0, Vector2.RIGHT.rotated(angle) * 27.0, Color("#e0ba70"), 3.0)
	draw_circle(Vector2.ZERO, 12.0, Color("#ffd995"))
	draw_circle(Vector2.ZERO, 6.0, Color("#fff4c4"))
	if float(state["capture"]) > 0.0:
		draw_arc(Vector2.ZERO, RULES.CAPTURE_RADIUS + 7.0, -PI * 0.5, -PI * 0.5 + TAU * float(state["capture"]) / RULES.CAPTURE_SECONDS, 48, Color.WHITE, 5.0, true)

func _draw_cover(state: Dictionary) -> void:
	var enabled: bool = RULES.cover_active(state)
	var retracting: bool = float(state["half"]) < RULES.COVER_RETRACT_HALF + 24.0
	for center in RULES.COVER_CENTERS:
		draw_circle(center, RULES.COVER_RADIUS + 4.0, Color("#14202a"))
		draw_arc(center, RULES.COVER_RADIUS + 3.0, 0.0, TAU, 36, Color("#556673"), 2.0, true)
		if not enabled:
			draw_circle(center, RULES.COVER_RADIUS - 2.0, Color("#344450"))
			draw_line(center - Vector2(11, 0), center + Vector2(11, 0), Color("#788d99"), 2.0)
			continue
		draw_circle(center, RULES.COVER_RADIUS, Color("#63717c"))
		draw_circle(center, RULES.COVER_RADIUS - 6.0, Color("#273947"))
		draw_arc(center, RULES.COVER_RADIUS - 3.0, PI, TAU, 24, Color("#a4b6bd"), 4.0, true)
		for i in range(4):
			var bolt: Vector2 = center + Vector2.RIGHT.rotated(PI * 0.5 * float(i) + PI * 0.25) * 17.0
			draw_circle(bolt, 3.0, Color("#c1cbd0"))
		draw_arc(center, 12.0, 0.0, TAU, 24, Color("#e9944a") if retracting else Color("#8aabbb"), 2.0, true)

func _draw_reticle(state: Dictionary, id: int) -> void:
	var marine: Dictionary = state["marines"].get(id, {})
	if marine.is_empty() or not RULES.active(marine) or state["phase"] != "playing":
		return
	var cursor: Vector2 = get_local_mouse_position()
	if leave_button.get_global_rect().has_point(get_global_mouse_position()):
		return
	var ready: bool = float(marine["shot_cd"]) <= 0.0 and float(marine["dodge"]) <= 0.0
	var tint: Color = Color("#d7f6ff") if ready else Color("#8499a6")
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(cursor + direction * 5.0, cursor + direction * 10.0, tint, 1.5, true)
	draw_arc(cursor, 13.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(1.0 - float(marine["dodge_cd"]) / RULES.DODGE_COOLDOWN, 0.0, 1.0), 32, Color("#69d9ff"), 1.5, true)

func _draw_walls(state: Dictionary, half: float) -> void:
	var wall_color := Color("#d19356")
	var extent: float = RULES.wall_extent(half)
	for normal in RULES.WALL_NORMALS:
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var gaps: Array[float] = []
		for marine in state["marines"].values():
			if marine["exit_dir"] == normal and str(marine["status"]) not in ["exited", "dead"]:
				gaps.append(clampf((marine["position"] as Vector2).dot(tangent), -extent + RULES.EXIT_HALF_WIDTH, extent - RULES.EXIT_HALF_WIDTH))
		gaps.sort()
		var cursor: float = -extent
		for gap in gaps:
			var left: float = maxf(cursor, gap - RULES.EXIT_HALF_WIDTH)
			if left > cursor:
				draw_line(normal * half + tangent * cursor, normal * half + tangent * left, wall_color, 7.0, true)
			cursor = maxf(cursor, gap + RULES.EXIT_HALF_WIDTH)
		if cursor < extent:
			draw_line(normal * half + tangent * cursor, normal * half + tangent * extent, wall_color, 7.0, true)

# Pose priority follows actual replicated actions; locomotion uses observed
# displacement, while weapon aim remains the independent simulation vector.
func _draw_marine(state: Dictionary, id: int, marine: Dictionary, pos: Vector2, local: bool, playing: bool, capturing: bool, velocity: Vector2, travel: float, shield_flash: Dictionary) -> void:
	var marine_status: String = str(marine["status"])
	if marine_status == "exited":
		return
	var tint: Color = LOBBY.EMPIRE_COLORS[int(marine["color"])]
	var alive: bool = RULES.active(marine)
	var aim: Vector2 = local_aim if local and playing and local_aim != Vector2.ZERO else marine["aim"]
	var exit_dir: Vector2 = marine["exit_dir"]
	var r: float = RULES.MARINE_RADIUS
	var pose: String = "Idle"
	var facing: Vector2 = aim
	var dodging: bool = alive and playing and float(marine["dodge"]) > 0.0
	var shooting: bool = alive and playing and float(marine["shot_cd"]) > RULES.SHOT_INTERVAL - 0.14
	if marine_status == "dead":
		pose = "dying"
		if exit_dir != Vector2.ZERO:
			facing = exit_dir
	elif not alive:
		pose = "kneeling" if exit_dir == Vector2.ZERO else ("walking" if playing else "Idle")
		if exit_dir != Vector2.ZERO:
			facing = exit_dir
	elif dodging:
		pose = "rolling"
		facing = marine["dodge_dir"]
	elif shooting:
		pose = "shooting"
	elif capturing and playing:
		pose = "reaching_out_with_ha"
		if pos.length_squared() > 1.0:
			facing = -pos.normalized()
	elif playing and velocity.length_squared() > 64.0:
		pose = "running" if velocity.length() >= RULES.MOVE_SPEED * 0.75 else "walking"
		# Full-body directional poses face the aim even when strafing.
	# Keep the armor white and identify factions with colored ground markers.
	draw_circle(pos, r + 3.0, Color(tint, 0.22))
	draw_arc(pos, r + 3.0, 0.0, TAU, 32, tint, 2.5, true)
	if alive:
		var muzzle: Vector2 = pos + aim * RULES.MUZZLE_OFFSET
		var sight_end: Vector2 = RULES.aim_end(state, id, pos, aim)
		if (sight_end - pos).dot(aim) < RULES.MUZZLE_OFFSET:
			muzzle = sight_end
		draw_line(muzzle, sight_end, Color(tint, 0.38 if local else 0.20), 1.0, true)
		if shooting:
			var flash_alpha: float = clampf((float(marine["shot_cd"]) - RULES.SHOT_INTERVAL + 0.14) / 0.14, 0.0, 1.0)
			draw_circle(muzzle, 10.0, Color(0.30, 0.82, 1.0, flash_alpha * 0.35))
			draw_line(muzzle - aim * 3.0, muzzle + aim * 12.0, Color(0.86, 0.98, 1.0, flash_alpha), 5.0, true)
		draw_arc(pos, r + 8.0, -PI * 0.5, -PI * 0.5 + TAU * float(marine["shield"]) / RULES.MAX_SHIELD, 36, Color("#69d9ff"), 3.0, true)
	if dodging:
		draw_arc(pos, r + 12.0, 0.0, TAU, 24, Color.WHITE, 2.0, true)
	if local:
		draw_arc(pos, r + 15.0, 0.0, TAU, 32, Color.WHITE, 1.5, true)
	var art: Texture2D = MARINE_ART.texture_for(MARINE_ART.locomotion_pose(pose, travel), facing)
	var art_size: Vector2 = Vector2.ONE * MARINE_ART_SIZE
	var recoil: Vector2 = -aim * (3.0 * clampf((float(marine["shot_cd"]) - RULES.SHOT_INTERVAL + 0.1) / 0.1, 0.0, 1.0)) if shooting else Vector2.ZERO
	draw_texture_rect(art, Rect2(pos + recoil - art_size * 0.5, art_size), false)
	_draw_shield_flash(pos, r + 8.0, shield_flash)
	draw_rect(Rect2(pos + Vector2(-16, 27), Vector2(32, 4)), Color("#101820"))
	draw_rect(Rect2(pos + Vector2(-16, 27), Vector2(32 * float(marine["hp"]) / RULES.MAX_HP, 4)), Color("#79d498"))
