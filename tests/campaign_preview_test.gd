extends SceneTree
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const DIALOGUE = preload("res://scripts/campaign_dialogue.gd")
const ECON = preload("res://scripts/economy_rules.gd")
const TRAILS = preload("res://scripts/logistics_view.gd")
const NOTICE_UI = preload("res://scripts/match_notice_ui.gd")
const PLAYTEST = preload("res://tests/campaign_playtest.gd")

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
		if chapter <= ECON.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS:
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
	_test_convoy_flight(_test_gate_evacuation())
	_test_narrows_sortie()
	_test_historical_trail()
	_test_runner()
	_test_campaign_chat()
	_test_playtest_timing()
	print("Campaign preview content and authority mission outcomes passed.")
	quit()

func _test_playtest_timing() -> void:
	var attempt := PLAYTEST.Attempt.new(2, 1000)
	var recovered := [{"status": "complete", "id": "recover_wreck"}]
	attempt.sample(1000, 1, true, [])
	attempt.sample(300_000, 0, true, recovered)
	attempt.sample(350_000, 1, false, recovered)
	attempt.sample(400_000, 1, true, recovered)
	attempt.sample(700_999, 1, true, recovered)
	assert(not attempt.report("campaign_complete")["within_target"], "Under 10 active minutes must not qualify.")
	attempt.sample(701_000, 1, true, recovered)
	var result: Dictionary = attempt.report("campaign_complete")
	assert(result["within_target"] and result["active_ms"] == 600_000 and result["objectives_ms"] == {"recover_wreck": 299_000},
		"Pauses and loss of focus must not count, and the first objective timestamp must be retained.")
	attempt.sample(1_301_000, 1, true, recovered)
	assert(attempt.report("campaign_complete")["within_target"], "20 active minutes is within the target.")
	attempt.sample(1_301_001, 1, true, recovered)
	assert(not attempt.report("campaign_complete")["within_target"], "Over 20 active minutes must not qualify.")
	var accelerated := PLAYTEST.Attempt.new(1, 0)
	accelerated.sample(0, 1, true, [])
	accelerated.sample(900_000, 2, true, [])
	assert(not accelerated.report("campaign_complete")["eligible"], "A speed-up must invalidate an otherwise in-range finish.")

func _test_mission() -> void:
	var map_data: Dictionary = _legacy_expedition()
	var state: Dictionary = _create_expedition(map_data)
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

func _legacy_expedition() -> Dictionary:
	var data: Dictionary = ECON.MAP.campaign_expedition(8101, ECON.CAMPAIGN_MISSION.definition(1)["settings"])
	data.erase("nebulae")
	data["gates"].resize(2)
	for gate in data["gates"]:
		gate.erase("name")
		gate.erase("uncharted")
	var systems: Array = data["regions"][0]["systems"]
	var legs: Array = []
	for i in range(1, systems.size()):
		legs.append([data["points"][systems[i - 1]], data["points"][systems[i]]])
	data["campaign_route"] = {"home_system": systems[0], "survey_systems": systems.slice(1), "trail_legs": legs, "gate": 0, "destination_region": 1}
	return data

func _create_expedition(map_data: Dictionary, chapter: int = 1) -> Dictionary:
	map_data["campaign_preview_chapter"] = chapter
	var ordered: Array[int] = [1]
	var state: Dictionary = ECON.create(map_data, {1: {"team": 1}}, ordered)
	ECON.initialize_conquest(state)
	ECON.initialize_diplomacy(state)
	state["time_speed"] = 1
	state["match_result"] = {}
	ECON.initialize_campaign_mission(state)
	return state

func _flight_order(state: Dictionary, point: Vector2, append: bool = false) -> bool:
	var anchor: int = ECON.patrol_node(state, ECON.military_graph(state), 1, point)
	return anchor >= 0 and ECON.authority_unit_orders_for(state, 1, [{"ids": [state["ships"][0]["id"]], "order": {"kind": "position", "target": anchor, "point": point, "move_only": true}}], append)

