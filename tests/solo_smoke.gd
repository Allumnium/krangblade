extends SceneTree
const ECON = preload("res://scripts/economy_rules.gd")
const MAP = preload("res://scripts/planet_map.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
const LIGHT_BATCHES = preload("res://scripts/world_render_batches.gd")
const LIGHT_CELESTIAL = preload("res://scripts/celestial_view.gd")
const STRUCTURE_VIEW = preload("res://scripts/structure_view.gd")
const MINIMAP = preload("res://scripts/minimap_view.gd")

func _initialize() -> void:
	var collector: Dictionary = {}
	ECON.record_collection_text(collector, "Metals", 0.0, 0.0)
	assert(not collector.has("collection_text"))
	ECON.record_collection_text(collector, "Metals", 1.25, 0.1)
	ECON.record_collection_text(collector, "Metals", 2.5, 0.9)
	ECON.record_collection_text(collector, "Crystals", 0.5, 0.9)
	assert(is_equal_approx(float(collector["collection_text"][0]["Metals"]), 3.75))
	assert(is_equal_approx(float(collector["collection_text"][0]["Crystals"]), 0.5))
	ECON.record_collection_text(collector, "Metals", 1.0, 1.1)
	ECON.record_collection_text(collector, "Metals", 1.0, 3.1)
	assert(not collector["collection_text"].has(0) and collector["collection_text"].size() == 2)
	assert(not ECON.match_used_favor({"map": {"mode": MAP.MODE_CONQUEST}, "imperial_favor": {1: 0.0}}))
	assert(not ECON.match_used_favor({"imperial_favor": {1: 0.0}}))
	assert(ECON.match_used_favor({"imperial_owner": 9, "imperial_favor": {1: 0.0}}))
	assert(ECON.match_used_favor({"imperial_owner": 0, "imperial_collapsed": true}))
	var goal: Dictionary = {"point": Vector2(750, 250), "radius": 100.0, "label": "Frontier"}
	var goal_geometry: Dictionary = MINIMAP.objective_zone_geometry(goal, Rect2(10, 20, 200, 100), Vector2(1000, 500))
	assert(goal_geometry["center"].is_equal_approx(Vector2(160, 70)) and is_equal_approx(float(goal_geometry["radius"]), 20.0))
	assert(MINIMAP.objective_zone_geometry(goal, Rect2(10, 20, 100, 100), Vector2(500, 500)).is_empty())
	assert(MINIMAP.objective_zone_geometry({"point": Vector2.INF, "radius": 10.0}, Rect2(0, 0, 100, 100), Vector2(500, 500)).is_empty())
	var tutorial_map: Dictionary = MAP.tutorial_opening(827)
	assert(tutorial_map["points"].size() == 4 and tutorial_map["fields"].size() == 1 and tutorial_map["tutorial_active_systems"] == 1)
	var initial_extent: Vector2 = tutorial_map["size"]
	var west_padding: float = float(tutorial_map["tutorial_west_padding"])
	var sector_size: float = float(tutorial_map["tutorial_sector_size"])
	assert(west_padding >= sector_size and west_padding >= 10000.0)
	assert(initial_extent == Vector2(west_padding + sector_size, sector_size))
	assert((tutorial_map["points"][0] as Vector2).is_equal_approx(Vector2(west_padding + sector_size * 0.5, sector_size * 0.5)))
	assert((tutorial_map["points"][0] as Vector2).x > ECON.sight_radius("scout"))
	assert(not Rect2(Vector2.ZERO, initial_extent).has_point(tutorial_map["points"][1]))
	for rock in tutorial_map["fields"][0]["chunks"]:
		assert(Rect2(Vector2.ZERO, initial_extent).has_point(rock["position"]))
	assert(tutorial_map["edges"].is_empty() and tutorial_map["field_edges"].is_empty() and int(tutorial_map["imperial_system"]) == -1)
	var tutorial_players: Dictionary = {1: {"team": 1, "name": "Tutorial", "color": 1}}
	var tutorial_order: Array[int] = [1]
	var tutorial_state: Dictionary = ECON.create_match(tutorial_map, tutorial_players, tutorial_order)
	ECON.initialize_diplomacy(tutorial_state)
	ECON.enable_commanded_trade(tutorial_state)
	assert(tutorial_state["planets"].size() == 4 and int(tutorial_state["planets"][0]["owner"]) == 1)
	assert(not ECON.discovered(tutorial_state, 1, "planets", 1))
	assert(not ECON.tutorial_advance(tutorial_state))
	assert(tutorial_state["ai_players"].is_empty() and not tutorial_state.has("imperial_owner"))
	assert(not ECON.authority_operation_for(tutorial_state, 1, 0, "shipyard_autobuild", "0:miner:1"))
	assert(not ECON.authority_continuous_for(tutorial_state, 1, 0, "economy_building:Food", true))
	assert(not ECON.authority_maintain_for(tutorial_state, 1, 0, "miner", 20))
	assert(not ECON.authority_empire_target_for(tutorial_state, 1, "miner", 20))
	assert(tutorial_state["planets"][0]["queue"].is_empty())
	var old_station_id: int = ECON.station_target_id(tutorial_state, 0)
	var old_home: Vector2 = tutorial_map["points"][0]
	var old_graph: Dictionary = ECON.military_graph(tutorial_state)
	var old_hull_count: int = tutorial_state["ships"].size()
	assert(not ECON.authority_operation_for(tutorial_state, 1, 0, "economy", "Food"))
	var tutorial_home: Dictionary = tutorial_state["planets"][0]
	assert(ECON.authority_operation_for(tutorial_state, 1, 0, "attachment", "industry"))
	assert(ECON.authority_operation_for(tutorial_state, 1, 0, "attachment", "agriculture"))
	assert(ECON.getting_started_status(tutorial_state, 1)["building_count"] == 0)
	ECON._work_station_queue(tutorial_state, 0, tutorial_home, 60.0)
	assert(ECON.getting_started_status(tutorial_state, 1)["building_count"] == 2)
	assert(ECON.free_attachment_port(tutorial_home) == 4 and tutorial_home["buildings"].is_empty())
	assert(ECON.authority_operation_for(tutorial_state, 1, 0, "yard_upgrade", "0"))
	ECON._work_planet(tutorial_state, 0, 60.0)
	assert(ECON.getting_started_status(tutorial_state, 1)["shipyard"])
	assert(not ECON.tutorial_advance(tutorial_state))
	var fighter: Dictionary = tutorial_state["ships"][0].duplicate(true)
	fighter["kind"] = "fighter"
	fighter["id"] = 990001
	tutorial_state["ships"].append(fighter)
	assert(not ECON.tutorial_advance(tutorial_state))
	var scout: Dictionary = tutorial_state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "scout")[0]
	assert(not ECON.autocast_enabled(scout, "explore"))
	assert(ECON.authority_unit_orders_for(tutorial_state, 1, [{"ids": [scout["id"]], "order": {"kind": "explore"}}], false))
	assert(ECON.tutorial_advance(tutorial_state))
	assert(not ECON.tutorial_advance(tutorial_state))
	assert(tutorial_state["map"]["tutorial_active_systems"] == 2 and tutorial_state["map"]["fields"].size() == 2)
	assert(tutorial_state["map"]["size"] == Vector2(initial_extent.x + sector_size, initial_extent.y))
	assert(Rect2(Vector2.ZERO, tutorial_state["map"]["size"]).has_point(tutorial_state["map"]["points"][1]))
	assert(tutorial_state["map"]["points"][0] == old_home and ECON.station_target_id(tutorial_state, 0) == old_station_id)
	assert(tutorial_state["ships"].size() == old_hull_count + 1)
	assert(ECON.discovered(tutorial_state, 1, "planets", 1) and not ECON.discovered(tutorial_state, 1, "planets", 2))
	assert(ECON.military_graph(tutorial_state)["points"].size() == old_graph["points"].size() + 1)
	assert(tutorial_state["map"]["edges"] == [[0, 1]])
	# Model completed colony and transaction events at the rule boundary;
	# live journey/settlement pacing still needs a playthrough.
	var frontier: Dictionary = tutorial_state["planets"][1]
	frontier["owner"] = 1
	frontier["station"] = {"hp": ECON.STATION_HP}
	assert(ECON.tutorial_advance(tutorial_state))
	assert(tutorial_state["map"]["tutorial_active_systems"] == 3)
	assert(tutorial_state["map"]["fields"].size() == 3 and tutorial_state["map"]["size"].x == initial_extent.x + sector_size * 2.0)
	assert(tutorial_state["teams"].has(2) and tutorial_state["ai_players"].has(2))
	assert(int(tutorial_state["planets"][2]["owner"]) == 2 and not tutorial_state.has("imperial_owner"))
	assert(not ECON.diplomacy_allows(tutorial_state, 1, 2, "trade"))
	assert(ECON.authority_diplomacy_for(tutorial_state, 1, "trade", 2, true))
	assert(ECON.diplomacy_allows(tutorial_state, 1, 2, "trade"))
	assert(not ECON.tutorial_advance(tutorial_state))
	var trader: Dictionary = tutorial_state["ships"].filter(func(ship: Dictionary) -> bool: return ship["owner"] == 1 and ship["kind"] == "ship")[0]
	_complete_tutorial_trade(tutorial_state, trader, 2)
	assert(tutorial_state["tutorial_lesson"]["neighbor_trade"])
	assert(not ECON.tutorial_advance(tutorial_state))
	tutorial_state["tutorial_lesson"]["patrol"] = true
	assert(ECON.tutorial_advance(tutorial_state))
	assert(tutorial_state["map"]["tutorial_active_systems"] == 3 and not ECON.tutorial_advance(tutorial_state))
	var training_id: int = int(tutorial_state["tutorial_lesson"]["combat_target"])
	var training_target: Dictionary = ECON.service_targets(tutorial_state, training_id)[training_id]["entity"]
	assert(training_target["tutorial_target"] and ECON.empires_hostile(tutorial_state, 1, ECON.PIRATE_OWNER))
	assert(not ECON.authority_armada_for(tutorial_state, 1, [fighter["id"], tutorial_state["ships"][0]["id"]], false))
	var combat_frame = preload("res://scripts/combat_frame.gd").new()
	combat_frame.damage[training_id] = 1000.0
	combat_frame.killed_by[training_id] = fighter
	ECON._resolve_combat_damage(tutorial_state, ECON.military_graph(tutorial_state), combat_frame, tutorial_state["ships"])
	assert(tutorial_state["tutorial_lesson"]["combat"] and ECON.service_targets(tutorial_state, training_id).is_empty())
	assert(ECON.tutorial_advance(tutorial_state))
	assert(tutorial_state["map"]["tutorial_active_systems"] == 4 and tutorial_state["map"]["fields"].size() == 4)
	assert(tutorial_state["map"]["size"].x == initial_extent.x + sector_size * 3.0)
	assert(tutorial_state.has("imperial_owner") and int(tutorial_state["map"]["imperial_system"]) == 3)
	var tutorial_imperial: int = int(tutorial_state["imperial_owner"])
	assert(ECON.diplomacy_grants(tutorial_state, 1, tutorial_imperial, "trade"))
	assert(ECON.diplomacy_allows(tutorial_state, 1, tutorial_imperial, "trade"))
	assert(ECON.diplomacy_grants(tutorial_state, tutorial_imperial, 1, "vision"))
	assert(ECON.station_target_id(tutorial_state, 0) == old_station_id)
	assert(not ECON.tutorial_advance(tutorial_state))
	assert(not tutorial_state.has("shared_research"))
	const TUTORIAL_PROJECT: String = "fleet_standardization"
	assert(not ECON.has_research_facility(tutorial_state, 1))
	assert(not ECON.authority_select_research_for(tutorial_state, 1, TUTORIAL_PROJECT))
	assert(not ECON.tutorial_advance(tutorial_state))
	var favor_before_trip: float = ECON.imperial_favor(tutorial_state, 1)
	_complete_tutorial_trade(tutorial_state, trader, 3)
	assert(ECON.imperial_favor(tutorial_state, 1) > favor_before_trip)
	assert(not ECON.tutorial_advance(tutorial_state))
	var research_station: Dictionary = tutorial_state["planets"][1]
	assert(ECON.authority_operation_for(tutorial_state, 1, 1, "station_expansion", ""))
	ECON._work_station_queue(tutorial_state, 1, research_station, 100.0)
	assert(ECON.authority_operation_for(tutorial_state, 1, 1, "attachment", "laboratory:1"))
	ECON._work_station_queue(tutorial_state, 1, research_station, 100.0)
	assert(ECON.authority_select_research_for(tutorial_state, 1, TUTORIAL_PROJECT))
	var tutorial_favor: float = ECON.imperial_favor(tutorial_state, 1)
	ECON._work_attachment_research(tutorial_state, research_station, 1.0)
	assert(ECON.research_state_for(tutorial_state, 1)["progress"] > 0.0)
	assert(ECON.imperial_favor(tutorial_state, 1) == tutorial_favor)
	assert(ECON.tutorial_advance(tutorial_state))
	assert(tutorial_state["tutorial_lesson"]["complete"] and not ECON.tutorial_advance(tutorial_state))
	var camera_script = preload("res://scripts/camera_view.gd")
	var fit: float = 0.015
	for zoom in [0.91, 1.0, 8.0, 64.0, 512.0]:
		assert(is_equal_approx(camera_script.ship_art_scale(fit, float(zoom)) / (fit * float(zoom)), camera_script.SHIP_WORLD_SCALE))
	var edge_camera = camera_script.new()
	var projection := Vector2(1000.0, 700.0)
	var map_extent := Vector2(20000.0, 20000.0)
	var edge_focus := Vector2(19000.0, 1000.0)
	edge_camera.zoom = 32.0
	edge_camera.set_world_center(edge_focus, projection, map_extent)
	edge_camera.zoom = camera_script.MIN_ZOOM
	edge_camera.constrain(projection, map_extent)
	assert(edge_camera.world_center(map_extent).is_equal_approx(edge_focus))
	assert(edge_camera.world_point(projection, projection, map_extent).x > map_extent.x)
	var cursor := Vector2(420.0, 310.0)
	var anchor_world: Vector2 = edge_camera.world_point(cursor, projection, map_extent)
	edge_camera.zoom_at(cursor, 1.0, 1000.0, projection, map_extent)
	assert(edge_camera.world_point(cursor, projection, map_extent).is_equal_approx(anchor_world))
	assert(is_equal_approx(LIGHT_BATCHES.SHIP_FLAG_RADIUS, 4.0))
	assert(ECON.STATION_QUEUE_LIMIT == 5 and ECON.SHIPYARD_QUEUE_LIMIT == 5 and ECON.MAX_UNIT_ORDERS == 5)
	assert(ECON.friendly_regen_rate(10.0) == 1.0 and ECON.friendly_regen_rate(200.0) == 3.0 and ECON.friendly_regen_rate(201.0) == 4.0)
	var regen_state: Dictionary = {"map": {}, "teams": {1: 1, 2: 1, 3: 3}}
	var claims: Array = [[Vector2.ZERO, 2]]
	assert(ECON._friendly_regen_at(regen_state, claims, 1, Vector2.ZERO))
	assert(not ECON._friendly_regen_at(regen_state, claims, 3, Vector2.ZERO))
	assert(not ECON._friendly_regen_at(regen_state, claims, 1, Vector2(5000.0, 0.0)))
	var contested: Array = [[Vector2.ZERO, 2], [Vector2.ZERO, 3]]
	assert(not ECON._friendly_regen_at(regen_state, contested, 1, Vector2.ZERO))
	var wall: Dictionary = {"kind": "wall_node", "hp": 100.0}
	ECON._regenerate_at(regen_state, claims, wall, 201.0, 0.5, 1, Vector2.ZERO)
	assert(is_equal_approx(float(wall["hp"]), 102.0) and wall["territory_regen"] == 4.0)
	ECON._regenerate_at(regen_state, claims, wall, 201.0, 0.5, 1, Vector2(5000.0, 0.0))
	assert(not wall.has("territory_regen") and is_equal_approx(float(wall["hp"]), 102.0 + ECON.PASSIVE_REGEN * 0.5))
	# Combat damage immediately removes the buff, repeated hits restart the
	# deadline, and shield-only damage also interrupts territory repair.
	for kind in ["fighter", "wall_node", "station", "shipyard"]:
		var entity: Dictionary = {"kind": kind, "hp": 100.0, "territory_regen": 4.0}
		regen_state["elapsed"] = 10.0
		ECON._apply_reward_damage(entity, 201.0, 5.0, 10.0)
		assert(not entity.has("territory_regen") and entity["hp"] == 95.0)
		regen_state["elapsed"] = 12.0
		ECON._regenerate_at(regen_state, claims, entity, 201.0, 0.5, 1, Vector2.ZERO)
		assert(entity["hp"] == 95.0 and not entity.has("territory_regen"))
		ECON._apply_reward_damage(entity, 201.0, 5.0, 12.0)
		regen_state["elapsed"] = 14.9
		ECON._regenerate_at(regen_state, claims, entity, 201.0, 0.1, 1, Vector2.ZERO)
		assert(entity["hp"] == 90.0 and not entity.has("territory_regen"))
		regen_state["elapsed"] = 15.0
		ECON._regenerate_at(regen_state, claims, entity, 201.0, 0.5, 1, Vector2.ZERO)
		assert(entity["hp"] == 92.0 and entity["territory_regen"] == 4.0)
	var shielded: Dictionary = {"hp": 100.0, "shield": 20.0, "shield_max": 20.0, "territory_regen": 4.0}
	ECON._apply_reward_damage(shielded, 201.0, 5.0, 15.0)
	assert(shielded["hp"] == 100.0 and shielded["shield"] == 15.0 and not shielded.has("territory_regen"))
	ECON._regenerate_at(regen_state, claims, shielded, 201.0, 1.0, 1, Vector2.ZERO)
	assert(shielded["hp"] == 100.0)
	assert(ECON.BLASTER_DAMAGE == 0.5)
	var destroyed: Dictionary = {"hp": 0.0}
	ECON._regenerate_at(regen_state, claims, destroyed, 201.0, 1.0, 1, Vector2.ZERO)
	assert(destroyed["hp"] == 0.0)
	assert(is_equal_approx(LIGHT_BATCHES.ship_flag_opacity(0.1), 1.0))
	assert(is_equal_approx(LIGHT_BATCHES.ship_flag_opacity(0.50), 0.5))
	assert(is_zero_approx(LIGHT_BATCHES.ship_flag_opacity(0.72)))
	assert(is_zero_approx(LIGHT_BATCHES.ship_flag_opacity(1.0)))
	var defensive_fixture: Dictionary = {"id": 1, "kind": "fighter", "owner": 1, "route": []}
	assert(ECON.supports_autocast(defensive_fixture, "aggressive"))
	assert(not ECON.autocast_enabled(defensive_fixture, "aggressive"))
	assert(not ECON._allows_initiative({}, defensive_fixture))
	defensive_fixture["aggressive_auto"] = true
	assert(ECON.autocast_enabled(defensive_fixture, "aggressive") and ECON._allows_initiative({}, defensive_fixture))
	defensive_fixture["aggressive_auto"] = false
	defensive_fixture["attack_order"] = 2
	assert(ECON._allows_initiative({}, defensive_fixture))
	assert(ECON.DEFENSIVE_CHASE_RADIUS == 360.0 and ECON.STANCE_RESCUE_WINDOW == 6.0)
	assert(ECON._stance_weapon_range(defensive_fixture) == ECON.BLASTER_RANGE)
	_test_stance_acquisition()
	_test_guard_ring_slots()
	_test_locomotion_foundation()
	_test_weapon_arcs()
	var scout_threats: Array[Vector2] = [Vector2(4000, 0)]
	assert(not ECON._scout_route_safe(Vector2.ZERO, Vector2(8000, 0), scout_threats))
	assert(ECON._scout_route_safe(Vector2.ZERO, Vector2(0, 8000), scout_threats))
	assert(ECON._scout_route_safe(Vector2(3000, 0), Vector2(-3000, 0), scout_threats))
	assert(not ECON._scout_route_safe(Vector2(3000, 0), Vector2(8000, 0), scout_threats))
	assert(ECON.sight_radius("scout") == 6000.0 and ECON.sight_radius("fighter") == 3000.0)
	assert(ECON.ship_upkeep("colony_ship") == 0.0)
	assert(ECON.sight_radius("cruiser") == 3000.0 and ECON.sight_radius("miner") == 3000.0)
	assert(ECON.sight_radius("probe") == 1700.0 and ECON.sensor_radius("probe") == 0.0)
	assert(ECON.sight_radius("warp_gate") == 1200.0 and ECON.sensor_radius("warp_gate") == 0.0)
	for kind in ECON.SHIP_KINDS:
		assert(ECON.sensor_radius(kind) == ECON.sight_radius(kind) * 2.0)
	var sensor_fixture: Dictionary = {"teams": {1: 1, 2: 2}, "ships": [
		{"id": 1, "kind": "fighter", "owner": 1, "position": Vector2(1000, 1000)},
		{"id": 2, "kind": "miner", "owner": 2, "position": Vector2(2000, 1000)},
		{"id": 3, "kind": "miner", "owner": 2, "position": Vector2(6500, 1000)},
		{"id": 4, "kind": "miner", "owner": 2, "position": Vector2(9100, 1000)},
		{"id": 5, "kind": "miner", "owner": 2, "position": Vector2(6500, 1000), "cloaked": true},
		{"id": 6, "kind": "warp_gate", "owner": 2, "position": Vector2(6500, 1000)}]}
	var sensor_live: Dictionary = {}
	sensor_live[ECON.vision_cell(Vector2(2000, 1000))] = true
	var sensor_contacts: Dictionary = ECON.team_sensor_contacts(sensor_fixture, 1, sensor_live)
	assert(sensor_contacts.size() == 1 and sensor_contacts.has(3))
	sensor_fixture["ships"][2]["position"] = Vector2(9100, 1000)
	assert(ECON.team_sensor_contacts(sensor_fixture, 1, sensor_live).is_empty())
	assert(ECON.base_recipe_cost("yard", 1).get("Crystals", 0.0) == 0.0)
	assert(ECON.base_recipe_cost("yard", 2)["Crystals"] == 100.0 and ECON.base_recipe_cost("yard", 3)["Crystals"] == 400.0)
	assert(is_equal_approx(ECON.CRYSTALS_PER_LEVEL, 5.0))
	assert(ECON.next_warehouse_level({"warehouse_level": 0, "queue": [{"kind": "warehouse"}]}) == 2)
	assert(not ECON.STATION_UPGRADES.has("reinforced_plating") and not ECON.STATION_UPGRADES.has("laser_matrix"))
	assert(not ECON.supports_autocast({"kind": "colony_ship"}, "farm"))
	for resource in ECON.RESOURCES:
		assert(ECON.building_tier_cost(resource, 1) == {"GC": 300.0})
		assert(ECON.building_tier_cost(resource, 3) == {"GC": 600.0})
	assert(ECON.base_recipe_cost("pds", 1) == ECON.base_recipe_cost("pds", 3))
	assert(ECON.base_recipe_cost("orbital_housing", 3) == {"GC": 600.0})
	var geometry = preload("res://scripts/system_geometry.gd")
	var rich_system: Dictionary = {"abundance": {"Metals": 2.0}, "bonuses": {"Food": 1.5}}
	assert(geometry.planet_type(rich_system, "", 3) == "Desolate")
	assert(geometry.planet_type(rich_system, "Crystals", 3) == "Crystal")
	assert(geometry.planet_type(rich_system, "Metals", 1) == "Metal-rich")
	assert(geometry.planet_type(rich_system, "Food", 1) == "Habitable")
	assert(geometry.planet_type(rich_system, "Metals", 3) == "Rich")
	assert(ECON.body_supports_resource({"resource": "Metals", "type": "Rich"}, "Food"))
	assert(not ECON.body_supports_resource({"resource": "Metals", "type": "Rich"}, "Crystals"))
	assert(LIGHT_BATCHES.ship_flag_role("fighter") == LIGHT_BATCHES.FLAG_COMBAT)
	assert(LIGHT_BATCHES.ship_flag_role("science_ship") == LIGHT_BATCHES.FLAG_SPECIALIST)
	assert(LIGHT_BATCHES.ship_flag_role("scout") == LIGHT_BATCHES.FLAG_SPECIALIST)
	assert(LIGHT_BATCHES.ship_flag_role("miner") == LIGHT_BATCHES.FLAG_ECONOMY)
	assert(LIGHT_BATCHES.ship_flag_role("construction_ship") == LIGHT_BATCHES.FLAG_BUILDER)
	assert(is_equal_approx(ECON.TRACTOR_RANGE, 180.0) and is_equal_approx(ECON.STATION_DOCK_RANGE, 256.0))
	assert(is_equal_approx(ECON.STATION_ORBIT_RADIUS, 2400.0))
	assert(is_equal_approx(ECON.SHIPYARD_PORT_RADIUS, 150.0))
	var territory_lens_test = preload("res://scripts/territory_view.gd").new()
	assert(territory_lens_test.display_mode == 0)
	var traffic = preload("res://scripts/planet_traffic_view.gd")
	assert(traffic.tower_levels(0).is_empty())
	assert(traffic.tower_levels(3) == [3])
	assert(traffic.tower_levels(7) == [3, 3, 1])
	assert(is_equal_approx(ECON.planet_production_phase(12.25), 0.25))
	# Current cruise model penalizes turns proportionally rather than resetting.
	var turn_times: Array[float] = []
	for heading in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT]:
		var craft: Dictionary = {"kind": "fighter", "position": heading, "_cruise_requested": true, "cruise_heading": Vector2.RIGHT, "cruise_time": 2.0}
		ECON._settle_cruise(craft, Vector2.ZERO, 0.1)
		turn_times.append(float(craft["cruise_time"]))
	assert(turn_times[0] > turn_times[1] and turn_times[1] > turn_times[2] and turn_times[2] > 0.0)
	var inspector = preload("res://scripts/selection_inspector.gd")
	for heading in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN, Vector2(0.3, -0.7).normalized()]:
		assert((heading as Vector2).rotated(inspector.camera_rotation(heading)).is_equal_approx(Vector2.UP))
	assert(inspector.camera_side(Vector2(120, 160)) >= 200)
	var mixed: Dictionary = {"ships": [{"id": 8, "kind": "scout", "owner": 1}, {"id": 3, "kind": "fighter", "owner": 1}, {"id": 2, "kind": "scout", "owner": 1}, {"id": 6, "kind": "fighter", "owner": 2}]}
	var mixed_ids: Array[int] = [8, 2, 6, 3]
	var sorted: Array = inspector.ordered_ships(mixed, mixed_ids)
	assert(sorted.map(func(craft: Dictionary) -> int: return int(craft["id"])) == [3, 6, 2, 8])
	var types: Array[String] = inspector.command_types(mixed, mixed_ids, 1)
	assert(types == ["fighter", "scout"])
	assert(inspector.next_type(types, "fighter", false) == "scout")
	assert(inspector.next_type(types, "fighter", true) == "scout")
	assert(inspector.next_type(types, "scout", false) == "fighter")
	assert(inspector.preview_target(mixed, mixed_ids, 8, "fighter", 1)["id"] == 3)
	assert(inspector.preview_target(mixed, mixed_ids, 8, "scout", 1)["id"] == 2)
	assert(inspector.preview_target(mixed, [], 6, "", 1)["id"] == 6)
	assert(inspector.preview_target(mixed, [], -1, "", 1).is_empty())
	assert(mixed_ids == [8, 2, 6, 3])
	assert(inspector.damage_step(1.0) == 0 and inspector.damage_step(0.0) == 10)
	assert(inspector.damage_region_color(Vector2(0.2, 0.2), 6) == inspector.PORTRAIT_RED)
	assert(inspector.damage_region_color(Vector2(0.5, 0.5), 6) == inspector.PORTRAIT_ORANGE)
	assert(inspector.damage_region_color(Vector2(0.2, 0.8), 6) == inspector.PORTRAIT_GREEN)
	assert(inspector.damage_text_color(0.4) == inspector.PORTRAIT_ORANGE)
	for fraction in [0.0, 0.2, 0.4, 0.66, 1.0]:
		assert(inspector.damage_text_color(fraction, true) == inspector.PORTRAIT_BLUE)
	assert(inspector.damage_text_color(0.2) == inspector.PORTRAIT_RED)
	assert(inspector.damage_text_color(1.0) == inspector.PORTRAIT_GREEN)
	assert(LIGHT_BATCHES.shield_impact({}, 1.0) == 0.0)
	assert(is_equal_approx(LIGHT_BATCHES.shield_impact({"shield_hit": 1.0}, 1.0), 1.0))
	assert(LIGHT_BATCHES.shield_impact({"shield_hit": 1.0}, 2.0) == 0.0)
	for kind in ["fighter", "cruiser", "destroyer"]:
		assert(ECON.cruise_multiplier(kind, 0.0) < ECON.cruise_multiplier(kind, 1.0))
		assert(ECON.cruise_multiplier(kind, 1.0) < ECON.cruise_multiplier(kind, 10.0))
		assert(is_equal_approx(ECON.cruise_multiplier(kind, 10.0), 5.0))
	for kind in ECON.SHIP_KINDS:
		assert(is_equal_approx(ECON.ship_speed(kind), ECON.base_ship_speed(kind) * 5.0))
	assert(ECON.STATION_SIGHT == 3000.0 and ECON.STATION_HP == 250.0 and ECON.REINFORCED_STATION_HP == 325.0)
	assert(ECON.YARD_HP == 75.0 and ECON.PDS_HP == 15.0 and ECON.WARP_GATE_HP == 500.0)
	assert(ECON.ship_max_hp("fighter") == 10.0 and ECON.ship_max_hp("ship") == 40.0 and ECON.ship_max_hp("scout") == 5.0)
	assert(ECON.ship_max_hp("cruiser") == 35.0 and ECON.ship_max_hp("destroyer") == 160.0 and ECON.ship_max_hp("railgun_ship") == 70.0)
	assert(ECON.ship_max_hp("construction_ship") == 25.0 and ECON.ship_max_hp("probe") == 5.0)
	assert(ECON.PIRATE_BASE_HP == 250.0 and ECON.DEPOT_HP == 62.5 and ECON.WALL_NODE_HP == 87.5 and ECON.WALL_SEGMENT_HP == 150.0)
	assert(ECON.CANNON_HP == [50.0, 87.5, 137.5] and is_equal_approx(ECON.WITHDRAW_HP / ECON.SHIP_HP, 0.46))
	territory_lens_test.set_display_mode(0)
	assert(territory_lens_test.display_mode == 0)
	territory_lens_test.set_display_mode(1)
	assert(territory_lens_test.display_mode == 1)
	territory_lens_test.set_display_mode(2)
	assert(territory_lens_test.display_mode == 2)
	var module_lighting_only: bool = "--module-lighting-test" in OS.get_cmdline_user_args()
	if module_lighting_only or "--lighting-test" in OS.get_cmdline_user_args():
		call_deferred("_run_lighting_test", module_lighting_only)
	else:
		call_deferred("_run")

