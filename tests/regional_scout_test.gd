extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")

func _initialize() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["fog_of_war"] = true
	E._finish(state, 0, state["planets"][0], {"id": 9000, "kind": "scout", "population_allocated": 5.0, "spawn_offset": Vector2.ZERO, "starting_fleet": true})
	var scout: Dictionary = state["ships"].back()
	assert(scout["kind"] == "scout")
	assert(E.set_autocast(state, 1, [9000], "explore", true))
	var graph: Dictionary = E.military_graph(state)
	assert(E._scout_frontier_gate(state, scout, [], {}, false) == -1)
	E._dispatch_explorers(state, graph)
	assert(scout["unit_order"]["kind"] == "position")
	assert(T.region_at(map_data, scout["local_move_target"]) == 0)
	assert(E.set_autocast(state, 1, [9000], "explore", false))
	var gate: Dictionary = map_data["gates"][0]
	var partner: Dictionary = map_data["gates"][1]
	scout["position"] = gate["position"]
	E.update_exploration(state)
	assert(E._scout_frontier_gate(state, scout, [], {}, true) == 0)
	assert(E._scout_frontier_gate(state, scout, [gate["position"]], {}, true) == -1)
	assert(E._scout_frontier_gate(state, scout, [], {1: {0: true}}, true) == -1)
	assert(E.set_autocast(state, 1, [9000], "explore", true))
	for tick in range(20):
		E.step(state, 1.0)
		assert(T.region_at(map_data, scout["position"]) == 0)
		assert(scout["unit_order"]["kind"] == "regional_gate")
	assert(state["regional_gate_deadlines"].has(0))
	E.step(state, 1.0)
	assert(T.region_at(map_data, scout["position"]) == partner["region"])
	assert(scout["regional_jump_sequence"] == 1)
	assert(E.discovered(state, 1, "gates", 1))
	# The next frontier is reachable from home only through the known pair.
	state["explored"][1]["gates"][3] = true
	scout["position"] = gate["position"]
	assert(E._scout_frontier_gate(state, scout, [], {}, true) == -1)
	assert(E._scout_frontier_gate(state, scout, [], {}, false) == 0)
	state["explored"][1]["gates"].erase(0)
	assert(E._scout_frontier_gate(state, scout, [], {}, false) == -1)
	print("PASS: regional scout local sampling, private known frontiers, threat and reservation avoidance, autonomous gate charge/transit and known-route backtracking")
	quit()
