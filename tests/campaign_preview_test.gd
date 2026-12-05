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
	var state: Dictionary = {"map": {"campaign_preview_chapter": 1, "gates": [{}]}, "teams": {1: 1, 2: 2}, "planets": [{"owner": 1, "station": {"hp": 100}}], "ships": [], "explored": {}, "fog_of_war": true, "elapsed": 90.0, "match_result": {}, "time_speed": 1}
	ECON.initialize_campaign_mission(state)
	assert(not ECON.update_match_outcome(state))
	assert(state["match_result"].is_empty())
	# Enemy hulls do not count. Own Scout completes first objective only.
	state["ships"].append({"owner": 2, "kind": "scout"})
	assert(not ECON.update_match_outcome(state))
	state["ships"].append({"owner": 1, "kind": "scout"})
	assert(ECON.update_match_outcome(state))
	assert(state["campaign_mission"]["objectives"][0]["status"] == "complete")
	assert(state["campaign_mission"]["objectives"][1]["status"] == "active")
	assert(state["match_result"].is_empty())
	assert(not ECON.update_match_outcome(state))
	assert(state["campaign_mission"]["messages"].size() == 1)
	assert(state["campaign_mission"]["messages"][0]["line_id"] == DIALOGUE.event(1, "scout")["id"])
	# Opponent's discovery does not count.
	state["explored"][2] = {"gates": {0: true}}
	assert(not ECON.update_match_outcome(state))
	state["explored"][1] = {"gates": {0: true}}
	assert(ECON.update_match_outcome(state))
	assert(state["match_result"]["reason"] == "campaign_complete")
	assert(state["campaign_mission"]["flags"]["route_surveyed"])
	assert(state["campaign_mission"]["messages"].size() == 2)
	assert(state["time_speed"] == 0)
	assert(not ECON.update_match_outcome(state))
	var retry: Dictionary = {"map": {"campaign_preview_chapter": 1}, "teams": {1: 1}, "planets": [], "ships": [{"owner": 1, "kind": "colony_ship"}], "elapsed": 100.0, "match_result": {}, "time_speed": 1}
	ECON.initialize_campaign_mission(retry)
	assert(not ECON.update_match_outcome(retry))
	retry["ships"].clear()
	assert(ECON.update_match_outcome(retry))
	assert(retry["match_result"]["reason"] == "campaign_failed")
	assert(retry["campaign_mission"]["flags"].is_empty())
	assert(retry["time_speed"] == 0)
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
	assert(live_count == 2)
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
	# Ordinary matches and initial campaign snapshots have no story messages.
	notices.sync_history({"map": {}}, {})
	notices.sync_history(state, {})
	assert(notices.notice_history.is_empty())
	# Two authority messages can arrive in one publication. Preserve order.
	assert(runner.advance(mission, {"scouts": 1, "gates": 1, "viable": true}))
	notices.sync_history(state, {})
	assert(notices.notice_history.size() == 2)
	var scout: Dictionary = DIALOGUE.event(1, "scout")
	var gate: Dictionary = DIALOGUE.event(1, "gate")
	assert(notices.notice_history[0]["text"] == "%s: %s" % [scout["speaker"], scout["text"]])
	assert(notices.notice_history[1]["text"] == "%s: %s" % [gate["speaker"], gate["text"]])
	assert(notices.notifications.is_empty())
	# Republished snapshots or unrelated player chat must not replay dialogue.
	# Both streams share the same history.
	notices.sync_history(state.duplicate(true), {})
	assert(notices.notice_history.size() == 2)
	fake_session.match_chat.append({"sender": 1, "sender_color": 1, "received_ms": Time.get_ticks_msec(), "text": "Player: test"})
	notices.sync_history(state, {})
	assert(notices.notice_history.size() == 3)
	assert(notices.notice_history.back()["text"] == "Player: test")
	notices.clear_history()
	notices.sync_history(state, {})
	assert(notices.notice_history.is_empty())
	canvas.free()
	fake_session.free()
