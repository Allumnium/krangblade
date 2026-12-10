extends SceneTree
## Run with --script res://tests/network_smoke.gd -- host 2 [normal|threaded]
## or --script res://tests/network_smoke.gd -- client 2 1 [normal|threaded]
var session: Node
var role: String = ""
var expected_players: int = 2
var saw_match: bool = false
var started: bool = false
var finishing: bool = false
var guest_return_scheduled: bool = false
var ready_sent: bool = false
var color_requested: bool = false
var expected_color: int = 0
var economy_verified: bool = false
var diplomacy_stage: int = 0
var observed_commands: Dictionary = {}
var home_index: int = -1
var cancel_id: int = -1
var cancel_sent: bool = false
var cancelled_yard_id: int = -1
var promoted_yard_id: int = -1
var yard_rebuilt: bool = false
var station_retry_msec: int = 0
var station_blockers_seen_msec: int = -1
var commands_sent: bool = false
var hold_release_id: int = -1
var hold_release_sent: bool = false
var hold_release_verified: bool = false
var stop_hold_sent: bool = false
var stop_sent: bool = false
var stop_verified: bool = false
var direct_test_stage: int = 0
var direct_verified: bool = false
var miner_weapon_verified: bool = false
var next_diagnostic: float = 10.0
var speed_stage: int = 0
var paused_elapsed: float = -1.0
# End at 5x so sequential station construction completes within the real-time budget.
const TEST_SPEEDS: Array[int] = [0, 2, 1, 5]
const ECON = preload("res://scripts/economy_rules.gd")
var saw_loading: bool = false
var preview_seed: int = 0
var mode: String = "normal"
var threaded_start_elapsed: float = 0.0
var threaded_guest_ids: Array[int] = []
var threaded_client_stage: int = 0
var threaded_host_stage: int = 0
var individual_stage: int = 0
var individual_started_project: bool = false
var individual_yard_requested: bool = false
var individual_yard_observed: bool = false
var individual_expansion_stage: int = 0
var individual_port_six_requested: bool = false
const REGIONAL = preload("res://scripts/regional_topology.gd")
const FOG = preload("res://scripts/fog_of_war.gd")
var regional_stage: int = 0
var regional_ship: int = -1
var regional_gate: int = -1
var regional_arrival: Vector2 = Vector2.INF
var regional_arrival_time: float = -1.0
var regional_move_goal: Vector2 = Vector2.INF
var regional_saw_charge: bool = false
var founding_stage: int = 0
const MAP = preload("res://scripts/planet_map.gd")
const RULES = preload("res://scripts/lobby_rules.gd")

func _expected_layout() -> String:
	return MAP.DEFAULT_LAYOUT

func _initialize() -> void:
	call_deferred("_begin")

func _begin() -> void:
	var args: PackedStringArray = OS.get_cmdline_user_args()
	if args.size() < 2:
		_fail("Missing role/count arguments.")
		return
	role = args[0]
	expected_players = int(args[1])
	mode = str(args[2]) if role == "host" and args.size() >= 3 else (str(args[3]) if role == "client" and args.size() >= 4 else "normal")
	session = root.get_node_or_null("GameSession")
	if session == null:
		_fail("GameSession autoload is missing.")
		return
	# The detailed fixture mutates canonical state; the threaded mode exercises
	# only public ENet commands and detached snapshots.
	session.set("threaded_authority_requested", mode in ["threaded", "individual", "regional", "regional-crown"])
	session.connect("phase_changed", _phase_changed)
	session.connect("roster_changed", _roster_changed)
	# Multi-peer stress has much less CPU per Godot process on CI runners.
	# Preserve every check; only the wall-clock validation budget scales.
	var smoke_timeout_seconds: float = 65.0 if expected_players <= 2 else (180.0 if expected_players <= 3 else 330.0)
	if expected_players == 2 and mode == "regional-crown":
		smoke_timeout_seconds = 110.0
	create_timer(smoke_timeout_seconds).timeout.connect(_network_timeout)
	if role == "host":
		if not bool(session.call("host_game", "TestHost")):
			_fail("Could not host.")
		elif mode == "normal":
			session.call("choose_lobby_seed", 827)
	elif role == "client":
		var index: int = int(args[2]) if args.size() >= 3 else 1
		if mode == "normal":
			session.call("start_lobby_browser", "127.0.0.1")
			var deadline: int = Time.get_ticks_msec() + 8000
			while not session.get("discovered_lobbies").has("127.0.0.1") and Time.get_ticks_msec() < deadline:
				await process_frame
			var games: Dictionary = session.get("discovered_lobbies")
			if not games.has("127.0.0.1") or games["127.0.0.1"]["name"] != "TestHost" or games["127.0.0.1"]["layout"] != _expected_layout():
				_fail("LAN host discovery did not return the actual lobby.")
				return
			session.call("stop_lobby_browser")
		if not bool(session.call("join_game", "Guest%d" % index, "127.0.0.1")):
			_fail("Could not join.")
	else:
		_fail("Unrecognized role.")

func _roster_changed() -> void:
	if session == null or str(session.get("phase")) != "lobby" or saw_match:
		return
	var roster: Dictionary = session.get("players")
	if mode in ["regional", "regional-crown", "founding"]:
		var preset: String = "Hub" if expected_players == 2 else "Ring"
		var game_mode: String = RULES.MODE_RTS if mode == "regional-crown" else RULES.MODE_CONQUEST
		var knowledge: String = MAP.MAP_EXPLORED if mode == "regional-crown" else MAP.MAP_UNEXPLORED
		var density: String = "Some" if mode == "regional" else "Lots"
		if role == "host":
			if not color_requested:
				color_requested = true
				session.call("choose_game_mode", game_mode)
				if mode == "regional-crown" and expected_players == 2:
					if session.get("map_layout") != preset:
						_fail("Hosted Crown did not default to Hub.")
						return
				else:
					session.call("choose_map_layout", preset)
				var prior_seed: int = int(session.get("lobby_map_seed"))
				session.call("choose_map_setting", "map_knowledge", MAP.MAP_UNEXPLORED)
				var unexplored_seed: int = int(session.get("lobby_map_seed"))
				session.call("choose_map_setting", "map_knowledge", MAP.MAP_EXPLORED)
				var explored_seed: int = int(session.get("lobby_map_seed"))
				session.call("choose_map_setting", "map_knowledge", MAP.MAP_EXPLORED)
				if unexplored_seed == prior_seed or explored_seed == unexplored_seed or int(session.get("lobby_map_seed")) != explored_seed:
					_fail("Map knowledge changes must reroll once in either direction.")
					return
				session.call("choose_map_setting", "map_knowledge", knowledge)
				session.call("choose_lobby_seed", 827)
				session.call("choose_map_setting", "nebula_density", density)
			if roster.size() == expected_players and not started and bool(session.call("can_start")):
				started = true
				session.call_deferred("start_match")
		else:
			var peer_id: int = session.multiplayer.get_unique_id()
			var settings: Dictionary = session.get("map_settings")
			if roster.has(peer_id) and session.get("game_mode") == game_mode and session.get("map_layout") == preset and int(session.get("lobby_map_seed")) == 827 and settings.get("map_knowledge") == knowledge and settings.get("nebula_density") == density and not ready_sent:
				session.call("choose_map_layout", "Radial")
				session.call("choose_map_setting", "map_knowledge", MAP.MAP_EXPLORED if knowledge == MAP.MAP_UNEXPLORED else MAP.MAP_UNEXPLORED)
				if session.get("map_layout") != preset or session.get("map_settings").get("map_knowledge") != knowledge:
					_fail("Guest changed host-owned map settings.")
					return
				ready_sent = true
				session.call_deferred("toggle_ready")
		return
	if mode == "individual":
		if role == "host":
			if not color_requested:
				color_requested = true
				session.call("choose_map_layout", _expected_layout())
				session.call("choose_lobby_seed", 827)
				session.call("choose_map_setting", "research_mode", "Shared")
				if session.get("map_settings").has("research_mode"):
					_fail("Host restored retired research setting.")
					return
			if roster.size() == expected_players and not started and bool(session.call("can_start")):
				started = true
				session.call_deferred("start_match")
		else:
			var peer_id: int = session.multiplayer.get_unique_id()
			if roster.has(peer_id) and not ready_sent:
				if session.get("map_settings").has("research_mode"):
					_fail("Retired research setting replicated.")
					return
				ready_sent = true
				session.call_deferred("toggle_ready")
		return
	if role == "host":
		if not color_requested:
			color_requested = true
			session.call("reroll_lobby_map")
			session.call("choose_map_layout", _expected_layout())
			session.call("choose_map_layout", "invalid")
			session.call("choose_color", 1, RULES.MAX_PLAYERS)
			return
		if roster.size() == expected_players and not started and bool(session.call("can_start")):
			started = true
			session.call_deferred("start_match")
	elif role == "client":
		var self_id: int = session.multiplayer.get_unique_id()
		var entry: Dictionary = roster.get(self_id, {})
		if not entry.is_empty() and not color_requested:
			color_requested = true
			if str(session.get("map_layout")) != _expected_layout():
				_fail("Host map layout did not replicate to lobby guest.")
				return
			var seed_before: int = int(session.get("lobby_map_seed"))
			session.call("reroll_lobby_map")
			if int(session.get("lobby_map_seed")) != seed_before:
				_fail("Guest was able to reroll the map.")
				return
			session.call("choose_map_layout", "Radial" if _expected_layout() != "Radial" else "Grid")
			expected_color = RULES.MAX_PLAYERS - 1 if expected_players == 2 else int(entry["color"])
			session.call("choose_color", self_id, RULES.MAX_PLAYERS) # occupied by host; must reject
			if expected_players == 2:
				session.call("choose_color", self_id, expected_color)
			return
		if not entry.is_empty() and int(entry.get("color", 0)) == expected_color and not bool(entry.get("ready", false)) and not ready_sent:
			ready_sent = true
			session.call_deferred("toggle_ready")

