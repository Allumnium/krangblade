extends SceneTree

const SAVES = preload("res://scripts/local_saves.gd")
const ECON = preload("res://scripts/economy_rules.gd")
var session: Node
var save_result: Array = []

func _initialize() -> void:
	call_deferred("_run")

func _check(condition: bool, message: String) -> bool:
	if not condition:
		push_error(message)
		quit(1)
	return condition

func _wait_for(predicate: Callable) -> bool:
	var deadline: int = Time.get_ticks_msec() + 8000
	while not predicate.call() and Time.get_ticks_msec() < deadline:
		await process_frame
	return bool(predicate.call())

func _run() -> void:
	SAVES.directory = "user://save-test-%d" % OS.get_process_id()
	if not _check(SAVES.manual_matches().is_empty(), "A fresh profile already lists saves."):
		return
	session = root.get_node("GameSession")
	session.save_finished.connect(func(message: String, success: bool) -> void: save_result = [success, message])
	if not await _threaded_solo():
		return
	if not await _campaign():
		return
	if not await _campaign_runs():
		return
	for entry in SAVES.manual_matches():
		DirAccess.remove_absolute(SAVES.directory.path_join(str(entry["slot"]) + ".solsave"))
	for slot in [SAVES.CHECKPOINT, "campaign"]:
		DirAccess.remove_absolute(SAVES.directory.path_join(slot + ".solsave"))
	DirAccess.remove_absolute(SAVES.directory)
	print("PASS: named and legacy saves, authority FIFO, independent campaign runs, checkpoint retry and next-mission handoff")
	quit()

func _campaign_runs() -> bool:
	var first := SAVES.create_campaign_run("First expedition")
	var second := SAVES.create_campaign_run("Second expedition")
	if not _check(not first.is_empty() and first != second and SAVES.campaign_runs().size() == 3, "Named campaigns did not coexist with the legacy run."):
		return false
	if not _check(session.start_campaign(1, first), "Could not start an independent campaign."):
		return false
	await scene_changed
	var first_checkpoint := SAVES.checkpoint_slot(first)
	if not _check(await _wait_for(func() -> bool: return SAVES.match_info(first_checkpoint).get("chapter") == 1), "Run did not write its own checkpoint."):
		return false
	session.leave_solo()
	await scene_changed
	if not _check(session.start_campaign(1, second), "Could not start a second campaign."):
		return false
	await scene_changed
	var second_checkpoint := SAVES.checkpoint_slot(second)
	if not _check(await _wait_for(func() -> bool: return SAVES.match_info(second_checkpoint).get("chapter") == 1), "Second run did not write a separate checkpoint."):
		return false
	var checkpoint_rows := SAVES.saved_games().filter(func(entry: Dictionary) -> bool: return entry["slot"] in [first_checkpoint, second_checkpoint])
	if not _check(checkpoint_rows.size() == 2 and checkpoint_rows[0]["slot"] == second_checkpoint, "Shared library did not list both run checkpoints in save order."):
		return false
	session.leave_solo()
	await scene_changed
	if not _check(SAVES.advance_campaign_progress(1, [], first) and SAVES.campaign_progress(second).get("chapter") == 1, "Advancement leaked across runs."):
		return false
	if not _check(session.load_game(second_checkpoint).is_empty() and session.campaign_run_id == second, "Loading a checkpoint did not select its own campaign."):
		return false
	await scene_changed
	session.leave_solo()
	await scene_changed
	var legacy := SAVES.campaign_progress()
	return _check(SAVES.delete_campaign_run(first) and SAVES.match_info(first_checkpoint).is_empty() and SAVES.match_info(second_checkpoint).get("chapter") == 1 and SAVES.campaign_progress() == legacy and SAVES.delete_campaign_run(second), "Deleting a run removed another run's progress or checkpoint.")

