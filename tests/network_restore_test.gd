extends SceneTree
## Run with --script res://tests/network_restore_test.gd -- host 2 (or client 2 1).

const SAVES = preload("res://scripts/local_saves.gd")
const ECON = preload("res://scripts/economy_rules.gd")
const RULES = preload("res://scripts/lobby_rules.gd")
const MAP = preload("res://scripts/planet_map.gd")

var session: Node
var count: int
var slot: String
var saved_ok: bool = false

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	if not _check(args.size() >= 2, "Missing restore test role or player count."):
		return
	count = int(args[1])
	session = root.get_node("GameSession")
	SAVES.directory = "user://network-restore-test-%d" % OS.get_process_id()
	var success: bool
	if args[0] == "host":
		success = await _host()
	else:
		success = await _guest(int(args[2]))
	if success:
		print("PASS: network restore ", args[0], " ", count)
		quit()

func _host() -> bool:
	if not _check(session.host_game("Original host"), "Could not host the original match."):
		return false
	session.choose_game_mode(RULES.MODE_CONQUEST)
	session.choose_map_layout("Hub" if count == 2 else "Ring")
	session.choose_lobby_seed(827)
	session.add_lobby_ai()
	if not await _wait_for(func() -> bool: return session.players.size() == count + 1 and session.can_start(), "original roster"):
		return false
	var original_seats: Dictionary = {}
	for id in session.players:
		if id != 1 and not session.players[id].get("ai", false):
			original_seats[session.players[id]["name"]] = id
	session.start_match()
	if not await _wait_for(func() -> bool: return session.phase == "match", "original loading barrier"):
		return false
	for id in original_seats.values():
		session.request_diplomacy("trade", id, true)
	if not await _wait_for(func() -> bool: return _all_grants(original_seats.values(), "trade", true), "original trade grants"):
		return false
	session.save_finished.connect(func(_message: String, success: bool) -> void: saved_ok = success)
	slot = SAVES.new_manual_slot()
	session.request_save_game(slot, "ENet continuation")
	if not await _wait_for(func() -> bool: return saved_ok, "host save"):
		return false
	var expected: Dictionary = SAVES.load_match(slot)["state"]
	session.return_to_lobby()
	if not await _wait_for(func() -> bool: return session.players.size() == 2, "original guests leaving the lobby"):
		return false
	session.leave_session()
	if not _check(SAVES.match_info(slot).get("multiplayer") == true and not session.load_game(slot).is_empty(), "Multiplayer save was not identified or opened as solo."):
		return false
	if not _check(session.host_saved_game(slot, "Replacement host").is_empty(), "Could not host the saved game."):
		return false
	session.start_match()
	session.choose_lobby_seed(544)
	if not _check(session.phase == "lobby" and session.lobby_map_seed == 827, "Unfilled factions could start, or restored lobby settings could change."):
		return false
	var seats: Array = original_seats.values()
	if not await _wait_for(func() -> bool:
		return session.restore_guest_options(seats[0]).size() == count - 1 and _message_count(session.history, "Connected for assignment") == count - 1, "replacement connections"):
		return false
	var replacements: Dictionary = session.restore_guest_options(seats[0])
	for peer_id in replacements:
		var seat: int = original_seats[replacements[peer_id]]
		if not _check(not seats.has(peer_id) and session.assign_restore_faction(seat, peer_id).is_empty(), "Replacement did not receive a distinct transport ID and its saved seat."):
			return false
		if count == 3:
			var other_seat: int = seats[1] if seat == seats[0] else seats[0]
			if not _check(not session.assign_restore_faction(other_seat, peer_id).is_empty(), "One connection could claim two factions."):
				return false
	if not await _wait_for(session.can_start, "assigned ready states"):
		return false
	session.start_match()
	if not await _wait_for(func() -> bool: return session.phase == "match", "restored loading barrier"):
		return false
	if not _check(session.economy["teams"] == expected["teams"] and session.economy["elapsed"] >= expected["elapsed"] and _all_grants(seats, "trade", true), "Host did not restore the saved factions, clock and diplomacy."):
		return false
	var host_hull: int = _host_miner(expected)
	if not await _wait_for(func() -> bool:
		return _all_grants(seats, "vision", false) and _message_count(session.match_chat, "Restore verified") == count - 1, "commands from reassigned factions"):
		return false
	if not _check(host_hull > 0 and _host_miner(session.economy) == host_hull, "A restored guest could disband the host miner."):
		return false
	session.return_to_lobby()
	if not _check(not session.can_start(), "Returning to the saved lobby retained guest readiness."):
		return false
	if not await _wait_for(func() -> bool: return session.restore_occupants.size() == 1, "restored guests leaving the lobby"):
		return false
	SAVES.delete_manual_match(slot)
	DirAccess.remove_absolute(SAVES.directory)
	return true