func _phase_changed() -> void:
	if session == null:
		return
	var phase: String = str(session.get("phase"))
	if phase == "loading":
		preview_seed = int(session.get("lobby_map_seed"))
		saw_loading = true
		if mode == "drop-loading" and role == "client":
			session.call_deferred("leave_session")
	elif phase == "match" and not saw_match:
		saw_match = true
		if mode == "trade":
			call_deferred("_begin_trade_network_check")
			return
		if mode == "founding":
			call_deferred("_begin_founding_network_check")
			return
		if mode in ["regional", "regional-crown"]:
			call_deferred("_begin_regional_network_check")
			return
		if mode == "individual":
			_begin_individual_network_check()
			return
		if mode == "drop-loading":
			_fail("Match started despite loading guest departing.")
			return
		var roster: Dictionary = session.get("players")
		if roster.size() != expected_players:
			_fail("Wrong roster size in match: %d" % roster.size())
			return
		var colors: Dictionary = {}
		for entry in roster.values():
			var choice: int = int(entry.get("color", 0))
			if choice < 1 or choice > RULES.MAX_PLAYERS or colors.has(choice):
				_fail("Empire colors must be unique and valid.")
				return
			colors[choice] = true
		if int(roster[1]["color"]) != RULES.MAX_PLAYERS or (expected_players == 2 and not colors.has(RULES.MAX_PLAYERS - 1)):
			_fail("Selected empire colors did not replicate.")
			return
		var owners: Array[int] = session.get("owners")
		var state: Dictionary = session.get("economy")
		if not state.has("diplomacy"):
			_fail("New matches must initialize bilateral diplomacy.")
			return
		for peer in roster:
			if ECON.credit_balance(state, int(peer)) != ECON.STARTING_GC:
				_fail("Starting treasury did not initialize for every peer.")
				return
			for other in roster:
				if peer != other and ECON.diplomatic_relation(state, int(peer), int(other)) != ECON.DIPLO_NEUTRAL:
					_fail("New matches must start neutral.")
					return
		if str(session.get("map_layout")) != _expected_layout() or state["map"].get("layout") != _expected_layout():
			_fail("Match map layout did not match host setting.")
			return
		if int(state["map"]["seed"]) != preview_seed or state["map"] != MAP.generate(preview_seed, expected_players, _expected_layout()):
			_fail("Generated map does not match authoritative seed and layout.")
			return
		var imperial: int = int(state.get("imperial_owner", 0))
		if imperial <= 0 or int(state["planets"][state["map"]["imperial_system"]]["owner"]) != imperial or session.get("players").has(imperial):
			_fail("Imperial core identity or ownership did not initialize.")
			return
		if state.has("shared_research") or state["map"]["settings"].has("research_mode") or ECON.research_state_for(state, imperial).is_empty():
			_fail("Crown did not initialize independent research for the Empire.")
			return
		for player in session.get("players"):
			var research: Dictionary = ECON.research_state_for(state, int(player))
			if research.get("proposals", {}).get("fleet_standardization") != 50.0 or research.get("active", "") != "":
				_fail("Crown did not initialize an independent project catalog for each peer.")
				return
			if ECON.getting_started_status(state, int(player)).is_empty():
				_fail("Initial Getting Started objectives did not replicate.")
				return
			if not state.has("favor_breakdown") or not state.get("imperial_favor", {}).has(player) or ECON.imperial_favor(state, int(player)) != 0.0:
				_fail("Initial Imperial favor did not replicate.")
				return
			if ECON.diplomatic_relation(state, imperial, int(player)) != ECON.DIPLO_NEUTRAL or not ECON.open_borders(state, imperial, int(player)) or not ECON.diplomacy_allows(state, imperial, int(player), "trade") or not ECON.diplomacy_allows(state, int(player), imperial, "trade") or not ECON.shares_group_vision(state, int(player), imperial) or ECON.shares_group_vision(state, imperial, int(player)):
				_fail("Imperial neutral trade or one-way vision opening did not replicate.")
				return
		if state["ships"].filter(func(craft: Dictionary) -> bool: return int(craft["owner"]) == imperial and craft["kind"] == "wall_segment").size() != ECON.IMPERIAL_WALL_SEGMENTS:
			_fail("Imperial perimeter missing.")
			return
		var imperial_patrols: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return int(craft["owner"]) == imperial and ECON.military_hull(str(craft["kind"])))
		var imperial_strength: float = preload("res://scripts/planet_map.gd").preset_factor(state["map"].get("settings", {}), "empire", 0.65, 1.50)
		if imperial_patrols.size() != maxi(1, roundi(15.0 * imperial_strength)) + maxi(1, roundi(9.0 * imperial_strength)) or not imperial_patrols.all(func(craft: Dictionary) -> bool: return craft.get("unit_order", {}).get("kind") == "patrol" and not bool(craft.get("holding", false))):
			_fail("Imperial military patrol roster missing.")
			return
		var pirate_bases: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["kind"] == "pirate_base")
		if pirate_bases.size() != clampi(expected_players + 1, 3, 5) or not state.has("pirate_next_reinforcement"):
			_fail("Pirate base roster or reinforcement schedule missing.")
			return
		if float(state.get("elapsed", 0.0)) < ECON.PIRATE_GRACE_YEARS:
			for player in session.get("players"):
				if ECON.empires_hostile(state, int(player), ECON.PIRATE_OWNER) or ECON.empires_hostile(state, ECON.PIRATE_OWNER, int(player)):
					_fail("Pirates hostile during opening grace period.")
					return
			if state["ships"].any(func(craft: Dictionary) -> bool: return int(craft["owner"]) == ECON.PIRATE_OWNER and craft.get("pirate_phase", "") == "hunt"):
				_fail("Pirates hunting during opening grace period.")
				return
		if mode == "normal" and not _check_map_codec(state):
			_fail("Static-map codec failed exact inventory round trip.")
			return
		if mode == "normal" and not _check_planet_motion_codec(state):
			_fail("Planet template or motion codec failed round trip.")
			return
		for owner in roster:
			var miners: int = 0
			var fighters: int = 0
			var freighters: int = 0
			var science_vessels: int = 0
			for craft in state["ships"]:
				if int(craft["owner"]) == int(owner):
					miners += 1 if craft["kind"] == "miner" else 0
					fighters += 1 if craft["kind"] == "fighter" else 0
					freighters += 1 if craft["kind"] == "ship" else 0
					science_vessels += 1 if craft["kind"] == "science_ship" else 0
			if miners != 3 or fighters != 0 or science_vessels != 0 or freighters != 1:
				_fail("Starting fleet did not replicate.")
				return
		if owners.size() != state["map"]["points"].size() or not state["map"]["cluster_sizes"].is_empty():
			_fail("Wrong territory count.")
			return
		if mode == "threaded":
			_begin_threaded_network_check(state)
			return
		if mode == "normal":
			if role == "host":
				var ordered: Array[int] = RULES.ordered_peers(roster)
				for peer in ordered:
					# Fund the existing large construction fixture after checking opening balances.
					state["galactic_credits"][peer] = 100000.0
				for index in range(ordered.size()):
					var outpost: Dictionary = state["planets"][int(state["map"]["planetless"][index])]
					outpost["owner"] = ordered[index]
					outpost["station"] = {"hp": ECON.STATION_HP, "station_expansion": true}
					outpost["stock"]["Metals"] = 25.0
					var depot_node: int = int(state["map"]["planetless"][index])
					ECON._survey(state, ECON._combat_group(state, ordered[index]), depot_node)
					var depot_point: Vector2 = state["map"]["points"][depot_node] + Vector2(250, 250)
					var depot: Dictionary = {"id": 996000 + index, "kind": "resource_depot", "owner": ordered[index], "origin": depot_node, "at": depot_node, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": depot_point, "heading": Vector2.UP, "hp": ECON.DEPOT_HP, "build_progress": 1.0, "crew": 0.0, "cargo": ECON.empty_stock()}
					state["ships"].append(depot)
					for resource in ECON.RESOURCES:
						assert(ECON.set_depot_policy(state, ordered[index], depot["id"], resource, 0.0, 100.0, false, false))
				# Isolate station destruction from the home-system RPC scenarios.
				var target_index: int = int(state["map"]["planetless"][expected_players])
				var target: Dictionary = state["planets"][target_index]
				target["owner"] = ordered[1]
				target["station"] = {"hp": ECON.LASER_DAMAGE}
				target["stock"]["Metals"] = 100.0
				var assault: Dictionary = {"id": 960000, "kind": "fighter", "aggressive_auto": true, "owner": ordered[0], "origin": 0, "at": target_index, "dest": target_index, "operation_target": target_index, "route": [], "leg": 0.0, "position": ECON.station_position(state, target_index, 0.0), "heading": Vector2.UP, "hp": ECON.SHIP_HP, "holding": true, "cargo": ECON.empty_stock()}
				state["ships"].append(assault)
				# A safe neutral system isolates cargo handoff from home-sector
				# hostilities and the station assault.
				var remote: int = -1
				var clearance: float = -1.0
				var remote_graph: Dictionary = ECON.military_graph(state)
				var remote_threats: Dictionary = ECON._salvage_threats(state, remote_graph)
				for candidate in range(state["planets"].size()):
					if candidate == target_index or int(state["planets"][candidate]["owner"]) != 0:
						continue
					var candidate_point: Vector2 = state["map"]["points"][candidate]
					var safe_for_all: bool = true
					for peer in ordered:
						if not ECON._salvage_safe(state, remote_graph, peer, candidate_point, candidate, remote_threats):
							safe_for_all = false
							break
					if not safe_for_all:
						continue
					var nearest: float = INF
					for occupied in range(state["planets"].size()):
						if int(state["planets"][occupied]["owner"]) != 0:
							nearest = minf(nearest, candidate_point.distance_to(state["map"]["points"][occupied]))
					if nearest > clearance:
						remote = candidate
						clearance = nearest
				assert(remote >= 0, "No neutral remote system is safe for every peer's fixture.")
				var test_point: Vector2 = state["map"]["points"][remote]
				var combat_site: int = -1
				var combat_clearance: float = -1.0
				for combat_candidate in range(state["planets"].size()):
					if combat_candidate == remote or int(state["planets"][combat_candidate]["owner"]) != 0:
						continue
					var combat_candidate_point: Vector2 = state["map"]["points"][combat_candidate]
					var combat_nearest: float = INF
					for combat_occupied in range(state["planets"].size()):
						if int(state["planets"][combat_occupied]["owner"]) != 0:
							combat_nearest = minf(combat_nearest, combat_candidate_point.distance_to(state["map"]["points"][combat_occupied]))
					if combat_nearest > combat_clearance:
						combat_site = combat_candidate
						combat_clearance = combat_nearest
				if combat_site < 0:
					combat_site = target_index
				var combat_point: Vector2 = state["map"]["points"][combat_site]
				for slot in range(2):
					var kind: String = "miner" if slot == 0 else "ship"
					var hull: Dictionary = {"id": 970000 + slot, "kind": kind, "owner": ordered[slot], "origin": slot, "at": combat_site, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": combat_point + Vector2.RIGHT * 100.0 * slot, "heading": Vector2.RIGHT, "hp": ECON.ship_max_hp(kind), "holding": true, "cargo": ECON.empty_stock()}
					hull["cargo"]["Metals"] = ECON.cargo_capacity(kind)
					state["ships"].append(hull)
				for system in state["planets"]:
					if bool(system["home"]):
						system["population"] = 150000.0
						system["yards"][0]["level"] = 2
						system["levels"]["Food"] = 3
						# Use retained storage without taking a port in the shipyard fixture.
						system["warehouse_level"] = 1
						for resource in ECON.RESOURCES:
							system["stock"][resource] = ECON.storage_capacity(system, resource) * 0.75
						# Dedicated held hull and salvage pile for the real RPC test.
						var index: int = state["planets"].find(system)
						ECON._finish(state, index, system, {"id": 900000 + index, "kind": "colony_ship", "population_allocated": ECON.CREW_COSTS["colony_ship"]})
						var craft: Dictionary = state["ships"].back()
						craft["holding"] = true
						var graph: Dictionary = ECON.military_graph(state)
						var repair_point: Vector2 = graph["points"][index] + Vector2.DOWN * minf(350.0, ECON.sector_limit(graph, index, Vector2.DOWN) * 0.5)
						var repairer: Dictionary = {"id": 980000 + index, "kind": "miner", "owner": system["owner"], "origin": index, "at": index, "dest": -1, "source": -1, "route": [], "leg": 0.0, "position": repair_point, "heading": Vector2.UP, "hp": ECON.SHIP_HP, "holding": true, "cargo": ECON.empty_stock(), "mining_mode": "delivery", "field": -1}
						repairer["cargo"]["Metals"] = 1.0
						var repair_victim: Dictionary = repairer.duplicate(true)
						repair_victim.merge({"id": 990000 + index, "kind": "ship", "position": repair_point + Vector2.RIGHT * 40, "hp": ECON.FREIGHTER_HP - 12.0, "cargo": ECON.empty_stock()}, true)
						state["ships"].append(repairer)
						state["ships"].append(repair_victim)
						var handoff_point: Vector2 = test_point
						var collector: Dictionary = repairer.duplicate(true)
						collector.merge({"id": 986000 + index, "at": remote, "position": handoff_point, "holding": true, "cargo": ECON.empty_stock(), "mine_auto": false, "salvage_auto": false, "repair_auto": false, "wander_auto": false}, true)
						collector["cargo"]["Metals"] = ECON.MINER_CAPACITY
						var hauler: Dictionary = repair_victim.duplicate(true)
						# The handoff receiver must be healthy: a 200-HP freighter has 400 max HP
						# and may abandon staging to seek repairs before a multi-peer transfer.
						hauler.merge({"id": 987000 + index, "at": remote, "position": handoff_point, "holding": true, "trade_auto": true, "hp": ECON.ship_max_hp("ship"), "cargo": ECON.empty_stock(), "salvage_auto": false, "resource_stage": {"node": remote, "anchor": remote, "point": handoff_point, "salvage_site": true}}, true)
						hauler["cargo"]["Metals"] = ECON.CARGO_CAPACITY - ECON.MINER_CAPACITY
						hauler["next_resource_stage_search"] = float(state["elapsed"]) + 5.0
						# Auto-Trade off: otherwise the adjacent repair victim receives the repairer's cargo by handoff.
						repair_victim["trade_auto"] = false
						state["ships"].append(collector)
						state["ships"].append(hauler)
						var haul_point: Vector2 = graph["points"][index] + Vector2.UP * minf(200.0, ECON.sector_limit(graph, index, Vector2.UP) * 0.4)
						var follow_leader: Dictionary = hauler.duplicate(true)
						follow_leader.erase("resource_stage")
						follow_leader.merge({"id": 988000 + index, "kind": "colony_ship", "at": index, "position": haul_point + Vector2.LEFT * 180.0, "navigation_target": haul_point + Vector2.LEFT * 180.0, "hp": ECON.ship_max_hp("colony_ship"), "wander_auto": false, "cargo": ECON.empty_stock()}, true)
						var follower: Dictionary = follow_leader.duplicate(true)
						follower.merge({"id": 989000 + index, "kind": "fighter", "hp": ECON.SHIP_HP, "position": haul_point + Vector2.LEFT * 380.0}, true)
						state["ships"].append(follow_leader)
						state["ships"].append(follower)
						var outpost_node: int = int(state["map"]["planetless"][index])
						var point: Vector2 = ECON.station_position(state, outpost_node, float(state["elapsed"])) + Vector2.RIGHT * 80.0
						var salvage_craft: Dictionary = repair_victim.duplicate(true)
						salvage_craft.merge({"id": 911000 + index, "origin": outpost_node, "at": outpost_node, "position": point, "holding": true, "cargo": ECON.empty_stock(), "hp": ECON.FREIGHTER_HP, "salvage_auto": false, "trade_auto": false, "wander_auto": false}, true)
						state["ships"].append(salvage_craft)
						var pile_id: int = 910000 + index
						state["salvage"][pile_id] = {"id": pile_id, "resource": "Metals", "amount": 1.0, "origin": point, "position": point, "drift": Vector2.ZERO, "born": 0.0, "claim": -1}
						# A moving hull collects a world drop directly into station stock.
						ECON._finish(state, index, system, {"id": 930000 + index, "kind": "ship", "population_allocated": ECON.CREW_COSTS["ship"]})
						var auto_craft: Dictionary = state["ships"].back()
						auto_craft["holding"] = true
						var auto_point: Vector2 = graph["points"][outpost_node] + Vector2.LEFT * ECON.sector_limit(graph, outpost_node, Vector2.LEFT) * 0.8
						auto_craft["at"] = outpost_node
						auto_craft["origin"] = outpost_node
						auto_craft["trade_auto"] = false
						auto_craft["position"] = auto_point + Vector2.DOWN * 90.0
						auto_craft["hold_position"] = auto_craft["position"]
						auto_craft["hold_sector"] = outpost_node
						var auto_pile_id: int = 940000 + index
						state["salvage"][auto_pile_id] = {"id": auto_pile_id, "resource": "Crystals", "amount": 2.0, "origin": auto_point, "position": auto_point, "drift": Vector2.ZERO, "born": 0.0, "expires_at": 105.0, "claim": -1}
						ECON._finish(state, index, system, {"id": 939000 + index, "kind": "colony_ship"})
						var farm: Dictionary = state["ships"].back()
						farm["holding"] = true
						farm["farm_auto"] = false
						ECON._finish(state, index, system, {"id": 944000 + index, "kind": "colony_ship", "population_allocated": ECON.COLONY_POPULATION})
						ECON._finish(state, index, system, {"id": 942000 + index, "kind": "science_ship"})
						var science: Dictionary = state["ships"].back()
						science["holding"] = true
						# Dock-separated freighters must deliver without exact-center arrival.
						for dock_slot in range(2):
							var docked: Dictionary = repair_victim.duplicate(true)
							var dock_point: Vector2 = ECON.station_position(state, outpost_node, float(state["elapsed"])) + Vector2.from_angle(float(dock_slot) * PI) * ECON.SHIP_CLEARANCE
							docked.merge({"id": 941000 + index * 2 + dock_slot, "position": dock_point, "holding": true, "cargo": ECON.empty_stock(), "hp": ECON.ship_max_hp("ship"), "origin": outpost_node, "at": outpost_node, "trade_auto": false, "wander_auto": false}, true)
							docked["cargo"]["Crystals"] = 1.0
							state["ships"].append(docked)
						# Explicit test-only movement/hold fighters, not opening fleet grants.
						for fixture_slot in range(2):
							ECON._finish(state, index, system, {"id": 915000 + index * 2 + fixture_slot, "kind": "fighter", "population_allocated": 0.0})
						# Separate focus-fire hull so the existing movement and hold
						# scenarios remain independent of this command.
						ECON._finish(state, index, system, {"id": 920000 + index, "kind": "fighter", "population_allocated": 0.0})
						# Dedicated scout with a long shared cooldown; Explore must dispatch anyway.
						var explore_id: int = 976000 + index
						ECON._finish(state, index, system, {"id": explore_id, "kind": "scout", "population_allocated": 0.0})
						var explorer: Dictionary = state["ships"].back()
						explorer["auto_cooldown_until"] = float(state["elapsed"]) + 100000.0
						explorer["arrival_wait_until"] = float(state["elapsed"]) + 100000.0
						explorer["holding"] = false
						# The queued fighter in this scenario is deliberately canceled;
						# supply a distinct completed launch to validate rally replication.
						var rally_point: Vector2 = graph["points"][index] + Vector2.UP * ECON.sector_limit(graph, index, Vector2.UP) * 0.65
						ECON.set_shipyard_rally(state, int(system["owner"]), index, 0, index, rally_point)
						ECON._finish(state, index, system, {"id": 943000 + index, "kind": "fighter", "population_allocated": 0.0})
						ECON._finish(state, index, system, {"id": 946000 + index, "kind": "fighter", "population_allocated": 0.0})
						var launch_id: int = 950000 + index
						system["yards"][0]["job"] = launch_id
						ECON._finish(state, index, system, {"id": launch_id, "kind": "fighter", "population_allocated": 0.0})
						system["yards"][0]["job"] = -1
						ECON.set_shipyard_rally(state, int(system["owner"]), index, 0, -1, Vector2.ZERO)
				# Seed independent morphing colonies for real-peer rejection checks.
				var morph_sites: Array[int] = []
				for site in range(state["planets"].size() - 1, expected_players - 1, -1):
					if site != remote and int(state["planets"][site]["owner"]) == 0 and not ECON.has_station(state["planets"][site]):
						morph_sites.append(site)
						if morph_sites.size() == expected_players:
							break
				assert(morph_sites.size() == expected_players)
				for index in range(expected_players):
					var site: int = morph_sites[index]
					var morph: Dictionary = {"id": 945000 + index, "kind": "colony_ship", "owner": ordered[index], "origin": index, "at": site, "dest": site, "source": -1, "route": [], "leg": 0.0, "position": ECON.colony_station_position(state, site, float(state["elapsed"]), 0.37), "heading": Vector2.UP, "hp": ECON.ship_max_hp("colony_ship"), "crew": ECON.COLONY_POPULATION, "cargo": ECON.empty_stock(), "unit_order": {"kind": "colonize", "target": site, "automatic": true, "orbit_phase": 0.37}, "colony_transform_progress": 0.0, "farm_auto": false}
					state["ships"].append(morph)
				# Isolated neutral hull exercises real guest replication of a defection.
				var rogue_point: Vector2 = state["map"]["points"][target_index]
				var rogue: Dictionary = {"id": 975000, "kind": "scout", "owner": ordered[0], "origin": 0, "at": target_index, "position": rogue_point, "heading": Vector2.UP, "hp": ECON.ship_max_hp("scout"), "crew": 20.0, "cargo": ECON.empty_stock()}
				ECON._make_rogue(rogue)
				state["ships"].append(rogue)
				state["rogue_events"] = {ordered[0]: {"epoch": 0, "total": 1, "count": 1, "kind": "scout", "position": rogue_point, "elapsed": float(state["elapsed"])}}
				session.call("_publish_economy")
			session.call_deferred("send_chat", "match smoke\nmessage")
			session.call_deferred("send_chat", "rate-limit duplicate")
			call_deferred("_prepare_commands")
			create_timer(0.5).timeout.connect(_check_economy_sync)
		if role == "host":
			if mode == "host-leave":
				create_timer(1.0).timeout.connect(func() -> void: session.call("leave_session"))
			elif mode == "normal":
				create_timer(0.25).timeout.connect(_return_after_all_verified)
	elif phase == "lobby" and saw_loading and not finishing:
		if mode in ["threaded", "individual", "regional", "regional-crown", "founding"] and saw_match:
			if mode == "founding" and founding_stage != 5:
				_fail("Returned before founding replication was verified.")
				return
			if mode in ["regional", "regional-crown"] and regional_stage != 4:
				_fail("Returned before regional gate round trip was verified.")
				return
			if mode == "individual" and (individual_stage != (4 if role == "host" else 3) or not individual_yard_observed or individual_expansion_stage != 3):
				_fail("Returned before individual research round trip was verified.")
				return
			if bool(session.get("threaded_authority_active")) or not (session.get("economy") as Dictionary).is_empty():
				_fail("Threaded authority or match state survived lobby return.")
				return
			finishing = true
			if role == "client":
				call_deferred("_finish_guest_return")
			else:
				_wait_for_guest_completion()
		elif (mode == "drop-loading" and role == "host") or (mode == "normal" and saw_match):
			if mode == "normal" and not economy_verified:
				_fail("Never verified all multiplayer command and replication checks before return.")
				return
			finishing = true
			var roster: Dictionary = session.get("players")
			var expected: int = 1 if mode == "drop-loading" else expected_players
			if roster.size() != expected:
				_fail("Wrong roster size after return.")
				return
			for id in roster.keys():
				if int(id) != 1 and bool((roster[id] as Dictionary).get("ready", true)):
					_fail("Guest remained ready after return.")
					return
			if role == "host" and mode == "normal":
				_wait_for_guest_completion()
			else:
				call_deferred("_finish_guest_return")
	elif phase == "offline" and not finishing:
		if (mode == "host-leave" and saw_match) or (mode == "drop-loading" and saw_loading and role == "client"):
			finishing = true
			create_timer(0.8 if role == "host" else 0.2).timeout.connect(_pass)
		else:
			_fail("Connection closed before expected transition.")

func _founding_fixture(state: Dictionary) -> Dictionary:
	var home: int = 1
	var owner: int = RULES.ordered_peers(session.get("players"))[home]
	var region: Dictionary = state["map"]["regions"][home]
	var center: Vector2 = region["center"]
	var star: Vector2 = state["map"]["points"][home]
	return {"home": home, "owner": owner, "star": star, "neutral": expected_players, "point": center + star.direction_to(center) * float(region["radius"]) * 0.85}

func _begin_founding_network_check() -> void:
	if role == "host":
		var state: Dictionary = session.get("economy")
		var fixture: Dictionary = _founding_fixture(state)
		if not ECON.station_founding_enabled(state):
			_fail("New regional skirmish did not enable Found Station.")
			return
		var id: int = state["next_id"]
		state["next_id"] = id + 1
		var home: int = fixture["home"]
		ECON._finish(state, home, state["planets"][home], {"id": id, "kind": "colony_ship", "population_allocated": 30.0})
		state["ships"].back()["position"] = (fixture["point"] as Vector2).move_toward(fixture["star"], 400.0)
		session.call("request_time_speed", 5)
	_check_founding_network()

func _check_founding_network() -> void:
	if session.get("phase") != "match":
		return
	var state: Dictionary = session.get("economy")
	var fixture: Dictionary = _founding_fixture(state)
	var site: int = ECON.navigation_system_count(state["map"])
	var self_id: int = session.call("local_faction_id")
	var founder: bool = self_id == int(fixture["owner"])
	if founder and founding_stage < 2:
		for ship in state["ships"]:
			if ship["kind"] != "colony_ship" or int(ship["owner"]) != fixture["owner"]:
				continue
			if founding_stage == 0:
				founding_stage = 1
				session.call("request_unit_orders", [{"ids": [ship["id"]], "order": {"kind": "found_station", "target": -1, "point": fixture["star"]}}])
			elif ship.has("foundation_failed_at"):
				if ship.has("unit_order") or state["planets"].size() != site:
					_fail("Claimed placement changed the guest hull's order or station roster.")
					return
				founding_stage = 2
				session.call("request_unit_orders", [{"ids": [ship["id"]], "order": {"kind": "found_station", "target": -1, "point": fixture["point"]}}])
			break
	if state["planets"].size() == site + 1 and founding_stage < 3:
		var station: Dictionary = state["planets"][site]
		if int(station["owner"]) != fixture["owner"] or ECON.station_position(state, site, 0.0) != fixture["point"] or ECON.station_port_count(station) != 2 or not is_equal_approx(float(station["population"]), 30.0):
			_fail("Founded station did not retain exact placement, owner, ports and crew.")
			return
		if (founder and founding_stage != 2) or (role == "client" and int(session.get("diagnostic_planet_compact_received")) == 0):
			_fail("Guest did not see authenticated founding and compact planet replication.")
			return
		var fog = FOG.new()
		fog.update(state, self_id, ECON.combat_group(state, self_id), state["map"]["size"])
		if fog.station_visible(state, site, state["map"]["size"]) != founder:
			_fail("Founding revealed the station to a remote empire without sight.")
			return
		founding_stage = 3
		if role == "host":
			var neutral: int = fixture["neutral"]
			var anchor: Vector2 = state["map"]["points"][neutral]
			var id: int = state["next_id"]
			state["next_id"] = id + 1
			ECON._finish(state, site, station, {"id": id, "kind": "colony_ship", "population_allocated": 30.0})
			state["ships"].back()["position"] = anchor + Vector2(250, 0)
	if founding_stage == 3 and founder:
		for ship in state["ships"]:
			if ship["kind"] != "colony_ship" or int(ship["owner"]) != fixture["owner"] or int(ship["origin"]) != site:
				continue
			founding_stage = 4
			var neutral: int = fixture["neutral"]
			var offset: Vector2 = state["map"]["points"][neutral] + Vector2(250, 0)
			session.call("request_unit_orders", [{"ids": [ship["id"]], "order": {"kind": "found_station", "target": neutral, "point": offset}}])
			break
	var star_site: Dictionary = state["planets"][fixture["neutral"]]
	if founding_stage in [3, 4] and int(star_site["owner"]) == fixture["owner"]:
		if state["planets"].size() != site + 1 or ECON.station_port_count(star_site) != 4 or ECON.station_population_growth(star_site) < 1.0:
			_fail("Star founding did not use the existing anchor and star bonuses.")
			return
		founding_stage = 5
		print("PASS: claimed rejection, exact deep-space and snapped star founding replicated over ENet (%s)" % role)
		if role == "client":
			session.call("send_chat", "founding verified")
	if role == "host" and founding_stage == 5:
		var acknowledgments: Dictionary = {}
		for item in session.get("match_chat"):
			if item.get("message", "") == "founding verified":
				acknowledgments[int(item["sender"])] = true
		if acknowledgments.size() == expected_players - 1 and acknowledgments.has(fixture["owner"]):
			session.call("return_to_lobby")
			return
	create_timer(0.1).timeout.connect(_check_founding_network)

# Real ENet regional preview: every peer operates its own starting Freighter
# through public commands; only the host worker mutates authority state.
func _begin_regional_network_check() -> void:
	var state: Dictionary = session.get("economy")
	var map_data: Dictionary = state["map"]
	var preset: String = "Hub" if expected_players == 2 else "Ring"
	var ordered: Array[int] = RULES.ordered_peers(session.get("players"))
	var self_id: int = session.multiplayer.get_unique_id()
	var home: int = ordered.find(self_id)
	if home < 0 or ordered.size() != expected_players or map_data.get("regional_preset") != preset or int(map_data["seed"]) != 827 or not bool(state.get("fog_of_war", false)):
		_fail("Regional preview topology or fog did not replicate.")
		return
	if MAP.starts_explored(map_data) != (mode == "regional-crown"):
		_fail("Starting map knowledge did not replicate.")
		return
	if map_data["settings"].get("nebula_density") != ("Some" if mode == "regional" else "Lots"):
		_fail("Lobby nebula density did not carry into the regional match.")
		return
	var expected: Dictionary = MAP.generate_skirmish(827, expected_players, preset, map_data["pirates"], map_data["settings"], map_data["mode"])
	if map_data["points"] != expected["points"] or not map_data.has("nebulae") or map_data["nebulae"] != expected["nebulae"]:
		_fail("Seeded nebula outlines did not survive the regional snapshot.")
		return
	if bool(session.get("threaded_authority_active")) != (role == "host"):
		_fail("Regional scenario did not activate host worker.")
		return
	if mode == "regional-crown":
		var imperial: int = int(state.get("imperial_owner", 0))
		var capital: int = int(map_data.get("imperial_system", -1))
		if imperial <= 0 or capital < 0 or int(state["planets"][capital]["owner"]) != imperial or ECON.diplomatic_relation(state, self_id, imperial) != ECON.DIPLO_NEUTRAL or not ECON.diplomacy_allows(state, self_id, imperial, "trade") or not ECON.diplomacy_allows(state, imperial, self_id, "trade"):
			_fail("Regional Crown Imperial capital or neutral trade did not replicate.")
			return
		var walls: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["owner"] == imperial and craft["kind"] == "wall_segment")
		var cannons: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return craft["owner"] == imperial and craft["kind"] == "defense_cannon")
		var expected_cannons: int = maxi(1, int(state["planets"][capital]["planet_count"]))
		var mounted: int = 0
		for cannon in cannons:
			if walls.any(func(wall: Dictionary) -> bool: return (wall["position"] as Vector2).distance_to(cannon["position"]) < 80.0):
				mounted += 1
		if walls.size() != ECON.IMPERIAL_WALL_SEGMENTS or cannons.size() != expected_cannons or mounted != ceili(float(expected_cannons) * 0.5):
			_fail("Regional Crown layered Imperial defenses did not replicate.")
			return
	elif int(state.get("imperial_owner", 0)) != 0:
		_fail("Regional Conquest unexpectedly contains the Empire.")
		return
	for craft in state["ships"]:
		if int(craft["owner"]) == self_id and craft["kind"] == "ship":
			regional_ship = int(craft["id"])
			break
	for gate in map_data["gates"]:
		if int(gate["region"]) == home:
			regional_gate = int(gate["id"])
			break
	if regional_ship < 0 or regional_gate < 0:
		_fail("Regional home Freighter or gateway missing.")
		return
	if role == "host":
		session.call("request_time_speed", 5)
	var gate: Dictionary = map_data["gates"][regional_gate]
	var point: Vector2 = gate["position"]
	var anchor: int = ECON.patrol_node(state, ECON.military_graph(state), self_id, point)
	if anchor < 0:
		_fail("No local regional position anchor.")
		return
	# A guessed undiscovered connection must not grant travel. Then move
	# locally to survey it and use the legitimate authenticated command.
	session.call("request_unit_orders", [{"ids": [regional_ship], "order": {"kind": "position", "target": anchor, "point": point, "move_only": true}}], false)
	session.call("request_unit_orders", [{"ids": [regional_ship], "order": {"kind": "regional_gate", "target": int(gate["destination"])}}], false)
	_check_regional_network()

