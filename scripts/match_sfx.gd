extends Node
## Client-only, bounded one-shot mixer and one continuous mining loop. Replace assets/sfx/<cue>.wav or .mp3 to
## override the original synthesized fallback without touching gameplay.
const SAMPLE_RATE: int = 22050
const WORLD_VOICES: int = 20
const UI_VOICES: int = 4
const MINING_LOOP_PATH: String = "res://assets/sfx/ElevenLabs_audio_elevenlabs-sound-effects-v3_Continuous spac_2026-11-28T20_38_06.mp3"
const MINING_LOOP = preload("res://assets/sfx/ElevenLabs_audio_elevenlabs-sound-effects-v3_Continuous spac_2026-11-28T20_38_06.mp3")
const CLICK_SOUND = preload("res://assets/sfx/click.mp3")
const SHIELD_HIT_SOUND = preload("res://assets/sfx/shieldHit.wav")
const RECORDED_CUES: Dictionary = {
	"blaster": preload("res://assets/sfx/blaster.mp3"),
	"repair": preload("res://assets/sfx/healing-beam.mp3"),
	"explosion_tiny": preload("res://assets/sfx/explosion-tiny.mp3"),
	"explosion_small": preload("res://assets/sfx/explosion-small.mp3"),
	"explosion_ship": preload("res://assets/sfx/ship_explosion.mp3"),
	"explosion_medium": preload("res://assets/sfx/explosion-medium.mp3"),
	"explosion_large": preload("res://assets/sfx/explosion-large.mp3"),
	"click": CLICK_SOUND,
	"menu_press": CLICK_SOUND,
	"menu_accept": preload("res://assets/sfx/accept.wav"),
	"menu_panel_open": preload("res://assets/sfx/panel-open.mp3"),
	"select": preload("res://assets/sfx/select_ui.wav"),
	"notice": preload("res://assets/sfx/notification.mp3"),
	"place": preload("res://assets/sfx/place.wav"),
	"complete": preload("res://assets/sfx/upgrade.wav"),
	"shield_impact": SHIELD_HIT_SOUND,
	"arena_shield_hit": SHIELD_HIT_SOUND,
}
# Arena PA and crowd use independent non-spatial SFX voices. These assets
# are only played in response to explicit arena events, never RTS damage.
const ARENA_SOUNDS: Dictionary = {
	"prepare": preload("res://assets/sfx/announcer-prepare.mp3"),
	"countdown": preload("res://assets/sfx/announcer-countdown.mp3"),
	"shield_shattered": preload("res://assets/sfx/announcer-shield-shattered.mp3"),
	"champion_falls": preload("res://assets/sfx/announcer-champion-falls.mp3"),
	"warning": preload("res://assets/sfx/announcer-respect-the-fallen.mp3"),
	"foul_play": preload("res://assets/sfx/announcer-foul-play.mp3"),
	"very_foul_play": preload("res://assets/sfx/announcer-disgraceful.mp3"),
	"victory": preload("res://assets/sfx/announcer-we-have-a-victor.mp3"),
	"cheer_gentle": preload("res://assets/sfx/cheer-gentle.mp3"),
	"cheer_loud": preload("res://assets/sfx/cheer-loud.mp3"),
}
const ARENA_PRIORITIES: Dictionary = {
	"prepare": 1, "countdown": 4, "shield_shattered": 1, "champion_falls": 1,
	"warning": 2, "foul_play": 3, "very_foul_play": 5, "victory": 6,
	"cheer_gentle": 1, "cheer_loud": 2,
}
const ARENA_ANNOUNCER_GAIN: float = 0.75
const ARENA_CROWD_GAIN: float = 0.35
const THRUST_LOOP = preload("res://assets/sfx/ElevenLabs_audio_elevenlabs-sound-effects-v3_Continuous spac_2026-11-28T22_19_51.mp3")
const THRUST_GAIN: float = 0.18
const THRUST_SIZE_GAINS: Array[float] = [0.70, 1.0, 1.40]
const THRUST_MAX_DISTANCE: float = 250.0
const WORLD_GAIN: float = 0.60
const MINING_LOOP_GAIN: float = 2.60
const MINING_MAX_DISTANCE: float = 1200.0
const MINING_MIN_PROJECTION: float = 0.05
const MINING_FULL_PROJECTION: float = 0.35
const WEAPON_GAIN: float = 0.85
const WEAPON_CUE_THRESHOLD: float = 0.012
# duration, nominal gain, max simultaneous voices, priority
const CUES: Dictionary = {
	"laser": [0.22, 0.64, 4, 2],
	"blaster": [0.12, 1.50, 4, 1],
	"arena_step": [0.13, 0.22, 4, 0],
	"arena_metal_hit": [0.19, 0.48, 4, 2],
	"arena_shield_hit": [0.22, 0.50, 4, 2],
	"arena_shield_break": [0.40, 0.70, 3, 4],
	"arena_recharge": [0.46, 0.30, 2, 1],
	"arena_charge": [0.50, 0.25, 3, 1],
	"arena_charge_ready": [0.16, 0.30, 3, 2],
	"arena_overheat": [0.72, 0.36, 3, 3],
	"arena_weapon_ready": [0.23, 0.27, 3, 1],
	"arena_door": [0.50, 0.32, 2, 1],
	"arena_near_miss": [0.18, 0.35, 2, 1],
	"arena_charged_shot": [0.30, 0.55, 4, 2],
	"missile": [0.62, 0.46, 3, 3],
	"explosion_tiny": [0.20, 3.24, 2, 4],
	"explosion_small": [0.55, 4.86, 4, 5],
	"explosion_ship": [0.55, 0.55, 3, 5],
	"explosion_medium": [0.75, 5.40, 3, 5],
	"explosion_large": [1.0, 5.76, 2, 6],
	"repair": [0.25, 0.085, 2, 0],
	"tractor": [0.22, 0.075, 2, 0],
	"resource_pickup": [0.20, 0.30, 2, 2],
	"select": [0.075, 0.16, 2, 1],
	"click": [0.07, 0.18, 2, 1],
	"menu_hover": [0.052, 0.092, 1, 0],
	"menu_press": [0.12, 0.25, 1, 2],
	"menu_accept": [0.25, 0.18, 2, 3],
	"menu_panel_open": [0.25, 0.50, 2, 1],
	"order": [0.13, 0.23, 2, 2],
	"queue": [0.19, 0.24, 2, 2],
	"place": [0.08, 0.18, 1, 2],
	"complete": [0.36, 0.28, 2, 3],
	"ship_ready": [0.42, 0.25, 2, 3],
	"warning": [0.36, 0.26, 1, 4],
	"notice": [0.26, 0.22, 2, 3],
	"shield_impact": [0.08, 0.32, 3, 2],
	"objective_complete": [0.78, 0.33, 1, 6],
	"objective_first": [1.10, 0.39, 1, 7],
}
# Start time, pitch (Hz), amplitude, ringing duration (seconds).
# Original layered bell arpeggios: a clear ascending resolution, with
# extra bass and harmony on the first-place reward.
const REWARD_NOTES: Dictionary = {
	"objective_complete": [[0.0, 523.25, 0.42, 0.35], [0.10, 659.25, 0.42, 0.36], [0.20, 783.99, 0.42, 0.38], [0.32, 1046.50, 0.46, 0.46], [0.32, 523.25, 0.13, 0.46], [0.32, 659.25, 0.13, 0.46]],
	"objective_first": [[0.0, 392.0, 0.32, 0.38], [0.085, 523.25, 0.37, 0.42], [0.17, 659.25, 0.40, 0.42], [0.255, 783.99, 0.43, 0.42], [0.36, 1046.50, 0.46, 0.70], [0.36, 523.25, 0.19, 0.70], [0.36, 659.25, 0.16, 0.70], [0.36, 261.63, 0.16, 0.68], [0.51, 1318.51, 0.19, 0.57]],
}
const REWARD_ORDER: Array[String] = ["", "notice", "objective_complete", "objective_first"]
const MENU_CUES: Array[String] = ["menu_hover", "menu_press", "menu_accept", "menu_panel_open", "select"]
var menu_only: bool = false
var streams: Dictionary = {}
var world_pool: Array[Dictionary] = []
var ui_pool: Array[Dictionary] = []
var candidates: Dictionary = {}
var last_played: Dictionary = {}
var rng := RandomNumberGenerator.new()
var world_center := Vector2.ZERO
var world_radius: float = 1000.0
var world_zoom: float = 1.0
var world_projection: float = 1.0
var mining_point: Variant = null
var thrust_player: AudioStreamPlayer2D
var thrust_target: float = 0.0
var thrust_level: float = 0.0
var thrust_updated_ms: int = -100000
var mining_player: AudioStreamPlayer2D
var mining_target: float = 0.0
var mining_level: float = 0.0
var mining_updated_ms: int = 0
var mining_preview_until_ms: int = 0
var arena_announcer: AudioStreamPlayer
var arena_crowd: AudioStreamPlayer
var arena_announcer_priority: int = 0
var arena_crowd_priority: int = 0
var arena_last_sequence: int = -1
var arena_down_count: int = 0

