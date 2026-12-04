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
	print("PASS: private gate discovery, connection without remote survey, authenticated explicit transit, queued hold and regional fog template")
	quit()