func _threaded_solo() -> bool:
	if not _check(session.start_solo(1, [], [], 827, "Grid") and session.threaded_authority_active, "Threaded solo did not start."):
		return false
	await scene_changed
	session.set_solo_menu_paused(true)
	var worker: RefCounted = session.get("_authority_worker")
	if not _check(await _wait_for(func() -> bool: return not worker.call("busy")), "An in-flight authority step did not drain."):
		return false
	var paused_at: float = session.economy["elapsed"]
	await create_timer(0.32).timeout
	if not _check(session.solo_menu_paused() and session.economy["elapsed"] == paused_at and session.economy["time_speed"] == 1, "Solo menu did not suspend ticks without changing the selected speed."):
		return false
	session.set_solo_menu_paused(false)
	if not _check(await _wait_for(func() -> bool: return session.economy["elapsed"] > paused_at), "Solo authority did not resume after the menu."):
		return false
	session.request_time_speed(0)
	if not _check(await _wait_for(func() -> bool: return session.economy.get("time_speed") == 0), "Authority did not pause."):
		return false
	session.request_operation(0, "attachment", "industry:4")
	var slot: String = SAVES.new_manual_slot()
	session.request_save_game(slot, "Frontier / opening")
	if not _check(await _wait_for(func() -> bool: return not save_result.is_empty()) and bool(save_result[0]), "Threaded save failed: %s" % [save_result]):
		return false
	var saved: Dictionary = SAVES.load_match(slot)
	if not _check(SAVES.match_info(slot).get("name") == "Frontier / opening" and ECON.has_queued_job(saved["state"]["planets"][0], "attachment", "industry"), "Threaded save lost its name or overtook an accepted order."):
		return false
	if not await _named_saves(slot, saved):
		return false
	var elapsed: float = float(saved["state"]["elapsed"])
	var job: Dictionary = saved["state"]["planets"][0]["queue"][0]
	session.leave_solo()
	await scene_changed
	if not _check(session.load_game("slot-1").is_empty(), "Could not restore a legacy save from offline."):
		return false
	await scene_changed
	var restored: Dictionary = session.economy
	if not _check(is_equal_approx(restored["elapsed"], elapsed) and restored["planets"][0]["queue"][0] == job and restored["map"] == saved["state"]["map"], "Loaded solo state did not match the save."):
		return false
	session.request_time_speed(5)
	if not _check(await _wait_for(func() -> bool: return ECON.attachment_at_port(session.economy["planets"][0], 4).get("kind") == "industry"), "Restored simulation did not finish the queued construction."):
		return false
	var path: String = SAVES.directory.path_join(slot + ".solsave")
	var file := FileAccess.open(path, FileAccess.READ_WRITE)
	file.seek_end(-1)
	var last: int = file.get_8()
	file.seek_end(-1)
	file.store_8(last ^ 0xff)
	file.close()
	if not _check(session.load_game(slot) == "Save is damaged." and session.phase == "match" and ECON.attachment_at_port(session.economy["planets"][0], 4).get("kind") == "industry", "A corrupt load replaced a live match."):
		return false
	session.leave_solo()
	await scene_changed
	return true

func _named_saves(first_slot: String, saved: Dictionary) -> bool:
	var legacy := {"chapter": 0, "tutorial": false, "elapsed": saved["state"]["elapsed"], "saved_at": 1}
	if not _check(SAVES._write(SAVES.directory.path_join("slot-1.solsave"), legacy, saved), "Could not write a legacy fixture."):
		return false
	for i in range(4):
		save_result.clear()
		session.request_save_game(SAVES.new_manual_slot(), "Expedition %d" % (i + 1))
		if not _check(await _wait_for(func() -> bool: return not save_result.is_empty()) and bool(save_result[0]), "A new named save failed."):
			return false
	save_result.clear()
	session.request_save_game(first_slot, "Frontier return")
	if not _check(await _wait_for(func() -> bool: return not save_result.is_empty()) and bool(save_result[0]), "Could not overwrite the original named save."):
		return false
	var entries := SAVES.manual_matches()
	if not _check(entries.size() == 6 and entries[0]["slot"] == first_slot and entries[0]["info"]["name"] == "Frontier return" and SAVES.display_title(entries[-1]["slot"], entries[-1]["info"]) == "Slot 1", "Named saves were lost, misordered, duplicated or broke legacy discovery."):
		return false
	var deleted_slot: String = entries[1]["slot"]
	if not _check(not SAVES.delete_manual_match(SAVES.CHECKPOINT) and SAVES.delete_manual_match(deleted_slot) and SAVES.match_info(deleted_slot).is_empty() and SAVES.manual_matches().size() == 5, "Deleting a manual save did not preserve other entries and the reserved checkpoint."):
		return false
	return _check(not SAVES.valid_manual_slot("../campaign") and not SAVES.valid_manual_slot(SAVES.CHECKPOINT), "Manual save IDs accepted a path or a reserved ID.")

