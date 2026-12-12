extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")
const CODEC = preload("res://scripts/snapshot_codec.gd")
const WORKER = preload("res://scripts/authority_worker.gd")

func _initialize() -> void:
	_test_reactor_charge()
	_test_gateway_lifecycle()
	_test_hyperspace_motion()
	_test_hyperspace_isolation()
	_test_hyperspace_deferred_orders()
	_test_integrated_reactor_transit()
	_test_always_open_transit()
	var map_data: Dictionary = T.generate(827, 2, 10000.0, "Hub")
	var gate: Dictionary = map_data["gates"][0]
	var exit: Dictionary = map_data["gates"][1]
	var point: Vector2 = gate["position"]
	var target: Vector2 = exit["position"]
	var a: Dictionary = {"id": 1, "owner": 1, "hp": 10.0, "position": point, "unit_order": {"kind": "position", "point": target}, "order_queue": [{"kind": "stop"}]}
	var b: Dictionary = {"id": 2, "owner": 2, "hp": 10.0, "position": point + Vector2(40, 0)}
	var reverse: Dictionary = {"id": 3, "owner": 2, "hp": 10.0, "position": target}
	var idle: Dictionary = {"id": 4, "owner": 1, "hp": 10.0, "position": point}
	var dead: Dictionary = {"id": 5, "owner": 2, "hp": 0.0, "position": point}
	var state: Dictionary = {"map": map_data, "ships": [a, b, reverse, idle, dead], "elapsed": 0.0}
	assert(T.region_at(map_data, G.clip_motion(map_data, point, target)) == gate["region"])
	assert(G.next_gate(map_data, point, target) == 0)
	a["_regional_gate_intent"] = 0
	G.settle(state)
	assert(state["regional_gate_deadlines"][0] == 20.0)
	state["elapsed"] = 7.0
	a["_regional_gate_intent"] = 0
	b["_regional_gate_intent"] = 0
	reverse["_regional_gate_intent"] = 1
	G.settle(state)
	assert(state["regional_gate_deadlines"] == {0: 20.0, 1: 27.0})
	state["elapsed"] = 19.99
	a["_regional_gate_intent"] = 0
	b["_regional_gate_intent"] = 0
	reverse["_regional_gate_intent"] = 1
	G.settle(state)
	assert(a["position"] == point and b["position"] == point + Vector2(40, 0))
	state["elapsed"] = 20.0
	a["_regional_gate_intent"] = 0
	b["_regional_gate_intent"] = 0
	reverse["_regional_gate_intent"] = 1
	dead["_regional_gate_intent"] = 0
	G.settle(state)
	assert(T.region_at(map_data, a["position"]) == exit["region"])
	assert(T.region_at(map_data, b["position"]) == exit["region"] and a["position"] != b["position"])
	assert(a["unit_order"]["point"] == target and a["order_queue"].size() == 1)
	assert(idle["position"] == point and dead["position"] == point and reverse["position"] == target)
	assert(not state["regional_gate_deadlines"].has(0))
	state["elapsed"] = 21.0
	G.settle(state)
	assert(state["regional_gate_deadlines"].is_empty())
	state["elapsed"] = 22.0
	reverse["_regional_gate_intent"] = 1
	G.settle(state)
	assert(state["regional_gate_deadlines"][1] == 42.0)
	state["elapsed"] = 42.0
	reverse["_regional_gate_intent"] = 1
	G.settle(state)
	assert(T.region_at(map_data, reverse["position"]) == gate["region"])
	print("PASS: directional charge, staggered mixed-owner transit, cancellation, dead/idle exclusion and retained orders")
	_test_authority()
	_test_regional_defenses()
	_test_weapon_ranges()
	_test_indexed_targeting()
	quit()