func _check_regional_network() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var map_data: Dictionary = state["map"]
	var self_id: int = session.multiplayer.get_unique_id()
	var gate: Dictionary = map_data["gates"][regional_gate]
	var partner: Dictionary = map_data["gates"][int(gate["destination"])]
	var craft: Dictionary = {}
	for candidate in state["ships"]:
		if int(candidate["id"]) == regional_ship:
			craft = candidate
			break
	if craft.is_empty() or int(craft["owner"]) != self_id:
		_fail("Regional Freighter lost or ownership changed.")
		return
	var region: int = REGIONAL.region_at(map_data, craft["position"])
	var jumps: int = int(craft.get("regional_jump_sequence", 0))
	if region < 0 or jumps > 1:
		_fail("Regional Freighter entered the void or jumped twice.")
		return
	if regional_stage == 0:
		if jumps != 0 or region != int(gate["region"]):
			_fail("Unexpected transit before gate survey and command.")
			return
		if ECON.discovered(state, self_id, "gates", regional_gate) and craft.get("unit_order", {}).get("kind", "") == "position":
			regional_stage = 1
			session.call("request_unit_orders", [{"ids": [regional_ship], "order": {"kind": "regional_gate", "target": regional_gate}}], false)
	elif regional_stage == 1:
		if state.get("regional_gate_deadlines", {}).has(regional_gate) and craft.get("unit_order", {}).get("kind", "") == "regional_gate":
			regional_saw_charge = true
		if jumps == 1:
			if not regional_saw_charge or region != int(partner["region"]):
				_fail("Gateway charge or paired arrival did not replicate.")
				return
			if bool(craft.get("holding", false)):
				regional_arrival = craft["position"]
				regional_arrival_time = float(state["elapsed"])
				regional_stage = 2
				print("DEBUG: regional arrival role=", role, " elapsed=", regional_arrival_time)
	elif regional_stage == 2:
		if region != int(partner["region"]) or jumps != 1 or not bool(craft.get("holding", false)) or not (craft["position"] as Vector2).is_equal_approx(regional_arrival):
			_fail("Terminal gate order did not hold at the exit.")
			return
		if float(state["elapsed"]) >= regional_arrival_time + 25.0:
			regional_move_goal = regional_arrival.move_toward(map_data["regions"][region]["center"], 700.0)
			var anchor: int = ECON.patrol_node(state, ECON.military_graph(state), self_id, regional_move_goal)
			if anchor < 0:
				_fail("Post-transit local position anchor missing.")
				return
			regional_stage = 3
			session.call("request_unit_orders", [{"ids": [regional_ship], "order": {"kind": "position", "target": anchor, "point": regional_move_goal, "move_only": true}}], false)
			session.call("request_unit_orders", [{"ids": [regional_ship], "order": {"kind": "hold"}}], true)
	elif regional_stage == 3:
		if region != int(partner["region"]) or jumps != 1:
			_fail("Post-transit move left the destination region.")
			return
		if (craft["position"] as Vector2).distance_to(regional_move_goal) < regional_arrival.distance_to(regional_move_goal) - 100.0:
			regional_stage = 4
			print("PASS: regional gateway charge, transit, terminal hold and post-transit commands over ENet")
			session.call("send_chat", "regional travel verified")
			_finish_regional_network_check()
			return
	create_timer(0.1).timeout.connect(_check_regional_network)

func _finish_regional_network_check() -> void:
	if role != "host" or str(session.get("phase")) != "match":
		return
	var acknowledgments: Dictionary = {}
	for item in session.get("match_chat"):
		if item.get("message", "") == "regional travel verified":
			acknowledgments[int(item.get("sender", 0))] = true
	if acknowledgments.size() == expected_players:
		session.call("return_to_lobby")
	else:
		create_timer(0.1).timeout.connect(_finish_regional_network_check)

# Dedicated real ENet scenario: distinct project requests, authenticated guest
# selection, invalid IDs, and multiple detached worker/snapshot round trips.
func _individual_initial_project(peer: int, ordered: Array[int]) -> String:
	return ["fleet_standardization", "railgun_technology", "destroyer_doctrine"][ordered.find(peer)]

func _begin_individual_network_check() -> void:
	var state: Dictionary = session.get("economy")
	var ordered: Array[int] = RULES.ordered_peers(session.get("players"))
	if ordered.size() != expected_players or not ECON.individual_research_enabled(state) or state.has("shared_research"):
		_fail("Crown did not replicate exclusively individual research.")
		return
	if bool(session.get("threaded_authority_active")) != (role == "host"):
		_fail("Individual research scenario did not activate host worker.")
		return
	for peer in ordered:
		var own: Dictionary = ECON.research_state_for(state, peer)
		if own.get("proposals", {}).size() != ECON.COUNCIL_TECHNOLOGIES.size() or own.get("proposals", {}).get("fleet_standardization") != 50.0:
			_fail("Independent research catalog or RP cost did not replicate.")
			return
	var self_id: int = session.multiplayer.get_unique_id()
	var index: int = ECON.military_home(state, self_id)
	if role == "host":
		session.call_deferred("request_time_speed", 5)
	session.call_deferred("request_research_project", _individual_initial_project(self_id, ordered))
	session.call_deferred("request_operation", index, "attachment", "laboratory:2")
	create_timer(0.1).timeout.connect(_check_individual_network)

func _check_individual_network() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var ordered: Array[int] = RULES.ordered_peers(session.get("players"))
	if ordered.size() != expected_players:
		_fail("Lost a peer before completing the individual research checks.")
		return
	var self_id: int = session.multiplayer.get_unique_id()
	var index: int = ECON.military_home(state, self_id)
	var system: Dictionary = state["planets"][index]
	var lab: Dictionary = ECON.attachment_at_port(system, 2)
	if individual_expansion_stage < 2:
		if not lab.is_empty() or ECON.has_queued_job(system, "attachment", "laboratory"):
			_fail("Laboratory construction was accepted before expansion completed.")
			return
		if individual_expansion_stage == 0 and ECON.station_upgrade_available(system, "station_expansion", state):
			individual_expansion_stage = 1
			session.call("request_operation", index, "station_expansion")
		elif individual_expansion_stage == 1 and ECON.station_port_count(system) == 6 and ECON.construction_affordable(state, system, ECON.attachment_recipe("laboratory")):
			individual_expansion_stage = 2
			session.call("request_operation", index, "attachment", "laboratory:2")
	if not individual_started_project and ECON.attachment_live(lab):
		if not str(ECON.research_state_for(state, self_id).get("active", "")).is_empty():
			_fail("Research request was accepted before the Laboratory completed.")
			return
		individual_started_project = true
		session.call("request_research_project", _individual_initial_project(self_id, ordered))
		session.call("request_research_project", "invalid_project")
	if individual_stage == 3 and lab.is_empty() and not individual_yard_requested:
		individual_yard_requested = true
		session.call("request_operation", index, "yard_dismantle", "1:-1")
		session.call("request_operation", index, "yard", "port:1")
	if individual_yard_requested and not individual_yard_observed and _individual_yard_replaced(state, self_id):
		individual_yard_observed = true
	var host_project: String = str(ECON.research_state_for(state, 1).get("active", ""))
	if not str(state.get("shared_research", {}).get("active", "")).is_empty():
		_fail("Individual requests modified shared research.")
		return
	if role == "host":
		var guests: Array[int] = ordered.duplicate()
		guests.erase(1)
		if individual_stage == 0 and host_project == "fleet_standardization" and guests.all(func(peer: int) -> bool: return ECON.research_state_for(state, peer).get("active") == _individual_initial_project(peer, ordered)):
			individual_stage = 1
			session.call("request_research_project", "shield")
		elif individual_stage == 1 and host_project == "shield" and guests.all(func(peer: int) -> bool: return ECON.research_state_for(state, peer).get("active") == "crystal_incubation"):
			individual_stage = 2
			session.call("request_research_project", "harvester_standardization")
		elif individual_stage == 2 and host_project == "harvester_standardization" and guests.all(func(peer: int) -> bool: return ECON.research_state_for(state, peer).get("active") == "planetary_engineering"):
			individual_stage = 3
			session.call("request_operation", index, "attachment_dismantle", "2:%d" % int(lab["id"]))
		elif individual_stage == 3:
			if ordered.all(func(peer: int) -> bool: return _individual_yard_replaced(state, peer)):
				individual_stage = 4
				print("PASS: Laboratory construction, individual research, dismantling and shipyard replacement over ENet")
	else:
		var own_project: String = str(ECON.research_state_for(state, self_id).get("active", ""))
		if individual_stage == 0 and host_project == "shield" and own_project == _individual_initial_project(self_id, ordered):
			individual_stage = 1
			session.call("request_research_project", "crystal_incubation")
		elif individual_stage == 1 and host_project == "harvester_standardization" and own_project == "crystal_incubation":
			individual_stage = 2
			session.call("request_research_project", "planetary_engineering")
		elif individual_stage == 2 and own_project == "planetary_engineering":
			individual_stage = 3
			session.call("request_operation", index, "attachment_dismantle", "2:%d" % int(lab["id"]))
	if _check_expansion_network(state, ordered, index):
		return
	create_timer(0.1).timeout.connect(_check_individual_network)

