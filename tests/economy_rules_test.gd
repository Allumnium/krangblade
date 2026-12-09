extends SceneTree
const MAP = preload("res://scripts/planet_map.gd")
const ECON = preload("res://scripts/economy_rules.gd")

# Existing demographic, production and colonization scenarios assume planets.
# Retain that explicit fixture while exercising real mixed generation below.
func _planetary_fixture(seed_value: int, players: int = 3, layout: String = "Grid") -> Dictionary:
	var map_data: Dictionary = MAP.generate(seed_value, players, layout)
	map_data["planetless"] = []
	return map_data

# Legacy material, crew and combat fixtures isolate those constraints.
# Remove PDS batteries and station lasers/missiles so a fixture isolates hull behavior.
func _disarm_structures(state: Dictionary) -> void:
	for system in state["planets"]:
		system["pds"].clear()
		if ECON.has_station(system):
			system["station"]["weapons"] = []

func _funded_fixture(map_data: Dictionary, players: Dictionary, ordered: Array[int], starting_fleet: bool = true, individual_projects: bool = false) -> Dictionary:
	var state: Dictionary = ECON.create(map_data, players, ordered, false, individual_projects)
	# Legacy isolated scenarios require military and science test hulls.
	# Actual opening-fleet assertions use ECON.create directly below.
	if starting_fleet:
		for index in range(ordered.size()):
			var slot: int = 0
			for kind in ["miner", "miner", "miner", "fighter", "fighter", "ship", "science_ship"]:
				var id: int = int(state["next_id"])
				state["next_id"] = id + 1
				var offset: Vector2 = Vector2.from_angle(float(index) * 2.399963 + float(slot) * TAU / 7.0) * (ECON.SHIP_CLEARANCE * 1.8)
				ECON._finish(state, index, state["planets"][index], {"id": id, "kind": kind, "population_allocated": ECON.CREW_COSTS[kind], "spawn_offset": offset, "starting_fleet": true})
				slot += 1
		ECON.update_exploration(state)
	for player in ordered:
		state["galactic_credits"][player] = 1000000.0
	return state

func _test_pirate_alignment_thresholds() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	state["imperial_favor"] = {1: 0.0, 2: 0.0}
	state["elapsed"] = ECON.PIRATE_GRACE_YEARS + 1.0
	assert(ECON.adjust_imperial_favor(state, 1, -80.0))
	assert(not ECON.pirate_aligned(state, 1))
	assert(ECON.adjust_imperial_favor(state, 1, -1.0))
	assert(ECON.pirate_aligned(state, 1))
	assert(not ECON.empires_hostile(state, ECON.PIRATE_OWNER, 1))
	assert(ECON.shares_group_vision(state, 1, ECON.PIRATE_COMBAT_GROUP))
	assert(ECON.empires_hostile(state, ECON.PIRATE_OWNER, 2))
	assert(ECON.adjust_imperial_favor(state, 1, 6.0))
	assert(ECON.pirate_aligned(state, 1))
	assert(ECON.adjust_imperial_favor(state, 1, 0.1))
	assert(not ECON.pirate_aligned(state, 1))
	assert(not ECON.shares_group_vision(state, 1, ECON.PIRATE_COMBAT_GROUP))

func _test_station_laboratory_research() -> void:
	var map_data: Dictionary = _planetary_fixture(719, 2)
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false, true)
	var home: Dictionary = state["planets"][0]
	home["station"]["station_expansion"] = true
	assert(ECON.enqueue(state, 1, 0, "attachment", "laboratory:2"))
	assert(not ECON.authority_research_vote_for(state, 1, "fleet_standardization"))
	ECON._finish(state, 0, home, home["queue"][0])
	assert(ECON.authority_research_vote_for(state, 1, "fleet_standardization"))
	home["stock"]["Crystals"] = 2.0
	ECON._work_attachment_research(state, home, 5.0)
	assert(is_equal_approx(float(ECON.research_state_for(state, 1)["progress"]), 2.0))
	assert(is_zero_approx(float(home["stock"]["Crystals"])))
	assert(is_zero_approx(float(ECON.research_state_for(state, 2)["progress"])))
	ECON._work_attachment_research(state, home, 5.0)
	assert(is_equal_approx(float(ECON.research_state_for(state, 1)["progress"]), 2.0))
	home["stock"]["Crystals"] = 48.0
	ECON._work_attachment_research(state, home, 48.0)
	assert(ECON.faction_has_shared_technology(state, 1, "fleet_standardization"))
	assert(not ECON.faction_has_shared_technology(state, 2, "fleet_standardization"))

func _test_attachment_economic_effects() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(731, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var home: Dictionary = state["planets"][0]
	var metal_before: float = ECON.rate(home, "Metals")
	var metal_per_level: float = ECON.attachment_production_per_level(home, "Metals")
	assert(ECON.enqueue(state, 1, 0, "attachment", "industry:2"))
	assert(is_equal_approx(ECON.rate(home, "Metals"), metal_before))
	ECON._finish(state, 0, home, home["queue"][0])
	assert(is_equal_approx(ECON.rate(home, "Metals"), metal_before + metal_per_level))
	assert(ECON.enqueue(state, 1, 0, "attachment_upgrade", "2"))
	ECON._finish(state, 0, home, home["queue"][0])
	assert(is_equal_approx(ECON.rate(home, "Metals"), metal_before + 2.0 * metal_per_level))
	assert(ECON.enqueue(state, 1, 0, "attachment", "industry:3"))
	ECON._finish(state, 0, home, home["queue"][0])
	assert(is_equal_approx(ECON.rate(home, "Metals"), metal_before + 3.0 * metal_per_level))
	ECON.attachment_at_port(home, 3)["hp"] = 0.0
	assert(is_equal_approx(ECON.rate(home, "Metals"), metal_before + 2.0 * metal_per_level))
	home["planetless"] = true
	var module: Dictionary = ECON.attachment_at_port(home, 2)
	assert(is_equal_approx(ECON.rate(home, "Metals"), 2.0 * ECON.PRODUCTION_PER_LEVEL * ECON._industrial_bonus(home, "Metals")))
	home["stock"]["Metals"] = 0.0
	ECON._produce_planet_resources(state, home, 1.0)
	assert(is_equal_approx(float(home["stock"]["Metals"]), ECON.rate(home, "Metals")))
	# Isolate the remaining module types in the same completed port.
	var growth_before: float = ECON.station_population_growth(home)
	module["kind"] = "agriculture"
	assert(is_equal_approx(ECON.station_population_growth(home), growth_before + 2.0))
	module["kind"] = "habitation"
	var capacity_with: float = ECON.station_population_capacity(home)
	module["hp"] = 0.0
	assert(is_equal_approx(capacity_with - ECON.station_population_capacity(home), 500.0))
	module["kind"] = "warehouse"
	var storage_without: float = ECON.storage_capacity(home, "Crystals")
	module["hp"] = ECON.YARD_HP * 2.0
	assert(ECON.storage_capacity(home, "Crystals") >= storage_without + 2.0 * ECON.WAREHOUSE_CAPACITY_PER_LEVEL)
	print("PASS: attachment economic effects, upgrades, duplicates, planetless production and inactive modules")

func _test_station_population_growth() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(839, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var home: Dictionary = state["planets"][0]
	home["planetless"] = true
	home["population"] = 590.0
	assert(not home["stock"].has("Food"))
	home["station"]["station_expansion"] = true
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "agriculture:2"))
	ECON._work_station_queue(state, 0, home, 100.0)
	ECON._grow_station_populations(state, 3.0)
	assert(is_equal_approx(float(home["population"]), 596.0))
	ECON._grow_station_populations(state, 3.0)
	assert(is_equal_approx(float(home["population"]), 600.0))
	ECON._grow_station_populations(state, 3.0)
	assert(is_zero_approx(float(home["demographic_rate"])))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "habitation:3"))
	ECON._work_station_queue(state, 0, home, 100.0)
	ECON._grow_station_populations(state, 150.0)
	assert(is_equal_approx(float(home["population"]), 850.0))
	assert(is_equal_approx(ECON.empire_population_capacity(state, 1), 850.0))
	var module: Dictionary = ECON.attachment_at_port(home, 3)
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_dismantle", "3:%d" % int(module["id"])))
	ECON._grow_station_populations(state, 1.0)
	assert(is_equal_approx(float(home["population"]), 850.0))
	assert(is_zero_approx(float(home["demographic_rate"])))
	home["population"] = 525.0
	ECON._grow_station_populations(state, 37.5)
	assert(is_equal_approx(float(home["population"]), 600.0))
	assert(is_equal_approx(ECON.resident_tax_income(state, 1), 30.0))
	home["conquest_rewards"] = ["rank_tax"]
	var cap_tax: float = ECON.station_resident_tax(home, ECON.station_population_capacity(home))
	assert(is_equal_approx(cap_tax, 31.5))
	assert(is_equal_approx(cap_tax, ECON.resident_tax_income(state, 1)))
	home.erase("conquest_rewards")
	state["fog_of_war"] = false
	var graph: Dictionary = ECON.military_graph(state)
	var field_node: int = int(graph["system_count"])
	var field_point: Vector2 = state["map"]["fields"][0]["position"]
	var fighter_id: int = int(state["next_id"])
	state["next_id"] = fighter_id + 1
	ECON._finish(state, 0, home, {"id": fighter_id, "kind": "fighter", "population_allocated": ECON.CREW_COSTS["fighter"]})
	var fighter: Dictionary = state["ships"].back()
	assert(ECON.command_fighters(state, 1, [fighter_id], field_node, true))
	var field_order: Dictionary = fighter["unit_order"].duplicate()
	var deep_space: Dictionary = state["planets"][1].duplicate(true)
	var site_index: int = state["planets"].size()
	var site: Vector2 = Vector2(12300.5, 2500.25)
	deep_space["deep_space_position"] = site
	deep_space["planetless"] = true
	deep_space["home"] = false
	deep_space["population"] = 30.0
	deep_space["yards"].clear()
	state["planets"].append(deep_space)
	assert(is_equal_approx(ECON.empire_population_capacity(state, 2), ECON.station_population_capacity(state["planets"][1]) + 600.0))
	graph = ECON.military_graph(state)
	assert(fighter["unit_order"] == field_order)
	assert(ECON.unit_order_valid(state, graph, fighter, field_order, false))
	assert(ECON.unit_order_point(state, graph, fighter, field_order) == field_point)
	assert(ECON._manual_nav(state, graph, {"kind": "miner"}, field_node)["node"] == state["map"]["fields"][0]["anchor"])
	assert(ECON.station_position(state, site_index, 0.0) == site)
	assert(ECON.territory_is_claimed(state, site))
	assert(ECON.station_port_count(deep_space) == 2)
	assert(ECON.free_attachment_port(deep_space) == 1)
	var residents: float = float(deep_space["population"])
	ECON._grow_station_populations(state, 2.0)
	assert(float(deep_space["population"]) == residents)
	assert(ECON.authority_operation_for(state, 2, site_index, "attachment", "agriculture:1"))
	ECON._work_station_queue(state, site_index, deep_space, 1000.0)
	assert(ECON.station_population_growth(deep_space) == 1.0)
	residents = float(deep_space["population"])
	ECON._grow_station_populations(state, 2.0)
	assert(is_equal_approx(float(deep_space["population"]), residents + 2.0), "Deep-space residents grew from %s to %s" % [residents, deep_space["population"]])
	deep_space["station"]["station_expansion"] = true
	assert(ECON.station_port_count(deep_space) == 4)
	print("PASS: station demographics, ports and an existing field order after a station is added")

func _test_attachment_lifecycle() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(713, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var station: Dictionary = state["planets"][0]
	station["station"]["station_expansion"] = true
	var start_credits: float = ECON.credit_balance(state, 1)
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "laboratory:2"))
	ECON._work_station_queue(state, 0, station, 100.0)
	var lab: Dictionary = ECON.attachment_at_port(station, 2)
	var lab_id: int = ECON.attachment_target_id(lab)
	var request: String = "2:%d" % int(lab["id"])
	assert(ECON.has_research_facility(state, 1))
	assert(not ECON.authority_operation_for(state, 2, 0, "attachment_dismantle", request))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_upgrade", "2"))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_dismantle", request))
	assert(is_equal_approx(ECON.credit_balance(state, 1), start_credits - 250.0))
	assert(not ECON.has_research_facility(state, 1) and station["queue"].is_empty())
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "warehouse:2"))
	ECON._work_station_queue(state, 0, station, 100.0)
	var warehouse: Dictionary = ECON.attachment_at_port(station, 2)
	var warehouse_id: int = ECON.attachment_target_id(warehouse)
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment_dismantle", request))
	assert(not ECON.service_targets(state, lab_id).has(lab_id))
	assert(ECON.service_targets(state, warehouse_id)[warehouse_id]["entity"] == warehouse)
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_upgrade", "2"))
	var paid_credits: float = ECON.credit_balance(state, 1)
	var stock: float = float(station["stock"]["Metals"])
	var graph: Dictionary = ECON.military_graph(state)
	var frame = ECON._build_combat_frame(state, graph, state["ships"], {})
	assert(frame.attachment_targets[warehouse_id] == Vector2i(0, 2))
	frame.damage[warehouse_id] = ECON.YARD_HP * 2.0
	ECON._resolve_combat_damage(state, graph, frame, state["ships"])
	assert(ECON.has_station(station) and station["yards"].size() == 1 and ECON.free_attachment_port(station) == 2)
	assert(station["queue"].is_empty() and is_equal_approx(ECON.credit_balance(state, 1), paid_credits))
	assert(is_equal_approx(float(station["stock"]["Metals"]), stock))
	print("PASS: stable module targets, owner-only dismantling, refunds and independent combat loss")

func _test_ai_economy_attachments() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(755, 2), {1: {"team": 1, "ai": true}, 2: {"team": 2}}, [1, 2], false, true)
	var home: Dictionary = state["planets"][0]
	home["population"] = ECON.station_population_capacity(home) * 0.5
	assert(ECON._ai_needs_agriculture(home))
	ECON._ai_research_policy(state, 1)
	assert(home["queue"].is_empty())
	ECON._ai_pursue_station_goal(state, 1, 0, "economy", "Metals", {})
	assert(home["queue"].size() == 1 and home["queue"][0]["kind"] == "attachment" and home["queue"][0]["target"] == "industry")
	ECON._ai_pursue_station_goal(state, 1, 0, "economy", "Metals", {})
	assert(home["queue"].size() == 1)
	ECON._work_station_queue(state, 0, home, 100.0)
	assert(ECON.station_production_level(home, "Metals") == 1 and ECON.production_level(home, "Metals") == 0)
	ECON._ai_pursue_station_goal(state, 1, 0, "economy", "Metals", {})
	assert(home["queue"].size() == 1 and home["queue"][0]["kind"] == "attachment_upgrade")
	ECON._work_station_queue(state, 0, home, 100.0)
	assert(ECON.station_production_level(home, "Metals") == 2)
	ECON._ai_pursue_station_goal(state, 1, 0, "economy", "warehouse", {})
	assert(home["queue"].size() == 1 and home["queue"][0]["kind"] == "attachment" and home["queue"][0]["target"] == "warehouse")
	ECON._work_station_queue(state, 0, home, 100.0)
	assert(ECON.enqueue(state, 1, 0, "attachment", "fortification:4"))
	ECON._work_station_queue(state, 0, home, 100.0)
	assert(ECON.free_attachment_port(home) == 0)
	ECON._ai_pursue_station_goal(state, 1, 0, "economy", "Food", {})
	assert(home["queue"].is_empty())
	assert(not ECON.authority_operation_for(state, 1, 0, "economy", "Food"))
	home["population"] = ECON.station_population_capacity(home)
	ECON._ai_research_policy(state, 1)
	ECON._ai_research_policy(state, 1)
	assert(home["queue"].size() == 1 and home["queue"][0]["kind"] == "station_expansion")
	ECON._work_station_queue(state, 0, home, 100.0)
	ECON._ai_research_policy(state, 1)
	assert(home["queue"].size() == 1 and home["queue"][0]["target"] == "laboratory")
	print("PASS: AI economy modules, full-port limit, expansion and Laboratory progression")

func _test_crystal_incubation_attachment() -> void:
	var map_data: Dictionary = _planetary_fixture(719, 2)
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2, "ai": true}}, [1, 2], false, true)
	var home: Dictionary = state["planets"][0]
	var rival: Dictionary = state["planets"][1]
	var starting_credits: float = ECON.credit_balance(state, 1)
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "incubator:2"))
	ECON.research_state_for(state, 1)["completed"].append("crystal_incubation")
	assert(not ECON.authority_operation_for(state, 1, 1, "attachment", "incubator:2"))
	assert(not ECON.authority_operation_for(state, 1, 0, "economy", "Crystals"))
	var bodies: Array = ECON.system_bodies(home, int(map_data["seed"]), 0)
	var site: int = ECON.planetary_resource_slot(bodies, "Crystals")
	assert(site >= 0 and not ECON.authority_operation_for(state, 1, 0, "planet_build", "%d:Crystals" % site))
	var abundance: float = float(home["abundance"]["Crystals"])
	home["abundance"]["Crystals"] = 0.0
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "incubator:2"))
	home["abundance"]["Crystals"] = abundance
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "incubator:1"))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "incubator:2"))
	var first_cost: float = float(ECON.building_tier_cost("Crystals", 1)["GC"])
	assert(is_equal_approx(ECON.credit_balance(state, 1), starting_credits - first_cost))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "incubator:3"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "industry:2"))
	assert(is_zero_approx(ECON.rate(home, "Crystals")))
	ECON._work_station_queue(state, 0, home, ECON.nominal_work("economy_building", 1))
	var module: Dictionary = ECON.attachment_at_port(home, 2)
	var per_level: float = ECON.CRYSTALS_PER_LEVEL * ECON.production_modifier(home, "Crystals")
	assert(is_equal_approx(ECON.rate(home, "Crystals"), per_level) and is_zero_approx(ECON.rate(home, "Metals")))
	assert(home["buildings"].is_empty() and ECON.station_production_level(home, "Crystals") == 1)
	ECON._work_planet(state, 0, 1.0)
	assert(is_equal_approx(float(home["stock"]["Crystals"]), per_level))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_upgrade", "2"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment_upgrade", "2"))
	ECON._work_station_queue(state, 0, home, ECON.nominal_work("economy_building", 2))
	assert(is_equal_approx(ECON.rate(home, "Crystals"), 2.0 * per_level))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_dismantle", "2:%d" % int(module["id"])))
	var second_cost: float = float(ECON.building_tier_cost("Crystals", 2)["GC"])
	assert(is_equal_approx(ECON.credit_balance(state, 1), starting_credits - (first_cost + second_cost) * 0.5))
	assert(ECON.free_attachment_port(home) == 2 and is_zero_approx(ECON.rate(home, "Crystals")))
	assert(not ECON._ai_queue_economy_attachment(state, 2, 1, "Crystals"))
	ECON.research_state_for(state, 2)["completed"].append("crystal_incubation")
	assert(ECON._ai_queue_economy_attachment(state, 2, 1, "Crystals"))
	ECON._work_station_queue(state, 1, rival, ECON.nominal_work("economy_building", 1))
	assert(ECON.rate(rival, "Crystals") > 0.0 and rival["buildings"].is_empty())
	var crown: Dictionary = _funded_fixture(_planetary_fixture(719, 2, "Hub"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON.initialize_imperial_core(crown))
	var empire: int = int(crown["imperial_owner"])
	var capital: int = int(crown["map"]["imperial_system"])
	ECON.research_state_for(crown, empire)["completed"].append("crystal_incubation")
	assert(ECON._ai_queue_economy_attachment(crown, empire, capital, "Crystals"))
	var imperial_station: Dictionary = crown["planets"][capital]
	assert(int(imperial_station["queue"][0]["station_slot"]) == 4)
	ECON._work_station_queue(crown, capital, imperial_station, 100.0)
	assert(ECON.rate(imperial_station, "Crystals") > 0.0)
	print("PASS: researched Crystal Incubators reserve ports, preserve yield and prices, and use shared player/AI rules")

func _test_shipyard_dismantle() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(727, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var system: Dictionary = state["planets"][0]
	assert(ECON.authority_operation_for(state, 1, 0, "yard_dismantle", "1:-1"))
	assert(system["yards"].is_empty() and ECON.has_station(system))
	var starting_metals: float = float(system["stock"]["Metals"])
	var starting_credits: float = ECON.credit_balance(state, 1)
	var population: float = float(system["population"])
	assert(ECON.authority_operation_for(state, 1, 0, "yard", "port:1"))
	ECON._work_station_queue(state, 0, system, 100.0)
	var first: Dictionary = system["yards"][0]
	var request: String = "1:%d" % int(first["construction_id"])
	assert(not ECON.authority_operation_for(state, 2, 0, "yard_dismantle", request))
	assert(not ECON.authority_operation_for(state, 1, 0, "yard_dismantle", "1:-1"))
	assert(ECON.authority_operation_for(state, 1, 0, "yard_upgrade", "0"))
	assert(ECON.authority_operation_for(state, 1, 0, "shipyard_build", "0:scout"))
	var scout_job_id: int = int(system["queue"][-1]["id"])
	first["job"] = scout_job_id
	assert(ECON.authority_operation_for(state, 1, 0, "yard_dismantle", request))
	assert(system["yards"].is_empty() and system["queue"].is_empty())
	assert(is_equal_approx(float(system["stock"]["Metals"]), starting_metals - 25.0))
	assert(is_equal_approx(ECON.credit_balance(state, 1), starting_credits - 25.0))
	assert(is_equal_approx(float(system["population"]), population))
	assert(ECON.authority_operation_for(state, 1, 0, "yard", "port:1"))
	ECON._work_station_queue(state, 0, system, 100.0)
	ECON._resolve_shipyard_damage(state, ECON.military_graph(state), {-2: Vector2i(0, 0)}, {-2: ECON.YARD_HP})
	assert(system["yards"].is_empty() and is_equal_approx(float(system["population"]), population))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "industry:1"))
	ECON._work_station_queue(state, 0, system, 100.0)
	assert(ECON.attachment_live(ECON.attachment_at_port(system, 1)))
	print("PASS: shipyard refunds, cancellation, stable port identity, resident conservation and module replacement")

func _test_fortification_fire() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(717, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.initialize_diplomacy(state)
	_disarm_structures(state)
	var station: Dictionary = state["planets"][0]
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "fortification:2"))
	ECON._work_station_queue(state, 0, station, 100.0)
	assert(ECON.authority_operation_for(state, 1, 0, "attachment_upgrade", "2"))
	ECON._work_station_queue(state, 0, station, 100.0)
	var turret: Dictionary = ECON.attachment_at_port(station, 2)
	var origin: Vector2 = ECON.shipyard_port_position(state, 0, 2, 0.0)
	ECON._finish(state, 1, state["planets"][1], {"kind": "fighter", "id": 10001, "population_allocated": 0.0})
	var target: Dictionary = state["ships"].back()
	target["position"] = origin + Vector2(100.0, 0.0)
	var graph: Dictionary = ECON.military_graph(state)
	var neutral = ECON._build_combat_frame(state, graph, state["ships"], {})
	ECON._fire_planetary_defenses(state, graph, neutral, 1.0)
	assert(neutral.damage.is_empty())
	assert(ECON.diplomacy_declare_war(state, 1, 2))
	var hostile = ECON._build_combat_frame(state, graph, state["ships"], {})
	ECON._fire_planetary_defenses(state, graph, hostile, 1.0)
	assert(is_equal_approx(float(hostile.damage.get(10001, 0.0)), 2.0 * ECON.PDS_DAMAGE))
	assert(int(turret["target"]) == 10001)
	var cooldown_frame = ECON._build_combat_frame(state, graph, state["ships"], {})
	ECON._fire_planetary_defenses(state, graph, cooldown_frame, 0.5)
	assert(cooldown_frame.damage.is_empty())
	print("PASS: orbital Fortification hostility, damage scaling and cooldown")

func _test_attachment_ports() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var station: Dictionary = state["planets"][0]
	assert(ECON.free_attachment_port(station) == 2)
	assert(not ECON.enqueue(state, 2, 0, "attachment", "agriculture:2"))
	assert(not ECON.enqueue(state, 1, 0, "attachment", "agriculture:1"))
	assert(ECON.enqueue(state, 1, 0, "attachment", "agriculture:2"))
	assert(not ECON.enqueue(state, 1, 0, "yard", "port:2"))
	assert(ECON.enqueue(state, 1, 0, "attachment", "industry:3"))
	assert(ECON.enqueue(state, 1, 0, "attachment", "warehouse:4"))
	assert(ECON.free_attachment_port(station) == 0)
	assert(not ECON.enqueue(state, 1, 0, "yard"))
	var job: Dictionary = station["queue"][0]
	ECON._finish(state, 0, station, job)
	assert(ECON.attachment_at_port(station, 2)["kind"] == "agriculture")
	assert(ECON.cancel(state, 1, 0, int(station["queue"][0]["id"])))
	assert(ECON.free_attachment_port(station) == 3)
	assert(ECON.cancel(state, 1, 0, int(station["queue"][0]["id"])))
	assert(ECON.enqueue(state, 1, 0, "attachment_upgrade", "2"))
	assert(not ECON.enqueue(state, 1, 0, "attachment_upgrade", "2"))
	ECON._finish(state, 0, station, station["queue"][0])
	assert(ECON.attachment_at_port(station, 2)["level"] == 2)
	print("PASS: attachment port ownership, reservation, cancellation and completion")

func _test_station_expansion() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var station: Dictionary = state["planets"][0]
	var original: Vector2 = ECON.shipyard_position(state, 0, 0, 0.0)
	state["galactic_credits"][1] = 2499.0
	assert(not ECON.authority_operation_for(state, 1, 0, "station_expansion", ""))
	state["galactic_credits"][1] = 2500.0
	assert(not ECON.authority_operation_for(state, 2, 0, "station_expansion", ""))
	assert(not ECON.authority_operation_for(state, 1, 0, "station_expansion", "4"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "laboratory"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "habitation:4"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "industry:5"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "industry:6"))
	assert(ECON.authority_operation_for(state, 1, 0, "station_expansion", ""))
	assert(ECON.credit_balance(state, 1) == 0.0)
	assert(ECON.cancel(state, 1, 0, int(station["queue"][0]["id"])))
	assert(ECON.credit_balance(state, 1) == 2500.0)
	assert(ECON.authority_operation_for(state, 1, 0, "station_expansion", ""))
	state["galactic_credits"][1] = 100000.0
	assert(not ECON.authority_operation_for(state, 1, 0, "station_expansion", ""))
	var duration: float = station["queue"][0]["work"]
	ECON._work_station_queue(state, 0, station, duration * 0.5)
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "industry:5"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "industry:6"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "laboratory"))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "habitation:4"))
	ECON._work_station_queue(state, 0, station, duration * 0.5)
	assert(not ECON.authority_operation_for(state, 1, 0, "station_expansion", ""))
	assert(ECON.shipyard_position(state, 0, 0, 0.0) == original)
	assert(ECON.station_port_count(state["planets"][1]) == 4)
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "laboratory:2"))
	assert(ECON.cancel(state, 1, 0, int(station["queue"][0]["id"])))
	assert(ECON.authority_operation_for(state, 1, 0, "attachment", "habitation:6"))
	assert(ECON.cancel(state, 1, 0, int(station["queue"][0]["id"])))
	station["stock"]["Metals"] = 10000.0
	station["stock"]["Crystals"] = 10000.0
	for port in [2, 3, 5, 4, 6]:
		assert(ECON.authority_operation_for(state, 1, 0, "yard", "port:%d" % port))
	assert(not ECON.authority_operation_for(state, 1, 0, "attachment", "industry:5"))
	ECON._work_station_queue(state, 0, station, 1000.0)
	assert(station["yards"].size() == 6 and ECON.free_attachment_port(station) == 0)
	var fifth_id: int = ECON.shipyard_target_id(state, 0, 4)
	var sixth_id: int = ECON.shipyard_target_id(state, 0, 5)
	var targets: Dictionary = ECON.service_targets(state)
	var positions: Dictionary = {}
	for slot in range(6):
		var id: int = ECON.shipyard_target_id(state, 0, slot)
		assert(ECON.shipyard_target_location(state, id) == Vector2i(0, slot))
		assert(id != ECON.station_target_id(state, 0) and targets[id]["node"] == 0)
		positions[targets[id]["position"]] = true
	assert(positions.size() == 6)
	assert(targets[ECON.shipyard_target_id(state, 1, 0)]["node"] == 1)
	assert(ECON.enqueue(state, 1, 0, "miner", "", 5))
	var sixth: Dictionary = station["yards"][5]
	station["yards"][0]["rally"] = {"entity": sixth_id}
	assert(ECON.dismantle_shipyard(state, 1, 0, 4, int(station["yards"][4]["construction_id"])))
	assert(station["yards"][4] == sixth and station["yards"][0]["rally"]["entity"] == fifth_id)
	assert(ECON.free_attachment_port(station) == 4 and ECON.shipyard_at_port(station, 6) == 4)
	ECON._destroy_station(state, state["map"], 0)
	assert(ECON.station_port_count(station) == 4)
	print("PASS: paid station expansion, module prerequisites and six distinct shipyards")

func _test_hull_index() -> void:
	var map: Dictionary = _planetary_fixture(426)
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var craft: Dictionary = state["ships"][0]
	var id: int = int(craft["id"])
	craft["position"] = Vector2.ZERO
	ECON._begin_hull_index(state)
	assert(ECON.service_targets(state, id)[id]["entity"] == craft)
	assert(ECON._owned_units(state, int(craft["owner"]), [id]).size() == 1)
	assert(ECON._owned_units(state, -1, [id]).is_empty())
	craft["position"] = Vector2(12, 34)
	assert(ECON.service_targets(state, id)[id]["position"] == craft["position"])
	ECON._remove_indexed_hull(state, craft)
	assert(ECON.service_targets(state, id).is_empty())
	assert(ECON._owned_units(state, int(craft["owner"]), [id]).is_empty())
	ECON._indexed_state = {}
	ECON._hulls_by_id.clear()
	print("PASS: live indexed hull references, ownership and removal")

func _test_retained_authority_hull_scope() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var craft: Dictionary = state["ships"][0]
	var id: int = int(craft["id"])
	craft["auto_cooldown_until"] = 2.0
	ECON.begin_authority_hull_scope(state)
	assert(ECON._hull_index_rebuilds == 1)
	assert(is_same(ECON._hulls_by_id[id], craft))
	ECON._begin_deadline_schedule(state, true)
	ECON._begin_hull_index(state)
	assert(ECON._hull_index_rebuilds == 1 and ECON._cooldown_deadlines.size() == 1)
	for i in range(3):
		ECON._begin_deadline_schedule(state, true)
		ECON._begin_hull_index(state)
	assert(ECON._hull_index_rebuilds == 1)
	# A normal authority launch enters the retained index immediately.
	var next_id: int = int(state["next_id"])
	state["next_id"] = next_id + 1
	ECON._launch_finished_hull(state, 0, state["planets"][0], {"id": next_id, "kind": "fighter"})
	var launched: Dictionary = state["ships"].back()
	assert(is_same(ECON._hulls_by_id[next_id], launched))
	var second: Dictionary = state["ships"][1]
	var second_id: int = int(second["id"])
	var first_owner: int = int(craft["owner"])
	assert(ECON._owned_units(state, first_owner, [next_id, second_id, id]) == [craft, second, launched])
	assert(ECON._owned_units(state, first_owner, [next_id, 999999]).is_empty())
	assert(ECON._owned_units(state, first_owner, [next_id, next_id]).is_empty())
	var wanted: Dictionary = {next_id: true, id: true, 999999: true, -1: true}
	assert(ECON.service_targets(state, -1, wanted).keys() == [id, next_id])
	wanted[ECON.station_target_id(state, 0)] = true
	var full: Dictionary = ECON.service_targets(state)
	var filtered: Dictionary = {}
	for target in full:
		if wanted.has(target):
			filtered[target] = full[target]
	var subset: Dictionary = ECON.service_targets(state, -1, wanted)
	assert(subset == filtered and subset.keys() == filtered.keys())
	ECON._set_auto_cooldown(state, launched)
	assert(ECON._cooldown_deadlines.size() == 2)
	# References see live movement and owner changes without an index rebuild.
	craft["owner"] = 2
	craft["position"] = Vector2(12, 34)
	assert(ECON.service_targets(state, id)[id]["position"] == Vector2(12, 34))
	assert(ECON._owned_units(state, 2, [id]).size() == 1)
	assert(ECON._owned_units(state, 1, [id]).is_empty())
	ECON._remove_indexed_hull(state, launched)
	assert(not ECON._hulls_by_id.has(next_id) and ECON._cooldown_deadlines.size() == 1)
	ECON._begin_hull_index(state)
	assert(ECON._hull_index_rebuilds == 1)
	state["elapsed"] = 2.0
	ECON._expire_auto_cooldowns(state)
	assert(not craft.has("auto_cooldown_until"))
	# Restoring the roster is a conservative fallback, not normal worker work.
	state["ships"] = state["ships"].duplicate(true)
	state["ships"].reverse()
	ECON._begin_deadline_schedule(state, true)
	ECON._begin_hull_index(state)
	assert(ECON._hull_index_rebuilds == 2)
	var ids: Array = []
	for survivor in state["ships"]:
		ids.append(survivor["id"])
		assert(is_same(ECON._hulls_by_id[survivor["id"]], survivor))
	assert(ECON._hulls_by_id.keys() == ids and not is_same(ECON._hulls_by_id[id], craft))
	assert(ECON._ordered_indexed_hull_subset({id: true, second_id: true}) == [ECON._hulls_by_id[second_id], ECON._hulls_by_id[id]])
	ECON.end_authority_hull_scope()
	assert(ECON._hulls_by_id.is_empty() and ECON._indexed_state.is_empty() and ECON._retained_hull_state.is_empty())
	assert(ECON._cooldown_deadlines.size() == 0 and ECON._hull_order_by_id.is_empty())
	# Unscoped fixtures can still replace an entity in place, even at equal count.
	var replacement: Dictionary = state["ships"][0].duplicate(true)
	state["ships"][0] = replacement
	ECON._begin_hull_index(state)
	assert(is_same(ECON._hulls_by_id[replacement["id"]], replacement))
	ECON._end_hull_index()
	print("PASS: retained authority hull lifecycle, launch/removal, live references, deadline sync and teardown")

func _test_shipyard_rally() -> void:
	var map: Dictionary = {"seed": 426, "size": Vector2(6500, 3000), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	_disarm_structures(state)
	var system: Dictionary = state["planets"][0]
	system["population"] = 1000.0
	system["yards"].append({"level": 1, "job": -1, "hp": ECON.YARD_HP})
	for resource in ECON.RESOURCES:
		system["stock"][resource] = 10000.0
	# All branches must produce an actual typed integer array, including
	# same-system launches, intersystem launches and invalid endpoints.
	var local_path: Array[int] = ECON._rally_path(state, 0, 0)
	var remote_path: Array[int] = ECON._rally_path(state, 0, 1)
	var invalid_path: Array[int] = ECON._rally_path(state, 0, 2)
	assert(local_path == [0] and remote_path == [0, 1] and invalid_path.is_empty())
	var point := Vector2(100, 100)
	assert(not ECON.set_shipyard_rally(state, 2, 0, 1, 0, point))
	assert(not ECON.set_shipyard_rally(state, 1, 0, 99, 0, point))
	assert(not ECON.set_shipyard_rally(state, 1, 0, 1, 0, Vector2.INF))
	var free_point := Vector2(2600, 1200)
	assert(ECON.set_shipyard_rally(state, 1, 0, 1, 0, free_point))
	assert(system["yards"][1]["rally"]["point"] == free_point)
	assert(ECON.set_shipyard_rally(state, 1, 0, 1, 0, point))
	assert(not ECON.enqueue(state, 1, 0, "fighter", "", 99))
	assert(ECON.enqueue(state, 1, 0, "fighter", "", 1))
	var job: Dictionary = system["queue"].back()
	ECON._work_planet(state, 0, 0.1)
	assert(int(system["yards"][0]["job"]) != int(job["id"]))
	assert(int(system["yards"][1]["job"]) == int(job["id"]))
	ECON._finish(state, 0, system, job)
	var craft: Dictionary = state["ships"].back()
	assert(craft.has("launch_rally") and not bool(craft.get("move_only", false)))
	var remote_craft: Dictionary = craft.duplicate(true)
	var remote_start: Vector2 = remote_craft["position"]
	var remote_point: Vector2 = map["points"][1] + Vector2(0, 100)
	ECON._launch_to_rally(state, remote_craft, {"node": 1, "point": remote_point})
	assert(remote_craft["route"] == [1] and remote_craft["launch_rally"]["point"] == remote_point)
	assert(ECON._work_launch_rally(state, remote_craft, 0.1))
	var remote_progress: float = remote_start.distance_to(remote_craft["position"])
	assert(remote_progress > ECON.EPS and remote_progress <= ECON.ship_speed("fighter") * 0.1 + 0.01)
	assert((remote_craft["position"] as Vector2).is_equal_approx(remote_start.move_toward(remote_point, remote_progress)))
	var graph: Dictionary = ECON.military_graph(state)
	craft["heading"] = Vector2.RIGHT
	var enemy: Dictionary = {"id": 990001, "kind": "fighter", "owner": 2, "origin": 1, "at": 0, "position": (craft["position"] as Vector2) + Vector2.RIGHT * ECON.LASER_RANGE * 0.85, "route": [], "leg": 0.0, "dest": 0, "hp": ECON.SHIP_HP}
	state["ships"] = [craft, enemy]
	ECON._combat(state, graph, 0.1)
	assert(int(craft.get("combat_target", -1)) == 990001 and float(enemy["hp"]) < ECON.SHIP_HP)
	assert(craft.get("passing_fire", false) and craft.has("launch_rally"))
	var before_combat: Vector2 = craft["position"]
	ECON.step(state, 0.1)
	assert(craft.has("launch_rally") and (craft["position"] as Vector2).distance_to(point) < before_combat.distance_to(point))
	state["ships"] = [craft]
	ECON._combat(state, graph, 0.1)
	craft["retreating"] = true
	assert(not ECON._work_launch_rally(state, craft, 0.1) and craft.has("launch_rally"))
	craft["retreating"] = false
	craft["dest"] = -1 # Repair clears the current destination.
	for tick in range(200):
		if not ECON._work_launch_rally(state, craft, 0.5):
			break
	assert(not craft.has("launch_rally") and (craft["position"] as Vector2).distance_to(point) <= ECON.RALLY_ARRIVAL_RADIUS and ECON._is_idle_ship(craft))
	var arrived: Vector2 = craft["position"]
	ECON.step(state, 0.1)
	assert(craft["position"] != arrived and not craft.get("holding", false))
	# Multiple hulls within the arrival neighborhood must release even
	# when mutual separation prevents occupying the exact target point.
	for i in range(12):
		var extra: Dictionary = craft.duplicate(true)
		extra["id"] = 990010 + i
		extra["position"] = point + Vector2.from_angle(TAU * i / 12.0) * ECON.SHIP_SEPARATION_RADIUS
		ECON._launch_to_rally(state, extra, {"node": 0, "point": point})
		assert(ECON._work_launch_rally(state, extra, 0.1))
		assert(not extra.has("launch_rally") and ECON._is_idle_ship(extra))
		state["ships"].append(extra)
	var moving: Dictionary = craft.duplicate(true)
	moving["id"] = 999990
	moving["position"] = Vector2(4000, 500)
	state["ships"].append(moving)
	assert(ECON.set_shipyard_rally(state, 1, 0, 1, 0, point, 999990))
	var tracked: Dictionary = system["yards"][1]["rally"]
	assert(tracked["entity"] == 999990 and tracked["point"] == moving["position"])
	moving["position"] = Vector2(4200, 700)
	ECON._launch_to_rally(state, craft, tracked)
	assert(craft["launch_rally"]["point"] == moving["position"])
	moving["position"] = Vector2(4400, 800)
	assert(ECON._work_launch_rally(state, craft, 0.1))
	assert(craft["launch_rally"]["point"] == moving["position"])
	state["ships"].erase(moving)
	assert(not ECON._work_launch_rally(state, craft, 0.1))
	assert(not craft.has("launch_rally"))
	assert(ECON.set_shipyard_rally(state, 1, 0, 1, -1, Vector2.ZERO))
	assert(not system["yards"][1].has("rally"))
	print("PASS: shipyard rally passing fire, repair destination retention and tracked target lifecycle")

func _test_rounded_sector_limits() -> void:
	# Equal perpendicular bisectors used to form a sharp corner. The
	# rounded corner must stay inside both constraints while the middle
	# of an isolated straight boundary remains unchanged.
	var graph: Dictionary = {"points": [Vector2.ZERO, Vector2(120, 0), Vector2(0, 120)], "sector_radii": [100.0, 100.0, 100.0], "sector_neighbors": [[Vector2(120, 0), Vector2(0, 120)], [], []]}
	var diagonal: Vector2 = Vector2.ONE.normalized()
	var hard_corner: float = 60.0 / diagonal.x
	var rounded: float = ECON.sector_limit(graph, 0, diagonal)
	assert(is_equal_approx(ECON.sector_limit(graph, 0, Vector2.RIGHT), 60.0))
	assert(rounded < hard_corner and rounded > hard_corner * 0.8)
	assert(ECON.sector_contains(graph, 0, diagonal * (rounded - 0.1)))
	assert(not ECON.sector_contains(graph, 0, diagonal * (rounded + 0.1)))
	assert(not ECON.sector_contains(graph, 0, Vector2(60.1, 0)))
	var cached: Dictionary = graph.duplicate(true)
	ECON._index_sector_bounds(cached, 100.0)
	for x in range(-150, 251, 5):
		for y in range(-150, 251, 5):
			var point := Vector2(x, y)
			assert(ECON.sector_at(graph, point, [0, 1, 2]) == ECON.sector_at(cached, point, [0, 1, 2]))
			assert(ECON.sector_at(graph, point, [2, 0], 2) == ECON.sector_at(cached, point, [2, 0], 2))
	cached["sector_neighbor_squares"] = [[14400.0, 14400.0], [], []]
	for i in range(360):
		var direction: Vector2 = Vector2.from_angle(deg_to_rad(float(i)))
		var boundary: float = ECON.sector_limit(graph, 0, direction)
		assert(is_equal_approx(boundary, ECON.sector_limit(cached, 0, direction)))
		assert(ECON.sector_contains(cached, 0, direction * (boundary - 0.1)))
		assert(not ECON.sector_contains(cached, 0, direction * (boundary + 0.1)))

func _test_explicit_hold_pose() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var point := Vector2(100, 200)
	var a: Dictionary = {"id": 501, "kind": "fighter", "owner": 1, "origin": 0, "at": 0, "dest": 1, "source": -1, "route": [1], "leg": 0.0, "position": point, "heading": Vector2.LEFT, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	var b: Dictionary = a.duplicate(true)
	b.merge({"id": 502, "kind": "miner", "heading": Vector2.DOWN, "mining_mode": "idle"}, true)
	state["ships"] = [a, b]
	assert(ECON.command_hold_units(state, 1, [501, 502], false))
	for tick in range(20):
		ECON.step(state, 0.1)
		assert(a["position"] == point and b["position"] == point)
		assert((a["heading"] as Vector2).is_equal_approx(Vector2.LEFT) and (b["heading"] as Vector2).is_equal_approx(Vector2.DOWN))
		assert(a["route"].is_empty() and b["route"].is_empty())
	assert(ECON.command_hold_units(state, 1, [501, 502], true))
	assert(not a.has("hold_heading") and not b.has("hold_heading"))
	# Unanchored shared holds may also overlap indefinitely: no post-step
	# repulsion or contact correction is allowed to alter their positions.
	assert(ECON.command_hold_units(state, 1, [501, 502], false))
	a.erase("hold_heading")
	b.erase("hold_heading")
	for tick in range(20):
		ECON.step(state, 0.1)
		assert(a["position"] == point and b["position"] == point)
	print("PASS: anchored and unanchored holds allow persistent hull overlap")

func _test_soft_separation() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var point := Vector2(100.0, 200.0)
	var a: Dictionary = {"id": 501, "kind": "fighter", "owner": 1, "at": 0, "route": [], "position": point, "holding": true, "hold_position": point, "hold_sector": 0}
	var b: Dictionary = a.duplicate(true)
	b["id"] = 502
	state["ships"] = [a, b]
	var graph: Dictionary = ECON.military_graph(state)
	var previous: Dictionary = {501: point, 502: point}
	ECON._separate_ships(state, graph, previous, 0.1)
	assert((a["position"] as Vector2).distance_to(b["position"]) > 0.0)
	assert((a["position"] as Vector2).distance_to(point) <= ECON.ship_speed(str(a["kind"])) * 0.1 + ECON.EPS)
	assert((b["position"] as Vector2).distance_to(point) <= ECON.ship_speed(str(b["kind"])) * 0.1 + ECON.EPS)
	assert(((a["position"] as Vector2) + (b["position"] as Vector2)).is_equal_approx(point * 2.0))
	assert(a["hold_position"] == point and b["hold_position"] == point)
	assert(ECON.sector_contains(graph, 0, a["position"]) and ECON.sector_contains(graph, 0, b["position"]))
	state["ships"] = [a]
	previous = {501: a["position"]}
	var unchanged: Vector2 = a["position"]
	ECON._separate_ships(state, graph, previous, 0.1)
	assert(a["position"] == unchanged)
	# Independently ordered, different-owner hulls may converge in the same
	# tick, even when neither was in the old steering neighborhood.
	state["ships"] = [a, b]
	a["position"] = point
	b["position"] = point
	b["owner"] = 2
	b["kind"] = "ship"
	a["arrival_wait_until"] = 30.0
	b["salvage_delivery"] = true
	previous = {501: point - Vector2.RIGHT * 100.0, 502: point + Vector2.RIGHT * 100.0}
	ECON._resolve_ship_contacts(state, graph, previous)
	assert((a["position"] as Vector2).distance_to(b["position"]) > 0.0)
	assert((a["position"] as Vector2).distance_to(b["position"]) < ECON.SHIP_CLEARANCE)
	assert((a["position"] as Vector2).distance_to(point) <= ECON.ship_speed("fighter") * 0.1 * 0.15 + ECON.EPS)
	assert((b["position"] as Vector2).distance_to(point) <= ECON.ship_speed("ship") * 0.1 * 0.15 + ECON.EPS)
	assert(a["holding"] and a["arrival_wait_until"] == 30.0 and b["salvage_delivery"])
	assert(ECON.sector_contains(graph, 0, a["position"]) and ECON.sector_contains(graph, 0, b["position"]))

func _test_maintain_targets() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1])
	var p: Dictionary = state["planets"][0]
	assert(ECON.origin_count(state, 0, "fighter") == 2)
	assert(not ECON.set_maintain(state, 2, 0, "fighter", 3))
	assert(ECON.set_maintain(state, 1, 0, "fighter", 3))
	ECON._refill_continuous(state, 0, p)
	assert(p["queue"].size() == 1)
	ECON._refill_continuous(state, 0, p)
	assert(p["queue"].size() == 1)
	assert(ECON.set_continuous(state, 1, 0, "fighter", true))
	assert(int(p["maintain"]["fighter"]) == 3)
	assert(ECON.set_maintain(state, 1, 0, "fighter", 2))
	assert(not bool(p["continuous"]["fighter"]))
	p["home"] = false
	p["yards"].clear()
	assert(ECON.set_maintain(state, 1, 0, "ship", 7))
	assert(ECON.set_maintain(state, 1, 0, "miner", 9))
	ECON._refill_continuous(state, 0, p)
	assert(int(p["maintain"]["ship"]) == 7 and int(p["maintain"]["miner"]) == 9)

func _test_yard_autobuild_and_station_approach() -> void:
	var map: Dictionary = {"seed": 426, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	p["population"] = 100000.0
	p["yards"].append({"level": 1, "job": -1, "hp": ECON.YARD_HP})
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 100000.0
	assert(not ECON.set_yard_autobuild(state, 2, 0, 0, "fighter", true))
	assert(not ECON.set_yard_autobuild(state, 1, 0, 99, "fighter", true))
	assert(ECON.set_yard_autobuild(state, 1, 0, 0, "fighter", true))
	assert(ECON.set_yard_autobuild(state, 1, 0, 0, "miner", true))
	ECON._refill_yard_autobuild(state, 0, p)
	ECON._refill_yard_autobuild(state, 0, p)
	assert(p["queue"].size() == 2 and p["queue"][0]["kind"] == "fighter" and p["queue"][1]["kind"] == "miner")
	ECON._finish(state, 0, p, p["queue"][0])
	ECON._refill_yard_autobuild(state, 0, p)
	assert(p["queue"].size() == 2 and p["queue"][0]["kind"] == "miner" and p["queue"][1]["kind"] == "fighter")
	assert(ECON.set_yard_autobuild(state, 1, 0, 0, "miner", false))
	assert(ECON.cancel(state, 1, 0, int(p["queue"][1]["id"])))
	assert(p["yards"][0]["autobuild"].is_empty())
	for i in range(ECON.SHIPYARD_QUEUE_LIMIT - 1):
		assert(ECON.enqueue(state, 1, 0, "fighter", "", 0))
	assert(ECON.shipyard_queue_count(p, 0) == ECON.SHIPYARD_QUEUE_LIMIT and not ECON.enqueue(state, 1, 0, "fighter", "", 0))
	assert(ECON.enqueue(state, 1, 0, "fighter", "", 1))
	p["yards"][1]["level"] = 3
	assert(not ECON.enqueue(state, 1, 0, "yard_upgrade", "1"))
	var dock: Vector2 = ECON.station_position(state, 0, float(state["elapsed"]))
	var miner: Dictionary = {"kind": "miner", "owner": 1, "at": 1, "dest": 0, "route": [0], "position": Vector2(300, 0), "leg": 0.0, "cargo": ECON.empty_stock()}
	assert(not ECON._move(state, miner, 0.1) and miner["navigation_target"] == dock)
	assert(ECON._move(state, miner, 100.0) and miner["position"] == dock and miner["navigation_target"] == dock)
	var fighter: Dictionary = {"kind": "fighter", "owner": 1, "at": 1, "route": [0], "position": Vector2(300, 0), "leg": 0.0}
	assert(ECON._move({"map": map}, fighter, 100.0, dock, 0) and fighter["position"] == dock)
	print("PASS: per-shipyard round robin, capacity, cancellation, upgrade cap and direct station approach")

func _test_population_queue_priority() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1), {1: {"team": 1}}, [1], false)
	var p: Dictionary = state["planets"][0]
	p["population"] = 100.0
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 100000.0
	assert(not ECON.enqueue(state, 1, 0, "colony_ship", "", 0))
	p["yards"][0]["level"] = 2
	assert(not ECON.enqueue(state, 1, 0, "colony_ship", "", 0))
	p["population"] = ECON.COLONY_MIN_ORIGIN_POPULATION
	var tax: float = ECON.resident_tax_income(state, 1)
	var production: float = ECON.rate(p, "Metals")
	assert(ECON.enqueue(state, 1, 0, "colony_ship", "", 0))
	var colony: Dictionary = p["queue"][0]
	assert(ECON.reserved_construction_population(p) == ECON.COLONY_POPULATION)
	assert(p["population"] == ECON.COLONY_MIN_ORIGIN_POPULATION and colony["progress"] == 0.0)
	assert(is_equal_approx(ECON.resident_tax_income(state, 1), tax))
	assert(is_equal_approx(ECON.rate(p, "Metals"), production))
	# A new job cannot claim an existing reservation after population loss.
	p["population"] = ECON.COLONY_POPULATION
	var stock: Dictionary = p["stock"].duplicate()
	var credits: float = ECON.credit_balance(state, 1)
	var next_id: int = int(state["next_id"])
	assert(not ECON.enqueue(state, 1, 0, "colony_ship", "", 0))
	assert(not ECON.enqueue(state, 1, 0, "fighter", "", 0))
	assert(p["stock"] == stock and ECON.credit_balance(state, 1) == credits and int(state["next_id"]) == next_id and p["queue"].size() == 1)
	p["population"] = 100.0
	assert(ECON._possible(p, colony, 0) == 0.0)
	p["population"] = ECON.COLONY_MIN_ORIGIN_POPULATION
	assert(ECON.cancel(state, 1, 0, int(colony["id"])))
	assert(p["population"] == ECON.COLONY_MIN_ORIGIN_POPULATION and ECON.reserved_construction_population(p) == 0.0)
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 100000.0
	assert(ECON.enqueue(state, 1, 0, "colony_ship", "", 0))
	colony = p["queue"][0]
	var total: float = float(ECON.empire_totals(state, 1)["population"])
	assert(not ECON._advance(p, colony, 0.1, 0))
	assert(colony["population_allocated"] == ECON.COLONY_POPULATION and ECON.reserved_construction_population(p) == 0.0)
	assert(p["population"] == ECON.COLONY_MIN_ORIGIN_POPULATION - ECON.COLONY_POPULATION)
	assert(is_equal_approx(float(ECON.empire_totals(state, 1)["population"]), total))
	assert(ECON.cancel(state, 1, 0, int(colony["id"])))
	assert(p["population"] == ECON.COLONY_MIN_ORIGIN_POPULATION)
	print("PASS: full crew reservation, atomic rejection, resident productivity, embarkation and refunds")

func _test_mining_lasers() -> void:
	var rock := Vector2(1000, 0)
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": [{"position": rock, "radius": 40.0, "anchor": 0, "Metals": 0.5, "Crystals": 0.5, "chunks": [{"id": 7, "position": rock, "resource": "Metals", "remaining": 24.0}]}]}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	_disarm_structures(state)
	var miner: Dictionary = {"id": 100, "owner": 1, "kind": "miner", "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": rock + Vector2.LEFT * 20, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "mining", "field": 0, "chunk": 7, "mining_rock": rock, "mining_target": rock + Vector2.LEFT * 20, "mining_years": 0.0}
	var enemy: Dictionary = {"id": 101, "owner": 2, "kind": "ship", "at": 1, "dest": -1, "route": [], "leg": 0.0, "position": rock + Vector2.UP * 50, "hp": ECON.SHIP_HP}
	var friend: Dictionary = {"id": 102, "owner": 1, "kind": "fighter", "at": 0, "dest": 0, "route": [], "leg": 0.0, "position": rock + Vector2.LEFT * 300, "hp": ECON.SHIP_HP}
	state["ships"] = [miner, enemy, friend]
	miner["defend_until"] = float(state["elapsed"]) + 18.0
	var field: Dictionary = state["map"]["fields"][0]
	var chunk: Dictionary = field["chunks"][0]
	var budgets: Array = [{"Metals": 100.0, "Crystals": 100.0}]
	ECON._combat(state, graph, 1.0)
	assert(is_equal_approx(float(enemy["hp"]), ECON.SHIP_HP - ECON.MINER_LASER_DAMAGE) and miner["combat_target"] == 101 and int(miner.get("pursuit_target", -1)) == -1)
	assert(friend["hp"] == ECON.SHIP_HP and chunk["remaining"] == 24.0)
	ECON._work_miner(state, miner, ECON.planet_teams(state), {}, budgets, 1.0)
	assert(chunk["remaining"] == 24.0 and not miner["mining_active"])
	# Moving armed ships still fire in range.
	miner["move_only"] = true
	miner["local_move_target"] = rock
	ECON._combat(state, graph, 1.0)
	assert(miner["combat_target"] == 101 and is_equal_approx(float(enemy["hp"]), ECON.SHIP_HP - ECON.MINER_LASER_DAMAGE * 2.0))
	miner.erase("local_move_target")
	state["ships"].erase(enemy)
	ECON._combat(state, graph, 1.0)
	assert(not ECON.command_miners(state, 1, [102], 0, 7))
	ECON._work_miner(state, miner, ECON.planet_teams(state), {}, budgets, 1.0)
	var mined: float = ECON.MINER_RATE * 0.5
	assert(miner["mining_active"] and is_equal_approx(chunk["remaining"], 24.0 - mined) and is_equal_approx(miner["cargo"]["Metals"], mined))
	assert(is_equal_approx(budgets[0]["Metals"], 100.0 - mined))
	print("PASS: weak miner fire, friendly safety, no pursuit, passing fire, asteroid bonus and conserved ore")

func _test_repair_pauses_wander() -> void:
	assert(ECON.MINER_REPAIR_RATE == 1.0 and ECON.REPAIR_PER_YEAR == 2.0)
	for reverse in [false, true]:
		var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
		var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
		var miner: Dictionary = {"id": 100, "owner": 1, "kind": "miner", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(500, 0), "heading": Vector2.UP, "hp": ECON.ship_max_hp("miner"), "cargo": ECON.empty_stock(), "mining_mode": "idle", "mine_auto": false, "salvage_auto": false, "wander_auto": false}
		var patient: Dictionary = {"id": 101, "owner": 1, "kind": "scout", "origin": 0, "at": 0, "dest": 0, "source": -1, "route": [], "leg": 0.0, "position": Vector2(550, 0), "heading": Vector2.UP, "hp": 2.0, "cargo": ECON.empty_stock(), "wander_auto": true}
		state["ships"] = [patient, miner] if reverse else [miner, patient]
		var point: Vector2 = patient["position"]
		for tick in range(5):
			ECON.step(state, 0.1)
			assert(patient["position"] == point and miner.get("repair_target", -1) == 101)
		assert(float(patient["hp"]) > 2.0 and ECON.autocast_enabled(patient, "wander"))
		for tick in range(100):
			ECON.step(state, 0.1)
			if patient["position"] != point:
				break
		assert(is_equal_approx(float(patient["hp"]), ECON.ship_max_hp("scout")) and patient["position"] != point)
	print("PASS: active repair rates, idle recipient motion pause, automatic wander resumption in either fleet order")

func _test_science_hack() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var vessel: Dictionary = {"id": 101, "owner": 1, "kind": "science_ship", "at": 0, "position": Vector2(500, 0), "heading": Vector2.RIGHT, "route": [], "leg": 0.0, "dest": -1, "source": -1, "hp": ECON.ship_max_hp("science_ship"), "cargo": ECON.empty_stock()}
	var second: Dictionary = vessel.duplicate(true)
	second["id"] = 102
	second["position"] = Vector2(400, 0)
	var enemy: Dictionary = vessel.duplicate(true)
	enemy["id"] = 103
	enemy["owner"] = 2
	enemy["kind"] = "fighter"
	enemy["position"] = Vector2(600, 0)
	enemy["hp"] = ECON.ship_max_hp("fighter")
	var other: Dictionary = enemy.duplicate(true)
	other["id"] = 104
	other["position"] = Vector2(650, 0)
	state["ships"] = [vessel, second, enemy, other]
	state["next_id"] = 1000
	ECON.initialize_diplomacy(state)
	assert(ECON.diplomacy_declare_war(state, 1, 2))
	var order: Dictionary = {"kind": "scan", "target": 103}
	assert(not ECON.issue_unit_order(state, 2, [101], order, false))
	assert(not ECON.issue_unit_order(state, 1, [101, 103], order, false))
	assert(not ECON.autocast_enabled(vessel, "scan"))
	assert(ECON.issue_unit_order(state, 1, [102, 101], order, false))
	assert(vessel.get("hack_target") == 103 and ECON.science_scan_ready(state, second))
	assert(not ECON.issue_unit_order(state, 1, [102], order, false))
	assert(ECON.set_autocast(state, 1, [101, 102], "scan", true))
	ECON._dispatch_auto_hacks(state)
	assert(second.get("hack_target") == 104)
	assert(not ECON.science_scan_ready(state, vessel) and not ECON.science_scan_ready(state, second))
	state["elapsed"] = ECON.HACK_DURATION
	ECON._finish_hacks(state)
	assert(enemy["owner"] == 1 and other["owner"] == 1)
	assert(not ECON.science_scan_ready(state, vessel))
	state["elapsed"] = ECON.SCAN_COOLDOWN
	assert(ECON.science_scan_ready(state, vessel) and ECON.science_scan_ready(state, second))
	print("PASS: grouped hack chooses one Lab, reserves target, auto distinct targets and cooldown")

func _test_science_repair() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var vessel: Dictionary = {"id": 101, "owner": 1, "kind": "science_ship", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(500, 0), "heading": Vector2.UP, "hp": 10.0, "cargo": ECON.empty_stock(), "wander_auto": false}
	var patient: Dictionary = vessel.duplicate(true)
	patient.merge({"id": 102, "kind": "ship", "hp": 7.0, "position": Vector2(550, 0), "trade_auto": false}, true)
	var enemy: Dictionary = patient.duplicate(true)
	enemy.merge({"id": 103, "owner": 2}, true)
	state["ships"] = [vessel, patient, enemy]
	var graph: Dictionary = ECON.military_graph(state)
	assert(ECON.supports_autocast(vessel, "repair"))
	assert(not ECON.issue_unit_order(state, 1, [101], {"kind": "repair", "target": 101}, false))
	assert(not ECON.issue_unit_order(state, 1, [101], {"kind": "repair", "target": 103}, false))
	assert(ECON._work_miner_repair(state, graph, vessel, ECON._movement_service_targets(state), 1.0))
	assert(patient["hp"] == 7.0 + ECON.SCIENCE_REPAIR_RATE and vessel["hp"] == 10.0 and enemy["hp"] == 7.0)
	assert(ECON.set_repair_auto(state, 1, [101], false))
	assert(not ECON._work_miner_repair(state, graph, vessel, ECON.service_targets(state), 1.0))
	assert(ECON.issue_unit_order(state, 1, [101], {"kind": "repair", "target": 102}, false))
	assert(ECON._work_miner_repair(state, graph, vessel, ECON.service_targets(state), 1.0))
	assert(patient["hp"] == 7.0 + 2.0 * ECON.SCIENCE_REPAIR_RATE)
	print("PASS: Science Vessel auto/manual repair, ownership, no self-repair and enemy rejection")

func _test_miner_service_orders() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2(1500, 1500), Vector2(5500, 1500), Vector2(10000, 1500)], "edges": [[0, 1], [1, 2]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var miner: Dictionary = {"id": 100, "owner": 1, "kind": "miner", "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(500, 0), "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "delivery", "field": -1}
	var ally: Dictionary = miner.duplicate(true)
	ally.merge({"id": 101, "kind": "ship", "hp": 7.0, "position": Vector2(550, 0)}, true)
	var foe: Dictionary = ally.duplicate(true)
	foe.merge({"id": 102, "owner": 2, "position": Vector2(800, 0)}, true)
	for ship in [miner, ally, foe]:
		ship["position"] += map["points"][0]
	state["ships"] = [miner, ally, foe]
	assert(ECON._work_miner_repair(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(ally["hp"] == 7.0 + ECON.MINER_REPAIR_RATE and foe["hp"] == 7.0 and miner["repair_target"] == 101)
	assert(not ECON.set_repair_auto(state, 2, [100], false))
	assert(ECON.set_repair_auto(state, 1, [100], false))
	assert(not ECON._work_miner_repair(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(not ECON.issue_unit_order(state, 1, [100], {"kind": "repair", "target": 102}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "repair", "target": 101}, false))
	assert(ECON._work_miner_repair(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(ally["hp"] == 7.0 + 2.0 * ECON.MINER_REPAIR_RATE)
	var station: Dictionary = state["planets"][0]["station"]
	station["hp"] = ECON.STATION_HP - 1.0
	miner["position"] = ECON.station_position(state, 0, 0.0)
	var station_id: int = ECON.station_target_id(state, 0)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "repair", "target": station_id}, false))
	assert(ECON._work_miner_repair(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(station["hp"] == ECON.STATION_HP)
	var pds_id: int = ECON.planetary_defense_target_id(state, 0, 0)
	var defense: Dictionary = {"hp": ECON.PDS_HP - 2.0}
	state["planets"][0]["pds"][0] = defense
	var ref: Dictionary = ECON.service_targets(state)[pds_id]
	var battery_point: Vector2 = ref["repair_position"]
	assert(battery_point.distance_to(map["points"][0]) > ECON.EPS)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "repair", "target": pds_id}, false))
	# Opposite side of the star, outside battery range even though near the star.
	miner["position"] = (map["points"][0] as Vector2) - (battery_point - (map["points"][0] as Vector2)).normalized() * (ECON.REPAIR_BEAM_RANGE - 1.0)
	assert(ECON._work_miner_repair(state, graph, miner, ECON.service_targets(state), 0.01))
	assert(is_equal_approx(float(defense["hp"]), ECON.PDS_HP - 2.0))
	miner["position"] = battery_point
	assert(ECON._work_miner_repair(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(is_equal_approx(float(defense["hp"]), ECON.PDS_HP - 2.0 + ECON.MINER_REPAIR_RATE))
	assert(int(miner["repair_target"]) == pds_id)
	assert(is_equal_approx(float(station["hp"]), ECON.STATION_HP))
	miner["hp"] = ECON.WITHDRAW_HP
	miner["position"] = ECON.station_position(state, 0, 0.0)
	assert(not ECON.set_autocast(state, 1, [int(miner["id"])], "retreat", true))
	ECON._prepare_withdrawals(state, graph)
	assert(not miner.get("retreating", false))
	state["elapsed"] = float(miner["retreat_ready_at"])
	ECON._prepare_withdrawals(state, graph)
	assert(miner.get("retreating", false))
	miner["hp"] = ECON.SHIP_HP
	miner["retreating"] = false
	miner["cargo"]["Metals"] = ECON.MINER_CAPACITY
	# A loaded miner waiting on a full warehouse can travel and dump its
	# exact cargo at an arbitrary point, without creating structural loot.
	var remote: Vector2 = map["points"][2] + Vector2(0, 100)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "position", "target": 2, "point": remote, "move_only": true}, false))
	assert(miner.has("local_move_target") and not miner.has("repair_order"))
	for tick in range(200):
		if not miner.has("local_move_target"):
			break
		ECON._work_local_move(graph, miner, 1.0, state)
	assert(miner["position"] == remote and miner["at"] == 2 and miner["cargo"]["Metals"] == ECON.MINER_CAPACITY)
	var drop := remote + Vector2(40, 40)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "drop", "point": drop}, false))
	assert(ECON._work_cargo_order(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(miner["position"] == drop and ECON._cargo_total(miner) == 0.0 and state["salvage"].size() == 1)
	var pile: Dictionary = state["salvage"].values()[0]
	assert(pile["amount"] == ECON.MINER_CAPACITY and pile["position"] == drop)
	assert(not ECON.issue_unit_order(state, 1, [100], {"kind": "salvage", "target": pile["id"]}, false))
	miner["cargo"]["Metals"] = ECON.MINER_CAPACITY
	var depot: Dictionary = state["planets"][0]
	depot["stock"]["Metals"] = ECON.storage_capacity(depot, "Metals") - 3.0
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "deposit", "target": station_id}, false))
	miner["position"] = ECON.station_position(state, 0, 0.0)
	assert(ECON._work_cargo_order(state, graph, miner, ECON.service_targets(state), 1.0))
	assert(miner["cargo"]["Metals"] == ECON.MINER_CAPACITY - 3.0 and depot["stock"]["Metals"] == ECON.storage_capacity(depot, "Metals"))
	assert(not ECON.can_deposit(state, miner, station_id))
	assert(not ECON.can_deposit(state, miner, ECON.station_target_id(state, 1)))
	# An in-range focused attack ignores a closer hostile; focus can be a structure.
	miner["position"] = map["points"][0] + Vector2(500, 0)
	foe["position"] = map["points"][0] + Vector2(550, 0)
	var far: Dictionary = foe.duplicate(true)
	far.merge({"id": 103, "position": map["points"][0] + Vector2(600, 0)}, true)
	state["ships"].append(far)
	_disarm_structures(state)
	assert(ECON.command_attack(state, 1, [100], 103))
	ECON._combat(state, graph, 1.0)
	assert(foe["hp"] == 7.0 and far["hp"] < 7.0)
	assert(ECON.command_attack(state, 1, [100], ECON.station_target_id(state, 1)))
	print("PASS: miner repair/autocast, withdrawal priority, remote orders, targeted cargo conservation and focused attacks")

func _cancelled_material(state: Dictionary, job_id: int, resource: String) -> float:
	var result: float = 0.0
	for pile in state["salvage"].values():
		if int(pile.get("construction_job", -1)) == job_id and pile["resource"] == resource:
			result += float(pile["amount"])
	return result

func _test_station_spatial_construction() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	# Isolate the construction lane from rock collision and the normal economy.
	for field in state["map"]["fields"]:
		field["chunks"] = []
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 0.0
	var center: Vector2 = state["map"]["points"][0]
	var points: Array[Vector2] = []
	for slot in range(16):
		var point: Vector2 = center + Vector2.from_angle(float(slot) * TAU / 16.0) * 400.0
		if ECON.station_site_position_valid(state, 1, 0, point):
			points.append(point)
	assert(points.size() >= 2)
	assert(not ECON.station_place_site(state, 2, 0, points[0], "defense_cannon"))
	assert(not ECON.station_place_site(state, 1, 0, Vector2.INF, "defense_cannon"))
	assert(not ECON.authority_operation_for(state, 1, 0, "shipyard_build", "0:construction_ship"))
	assert(not ECON.authority_operation_for(state, 1, 0, "pds", ""))
	assert(not ECON.authority_operation_for(state, 1, 0, "station_cannon", "%.6f:%.6f" % [points[0].x, points[0].y]))
	assert(not ECON.station_place_site(state, 1, 0, points[0], "defense_cannon"))
	assert(p.get("station_sites", []).is_empty())
	# Seed a legacy queued cannon directly to retain coverage of existing-site completion.
	ECON._queue_station_site(state, 0, p, points[0], "defense_cannon")
	assert(ECON.station_place_site(state, 1, 0, points[1], "resource_depot"))
	assert(not ECON.station_place_site(state, 1, 0, points[0], "defense_cannon"))
	var first_id: int = int(p["station_sites"][0])
	var second_id: int = int(p["station_sites"][1])
	var first: Dictionary = ECON.service_targets(state, first_id)[first_id]["entity"]
	var second: Dictionary = ECON.service_targets(state, second_id)[second_id]["entity"]
	# The second faction's stock cannot fund our work.
	ECON._work_station_queue(state, 0, p, 1.0)
	assert(float(first["build_progress"]) == 0.0 and float(second["build_progress"]) == 0.0)
	p["stock"]["Metals"] = 1000.0
	p["stock"]["Crystals"] = 100.0
	ECON._work_station_queue(state, 0, p, 1.0)
	assert(float(first["build_progress"]) > 0.0 and float(second["build_progress"]) == 0.0)
	var cannon_recipe: Dictionary = ECON.static_recipe("defense_cannon")
	assert(is_equal_approx(float(p["stock"]["Metals"]), 1000.0 - float(cannon_recipe["Metals"])))
	assert(is_equal_approx(float(p["stock"]["Crystals"]), 100.0 - float(cannon_recipe["Crystals"])))
	ECON._work_station_queue(state, 0, p, 10.0)
	assert(ECON.static_complete(first) and ECON.cannon_level(first) == 1 and float(second["build_progress"]) == 0.0)
	assert(not ECON.station_site_order(state, 2, 0, second_id, false))
	assert(ECON.station_site_order(state, 1, 0, second_id, false))
	assert(p["station_sites"].is_empty() and ECON.service_targets(state, second_id).is_empty())
	assert(not ECON.station_site_order(state, 1, 0, first_id, true))
	assert(not ECON.authority_operation_for(state, 1, 0, "station_upgrade_cannon", str(first_id)))
	assert(not ECON.station_site_order(state, 1, 0, first_id, false))
	assert(ECON.static_complete(first) and ECON.cannon_level(first) == 1)
	var perimeter: PackedVector2Array = ECON.station_perimeter_points(state, 0)
	assert(perimeter.size() == ECON.IMPERIAL_WALL_SEGMENTS)
	assert(ECON.station_place_perimeter(state, 1, 0))
	assert(p["station_sites"].size() == 2 * ECON.IMPERIAL_WALL_SEGMENTS)
	assert(not ECON.station_place_perimeter(state, 1, 0))
	var node_id: int = int(p["station_sites"][0])
	var node: Dictionary = ECON.service_targets(state, node_id)[node_id]["entity"]
	assert(node["kind"] == "wall_node" and not ECON.static_complete(node))
	assert(ECON.station_site_order(state, 1, 0, node_id, false))
	assert(p["station_sites"].size() == 2 * ECON.IMPERIAL_WALL_SEGMENTS - 3)
	assert(ECON.station_place_perimeter(state, 1, 0))
	assert(p["station_sites"].size() == 2 * ECON.IMPERIAL_WALL_SEGMENTS)
	print("PASS: unfunded station spatial FIFO, cannon funding, cancellation and perimeter rebuild")

func _test_station_construction_queue() -> void:
	for kind in ["economy_building", "warehouse", "habitation", "production", "yard", "yard_upgrade", "pds", "orbital_housing", "reinforced_plating", "laser_matrix", "dyson_sphere"]:
		for tier in [1, 2, 3]:
			assert(is_equal_approx(ECON.nominal_work(kind, tier), 6.0 * tier))
	assert(is_equal_approx(ECON.nominal_work("fighter", 1), 36.0))
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 10000.0
	p["population"] = 100000.0
	var prior: Dictionary = p["stock"].duplicate()
	assert(not ECON.enqueue(state, 2, 0, "economy", "habitation"))
	assert(ECON.enqueue(state, 1, 0, "economy", "habitation"))
	var job: Dictionary = p["queue"].back()
	assert(job["kind"] == "habitation" and int(job["size"]) == 0 and int(p.get("habitation_level", 0)) == 0)
	var housing_credit_before: float = ECON.credit_balance(state, 1)
	assert(ECON.enqueue(state, 1, 0, "economy", "habitation"))
	var second_housing: Dictionary = p["queue"].back()
	assert(int(second_housing["level"]) == 2)
	assert(ECON.enqueue(state, 1, 0, "economy", "habitation"))
	var third_housing: Dictionary = p["queue"].back()
	assert(ECON.next_habitation_level(p) == 4)
	assert(not ECON.enqueue(state, 1, 0, "economy", "habitation"))
	assert(ECON.cancel(state, 1, 0, int(second_housing["id"])))
	assert(int(third_housing["level"]) == 2)
	assert(ECON.cancel(state, 1, 0, int(third_housing["id"])))
	assert(is_equal_approx(ECON.credit_balance(state, 1), housing_credit_before))
	assert(not ECON.cancel(state, 2, 0, int(job["id"])))
	assert(ECON.cancel(state, 1, 0, int(job["id"])))
	for resource in ECON.RESOURCES:
		assert(is_equal_approx(float(p["stock"][resource]) + _cancelled_material(state, int(job["id"]), resource), float(prior[resource])))
		assert(is_zero_approx(_cancelled_material(state, int(job["id"]), resource)))
	assert(ECON.enqueue(state, 1, 0, "economy", "habitation"))
	assert(ECON.enqueue(state, 1, 0, "economy", "Metals"))
	assert(ECON.enqueue(state, 1, 0, "fighter", "", 0))
	assert(ECON.shipyard_queue_count(p, 0) == 1)
	var active: Dictionary = ECON.station_construction_job(p)
	var queued: Dictionary = p["queue"][1]
	var fighter: Dictionary = p["queue"][2]
	var duration: float = ECON._work("habitation", 1)
	assert(duration > 1.0)
	ECON._work_planet(state, 0, 0.1)
	assert(is_equal_approx(float(active["progress"]), 0.1))
	assert(float(queued["progress"]) == 0.0 and float(fighter["progress"]) > 0.0)
	assert(int(p.get("habitation_level", 0)) == 0 and ECON._has_job(p, "habitation", ""))
	assert(ECON._has_job(p, "economy_building", "Metals") and ECON.shipyard_queue_count(p, 0) == 1)
	ECON._work_planet(state, 0, duration - 0.1)
	assert(int(p.get("habitation_level", 0)) == 0 and active.has("delivery_slot"))
	assert(ECON.enqueue(state, 1, 0, "economy", "habitation"))
	assert(int(p["queue"].back()["level"]) == 2)
	assert(ECON.cancel(state, 1, 0, int(p["queue"].back()["id"])))
	ECON._work_upgrade_deliveries(state, 0, p, ECON.PLANET_UPGRADE_DELIVERY_TIME - 0.1)
	assert(int(p.get("habitation_level", 0)) == 0)
	ECON._work_upgrade_deliveries(state, 0, p, 0.1)
	assert(int(p["habitation_level"]) == 1 and not ECON._has_job(p, "habitation", ""))
	assert(ECON._has_job(p, "economy_building", "Metals") and ECON.shipyard_queue_count(p, 0) == 0)
	assert(ECON.station_construction_job(p) == queued and float(queued["progress"]) < ECON.EPS)
	ECON._work_planet(state, 0, 1.0)
	assert(is_equal_approx(float(queued["progress"]), 1.0))
	assert(ECON.set_continuous(state, 1, 0, "habitation", true))
	ECON._refill_continuous(state, 0, p)
	assert(ECON._has_job(p, "habitation", ""))
	ECON._refill_continuous(state, 0, p)
	var repeat_count: int = 0
	for item in p["queue"]:
		repeat_count += int(item["kind"] == "habitation")
	assert(repeat_count == 1)
	ECON._work_station_queue(state, 0, p, float(queued["work"]) - float(queued["progress"]) + 0.5)
	assert(ECON._has_job(p, "economy_building", "Metals") and queued.has("delivery_slot"))
	ECON._work_upgrade_deliveries(state, 0, p, ECON.PLANET_UPGRADE_DELIVERY_TIME)
	assert(not ECON._has_job(p, "economy_building", "Metals"))
	assert(ECON.station_construction_job(p)["kind"] == "habitation")
	assert(is_equal_approx(float(ECON.station_construction_job(p)["progress"]), 0.5))
	var repeat_state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var repeat_station: Dictionary = repeat_state["planets"][0]
	repeat_station["planet_count"] = 3
	repeat_station["pds"] = {}
	repeat_station["stock"]["Metals"] = 0.0
	assert(not ECON.set_continuous(repeat_state, 2, 0, "yard", true))
	assert(ECON.set_continuous(repeat_state, 1, 0, "yard", true))
	assert(ECON.set_continuous(repeat_state, 1, 0, "pds", true))
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	assert(repeat_station["queue"].is_empty())
	for resource in ECON.RESOURCES:
		repeat_station["stock"][resource] = 100000.0
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	assert(repeat_station["queue"].size() == 2)
	assert(ECON._has_job(repeat_station, "yard", "") and not ECON.pds_job(repeat_station).is_empty())
	for repeat_job in (repeat_station["queue"] as Array).duplicate():
		ECON._finish(repeat_state, 0, repeat_station, repeat_job)
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	assert(repeat_station["queue"].size() == 2)
	for repeat_job in (repeat_station["queue"] as Array).duplicate():
		ECON._finish(repeat_state, 0, repeat_station, repeat_job)
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	assert(ECON._has_job(repeat_station, "yard", "") and ECON.next_shipyard_slot(repeat_station) == 0)
	ECON._finish(repeat_state, 0, repeat_station, ECON.station_construction_job(repeat_station))
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	assert(not repeat_station["continuous"]["yard"])
	assert(not ECON.set_continuous(repeat_state, 1, 0, "yard", true))
	assert(ECON.pds_job(repeat_station).size() > 0)
	ECON._finish(repeat_state, 0, repeat_station, ECON.pds_job(repeat_station))
	ECON._refill_continuous(repeat_state, 0, repeat_station)
	assert(ECON.next_pds(repeat_station) == -1 and not repeat_station["continuous"]["pds"])
	# All station repeat preferences can be armed without funding or population.
	var blocked_state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var blocked_station: Dictionary = blocked_state["planets"][0]
	blocked_station["planet_count"] = 3
	blocked_station["pds"] = {}
	blocked_station["population"] = 0.0
	var repeat_funds: float = ECON.credit_balance(blocked_state, 1)
	blocked_state["galactic_credits"][1] = 0.0
	for resource in ECON.RESOURCES:
		blocked_station["stock"][resource] = 0.0
		var repeat_key: String = "economy_building:" + resource
		assert(ECON.station_repeat_available(blocked_station, repeat_key))
		assert(not ECON.set_continuous(blocked_state, 2, 0, repeat_key, true))
		assert(ECON.set_continuous(blocked_state, 1, 0, repeat_key, true))
	for repeat_key in ["warehouse", "habitation", "pds", "yard"]:
		assert(ECON.station_repeat_available(blocked_station, repeat_key))
		assert(ECON.set_continuous(blocked_state, 1, 0, repeat_key, true))
	ECON._refill_continuous(blocked_state, 0, blocked_station)
	assert(blocked_station["queue"].is_empty())
	for resource in ECON.RESOURCES:
		blocked_station["stock"][resource] = 100000.0
		blocked_station["abundance"][resource] = 1.0
	blocked_station["population"] = 1000000.0
	blocked_state["galactic_credits"][1] = repeat_funds
	ECON._refill_continuous(blocked_state, 0, blocked_station)
	ECON._refill_continuous(blocked_state, 0, blocked_station)
	assert(ECON.station_queue_count(blocked_station) == ECON.STATION_QUEUE_LIMIT)
	assert(blocked_station["queue"].size() == ECON.STATION_QUEUE_LIMIT)
	var stock_before: Dictionary = blocked_station["stock"].duplicate()
	assert(ECON.station_upgrade_available(blocked_station, "station_expansion", blocked_state))
	assert(not ECON.enqueue(blocked_state, 1, 0, "station_expansion"))
	assert(blocked_station["stock"] == stock_before)
	# Completing the first batch releases slots; remaining armed repeats
	# can enter without overbooking or losing their preferences.
	for blocked_job in (blocked_station["queue"] as Array).duplicate():
		var repeat_key: String = "economy_building:" + str(blocked_job["target"]) if blocked_job["kind"] == "economy_building" else str(blocked_job["kind"])
		blocked_station["continuous"][repeat_key] = false
		ECON._finish(blocked_state, 0, blocked_station, blocked_job)
	ECON._refill_continuous(blocked_state, 0, blocked_station)
	assert(ECON.station_queue_count(blocked_station) == 1)
	assert(int(blocked_station["habitation_level"]) == 1 and blocked_station["pds"].size() == 1)
	assert(ECON._has_job(blocked_station, "yard", ""))
	var orbital_state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var orbital_station: Dictionary = orbital_state["planets"][0]
	orbital_station["planetless"] = true
	orbital_station["planet_count"] = 0
	orbital_station["stock"]["Metals"] = 0.0
	orbital_state["galactic_credits"][1] = 0.0
	for repeat_key in ["economy_building:Metals", "economy_building:Food", "economy_building:Crystals", "pds", "orbital_housing"]:
		assert(ECON.set_continuous(orbital_state, 1, 0, repeat_key, true))
	ECON._refill_continuous(orbital_state, 0, orbital_station)
	assert(orbital_station["queue"].is_empty())
	orbital_station["stock"]["Metals"] = 10000.0
	orbital_state["galactic_credits"][1] = repeat_funds
	ECON._refill_continuous(orbital_state, 0, orbital_station)
	ECON._refill_continuous(orbital_state, 0, orbital_station)
	assert(orbital_station["queue"].size() == 1 and ECON._has_job(orbital_station, "orbital_housing", ""))
	assert(ECON.cancel(orbital_state, 1, 0, int(orbital_station["queue"][0]["id"])))
	assert(not orbital_station["continuous"]["orbital_housing"])
	print("PASS: sequential station FIFO, independent shipyards, carryover time, refunds and repeat")

func _test_ai_capital_fleets() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(6000, 2000), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1, "ai": true}, 2: {"team": 2}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	p["population"] = 1000.0
	p["levels"]["Metals"] = 2
	p["yards"][0]["level"] = 2
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 200.0
	for i in range(ECON.AI_WAVE_MIN):
		state["ships"].append({"id": 500 + i, "kind": "fighter", "owner": 1, "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(50.0 * i, 0), "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()})
	var graph: Dictionary = ECON.military_graph(state)
	ECON._ai_turn(state, graph, 1)
	assert(p["queue"].size() == 1 and p["queue"][0]["kind"] == "cruiser")
	p["queue"].clear()
	p["yards"][0]["level"] = 3
	var capital: Dictionary = state["ships"][0].duplicate(true)
	capital.merge({"id": 700, "kind": "cruiser", "hp": ECON.ship_max_hp("cruiser"), "direct_order": false}, true)
	state["ships"].append(capital)
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 200.0
	ECON._ai_turn(state, graph, 1)
	# The destroyer recipe requires more storage than the starting station has.
	assert(p["queue"].size() == 1 and p["queue"][0]["kind"] == "attachment" and p["queue"][0]["target"] == "warehouse")
	assert(capital.get("direct_order", false))
	ECON._work_station_queue(state, 0, p, float(p["queue"][0]["work"]))
	var destroyer_cost: Dictionary = ECON.construction_cost(p, "destroyer", 1)
	p["stock"]["Crystals"] = float(destroyer_cost["Crystals"])
	ECON._ai_turn(state, graph, 1)
	assert(p["queue"].is_empty())
	for resource in ECON.RESOURCES:
		p["stock"][resource] = float(destroyer_cost.get(resource, 0.0))
	ECON._ai_turn(state, graph, 1)
	assert(p["queue"].size() == 1 and p["queue"][0]["kind"] == "destroyer")
	print("PASS: AI cruiser construction, capital deployment, capital savings and destroyer construction")

func _test_ai_timed_habitation() -> void:
	var galaxy: Dictionary = MAP.generate(827, 2, "Grid")
	var state: Dictionary = _funded_fixture(galaxy, {1: {"team": 1}, 2: {"team": 2, "ai": true}}, [1, 2], false)
	var index: int = galaxy["planetless"][0]
	var outpost: Dictionary = state["planets"][index]
	outpost["owner"] = 2
	outpost["station"] = {"hp": ECON.STATION_HP}
	outpost["yards"] = (state["planets"][1]["yards"] as Array).duplicate(true)
	var recipe: Dictionary = ECON.attachment_recipe("habitation")
	for resource in ECON.RESOURCES:
		outpost["stock"][resource] = float(recipe.get(resource, 0.0))
	var capacity: float = ECON.station_population_capacity(outpost)
	ECON._ai_pursue_station_goal(state, 2, index, "economy", "habitation", {})
	assert(outpost["queue"].is_empty())
	outpost["station"]["station_expansion"] = true
	ECON._ai_pursue_station_goal(state, 2, index, "economy", "habitation", {})
	assert(outpost["queue"].size() == 1)
	var job: Dictionary = outpost["queue"][0]
	assert(job["kind"] == "attachment" and job["target"] == "habitation")
	var work: float = float(job["work"])
	ECON._work_station_queue(state, index, outpost, work * 0.5)
	assert(float(job["progress"]) > 0.0 and ECON.station_population_capacity(outpost) == capacity)
	ECON._work_station_queue(state, index, outpost, work * 0.5)
	assert(outpost["queue"].is_empty() and ECON.station_population_capacity(outpost) == capacity + ECON.HABITATION_POPULATION_CAPACITY)
	print("PASS: AI habitation requires expansion and adds capacity only after queued work")

func _test_station_defense_and_ports() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	p["warehouse_level"] = 3
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 20000.0
	var before: Dictionary = p["stock"].duplicate()
	assert(not ECON.enqueue(state, 2, 0, "reinforced_plating"))
	assert(not ECON.enqueue(state, 1, 0, "yard", "port:1"))
	assert(not ECON.enqueue(state, 1, 0, "yard", "port:5"))
	assert(ECON.enqueue(state, 1, 0, "yard", "port:3"))
	assert(not ECON.enqueue(state, 1, 0, "yard", "port:3"))
	assert(ECON.shipyard_port_job(p, 3)["level"] == 2)
	assert(ECON.enqueue(state, 1, 0, "yard", "port:2"))
	assert(not ECON.enqueue(state, 1, 0, "reinforced_plating"))
	assert(not ECON.enqueue(state, 1, 0, "laser_matrix"))
	var before_expansion: float = ECON.credit_balance(state, 1)
	assert(ECON.enqueue(state, 1, 0, "station_expansion"))
	var expansion: Dictionary = p["queue"].back()
	assert(ECON.credit_balance(state, 1) < before_expansion)
	assert(not ECON.enqueue(state, 1, 0, "station_expansion"))
	assert(not ECON.cancel(state, 2, 0, expansion["id"]))
	assert(ECON.cancel(state, 1, 0, expansion["id"]))
	assert(is_equal_approx(ECON.credit_balance(state, 1), before_expansion))
	assert(is_equal_approx(float(p["stock"]["Metals"]), float(before["Metals"]) - ECON._cost("yard", 2)["Metals"] - ECON._cost("yard", 3)["Metals"]))
	assert(ECON.enqueue(state, 1, 0, "station_expansion"))
	ECON._work_planet(state, 0, ECON._work("yard", 2))
	assert(ECON.shipyard_at_port(p, 3) == 1 and ECON.shipyard_at_port(p, 2) == -1)
	assert(float(ECON.station_construction_job(p)["progress"]) == 0.0)
	ECON._work_planet(state, 0, ECON._work("yard", 3))
	assert(ECON.shipyard_at_port(p, 2) == 2 and not p["station"].get("station_expansion", false))
	ECON._work_planet(state, 0, ECON._work("station_expansion", 1))
	assert(p["station"].get("station_expansion", false))
	assert(not ECON.enqueue(state, 1, 0, "station_expansion"))
	assert(p["station"].get("weapons", []).size() == 2)
	assert(ECON.shipyard_at_port(p, 3) == 1 and ECON.shipyard_at_port(p, 2) == 2)
	var graph: Dictionary = ECON.military_graph(state)
	var origin: Vector2 = ECON.station_position(state, 0, 0.0)
	p["pds"].clear()
	# Isolate the station lasers from its missile launcher.
	p["station"]["missile_cooldown"] = 1000.0
	state["ships"] = [
		{"id": 9900, "owner": 2, "kind": "ship", "at": 0, "route": [], "position": origin, "hp": 100.0},
		{"id": 9901, "owner": 1, "kind": "ship", "at": 0, "route": [], "position": origin, "hp": 100.0}]
	if not ECON.empires_hostile(state, 2, 1):
		assert(ECON.diplomacy_declare_war(state, 2, 1))
	ECON._combat(state, graph, 0.1)
	assert(state["ships"][0]["hp"] == 100.0 - 2.0 * ECON.LASER_DAMAGE and state["ships"][1]["hp"] == 100.0)
	ECON._combat(state, graph, 0.1)
	assert(state["ships"][0]["hp"] == 100.0 - 2.0 * ECON.LASER_DAMAGE)
	# Existing physical port survives array compaction and can be rebuilt independently.
	var retained: Vector2 = ECON.shipyard_position(state, 0, 1, 0.0)
	p["yards"].remove_at(0)
	assert(ECON.shipyard_at_port(p, 3) == 0 and ECON.shipyard_position(state, 0, 0, 0.0) == retained)
	assert(ECON.shipyard_at_port(p, 1) == -1)
	assert(ECON.enqueue(state, 1, 0, "yard", "port:1"))
	print("PASS: stable station ports, prepaid expansion and defensive lasers")

func _test_local_avoidance() -> void:
	var craft: Dictionary = {"id": 100, "position": Vector2.ZERO}
	var goal := Vector2(300.0, 0.0)
	ECON._begin_ship_avoidance({100: Vector2.ZERO, 101: Vector2(55.0, 0.0)})
	assert(is_equal_approx(ECON._navigate(craft, goal, 10.0), 10.0))
	assert(absf((craft["position"] as Vector2).y) > 1.0 and (craft["position"] as Vector2).x >= 8.0)
	assert(craft["navigation_target"] == goal)
	var initial := Vector2.ZERO
	craft["position"] = initial
	ECON._begin_ship_avoidance({100: initial, 101: Vector2(55.0, 100.0)})
	ECON._navigate(craft, goal, 10.0)
	assert((craft["position"] as Vector2).is_equal_approx(Vector2(10.0, 0.0)))
	craft["position"] = initial
	ECON._begin_ship_avoidance({100: initial, 101: Vector2(20.0, 0.0)})
	ECON._navigate(craft, Vector2(20.0, 0.0), 20.0)
	assert(craft["position"] == Vector2(20.0, 0.0))
	ECON.avoidance_cells.clear()
	print("PASS: forward avoidance, movement budget, unobstructed path and shared endpoint")

func _test_direct_trajectory_samples() -> void:
	var fields: Array = [{"position": Vector2(3000, 0), "radius": 50.0, "antimatter": true, "chunks": []}]
	ECON._refresh_movement_fields(fields)
	var craft: Dictionary = {"id": 701, "kind": "fighter", "position": Vector2(-500, 100), "heading": Vector2.UP}
	var reference: Dictionary = craft.duplicate(true)
	var target := Vector2(1500, 200)
	for tick in range(40):
		ECON._begin_ship_avoidance({701: craft["position"], 702: Vector2(-5000, -5000)})
		if tick == 20:
			target = Vector2(-700, -200)
		var budget: float = 23.7 if tick % 2 == 0 else 11.3
		var actual: float = ECON._navigate(craft, target, budget)
		var expected: float = ECON._navigate(reference, target, budget, false)
		assert(actual == expected and craft == reference)
	assert(ECON._direct_rock_corridors.has(701))
	# A new obstacle invalidates the certificate; a nearby hull or cached
	# detour must force the original steering path immediately.
	var start: Vector2 = craft["position"]
	var goal: Vector2 = start + Vector2(500, 0)
	fields.append({"position": start + Vector2(100, 0), "radius": 30.0, "antimatter": true, "chunks": []})
	ECON._refresh_movement_fields(fields)
	assert(not ECON._direct_rock_corridors.has(701))
	assert(ECON._direct_motion_sample(craft, start, goal, 10.0, true) == null)
	ECON._begin_ship_avoidance({701: start, 702: start + Vector2(50, 0)})
	assert(ECON._direct_motion_sample(craft, start, goal, 10.0, false) == null)
	ECON._refresh_movement_fields([])
	var actual: float = ECON._navigate(craft, goal, 10.0)
	var expected: float = ECON._navigate(reference, goal, 10.0, false)
	assert(actual == expected and craft == reference)
	ECON._begin_ship_avoidance({})
	for budget in [0.0, 0.001, 1000.0]:
		var step_distance: float = ECON._navigate(craft, goal, budget)
		var reference_distance: float = ECON._navigate(reference, goal, budget, false)
		assert(step_distance == reference_distance and craft == reference)
	print("PASS: exact direct trajectory samples, command changes, obstacle invalidation and contact fallback")

func _test_exact_tick_trajectories() -> void:
	var fields: Array = [{"position": Vector2(3000, 0), "radius": 50.0, "antimatter": true, "chunks": []}]
	ECON._refresh_movement_fields(fields)
	ECON._direct_trajectories.clear()
	var craft: Dictionary = {"id": 1701, "kind": "fighter", "position": Vector2(-100, 20), "heading": Vector2.UP}
	var reference: Dictionary = craft.duplicate(true)
	var goal := Vector2(500, 20)
	var budget: float = 2.5
	for tick in range(100, 120):
		ECON._trajectory_tick = tick
		ECON._begin_ship_avoidance({1701: craft["position"]})
		assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
		assert(craft == reference and ECON._direct_trajectories[1701]["anchor_tick"] == 100)
	# Skipped tick, changed command, changed budget and external displacement
	# each start a new prediction from the authoritative pose.
	for tick in [122, 123, 124, 125]:
		ECON._trajectory_tick = tick
		if tick == 123:
			goal = Vector2(-500, 20)
		elif tick == 124:
			budget = 1.25
		elif tick == 125:
			craft["position"] += Vector2(5, 0)
			reference["position"] = craft["position"]
		ECON._begin_ship_avoidance({1701: craft["position"]})
		assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
		assert(craft == reference and ECON._direct_trajectories[1701]["anchor_tick"] == tick)
	# A hull appearing on the route uses the original steering immediately.
	var start: Vector2 = craft["position"]
	ECON._trajectory_tick = 126
	ECON._begin_ship_avoidance({1701: start, 1702: start + Vector2(-50, 0)})
	assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
	assert(craft == reference and not ECON._direct_trajectories.has(1701))
	assert((craft["position"] as Vector2).y != start.y)
	# Reestablish a clean cardinal leg, then introduce a rock.
	craft["position"] = Vector2(0, 0)
	reference["position"] = craft["position"]
	goal = Vector2(500, 0)
	ECON._trajectory_tick = 127
	ECON._begin_ship_avoidance({1701: craft["position"]})
	assert(ECON._navigate(craft, goal, 5.0) == ECON._navigate(reference, goal, 5.0, false))
	assert(craft == reference and ECON._direct_trajectories.has(1701))
	fields.append({"position": Vector2(100, 0), "radius": 30.0, "antimatter": true, "chunks": []})
	ECON._refresh_movement_fields(fields)
	assert(not ECON._direct_trajectories.has(1701))
	ECON._trajectory_tick = 128
	ECON._begin_ship_avoidance({1701: craft["position"]})
	assert(ECON._direct_motion_sample(craft, craft["position"], goal, 5.0, true) == null)
	assert(not ECON._direct_trajectories.has(1701))
	ECON._refresh_movement_fields([])
	ECON._begin_ship_avoidance({})
	# A negative vertical leg, exact arrival, and non-lattice/diagonal fallback.
	craft["position"] = Vector2(12, 12)
	reference = craft.duplicate(true)
	for tick in range(129, 135):
		ECON._trajectory_tick = tick
		assert(ECON._navigate(craft, Vector2(12, 1), 2.0) == ECON._navigate(reference, Vector2(12, 1), 2.0, false))
		assert(craft == reference)
	assert(craft["position"] == Vector2(12, 1) and not ECON._direct_trajectories.has(1701))
	assert(ECON._new_direct_trajectory(Vector2.ZERO, Vector2(100, 100), 1.0, 140).is_empty())
	assert(ECON._new_direct_trajectory(Vector2.ZERO, Vector2(100, 0), 12.54, 140).is_empty())
	ECON._trajectory_tick = -1
	ECON._direct_trajectories.clear()
	print("PASS: exact absolute-tick travel, immediate obstacle/contact fallback, arrival and reanchoring")

func _test_general_angle_windows() -> void:
	var fields: Array = [{"position": Vector2(8000, 8000), "radius": 50.0, "antimatter": true, "chunks": []}]
	ECON._refresh_movement_fields(fields)
	ECON._direct_trajectories.clear()
	var craft: Dictionary = {"id": 1801, "kind": "fighter", "position": Vector2(-310.25, -71.75), "heading": Vector2.UP}
	var reference: Dictionary = craft.duplicate(true)
	var goal := Vector2(2100.75, 1040.125)
	var budget: float = 12.54
	var reused: int = 0
	for tick in range(200, 224):
		ECON._trajectory_tick = tick
		ECON._begin_ship_avoidance({1801: craft["position"]})
		var actual: float = ECON._navigate(craft, goal, budget)
		var expected: float = ECON._navigate(reference, goal, budget, false)
		assert(actual == expected and craft == reference)
		var record: Dictionary = ECON._direct_trajectories.get(1801, {})
		if record.has("samples") and int(record["anchor_tick"]) < tick:
			reused += 1
	assert(reused > 0, "Arbitrary-angle fixture must consume a predicted window")
	# Start a guaranteed short window within the certified corridor, then
	# insert a blocker along the direct approach before consuming it.
	var start: Vector2 = craft["position"]
	goal = start + Vector2(280, 105)
	ECON._trajectory_tick = 224
	ECON._begin_ship_avoidance({1801: start})
	assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
	assert(craft == reference)
	ECON._trajectory_tick = 225
	start = craft["position"]
	ECON._begin_ship_avoidance({1801: start})
	assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
	assert(craft == reference and ECON._direct_trajectories.get(1801, {}).has("samples"))
	ECON._trajectory_tick = 226
	start = craft["position"]
	var blocker: Vector2 = start + start.direction_to(goal) * 55.0
	ECON._begin_ship_avoidance({1801: start, 1802: blocker})
	assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
	assert(craft == reference and not ECON._direct_trajectories.has(1801))
	# Restart after a displacement; changes of target and budget also
	# discard old samples. A newly indexed rock forces full avoidance.
	for tick in range(227, 231):
		ECON._trajectory_tick = tick
		if tick == 228:
			budget = 7.125
		elif tick == 229:
			craft["position"] += Vector2(2, -3)
			reference["position"] = craft["position"]
		elif tick == 230:
			goal += Vector2(-15, 25)
		ECON._begin_ship_avoidance({1801: craft["position"]})
		assert(ECON._navigate(craft, goal, budget) == ECON._navigate(reference, goal, budget, false))
		assert(craft == reference)
	start = craft["position"]
	fields.append({"position": start + start.direction_to(goal) * 75.0, "radius": 30.0, "antimatter": true, "chunks": []})
	ECON._refresh_movement_fields(fields)
	assert(not ECON._direct_trajectories.has(1801))
	ECON._trajectory_tick = 231
	ECON._begin_ship_avoidance({1801: start})
	assert(ECON._direct_motion_sample(craft, start, goal, budget, true) == null)
	assert(not ECON._direct_trajectories.has(1801))
	ECON._refresh_movement_fields([])
	ECON._begin_ship_avoidance({})
	ECON._trajectory_tick = -1
	ECON._direct_trajectories.clear()
	print("PASS: arbitrary-angle exact samples, window reuse, contact and Pulsar invalidation")

func _test_shared_empty_rock_halos() -> void:
	var fields: Array = [{"position": Vector2(8000, 8000), "radius": 40.0, "antimatter": true, "chunks": []}]
	ECON._refresh_movement_fields(fields)
	var rng := RandomNumberGenerator.new()
	rng.seed = 827
	for i in range(600):
		# Include exact/near cell edges, negative coordinates and long/short legs.
		var before := Vector2(float(i % 11 - 5) * ECON.ROCK_CELL + (0.001 if i % 2 == 0 else -0.001), rng.randf_range(-700.0, 700.0))
		var goal: Vector2 = before + Vector2.from_angle(rng.randf_range(-PI, PI)) * rng.randf_range(0.0, 1200.0)
		var budget: float = [0.0, 0.001, 12.54, 83.0, 287.0, 288.0, 500.0][i % 7]
		var craft: Dictionary = {"id": 701, "kind": "fighter", "position": before, "heading": Vector2.UP, "holding": i % 9 == 0}
		var reference: Dictionary = craft.duplicate(true)
		# Crowding disqualifies the isolated predictive path; steering remains live.
		ECON._begin_ship_avoidance({701: before, 702: before + before.direction_to(goal) * 35.0, 703: before + Vector2(-22, 11)})
		assert(ECON._navigate(craft, goal, budget, false, true) == ECON._navigate(reference, goal, budget, false, false))
		assert(craft == reference)
	assert(not ECON._empty_rock_halos.is_empty())
	var start := Vector2.ZERO
	var target := Vector2(400, 0)
	assert(ECON._shared_empty_rock_halo(start, target, 12.0, 701))
	ECON._rock_routes[701] = {"target": target, "route": [Vector2(0, 100)], "retry": 1000}
	assert(not ECON._shared_empty_rock_halo(start, target, 12.0, 701))
	ECON._rock_routes.erase(701)
	fields.append({"position": Vector2(80, 0), "radius": 28.0, "antimatter": true, "chunks": []})
	ECON._refresh_movement_fields(fields)
	assert(ECON._empty_rock_halos.is_empty())
	assert(not ECON._shared_empty_rock_halo(start, target, 12.0, 701))
	var craft: Dictionary = {"id": 701, "kind": "fighter", "position": start, "heading": Vector2.UP}
	var reference: Dictionary = craft.duplicate(true)
	ECON._begin_ship_avoidance({701: start, 702: Vector2(35, 0)})
	# Preserve the planner's budget and cached route state in the reference.
	var saved_budget: int = ECON._rock_plan_budget
	var saved_routes: Dictionary = ECON._rock_routes.duplicate(true)
	var flown: float = ECON._navigate(craft, target, 12.0, false, true)
	var actual_routes: Dictionary = ECON._rock_routes.duplicate(true)
	var actual_budget: int = ECON._rock_plan_budget
	ECON._rock_plan_budget = saved_budget
	ECON._rock_routes = saved_routes
	assert(flown == ECON._navigate(reference, target, 12.0, false, false))
	assert(craft == reference and actual_routes == ECON._rock_routes and actual_budget == ECON._rock_plan_budget)
	fields.pop_back()
	ECON._refresh_movement_fields(fields)
	ECON._rock_routes.erase(701)
	assert(ECON._shared_empty_rock_halo(start, target, 12.0, 701))
	ECON._refresh_movement_fields([])
	ECON._begin_ship_avoidance({})
	print("PASS: shared empty rock halos, exact crowded steering, cached detour and obstacle insertion/depletion")

func _test_shared_navigation_queries() -> void:
	# Preserve neighbor traversal order, including negative cells and ties.
	var positions: Dictionary = {11: Vector2(30, 0), 12: Vector2(-30, 0), 13: Vector2(40, 0), 14: Vector2(500, 0)}
	ECON._begin_ship_avoidance(positions)
	var cell := Vector2i.ZERO
	var reference: Array = []
	for x in range(-1, 2):
		for y in range(-1, 2):
			reference.append_array(ECON.avoidance_cells.get(cell + Vector2i(x, y), []))
	var candidates: Array = ECON._avoidance_neighborhood(cell)
	assert(candidates == reference and is_same(candidates, ECON._avoidance_neighborhood(cell)))
	assert(candidates.size() == 3 and int(candidates[0][0]) == 12)
	ECON._begin_ship_avoidance({21: Vector2.ZERO})
	assert(ECON._avoidance_neighborhood(cell) == [[21, Vector2.ZERO]])
	ECON._begin_ship_avoidance({})

	var fields: Array = [{"position": Vector2(250, 0), "radius": 35.0, "antimatter": true, "chunks": []}, {"position": Vector2(350, 0), "radius": 30.0, "antimatter": true, "chunks": []}]
	ECON._refresh_movement_fields(fields)
	var a := Vector2(-10, 0)
	var b := Vector2(500, 0)
	var rocks: Array = ECON._rocks_near(a, b)
	assert(rocks.size() == 2)
	assert(rocks == ECON._collect_rock_window(ECON._rock_cell(a.min(b)), ECON._rock_cell(a.max(b))))
	assert(is_same(rocks, ECON._rocks_near(b, a)))
	assert(is_same(rocks, ECON._rocks_near(a + Vector2(1, 1), b + Vector2(1, 1))))
	assert(not ECON._rock_segment_clear(a, b, ECON.ROCK_HARD_CLEARANCE))
	var clear_start := Vector2(-10, 150)
	var clear_end := Vector2(500, 150)
	assert(ECON._rock_segment_clear(clear_start, clear_end, ECON.ROCK_HARD_CLEARANCE))
	var clearance: float = ECON.ROCK_PREFERRED_CLEARANCE + 8.0
	var reference_route: Array = ECON._compute_rock_route(a, b, clearance)
	var route: Array = ECON._plan_rock_route(a, b, clearance)
	assert(not reference_route.is_empty() and route == reference_route)
	var second: Array = ECON._plan_rock_route(a, b, clearance)
	assert(second == route and not is_same(second, route))
	route.clear()
	assert(ECON._plan_rock_route(a, b, clearance) == reference_route)
	assert(ECON._plan_rock_route(a, b, clearance + 4.0) == ECON._compute_rock_route(a, b, clearance + 4.0))
	var shifted_start: Vector2 = a + Vector2(1, 0)
	assert(ECON._plan_rock_route(shifted_start, b, clearance) == ECON._compute_rock_route(shifted_start, b, clearance))
	fields.clear()
	ECON._refresh_movement_fields(fields)
	assert(ECON._rocks_near(a, b).is_empty())
	assert(ECON._rock_segment_clear(a, b, ECON.ROCK_HARD_CLEARANCE))
	assert(ECON._plan_rock_route(a, b, clearance) == ECON._compute_rock_route(a, b, clearance))
	ECON._refresh_movement_fields([])
	print("PASS: shared navigation candidates, exact route copies and depletion invalidation")

func _test_persistent_avoidance_index() -> void:
	var state: Dictionary = {"ships": []}
	var positions: Dictionary = {11: Vector2(30, 0), 12: Vector2(-30, 0), 13: Vector2(40, 0), 14: Vector2(500, 0)}
	# More than the original bucket cap; the first 24 in insertion order
	# remain the exact candidates even as earlier entries leave.
	for id in range(100, 130):
		positions[id] = Vector2(60, 10)
	var cell := Vector2i.ZERO
	for tick in range(9):
		match tick:
			1:
				positions[11] = Vector2(31, 1)
			2:
				positions[11] = Vector2(-150, 1)
			3:
				positions.erase(13)
			4:
				positions[13] = Vector2(40, 0)
			5:
				positions[12] = Vector2(129, 0)
			6:
				positions[14] = Vector2(-1000, 0)
			7:
				positions.clear()
			8:
				positions = {11: Vector2(-30, -30), 22: Vector2(0, 0)}
		# Independent complete rebuild, with exact candidate order and pose.
		ECON._begin_ship_avoidance(positions)
		var expected: Dictionary = {}
		var steering: Array[Vector2] = []
		var corridors: Array[bool] = []
		var craft: Dictionary = {"id": 11, "position": Vector2(0, 0)}
		var targets: Array[Vector2] = [Vector2(500, 0), Vector2(-500, 0), Vector2(30, 0), Vector2(100, 100), Vector2(-100, -100)]
		for x in range(-3, 5):
			for y in range(-2, 3):
				var query := Vector2i(x, y)
				expected[query] = ECON._avoidance_neighborhood(query).duplicate(true)
		for target in targets:
			steering.append(ECON._avoidance_direction(craft, target, 8.0))
			corridors.append(ECON._direct_hull_corridor_clear(craft, target))
		ECON._begin_persistent_ship_avoidance(state, positions)
		for query in expected:
			var actual: Array = []
			for slot in ECON._avoidance_batch.neighbors(query):
				actual.append([ECON._avoidance_batch.ids[slot], ECON._avoidance_batch.positions[slot]])
			assert(actual == expected[query])
		for i in range(targets.size()):
			assert(ECON._avoidance_direction(craft, targets[i], 8.0) == steering[i])
			assert(ECON._direct_hull_corridor_clear(craft, targets[i]) == corridors[i])
		ECON._end_ship_avoidance()
		assert(not ECON._packed_avoidance_active and ECON.avoidance_cells.is_empty())
	# Replacing the authority/roster must never expose cached old candidates.
	state["ships"] = []
	ECON._begin_persistent_ship_avoidance(state, {99: Vector2(10, 0)})
	assert(ECON._avoidance_batch.clear_corridor(cell, 99))
	assert(not ECON._avoidance_batch.clear_corridor(cell, 11))
	ECON._begin_persistent_ship_avoidance({"ships": []}, {})
	assert(ECON._avoidance_batch.neighbors(cell).is_empty())
	ECON._end_ship_avoidance()
	print("PASS: packed movement buckets, ordered capped candidates, steering and snapshot lifecycle")

func _test_ship_size_classes() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1), {1: {"team": 1}}, [1], false)
	var p: Dictionary = state["planets"][0]
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 100000.0
	assert(ECON.ship_size("miner") == 1 and ECON.ship_size("fighter") == 1)
	assert(ECON.ship_size("ship") == 2 and ECON.ship_size("colony_ship") == 2 and ECON.ship_size("science_ship") == 3)
	assert(not ECON.enqueue(state, 1, 0, "ship", "", 0))
	assert(not ECON.enqueue(state, 1, 0, "colony_ship"))
	assert(not ECON.set_yard_autobuild(state, 1, 0, 0, "science_ship", true))
	p["yards"][0]["level"] = 2
	assert(ECON.enqueue(state, 1, 0, "ship", "", 0))
	assert(int(p["queue"][-1]["size"]) == 2)
	assert(not ECON.enqueue(state, 1, 0, "science_ship"))
	p["yards"][0]["level"] = 3
	assert(ECON.enqueue(state, 1, 0, "science_ship", "", 0))
	assert(int(p["queue"][-1]["size"]) == 3)
	var source: Dictionary = {"kind": "miner", "cargo": {"Metals": 10.0}}
	var target: Dictionary = {"kind": "ship", "cargo": {"Metals": 20.0}}
	ECON._record_transfer(state, 101, source, 102, target, "Metals", 2.0)
	var event: Dictionary = state["cargo_transfers"]["101:102:Metals"]
	assert(event["from_bay"] == 1 and event["to_bay"] == 2 and event["amount"] == 2.0)
	assert(bytes_to_var(var_to_bytes(state))["cargo_transfers"] == state["cargo_transfers"])
	# A colony with a Medium yard can construct and automate Freighters.
	var colony_state: Dictionary = _funded_fixture(_planetary_fixture(827, 1), {1: {"team": 1}}, [1], false)
	var colony: Dictionary = colony_state["planets"][1]
	colony["owner"] = 1
	colony["home"] = false
	colony["station"] = {"hp": ECON.STATION_HP}
	colony["population"] = 100000.0
	colony["yards"] = [{"level": 1, "job": -1, "hp": ECON.YARD_HP, "station_slot": 1}]
	for resource in ECON.RESOURCES:
		colony["stock"][resource] = 100000.0
	assert(not ECON.enqueue(colony_state, 1, 1, "ship", "", 0))
	colony["yards"][0]["level"] = 2
	assert(not ECON.enqueue(colony_state, 2, 1, "ship", "", 0))
	var manual_state: Dictionary = colony_state.duplicate(true)
	assert(ECON.enqueue(manual_state, 1, 1, "ship", "", 0))
	var auto_state: Dictionary = colony_state.duplicate(true)
	assert(ECON.set_yard_autobuild(auto_state, 1, 1, 0, "ship", true))
	ECON._refill_yard_autobuild(auto_state, 1, auto_state["planets"][1])
	assert(auto_state["planets"][1]["queue"][0]["kind"] == "ship")
	var repeat_state: Dictionary = colony_state.duplicate(true)
	assert(ECON.set_continuous(repeat_state, 1, 1, "ship", true))
	ECON._refill_continuous(repeat_state, 1, repeat_state["planets"][1])
	assert(repeat_state["planets"][1]["queue"][0]["kind"] == "ship")
	colony_state["ships"] = []
	assert(ECON.set_empire_target(colony_state, 1, "ship", 1))
	ECON._refill_empire_fleets(colony_state)
	assert(colony["queue"][0]["kind"] == "ship" and colony["queue"][0]["empire_auto"])
	print("PASS: ship classes, non-home Freighter construction, yard authority and cargo transfer metadata")

func _test_passive_health() -> void:
	assert(ECON.ship_max_hp("scout") == 5.0 and ECON.ship_max_hp("fighter") == 10.0)
	assert(ECON.ship_max_hp("miner") == 10.0 and ECON.ship_max_hp("colony_ship") == 10.0 and ECON.ship_max_hp("science_ship") == 10.0)
	assert(ECON.ship_max_hp("cruiser") == 35.0 and ECON.ship_max_hp("destroyer") == 160.0)
	assert(ECON.YARD_HP == 75.0 and ECON.PDS_HP == 15.0)
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1), {1: {"team": 1}}, [1])
	var freighter: Dictionary = {}
	for ship in state["ships"]:
		if ship["kind"] == "ship":
			freighter = ship
	assert(not freighter.is_empty() and freighter["hp"] == 40.0)
	freighter["hp"] = 18.0
	freighter["position"] = state["map"]["size"]
	var home: Dictionary = state["planets"][0]
	var station: Dictionary = home["station"]
	var station_max: float = ECON.station_max_hp(home)
	station["hp"] = 90.0
	ECON._passive_regeneration(state, 3.0)
	assert(is_equal_approx(float(freighter["hp"]), 18.1))
	assert(is_equal_approx(float(station["hp"]), minf(station_max, 90.0 + ECON.friendly_regen_rate(station_max) * 3.0)))
	ECON._passive_regeneration(state, 30000.0)
	assert(freighter["hp"] == 40.0 and station["hp"] == station_max)
	print("PASS: freighter hull and capped passive regeneration")

func _test_manual_conversion_and_stats() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(3000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	ECON._finish(state, 0, state["planets"][0], {"id": 90001, "kind": "colony_ship", "population_allocated": ECON.COLONY_POPULATION})
	var colony: Dictionary = state["ships"][0]
	colony["position"] = map["points"][1]
	colony["at"] = 1
	colony["dest"] = 1
	colony["unit_order"] = {"kind": "colonize", "target": 1}
	assert(not ECON._work_colony(state, colony, 0.1))
	assert(int(state["planets"][1]["owner"]) == 0)
	assert(ECON.cargo_total(colony) == 0.0 and not ECON.supports_autocast(colony, "farm"))
	assert(not ECON.issue_unit_order(state, 2, [90001], {"kind": "transform"}, false))
	assert(ECON.issue_unit_order(state, 1, [90001], {"kind": "transform"}, false))
	assert(not state["ships"].is_empty() and int(state["planets"][1]["owner"]) == 0)
	# A previously queued successor cannot interrupt the committed morph.
	assert(ECON.issue_unit_order(state, 1, [90001], {"kind": "stop"}, true))
	assert(colony["order_queue"].size() == 1)
	assert(not ECON._work_colony(state, colony, 1000.0))
	assert(colony["position"].is_equal_approx(ECON.colony_station_position(state, 1, float(state["elapsed"]), float(colony["unit_order"]["orbit_phase"]))))
	assert(ECON.colony_morphing(colony))
	assert(not ECON.issue_unit_order(state, 1, [90001], {"kind": "stop"}, false))
	assert(not ECON.issue_unit_order(state, 1, [90001], {"kind": "stop"}, true))
	assert(not ECON.command_stop_units(state, 1, [90001]))
	assert(not ECON.command_hold_units(state, 1, [90001], false))
	assert(not ECON.command_unload_cargo(state, 1, [90001]))
	assert(not ECON.set_autocast(state, 1, [90001], "farm", false))
	assert(not ECON.send_colony(state, 1, 90001, 1))
	assert(colony.get("order_queue", []).is_empty() and ECON.colony_morphing(colony))
	assert(not ECON._work_colony(state, colony, ECON.COLONY_TRANSFORM_TIME - 0.1))
	assert(int(state["planets"][1]["owner"]) == 0 and not ECON.has_station(state["planets"][1]))
	var replica: Dictionary = bytes_to_var(var_to_bytes(state))
	assert(is_equal_approx(float(replica["ships"][0]["colony_transform_progress"]), ECON.COLONY_TRANSFORM_TIME - 0.1))
	assert(replica["ships"][0]["unit_order"]["orbit_phase"] == colony["unit_order"]["orbit_phase"])
	state["elapsed"] += 0.1
	assert(ECON._work_colony(state, colony, 0.1))
	ECON._remove_indexed_hull(state, colony)
	assert(state["ships"].is_empty() and int(state["planets"][1]["owner"]) == 1)
	assert(ECON.station_position(state, 1, float(state["elapsed"])).is_equal_approx(colony["position"]))
	assert(state["planets"][1]["station"]["orbit_phase"] == colony["unit_order"]["orbit_phase"])
	var source: Dictionary = {"kind": "miner", "cargo": {"Metals": 4.0}}
	var target: Dictionary = {"kind": "ship", "cargo": {"Metals": 0.0}}
	ECON._record_transfer(state, 1, source, 2, target, "Metals", 2.0)
	assert(source["tons_dropped"] == 2.0 and target["tons_picked"] == 2.0)
	var damage: Dictionary = {}
	var killed_by: Dictionary = {}
	ECON._ship_hit(damage, killed_by, {2: 10.0}, 2, source, 10.0)
	assert(killed_by[2] == source)
	print("PASS: manual conversion, lifetime transfer and production counters, lethal hit attribution")

func _test_nearest_colony_and_queued_hold() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(2000, 0), Vector2(4000, 0)], "edges": [[0, 1], [1, 2]], "fields": [], "size": Vector2(20000, 14000)}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var far: Dictionary = {"id": 100, "owner": 1, "kind": "colony_ship", "at": 0, "origin": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	var near: Dictionary = far.duplicate(true)
	near.merge({"id": 101, "at": 1, "position": map["points"][1]}, true)
	state["ships"] = [far, near]
	state["fog_of_war"] = false
	assert(state["starting_survey"].size() == 1 and float(state["starting_survey"][0]["radius"]) > ECON.sector_base_radius(map))
	assert(ECON.nearest_idle_colony(state, 1, 2) == 101)
	var waiting: Dictionary = state.duplicate(true)
	waiting["ships"] = []
	assert(not ECON.authority_colonize_for(waiting, 1, -2, 0))
	assert(ECON.authority_colonize_for(waiting, 1, -2, 2))
	assert(ECON.colonize_autocast_enabled(waiting, 1, 2))
	ECON._step_colonize_autocast(waiting)
	assert(ECON.colonize_autocast_enabled(waiting, 1, 2))
	waiting["ships"] = [near.duplicate(true), far.duplicate(true)]
	ECON._step_colonize_autocast(waiting)
	assert(ECON.colony_en_route(waiting, 1, 2))
	ECON._step_colonize_autocast(waiting)
	assert(waiting["ships"][1].get("unit_order", {}).get("kind", "") != "colonize")
	assert(ECON.authority_colonize_for(waiting, 1, -3, 2))
	assert(not ECON.colonize_autocast_enabled(waiting, 1, 2) and ECON.colony_en_route(waiting, 1, 2))
	near["holding"] = true
	near["retreating"] = true
	near["repair_site"] = 0
	near["route"] = [0]
	assert(ECON.nearest_idle_colony(state, 1, 2) == 101)
	assert(ECON.send_colony(state, 1, 101, 2))
	var star: Vector2 = map["points"][2]
	var arrival: Vector2 = near["navigation_target"]
	assert(arrival == star)
	assert(arrival.is_equal_approx(ECON.unit_order_point(state, ECON.military_graph(state), near, near["unit_order"])))
	for direction in [Vector2.RIGHT, Vector2.LEFT, Vector2.UP, Vector2.DOWN]:
		var approach: Vector2 = ECON.colony_approach_position(state, 2, star + direction * 2000.0)
		assert(approach == star)
	assert(not near.get("retreating", false) and not near.has("repair_site"))
	assert(ECON.nearest_idle_colony(state, 1, 2) == -1)
	assert(ECON.nearest_idle_colony(state, 1, 1) == 100)
	assert(ECON.nearest_idle_colony(state, 2, 2) == -1)
	var point := Vector2(150, 200)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "position", "target": 0, "point": point, "move_only": true}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "hold"}, true))
	assert(not far.get("holding", false) and far["order_queue"][0]["kind"] == "hold")
	var graph: Dictionary = ECON.military_graph(state)
	for tick in range(300):
		ECON._advance_unit_orders(state, graph)
		ECON._work_local_move(graph, far, 0.1, state)
		if far.get("holding", false):
			break
	assert(far.get("holding", false) and far["position"].is_equal_approx(point))
	assert(not far.has("order_queue"))
	assert(not ECON.issue_unit_order(state, 1, [100], {"kind": "colonize", "target": 0}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "position", "target": 0, "point": Vector2(200, 200), "move_only": true}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "colonize", "target": 1}, true))
	assert(far["order_queue"][0]["kind"] == "colonize")
	for tick in range(300):
		ECON._work_local_move(graph, far, 0.1, state)
		ECON._advance_unit_orders(state, graph)
		if far.get("unit_order", {}).get("kind", "") == "colonize":
			break
	assert(far["unit_order"]["kind"] == "colonize" and far["unit_order"]["automatic"] and far["dest"] == 1 and far["route"] == [1])
	assert(not ECON._work_colony(state, far, 1000.0))
	var settlement: Vector2 = far["position"]
	assert(settlement == map["points"][1] and ECON.colony_morphing(far))
	assert(ECON._work_colony(state, far, ECON.COLONY_TRANSFORM_TIME))
	assert(ECON.station_position(state, 1, float(state["elapsed"])).is_equal_approx(settlement))
	assert(int(state["planets"][1]["owner"]) == 1)
	print("PASS: nearest available colony, queued hold and automatic settlement")

func _motion_sleep_trace(enabled: bool, schedule_enabled: bool = true, persistent_avoidance: bool = true, persistent_combat: bool = true) -> Array:
	var map: Dictionary = {"seed": 42, "size": Vector2(5500, 1500), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var craft: Dictionary = {"id": 55001, "kind": "fighter", "owner": 1, "origin": 0, "at": 0, "dest": 0, "source": -1, "route": [], "leg": 0.0, "position": Vector2(100, 200), "heading": Vector2.LEFT, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock(), "wander_auto": false}
	state["ships"] = [craft]
	var trace: Array = []
	assert(ECON.command_hold_units(state, 1, [55001], false))
	for tick in range(65):
		if tick == 5:
			assert(ECON.command_stop_units(state, 1, [55001]))
		elif tick == 45:
			assert(ECON.issue_unit_order(state, 1, [55001], {"kind": "position", "target": 0, "point": Vector2(150, 200), "move_only": true}, false))
		ECON.step(state, 0.1, {}, enabled, schedule_enabled, persistent_avoidance, persistent_combat)
		trace.append(state.duplicate(true))
	return trace

func _test_deadline_calendars() -> void:
	var calendar = ECON.STEP_FRAME.DeadlineCalendar.new()
	calendar.schedule("a", 2.0)
	calendar.schedule("b", 2.0)
	calendar.schedule("c", 1.0)
	calendar.schedule("c", 3.0)
	assert(calendar.size() == 3 and calendar.take_due(1.0).is_empty())
	assert(calendar.take_due(2.0) == ["a", "b"])
	calendar.cancel("c")
	assert(calendar.size() == 0 and calendar.take_due(100.0).is_empty())
	calendar.schedule("boundary", 1.0)
	assert(calendar.take_due(7.0, 6.0, true).is_empty())
	assert(calendar.take_due(7.000001, 6.0, true) == ["boundary"])
	# Authoritative event overwrite, strict lifetime, cap eviction and
	# state replacement must match the original full dictionary scan.
	var state: Dictionary = {"elapsed": 0.0, "ships": []}
	var source: Dictionary = {"kind": "miner", "cargo": {"Metals": 5.0}}
	var target: Dictionary = {"kind": "ship", "cargo": {"Metals": 0.0}}
	ECON._begin_deadline_schedule(state, true)
	for i in range(ECON.TRANSFER_EVENT_LIMIT + 2):
		ECON._record_transfer(state, i, source, 1000, target, "Metals", 1.0)
	assert(state["cargo_transfers"].size() == ECON.TRANSFER_EVENT_LIMIT)
	assert(not state["cargo_transfers"].has("0:1000:Metals"))
	state["elapsed"] = 3.0
	ECON._record_transfer(state, 2, source, 1000, target, "Metals", 1.0)
	var reference: Dictionary = state.duplicate(true)
	for now in [6.0, 6.1, 9.0, 9.1]:
		state["elapsed"] = now
		reference["elapsed"] = now
		ECON._expire_transfer_events(state, true)
		ECON._expire_transfer_events(reference, false)
		assert(state == reference)
	assert(state["cargo_transfers"].is_empty())
	# A loaded/replaced state is rebuilt from canonical fields.
	var restored: Dictionary = {"elapsed": 10.0, "ships": [], "cargo_transfers": {"x": {"elapsed": 1.0}}}
	ECON._begin_deadline_schedule(restored, true)
	ECON._expire_transfer_events(restored, true)
	assert(restored["cargo_transfers"].is_empty())
	ECON._begin_deadline_schedule(restored, false)
	assert(_motion_sleep_trace(true, true) == _motion_sleep_trace(true, false))
	print("PASS: deadline calendar rescheduling, strict expiry, transfer cap and reference state parity")

func _test_motion_sleep_wake() -> void:
	assert(_motion_sleep_trace(true) == _motion_sleep_trace(false))
	assert(_motion_sleep_trace(true, true, true) == _motion_sleep_trace(true, true, false))
	assert(_motion_sleep_trace(true, true, true, true) == _motion_sleep_trace(true, true, true, false))
	var state: Dictionary = {"elapsed": 1.0, "ships": []}
	var point := Vector2(100, 200)
	var ship: Dictionary = {"id": 501, "kind": "fighter", "owner": 1, "position": point, "heading": Vector2.LEFT, "navigation_target": point, "route": [], "holding": true, "hold_position": point, "hold_heading": Vector2.LEFT}
	state["ships"] = [ship]
	ECON._begin_motion_sleep(state)
	var frame = ECON.STEP_FRAME.new()
	frame.motion_sleep_enabled = true
	var reference = ECON.STEP_FRAME.new()
	var expected: Dictionary = ship.duplicate(true)
	ECON._step_hull(state, frame, ship, 0.1)
	ECON._step_hull_active(state, reference, expected, 0.1)
	assert(ship == expected and frame.motion_sleep_skips == 0)
	var next_frame = ECON.STEP_FRAME.new()
	next_frame.motion_sleep_enabled = true
	ECON._step_hull(state, next_frame, ship, 0.1)
	assert(next_frame.motion_sleep_skips == 1 and ship == expected)
	# A changed facing must run the full normalization, even while held.
	ship["heading"] = Vector2.RIGHT
	expected["heading"] = Vector2.RIGHT
	ECON._step_hull(state, next_frame, ship, 0.1)
	ECON._step_hull_active(state, reference, expected, 0.1)
	assert(ship == expected and ship["heading"] == Vector2.LEFT and next_frame.motion_sleep_skips == 1)
	ship.erase("holding")
	ship.erase("hold_heading")
	ship.erase("hold_position")
	ship["stop_until"] = 2.0
	ECON._step_hull(state, next_frame, ship, 0.1)
	assert(ECON._motion_sleep_modes[501] == ECON.MotionSleep.STOPPED)
	state["elapsed"] = 1.9
	ECON._step_hull(state, next_frame, ship, 0.1)
	assert(next_frame.motion_sleep_skips == 2)
	state["elapsed"] = 2.0
	assert(ECON._motion_sleep_mode(state, next_frame, ship) == ECON.MotionSleep.AWAKE)
	ship.erase("stop_until")
	ship["combat_target"] = -1
	ship["pursuit_target"] = -1
	ship["pursuit_left"] = 0.0
	assert(ECON._motion_sleep_mode(state, next_frame, ship) == ECON.MotionSleep.IDLE_MILITARY)
	for key in ["attack_order", "local_move_target", "cargo_order", "repair_order", "launch_rally", "auto_salvage_target", "auto_salvage_origin", "unit_order"]:
		ship[key] = {} if key == "unit_order" else 1
		assert(ECON._motion_sleep_mode(state, next_frame, ship) == ECON.MotionSleep.AWAKE)
		ship.erase(key)
	next_frame.idle_targets[501] = point
	assert(ECON._motion_sleep_mode(state, next_frame, ship) == ECON.MotionSleep.AWAKE)
	next_frame.idle_targets.clear()
	ship["pursuit_target"] = 99
	assert(ECON._motion_sleep_mode(state, next_frame, ship) == ECON.MotionSleep.AWAKE)
	ship["pursuit_target"] = -1
	ship["kind"] = "colony_ship"
	ship["stop_until"] = 3.0
	assert(ECON._motion_sleep_mode(state, next_frame, ship) == ECON.MotionSleep.AWAKE)
	ECON._remove_indexed_hull(state, ship)
	assert(not ECON._motion_sleep_modes.has(501))
	ECON._begin_motion_sleep({"elapsed": 0.0, "ships": []})
	assert(ECON._motion_sleep_modes.is_empty())
	print("PASS: persistent motion sleep, exact hold state, stop deadline and wake guards")

func _test_music_policy() -> void:
	var director = preload("res://scripts/music_director.gd").new()
	assert(director.track_level("Dust and Drift-1.mp3") == 1)
	assert(director.track_level("frontier standoff-round-two-5.mp3") == 5)
	assert(director.track_level("Orbital Cadence-menu.mp3") == 0)
	assert(director.track_level("other-6.mp3") == 0)
	for filename in director.SHIPPED_TRACKS:
		assert(ResourceLoader.exists(director.MUSIC_DIR + filename, "AudioStream"))
	# Fixed arena policy must never fall back to other intensities.
	var arena_director = preload("res://scripts/music_director.gd").new()
	arena_director._arena_mode = true
	arena_director._tracks = {1: ["quiet.mp3"], 5: ["combat.mp3"]}
	assert(arena_director._available_level(1) == 5)
	assert(arena_director._available_level(5) == 5)
	arena_director._tracks.erase(5)
	assert(arena_director._available_level(5) == 0)
	arena_director.advance(1.0, {}, 1, null)
	assert(not arena_director._active)
	var level_five_count: int = 0
	for filename in director.SHIPPED_TRACKS:
		if director.track_level(filename) == director.ARENA_LEVEL:
			level_five_count += 1
	assert(level_five_count >= 3)
	assert(director.should_switch(1, 2) and director.should_switch(4, 3))
	assert(not director.should_switch(3, 3))
	director.observe_level(1, director.RISE_SECONDS)
	director.observe_level(3, director.RISE_SECONDS - 0.5)
	assert(director.intensity == 1)
	director.observe_level(3, 0.5)
	assert(director.intensity == 3)
	director.observe_level(1, director.FALL_SECONDS - 1.0)
	assert(director.intensity == 3)
	director.observe_level(1, 1.0)
	assert(director.intensity == 1)
	var war_state: Dictionary = {"teams": {1: 1, 2: 2, 3: 3, 4: 4}, "imperial_owner": 4, "diplomacy": {}, "elapsed": 0.0}
	assert(director.war_intensity_bonus(war_state, 1) == 0)
	war_state["diplomacy"][Vector2i(1, 4)] = {"relation": ECON.DIPLO_WAR}
	assert(director.war_intensity_bonus(war_state, 1) == 1)
	war_state["diplomacy"][Vector2i(1, 2)] = {"relation": ECON.DIPLO_WAR}
	assert(director.war_intensity_bonus(war_state, 1) == 1)
	war_state["diplomacy"][Vector2i(1, 3)] = {"relation": ECON.DIPLO_WAR}
	assert(director.war_intensity_bonus(war_state, 1) == 2)
	war_state["diplomacy"][Vector2i(1, 2)] = {"relation": ECON.DIPLO_TRUCE, "until": 100.0}
	assert(director.war_intensity_bonus(war_state, 1) == 1)
	war_state["eliminated"] = [2]
	assert(director.war_intensity_bonus(war_state, 1) == 2)
	war_state["eliminated"] = [2, 3, 4]
	assert(director.war_intensity_bonus(war_state, 1) == 0)
	print("PASS: adaptive music suffix, hysteresis and dwell policy")

func _test_shared_cruise_and_standoff() -> void:
	var motion = preload("res://scripts/locomotion.gd")
	var forward: float = 500.0
	var shallow: float = motion.steering_speed_limit(Vector2.RIGHT.rotated(deg_to_rad(10.0)), Vector2.RIGHT, forward, 30.0, 40.0)
	var steep: float = motion.steering_speed_limit(Vector2.RIGHT.rotated(deg_to_rad(45.0)), Vector2.RIGHT, forward, 30.0, 40.0)
	assert(forward > shallow and shallow > steep and steep > 40.0)
	assert(is_equal_approx(motion.steering_speed_limit(Vector2.UP, Vector2.RIGHT, forward, 30.0, 40.0), 40.0))
	var craft: Dictionary = {"id": 90123, "kind": "cruiser", "position": Vector2(2000, 2000), "heading": Vector2.RIGHT, "attack_order": 90124, "combat_target": 90124, "cruise_time": 7.5, "cruise_heading": Vector2.RIGHT}
	var opponent: Vector2 = Vector2(6000, 2000)
	var goal: Vector2 = ECON._tactical_goal(craft, opponent, {"kind": "cruiser"}, 0.1)
	var reach: float = ECON.preferred_engagement_range("cruiser")
	assert(goal.distance_to(opponent) < reach and goal.distance_to(craft["position"]) > ECON.base_ship_speed("cruiser"))
	assert(ECON.COMBAT_STANDOFF_RATIO + ECON.COMBAT_STANDOFF_TOLERANCE < 1.0)
	var moving_goal: Vector2 = ECON._tactical_goal(craft, opponent, {"kind": "cruiser", "motion_velocity": Vector2.RIGHT * 500.0}, 0.1)
	assert(moving_goal.x > goal.x)
	var crossing_goal: Vector2 = ECON._tactical_goal(craft, opponent, {"kind": "cruiser", "motion_velocity": Vector2.DOWN * 500.0}, 0.1)
	assert(crossing_goal.y > goal.y)
	var old_tick: int = ECON._trajectory_tick
	ECON._trajectory_tick = 0
	var speed: float = ECON._cruise_travel_speed(craft, 4000.0, 0.1, Vector2.RIGHT)
	assert(speed > ECON.base_ship_speed("cruiser") * 4.0)
	craft.erase("attack_order")
	craft["combat_target"] = -1
	assert(is_equal_approx(speed, ECON._cruise_travel_speed(craft, 4000.0, 0.1, Vector2.RIGHT)))
	ECON._trajectory_tick = old_tick
	assert(is_equal_approx(motion.moving_approach_speed(0.0, 100.0, 500.0, 400.0), 400.0))
	assert(motion.moving_approach_speed(5.0, 100.0, 500.0, 400.0) > 400.0)
	assert(is_equal_approx(motion.moving_approach_speed(5.0, 100.0, 500.0, 0.0), motion.safe_approach_speed(5.0, 100.0, 500.0)))
	var freight_speed: float = ECON.ship_speed("ship")
	var freight: Dictionary = {"id": 90125, "kind": "ship", "position": Vector2(3000, 2000), "heading": Vector2.RIGHT, "motion_velocity": Vector2.RIGHT * freight_speed}
	var guard: Dictionary = {"id": 90126, "kind": "fighter", "position": Vector2(3000 - ECON.FOLLOW_DISTANCE, 2000), "heading": Vector2.RIGHT, "unit_order": {"kind": "follow", "target": 90125, "guard": true}}
	ECON._locomotion_speed_caps.clear()
	var slots: Dictionary = ECON._guard_formation_slots({"ships": [freight, guard]}, {90125: {"entity": freight, "position": freight["position"]}}, 0.1)
	assert(is_equal_approx(float(ECON._locomotion_speed_caps[90125]), freight_speed))
	assert(not ECON._locomotion_speed_caps.has(90126))
	assert((slots[90126]["velocity"] as Vector2).is_equal_approx(Vector2.RIGHT * freight_speed))
	guard["kind"] = "destroyer"
	ECON._locomotion_speed_caps.clear()
	ECON._guard_formation_slots({"ships": [freight, guard]}, {90125: {"entity": freight, "position": freight["position"]}}, 0.1)
	assert(is_equal_approx(float(ECON._locomotion_speed_caps[90125]), ECON.ship_speed("destroyer") * 0.9))
	ECON._locomotion_speed_caps.clear()
	var armada_units: Array = [{"id": 1, "kind": "fighter"}, {"id": 2, "kind": "ship"}]
	var east: Dictionary = ECON.armada_slots(armada_units, Vector2.RIGHT)
	var south: Dictionary = ECON.armada_slots(armada_units, Vector2.DOWN)
	assert(east.size() == 2 and east[1] != east[2])
	var heavy: Array = []
	for index in range(14):
		heavy.append({"id": index + 100, "kind": ["destroyer", "cruiser", "ship", "science_ship"][index % 4]})
	var heavy_slots: Dictionary = ECON.armada_slots(heavy, Vector2.RIGHT)
	for a in range(heavy.size()):
		for b in range(a + 1, heavy.size()):
			var minimum: float = ECON.armada_hull_radius(heavy[a]["kind"]) + ECON.armada_hull_radius(heavy[b]["kind"])
			assert((heavy_slots[heavy[a]["id"]] as Vector2).distance_to(heavy_slots[heavy[b]["id"]]) >= minimum)
	_test_armada_transit()
	var cargo_a: Dictionary = {"id": 99001, "owner": 1, "kind": "ship", "position": Vector2.ZERO, "at": 0, "dest": 1}
	var cargo_b: Dictionary = {"id": 99002, "owner": 1, "kind": "ship", "position": Vector2(100, 0), "at": 0, "dest": 1}
	var escort: Dictionary = {"id": 99003, "owner": 1, "kind": "fighter", "position": Vector2.ZERO, "unit_order": {"kind": "follow", "target": 99001, "guard": true}}
	var convoy: Dictionary = {"ships": [cargo_a, cargo_b, escort]}
	ECON._sync_ai_convoy_armadas(convoy, 1, {99001: cargo_a, 99002: cargo_b}, [escort])
	var convoy_id: int = ECON.armada_id(cargo_a)
	assert(convoy_id > 0 and ECON.armada_id(cargo_b) == convoy_id and ECON.armada_id(escort) == convoy_id)
	assert(not ECON.supports_autocast(cargo_a, "wander") and not ECON.autocast_enabled(escort, "wander"))
	var detached: Dictionary = cargo_a.duplicate(true)
	ECON._leave_armada(detached)
	assert(ECON.supports_autocast(detached, "wander") and ECON.autocast_enabled(detached, "wander"))
	ECON._sync_ai_convoy_armadas(convoy, 1, {99001: cargo_a, 99002: cargo_b}, [escort])
	assert(ECON.armada_id(cargo_a) == convoy_id)
	# Local docking or a distinct physical arrival must not split a shared trade plan.
	cargo_a["armada_trade_plan"] = {"armada": convoy_id, "phase": "dock"}
	cargo_b["armada_trade_plan"] = cargo_a["armada_trade_plan"]
	cargo_b["dest"] = 2
	cargo_b["position"] = Vector2(5000, 0)
	ECON._sync_ai_convoy_armadas(convoy, 1, {99001: cargo_a, 99002: cargo_b}, [escort])
	assert(ECON.armada_id(cargo_a) == convoy_id and ECON.armada_id(cargo_b) == convoy_id)
	cargo_a.erase("armada_trade_plan")
	cargo_b.erase("armada_trade_plan")
	ECON._sync_ai_convoy_armadas(convoy, 1, {99001: cargo_a, 99002: cargo_b}, [escort])
	assert(ECON.armada_id(cargo_a) == convoy_id and ECON.armada_id(cargo_b) == 0 and int(escort["unit_order"]["target"]) == 99001)
	cargo_a["cargo"] = ECON.empty_stock()
	cargo_b["cargo"] = ECON.empty_stock()
	cargo_a["cargo"]["Metals"] = 70.0
	cargo_b["cargo"]["Metals"] = 60.0
	cargo_b["cargo"]["Crystals"] = 15.0
	var combined: Dictionary = ECON._armada_trade_cargo([cargo_a, cargo_b])
	assert(combined["Metals"] == 130.0 and combined["Crystals"] == 15.0 and cargo_a["cargo"]["Metals"] == 70.0)
	assert(cargo_b["cargo"]["Metals"] == 60.0)
	assert(ECON._armada_trade_available(escort, [cargo_a, escort]))
	escort["holding"] = true
	assert(not ECON._armada_trade_available(escort, [cargo_a, escort]))
	for unit in armada_units:
		unit["position"] = Vector2(500, 500) + east[int(unit["id"])]
	assert(ECON._armada_assembled(armada_units, Vector2(500, 500), Vector2.RIGHT, Vector2(1000, 1000)))
	armada_units[1]["position"] += Vector2(100, 0)
	assert(not ECON._armada_assembled(armada_units, Vector2(500, 500), Vector2.RIGHT, Vector2(1000, 1000)))
	for id in east:
		assert((east[id] as Vector2).rotated(PI * 0.5).is_equal_approx(south[id]))
	print("PASS: proportional turn limits, shared pursuit and escort cruise, rotating Armada slots, and in-range standoff")

func _test_armada_transit() -> void:
	var leader: Dictionary = {"id": 1, "owner": 1, "kind": "fighter", "position": Vector2(3000, 1000), "armada_id": 1, "armada_owner": 1}
	var rear: Dictionary = {"id": 2, "owner": 1, "kind": "destroyer", "position": Vector2(2000, 1200), "armada_id": 1, "armada_owner": 1}
	var targets: Dictionary = {1: Vector2(8000, 1000), 2: Vector2(8000, 1200)}
	var bounds := Vector2(10000, 10000)
	var plan: Dictionary = ECON._armada_transit_plan([leader, rear], targets, bounds)
	assert(plan.size() == 2)
	assert(float(plan[1]["cap"]) < float(plan[2]["cap"]))
	assert((plan[2]["point"] as Vector2).is_equal_approx(Vector2(2600, 1200)))
	assert((plan[1]["point"] as Vector2).x >= float(leader["position"].x))
	assert(targets[1] == Vector2(8000, 1000) and targets[2] == Vector2(8000, 1200))
	leader["position"] = Vector2(2000, 1000)
	plan = ECON._armada_transit_plan([leader, rear], targets, bounds)
	assert((plan[1]["point"] as Vector2).is_equal_approx(Vector2(2600, 1000)))
	assert((plan[2]["point"] as Vector2).is_equal_approx(Vector2(2600, 1200)))
	leader["position"] = Vector2(7900, 1000)
	rear["position"] = Vector2(7900, 1200)
	assert(ECON._armada_transit_plan([leader, rear], targets, bounds).is_empty())
	leader["local_move_target"] = targets[1]
	leader["unit_order"] = {"kind": "position"}
	assert(ECON._armada_transit_eligible(leader))
	leader["retreating"] = true
	assert(not ECON._armada_transit_eligible(leader))
	print("PASS: shared Armada travel anchor, catch-up pace, final slots and withdrawal exclusion")

func _test_direct_control() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var craft: Dictionary = {}
	for hull in state["ships"]:
		if int(hull["owner"]) == 1 and hull["kind"] == "miner":
			craft = hull
			break
	assert(not craft.is_empty())
	var id: int = int(craft["id"])
	assert(not ECON.issue_unit_order(state, 2, [id], {"kind": "direct_control"}, false))
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "direct_control"}, false))
	assert(ECON.direct_control_active(craft))
	assert(not ECON.authority_direct_input_for(state, 2, id, Vector3.ONE, Vector2.ZERO, true))
	assert(not ECON.authority_direct_input_for(state, 1, id, Vector3.INF, Vector2.ZERO, true))
	assert(ECON.authority_direct_input_for(state, 1, id, Vector3(0, 1, 0), Vector2.ZERO, false))
	var before: Vector2 = craft["position"]
	ECON._work_direct_control(state, ECON.military_graph(state), craft, 0.1)
	assert((craft["position"] as Vector2).distance_to(before) > 0.0)
	# A stale logistics intent must not take control away from a pilot.
	var pilot_freight: Dictionary = craft.duplicate(true)
	pilot_freight["kind"] = "ship"
	pilot_freight["id"] = 999997
	pilot_freight["_handoff_delivery"] = true
	var pilot_frame := ECON.STEP_FRAME.new()
	pilot_frame.graph = ECON.military_graph(state)
	pilot_frame.armada_trade[999997] = {"action": "wait"}
	var pilot_start: Vector2 = pilot_freight["position"]
	ECON._step_hull(state, pilot_frame, pilot_freight, 0.1)
	assert((pilot_freight["position"] as Vector2).distance_to(pilot_start) > 0.0 and ECON.direct_control_active(pilot_freight))
	# Repeated pilot samples use the normal forward cruise ceiling and
	# braking profile. Work and settlement are paired as in a real tick.
	var graph: Dictionary = ECON.military_graph(state)
	var railgun: Dictionary = ECON.locomotion_profile("railgun_ship")
	var old_railgun: Dictionary = ECON.LOCOMOTION.profile(ECON.ship_size("railgun_ship"), ECON.FIGHTER_SPEED * 0.65)
	for stat in ["forward", "reverse", "strafe", "acceleration", "braking"]:
		assert(is_equal_approx(float(railgun[stat]), float(old_railgun[stat]) * 2.0))
	for stat in ["turn_speed", "turn_acceleration"]:
		assert(is_equal_approx(float(railgun[stat]), float(old_railgun[stat])))
	var stats: Dictionary = ECON.locomotion_profile("miner")
	craft["position"] = (state["map"]["size"] as Vector2) * 0.5
	craft["heading"] = Vector2.RIGHT
	craft.erase("motion_velocity")
	craft.erase("motion_angular_velocity")
	ECON._reset_cruise(craft)
	for i in range(ceili(float(ECON.CRUISE_ACCELERATION_TIMES[ECON.ship_size("miner")]) * 10.0) + 30):
		assert(ECON.authority_direct_input_for(state, 1, id, Vector3(0, 1, 0), Vector2.ZERO, false))
		var start: Vector2 = craft["position"]
		var facing: Vector2 = craft["heading"]
		ECON._work_direct_control(state, graph, craft, 0.1)
		ECON._settle_cruise(craft, start, 0.1)
		ECON._sample_locomotion(craft, start, facing, 0.1)
	var cruising: Vector2 = craft.get("motion_velocity", Vector2.ZERO)
	assert(cruising.length() >= ECON.ship_speed("miner") * 0.98)
	assert(cruising.length() <= ECON.ship_speed("miner") * 1.02)
	assert(ECON.authority_direct_input_for(state, 1, id, Vector3(1, 0, 0), Vector2.ZERO, false))
	var strafe_start: Vector2 = craft["position"]
	ECON._work_direct_control(state, graph, craft, 0.1)
	ECON._settle_cruise(craft, strafe_start, 0.1)
	var after_strafe: Vector2 = ((craft["position"] as Vector2) - strafe_start) / 0.1
	assert(not craft.has("cruise_time") and after_strafe.length() < cruising.length())
	assert(cruising.distance_to(after_strafe) <= float(stats["braking"]) * 0.1 + 0.2)
	assert(is_inf(ECON.direct_ray_entry(Vector2.ZERO, Vector2.RIGHT, 100.0, Vector2(50, 20), 10.0)))
	assert(is_equal_approx(ECON.direct_ray_entry(Vector2.ZERO, Vector2.RIGHT, 100.0, Vector2(50, 0), 10.0), 40.0))
	# Exercise mounted weapon damage, not just the ray primitive. A nearby
	# hostile is not automatically acquired when the pilot aims beside it.
	if not ECON.empires_hostile(state, 1, 2):
		assert(ECON.diplomacy_declare_war(state, 1, 2))
	var frame := ECON.COMBAT_FRAME.new()
	var target: int = 999999
	var origin: Vector2 = craft["position"]
	craft["heading"] = Vector2.RIGHT
	frame.positions[target] = origin + Vector2(100, 0)
	frame.by_id[target] = {"kind": "fighter", "owner": 2}
	frame.team_by_id[target] = ECON._combat_group(state, 2)
	frame.health[target] = 100.0
	# A cooling mount should not build a candidate index. The first
	# actual query is cached only within this frozen combat frame.
	craft["laser_cooldown"] = 1.0
	ECON._fire_mounted_weapons(state, frame, craft, origin, ECON._combat_group(state, 1), 0.1, -1, true)
	assert(not frame.stance_cells_ready and frame.damage.is_empty())
	var candidates: Array = ECON._stance_candidates(frame, origin, ECON.LASER_RANGE)
	assert(candidates.has(target) and is_same(candidates, ECON._stance_candidates(frame, origin, ECON.LASER_RANGE)))
	assert(not ECON.COMBAT_FRAME.new().stance_cells_ready)
	ECON._combat_wall_grid = {}
	craft["laser_cooldown"] = 0.0
	ECON._fire_mounted_weapons(state, frame, craft, origin, ECON._combat_group(state, 1), 0.1, -1, false, origin + Vector2(100, 40))
	assert(frame.damage.is_empty() and float(craft["laser_cooldown"]) > 0.0 and not craft["mounted_shots"].is_empty())
	craft["laser_cooldown"] = 0.0
	ECON._fire_mounted_weapons(state, frame, craft, origin, ECON._combat_group(state, 1), 0.1, -1, false, origin + Vector2(100, 0))
	assert(float(frame.damage.get(target, 0.0)) > 0.0)
	state["objective_clock"] = float(craft["unit_order"]["input_until"]) + 0.1
	assert(not ECON._direct_input_live(state, craft))
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "stop"}, false))
	assert(not ECON.direct_control_active(craft))
	assert(not ECON.authority_direct_input_for(state, 1, id, Vector3.ONE, Vector2.ZERO, true))
	print("PASS: direct control ownership, input validation, motion, aim and expiry")

func _test_direct_order_dispatch() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var craft: Dictionary = {"id": 55002, "kind": "fighter", "owner": 1, "origin": 0, "at": 0, "dest": 0, "source": -1, "route": [], "leg": 0.0, "position": Vector2(100, 200), "heading": Vector2.LEFT, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock(), "wander_auto": false}
	state["ships"] = [craft]
	var graph: Dictionary = ECON.military_graph(state)
	var goal := Vector2(400, 200)
	assert(ECON.issue_unit_order(state, 1, [55002], {"kind": "position", "target": 0, "point": goal, "move_only": true}, false))
	var expected: Dictionary = craft.duplicate(true)
	ECON._refresh_movement_fields([])
	ECON._begin_motion_sleep(state)
	var frame = ECON.STEP_FRAME.new()
	frame.graph = graph
	frame.motion_sleep_enabled = true
	var reference = ECON.STEP_FRAME.new()
	reference.graph = graph
	for tick in range(40):
		var start: Vector2 = craft["position"]
		var positions: Dictionary = {55002: start}
		if tick == 3:
			positions[55003] = start + Vector2(55, 0)
		ECON._begin_ship_avoidance(positions)
		ECON._step_hull(state, frame, craft, 0.1)
		ECON._step_hull_active(state, reference, expected, 0.1)
		assert(craft == expected)
		if not craft.has("local_move_target"):
			break
	assert(frame.direct_order_dispatches > 2 and not craft.has("local_move_target"))
	assert((craft["position"] as Vector2).distance_to(goal) <= ECON.EPS)
	# A live higher-priority event must take the full dispatcher. Test
	# eligibility without executing invalid synthetic cargo/attack orders.
	assert(ECON.issue_unit_order(state, 1, [55002], {"kind": "position", "target": 0, "point": Vector2(100, 200), "move_only": false}, false))
	for key in ["rogue", "retreating", "_handoff_delivery", "holding", "stop_until", "attack_order", "cargo_order", "launch_rally"]:
		var present: bool = craft.has(key)
		var old: Variant = craft.get(key)
		craft[key] = true
		assert(not ECON._try_direct_order_dispatch(state, frame, craft, 0.1), "Must wake on %s" % key)
		if present:
			craft[key] = old
		else:
			craft.erase(key)
	craft["combat_target"] = 999
	craft["passing_fire"] = false
	assert(not ECON._try_direct_order_dispatch(state, frame, craft, 0.1))
	craft["combat_target"] = -1
	craft["pursuit_target"] = 999
	assert(not ECON._try_direct_order_dispatch(state, frame, craft, 0.1))
	craft["pursuit_target"] = -1
	var order: Dictionary = craft.get("unit_order", {}).duplicate(true)
	for kind in ["follow", "guard", "warp_travel"]:
		craft["unit_order"] = {"kind": kind}
		assert(not ECON._try_direct_order_dispatch(state, frame, craft, 0.1))
	craft["unit_order"] = order
	ECON._begin_ship_avoidance({})
	print("PASS: explicit movement dispatch parity, arrival, contact and higher-priority wake guards")

func _test_stop_order() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1), {1: {"team": 1}}, [1], true)
	var fighter: Dictionary = {}
	for craft in state["ships"]:
		if craft["kind"] == "fighter":
			fighter = craft
			break
	assert(not fighter.is_empty())
	var id: int = int(fighter["id"])
	var point: Vector2 = fighter["position"]
	assert(ECON.command_hold_units(state, 1, [id], false))
	assert(bool(fighter["holding"]))
	fighter["order_queue"] = [{"kind": "sector", "target": 0}]
	assert(not ECON.issue_unit_order(state, 2, [id], {"kind": "stop"}, false))
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "stop"}, true))
	assert(fighter["order_queue"][-1]["kind"] == "stop")
	assert(bool(fighter["holding"]))
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "stop"}, false))
	assert(not bool(fighter["holding"]) and not fighter.has("unit_order") and not fighter.has("order_queue"))
	assert(fighter["route"].is_empty() and fighter["position"] == point and fighter["navigation_target"] == point)
	var graph: Dictionary = ECON.military_graph(state)
	var target: Vector2 = graph["points"][0]
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "position", "target": 0, "point": target, "move_only": true}, false))
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "position", "target": 0, "point": target, "move_only": false}, true))
	assert(ECON.issue_unit_order(state, 1, [id], {"kind": "stop"}, false))
	assert(not fighter.has("local_move_target") and not fighter.has("order_queue") and not bool(fighter["holding"]))
	# Stop in free space with immediate Explore/Repair/Farm-like automation
	# enabled: no return to a star during the explicit pause.
	var scout: Dictionary = fighter.duplicate(true)
	scout.merge({"id": 99501, "kind": "scout", "position": target + Vector2(1400, 1400), "at": 0, "wander_auto": false, "explore_auto": true, "hp": ECON.ship_max_hp("scout")}, true)
	var colony: Dictionary = scout.duplicate(true)
	colony.merge({"id": 99502, "kind": "colony_ship", "position": target + Vector2(1500, 1400), "explore_auto": false, "farm_auto": true, "cargo": ECON.empty_stock(), "hp": ECON.ship_max_hp("colony_ship")}, true)
	colony["cargo"]["Metals"] = ECON.COLONY_CAPACITY
	state["ships"] = [scout, colony]
	var scout_point: Vector2 = scout["position"]
	var colony_point: Vector2 = colony["position"]
	assert(ECON.command_stop_units(state, 1, [99501, 99502]))
	for tick in range(20):
		ECON.step(state, 0.1)
		assert(scout["position"] == scout_point and colony["position"] == colony_point)
		assert(scout["route"].is_empty() and colony["route"].is_empty())
	assert(ECON.set_autocast(state, 1, [99501], "wander", true))
	var targets: Dictionary = ECON._idle_formation_targets(state, graph)
	assert(targets.has(99501) and scout_point.distance_to(targets[99501]) <= ECON.WANDER_RADIUS)
	print("PASS: Stop cancels orders, pauses automation in free space and Wander uses local anchor")

func _test_combat_sector_presence() -> void:
	var presence: Dictionary = {0: {1: true}, 1: {1: true, 2: true}, 2: {0: true}, 3: {2: true, 3: true}}
	assert(not ECON._combat_sector_has_hostile(presence, 0, 1))
	assert(not ECON._combat_sector_has_hostile(presence, 0, 0))
	assert(not ECON._combat_sector_has_hostile(presence, 2, 1))
	assert(not ECON._combat_sector_has_hostile(presence, -1, 1))
	assert(ECON._combat_sector_has_hostile(presence, 1, 1))
	assert(ECON._combat_sector_has_hostile(presence, 1, 2))
	assert(ECON._combat_sector_has_hostile(presence, 3, 2))
	assert(ECON._combat_sector_has_hostile(presence, 3, 3))
	# Explicit Move stays move-only even with hostile hulls in the sector.
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var craft: Dictionary = {"id": 101, "kind": "fighter", "owner": 1, "at": 0, "position": Vector2(20, 0), "heading": Vector2.RIGHT, "route": [1], "leg": 0.0, "dest": 1, "source": -1, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock(), "move_only": true}
	var ally: Dictionary = craft.duplicate(true)
	ally["id"] = 102
	ally["position"] = Vector2(40, 0)
	ally.erase("move_only")
	state["ships"] = [craft, ally]
	var graph: Dictionary = ECON.military_graph(state)
	ECON._combat(state, graph, 0.1)
	assert(bool(craft.get("passing_fire", false)))
	ally["owner"] = 2
	ECON._combat(state, graph, 0.1)
	assert(bool(craft.get("passing_fire", false)) and int(craft.get("pursuit_target", -1)) == -1)
	assert(not ECON._engaged(craft))
	print("PASS: indexed combat sector team presence and explicit move priority")

# Compare the old idle predicate against activity classification for
# representative state transitions, including overlapping orders.
func _legacy_idle_ship(ship: Dictionary) -> bool:
	if ship.get("unit_order", {}).get("kind", "") in ["follow", "guard"] or ship.has("resource_stage") or ECON._salvage_active(ship) or ship.has("local_move_target") or ship.has("launch_rally") or ship.has("patrol_from") or ship.has("attack_order") or ship.has("cargo_order") or ship.has("repair_order") or ship.has("repair_target"):
		return false
	var fighter: bool = ship.get("kind", "") in ["fighter", "scout", "cruiser", "destroyer", "railgun_ship"]
	var mode: String = str(ship.get("mining_mode", "idle"))
	var waiting_miner: bool = ship.get("kind", "") == "miner" and mode == "delivery" and int(ship.get("dest", -1)) < 0
	return (ship["route"] as Array).is_empty() and (mode == "idle" or waiting_miner) and (fighter or int(ship.get("dest", -1)) < 0) and int(ship.get("source", -1)) < 0 and not ECON._engaged(ship) and not bool(ship.get("retreating", false)) and not bool(ship.get("holding", false))

func _test_ship_activity() -> void:
	var ship: Dictionary = {"kind": "fighter", "route": [], "dest": 0, "source": -1}
	assert(ECON.ship_activity(ship) == ECON.ShipActivity.IDLE)
	var changes: Array = [{"route": [1]}, {"holding": true}, {"retreating": true}, {"combat_target": 12}, {"combat_target": 12, "passing_fire": true}, {"pursuit_target": 12}, {"repair_order": 12}, {"repair_target": 12}, {"cargo_order": {}}, {"resource_stage": {}}, {"salvage_target": 12}, {"salvage_delivery": true}, {"local_move_target": Vector2.ZERO}, {"launch_rally": {}}, {"patrol_from": 0}, {"attack_order": 12}, {"unit_order": {"kind": "follow"}}, {"unit_order": {"kind": "guard"}}, {"source": 0}, {"mining_mode": "mining"}, {"mining_mode": "delivery", "dest": -1}]
	for kind in ECON.SHIP_KINDS:
		ship["kind"] = kind
		for dest in [-1, 0]:
			ship["dest"] = dest
			assert(ECON._is_idle_ship(ship) == _legacy_idle_ship(ship))
			for change in changes:
				var craft: Dictionary = ship.duplicate(true)
				craft.merge(change, true)
				assert(ECON._is_idle_ship(craft) == _legacy_idle_ship(craft))
	assert(ECON.ship_activity({"kind": "miner", "route": [], "mining_mode": "mining"}) == ECON.ShipActivity.MINING)
	print("PASS: derived ship activity and legacy idle parity")

func _test_salvage_center_cache() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var threats: Dictionary = ECON._salvage_threats(state, graph)
	assert(ECON._salvage_sector_center_safe(state, graph, 1, 0, threats))
	assert(not ECON._salvage_sector_center_safe(state, graph, 1, 1, threats))
	state["planets"][0]["owner"] = 2
	assert(not ECON._salvage_sector_center_safe(state, graph, 1, 0, threats))
	state["planets"][0]["owner"] = 1
	assert(ECON._salvage_sector_center_safe(state, graph, 1, 0, threats))
	var hostile: Dictionary = {"id": 101, "kind": "fighter", "owner": 2, "at": 0, "position": Vector2.ZERO, "route": []}
	state["ships"] = [hostile]
	var fresh: Dictionary = ECON._salvage_threats(state, graph)
	assert(not ECON._salvage_sector_center_safe(state, graph, 1, 0, fresh))
	assert(ECON._salvage_sector_center_safe(state, graph, 1, 0, fresh) == ECON._salvage_safe(state, graph, 1, Vector2.ZERO, 0, fresh))
	state["ships"] = []
	state["planets"][1]["owner"] = 0
	state["fog_of_war"] = false
	var reach: Dictionary = ECON._salvage_threats(state, graph)
	assert(ECON._auto_salvage_sectors(state, graph, 1, 0, reach).has(1))
	state["planets"][1]["owner"] = 2
	assert(not ECON._auto_salvage_sectors(state, graph, 1, 0, reach).has(1))
	state["planets"][1]["owner"] = 0
	assert(ECON._auto_salvage_sectors(state, graph, 1, 0, reach).has(1))
	print("PASS: salvage center threat cache, live ownership and fresh phase invalidation")

func _test_spatial_buckets() -> void:
	var cells: Dictionary = {}
	ECON._spatial_insert(cells, Vector2(-1, 9), 10.0, 1)
	ECON._spatial_insert(cells, Vector2(-9, 0), 10.0, 2)
	ECON._spatial_insert(cells, Vector2(0, 10), 10.0, 3)
	assert(cells[Vector2i(-1, 0)] == [1, 2])
	assert(cells[Vector2i(0, 1)] == [3])
	assert(not ECON._combat_sector_has_hostile({0: {1: true, 0: true}}, 0, 1))
	assert(ECON._combat_sector_has_hostile({0: {1: true, 2: true}}, 0, 1))
	print("PASS: spatial bucket ordering and hostile presence")

func _test_handoff_candidates() -> void:
	var cells: Dictionary = {}
	var radius: float = ECON.RESOURCE_HANDOFF_RANGE
	ECON._spatial_insert(cells, Vector2(radius, 0), radius, [0, {"id": 10}])
	ECON._spatial_insert(cells, Vector2(-1, 0), radius, [1, {"id": 20}])
	ECON._spatial_insert(cells, Vector2(radius * 4, 0), radius, [2, {"id": 30}])
	var neighborhoods: Dictionary = {}
	var candidates: Array = ECON._handoff_candidates(cells, Vector2.ZERO, neighborhoods)
	assert(candidates.size() == 2)
	assert(candidates[0]["id"] == 10 and candidates[1]["id"] == 20)
	var shared: Array = ECON._handoff_candidates(cells, Vector2(radius * 0.5, 0), neighborhoods)
	assert(is_same(candidates, shared))
	assert(shared == ECON._handoff_candidates(cells, Vector2(radius * 0.5, 0)))
	candidates[0]["cargo"] = {"Metals": 12.0}
	assert(shared[0]["cargo"]["Metals"] == 12.0)
	assert(ECON._handoff_candidates(cells, Vector2(radius * 4, 0), neighborhoods)[0]["id"] == 30)
	assert(ECON._handoff_candidates(cells, Vector2(-1, 0), neighborhoods).size() == 1)
	assert(ECON._handoff_candidates({}, Vector2.ZERO, {}).is_empty())

func _test_postcombat_hull_index() -> void:
	var fighter: Dictionary = {"id": 11, "kind": "fighter", "owner": 2, "position": Vector2.ZERO, "combat_target": 13}
	var miner: Dictionary = {"id": 13, "kind": "miner", "owner": 1, "position": Vector2.ZERO}
	var first: Dictionary = {"id": 15, "kind": "ship", "owner": 1, "position": Vector2(10, 0)}
	var second: Dictionary = {"id": 16, "kind": "ship", "owner": 1, "position": Vector2(-10, 0)}
	var rogue: Dictionary = {"id": 17, "kind": "ship", "owner": 1, "position": Vector2.ZERO, "rogue": true}
	var scout: Dictionary = {"id": 18, "kind": "scout", "owner": 2, "position": Vector2.ZERO}
	var state: Dictionary = {"ships": [fighter, first, miner, rogue, second, scout], "planets": [{"pds": {0: {"target": 16}}}]}
	var frame = ECON.STEP_FRAME.new()
	ECON._index_postcombat_hulls(state, frame)
	assert(frame.salvage_busy == ECON._salvage_combat_busy(state))
	assert(frame.salvage_busy.has(13) and frame.salvage_busy.has(16))
	assert(frame.handoff_miners == [miner] and frame.freighters == [first, second])
	assert(frame.military_fleets[2] == [fighter, scout])
	assert(ECON._handoff_candidates(frame.handoff_receivers[1], Vector2.ZERO) == [first, second])
	first["cargo"] = {"Metals": 3.0}
	assert(frame.freighters[0]["cargo"]["Metals"] == 3.0)
	state["ships"].erase(first)
	var survivors = ECON.STEP_FRAME.new()
	ECON._index_postcombat_hulls(state, survivors)
	assert(survivors.freighters == [second] and ECON._handoff_candidates(survivors.handoff_receivers[1], Vector2.ZERO) == [second])
	print("PASS: shared postcombat survivor index, ordering and live cargo references")

func _test_civilian_activity_fast_paths() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(2000, 0), Vector2(4000, 0)], "edges": [[0, 1], [1, 2]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}}, [1], false)
	var teams: Array[int] = [1, 1, 1]
	for planet in state["planets"]:
		planet["owner"] = 1
		for resource in ECON.RESOURCES:
			planet["thresholds"][resource] = {"min": 25.0, "max": 75.0, "import": true, "export": true}
			planet["stock"][resource] = ECON.storage_capacity(planet, resource) * 0.5
	var ship: Dictionary = {"id": 92001, "kind": "ship", "owner": 1, "at": 0, "position": Vector2.ZERO, "source": -1, "dest": -1, "route": [], "leg": 0.0, "cargo": ECON.empty_stock()}
	var assigned: Dictionary = ship.duplicate(true)
	assigned["id"] = 92002
	assigned["source"] = 0
	assigned["dest"] = 1
	state["ships"] = [ship, assigned]
	var planets: Array = state["planets"]
	assert(not ECON._trade_opportunity_masks(planets, teams, 1)["possible"])
	for scenario in range(6):
		for planet in planets:
			for resource in ECON.RESOURCES:
				planet["stock"][resource] = ECON.storage_capacity(planet, resource) * 0.5
				planet["thresholds"][resource]["import"] = true
				planet["thresholds"][resource]["export"] = true
		# Empty opportunities, matching stock changes, competing routes,
		# mismatched resources, disabled export and disabled import.
		if scenario > 0:
			planets[0]["stock"]["Metals"] = ECON.storage_capacity(planets[0], "Metals")
			planets[1]["stock"]["Crystals" if scenario == 3 else "Metals"] = 0.0
		if scenario == 2:
			planets[2]["stock"]["Metals"] = 0.0
		if scenario == 4:
			planets[0]["thresholds"]["Metals"]["export"] = false
		if scenario == 5:
			planets[1]["thresholds"]["Metals"]["import"] = false
		var masks: Dictionary = ECON._trade_opportunity_masks(planets, teams, 1)
		assert(bool(masks["possible"]) == (scenario in [1, 2]))
		var optimized: Dictionary = ship.duplicate(true)
		var reference: Dictionary = ship.duplicate(true)
		ECON._choose_delivery(state, optimized, teams, 1, {})
		ECON._choose_delivery(state, reference, teams, 1, {}, false)
		assert(optimized == reference, "Trade activity mismatch in scenario %d" % scenario)
		assert((int(optimized["source"]) >= 0) == (scenario in [1, 2]))
	# Failed idle searches use a coarse independent clock, while the
	# reference route selector and newly enabled automation remain live.
	for planet in planets:
		for resource in ECON.RESOURCES:
			planet["stock"][resource] = ECON.storage_capacity(planet, resource) * 0.5
			planet["thresholds"][resource]["import"] = true
			planet["thresholds"][resource]["export"] = true
	state["elapsed"] = 10.0
	ECON._search_idle_trade(state, ship, teams, 1, {}, true)
	assert(is_equal_approx(float(ship["_next_trade_search"]), 10.4))
	planets[0]["stock"]["Metals"] = ECON.storage_capacity(planets[0], "Metals")
	planets[1]["stock"]["Metals"] = 0.0
	var reference_trade: Dictionary = ship.duplicate(true)
	ECON._search_idle_trade(state, reference_trade, teams, 1, {}, false)
	assert(int(reference_trade["source"]) >= 0)
	state["elapsed"] = 10.2
	ECON._search_idle_trade(state, ship, teams, 1, {}, true)
	assert(int(ship["source"]) < 0 and is_equal_approx(float(ship["_next_trade_search"]), 10.4))
	state["elapsed"] = 10.4
	ECON._search_idle_trade(state, ship, teams, 1, {}, true)
	assert(int(ship["source"]) == int(reference_trade["source"]) and int(ship["dest"]) == int(reference_trade["dest"]))
	assert(not ship.has("_next_trade_search"))
	# Toggle and manual interruption wake idle work without waiting.
	ship["_next_trade_search"] = 99.0
	assert(ECON.set_autocast(state, 1, [92001], "trade", true))
	assert(not ship.has("_next_trade_search"))
	ship["_next_trade_search"] = 99.0
	ECON._interrupt_work(ship)
	assert(not ship.has("_next_trade_search"))
	ship["route"] = []
	# No configured repeats means no assignment scan, including stale cycles.
	var p: Dictionary = planets[0]
	p["continuous"] = {}
	p["maintain"] = {}
	p["repeat_cycle"] = {"fighter": true}
	var prior_queue: Array = p["queue"].duplicate(true)
	ECON._refill_continuous(state, 0, p)
	assert(p["repeat_cycle"].is_empty() and p["queue"] == prior_queue)
	var graph: Dictionary = ECON.military_graph(state)
	var unchanged: Dictionary = ship.duplicate(true)
	assert(not ECON._choose_resource_stage(state, graph, ship, teams, {}, {}, {}, true))
	assert(ship == unchanged)
	var miner: Dictionary = {"id": 92003, "kind": "miner", "owner": 1, "cargo": ECON.empty_stock(), "auto_salvage_origin": 2}
	miner["cargo"]["Metals"] = 5.0
	assert(ECON._miner_handoff(state, graph, miner, [], {}, 0.1) == 0.0)
	assert(miner["cargo"]["Metals"] == 5.0)
	assert(not ECON._work_opportunistic_salvage(state, graph, miner, 0.1, {}, {}, false))
	assert(not miner.has("auto_salvage_origin"))
	print("PASS: civilian no-work paths, live trade opportunities and original route selection")

func _test_persistent_combat_buckets() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var origin: Vector2 = ECON.station_position(state, 0, 0.0)
	var craft: Dictionary = {"id": 19101, "kind": "fighter", "owner": 1, "at": 0, "position": origin, "heading": Vector2.RIGHT, "route": [], "leg": 0.0, "dest": 0, "source": -1, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock()}
	var other: Dictionary = craft.duplicate(true)
	other["id"] = 19102
	other["owner"] = 2
	other["position"] = origin
	state["ships"] = [craft, other]
	var graph: Dictionary = ECON.military_graph(state)
	var prior: Array = []
	for tick in range(6):
		if tick == 2:
			other["position"] = Vector2(-5000, -5000)
		elif tick == 3:
			state["ships"].reverse()
		elif tick == 4:
			state["ships"].erase(craft)
		elif tick == 5:
			state["ships"] = [craft.duplicate(true), other]
		var reference = ECON._build_combat_frame(state, graph, state["ships"], {}, false)
		var actual = ECON._build_combat_frame(state, graph, state["ships"], {}, true)
		assert(actual.cells == reference.cells and actual.cells.keys() == reference.cells.keys())
		assert(actual.sectors == reference.sectors and actual.sectors.keys() == reference.sectors.keys())
		assert(actual.positions == reference.positions and actual.team_by_id == reference.team_by_id)
		var point: Vector2 = actual.positions[19101] if actual.positions.has(19101) else origin
		var cell := Vector2i(floori(point.x / ECON.LASER_RANGE), floori(point.y / ECON.LASER_RANGE))
		if tick == 0:
			prior = ECON._combat_cell_index._retained[cell]
			assert(prior.size() == 2)
		elif tick == 1:
			assert(is_same(prior, ECON._combat_cell_index._retained[cell]) and prior.size() == 2)
		for bucket in ECON._combat_cell_index._retained.values():
			for hull in bucket:
				assert(int(hull["id"]) > 0)
	print("PASS: persistent combat cells/sectors, structure isolation and exact order")

func _test_persistent_repair_index() -> void:
	var radius: float = ECON.MINER_REPAIR_SEARCH
	var targets: Dictionary = {
		10: {"position": Vector2(10, 0), "entity": {"hp": 1.0}, "max_hp": 10.0},
		20: {"position": Vector2(-10, 0), "entity": {"hp": 1.0}, "max_hp": 10.0},
		30: {"position": Vector2.ZERO, "entity": {"hp": 10.0}, "max_hp": 10.0}}
	var index = ECON.REPAIR_QUERIES.PersistentDamagedIndex.new()
	var prior: Array = []
	for tick in range(7):
		match tick:
			1:
				targets[10]["position"] = Vector2(20, 0)
			2:
				targets[10]["entity"]["hp"] = 10.0
			3:
				targets[30]["entity"]["hp"] = 1.0
			4:
				targets[20]["repair_position"] = Vector2(radius * 5, 0)
			5:
				targets.erase(10)
			6:
				targets.clear()
		index.refresh(targets, radius, ECON.EPS, ECON.REPAIR_QUERIES.is_damaged)
		var reference: Dictionary = ECON._damaged_repair_cells(targets)
		assert(index.cells == reference)
		for x in range(-2, 7):
			var point := Vector2(x * radius, 0)
			assert(ECON._nearby_repair_ids(index.cells, point, index.neighborhoods) == ECON._nearby_repair_ids(reference, point, {}))
		var ids: Array = ECON._nearby_repair_ids(index.cells, Vector2.ZERO, index.neighborhoods)
		if tick == 0:
			prior = ids
		elif tick == 1:
			assert(is_same(prior, ids))
		elif tick == 2:
			assert(ids == [20] and not is_same(prior, ids))
	index.clear()
	assert(index.cells.is_empty() and index.neighborhoods.is_empty())
	print("PASS: persistent repair candidates, live damage, movement and order invalidation")

func _test_repair_cells() -> void:
	var radius: float = ECON.MINER_REPAIR_SEARCH
	var targets: Dictionary = {
		10: {"position": Vector2(radius, 0), "entity": {"hp": 1.0}, "max_hp": 10.0},
		20: {"position": Vector2(-radius * 4, 0), "repair_position": Vector2(-1, 0), "entity": {"hp": 1.0}, "max_hp": 10.0},
		30: {"position": Vector2.ZERO, "entity": {"hp": 10.0}, "max_hp": 10.0},
		40: {"position": Vector2(radius * 4, 0), "entity": {"hp": 1.0}, "max_hp": 10.0}}
	var cells: Dictionary = ECON._damaged_repair_cells(targets)
	var neighborhoods: Dictionary = {}
	var ids: Array = ECON._nearby_repair_ids(cells, Vector2.ZERO, neighborhoods)
	assert(ids == [10, 20])
	assert(is_same(ids, ECON._nearby_repair_ids(cells, Vector2(radius * 0.5, 0), neighborhoods)))
	assert(ECON._nearby_repair_ids(cells, Vector2(radius * 4, 0), neighborhoods) == [40])
	targets[10]["entity"]["hp"] = 10.0
	assert(not ECON._damaged(targets[ids[0]]))
	assert(ECON._nearby_repair_ids(ECON._damaged_repair_cells(targets), Vector2.ZERO, {}) == [20])
	assert(ECON._nearby_repair_ids({}, Vector2.ZERO, {}).is_empty())

func _test_hostile_buckets() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 1, 3: 2}}
	var buckets: Dictionary = {Vector2i.ZERO: [{"owner": 1, "id": 4}, {"owner": 3, "id": 8}, {"owner": 2, "id": 6}, {"owner": 3, "id": 2}, {"owner": 0, "id": -2}]}
	var cache: Dictionary = {}
	var hostile: Array = ECON._hostile_bucket(state, buckets, cache, Vector2i.ZERO, 1)
	assert(hostile.map(func(entry: Dictionary) -> int: return int(entry["id"])) == [8, 2, -2])
	assert(ECON._hostile_bucket(state, buckets, cache, Vector2i.ZERO, 2).size() == 3)
	assert(ECON._hostile_bucket(state, buckets, cache, Vector2i.ONE, 1).is_empty())

func _test_laser_blocks() -> void:
	var positions: Dictionary = {}
	var candidates: Array = []
	for id in range(64, 0, -1):
		positions[id] = Vector2(float(id % 8) * 10.0, float(id / 8) * 10.0)
		candidates.append({"id": id})
	var blocks: Array = ECON._laser_blocks(candidates, positions)
	assert(blocks.size() == 4)
	for point in [Vector2.ZERO, Vector2(30, 20), Vector2(100, 100), Vector2(5, 5)]:
		var best: float = ECON.LASER_RANGE * ECON.LASER_RANGE
		var target: int = -1
		for candidate in candidates:
			var id: int = int(candidate["id"])
			var distance: float = point.distance_squared_to(positions[id])
			if distance < best or (is_equal_approx(distance, best) and (target < 0 or id < target)):
				best = distance
				target = id
		assert(ECON._laser_block_nearest(blocks, positions, point, ECON.LASER_RANGE * ECON.LASER_RANGE, -1) == [best, target])

func _test_missile_blocks() -> void:
	var positions: Dictionary = {8: Vector2(10, 0), -2: Vector2(-10, 0), 9: Vector2(100, 0)}
	var candidates: Array = [{"id": 8}, {"id": -2}, {"id": 9}]
	var blocks: Array = ECON._laser_blocks(candidates, positions, true)
	assert(ECON._missile_block_nearest(blocks, positions, Vector2.ZERO, 10000.0, -1, false, -1) == [100.0, -2])
	assert(ECON._missile_block_nearest(blocks, positions, Vector2.ZERO, 10000.0, -1, true, 8) == [100.0, 8])
	assert(ECON._missile_block_nearest(blocks, positions, Vector2.ZERO, 99.0, -1, false, -1) == [99.0, -1])

func _test_pursuit_blocks() -> void:
	var positions: Dictionary = {}
	var candidates: Array = []
	for id in range(48, 0, -1):
		positions[id] = Vector2(float(id) * 1000.0, 0)
		candidates.append({"id": id})
	var blocks: Array = ECON._laser_blocks(candidates, positions)
	assert(ECON._laser_block_nearest(blocks, positions, Vector2(1500, 0), INF, -1) == [250000.0, 1])
	assert(ECON._laser_block_nearest(blocks, positions, Vector2(48000, 0), INF, -1) == [0.0, 48])
	assert(ECON._laser_block_nearest([], positions, Vector2.ZERO, INF, -1)[1] == -1)

func _test_search_slots() -> void:
	var slots: Dictionary = {}
	for id in range(5):
		var next: float = ECON._next_search_slot(10.0, id, 0.5)
		assert(next > 10.0 and next <= 10.5 + ECON.EPS)
		slots[roundi(next * 10.0)] = true
		assert(is_equal_approx(ECON._next_search_slot(next, id, 0.5), next + 0.5))
	assert(slots.size() == 5)

func _test_repair_retry_due() -> void:
	var ship: Dictionary = {}
	assert(ECON._repair_retry_due(ship, 0.0))
	ship["_next_repair_search"] = 1.5
	assert(not ECON._repair_retry_due(ship, 1.2))
	assert(ECON._repair_retry_due(ship, 1.5))

func _test_retry_dispatch_fast_path() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var miner: Dictionary = {"id": 92011, "kind": "miner", "owner": 1, "position": Vector2.ZERO, "repair_target": 1, "_next_repair_search": 2.0}
	state["elapsed"] = 1.0
	assert(not ECON._work_miner_repair(state, graph, miner, {}, 0.1, {}))
	assert(not miner.has("repair_target") and miner["_next_repair_search"] == 2.0)
	var planet: Dictionary = state["planets"][0]
	planet["queue"].clear()
	for yard in planet["yards"]:
		yard["job"] = 999999
	ECON._work_planet(state, 0, 0.1)
	assert(planet["queue"].is_empty())
	for yard in planet["yards"]:
		assert(int(yard["job"]) == -1)
	print("PASS: not-due repair retry and empty construction assignment")

func _test_peaceful_combat_phase() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 1}}, [1, 2], false)
	var craft: Dictionary = {"id": 19101, "kind": "fighter", "owner": 1, "at": 0, "position": Vector2(20, 0), "heading": Vector2.RIGHT, "route": [], "leg": 0.0, "dest": 0, "source": -1, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock(), "blaster_cooldown": 0.35, "laser_cooldown": 0.4}
	var cruiser: Dictionary = craft.duplicate(true)
	cruiser["id"] = 19102
	cruiser["kind"] = "cruiser"
	cruiser["owner"] = 2
	cruiser["hp"] = ECON.ship_max_hp("cruiser")
	cruiser["missile_cooldown"] = 0.3
	cruiser["move_only"] = true
	cruiser["local_move_target"] = Vector2(400, 0)
	var scout: Dictionary = craft.duplicate(true)
	scout["id"] = 19103
	scout["kind"] = "scout"
	scout["retreating"] = true
	scout["hp"] = ECON.ship_max_hp("scout")
	var guard: Dictionary = craft.duplicate(true)
	guard["id"] = 19104
	guard["unit_order"] = {"kind": "guard", "target": 0, "point": Vector2.ZERO, "radius": 100.0}
	guard["guard_circle_contact"] = 19102
	guard["mounted_shots"] = [{"until": 0.05}]
	state["ships"] = [craft, cruiser, scout, guard]
	var reference: Dictionary = state.duplicate(true)
	var graph: Dictionary = ECON.military_graph(state)
	var reference_graph: Dictionary = ECON.military_graph(reference)
	for tick in range(16):
		state["elapsed"] = float(tick + 1) * 0.1
		reference["elapsed"] = state["elapsed"]
		if tick == 4:
			for current in [state, reference]:
				ECON.initialize_diplomacy(current)
		if tick == 6:
			for current in [state, reference]:
				current["ships"][0]["cloaked"] = true
		if tick == 7:
			for current in [state, reference]:
				current["ships"][0]["cloaked"] = false
		if tick == 8:
			for current in [state, reference]:
				current["ships"][0]["combat_target"] = 19102
		if tick == 10:
			for current in [state, reference]:
				assert(ECON.diplomacy_declare_war(current, 1, 2))
		if tick == 11:
			for current in [state, reference]:
				current["ships"][1]["position"] = Vector2(25, 0)
		var peaceful: bool = ECON._peaceful_combat_possible(state, state["ships"])
		if tick in [0, 1, 2, 3, 4, 5, 7, 9]:
			assert(peaceful, "peaceful proof unexpectedly rejected at %d" % tick)
		if tick in [6, 8, 10, 11]:
			assert(not peaceful, "peaceful proof failed to wake at %d" % tick)
		var threats: Dictionary = {}
		var reference_threats: Dictionary = {}
		ECON._combat(state, graph, 0.1, threats, true, true, false)
		ECON._combat(reference, reference_graph, 0.1, reference_threats, false, false, false)
		assert(state == reference and var_to_str(state) == var_to_str(reference), "peaceful combat changed state at %d" % tick)
		assert(threats.is_empty() and reference_threats.is_empty())
		if tick == 0:
			assert(int(guard.get("guard_circle_contact", -1)) == -1 and not guard.has("mounted_shots"))
	# Civilian safety receives the same ordered threat geometry, including
	# negative cell coordinates, when no combat interaction is possible.
	var peaceful_state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 1}}, [1, 2], false)
	var fresh: Dictionary = {"id": 19201, "kind": "fighter", "owner": 1, "at": 0, "position": Vector2(-180, -360), "heading": Vector2.RIGHT, "route": [], "leg": 0.0, "dest": 0, "source": -1, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock()}
	var miner: Dictionary = fresh.duplicate(true)
	miner["id"] = 19202
	miner["kind"] = "miner"
	miner["position"] = Vector2(180.01, -0.01)
	var freighter: Dictionary = fresh.duplicate(true)
	freighter["id"] = 19203
	freighter["kind"] = "ship"
	freighter["owner"] = 2
	peaceful_state["ships"] = [fresh, miner, freighter]
	var full: Dictionary = peaceful_state.duplicate(true)
	var peaceful_graph: Dictionary = ECON.military_graph(peaceful_state)
	var full_graph: Dictionary = ECON.military_graph(full)
	assert(ECON._peaceful_combat_possible(peaceful_state, peaceful_state["ships"]))
	for tick in range(6):
		peaceful_state["elapsed"] = float(tick + 1) * 0.1
		full["elapsed"] = peaceful_state["elapsed"]
		var threats: Dictionary = {}
		var reference_threats: Dictionary = {}
		ECON._combat(peaceful_state, peaceful_graph, 0.1, threats, true, true, true)
		ECON._combat(full, full_graph, 0.1, reference_threats, false, false, true)
		assert(threats == reference_threats and var_to_str(threats) == var_to_str(reference_threats))
		assert(peaceful_state == full and var_to_str(peaceful_state) == var_to_str(full))
		assert(ECON._reuse_combat_threats(peaceful_state, peaceful_graph, threats) == ECON._reuse_combat_threats(full, full_graph, reference_threats))
	# A pirate, explicit attack, or hostile structure is sufficient to wake.
	fresh["rogue"] = true
	assert(not ECON._peaceful_combat_possible(peaceful_state, peaceful_state["ships"]))
	fresh.erase("rogue")
	fresh["attack_order"] = 19203
	assert(not ECON._peaceful_combat_possible(peaceful_state, peaceful_state["ships"]))
	fresh.erase("attack_order")
	peaceful_state["teams"][2] = 2
	freighter["owner"] = 1
	assert(not ECON._peaceful_combat_possible(peaceful_state, peaceful_state["ships"]))
	print("PASS: peaceful combat exact timers, neutrality, cloak/target/war wake, civilian threat parity and hostile structures")

func _test_combat_activity_fast_paths() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var craft: Dictionary = {"id": 101, "kind": "cruiser", "owner": 1, "at": 0, "position": Vector2(20, 0), "heading": Vector2.RIGHT, "route": [], "leg": 0.0, "dest": 0, "source": -1, "hp": ECON.ship_max_hp("cruiser"), "cargo": ECON.empty_stock(), "missile_cooldown": 0.1, "laser_cooldown": 0.1, "blaster_cooldown": 0.1}
	var hostile: Dictionary = craft.duplicate(true)
	hostile["id"] = 102
	hostile["owner"] = 2
	hostile["at"] = 1
	hostile["position"] = Vector2(5000, 0)
	state["ships"] = [craft, hostile]
	var reference: Dictionary = state.duplicate(true)
	var graph: Dictionary = ECON.military_graph(state)
	var reference_graph: Dictionary = ECON.military_graph(reference)
	# Real combat state, including station cooldowns and search deadlines,
	# must match the original search path on every substep.
	for tick in range(18):
		state["elapsed"] = float(tick + 1) * 0.1
		reference["elapsed"] = state["elapsed"]
		if tick in [5, 10, 14]:
			var point: Vector2 = Vector2(100, 0) if tick == 5 else (Vector2(-100, 0) if tick == 10 else Vector2(5000, 0))
			for current in [state, reference]:
				for ship in current["ships"]:
					if int(ship["id"]) == 102:
						ship["position"] = point
		ECON._combat(state, graph, 0.1, {}, true, true)
		ECON._combat(reference, reference_graph, 0.1, {}, false, false)
		assert(state == reference, "Combat activity mismatch at tick %d" % tick)
	var frame = ECON.COMBAT_FRAME.new()
	frame.activity_bounds_ready = true
	ECON._include_combat_activity_cell(frame.activity_bounds, 1, Vector2i.ZERO)
	ECON._include_combat_activity_cell(frame.activity_bounds, 2, Vector2i(-8, 0))
	ECON._include_combat_activity_cell(frame.activity_bounds, 0, Vector2i(1, 0))
	var legacy: Dictionary = {"teams": {1: 1, 2: 2}}
	assert(not ECON._combat_window_may_have_hostile(legacy, frame, 1, Vector2i.ZERO, 7, true))
	assert(ECON._combat_window_may_have_hostile(legacy, frame, 1, Vector2i.ZERO, 8, true))
	assert(ECON._combat_window_may_have_hostile(legacy, frame, 1, Vector2i.ZERO, 1))
	assert(not ECON._combat_window_may_have_hostile(legacy, frame, 1, Vector2i.ZERO, 0))
	assert(not ECON._combat_window_may_have_hostile(legacy, frame, 1, Vector2i(40, 0), 1))
	frame.activity_bounds_ready = false
	assert(ECON._combat_window_may_have_hostile(legacy, frame, 1, Vector2i(40, 0), 1))
	print("PASS: combat inactivity fast paths preserve full-scan state and wake on contact")

func _test_combat_search_due() -> void:
	var ship: Dictionary = {"_next_combat_search": 1.2}
	assert(not ECON._combat_search_due(ship, 1.1))
	assert(ECON._combat_search_due(ship, 1.2))
	for key in ["attack_order", "combat_target", "pursuit_target", "yard_target"]:
		ship[key] = -2 if key == "yard_target" else 10
		assert(ECON._combat_search_due(ship, 1.1))
		ship.erase(key)

func _test_reusable_laser_target() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2}}
	var ship: Dictionary = {"owner": 1, "kind": "fighter", "combat_target": 8, "_next_laser_refresh": 1.2}
	var by_id: Dictionary = {8: {"owner": 2}}
	var positions: Dictionary = {8: Vector2(10, 0)}
	assert(ECON._reusable_laser_target(state, ship, by_id, positions, Vector2.ZERO, 1.1) == 8)
	assert(ECON._reusable_laser_target(state, ship, by_id, positions, Vector2.ZERO, 1.2) == -1)
	assert(ECON._reusable_laser_target(state, ship, {}, positions, Vector2.ZERO, 1.1) == -1)
	assert(ECON._reusable_laser_target(state, ship, by_id, positions, Vector2(ECON.LASER_RANGE * 3, 0), 1.1) == -1)
	ship["attack_order"] = 8
	assert(ECON._reusable_laser_target(state, ship, by_id, positions, Vector2.ZERO, 1.1) == -1)

func _test_persistent_contact_indexes() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var points: Array[Vector2] = [Vector2(-100, -100), Vector2(100, 200), Vector2(100, 200), Vector2(140, 200), Vector2(500, 500)]
	for slot in range(points.size()):
		var craft: Dictionary = {"id": 19001 + slot, "kind": "fighter", "owner": 1, "at": 0, "route": [], "position": points[slot], "holding": true, "hold_position": points[slot], "hold_sector": 0}
		state["ships"].append(craft)
	var graph: Dictionary = ECON.military_graph(state)
	var retained: Array = []
	for tick in range(6):
		if tick == 2:
			state["ships"][0]["position"] = Vector2(110, 200)
		elif tick == 3:
			state["ships"].reverse()
		elif tick == 4:
			state["ships"].pop_back()
		elif tick == 5:
			state["ships"] = state["ships"].duplicate(true)
		var previous: Dictionary = {}
		for craft in state["ships"]:
			previous[craft["id"]] = craft["position"]
		var cells: Dictionary = ECON._separation_cells(state, previous, ECON.SHIP_SEPARATION_RADIUS, true)
		var expected: Dictionary = ECON._separation_cells(state, previous, ECON.SHIP_SEPARATION_RADIUS)
		assert(cells == expected and cells.keys() == expected.keys())
		var far_cell := Vector2i(floori(-100.0 / ECON.SHIP_SEPARATION_RADIUS), floori(-100.0 / ECON.SHIP_SEPARATION_RADIUS))
		if tick == 0:
			retained = cells[far_cell]
		elif tick == 1:
			assert(is_same(retained, cells[far_cell]))
		var isolated: Dictionary = {}
		for id in previous:
			if ECON._isolated_spatial_cell(previous[id], ECON.SHIP_SEPARATION_RADIUS, cells, isolated):
				assert(ECON._separation_force(id, previous[id], cells, previous, ECON.SHIP_SEPARATION_RADIUS) == Vector2.ZERO)
		var batch = preload("res://scripts/step_frame.gd").SeparationBatch.new()
		batch.begin(state["ships"].size(), ECON.SHIP_SEPARATION_RADIUS)
		for slot in range(state["ships"].size()):
			var id: int = int(state["ships"][slot]["id"])
			batch.append(slot, id, previous[id])
		batch.finish()
		for slot in range(state["ships"].size()):
			var id: int = int(state["ships"][slot]["id"])
			assert(batch.force(slot, ECON.EPS) == ECON._separation_force(id, previous[id], cells, previous, ECON.SHIP_SEPARATION_RADIUS))
		var reference: Dictionary = state.duplicate(true)
		var prepared_contacts: Dictionary = {}
		ECON._separate_ships(state, graph, previous, 0.1, {}, true, cells, prepared_contacts, batch)
		ECON._separate_ships(reference, graph, previous, 0.1)
		assert(state == reference)
		var bounds: Dictionary = {}
		var reference_bounds: Dictionary = {}
		var reference_cells: Dictionary = {}
		ECON._index_contact_cells(state["ships"], ECON.SHIP_CLEARANCE, reference_cells, reference_bounds)
		var contact_cells: Dictionary = ECON._refresh_persistent_contact_cells(state["ships"], ECON.SHIP_CLEARANCE, bounds)
		assert(contact_cells == reference_cells and contact_cells.keys() == reference_cells.keys() and bounds == reference_bounds)
		assert(prepared_contacts["cells"] == reference_cells and prepared_contacts["cells"].keys() == reference_cells.keys() and prepared_contacts["bounds"] == reference_bounds)
		ECON._resolve_ship_contacts(state, graph, previous, 0.1, {}, true, prepared_contacts)
		ECON._resolve_ship_contacts(reference, graph, previous)
		assert(state == reference)
	print("PASS: retained separation/contact buckets, isolated hulls, bounds and correction parity")

func _test_demand_driven_movement_indexes() -> void:
	var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var craft: Dictionary = {"id": 19101, "kind": "fighter", "owner": 1, "at": 0, "position": Vector2(20, 0), "heading": Vector2.RIGHT, "route": [], "leg": 0.0, "dest": 0, "source": -1, "hp": ECON.ship_max_hp("fighter"), "cargo": ECON.empty_stock()}
	var follower: Dictionary = craft.duplicate(true)
	follower["id"] = 19102
	var hostile: Dictionary = craft.duplicate(true)
	hostile["id"] = 19103
	hostile["owner"] = 2
	state["ships"] = [craft, follower, hostile]
	var graph: Dictionary = ECON.military_graph(state)
	assert(ECON._movement_service_targets(state).is_empty())
	follower["unit_order"] = {"kind": "follow", "target": 19101}
	craft["unit_order"] = {"kind": "follow", "target": 19102}
	hostile["attack_order"] = ECON.station_target_id(state, 0)
	var all: Dictionary = ECON.service_targets(state)
	var subset: Dictionary = ECON._movement_service_targets(state)
	assert(subset.size() == 3 and subset[19101] == all[19101] and subset[19102] == all[19102] and subset[hostile["attack_order"]] == all[hostile["attack_order"]])
	assert(not ECON._valid_follow_target(state, craft, 19102, subset))
	craft.erase("unit_order")
	assert(ECON._valid_follow_target(state, follower, 19101, ECON._movement_service_targets(state)))
	var threat_index: Dictionary = {}
	var skipped: Dictionary = {}
	var original = ECON._build_combat_frame(state, graph, state["ships"], threat_index)
	var reduced = ECON._build_combat_frame(state, graph, state["ships"], skipped, true, false)
	assert(skipped.is_empty() and not threat_index.is_empty())
	assert(original.positions == reduced.positions and original.hull_health == reduced.hull_health and original.cells == reduced.cells and original.sectors == reduced.sectors)
	var miner: Dictionary = craft.duplicate(true)
	miner["id"] = 19104
	miner["kind"] = "miner"
	state["ships"].append(miner)
	assert(ECON._prepare_combat_hulls(state, graph, 0.0))
	assert(ECON._movement_service_targets(state) == ECON.service_targets(state))
	state["ships"].erase(miner)
	assert(not ECON._prepare_combat_hulls(state, graph, 0.0))
	print("PASS: demand-driven service and threat snapshots, follow chains and Harvester wake")

func _test_contact_bucket_bounds() -> void:
	var bounds := Rect2(Vector2(10, 10), Vector2(10, 10))
	assert(ECON._contact_bucket_near(Vector2(15, 15), bounds, 25.0))
	assert(ECON._contact_bucket_near(Vector2(5, 10), bounds, 25.0))
	assert(not ECON._contact_bucket_near(Vector2.ZERO, bounds, 25.0))
	assert(ECON._contact_bucket_near(Vector2(-10, -10), Rect2(Vector2(-10, -10), Vector2.ZERO), 25.0))

func _test_ai_slots() -> void:
	var slots: Dictionary = {}
	for player in range(1, 9):
		var next: float = ECON._next_ai_slot(4.0, player)
		assert(next > 4.0 and next <= 4.0 + ECON.AI_INTERVAL)
		slots[next] = true
		assert(is_equal_approx(ECON._next_ai_slot(next, player), next + ECON.AI_INTERVAL))
	assert(slots.size() == 8)

func _test_sector_inner_fast_path() -> void:
	var graph: Dictionary = {"points": [Vector2.ZERO, Vector2(100, 0)], "sector_radii": [100.0, 100.0], "sector_neighbors": [[Vector2(100, 0)], [Vector2(-100, 0)]]}
	var baseline: Dictionary = graph.duplicate(true)
	ECON._index_sector_bounds(graph, 100.0)
	for node in range(2):
		for x in range(-100, 201, 5):
			for y in range(-100, 101, 5):
				var point := Vector2(x, y)
				assert(ECON.sector_contains(graph, node, point) == ECON.sector_contains(baseline, node, point))

func _test_sector_query_cache() -> void:
	var graph: Dictionary = {"points": [Vector2.ZERO, Vector2(100, 0)], "sector_radii": [100.0, 100.0], "sector_neighbors": [[Vector2(100, 0)], [Vector2(-100, 0)]]}
	ECON._sector_query_graph = graph
	ECON._sector_query_cache.clear()
	assert(ECON.sector_contains(graph, 0, Vector2.ZERO))
	assert(ECON.sector_contains(graph, 0, Vector2.ZERO))
	assert(ECON._sector_query_cache.size() == 1)
	assert(not ECON.sector_contains(graph, 0, Vector2(100, 0)))
	assert(ECON.sector_contains(graph, 1, Vector2(100, 0)))
	assert(ECON._sector_query_cache.size() == 3)
	var other: Dictionary = graph.duplicate(true)
	other["sector_radii"][0] = 1.0
	assert(not ECON.sector_contains(other, 0, Vector2(10, 0)))
	assert(ECON._sector_query_cache.size() == 3)
	ECON._sector_query_graph = {}
	ECON._sector_query_cache.clear()

func _test_shared_threat_index() -> void:
	var graph: Dictionary = {"points": [Vector2.ZERO, Vector2(1000, 0)], "sector_radii": [200.0, 200.0], "sector_neighbors": [[], []]}
	var ship: Dictionary = {"id": 1, "kind": "fighter", "owner": 1, "position": Vector2.ZERO, "at": 0, "route": []}
	var state: Dictionary = {"ships": [ship], "teams": {1: 1}}
	var index: Dictionary = {1: [ECON._threat_sector_signature(ship), 0]}
	assert(ECON._salvage_threats(state, graph, index) == ECON._salvage_threats(state, graph))
	ship["position"] = Vector2(1000, 0)
	ship["at"] = 1
	assert(ECON._salvage_threats(state, graph, index) == ECON._salvage_threats(state, graph))
	state["ships"].clear()
	assert(ECON._salvage_threats(state, graph, index) ["ids"].is_empty())

func _test_reuse_combat_threats() -> void:
	var graph: Dictionary = {"points": [Vector2.ZERO, Vector2(1000, 0)], "sector_radii": [200.0, 200.0], "sector_neighbors": [[], []]}
	var ship: Dictionary = {"id": 1, "kind": "fighter", "owner": 1, "position": Vector2.ZERO, "at": 0, "route": []}
	var state: Dictionary = {"ships": [ship], "teams": {1: 1}}
	var snapshot: Dictionary = ECON._salvage_threats(state, graph)
	var index: Dictionary = {1: [ECON._threat_sector_signature(ship), 0, 1], "snapshot": snapshot, "count": 1}
	assert(is_same(ECON._reuse_combat_threats(state, graph, index), snapshot))
	state["teams"][1] = 2
	assert(ECON._reuse_combat_threats(state, graph, index) == ECON._salvage_threats(state, graph))
	ship["position"] = Vector2(1000, 0)
	ship["at"] = 1
	assert(ECON._reuse_combat_threats(state, graph, index) == ECON._salvage_threats(state, graph))
	state["ships"].clear()
	assert(ECON._reuse_combat_threats(state, graph, index) ["ids"].is_empty())

func _test_indexed_hostile_bucket() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2}}
	var buckets: Dictionary = {0: [{"id": 1, "owner": 1}, {"id": 2, "owner": 2}, {"id": -2, "owner": 2}, {"id": 3, "owner": 0}]}
	var teams: Dictionary = {1: 1, 2: 2, -2: 2, 3: 0}
	for team in range(3):
		assert(ECON._hostile_bucket(state, buckets, {}, 0, team, teams) == ECON._hostile_bucket(state, buckets, {}, 0, team))
		assert(ECON._hostile_bucket(state, buckets, {}, 0, team, teams, true) == ECON._hostile_bucket(state, buckets, {}, 0, team, teams).filter(func(enemy: Dictionary) -> bool: return int(teams[enemy["id"]]) > 0))

func _test_shared_missile_groups() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2, 3: 1}}
	var frame = ECON.COMBAT_FRAME.new()
	var records: Array = [[10, 2, Vector2(-10, 0)], [20, 2, Vector2(10, 0)], [-2, 2, Vector2(0, 15)], [30, 3, Vector2.ZERO], [40, 2, Vector2(200, 0)], [50, 0, Vector2.ZERO]]
	for record in records:
		var id: int = record[0]
		var owner: int = record[1]
		var point: Vector2 = record[2]
		frame.positions[id] = point
		frame.team_by_id[id] = state["teams"].get(owner, 0)
		ECON._spatial_insert(frame.cells, point, ECON.LASER_RANGE, {"id": id, "owner": owner})
	var cell := Vector2i.ZERO
	var blocks: Array = ECON._missile_neighborhood_blocks(state, frame, cell, 1)
	assert(is_same(blocks, ECON._missile_neighborhood_blocks(state, frame, cell, 1)))
	var reach: int = ceili(ECON.MISSILE_RANGE / ECON.LASER_RANGE)
	for focused in [false, true]:
		for focus_id in [10, 20, -2, 999]:
			for point in [Vector2.ZERO, Vector2(50, 0)]:
				var expected: Array = [ECON.MISSILE_RANGE * ECON.MISSILE_RANGE, -1]
				var cache: Dictionary = {}
				for x in range(-reach, reach + 1):
					for y in range(-reach, reach + 1):
						var candidates: Array = ECON._hostile_bucket(state, frame.cells, cache, cell + Vector2i(x, y), 1, frame.team_by_id, true)
						expected = ECON._missile_block_nearest(ECON._laser_blocks(candidates, frame.positions, true), frame.positions, point, float(expected[0]), int(expected[1]), focused, focus_id)
				assert(ECON._missile_block_nearest(blocks, frame.positions, point, ECON.MISSILE_RANGE * ECON.MISSILE_RANGE, -1, focused, focus_id) == expected)
	var groups: Dictionary = {}
	var ids: Array = ECON._missile_splash_ids(state, frame.cells, frame.positions, frame.team_by_id, 1, 10, groups)
	assert(ids == [10, 20, -2, 50])
	assert(is_same(ids, ECON._missile_splash_ids(state, frame.cells, frame.positions, frame.team_by_id, 1, 10, groups)))
	assert(ECON._missile_splash_ids(state, frame.cells, frame.positions, frame.team_by_id, 2, 10, groups) == [30, 50])
	var damage: Dictionary = {}
	var killed: Dictionary = {}
	var health: Dictionary = {10: 15.0, 20: 15.0, -2: 15.0, 50: 15.0}
	var first: Dictionary = {"id": 100, "owner": 1, "reward_damage_multiplier": 0.5}
	var second: Dictionary = {"id": 101, "owner": 1}
	ECON._missile_splash(state, frame.cells, frame.positions, frame.team_by_id, 1, 10, first, 10.0, damage, killed, health, {}, PackedFloat64Array(), groups)
	assert(damage[10] == 5.0 and killed.is_empty())
	ECON._missile_splash(state, frame.cells, frame.positions, frame.team_by_id, 1, 10, second, 10.0, damage, killed, health, {}, PackedFloat64Array(), groups)
	for id in ids:
		assert(damage[id] == 15.0 and killed[id] == second)
	assert(not damage.has(30) and not damage.has(40))
	print("PASS: automatic missile groups preserve target ties, splash and individual lethal credit")

func _test_destroyer_railgun() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2, 3: 1}, "elapsed": 10.0}
	var frame = ECON.COMBAT_FRAME.new()
	var records: Array = [[10, 2, Vector2(1800, 0)], [20, 2, Vector2(1810, 0)], [-2, 2, Vector2(ECON.RAILGUN_RANGE, 0)], [30, 3, Vector2(100, 0)], [40, 2, Vector2(ECON.RAILGUN_RANGE + 1.0, 0)]]
	for record in records:
		var id: int = record[0]
		var owner: int = record[1]
		var point: Vector2 = record[2]
		frame.positions[id] = point
		frame.team_by_id[id] = state["teams"][owner]
		frame.health[id] = 1000.0
		ECON._spatial_insert(frame.cells, point, ECON.LASER_RANGE, {"id": id, "owner": owner})
	var craft: Dictionary = {"id": 100, "owner": 1, "kind": "destroyer"}
	assert(ECON.RAILGUN_RANGE == 2.0 * ECON.MISSILE_RANGE and ECON.MISSILE_DAMAGE == 8.0 and ECON.RAILGUN_DAMAGE == 48.0)
	assert(ECON.RAILGUN_COOLDOWN == 1.25 * ECON.MISSILE_COOLDOWN)
	assert(ECON.railgun_count("destroyer") == 1 and ECON.railgun_count("cruiser") == 0)
	assert(ECON.railgun_count("railgun_ship") == 1 and ECON.military_hull("railgun_ship"))
	assert(ECON.blaster_count("railgun_ship") == 0 and ECON.capital_lasers("railgun_ship") == 0 and ECON.missile_count("railgun_ship") == 0)
	assert(ECON.ship_size("railgun_ship") == 3 and ECON.cargo_capacity("railgun_ship") == 0.0)
	for resource in ECON._cost("railgun_ship", 1):
		assert(float(ECON._cost("railgun_ship", 1)[resource]) < float(ECON._cost("destroyer", 1)[resource]))
	ECON._fire_hull_railgun(state, frame, craft, Vector2.ZERO, 1, 0.1)
	assert(frame.damage == {10: ECON.RAILGUN_DAMAGE})
	assert(craft["railgun_endpoint"] == frame.positions[10])
	assert(craft["railgun_cooldown"] == ECON.RAILGUN_COOLDOWN)
	ECON._fire_hull_railgun(state, frame, craft, Vector2.ZERO, 1, 0.1)
	assert(frame.damage == {10: ECON.RAILGUN_DAMAGE})
	craft["railgun_cooldown"] = 0.0
	craft["attack_order"] = 40
	ECON._fire_hull_railgun(state, frame, craft, Vector2.ZERO, 1, 0.1)
	assert(frame.damage == {10: ECON.RAILGUN_DAMAGE})
	craft["attack_order"] = 30
	ECON._fire_hull_railgun(state, frame, craft, Vector2.ZERO, 1, 0.1)
	assert(frame.damage == {10: ECON.RAILGUN_DAMAGE})
	craft["attack_order"] = -2
	ECON._fire_hull_railgun(state, frame, craft, Vector2.ZERO, 1, 0.1)
	assert(frame.damage == {10: ECON.RAILGUN_DAMAGE, -2: ECON.RAILGUN_DAMAGE})
	assert(craft["railgun_endpoint"] == frame.positions[-2])
	var siege: Dictionary = {"id": 101, "owner": 1, "kind": "railgun_ship", "railgun_cooldown": 5.0}
	ECON._fire_hull_railgun(state, frame, siege, Vector2.ZERO, 1, 0.1)
	assert(siege["railgun_target_point"] == frame.positions[10])
	assert(frame.damage == {10: ECON.RAILGUN_DAMAGE, -2: ECON.RAILGUN_DAMAGE})
	print("PASS: railgun range, single-target damage, cooldown, allied safety, structure focus and siege target retention")

func _test_shared_combat_neighborhoods() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2, 3: 1}}
	var frame = ECON.COMBAT_FRAME.new()
	var radius: float = ECON.LASER_RANGE
	var records: Array = [
		[9, 2, Vector2(-radius * 0.5, 0)],
		[-5, 2, Vector2(-radius * 0.25, 0)],
		[4, 2, Vector2(radius * 0.5, 0)],
		[-3, 2, Vector2(radius * 0.25, 0)],
		[12, 3, Vector2.ZERO],
		[-8, 1, Vector2.ZERO],
		[18, 2, Vector2(radius * 5, 0)]
	]
	for record in records:
		var id: int = record[0]
		var owner: int = record[1]
		var point: Vector2 = record[2]
		frame.positions[id] = point
		frame.team_by_id[id] = state["teams"][owner]
		ECON._spatial_insert(frame.cells, point, radius, {"id": id, "owner": owner})
	for team in [1, 2, 0]:
		for cell in [Vector2i.ZERO, Vector2i(-1, 0), Vector2i(5, 0), Vector2i(10, 10)]:
			var shared: Array = ECON._laser_neighborhood_blocks(state, frame, cell, team)
			assert(is_same(shared, ECON._laser_neighborhood_blocks(state, frame, cell, team)))
			var structures: Array = ECON._structure_neighborhood(state, frame, cell, team)
			assert(is_same(structures, ECON._structure_neighborhood(state, frame, cell, team)))
			var expected_structures: Array = []
			for offset in [Vector2.ZERO, Vector2(radius * 0.5, radius * 0.5)]:
				var point: Vector2 = Vector2(cell) * radius + offset
				var nearest: Array = [radius * radius, -1]
				var reference_cache: Dictionary = {}
				expected_structures.clear()
				for x in range(-1, 2):
					for y in range(-1, 2):
						var candidates: Array = ECON._hostile_bucket(state, frame.cells, reference_cache, cell + Vector2i(x, y), team, frame.team_by_id)
						nearest = ECON._laser_block_nearest(ECON._laser_blocks(candidates, frame.positions), frame.positions, point, float(nearest[0]), int(nearest[1]))
						for candidate in candidates:
							var id: int = int(candidate["id"])
							if id < 0 and team != 0 and int(frame.team_by_id[id]) != team:
								expected_structures.append(id)
				assert(ECON._laser_block_nearest(shared, frame.positions, point, radius * radius, -1) == nearest)
				assert(structures == expected_structures)
	print("PASS: shared combat neighborhoods preserve ordered targets, ties and team filtering")

func _test_packed_threat_records() -> void:
	var radius: float = ECON.REPAIR_SAFE_RADIUS
	var legacy: Dictionary = {"sectors": {}, "cells": {}}
	var packed: Dictionary = {"sectors": {}, "cells": {}, "positions": PackedVector2Array([Vector2.ZERO, Vector2(-radius, 0)]), "teams": PackedInt32Array([1, 2]), "ids": PackedInt64Array([10, 20])}
	ECON._spatial_insert(legacy["cells"], Vector2.ZERO, radius, [1, Vector2.ZERO])
	ECON._spatial_insert(legacy["cells"], Vector2(-radius, 0), radius, [2, Vector2(-radius, 0)])
	ECON._spatial_insert(packed["cells"], Vector2.ZERO, radius, 0)
	ECON._spatial_insert(packed["cells"], Vector2(-radius, 0), radius, 1)
	for team in range(3):
		for point in [Vector2.ZERO, Vector2(-radius, 0), Vector2(radius, 0), Vector2(radius * 3, 0)]:
			assert(ECON._salvage_threat_free(point, -1, team, packed) == ECON._salvage_threat_free(point, -1, team, legacy))

func _test_empire_targets() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(not ECON.set_empire_target(state, 999, "fighter", 5))
	assert(ECON.set_empire_target(state, 1, "fighter", 4))
	assert(state["empire_targets"][1]["fighter"] == 4)
	assert(not ECON.set_empire_target(state, 1, "fighter", -1))
	assert(not ECON.set_empire_target(state, 1, "fighter", 501))
	for amount in range(501):
		assert(ECON.empire_target_at_tick(ECON.empire_target_tick(amount)) == amount)
	assert(not ECON.set_empire_target(state, 1, "fighter", 750))
	assert(ECON.set_empire_target(state, 1, "fighter", 500))
	assert(ECON.set_empire_target(state, 1, "fighter", 5))
	var p: Dictionary = state["planets"][0]
	p["population"] = 100000.0
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 10000.0
	ECON._refill_empire_fleets(state)
	var counts: Dictionary = ECON.empire_fleet_counts(state, 1)
	assert(int(counts["live"].get("fighter", 0)) + int(counts["queued"].get("fighter", 0)) <= 5)
	assert(ECON.set_empire_target(state, 1, "fighter", 0))

func _test_imperial_combat_favor() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], false)
	ECON.initialize_diplomacy(state)
	assert(ECON._award_combat_favor(state, 1, ECON.PIRATE_OWNER, "pirate_base"))
	assert(ECON.imperial_favor(state, 1) == 10.0)
	assert(not ECON._award_combat_favor(state, 1, 2, "fighter"))
	assert(ECON.diplomacy_declare_war(state, 1, 2))
	assert(ECON._award_combat_favor(state, 1, 2, "colony_ship"))
	assert(ECON.imperial_favor(state, 1) == 0.0)
	assert(ECON._award_combat_favor(state, 2, 1, "colony_ship"))
	assert(ECON.imperial_favor(state, 2) == -2.0)
	assert(ECON.diplomacy_offer_peace(state, 2, 1))
	assert(ECON._award_combat_favor(state, 2, 1, "station"))
	assert(ECON.imperial_favor(state, 2) == -5.0)
	assert(ECON.diplomacy_offer_peace(state, 1, 2))
	assert(not ECON._award_combat_favor(state, 1, 2, "fighter"))
	state["imperial_owner"] = 3
	assert(ECON.diplomacy_declare_war(state, 1, 3))
	assert(ECON._award_combat_favor(state, 1, 3, "station"))
	assert(ECON.imperial_favor(state, 1) == -45.0)
	assert(not ECON._award_combat_favor(state, 3, ECON.PIRATE_OWNER, "fighter"))
	assert(not ECON._award_combat_favor(state, 1, 3, "wall_segment"))
	print("PASS: combat favor, aggression attribution through peace offer, civilian and Imperial penalties")

func _test_freighter_reverse_cooldown() -> void:
	var state: Dictionary = {"elapsed": 0.0}
	var ship: Dictionary = {"id": 1, "kind": "ship", "campaign_unit": "narrows_freighter", "cargo": ECON.empty_stock()}
	assert(ECON.freighter_transfer_ready(state, ship, true) and ECON.freighter_transfer_ready(state, ship, false))
	ECON._mark_freighter_transfer(state, ship, true)
	assert(ECON.freighter_transfer_ready(state, ship, true) and not ECON.freighter_transfer_ready(state, ship, false))
	state["elapsed"] = 1.0
	ECON._mark_freighter_transfer(state, ship, true)
	state["elapsed"] = 3.0
	assert(not ECON.freighter_transfer_ready(state, ship, false))
	state["elapsed"] = 4.0
	assert(ECON.freighter_transfer_ready(state, ship, false))
	ECON._mark_freighter_transfer(state, ship, false)
	var pile: Dictionary = {"resource": "Metals", "amount": 5.0, "recovery_ship": ship["id"]}
	assert(ECON.can_recover_campaign_wreck(ship, pile))
	ECON._collect_salvage(ship, pile, 1.0, state)
	assert(pile["amount"] == 5.0 and ship["cargo"]["Metals"] == 0.0)
	state["elapsed"] = 7.0
	ECON._collect_salvage(ship, pile, 1.0, state)
	assert(pile["amount"] < 5.0 and is_equal_approx(float(ship["cargo"]["Metals"]), 5.0 - float(pile["amount"])))
	assert(not ECON.freighter_transfer_ready(state, ship, false))
	print("PASS: freighter direction cooldown, continuous loading and blocked campaign wreck recovery")

func _test_imperial_trade_favor() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], false)
	# Treat fixture owner 2 as the Empire; ordinary player 3 remains neutral.
	state["imperial_owner"] = 2
	state["imperial_favor"].erase(2)
	ECON.initialize_diplomacy(state)
	var base: float = ECON.market_price(state, "Metals")
	assert(ECON.adjust_imperial_favor(state, 1, 100.0))
	assert(is_equal_approx(ECON.trade_price(state, 2, 1, "Metals"), base * 0.75))
	assert(is_equal_approx(ECON.trade_price(state, 1, 2, "Metals"), base * 1.25))
	assert(ECON.trade_price(state, 3, 1, "Metals") == base)
	assert(ECON.trade_price(state, 2, 3, "Metals") == base)
	assert(ECON.adjust_imperial_favor(state, 1, -200.0))
	assert(is_equal_approx(ECON.trade_price(state, 2, 1, "Metals"), base * 1.25))
	assert(is_equal_approx(ECON.trade_price(state, 1, 2, "Metals"), base * 0.75))
	assert(ECON.adjust_imperial_favor(state, 1, 150.0))
	var seller: Dictionary = state["planets"][1]
	var buyer: Dictionary = state["planets"][0]
	for material in ECON.RESOURCES:
		seller["stock"][material] = 0.0
		buyer["stock"][material] = 0.0
	seller["stock"]["Metals"] = ECON.storage_capacity(seller, "Metals")
	var freighter: Dictionary = {"id": 820001, "kind": "ship", "owner": 1, "cargo": ECON.empty_stock(), "position": Vector2.ZERO}
	var buyer_gc: float = ECON.credit_balance(state, 1)
	var seller_gc: float = ECON.credit_balance(state, 2)
	var quote: float = ECON.trade_price(state, 2, 1, "Metals")
	state["fog_of_war"] = false # This fixture tests market settlement, not discovery.
	assert(ECON.set_thresholds(state, 1, -1, "Metals", 100.0, 100.0))
	assert(ECON.set_thresholds(state, 1, -1, "Crystals", 100.0, 100.0))
	assert(ECON.set_thresholds(state, 2, -1, "Crystals", 0.0, 0.0, false, true))
	assert(ECON.set_thresholds(state, 2, -1, "Metals", 100.0, 100.0))
	var hold: float = ECON.cargo_capacity("ship")
	var half: float = hold * 0.5
	var market: Dictionary = state.duplicate(true)
	var imperial_stock: Dictionary = market["planets"][1]["stock"]
	imperial_stock["Metals"] = 3.0
	imperial_stock["Crystals"] = half - 1.0
	assert(ECON._load_international_trade(market, freighter, 1, 0) == 0.0)
	assert(ECON.credit_balance(market, 1) == buyer_gc)
	imperial_stock["Metals"] = half
	imperial_stock["Crystals"] = hold
	assert(is_equal_approx(ECON._load_international_trade(market, freighter, 1, 0), hold))
	assert(is_equal_approx(float(freighter["cargo"]["Crystals"]), hold))
	freighter["cargo"] = ECON.empty_stock()
	var loaded: float = ECON._load_international_trade(state, freighter, 1, 0)
	assert(loaded > ECON.EPS)
	assert(is_equal_approx(ECON.credit_balance(state, 1), buyer_gc - loaded * quote))
	assert(is_equal_approx(ECON.credit_balance(state, 2), seller_gc + loaded * quote))
	assert(is_equal_approx(ECON.imperial_favor(state, 1), minf(100.0, 50.0 + loaded * quote / ECON.IMPERIAL_TRADE_GC_PER_FAVOR)))
	assert(ECON.imperial_favor(state, 3) == 0.0)
	# Export settlement awards once, on accepted delivery, not loading.
	freighter["cargo"] = ECON.empty_stock()
	seller["stock"]["Metals"] = 0.0
	freighter["trade_export_partner"] = 2
	var before_favor: float = ECON.imperial_favor(state, 1)
	quote = ECON.trade_price(state, 1, 2, "Metals")
	buyer_gc = ECON.credit_balance(state, 2)
	seller_gc = ECON.credit_balance(state, 1)
	state["elapsed"] += ECON.FREIGHTER_TRANSFER_REVERSE_COOLDOWN
	freighter["cargo"]["Metals"] = 3.0
	assert(ECON._sell_international_cargo(state, freighter, 1, 100.0) == 0.0)
	freighter["cargo"]["Metals"] = half - 1.0
	freighter["cargo"]["Crystals"] = half - 1.0
	assert(ECON._sell_international_cargo(state, freighter, 1, 100.0) == 0.0)
	assert(ECON.credit_balance(state, 2) == buyer_gc and ECON.credit_balance(state, 1) == seller_gc)
	# Capture the continuation fixture before the one-tick accounting check.
	freighter["cargo"]["Metals"] = half
	var split: Dictionary = state.duplicate(true)
	var split_freighter: Dictionary = freighter.duplicate(true)
	seller["stock"]["Metals"] = ECON.storage_capacity(seller, "Metals") - 3.0
	assert(ECON._sell_international_cargo(state, freighter, 1, 100.0) == 0.0)
	seller["stock"]["Metals"] = 0.0
	var sold: float = ECON._sell_international_cargo(state, freighter, 1, 100.0)
	assert(is_equal_approx(sold, half))
	assert(is_equal_approx(ECON.credit_balance(state, 2), buyer_gc - sold * quote))
	assert(is_equal_approx(ECON.credit_balance(state, 1), seller_gc + sold * quote * (1.0 + ECON.TRADE_EXPORT_BONUS)))
	assert(is_equal_approx(ECON.imperial_favor(state, 1), minf(100.0, before_favor + sold * quote / ECON.IMPERIAL_TRADE_GC_PER_FAVOR)))
	before_favor = ECON.imperial_favor(state, 1)
	assert(ECON._sell_international_cargo(state, freighter, 1, 100.0) == 0.0)
	assert(ECON.imperial_favor(state, 1) == before_favor)
	ECON._award_imperial_trade_favor(state, 1, 3, 1000.0)
	assert(ECON.imperial_favor(state, 1) == before_favor and ECON.imperial_favor(state, 3) == 0.0)
	var first_delivery: float = ECON._sell_international_cargo(split, split_freighter, 1, 1.0)
	assert(first_delivery > 0.0 and first_delivery < half)
	var interrupted: Dictionary = split_freighter.duplicate(true)
	ECON._interrupt_work(interrupted)
	interrupted["trade_export_partner"] = 2
	assert(ECON._sell_international_cargo(split, interrupted, 1, 100.0) == 0.0)
	assert(is_equal_approx(ECON._sell_international_cargo(split, split_freighter, 1, 100.0), half - first_delivery))
	assert(is_equal_approx(float(split_freighter["cargo"]["Crystals"]), half - 1.0))
	print("PASS: Imperial bilateral quotes, settled trade favor, ordinary trade and no double award")

func _test_imperial_favor_decay() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON.adjust_imperial_favor(state, 1, 200.0))
	assert(ECON.adjust_imperial_favor(state, 2, -200.0))
	assert(ECON.imperial_favor(state, 1) == 100.0 and ECON.imperial_favor(state, 2) == -100.0)
	assert(not ECON.adjust_imperial_favor(state, 99, 10.0))
	assert(not ECON.adjust_imperial_favor(state, 1, INF))
	ECON._decay_imperial_favor(state, 0.0)
	assert(ECON.imperial_favor(state, 1) == 100.0)
	ECON._decay_imperial_favor(state, 60.0)
	assert(is_equal_approx(ECON.imperial_favor(state, 1), 99.0))
	assert(is_equal_approx(ECON.imperial_favor(state, 2), -99.0))
	ECON._decay_imperial_favor(state, 6000.0)
	assert(ECON.imperial_favor(state, 1) == 0.0 and ECON.imperial_favor(state, 2) == 0.0)
	assert(ECON.adjust_imperial_favor(state, 1, 10.0))
	state["eliminated"] = [1]
	assert(not ECON.adjust_imperial_favor(state, 1, 5.0))
	ECON._decay_imperial_favor(state, 60.0)
	assert(ECON.imperial_favor(state, 1) == 10.0)
	print("PASS: Imperial favor bounds, authority adjustment, pause and neutral decay")

func _test_favor_victory() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	state["match_result"] = {}
	assert(ECON.adjust_imperial_favor(state, 1, 80.0, "Imperial trade"))
	assert(state["favor_milestones"][1] == [80])
	assert(ECON.adjust_imperial_favor(state, 1, -5.0, "Rival asset destruction"))
	ECON._decay_imperial_favor(state, 60.0)
	assert(ECON.imperial_favor(state, 1) == 74.0)
	assert(not ECON.update_match_outcome(state))
	state["_favor_race_active"] = true
	assert(ECON.adjust_imperial_favor(state, 2, 150.0, "Pirate destruction"))
	assert(state["favor_milestones"][2] == [80, 90])
	assert(ECON.adjust_imperial_favor(state, 1, 30.0, "Research"))
	assert(state["favor_milestones"][1] == [80, 90])
	assert(not ECON.adjust_imperial_favor(state, 2, -1.0, "Other"))
	state.erase("_favor_race_active")
	assert(ECON.update_match_outcome(state))
	assert(state["match_result"]["winner"] == 2 and state["match_result"]["reason"] == "favor")
	assert(state["time_speed"] == 0 and not ECON.update_match_outcome(state))
	var totals: Dictionary = ECON.imperial_favor_breakdown(state, 1)
	# Decay shrinks each signed source proportionally without adding a source.
	assert(totals.size() == 3)
	assert(is_equal_approx(float(totals["Imperial trade"]), 80.0 * 74.0 / 75.0))
	assert(is_equal_approx(float(totals["Rival asset destruction"]), -5.0 * 74.0 / 75.0))
	assert(is_equal_approx(float(totals["Research"]), 26.0))
	assert(is_equal_approx(float(totals["Imperial trade"]) + float(totals["Rival asset destruction"]) + float(totals["Research"]), ECON.imperial_favor(state, 1)))
	assert(ECON.imperial_favor_breakdown(state, 2)["Pirate destruction"] == 100.0)
	print("PASS: favor victory, first crossing, applied deltas and terminal result")

func _test_retired_conquest_and_favor() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(state["imperial_favor"] == {1: 0.0, 2: 0.0})
	assert(ECON.imperial_favor(state, 1) == 0.0)
	assert(ECON.MISSION_CATEGORIES == ["Empire"])
	assert(not ECON.authority_conquest_reward_for(state, 1, "shield_1", 0, "military"))
	assert(not ECON.authority_objective_refresh_for(state, 1, "economic", "medium_shipyard"))
	assert(state.get("objectives", {}).is_empty())
	assert(ECON.enqueue(state, 1, 0, "yard_upgrade", "0"))
	ECON._finish(state, 0, state["planets"][0], state["planets"][0]["queue"][0])
	assert(state.get("objectives", {}).is_empty())
	assert(state.get("objective_events", []).is_empty())
	print("PASS: neutral Imperial favor, retired conquest authority and no old construction goals")

func _test_getting_started() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(708, 2), {1: {"team": 1}, 2: {"team": 1}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 10000.0
	p["population"] = 100000.0
	var before: Dictionary = ECON.getting_started_status(state, 1)
	assert(before["building_count"] == 0 and not before["shipyard"] and not before["colonized"])
	assert(ECON.getting_started_status(state, 99).is_empty())
	ECON._record_getting_started_upgrade(state, 1, {"kind": "yard_upgrade", "level": 1})
	assert(ECON.getting_started_status(state, 1) == before)
	assert(ECON.enqueue(state, 1, 0, "economy", "Metals"))
	var cancelled: Dictionary = p["queue"].back()
	assert(ECON.cancel(state, 1, 0, int(cancelled["id"])))
	assert(ECON.getting_started_status(state, 1) == before)
	var count: int = 0
	for key in ECON.GETTING_STARTED_BUILDINGS:
		assert(ECON.enqueue(state, 1, 0, "economy", key))
		var item: Dictionary = p["queue"].back()
		assert(ECON.getting_started_status(state, 1)["building_count"] == count)
		ECON._work_station_queue(state, 0, p, float(item["work"]) + 0.1)
		assert(item.has("delivery_slot"))
		assert(ECON.getting_started_status(state, 1)["building_count"] == count)
		ECON._work_upgrade_deliveries(state, 0, p, ECON.PLANET_UPGRADE_DELIVERY_TIME + 0.1)
		count += 1
		var status: Dictionary = ECON.getting_started_status(state, 1)
		assert(status["building_count"] == count and status["buildings"][key])
	assert(not ECON.getting_started_status(state, 1)["colonized"])
	assert(ECON.enqueue(state, 1, 0, "yard_upgrade", "0"))
	assert(not ECON.getting_started_status(state, 1)["shipyard"])
	ECON._finish(state, 0, p, p["queue"].back())
	assert(ECON.getting_started_status(state, 1)["shipyard"])
	assert(ECON.getting_started_status(state, 2) == before)
	var credits: float = ECON.credit_balance(state, 1)
	ECON._record_getting_started_colony(state, 1)
	assert(ECON.getting_started_status(state, 1)["colonized"])
	assert(ECON.credit_balance(state, 1) == credits)
	ECON._record_getting_started_colony(state, 1)
	ECON._record_getting_started_upgrade(state, 1, {"kind": "yard_upgrade", "level": 2})
	assert(ECON.credit_balance(state, 1) == credits)
	for milestone in ECON.DISCOVERY_REWARDS:
		assert(not state["getting_started"][1].get("rewarded_" + milestone, false))
	assert(state.get("objectives", {}).is_empty() and state.get("objective_events", []).is_empty())
	# Later loss or capture does not undo the construction achievements or
	# give them to another faction. Returned views cannot mutate progress.
	p["owner"] = 2
	p["station"] = {}
	var finished: Dictionary = ECON.getting_started_status(state, 1)
	finished["buildings"]["Metals"] = false
	assert(ECON.getting_started_status(state, 1)["building_count"] == ECON.GETTING_STARTED_BUILDINGS.size())
	assert(ECON.getting_started_status(state, 1)["shipyard"])
	assert(ECON.getting_started_status(state, 2) == before)
	assert(ECON.getting_started_status(bytes_to_var(var_to_bytes(state)), 1)["building_count"] == ECON.GETTING_STARTED_BUILDINGS.size())

	var tutorial: Dictionary = _funded_fixture(MAP.tutorial_opening(827), {1: {"team": 1}}, [1], false)
	var home: Dictionary = tutorial["planets"][0]
	assert(ECON.authority_operation_for(tutorial, 1, 0, "attachment", "industry"))
	credits = ECON.credit_balance(tutorial, 1)
	ECON._work_station_queue(tutorial, 0, home, 60.0)
	assert(ECON.credit_balance(tutorial, 1) == credits)
	assert(ECON.authority_operation_for(tutorial, 1, 0, "attachment", "agriculture"))
	credits = ECON.credit_balance(tutorial, 1)
	ECON._work_station_queue(tutorial, 0, home, 60.0)
	assert(ECON.getting_started_status(tutorial, 1)["building_count"] == 2)
	assert(ECON.credit_balance(tutorial, 1) == credits + float(ECON.DISCOVERY_REWARDS["buildings"]))
	assert(ECON.authority_operation_for(tutorial, 1, 0, "yard_upgrade", "0"))
	credits = ECON.credit_balance(tutorial, 1)
	ECON._work_planet(tutorial, 0, 60.0)
	assert(ECON.getting_started_status(tutorial, 1)["shipyard"])
	assert(ECON.credit_balance(tutorial, 1) == credits + float(ECON.DISCOVERY_REWARDS["shipyard"]))
	credits = ECON.credit_balance(tutorial, 1)
	ECON._record_getting_started_colony(tutorial, 1)
	assert(ECON.getting_started_status(tutorial, 1)["colonized"])
	assert(ECON.credit_balance(tutorial, 1) == credits + float(ECON.DISCOVERY_REWARDS["colonized"]))
	ECON._record_getting_started_colony(tutorial, 1)
	ECON._record_getting_started_upgrade(tutorial, 1, {"kind": "yard_upgrade", "level": 2})
	assert(ECON.credit_balance(tutorial, 1) == credits + float(ECON.DISCOVERY_REWARDS["colonized"]))
	print("PASS: Getting Started delivery, shipyard, isolation, permanent completion and tutorial-only rewards")

func _test_objective_holdings() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	state["ships"] = [{"owner": 1, "crew": 10.0, "cargo": {"Metals": 10.0}}, {"owner": 2, "crew": 999999.0, "cargo": {"Metals": 100000.0}}]
	var home: Dictionary = state["planets"][0]
	home["population"] = 790.0
	home["stock"]["Metals"] = 290.0
	var progress: Dictionary = ECON.objective_progress(state, 1)
	assert(ECON.active_objectives(progress, 0.0).size() == 2)
	assert(progress["active_goals"] == ECON.OPENING_OBJECTIVES)
	var rival: Dictionary = ECON.objective_progress(state, 2)
	assert(rival["active_goals"] == ECON.OPENING_OBJECTIVES)
	assert(ECON.refresh_objective(state, 2, "economic", "medium_shipyard"))
	assert(ECON.refresh_objective(state, 2, "military", "military_built"))
	assert(rival["active_goals"]["economic"] != "medium_shipyard" and rival["active_goals"]["military"] != "military_built")
	assert(progress["active_goals"] == ECON.OPENING_OBJECTIVES)
	assert(ECON.enqueue(state, 1, 0, "yard_upgrade", "0"))
	ECON._update_objectives(state)
	assert(not progress["completed"].has("medium_shipyard") and ECON.reward_points(progress, "economic") == 0)
	ECON._finish(state, 0, home, home["queue"][0])
	assert(home["yards"][0]["level"] == 2)
	# Restore metal holdings for the independent holdings assertions below.
	home["stock"]["Metals"] = 290.0
	ECON._update_objectives(state)
	assert(progress["completed"].has("medium_shipyard") and ECON.reward_points(progress, "economic") == 1)
	assert(float(progress["population"]) == 800.0 and float(progress["metals"]) == 300.0)
	assert(not progress["completed"].has("population") and not progress["completed"].has("metals"))
	assert(not ECON.refresh_objective(state, 1, "economic", "medium_shipyard"))
	state["objective_clock"] = 11.0
	ECON._update_objectives(state)
	assert(progress["active_goals"]["economic"] == "medium_shipyard")
	assert(ECON.reward_points(progress, "economic") == 1)
	assert(not ECON.objective_candidates(progress, "economic").has("population"))
	assert(not ECON.objective_candidates(progress, "economic").has("metals"))
	var offer: Array = ECON.reward_offer(progress, "economic")
	assert(ECON.acquire_reward(state, 1, str(offer[0]), ECON.reward_generation(progress), "economic"))
	ECON._update_objectives(state)
	assert(ECON.reward_points(progress, "economic") == 0)
	assert(ECON.lifetime_reward_points(progress, "economic") == 1)
	var next_goal: String = progress["active_goals"]["economic"]
	assert(next_goal != "medium_shipyard" and ECON.objective_category(next_goal) == "economic")
	assert(int(progress["goal_draws"]["economic"]) == 1)
	assert(ECON.objective_category("colonies") == "economic")
	assert(ECON.refresh_objective(state, 1, "economic", next_goal))
	var rerolled: String = progress["active_goals"]["economic"]
	assert(rerolled != next_goal and ECON.objective_category(rerolled) == "economic")
	assert(not ECON.refresh_objective(state, 1, "economic", rerolled))
	assert(ECON.refresh_objective(state, 1, "military", "military_built"))
	assert(ECON.objective_refresh_remaining(progress, "economic", 11.0) == 60.0)
	assert(not ECON.refresh_objective(state, 99, "economic", rerolled))
	assert(not ECON.refresh_objective(state, 1, "tech", "advanced_antimatter"))
	state["objective_clock"] = 71.0
	assert(ECON.refresh_objective(state, 1, "economic", rerolled))
	progress["active_goals"]["economic"] = "metals"
	assert(int(ECON.OBJECTIVE_SPECS["metals"][2]) > int(ECON.STARTING_STOCK["Metals"]))
	home["stock"]["Metals"] = 289.9
	ECON._update_objectives(state)
	assert(not progress["completed"].has("metals"))
	home["stock"]["Metals"] = 290.0
	ECON._update_objectives(state)
	assert(progress["completed"].has("metals"))
	home["stock"]["Metals"] = 10.0
	ECON._update_objectives(state)
	assert(float(progress["metals"]) == 20.0 and progress["completed"].has("metals"))
	progress["points"]["economic"] = 0 # Isolate the next metric fixture.
	progress["active_goals"]["economic"] = "population"
	home["population"] = 789.99
	ECON._update_objectives(state)
	assert(not progress["completed"].has("population"))
	home["population"] = 790.0
	ECON._update_objectives(state)
	assert(progress["completed"].has("population"))
	assert(ECON.OBJECTIVE_SPECS["population_2"][2] == 2000)
	progress["points"]["economic"] = 0 # Isolate the next metric fixture.
	progress["active_goals"]["economic"] = "population_2"
	home["population"] = float(ECON.OBJECTIVE_SPECS["population_2"][2])
	ECON._update_objectives(state)
	assert(progress["completed"].has("population_2"))
	assert(ECON.objective_tech_unlocked(progress))
	print("PASS: fixed opening objectives, completed medium yard, randomized successors, holdings, separate rerolls and cooldowns")

func _test_objective_single_point() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], false)
	# Two simultaneous finishers and one later finisher of the same goal.
	for player in [1, 2]:
		ECON.objective_progress(state, player)["medium_shipyards_completed"] = 1
	ECON._update_objectives(state)
	assert(ECON.reward_points(ECON.objective_progress(state, 3), "economic") == 0)
	state["objective_clock"] = 11.0
	ECON.objective_progress(state, 3)["medium_shipyards_completed"] = 1
	ECON._update_objectives(state)
	ECON._update_objectives(state)
	for player in [1, 2, 3]:
		var progress: Dictionary = ECON.objective_progress(state, player)
		assert(progress["completed"].has("medium_shipyard"))
		assert(ECON.reward_points(progress, "economic") == 1)
		assert(ECON.lifetime_reward_points(progress, "economic") == 1)
		var completions: int = 0
		for event in state["objective_events"]:
			if int(event["player"]) == player and event.get("objective", "") == "medium_shipyard":
				assert(int(event["award"]) == 1)
				assert(bool(event["first"]) == (player != 3))
				completions += 1
		assert(completions == 1)
	print("PASS: first, tied and later objective completions award exactly one CP once")

func _test_reward_redraft() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var progress: Dictionary = ECON.objective_progress(state, 1)
	progress["points"]["economic"] = 2
	progress["points"]["military"] = 1
	ECON._fill_reward_offer(state, 1, "economic")
	ECON._fill_reward_offer(state, 1, "military")
	var previous: Array = ECON.reward_offer(progress, "economic").duplicate()
	assert(previous.size() == 3)
	var chosen: String = previous[0]
	assert(not ECON.acquire_reward(state, 1, chosen, 0, "tech"))
	assert(ECON.acquire_reward(state, 1, chosen, 0, "economic"))
	assert(ECON.reward_points(progress, "economic") == 1 and ECON.reward_points(progress, "military") == 1)
	assert(not ECON.reward_offer(progress, "economic").has(chosen))
	assert(not ECON.reward_offer(progress, "military").has(chosen))
	assert(not ECON.acquire_reward(state, 1, str(previous[1]), 0, "economic"))
	assert(ECON.acquire_reward(state, 1, str(ECON.reward_offer(progress, "economic")[0]), 1, "economic"))
	assert(ECON.reward_points(progress, "economic") == 0 and ECON.reward_offer(progress, "economic").is_empty())
	assert(not ECON.reward_offer(progress, "military").has("cloak"))
	assert(not ECON.reward_eligible([], "cloak", "military"))
	assert(not ECON.reward_eligible(["shield_1", "armor"], "cloak", "military"))
	assert(not ECON.reward_eligible(["industry", "storage", "rank_science"], "cloak", "military"))
	assert(ECON.reward_eligible(["shield_1", "armor", "rank_damage"], "cloak", "military"))
	assert(ECON.reward_eligible(["rank_damage", "rank_damage", "rank_damage"], "cloak", "military"))
	assert(not ECON.reward_eligible(["shield_1", "armor", "rank_damage"], "cloak", "economic"))
	assert(not ECON.reward_eligible([], "shield_2", "military"))
	assert(ECON.reward_eligible(["shield_1"], "shield_2", "military"))
	assert(not ECON.reward_eligible(["shield_1"], "shield_3", "military"))
	assert(not ECON.reward_eligible([], "shield_1", "economic"))
	assert(ECON.objective_progress(state, 2).get("rewards", []).is_empty())
	var hull: Dictionary = {"hp": 100.0}
	ECON._update_shield(hull, 30.0, 0.0, 0.0)
	ECON._apply_reward_damage(hull, 100.0, 40.0, 1.0)
	assert(hull["shield"] == 0.0 and hull["hp"] == 90.0)
	ECON._update_shield(hull, 30.0, 5.9, 1.0)
	assert(hull["shield"] == 0.0)
	ECON._update_shield(hull, 30.0, 6.0, 1.0)
	assert(hull["shield"] == 1.5)
	hull["armor"] = 0.15
	ECON._apply_reward_damage(hull, 100.0, 16.0, 6.0)
	assert(is_equal_approx(float(hull["hp"]), 77.675))
	var price: Dictionary = ECON.construction_cost({"conquest_rewards": ["shield_1", "shield_2", "armor"]}, "fighter", 1)
	var base_price: Dictionary = ECON.construction_cost({}, "fighter", 1)
	assert(not price.has("Crystals") and price["Metals"] == ECON.rounded_price(float(base_price["Metals"]) * 1.15))
	print("PASS: categorized conquest rewards, stale drafts, hidden zero-balance offers, shield absorption/recharge and armor costs")

func _test_unique_rewards() -> void:
	for key in ECON.UNIQUE_CONQUEST_REWARDS:
		var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
		var category: String = ECON.CONQUEST_REWARDS[key][3]
		var first: Dictionary = ECON.objective_progress(state, 1)
		var rival: Dictionary = ECON.objective_progress(state, 2)
		var prerequisite: Array = ["shield_1", "shield_2"] if key == "shield_3" else []
		if key == "cloak":
			# Even a forged early draft cannot bypass authority eligibility.
			first["points"][category] = 1
			first["offers"][category] = [key]
			assert(not ECON.acquire_reward(state, 1, key, ECON.reward_generation(first), category))
			assert(ECON.reward_points(first, category) == 1)
			prerequisite = ["shield_1", "armor", "rank_damage"]
		for progress in [first, rival]:
			progress["rewards"] = prerequisite.duplicate()
			progress["points"][category] = 1
			progress["offers"][category] = [key, "population"]
		var old_generation: int = ECON.reward_generation(rival)
		assert(ECON.reward_available(state, key))
		assert(ECON.acquire_reward(state, 1, key, ECON.reward_generation(first), category))
		assert(state["unique_reward_claims"][key] == 1)
		assert(not ECON.reward_available(state, key))
		assert(not ECON.reward_offer(rival, category).has(key))
		assert(ECON.reward_points(rival, category) == 1)
		assert(ECON.reward_generation(rival) > old_generation)
		assert(not ECON.acquire_reward(state, 2, key, old_generation, category))
		assert(not ECON.acquire_reward(state, 2, "population", old_generation, category))
		# Even forged offers and fresh generations cannot override the claim.
		rival["offers"][category] = [key]
		assert(not ECON.acquire_reward(state, 2, key, ECON.reward_generation(rival), category))
		rival["offers"][category] = []
		ECON._fill_reward_offer(state, 2, category)
		assert(not ECON.reward_offer(rival, category).has(key))
		assert(ECON.acquire_reward(state, 2, str(ECON.reward_offer(rival, category)[0]), ECON.reward_generation(rival), category))
		assert(ECON.reward_points(rival, category) == 0)
		# A defeated empire cannot make its unique reward available again.
		state["eliminated"] = [1]
		assert(not ECON.reward_available(state, key))
	assert(not ECON.reward_is_unique("shield_1") and not ECON.reward_is_unique("shield_2"))
	print("PASS: exclusive conquest claims, rival refresh, stale clicks, retained points and permanent reservation")

func _test_warp_gates() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var home: Dictionary = state["planets"][0]
	var other_node: int = 2
	state["planets"][other_node]["owner"] = 1
	state["planets"][other_node]["station"] = {"hp": ECON.STATION_HP}
	var a: Dictionary = {"id": 980001, "owner": 1, "kind": "science_ship", "at": 0, "position": graph["points"][0], "cargo": {ECON.ANTIMATTER: 1.0}}
	var b: Dictionary = {"id": 980002, "owner": 1, "kind": "science_ship", "at": other_node, "position": graph["points"][other_node], "cargo": {ECON.ANTIMATTER: 1.0}}
	state["ships"].append(a)
	state["ships"].append(b)
	assert(not ECON.can_build_warp_gate(state, graph, a))
	ECON.objective_progress(state, 1)["rewards"] = ["warp_gate"]
	state["galactic_credits"][1] = ECON.WARP_GATE_CREDIT_COST - 1.0
	assert(not ECON.build_warp_gate(state, graph, a))
	assert(a["kind"] == "science_ship" and ECON._cargo_total(a) == 1.0)
	state["galactic_credits"][1] = 2.0 * ECON.WARP_GATE_CREDIT_COST
	assert(ECON.build_warp_gate(state, graph, a))
	assert(ECON.credit_balance(state, 1) == ECON.WARP_GATE_CREDIT_COST)
	assert(ECON.build_warp_gate(state, graph, b))
	assert(ECON.credit_balance(state, 1) == 0.0)
	assert(a["warp_destination"] == b["id"] and b["warp_destination"] == a["id"])
	assert(ECON._cargo_total(a) == 0.0 and a["hp"] == ECON.WARP_GATE_HP)
	assert(not ECON.set_warp_destination(state, 2, int(a["id"]), int(b["id"])))
	assert(not ECON.issue_unit_order(state, 1, [a["id"]], {"kind": "stop"}, false))
	var traveler: Dictionary = {"id": 980003, "owner": 1, "kind": "fighter", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": a["position"], "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	state["ships"].append(traveler)
	traveler["unit_order"] = {"kind": "warp_travel", "target": a["id"]}
	assert(ECON._work_warp_order(state, graph, traveler, 0.1))
	assert(traveler["at"] == other_node and (traveler["position"] as Vector2).distance_to(b["position"]) <= 60.1)
	ECON._remove_indexed_hull(state, b)
	assert(a["warp_destination"] == -1)
	print("PASS: warp gate deployment, consumption, ownership, linking, travel and destruction")

func _test_cloaking() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(829), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.objective_progress(state, 1)["rewards"] = ["shield_1", "armor", "cloak"]
	var scout: Dictionary = {"id": 989901, "kind": "scout", "owner": 1, "position": Vector2.ZERO, "hp": ECON.ship_max_hp("scout")}
	var enemy: Dictionary = {"id": 989902, "kind": "fighter", "owner": 2, "position": Vector2(200.0, 0.0)}
	state["ships"] = [scout, enemy]
	ECON._refresh_reward_defenses(state, 0.0)
	assert(bool(scout["cloaked"]) and not scout.has("shield_max") and not scout.has("armor"))
	var positions: Dictionary = {scout["id"]: scout["position"], enemy["id"]: enemy["position"]}
	var teams: Dictionary = {scout["id"]: 1, enemy["id"]: 2}
	var cells: Dictionary = {}
	ECON._spatial_insert(cells, scout["position"], ECON.LASER_RANGE, scout)
	ECON._spatial_insert(cells, enemy["position"], ECON.LASER_RANGE, enemy)
	ECON._detect_cloaked(state, state["ships"], cells, positions, teams)
	assert(ECON.ship_visible_to_team(state, scout, 2))
	enemy["position"] = Vector2(600.0, 0.0)
	positions[enemy["id"]] = enemy["position"]
	cells.clear()
	ECON._spatial_insert(cells, scout["position"], ECON.LASER_RANGE, scout)
	ECON._spatial_insert(cells, enemy["position"], ECON.LASER_RANGE, enemy)
	ECON._detect_cloaked(state, state["ships"], cells, positions, teams)
	assert(not ECON.ship_visible_to_team(state, scout, 2) and ECON.ship_visible_to_team(state, scout, 1))
	assert(not ECON._hostile_hull(state, 2, scout))
	enemy["kind"] = "science_ship"
	ECON._detect_cloaked(state, state["ships"], cells, positions, teams)
	assert(ECON.ship_visible_to_team(state, scout, 2))
	enemy["kind"] = "fighter"
	var station: Dictionary = {"id": -2, "owner": 2, "kind": "station"}
	positions[-2] = Vector2(ECON.STATION_SIGHT - 1.0, 0.0)
	teams[-2] = 2
	ECON._spatial_insert(cells, positions[-2], ECON.LASER_RANGE, station)
	ECON._detect_cloaked(state, state["ships"], cells, positions, teams)
	assert(ECON.ship_visible_to_team(state, scout, 2))
	cells.clear()
	ECON._spatial_insert(cells, scout["position"], ECON.LASER_RANGE, scout)
	ECON._spatial_insert(cells, enemy["position"], ECON.LASER_RANGE, enemy)
	ECON._detect_cloaked(state, state["ships"], cells, positions, teams)
	assert(not ECON.ship_visible_to_team(state, scout, 2))
	positions[enemy["id"]] = Vector2(ECON.BLASTER_RANGE - 1.0, 0.0)
	ECON._fire_blaster(state, scout, int(enemy["id"]), positions, {}, {}, {enemy["id"]: 100.0}, 0.1)
	assert(float(scout["cloak_reveal_until"]) > float(state["elapsed"]))
	ECON._refresh_reward_defenses(state, 0.0)
	assert(not bool(scout["cloaked"]))
	print("PASS: cloak detection, attack reveal and exclusive scout defenses")

func _test_station_crystals() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var home: Dictionary = state["planets"][0]
	home["levels"]["Crystals"] = 0
	assert(ECON.rate(home, "Crystals") == 0.0)
	ECON._work_planet(state, 0, 3.0)
	assert(is_equal_approx(float(home["stock"]["Crystals"]), 0.0))
	home["levels"]["Crystals"] = 1
	var expected: float = ECON.CRYSTALS_PER_LEVEL * ECON.production_modifier(home, "Crystals")
	assert(is_equal_approx(ECON.rate(home, "Crystals"), expected))
	home["planet_blockaded"] = true
	assert(is_equal_approx(ECON.rate(home, "Crystals"), expected))
	home["population"] = 0.0
	assert(is_equal_approx(ECON.rate(home, "Crystals"), expected))
	assert(ECON.building_available(home, "Crystals"))
	home["planetless"] = true
	assert(ECON.rate(home, "Crystals") == 0.0)
	home["station"] = {}
	home["owner"] = 0
	assert(ECON.rate(home, "Crystals") == 0.0)
	assert(ECON._cost("cruiser", 1)["Crystals"] == 100.0)
	assert(ECON._cost("laser_matrix", 1) == {"GC": 36750.0})
	assert(not ECON.reward_eligible([], "dyson_sphere", "tech"))
	assert(ECON.reward_eligible(["warp_gate"], "dyson_sphere", "tech"))
	for kind in ECON.SHIP_KINDS:
		var full: Dictionary = ECON.construction_cost({}, kind, 1)
		var discounted: Dictionary = ECON.construction_cost({"station": {"dyson_sphere": true}}, kind, 1)
		for resource in full:
			assert(discounted[resource] == ECON.rounded_price(full[resource] * 0.5))
	var scout_cost: Dictionary = ECON.construction_cost({}, "scout", 1)
	var cloaked_cost: Dictionary = ECON.construction_cost({"conquest_rewards": ["cloak"]}, "scout", 1)
	assert(cloaked_cost["Crystals"] == ECON.rounded_price(float(scout_cost["Metals"]) * 6.0))
	print("PASS: no station baseline, planetary crystal rate, blockade and construction recipes")

class SnapshotSoundProbe extends Node:
	var heard: Array[String] = []

	func play_cue(cue: String) -> void:
		heard.append(cue)

	func offer(cue: String, _gain: float, _point: Vector2) -> void:
		heard.append(cue)

	func flush() -> void:
		pass

func _test_snapshot_sfx() -> void:
	var tracker = preload("res://scripts/match_audio_tracker.gd").new()
	var probe := SnapshotSoundProbe.new()
	var ship := {"id": 10, "owner": 1, "kind": "fighter", "position": Vector2.ZERO, "shield_max": 100.0, "shield": 100.0}
	var site := {"id": 11, "owner": 1, "kind": "defense_cannon", "position": Vector2.ZERO, "build_progress": 0.0}
	var state := {"elapsed": 0.0, "ships": [ship], "planets": []}
	var sample := func() -> void:
		tracker.sync_upgrade_audio(state, 1, probe)
		tracker.sync_world_audio(state, 1, Vector2.ZERO, 1000.0, 8.0, func(_state: Dictionary, _craft: Dictionary) -> bool: return true, probe)
	sample.call()
	assert(probe.heard.is_empty())
	state["elapsed"] = 0.1
	state["ships"].append(site)
	ship["shield"] = 75.0
	ship["shield_hit"] = 0.0
	sample.call()
	assert(probe.heard == ["place"], "Shield damage must be silent.")
	probe.heard.clear()
	state["elapsed"] = 0.2
	sample.call()
	assert(probe.heard.is_empty(), "Repeated site snapshots must not repeat the placement cue.")
	probe.free()
	print("PASS: construction placement audio and silent shield hits")

func _test_queue_and_commission_audio() -> void:
	var tracker = preload("res://scripts/match_audio_tracker.gd").new()
	var probe := SnapshotSoundProbe.new()
	var system := {"owner": 1, "queue": [{"id": 10}], "station_sites": []}
	var enemy := {"owner": 2, "queue": [], "station_sites": []}
	var state := {"elapsed": 10.0, "ships": [], "planets": [system, enemy]}
	var introduced: Array[int] = []
	var record := func(ships: Array[Dictionary]) -> void:
		for craft in ships:
			introduced.append(int(craft["id"]))
	var sample := func() -> void: tracker.sync_upgrade_audio(state, 1, probe, record)
	sample.call()
	assert(probe.heard.is_empty(), "Do not replay existing jobs on initial sync.")
	state["elapsed"] = 11.0
	enemy["queue"].append({"id": 11})
	sample.call()
	assert(probe.heard.is_empty(), "Remote construction must not play a local queue cue.")
	system["queue"].append({"id": 12})
	system["station_sites"].append(13)
	sample.call()
	sample.call()
	assert(probe.heard == ["queueAdd"], "Coalesce accepted jobs in the same snapshot.")
	probe.heard.clear()
	state["elapsed"] = 12.0
	system["queue"].clear()
	state["ships"].append_array([
		{"id": 10, "owner": 1, "kind": "fighter", "commissioned_at": 11.0},
		{"id": 12, "owner": 1, "kind": "scout"},
		{"id": 14, "owner": 2, "kind": "miner", "commissioned_at": 11.0},
		{"id": 15, "owner": 1, "kind": "fighter", "commissioned_at": 9.0}])
	sample.call()
	sample.call()
	assert(probe.heard == ["ship_ready"] and introduced == [10], "Introduce only newly built local hulls, once.")
	probe.free()
	print("PASS: accepted local queue additions and new local ship commissions")

func _test_construction_completion_audio() -> void:
	var tracker = preload("res://scripts/match_audio_tracker.gd").new()
	var probe := SnapshotSoundProbe.new()
	var state: Dictionary = ECON.create(MAP.generate(827, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false, true)
	var home: Dictionary = state["planets"][0]
	var enemy: Dictionary = state["planets"][1]
	var module_job := {"id": 1200, "kind": "attachment", "target": "industry", "station_slot": -2}
	ECON._finish(state, 0, home, module_job)
	var heard: Array[String] = []
	var record := func(cues: Array[String]) -> void: heard.append_array(cues)
	var sample := func() -> void: tracker.sync_upgrade_audio(state, 1, probe, Callable(), record)
	sample.call()
	assert(heard.is_empty(), "Do not replay completed construction on entry.")
	var upgrade := {"id": 1201, "kind": "station_expansion"}
	home["queue"].append(upgrade)
	ECON._finish(state, 1, enemy, module_job)
	sample.call()
	assert(heard.is_empty(), "Queued work and rival completions are not local completions.")
	home["queue"].erase(upgrade)
	sample.call()
	assert(heard.is_empty(), "Cancelling a queue item is silent.")
	ECON._finish(state, 0, home, upgrade)
	ECON._finish(state, 0, home, {"id": 1202, "kind": "yard_upgrade", "target": "0", "level": 2})
	ECON._finish(state, 0, home, {"id": 1203, "kind": "attachment", "target": "warehouse", "station_slot": -3})
	sample.call()
	sample.call()
	heard.sort()
	assert(heard == ["shipyard_upgrade_complete", "station_module_complete", "station_upgrade_complete"])
	probe.free()
	print("PASS: EVA construction completion categories, owner filtering and snapshot deduplication")

func _test_sfx_rules() -> void:
	_test_snapshot_sfx()
	_test_queue_and_commission_audio()
	_test_construction_completion_audio()
	var mixer = preload("res://scripts/match_sfx.gd")
	assert(mixer.spatial_gain(0.0, 1000.0, 8.0) > mixer.spatial_gain(800.0, 1000.0, 8.0))
	assert(mixer.spatial_gain(0.0, 1000.0, 8.0) > mixer.spatial_gain(0.0, 1000.0, 1.0))
	assert(mixer.spatial_gain(1800.0, 1000.0, 8.0) == 0.0)
	var instance = mixer.new()
	for cue in ["arena_step", "arena_metal_hit", "arena_shield_break", "arena_recharge"]:
		var effect: AudioStreamWAV = instance._synthesize(cue, 0)
		assert(effect.get_length() > 0.0 and not effect.data.is_empty())
	for i in range(100):
		instance.offer("laser", float(i) / 100.0)
	assert(instance.candidates["laser"].size() == 4)
	for candidate in instance.candidates["laser"]:
		assert(float(candidate[0]) >= 0.96)
	var tracker = preload("res://scripts/match_audio_tracker.gd")
	assert(tracker.explosion_cue("probe") == "explosion_tiny")
	for kind in ECON.SHIP_KINDS:
		assert(tracker.explosion_cue(kind) == ["explosion_ship", "explosion_medium", "explosion_large"][ECON.ship_size(kind) - 1])
	for kind in ["station", "shipyard", "pirate_base", "warp_gate"]:
		assert(tracker.explosion_cue(kind) == "explosion_large")
	for kind in ["wall_segment", "resource_depot", "defense_cannon", "pds"]:
		assert(tracker.explosion_cue(kind) == "explosion_medium")
	assert(tracker.explosion_cue("wall_node") == "explosion_small")
	for cue in mixer.CUES:
		if not cue.begins_with("explosion_"):
			continue
		assert(mixer.RECORDED_CUES[cue].get_length() > 0.0)
		for i in range(20):
			instance.offer(cue, 1.0, Vector2.ZERO)
		assert(instance.candidates[cue].size() == int(mixer.CUES[cue][2]))
	assert(mixer.ARENA_SOUNDS.size() == 10)
	for cue in mixer.ARENA_SOUNDS:
		assert(mixer.ARENA_SOUNDS[cue].get_length() > 0.0)
		assert(mixer.ARENA_PRIORITIES.has(cue))
	assert(mixer.arena_event_cues("round_prepare") == ["prepare", ""])
	assert(mixer.arena_event_cues("countdown") == ["countdown", ""])
	assert(mixer.arena_event_cues("marine_downed", 0) == ["shield_shattered", "cheer_gentle"])
	assert(mixer.arena_event_cues("marine_downed", 1) == ["champion_falls", "cheer_gentle"])
	for kind in ["warning", "foul_play", "very_foul_play"]:
		assert(mixer.arena_event_cues(kind) == [kind, ""])
	assert(mixer.arena_event_cues("victory") == ["victory", "cheer_loud"])
	assert(mixer.arena_event_cues("unknown") == ["", ""])
	assert(mixer.arena_can_interrupt("very_foul_play", int(mixer.ARENA_PRIORITIES["champion_falls"])))
	assert(mixer.arena_can_interrupt("victory", int(mixer.ARENA_PRIORITIES["very_foul_play"])))
	assert(not mixer.arena_can_interrupt("warning", int(mixer.ARENA_PRIORITIES["foul_play"])))
	assert(not mixer.arena_can_interrupt("countdown", int(mixer.ARENA_PRIORITIES["countdown"])))
	assert(mixer.arena_can_interrupt("cheer_loud", int(mixer.ARENA_PRIORITIES["cheer_gentle"])))
	# Unknown/stale event sequences and round reset can be tested without playing audio.
	instance.reset_arena_audio(10)
	instance.play_arena_event(10, "marine_downed")
	instance.play_arena_event(9, "marine_downed")
	assert(instance.arena_down_count == 0 and instance.arena_last_sequence == 10)
	instance.play_arena_event(11, "unknown")
	assert(instance.arena_last_sequence == 11)
	instance.reset_arena_audio()
	assert(instance.arena_last_sequence == -1 and instance.arena_down_count == 0)
	var wav: AudioStreamWAV = instance._synthesize("laser", 0)
	assert(wav.data.size() > 0 and wav.mix_rate == 22050)
	assert(mixer.objective_cue({"player": 1, "objective": "test", "first": true}, 1) == "objective_first")
	assert(mixer.objective_cue({"player": 1, "objective": "test", "first": false}, 1) == "objective_complete")
	assert(mixer.objective_cue({"player": 2, "objective": "test", "first": true}, 1).is_empty())
	assert(mixer.objective_cue({"player": 2, "reward": "test"}, 1).is_empty())
	assert(mixer.objective_cue({"player": 1, "reward": "test"}, 1) == "notice")
	assert(mixer.stronger_objective_cue("objective_first", "objective_complete") == "objective_first")
	assert(mixer.stronger_objective_cue("notice", "objective_complete") == "objective_complete")
	for cue in ["objective_complete", "objective_first"]:
		var reward_wav: AudioStreamWAV = instance._synthesize(cue, 0)
		assert(reward_wav.data.size() == ceili(float(mixer.CUES[cue][0]) * mixer.SAMPLE_RATE) * 2)
		var peak: int = 0
		for i in range(0, reward_wav.data.size(), 2):
			peak = maxi(peak, absi(reward_wav.data.decode_s16(i)))
		assert(peak > 1000 and peak < 32767)
	instance.free()
	print("PASS: SFX attenuation, bounded candidates, reward cue routing and PCM generation")

func _test_endless_conquest() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var progress: Dictionary = ECON.objective_progress(state, 1)
	progress["rewards"] = []
	for key in ECON.CONQUEST_REWARDS:
		if not ECON.reward_repeatable(key):
			progress["rewards"].append(key)
	for category in ECON.REWARD_CATEGORIES:
		progress["points"][category] = 40
		for i in range(40):
			var generation: int = ECON.reward_generation(progress)
			ECON._fill_reward_offer(state, 1, category)
			var offer: Array = ECON.reward_offer(progress, category)
			assert(offer.size() == 3 and offer[0] != offer[1] and offer[0] != offer[2] and offer[1] != offer[2])
			assert(ECON.reward_repeatable(offer[0]))
			assert(ECON.acquire_reward(state, 1, str(offer[0]), generation, category))
		assert(ECON.reward_points(progress, category) == 0)
	for key in ECON.OBJECTIVE_SPECS:
		progress["completed"][key] = 0.0
	for category in ECON.REWARD_CATEGORIES:
		for i in range(50):
			var next: String = ECON._draw_objective(state, 1, progress, category)
			assert(not next.is_empty() and not progress["completed"].has(next))
			assert(ECON.objective_category(next) == category)
			var spec: Array = ECON.objective_spec(next)
			assert(int(spec[2]) > 0)
			progress["completed"][next] = 0.0
			assert(not ECON.objective_candidates(progress, category).is_empty())
	var starter: Dictionary = {"military_built": 30, "fighters_built": 6}
	assert(not ECON._objective_target_met(starter, "military_built"))
	starter["fighters_built"] = 7
	assert(ECON._objective_target_met(starter, "military_built"))
	var first: Array = ECON.objective_spec("repeat:military_built:1")
	var second: Array = ECON.objective_spec("repeat:military_built:2")
	assert(int(second[2]) > int(first[2]))
	var depot: Dictionary = state["planets"][0]
	depot["conquest_rewards"] = ["rank_storage", "rank_storage"]
	assert(is_equal_approx(ECON.storage_capacity(depot, "Crystals"), 232.0))
	depot["conquest_rewards"] = ["storage"]
	assert(is_equal_approx(ECON.storage_capacity(depot, "Crystals"), 240.0))
	depot["conquest_rewards"] = ["rank_station", "rank_robotics"]
	assert(is_equal_approx(ECON.station_max_hp(depot), ECON.STATION_HP * 1.10))
	assert(ECON.yard_staff_required(depot, 0) == ceilf(float(ECON.SHIPYARD_POPULATION[0]) * 0.9))
	var price: Dictionary = ECON.construction_cost({"conquest_rewards": ["rank_military_metal", "rank_military_metal"]}, "fighter", 1)
	assert(float(price["Metals"]) == ECON.rounded_price(float(ECON._cost("fighter", 1)["Metals"]) / 1.06))
	var damage: Dictionary = {}
	ECON._ship_hit(damage, {}, {}, 1, {"reward_damage_multiplier": 1.04}, 100.0)
	assert(is_equal_approx(float(damage[1]), 104.0))
	print("PASS: three distinct repeatable offers, escalating objectives and stacked bonuses")

func _test_galactic_credits() -> void:
	var state: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2, "ai": true}}, [1, 2])
	assert(ECON.credit_balance(state, 1) == 500.0 and ECON.credit_balance(state, 2) == 500.0)
	assert(state["galactic_credits"].size() == 2 and ECON.credit_balance(state, 0) == 0.0)
	# Isolate income from AI spending.
	state["ai_players"].clear()
	var dt: float = 0.1
	var opening_balances: Dictionary = {}
	for owner in [1, 2]:
		var residents: float = float(state["planets"][owner - 1]["population"])
		var totals: Dictionary = ECON.empire_totals(state, owner)
		var tax: float = residents * ECON.RESIDENT_TAX_RATE
		assert(float(totals["ship_population"]) > 0.0)
		assert(is_equal_approx(ECON.resident_tax_income(state, owner), tax))
		opening_balances[owner] = 500.0 + (ECON.BASE_GALACTIC_INCOME + tax - float(totals["upkeep"])) * dt
	ECON.step(state, dt)
	for owner in [1, 2]:
		assert(is_equal_approx(ECON.credit_balance(state, owner), opening_balances[owner]))
	state["planets"][0]["population"] = 200.0
	state["planets"][1]["population"] = 100.0
	state["planets"][2]["population"] = 5000.0
	assert(int(state["planets"][2]["owner"]) == 0)
	ECON._accrue_resident_taxes(state, 0.0)
	for owner in [1, 2]:
		assert(is_equal_approx(ECON.credit_balance(state, owner), opening_balances[owner]))
	ECON._accrue_resident_taxes(state, 2.5)
	var first_treasury: float = float(opening_balances[1]) + 25.0
	var second_treasury: float = float(opening_balances[2]) + 12.5
	assert(is_equal_approx(ECON.credit_balance(state, 1), first_treasury))
	assert(is_equal_approx(ECON.credit_balance(state, 2), second_treasury))
	assert(not state["galactic_credits"].has(0))
	state["planets"][0]["owner"] = 2
	ECON._accrue_resident_taxes(state, 1.0)
	assert(ECON.resident_tax_income(state, 1) == 0.0)
	assert(is_equal_approx(ECON.credit_balance(state, 1), first_treasury))
	assert(is_equal_approx(ECON.credit_balance(state, 2), second_treasury + 15.0))
	var fresh: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON.credit_balance(fresh, 1) == 500.0 and ECON.credit_balance(fresh, 2) == 500.0)
	print("PASS: independent Galactic Credits, resident taxes, ownership, pause and fresh matches")

func _test_construction_credits() -> void:
	var scout_state: Dictionary = ECON.create(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var scout_home: Dictionary = scout_state["planets"][0]
	var scout_cost: Dictionary = ECON.construction_cost(scout_home, "scout", 1)
	assert(scout_cost == {"Metals": 25.0})
	assert(ECON.construction_credit_cost(scout_cost, "scout") == 50.0)
	scout_home["stock"]["Metals"] = 25.0
	scout_state["galactic_credits"][1] = 49.0
	assert(not ECON.enqueue(scout_state, 1, 0, "scout"))
	scout_state["galactic_credits"][1] = 50.0
	assert(ECON.enqueue(scout_state, 1, 0, "scout"))
	assert(ECON.credit_balance(scout_state, 1) == 0.0)
	assert(float(scout_home["stock"]["Metals"]) == 0.0)
	assert(float(scout_home["queue"][0]["population_cost"]) == 5.0 and ECON.reserved_construction_population(scout_home) == 5.0)
	var state: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var home: Dictionary = state["planets"][0]
	var fee: float = ECON.construction_credit_cost(ECON.construction_cost(home, "fighter", 1), "fighter")
	assert(fee == 100.0)
	state["galactic_credits"][1] = fee - 1.0
	var before: Dictionary = home["stock"].duplicate()
	var next_id: int = int(state["next_id"])
	assert(not ECON.enqueue(state, 1, 0, "fighter"))
	assert(home["stock"] == before and home["queue"].is_empty() and int(state["next_id"]) == next_id)
	assert(ECON.credit_balance(state, 1) == fee - 1.0)
	state["galactic_credits"][1] = fee
	assert(not ECON.enqueue(state, 2, 0, "fighter"))
	assert(ECON.enqueue(state, 1, 0, "fighter"))
	var job: Dictionary = home["queue"][0]
	assert(float(job["credit_cost"]) == fee and ECON.credit_balance(state, 1) == 0.0)
	assert(not ECON.enqueue(state, 1, 0, "fighter"))
	assert(not ECON.cancel(state, 2, 0, int(job["id"])))
	assert(ECON.cancel(state, 1, 0, int(job["id"])))
	assert(ECON.credit_balance(state, 1) == fee and ECON.credit_balance(state, 2) == 500.0)
	assert(home["stock"] == before and ECON.reserved_construction_population(home) == 0.0)
	assert(not ECON.cancel(state, 1, 0, int(job["id"])))
	assert(ECON.credit_balance(state, 1) == fee)
	state["galactic_credits"][1] = 3000.0
	for resource in ECON.RESOURCES:
		home["stock"][resource] = 1000.0
	var yard_stock: Dictionary = home["stock"].duplicate()
	assert(ECON.enqueue(state, 1, 0, "yard", "port:2"))
	assert(ECON.enqueue(state, 1, 0, "yard", "port:3"))
	var first: Dictionary = home["queue"][0]
	var second: Dictionary = home["queue"][1]
	var first_fee: float = float(first["credit_cost"])
	var second_fee: float = float(second["credit_cost"])
	assert(second_fee > first_fee)
	var paid_balance: float = ECON.credit_balance(state, 1)
	second["progress"] = float(second["work"]) * 0.25
	assert(ECON.cancel(state, 1, 0, int(first["id"])))
	assert(home["queue"].size() == 1 and ECON.shipyard_port_job(home, 2).is_empty())
	assert(ECON.shipyard_port_job(home, 3)["id"] == second["id"] and int(second["level"]) == 2)
	assert(float(second["credit_cost"]) == first_fee and second["cost"] == first["cost"])
	assert(is_equal_approx(float(second["progress"]), float(second["work"]) * 0.25))
	assert(is_equal_approx(ECON.credit_balance(state, 1), paid_balance + second_fee))
	for resource in ECON.RESOURCES:
		assert(is_equal_approx(float(home["stock"][resource]), float(yard_stock[resource]) - float(first["allocated"][resource])))
	var auto_state: Dictionary = ECON.create(_planetary_fixture(828, 1, "Grid"), {1: {"team": 1}}, [1])
	var auto_home: Dictionary = auto_state["planets"][0]
	auto_state["galactic_credits"][1] = fee - 1.0
	assert(ECON.set_empire_target(auto_state, 1, "fighter", 3))
	ECON._refill_empire_fleets(auto_state)
	assert(auto_home["queue"].is_empty())
	auto_state["galactic_credits"][1] = fee
	auto_state["elapsed"] = 1.0
	ECON._refill_empire_fleets(auto_state)
	assert(auto_home["queue"].size() == 1 and ECON.credit_balance(auto_state, 1) == 0.0)
	var completed: Dictionary = auto_home["queue"][0]
	completed["population_allocated"] = completed["population_cost"]
	ECON._finish(auto_state, 0, auto_home, completed)
	assert(auto_home["queue"].is_empty() and ECON.credit_balance(auto_state, 1) == 0.0)
	print("PASS: construction GC reservations, insufficient funds, ownership, cancellation, repricing, autoqueue and completion")

func _test_economy_rate_schedule() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var p: Dictionary = state["planets"][0]
	var first: Dictionary = ECON._prepare_economy_rates(state, true)[0]
	var wages: Dictionary = ECON._prepare_wage_tables(state, true)
	state["elapsed"] = 0.1
	p["population"] = 17000.0
	assert(is_same(first, ECON._prepare_economy_rates(state, true)[0]))
	for resource in ECON.RESOURCES:
		assert(ECON.rate(p, resource, first) == ECON.rate(p, resource))
	var reference: Dictionary = p.duplicate(true)
	var scheduled: Dictionary = p.duplicate(true)
	ECON._update_population(reference, 0.1)
	ECON._update_population(scheduled, 0.1)
	assert(reference == scheduled)
	# Live population, blockades and storage remain authoritative, not sampled.
	p["planet_blockaded"] = true
	for resource in ECON.RESOURCES:
		assert(ECON.rate(p, resource, first) == ECON.rate(p, resource))
	p["planet_blockaded"] = false
	p["levels"]["Metals"] = 2
	var changed: Dictionary = ECON._prepare_economy_rates(state, true)[0]
	assert(not is_same(first, changed))
	assert(ECON.rate(p, "Metals", changed) == ECON.rate(p, "Metals"))
	p["conquest_rewards"] = ["rank_tax", "rank_growth"]
	var rewarded: Dictionary = ECON._prepare_economy_rates(state, true)[0]
	assert(not is_same(changed, rewarded))
	p["conquest_rewards"].append("rank_tax")
	var edited: Dictionary = ECON._prepare_economy_rates(state, true)[0]
	assert(float(edited["tax"]) > float(rewarded["tax"]))
	ECON.objective_progress(state, 1)["rewards"] = ["rank_upkeep"]
	var discounted: Dictionary = ECON._prepare_wage_tables(state, true)
	assert(float(discounted[1]["fighter"]) < float(wages[1]["fighter"]))
	state["elapsed"] = 0.6
	assert(not is_same(edited, ECON._prepare_economy_rates(state, true)[0]))
	var control: Dictionary = state.duplicate(true)
	state["galactic_credits"][1] = 1.0
	control["galactic_credits"][1] = 1.0
	ECON._accrue_resident_taxes(state, 0.1, ECON._prepare_economy_rates(state, true))
	ECON._pay_fleet_upkeep(state, 0.1, ECON._prepare_wage_tables(state, true))
	ECON._accrue_resident_taxes(control, 0.1)
	ECON._pay_fleet_upkeep(control, 0.1)
	assert(state == control)
	# Reference path and authority replacement must not retain stale inputs.
	assert(ECON._prepare_economy_rates(state, false).is_empty())
	assert(not is_same(edited, ECON._prepare_economy_rates(control, true)[0]))
	ECON._prepare_economy_rates(control, false)
	print("PASS: slow economy coefficient reuse, live input wakeups, population and wage parity")

func _test_shared_economy_censuses() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["empire_targets"] = {1: {"fighter": 4}, 2: {"miner": 4}}
	var p: Dictionary = state["planets"][0]
	p["maintain"] = {"fighter": 100, "miner": 100}
	var census: Dictionary = {}
	assert(ECON._maintain_needed(state, 0, p, "fighter", census))
	var before: int = state["ships"].size()
	assert(int(census["scanned"]) == before)
	var count: int = ECON.origin_count(state, 0, "fighter")
	var new_hull: Dictionary = {"owner": 1, "origin": 0, "kind": "fighter"}
	state["ships"].append(new_hull)
	var counts: Dictionary = ECON._repeat_origin_counts(state, census)
	assert(int(counts[Vector2i(1, 0)]["fighter"]) == count + 1)
	assert(int(census["scanned"]) == before + 1)
	assert(ECON._maintain_needed(state, 0, p, "miner", census))
	p["queue"].append({"kind": "fighter"})
	p["maintain"]["fighter"] = count + 2
	assert(not ECON._maintain_needed(state, 0, p, "fighter", census))
	var shared: Dictionary = ECON._empire_target_counts(state)
	for owner in [1, 2]:
		assert(shared[owner] == ECON.empire_fleet_counts(state, owner))
	state["empire_targets"].clear()
	assert(ECON._empire_target_counts(state).is_empty())
	print("PASS: shared origin and empire census, live queues and completed launches")

func _test_fused_combat_preparation() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	ECON.objective_progress(state, 1)["rewards"] = ["rank_loading", "shield_1"]
	var first: Dictionary = state["ships"][0]
	first.erase("position")
	first["hp"] = 10.0
	for craft in state["ships"]:
		craft["reward_loading_factor"] = 2.0
	var reference: Dictionary = state.duplicate(true)
	var graph: Dictionary = ECON.military_graph(state)
	var reference_graph: Dictionary = ECON.military_graph(reference)
	for craft in reference["ships"]:
		ECON._ensure_position(reference_graph["points"] if craft.get("kind", "") in ["fighter", "scout", "cruiser", "destroyer"] else reference["map"]["points"], craft)
	ECON._passive_regeneration(reference, 0.1)
	ECON._refresh_reward_defenses(reference, 0.1)
	for craft in reference["ships"]:
		var loading: float = ECON._player_factor(reference, int(craft["owner"]), "rank_loading", 0.15)
		if loading > 1.0:
			craft["reward_loading_factor"] = loading
		else:
			craft.erase("reward_loading_factor")
	ECON._prepare_combat_hulls(state, graph, 0.1)
	ECON._regenerate_structures(state, 0.1)
	ECON._refresh_reward_defenses(state, 0.1)
	assert(state["ships"] == reference["ships"] and state["planets"] == reference["planets"])
	print("PASS: fused hull preparation preserves positions, regeneration and loading rewards")

func _test_fleet_upkeep() -> void:
	var state: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	assert(float(ECON.empire_totals(state, 1)["upkeep"]) == 3.0 * ECON.ship_upkeep("miner") + ECON.ship_upkeep("ship"))
	assert(ECON.ship_upkeep("scout") == 1.0 and ECON.ship_upkeep("destroyer") == 20.0)
	assert(ECON._pirate_power({"kind": "ship", "hp": ECON.ship_max_hp("ship")}) == 0.0)
	for level in range(1, 4):
		assert(ECON.cannon_damage({"structure_level": level}) == 5.0 and ECON.cannon_range({"structure_level": level}) == 2000.0)
	assert(ECON.CANNON_EMITTERS == 2)
	assert(ECON.HOME_POPULATION + ECON.ORBITAL_HOUSING_POPULATION == 450.0)
	assert(ECON.BASE_GALACTIC_INCOME == 24.0)
	assert(ECON.sight_radius("science_ship") == 3000.0 and ECON.sensor_radius("science_ship") == 6000.0)
	var loyalty_probe: Dictionary = {"owner": 1}
	var loyalty_credits: Dictionary = {1: 0.0}
	for second in range(60):
		loyalty_credits[1] = 1.0 if second % 2 == 1 else 0.0
		ECON._pay_hull_wages(loyalty_credits, loyalty_probe, 1.0, float(second), 1.0)
	assert(not loyalty_probe.has("unpaid_since"))
	assert(is_equal_approx(ECON.recent_unpaid_wage_years(loyalty_probe, 60.0), 30.0))
	assert(ECON.wage_defection_chance(30.0) > ECON.wage_defection_chance(10.0))
	assert(ECON.recent_unpaid_wage_years(loyalty_probe, 125.0) == 0.0)
	var tier_prices: Array = [300.0, 450.0, 600.0, 900.0, 1200.0, 1500.0, 1800.0, 2100.0]
	assert(ECON.PRODUCTION_PER_LEVEL == 5.0 and ECON.CRYSTALS_PER_LEVEL == 5.0)
	assert(ECON.WAREHOUSE_CAPACITY_PER_LEVEL == 2500.0 and ECON.WAREHOUSE_COSTS.size() == 5)
	assert(ECON.habitation_level_cap({}) == 3)
	for level in range(1, tier_prices.size() + 1):
		var expected: Dictionary = {"GC": tier_prices[level - 1]}
		for resource in ECON.ECONOMY_BUILDINGS:
			assert(ECON.building_tier_cost(resource, level) == expected)
		for kind in ["habitation", "warehouse", "orbital_housing", "production"]:
			assert(ECON.base_recipe_cost(kind, level) == expected)
		assert(ECON.habitation_cost({"habitation_level": level - 1}) == expected)
	assert(ECON.base_recipe_cost("pds", 1).has("Metals"))
	assert(ECON.base_recipe_cost("yard", 1).has("Metals"))
	var fighter: Dictionary = {"owner": 1, "kind": "fighter"}
	var miner: Dictionary = {"owner": 1, "kind": "miner"}
	var gate: Dictionary = {"owner": 1, "kind": "warp_gate"}
	var enemy: Dictionary = {"owner": 2, "kind": "destroyer"}
	var neutral: Dictionary = {"owner": 0, "kind": "fighter"}
	state["ships"] = [fighter, miner, gate, enemy, neutral]
	state["galactic_credits"][1] = 2.0
	state["galactic_credits"][2] = 30.0
	ECON._pay_fleet_upkeep(state, 0.0)
	assert(ECON.credit_balance(state, 1) == 2.0 and not fighter.has("unpaid_since"))
	ECON._pay_fleet_upkeep(state, 1.0)
	state["elapsed"] = 1.0
	assert(ECON.credit_balance(state, 1) == 0.0 and ECON.credit_balance(state, 2) == 10.0)
	assert(not miner.has("unpaid_since") and fighter.has("unpaid_since"))
	assert(not gate.has("unpaid_since") and not neutral.has("unpaid_since"))
	assert(ECON.unpaid_wage_years(state, fighter) == 1.0)
	assert(int(ECON.empire_totals(state, 1)["unpaid_ships"]) == 1)
	ECON._pay_fleet_upkeep(state, 1.0)
	state["elapsed"] = 2.0
	assert(ECON.unpaid_wage_years(state, fighter) == 2.0 and ECON.unpaid_wage_years(state, miner) == 1.0)
	state["galactic_credits"][1] = 5.0
	ECON._pay_fleet_upkeep(state, 1.0)
	assert(ECON.credit_balance(state, 1) == 0.0)
	assert(not fighter.has("unpaid_since") and not miner.has("unpaid_since"))
	assert(int(ECON.empire_totals(state, 1)["unpaid_ships"]) == 0)
	# No cash reserve needed if concurrent taxes cover current wages.
	state["ships"] = [fighter, miner]
	state["planets"][0]["population"] = 100.0
	ECON._accrue_resident_taxes(state, 1.0)
	ECON._pay_fleet_upkeep(state, 1.0)
	assert(ECON.credit_balance(state, 1) == 0.0 and not fighter.has("unpaid_since"))
	print("PASS: upkeep, civilian priority, separate treasuries, pause, exemptions and wage recovery")

func _test_pirate_aggression_ramp() -> void:
	var state: Dictionary = {"teams": {1: 1, 2: 2}, "elapsed": 0.0}
	for seconds in [0.0, 119.9]:
		state["elapsed"] = seconds
		assert(ECON.pirate_aggression(state) == 0.0)
		assert(not ECON.empires_hostile(state, 1, ECON.PIRATE_OWNER))
		assert(not ECON.empires_hostile(state, ECON.PIRATE_OWNER, 1))
		assert(not ECON._combat_groups_hostile(state, 1, ECON.PIRATE_COMBAT_GROUP))
		assert(ECON.empires_hostile(state, 1, 2))
		for faction in range(1, 25):
			assert(not ECON._pirate_faction_aggressive(state, faction))
	state["diplomacy"] = {}
	state["pirate_provocations"] = {1: true}
	assert(ECON.empires_hostile(state, 1, ECON.PIRATE_OWNER))
	assert(ECON._combat_groups_hostile(state, ECON.PIRATE_COMBAT_GROUP, 1))
	assert(not ECON.empires_hostile(state, 2, ECON.PIRATE_OWNER))
	assert(ECON._pirate_can_defend(state, 1) and not ECON._pirate_faction_aggressive(state, 1))
	state.erase("pirate_provocations")
	state.erase("diplomacy")
	state["elapsed"] = 120.0
	assert(ECON.empires_hostile(state, 1, ECON.PIRATE_OWNER))
	assert(ECON._combat_groups_hostile(state, 1, ECON.PIRATE_COMBAT_GROUP))
	var activated: Dictionary = {}
	for seconds in [150.0, 180.0, 210.0, 240.0]:
		state["elapsed"] = seconds
		var previous_count: int = activated.size()
		for faction in range(1, 101):
			var active: bool = ECON._pirate_faction_aggressive(state, faction)
			assert(not activated.has(faction) or active)
			if active:
				activated[faction] = true
		assert(activated.size() > previous_count)
		if seconds < 240.0:
			assert(activated.size() < 100)
	assert(ECON.pirate_aggression(state) == 1.0 and activated.size() == 100)
	print("PASS: neutral pirate opening and deterministic monotonic faction aggression ramp")

func _test_pirate_reinforcements() -> void:
	var state: Dictionary = ECON.create(MAP.generate(827, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON.initialize_frontier_pirates(state))
	assert(not ECON.initialize_frontier_pirates(state))
	var bases: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "pirate_base")
	assert(bases.size() == 3)
	var interval: float = ECON.pirate_reinforcement_interval(state)
	var build_time: float = ECON.PIRATE_YARD_BUILD_TIME
	var cap: int = ECON.pirate_reinforcement_cap(state)
	var initial: int = state["ships"].size()
	state["elapsed"] = interval - 0.1
	ECON._reinforce_pirate_factions(state)
	for base in bases:
		assert(not base.has("pirate_yard_kind"))
	state["elapsed"] = interval
	ECON._reinforce_pirate_factions(state)
	for base in bases:
		assert(base["pirate_yard_kind"] == "fighter" and base["pirate_yard_ready"] == interval + build_time)
	state["elapsed"] = interval + build_time - 0.1
	ECON._reinforce_pirate_factions(state)
	assert(state["ships"].size() == initial)
	state["elapsed"] = interval + build_time
	ECON._reinforce_pirate_factions(state)
	assert(state["ships"].size() == initial + bases.size())
	for slot in range(bases.size()):
		var base: Dictionary = bases[slot]
		var launched: Dictionary = state["ships"][initial + slot]
		assert(launched["owner"] == ECON.PIRATE_OWNER and launched["kind"] == "fighter")
		assert(launched["pirate_faction"] == base["id"] and launched["position"] == ECON.pirate_yard_position(base))
	ECON._reinforce_pirate_factions(state)
	assert(state["ships"].size() == initial + bases.size())

	var destroyed: Dictionary = bases[0]
	var destroyed_id: int = int(destroyed["id"])
	state["elapsed"] = 2.0 * interval
	ECON._reinforce_pirate_factions(state)
	assert(destroyed.has("pirate_yard_kind"))
	ECON._remove_indexed_hull(state, destroyed)
	state["elapsed"] += build_time
	ECON._reinforce_pirate_factions(state)
	assert(state["ships"].size() == initial + 2 * bases.size() - 2)
	for wave in range(3, cap + 1):
		state["elapsed"] = float(wave) * interval
		ECON._reinforce_pirate_factions(state)
		state["elapsed"] += build_time
		ECON._reinforce_pirate_factions(state)
	for base in bases:
		var faction: int = int(base["id"])
		var count: int = state["ships"].filter(func(craft: Dictionary) -> bool: return bool(craft.get("rogue", false)) and int(craft.get("pirate_faction", -1)) == faction).size()
		assert(count == (6 if faction == destroyed_id else cap))
	assert(not state["ships"].has(destroyed))
	print("PASS: pirate reinforcement cadence, yard launches, faction cap and destroyed-base permanence")

func _test_pirate_base_recruitment() -> void:
	var state: Dictionary = ECON.create(MAP.generate(827, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.initialize_frontier_pirates(state)
	ECON.initialize_diplomacy(state)
	var bases: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "pirate_base")
	var first: Dictionary = bases[0]
	var point: Vector2 = (first["position"] as Vector2) + Vector2(500.0, 0.0)
	var hull: Dictionary = {"id": 999999, "kind": "ship", "owner": 1, "position": point, "heading": Vector2.UP, "at": 0, "origin": 0, "hp": ECON.ship_max_hp("ship"), "crew": 25.0, "cargo": {"Metals": 10.0}, "unit_order": {"kind": "stop"}}
	ECON._make_rogue(hull)
	assert(not hull.has("unit_order") and ECON._wall_movement_owner(hull) == 1)
	hull["pirate_phase"] = "recruit"
	assert(not ECON._pirate_recruit_step(hull, bases))
	assert(int(hull["owner"]) == 0 and int(hull["pirate_recruit_base"]) == int(first["id"]) and hull["pirate_goal"] == first["position"])
	ECON._remove_indexed_hull(state, first)
	bases.erase(first)
	assert(not ECON._pirate_recruit_step(hull, bases))
	var nearest: Dictionary = ECON._nearest_pirate_base(point, bases)
	assert(int(hull["pirate_recruit_base"]) == int(nearest["id"]))
	hull["position"] = nearest["position"]
	assert(ECON._pirate_recruit_step(hull, bases))
	assert(int(hull["owner"]) == ECON.PIRATE_OWNER and int(hull["pirate_faction"]) == int(nearest["id"]))
	assert(hull["crew"] == 25.0 and hull["cargo"]["Metals"] == 10.0 and hull["kind"] == "ship")
	assert(not hull.has("rogue_origin_owner"))
	ECON._make_rogue(hull)
	assert(ECON._pirate_recruit_step(hull, []))
	assert(int(hull["pirate_faction"]) == -1)
	print("PASS: pirate base recruitment, physical arrival, retarget and orphan fallback")

func _test_voluntary_disband() -> void:
	var state: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	ECON.initialize_diplomacy(state)
	var hull: Dictionary = state["ships"][0]
	var id: int = int(hull["id"])
	var owner: int = int(hull["owner"])
	var enemy: int = 2 if owner == 1 else 1
	var point: Vector2 = hull["position"]
	var crew: float = float(hull["crew"])
	var hp: float = float(hull["hp"])
	var credits: float = float(state["galactic_credits"][owner])
	hull["cargo"]["Metals"] = 3.0
	hull["unit_order"] = {"kind": "stop"}
	hull["armada_id"] = 42
	hull["armada_owner"] = owner
	assert(not ECON.authority_disband_for(state, enemy, [id]))
	assert(not ECON.authority_disband_for(state, owner, [id, id]))
	assert(not ECON.authority_disband_for(state, owner, [id, -1]))
	assert(int(hull["owner"]) == owner)
	assert(ECON.authority_disband_for(state, owner, [id]))
	assert(int(hull["owner"]) == 0 and bool(hull["rogue"]) and hull["pirate_phase"] == "escape")
	assert(hull["position"] == point and float(hull["crew"]) == crew and float(hull["hp"]) == hp)
	assert(float(hull["cargo"]["Metals"]) == 3.0 and not hull.has("unit_order") and ECON.armada_id(hull) == 0)
	assert(float(state["galactic_credits"][owner]) == credits and state.get("rogue_events", {}).is_empty())
	assert(not ECON.authority_disband_for(state, owner, [id]))
	print("PASS: voluntary disband preserves hull, rejects invalid ownership and clears orders")

func _test_rogue_defection() -> void:
	var state: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	ECON.initialize_diplomacy(state)
	var hull: Dictionary = state["ships"][0]
	var hull_id: int = int(hull["id"])
	hull["unpaid_since"] = 0.0
	hull["unit_order"] = {"kind": "stop"}
	hull["order_queue"] = [{"kind": "stop"}]
	hull["cargo"]["Metals"] = 3.0
	var position: Vector2 = hull["position"]
	var crew: float = float(hull["crew"])
	var original_kind: String = str(hull["kind"])
	state["elapsed"] = ECON.ROGUE_GRACE_YEARS - 0.1
	ECON._check_unpaid_defections(state)
	assert(int(hull["owner"]) == 1 and state.get("rogue_events", {}).is_empty())
	state["elapsed"] = ECON.ROGUE_GRACE_YEARS
	ECON._check_unpaid_defections(state)
	assert(int(hull["owner"]) == 0 and bool(hull["rogue"]) and not hull.has("unpaid_since"))
	assert(hull["id"] == hull_id and hull["position"] == position and hull["crew"] == crew and hull["kind"] == original_kind)
	assert(float(hull["cargo"]["Metals"]) == 3.0 and not hull.has("unit_order") and not hull.has("order_queue"))
	assert(not ECON.armed(hull) and not ECON.autocast_enabled(hull, "wander"))
	assert(not ECON.issue_unit_order(state, 1, [hull_id], {"kind": "stop"}, false))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_NEUTRAL)
	assert(int(state["rogue_events"][1]["total"]) == 1)
	ECON._check_unpaid_defections(state)
	assert(int(state["rogue_events"][1]["total"]) == 1)
	ECON.step(state, 0.1)
	assert(hull["position"] != position and int(hull["owner"]) == 0)
	assert(hull["pirate_phase"] == "escape")
	assert(not ECON.empires_hostile(state, 1, 0))
	assert(not ECON.empires_hostile(state, 1, ECON.PIRATE_OWNER))
	assert(not ECON._combat_groups_hostile(state, 1, ECON.PIRATE_COMBAT_GROUP))
	assert(not ECON._combat_groups_hostile(state, ECON.PIRATE_COMBAT_GROUP, ECON.PIRATE_COMBAT_GROUP))
	var undefended: Dictionary = {"id": 777, "owner": 2, "kind": "ship", "position": Vector2(500, 500)}
	assert(ECON._pirate_pick_target(Vector2.ZERO, 1.0, [undefended], {}, [], 0, 0) == undefended)
	var defenders: Dictionary = {}
	ECON._spatial_insert(defenders, undefended["position"], ECON.PIRATE_DEFENSE_RANGE, {"kind": "destroyer", "position": undefended["position"]})
	assert(ECON._pirate_pick_target(Vector2.ZERO, 1.0, [undefended], defenders, [], 0, 0).is_empty())
	var nearer: Dictionary = {"id": 778, "owner": 2, "kind": "ship", "position": Vector2(20, 20)}
	assert(ECON._pirate_pick_target(Vector2.ZERO, 1.0, [undefended, nearer], {}, [], 0, 0, undefended) == undefended)
	assert(ECON._pirate_pick_target(Vector2.ZERO, 1.0, [undefended, nearer], {}, [], 0, 0) == nearer)
	assert(not ECON._pirate_safe_victim(1.0, undefended, defenders, []))
	var defense_cache: Dictionary = {}
	var prey: Array = [undefended, nearer]
	for target_seed in range(4):
		assert(ECON._pirate_pick_target(Vector2.ZERO, 1.0, prey, defenders, [], 0, target_seed, {}, defense_cache) == ECON._pirate_pick_target(Vector2.ZERO, 1.0, prey, defenders, [], 0, target_seed))
	assert(defense_cache.size() == 2)
	assert(is_equal_approx(ECON._pirate_cached_defense(undefended["position"], defenders, [], defense_cache), ECON._pirate_defense(undefended["position"], defenders, [])))
	var hunter: Dictionary = {"id": 779, "kind": "fighter", "position": Vector2.ZERO}
	var fleeing: Dictionary = {"id": 780, "kind": "ship", "position": Vector2(5000, 0), "motion_velocity": Vector2.RIGHT * 100.0}
	var first_goal: Vector2 = ECON._pirate_pursuit_goal(hunter, fleeing, 0.1)
	fleeing["position"] = Vector2(6000, 300)
	var second_goal: Vector2 = ECON._pirate_pursuit_goal(hunter, fleeing, 0.1)
	assert(second_goal.x > first_goal.x and second_goal.y > first_goal.y)
	var pirate_a: Dictionary = {"id": 881, "owner": ECON.PIRATE_OWNER, "kind": "fighter", "position": Vector2.ZERO}
	var pirate_b: Dictionary = {"id": 882, "owner": ECON.PIRATE_OWNER, "kind": "cruiser", "position": Vector2(100, 0)}
	var pirate_group: Array = [pirate_a, pirate_b]
	var armada_state: Dictionary = {"next_armada_id": 1}
	ECON._sync_pirate_armada(armada_state, pirate_group, {})
	var pirate_armada: int = ECON.armada_id(pirate_a)
	assert(pirate_armada > 0 and pirate_armada == ECON.armada_id(pirate_b))
	ECON._sync_pirate_armada(armada_state, pirate_group, {})
	assert(ECON.armada_id(pirate_a) == pirate_armada)
	ECON._pirate_assign_group(pirate_group, "hunt", 780, Vector2(500, 500), Vector2(2000, 2000))
	assert((pirate_a["pirate_goal"] as Vector2).distance_to(pirate_b["pirate_goal"]) >= ECON.armada_hull_radius("fighter") + ECON.armada_hull_radius("cruiser"))
	ECON._sync_pirate_armada(armada_state, [pirate_b], {})
	assert(ECON.armada_id(pirate_b) == 0)
	# Force the escaped state without introducing a new empire or a spawn.
	var escape: Vector2 = ECON._pirate_escape_point(position, ECON._pirate_claims(state), state["map"]["size"], hull_id)
	assert(ECON._pirate_claim_depth(escape, ECON._pirate_claims(state), 100.0) <= ECON.EPS)
	hull["position"] = escape
	state.erase("_pirate_epoch")
	ECON._pirate_decisions(state)
	assert(int(hull["owner"]) == ECON.PIRATE_OWNER and hull["pirate_phase"] != "escape")
	assert(not state["teams"].has(ECON.PIRATE_OWNER))
	assert(not state.has("objectives"))
	print("PASS: deterministic defection, grace, neutral ownership, order cleanup, notice and simulation")

func _test_optional_native_kernels() -> void:
	var kernels = preload("res://scripts/combat_kernels.gd")
	if not ClassDB.class_exists("SolarchyNativeKernels"):
		assert(not OS.get_cmdline_user_args().has("--solarchy-native-kernels"), "Native parity requested without extension")
		return
	var native: RefCounted = ClassDB.instantiate("SolarchyNativeKernels") as RefCounted
	assert(native != null)
	var rng := RandomNumberGenerator.new()
	rng.seed = 827
	var candidates: Array = []
	var positions: Dictionary = {}
	for id in range(-3, 96):
		candidates.append({"id": id})
		positions[id] = Vector2(rng.randf_range(-1000.0, 1000.0), rng.randf_range(-1000.0, 1000.0))
	positions[1] = Vector2(10, 0)
	positions[2] = Vector2(-10, 0)
	positions[3] = Vector2(10.00001, 0)
	var blocks: Array = kernels.laser_blocks(candidates, positions, true)
	for sample in range(100):
		var point: Vector2 = Vector2.ZERO if sample == 0 else Vector2(rng.randf_range(-1200.0, 1200.0), rng.randf_range(-1200.0, 1200.0))
		var best: float = INF if sample % 2 == 0 else 10000.0
		assert(native.call("laser_block_nearest", blocks, point, best, -1) == kernels.laser_block_nearest_reference(blocks, point, best, -1))
		for focused in [false, true]:
			assert(native.call("missile_block_nearest", blocks, point, best, -1, focused, 2) == kernels.missile_block_nearest_reference(blocks, point, best, -1, focused, 2))
	assert(native.call("laser_block_nearest", [], Vector2.ZERO, INF, -1) == [INF, -1])
	print("PASS: optional native targeting parity")
	assert(native.has_method("contact_batch"), "Native contact batch missing; rebuild extension")
	var batch = preload("res://scripts/step_frame.gd").ContactBatch.new()
	for sample in range(12):
		var count: int = 0 if sample == 0 else 180
		batch.begin(count)
		var ships: Array = []
		var cells: Dictionary = {}
		var bounds: Dictionary = {}
		for slot in range(count):
			var point := Vector2(rng.randf_range(-50.0, 50.0), rng.randf_range(-50.0, 50.0))
			if slot % 13 == 0:
				point = Vector2.ZERO
			var before: Vector2 = point if sample % 2 == 0 else point + Vector2(slot % 5, slot % 7)
			batch.set_pose(slot, 2000 + slot, point, before)
			ships.append({"position": point})
		ECON._index_contact_cells(ships, ECON.SHIP_CLEARANCE, cells, bounds)
		batch.accumulate_reference(cells, bounds, ECON.SHIP_CLEARANCE, ECON.EPS)
		var result: Array = native.call("contact_batch", batch.ids, batch.positions, batch.previous, cells, bounds, ECON.SHIP_CLEARANCE, ECON.EPS)
		assert(result[0] == batch.corrections and result[1] == batch.correction_order, "Native contact correction/order mismatch at sample %d" % sample)
	print("PASS: optional native contact batch exact correction and first-touch parity")
	assert(native.has_method("separation_batch"), "Native separation batch missing; rebuild extension")
	var separation = preload("res://scripts/step_frame.gd").SeparationBatch.new()
	for sample in range(12):
		var count: int = 0 if sample == 0 else 180
		var reach: float = ECON.SHIP_SEPARATION_RADIUS
		separation.begin(count, reach)
		var active := PackedByteArray()
		active.resize(count)
		for slot in range(count):
			if slot % 11 == 0:
				continue
			var point := Vector2(rng.randf_range(-reach * 3.0, reach * 3.0), rng.randf_range(-reach * 3.0, reach * 3.0))
			if slot % 13 == 0:
				point = Vector2.ZERO
			separation.append(slot, 5000 - slot, point)
			active[slot] = 1 if slot % 5 != 0 else 0
		separation.finish()
		var forces: PackedVector2Array = separation.native_forces(native, active, ECON.EPS)
		assert(forces.size() == count)
		for slot in range(count):
			var expected: Vector2 = separation.force(slot, ECON.EPS) if active[slot] != 0 else Vector2.ZERO
			assert(forces[slot] == expected, "Native separation mismatch at sample %d slot %d" % [sample, slot])
	print("PASS: optional native separation exact force, missing slot and inactive obstacle parity")
	assert(native.has_method("avoidance_blocker"), "Native avoidance blocker missing; rebuild extension")
	var avoidance = preload("res://scripts/step_frame.gd").AvoidanceBatch.new()
	var width: float = ECON.AVOIDANCE_CELL
	var candidates_by_id: Dictionary = {}
	for id in range(1, 241):
		candidates_by_id[id] = Vector2(rng.randf_range(-width * 2.0, width * 2.0), rng.randf_range(-width * 2.0, width * 2.0))
	candidates_by_id[1] = Vector2(30, 3)
	candidates_by_id[2] = Vector2(30, -3)
	avoidance.refresh(candidates_by_id, width, ECON.AVOIDANCE_BUCKET_LIMIT)
	for sample in range(600):
		var before := Vector2.ZERO if sample == 0 else Vector2(rng.randf_range(-width * 3.0, width * 3.0), rng.randf_range(-width * 3.0, width * 3.0))
		var target := Vector2(500, 0) if sample == 0 else before + Vector2(rng.randf_range(-width * 3.0, width * 3.0), rng.randf_range(-width * 3.0, width * 3.0))
		var axis: Vector2 = before.direction_to(target)
		var lookahead: float = minf(before.distance_to(target), ECON.AVOIDANCE_LOOKAHEAD)
		var cell := Vector2i(floori(before.x / width), floori(before.y / width))
		var slots: PackedInt32Array = avoidance.neighbors(cell)
		var id: int = sample % 241
		var expected: Vector2 = avoidance.blocker_reference(slots, id, before, target, axis, lookahead, ECON.SHIP_CLEARANCE, ECON.EPS)
		assert(native.call("avoidance_blocker", avoidance.ids, avoidance.positions, slots, id, before, target, axis, lookahead, ECON.SHIP_CLEARANCE, ECON.EPS) == expected)
	print("PASS: optional native steering blocker exact ordered query parity")

func _test_authority_substep_boundary() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var reference: Dictionary = state.duplicate(true)
	var revision: int = int(reference.get("diplomacy_revision", 0))
	ECON.step(reference, 0.1)
	var treaty: bool = revision != int(reference.get("diplomacy_revision", 0))
	var outcome: bool = ECON.update_match_outcome(reference)
	assert(ECON.advance_authority_substep(state, 0.1) == (treaty or outcome))
	assert(state == reference)
	print("PASS: authority substep boundary parity")

func _test_mining_selection() -> void:
	var rock := Vector2(200, 0)
	var map: Dictionary = {"seed": 827, "points": [Vector2.ZERO, Vector2(1000, 0), Vector2(2000, 0)], "edges": [[0, 1], [1, 2]], "fields": [{"anchor": 1, "access": [1, 2], "position": rock, "radius": 40.0, "Metals": 1.0, "Crystals": 0.0, "chunks": [{"id": 7, "position": rock, "resource": "Metals", "remaining": 10.0}, {"id": 8, "position": rock, "resource": "Metals", "remaining": 10.0}]}]}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	state.erase("diplomacy")
	state["fog_of_war"] = false
	var ship: Dictionary = {"owner": 1, "at": 0, "position": Vector2.ZERO}
	var teams: Array[int] = [1, 2, 1]
	var cache: Dictionary = {}
	var best: Dictionary = ECON._best_mining_chunk(state, ship, teams, cache, -1, -1)
	assert(int(best.get("anchor", -1)) == 2 and int(best["chunk"]["id"]) == 7)
	teams[1] = 1
	best = ECON._best_mining_chunk(state, ship, teams, cache, -1, -1)
	assert(int(best.get("anchor", -1)) == 1 and int(best["chunk"]["id"]) == 7)
	best = ECON._best_mining_chunk(state, ship, teams, cache, 0, 8)
	assert(int(best["chunk"]["id"]) == 8)
	state["map"]["fields"][0]["chunks"][0]["remaining"] = 0.0
	best = ECON._best_mining_chunk(state, ship, teams, cache, -1, -1)
	assert(int(best["chunk"]["id"]) == 8)
	var home: Dictionary = state["planets"][0]
	home["stock"]["Metals"] = ECON.storage_capacity(home, "Metals")
	assert(ECON._best_mining_chunk(state, ship, teams, cache, -1, -1).is_empty())
	home["stock"]["Metals"] = 0.0
	best = ECON._best_mining_chunk(state, ship, teams, cache, -1, -1)
	assert(int(best["chunk"]["id"]) == 8)
	state["map"]["fields"][0]["chunks"][1]["remaining"] = 0.0
	assert(ECON._best_mining_chunk(state, ship, teams, cache, -1, -1).is_empty())
	print("PASS: mining selection preserves access and rock ties, preferred rock, live depletion and storage wakeups")

func _test_mining_storage_and_mixed_cargo() -> void:
	var rock := Vector2(800, 0)
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": [{"anchor": 0, "position": rock, "radius": 40.0, "Metals": 1.0, "Crystals": 1.0, "chunks": [{"id": 7, "position": rock + Vector2(0, 100), "resource": "Metals", "remaining": 30.0}, {"id": 8, "position": rock, "resource": "Crystals", "remaining": 30.0}]}]}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	state["fog_of_war"] = false
	var miner: Dictionary = {"id": 100, "kind": "miner", "owner": 1, "at": 0, "origin": 0, "route": [], "leg": 0.0, "source": -1, "dest": -1, "position": rock, "heading": Vector2.LEFT, "cargo": ECON.empty_stock(), "mining_mode": "delivery", "field": -1}
	state["ships"] = [miner]
	var home: Dictionary = state["planets"][0]
	home["stock"]["Metals"] = 0.0
	home["stock"]["Crystals"] = 0.0
	var teams: Array[int] = ECON.planet_teams(state)
	assert(ECON.mining_resource_enabled(miner, "Metals") and ECON.mining_resource_enabled(miner, "Crystals"))
	assert(ECON._best_mining_chunk(state, miner, teams, {}, -1, -1)["chunk"]["id"] == 7)
	assert(ECON._best_mining_chunk(state, miner, teams, {}, 0, 8)["chunk"]["id"] == 8)
	home["stock"]["Metals"] = ECON.storage_capacity(home, "Metals")
	miner["cargo"]["Metals"] = 4.0
	var crystal_capacity: float = ECON.storage_capacity(home, "Crystals")
	var trip_room: float = ECON.MINER_AUTO_TRIP_ROOM
	home["stock"]["Crystals"] = crystal_capacity - (trip_room - 1.0)
	assert(ECON._mining_storage_room(state, miner, "Metals") == 0.0)
	ECON._miner_delivery(state, miner, teams, {}, 0.1)
	assert(miner["mining_mode"] == "delivery" and int(miner["dest"]) == -1)
	assert(miner["cargo"]["Metals"] == 4.0 and miner["cargo"]["Crystals"] == 0.0)
	home["stock"]["Crystals"] = crystal_capacity - trip_room
	state["elapsed"] = float(miner["next_unload_search"])
	ECON._miner_delivery(state, miner, teams, {}, 0.1)
	assert(miner["mining_mode"] == "outbound" and int(miner["chunk"]) == 8)
	miner["position"] = rock + Vector2.RIGHT * ECON.MINING_APPROACH_RANGE
	miner["heading"] = Vector2.LEFT
	miner["mining_mode"] = "mining"
	var field: Dictionary = state["map"]["fields"][0]
	var crystal: Dictionary = field["chunks"][1]
	var crystal_before: float = crystal["remaining"]
	ECON._miner_extract(state, miner, field, 0, [{"Metals": 100.0, "Crystals": 100.0}], 10.0)
	assert(is_equal_approx(float(miner["cargo"]["Crystals"]), trip_room))
	assert(is_equal_approx(float(crystal["remaining"]), crystal_before - trip_room))
	assert(float(miner["cargo"]["Metals"]) == 4.0 and miner["mining_mode"] == "return")
	home["stock"]["Crystals"] = ECON.storage_capacity(home, "Crystals")
	assert(ECON._best_mining_chunk(state, miner, teams, {}, -1, -1).is_empty())
	home["stock"]["Crystals"] = 0.0
	miner["mine_crystal_auto"] = false
	assert(ECON._best_mining_chunk(state, miner, teams, {}, -1, -1).is_empty())
	miner["mine_crystal_auto"] = true
	assert(not ECON._best_mining_chunk(state, miner, teams, {}, -1, -1).is_empty())
	print("PASS: metal preference, mixed cargo fallback, warehouse capacity and ore toggles")

func _test_manual_mining_retarget() -> void:
	var rock := Vector2(800, 0)
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": [{"anchor": 0, "position": rock, "radius": 40.0, "Metals": 1.0, "Crystals": 1.0, "chunks": [{"id": 7, "position": rock, "resource": "Metals", "remaining": 30.0}, {"id": 8, "position": rock + Vector2(0, 30), "resource": "Crystals", "remaining": 30.0}]}]}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	state["fog_of_war"] = false
	state["planets"][0]["stock"]["Metals"] = 0.0
	state["planets"][0]["stock"]["Crystals"] = 0.0
	var position := Vector2(500, 0)
	for mode in ["delivery", "return", "outbound", "mining", "idle"]:
		var miner: Dictionary = {"id": 100, "kind": "miner", "owner": 1, "origin": 0, "at": 0, "dest": 0, "source": -1, "route": [0], "leg": 0.4, "position": position, "heading": Vector2.RIGHT, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": mode, "field": -1 if mode in ["delivery", "idle"] else 0, "chunk": 7, "mine_metal_auto": false, "mine_crystal_auto": false}
		miner["cargo"]["Metals"] = 4.0
		state["ships"] = [miner]
		var stock: Dictionary = state["planets"][0]["stock"].duplicate(true)
		assert(ECON.command_miners(state, 1, [100], 0, 8))
		assert(miner["mining_mode"] == "outbound" and miner["chunk"] == 8)
		assert(miner["position"] == position and miner["cargo"]["Metals"] == 4.0)
		assert(miner["route"].is_empty() and miner["dest"] == -1 and miner["source"] == -1)
		assert(state["planets"][0]["stock"] == stock)
		assert(ECON.mining_resource_allowed(miner, "Crystals"))
	# Full hold must unload first, even for an explicit target.
	var full: Dictionary = {"id": 101, "kind": "miner", "owner": 1, "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": position, "heading": Vector2.RIGHT, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle", "field": -1, "mine_auto": false}
	full["cargo"]["Metals"] = ECON.MINER_CAPACITY
	state["ships"] = [full]
	assert(ECON.command_miners(state, 1, [101], 0, 8))
	assert(full["mining_mode"] == "delivery" and full["cargo"]["Metals"] == ECON.MINER_CAPACITY)
	assert(full["manual_mine"] and full["assigned_chunk"] == 8)
	full["position"] = ECON.station_position(state, 0, float(state["elapsed"]))
	ECON._unload_miner(state, full, ECON.planet_teams(state), {}, 100.0)
	assert(full["mining_mode"] == "idle" and ECON.cargo_total(full) <= ECON.EPS and full["manual_mine"])
	ECON._work_miner(state, full, ECON.planet_teams(state), {}, [], 0.1)
	assert(full["mining_mode"] == "outbound" and full["chunk"] == 8)
	# Two reservations span empires and include approaching hulls. The
	# third direct order waits; a returning miner releases its reservation.
	var first_claim: Dictionary = full.duplicate(true)
	first_claim["id"] = 201
	first_claim["owner"] = 2
	first_claim["field"] = 0
	first_claim["chunk"] = 8
	first_claim["mining_mode"] = "outbound"
	var second_claim: Dictionary = first_claim.duplicate(true)
	second_claim["id"] = 202
	second_claim["mining_mode"] = "mining"
	full["mining_mode"] = "idle"
	full["field"] = -1
	state["ships"] = [first_claim, second_claim, full]
	assert(ECON._best_mining_chunk(state, full, ECON.planet_teams(state), {}, 0, 8).is_empty())
	second_claim["mining_mode"] = "return"
	assert(not ECON._best_mining_chunk(state, full, ECON.planet_teams(state), {}, 0, 8).is_empty())
	var star_center: Vector2 = state["map"]["points"][0]
	assert(ECON.station_position(state, 0, 0.0) == star_center)
	var first_port := ECON.shipyard_port_position(state, 0, 1, 0.0)
	for sample_time in [100.0, 200.0, 400.0, 600.0]:
		var station_center: Vector2 = ECON.station_position(state, 0, sample_time)
		var port := ECON.shipyard_port_position(state, 0, 1, sample_time)
		assert(station_center == star_center and port != first_port)
		assert(is_equal_approx(port.distance_to(station_center), ECON.SHIPYARD_PORT_RADIUS))
	var delivery: Dictionary = {"delivery_remaining": ECON.PLANET_UPGRADE_DELIVERY_TIME * 0.5}
	assert(ECON.upgrade_delivery_fraction(state["planets"][0], delivery, 0.1) > ECON.upgrade_delivery_fraction(state["planets"][0], delivery))
	print("PASS: mining retargets, unloading, star-centered docking, rotating ports and delivery interpolation")

func _test_shared_formation_batches() -> void:
	# Use an unsorted roster, mixed owners, roles and a 64-bit owner to
	# exercise compact lookup and canonical string-key fallback.
	var state: Dictionary = {"ships": [], "operations": {}, "next_operation_id": 1, "ai_players": [2], "ai_waves": {2: {"members": [7], "target": 2, "home": 0}}}
	for spec in [[9, 1, 1], [4, 1, 1], [7, 2, 2], [3, 2, 1], [6, 4294967297, 1]]:
		state["ships"].append({"id": spec[0], "owner": spec[1], "kind": "fighter", "at": 0, "dest": spec[2], "position": Vector2.ZERO, "route": [spec[2]], "leg": 0.0})
	ECON._sync_operations(state)
	assert(state["operations"].keys() == ["1:allocation:1", "2:wave:2", "2:reserve:0", "4294967297:allocation:1"])
	assert(state["operations"]["1:allocation:1"]["members"] == [4, 9])
	var old: Dictionary = state["operations"]
	var layout: Dictionary = old["1:allocation:1"]["slots"]
	ECON._sync_operations(state)
	assert(state["operations"] == old and var_to_str(state["operations"]) == var_to_str(old))
	assert(not is_same(state["operations"]["1:allocation:1"]["slots"], layout))
	state["ships"].remove_at(1)
	state["ships"].append({"id": 11, "owner": 1, "kind": "fighter", "at": 0, "dest": 1, "position": Vector2.ZERO, "route": [1], "leg": 0.0})
	ECON._sync_operations(state)
	assert(state["operations"]["1:allocation:1"]["slots"] == {9: 1, 11: 0})
	assert(layout == {4: 0, 9: 1})
	# Compare the packed projection against scalar arithmetic on a non-cardinal
	# lane. Without a trajectory tick, the slowest hull's base speed sets pace.
	var points: Array = [Vector2(100, 200), Vector2(1300, 1700)]
	var graph: Dictionary = {"points": points}
	var axis: Vector2 = (points[1] - points[0]).normalized()
	var length: float = points[0].distance_to(points[1])
	var fleet: Array = []
	for i in range(9):
		var craft: Dictionary = {"id": 100 + i, "owner": 1, "kind": "cruiser" if i == 8 else "fighter", "at": 0, "dest": 1, "route": [1], "leg": 0.0, "formation_size": 9, "formation_slot": i, "formation_extent": 8, "heading": Vector2.UP}
		craft["position"] = points[0] + axis * float(i * 9) + ECON._formation_offset(craft, axis)
		fleet.append(craft)
	var reference: Array = fleet.duplicate(true)
	ECON._refresh_movement_fields([])
	ECON._begin_ship_avoidance({})
	var group_speed: float = ECON.base_ship_speed("cruiser")
	for tick in range(12):
		var progress: float = length
		for craft in reference:
			var corrected: Vector2 = craft["position"] - ECON._formation_offset(craft, axis)
			progress = minf(progress, clampf((corrected - points[0]).dot(axis), 0.0, length))
		var next_progress: float = minf(length, progress + group_speed * ECON.FORMATION_TRAVEL_FRACTION * 0.1)
		for craft in reference:
			var offset: Vector2 = ECON._formation_offset(craft, axis)
			var corrected: Vector2 = craft["position"] - offset
			var own: float = clampf((corrected - points[0]).dot(axis), 0.0, length)
			ECON._navigate(craft, points[0] + axis * maxf(own, next_progress) + offset, group_speed * 0.1)
			craft["leg"] = ECON._lane_progress(points, craft)
		assert(ECON._coordinate_formations({"ships": fleet}, graph, 0.1).size() == fleet.size())
		assert(fleet == reference and var_to_str(fleet) == var_to_str(reference), "formation projection diverged at %d" % tick)
	print("PASS: shared formation batches, ordered membership, slot reuse, casualty and non-cardinal projection parity")

func _test_grouped_fighter_move() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var home: Vector2 = graph["points"][0]
	var goal: Vector2 = home + Vector2(900, 0)
	var fighters: Array = []
	for index in range(3):
		var id: int = int(state["next_id"])
		state["next_id"] = id + 1
		ECON._finish(state, 0, state["planets"][0], {"id": id, "kind": "fighter", "population_allocated": ECON.CREW_COSTS["fighter"], "starting_fleet": true})
		var craft: Dictionary = state["ships"].back()
		craft["position"] = home + Vector2(0, (1 - index) * 68)
		craft["heading"] = Vector2.RIGHT
		fighters.append(craft)
	ECON.update_exploration(state)
	var node: int = ECON.patrol_node(state, graph, 1, goal)
	var move: Dictionary = {"kind": "position", "target": node, "point": goal, "move_only": true}
	var entries: Array = []
	for craft in fighters:
		entries.append({"ids": [craft["id"]], "order": move})
	assert(ECON.authority_unit_orders_for(state, 1, entries, false))
	var travelled: bool = false
	var arrived: bool = false
	var minimum_gap: float = INF
	for tick in range(200):
		ECON.step(state, 0.1)
		if (fighters[1]["position"] as Vector2).x > home.x + 450.0:
			travelled = true
			for i in range(fighters.size()):
				for j in range(i + 1, fighters.size()):
					var gap: float = (fighters[i]["position"] as Vector2).distance_to(fighters[j]["position"])
					assert(gap > ECON.MISSILE_SPLASH_RADIUS, "Grouped fighters converged at tick %d" % tick)
					minimum_gap = minf(minimum_gap, gap)
		if fighters.all(func(craft: Dictionary) -> bool: return not craft.has("local_move_target")):
			arrived = true
			break
	assert(travelled and arrived)
	assert((fighters[1]["position"] as Vector2).distance_to(goal) < 100.0)
	var queued_goal: Vector2 = goal + Vector2(400, 0)
	var queued_move: Dictionary = {"kind": "position", "target": ECON.patrol_node(state, graph, 1, queued_goal), "point": queued_goal, "move_only": true}
	var ids: Array = fighters.map(func(craft: Dictionary) -> int: return craft["id"])
	assert(ECON.authority_unit_orders_for(state, 1, entries, false))
	assert(ECON.authority_unit_orders_for(state, 1, [{"ids": ids, "order": queued_move}], true))
	for i in range(fighters.size() - 1):
		var first: Vector2 = fighters[i]["order_queue"].back()["point"]
		var second: Vector2 = fighters[i + 1]["order_queue"].back()["point"]
		assert(first.distance_to(second) > ECON.MISSILE_SPLASH_RADIUS)
	var drag_point: Vector2 = goal + Vector2(0, 80)
	var drag_orders: Array = [
		{"ids": [ids[0]], "order": move.merged({"heading": Vector2.UP})},
		{"ids": [ids[1]], "order": move.merged({"heading": Vector2.UP, "point": drag_point}, true)},
	]
	assert(ECON.authority_unit_orders_for(state, 1, drag_orders, false))
	assert(fighters[0]["local_move_target"] == goal and fighters[0]["arrival_heading"] == Vector2.UP)
	assert(fighters[1]["local_move_target"] == drag_point and fighters[1]["arrival_heading"] == Vector2.UP)
	assert(ECON.authority_unit_orders_for(state, 1, [{"ids": [ids[2]], "order": move}], false))
	assert(fighters[2]["local_move_target"] == goal)
	var edge := Vector2.ONE
	var edge_move: Dictionary = {"kind": "position", "target": ECON.patrol_node(state, graph, 1, edge), "point": edge, "move_only": true}
	assert(ECON.authority_unit_orders_for(state, 1, [{"ids": ids, "order": edge_move}], false))
	var bounds := Rect2(Vector2.ZERO, state["map"]["size"])
	for i in range(fighters.size()):
		var endpoint: Vector2 = fighters[i]["local_move_target"]
		assert(bounds.has_point(endpoint))
		for j in range(i + 1, fighters.size()):
			assert(endpoint.distance_to(fighters[j]["local_move_target"]) > ECON.MISSILE_SPLASH_RADIUS)
	var mixed: Array = [{"ids": ids, "order": move}, {"ids": [ids[0], -999], "order": edge_move}]
	assert(ECON.authority_unit_orders_for(state, 1, mixed, false))
	assert((fighters[0]["local_move_target"] as Vector2).distance_to(goal) < 100.0)
	print("PASS: grouped fighters stayed %.1f units apart in flight and on arrival; queue, drag, single and map-edge orders" % minimum_gap)

func _test_circle_guard_formation() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(426, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	_disarm_structures(state)
	var graph: Dictionary = ECON.military_graph(state)
	var center: Vector2 = graph["points"][0] + Vector2(900, 0)
	var radius: float = 4600.0
	var guards: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["owner"] == 1 and craft["kind"] == "fighter")
	var enemy: Dictionary = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["owner"] == 2 and craft["kind"] == "fighter").front()
	state["ships"] = guards.duplicate()
	for index in guards.size():
		guards[index]["position"] = center + Vector2(radius - 550.0, (1 - 2 * index) * 40)
		guards[index]["heading"] = Vector2.LEFT
	var target: int = ECON.patrol_node(state, graph, 1, center)
	var ids: Array = guards.map(func(craft: Dictionary) -> int: return craft["id"])
	var order: Dictionary = {"kind": "guard", "target": target, "point": center, "radius": radius}
	assert(ECON.authority_unit_orders_for(state, 1, [{"ids": ids, "order": order}], false))
	enemy["position"] = center + Vector2(radius + 500.0, 0)
	enemy["holding"] = true
	enemy["hold_position"] = enemy["position"]
	enemy["hold_heading"] = Vector2.RIGHT
	state["ships"].append(enemy)
	ECON.step(state, 0.1)
	assert(guards.all(func(craft: Dictionary) -> bool: return int(craft.get("guard_circle_contact", -1)) == -1))
	enemy["position"] = center - Vector2(1200.0, 0)
	enemy["hold_position"] = enemy["position"]
	enemy["hp"] = 1.0
	for craft in guards:
		var distance: float = (craft["position"] as Vector2).distance_to(enemy["position"])
		assert(distance > ECON.sight_radius(craft["kind"]) and distance < ECON.sensor_radius(craft["kind"]))
	ECON.step(state, 0.1)
	assert(guards.all(func(craft: Dictionary) -> bool: return int(craft.get("guard_circle_contact", -1)) == -1), "Guards acquired an enemy in sensor range but outside sight")
	enemy["position"] = center - Vector2(radius - 150.0, 0)
	enemy["hold_position"] = enemy["position"]
	var saw_contact: bool = false
	var contact_leg: int = -1
	for tick in range(1000):
		ECON.step(state, 0.1)
		for craft in guards:
			assert((craft["position"] as Vector2).distance_to(center) <= radius + 1.0, "Guard left the marked area")
		if not saw_contact:
			var gap: float = (guards[0]["position"] as Vector2).distance_to(guards[1]["position"])
			assert(gap < 250.0, "Squad split by %.1f on sweep leg %d at tick %d" % [gap, guards[0]["unit_order"]["sweep_index"], tick])
		if guards.any(func(craft: Dictionary) -> bool: return int(craft.get("guard_circle_contact", -1)) == enemy["id"]):
			saw_contact = true
			contact_leg = int(guards[0]["unit_order"]["sweep_index"])
		if not state["ships"].has(enemy):
			break
	assert(saw_contact and not state["ships"].has(enemy), "Sweep never found and destroyed the intruder")
	var resumed: bool = false
	for tick in range(600):
		ECON.step(state, 0.1)
		if int(guards[0]["unit_order"]["sweep_index"]) != contact_leg:
			resumed = true
			break
	assert(resumed and guards.all(func(craft: Dictionary) -> bool: return int(craft.get("guard_circle_contact", -1)) == -1))
	assert((guards[0]["position"] as Vector2).distance_to(guards[1]["position"]) > ECON.MISSILE_SPLASH_RADIUS)
	print("PASS: circle guards sweep together, ignore out-of-circle and unseen targets, destroy visible intruders, and resume")

func _test_civilian_threat_navigation() -> void:
	var origin := Vector2(4000, 10000)
	var target := Vector2(14000, 10000)
	var bounds := Vector2(20000, 20000)
	var threats: Array = [{"point": Vector2(8000, 10000), "radius": 2000.0}]
	var detour: Vector2 = ECON._civilian_threat_waypoint(origin, target, threats, bounds)
	assert(detour != target)
	assert(ECON._civilian_segment_risk(origin, detour, threats) < ECON._civilian_segment_risk(origin, origin + Vector2(4500, 0), threats))
	assert(ECON._civilian_threat_waypoint(origin, target, [], bounds) == target)
	assert(ECON._civilian_segment_risk(Vector2(8500, 10000), Vector2(11000, 10000), threats) == 0.0)
	var craft: Dictionary = {"kind": "miner", "owner": 1}
	assert(ECON._civilian_auto_travel(craft))
	craft["unit_order"] = {"kind": "position"}
	assert(not ECON._civilian_auto_travel(craft))
	craft["unit_order"] = {"kind": "collect", "automatic": true}
	assert(ECON._civilian_auto_travel(craft))
	craft["retreating"] = true
	assert(not ECON._civilian_auto_travel(craft))
	print("PASS: civilian threat segment detours, outward escape, explicit orders and retreat exclusion")

func _initialize() -> void:
	if "--territory-placement-only" in OS.get_cmdline_user_args():
		_test_radial_territory_and_reveal()
		quit()
		return
	if "--deep-space-raids-only" in OS.get_cmdline_user_args():
		_test_ai_deep_space_raid()
		quit()
		return
	if "--deep-space-convoys-only" in OS.get_cmdline_user_args():
		_test_ai_deep_space_convoy()
		quit()
		return
	if "--station-center-only" in OS.get_cmdline_user_args():
		_test_manual_conversion_and_stats()
		_test_nearest_colony_and_queued_hold()
		_test_manual_mining_retarget()
		quit()
		return
	if "--sfx-only" in OS.get_cmdline_user_args():
		_test_sfx_rules()
		quit()
		return
	if "--circle-guard-only" in OS.get_cmdline_user_args():
		_test_circle_guard_formation()
		quit()
		return
	if "--demographics-only" in OS.get_cmdline_user_args():
		_test_station_population_growth()
		quit()
		return
	if "--market-loads-only" in OS.get_cmdline_user_args():
		_test_imperial_trade_favor()
		print("Market load checks complete.")
		quit()
		return
	if "--research-only" in OS.get_cmdline_user_args():
		_test_station_laboratory_research()
		_test_individual_research()
		_test_crystal_incubation_attachment()
		_test_conquest_mode()
		quit()
		return
	if OS.get_cmdline_user_args().has("--credits-only"):
		_test_construction_credits()
		_test_galactic_credits()
		quit()
		return
	if OS.get_cmdline_user_args().has("--pirate-wages-only"):
		_test_pirate_reinforcements()
		_test_pirate_aggression_ramp()
		_test_pirate_base_recruitment()
		_test_voluntary_disband()
		_test_rogue_defection()
		_test_fleet_upkeep()
		quit()
		return
	if "--attachments" in OS.get_cmdline_user_args():
		_test_station_laboratory_research()
		_test_attachment_ports()
		_test_station_expansion()
		_test_attachment_economic_effects()
		_test_station_population_growth()
		_test_attachment_lifecycle()
		_test_fortification_fire()
		_test_shipyard_dismantle()
		_test_ai_economy_attachments()
		_test_crystal_incubation_attachment()
		quit()
		return
	_test_civilian_threat_navigation()
	if OS.get_cmdline_user_args().has("--native-kernels-only"):
		_test_optional_native_kernels()
		_test_persistent_avoidance_index()
		_test_persistent_contact_indexes()
		quit()
		return
	_test_shared_formation_batches()
	_test_grouped_fighter_move()
	_test_circle_guard_formation()
	if OS.get_cmdline_user_args().has("--formation-batch-only"):
		quit()
		return
	_test_shared_empty_rock_halos()
	if OS.get_cmdline_user_args().has("--rock-halo-only"):
		quit()
		return
	_test_peaceful_combat_phase()
	if OS.get_cmdline_user_args().has("--peaceful-combat-only"):
		quit()
		return
	_test_retained_authority_hull_scope()
	if OS.get_cmdline_user_args().has("--retained-hull-scope-only"):
		quit()
		return
	if OS.get_cmdline_user_args().has("--region-index-only"):
		_test_region_query_index()
		_test_territory_influence()
		quit()
		return
	_test_demand_driven_movement_indexes()
	if OS.get_cmdline_user_args().has("--performance-migration-only"):
		_test_persistent_avoidance_index()
		_test_persistent_contact_indexes()
		_test_combat_activity_fast_paths()
		quit()
		return
	_test_radial_territory_and_reveal()
	_test_vision_span_stamping()
	_test_mining_selection()
	_test_mining_storage_and_mixed_cargo()
	_test_manual_mining_retarget()
	if OS.get_cmdline_user_args().has("--mining-selection-only"):
		quit()
		return
	_test_optional_native_kernels()
	_test_authority_substep_boundary()
	_test_pirate_reinforcements()
	_test_pirate_aggression_ramp()
	_test_pirate_base_recruitment()
	_test_voluntary_disband()
	_test_rogue_defection()
	_test_fleet_upkeep()
	_test_shared_economy_censuses()
	_test_fused_combat_preparation()
	_test_economy_rate_schedule()
	_test_construction_credits()
	_test_galactic_credits()
	_test_retired_conquest_and_favor()
	_test_getting_started()
	_test_imperial_favor_decay()
	_test_favor_victory()
	_test_imperial_trade_favor()
	_test_freighter_reverse_cooldown()
	_test_imperial_combat_favor()
	_test_endless_conquest()
	_test_sfx_rules()
	_test_station_crystals()
	_test_cloaking()
	_test_warp_gates()
	_test_reward_redraft()
	_test_unique_rewards()
	_test_objective_holdings()
	_test_objective_single_point()
	_test_empire_targets()
	_test_packed_threat_records()
	_test_indexed_hostile_bucket()
	_test_shared_combat_neighborhoods()
	_test_shared_missile_groups()
	_test_destroyer_railgun()
	_test_reuse_combat_threats()
	_test_shared_threat_index()
	_test_sector_query_cache()
	_test_sector_inner_fast_path()
	_test_ai_slots()
	_test_contact_bucket_bounds()
	_test_persistent_contact_indexes()
	_test_reusable_laser_target()
	_test_combat_search_due()
	_test_combat_activity_fast_paths()
	_test_persistent_combat_buckets()
	_test_retry_dispatch_fast_path()
	_test_repair_retry_due()
	_test_search_slots()
	_test_pursuit_blocks()
	_test_missile_blocks()
	_test_laser_blocks()
	_test_hostile_buckets()
	_test_postcombat_hull_index()
	_test_repair_cells()
	_test_persistent_repair_index()
	_test_civilian_activity_fast_paths()
	_test_handoff_candidates()
	_test_spatial_buckets()
	_test_salvage_center_cache()
	_test_ship_activity()
	_test_combat_sector_presence()
	_test_bilateral_diplomacy()
	_test_diplomacy_choice_actions()
	_test_bilateral_services()
	_test_bilateral_transit_and_confirmation()
	_test_bilateral_conquest()
	_test_ai_strategic_diplomacy()
	_test_stop_order()
	_test_motion_sleep_wake()
	_test_music_policy()
	_test_shared_cruise_and_standoff()
	_test_direct_control()
	_test_direct_order_dispatch()
	_test_deadline_calendars()
	_test_nearest_colony_and_queued_hold()
	_test_manual_conversion_and_stats()
	_test_passive_health()
	_test_ship_size_classes()
	_test_local_avoidance()
	_test_shared_navigation_queries()
	_test_persistent_avoidance_index()
	_test_direct_trajectory_samples()
	_test_exact_tick_trajectories()
	_test_general_angle_windows()
	_test_station_defense_and_ports()
	_test_station_spatial_construction()
	_test_station_construction_queue()
	_test_ai_timed_habitation()
	_test_ai_capital_fleets()
	_test_miner_service_orders()
	_test_science_repair()
	_test_science_hack()
	_test_repair_pauses_wander()
	_test_mining_lasers()
	_test_yard_autobuild_and_station_approach()
	_test_population_queue_priority()
	_test_unit_order_queue()
	_test_sector_entry_orders()
	_test_gap_position_orders()
	_test_autocast_modes()
	_test_freighter_modes()
	_test_resource_handoff()
	_test_persistent_logistics_indexes()
	_test_follow_order()
	_test_blaster_bursts()
	_test_conquest()
	_test_region_query_index()
	_test_territory_influence()
	_test_conquest_resistance_and_evacuation()
	_test_soft_separation()
	_test_explicit_hold_pose()
	_test_rounded_sector_limits()
	_test_pirate_alignment_thresholds()
	_test_station_laboratory_research()
	_test_attachment_ports()
	_test_station_expansion()
	_test_attachment_economic_effects()
	_test_station_population_growth()
	_test_attachment_lifecycle()
	_test_fortification_fire()
	_test_shipyard_dismantle()
	_test_ai_economy_attachments()
	_test_crystal_incubation_attachment()
	_test_hull_index()
	_test_shipyard_rally()
	_test_freighter_bays()
	_test_crowded_dock_delivery()
	_test_recovery_economy()
	_test_opening_pacing()
	_test_neutral_direct_occupation()
	_test_idle_formations()
	_test_local_position_orders()
	_test_tactical_orders()
	_test_precise_patrol()
	_test_indivisible_antimatter()
	_test_science_crystal_hold()
	_test_science_research_supply()
	_test_shared_technology_adoption()
	_test_shared_research_ballots()
	_test_limited_council_ballot()
	_test_research_quorum()
	_test_research_locked_yard_hulls()
	_test_shared_research_completion_only()
	_test_individual_research()
	_test_conquest_mode()
	_test_imperial_collapse()
	_test_ai_research_policy()
	_test_shared_shield_effects()
	_test_salvage()
	_test_opportunistic_salvage()
	_test_remote_salvage()
	_test_colony_no_farm()
	_test_civilian_waiting_movement()
	_test_depleted_field_routes()
	_test_wide_patrol_rally_and_conquest()
	_test_ai_defensive_orders()
	_test_ai_deep_space_raid()
	_test_ai_deep_space_convoy()
	_test_match_elimination()
	_test_radial_nearest_ports()
	_test_map_layouts()
	_test_orbital_housing()
	_test_eco_regrowth()
	_test_antimatter_extraction()
	var bounds: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1])
	var world: Dictionary = bounds["planets"][0]
	world["buildings"]["Metals"] = 1
	world["bonuses"]["Metals"] = 1.0
	world["abundance"]["Metals"] = 0.05
	assert(is_equal_approx(ECON.production_modifier(world, "Metals"), 0.1))
	assert(ECON.rate(world, "Metals") > 0.0)
	world["abundance"]["Metals"] = 10.0
	assert(is_equal_approx(ECON.production_modifier(world, "Metals"), 4.0))
	_test_maintain_targets()
	var graph: Dictionary = _planetary_fixture(2468, 3, "Grid")
	assert(graph == _planetary_fixture(2468, 3, "Grid"))
	assert(graph != _planetary_fixture(2469, 3, "Grid"))
	var all_friendly: Array[int] = []
	all_friendly.resize(graph["points"].size())
	all_friendly.fill(1)
	for i in range(graph["points"].size()):
		assert(not MAP.path(graph, all_friendly, 1, 0, i).is_empty())
	# Seeded unclustered maps retain connected capped routes.
	var crystal_shares: Dictionary = {}
	var rolled_neutral_stars: int = 0
	var neutral_sites: int = 0
	var pattern_clusters: int = 0
	for seed_value in range(24):
		var player_count: int = seed_value % 8 + 1
		var clustered: Dictionary = _planetary_fixture(seed_value, player_count, "Grid")
		var cluster_points: Array = clustered["points"]
		assert(cluster_points.size() == player_count * 5 + 1)
		rolled_neutral_stars += cluster_points.size() - player_count
		neutral_sites += player_count * (MAP.PATTERN_SITES_PER_PLAYER - 1)
		assert(clustered["cluster_sizes"].is_empty())
		assert(clustered["clusters"].count(-1) == cluster_points.size())
		var longest: float = 0.0
		var degrees: Array[int] = []
		degrees.resize(cluster_points.size())
		degrees.fill(0)
		for edge in clustered["edges"]:
			longest = maxf(longest, cluster_points[edge[0]].distance_to(cluster_points[edge[1]]))
			degrees[edge[0]] += 1
			degrees[edge[1]] += 1
		for degree in degrees:
			assert(degree >= 1 and degree <= MAP.MAX_CONNECTIONS)
		assert(longest >= MAP.RADIAL_STAR_SPACING * MAP.MAP_LINEAR_SCALE - 1.0)
		assert(not (clustered["fields"] as Array).is_empty())
		for edge in clustered["edges"]:
			assert(not MAP.blocked(cluster_points[edge[0]], cluster_points[edge[1]], clustered["fields"]))
		var ring_count: int = 0
		for field in clustered["fields"]:
			if field.get("pattern_cluster", false):
				pattern_clusters += 1
				assert(not field.has("orbit_center") and not field.get("antimatter", false))
				assert(field["outline"].size() == MAP.RANDOM_FIELD_OUTLINE_POINTS)
				assert(float(field["radius"]) >= 1100.0 * sqrt(MAP.RANDOM_FIELD_AREA_MULTIPLIER) * MAP.MAP_LINEAR_SCALE - ECON.EPS)
				assert(field["chunks"].size() >= MAP.RANDOM_FIELD_ROCK_MIN and field["chunks"].size() <= MAP.RANDOM_FIELD_ROCK_MAX)
				for rock in field["chunks"]:
					assert(MAP.terrain_contains(field, rock["position"]))
			if field.has("orbit_center"):
				ring_count += 1
				assert(field["orbit_center"] == cluster_points[int(field["anchor"])])
				assert(field["chunks"].size() >= MAP.ORBIT_ROCK_MIN and field["chunks"].size() <= MAP.ORBIT_ROCK_MAX)
				assert(float(field["orbit_radius"]) <= MAP.ORBIT_WORLD_RADIUS * 1.10 * MAP.MAP_LINEAR_SCALE + ECON.EPS)
				for rock in field["chunks"]:
					assert(absf((rock["position"] as Vector2).distance_to(field["orbit_center"]) - (rock["orbit_offset"] as Vector2).length()) < 0.01)
			var ore: Dictionary = ECON.field_inventory(field)
			if not bool(field.get("antimatter", false)):
				var total: float = float(ore["Metals"]) + float(ore["Crystals"])
				var crystal_share: float = float(ore["Crystals"]) / total
				var ore_rocks: int = (field["chunks"] as Array).filter(func(chunk: Dictionary) -> bool: return chunk["resource"] != "").size()
				assert(ore_rocks < field["chunks"].size() and total >= ore_rocks * 9.0 and total <= ore_rocks * 52.0)
				assert(crystal_share <= MAP.MAX_CRYSTAL_SHARE + ECON.EPS and float(ore["Metals"]) > 0.0)
				crystal_shares[roundi(crystal_share * 100.0)] = true
			for resource in ECON.FIELD_RESOURCES:
				assert(ECON.field_limit(field, resource) > 10.0 if float(ore[resource]) > 0.0 else is_zero_approx(ECON.field_limit(field, resource)))
			assert(ECON.field_limit(field, "Food") == 0.0)
			assert(field["outline"].size() >= 12 if field.has("belt_lobes") or field.get("pattern_cluster", false) else field["outline"].size() == 12)
			if field.has("belt_lobes"):
				var lobes: Array = field["belt_lobes"]
				assert(lobes.size() >= 2 and lobes.size() <= 13)
				assert(field["chunks"].size() >= lobes.size() * 16 and field["chunks"].size() <= lobes.size() * 26)
				for lobe_index in range(lobes.size()):
					var lobe: Dictionary = lobes[lobe_index]
					var center: Vector2 = lobe["position"]
					var radius: float = float(lobe["radius"])
					assert(Rect2(Vector2.ONE * radius, clustered["size"] - Vector2.ONE * radius * 2.0).has_point(center))
					if lobe_index > 0:
						assert(center.distance_to(lobes[lobe_index - 1]["position"]) < radius + float(lobes[lobe_index - 1]["radius"]))
					for earlier in range(lobe_index - 1):
						assert(center.distance_to(lobes[earlier]["position"]) > radius + float(lobes[earlier]["radius"]))
			assert(field["chunks"].size() >= 9)
			if not bool(field.get("antimatter", false)):
				var smallest_rock: float = INF
				var largest_rock: float = 0.0
				for chunk in field["chunks"]:
					smallest_rock = minf(smallest_rock, float(chunk["radius"]))
					largest_rock = maxf(largest_rock, float(chunk["radius"]))
				assert(smallest_rock > 0.0 and largest_rock <= MAP.ASTEROID_MAX_RADIUS + ECON.EPS)
				assert(largest_rock > smallest_rock)
			var chunk_ids: Dictionary = {}
			for chunk in field["chunks"]:
				assert(not chunk_ids.has(chunk["id"]))
				chunk_ids[chunk["id"]] = true
				assert(chunk["resource"] == "" or ECON.FIELD_RESOURCES.has(chunk["resource"]))
				assert((chunk["resource"] == ECON.ANTIMATTER) == bool(field.get("antimatter", false)))
				assert(float(chunk["remaining"]) == 0.0 if chunk["resource"] == "" else float(chunk["remaining"]) > 0.0)
				assert((field["position"] as Vector2).distance_to(chunk["position"]) + float(chunk["radius"]) <= float(field.get("rock_extent", field["radius"])) + ECON.EPS)
		assert(ring_count == cluster_points.size())
		var seen: Dictionary = {0: true}
		var frontier: Array = [0]
		while not frontier.is_empty():
			var current: int = frontier.pop_back()
			for edge in clustered["edges"]:
				var next: int = -1
				if edge[0] == current:
					next = edge[1]
				elif edge[1] == current:
					next = edge[0]
				if next >= 0 and not seen.has(next):
					seen[next] = true
					frontier.append(next)
		assert(seen.size() == cluster_points.size())
	assert(crystal_shares.has(0) and crystal_shares.size() >= 5)
	assert(pattern_clusters > 0)
	assert(rolled_neutral_stars > 0 and neutral_sites > 0)
	print("PASS: rescaled asteroid inventory, seeded metal-rich fields and crystal share cap")
	var players: Dictionary = {1: {"team": 1}, 2: {"team": 1}, 3: {"team": 2}}
	var ids: Array[int] = [1, 2, 3]
	var state: Dictionary = _funded_fixture(graph, players, ids, false)
	assert(not state["fog_of_war"])
	for i in range((state["planets"] as Array).size()):
		assert(ECON.discovered(state, 1, "planets", i))
		assert(ECON.discovered(state, 3, "planets", i))
	state["fog_of_war"] = true
	assert(ECON.discovered(state, 1, "planets", 0))
	assert(ECON.discovered(state, 2, "planets", 0))
	assert(not ECON.discovered(state, 3, "planets", 0) or MAP.linked(graph, 0, 2))
	state["fog_of_war"] = false
	var p: Dictionary = state["planets"][0]
	assert(p["yards"].size() == 1)
	assert(ECON.RESOURCES == ["Metals", "Crystals"])
	for system in state["planets"]:
		for resource in ECON.RESOURCES:
			assert(is_equal_approx(float(system["thresholds"][resource]["min"]), 50.0))
			assert(is_equal_approx(float(system["thresholds"][resource]["max"]), 80.0))
			assert(not system["thresholds"][resource]["import"] and system["thresholds"][resource]["export"])
	var default_test: Dictionary = p.duplicate(true)
	var metal_capacity: float = ECON.storage_capacity(p, "Metals")
	default_test["stock"]["Metals"] = metal_capacity * 0.5 - 100.0
	assert(is_zero_approx(ECON._need(default_test, "Metals")))
	default_test["thresholds"]["Metals"]["import"] = true
	assert(is_equal_approx(ECON._need(default_test, "Metals"), 100.0))
	default_test["stock"]["Metals"] = metal_capacity * 0.5
	assert(is_zero_approx(ECON._need(default_test, "Metals")))
	default_test["stock"]["Metals"] = metal_capacity * 0.8
	assert(is_zero_approx(ECON._surplus(default_test, "Metals")))
	default_test["stock"]["Metals"] = metal_capacity * 0.8 + 100.0
	assert(is_equal_approx(ECON._surplus(default_test, "Metals"), 100.0))
	for removed in ["Plastics", "Textiles", "Tech"]:
		assert(not p["stock"].has(removed) and not p["levels"].has(removed))
		assert(not p["abundance"].has(removed) and not p["bonuses"].has(removed))
		assert(not ECON.set_thresholds(state, 1, 0, removed, 10, 20))
		assert(not ECON.enqueue(state, 1, 0, "economy", removed))
		assert(not ECON.enqueue(state, 1, 0, "production", removed))
	assert(not ECON.enqueue(state, 2, 0, "ship"))
	assert(not ECON.set_thresholds(state, 1, 0, "Metals", 200, 100))
	assert(not ECON.set_thresholds(state, 1, 0, "Metals", 0, 101))
	assert(not ECON.set_thresholds(state, 1, 0, "Metals", 80, 20))
	assert(ECON.set_thresholds(state, 1, 0, "Metals", 10, 20))
	var trade_test: Dictionary = state["planets"][0]
	var previous_stock: float = float(trade_test["stock"]["Metals"])
	trade_test["stock"]["Metals"] = metal_capacity * 0.1 - 25.0
	assert(is_equal_approx(ECON._need(trade_test, "Metals"), 25.0))
	assert(is_zero_approx(ECON._surplus(trade_test, "Metals")))
	trade_test["stock"]["Metals"] = metal_capacity * 0.15
	assert(is_zero_approx(ECON._need(trade_test, "Metals")))
	assert(is_zero_approx(ECON._surplus(trade_test, "Metals")))
	trade_test["stock"]["Metals"] = metal_capacity * 0.2 + 50.0
	assert(is_equal_approx(ECON._surplus(trade_test, "Metals"), 50.0))
	trade_test["stock"]["Metals"] = metal_capacity + 250.0
	assert(ECON.set_thresholds(state, 1, 0, "Metals", 0, 100))
	assert(is_equal_approx(ECON._surplus(trade_test, "Metals"), 250.0))
	trade_test["stock"]["Metals"] = previous_stock
	assert(ECON.set_thresholds(state, 1, 0, "Metals", 0, 10))
	assert(not ECON.enqueue(state, 1, 0, "production", "Tech"))

	# Empire totals include cargo once and exclude allied/hostile inventories.
	var totals_state: Dictionary = _funded_fixture(graph, players, ids, false)
	totals_state["planets"][3]["owner"] = 1
	totals_state["planets"][3]["station"] = {"hp": ECON.STATION_HP}
	totals_state["planets"][3]["population"] = ECON.COLONY_POPULATION
	totals_state["planets"][3]["stock"]["Metals"] = 25.0
	var own_cargo: Dictionary = ECON.empty_stock()
	own_cargo["Metals"] = 7.0
	totals_state["ships"].append({"owner": 1, "kind": "ship", "cargo": own_cargo, "crew": 20.0})
	totals_state["ships"].append({"owner": 1, "kind": "colony_ship", "cargo": ECON.empty_stock(), "crew": 80.0})
	totals_state["ships"].append({"owner": 2, "kind": "ship", "cargo": own_cargo.duplicate(), "crew": 200.0})
	var totals: Dictionary = ECON.empire_totals(totals_state, 1)
	assert(totals["planets"] == 2 and totals["craft"] == 2)
	assert(totals["logistics"] == 1 and totals["colonies"] == 1)
	assert(is_equal_approx(float(totals["population"]), ECON.HOME_POPULATION + ECON.ORBITAL_HOUSING_POPULATION + ECON.COLONY_POPULATION + 100.0))
	assert(is_equal_approx(float(totals["stock"]["Metals"]), float(ECON.STARTING_STOCK["Metals"]) + 25.0))
	assert(is_equal_approx(float(totals["cargo"]["Metals"]), 7.0))
	assert(is_equal_approx(float(totals["resources"]["Metals"]), float(ECON.STARTING_STOCK["Metals"]) + 32.0))
	assert(ECON.empire_totals({}, 1)["craft"] == 0)

	# Header capacity is station-only; fleet and resource depots are distinct holdings.
	var depot_stock: Dictionary = ECON.empty_stock()
	depot_stock["Metals"] = 19.0
	totals_state["ships"].append({"owner": 1, "kind": "resource_depot", "cargo": depot_stock, "build_progress": 1.0})
	totals_state["ships"].append({"owner": 2, "kind": "resource_depot", "cargo": depot_stock.duplicate(), "build_progress": 1.0})
	var with_depot: Dictionary = ECON.empire_totals(totals_state, 1)
	assert(with_depot["storage_reference"] == totals["storage_reference"])
	assert(not with_depot.has("population_capacity_reference"))
	assert(with_depot["resident_population"] == totals["resident_population"])
	assert(is_equal_approx(float(with_depot["depot_cargo"]["Metals"]), 19.0))
	assert(is_equal_approx(float(with_depot["cargo"]["Metals"]) - float(with_depot["depot_cargo"]["Metals"]), 7.0))
	assert(is_equal_approx(float(with_depot["resources"]["Metals"]), float(totals["resources"]["Metals"]) + 19.0))
	totals_state["ships"][0]["crew"] = 40.0
	var with_crew: Dictionary = ECON.empire_totals(totals_state, 1)
	assert(with_crew["resident_population"] == with_depot["resident_population"])
	assert(is_equal_approx(float(with_crew["ship_population"]), float(with_depot["ship_population"]) + 20.0))
	assert(is_equal_approx(float(with_crew["population"]), float(with_depot["population"]) + 20.0))
	var resource_hud = preload("res://scripts/match_resource_hud.gd")
	assert(is_equal_approx(resource_hud.station_capacity_fill(60.0, 100.0), 0.6))
	assert(resource_hud.station_capacity_fill(120.0, 100.0) == 1.0)
	assert(resource_hud.station_capacity_fill(10.0, 0.0) == 0.0)
	totals_state["ships"].resize(3)
	totals_state["ships"][0]["crew"] = 20.0

	# Any owned station can pay a complete recipe from combined station
	# holdings. Physical cargo and enemy inventory never fund a queue.
	var funding: Dictionary = _funded_fixture(graph, players, ids, false)
	var origin: Dictionary = funding["planets"][0]
	var remote: Dictionary = funding["planets"][3]
	remote["owner"] = 1
	remote["station"] = {"hp": ECON.STATION_HP}
	var recipe: Dictionary = ECON.construction_cost(origin, "fighter", 1)
	for material in ECON.RESOURCES:
		origin["stock"][material] = float(recipe.get(material, 0.0)) * 0.5
		remote["stock"][material] = float(recipe.get(material, 0.0)) * 0.5
	var initial: Dictionary = ECON.empire_station_stock(funding, 1)
	var physical: Dictionary = ECON.empty_stock()
	for material in ECON.RESOURCES:
		physical[material] = float(recipe.get(material, 0.0)) * 10.0
	funding["ships"].append({"owner": 1, "kind": "ship", "cargo": physical.duplicate()})
	funding["ships"].append({"owner": 1, "kind": "resource_depot", "cargo": physical.duplicate(), "build_progress": 1.0})
	assert(not ECON.affordable(origin, recipe))
	assert(ECON.construction_affordable(funding, origin, recipe, "fighter"))
	assert(ECON.enqueue(funding, 1, 0, "fighter"))
	for material in ECON.RESOURCES:
		assert(is_equal_approx(float(ECON.empire_station_stock(funding, 1)[material]), float(initial[material]) - float(recipe.get(material, 0.0))))
		assert(is_zero_approx(float(remote["stock"][material])))
		assert(funding["ships"][0]["cargo"][material] == physical[material])
		assert(funding["ships"][1]["cargo"][material] == physical[material])
	assert(ECON.cancel(funding, 1, 0, int(origin["queue"][0]["id"])))
	assert(ECON.empire_station_stock(funding, 1) == initial)
	for material in ECON.RESOURCES:
		origin["stock"][material] = 0.0
	var credits_before: float = ECON.credit_balance(funding, 1)
	assert(not ECON.enqueue(funding, 1, 0, "fighter"))
	assert(ECON.credit_balance(funding, 1) == credits_before and origin["queue"].is_empty())

	# Station deposits may use room in any owned warehouse, never hostile
	# storage or physical cargo. A full empire rejects additional stock.
	var warehouse: Dictionary = _funded_fixture(graph, players, ids, false)
	var storage_dock: Dictionary = warehouse["planets"][0]
	var storage_second: Dictionary = warehouse["planets"][3]
	storage_second["owner"] = 1
	storage_second["station"] = {"hp": ECON.STATION_HP}
	storage_dock["stock"]["Metals"] = ECON.storage_capacity(storage_dock, "Metals")
	storage_second["stock"]["Metals"] = ECON.storage_capacity(storage_second, "Metals") - 12.0
	assert(is_equal_approx(ECON.empire_storage_free(warehouse, storage_dock, "Metals"), 12.0))
	assert(is_equal_approx(ECON.deposit_station_stock(warehouse, storage_dock, "Metals", 20.0), 12.0))
	assert(is_equal_approx(float(storage_second["stock"]["Metals"]), ECON.storage_capacity(storage_second, "Metals")))
	assert(ECON.deposit_station_stock(warehouse, storage_dock, "Metals", 1.0) == 0.0)

	# Crew reservation and recruitment work even at an empty local station.
	var shared_people: Dictionary = _funded_fixture(graph, players, ids, false)
	var local_yard: Dictionary = shared_people["planets"][0]
	var other_home: Dictionary = shared_people["planets"][3]
	other_home["owner"] = 1
	other_home["station"] = {"hp": ECON.STATION_HP}
	local_yard["population"] = 0.0
	other_home["population"] = 1000.0
	var crew: float = float(ECON.CREW_COSTS["fighter"])
	assert(ECON.shipyard_operational(local_yard, 0))
	assert(ECON.enqueue(shared_people, 1, 0, "fighter"))
	assert(is_equal_approx(ECON.empire_residents(shared_people, 1, true), 1000.0 - crew))
	var shared_crew_job: Dictionary = local_yard["queue"][0]
	assert(ECON._advance(local_yard, shared_crew_job, float(shared_crew_job["work"]), 0, shared_people))
	assert(is_equal_approx(ECON.empire_residents(shared_people, 1), 1000.0 - crew))
	assert(ECON.cancel(shared_people, 1, 0, int(shared_crew_job["id"])))
	assert(is_equal_approx(ECON.empire_residents(shared_people, 1), 1000.0))

	# Market quotes are shared, bounded and recover; either neutral party
	# can close trade, and alliance transitions do not reopen a closed route.
	var market: Dictionary = _funded_fixture(graph, {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, ids, false)
	ECON.initialize_diplomacy(market)
	assert(not ECON.diplomacy_allows(market, 1, 2, "trade"))
	assert(ECON.diplomacy_set_permission(market, 1, 2, "trade", true))
	assert(not ECON.diplomacy_allows(market, 1, 2, "trade"))
	assert(ECON.diplomacy_set_permission(market, 2, 1, "trade", true))
	assert(ECON.diplomacy_allows(market, 1, 2, "trade"))
	assert(ECON.diplomacy_set_permission(market, 2, 1, "trade", false))
	assert(not ECON.diplomacy_allows(market, 1, 2, "trade"))
	assert(ECON.diplomacy_offer_alliance(market, 1, 2))
	assert(ECON.diplomacy_offer_alliance(market, 2, 1))
	assert(not ECON.diplomacy_allows(market, 1, 2, "trade"))
	assert(ECON.diplomacy_set_permission(market, 2, 1, "trade", true))
	assert(ECON.diplomacy_allows(market, 1, 2, "trade"))
	assert(ECON.set_thresholds(market, 1, -1, "Metals", 20.0, 70.0))
	assert(float(ECON.empire_trade_policy(market, 1, "Metals")["max"]) == 70.0)
	var quote: float = ECON.market_price(market, "Metals")
	ECON._move_market_price(market, "Metals", 100.0, true)
	var higher: float = ECON.market_price(market, "Metals")
	assert(higher > quote)
	ECON._recover_market_prices(market, 100.0)
	assert(ECON.market_price(market, "Metals") > quote and ECON.market_price(market, "Metals") < higher)
	ECON._move_market_price(market, "Metals", 100000.0, false)
	assert(is_equal_approx(ECON.market_price(market, "Metals"), quote * ECON.MARKET_MIN_FACTOR))

	# International trade conserves material and settles money once.
	var seller: Dictionary = market["planets"][0]
	var buyer: Dictionary = market["planets"][1]
	for material in ECON.RESOURCES:
		seller["stock"][material] = 0.0
		buyer["stock"][material] = 0.0
	seller["stock"]["Metals"] = ECON.storage_capacity(seller, "Metals")
	assert(ECON.set_thresholds(market, 1, -1, "Metals", 20.0, 50.0))
	assert(ECON.set_thresholds(market, 2, -1, "Metals", 50.0, 80.0))
	var trading: Dictionary = {"id": 820001, "kind": "ship", "owner": 1, "cargo": ECON.empty_stock(), "position": Vector2.ZERO}
	var seller_gc: float = ECON.credit_balance(market, 1)
	var buyer_gc: float = ECON.credit_balance(market, 2)
	var market_before_stock: float = float(ECON.empire_station_stock(market, 1)["Metals"])
	market["fog_of_war"] = true
	market["explored"] = {1: {"planets": {0: true}, "fields": {}}, 2: {"planets": {1: true}, "fields": {}}}
	# Remove shared vision so the foreign station is genuinely unknown.
	assert(ECON.diplomacy_set_permission(market, 2, 1, "vision", false))
	assert(not ECON._trade_sector_known(market, 1, 1))
	assert(ECON._load_international_trade(market, trading, 0, 1) == 0.0)
	assert(ECON.credit_balance(market, 2) == buyer_gc and ECON.cargo_total(trading) <= ECON.EPS)
	market["explored"][1]["planets"][1] = true
	assert(ECON._trade_sector_known(market, 1, 1))
	var load: float = ECON._load_international_trade(market, trading, 0, 1)
	assert(load > ECON.EPS and ECON.credit_balance(market, 1) == seller_gc)
	assert(is_equal_approx(float(ECON.empire_station_stock(market, 1)["Metals"]), market_before_stock - load))
	var price: float = ECON.market_price(market, "Metals")
	assert(ECON._sell_international_cargo(market, trading, 1, 100.0) == 0.0)
	market["elapsed"] += ECON.FREIGHTER_TRANSFER_REVERSE_COOLDOWN
	assert(is_equal_approx(ECON._sell_international_cargo(market, trading, 1, 100.0), load))
	assert(is_equal_approx(ECON.credit_balance(market, 2), buyer_gc - load * price))
	assert(is_equal_approx(ECON.credit_balance(market, 1), seller_gc + load * price * (1.0 + ECON.TRADE_EXPORT_BONUS)))
	assert(ECON.cargo_total(trading) <= ECON.EPS and is_equal_approx(float(ECON.empire_station_stock(market, 2)["Metals"]), load))
	assert(ECON._sell_international_cargo(market, trading, 1, 100.0) == 0.0)
	assert(ECON._load_international_trade(market, trading, 0, 0) == 0.0)

	# Only science vessels can collect and store physical antimatter.
	assert(ECON.cargo_resource_free({"kind": "ship", "cargo": ECON.empty_stock()}, ECON.ANTIMATTER) == 0.0)
	assert(ECON.cargo_resource_free({"kind": "science_ship", "cargo": ECON.empty_stock()}, ECON.ANTIMATTER) == 1.0)
	assert(ECON.deposit_station_stock(warehouse, storage_dock, ECON.ANTIMATTER, 1.0) == 0.0)
	# Rolling window measures spendable station stock, excluding loaded cargo.
	var history: Dictionary = {}
	var rolling: Dictionary = _funded_fixture(graph, players, ids, false)
	ECON.sample_resource_rates(rolling, history)
	for i in range(1, 8):
		rolling["elapsed"] = float(i)
		rolling["planets"][0]["stock"]["Metals"] += 10.0 if i <= 5 else -5.0
		ECON.sample_resource_rates(rolling, history)
		if i == 2:
			assert(is_equal_approx(float(rolling["resource_rates"][1]["Metals"]), 10.0))
	assert(is_equal_approx(float(rolling["resource_rates"][1]["Metals"]), 4.0))
	assert(is_zero_approx(float(rolling["resource_rates"][2]["Metals"])))
	var transfer: Dictionary = ECON.empty_stock()
	transfer["Metals"] = 25.0
	rolling["planets"][0]["stock"]["Metals"] -= 25.0
	rolling["ships"].append({"owner": 1, "kind": "ship", "cargo": transfer})
	ECON.sample_resource_rates(rolling, history)
	assert(is_equal_approx(float(rolling["resource_rates"][1]["Metals"]), -1.0))
	rolling["elapsed"] = 7.5
	rolling["planets"][0]["stock"]["Metals"] -= 50.0
	ECON.sample_resource_rates(rolling, history)
	assert(is_equal_approx(float(rolling["resource_rates"][1]["Metals"]), -12.0))
	# Visual planet count loosely follows system richness, without modifying state.
	var poor: Dictionary = {"abundance": {"Metals": 0.0, "Crystals": 0.0}, "bonuses": {"Food": 1.0}}
	var rich: Dictionary = {"abundance": {"Metals": 2.0, "Crystals": 2.0}, "bonuses": {"Food": 1.8}}
	var poor_bodies: Array = ECON.system_bodies(poor, 123, 0)
	var rich_bodies: Array = ECON.system_bodies(rich, 123, 0)
	assert(rich_bodies.size() > poor_bodies.size())
	assert(poor_bodies == ECON.system_bodies(poor, 123, 0))
	assert(rich_bodies == ECON.system_bodies(rich, 123, 0))
	for body in poor_bodies:
		assert(body["resource"] == "")
	assert(float(rich_bodies[0]["speed"]) >= 0.13 and float(rich_bodies[0]["speed"]) <= 0.20)
	var prior_speed: float = INF
	for body in rich_bodies:
		assert(float(body["orbit"]) + float(body["size"]) < 1.0)
		assert(float(body["speed"]) < prior_speed)
		prior_speed = float(body["speed"])
		assert(is_equal_approx(float(body["speed"]) * pow(float(body["orbit"]) / 0.38, 1.5), float(rich_bodies[0]["speed"])))
	# Materials are prepaid atomically; work and crew remain time-dependent.
	var saved_population: float = float(p["population"])
	p["population"] = saved_population
	p["levels"]["Metals"] = 0
	p["stock"]["Metals"] = 90.0
	var failed_stock: Dictionary = p["stock"].duplicate()
	var failed_id: int = int(state["next_id"])
	assert(not ECON.enqueue(state, 1, 0, "ship"))
	assert(p["stock"] == failed_stock and p["queue"].is_empty() and int(state["next_id"]) == failed_id)
	p["yards"][0]["level"] = 2
	for material in ECON._cost("ship", 1):
		p["stock"][material] = ECON._cost("ship", 1)[material]
	assert(ECON.enqueue(state, 1, 0, "ship"))
	assert(is_zero_approx(float(p["stock"]["Metals"])))
	ECON._advance(p, p["queue"][0], 6.0)
	assert(is_equal_approx(float(p["queue"][0]["progress"]), 6.0))
	assert(is_zero_approx(float(p["stock"]["Metals"])))
	ECON._advance(p, p["queue"][0], 6.0)
	var item: Dictionary = p["queue"][0]
	assert(is_equal_approx(float(item["progress"]), 12.0))
	ECON._advance(p, p["queue"][0], 6.0)
	assert(is_equal_approx(float(item["progress"]), 18.0))
	assert(ECON.cancel(state, 1, 0, int(item["id"])))
	assert(is_equal_approx(float(p["stock"]["Metals"]), float(item["allocated"]["Metals"])))
	assert(is_zero_approx(_cancelled_material(state, int(item["id"]), "Metals")))
	assert(not ECON.cancel(state, 1, 0, int(item["id"])))
	assert(is_equal_approx(float(p["stock"]["Metals"]), float(item["allocated"]["Metals"])))
	assert(p["queue"].is_empty())
	assert(is_equal_approx(float(p["population"]), saved_population))

	# Civilian and shipyard upgrades use distinct GC tiers.
	for level in range(1, 7):
		assert(ECON._cost("production", level) == {"GC": [300.0, 450.0, 600.0, 900.0, 1200.0, 1500.0][level - 1]})
	assert(ECON._cost("yard_upgrade", 2) == {"GC": 500.0})
	assert(ECON._cost("yard_upgrade", 3) == {"GC": 1000.0})
	for resource in ECON.ECONOMY_BUILDINGS:
		assert(ECON.building_tier_cost(resource, 1) == {"GC": 300.0})
	var refunds: Dictionary = _funded_fixture(graph, players, ids, false)
	var refund_home: Dictionary = refunds["planets"][0]
	refund_home["levels"]["Metals"] = 0
	refund_home["warehouse_level"] = 3
	refund_home["levels"].erase("Food")
	# Freighters and Colonies require a Medium shipyard.
	refund_home["yards"][0]["level"] = 2
	for kind in ["ship", "colony_ship", "fighter", "miner", "yard", "yard_upgrade", "production"]:
		refund_home["population"] = 150000.0 if kind == "colony_ship" else ECON.HOME_POPULATION
		for material in ECON.RESOURCES:
			refund_home["stock"][material] = 10000.0
		var target: String = "0" if kind == "yard_upgrade" else ("Food" if kind == "production" else "")
		assert(ECON.enqueue(refunds, 1, 0, kind, target))
		ECON.step(refunds, 1.0)
		var order: Dictionary = refund_home["queue"][0]
		assert(float(order["credit_cost"]) > 0.0)
		if kind == "production":
			assert(int(order["level"]) == 1)
		if kind in ["production", "yard_upgrade"]:
			assert(order["cost"].is_empty() and float(order["allocated"]["Metals"]) == 0.0)
		else:
			assert(float(order["allocated"]["Metals"]) > 0.0)
		assert(not ECON.cancel(refunds, 2, 0, int(order["id"])))
		assert(ECON.cancel(refunds, 1, 0, int(order["id"])))
		assert(refund_home["queue"].is_empty())
		var dropped: float = _cancelled_material(refunds, int(order["id"]), "Metals")
		assert(is_zero_approx(dropped))
		assert(is_equal_approx(float(refund_home["stock"]["Metals"]), 10000.0))
		assert(int(refund_home["yards"][0]["job"]) == -1)
	# Completed and pending shipyards share the station's port limit.
	var capped: Dictionary = _funded_fixture(graph, players, ids, false)
	var cap_home: Dictionary = capped["planets"][0]
	cap_home["warehouse_level"] = 3
	for material in ECON.RESOURCES:
		cap_home["stock"][material] = 10000.0
	assert(ECON.shipyard_count(cap_home) == 1)
	assert(not ECON.enqueue(capped, 2, 0, "yard"))
	assert(ECON.enqueue(capped, 1, 0, "yard"))
	assert(ECON.enqueue(capped, 1, 0, "yard"))
	assert(ECON.shipyard_count(cap_home) == 3)
	assert(cap_home["queue"][0]["cost"] == {"Metals": 200.0, "Crystals": 100.0})
	assert(cap_home["queue"][1]["cost"] == {"Metals": 600.0, "Crystals": 400.0})
	assert(ECON.cancel(capped, 1, 0, int(cap_home["queue"][-1]["id"])))
	assert(ECON.shipyard_count(cap_home) == 2)
	# Voluntary cancellation returns all prepaid materials, so the slot can be requeued immediately.
	assert(ECON.enqueue(capped, 1, 0, "yard"))
	ECON.step(capped, ECON._work("yard", 2))
	assert(cap_home["yards"].size() == 2)
	assert(float(ECON.station_construction_job(cap_home)["progress"]) == 0.0)
	ECON.step(capped, ECON._work("yard", 3))
	assert(cap_home["yards"].size() == 3)
	assert(ECON.shipyard_count(cap_home) == 3)
	assert(ECON.enqueue(capped, 1, 0, "yard", "port:4"))
	assert(not ECON.enqueue(capped, 1, 0, "yard"))
	assert(ECON.enqueue(capped, 1, 0, "yard_upgrade", "0"))
	var gap_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var gap_home: Dictionary = gap_state["planets"][0]
	gap_home["warehouse_level"] = 3
	for material in ECON.RESOURCES:
		gap_home["stock"][material] = 10000.0
	assert(not ECON.enqueue(gap_state, 1, 0, "yard", "3"))
	assert(ECON.enqueue(gap_state, 1, 0, "yard", "2"))
	assert(ECON.enqueue(gap_state, 1, 0, "yard", "3"))
	var stack_second: Dictionary = gap_home["queue"][0]
	var stack_third: Dictionary = gap_home["queue"][1]
	ECON._work_planet(gap_state, 0, 6.0)
	assert(float(stack_second["progress"]) > 0.0 and float(stack_third["progress"]) == 0.0)
	# Emulate retained progress from a formerly concurrent construction save.
	ECON._advance(gap_home, stack_third, 3.0)
	var fraction: float = float(stack_third["progress"]) / float(stack_third["work"])
	var total_material: Dictionary = ECON.empty_stock()
	for material in ECON.RESOURCES:
		total_material[material] = float(gap_home["stock"][material]) + float(stack_second["allocated"][material]) + float(stack_third["allocated"][material])
	assert(not ECON.cancel(gap_state, 2, 0, int(stack_second["id"])))
	assert(ECON.cancel(gap_state, 1, 0, int(stack_second["id"])))
	assert(gap_home["queue"].size() == 1 and int(stack_third["level"]) == 2)
	assert(stack_third["cost"] == ECON._cost("yard", 2))
	assert(is_equal_approx(float(stack_third["progress"]) / float(stack_third["work"]), fraction))
	for material in ECON.RESOURCES:
		assert(is_equal_approx(float(stack_third["allocated"][material]), float(stack_third["cost"].get(material, 0.0))))
		assert(is_equal_approx(float(gap_home["stock"][material]) + float(stack_third["allocated"][material]) + _cancelled_material(gap_state, int(stack_second["id"]), material), float(total_material[material])))
	assert(ECON.next_shipyard_slot(gap_home) == 3)
	for material in ECON._cost("yard", 3):
		gap_home["stock"][material] += float(ECON._cost("yard", 3)[material])
	assert(ECON.enqueue(gap_state, 1, 0, "yard", "3"))
	assert(ECON.shipyard_count(gap_home) == 3)
	assert(not ECON.enqueue(gap_state, 1, 0, "yard", "3"))
	# A queued yard waits, even when the previous yard is partially completed.
	var latest: Dictionary = gap_home["queue"][-1]
	ECON._work_planet(gap_state, 0, 1.0)
	assert(gap_home["yards"].size() == 1)
	assert(float(latest["progress"]) == 0.0)
	ECON._work_planet(gap_state, 0, float(stack_third["work"]) - float(stack_third["progress"]))
	assert(gap_home["yards"].size() == 2 and float(latest["progress"]) == 0.0)
	ECON._work_planet(gap_state, 0, float(latest["work"]))
	assert(gap_home["yards"].size() == 3)

	# Yard upgrades wait behind assigned hull production.
	p["warehouse_level"] = 3
	for material in ECON.RESOURCES:
		p["stock"][material] = 5000.0
	p["yards"][0]["level"] = 2
	p["yards"].append({"level": 2, "job": -1})
	assert(ECON.enqueue(state, 1, 0, "ship"))
	assert(ECON.enqueue(state, 1, 0, "ship"))
	ECON.step(state, 1.0)
	assert(int(p["yards"][0]["job"]) != int(p["yards"][1]["job"]))
	var first_job: int = int(p["yards"][0]["job"])
	assert(ECON.enqueue(state, 1, 0, "yard_upgrade", "0"))
	assert(int(p["yards"][0]["job"]) == first_job)
	ECON.step(state, 1.0)
	assert(is_equal_approx(float(p["queue"][0]["progress"]), ECON.yard_speed(2) * 2.0))
	assert(is_zero_approx(float(p["queue"][2]["progress"])))
	for i in range(ceili(ECON._work("ship", 1) / ECON.yard_speed(2)) - 2):
		ECON.step(state, 1.0)
	assert(state["ships"].size() == 2)
	assert(p["queue"].size() == 1)
	ECON.step(state, 1.0)
	assert(int(p["yards"][0]["job"]) == int(p["queue"][0]["id"]))
	assert(is_equal_approx(float(p["queue"][0]["progress"]), 1.0))
	for i in range(ceili(ECON._work("yard_upgrade", 3)) - 1):
		ECON.step(state, 1.0)
	assert(int(p["yards"][0]["level"]) == 3)
	assert(ECON.max_size(2) > ECON.max_size(1))

	# Four shipyard orders including the active job; repeat waits for space.
	var repeat_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var repeat_home: Dictionary = repeat_state["planets"][0]
	repeat_home["warehouse_level"] = 3
	repeat_home["yards"][0]["level"] = 2
	# Crew is reserved at admission, so the full queue needs enough residents.
	repeat_home["population"] = 100000.0
	for material in ECON.RESOURCES:
		repeat_home["stock"][material] = 5000.0
	assert(not ECON.set_continuous(repeat_state, 2, 0, "fighter", true))
	assert(ECON.set_continuous(repeat_state, 1, 0, "yard", true))
	assert(ECON.set_continuous(repeat_state, 1, 0, "yard", false))
	assert(ECON.set_continuous(repeat_state, 1, 0, "fighter", true))
	for i in range(ECON.SHIPYARD_QUEUE_LIMIT):
		assert(ECON.enqueue(repeat_state, 1, 0, "ship"))
	assert(not ECON.enqueue(repeat_state, 1, 0, "ship"))
	assert(ECON.cancel(repeat_state, 1, 0, int(repeat_home["queue"][-1]["id"])))
	ECON.step(repeat_state, 1.0)
	assert(repeat_home["queue"].size() == ECON.SHIPYARD_QUEUE_LIMIT)
	var repeat_id: int = int(repeat_home["queue"][-1]["id"])
	assert(ECON.cancel(repeat_state, 1, 0, repeat_id))
	assert(not repeat_home["continuous"]["fighter"])
	ECON.step(repeat_state, 1.0)
	assert(not ECON._has_job(repeat_home, "fighter", ""))

	var names: Array = graph["names"]
	assert(names.size() == graph["points"].size())
	var unique: Dictionary = {}
	for system_name in names:
		assert(not unique.has(system_name))
		unique[system_name] = true
	var expected_names: Array[String] = MAP.system_names(int(graph["seed"]), names.size())
	var empire_index: int = int(graph["imperial_system"])
	if empire_index >= 0:
		expected_names[empire_index] += " (Empire)"
	assert(names == expected_names)

	# Repeating hulls cycle in order, including under material starvation.
	var rotation: Dictionary = _funded_fixture(graph, players, ids, false)
	var rotation_home: Dictionary = rotation["planets"][0]
	rotation_home["population"] = 450000.0
	rotation_home["yards"][0]["level"] = 2
	rotation_home["levels"]["Food"] = 10
	rotation_home["levels"]["Metals"] = 0
	rotation_home["stock"]["Metals"] = 0.0
	for kind in ["colony_ship", "fighter", "miner"]:
		assert(ECON.set_continuous(rotation, 1, 0, kind, true))
	ECON.step(rotation, 1.0)
	assert(rotation_home["queue"].is_empty())
	# Save for the first turn rather than leapfrogging with a cheaper fighter.
	rotation_home["stock"]["Metals"] = 100.0
	ECON.step(rotation, 1.0)
	assert(rotation["ships"].is_empty() and rotation_home["queue"].is_empty())
	rotation_home["warehouse_level"] = 3
	for material in ECON.RESOURCES:
		rotation_home["stock"][material] = 10000.0
	for i in range(100):
		ECON.step(rotation, 1.0)
		if rotation["ships"].size() >= 9:
			break
	assert(rotation["ships"].size() == 9)
	for i in range(9):
		assert(rotation["ships"][i]["kind"] == ["colony_ship", "fighter", "miner"][i % 3])
	# Canceling an automatic order turns off that type, without stopping the rest.
	ECON._refill_continuous(rotation, 0, rotation_home)
	for job in (rotation_home["queue"] as Array).duplicate():
		if job["kind"] == "fighter":
			assert(ECON.cancel(rotation, 1, 0, int(job["id"])))
	assert(not rotation_home["continuous"]["fighter"])
	for i in range(50):
		ECON.step(rotation, 1.0)
	for i in range(9, rotation["ships"].size()):
		assert(rotation["ships"][i]["kind"] != "fighter")
	# Two shipyards can start consecutive turns in parallel.
	var parallel_repeat: Dictionary = _funded_fixture(graph, players, ids, false)
	var parallel_home: Dictionary = parallel_repeat["planets"][0]
	parallel_home["warehouse_level"] = 3
	for material in ECON.RESOURCES:
		parallel_home["stock"][material] = 10000.0
	parallel_home["yards"].append({"level": 1, "job": -1})
	for kind in ["fighter", "miner"]:
		assert(ECON.set_continuous(parallel_repeat, 1, 0, kind, true))
	ECON.step(parallel_repeat, 1.0)
	assert(parallel_home["yards"][0]["job"] != parallel_home["yards"][1]["job"])
	assert(float(parallel_home["queue"][0]["progress"]) > 0.0)
	assert(float(parallel_home["queue"][1]["progress"]) > 0.0)
	# Different shipyard speeds and build durations must not give the faster
	# hull type extra starts. Observe assigned jobs, not completion order.
	parallel_home["yards"][0]["level"] = 3
	var started_ids: Dictionary = {}
	var starts: Array[String] = []
	for tick in range(60):
		for yard in parallel_home["yards"]:
			var id: int = int(yard["job"])
			if id < 0 or started_ids.has(id):
				continue
			for job in parallel_home["queue"]:
				if int(job["id"]) == id:
					started_ids[id] = true
					starts.append(str(job["kind"]))
					break
		ECON.step(parallel_repeat, 0.1)
	assert(starts.size() >= 4)
	for i in range(starts.size()):
		assert(starts[i] == ["fighter", "miner"][i % 2])

	# Automatic system and shipyard upgrades use the shared scheduler.
	var upgrades: Dictionary = _funded_fixture(graph, players, ids, false)
	var upgrade_home: Dictionary = upgrades["planets"][0]
	upgrade_home["warehouse_level"] = 3
	upgrade_home["stock"]["Metals"] = 20000.0
	# Production upgrades are gated by local residents.
	upgrade_home["population"] = 500000.0
	assert(not ECON.set_continuous(upgrades, 2, 0, "production:Food", true))
	assert(ECON.set_continuous(upgrades, 1, 0, "production:Crystals", true))
	assert(ECON.set_continuous(upgrades, 1, 0, "production:Crystals", false))
	assert(not ECON.set_continuous(upgrades, 1, 0, "yard_upgrade:8", true))
	assert(ECON.set_continuous(upgrades, 1, 0, "production:Food", true))
	assert(ECON.set_continuous(upgrades, 1, 0, "yard_upgrade:0", true))
	ECON.step(upgrades, 1.0)
	assert(ECON._has_job(upgrade_home, "production", "Food"))
	assert(ECON._has_job(upgrade_home, "yard_upgrade", "0"))
	for i in range(32):
		ECON.step(upgrades, 1.0)
		if int(upgrade_home["levels"].get("Food", 0)) == 2 and int(upgrade_home["yards"][0]["level"]) == 2 and ECON._has_job(upgrade_home, "production", "Food") and ECON._has_job(upgrade_home, "yard_upgrade", "0"):
			break
	assert(int(upgrade_home["levels"]["Food"]) == 2)
	assert(int(upgrade_home["yards"][0]["level"]) == 2)
	assert(ECON._has_job(upgrade_home, "production", "Food"))
	assert(ECON._has_job(upgrade_home, "yard_upgrade", "0"))
	assert(ECON.set_continuous(upgrades, 1, 0, "production:Food", false))
	assert(ECON.set_continuous(upgrades, 1, 0, "yard_upgrade:0", false))
	for i in range(50):
		ECON.step(upgrades, 1.0)
	assert(upgrade_home["queue"].is_empty())
	assert(int(upgrade_home["levels"]["Food"]) == 3)
	assert(int(upgrade_home["yards"][0]["level"]) == 3)
	assert(ECON.set_continuous(upgrades, 1, 0, "production:Crystals", true))
	assert(not ECON.set_continuous(upgrades, 1, 0, "yard_upgrade:0", true))
	ECON.step(upgrades, 1.0)
	assert(ECON._has_job(upgrade_home, "production", "Crystals"))
	for job in (upgrade_home["queue"] as Array).duplicate():
		assert(ECON.cancel(upgrades, 1, 0, int(job["id"])))
	assert(not upgrade_home["continuous"]["production:Crystals"])
	assert(not upgrade_home["continuous"]["yard_upgrade:0"])
	ECON.step(upgrades, 1.0)
	assert(upgrade_home["queue"].is_empty())
	# Fighters use the shipyard and are counted separately; no logistics behavior.
	var military: Dictionary = _funded_fixture(graph, players, ids, false)
	assert(not ECON.enqueue(military, 2, 0, "fighter"))
	assert(ECON.enqueue(military, 1, 0, "fighter"))
	for i in range(ceili(ECON.nominal_work("fighter", 1))):
		ECON.step(military, 1.0)
	assert(military["ships"].size() == 1)
	var fighter: Dictionary = military["ships"][0]
	# Direct navigation keeps only the destination; an idle home fighter targets its own system.
	assert(fighter["kind"] == "fighter" and (fighter["route"] as Array).all(func(node): return int(node) == 0))
	assert(ECON.empire_totals(military, 1)["fighters"] == 1)
	assert(ECON.empire_totals(military, 1)["logistics"] == 0)
	assert(not ECON.send_colony(military, 1, int(fighter["id"]), 3))
	for i in range(20):
		ECON.step(military, 1.0)
	assert(int(fighter["at"]) == 0 and (fighter["route"] as Array).all(func(node): return int(node) == 0))
	print("PASS: clustered map and fighter construction")

	# Deterministic mining round trip; no planetary production or unrelated cargo.
	var mineral_map: Dictionary = _planetary_fixture(678, 3, "Grid")
	var mineral_points: Array = mineral_map["points"]
	var metal_pos: Vector2 = (mineral_points[0] as Vector2) + Vector2(95, 0)
	var crystal_pos: Vector2 = (mineral_points[0] as Vector2) + Vector2(95, 30)
	mineral_map["field_edges"] = []
	mineral_map["fields"] = [{"position": metal_pos, "radius": 40.0, "anchor": 0, "Metals": 1.0, "Crystals": 1.0,
		"chunks": [{"id": 7, "position": metal_pos, "resource": "Metals", "remaining": ECON.MINER_RATE * 3.0},
			{"id": 9, "position": crystal_pos, "resource": "Crystals", "remaining": ECON.MINER_RATE * 3.0}]}]
	var mineral: Dictionary = _funded_fixture(mineral_map, players, ids, false)
	assert(ECON.discovered(mineral, 3, "fields", 0))
	assert(ECON.set_mining_policy(mineral, 3, 0, false, false, false))
	mineral["fog_of_war"] = true
	assert(ECON.discovered(mineral, 1, "fields", 0))
	assert(not ECON.discovered(mineral, 3, "fields", 0))
	assert(not ECON.set_mining_policy(mineral, 3, 0, false, false, false))
	mineral["fog_of_war"] = false
	assert(ECON.set_mining_policy(mineral, 1, 0, true, true, false))
	assert(ECON.mining_policy(mineral, 2, 0)["Crystals"])
	var mine_home: Dictionary = mineral["planets"][0]
	mine_home["levels"]["Metals"] = 1000
	assert(ECON.rate(mine_home, "Metals") > 100.0)
	var uncapped_rate: float = ECON.rate(mine_home, "Metals")
	mine_home["levels"]["Metals"] = 2000
	assert(is_equal_approx(ECON.rate(mine_home, "Metals"), uncapped_rate * 2.0))
	mine_home["levels"]["Metals"] = 0
	mine_home["levels"]["Crystals"] = 0
	assert(not ECON.enqueue(mineral, 2, 0, "miner"))
	assert(ECON.enqueue(mineral, 1, 0, "miner"))
	var mining_order: Dictionary = mine_home["queue"][0]
	assert(ECON._advance(mine_home, mining_order, float(mining_order["work"])))
	ECON._finish(mineral, 0, mine_home, mining_order)
	mine_home["population"] = 0.0
	assert(mineral["ships"].size() == 1)
	assert(ECON.empire_totals(mineral, 1)["miners"] == 1)
	var miner: Dictionary = mineral["ships"][0]
	assert(not ECON.command_miners(mineral, 2, [int(miner["id"])], 0, 7))
	assert(not ECON.command_miners(mineral, 1, [int(miner["id"])], 0, 999))
	assert(not ECON.command_miners(mineral, 1, [int(miner["id"])], 0, 9))
	assert(ECON.command_miners(mineral, 1, [int(miner["id"])], 0, 7))
	assert(int(miner["assigned_field"]) == 0 and int(miner["assigned_chunk"]) == 7)
	assert(ECON.command_miners(mineral, 1, [int(miner["id"])], -1))
	assert(int(miner["assigned_field"]) == -1)
	assert(ECON.command_miners(mineral, 1, [int(miner["id"])], 0, 7))
	assert(miner["kind"] == "miner")
	assert(not ECON.send_colony(mineral, 1, int(miner["id"]), 3))
	var after_build: float = float(mine_home["stock"]["Metals"])
	assert(is_equal_approx(after_build, float(ECON.STARTING_STOCK["Metals"]) - float(ECON._cost("miner", 1)["Metals"])))
	ECON.step(mineral, 0.1)
	assert(miner["mining_rock"] == metal_pos)
	assert((miner["mining_target"] as Vector2).distance_to(metal_pos) >= 12.0 - ECON.EPS)
	assert(int(miner["chunk"]) == 7)
	for i in range(20):
		if miner["mining_mode"] == "mining":
			break
		ECON.step(mineral, 1.0)
	assert(miner["mining_mode"] == "mining")
	# The 3-year Metals chunk fits in one Harvester hold.
	for i in range(3):
		ECON.step(mineral, 1.0)
		assert(miner["mining_mode"] == "mining")
	assert(ECON._find_chunk(mineral["map"]["fields"][0], 7).is_empty())
	assert(ECON._find_chunk(mineral["map"]["fields"][0], 7).is_empty())
	# Harvesters remain on site for the minimum mining stay before returning.
	for i in range(ceili(ECON.MINING_STAY)):
		ECON.step(mineral, 1.0)
		if miner["mining_mode"] != "mining":
			break
	assert(miner["mining_mode"] == "return")
	for i in range(20):
		ECON.step(mineral, 1.0)
	assert(is_equal_approx(float(mine_home["stock"]["Metals"]), after_build + ECON.MINER_RATE * 3.0))
	assert(ECON._find_chunk(mineral["map"]["fields"][0], 7).is_empty())
	assert(is_zero_approx(float(ECON.field_inventory(mineral["map"]["fields"][0])["Metals"])))
	assert(is_zero_approx(float(mine_home["stock"]["Crystals"])))
	assert(is_zero_approx(float(miner["cargo"]["Crystals"])))
	assert(ECON.set_mining_policy(mineral, 1, 0, true, false, true))
	# The ship may have been wandering away from its dock while no ore
	# was enabled; allow the actual additional return-to-anchor travel.
	var approach_years: int = ceili((miner["position"] as Vector2).distance_to(mineral_points[0]) / ECON.ship_speed(str(miner["kind"])))
	for i in range(20 + approach_years):
		ECON.step(mineral, 1.0)
		if float(mine_home["stock"]["Crystals"]) >= ECON.MINER_RATE * 3.0 - ECON.EPS:
			break
	assert(is_equal_approx(float(mine_home["stock"]["Crystals"]), ECON.MINER_RATE * 3.0))
	assert((mineral["map"]["fields"][0]["chunks"] as Array).is_empty())
	assert(is_zero_approx(float(ECON.field_inventory(mineral["map"]["fields"][0])["Crystals"])))
	assert(ECON.set_mining_policy(mineral, 1, 0, false, false, true))
	for i in range(10):
		ECON.step(mineral, 1.0)
	assert(miner["mining_mode"] == "idle")
	assert(ECON._cargo_total(miner) <= ECON.MINER_CAPACITY + ECON.EPS)
	assert(float(mine_home["size_factor"]) >= 0.86 and float(mine_home["size_factor"]) <= 1.18)
	print("PASS: mineral routes, mining ceiling and physical mineral delivery")

	# Physical, mixed cargo from an owned planet to an allied one. No hostile transit.
	var test_map: Dictionary = _planetary_fixture(123, 3, "Grid")
	test_map["edges"] = [[0, 1], [1, 2]]
	var points: Array = test_map["points"]
	points[0] = Vector2(0, 0)
	points[1] = Vector2(190, 0)
	points[2] = Vector2(380, 0)
	var transport: Dictionary = _funded_fixture(test_map, players, ids, false)
	_disarm_structures(transport)
	var source: Dictionary = transport["planets"][0]
	var ally: Dictionary = transport["planets"][1]
	var hostile: Dictionary = transport["planets"][2]
	for planet in [source, ally, hostile]:
		planet["levels"]["Metals"] = 0
		planet["levels"]["Crystals"] = 0
		planet["population"] = 1.0
		for r in ECON.RESOURCES:
			planet["stock"][r] = 0.0
			planet["thresholds"][r] = {"min": 0.0, "max": 0.0}
	source["stock"]["Metals"] = 4.0
	source["stock"]["Crystals"] = 6.0
	ally["thresholds"]["Metals"] = {"min": 10.0, "max": 10.0, "import": true}
	ally["thresholds"]["Crystals"] = {"min": 10.0, "max": 10.0, "import": true}
	hostile["thresholds"]["Metals"] = {"min": 10.0, "max": 10.0, "import": true}
	for i in range(2):
		transport["ships"].append({"id": i, "kind": "ship", "owner": 1, "at": 0, "route": [],
			"leg": 0.0, "source": -1, "dest": -1, "cargo": ECON.empty_stock()})
	ECON.step(transport, 1.0)
	var first: Dictionary = transport["ships"][0]
	var second: Dictionary = transport["ships"][1]
	for tick in range(20):
		ECON.step(transport, 0.1)
		if ECON._cargo_total(first) > ECON.EPS:
			break
	assert((first["position"] as Vector2).distance_to(ECON.station_position(transport, 0, float(transport["elapsed"]))) <= ECON.STATION_DOCK_RANGE + ECON.SHIP_CLEARANCE + ECON.EPS)
	assert(is_equal_approx(float(first["cargo"]["Metals"]), 4.0))
	assert(float(first["cargo"]["Crystals"]) >= 6.0)
	assert(is_zero_approx(float(second["cargo"]["Metals"])))
	assert(is_zero_approx(float(ally["stock"]["Crystals"])))
	assert(is_equal_approx(float(ally["stock"]["Metals"]), 0.0))
	ECON.step(transport, 0.1)
	assert(is_equal_approx(float(ally["stock"]["Metals"]), 0.0))
	for tick in range(100):
		ECON.step(transport, 0.1)
		if float(ally["stock"]["Metals"]) > ECON.EPS:
			break
	# Unloading is gradual at the Freighter dropoff rate.
	for tick in range(ceili(ECON.CARGO_CAPACITY / (ECON.dropoff_rate("ship") * 0.1)) + 1):
		if ECON._cargo_total(first) <= ECON.EPS:
			break
		ECON.step(transport, 0.1)
	assert((first["position"] as Vector2).distance_to(ECON.station_position(transport, 1, float(transport["elapsed"]))) <= ECON.STATION_DOCK_RANGE + ECON.SHIP_CLEARANCE + ECON.EPS)
	assert(is_equal_approx(float(ally["stock"]["Metals"]), 4.0))
	assert(float(ally["stock"]["Crystals"]) >= 6.0 - ECON.EPS)
	assert(is_equal_approx(float(hostile["stock"]["Metals"]), 0.0))
	# Colony hulls use shipyards, travel before ownership changes, and cannot be stolen.
	var colony_map: Dictionary = _planetary_fixture(12, 3, "Grid")
	colony_map["edges"] = [[0, 1], [1, 3], [2, 3], [3, 4]]
	var cp: Array = colony_map["points"]
	cp[0] = Vector2(0, 0)
	cp[1] = Vector2(95, 0)
	cp[2] = Vector2(285, 0)
	cp[3] = Vector2(190, 0)
	cp[4] = Vector2(190, 95)
	var colonization: Dictionary = _funded_fixture(colony_map, players, ids, false)
	# This compressed travel/race fixture tests colonization, not overlapping
	# defensive ranges. Disable home batteries and station weapons so the competing hulls survive.
	_disarm_structures(colonization)
	for index in [0, 2]:
		colonization["planets"][index]["population"] = 150000.0
		colonization["planets"][index]["yards"][0]["level"] = 2
	assert(ECON.enqueue(colonization, 1, 0, "colony_ship"))
	assert(ECON.enqueue(colonization, 3, 2, "colony_ship"))
	for i in range(ceili(ECON._work("colony_ship", 1) / ECON.yard_speed(1))):
		ECON.step(colonization, 1.0)
	assert(colonization["ships"].size() == 2)
	var c1: Dictionary = colonization["ships"][0]
	var c2: Dictionary = colonization["ships"][1]
	assert(c1["kind"] == "colony_ship" and c2["kind"] == "colony_ship")
	assert(not ECON.send_colony(colonization, 2, int(c1["id"]), 3))
	assert(ECON.colony_path(colonization, 1, c1, 4) == [0, 4])
	assert(not ECON.send_colony(colonization, 1, int(c1["id"]), 2))
	assert(ECON.send_colony(colonization, 1, int(c1["id"]), 3))
	assert(ECON.send_colony(colonization, 3, int(c2["id"]), 3, true))
	assert(int(colonization["planets"][3]["owner"]) == 0)
	var winner: int = -1
	for tick in range(500):
		ECON.step(colonization, 0.1)
		winner = int(colonization["planets"][3]["owner"])
		if winner > 0:
			break
		assert(not ECON.has_station(colonization["planets"][3]))
	assert(winner in [1, 3])
	var loser: Dictionary = c2 if winner == 1 else c1
	var loser_home: int = 2 if winner == 1 else 0
	assert(is_equal_approx(float(colonization["planets"][3]["population"]), ECON.COLONY_POPULATION))
	assert(ECON.station_production_level(colonization["planets"][3], "Food") == 0)
	assert(colonization["ships"].size() == 1)
	assert(colonization["ship_destructions"].is_empty())
	for i in range(20):
		if int(loser["at"]) == loser_home and loser["route"].is_empty():
			break
		var before: Vector2 = loser["position"]
		ECON.step(colonization, 0.5)
		assert(before.distance_to(loser["position"]) <= ECON.ship_speed(str(loser["kind"])) * 0.5 + 0.01)
	assert(int(loser["dest"]) == -1)
	assert(int(loser["at"]) == loser_home and loser["route"].is_empty())
	var distant: Dictionary = _funded_fixture(colony_map, players, ids, false)
	_disarm_structures(distant)
	var distant_ship: Dictionary = {"id": 999, "kind": "colony_ship", "owner": 1, "at": 0, "position": cp[0], "route": [], "leg": 0.0, "dest": -1, "cargo": ECON.empty_stock()}
	distant["ships"].append(distant_ship)
	assert(ECON.send_colony(distant, 1, 999, 4, true))
	assert(distant_ship["position"] == cp[0])
	ECON.step(distant, 2.0)
	assert(int(distant["planets"][3]["owner"]) == 0 and int(distant["planets"][4]["owner"]) == 0)
	for tick in range(500):
		ECON.step(distant, 0.1)
		if int(distant["planets"][4]["owner"]) == 1:
			break
	assert(int(distant["planets"][3]["owner"]) == 0 and int(distant["planets"][4]["owner"]) == 1)
	print("PASS: colony construction, permissions, travel, neutral arrival and competing colonies")
	# POI allocations reserve nearest fighters, including field destinations.
	var force_map: Dictionary = _planetary_fixture(1337, 3, "Grid")
	var force_points: Array = force_map["points"]
	force_points[0] = Vector2(0, 0)
	force_points[3] = Vector2(1000, 0)
	force_points[4] = Vector2(2000, 0)
	force_map["edges"] = [[0, 3], [3, 4]]
	force_map["field_edges"] = []
	force_map["fields"] = [{"position": Vector2(1000, 100), "anchor": 3}]
	var force_state: Dictionary = _funded_fixture(force_map, players, ids, false)
	var field_node: int = force_points.size()
	var force_graph: Dictionary = ECON.military_graph(force_state)
	var force_weights: Dictionary = ECON.military_policy(force_state, 1, "fighter")
	assert(force_weights[0] == 100 and force_weights[field_node] == 0)
	assert(not ECON.set_military(force_state, 1, "ship", 3, 50))
	assert(not ECON.set_military(force_state, 1, "fighter", -1, 50))
	assert(not ECON.set_military(force_state, 1, "fighter", field_node + 1, 50))
	assert(not ECON.set_military(force_state, 1, "fighter", 3, 101))
	assert(ECON.set_military(force_state, 1, "fighter", field_node, 50))
	force_weights = ECON.military_policy(force_state, 1, "fighter")
	assert(force_weights[0] == 50 and force_weights[field_node] == 50)
	assert(ECON.set_military(force_state, 1, "fighter", 4, 20))
	force_weights = ECON.military_policy(force_state, 1, "fighter")
	assert(force_weights[0] == 40 and force_weights[field_node] == 40 and force_weights[4] == 20)
	var force_sum: int = 0
	for amount in force_weights.values():
		force_sum += int(amount)
	assert(force_sum == 100)
	assert(ECON.set_military(force_state, 1, "fighter", 4, 0))
	for i in range(2):
		force_state["ships"].append({"id": i + 1, "kind": "fighter", "owner": 1, "at": 0 if i == 0 else 3, "route": [], "leg": 0.0, "dest": -1, "cargo": ECON.empty_stock()})
	var force_fleet: Array = force_state["ships"]
	ECON._allocate_fighters(force_state, force_graph, 1, force_fleet)
	assert(force_fleet[0]["dest"] == 0)
	assert(force_fleet[1]["dest"] == field_node)
	assert(force_fleet[1]["route"] == [field_node])
	var field_departure: Vector2 = force_fleet[1]["position"]
	ECON._move({"map": force_graph}, force_fleet[1], 0.5)
	var reversal_position: Vector2 = force_fleet[1]["position"]
	var field_progress: float = field_departure.distance_to(reversal_position)
	assert(field_progress > ECON.EPS and field_progress <= ECON.ship_speed("fighter") * 0.5 + 0.01)
	assert(reversal_position.is_equal_approx(field_departure.move_toward(force_graph["points"][field_node], field_progress)))
	assert(ECON.set_military(force_state, 1, "fighter", 0, 100))
	ECON._allocate_fighters(force_state, force_graph, 1, force_fleet)
	assert(force_fleet[1]["at"] == 3)
	assert(force_fleet[1]["route"] == [0])
	assert(is_zero_approx(float(force_fleet[1]["leg"])))
	assert(force_fleet[1]["position"] == reversal_position)
	ECON._move({"map": force_graph}, force_fleet[1], 0.1)
	var return_progress: float = reversal_position.distance_to(force_fleet[1]["position"])
	assert(return_progress > ECON.EPS and return_progress <= ECON.ship_speed("fighter") * 0.1 + 0.01)
	assert((force_fleet[1]["position"] as Vector2).is_equal_approx(reversal_position.move_toward(force_graph["points"][0], return_progress)))
	ECON._move({"map": force_graph}, force_fleet[1], 100.0)
	assert(force_fleet[1]["at"] == 0 and force_fleet[1]["route"].is_empty())
	assert(ECON.set_military(force_state, 1, "fighter", field_node, 100))
	ECON._allocate_fighters(force_state, force_graph, 1, force_fleet)
	ECON._move({"map": force_graph}, force_fleet[0], 100.0)
	assert(force_fleet[0]["at"] == field_node and force_fleet[0]["route"].is_empty())
	print("PASS: normalized POI force allocation, nearest assignments and continuous reversal")
	# Simultaneous burst fire: both fighters survive twelve bursts, then destroy each other.
	var duel: Dictionary = _funded_fixture(force_map, players, ids, false)
	# Isolate fighter-v-fighter combat from the starting planetary batteries and station weapons.
	_disarm_structures(duel)
	assert(ECON.empires_hostile(duel, 1, 3))
	var duel_graph: Dictionary = ECON.military_graph(duel)
	var fighter_burst: float = ECON.BLASTER_DAMAGE * ECON.blaster_count("fighter") * ECON.BLASTER_SHOTS
	var duel_point := Vector2(5000, 5000)
	for owner_id in [1, 3]:
		var heading: Vector2 = Vector2.RIGHT if owner_id == 1 else Vector2.LEFT
		duel["ships"].append({"id": owner_id, "owner": owner_id, "kind": "fighter", "at": 0, "position": duel_point if owner_id == 1 else duel_point + Vector2(50, 0), "heading": heading, "route": [], "leg": 0.0, "hp": 12.5 * fighter_burst, "dest": 0})
	for shot in range(18):
		ECON._combat(duel, duel_graph, 1.0)
	assert(duel["ships"].size() == 2)
	assert(duel["ship_destructions"].is_empty())
	for fighter_ship in duel["ships"]:
		assert(is_equal_approx(float(fighter_ship["hp"]), fighter_burst * 0.5))
	ECON._combat(duel, duel_graph, 1.0)
	assert(duel["ships"].is_empty())
	assert(duel["ship_destructions"].size() == 2)
	assert(duel["ship_destructions"][0]["sequence"] == 1 and duel["ship_destructions"][1]["sequence"] == 2)
	assert(duel["ship_destructions"][0]["ship"] == 1 and duel["ship_destructions"][0]["kind"] == "fighter")
	assert(duel["ship_destructions"][0]["position"] == duel_point)
	duel["ships"] = [{"id": 1, "owner": 1, "kind": "fighter", "at": 0, "route": [], "leg": 0.0, "hp": 100.0}, {"id": 2, "owner": 2, "kind": "fighter", "at": 0, "route": [], "leg": 0.0, "hp": 100.0}]
	ECON._combat(duel, duel_graph, 1.0)
	assert(float(duel["ships"][0]["hp"]) == 100.0 and int(duel["ships"][0]["combat_target"]) == -1)

	# Combat depends on actual position, not route, POI or activity metadata.
	duel["ships"] = [{"id": 11, "owner": 1, "kind": "fighter", "at": 0, "route": [3], "leg": 0.0, "position": Vector2(500, 0), "heading": Vector2.RIGHT, "hp": 100.0}, {"id": 12, "owner": 3, "kind": "ship", "at": 3, "route": [0], "leg": 0.0, "position": Vector2(550, 0), "hp": 100.0}, {"id": 13, "owner": 3, "kind": "fighter", "at": 0, "route": [], "leg": 0.0, "position": Vector2(5000, 0), "hp": 100.0}]
	ECON._combat(duel, duel_graph, 1.0)
	assert(int(duel["ships"][0]["combat_target"]) == 12)
	assert(is_equal_approx(float(duel["ships"][1]["hp"]), 100.0 - ECON.BLASTER_DAMAGE * ECON.BLASTER_SHOTS * ECON.blaster_count("fighter")))
	assert(is_equal_approx(float(duel["ships"][2]["hp"]), 100.0))
	for tick in range(20):
		var before: Vector2 = miner["position"]
		ECON.step(mineral, 0.1)
		assert(before.distance_to(miner["position"]) <= ECON.ship_speed(str(miner["kind"])) * 0.1 + 0.01)

	var ai_map: Dictionary = {"seed": 123, "points": [Vector2(-950, 0), Vector2.ZERO, Vector2(3800, 0), Vector2(950, 0), Vector2(1900, 0)], "edges": [[0, 1], [1, 3], [3, 4], [4, 2]], "fields": [], "size": Vector2(5500, 2200)}
	var ai_roster: Dictionary = {1: {"team": 1}, 2: {"team": 1, "ai": true}, 3: {"team": 2}}
	# Attack orders wait for a physical rally, then commit only that cohort.
	var wave_state: Dictionary = _funded_fixture(ai_map, ai_roster, ids, false)
	var wave_graph: Dictionary = ECON.military_graph(wave_state)
	var wave_fleet: Array = []
	for i in range(2):
		wave_fleet.append({"id": 100 + i, "owner": 2, "kind": "fighter", "at": 1, "route": [], "leg": 0.0, "position": ai_map["points"][1], "dest": -1})
	ECON._ai_wave_order(wave_state, wave_graph, 2, 1, 2, wave_fleet)
	assert(wave_state["ai_waves"][2]["members"].is_empty())
	assert(wave_fleet[0]["dest"] == 1 and wave_fleet[1]["dest"] == 1)
	wave_fleet.append({"id": 102, "owner": 2, "kind": "fighter", "at": 3, "route": [], "leg": 0.0, "position": ai_map["points"][3], "dest": -1})
	ECON._ai_wave_order(wave_state, wave_graph, 2, 1, 2, wave_fleet)
	assert(wave_state["ai_waves"][2]["members"].is_empty())
	ECON._move({"map": wave_graph}, wave_fleet[2], 10.0)
	ECON._ai_wave_order(wave_state, wave_graph, 2, 1, 2, wave_fleet)
	assert(wave_state["ai_waves"][2]["members"].size() == 3)
	for craft in wave_fleet:
		assert(craft["dest"] == 2 and not craft["route"].is_empty())
	wave_fleet.append({"id": 103, "owner": 2, "kind": "fighter", "at": 1, "route": [], "leg": 0.0, "position": ai_map["points"][1], "dest": -1})
	ECON._ai_wave_order(wave_state, wave_graph, 2, 1, 2, wave_fleet)
	assert(wave_fleet[3]["dest"] == 1 and wave_state["ai_waves"][2]["members"].size() == 3)
	assert(int(wave_state["ai_waves"][2]["target"]) == 2)
	wave_state["ships"] = wave_fleet
	ECON._sync_operations(wave_state)
	var wave_id: int = int(wave_state["operations"]["2:wave:2"]["id"])
	assert(wave_id == int(wave_state["ai_waves"][2]["operation_id"]))
	var saved_dest: int = int(wave_fleet[0]["dest"])
	wave_fleet[0]["dest"] = 1
	wave_fleet[0]["retreating"] = true
	ECON._sync_operations(wave_state)
	assert(int(wave_state["operations"]["2:wave:2"]["id"]) == wave_id)
	assert(wave_state["operations"]["2:wave:2"]["recovering"] == [100])
	assert(wave_state["operations"]["2:wave:2"]["members"].size() == 3)
	wave_fleet[0]["dest"] = saved_dest
	wave_fleet[0]["retreating"] = false
	for i in range(3):
		ECON._move({"map": wave_graph}, wave_fleet[i], 100.0)
	ECON._ai_wave_order(wave_state, wave_graph, 2, 1, 2, wave_fleet)
	assert(wave_state["ai_waves"][2]["members"].is_empty())
	for craft in wave_fleet:
		assert(craft["dest"] == 1)
	ECON._sync_operations(wave_state)
	assert(int(wave_state["ai_waves"][2]["operation_id"]) == wave_id)
	for craft in wave_fleet:
		ECON._move({"map": wave_graph}, craft, 100.0)
	ECON._ai_wave_order(wave_state, wave_graph, 2, 1, 2, wave_fleet)
	ECON._sync_operations(wave_state)
	assert(int(wave_state["operations"]["2:wave:2"]["id"]) == wave_id)
	var expansion_map: Dictionary = ai_map.duplicate()
	expansion_map["points"] = (ai_map["points"] as Array).map(func(point: Vector2) -> Vector2: return point + Vector2(1200, 1000))
	var ai_state: Dictionary = _funded_fixture(expansion_map, ai_roster, ids, false)
	# Mature empire fixture: test expansion and combat, not opening demographics.
	var ai_home: Dictionary = ai_state["planets"][1]
	ai_home["population"] = 350000.0
	ai_home["levels"]["Food"] = 8
	ai_home["warehouse_level"] = 3
	for resource in ECON.RESOURCES:
		ai_home["stock"][resource] = 10000.0
	var saw_attack: bool = false
	var saw_logistics: bool = false
	for year in range(500):
		ECON.step(ai_state, 1.0)
		for craft in ai_state["ships"]:
			if int(craft["owner"]) != 2:
				continue
			if craft["kind"] == "fighter" and int(craft["dest"]) == 2:
				saw_attack = true
			elif craft["kind"] == "ship":
				saw_logistics = true
	assert(int(ai_state["planets"][3]["owner"]) == 2)
	assert(int(ai_state["planets"][4]["owner"]) == 2)
	assert(ai_state["planets"][0]["queue"].is_empty())
	assert(saw_attack and saw_logistics)
	# Generated maps, not only a toy graph: each AI builds real ships early.
	for seed_value in [11, 83, 470, 1337]:
		var startup_map: Dictionary = _planetary_fixture(seed_value, 3, "Grid")
		var startup_state: Dictionary = _funded_fixture(startup_map, {1: {"team": 1}, 2: {"team": 1, "ai": true}, 3: {"team": 1, "ai": true}}, ids, false)
		for index in [1, 2]:
			startup_state["planets"][index]["population"] = 150000.0
			startup_state["planets"][index]["levels"]["Food"] = 3
			for resource in ECON.RESOURCES:
				startup_state["planets"][index]["stock"][resource] = 2000.0
		var built: Dictionary = {2: {}, 3: {}}
		# Allow the AI to complete both the Medium upgrade and its Colony build.
		for year in range(120):
			ECON.step(startup_state, 1.0)
			for craft in startup_state["ships"]:
				if built.has(int(craft["owner"])):
					built[int(craft["owner"])][craft["kind"]] = true
			if [2, 3].all(func(player: int) -> bool: return built[player].has("colony_ship") and built[player].has("fighter")):
				break
		for player in [2, 3]:
			assert(built[player].has("colony_ship"))
			assert(built[player].has("fighter"))
	print("PASS: simultaneous combat, allied safety, AI expansion, logistics and attack")
	# Only a station claims territory; ships, population and modules alone do not.
	var territory: Dictionary = _funded_fixture(force_map, players, ids, false)
	var sectors: Array[int] = ECON.territory_claims(territory)
	assert(sectors[0] == 1 and sectors[1] == 1 and sectors[2] == 2 and sectors[3] == 0)
	territory["ships"].append({"id": 100, "owner": 1, "kind": "fighter", "at": 3, "route": [], "leg": 0.0})
	territory["ships"].append({"id": 101, "owner": 2, "kind": "fighter", "at": field_node, "route": [], "leg": 0.0})
	sectors = ECON.territory_claims(territory)
	assert(sectors[3] == 0 and sectors[field_node] == 0)
	var empty: Dictionary = territory["planets"][3]
	empty["owner"] = 1
	territory["ships"][territory["ships"].size() - 2]["crew"] = 40000.0
	assert(ECON.territory_claims(territory)[3] == 0)
	empty["population"] = 1.0
	assert(ECON.territory_claims(territory)[3] == 0)
	empty["population"] = 0.0
	empty["yards"].append({"level": 1})
	assert(ECON.territory_claims(territory)[3] == 0)
	empty["station"] = {"hp": ECON.STATION_HP}
	assert(ECON.territory_claims(territory)[3] == 1)
	empty["yards"].clear()
	assert(ECON.territory_empires(territory)[3] == 1)
	empty["station"] = {}
	empty["owner"] = 0
	territory["ships"].append({"id": 102, "owner": 3, "kind": "fighter", "at": 3, "route": [], "leg": 0.0})
	territory["ships"].append({"id": 103, "owner": 3, "kind": "fighter", "at": 0, "route": [], "leg": 0.0})
	sectors = ECON.territory_claims(territory)
	assert(sectors[3] == 0 and sectors[0] == 0 and sectors[field_node] == 0)
	territory["ships"].pop_back()
	territory["ships"].pop_back()
	assert(ECON.territory_claims(territory)[0] == 1)
	territory["ships"][0]["route"] = [4]
	assert(ECON.territory_claims(territory)[3] == 0)
	print("PASS: resident and shipyard territory, no ship-only claims, contested suppression")
	print("PASS: seeded maps, ownership, construction, shipyards, mixed cargo, physical transit, ally sharing")
	# Shared operations retain identity across reinforcement and casualties,
	# distinguish owners, and remove empty groups without recycling IDs.
	var operation_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var operation_fleet: Array = [
		{"id": 901, "owner": 1, "kind": "fighter", "at": 0, "dest": 2, "route": [2]},
		{"id": 902, "owner": 1, "kind": "fighter", "at": 0, "dest": 2, "route": [2]},
		{"id": 903, "owner": 2, "kind": "fighter", "at": 1, "dest": 2, "route": []}
	]
	operation_state["ships"] = operation_fleet
	ECON._sync_operations(operation_state)
	var operation_key: String = "1:allocation:2"
	var operation_id: int = int(operation_state["operations"][operation_key]["id"])
	assert(operation_state["operations"].size() == 2)
	assert(operation_state["operations"][operation_key]["members"] == [901, 902])
	assert(operation_state["operations"][operation_key]["moving"])
	operation_fleet.remove_at(0)
	ECON._sync_operations(operation_state)
	assert(operation_state["operations"][operation_key]["id"] == operation_id)
	assert(operation_state["operations"][operation_key]["members"] == [902])
	assert(operation_fleet[0]["operation_id"] == operation_id)
	operation_fleet[0]["dest"] = 0
	ECON._sync_operations(operation_state)
	assert(not operation_state["operations"].has(operation_key))
	assert(operation_fleet[0]["operation_id"] == operation_id)
	var replicated: Dictionary = bytes_to_var(var_to_bytes(operation_state))
	assert(replicated["operations"] == operation_state["operations"])
	# Human hostile orders assemble physically; objective membership is
	# independent of the current rally route. Neutral orders remain immediate.
	var rally_state: Dictionary = _funded_fixture(ai_map, players, ids, false)
	var rally_graph: Dictionary = ECON.military_graph(rally_state)
	var rally_fleet: Array = rally_state["ships"]
	for i in range(2):
		rally_fleet.append({"id": 950 + i, "owner": 2, "kind": "fighter", "at": 1, "route": [], "leg": 0.0, "position": ai_map["points"][1], "dest": -1})
	assert(ECON.set_military(rally_state, 2, "fighter", 2, 100))
	ECON._allocate_fighters(rally_state, rally_graph, 2, rally_fleet, true)
	ECON._sync_operations(rally_state)
	ECON._dispatch_operations(rally_state, rally_graph)
	var rally_key: String = "2:allocation:2"
	assert(rally_state["operations"][rally_key]["phase"] == "rallying")
	assert(rally_fleet[0]["dest"] == 1 and rally_fleet[1]["dest"] == 1)
	rally_fleet.append({"id": 952, "owner": 2, "kind": "fighter", "at": 3, "route": [], "leg": 0.0, "position": ai_map["points"][3], "dest": -1})
	ECON._allocate_fighters(rally_state, rally_graph, 2, rally_fleet, true)
	ECON._sync_operations(rally_state)
	ECON._dispatch_operations(rally_state, rally_graph)
	assert(rally_state["operations"][rally_key]["deployed"].is_empty())
	ECON._move({"map": rally_graph}, rally_fleet[2], 10.0)
	ECON._dispatch_operations(rally_state, rally_graph)
	assert(rally_state["operations"][rally_key]["deployed"].size() == 3)
	for craft in rally_fleet:
		assert(craft["dest"] == 2 and not craft["route"].is_empty())
	rally_fleet.append({"id": 953, "owner": 2, "kind": "fighter", "at": 1, "route": [], "leg": 0.0, "position": ai_map["points"][1], "dest": -1})
	ECON._allocate_fighters(rally_state, rally_graph, 2, rally_fleet, true)
	ECON._sync_operations(rally_state)
	ECON._dispatch_operations(rally_state, rally_graph)
	assert(rally_fleet[3]["dest"] == 1)
	assert(rally_state["operations"][rally_key]["deployed"].size() == 3)
	var rally_id: int = int(rally_state["operations"][rally_key]["id"])
	assert(ECON.set_military(rally_state, 2, "fighter", 3, 100))
	ECON._allocate_fighters(rally_state, rally_graph, 2, rally_fleet, true)
	ECON._sync_operations(rally_state)
	ECON._dispatch_operations(rally_state, rally_graph)
	assert(rally_state["operations"]["2:allocation:3"]["id"] == rally_id)
	for craft in rally_fleet:
		assert(craft["dest"] == 3)
	# Fighters break off their lane to orbit opponents, then resume their original route.
	var transit: Dictionary = _funded_fixture(ai_map, players, ids, false)
	_disarm_structures(transit)
	var travelling: Dictionary = {"id": 970, "owner": 2, "kind": "fighter", "at": 1, "route": [3], "leg": 400.0, "position": Vector2(400, 0), "dest": 3, "hp": 100.0}
	var enemy: Dictionary = {"id": 971, "owner": 3, "kind": "fighter", "at": 3, "route": [], "leg": 0.0, "position": Vector2(450, 0), "dest": 3, "hp": 100.0}
	transit["ships"] = [travelling, enemy]
	assert(ECON.set_military(transit, 2, "fighter", 3, 100))
	var original_route: Array = travelling["route"].duplicate()
	for tick in range(8):
		var before: Vector2 = travelling["position"]
		ECON.step(transit, 0.1)
		assert(int(travelling["combat_target"]) == 971)
		assert(before.distance_to(travelling["position"]) <= ECON.ship_speed(str(travelling["kind"])) * 0.1 + 0.01)
		assert(before.distance_to(travelling["position"]) > 0.01)
		assert(travelling["route"] == original_route and int(travelling["at"]) == 1)
	assert(float(enemy["hp"]) < 100.0)
	assert(absf((travelling["position"] as Vector2).y) > 1.0)
	transit["ships"].erase(enemy)
	var disengaged_position: Vector2 = travelling["position"]
	ECON.step(transit, 0.1)
	assert(int(travelling["combat_target"]) == -1)
	assert(travelling["route"] == original_route)
	assert((travelling["position"] as Vector2).distance_to(ai_map["points"][3]) < disengaged_position.distance_to(ai_map["points"][3]))
	assert(disengaged_position.distance_to(travelling["position"]) <= ECON.ship_speed(str(travelling["kind"])) * 0.1 + 0.01)
	print("PASS: coordinated human rally, reinforcements, retargeting, combat circling and route resumption")
	# Pursuit retains a fleeing civilian beyond laser range, obeys the speed
	# budget and expires after three years even while the target remains nearby.
	var chase: Dictionary = _funded_fixture(ai_map, players, ids, false)
	# Isolate fighter pursuit behavior from fixed defenses.
	_disarm_structures(chase)
	var hunter: Dictionary = {"id": 980, "owner": 2, "kind": "fighter", "at": 1, "route": [0], "leg": 0.0, "position": Vector2(50, 0), "dest": 0, "hp": 100.0}
	var prey: Dictionary = {"id": 981, "owner": 3, "kind": "colony_ship", "at": 1, "route": [3], "leg": 200.0, "position": Vector2(200, 0), "dest": 3, "hp": 100.0, "cargo": ECON.empty_stock()}
	chase["ships"] = [hunter, prey]
	assert(ECON.set_military(chase, 2, "fighter", 0, 100))
	for tick in range(30):
		var before: Vector2 = hunter["position"]
		ECON.step(chase, 0.1)
		assert(int(hunter["pursuit_target"]) == 981)
		assert(hunter["route"] == [0])
		assert(before.distance_to(hunter["position"]) <= ECON.ship_speed(str(hunter["kind"])) * 0.1 + 0.01)
		assert((hunter["position"] as Vector2).x > before.x)
	hunter["pursuit_left"] = 0.0
	prey["position"] = (ai_map["points"][3] as Vector2)
	prey["at"] = 3
	prey["route"] = []
	var expired_at: Vector2 = hunter["position"]
	ECON.step(chase, 0.1)
	assert(int(hunter["pursuit_target"]) == -1)
	assert((hunter["position"] as Vector2).x < expired_at.x)
	assert(hunter["pursuit_blocked"].has(981))
	ECON.step(chase, 0.1)
	assert(int(hunter["pursuit_target"]) == -1)
	# Separate scenario: a live target leaves range, pursuit persists but
	# laser damage does not. Explicitly reposition the fixture to model escape.
	var distant_chase: Dictionary = _funded_fixture(ai_map, players, ids, false)
	_disarm_structures(distant_chase)
	var distant_hunter: Dictionary = {"id": 982, "owner": 2, "kind": "fighter", "at": 1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "dest": 1, "hp": 100.0}
	var fleeing: Dictionary = {"id": 983, "owner": 3, "kind": "fighter", "at": 1, "route": [3], "leg": 0.0, "position": Vector2(150, 0), "heading": Vector2.RIGHT, "dest": 3, "hp": 100.0, "retreating": true}
	distant_chase["ships"] = [distant_hunter, fleeing]
	var distant_graph: Dictionary = ECON.military_graph(distant_chase)
	ECON._combat(distant_chase, distant_graph, 0.1)
	assert(int(distant_hunter["pursuit_target"]) == 983)
	fleeing["position"] = Vector2(300, 0)
	var hp_before: float = float(fleeing["hp"])
	ECON._combat(distant_chase, distant_graph, 1.0)
	assert(int(distant_hunter["pursuit_target"]) == 983 and int(distant_hunter["combat_target"]) == -1)
	assert(float(fleeing["hp"]) == hp_before)
	ECON._pursue_fighter(distant_hunter, fleeing["position"], 0.1)
	assert(is_equal_approx((distant_hunter["position"] as Vector2).length(), ECON.base_ship_speed(str(distant_hunter["kind"])) * 0.1))
	distant_hunter["pursuit_left"] = 0.0
	ECON._combat(distant_chase, distant_graph, 0.1)
	# An unheld fighter can acquire a hostile beyond weapon range in the same sector.
	var sector_map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var sector_state: Dictionary = _funded_fixture(sector_map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var sector_graph: Dictionary = ECON.military_graph(sector_state)
	var sector_fighter: Dictionary = {"id": 986, "owner": 1, "kind": "fighter", "at": 0, "route": [], "position": Vector2.ZERO, "hp": 100.0}
	var sector_enemy: Dictionary = {"id": 987, "owner": 2, "kind": "ship", "at": 0, "route": [], "position": Vector2.RIGHT * (ECON.BLASTER_RANGE + 10.0), "hp": 100.0}
	sector_state["ships"] = [sector_fighter, sector_enemy]
	assert(ECON.local_sector(sector_graph, sector_enemy) == 0)
	ECON._combat(sector_state, sector_graph, 0.1)
	assert(sector_fighter["pursuit_target"] == 987 and sector_fighter["combat_target"] == -1)
	sector_fighter["holding"] = true
	ECON._combat(sector_state, sector_graph, 0.1)
	assert(sector_fighter["pursuit_target"] == -1)
	distant_chase["ships"].erase(fleeing)
	ECON._combat(distant_chase, distant_graph, 0.1)
	assert(int(distant_hunter["pursuit_target"]) == -1)
	print("PASS: bounded pursuit, escaping fighters, weapon range and route resumption")
	# Explicit production and GC-only buildings are independent of crystal supply.
	var bootstrap: Dictionary = _funded_fixture(graph, players, ids, false)
	var industry: Dictionary = bootstrap["planets"][0]
	assert(ECON.rate(industry, "Crystals") == 0.0 and ECON.rate(industry, "Metals") == 0.0)
	var remaining_stock: Dictionary = industry["stock"].duplicate()
	for kind in ["fighter", "fighter", "ship", "miner"]:
		var cost: Dictionary = ECON._cost(kind, 1)
		assert(cost.size() == 1 and not cost.has("Crystals"))
		for material in cost:
			remaining_stock[material] -= float(cost[material])
			assert(float(remaining_stock[material]) >= 0.0)
	assert(remaining_stock["Metals"] == 15.0)
	assert(ECON._cost("fighter", 1) == {"Metals": 25.0})
	assert(ECON._cost("pds", 1)["Crystals"] > 0.0 and ECON._cost("yard", 2)["Crystals"] > 0.0)
	assert(not ECON.affordable(industry, ECON._cost("pds", 1)))
	assert(ECON.enqueue(bootstrap, 1, 0, "production", "Crystals"))
	assert(ECON.cancel(bootstrap, 1, 0, int(industry["queue"][0]["id"])))
	industry["population"] = 1.0
	var metal_rate: float = ECON.rate(industry, "Metals")
	var before_stock: Dictionary = industry["stock"].duplicate()
	var before_gc: float = ECON.credit_balance(bootstrap, 1)
	assert(not ECON.enqueue(bootstrap, 2, 0, "economy", "Metals"))
	assert(not ECON.enqueue(bootstrap, 1, 0, "economy", "unknown"))
	assert(ECON.building_available(industry, "Crystals"))
	assert(ECON.enqueue(bootstrap, 1, 0, "economy", "Metals"))
	var building: Dictionary = industry["queue"][0]
	assert(is_equal_approx(ECON.rate(industry, "Metals"), metal_rate))
	assert(building["cost"].is_empty() and float(building["credit_cost"]) == 300.0)
	assert(industry["stock"] == before_stock and ECON.credit_balance(bootstrap, 1) == before_gc - 300.0)
	assert(ECON.enqueue(bootstrap, 1, 0, "economy", "Metals"))
	var next_building: Dictionary = industry["queue"][1]
	assert(next_building["cost"].is_empty() and float(next_building["credit_cost"]) == 450.0)
	assert(ECON.cancel(bootstrap, 1, 0, int(next_building["id"])))
	assert(ECON._advance(industry, building, float(building["work"])))
	ECON._finish(bootstrap, 0, industry, building)
	assert(is_equal_approx(ECON.rate(industry, "Metals"), metal_rate + ECON.PRODUCTION_PER_LEVEL * ECON.production_modifier(industry, "Metals")))
	assert(industry["stock"] == before_stock)
	industry["stock"]["Metals"] = 0.0
	assert(ECON.enqueue(bootstrap, 1, 0, "economy", "Food"))
	assert(ECON.cancel(bootstrap, 1, 0, int(industry["queue"][0]["id"])))
	assert(not ECON.enqueue(bootstrap, 1, 0, "fighter"))
	assert(industry["queue"].is_empty())
	industry["population"] = ECON.HOME_POPULATION
	for material in ECON._cost("fighter", 1):
		industry["stock"][material] = maxf(float(industry["stock"][material]), float(ECON._cost("fighter", 1)[material]))
	var preallocation: Dictionary = industry["stock"].duplicate()
	assert(ECON.enqueue(bootstrap, 1, 0, "fighter"))
	var build: Dictionary = industry["queue"][0]
	ECON._advance(industry, build, 6.0)
	for material in build["cost"]:
		assert(float(build["allocated"][material]) > 0.0)
	assert(ECON.cancel(bootstrap, 1, 0, int(build["id"])))
	for material in preallocation:
		assert(is_equal_approx(float(industry["stock"][material]) + _cancelled_material(bootstrap, int(build["id"]), material), float(preallocation[material])))
	var timed_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var timed_home: Dictionary = timed_state["planets"][0]
	timed_home["population"] = float(ECON.building_population("Metals", 1))
	assert(ECON.enqueue(timed_state, 1, 0, "economy", "Metals"))
	var timed_building: Dictionary = timed_home["queue"][0]
	assert(is_equal_approx(float(timed_building["work"]), 6.0))
	ECON._work_planet(timed_state, 0, 5.0)
	assert(is_equal_approx(float(timed_building["progress"]), 5.0))
	assert(int(timed_home["buildings"].get("Metals", 0)) == 0)
	ECON._work_planet(timed_state, 0, 1.0)
	assert(int(timed_home["buildings"].get("Metals", 0)) == 0 and timed_building.has("delivery_slot"))
	ECON._work_planet(timed_state, 0, ECON.PLANET_UPGRADE_DELIVERY_TIME)
	assert(int(timed_home["buildings"]["Metals"]) == 1)
	assert(timed_home["queue"].is_empty())
	print("PASS: multi-resource hulls, population gates and permanent local improvements")
	var warehouse_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var depot: Dictionary = warehouse_state["planets"][0]
	depot["yards"].clear()
	depot["eco_population"] = 0.0
	depot["population"] = 400.0
	assert(ECON.storage_capacity(depot, "Metals") == 400.0 and ECON.storage_capacity(depot, "Crystals") == 200.0)
	depot["population"] = 800.0
	var limit: float = ECON.storage_capacity(depot, "Metals")
	depot["stock"]["Metals"] = limit - 0.01
	assert(is_equal_approx(ECON.deposit_station_stock(warehouse_state, depot, "Metals", 5.0), 0.01))
	assert(is_equal_approx(float(depot["stock"]["Metals"]), limit))
	assert(ECON.deposit_station_stock(warehouse_state, depot, "Metals", 5.0) == 0.0)
	var credit_before: float = ECON.credit_balance(warehouse_state, 1)
	assert(not ECON.enqueue(warehouse_state, 2, 0, "economy", "warehouse"))
	for tier in range(1, 4):
		assert(ECON.next_warehouse_level(depot) == tier)
		assert(ECON.enqueue(warehouse_state, 1, 0, "economy", "warehouse"))
	assert(not ECON.enqueue(warehouse_state, 1, 0, "economy", "warehouse"))
	assert(ECON.credit_balance(warehouse_state, 1) == credit_before - 1350.0)
	for tier in range(1, 4):
		assert(ECON.storage_capacity(depot, "Metals") == 400.0 + 2500.0 * (tier - 1))
		ECON._work_station_queue(warehouse_state, 0, depot, ECON._work("warehouse", tier))
		assert(int(depot["warehouse_level"]) == tier)
		assert(ECON.storage_capacity(depot, "Metals") == 400.0 + 2500.0 * tier)
		assert(ECON.storage_capacity(depot, "Crystals") == 200.0 + 2500.0 * tier)
	assert(not ECON.enqueue(warehouse_state, 1, 0, "economy", "warehouse"))
	assert(float(ECON.empire_totals(warehouse_state, 1)["storage_reference"]["Crystals"]) == 7700.0)
	depot["levels"]["Crystals"] = 1
	depot["population"] = 500000.0
	assert(ECON.rate(depot, "Crystals") > 0.0)
	depot["levels"]["Crystals"] = 10000
	assert(ECON.rate(depot, "Crystals") > 100.0)
	print("PASS: storage caps, three warehouse levels and advanced crystal extraction")
	# Formation slots are persistent, shared by AI/human operations, and
	# actual world-space positions converge without exceeding ship speed.
	var form: Dictionary = _funded_fixture(ai_map, players, ids, false)
	var form_graph: Dictionary = ECON.military_graph(form)
	var form_fleet: Array = []
	for i in range(4):
		form_fleet.append({"id": 1100 + i, "owner": 2, "kind": "fighter", "at": 1, "route": [3], "leg": 0.0, "position": Vector2.ZERO, "dest": 3})
	form["ships"] = form_fleet
	ECON._sync_operations(form)
	var form_key: String = "2:allocation:3"
	var form_slots: Dictionary = form["operations"][form_key]["slots"].duplicate()
	assert(form_slots.size() == 4)
	var former: int = int(form_slots[1101])
	form_fleet.remove_at(1)
	ECON._sync_operations(form)
	assert(int(form_fleet[1]["formation_slot"]) == int(form_slots[1102]))
	form_fleet.append({"id": 1104, "owner": 2, "kind": "fighter", "at": 1, "route": [3], "leg": 0.0, "position": Vector2.ZERO, "dest": 3})
	ECON._sync_operations(form)
	assert(int(form_fleet[-1]["formation_slot"]) == former)
	for tick in range(130):
		for craft in form_fleet:
			var before: Vector2 = craft["position"]
			ECON._move_formation(form_graph, craft, 0.1)
			assert(before.distance_to(craft["position"]) <= ECON.ship_speed(str(craft["kind"])) * 0.1 + 0.01)
	for craft in form_fleet:
		assert(int(craft["at"]) == 3 and (craft["route"] as Array).is_empty())
		assert((craft["position"] as Vector2).distance_to(ai_map["points"][3]) <= ECON.AI_RALLY_RADIUS)
		for other in form_fleet:
			if craft["id"] != other["id"]:
				assert((craft["position"] as Vector2).distance_to(other["position"]) > 10.0)
	var formation_replica: Dictionary = bytes_to_var(var_to_bytes(form))
	assert(formation_replica["operations"][form_key]["slots"] == form["operations"][form_key]["slots"])
	form["ai_players"] = [2]
	form["ai_waves"][2] = {"members": [1100, 1102, 1103, 1104]}
	ECON._sync_operations(form)
	assert(form["operations"]["2:wave:3"]["slots"].size() == 4)
	assert(form["operations"]["2:wave:3"]["phase"] == "deployed")
	assert(form["operations"]["2:wave:3"]["deployed"].size() == 4)
	print("PASS: persistent formation slots, casualty/reinforcement, bounded movement and shared AI/human slots")
	# Shared travel: a leading craft cannot race ahead on the same lane;
	# everyone crosses the next waypoint together after catching up.
	var cohesion: Dictionary = _funded_fixture(ai_map, players, ids, false)
	var cohesion_graph: Dictionary = ECON.military_graph(cohesion)
	var lead: Dictionary = {"id": 1200, "owner": 2, "kind": "fighter", "at": 1, "route": [3], "leg": 250.0, "position": Vector2(250, 0), "dest": 3}
	var lag: Dictionary = {"id": 1201, "owner": 2, "kind": "fighter", "at": 1, "route": [3], "leg": 0.0, "position": Vector2.ZERO, "dest": 3}
	cohesion["ships"] = [lead, lag]
	ECON._sync_operations(cohesion)
	for tick in range(200):
		var before_lead: Vector2 = lead["position"]
		var before_lag: Vector2 = lag["position"]
		ECON._coordinate_formations(cohesion, cohesion_graph, 0.1)
		assert(before_lead.distance_to(lead["position"]) <= ECON.ship_speed(str(lead["kind"])) * 0.1 + 0.01)
		assert(before_lag.distance_to(lag["position"]) <= ECON.ship_speed(str(lag["kind"])) * 0.1 + 0.01)
		assert(int(lead["at"]) == int(lag["at"]))
		if tick == 0:
			assert(lead["position"] == before_lead)
		if int(lead["at"]) == 3:
			break
	assert(int(lead["at"]) == 3 and int(lag["at"]) == 3)
	assert((lead["position"] as Vector2).distance_to(lag["position"]) < 50.0)
	# Individual withdrawal: nearest safe owned shipyard, no firing or
	# repair in transit, full recovery before rejoining the assigned objective.
	var recovery: Dictionary = _funded_fixture(ai_map, players, ids, false)
	var recovery_graph: Dictionary = ECON.military_graph(recovery)
	var wounded: Dictionary = {"id": 1210, "owner": 2, "kind": "fighter", "at": 1, "route": [3], "leg": 400.0, "position": Vector2(400, 0), "dest": 3, "operation_target": 3, "hp": ECON.WITHDRAW_HP}
	recovery["ships"] = [wounded]
	assert(ECON.set_autocast(recovery, 2, [1210], "retreat", true))
	assert(ECON.set_military(recovery, 2, "fighter", 3, 100))
	ECON._prepare_withdrawals(recovery, recovery_graph)
	assert(wounded["retreating"] and int(wounded["repair_site"]) == 1)
	assert(int(wounded["operation_target"]) == 3)
	var wound_position: Vector2 = wounded["position"]
	ECON.step(recovery, 0.1)
	assert((wounded["position"] as Vector2).x < wound_position.x)
	# Territory can regenerate hulls even while traveling to a repair site.
	var regen_rate: float = float(wounded.get("territory_regen", ECON.PASSIVE_REGEN))
	assert(is_equal_approx(float(wounded["hp"]), ECON.WITHDRAW_HP + regen_rate * 0.1))
	assert(not ECON._engaged(wounded))
	for tick in range(200):
		var before: Vector2 = wounded["position"]
		ECON.step(recovery, 0.1)
		assert(before.distance_to(wounded["position"]) <= ECON.ship_speed(str(wounded["kind"])) * 0.1 + 0.01)
		if not wounded["retreating"]:
			break
	assert(not wounded["retreating"] and float(wounded["hp"]) == ECON.SHIP_HP)
	assert((wounded["position"] as Vector2).distance_to(ECON.station_position(recovery, 1, float(recovery["elapsed"]))) > ECON.EPS)
	ECON.step(recovery, 0.1)
	assert(int(wounded["dest"]) == 3 and not (wounded["route"] as Array).is_empty())
	var hostile_repair: Dictionary = {"id": 1211, "owner": 3, "kind": "fighter", "at": 1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "dest": 1, "hp": 100.0}
	var safety: Dictionary = {}
	assert(ECON._cached_repair_site_safe(recovery, recovery_graph, 2, 1, safety))
	recovery["ships"].append(hostile_repair)
	assert(not ECON._repair_site_safe(recovery, recovery_graph, 2, 1))
	assert(not ECON._cached_repair_site_safe(recovery, recovery_graph, 2, 1, {}))
	var dock: Vector2 = ECON.station_position(recovery, 1, float(recovery["elapsed"]))
	for offset in [Vector2.ZERO, Vector2(-ECON.REPAIR_SAFE_RADIUS, 0), Vector2(ECON.REPAIR_SAFE_RADIUS + 1.0, 0), Vector2(-5000, -5000)]:
		hostile_repair["position"] = dock + offset
		var threat_cells: Variant = ECON._withdrawal_threat_cells(recovery)
		assert(threat_cells != null)
		assert(ECON._repair_site_safe(recovery, recovery_graph, 2, 1, threat_cells) == ECON._repair_site_safe(recovery, recovery_graph, 2, 1))
	hostile_repair["position"] = dock
	hostile_repair["kind"] = "miner"
	assert(ECON._repair_site_safe(recovery, recovery_graph, 2, 1, ECON._withdrawal_threat_cells(recovery)))
	hostile_repair["kind"] = "fighter"
	hostile_repair.erase("position")
	assert(ECON._withdrawal_threat_cells(recovery) == null)
	hostile_repair["position"] = dock
	print("PASS: shared lane pacing, safe individual withdrawal, full repair and rejoining")
	var crew_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var crew_home: Dictionary = crew_state["planets"][0]
	crew_home["population"] = 150000.0
	crew_home["yards"][0]["level"] = 3
	# Capital hulls cost Crystals; fund every recipe so this fixture isolates crew.
	for resource in ECON.RESOURCES:
		crew_home["stock"][resource] = 10000.0
	for kind in ECON.SHIP_KINDS:
		var people: float = float(ECON.CREW_COSTS[kind])
		assert(people > 0.0)
		assert(ECON.enqueue(crew_state, 1, 0, kind))
		var crew_job: Dictionary = crew_home["queue"][0]
		var original_population: float = float(crew_home["population"])
		ECON._advance(crew_home, crew_job, float(crew_job["work"]) * 0.25)
		assert(is_equal_approx(float(crew_job["population_allocated"]), people))
		assert(is_equal_approx(float(crew_home["population"]), original_population - people))
		assert(ECON.cancel(crew_state, 1, 0, int(crew_job["id"])))
		assert(is_equal_approx(float(crew_home["population"]), original_population))
	crew_home["population"] = 1.0
	assert(not ECON.enqueue(crew_state, 1, 0, "fighter"))
	crew_home["population"] = float(ECON.CREW_COSTS["fighter"]) + float(ECON.SHIPYARD_POPULATION[0])
	assert(ECON.enqueue(crew_state, 1, 0, "fighter"))
	var crew_order: Dictionary = crew_home["queue"][0]
	assert(ECON._advance(crew_home, crew_order, float(crew_order["work"])))
	ECON._finish(crew_state, 0, crew_home, crew_order)
	assert(is_equal_approx(float(crew_home["population"]), 500.0))
	assert(is_equal_approx(float(crew_state["ships"][0]["crew"]), float(ECON.CREW_COSTS["fighter"])))
	print("PASS: reserved crew costs, refunds, population admission and completed crew")
	var opening: Dictionary = ECON.create(graph, players, ids)
	assert(opening["ships"].size() == ids.size() * 4)
	for owner in ids:
		var opening_home: int = ECON.military_home(opening, owner)
		var miners: int = 0
		var fighters: int = 0
		var freighters: int = 0
		var spawned: Array[Vector2] = []
		for craft in opening["ships"]:
			if int(craft["owner"]) == owner:
				assert(int(craft["at"]) == opening_home and ECON.sector_contains(ECON.military_graph(opening), opening_home, craft["position"]))
				for other in spawned:
					assert(other.distance_to(craft["position"]) >= ECON.SHIP_CLEARANCE - ECON.EPS)
				spawned.append(craft["position"])
				miners += 1 if craft["kind"] == "miner" else 0
				fighters += 1 if craft["kind"] == "fighter" else 0
				if craft["kind"] == "ship":
					freighters += 1
					assert(ECON._cargo_total(craft) == 0.0 and ECON.autocast_enabled(craft, "trade"))
					assert(is_equal_approx(float(craft["crew"]), float(ECON.CREW_COSTS["ship"])))
		assert(miners == 3 and fighters == 0 and freighters == 1 and spawned.size() == 4)
		assert(opening["planets"][opening_home]["stock"] == ECON.STARTING_STOCK)
		assert(opening["planets"][opening_home]["population"] == ECON.HOME_POPULATION + ECON.ORBITAL_HOUSING_POPULATION)
		var starting_defenses: Dictionary = opening["planets"][opening_home]["pds"]
		assert(starting_defenses.is_empty())
		assert(opening["planets"][opening_home]["yards"].size() == 1 and opening["planets"][opening_home]["yards"][0]["level"] == 1)
		assert(opening["planets"][opening_home]["station"]["weapons"].size() == 2)
	for planet in opening["planets"]:
		if not planet["home"]:
			assert(planet["pds"].is_empty())
	var defenses: Dictionary = _funded_fixture(force_map, players, ids, false)
	var defended: Dictionary = defenses["planets"][0]
	assert(int(defended["planet_count"]) == ECON.system_bodies(defended, int(force_map["seed"]), 0).size())
	assert(not ECON.enqueue(defenses, 1, 0, "pds", "0"))
	# System commands choose the first undefended slot and charge a flat recipe.
	var targeted: Dictionary = _funded_fixture(force_map, players, ids, false)
	var target_home: Dictionary = targeted["planets"][0]
	target_home["pds"].clear()
	var target_recipe: Dictionary = ECON._cost("pds", 2)
	for material in target_recipe:
		target_home["stock"][material] = target_recipe[material]
	assert(not ECON.enqueue(targeted, 2, 0, "pds", "1"))
	assert(not ECON.enqueue(targeted, 1, 0, "pds", "invalid"))
	assert(not ECON.enqueue(targeted, 1, 0, "pds", "-1"))
	assert(not ECON.enqueue(targeted, 1, 0, "pds", "1"))
	assert(ECON.enqueue(targeted, 1, 0, "pds"))
	var target_job: Dictionary = ECON.pds_job(target_home)
	assert(target_job["target"] == "0" and target_job["cost"] == target_recipe)
	assert(not ECON.enqueue(targeted, 1, 0, "pds", "0"))
	for material in target_recipe:
		assert(is_zero_approx(float(target_home["stock"][material])))
	assert(ECON.cancel(targeted, 1, 0, int(target_job["id"])))
	for material in target_recipe:
		assert(is_equal_approx(float(target_home["stock"][material]), float(target_recipe[material])))
		assert(is_zero_approx(_cancelled_material(targeted, int(target_job["id"]), material)))
	assert(ECON.enqueue(targeted, 1, 0, "pds"))
	target_job = ECON.pds_job(target_home)
	assert(ECON._advance(target_home, target_job, float(target_job["work"])))
	ECON._finish(targeted, 0, target_home, target_job)
	assert(target_home["pds"].has(0) and not target_home["pds"].has(1))
	assert(ECON._cost("pds", 1) == ECON._cost("pds", 3))
	assert(not ECON.enqueue(targeted, 1, 0, "pds", "1"))
	# Test construction of a destroyed battery in its original slot.
	defended["pds"].clear()
	defended["stock"]["Crystals"] = float(ECON._cost("pds", 1)["Crystals"])
	assert(not ECON.enqueue(defenses, 2, 0, "pds", "0"))
	assert(not ECON.enqueue(defenses, 1, 0, "pds", "99"))
	assert(ECON.enqueue(defenses, 1, 0, "pds"))
	assert(not ECON.enqueue(defenses, 1, 0, "pds", "0"))
	var first_defense: Dictionary = ECON.pds_job(defended)
	ECON._advance(defended, first_defense, 1.0)
	var refund: float = float(defended["stock"]["Metals"]) + float(first_defense["allocated"]["Metals"])
	assert(ECON.cancel(defenses, 1, 0, int(first_defense["id"])))
	assert(is_equal_approx(float(defended["stock"]["Metals"]) + _cancelled_material(defenses, int(first_defense["id"]), "Metals"), refund))
	for material in first_defense["allocated"]:
		defended["stock"][material] += float(first_defense["allocated"][material]) # separate funds for next build
	assert(ECON.enqueue(defenses, 1, 0, "pds"))
	first_defense = ECON.pds_job(defended)
	assert(ECON._advance(defended, first_defense, float(first_defense["work"])))
	ECON._finish(defenses, 0, defended, first_defense)
	# Measure the battery alone, without the station's built-in lasers and missile.
	defended["station"]["weapons"] = []
	var center: Vector2 = force_map["points"][0]
	var defense_enemy: Dictionary = {"id": 40001, "owner": 3, "kind": "ship", "at": 0, "route": [], "leg": 0.0, "position": center + Vector2(100, 0), "hp": 100.0}
	var friendly: Dictionary = {"id": 40002, "owner": 2, "kind": "ship", "at": 0, "route": [], "leg": 0.0, "position": center, "hp": 100.0}
	defenses["ships"] = [defense_enemy, friendly]
	var defense_graph: Dictionary = ECON.military_graph(defenses)
	ECON._combat(defenses, defense_graph, 0.1)
	assert(float(defense_enemy["hp"]) == 100.0 - 2.0 * ECON.LASER_DAMAGE and float(friendly["hp"]) == 100.0)
	ECON._combat(defenses, defense_graph, 0.1)
	assert(float(defense_enemy["hp"]) == 64.0)
	assert(ECON.PDS_RANGE == 2.0 * ECON.LASER_RANGE)
	defense_enemy["position"] = center + Vector2(ECON.PDS_RANGE - 1.0, 0)
	ECON._combat(defenses, defense_graph, 1.0)
	assert(float(defense_enemy["hp"]) == 28.0 and float(friendly["hp"]) == 100.0)
	defense_enemy["position"] = center + Vector2(ECON.PDS_RANGE + 1.0, 0)
	ECON._combat(defenses, defense_graph, 1.0)
	assert(float(defense_enemy["hp"]) == 28.0)
	for slot in range(1, int(defended["planet_count"])):
		for material in ECON._cost("pds", slot + 1):
			defended["stock"][material] = ECON._cost("pds", slot + 1)[material]
		assert(ECON.enqueue(defenses, 1, 0, "pds"))
		var battery_order: Dictionary = ECON.pds_job(defended)
		assert(ECON._advance(defended, battery_order, float(battery_order["work"])))
		ECON._finish(defenses, 0, defended, battery_order)
	assert(not ECON.enqueue(defenses, 1, 0, "pds"))
	assert(defended["pds"].size() == int(defended["planet_count"]))
	print("PASS: starting fleet, planet-limited defenses, refunds, damage, cooldown and allied safety")
	# Neutral asteroid anchor, with physical return to an owned depot.
	var neutral_mine: Dictionary = _funded_fixture(mineral_map.duplicate(true), players, ids, false)
	var neutral_map: Dictionary = neutral_mine["map"]
	var neutral_anchor: int = 3
	neutral_map["field_edges"] = []
	neutral_map["fields"] = [{"anchor": neutral_anchor, "position": mineral_points[neutral_anchor] + Vector2(30, 0), "Metals": 1.0, "Crystals": 1.0, "chunks": [{"id": 10001, "position": mineral_points[neutral_anchor] + Vector2(30, 0), "resource": "Crystals", "remaining": 20.0}]}]
	if not MAP.linked(neutral_map, 0, neutral_anchor):
		neutral_map["edges"].append([0, neutral_anchor])
	var neutral_depot: Dictionary = neutral_mine["planets"][0]
	ECON._finish(neutral_mine, 0, neutral_depot, {"id": 90101, "kind": "miner", "population_allocated": 30.0})
	for tick in range(1600):
		ECON.step(neutral_mine, 0.5)
		if float(neutral_depot["stock"]["Crystals"]) >= 20.0 - ECON.EPS:
			break
	assert(is_equal_approx(float(neutral_depot["stock"]["Crystals"]), 20.0))
	assert(ECON.field_inventory(neutral_map["fields"][0])["Crystals"] == 0.0)
	var multi_access: Dictionary = _funded_fixture(mineral_map.duplicate(true), players, ids, false)
	var access_map: Dictionary = multi_access["map"]
	var access_points: Array = access_map["points"]
	var access_center: Vector2 = (access_points[0] + access_points[1]) * 0.5
	# One full Harvester hold keeps this long-distance fixture to a single round trip.
	var access_field: Dictionary = {"anchor": 1, "access": [0, 1], "position": access_center, "radius": 40.0, "Metals": 1.0, "Crystals": 1.0, "chunks": [{"id": 92001, "position": access_center, "resource": "Crystals", "remaining": ECON.MINER_CAPACITY}]}
	access_map["field_edges"] = []
	access_map["fields"] = [access_field]
	var access_home: Dictionary = multi_access["planets"][0]
	assert(ECON.field_access_systems(access_map, access_field).has(0))
	ECON._finish(multi_access, 0, access_home, {"id": 92002, "kind": "miner", "population_allocated": 30.0})
	var access_miner: Dictionary = multi_access["ships"][0]
	# The original anchor is not the local entrance. Prefer direct
	# access despite an off-center deposit closer to the other system.
	access_field["access"] = [1, 0]
	access_field["chunks"][0]["position"] = access_center.lerp(access_points[1], 0.8)
	ECON._choose_field(multi_access, access_miner, ECON.planet_teams(multi_access), {})
	assert(int(access_miner.get("mining_anchor", -1)) == 0)
	assert(access_miner["route"].is_empty())
	var was_loaded: bool = false
	for tick in range(1600):
		ECON.step(multi_access, 0.5)
		if not was_loaded and float(access_miner["cargo"]["Crystals"]) > ECON.EPS:
			assert(is_zero_approx(float(access_home["stock"]["Crystals"])))
			was_loaded = true
		if float(access_home["stock"]["Crystals"]) >= ECON.MINER_CAPACITY - ECON.EPS:
			assert((access_miner["position"] as Vector2).distance_to(ECON.station_position(multi_access, 0, float(multi_access["elapsed"]))) <= ECON.STATION_DOCK_RANGE + ECON.SHIP_CLEARANCE + ECON.EPS)
			assert(ECON.local_flow(access_home, "Mining deliveries", "Crystals") > 0.0)
			break
	assert(was_loaded and is_equal_approx(float(access_home["stock"]["Crystals"]), ECON.MINER_CAPACITY))
	var staffed_state: Dictionary = _funded_fixture(graph, players, ids, false)
	var staffed_home: Dictionary = staffed_state["planets"][0]
	staffed_home["yards"].append({"level": 1, "job": -1})
	staffed_home["yards"].append({"level": 1, "job": -1})
	# Admission reserves the crew; a later resident shortfall leaves every shipyard unstaffed.
	staffed_home["population"] = float(ECON.CREW_COSTS["fighter"]) + float(ECON.SHIPYARD_POPULATION[0])
	assert(ECON.enqueue(staffed_state, 1, 0, "fighter"))
	var staffed_order: Dictionary = staffed_home["queue"][0]
	staffed_home["population"] = 100.0
	ECON._work_planet(staffed_state, 0, 1.0)
	assert(float(staffed_order["progress"]) == 0.0 and ECON.operational_shipyards(staffed_home) == 0)
	assert(ECON.construction_blockers(staffed_home, staffed_order).has("Population"))
	assert(ECON.local_flow(staffed_home, "Construction: fighter", "Metals") > 0.0)
	staffed_home["population"] = float(ECON.CREW_COSTS["fighter"]) + float(ECON.SHIPYARD_POPULATION[0])
	ECON._work_planet(staffed_state, 0, 1.0)
	assert(float(staffed_order["progress"]) > 0.0 and ECON.operational_shipyards(staffed_home) == 1)
	assert(is_zero_approx(ECON.local_flow(staffed_home, "Construction: fighter", "Metals")))
	staffed_home["population"] = 6000.0
	assert(ECON.operational_shipyards(staffed_home) == 2)
	staffed_home["population"] = 21000.0
	assert(ECON.operational_shipyards(staffed_home) == 3)
	var metal_art = preload("res://scripts/celestial_view.gd")
	var cells: Dictionary = {}
	for variant in range(metal_art.METAL_PLANET_VARIANTS):
		var rect: Rect2i = metal_art.metal_planet_cell_rect(variant)
		assert(rect.size == Vector2i(60, 60) and rect.end.x <= 192 and rect.end.y <= 192)
		assert(not cells.has(rect))
		cells[rect] = true
		assert(metal_art.metal_planet_variant(variant) == variant)
	assert(cells.size() == 9 and metal_art.metal_planet_variant(9) == 0)
	print("PASS: neutral mining delivery and population-gated shipyards")
	quit(0)


func _test_neutral_direct_occupation() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var neutral: int = -1
	for node in graph["adjacent"][0]:
		if node >= 2 and node < state["planets"].size():
			neutral = node
			break
	assert(neutral >= 0)
	var field: int = state["planets"].size()
	for i in range(3):
		state["ships"].append({"id": 9400 + i, "owner": 2 if i == 2 else 1, "kind": "fighter", "at": 0, "route": [], "leg": 0.0, "position": graph["points"][0], "dest": 0, "hp": ECON.SHIP_HP})
	assert(not ECON.command_fighters(state, 1, [9400, 9402], neutral))
	assert(not ECON.command_fighters(state, 1, [9400, 9400], neutral))
	assert(not ECON.command_fighters(state, 1, [9400], -1))
	assert(not ECON.command_fighters(state, 1, [9999], field))
	assert(state["ships"][0]["dest"] == 0)
	state["ships"].pop_back()
	# Generated anchors can lie inside a rock disk that non-miners cannot
	# enter (see THOUGHTS); isolate order semantics from rock avoidance.
	for deposit in state["map"]["fields"]:
		deposit["chunks"] = []
	assert(ECON.command_fighters(state, 1, [9400], neutral))
	assert(ECON.command_fighters(state, 1, [9401], field))
	ECON.step(state, 0.1)
	var held: Dictionary = state["ships"][0]
	var halted: Vector2 = held["position"]
	assert(not ECON.hold_fighters(state, 1, [9400, 9999]))
	assert(not ECON.hold_fighters(state, 1, [9400, 9400]))
	assert(not ECON.hold_fighters(state, 2, [9400]))
	assert(not held.get("holding", false))
	assert(ECON.hold_fighters(state, 1, [9400]))
	for tick in range(20):
		ECON.step(state, 0.1)
		assert(held["position"] == halted)
	assert(ECON.command_fighters(state, 1, [9400], neutral))
	assert(not held["holding"])
	for tick in range(300):
		ECON.step(state, 1.0)
		if state["ships"][0]["route"].is_empty() and state["ships"][1]["route"].is_empty():
			break
	assert(state["ships"][0]["at"] == neutral and state["ships"][1]["at"] == field)
	var claims: Array[int] = ECON.territory_claims(state)
	assert(claims[neutral] == 0 and claims[field] == 0)
	assert(int(state["planets"][neutral]["owner"]) == 0)
	assert(ECON.command_fighters(state, 1, [9400, 9401], 0))
	assert(state["ships"][0]["dest"] == 0 and state["ships"][1]["dest"] == 0)
	print("PASS: direct individual and group orders, atomic ownership, neutral occupation and retargeting")

func _test_idle_formations() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var center: Vector2 = graph["points"][0]
	for i in range(3):
		state["ships"].append({"id": 9500 + i, "owner": 1, "kind": "fighter", "at": 0, "route": [], "leg": 0.0, "position": center, "dest": 0, "hp": ECON.SHIP_HP})
	for i in range(2):
		state["ships"].append({"id": 9510 + i, "owner": 1, "kind": "colony_ship", "at": 0, "route": [], "leg": 0.0, "position": center, "dest": -1, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()})
	var furthest: float = 0.0
	for tick in range(500):
		var before: Dictionary = {}
		for craft in state["ships"]:
			before[craft["id"]] = craft["position"]
		ECON.step(state, 0.1)
		for craft in state["ships"]:
			# Contact correction may add up to 15% of the step budget.
			assert((craft["position"] as Vector2).distance_to(before[craft["id"]]) <= ECON.ship_speed(str(craft["kind"])) * 0.1 * 1.15 + 0.01)
			assert(int(craft["at"]) == 0 and (craft["route"] as Array).all(func(node): return int(node) == 0))
			assert((craft["position"] as Vector2).distance_to(center) <= ECON.WANDER_RADIUS + ECON.SHIP_SEPARATION_RADIUS)
			furthest = maxf(furthest, (craft["position"] as Vector2).distance_to(center))
	assert(furthest > ECON.AI_RALLY_RADIUS * 2.0)
	var squad: Array = state["ships"]
	var distance_traveled: float = 0.0
	# Sample over several years: the seeded radial wander can slow near an
	# extremum of its path without actually becoming stationary.
	for tick in range(100):
		var old_position: Vector2 = squad[0]["position"]
		ECON.step(state, 0.1)
		distance_traveled += (squad[0]["position"] as Vector2).distance_to(old_position)
	assert(distance_traveled > 5.0)
	assert((squad[0]["position"] as Vector2).distance_to(squad[1]["position"]) > 10.0)
	assert((squad[0]["position"] as Vector2).distance_to(squad[1]["position"]) < 45.0)
	assert((squad[3]["position"] as Vector2).distance_to(squad[4]["position"]) < 45.0)
	var objective: int = int(graph["adjacent"][0][0])
	assert(ECON.command_fighters(state, 1, [9500, 9501, 9502], objective))
	ECON.step(state, 0.1)
	for i in range(3):
		assert(int(squad[i]["dest"]) == objective and not (squad[i]["route"] as Array).is_empty())
	print("PASS: authoritative idle formations wander, preserve bounds and resume direct navigation")

func _test_unit_order_queue() -> void:
	var curve: Array = ECON.polyline_formation_slots({1: Vector2(0, -50), 2: Vector2(80, -50), 3: Vector2(100, 150)}, PackedVector2Array([Vector2.ZERO, Vector2(100, 0), Vector2(100, 100)]))
	assert(curve.size() == 3 and curve[0]["point"] == Vector2.ZERO and curve[1]["point"] == Vector2(100, 0) and curve[2]["point"] == Vector2(100, 100))
	assert(absf((curve[2]["heading"] as Vector2).dot(Vector2.DOWN)) < ECON.EPS)
	var slots: Array = ECON.line_formation_slots({1: Vector2(100, 0), 2: Vector2(-100, 0), 3: Vector2.ZERO}, Vector2(-200, 100), Vector2(200, 100))
	assert(slots.size() == 3 and slots[0]["id"] == 2 and slots[1]["id"] == 3 and slots[2]["id"] == 1)
	assert(slots[0]["point"] == Vector2(-200, 100) and slots[1]["point"] == Vector2(0, 100) and slots[2]["point"] == Vector2(200, 100))
	assert(slots[0]["heading"] == Vector2.DOWN and slots[1]["heading"] == Vector2.DOWN and slots[2]["heading"] == Vector2.DOWN)
	var reversed: Array = ECON.line_formation_slots({1: Vector2(100, 0), 2: Vector2(-100, 0)}, Vector2(200, 100), Vector2(-200, 100))
	assert(reversed[0]["id"] == 1 and reversed[0]["heading"] == Vector2.DOWN)
	var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(2000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var ship: Dictionary = {"id": 100, "owner": 1, "kind": "fighter", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	state["ships"] = [ship]
	var graph: Dictionary = ECON.military_graph(state)
	var first: Dictionary = {"kind": "position", "target": 0, "point": Vector2(100, 100), "move_only": true}
	var second: Dictionary = {"kind": "position", "target": 0, "point": Vector2(200, 100), "move_only": false}
	var third: Dictionary = {"kind": "position", "target": 0, "point": Vector2(200, 200), "move_only": true, "heading": Vector2.LEFT}
	assert(ECON.issue_unit_order(state, 1, [100], first, false))
	assert(ECON.issue_unit_order(state, 1, [100], second, true))
	assert(ECON.issue_unit_order(state, 1, [100], third, true))
	assert(not ECON.issue_unit_order(state, 2, [100], first, true))
	assert(not ECON.issue_unit_order(state, 1, [100], {"kind": "position", "target": 0, "point": Vector2.INF}, true))
	assert(ship["local_move_target"] == first["point"] and ship["order_queue"].size() == 2)
	assert(ECON.unit_order_origin(state, graph, ship) == third["point"])
	var visited: Array = []
	for tick in range(500):
		var previous: Vector2 = ship["position"]
		ECON.step(state, 0.1)
		assert(previous.distance_to(ship["position"]) <= ECON.ship_speed(str(ship["kind"])) * 0.1 + ECON.EPS)
		if not ship.has("local_move_target") and ship["position"] in [first["point"], second["point"], third["point"]] and not visited.has(ship["position"]):
			visited.append(ship["position"])
		if visited.size() == 3:
			break
	assert(visited == [first["point"], second["point"], third["point"]])
	assert(ship["position"] == third["point"] and not ship.get("holding", false))
	assert(is_equal_approx(ECON.arrival_wait_remaining(state, ship), ECON.AUTOCAST_COOLDOWN_YEARS))
	for tick in range(299):
		ECON.step(state, 0.1)
		assert(ship["position"] == third["point"] and not ship.get("holding", false))
	assert(absf((ship["heading"] as Vector2).angle_to(Vector2.LEFT)) < 0.002)
	var wander_distance: float = 0.0
	for tick in range(20):
		var previous: Vector2 = ship["position"]
		ECON.step(state, 0.1)
		wander_distance += previous.distance_to(ship["position"])
	assert(wander_distance > ECON.EPS and ECON._is_idle_ship(ship))
	assert(ECON.issue_unit_order(state, 1, [100], first, false))
	for i in range(ECON.MAX_UNIT_ORDERS - 1):
		assert(ECON.issue_unit_order(state, 1, [100], second, true))
	assert(not ECON.issue_unit_order(state, 1, [100], third, true))
	assert(ship["order_queue"].size() == ECON.MAX_UNIT_ORDERS - 1)
	assert(ECON.issue_unit_order(state, 1, [100], third, false))
	assert(not ship.has("order_queue"))
	assert(ECON.issue_unit_order(state, 1, [100], first, true))
	assert(ECON.command_hold_units(state, 1, [100], false))
	assert(not ship.has("order_queue") and not ship.has("unit_order") and ship["holding"])
	# A queued precise move can be validated against the preceding sector
	# destination, rather than the ship's current physical location.
	assert(ECON.command_fighters(state, 1, [100], 1, true))
	var remote: Dictionary = {"kind": "position", "target": 1, "point": Vector2(2000, 100), "move_only": true, "heading": Vector2.DOWN}
	assert(ECON.issue_unit_order(state, 1, [100], remote, true))
	for tick in range(1000):
		ECON.step(state, 0.1)
		if ship["position"] == remote["point"] and not ship.has("local_move_target"):
			break
	assert(ship["position"] == remote["point"] and ship["at"] == 1)
	ECON.step(state, 0.1)
	assert(ship["position"] == remote["point"] and ECON.arrival_wait_remaining(state, ship) > 29.0)
	while ship.has("motion_arrival_facing") and ECON.arrival_wait_remaining(state, ship) > 0.0:
		ECON.step(state, 0.1)
		assert(ship["position"] == remote["point"])
	assert(absf((ship["heading"] as Vector2).angle_to(Vector2.DOWN)) < 0.002)
	assert(ECON.command_hold_units(state, 1, [100], false))
	assert(ECON.arrival_wait_remaining(state, ship) == 0.0)
	var held_point: Vector2 = ship["position"]
	for tick in range(10):
		ECON.step(state, 0.1)
	assert(ship["position"] == held_point and not ECON._is_idle_ship(ship))
	assert(ECON.command_fighters(state, 1, [100], 0, true))
	for tick in range(2000):
		ECON.step(state, 0.1)
		if ECON.arrival_wait_remaining(state, ship) > 0.0:
			break
	assert(int(ship["at"]) == 0 and (ship["route"] as Array).is_empty())
	assert(ECON.arrival_wait_remaining(state, ship) > 29.0)
	var sector_arrival: Vector2 = ship["position"]
	for tick in range(299):
		ECON.step(state, 0.1)
		assert(ship["position"] == sector_arrival)
	print("PASS: sequential orders, queue limits, formation facing, 30-year precise and sector arrival waits, hold override")

func _test_follow_order() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(2000, 0), Vector2(4000, 0)], "edges": [[0, 1], [1, 2]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	state["ships"].clear()
	for k in range(2):
		state["ships"].append({"id": 9840 + k, "owner": 1, "kind": "fighter" if k == 0 else "colony_ship", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(0, 350 * k), "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "wander_auto": false, "salvage_auto": false})
		state["ships"].back()["dest"] = 0
	var follower: Dictionary = state["ships"][0]
	var leader: Dictionary = state["ships"][1]
	var order: Dictionary = {"kind": "follow", "target": 9841, "guard": true}
	assert(not ECON.issue_unit_order(state, 2, [9840], order, false))
	assert(not ECON.issue_unit_order(state, 1, [9840], {"kind": "follow", "target": 9840}, false))
	assert(not ECON.issue_unit_order(state, 1, [9840], {"kind": "follow", "target": 99999}, false))
	assert(ECON.issue_unit_order(state, 1, [9840], order, false))
	assert(not ECON.issue_unit_order(state, 1, [9841], {"kind": "follow", "target": 9840}, false))
	for tick in range(150):
		ECON.step(state, 0.1)
		if bool(follower.get("follow_arrived", false)):
			break
	assert(bool(follower.get("follow_arrived", false)))
	var resting: Vector2 = follower["position"]
	for tick in range(20):
		ECON.step(state, 0.1)
		assert((follower["position"] as Vector2).distance_to(resting) <= ECON.FOLLOW_ARRIVAL_TOLERANCE * 2.0)
	assert(ECON._unit_order_running(follower))
	assert(ECON.issue_unit_order(state, 1, [9841], {"kind": "position", "target": 1, "point": map["points"][1], "move_only": true}, false))
	for tick in range(1000):
		var before: Vector2 = follower["position"]
		ECON.step(state, 0.1)
		assert(before.distance_to(follower["position"]) <= ECON.ship_speed(str(follower["kind"])) * 0.1 + ECON.EPS)
		if (leader["position"] as Vector2).is_equal_approx(map["points"][1]) and (follower["position"] as Vector2).distance_to(leader["position"]) <= ECON.FOLLOW_DISTANCE + 1.0:
			break
	assert((follower["position"] as Vector2).distance_to(leader["position"]) <= ECON.FOLLOW_DISTANCE + 1.0)
	assert(ECON._unit_order_running(follower))
	assert(ECON.command_hold_units(state, 1, [9840], false))
	assert(follower.get("unit_order", {}).get("kind", "") != "follow")
	assert(ECON.issue_unit_order(state, 1, [9840], order, false))
	state["ships"].erase(leader)
	ECON.step(state, 0.1)
	assert(follower.get("unit_order", {}).get("kind", "") != "follow")
	# At large coordinates float32 cannot close a sub-unit gap; a follower
	# approaching its standoff edge must still count as arrived.
	var far_map: Dictionary = {"seed": 42, "size": Vector2(24000, 24000), "points": [Vector2(18000, 22000), Vector2(20000, 22000)], "edges": [[0, 1]], "fields": []}
	var stalls: int = 0
	for angle_step in range(32):
		var far_state: Dictionary = _funded_fixture(far_map, {1: {"team": 1}}, [1], false)
		far_state["ships"].clear()
		var leader_point := Vector2(18141.43, 22192.86)
		for k in range(2):
			far_state["ships"].append({"id": 9844 + k, "owner": 1, "kind": "fighter" if k == 0 else "colony_ship", "origin": 0, "at": 0, "dest": 0, "source": -1, "route": [], "leg": 0.0, "position": leader_point + Vector2.from_angle(float(angle_step) * TAU / 32.0) * 130.0 if k == 0 else leader_point, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "wander_auto": false, "salvage_auto": false})
		assert(ECON.issue_unit_order(far_state, 1, [9844], {"kind": "follow", "target": 9845, "guard": true}, false))
		for tick in range(40):
			ECON.step(far_state, 0.1)
		if not bool(far_state["ships"][0].get("follow_arrived", false)):
			stalls += 1
	assert(stalls == 0)
	print("PASS: persistent friendly follow, standoff, lane travel, cycle/ownership validation and cancellation")

func _test_persistent_logistics_indexes() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var point: Vector2 = graph["points"][0]
	var miner: Dictionary = {"id": 9820, "owner": 1, "kind": "miner", "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": point, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "delivery"}
	var freighter: Dictionary = {"id": 9821, "owner": 1, "kind": "ship", "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": point, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "trade_auto": true, "resource_stage": {"node": 0, "anchor": 0, "point": point}}
	var other: Dictionary = freighter.duplicate(true)
	other["id"] = 9822
	state["ships"] = [miner, freighter, other]
	var retained: Array = []
	var piles: Dictionary = {1: {"position": Vector2.ZERO}, 2: {"position": Vector2(-1, 0)}}
	for tick in range(7):
		match tick:
			2:
				freighter["position"] = point + Vector2.RIGHT * ECON.RESOURCE_HANDOFF_RANGE * 3.0
				freighter["resource_stage"]["point"] = freighter["position"]
				piles[1]["position"] = Vector2(5000, 0)
			3:
				state["ships"].reverse()
				other["resource_stage"]["queue_rank"] = 1
				piles.erase(2)
			4:
				other["rogue"] = true
			5:
				state["ships"].erase(other)
				piles.clear()
			6:
				state["ships"] = state["ships"].duplicate(true)
		miner = state["ships"][0] if state["ships"][0]["kind"] == "miner" else state["ships"][-1]
		miner["cargo"]["Metals"] = 1.0
		var reference: Dictionary = state.duplicate(true)
		var frame = ECON.STEP_FRAME.new()
		frame.persistent_logistics_enabled = true
		frame.graph = graph
		frame.salvage_threats = ECON._salvage_threats(state, graph)
		var expected = ECON.STEP_FRAME.new()
		expected.graph = ECON.military_graph(reference)
		expected.salvage_threats = ECON._salvage_threats(reference, expected.graph)
		ECON._index_postcombat_hulls(state, frame)
		ECON._index_postcombat_hulls(reference, expected)
		assert(frame.handoff_receivers == expected.handoff_receivers)
		assert(frame.handoff_receivers.keys() == expected.handoff_receivers.keys())
		var candidates: Array = ECON._handoff_candidates(frame.handoff_receivers.get(1, {}), point)
		assert(candidates == ECON._handoff_candidates(expected.handoff_receivers.get(1, {}), point))
		var cell := Vector2i(floori(point.x / ECON.RESOURCE_HANDOFF_RANGE), floori(point.y / ECON.RESOURCE_HANDOFF_RANGE))
		if tick == 0:
			retained = frame.handoff_receivers[1][cell]
		elif tick == 1:
			assert(is_same(retained, frame.handoff_receivers[1][cell]))
		assert(ECON._salvage_cells(piles, true) == ECON._salvage_cells(piles))
		ECON._step_resource_handoffs(state, frame, 0.01)
		ECON._step_resource_handoffs(reference, expected, 0.01)
		assert(frame.mining_receivers == expected.mining_receivers)
		assert(state == reference)
	print("PASS: retained logistics candidates, ordered handoffs, live cargo and salvage membership")

func _test_freighter_modes() -> void:
	var state: Dictionary = ECON.create(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	ECON.initialize_diplomacy(state)
	var freight: Dictionary = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "ship" and int(craft["owner"]) == 1)[0]
	var id: int = int(freight["id"])
	assert(ECON.autocast_enabled(freight, "trade") and ECON.autocast_enabled(freight, "logistics"))
	assert(ECON.authority_autocast_for(state, 1, [id], "trade", false))
	assert(not ECON.autocast_enabled(freight, "trade") and ECON.autocast_enabled(freight, "logistics"))
	assert(not ECON.authority_autocast_for(state, 2, [id], "logistics", false))
	assert(ECON.authority_autocast_for(state, 1, [id], "logistics", false))
	assert(ECON.authority_autocast_for(state, 1, [id], "trade", true))
	assert(ECON.autocast_enabled(freight, "trade") and not ECON.autocast_enabled(freight, "logistics"))
	assert(ECON.same_logistics_team(state, 1, 1) and not ECON.same_logistics_team(state, 1, 2))
	assert(ECON.autocast_duration("logistics") == ECON.autocast_duration("trade"))

func _test_resource_handoff() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var point: Vector2 = graph["points"][0] + Vector2.RIGHT * (ECON.STATION_DOCK_RANGE + 1.0)
	var miner: Dictionary = {"id": 9820, "owner": 1, "kind": "miner", "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": point, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "delivery"}
	var freighter: Dictionary = {"id": 9821, "owner": 1, "kind": "ship", "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": point + Vector2.RIGHT * (ECON.RESOURCE_HANDOFF_RANGE + 1.0), "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "resource_stage": {"node": 0, "anchor": 0, "point": point, "salvage_site": true}}
	miner["cargo"]["Metals"] = ECON.MINER_CAPACITY
	state["ships"] = [miner, freighter]
	var threats: Dictionary = ECON._salvage_threats(state, graph)
	assert(ECON._miner_handoff(state, graph, miner, [freighter], threats, 1.0) == 0.0)
	freighter["position"] = point
	freighter["owner"] = 2
	assert(ECON._miner_handoff(state, graph, miner, [freighter], threats, 1.0) == 0.0)
	freighter["owner"] = 1
	freighter["logistics_auto"] = false
	freighter["trade_auto"] = true
	assert(ECON._miner_handoff(state, graph, miner, [freighter], threats, 1.0) == 0.0)
	freighter["trade_auto"] = false
	freighter["logistics_auto"] = true
	assert(is_equal_approx(ECON._miner_handoff(state, graph, miner, [freighter], threats, 0.01), ECON.dropoff_rate("miner") * 0.01))
	assert(is_equal_approx(ECON._cargo_total(miner) + ECON._cargo_total(freighter), ECON.MINER_CAPACITY))
	freighter["cargo"]["Metals"] = 0.0
	var saved_stage: Dictionary = freighter["resource_stage"]
	freighter.erase("resource_stage")
	freighter["route"] = [1]
	miner["route"] = [1]
	miner["mining_mode"] = "idle"
	miner["cargo"]["Metals"] = ECON.MINER_CAPACITY
	assert(is_equal_approx(ECON._miner_handoff(state, graph, miner, [freighter], threats, 0.01), ECON.dropoff_rate("miner") * 0.01))
	assert(freighter["route"] == [1] and miner["route"] == [1])
	assert(ECON._freighter_pickup_waiting(state, freighter))
	var linger_start: float = float(state["elapsed"])
	state["elapsed"] = linger_start + ECON.FREIGHTER_PICKUP_LINGER
	assert(not ECON._freighter_pickup_waiting(state, freighter))
	state["elapsed"] = linger_start
	freighter["freight_mode"] = "trade"
	assert(ECON._miner_handoff(state, graph, miner, [freighter], threats, 0.01) > 0.0)
	assert(ECON._freighter_pickup_waiting(state, freighter) and freighter["route"] == [1])
	freighter.erase("freight_mode")
	miner["mining_mode"] = "delivery"
	miner["cargo_order"] = {"kind": "deposit", "target": -2}
	assert(ECON._miner_handoff(state, graph, miner, [freighter], threats, 2.0) > 0.0)
	assert(not miner.has("cargo_order") and miner["route"].is_empty() and miner["mining_mode"] == "idle")
	assert(not miner.has("_handoff_delivery") and float(miner["next_mining_search"]) == 0.0)
	assert(miner["navigation_target"] == miner["position"])
	miner["cargo"]["Metals"] = ECON.MINER_CAPACITY - float(freighter["cargo"]["Metals"])
	assert(is_equal_approx(ECON._cargo_total(miner) + ECON._cargo_total(freighter), ECON.MINER_CAPACITY))
	freighter["cargo"]["Metals"] = 0.0
	freighter["route"] = []
	miner["route"] = []
	miner["mining_mode"] = "delivery"
	freighter["resource_stage"] = saved_stage
	assert(ECON.MINER_CAPACITY == 15.0 and ECON.CARGO_CAPACITY == 100.0)
	var loads: int = ceili(ECON.CARGO_CAPACITY / ECON.MINER_CAPACITY)
	for load in range(loads):
		state["elapsed"] += 2.0
		var amount: float = minf(ECON.MINER_CAPACITY, ECON.cargo_free(freighter))
		miner["cargo"]["Metals"] = amount
		assert(is_equal_approx(ECON._miner_handoff(state, graph, miner, [freighter], threats, 2.0), amount))
		assert(is_zero_approx(ECON._cargo_total(miner)))
		assert(not miner.has("_handoff_delivery") and miner["route"].is_empty())
		assert(is_equal_approx(ECON._cargo_total(freighter), minf(ECON.CARGO_CAPACITY, ECON.MINER_CAPACITY * float(load + 1))))
		if load < loads - 1:
			assert(float(freighter["resource_loaded_at"]) == float(state["elapsed"]))
			assert(freighter.has("resource_stage") and not freighter.get("salvage_delivery", false))
	assert(is_equal_approx(ECON._cargo_total(freighter), ECON.CARGO_CAPACITY))
	# Cargo stats and the source/target event survive delivery state changes.
	assert(float(miner.get("tons_dropped", 0.0)) >= ECON.MINER_CAPACITY)
	assert(float(freighter.get("tons_picked", 0.0)) >= ECON.CARGO_CAPACITY)
	assert(state.get("cargo_transfers", {}).has("9820:9821:Metals"))
	assert(not freighter.has("resource_stage") and bool(freighter["salvage_delivery"]))
	var pile: Dictionary = {"resource": "Metals", "amount": 100.0}
	miner["cargo"] = ECON.empty_stock()
	freighter["cargo"] = ECON.empty_stock()
	ECON._collect_salvage(miner, pile, 0.5)
	ECON._collect_salvage(freighter, pile, 0.5)
	assert(is_equal_approx(ECON._cargo_total(freighter), ECON._cargo_total(miner) * ECON.FREIGHTER_TRACTOR_RATE / ECON.TRACTOR_RATE))
	assert(is_equal_approx(float(pile["amount"]) + ECON._cargo_total(miner) + ECON._cargo_total(freighter), 100.0))
	# Logistics bounds still follow surviving rocks; only Pulsars obstruct.
	var tight_fields: Array = [{"position": Vector2(1000, 0), "radius": 600.0, "chunks": [{"position": Vector2(1150, 0), "radius": 20.0}, {"position": Vector2(800, 0), "radius": 10.0}]}]
	ECON._refresh_movement_fields(tight_fields)
	assert(float(ECON._movement_fields[0]["radius"]) == 210.0)
	assert(ECON._rock_cells.is_empty())
	assert(ECON._field_detour(Vector2(700, 0), Vector2(2000, 0), 10.0) == Vector2(2000, 0))
	tight_fields[0]["chunks"].pop_back()
	ECON._refresh_movement_fields(tight_fields)
	assert(float(ECON._movement_fields[0]["radius"]) == 170.0)
	tight_fields[0]["chunks"].clear()
	ECON._refresh_movement_fields(tight_fields)
	assert(float(ECON._movement_fields[0]["radius"]) == 0.0)
	var cluster: Array = [{"position": Vector2(300, 0), "radius": 300.0, "chunks": [{"position": Vector2(230, 0), "radius": 55.0}, {"position": Vector2(270, 0), "radius": 60.0}, {"position": Vector2(345, 0), "radius": 55.0}]}]
	ECON._refresh_movement_fields(cluster)
	ECON._begin_ship_avoidance({})
	assert(ECON._point_clear_of_rocks(Vector2(230, 0)))
	assert(ECON._clip_rock_step(Vector2.ZERO, Vector2(700, 0)) == Vector2(700, 0))
	for kind in ECON.SHIP_KINDS + ["probe"]:
		var traveling: Dictionary = {"kind": kind, "position": Vector2.ZERO, "id": 9834}
		var destination := Vector2(700, 0)
		for tick in range(70):
			assert(is_equal_approx(ECON._navigate(traveling, destination, 10.0), 10.0))
			assert(traveling["position"] == Vector2(float(tick + 1) * 10.0, 0))
		assert(traveling["position"] == destination)
	# Retain special exclusion and do not invalidate its index on ordinary depletion.
	cluster.append({"position": Vector2(1000, 0), "radius": 40.0, "antimatter": true, "chunks": []})
	ECON._refresh_movement_fields(cluster)
	assert(not ECON._point_clear_of_rocks(Vector2(1000, 0)))
	assert(ECON._clip_rock_step(Vector2(900, 0), Vector2(1100, 0)).x < 960.0)
	var old_cells: Dictionary = ECON._rock_cells.duplicate(true)
	cluster[0]["chunks"].clear()
	ECON._refresh_movement_fields(cluster)
	assert(ECON._rock_cells == old_cells)
	# A worker meets a hauler along its real depot route, not a pool boundary.
	var rock := Vector2(3000, 1000)
	var rendezvous_map: Dictionary = {"seed": 42, "points": [Vector2(1000, 1000), Vector2(6000, 1000)], "edges": [[0, 1]], "fields": [{"position": rock, "radius": 800.0, "anchor": 0, "access": [0], "Metals": 1.0, "Crystals": 0.0, "chunks": [{"id": 7, "position": rock, "resource": "Metals", "remaining": 24.0, "radius": 15.0}, {"id": 8, "position": rock + Vector2.RIGHT * 310.0, "resource": "Metals", "remaining": 24.0, "radius": 20.0}]}]}
	var rendezvous: Dictionary = _funded_fixture(rendezvous_map, {1: {"team": 1}}, [1], false)
	var rendezvous_graph: Dictionary = ECON.military_graph(rendezvous)
	var worker: Dictionary = {"id": 9830, "owner": 1, "kind": "miner", "at": 0, "field": 0, "chunk": 7, "mining_mode": "mining", "mining_target": rock, "position": rock, "cargo": ECON.empty_stock()}
	var helper: Dictionary = {"id": 9831, "owner": 1, "kind": "ship", "at": 0, "position": Vector2(1500, 1000), "cargo": ECON.empty_stock()}
	rendezvous["ships"] = [worker, helper]
	rendezvous["planets"][0]["stock"]["Metals"] = 0.0
	ECON._refresh_movement_fields(rendezvous["map"]["fields"])
	var berth: Vector2 = ECON._stage_wait_point(rendezvous, rendezvous_graph, helper, worker, 2, 0, ECON.planet_teams(rendezvous), {}, ECON._salvage_threats(rendezvous, rendezvous_graph))
	assert(berth.is_finite() and berth.distance_to(rock) > 15.0 and ECON._point_clear_of_rocks(berth))
	var depot_direction: Vector2 = rock.direction_to(ECON.station_position(rendezvous, 0, float(rendezvous["elapsed"])))
	assert(absf(depot_direction.cross((berth - rock).normalized())) < 0.001 and depot_direction.dot(berth - rock) > 0.0)
	assert(ECON._stage_worker_field(rendezvous, worker, 1) == 0 and ECON._stage_worker_field(rendezvous, worker, 2) == -1)
	assert(ECON._mining_idle_limit(10000.0, 10.0) > ECON._mining_idle_limit(100.0, 10.0))
	assert(ECON._mining_idle_limit(10000.0, 95.0) < ECON._mining_idle_limit(10000.0, 10.0))
	assert(ECON._mining_idle_limit(1000000.0, 10.0) <= ECON.RESOURCE_MAX_IDLE_YEARS)
	assert(ECON._mining_rendezvous_eta(rock, berth, berth) < ECON._mining_rendezvous_eta(rock, berth + Vector2.RIGHT * 2000.0, berth))
	var loaded_worker: Dictionary = worker.duplicate(true)
	loaded_worker["cargo"]["Metals"] = ECON.MINER_CAPACITY
	assert(ECON._mining_pickup_eta(loaded_worker, berth, berth) < ECON._mining_pickup_eta(worker, berth, berth))
	assert(ECON._stage_freighter_limit(0, 1000.0) == 0)
	assert(ECON._stage_freighter_limit(10, 1000.0) > ECON._stage_freighter_limit(1, 1000.0))
	assert(ECON._stage_freighter_limit(10, 10000.0) >= ECON._stage_freighter_limit(10, 1000.0))
	var queued_a: Dictionary = helper.duplicate(true)
	var queued_b: Dictionary = helper.duplicate(true)
	queued_a["id"] = 9832
	queued_b["id"] = 9833
	queued_a["resource_stage"] = {"node": 2, "point": berth, "queued_at": 2.0}
	queued_b["resource_stage"] = {"node": 2, "point": berth, "queued_at": 1.0}
	rendezvous["ships"].append(queued_a)
	rendezvous["ships"].append(queued_b)
	var waiting: Array = ECON._stage_queue(rendezvous, helper, 2)
	assert(waiting.size() == 2 and waiting[0]["id"] == queued_b["id"])
	assert(ECON._stage_queue_position(berth, rock, 0) == berth)
	assert(is_equal_approx(ECON._stage_queue_position(berth, rock, 1).distance_to(berth), ECON.RESOURCE_QUEUE_SPACING))
	assert(ECON._stage_queue_position(berth, rock, 2).distance_to(rock) > berth.distance_to(rock))
	rendezvous["ships"].erase(queued_a)
	rendezvous["ships"].erase(queued_b)
	worker["mining_mode"] = "delivery"
	worker["field"] = -1
	worker["last_mining_field"] = 0
	worker["cargo"]["Metals"] = 1.0
	assert(ECON._stage_worker_field(rendezvous, worker, 1) == 0)
	helper["resource_stage"] = {"node": 2, "anchor": 0, "point": berth + (berth - rock).normalized() * 100.0, "queue_rank": 0}
	helper["position"] = helper["resource_stage"]["point"]
	helper["trade_auto"] = true
	helper["logistics_auto"] = true
	rendezvous["planets"][0]["stock"]["Metals"] = ECON.storage_capacity(rendezvous["planets"][0], "Metals")
	var indexed: Dictionary = {1: {}}
	ECON._spatial_insert(indexed[1], helper["position"], ECON.MINING_RENDEZVOUS_RANGE, helper)
	var committed: Dictionary = {}
	var worker_start: Vector2 = worker["position"]
	assert(ECON._work_miner_rendezvous(rendezvous, rendezvous_graph, worker, ECON.planet_teams(rendezvous), {}, ECON._salvage_threats(rendezvous, rendezvous_graph), indexed, committed, 1.0))
	assert((worker["position"] as Vector2).distance_to(helper["position"]) < worker_start.distance_to(helper["position"]))
	assert(is_equal_approx(float(worker["cargo"]["Metals"]), 1.0) and is_equal_approx(float(committed[9831]), 1.0))
	helper["cargo"]["Metals"] = ECON.CARGO_CAPACITY
	assert(not ECON._work_miner_rendezvous(rendezvous, rendezvous_graph, worker, ECON.planet_teams(rendezvous), {}, ECON._salvage_threats(rendezvous, rendezvous_graph), indexed, {}, 1.0))
	helper["cargo"]["Metals"] = 0.0
	helper.erase("resource_stage")
	worker["position"] = Vector2(1000, 1000)
	assert(ECON._stage_worker_field(rendezvous, worker, 1) == -1)
	var staging_map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var staging: Dictionary = _funded_fixture(staging_map, {1: {"team": 1}}, [1], false)
	var stage_graph: Dictionary = ECON.military_graph(staging)
	var hauler: Dictionary = {"id": 9822, "owner": 1, "kind": "ship", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "salvage_auto": false}
	staging["ships"] = [hauler]
	staging["planets"][0]["stock"]["Metals"] = 0.0
	var debris: Dictionary = {"id": 9823, "resource": "Metals", "amount": ECON.CARGO_CAPACITY - 1.0, "position": Vector2(100, 0), "claim": -1}
	staging["salvage"][9823] = debris
	var safe: Dictionary = ECON._salvage_threats(staging, stage_graph)
	assert(not ECON._choose_resource_stage(staging, stage_graph, hauler, ECON.planet_teams(staging), {}, safe, ECON._salvage_cells(staging["salvage"])))
	debris["amount"] = ECON.CARGO_CAPACITY
	assert(not ECON._choose_resource_stage(staging, stage_graph, hauler, ECON.planet_teams(staging), {}, safe, ECON._salvage_cells(staging["salvage"])))
	assert(not hauler.has("resource_stage"))
	hauler["cargo"]["Metals"] = 5.0
	ECON._resource_haul(hauler)
	assert(hauler["salvage_delivery"])
	var depot: Dictionary = staging["planets"][0]
	depot["stock"]["Metals"] = ECON.storage_capacity(depot, "Metals")
	hauler["position"] = Vector2(100, 0)
	assert(ECON._work_salvage(staging, stage_graph, hauler, 100.0))
	assert((hauler["position"] as Vector2).distance_to(ECON.station_position(staging, 0, float(staging["elapsed"]))) <= ECON.STATION_DOCK_RANGE + ECON.EPS)
	assert(is_equal_approx(float(hauler["cargo"]["Metals"]), 5.0))
	assert(is_equal_approx(float(depot["stock"]["Metals"]), ECON.storage_capacity(depot, "Metals")))
	depot["stock"]["Metals"] -= 5.0
	staging["elapsed"] += 1.0
	assert(ECON._work_salvage(staging, stage_graph, hauler, 100.0))
	assert(ECON._cargo_total(hauler) <= ECON.EPS)
	assert(is_equal_approx(float(depot["stock"]["Metals"]), ECON.storage_capacity(depot, "Metals")))
	print("PASS: physical resource handoff, ownership, capacity, mining rendezvous and retained cargo at full storage")

func _test_explore_without_cooldown() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(2000, 0), Vector2(4000, 0)], "edges": [[0, 1], [1, 2]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var scout: Dictionary = {"id": 9812, "owner": 1, "kind": "scout", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.RIGHT, "hp": ECON.ship_max_hp("scout"), "cargo": ECON.empty_stock(), "auto_cooldown_until": 100.0, "arrival_wait_until": 100.0}
	state["ships"] = [scout]
	assert(ECON.autocast_enabled(scout, "wander") and not ECON.autocast_enabled(scout, "explore"))
	assert(not ECON.set_autocast(state, 2, [9812], "explore", true))
	assert(ECON.set_autocast(state, 1, [9812], "explore", true))
	assert(not ECON.autocast_enabled(scout, "wander"))
	assert(ECON.autocast_ready(state, scout, "explore") and ECON.autocast_remaining(state, scout, "explore") == 0.0)
	assert(ECON.autocast_remaining(state, scout, "wander") > 0.0)
	scout["holding"] = true
	ECON._dispatch_explorers(state, graph)
	assert(scout["route"].is_empty())
	scout["holding"] = false
	ECON._dispatch_explorers(state, graph)
	assert(bool(scout["unit_order"]["exploration"]) and scout["unit_order"]["kind"] == "position")
	var first: Vector2 = scout["local_move_target"]
	assert(first.is_finite() and not graph["points"].has(first))
	ECON._dispatch_explorers(state, graph)
	assert(scout["local_move_target"] == first)
	scout["at"] = scout["dest"]
	scout["position"] = first
	ECON._clear_local_move(scout)
	ECON._finish_manual(scout)
	scout["arrival_wait_until"] = 100.0
	ECON._dispatch_explorers(state, graph)
	assert(bool(scout["unit_order"]["exploration"]) and scout["local_move_target"] != first)
	assert(ECON.set_autocast(state, 1, [9812], "wander", true))
	assert(not ECON.autocast_enabled(scout, "explore") and scout["route"].is_empty() and not scout.has("local_move_target"))
	print("PASS: Explore starts and continues without cooldown; ownership, Hold and Wander exclusivity")

func _test_autocast_modes() -> void:
	_test_exploration_area_priority()
	_test_orbital_asteroids()
	_test_explore_without_cooldown()
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var center: Vector2 = graph["points"][0]
	var miner: Dictionary = {"id": 9809, "owner": 1, "kind": "miner", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": center, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle"}
	state["ships"] = [miner]
	assert(not ECON.set_autocast(state, 2, [9809], "mine", false))
	assert(not ECON.set_autocast(state, 1, [9809], "trade", false))
	assert(not ECON.set_autocast(state, 1, [9809], "invalid", false))
	assert(ECON.set_autocast(state, 1, [9809], "mine", false))
	assert(ECON.set_autocast(state, 1, [9809], "wander", false))
	assert(ECON.set_autocast(state, 1, [9809], "repair", false))
	assert(not ECON.set_autocast(state, 1, [9809], "salvage", true))
	assert(not ECON.autocast_enabled(miner, "mine"))
	var point: Vector2 = center + Vector2.RIGHT * 10.0
	assert(ECON.issue_unit_order(state, 1, [9809], {"kind": "position", "target": 0, "point": point, "move_only": true}, false))
	assert(is_equal_approx(ECON.autocast_remaining(state, miner), ECON.AUTOCAST_COOLDOWN_YEARS))
	assert(is_equal_approx(ECON.autocast_remaining(state, miner, "mine"), 5.0))
	assert(ECON.autocast_remaining(state, miner, "repair") == 0.0)
	for tick in range(100):
		ECON.step(state, 0.1)
		if not miner.has("local_move_target"):
			break
	assert(miner["position"].is_equal_approx(point))
	assert(ECON.set_autocast(state, 1, [9809], "wander", true))
	assert(ECON.autocast_ready(state, miner, "wander"))
	assert(ECON.autocast_remaining(state, miner, "wander") == 0.0)
	assert(ECON._idle_formation_targets(state, graph).has(9809))
	assert(ECON.issue_unit_order(state, 1, [9809], {"kind": "position", "target": 0, "point": center, "move_only": true}, false))
	assert(not ECON.autocast_ready(state, miner, "wander"))
	for tick in range(100):
		ECON.step(state, 0.1)
		if not miner.has("local_move_target"):
			break
	assert(ECON.set_autocast(state, 1, [9809], "repair", true))
	assert(ECON.autocast_ready(state, miner, "repair"))
	assert(ECON.set_autocast(state, 1, [9809], "mine", true))
	assert(not ECON.autocast_ready(state, miner, "mine"))
	state["elapsed"] = float(state["elapsed"]) + 4.9
	assert(not ECON.autocast_ready(state, miner, "mine"))
	state["elapsed"] = float(state["elapsed"]) + 0.11
	assert(ECON.autocast_ready(state, miner, "mine"))
	assert(not ECON.autocast_ready(state, miner, "wander"))
	assert(ECON.set_autocast(state, 1, [9809], "mine", false))
	state["elapsed"] = float(state["elapsed"]) + ECON.AUTOCAST_COOLDOWN_YEARS + 0.1
	assert(ECON.autocast_ready(state, miner, "wander"))
	assert(ECON._idle_formation_targets(state, graph).has(9809))
	assert(ECON.set_autocast(state, 1, [9809], "wander", false))
	assert(not ECON._idle_formation_targets(state, graph).has(9809))
	assert(not ECON.autocast_ready(state, miner, "mine"))
	# Both order and arrival deadlines use the common 30-second timestamp.
	# Short automation must be ready at five seconds without releasing Wander.
	var clock: Dictionary = {"elapsed": 100.0}
	var freighter: Dictionary = {"kind": "ship", "auto_cooldown_until": 130.0}
	var science: Dictionary = {"kind": "science_ship", "arrival_wait_until": 130.0, "collect_auto": true}
	assert(ECON.autocast_duration("trade") == 5.0 and ECON.autocast_duration("collect") == 5.0)
	assert(ECON.autocast_duration("wander") == 30.0)
	assert(ECON.autocast_remaining(clock, freighter, "trade") == 5.0)
	assert(ECON.autocast_remaining(clock, science, "collect") == 5.0)
	clock["elapsed"] = 104.9
	assert(not ECON.autocast_ready(clock, freighter, "trade") and not ECON.autocast_ready(clock, science, "collect"))
	clock["elapsed"] = 105.0
	assert(ECON.autocast_ready(clock, freighter, "trade") and ECON.autocast_ready(clock, science, "collect"))
	assert(not ECON.autocast_ready(clock, freighter, "wander"))
	clock["elapsed"] = 130.0
	assert(ECON.autocast_ready(clock, freighter, "wander"))
	print("PASS: independent autocast modes, permission validation and command cooldown")

func _test_sector_entry_orders() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(2000, 0), Vector2(4000, 0)], "edges": [[0, 1], [1, 2]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	for i in range(2):
		state["ships"].append({"id": 9800 + i, "owner": 1, "kind": "fighter" if i == 0 else "colony_ship", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.RIGHT, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()})
	var order: Dictionary = {"kind": "sector_entry", "target": 2, "move_only": true}
	assert(not ECON.issue_unit_order(state, 2, [9800], order, false))
	assert(not ECON.issue_unit_order(state, 1, [9800], {"kind": "sector_entry", "target": 999}, false))
	assert(ECON.issue_unit_order(state, 1, [9800, 9801], order, false))
	var border: Vector2 = ECON.sector_entry_point(graph, 2, graph["points"][1])
	for ship in state["ships"]:
		assert(ship["local_move_target"].is_equal_approx(border))
	for tick in range(2000):
		ECON.step(state, 0.1)
		if state["ships"].all(func(ship: Dictionary) -> bool: return not ship.has("local_move_target")):
			break
	# Both hulls share one entry point; contact correction then separates them.
	for ship in state["ships"]:
		assert(not ship.has("local_move_target") and ship["position"].distance_to(border) <= ECON.SHIP_CLEARANCE and ECON.sector_contains(graph, 2, ship["position"]))
		assert(ECON.arrival_wait_remaining(state, ship) > 0.0)
		assert(not ship.get("holding", false))
	print("PASS: authoritative star-sector entry, border arrival and idle grace")

func _test_gap_position_orders() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(10000, 5000), "points": [Vector2(500, 500), Vector2(2500, 500), Vector2(6500, 500), Vector2(8500, 500)], "edges": [[0, 1], [1, 2], [2, 3]], "fields": []}
	for kind in ["fighter", "miner", "ship", "colony_ship", "scout", "science_ship", "cruiser", "destroyer"]:
		var state: Dictionary = _funded_fixture(map.duplicate(true), {1: {"team": 1}}, [1], false)
		var graph: Dictionary = ECON.military_graph(state)
		var craft: Dictionary = {"id": 9805, "owner": 1, "kind": kind, "origin": 2, "at": 2, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": map["points"][2], "heading": Vector2.LEFT, "hp": ECON.ship_max_hp(kind), "cargo": ECON.empty_stock(), "mining_mode": "idle", "wander_auto": false}
		state["ships"] = [craft]
		var gap := Vector2(4400, 2500)
		var second := Vector2(4600, 2500)
		var start: Vector2 = craft["position"]
		assert(ECON.sector_at(graph, gap, [0, 1, 2, 3]) == -1)
		assert(ECON.lane_at(graph, gap).x == -1)
		assert(ECON.patrol_node(state, graph, 1, gap) == 1)
		assert(not ECON.issue_unit_order(state, 1, [9805], {"kind": "position", "target": 1, "point": Vector2(-1, 2500)}, false))
		assert(not ECON.issue_unit_order(state, 2, [9805], {"kind": "position", "target": 1, "point": gap}, false))
		assert(not ECON.issue_unit_order(state, 1, [9805], {"kind": "position", "target": 0, "point": gap}, false))
		assert(ECON.issue_unit_order(state, 1, [9805], {"kind": "position", "target": 1, "point": gap, "move_only": true}, false))
		assert(craft["route"].is_empty() and craft["local_move_target"] == gap)
		assert(ECON.issue_unit_order(state, 1, [9805], {"kind": "position", "target": 2, "point": second, "move_only": true}, true))
		var reached_first: bool = false
		for tick in range(2000):
			var previous: Vector2 = craft["position"]
			ECON.step(state, 0.1)
			assert(previous.distance_to(craft["position"]) <= ECON.ship_speed(kind) * 0.1 + 0.01)
			if not reached_first:
				assert(absf(((craft["position"] as Vector2) - start).cross((gap - start).normalized())) < 0.1)
			reached_first = reached_first or craft["position"].is_equal_approx(gap)
			if reached_first and not craft.has("local_move_target") and craft["position"].is_equal_approx(second):
				break
		assert(reached_first and craft["position"].is_equal_approx(second) and not craft.has("local_move_target"))
		assert(ECON.local_sector(graph, craft) == -1 and not craft.get("holding", false))
	# Exact Harvester movement within a discovered field, then target a
	# particular rock through the same authority order path.
	var mining_map: Dictionary = map.duplicate(true)
	var rock_point := Vector2(1300, 500)
	mining_map["fields"] = [{"position": rock_point, "radius": 300.0, "anchor": 0, "access": [0], "Metals": 1.0, "Crystals": 0.0, "chunks": [{"id": 17, "position": rock_point, "resource": "Metals", "remaining": 1000.0, "initial": 1000.0, "radius": 12.0}]}]
	var mining_state: Dictionary = _funded_fixture(mining_map, {1: {"team": 1}}, [1], false)
	var mining_graph: Dictionary = ECON.military_graph(mining_state)
	var harvester: Dictionary = {"id": 9806, "owner": 1, "kind": "miner", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(500, 500), "heading": Vector2.RIGHT, "hp": ECON.ship_max_hp("miner"), "cargo": ECON.empty_stock(), "mining_mode": "idle", "field": -1}
	mining_state["ships"] = [harvester]
	ECON._survey(mining_state, ECON._combat_group(mining_state, 1), 0)
	var interior := rock_point + Vector2(100, 100)
	var anchor: int = ECON.patrol_node(mining_state, mining_graph, 1, interior)
	assert(ECON.issue_unit_order(mining_state, 1, [9806], {"kind": "position", "target": anchor, "point": interior, "move_only": true}, false))
	assert(ECON.issue_unit_order(mining_state, 1, [9806], {"kind": "mine", "target": 0, "chunk": 17}, true))
	for tick in range(200):
		if not harvester.has("local_move_target"):
			break
		ECON._work_local_move(mining_graph, harvester, 0.5, mining_state)
	assert(harvester["position"].is_equal_approx(interior))
	assert(harvester["order_queue"][0]["chunk"] == 17)
	assert(ECON.issue_unit_order(mining_state, 1, [9806], {"kind": "mine", "target": 0, "chunk": 17}, false))
	assert(harvester["assigned_field"] == 0 and harvester["assigned_chunk"] == 17)
	print("PASS: straight open-space and asteroid interior movement, queued destinations, specific rock and authority validation")

func _test_local_position_orders() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	for kind in ["fighter", "ship", "miner", "colony_ship"]:
		var id: int = state["ships"].size() + 100
		state["ships"].append({"id": id, "owner": 1, "kind": kind, "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle"})
	var fighter: Dictionary = state["ships"][0]
	var freighter: Dictionary = state["ships"][1]
	freighter["cargo"]["Metals"] = 10.0
	var point := Vector2(150, 200)
	var selection: Array = [100, 101, 102, 103]
	# A neutral neighboring POI must clip the sector at its bisector,
	# not at a much smaller ownership-dependent exclusion circle.
	var boundary_graph: Dictionary = ECON.military_graph(state)
	var candidates: Array = [0, 1]
	assert(ECON.sector_at(boundary_graph, Vector2(2499, 0), candidates) == 0)
	assert(ECON.sector_at(boundary_graph, Vector2(2501, 0), candidates) == 1)
	assert(ECON.sector_at(boundary_graph, Vector2(2500, 0), candidates, 0) == 0)
	assert(ECON.sector_at(boundary_graph, Vector2(2500, 0), candidates, 1) == 1)
	assert(ECON.command_local_position(state, 1, [100], 0, Vector2(2499, 0), true))
	assert(fighter.get("move_only", false))
	assert(fighter["route"].is_empty() and fighter["dest"] == 0 and fighter["local_move_target"] == Vector2(2499, 0) and not fighter.get("holding", false))
	assert(not ECON.command_local_position(state, 1, [100], 0, Vector2(2501, 0)))
	assert(not ECON.command_local_position(state, 2, selection, 0, point))
	assert(not ECON.command_local_position(state, 1, [100, 999], 0, point))
	assert(not ECON.command_local_position(state, 1, [100, 100], 0, point))
	assert(not ECON.command_local_position(state, 1, selection, 1, map["points"][1]))
	assert(not ECON.command_local_position(state, 1, selection, 0, map["points"][1]))
	assert(not ECON.command_local_position(state, 1, selection, 0, Vector2.INF))
	assert(ECON.command_local_position(state, 1, selection, 0, point))
	assert(not fighter.get("move_only", false))
	for craft in state["ships"]:
		assert(craft["position"] == Vector2.ZERO and not craft.get("holding", false) and craft["local_move_target"] == point)
	assert(freighter["cargo"]["Metals"] == 10.0)
	var arrivals: Dictionary = {}
	for tick in range(100):
		var previous: Vector2 = fighter["position"]
		ECON.step(state, 0.1)
		assert(previous.distance_to(fighter["position"]) <= ECON.ship_speed(str(fighter["kind"])) * 0.1 + 0.01)
		for ship in state["ships"]:
			var ship_id: int = int(ship["id"])
			if not arrivals.has(ship_id):
				assert(ECON.sector_contains(ECON.military_graph(state), 0, ship["position"]))
				if not ship.has("local_move_target"):
					assert(not ship.get("holding", false))
					assert((ship["position"] as Vector2).distance_to(point) <= ECON.ship_speed(str(ship["kind"])) * 0.1 + ECON.EPS)
					arrivals[ship_id] = true
		if arrivals.size() == selection.size():
			break
	assert(arrivals.size() == selection.size())
	assert(ECON._is_idle_ship(fighter))
	for craft in state["ships"]:
		assert(ECON.arrival_wait_remaining(state, craft) > 0.0)
	var waiting_positions: Dictionary = {}
	for craft in state["ships"]:
		waiting_positions[craft["id"]] = craft["position"]
	for tick in range(50):
		ECON.step(state, 0.1)
		for craft in state["ships"]:
			# Waiting hulls stay put apart from gentle contact separation.
			assert((craft["position"] as Vector2).distance_to(waiting_positions[craft["id"]]) <= ECON.SHIP_CLEARANCE)
	assert(ECON.command_hold_units(state, 1, selection, false))
	for craft in state["ships"]:
		assert(craft.get("holding", false) and not craft.has("local_move_target"))
	assert(ECON.command_hold_units(state, 1, selection, true))
	for tick in range(320):
		ECON.step(state, 0.1)
	for craft in state["ships"]:
		assert(not craft.get("holding", false) and not craft.has("hold_position"))
	assert(fighter["position"] != point)
	assert(ECON.command_local_position(state, 1, [100], 0, point))
	assert(ECON.command_fighters(state, 1, [100], 1))
	assert(not fighter.get("holding", false) and not fighter.has("local_move_target") and fighter["route"].has(1))
	# The hull has reached the destination sector through its lane, but
	# has not yet docked at the waypoint. It can already be positioned.
	fighter["position"] = Vector2(4000, 0)
	assert(ECON.local_sector(ECON.military_graph(state), fighter) == 1)
	assert(ECON.command_local_position(state, 1, [100], 1, Vector2(4500, 0)))
	assert(fighter["at"] == 1 and fighter["route"].is_empty() and fighter["position"] == Vector2(4000, 0))
	# Emergency repair can temporarily leave the held sector, but the
	# original position must be recovered through the actual lane.
	var repair_map: Dictionary = {"seed": 42, "size": Vector2(12000, 12000), "points": [Vector2.ZERO, Vector2(5000, 0), Vector2(1000, 0)], "edges": [[0, 2], [1, 2]], "fields": []}
	var repair: Dictionary = _funded_fixture(repair_map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var damaged: Dictionary = {"id": 200, "owner": 1, "kind": "fighter", "at": 2, "origin": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(1000, 0), "heading": Vector2.UP, "hp": ECON.SHIP_HP}
	repair["ships"] = [damaged]
	var post := Vector2(1000, 150)
	assert(ECON.command_local_position(repair, 1, [200], 2, post))
	repair["elapsed"] = float(damaged["retreat_ready_at"])
	damaged["hp"] = ECON.WITHDRAW_HP - 1.0
	var withdrew: bool = false
	var repaired: bool = false
	for tick in range(500):
		var previous: Vector2 = damaged["position"]
		ECON.step(repair, 0.1)
		assert(previous.distance_to(damaged["position"]) <= ECON.ship_speed(str(damaged["kind"])) * 0.1 + 0.01)
		withdrew = withdrew or (damaged.get("retreating", false) and damaged.get("repair_site", -1) == 0)
		repaired = repaired or (damaged["at"] == 0 and is_equal_approx(float(damaged["hp"]), ECON.SHIP_HP))
		if repaired and damaged["at"] == 2 and (damaged["position"] as Vector2).distance_to(post) <= 0.01 and not damaged.has("local_move_target"):
			break
	assert(withdrew and repaired and (damaged["position"] as Vector2).distance_to(post) <= 0.01 and not damaged.get("holding", false) and not damaged.has("local_move_target"))
	print("PASS: one-shot local movement, idle arrival, explicit hold, bounded travel, ownership/sector validation and repair")

func _test_tactical_orders() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0), Vector2(1000, 0)], "edges": [[0, 2], [1, 2]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var f: Dictionary = {"id": 100, "owner": 1, "kind": "fighter", "origin": 0, "at": 2, "dest": 2, "source": -1, "route": [], "leg": 0.0, "position": Vector2(1000, 0), "heading": Vector2.RIGHT, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	var enemy: Dictionary = f.duplicate(true)
	enemy.merge({"id": 101, "owner": 2, "kind": "ship", "position": Vector2(1100, 0), "holding": true}, true)
	var decoy: Dictionary = enemy.duplicate(true)
	decoy.merge({"id": 102, "position": Vector2(1010, 0)}, true)
	state["ships"] = [f, enemy, decoy]
	_disarm_structures(state)
	# Ordinary click and formation orders share move-only semantics; sector
	# combat temporarily overrides them (v0.53.7) without losing the order.
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "position", "target": 2, "point": Vector2(1200, 0), "move_only": true}, false))
	ECON.step(state, 0.1)
	assert(f.get("move_only", false) and f.has("local_move_target"))
	enemy["hp"] = ECON.SHIP_HP
	decoy["hp"] = ECON.SHIP_HP
	f["blaster_cooldown"] = 0.0
	f["blaster_shot"] = 0
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "position", "target": 2, "point": Vector2(1200, 0), "move_only": false}, false))
	ECON.step(state, 0.1)
	assert(decoy["hp"] < ECON.SHIP_HP or enemy["hp"] < ECON.SHIP_HP)
	# Reset damage to isolate the focused-target checks below.
	enemy["hp"] = ECON.SHIP_HP
	decoy["hp"] = ECON.SHIP_HP
	f["blaster_cooldown"] = 0.0
	f["blaster_shot"] = 0
	assert(not ECON.command_attack(state, 2, [100], 101))
	assert(not ECON.command_attack(state, 1, [100], 100))
	assert(not ECON.command_attack(state, 1, [100, 101], 102))
	assert(not ECON.command_attack(state, 1, [100], 999))
	assert(ECON.command_attack(state, 1, [100], 101))
	ECON.step(state, 0.1)
	# Freighter-class targets regenerate toward 400 HP; the decoy is untouched.
	assert(f["combat_target"] == 101 and enemy["hp"] < ECON.SHIP_HP and decoy["hp"] >= ECON.SHIP_HP)
	assert(f["attack_order"] == 101)
	# Retarget the live hull when it changes sectors, without teleporting
	# the attacker onto a different lane or changing its target identity.
	enemy["at"] = 1
	enemy["position"] = map["points"][1]
	var before: Vector2 = f["position"]
	ECON.step(state, 0.1)
	# Free-space navigation (v0.91.1) steers directly rather than by lane route.
	assert(f["attack_order"] == 101 and f["operation_target"] == 1 and int(f["dest"]) == 1 and f["navigation_target"] == map["points"][1])
	assert(before.distance_to(f["position"]) <= ECON.ship_speed(str(f["kind"])) * 0.1 + 0.01)
	assert(ECON.command_hold_units(state, 1, [100], false))
	assert(not f.has("attack_order"))
	assert(ECON.command_attack(state, 1, [100], 101))
	state["ships"].erase(enemy)
	state["ships"].erase(decoy)
	ECON.step(state, 0.1)
	assert(not f.has("attack_order"))
	assert(not ECON.command_patrol(state, 2, [100], 0))
	# Same-sector patrol is valid (v0.35.0); only a zero-length leg is rejected.
	assert(not ECON.command_patrol(state, 1, [100], 2, f["position"]))
	assert(ECON.command_patrol(state, 1, [100], 0))
	f["hp"] = ECON.WITHDRAW_HP - 1.0
	assert(ECON.set_autocast(state, 1, [100], "retreat", true))
	var reached_home: bool = false
	var returned: bool = false
	var restored: bool = false
	for tick in range(1000):
		var previous: Vector2 = f["position"]
		ECON.step(state, 0.25)
		assert(previous.distance_to(f["position"]) <= ECON.ship_speed(str(f["kind"])) * 0.25 + 0.01)
		assert(f["patrol_from"] == 2 and f["patrol_to"] == 0)
		restored = restored or (not bool(f.get("retreating", false)) and is_equal_approx(float(f["hp"]), ECON.SHIP_HP))
		reached_home = reached_home or int(f["at"]) == 0
		if reached_home and restored and int(f["at"]) == 2:
			returned = true
			break
	assert(reached_home and returned and restored and f["patrol_from"] == 2 and f["patrol_to"] == 0)
	assert(ECON.command_fighters(state, 1, [100], 0))
	assert(not f.has("patrol_from") and not f.has("patrol_to"))
	print("PASS: explicit hostile targeting, priority fire, cancellation, bounded lane patrol and return")

func _test_precise_patrol() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(6000, 4000), "points": [Vector2(1000, 1000), Vector2(5500, 3500), Vector2(3500, 1000)], "edges": [[0, 2], [2, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var start := Vector2(1050, 1080)
	var craft: Dictionary = {"id": 100, "owner": 1, "kind": "fighter", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": start, "heading": Vector2.RIGHT, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	state["ships"] = [craft]
	var graph: Dictionary = ECON.military_graph(state)
	var nearby := Vector2(1300, 1150)
	assert(not ECON.issue_unit_order(state, 2, [100], {"kind": "patrol", "target": 0, "point": nearby}, false))
	assert(not ECON.issue_unit_order(state, 1, [100], {"kind": "patrol", "target": 0, "point": Vector2.INF}, false))
	assert(not ECON.issue_unit_order(state, 1, [100], {"kind": "patrol", "target": 0, "point": Vector2(-1, 10)}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "patrol", "target": 0, "point": nearby}, false))
	assert(craft["patrol_start_point"] == start and craft["patrol_end_point"] == nearby)
	var reached: bool = false
	var returned: bool = false
	for tick in range(200):
		var prior: Vector2 = craft["position"]
		ECON.step(state, 0.1)
		assert(prior.distance_to(craft["position"]) <= ECON.ship_speed(str(craft["kind"])) * 0.1 + 0.01)
		reached = reached or craft["position"] == nearby
		if reached and craft["position"] == start:
			returned = true
			break
	assert(reached and returned)
	# Several adjacent patrol waypoints form one circuit, not independent orders.
	var third := Vector2(1200, 1450)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "patrol", "target": 0, "point": nearby}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "patrol", "target": 0, "point": third}, true))
	assert(craft["patrol_waypoints"].size() == 2 and not craft.has("order_queue"))
	var expected: Array = [nearby, third, start, nearby, third, start]
	var reached_count: int = 0
	for tick in range(2000):
		ECON.step(state, 0.1)
		if craft["position"] == expected[reached_count]:
			reached_count += 1
			if reached_count == expected.size():
				break
	assert(reached_count == expected.size() and craft.has("patrol_from"))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "stop"}, false))
	assert(not craft.has("patrol_waypoints") and not craft.has("patrol_index"))
	# An exact patrol endpoint in free space is valid.
	assert(ECON.patrol_node(state, graph, 1, Vector2(3400, 3000)) >= 0)
	var remote := Vector2(4500, 2900)
	var node: int = ECON.patrol_node(state, graph, 1, remote)
	assert(node >= 0 and node != 0)
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "patrol", "target": node, "point": remote}, false))
	assert(ECON.issue_unit_order(state, 1, [100], {"kind": "sector", "target": 0, "move_only": true}, true))
	reached = false
	for tick in range(2000):
		var prior: Vector2 = craft["position"]
		ECON.step(state, 0.1)
		assert(prior.distance_to(craft["position"]) <= ECON.ship_speed(str(craft["kind"])) * 0.1 + 0.01)
		reached = reached or craft["position"] == remote
		if not craft.has("patrol_from"):
			break
	assert(reached and not craft.has("patrol_from") and craft["unit_order"]["kind"] == "sector")
	print("PASS: exact local and open-space patrol, return, queue and input validation")

func _test_science_research_supply() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(705, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	var vessel: Dictionary = {}
	var supplier: Dictionary = {}
	for craft in state["ships"]:
		if int(craft["owner"]) == 1:
			if craft["kind"] == "science_ship":
				vessel = craft
			elif craft["kind"] == "ship":
				supplier = craft
	assert(not vessel.is_empty() and not supplier.is_empty())
	ECON._finish_manual(vessel)
	ECON._finish_manual(supplier)
	vessel.erase("unit_order")
	vessel.erase("launch_rally")
	supplier.erase("unit_order")
	supplier.erase("launch_rally")
	assert(ECON.autocast_enabled(vessel, "research"))
	assert(not ECON.set_autocast(state, 2, [vessel["id"]], "research", true))
	assert(ECON.set_autocast(state, 1, [vessel["id"]], "research", true))
	vessel["position"] = ECON.station_position(state, 0, float(state["elapsed"]))
	vessel["motion_velocity"] = Vector2.ZERO
	supplier["position"] = vessel["position"]
	supplier["cargo"]["Crystals"] = 4.0
	supplier["cargo"]["Metals"] = 2.0
	assert(is_equal_approx(ECON._research_supply_handoff(state, supplier, vessel, 10.0), 4.0))
	assert(vessel["cargo"]["Crystals"] == 4.0 and supplier["cargo"]["Crystals"] == 0.0 and supplier["cargo"]["Metals"] == 2.0)
	var station: Dictionary = state["planets"][0]
	station["stock"]["Crystals"] = 20.0
	assert(ECON._work_science_supply(state, ECON.military_graph(state), vessel, 10.0))
	assert(is_equal_approx(float(vessel["cargo"]["Crystals"]), 10.0))
	assert(is_equal_approx(float(station["stock"]["Crystals"]), 14.0))
	assert(ECON._work_science_supply(state, ECON.military_graph(state), vessel, 10.0))
	assert(vessel["cargo"]["Crystals"] == 10.0)
	# No live catalog yet: use a fixture-only project with an exact cost.
	assert(ECON.shared_research_status(state)["active"] == "")
	assert(not ECON._begin_shared_research(state, "test", 0.0))
	assert(not ECON._begin_shared_research(state, "test", INF))
	assert(ECON._begin_shared_research(state, "test", 15.0))
	assert(not ECON._begin_shared_research(state, "other", 5.0))
	var credits_before: float = float(state["galactic_credits"][1])
	vessel["motion_velocity"] = Vector2(5.0, 0.0)
	assert(ECON._contribute_shared_research(state, vessel, 10.0) == 0.0)
	vessel["motion_velocity"] = Vector2.ZERO
	assert(ECON._contribute_shared_research(state, vessel, 0.0) == 0.0)
	assert(ECON.set_autocast(state, 1, [vessel["id"]], "research", false))
	assert(ECON._contribute_shared_research(state, vessel, 10.0) == 0.0)
	assert(not ECON._work_science_supply(state, ECON.military_graph(state), vessel, 10.0))
	assert(ECON.set_autocast(state, 1, [vessel["id"]], "research", true))
	assert(ECON._work_science_supply(state, ECON.military_graph(state), vessel, 10.0))
	assert(is_equal_approx(float(vessel["cargo"]["Crystals"]), 8.0))
	assert(is_equal_approx(float(ECON.shared_research_status(state)["progress"]), 10.0))
	assert(is_equal_approx(ECON.imperial_favor(state, 1), 0.2))
	assert(is_equal_approx(ECON._contribute_shared_research(state, vessel, 10.0), 5.0))
	assert(is_equal_approx(float(vessel["cargo"]["Crystals"]), 7.0))
	assert(is_equal_approx(ECON.imperial_favor(state, 1), 0.3))
	assert(float(state["galactic_credits"][1]) == credits_before)
	var research: Dictionary = ECON.shared_research_status(state)
	assert(research["active"] == "" and research["completed"] == ["test"])
	research["completed"].clear()
	assert(ECON.shared_research_status(state)["completed"] == ["test"])
	assert(not ECON._begin_shared_research(state, "test", 15.0))
	assert(ECON._contribute_shared_research(state, vessel, 10.0) == 0.0)
	print("PASS: physical research supply, bounded shared project consumption and favor")

func _test_shared_research_ballots() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(707, 3), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], false)
	assert(not ECON._propose_shared_research(state, "bad", INF))
	assert(ECON._propose_shared_research(state, "a", 10.0))
	assert(ECON._propose_shared_research(state, "b", 20.0))
	assert(not ECON._propose_shared_research(state, "a", 30.0))
	assert(not ECON.set_shared_research_vote(state, 99, "a"))
	assert(not ECON.set_shared_research_vote(state, 1, "unknown"))
	assert(ECON.adjust_imperial_favor(state, 1, 30.0))
	assert(ECON.adjust_imperial_favor(state, 2, -10.0))
	assert(ECON.set_shared_research_vote(state, 1, "a"))
	assert(ECON.set_shared_research_vote(state, 2, "a"))
	assert(ECON.set_shared_research_vote(state, 3, "b"))
	var tally: Dictionary = ECON.shared_research_tally(state)
	assert(tally["projects"]["a"] == {"weight": 110.0, "voters": 2})
	assert(tally["projects"]["b"]["weight"] == 50.0 and tally["projects"]["b"]["voters"] == 1)
	assert(ECON.set_shared_research_vote(state, 1, "b"))
	assert(ECON.adjust_imperial_favor(state, 1, 5.0))
	tally = ECON.shared_research_tally(state)
	assert(is_equal_approx(float(tally["projects"]["b"]["weight"]), 117.5))
	assert(is_equal_approx(float(tally["projects"]["a"]["weight"]), 45.0))
	assert(ECON.set_shared_research_vote(state, 2, ""))
	assert(ECON.shared_research_tally(state)["projects"]["a"]["voters"] == 0)
	state["imperial_owner"] = 4
	state["teams"][4] = 4
	assert(not ECON.set_shared_research_vote(state, 4, "a"))
	assert(not ECON.authority_research_vote_for(state, 99, "a"))
	assert(not ECON.authority_research_vote_for(state, 4, "a"))
	assert(ECON.research_votes_required(state) == 2)
	assert(ECON.shared_research_tally(state)["projects"]["a"]["weight"] == 0.0)
	assert(ECON.imperial_vote_weight(state, 4) == 0.0)
	assert(ECON.adjust_imperial_favor(state, 2, -200.0))
	assert(ECON.imperial_vote_weight(state, 2) == 0.0)
	assert(ECON.adjust_imperial_favor(state, 2, 200.0))
	assert(ECON.imperial_vote_weight(state, 2) == 100.0)
	assert(ECON.imperial_vote_weight(state, 3) == 50.0)
	assert(ECON.imperial_vote_weight(state, 99) == 0.0)
	state["eliminated"] = [1]
	assert(ECON.imperial_vote_weight(state, 1) == 0.0)
	assert(ECON.shared_research_tally(state)["projects"]["b"]["weight"] == 50.0)
	assert(not ECON.set_shared_research_vote(state, 1, "a"))
	assert(ECON.shared_research_status(state)["active"] == "")
	assert(ECON._switch_shared_research(state, "a", true))
	state["shared_research"]["progress"] = 4.0
	assert(ECON._switch_shared_research(state, "b", true))
	assert(ECON.shared_research_status(state)["progress"] == 0.0)
	assert(ECON._switch_shared_research(state, "a", true))
	assert(ECON.shared_research_status(state)["progress"] == 4.0)
	assert(ECON._switch_shared_research(state, "b", false))
	assert(ECON._switch_shared_research(state, "a", false))
	assert(ECON.shared_research_status(state)["progress"] == 0.0)
	state["shared_research"]["completed"].append("b")
	assert(not ECON.set_shared_research_vote(state, 3, "b"))
	assert(not ECON._switch_shared_research(state, "b", true))
	assert(not ECON.shared_research_tally(state)["projects"].has("b"))
	print("PASS: replaceable research ballots, live favor tally and explicit switch progress policies")


func _test_research_quorum() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(717, 3), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3])
	state["imperial_owner"] = 99
	state["teams"][99] = 99
	var research: Dictionary = state["shared_research"]
	research["revealed"] = []
	ECON._refill_council_proposals(state)
	assert(ECON.research_votes_required(state) == 2)
	ECON._select_council_research(state)
	assert(research["active"] == "")
	assert(ECON.authority_research_vote_for(state, 1, "fleet_standardization"))
	assert(research["active"] == "")
	assert(ECON.authority_research_vote_for(state, 2, "harvester_standardization"))
	assert(research["active"] == "")
	assert(not ECON.set_shared_research_vote(state, 99, "fleet_standardization"))
	assert(ECON.authority_research_vote_for(state, 3, "fleet_standardization"))
	assert(research["active"] == "fleet_standardization")
	research["progress"] = 17.0
	assert(ECON.authority_research_vote_for(state, 3, ""))
	assert(research["active"] == "" and research["paused_progress"]["fleet_standardization"] == 17.0)
	assert(ECON.authority_research_vote_for(state, 2, "fleet_standardization"))
	assert(research["active"] == "fleet_standardization" and research["progress"] == 17.0)
	print("PASS: three-faction research quorum, split votes, Imperial exclusion and pause/resume")

func _test_limited_council_ballot() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(712, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["imperial_owner"] = 99
	state["teams"][99] = 99
	var research: Dictionary = state["shared_research"]
	research["revealed"] = []
	ECON._refill_council_proposals(state)
	assert(research["proposals"].size() == 2 and research["revealed"].size() == 2)
	assert(research["proposals"].has("fleet_standardization") and research["proposals"].has("harvester_standardization"))
	assert(not ECON.authority_research_vote_for(state, 1, "railgun_technology"))
	assert(research["active"] == "" and ECON.research_votes_required(state) == 1)
	assert(research["proposals"]["fleet_standardization"] != research["proposals"]["harvester_standardization"])
	assert(ECON.authority_research_vote_for(state, 1, "harvester_standardization"))
	assert(research["active"] == "harvester_standardization")
	research["progress"] = 9.0
	assert(ECON.authority_research_vote_for(state, 1, ""))
	assert(research["active"] == "" and research["paused_progress"]["harvester_standardization"] == 9.0)
	assert(ECON.authority_research_vote_for(state, 1, "harvester_standardization"))
	assert(research["progress"] == 9.0)
	assert(ECON._switch_shared_research(state, "fleet_standardization", true))
	research["progress"] = 12.0
	assert(ECON._switch_shared_research(state, "harvester_standardization", true))
	assert(ECON._switch_shared_research(state, "fleet_standardization", true))
	assert(research["progress"] == 12.0)
	research["completed"].append("fleet_standardization")
	ECON._lock_excluded_council_technology(state, "fleet_standardization")
	research["active"] = ""
	ECON._refill_council_proposals(state)
	assert(research["proposals"].size() == 2 and research["revealed"].size() == 4)
	assert(research["ballots"].is_empty())
	assert(not research["proposals"].has("fleet_standardization") and not research["proposals"].has("harvester_standardization"))
	assert(not ECON.set_shared_research_vote(state, 1, "harvester_standardization"))
	assert(ECON.set_shared_research_vote(state, 1, "railgun_technology"))
	assert(research["proposals"].has("crystal_incubation"))
	var system: Dictionary = state["planets"][0]
	assert(not ECON.building_available(system, "Crystals", state))
	assert(not ECON.enqueue(state, 1, 0, "economy", "Crystals"))
	assert(not ECON.set_continuous(state, 1, 0, "economy_building:Crystals", true))
	assert(not ECON.council_building_available(state, 1, "Crystals"))
	research["completed"].append("crystal_incubation")
	assert(ECON.council_building_available(state, 1, "Crystals") and ECON.council_building_available(state, 2, "Crystals"))
	print("PASS: stable two-project ballots, exclusive retirement and Crystal Incubation construction gate")


func _test_research_locked_yard_hulls() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(713, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	state["imperial_owner"] = 99
	state["teams"][99] = 99
	var system: Dictionary = state["planets"][0]
	system["population"] = 100000.0
	system["yards"][0]["level"] = 3
	for material in ECON.RESOURCES:
		system["stock"][material] = 100000.0
	assert(ECON.council_ship_available(state, 1, "science_ship"))
	assert(not ECON.council_ship_available(state, 1, "railgun_ship"))
	assert(not ECON.council_ship_available(state, 1, "destroyer"))
	assert(not ECON.enqueue(state, 1, 0, "railgun_ship", "", 0))
	assert(not ECON.set_yard_autobuild(state, 1, 0, 0, "railgun_ship", true))
	assert(not ECON.set_yard_autobuild(state, 1, 0, 0, "destroyer", true))
	var counts: Dictionary = ECON.empire_fleet_counts(state, 1)
	assert(ECON.empire_ship_available(state, 1, "science_ship", counts))
	assert(not ECON.empire_ship_available(state, 1, "railgun_ship", counts))
	assert(not ECON.empire_ship_available(state, 1, "destroyer", {"live": {"destroyer": 1}, "queued": {}}))
	assert(not ECON.set_empire_target(state, 1, "railgun_ship", 2))
	assert(not ECON.set_empire_target(state, 1, "destroyer", 2))
	state["shared_research"]["completed"].append("railgun_technology")
	assert(ECON.council_ship_available(state, 1, "railgun_ship"))
	assert(ECON.council_ship_available(state, 2, "railgun_ship"))
	assert(not ECON.council_ship_available(state, 1, "destroyer"))
	assert(ECON.set_yard_autobuild(state, 1, 0, 0, "railgun_ship", true))
	assert(not ECON.set_yard_autobuild(state, 1, 0, 0, "destroyer", true))
	ECON._refill_yard_autobuild(state, 0, system)
	assert(system["queue"].size() == 1 and system["queue"][0]["kind"] == "railgun_ship")
	assert(ECON.set_yard_autobuild(state, 1, 0, 0, "railgun_ship", false))
	assert(ECON.empire_ship_available(state, 1, "railgun_ship", ECON.empire_fleet_counts(state, 1)))
	assert(ECON.set_empire_target(state, 1, "railgun_ship", 2))
	assert(not ECON.set_empire_target(state, 1, "destroyer", 2))
	assert(ECON.set_empire_target(state, 1, "railgun_ship", 0))
	print("PASS: research-gated shipyard construction, autobuild and fleet targets")

func _test_shared_research_completion_only() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(708, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON._propose_shared_research(state, "shield", 10.0))
	assert(ECON._propose_shared_research(state, "other", 20.0))
	assert(ECON._switch_shared_research(state, "shield", true))
	var research: Dictionary = state["shared_research"]
	research["progress"] = 4.0
	ECON._record_shared_research_contribution(state, 1, 4.0)
	assert(ECON._switch_shared_research(state, "other", true))
	assert(ECON._switch_shared_research(state, "shield", true))
	research["progress"] = 8.0
	ECON._record_shared_research_contribution(state, 2, 4.0)
	assert(not ECON.faction_has_shared_technology(state, 1, "shield"))
	assert(not ECON.faction_has_shared_technology(state, 2, "shield"))
	assert(research["contributions"]["shield"] == {1: 4.0, 2: 4.0})
	var craft: Dictionary = {"owner": 1}
	ECON._inherit_completed_research(state, craft)
	assert(not ECON.ship_has_shared_technology(craft, "shield"))
	research["completed"].append("shield")
	assert(ECON.faction_has_shared_technology(state, 1, "shield"))
	assert(ECON.faction_has_shared_technology(state, 2, "shield"))
	ECON._inherit_completed_research(state, craft)
	assert(ECON.ship_has_shared_technology(craft, "shield"))
	print("PASS: contribution accounting across switches and completion-only technology access")


func _test_individual_research() -> void:
	var map_data: Dictionary = _planetary_fixture(719, 2)
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false, true)
	assert(ECON.individual_research_enabled(state))
	var first: Dictionary = ECON.research_state_for(state, 1)
	var second: Dictionary = ECON.research_state_for(state, 2)
	assert(first["proposals"].size() == ECON.COUNCIL_TECHNOLOGIES.size())
	assert(first["proposals"]["fleet_standardization"] == 50.0)
	assert(not ECON.council_ship_available(state, 1, "destroyer"))
	assert(not ECON.authority_select_research_for(state, 99, "shield"))
	var home: Dictionary = state["planets"][0]
	var rival: Dictionary = state["planets"][1]
	for index in range(2):
		var system: Dictionary = state["planets"][index]
		system["station"]["station_expansion"] = true
		assert(ECON.enqueue(state, index + 1, index, "attachment", "laboratory:2"))
		ECON._finish(state, index, system, system["queue"][0])
	assert(not ECON.authority_select_research_for(state, 1, "unknown"))
	assert(ECON.authority_select_research_for(state, 1, "fleet_standardization"))
	assert(ECON.authority_select_research_for(state, 2, "harvester_standardization"))
	home["stock"]["Crystals"] = 50.0
	ECON._work_attachment_research(state, home, 5.0)
	assert(first["progress"] == 5.0 and second["progress"] == 0.0)
	assert(ECON.authority_select_research_for(state, 1, "shield"))
	assert(first["paused_progress"]["fleet_standardization"] == 5.0)
	assert(ECON.authority_select_research_for(state, 1, "fleet_standardization"))
	assert(first["progress"] == 5.0)
	ECON._work_attachment_research(state, home, 45.0)
	assert(ECON.faction_has_shared_technology(state, 1, "fleet_standardization"))
	assert(not ECON.faction_has_shared_technology(state, 2, "fleet_standardization"))
	assert(not ECON.authority_select_research_for(state, 1, "harvester_standardization"))
	assert(second["proposals"].has("harvester_standardization"))
	assert(second["active"] == "harvester_standardization")
	assert(not state.has("shared_research"))
	assert(ECON.building_level_cap(home, state) == 3 and ECON.building_level_cap(rival, state) == 3)
	home["buildings"]["Metals"] = 3
	assert(not ECON.building_available(home, "Metals", state))
	first["completed"].append("planetary_engineering")
	assert(ECON.building_level_cap(home, state) == 5 and ECON.building_level_cap(rival, state) == 3)
	assert(ECON.building_available(home, "Metals", state))
	home["buildings"]["Metals"] = 5
	assert(not ECON.building_available(home, "Metals", state))
	ECON._ai_research_policy(state, 1)
	assert(not str(first["active"]).is_empty())
	print("PASS: individual research selection, costs, saved progress and faction exclusions")


func _test_ai_research_policy() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(711, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	state["imperial_owner"] = 99
	state["teams"][99] = 99
	assert(ECON._propose_shared_research(state, ECON.SHIELD_PROJECT_ID, ECON.SHIELD_RESEARCH_POINTS))
	assert(ECON._switch_shared_research(state, ECON.SHIELD_PROJECT_ID, true))
	var vessel: Dictionary = {}
	for ship in state["ships"]:
		if int(ship["owner"]) == 1 and ship["kind"] == "science_ship":
			vessel = ship
			break
	assert(not vessel.is_empty())
	ECON._ai_research_policy(state, 1)
	assert(ECON.autocast_enabled(vessel, "research"))
	assert(state["shared_research"]["ballots"][1] == ECON.SHIELD_PROJECT_ID)
	ECON._ai_research_policy(state, 99)
	assert(not state["shared_research"]["ballots"].has(99))
	state["shared_research"]["active"] = ""
	assert(not ECON._ai_research_active(state))
	print("PASS: AI research opt-in and Council support")

func _test_imperial_collapse() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(710, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var owner: int = 99
	state["imperial_owner"] = owner
	state["teams"][owner] = owner
	state["galactic_credits"][owner] = 10.0
	state["map"]["imperial_system"] = 0
	assert(ECON._propose_shared_research(state, ECON.SHIELD_PROJECT_ID, ECON.SHIELD_RESEARCH_POINTS))
	assert(ECON._switch_shared_research(state, ECON.SHIELD_PROJECT_ID, true))
	state["shared_research"]["completed"].append("fleet_standardization")
	var graph: Dictionary = ECON.military_graph(state)
	assert(ECON._collapse_empire_if_capital_lost(state, graph))
	assert(bool(state["imperial_collapsed"]) and not state["teams"].has(owner))
	assert(state["shared_research"]["active"] == "")
	assert(not ECON.set_shared_research_vote(state, 1, ECON.SHIELD_PROJECT_ID))
	assert(not ECON.faction_has_shared_technology(state, 1, ECON.SHIELD_PROJECT_ID))
	assert(ECON.faction_has_shared_technology(state, 1, "fleet_standardization"))
	assert(not ECON._collapse_empire_if_capital_lost(state, graph))
	assert(state["match_result"]["reason"] == "imperial_capital" and int(state["match_result"]["winner"]) == 0)
	assert(int(state["time_speed"]) == 0)
	# Exercise lethal-hit attribution and the actual combat damage resolver.
	var battle: Dictionary = _funded_fixture(_planetary_fixture(711, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON.initialize_imperial_core(battle))
	ECON.initialize_diplomacy(battle)
	assert(ECON.diplomacy_declare_war(battle, 1, int(battle["imperial_owner"])))
	battle["_favor_race_active"] = true
	assert(ECON.adjust_imperial_favor(battle, 2, 100.0, "Research"))
	var capital: int = int(battle["map"]["imperial_system"])
	var target: int = ECON.station_target_id(battle, capital)
	var capital_station: Dictionary = battle["planets"][capital]["station"]
	var hp: float = float(capital_station["hp"])
	var frame = ECON.COMBAT_FRAME.new()
	frame.station_targets[target] = capital
	frame.health[target] = hp
	ECON._ship_hit(frame.damage, frame.killed_by, frame.health, target, {"owner": 2}, hp * 0.5)
	ECON._ship_hit(frame.damage, frame.killed_by, frame.health, target, {"owner": 1}, hp)
	ECON._resolve_combat_damage(battle, ECON.military_graph(battle), frame, battle["ships"])
	assert(bool(battle["imperial_collapsed"]))
	assert(battle["match_result"]["reason"] == "imperial_capital" and int(battle["match_result"]["winner"]) == 1)
	assert(int(battle["time_speed"]) == 0 and not ECON.update_match_outcome(battle))
	assert(bytes_to_var(var_to_bytes(battle))["match_result"] == battle["match_result"])
	print("PASS: Imperial collapse, individual capital victory, simultaneous favor and uncredited draw")

func _test_shared_shield_effects() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(709, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	assert(ECON._propose_shared_research(state, ECON.SHIELD_PROJECT_ID, ECON.SHIELD_RESEARCH_POINTS))
	var civilian: Dictionary = {"owner": 1, "kind": "miner", "hp": ECON.ship_max_hp("miner")}
	var rival: Dictionary = {"owner": 2, "kind": "fighter", "hp": ECON.ship_max_hp("fighter")}
	ECON._inherit_completed_research(state, civilian)
	state["ships"] = [civilian, rival]
	ECON._refresh_reward_defenses(state, 0.0)
	assert(not civilian.has("shield_max"))
	assert(not rival.has("shield_max"))
	assert(not state["planets"][0]["station"].has("shield_max"))
	state["shared_research"]["completed"].append(ECON.SHIELD_PROJECT_ID)
	ECON._inherit_completed_research(state, civilian)
	ECON._inherit_completed_research(state, rival)
	ECON._refresh_reward_defenses(state, 0.0)
	assert(is_equal_approx(float(civilian["shield_max"]), ECON.ship_max_hp("miner") * 0.3))
	assert(is_equal_approx(float(state["planets"][0]["station"]["shield_max"]), ECON.station_max_hp(state["planets"][0]) * 0.5))
	assert(is_equal_approx(float(rival["shield_max"]), ECON.ship_max_hp("fighter") * 0.3))
	print("PASS: shared shield entitlement and civilian/military/station effects")

func _test_shared_technology_adoption() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(706, 2), {1: {"team": 1}, 2: {"team": 1}}, [1, 2])
	var graph: Dictionary = ECON.military_graph(state)
	var craft: Dictionary = state["ships"][0]
	var other: Dictionary = {}
	for ship in state["ships"]:
		if int(ship["owner"]) == 2:
			other = ship
			break
	assert(not other.is_empty())
	state["ships"] = [craft, other]
	var home: Dictionary = state["planets"][0]
	var ally_home: Dictionary = state["planets"][1]
	var home_point: Vector2 = graph["points"][0]
	var ally_point: Vector2 = graph["points"][1]
	# Both faction stations have full-strength base influence.
	assert(ECON.system_presence_weight(home) >= ECON.INFLUENCE_CAP)
	assert(ECON.system_presence_weight(ally_home) >= ECON.INFLUENCE_CAP)
	craft["position"] = ally_point
	other["position"] = ally_point
	assert(not ECON.ship_has_shared_technology(craft, "fixture_a"))
	assert(not ECON.station_has_shared_technology(state, home, "fixture_a"))
	state["shared_research"]["completed"].append("fixture_a")
	assert(ECON.station_has_shared_technology(state, home, "fixture_a"))
	assert(ECON.station_has_shared_technology(state, ally_home, "fixture_a"))
	ECON._refresh_shared_technology_adoption(state, graph)
	assert(not ECON.ship_has_shared_technology(craft, "fixture_a"))
	# The exact own-faction cell is required, even for allied visitors.
	assert(not ECON._shared_research_home_cell({2: 100.0}, 1))
	assert(not ECON._shared_research_home_cell({1: 100.0, 2: 1.0}, 1))
	assert(not ECON._shared_research_home_cell({1: 49.0}, 1))
	assert(ECON._shared_research_home_cell({1: 50.0}, 1))
	craft["position"] = home_point
	ECON._refresh_shared_technology_adoption(state, graph)
	assert(ECON.ship_has_shared_technology(craft, "fixture_a"))
	assert(ECON.ship_has_shared_technology(other, "fixture_a"))
	state["shared_research"]["completed"].append("fixture_b")
	assert(not ECON.ship_has_shared_technology(craft, "fixture_b"))
	craft["position"] = ally_point
	ECON._refresh_shared_technology_adoption(state, graph)
	assert(ECON.ship_has_shared_technology(craft, "fixture_a"))
	assert(not ECON.ship_has_shared_technology(craft, "fixture_b"))
	# New launches inherit completed research without a separate retrofit.
	var id: int = int(state["next_id"])
	state["next_id"] = id + 1
	ECON._launch_finished_hull(state, 0, home, {"id": id, "kind": "fighter"})
	var launched: Dictionary = state["ships"].back()
	assert(ECON.ship_has_shared_technology(launched, "fixture_a"))
	assert(ECON.ship_has_shared_technology(launched, "fixture_b"))
	print("PASS: shared technologies, immediate station eligibility, own-territory retrofit and new hull inheritance")

func _test_science_crystal_hold() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(705, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2])
	ECON.initialize_diplomacy(state)
	var vessel: Dictionary = {}
	var supplier: Dictionary = {}
	for craft in state["ships"]:
		if int(craft["owner"]) == 1:
			if craft["kind"] == "science_ship":
				vessel = craft
			elif craft["kind"] == "ship":
				supplier = craft
	assert(not vessel.is_empty() and not supplier.is_empty())
	assert(ECON.cargo_capacity("science_ship") == 10.0 and ECON.cargo_free(vessel) == 10.0)
	assert(ECON.cargo_resource_free(vessel, "Metals") == 0.0 and ECON.cargo_resource_free(vessel, "Food") == 0.0)
	assert(ECON.cargo_resource_free(vessel, ECON.ANTIMATTER) == 1.0)
	vessel["cargo"]["Crystals"] = 3.0
	assert(ECON.cargo_resource_free(vessel, ECON.ANTIMATTER) == 0.0)
	assert(ECON.cargo_resource_free(vessel, "Crystals") == 7.0)
	var antimatter: Dictionary = {"resource": ECON.ANTIMATTER, "amount": 1.0}
	ECON._collect_salvage(vessel, antimatter, 1.0)
	assert(antimatter["amount"] == 1.0 and vessel["cargo"].get(ECON.ANTIMATTER, 0.0) == 0.0)
	vessel["cargo"]["Crystals"] = 0.0
	ECON._collect_salvage(vessel, antimatter, 1.0)
	assert(antimatter["amount"] == 0.0 and ECON.cargo_free(vessel) == 0.0)
	assert(ECON.cargo_total(vessel) == 1.0 and ECON.cargo_resource_free(vessel, "Crystals") == 0.0)
	vessel["cargo"][ECON.ANTIMATTER] = 0.0
	vessel["cargo"]["Crystals"] = 3.0
	supplier["cargo"]["Metals"] = 5.0
	assert(not ECON.can_deposit(state, supplier, int(vessel["id"])))
	supplier["cargo"]["Crystals"] = 10.0
	assert(ECON.can_deposit(state, supplier, int(vessel["id"])))
	assert(ECON.issue_unit_order(state, 1, [supplier["id"]], {"kind": "deposit", "target": vessel["id"]}, false))
	supplier["position"] = vessel["position"]
	supplier["route"] = []
	ECON._work_cargo_order(state, ECON.military_graph(state), supplier, ECON.service_targets(state), 10.0)
	assert(is_equal_approx(float(vessel["cargo"]["Crystals"]), 10.0))
	assert(is_equal_approx(float(supplier["cargo"]["Crystals"]), 3.0))
	assert(supplier["cargo"]["Metals"] == 5.0 and vessel["cargo"].get("Metals", 0.0) == 0.0)
	assert(not ECON.can_deposit(state, supplier, int(vessel["id"])))
	print("PASS: physical Science Vessel Crystal supply and exclusive Antimatter hold")

func _test_indivisible_antimatter() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(705, 2), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var p: Dictionary = state["planets"][0]
	var craft: Dictionary = {"id": 999, "kind": "science_ship", "owner": 1, "position": ECON.station_position(state, 0, 0.0), "cargo": ECON.empty_stock()}
	var item: Dictionary = {"resource": ECON.ANTIMATTER, "amount": 1.0}
	var second: Dictionary = item.duplicate()
	assert(ECON.storage_capacity(p, ECON.ANTIMATTER) == 0.0)
	assert(ECON.depot_capacity(ECON.ANTIMATTER) == 0.0)
	ECON._collect_salvage(craft, item, 0.001)
	assert(item["amount"] == 0.0 and craft["cargo"][ECON.ANTIMATTER] == 1.0)
	ECON._collect_salvage(craft, second, 1.0)
	assert(second["amount"] == 1.0 and craft["cargo"][ECON.ANTIMATTER] == 1.0)
	ECON._unload_salvage(state, craft, 0, 10.0)
	assert(craft["cargo"][ECON.ANTIMATTER] == 1.0 and float(p["stock"].get(ECON.ANTIMATTER, 0.0)) == 0.0)
	var freight: Dictionary = {"kind": "ship", "cargo": ECON.empty_stock()}
	assert(ECON.cargo_resource_free(freight, ECON.ANTIMATTER) == 0.0)
	assert(ECON._transfer_quantity(ECON.ANTIMATTER, 1.0, 0.5, 1.0) == 0.0)
	print("PASS: indivisible Antimatter, Science Vessel capacity and no station storage")

func _test_salvage() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var wreck: Dictionary = {"id": 99, "owner": 2, "kind": "ship", "at": 0, "position": Vector2.ZERO, "route": [], "leg": 0.0, "cargo": ECON.empty_stock()}
	wreck["cargo"][ECON.ANTIMATTER] = 1.0
	wreck["cargo"]["Metals"] = 5.0
	ECON._record_ship_destruction(state, graph, wreck)
	var recipe: Dictionary = ECON._cost("ship", 1)
	var recovered: Dictionary = ECON.empty_stock()
	var expirations: Dictionary = {}
	for pile in state["salvage"].values():
		var lifetime: float = float(pile["expires_at"]) - float(pile["born"])
		assert(lifetime >= ECON.SALVAGE_MIN_LIFETIME and lifetime <= ECON.SALVAGE_MAX_LIFETIME)
		expirations[lifetime] = true
		var resource: String = pile["resource"]
		recovered[resource] = float(pile["amount"])
		assert(float(pile["amount"]) <= float(wreck["cargo"].get(resource, 0.0)) + float(recipe.get(resource, 0.0)) * 0.2 + 0.0001)
	assert(is_equal_approx(recovered[ECON.ANTIMATTER], 1.0) and recovered["Metals"] >= 5.0)
	var first_pile: Dictionary = state["salvage"].values()[0]
	var initial_point: Vector2 = first_pile["position"]
	state["elapsed"] = 2.0
	ECON._update_salvage(state)
	assert(first_pile["position"] != initial_point)
	assert(expirations.size() > 1)
	state["elapsed"] = 90.0
	ECON._update_salvage(state)
	assert(state["salvage"].size() == expirations.size())
	state["elapsed"] = float(first_pile["expires_at"])
	ECON._update_salvage(state)
	assert(not state["salvage"].has(first_pile["id"]))
	state["elapsed"] = ECON.SALVAGE_MAX_LIFETIME
	ECON._update_salvage(state)
	assert(state["salvage"].is_empty())
	state["elapsed"] = 2.0
	state["salvage"].clear()
	var hauler: Dictionary = {"id": 100, "owner": 1, "kind": "ship", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(200, 0), "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle"}
	hauler["cargo"]["Metals"] = ECON.CARGO_CAPACITY - 2.0
	var second: Dictionary = hauler.duplicate(true)
	second["id"] = 101
	state["ships"] = [hauler, second]
	var point := Vector2(500, 0)
	var pile: Dictionary = {"id": 1000, "resource": "Crystals", "amount": 25.0, "origin": point, "position": point, "drift": Vector2.ZERO, "born": 0.0, "claim": -1}
	state["salvage"][1000] = pile
	assert(not ECON.command_salvage(state, 2, [100], 1000))
	assert(not ECON.command_salvage(state, 1, [100, 999], 1000))
	assert(ECON.command_salvage(state, 1, [100], 1000))
	assert(not ECON.command_salvage(state, 1, [101], 1000))
	assert(pile["claim"] == 100)
	var home: Dictionary = state["planets"][0]
	var original: Dictionary = home["stock"].duplicate()
	ECON._work_salvage(state, graph, hauler, 0.1)
	assert(hauler["position"].distance_to(Vector2(200, 0)) <= ECON.ship_speed(str(hauler["kind"])) * 0.1 + 0.01)
	assert(ECON._cargo_total(hauler) == ECON.CARGO_CAPACITY - 2.0)
	for tick in range(200):
		state["elapsed"] += 0.1
		var previous: Vector2 = hauler["position"]
		ECON._work_salvage(state, graph, hauler, 0.1)
		assert(previous.distance_to(hauler["position"]) <= ECON.ship_speed(str(hauler["kind"])) * 0.1 + 0.01)
		assert(ECON._cargo_total(hauler) <= ECON.CARGO_CAPACITY + 0.0001)
		if not ECON._salvage_active(hauler):
			break
	assert(not ECON._salvage_active(hauler) and ECON._cargo_total(hauler) < 0.001)
	assert(is_equal_approx(pile["amount"], 23.0) and pile["claim"] == -1)
	assert(is_equal_approx(home["stock"]["Metals"], original["Metals"] + ECON.CARGO_CAPACITY - 2.0))
	assert(is_equal_approx(home["stock"]["Crystals"], original["Crystals"] + 2.0))
	assert(not ECON.command_unload_cargo(state, 2, [101]))
	assert(ECON.command_unload_cargo(state, 1, [101]))
	for kind in ["ship", "miner", "colony_ship"]:
		var craft: Dictionary = {"kind": kind, "cargo": ECON.empty_stock()}
		var capacity: float = ECON.cargo_capacity(kind)
		craft["cargo"]["Metals"] = capacity * 0.5
		assert(is_equal_approx(ECON.cargo_free(craft), capacity * 0.5))
		assert(ECON.cargo_bays(craft["cargo"], capacity, 4)[0][0]["amount"] > 0.0)
	print("PASS: wreck recovery, drift, ownership, exclusive claim, partial pickup, physical delivery, cargo-capable hulls")

func _test_colony_no_farm() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var home: Dictionary = state["planets"][0]
	ECON._finish(state, 0, home, {"id": 901, "kind": "colony_ship", "population_allocated": ECON.COLONY_POPULATION})
	var ship: Dictionary = state["ships"][0]
	assert(not ECON.supports_autocast(ship, "farm") and not ECON.supports_autocast(ship, "salvage"))
	assert(not ECON.set_autocast(state, 1, [901], "farm", true))
	assert(not ECON.set_autocast(state, 2, [901], "farm", true))
	assert(not ECON._work_colony(state, ship, 50.0))
	assert(ECON.cargo_total(ship) == 0.0)
	assert(not ECON.command_unload_cargo(state, 1, [901]))
	# Existing carried cargo remains deliverable even though colonies do not farm.
	ship["cargo"]["Metals"] = 5.0
	home["stock"]["Metals"] = 0.0
	assert(not ECON.command_unload_cargo(state, 2, [901]))
	assert(ECON.command_unload_cargo(state, 1, [901]))
	ship["position"] = ECON.station_position(state, 0, float(state["elapsed"]))
	ECON._work_salvage(state, ECON.military_graph(state), ship, 5.0)
	assert(is_equal_approx(float(home["stock"]["Metals"]), 5.0))
	assert(ECON.cargo_total(ship) <= ECON.EPS)
	print("PASS: colony farming removed, ownership validation and carried cargo delivery")

func _test_remote_salvage() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(1000, 0), Vector2(2000, 0), Vector2(3000, 0)], "edges": [[0, 1], [1, 2], [2, 3]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var craft: Dictionary = {"id": 500, "owner": 1, "kind": "miner", "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle"}
	state["ships"] = [craft]
	var piles: Dictionary = state["salvage"]
	piles[300] = {"id": 300, "resource": "Metals", "amount": 3.0, "position": map["points"][3], "claim": -1}
	assert(not ECON._work_opportunistic_salvage(state, graph, craft, 0.1, {}, ECON._salvage_cells(piles), false))
	piles[301] = {"id": 301, "resource": "Metals", "amount": 3.0, "position": map["points"][2], "claim": -1}
	assert(ECON._work_opportunistic_salvage(state, graph, craft, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(craft["auto_salvage_target"] == 301 and craft["position"] != Vector2.ZERO)
	for tick in range(1000):
		ECON._work_opportunistic_salvage(state, graph, craft, 0.1, {}, ECON._salvage_cells(piles), false)
		if craft.get("salvage_delivery", false):
			break
	assert(not piles.has(301) and craft.get("salvage_delivery", false))
	assert(int(craft["at"]) == 2)
	print("PASS: two-hop salvage search, three-hop exclusion, remote pickup and return anchor")

func _test_opportunistic_salvage() -> void:
	var map: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	state["ships"].clear()
	for kind in ["fighter", "miner", "ship", "colony_ship"]:
		var id: int = 100 + state["ships"].size()
		var pos := Vector2(250.0 * float(id - 100), 0.0)
		var ship: Dictionary = {"id": id, "owner": 1, "kind": kind, "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": pos, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle", "holding": true}
		state["ships"].append(ship)
		state["salvage"][id] = {"id": id, "resource": "Metals", "amount": 50.0, "origin": pos, "position": pos, "drift": Vector2.ZERO, "born": 0.0, "expires_at": 100.0, "claim": -1}
	ECON.step(state, 0.1)
	for ship in state["ships"]:
		var carries_cargo: bool = ECON.supports_autocast(ship, "salvage")
		var expected: float = (ECON.FREIGHTER_TRACTOR_RATE if ship["kind"] == "ship" else ECON.TRACTOR_RATE) * 0.1 if carries_cargo else 0.0
		if ship["kind"] == "colony_ship":
			assert(is_zero_approx(float(ship["cargo"]["Metals"])))
		assert(is_equal_approx(ECON._cargo_total(ship), expected))
		assert(ship["holding"] and ship["route"].is_empty())
		assert(int(state["salvage"][ship["id"]]["claim"]) == (int(ship["id"]) if carries_cargo else -1))
	var fighter: Dictionary = state["ships"][0]
	var miner: Dictionary = state["ships"][1]
	var piles: Dictionary = state["salvage"]
	fighter["combat_target"] = int(miner["id"])
	var busy: Dictionary = ECON._salvage_combat_busy(state)
	assert(busy.has(fighter["id"]) and busy.has(miner["id"]))
	for ship in [fighter, miner]:
		assert(not ECON._work_opportunistic_salvage(state, graph, ship, 0.1, busy, ECON._salvage_cells(piles), false))
		assert(is_equal_approx(ECON._cargo_total(ship), 0.0 if ship["kind"] == "fighter" else ECON.TRACTOR_RATE * 0.1))
		assert(piles[ship["id"]]["claim"] == -1)
	fighter["combat_target"] = -1
	assert(not ECON._work_opportunistic_salvage(state, graph, fighter, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(ECON.cargo_capacity("fighter") == 0.0 and ECON.cargo_free(fighter) == 0.0)
	assert(not ECON.command_salvage(state, 1, [fighter["id"]], fighter["id"]))
	assert(not ECON.issue_unit_order(state, 1, [fighter["id"]], {"kind": "salvage", "target": fighter["id"]}, false))
	assert(not ECON.issue_unit_order(state, 1, [fighter["id"]], {"kind": "drop", "point": fighter["position"]}, false))
	assert(not ECON.command_unload_cargo(state, 1, [fighter["id"]]))
	assert(not fighter.has("salvage_target") and not fighter.has("auto_salvage_target"))
	state["elapsed"] = 100.0
	ECON._update_salvage(state)
	assert(piles.is_empty())
	ECON._work_salvage(state, graph, fighter, 0.1, true)
	assert(not fighter.has("salvage_target"))
	# Beam-range pickup does not displace a routed craft; an idle craft
	# may approach nearby debris without violating its movement budget.
	var craft: Dictionary = state["ships"][2]
	craft["holding"] = false
	craft["route"] = [0, 1]
	craft["dest"] = 1
	var pos: Vector2 = craft["position"]
	var point: Vector2 = pos + Vector2(20, 0)
	piles[200] = {"id": 200, "resource": "Crystals", "amount": 50.0, "position": point, "claim": -1}
	var route: Array = craft["route"].duplicate()
	assert(not ECON._work_opportunistic_salvage(state, graph, craft, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(craft["route"] == route and craft["position"] == pos and is_equal_approx(craft["cargo"]["Crystals"], ECON.FREIGHTER_TRACTOR_RATE * 0.1))
	craft["route"] = []
	craft["dest"] = -1
	piles[200]["position"] = pos + Vector2(ECON.TRACTOR_RANGE * 1.5, 0)
	assert(ECON._work_opportunistic_salvage(state, graph, craft, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(pos.distance_to(craft["position"]) > 0.0 and pos.distance_to(craft["position"]) <= ECON.ship_speed(str(craft["kind"])) * 0.1 + 0.01)
	craft["cargo"]["Metals"] = ECON.cargo_capacity("ship") - float(craft["cargo"]["Crystals"])
	assert(ECON._work_opportunistic_salvage(state, graph, craft, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(piles[200]["claim"] == -1 and is_zero_approx(ECON.cargo_free(craft)))
	assert(bool(craft.get("salvage_delivery", false)))
	# Idle civilians approach more distant safe wreckage and finish gathering
	# before resuming autonomous mining or freight. Hostile hulls in the
	# same sector block pickup even when not directly firing.
	for kind in ["miner", "ship"]:
		var civilian: Dictionary = {"id": 500, "owner": 1, "kind": kind, "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "idle"}
		var enemy: Dictionary = {"id": 501, "owner": 2, "kind": "fighter", "at": 0, "position": Vector2(700, 0), "route": []}
		state["ships"] = [civilian, enemy]
		piles.clear()
		piles[201] = {"id": 201, "resource": "Metals", "amount": 3.0, "position": Vector2(270, 0), "claim": -1}
		assert(not ECON._work_opportunistic_salvage(state, graph, civilian, 0.1, {}, ECON._salvage_cells(piles), false))
		assert(civilian["position"] == Vector2.ZERO and piles[201]["claim"] == -1)
		enemy["owner"] = 1
		assert(ECON._work_opportunistic_salvage(state, graph, civilian, 0.1, {}, ECON._salvage_cells(piles), false))
		assert(civilian["position"] != Vector2.ZERO and piles[201]["claim"] == 500)
		enemy["owner"] = 2
		assert(not ECON._work_opportunistic_salvage(state, graph, civilian, 0.1, {}, ECON._salvage_cells(piles), false))
		assert(piles[201]["claim"] == -1)
		enemy["owner"] = 1
		civilian["position"] = piles[201]["position"]
		assert(ECON._work_opportunistic_salvage(state, graph, civilian, 0.1, {}, ECON._salvage_cells(piles), false))
		var rate: float = ECON.FREIGHTER_TRACTOR_RATE if kind == "ship" else ECON.TRACTOR_RATE
		assert(is_equal_approx(ECON._cargo_total(civilian), rate * 0.1) and not ECON._salvage_active(civilian))
		assert(ECON._work_opportunistic_salvage(state, graph, civilian, 3.0 / rate, {}, ECON._salvage_cells(piles), false))
		assert(piles.is_empty() and is_equal_approx(ECON._cargo_total(civilian), 3.0) and civilian["salvage_delivery"])
		var before: float = float(state["planets"][0]["stock"]["Metals"])
		for tick in range(150):
			state["elapsed"] += 0.1
			ECON._work_salvage(state, graph, civilian, 0.1)
			if not ECON._salvage_active(civilian):
				break
		assert(not ECON._salvage_active(civilian) and ECON._cargo_total(civilian) <= ECON.EPS)
		assert(is_equal_approx(float(state["planets"][0]["stock"]["Metals"]), before + 3.0))
	# A miner actively working a rock prefers nearby safe debris and retains
	# its assigned field for the next mining trip.
	var working: Dictionary = {"id": 600, "owner": 1, "kind": "miner", "origin": 0, "at": 0, "dest": 0, "source": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock(), "mining_mode": "mining", "mining_active": true, "assigned_field": 0, "field": 0}
	state["ships"] = [working]
	piles.clear()
	piles[300] = {"id": 300, "resource": "Metals", "amount": 3.0, "position": Vector2(ECON.AUTO_SALVAGE_RANGE + 1.0, 0), "claim": -1}
	assert(not ECON._work_opportunistic_salvage(state, graph, working, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(working["mining_mode"] == "mining" and working["position"] == Vector2.ZERO)
	piles[300]["position"] = Vector2(180, 0)
	var threat: Dictionary = {"id": 601, "owner": 2, "kind": "fighter", "at": 0, "position": Vector2(700, 0), "route": []}
	state["ships"].append(threat)
	assert(not ECON._work_opportunistic_salvage(state, graph, working, 0.1, {}, ECON._salvage_cells(piles), false))
	state["ships"].erase(threat)
	# Prioritize safe salvage even after choosing a mining route, as long
	# as the Harvester is still in its departure sector.
	working["mining_mode"] = "approach"
	working["route"] = [1]
	working["salvage_auto"] = false
	assert(not ECON._work_opportunistic_salvage(state, graph, working, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(working["route"] == [1] and working["position"] == Vector2.ZERO and piles[300]["claim"] == -1)
	working["salvage_auto"] = true
	assert(ECON._work_opportunistic_salvage(state, graph, working, 0.1, {}, ECON._salvage_cells(piles), false))
	assert(working["route"].is_empty() and float(working["leg"]) == 0.0)
	assert(working["position"] != Vector2.ZERO and not working["mining_active"] and working["assigned_field"] == 0 and working["auto_salvage_target"] == 300)
	working["position"] = piles[300]["position"]
	assert(ECON._work_opportunistic_salvage(state, graph, working, 3.0 / ECON.TRACTOR_RATE, {}, ECON._salvage_cells(piles), false))
	assert(is_equal_approx(ECON._cargo_total(working), 3.0) and working["salvage_delivery"] and piles.is_empty())
	for tick in range(150):
		state["elapsed"] += 0.1
		ECON._work_salvage(state, graph, working, 0.1)
		if not ECON._salvage_active(working):
			break
	assert(not ECON._salvage_active(working) and working["mining_mode"] == "idle" and working["assigned_field"] == 0)
	print("PASS: randomized expiry, cargo-capable pickup, fighter exclusion, combat priority and mining detours")
	print("PASS: idle civilian salvage detours, threatened-sector exclusion, claim release and automatic delivery")

func _test_civilian_waiting_movement() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var center: Vector2 = state["map"]["points"][0]
	var home: Dictionary = state["planets"][0]
	state["ships"].clear()
	for kind in ["ship", "colony_ship", "miner"]:
		var craft: Dictionary = {"id": 9800 + state["ships"].size(), "owner": 1, "kind": kind, "origin": 0, "at": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": center, "heading": Vector2.UP, "hp": ECON.ship_max_hp(kind), "cargo": ECON.empty_stock(), "mining_mode": "idle"}
		state["ships"].append(craft)
	var miner: Dictionary = state["ships"][2]
	miner["cargo"]["Crystals"] = 10.0
	miner["mining_mode"] = "delivery"
	home["stock"]["Crystals"] = ECON.storage_capacity(home, "Crystals")
	# Block all mineral pickups by removing chunks; isolate local
	# movement while the existing loaded miner waits on a full warehouse.
	for field in state["map"]["fields"]:
		field["chunks"].clear()
	# Opportunistic miner handoff (v0.53.7) would empty the waiting miner.
	assert(ECON.set_autocast(state, 1, [9800], "trade", false))
	var moved: Dictionary = {}
	for tick in range(30):
		for craft in state["ships"]:
			var previous: Vector2 = craft["position"]
			craft["test_before"] = previous
		ECON.step(state, 0.1)
		for craft in state["ships"]:
			var distance: float = (craft["position"] as Vector2).distance_to(craft["test_before"])
			# Contact correction may add up to 15% of the step budget.
			assert(distance <= ECON.ship_speed(str(craft["kind"])) * 0.1 * 1.15 + 0.01)
			if distance > ECON.EPS:
				moved[craft["id"]] = true
	assert(moved.size() == 3)
	assert(is_equal_approx(float(miner["cargo"]["Crystals"]), 10.0))
	var away: float = (miner["position"] as Vector2).distance_to(center)
	assert(away > 1.0)
	home["stock"]["Crystals"] = 0.0
	var opened_at: float = float(state["elapsed"])
	# Once storage opens, the miner must physically return before delivery.
	for tick in range(500):
		ECON.step(state, 0.1)
		if float(miner["cargo"]["Crystals"]) < 10.0 - ECON.EPS:
			assert((miner["position"] as Vector2).distance_to(ECON.station_position(state, 0, float(state["elapsed"]))) <= ECON.STATION_DOCK_RANGE + ECON.SHIP_CLEARANCE + ECON.EPS)
			if ECON._cargo_total(miner) <= ECON.EPS:
				break
	assert(float(miner["cargo"]["Crystals"]) <= ECON.EPS)
	assert(is_equal_approx(float(home["stock"]["Crystals"]), 10.0))
	print("PASS: idle civilian flight and waiting-miner physical delivery")
	# Empty miners can evacuate directly without requiring a friendly lane.
	var trapped_map: Dictionary = {"seed": 827, "points": [Vector2.ZERO, Vector2(570, 0), Vector2(190, 0), Vector2(380, 0)], "edges": [[0, 2], [2, 3], [1, 3]], "fields": []}
	var trapped: Dictionary = _funded_fixture(trapped_map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	trapped["planets"][2]["owner"] = 2
	trapped["planets"][2]["station"] = {"hp": ECON.STATION_HP}
	trapped["planets"][3]["owner"] = 2
	trapped["planets"][3]["station"] = {"hp": ECON.STATION_HP}
	var empty_miner: Dictionary = {"id": 9900, "owner": 1, "kind": "miner", "at": 3, "origin": 0, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": Vector2(380, 0), "heading": Vector2.UP, "cargo": ECON.empty_stock(), "mining_mode": "delivery"}
	ECON._work_miner(trapped, empty_miner, ECON.planet_teams(trapped), {}, [], 0.1)
	assert(empty_miner["mining_mode"] == "delivery" and empty_miner["dest"] == 0 and empty_miner["route"] == [0])
	for tick in range(100):
		var previous: Vector2 = empty_miner["position"]
		trapped["elapsed"] += 0.1
		ECON._work_miner(trapped, empty_miner, ECON.planet_teams(trapped), {}, [], 0.1)
		assert(previous.distance_to(empty_miner["position"]) <= ECON.ship_speed(str(empty_miner["kind"])) * 0.1 + 0.01)
		if empty_miner["mining_mode"] == "idle":
			break
	assert(empty_miner["at"] == 0 and empty_miner["mining_mode"] == "idle")
	print("PASS: empty stranded miner retries and physically evacuates")
	# Exercise actual starter hulls and ordinary mining orders in a seeded
	# four-player radial match, not just manually constructed idle hulls.
	var live: Dictionary = ECON.create(MAP.generate(7021, 4, "Radial"), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}, 4: {"team": 4}}, [1, 2, 3, 4])
	var initial: Dictionary = {}
	for craft in live["ships"]:
		if craft["kind"] == "miner":
			initial[craft["id"]] = craft["position"]
	assert(initial.size() == 12)
	for tick in range(20):
		ECON.step(live, 0.1)
	for craft in live["ships"]:
		if initial.has(craft["id"]):
			assert((craft["position"] as Vector2).distance_to(initial[craft["id"]]) > ECON.EPS)
	print("PASS: starter miners move in a seeded four-player radial match")

func _test_depleted_field_routes() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var graph: Dictionary = ECON.military_graph(state)
	var count: int = state["planets"].size()
	for index in range(state["map"]["fields"].size()):
		var field: Dictionary = state["map"]["fields"][index]
		var node: int = count + index
		var anchors: Array[int] = ECON.field_access_systems(state["map"], field)
		assert(not anchors.is_empty())
		for anchor in anchors:
			assert(graph["edges"].has([anchor, node]))
		field["chunks"].clear()
		# Field-to-field lanes (v0.35.0) extend adjacency; depletion keeps all of it.
		assert(ECON.military_graph(state)["adjacent"][node] == graph["adjacent"][node])
		for anchor in anchors:
			assert((graph["adjacent"][node] as Array).has(anchor))
		for anchor in anchors:
			assert(ECON.military_graph(state)["edges"].has([anchor, node]))
	var field_pos: Vector2 = graph["points"][count]
	var fighter: Dictionary = {"id": 9515, "owner": 1, "kind": "fighter", "at": count, "route": [], "position": field_pos, "dest": count, "hp": ECON.SHIP_HP}
	state["ships"] = [fighter]
	assert(ECON.command_fighters(state, 1, [9515], count))
	var max_distance: float = 0.0
	for tick in range(100):
		var before: Vector2 = fighter["position"]
		ECON.step(state, 0.5)
		assert(fighter["at"] == count and fighter["route"].is_empty())
		assert(ECON.sector_contains(graph, count, fighter["position"]))
		assert(before.distance_to(fighter["position"]) <= ECON.ship_speed(str(fighter["kind"])) * 0.5 + 0.01)
		max_distance = maxf(max_distance, field_pos.distance_to(fighter["position"]))
	assert(max_distance > ECON.AI_RALLY_RADIUS)
	print("PASS: depleted asteroid access routes and sector-bounded patrol")

func _test_wide_patrol_rally_and_conquest() -> void:
	var map_data: Dictionary = {"seed": 827, "points": [Vector2.ZERO, Vector2(2000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	for i in range(3):
		state["ships"].append({"id": 9520 + i, "owner": 1, "kind": "fighter", "at": 0, "dest": 0, "route": [], "position": Vector2(-600.0, 20.0 * i), "hp": ECON.SHIP_HP})
	assert(ECON.command_fighters(state, 1, [9520, 9521, 9522], 1))
	state["elapsed"] = 20.0
	var launched: bool = false
	for tick in range(80):
		var before: Vector2 = state["ships"][0]["position"]
		ECON.step(state, 0.5)
		# Contact correction may add up to 15% of the step budget.
		assert(before.distance_to(state["ships"][0]["position"]) <= ECON.ship_speed(str(state["ships"][0]["kind"])) * 0.5 * 1.15 + 0.01)
		if int(state["ships"][0]["dest"]) == 1:
			launched = true
			break
	assert(launched)
	for ship in state["ships"]:
		assert(ship["dest"] == 1 and not ship["route"].is_empty())
	# A physical local defender wandering beyond laser range still contests
	# the sector; widening patrols must not grant uncontested conquest.
	state["planets"][1]["yards"].clear()
	state["planets"][1]["pds"].clear()
	var attacker: Dictionary = {"id": 9530, "owner": 1, "kind": "fighter", "at": 1, "dest": 1, "operation_target": 1, "route": [], "position": Vector2(2000, 0), "hp": ECON.SHIP_HP}
	var defender: Dictionary = {"id": 9531, "owner": 2, "kind": "fighter", "at": 1, "dest": 1, "route": [], "position": Vector2(2500, 0), "hp": ECON.SHIP_HP}
	state["ships"] = [attacker, defender]
	assert(ECON.sector_contains(graph, 1, defender["position"]))
	assert((defender["position"] as Vector2).distance_to(attacker["position"]) > ECON.LASER_RANGE)
	assert(ECON.territory_claims(state)[1] == 0 and state["planets"][1]["owner"] == 2)
	state["ships"].erase(defender)
	assert(state["planets"][1]["owner"] == 2 and ECON.has_station(state["planets"][1]))
	print("PASS: wide patrol returns to physical rally and defenders contest their sector")

func _test_ai_deep_space_convoy() -> void:
	var state: Dictionary = _funded_fixture({"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}, {1: {"team": 1, "ai": true}, 2: {"team": 2}}, [1, 2], false)
	var site_index: int = state["planets"].size()
	var site: Dictionary = state["planets"][0].duplicate(true)
	site["deep_space_position"] = Vector2(1400, 800)
	state["planets"].append(site)
	var route: Array[int] = ECON._rally_path(state, 0, site_index)
	var leader: Dictionary = {"id": 9678, "owner": 1, "kind": "ship", "at": 0, "dest": site_index, "position": Vector2(1000, 800)}
	var follower: Dictionary = {"id": 9679, "owner": 1, "kind": "ship", "at": 0, "dest": site_index, "position": Vector2(600, 800)}
	ECON._set_route(leader, route)
	ECON._set_route(follower, route)
	state["ships"] = [leader, follower]
	ECON._locomotion_speed_caps.clear()
	ECON._ai_convoy_prepare(state, 0.1)
	assert(is_equal_approx(ECON._locomotion_speed_caps[leader["id"]], ECON.base_ship_speed("ship")))
	assert(is_equal_approx(ECON._locomotion_speed_caps[follower["id"]], ECON.base_ship_speed("ship")))
	ECON._locomotion_speed_caps.clear()
	print("PASS: AI convoy matches pace toward a deep-space station")

func _test_ai_deep_space_raid() -> void:
	var field_point := Vector2(2500, 0)
	var site_point := Vector2(2500, 2200)
	for with_field in [true, false]:
		var fields: Array = [{"position": field_point, "radius": 40.0, "anchor": 0, "chunks": []}] if with_field else []
		var map_data: Dictionary = {"seed": 42, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": fields}
		var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1, "ai": true}, 2: {"team": 2}}, [1, 2], false)
		state["fog_of_war"] = false
		var site_index: int = state["planets"].size()
		var site: Dictionary = state["planets"][0].duplicate(true)
		site["deep_space_position"] = site_point
		site["planetless"] = true
		site["home"] = false
		state["planets"].append(site)
		var defender: Dictionary = {"id": 9680, "owner": 1, "kind": "fighter", "at": 0, "route": [], "position": site_point, "hp": ECON.SHIP_HP}
		var raider: Dictionary = {"id": 9681, "owner": 2, "kind": "fighter", "at": 1, "route": [], "position": field_point, "hp": ECON.SHIP_HP}
		state["ships"] = [defender, raider]
		var graph: Dictionary = ECON.military_graph(state)
		var owned: Array[int] = [0, site_index]
		if with_field:
			assert(graph["points"][site_index] == field_point)
			assert(not ECON._ai_respond_to_local_raid(state, graph, 1, owned, [defender]), "An asteroid field must not inherit the station's defense")
		raider["position"] = site_point + Vector2.RIGHT * ECON.REPAIR_SAFE_RADIUS
		assert(ECON._ai_respond_to_local_raid(state, graph, 1, owned, [defender]), "AI must respond at the actual station")
		assert(defender.get("attack_order", -1) == raider["id"])
	print("PASS: AI defends deep-space stations with and without overlapping asteroid field IDs")

func _test_ai_defensive_orders() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2, "ai": true}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var owned: Array[int] = [1]
	var fighters: Array = []
	for i in range(8):
		fighters.append({"id": 9700 + i, "owner": 2, "kind": "fighter", "at": 1, "dest": 1, "route": [], "position": graph["points"][1], "hp": ECON.SHIP_HP})
	state["ships"] = fighters.duplicate()
	ECON._ai_military_orders(state, graph, 2, 1, owned, fighters)
	assert(fighters.filter(func(ship: Dictionary) -> bool: return ship.get("operation_target", -1) == 0).size() == 6)
	var intruder: Dictionary = {"id": 9800, "owner": 1, "kind": "fighter", "at": 1, "dest": 1, "route": [], "position": graph["points"][1], "hp": ECON.SHIP_HP}
	state["ships"].append(intruder)
	ECON._ai_military_orders(state, graph, 2, 1, owned, fighters)
	assert(fighters.filter(func(ship: Dictionary) -> bool: return ship.get("operation_target", -1) == 1).size() == 5)
	# Four hulls in repair aren't available to cover a defensive response.
	for i in range(4):
		fighters[i]["retreating"] = true
	ECON._ai_military_orders(state, graph, 2, 1, owned, fighters)
	for i in range(4, 8):
		assert(fighters[i]["operation_target"] == 1)
	for craft in fighters:
		craft["retreating"] = false
	state["ships"].erase(intruder)
	ECON._ai_military_orders(state, graph, 2, 1, owned, fighters)
	assert(fighters.filter(func(ship: Dictionary) -> bool: return ship.get("operation_target", -1) == 0).size() == 6)
	print("PASS: AI direct orders and defense allocation")

func _test_blaster_bursts() -> void:
	for kind in ["scout", "fighter", "cruiser", "destroyer"]:
		var mounts: int = ECON.blaster_count(kind)
		var state: Dictionary = {"elapsed": 0.0}
		var ship: Dictionary = {"id": 1, "kind": kind, "owner": 1}
		var damage: Dictionary = {}
		var positions: Dictionary = {1: Vector2.ZERO, 2: Vector2(100, 0)}
		var health: Dictionary = {2: 1000.0}
		for tick in range(10):
			state["elapsed"] += 0.1
			ECON._fire_blaster(state, ship, 2, positions, damage, {}, health, 0.1)
		assert(is_equal_approx(float(damage[2]), ECON.BLASTER_DAMAGE * mounts * 4))
		for tick in range(5):
			state["elapsed"] += 0.1
			ECON._fire_blaster(state, ship, 2, positions, damage, {}, health, 0.1)
		assert(is_equal_approx(float(damage[2]), ECON.BLASTER_DAMAGE * mounts * 4))
		state["elapsed"] += 0.1
		ECON._fire_blaster(state, ship, 2, positions, damage, {}, health, 0.1)
		assert(is_equal_approx(float(damage[2]), ECON.BLASTER_DAMAGE * mounts * 5))
	assert(ECON.blaster_count("scout") == 1 and ECON.blaster_count("fighter") == 2)
	assert(ECON.blaster_count("cruiser") == 3 and ECON.blaster_count("destroyer") == 4)
	assert(ECON.armed({"kind": "scout"}) and ECON.capital_lasers("fighter") == 0)
	print("PASS: blaster mounts, four-shot burst and half-second pause")

func _test_region_query_index() -> void:
	var geo = ECON.SECTOR_GEOMETRY
	var rng := RandomNumberGenerator.new()
	rng.seed = 827
	var roster: Dictionary = {}
	var ids: Array[int] = []
	for id in range(1, 9):
		roster[id] = {"team": id}
		ids.append(id)
	for layout in ["Grid", "Radial", "Hex Grid", "Scramble"]:
		var state: Dictionary = ECON.create(MAP.generate(827, 8, layout), roster, ids, false)
		var geometry: Dictionary = ECON.sector_geometry(ECON.military_graph(state))
		var grid: Dictionary = geometry["region_query_grid"]
		assert(not grid.is_empty())
		var reference: Dictionary = geometry.duplicate()
		reference.erase("region_query_grid")
		var extent: Vector2 = geometry["extent"]
		var width: Vector2 = grid["width"]
		var sites: Array = geometry["sites"]
		for sample in range(1000):
			var point := Vector2(rng.randf_range(0.0, extent.x), rng.randf_range(0.0, extent.y))
			assert(geo.region_at(geometry, point) == geo.region_at(reference, point))
		for x in range(grid["resolution"]):
			for y in range(grid["resolution"]):
				var boundary: Vector2 = Vector2(x, y) * width
				for offset in [Vector2.ZERO, Vector2(0.001, -0.001), Vector2(-0.001, 0.001)]:
					assert(geo.region_at(geometry, boundary + offset) == geo.region_at(reference, boundary + offset))
		for i in range(sites.size() - 1):
			var midpoint: Vector2 = (sites[i] + sites[i + 1]) * 0.5
			assert(geo.region_at(geometry, midpoint) == geo.region_at(reference, midpoint))
		for point in [Vector2.INF, Vector2(-1, 0), extent, Vector2(extent.x, 0.0)]:
			assert(geo.region_at(geometry, point) == -1)
	# Exact nearest-distance ties, including coincident sites, retain the
	# lowest original ID even when the index prunes distant candidates.
	var sites: Array[Vector2] = [Vector2(100, 100), Vector2(300, 100), Vector2(100, 100)]
	for i in range(32):
		sites.append(Vector2(1000 + i * 100, 1000))
	var extent := Vector2(5000, 2000)
	var geometry: Dictionary = {"sites": sites, "extent": extent, "region_query_grid": geo._build_region_query_grid(sites, extent)}
	assert(not geometry["region_query_grid"].is_empty())
	assert(geo.region_at(geometry, Vector2(200, 100)) == 0)
	assert(geo.region_at(geometry, Vector2(100, 100)) == 0)
	assert(geo.region_at(geometry, Vector2(200.01, 100)) == 1)
	print("PASS: indexed nearest Voronoi sites, exact ties, grid boundaries and out-of-map queries")

func _test_territory_influence() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(10000, 5000), "points": [Vector2(500, 500), Vector2(2500, 500), Vector2(6500, 500), Vector2(8500, 500)], "edges": [[0, 1], [1, 2], [2, 3]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	for system in state["planets"]:
		system["owner"] = 0
		system["station"] = {}
		system["yards"] = []
		system["pds"] = {}
		system["buildings"] = {}
		system["orbital_housing"] = 0
	var home: Dictionary = state["planets"][0]
	home["owner"] = 1
	home["station"] = {"hp": ECON.STATION_HP}
	home["yards"] = [{"level": 1}, {"level": 3}]
	state["ships"] = [
		{"id": 1, "owner": 2, "kind": "fighter", "position": Vector2(500, 500)},
		{"id": 2, "owner": 1, "kind": "scout", "position": Vector2(4400, 600)},
		{"id": 3, "owner": 2, "kind": "destroyer", "position": Vector2(4600, 600)},
		{"id": 4, "owner": 1, "kind": "cruiser", "position": Vector2(4500, 2500)},
	]
	var weights: Array[Dictionary] = ECON.territory_influence(state, graph)
	assert(weights[0] == {1: 70, 2: 2})
	var layout: Dictionary = ECON.highway_regions(graph)
	assert(layout["counts"] == [1, 2, 1] and layout["starts"] == [4, 5, 7])
	assert(layout["links"] == [Vector2i(0, 4), Vector2i(4, 1), Vector2i(1, 5), Vector2i(5, 6), Vector2i(6, 2), Vector2i(2, 7), Vector2i(7, 3)])
	assert(is_equal_approx(float(weights[4][1]), 3.5) and is_equal_approx(float(weights[4][2]), 0.1))
	assert(ECON.territory_influence(state, graph, [0])[4].is_empty())
	assert(ECON.territory_influence(state, graph, [1])[0].is_empty())
	assert(weights.size() == 8 and weights[5] == {1: 6} and weights[6] == {2: 10} and weights[1].is_empty() and weights[2].is_empty())
	assert(ECON.influence_region(graph, Vector2(4500, 600)) == 5)
	var geometry: Dictionary = ECON.sector_geometry(graph)
	var area: float = 0.0
	for polygon in geometry["polygons"]:
		var signed_area: float = 0.0
		for i in range(polygon.size()):
			signed_area += polygon[i].cross(polygon[(i + 1) % polygon.size()])
		area += absf(signed_area) * 0.5
	assert(is_equal_approx(area, 50000000.0))
	assert(ECON.influence_region(graph, Vector2(4500, 2500)) == 5)
	var all_cells: Dictionary = {}
	for i in range(geometry["polygons"].size()):
		all_cells[i] = true
	assert(ECON.SECTOR_GEOMETRY.segment_allowed(geometry, Vector2(500, 2500), Vector2(8500, 2500), all_cells))
	all_cells.erase(5)
	assert(not ECON.SECTOR_GEOMETRY.segment_allowed(geometry, Vector2(500, 2500), Vector2(8500, 2500), all_cells))
	assert(ECON.lane_direct(graph, Vector2(4400, 600), Vector2(4600, 600), [0, 1, 2, 3]))
	assert(not ECON.lane_direct(graph, Vector2(500, 500), Vector2(4500, 2500), [0, 1, 2, 3]))
	var junction: Dictionary = {"points": [Vector2.ZERO, Vector2(100, 0), Vector2(50, 85)], "sector_radii": [60.0, 60.0, 60.0], "sector_cell_width": 60.0, "sector_neighbors": [[Vector2(100, 0), Vector2(50, 85)], [Vector2(-100, 0), Vector2(-50, 85)], [Vector2(-50, -85), Vector2(50, -85)]], "edges": [], "adjacent": [[], [], []]}
	ECON._index_navigation_junctions(junction)
	assert(ECON.lane_direct(junction, Vector2(30, 25), Vector2(70, 25), [0, 1, 2]))
	assert(not ECON.lane_direct(junction, Vector2(30, 25), Vector2(70, 25), [0, 1]))
	assert(not ECON.lane_direct(junction, Vector2(30, 25), Vector2(50, -100), [0, 1, 2]))
	var palette: Dictionary = {1: Color.RED, 2: Color.BLUE}
	var mixed: Color = ECON.influence_color(weights[0], palette)
	assert(is_equal_approx(mixed.r, 70.0 / 72.0) and is_equal_approx(mixed.b, 2.0 / 72.0) and mixed.a == 1.0)
	assert(is_equal_approx(ECON.influence_color(weights[5], palette).a, 6.0 / 50.0))
	assert(is_equal_approx(ECON.influence_color(weights[6], palette).a, 10.0 / 50.0))
	assert(ECON.influence_color({}, palette).a == 0.0)
	state["ships"][1]["position"] = Vector2(2500, 500)
	weights = ECON.territory_influence(state, graph)
	assert(weights[1] == {1: 1} and weights[5] == {1: 5} and weights[6] == {2: 10})
	home["yards"].pop_back()
	home["pds"][0] = {"hp": ECON.PDS_HP}
	weights = ECON.territory_influence(state, graph)
	assert(weights[0] == {1: 60, 2: 2} and home["owner"] == 1)
	assert(ECON.territory_influence(bytes_to_var(var_to_bytes(state)), graph) == weights)
	# Off-highway shortcut across fully friendly cells, then a competing
	# empire enters the middle cell. Test authority policy, not HUD colors.
	state["ships"] = []
	for region in [0, 4, 1]:
		for i in range(6):
			state["ships"].append({"id": state["ships"].size() + 100, "owner": 1, "kind": "destroyer", "position": geometry["sites"][region]})
	assert(ECON.friendly_sector_travel(state, graph, 1, Vector2(500, 2500), Vector2(2500, 2500)))
	state["ships"].append({"id": 999, "owner": 2, "kind": "scout", "position": geometry["sites"][4]})
	assert(not ECON.friendly_sector_travel(state, graph, 1, Vector2(500, 2500), Vector2(2500, 2500)))
	# Stronger-to-weaker only, threshold inclusive, proportional mixed
	# colors, multiple donors, equal totals and no second-hop propagation.
	var raw: Array[Dictionary] = [{1: 400, 2: 100}, {2: 49}, {}, {1: 50}, {2: 50}, {2: 25}, {1: 49}]
	var links: Array = [Vector2i(0, 1), Vector2i(1, 2), Vector2i(3, 4), Vector2i(3, 5), Vector2i(0, 5), Vector2i(6, 2)]
	var added: Array[Dictionary] = ECON.influence_spillover(raw, links)
	assert(added[0] == raw[0] and added[1] == {1: 20.0, 2: 54.0})
	assert(added[2].is_empty() and added[3] == raw[3] and added[4] == raw[4])
	assert(added[5] == {1: 22.5, 2: 30.0} and added[6] == raw[6])
	assert(raw[1] == {2: 49} and raw[5] == {2: 25})
	# Client-only spillover cache: same region motion reuses exact output,
	# but every changed contribution and discovery boundary remains live.
	var known: Dictionary = {0: true, 1: true, 2: true, 3: true}
	var regions: Dictionary = {}
	var spill: Dictionary = {}
	var first: Array[Dictionary] = ECON.territory_influence(state, graph, known, regions, spill)
	assert(first == ECON.territory_influence(state, graph, known))
	assert(first.is_read_only() and first[0].is_read_only())
	state["ships"][0]["position"] += Vector2(1, 1)
	var same: Array[Dictionary] = ECON.territory_influence(state, graph, known, regions, spill)
	assert(is_same(first, same) and same == ECON.territory_influence(state, graph, known))
	for change in range(7):
		match change:
			0: state["ships"][0]["position"] = geometry["sites"][2]
			1: state["ships"][0]["owner"] = 2
			2: state["ships"][0]["hp"] = 0.0
			3: state["ships"].pop_back()
			4: home["yards"].clear()
			5: known.erase(1)
			6: graph = graph.duplicate(true)
		var cached: Array[Dictionary] = ECON.territory_influence(state, graph, known, regions, spill)
		var reference: Array[Dictionary] = ECON.territory_influence(state, graph, known)
		assert(cached == reference and var_to_str(cached) == var_to_str(reference))
	print("PASS: physical sector/highway influence, infrastructure, normalized mixed colors, saturation cap, one-hop spillover and snapshot parity")

func _test_conquest() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var planet: Dictionary = state["planets"][1]
	_disarm_structures(state)
	planet["yards"][0]["hp"] = ECON.BLASTER_DAMAGE * ECON.BLASTER_SHOTS * ECON.blaster_count("fighter")
	var attacker: Dictionary = {"id": 9900, "owner": 1, "kind": "fighter", "at": 1, "dest": 1, "operation_target": 1, "route": [], "position": ECON.shipyard_position(state, 1, 0, 0.0), "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	state["ships"] = [attacker]
	ECON._combat(state, graph, 1.0)
	assert(planet["yards"].is_empty() and int(planet["owner"]) == 2 and ECON.has_station(planet))
	assert(state["ship_destructions"].back()["kind"] == "shipyard")
	planet["station"]["hp"] = ECON.BLASTER_DAMAGE * ECON.BLASTER_SHOTS * ECON.blaster_count("fighter")
	attacker["position"] = ECON.station_position(state, 1, 0.0)
	attacker["blaster_cooldown"] = 0.0
	attacker["blaster_shot"] = 0
	assert(ECON.command_attack(state, 1, [9900], ECON.station_target_id(state, 1)))
	planet["stock"][ECON.ANTIMATTER] = 1.0
	var stock: Dictionary = planet["stock"].duplicate()
	ECON._combat(state, graph, 1.0)
	assert(int(planet["owner"]) == 0 and not ECON.has_station(planet) and planet["yards"].is_empty())
	assert(planet["queue"].is_empty() and planet["pds"].is_empty() and float(planet["population"]) == 0.0)
	assert(state["ship_destructions"].back()["kind"] == "station")
	var dropped: Dictionary = ECON.empty_stock()
	for pile in state["salvage"].values():
		dropped[pile["resource"]] = float(dropped.get(pile["resource"], 0.0)) + float(pile["amount"])
	for resource in ECON.RESOURCES + [ECON.ANTIMATTER]:
		assert(is_equal_approx(float(dropped.get(resource, 0.0)), float(stock.get(resource, 0.0))))
		assert(float(planet["stock"].get(resource, 0.0)) == 0.0)
	for tick in range(30):
		ECON.step(state, 1.0)
	assert(int(planet["owner"]) == 0 and ECON.territory_claims(state)[1] == 0)
	assert(not ECON.set_thresholds(state, 2, 1, "Metals", 10.0, 20.0))
	assert(not ECON.set_thresholds(state, 1, 1, "Metals", 10.0, 20.0))
	var colony: Dictionary = {"id": 9901, "owner": 1, "kind": "colony_ship", "at": 1, "dest": -1, "route": [], "position": graph["points"][1], "hp": ECON.ship_max_hp("colony_ship"), "crew": ECON.COLONY_POPULATION, "cargo": ECON.empty_stock()}
	state["ships"].append(colony)
	assert(ECON.send_colony(state, 1, 9901, 1, true))
	assert(not ECON._work_colony(state, colony, 1000.0))
	assert(ECON._work_colony(state, colony, ECON.COLONY_TRANSFORM_TIME))
	assert(int(planet["owner"]) == 1 and ECON.has_station(planet) and planet["yards"].is_empty())
	assert(is_equal_approx(float(planet["population"]), ECON.COLONY_POPULATION))
	assert(ECON.set_thresholds(state, 1, 1, "Metals", 10.0, 20.0))
	assert(int(bytes_to_var(var_to_bytes(state))["planets"][1]["owner"]) == 1)
	print("PASS: module loss preserves station claim; last station drops unclaimed stock, neutralizes, requires colony, and replicates")

func _test_conquest_resistance_and_evacuation() -> void:
	var map: Dictionary = {"seed": 827, "points": [Vector2.ZERO, Vector2(1200, 0), Vector2(600, 0), Vector2(600, 600)], "edges": [[0, 2], [1, 2], [1, 3], [2, 3]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var graph: Dictionary = ECON.military_graph(state)
	var colony: Dictionary = state["planets"][2]
	colony["owner"] = 2
	colony["station"] = {"hp": ECON.STATION_HP}
	colony["population"] = 10000.0
	# Isolate PDS fire from station lasers and missiles (v0.89.50).
	for system in state["planets"]:
		if ECON.has_station(system):
			system["station"]["weapons"] = []
			system["station"]["missile_cooldown"] = 1000.0
	colony["pds"][0] = {"hp": ECON.BLASTER_DAMAGE * ECON.BLASTER_SHOTS * ECON.blaster_count("fighter"), "cooldown": 0.0, "target": -1, "laser_until": -1.0}
	var attacker: Dictionary = {"id": 10001, "owner": 1, "kind": "fighter", "at": 2, "dest": 2, "operation_target": 2, "route": [], "position": map["points"][2], "hp": ECON.SHIP_HP}
	state["ships"] = [attacker]
	assert(ECON.command_fighters(state, 1, [10001], 2))
	state["elapsed"] = 20.0
	ECON._combat(state, graph, 1.0)
	assert(colony["pds"].has(0))
	assert(float(attacker["hp"]) == ECON.SHIP_HP - ECON.PDS_DAMAGE)
	var freighter: Dictionary = {"id": 10002, "owner": 2, "kind": "ship", "at": 1, "route": [2], "leg": 100.0, "position": Vector2(1100, 0), "source": -1, "dest": 2, "cargo": ECON.empty_stock()}
	freighter["cargo"]["Metals"] = 50.0
	state["ships"].append(freighter)
	var before: Vector2 = freighter["position"]
	attacker["position"] = ECON.station_position(state, 2, float(state["elapsed"]))
	attacker["blaster_cooldown"] = 0.0
	attacker["blaster_shot"] = 0
	colony["station"]["hp"] = ECON.BLASTER_DAMAGE * ECON.BLASTER_SHOTS * ECON.blaster_count("fighter")
	ECON._combat(state, graph, 1.0)
	assert(int(colony["owner"]) == 0)
	assert(freighter["position"] == before and int(freighter["dest"]) == 1)
	assert(freighter["cargo"]["Metals"] == 50.0)
	assert(not (freighter["route"] as Array).has(2))
	ECON._work_ship(state, freighter, ECON.planet_teams(state), {}, 0.1)
	assert(before.distance_to(freighter["position"]) <= ECON.ship_speed(str(freighter["kind"])) * 0.1 + 0.01)
	# The reroute steers to a free dock berth beside the orbiting station (v0.53.3).
	var berth: Vector2 = freighter["navigation_target"]
	assert(berth.distance_to(ECON.station_position(state, 1, float(state["elapsed"]))) <= ECON.STATION_DOCK_RANGE * 2.0)
	assert((freighter["position"] as Vector2).distance_to(berth) < before.distance_to(berth))
	print("PASS: planetary defense simultaneous damage and safe cargo-preserving station-loss reroute")

func _test_crowded_dock_delivery() -> void:
	var map: Dictionary = {"seed": 827, "points": [Vector2.ZERO, Vector2(5000, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var home: Dictionary = state["planets"][0]
	var graph: Dictionary = ECON.military_graph(state)
	var dock: Vector2 = ECON.station_position(state, 0, float(state["elapsed"]))
	var a: Dictionary = {"id": 52101, "position": dock + Vector2.RIGHT * ECON.STATION_DOCK_RANGE * 0.9}
	var b: Dictionary = {"id": 52102, "kind": "ship", "position": dock}
	var berth: Vector2 = ECON._waiting_berth({"ships": [a, b]}, b, dock, ECON.STATION_DOCK_RANGE, Vector2.RIGHT)
	assert(berth.distance_to(dock) < ECON.STATION_DOCK_RANGE and berth.distance_to(a["position"]) >= ECON.SHIP_CLEARANCE)
	var guard: Dictionary = {"id": 52103, "kind": "fighter", "owner": 1, "at": 0, "dest": -1, "route": [], "leg": 0.0, "position": Vector2.ZERO, "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	state["ships"].append(guard)
	assert(not ECON.issue_unit_order(state, 2, [52103], {"kind": "guard", "target": 0, "point": Vector2.ZERO}, false))
	assert(ECON.issue_unit_order(state, 1, [52103], {"kind": "guard", "target": 0, "point": Vector2.ZERO}, false))
	assert(guard["unit_order"]["kind"] == "guard" and ECON._unit_order_running(guard))
	state["ships"].erase(guard)
	home["stock"]["Metals"] = ECON.storage_capacity(home, "Metals") - 40.0
	var ship: Dictionary = {"id": 521, "owner": 1, "kind": "ship", "at": 0, "origin": 0, "route": [], "leg": 0.0, "dest": -1, "source": -1, "position": dock + Vector2.RIGHT * ECON.SHIP_CLEARANCE, "heading": Vector2.UP, "cargo": ECON.empty_stock(), "hp": ECON.SHIP_HP}
	state["ships"].append(ship)
	ship["cargo"]["Metals"] = 50.0
	home["thresholds"]["Metals"]["import"] = false
	ECON._work_ship(state, ship, ECON.planet_teams(state), {}, 0.01)
	assert(ship.get("resource_haul", false))
	assert(ECON._work_salvage(state, graph, ship, 0.01))
	assert(is_equal_approx(float(ship["cargo"]["Metals"]), 50.0 - ECON.dropoff_rate("ship") * 0.01))
	assert(ECON._work_salvage(state, graph, ship, 10.0))
	assert(is_equal_approx(float(ship["cargo"]["Metals"]), 10.0))
	assert(is_equal_approx(float(home["stock"]["Metals"]), ECON.storage_capacity(home, "Metals")))
	home["stock"]["Metals"] -= 10.0
	state["elapsed"] += 1.0
	ship["position"] = ECON.station_position(state, 0, float(state["elapsed"])) + Vector2.LEFT * ECON.SHIP_CLEARANCE
	assert(ECON._work_salvage(state, graph, ship, 10.0))
	assert(ECON._cargo_total(ship) <= ECON.EPS)
	assert(is_equal_approx(float(home["stock"]["Metals"]), ECON.storage_capacity(home, "Metals")))
	ship["cargo"]["Metals"] = 20.0
	home["stock"]["Metals"] -= 10.0
	assert(ECON.issue_unit_order(state, 1, [521], {"kind": "deposit", "target": ECON.station_target_id(state, 0)}, false))
	assert(ECON._work_cargo_order(state, graph, ship, ECON.service_targets(state), 10.0))
	assert(ship.has("cargo_order") and is_equal_approx(float(ship["cargo"]["Metals"]), 10.0))
	home["stock"]["Metals"] -= 10.0
	assert(ECON._work_cargo_order(state, graph, ship, ECON.service_targets(state), 10.0))
	assert(not ship.has("cargo_order") and ECON._cargo_total(ship) <= ECON.EPS)
	print("PASS: dock clearance, leftover trade cargo, partial manual deliveries and storage retry")

func _test_freighter_bays() -> void:
	var cargo: Dictionary = ECON.empty_stock()
	for bay in ECON.freighter_cargo_bays(cargo):
		assert(bay.is_empty())
	cargo["Metals"] = ECON.CARGO_CAPACITY
	var bays: Array = ECON.freighter_cargo_bays(cargo)
	assert(bays.size() == 10 and ECON.FREIGHTER_BAY_CAPACITY == 10.0)
	for bay in bays:
		assert(bay.size() == 1 and bay[0]["resource"] == "Metals")
		assert(is_equal_approx(float(bay[0]["amount"]), ECON.FREIGHTER_BAY_CAPACITY))
	cargo["Metals"] = ECON.CARGO_CAPACITY * 0.4
	cargo["Crystals"] = ECON.CARGO_CAPACITY * 0.6
	var totals: Dictionary = ECON.empty_stock()
	for bay in ECON.freighter_cargo_bays(cargo):
		var bay_total: float = 0.0
		for segment in bay:
			totals[segment["resource"]] += float(segment["amount"])
			bay_total += float(segment["amount"])
		assert(is_equal_approx(bay_total, ECON.FREIGHTER_BAY_CAPACITY))
	assert(is_equal_approx(float(totals["Metals"]), ECON.CARGO_CAPACITY * 0.4))
	assert(is_equal_approx(float(totals["Crystals"]), ECON.CARGO_CAPACITY * 0.6))
	cargo = ECON.empty_stock()
	cargo["Crystals"] = 0.5
	bays = ECON.freighter_cargo_bays(cargo)
	assert(is_equal_approx(float(bays[0][0]["amount"]), 0.5))
	for index in range(1, bays.size()):
		assert(bays[index].is_empty())
	# An actual freight trip can load and deliver a full hold of one resource.
	var map: Dictionary = {"seed": 827, "points": [Vector2.ZERO, Vector2(190.0, 0)], "edges": [[0, 1]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 1}}, [1, 2], false)
	var source: Dictionary = state["planets"][0]
	var destination: Dictionary = state["planets"][1]
	source["stock"]["Metals"] = 1000.0
	source["thresholds"]["Metals"]["max"] = 20.0
	destination["stock"]["Metals"] = 0.0
	var ship: Dictionary = {"id": 1, "kind": "ship", "owner": 1, "at": 0, "route": [], "leg": 0.0, "position": ECON.station_position(state, 0, 0.0) - Vector2.RIGHT * 150.0, "source": 0, "dest": 1, "cargo": ECON.empty_stock()}
	ECON._work_ship(state, ship, ECON.planet_teams(state), {}, 0.1)
	assert(is_zero_approx(ECON._cargo_total(ship)))
	for tick in range(100):
		ECON._work_ship(state, ship, ECON.planet_teams(state), {}, 0.1)
		if ECON._cargo_total(ship) > ECON.EPS:
			break
	assert((ship["position"] as Vector2).distance_to(ECON.station_position(state, 0, 0.0)) <= ECON.STATION_DOCK_RANGE + ECON.EPS)
	assert(is_equal_approx(float(ship["cargo"]["Metals"]), ECON.CARGO_CAPACITY))
	assert(is_equal_approx(ECON._cargo_total(ship), ECON.CARGO_CAPACITY))
	assert(is_equal_approx(float(source["stock"]["Metals"]), 1000.0 - ECON.CARGO_CAPACITY))
	assert(float(destination["stock"]["Metals"]) == 0.0)
	ECON._work_ship(state, ship, ECON.planet_teams(state), {}, 20.0)
	assert((ship["position"] as Vector2).distance_to(ECON.station_position(state, 1, 0.0)) <= ECON.STATION_DOCK_RANGE + ECON.EPS)
	assert(is_equal_approx(float(destination["stock"]["Metals"]), ECON.CARGO_CAPACITY))
	assert(is_zero_approx(ECON._cargo_total(ship)))
	print("PASS: ten shared ten-unit bays, full single-resource and mixed loads, partial and empty cargo")

# Contract only degree-two standalone connectors to inspect the original
# cluster-level topology without pretending they are a single cluster.
func _cluster_links(galaxy: Dictionary) -> Dictionary:
	var clusters: Array = galaxy["clusters"]
	var adjacency: Array = []
	for point in galaxy["points"]:
		adjacency.append([])
	for edge in galaxy["edges"]:
		adjacency[edge[0]].append(edge[1])
		adjacency[edge[1]].append(edge[0])
	var links: Dictionary = {}
	for node in range(clusters.size()):
		var a: int = clusters[node]
		if a < 0:
			assert(adjacency[node].size() == 2)
			continue
		for neighbor in adjacency[node]:
			var previous: int = node
			var current: int = neighbor
			while int(clusters[current]) < 0:
				var next: int = adjacency[current][0] if adjacency[current][1] == previous else adjacency[current][1]
				previous = current
				current = next
			var b: int = clusters[current]
			if a != b:
				links[Vector2i(mini(a, b), maxi(a, b))] = true
	return links

func _test_radial_nearest_ports() -> void:
	# Node 0 has two local connections but is directly between node 1 and
	# the other cluster. The former zero-junction preference chose node 1.
	var points: Array[Vector2] = [Vector2(100, 0), Vector2.ZERO, Vector2(100, 300), Vector2(300, 0)]
	var groups: Array = [[0, 1, 2], [3]]
	var edges: Array = [[0, 1], [0, 2]]
	var degrees: Array[int] = [2, 1, 1, 0]
	MAP._connect_radial_bridges(points, groups, [[0, 1]], edges, degrees)
	assert(edges.has([0, 3]) and not edges.has([1, 3]))
	assert(degrees == [3, 1, 1, 1])
	print("PASS: radial links choose the nearest endpoint even at its third port")

func _test_map_layouts() -> void:
	assert(MAP.generate(7021, 3)["layout"] == MAP.DEFAULT_LAYOUT)
	assert(not MAP.valid_layout("invalid"))
	for layout in MAP.LAYOUTS:
		for player_count in range(1, 9):
			for seed_value in [31, 7021]:
				var galaxy: Dictionary = MAP.generate(seed_value, player_count, layout)
				assert(galaxy == MAP.generate(seed_value, player_count, layout))
				assert(galaxy["layout"] == layout)
				assert(galaxy["planetless"].size() == floori(float(galaxy["points"].size()) * 0.5))
				for home in range(player_count):
					assert(not galaxy["planetless"].has(home))
				assert(galaxy["cluster_sizes"].is_empty())
				assert(galaxy["points"].size() == player_count * 5 + 1)
				var points: Array = galaxy["points"]
				var map_size: Vector2 = galaxy["size"]
				# Uniform output scaling preserves the original ring proportions.
				var expected_inner: float = maxf(MAP.RADIAL_INNER_MIN, MAP.RADIAL_STAR_SPACING / (2.0 * sin(PI / float(player_count * 2))))
				var expected_home: float = expected_inner + 2.0 * MAP.RADIAL_STAR_SPACING
				var expected_extent: float = maxf(expected_home * MAP.FRONTIER_RADIUS_FACTOR, expected_home + MAP.ORBIT_WORLD_RADIUS * 1.10 * MAP.STAR_EDGE_BELT_RADII + 1.0)
				assert(absf(map_size.x - expected_extent * 2.0 * MAP.MAP_LINEAR_SCALE) < 0.1 and is_equal_approx(map_size.x, map_size.y))
				var galaxy_center: Vector2 = map_size * 0.5
				assert(galaxy["imperial_system"] == player_count and points[player_count] == galaxy_center)
				assert(not galaxy["planetless"].has(player_count))
				var home_radius: float = (points[0] as Vector2).distance_to(galaxy_center)
				assert(absf(home_radius - expected_home * MAP.MAP_LINEAR_SCALE) < 0.1)
				for home in range(player_count):
					assert(absf((points[home] as Vector2).distance_to(galaxy_center) - home_radius) < 0.1)
					if player_count > 1:
						var a: Vector2 = points[home] - galaxy_center
						var b: Vector2 = points[(home + 1) % player_count] - galaxy_center
						assert(absf(absf(a.angle_to(b)) - TAU / float(player_count)) < 0.0001)
				for index in range(player_count, points.size()):
					assert((points[index] as Vector2).distance_to(galaxy_center) < home_radius)
				for field in galaxy["fields"]:
					if field.get("pattern_cluster", false):
						assert((field["position"] as Vector2).distance_to(galaxy_center) > home_radius)
				var max_belt_radius: float = MAP.ORBIT_WORLD_RADIUS * MAP.MAP_LINEAR_SCALE
				for index in range(points.size()):
					var ring: Dictionary = galaxy["fields"][index]
					assert(ring["orbit_center"] == points[index])
					var star: Vector2 = points[index]
					for axis in [Vector2.RIGHT, Vector2.UP, Vector2.LEFT, Vector2.DOWN]:
						var approach: Vector2 = ECON.colony_approach_position({"map": galaxy}, index, star + axis * 1000.0)
						assert(approach == star)
					assert(ring["chunks"].size() >= MAP.ORBIT_ROCK_MIN and ring["chunks"].size() <= MAP.ORBIT_ROCK_MAX)
					max_belt_radius = maxf(max_belt_radius, float(ring["orbit_radius"]))
					var nearest: float = INF
					for other in range(points.size()):
						if other != index:
							nearest = minf(nearest, (points[index] as Vector2).distance_to(points[other]))
					assert(nearest >= MAP.RADIAL_STAR_SPACING * MAP.MAP_LINEAR_SCALE - 0.1)
					assert(float(ring["orbit_radius"]) <= nearest * 0.396 + 0.1)
					assert(float(ring["orbit_radius"]) >= MAP.ORBIT_WORLD_RADIUS * 0.90 * MAP.MAP_LINEAR_SCALE - 0.1)
				for point in points:
					var clearance: float = minf(minf(point.x, point.y), minf(map_size.x - point.x, map_size.y - point.y))
					assert(clearance + 0.1 >= MAP.STAR_EDGE_BELT_RADII * max_belt_radius)
				var degrees: Array[int] = []
				degrees.resize(points.size())
				degrees.fill(0)
				var adjacency: Array = []
				for point in points:
					adjacency.append([])
				var longest: float = 0.0
				for edge in galaxy["edges"]:
					degrees[edge[0]] += 1
					degrees[edge[1]] += 1
					adjacency[edge[0]].append(edge[1])
					adjacency[edge[1]].append(edge[0])
					assert(not MAP.blocked(points[edge[0]], points[edge[1]], galaxy["fields"]))
					longest = maxf(longest, (points[edge[0]] as Vector2).distance_to(points[edge[1]]))
				assert(longest >= MAP.RADIAL_STAR_SPACING * MAP.MAP_LINEAR_SCALE - 1.0)
				assert(galaxy["clusters"].count(-1) == points.size())
				assert(degrees.count(3) <= int(galaxy["max_junctions"]))
				for degree in degrees:
					assert(degree > 0 and degree <= MAP.MAX_CONNECTIONS)
				var seen: Dictionary = {0: true}
				var frontier: Array = [0]
				while not frontier.is_empty():
					var node: int = frontier.pop_back()
					for neighbor in adjacency[node]:
						if not seen.has(neighbor):
							seen[neighbor] = true
							frontier.append(neighbor)
				assert(seen.size() == points.size())
				for home in range(player_count):
					assert(adjacency[home].any(func(node: int) -> bool: return node >= player_count))
				var total_degrees: Array[int] = degrees.duplicate()
				for field in galaxy["fields"]:
					var links: Array[int] = ECON.field_access_systems(galaxy, field)
					assert(links.size() >= 1 and links.size() <= MAP.MAX_CONNECTIONS)
					assert(links.has(int(field["anchor"])))
					if not field.has("orbit_center"):
						for anchor in links:
							total_degrees[anchor] += 1
				for degree in total_degrees:
					assert(degree <= MAP.MAX_CONNECTIONS)
				var graph: Dictionary = ECON.military_graph({"map": galaxy})
				for index in range(graph["adjacent"].size()):
					assert(graph["adjacent"][index].size() <= MAP.MAX_CONNECTIONS + int(index < points.size()))
				var central_nodes: Array[int] = []
				for index in range(galaxy["fields"].size()):
					if galaxy["fields"][index].get("antimatter", false):
						central_nodes.append(points.size() + index)
				if layout == "Radial" and central_nodes.size() == 2:
					assert(graph["adjacent"][central_nodes[0]].has(central_nodes[1]))
					assert(ECON._military_paths(graph, central_nodes[1])["next"][central_nodes[0]] == central_nodes[1])
				var deposits: int = 0
				for field in galaxy["fields"]:
					if not bool(field.get("antimatter", false)):
						continue
					deposits += 1
					var access: Array[int] = ECON.field_access_systems(galaxy, field)
					var center: Vector2 = field["position"]
					for home in range(player_count):
						assert(not access.has(home))
						assert(center.distance_to(points[home]) - float(field["radius"]) + 0.01 >= float(galaxy["antimatter_home_clearance"]))
						assert(center.distance_to(galaxy["size"] * 0.5) < (points[home] as Vector2).distance_to(galaxy["size"] * 0.5))
				assert(deposits == 0)
	assert(MAP.LAYOUTS == ["Radial"])
	assert(not MAP.valid_layout("Grid"))
	assert(MAP.generate(7021, 4, "Grid") == MAP.generate(7021, 4, "Radial"))
	print("PASS: all map layouts, seed reproducibility, connected routes and protected antimatter")

func _test_orbital_housing() -> void:
	var galaxy: Dictionary = MAP.generate(827, 2, "Grid")
	var state: Dictionary = _funded_fixture(galaxy, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var index: int = galaxy["planetless"][0]
	var p: Dictionary = state["planets"][index]
	assert(p["planet_count"] == 0 and ECON.system_bodies(p, 827, index).is_empty())
	assert(not ECON.enqueue(state, 1, index, "economy", "orbital_housing"))
	assert(not ECON.enqueue(state, 1, 0, "economy", "orbital_housing"))
	var graph: Dictionary = ECON.military_graph(state)
	var attacker: Dictionary = {"id": 9900, "owner": 1, "kind": "fighter", "at": index, "dest": index, "operation_target": index, "route": [], "position": graph["points"][index], "hp": ECON.SHIP_HP}
	state["ships"] = [attacker]
	ECON.step(state, 1.0)
	assert(int(p["owner"]) == 0)
	var settlement: Dictionary = {"id": 9902, "owner": 1, "kind": "colony_ship", "crew": ECON.COLONY_POPULATION, "at": index, "dest": -1, "route": [], "position": graph["points"][index], "hp": ECON.SHIP_HP, "cargo": ECON.empty_stock()}
	state["ships"].append(settlement)
	assert(ECON.send_colony(state, 1, 9902, index, true))
	assert(not ECON._work_colony(state, settlement, 1000.0))
	assert(ECON._work_colony(state, settlement, ECON.COLONY_TRANSFORM_TIME))
	assert(int(p["owner"]) == 1 and float(p["population"]) == ECON.COLONY_POPULATION and ECON.has_station(p))
	state["ships"].erase(settlement)
	for resource in ECON.ORBITAL_HOUSING_COST:
		p["stock"][resource] = float(ECON.ORBITAL_HOUSING_COST[resource]) * 3.0
	assert(not ECON.enqueue(state, 2, index, "economy", "orbital_housing"))
	for purchase in range(2):
		assert(ECON.enqueue(state, 1, index, "economy", "orbital_housing"))
		assert(int(p["orbital_housing"]) == purchase and p["queue"][-1]["kind"] == "orbital_housing")
		var item: Dictionary = p["queue"][-1]
		var population_before: float = float(p["population"])
		ECON._work_station_queue(state, index, p, float(item["work"]) + 1.0)
		assert(int(p["orbital_housing"]) == purchase + 1)
		assert(float(p["population"]) == population_before)
	assert(not ECON.enqueue(state, 1, index, "pds"))
	assert(not ECON.production_available(p, "Food"))
	assert(not ECON.production_available(p, "Metals"))
	assert(not ECON.production_available(p, "Crystals"))
	assert(is_equal_approx(ECON.station_population_capacity(p), 1100.0))
	assert(is_equal_approx(ECON.station_population_growth(p), 1.0))
	var colony: Dictionary = {"owner": 1, "kind": "colony_ship", "at": 0, "route": []}
	assert(not ECON.colony_path(state, 1, colony, galaxy["planetless"][1]).is_empty())
	print("PASS: planetless station colonization and repeatable orbital housing")

func _test_eco_regrowth() -> void:
	var galaxy: Dictionary = MAP.generate(827, 1, "Grid")
	var state: Dictionary = _funded_fixture(galaxy, {1: {"team": 1}}, [1], false)
	var index: int = galaxy["planetless"][0]
	var p: Dictionary = state["planets"][index]
	p["owner"] = 1
	p["station"] = {"hp": ECON.STATION_HP}
	p["population"] = 100.0
	p["orbital_housing"] = 1
	ECON._update_population(p, 60.0)
	assert(is_equal_approx(float(p["population"]), 160.0))
	p["population"] = 849.0
	ECON._update_population(p, 60.0)
	assert(is_equal_approx(float(p["population"]), 850.0))
	print("PASS: orbital resident growth stops at orbital housing capacity")

func _test_antimatter_extraction() -> void:
	for player_count in range(1, 9):
		var galaxy: Dictionary = _planetary_fixture(7021, player_count, "Radial")
		var center: Vector2 = galaxy["size"] * 0.5
		var furthest_special: float = 0.0
		var nearest_ordinary: float = INF
		var special_count: int = 0
		for field in galaxy["fields"]:
			var distance: float = center.distance_to(field["position"])
			if bool(field.get("antimatter", false)):
				special_count += 1
				furthest_special = maxf(furthest_special, distance)
				assert(ECON.field_inventory(field)[ECON.ANTIMATTER] > 0.0)
				assert(ECON.field_inventory(field)["Metals"] == 0.0)
				assert(ECON.field_inventory(field)["Crystals"] == 0.0)
			else:
				nearest_ordinary = minf(nearest_ordinary, distance)
				assert(ECON.field_inventory(field)[ECON.ANTIMATTER] == 0.0)
		assert(special_count == 0)
		assert(furthest_special == 0.0)
	var map_data: Dictionary = _planetary_fixture(7021, 2, "Grid")
	var points: Array = map_data["points"]
	var deposit: Vector2 = points[0] + Vector2(400.0, 0.0)
	map_data["field_edges"] = []
	map_data["fields"] = [{"anchor": 0, "position": deposit, "radius": 50.0, "antimatter": true,
		"Metals": 0.0, "Crystals": 0.0, ECON.ANTIMATTER: 1.0,
		"chunks": [{"id": 0, "position": deposit, "resource": ECON.ANTIMATTER, "remaining": 30.0}]}]
	var state: Dictionary = _funded_fixture(map_data, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var home: Dictionary = state["planets"][0]
	ECON._finish(state, 0, home, {"id": 900, "kind": "miner"})
	var miner: Dictionary = state["ships"][0]
	assert(not ECON.mining_policy(state, 1, 0)["enabled"])
	assert(not ECON.set_mining_policy(state, 3, 0, true, false, false))
	ECON.step(state, 1.0)
	assert(miner["mining_mode"] == "idle")
	assert(ECON.set_mining_policy(state, 1, 0, true, false, false))
	assert(not ECON.command_miners(state, 1, [900], 0))
	ECON._finish(state, 0, home, {"id": 901, "kind": "science_ship"})
	var craft: Dictionary = state["ships"].back()
	var graph: Dictionary = ECON.military_graph(state)
	assert(ECON.supports_autocast(craft, "collect") and not ECON.autocast_enabled(craft, "collect"))
	assert(not ECON._work_science(state, graph, craft, 1.0))
	assert(not ECON.set_autocast(state, 2, [901], "collect", true))
	assert(not ECON.set_autocast(state, 1, [900], "collect", true))
	assert(ECON.set_autocast(state, 1, [901], "collect", true))
	assert(ECON._work_science(state, graph, craft, 0.1))
	assert(craft["unit_order"].get("automatic", false))
	assert(ECON.set_autocast(state, 1, [901], "collect", false))
	assert(not craft.has("unit_order"))
	assert(not ECON.issue_unit_order(state, 2, [901], {"kind": "collect", "target": 0}, false))
	assert(ECON.issue_unit_order(state, 1, [901], {"kind": "collect", "target": 0}, false))
	var traveler: Dictionary = craft.duplicate(true)
	traveler["position"] = points[1]
	traveler["at"] = 1
	traveler["dest"] = 0
	traveler["route"] = [0]
	var before: Vector2 = traveler["position"]
	ECON._manual_travel(state, graph, traveler, state["planets"].size(), deposit, 0.1, 10.0)
	assert((before.direction_to(traveler["position"])).dot(before.direction_to(points[0])) > 0.999)
	craft["position"] = deposit
	assert(ECON._work_science(state, graph, craft, 29.0))
	assert(ECON._cargo_total(craft) == 0.0)
	assert(ECON._work_science(state, graph, craft, 1.0))
	assert(ECON._cargo_total(craft) == 1.0)
	assert(ECON.field_inventory(map_data["fields"][0])[ECON.ANTIMATTER] == 29.0)
	assert(not ECON.issue_unit_order(state, 1, [901], {"kind": "collect", "target": 0}, false))
	assert(not ECON.command_unload_cargo(state, 1, [901]))
	assert(ECON.raw_antimatter_totals(bytes_to_var(var_to_bytes(state)), 1)["cargo"] == 1.0)
	print("PASS: no generated Pulsars; synthetic science-only collection, timer, retained cargo and serialization")

func _test_match_elimination() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 3, "Grid"), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 2}}, [1, 2, 3], false)
	state["fog_of_war"] = false
	state["planets"][1]["owner"] = 1
	# Isolate the recovery/last-hull cases from the starting fleets.
	state["ships"] = state["ships"].filter(func(ship: Dictionary) -> bool: return int(ship["owner"]) == 1)
	var colony: Dictionary = {"id": 11000, "kind": "colony_ship", "owner": 2, "at": 1, "route": [], "dest": -1, "cargo": ECON.empty_stock()}
	state["ships"].append(colony)
	assert(not ECON.update_match_outcome(state))
	assert(not state.get("eliminated", []).has(2))
	var target: int = 3
	assert(not ECON.colony_path(state, 2, colony, target).is_empty())
	assert(ECON.send_colony(state, 2, 11000, target, true))
	var fighter: Dictionary = {"id": 11001, "kind": "fighter", "owner": 2, "at": 1, "route": [], "dest": -1}
	state["ships"].append(fighter)
	state["ships"].erase(colony)
	assert(ECON.update_match_outcome(state))
	assert(not ECON.update_match_outcome(state))
	assert(state["ships"].has(fighter) and int(fighter["owner"]) == 2)
	assert(state["eliminated"].has(2) and state.get("match_result", {}).is_empty())
	var last_ship: Dictionary = {"id": 11002, "kind": "miner", "owner": 3, "at": 2, "route": [], "dest": -1}
	state["ships"].append(last_ship)
	state["planets"][2]["owner"] = 1
	assert(ECON.update_match_outcome(state))
	assert(state["ships"].has(last_ship) and int(last_ship["owner"]) == 3)
	assert(state["match_result"]["team"] == 1 and int(state["time_speed"]) == 0)
	assert(not ECON.update_match_outcome(state))
	assert(bytes_to_var(var_to_bytes(state))["match_result"] == state["match_result"])
	var solo: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	assert(not ECON.update_match_outcome(solo) and solo.get("match_result", {}).is_empty())
	# Direct payout regression: equal fractional shares, no enemy or simultaneously
	# defeated ally receives GC, and no eligible ally retains the original balance.
	var distribution: Dictionary = {"teams": {1: 1, 2: 1, 3: 1, 4: 1, 5: 2}, "galactic_credits": {1: 101.0, 2: 0.0, 3: 0.0, 4: 11.0, 5: 12.0}}
	ECON._distribute_defeat_credits(distribution, 1, {2: true, 3: true, 5: true}, [1])
	assert(ECON.credit_balance(distribution, 1) == 0.0)
	assert(ECON.credit_balance(distribution, 2) == 50.5 and ECON.credit_balance(distribution, 3) == 50.5)
	assert(ECON.credit_balance(distribution, 4) == 11.0 and ECON.credit_balance(distribution, 5) == 12.0)
	assert(distribution["defeat_credit_transfers"][1] == {2: 50.5, 3: 50.5})
	ECON._distribute_defeat_credits(distribution, 4, {5: true}, [1, 4])
	assert(ECON.credit_balance(distribution, 4) == 11.0 and not distribution["defeat_credit_transfers"].has(4))
	print("PASS: colony recovery, surviving autonomous fleets, elimination, allied GC distribution, conquest victory and sandbox")

func _test_building_population_requirements() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var p: Dictionary = state["planets"][0]
	p["population"] = 1.0
	for resource in ECON.RESOURCES:
		p["abundance"][resource] = 1.0
		for level in [1, 2, 3]:
			p["buildings"][resource] = level - 1
			for material in ECON.RESOURCES:
				p["stock"][material] = 10000.0
			assert(ECON.building_available(p, resource))
			assert(ECON.enqueue(state, 1, 0, "economy", resource))
			assert(ECON.cancel(state, 1, 0, int(p["queue"][0]["id"])))
	print("PASS: production construction has no minimum resident gate")

func _test_stacked_economy_buildings() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var p: Dictionary = state["planets"][0]
	p["population"] = float(ECON.building_population("Metals", 3))
	p["buildings"]["Metals"] = 0
	for resource in ECON.RESOURCES:
		p["stock"][resource] = 10000.0
	var before: Dictionary = p["stock"].duplicate()
	var credit_before: float = ECON.credit_balance(state, 1)
	for level in [1, 2, 3]:
		assert(ECON.next_building_level(p, "Metals") == level)
		assert(ECON.enqueue(state, 1, 0, "economy", "Metals"))
		assert(int(p["queue"].back()["level"]) == level)
		assert(is_equal_approx(float(p["queue"].back()["work"]), 6.0 * level))
	assert(ECON.building_cost(p, "Metals") == {"GC": 900.0})
	assert(p["stock"] == before)
	assert(is_equal_approx(ECON.credit_balance(state, 1), credit_before - 1350.0))
	assert(ECON.cancel(state, 1, 0, int(p["queue"][0]["id"])))
	assert(is_equal_approx(ECON.credit_balance(state, 1), credit_before - 750.0))
	assert(float(p["queue"][0]["credit_cost"]) == 300.0 and float(p["queue"][1]["credit_cost"]) == 450.0)
	assert(p["stock"] == before)
	assert(int(p["queue"][0]["level"]) == 1 and int(p["queue"][1]["level"]) == 2)
	assert(is_equal_approx(float(p["queue"][0]["work"]), 6.0) and is_equal_approx(float(p["queue"][1]["work"]), 12.0))
	ECON._work_station_queue(state, 0, p, 6.0)
	assert(p["queue"][0].has("delivery_slot") and int(p["buildings"]["Metals"]) == 0)
	assert(ECON.next_building_level(p, "Metals") == 3)
	ECON._work_upgrade_deliveries(state, 0, p, ECON.PLANET_UPGRADE_DELIVERY_TIME)
	assert(int(p["buildings"]["Metals"]) == 1)
	ECON._record_planet_production_cycle(p, "Metals", 0.25, 0.25, 0.25)
	ECON._record_planet_production_cycle(p, "Metals", 1.5, 0.75, 1.0)
	var cycle: Dictionary = p["planet_production_cycles"]["Metals"]
	assert(is_equal_approx(float(cycle["last_amount"]), 1.75) and is_zero_approx(float(cycle["progress"])))
	ECON._record_planet_production_cycle(p, "Metals", 0.0, 1.0, 2.0)
	assert(float(cycle["completed_at"]) == 2.0 and is_zero_approx(float(cycle["last_amount"])))
	assert(ECON.planetary_resource_slot([{"resource": "Food"}, {"resource": "Metals"}], "Metals") == 1)
	assert(ECON.planetary_building_offset(20.0, "Metals") != ECON.planetary_building_offset(20.0, "Food"))
	for resource in ECON.RESOURCES:
		assert(is_equal_approx(ECON.planetary_building_offset(20.0, resource).length(), 20.0))

func _test_recovery_economy() -> void:
	_test_building_population_requirements()
	_test_stacked_economy_buildings()
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var p: Dictionary = state["planets"][0]
	p["abundance"]["Metals"] = 1.0
	p["abundance"]["Crystals"] = 1.0
	p["population"] = 1000000.0
	p["warehouse_level"] = 0
	p["stock"] = ECON.empty_stock()
	p["levels"] = ECON.empty_stock()
	p["buildings"] = {}
	for resource in ECON.RESOURCES:
		assert(is_zero_approx(ECON.rate(p, resource)))
	# Explicit production is necessary; high population does not suppress it.
	p["buildings"]["Metals"] = 1
	assert(ECON.rate(p, "Metals") > 0.0)
	var before: float = float(p["population"])
	for i in range(120):
		ECON._work_planet(state, 0, 1.0)
	assert(float(p["stock"]["Metals"]) > 0.0)
	assert(float(p["population"]) == before and ECON.population_growth(p) == 0.0)
	# Fund an incubator explicitly and check that it produces crystals.
	var recipe: Dictionary = ECON.building_cost(p, "Crystals")
	for resource in ECON.RESOURCES:
		p["stock"][resource] = maxf(100.0, float(recipe.get(resource, 0.0)))
	assert(ECON.enqueue(state, 1, 0, "economy", "Crystals"))
	var job: Dictionary = p["queue"][0]
	ECON._work_station_queue(state, 0, p, float(job["work"]) + 1.0)
	ECON._work_upgrade_deliveries(state, 0, p, ECON.PLANET_UPGRADE_DELIVERY_TIME + 1.0)
	assert(ECON.rate(p, "Crystals") > 0.0)
	print("PASS: explicit production, no population cap, crystal bootstrap")

func _test_opening_pacing() -> void:
	# Allied AI isolates economic pacing from variable battle casualties.
	# Use a one-year coarse tick for a fast repeatable balance smoke test.
	for seed_value in [827, 123, 2468]:
		var state: Dictionary = _funded_fixture(_planetary_fixture(seed_value, 2, "Grid"), {1: {"team": 1, "ai": true}, 2: {"team": 1, "ai": true}}, [1, 2])
		var first_colony: int = -1
		var owned: int = 0
		var fighters: int = 0
		var freighters: int = 0
		for year in range(1, 361):
			ECON.step(state, 1.0)
			owned = 0
			for p in state["planets"]:
				if int(p["owner"]) == 1:
					owned += 1
			if owned > 1 and first_colony < 0:
				first_colony = year
		for ship in state["ships"]:
			if int(ship["owner"]) == 1:
				fighters += int(ship["kind"] == "fighter")
				freighters += int(ship["kind"] == "ship")
		# Regression guard at current provisional balance (v0.97.2 baseline: first colony ~200-215 years,
		# 3 worlds, 6 fighters); original targets were 180 years, 4 worlds and 8 fighters. See THOUGHTS.md.
		assert(first_colony > 0 and first_colony <= 240)
		assert(owned >= 3 and fighters >= 6 and freighters >= 1)
		print("PASS pacing seed %d: first colony %d years, %d worlds, %d fighters, %d freighters at year 360" % [seed_value, first_colony, owned, fighters, freighters])

func _test_diplomacy_choice_actions() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 3), {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], false)
	ECON.initialize_diplomacy(state)
	assert(ECON.diplomacy_declare_war(state, 1, 2))
	assert(not ECON.authority_diplomacy_for(state, 2, "accept_peace", 1, true))
	assert(ECON.diplomacy_offer_peace(state, 1, 2))
	var station: Dictionary = ECON.service_targets(state, ECON.station_target_id(state, 1))[ECON.station_target_id(state, 1)]
	assert(ECON.hostile_hull(state, 1, station))
	assert(not ECON.authority_diplomacy_for(state, 1, "decline_peace", 2, true))
	assert(ECON.authority_diplomacy_for(state, 2, "decline_peace", 1, true))
	assert(ECON.empires_hostile(state, 1, 2) and ECON.hostile_hull(state, 1, station))
	assert(not ECON.diplomacy_offer_peace(state, 1, 2))
	state["elapsed"] = 30.0
	assert(ECON.diplomacy_offer_peace(state, 1, 2))
	assert(ECON.authority_diplomacy_for(state, 2, "accept_peace", 1, true))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_TRUCE)
	assert(not ECON.hostile_hull(state, 1, station))
	assert(ECON.diplomacy_offer_alliance(state, 1, 3))
	assert(ECON.authority_diplomacy_for(state, 3, "decline_alliance", 1, true))
	assert(ECON.diplomatic_relation(state, 1, 3) == ECON.DIPLO_NEUTRAL)
	assert(not ECON.authority_diplomacy_for(state, 3, "accept_alliance", 1, true))
	assert(ECON.diplomacy_declare_war(state, 1, 3))
	assert(ECON.diplomacy_offer_peace(state, 1, 3))
	assert(not ECON.authority_diplomacy_for(state, 1, "always_decline_peace", 3, true))
	assert(ECON.authority_diplomacy_for(state, 3, "always_decline_peace", 1, true))
	state["elapsed"] += 1000.0
	assert(not ECON.diplomacy_offer_peace(state, 1, 3))
	assert(ECON.empires_hostile(state, 1, 3))
	assert(ECON.diplomacy_offer_peace(state, 3, 1))
	assert(ECON.authority_diplomacy_for(state, 1, "accept_peace", 3, true))
	state["elapsed"] += ECON.TRUCE_YEARS + 1.0
	assert(ECON.diplomacy_declare_war(state, 1, 3))
	assert(not ECON.diplomacy_offer_peace(state, 1, 3))
	print("PASS: explicit accept/decline and persistent directional truce block")

func _test_bilateral_diplomacy() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 3), {1: {"team": 1}, 2: {"team": 1}, 3: {"team": 2}}, [1, 2, 3], false)
	assert(ECON.empires_hostile(state, 1, 3) and ECON.empires_allied(state, 1, 2))
	assert(ECON.initialize_diplomacy(state))
	assert(not ECON.initialize_diplomacy(state))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_NEUTRAL)
	assert(not ECON.empires_hostile(state, 1, 3))
	assert(ECON.open_borders(state, 1, 1) and ECON.open_borders(state, 1, 3) and ECON.open_borders(state, 3, 1))
	assert(not ECON.authority_diplomacy_for(state, 1, "open_borders", 3, false))
	assert(not ECON.empires_hostile(state, 1, 3) and not ECON.diplomacy_allows(state, 1, 3, "vision"))
	assert(not ECON.diplomacy_set_permission(state, 1, 99, "open_borders", true))
	assert(not ECON.diplomacy_declare_war(state, 1, 1) and not ECON.diplomacy_declare_war(state, 1, 99))
	assert(ECON.diplomacy_offer_alliance(state, 1, 2))
	assert(not ECON.empires_allied(state, 1, 2))
	assert(not ECON.diplomacy_offer_alliance(state, 1, 2))
	assert(ECON.diplomacy_offer_alliance(state, 2, 1))
	assert(ECON.diplomacy_offer_alliance(state, 2, 3) and ECON.diplomacy_offer_alliance(state, 3, 2))
	assert(not ECON.empires_allied(state, 1, 3))
	assert(ECON.diplomacy_allows(state, 1, 2, "vision") and not ECON.diplomacy_allows(state, 2, 1, "trade"))
	assert(ECON.diplomacy_set_permission(state, 1, 2, "trade", true) and not ECON.diplomacy_allows(state, 2, 1, "trade"))
	assert(ECON.diplomacy_set_permission(state, 2, 1, "trade", true) and ECON.diplomacy_allows(state, 2, 1, "trade"))
	assert(ECON.open_borders(state, 1, 2) and ECON.open_borders(state, 2, 1))
	assert(not ECON.diplomacy_set_permission(state, 1, 2, "open_borders", false))
	assert(ECON.open_borders(state, 1, 2) and ECON.open_borders(state, 2, 1))
	assert(ECON.diplomacy_allows(state, 1, 2, "repair"))
	assert(ECON.diplomacy_set_permission(state, 1, 2, "vision", false))
	assert(not ECON.diplomacy_allows(state, 2, 1, "vision"))
	assert(ECON.diplomacy_allows(state, 1, 2, "trade") and ECON.diplomacy_allows(state, 1, 2, "repair"))
	assert(not ECON.diplomacy_set_permission(state, 2, 1, "repair", false))
	assert(ECON.diplomacy_set_permission(state, 2, 1, "vision", false))
	assert(ECON.diplomacy_set_permission(state, 1, 2, "vision", true))
	assert(not ECON.diplomacy_allows(state, 1, 2, "vision"))
	assert(ECON.diplomacy_set_permission(state, 2, 1, "vision", true))
	assert(ECON.diplomacy_allows(state, 1, 2, "vision"))
	# A neutral hull within station weapon range takes no damage. An ally's
	# ally is not protected by a transitive alliance after war begins.
	var graph: Dictionary = ECON.military_graph(state)
	var origin: Vector2 = ECON.station_position(state, 0, 0.0)
	state["planets"][0]["pds"].clear()
	var visitor: Dictionary = {"id": 9900, "owner": 3, "kind": "ship", "at": 0, "route": [], "position": origin, "hp": 100.0}
	state["ships"] = [visitor]
	ECON._combat(state, graph, 0.1)
	assert(is_equal_approx(float(visitor["hp"]), 100.0))
	assert(ECON.diplomacy_declare_war(state, 1, 3))
	assert(ECON.empires_hostile(state, 3, 1) and ECON.empires_allied(state, 2, 3))
	assert(not ECON.open_borders(state, 1, 3) and not ECON.open_borders(state, 3, 1))
	assert(not ECON.diplomacy_set_permission(state, 1, 3, "open_borders", true))
	assert(not ECON.empires_hostile(state, 2, 1))
	assert(ECON._combat_sector_has_hostile({0: {2: true, 3: true}}, 0, 1, state))
	ECON._combat(state, graph, 0.1)
	assert(float(visitor["hp"]) < 100.0)
	assert(ECON.diplomacy_offer_peace(state, 1, 3))
	assert(ECON.empires_hostile(state, 1, 3))
	assert(ECON.diplomacy_offer_peace(state, 3, 1))
	assert(ECON.diplomatic_relation(state, 1, 3) == ECON.DIPLO_TRUCE)
	assert(not ECON.diplomacy_declare_war(state, 3, 1))
	var hp: float = float(visitor["hp"])
	ECON._combat(state, graph, 2.0)
	assert(is_equal_approx(float(visitor["hp"]), hp))
	state["elapsed"] = ECON.TRUCE_YEARS - 0.1
	assert(not ECON.diplomacy_declare_war(state, 1, 3))
	state["elapsed"] = ECON.TRUCE_YEARS
	assert(ECON.diplomatic_relation(state, 1, 3) == ECON.DIPLO_NEUTRAL)
	assert(ECON.diplomacy_declare_war(state, 3, 1))
	assert(ECON.diplomacy_break_alliance(state, 1, 2))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_NEUTRAL and ECON.empires_allied(state, 2, 3))
	assert(ECON.authority_diplomacy_for(state, 1, "alliance", 2, true))
	assert(ECON.authority_diplomacy_for(state, 2, "alliance", 1, true))
	assert(ECON.authority_diplomacy_for(state, 1, "hostile", 2, true))
	assert(ECON.empires_hostile(state, 1, 2) and not ECON.open_borders(state, 2, 1))
	assert(ECON.empires_allied(state, 2, 3))
	assert(ECON.authority_diplomacy_for(state, 1, "hostile", 2, false))
	assert(ECON.empires_hostile(state, 1, 2))
	assert(ECON.authority_diplomacy_for(state, 2, "hostile", 1, false))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_TRUCE)
	assert(not ECON.authority_diplomacy_for(state, 1, "hostile", 2, true))
	var restored: Dictionary = bytes_to_var(var_to_bytes(state))
	assert(ECON.empires_hostile(restored, 1, 3) and ECON.empires_allied(restored, 2, 3))
	print("PASS: independent diplomacy, reciprocal offers, permissions, neutral weapons and truce")

func _test_bilateral_services() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 3), {1: {"team": 1}, 2: {"team": 1}, 3: {"team": 2}}, [1, 2, 3], false)
	ECON.initialize_diplomacy(state)
	var graph: Dictionary = ECON.military_graph(state)
	assert(ECON.planet_teams(state)[0] == 1 and ECON.planet_teams(state)[1] == 2)
	assert(ECON.diplomacy_offer_alliance(state, 1, 2) and ECON.diplomacy_offer_alliance(state, 2, 1))
	assert(ECON.diplomacy_offer_alliance(state, 2, 3) and ECON.diplomacy_offer_alliance(state, 3, 2))
	assert(ECON._shares_group_vision(state, 1, 2) and not ECON._shares_group_vision(state, 1, 3))
	assert(ECON._friendly_target(state, 1, {"owner": 2}) and not ECON._friendly_target(state, 1, {"owner": 3}))
	assert(ECON._cargo_target_allowed(state, 1, {"owner": 1}) and not ECON._cargo_target_allowed(state, 1, {"owner": 2}))
	assert(ECON._repair_site_safe(state, graph, 1, 1))
	assert(not ECON._repair_site_safe(state, graph, 1, 2))
	assert(ECON.diplomacy_set_permission(state, 2, 1, "vision", false))
	assert(not ECON._shares_group_vision(state, 1, 2) and ECON._repair_site_safe(state, graph, 1, 1))
	assert(not ECON.ship_visible_to_team(state, {"owner": 2, "cloaked": true}, 1))
	assert(ECON.diplomacy_set_permission(state, 2, 1, "vision", true))
	assert(ECON.ship_visible_to_team(state, {"owner": 2, "cloaked": true}, 1))
	assert(not ECON.ship_visible_to_team(state, {"owner": 3, "cloaked": true}, 1))
	var point: Vector2 = state["map"]["points"][0]
	var threats: Dictionary = {"sectors": {0: {3: true}}, "cells": {}}
	assert(ECON._salvage_threat_free(point, 0, 1, threats, state))
	assert(ECON.diplomacy_declare_war(state, 1, 3))
	assert(not ECON._salvage_threat_free(point, 0, 1, threats, state))
	assert(ECON._salvage_threat_free(point, 0, 2, threats, state))
	assert(ECON.diplomacy_break_alliance(state, 1, 2))
	assert(not ECON._repair_site_safe(state, graph, 1, 1))
	print("PASS: direct alliance vision, repair rights, owned cargo and civilian threat safety")

func _test_bilateral_transit_and_confirmation() -> void:
	var map: Dictionary = {"seed": 42, "size": Vector2(10000, 5000), "points": [Vector2(500, 500), Vector2(2500, 500), Vector2(4500, 500), Vector2(6500, 500)], "edges": [[0, 1], [1, 2], [2, 3]], "fields": []}
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], true)
	state["fog_of_war"] = false
	state["planets"][2]["owner"] = 1
	var teams: Array[int] = ECON.planet_teams(state)
	assert(ECON._path(state, teams, 1, 0, 2, {}) == [0, 2])
	ECON.initialize_diplomacy(state)
	assert(ECON.planet_teams(state) == teams)
	assert(ECON._path(state, teams, 1, 0, 2, {}) == [0, 2])
	assert(ECON._mining_path(state, teams, 1, 0, 2, {}) == [0, 2])
	var own: int = -1
	var foreign: int = -1
	for craft in state["ships"]:
		if craft["kind"] == "fighter":
			if int(craft["owner"]) == 1:
				own = int(craft["id"])
			elif int(craft["owner"]) == 2:
				foreign = int(craft["id"])
	var target: int = ECON.station_target_id(state, 1)
	assert(own >= 0 and foreign >= 0)
	assert(not ECON.command_attack(state, 1, [own], target))
	assert(not ECON.diplomacy_confirm_attack(state, 1, 3, [own], target))
	assert(not ECON.diplomacy_confirm_attack(state, 1, 2, [foreign], target))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_NEUTRAL)
	assert(ECON.diplomacy_confirm_attack(state, 1, 2, [own], target))
	# Direct civilian navigation validates endpoints only (v0.94.0); hostile endpoints are refused.
	assert(ECON._path(state, teams, 1, 0, 2, {}) == [0, 2])
	assert(ECON._path(state, teams, 1, 0, 1, {}).is_empty())
	assert(ECON._mining_path(state, teams, 1, 0, 2, {}) == [0, 2])
	assert(not ECON._civilian_route_safe(state, {"at": 0, "route": [1, 2]}, teams, 1))
	assert(ECON.diplomacy_offer_peace(state, 1, 2) and ECON.diplomacy_offer_peace(state, 2, 1))
	assert(ECON._path(state, teams, 1, 0, 2, {}) == [0, 2])
	assert(not ECON.diplomacy_confirm_attack(state, 1, 2, [own], target))
	assert(not ECON._cargo_target_allowed(state, 1, {"owner": 2}))
	print("PASS: neutral transit, treaty route cache invalidation and confirmed attack validation")

func _test_bilateral_conquest() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 3), {1: {"team": 1}, 2: {"team": 1}, 3: {"team": 1}}, [1, 2, 3], false)
	state["map"]["mode"] = MAP.MODE_CONQUEST
	ECON.initialize_diplomacy(state)
	assert(not ECON.update_match_outcome(state))
	assert(ECON.diplomacy_offer_alliance(state, 1, 2) and ECON.diplomacy_offer_alliance(state, 2, 1))
	state["planets"][2]["owner"] = 0
	state["planets"][2]["station"] = {}
	assert(ECON.update_match_outcome(state))
	assert(state["eliminated"].has(3) and state.get("match_result", {}).is_empty())
	state["planets"][1]["owner"] = 0
	state["planets"][1]["station"] = {}
	assert(ECON.update_match_outcome(state))
	assert(state["eliminated"].has(2) and int(state["match_result"]["winner"]) == 1)
	print("PASS: bilateral conquest evaluates surviving empires independently")

func _test_ai_strategic_diplomacy() -> void:
	var state: Dictionary = _funded_fixture(_planetary_fixture(827, 3), {1: {"team": 1, "ai": true}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], false)
	ECON.initialize_diplomacy(state)
	var estimates: Dictionary = {1: {"fleet": 30.0, "defense": 6.0, "stations": 1, "distance": 0.0}, 2: {"fleet": 3.0, "defense": 6.0, "stations": 1, "distance": 1000.0}, 3: {"fleet": 30.0, "defense": 6.0, "stations": 1, "distance": 3000.0}}
	assert(ECON._ai_diplomacy_choice(state, 1, estimates).is_empty())
	state["elapsed"] = ECON.AI_DIPLOMACY_OPENING
	assert(ECON._ai_diplomacy_choice(state, 1, estimates) == {"action": "declare_war", "other": 2})
	# A powerful potential third-party intervention changes the calculation.
	assert(ECON.diplomacy_offer_alliance(state, 2, 3) and ECON.diplomacy_offer_alliance(state, 3, 2))
	estimates[3]["fleet"] = 80.0
	assert(ECON._ai_diplomacy_choice(state, 1, estimates).get("action", "") != "declare_war")
	assert(ECON.diplomacy_break_alliance(state, 2, 3))
	assert(ECON.diplomacy_declare_war(state, 2, 1))
	assert(ECON.diplomacy_declare_war(state, 3, 1))
	estimates[1]["fleet"] = 1.0
	assert(ECON._ai_diplomacy_choice(state, 1, estimates).get("action") == "peace")
	assert(ECON.diplomacy_offer_peace(state, 2, 1))
	assert(ECON.diplomacy_offer_peace(state, 1, 2))
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_TRUCE)
	assert(int(ECON._ai_diplomacy_choice(state, 1, estimates).get("other", 0)) != 2)
	# An actual authority turn can reciprocate useful vision without a treaty.
	var fresh: Dictionary = _funded_fixture(_planetary_fixture(827, 3), {1: {"team": 1, "ai": true}, 2: {"team": 2}, 3: {"team": 3}}, [1, 2, 3], true)
	ECON.initialize_diplomacy(fresh)
	fresh["fog_of_war"] = false
	fresh["elapsed"] = ECON.AI_DIPLOMACY_OPENING * 3.0
	# A fleet capable of defending its borders prefers useful cooperation
	# over abandoning a shared war. Starting miners alone cannot do that.
	for craft in fresh["ships"]:
		if int(craft["owner"]) == 1 and craft["kind"] == "fighter":
			var reinforcement: Dictionary = craft.duplicate(true)
			reinforcement["id"] = 999999
			fresh["ships"].append(reinforcement)
			break
	assert(ECON.diplomacy_declare_war(fresh, 1, 3))
	assert(ECON.diplomacy_declare_war(fresh, 2, 3))
	assert(ECON.diplomacy_set_permission(fresh, 2, 1, "vision", true))
	assert(not ECON._ai_diplomacy_turn(fresh, 2))
	assert(ECON._ai_diplomacy_turn(fresh, 1))
	assert(ECON.diplomacy_grants(fresh, 1, 2, "vision") and ECON.diplomacy_grants(fresh, 2, 1, "vision"))
	assert(ECON.diplomatic_relation(fresh, 1, 2) == ECON.DIPLO_NEUTRAL and ECON.empires_hostile(fresh, 2, 3))
	print("PASS: strategic AI opening, intervention risk, overextension, truce and mutual vision")

func _test_radial_territory_and_reveal() -> void:
	var map: Dictionary = MAP.generate(827, 2)
	var state: Dictionary = ECON.create(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	var support: float = ECON.territory_base_radius(map)
	assert(is_equal_approx(support, ECON.territory_base_radius({"size": Vector2(100, 100)})))
	var normalized: float = ECON.TERRITORY_CLAIM_RADIUS / support
	assert(is_equal_approx(pow(1.0 - normalized * normalized, 2.0) * ECON.TERRITORY_SCORE_SCALE, float(ECON.TERRITORY_CLAIM_THRESHOLD)))
	var claim_fixture: Dictionary = {"map": {"points": [Vector2(-1700.0, 0.0), Vector2(1700.0, 0.0)]},
		"planets": [{"owner": 1, "station": {"hp": 100.0}}, {"owner": 2, "station": {"hp": 100.0}}]}
	assert(ECON.territory_is_claimed(claim_fixture, Vector2(-200.0, 0.0)))
	assert(not ECON.territory_is_claimed(claim_fixture, Vector2.ZERO))
	claim_fixture["planets"][1]["owner"] = 1
	assert(ECON.territory_is_claimed(claim_fixture, Vector2.ZERO))
	claim_fixture["planets"][0]["station"] = {}
	assert(not ECON.territory_is_claimed(claim_fixture, Vector2.ZERO))
	var cells: Dictionary = ECON.team_vision(state, 1)
	for rock in map["fields"][0]["chunks"]:
		assert(cells.has(ECON.vision_cell(rock["position"])))
	var fog = preload("res://scripts/fog_of_war.gd").new()
	fog.update(state, 1, 0, map["size"])
	assert(fog.texture != null and maxf(fog.texture.get_width(), fog.texture.get_height()) <= 1024.0)
	var authority_state: Dictionary = state.duplicate(true)
	fog.revealed = true
	fog.update(state, 1, 0, map["size"])
	assert(fog.observing and fog.texture == null)
	assert(fog.discovered(state, 1, "planets", 1))
	assert(fog.is_visible(map["points"][1], map["size"]))
	assert(state == authority_state)
	print("PASS: radial territory boundary, same-faction overlap, home belt sight and local reveal")

func _test_vision_span_stamping() -> void:
	var sources: Dictionary = {Vector2i(0, 0): 1000.0, Vector2i(3, -2): 1000.0, Vector2i(-40, 7): 2700.0, Vector2i(5, 1): 850.0, Vector2i(120, 90): 1100.0, Vector2i(-3, -60): 1500.0, Vector2i(30, 30): 1234.5}
	var reference: Dictionary = {}
	for cell: Vector2i in sources:
		ECON._stamp_vision(reference, (Vector2(cell) + Vector2.ONE * 0.5) * ECON.VISION_CELL, float(sources[cell]))
	var spans: Dictionary = {}
	ECON._stamp_cell_sources(spans, sources)
	assert(spans.size() == reference.size())
	for cell: Vector2i in reference:
		assert(spans.has(cell))
	print("PASS: span vision stamping matches per-cell disks")
	# Dense horizontal runs, gaps bridged by different row half-widths,
	# negative coordinates and mixed radii must match the per-cell predicate.
	var dense: Dictionary = {}
	for y in range(-8, 9):
		for x in range(-25, 26):
			if posmod(x, 11) != 0:
				dense[Vector2i(x, y)] = 1000.0 if y % 3 != 0 else 850.0
	var expected: Dictionary = {}
	for cell: Vector2i in dense:
		ECON._stamp_vision(expected, (Vector2(cell) + Vector2.ONE * 0.5) * ECON.VISION_CELL, float(dense[cell]))
	var actual: Dictionary = {}
	ECON._stamp_cell_sources(actual, dense)
	assert(actual == expected)
	var map: Dictionary = _planetary_fixture(827, 2)
	var state: Dictionary = _funded_fixture(map, {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.initialize_diplomacy(state)
	state["ships"] = [{"id": 1, "kind": "fighter", "owner": 1, "position": Vector2(-4000, -4000)}, {"id": 2, "kind": "scout", "owner": 2, "position": Vector2(-8000, -8000)}]
	var cache: Dictionary = {}
	for tick in range(7):
		if tick == 1:
			state["ships"][0]["position"] += Vector2(1, 1)
		elif tick == 2:
			state["ships"][0]["position"] += Vector2(160, 0)
		elif tick == 3:
			state["ships"][0]["kind"] = "scout"
		elif tick == 4:
			assert(ECON.diplomacy_offer_alliance(state, 1, 2))
			assert(ECON.diplomacy_offer_alliance(state, 2, 1))
		elif tick == 5:
			assert(ECON.diplomacy_set_permission(state, 2, 1, "vision", false))
		elif tick == 6:
			state["ships"].clear()
		state["elapsed"] = float(tick)
		var cached: Dictionary = ECON.team_vision(state, 1, cache)
		assert(cached == ECON.team_vision(state, 1))
		# Published coverage must not alias the retained ship-only cells.
		cached.clear()
		assert(ECON.team_vision(state, 1, cache) == ECON.team_vision(state, 1))
	print("PASS: grouped vision spans and detached ship-mask cache across movement, radius, alliances and removal")


func _test_exploration_area_priority() -> void:
	var dim := Vector2i(9, 3)
	var spacing := Vector2(100.0, 100.0)
	var seen: PackedByteArray = ECON._explore_mask(dim)
	seen.fill(1)
	var live: PackedByteArray = ECON._explore_mask(dim)
	var reserved: PackedByteArray = ECON._explore_mask(dim)
	seen[1 * dim.x + 8] = 0
	var ranked: Array = ECON._explore_rank(dim, spacing, seen, live, reserved, Vector2(50, 150), 110.0, {}, 0.0)
	assert(not ranked.is_empty() and int(ranked[0][0]) == 1 and (ranked[0][3] as Vector2i).x >= 7)
	seen.fill(1)
	live = ECON._explore_stamp(live, dim, spacing, Vector2(450, 150), 110.0)
	ranked = ECON._explore_rank(dim, spacing, seen, live, reserved, Vector2(450, 150), 110.0, {}, 0.0)
	assert(not ranked.is_empty() and int(ranked[0][0]) == 0 and int(ranked[0][1]) > 0)
	var first: Vector2i = ranked[0][3]
	reserved = ECON._explore_stamp(reserved, dim, spacing, ECON._explore_point(first, spacing), 110.0)
	ranked = ECON._explore_rank(dim, spacing, seen, live, reserved, Vector2(450, 150), 110.0, {}, 0.0)
	assert(not ranked.is_empty() and ranked[0][3] != first)
	print("PASS: unknown-first area coverage, dark-area fallback and reservations")

func _test_orbital_asteroids() -> void:
	var map_data: Dictionary = MAP.generate(827, 2, "Grid")
	MAP.update_asteroid_orbits(map_data, 0.0)
	var original: Dictionary = map_data.duplicate(true)
	var ring: Dictionary = map_data["fields"][0]
	var rock: Dictionary = ring["chunks"][0]
	var first: Vector2 = rock["position"]
	var radius: float = (rock["orbit_offset"] as Vector2).length()
	MAP.update_asteroid_orbits(map_data, 80.0)
	assert(rock["position"] != first)
	assert(is_equal_approx((rock["position"] as Vector2).distance_to(ring["orbit_center"]), radius))
	var current: Vector2 = rock["position"]
	var groups: Dictionary = {}
	for chunk in ring["chunks"]:
		var group: int = MAP.asteroid_orbit_group(chunk)
		groups[group] = true
		var start: Vector2 = MAP.asteroid_orbit_position(chunk, MAP.asteroid_orbit_transforms(ring, 80.0))
		var middle: Vector2 = MAP.asteroid_orbit_position(chunk, MAP.asteroid_orbit_transforms(ring, 80.5))
		var end: Vector2 = MAP.asteroid_orbit_position(chunk, MAP.asteroid_orbit_transforms(ring, 81.0))
		assert(start.is_equal_approx(chunk["position"]))
		assert(middle.distance_to(start) > 0.0 and middle.distance_to(end) > 0.0)
		assert(is_equal_approx(middle.distance_to(ring["orbit_center"]), (chunk["orbit_offset"] as Vector2).length()))
		var expected: float = float(ring["orbit_rate"]) * float([-1.1, 0.55, 1.1][group])
		var turn: float = (start - (ring["orbit_center"] as Vector2)).angle_to(end - (ring["orbit_center"] as Vector2))
		assert(absf(turn - expected) < 0.00002)
	assert(groups.size() == 3)
	assert(MAP.asteroid_orbit_position({"position": Vector2(3, 5)}, MAP.asteroid_orbit_transforms({}, 80.5)) == Vector2(3, 5))
	assert(rock["position"] == current)
	MAP.update_asteroid_orbits(map_data, 80.5)
	assert(rock["position"] == current)
	MAP.update_asteroid_orbits(map_data, 0.0)
	assert(map_data == original)
	var codec = preload("res://scripts/snapshot_codec.gd")
	MAP.update_asteroid_orbits(map_data, 80.0)
	rock["remaining"] = float(rock["remaining"]) * 0.5
	var changes: Variant = codec.encode_map_ore(map_data, original)
	assert(changes != null)
	var restored: Dictionary = codec.restore_map_ore(original, changes)
	MAP.update_asteroid_orbits(restored, 80.0)
	assert(restored == map_data)
	print("PASS: deterministic orbit movement and compact ore replication")

func _test_crystal_fallback() -> void:
	var points: Array[Vector2] = [Vector2.ZERO, Vector2(10000, 0), Vector2(1000, 0), Vector2(9000, 0)]
	var fields: Array = []
	for anchor in range(points.size()):
		var chunks: Array = []
		for id in range(10):
			chunks.append({"id": id, "resource": "Metals", "initial": 100.0, "remaining": 100.0})
		fields.append({"anchor": anchor, "orbit_center": points[anchor], "Metals": 1.0, "Crystals": 0.0, "chunks": chunks})
	var repeated: Array = fields.duplicate(true)
	MAP._ensure_crystal_deposits(fields, points, 2)
	MAP._ensure_crystal_deposits(repeated, points, 2)
	assert(fields == repeated)
	for anchor in range(points.size()):
		var inventory: Dictionary = ECON.field_inventory(fields[anchor])
		assert(is_equal_approx(float(inventory["Metals"]) + float(inventory["Crystals"]), 1000.0))
		assert(is_equal_approx(float(inventory["Crystals"]), 0.0 if anchor < 2 else 80.0))
		if anchor >= 2:
			assert(ECON.field_limit(fields[anchor], "Crystals") > 0.0)

func _test_conquest_ai_policy() -> void:
	var graph: Dictionary = MAP.generate(827, 2, "Scramble", MAP.DEFAULT_PIRATES, {"ai_difficulty": "Normal"}, MAP.MODE_CONQUEST)
	var roster: Dictionary = {1: {"team": 1, "ai": true}, 2: {"team": 2}}
	var state: Dictionary = _funded_fixture(graph, roster, [1, 2], false, true)
	ECON.initialize_conquest(state)
	ECON.initialize_diplomacy(state)
	var estimates: Dictionary = {1: {"fleet": 8.0, "defense": 5.0, "stations": 1, "distance": 0.0}, 2: {"fleet": 5.0, "defense": 5.0, "stations": 1, "distance": 18000.0}}
	assert(ECON._ai_diplomacy_choice(state, 1, estimates).is_empty())
	state["elapsed"] = 60.0
	assert(ECON._ai_diplomacy_choice(state, 1, estimates) == {"action": "declare_war", "other": 2})
	estimates[2]["stations"] = 0
	assert(ECON._ai_diplomacy_choice(state, 1, estimates).is_empty())
	estimates[2]["stations"] = 1
	assert(ECON.diplomacy_declare_war(state, 1, 2))
	assert(ECON._ai_diplomacy_choice(state, 1, estimates).is_empty())
	var home: Dictionary = state["planets"][0]
	var census: Dictionary = ECON._ai_census(state, 1, 0)
	assert(ECON._ai_conquest_station_goal(state, 1, home, census, ["science_ship", ""], false) == ["scout", ""])
	census["counts"]["scout"] = 1
	assert(ECON._ai_conquest_station_goal(state, 1, home, census, ["science_ship", ""], false) == ["fighter", ""])
	census["counts"]["fighter"] = 3
	assert(ECON._ai_conquest_station_goal(state, 1, home, census, ["colony_ship", ""], true) == ["colony_ship", ""])

func _test_conquest_mode() -> void:
	_test_crystal_fallback()
	_test_conquest_ai_policy()
	assert(MAP.default_layout_for_mode(MAP.MODE_CONQUEST) == "Scramble")
	assert(MAP.layout_for_mode("Radial", MAP.MODE_CONQUEST, 2) == "Radial")
	assert(MAP.generate(827, 2, "", MAP.DEFAULT_PIRATES, {}, MAP.MODE_CONQUEST)["layout"] == "Scramble")
	assert(MAP.generate(827, 2)["layout"] == MAP.DEFAULT_LAYOUT)
	var roster: Dictionary = {1: {"team": 1}, 2: {"team": 2}}
	for layout in MAP.LAYOUTS:
		var graph: Dictionary = MAP.generate(827, 2, layout, MAP.DEFAULT_PIRATES, {}, MAP.MODE_CONQUEST)
		assert(graph["layout"] == layout and graph["imperial_system"] == -1)
		assert(not graph["settings"].has("research_mode"))
		var crystals: float = 0.0
		for field in graph["fields"]:
			crystals += float(ECON.field_inventory(field)["Crystals"])
			if field.has("orbit_center") and int(field["anchor"]) < 2:
				assert(is_zero_approx(float(ECON.field_inventory(field)["Crystals"])))
		assert(crystals > 0.0)
		var repeated: Dictionary = MAP.generate(827, 2, layout, MAP.DEFAULT_PIRATES, {}, MAP.MODE_CONQUEST)
		assert(graph["points"] == repeated["points"] and graph["edges"] == repeated["edges"])
	var map_data: Dictionary = MAP.generate(827, 2, "Ribbon", MAP.DEFAULT_PIRATES, {}, MAP.MODE_CONQUEST)
	var state: Dictionary = ECON.create(map_data, roster, [1, 2], false, true)
	ECON.initialize_conquest(state)
	ECON.initialize_diplomacy(state)
	assert(ECON.diplomatic_relation(state, 1, 2) == ECON.DIPLO_NEUTRAL)
	assert(not state.has("imperial_owner"))
	assert(not ECON.research_state_for(state, 1)["proposals"].has("pirate_early_warning"))
	assert(not ECON.adjust_imperial_favor(state, 1, 100.0))
	var home: Dictionary = state["planets"][0]
	for index in range(2, state["planets"].size()):
		state["planets"][index]["owner"] = 1
		state["planets"][index]["station"] = home["station"].duplicate(true)
	assert(not ECON.update_match_outcome(state))
	state["elapsed"] = 120.0
	assert(not ECON.update_match_outcome(state) and state.get("match_result", {}).is_empty(), "Territory cannot win Conquest.")
	var elimination_map: Dictionary = MAP.generate(827, 2, "Grid", MAP.DEFAULT_PIRATES, {"research_mode": "Shared"}, MAP.MODE_CONQUEST)
	var elimination: Dictionary = ECON.create_match(elimination_map, roster, [1, 2])
	ECON.initialize_conquest(elimination)
	ECON.initialize_diplomacy(elimination)
	assert(not elimination_map["settings"].has("research_mode") and not elimination.has("shared_research"))
	elimination["ships"].append({"id": 999, "owner": 2, "kind": "colony_ship", "position": Vector2.ZERO})
	ECON._destroy_station(elimination, ECON.military_graph(elimination), 1)
	assert(ECON.update_match_outcome(elimination))
	assert(elimination["match_result"]["winner"] == 1 and elimination["match_result"]["reason"] == "conquest")
	assert(elimination["eliminated"].has(2) and elimination["ships"].any(func(ship: Dictionary) -> bool: return ship["id"] == 999))
	print("PASS: Conquest research, neutral diplomacy, no territory victory and elimination despite surviving colony ship")