func _ready() -> void:
	rng.randomize()
	for kind in CUES:
		if menu_only and not MENU_CUES.has(kind):
			continue
		var replacement: AudioStream
		for extension in ["wav", "mp3"]:
			var path: String = "res://assets/sfx/%s.%s" % [kind, extension]
			if not ResourceLoader.exists(path, "AudioStream"):
				continue
			replacement = load(path) as AudioStream
			if replacement == null or replacement.get_length() <= 0.0:
				push_warning("Invalid sound cue override: " + path)
				replacement = null
				continue
			break
		if replacement == null:
			replacement = RECORDED_CUES.get(kind)
		var variants: Array[AudioStream] = []
		if replacement != null:
			if replacement.get_length() <= 0.0:
				push_error("Bundled sound cue has no playable duration: " + kind)
				continue
			var one_shot := replacement.duplicate() as AudioStream
			if one_shot is AudioStreamMP3:
				one_shot.loop = false
			elif one_shot is AudioStreamWAV:
				one_shot.loop_mode = AudioStreamWAV.LOOP_DISABLED
			variants.append(one_shot)
		else:
			for variant in range(5 if kind in ["laser", "blaster", "missile"] else (3 if kind in ["repair", "tractor", "click", "select"] else 1)):
				variants.append(_synthesize(kind, variant))
		streams[kind] = variants
	for i in range(UI_VOICES):
		var player := AudioStreamPlayer.new()
		player.bus = "UI"
		add_child(player)
		ui_pool.append({"player": player, "kind": "", "gain": 0.0, "priority": 0})
	if menu_only:
		set_process(false)
		return
	for i in range(WORLD_VOICES):
		world_pool.append({"player": _new_spatial_player(), "kind": "", "gain": 0.0, "priority": 0, "point": null})
	mining_player = _new_spatial_player()
	mining_player.volume_db = -80.0
	var loop: AudioStreamMP3 = MINING_LOOP.duplicate() as AudioStreamMP3
	loop.loop = true
	mining_player.stream = loop
	if loop.get_length() <= 0.0:
		push_error("Mining laser MP3 has no playable duration.")

	thrust_player = _new_spatial_player()
	thrust_player.volume_db = -80.0
	var thrust_stream: AudioStreamMP3 = THRUST_LOOP.duplicate() as AudioStreamMP3
	thrust_stream.loop = true
	thrust_player.stream = thrust_stream
	