func _check_expansion_network(state: Dictionary, ordered: Array[int], index: int) -> bool:
	var system: Dictionary = state["planets"][index]
	if individual_expansion_stage == 2:
		# Port six and the replacement shipyard can build in parallel. Keep
		# the receipt gated on observing both completed jobs on this peer.
		var replacement_accepted: bool = individual_yard_observed or (individual_yard_requested and not ECON.shipyard_port_job(system, 1).is_empty())
		if replacement_accepted and not individual_port_six_requested and ECON.attachment_port_available(system, 6) and ECON.construction_affordable(state, system, ECON.attachment_recipe("industry")):
			individual_port_six_requested = true
			session.call("request_operation", index, "attachment", "industry:6")
		if not individual_yard_observed:
			return false
		for peer in ordered:
			var other: Dictionary = state["planets"][ECON.military_home(state, peer)]
			var industry: Dictionary = ECON.attachment_at_port(other, 6)
			if ECON.station_port_count(other) != 6 or industry.get("kind", "") != "industry" or not ECON.attachment_live(industry):
				return false
		individual_expansion_stage = 3
		session.call("send_chat", "station expansion replicated")
	if role == "host" and individual_stage == 4 and individual_expansion_stage == 3:
		var verified: Dictionary = {}
		for item in session.get("match_chat"):
			if item.get("message", "") == "station expansion replicated":
				verified[int(item.get("sender", 0))] = true
		if ordered.all(func(peer: int) -> bool: return verified.has(peer)):
			print("PASS: Station Expansion and exact port-six construction replicated over ENet")
			session.call("return_to_lobby")
			return true
	return false

func _individual_yard_replaced(state: Dictionary, player: int) -> bool:
	var system: Dictionary = state["planets"][ECON.military_home(state, player)]
	var slot: int = ECON.shipyard_at_port(system, 1)
	return not ECON.has_research_facility(state, player) and slot >= 0 and system["yards"][slot].has("construction_id") and not ECON.shipyard_dismantle_refund(system["yards"][slot]).is_empty()

func _begin_threaded_network_check(state: Dictionary) -> void:
	var expected_active: bool = role == "host"
	if not bool(session.get("threaded_authority_requested")) or bool(session.get("threaded_authority_active")) != expected_active:
		_fail("Threaded authority request or host-only worker activation is incorrect.")
		return
	threaded_start_elapsed = float(state.get("elapsed", 0.0))
	print("DEBUG: threaded smoke role=", role, " active=", session.get("threaded_authority_active"), " elapsed=", threaded_start_elapsed)
	if role == "host":
		var ordered: Array[int] = RULES.ordered_peers(session.get("players"))
		if ordered.size() != expected_players:
			_fail("Threaded smoke roster size does not match the test.")
			return
		for i in range(1, ordered.size()):
			threaded_guest_ids.append(ordered[i])
		_check_threaded_host()
	else:
		var self_id: int = session.multiplayer.get_unique_id()
		threaded_guest_ids.append(self_id)
		for index in range(state["planets"].size()):
			if int(state["planets"][index]["owner"]) == self_id and bool(state["planets"][index]["home"]):
				home_index = index
				break
		if home_index < 0:
			_fail("Threaded guest has no home system.")
			return
		_check_threaded_client()

func _check_threaded_client() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var speed: int = int(state.get("time_speed", -1))
	var scout: Dictionary = _threaded_scout(state, threaded_guest_ids[0])
	if threaded_client_stage == 0 and float(state.get("elapsed", 0.0)) > threaded_start_elapsed and speed == 1:
		print("DEBUG: threaded guest requests replicated threshold update")
		session.call("request_thresholds", home_index, "Crystals", 7.0, 93.0)
		session.call("request_operation", home_index, "shipyard_build", "0:scout")
		threaded_client_stage = 1
	elif threaded_client_stage == 1 and _threaded_thresholds_match(state, threaded_guest_ids[0], 7.0, 93.0) and speed == 2 and not scout.is_empty():
		print("DEBUG: threaded guest observed threshold update and 2x snapshot")
		session.call("request_unit_orders", [{"ids": [scout["id"]], "order": {"kind": "explore"}}], false)
		threaded_client_stage = 2
	elif threaded_client_stage == 2 and ECON.autocast_enabled(scout, "explore") and bool(scout.get("unit_order", {}).get("exploration", false)):
		session.call("request_unit_orders", [{"ids": [scout["id"]], "order": {"kind": "hold"}}], false)
		threaded_client_stage = 3
	elif threaded_client_stage == 3 and bool(scout.get("holding", false)) and not ECON.autocast_enabled(scout, "explore"):
		session.call("request_unit_orders", [{"ids": [scout["id"]], "order": {"kind": "explore"}}], false)
		session.call("request_thresholds", home_index, "Crystals", 8.0, 92.0)
		threaded_client_stage = 4
	elif threaded_client_stage == 4 and _threaded_thresholds_match(state, threaded_guest_ids[0], 8.0, 92.0) and speed == 1 and ECON.autocast_enabled(scout, "explore") and not bool(scout.get("holding", false)):
		print("PASS: guest observed Explore, Hold interruption and explicit restart over ENet")
		session.call("request_thresholds", home_index, "Crystals", 9.0, 91.0)
		threaded_client_stage = 5
	create_timer(0.1).timeout.connect(_check_threaded_client)

func _check_threaded_host() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var speed: int = int(state.get("time_speed", -1))
	var guest_acknowledged: bool = false
	var expected_minimum: float = 7.0
	var expected_maximum: float = 93.0
	if threaded_host_stage == 1:
		expected_minimum = 8.0
		expected_maximum = 92.0
	elif threaded_host_stage == 2:
		expected_minimum = 9.0
		expected_maximum = 91.0
	guest_acknowledged = not threaded_guest_ids.is_empty()
	for guest_id in threaded_guest_ids:
		if not _threaded_thresholds_match(state, guest_id, expected_minimum, expected_maximum):
			guest_acknowledged = false
			break
	if threaded_host_stage == 0 and speed == 1 and guest_acknowledged:
		print("DEBUG: threaded host accepted guest command; requesting 2x")
		session.call("request_time_speed", 2)
		threaded_host_stage = 1
	elif threaded_host_stage == 1 and speed == 2 and guest_acknowledged:
		print("DEBUG: threaded host observed guest acknowledgment; requesting 1x")
		session.call("request_time_speed", 1)
		threaded_host_stage = 2
	elif threaded_host_stage == 2 and speed == 1 and guest_acknowledged:
		for guest_id in threaded_guest_ids:
			if not ECON.autocast_enabled(_threaded_scout(state, guest_id), "explore"):
				_fail("Authority lost the guest's restarted Explore order.")
				return
		print("PASS: threaded authority command and detached snapshot round trip over ENet")
		session.call("return_to_lobby")
		return
	create_timer(0.1).timeout.connect(_check_threaded_host)

func _threaded_scout(state: Dictionary, owner: int) -> Dictionary:
	for craft in state["ships"]:
		if int(craft["owner"]) == owner and craft["kind"] == "scout":
			return craft
	return {}

func _threaded_thresholds_match(state: Dictionary, guest_id: int, minimum: float, maximum: float) -> bool:
	for system in state.get("planets", []):
		if int(system.get("owner", 0)) != guest_id or not bool(system.get("home", false)):
			continue
		var thresholds: Dictionary = system["thresholds"]["Crystals"]
		return is_equal_approx(float(thresholds["min"]), minimum) and is_equal_approx(float(thresholds["max"]), maximum)
	return false

# On failure expose fixture state, not UI details, to separate transport stalls
# from a legitimate refusal to hand off while a receiver is damaged or threatened.
func _network_timeout() -> void:
	if session != null and str(session.get("phase")) == "match":
		var state: Dictionary = session.get("economy")
		if mode == "individual":
			var peers: Array[int] = RULES.ordered_peers(session.get("players"))
			var projects: Dictionary = {}
			var receipts: Array = []
			for peer in peers:
				projects[peer] = ECON.research_state_for(state, peer).get("active", "")
			for item in session.get("match_chat"):
				if item.get("message", "") == "station expansion replicated":
					receipts.append(item.get("sender"))
			print("DEBUG: individual stage=", individual_stage, " expansion=", individual_expansion_stage, " research_requested=", individual_started_project, " yard_replaced=", individual_yard_observed, " port_six_requested=", individual_port_six_requested, " projects=", projects, " receipts=", receipts)
		print("DEBUG: timeout role=", role, " mode=", mode, " players=", expected_players, " game_years=", state.get("elapsed"), " verified=", economy_verified, " stage=", speed_stage, " threaded_active=", session.get("threaded_authority_active"), " threaded_client_stage=", threaded_client_stage, " threaded_host_stage=", threaded_host_stage, " threaded_guest_ids=", threaded_guest_ids)
		var graph: Dictionary = ECON.military_graph(state)
		var threats: Dictionary = ECON._salvage_threats(state, graph)
		for node in range(state["planets"].size()):
			if not bool(state["planets"][node].get("home", false)):
				continue
			var owner: int = int(state["planets"][node]["owner"])
			var miner_id: int = 986000 + node
			var hauler_id: int = 987000 + node
			var miner: Dictionary = {}
			var hauler: Dictionary = {}
			for ship in state.get("ships", []):
				if int(ship["id"]) == miner_id:
					miner = ship
				elif int(ship["id"]) == hauler_id:
					hauler = ship
			if miner.is_empty() or hauler.is_empty():
				continue
			var transfer_key: String = "%d:%d:Metals" % [miner_id, hauler_id]
			print("DEBUG: handoff owner=", owner, " miner_cargo=", miner.get("cargo"), " hauler_cargo=", hauler.get("cargo"), " dist=", (miner["position"] as Vector2).distance_to(hauler["position"]), " safe=", ECON._salvage_safe(state, graph, owner, miner["position"], ECON.local_sector(graph, miner), threats), "/", ECON._salvage_safe(state, graph, owner, hauler["position"], ECON.local_sector(graph, hauler), threats), " trade=", ECON.autocast_enabled(hauler, "trade"), " engaged=", ECON._engaged(miner), "/", ECON._engaged(hauler), " transfer=", state.get("cargo_transfers", {}).get(transfer_key, {}), " stats=", miner.get("tons_dropped", 0.0), "/", hauler.get("tons_picked", 0.0))
	_fail("Network smoke test timed out.")

func _prepare_commands() -> void:
	var state: Dictionary = session.get("economy")
	var self_id: int = session.multiplayer.get_unique_id()
	for i in range((state["planets"] as Array).size()):
		if int(state["planets"][i]["owner"]) == self_id:
			home_index = i
			break
	if home_index < 0:
		_fail("No home system for player.")
		return
	if bool(state.get("fog_of_war", true)) or (state["map"]["fields"] as Array).is_empty():
		_fail("Expected fully visible map and at least one asteroid field.")
		return
	for i in range((state["planets"] as Array).size()):
		if not ECON.discovered(state, self_id, "planets", i):
			_fail("System hidden with fog disabled.")
			return
	for i in range((state["map"]["fields"] as Array).size()):
		if not ECON.discovered(state, self_id, "fields", i):
			_fail("Asteroid field hidden with fog disabled.")
			return

	if role == "host":
		session.call("request_time_speed", 0)

# Each real peer acknowledges the observed speed before the host advances.
# Reuse otherwise untouched local Crystals thresholds as test acknowledgments.
# While paused, cash plus all prepaid construction is conserved.
func _reserved_credits(state: Dictionary, player: int) -> float:
	var total: float = ECON.credit_balance(state, player)
	for system in state["planets"]:
		if int(system["owner"]) == player:
			for job in system["queue"]:
				total += float(job.get("credit_cost", 0.0))
	return total

func _check_time_controls(state: Dictionary) -> bool:
	if speed_stage >= TEST_SPEEDS.size():
		return true
	var expected: int = TEST_SPEEDS[speed_stage]
	var current: int = int(state.get("time_speed", -1))
	if current != expected:
		var speed_requester: bool = role == "host"
		if speed_requester and speed_stage > 0:
			var confirmed: int = 0
			for system in state["planets"]:
				if bool(system["home"]) and is_equal_approx(float(system["thresholds"]["Crystals"]["min"]), 12.0 + float(speed_stage - 1)):
					confirmed += 1
			if confirmed == expected_players:
				if speed_stage == 1:
					var locked_count: int = 0
					for craft in state["ships"]:
						if int(craft["id"]) >= 945000 and int(craft["id"]) < 945000 + expected_players and ECON.colony_morphing(craft) and craft.get("order_queue", []).is_empty() and craft.get("unit_order", {}).get("kind", "") == "colonize" and not bool(craft.get("farm_auto", true)) and not bool(craft.get("holding", false)) and int(craft["dest"]) == int(craft["at"]) and is_equal_approx(float(craft["unit_order"].get("orbit_phase", INF)), 0.37):
							locked_count += 1
					if locked_count != expected_players:
						_fail("Morphing Colony accepted a cancellation or queued order.")
						return false
				session.call("request_time_speed", expected)
		return false
	if speed_stage == 0:
		if paused_elapsed < 0.0:
			paused_elapsed = float(state["elapsed"])
			var paused_credits: Dictionary = {}
			for peer in state["galactic_credits"]:
				paused_credits[peer] = _reserved_credits(state, int(peer))
			set_meta("paused_credits", paused_credits)
			# Invalid host values and valid guest requests are rejected.
			if role == "host":
				session.call("request_time_speed", 3)
			else:
				session.call("request_time_speed", 5)
				session._rpc_time_speed.rpc_id(1, 5)
			return false
		if not is_equal_approx(float(state["elapsed"]), paused_elapsed):
			_fail("Clock advanced while paused.")
			return false
		for peer in state["galactic_credits"]:
			if not is_equal_approx(_reserved_credits(state, int(peer)), float(get_meta("paused_credits")[peer])):
				_fail("Treasury plus reservations changed while paused.")
				return false
		# A real peer can edit only its own depot; invalid and foreign edits must be ignored.
		if not bool(get_meta("depot_policy_sent", false)):
			set_meta("depot_policy_sent", true)
			session.call("request_depot_policy", 996000 + home_index, "Metals", 10.0 + home_index, 70.0, false, false)
			session.call("request_depot_policy", 996000 + home_index, "Metals", 90.0, 70.0, true, true)
			session.call("request_depot_policy", 996000 + (home_index + 1) % expected_players, "Crystals", 20.0, 40.0, true, true)
			return false
		var depot_count: int = 0
		for craft in state["ships"]:
			var fixture_index: int = int(craft["id"]) - 996000
			if fixture_index < 0 or fixture_index >= expected_players:
				continue
			var metals: Dictionary = ECON.depot_policy(craft, "Metals")
			var crystals: Dictionary = ECON.depot_policy(craft, "Crystals")
			if crystals != {"floor": 0.0, "ceiling": 100.0, "receive": false, "dispatch": false}:
				_fail("Foreign depot policy was accepted.")
				return false
			if metals == {"floor": 10.0 + fixture_index, "ceiling": 70.0, "receive": false, "dispatch": false}:
				depot_count += 1
		if depot_count != expected_players:
			return false
		# Queue and cancel a Habitation module on every peer while paused.
		var outpost_index: int = int(state["map"]["planetless"][home_index])
		var outpost: Dictionary = state["planets"][outpost_index]
		var habitation_price: float = ECON.attachment_recipe("habitation")["GC"]
		if not bool(get_meta("station_queue_sent", false)):
			set_meta("station_queue_sent", true)
			set_meta("station_credits_before", float(state["galactic_credits"][session.multiplayer.get_unique_id()]))
			set_meta("station_stock_before", outpost["stock"].duplicate())
			session.call("request_operation", outpost_index, "attachment", "habitation:1")
			return false
		if not bool(get_meta("station_cancel_sent", false)):
			for job in outpost["queue"]:
				if job["kind"] == "attachment" and job["target"] == "habitation":
					if not ECON.attachment_at_port(outpost, 1).is_empty() or int(job["station_slot"]) != 1 or int(job["size"]) != 0 or not job["cost"].is_empty() or float(job["work"]) != ECON._work("yard", 1) or float(job["progress"]) != 0.0:
						_fail("Station infrastructure queue did not replicate correctly.")
						return false
					if not is_equal_approx(float(job.get("credit_cost", 0.0)), habitation_price) or not is_equal_approx(float(state["galactic_credits"][session.multiplayer.get_unique_id()]), float(get_meta("station_credits_before")) - habitation_price):
						_fail("Construction GC reservation did not replicate.")
						return false
					set_meta("station_cancel_job", int(job["id"]))
					set_meta("station_cancel_sent", true)
					session.call("request_cancel", outpost_index, int(job["id"]))
					break
			return false
		if not outpost["queue"].is_empty():
			return false
		if not is_equal_approx(float(state["galactic_credits"][session.multiplayer.get_unique_id()]), float(get_meta("station_credits_before"))):
			_fail("Station construction cancellation did not refund reserved GC.")
			return false
		if outpost["stock"] != get_meta("station_stock_before"):
			_fail("GC-only construction changed material stocks.")
			return false
		for pile in state["salvage"].values():
			if int(pile.get("construction_job", -1)) == int(get_meta("station_cancel_job")):
				_fail("GC-only construction changed material stocks or spawned material salvage.")
				return false
		if not _check_paused_local_moves(state):
			return false
		var morph_id: int = 945000 + home_index
		session.call("request_unit_orders", [{"ids": [morph_id], "order": {"kind": "stop"}}], false)
		session.call("request_unit_orders", [{"ids": [morph_id], "order": {"kind": "stop"}}], true)
		session.call("request_unit_hold", [morph_id], false)
		session.call("request_autocast", [morph_id], "farm", true)
		# The retired salvage command and cross-owner unloading must be rejected.
		var other: int = 900000 + (home_index + 1) % expected_players
		session.call("request_salvage", [900000 + home_index, other], 910000 + home_index)
		session.call("request_unload_cargo", [other])
		session.call("request_salvage", [900000 + home_index], 910000 + home_index)
		session.call("request_salvage", [911000 + home_index], 910000 + home_index)
	if speed_stage < TEST_SPEEDS.size() - 1:
		session.call("request_thresholds", home_index, "Crystals", 12.0 + float(speed_stage), 25.0)
	speed_stage += 1
	return speed_stage >= TEST_SPEEDS.size()