func _test_reactor_charge() -> void:
	for kind in E.SHIP_KINDS:
		assert(G.reactor_power(kind) > 0.0, "Missing reactor power for " + str(kind))
	assert(G.reactor_power("defense_cannon") == 0.0)
	assert(is_inf(G.reactor_charge_seconds(0.0)))
	assert(is_equal_approx(G.reactor_charge_seconds(1.0), 60.0))
	assert(is_equal_approx(G.reactor_charge_seconds(4.0), 30.0))
	assert(is_equal_approx(G.reactor_charge_seconds(400.0), 3.0))
	assert(is_equal_approx(G.reactor_charge_seconds(10000.0), 3.0))
	var charge: Dictionary = {}
	assert(is_equal_approx(G.advance_reactor_charge(charge, 1.0, 15.0), 0.25))
	assert(is_equal_approx(G.advance_reactor_charge(charge, 4.0, 15.0), 0.75))
	assert(is_equal_approx(G.advance_reactor_charge(charge, 0.0, 0.5), 0.75))
	assert(is_equal_approx(G.advance_reactor_charge(charge, 0.0, 2.5), 0.375))
	assert(is_equal_approx(G.advance_reactor_charge(charge, 0.0, 0.0), 0.375))
	assert(is_equal_approx(G.advance_reactor_charge(charge, 1.0, 7.5), 0.5))
	assert(is_equal_approx(G.advance_reactor_charge(charge, 0.0, 3.0), 0.25))
	assert(is_zero_approx(G.advance_reactor_charge(charge, 0.0, 2.5)))
	assert(charge.is_empty())
	assert(is_equal_approx(G.advance_reactor_charge(charge, 1.0, 60.0), 1.0))
	assert(is_zero_approx(G.advance_reactor_charge(charge, 0.0, 5.5)))
	var map_data: Dictionary = T.generate(827, 2, 10000.0, "Hub")
	var a: Vector2 = map_data["gates"][0]["position"]
	var b: Vector2 = map_data["gates"][1]["position"]
	var state: Dictionary = {"map": map_data, "ships": [
		{"kind": "fighter", "owner": 1, "hp": 1.0, "position": a},
		{"kind": "cruiser", "owner": 2, "hp": 0.1, "position": a},
		{"kind": "scout", "owner": 2, "hp": 1.0, "position": b},
		{"kind": "destroyer", "owner": 1, "hp": 0.0, "position": a},
		{"kind": "defense_cannon", "owner": 1, "hp": 100.0, "position": a},
		{"kind": "fighter", "owner": 1, "hp": 10.0, "position": a.lerp(b, 0.5)},
	]}
	var totals: Dictionary = G.endpoint_reactor_totals(state)
	assert(is_equal_approx(float(totals.get(0, 0.0)), 4.0))
	assert(is_equal_approx(float(totals.get(1, 0.0)), 0.5))
	var left: Dictionary = {}
	var right: Dictionary = {}
	assert(is_equal_approx(G.advance_reactor_charge(left, totals[0], 15.0), 0.5))
	assert(G.advance_reactor_charge(right, totals[1], 15.0) < 0.2)
	print("PASS: reactor roster, independent mixed-owner charging, dynamic rate, grace, decay and resumption")