# Public arena event contract: the arena presentation calls reset on entry
# (with the current sequence when joining an already-running round), then
# supplies new authority events in increasing sequence order. One down event
# corresponds to the shield breaking AND the marine falling, not two cues.
# Reprimands address the actual offender, never the spectator's followed
# contestant. Unattributed legacy reprimands are intentionally silent.
static func arena_event_audible(event: Dictionary, local_id: int) -> bool:
	if str(event.get("kind", "")) in ["warning", "foul_play", "very_foul_play"]:
		return int(event.get("offender", -1)) == local_id and local_id > 0
	return true

static func arena_event_cues(kind: String, down_index: int = 0) -> Array[String]:
	match kind:
		"round_prepare":
			return ["prepare", ""]
		"countdown":
			return ["countdown", ""]
		"marine_downed":
			return ["shield_shattered" if down_index % 2 == 0 else "champion_falls", "cheer_gentle"]
		"warning", "foul_play", "very_foul_play":
			return [kind, ""]
		"capture_near", "last_standing", "final_ring":
			return ["", "cheer_loud"]
		"capture_denied", "walls_closing":
			return ["", "cheer_gentle"]
		"victory":
			return ["victory", "cheer_loud"]
	return ["", ""]

static func arena_can_interrupt(incoming: String, current_priority: int) -> bool:
	return int(ARENA_PRIORITIES.get(incoming, 0)) > current_priority

func reset_arena_audio(last_event_sequence: int = -1) -> void:
	arena_last_sequence = last_event_sequence
	arena_down_count = 0
	arena_announcer_priority = 0
	arena_crowd_priority = 0
	if is_instance_valid(arena_announcer):
		arena_announcer.stop()
	if is_instance_valid(arena_crowd):
		arena_crowd.stop()

func play_arena_event(sequence: int, kind: String) -> void:
	if sequence <= arena_last_sequence:
		return
	arena_last_sequence = sequence
	var cues: Array[String] = arena_event_cues(kind, arena_down_count)
	if kind == "marine_downed":
		arena_down_count += 1
	if cues[0].is_empty():
		return
	var bus_index: int = AudioServer.get_bus_index("SFX")
	if bus_index >= 0 and AudioServer.is_bus_mute(bus_index):
		return
	if not is_instance_valid(arena_announcer):
		arena_announcer = _new_arena_player()
		arena_crowd = _new_arena_player()
	arena_announcer_priority = _play_arena_voice(arena_announcer, cues[0], arena_announcer_priority, ARENA_ANNOUNCER_GAIN)
	arena_crowd_priority = _play_arena_voice(arena_crowd, cues[1], arena_crowd_priority, ARENA_CROWD_GAIN)

