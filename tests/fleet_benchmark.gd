extends SceneTree
const MAP = preload("res://scripts/planet_map.gd")
const ECON = preload("res://scripts/economy_rules.gd")

func _stats(samples: Array) -> Dictionary:
	var sorted: Array = samples.duplicate()
	sorted.sort()
	return {"p50_ms": sorted[ceili(sorted.size() * 0.50) - 1], "p95_ms": sorted[ceili(sorted.size() * 0.95) - 1], "p99_ms": sorted[ceili(sorted.size() * 0.99) - 1], "max_ms": sorted.back()}

func _initialize() -> void:
	var counts: Array = [500, 1000, 2500, 5000, 10000]
	var scenarios: Array = ["dispersed", "battle", "swarm", "logistics"]
	var ticks: int = 100
	var seed_value: int = 827
	var speed: int = 1
	var detailed_profile: bool = false
	var replay: bool = false
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--ships="):
			counts = [int(arg.get_slice("=", 1))]
		elif arg.begins_with("--scenario="):
			scenarios = [arg.get_slice("=", 1)]
		elif arg.begins_with("--ticks="):
			ticks = int(arg.get_slice("=", 1))
		elif arg.begins_with("--seed="):
			seed_value = int(arg.get_slice("=", 1))
		elif arg.begins_with("--speed="):
			speed = int(arg.get_slice("=", 1))
		elif arg == "--profile-detail":
			detailed_profile = true
		elif arg == "--replay":
			replay = true
	if ticks < 1 or speed not in [1, 5] or int(counts[0]) < 1:
		push_error("Invalid benchmark options")
		quit(2)
		return
	for scenario in scenarios:
		if scenario not in ["dispersed", "battle", "battle_clear", "battle_cloud_edge", "swarm", "logistics", "peaceful_mixed", "formation"]:
			push_error("Unknown scenario")
			quit(2)
			return
		for count in counts:
			_run_case(int(count), str(scenario), ticks, seed_value, speed, detailed_profile, replay)
	quit()

