extends RefCounted
## Local presentation only. No authoritative state or network messages.
const ECON = preload("res://scripts/economy_rules.gd")
const MUSIC_DIR: String = "res://assets/music/"
const RESULT_TRACK: String = MUSIC_DIR + "Terran Frontier March-victory.mp3"
# Known shipped tracks also cover editor/import/export directory enumeration
# differences. New suffixed tracks are still picked up automatically.
const SHIPPED_TRACKS: Array[String] = [
	"Dust and Drift-1.mp3", "The Last Outpost-1.mp3", "peaceful-1.mp3",
	"Dust and Stars-2.mp3", "Proxima Frontier-2.mp3",
	"Dust and Stardust-3.mp3", "Outpost Alpha-4.mp3",
	"Frontier Echoes-5.mp3", "frontier standoff-5.mp3", "frontier standoff-round-two-5.mp3",
	"Fleet Command March.mp3",
]
const ARENA_LEVEL: int = 5
const SAMPLE_SECONDS: float = 1.0
const RISE_SECONDS: float = 12.0
const FALL_SECONDS: float = 90.0
const COMBAT_HOLD_SECONDS: float = 35.0
const CRISIS_HOLD_SECONDS: float = 60.0
const FADE_SECONDS: float = 6.0
const MIN_TRACK_SECONDS: float = 60.0
const SILENT_DB: float = -80.0
const STATION_THREAT_RADIUS: float = 1800.0
# Complete families are independent of the legacy numeric-suffix playlist.
# Explicit names cover exported builds; directory discovery supports future sets.
const FAMILY_NAMES: Array[String] = [
	"Interstellar Civilisation", "The Sleeping Foundry", "Black Sun",
	"Luminous Expanse", "The Silent Architects", "Home Among the Stars",
]
const FAMILY_SUFFIXES: Dictionary = {
	1: " — Peace.mp3",
	2: " — Mobilization.mp3",
	3: " — Combat.mp3",
}
const FAMILY_DWELL_SECONDS: float = 180.0
const ENDING_FADE_SECONDS: float = 4.0
const SILENCE_MIN_SECONDS: float = 30.0
const SILENCE_MAX_SECONDS: float = 90.0
const SILENCE_MIN_FADE: float = 8.0
const SILENCE_MAX_FADE: float = 15.0
const SILENCE_PEACE_RETURN: float = 7.0
const SILENCE_THREAT_RETURN: float = 2.0
const DEFAULT_TUNING: Dictionary = {
	"sample": SAMPLE_SECONDS, "rise": RISE_SECONDS, "fall": FALL_SECONDS,
	"combat_hold": COMBAT_HOLD_SECONDS, "crisis_hold": CRISIS_HOLD_SECONDS,
	"fade": FADE_SECONDS, "dwell": MIN_TRACK_SECONDS, "radius": STATION_THREAT_RADIUS,
	"crisis_engagements": 3.0, "crisis_losses": 2.0,
	"family_dwell": FAMILY_DWELL_SECONDS, "ending_fade": ENDING_FADE_SECONDS,
	"rotate_families": 1.0, "rotate_in_combat": 0.0,
}
const DEFAULT_SIGNALS: Dictionary = {
	"threats": 0, "engagements": 0, "losses": 0,
	"station_hit": 0, "station_threat": 0, "war": 0, "scenario": 0,
}

