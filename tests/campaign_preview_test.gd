extends SceneTree
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const DIALOGUE = preload("res://scripts/campaign_dialogue.gd")
const ECON = preload("res://scripts/economy_rules.gd")
const NOTICE_UI = preload("res://scripts/match_notice_ui.gd")

class ChatSessionStub extends Node:
	var phase: String = "match"
	var match_chat: Array = []
	var players: Dictionary = {}


func _initialize() -> void:
	assert(CAMPAIGN.COUNT == 8)
	assert(CAMPAIGN.scene_music_path({}).is_empty())
	assert(CAMPAIGN.scene_music_path({"music": "res://example.mp3"}) == "res://example.mp3")
	assert(CAMPAIGN.speaker_portrait("Narrator") == null)
	assert(CAMPAIGN.speaker_portrait("") == null)
	assert(CAMPAIGN.STANZAS.size() == 7)
	assert(CAMPAIGN.TITLES.size() == 8)
	assert(CAMPAIGN.SPLASH_FALLBACKS.size() == 8)
	assert(CAMPAIGN.splash_illustration(0) == null)
	for chapter in range(1, 9):
		assert(CAMPAIGN.splash_illustration(chapter) != null)
	assert(CAMPAIGN.CREDIT == "A poem by OpenAI GPT6.2, Earth year 2026")
	assert(CAMPAIGN.poem(8) == "\n\n".join(PackedStringArray(CAMPAIGN.STANZAS)))
	assert(CAMPAIGN.poem(0).is_empty() and CAMPAIGN.beats(9, true).is_empty())
	var beat_ids: Dictionary = {}
	for chapter in range(1, 9):
		for ending in [false, true]:
			for entry in CAMPAIGN.beats(chapter, ending):
				var beat_id: String = str(entry["id"])
				assert(not beat_id.is_empty() and not beat_ids.has(beat_id))
				beat_ids[beat_id] = true
				assert(not str(entry["prose"]).is_empty() or not str(entry["dialogue"]).is_empty())
				if not str(entry["dialogue"]).is_empty():
					assert(not str(entry["dialogue_speaker"]).is_empty())
				if chapter < 8 or not ending:
					assert(str(entry["dialogue_speaker"]) != "EVA")
	var finale: Array = CAMPAIGN.beats(8, true)
	assert(finale[-1]["dialogue"] == "Welcome, Commander.")
	assert(finale[-1]["audio"] == "res://assets/audio/eva/welcome.mp3")
	for chapter in range(1, 9):
		if chapter < 8:
			assert(CAMPAIGN.poem(chapter) == CAMPAIGN.STANZAS[chapter - 1])
		assert(not CAMPAIGN.beats(chapter, false).is_empty())
		assert(not CAMPAIGN.beats(chapter, true).is_empty())
		if chapter == 1:
			continue
		var state: Dictionary = {"map": {"campaign_preview_chapter": chapter}, "teams": {1: 1}, "elapsed": 4.9, "match_result": {}, "time_speed": 1}
		assert(not ECON.update_match_outcome(state))
		assert(state["match_result"].is_empty())
		state["elapsed"] = 5.0
		assert(ECON.update_match_outcome(state))
		assert(state["match_result"]["winner"] == 1 and state["match_result"]["reason"] == "campaign_preview")
		assert(state["time_speed"] == 0)
		assert(not ECON.update_match_outcome(state))
	assert(CAMPAIGN.story_pages(1, false).size() == 3)
	assert(CAMPAIGN.story_pages(1, true).size() == 1)
	for chapter in range(1, 9):
		for ending in [false, true]:
			var pages: Array = CAMPAIGN.story_pages(chapter, ending)
			assert(pages.size() >= 1 and pages.size() <= 5)
			for page in pages:
				assert(not page["lines"].is_empty())
	_test_dialogue()
	_test_mission()
	_test_runner()
	_test_campaign_chat()
	print("Campaign preview content and authority mission outcomes passed.")
	quit()

