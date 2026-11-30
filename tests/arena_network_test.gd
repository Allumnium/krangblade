extends SceneTree
## Separate real ENet processes: host/client role, expected peer count.
const LOBBY = preload("res://scripts/lobby_rules.gd")
const ARENA = preload("res://scripts/arena_rules.gd")
const FACILITY = preload("res://scripts/arena_facility.gd")
var session
var host: bool = false
var expected: int = 2
var deadline: int
var did_move: bool = false
var saw_finish: bool = false
var started: bool = false
var guest_origin: Vector2 = Vector2.ZERO
var ready_requested: bool = false
var first_input_sequence: int = 0
var saw_ack: bool = false
var sent_tap: bool = false
var saw_tap: bool = false
var host_route := PackedVector2Array()
var saw_lock: bool = false

func _initialize() -> void:
	call_deferred("_run")

func _fail(message: String) -> void:
	push_error("Arena network: " + message)
	quit(1)

func _run() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() != 2:
		_fail("Expected host/client and count")
		return
	host = args[0] == "host"
	expected = args[1].to_int()
	session = root.get_node("GameSession")
	deadline = Time.get_ticks_msec() + 110000
	if host:
		if not session.host_game("ArenaHost"):
			_fail("Host failed")
			return
		session.choose_game_mode(LOBBY.MODE_ARENA)
	else:
		if not session.join_game("ArenaGuest", "127.0.0.1"):
			_fail("Join failed")
			return
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if session.phase in ["loading", "match"] and not host and ready_requested:
			break
		if session.phase != "lobby":
			continue
		if session.game_mode != LOBBY.MODE_ARENA:
			_fail("Mode failed to replicate")
			return
		if host and session.players.size() == expected and session.can_start():
			session.start_match()
			started = true
			break
		if not host and not ready_requested:
			session.choose_game_mode(LOBBY.MODE_RTS)
			if session.game_mode != LOBBY.MODE_ARENA:
				_fail("Guest changed game mode")
				return
			session.toggle_ready()
			ready_requested = true
		if not host and ready_requested and session.players.get(session.multiplayer.get_unique_id(), {}).get("ready", false):
			break
	while Time.get_ticks_msec() < deadline and session.phase != "match":
		await process_frame
	if session.phase != "match":
		_fail("Match never started")
		return
	var id: int = 1 if host else session.multiplayer.get_unique_id()
	while Time.get_ticks_msec() < deadline and not session.arena.get("marines", {}).has(id):
		await process_frame
	if not session.arena.get("marines", {}).has(id) or not session.economy.is_empty() or session.threaded_authority_active:
		_fail("Arena state unavailable or RTS initialized")
		return
	# Disable the scene's keyboard polling, not simulation or replication.
	while current_scene == null or current_scene.scene_file_path != "res://scenes/arena.tscn":
		if Time.get_ticks_msec() >= deadline:
			_fail("Arena scene did not load")
			return
		await process_frame
	current_scene.set_process(false)
	if not ARENA.facility_enabled(session.arena) or not session.arena.has("facility_doors") or float(session.arena["half"]) != FACILITY.HALF:
		_fail("Fixed facility state not replicated")
		return
	if not session.arena["marines"][id].has("charge") or not session.arena["marines"][id].has("heat") or not session.arena["marines"][id].has("overheat"):
		_fail("Weapon state not replicated")
		return
	guest_origin = session.arena["marines"][id]["position"]
	while Time.get_ticks_msec() < deadline and session.phase == "match":
		await process_frame
		var state: Dictionary = session.arena
		if state.is_empty():
			continue
		var marine: Dictionary = state["marines"][id]
		var pos: Vector2 = marine["position"]
		if state["phase"] == "playing":
			if float(state["elapsed"]) < FACILITY.UNLOCK_SECONDS:
				saw_lock = true
				if float(state["capture"]) > 0.0 or ARENA.objective_unlocked(state):
					_fail("Objective activated before unlock")
					return
			if first_input_sequence > 0 and int(marine.get("input_ack", 0)) >= first_input_sequence:
				saw_ack = true
			if host:
				var all_moved: bool = true
				for other_id in state["marines"]:
					if other_id != id:
						var other_pos: Vector2 = state["marines"][other_id]["position"]
						all_moved = all_moved and other_pos.length() < FACILITY.SPAWN_RADIUS - 80.0
				did_move = did_move or all_moved
				if did_move and host_route.is_empty() and pos.length() > 20.0:
					host_route = FACILITY.route(pos, Vector2.ZERO)
				while host_route.size() > 0 and pos.distance_to(host_route[0]) < 12.0:
					host_route.remove_at(0)
				var movement: Vector2 = (host_route[0] - pos).normalized() if not host_route.is_empty() and did_move else Vector2.ZERO
				var sent_sequence: int = session.request_arena_input(movement, Vector2.RIGHT, false, false, false, did_move)
				if first_input_sequence == 0:
					first_input_sequence = sent_sequence
			else:
				did_move = did_move or pos.distance_to(guest_origin) >= 90.0
				if did_move and not sent_tap:
					session.request_arena_trigger(true)
					session.request_arena_trigger(false)
					sent_tap = true
				saw_tap = saw_tap or int(marine["shots_fired"]) > 0
				var sent_sequence: int = session.request_arena_input(-pos.normalized() * ARENA.WALK_FRACTION if not did_move else Vector2.ZERO, pos.normalized(), false, false, false, false)
				if first_input_sequence == 0:
					first_input_sequence = sent_sequence
		elif state["phase"] == "finished":
			if int(state["winner"]) != 1 or not did_move or not saw_ack or not saw_lock or (not host and not saw_tap):
				_fail("Unexpected result or input not observed")
				return
			saw_finish = true
	if not saw_finish or session.phase != "lobby" or session.game_mode != LOBBY.MODE_ARENA or not session.arena.is_empty() or session.arena_input_sequence != 0:
		_fail("Result/return not synchronized")
		return
	# All guests acknowledge return by readying again; host sends a final
	# lobby message so no participant exits before the others saw the result.
	if not host:
		session.toggle_ready()
	while Time.get_ticks_msec() < deadline:
		await process_frame
		if host:
			if session.can_start():
				session.send_chat("Arena smoke complete")
				break
		else:
			var received: bool = false
			for item in session.history:
				if str(item.get("text", "")).contains("Arena smoke complete"):
					received = true
			if received:
				print("PASS: arena network guest")
				quit(0)
				return
	if not host or not session.can_start():
		_fail("Return acknowledgements missing")
		return
	while Time.get_ticks_msec() < deadline and session.players.size() > 1:
		await process_frame
	if session.players.size() != 1:
		_fail("Guest completion missing")
		return
	print("PASS: arena network host")
	quit(0)
