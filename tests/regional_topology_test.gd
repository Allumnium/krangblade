extends SceneTree
const MAP = preload("res://scripts/planet_map.gd")
const TOPOLOGY = preload("res://scripts/regional_topology.gd")

func _initialize() -> void:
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
