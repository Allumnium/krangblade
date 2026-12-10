extends SceneTree
const M = preload("res://scripts/planet_map.gd")
const E = preload("res://scripts/economy_rules.gd")
const R = preload("res://scripts/lobby_rules.gd")
const T = preload("res://scripts/regional_topology.gd")
const SAVES = preload("res://scripts/local_saves.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	if "--crown-default-only" in OS.get_cmdline_user_args():
		await _test_runtime_station_startup("", R.MODE_RTS)
		quit()
		return
	if "--runtime-station-startup" in OS.get_cmdline_user_args():
		await _test_runtime_station_startup("Hub", R.MODE_CONQUEST)
		quit()
		return
	for mode in [R.MODE_RTS, R.MODE_CONQUEST]:
		for preset in T.PRESETS:
			assert(M.valid_layout(preset))
			assert(M.layout_for_mode(preset, mode, 2) == preset)
			var map_data: Dictionary = M.generate(827, 2, preset, M.DEFAULT_PIRATES, {}, mode)
			assert(map_data["layout"] == preset and map_data["regional_preset"] == preset)
			assert(map_data == M.generate(827, 2, preset, M.DEFAULT_PIRATES, {}, mode))
	assert(not M.generate(827, 2, M.DEFAULT_LAYOUT).has("regions"))
	assert(not M.tutorial_opening(827).has("regions"))
	_test_nebula_minimum_width()
	_test_generated_nebulae()
	_test_nebula_density()
	_test_nebula_effects()
	_test_nebula_stamp_spans()
	_test_combat_stance()
	var session: Node = root.get_node("GameSession")
	session.set("threaded_authority_requested", false)
	assert(session.start_solo(1, [2], [], 827, "Hub", R.MODE_CONQUEST))
	await process_frame
	await process_frame
	await process_frame
	assert(current_scene != null)
	assert(session.economy["map"]["regional_preset"] == "Hub")
	assert(session.economy["fog_of_war"])
	var state: Dictionary = session.economy
	# Keep the opposing player out of the destination while testing unsurveyed orders.
	state["ai_players"].erase(2)
	var craft: Dictionary = state["ships"][3]
	var gate: Dictionary = state["map"]["gates"][0]
	craft["position"] = gate["position"]
	E.update_exploration(state)
	assert(E.discovered(state, 1, "gates", 0))
	assert(not E.discovered(state, 1, "gates", 1))
	# Exercise the same authenticated request used by the match and minimap.
	session.request_unit_orders([{"ids": [craft["id"]], "order": {"kind": "regional_gate", "target": 0}}], false)
	assert(craft["unit_order"]["kind"] == "regional_gate")
	for tick in range(21):
		E.step(state, 1.0)
	assert(craft.get("regional_jump_sequence", 0) == 1)
	var destination: int = int(state["map"]["gates"][gate["destination"]]["region"])
	var arrival: Vector2 = craft["position"]
	for tick in range(60):
		E.step(state, 1.0)
	assert(craft["regional_jump_sequence"] == 1)
	assert(craft.get("holding", false) and craft["position"] == arrival)
	# Emulate an exit in unsurveyed empty space. No POI knowledge is granted
	# merely to accept an ordinary move within the occupied region.
	var knowledge: Dictionary = state["explored"][1]
	for node in state["map"]["regions"][destination]["systems"]:
		knowledge["planets"].erase(node)
	for index in range(state["map"]["fields"].size()):
		if int(state["map"]["fields"][index].get("region", -1)) == destination:
			knowledge["fields"].erase(index)
	var graph: Dictionary = E.military_graph(state)
	var goal: Vector2 = arrival.move_toward(state["map"]["regions"][destination]["center"], 700.0)
	var anchor: int = E.patrol_node(state, graph, 1, goal)
	assert(anchor >= 0 and not E.discovered(state, 1, "planets", anchor))
	assert(E.patrol_node(state, graph, 2, goal) == -1)
	current_scene.match_settings.voices_muted = true
	current_scene.selected_units.assign([craft["id"]])
	current_scene._draw_projection_active = false
	current_scene.camera.zoom = 0.15 / current_scene._fit()
	current_scene.camera.set_world_center(goal, current_scene._projection_size(), state["map"]["size"])
	current_scene._command_at(current_scene._screen_point(goal), false, false, true, false, false, true)
	assert(craft.get("unit_order", {}).get("kind", "") == "position")
	assert(not craft.get("holding", false))
	assert(not E.discovered(state, 1, "planets", anchor))
	for tick in range(3):
		E.step(state, 1.0)
	assert((craft["position"] as Vector2).distance_to(goal) < arrival.distance_to(goal))
	assert(T.region_at(state["map"], craft["position"]) == destination)
	print("PASS: terminal gate hold, no automatic return, unsurveyed local movement through actual match command dispatch")
	_test_nebula_speed_cap()
	print("PASS: regional selection in both modes, legacy/tutorial preservation, solo scene startup and session gateway transit")
	session.leave_solo()
	await process_frame
	await process_frame
	quit()

func _test_runtime_station_startup(layout: String, mode: String) -> void:
	var session: Node = root.get_node("GameSession")
	session.set("threaded_authority_requested", false)
	assert(session.start_solo(1, [2], [], 827, layout, mode))
	await process_frame
	await process_frame
	var state: Dictionary = session.economy
	current_scene.match_settings.voices_muted = true
	state["ai_players"].clear()
	assert(state["map"] == M.generate_skirmish(827, 2, layout, M.DEFAULT_PIRATES, {}, mode))
	assert(state["map"]["layout"] == "Hub" and state["map"]["points"].size() == 3)
	assert(E.station_founding_enabled(state) and state["map"]["points"].size() == state["map"]["regions"].size())
	if mode == R.MODE_RTS:
		var radial := M.generate_skirmish(827, 2, "Radial", M.DEFAULT_PIRATES, {}, mode)
		assert(radial["points"].size() > 3 and not E.station_founding_enabled({"map": radial}))
	var region: Dictionary = state["map"]["regions"][0]
	var center: Vector2 = region["center"]
	var home: Vector2 = state["map"]["points"][0]
	var target: Vector2 = center + home.direction_to(center) * float(region["radius"]) * 0.85
	var id: int = int(state["next_id"])
	state["next_id"] = id + 1
	E._finish(state, 0, state["planets"][0], {"id": id, "kind": "colony_ship", "population_allocated": 30.0})
	state["ships"].back()["position"] = target.move_toward(center, 400.0)
	current_scene._center_world(target)
	current_scene.selected_units.assign([id])
	current_scene.selected_ship_id = id
	current_scene._refresh()
	current_scene._transform_selected()
	current_scene._execute_pending_command(current_scene._screen_point(target))
	for tick in range(45):
		E.step(state, 1.0)
	var site: int = E.navigation_system_count(state["map"])
	assert(state["planets"].size() == site + 1 and E.station_position(state, site, 0.0).is_equal_approx(target))
	for dimensions in [Vector2i(1280, 800), Vector2i(1024, 680)]:
		root.size = dimensions
		for frame in range(5):
			await process_frame
		current_scene._select_building_ref(Vector2i(site, 0), "station")
		await process_frame
	var target_id: int = E.station_target_id(state, site)
	for ship in state["ships"]:
		if ship["kind"] != "ship" or int(ship["owner"]) != 1:
			continue
		ship["position"] = target.move_toward(center, E.STATION_DOCK_RANGE + 180.0)
		ship["cargo"]["Metals"] = 5.0
		session.request_unit_orders([{"ids": [ship["id"]], "order": {"kind": "deposit", "target": target_id}}])
		for tick in range(80):
			E.step(state, 0.25)
			if float(ship["cargo"]["Metals"]) <= E.EPS:
				break
		break
	assert(is_equal_approx(float(state["planets"][site]["stock"]["Metals"]), 5.0))
	var slot: String = SAVES.new_manual_slot()
	session.request_save_game(slot, "Deep-Space Founding")
	assert(session.load_game(slot).is_empty())
	await process_frame
	await process_frame
	var restored: Dictionary = session.economy
	assert(E.station_founding_enabled(restored) and restored["planets"].size() == site + 1)
	assert(E.station_target_id(restored, site) == target_id and E.station_position(restored, site, 0.0).is_equal_approx(target))
	assert(is_equal_approx(float(restored["planets"][site]["stock"]["Metals"]), 5.0))
	assert(SAVES.delete_manual_match(slot))
	session.leave_solo()
	await process_frame
	print("PASS: ", mode, " match lifecycle with an authority-founded deep-space station, manual unloading and save/restore")

func _test_nebula_speed_cap() -> void:
	var players: Dictionary = {1: {"team": 1}, 2: {"team": 2}}
	var data := M.generate(827, 2, "Hub", M.DEFAULT_PIRATES, {}, R.MODE_CONQUEST)
	var state := E.create_match(data, players, [1, 2])
	var craft: Dictionary = state["ships"][3]
	var center: Vector2 = data["points"][0]
	var region: Dictionary = data["regions"][T.region_at(data, center)]
	var axis: Vector2 = center.direction_to(region["center"])
	var target := center + axis * 4000.0
	var cloud_center := center + axis * 1100.0
	data["nebulae"] = [M.make_nebula(cloud_center, Vector2(360, 360), 0.0, 827)]
	state["ships"] = [craft]
	state["fog_of_war"] = false
	for controlled in [false, true]:
		craft["position"] = cloud_center
		if controlled:
			assert(E.authority_unit_orders_for(state, 1, [{"ids": [craft["id"]], "order": {"kind": "direct_control"}}], false))
		else:
			assert(E.authority_unit_orders_for(state, 1, [{"ids": [craft["id"]], "order": {"kind": "position", "target": 0, "point": target, "move_only": true}}], false))
		var maximum := E.ship_speed(craft["kind"])
		for inside in [true, false]:
			var origin := cloud_center if inside else center + axis * 1800.0
			craft["position"] = origin
			craft["heading"] = axis
			craft["motion_angular_velocity"] = 0.0
			craft["cruise_time"] = 10.0
			craft["cruise_heading"] = axis
			craft["motion_velocity"] = axis * maximum
			if controlled:
				assert(E.authority_direct_input_for(state, 1, craft["id"], Vector3(0, 1, 0), target, false))
			E.step(state, 0.1)
			var speed: float = origin.distance_to(craft["position"]) / 0.1
			var expected: float = maximum * (0.9 if inside else 1.0)
			assert(absf(speed - expected) < 0.1, "Expected speed %.2f, got %.2f (direct=%s, nebula=%s)" % [expected, speed, controlled, inside])
	print("PASS: nebulae cap ordered and directly controlled flight at 90%; clear space keeps full speed")

func _test_nebula_stamp_spans() -> void:
	var outline := PackedVector2Array([Vector2(40, 40), Vector2(600, 40), Vector2(600, 600), Vector2(440, 600), Vector2(440, 200), Vector2(200, 200), Vector2(200, 600), Vector2(40, 600)])
	var notch := {"center": Vector2(320, 320), "radius": 400.0, "outline": outline}
	var clouds := [notch, M.make_nebula(Vector2(-270, 275), Vector2(145, 185), 0.42, 827)]
	var map_data := {"nebulae": clouds}
	var interior := Vector2(120, 320)
	var interior_rows: Dictionary = {}
	var interior_disk: Dictionary = {}
	E._stamp_nebula_vision(interior_rows, interior, 60.0, [notch], notch)
	E._stamp_vision(interior_disk, interior, 60.0, true)
	assert(not interior_disk.is_empty() and interior_rows == interior_disk)
	var disk_shapes: Dictionary = {}
	for origin: Vector2 in [Vector2(320, 760), Vector2(-120, 200), Vector2(120, 200), Vector2(440, 200), Vector2(600, 40), Vector2(122.1, 318.3)]:
		for radius: float in [135.0, 160.0, 180.0, 350.0, 1150.0]:
			var disk: Dictionary = {}
			E._stamp_vision(disk, origin, radius)
			var rows: Dictionary = {}
			var source := M.nebula_source(map_data, origin)
			E._stamp_nebula_vision(rows, origin, radius, clouds, source, disk_shapes)
			for cell: Vector2i in disk:
				var point := (Vector2(cell) + Vector2.ONE * 0.5) * E.VISION_CELL
				assert(E.vision_rows_has(rows, cell) == M.nebula_clear_line(clouds, origin, point, source), "Fog coverage differs at %s from %s (radius %s)" % [cell, origin, radius])
	print("PASS: fog spans match per-cell line of sight at concave edges and vertices")

func _test_combat_stance() -> void:
	var miner := {"id": 1, "kind": "miner", "owner": 1, "aggressive_auto": true}
	var fighter := {"id": 2, "kind": "fighter", "owner": 1}
	var state := {"ships": [miner, fighter], "elapsed": 0.0}
	assert(not E.set_autocast(state, 1, [1], "aggressive", true))
	assert(not E._allows_initiative(state, miner), "A saved aggressive Harvester must remain defensive.")
	assert(E.set_autocast(state, 1, [2], "aggressive", true))
	assert(E._allows_initiative(state, fighter))
	print("PASS: combat stance admission and defensive Harvesters from older saves")

func _test_generated_nebulae() -> void:
	var cloud_count := 0
	var between_stars := 0
	var maps_with_interstellar_clouds := 0
	var has_concave_cloud := false
	var spacing := M.RADIAL_STAR_SPACING * M.MAP_LINEAR_SCALE
	for layout in ["Radial", "Grid", "Hub", "Ring"]:
		for seed_value in [819, 827, 829, 831]:
			var data := M.generate(seed_value, 4, layout, M.DEFAULT_PIRATES, {}, R.MODE_CONQUEST)
			var clouds: Array = data["nebulae"]
			var interstellar := false
			cloud_count += clouds.size()
			for cloud: Dictionary in clouds:
				var outline: PackedVector2Array = cloud["outline"]
				var center: Vector2 = cloud["center"]
				assert(M.in_nebula(data, center))
				var area := _outline_area(outline)
				assert(area >= spacing * spacing * M.NEBULA_MIN_AREA, "Tiny fragments should not survive.")
				has_concave_cloud = has_concave_cloud or area < _outline_area(Geometry2D.convex_hull(outline)) * 0.93
				var nearby_stars := PackedVector2Array()
				for star: Vector2 in data["points"]:
					if center.distance_to(star) < spacing * 1.65 and (not data.has("regions") or T.region_at(data, center) == T.region_at(data, star)):
						nearby_stars.append(star)
				if nearby_stars.size() >= 3 and Geometry2D.is_point_in_polygon(center, Geometry2D.convex_hull(nearby_stars)):
					between_stars += 1
					interstellar = true
				for vertex in outline:
					assert(Rect2(Vector2.ZERO, data["size"]).has_point(vertex))
					assert(not data.has("regions") or T.region_at(data, vertex) == T.region_at(data, center))
				for index in range(data["points"].size()):
					var star: Vector2 = data["points"][index]
					var clearance := spacing * (0.46 if index < 4 else 0.30)
					assert(not Geometry2D.is_point_in_polygon(star, outline))
					for i in range(outline.size()):
						var nearest := Geometry2D.get_closest_point_to_segment(star, outline[i], outline[(i + 1) % outline.size()])
						assert(nearest.distance_to(star) > clearance, "A generated cloud is too close to a star.")
				for gate: Dictionary in data.get("gates", []):
					assert(not M._nebula_touches(cloud, gate["position"], T.ASSEMBLY_RADIUS))
			if interstellar:
				maps_with_interstellar_clouds += 1
	print("Procedural clouds: %d total, %d between stars on %d of 16 maps" % [cloud_count, between_stars, maps_with_interstellar_clouds])
	assert(between_stars >= cloud_count * 0.08 and maps_with_interstellar_clouds >= 8 and has_concave_cloud)
	assert(M.generate(827, 4, "Hub")["nebulae"] != M.generate(828, 4, "Hub")["nebulae"])

func _test_nebula_density() -> void:
	for layout in ["Radial", "Hub"]:
		var lots := M.generate_skirmish(827, 4, layout, M.DEFAULT_PIRATES, {"nebula_density": "Lots"}, R.MODE_RTS)
		assert(lots == M.generate_skirmish(827, 4, layout, M.DEFAULT_PIRATES, {}, R.MODE_RTS))
		assert(lots == M.generate_skirmish(827, 4, layout, M.DEFAULT_PIRATES, {"nebula_density": "invalid"}, R.MODE_RTS))
		var some_settings := {"nebula_density": "Some"}
		var some := M.generate_skirmish(827, 4, layout, M.DEFAULT_PIRATES, some_settings, R.MODE_RTS)
		assert(some == M.generate_skirmish(827, 4, layout, M.DEFAULT_PIRATES, some_settings, R.MODE_RTS))
		var none := M.generate_skirmish(827, 4, layout, M.DEFAULT_PIRATES, {"nebula_density": "None"}, R.MODE_RTS)
		assert(none["nebulae"].is_empty())
		assert(lots["points"] != some["points"] and lots["points"] != none["points"] and some["points"] != none["points"])
		assert(lots["antimatter_home_clearance"] == some["antimatter_home_clearance"] and lots["antimatter_home_clearance"] == none["antimatter_home_clearance"])
		assert(some["seed"] == 827 and none["seed"] == 827)
		var full := M.generate_skirmish(827 ^ int(M.NEBULA_SEED_SALTS["Some"]), 4, layout, M.DEFAULT_PIRATES, {}, R.MODE_RTS)
		assert(full["nebulae"].size() > 1 and some["nebulae"].size() == ceili(full["nebulae"].size() * 0.5))
		for cloud: Dictionary in some["nebulae"]:
			assert(full["nebulae"].has(cloud), "Thinning must not reshape surviving clouds.")
	print("PASS: seeded nebula density changes the layout and thins whole clouds without rescaling")

func _test_nebula_minimum_width() -> void:
	var mask := BitMap.new()
	var dimensions := Vector2i(62, 38)
	mask.create(dimensions)
	mask.set_bit_rect(Rect2i(4, 9, 17, 17), true)
	mask.set_bit_rect(Rect2i(36, 9, 17, 17), true)
	mask.set_bit_rect(Rect2i(21, 15, 15, 5), true)
	mask.set_bit_rect(Rect2i(48, 4, 3, 5), true)
	mask.set_bit_rect(Rect2i(6, 28, 34, 5), true)
	var opened := M._open_nebula_mask(mask)
	assert(opened.get_bit(12, 17) and opened.get_bit(44, 17))
	assert(not opened.get_bit(28, 17) and not opened.get_bit(49, 5) and not opened.get_bit(23, 30))
	assert(opened.opaque_to_polygons(Rect2i(Vector2i.ZERO, dimensions), 1.1).size() == 2)
	for y in range(dimensions.y):
		for x in range(dimensions.x):
			assert(not opened.get_bit(x, y) or mask.get_bit(x, y), "Opening cannot add gas back to carved clearances.")
	print("PASS: minimum nebula width removes thin bands, bridges and tails without filling clearances")

func _outline_area(outline: PackedVector2Array) -> float:
	var area := 0.0
	for i in range(1, outline.size() - 1):
		area += (outline[i] - outline[0]).cross(outline[i + 1] - outline[0])
	return absf(area) * 0.5

func _test_nebula_effects() -> void:
	var center := Vector2(10000, 10000)
	var map_data: Dictionary = {"size": Vector2(24000, 24000), "points": [], "nebulae": [M.make_nebula(center, Vector2(800, 600), 0.0, 827)]}
	var scout: Dictionary = {"id": 1, "owner": 1, "kind": "scout", "position": center, "hp": 5.0, "at": -1}
	var enemy: Dictionary = {"id": 2, "owner": 2, "kind": "fighter", "position": center + Vector2(4600, 0), "hp": 10.0}
	var state: Dictionary = {"map": map_data, "teams": {1: 1, 2: 2}, "ships": [scout, enemy], "planets": [], "elapsed": 10.0}
	var cache: Dictionary = {}
	var rows: Dictionary
	for kind in ["scout", "fighter"]:
		scout["kind"] = kind
		rows = E.team_vision_rows(state, 1, cache)
		assert(E.vision_rows_has(rows, E.vision_cell(center + Vector2(520, 0))))
		assert(not E.vision_rows_has(rows, E.vision_cell(center + Vector2(640, 0))))
		enemy["position"] = center + Vector2(600, 0)
		assert(E.ship_visible_to_team(state, enemy, 1))
		enemy["position"] = center + Vector2(601, 0)
		assert(not E.ship_visible_to_team(state, enemy, 1))
	scout["kind"] = "scout"
	scout["position"] = center + Vector2(1, 1)
	rows = E.team_vision_rows(state, 1, cache)
	assert(not E.vision_rows_has(rows, E.vision_cell(center + Vector2(560, 80))), "Fog range must use the ship's position inside the cloud, not its cell center.")
	scout["position"] = center
	rows = E.team_vision_rows(state, 1, cache)
	enemy["position"] = center + Vector2(4600, 0)
	assert(not E.team_sensor_contacts(state, 1, rows, true).has(2))
	var cloud: Array = map_data["nebulae"]
	map_data["nebulae"] = []
	rows = E.team_vision_rows(state, 1, cache)
	assert(E.vision_rows_has(rows, E.vision_cell(enemy["position"])))
	map_data["nebulae"] = cloud
	var cell: Vector2i = E.vision_cell(center)
	var neighbor := center + Vector2(1850, 0)
	map_data["nebulae"].append(M.make_nebula(neighbor, Vector2(550, 480), 0.0, 901))
	enemy["position"] = center
	scout["position"] = center - Vector2(1100, 0)
	rows = E.team_vision_rows(state, 1, cache)
	assert(not E.vision_rows_has(rows, cell) and not E.team_vision(state, 1).has(cell))
	assert(E.visible_nebula_rows(map_data, rows).is_empty())
	assert(E.vision_rows_has(rows, E.vision_cell(scout["position"])))
	var far_side := center + Vector2(1200, 0)
	assert(not E.vision_rows_has(rows, E.vision_cell(far_side)))
	assert(E.vision_rows_has(rows, E.vision_cell(center + Vector2(-1100, 2100))))
	var ally: Dictionary = {"id": 3, "kind": "scout", "owner": 1, "position": far_side + Vector2(120, 0), "hp": 5.0}
	state["ships"].append(ally)
	assert(E.vision_rows_has(E.team_vision_rows(state, 1, cache), E.vision_cell(far_side)))
	state["ships"].pop_back()
	assert(not E.ship_visible_to_team(state, enemy, 1) and not E.team_sensor_contacts(state, 1, rows, true).has(2))
	assert(not E._contact_in_range(map_data, scout["position"], center, E.sight_radius("scout"), E.sensor_radius("scout")))
	scout["position"] = center - Vector2(120, 0)
	rows = E.team_vision_rows(state, 1, cache)
	assert(E.vision_rows_has(rows, cell) and E.team_vision(state, 1).has(cell))
	var cloud_rows := E.visible_nebula_rows(map_data, rows)
	assert(E.vision_rows_has(cloud_rows, cell))
	assert(not E.vision_rows_has(cloud_rows, E.vision_cell(neighbor)))
	assert(not E.vision_rows_has(cloud_rows, E.vision_cell(center - Vector2(1100, 0))))
	assert(E.ship_visible_to_team(state, enemy, 1))
	var combat_frame = E.COMBAT_FRAME.new()
	combat_frame.positions[2] = enemy["position"]
	combat_frame.team_by_id[2] = 2
	combat_frame.by_id[2] = enemy
	assert(E._stance_valid(state, combat_frame, 1, 2, scout["position"]))
	enemy["cloaked"] = true
	assert(not E._stance_valid(state, combat_frame, 1, 2, scout["position"]), "Cloud witness reuse must not cache cloak visibility.")
	enemy.erase("cloaked")
	var next_combat_frame = E.COMBAT_FRAME.new()
	next_combat_frame.positions[2] = enemy["position"]
	next_combat_frame.team_by_id[2] = 2
	next_combat_frame.by_id[2] = enemy
	assert(not E._stance_valid({"map": map_data, "teams": state["teams"], "ships": [enemy]}, next_combat_frame, 1, 2, scout["position"]), "A new combat pass cannot retain an absent witness.")
	assert(not E.vision_rows_has(rows, E.vision_cell(neighbor)))
	enemy["position"] = neighbor
	assert(not E.ship_visible_to_team(state, enemy, 1))
	scout["position"] = center - Vector2(1100, 0)
	rows = E.team_vision_rows(state, 1, cache)
	assert(not E.vision_rows_has(rows, cell), "Previously seen cloud cells must return to fog on exit.")
	enemy["position"] = center
	scout["kind"] = "fighter"
	state["fog_of_war"] = true
	assert(not E.command_attack(state, 1, [1], 2))
	enemy["position"] = far_side
	assert(not E.command_attack(state, 1, [1], 2))
	enemy["position"] = center
	scout["position"] = center - Vector2(120, 0)
	assert(E.command_attack(state, 1, [1], 2))
	scout["hp"] = 0.0
	assert(not E.vision_rows_has(E.team_vision_rows(state, 1, cache), cell))
	assert(not E.ship_visible_to_team(state, enemy, 1))
	scout["hp"] = 5.0
	scout["kind"] = "scout"
	map_data["nebulae"].pop_back()
	scout["position"] = center - Vector2(7800, 0)
	enemy["position"] = center
	assert(not E.team_sensor_contacts(state, 1, {}).has(2))
	enemy["position"] = center + Vector2(1200, 0)
	assert(not E.team_sensor_contacts(state, 1, {}).has(2))
	assert(not E._contact_in_range(map_data, scout["position"], enemy["position"], E.sight_radius("scout"), E.sensor_radius("scout")))
	scout["position"] += Vector2(0, 2300)
	enemy["position"] += Vector2(0, 2300)
	assert(E.team_sensor_contacts(state, 1, {}).has(2))
	var disruptor: Dictionary = {"kind": "science_ship", "position": center}
	assert(not E.science_scan_ready(state, disruptor))
	disruptor["position"] = scout["position"]
	assert(E.science_scan_ready(state, disruptor))
	var cruiser: Dictionary = {"kind": "cruiser", "owner": 1, "position": center}
	state["ships"] = [cruiser]
	state["objectives"] = {1: {"rewards": ["shield_1"]}}
	E._refresh_reward_defenses(state, 0.0)
	var maximum: float = cruiser["shield"]
	assert(maximum > 5.0)
	E._refresh_reward_defenses(state, 1.0)
	assert(is_equal_approx(float(cruiser["shield"]), maximum - 5.0))
	E._refresh_reward_defenses(state, maximum)
	assert(is_zero_approx(float(cruiser["shield"])))
	cruiser["position"] = scout["position"]
	E._refresh_reward_defenses(state, 0.0)
	assert(is_zero_approx(float(cruiser["shield"])))
	E._refresh_reward_defenses(state, 1.0)
	assert(is_equal_approx(float(cruiser["shield"]), maximum * 0.05))
	var concave := PackedVector2Array([Vector2(0, 0), Vector2(400, 0), Vector2(400, 400), Vector2(300, 400), Vector2(300, 100), Vector2(100, 100), Vector2(100, 400), Vector2(0, 400)])
	var notch := {"center": Vector2(200, 200), "radius": 300.0, "outline": concave}
	assert(not M.nebula_clear_line([notch], Vector2(50, 200), Vector2(350, 200), notch))
	assert(M.nebula_clear_line([notch], Vector2(50, 200), Vector2(150, 200), notch))
	print("PASS: Interstellar Perlin contours, far-side fog and sensors, inside/exit sight, concave clouds, attack admission, Hack and shield effects")