func _local_move_point(graph: Dictionary, home: int) -> Vector2:
	return graph["points"][home] + Vector2.RIGHT * ECON.sector_limit(graph, home, Vector2.RIGHT) * 0.25

func _check_paused_local_moves(state: Dictionary) -> bool:
	var graph: Dictionary = ECON.military_graph(state)
	if not has_meta("local_move_sent"):
		set_meta("local_move_sent", true)
		var fighter: int = 915001 + home_index * 2
		var other_home: int = (home_index + 1) % expected_players
		var enemy: int = 915001 + other_home * 2
		var point: Vector2 = _local_move_point(graph, home_index)
		session.call("request_fighter_hold", [fighter])
		session.call("request_autocast", [fighter], "wander", false)
		session.call("request_local_position", [fighter], home_index, point, true)
		session.call("request_unit_orders", [{"ids": [fighter], "order": {"kind": "position", "target": home_index, "point": point, "move_only": true, "heading": Vector2.UP}}], false)
		session.call("request_local_position", [fighter, enemy], home_index, point, true)
		session.call("request_local_position", [fighter], home_index, graph["points"][other_home])
		session.call("request_unit_hold", [fighter, enemy], true)
		return false
	# Verify the active order on every replica before simulation can consume it.
	var ready: int = 0
	for craft in state["ships"]:
		var fixture: int = int(craft["id"]) - 915001
		if fixture < 0 or fixture >= 2 * expected_players or fixture % 2 != 0:
			continue
		var point: Vector2 = _local_move_point(graph, fixture / 2)
		if (craft.get("local_move_target", Vector2.INF) as Vector2).is_equal_approx(point) and craft.get("arrival_heading", Vector2.ZERO) == Vector2.UP and bool(craft.get("move_only", false)) and not bool(craft.get("holding", false)):
			ready += 1
	return ready == expected_players

func _send_commands() -> void:
	commands_sent = true
	var initial: Dictionary = session.get("economy")
	var field_node: int = initial["planets"].size()
	var own_fighters: Array[int] = []
	var own_miners: Array[int] = []
	var enemy_miner: int = -1
	var enemy_fighter: int = -1
	var self_id: int = session.multiplayer.get_unique_id()
	for craft in initial["ships"]:
		if craft["kind"] == "miner":
			if int(craft["owner"]) == self_id:
				own_miners.append(int(craft["id"]))
			else:
				enemy_miner = int(craft["id"])
		if craft["kind"] != "fighter" or int(craft["id"]) < 915000 or int(craft["id"]) >= 915000 + expected_players * 2:
			continue
		if int(craft["owner"]) == self_id:
			own_fighters.append(int(craft["id"]))
		else:
			enemy_fighter = int(craft["id"])
	var mining_field: int = -1
	for i in range(initial["map"]["fields"].size()):
		var field: Dictionary = initial["map"]["fields"][i]
		if i != 0 and not bool(field.get("antimatter", false)) and ECON.field_access_systems(initial["map"], field).has(home_index) and not field["chunks"].is_empty():
			mining_field = i
			break
	if mining_field < 0:
		var teams: Array[int] = ECON.planet_teams(initial)
		var team: int = ECON._combat_group(initial, self_id)
		for i in range(1, initial["map"]["fields"].size()):
			var field: Dictionary = initial["map"]["fields"][i]
			if bool(field.get("antimatter", false)) or field["chunks"].is_empty():
				continue
			for anchor in ECON.field_access_systems(initial["map"], field):
				if not ECON._mining_path(initial, teams, team, home_index, anchor, {}).is_empty():
					mining_field = i
					break
			if mining_field >= 0:
				break
	if mining_field < 0:
		_fail("No reachable regular mining field for command test.")
		return
	session.call("request_miner_assignment", [own_miners[0]], mining_field)
	var chunks: Array = initial["map"]["fields"][mining_field]["chunks"]
	var ore_index: int = chunks.find_custom(func(chunk: Dictionary) -> bool: return chunk["resource"] == "Metals" and float(chunk["remaining"]) > ECON.EPS)
	if ore_index < 0:
		_fail("No ore-bearing asteroid for mining command test.")
		return
	var ore: Dictionary = chunks[ore_index]
	session.call("request_unit_orders", [{"ids": [own_miners[0]], "order": {"kind": "mine", "target": mining_field, "chunk": int(ore["id"])}}], false)
	session.call("request_miner_assignment", [own_miners[0], enemy_miner], -1)
	session.call("request_miner_assignment", [own_miners[0]], 999999)
	session.call("request_fighter_move", [own_fighters[0]], field_node, true)
	var patrol_graph: Dictionary = ECON.military_graph(initial)
	var patrol_point: Vector2 = patrol_graph["points"][field_node] + Vector2.UP * ECON.sector_limit(patrol_graph, field_node, Vector2.UP) * 0.3
	session.call("request_unit_orders", [{"ids": [own_fighters[0]], "order": {"kind": "patrol", "target": field_node, "point": patrol_point}}], false)
	var next_patrol: Vector2 = patrol_graph["points"][field_node] + Vector2.RIGHT * ECON.sector_limit(patrol_graph, field_node, Vector2.RIGHT) * 0.3
	session.call("request_unit_orders", [{"ids": [own_fighters[0]], "order": {"kind": "patrol", "target": field_node, "point": next_patrol}}], true)
	session.call("request_unit_orders", [{"ids": [own_fighters[0]], "order": {"kind": "patrol", "target": field_node, "point": Vector2.INF}}], false)
	session.call("request_tactical_order", [own_fighters[0], enemy_fighter], "patrol", home_index)
	session.call("request_tactical_order", [own_fighters[0]], "patrol", -1)
	var attack_id: int = 920000 + home_index
	var service_id: int = 980000 + home_index
	session.call("request_unit_orders", [{"ids": [989000 + home_index], "order": {"kind": "follow", "target": 988000 + home_index, "guard": true}}], false)
	session.call("request_autocast", [service_id], "repair", false)
	session.call("request_autocast", [service_id], "mine", false)
	session.call("request_autocast", [service_id], "salvage", true)
	session.call("request_autocast", [service_id], "wander", false)
	session.call("request_repair_auto", [980000 + (home_index + 1) % expected_players], false)
	session.call("request_unit_orders", [{"ids": [service_id], "order": {"kind": "repair", "target": 990000 + home_index}}], false)
	session.call("request_unit_orders", [{"ids": [service_id], "order": {"kind": "deposit", "target": ECON.station_target_id(initial, home_index)}}], true)
	var victim_id: int = 920000 + (home_index + 1) % expected_players
	session.call("request_tactical_order", [attack_id], "attack", victim_id)
	session.call("request_unit_orders", [{"ids": [attack_id], "order": {"kind": "sector_entry", "target": home_index, "move_only": true}}], true)
	session.call("request_unit_orders", [{"ids": [attack_id, victim_id], "order": {"kind": "sector", "target": field_node}}], true)
	session.call("request_tactical_order", [attack_id], "attack", own_fighters[0])
	session.call("request_tactical_order", [attack_id, victim_id], "patrol", field_node)
	session.call("request_tactical_order", [attack_id], "invalid", home_index)
	session.call("request_fighter_move", [own_fighters[0]], -1)
	session.call("request_fighter_move", [own_fighters[0], enemy_fighter], home_index)
	session.call("request_fighter_hold", [own_fighters[0], enemy_fighter])
	var graph: Dictionary = ECON.military_graph(initial)
	hold_release_id = own_miners[1]
	session.call("request_unit_hold", [hold_release_id], false)
	session.call("request_thresholds", home_index, "Metals", 15.0, 65.0)
	# Invalid and unauthorized threshold requests must not win.
	session.call("request_thresholds", home_index, "Metals", 99.0, 101.0)
	session.call("request_thresholds", (home_index + 1) % expected_players, "Metals", 77.0, 88.0)
	session.call("request_operation", home_index, "economy", "Crystals") # retired; reject
	session.call("request_operation", home_index, "economy", "invalid")
	session.call("request_operation", home_index, "economy", "Plastics")
	session.call("request_thresholds", home_index, "Tech", 15.0, 65.0)
	session.call("request_operation", (home_index + 1) % expected_players, "economy", "Metals")
	session.call("request_operation", home_index, "pds", "999")
	session.call("request_operation", (home_index + 1) % expected_players, "pds", "1")
	session.call("request_operation", home_index, "pds") # retired; reject
	session.call("request_operation", home_index, "shipyard_build", "0:construction_ship") # retired; reject
	session.call("request_armada", own_fighters, false) # retired; reject
	var cannon_point: Vector2 = Vector2.INF
	for slot in range(24):
		var candidate: Vector2 = graph["points"][home_index] + Vector2.from_angle(TAU * float(slot) / 24.0) * 400.0
		if ECON.station_site_position_valid(initial, self_id, home_index, candidate):
			cannon_point = candidate
			break
	if not cannon_point.is_finite():
		_fail("No valid cannon position in fixture territory.")
		return
	var cannon_coordinates: String = "%.6f:%.6f" % [cannon_point.x, cannon_point.y]
	session.call("request_operation", home_index, "station_cannon", cannon_coordinates) # retired; reject
	session.call("request_operation", home_index, "station_cannon", cannon_coordinates) # duplicate
	session.call("request_operation", (home_index + 1) % expected_players, "station_cannon", cannon_coordinates) # foreign
	session.call("request_operation", home_index, "reinforced_plating")
	session.call("request_operation", home_index, "laser_matrix") # station queue full
	session.call("request_operation", home_index, "shipyard_build", "0:ship")
	session.call("request_operation", home_index, "shipyard_build", "0:fighter")
	session.call("request_operation", home_index, "shipyard_autobuild", "0:ship:1")
	session.call("request_operation", (home_index + 1) % expected_players, "shipyard_autobuild", "0:ship:0")
	session.call("request_shipyard_rally", home_index, 0, home_index, graph["points"][home_index], ECON.station_target_id(initial, home_index))
	session.call("request_shipyard_rally", (home_index + 1) % expected_players, 0, home_index, graph["points"][home_index])
	session.call("request_unit_orders", [{"ids": [976000 + home_index], "order": {"kind": "explore"}}], false)
	var colony_candidates: Array[int] = []
	for index in range(expected_players, initial["planets"].size()):
		if int(initial["planets"][index]["owner"]) == 0 and not ECON.has_station(initial["planets"][index]):
			colony_candidates.append(index)
	if colony_candidates.size() >= expected_players:
		var settle: int = colony_candidates[home_index]
		var colony_id: int = 944000 + home_index
		var move_point: Vector2 = graph["points"][home_index] + Vector2.RIGHT * minf(120.0, ECON.sector_limit(graph, home_index, Vector2.RIGHT) * 0.5)
		session.call("request_unit_orders", [{"ids": [colony_id], "order": {"kind": "position", "target": home_index, "point": move_point, "move_only": true}}], false)
		session.call("request_unit_orders", [{"ids": [colony_id], "order": {"kind": "colonize", "target": settle}}], true)
	session.call("request_autocast", [939000 + home_index], "farm", true)
	session.call("request_unit_orders", [{"ids": [939000 + home_index], "order": {"kind": "transform"}}], false)
	session.call("request_unit_orders", [{"ids": [943000 + home_index], "order": {"kind": "guard", "target": home_index, "point": graph["points"][home_index]}}], false)
	session.call("request_unit_orders", [{"ids": [946000 + home_index], "order": {"kind": "guard", "target": home_index, "point": graph["points"][home_index], "radius": 800.0}}], false)
	session.call("request_autocast", [942000 + home_index], "research", true)
	session.call("request_autocast", [942000 + (home_index + 1) % expected_players], "research", false)
	session.call("request_autocast", [942000 + home_index], "collect", true)
	session.call("request_autocast", [942000 + (home_index + 1) % expected_players], "collect", false)
	session.call("request_autocast", [939000 + home_index], "salvage", true)
	session.call("request_continuous", home_index, "colony_ship", true)
	session.call("request_continuous", home_index, "miner", true)
	session.call("request_maintain", home_index, "miner", 20)
	session.call("request_empire_target", "miner", 20)
	session.call("request_continuous", home_index, "production:Food", true)
	session.call("request_operation", home_index, "production", "Food")
	session.call("request_continuous", home_index, "yard_upgrade:0", true)
	session.call("request_mining_policy", 0, true, false, true)
	for index in range(session.get("economy")["map"]["fields"].size()):
		if bool(session.get("economy")["map"]["fields"][index].get("antimatter", false)):
			session.call("request_mining_policy", index, true, false, true)

# Station infrastructure is capped at STATION_QUEUE_LIMIT entries (v0.96.3) and
# shares one sequential lane. Checks record queued states once observed, so after
# plating and PDS have replicated to every peer they are cancelled (refunded) to
# make room for the shipyard pair.
func _send_station_commands(own: Dictionary) -> void:
	var now: int = Time.get_ticks_msec()
	if now < station_retry_msec:
		return
	station_retry_msec = now + 500
	var room: int = ECON.STATION_QUEUE_LIMIT - ECON.station_queue_count(own)
	var yard_levels: Array = own["queue"].filter(func(job: Dictionary) -> bool: return job["kind"] == "yard").map(func(job: Dictionary) -> int: return int(job["level"]))
	if cancelled_yard_id < 0 and not (yard_levels.has(2) and yard_levels.has(3)):
		if room >= 2:
			session.call("request_operation", home_index, "yard", "3") # invalid gap
			session.call("request_operation", home_index, "yard", "port:2")
			session.call("request_operation", home_index, "yard", "port:3")
			session.call("request_operation", home_index, "yard", "port:3") # duplicate
			return
		var blockers: Array = own["queue"].filter(func(job: Dictionary) -> bool: return job["kind"] in ["reinforced_plating", "laser_matrix"])
		if blockers.is_empty():
			return
		if station_blockers_seen_msec < 0:
			station_blockers_seen_msec = now
		elif now - station_blockers_seen_msec >= 1500:
			for job in blockers:
				session.call("request_cancel", home_index, int(job["id"]))
	elif yard_rebuilt:
		if not has_meta("retired_food_requested"):
			set_meta("retired_food_requested", true)
			session.call("request_continuous", home_index, "economy_building:Food", true) # obsolete; reject
			session.call("request_operation", home_index, "economy", "Food")
		if not has_meta("manual_yard_upgrade_requested") and ECON.shipyard_queue_count(own, 0) < ECON.SHIPYARD_QUEUE_LIMIT:
			set_meta("manual_yard_upgrade_requested", true)
			session.call("request_operation", home_index, "yard_upgrade", "0")