var intensity: int = 0
var scenario_intensity: int = 0
var playing_level: int = 0
var _pending: int = 0
var _pending_seconds: float = 0.0
var _sample_elapsed: float = 0.0
var _active: bool = false
var _result_played: bool = false
var _players: Array[AudioStreamPlayer] = []
var _current: int = 0
var _fade: float = -1.0
var _tracks: Dictionary = {}
var _arena_mode: bool = false
var _reported_empty: bool = false
var _last_track: String = ""
var _rng := RandomNumberGenerator.new()
var _health: Dictionary = {}
var _last_destruction: int = -1
var _combat_hold: float = 0.0
var _crisis_hold: float = 0.0
var _track_seconds: float = 0.0
var family_ready: bool = false
var family_names: Array[String] = []
var current_family: String = ""
var debug_family: String = ""
var _family_seconds: float = 0.0
var _ending_fade_seconds: float = 0.0
var _family_bag: Array[String] = []
var tuning: Dictionary = DEFAULT_TUNING.duplicate()
var debug_override: int = -1
var debug_simulate: bool = false
var debug_signals: Dictionary = DEFAULT_SIGNALS.duplicate()
var last_signals: Dictionary = DEFAULT_SIGNALS.duplicate()
var last_raw: int = 0
# Independent envelope applied to the two local music players only.
var _silence_gain: float = 1.0
var _silence_remaining: float = 0.0
var _silence_fade_seconds: float = SILENCE_MIN_FADE
var _peaceful_endings: int = 0
var _peaceful_goal: int = 1
var _silence_phase: int = 0 # 0 audible, 1 fade out, 2 silent, 3 return
var _silence_rng := RandomNumberGenerator.new()

static func family_level(wanted: int) -> int:
	return clampi(wanted, 1, 3)

static func family_path(family: String, level: int) -> String:
	return MUSIC_DIR + family + str(FAMILY_SUFFIXES[family_level(level)])

func available_families() -> Array[String]:
	return family_names.duplicate()

func set_debug_family(family: String) -> void:
	if OS.is_debug_build() and (family.is_empty() or family_names.has(family)):
		debug_family = family

func _discover_families(filenames: PackedStringArray) -> void:
	family_names.clear()
	_family_bag.clear()
	current_family = ""
	family_ready = false
	if _arena_mode:
		return
	var candidates: Array[String] = FAMILY_NAMES.duplicate()
	for filename in filenames:
		if filename.ends_with(str(FAMILY_SUFFIXES[1])):
			var candidate: String = filename.trim_suffix(str(FAMILY_SUFFIXES[1]))
			if not candidate.is_empty() and not candidates.has(candidate):
				candidates.append(candidate)
	for candidate in candidates:
		var complete: bool = true
		for level in [1, 2, 3]:
			if not ResourceLoader.exists(family_path(candidate, level), "AudioStream"):
				complete = false
				break
		if complete:
			family_names.append(candidate)
	family_ready = not family_names.is_empty()

func _next_family() -> String:
	if OS.is_debug_build() and family_names.has(debug_family):
		return debug_family
	if family_names.is_empty():
		return ""
	if _family_bag.is_empty():
		_family_bag = family_names.duplicate()
	# Avoid an immediate repeat at a cycle boundary, but keep that family
	# eligible later in this cycle so no family is skipped.
	var choices: Array[String] = _family_bag.duplicate()
	if choices.size() > 1:
		choices.erase(current_family)
	var next: String = choices[_rng.randi_range(0, choices.size() - 1)]
	_family_bag.erase(next)
	return next

func _activate_family(family: String) -> void:
	if current_family != family:
		current_family = family
		_family_seconds = 0.0
	_family_bag.erase(family)

func _rotate_at_ending() -> void:
	if not family_ready or family_names.size() < 2 or not bool(tuning["rotate_families"]):
		return
	if OS.is_debug_build() and not debug_family.is_empty():
		return
	if _family_seconds < float(tuning["family_dwell"]):
		return
	if not bool(tuning["rotate_in_combat"]) and (intensity >= 3 or last_raw >= 3 or playing_level >= 3):
		return
	_activate_family(_next_family())

func reset_debug_tuning() -> void:
	tuning = DEFAULT_TUNING.duplicate()
	debug_override = -1
	debug_family = ""
	debug_simulate = false
	debug_signals = DEFAULT_SIGNALS.duplicate()
	_pending_seconds = 0.0

