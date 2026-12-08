extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")
const FRAME = preload("res://scripts/step_frame.gd")
const COMBAT_FRAME = preload("res://scripts/combat_frame.gd")
const FOG = preload("res://scripts/fog_of_war.gd")

func _test_runtime_station_tick() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var rng := RandomNumberGenerator.new()
	rng.seed = 827
	var index: int = state["planets"].size()
	var site: Dictionary = E._generate_system(rng, index, [1, 2])
	var region: Dictionary = map_data["regions"][0]
	var center: Vector2 = region["center"]
	var point: Vector2 = center + (map_data["points"][0] as Vector2).direction_to(center) * float(region["radius"]) * 0.9
	assert(T.region_at(map_data, point) == 0)
	assert(not E.territory_is_claimed(state, point))
	assert(not E.team_vision(state, 1).has(E.vision_cell(point)))
	var existing_targets: Dictionary = E.service_targets(state)
	site["deep_space_position"] = point
	site["planetless"] = true
	site["owner"] = 1
	site["population"] = 30.0
	site["station"] = {"hp": E.STATION_HP, "weapons": []}
	site["yards"].append(E._starting_shipyard())
	state["planets"].append(site)
	var new_targets: Dictionary = E.service_targets(state)
	for id in existing_targets:
		assert(is_same(existing_targets[id]["entity"], new_targets[id]["entity"]))
	var station_id: int = E.station_target_id(state, index)
	var yard_id: int = E.shipyard_target_id(state, index, 0)
	assert(new_targets[station_id]["position"] == point and not existing_targets.has(station_id))
	assert(E.shipyard_target_location(state, yard_id) == Vector2i(index, 0) and not existing_targets.has(yard_id))
	assert(E.shipyard_target_location(state, station_id) == Vector2i(-1, -1))
	E.step(state, 0.1)
	assert(state["elapsed"] > 0.0)
	assert(site["population"] == 30.0)
	assert(E.station_position(state, index, 0.0) == point)
	assert(E.territory_is_claimed(state, point))
	assert(E.team_vision(state, 1).has(E.vision_cell(point)))
	var fog = FOG.new()
	fog.update(state, 1, 1, map_data["size"])
	assert(fog.station_visible(state, index, map_data["size"]))
	assert(fog.system_view(state, index, map_data["size"])["owner"] == 1)
	fog.update(state, 2, 2, map_data["size"])
	assert(not fog.station_visible(state, index, map_data["size"]))
	assert(fog.system_view(state, index, map_data["size"]).is_empty())
	var freighter: Dictionary = {}
	for ship in state["ships"]:
		if ship["kind"] == "ship" and int(ship["owner"]) == 1:
			freighter = ship
			break
	assert(not freighter.is_empty())
	freighter["position"] = point.move_toward(center, 750.0)
	freighter["dest"] = index
	var route: Array[int] = E._rally_path(state, int(freighter["at"]), index)
	assert(route == [0, index])
	E._set_route(freighter, route)
	assert(E._civilian_route_safe(state, freighter, E.planet_teams(state), 1))
	var docked: bool = false
	for attempt in range(100):
		if E._move(state, freighter, 0.1, Vector2.INF, -1, E.STATION_DOCK_RANGE):
			docked = true
			break
	assert(docked and int(freighter["at"]) == index)
	assert((freighter["position"] as Vector2).distance_to(point) <= E.STATION_DOCK_RANGE + E.EPS)
	var fighter_id: int = state["next_id"]
	state["next_id"] = fighter_id + 1
	site["yards"][0]["job"] = fighter_id
	var yard_point: Vector2 = E.shipyard_position(state, index, 0, float(state["elapsed"]))
	freighter["position"] = yard_point
	E._finish(state, index, site, {"id": fighter_id, "kind": "fighter", "population_allocated": 1.0})
	site["yards"][0]["job"] = -1
	var fighter: Dictionary = state["ships"].back()
	assert(fighter["origin"] == index and region["systems"].has(fighter["at"]))
	assert((fighter["position"] as Vector2).distance_to(yard_point) >= E.SHIP_CLEARANCE)
	var damage_point: Vector2 = point.move_toward(center, E.STATION_REPAIR_RANGE + 180.0)
	fighter["position"] = damage_point
	fighter["hp"] *= 0.5
	var damaged_hp: float = fighter["hp"]
	E.step(state, 0.1)
	assert(fighter.get("repair_site", -1) == index)
	for step in range(100):
		E.step(state, 0.1)
		if float(fighter["hp"]) > damaged_hp and (fighter["position"] as Vector2).distance_to(point) <= E.STATION_REPAIR_RANGE + 0.01:
			break
	assert((fighter["position"] as Vector2).distance_to(point) <= E.STATION_REPAIR_RANGE + 0.01)
	assert(float(fighter["hp"]) > damaged_hp)
	var combat_frame := COMBAT_FRAME.new()
	combat_frame.station_targets[station_id] = index
	combat_frame.damage[station_id] = E.STATION_HP
	E._resolve_combat_damage(state, E.military_graph(state), combat_frame, state["ships"])
	E.step(state, 0.1)
	assert(not E.has_station(site) and site["owner"] == 0)
	assert(state["planets"].size() == index + 1 and E.station_position(state, index, 0.0) == point)
	assert(not E.territory_is_claimed(state, point) and not E.service_targets(state).has(station_id))
	assert(fighter.get("repair_site", -1) != index)
	print("PASS: runtime station claims, stable targets, docking, fighter launch, repair and loss")