func _run_case(count: int, scenario: String, ticks: int, seed_value: int, speed: int, detailed_profile: bool, replay: bool) -> void:
	var roster: Dictionary = {}
	var players: Array[int] = []
	for owner in range(1, 9):
		players.append(owner)
		roster[owner] = {"team": 1 if scenario in ["swarm", "formation"] else owner, "ai": false}
	var state: Dictionary = ECON.create(MAP.generate(seed_value, 8, "Radial"), roster, players, false)
	if scenario == "peaceful_mixed":
		ECON.initialize_diplomacy(state)
	state["fog_of_war"] = false
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var points: Array = state["map"]["points"]
	if scenario == "battle_clear":
		state["map"]["nebulae"] = []
	elif scenario == "battle_cloud_edge":
		var center: Vector2 = points[0]
		var outline := PackedVector2Array([center + Vector2(-1200, -1200), center + Vector2(0, -1200), center + Vector2(0, 1200), center + Vector2(-1200, 1200)])
		state["map"]["nebulae"] = [{"outline": outline, "center": center - Vector2(600, 0), "radius": 1400.0}]
	var dense: bool = scenario.begins_with("battle") or scenario == "swarm"
	var graph: Dictionary = ECON.military_graph(state) if scenario == "formation" else {}
	for i in range(count):
		var owner: int = i % 8 + 1
		var node: int = owner - 1 if scenario == "logistics" else i % points.size()
		if dense:
			node = 0
		var kind: String = ["miner", "ship", "fighter", "colony_ship"][i % 4] if scenario == "logistics" else "fighter"
		if scenario == "peaceful_mixed" and (i >> 3) % 20 < 2:
			kind = "miner" if (i >> 3) % 20 == 0 else "ship"
			node = owner - 1
		var radius: float = 300.0 if dense else 800.0
		var position: Vector2 = points[node] + Vector2.from_angle(rng.randf_range(0.0, TAU)) * sqrt(rng.randf()) * radius
		state["ships"].append({"id": i + 1, "kind": kind, "owner": owner, "origin": owner - 1, "at": node, "position": position, "heading": Vector2.UP, "navigation_target": position, "route": [], "leg": 0.0, "source": -1, "dest": -1, "hp": ECON.ship_max_hp(kind), "crew": 0.0, "cargo": ECON.empty_stock(), "field": -1, "mining_mode": "idle", "field_leg": 0.0})
	state["next_id"] = count + 1
	if scenario == "formation":
		# Eight same-team, independently ordered formations on real lanes.
		# Begin with aligned slots and staggered progress; retain all ordinary
		# combat, obstacle, separation and contact processing during the run.
		for craft in state["ships"]:
			var origin: int = int(craft["owner"]) - 1
			var destination: int = int(graph["adjacent"][origin][0])
			craft["at"] = origin
			craft["dest"] = destination
			craft["operation_target"] = destination
			craft["route"] = [destination]
		ECON._sync_operations(state)
		for craft in state["ships"]:
			var origin: Vector2 = graph["points"][int(craft["at"])]
			var axis: Vector2 = origin.direction_to(graph["points"][int(craft["dest"])])
			craft["position"] = origin + axis * float(int(craft["id"]) % 17) + ECON._formation_offset(craft, axis)
			craft["navigation_target"] = craft["position"]
	var samples: Array = []
	var phase_samples: Dictionary = {}
	var misses: int = 0
	var peak: int = count
	var minimum: int = count
	var slowest_tick: Dictionary = {}
	var slowest_ms: float = -1.0
	var memory_start: int = OS.get_static_memory_usage()
	for tick in range(ticks):
		var profile: Dictionary = {"Economy": 0}
		if detailed_profile:
			profile["_detail"] = true
		var start: int = Time.get_ticks_usec()
		for substep in range(speed):
			ECON.step(state, 0.1, profile)
		var ms: float = float(Time.get_ticks_usec() - start) / 1000.0
		samples.append(ms)
		misses += int(ms > 100.0)
		if ms > slowest_ms:
			slowest_ms = ms
			var phase_ms: Dictionary = {}
			for key in profile:
				if key == "_detail":
					continue
				phase_ms[key] = float(profile[key]) / 1000.0
			slowest_tick = {"index": tick, "ms": ms, "phases_ms": phase_ms}
		for key in profile:
			if key == "_detail":
				continue
			if not phase_samples.has(key):
				phase_samples[key] = []
			phase_samples[key].append(float(profile[key]) / 1000.0)
		peak = maxi(peak, state["ships"].size())
		minimum = mini(minimum, state["ships"].size())
		if replay:
			print("FLEET_REPLAY ", tick + 1, " ", var_to_str(state).sha256_text())
			if scenario == "logistics":
				var assignments: Array = []
				for miner in state["ships"]:
					if miner["kind"] == "miner":
						assignments.append([miner["id"], miner.get("field", -1), miner.get("chunk", -1), miner.get("mining_anchor", -1)])
				print("FLEET_MINING ", tick + 1, " ", JSON.stringify(assignments))
	var phases: Dictionary = {}
	for key in phase_samples:
		phases[key] = _stats(phase_samples[key])
	print("FLEET_BENCH " + JSON.stringify({
		"version": ProjectSettings.get_setting("application/config/version"),
		"engine": Engine.get_version_info()["string"], "cpu": OS.get_processor_name(),
		"cpu_threads": OS.get_processor_count(), "os": OS.get_name(),
		"mode": "headless_simulation", "seed": seed_value, "scenario": scenario,
		"players": 8, "speed": speed, "ticks": ticks, "initial_ships": count,
		"minimum_ships": minimum, "peak_ships": peak, "final_ships": state["ships"].size(),
		"deadline_misses": misses, "first_tick_ms": samples[0],
		"steady_tick_ms": _stats(samples.slice(1)) if ticks > 1 else {},
		"tick_ms": _stats(samples), "phases_ms": phases, "slowest_tick": slowest_tick,
		"static_memory_start_bytes": memory_start, "static_memory_end_bytes": OS.get_static_memory_usage(),
	}))