func debug_summary() -> String:
	var position: float = 0.0
	var duration: float = 0.0
	if not _players.is_empty() and is_instance_valid(_players[_current]) and _players[_current].stream != null:
		position = _players[_current].get_playback_position()
		duration = _players[_current].stream.get_length()
	return "%s | raw %d / target %d / playing %d\n%s\nTrack %.0f / %.0fs · family %.0fs\nCombat hold %.1fs · crisis hold %.1fs\nVisible threats %d · engagements %d · losses %d · war %d\nSilence: %s · %.0fs · gain %.0f%%" % [
		current_family if family_ready else "Legacy playlist", last_raw, intensity, playing_level,
		_last_track.get_file(), position, duration, _family_seconds, _combat_hold, _crisis_hold,
		int(last_signals["threats"]), int(last_signals["engagements"]), int(last_signals["losses"]), int(last_signals["war"]),
		["audible", "fading out", "silent", "returning"][_silence_phase], _silence_remaining, _silence_gain * 100.0,
	]

static func track_level(filename: String) -> int:
	if filename == "Fleet Command March.mp3":
		return 5 # Standalone military cue, not an adaptive family.
	if filename.get_extension().to_lower() != "mp3":
		return 0
	var suffix: String = filename.get_basename().get_slice("-", filename.get_basename().get_slice_count("-") - 1)
	if not suffix.is_valid_int():
		return 0
	var level: int = int(suffix)
	return level if level >= 1 and level <= 5 else 0

static func should_switch(from_level: int, to_level: int) -> bool:
	return from_level != to_level

func configure(parent: Node, first: AudioStreamPlayer, arena_mode: bool = false) -> void:
	_players = [first]
	if not arena_mode:
		var second := AudioStreamPlayer.new()
		parent.add_child(second)
		_players.append(second)
	_rng.randomize()
	_silence_rng.randomize()
	_arena_mode = arena_mode
	var filenames: PackedStringArray = ResourceLoader.list_directory(MUSIC_DIR)
	_discover_families(filenames)
	_reported_empty = false
	_tracks.clear()
	# Merge auto-discovery with the verified shipped filenames.
	for filename in filenames:
		_register_track(filename)
	for filename in SHIPPED_TRACKS:
		_register_track(filename)
	for level in _tracks:
		_tracks[level].sort()

func _register_track(filename: String) -> void:
	var level: int = track_level(filename)
	var path: String = MUSIC_DIR + filename
	if level == 0 or not ResourceLoader.exists(path, "AudioStream"):
		return
	if not _tracks.has(level):
		_tracks[level] = []
	if not _tracks[level].has(path):
		_tracks[level].append(path)

func start() -> void:
	if _active or _result_played or _players.is_empty():
		return
	_active = true
	_current = 0
	if _arena_mode:
		intensity = ARENA_LEVEL
		_play_level(intensity, false)
	elif family_ready:
		_family_bag.clear()
		_reset_silence()
		_activate_family(_next_family())

func stop() -> void:
	_result_played = false
	if not _active:
		return
	_active = false
	for player in _players:
		if is_instance_valid(player):
			player.stop()
	intensity = 0
	scenario_intensity = 0
	playing_level = 0
	_pending = 0
	_pending_seconds = 0.0
	_sample_elapsed = 0.0
	_fade = -1.0
	_health.clear()
	_last_destruction = -1
	_combat_hold = 0.0
	_crisis_hold = 0.0
	_last_track = ""
	_track_seconds = 0.0
	_family_seconds = 0.0
	_ending_fade_seconds = 0.0
	current_family = ""
	_family_bag.clear()
	last_raw = 0
	_reset_silence()
	last_signals = DEFAULT_SIGNALS.duplicate()
	reset_debug_tuning()

func play_result() -> void:
	if _result_played or _players.is_empty():
		return
	_result_played = true
	_reset_silence()
	_active = true
	_fade = -1.0
	playing_level = 0
	for player in _players:
		player.stop()
	var source := load(RESULT_TRACK) as AudioStreamMP3
	if source == null:
		push_warning("Match result music unavailable: " + RESULT_TRACK)
		return
	var track := source.duplicate() as AudioStreamMP3
	track.loop = false
	var player: AudioStreamPlayer = _players[_current]
	player.bus = "Music"
	player.volume_db = 0.0
	player.stream = track
	player.play()