func _test_found_station_order() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	map_data["targeted_station_founding"] = true
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var home: Dictionary = state["planets"][0]
	var region: Dictionary = map_data["regions"][0]
	var center: Vector2 = region["center"]
	var home_point: Vector2 = map_data["points"][0]
	var point: Vector2 = center + home_point.direction_to(center) * float(region["radius"]) * 0.85
	var ids: Array[int] = []
	for offset in range(2):
		var id: int = int(state["next_id"])
		state["next_id"] = id + 1
		E._finish(state, 0, home, {"id": id, "kind": "colony_ship", "population_allocated": 30.0})
		state["ships"].back()["position"] = point.move_toward(center, 400.0 + offset * 40.0)
		ids.append(id)
	var blocked: Dictionary = {"kind": "found_station", "target": -1, "point": home_point}
	var candidates: Array = state["ships"].filter(func(ship: Dictionary) -> bool: return ids.has(int(ship["id"])))
	assert(not E.authority_unit_orders_for(state, 2, [{"ids": ids, "order": blocked}], false))
	assert(candidates.all(func(ship: Dictionary) -> bool: return not ship.has("foundation_failed_at")))
	assert(E.authority_unit_orders_for(state, 1, [{"ids": ids, "order": blocked}], false))
	assert(candidates.all(func(ship: Dictionary) -> bool: return ship.has("foundation_failed_at") and not ship.has("unit_order")))
	assert(E.authority_unit_orders_for(state, 1, [{"ids": ids, "order": {"kind": "found_station", "target": -1, "point": point}}], false))
	var index: int = state["planets"].size()
	for tick in range(45):
		E.step(state, 1.0)
	assert(state["planets"].size() == index + 1)
	var site: Dictionary = state["planets"][index]
	assert(site["owner"] == 1 and E.station_position(state, index, 0.0) == point)
	assert(site["population"] == 30.0 and E.station_port_count(site) == 2)
	var surviving: Array = state["ships"].filter(func(ship: Dictionary) -> bool: return ids.has(int(ship["id"])))
	assert(surviving.size() == 1 and surviving[0].has("foundation_failed_at") and not E.colony_morphing(surviving[0]))
	var anchor: int = -1
	for candidate in region["systems"]:
		if not E.territory_is_claimed(state, map_data["points"][candidate]):
			anchor = int(candidate)
			break
	assert(anchor >= 0)
	var anchor_point: Vector2 = map_data["points"][anchor]
	var survivor: Dictionary = surviving[0]
	survivor["position"] = anchor_point.move_toward(center, 400.0)
	survivor["cargo"]["Metals"] = 5.0
	assert(not E.authority_colonize_for(state, 1, int(survivor["id"]), anchor))
	assert(not E.authority_unit_orders_for(state, 1, [{"ids": [survivor["id"]], "order": {"kind": "colonize", "target": anchor}}], false))
	assert(E.authority_unit_orders_for(state, 1, [{"ids": [survivor["id"]], "order": {"kind": "found_station", "target": anchor, "point": anchor_point + Vector2(120, 50)}}], false))
	assert(E.unit_order_point(state, E.military_graph(state), survivor, survivor["unit_order"]) == anchor_point)
	for tick in range(45):
		E.step(state, 1.0)
	var star_site: Dictionary = state["planets"][anchor]
	assert(state["planets"].size() == index + 1 and E.has_station(star_site))
	assert(star_site["owner"] == 1 and E.station_port_count(star_site) == 4 and E.station_population_growth(star_site) >= 1.0)
	assert(is_equal_approx(star_site["stock"]["Metals"], 5.0))
	print("PASS: targeted founding at exact coordinates and star anchors, own-claim rejection and competing hull survival")

func _initialize() -> void:
	if "--found-station-only" in OS.get_cmdline_user_args():
		_test_found_station_order()
		quit()
		return
	if "--runtime-station-only" in OS.get_cmdline_user_args():
		_test_runtime_station_tick()
		quit()
		return
	if "--pickup-feedback-only" in OS.get_cmdline_user_args():
		_test_pickup_feedback()
		_test_asteroid_inventory()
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
	assert(miner.get("mining_active", false) and is_equal_approx(float(miner["cargo"]["Metals"]), 0.0625))
	chunk["remaining"] = 0.025
	E._miner_extract(state, miner, field, 0, [{"Metals": 24.0, "Crystals": 0.0}], 0.1)
	assert(field["chunks"].is_empty() and is_equal_approx(float(miner["cargo"]["Metals"]), 0.0875))
	assert(not miner.has("collection_text"))

func _test_asteroid_inventory() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var home: Dictionary = state["map"]["fields"][0]
	var empty_count: int = 0
	var emptied_id: int = -1
	var ore_total: float = 0.0
	for chunk in home["chunks"]:
		if chunk["resource"] == "":
			assert(chunk["initial"] == 0.0 and chunk["remaining"] == 0.0)
			empty_count += 1
			emptied_id = int(chunk["id"])
		else:
			assert(chunk["resource"] == "Metals")
			var amount: float = float(chunk["remaining"]) / float(home["Metals"])
			assert(amount >= 9.0 and amount <= 26.0)
			ore_total += float(chunk["remaining"])
	assert(empty_count == floori(float(home["chunks"].size()) * 0.2))
	var stock: Dictionary = E.field_inventory(home)
	assert(is_equal_approx(float(stock["Metals"]), ore_total) and stock["Crystals"] == 0.0)
	var miner: Dictionary = state["ships"][0]
	assert(miner["kind"] == "miner" and E.discovered(state, 1, "fields", 0))
	assert(not E.command_miners(state, 1, [miner["id"]], 0, emptied_id))
	assert(not E.issue_unit_order(state, 1, [miner["id"]], {"kind": "mine", "target": 0, "chunk": emptied_id}, true))
	assert(E.command_miners(state, 1, [miner["id"]], 0))
	print("PASS: empty asteroids persist without ore, targeted mining rejects them, and occupied home rocks use one-tenth inventory")
