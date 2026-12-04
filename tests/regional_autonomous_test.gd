extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")
const FRAME = preload("res://scripts/step_frame.gd")

func _initialize() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["fog_of_war"] = false
	var gate: Dictionary = map_data["gates"][1]
	var exit: Dictionary = map_data["gates"][0]
	var freighter: Dictionary = {}
	var miner: Dictionary = {}
	for ship in state["ships"]:
		if ship["owner"] != 1:
			continue
		if ship["kind"] == "ship":
			freighter = ship
		elif ship["kind"] == "miner":
			miner = ship
	assert(not freighter.is_empty() and not miner.is_empty())
	for ship in [freighter, miner]:
		ship["position"] = gate["position"]
		ship["at"] = 2
		ship["dest"] = 0
		ship["source"] = -1
		ship["route"] = [0]
		ship["cargo"]["Metals"] = 5.0
	freighter["freight_mode"] = "logistics"
	miner["mining_mode"] = "delivery"
	miner["position"] += Vector2(500, 0)
	var cost: float = G.travel_cost(map_data, gate["position"], exit["position"], 100.0)
	assert(is_equal_approx(cost, 3200.0))
	assert(G.travel_cost(map_data, gate["position"], (gate["position"] as Vector2).lerp(exit["position"], 0.5), 100.0) == INF)
	assert(G.travel_cost({}, Vector2.ZERO, Vector2(3, 4), 100.0) == 5.0)
	for tick in range(20):
		E.step(state, 1.0)
		for ship in [freighter, miner]:
			assert(T.region_at(map_data, ship["position"]) == gate["region"])
			assert(ship["route"] == [0] and ship["cargo"]["Metals"] == 5.0)
	assert(state["regional_gate_deadlines"].has(1))
	E.step(state, 1.0)
	for ship in [freighter, miner]:
		assert(T.region_at(map_data, ship["position"]) == exit["region"])
		assert(ship["regional_jump_sequence"] == 1)
		assert(ship["route"] == [0] and ship["cargo"]["Metals"] == 5.0)
	var before: float = (freighter["position"] as Vector2).distance_to(map_data["points"][0])
	for tick in range(10):
		E.step(state, 1.0)
	assert((freighter["position"] as Vector2).distance_to(map_data["points"][0]) < before)
	var route: Array[int] = T.gate_route(map_data, 0, 1)
	assert(route.size() == 2)
	assert(G.travel_cost(map_data, map_data["points"][0], map_data["points"][1], 100.0) >= 4000.0)
	var graph: Dictionary = E.military_graph(state)
	assert(graph["gates"] == map_data["gates"])
	assert(E._military_paths(graph, 1)["distance"][0] == G.travel_cost(map_data, map_data["points"][0], map_data["points"][1], E.FIGHTER_SPEED))
	# A drop in the geometric jump segment is not touched by the actual approach.
	var pre_jump: Vector2 = gate["position"]
	var post_jump: Vector2 = exit["position"]
	freighter["position"] = post_jump
	state["ships"] = [freighter]
	state["salvage"] = {999: {"resource": "Metals", "amount": 5.0, "position": pre_jump.lerp(post_jump, 0.5)}}
	var frame = FRAME.new()
	frame.combat_positions[freighter["id"]] = pre_jump - Vector2(100, 0)
	E._collect_resource_drops(state, frame, 1.0, {freighter["id"]: pre_jump})
	assert(state["salvage"][999]["amount"] == 5.0)
	print("PASS: two-hop cost, military graph metadata and no phantom pickup across a jump")
	print("PASS: autonomous loaded freighter and harvester share a return jump, preserve cargo and resume delivery")
	quit()
