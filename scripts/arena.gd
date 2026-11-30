extends Control
## Client presentation only: read replicated arena, submit local controls.
const RULES = preload("res://scripts/arena_rules.gd")
const LOBBY = preload("res://scripts/lobby_rules.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const MARINE_ART = preload("res://scripts/marine_art.gd")
const MOTION_VIEW = preload("res://scripts/arena_motion_view.gd")
const MUSIC = preload("res://scripts/music_director.gd")
const LIGHTING = preload("res://scripts/arena_lighting.gd")
const FACILITY = preload("res://scripts/arena_facility.gd")
const SHIELD_SHADER = preload("res://shaders/marine_shield.gdshader")
const MARINE_ART_SIZE: float = 48.0
const SHIELD_FLASH_MS: int = 220
const SHIELD_BREAK_FLASH_MS: int = 320
const CAMERA_VIEW_HEIGHT: float = 560.0
const CAMERA_VIEW_WIDTH: float = 850.0
const CAMERA_LOOK_AHEAD: float = 100.0
const INPUT_INTERVAL: float = 1.0 / 30.0
var session
var world_canvas: Node2D
var light_rig: LIGHTING
var contact_shadow: GradientTexture2D
var shield_sprites: Array[Sprite2D] = []
var shield_draw_count: int = 0
var mixer
var music = MUSIC.new()
var status: Label
var instructions: Label
var input_elapsed: float = 0.0
var last_audio_sequence: int = -1
var leave_button: Button
var rematch_button: Button
var dodge_requested: bool = false
var trigger_pressed: bool = false
var camera_position: Vector2 = Vector2.ZERO
var camera_initialized: bool = false
var display_positions: Dictionary = {}
var motion_view = MOTION_VIEW.new()
var local_aim: Vector2 = Vector2.ZERO
var spectator_id: int = -1
var objective_status: Label
var previous_shot_counts: Dictionary = {}
var previous_weapon_states: Dictionary = {}
var show_rules: bool = false
var crowd_pulse_until: int = 0
var near_miss_until: int = 0
var near_miss_point: Vector2 = Vector2.ZERO
var last_impact_sequence: int = 0
var impact_flashes: Array[Dictionary] = []
# Client-local motion samples, never written into the authority snapshot.
var marine_sample_positions: Dictionary = {}
var marine_sample_velocities: Dictionary = {}
var marine_sample_time: float = -1.0
var marine_travel: Dictionary = {}
var marine_previous_shields: Dictionary = {}
var marine_recharging: Dictionary = {}
var marine_shield_flashes: Dictionary = {}

func _ready() -> void:
	theme = HUD.create()
	texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	session = get_node("/root/GameSession")
	_setup_world_canvas()
	mixer = SFX.new()
	add_child(mixer)
	mixer.reset_arena_audio()
	var music_player := AudioStreamPlayer.new()
	music_player.bus = "Music"
	add_child(music_player)
	music.configure(self, music_player, true)
	# Pick one intensity-5 track on scene entry; it loops until exit.
	music.start()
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
	rematch_button = Button.new()
	rematch_button.text = "Rematch"
	rematch_button.position = Vector2(105.0, 48.0)
	rematch_button.focus_mode = Control.FOCUS_NONE
	rematch_button.pressed.connect(session.rematch_arena_solo)
	rematch_button.hide()
	add_child(rematch_button)
	objective_status = Label.new()
	objective_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	objective_status.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objective_status.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	objective_status.offset_top = 50.0
	objective_status.offset_bottom = 80.0
	objective_status.add_theme_font_size_override("font_size", 18)
	add_child(objective_status)
	instructions = Label.new()
	instructions.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	instructions.mouse_filter = Control.MOUSE_FILTER_IGNORE
	instructions.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	instructions.offset_top = -48.0
	instructions.offset_bottom = -8.0
	instructions.text = "WASD  Move   ·   Shift  Walk   ·   LMB  Tap / hold & release   ·   Space  Dodge   ·   E  Capture\nF1  Rules   ·   Tab  Next spectator"
	add_child(instructions)
	session.arena_changed.connect(_sync)
	_sync()
	session.call_deferred("match_scene_loaded")

# Keep the lit world on a separate canvas: screen HUD, rules, and
# floating status bars never receive CanvasModulate or combat shadows.
func _setup_world_canvas() -> void:
	var layer := CanvasLayer.new()
	layer.layer = -1
	add_child(layer)
	world_canvas = Node2D.new()
	world_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	layer.add_child(world_canvas)
	world_canvas.draw.connect(_draw_world)
	light_rig = LIGHTING.new()
	world_canvas.add_child(light_rig)
	light_rig.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	contact_shadow = LIGHTING.make_radial_texture()
	# Fixed pool: no material or node allocation in the per-frame draw path.
	for i in range(LOBBY.MAX_PLAYERS):
		var sprite := Sprite2D.new()
		var material := ShaderMaterial.new()
		material.shader = SHIELD_SHADER
		sprite.material = material
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
		sprite.z_index = 1
		sprite.hide()
		world_canvas.add_child(sprite)
		shield_sprites.append(sprite)
	_refresh_world()

func _refresh_world() -> void:
	if not is_instance_valid(world_canvas):
		return
	var factor: float = _scale_factor()
	world_canvas.position = _center() - camera_position * factor
	world_canvas.scale = Vector2.ONE * factor
	light_rig.update_lighting(session.arena, display_positions, camera_position, _local_id(), local_aim)
	world_canvas.queue_redraw()

func _exit_tree() -> void:
	music.stop()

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

func _input(event: InputEvent) -> void:
	if not is_instance_valid(session) or not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT:
		return
	var state: Dictionary = session.arena
	var own: Dictionary = state.get("marines", {}).get(_local_id(), {})
	if not get_window().has_focus() and DisplayServer.get_name() != "headless":
		if trigger_pressed:
			trigger_pressed = false
			session.request_arena_trigger(false, true)
		return
	if state.get("phase", "") != "playing" or not RULES.active(own):
		trigger_pressed = false
		return
	if event.pressed and not leave_button.get_global_rect().has_point(get_global_mouse_position()):
		trigger_pressed = true
		session.request_arena_trigger(true)
	elif not event.pressed and trigger_pressed:
		trigger_pressed = false
		session.request_arena_trigger(false)

func _unhandled_key_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.physical_keycode == KEY_SPACE:
			dodge_requested = true
		elif event.physical_keycode == KEY_TAB:
			_cycle_spectator()
		elif event.physical_keycode == KEY_F1:
			show_rules = not show_rules
			queue_redraw()

func _cycle_spectator() -> void:
	var state: Dictionary = session.arena
	var own: Dictionary = state.get("marines", {}).get(_local_id(), {})
	if own.is_empty() or str(own["status"]) not in ["exited", "dead"] or state.get("phase", "") != "playing":
		return
	var candidates: Array[int] = []
	for id in state["marines"]:
		if RULES.active(state["marines"][id]):
			candidates.append(id)
	candidates.sort()
	if not candidates.is_empty():
		spectator_id = candidates[posmod(candidates.find(spectator_id) + 1, candidates.size())]

func _camera_marine(state: Dictionary, own_id: int) -> int:
	var own: Dictionary = state["marines"].get(own_id, {})
	if state["phase"] == "finished" and int(state["winner"]) >= 0:
		return int(state["winner"])
	if own.is_empty() or RULES.active(own):
		spectator_id = -1
		return own_id
	if spectator_id >= 0 and not RULES.active(state["marines"].get(spectator_id, {})):
		spectator_id = -1
	if spectator_id < 0 and str(own["status"]) in ["exited", "dead"]:
		_cycle_spectator()
	return spectator_id if spectator_id >= 0 else own_id

func _movement_input() -> Vector2:
	if not get_window().has_focus() and DisplayServer.get_name() != "headless":
		return Vector2.ZERO
	var movement := Vector2(float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A)), float(Input.is_physical_key_pressed(KEY_S)) - float(Input.is_physical_key_pressed(KEY_W)))
	return movement.limit_length(1.0) * (RULES.WALK_FRACTION if Input.is_physical_key_pressed(KEY_SHIFT) else 1.0)

