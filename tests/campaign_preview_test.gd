extends SceneTree
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const DIALOGUE = preload("res://scripts/campaign_dialogue.gd")
const ECON = preload("res://scripts/economy_rules.gd")
const TRAILS = preload("res://scripts/logistics_view.gd")
const NOTICE_UI = preload("res://scripts/match_notice_ui.gd")

class ChatSessionStub extends Node:
	var phase: String = "match"
	var match_chat: Array = []
	var players: Dictionary = {}


func _initialize() -> void:
	assert(CAMPAIGN.COUNT == 8)
	assert(CAMPAIGN.scene_music_path({}).is_empty())
	assert(CAMPAIGN.scene_music_path({"music": "res://example.mp3"}) == "res://example.mp3")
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
	_test_neutral_follow()
	_test_convoy_flight()
	_test_historical_trail()
	_test_runner()
	_test_campaign_chat()
	print("Campaign preview content and authority mission outcomes passed.")
	quit()

func _test_mission() -> void:
	var spec: Dictionary = ECON.CAMPAIGN_MISSION.definition(1)
	var map_data: Dictionary = ECON.MAP.campaign_expedition(8101, spec["settings"])
	assert(map_data["points"].size() == 8 and map_data["regions"].size() == 2 and map_data["gates"].size() == 2)
	map_data["campaign_preview_chapter"] = 1
	var ordered: Array[int] = [1]
	var state: Dictionary = ECON.create(map_data, {1: {"team": 1}}, ordered)
	ECON.initialize_conquest(state)
	ECON.initialize_diplomacy(state)
	state["time_speed"] = 1
	state["match_result"] = {}
	ECON.initialize_campaign_mission(state)
	assert(state["galactic_credits"][1] == 1500.0 and state["ai_players"].is_empty())
	assert(state["planets"][0]["owner"] == 2 and state["ships"].size() == 1)
	assert(state["ships"][0]["kind"] == "scout" and state["ships"][0]["owner"] == 1)
	assert(state["ships"][0]["campaign_unit"] == "scout_marcus")
	assert(ECON.campaign_unit_definition(state["ships"][0])["name"] == "Scout - Marcus")
	assert(not ECON.campaign_unit_disbandable(state["ships"][0]))
	assert(ECON.campaign_unit_disbandable({"kind": "scout"}))
	assert(not ECON.SHIP_KINDS.has("scout_marcus"))
	assert(ECON.base_galactic_income(state, 1) == 0.0)
	assert(not ECON.campaign_allows(state, 1, "construction"))
	assert(not ECON.authority_operation_for(state, 1, 0, "scout", ""))
	assert(not ECON.authority_diplomacy_for(state, 1, "declare_war", 2, true))
	assert(not ECON.authority_disband_for(state, 1, [state["ships"][0]["id"]]))
	state["campaign_mission"]["capabilities"]["combat"] = true
	assert(not ECON.authority_disband_for(state, 1, [state["ships"][0]["id"]]))
	state["campaign_mission"]["capabilities"]["combat"] = false
	var route: Dictionary = map_data["campaign_route"]
	var own: Dictionary = state["explored"][1]
	var sites: Array = route["survey_systems"]
	var scout: Dictionary = state["ships"][0]
	var objective: Dictionary = state["campaign_mission"]["objectives"][0]
	for index in sites:
		own["planets"][index] = true
	ECON.update_match_outcome(state)
	assert(objective["progress"] == 0.0)
	scout["position"] = map_data["points"][sites[2]]
	ECON.update_match_outcome(state)
	assert(objective["progress"] == 0.0)
	for i in range(sites.size()):
		scout["position"] = map_data["points"][sites[i]]
		ECON.update_match_outcome(state)
		assert(objective["progress"] == float(i + 1))
		ECON.update_match_outcome(state)
		assert(objective["progress"] == float(i + 1))
	assert(objective["status"] == "complete")
	# Spawn once, and require actual proximity before the neutral transport follows.
	scout["position"] = map_data["points"][int(route["home_system"])]
	ECON.update_match_outcome(state)
	assert(state["ships"].size() == 2)
	var transport: Dictionary = state["ships"][1]
	assert(transport["campaign_unit"] == "rescue_transport" and transport["owner"] == 2)
	assert(float(transport["hp"]) < ECON.hull_max_hp(transport))
	assert(not state["campaign_mission"]["flags"].get("rescue_contacted", false))
	ECON.update_match_outcome(state)
	assert(state["ships"].size() == 2)
	scout["position"] = transport["position"]
	ECON.update_match_outcome(state)
	assert(state["campaign_mission"]["flags"]["rescue_contacted"])
	assert(state["ships"].size() == 3)
	var scavenger: Dictionary = state["ships"][2]
	assert(scavenger["campaign_unit"] == "rescue_scavenger" and scavenger["owner"] == ECON.PIRATE_OWNER)
	assert(scavenger["pirate_target"] == transport["id"])
	assert(ECON.empires_hostile(state, 1, ECON.PIRATE_OWNER))
	assert(ECON.empires_hostile(state, 2, ECON.PIRATE_OWNER))
	assert(ECON._pirate_faction_aggressive(state, int(scavenger["id"])))
	assert(ECON._campaign_scavenger_prey(state, scavenger)["id"] == transport["id"])
	ECON.update_match_outcome(state)
	assert(state["ships"].size() == 3)
	# Losing the transport before reaching safety fails rather than respawning it.
	var lost: Dictionary = state.duplicate(true)
	lost["ships"][1]["hp"] = 0.0
	assert(ECON.update_match_outcome(lost))
	assert(lost["match_result"]["reason"] == "campaign_failed")
	assert(transport["unit_order"]["kind"] == "follow" and transport["unit_order"]["target"] == scout["id"])
	var dock: Vector2 = ECON.station_position(state, int(route["home_system"]), float(state["elapsed"]))
	scout["position"] = dock
	ECON.update_match_outcome(state)
	assert(not state["campaign_mission"]["flags"].get("rescue_finished", false))
	transport["position"] = dock
	ECON.update_match_outcome(state)
	assert(state["campaign_mission"]["flags"]["rescue_finished"])
	assert(transport.get("holding", false))
	assert(ECON._campaign_scavenger_prey(state, scavenger).is_empty())
	own["gates"] = {int(route["gate"]): true}
	ECON.update_match_outcome(state)
	scout["position"] = map_data["regions"][1]["center"]
	assert(not ECON.update_match_outcome(state))
	scout["regional_jump_sequence"] = 1
	assert(ECON.update_match_outcome(state))
	assert(state["match_result"]["reason"] == "campaign_complete")
	var retry: Dictionary = {"map": {"campaign_preview_chapter": 1}, "teams": {1: 1}, "planets": [], "ships": [], "elapsed": 100.0, "match_result": {}, "time_speed": 1}
	ECON.initialize_campaign_mission(retry)
	assert(ECON.update_match_outcome(retry))
	assert(retry["match_result"]["reason"] == "campaign_failed")
	assert(ECON.campaign_allows({}, 1, "construction"))

