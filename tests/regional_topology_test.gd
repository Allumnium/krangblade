extends SceneTree
const MAP = preload("res://scripts/planet_map.gd")
const TOPOLOGY = preload("res://scripts/regional_topology.gd")
const ECON = preload("res://scripts/economy_rules.gd")

func _initialize() -> void:
	if "--sparse-skirmish-only" in OS.get_cmdline_user_args():
		_test_sparse_skirmish()
		quit()
		return
	for preset in TOPOLOGY.PRESETS:
		for players in range(1, 9):
			for seed_value in [1, 827, 7021]:
				var topology: Dictionary = TOPOLOGY.generate(seed_value, players, 10000.0, preset)
				assert(topology == TOPOLOGY.generate(seed_value, players, 10000.0, preset))
				var regions: Array = topology["regions"]
				var gates: Array = topology["gates"]
				var points: Array = topology["points"]
				var names: Dictionary = {}
				for player in range(players):
					assert(topology["system_regions"][player] == player)
				assert(topology["system_regions"][players] == players)
				for region in regions:
					var cluster_name: String = region["name"]
					assert(not cluster_name.is_empty() and not names.has(cluster_name))
					names[cluster_name] = true
					assert(region["systems"].size() == 4)
					for other in regions:
						if region["id"] != other["id"]:
							assert((region["center"] as Vector2).distance_to(other["center"]) > float(region["radius"]) + float(other["radius"]))
					for system in region["systems"]:
						assert(TOPOLOGY.region_at(topology, points[system]) == region["id"])
					for goal in range(regions.size()):
						var current: int = region["id"]
						for gate_id in TOPOLOGY.gate_route(topology, current, goal):
							assert(gates[gate_id]["region"] == current)
							current = gates[gates[gate_id]["destination"]]["region"]
						assert(current == goal)
				for edge in topology["edges"]:
					assert(topology["system_regions"][edge[0]] == topology["system_regions"][edge[1]])
				for gate in gates:
					var partner: Dictionary = gates[gate["destination"]]
					assert(partner["destination"] == gate["id"] and partner["region"] != gate["region"])
					var gate_label: String = TOPOLOGY.gate_name(topology, gate)
					assert(gate_label.contains(regions[gate["region"]]["name"]) and gate_label.contains(regions[partner["region"]]["name"]))
					assert(gate_label == TOPOLOGY.gate_name(topology, partner))
					assert(TOPOLOGY.region_at(topology, gate["position"]) == gate["region"])
					assert(TOPOLOGY.region_at(topology, (gate["position"] as Vector2).lerp(partner["position"], 0.5)) == -1)
				assert(TOPOLOGY.gate_route(topology, -1, 0).is_empty())
	for preset in TOPOLOGY.PRESETS:
		for mode in ["Crown of the Sun", MAP.MODE_CONQUEST]:
			var graph: Dictionary = MAP.generate(827, 3, "", MAP.DEFAULT_PIRATES, {}, mode, preset)
			assert(graph == MAP.generate(827, 3, "", MAP.DEFAULT_PIRATES, {}, mode, preset))
			assert(graph["regional_preset"] == preset)
			assert(graph["imperial_system"] == (-1 if mode == MAP.MODE_CONQUEST else 3))
			for gate in graph["gates"]:
				assert(TOPOLOGY.region_at(graph, gate["position"]) == gate["region"])
			for region in graph["regions"]:
				var has_crystals: bool = false
				for system in region["systems"]:
					assert(TOPOLOGY.region_at(graph, graph["points"][system]) == region["id"])
					var field: Dictionary = graph["fields"][system]
					assert(field["region"] == region["id"])
					for rock in field["chunks"]:
						assert(TOPOLOGY.region_at(graph, rock["position"]) == region["id"])
						has_crystals = has_crystals or rock["resource"] == "Crystals"
				assert(has_crystals)
	assert(not MAP.generate(827, 3).has("regions"))
	var expedition: Dictionary = MAP.campaign_expedition(8101)
	var route: Dictionary = expedition["campaign_route"]
	var primary: Dictionary = expedition["gates"][route["primary_gate"]]
	assert(TOPOLOGY.region_at(expedition, primary["position"]) == 0)
	assert(TOPOLOGY.gate_route(expedition, 0, 1, {primary["id"]: true}).is_empty())
	print("PASS: shared map pipeline, scaled geometry, local crystal supply and preserved legacy generation")
	print("PASS: 48 seeded regional topologies, unique cluster names, reciprocal gate names and all-pairs routing")
	quit()