func _new_arena_player() -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.bus = "SFX"
	add_child(player)
	return player

func _play_arena_voice(player: AudioStreamPlayer, cue: String, current_priority: int, gain: float) -> int:
	if cue.is_empty() or (player.playing and not arena_can_interrupt(cue, current_priority)):
		return current_priority
	player.stop()
	var stream: AudioStreamMP3 = ARENA_SOUNDS[cue].duplicate() as AudioStreamMP3
	stream.loop = false
	player.stream = stream
	player.volume_db = linear_to_db(gain)
	player.pitch_scale = 1.0
	player.play()
	return int(ARENA_PRIORITIES[cue])

func _new_spatial_player() -> AudioStreamPlayer2D:
	var player := AudioStreamPlayer2D.new()
	player.bus = "SFX"
	# Godot supplies stereo panning; the mixer alone supplies volume falloff.
	player.attenuation = 0.0
	player.max_distance = 1000000.0
	player.area_mask = 0
	add_child(player)
	return player

static func projected_audio_offset(point: Vector2, center: Vector2, projection: float) -> Vector2:
	return (point - center) * projection

func _position_voice(player: AudioStreamPlayer2D, point: Variant) -> void:
	var viewport := get_viewport()
	var offset: Vector2 = Vector2.ZERO if point == null else projected_audio_offset(point, world_center, world_projection)
	# The RTS camera is a manual projection, not a Camera2D. Map world
	# sources into the viewport canvas so the default listener pans correctly.
	# Bound distant silent sources to avoid the native max-distance cutoff.
	var screen: Vector2 = viewport.get_visible_rect().get_center() + offset.limit_length(100000.0)
	player.global_position = viewport.get_canvas_transform().affine_inverse() * screen

func set_world_view(center: Vector2, radius: float, zoom_level: float, projection: float) -> void:
	world_center = center
	world_radius = radius
	world_zoom = zoom_level
	world_projection = projection
	for voice in world_pool:
		var player: AudioStreamPlayer2D = voice["player"]
		if not player.playing or voice["point"] == null:
			continue
		var point: Vector2 = voice["point"]
		_position_voice(player, point)
		var kind: String = voice["kind"]
		var distance: float = point.distance_to(center)
		var gain: float = weapon_spatial_gain(distance, radius, zoom_level) if kind in ["laser", "blaster", "missile"] else spatial_gain(distance, radius, zoom_level)
		if kind.begins_with("explosion_"):
			gain = explosion_spatial_gain(distance, radius, zoom_level)
		var loudness: float = clampf(gain, 0.0, 1.0) * float(CUES[kind][1])
		voice["gain"] = loudness
		player.volume_db = linear_to_db(maxf(0.0001, loudness))

func set_thrust_gain(gain: float, point: Variant = null) -> void:
	thrust_target = clampf(gain, 0.0, THRUST_SIZE_GAINS.back()) * THRUST_GAIN
	thrust_updated_ms = Time.get_ticks_msec()
	if gain > 0.0:
		_position_voice(thrust_player, point)

static func thrust_size_gain(size_class: int) -> float:
	return THRUST_SIZE_GAINS[clampi(size_class, 1, 3) - 1]

static func thrust_spatial_gain(intensity: float, distance: float, radius: float, pixels_per_world_unit: float) -> float:
	if intensity <= 0.035:
		return 0.0
	# Physical projection, not raw zoom, keeps the same close-up threshold
	# on differently sized maps. No engine sound at strategic zoom.
	var closeup: float = smoothstep(0.25, 1.0, pixels_per_world_unit)
	var reach: float = maxf(1.0, minf(radius, THRUST_MAX_DISTANCE))
	var proximity: float = 1.0 - smoothstep(0.15, 1.0, distance / reach)
	return closeup * proximity * proximity * sqrt(clampf(intensity, 0.0, 1.0))

func _update_thrust(delta: float) -> void:
	if not is_instance_valid(thrust_player):
		return
	var bus: int = AudioServer.get_bus_index("SFX")
	var muted: bool = bus >= 0 and AudioServer.is_bus_mute(bus)
	var target: float = 0.0 if muted or Time.get_ticks_msec() - thrust_updated_ms > 500 else thrust_target
	thrust_level = move_toward(thrust_level, target, THRUST_GAIN * delta / (0.15 if target > thrust_level else 0.35))
	thrust_player.volume_db = linear_to_db(maxf(0.0001, thrust_level))
	if target > 0.0 and not thrust_player.playing:
		thrust_player.play()
	elif target <= 0.0 and thrust_level <= 0.0001 and thrust_player.playing:
		thrust_player.stop()

