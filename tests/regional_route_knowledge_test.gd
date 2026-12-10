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
	var blocked_freighter_route: Array[int] = E._path(state, teams, 1, 0, 2, {})
	var blocked_miner_route: Array[int] = E._mining_path(state, teams, 1, 0, 2, {})
	assert(blocked_freighter_route.is_empty() and blocked_freighter_route.is_typed())
	assert(blocked_miner_route.is_empty() and blocked_miner_route.is_typed())
	state["explored"][1]["planets"][2] = true
	var colony: Dictionary = {"kind": "colony_ship", "owner": 1, "at": 0}
	var blocked_colony_route: Array[int] = E.colony_path(state, 1, colony, 2)
	assert(blocked_colony_route.is_empty() and blocked_colony_route.is_typed())
	state["explored"][1]["gates"] = {0: true}
	assert(E.colony_path(state, 1, colony, 2) == [0, 2])
	colony["at"] = -1
	assert(E.colony_path(state, 1, colony, 2).is_empty())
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
	_test_mining_gate_knowledge(state.duplicate(true), teams)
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
	# Optimized whole-gate queries must agree with the canonical single-gate
	# discovery check, including false entries and immediate permission changes.
	state["explored"][2]["gates"][3] = false
	_check_gate_knowledge(state, [1, 2, 0, 99])
	assert(E.diplomacy_set_permission(state, 2, 1, "vision", true))
	_check_gate_knowledge(state, [1, 2])
	assert(E.diplomacy_declare_war(state, 1, 2))
	_check_gate_knowledge(state, [1, 2])
	state["eliminated"] = [1]
	_check_gate_knowledge(state, [1, 2, 99])
	state["eliminated"] = []
	var legacy_teams: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 1}}, [1, 2])
	legacy_teams["fog_of_war"] = true
	legacy_teams["explored"][1]["gates"] = {0: true, 2: true, 3: false}
	_check_gate_knowledge(legacy_teams, [1, 2, 0])
	assert(E._civilian_known_cost(legacy_teams, 1, map_data["points"][0], map_data["points"][3], 100.0) == (map_data["points"][0] as Vector2).distance_to(map_data["points"][3]))
	assert(E._civilian_known_cost(legacy_teams, 1, map_data["points"][0], Vector2.ZERO, 100.0) == INF)
	state["fog_of_war"] = false
	assert(E._civilian_known_gates(state, 1) == null)
	assert(E._path(state, teams, 1, 0, 2, {}) == [0, 2])
	print("PASS: directed knowledge, civilian planning/evacuation, known alternate ring paths and no-fog compatibility")
	if OS.get_cmdline_user_args().has("--profile"):
		_profile_routes()
	quit()

func _test_mining_gate_knowledge(state: Dictionary, teams: Array[int]) -> void:
	var points: Array = state["map"]["points"]
	var rock: Vector2 = points[2]
	state["map"]["fields"] = [{"anchor": 2, "access": [2], "position": rock,
		"chunks": [{"id": 23, "position": rock, "resource": "Metals", "remaining": 30.0}]}]
	state["explored"][1]["fields"] = {0: true}
	state["planets"][0]["stock"]["Metals"] = 0.0
	var miner: Dictionary = {"id": 8001, "kind": "miner", "owner": 1, "at": 0, "position": points[0]}
	state["explored"][1]["gates"] = {}
	assert(E._best_mining_chunk(state, miner, teams, {}, 0, -1).is_empty())
	state["explored"][1]["gates"] = {0: true}
	assert(E._best_mining_chunk(state, miner, teams, {}, 0, -1).is_empty())
	state["explored"][1]["gates"][1] = true
	var cache: Dictionary = {"mining_dispatch": E.STEP_FRAME.MiningDispatch.new()}
	for origin in [points[0], points[0] + Vector2.RIGHT * 10.0]:
		miner["position"] = origin
		var best: Dictionary = E._best_mining_chunk(state, miner, teams, cache, 0, -1)
		assert(best["field"] == 0 and best["chunk"]["id"] == 23 and best["anchor"] == 2)
	print("PASS: miner dispatch requires known outbound and return gates")

func _check_gate_knowledge(state: Dictionary, players: Array) -> void:
	for owner in players:
		var expected: Dictionary = {}
		for gate in state["map"]["gates"]:
			if E.discovered(state, owner, "gates", gate["id"]):
				expected[gate["id"]] = true
		assert(E._civilian_known_gates(state, owner) == expected)
		for a in state["map"]["points"]:
			for b in state["map"]["points"]:
				assert(E._civilian_known_cost(state, owner, a, b, 100.0) == G.travel_cost(state["map"], a, b, 100.0, expected))

# Optional reproducible, non-gating strategic-query microbenchmark. Compare
# against the canonical per-gate discovery implementation in the same process.
func _profile_routes() -> void:
	var map_data: Dictionary = M.generate(827, 6, "Ring", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST)
	var players: Dictionary = {}
	var ordered: Array[int] = []
	for id in range(1, 7):
		players[id] = {"team": id}
		ordered.append(id)
	var state: Dictionary = E.create(map_data, players, ordered)
	state["fog_of_war"] = true
	assert(E.initialize_diplomacy(state))
	for id in ordered:
		state["explored"][id]["gates"] = {}
		for gate in map_data["gates"]:
			if (int(gate["id"]) + id) % 4 != 0:
				state["explored"][id]["gates"][gate["id"]] = true
		if id > 1 and id % 2 == 0:
			assert(E.diplomacy_set_permission(state, id, 1, "vision", true))
	var points: Array = map_data["points"]
	var reference_times: Array[float] = []
	var optimized_times: Array[float] = []
	for repetition in range(5):
		var checksums: Array[float] = []
		for optimized in [false, true]:
			var started: int = Time.get_ticks_usec()
			var checksum: float = 0.0
			for i in range(12000):
				var owner: int = 1 + i % 6
				var a: Vector2 = points[i % points.size()]
				var b: Vector2 = points[(i * 7 + (0 if i % 2 == 0 else 1)) % points.size()]
				var cost: float
				if optimized:
					cost = E._civilian_known_cost(state, owner, a, b, 100.0)
				else:
					var known: Dictionary = {}
					for gate in map_data["gates"]:
						if E.discovered(state, owner, "gates", gate["id"]):
							known[gate["id"]] = true
					cost = G.travel_cost(map_data, a, b, 100.0, known)
				checksum += cost if is_finite(cost) else -1.0
			var elapsed: float = float(Time.get_ticks_usec() - started) / 1000.0
			if optimized:
				optimized_times.append(elapsed)
			else:
				reference_times.append(elapsed)
			checksums.append(checksum)
		assert(checksums[0] == checksums[1])
	reference_times.sort()
	optimized_times.sort()
	print("REGIONAL_ROUTE_PROFILE 12000 queries: reference median ms=", reference_times[2], " optimized median ms=", optimized_times[2])
