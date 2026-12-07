extends SceneTree
const E = preload("res://scripts/economy_rules.gd")
const M = preload("res://scripts/planet_map.gd")

func _initialize() -> void:
	var opening: Dictionary = E.create(M.generate(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2, "ai": true}}, [1, 2])
	assert(opening["ships"].size() == 8)
	for owner in [1, 2]:
		var fleet: Array = opening["ships"].filter(func(craft: Dictionary) -> bool: return int(craft["owner"]) == owner)
		assert(fleet.size() == 4)
		assert(fleet.filter(func(craft: Dictionary) -> bool: return craft["kind"] == "miner").size() == 3)
		assert(fleet.filter(func(craft: Dictionary) -> bool: return craft["kind"] == "ship").size() == 1)
		assert(int(E.objective_progress(opening, owner).get("science_built", 0)) == 0)
		assert(opening["planets"][owner - 1]["stock"] == E.STARTING_STOCK or opening["planets"][owner - 1]["stock"]["Metals"] == E.STARTING_STOCK["Metals"])
		assert(E.credit_balance(opening, owner) == E.STARTING_GC)
		assert(opening["planets"][owner - 1]["yards"].size() == 1 and opening["planets"][owner - 1]["yards"][0]["level"] == 1)
		var upkeep: float = float(E.empire_totals(opening, owner)["upkeep"])
		assert(is_equal_approx(upkeep, 3.0 * E.ship_upkeep("miner") + E.ship_upkeep("ship")) and E.base_galactic_income(opening, owner) > upkeep)
	opening["ai_players"].clear()
	E._accrue_base_galactic_income(opening, 1.0)
	E._pay_fleet_upkeep(opening, 1.0)
	assert(is_equal_approx(E.credit_balance(opening, 1), E.STARTING_GC + E.BASE_GALACTIC_INCOME - 3.0 * E.ship_upkeep("miner") - E.ship_upkeep("ship")))
	var state: Dictionary = E.create(M.generate(827, 1, "Grid"), {1: {"team": 1}}, [1], false)
	var p: Dictionary = state["planets"][0]
	assert(p["yards"].size() == 1 and p["yards"][0]["level"] == 1 and p["pds"].is_empty() and p["buildings"].is_empty())
	assert(p["stock"]["Crystals"] == 0.0)
	for resource in E.RESOURCES:
		assert(E.rate(p, resource) == (E.STATION_BASE_FOOD if resource == "Food" else 0.0))
	for year in range(10):
		E.step(state, 1.0)
	assert(float(p["population"]) > 450.0 and float(p["population"]) <= 465.0)
	assert(p["stock"]["Metals"] == 165.0 and p["stock"]["Crystals"] == 0.0 and p["stock"]["Food"] > 30.0)
	var bodies: Array = E.system_bodies(p, int(state["map"]["seed"]), 0)
	var site: int = E.planetary_resource_slot(bodies, "Food")
	var before_stock: Dictionary = p["stock"].duplicate()
	assert(not E.authority_operation_for(state, 1, 0, "planet_build", "%d:Food" % site))
	assert(not E.authority_operation_for(state, 1, 0, "economy", "Food"))
	assert(p["stock"] == before_stock and p["queue"].is_empty())
	assert(E.authority_operation_for(state, 1, 0, "attachment", "agriculture:2"))
	assert(E.rate(p, "Food") == E.STATION_BASE_FOOD)
	for year in range(20):
		E.step(state, 1.0)
	assert(E.authority_operation_for(state, 1, 0, "attachment", "industry:3"))
	for year in range(8):
		E.step(state, 1.0)
	assert(E.rate(p, "Food") > E.STATION_BASE_FOOD and E.rate(p, "Metals") > 0.0)
	assert(E.rate(p, "Crystals") == 0.0 and p["buildings"].is_empty())
	assert(E.free_attachment_port(p) == 4)
	assert(not E.authority_operation_for(state, 1, 0, "economy", "warehouse"))
	assert(E.authority_operation_for(state, 1, 0, "attachment", "warehouse:4"))
	assert(not E.authority_operation_for(state, 1, 0, "attachment", "warehouse"))
	var rates: Dictionary = {}
	for resource in E.RESOURCES:
		rates[resource] = E.rate(p, resource)
	p["planet_blockaded"] = true
	for resource in E.RESOURCES:
		assert(E.rate(p, resource) == rates[resource])
	var target: int = 1
	while not E.has_planets(state["planets"][target]):
		target += 1
	var colony: Dictionary = {"id": 999, "owner": 1, "crew": 250.0, "unit_order": {}, "position": E.station_position(state, target, float(state["elapsed"])), "cargo": {"Food": 20.0}}
	assert(E._convert_colony(state, colony, target))
	var founded: Dictionary = state["planets"][target]
	assert(founded["population"] == 250.0 and founded["stock"]["Food"] == 20.0)
	assert(founded["yards"].is_empty() and founded["queue"].is_empty())
	for port in range(1, E.station_port_count(founded) + 1):
		assert(E.attachment_port_available(founded, port))
	assert(not E.authority_operation_for(state, 1, target, "fighter", ""))
	for resource in E.RESOURCES:
		assert(E.rate(founded, resource) == (E.STATION_BASE_FOOD if resource == "Food" else 0.0))
	assert(E.authority_operation_for(state, 1, target, "yard", "port:1"))
	E._work_station_queue(state, target, founded, 60.0)
	assert(E.shipyard_at_port(founded, 1) == 0 and founded["yards"][0]["level"] == 1)
	# A roaming/retreating pirate must shoot nearby players without a hunt
	# assignment, while ignoring closer pirates and neutral escapees.
	state["elapsed"] = E.PIRATE_GRACE_YEARS - 1.0
	assert(not E.empires_hostile(state, E.PIRATE_OWNER, 1))
	state["elapsed"] = E.PIRATE_GRACE_YEARS + E.PIRATE_AGGRESSION_RAMP_YEARS
	assert(E.empires_hostile(state, E.PIRATE_OWNER, 1))
	assert(E.empires_hostile(state, 1, E.PIRATE_OWNER))
	assert(not E.empires_hostile(state, E.PIRATE_OWNER, 0))
	var pirate: Dictionary = {"id": 9001, "owner": E.PIRATE_OWNER, "kind": "fighter", "rogue": true}
	var enemy: Dictionary = {"id": 9002, "owner": 1, "kind": "fighter"}
	var friendly: Dictionary = {"id": 9003, "owner": E.PIRATE_OWNER, "kind": "fighter"}
	var neutral: Dictionary = {"id": 9004, "owner": 0, "kind": "fighter"}
	var positions: Dictionary = {9001: Vector2.ZERO, 9002: Vector2(80, 0), 9003: Vector2(10, 0), 9004: Vector2(20, 0)}
	var roster: Dictionary = {9001: pirate, 9002: enemy, 9003: friendly, 9004: neutral}
	var cells: Dictionary = {Vector2i.ZERO: [pirate, enemy, friendly, neutral]}
	for phase in ["roam", "retreat"]:
		pirate["pirate_phase"] = phase
		pirate["blaster_cooldown"] = 0.0
		var damage: Dictionary = {}
		E._pirate_fire(state, pirate, positions, roster, cells, {}, damage, {}, {}, {}, PackedFloat64Array(), 0.1)
		assert(float(damage.get(9002, 0.0)) > 0.0 and damage.size() == 1)
		assert(int(pirate["combat_target"]) == 9002 and pirate["pirate_phase"] == phase)
	print("PASS: home shipyards, base income, explicit production, colony conservation, colony shipyard construction and pirate defensive fire")
	quit(0)