func _test_gate_evacuation() -> Dictionary:
	var spec: Dictionary = ECON.CAMPAIGN_MISSION.definition(1)
	var state: Dictionary = _create_expedition(ECON.MAP.campaign_expedition(spec["seed"], spec["settings"]))
	var mission: Dictionary = state["campaign_mission"]
	var radio: Dictionary = mission["radio_state"]
	var transport: Dictionary = state["ships"][1]
	var home: int = state["map"]["campaign_route"]["home_system"]
	var dock: Vector2 = ECON.station_position(state, home, state["elapsed"])
	var depart := {"ids": [transport["id"]], "order": {"kind": "position", "target": home, "point": dock, "move_only": true}}
	for tick in range(40):
		ECON.advance_authority_substep(state, 0.1)
	assert(not radio.has("evacuation_raiders") and mission["objectives"][1]["status"] == "locked")
	var exposed: Dictionary = state.duplicate(true)
	assert(ECON.authority_unit_orders_for(exposed, 1, [depart], false))
	assert(_wait_for_flight(exposed, func() -> bool: return exposed["match_result"].get("reason") == "campaign_failed"),
		"An unscreened transport escaped both gate raiders.")
	var guard := {"ids": radio["evacuation_loans"].slice(1), "order": {"kind": "follow", "target": transport["id"], "guard": true}}
	assert(ECON.authority_unit_orders_for(state, 1, [guard, depart], false))
	assert(_wait_for_flight(state, func() -> bool: return mission["flags"].has("evacuation_safe")),
		"The escort wing could not bring the transport in. HP: %s; result: %s" % [transport["hp"], state["match_result"]])
	assert(transport["owner"] == 2 and mission["objectives"][1]["status"] == "active")
	assert(ECON.campaign_survivors(state).size() == 1 and not ECON.authority_unit_orders_for(state, 1, [depart], false),
		"Meridian's loaned hulls remained in the player's fleet.")
	print("PASS: gate evacuation from live orders, exposed loss and return of the loaned wing (%.1f simulated seconds)" % state["elapsed"])
	return state

func _campaign_ship(state: Dictionary, unit: String) -> Dictionary:
	for ship: Dictionary in state["ships"]:
		if ship.get("campaign_unit") == unit:
			return ship
	return {}

