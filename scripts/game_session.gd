extends Node
## Persistent ENet session. All RPC endpoints live here, not on changing scenes.
## The host is authoritative for lobby, load barrier, and territory ownership.
signal phase_changed
signal roster_changed
signal chat_changed
signal status_changed
signal owners_changed
signal economy_changed
signal lobbies_changed
signal save_finished(message: String, success: bool)
signal checkpoint_failed(message: String)
signal solo_menu_pause_changed

const RULES = preload("res://scripts/lobby_rules.gd")
const ARENA = preload("res://scripts/arena_rules.gd")
const ARENA_SFX = preload("res://scripts/match_sfx.gd")
signal arena_changed
const ECONOMY = preload("res://scripts/economy_rules.gd")
const AUTHORITY_WORKER = preload("res://scripts/authority_worker.gd")
const SNAPSHOT_CODEC = preload("res://scripts/snapshot_codec.gd")
const SAVES = preload("res://scripts/local_saves.gd")
const MAP = preload("res://scripts/planet_map.gd")
const SIM_STEP: float = 0.1
const SNAPSHOT_INTERVAL: float = 0.2 # Local authority UI refresh.
const REPLICATION_INTERVAL: float = 0.5
# 35 records x 32 bytes = 1120 bytes, leaving room for RPC/ENet headers.
# IDs/positions retain precision; heading, velocity and thrust use half floats.
const MOTION_RECORD_BYTES: int = 32
const MOTION_BATCH: int = 35
const PORT: int = 24567
const DISCOVERY_PORT: int = 24568
const DISCOVERY_QUERY: String = "SOLARCHY_DISCOVER_1:"
const DISCOVERY_TTL_MS: int = 6500
const MAX_CHAT: int = 250
const CHAT_HISTORY: int = 100
const LOAD_TIMEOUT_SECONDS: float = 20.0

var phase: String = "offline" # offline / connecting / lobby / loading / match
var status: String = ""
var display_name: String = "Player"
var players: Dictionary = {}
var history: Array[Dictionary] = []
var match_chat: Array[Dictionary] = []
var last_message: Dictionary = {}
var owners: Array[int] = []
var economy: Dictionary = {}
# In threaded mode economy is a detached presentation/replication snapshot.
# Only the worker owns mutable authority; main-thread jobs contain values.
var threaded_authority_requested: bool = not OS.get_cmdline_user_args().has("--solarchy-synchronous") and (bool(ProjectSettings.get_setting("solarchy/performance/threaded_authority", true)) or OS.get_cmdline_user_args().has("--solarchy-threaded"))
var threaded_authority_active: bool = false
var _authority_worker := AUTHORITY_WORKER.new()
var _authority_jobs: Array[Dictionary] = []
var _authority_tick_queued: bool = false
var _authority_publishing: bool = false
var diagnostic_worker_overruns: int = 0
var diagnostic_worker_snapshot_ms: float = 0.0
# Local timings: applying a worker result includes synchronous UI signals,
# snapshot encoding and motion sends; publication is a subset of that time.
var diagnostic_worker_apply_ms: float = 0.0
var diagnostic_worker_publish_ms: float = 0.0
var is_solo: bool = false
var tutorial_active: bool = false
# Solo-only preview lifecycle; not a lobby mode or network command.
var campaign_preview_chapter: int = 0
var campaign_preview_return: Dictionary = {}
var restored_game: bool = false
var _campaign_frontier: int = 0
var campaign_run_id: String = SAVES.LEGACY_RUN
var restore_title: String = ""
var restore_occupants: Dictionary = {}
var _restore_guests: Dictionary = {}
var _restore_state: Dictionary = {}
var _restore_seats: Dictionary = {}
var _restore_connections: Dictionary = {}
var _local_restore_seat: int = 0
var _network_save_roster_complete: bool = true
var _campaign_checkpoint_key: String = ""
var _save_pending: bool = false
var game_mode: String = RULES.MODE_RTS
var council_tournament: bool = false
var council_loading: bool = false
var council_loaded: Dictionary = {}
var arena: Dictionary = {}
var arena_inputs: Dictionary = {}
var arena_triggers: Dictionary = {}
var arena_publish_elapsed: float = 0.0
var arena_input_sequence: int = 0
var map_layout: String = MAP.default_layout_for_mode(RULES.MODE_RTS)
var pirate_level: String = MAP.DEFAULT_PIRATES
var map_settings: Dictionary = MAP.normalize_settings()
var lobby_map_seed: int = 0
var discovered_lobbies: Dictionary = {}
var discovery_host: PacketPeerUDP
var discovery_browser: PacketPeerUDP
var discovery_nonce: String = ""
var discovery_target: String = ""
var discovery_next: int = 0
var round_id: int = 0
# Debug-only client music telemetry, never part of authority or snapshots.
var debug_music_levels: Dictionary = {}
var loaded: Dictionary = {}
var load_timer: Timer
var economy_timer: Timer
var snapshot_elapsed: float = 0.0
var snapshot_revision: int = 0
var snapshot_sent: Dictionary = {}
var snapshot_pending: Dictionary = {}
var snapshot_full_only: Dictionary = {}
var replication_elapsed: float = 0.0
var scheduled_snapshot_revision: int = 0
var urgent_snapshot_revision: int = 0
var motion_revision: int = 0
var motion_base_revision: int = 0
var motion_samples: Dictionary = {}
var motion_ship_ids: Dictionary = {}
# Authoritative initial map is sent with the first reliable state of each round.
# Later ore updates refer to this immutable template, not a previous snapshot.
var replication_map_template: Dictionary = {}
var replication_planet_template: Array = []
var last_sent_motion: Dictionary = {}
const MOTION_REFRESH_TICKS: int = 10

func _ready() -> void:
	# Global policy: Tab and Shift+Tab belong to RTS selection subgroups.
	# Also enforce at startup if a future editor rewrites built-in bindings.
	for action in [&"ui_focus_next", &"ui_focus_prev"]:
		if InputMap.has_action(action):
			InputMap.action_erase_events(action)
	multiplayer.peer_connected.connect(_peer_connected)
	multiplayer.peer_disconnected.connect(_peer_disconnected)
	multiplayer.connected_to_server.connect(_connected)
	multiplayer.connection_failed.connect(_connection_failed)
	multiplayer.server_disconnected.connect(_server_disconnected)
	load_timer = Timer.new()
	load_timer.one_shot = true
	load_timer.wait_time = LOAD_TIMEOUT_SECONDS
	load_timer.timeout.connect(_load_timed_out)
	add_child(load_timer)
	economy_timer = Timer.new()
	economy_timer.wait_time = SIM_STEP
	economy_timer.timeout.connect(_economy_tick)
	add_child(economy_timer)
	var discovery_timer := Timer.new()
	discovery_timer.wait_time = 0.25
	discovery_timer.timeout.connect(_poll_discovery)
	add_child(discovery_timer)
	discovery_timer.start()

func _set_phase(value: String) -> void:
	if phase != value:
		phase = value
		phase_changed.emit()

func _status(value: String) -> void:
	status = value
	status_changed.emit()

func _sanitize_name(value: String) -> String:
	var clean: String = value.replace("\n", " ").replace("\r", " ").strip_edges().substr(0, 24)
	return clean if not clean.is_empty() else "Player"

## Tutorial opening uses the ordinary solo authority with a restricted map.
func start_tutorial() -> bool:
	return start_solo(1, [], [], 827, MAP.DEFAULT_LAYOUT, RULES.MODE_RTS, MAP.DEFAULT_PIRATES, {}, true)

func start_campaign_preview(chapter: int, fleet: Array = []) -> bool:
	if chapter < 1 or chapter > 8 or phase != "offline":
		return false
	var spec: Dictionary = ECONOMY.CAMPAIGN_MISSION.definition(chapter)
	return start_solo(1, spec["opponents"], [], spec["seed"], spec["layout"], RULES.MODE_CONQUEST, MAP.DEFAULT_PIRATES, spec["settings"], false, chapter, fleet)

func campaign_progress(run_id: String = campaign_run_id) -> Dictionary:
	var progress: Dictionary = SAVES.campaign_progress(run_id)
	if progress.has("error"):
		return progress
	var chapter: Variant = progress.get("chapter")
	if not chapter is int or chapter < 1 or chapter > ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS + 1:
		return {"error": "Campaign progress is not supported."}
	if progress.has("fleet") and (chapter == 1 or not ECONOMY.valid_campaign_fleet(progress["fleet"])):
		return {"error": "Campaign fleet is damaged or incompatible."}
	if progress.has("fleet"):
		var counts: Dictionary = {}
		for ship: Dictionary in progress["fleet"]:
			counts[ship["kind"]] = int(counts.get(ship["kind"], 0)) + 1
		progress["ship_counts"] = counts
	return progress

func start_campaign(chapter: int, run_id: String = SAVES.LEGACY_RUN) -> bool:
	var progress := campaign_progress(run_id)
	if progress.has("error") or chapter != mini(int(progress["chapter"]), ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS):
		return false
	# The final mission can be replayed, but its victory fleet starts the next chapter, not the replay.
	var fleet: Array = progress.get("fleet", []) if chapter == progress["chapter"] else []
	if not start_campaign_preview(chapter, fleet):
		return false
	campaign_run_id = run_id
	_campaign_frontier = int(progress["chapter"])
	return true

func take_campaign_preview_return() -> Dictionary:
	var result: Dictionary = campaign_preview_return
	campaign_preview_return = {}
	return result

func can_save_game() -> bool:
	var owns_match: bool = is_solo or (multiplayer.is_server() and _network_save_roster_complete
		and not _connected_guests().is_empty())
	return (owns_match and phase == "match" and game_mode in [RULES.MODE_RTS, RULES.MODE_CONQUEST]
		and campaign_preview_chapter <= ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS
		and not economy.is_empty() and economy.get("match_result", {}).is_empty())

func can_load_game() -> bool:
	return not _save_pending and (phase == "offline" or (is_solo and phase == "match" and game_mode != RULES.MODE_ARENA))

func set_solo_menu_paused(value: bool) -> void:
	if is_solo and phase == "match" and game_mode != RULES.MODE_ARENA and economy_timer.paused != value:
		economy_timer.paused = value
		if value and _authority_tick_queued:
			for index in range(_authority_jobs.size() - 1, -1, -1):
				if _authority_jobs[index]["kind"] == "tick":
					_authority_jobs.remove_at(index)
					break
			_authority_tick_queued = false
		solo_menu_pause_changed.emit()

func solo_menu_paused() -> bool:
	return is_solo and phase == "match" and economy_timer.paused

func request_save_game(slot: String, display_name: String) -> void:
	if not can_save_game() or _save_pending:
		save_finished.emit("Cannot save now.", false)
		return
	if not SAVES.valid_manual_slot(slot) or not SAVES.valid_display_name(display_name):
		save_finished.emit("Invalid save name or ID.", false)
		return
	if threaded_authority_active:
		_save_pending = true
		_authority_jobs.append({"kind": "save", "slot": slot, "display_name": display_name})
		_pump_authority_jobs()
	else:
		_finish_save_game(slot, display_name, economy)

func _save_payload(state: Dictionary) -> Dictionary:
	return {"state": state, "players": players, "mode": game_mode, "layout": map_layout,
		"pirates": pirate_level, "settings": map_settings, "seed": lobby_map_seed,
		"tutorial": tutorial_active, "chapter": campaign_preview_chapter, "run_id": campaign_run_id,
		"multiplayer": not is_solo}

func _finish_save_game(slot: String, display_name: String, state: Dictionary) -> void:
	_save_pending = false
	if not is_solo and not _network_save_roster_complete:
		save_finished.emit("Cannot save after a player disconnects.", false)
		return
	if not state.get("match_result", {}).is_empty():
		save_finished.emit("Cannot save a finished match.", false)
		return
	var success: bool = SAVES.save_match(slot, _save_payload(state), display_name)
	save_finished.emit("Game saved." if success else "Could not write save.", success)

func _campaign_retry_chapter() -> int:
	if is_solo and phase == "match" and economy.get("match_result", {}).get("reason") == "campaign_failed":
		return campaign_preview_chapter
	return 0

func can_retry_campaign_checkpoint() -> bool:
	var chapter: int = _campaign_retry_chapter()
	return chapter > 0 and can_load_game() and SAVES.match_info(SAVES.checkpoint_slot(campaign_run_id)).get("chapter") == chapter

func retry_campaign_checkpoint() -> String:
	var chapter: int = _campaign_retry_chapter()
	if chapter <= 0:
		return "Checkpoint retry is only available after mission failure."
	return load_game(SAVES.checkpoint_slot(campaign_run_id), chapter)

func next_campaign_briefing_chapter() -> int:
	var next: int = campaign_preview_chapter + 1
	if not is_solo or phase != "match" or _save_pending or campaign_preview_chapter <= 0 or next > ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS:
		return 0
	# Only the victory that unlocked this chapter can offer to start it.
	if economy.get("match_result", {}).get("reason") == "campaign_complete" and _campaign_checkpoint_key == "victory" and _campaign_frontier == next:
		return next
	return 0

func open_next_campaign_briefing() -> String:
	var next: int = next_campaign_briefing_chapter()
	if next == 0:
		return "Next mission is not available."
	_return_from_solo(next)
	return ""

