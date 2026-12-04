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
	print("PASS: regional selection in both modes, legacy/tutorial preservation, solo scene startup and session gateway transit")
	quit()