func _test_sparse_skirmish() -> void:
	for preset in TOPOLOGY.PRESETS:
		for mode in ["Crown of the Sun", MAP.MODE_CONQUEST]:
			var legacy: Dictionary = MAP.generate(827, 2, preset, MAP.DEFAULT_PIRATES, {}, mode)
			var sparse: Dictionary = MAP.generate(827, 2, preset, MAP.DEFAULT_PIRATES, {}, mode, "", true)
			assert(sparse == MAP.generate(827, 2, preset, MAP.DEFAULT_PIRATES, {}, mode, "", true))
			assert(sparse["points"].size() == sparse["regions"].size() and legacy["points"].size() > sparse["points"].size())
			assert(sparse["gates"] == legacy["gates"] and sparse["imperial_system"] == legacy["imperial_system"])
			assert(not ECON.station_founding_enabled({"map": legacy}))
			assert(sparse["fields"].size() == legacy["fields"].size())
			for index in range(sparse["fields"].size()):
				var field: Dictionary = sparse["fields"][index]
				var original: Dictionary = legacy["fields"][index]
				var region: Dictionary = sparse["regions"][field["region"]]
				assert(region["systems"].size() == 1)
				assert(ECON.field_access_systems(sparse, field) == region["systems"])
				assert(field["position"] == original["position"] and field["chunks"] == original["chunks"])
			var state: Dictionary = ECON.create_match(sparse, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
			assert(ECON.station_founding_enabled(state))
			state["fog_of_war"] = true
			if mode == MAP.MODE_CONQUEST:
				ECON.initialize_conquest(state)
			else:
				ECON.initialize_imperial_core(state)
				ECON.initialize_frontier_pirates(state)
			ECON.initialize_diplomacy(state)
			for tick in range(4):
				ECON.step(state, 0.5)
			assert(state["elapsed"] >= 2.0)
			if preset == "Hub" and mode == MAP.MODE_CONQUEST:
				_test_ai_foundation_fallback(state)
	print("PASS: sparse regional skirmish preserves resource fields, gates, and mode startup")

func _test_ai_foundation_fallback(state: Dictionary) -> void:
	state["ai_players"].clear()
	var id: int = state["next_id"]
	state["next_id"] = id + 1
	ECON._finish(state, 0, state["planets"][0], {"id": id, "kind": "colony_ship", "population_allocated": 30.0})
	var ship: Dictionary = state["ships"].back()
	ECON._ai_resettle(state, 1)
	var order: Dictionary = ship.get("unit_order", {})
	assert(order.get("kind", "") == "found_station" and int(order["target"]) == -1)
	var point: Vector2 = order["point"]
	assert(not ECON.territory_is_claimed(state, point))
	ECON._ai_resettle(state, 1)
	assert(is_same(ship["unit_order"], order))
	var index: int = state["planets"].size()
	for tick in range(120):
		ECON.step(state, 1.0)
		if state["planets"].size() > index:
			break
	assert(state["planets"].size() == index + 1)
	assert(state["planets"][index]["owner"] == 1 and ECON.station_position(state, index, 0.0) == point)
	var graph: Dictionary = ECON.military_graph(state)
	ECON._destroy_station(state, graph, 0)
	assert(ECON.military_home(state, 1) == index)
	ECON._ai_turn(state, graph, 1)
	assert(ECON.military_policy(state, 1, "fighter").has(0))
	print("PASS: AI finds an unclaimed deep-space site when no star is available")