func _assert_solo_starting_fleet(state: Dictionary, owner: int) -> void:
	var kinds: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return int(craft["owner"]) == owner).map(func(craft: Dictionary) -> String: return craft["kind"])
	assert(kinds.size() == 4 and kinds.count("miner") == 3 and kinds.count("ship") == 1, "Wrong starting fleet for solo empire %d" % owner)

func _run() -> void:
	assert(ProjectSettings.get_setting("application/config/name") == "Solarchy - Crown of Suns")
	# Hotkey metadata must be editable before creating any match controls.
	var menu_keys = preload("res://scripts/command_hotkeys.gd").new()
	var card_ui = preload("res://scripts/command_card_ui.gd").new()
	var config := ConfigFile.new()
	config.set_value("hotkeys", "build_Crystals", KEY_F12)
	menu_keys.load_overrides(config, card_ui)
	assert(menu_keys.value("build_Crystals", menu_keys.overrides) == KEY_F12)
	assert(menu_keys.value("fleet_move", menu_keys.overrides) == KEY_M)
	assert(menu_keys.value("focus", {}) == (KEY_MASK_CTRL | KEY_F))
	assert(menu_keys.invalid_ids({}, "Default").is_empty())
	assert(menu_keys.invalid_ids({}, "Grid").is_empty())
	var conflicting: Dictionary = {"fleet_move": KEY_S}
	assert(menu_keys.invalid_ids(conflicting, "Default").has("fleet_move"))
	assert(menu_keys.invalid_ids(conflicting, "Default").has("fleet_stop"))
	assert(menu_keys.invalid_ids({"fleet_move": KEY_S, "fleet_stop": KEY_M}, "Default").is_empty())
	assert(menu_keys.invalid_ids({"grid_0": KEY_W}, "Grid").has("grid_1"))
	assert(menu_keys.invalid_ids({"grid_0": KEY_MASK_CTRL | KEY_F}, "Grid").has("focus"))
	var profile_config := ConfigFile.new()
	profile_config.set_value("hotkey_profiles", "Test Grid", {"base": "Grid", "keys": {"grid_0": KEY_M}})
	profile_config.set_value("hotkey_preferences", "active", "Test Grid")
	var grid_keys = preload("res://scripts/command_hotkeys.gd").new()
	grid_keys.load_overrides(profile_config, card_ui)
	assert(grid_keys.mode == "Grid" and grid_keys.profile_name == "Test Grid")
	assert(grid_keys.value("grid_0", grid_keys.overrides) == KEY_M)
	assert(menu_keys.entries.has("focus") and not menu_keys.entries["fleet_move"].has("button"))
	var move_button := Button.new()
	menu_keys.register(move_button, "fleet_move")
	menu_keys.sync_bindings(card_ui)
	assert(move_button.get_meta("hotkey") == "M")
	move_button.free()
	var menu_theme := load("res://assets/music/Orbital Cadence-menu.mp3") as AudioStreamMP3
	assert(menu_theme != null and menu_theme.get_length() > 0.0 and menu_theme.loop)
	# Adaptive zero is silence, not an absent track tier. Exercise both fades.
	var music_host := Node.new()
	root.add_child(music_host)
	var music_player := AudioStreamPlayer.new()
	music_host.add_child(music_player)
	var director = preload("res://scripts/music_director.gd").new()
	director.configure(music_host, music_player)
	# The retained family must load and play all three actual audio resources.
	assert(director.family_ready)
	var shipped_families: Array[String] = director.available_families()
	for retained in ["Interstellar Civilisation", "The Sleeping Foundry", "Black Sun", "Luminous Expanse", "The Silent Architects", "Home Among the Stars"]:
		assert(shipped_families.has(retained))
	for rejected in ["Automated Warships", "The Weight of Command", "Crown of Suns", "Xenogenesis", "Celestial Cartography", "After the Last Sun", "The Stellar Exchange"]:
		assert(not shipped_families.has(rejected))
		for level in [1, 2, 3]:
			assert(not ResourceLoader.exists(director.family_path(rejected, level), "AudioStream"))
	for family in shipped_families:
		for level in [1, 2, 3]:
			var arrangement := load(director.family_path(family, level)) as AudioStreamMP3
			assert(arrangement != null and arrangement.get_length() > 0.0)
	assert(director.track_level("Fleet Command March.mp3") == 5)
	assert(director.ending_crossfade(180.0, 5.0, 4.0) == 0.0)
	assert(is_equal_approx(director.ending_crossfade(180.0, 3.0, 4.0), 3.0))
	assert(is_equal_approx(director.ending_crossfade(2.0, 0.5, 4.0), 0.5))
	assert(director.ending_crossfade(2.0, 1.0, 4.0) == 0.0)
	# Shared clock bounds and power targets for the continuous mixer.
	var shared_window: Vector2 = director.synchronized_window([180.0, 182.0, 179.0], [0.0, 1.0, -1.0], [1.0, 1.0, 1.0])
	assert(is_equal_approx(shared_window.x, 1.0) and is_equal_approx(shared_window.y, 180.0))
	assert(director.synchronized_window([180.0, 182.0, 179.0], [0.0, 1.0, -1.0], [1.0, 1.5, 1.0]) == Vector2.ZERO)
	assert(director.tier_weights(0) == Vector3(1.0, 0.0, 0.0))
	assert(director.tier_weights(2) == Vector3(0.0, 1.0, 0.0))
	assert(director.tier_weights(5) == Vector3(0.0, 0.0, 1.0))
	# Accepted real-audio affine profiles improve only the measured pairs.
	var affine_fallback: Dictionary = {"position": 60.0, "mode": "proportional"}
	var black_sun: Dictionary = director.AFFINE_PAIRS["Black Sun"]["1:2"]
	var sleeping_foundry: Dictionary = director.AFFINE_PAIRS["The Sleeping Foundry"]["1:2"]
	var black_seek: Dictionary = director.affine_seek(60.0, 192.0, 191.96, black_sun, false, affine_fallback)
	assert(black_seek["mode"] == "affine" and is_equal_approx(float(black_seek["position"]), 60.0866956))
	var foundry_seek: Dictionary = director.affine_seek(60.0, 191.6, 191.92, sleeping_foundry, false, affine_fallback)
	assert(foundry_seek["mode"] == "affine" and is_equal_approx(float(foundry_seek["position"]), 61.2771376))
	assert(is_equal_approx(float(director.affine_seek(float(foundry_seek["position"]), 191.92, 191.6, sleeping_foundry, true, affine_fallback)["position"]), 60.0))
	assert(director.affine_seek(60.0, 200.0, 191.92, sleeping_foundry, false, affine_fallback) == affine_fallback)
	assert(director.affine_seek(0.0, 191.92, 191.6, sleeping_foundry, true, affine_fallback) == affine_fallback)
	assert(director.affine_seek(60.0, 191.6, 191.92, {}, false, affine_fallback) == affine_fallback)
	# Alignment uses proportional fallback and reversible measured landmarks.
	assert(director.PREDICTIVE_MAPS.size() == 7)
	for family in director.PREDICTIVE_MAPS:
		var measured_pairs: Dictionary = director.PREDICTIVE_MAPS[family]
		assert(measured_pairs.size() == 3)
		for pair in measured_pairs:
			var measured: Dictionary = measured_pairs[pair]
			var lengths: Array = measured["durations"]
			assert(lengths.size() == 2 and not measured["landmarks"].is_empty())
			for reverse in [false, true]:
				var axis: int = int(reverse)
				var point: Array = measured["landmarks"][0]
				var before: float = float(point[axis]) - 0.5
				var seek: Dictionary = director.predictive_seek(before, float(lengths[axis]), float(lengths[1-axis]), measured, reverse, 2.0, 6.0)
				assert(not seek.is_empty() and seek["mode"] == "predictive")
	var local_entry: Dictionary = {"durations": [180.0, 182.0], "landmarks": [[42.0, 43.0, 0.8, 0.1]]}
	var local_seek: Dictionary = director.predictive_seek(40.0, 180.0, 182.0, local_entry, false, 2.0, 6.0)
	assert(local_seek["mode"] == "predictive" and is_equal_approx(float(local_seek["position"]), 41.0) and is_equal_approx(float(local_seek["fade"]), 4.0))
	assert(is_equal_approx(float(director.predictive_seek(41.0, 182.0, 180.0, local_entry, true, 2.0, 6.0)["position"]), 40.0))
	assert(director.predictive_seek(40.0, 180.0, 182.0, local_entry, false, 1.0, 6.0).is_empty())
	assert(director.predictive_seek(40.0, 170.0, 182.0, local_entry, false, 2.0, 6.0).is_empty())
	var alignment_entry: Dictionary = {"confidence": 0.9, "durations": [180.0, 182.0], "anchors": [[10.0, 11.0], [70.0, 73.0], [130.0, 132.0]]}
	assert(is_equal_approx(float(director.aligned_seek(72.0, 180.0, 182.0, {})["position"]), 72.8))
	assert(is_equal_approx(float(director.aligned_seek(40.0, 180.0, 182.0, alignment_entry)["position"]), 42.0))
	assert(is_equal_approx(float(director.aligned_seek(42.0, 182.0, 180.0, alignment_entry, true)["position"]), 40.0))
	assert(director.aligned_seek(40.0, 180.0, 190.0, alignment_entry)["mode"] == "proportional")
	assert(director.aligned_seek(5.0, 180.0, 182.0, alignment_entry)["mode"] == "proportional")
	var bad_alignment: Dictionary = alignment_entry.duplicate(true)
	bad_alignment["confidence"] = 0.2
	assert(director.aligned_seek(40.0, 180.0, 182.0, bad_alignment)["mode"] == "proportional")
	bad_alignment = alignment_entry.duplicate(true)
	bad_alignment["anchors"] = [[10.0, 11.0], [70.0, 9.0]]
	assert(director.aligned_seek(40.0, 180.0, 182.0, bad_alignment)["mode"] == "proportional")
	# Preserve multi-family policy coverage with a synthetic roster.
	var policy_families: Array[String] = ["A", "B", "C"]
	director.family_names = policy_families.duplicate()
	director._family_bag.clear()
	director.current_family = "A"
	var seen_families: Array[String] = []
	for index in range(policy_families.size()):
		var next_family: String = director._next_family()
		assert(not seen_families.has(next_family))
		assert(next_family != director.current_family)
		seen_families.append(next_family)
		director._activate_family(next_family)
	var before_rotation: String = director.current_family
	director._family_seconds = director.FAMILY_DWELL_SECONDS
	director.intensity = 5
	director._rotate_at_ending()
	assert(director.current_family == before_rotation)
	director.intensity = 0
	director._rotate_at_ending()
	assert(director.current_family != before_rotation)
	director.family_names = shipped_families.duplicate()
	director.current_family = ""
	director._family_bag.clear()
	# Exercise real playback for every installed arrangement.
	for family in shipped_families:
		director.set_debug_family(family)
		director.start()
		for level in [1, 2, 3]:
			director._play_level(level, false)
			assert(director._last_track == director.family_path(family, level))
			assert(director._players[director._current].playing)
		director.stop()
	var first_family: String = "Interstellar Civilisation"
	director.set_debug_family(first_family)
	director.start()
	director._advance_playback(0.0)
	assert(director.playing_level == 1)
	director._advance_playback(director.FADE_SECONDS)
	assert(director._last_track == director.family_path(first_family, 1))
	director.intensity = 2
	director._advance_playback(director.MIN_TRACK_SECONDS)
	assert(director.playing_level == 2 and director._fade >= 0.0)
	assert(director._last_alignment_mode in ["proportional", "measured", "affine", "predictive"])
	director._advance_playback(director.FADE_SECONDS)
	assert(director._last_track == director.family_path(first_family, 2))
	director.intensity = 5
	director._advance_playback(director.MIN_TRACK_SECONDS)
	assert(director.playing_level == 3 and director._fade >= 0.0)
	director._advance_playback(director.FADE_SECONDS)
	assert(director._last_track == director.family_path(first_family, 3))
	if shipped_families.size() > 1:
		var other_family: String = shipped_families[1]
		director.set_debug_family(other_family)
		director._advance_playback(0.0)
		assert(director.playing_level == 3 and director.current_family == other_family)
		assert(director._last_start_position == 0.0 and director._last_alignment_mode == "start")
		director._advance_playback(director.FADE_SECONDS)
		assert(director._last_track == director.family_path(other_family, 3))
		first_family = other_family
	# A natural ending during combat stays in the same family.
	director.set_debug_family("")
	director._family_seconds = director.FAMILY_DWELL_SECONDS
	director._players[director._current].stop()
	director._advance_playback(0.0)
	assert(director.current_family == first_family)
	assert(director._last_start_position == 0.0 and director._last_alignment_mode == "start")
	director._advance_playback(director.ENDING_FADE_SECONDS)
	# At peace, rotate only if a second complete family is installed.
	director._peaceful_goal = 2
	director.intensity = 0
	director._advance_playback(director.MIN_TRACK_SECONDS)
	director._advance_playback(director.FADE_SECONDS)
	assert(director.playing_level == 1 and director.current_family == first_family)
	director._players[director._current].stop()
	director._advance_playback(0.0)
	assert(director.playing_level == 1)
	assert((director.current_family != first_family) == (shipped_families.size() > 1))
	assert(director._last_track == director.family_path(director.current_family, 1))
	director._advance_playback(director.ENDING_FADE_SECONDS)
	# A full peaceful composition can schedule a bounded silent interval.
	director._peaceful_goal = 1
	director._peaceful_endings = 0
	director._players[director._current].stop()
	director._advance_playback(0.0)
	assert(director._silence_phase == 1)
	assert(director._silence_remaining >= 30.0 and director._silence_remaining <= 90.0)
	director._advance_playback(director.SILENCE_MAX_FADE)
	assert(director._silence_phase == 2 and director._silence_gain == 0.0)
	assert(director._players[director._current].volume_db <= director.SILENT_DB)
	var silent_family: String = director.current_family
	director._advance_playback(1.0)
	assert(director._silence_phase == 2 and director.current_family == silent_family)
	# Visible threats interrupt silence without waiting for normal rise/dwell.
	director.last_raw = 2
	director._advance_playback(0.0)
	assert(director.intensity == 2 and director.playing_level == 2)
	director._advance_playback(director.SILENCE_THREAT_RETURN)
	assert(director._silence_gain == 1.0 and director._silence_phase == 0)
	assert(director.current_family == silent_family)
	# Normal expiry restores music, while stop clears all scheduling state.
	director.intensity = 0
	director.last_raw = 0
	director._advance_playback(director.MIN_TRACK_SECONDS)
	director._advance_playback(director.FADE_SECONDS)
	director._peaceful_goal = 1
	director._note_peaceful_ending()
	director._advance_silence(director.SILENCE_MAX_FADE)
	assert(director._silence_phase == 2)
	director._advance_silence(director.SILENCE_MAX_SECONDS)
	assert(director._silence_phase == 3)
	director._advance_silence(director.SILENCE_PEACE_RETURN)
	assert(director._silence_phase == 0 and director._silence_gain == 1.0)
	director.stop()
	assert(director._silence_phase == 0 and director._silence_gain == 1.0)
	# The legacy fallback policy is still exercised independently.
	director.family_ready = false
	assert(director.family_level(0) == 1 and director.family_level(1) == 1)
	assert(director.family_level(2) == 2 and director.family_level(3) == 3 and director.family_level(5) == 3)
	director.family_ready = true
	assert(director._available_level(0) == 1 and director._available_level(5) == 3)
	director.family_ready = false
	assert(director.evaluate_signals({"threats": 1}, 1.0) == 2)
	assert(director.evaluate_signals({"engagements": 1}, 1.0) == 2)
	assert(director.evaluate_signals({"engagements": 2, "war": 2}, 1.0) == 2)
	assert(director.evaluate_signals({"station_threat": 1, "war": 2}, 1.0) == 2)
	assert(director.evaluate_signals({"engagements": 3}, 1.0) == 3)
	assert(director.evaluate_signals({"losses": 2, "war": 1}, 1.0) == 5)
	assert(director.evaluate_signals({}, 120.0) == 0)
	assert(director.evaluate_signals({"scenario": 4}, 1.0) == 4)
	director.start()
	assert(director.intensity == 0 and director.playing_level == 0)
	assert(director._available_level(0) == 0)
	director._advance_playback(120.0)
	assert(not music_player.playing and not director._players[1].playing)
	director.observe_level(2, director.RISE_SECONDS - 1.0)
	assert(director.intensity == 0)
	director.observe_level(2, 1.0)
	assert(director.intensity == 2)
	director._advance_playback(0.0)
	assert(director.playing_level > 0 and director._fade == 0.0)
	director._advance_playback(director.FADE_SECONDS)
	assert(director._fade < 0.0 and director._players[director._current].playing)
	director.observe_level(0, director.FALL_SECONDS - 1.0)
	assert(director.intensity == 2)
	director.observe_level(0, 1.0)
	assert(director.intensity == 0)
	director._advance_playback(director.MIN_TRACK_SECONDS)
	assert(director.playing_level == 0 and director._fade == 0.0)
	director._advance_playback(director.FADE_SECONDS)
	director._advance_playback(120.0)
	assert(not music_player.playing and not director._players[1].playing)
	director.stop()
	music_host.free()
	var resource_miner: Dictionary = {"kind": "miner"}
	assert(ECON.autocast_enabled(resource_miner, "mine_metal") and ECON.autocast_enabled(resource_miner, "mine_crystal"))
	resource_miner["mine_crystal_auto"] = false
	assert(ECON.mining_resource_allowed(resource_miner, "Metals") and not ECON.mining_resource_allowed(resource_miner, "Crystals"))
	resource_miner["mine_metal_auto"] = false
	assert(not ECON.autocast_enabled(resource_miner, "mine"))
	resource_miner["mine_crystal_auto"] = true
	assert(ECON.autocast_enabled(resource_miner, "mine") and not ECON.autocast_enabled(resource_miner, "mine_metal"))
	resource_miner["mine_crystal_auto"] = false
	resource_miner["manual_mine"] = true
	resource_miner["assigned_chunk"] = 7
	assert(ECON.mining_resource_allowed(resource_miner, "Crystals"))
	# Mining uses a fixed lead point and two different distance thresholds.
	var orbit_field: Dictionary = {"orbit_center": Vector2.ZERO, "orbit_rate": 0.003}
	var orbit_rock: Dictionary = {"position": Vector2(1300, 0), "orbit_offset": Vector2(1300, 0), "rotation": 5.0, "radius": 10.0}
	var intercept: Vector2 = ECON.mining_intercept(Vector2(1000, 0), orbit_field, orbit_rock, 0.0)
	var arrival: float = Vector2(1000, 0).distance_to(intercept) / ECON.MINER_SPEED
	var arriving_rock: Vector2 = ECON.mining_rock_position(orbit_field, orbit_rock, arrival)
	assert(ECON.mining_in_range(intercept, arriving_rock, 10.0, true))
	assert(intercept.y > arriving_rock.y)
	assert(ECON.mining_in_range(Vector2(30, 0), Vector2.ZERO, 10.0))
	assert(not ECON.mining_in_range(Vector2(30, 0), Vector2.ZERO, 10.0, true))
	assert(ECON.mining_in_range(Vector2(45, 0), Vector2.ZERO, 10.0))
	assert(not ECON.mining_in_range(Vector2(47, 0), Vector2.ZERO, 10.0))
	assert(ECON.mining_in_range(Vector2(28, 0), Vector2.ZERO, 10.0, true))
	var sfx = preload("res://scripts/match_sfx.gd")
	# User replaced the removed construction recordings with queueAdd.
	assert(sfx.RECORDED_CUES["place"] == sfx.RECORDED_CUES["queueAdd"])
	assert(sfx.RECORDED_CUES["complete"] == sfx.RECORDED_CUES["queueAdd"])
	assert(sfx.thrust_size_gain(1) < sfx.thrust_size_gain(2))
	assert(sfx.thrust_size_gain(2) < sfx.thrust_size_gain(3))
	assert(is_equal_approx(sfx.thrust_size_gain(2), 1.0))
	assert(sfx.thrust_spatial_gain(1.0, 0.0, 1000.0, 0.25) == 0.0)
	assert(is_equal_approx(sfx.thrust_spatial_gain(1.0, 0.0, 1000.0, 1.0), 1.0))
	assert(sfx.thrust_spatial_gain(1.0, 125.0, 1000.0, 1.0) < 0.5)
	assert(sfx.thrust_spatial_gain(1.0, 250.0, 1000.0, 1.0) == 0.0)
	assert(sfx.thrust_spatial_gain(1.0, 100.0, 100.0, 2.0) == 0.0)
	assert(sfx.thrust_spatial_gain(0.0, 0.0, 1000.0, 2.0) == 0.0)
	var mining_loop := load(sfx.MINING_LOOP_PATH) as AudioStreamMP3
	assert(mining_loop != null and mining_loop.get_length() > 0.0 and mining_loop.loop)
	assert(not sfx.CUES.has("mining"))
	# Stale split preferences must not leave one bus hidden or muted.
	var audio_settings = preload("res://scripts/match_settings.gd").new()
	audio_settings.settings.set_value("audio", "sfx", 35.0)
	audio_settings.settings.set_value("audio", "sfx_muted", true)
	audio_settings.settings.set_value("audio", "ui", 75.0)
	audio_settings.settings.set_value("audio", "ui_muted", false)
	audio_settings.settings.set_value("audio", "voices", 40.0)
	audio_settings.settings.set_value("audio", "assistant_muted", true)
	audio_settings._read_audio_settings()
	var audio_music := AudioStreamPlayer.new()
	root.add_child(audio_music)
	audio_settings.background_music = audio_music
	audio_settings.apply_settings()
	var world_bus: int = AudioServer.get_bus_index("SFX")
	var ui_bus: int = AudioServer.get_bus_index("UI")
	assert(world_bus >= 0 and ui_bus >= 0 and world_bus != ui_bus)
	assert(AudioServer.is_bus_mute(world_bus) and AudioServer.is_bus_mute(ui_bus))
	assert(is_equal_approx(AudioServer.get_bus_volume_db(world_bus), linear_to_db(0.35)))
	assert(is_equal_approx(AudioServer.get_bus_volume_db(ui_bus), linear_to_db(0.35)))
	var voices_bus: int = AudioServer.get_bus_index("Voices")
	var assistant_bus: int = AudioServer.get_bus_index("Assistant Voice")
	assert(not AudioServer.is_bus_mute(voices_bus) and not AudioServer.is_bus_mute(assistant_bus))
	assert(is_equal_approx(AudioServer.get_bus_volume_db(voices_bus), linear_to_db(0.40)))
	assert(is_equal_approx(AudioServer.get_bus_volume_db(assistant_bus), linear_to_db(0.40)))
	var audio_mixer = sfx.new()
	root.add_child(audio_mixer)
	for voice in audio_mixer.world_pool:
		assert(voice["player"] is AudioStreamPlayer2D)
		assert(voice["player"].bus == &"SFX" and voice["player"].attenuation == 0.0)
	for voice in audio_mixer.ui_pool:
		assert(voice["player"] is AudioStreamPlayer)
		assert(voice["player"].bus == &"UI")
	assert(audio_mixer.mining_player.bus == &"SFX")
	assert(audio_mixer.mining_player is AudioStreamPlayer2D and audio_mixer.thrust_player is AudioStreamPlayer2D)
	assert(sfx.projected_audio_offset(Vector2(110, 50), Vector2(100, 50), 2.0) == Vector2(20, 0))
	assert(sfx.projected_audio_offset(Vector2(110, 50), Vector2(120, 50), 2.0) == Vector2(-20, 0))
	var blaster_sample: AudioStreamMP3 = audio_mixer.streams["blaster"][0] as AudioStreamMP3
	assert(blaster_sample != null and not blaster_sample.loop and blaster_sample.get_length() > 0.0)
	# Effects mute suppresses both pools, while preserving their routing.
	audio_mixer.play_cue("laser", 1.0, true)
	audio_mixer.play_cue("queueAdd")
	assert(audio_mixer.world_pool[0]["kind"] == "" and audio_mixer.ui_pool[0]["kind"] == "")
	audio_settings.sfx_muted = false
	audio_settings.apply_settings()
	audio_mixer.set_world_view(Vector2.ZERO, 1000.0, 8.0, 2.0)
	audio_mixer.play_cue("laser", 1.0, true, Vector2(50, 0))
	assert(audio_mixer.world_pool[0]["point"] == Vector2(50, 0))
	audio_mixer.play_cue("queueAdd")
	assert(audio_mixer.world_pool[0]["kind"] == "laser" and audio_mixer.ui_pool[0]["kind"] == "queueAdd")
	# Restore neutral mixer state before continuing gameplay fixtures.
	AudioServer.set_bus_volume_db(world_bus, 0.0)
	AudioServer.set_bus_volume_db(ui_bus, 0.0)
	audio_music.free()
	assert(audio_mixer.mining_player.stream is AudioStreamMP3)
	assert(audio_mixer.mining_player.stream.loop and audio_mixer.mining_player.stream.get_length() > 0.0)
	audio_mixer.set_mining_gain(1.0)
	assert(is_equal_approx(audio_mixer.mining_target, sfx.MINING_LOOP_GAIN))
	audio_mixer.free()
	# Strategic overview is silent even with a miner at camera center;
	# distant miners remain silent even at maximum tactical zoom.
	var wide_radius: float = sfx.viewport_audio_radius(Vector2(1200, 480), 0.02)
	assert(wide_radius > 9000.0)
	assert(sfx.mining_spatial_gain(0.0, 0.02) == 0.0)
	assert(sfx.mining_spatial_gain(0.0, sfx.MINING_MIN_PROJECTION) == 0.0)
	assert(sfx.mining_spatial_gain(30000.0, 1.0) == 0.0)
	assert(sfx.spatial_gain(0.0, 1000.0, 1.0) < sfx.spatial_gain(0.0, 1000.0, 8.0))
	assert(sfx.spatial_gain(1800.0, 1000.0, 8.0) == 0.0)
	assert(sfx.weapon_spatial_gain(0.0, 1000.0, 1.0) > sfx.spatial_gain(0.0, 1000.0, 1.0))
	assert(sfx.weapon_spatial_gain(1800.0, 1000.0, 8.0) == 0.0)
	assert(is_equal_approx(sfx.mining_spatial_gain(0.0, 1.0), 1.0))
	assert(sfx.mining_spatial_gain(0.0, 0.15) > 0.0)
	assert(sfx.mining_spatial_gain(0.0, 0.15) < sfx.mining_spatial_gain(0.0, 1.0))
	assert(sfx.mining_spatial_gain(300.0, 1.0) > sfx.mining_spatial_gain(600.0, 1.0))
	assert(sfx.mining_spatial_gain(600.0, 1.0) > sfx.mining_spatial_gain(900.0, 1.0))
	assert(sfx.mining_spatial_gain(sfx.MINING_MAX_DISTANCE, 1.0) == 0.0)
	var tracker = preload("res://scripts/match_audio_tracker.gd")
	assert(not tracker.mining_beam_active({"mining_active": false}))
	assert(not tracker.mining_beam_active({"mining_active": true, "mining_mode": "delivery"}))
	assert(tracker.mining_beam_active({"kind": "miner", "mining_active": true, "mining_mode": "mining", "mining_rock": Vector2.ZERO}))
	assert(tracker.new_weapon_shot(10.0, 9.5, 10.0))
	assert(not tracker.new_weapon_shot(10.0, 10.0, 10.0))
	assert(not tracker.new_weapon_shot(9.5, -1.0, 10.0))
	var art = HULL_ART.new()
	var first: Image = HULL_ART.sprite_cell(HULL_ART.FIGHTER_SPRITE, HULL_ART.FIGHTER_GRID, HULL_ART.FIGHTER_GRID, 0)
	var fighter: Image = HULL_ART.sprite_image("fighter")
	if first.is_empty() or first.get_data() != fighter.get_data():
		push_error("Fighter must use the first atlas cell.")
		quit(1)
		return
	var texture: Texture2D = art.hull_texture("fighter", Color.WHITE, true)
	if art.sprite_kind(texture) != "fighter" or art.production_icon("fighter", Color.WHITE) != texture or art.hull_texture("fighter", Color.WHITE, false) != texture:
		push_error("Fighter sprite must be shared across world and production variants.")
		quit(1)
		return
	var scout: Image = HULL_ART.sprite_image("scout")
	var scout_first: Image = HULL_ART.sprite_cell(HULL_ART.SCOUT_SPRITE, HULL_ART.SCOUT_GRID, HULL_ART.SCOUT_GRID, 0)
	assert(scout.get_size() == Vector2i(64, 64) and scout.get_data() == scout_first.get_data())
	var scout_texture: Texture2D = art.hull_texture("scout", Color.BLUE, true)
	assert(HULL_ART.has_authored_sprite("scout") and art.sprite_kind(scout_texture) == "scout")
	assert(art.production_icon("scout", Color.BLUE) == scout_texture and art.hull_texture("scout", Color.BLUE, false) == scout_texture)
	assert(art.selection_portrait_icon("scout").get_size() == Vector2(64, 64))
	assert(art.sprite_texture("scout", Color.RED).get_image().get_data() != scout_texture.get_image().get_data())
	assert(art.texture_half_size("scout") == 12.5)
	var harvester: Image = HULL_ART.sprite_image("miner")
	var harvester_first: Image = HULL_ART.sprite_cell(HULL_ART.HARVESTER_SPRITE, HULL_ART.HARVESTER_GRID, HULL_ART.HARVESTER_GRID, 0)
	assert(not harvester.is_empty() and harvester.get_data() == harvester_first.get_data())
	var harvester_texture: Texture2D = art.hull_texture("miner", Color.WHITE, true)
	assert(HULL_ART.has_authored_sprite("miner") and art.sprite_kind(harvester_texture) == "miner")
	assert(art.production_icon("miner", Color.WHITE) == harvester_texture and art.hull_texture("miner", Color.WHITE, false) == harvester_texture)
	var authored_station_texture: Texture2D = art.hull_texture("station", Color.WHITE, true)
	assert(HULL_ART.has_authored_sprite("station") and art.sprite_kind(authored_station_texture) == "station")
	assert(art.production_icon("station", Color.WHITE) == authored_station_texture)
	var authored_yard_texture: Texture2D = art.hull_texture("shipyard", Color.WHITE, true)
	assert(HULL_ART.has_authored_sprite("shipyard") and art.sprite_kind(authored_yard_texture) == "shipyard")
	assert(art.production_icon("shipyard", Color.WHITE) == authored_yard_texture)
	var yard_source: Image = HULL_ART.SHIPYARD_SPRITE.get_image()
	var yard_padded: Image = HULL_ART.sprite_image("shipyard")
	assert(yard_padded.get_width() == yard_padded.get_height())
	assert(yard_padded.get_used_rect().size == yard_source.get_used_rect().size)
	var variant_fixture: Dictionary = {"map": {"seed": 7564}, "starting_empires": [8, 2, 1, 5], "imperial_owner": ECON.IMPERIAL_OWNER_START}
	var peer_art = HULL_ART.new()
	art.configure_variants(variant_fixture, 1)
	peer_art.configure_variants(variant_fixture, 8)
	assert(art.faction_variants == peer_art.faction_variants)
	for kind in ["fighter", "scout", "ship", "miner"]:
		var used: Dictionary = {}
		for owner in [1, 2, 5, 8, ECON.IMPERIAL_OWNER_START, ECON.PIRATE_OWNER]:
			var variant: int = art.variant_for(kind, owner)
			assert(variant >= 0 and variant < HULL_ART.variant_count(kind) and not used.has(variant))
			used[variant] = true
		var selected_texture: Texture2D = art.hull_texture(kind, Color.WHITE, true, 1)
		assert(art.texture_variant(selected_texture) == art.variant_for(kind, 1))
		assert(art.production_icon(kind, Color.WHITE, 64, 1) == selected_texture)
		assert(art.hull_texture(kind, Color.WHITE, true) == selected_texture)
		assert(art.selection_portrait_icon(kind, 1) == art.selection_portrait_icon(kind))
	assert(art.variant_for("science_ship", 1) == 0)
	var mining_effects = preload("res://scripts/world_effects.gd").new()
	var light_ship: Dictionary = {"id": 77, "owner": 1, "kind": "miner", "mining_active": true, "mining_mode": "mining", "mining_rock": Vector2(50, 50)}
	var light_state: Dictionary = {"ships": [light_ship], "map": {"fields": []}}
	var light_bounds := Rect2(0, 0, 100, 100)
	var project_light: Callable = func(point: Vector2) -> Vector2: return point
	var visible_light: Callable = func(_point: Vector2) -> bool: return true
	var hidden_light: Callable = func(_point: Vector2) -> bool: return false
	var light_color: Callable = func(_owner: int) -> Color: return Color.WHITE
	assert(mining_effects.mining_lights(light_state, {77: {}}, light_bounds, 1.0, 0.0, project_light, visible_light, light_color).size() == 1)
	assert(mining_effects.mining_lights(light_state, {77: {}}, light_bounds, 1.0, 0.0, project_light, hidden_light, light_color).is_empty())
	light_ship["mining_active"] = false
	assert(mining_effects.mining_lights(light_state, {77: {}}, light_bounds, 1.0, 0.0, project_light, visible_light, light_color).is_empty())
	var session: Node = root.get_node("GameSession")
	# This legacy fixture mutates canonical state and manually advances ticks.
	# Keep it on the synchronous reference path; worker tests cover async state.
	session.set("threaded_authority_requested", false)
	if bool(session.call("start_solo", 1, [], [], 827, "invalid")):
		push_error("Invalid solo map layout accepted")
		quit(1)
		return
	if not (not bool(session.call("start_solo", 1, [2], [1, 1]))):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (not bool(session.call("start_solo", 1, [2], [1, 9]))):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (not bool(session.call("start_solo", 1, [2], [1]))):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	# Exercise the public solo/session contract without depending on setup
	# controls, widget names, button state or menu construction.
	if not bool(session.call("start_solo", 1, [2, 3, 4], [5, 2, 3, 4], 827, "Radial")):
		push_error("Valid four-empire solo match was rejected.")
		quit(1)
		return
	var initial_state: Dictionary = session.get("economy")
	for home_system in initial_state["planets"]:
		if not bool(home_system.get("home", false)):
			continue
		assert(is_equal_approx(ECON.production_modifier(home_system, "Metals"), 1.0))
		assert(is_equal_approx(ECON.production_modifier(home_system, "Food"), 1.0))
		assert(is_equal_approx(ECON.production_modifier(home_system, "Crystals"), 0.5))
		for resource in ECON.ACTIVE_PRODUCTION:
			var production_test: Dictionary = home_system.duplicate(true)
			production_test["levels"][resource] = 0
			production_test["buildings"][resource] = 0
			var modifier: float = ECON.production_modifier(production_test, resource)
			var zero_rate: float = ECON.rate(production_test, resource)
			production_test["buildings"][resource] = 1
			var increment: float = ECON.rate(production_test, resource) - zero_rate
			assert(increment > 0.0)
			production_test["buildings"][resource] = 3
			assert(is_equal_approx(ECON.production_modifier(production_test, resource), modifier))
			assert(is_equal_approx(ECON.rate(production_test, resource) - zero_rate, 3.0 * increment))
			production_test["levels"][resource] = 2
			assert(is_equal_approx(ECON.rate(production_test, resource) - zero_rate, 5.0 * increment))
	var roster: Dictionary = session.get("players")
	if int(initial_state["map"]["seed"]) != 827 or initial_state["map"]["layout"] != "Radial":
		push_error("Solo seed or layout was not preserved by the session.")
		quit(1)
		return
	if roster.size() != 4:
		push_error("Solo roster is incorrect.")
		quit(1)
		return
	for player in roster:
		_assert_solo_starting_fleet(initial_state, int(player))
	var imperial: int = int(initial_state.get("imperial_owner", 0))
	var core: Dictionary = initial_state["planets"][initial_state["map"]["imperial_system"]]
	assert(imperial > 0 and not roster.has(imperial) and int(core["owner"]) == imperial)
	assert(core["yards"].size() == 1 and int(core["yards"][0]["level"]) == ECON.MAX_SHIPYARD_LEVEL)
	assert(ECON.attachment_at_port(core, 2).get("kind") == "agriculture")
	assert(ECON.attachment_at_port(core, 3).get("kind") == "warehouse")
	var walls: Array = initial_state["ships"].filter(func(craft: Dictionary) -> bool: return int(craft["owner"]) == imperial and craft["kind"] == "wall_segment")
	assert(walls.size() == ECON.IMPERIAL_WALL_SEGMENTS)
	var center: Vector2 = initial_state["map"]["points"][initial_state["map"]["imperial_system"]]
	var belt: Dictionary = initial_state["map"]["fields"][initial_state["map"]["imperial_system"]]
	var patrol_count: int = 0
	var belt_radius: float = float(belt["orbit_radius"])
	assert(belt["orbit_center"] == center and belt_radius > 0.0)
	var claim_base: float = ECON.territory_base_radius(initial_state["map"])
	assert(ECON.territory_kernel_reach(claim_base, 1) == ECON.territory_kernel_reach(claim_base, 150))
	assert(ECON.territory_base_radius({"size": Vector2(1000, 1000)}) == claim_base)
	for craft in initial_state["ships"]:
		if int(craft["owner"]) != imperial or ECON.is_static_structure(craft):
			continue
		assert((craft["position"] as Vector2).distance_to(center) < belt_radius * 1.13)
		if ECON.military_hull(str(craft["kind"])):
			patrol_count += 1
			assert(not bool(craft.get("holding", false)) and craft.get("unit_order", {}).get("kind") == "patrol")
			# Launch clearance can place a hull closer to the station than its preferred radius.
			assert(craft["patrol_start_point"] == craft["position"])
			assert((craft["patrol_end_point"] as Vector2).distance_to(center) < belt_radius)
			assert((craft["patrol_start_point"] as Vector2).distance_to(craft["patrol_end_point"]) > belt_radius * 0.10)
	var strength: float = MAP.preset_factor(initial_state["map"].get("settings", {}), "empire", 0.65, 1.50)
	assert(patrol_count == maxi(1, roundi(15.0 * strength)) + maxi(1, roundi(9.0 * strength)))
	var grid: Dictionary = ECON.wall_grid(initial_state)
	for wall in walls:
		var apothem: float = center.distance_to(Geometry2D.get_closest_point_to_segment(center, wall["wall_a"], wall["wall_b"]))
		assert(apothem > float(belt["orbit_radius"]) * 1.13 + MAP.ASTEROID_MAX_RADIUS)
		var outside: Vector2 = center.lerp(wall["position"], 1.1)
		assert(ECON.wall_first_hit(initial_state, grid, 1, center, outside, true).is_empty())
		assert(ECON.wall_first_hit(initial_state, grid, ECON.PIRATE_OWNER, center, outside, true).is_empty())
		initial_state["elapsed"] = ECON.PIRATE_GRACE_YEARS
		assert(not ECON.wall_first_hit(initial_state, grid, ECON.PIRATE_OWNER, center, outside, true).is_empty())
		initial_state["elapsed"] = 0.0
	var pirate_bases: Array = initial_state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "pirate_base")
	assert(pirate_bases.size() == 5)
	for base in pirate_bases:
		assert(int(base["owner"]) == ECON.PIRATE_OWNER and ECON.static_complete(base))
		assert((base["position"] as Vector2).distance_to(center) > (initial_state["map"]["points"][0] as Vector2).distance_to(center))
		assert(initial_state["ships"].filter(func(craft: Dictionary) -> bool: return bool(craft.get("rogue", false)) and int(craft.get("pirate_faction", -1)) == int(base["id"])).size() == 5)
	assert(not initial_state["starting_empires"].has(imperial) and not initial_state["ai_players"].has(imperial))
	for player in roster:
		assert(ECON.diplomacy_allows(initial_state, imperial, int(player), "trade") and ECON.open_borders(initial_state, imperial, int(player)))
		assert(ECON.diplomacy_grants(initial_state, int(player), imperial, "trade"))
	assert(not ECON.empires_allied(initial_state, 1, 2))
	for id in range(1, 5):
		if int(roster[id]["color"]) != (5 if id == 1 else id) or int(roster[id]["team"]) != id:
			push_error("Solo empire identity or unique color did not persist.")
			quit(1)
			return
	session.call("leave_solo")
	if str(session.get("phase")) != "offline":
		push_error("Leaving the solo match did not reset the session.")
		quit(1)
		return
	if not (bool(session.call("start_solo", 1, [], [], null, "Radial"))):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (bool(session.get("is_solo"))):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (session.multiplayer.multiplayer_peer is OfflineMultiplayerPeer):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	var state: Dictionary = session.get("economy")
	if ECON.credit_balance(state, 1) != ECON.STARTING_GC:
		push_error("Solo treasury did not reset at match start.")
		quit(1)
		return
	if state["map"].get("layout") != MAP.DEFAULT_LAYOUT:
		push_error("Explicit legacy solo layout is not Radial")
		quit(1)
		return
	if not (int(state["time_speed"]) == 1):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	_assert_solo_starting_fleet(state, 1)
	# Isolate original construction and colonization assertions.
	state["ships"].clear()
	session.call("request_time_speed", 0)
	var frozen: Dictionary = state.duplicate(true)
	for i in range(4):
		session.call("_economy_tick")
	# Objective cooldowns use the authority real-time clock, which runs while paused (v0.75.0).
	frozen["objective_clock"] = state.get("objective_clock", 0.0)
	if not (state == frozen):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	session.call("request_time_speed", 3)
	if not (int(state["time_speed"]) == 0):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	for speed in [1, 2, 5]:
		session.call("request_time_speed", speed)
		var before: float = float(state["elapsed"])
		var credits_before: float = ECON.credit_balance(state, 1)
		session.call("_economy_tick")
		if ECON.credit_balance(state, 1) <= credits_before:
			push_error("Solo treasury did not accrue taxes while running.")
			quit(1)
			return
		if not (is_equal_approx(float(state["elapsed"]) - before, 0.1 * float(speed))):
			push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
			quit(1)
			return
	session.call("request_time_speed", 1)
	var planets: Array = state["planets"]
	if not (planets.size() == state["map"]["points"].size()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (state["map"]["cluster_sizes"].is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	var neighbor: int = -1
	for i in range(1, planets.size()):
		if MAP.linked(state["map"], 0, i) and ECON.has_planets(planets[i]):
			neighbor = i
			break
	if not (neighbor >= 0):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	planets[0]["population"] = 1500.0
	planets[0]["stock"]["Metals"] = 400.0
	state["galactic_credits"][1] = 3000.0
	planets[0]["levels"]["Food"] = 3
	# Colony and Freighter hulls require a Medium shipyard (v0.55.0).
	if planets[0]["yards"].size() != 1 or planets[0]["yards"][0]["level"] != 1:
		push_error("Starting Small shipyard missing.")
		quit(1)
		return
	planets[0]["yards"][0]["level"] = 2
	session.call("request_operation", 0, "colony_ship")
	for i in range(ceili(ECON._work("colony_ship", 1) / ECON.yard_speed(1) / 0.1) + 1):
		session.call("_economy_tick")
	if not (state["ships"].size() == 1):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	session.call("request_colonize", int(state["ships"][0]["id"]), neighbor)
	if not (int(planets[neighbor]["owner"]) == 0):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	# The default solo seed is random; budget for actual travel plus the orbital assembly.
	var colony_hull: Dictionary = state["ships"][0]
	var travel: float = (colony_hull["position"] as Vector2).distance_to(state["map"]["points"][neighbor]) / ECON.ship_speed("colony_ship")
	for i in range(ceili((travel * 1.5 + ECON.COLONY_TRANSFORM_TIME) / 0.1) + 1020):
		session.call("_economy_tick")
		if int(planets[neighbor]["owner"]) == 1:
			break
	if not (int(planets[neighbor]["owner"]) == 1):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (state["ships"].is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not planets[neighbor]["yards"].is_empty() or ECON.free_attachment_port(planets[neighbor]) != 1:
		push_error("A newly founded colony must have no shipyard and its first port must be free.")
		quit(1)
		return
	for material in ECON._cost("ship", 1):
		planets[0]["stock"][material] = maxf(float(planets[0]["stock"][material]), float(ECON._cost("ship", 1)[material]))
	session.call("request_operation", 0, "ship")
	if not (planets[0]["queue"].size() == 1):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	for i in range(100):
		session.call("_economy_tick")
	if not (state["ships"].size() == 1):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	session.call("leave_solo")
	if not (str(session.get("phase")) == "offline"):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not ((session.get("economy") as Dictionary).is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (bool(session.call("start_solo", 3, [3, 2], [5, 4, 6], 827, "Radial"))):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (session.get("players")[1]["color"] == 5 and session.get("players")[2]["color"] == 4 and session.get("players")[3]["color"] == 6):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	var setup: Dictionary = session.get("economy")
	if not (int(setup["time_speed"]) == 1):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if setup["map"].get("layout") != "Radial":
		push_error("Explicit solo map layout not applied")
		quit(1)
		return
	if not (setup["map"]["cluster_sizes"].is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (setup.has("diplomacy") and ECON.diplomatic_relation(setup, 1, 2) == ECON.DIPLO_NEUTRAL and ECON.diplomatic_relation(setup, 1, 3) == ECON.DIPLO_NEUTRAL and ECON.diplomatic_relation(setup, 2, 3) == ECON.DIPLO_NEUTRAL):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (session.get("players")[2]["ai"]):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (setup["ai_players"] == [2, 3]):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	for player in [1, 2, 3]:
		_assert_solo_starting_fleet(setup, player)
	for index in [1, 2]:
		setup["planets"][index]["population"] = 1500.0
		setup["planets"][index]["stock"]["Metals"] = 400.0
		setup["planets"][index]["stock"]["Crystals"] = 75.0
		setup["galactic_credits"][index + 1] = 2000.0
		setup["planets"][index]["levels"]["Food"] = 3
	session.call("_economy_tick")
	if not (not setup["planets"][1]["queue"].is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (not setup["planets"][2]["queue"].is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	if not (setup["planets"][0]["queue"].is_empty()):
		push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
		quit(1)
		return
	# AI first upgrades to the Medium shipyard that Colony hulls require (v0.55.0).
	var colony_budget: float = 150.0 + ECON._work("colony_ship", 1) / ECON.yard_speed(2)
	for i in range(ceili(colony_budget * 2.0 / 0.1)):
		session.call("_economy_tick")
		if [2, 3].all(func(player: int) -> bool: return setup["ships"].any(func(ship: Dictionary) -> bool: return int(ship["owner"]) == player and ship["kind"] == "colony_ship")):
			break
	for player in [2, 3]:
		if not (setup["ships"].any(func(ship: Dictionary) -> bool: return int(ship["owner"]) == player and ship["kind"] == "colony_ship")):
			push_error("Solo smoke assertion failed at original line " + str(get_stack()[0]["line"]))
			quit(1)
			return
	session.call("leave_solo")
	print("PASS: offline solo planetary match, colonization, ship construction, reset")
	quit(0)

# Opt-in rendered regression. The ordinary headless solo smoke stays unchanged.
# Run with a real GL Compatibility renderer, not Godot's headless dummy renderer.
func _lighting_capture(viewport: SubViewport) -> Image:
	await process_frame
	await process_frame
	await RenderingServer.frame_post_draw
	return viewport.get_texture().get_image()

func _lighting_luma(c: Color) -> float:
	return c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722

func _lighting_normal_response(viewport: SubViewport, batches: LIGHT_BATCHES, art: HULL_ART) -> float:
	var center := Vector2(384, 384)
	var texture: Texture2D = art.hull_texture("ship", Color("#63a9df"), true)
	batches.begin_frame()
	batches.queue_overview_hull(texture, center, 0.0, 128.0)
	batches.set_world_lights([[center + Vector2(-240, -150), 1400.0, Color("#ffe6bb"), 1.55, 0.0, true]])
	batches.flush_world(0.0, art)
	var material: ShaderMaterial = batches.overview_batches[texture].material
	var normal: Texture2D = material.get_shader_parameter("normal_map")
	var flat := Image.create_empty(normal.get_width(), normal.get_height(), false, Image.FORMAT_RGB8)
	flat.fill(Color(0.5, 0.5, 1.0))
	var authored: Image = await _lighting_capture(viewport)
	material.set_shader_parameter("normal_map", ImageTexture.create_from_image(flat))
	var flattened: Image = await _lighting_capture(viewport)
	material.set_shader_parameter("normal_map", normal)
	# Isolate the normal map's contribution without changing albedo, depth or light.
	var total: float = 0.0
	var count: int = 0
	for y in range(256, 512):
		for x in range(256, 512):
			var pixel: Color = authored.get_pixel(x, y)
			if pixel.a >= 0.95:
				total += absf(_lighting_luma(pixel) - _lighting_luma(flattened.get_pixel(x, y)))
				count += 1
	return total / float(count) if count > 2000 else 0.0

func _lighting_measure(reference: Image, dark: Image, lit: Image, sample: Dictionary, star: Vector2) -> Dictionary:
	var center: Vector2 = sample["center"]
	var extent: float = sample["extent"]
	var toward: Vector2 = (star - center).normalized()
	var reach: int = ceili(extent * sqrt(2.0))
	var totals: Array[float] = [0.0, 0.0]
	var weights: Array[float] = [0.0, 0.0]
	var counts: Array[int] = [0, 0]
	for y in range(floori(center.y) - reach, ceili(center.y) + reach):
		for x in range(floori(center.x) - reach, ceili(center.x) + reach):
			var p := Vector2(float(x) + 0.5, float(y) + 0.5)
			var projection: float = (p - center).dot(toward)
			# Ignore the centerline and background/transparent fringe. Reference
			# is the identical rendered batch with its lighting material removed.
			if absf(projection) < extent * 0.10:
				continue
			var base: Color = reference.get_pixel(x, y)
			var weight: float = _lighting_luma(base)
			if base.a < 0.95 or weight < 0.07:
				continue
			var side: int = 0 if projection > 0.0 else 1
			var response: float = maxf(0.0, _lighting_luma(lit.get_pixel(x, y)) - _lighting_luma(dark.get_pixel(x, y)))
			totals[side] += response
			weights[side] += weight
			counts[side] += 1
	var near: float = totals[0] / maxf(weights[0], 0.001)
	var far: float = totals[1] / maxf(weights[1], 0.001)
	var valid: bool = counts[0] >= 20 and counts[1] >= 20 and near + far >= 0.025
	return {"kind": sample["kind"], "bearing_deg": sample["bearing_deg"], "heading_deg": sample["heading_deg"], "extent": extent, "near": near, "far": far, "near_pixels": counts[0], "far_pixels": counts[1], "valid": valid, "correct_side": valid and near > far}

func _test_module_emitters(viewport: SubViewport, canvas: Control, batches: LIGHT_BATCHES, art: HULL_ART, output: String) -> bool:
	var view := STRUCTURE_VIEW.new()
	var origin := Vector2(430, 570)
	var system := {"owner": 1, "station": {"hp": ECON.STATION_HP}, "queue": [], "stock": {"Metals": 0.0}, "attachments": [
		{"kind": "industry", "station_slot": 1, "completed": true, "hp": ECON.YARD_HP},
		{"kind": "agriculture", "station_slot": 2, "completed": true, "hp": ECON.YARD_HP},
	]}
	var state := {"planets": [system], "map": {"points": [origin], "fields": [{"anchor": 0, "orbit_center": origin, "orbit_radius": 150.0}]}}
	view.configure(canvas, batches, art, null, func(point: Vector2) -> Vector2: return point, func() -> float: return HULL_ART.STATION_RADIUS, Callable(), func(_p, _r, _health, _shield): pass, Callable(), func(_detailed: bool) -> float: return 60.0 / HULL_ART.attachment_half_size("industry"))
	var draw_modules := func() -> void:
		batches.begin_frame()
		view.draw_attachments(state, 0, Color("#3b9cfa"), 0.0, {}, false)
		batches.set_world_lights([])
		batches.flush_world(0.0, art)
	draw_modules.call()
	var empty: Image = await _lighting_capture(viewport)
	system["stock"]["Metals"] = 0.01
	draw_modules.call()
	var stocked: Image = await _lighting_capture(viewport)
	system["stock"]["Metals"] = 0.0
	draw_modules.call()
	var drained: Image = await _lighting_capture(viewport)
	var agriculture_material: ShaderMaterial = batches.authored_lighting["agriculture"]
	agriculture_material.set_shader_parameter("module_emitter", Vector3.ZERO)
	var unlit_dome: Image = await _lighting_capture(viewport)
	agriculture_material.set_shader_parameter("module_emitter", HULL_ART.AGRICULTURE_EMITTER)
	var valid: bool = true
	for port in [1, 2]:
		var variant: String = ECON.attachment_variant(system["attachments"][port - 1])
		var center: Vector2 = STRUCTURE_VIEW.port_visual_position(state, 0, port, 0.0, variant)
		var area := Rect2i(Vector2i(center) - Vector2i(85, 85), Vector2i(171, 171))
		var before: Image = empty.get_region(area)
		var after: Image = stocked.get_region(area)
		var again: Image = drained.get_region(area)
		var no_dome: Image = unlit_dome.get_region(area)
		var is_industry: bool = port == 1
		valid = before.get_data() == again.get_data() and valid
		valid = (before.get_data() == no_dome.get_data() if is_industry else before.get_data() == after.get_data()) and valid
		var dark: Image = before if is_industry else no_dome
		var lit: Image = after if is_industry else before
		var affected: int = 0
		var peak: float = 0.0
		for y in range(area.size.y):
			for x in range(area.size.x):
				var change: Color = lit.get_pixel(x, y) - dark.get_pixel(x, y)
				if _lighting_luma(change) > 0.025:
					affected += 1
					peak = maxf(peak, change.r if is_industry else change.g)
		print("MODULE LIGHTING ", "Industry" if is_industry else "Agriculture", " affected=", affected, " peak=", peak)
		valid = valid and affected >= 100 and affected < 2000 and peak > 0.25
		valid = lit.save_png(output.path_join("module-%d-lit.png" % port)) == OK and valid
		valid = dark.save_png(output.path_join("module-%d-unlit.png" % port)) == OK and valid
	return valid

func _run_lighting_test(module_lighting_only: bool) -> void:
	if DisplayServer.get_name() == "headless":
		push_error("Lighting regression requires a rendering display; use xvfb-run on Linux, not --headless.")
		quit(1)
		return
	var output: String = OS.get_environment("SOLARCHY_LIGHTING_OUTPUT")
	if output.is_empty():
		output = "user://lighting-test"
	output = ProjectSettings.globalize_path(output)
	if DirAccess.make_dir_recursive_absolute(output) != OK:
		push_error("Cannot create lighting report folder: " + output)
		quit(1)
		return
	var viewport := SubViewport.new()
	viewport.size = Vector2i(1152, 1152)
	viewport.disable_3d = true
	viewport.transparent_bg = true
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(viewport)
	var canvas := Control.new()
	canvas.size = Vector2(viewport.size)
	viewport.add_child(canvas)
	var art = HULL_ART.new()
	var batches = LIGHT_BATCHES.new()
	batches.build(canvas)
	var module_emitters_passed: bool = await _test_module_emitters(viewport, canvas, batches, art, output)
	if not module_emitters_passed:
		push_error("Station module emitters did not remain localized or follow their stock rules.")
	var normal_response: float = await _lighting_normal_response(viewport, batches, art)
	print("LIGHTING FREIGHTER NORMAL RESPONSE ", normal_response)
	var relief_passed: bool = normal_response >= 0.03
	if not relief_passed:
		push_error("Freighter normal map did not contribute enough visible surface relief.")
	var celestial = LIGHT_CELESTIAL.new()
	var star := Vector2(viewport.size) * 0.5 - Vector2(18.0, 12.0)
	var tint := Color("#ffe6bb")
	# The station ring covers the star; its transparent center does not.
	# Create the station batch first to cover late celestial node creation.
	var station_texture: Texture2D = art.hull_texture("station", Color.WHITE, true)
	batches.begin_frame()
	batches.queue_overview_hull(station_texture, star, 0.0, 56.0)
	batches.set_world_lights([])
	batches.flush_world(0.0, art)
	var station_batch: MultiMeshInstance2D = batches.overview_batches[station_texture]
	var station_material: Material = station_batch.material
	station_batch.material = null
	var station_only: Image = await _lighting_capture(viewport)
	celestial.draw_star(0, star, 44.0, tint, false, canvas, 0.0)
	var overlap: Image = await _lighting_capture(viewport)
	station_batch.hide()
	var star_only: Image = await _lighting_capture(viewport)
	var probe := Vector2i(star + Vector2(0.0, -38.0))
	var hole := Vector2i(star)
	var expected: Color = station_only.get_pixelv(probe)
	var actual: Color = overlap.get_pixelv(probe)
	var obscuring: Color = star_only.get_pixelv(probe)
	if expected.a < 0.99 or absf(_lighting_luma(expected) - _lighting_luma(obscuring)) < 0.10 or absf(_lighting_luma(expected) - _lighting_luma(actual)) > 0.03 or not overlap.get_pixelv(hole).is_equal_approx(star_only.get_pixelv(hole)):
		push_error("The station ring must cover the star without obscuring it through the center.")
		quit(1)
		return
	# Completed and construction shipyards remain visible over a station port.
	batches.begin_frame()
	var yard_texture: Texture2D = art.hull_texture("shipyard", Color("#ff4848"), true)
	var yard: Vector2 = star + Vector2(22.0, 0.0)
	batches.queue_overview_hull(yard_texture, yard, 0.0, 56.0)
	batches.queue_overview_hull(yard_texture, yard, 0.0, 56.0, true)
	batches.queue_overview_hull(station_texture, star, 0.0, 56.0)
	batches.flush_world(0.0, art)
	var yard_batch: MultiMeshInstance2D = batches.overview_batches[yard_texture]
	var building_yard_batch: MultiMeshInstance2D = batches.cloaked_overview_batches[yard_texture]
	assert(yard_batch.get_parent() == batches.shipyard_hulls and building_yard_batch.get_parent() == batches.shipyard_hulls)
	yard_batch.material = null
	building_yard_batch.hide()
	var yard_overlap: Image = await _lighting_capture(viewport)
	station_batch.hide()
	var yard_only: Image = await _lighting_capture(viewport)
	assert(absf(_lighting_luma(yard_only.get_pixelv(probe)) - _lighting_luma(expected)) >= 0.10)
	assert(yard_overlap.get_pixelv(probe).is_equal_approx(yard_only.get_pixelv(probe)))
	station_batch.show()
	yard_batch.hide()
	yard_batch.material = batches.authored_lighting["shipyard"]
	station_batch.material = station_material
	batches.set_world_lights([[star, 1600.0, tint, 1.55, 0.0, true, 44.0]])
	var ring_overlap: Image = await _lighting_capture(viewport)
	batches.set_world_lights([])
	var dark_overlap: Image = await _lighting_capture(viewport)
	assert(_lighting_luma(ring_overlap.get_pixelv(probe)) > _lighting_luma(dark_overlap.get_pixelv(probe)))
	# Only the yard material receives station occlusion, not ordinary ships.
	batches.set_world_lights([[star, 1600.0, tint, 1.55, 0.0, true, 44.0]], [], [[star + Vector2(70.0, 0.0), 30.0, null, 0.0, 0.0]])
	assert(batches.authored_lighting["shipyard"].get_shader_parameter("receive_station_shadows"))
	assert(batches.authored_lighting["shipyard"].get_shader_parameter("shadow_count") == 1)
	assert(not batches.authored_lighting["fighter"].get_shader_parameter("receive_station_shadows"))
	# Continue the actual directional-lighting tests with the same star layer.
	var kinds: Array[String] = []
	# Include every gameplay hull, vector structure and authored material.
	# New assets registered here automatically enter all direction cases.
	for kind in ECON.SHIP_KINDS + HULL_ART.HULL_OUTLINES.keys() + HULL_ART.AUTHORED_SPRITE_KINDS:
		if not kinds.has(str(kind)):
			kinds.append(str(kind))
	kinds.append("asteroid")
	var freighter_variants: Dictionary = {}
	var freighter_cases: Dictionary = {}
	for variant in range(1, HULL_ART.variant_count("ship")):
		freighter_variants[variant] = variant
		var label: String = "ship:variant%d" % variant
		freighter_cases[label] = variant
		kinds.append(label)
	art.faction_variants["ship"] = freighter_variants
	if module_lighting_only:
		kinds = ["industry", "agriculture", "warehouse"]
	var rock_reference_shader := Shader.new()
	rock_reference_shader.code = "shader_type canvas_item; render_mode unshaded; void fragment() { COLOR = texture(TEXTURE, UV); }"
	var rock_reference := ShaderMaterial.new()
	rock_reference.shader = rock_reference_shader
	var results: Array[Dictionary] = []
	var all_valid: bool = relief_passed and module_emitters_passed
	# All eight azimuths for each hull at four distinct absolute headings,
	# at two rendered sizes. Keep ring populations independent of heading.
	for size_index in range(2):
		var extent: float = 44.0 if size_index == 0 else 32.0
		canvas.position = Vector2.ZERO if size_index == 0 else Vector2(23.0, -17.0)
		var capture_star: Vector2 = canvas.get_global_transform_with_canvas() * star
		for page_start in range(0, kinds.size(), 3):
			for rotation_index in range(4):
				var samples: Array[Dictionary] = []
				batches.begin_frame()
				celestial.begin_frame()
				celestial.draw_star(0, star, 44.0, tint, false, canvas, 0.0)
				var rocks: Array = []
				for kind_index in range(page_start, mini(page_start + 3, kinds.size())):
					var label: String = kinds[kind_index]
					var owner: int = freighter_cases.get(label, 0)
					var kind: String = "ship" if owner > 0 else label
					var texture: Texture2D = null
					if kind != "asteroid":
						texture = art.hull_texture(kind, Color("#63a9df"), true, owner)
					var radius: float = 175.0 + 150.0 * float(kind_index - page_start)
					for bearing_index in range(8):
						var bearing: float = TAU * float(bearing_index) / 8.0
						var heading: float = PI * 0.5 * float(rotation_index)
						var center: Vector2 = star + Vector2.from_angle(bearing) * radius
						if kind == "asteroid":
							rocks.append({"id": bearing_index, "position": center, "remaining": 1.0, "initial": 1.0, "radius": extent / 1.16, "resource": "Metals", "rotation": heading})
						else:
							batches.queue_overview_hull(texture, center, heading + HULL_ART.sprite_heading_offset(kind), extent)
						samples.append({"kind": label, "center": canvas.get_global_transform_with_canvas() * center, "extent": extent, "bearing_deg": bearing_index * 45, "heading_deg": rotation_index * 90})
				batches.set_world_lights([])
				celestial.set_asteroid_lights(canvas, [])
				if not rocks.is_empty():
					var previous_rock_node: MeshInstance2D = celestial.asteroid_sprite_nodes.get(0)
					var previous_rock_mesh: Mesh = previous_rock_node.mesh if is_instance_valid(previous_rock_node) else null
					celestial.draw_asteroid_chunks({"chunks": rocks}, Rect2(Vector2.ZERO, canvas.size), 1.0, canvas, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0, 0.0, 0)
					var current_rock_node: MeshInstance2D = celestial.asteroid_sprite_nodes[0]
					assert(current_rock_node.mesh != null and current_rock_node.mesh.get_surface_count() == 1)
					if previous_rock_mesh != null:
						assert(current_rock_node == previous_rock_node and current_rock_node.mesh.get_rid() == previous_rock_mesh.get_rid())
					# Exercise empty and reappearing batches before the next real render.
					celestial.draw_asteroid_chunks({"chunks": []}, Rect2(Vector2.ZERO, canvas.size), 1.0, canvas, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0, 0.0, 0)
					assert(not current_rock_node.visible)
					var retained_rock_rid: RID = current_rock_node.mesh.get_rid()
					celestial.draw_asteroid_chunks({"chunks": rocks}, Rect2(Vector2.ZERO, canvas.size), 1.0, canvas, Vector2.ZERO, Vector2.ZERO, 1.0, 1.0, 0.0, 0)
					assert(current_rock_node.visible and current_rock_node.mesh.get_rid() == retained_rock_rid)
				batches.flush_world(0.0, art)
				var materials: Dictionary = {}
				for texture in batches.overview_batches:
					var instance: MultiMeshInstance2D = batches.overview_batches[texture]
					if instance.visible and HULL_ART.has_authored_sprite(art.sprite_kind(texture)):
						var material: ShaderMaterial = instance.material as ShaderMaterial
						if material == null:
							push_error("Missing authored lighting material: " + art.sprite_kind(texture))
							quit(1)
							return
						var required_maps := ["normal_map", "height_map", "occlusion_map", "specular_map"]
						if art.sprite_kind(texture) == "warehouse":
							required_maps = ["normal_map"]
						for parameter in required_maps:
							var image_map: Texture2D = material.get_shader_parameter(parameter) as Texture2D
							if image_map == null or image_map.get_size() != texture.get_size():
								push_error("Missing/mismatched map %s for %s" % [parameter, art.sprite_kind(texture)])
								quit(1)
								return
					materials[texture] = instance.material
					instance.material = null
				var rock_instance: MeshInstance2D = celestial.asteroid_sprite_nodes.get(0) if not rocks.is_empty() else null
				var rock_material: Material = null
				if is_instance_valid(rock_instance):
					rock_material = rock_instance.material
					rock_instance.material = rock_reference
				var reference: Image = await _lighting_capture(viewport)
				for texture in materials:
					batches.overview_batches[texture].material = materials[texture]
				if is_instance_valid(rock_instance):
					rock_instance.material = rock_material
				var dark: Image = await _lighting_capture(viewport)
				var lights: Array = [[star, 1600.0, tint, 1.55, 0.0, true, 44.0]]
				batches.set_world_lights(lights)
				celestial.set_asteroid_lights(canvas, lights)
				var lit: Image = await _lighting_capture(viewport)
				if reference == null or dark == null or lit == null or reference.is_empty() or dark.is_empty() or lit.is_empty():
					push_error("Lighting test did not obtain rendered pixels.")
					quit(1)
					return
				var prefix: String = "%s/page%d_size%d_heading%d" % [output, page_start / 3, size_index, rotation_index * 90]
				if reference.save_png(prefix + "_reference.png") != OK or dark.save_png(prefix + "_ambient.png") != OK or lit.save_png(prefix + "_stellar.png") != OK:
					all_valid = false
				for sample in samples:
					var result: Dictionary = _lighting_measure(reference, dark, lit, sample, capture_star)
					results.append(result)
					if not result["valid"]:
						all_valid = false
					if not result["correct_side"]:
						print("LIGHTING SUSPECT ", JSON.stringify(result))
	var groups: Dictionary = {}
	# Score the broad lighting orientation, not individual decorative
	# pixels. Fail any inverted case, not just systematic group inversions.
	for kind in kinds:
		for size_index in range(2):
			for heading_index in range(4):
				var key: String = "%s/size%d/heading%d" % [kind, size_index, heading_index * 90]
				var count: int = 0
				var valid: int = 0
				var near: float = 0.0
				var far: float = 0.0
				for result in results:
					if result["kind"] != kind or result["extent"] != (44.0 if size_index == 0 else 32.0) or result["heading_deg"] != heading_index * 90:
						continue
					valid += 1 if result["valid"] else 0
					count += 1 if result["correct_side"] else 0
					near += float(result["near"])
					far += float(result["far"])
				var passed: bool = valid == 8 and count == 8 and near > far * 1.15
				groups[key] = {"pass": passed, "valid": valid, "correct_side": count, "near_sum": near, "far_sum": far}
				all_valid = all_valid and passed
				print("LIGHTING GROUP ", key, " ", JSON.stringify(groups[key]))
	all_valid = all_valid and results.size() == kinds.size() * 64
	var report := {"passed": all_valid, "freighter_normal_response": normal_response, "kinds": kinds, "case_count": results.size(), "groups": groups, "cases": results, "criterion": "8 valid and 8 correct bearings per group; aggregate near response >1.15*far response"}
	var file := FileAccess.open(output.path_join("report.json"), FileAccess.WRITE)
	if file == null:
		push_error("Could not write lighting report.")
		quit(1)
		return
	file.store_string(JSON.stringify(report, "\t"))
	file.close()
	print("Lighting report: ", output, " passed=", all_valid)
	viewport.queue_free()
	quit(0 if all_valid else 1)

# Exercise target acquisition against a frozen combat snapshot without movement.
func _complete_tutorial_trade(state: Dictionary, trader: Dictionary, target: int) -> void:
	assert(ECON.authority_unit_orders_for(state, 1, [{"ids": [trader["id"]], "order": {"kind": "trade_route", "target": target}}], false))
	var home: int = trader["unit_order"]["home"]
	var graph: Dictionary = ECON.military_graph(state)
	for node in [home, target, home]:
		trader["position"] = ECON.station_position(state, node, state["elapsed"])
		ECON._work_trade_route(state, graph, trader, 0.0)

func _test_stance_acquisition() -> void:
	var state: Dictionary = {"map": {}, "teams": {1: 1, 2: 2, 3: 1}, "elapsed": 10.0}
	var frame = preload("res://scripts/combat_frame.gd").new()
	var defender: Dictionary = {"id": 10, "owner": 1, "kind": "fighter", "route": []}
	var enemy: Dictionary = {"id": 20, "owner": 2, "kind": "fighter"}
	var ally: Dictionary = {"id": 30, "owner": 3, "kind": "ship"}
	frame.by_id = {10: defender, 20: enemy, 30: ally}
	frame.team_by_id = {10: 1, 20: 2, 30: 1}
	frame.positions = {10: Vector2.ZERO, 20: Vector2(1000, 0), 30: Vector2(800, 0)}
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == -1)
	ECON._clear_stance(defender)
	defender["aggressive_auto"] = true
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == 20)
	ECON._clear_stance(defender)
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, false, false) == -1)
	assert(not defender.has("stance_target"))
	ECON._clear_stance(defender)
	defender["aggressive_auto"] = false
	ally["stance_hit_source"] = 20
	ally["stance_hit_time"] = 10.0
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == 20)
	assert(defender["stance_rescue"] == 30)
	ECON._clear_stance(defender)
	ally["stance_hit_time"] = 0.0
	frame = _stance_frame_at(frame, 20, Vector2(100, 0))
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == 20)
	assert(defender["stance_leash"] == ECON.DEFENSIVE_CHASE_RADIUS)
	frame = _stance_frame_at(frame, 20, Vector2(300, 0))
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == 20)
	frame = _stance_frame_at(frame, 20, Vector2(ECON.DEFENSIVE_CHASE_RADIUS + ECON._stance_weapon_range(defender) + 100.0, 0))
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == -1)
	assert(defender.has("stance_anchor"))
	ECON._clear_stance(defender)
	defender["aggressive_auto"] = true
	frame = _stance_frame_at(frame, 20, Vector2(5000, 0))
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == 20)
	ECON._clear_stance(defender)
	frame = _stance_frame_at(frame, 20, Vector2(9000, 0))
	assert(ECON._stance_select_target(state, frame, defender, Vector2.ZERO, 1, true, false) == -1)

