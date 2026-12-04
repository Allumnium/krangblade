extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")

func _initialize() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["fog_of_war"] = true
	var teams: Array[int] = E.planet_teams(state)
	assert(E.initialize_diplomacy(state))
	assert(E._path(state, teams, 1, 0, 2, {}).is_empty())
	assert(E._mining_path(state, teams, 1, 0, 2, {}).is_empty())
	state["explored"][1]["gates"] = {0: true}
	assert(E._path(state, teams, 1, 0, 2, {}) == [0, 2])
	assert(E._mining_path(state, teams, 1, 0, 2, {}) == [0, 2])
	assert(E._path(state, teams, 1, 2, 0, {}).is_empty())
	assert(E._path(state, teams, 2, 1, 2, {}).is_empty())
	state["explored"][1]["gates"][1] = true
	assert(E._path(state, teams, 1, 2, 0, {}) == [2, 0])
	var freighter: Dictionary = state["ships"][3]
	freighter["position"] = map_data["gates"][1]["position"]
	freighter["at"] = 2
	freighter["route"] = [0]
	assert(E._civilian_route_safe(state, freighter, teams, 1))
	state["explored"][1]["gates"].erase(1)
	assert(not E._civilian_route_safe(state, freighter, teams, 1))
	assert(not E._evacuate_civilian(state, freighter, teams))
	state["explored"][1]["gates"][1] = true
	assert(E._evacuate_civilian(state, freighter, teams))
	assert(freighter["route"] == [0])
	var ring: Dictionary = T.generate(827, 3, 10000.0, "Ring")
	var short: Array[int] = T.gate_route(ring, 0, 1)
	assert(short.size() == 2)
	var allowed: Dictionary = {}
	for gate in ring["gates"]:
		if not short.has(gate["id"]):
			allowed[gate["id"]] = true
	var alternative: Array[int] = T.gate_route(ring, 0, 1, allowed)
	assert(alternative.size() == 4)
	assert(G.travel_cost(ring, ring["points"][0], ring["points"][1], 100.0, {}) == INF)
	assert(is_finite(G.travel_cost(ring, ring["points"][0], ring["points"][1], 100.0, allowed)))
	# Shared discovery is directional and stops when the grant is revoked.
	state["explored"][2]["gates"] = {2: true}
	assert(not E._civilian_known_gates(state, 1).has(2))
	assert(E.diplomacy_set_permission(state, 2, 1, "vision", true))
	assert(E._civilian_known_gates(state, 1).has(2))
	assert(E.diplomacy_set_permission(state, 2, 1, "vision", false))
	assert(not E._civilian_known_gates(state, 1).has(2))
	# Actual route selection uses the same filtered graph as planning.
	var ring_map: Dictionary = M.generate(827, 3, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Ring")
	var ring_state: Dictionary = E.create(ring_map, {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3])
	ring_state["fog_of_war"] = true
	ring_state["explored"][1]["gates"] = allowed.duplicate()
	var cargo_ship: Dictionary = ring_state["ships"][3]
	cargo_ship["position"] = ring_map["gates"][alternative[0]]["position"]
	E._movement_wall_state = ring_state
	assert(E._regional_travel(ring_map, cargo_ship, ring_map["points"][1], 1.0))
	assert(cargo_ship["_regional_gate_intent"] == alternative[0])
	E._movement_wall_state = {}
	state["fog_of_war"] = false
	assert(E._path(state, teams, 1, 0, 2, {}) == [0, 2])
	print("PASS: directed knowledge, civilian planning/evacuation, known alternate ring paths and no-fog compatibility")
	quit()