func set_mining_gain(gain: float, point: Variant = null) -> void:
	if gain > 0.0:
		mining_point = point
	mining_target = clampf(gain, 0.0, 1.0) * MINING_LOOP_GAIN
	mining_updated_ms = Time.get_ticks_msec()

func _process(delta: float) -> void:
	_update_thrust(delta)
	if not is_instance_valid(mining_player) or mining_player.stream == null:
		return
	var bus: int = AudioServer.get_bus_index("SFX")
	var muted: bool = bus >= 0 and AudioServer.is_bus_mute(bus)
	var now: int = Time.get_ticks_msec()
	var target: float = 0.0 if muted or now - mining_updated_ms > 2500 else mining_target
	if not muted and now < mining_preview_until_ms:
		target = MINING_LOOP_GAIN
		_position_voice(mining_player, null)
	else:
		_position_voice(mining_player, mining_point)
	mining_level = move_toward(mining_level, target, MINING_LOOP_GAIN * delta / (0.12 if target > mining_level else 0.40))
	mining_player.volume_db = linear_to_db(maxf(0.0001, mining_level))
	if target > 0.0 and not mining_player.playing:
		mining_player.play()
	if target <= 0.0 and mining_level <= 0.0001 and mining_player.playing:
		mining_player.stop()

func preview_mining() -> void:
	if OS.is_debug_build():
		mining_preview_until_ms = Time.get_ticks_msec() + 8000

func mining_diagnostics() -> String:
	var bus: int = AudioServer.get_bus_index("SFX")
	if not is_instance_valid(mining_player) or mining_player.stream == null:
		return "Mining audio: stream missing"
	return "Mining MP3 %.2fs | playing %s | position %.2fs | gain %.3f → %.3f | player %.1f dB | SFX %.1f dB | muted %s" % [
		mining_player.stream.get_length(), str(mining_player.playing), mining_player.get_playback_position(),
		mining_level, mining_target, mining_player.volume_db,
		AudioServer.get_bus_volume_db(bus) if bus >= 0 else 0.0,
		str(AudioServer.is_bus_mute(bus)) if bus >= 0 else "bus missing"]

static func viewport_audio_radius(viewport_size: Vector2, pixels_per_world_unit: float) -> float:
	# Existing viewport-relative reference for combat and thrust only.
	return maxf(1.0, viewport_size.length() * 0.55 / maxf(0.0001, pixels_per_world_unit))

static func objective_cue(event: Dictionary, local_player: int) -> String:
	if int(event.get("player", -1)) != local_player:
		return ""
	if not event.has("objective"):
		return "notice"
	return "objective_first" if bool(event.get("first", false)) else "objective_complete"

static func stronger_objective_cue(a: String, b: String) -> String:
	return b if REWARD_ORDER.find(b) > REWARD_ORDER.find(a) else a

static func spatial_gain(distance: float, radius: float, zoom_level: float) -> float:
	# Distance from camera center plus camera altitude. At overview the
	# battlefield is audible but quiet; beyond the audible radius it is silent.
	var relative: float = distance / maxf(1.0, radius)
	if relative >= 1.8:
		return 0.0
	var edge: float = 1.0 - smoothstep(1.0, 1.8, relative)
	return WORLD_GAIN * edge * pow(clampf(zoom_level / 8.0, 0.0, 1.0), 0.75) / (1.0 + 3.0 * relative * relative)

static func explosion_spatial_gain(distance: float, radius: float, zoom_level: float) -> float:
	# Explosions are readable even at strategic zoom; still attenuate offscreen.
	var relative: float = distance / maxf(1.0, radius)
	if relative >= 1.8:
		return 0.0
	var edge: float = 1.0 - smoothstep(1.0, 1.8, relative)
	return edge * lerpf(0.55, 1.0, sqrt(clampf(zoom_level / 8.0, 0.0, 1.0))) / (1.0 + 1.5 * relative * relative)

static func weapon_spatial_gain(distance: float, radius: float, zoom_level: float) -> float:
	# A visible nearby laser should remain audible at tactical zoom, while
	# distant combat still falls silent at the same spatial boundary.
	var relative: float = distance / maxf(1.0, radius)
	if relative >= 1.8:
		return 0.0
	var edge: float = 1.0 - smoothstep(1.0, 1.8, relative)
	return WEAPON_GAIN * edge * sqrt(clampf(zoom_level / 8.0, 0.0, 1.0)) / (1.0 + 3.0 * relative * relative)