func observe_level(raw: int, seconds: float) -> void:
	raw = clampi(raw, 0, 5)
	if raw == intensity:
		_pending = raw
		_pending_seconds = 0.0
		return
	if raw != _pending:
		_pending = raw
		_pending_seconds = 0.0
	_pending_seconds += seconds
	if _pending_seconds >= (float(tuning["rise"]) if raw > intensity else float(tuning["fall"])):
		intensity = raw
		_pending_seconds = 0.0

func _available_level(wanted: int) -> int:
	# Arena never falls back to quieter or menu tracks.
	if _arena_mode:
		return ARENA_LEVEL if not _tracks.get(ARENA_LEVEL, []).is_empty() else 0
	if family_ready:
		return family_level(wanted)
	# Legacy zero is intentional silence, never a missing playlist fallback.
	if wanted <= 0:
		return 0
	if _tracks.has(wanted) and not _tracks[wanted].is_empty():
		return wanted
	for distance in range(1, 5):
		for level in [wanted + distance, wanted - distance]:
			if _tracks.has(level) and not _tracks[level].is_empty():
				return level
	return 0

func _play_level(wanted: int, crossfade: bool, ending_fade: float = 0.0) -> void:
	if wanted <= 0 and not _arena_mode and not family_ready:
		return
	var level: int = _available_level(wanted)
	var path: String = ""
	var stream: AudioStreamMP3
	if family_ready:
		if not family_names.has(current_family):
			_activate_family(_next_family())
		path = family_path(current_family, level)
		stream = load(path) as AudioStreamMP3
		if stream == null or stream.get_length() <= 0.0:
			push_warning("Adaptive family unavailable: " + path)
			family_names.erase(current_family)
			_family_bag.erase(current_family)
			if debug_family == current_family:
				debug_family = ""
			family_ready = not family_names.is_empty()
			_activate_family(_next_family())
			_play_level(wanted, crossfade, ending_fade)
			return
	# Retry invalid imports immediately instead of leaving a silent round.
	while not family_ready and level != 0:
		var choices: Array = _tracks[level].duplicate()
		if choices.size() > 1:
			choices.erase(_last_track)
		path = choices[_rng.randi_range(0, choices.size() - 1)]
		stream = load(path) as AudioStreamMP3
		if stream != null and stream.get_length() > 0.0:
			break
		push_warning("Music track unavailable: " + path)
		_tracks[level].erase(path)
		stream = null
		level = _available_level(wanted)
	if stream == null:
		if not _reported_empty:
			push_warning("No playable intensity-5 arena soundtrack found" if _arena_mode else "No playable soundtrack found in " + MUSIC_DIR)
			_reported_empty = true
		return
	var track := stream.duplicate() as AudioStreamMP3
	track.loop = _arena_mode
	if _arena_mode:
		track.loop_offset = 0.0
	var next: int = 1 - _current if crossfade else _current
	var player: AudioStreamPlayer = _players[next]
	player.stop()
	player.bus = "Music"
	player.volume_db = SILENT_DB if crossfade else linear_to_db(maxf(0.0001, _silence_gain))
	player.stream = track
	player.play()
	_current = next
	playing_level = level
	_track_seconds = 0.0
	_last_track = path
	_fade = 0.0 if crossfade else -1.0
	_ending_fade_seconds = ending_fade if crossfade else 0.0
	if _arena_mode:
		var bus: int = AudioServer.get_bus_index("Music")
		var bus_status: String = "missing Music bus" if bus < 0 else "bus %.1f dB, muted=%s" % [AudioServer.get_bus_volume_db(bus), str(AudioServer.is_bus_mute(bus))]
		print("Arena music: %s | level %d | %.1fs | %s" % [path.get_file(), level, track.get_length(), bus_status])

