extends Control
## Client presentation only: read replicated arena, submit local controls.
const RULES = preload("res://scripts/arena_rules.gd")
const LOBBY = preload("res://scripts/lobby_rules.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const HUD = preload("res://scripts/ui_theme.gd")
var session
var mixer
var status: Label
var roster: Label
var instructions: Label
var input_elapsed: float = 0.0
var last_audio_sequence: int = -1
var leave_button: Button
var dodge_requested: bool = false
var reload_requested: bool = false

func _ready() -> void:
	theme = HUD.create()
	session = get_node("/root/GameSession")
	mixer = SFX.new()
	add_child(mixer)
	mixer.reset_arena_audio()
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
	instructions.text = "WASD  Move     Mouse  Aim     LMB  Fire     R  Reload     Space  Dodge     E  Capture"
	add_child(instructions)
	session.arena_changed.connect(_sync)
	_sync()
	session.call_deferred("match_scene_loaded")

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
	return maxf(0.05, minf((size.x - 190.0) / 1080.0, (size.y - 110.0) / 1080.0))

func _center() -> Vector2:
	return size * 0.5

func _local_id() -> int:
	return 1 if session.is_solo else multiplayer.get_unique_id()

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			dodge_requested = true
		elif event.physical_keycode == KEY_R:
			reload_requested = true

func _process(delta: float) -> void:
	input_elapsed += delta
	if input_elapsed < 0.033 or session.phase != "match":
		return
	input_elapsed = 0.0
	var state: Dictionary = session.arena
	var marine: Dictionary = state.get("marines", {}).get(_local_id(), {})
	if marine.is_empty() or not RULES.active(marine):
		return
	if not get_window().has_focus() and not DisplayServer.get_name() == "headless":
		session.request_arena_input(Vector2.ZERO, Vector2.ZERO, false, false, false, false)
		dodge_requested = false
		reload_requested = false
		return
	var movement := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	var aim: Vector2 = (get_local_mouse_position() - _center()) / _scale_factor() - marine["position"]
	var fire: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not leave_button.get_global_rect().has_point(get_global_mouse_position())
	session.request_arena_input(movement, aim.normalized(), fire, reload_requested or Input.is_physical_key_pressed(KEY_R), dodge_requested or Input.is_physical_key_pressed(KEY_SPACE), Input.is_physical_key_pressed(KEY_E))
	dodge_requested = false
	reload_requested = false

func _sync() -> void:
	var state: Dictionary = session.arena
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
			line += "\n  Shield %.0f  HP %.0f  Ammo %d/%d" % [marine["shield"], marine["hp"], marine["ammo"], RULES.MAGAZINE]
			if float(marine["reload"]) > 0.0:
				line += "  Reloading"
		lines.append(line)
	roster.text = "\n".join(lines)
	queue_redraw()

func _draw() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("#0a111d"))
	if not is_instance_valid(session) or session.arena.is_empty():
		return
	var state: Dictionary = session.arena
	var factor: float = _scale_factor()
	var center: Vector2 = _center()
	draw_set_transform(center, 0.0, Vector2.ONE * factor)
	var half: float = float(state["half"])
	draw_rect(Rect2(-Vector2.ONE * RULES.START_HALF, Vector2.ONE * RULES.START_HALF * 2.0), Color("#162330"))
	draw_rect(Rect2(-Vector2.ONE * half, Vector2.ONE * half * 2.0), Color("#233444"))
	for i in range(-8, 9):
		var axis: float = float(i) * 55.0
		if absf(axis) < half:
			draw_line(Vector2(axis, -half), Vector2(axis, half), Color("#314452"), 1.0)
			draw_line(Vector2(-half, axis), Vector2(half, axis), Color("#314452"), 1.0)
	_draw_walls(state, half)
	draw_circle(Vector2.ZERO, RULES.CAPTURE_RADIUS, Color("#675431"))
	draw_arc(Vector2.ZERO, RULES.CAPTURE_RADIUS, 0.0, TAU, 64, Color("#f3c66d"), 3.0, true)
	draw_circle(Vector2.ZERO, 15.0, Color("#ffe3a0"))
	if float(state["capture"]) > 0.0:
		draw_arc(Vector2.ZERO, RULES.CAPTURE_RADIUS + 7.0, -PI * 0.5, -PI * 0.5 + TAU * float(state["capture"]) / RULES.CAPTURE_SECONDS, 48, Color.WHITE, 5.0, true)
	for shot in state["shots"]:
		draw_circle(shot["position"], 4.5, Color("#8ef5ff"))
	for id in state["marines"]:
		_draw_marine(state["marines"][id], id == _local_id())
	draw_set_transform(Vector2.ZERO)

func _draw_walls(state: Dictionary, half: float) -> void:
	var wall_color := Color("#d19356")
	for normal in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var gaps: Array[float] = []
		for marine in state["marines"].values():
			if marine["exit_dir"] == normal and str(marine["status"]) not in ["exited", "dead"]:
				gaps.append(clampf((marine["position"] as Vector2).dot(tangent), -half, half))
		gaps.sort()
		var cursor: float = -half
		for gap in gaps:
			var left: float = maxf(cursor, gap - 24.0)
			if left > cursor:
				draw_line(normal * half + tangent * cursor, normal * half + tangent * left, wall_color, 7.0, true)
			cursor = maxf(cursor, gap + 24.0)
		if cursor < half:
			draw_line(normal * half + tangent * cursor, normal * half + tangent * half, wall_color, 7.0, true)

func _draw_marine(marine: Dictionary, local: bool) -> void:
	if str(marine["status"]) == "exited":
		return
	var pos: Vector2 = marine["position"]
	var tint: Color = LOBBY.EMPIRE_COLORS[int(marine["color"])]
	var alive: bool = RULES.active(marine)
	var aim: Vector2 = marine["aim"]
	var r: float = RULES.MARINE_RADIUS
	if alive:
		draw_line(pos + aim * 18.0, pos + aim * 155.0, Color(tint, 0.35), 1.0, true)
		draw_circle(pos, r, Color("#101822"))
		draw_circle(pos, r - 3.0, tint)
		draw_line(pos, pos + aim * 23.0, Color("#e1e9ee"), 6.0, true)
		draw_arc(pos, r + 5.0, -PI * 0.5, -PI * 0.5 + TAU * float(marine["shield"]) / RULES.MAX_SHIELD, 36, Color("#69d9ff"), 3.0, true)
		if float(marine["dodge"]) > 0.0:
			draw_arc(pos, r + 10.0, 0.0, TAU, 24, Color.WHITE, 2.0, true)
	else:
		draw_rect(Rect2(pos - Vector2(12, 7), Vector2(24, 14)), tint.darkened(0.5))
		if str(marine["status"]) == "dead":
			draw_line(pos - Vector2(8, 8), pos + Vector2(8, 8), Color("#e45c5c"), 3.0)
	if local:
		draw_arc(pos, r + 13.0, 0.0, TAU, 32, Color.WHITE, 1.5, true)
	draw_rect(Rect2(pos + Vector2(-16, 22), Vector2(32, 4)), Color("#101820"))
	draw_rect(Rect2(pos + Vector2(-16, 22), Vector2(32 * float(marine["hp"]) / RULES.MAX_HP, 4)), Color("#79d498"))