func _test_mission() -> void:
	var spec: Dictionary = ECON.CAMPAIGN_MISSION.definition(1)
	assert(spec["opponents"].is_empty())
	var map_data: Dictionary = ECON.MAP.campaign_expedition(8101, spec["settings"])
	assert(map_data["points"].size() == 8 and map_data["regions"].size() == 2 and map_data["gates"].size() == 2)
	assert(map_data["names"][0] == "Meridian" and map_data["campaign_route"]["survey_systems"].size() == 3)
	assert(map_data == ECON.MAP.campaign_expedition(8101, spec["settings"]))
	map_data["campaign_preview_chapter"] = 1
	var ordered: Array[int] = [1]
	var state: Dictionary = ECON.create(map_data, {1: {"team": 1}}, ordered)
	ECON.initialize_conquest(state)
	ECON.initialize_diplomacy(state)
	state["time_speed"] = 1
	state["match_result"] = {}
	ECON.initialize_campaign_mission(state)
	var mission: Dictionary = state["campaign_mission"]
	assert(state["galactic_credits"][1] == 1500.0 and state["ai_players"].is_empty())
	assert(mission["messages"].size() == 2)
	assert(state["ships"].size() == 4)
	assert(not ECON.update_match_outcome(state))
	# A premature discovery, rival or dead Scout cannot satisfy the chain.
	var route: Dictionary = map_data["campaign_route"]
	var own: Dictionary = state["explored"][1]
	own["gates"] = {}
	state["explored"][2] = {"gates": {0: true}}
	var home: Dictionary = state["planets"][0]
	assert(ECON.enqueue(state, 1, 0, "economy", "Metals"))
	assert(home["buildings"].get("Metals", 0) == 0)
	# Complete real paid queue jobs via the same authority completion hook.
	ECON._finish(state, 0, home, home["queue"][0])
	assert(ECON.update_match_outcome(state))
	assert(mission["objectives"][0]["status"] == "complete")
	assert(ECON.enqueue(state, 1, 0, "yard_upgrade", "0"))
	ECON._finish(state, 0, home, home["queue"][0])
	assert(ECON.update_match_outcome(state))
	assert(mission["objectives"][2]["status"] == "active")
	state["elapsed"] = 61.0
	assert(ECON.update_match_outcome(state))
	assert(mission["messages"].back()["line_id"] == DIALOGUE.event(1, "stall")["id"])
	assert(not ECON.update_match_outcome(state))
	assert(ECON.enqueue(state, 1, 0, "scout"))
	ECON._finish(state, 0, home, home["queue"][0])
	assert(ECON.update_match_outcome(state))
	assert(mission["objectives"][2]["status"] == "complete")
	var scout: Dictionary = state["ships"].back()
	assert(scout["kind"] == "scout")
	scout["hp"] = 0.0
	assert(ECON.update_match_outcome(state))
	assert(mission["messages"].back()["line_id"] == DIALOGUE.event(1, "loss")["id"])
	assert(not ECON.update_match_outcome(state))
	assert(ECON.enqueue(state, 1, 0, "scout"))
	ECON._finish(state, 0, home, home["queue"][0])
	scout = state["ships"].back()
	for index in route["survey_systems"].slice(0, 2):
		own["planets"][index] = true
	assert(ECON.update_match_outcome(state))
	assert(mission["objectives"][4]["status"] == "active")
	assert(not ECON.update_match_outcome(state))
	own["gates"][0] = true
	assert(ECON.update_match_outcome(state))
	assert(mission["objectives"][5]["status"] == "active" and state["match_result"].is_empty())
	# Arrival requires a real transit sequence, not just knowledge or position.
	scout["position"] = map_data["regions"][1]["center"]
	assert(not ECON.update_match_outcome(state))
	scout["regional_jump_sequence"] = 1
	assert(ECON.update_match_outcome(state))
	assert(state["match_result"]["reason"] == "campaign_complete")
	assert(mission["flags"]["route_surveyed"] and state["time_speed"] == 0)
	assert(mission["messages"].back()["line_id"] == DIALOGUE.event(1, "success")["id"])
	var count: int = mission["messages"].size()
	assert(not ECON.update_match_outcome(state) and mission["messages"].size() == count)
	var retry: Dictionary = {"map": {"campaign_preview_chapter": 1}, "teams": {1: 1}, "planets": [], "ships": [{"owner": 1, "kind": "colony_ship", "hp": 100}], "elapsed": 100.0, "match_result": {}, "time_speed": 1}
	ECON.initialize_campaign_mission(retry)
	assert(not ECON.update_match_outcome(retry))
	retry["ships"].clear()
	assert(ECON.update_match_outcome(retry))
	assert(retry["match_result"]["reason"] == "campaign_failed")
	assert(retry["campaign_mission"]["messages"].back()["line_id"] == DIALOGUE.event(1, "failure")["id"])
	assert(not ECON.update_match_outcome(retry))
	var ordinary: Dictionary = {"map": {}}
	ECON.initialize_campaign_mission(ordinary)
	assert(not ordinary.has("campaign_mission"))