func load_game(slot: String, expected_chapter: int = -1) -> String:
	if not can_load_game():
		return "Cannot load now."
	var saved: Dictionary = SAVES.load_match(slot)
	if saved.is_empty():
		return "Save not found."
	if saved.has("error"):
		return str(saved["error"])
	if not _valid_saved_game(saved):
		return "Save is damaged or incompatible."
	if saved.get("multiplayer", false):
		return "Open this save from Multiplayer."
	var chapter: int = saved["chapter"]
	if expected_chapter >= 0 and chapter != expected_chapter:
		return "Checkpoint belongs to another mission."
	var run_id: String = saved.get("run_id", SAVES.LEGACY_RUN)
	if not SAVES.valid_run_id(run_id) or (chapter > 0 and not SAVES.valid_manual_slot(slot) and slot != SAVES.checkpoint_slot(run_id)):
		return "Save belongs to another campaign."
	var progress := campaign_progress(run_id) if chapter > 0 else {}
	if chapter > 0 and progress.has("error") and not SAVES.valid_manual_slot(slot):
		return str(progress["error"])
	_reset_network()
	is_solo = true
	restored_game = true
	campaign_preview_chapter = chapter
	campaign_run_id = run_id
	_campaign_frontier = int(progress.get("chapter", 0))
	tutorial_active = saved["tutorial"]
	game_mode = saved["mode"]
	map_layout = saved["layout"]
	pirate_level = saved["pirates"]
	map_settings = saved["settings"]
	round_id = 1
	var state: Dictionary = saved["state"]
	_campaign_checkpoint_key = _checkpoint_key(state)
	_activate_match(saved["players"], saved["seed"], state)
	get_tree().call_deferred("change_scene_to_file", _match_scene_path())
	return ""

func _valid_saved_game(saved: Dictionary) -> bool:
	var state: Variant = saved.get("state")
	var roster: Variant = saved.get("players")
	var chapter: Variant = saved.get("chapter")
	if not state is Dictionary or not roster is Dictionary or not roster.has(1) or not chapter is int or chapter < 0 or chapter > ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS:
		return false
	if saved.get("mode") not in [RULES.MODE_RTS, RULES.MODE_CONQUEST] or not saved.get("layout") is String or not MAP.valid_layout(saved["layout"]) or saved.get("pirates") not in MAP.PIRATE_LEVELS:
		return false
	if not saved.get("seed") is int or not saved.get("settings") is Dictionary or not saved.get("tutorial") is bool:
		return false
	if saved.has("run_id") and not saved["run_id"] is String:
		return false
	if saved.has("multiplayer") and not saved["multiplayer"] is bool:
		return false
	var map_data: Variant = state.get("map")
	if not map_data is Dictionary or not state.get("planets") is Array or not state.get("ships") is Array or not state.get("teams") is Dictionary or not state["teams"].has(1):
		return false
	if not state.get("match_result") is Dictionary or not state["match_result"].is_empty() or not state.get("elapsed") is float or not is_finite(state["elapsed"]) or not state.get("time_speed") is int or state["time_speed"] not in ECONOMY.AUTHORITY_MATCH_SPEEDS:
		return false
	if chapter != map_data.get("campaign_preview_chapter", 0) or bool(saved["tutorial"]) != map_data.has("tutorial_active_systems"):
		return false
	return chapter == 0 or (state.get("campaign_mission") is Dictionary and state["campaign_mission"].get("chapter") == chapter and state["campaign_mission"].get("status") == "running")

func _checkpoint_key(state: Dictionary) -> String:
	var completed: PackedStringArray = []
	for row in state.get("campaign_mission", {}).get("objectives", []):
		if row["status"] == "complete" and not bool(row.get("optional", false)):
			completed.append(row["id"])
	return str(completed)

func _update_campaign_save() -> void:
	if not is_solo or _campaign_frontier != campaign_preview_chapter or campaign_preview_chapter <= 0:
		return
	var result: Dictionary = economy["match_result"]
	if result.get("reason") == "campaign_complete":
		# Do not advance a completed chapter twice or overwrite a newer profile.
		var next: int = campaign_preview_chapter + 1
		if _campaign_checkpoint_key != "victory":
			_campaign_checkpoint_key = "victory"
			var fleet: Array = ECONOMY.campaign_survivors(economy)
			var success: bool = ECONOMY.valid_campaign_fleet(fleet) and SAVES.advance_campaign_progress(campaign_preview_chapter, fleet, campaign_run_id)
			if success:
				_campaign_frontier = next
			else:
				checkpoint_failed.emit("Could not save campaign progress.")
	elif result.is_empty():
		var key := _checkpoint_key(economy)
		if key != _campaign_checkpoint_key:
			_campaign_checkpoint_key = key
			if not SAVES.save_match(SAVES.checkpoint_slot(campaign_run_id), _save_payload(economy)):
				checkpoint_failed.emit("Could not write checkpoint.")

## Solo runs the same authoritative match simulation as a host, with no ENet peer.
func start_solo(team: int = 1, opponent_teams: Array = [], colors: Array = [], map_seed: Variant = null, layout: String = "", mode: String = RULES.MODE_RTS, pirates: String = MAP.DEFAULT_PIRATES, settings: Dictionary = {}, tutorial: bool = false, preview_chapter: int = 0, campaign_fleet: Array = []) -> bool:
	if preview_chapter < 0 or preview_chapter > 8 or (preview_chapter > 0 and (tutorial or mode != RULES.MODE_CONQUEST or opponent_teams.size() != (0 if preview_chapter <= ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS else 1))):
		return false
	if tutorial and (not opponent_teams.is_empty() or mode != RULES.MODE_RTS):
		return false
	if phase != "offline" or (not layout.is_empty() and not MAP.valid_layout(layout)) or not RULES.valid_mode(mode) or not MAP.PIRATE_LEVELS.has(pirates):
		return false
	if not RULES.valid_team(team) or opponent_teams.size() > RULES.MAX_PLAYERS - 1:
		return false
	for opponent_team in opponent_teams:
		if not RULES.valid_team(int(opponent_team)):
			return false
	if not colors.is_empty():
		if colors.size() != opponent_teams.size() + 1:
			return false
		var used: Dictionary = {}
		for choice in colors:
			if not choice is int or int(choice) < 1 or int(choice) > RULES.MAX_PLAYERS or used.has(choice):
				return false
			used[choice] = true
	is_solo = true
	campaign_preview_chapter = preview_chapter
	campaign_run_id = SAVES.LEGACY_RUN
	campaign_preview_return = {}
	tutorial_active = tutorial
	game_mode = mode
	if layout.is_empty() and not tutorial and preview_chapter == 0:
		layout = MAP.default_layout_for_mode(mode)
	map_layout = MAP.layout_for_mode(layout, mode, opponent_teams.size() + 1)
	pirate_level = pirates
	map_settings = MAP.normalize_settings(settings)
	players = {1: {"name": "Marcus Vale" if preview_chapter > 0 and preview_chapter <= ECONOMY.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS else "Meridian" if preview_chapter > 0 else _sanitize_name(display_name), "team": team, "ready": true, "color": 1 if colors.is_empty() else int(colors[0])}}
	for i in range(opponent_teams.size()):
		players[i + 2] = {"name": RULES.ai_name(i), "team": int(opponent_teams[i]), "ready": true, "ai": true, "color": i + 2 if colors.is_empty() else int(colors[i + 1])}
	history.clear()
	last_message.clear()
	round_id = 1
	_activate_match(players, int(randi()) if map_seed == null else int(map_seed), {}, campaign_fleet)
	get_tree().call_deferred("change_scene_to_file", _match_scene_path())
	return true

func leave_solo() -> void:
	if not is_solo or phase != "match":
		return
	if _save_pending:
		push_warning("Wait for the save to finish before leaving.")
		return
	var chapter: int = campaign_preview_chapter
	if _campaign_frontier == chapter and _campaign_checkpoint_key == "victory":
		_campaign_checkpoint_key = ""
		_update_campaign_save()
		if _campaign_frontier == chapter:
			return
	_return_from_solo()

func _return_from_solo(briefing_chapter: int = 0) -> void:
	var chapter: int = campaign_preview_chapter
	var run_id: String = campaign_run_id
	var completed: bool = chapter > 0 and economy.get("match_result", {}).get("reason", "") in ["campaign_preview", "campaign_complete"]
	_reset_network()
	if chapter > 0:
		campaign_preview_return = {"chapter": chapter, "victory": completed, "briefing_chapter": briefing_chapter, "run_id": run_id}
	_status("")
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")

func host_game(wanted_name: String) -> bool:
	return _host_game(wanted_name, {}, "", RULES.MAX_PLAYERS - 1)

func _host_game(wanted_name: String, saved: Dictionary, title: String, guest_capacity: int) -> bool:
	if phase != "offline":
		return false
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_server(PORT, guest_capacity, 3)
	if err != OK:
		_status("Could not host (error %d). Check UDP %d." % [err, PORT])
		return false
	multiplayer.multiplayer_peer = peer
	is_solo = false
	game_mode = RULES.MODE_RTS
	map_layout = MAP.default_layout_for_mode(game_mode)
	pirate_level = MAP.DEFAULT_PIRATES
	map_settings = MAP.normalize_settings()
	lobby_map_seed = int(randi())
	display_name = _sanitize_name(wanted_name)
	players = {1: {"name": display_name, "team": 1, "ready": true, "color": 1}}
	if not saved.is_empty():
		restore_title = title
		_restore_state = saved["state"]
		_restore_seats = saved["players"]
		_restore_connections = {1: 1}
		restore_occupants = {1: display_name}
		players = _restore_seats.duplicate(true)
		RULES.reset_guest_ready(players)
		map_layout = saved["layout"]
		game_mode = saved["mode"]
		pirate_level = saved["pirates"]
		map_settings = MAP.normalize_settings(saved["settings"])
		lobby_map_seed = saved["seed"]
	history.clear()
	last_message.clear()
	round_id = 0
	owners.clear()
	stop_lobby_browser()
	discovery_host = PacketPeerUDP.new()
	if discovery_host.bind(DISCOVERY_PORT, "0.0.0.0") != OK:
		discovery_host = null
	_set_phase("lobby")
	_status("" if not saved.is_empty() else "Waiting for players (2–%d required to start)." % RULES.MAX_PLAYERS)
	roster_changed.emit()
	chat_changed.emit()
	return true

func host_saved_game(slot: String, wanted_name: String) -> String:
	if phase != "offline" or not SAVES.valid_manual_slot(slot):
		return "Cannot host this save now."
	var saved := SAVES.load_match(slot)
	if saved.is_empty():
		return "Save not found."
	if saved.has("error"):
		return str(saved["error"])
	if not _valid_saved_game(saved) or not saved.get("multiplayer", false) or saved["chapter"] != 0 or saved["tutorial"]:
		return "Not a compatible multiplayer save."
	var roster: Dictionary = saved["players"]
	var humans: int = _restore_human_count(roster, saved["state"]["teams"])
	if humans < 2:
		return "Saved factions are incompatible."
	var title: String = SAVES.display_title(slot, SAVES.match_info(slot))
	if not _host_game(wanted_name, saved, title, humans - 1):
		return status
	return ""

func _restore_human_count(roster: Dictionary, teams: Dictionary) -> int:
	if roster.size() > RULES.MAX_PLAYERS:
		return 0
	var humans: int = 0
	var colors: Dictionary = {}
	for id in roster:
		var entry: Variant = roster[id]
		if not id is int or id < 1 or not entry is Dictionary or not entry.get("name") is String or not entry.get("color") is int or not entry.get("team") is int or not entry.get("ai", false) is bool:
			return 0
		var color: int = entry["color"]
		if color < 1 or color > RULES.MAX_PLAYERS or colors.has(color) or not RULES.valid_team(entry["team"]) or teams.get(id) != entry["team"]:
			return 0
		colors[color] = true
		if not bool(entry.get("ai", false)):
			humans += 1
	return 0 if bool(roster[1].get("ai", false)) else humans

func local_faction_id() -> int:
	if is_solo:
		return 1
	return _local_restore_seat if not restore_title.is_empty() and not multiplayer.is_server() else multiplayer.get_unique_id()

func _sender_faction() -> int:
	return _peer_faction(multiplayer.get_remote_sender_id())

func _peer_faction(peer_id: int) -> int:
	return peer_id if restore_title.is_empty() else int(_restore_connections.get(peer_id, 0))

func restore_guest_options(faction: int) -> Dictionary:
	var options: Dictionary = {}
	for peer_id in _restore_guests:
		if _peer_faction(peer_id) in [0, faction]:
			options[peer_id] = _restore_guests[peer_id]
	return options

func restore_assigned_peer(faction: int) -> int:
	var peer_id: Variant = _restore_connections.find_key(faction)
	return 0 if peer_id == null else peer_id

func assign_restore_faction(faction: int, peer_id: int) -> String:
	if phase != "lobby" or not multiplayer.is_server() or restore_title.is_empty():
		return "Faction assignment is not available."
	if faction == 1 or not _restore_seats.has(faction) or bool(_restore_seats[faction].get("ai", false)):
		return "This faction cannot be reassigned."
	var prior: int = restore_assigned_peer(faction)
	if prior == peer_id:
		return ""
	if peer_id != 0 and (not _restore_guests.has(peer_id) or _peer_faction(peer_id) != 0):
		return "This player is unavailable or already assigned."
	if prior != 0:
		_restore_connections.erase(prior)
		restore_occupants.erase(faction)
	players[faction]["ready"] = false
	if peer_id != 0:
		_restore_connections[peer_id] = faction
		restore_occupants[faction] = _restore_guests[peer_id]
	_send_roster()
	return ""

func join_game(wanted_name: String, address: String) -> bool:
	if phase != "offline":
		return false
	var ip: String = address.strip_edges()
	if ip.is_empty():
		_status("Enter the host IP address.")
		return false
	var peer := ENetMultiplayerPeer.new()
	var err: int = peer.create_client(ip, PORT, 3)
	if err != OK:
		_status("Could not connect (error %d)." % err)
		return false
	multiplayer.multiplayer_peer = peer
	stop_lobby_browser()
	is_solo = false
	display_name = _sanitize_name(wanted_name)
	players.clear()
	history.clear()
	last_message.clear()
	round_id = 0
	owners.clear()
	_set_phase("connecting")
	_status("Connecting to %s:%d..." % [ip, PORT])
	return true

func leave_session() -> void:
	if phase == "offline":
		return
	_reset_network()
	_status("Disconnected.")