func _check_economy_sync() -> void:
	if economy_verified or str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var self_id: int = session.multiplayer.get_unique_id()
	var peers: Array[int] = RULES.ordered_peers(session.get("players"))
	if not has_meta("research_project_requested") and ECON.has_research_facility(state, self_id):
		set_meta("research_project_requested", true)
		session.call("request_research_project", _individual_initial_project(self_id, peers))
		session.call("request_research_project", "invalid_project")
	if peers.all(func(peer: int) -> bool:
		var research: Dictionary = ECON.research_state_for(state, peer)
		var project: String = _individual_initial_project(peer, peers)
		return research.get("active", "") == project or research.get("completed", []).has(project)):
		set_meta("research_projects_verified", true)
	var test_miner: Dictionary = {}
	var test_victim: Dictionary = {}
	var handoff_collectors: Dictionary = {}
	var handoff_haulers: Dictionary = {}
	for hull in state["ships"]:
		var hull_id: int = int(hull["id"])
		if hull_id >= 986000 and hull_id < 986100:
			handoff_collectors[int(hull["owner"])] = hull
		elif hull_id >= 987000 and hull_id < 987100:
			handoff_haulers[int(hull["owner"])] = hull
	# An actual transfer is the invariant, not a momentary pair of cargo
	# readings. The receiver can start hauling before a replica displays both
	# an empty miner and a completely full Freighter in one snapshot.
	# Cargo totals persist on hulls; the bounded event is extra direct evidence.
	for owner in handoff_collectors:
		if not handoff_haulers.has(owner):
			continue
		var miner: Dictionary = handoff_collectors[owner]
		var hauler: Dictionary = handoff_haulers[owner]
		var source_id: int = int(miner["id"])
		var target_id: int = int(hauler["id"])
		var transfer_key: String = "%d:%d:Metals" % [source_id, target_id]
		var transfer: Dictionary = state.get("cargo_transfers", {}).get(transfer_key, {})
		var matching_event: bool = not transfer.is_empty() and int(transfer.get("source", -1)) == source_id and int(transfer.get("target", -1)) == target_id and str(transfer.get("resource", "")) == "Metals" and float(transfer.get("amount", 0.0)) > ECON.EPS
		var lasting_stats: bool = float(miner.get("tons_dropped", 0.0)) >= ECON.MINER_CAPACITY - ECON.EPS and float(hauler.get("tons_picked", 0.0)) >= ECON.MINER_CAPACITY - ECON.EPS
		if matching_event or lasting_stats:
			var observed: Dictionary = observed_commands.get(owner, {})
			observed["miner_resource_handoff"] = true
			observed_commands[owner] = observed
	var fixture_peers: Array[int] = RULES.ordered_peers(session.get("players"))
	var all_handoffs_verified: bool = not fixture_peers.is_empty()
	for fixture_peer in fixture_peers:
		if not bool(observed_commands.get(fixture_peer, {}).get("miner_resource_handoff", false)):
			all_handoffs_verified = false
	if role == "host" and all_handoffs_verified and not bool(get_meta("fixture_wars_declared", false)):
		for i in range(fixture_peers.size()):
			for j in range(i + 1, fixture_peers.size()):
				assert(ECON.diplomacy_declare_war(state, fixture_peers[i], fixture_peers[j]))
		# Seed the damage-response window so the target can remain unarmed.
		for hull in state["ships"]:
			if int(hull["id"]) == 970000:
				hull["defend_until"] = float(state["elapsed"]) + 18.0
				break
		set_meta("fixture_wars_declared", true)
		session.call("_publish_economy")
	for hull in state["ships"]:
		if int(hull["id"]) == 975000 and int(hull["owner"]) in [0, ECON.PIRATE_OWNER] and bool(hull.get("rogue", false)) and float(hull["crew"]) == 20.0:
			set_meta("rogue_seen", true)
		if int(hull["id"]) == 970000:
			test_miner = hull
		elif int(hull["id"]) == 970001:
			test_victim = hull
	if not test_miner.is_empty() and not test_victim.is_empty():
		miner_weapon_verified = miner_weapon_verified or (int(test_miner.get("combat_target", -1)) == 970001 and int(test_miner.get("pursuit_target", -1)) == -1 and int(test_victim.get("stance_hit_source", -1)) == 970000 and not bool(test_miner.get("mining_active", false)))
	if home_index < 0 or not _check_time_controls(state):
		if role == "host" and int(Time.get_ticks_msec() / 5000) > int(get_meta("speed_debug", -1)):
			set_meta("speed_debug", int(Time.get_ticks_msec() / 5000))
			print("DEBUG: time stage=", speed_stage, " speed=", state.get("time_speed"), " elapsed=", state.get("elapsed"), " home=", home_index)
		create_timer(0.25).timeout.connect(_check_economy_sync)
		return
	var outpost_index: int = int(state["map"]["planetless"][home_index])
	var local_outpost: Dictionary = state["planets"][outpost_index]
	if not bool(get_meta("orbital_sent", false)) and int(local_outpost["owner"]) == self_id:
		set_meta("orbital_sent", true)
		var target_id: int = ECON.station_target_id(state, outpost_index)
		var graph: Dictionary = ECON.military_graph(state)
		var drop_point: Vector2 = graph["points"][outpost_index] + Vector2.LEFT * ECON.sector_limit(graph, outpost_index, Vector2.LEFT) * 0.8
		session.call("request_unit_orders", [{"ids": [930000 + home_index], "order": {"kind": "position", "target": outpost_index, "point": drop_point, "move_only": true}}], false)
		for dock_slot in range(2):
			session.call("request_unit_orders", [{"ids": [941000 + home_index * 2 + dock_slot], "order": {"kind": "deposit", "target": target_id}}], false)
		session.call("request_operation", outpost_index, "attachment", "habitation:1")
		session.call("request_operation", outpost_index, "attachment", "warehouse:2")
		session.call("request_operation", int(state["map"]["planetless"][(home_index + 1) % expected_players]), "attachment", "habitation:5")
	if not has_meta("outpost_followup_sent") and ECON.attachment_live(ECON.attachment_at_port(local_outpost, 2)):
		set_meta("outpost_followup_sent", true)
		session.call("request_operation", outpost_index, "attachment", "agriculture:3")
		session.call("request_operation", outpost_index, "attachment", "laboratory:4")
	var command_fixtures_ready: bool = state["ships"].any(func(craft: Dictionary) -> bool: return int(craft["id"]) == 915000 + home_index * 2 + 1)
	if not commands_sent and home_index >= 0 and command_fixtures_ready and ECON.discovered(state, self_id, "fields", 0):
		_send_commands()
		state = session.get("economy")
	if commands_sent:
		for craft in state["ships"]:
			if int(craft["id"]) != hold_release_id:
				continue
			if not hold_release_sent and bool(craft.get("holding", false)):
				hold_release_sent = true
				session.call("request_unit_hold", [hold_release_id], true)
			elif hold_release_sent and not stop_hold_sent and not bool(craft.get("holding", false)):
				hold_release_verified = true
				stop_hold_sent = true
				session.call("request_unit_hold", [hold_release_id], false)
			elif stop_hold_sent and not stop_sent and bool(craft.get("holding", false)):
				stop_sent = true
				session.call("request_unit_orders", [{"ids": [hold_release_id], "order": {"kind": "stop"}}], false)
			elif stop_sent and not stop_verified and not bool(craft.get("holding", false)):
				stop_verified = craft["route"].is_empty() and not craft.has("unit_order")
			if stop_verified and direct_test_stage == 0:
				direct_test_stage = 1
				session.call("request_unit_orders", [{"ids": [hold_release_id], "order": {"kind": "direct_control"}}], false)
			elif direct_test_stage == 1 and ECON.direct_control_active(craft):
				session.call("request_direct_input", hold_release_id, Vector3(0, 1, 0), craft["position"], false)
				if (craft.get("motion_velocity", Vector2.ZERO) as Vector2).length() > ECON.EPS and craft["unit_order"].get("controls") == Vector3(0, 1, 0):
					direct_test_stage = 2
					session.call("request_unit_orders", [{"ids": [hold_release_id], "order": {"kind": "stop"}}], false)
			elif direct_test_stage == 2 and not ECON.direct_control_active(craft):
				direct_verified = true
		var own: Dictionary = state["planets"][home_index]
		_send_station_commands(own)
		if not cancel_sent:
			for item in own["queue"]:
				if item["kind"] == "fighter":
					cancel_id = int(item["id"])
					cancel_sent = true
					session.call("request_cancel", home_index, cancel_id)
					break
		var own_yard_jobs: Dictionary = {}
		for job in own["queue"]:
			if job["kind"] == "yard":
				own_yard_jobs[int(job["level"])] = job
		if cancelled_yard_id < 0 and own_yard_jobs.has(2) and own_yard_jobs.has(3):
			cancelled_yard_id = int(own_yard_jobs[2]["id"])
			promoted_yard_id = int(own_yard_jobs[3]["id"])
			session.call("request_cancel", home_index, cancelled_yard_id)
		elif cancelled_yard_id >= 0 and not yard_rebuilt and own_yard_jobs.has(2) and not own_yard_jobs.has(3):
			if int(own_yard_jobs[2]["id"]) != promoted_yard_id or own_yard_jobs[2]["cost"] != ECON._cost("yard", 2) or int(own_yard_jobs[2].get("station_slot", 0)) != 3:
				_fail("Shipyard stack did not retain and reprice later construction.")
				return
			yard_rebuilt = true
			session.call("request_operation", home_index, "yard", "port:2")
		var verified: int = 0
		for system in state["planets"]:
			if not bool(system["home"]):
				continue
			var owner: int = int(system["owner"])
			var thresholds: Dictionary = system["thresholds"]["Metals"]
			var flags: Dictionary = system["continuous"]
			var policy: Dictionary = ECON.mining_policy(state, owner, 0)
			var no_generated_pulsars: bool = not state["map"]["fields"].any(func(field: Dictionary) -> bool: return bool(field.get("antimatter", false)))
			var ship_progress: bool = false
			var fighter_pending: bool = false
			var yard_pending: bool = false
			var repeat_colony: bool = false
			var repeat_miner: bool = false
			for job in system["queue"]:
				if job["kind"] == "ship" and float(job["progress"]) > 0.0:
					ship_progress = is_equal_approx(float(job.get("population_allocated", 0.0)), float(ECON.CREW_COSTS["ship"]) * float(job["progress"]) / float(job["work"]))
				elif job["kind"] == "fighter":
					fighter_pending = true
				elif job["kind"] == "yard_upgrade":
					yard_pending = true
				elif job["kind"] == "colony_ship" and bool(job.get("automatic", false)):
					repeat_colony = true
				elif job["kind"] == "miner" and bool(job.get("automatic", false)):
					repeat_miner = true
			for ship in state["ships"]:
				if not ship.has("hp") or float(ship["hp"]) <= 0.0 or float(ship["hp"]) > ECON.ship_max_hp(str(ship["kind"])):
					_fail("Replicated hull hit points are invalid.")
					return
				if int(ship["owner"]) == owner and ship.get("kind", "ship") == "ship" and int(ship["id"]) > expected_players * 6 and int(ship["id"]) < 900000:
					ship_progress = ship_progress or is_equal_approx(float(ship.get("crew", 0.0)), float(ECON.CREW_COSTS["ship"]))
			var field_node: int = (state["planets"] as Array).size()
			var buildings: Dictionary = system.get("buildings", {})
			var priced_slots: Dictionary = {}
			for job in system["queue"]:
				if job["kind"] == "yard":
					priced_slots[int(job["level"])] = job["cost"]
			var correct_upgrade_costs: bool = true
			for job in system["queue"]:
				for material in job["cost"]:
					if not is_equal_approx(float(job["allocated"][material]), float(job["cost"][material])):
						_fail("Replicated construction was not prepaid.")
						return
				if job["kind"] in ["production", "yard_upgrade"]:
					correct_upgrade_costs = correct_upgrade_costs and job["cost"] == ECON._cost(job["kind"], int(job["level"]))
			var pds_jobs: Array = system["queue"].filter(func(order: Dictionary) -> bool: return order["kind"] == "pds")
			var cannon_sites: Array = state["ships"].filter(func(craft: Dictionary) -> bool: return int(craft["owner"]) == int(owner) and craft["kind"] == "defense_cannon" and int(craft.get("station_builder", -1)) == state["planets"].find(system))
			var defense_ok: bool = pds_jobs.is_empty() and system.get("pds", {}).is_empty() and cannon_sites.is_empty()
			if defense_ok:
				defense_ok = not state["ships"].any(func(craft: Dictionary) -> bool: return int(craft["owner"]) == int(owner) and (craft["kind"] == "construction_ship" or ECON.armada_id(craft) > 0))
			# Commands complete at different times on different systems. Record
			# each replicated condition when observed, rather than requiring
			# every transient queue state to coexist in one snapshot.
			var ordered: int = 0
			var idle: int = 0
			var local_arrived: bool = false
			var patrol_verified: bool = false
			var attack_verified: bool = false
			var order_queue_verified: bool = false
			var rally_attack_move: bool = false
			var graph: Dictionary = ECON.military_graph(state)
			var owner_home: int = state["planets"].find(system)
			var owner_outpost: Dictionary = state["planets"][int(state["map"]["planetless"][owner_home])]
			var local_point: Vector2 = _local_move_point(graph, owner_home)
			var patrol_point: Vector2 = graph["points"][field_node] + Vector2.UP * ECON.sector_limit(graph, field_node, Vector2.UP) * 0.3
			var rally_point: Vector2 = graph["points"][owner_home] + Vector2.UP * ECON.sector_limit(graph, owner_home, Vector2.UP) * 0.65
			for craft in state["ships"]:
				if int(craft["owner"]) == owner and craft["kind"] == "fighter":
					if int(craft["id"]) == 950000 + owner_home:
						var launch: Dictionary = craft.get("launch_rally", {})
						if bool(craft.get("move_only", false)):
							_fail("Rallying fighter replicated a move-only order.")
							return
						rally_attack_move = launch.get("point", Vector2.INF) == rally_point or (launch.is_empty() and not bool(craft.get("holding", false)) and int(craft["at"]) == owner_home)
					var waypoints: Array = craft.get("patrol_waypoints", [])
					var next_patrol: Vector2 = graph["points"][field_node] + Vector2.RIGHT * ECON.sector_limit(graph, field_node, Vector2.RIGHT) * 0.3
					patrol_verified = patrol_verified or (int(craft.get("patrol_from", -1)) == owner_home and waypoints.size() == 2 and waypoints[0].get("point") == patrol_point and waypoints[1].get("point") == next_patrol and ECON.sector_contains(graph, owner_home, craft.get("patrol_start_point", Vector2.INF)))
					attack_verified = attack_verified or (int(craft["id"]) == 920000 + owner_home and int(craft.get("attack_order", -1)) == 920000 + (owner_home + 1) % expected_players)
					if int(craft["id"]) == 920000 + owner_home and int(craft.get("attack_order", -1)) >= 0:
						var queue: Array = craft.get("order_queue", [])
						order_queue_verified = queue.size() == 1 and queue[0].get("kind") == "sector_entry" and queue[0].get("target") == owner_home and queue[0].get("move_only", false)
					if int(craft["id"]) == 915001 + owner_home * 2:
						local_arrived = not craft.has("local_move_target") and (craft["position"] as Vector2).distance_to(local_point) <= 0.025 and absf((craft["heading"] as Vector2).angle_to(Vector2.UP)) <= 0.001
					if craft.get("patrol_to", -1) == field_node and craft.get("direct_order", false):
						ordered += 1
					elif int(craft["at"]) == owner_home and (craft["route"] as Array).is_empty():
						if craft.get("holding", false) or ECON._is_idle_ship(craft):
							idle += 1
			var assigned_miners: int = 0
			var drop_collected: bool = false
			var follow_verified: bool = false
			var dock_delivered: int = 0
			var retired_salvage_rejected: bool = false
			var removed_farm_rejected: bool = false
			var colony_order_verified: bool = false
			var science_verified: bool = false
			var guard_verified: bool = false
			var sweep_verified: bool = false
			var repair_toggled: bool = false
			var repaired: bool = false
			var deposited: bool = false
			var explore_verified: bool = false
			for craft in state["ships"]:
				if int(craft["id"]) == 976000 + owner_home:
					explore_verified = ECON.autocast_enabled(craft, "explore") and not ECON.autocast_enabled(craft, "wander") and bool(craft.get("unit_order", {}).get("exploration", false))
				if int(craft["owner"]) == owner and craft["kind"] == "miner" and int(craft.get("assigned_field", -1)) >= 0:
					assigned_miners += 1
				if int(craft["id"]) in [941000 + owner_home * 2, 941001 + owner_home * 2] and ECON._cargo_total(craft) <= ECON.EPS and float(craft.get("tons_dropped", 0.0)) >= 1.0 - ECON.EPS:
					dock_delivered += 1
				if int(craft["id"]) == 911000 + owner_home:
					retired_salvage_rejected = not craft.has("salvage_target") and is_zero_approx(float(craft.get("tons_picked", 0.0))) and ECON._cargo_total(craft) <= ECON.EPS
				if int(craft["id"]) == 943000 + owner_home:
					guard_verified = craft.get("unit_order", {}).get("kind", "") == "guard" and int(craft["unit_order"]["target"]) == owner_home and not craft["unit_order"].has("radius")
				if int(craft["id"]) == 946000 + owner_home:
					var sweep: Dictionary = craft.get("unit_order", {})
					sweep_verified = sweep.get("kind", "") == "guard" and sweep.get("radius", 0.0) == 800.0 and int(sweep.get("sweep_index", 0)) > 0
				if int(craft["id"]) == 942000 + owner_home:
					science_verified = ECON.autocast_enabled(craft, "collect") and not ECON.autocast_enabled(craft, "research") and bool(craft.get("holding", false)) and ECON._cargo_total(craft) <= ECON.EPS
				if int(craft["id"]) == 944000 + owner_home:
					var active: Dictionary = craft.get("unit_order", {})
					var pending: Array = craft.get("order_queue", [])
					colony_order_verified = active.get("kind", "") == "colonize" and bool(active.get("automatic", false)) or pending.any(func(order: Dictionary) -> bool: return order.get("kind", "") == "colonize")
				if int(craft["id"]) == 939000 + owner_home:
					removed_farm_rejected = not ECON.supports_autocast(craft, "farm") and not bool(craft.get("farm_auto", false)) and not ECON.supports_autocast(craft, "salvage") and not craft["cargo"].has("Food")
				if int(craft["id"]) == 930000 + owner_home:
					drop_collected = int(craft.get("resource_pickup_count", 0)) > 0 and ECON._cargo_total(craft) <= ECON.EPS
				if int(craft["id"]) == 989000 + owner_home:
					follow_verified = craft.get("unit_order", {}).get("kind", "") == "follow" and bool(craft["unit_order"].get("guard", false)) and int(craft["unit_order"]["target"]) == 988000 + owner_home and bool(craft.get("follow_arrived", false))
				if int(craft["id"]) == 980000 + owner_home:
					repair_toggled = not ECON.autocast_enabled(craft, "repair") and not ECON.autocast_enabled(craft, "mine") and not ECON.autocast_enabled(craft, "salvage") and not ECON.autocast_enabled(craft, "wander")
					deposited = float(craft["cargo"].get("Metals", 0.0)) <= ECON.EPS and float(craft.get("tons_dropped", 0.0)) >= 1.0 - ECON.EPS
				if int(craft["id"]) == 990000 + owner_home:
					repaired = float(craft["hp"]) >= ECON.FREIGHTER_HP - ECON.EPS
			var checks: Dictionary = {
				"retired_station_plating_rejected": not ECON._has_job(system, "reinforced_plating", "") and not bool(system["station"].get("reinforced_plating", false)),
				"retired_station_matrix_rejected": not ECON._has_job(system, "laser_matrix", "") and not bool(system["station"].get("laser_matrix", false)),
				"station_port_three": ECON.shipyard_at_port(system, 3) >= 0 or not ECON.shipyard_port_job(system, 3).is_empty(),
				"autobuild_rejected": not system["yards"][0].get("autobuild", []).has("ship"),
				"rally": int(system["yards"][0].get("rally", {}).get("entity", -1)) == ECON.station_target_id(state, owner_home) and (system["yards"][0].get("rally", {}).get("point", Vector2.INF) as Vector2).distance_to(ECON.station_position(state, owner_home, float(state["elapsed"]))) <= 20.0,
				"rally_attack_move": rally_attack_move,
				"explore_no_cooldown": explore_verified,
				"patrol": patrol_verified,
				"attack_target": attack_verified,
				"unit_order_queue": order_queue_verified,
				"retired_salvage_rejected": retired_salvage_rejected,
				"crowded_dock_delivery": dock_delivered == 2,
				"removed_colony_farm_rejected": removed_farm_rejected,
				"contextual_colony_queue": colony_order_verified,
				"science_collect_toggle": science_verified,
				"guard_order": guard_verified,
				"guard_sweep": sweep_verified,
				"resource_drop_pickup": drop_collected and not state.get("salvage", {}).has(940000 + owner_home),
				"miner_repair_toggle": repair_toggled,
				"miner_resource_handoff": bool(observed_commands.get(owner, {}).get("miner_resource_handoff", false)),
				"persistent_follow": follow_verified,
				"miner_repaired": repaired,
				"miner_deposited": deposited,
				"local_position": local_arrived,
				"miner_assignment": assigned_miners == 1,
				"no_policies": not state.has("policies") && not flags.has("production:Food"),
				"0": defense_ok,
				"1": correct_upgrade_costs,
				"2": priced_slots.get(2, {}) == ECON._cost("yard", 2),
				"3": priced_slots.get(3, {}) == ECON._cost("yard", 3),
				"warehouse": ECON.attachment_at_port(owner_outpost, 2).get("kind") == "warehouse",
				"5": not buildings.has("invalid") and not buildings.has("Plastics") and not system["thresholds"].has("Tech"),
				"6": not buildings.has("Crystals"),
				"7": ordered == 1,
				"8": idle >= 1,
				"9": is_equal_approx(float(thresholds["min"]), 15.0),
				"10": is_equal_approx(float(thresholds["max"]), 65.0),
				"11": not flags.get("economy_building:Food", false),
				"12": not flags.get("yard_upgrade:0", false),
				"13": not flags.get("colony_ship", false),
				"14": not flags.get("miner", false),
				"15": not repeat_colony,
				"16": not repeat_miner and int(system.get("maintain", {}).get("miner", 0)) == 0 and int(state.get("empire_targets", {}).get(owner, {}).get("miner", 0)) == 0,
				"agriculture": ECON.attachment_at_port(owner_outpost, 3).get("kind") == "agriculture",
				"18": yard_pending,
				"19": not fighter_pending,
				"20": ship_progress,
				"21": ECON.shipyard_count(system) == 3,
				"22": policy["enabled"],
				"no_generated_pulsars": no_generated_pulsars,
				"23": not policy["Metals"],
				"24": policy["Crystals"]
			}
			var observed: Dictionary = observed_commands.get(owner, {})
			for check in checks:
				if checks[check]:
					observed[check] = true
			observed_commands[owner] = observed
			if role == "host" and float(state["elapsed"]) >= next_diagnostic:
				var missing: Array = []
				for check in checks:
					if not observed.has(check):
						missing.append(check)
				print("DEBUG: owner=", owner, " missing checks=", missing, " population=", system["population"])
			if observed.size() == checks.size() and not fighter_pending and correct_upgrade_costs and ECON.shipyard_count(system) == 3:
				verified += 1
		if role == "host" and float(state["elapsed"]) >= next_diagnostic:
			next_diagnostic = float(state["elapsed"]) + 10.0
			print("DEBUG: economy elapsed=", state["elapsed"], " verified=", verified, "/", expected_players, " cancel=", cancel_sent, " stack=", yard_rebuilt, " ships=", state["ships"].size())
		var orbital_verified: bool = true
		for index in range(expected_players):
			var outpost: Dictionary = state["planets"][int(state["map"]["planetless"][index])]
			var habitation: Dictionary = ECON.attachment_at_port(outpost, 1)
			orbital_verified = orbital_verified and ECON.attachment_live(habitation) and habitation.get("kind") == "habitation" and ECON.attachment_port_available(outpost, 5) and ECON.has_station(outpost)
		var target_index: int = int(state["map"]["planetless"][expected_players])
		var target: Dictionary = state["planets"][target_index]
		var station_destroyed: bool = false
		for event in state.get("ship_destructions", []):
			if event["kind"] == "station" and int(event["ship"]) == ECON.station_target_id(state, target_index):
				station_destroyed = true
		var station_verified: bool = station_destroyed and int(target["owner"]) == 0 and not ECON.has_station(target)
		if cancel_sent and yard_rebuilt and hold_release_verified and stop_verified and direct_verified and verified == expected_players and orbital_verified and station_verified and miner_weapon_verified:
			var home: Dictionary = state["planets"][home_index]
			if ECON.next_shipyard_slot(home) != 4 or not ECON.attachment_port_available(home, 4) or ECON.attachment_port_available(home, 5):
				_fail("An unexpanded home must have exactly one free port after building three shipyards.")
				return
			for index in range((home["yards"] as Array).size()):
				if not ECON.shipyard_operational(home, index) and int(home["yards"][index]["job"]) >= 0:
					_fail("Understaffed shipyard is operating on replicated state.")
					return
			# Validate canonical replicated stocks and trade policies, not
			# transient slider/widget state or visual layout.
			for resource in ECON.RESOURCES:
				var stock: float = float(home["stock"][resource])
				var thresholds: Dictionary = home["thresholds"][resource]
				if not is_finite(stock) or stock < -ECON.EPS or not is_finite(float(thresholds["min"])) or not is_finite(float(thresholds["max"])) or float(thresholds["min"]) < 0.0 or float(thresholds["max"]) > 100.0:
					_fail("Invalid replicated inventory or trading thresholds.")
					return
			# Motion packets must remain finite, current and attached to live
			# hulls; interpolation/rendering implementation is deliberately free
			# to change without invalidating this authority/transport test.
			var hull_ids: Dictionary = {}
			for ship in state["ships"]:
				var id: int = int(ship["id"])
				hull_ids[id] = true
				if not ship.get("position") is Vector2 or not ship.get("navigation_target") is Vector2 or not ship.get("heading") is Vector2:
					_fail("Ship is missing replicated physical navigation state.")
					return
				if not (ship["position"] as Vector2).is_finite() or not (ship["heading"] as Vector2).is_finite() or not (ship["navigation_target"] as Vector2).is_finite():
					_fail("Ship has non-finite replicated navigation state.")
					return
			for id in session.get("motion_samples"):
				var sample: Dictionary = session.get("motion_samples")[id]
				if not hull_ids.has(int(id)) or int(sample["revision"]) <= int(session.get("motion_base_revision")):
					_fail("Stale or unknown ship motion sample survived reliable state.")
					return
				if not sample.get("position") is Vector2 or not sample.get("heading") is Vector2 or not (sample["position"] as Vector2).is_finite() or not (sample["heading"] as Vector2).is_finite():
					_fail("Replicated motion contains a non-finite pose.")
					return
			if role == "client" and int(session.get("diagnostic_motion_received")) < 2:
				_fail("Guest did not receive independent movement updates.")
				return
			if role == "client" and int(session.get("diagnostic_compact_received")) < 1:
				_fail("Guest did not receive a map-template-independent inventory update.")
				return
			if role == "client" and int(session.get("diagnostic_planet_compact_received")) < 1:
				_fail("Guest did not reconstruct compact planet state.")
				return
			for peer in session.get("players"):
				# The funded treasury can be spent down by construction at 5x; check the replicated tax source.
				if ECON.resident_tax_income(state, int(peer)) <= 0.0:
					_fail("Positive resident taxes did not replicate after resuming.")
					return
			var rogue_verified: bool = bool(get_meta("rogue_seen", false))
			if not rogue_verified or int(state.get("rogue_events", {}).get(1, {}).get("total", 0)) < 1:
				_fail("Rogue ownership or defection notice did not replicate.")
				return
			if not bool(get_meta("research_projects_verified", false)):
				create_timer(0.25).timeout.connect(_check_economy_sync)
				return
			if not _check_imperial_favor(state):
				create_timer(0.25).timeout.connect(_check_economy_sync)
				return
			var received: Dictionary = {}
			for item in session.get("match_chat"):
				if str(item["text"]).ends_with(": rate-limit duplicate"):
					_fail("Match chat rate limit failed.")
					return
				if str(item["text"]).ends_with(": match smoke message"):
					var sender: int = int(item["sender"])
					var name_text: String = str(session.get("players").get(sender, {}).get("name", ""))
					if str(item["text"]) == name_text + ": match smoke message":
						if str(item.get("sender_name", "")) != name_text or str(item.get("message", "")) != "match smoke message" or int(item.get("sender_color", -1)) != int(session.get("players")[sender]["color"]):
							_fail("Match chat sender identity or color failed.")
							return
						received[sender] = true
			if received.size() != expected_players:
				create_timer(0.25).timeout.connect(_check_economy_sync)
				return
			economy_verified = true
			# A normal game command is the completion acknowledgment. Return
			# only after each real peer has independently verified its replica.
			session.call("request_thresholds", home_index, "Crystals", 11.0, 22.0)
			if role == "client":
				create_timer(0.25).timeout.connect(_check_diplomacy_peer)
	if not economy_verified:
		create_timer(0.25).timeout.connect(_check_economy_sync)

