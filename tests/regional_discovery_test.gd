extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")
const FOG = preload("res://scripts/fog_of_war.gd")

func _initialize() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST, "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["fog_of_war"] = true
	var ship: Dictionary = state["ships"][3]
	var gate: Dictionary = map_data["gates"][0]
	var partner: Dictionary = map_data["gates"][1]
	var order: Array = [{"ids": [ship["id"]], "order": {"kind": "regional_gate", "target": 0}}]
	assert(not E.discovered(state, 1, "gates", 0))
	assert(not E.authority_unit_orders_for(state, 1, order, false))
	ship["position"] = gate["position"]
	E.update_exploration(state)
	assert(E.discovered(state, 1, "gates", 0))
	assert(not E.discovered(state, 2, "gates", 0))
	assert(not E.discovered(state, 1, "gates", 1))
	assert(not E.discovered(state, 1, "planets", 2))
	assert(E.regional_gate_connection(state, 1, 0)["destination_region"] == partner["region"])
	assert(E.regional_gate_connection(state, 1, 1).is_empty())
	assert(not E.authority_unit_orders_for(state, 2, order, false))
	assert(E.authority_unit_orders_for(state, 1, order, false))
	assert(E.authority_unit_orders_for(state, 1, [{"ids": [ship["id"]], "order": {"kind": "hold"}}], true))
	for tick in range(20):
		E.step(state, 1.0)
		assert(T.region_at(map_data, ship["position"]) == gate["region"])
	assert(state["regional_gate_deadlines"].has(0))
	E.step(state, 1.0)
	assert(T.region_at(map_data, ship["position"]) == partner["region"])
	assert(E.discovered(state, 1, "gates", 1))
	assert(not E.authority_unit_orders_for(state, 1, order, false))
	for tick in range(3):
		E.step(state, 1.0)
	assert(bool(ship.get("holding", false)))
	assert(ship["regional_jump_sequence"] == 1)
	var fog = FOG.new()
	fog.update(state, 1, 1, map_data["size"])
	assert(fog._initial_map["regional_preset"] == "Hub")
	assert(fog._initial_map["points"] == map_data["points"])
	assert(fog.discovered(state, 1, "gates", 0))
	_test_regional_vision()
	print("PASS: private gate discovery, connection without remote survey, authenticated explicit transit, queued hold and regional fog template")
	_test_gate_status_presence()
	quit()

# A deliberately enlarged sensor reaches the neighboring disk geometrically.
# Neither live authority coverage nor the cached client mask may reveal it.
func _test_regional_vision() -> void:
	var map_data: Dictionary = M.generate(827, 2, "Hub", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST)
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var craft: Dictionary = state["ships"][3]
	craft["kind"] = "scout"
	var home: Dictionary = map_data["regions"][0]
	var remote: Dictionary = map_data["regions"][2]
	var direction: Vector2 = (home["center"] as Vector2).direction_to(remote["center"])
	craft["position"] = home["center"] + direction * (float(home["radius"]) - 200.0)
	var outside: Vector2 = home["center"] + direction * (float(home["radius"]) + 500.0)
	var remote_edge: Vector2 = remote["center"] - direction * (float(remote["radius"]) - 500.0)
	var rewards: Array = []
	for i in range(40):
		rewards.append("rank_sensor")
	state["objectives"] = {1: {"rewards": rewards}}
	var cache: Dictionary = {}
	var rows: Dictionary = E.team_vision_rows(state, 1, cache)
	var cells: Dictionary = E.team_vision(state, 1)
	assert(cells.has(E.vision_cell(craft["position"])))
	assert(not cells.has(E.vision_cell(outside)))
	assert(not cells.has(E.vision_cell(remote_edge)))
	assert(not E.vision_rows_has(rows, E.vision_cell(outside)))
	assert(not E.vision_rows_has(rows, E.vision_cell(remote_edge)))
	var enemy: Dictionary = {}
	for other in state["ships"]:
		if int(other["owner"]) == 2:
			enemy = other
			break
	assert(not enemy.is_empty())
	enemy["position"] = remote_edge
	assert(not E.team_sensor_contacts(state, 1, rows, true).has(enemy["id"]))
	assert(E.initialize_diplomacy(state))
	assert(E.diplomacy_declare_war(state, 1, 2))
	var frame = preload("res://scripts/combat_frame.gd").new()
	frame.positions[enemy["id"]] = remote_edge
	frame.team_by_id[enemy["id"]] = 2
	frame.by_id[enemy["id"]] = enemy
	assert(not E._stance_valid(state, frame, 1, enemy["id"], craft["position"]))
	assert(E._stance_valid(state, frame, 1, enemy["id"], remote_edge))
	craft["position"] = remote_edge
	rows = E.team_vision_rows(state, 1, cache)
	assert(E.vision_rows_has(rows, E.vision_cell(remote_edge)))
	assert(not E.vision_rows_has(rows, E.vision_cell(outside)))
	assert(E.team_vision(state, 1).has(E.vision_cell(remote_edge)))
	print("PASS: regional vision cannot illuminate void or remote disk, including cached post-jump coverage")

# Public chart markers do not imply surveyed connections or remote activity.
func _test_gate_status_presence() -> void:
	var map_data: Dictionary = M.generate(827, 3, "Ring", M.DEFAULT_PIRATES, {}, M.MODE_CONQUEST)
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3])
	state["fog_of_war"] = true
	state["ships"] = []
	var expected: Dictionary = {}
	for gate in map_data["gates"]:
		if int(gate["region"]) == 0 or int(map_data["gates"][gate["destination"]]["region"]) == 0:
			expected[gate["id"]] = true
	assert(not expected.is_empty() and expected.size() < map_data["gates"].size())
	assert(E.regional_gate_status_ids(state, 1) == expected)
	assert(E.regional_gate_connection(state, 1, 0).is_empty())
	# An occupied home station alone suffices; a ship elsewhere adds its
	# incident connections without surveying that region's planets.
	var remote: int = 1
	var point: Vector2 = map_data["regions"][remote]["center"]
	var craft: Dictionary = {"owner": 1, "position": point, "hp": 10.0}
	state["ships"] = [craft]
	var extended: Dictionary = expected.duplicate()
	for gate in map_data["gates"]:
		if int(gate["region"]) == remote or int(map_data["gates"][gate["destination"]]["region"]) == remote:
			extended[gate["id"]] = true
	assert(extended.size() > expected.size())
	assert(E.regional_gate_status_ids(state, 1) == extended)
	craft["hp"] = 0.0
	assert(E.regional_gate_status_ids(state, 1) == expected)
	craft["hp"] = 10.0
	craft["owner"] = 2
	assert(E.regional_gate_status_ids(state, 1) == expected)
	state["planets"][0]["owner"] = 0
	assert(E.regional_gate_status_ids(state, 1).is_empty())
	state["fog_of_war"] = false
	assert(E.regional_gate_status_ids(state, 1).size() == map_data["gates"].size())
	print("PASS: gate state visibility follows own live regional presence at both endpoints")