func _reset_network() -> void:
	_stop_authority_worker()
	match_chat.clear()
	stop_lobby_browser()
	if discovery_host != null:
		discovery_host.close()
		discovery_host = null
	load_timer.stop()
	economy_timer.stop()
	is_solo = false
	tutorial_active = false
	campaign_preview_chapter = 0
	campaign_preview_return = {}
	restored_game = false
	_campaign_frontier = 0
	campaign_run_id = SAVES.LEGACY_RUN
	_campaign_checkpoint_key = ""
	_save_pending = false
	restore_title = ""
	restore_occupants.clear()
	_restore_guests.clear()
	_restore_state.clear()
	_restore_seats.clear()
	_restore_connections.clear()
	_local_restore_seat = 0
	_network_save_roster_complete = true
	multiplayer.multiplayer_peer = OfflineMultiplayerPeer.new()
	players.clear()
	history.clear()
	last_message.clear()
	loaded.clear()
	owners.clear()
	economy.clear()
	_clear_arena()
	game_mode = RULES.MODE_RTS
	replication_map_template.clear()
	replication_planet_template.clear()
	last_sent_motion.clear()
	motion_samples.clear()
	motion_ship_ids.clear()
	map_layout = MAP.default_layout_for_mode(game_mode)
	pirate_level = MAP.DEFAULT_PIRATES
	map_settings = MAP.normalize_settings()
	lobby_map_seed = 0
	round_id = 0
	_set_phase("offline")
	roster_changed.emit()
	chat_changed.emit()
	owners_changed.emit()
	economy_changed.emit()

func _connected() -> void:
	if phase == "connecting":
		_rpc_register.rpc_id(1, display_name)
		_status("Connected. Joining lobby...")

func _connection_failed() -> void:
	if phase != "offline":
		_reset_network()
		_status("Connection failed. Check the host IP and UDP %d." % PORT)
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")

func _server_disconnected() -> void:
	if phase != "offline":
		_reset_network()
		_status("Host disconnected. Returned to menu.")
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")

func _peer_connected(peer_id: int) -> void:
	if not multiplayer.is_server():
		return
	if phase != "lobby" or (restore_title.is_empty() and players.size() >= RULES.MAX_PLAYERS):
		var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
		if peer != null:
			peer.disconnect_peer(peer_id)

func _peer_disconnected(peer_id: int) -> void:
	if multiplayer.is_server() and _restore_guests.has(peer_id):
		var seat: int = _peer_faction(peer_id)
		_restore_guests.erase(peer_id)
		_restore_connections.erase(peer_id)
		last_message.erase(peer_id)
		if seat > 0:
			restore_occupants.erase(seat)
			players[seat]["ready"] = false
		_clear_peer_replication(peer_id)
		if phase == "loading":
			loaded.erase(seat)
			_abort_loading("A saved faction lost its player. Assign a replacement.")
		elif phase == "match":
			_network_save_roster_complete = false
			_status("A player disconnected. Their faction remains on the map.")
		else:
			_status("A player disconnected.")
		_send_roster()
		return
	if not multiplayer.is_server() or not players.has(peer_id):
		return
	var name: String = str((players[peer_id] as Dictionary).get("name", "Player"))
	players.erase(peer_id)
	_clear_peer_replication(peer_id)
	loaded.erase(peer_id)
	last_message.erase(peer_id)
	_send_roster()
	_system_message("%s disconnected." % name)
	if phase == "loading":
		if players.size() < 2:
			_abort_loading("Not enough players to start. Returned to lobby.")
		else:
			_maybe_start_match()
	elif phase == "lobby":
		_status("Waiting for players.")
	elif phase == "match":
		_network_save_roster_complete = false
		if game_mode == RULES.MODE_ARENA:
			ARENA.disconnect_marine(arena, peer_id)
			arena_inputs.erase(peer_id)
			arena_triggers.erase(peer_id)
			_status("%s disconnected; disqualified." % name)
		else:
			_status("%s disconnected; their territory remains on the map." % name)