func _set_gain(player: AudioStreamPlayer, gain: float) -> void:
	player.volume_db = linear_to_db(maxf(0.0001, gain * _silence_gain))

func advance(delta: float, state: Dictionary, player: int, fog: RefCounted) -> void:
	if _arena_mode or _result_played:
		return # Fixed arena or terminal result music has no adaptive update path.
	if not _active:
		start()
	if not _active:
		return
	_sample_elapsed += delta
	var sample_interval: float = maxf(0.1, float(tuning["sample"]))
	if _sample_elapsed >= sample_interval:
		var elapsed: float = _sample_elapsed
		_sample_elapsed = 0.0
		last_raw = _sample(state, player, fog, elapsed)
		if not OS.is_debug_build() or debug_override < 0:
			observe_level(last_raw, minf(elapsed, sample_interval))
	if OS.is_debug_build() and debug_override >= 0:
		intensity = clampi(debug_override, 0, 5)
		_pending = intensity
		_pending_seconds = 0.0
	_advance_playback(delta)

func _reset_silence() -> void:
	_silence_gain = 1.0
	_silence_remaining = 0.0
	_silence_phase = 0
	_peaceful_endings = 0
	_peaceful_goal = _silence_rng.randi_range(1, 2)

func _can_schedule_silence() -> bool:
	return family_ready and intensity == 0 and last_raw == 0 and not (OS.is_debug_build() and debug_override >= 0)

func _note_peaceful_ending() -> void:
	if not _can_schedule_silence() or _silence_phase != 0 or playing_level != 1:
		return
	_peaceful_endings += 1
	if _peaceful_endings >= _peaceful_goal:
		_silence_phase = 1
		_silence_remaining = _silence_rng.randf_range(SILENCE_MIN_SECONDS, SILENCE_MAX_SECONDS)
		_silence_fade_seconds = _silence_rng.randf_range(SILENCE_MIN_FADE, SILENCE_MAX_FADE)

func _advance_silence(delta: float) -> void:
	if not family_ready:
		_reset_silence()
		return
	var calm: bool = _can_schedule_silence()
	if not calm:
		_peaceful_endings = 0
		if _silence_phase != 0:
			# A fresh visible threat interrupts silence before normal rise/dwell.
			# Manual previews remain authoritative.
			if not (OS.is_debug_build() and debug_override >= 0):
				intensity = maxi(intensity, last_raw)
			_track_seconds = maxf(_track_seconds, float(tuning["dwell"]))
			if _silence_phase != 3 or _silence_fade_seconds != SILENCE_THREAT_RETURN:
				_silence_phase = 3
				_silence_remaining = 0.0
				_silence_fade_seconds = SILENCE_THREAT_RETURN
			# Shorten an in-progress crossfade without a gain discontinuity.
			if _fade >= 0.0:
				var old_duration: float = _ending_fade_seconds if _ending_fade_seconds > 0.0 else float(tuning["fade"])
				if old_duration > SILENCE_THREAT_RETURN:
					_fade = _fade / old_duration * SILENCE_THREAT_RETURN
					_ending_fade_seconds = SILENCE_THREAT_RETURN
	match _silence_phase:
		1:
			_silence_gain = move_toward(_silence_gain, 0.0, delta / _silence_fade_seconds)
			if _silence_gain <= 0.0:
				_silence_phase = 2
		2:
			_silence_remaining = maxf(0.0, _silence_remaining - delta)
			if _silence_remaining <= 0.0:
				_silence_phase = 3
				_silence_fade_seconds = SILENCE_PEACE_RETURN
		3:
			_silence_gain = move_toward(_silence_gain, 1.0, delta / _silence_fade_seconds)
			if _silence_gain >= 1.0:
				_reset_silence()

func _advance_playback(delta: float) -> void:
	_advance_silence(delta)
	_advance_music_tracks(delta)
	# Keep the timeline running beneath silence; never change the shared bus.
	if family_ready and _fade < 0.0 and _players[_current].playing:
		_set_gain(_players[_current], 1.0)