func _check_imperial_favor(state: Dictionary) -> bool:
	var favor: Dictionary = state.get("imperial_favor", {})
	if state.get("getting_started", {}).size() != expected_players:
		_fail("Getting Started objective roster did not replicate.")
		return false
	if favor.size() != expected_players:
		_fail("Public Imperial favor roster did not replicate.")
		return false
	for peer in session.get("players"):
		if not favor.has(peer) or not is_finite(float(favor[peer])) or absf(float(favor[peer])) > 100.0:
			_fail("Public Imperial favor was absent or out of bounds.")
			return false
	if not state.get("objectives", {}).is_empty() or not state.get("objective_events", []).is_empty():
		_fail("Retired conquest objectives or awards appeared in the live match.")
		return false
	if not has_meta("retired_conquest_requested"):
		set_meta("retired_conquest_requested", true)
		session.call("request_conquest_reward", "shield_1", 0, "military")
		session.call("request_objective_refresh", "economic", "medium_shipyard")
		return false
	for craft in state.get("ships", []):
		if float(craft.get("shield_max", 0.0)) > 0.0:
			_fail("Shield technology appeared before global research.")
			return false
	return true

func _return_after_all_verified() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var confirmed: int = 0
	for system in state.get("planets", []):
		if not bool(system["home"]):
			continue
		var ack: Dictionary = system["thresholds"]["Crystals"]
		if is_equal_approx(float(ack["min"]), 11.0) and is_equal_approx(float(ack["max"]), 22.0):
			confirmed += 1
	if economy_verified and confirmed == expected_players:
		var pending: Dictionary = session.get("snapshot_pending")
		if pending.size() > expected_players - 1:
			_fail("More than one in-flight snapshot per guest.")
			return
		# Test-only reset of fixture wars so the independent relationship
		# lifecycle can be verified without waiting a century in real time.
		session.call("request_time_speed", 0)
		state["diplomacy"] = {}
		state["diplomacy_revision"] = int(state["diplomacy_revision"]) + 1
		for peer in session.multiplayer.get_peers():
			session.call("request_diplomacy", "alliance", int(peer))
		session.call("_publish_economy")
		diplomacy_stage = 1
		create_timer(0.25).timeout.connect(_check_diplomacy_host)
	else:
		create_timer(0.25).timeout.connect(_return_after_all_verified)

func _check_diplomacy_peer() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	if state.has("diplomacy"):
		var me: int = session.multiplayer.get_unique_id()
		var relation: String = ECON.diplomatic_relation(state, me, 1)
		if diplomacy_stage == 0 and int(state["diplomacy"].get(ECON._diplomacy_pair(me, 1), {}).get("alliance_offer", 0)) != 1:
			create_timer(0.25).timeout.connect(_check_diplomacy_peer)
			return
		# Other guests remain neutral despite their shared alliance partner.
		for other in state["teams"]:
			if int(other) not in [1, me] and ECON.diplomatic_relation(state, me, int(other)) != ECON.DIPLO_NEUTRAL:
				_fail("Diplomacy propagated across independent empire pairs.")
				return
		if diplomacy_stage == 0 and int(state["diplomacy"].get(ECON._diplomacy_pair(me, 1), {}).get("alliance_offer", 0)) == 1:
			session.call("request_diplomacy", "decline_alliance", 1)
			diplomacy_stage = 10
		elif diplomacy_stage == 10 and int(state["diplomacy"].get(ECON._diplomacy_pair(me, 1), {}).get("alliance_declined_by", 0)) == me:
			if relation != ECON.DIPLO_NEUTRAL:
				_fail("Declining cooperation changed diplomatic relation.")
				return
			session.call("request_diplomacy", "alliance", 1)
			diplomacy_stage = 1
		elif diplomacy_stage == 1 and relation == ECON.DIPLO_ALLIED:
			if not ECON.diplomacy_allows(state, me, 1, "vision") or not ECON.diplomacy_allows(state, me, 1, "repair"):
				_fail("Default alliance permissions missing from replica.")
				return
			if ECON.diplomacy_grants(state, me, 1, "trade"):
				_fail("Alliance enabled trade without consent.")
				return
			session.call("request_diplomacy", "trade", 1, true)
			diplomacy_stage = 13
		elif diplomacy_stage == 13 and ECON.diplomacy_allows(state, me, 1, "trade"):
			session.call("request_diplomacy", "vision", 1, false)
			diplomacy_stage = 2
		elif diplomacy_stage == 2 and relation == ECON.DIPLO_WAR:
			session.call("request_diplomacy", "hostile", 1, false)
			diplomacy_stage = 3
		elif diplomacy_stage == 3 and relation == ECON.DIPLO_WAR and int(state["diplomacy"].get(ECON._diplomacy_pair(me, 1), {}).get("peace_offer", 0)) == 1:
			if not state["diplomacy"][ECON._diplomacy_pair(me, 1)].get("peace_blocked_by", []).has(1):
				_fail("Always Decline preference missing from replica.")
				return
			session.call("request_diplomacy", "accept_peace", 1)
			diplomacy_stage = 11
		elif diplomacy_stage == 11 and relation == ECON.DIPLO_TRUCE:
			session.call("request_diplomacy", "hostile", 1, true)
			# Reliable requests share a channel; ack follows the denied war.
			session.call("request_thresholds", home_index, "Crystals", 12.0, 23.0)
			diplomacy_stage = 4
			create_timer(0.25).timeout.connect(_check_capital_victory_peer)
			return
	create_timer(0.25).timeout.connect(_check_diplomacy_peer)