func _test_runner() -> void:
	var runner = ECON.CAMPAIGN_MISSION
	assert(runner.definition(0).is_empty() and runner.definition(9).is_empty())
	var spec: Dictionary = {"chapter": 1, "objectives": [
		{"id": "first", "text": "First", "metric": "a", "target": 2.0, "actions": [{"kind": "flag", "id": "first_done"}]},
		{"id": "second", "text": "Second", "metric": "b", "target": 1.0, "requires": ["first"]},
		{"id": "bonus", "text": "Bonus", "metric": "c", "target": 1.0, "optional": true}
	]}
	var mission: Dictionary = runner.begin(spec)
	assert(not runner.advance(mission, {"b": 1}))
	assert(mission["objectives"][1]["status"] == "locked")
	assert(not runner.advance(mission, {"a": 1}))
	assert(float(mission["objectives"][0]["progress"]) == 1.0)
	assert(runner.advance(mission, {"a": 2, "b": 1}))
	assert(mission["status"] == "complete")
	assert(mission["flags"]["first_done"])
	assert(mission["objectives"][2]["status"] == "active")
	assert(not runner.advance(mission, {"c": 1}))
	assert(runner.begin(spec)["flags"].is_empty())
	assert(spec["objectives"][0].get("status", "") == "")

func _test_dialogue() -> void:
	var ids: Dictionary = {}
	var live_count: int = 0
	for chapter in range(1, 9):
		assert(not DIALOGUE.briefing(chapter).is_empty())
		var keys: Dictionary = {}
		for entry in DIALOGUE.events(chapter):
			var line_id: String = str(entry["id"])
			assert(not ids.has(line_id) and not keys.has(entry["key"]))
			ids[line_id] = true
			keys[entry["key"]] = true
			assert(not str(entry["text"]).is_empty() and not str(entry["speaker"]).is_empty())
			assert(entry["speaker"] != "EVA")
			var action: Dictionary = DIALOGUE.live_action(chapter, entry["key"])
			if entry["status"] == "live":
				assert(action["line_id"] == line_id)
				live_count += 1
			else:
				assert(action.is_empty())
			if str(entry["trigger"]).begins_with("after:"):
				assert(keys.has(str(entry["trigger"]).trim_prefix("after:")))
		assert(keys.has("arrival") and keys.has("success") and keys.has("failure") and keys.has("retry"))
	assert(live_count == 13)
	assert(DIALOGUE.events(0).is_empty() and DIALOGUE.live_action(9, "arrival").is_empty())

func _test_campaign_chat() -> void:
	var fake_session := ChatSessionStub.new()
	var canvas := Control.new()
	var overlay := Control.new()
	canvas.add_child(overlay)
	var notices := NOTICE_UI.new()
	notices.build(canvas, overlay, fake_session, 40.0, 370.0, func() -> int: return 1, func(_player: int) -> int: return 1, func(_alert: Dictionary) -> void: pass)
	var runner = ECON.CAMPAIGN_MISSION
	var mission: Dictionary = runner.begin(runner.definition(1))
	var state: Dictionary = {"campaign_mission": mission}
	notices.sync_history({"map": {}}, {})
	notices.sync_history(state, {})
	# Snapshot receipt alone must not display a line before its playback.
	assert(notices.notice_history.is_empty())
	for message in mission["messages"]:
		notices.post_campaign_message(1, message)
	assert(notices.notice_history.size() == 2)
	assert(notices.notice_history[0]["text"].begins_with("Sable: "))
	assert(notices.notice_history[1]["text"].begins_with("Marcus: "))
	assert(notices.notifications.is_empty())
	for message in mission["messages"]:
		notices.post_campaign_message(1, message)
	assert(notices.notice_history.size() == 2)
	fake_session.match_chat.append({"sender": 1, "sender_color": 1, "received_ms": Time.get_ticks_msec(), "text": "Player: test"})
	notices.sync_history(state, {})
	assert(notices.notice_history.size() == 3)
	assert(notices.notice_history.back()["text"] == "Player: test")
	notices.clear_history()
	for message in mission["messages"]:
		notices.post_campaign_message(1, message)
	notices.sync_history(state, {})
	assert(notices.notice_history.is_empty())
	canvas.free()
	fake_session.free()