func _guest(index: int) -> bool:
	var name: String = "Guest %d" % index
	if not _check(session.join_game(name, "127.0.0.1"), "Could not join the original match."):
		return false
	if not await _wait_for(func() -> bool: return session.phase == "lobby" and session.players.has(session.local_faction_id()), "original lobby"):
		return false
	var original_id: int = session.local_faction_id()
	session.toggle_ready()
	if not await _wait_for(func() -> bool: return session.phase == "match", "original match"):
		return false
	session.request_save_game(SAVES.new_manual_slot(), "Guest save")
	if not _check(not session.can_save_game() and SAVES.manual_matches().is_empty(), "A guest wrote a multiplayer save."):
		return false
	if not await _wait_for(func() -> bool: return session.phase == "lobby", "original match return after save"):
		return false
	if not await _wait_for(func() -> bool: return session.players.size() == count + 2 - index, "original lobby departure order"):
		return false
	session.leave_session()
	session.start_lobby_browser("127.0.0.1")
	if not await _wait_for(func() -> bool:
		return session.discovered_lobbies.get("127.0.0.1", {}).get("name") == "Replacement host", "saved lobby LAN discovery"):
		return false
	if not _check(session.join_game(name, "127.0.0.1"), "Could not rejoin the saved lobby."):
		return false
	if not await _wait_for(func() -> bool: return session.phase == "lobby" and not session.restore_title.is_empty(), "saved lobby"):
		return false
	if not _check(session.multiplayer.get_unique_id() != original_id and session.local_faction_id() == 0, "Guest inherited a seat without assignment."):
		return false
	session.toggle_ready()
	session.send_chat("Connected for assignment")
	if not await _wait_for(func() -> bool: return session.local_faction_id() == original_id, "saved faction assignment"):
		return false
	session.toggle_ready()
	if not await _wait_for(func() -> bool:
		return session.phase == "match" and not session.economy.is_empty() and ECON.diplomacy_grants(session.economy, 1, original_id, "trade"), "saved trade grant replication"):
		return false
	if not _check(not ECON.diplomacy_grants(session.economy, original_id, 1, "vision"), "The command's expected initial state was already set."):
		return false
	session.request_disband([_host_miner(session.economy)])
	session.request_diplomacy("vision", 1, true)
	if not await _wait_for(func() -> bool: return ECON.diplomacy_grants(session.economy, original_id, 1, "vision"), "replicated guest command"):
		return false
	session.send_chat("Restore verified")
	if not await _wait_for(func() -> bool: return session.phase == "lobby", "return to saved lobby"):
		return false
	if not _check(session.local_faction_id() == original_id and not session.players[original_id]["ready"], "Return did not preserve the assignment while resetting readiness."):
		return false
	if not await _wait_for(func() -> bool: return session.restore_occupants.size() == count + 1 - index, "restored lobby departure order"):
		return false
	session.leave_session()
	return true

func _all_grants(seats: Array, policy: String, host_grants: bool) -> bool:
	for id in seats:
		if not ECON.diplomacy_grants(session.economy, 1 if host_grants else id, id if host_grants else 1, policy):
			return false
	return true

func _host_miner(state: Dictionary) -> int:
	for ship: Dictionary in state.get("ships", []):
		if ship.get("owner") == 1 and ship.get("kind") == "miner":
			return ship["id"]
	return 0

func _message_count(messages: Array, suffix: String) -> int:
	return messages.filter(func(item: Dictionary) -> bool: return str(item.get("text", "")).ends_with(": " + suffix)).size()

func _wait_for(predicate: Callable, stage: String) -> bool:
	var deadline: int = Time.get_ticks_msec() + 20000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return _check(predicate.call(), "Timed out waiting for %s." % stage)

func _check(condition: bool, reason: String) -> bool:
	if not condition:
		push_error(reason)
		quit(1)
	return condition