func _check_diplomacy_host() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	var guests: PackedInt32Array = session.multiplayer.get_peers()
	if diplomacy_stage == 1:
		var all_ready: bool = true
		for peer in guests:
			var entry: Dictionary = state["diplomacy"].get(ECON._diplomacy_pair(1, peer), {})
			if int(entry.get("alliance_offer", 0)) == peer:
				session.call("request_diplomacy", "accept_alliance", peer)
			if not ECON.empires_allied(state, 1, peer):
				all_ready = false
				continue
			if not ECON.diplomacy_grants(state, 1, peer, "trade"):
				session.call("request_diplomacy", "trade", peer, true)
			if ECON.diplomacy_allows(state, 1, peer, "vision"):
				all_ready = false
		if all_ready:
			for peer in guests:
				if not ECON.diplomacy_allows(state, 1, peer, "repair") or not ECON.diplomacy_allows(state, 1, peer, "trade") or not ECON.diplomacy_allows(state, peer, 1, "vision"):
					_fail("Alliance permission change affected unrelated permissions.")
					return
				session.call("request_diplomacy", "hostile", peer, true)
			diplomacy_stage = 2
	elif diplomacy_stage == 2:
		var all_offered: bool = true
		for peer in guests:
			var entry: Dictionary = state["diplomacy"].get(ECON._diplomacy_pair(1, peer), {})
			if int(entry.get("peace_offer", 0)) != peer:
				all_offered = false
			elif not ECON.empires_hostile(state, 1, peer):
				_fail("Pending truce ended hostilities without acceptance.")
				return
		if all_offered:
			for peer in guests:
				session.call("request_diplomacy", "always_decline_peace", peer)
			diplomacy_stage = 12
	elif diplomacy_stage == 12:
		var all_blocked: bool = true
		for peer in guests:
			var entry: Dictionary = state["diplomacy"].get(ECON._diplomacy_pair(1, peer), {})
			if not entry.get("peace_blocked_by", []).has(1) or int(entry.get("peace_offer", 0)) != 0:
				all_blocked = false
		if all_blocked:
			for peer in guests:
				session.call("request_diplomacy", "peace", peer)
			diplomacy_stage = 3
	elif diplomacy_stage == 3:
		var acknowledged: int = 0
		for system in state["planets"]:
			if not guests.has(int(system["owner"])) or not bool(system["home"]):
				continue
			var ack: Dictionary = system["thresholds"]["Crystals"]
			if is_equal_approx(float(ack["min"]), 12.0) and is_equal_approx(float(ack["max"]), 23.0):
				acknowledged += 1
		if acknowledged == guests.size():
			for peer in guests:
				if ECON.diplomatic_relation(state, 1, peer) != ECON.DIPLO_TRUCE:
					_fail("Guest broke a truce through the diplomacy RPC.")
					return
			print("PASS: real-peer diplomacy offers, permissions, war and truce")
			# Terminal fixture runs after every gameplay/command check, on the
			# synchronous host only. Use the real combat damage resolver.
			var capital: int = int(state["map"]["imperial_system"])
			var target: int = ECON.station_target_id(state, capital)
			var station: Dictionary = state["planets"][capital]["station"]
			var frame = ECON.COMBAT_FRAME.new()
			frame.station_targets[target] = capital
			frame.health[target] = float(station["hp"]) + float(station.get("shield", 0.0))
			ECON._ship_hit(frame.damage, frame.killed_by, frame.health, target, {"owner": 1}, float(frame.health[target]) * 10.0)
			ECON._resolve_combat_damage(state, ECON.military_graph(state), frame, state["ships"])
			if not _capital_result_valid(state):
				_fail("Host failed Imperial capital victory.")
				return
			session.call("_publish_economy")
			create_timer(0.25).timeout.connect(_check_capital_victory_host)
			return
	create_timer(0.25).timeout.connect(_check_diplomacy_host)


func _capital_result_valid(state: Dictionary) -> bool:
	var result: Dictionary = state.get("match_result", {})
	return bool(state.get("imperial_collapsed", false)) and result.get("reason", "") == "imperial_capital" and int(result.get("winner", 0)) == 1 and int(state.get("time_speed", 1)) == 0

func _check_capital_victory_peer() -> void:
	if str(session.get("phase")) != "match":
		return
	var state: Dictionary = session.get("economy")
	if state.get("match_result", {}).is_empty():
		create_timer(0.25).timeout.connect(_check_capital_victory_peer)
		return
	if not _capital_result_valid(state):
		_fail("Guest received incorrect Imperial capital victory.")
		return
	# Chat remains available after match end; this is an explicit peer
	# acknowledgment of verified replicated state, not a fixed delay.
	session.call("send_chat", "capital victory verified")
	create_timer(1.0).timeout.connect(_check_capital_victory_peer)

func _check_capital_victory_host() -> void:
	if str(session.get("phase")) != "match":
		return
	var acknowledgments: Dictionary = {}
	for item in session.get("match_chat"):
		if item.get("message", "") == "capital victory verified":
			acknowledgments[int(item.get("sender", 0))] = true
	for peer in session.multiplayer.get_peers():
		if not acknowledgments.has(peer):
			create_timer(0.25).timeout.connect(_check_capital_victory_host)
			return
	print("PASS: real-peer Imperial capital victory and paused terminal state")
	session.call("return_to_lobby")

# Verify the authoritative lobby transition, then explicitly disconnect
# rather than relying on process teardown. No scene/widget names are assumed.
func _finish_guest_return() -> void:
	if str(session.get("phase")) != "lobby" or not (session.get("economy") as Dictionary).is_empty():
		create_timer(0.1).timeout.connect(_finish_guest_return)
		return
	if role != "client":
		_pass()
		return
	if not guest_return_scheduled:
		var ordered: Array[int] = RULES.ordered_peers(session.get("players"))
		var guest_order: int = ordered.find(session.multiplayer.get_unique_id()) - 1
		if guest_order < 0:
			_fail("Guest is missing from the returned lobby roster.")
			return
		guest_return_scheduled = true
		create_timer(float(guest_order) * 0.25).timeout.connect(_finish_guest_return)
		return
	if role == "client":
		session.call("leave_session")
	_pass()

# Do not close the host while guests are still receiving the lobby transition.
# Every guest must independently pass its own checks before exiting.
func _wait_for_guest_completion() -> void:
	if (session.get("players") as Dictionary).size() == 1 and session.multiplayer.get_peers().is_empty():
		_pass()
	else:
		create_timer(0.25).timeout.connect(_wait_for_guest_completion)

func _begin_trade_network_check() -> void:
	var self_id: int = session.multiplayer.get_unique_id()
	var owners: Array[int] = RULES.ordered_peers(session.get("players"))
	var trader_owner: int = owners[1]
	var target: int = 0
	const TRADE_TEST_BALANCE: float = 100000.0
	var state: Dictionary = session.get("economy")
	var freighter: Dictionary = {}
	for craft in state["ships"]:
		if craft["owner"] == trader_owner and craft["kind"] == "ship":
			freighter = craft
			break
	if freighter.is_empty() or int(state["planets"][target]["owner"]) != 1 or not bool(state.get("commanded_trade", false)):
		_fail("Trade fixture has no Freighter, host station, or route rules.")
		return
	var id: int = int(freighter["id"])
	if self_id == 1:
		state["fog_of_war"] = false
		session.call("request_diplomacy", "trade", trader_owner, true)
	elif self_id == trader_owner:
		session.call("request_diplomacy", "trade", 1, true)
	var sent: bool = false
	var phase_reached: String = ""
	var quote: Dictionary = {}
	var deadline: int = Time.get_ticks_msec() + (30000 if expected_players == 2 else 60000)
	while str(session.get("phase")) == "match":
		state = session.get("economy")
		if self_id == trader_owner and not sent and not bool(state.get("fog_of_war", true)) and ECON.diplomacy_allows(state, trader_owner, 1, "trade"):
			sent = true
			session.call("request_unit_orders", [{"ids": [id], "order": {"kind": "trade_route", "target": target}}])
		var craft: Dictionary = ECON.service_targets(state, id).get(id, {}).get("entity", {})
		var order: Dictionary = craft.get("unit_order", {})
		if order.get("kind", "") == "trade_route":
			if order.get("target") != target or order.get("partner") != 1 or int(order["owner_gc"]) != 4 * int(order["partner_gc"]):
				_fail("Wrong route or split replicated.")
				return
			quote = order
			var phase: String = str(order["phase"])
			if self_id == 1 and phase != phase_reached:
				phase_reached = phase
				var dock: int = target if phase == "outbound" else int(order["home"])
				craft["position"] = ECON.station_position(state, dock, state["elapsed"])
				if phase == "return":
					state["galactic_credits"][1] = TRADE_TEST_BALANCE
					state["galactic_credits"][trader_owner] = TRADE_TEST_BALANCE
		var rows: Dictionary = state.get("match_statistics", {})
		var earned: float = float(rows.get(trader_owner, {}).get("trade", 0.0))
		var received: float = float(rows.get(1, {}).get("trade", 0.0))
		if self_id == 1 and (earned > 0.0 or received > 0.0):
			if quote.is_empty() or earned != float(quote["owner_gc"]) or received != float(quote["partner_gc"]):
				_fail("Round-trip earnings did not match the assigned route.")
				return
			state["time_speed"] = 0
			session.call("_publish_economy")
			_wait_for_guest_completion()
			return
		if self_id != 1 and not quote.is_empty() and ECON.credit_balance(state, 1) >= TRADE_TEST_BALANCE and ECON.credit_balance(state, trader_owner) >= TRADE_TEST_BALANCE:
			var owner_delta: float = ECON.credit_balance(state, trader_owner) - TRADE_TEST_BALANCE
			var partner_delta: float = ECON.credit_balance(state, 1) - TRADE_TEST_BALANCE
			# Host statistics assert the exact split. Guests receive the same
			# credits plus the base income, taxes and wages of one substep.
			if absf(owner_delta - float(quote["owner_gc"])) < 5.0 and absf(partner_delta - float(quote["partner_gc"])) < 5.0 and owner_delta >= float(quote["owner_gc"]) and partner_delta >= float(quote["partner_gc"]):
				_pass()
				return
		if Time.get_ticks_msec() >= deadline:
			_fail("Trade did not settle on this peer (sent=%s, leg=%s, credits=%.2f/%.2f, shares=%s/%s)." % [sent, order.get("phase", ""), ECON.credit_balance(state, trader_owner), ECON.credit_balance(state, 1), quote.get("owner_gc", 0), quote.get("partner_gc", 0)])
			return
		await process_frame

func _pass() -> void:
	print("PASS: network %s %d players (%s)" % [role, expected_players, mode])
	quit(0)

func _fail(reason: String) -> void:
	if session != null:
		print("DEBUG: phase=", session.get("phase"), " roster=", session.get("players"), " loaded=", session.get("loaded"), " status=", session.get("status"), " started=", started, " saw_match=", saw_match)
	push_error("FAIL: %s (%s, %d players)" % [reason, role, expected_players])
	quit(1)

func _check_map_codec(state: Dictionary) -> bool:
	var template: Dictionary = (state["map"] as Dictionary).duplicate(true)
	var live: Dictionary = template.duplicate(true)
	var altered: bool = false
	for field in live["fields"]:
		if bool(field.get("antimatter", false)):
			continue
		var chunks: Array = (field["chunks"] as Array).filter(func(rock: Dictionary) -> bool: return rock["resource"] != "")
		if chunks.size() >= 2:
			field["chunks"].erase(chunks[0])
			chunks[1]["remaining"] = float(chunks[1]["remaining"]) * 0.5
			altered = true
			break
	if not altered:
		return false
	var wire_state: Dictionary = state.duplicate()
	wire_state["map"] = live
	var first: Dictionary = session.call("_encode_replica", wire_state, template, true)
	var next: Dictionary = session.call("_encode_replica", wire_state, template, false)
	if first.has("map") or next.has("map") or not first.has("_wire_map_template") or next.has("_wire_map_template"):
		return false
	var full_bytes: PackedByteArray = var_to_bytes(wire_state).compress(FileAccess.COMPRESSION_GZIP)
	var compact_bytes: PackedByteArray = var_to_bytes(next).compress(FileAccess.COMPRESSION_GZIP)
	if compact_bytes.size() >= full_bytes.size():
		return false
	var decoded_first: Dictionary = bytes_to_var(var_to_bytes(first))
	var decoded_next: Dictionary = bytes_to_var(compact_bytes.decompress_dynamic(16777216, FileAccess.COMPRESSION_GZIP))
	var restored: Dictionary = session.call("_restore_map_ore", decoded_first["_wire_map_template"], decoded_next["_wire_ore"])
	if restored != live or template != state["map"]:
		return false
	var same: Dictionary = session.call("_restore_map_ore", template, session.call("_encode_map_ore", template, template))
	if same != template:
		return false
	var invalid: Dictionary = session.call("_restore_map_ore", template, [])
	if not invalid.is_empty():
		return false
	var topology: Dictionary = live.duplicate(true)
	topology["seed"] = int(topology["seed"]) + 1
	wire_state["map"] = topology
	var fallback: Dictionary = session.call("_encode_replica", wire_state, template, false)
	return fallback.get("map") == topology and not fallback.has("_wire_ore")

func _check_planet_motion_codec(state: Dictionary) -> bool:
	var template: Array = session.call("_planet_template", state["planets"])
	var live: Array = (state["planets"] as Array).duplicate(true)
	live[0]["stock"]["Metals"] = float(live[0]["stock"]["Metals"]) + 123.456
	live[0]["population"] = float(live[0]["population"]) + 5.0
	var wire_state: Dictionary = state.duplicate()
	wire_state["planets"] = live
	wire_state["ai_waves"] = {1: {"members": [1, 2]}}
	wire_state["galactic_credits"] = (state["galactic_credits"] as Dictionary).duplicate()
	wire_state["galactic_credits"][1] = 9876.54321
	wire_state["ships"] = (state["ships"] as Array).duplicate(true)
	wire_state["ships"][0]["unpaid_since"] = 12.345
	wire_state["rogue_events"] = {1: {"epoch": 6, "total": 1, "count": 1, "kind": "fighter", "position": Vector2(500.0, 600.0), "elapsed": 60.0}}
	var wire: Dictionary = session.call("_encode_replica", wire_state, state["map"], false, template)
	if not wire.get("_wire_planets_compact", false) or wire.has("_wire_planet_template") or wire.has("ai_waves") or wire.has("next_ai") or wire.has("next_operation_id"):
		return false
	var decoded: Dictionary = bytes_to_var(var_to_bytes(wire))
	var restored: Array = session.call("_restore_planets", decoded["planets"], template)
	if decoded.get("galactic_credits") != wire_state["galactic_credits"] or decoded.get("ships") != wire_state["ships"] or decoded.get("rogue_events") != wire_state["rogue_events"]:
		return false
	if restored != live or wire_state["ai_waves"].is_empty() or wire["operations"] != state["operations"]:
		return false
	var first: Dictionary = session.call("_encode_replica", wire_state, state["map"], true, template)
	if first.get("_wire_planet_template") != template:
		return false
	var full_map_wire: Dictionary = session.call("_encode_replica", wire_state, state["map"], false)
	if var_to_bytes(wire).compress(FileAccess.COMPRESSION_GZIP).size() >= var_to_bytes(full_map_wire).compress(FileAccess.COMPRESSION_GZIP).size():
		return false
	live[0]["size_factor"] = float(live[0]["size_factor"]) + 0.5
	var fallback: Dictionary = session.call("_encode_replica", wire_state, state["map"], false, template)
	if fallback.has("_wire_planets_compact") or fallback["planets"] != live:
		return false
	var packet := PackedByteArray()
	packet.resize(20)
	var position := Vector2(54321.25, -123.125)
	packet.encode_s64(0, 123456789012)
	packet.encode_float(8, position.x)
	packet.encode_float(12, position.y)
	if packet.decode_s64(0) != 123456789012 or Vector2(packet.decode_float(8), packet.decode_float(12)) != position:
		return false
	for i in range(360):
		var heading: Vector2 = Vector2.from_angle(deg_to_rad(float(i)))
		packet.encode_half(16, heading.x)
		packet.encode_half(18, heading.y)
		var restored_heading := Vector2(packet.decode_half(16), packet.decode_half(18))
		if heading.distance_to(restored_heading) > 0.001:
			return false
	return true