func _process(delta: float) -> void:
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
		if trigger_pressed:
			trigger_pressed = false
			session.request_arena_trigger(false, true)
		var neutral_sequence: int = session.request_arena_input(Vector2.ZERO, Vector2.ZERO, false, false, false, false)
		motion_view.sent(neutral_sequence, Vector2.ZERO, Time.get_ticks_msec() * 0.001)
		dodge_requested = false
		return
	var fire: bool = false # Reliable trigger edges are sent from _input.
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
		spectator_id = -1
		_refresh_world()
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
		var follow_id: int = _camera_marine(state, id)
		var follow: Dictionary = state["marines"].get(follow_id, own)
		var follow_pos: Vector2 = display_positions.get(follow_id, follow["position"])
		var target: Vector2 = follow_pos + (look * 0.65 if follow_id == id and RULES.active(own) and playing else Vector2.ZERO)
		camera_position = camera_position.lerp(target, 1.0 - exp(-delta * 9.0))
		var aim: Vector2 = _screen_to_world(get_local_mouse_position()) - own_pos
		if aim.length_squared() > 1.0:
			local_aim = aim.normalized()
		else:
			local_aim = own["aim"]
	mixer.set_world_view(camera_position, CAMERA_VIEW_WIDTH * 0.55, 8.0, _scale_factor())
	_refresh_world()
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
	rematch_button.visible = session.is_solo and state.get("phase", "") == "finished"
	if not is_processing() or not camera_initialized or state.is_empty():
		_refresh_world()
	if state.is_empty():
		status.text = "Shield Contest  |  Waiting for players..."
		objective_status.text = ""
		queue_redraw()
		return
	for event in state["events"]:
		var sequence: int = int(event["sequence"])
		if sequence > last_audio_sequence:
			if SFX.arena_event_audible(event, _local_id()):
				mixer.play_arena_event(sequence, str(event["kind"]))
			if str(event["kind"]) in ["marine_downed", "capture_near", "capture_denied", "last_standing", "final_ring", "victory"]:
				crowd_pulse_until = Time.get_ticks_msec() + 1600
			last_audio_sequence = sequence
	match str(state["phase"]):
		"prepare":
			status.text = "Shield Contest  |  Prepare"
		"countdown":
			status.text = "Shield Contest  |  %.0f" % ceilf(float(state["phase_left"]))
		"finished":
			var winner: int = int(state["winner"])
			status.text = "Draw" if winner < 0 else "%s wins!" % str(state["marines"][winner]["name"])
			status.text += "  |  Returning in %.0fs" % maxf(0.0, RULES.RESULT_SECONDS - float(state["result_time"]))
		_:
			status.text = "Shield Contest  |  %.0fs" % maxf(0.0, RULES.round_seconds(state) - float(state["elapsed"]))
	_update_objective_status(state)
	queue_redraw()


func _update_objective_status(state: Dictionary) -> void:
	var phase: String = state["phase"]
	var own: Dictionary = state["marines"].get(_local_id(), {})
	objective_status.modulate = Color("#f5d597")
	if phase == "finished":
		objective_status.text = "ROUND COMPLETE"
		return
	if phase != "playing":
		objective_status.text = "Module unlocks after 60 seconds" if RULES.facility_enabled(state) else "Capture the central module  |  Hold E for 5 seconds"
		return
	var candidates: Array[int] = RULES.capture_candidates(state)
	if candidates.size() > 1:
		objective_status.text = "MODULE CONTESTED"
		objective_status.modulate = Color("#ffad82")
	elif int(state["capture_id"]) >= 0:
		objective_status.text = "%s capturing  %.1f / %.0fs" % [str(state["marines"][state["capture_id"]]["name"]), float(state["capture"]), RULES.CAPTURE_SECONDS]
	elif candidates.has(_local_id()):
		objective_status.text = "Hold E to capture"
	else:
		objective_status.text = "Capture the central module"
	if RULES.facility_enabled(state):
		if str(own.get("status", "")) == "recovering":
			objective_status.text = "RESPAWNING  |  %.1fs" % float(own["respawn_left"])
			return
		if str(own.get("status", "")) == "downed":
			objective_status.text = "Returning to spawn station"
			return
		if RULES.active(own) and not RULES.objective_unlocked(state):
			objective_status.text = "MODULE LOCKED  |  %.0fs" % ceilf(FACILITY.UNLOCK_SECONDS - float(state["elapsed"]))
			return
	if not own.is_empty() and not RULES.active(own):
		if spectator_id >= 0 and state["marines"].has(spectator_id):
			objective_status.text = "Spectating %s  |  Tab: next marine" % str(state["marines"][spectator_id]["name"])
		else:
			objective_status.text = "Eliminated — evacuating automatically" if str(own["status"]) not in ["dead", "exited"] else "Eliminated — no active contestants"
	elif not RULES.facility_enabled(state) and float(state["elapsed"]) < RULES.WALL_WAIT_SECONDS:
		objective_status.text += "  |  Walls move in %.0fs" % ceilf(RULES.WALL_WAIT_SECONDS - float(state["elapsed"]))
	elif not RULES.facility_enabled(state) and float(state["half"]) > RULES.END_HALF:
		objective_status.text += "  |  Walls closing"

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
		var old_travel: float = float(marine_travel.get(id, 0.0))
		travel[id] = old_travel + displacement.length() if moving else 0.0
		if moving and floori(float(travel[id]) / 48.0) > floori(old_travel / 48.0):
			_play_arena_spatial("arena_step", pos, 0.7 if velocity.length() >= RULES.MOVE_SPEED * 0.75 else 0.4)
	marine_travel = travel
	marine_sample_positions = positions
	marine_sample_velocities = velocities
	marine_sample_time = elapsed

# Shield loss is already replicated. Compare detached scalar samples, not
# dictionary references (the host mutates its own state in place).
func _sample_shield_hits(state: Dictionary) -> void:
	if state.is_empty():
		marine_previous_shields.clear()
		marine_recharging.clear()
		marine_shield_flashes.clear()
		return
	var now: int = Time.get_ticks_msec()
	var shields: Dictionary = {}
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var shield: float = float(marine["shield"])
		var previous: float = float(marine_previous_shields.get(id, shield))
		shields[id] = shield
		var charging: bool = RULES.active(marine) and shield > previous + 0.001
		if charging and not bool(marine_recharging.get(id, false)):
			_play_arena_spatial("arena_recharge", marine["position"])
		marine_recharging[id] = charging
		if shield < previous - 0.001:
			var broken: bool = shield <= 0.0
			# Fallback for damage without a projectile impact event. Exact
			# authority impact data replaces this in _sample_impacts.
			marine_shield_flashes[id] = {"start": now, "duration": SHIELD_BREAK_FLASH_MS if broken else SHIELD_FLASH_MS, "broken": broken, "direction": Vector2.ZERO}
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