func _clear_peer_replication(peer_id: int) -> void:
	snapshot_sent.erase(peer_id)
	snapshot_pending.erase(peer_id)
	snapshot_full_only.erase(peer_id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_register(wanted_name: String) -> void:
	if not multiplayer.is_server():
		return
	var sender: int = multiplayer.get_remote_sender_id()
	if phase != "lobby" or not multiplayer.get_peers().has(sender):
		return
	if not restore_title.is_empty():
		if _restore_guests.has(sender):
			return
		_restore_guests[sender] = _sanitize_name(wanted_name)
		_rpc_history.rpc_id(sender, history)
		_send_roster()
		_system_message("%s joined." % _restore_guests[sender])
		return
	if not players.has(sender) and players.size() >= RULES.MAX_PLAYERS:
		return
	if players.has(sender):
		return
	var used_teams: Array[int] = []
	for entry in players.values():
		used_teams.append(int((entry as Dictionary).get("team", 1)))
	var team: int = 1
	while used_teams.has(team) and team < RULES.MAX_PLAYERS:
		team += 1
	var name: String = _sanitize_name(wanted_name)
	players[sender] = {"name": name, "team": team, "ready": false, "color": RULES.free_color(players)}
	_rpc_history.rpc_id(sender, history)
	_send_roster()
	_system_message("%s joined." % name)
	_status("Waiting for players to ready up.")

func _connected_guests() -> Array[int]:
	var ids: Array[int] = []
	var peer := multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if peer == null:
		return ids
	for id in multiplayer.get_peers():
		if not (players.has(id) if restore_title.is_empty() else _restore_guests.has(id)):
			continue
		var connection: ENetPacketPeer = peer.get_peer(id)
		if connection != null and connection.get_state() == ENetPacketPeer.STATE_CONNECTED:
			ids.append(id)
	return ids

func _send_roster() -> void:
	if not multiplayer.is_server():
		return
	var snapshot: Dictionary = players.duplicate(true)
	for id in _connected_guests():
		_rpc_roster.rpc_id(id, snapshot, map_layout, lobby_map_seed, game_mode, pirate_level, map_settings, restore_title, restore_occupants, _peer_faction(id))
	roster_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_roster(snapshot: Dictionary, layout: String, seed_value: int, mode: String, pirates: String, settings: Dictionary, saved_title: String, occupants: Dictionary, saved_seat: int) -> void:
	if phase == "offline" or not MAP.valid_layout(layout) or not RULES.valid_mode(mode) or not MAP.PIRATE_LEVELS.has(pirates):
		return
	map_layout = layout
	game_mode = mode
	pirate_level = pirates
	map_settings = MAP.normalize_settings(settings)
	lobby_map_seed = seed_value
	restore_title = saved_title
	restore_occupants = occupants
	_local_restore_seat = saved_seat
	players = snapshot.duplicate(true)
	if phase == "connecting":
		_set_phase("lobby")
		_status("Connected to lobby.")
	roster_changed.emit()

func choose_game_mode(mode: String) -> void:
	if phase != "lobby" or not restore_title.is_empty() or not multiplayer.is_server() or not RULES.valid_mode(mode) or mode == game_mode:
		return
	game_mode = mode
	map_layout = MAP.default_layout_for_mode(mode)
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Game mode changed; guests must ready up again.")

func _match_scene_path() -> String:
	return "res://scenes/arena.tscn" if game_mode == RULES.MODE_ARENA else "res://scenes/match.tscn"

func choose_map_layout(layout: String) -> void:
	if phase != "lobby" or not restore_title.is_empty() or not multiplayer.is_server() or MAP.layout_for_mode(layout, game_mode, players.size()) != layout or layout == map_layout:
		return
	map_layout = layout
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Map layout changed; guests must ready up again.")

func choose_map_setting(key: String, value: String) -> void:
	if phase != "lobby" or not restore_title.is_empty() or not multiplayer.is_server() or not MAP.MAP_PRESETS.has(key) or not MAP.MAP_PRESETS[key].has(value) or map_settings.get(key) == value:
		return
	map_settings[key] = value
	if key == "map_knowledge":
		lobby_map_seed = MAP.reroll_seed(lobby_map_seed)
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Game settings changed; guests must ready up again.")

func choose_pirate_level(pirates: String) -> void:
	if phase != "lobby" or not restore_title.is_empty() or not multiplayer.is_server() or not MAP.PIRATE_LEVELS.has(pirates) or pirates == pirate_level:
		return
	pirate_level = pirates
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Pirate intensity changed; guests must ready up again.")

func choose_lobby_seed(seed_value: int) -> void:
	if phase != "lobby" or not restore_title.is_empty() or not multiplayer.is_server() or seed_value == lobby_map_seed:
		return
	lobby_map_seed = seed_value
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Map seed changed; guests must ready up again.")

func reroll_lobby_map() -> void:
	if phase != "lobby" or not restore_title.is_empty() or not multiplayer.is_server():
		return
	lobby_map_seed = MAP.reroll_seed(lobby_map_seed)
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Map rerolled; guests must ready up again.")

# LAN broadcast plus a direct probe of the explicitly entered IPv4 address.
# This is not an internet matchmaking directory. Gameplay remains ENet.
func start_lobby_browser(address: String = "") -> void:
	if phase != "offline":
		return
	discovery_target = address.strip_edges()
	if discovery_browser == null:
		discovery_browser = PacketPeerUDP.new()
		if discovery_browser.bind(0, "0.0.0.0") != OK:
			discovery_browser = null
			return
		discovery_browser.set_broadcast_enabled(true)
		discovery_nonce = str(randi())
	discovery_next = 0
	_poll_discovery()

func stop_lobby_browser() -> void:
	if discovery_browser != null:
		discovery_browser.close()
		discovery_browser = null
	if not discovered_lobbies.is_empty():
		discovered_lobbies.clear()
		lobbies_changed.emit()

func _poll_discovery() -> void:
	if discovery_host != null:
		var connected: int = players.size() if restore_title.is_empty() else 1 + _restore_guests.size()
		var capacity: int = RULES.MAX_PLAYERS
		if not restore_title.is_empty():
			capacity = 0
			for entry: Dictionary in _restore_seats.values():
				if not bool(entry.get("ai", false)):
					capacity += 1
		for i in range(mini(32, discovery_host.get_available_packet_count())):
			var packet: PackedByteArray = discovery_host.get_packet()
			if phase != "lobby" or connected >= capacity or packet.size() > 64:
				continue
			var query: String = packet.get_string_from_utf8()
			if not query.begins_with(DISCOVERY_QUERY):
				continue
			var nonce: String = query.trim_prefix(DISCOVERY_QUERY)
			if not nonce.is_valid_int():
				continue
			var response: Dictionary = {"nonce": nonce, "version": str(ProjectSettings.get_setting("application/config/version")), "name": display_name, "players": connected, "layout": map_layout, "game_mode": game_mode}
			if discovery_host.set_dest_address(discovery_host.get_packet_ip(), discovery_host.get_packet_port()) == OK:
				discovery_host.put_packet(JSON.stringify(response).to_utf8_buffer())
	if discovery_browser == null or phase != "offline":
		return
	var now: int = Time.get_ticks_msec()
	if now >= discovery_next:
		discovery_next = now + 2000
		var query: PackedByteArray = (DISCOVERY_QUERY + discovery_nonce).to_utf8_buffer()
		var targets: Array[String] = ["255.255.255.255", "127.0.0.1"]
		if discovery_target.is_valid_ip_address() and not discovery_target.contains(":") and not targets.has(discovery_target):
			targets.append(discovery_target)
		for target in targets:
			if discovery_browser.set_dest_address(target, DISCOVERY_PORT) == OK:
				discovery_browser.put_packet(query)
	var changed: bool = false
	for i in range(mini(64, discovery_browser.get_available_packet_count())):
		var packet: PackedByteArray = discovery_browser.get_packet()
		var address: String = discovery_browser.get_packet_ip()
		if packet.size() > 1024 or discovery_browser.get_packet_port() != DISCOVERY_PORT:
			continue
		var decoded: Variant = JSON.parse_string(packet.get_string_from_utf8())
		if not decoded is Dictionary:
			continue
		var info: Dictionary = decoded
		if str(info.get("nonce", "")) != discovery_nonce or str(info.get("version", "")) != str(ProjectSettings.get_setting("application/config/version")):
			continue
		var count_value: Variant = info.get("players")
		if not (count_value is float or count_value is int):
			continue
		var count: int = int(count_value)
		var layout: String = str(info.get("layout", ""))
		if count < 1 or count >= RULES.MAX_PLAYERS or not MAP.valid_layout(layout):
			continue
		if discovered_lobbies.size() >= 128 and not discovered_lobbies.has(address):
			continue
		var name: String = _sanitize_name(str(info.get("name", "Host")))
		var previous: Dictionary = discovered_lobbies.get(address, {})
		changed = changed or previous.is_empty() or previous.get("name") != name or previous.get("players") != count or previous.get("layout") != layout
		discovered_lobbies[address] = {"name": name, "players": count, "layout": layout, "last_seen": now}
	for address in discovered_lobbies.keys():
		if now - int(discovered_lobbies[address]["last_seen"]) > DISCOVERY_TTL_MS:
			discovered_lobbies.erase(address)
			changed = true
	if changed:
		lobbies_changed.emit()

func toggle_ready() -> void:
	if phase != "lobby" or multiplayer.is_server():
		return
	var mine: Dictionary = players.get(local_faction_id(), {})
	if not mine.is_empty():
		_rpc_ready.rpc_id(1, local_faction_id(), not bool(mine.get("ready", false)))

@rpc("any_peer", "call_remote", "reliable")
func _rpc_ready(expected_faction: int, value: bool) -> void:
	if not multiplayer.is_server() or phase != "lobby":
		return
	var id: int = _sender_faction()
	if id != expected_faction or not players.has(id):
		return
	var entry: Dictionary = players[id]
	entry["ready"] = value
	players[id] = entry
	_send_roster()

func choose_team(_peer_id: int, _team: int) -> void:
	# Fixed team selection is retired. Kept for caller compatibility.
	pass

@rpc("any_peer", "call_remote", "reliable")
func _rpc_team(_team: int) -> void:
	pass

func _change_team(id: int, team: int) -> void:
	if not players.has(id) or not RULES.valid_team(team):
		return
	if bool(players[id].get("ai", false)) and not multiplayer.is_server():
		return
	var entry: Dictionary = players[id]
	if int(entry.get("team", 0)) == team:
		return
	entry["team"] = team
	players[id] = entry
	RULES.reset_guest_ready(players)
	_send_roster()
	_status("Teams changed; guests must ready up again.")

func choose_color(peer_id: int, choice: int) -> void:
	if phase != "lobby" or (peer_id != multiplayer.get_unique_id() and not (multiplayer.is_server() and bool(players.get(peer_id, {}).get("ai", false)))):
		return
	if multiplayer.is_server():
		_change_color(peer_id, choice)
	else:
		_rpc_color.rpc_id(1, choice)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_color(choice: int) -> void:
	if multiplayer.is_server() and phase == "lobby":
		_change_color(multiplayer.get_remote_sender_id(), choice)

func _change_color(id: int, choice: int) -> void:
	if not restore_title.is_empty():
		return
	if not players.has(id) or not RULES.color_available(players, id, choice):
		_send_roster() # Restore the authoritative selection after a racing request.
		return
	if int(players[id].get("color", 0)) == choice:
		return
	players[id]["color"] = choice
	_send_roster()

func send_chat(value: String) -> void:
	if phase not in ["lobby", "match"]:
		return
	if is_solo or multiplayer.is_server():
		_accept_chat(1, value)
	else:
		_rpc_chat_request.rpc_id(1, value)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_chat_request(value: String) -> void:
	if not multiplayer.is_server():
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	if phase == "lobby" and _restore_guests.has(peer_id):
		_accept_chat(peer_id, value, _restore_guests[peer_id])
	elif phase in ["lobby", "match"]:
		_accept_chat(_peer_faction(peer_id), value)

func _accept_chat(sender: int, value: String, lobby_guest_name: String = "") -> void:
	if phase not in ["lobby", "match"] or (lobby_guest_name.is_empty() and (not players.has(sender) or bool(players[sender].get("ai", false)))) or (phase == "match" and not _connected_match_player(sender)):
		return
	var now: int = Time.get_ticks_msec()
	if now - int(last_message.get(sender, -100000)) < 650:
		return
	var message: String = value.replace("\n", " ").replace("\r", " ").strip_edges().substr(0, MAX_CHAT)
	if message.is_empty():
		return
	last_message[sender] = now
	var name: String = lobby_guest_name if not lobby_guest_name.is_empty() else str(restore_occupants.get(sender, players[sender]["name"]))
	if phase == "match":
		if ECONOMY.pirate_aligned(economy, sender):
			name += " (Pirate)"
		var item: Dictionary = {"round": round_id, "sender": sender, "sender_name": name, "sender_color": int(players[sender].get("color", 0)), "message": message, "text": "%s: %s" % [name, message]}
		_store_chat(item)
		if not is_solo:
			for id in _connected_guests():
				_rpc_chat_item.rpc_id(id, item)
	else:
		_add_chat("%s: %s" % [name, message])

func _system_message(message: String) -> void:
	_add_chat("• " + message)

func _add_chat(message: String) -> void:
	var item: Dictionary = {"text": message}
	_store_chat(item)
	for id in _connected_guests():
		_rpc_chat_item.rpc_id(id, item)

func _store_chat(item: Dictionary) -> void:
	if item.has("round"):
		if phase != "match" or int(item["round"]) != round_id:
			return
		var received: Dictionary = item.duplicate(true)
		received["received_ms"] = Time.get_ticks_msec()
		match_chat.append(received)
		if match_chat.size() > CHAT_HISTORY:
			match_chat.pop_front()
		chat_changed.emit()
		return
	history.append(item.duplicate(true))
	if history.size() > CHAT_HISTORY:
		history.pop_front()
	chat_changed.emit()

@rpc("authority", "call_remote", "reliable")
func _rpc_chat_item(item: Dictionary) -> void:
	if phase != "offline":
		_store_chat(item)

@rpc("authority", "call_remote", "reliable")
func _rpc_history(items: Array) -> void:
	if phase == "offline":
		return
	history.clear()
	for item in items:
		if item is Dictionary:
			history.append((item as Dictionary).duplicate(true))
	while history.size() > CHAT_HISTORY:
		history.pop_front()
	chat_changed.emit()

# AI slots are host-owned roster entries, never ENet peer IDs.
func add_lobby_ai() -> void:
	if not restore_title.is_empty():
		return
	if not multiplayer.is_server() or phase != "lobby" or players.size() >= RULES.MAX_PLAYERS:
		return
	# ENet peer IDs are positive signed 32-bit integers. Allocate bots
	# above that range so they are positive empire IDs, but never peers.
	var id: int = RULES.FIRST_AI_ID
	while players.has(id):
		id += 1
	var team: int = 1
	var used: Dictionary = {}
	for entry in players.values():
		used[int(entry.get("team", 1))] = true
	while used.has(team) and team < RULES.MAX_PLAYERS:
		team += 1
	players[id] = {"name": RULES.ai_name(id - RULES.FIRST_AI_ID), "team": team, "ready": true, "ai": true, "color": RULES.free_color(players)}
	_send_roster()

func remove_lobby_ai(id: int) -> void:
	if not restore_title.is_empty():
		return
	if not multiplayer.is_server() or phase != "lobby" or not players.has(id):
		return
	if not bool(players[id].get("ai", false)):
		return
	players.erase(id)
	_send_roster()

func can_start() -> bool:
	if phase != "lobby" or not multiplayer.is_server() or not RULES.can_start(players):
		return false
	if restore_title.is_empty():
		return MAP.layout_for_mode(map_layout, game_mode, players.size()) == map_layout
	for peer_id in _restore_guests:
		if _peer_faction(peer_id) == 0:
			return false
	for id in players:
		if not bool(players[id].get("ai", false)) and not _restore_connections.values().has(id):
			return false
	return true

func start_match() -> void:
	if not can_start():
		return
	round_id += 1
	loaded.clear()
	var snapshot: Dictionary = players.duplicate(true)
	_set_phase("loading")
	_status("Loading match. Waiting for all players...")
	load_timer.start()
	for peer_id in _connected_guests():
		if _peer_faction(peer_id) > 0:
			_rpc_prepare.rpc_id(peer_id, round_id, snapshot, game_mode)
	for id in snapshot:
		if bool(snapshot[id].get("ai", false)):
			loaded[id] = true
	get_tree().call_deferred("change_scene_to_file", _match_scene_path())

@rpc("authority", "call_remote", "reliable")
func _rpc_prepare(new_round: int, snapshot: Dictionary, mode: String) -> void:
	if phase != "lobby" or new_round <= round_id or not RULES.valid_mode(mode):
		return
	if not snapshot.has(local_faction_id()):
		return
	if not RULES.can_start(snapshot):
		return
	round_id = new_round
	game_mode = mode
	loaded.clear()
	players = snapshot.duplicate(true)
	_set_phase("loading")
	_status("Loading match. Waiting for players...")
	get_tree().call_deferred("change_scene_to_file", _match_scene_path())

func match_scene_loaded() -> void:
	if council_tournament and council_loading:
		if is_solo or multiplayer.is_server():
			council_loaded[1] = true
		else:
			_rpc_council_loaded.rpc_id(1, round_id)
		return
	if phase != "loading":
		return
	if multiplayer.is_server():
		loaded[1] = true
		_maybe_start_match()
	else:
		_rpc_loaded.rpc_id(1, round_id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_loaded(ack_round: int) -> void:
	if not multiplayer.is_server() or phase != "loading" or ack_round != round_id:
		return
	var peer_id: int = multiplayer.get_remote_sender_id()
	var id: int = _peer_faction(peer_id)
	if not players.has(id) or not multiplayer.get_peers().has(peer_id):
		return
	loaded[id] = true
	_maybe_start_match()

func _maybe_start_match() -> void:
	if phase != "loading" or not RULES.all_loaded(players, loaded):
		return
	load_timer.stop()
	var snapshot: Dictionary = players.duplicate(true)
	for id in restore_occupants:
		snapshot[id]["name"] = restore_occupants[id]
	var map_seed: int = lobby_map_seed
	_rpc_begin.rpc(round_id, snapshot, map_seed, map_layout, game_mode, pirate_level, map_settings)
	_activate_match(snapshot, map_seed, _restore_state.duplicate(true))

@rpc("authority", "call_remote", "reliable")
func _rpc_begin(begin_round: int, snapshot: Dictionary, map_seed: int, layout: String, mode: String, pirates: String, settings: Dictionary) -> void:
	if phase != "loading" or begin_round != round_id or not MAP.valid_layout(layout) or mode != game_mode or not MAP.PIRATE_LEVELS.has(pirates):
		return
	if not snapshot.has(local_faction_id()):
		return
	map_layout = layout
	pirate_level = pirates
	map_settings = MAP.normalize_settings(settings)
	_activate_match(snapshot, map_seed)

func _activate_match(snapshot: Dictionary, map_seed: int, saved_state: Dictionary = {}, campaign_fleet: Array = []) -> void:
	_stop_authority_worker()
	match_chat.clear()
	last_message.clear()
	lobby_map_seed = map_seed
	players = snapshot.duplicate(true)
	_clear_arena()
	if game_mode == RULES.MODE_ARENA:
		economy.clear()
		owners.clear()
		if is_solo or multiplayer.is_server():
			var prepare_seconds: float = maxf(2.0, ARENA_SFX.ARENA_SOUNDS["prepare"].get_length())
			var countdown_seconds: float = _arena_countdown_duration()
			arena = ARENA.create(players, prepare_seconds, countdown_seconds, true)
		_set_phase("match")
		_status("Shield Contest")
		arena_changed.emit()
		return
	snapshot_elapsed = 0.0
	snapshot_revision = 0
	snapshot_sent.clear()
	snapshot_pending.clear()
	snapshot_full_only.clear()
	replication_elapsed = 0.0
	scheduled_snapshot_revision = 0
	urgent_snapshot_revision = 0
	motion_revision = 0
	motion_base_revision = 0
	motion_samples.clear()
	motion_ship_ids.clear()
	replication_map_template.clear()
	replication_planet_template.clear()
	last_sent_motion.clear()
	diagnostic_compact_received = 0
	diagnostic_planet_compact_received = 0
	diagnostic_full_received = 0
	diagnostic_motion_received = 0
	diagnostic_last_motion_ms = -1
	diagnostic_last_full_ms = -1
	diagnostic_last_motion_revision = 0
	diagnostic_motion_gap_ms = 100.0
	diagnostic_decode_ms = 0.0
	diagnostic_sent_bytes = 0
	diagnostic_received_bytes = 0
	diagnostic_snapshot_bytes = 0
	var awaiting_restore: bool = not restore_title.is_empty() and not multiplayer.is_server()
	economy = {} if awaiting_restore else (_create_match_economy(map_seed, campaign_fleet) if saved_state.is_empty() else saved_state)
	if not economy.is_empty():
		ECONOMY.enable_commanded_trade(economy)
	restored_game = restored_game or not restore_title.is_empty()
	_network_save_roster_complete = true
	if not is_solo and multiplayer.is_server():
		replication_map_template = (economy["map"] as Dictionary).duplicate(true)
		replication_planet_template = _planet_template(economy["planets"])
	_refresh_motion_roster()
	if awaiting_restore:
		owners.clear()
	else:
		owners = ECONOMY.planet_teams(economy)
	if threaded_authority_requested and (is_solo or multiplayer.is_server()):
		threaded_authority_active = _authority_worker.start(economy)
		if not threaded_authority_active:
			push_warning("Solarchy threaded authority unavailable; using synchronous simulation.")
	_set_phase("match")
	_status("Match in progress")
	if is_solo or multiplayer.is_server():
		economy_timer.paused = false
		economy_timer.start()
	roster_changed.emit()
	owners_changed.emit()
	economy_changed.emit()

func _create_match_economy(map_seed: int, campaign_fleet: Array = []) -> Dictionary:
	var map_data: Dictionary
	if tutorial_active:
		map_data = MAP.tutorial_opening(map_seed)
	elif is_solo and campaign_preview_chapter == 1:
		map_data = MAP.campaign_expedition(map_seed, map_settings)
	elif is_solo and campaign_preview_chapter == 2:
		map_data = MAP.campaign_narrows(map_seed, map_settings)
	elif campaign_preview_chapter == 0:
		map_data = MAP.generate_skirmish(map_seed, players.size(), map_layout, pirate_level, map_settings, game_mode)
	else:
		map_data = MAP.generate(map_seed, players.size(), map_layout, pirate_level, map_settings, game_mode)
	if is_solo and campaign_preview_chapter > 0:
		map_data["campaign_preview_chapter"] = campaign_preview_chapter
	var ordered: Array[int] = RULES.ordered_peers(players)
	var state: Dictionary
	if tutorial_active:
		state = ECONOMY.create_match(map_data, players, ordered)
		if map_data.has("regions"):
			state["fog_of_war"] = true
		ECONOMY.initialize_diplomacy(state)
		state["tutorial_lesson"] = {}
	else:
		state = ECONOMY.create_skirmish_opening(map_data, players, ordered, game_mode)
	state["time_speed"] = 1
	state["eliminated"] = []
	state["match_result"] = {}
	if is_solo and campaign_preview_chapter > 0:
		ECONOMY.initialize_campaign_mission(state, campaign_fleet)
		if campaign_preview_chapter == 1:
			players[2] = {"name": "Meridian", "team": 2, "ready": true, "color": 2}
		elif campaign_preview_chapter == 2:
			var merchant: int = ECONOMY.CAMPAIGN_MISSION.NARROWS_NADI
			var patrol: int = ECONOMY.CAMPAIGN_MISSION.NARROWS_IMPERIAL
			players[merchant] = {"name": "Nadi Serrin", "team": merchant, "ready": true, "color": 2}
			players[patrol] = {"name": "Imperial Patrol", "team": patrol, "ready": true, "color": 3}
	ECONOMY.initialize_match_statistics(state)
	return state

func _load_timed_out() -> void:
	if multiplayer.is_server() and phase == "loading":
		_abort_loading("Match loading timed out. Check disconnected or stalled players.")

func cancel_loading() -> void:
	if multiplayer.is_server() and phase == "loading":
		_abort_loading("Match start cancelled. Please ready up again.")

func _abort_loading(reason: String) -> void:
	if not multiplayer.is_server() or phase != "loading":
		return
	load_timer.stop()
	RULES.reset_guest_ready(players)
	_rpc_abort.rpc(round_id, players.duplicate(true), reason)
	_back_to_lobby(players.duplicate(true), reason)

@rpc("authority", "call_remote", "reliable")
func _rpc_abort(abort_round: int, snapshot: Dictionary, reason: String) -> void:
	if phase == "loading" and abort_round == round_id:
		_back_to_lobby(snapshot, reason)

# Solo rematches preserve the roster/colors and restart a fresh round/scene.
# Multiplayer still returns to the lobby so guests explicitly ready up.
func rematch_arena_solo() -> void:
	if not is_solo or phase != "match" or game_mode != RULES.MODE_ARENA or arena.get("phase", "") != "finished":
		return
	round_id += 1
	_activate_match(players.duplicate(true), lobby_map_seed)
	get_tree().call_deferred("change_scene_to_file", _match_scene_path())

func return_to_lobby() -> void:
	if is_solo and phase == "match":
		leave_solo()
		return
	if not multiplayer.is_server() or phase != "match":
		return
	RULES.reset_guest_ready(players)
	for id in _restore_seats:
		players[id]["name"] = _restore_seats[id]["name"]
	_rpc_return.rpc(round_id, players.duplicate(true))
	_back_to_lobby(players.duplicate(true), "Returned to lobby. Ready up for another match.")

@rpc("authority", "call_remote", "reliable")
func _rpc_return(match_round: int, snapshot: Dictionary) -> void:
	if phase == "match" and match_round == round_id:
		_back_to_lobby(snapshot, "Host returned everyone to the lobby.")

func _back_to_lobby(snapshot: Dictionary, reason: String) -> void:
	council_tournament = false
	_stop_authority_worker()
	players = snapshot.duplicate(true)
	loaded.clear()
	economy_timer.stop()
	owners.clear()
	economy.clear()
	_clear_arena()
	replication_map_template.clear()
	replication_planet_template.clear()
	last_sent_motion.clear()
	motion_samples.clear()
	motion_ship_ids.clear()
	_set_phase("lobby")
	_status(reason)
	roster_changed.emit()
	owners_changed.emit()
	economy_changed.emit()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")

func request_colonize(ship_id: int, target: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_colonize_for(1, ship_id, target)
	else:
		_rpc_colonize.rpc_id(1, ship_id, target)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_colonize(ship_id: int, target: int) -> void:
	if multiplayer.is_server():
		_colonize_for(_sender_faction(), ship_id, target)

func _colonize_for(id: int, ship_id: int, target: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_colonize_for", [id, ship_id, target])
	elif ECONOMY.authority_colonize_for(economy, id, ship_id, target):
		_publish_economy()

func request_fighter_move(ids: Array, target: int, move_only: bool = false) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_fighter_move_for(1, ids, target, move_only)
	else:
		_rpc_fighter_move.rpc_id(1, ids, target, move_only)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_fighter_move(ids: Array, target: int, move_only: bool = false) -> void:
	if multiplayer.is_server():
		_fighter_move_for(_sender_faction(), ids, target, move_only)

func _fighter_move_for(id: int, ids: Array, target: int, move_only: bool = false) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_fighter_move_for", [id, ids, target, move_only])
	elif ECONOMY.authority_fighter_move_for(economy, id, ids, target, move_only):
		_publish_economy()

func request_tactical_order(ids: Array, kind: String, target: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_tactical_order_for(1, ids, kind, target)
	else:
		_rpc_tactical_order.rpc_id(1, ids, kind, target)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_tactical_order(ids: Array, kind: String, target: int) -> void:
	if multiplayer.is_server():
		_tactical_order_for(_sender_faction(), ids, kind, target)

func _tactical_order_for(id: int, ids: Array, kind: String, target: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_tactical_order_for", [id, ids, kind, target])
	elif ECONOMY.authority_tactical_order_for(economy, id, ids, kind, target):
		_publish_economy()

func request_miner_assignment(ids: Array, field: int, chunk: int = -1) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_miner_assignment_for(1, ids, field, chunk)
	else:
		_rpc_miner_assignment.rpc_id(1, ids, field, chunk)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_miner_assignment(ids: Array, field: int, chunk: int) -> void:
	if multiplayer.is_server():
		_miner_assignment_for(_sender_faction(), ids, field, chunk)

func _miner_assignment_for(id: int, ids: Array, field: int, chunk: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_miner_assignment_for", [id, ids, field, chunk])
	elif ECONOMY.authority_miner_assignment_for(economy, id, ids, field, chunk):
		_publish_economy()

func request_fighter_hold(ids: Array) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_fighter_hold_for(1, ids)
	else:
		_rpc_fighter_hold.rpc_id(1, ids)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_fighter_hold(ids: Array) -> void:
	if multiplayer.is_server():
		_fighter_hold_for(_sender_faction(), ids)

func _fighter_hold_for(id: int, ids: Array) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_fighter_hold_for", [id, ids])
	elif ECONOMY.authority_fighter_hold_for(economy, id, ids):
		_publish_economy()

func request_local_position(ids: Array, node: int, point: Vector2, move_only: bool = false) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_local_position_for(1, ids, node, point, move_only)
	else:
		_rpc_local_position.rpc_id(1, ids, node, point, move_only)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_local_position(ids: Array, node: int, point: Vector2, move_only: bool = false) -> void:
	if multiplayer.is_server():
		_local_position_for(_sender_faction(), ids, node, point, move_only)

func _local_position_for(id: int, ids: Array, node: int, point: Vector2, move_only: bool = false) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_local_position_for", [id, ids, node, point, move_only])
	elif ECONOMY.authority_local_position_for(economy, id, ids, node, point, move_only):
		_publish_economy()

func request_salvage(ids: Array, target: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_salvage_for(1, ids, target)
	else:
		_rpc_salvage.rpc_id(1, ids, target)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_salvage(ids: Array, target: int) -> void:
	if multiplayer.is_server():
		_salvage_for(_sender_faction(), ids, target)

func _salvage_for(id: int, ids: Array, target: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_salvage_for", [id, ids, target])
	elif ECONOMY.authority_salvage_for(economy, id, ids, target):
		_publish_economy()

func request_unload_cargo(ids: Array) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_unload_cargo_for(1, ids)
	else:
		_rpc_unload_cargo.rpc_id(1, ids)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_unload_cargo(ids: Array) -> void:
	if multiplayer.is_server():
		_unload_cargo_for(_sender_faction(), ids)

func _unload_cargo_for(id: int, ids: Array) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_unload_cargo_for", [id, ids])
	elif ECONOMY.authority_unload_cargo_for(economy, id, ids):
		_publish_economy()

func request_unit_hold(ids: Array, release: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_unit_hold_for(1, ids, release)
	else:
		_rpc_unit_hold.rpc_id(1, ids, release)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_unit_hold(ids: Array, release: bool) -> void:
	if multiplayer.is_server():
		_unit_hold_for(_sender_faction(), ids, release)

func _unit_hold_for(id: int, ids: Array, release: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_unit_hold_for", [id, ids, release])
	elif ECONOMY.authority_unit_hold_for(economy, id, ids, release):
		_publish_economy()

func request_disband(ids: Array) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_disband_for(1, ids)
	else:
		_rpc_disband.rpc_id(1, ids)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_disband(ids: Array) -> void:
	if multiplayer.is_server():
		_disband_for(_sender_faction(), ids)

func _disband_for(id: int, ids: Array) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_disband_for", [id, ids])
	elif ECONOMY.authority_disband_for(economy, id, ids):
		_publish_economy()

func request_armada(ids: Array, dissolve: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_armada_for(1, ids, dissolve)
	else:
		_rpc_armada.rpc_id(1, ids, dissolve)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_armada(ids: Array, dissolve: bool) -> void:
	if multiplayer.is_server():
		_armada_for(_sender_faction(), ids, dissolve)

func _armada_for(id: int, ids: Array, dissolve: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_armada_for", [id, ids, dissolve])
	elif ECONOMY.authority_armada_for(economy, id, ids, dissolve):
		_publish_economy()

func request_unit_orders(orders: Array, append: bool = false) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_unit_orders_for(1, orders, append)
	else:
		_rpc_unit_orders.rpc_id(1, orders, append)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_unit_orders(orders: Array, append: bool) -> void:
	if multiplayer.is_server():
		_unit_orders_for(_sender_faction(), orders, append)

func _unit_orders_for(id: int, orders: Array, append: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_unit_orders_for", [id, orders, append])
	elif ECONOMY.authority_unit_orders_for(economy, id, orders, append):
		_publish_economy()

# A pilot sends sampled axes and a world-space aim point, never a target ID,
# position, damage, speed or owner. Only the host applies them.
func request_direct_input(ship_id: int, controls: Vector3, aim: Vector2, fire: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_direct_input_for(1, ship_id, controls, aim, fire)
	else:
		_rpc_direct_input.rpc_id(1, ship_id, controls, aim, fire)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_direct_input(ship_id: int, controls: Vector3, aim: Vector2, fire: bool) -> void:
	if multiplayer.is_server():
		_direct_input_for(_sender_faction(), ship_id, controls, aim, fire)

func _direct_input_for(id: int, ship_id: int, controls: Vector3, aim: Vector2, fire: bool) -> void:
	if not _match_peer(id) or not controls.is_finite() or not aim.is_finite():
		return
	if threaded_authority_active:
		var args: Array = [id, ship_id, controls, aim, fire]
		# At most one pending input per peer between ordinary commands. Do
		# not move a sample ahead of an enter/exit or any other order.
		for i in range(_authority_jobs.size() - 1, -1, -1):
			var job: Dictionary = _authority_jobs[i]
			if job["kind"] != "command" or int(job["args"][0]) != id:
				continue
			if job["method"] == "authority_direct_input_for":
				# Retain a pending short click until one sample is consumed.
				if int(job["args"][1]) == ship_id and bool(job["args"][4]) and not fire:
					args[3] = job["args"][3]
					args[4] = true
				_authority_jobs.remove_at(i)
			break
		_dispatch_authority_command("authority_direct_input_for", args)
	else:
		ECONOMY.authority_direct_input_for(economy, id, ship_id, controls, aim, fire)

# No ordinary movement or attack RPC can change diplomatic state.
# The client must explicitly request a confirmed declaration or agreement.
func request_diplomacy(action: String, other: int, enabled: bool = true) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_diplomacy_for(1, action, other, enabled)
	else:
		_rpc_diplomacy.rpc_id(1, round_id, action, other, enabled)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_diplomacy(request_round: int, action: String, other: int, enabled: bool) -> void:
	if multiplayer.is_server() and request_round == round_id:
		_diplomacy_for(_sender_faction(), action, other, enabled)

func _diplomacy_for(id: int, action: String, other: int, enabled: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_diplomacy_for", [id, action, other, enabled])
	elif ECONOMY.authority_diplomacy_for(economy, id, action, other, enabled):
		_publish_economy()

func request_research_project(project_id: String) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_research_project_for(1, project_id)
	else:
		_rpc_research_project.rpc_id(1, round_id, project_id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_research_project(request_round: int, project_id: String) -> void:
	if multiplayer.is_server() and request_round == round_id:
		_research_project_for(_sender_faction(), project_id)

func _research_project_for(id: int, project_id: String) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_select_research_for", [id, project_id])
	elif ECONOMY.authority_select_research_for(economy, id, project_id):
		_publish_economy()

func request_confirmed_attack(other: int, ids: Array, target: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_confirmed_attack_for(1, other, ids, target)
	else:
		_rpc_confirmed_attack.rpc_id(1, round_id, other, ids, target)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_confirmed_attack(request_round: int, other: int, ids: Array, target: int) -> void:
	if multiplayer.is_server() and request_round == round_id:
		_confirmed_attack_for(_sender_faction(), other, ids, target)

func _confirmed_attack_for(id: int, other: int, ids: Array, target: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_confirmed_attack_for", [id, other, ids, target])
	elif ECONOMY.authority_confirmed_attack_for(economy, id, other, ids, target):
		_publish_economy()

func request_autocast(ids: Array, mode: String, enabled: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_autocast_for(1, ids, mode, enabled)
	else:
		_rpc_autocast.rpc_id(1, ids, mode, enabled)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_autocast(ids: Array, mode: String, enabled: bool) -> void:
	if multiplayer.is_server():
		_autocast_for(_sender_faction(), ids, mode, enabled)

func _autocast_for(id: int, ids: Array, mode: String, enabled: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_autocast_for", [id, ids, mode, enabled])
	elif ECONOMY.authority_autocast_for(economy, id, ids, mode, enabled):
		_publish_economy()

func request_repair_auto(ids: Array, enabled: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_repair_auto_for(1, ids, enabled)
	else:
		_rpc_repair_auto.rpc_id(1, ids, enabled)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_repair_auto(ids: Array, enabled: bool) -> void:
	if multiplayer.is_server():
		_repair_auto_for(_sender_faction(), ids, enabled)

func _repair_auto_for(id: int, ids: Array, enabled: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_repair_auto_for", [id, ids, enabled])
	elif ECONOMY.authority_repair_auto_for(economy, id, ids, enabled):
		_publish_economy()

func _active_player(id: int) -> bool:
	return _match_peer(id) and economy.get("match_result", {}).is_empty() and not economy.get("eliminated", []).has(id)

func _connected_match_player(id: int) -> bool:
	var peer: Variant = id if restore_title.is_empty() else _restore_connections.find_key(id)
	return phase == "match" and players.has(id) and not bool(players[id].get("ai", false)) and (id == 1 or (peer != null and multiplayer.get_peers().has(peer)))

func _match_peer(id: int) -> bool:
	return game_mode != RULES.MODE_ARENA and _connected_match_player(id)

# Small arena stays on main-thread authority; no economy jobs or RTS wire state.
func _clear_arena() -> void:
	arena.clear()
	arena_inputs.clear()
	arena_triggers.clear()
	arena_publish_elapsed = 0.0
	arena_input_sequence = 0

func request_arena_input(movement: Vector2, aim: Vector2, fire: bool, reload: bool, dodge: bool, capture: bool) -> int:
	if phase != "match" or game_mode != RULES.MODE_ARENA:
		return 0
	arena_input_sequence += 1
	if is_solo or multiplayer.is_server():
		_accept_arena_input(1, round_id, arena_input_sequence, movement, aim, fire, reload, dodge, capture)
	else:
		_rpc_arena_input.rpc_id(1, round_id, arena_input_sequence, movement, aim, fire, reload, dodge, capture)
	return arena_input_sequence

@rpc("any_peer", "call_remote", "unreliable_ordered", 1)
func _rpc_arena_input(input_round: int, sequence: int, movement: Vector2, aim: Vector2, fire: bool, reload: bool, dodge: bool, capture: bool) -> void:
	if multiplayer.is_server():
		_accept_arena_input(_sender_faction(), input_round, sequence, movement, aim, fire, reload, dodge, capture)

func _accept_arena_input(id: int, input_round: int, sequence: int, movement: Vector2, aim: Vector2, fire: bool, reload: bool, dodge: bool, capture: bool) -> void:
	if game_mode != RULES.MODE_ARENA or input_round != round_id or not _connected_match_player(id) or not movement.is_finite() or not aim.is_finite() or not arena.get("marines", {}).has(id):
		return
	var marine: Dictionary = arena["marines"][id]
	var previous: int = maxi(int(marine.get("input_ack", 0)), int(arena_inputs.get(id, {}).get("sequence", 0)))
	if sequence <= previous or not ARENA.active(marine):
		return
	arena_inputs[id] = {"sequence": sequence, "movement": movement.limit_length(1.0), "aim": aim.limit_length(1.0), "fire": fire, "reload": reload, "dodge": dodge, "capture": capture, "received": Time.get_ticks_msec()}

# Reliable edge messages preserve fast clicks without making the 30 Hz motion
# stream reliable. The host consumes at most one queued edge per physics tick.
func request_arena_trigger(held: bool, cancel: bool = false) -> void:
	if phase != "match" or game_mode != RULES.MODE_ARENA:
		return
	if is_solo or multiplayer.is_server():
		_accept_arena_trigger(1, round_id, held, cancel)
	else:
		_rpc_arena_trigger.rpc_id(1, round_id, held, cancel)

@rpc("any_peer", "call_remote", "reliable", 0)
func _rpc_arena_trigger(input_round: int, held: bool, cancel: bool) -> void:
	if multiplayer.is_server():
		_accept_arena_trigger(_sender_faction(), input_round, held, cancel)

func _accept_arena_trigger(id: int, input_round: int, held: bool, cancel: bool) -> void:
	if game_mode != RULES.MODE_ARENA or input_round != round_id or not _connected_match_player(id) or arena.get("phase", "") != "playing" or not ARENA.active(arena.get("marines", {}).get(id, {})):
		return
	var trigger: Dictionary = arena_triggers.get(id, {"held": false, "pending": [], "cancel": false})
	if cancel:
		trigger["pending"].clear()
		trigger["held"] = false
		trigger["cancel"] = true
	elif trigger["pending"].size() >= 8:
		# Overflow cancels rather than losing a release and sticking in charge.
		trigger["pending"].clear()
		trigger["held"] = false
		trigger["cancel"] = true
	else:
		var previous: bool = bool(trigger["held"]) if trigger["pending"].is_empty() else bool(trigger["pending"][-1])
		if held != previous:
			trigger["pending"].append(held)
	trigger["received"] = Time.get_ticks_msec()
	arena_triggers[id] = trigger

func _physics_process(delta: float) -> void:
	if council_tournament and council_loading:
		if is_solo or multiplayer.is_server():
			if not council_loaded.has(1):
				return
			for id in _connected_guests():
				if not council_loaded.has(id):
					return
			council_loading = false
		else:
			return
	if phase != "match" or game_mode != RULES.MODE_ARENA or not (is_solo or multiplayer.is_server()) or arena.is_empty():
		return
	var now: int = Time.get_ticks_msec()
	for id in arena_inputs.keys():
		if now - int(arena_inputs[id]["received"]) > 350:
			arena_inputs.erase(id)
			arena_triggers.erase(id)
	for id in arena_triggers.keys():
		if not arena_inputs.has(id) and now - int(arena_triggers[id].get("received", now)) > 350:
			arena_triggers.erase(id)
	var controls: Dictionary = {}
	for id in arena_inputs:
		var control: Dictionary = arena_inputs[id].duplicate()
		var trigger: Dictionary = arena_triggers.get(id, {})
		control["fire"] = false
		if not trigger.is_empty():
			control["cancel_fire"] = bool(trigger["cancel"])
			trigger["cancel"] = false
			if not bool(control["cancel_fire"]) and not trigger["pending"].is_empty():
				trigger["held"] = trigger["pending"].pop_front()
			control["fire"] = bool(trigger["held"])
		controls[id] = control
	var step_seconds: float = delta if arena.get("phase", "") in ["prepare", "countdown"] else minf(delta, 0.05)
	ARENA.step(arena, controls, step_seconds)
	arena_changed.emit()
	arena_publish_elapsed += delta
	if arena_publish_elapsed >= 0.075:
		arena_publish_elapsed = 0.0
		if not is_solo:
			for id in _connected_guests():
				_rpc_arena_state.rpc_id(id, round_id, ARENA.snapshot_for(arena, _peer_faction(id)))
	if str(arena.get("phase", "")) == "finished" and float(arena.get("result_time", 0.0)) >= ARENA.RESULT_SECONDS:
		if council_tournament:
			_finish_council_tournament()
		else:
			return_to_lobby()

@rpc("authority", "call_remote", "reliable", 2)
func _rpc_arena_state(update_round: int, snapshot: Dictionary) -> void:
	if phase != "match" or game_mode != RULES.MODE_ARENA or update_round != round_id:
		return
	council_loading = false
	arena = snapshot
	arena_changed.emit()

func report_debug_music(level: int, playing: int) -> void:
	if not OS.is_debug_build() or phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_accept_debug_music(1, round_id, level, playing)
	else:
		_rpc_debug_music.rpc_id(1, round_id, level, playing)

@rpc("any_peer", "call_remote", "unreliable")
func _rpc_debug_music(match_round: int, level: int, playing: int) -> void:
	if multiplayer.is_server():
		_accept_debug_music(_sender_faction(), match_round, level, playing)

func _accept_debug_music(sender: int, match_round: int, level: int, playing: int) -> void:
	if not OS.is_debug_build() or match_round != round_id or not _match_peer(sender) or bool(players[sender].get("ai", false)) or level < 1 or level > 5 or playing < 0 or playing > 5:
		return
	var now: int = Time.get_ticks_msec()
	var prior: Dictionary = debug_music_levels.get(sender, {})
	if int(prior.get("round", -1)) == round_id and now - int(prior.get("received", -10000)) < 500:
		return
	_store_debug_music(sender, match_round, level, playing)
	if not is_solo:
		_rpc_debug_music_observed.rpc(sender, match_round, level, playing)

@rpc("authority", "call_remote", "unreliable")
func _rpc_debug_music_observed(sender: int, match_round: int, level: int, playing: int) -> void:
	if OS.is_debug_build() and phase == "match" and match_round == round_id and players.has(sender):
		_store_debug_music(sender, match_round, level, playing)

func _store_debug_music(sender: int, match_round: int, level: int, playing: int) -> void:
	debug_music_levels[sender] = {"round": match_round, "level": level, "playing": playing, "received": Time.get_ticks_msec()}

func request_operation(index: int, kind: String, target: String = "") -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_operation_for(1, index, kind, target)
	else:
		_rpc_operation.rpc_id(1, index, kind, target)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_operation(index: int, kind: String, target: String) -> void:
	if multiplayer.is_server():
		_operation_for(_sender_faction(), index, kind, target)

func _operation_for(id: int, index: int, kind: String, target: String) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_operation_for", [id, index, kind, target])
	elif ECONOMY.authority_operation_for(economy, id, index, kind, target):
		_publish_economy()

func request_shipyard_rally(index: int, slot: int, target: int, point: Vector2, entity: int = -1) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_shipyard_rally_for(1, index, slot, target, point, entity)
	else:
		_rpc_shipyard_rally.rpc_id(1, index, slot, target, point, entity)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_shipyard_rally(index: int, slot: int, target: int, point: Vector2, entity: int = -1) -> void:
	if multiplayer.is_server():
		_shipyard_rally_for(_sender_faction(), index, slot, target, point, entity)

func _shipyard_rally_for(id: int, index: int, slot: int, target: int, point: Vector2, entity: int = -1) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_shipyard_rally_for", [id, index, slot, target, point, entity])
	elif ECONOMY.authority_shipyard_rally_for(economy, id, index, slot, target, point, entity):
		_publish_economy()

func request_maintain(index: int, kind: String, amount: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_maintain_for(1, index, kind, amount)
	else:
		_rpc_maintain.rpc_id(1, index, kind, amount)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_maintain(index: int, kind: String, amount: int) -> void:
	if multiplayer.is_server():
		_maintain_for(_sender_faction(), index, kind, amount)

func _maintain_for(id: int, index: int, kind: String, amount: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_maintain_for", [id, index, kind, amount])
	elif ECONOMY.authority_maintain_for(economy, id, index, kind, amount):
		_publish_economy()

func request_continuous(index: int, kind: String, enabled: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_continuous_for(1, index, kind, enabled)
	else:
		_rpc_continuous.rpc_id(1, index, kind, enabled)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_continuous(index: int, kind: String, enabled: bool) -> void:
	if multiplayer.is_server():
		_continuous_for(_sender_faction(), index, kind, enabled)

func _continuous_for(id: int, index: int, kind: String, enabled: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_continuous_for", [id, index, kind, enabled])
	elif ECONOMY.authority_continuous_for(economy, id, index, kind, enabled):
		_publish_economy()

func request_cancel(index: int, job_id: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_cancel_for(1, index, job_id)
	else:
		_rpc_cancel.rpc_id(1, index, job_id)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_cancel(index: int, job_id: int) -> void:
	if multiplayer.is_server():
		_cancel_for(_sender_faction(), index, job_id)

func _cancel_for(id: int, index: int, job_id: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_cancel_for", [id, index, job_id])
	elif ECONOMY.authority_cancel_for(economy, id, index, job_id):
		_publish_economy()

func request_thresholds(index: int, resource: String, minimum: float, maximum: float, importing: bool = true, exporting: bool = true) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_thresholds_for(1, index, resource, minimum, maximum, importing, exporting)
	else:
		_rpc_thresholds.rpc_id(1, index, resource, minimum, maximum, importing, exporting)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_thresholds(index: int, resource: String, minimum: float, maximum: float, importing: bool = true, exporting: bool = true) -> void:
	if multiplayer.is_server():
		_thresholds_for(_sender_faction(), index, resource, minimum, maximum, importing, exporting)

func _thresholds_for(id: int, index: int, resource: String, minimum: float, maximum: float, importing: bool = true, exporting: bool = true) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_thresholds_for", [id, index, resource, minimum, maximum, importing, exporting])
	elif ECONOMY.authority_thresholds_for(economy, id, index, resource, minimum, maximum, importing, exporting):
		_publish_economy()

func request_depot_policy(depot_id: int, resource: String, floor_percent: float, ceiling_percent: float, receive: bool, dispatch: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_depot_policy_for(1, depot_id, resource, floor_percent, ceiling_percent, receive, dispatch)
	else:
		_rpc_depot_policy.rpc_id(1, depot_id, resource, floor_percent, ceiling_percent, receive, dispatch)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_depot_policy(depot_id: int, resource: String, floor_percent: float, ceiling_percent: float, receive: bool, dispatch: bool) -> void:
	if multiplayer.is_server():
		_depot_policy_for(_sender_faction(), depot_id, resource, floor_percent, ceiling_percent, receive, dispatch)

func _depot_policy_for(id: int, depot_id: int, resource: String, floor_percent: float, ceiling_percent: float, receive: bool, dispatch: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_depot_policy_for", [id, depot_id, resource, floor_percent, ceiling_percent, receive, dispatch])
	elif ECONOMY.authority_depot_policy_for(economy, id, depot_id, resource, floor_percent, ceiling_percent, receive, dispatch):
		_publish_economy()

func request_mining_policy(index: int, enabled: bool, metals: bool, crystals: bool) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_mining_policy_for(1, index, enabled, metals, crystals)
	else:
		_rpc_mining_policy.rpc_id(1, index, enabled, metals, crystals)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_mining_policy(index: int, enabled: bool, metals: bool, crystals: bool) -> void:
	if multiplayer.is_server():
		_mining_policy_for(_sender_faction(), index, enabled, metals, crystals)

func _mining_policy_for(id: int, index: int, enabled: bool, metals: bool, crystals: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_mining_policy_for", [id, index, enabled, metals, crystals])
	elif ECONOMY.authority_mining_policy_for(economy, id, index, enabled, metals, crystals):
		_publish_economy()

# Any connected player may request a shared speed; the host validates and
# publishes the canonical value.
func request_time_speed(speed: int) -> void:
	if phase != "match" or not OS.is_debug_build():
		return
	if is_solo or multiplayer.is_server():
		_time_speed_for(1, speed)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_time_speed(speed: int) -> void:
	if multiplayer.is_server():
		_time_speed_for(_sender_faction(), speed)

func _time_speed_for(id: int, speed: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_time_speed_for", [id, speed])
	elif ECONOMY.authority_time_speed_for(economy, id, speed):
		_publish_economy()

var diagnostic_sim_ms: float = 0.0
var diagnostic_sim_phases: Dictionary = {}
var diagnostic_encode_ms: float = 0.0
var diagnostic_snapshot_bytes: int = 0
var diagnostic_sent_bytes: int = 0
var diagnostic_received_bytes: int = 0
var diagnostic_full_received: int = 0
var diagnostic_compact_received: int = 0
var diagnostic_planet_compact_received: int = 0
var diagnostic_motion_received: int = 0
var diagnostic_last_full_ms: int = -1
var diagnostic_last_motion_ms: int = -1
var diagnostic_last_motion_revision: int = 0
var diagnostic_motion_gap_ms: float = 100.0
var diagnostic_decode_ms: float = 0.0

func network_diagnostics() -> Dictionary:
	var peer: ENetMultiplayerPeer = multiplayer.multiplayer_peer as ENetMultiplayerPeer
	if is_solo or peer == null or peer.get_connection_status() != MultiplayerPeer.CONNECTION_CONNECTED:
		return {}
	var ids: Array = _connected_guests() if multiplayer.is_server() else [1]
	var ping: float = 0.0
	var loss: float = 0.0
	for id in ids:
		var connection: ENetPacketPeer = peer.get_peer(id)
		if connection != null and connection.is_active():
			ping = maxf(ping, connection.get_statistic(ENetPacketPeer.PEER_ROUND_TRIP_TIME))
			loss = maxf(loss, 100.0 * connection.get_statistic(ENetPacketPeer.PEER_PACKET_LOSS) / ENetPacketPeer.PACKET_LOSS_SCALE)
	return {"ping": ping, "loss": loss}

func _economy_tick() -> void:
	if game_mode == RULES.MODE_ARENA or phase != "match" or not (is_solo or multiplayer.is_server()):
		return
	if threaded_authority_active:
		# Never accumulate an unbounded catch-up queue. At overload the
		# simulation slows, rather than dropping substeps inside a batch.
		if _authority_tick_queued:
			diagnostic_worker_overruns += 1
			return
		_authority_tick_queued = true
		_authority_jobs.append({"kind": "tick", "dt": SIM_STEP})
		_pump_authority_jobs()
		return
	economy["objective_clock"] = float(economy.get("objective_clock", 0.0)) + SIM_STEP
	var speed: int = int(economy.get("time_speed", 1))
	# Pause stops the simulation, but not accepted orders or replication.
	motion_revision += 1
	var started: int = Time.get_ticks_usec()
	var profile: Dictionary = {"enabled": true}
	for i in range(speed):
		if ECONOMY.advance_authority_substep(economy, SIM_STEP, profile):
			_publish_economy()
			if int(economy.get("time_speed", 1)) == 0:
				break
	diagnostic_sim_ms = float(Time.get_ticks_usec() - started) / 1000.0
	profile.erase("enabled")
	diagnostic_sim_phases = profile
	_finish_economy_tick(speed)

# Publication and all ENet work stay on the main thread in both modes.
func _finish_economy_tick(speed: int) -> void:
	# Arena transitions are shelved; continue the RTS uninterrupted.
	snapshot_elapsed += SIM_STEP
	if snapshot_elapsed >= SNAPSHOT_INTERVAL - 0.00001:
		snapshot_elapsed = 0.0
		_publish_economy(false)
	replication_elapsed += SIM_STEP
	if replication_elapsed >= REPLICATION_INTERVAL - 0.00001:
		replication_elapsed = 0.0
		scheduled_snapshot_revision = snapshot_revision
	if speed > 0:
		_send_motion()
	_flush_economy()

# A single FIFO orders tick and command intents. Peer membership is
# checked at receipt and again before submission; gameplay checks run on
# the current authoritative state, never on the displayed snapshot.
func _dispatch_authority_command(method: String, args: Array) -> void:
	if not threaded_authority_active or not _match_peer(int(args[0])):
		return
	_authority_jobs.append({"kind": "command", "method": method, "args": args.duplicate(true)})
	_pump_authority_jobs()

func _pump_authority_jobs() -> void:
	if not threaded_authority_active or _authority_publishing or _authority_worker.busy():
		return
	while not _authority_jobs.is_empty():
		var job: Dictionary = _authority_jobs.pop_front()
		if job["kind"] == "tick":
			_authority_tick_queued = false
		elif job["kind"] == "command" and not _match_peer(int(job["args"][0])):
			continue
		if _authority_worker.submit(job):
			return
		# Submit can fail only if lifecycle invariants were violated.
		push_error("Authority worker rejected a queued job.")
		if job["kind"] == "save":
			_save_pending = false
			save_finished.emit("Could not capture the game.", false)
		return

func _process(_delta: float) -> void:
	if not threaded_authority_active:
		return
	var result: Dictionary = _authority_worker.take_result()
	if result.is_empty():
		return
	var apply_started: int = Time.get_ticks_usec()
	diagnostic_worker_publish_ms = 0.0
	_authority_publishing = true
	if result["kind"] == "command":
		if bool(result["accepted"]) and result.has("snapshot"):
			economy = result["snapshot"]
			_publish_economy()
	elif result["kind"] == "save":
		_finish_save_game(result["slot"], result["display_name"], result["snapshot"])
	else:
		motion_revision += 1
		diagnostic_sim_ms = float(result["sim_ms"])
		diagnostic_sim_phases = result["profile"]
		diagnostic_worker_snapshot_ms = float(result["snapshot_ms"])
		for snapshot in result["urgent"]:
			economy = snapshot
			_publish_economy()
			if not threaded_authority_active:
				break
		if threaded_authority_active:
			economy = result["snapshot"]
			_finish_economy_tick(int(result["speed"]))
	_authority_publishing = false
	diagnostic_worker_apply_ms = float(Time.get_ticks_usec() - apply_started) / 1000.0
	_pump_authority_jobs()

func _stop_authority_worker() -> void:
	threaded_authority_active = false
	_authority_jobs.clear()
	_authority_tick_queued = false
	_authority_publishing = false
	_authority_worker.stop()
	diagnostic_worker_overruns = 0
	diagnostic_worker_snapshot_ms = 0.0
	diagnostic_worker_apply_ms = 0.0
	diagnostic_worker_publish_ms = 0.0

func _exit_tree() -> void:
	_stop_authority_worker()

var pirate_chat_seen: Dictionary = {}
var pirate_chat_round: int = -1

func _publish_pirate_alignment_chat() -> void:
	if not is_solo and not multiplayer.is_server():
		return
	if pirate_chat_round != round_id:
		pirate_chat_round = round_id
		pirate_chat_seen.clear()
	for id in economy.get("pirate_alignment_revisions", {}):
		var revision: int = int(economy["pirate_alignment_revisions"][id])
		var prior: int = int(pirate_chat_seen.get(id, 0))
		var name: String = str(players.get(id, {}).get("name", "Empire %d" % id))
		for transition in range(prior + 1, revision + 1):
			var aligned: bool = transition % 2 == 1
			var message: String = "%s (Pirate) is now aligned with pirates and receives their vision." % name if aligned else "%s has lost pirate alignment." % name
			var item: Dictionary = {"round": round_id, "sender": 0, "message": message, "text": message}
			_store_chat(item)
			if not is_solo:
				for guest in _connected_guests():
					_rpc_chat_item.rpc_id(guest, item)
		pirate_chat_seen[id] = revision

var ai_policy_chat_seen: Dictionary = {}
var ai_policy_chat_round: int = -1

func _publish_ai_policy_chat() -> void:
	if not is_solo and not multiplayer.is_server():
		return
	if ai_policy_chat_round != round_id:
		ai_policy_chat_round = round_id
		ai_policy_chat_seen.clear()
	for pair in economy.get("diplomacy", {}):
		for sender in [pair.x, pair.y]:
			if not bool(players.get(sender, {}).get("ai", false)):
				continue
			var recipient: int = pair.y if sender == pair.x else pair.x
			if not players.has(recipient) or bool(players[recipient].get("ai", false)):
				continue
			for policy in ["vision", "trade"]:
				var key: Array = [sender, recipient, policy]
				var enabled: bool = ECONOMY.diplomacy_grants(economy, sender, recipient, policy)
				var prior: bool = bool(ai_policy_chat_seen.get(key, enabled))
				ai_policy_chat_seen[key] = enabled
				if not enabled or prior:
					continue
				var name: String = str(players[sender]["name"])
				var target: String = str(players[recipient]["name"])
				var message: String = "%s, we have enabled %s for you. We would welcome reciprocal access." % [target, "open borders" if policy == "open_borders" else policy]
				var item: Dictionary = {"round": round_id, "sender": sender, "sender_name": name, "sender_color": int(players[sender].get("color", 0)), "message": message, "text": "%s: %s" % [name, message]}
				_store_chat(item)
				if not is_solo:
					for id in _connected_guests():
						_rpc_chat_item.rpc_id(id, item)

func _publish_economy(urgent: bool = true) -> void:
	# Accepted commands bypass the slow state clock; snapshots never expose worker state.
	var publish_started: int = Time.get_ticks_usec() if _authority_publishing else 0
	if tutorial_active and economy.get("teams", {}).has(2) and not players.has(2):
		players[2] = {"name": "Neighbor (AI)", "team": 2, "ready": true, "ai": true, "color": 2}
		roster_changed.emit()
	_publish_ai_policy_chat()
	_publish_pirate_alignment_chat()
	_update_campaign_save()
	snapshot_revision += 1
	if urgent:
		urgent_snapshot_revision = snapshot_revision
	owners = ECONOMY.planet_teams(economy)
	owners_changed.emit()
	economy_changed.emit()
	if publish_started != 0:
		diagnostic_worker_publish_ms += float(Time.get_ticks_usec() - publish_started) / 1000.0

func _flush_economy() -> void:
	if is_solo:
		return
	var payloads: Dictionary = {}
	var due: int = maxi(scheduled_snapshot_revision, urgent_snapshot_revision)
	var encode_start: int = Time.get_ticks_usec()
	for id in _connected_guests():
		if snapshot_pending.has(id) or int(snapshot_sent.get(id, 0)) >= due:
			continue
		var needs_template: bool = not snapshot_sent.has(id)
		var full_only: bool = snapshot_full_only.has(id)
		var payload_key := Vector2i(int(needs_template), int(full_only))
		if not payloads.has(payload_key):
			var wire: Dictionary = economy if full_only else _encode_replica(economy, replication_map_template, needs_template, replication_planet_template)
			wire = _public_reward_snapshot(wire)
			payloads[payload_key] = var_to_bytes(wire).compress(FileAccess.COMPRESSION_GZIP)
			diagnostic_encode_ms = float(Time.get_ticks_usec() - encode_start) / 1000.0
		var payload: PackedByteArray = payloads[payload_key]
		diagnostic_snapshot_bytes = payload.size()
		# One reliable snapshot in flight; the initial ACK also confirms the
		# map template arrived. Every later inventory update is independent.
		if rpc_id(id, "_rpc_economy", round_id, snapshot_revision, motion_revision, payload, economy.get("objectives", {}).get(_peer_faction(id), {}).get("offers", {})) == OK:
			diagnostic_sent_bytes += payload.size()
			snapshot_pending[id] = snapshot_revision
			snapshot_sent[id] = snapshot_revision

@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_snapshot_ack(ack_round: int, revision: int) -> void:
	if not multiplayer.is_server() or phase != "match" or ack_round != round_id:
		return
	var id: int = multiplayer.get_remote_sender_id()
	if _match_peer(_peer_faction(id)) and int(snapshot_pending.get(id, -1)) == revision:
		snapshot_pending.erase(id)

func _public_reward_snapshot(state: Dictionary) -> Dictionary:
	var result: Dictionary = state.duplicate()
	result.erase("_ai_diplomacy_schedule")
	result.erase("_scout_coverage")
	if state.get("match_result", {}).is_empty():
		result.erase("match_history")
		result.erase("match_statistics")
		result.erase("match_history_interval")
	var public_objectives: Dictionary = {}
	for id in state.get("objectives", {}):
		var progress: Dictionary = state["objectives"][id].duplicate()
		progress.erase("offers")
		public_objectives[id] = progress
	result["objectives"] = public_objectives
	return result

@rpc("authority", "call_remote", "reliable", 1)
func _rpc_economy(update_round: int, revision: int, pose_revision: int, compressed: PackedByteArray, own_offers: Dictionary) -> void:
	if game_mode == RULES.MODE_ARENA or phase != "match" or update_round != round_id:
		return
	diagnostic_received_bytes += compressed.size()
	diagnostic_snapshot_bytes = compressed.size()
	var decode_start: int = Time.get_ticks_usec()
	var decoded: Variant = bytes_to_var(compressed.decompress_dynamic(16777216, FileAccess.COMPRESSION_GZIP))
	if not decoded is Dictionary:
		_request_snapshot_recovery(revision)
		return
	var snapshot: Dictionary = decoded
	if not snapshot.get("planets") is Array:
		_request_snapshot_recovery(revision)
		return
	var compact: bool = snapshot.has("_wire_ore")
	var has_template: bool = snapshot.has("_wire_map_template")
	var template: Dictionary = snapshot.get("_wire_map_template", replication_map_template)
	if compact:
		var restored: Dictionary = _restore_map_ore(template, snapshot["_wire_ore"])
		if restored.is_empty():
			_request_snapshot_recovery(revision)
			return
		MAP.update_asteroid_orbits(restored, float(snapshot.get("elapsed", 0.0)))
		snapshot["map"] = restored
	elif not snapshot.get("map") is Dictionary:
		_request_snapshot_recovery(revision)
		return
	var planet_template: Array = snapshot.get("_wire_planet_template", replication_planet_template)
	if snapshot.get("_wire_planets_compact", false):
		var planets: Array = _restore_planets(snapshot["planets"], planet_template)
		if planets.is_empty():
			_request_snapshot_recovery(revision)
			return
		snapshot["planets"] = planets
		diagnostic_planet_compact_received += 1
	var points: Variant = snapshot["map"].get("points")
	if not points is Array or not SNAPSHOT_CODEC.planet_roster_valid(snapshot["planets"], points.size(), economy.get("planets", [])):
		_request_snapshot_recovery(revision)
		return
	replication_planet_template = planet_template
	snapshot.erase("_wire_planet_template")
	snapshot.erase("_wire_planets_compact")
	replication_map_template = template
	snapshot.erase("_wire_map_template")
	snapshot.erase("_wire_ore")
	if compact and not has_template:
		diagnostic_compact_received += 1
	diagnostic_decode_ms = float(Time.get_ticks_usec() - decode_start) / 1000.0
	var local_id: int = local_faction_id()
	if snapshot.get("objectives", {}).has(local_id):
		snapshot["objectives"][local_id]["offers"] = own_offers
	economy = snapshot
	motion_base_revision = pose_revision
	_refresh_motion_roster()
	diagnostic_full_received += 1
	diagnostic_last_full_ms = Time.get_ticks_msec()
	owners = ECONOMY.planet_teams(economy)
	owners_changed.emit()
	economy_changed.emit()
	_rpc_snapshot_ack.rpc_id(1, update_round, revision)

# Fast packets are presentation-only. Reliable state still owns entity lifetime,
# commands, combat, resources and every gameplay decision.
func _refresh_motion_roster() -> void:
	motion_ship_ids.clear()
	for ship in economy.get("ships", []):
		motion_ship_ids[int(ship["id"])] = true
	for id in motion_samples.keys():
		if not motion_ship_ids.has(id) or int(motion_samples[id]["revision"]) <= motion_base_revision:
			motion_samples.erase(id)

func _send_motion() -> void:
	if is_solo:
		return
	var guests: Array[int] = _connected_guests()
	if guests.is_empty():
		return
	var packet := PackedByteArray()
	var current: Dictionary = {}
	var refresh: bool = motion_revision % MOTION_REFRESH_TICKS == 0
	for ship in economy["ships"]:
		if not ship.has("position"):
			continue
		var position: Vector2 = ship["position"]
		var heading: Vector2 = ship.get("heading", Vector2.UP)
		var id: int = int(ship["id"])
		var velocity: Vector2 = ship.get("motion_velocity", Vector2.ZERO)
		var omega: float = float(ship.get("motion_angular_velocity", 0.0))
		var thrust: Vector2 = ship.get("motion_thrust", Vector2.ZERO)
		var torque: float = float(ship.get("motion_turn_thrust", 0.0))
		var pose: Array = [position, heading, velocity, omega, thrust, torque]
		current[id] = pose
		if not refresh and last_sent_motion.get(id) == pose:
			continue
		var offset: int = packet.size()
		packet.resize(offset + MOTION_RECORD_BYTES)
		packet.encode_s64(offset, int(ship["id"]))
		packet.encode_float(offset + 8, position.x)
		packet.encode_float(offset + 12, position.y)
		packet.encode_half(offset + 16, heading.x)
		packet.encode_half(offset + 18, heading.y)
		packet.encode_half(offset + 20, velocity.x)
		packet.encode_half(offset + 22, velocity.y)
		packet.encode_half(offset + 24, omega)
		packet.encode_half(offset + 26, thrust.x)
		packet.encode_half(offset + 28, thrust.y)
		packet.encode_half(offset + 30, torque)
		if packet.size() >= MOTION_BATCH * MOTION_RECORD_BYTES:
			_send_motion_batch(guests, packet)
			packet = PackedByteArray()
	if not packet.is_empty():
		_send_motion_batch(guests, packet)
	last_sent_motion = current

func _send_motion_batch(guests: Array[int], packet: PackedByteArray) -> void:
	for id in guests:
		if rpc_id(id, "_rpc_motion", round_id, motion_revision, packet) == OK:
			diagnostic_sent_bytes += packet.size()

# Unordered delivery avoids dropping earlier chunks of the same fleet update.
# A per-ship revision discards late packets without stalling other ships.
@rpc("authority", "call_remote", "unreliable", 2)
func _rpc_motion(update_round: int, revision: int, packet: PackedByteArray) -> void:
	if game_mode == RULES.MODE_ARENA or phase != "match" or update_round != round_id or revision <= motion_base_revision:
		return
	if packet.is_empty() or packet.size() > MOTION_BATCH * MOTION_RECORD_BYTES or packet.size() % MOTION_RECORD_BYTES != 0:
		return
	diagnostic_received_bytes += packet.size()
	if revision > diagnostic_last_motion_revision:
		var now: int = Time.get_ticks_msec()
		if diagnostic_last_motion_ms >= 0:
			diagnostic_motion_gap_ms = lerpf(diagnostic_motion_gap_ms, clampf(float(now - diagnostic_last_motion_ms), 50.0, 350.0), 0.2)
		diagnostic_last_motion_revision = revision
		diagnostic_last_motion_ms = now
		diagnostic_motion_received += 1
	for offset in range(0, packet.size(), MOTION_RECORD_BYTES):
		var id: int = packet.decode_s64(offset)
		if not motion_ship_ids.has(id) or revision <= int(motion_samples.get(id, {}).get("revision", -1)):
			continue
		var position := Vector2(packet.decode_float(offset + 8), packet.decode_float(offset + 12))
		var heading := Vector2(packet.decode_half(offset + 16), packet.decode_half(offset + 18))
		var velocity := Vector2(packet.decode_half(offset + 20), packet.decode_half(offset + 22))
		var omega: float = packet.decode_half(offset + 24)
		var thrust := Vector2(packet.decode_half(offset + 26), packet.decode_half(offset + 28))
		var torque: float = packet.decode_half(offset + 30)
		if position.is_finite() and heading.is_finite() and velocity.is_finite() and is_finite(omega) and thrust.is_finite() and is_finite(torque):
			motion_samples[id] = {"position": position, "heading": heading, "velocity": velocity, "angular_velocity": omega, "thrust": thrust.limit_length(1.0), "turn_thrust": clampf(torque, -1.0, 1.0), "revision": revision}

# Map ore is the only mutable part of generated map geometry. Record just
# changes from the starting template; -1 means a depleted, removed rock.
# The original ship/planet/economy dictionaries are never modified by encoding.
func _encode_map_ore(live: Dictionary, template: Dictionary) -> Variant:
	return SNAPSHOT_CODEC.encode_map_ore(live, template)

func _restore_map_ore(template: Dictionary, updates: Variant) -> Dictionary:
	return SNAPSHOT_CODEC.restore_map_ore(template, updates)

func _encode_replica(state: Dictionary, template: Dictionary, needs_template: bool, planet_template: Array = []) -> Dictionary:
	return SNAPSHOT_CODEC.encode_replica(state, template, needs_template, planet_template)

func _planet_template(planets: Array) -> Array:
	return SNAPSHOT_CODEC.planet_template(planets)

func _restore_planets(planets: Array, template: Array) -> Array:
	return SNAPSHOT_CODEC.restore_planets(planets, template)

func _request_snapshot_recovery(revision: int) -> void:
	_rpc_snapshot_recovery.rpc_id(1, round_id, revision)

@rpc("any_peer", "call_remote", "reliable", 1)
func _rpc_snapshot_recovery(recovery_round: int, revision: int) -> void:
	if not multiplayer.is_server() or phase != "match" or recovery_round != round_id:
		return
	var id: int = multiplayer.get_remote_sender_id()
	if _match_peer(_peer_faction(id)) and int(snapshot_pending.get(id, -1)) == revision:
		# A failed compact decode switches this peer back to self-contained
		# reliable full states for the rest of the match.
		snapshot_pending.erase(id)
		snapshot_sent.erase(id)
		snapshot_full_only[id] = true
		urgent_snapshot_revision = snapshot_revision

func request_conquest_reward(key: String, generation: int, category: String) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_conquest_reward_for(1, key, generation, category)
	else:
		_rpc_conquest_reward.rpc_id(1, key, generation, category)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_conquest_reward(key: String, generation: int, category: String) -> void:
	if multiplayer.is_server():
		_conquest_reward_for(_sender_faction(), key, generation, category)

func _conquest_reward_for(id: int, key: String, generation: int, category: String) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_conquest_reward_for", [id, key, generation, category])
	elif ECONOMY.authority_conquest_reward_for(economy, id, key, generation, category):
		_publish_economy()

func request_objective_refresh(category: String, expected: String) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_objective_refresh_for(1, category, expected)
	else:
		_rpc_objective_refresh.rpc_id(1, category, expected)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_objective_refresh(category: String, expected: String) -> void:
	if multiplayer.is_server():
		_objective_refresh_for(_sender_faction(), category, expected)

func _objective_refresh_for(id: int, category: String, expected: String) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_objective_refresh_for", [id, category, expected])
	elif ECONOMY.authority_objective_refresh_for(economy, id, category, expected):
		_publish_economy()

func request_empire_target(kind: String, amount: int) -> void:
	if phase != "match":
		return
	if is_solo or multiplayer.is_server():
		_empire_target_for(1, kind, amount)
	else:
		_rpc_empire_target.rpc_id(1, kind, amount)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_empire_target(kind: String, amount: int) -> void:
	if multiplayer.is_server():
		_empire_target_for(_sender_faction(), kind, amount)

func _empire_target_for(id: int, kind: String, amount: int) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_empire_target_for", [id, kind, amount])
	elif ECONOMY.authority_empire_target_for(economy, id, kind, amount):
		_publish_economy()

func request_shield_contest_vote(approve: bool) -> void:
	if is_solo or multiplayer.is_server():
		_shield_contest_vote_for(1, approve)
	else:
		_rpc_shield_contest_vote.rpc_id(1, round_id, approve)

@rpc("any_peer", "call_remote", "reliable")
func _rpc_shield_contest_vote(request_round: int, approve: bool) -> void:
	if multiplayer.is_server() and request_round == round_id:
		_shield_contest_vote_for(_sender_faction(), approve)

func _shield_contest_vote_for(id: int, approve: bool) -> void:
	if not _match_peer(id):
		return
	if threaded_authority_active:
		_dispatch_authority_command("authority_shield_contest_vote", [id, approve])
	elif ECONOMY.authority_shield_contest_vote(economy, id, approve):
		_publish_economy()

func _start_council_tournament() -> void:
	var roster: Dictionary = {}
	for id in economy["shield_contest"]["entrants"]:
		if players.has(id):
			roster[id] = players[id]
	if roster.size() < 2:
		economy["shield_contest"]["phase"] = "expired"
		_stop_authority_worker()
		if threaded_authority_requested:
			threaded_authority_active = _authority_worker.start(economy)
		return
	economy_timer.stop()
	_stop_authority_worker()
	economy["shield_contest"]["phase"] = "running"
	_clear_arena()
	arena = ARENA.create(roster, maxf(2.0, ARENA_SFX.ARENA_SOUNDS["prepare"].get_length()), _arena_countdown_duration(), true)
	round_id += 1
	if not is_solo:
		for id in _connected_guests():
			_rpc_council_arena.rpc_id(id, round_id, ARENA.snapshot_for(arena, _peer_faction(id)))
	_enter_council_arena()

@rpc("authority", "call_remote", "reliable")
func _rpc_council_arena(new_round: int, snapshot: Dictionary) -> void:
	if phase != "match" or game_mode != RULES.MODE_RTS or new_round != round_id + 1:
		return
	round_id = new_round
	_clear_arena()
	arena = snapshot
	_enter_council_arena()

func _enter_council_arena() -> void:
	council_loading = true
	council_loaded.clear()
	council_tournament = true
	game_mode = RULES.MODE_ARENA
	get_tree().call_deferred("change_scene_to_file", "res://scenes/arena.tscn")

func _finish_council_tournament() -> void:
	var fouls: Dictionary = {}
	for id in arena["marines"]:
		fouls[id] = int(arena["marines"][id].get("foul", 0))
	ECONOMY.authority_settle_shield_contest(economy, int(arena.get("winner", -1)), fouls)
	round_id += 1
	if not is_solo:
		_rpc_council_resume.rpc(round_id)
	_resume_council_rts()
	snapshot_sent.clear()
	snapshot_pending.clear()
	_publish_economy()
	if threaded_authority_requested:
		threaded_authority_active = _authority_worker.start(economy)
	economy_timer.start()

@rpc("authority", "call_remote", "reliable")
func _rpc_council_resume(new_round: int) -> void:
	if not council_tournament or new_round != round_id + 1:
		return
	round_id = new_round
	_resume_council_rts()

func _resume_council_rts() -> void:
	council_loading = false
	council_loaded.clear()
	council_tournament = false
	game_mode = RULES.MODE_RTS
	_clear_arena()
	motion_samples.clear()
	motion_ship_ids.clear()
	get_tree().call_deferred("change_scene_to_file", "res://scenes/match.tscn")

@rpc("any_peer", "call_remote", "reliable")
func _rpc_council_loaded(loaded_round: int) -> void:
	if multiplayer.is_server() and council_tournament and council_loading and loaded_round == round_id:
		var id: int = _sender_faction()
		if _connected_match_player(id):
			council_loaded[id] = true

# The spoken countdown ends approximately four seconds before the MP3 tail.
# Keep this shared by standalone and Council contests.
func _arena_countdown_duration() -> float:
	return maxf(1.0, ARENA_SFX.ARENA_SOUNDS["countdown"].get_length() - 4.0)