func _advance_music_tracks(delta: float) -> void:
	_track_seconds += delta
	if family_ready:
		_family_seconds += delta
	if _fade >= 0.0:
		_fade += delta
		var fade_duration: float = _ending_fade_seconds if _ending_fade_seconds > 0.0 else float(tuning["fade"])
		var fraction: float = clampf(_fade / maxf(0.1, fade_duration), 0.0, 1.0)
		_set_gain(_players[_current], sin(fraction * PI * 0.5))
		_set_gain(_players[1 - _current], cos(fraction * PI * 0.5))
		if fraction >= 1.0:
			_players[1 - _current].stop()
			_fade = -1.0
			_ending_fade_seconds = 0.0
		return
	# A manual family selection can switch at the same intensity immediately.
	if family_ready and OS.is_debug_build() and family_names.has(debug_family) and current_family != debug_family:
		_activate_family(debug_family)
		_play_level(intensity, true)
		return
	var can_switch: bool = _track_seconds >= float(tuning["dwell"]) or (OS.is_debug_build() and debug_override >= 0)
	if intensity == 0 and not family_ready:
		if not _players[_current].playing:
			playing_level = 0
		elif can_switch:
			# Crossfade to an empty player, then stop the outgoing stream.
			_current = 1 - _current
			_players[_current].stop()
			playing_level = 0
			_fade = 0.0
		return
	if not _players[_current].playing:
		# Natural ending may already have passed (e.g. after a long frame).
		# Do not rotate at initial startup or on an intensity transition.
		if family_ready and playing_level > 0:
			_note_peaceful_ending()
			if _silence_phase == 0:
				_rotate_at_ending()
		_play_level(intensity, playing_level == 0 or family_ready, float(tuning["ending_fade"]) if family_ready and playing_level > 0 else 0.0)
	elif can_switch and should_switch(playing_level, _available_level(intensity)) and _available_level(intensity) != 0:
		_play_level(intensity, true, SILENCE_THREAT_RETURN if _silence_phase == 3 and not _can_schedule_silence() else 0.0)
	elif family_ready:
		# Use the actual remaining audio time, not a shared duration or
		# normalized percentage. Each cover can have its own length.
		var player: AudioStreamPlayer = _players[_current]
		var duration: float = player.stream.get_length() if player.stream != null else 0.0
		var remaining: float = duration - player.get_playback_position()
		var fade_window: float = ending_crossfade(duration, remaining, float(tuning["ending_fade"]))
		if fade_window > 0.0:
			_note_peaceful_ending()
			if _silence_phase == 0:
				_rotate_at_ending()
			_play_level(intensity, true, fade_window)

# Return zero until the ending window. Short tracks must not begin their
# replacement immediately, and late frames only fade for the time left.
static func ending_crossfade(duration: float, remaining: float, configured: float) -> float:
	if duration <= 0.0:
		return 0.0
	var lead: float = minf(maxf(0.1, configured), duration * 0.25)
	if remaining > lead:
		return 0.0
	return maxf(0.1, minf(lead, remaining))

# Pirates are always hostile, but do not constitute a declared war.
# The central Empire can raise tension, but is not a competing player.
static func war_intensity_bonus(state: Dictionary, player: int) -> int:
	var opponents: int = 0
	var wars: int = 0
	var any_war: bool = false
	for other in state.get("teams", {}):
		var id: int = int(other)
		if id <= 0 or id == player or state.get("eliminated", []).has(id):
			continue
		var at_war: bool = ECON.diplomatic_relation(state, player, id) == ECON.DIPLO_WAR
		any_war = any_war or at_war
		if ECON.is_imperial_owner(state, id):
			continue
		opponents += 1
		wars += int(at_war)
	if opponents > 0 and wars == opponents:
		return 2
	return 1 if any_war else 0