# Overlay the exact frame and recoil transform selected by _draw_marine.
# Use a separate emissive CanvasItem, leaving armor and HUD lighting intact.
func _draw_shield_shell(art: Texture2D, point: Vector2, fraction: float, flash: Dictionary, recharging: bool) -> void:
	var broken: bool = bool(flash.get("broken", false))
	if (fraction <= 0.0 and not broken) or shield_draw_count >= shield_sprites.size():
		return
	var progress: float = 0.0
	if not flash.is_empty():
		progress = clampf(float(Time.get_ticks_msec() - int(flash["start"])) / float(flash["duration"]), 0.0, 1.0)
	if broken and progress >= 1.0:
		return
	var sprite: Sprite2D = shield_sprites[shield_draw_count]
	shield_draw_count += 1
	sprite.texture = art
	sprite.position = point
	sprite.scale = Vector2.ONE * MARINE_ART_SIZE / art.get_size()
	var material: ShaderMaterial = sprite.material as ShaderMaterial
	material.set_shader_parameter("shield_fraction", clampf(fraction, 0.0, 1.0))
	material.set_shader_parameter("hit_flash", 0.0 if flash.is_empty() else 1.0 - progress)
	material.set_shader_parameter("hit_direction", flash.get("direction", Vector2.ZERO))
	material.set_shader_parameter("breaking", 1.0 if broken else 0.0)
	material.set_shader_parameter("break_progress", progress if broken else 0.0)
	material.set_shader_parameter("recharge", 1.0 if recharging else 0.0)
	sprite.show()

func _hide_unused_shields() -> void:
	for index in range(shield_draw_count, shield_sprites.size()):
		shield_sprites[index].hide()


func _sample_weapon_audio(state: Dictionary) -> void:
	if state.is_empty():
		previous_shot_counts.clear()
		previous_weapon_states.clear()
		return
	var counts: Dictionary = {}
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var point: Vector2 = marine["position"]
		if bool(marine.get("hidden", false)) or not RULES.visible_to(state, _local_id(), point):
			previous_weapon_states.erase(id)
			continue
		var old: Dictionary = previous_weapon_states.get(id, {})
		var charge: float = float(marine["charge"])
		var overheat: float = float(marine["overheat"])
		var old_charge: float = float(old.get("charge", 0.0))
		var old_overheat: float = float(old.get("overheat", 0.0))
		if charge >= 0.2 and old_charge < 0.2:
			_play_arena_spatial("arena_charge", point)
		if charge >= RULES.CHARGE_SECONDS - 0.01 and old_charge < RULES.CHARGE_SECONDS - 0.01:
			_play_arena_spatial("arena_charge_ready", point)
		if overheat > 0.0 and old_overheat <= 0.0:
			_play_arena_spatial("arena_overheat", point)
		elif overheat <= 0.0 and old_overheat > 0.0 and RULES.active(marine):
			_play_arena_spatial("arena_weapon_ready", point)
		var direction: Vector2 = marine["exit_dir"]
		var door_open: bool = direction != Vector2.ZERO and str(marine["status"]) not in ["exited", "dead"] and point.dot(direction) >= float(state["half"]) - 45.0 and absf(point.cross(direction)) < RULES.EXIT_HALF_WIDTH + 12.0
		if door_open and not bool(old.get("door", false)):
			_play_arena_spatial("arena_door", point)
		previous_weapon_states[id] = {"charge": charge, "overheat": overheat, "door": door_open}
		var count: int = int(marine.get("shots_fired", 0))
		var previous: int = int(previous_shot_counts.get(id, 0))
		counts[id] = count
		if count > previous:
			# Existing blaster MP3, through the shared spatial SFX pool. One
			# cue per received update even if multiple shots arrived together.
			var gain: float = SFX.weapon_spatial_gain(point.distance_to(camera_position), CAMERA_VIEW_WIDTH * 0.55, 8.0)
			mixer.play_cue("arena_charged_shot" if float(marine.get("last_shot_charge", 0.0)) >= 0.55 else "blaster", gain, true, point)
	previous_shot_counts = counts

func _play_arena_spatial(cue: String, point: Vector2, gain_scale: float = 1.0) -> void:
	var gain: float = SFX.weapon_spatial_gain(point.distance_to(camera_position), CAMERA_VIEW_WIDTH * 0.55, 8.0)
	mixer.play_cue(cue, gain * gain_scale, true, point)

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
		var kind: String = impact["kind"]
		if kind == "near_miss":
			var followed_id: int = spectator_id if spectator_id >= 0 else _local_id()
			if int(impact.get("recipient", -1)) == followed_id:
				_play_arena_spatial("arena_near_miss", impact["point"])
				near_miss_until = now + 220
				near_miss_point = impact["point"]
			continue
		if kind in ["shield", "shield_break"]:
			var victim: int = int(impact.get("recipient", -1))
			if state["marines"].has(victim):
				var broken: bool = kind == "shield_break"
				# Never let a late ordinary hit override a break in the same snapshot.
				if broken or float(state["marines"][victim]["shield"]) > 0.0:
					marine_shield_flashes[victim] = {"start": now, "duration": SHIELD_BREAK_FLASH_MS if broken else SHIELD_FLASH_MS, "broken": broken, "direction": impact.get("direction", Vector2.ZERO)}
		var cue: String = "arena_metal_hit"
		match kind:
			"shield": cue = "arena_shield_hit"
			"shield_break": cue = "arena_shield_break"
			"cover_break": cue = "explosion_tiny"
		_play_arena_spatial(cue, impact["point"], 0.65 if kind == "cover_break" else 1.0)
		impact_flashes.append({"point": impact["point"], "kind": kind, "start": now, "duration": 550 if kind == "cover_break" else 260})
		if impact_flashes.size() > 48:
			impact_flashes.pop_front()

func _update_impacts() -> void:
	var now: int = Time.get_ticks_msec()
	for index in range(impact_flashes.size() - 1, -1, -1):
		if now - int(impact_flashes[index]["start"]) >= int(impact_flashes[index]["duration"]):
			impact_flashes.remove_at(index)

func _draw_impacts() -> void:
	var now: int = Time.get_ticks_msec()
	for impact in impact_flashes:
		var age: float = clampf(float(now - int(impact["start"])) / float(impact["duration"]), 0.0, 1.0)
		var point: Vector2 = impact["point"]
		var tint: Color = Color("#83eaff") if impact["kind"] in ["shield", "shield_break"] else Color("#ffd49a")
		var breaking: bool = impact["kind"] == "cover_break"
		var count: int = 12 if breaking else 6
		for i in range(count):
			var direction: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / float(count) + age * 0.3)
			var spark: Vector2 = point + direction * (4.0 + age * (45.0 if breaking else 19.0))
			world_canvas.draw_line(spark, spark + direction * (5.0 * (1.0 - age)), Color(tint, 1.0 - age), 2.0, true)
		world_canvas.draw_circle(point, 3.0 + age * 8.0, Color(tint, (1.0 - age) * 0.3))