func _test_convoy_flight(state: Dictionary) -> void:
	var map_data: Dictionary = state["map"]
	var route: Dictionary = map_data["campaign_route"]
	var scout: Dictionary = state["ships"][0]
	var boost: Array = [{"ids": [scout["id"]], "order": {"kind": "engine_boost"}}]
	assert(not ECON.authority_unit_orders_for(state, 1, boost, false))
	assert(_flight_order(state, route["beacon"]))
	for tick in range(600):
		ECON.advance_authority_substep(state, 0.1)
		if not _campaign_ship(state, "rescue_transport").is_empty():
			break
	assert(not _campaign_ship(state, "rescue_transport").is_empty())
	assert(_flight_order(state, route["search_center"]))
	for tick in range(600):
		ECON.advance_authority_substep(state, 0.1)
		if ECON.team_vision(state, 1).has(ECON.vision_cell(route["transport"])):
			break
	assert(ECON.team_vision(state, 1).has(ECON.vision_cell(route["transport"])))
	assert(_flight_order(state, route["transport"]))
	for tick in range(600):
		ECON.advance_authority_substep(state, 0.1)
		if int(state["time_speed"]) == 0:
			break
	assert(int(state["time_speed"]) == 0 and not _campaign_ship(state, "rescue_scavenger").is_empty(), "Rescue did not pause before the encounter.")
	assert(ECON.engine_boost_available(state, scout))
	assert(not ECON.authority_unit_orders_for(state, 1, boost, true))
	for shortcut in [false, true]:
		var flight: Dictionary = state.duplicate(true)
		var pilot: Dictionary = flight["ships"][0]
		var transport: Dictionary = _campaign_ship(flight, "rescue_transport")
		var raider: Dictionary = _campaign_ship(flight, "rescue_scavenger")
		var dock: Vector2 = ECON.station_position(flight, route["home_system"], flight["elapsed"])
		var home: Vector2 = map_data["points"][route["home_system"]]
		var axis: Vector2 = home.direction_to(route["transport"])
		var cloud: Vector2 = map_data["nebulae"][0]["center"]
		assert(_flight_order(flight, cloud if shortcut else cloud + axis.orthogonal() * 1750.0))
		assert(_flight_order(flight, dock, true))
		assert(ECON.authority_unit_orders_for(flight, 1, boost, false))
		assert(int(flight["time_speed"]) == 1)
		assert(is_equal_approx(float(pilot["engine_boost_until"]) - float(flight["elapsed"]), 10.0))
		assert(transport.get("engine_boost_until", 0.0) == pilot["engine_boost_until"])
		assert(not ECON.authority_unit_orders_for(flight, 1, boost, false))
		var entered: bool = false
		var transport_entered: bool = false
		var lost_contact_in_cloud: bool = false
		var disengaged_at: String = "still hunting"
		var peak_speed: float = 0.0
		for tick in range(1250):
			var was_hunting: bool = raider["pirate_phase"] == "hunt"
			ECON.advance_authority_substep(flight, 0.1)
			entered = entered or ECON.hull_in_nebula(flight, pilot)
			transport_entered = transport_entered or ECON.hull_in_nebula(flight, transport)
			if float(flight["elapsed"]) <= float(pilot["engine_boost_until"]) + ECON.EPS:
				peak_speed = maxf(peak_speed, (pilot.get("motion_velocity", Vector2.ZERO) as Vector2).length())
			if was_hunting and raider["pirate_phase"] == "retreat":
				lost_contact_in_cloud = (ECON.hull_in_nebula(flight, raider) or ECON.hull_in_nebula(flight, transport)) and (transport["position"] as Vector2).distance_to(route["transport"]) < ECON.CAMPAIGN_MISSION.ESCAPE_PURSUIT_LEASH - 100.0
				disengaged_at = "range %.0f, travel %.0f, cloud (raider %s, transport %s)" % [(raider["position"] as Vector2).distance_to(transport["position"]), (transport["position"] as Vector2).distance_to(route["transport"]), ECON.hull_in_nebula(flight, raider), ECON.hull_in_nebula(flight, transport)]
			if bool(flight["campaign_mission"]["flags"].get("rescue_finished", false)) or not flight["match_result"].is_empty():
				break
		assert(entered == shortcut and transport_entered == shortcut, "Flight did not follow the intended route.")
		assert(flight["campaign_mission"]["flags"].get("rescue_finished", false), "Escort failed (shortcut: %s, HP: %s, %s, raider: %s, positions: %s, %s, dock: %s)." % [shortcut, pilot["hp"], transport["hp"], raider["pirate_phase"], pilot["position"], transport["position"], dock])
		assert(peak_speed > ECON.base_ship_speed("scout") * ECON.CRUISE_SPEED_MULTIPLIER, "Boost did not increase the real speed ceiling.")
		assert(lost_contact_in_cloud == shortcut, "Unexpected pursuit outcome on shortcut %s: %s." % [shortcut, disengaged_at])
		if not shortcut:
			_test_gateway_blockade(flight, pilot, transport, raider)
			print("Chapter 1 scripted route: %.1f simulated seconds through victory." % flight["elapsed"])
	print("PASS: beacon, distress search, pause, Engine Boost, and both escort routes with real flight orders")

func _fly_until(state: Dictionary, point: Vector2, ready: Callable) -> bool:
	if not _flight_order(state, point):
		return false
	return _wait_for_flight(state, ready)

