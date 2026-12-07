extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")
const FRAME = preload("res://scripts/step_frame.gd")

func _initialize() -> void:
	if "--pickup-feedback-only" in OS.get_cmdline_user_args():
		_test_pickup_feedback()
		quit()
		return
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

func _test_pickup_feedback() -> void:
	var point := Vector2(500, 0)
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES)
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var station: Dictionary
	for system in state["planets"]:
		if system["owner"] == 1 and E.has_station(system):
			station = system
			break
	assert(not station.is_empty())
	station["stock"]["Metals"] = 0.0
	var freighter: Dictionary = {"id": 100, "kind": "ship", "owner": 1, "position": point + Vector2(50, 0)}
	state["ships"] = [freighter]
	state["salvage"] = {101: {"resource": "Metals", "amount": 2.0, "position": point}}
	var frame := FRAME.new()
	frame.combat_positions[100] = point - Vector2(50, 0)
	E._collect_resource_drops(state, frame, 1.0)
	var bucket: int = floori(float(state["elapsed"]) / E.COLLECTION_TEXT_INTERVAL)
	assert(state["salvage"].is_empty() and station["stock"]["Metals"] == 2.0)
	assert(freighter.get("collection_text", {}).get(bucket, {}).get("Metals", 0.0) == 2.0)
	_test_extraction_feedback(station)
	print("PASS: dropped resources record pickup numbers; ore extraction does not")

func _test_extraction_feedback(station: Dictionary) -> void:
	var point := Vector2(500, 0)
	var chunk: Dictionary = {"id": 7, "position": point, "resource": "Metals", "remaining": 24.0}
	var field: Dictionary = {"anchor": 0, "position": point, "radius": 40.0, "Metals": 1.0, "Crystals": 0.0, "chunks": [chunk]}
	var miner: Dictionary = {"id": 101, "kind": "miner", "owner": 1, "at": 0, "origin": 0, "dest": -1, "route": [], "position": point + Vector2(10, 0), "heading": Vector2.LEFT, "cargo": E.empty_stock(), "mining_mode": "mining", "field": 0, "chunk": 7}
	var state: Dictionary = {"elapsed": 0.0, "map": {"points": [Vector2.ZERO], "fields": [field]}, "players": {1: {}}, "planets": [station], "ships": [miner]}
	E._miner_extract(state, miner, field, 0, [{"Metals": 24.0, "Crystals": 0.0}], 0.1)
	assert(miner.get("mining_active", false) and miner["cargo"]["Metals"] > 0.0)
	assert(not miner.has("collection_text"))