func _draw_world() -> void:
	shield_draw_count = 0
	world_canvas.draw_rect(Rect2(Vector2(-1400.0, -1400.0), Vector2(2800.0, 2800.0)), Color("#0a111d"))
	if not is_instance_valid(session) or session.arena.is_empty():
		_hide_unused_shields()
		return
	var state: Dictionary = session.arena
	var half: float = float(state["half"])
	_draw_stadium(state, half)
	_draw_recharge_pads(state)
	_draw_contact_shadows(state)
	_draw_cover(state)
	for pickup in state.get("equipment", []):
		var point: Vector2 = pickup["position"]
		if not RULES.visible_to(state, _local_id(), point):
			continue
		var tint: Color = Color("#ff9470") if pickup["kind"] == "damage" else (Color("#83e9a1") if pickup["kind"] == "speed" else Color("#79cfff"))
		world_canvas.draw_circle(point, 15.0, Color(0.05, 0.09, 0.14, 0.95))
		world_canvas.draw_arc(point, 15.0, 0.0, TAU, 24, tint, 2.0, true)
		world_canvas.draw_string(get_theme_default_font(), point + Vector2(-10, 5), str({"damage": "DM", "speed": "MV", "cooling": "HT", "shield": "SH", "dodge": "RL", "projectile": "PL", "charge": "CH"}.get(pickup["kind"], "?")), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)
	for shot in state["shots"]:
		var point: Vector2 = shot["position"]
		if not RULES.visible_to(state, _local_id(), point):
			continue
		var direction: Vector2 = (shot["velocity"] as Vector2).normalized()
		var travelled: float = maxf(0.0, (RULES.SHOT_LIFETIME - float(shot["life"])) * RULES.SHOT_SPEED)
		var tail: Vector2 = point - direction * minf(24.0, travelled)
		world_canvas.draw_line(tail, point, Color(0.16, 0.73, 1.0, 0.25), 11.0, true)
		world_canvas.draw_line(tail, point, Color("#69d9ff"), 3.0, true)
		var charge: float = float(shot.get("charge", 0.0))
		world_canvas.draw_circle(point, 6.5 + charge * 5.0, Color(0.25, 0.76, 1.0, 0.35))
		world_canvas.draw_circle(point, 3.5 + charge * 3.0, Color("#d9fcff"))
	var marines: Dictionary = state["marines"]
	var ordered: Array = marines.keys()
	ordered.sort_custom(func(a: int, b: int) -> bool:
		var ay: float = (marines[a]["position"] as Vector2).y
		var by: float = (marines[b]["position"] as Vector2).y
		return a < b if ay == by else ay < by)
	var local_id: int = _local_id()
	for id in ordered:
		if bool(marines[id].get("hidden", false)) or (id != local_id and not RULES.visible_to(state, local_id, marines[id]["position"])):
			continue
		var shown: Vector2 = display_positions.get(id, marines[id]["position"])
		_draw_marine(state, id, marines[id], shown, id == local_id, state["phase"] == "playing", id == int(state["capture_id"]), marine_sample_velocities.get(id, Vector2.ZERO), float(marine_travel.get(id, 0.0)), marine_shield_flashes.get(id, {}))
	_hide_unused_shields()
	_draw_impacts()

func _draw() -> void:
	if not is_instance_valid(session) or session.arena.is_empty():
		return
	var state: Dictionary = session.arena
	var factor: float = _scale_factor()
	var local_id: int = _local_id()
	# Draw overhead meters in a separate unlit pass, at the exact same
	# interpolated/predicted marine positions as the lit world sprites.
	draw_set_transform(_center() - camera_position * factor, 0.0, Vector2.ONE * factor)
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		if str(marine["status"]) == "exited":
			continue
		var pos: Vector2 = display_positions.get(id, marine["position"])
		_draw_meter(Rect2(pos + Vector2(-19, 25), Vector2(38, 5)), float(marine["shield"]) / RULES.max_shield(marine), Color("#69d9ff"))
		_draw_meter(Rect2(pos + Vector2(-19, 32), Vector2(38, 5)), float(marine["hp"]) / RULES.MAX_HP, _health_color(float(marine["hp"]) / RULES.MAX_HP))
	draw_set_transform(Vector2.ZERO)
	_draw_reticle(state, local_id)
	_draw_objective_marker(state, local_id)
	_draw_roster(state, local_id)
	_draw_near_miss(state, local_id)
	_draw_weapon_hud(state, local_id)
	_draw_rules_and_ceremony(state)