static func mining_spatial_gain(distance: float, pixels_per_world_unit: float) -> float:
	# Local sound: neither map extent nor raw camera zoom can enlarge reach.
	if pixels_per_world_unit <= MINING_MIN_PROJECTION or distance >= MINING_MAX_DISTANCE:
		return 0.0
	var relative: float = maxf(0.0, distance) / MINING_MAX_DISTANCE
	var edge: float = 1.0 - smoothstep(0.5, 1.0, relative)
	var closeup: float = smoothstep(MINING_MIN_PROJECTION, MINING_FULL_PROJECTION, pixels_per_world_unit)
	return edge * closeup / (1.0 + 9.0 * relative * relative)

func offer(kind: String, gain: float, point: Variant = null) -> void:
	# Keep only the loudest candidates for each cue during a snapshot.
	var threshold: float = 0.01 if kind.begins_with("explosion_") else (WEAPON_CUE_THRESHOLD if kind in ["laser", "blaster", "missile"] else 0.035)
	if gain < threshold:
		return
	var values: Array = candidates.get(kind, [])
	var limit: int = int(CUES[kind][2])
	if values.size() < limit:
		values.append([gain, point])
	else:
		var weakest: int = 0
		for i in range(1, values.size()):
			if float(values[i][0]) < float(values[weakest][0]):
				weakest = i
		if gain > float(values[weakest][0]):
			values[weakest] = [gain, point]
	candidates[kind] = values

func flush() -> void:
	for kind in ["explosion_large", "explosion_medium", "explosion_ship", "explosion_small", "explosion_tiny", "missile", "laser", "blaster", "shield_impact", "repair", "tractor", "resource_pickup"]:
		var values: Array = candidates.get(kind, [])
		if values.is_empty():
			continue
		# Real time, not simulation speed. Collapse dense volleys into a few
		# voices and leave room for explosions / UI even at 5x.
		var now: int = Time.get_ticks_msec()
		var gap: int = 180 if kind == "resource_pickup" else (350 if kind in ["repair", "tractor"] else 85)
		if now - int(last_played.get(kind, -100000)) < gap:
			continue
		last_played[kind] = now
		values.sort_custom(func(a: Array, b: Array) -> bool: return float(a[0]) > float(b[0]))
		for candidate in values:
			play_cue(kind, float(candidate[0]), true, candidate[1])
	candidates.clear()

func play_cue(kind: String, gain: float = 1.0, spatial: bool = false, point: Variant = null) -> void:
	if not streams.has(kind) or gain <= 0.0:
		return
	var bus_index: int = AudioServer.get_bus_index("SFX" if spatial else "UI")
	if bus_index >= 0 and AudioServer.is_bus_mute(bus_index):
		return
	if not spatial:
		var now: int = Time.get_ticks_msec()
		if now - int(last_played.get(kind, -100000)) < (125 if kind == "menu_hover" else 65):
			return
		last_played[kind] = now
	var spec: Array = CUES[kind]
	var loudness: float = clampf(gain, 0.0, 1.0) * float(spec[1])
	var priority: int = int(spec[3])
	var pool: Array[Dictionary] = world_pool if spatial else ui_pool
	var free: Dictionary = {}
	var weakest: Dictionary = {}
	var same: Dictionary = {}
	var active: int = 0
	for voice in pool:
		var player: Variant = voice["player"]
		if not player.playing:
			if free.is_empty():
				free = voice
			continue
		if voice["kind"] == kind:
			active += 1
			if same.is_empty() or float(voice["gain"]) < float(same["gain"]):
				same = voice
		if weakest.is_empty() or _score(voice) < _score(weakest):
			weakest = voice
	var chosen: Dictionary = free
	if active >= int(spec[2]):
		chosen = same
		if loudness <= float(same["gain"]) * 1.15:
			return
	elif chosen.is_empty():
		chosen = weakest
		if chosen.is_empty() or float(priority) * 0.07 + loudness <= _score(chosen):
			return
	var player: Variant = chosen["player"]
	var variants: Array = streams[kind]
	player.stop()
	player.stream = variants[rng.randi_range(0, variants.size() - 1)]
	player.volume_db = linear_to_db(maxf(0.0001, loudness))
	player.pitch_scale = 1.0 if REWARD_NOTES.has(kind) else (rng.randf_range(0.90, 1.10) if spatial else rng.randf_range(0.98, 1.02))
	chosen["kind"] = kind
	chosen["gain"] = loudness
	chosen["priority"] = priority
	if spatial:
		chosen["point"] = point
		_position_voice(player, point)
	player.play()

func _score(voice: Dictionary) -> float:
	return float(voice["priority"]) * 0.07 + float(voice["gain"])