func _test_gateway_lifecycle() -> void:
	var map_data: Dictionary = T.generate(827, 2, 10000.0, "Hub")
	var gate: Dictionary = map_data["gates"][0]
	var partner: Dictionary = map_data["gates"][1]
	var left: Dictionary = {"kind": "fighter", "owner": 1, "hp": 1.0, "position": gate["position"]}
	var right: Dictionary = {"kind": "fighter", "owner": 2, "hp": 1.0, "position": partner["position"]}
	var state: Dictionary = {"map": map_data, "ships": [left, right], "elapsed": 0.0}
	G.advance_gateway_lifecycle(state, 30.0)
	assert(not G.gateway_is_open(state, gate))
	assert(is_equal_approx(G.gateway_charge_progress(state, gate), 0.5))
	assert(is_equal_approx(G.gateway_charge_progress(state, partner), 0.5))
	state["ships"].append({"kind": "cruiser", "owner": 2, "hp": 0.1, "position": gate["position"]})
	G.advance_gateway_lifecycle(state, 15.0)
	assert(G.gateway_is_open(state, gate) and G.gateway_is_open(state, partner))
	assert(state["regional_open_pairs"].size() == 1)
	assert(state["regional_reactor_charges"].is_empty())
	# One idle ship on the remote side is sufficient to maintain both ends.
	state["ships"] = [right]
	G.advance_gateway_lifecycle(state, 100.0)
	assert(G.gateway_is_open(state, gate))
	state["ships"] = []
	G.advance_gateway_lifecycle(state, 9.5)
	G.advance_gateway_lifecycle(state, 0.0)
	assert(G.gateway_is_open(state, partner))
	# An in-flight traveler resets inactivity even without local power.
	G.advance_gateway_lifecycle(state, 100.0, {0: 1})
	G.advance_gateway_lifecycle(state, 9.5)
	assert(G.gateway_is_open(state, gate))
	state["ships"] = [left]
	G.advance_gateway_lifecycle(state, 0.5)
	state["ships"] = []
	G.advance_gateway_lifecycle(state, 9.5)
	assert(G.gateway_is_open(state, partner))
	G.advance_gateway_lifecycle(state, 0.5)
	assert(not G.gateway_is_open(state, gate) and not G.gateway_is_open(state, partner))
	assert(is_zero_approx(G.gateway_charge_progress(state, gate)))
	assert(is_zero_approx(G.gateway_charge_progress(state, partner)))
	# Reset starts a fresh independent charge.
	state["ships"] = [right]
	G.advance_gateway_lifecycle(state, 30.0)
	assert(is_equal_approx(G.gateway_charge_progress(state, partner), 0.5))
	assert(is_zero_approx(G.gateway_charge_progress(state, gate)))
	G.advance_gateway_lifecycle(state, 30.0)
	assert(G.gateway_is_open(state, gate))
	var copy: Dictionary = state.duplicate(true)
	state["ships"] = []
	G.advance_gateway_lifecycle(state, 10.0)
	assert(G.gateway_is_open(copy, partner) and not G.gateway_is_open(state, partner))
	print("PASS: independent endpoint race, bidirectional opening, idle maintenance, traveler hold, pause, timeout and reset")


func _test_hyperspace_motion() -> void:
	var map_data: Dictionary = T.generate(827, 2, 10000.0, "Hub")
	var gate: Dictionary = map_data["gates"][0]
	var partner: Dictionary = map_data["gates"][1]
	var start: Vector2 = gate["position"]
	var finish: Vector2 = partner["position"]
	var ship: Dictionary = {"id": 91, "kind": "fighter", "owner": 1, "hp": 7.0, "position": start, "cargo": {"Metals": 5.0}, "unit_order": {"kind": "regional_gate", "target": 0}, "order_queue": [{"kind": "stop"}]}
	var state: Dictionary = {"map": map_data, "ships": [ship], "regional_open_pairs": {0: 0.0}}
	var common_speed: float = E.conventional_max_ship_speed()
	assert(common_speed >= E.ship_speed("scout"))
	for kind in E.SHIP_KINDS:
		assert(common_speed >= E.ship_speed(kind))
	assert(not G.enter_hyperspace(state, ship, 0, common_speed))
	ship["_regional_gate_intent"] = 0
	ship["position"] = start.move_toward(map_data["regions"][gate["region"]]["center"], 50.0)
	assert(not G.enter_hyperspace(state, ship, 0, common_speed))
	ship["position"] = start
	assert(G.enter_hyperspace(state, ship, 0, common_speed))
	assert(not G.enter_hyperspace(state, ship, 0, common_speed))
	assert(G.endpoint_reactor_totals(state).is_empty())
	assert(G.hyperspace_traveler_counts(state) == {0: 1})
	var duration: float = start.distance_to(finish) / (common_speed * 10.0)
	assert(not G.advance_hyperspace(map_data, ship, 0.0))
	assert(ship["position"] == start)
	assert(not G.advance_hyperspace(map_data, ship, duration * 0.5))
	assert((ship["position"] as Vector2).distance_to(start.lerp(finish, 0.5)) < 0.1)
	G.advance_gateway_lifecycle(state, 100.0, G.hyperspace_traveler_counts(state))
	assert(G.gateway_is_open(state, gate))
	assert(G.advance_hyperspace(map_data, ship, duration))
	assert(not G.in_hyperspace(ship) and ship["position"] == finish)
	assert(T.region_at(map_data, ship["position"]) == partner["region"])
	assert(ship["regional_jump_sequence"] == 1 and int(ship["at"]) in map_data["regions"][partner["region"]]["systems"])
	assert(ship["owner"] == 1 and ship["hp"] == 7.0 and ship["cargo"]["Metals"] == 5.0)
	assert(ship["unit_order"]["target"] == 0 and ship["order_queue"].size() == 1)
	assert(not G.advance_hyperspace(map_data, ship, duration))
	assert(G.hyperspace_traveler_counts(state).is_empty())
	assert(is_equal_approx(float(G.endpoint_reactor_totals(state)[1]), 1.0))
	print("PASS: hyperspace intent/center entry, common speed, continuous motion, pause, traveler hold and exact arrival")