# Original procedural placeholder art; no external assets or gameplay geometry.
func _draw_stadium(state: Dictionary, half: float) -> void:
	if RULES.facility_enabled(state):
		_draw_facility(state)
		_draw_module(state)
		return
	var outer: float = RULES.START_HALF
	world_canvas.draw_colored_polygon(RULES.polygon(outer + 145.0), Color("#0e1823"))
	for tier in range(3):
		var distance: float = outer + 35.0 + float(tier) * 29.0
		var ring: PackedVector2Array = RULES.polygon(distance)
		ring.append(ring[0])
		world_canvas.draw_polyline(ring, Color("#30404d"), 17.0, true)
		for normal in RULES.WALL_NORMALS:
			var tangent: Vector2 = normal.rotated(PI * 0.5)
			var seats: int = floori((RULES.wall_extent(distance) - 10.0) / 25.0)
			for seat in range(-seats, seats + 1):
				var seat_pos: Vector2 = normal * distance + tangent * float(seat) * 25.0
				var tint: Color = Color("#9b967d") if posmod(seat + tier, 5) == 0 else Color("#536a7a")
				if Time.get_ticks_msec() < crowd_pulse_until and posmod(seat + tier + int(Time.get_ticks_msec() / 100), 4) == 0:
					tint = Color("#f5d597")
				world_canvas.draw_circle(seat_pos, 3.5, tint)
	world_canvas.draw_colored_polygon(RULES.polygon(outer), Color("#172431"))
	world_canvas.draw_colored_polygon(RULES.polygon(half), Color("#2b3a45"))
	_draw_arena_lighting(state, half)
	for i in range(-8, 9):
		var axis: float = float(i) * 55.0
		if absf(axis) < half:
			# On an axis-aligned grid the diagonal faces clip the line ends.
			var extent: float = minf(half, half * sqrt(2.0) - absf(axis))
			world_canvas.draw_line(Vector2(axis, -extent), Vector2(axis, extent), Color("#364957"), 1.0)
			world_canvas.draw_line(Vector2(-extent, axis), Vector2(extent, axis), Color("#364957"), 1.0)
	for normal in RULES.WALL_NORMALS:
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var stripes: int = maxi(0, floori((RULES.wall_extent(half - 12.0) - 12.0) / 32.0))
		for stripe in range(-stripes, stripes + 1):
			var offset: float = float(stripe) * 32.0
			var point: Vector2 = normal * (half - 12.0) + tangent * offset
			world_canvas.draw_line(point - tangent * 7.0, point + tangent * 7.0 + normal * 6.0, Color("#c99b52"), 3.0)
	# Embedded lane strips and numbered gates give the stadium spatial identity.
	for index in range(RULES.WALL_COUNT):
		var normal: Vector2 = RULES.WALL_NORMALS[index]
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		for side in [-1.0, 1.0]:
			var lane_offset: Vector2 = tangent * side * 19.0
			world_canvas.draw_line(normal * (RULES.CAPTURE_RADIUS + 22.0) + lane_offset, normal * (half - 18.0) + lane_offset, Color("#657179"), 1.5, true)
		if half > 360.0:
			var gate: Vector2 = normal * (half - 30.0)
			world_canvas.draw_line(gate - tangent * 29.0, gate + tangent * 29.0, Color("#96b3c3"), 3.0, true)
			world_canvas.draw_string(get_theme_default_font(), gate + Vector2(-5.0, 6.0), str(index + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color("#b7ced9"))
	_draw_walls(state, half)
	_draw_module(state)

func _draw_module(state: Dictionary) -> void:
	var candidates: Array[int] = RULES.capture_candidates(state)
	var contested: bool = candidates.size() > 1
	var module_color: Color = Color("#ef805e") if contested else (Color("#d6b66f") if RULES.objective_unlocked(state) else Color("#637481"))
	if int(state["capture_id"]) >= 0:
		module_color = LOBBY.EMPIRE_COLORS[int(state["marines"][state["capture_id"]]["color"])]
	world_canvas.draw_circle(Vector2.ZERO, RULES.CAPTURE_RADIUS, Color("#403e33"))
	world_canvas.draw_arc(Vector2.ZERO, RULES.CAPTURE_RADIUS, 0.0, TAU, 64, module_color, 3.5, true)
	# Layered mechanical pedestal, animated energy core and eight illuminated latches.
	var pulse: float = 0.7 + 0.3 * sin(float(Time.get_ticks_msec()) * 0.005)
	var progress: float = clampf(float(state["capture"]) / RULES.CAPTURE_SECONDS, 0.0, 1.0)
	world_canvas.draw_colored_polygon(RULES.polygon(32.0), Color("#101820"))
	world_canvas.draw_colored_polygon(RULES.polygon(28.0), Color("#536573"))
	world_canvas.draw_colored_polygon(RULES.polygon(23.0), Color("#15232f"))
	for i in range(8):
		var normal: Vector2 = RULES.WALL_NORMALS[i]
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var latch: Vector2 = normal * 27.0
		world_canvas.draw_line(latch - tangent * 5.0, latch + tangent * 5.0, Color("#0a111a"), 6.0, true)
		world_canvas.draw_line(latch - tangent * 4.0, latch + tangent * 4.0, module_color if float(i) / 8.0 < progress else Color("#80939e"), 2.0, true)
	world_canvas.draw_circle(Vector2.ZERO, 19.0, Color(module_color, 0.12 * pulse))
	world_canvas.draw_arc(Vector2.ZERO, 17.0, float(Time.get_ticks_msec()) * 0.001, float(Time.get_ticks_msec()) * 0.001 + PI * 1.55, 32, Color(module_color, pulse), 2.5, true)
	world_canvas.draw_circle(Vector2.ZERO, 10.0 + pulse * 2.0, Color(module_color, 0.8))
	world_canvas.draw_circle(Vector2.ZERO, 5.0, Color("#fff4d9"))
	if float(state["capture"]) > 0.0:
		world_canvas.draw_arc(Vector2.ZERO, RULES.CAPTURE_RADIUS + 7.0, -PI * 0.5, -PI * 0.5 + TAU * float(state["capture"]) / RULES.CAPTURE_SECONDS, 48, module_color, 5.0, true)

# Decorative floor lighting and gate machinery only; no physical geometry.
func _draw_arena_lighting(state: Dictionary, half: float) -> void:
	var pressure: float = clampf((RULES.START_HALF - half) / (RULES.START_HALF - RULES.END_HALF), 0.0, 1.0)
	for i in range(RULES.WALL_COUNT):
		var normal: Vector2 = RULES.WALL_NORMALS[i]
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var light_color: Color = Color("#5dbed8").lerp(Color("#f57d4d"), pressure)
		var gate: Vector2 = normal * (half - 8.0)
		world_canvas.draw_colored_polygon(PackedVector2Array([gate - tangent * 26.0, gate + tangent * 26.0, normal * (half - 85.0) + tangent * 48.0, normal * (half - 85.0) - tangent * 48.0]), Color(light_color, 0.055))
		for side in [-1.0, 1.0]:
			var panel: Vector2 = gate + tangent * side * (RULES.EXIT_HALF_WIDTH + 9.0)
			world_canvas.draw_line(panel - normal * 10.0, panel + normal * 9.0, Color("#101922"), 9.0, true)
			world_canvas.draw_line(panel - normal * 7.0, panel + normal * 7.0, light_color, 2.0, true)
		var beam_pos: Vector2 = normal * (half - 50.0)
		world_canvas.draw_arc(beam_pos, 18.0, 0.0, TAU, 24, Color(light_color, 0.18), 1.5, true)
	if state["phase"] == "finished" and int(state["winner"]) >= 0:
		var winner: Dictionary = state["marines"][state["winner"]]
		var point: Vector2 = winner["position"]
		var tint: Color = LOBBY.EMPIRE_COLORS[int(winner["color"])]
		world_canvas.draw_circle(point, 70.0, Color(tint, 0.13))
		world_canvas.draw_arc(point, 55.0 + 4.0 * sin(float(Time.get_ticks_msec()) * 0.006), 0.0, TAU, 48, Color(tint, 0.85), 3.0, true)
	elif state["phase"] in ["prepare", "countdown"]:
		for marine in state["marines"].values():
			var point: Vector2 = marine["position"]
			var tint: Color = LOBBY.EMPIRE_COLORS[int(marine["color"])]
			world_canvas.draw_circle(point, 48.0, Color(tint, 0.10))
			world_canvas.draw_arc(point, 46.0, 0.0, TAU, 32, Color(tint, 0.55), 2.0, true)

func _draw_facility(state: Dictionary) -> void:
	world_canvas.draw_colored_polygon(RULES.polygon(FACILITY.HALF), Color("#253744"))
	for i in range(FACILITY.SECTORS):
		var n: Vector2 = FACILITY.axis(i)
		var tangent: Vector2 = n.orthogonal()
		var bay: Vector2 = FACILITY.spawn_position(i)
		world_canvas.draw_colored_polygon(PackedVector2Array([n * 548.0 - tangent * 180.0, n * 548.0 + tangent * 180.0, n * 760.0 + tangent * 295.0, n * 760.0 - tangent * 295.0]), Color("#304653"))
		world_canvas.draw_circle(bay, FACILITY.SAFE_RADIUS, Color("#214b4f"))
		world_canvas.draw_arc(bay, FACILITY.SAFE_RADIUS, 0.0, TAU, 48, Color("#6aaea9"), 2.0, true)
		world_canvas.draw_string(get_theme_default_font(), bay + Vector2(-25.0, -48.0), "BAY %02d" % (i + 1), HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color("#a8d8d6"))
		for radius in [170.0, 450.0]:
			world_canvas.draw_line(n * radius, FACILITY.axis(i + 1) * radius, Color("#4e6873"), 3.0, true)
	var walls: Array[Dictionary] = FACILITY.segments()
	for i in range(walls.size()):
		var wall: Dictionary = walls[i]
		var a: Vector2 = wall["a"]
		var b: Vector2 = wall["b"]
		if bool(wall["door"]) and FACILITY.door_open(state, i):
			world_canvas.draw_line(a, b, Color("#72d6b4"), 2.0, true)
			continue
		world_canvas.draw_line(a, b, Color("#101b25"), FACILITY.WALL_WIDTH, true)
		world_canvas.draw_line(a, b, Color("#be9863") if bool(wall["door"]) else Color("#728c9b"), 4.0, true)
	var outer: PackedVector2Array = RULES.polygon(FACILITY.HALF)
	outer.append(outer[0])
	world_canvas.draw_polyline(outer, Color("#718b98"), FACILITY.WALL_WIDTH, true)

func _draw_recharge_pads(state: Dictionary) -> void:
	var enabled: bool = RULES.recharge_pads_active(state)
	var radius: float = FACILITY.STATION_RADIUS if RULES.facility_enabled(state) else RULES.RECHARGE_PAD_RADIUS
	for index in range(RULES.WALL_COUNT):
		var point: Vector2 = RULES.recharge_pad_position(index, state)
		var tint: Color = Color("#71e9ca") if enabled else Color("#62727b")
		if enabled and float(state["half"]) < RULES.RECHARGE_PAD_RETRACT_HALF + 24.0:
			tint = Color("#e8a45e")
		world_canvas.draw_circle(point, radius + 3.0, Color("#13252d"))
		world_canvas.draw_circle(point, radius, Color(tint, 0.12))
		world_canvas.draw_arc(point, radius, 0.0, TAU, 40, tint, 2.0, true)
		world_canvas.draw_line(point - Vector2(10, 0), point + Vector2(10, 0), tint, 3.0, true)
		world_canvas.draw_line(point - Vector2(0, 10), point + Vector2(0, 10), tint, 3.0, true)
		if enabled:
			var pulse: float = fposmod(float(state["elapsed"]) * 0.7, 1.0)
			world_canvas.draw_arc(point, radius * (0.5 + 0.5 * pulse), 0.0, TAU, 32, Color(tint, (1.0 - pulse) * 0.5), 2.0, true)

# Short, soft contact shadows ground the sprites/posts even in ambient light.
# The actual long cast shadows come from the world LightOccluder2D geometry.
func _draw_contact_shadows(state: Dictionary) -> void:
	if contact_shadow == null:
		return
	for i in range(RULES.COVER_COUNT):
		if not RULES.cover_solid(state, i):
			continue
		var radius: float = RULES.cover_radius(i) + 15.0
		var point: Vector2 = RULES.cover_position(state, i) + Vector2(3.0, 5.0)
		world_canvas.draw_texture_rect(contact_shadow, Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false, Color(0.0, 0.0, 0.0, 0.64))
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		if str(marine["status"]) == "exited" or bool(marine.get("hidden", false)) or not RULES.visible_to(state, _local_id(), marine["position"]):
			continue
		var point: Vector2 = display_positions.get(id, marine["position"])
		var extent := Vector2(24.0, 18.0) if str(marine["status"]) != "dead" else Vector2(27.0, 12.0)
		world_canvas.draw_texture_rect(contact_shadow, Rect2(point + Vector2(2.0, 5.0) - extent, extent * 2.0), false, Color(0.0, 0.0, 0.0, 0.60))

func _draw_cover(state: Dictionary) -> void:
	if RULES.facility_enabled(state):
		return
	if RULES.cover_active(state):
		var track_radius: float = RULES.COVER_CENTERS[0].length()
		world_canvas.draw_arc(Vector2.ZERO, track_radius, 0.0, TAU, 96, Color("#5b6972"), 3.0, true)
		world_canvas.draw_arc(Vector2.ZERO, track_radius - 5.0, 0.0, TAU, 96, Color("#394c59"), 1.5, true)
	for index in range(RULES.COVER_COUNT):
		var retract_half: float = RULES.COVER_RETRACT_HALF if index < RULES.WALL_COUNT else RULES.OUTER_COVER_RETRACT_HALF
		var hp_fraction: float = float(state["cover_hp"][index]) / float(RULES.cover_max_hp(index))
		_draw_cover_post(RULES.cover_position(state, index), RULES.cover_radius(index), RULES.cover_solid(state, index), float(state["half"]) < retract_half + 24.0 or (index < RULES.WALL_COUNT and bool(state["cover_paused"])), hp_fraction)

func _draw_cover_post(center: Vector2, radius: float, enabled: bool, retracting: bool, hp_fraction: float) -> void:
	world_canvas.draw_circle(center, radius + 4.0, Color("#14202a"))
	world_canvas.draw_arc(center, radius + 3.0, 0.0, TAU, 36, Color("#556673"), 2.0, true)
	if hp_fraction <= 0.0:
		for index in range(5):
			var offset: Vector2 = Vector2.RIGHT.rotated(TAU * float(index) / 5.0) * radius * 0.68
			world_canvas.draw_line(center + offset * 0.45, center + offset, Color("#786957"), 5.0, true)
		return
	if not enabled:
		world_canvas.draw_circle(center, radius - 2.0, Color("#344450"))
		world_canvas.draw_line(center - Vector2(11, 0), center + Vector2(11, 0), Color("#788d99"), 2.0)
		return
	world_canvas.draw_circle(center, radius, Color("#63717c"))
	world_canvas.draw_circle(center, radius - 6.0, Color("#273947"))
	world_canvas.draw_arc(center, radius - 3.0, PI, TAU, 24, Color("#a4b6bd"), 4.0, true)
	for i in range(4):
		var bolt: Vector2 = center + Vector2.RIGHT.rotated(PI * 0.5 * float(i) + PI * 0.25) * radius * 0.63
		world_canvas.draw_circle(bolt, 3.0, Color("#c1cbd0"))
	world_canvas.draw_arc(center, radius * 0.45, 0.0, TAU, 24, Color("#e9944a") if retracting else Color("#8aabbb"), 2.0, true)
	if hp_fraction < 1.0:
		world_canvas.draw_arc(center, radius + 5.0, -PI * 0.5, -PI * 0.5 + TAU * hp_fraction, 32, Color("#e9b566"), 3.0, true)

func _draw_objective_marker(state: Dictionary, id: int) -> void:
	var own: Dictionary = state["marines"].get(id, {})
	if own.is_empty() or not RULES.active(own) or state["phase"] != "playing":
		return
	var target: Vector2 = _center() - camera_position * _scale_factor()
	var inset := Rect2(Vector2(48.0, 100.0), (size - Vector2(96.0, 168.0)).max(Vector2.ONE))
	if inset.has_point(target):
		return
	var point: Vector2 = target.clamp(inset.position, inset.end)
	var heading: Vector2 = (target - _center()).normalized()
	var tangent: Vector2 = heading.rotated(PI * 0.5)
	draw_colored_polygon(PackedVector2Array([point + heading * 10.0, point - heading * 6.0 + tangent * 7.0, point - heading * 6.0 - tangent * 7.0]), Color("#ffd995"))

func _draw_reticle(state: Dictionary, id: int) -> void:
	var marine: Dictionary = state["marines"].get(id, {})
	if marine.is_empty() or not RULES.active(marine) or state["phase"] != "playing":
		return
	var cursor: Vector2 = get_local_mouse_position()
	if leave_button.get_global_rect().has_point(get_global_mouse_position()):
		return
	var ready: bool = float(marine["shot_cd"]) <= 0.0 and float(marine["dodge"]) <= 0.0 and float(marine["overheat"]) <= 0.0
	var tint: Color = Color("#d7f6ff") if ready else Color("#8499a6")
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		draw_line(cursor + direction * 5.0, cursor + direction * 10.0, tint, 1.5, true)
	draw_arc(cursor, 13.0, -PI * 0.5, -PI * 0.5 + TAU * clampf(1.0 - float(marine["dodge_cd"]) / RULES.DODGE_COOLDOWN, 0.0, 1.0), 32, Color("#69d9ff"), 1.5, true)

	_draw_meter(Rect2(cursor + Vector2(-24, 20), Vector2(48, 5)), float(marine["charge"]) / RULES.CHARGE_SECONDS, Color("#69d9ff"))
	_draw_meter(Rect2(cursor + Vector2(-24, 27), Vector2(48, 5)), float(marine["heat"]) / RULES.HEAT_MAX, Color("#ff7556") if float(marine["overheat"]) > 0.0 else Color("#e4ba69"))
	if float(marine["overheat"]) > 0.0:
		draw_string(get_theme_default_font(), cursor + Vector2(-42, 46), "HOT %.1fs" % float(marine["overheat"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#ff7556"))

func _draw_walls(state: Dictionary, half: float) -> void:
	var closing: bool = state["phase"] == "playing" and float(state["elapsed"]) >= RULES.WALL_WAIT_SECONDS and half > RULES.END_HALF
	var pulse: float = 0.5 + 0.5 * sin(float(state["elapsed"]) * 8.0)
	var wall_color: Color = Color("#d19356").lerp(Color("#ff8355"), pulse) if closing else Color("#d19356")
	var extent: float = RULES.wall_extent(half)
	for normal in RULES.WALL_NORMALS:
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		if LIGHTING.door_open(state, normal):
			world_canvas.draw_line(normal * half - tangent * extent, normal * half - tangent * RULES.EXIT_HALF_WIDTH, wall_color, 7.0, true)
			world_canvas.draw_line(normal * half + tangent * RULES.EXIT_HALF_WIDTH, normal * half + tangent * extent, wall_color, 7.0, true)
			world_canvas.draw_line(normal * (half + 5.0) - tangent * RULES.EXIT_HALF_WIDTH, normal * (half + 5.0) + tangent * RULES.EXIT_HALF_WIDTH, Color("#7bdfb2"), 3.0, true)
		else:
			world_canvas.draw_line(normal * half - tangent * extent, normal * half + tangent * extent, wall_color, 7.0, true)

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
		pose = "kneeling" if exit_dir == Vector2.ZERO or marine_status == "recovering" else ("walking" if playing else "Idle")
		if velocity.length_squared() > 16.0:
			facing = velocity.normalized()
		elif exit_dir != Vector2.ZERO:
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
	world_canvas.draw_circle(pos, r + 3.0, Color(tint, 0.22))
	world_canvas.draw_arc(pos, r + 3.0, 0.0, TAU, 32, tint, 2.5, true)
	if alive:
		var muzzle: Vector2 = pos + aim * RULES.MUZZLE_OFFSET
		var sight_end: Vector2 = RULES.aim_end(state, id, pos, aim)
		if (sight_end - pos).dot(aim) < RULES.MUZZLE_OFFSET:
			muzzle = sight_end
		world_canvas.draw_line(muzzle, sight_end, Color(tint, 0.38 if local else 0.20), 1.0, true)
		if float(marine["charge"]) > 0.0:
			var charge: float = float(marine["charge"]) / RULES.CHARGE_SECONDS
			world_canvas.draw_circle(muzzle, 4.0 + charge * 9.0, Color(0.25, 0.8, 1.0, 0.3 + charge * 0.35))
			world_canvas.draw_circle(muzzle, 2.0 + charge * 4.0, Color("#d9fcff"))
		if shooting:
			var flash_alpha: float = clampf((float(marine["shot_cd"]) - RULES.SHOT_INTERVAL + 0.14) / 0.14, 0.0, 1.0)
			world_canvas.draw_circle(muzzle, 10.0, Color(0.30, 0.82, 1.0, flash_alpha * 0.35))
			world_canvas.draw_line(muzzle - aim * 3.0, muzzle + aim * 12.0, Color(0.86, 0.98, 1.0, flash_alpha), 5.0, true)
	if dodging:
		var roll_direction: Vector2 = marine["dodge_dir"]
		for i in range(3):
			var trail: Vector2 = pos - roll_direction * (14.0 + float(i) * 11.0)
			world_canvas.draw_arc(trail, r + 3.0, roll_direction.angle() + PI * 0.55, roll_direction.angle() + PI * 1.45, 16, Color(tint, 0.42 - float(i) * 0.12), 2.0, true)
		world_canvas.draw_arc(pos, r + 12.0, 0.0, TAU, 24, Color.WHITE, 2.0, true)
	if local:
		world_canvas.draw_arc(pos, r + 15.0, 0.0, TAU, 32, Color.WHITE, 1.5, true)
	var art: Texture2D = MARINE_ART.texture_for(MARINE_ART.locomotion_pose(pose, travel), facing)
	var art_size: Vector2 = Vector2.ONE * MARINE_ART_SIZE
	var recoil: Vector2 = -aim * (3.0 * clampf((float(marine["shot_cd"]) - RULES.SHOT_INTERVAL + 0.1) / 0.1, 0.0, 1.0)) if shooting else Vector2.ZERO
	world_canvas.draw_texture_rect(art, Rect2(pos + recoil - art_size * 0.5, art_size), false)
	_draw_shield_shell(art, pos + recoil, float(marine["shield"]) / RULES.max_shield(marine) if alive else 0.0, shield_flash, alive and bool(marine_recharging.get(id, false)))

# Both roster and world meters use actual replicated fractions; no predicted damage.
func _health_color(fraction: float) -> Color:
	return Color("#f07869") if fraction < 0.5 else (Color("#e4ba69") if fraction < 0.75 else Color("#79d498"))

func _draw_meter(rect: Rect2, fraction: float, tint: Color) -> void:
	draw_rect(rect, Color("#080f17"))
	var inner := rect.grow(-1.0)
	var fill_width: float = inner.size.x * clampf(fraction, 0.0, 1.0)
	if fill_width > 0.0:
		draw_rect(Rect2(inner.position, Vector2(fill_width, inner.size.y)), tint)
	draw_rect(rect, Color("#405361"), false, 1.0)

func _draw_roster(state: Dictionary, own_id: int) -> void:
	var marines: Dictionary = state["marines"]
	if marines.is_empty():
		return
	var ids: Array = marines.keys()
	ids.sort()
	if ids.has(own_id):
		ids.erase(own_id)
		ids.push_front(own_id)
	var finished: bool = state["phase"] == "finished"
	var width: float = minf(280.0, maxf(170.0, size.x * 0.30))
	var row_height: float = 64.0 if finished else 46.0
	var available: float = maxf(0.0, size.y - 150.0)
	# Results can use a second column without hiding the combat view during play.
	var columns: int = 2 if finished and float(ids.size()) * row_height + 24.0 > available and size.x >= width * 2.0 + 40.0 else 1
	var rows: int = ceili(float(ids.size()) / float(columns))
	row_height = minf(row_height, maxf(34.0, (available - 24.0) / float(rows)))
	var origin := Vector2(16.0, 92.0)
	var font: Font = get_theme_default_font()
	draw_rect(Rect2(origin, Vector2(width * columns + 4.0 * (columns - 1), 24.0 + row_height * rows)), Color("#101a26dd"))
	draw_string(font, origin + Vector2(9.0, 16.0), "CONTESTANTS   /   SHIELD  •  HP", HORIZONTAL_ALIGNMENT_LEFT, width - 18.0, 12, Color("#a8c2d0"))
	for index in range(ids.size()):
		var id: int = ids[index]
		var marine: Dictionary = marines[id]
		var x: float = origin.x + float(floori(float(index) / float(rows))) * (width + 4.0)
		var y: float = origin.y + 24.0 + float(index % rows) * row_height
		var tint: Color = LOBBY.EMPIRE_COLORS[int(marine["color"])]
		var local: bool = id == own_id
		var row_rect := Rect2(Vector2(x, y), Vector2(width, row_height))
		draw_rect(row_rect, Color("#23374b") if local else Color("#172430"))
		draw_rect(Rect2(row_rect.position, Vector2(3.0, row_height - 1.0)), tint)
		var label_text: String = str(marine["name"]) + (" (you)" if local else "")
		var tag: String = str(marine["status"]).capitalize() if not RULES.active(marine) else ""
		if int(marine["foul"]) > 0:
			var foul_label: String = ["", "Warning", "Foul", "Very foul"][int(marine["foul"])]
			tag = foul_label if RULES.active(marine) else ("DQ · " + foul_label if str(marine["status"]) == "disqualified" else str(marine["status"]).capitalize())
		elif id == int(state["winner"]) and finished:
			tag = "Winner"
		elif id == int(state["capture_id"]) and not finished:
			tag = "Capturing"
		elif local and RULES.active(marine):
			if float(marine["overheat"]) > 0.0:
				tag = "Hot %.1fs" % float(marine["overheat"])
			elif RULES.recharge_pad_at(state, marine["position"]) >= 0:
				tag = "Recharge" if RULES.shield_recharge_rate(state, marine) > 0.0 else "Pad delay"
			else:
				tag = "Roll ready" if float(marine["dodge_cd"]) <= 0.0 else "Roll %.1fs" % float(marine["dodge_cd"])
		var tag_width: float = minf(width * 0.45, font.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 4.0)
		draw_string(font, Vector2(x + 9.0, y + 14.0), label_text, HORIZONTAL_ALIGNMENT_LEFT, width - tag_width - 20.0, 13, tint.lightened(0.3))
		if not tag.is_empty():
			draw_string(font, Vector2(x + width - tag_width - 7.0, y + 14.0), tag, HORIZONTAL_ALIGNMENT_RIGHT, tag_width, 11, Color("#f2bd89") if int(marine["foul"]) > 0 else Color("#d3dce4"))
		var shield_fraction: float = float(marine["shield"]) / RULES.max_shield(marine)
		var hp_fraction: float = float(marine["hp"]) / RULES.MAX_HP
		_draw_meter(Rect2(Vector2(x + 9.0, y + 18.0), Vector2(width - 18.0, 6.0)), shield_fraction, Color("#69d9ff"))
		_draw_meter(Rect2(Vector2(x + 9.0, y + 26.0), Vector2(width - 18.0, 6.0)), hp_fraction, _health_color(hp_fraction))
		if finished and row_height >= 46.0:
			var accuracy: float = 100.0 * float(marine["shots_hit"]) / maxf(1.0, float(marine["shots_fired"]))
			draw_string(font, Vector2(x + 9.0, y + 44.0), "%.0f dmg  •  %d downs  •  %.0f%% hits" % [float(marine["shield_damage"]), int(marine["downs"]), accuracy], HORIZONTAL_ALIGNMENT_LEFT, width - 18.0, 11, Color("#c3d1da"))
			if row_height >= 55.0:
				draw_string(font, Vector2(x + 9.0, y + 53.0), "Best %.1fs  •  %d rolls" % [float(marine["best_capture"]), int(marine["dodges"])], HORIZONTAL_ALIGNMENT_LEFT, width - 18.0, 11, Color("#a8c2d0"))

func _draw_weapon_hud(state: Dictionary, id: int) -> void:
	var marine: Dictionary = state["marines"].get(id, {})
	if state["phase"] != "playing" or not RULES.active(marine):
		return
	var width: float = minf(310.0, size.x - 32.0)
	var origin := Vector2((size.x - width) * 0.5, size.y - 107.0)
	var upgrades: Array = marine.get("upgrades", [])
	draw_string(get_theme_default_font(), origin + Vector2(0, -23), "Shield +%d%%  Roll +%d%%  Plasma +%d%%  Charge +%d%%" % [upgrades.count("shield") * 10, upgrades.count("dodge") * 10, upgrades.count("projectile") * 10, upgrades.count("charge") * 10], HORIZONTAL_ALIGNMENT_CENTER, width, 11, Color("#c9e5f0"))
	draw_string(get_theme_default_font(), origin + Vector2(0, -8), "Damage +%d%%   Speed +%d%%   Cooling +%d%%" % [upgrades.count("damage") * 10, upgrades.count("speed") * 10, upgrades.count("cooling") * 10], HORIZONTAL_ALIGNMENT_CENTER, width, 12, Color("#c9e5f0"))
	var hot: bool = float(marine["overheat"]) > 0.0
	draw_rect(Rect2(origin, Vector2(width, 52.0)), Color("#101a26e8"))
	var font: Font = get_theme_default_font()
	draw_string(font, origin + Vector2(8, 15), "CHARGE", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#a6d9ef"))
	draw_string(font, origin + Vector2(8, 35), "HEAT", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#f0ba83"))
	_draw_meter(Rect2(origin + Vector2(77, 6), Vector2(width - 85.0, 11.0)), float(marine["charge"]) / RULES.CHARGE_SECONDS, Color("#69d9ff"))
	_draw_meter(Rect2(origin + Vector2(77, 26), Vector2(width - 85.0, 11.0)), float(marine["heat"]) / RULES.HEAT_MAX, Color("#f07869") if hot else Color("#e4ba69"))
	if hot:
		draw_string(font, origin + Vector2(77, 48), "OVERHEATED  %.1fs" % float(marine["overheat"]), HORIZONTAL_ALIGNMENT_LEFT, width - 85.0, 10, Color("#ff8f79"))
	elif float(marine["charge"]) >= RULES.CHARGE_SECONDS - 0.01:
		draw_string(font, origin + Vector2(77, 48), "FULL CHARGE — RELEASE", HORIZONTAL_ALIGNMENT_LEFT, width - 85.0, 10, Color("#b1ecff"))
func _draw_near_miss(state: Dictionary, own_id: int) -> void:
	var remaining: int = near_miss_until - Time.get_ticks_msec()
	if remaining <= 0:
		return
	var followed_id: int = spectator_id if spectator_id >= 0 else own_id
	var marine: Dictionary = state["marines"].get(followed_id, {})
	if not RULES.active(marine):
		return
	var point: Vector2 = marine["position"]
	var angle: float = (near_miss_point - point).angle()
	draw_arc(_center(), minf(size.x, size.y) * 0.33, angle - 0.4, angle + 0.4, 32, Color(1.0, 0.74, 0.40, 0.48 * float(remaining) / 220.0), 2.0, true)

func _draw_rules_and_ceremony(state: Dictionary) -> void:
	var phase: String = state["phase"]
	var font: Font = get_theme_default_font()
	if phase == "finished":
		var winner: int = int(state["winner"])
		var title: String = "NO VICTOR — DRAW" if winner < 0 else str(state["marines"][winner]["name"]).to_upper() + " WINS"
		var tint: Color = Color("#f5d597") if winner < 0 else LOBBY.EMPIRE_COLORS[int(state["marines"][winner]["color"])]
		var width: float = minf(410.0, size.x - 32.0)
		var origin := Vector2((size.x - width) * 0.5, size.y * 0.73)
		draw_rect(Rect2(origin, Vector2(width, 64.0)), Color("#101a26e8"))
		draw_rect(Rect2(origin, Vector2(width, 3.0)), tint)
		draw_string(font, origin + Vector2(8, 30), title, HORIZONTAL_ALIGNMENT_CENTER, width - 16.0, 20, tint.lightened(0.25))
		draw_string(font, origin + Vector2(8, 49), "Shield Contest • " + str(state.get("result_reason", "Time expired" if winner < 0 else "Module secured")), HORIZONTAL_ALIGNMENT_CENTER, width - 16.0, 13, Color("#d3dce4"))
		return
	if phase not in ["prepare", "countdown"] and not show_rules:
		return
	var width: float = minf(470.0, size.x - 32.0)
	var x: float = size.x - width - 16.0 if phase == "playing" else (size.x - width) * 0.5
	var origin := Vector2(x, 95.0)
	var lines: PackedStringArray = [
		"01  HOLD E in the center for 5 seconds to win.",
		"      Damage, leaving or another active marine resets capture.",
		"02  Tap LMB for 20 damage; hold 1s and release for 50.",
		"      Watch heat — a full meter locks the rifle for 3s.",
		"03  Shield regen begins after 4s without damage.",
		"      Cover blocks plasma; pads accelerate regeneration.",
		"04  Shield broken? Your marine exits. No more fighting.",
		"      Hitting a defeated marine: warning. Below half HP: DQ.",
		"      Killing a defeated marine: very foul play.",
		"05  Walls close in. No capture before timeout = draw.",
		"      Space dodges; Tab cycles spectators after elimination."
	]
	if RULES.facility_enabled(state):
		lines = PackedStringArray(["01  Module unlocks at 60s. Hold E for 5s to win.", "      Damage, leaving or contesting resets capture.", "02  Tap LMB for 20 damage; hold 1s for 50.", "      Full heat locks the rifle for 3s. Space dodges.", "03  Recharge only at your own spawn station.", "      Weapons disabled in protected spawn zones.", "04  Shield broken? Return automatically to spawn.", "      Recover for 5s, +2s per completed minute.", "      Foul play permanently disqualifies offenders.", "05  Fixed facility. Doors open on approach.", "      Five-minute timeout = draw."])
	draw_rect(Rect2(origin, Vector2(width, 271.0)), Color("#0e1824f2"))
	draw_rect(Rect2(origin, Vector2(width, 3.0)), Color("#d6b66f"))
	draw_string(font, origin + Vector2(12, 25), "SHIELD CONTEST  /  RULES", HORIZONTAL_ALIGNMENT_LEFT, width - 24.0, 17, Color("#f5d597"))
	for i in range(lines.size()):
		draw_string(font, origin + Vector2(12, 48 + i * 19), lines[i], HORIZONTAL_ALIGNMENT_LEFT, width - 24.0, 13, Color("#d1dfe8"))
	draw_string(font, origin + Vector2(12, 263), "F1  Toggle rules during the round", HORIZONTAL_ALIGNMENT_LEFT, width - 24.0, 11, Color("#8fa9ba"))