func _test_neutral_follow() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2}, "diplomacy": {}, "elapsed": 0.0}
	var scout: Dictionary = {"id": 11, "owner": 1}
	var transport: Dictionary = {"id": 12, "owner": 2, "kind": "ship"}
	var ref: Dictionary = {"kind": "ship", "owner": 2, "entity": transport}
	var refs: Dictionary = {12: ref}
	assert(ECON.move_follow_target(state, 1, ref))
	assert(ECON._valid_follow_target(state, scout, 12, refs))
	assert(not ECON._valid_follow_target(state, scout, 12, refs, true))
	transport["unit_order"] = {"kind": "follow", "target": 11}
	refs[11] = {"kind": "ship", "owner": 1, "entity": scout}
	assert(not ECON._valid_follow_target(state, scout, 12, refs))
	transport.erase("unit_order")
	state["diplomacy"][Vector2i(1, 2)] = {"relation": ECON.DIPLO_WAR}
	assert(not ECON.move_follow_target(state, 1, ref))
	assert(not ECON._valid_follow_target(state, scout, 12, refs))
	state["diplomacy"][Vector2i(1, 2)] = {"relation": ECON.DIPLO_ALLIED}
	assert(ECON._valid_follow_target(state, scout, 12, refs, true))
	print("PASS: neutral Move-follow, hostile rejection, guard permissions and cycle rejection")

func _test_convoy_flight() -> void:
	var spec: Dictionary = ECON.CAMPAIGN_MISSION.definition(1)
	var map_data: Dictionary = ECON.MAP.campaign_expedition(8101, spec["settings"])
	map_data["campaign_preview_chapter"] = 1
	var ordered: Array[int] = [1]
	var state: Dictionary = ECON.create(map_data, {1: {"team": 1}}, ordered)
	ECON.initialize_conquest(state)
	ECON.initialize_diplomacy(state)
	state["time_speed"] = 1
	state["match_result"] = {}
	ECON.initialize_campaign_mission(state)
	var scout: Dictionary = state["ships"][0]
	var sites: Array = map_data["campaign_route"]["survey_systems"]
	var row: Dictionary = state["campaign_mission"]["objectives"][0]
	for i in range(sites.size()):
		var point: Vector2 = map_data["points"][sites[i]]
		var graph: Dictionary = ECON.military_graph(state)
		var anchor: int = ECON.patrol_node(state, graph, 1, point)
		assert(anchor >= 0)
		assert(ECON.authority_unit_orders_for(state, 1, [{"ids": [scout["id"]], "order": {"kind": "position", "target": anchor, "point": point, "move_only": true}}], false))
		for tick in range(600):
			ECON.advance_authority_substep(state, 0.25)
			if int(row["progress"]) > i:
				break
		assert(int(row["progress"]) == i + 1)
	print("PASS: live convoy trail navigation")

func _test_historical_trail() -> void:
	var data: Dictionary = ECON.MAP.campaign_expedition(8101, ECON.CAMPAIGN_MISSION.definition(1)["settings"])
	var route: Dictionary = data["campaign_route"]
	var legs: Array = route["trail_legs"]
	assert(legs.size() == route["survey_systems"].size())
	assert(legs[0][0] == data["points"][route["home_system"]])
	for i in range(legs.size()):
		assert(legs[i][-1] == data["points"][route["survey_systems"][i]])
		if i > 0:
			assert(legs[i][0] == legs[i - 1][-1])
	var view = TRAILS.new()
	var first: ImageTexture = view.historical_trail(legs, 1, data["size"], Color.GOLD)
	assert(first == view.historical_trail(legs, 1, data["size"], Color.GOLD))
	var all: ImageTexture = view.historical_trail(legs, 3, data["size"], Color.GOLD)
	var first_image: Image = first.get_image()
	var all_image: Image = all.get_image()
	var first_count: int = 0
	var all_count: int = 0
	for y in range(first_image.get_height()):
		for x in range(first_image.get_width()):
			if first_image.get_pixel(x, y).a > 0.0:
				first_count += 1
				assert(all_image.get_pixel(x, y) == first_image.get_pixel(x, y))
			if all_image.get_pixel(x, y).a > 0.0:
				all_count += 1
	assert(first_count > 0 and all_count > first_count)
	print("PASS: persistent progressive historical traffic raster")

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
	assert(live_count == 11)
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