func _campaign() -> bool:
	session.threaded_authority_requested = false
	if not _check(not session.start_campaign(2) and session.start_campaign(1), "A fresh campaign did not restrict launch to Chapter 1."):
		return false
	await scene_changed
	session.request_time_speed(0)
	if not _check(await _wait_for(func() -> bool: return bool(SAVES.match_info(SAVES.CHECKPOINT).get("chapter", 0) == 1)), "Opening checkpoint not written."):
		return false
	var state: Dictionary = session.economy
	var mission: Dictionary = state["campaign_mission"]
	var home_system: int = state["map"]["campaign_route"]["home_system"]
	state["ships"][1]["position"] = ECON.station_position(state, home_system, state["elapsed"])
	ECON.update_match_outcome(state)
	if not _check(mission["flags"].get("evacuation_safe") and state["ships"][1]["owner"] == 2, "The evacuation did not release the borrowed fleet before the next stage."):
		return false
	mission["objectives"][1]["status"] = "complete"
	mission["flags"]["rescue_available"] = true
	mission["objectives"][2]["status"] = "active"
	var slot: String = SAVES.new_manual_slot()
	session.request_save_game(slot, "Chapter 1")
	if not _check(await _wait_for(func() -> bool: return SAVES.load_match(SAVES.CHECKPOINT).get("state", {}).get("campaign_mission", {}).get("flags", {}).get("rescue_available", false)), "Finishing an objective did not replace the checkpoint."):
		return false
	if not _check(not session.can_retry_campaign_checkpoint() and not session.retry_campaign_checkpoint().is_empty(), "A live mission allowed a result retry."):
		return false
	if not _check(session.next_campaign_briefing_chapter() == 0 and not session.open_next_campaign_briefing().is_empty() and session.phase == "match", "A live mission allowed a next-mission handoff."):
		return false
	var chapter_one_checkpoint: Dictionary = SAVES.load_match(SAVES.CHECKPOINT)
	state["match_result"] = {"reason": "campaign_failed", "team": 0, "winner": 0}
	if not _check(session.next_campaign_briefing_chapter() == 0, "A campaign loss offered the next mission."):
		return false
	if not _check(session.can_retry_campaign_checkpoint() and session.retry_campaign_checkpoint().is_empty(), "Could not retry from the checkpoint."):
		return false
	await scene_changed
	state = session.economy
	mission = state["campaign_mission"]
	if not _check(mission["flags"]["rescue_available"] and mission["objectives"][2]["status"] == "active" and state["match_result"].is_empty(), "Checkpoint lost mission progress or loaded the failure."):
		return false
	var flagship: Dictionary = state["ships"][0]
	flagship.merge({"kind": "fighter", "campaign_unit": "fighter_marcus", "hp": 9.0, "relic_missiles": 1,
		"flagship_level": 2, "flagship_upgrades": ["test_upgrade"]}, true)
	var flagship_id: int = flagship["id"]
	var wing: Dictionary = ECON._launch_campaign_hull(state, 0, "fighter", "", Vector2(500, 0), 1)
	var lost: Dictionary = ECON._launch_campaign_hull(state, 0, "fighter", "", Vector2(650, 0), 1)
	var neutral: Dictionary = ECON._launch_campaign_hull(state, 0, "ship", "rescue_transport", Vector2(800, 0), 2)
	lost["hp"] = 0.0
	var wing_id: int = wing["id"]
	state["match_result"] = {"reason": "campaign_complete", "team": 1, "winner": 1}
	if not _check(await _wait_for(func() -> bool: return session.campaign_progress().get("chapter") == 2), "Victory did not persist the next chapter."):
		return false
	var saved_fleet: Array = session.campaign_progress()["fleet"]
	if not _check(saved_fleet.map(func(entry: Dictionary) -> int: return entry["id"]) == [flagship_id, wing_id]
			and session.campaign_progress()["ship_counts"] == {"fighter": 2},
			"Campaign progress did not keep exactly the surviving owned ships; lost %d and civilian %d must stay behind." % [lost["id"], neutral["id"]]):
		return false
	if not _check(session.next_campaign_briefing_chapter() == 2 and session.open_next_campaign_briefing().is_empty(), "The unlock did not hand off to Chapter 2."):
		return false
	await scene_changed
	if not _check(session.phase == "offline" and SAVES.load_match(SAVES.CHECKPOINT) == chapter_one_checkpoint, "Opening the briefing started a match or replaced the checkpoint."):
		return false
	if not _check(session.load_game(slot).is_empty() and session.campaign_progress()["chapter"] == 2, "An older manual save rewound the campaign frontier."):
		return false
	await scene_changed
	session.economy["match_result"] = {"reason": "campaign_complete", "team": 1, "winner": 1}
	session._update_campaign_save()
	if not _check(session.next_campaign_briefing_chapter() == 0 and session.campaign_progress()["fleet"] == saved_fleet
			and not SAVES.advance_campaign_progress(1, []), "Replaying an older mission could advance or overwrite the fleet."):
		return false
	session.leave_solo()
	await scene_changed
	session.threaded_authority_requested = true
	if not _check(not session.start_campaign(3) and session.start_campaign(2) and session.threaded_authority_active, "Chapter 1 victory did not unlock the authored Chapter 2."):
		return false
	await scene_changed
	if not _check(await _wait_for(func() -> bool: return SAVES.match_info(SAVES.CHECKPOINT).get("chapter") == 2), "Chapter 2 did not write its own opening checkpoint."):
		return false
	if not _check(session.load_game(SAVES.CHECKPOINT).is_empty(), "Could not restore the Chapter 2 opening."):
		return false
	await scene_changed
	var narrows: Dictionary = session.economy
	var carried: Dictionary = narrows["ships"][0]
	if not _check(narrows["map"].has("campaign_narrows") and narrows["ships"].size() == 2
			and carried["campaign_unit"] == "fighter_marcus" and carried["campaign_hull_id"] == flagship_id
			and absf(float(carried["hp"]) - float(saved_fleet[0]["hp"])) < 0.1
			and carried["relic_missiles"] == 1 and carried["flagship_level"] == 2
			and carried["flagship_upgrades"] == ["test_upgrade"] and narrows["ships"][1]["campaign_hull_id"] == wing_id
			and not carried.has("regional_jump_sequence"), "Restored Chapter 2 did not preserve the fleet: %s" % [ECON.campaign_survivors(narrows)]):
		return false
	var home: int = narrows["map"]["campaign_narrows"]["home_system"]
	var dock: Vector2 = ECON.station_position(narrows, home, narrows["elapsed"])
	session.request_unit_orders([{"ids": [narrows["ships"][0]["id"]], "order": {"kind": "position", "target": home, "point": dock}}])
	session.request_time_speed(5)
	var agreement := func() -> bool: return session.economy.get("campaign_mission", {}).get("flags", {}).get("passage_agreed", false)
	if not _check(await _wait_for(agreement), "Chapter 2 did not reach Nadi."):
		return false
	var checkpoint: Dictionary = SAVES.load_match(SAVES.CHECKPOINT)
	if not _check(checkpoint.get("state", {}).get("campaign_mission", {}).get("flags", {}).get("passage_agreed", false), "Hailing Nadi did not checkpoint the escort."):
		return false
	if not _check(session.load_game(SAVES.CHECKPOINT).is_empty(), "Could not restore the escort checkpoint."):
		return false
	await scene_changed
	narrows = session.economy
	var radio: Dictionary = narrows["campaign_mission"]["radio_state"]
	var escorts: Array = narrows["ships"].filter(func(ship: Dictionary) -> bool: return ship.get("campaign_unit") == "narrows_escort")
	var freighters: Array = narrows["ships"].filter(func(ship: Dictionary) -> bool: return ship.get("campaign_unit") == "narrows_freighter")
	var staged_couriers: Array = narrows["ships"].filter(func(ship: Dictionary) -> bool:
		return ship.get("campaign_unit") == "narrows_courier" and ship["id"] == radio.get("narrows_courier_id") and ship.get("holding", false))
	if not _check(narrows["ships"].size() == 7 and escorts.size() == 2 and freighters.size() == 1
			and staged_couriers.size() == 1 and not radio.has("narrows_pursuer_id") and not radio.has("narrows_patrol_ids"),
			"The restored agreement failed to preserve the staged traffic or triggered a raid early."):
		return false
	session.request_time_speed(0)
	if not _check(await _wait_for(func() -> bool: return session.economy["time_speed"] == 0), "Could not pause the restored mission."):
		return false
	session.set_process(false)
	session.economy["match_result"] = {"reason": "campaign_failed", "team": 0, "winner": 0}
	if not _check(SAVES.save_match(SAVES.CHECKPOINT, chapter_one_checkpoint) and not session.can_retry_campaign_checkpoint()
			and session.retry_campaign_checkpoint() == "Checkpoint belongs to another mission." and session.campaign_preview_chapter == 2,
			"Retry accepted a different chapter's checkpoint."):
		return false
	if not _check(SAVES.save_match(SAVES.CHECKPOINT, checkpoint), "Could not restore the test checkpoint."):
		return false
	var path: String = SAVES.directory.path_join(SAVES.CHECKPOINT + ".solsave")
	var damaged := FileAccess.open(path, FileAccess.READ_WRITE)
	if not _check(damaged != null, "Could not open the checkpoint to simulate damage."):
		return false
	damaged.seek_end(-1)
	var last: int = damaged.get_8()
	damaged.seek_end(-1)
	damaged.store_8(last ^ 0xff)
	damaged.close()
	if not _check(session.can_retry_campaign_checkpoint() and session.retry_campaign_checkpoint() == "Save is damaged."
			and session.economy["match_result"].get("reason") == "campaign_failed", "A corrupt retry replaced the failed match."):
		return false
	session.economy["match_result"] = {"reason": "campaign_complete", "team": 1, "winner": 1}
	session._update_campaign_save()
	if not _check(session.campaign_progress().get("chapter") == 3 and session.next_campaign_briefing_chapter() == 0,
			"The last playable mission offered an unimplemented chapter."):
		return false
	session.set_process(true)
	session.leave_solo()
	await scene_changed
	if not _check(SAVES._write(SAVES.directory.path_join("campaign.solsave"), {"kind": "campaign"}, {"chapter": 2})
			and session.start_campaign(2), "Chapter-only legacy progress did not launch Chapter 2."):
		return false
	await scene_changed
	var legacy_fleet: Array = session.economy["ships"]
	var legacy_ok: bool = _check(legacy_fleet.size() == 1 and legacy_fleet[0]["campaign_unit"] == "fighter_marcus"
			and legacy_fleet[0]["relic_missiles"] == ECON.CAMPAIGN_MISSION.MISSILE_CAPACITY,
			"Legacy progress lost the original Chapter 2 starting loadout.")
	session.leave_solo()
	await scene_changed
	return legacy_ok