func _test_hyperspace_isolation() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var ship: Dictionary = state["ships"][3]
	var id: int = int(ship["id"])
	var owner: int = int(ship["owner"])
	ship["regional_hyperspace"] = {"pair": 0}
	ship["cloaked"] = true
	assert(not E.service_targets(state, id).has(id))
	assert(not E.ship_visible_to_team(state, ship, 2 if owner == 1 else 1))
	assert(E.ship_visible_to_team(state, ship, owner))
	var frame = E._build_combat_frame(state, E.military_graph(state), state["ships"], {}, false)
	assert(not frame.positions.has(id) and not frame.hull_slots.has(id) and not frame.by_id.has(id))
	assert(frame.hull_positions.size() == frame.hull_slots.size())
	var hp: float = float(ship["hp"])
	frame.damage[id] = 10000.0
	E._resolve_combat_damage(state, E.military_graph(state), frame, state["ships"])
	assert(float(ship["hp"]) == hp and state["ships"].has(ship))
	ship.erase("regional_hyperspace")
	assert(E.service_targets(state, id).has(id))
	print("PASS: hyperspace combat, damage, visibility and service isolation")


func _test_hyperspace_deferred_orders() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var ship: Dictionary = state["ships"][3]
	var owner: int = int(ship["owner"])
	var id: int = int(ship["id"])
	ship["position"] = map_data["gates"][0]["position"]
	ship["_regional_gate_intent"] = 0
	state["regional_open_pairs"] = {0: 0.0}
	assert(G.enter_hyperspace(state, ship, 0, E.conventional_max_ship_speed()))
	var before: Dictionary = ship.get("unit_order", {}).duplicate(true)
	var pose: Vector2 = ship["position"]
	assert(not E.issue_unit_order(state, 2 if owner == 1 else 1, [id], {"kind": "hold"}, false))
	assert(E.issue_unit_order(state, owner, [id], {"kind": "stop"}, false))
	assert(E.issue_unit_order(state, owner, [id], {"kind": "hold"}, false))
	assert(ship["regional_deferred_orders"].size() == 1)
	assert(ship["regional_deferred_orders"][0]["order"]["kind"] == "hold")
	assert(ship.get("unit_order", {}) == before and ship["position"] == pose)
	E._advance_unit_orders(state, E.military_graph(state))
	assert(G.in_hyperspace(ship) and ship.has("regional_deferred_orders"))
	assert(G.advance_hyperspace(map_data, ship, 100000.0))
	E._resume_hyperspace_orders(state, ship)
	assert(not ship.has("regional_deferred_orders"))
	assert(bool(ship.get("holding", false)))
	print("PASS: deferred replacement command, ownership rejection, no in-flight mutation and arrival dispatch")


func _test_integrated_reactor_transit() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["_regional_reactor_migration"] = true
	state["fog_of_war"] = false
	var ship: Dictionary = state["ships"][3]
	var id: int = int(ship["id"])
	var owner: int = int(ship["owner"])
	var gate: Dictionary = map_data["gates"][0]
	var partner: Dictionary = map_data["gates"][1]
	ship["position"] = gate["position"]
	assert(E.issue_unit_order(state, owner, [id], {"kind": "regional_gate", "target": 0}, false))
	var entered: bool = false
	var arrived: bool = false
	for tick in range(240):
		E.step(state, 0.5)
		if G.in_hyperspace(ship):
			entered = true
			assert(G.gateway_is_open(state, gate))
			assert(not E.service_targets(state, id).has(id))
		elif entered:
			arrived = true
			assert(ship["position"] == partner["position"])
			assert(int(ship.get("regional_jump_sequence", 0)) == 1)
			break
	assert(entered and arrived)
	assert(not state.has("regional_gate_deadlines") or state["regional_gate_deadlines"].is_empty())
	print("PASS: integrated authority reactor charging, physical traversal and arrival")


func _test_always_open_transit() -> void:
	var map_data: Dictionary = T.generate(827, 2, 10000.0, "Hub")
	var gate: Dictionary = map_data["gates"][0]
	var partner: Dictionary = map_data["gates"][1]
	var ship: Dictionary = {"id": 5, "kind": "fighter", "owner": 1, "hp": 1.0, "position": gate["position"]}
	var state: Dictionary = {"map": map_data, "ships": [ship], "regional_always_open": true}
	assert(G.gateway_is_open(state, gate) and G.gateway_is_open(state, partner))
	G.settle_reactor_transit(state, 100.0, E.conventional_max_ship_speed())
	assert(G.gateway_is_open(state, gate) and not G.in_hyperspace(ship))
	assert(state.get("regional_public_gates", {}).is_empty())
	ship["_regional_gate_intent"] = 0
	G.settle_reactor_transit(state, 0.5, E.conventional_max_ship_speed())
	assert(G.in_hyperspace(ship))
	assert(state["regional_public_gates"].has(0) and state["regional_public_gates"].has(1))
	G.settle_reactor_transit(state, 100000.0, E.conventional_max_ship_speed())
	assert(ship["position"] == partner["position"] and not G.in_hyperspace(ship))
	assert(G.gateway_is_open(state, gate) and not state.has("regional_reactor_charges"))
	print("PASS: permanently open gateways, intent-only entry and activity discovery")

func _test_authority() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var ship: Dictionary = state["ships"][3]
	var gate: Dictionary = map_data["gates"][0]
	var goal: Vector2 = map_data["points"][2]
	ship["position"] = gate["position"]
	state["fog_of_war"] = false
	var command: Array = [{"ids": [ship["id"]], "order": {"kind": "position", "target": 2, "point": goal, "move_only": true}}]
	assert(not E.authority_unit_orders_for(state, 2, command, false))
	var invalid: Array = [{"ids": [ship["id"]], "order": {"kind": "position", "target": 2, "point": (gate["position"] as Vector2).lerp(map_data["gates"][1]["position"], 0.5)}}]
	assert(not E.authority_unit_orders_for(state, 1, invalid, false))
	assert(E.authority_unit_orders_for(state, 1, command, false))
	E.step(state, 1.0)
	assert(G.in_hyperspace(ship))
	var worker = WORKER.new()
	var before_jump: Dictionary = worker._copy_snapshot(state)
	var wire: Dictionary = CODEC.encode_replica(before_jump, before_jump["map"], true)
	assert(wire["regional_always_open"])
	assert(CODEC.restore_map_ore(wire["_wire_map_template"], wire["_wire_ore"])["gates"] == map_data["gates"])
	for tick in range(240):
		E.step(state, 0.5)
		if not G.in_hyperspace(ship):
			break
	assert(T.region_at(map_data, ship["position"]) == 2)
	assert(ship["regional_jump_sequence"] == 1)
	var after_jump: Dictionary = worker._copy_snapshot(state)
	assert(G.in_hyperspace(before_jump["ships"][3]) and not G.in_hyperspace(after_jump["ships"][3]))
	assert(before_jump["ships"][3]["position"] != after_jump["ships"][3]["position"])
	assert(ship["local_move_target"] == goal)
	var before: float = (ship["position"] as Vector2).distance_to(goal)
	for tick in range(10):
		E.step(state, 1.0)
	assert((ship["position"] as Vector2).distance_to(goal) < before)
	print("PASS: authenticated move, void rejection, transit/resumption and immutable worker/wire snapshots")

# Deliberately compress two disks to a five-unit gap. Normal generated
# layouts need not be this close; isolation must not depend on spacing.
func _test_regional_defenses() -> void:
	var map_data: Dictionary = M.generate(827, 2, "Grid")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var origin: Vector2 = E.station_position(state, 0, 0.0)
	map_data["regions"] = [{"id": 0, "center": origin - Vector2(90, 0), "radius": 100.0}, {"id": 1, "center": origin + Vector2(115, 0), "radius": 100.0}]
	state["map"] = map_data
	# Isolated frame: only the remote hostile is initially in weapon range.
	var frame = preload("res://scripts/combat_frame.gd").new()
	var remote: Dictionary = {"id": 8001, "owner": 2, "kind": "fighter", "position": origin + Vector2(20, 0)}
	var local: Dictionary = {"id": 8002, "owner": 2, "kind": "fighter", "position": origin - Vector2(60, 0)}
	_add_defense_contact(frame, remote)
	var station: Dictionary = state["planets"][0]["station"]
	var battery: Dictionary = E._new_pds()
	state["planets"][0]["pds"] = {0: battery}
	var graph: Dictionary = {"points": [origin]}
	var cannon: Dictionary = {"id": 8003, "owner": 1, "kind": "defense_cannon", "position": origin, "heading": Vector2.RIGHT, "structure_level": 1}
	E._fire_station_weapons(state, frame, 1.0)
	E._fire_planetary_defenses(state, graph, frame, 1.0)
	E._fire_defense_cannon(state, frame, cannon, 1.0, false)
	assert(frame.damage.is_empty())
	assert(station["weapons"][0]["target"] == -1 and battery["target"] == -1 and float(cannon["cannon_cooldown"]) == 0.0)
	_add_defense_contact(frame, local)
	frame.hostile_cache.clear()
	frame.positive_hostile_cache.clear()
	cannon["heading"] = Vector2.LEFT
	E._fire_station_weapons(state, frame, 1.0)
	E._fire_planetary_defenses(state, graph, frame, 1.0)
	E._fire_defense_cannon(state, frame, cannon, 1.0, false)
	assert(station["weapons"][0]["target"] == local["id"] and battery["target"] == local["id"])
	assert(frame.damage.has(local["id"]) and not frame.damage.has(remote["id"]) and float(cannon["cannon_cooldown"]) > 0.0)
	# A splash centered just inside the border must not hit the nearby remote hull.
	local["position"] = origin - Vector2(5, 0)
	frame.cells.clear()
	_add_defense_contact(frame, remote)
	_add_defense_contact(frame, local)
	var ids: Array = E._missile_splash_ids(state, frame.cells, frame.positions, frame.team_by_id, 1, local["id"])
	assert(ids.has(local["id"]) and not ids.has(remote["id"]))
	var damage: Dictionary = {}
	var attacker: Dictionary = {"id": 8003, "owner": 1, "position": origin, "heading": Vector2.RIGHT}
	E._weapon_hit(state, origin, remote["position"], remote["id"], attacker, 10.0, damage, {}, {}, {}, PackedFloat64Array())
	assert(damage.is_empty())
	frame.positions[local["id"]] = origin - Vector2(60, 0)
	var ray: Dictionary = E._direct_ray(state, frame, attacker, origin, 1, E.weapon_mounts("fighter")[0], origin + Vector2(500, 0))
	assert(not ray.is_empty() and ray["target"] == -1 and T.region_at(map_data, ray["endpoint"]) == 0)
	# Nonregional legacy coverage still permits the same nearby target.
	map_data.erase("regions")
	E._weapon_hit(state, origin, remote["position"], remote["id"], attacker, 10.0, damage, {}, {}, {}, PackedFloat64Array())
	assert(damage.has(remote["id"]))
	print("PASS: regional station, planetary defense, cannon, splash, direct ray and legacy damage isolation")

func _add_defense_contact(frame: RefCounted, craft: Dictionary) -> void:
	var id: int = int(craft["id"])
	var point: Vector2 = craft["position"]
	frame.positions[id] = point
	frame.by_id[id] = craft
	frame.team_by_id[id] = int(craft["owner"])
	var cell := Vector2i(floori(point.x / E.LASER_RANGE), floori(point.y / E.LASER_RANGE))
	if not frame.cells.has(cell):
		frame.cells[cell] = []
	frame.cells[cell].append(craft)

# The firing envelope is independent of repair reach and follows mount type.
func _test_weapon_ranges() -> void:
	assert(E.BLASTER_RANGE == 540.0 and E.LASER_RANGE == 360.0)
	assert(E.MISSILE_RANGE == 2400.0 and E.RAILGUN_RANGE == 4800.0 and E.PDS_RANGE == 720.0)
	assert(E.CANNON_RANGE == [2000.0, 2000.0, 2000.0])
	assert(E.REPAIR_BEAM_RANGE == 180.0 and E.STATION_REPAIR_RANGE == 180.0)
	var expected: Dictionary = {"blaster": 540.0, "laser": 360.0, "missile": 2400.0, "railgun": 4800.0}
	for kind in ["scout", "fighter", "cruiser", "destroyer", "railgun_ship", "miner", "pirate_base"]:
		for mount in E.weapon_mounts(kind):
			var reach: float = expected[mount["type"]]
			assert(float(mount["range"]) == reach)
			var axis: Vector2 = Vector2.RIGHT.rotated(deg_to_rad(float(mount["offset"])))
			assert(E.mount_can_fire(mount, Vector2.RIGHT, axis * (reach - 1.0)))
			assert(not E.mount_can_fire(mount, Vector2.RIGHT, axis * (reach + 1.0)))
	assert(E._stance_weapon_range({"kind": "fighter"}) == E.BLASTER_RANGE)
	assert(E.preferred_engagement_range("fighter") == E.BLASTER_RANGE)
	assert(E.preferred_engagement_range("destroyer") == E.LASER_RANGE)
	var map_data: Dictionary = M.generate(827, 2, "Grid")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var origin: Vector2 = map_data["points"][0]
	for distance in [539.0, 541.0]:
		var frame = preload("res://scripts/combat_frame.gd").new()
		var fighter: Dictionary = {"id": 8001, "owner": 1, "kind": "fighter", "position": origin, "heading": Vector2.RIGHT}
		var enemy: Dictionary = {"id": 8002, "owner": 2, "kind": "fighter", "position": origin + Vector2.RIGHT * distance}
		frame.positions = {8001: fighter["position"], 8002: enemy["position"]}
		frame.by_id = {8001: fighter, 8002: enemy}
		frame.team_by_id = {8001: 1, 8002: 2}
		var target: int = E._stance_nearest(state, frame, origin, 1, E._stance_weapon_range(fighter))
		assert(target == (8002 if distance < 540.0 else -1))
		E._fire_mounted_weapons(state, frame, fighter, origin, 1, 0.1, target, true)
		assert(frame.damage.has(8002) == (distance < 540.0))
	print("PASS: exact weapon multipliers, mount range boundaries and blaster acquisition/fire")
	var fallback_frame = preload("res://scripts/combat_frame.gd").new()
	var shooter: Dictionary = {"id": 8100, "owner": 1, "kind": "fighter", "position": origin, "heading": Vector2.RIGHT}
	_add_defense_contact(fallback_frame, shooter)
	for contact in [
		{"id": 8101, "owner": 1, "position": origin + Vector2.RIGHT * 20.0},
		{"id": 8102, "owner": 2, "position": origin + Vector2.LEFT * 30.0},
		{"id": 8105, "owner": 2, "position": origin + Vector2.RIGHT * 150.0},
		{"id": 8104, "owner": 2, "position": origin + Vector2.RIGHT * 150.0},
		{"id": 8106, "owner": 2, "position": origin + Vector2.RIGHT * 250.0},
	]:
		_add_defense_contact(fallback_frame, contact)
	assert(E._mount_target(state, fallback_frame, E.weapon_mounts("fighter")[0], origin, Vector2.RIGHT, 1, 8106, true) == 8106)
	assert(not fallback_frame.target_cells_ready)
	E._fire_mounted_weapons(state, fallback_frame, shooter, origin, 1, 0.1, 8102, true)
	assert(fallback_frame.damage.has(8104) and fallback_frame.damage.size() == 1)
	fallback_frame.damage.clear()
	shooter["blaster_cooldown"] = 0.0
	E._fire_mounted_weapons(state, fallback_frame, shooter, origin, 1, 0.1, 8106, true)
	assert(fallback_frame.damage.has(8106) and fallback_frame.damage.size() == 1)
	print("PASS: mount fallback skips friendly and off-arc hulls, keeps lower-ID ties and honors valid focus")

func _test_indexed_targeting() -> void:
	var origin := Vector2(128, 64)
	var state := {"map": {}, "teams": {1: 1, 2: 2}, "ships": []}
	var frame = preload("res://scripts/combat_frame.gd").new()
	frame.positions = {8: Vector2(0, 64), -2: Vector2(256, 64)}
	frame.team_by_id = {8: 2, -2: 2}
	var mount: Dictionary = E.weapon_mounts("pirate_base")[0]
	# The first cell contains a valid hull. The structure's later cell has a
	# minimum distance equal to that hull's distance and must still be visited.
	assert(E._stance_nearest(state, frame, origin, 1, 128.0) == -2)
	assert(E._mount_target(state, frame, mount, origin, Vector2.RIGHT, 1, -1, true) == -2)
	state["map"]["regions"] = [{"id": 0, "center": Vector2(64, 64), "radius": 90.0}, {"id": 1, "center": Vector2(256, 64), "radius": 40.0}]
	assert(E._stance_nearest(state, frame, origin, 1, 128.0) == 8)
	assert(E._mount_target(state, frame, mount, origin, Vector2.RIGHT, 1, -2, true) == 8)
	state["map"].erase("regions")
	var cloud := {"center": Vector2(512, 0), "radius": 920.0, "outline": PackedVector2Array([Vector2(240, -800), Vector2(784, -800), Vector2(784, 800), Vector2(240, 800)])}
	state["map"]["nebulae"] = [cloud]
	frame = preload("res://scripts/combat_frame.gd").new()
	frame.positions = {-2: Vector2(256, 64), 7: Vector2(250, 64)}
	frame.team_by_id = {-2: 2, 7: 2}
	frame.by_id = {7: {"owner": 2, "cloaked": true}}
	state["ships"] = [{"owner": 1, "kind": "fighter", "position": Vector2(256, 66), "hp": 0.0}, {"owner": 1, "kind": "fighter", "position": Vector2(256, 700)}]
	assert(E._mount_target(state, frame, mount, origin, Vector2.RIGHT, 1, -1, true) == -1)
	state["ships"].append({"owner": 1, "kind": "fighter", "position": Vector2(256, 80)})
	var next_frame = preload("res://scripts/combat_frame.gd").new()
	next_frame.positions = frame.positions
	next_frame.team_by_id = frame.team_by_id
	next_frame.by_id = frame.by_id
	assert(E._mount_target(state, next_frame, mount, origin, Vector2.RIGHT, 1, -1, true) == -2)
	assert(E._stance_nearest(state, next_frame, origin, 1, 540.0) == -1)
	next_frame.by_id[7]["cloak_detected"] = [1]
	assert(E._mount_target(state, next_frame, mount, origin, Vector2.RIGHT, 1, -1, true) == 7)
	print("PASS: indexed targeting preserves cross-cell structure ties, regions, cloud witnesses and live cloaking")