func _stance_frame_at(previous: RefCounted, target: int, point: Vector2) -> RefCounted:
	var frame = preload("res://scripts/combat_frame.gd").new()
	frame.by_id = previous.by_id
	frame.team_by_id = previous.team_by_id
	frame.positions = previous.positions.duplicate()
	frame.positions[target] = point
	return frame

func _test_guard_ring_slots() -> void:
	var target: Dictionary = {"id": 100, "heading": Vector2.RIGHT}
	var ships: Array = []
	for id in [4, 2, 1, 3]:
		ships.append({"id": id, "unit_order": {"kind": "follow", "target": 100, "guard": true}})
	var center := Vector2(300, 400)
	var refs: Dictionary = {100: {"entity": target, "position": center}}
	var slots: Dictionary = ECON._guard_formation_slots({"ships": ships}, refs)
	assert(slots.size() == 4)
	for id in slots:
		assert(is_equal_approx((slots[id]["point"] as Vector2).distance_to(center), ECON.FOLLOW_DISTANCE))
		assert(slots[id]["heading"] == Vector2.RIGHT)
	assert((slots[1]["point"] as Vector2).is_equal_approx(center - Vector2.RIGHT * ECON.FOLLOW_DISTANCE))
	assert((slots[3]["point"] as Vector2).is_equal_approx(center + Vector2.RIGHT * ECON.FOLLOW_DISTANCE))
	assert(ECON.guard_ring_radius(20) > ECON.FOLLOW_DISTANCE)

