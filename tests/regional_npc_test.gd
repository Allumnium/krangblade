extends SceneTree
const T = preload("res://scripts/regional_topology.gd")
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")

func _initialize() -> void:
	for preset in T.PRESETS:
		for count in [1, 2, 4, 8]:
			for seed_value in [1, 827, 7021]:
				var players: Dictionary = {}
				var ordered: Array[int] = []
				for player in range(1, count + 1):
					players[player] = {"team": player}
					ordered.append(player)
				var graph: Dictionary = M.generate(seed_value, count, "", M.DEFAULT_PIRATES, {}, "Crown of the Sun", preset)
				var state: Dictionary = E.create(graph, players, ordered)
				assert(E.initialize_imperial_core(state))
				var capital: Dictionary = state["planets"][graph["imperial_system"]]
				assert(capital["yards"].size() == 1 and capital["yards"][0]["level"] == E.MAX_SHIPYARD_LEVEL)
				assert(E.attachment_at_port(capital, 2)["kind"] == "agriculture")
				assert(E.attachment_at_port(capital, 3)["kind"] == "warehouse")
				assert(capital["buildings"].is_empty() and E.free_attachment_port(capital) == 4)
				assert(E.station_population_growth(capital) > E.STATION_POPULATION_GROWTH)
				assert(float(capital["stock"]["Crystals"]) > 0.0)
				_check_capital_defenses(state)
				assert(E.initialize_frontier_pirates(state))
				var bases: int = 0
				for craft in state["ships"]:
					assert(T.region_at(graph, craft["position"]) >= 0)
					if craft["kind"] == "pirate_base":
						bases += 1
						assert(T.region_at(graph, craft["position"]) == graph["system_regions"][craft["origin"]])
						assert(T.region_at(graph, E.pirate_yard_position(craft)) == T.region_at(graph, craft["position"]))
				assert(bases == clampi(count + 1, 3, 5))
	print("PASS: 24 Crown maps, layered Imperial defenses and NPC openings entirely inside regions")
	_test_fleets()
	_test_recruitment()
	_test_easy_crown_scout()
	quit()

func _check_capital_defenses(state: Dictionary) -> void:
	var index: int = state["map"]["imperial_system"]
	var center: Vector2 = state["map"]["points"][index]
	var belt: Dictionary = state["map"]["fields"][index]
	var rock_extent: float = float(belt["orbit_radius"]) * 1.13 + M.ASTEROID_MAX_RADIUS
	var walls: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "wall_segment")
	var cannons: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "defense_cannon")
	var expected: int = maxi(1, int(state["planets"][index]["planet_count"]))
	assert(walls.size() == E.IMPERIAL_WALL_SEGMENTS and cannons.size() == expected, "Unexpected defense count on seed %s." % state["map"]["seed"])
	var perimeter_count: int = 0
	var mounts: Dictionary = {}
	for cannon in cannons:
		assert(cannon["owner"] == state["imperial_owner"] and E.static_complete(cannon))
		var point: Vector2 = cannon["position"]
		var radius: float = center.distance_to(point)
		if radius <= rock_extent:
			assert(radius <= 610.1)
			continue
		var mounted: bool = false
		for wall in walls:
			var midpoint: Vector2 = wall["position"]
			if point.distance_to(midpoint) > 80.0 or point.direction_to(midpoint).dot(cannon["heading"]) < 0.999:
				continue
			assert(radius < center.distance_to(midpoint) and not mounts.has(wall["id"]))
			mounts[wall["id"]] = true
			mounted = true
			break
		assert(mounted, "Outer cannon is not aligned behind a distinct wall section.")
		perimeter_count += 1
	assert(perimeter_count == ceili(float(expected) * 0.5))