func _sample(state: Dictionary, player: int, fog: RefCounted, seconds: float) -> int:
	var now: float = float(state.get("elapsed", 0.0))
	var team: int = ECON.combat_group(state, player)
	var size: Vector2 = state["map"]["size"]
	var current_health: Dictionary = {}
	var stations: Array[Vector2] = []
	var engagements: int = 0
	var station_hit: bool = false
	var threats: int = 0
	var station_threat: bool = false
	for index in range(state["planets"].size()):
		var system: Dictionary = state["planets"][index]
		if int(system.get("owner", 0)) != player or not ECON.has_station(system):
			continue
		var station: Dictionary = system["station"]
		var key: int = -index - 1
		var hp: float = float(station.get("hp", 0.0)) + float(station.get("shield", 0.0))
		current_health[key] = hp
		if _health.has(key) and hp < float(_health[key]) - ECON.EPS:
			station_hit = true
		stations.append(ECON.station_position(state, index, now))
		for weapon in station.get("weapons", []):
			if float(weapon.get("laser_until", -INF)) >= now:
				engagements += 1
				break
		if float(station.get("missile_until", -INF)) >= now:
			engagements += 1
	for craft in state["ships"]:
		var owner: int = int(craft["owner"])
		var id: int = int(craft["id"])
		if owner == player:
			var hp: float = float(craft.get("hp", 0.0)) + float(craft.get("shield", 0.0))
			current_health[id] = hp
			var damaged: bool = _health.has(id) and hp < float(_health[id]) - ECON.EPS
			var firing: bool = float(craft.get("stance_hit_time", -INF)) >= now - 1.0 or float(craft.get("cannon_until", -INF)) >= now
			for shot in craft.get("mounted_shots", []):
				if float(shot.get("until", -INF)) >= now:
					firing = true
					break
			if damaged or firing:
				engagements += 1
			continue
		if fog.observing or not ECON.empires_hostile(state, player, owner) or not ECON.armed(craft):
			continue
		var point: Vector2 = craft.get("position", Vector2.INF)
		if not point.is_finite():
			continue
		if not fog.is_sensor_contact(id) and not (fog.is_visible(point, size) and ECON.ship_visible_to_team(state, craft, team)):
			continue
		threats += 1
		if not station_threat:
			for station_point in stations:
				if point.distance_squared_to(station_point) <= pow(float(tuning["radius"]), 2.0):
					station_threat = true
					break
	var losses: int = 0
	var latest: int = _last_destruction
	for event in state.get("ship_destructions", []):
		var sequence: int = int(event.get("sequence", 0))
		if _last_destruction >= 0 and sequence > _last_destruction and int(event.get("owner", 0)) == player:
			losses += 1
		latest = maxi(latest, sequence)
	_last_destruction = maxi(0, latest)
	_health = current_health
	last_signals = {
		"threats": threats, "engagements": engagements, "losses": losses,
		"station_hit": int(station_hit), "station_threat": int(station_threat),
		"war": war_intensity_bonus(state, player), "scenario": scenario_intensity,
	}
	return evaluate_signals(debug_signals if OS.is_debug_build() and debug_simulate else last_signals, seconds)

func evaluate_signals(signals: Dictionary, seconds: float) -> int:
	_combat_hold = maxf(0.0, _combat_hold - seconds)
	_crisis_hold = maxf(0.0, _crisis_hold - seconds)
	var engagements: int = int(signals.get("engagements", 0))
	var losses: int = int(signals.get("losses", 0))
	if engagements > 0 or losses > 0:
		_combat_hold = float(tuning["combat_hold"])
	if bool(signals.get("station_hit", false)) or engagements >= int(tuning["crisis_engagements"]) or losses >= int(tuning["crisis_losses"]):
		_crisis_hold = float(tuning["crisis_hold"])
	var raw: int = 0
	if int(signals.get("threats", 0)) > 0:
		raw = 2
	if _combat_hold > 0.0:
		raw = 3
	if _crisis_hold > 0.0 or bool(signals.get("station_threat", false)):
		raw = 4
	return clampi(maxi(raw + int(signals.get("war", 0)), int(signals.get("scenario", 0))), 0, 5)