func _wait_for_flight(state: Dictionary, ready: Callable) -> bool:
	for tick in range(1200):
		ECON.advance_authority_substep(state, 0.25)
		if ready.call():
			return true
		if not state["match_result"].is_empty():
			return false
	return false

func _test_narrows_sortie() -> void:
	var spec: Dictionary = ECON.CAMPAIGN_MISSION.definition(2)
	var map_data: Dictionary = ECON.MAP.campaign_narrows(spec["seed"], spec["settings"])
	var state: Dictionary = _create_expedition(map_data, 2)
	var route: Dictionary = map_data["campaign_narrows"]
	var mission: Dictionary = state["campaign_mission"]
	var fighter: Dictionary = state["ships"][0]
	assert(state["ships"].size() == 1 and fighter["campaign_unit"] == "fighter_marcus")
	assert(state["planets"][route["home_system"]]["owner"] == ECON.CAMPAIGN_MISSION.NARROWS_NADI)
	assert(not state["planets"].any(func(system: Dictionary) -> bool: return system["owner"] == 1 and ECON.has_station(system)))
	for tick in range(30):
		ECON.advance_authority_substep(state, 0.25)
	assert(mission["status"] == "running" and not mission["flags"].has("passage_agreed"))
	var dock: Vector2 = ECON.station_position(state, route["home_system"], state["elapsed"])
	assert(_fly_until(state, dock, func() -> bool: return mission["flags"].has("passage_agreed")), "Could not reach Nadi.")
	var radio: Dictionary = mission["radio_state"]
	assert(state["ships"].size() == 6 and not radio.has("wreck_id"))
	var messages: Array = mission["messages"]
	assert(messages[-2]["line_id"] == "act1_ch02_radio_trade" and messages[-1]["line_id"] == "act1_ch02_radio_loan_courier", "The loan must introduce both routes.")
	var freighter: Dictionary = state["ships"][1]
	var escorts: Array = state["ships"].filter(func(ship: Dictionary) -> bool: return ship.get("campaign_unit") == "narrows_escort")
	assert(escorts.size() == 2 and escorts.all(func(ship: Dictionary) -> bool: return ship["owner"] == 1))
	var raider_id: int = radio["narrows_raider_id"]
	var raider: Dictionary = state["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == raider_id)[0]
	var courier_id: int = radio["narrows_courier_id"]
	var courier: Dictionary = state["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == courier_id)[0]
	assert(courier["owner"] == ECON.CAMPAIGN_MISSION.NARROWS_NADI)
	assert(freighter["campaign_unit"] == "narrows_freighter" and ECON.empires_hostile(state, 1, raider["owner"]))
	for lost in [fighter, freighter]:
		var branch: Dictionary = state.duplicate(true)
		branch["ships"][state["ships"].find(lost)]["hp"] = 0.0
		assert(ECON.update_match_outcome(branch) and branch["match_result"]["reason"] == "campaign_failed")
	assert(not ECON.authority_unit_orders_for(state, 1, [{"ids": [freighter["id"]], "order": {"kind": "salvage", "target": 1}}], false))
	var wreck: Vector2 = route["wreck"]
	var node: int = ECON.patrol_node(state, ECON.military_graph(state), 1, wreck)
	var escort := {"ids": [fighter["id"]], "order": {"kind": "follow", "target": freighter["id"], "guard": true}}
	var approach := {"ids": [freighter["id"]], "order": {"kind": "position", "target": node, "point": wreck}}
	var intercept := {"ids": [escorts[1]["id"]], "order": {"kind": "follow", "target": courier_id, "guard": true}}
	var unescorted: Dictionary = state.duplicate(true)
	assert(ECON.authority_unit_orders_for(unescorted, 1, [approach], false))
	assert(_wait_for_flight(unescorted, func() -> bool: return unescorted["match_result"].get("reason") == "campaign_failed"), "An unescorted freighter was not vulnerable to the raider.")
	var missile := {"ids": [fighter["id"]], "order": {"kind": "relic_missile"}}
	var ignored: Dictionary = bytes_to_var(var_to_bytes(state))
	assert(_clear_narrows_wreck(ignored, escort, approach, missile, raider_id))
	assert(ECON.authority_unit_orders_for(state, 1, [intercept], false), "A loaned fighter could not Guard the staged courier.")
	assert(_wait_for_flight(state, func() -> bool: return (escorts[1]["position"] as Vector2).distance_to(courier["position"]) < ECON.BLASTER_RANGE),
		"Escort could not reach the courier before committing to the wreck.")
	assert((courier["position"] as Vector2).distance_to(route["courier_start"]) < ECON.BLASTER_RANGE and is_equal_approx(courier["hp"], ECON.hull_max_hp(courier)) and not radio.has("narrows_pursuer_id"),
		"The briefing window sent the courier into danger before the player committed.")
	assert(_clear_narrows_wreck(state, escort, approach, missile, raider_id), "Escort could not secure the wreck.")
	var wreck_id: int = mission["radio_state"]["wreck_id"]
	var flanker_id: int = mission["radio_state"]["narrows_flanker_id"]
	var flanker: Dictionary = state["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == flanker_id)[0]
	assert(flanker["pirate_target"] == freighter["id"] and messages[-2]["line_id"] == "act1_ch02_radio_flank")
	var pursuer_id: int = mission["radio_state"]["narrows_pursuer_id"]
	assert(courier["owner"] == ECON.CAMPAIGN_MISSION.NARROWS_NADI and messages[-1]["line_id"] == "act1_ch02_radio_courier_attack")
	var loading := {"ids": [freighter["id"]], "order": {"kind": "salvage", "target": wreck_id}}
	var exposed: Dictionary = ignored.duplicate(true)
	var cargo_ship: Dictionary = exposed["ships"][1]
	var cargo_hp: float = cargo_ship["hp"]
	var exposed_wreck_id: int = exposed["campaign_mission"]["radio_state"]["wreck_id"]
	assert(_flight_order(exposed, dock) and ECON.authority_unit_orders_for(exposed, 1, [
		{"ids": [freighter["id"]], "order": {"kind": "salvage", "target": exposed_wreck_id}}], false))
	var attacked := func() -> bool:
		return float(cargo_ship["hp"]) < cargo_hp - 0.1 and not exposed["campaign_mission"]["radio_state"].has("narrows_patrol_ids")
	assert(_wait_for_flight(exposed, attacked), "The flanker did not threaten an exposed freighter before the Imperial patrol arrived.")
	var ignored_flight: Array = [fighter["id"], escorts[0]["id"], escorts[1]["id"]]
	var ignored_radio: Dictionary = ignored["campaign_mission"]["radio_state"]
	assert(ECON.authority_unit_orders_for(ignored, 1, [{"ids": ignored_flight, "order": escort["order"]},
		{"ids": [freighter["id"]], "order": {"kind": "salvage", "target": ignored_radio["wreck_id"]}}], false))
	var ignored_courier: Dictionary = ignored["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == courier_id)[0]
	var ignored_pursuer: Dictionary = ignored["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == ignored_radio["narrows_pursuer_id"])[0]
	var courier_lost: bool = _wait_for_flight(ignored, func() -> bool: return ignored["match_result"].get("reason") == "campaign_failed")
	assert(courier_lost, "Unescorted courier survived; hull=%.2f, pursuer=%.2f, courier at %s, pursuer at %s." %
		[ignored_courier["hp"], ignored_pursuer["hp"], ignored_courier["position"], ignored_pursuer["position"]])
	assert(not ignored["ships"].any(func(ship: Dictionary) -> bool: return ship["id"] == courier_id and ship["hp"] > ECON.EPS), "The unprotected courier should be what fails the sortie.")
	var screen := {"ids": [escorts[0]["id"]], "order": escort["order"]}
	assert(ECON.authority_unit_orders_for(state, 1, [screen], false))
	assert(not ECON.authority_unit_orders_for(state, 1, [{"ids": [fighter["id"]], "order": {"kind": "salvage", "target": wreck_id}}], false))
	assert(ECON.authority_unit_orders_for(state, 1, [loading], false))
	assert(not mission["radio_state"].has("narrows_patrol_ids"))
	var recover := func() -> bool:
		if ECON.relic_missile_target(state, fighter) == flanker_id:
			ECON.authority_unit_orders_for(state, 1, [missile], false)
		return mission["flags"].has("records_loaded")
	var recovered: bool = _wait_for_flight(state, recover)
	assert(recovered, "Recovery failed with split cover: courier=%.2f, freighter=%.2f, Marcus=%.2f, result=%s." %
		[courier["hp"], freighter["hp"], fighter["hp"], state["match_result"]])
	assert(state["match_result"].is_empty() and ECON.cargo_total(freighter) > 0.0)
	var patrol_ids: Array = mission["radio_state"]["narrows_patrol_ids"]
	assert(patrol_ids.size() == 2 and ECON.empires_hostile(state, 1, ECON.CAMPAIGN_MISSION.NARROWS_IMPERIAL))
	assert(messages.any(func(message: Dictionary) -> bool: return message["line_id"] == "act1_ch02_radio_intercept"))
	var restored: Dictionary = bytes_to_var(var_to_bytes(state))
	_test_narrows_wide_return(restored, route, freighter["id"], patrol_ids)
	var fought := func() -> bool:
		if ECON.relic_missile_target(state, fighter) in patrol_ids + [flanker_id]:
			ECON.authority_unit_orders_for(state, 1, [missile], false)
		return state["match_result"].get("reason") == "campaign_complete"
	assert(_wait_for_flight(state, fought), "The screened breakthrough didn't reach Ash Reach: %s" % [freighter])
	assert(ECON.cargo_total(freighter) <= ECON.EPS and state["time_speed"] == 0 and mission["flags"].has("courier_safe"))
	assert(not state["ships"].any(func(ship: Dictionary) -> bool: return ship["id"] == pursuer_id and is_equal_approx(ship["hp"], ECON.hull_max_hp(ship))),
		"The split escort should engage the pursuing raider.")
	assert(state["ships"].any(func(ship: Dictionary) -> bool: return ship["id"] in patrol_ids and ship["hp"] < ECON.hull_max_hp(ship)) or state["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] in patrol_ids).size() < 2,
		"Direct return did not engage the patrol.")
	print("PASS: split cover, unprotected courier loss, screened breakthrough and wide return (%.1f simulated seconds direct)" % state["elapsed"])

func _clear_narrows_wreck(state: Dictionary, escort: Dictionary, approach: Dictionary, missile: Dictionary, raider_id: int) -> bool:
	if not ECON.authority_unit_orders_for(state, 1, [escort, approach], false):
		return false
	var fighter: Dictionary = state["ships"][0]
	return _wait_for_flight(state, func() -> bool:
		if ECON.relic_missile_target(state, fighter) == raider_id:
			ECON.authority_unit_orders_for(state, 1, [missile], false)
		return state["campaign_mission"]["flags"].has("wreck_secured"))

func _test_narrows_wide_return(state: Dictionary, route: Dictionary, freighter_id: int, patrol_ids: Array) -> void:
	var idles: Dictionary = state.duplicate(true)
	var held_ship: Dictionary = idles["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == freighter_id)[0]
	var stopped_at: Vector2 = held_ship["position"]
	assert(ECON.command_hold_units(idles, 1, [freighter_id], false))
	for tick in range(16):
		ECON.advance_authority_substep(idles, 0.25)
	assert(held_ship["position"] == stopped_at and not held_ship.get("salvage_delivery", false))
	var freighter: Dictionary = state["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] == freighter_id)[0]
	var wreck: Vector2 = route["wreck"]
	var dock: Vector2 = ECON.station_position(state, route["home_system"], state["elapsed"])
	var flank: Vector2 = dock.direction_to(wreck).orthogonal() * 2700.0
	var waypoints: Array[Vector2] = [wreck + flank, dock + flank]
	for waypoint: Vector2 in waypoints:
		var node: int = ECON.patrol_node(state, ECON.military_graph(state), 1, waypoint)
		assert(ECON.authority_unit_orders_for(state, 1, [{"ids": [freighter_id], "order": {"kind": "position", "target": node, "point": waypoint}}], waypoint != wreck + flank),
			"Detour waypoint was not actionable: %s." % waypoint)
	for waypoint: Vector2 in waypoints:
		assert(_wait_for_flight(state, func() -> bool: return (freighter["position"] as Vector2).distance_to(waypoint) < 200.0),
			"Freighter did not follow the detour waypoint at %s." % waypoint)
	assert(_wait_for_flight(state, func() -> bool: return state["match_result"].get("reason") == "campaign_complete"), "Wide return did not resume cargo delivery.")
	var surviving_patrol: Array = state["ships"].filter(func(ship: Dictionary) -> bool: return ship["id"] in patrol_ids and ship["hp"] > ECON.EPS)
	assert(not surviving_patrol.is_empty(), "Wide return required eliminating the patrol.")

func _test_gateway_blockade(state: Dictionary, pilot: Dictionary, transport: Dictionary, raider: Dictionary) -> void:
	var map_data: Dictionary = state["map"]
	var route: Dictionary = map_data["campaign_route"]
	var flags: Dictionary = state["campaign_mission"]["flags"]
	var id: int = pilot["id"]
	var gate: int = route["gate"]
	var primary: int = route["primary_gate"]
	var gateway: Vector2 = map_data["gates"][gate]["position"]
	var primary_position: Vector2 = map_data["gates"][primary]["position"]
	var remote: Vector2 = map_data["regions"][1]["center"]
	var transit: Array = [{"ids": [id], "order": {"kind": "regional_gate", "target": gate}}]
	var missiles: Array = [{"ids": [id], "order": {"kind": "relic_missile"}}]
	var boost: Array = [{"ids": [id], "order": {"kind": "engine_boost"}}]
	assert(_fly_until(state, primary_position, func() -> bool: return ECON.discovered(state, 1, "gates", primary)))
	assert(not ECON.authority_unit_orders_for(state, 1, [{"ids": [id], "order": {"kind": "regional_gate", "target": primary}}], false))
	var bearing: Vector2 = ECON.CAMPAIGN_MISSION.alternate_gate_bearing(map_data)
	assert(_fly_until(state, bearing, func() -> bool: return flags.get("blockade_surveyed", false)), "The charted bearing did not lead the Scout to the alternate.")
	assert(not ECON.authority_unit_orders_for(state, 1, transit, false))
	assert(not ECON.authority_unit_orders_for(state, 1, missiles, false))
	assert(_flight_order(state, remote))
	for tick in range(90):
		ECON.advance_authority_substep(state, 0.25)
	assert(not pilot.has("regional_jump_sequence"), "Cross-region Move bypassed the blockade.")
	var dock: Vector2 = ECON.station_position(state, route["home_system"], state["elapsed"])
	assert(_fly_until(state, dock, func() -> bool: return pilot["campaign_unit"] == "fighter_marcus"), "The station never delivered the relic fighter.")
	assert(pilot["id"] == id and pilot["hp"] == 15.0 and pilot["relic_missiles"] == 3)
	assert(not ECON.authority_disband_for(state, 1, [id]))
	var lost: Dictionary = state.duplicate(true)
	lost["ships"][0]["hp"] = 0.0
	assert(ECON.update_match_outcome(lost) and lost["match_result"].get("reason", "") == "campaign_failed")
	assert(ECON.authority_unit_orders_for(state, 1, boost, false))
	assert(transport["engine_boost_until"] == pilot["engine_boost_until"])
	assert(not ECON.authority_unit_orders_for(state, 1, boost, false))
	var radio: Dictionary = state["campaign_mission"]["radio_state"]
	var sentry_id: int = radio["gate_sentry_id"]
	var sentry: Dictionary = ECON.service_targets(state, sentry_id)[sentry_id]["entity"]
	var away: Vector2 = gateway.direction_to(map_data["regions"][0]["center"])
	for pirate in [raider, sentry]:
		var post: Vector2 = pirate["pirate_goal"]
		var firing_point: Vector2 = post + away * 1500.0
		assert(_fly_until(state, firing_point, func() -> bool: return (pilot["position"] as Vector2).distance_to(firing_point) < 10.0 and ECON.relic_missile_target(state, pilot) == pirate["id"]), "Couldn't reach missile range for %s (pilot: %s; pirate: %s)." % [pirate["campaign_unit"], pilot["position"], pirate["position"]])
		assert(not ECON.authority_unit_orders_for(state, 2, missiles, false))
		assert(not ECON.authority_unit_orders_for(state, 1, missiles, true))
		for shot in range(2):
			var before: int = pilot["relic_missiles"]
			var hp: float = pirate["hp"]
			assert(ECON.authority_unit_orders_for(state, 1, missiles, false))
			assert(not ECON.authority_unit_orders_for(state, 1, missiles, false))
			ECON.advance_authority_substep(state, 0.1)
			assert(pilot["relic_missiles"] == before - 1 and pirate["hp"] < hp)
			assert(is_equal_approx(ECON.campaign_ability_remaining(state, pilot, "relic_missile"), 20.0))
			if shot == 0:
				for tick in range(79):
					ECON.advance_authority_substep(state, 0.25)
				assert(not ECON.authority_unit_orders_for(state, 1, missiles, false))
				ECON.advance_authority_substep(state, 0.25)
			if before == 1:
				assert(pilot["relic_missiles"] == 0 and pirate["hp"] > 0.0)
				assert(not ECON.authority_unit_orders_for(state, 1, missiles, false))
				dock = ECON.station_position(state, route["home_system"], state["elapsed"])
				assert(_fly_until(state, dock, func() -> bool: return pilot["relic_missiles"] == 3), "The station never rearmed the fighter.")
				assert(_fly_until(state, firing_point, func() -> bool: return (pilot["position"] as Vector2).distance_to(firing_point) < 10.0 and ECON.relic_missile_target(state, pilot) == pirate["id"]))
		if pirate == raider:
			assert(not ECON.authority_unit_orders_for(state, 1, transit, false), "One pirate shouldn't clear the gate.")
			assert(pilot["relic_missiles"] == 1)
	assert(flags.get("blockade_cleared", false))
	assert(ECON.authority_unit_orders_for(state, 1, transit, false))
	for tick in range(1200):
		ECON.advance_authority_substep(state, 0.25)
		if not state["match_result"].is_empty():
			break
	assert(state["match_result"].get("reason", "") == "campaign_complete")
	print("PASS: offline primary, blocked transit, fighter pickup and boost, two missile kills, rearm and alternate transit")

func _test_historical_trail() -> void:
	var data: Dictionary = _legacy_expedition()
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
			else:
				assert(action.is_empty())
			if str(entry["trigger"]).begins_with("after:"):
				assert(keys.has(str(entry["trigger"]).trim_prefix("after:")))
		assert(keys.has("arrival") and keys.has("success") and keys.has("failure") and keys.has("retry"))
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
