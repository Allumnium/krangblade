extends SceneTree
const M = preload("res://scripts/planet_map.gd")
const E = preload("res://scripts/economy_rules.gd")
const R = preload("res://scripts/lobby_rules.gd")
const T = preload("res://scripts/regional_topology.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	for mode in [R.MODE_RTS, R.MODE_CONQUEST]:
		for preset in T.PRESETS:
			assert(M.valid_layout(preset))
			assert(M.layout_for_mode(preset, mode, 2) == preset)
			var map_data: Dictionary = M.generate(827, 2, preset, M.DEFAULT_PIRATES, {}, mode)
			assert(map_data["layout"] == preset and map_data["regional_preset"] == preset)
			assert(map_data == M.generate(827, 2, preset, M.DEFAULT_PIRATES, {}, mode))
			assert(map_data["nebulae"].size() == map_data["regions"].size())
			for cloud in map_data["nebulae"]:
				assert(M.in_nebula(map_data, cloud["center"]))
				for vertex in cloud["outline"]:
					assert(T.region_at(map_data, vertex) == T.region_at(map_data, cloud["center"]))
	assert(not M.generate(827, 2, M.DEFAULT_LAYOUT).has("regions"))
	assert(not M.generate(827, 2, M.DEFAULT_LAYOUT)["nebulae"].is_empty())
	assert(M.generate(827, 2, "Hub")["nebulae"] != M.generate(828, 2, "Hub")["nebulae"])
	assert(not M.tutorial_opening(827).has("regions"))
	_test_nebula_effects()
	var session: Node = root.get_node("GameSession")
	session.set("threaded_authority_requested", false)
	assert(session.start_solo(1, [2], [], 827, "Hub", R.MODE_CONQUEST))
	await process_frame
	await process_frame
	await process_frame
	assert(current_scene != null)
	assert(session.economy["map"]["regional_preset"] == "Hub")
	assert(session.economy["fog_of_war"])
	var state: Dictionary = session.economy
	var craft: Dictionary = state["ships"][3]
	var gate: Dictionary = state["map"]["gates"][0]
	craft["position"] = gate["position"]
	E.update_exploration(state)
	assert(E.discovered(state, 1, "gates", 0))
	assert(not E.discovered(state, 1, "gates", 1))
	# Exercise the same authenticated request used by the match and minimap.
	session.request_unit_orders([{"ids": [craft["id"]], "order": {"kind": "regional_gate", "target": 0}}], false)
	assert(craft["unit_order"]["kind"] == "regional_gate")
	for tick in range(21):
		E.step(state, 1.0)
	assert(craft.get("regional_jump_sequence", 0) == 1)
	var destination: int = int(state["map"]["gates"][gate["destination"]]["region"])
	var arrival: Vector2 = craft["position"]
	for tick in range(60):
		E.step(state, 1.0)
	assert(craft["regional_jump_sequence"] == 1)
	assert(craft.get("holding", false) and craft["position"] == arrival)
	# Emulate an exit in unsurveyed empty space. No POI knowledge is granted
	# merely to accept an ordinary move within the occupied region.
	var knowledge: Dictionary = state["explored"][1]
	for node in state["map"]["regions"][destination]["systems"]:
		knowledge["planets"].erase(node)
	for index in range(state["map"]["fields"].size()):
		if int(state["map"]["fields"][index].get("region", -1)) == destination:
			knowledge["fields"].erase(index)
	var graph: Dictionary = E.military_graph(state)
	var goal: Vector2 = arrival.move_toward(state["map"]["regions"][destination]["center"], 700.0)
	var anchor: int = E.patrol_node(state, graph, 1, goal)
	assert(anchor >= 0 and not E.discovered(state, 1, "planets", anchor))
	assert(E.patrol_node(state, graph, 2, goal) == -1)
	current_scene.match_settings.voices_muted = true
	current_scene.selected_units.assign([craft["id"]])
	current_scene._draw_projection_active = false
	current_scene.camera.zoom = 0.15 / current_scene._fit()
	current_scene.camera.set_world_center(goal, current_scene._projection_size(), state["map"]["size"])
	current_scene._command_at(current_scene._screen_point(goal), false, false, true, false, false, true)
	assert(craft.get("unit_order", {}).get("kind", "") == "position")
	assert(not craft.get("holding", false))
	assert(not E.discovered(state, 1, "planets", anchor))
	for tick in range(3):
		E.step(state, 1.0)
	assert((craft["position"] as Vector2).distance_to(goal) < arrival.distance_to(goal))
	assert(T.region_at(state["map"], craft["position"]) == destination)
	print("PASS: terminal gate hold, no automatic return, unsurveyed local movement through actual match command dispatch")
	print("PASS: regional selection in both modes, legacy/tutorial preservation, solo scene startup and session gateway transit")
	session.leave_solo()
	await process_frame
	await process_frame
	quit()

func _test_nebula_effects() -> void:
	var center := Vector2(10000, 10000)
	var map_data: Dictionary = {"size": Vector2(24000, 24000), "points": [], "nebulae": [M.make_nebula(center, Vector2(800, 600), 0.0, 827)]}
	var scout: Dictionary = {"id": 1, "owner": 1, "kind": "scout", "position": center, "hp": 5.0}
	var enemy: Dictionary = {"id": 2, "owner": 2, "kind": "fighter", "position": center + Vector2(4600, 0), "hp": 10.0}
	var state: Dictionary = {"map": map_data, "teams": {1: 1, 2: 2}, "ships": [scout, enemy], "planets": [], "elapsed": 10.0}
	var cache: Dictionary = {}
	var rows: Dictionary = E.team_vision_rows(state, 1, cache)
	assert(E.vision_rows_has(rows, E.vision_cell(center + Vector2(2700, 0))))
	assert(not E.vision_rows_has(rows, E.vision_cell(center + Vector2(3300, 0))))
	assert(not E.team_sensor_contacts(state, 1, rows, true).has(2))
	var cloud: Array = map_data["nebulae"]
	map_data["nebulae"] = []
	rows = E.team_vision_rows(state, 1, cache)
	assert(E.vision_rows_has(rows, E.vision_cell(enemy["position"])))
	map_data["nebulae"] = cloud
	scout["position"] = center - Vector2(7800, 0)
	enemy["position"] = center
	assert(not E.team_sensor_contacts(state, 1, {}).has(2))
	enemy["position"] = center + Vector2(1200, 0)
	assert(E.team_sensor_contacts(state, 1, {}).has(2))
	var disruptor: Dictionary = {"kind": "science_ship", "position": center}
	assert(not E.science_scan_ready(state, disruptor))
	disruptor["position"] = scout["position"]
	assert(E.science_scan_ready(state, disruptor))
	var cruiser: Dictionary = {"kind": "cruiser", "owner": 1, "position": center}
	state["ships"] = [cruiser]
	state["objectives"] = {1: {"rewards": ["shield_1"]}}
	E._refresh_reward_defenses(state, 0.0)
	var maximum: float = cruiser["shield"]
	assert(maximum > 5.0)
	E._refresh_reward_defenses(state, 1.0)
	assert(is_equal_approx(float(cruiser["shield"]), maximum - 5.0))
	E._refresh_reward_defenses(state, maximum)
	assert(is_zero_approx(float(cruiser["shield"])))
	cruiser["position"] = scout["position"]
	E._refresh_reward_defenses(state, 0.0)
	assert(is_zero_approx(float(cruiser["shield"])))
	E._refresh_reward_defenses(state, 1.0)
	assert(is_equal_approx(float(cruiser["shield"]), maximum * 0.05))
	print("PASS: Perlin boundaries, cached visual range, two-way sensor blocking, Hack admission and shield drain/recharge")
