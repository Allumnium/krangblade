extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")

func _initialize() -> void:
	var map_data: Dictionary = M.generate(827, 3, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Ring")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3])
	assert(E.initialize_diplomacy(state))
	state["fog_of_war"] = false
	var craft: Dictionary = state["ships"][3]
	assert(craft["owner"] == 1 and craft["kind"] == "ship")
	var path: Array[int] = T.gate_route(map_data, 0, 1)
	var first: Dictionary = map_data["gates"][path[0]]
	craft["position"] = first["position"]
	craft["cargo"]["Metals"] = 5.0
	craft["route"] = [1]
	E._finish(state, 1, state["planets"][1], {"id": 9000, "kind": "fighter", "population_allocated": 5.0, "spawn_offset": Vector2.ZERO, "starting_fleet": true})
	var enemy: Dictionary = state["ships"].back()
	enemy["position"] = first["position"]
	state["ships"] = [craft, enemy]
	E._movement_wall_state = state
	E._build_civilian_threat_index(state)
	var goal: Vector2 = map_data["points"][1]
	assert(E._regional_travel(map_data, craft, goal, 1.0))
	assert(craft["_regional_gate_intent"] == path[0]) # Neutral presence does not block.
	G.settle(state)
	assert(state["regional_gate_deadlines"].has(path[0]))
	assert(E.diplomacy_declare_war(state, 1, 2))
	E._build_civilian_threat_index(state)
	var allowed: Variant = E._civilian_safe_gates(state, 0, null, E._civilian_local_threats(state, craft))
	var alternate: Array[int] = T.gate_route(map_data, 0, 1, allowed)
	assert(alternate.size() == 4 and alternate[0] != path[0])
	assert(E._regional_travel(map_data, craft, goal, 1.0))
	assert(craft["_regional_gate_intent"] == alternate[0])
	G.settle(state)
	assert(not state["regional_gate_deadlines"].has(path[0]))
	assert(craft["cargo"]["Metals"] == 5.0 and craft["route"] == [1])
	# With only the dangerous route surveyed, the autonomous job waits/evades.
	state["fog_of_war"] = true
	state["explored"][1]["gates"] = {path[0]: true, path[1]: true}
	craft["position"] = first["position"]
	assert(E._regional_travel(map_data, craft, goal, 1.0))
	assert(not craft.has("_regional_gate_intent"))
	assert(T.region_at(map_data, craft["position"]) == 0)
	# Explicit manual travel can choose to risk the hostile gateway.
	craft["unit_order"] = {"kind": "position", "point": goal}
	craft["position"] = first["position"]
	assert(E._regional_travel(map_data, craft, goal, 1.0))
	assert(craft["_regional_gate_intent"] == path[0])
	craft.erase("unit_order")
	craft["position"] = first["position"]
	enemy["position"] = map_data["points"][2]
	E._build_civilian_threat_index(state)
	assert(E._regional_travel(map_data, craft, goal, 1.0))
	assert(craft["_regional_gate_intent"] == path[0]) # Resume once local danger clears.
	E._movement_wall_state = {}
	E._civilian_threat_cells.clear()
	E._civilian_threat_ready = false
	print("PASS: neutral gate use, hostile alternate route, charge cancellation, known-route wait, manual override and recovery")
	quit()
