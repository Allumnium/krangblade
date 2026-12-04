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
	assert(not M.generate(827, 2, M.DEFAULT_LAYOUT).has("regions"))
	assert(not M.tutorial_opening(827).has("regions"))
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