func _test_locomotion_foundation() -> void:
	var L = preload("res://scripts/locomotion.gd")
	var stats: Dictionary = L.profile(1, 100.0)
	assert(stats["reverse"] == 50.0 and stats["strafe"] == 60.0)
	assert(stats["acceleration"] == 200.0 and stats["braking"] == 300.0)
	assert(is_equal_approx(stats["turn_speed"], PI))
	assert(L.facing(Vector2.UP, Vector2.LEFT, Vector2.RIGHT) == Vector2.RIGHT)
	var craft: Dictionary = {"position": Vector2(0, 10), "heading": Vector2.RIGHT}
	ECON._sample_locomotion(craft, Vector2.ZERO, Vector2.UP, 0.5)
	assert(craft["motion_velocity"] == Vector2(0, 20))
	assert(craft["heading"] == Vector2.RIGHT)
	assert(is_equal_approx(craft["motion_angular_velocity"], PI))
	ECON._sample_locomotion(craft, craft["position"], craft["heading"], 0.5)
	assert(not craft.has("motion_velocity") and not craft.has("motion_angular_velocity"))
	assert(is_equal_approx(L.stopping_distance(100.0, 200.0), 25.0))
	assert(is_equal_approx(L.safe_approach_speed(25.0, 200.0, 200.0), 100.0))
	var limited: Vector2 = L.directional_limit(Vector2(100, 60), Vector2.RIGHT, 100.0, 50.0, 60.0)
	assert(is_equal_approx(Vector2(limited.x / 100.0, limited.y / 60.0).length(), 1.0))
	assert(L.linear_step(Vector2.ZERO, Vector2(100, 0), 200.0, 300.0, 0.1) == Vector2(20, 0))
	assert(L.linear_step(Vector2(100, 0), Vector2.ZERO, 200.0, 300.0, 0.1) == Vector2(70, 0))
	var turn: Vector2 = L.angular_step(0.0, 0.0, PI * 0.5, PI, TAU, 0.1)
	assert(turn.x > 0.0 and turn.y <= TAU * 0.1 + ECON.EPS)

func _test_weapon_arcs() -> void:
	assert(ECON.preferred_engagement_range("destroyer") == ECON.LASER_RANGE)
	assert(ECON.preferred_engagement_range("railgun_ship") == ECON.RAILGUN_RANGE)
	assert(ECON.preferred_engagement_range("ship") == 0.0)
	var blaster: Dictionary = ECON.weapon_mounts("scout")[0]
	assert(ECON.mount_can_fire(blaster, Vector2.RIGHT, Vector2(100, 0)))
	assert(not ECON.mount_can_fire(blaster, Vector2.RIGHT, Vector2(-100, 0)))
	assert(not ECON.mount_can_fire(blaster, Vector2.RIGHT, Vector2(ECON.BLASTER_RANGE + 10.0, 0)))
	assert(ECON._best_weapon_heading("scout", Vector2.LEFT, Vector2(100, 0)).dot(Vector2.RIGHT) > 0.99)