func _test_fleets() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, "Crown of the Sun", "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	assert(E.initialize_imperial_core(state))
	state["fog_of_war"] = false
	var empire: int = state["imperial_owner"]
	state["_ai_schedule"] = {empire: INF}
	for owner in [1, empire]:
		var home: int = 0 if owner == 1 else 2
		var goal: int = 2 if owner == 1 else 0
		var source: Dictionary = map_data["gates"][0 if owner == 1 else 1]
		var destination: Dictionary = map_data["gates"][source["destination"]]
		var fighters: Array = []
		for slot in range(2):
			E._finish(state, home, state["planets"][home], {"id": 9000 + owner * 10 + slot, "kind": "fighter", "population_allocated": 5.0, "spawn_offset": Vector2.ZERO, "starting_fleet": true})
			fighters.append(state["ships"].back())
		fighters[0]["position"] = source["position"]
		fighters[1]["position"] = destination["position"]
		var armada: int = E._new_armada_id(state)
		for craft in fighters:
			E._join_armada(craft, armada)
		state["ai_task_forces"] = {owner: {armada: {"goal": goal, "target": -1, "phase": "deploy"}}}
		var graph: Dictionary = E.military_graph(state)
		E._ai_task_forces(state, graph, owner, home, goal, -1, fighters, home, 0)
		assert(state["ai_task_forces"][owner][armada]["phase"] == "deploy")
		assert(T.region_at(map_data, fighters[0]["local_move_target"]) == destination["region"])
		assert(T.region_at(map_data, fighters[1]["local_move_target"]) == destination["region"])
		# Keep only this cohort, so combat at the far gateway cannot cancel the fixture's orders.
		state["ships"] = fighters
		for tick in range(21):
			E.step(state, 1.0)
		assert(fighters[0].get("regional_jump_sequence", 0) == 1)
		assert(T.region_at(map_data, fighters[0]["position"]) == destination["region"])
	print("PASS: ordinary and Imperial AI split task forces deploy across a gateway without void regrouping")

func _test_recruitment() -> void:
	var map_data: Dictionary = M.generate(827, 2, "", M.DEFAULT_PIRATES, {}, "Crown of the Sun", "Hub")
	var state: Dictionary = E.create(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	assert(E.initialize_frontier_pirates(state))
	var base: Dictionary = {}
	var rogue: Dictionary = {}
	for craft in state["ships"]:
		if craft["kind"] == "pirate_base" and T.region_at(map_data, craft["position"]) == 2:
			base = craft
		elif bool(craft.get("rogue", false)):
			rogue = craft
	assert(not base.is_empty() and not rogue.is_empty())
	rogue["position"] = map_data["gates"][0]["position"]
	rogue["at"] = 0
	E._make_rogue(rogue)
	rogue["pirate_phase"] = "recruit"
	state["ships"] = [base, rogue]
	for tick in range(21):
		E.step(state, 1.0)
	assert(rogue.get("regional_jump_sequence", 0) == 1)
	assert(T.region_at(map_data, rogue["position"]) == 2)
	assert(rogue["pirate_phase"] == "recruit")
	assert(rogue["pirate_recruit_base"] == base["id"])
	print("PASS: pirate recruitment routes through a gateway and retains its live base target")

# Easy Crown must survey disconnected territory too, without relying on the
# Normal/Hard Imperial favor strategy to create and activate a Scout.
func _test_easy_crown_scout() -> void:
	for preset in T.PRESETS:
		var map_data: Dictionary = M.generate(827, 2, preset, M.DEFAULT_PIRATES, {"ai_difficulty": "Easy"})
		var state: Dictionary = E.create(map_data, {1: {"team": 1, "ai": true}, 2: {"team": 2}}, [1, 2])
		assert(E.initialize_imperial_core(state))
		assert(E.initialize_diplomacy(state))
		state["fog_of_war"] = true
		var home: Dictionary = state["planets"][0]
		home["buildings"] = {"Metals": 1, "Food": 1}
		home["stock"]["Metals"] = 200.0
		var graph: Dictionary = E.military_graph(state)
		E._ai_turn(state, graph, 1)
		assert(home["queue"].size() == 1 and home["queue"][0]["kind"] == "scout")
		var job: Dictionary = home["queue"][0]
		E._ai_turn(state, graph, 1)
		assert(home["queue"].size() == 1 and home["queue"][0]["id"] == job["id"])
		E._finish(state, 0, home, job)
		var scout: Dictionary = state["ships"].back()
		assert(scout["kind"] == "scout")
		E._ai_turn(state, graph, 1)
		assert(E.autocast_enabled(scout, "explore"))
		assert(not E._ai_census(state, 1, 0)["fighters"].has(scout))
		assert(not home["queue"].any(func(item: Dictionary) -> bool: return item["kind"] == "scout"))
		# Exercise normal autonomous exploration rather than issuing a manual gate order.
		var gate: Dictionary = map_data["gates"][0]
		scout["position"] = gate["position"]
		E.update_exploration(state)
		state["ships"] = [scout]
		state["_ai_schedule"] = {1: INF, int(state["imperial_owner"]): INF}
		for tick in range(21):
			E.step(state, 1.0)
		assert(scout.get("regional_jump_sequence", 0) == 1)
		assert(T.region_at(map_data, scout["position"]) == map_data["gates"][gate["destination"]]["region"])
	print("PASS: Easy Crown AI produces one Scout, enables exploration, keeps it out of combat groups and traverses Hub/Ring gateways")