func _synthesize(kind: String, variant: int) -> AudioStreamWAV:
	var duration: float = float(CUES[kind][0])
	var count: int = ceili(duration * SAMPLE_RATE)
	var pcm := PackedByteArray()
	pcm.resize(count * 2)
	var noise_rng := RandomNumberGenerator.new()
	noise_rng.seed = 90210 + int(kind.hash()) + variant * 7919
	var low: float = 0.0
	var phase: float = 0.0
	var mid: float = 0.0
	var delay := PackedFloat32Array()
	var delay_length: int = int(SAMPLE_RATE * (0.037 + 0.009 * variant))
	delay.resize(delay_length)
	var detune: float = 1.0 + float(variant) * 0.045
	var notes: Array = REWARD_NOTES.get(kind, [])
	for i in range(count):
		var t: float = float(i) / SAMPLE_RATE
		var u: float = t / duration
		var noise: float = noise_rng.randf_range(-1.0, 1.0)
		low = lerpf(low, noise, 0.045 if kind == "explosion_large" else 0.12)
		mid = lerpf(mid, noise, 0.28)
		var grit: float = mid - low
		var frequency: float = 440.0
		var sample: float = 0.0
		match kind:
			"objective_complete", "objective_first":
				for note in notes:
					var age: float = t - float(note[0])
					var length: float = float(note[3])
					if age < 0.0 or age >= length:
						continue
					var angle: float = TAU * float(note[1]) * age
					var ring: float = minf(1.0, age / 0.008) * exp(-3.5 * age / length) * minf(1.0, (length - age) / 0.045)
					var bell: float = sin(angle) * 0.72 + sin(angle * 2.0) * 0.17 + sin(angle * 3.01) * 0.08 * exp(-10.0 * age) + sin(angle * 4.0) * 0.03
					sample += float(note[2]) * ring * bell
			"laser":
				frequency = lerpf(1900.0, 190.0, pow(u, 0.55))
				sample = (sin(phase + 1.4 * sin(phase * 1.47) * exp(-3.0 * u)) * 0.53 + sin(phase * 0.5) * 0.19 + grit * 0.55 * exp(-12.0 * u)) * exp(-4.0 * u)
			"arena_step":
				frequency = lerpf(150.0, 75.0, u)
				sample = (low * 1.3 + sin(phase) * 0.28 + grit * 0.4) * exp(-7.0 * u)
			"arena_metal_hit":
				frequency = lerpf(1200.0, 580.0, u)
				sample = (sin(phase) * 0.27 + sin(phase * 1.83) * 0.26 + grit * 1.2) * exp(-5.0 * u)
			"arena_shield_hit", "arena_shield_break":
				frequency = lerpf(1750.0, 240.0, u)
				sample = (sin(phase + 1.6 * sin(phase * 1.4)) * 0.5 + grit * 0.9 + low * 0.35) * exp(-4.5 * u)
				if kind == "arena_shield_break":
					sample += noise * 0.3 * exp(-2.5 * u) + sin(phase * 0.5) * 0.25 * exp(-3.0 * u)
			"arena_recharge":
				frequency = lerpf(320.0, 920.0, u)
				sample = (sin(phase) * 0.45 + sin(phase * 1.5) * 0.19) * sin(PI * u)
			"arena_charge":
				frequency = lerpf(180.0, 1150.0, u)
				sample = (sin(phase + 0.8 * sin(phase * 0.5)) * 0.48 + low * 0.2) * sin(PI * u)
			"arena_charge_ready", "arena_weapon_ready":
				frequency = lerpf(960.0, 1550.0, u)
				sample = (sin(phase) * 0.5 + sin(phase * 1.5) * 0.2) * exp(-3.0 * u)
			"arena_overheat":
				frequency = lerpf(370.0, 110.0, u)
				sample = (grit * 0.9 + sin(phase) * 0.25) * exp(-3.0 * u)
			"arena_door":
				frequency = lerpf(95.0, 180.0, u)
				sample = (low * 1.4 + sin(phase) * 0.25 + grit * 0.4) * sin(PI * u)
			"arena_near_miss":
				frequency = lerpf(1700.0, 390.0, u)
				sample = (grit * 0.55 + sin(phase) * 0.3) * sin(PI * u)
			"arena_charged_shot":
				frequency = lerpf(700.0, 85.0, u)
				sample = (sin(phase + 1.2 * sin(phase * 0.5)) * 0.55 + low * 0.8 + grit * 0.5) * exp(-4.5 * u)
			"blaster":
				frequency = lerpf(690.0, 110.0, u)
				sample = (sin(phase) * 0.38 + sin(phase * 0.52) * 0.23 + grit * 0.85 + noise * 0.23 * exp(-20.0 * u)) * exp(-7.0 * u)
			"missile":
				frequency = lerpf(180.0, 380.0, u)
				var launch: float = (low * 1.8 + sin(phase) * 0.28 + noise * 0.16) * exp(-3.5 * u)
				var impact: float = (low * 1.5 + sin(TAU * 70.0 * t) * 0.36) * exp(-12.0 * maxf(0.0, u - 0.63)) if u >= 0.63 else 0.0
				sample = launch * (0.8 + 0.2 * sin(TAU * 31.0 * t)) + impact + grit * 0.45 * exp(-18.0 * u)
			"explosion_tiny", "explosion_small", "explosion_medium", "explosion_large":
				var heavy: bool = kind == "explosion_large"
				frequency = lerpf(100.0 if heavy else 160.0, 32.0 if heavy else 55.0, u)
				var debris: float = grit * pow(maxf(0.0, sin(TAU * (17.0 + variant * 3.0) * t)), 6.0) * exp(-2.4 * u)
				sample = (sin(phase) * 0.32 + sin(phase * 0.57) * 0.18 + low * 2.4 + noise * 0.42 * exp(-14.0 * u)) * exp(-4.6 * u) + debris * 0.55
			"repair", "tractor":
				frequency = 520.0 + 250.0 * u if kind == "repair" else 280.0 - 100.0 * u
				if kind == "repair":
					sample = sin(phase + 0.7 * sin(phase * 2.0)) * 0.42 + sin(phase * 1.5) * 0.17 + grit * 0.12
				else:
					sample = (sin(phase) * 0.42 + sin(phase * 0.5) * 0.25 + low * 0.3) * (0.7 + 0.3 * sin(TAU * 11.0 * t))
			"click", "select":
				frequency = 850.0 if kind == "click" else 1200.0
				sample = (sin(phase) * 0.47 + sin(phase * 1.92) * 0.16 + grit * 0.35 + noise * 0.13 * exp(-25.0 * u)) * exp(-6.0 * u)
			"menu_hover":
				frequency = lerpf(760.0, 580.0, u)
				sample = (sin(phase) * 0.54 + sin(phase * 2.01) * 0.16 + grit * 0.12) * exp(-4.8 * u)
			"menu_press":
				frequency = lerpf(490.0, 655.0, minf(u * 2.0, 1.0))
				sample = sin(phase) * 0.51 * exp(-4.0 * u) + (sin(phase * 1.49) * 0.20 + grit * 0.33) * exp(-10.0 * u)
			"resource_pickup":
				# Short ascending two-note glass pluck, with a rounded attack.
				var age: float = t if t < 0.065 else t - 0.065
				var pitch: float = 740.0 if t < 0.065 else 1108.73
				var angle: float = TAU * pitch * age
				sample = (sin(angle) * 0.66 + sin(angle * 2.0) * 0.12) * minf(1.0, age / 0.006) * exp(-26.0 * age)
			"ship_ready":
				# Soft three-note glassy confirmation, distinct from upgrades.
				frequency = 392.0 if u < 0.27 else (523.25 if u < 0.54 else 783.99)
				var note_age: float = u if u < 0.27 else (u - 0.27 if u < 0.54 else u - 0.54)
				sample = (sin(phase) * 0.57 + sin(phase * 2.0) * 0.10 + sin(phase * 3.0) * 0.04) * exp(-7.0 * note_age) * minf(1.0, note_age * 90.0)
			"warning":
				frequency = 440.0 if u < 0.48 else 330.0
				var gate: float = fmod(u, 0.5)
				sample = (sin(phase) * 0.55 + sin(phase * 2.0) * 0.13) * minf(1.0, gate * 35.0) * clampf((0.42 - gate) * 15.0, 0.0, 1.0)
			"order", "queue", "complete", "notice":
				frequency = 440.0 if kind == "order" else 520.0
				if u > 0.38:
					frequency *= 1.5
				if kind == "complete" and u > 0.68:
					frequency *= 1.33
				var local: float = fmod(u, 0.38)
				sample = (sin(phase) * 0.65 + sin(phase * 2.0) * 0.12) * exp(-4.0 * local)
		phase += TAU * frequency * detune / SAMPLE_RATE
		var envelope: float = minf(1.0, t / 0.004) * minf(1.0, (duration - t) / 0.025)
		var tap: int = i % delay_length
		var echo: float = delay[tap]
		delay[tap] = sample * envelope + echo * 0.22
		var wet: float = 0.24 if kind.begins_with("explosion_") or kind in ["missile", "objective_complete", "objective_first"] else 0.08
		pcm.encode_s16(i * 2, roundi(tanh((sample * envelope + echo * wet) * minf(1.0, (duration - t) / 0.025)) * 28000.0))
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav
