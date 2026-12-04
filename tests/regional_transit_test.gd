extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const G = preload("res://scripts/regional_transit.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")
const CODEC = preload("res://scripts/snapshot_codec.gd")
const WORKER = preload("res://scripts/authority_worker.gd")

func _initialize() -> void:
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
	quit()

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
	for tick in range(20):
		E.step(state, 1.0)
		assert(T.region_at(map_data, ship["position"]) == gate["region"])
	assert(state["regional_gate_deadlines"].has(0))
	var worker = WORKER.new()
	var before_jump: Dictionary = worker._copy_snapshot(state)
	var wire: Dictionary = CODEC.encode_replica(before_jump, before_jump["map"], true)
	assert(wire["regional_gate_deadlines"] == before_jump["regional_gate_deadlines"])
	assert(CODEC.restore_map_ore(wire["_wire_map_template"], wire["_wire_ore"])["gates"] == map_data["gates"])
	E.step(state, 1.0)
	assert(T.region_at(map_data, ship["position"]) == 2)
	assert(ship["regional_jump_sequence"] == 1)
	var after_jump: Dictionary = worker._copy_snapshot(state)
	assert(before_jump["regional_gate_deadlines"].has(0) and not after_jump["regional_gate_deadlines"].has(0))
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
