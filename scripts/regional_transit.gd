extends RefCounted
## Authority-only regional travel. Map endpoints are immutable; directed charge
## deadlines live in match state, never in the shared map template.
const TOPOLOGY = preload("res://scripts/regional_topology.gd")
const CAMPAIGN = preload("res://scripts/campaign_mission.gd")


# REG-1P charge kernel. Kept separate from legacy deadline settlement until
# the shared open-state migration; no second live charge state is installed.
const REACTOR_POWER: Dictionary = {
	"scout": 0.5, "fighter": 1.0, "miner": 1.0,
	"ship": 2.0, "construction_ship": 2.0, "science_ship": 2.0,
	"colony_ship": 3.0, "cruiser": 3.0, "destroyer": 5.0,
	"railgun_ship": 5.0,
}
const REACTOR_BASE_SECONDS: float = 60.0
const REACTOR_MIN_SECONDS: float = 3.0
const REACTOR_DECAY_GRACE: float = 0.5
const REACTOR_DECAY_SECONDS: float = 5.0

static func reactor_power(kind: String) -> float:
	return float(REACTOR_POWER.get(kind, 0.0))

static func reactor_charge_seconds(power: float) -> float:
	if power <= 0.0:
		return INF
	return maxf(REACTOR_MIN_SECONDS, REACTOR_BASE_SECONDS / sqrt(power))

## Return independent totals keyed by endpoint ID. The region check prevents
## contributions across the void even on unusually close regional layouts.
static func endpoint_reactor_totals(state: Dictionary) -> Dictionary:
	var map_data: Dictionary = state["map"]
	var gates: Array = map_data.get("gates", [])
	var by_region: Dictionary = {}
	var totals: Dictionary = {}
	for gate in gates:
		var region: int = int(gate["region"])
		if not by_region.has(region):
			by_region[region] = []
		by_region[region].append(gate)
	for ship in state["ships"]:
		if in_hyperspace(ship) or float(ship.get("hp", 0.0)) <= 0.0:
			continue
		var power: float = reactor_power(str(ship.get("kind", "")))
		if power <= 0.0:
			continue
		var point: Vector2 = ship["position"]
		var region: int = TOPOLOGY.region_at(map_data, point)
		for gate in by_region.get(region, []):
			if in_assembly(gate, point):
				var id: int = int(gate["id"])
				totals[id] = float(totals.get(id, 0.0)) + power
	return totals

## Mutate one endpoint's private charge record. A fresh no-power interval
## captures its remaining charge; a large timestep can cross the grace
## boundary without losing or double-counting time. Positive power cancels
## decay immediately. The caller owns shared opening and lifecycle resets.
static func advance_reactor_charge(charge: Dictionary, power: float, dt: float) -> float:
	var progress: float = clampf(float(charge.get("progress", 0.0)), 0.0, 1.0)
	if dt <= 0.0:
		return progress
	if power > 0.0:
		charge.erase("unpowered_seconds")
		charge.erase("decay_origin")
		progress = minf(1.0, progress + dt / reactor_charge_seconds(power))
	elif progress > 0.0:
		if not charge.has("decay_origin"):
			charge["decay_origin"] = progress
		var absent: float = float(charge.get("unpowered_seconds", 0.0)) + dt
		charge["unpowered_seconds"] = absent
		var fraction: float = clampf((absent - REACTOR_DECAY_GRACE) / REACTOR_DECAY_SECONDS, 0.0, 1.0)
		progress = float(charge["decay_origin"]) * (1.0 - fraction)
	if progress <= 0.0:
		charge.clear()
	else:
		charge["progress"] = progress
	return progress


const GATE_INACTIVITY_SECONDS: float = 10.0

## Shared open records are keyed by the smaller endpoint ID; charge records
## are keyed by each directed endpoint. Both dictionaries belong to the match.
static func gateway_pair_id(gate: Dictionary) -> int:
	return mini(int(gate["id"]), int(gate["destination"]))

static func gateway_is_open(state: Dictionary, gate: Dictionary) -> bool:
	var partner_id: int = int(gate["destination"])
	var partner: Dictionary = state["map"]["gates"][partner_id]
	var blocked: Dictionary = CAMPAIGN.blocked_gates(state)
	if blocked.has(int(gate["id"])) or blocked.has(partner_id) or bool(gate.get("offline", false)) or bool(partner.get("offline", false)):
		return false
	# Explicit reactor records are retained for campaign opt-in and focused
	# lifecycle fixtures. Ordinary matches use permanent connections.
	if bool(state.get("_regional_reactor_migration", false)) or (state.has("regional_open_pairs") and not bool(state.get("regional_always_open", false))):
		return state.get("regional_open_pairs", {}).has(gateway_pair_id(gate))
	return bool(state.get("regional_always_open", false))

static func gateway_charge_progress(state: Dictionary, gate: Dictionary) -> float:
	if gateway_is_open(state, gate):
		return 1.0
	return float(state.get("regional_reactor_charges", {}).get(int(gate["id"]), {}).get("progress", 0.0))

## Advance the shared lifecycle once per positive simulation step, using the
## same frozen census for both ends. The transit owner will supply counts of
## in-flight hulls keyed by pair; travelers sustain a connection without
## contributing reactor power. No mutation of immutable map data.
static func advance_gateway_lifecycle(state: Dictionary, dt: float, travelers_by_pair: Dictionary = {}) -> void:
	if dt <= 0.0:
		return
	var gates: Array = state["map"].get("gates", [])
	var charges: Dictionary = state.get("regional_reactor_charges", {})
	var open_pairs: Dictionary = state.get("regional_open_pairs", {})
	var blocked: Dictionary = CAMPAIGN.blocked_gates(state)
	var totals: Dictionary = endpoint_reactor_totals(state)
	for gate in gates:
		var id: int = int(gate["id"])
		var partner_id: int = int(gate["destination"])
		if id > partner_id:
			continue
		var partner: Dictionary = gates[partner_id]
		var in_flight: bool = int(travelers_by_pair.get(id, 0)) > 0
		var locked: bool = blocked.has(id) or blocked.has(partner_id) or bool(gate.get("offline", false)) or bool(partner.get("offline", false))
		if locked:
			charges.erase(id)
			charges.erase(partner_id)
			# Existing travelers finish, but the locked connection does not
			# admit new entrants; callers also check the campaign lock.
			if not in_flight:
				open_pairs.erase(id)
			continue
		var local_power: float = float(totals.get(id, 0.0))
		var remote_power: float = float(totals.get(partner_id, 0.0))
		if open_pairs.has(id):
			var inactive: float = 0.0 if local_power > 0.0 or remote_power > 0.0 or in_flight else float(open_pairs[id]) + dt
			if inactive >= GATE_INACTIVITY_SECONDS - 0.000001:
				open_pairs.erase(id)
				charges.erase(id)
				charges.erase(partner_id)
			else:
				open_pairs[id] = inactive
			continue
		var local: Dictionary = charges.get(id, {})
		var remote: Dictionary = charges.get(partner_id, {})
		var local_progress: float = advance_reactor_charge(local, local_power, dt)
		var remote_progress: float = advance_reactor_charge(remote, remote_power, dt)
		if local_progress >= 1.0 - 0.000001 or remote_progress >= 1.0 - 0.000001:
			open_pairs[id] = 0.0
			charges.erase(id)
			charges.erase(partner_id)
		else:
			if local.is_empty():
				charges.erase(id)
			else:
				charges[id] = local
			if remote.is_empty():
				charges.erase(partner_id)
			else:
				charges[partner_id] = remote
	state["regional_reactor_charges"] = charges
	state["regional_open_pairs"] = open_pairs


const HYPERSPACE_SPEED_MULTIPLIER: float = 10.0
# Center tolerance covers float32 world-coordinate rounding, not the
# much larger reactor assembly area.
const GATE_ENTRY_EPS: float = 0.05

static func in_hyperspace(ship: Dictionary) -> bool:
	return ship.has("regional_hyperspace")

static func hyperspace_traveler_counts(state: Dictionary) -> Dictionary:
	var counts: Dictionary = {}
	for ship in state["ships"]:
		if not in_hyperspace(ship):
			continue
		var pair: int = int(ship["regional_hyperspace"]["pair"])
		counts[pair] = int(counts.get(pair, 0)) + 1
	return counts

## The movement owner supplies the common, unmodified conventional speed
## ceiling. Entry is only permitted for an authority-issued transit intent.
static func enter_hyperspace(state: Dictionary, ship: Dictionary, gate_id: int, conventional_speed: float) -> bool:
	var map_data: Dictionary = state["map"]
	var gates: Array = map_data.get("gates", [])
	if gate_id < 0 or gate_id >= gates.size() or in_hyperspace(ship) or conventional_speed <= 0.0:
		return false
	if not is_finite(conventional_speed) or float(ship.get("hp", 0.0)) <= 0.0 or reactor_power(str(ship.get("kind", ""))) <= 0.0:
		return false
	if int(ship.get("_regional_gate_intent", -1)) != gate_id:
		return false
	var gate: Dictionary = gates[gate_id]
	var partner_id: int = int(gate["destination"])
	var partner: Dictionary = gates[partner_id]
	var blocked: Dictionary = CAMPAIGN.blocked_gates(state)
	if not gateway_is_open(state, gate) or blocked.has(gate_id) or blocked.has(partner_id) or bool(gate.get("offline", false)) or bool(partner.get("offline", false)):
		return false
	var entry: Vector2 = gate["position"]
	var exit: Vector2 = partner["position"]
	if TOPOLOGY.region_at(map_data, ship["position"]) != int(gate["region"]) or (ship["position"] as Vector2).distance_to(entry) > GATE_ENTRY_EPS:
		return false
	var length: float = entry.distance_to(exit)
	if length <= GATE_ENTRY_EPS:
		return false
	var speed: float = conventional_speed * HYPERSPACE_SPEED_MULTIPLIER
	ship["regional_hyperspace"] = {"source": gate_id, "destination": partner_id, "pair": gateway_pair_id(gate), "distance": 0.0, "length": length, "speed": speed}
	ship.erase("_regional_gate_intent")
	ship["position"] = entry
	ship["navigation_target"] = exit
	ship["heading"] = entry.direction_to(exit)
	ship["motion_velocity"] = entry.direction_to(exit) * speed
	ship["motion_angular_velocity"] = 0.0
	ship["motion_thrust"] = Vector2.ZERO
	ship["motion_turn_thrust"] = 0.0
	ship["cruise_time"] = 0.0
	return true

## Only the transit owner advances these ships. Distance, not the rounded
## Vector2 pose, is the authoritative progress accumulator.
## Return true exactly once, on arrival. Ignore subsequent gateway locks.
static func advance_hyperspace(map_data: Dictionary, ship: Dictionary, dt: float) -> bool:
	if not in_hyperspace(ship) or dt <= 0.0:
		return false
	var transit: Dictionary = ship["regional_hyperspace"]
	var source: Dictionary = map_data["gates"][int(transit["source"])]
	var destination: Dictionary = map_data["gates"][int(transit["destination"])]
	var start: Vector2 = source["position"]
	var finish: Vector2 = destination["position"]
	var length: float = float(transit["length"])
	var distance: float = minf(length, float(transit["distance"]) + float(transit["speed"]) * dt)
	transit["distance"] = distance
	ship["position"] = start.lerp(finish, distance / length)
	if distance < length:
		return false
	ship.erase("regional_hyperspace")
	_arrive(map_data, ship, destination, finish)
	return true


## Public activity contains no owner, hull ID, cargo or other entity metadata.
static func public_gateway_activity(state: Dictionary) -> Dictionary:
	var activity: Dictionary = {}
	for gate in state["map"].get("gates", []):
		var id: int = int(gate["id"])
		var progress: float = gateway_charge_progress(state, gate)
		if progress > 0.0 and (not bool(state.get("regional_always_open", false)) or state.get("regional_public_gates", {}).has(id)):
			activity[id] = {"progress": progress, "open": gateway_is_open(state, gate)}
	return activity

static func public_hyperspace_trails(state: Dictionary) -> Array:
	var trails: Array = []
	for ship in state.get("ships", []):
		if not in_hyperspace(ship):
			continue
		var transit: Dictionary = ship["regional_hyperspace"]
		var gates: Array = state["map"]["gates"]
		var origin: Vector2 = gates[int(transit["source"])]["position"]
		var destination: Vector2 = gates[int(transit["destination"])]["position"]
		var fraction: float = clampf(float(transit["distance"]) / float(transit["length"]), 0.0, 1.0)
		trails.append({"point": origin.lerp(destination, fraction), "tail": origin.lerp(destination, maxf(0.0, fraction - 0.035))})
	return trails

static func reveal_active_gateways(state: Dictionary) -> void:
	var revealed: Dictionary = state.get("regional_public_gates", {})
	var gates: Array = state["map"].get("gates", [])
	for id in public_gateway_activity(state):
		revealed[id] = true
		revealed[int(gates[id]["destination"])] = true
	state["regional_public_gates"] = revealed

static func next_gate(map_data: Dictionary, origin: Vector2, goal: Vector2, allowed: Variant = null) -> int:
	var from_region: int = TOPOLOGY.region_at(map_data, origin)
	var to_region: int = TOPOLOGY.region_at(map_data, goal)
	var route: Array[int] = TOPOLOGY.gate_route(map_data, from_region, to_region, allowed)
	return -1 if route.is_empty() else route[0]

## Distance-equivalent strategic cost along the same deterministic gate route
## used by transit. Charge contributes nominal-speed distance; void distance
## does not. This is an estimate, not a prediction of congestion or combat.
static func travel_cost(map_data: Dictionary, origin: Vector2, goal: Vector2, speed: float, allowed: Variant = null) -> float:
	if not map_data.has("regions"):
		return origin.distance_to(goal)
	var start: int = TOPOLOGY.region_at(map_data, origin)
	var finish: int = TOPOLOGY.region_at(map_data, goal)
	return travel_cost_in_regions(map_data, origin, goal, speed, start, finish, allowed)

## Use already resolved region IDs when the caller must decide whether to
## obtain permission-filtered gates. Same-region travel never needs them.
static func travel_cost_in_regions(map_data: Dictionary, origin: Vector2, goal: Vector2, speed: float, start: int, finish: int, allowed: Variant = null) -> float:
	if start < 0 or finish < 0:
		return INF
	if start == finish:
		return origin.distance_to(goal)
	var route: Array[int] = TOPOLOGY.gate_route(map_data, start, finish, allowed)
	if route.is_empty():
		return INF
	var cost: float = 0.0
	var cursor: Vector2 = origin
	for id in route:
		var gate: Dictionary = map_data["gates"][id]
		var exit: Dictionary = map_data["gates"][int(gate["destination"])]
		cost += cursor.distance_to(gate["position"]) + maxf(0.0, speed) * TOPOLOGY.CHARGE_SECONDS
		cursor = (exit["position"] as Vector2).move_toward(map_data["regions"][int(exit["region"])]["center"], TOPOLOGY.ASSEMBLY_RADIUS * 2.0)
	return cost + cursor.distance_to(goal)

## A convex regional disk contains the entire segment if both ends are inside.
## Clip to the source disk, never to a different region across the void.
static func clip_motion(map_data: Dictionary, origin: Vector2, candidate: Vector2) -> Vector2:
	if not map_data.has("regions"):
		return candidate
	var region_id: int = TOPOLOGY.region_at(map_data, origin)
	if region_id < 0:
		return origin
	var region: Dictionary = map_data["regions"][region_id]
	var center: Vector2 = region["center"]
	var radius: float = float(region["radius"])
	if candidate.distance_squared_to(center) <= radius * radius:
		return candidate
	var delta: Vector2 = candidate - origin
	var relative: Vector2 = origin - center
	var a: float = delta.length_squared()
	if a <= 0.0:
		return origin
	var b: float = relative.dot(delta)
	var c: float = relative.length_squared() - radius * radius
	var fraction: float = clampf((-b + sqrt(maxf(0.0, b * b - a * c))) / a, 0.0, 1.0)
	# A small inward margin avoids rounding a Vector2 outside its disk.
	return origin.lerp(candidate, maxf(0.0, fraction - 0.5 / sqrt(a)))

static func in_assembly(gate: Dictionary, position: Vector2) -> bool:
	return position.distance_squared_to(gate["position"]) <= TOPOLOGY.ASSEMBLY_RADIUS * TOPOLOGY.ASSEMBLY_RADIUS

## Each eligible hull opts in during its actual travel work, once per tick.
## Clearing intents before each step makes cancellation, death and interruption
## remove eligibility without retaining stale ship references between ticks.
static func begin_step(state: Dictionary) -> void:
	for ship in state["ships"]:
		ship.erase("_regional_gate_intent")


## Integrated authority path for migration fixtures. Settle existing travelers
## after conventional movement; new entrants start at zero distance this step.
## Return pre-transit samples so salvage never sweeps across hyperspace.
static func settle_reactor_transit(state: Dictionary, dt: float, conventional_speed: float) -> Dictionary:
	var samples: Dictionary = {}
	if dt <= 0.0:
		return samples
	var map_data: Dictionary = state["map"]
	if not bool(state.get("regional_always_open", false)):
		advance_gateway_lifecycle(state, dt, hyperspace_traveler_counts(state))
		reveal_active_gateways(state)
	else:
		state.erase("regional_gate_deadlines")
		state.erase("regional_open_pairs")
		state.erase("regional_reactor_charges")
	for ship in state["ships"]:
		if in_hyperspace(ship):
			advance_hyperspace(map_data, ship, dt)
			# No conventional approach segment on an arrival step.
			samples[ship["id"]] = ship["position"]
			ship.erase("_regional_gate_intent")
			continue
		var gate_id: int = int(ship.get("_regional_gate_intent", -1))
		if gate_id >= 0 and enter_hyperspace(state, ship, gate_id, conventional_speed):
			samples[ship["id"]] = ship["position"]
			var revealed: Dictionary = state.get("regional_public_gates", {})
			revealed[gate_id] = true
			revealed[int(map_data["gates"][gate_id]["destination"])] = true
			state["regional_public_gates"] = revealed
		ship.erase("_regional_gate_intent")
	return samples

static func settle(state: Dictionary) -> Dictionary:
	var map_data: Dictionary = state["map"]
	var gates: Array = map_data.get("gates", [])
	var blocked: Dictionary = CAMPAIGN.blocked_gates(state)
	var deadlines: Dictionary = state.get("regional_gate_deadlines", {})
	var now: float = float(state["elapsed"])
	var waiting: Dictionary = {}
	var pre_jump_positions: Dictionary = {}
	for ship in state["ships"]:
		var gate_id: int = int(ship.get("_regional_gate_intent", -1))
		ship.erase("_regional_gate_intent")
		if gate_id < 0 or gate_id >= gates.size() or float(ship.get("hp", 0.0)) <= 0.0:
			continue
		var gate: Dictionary = gates[gate_id]
		if bool(gate.get("offline", false)) or blocked.has(gate_id) or TOPOLOGY.region_at(map_data, ship["position"]) != int(gate["region"]) or not in_assembly(gate, ship["position"]):
			continue
		if not waiting.has(gate_id):
			waiting[gate_id] = []
		waiting[gate_id].append(ship)
	# Resolve only the frozen pre-jump groups. Opposite directions are
	# independent; a just-arrived hull cannot chain-jump in this same tick.
	for gate_id in range(gates.size()):
		if not waiting.has(gate_id):
			deadlines.erase(gate_id)
			continue
		if not deadlines.has(gate_id):
			deadlines[gate_id] = now + TOPOLOGY.CHARGE_SECONDS
		if now < float(deadlines[gate_id]):
			continue
		var source: Dictionary = gates[gate_id]
		var destination: Dictionary = gates[int(source["destination"])]
		var group: Array = waiting[gate_id]
		group.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["id"]) < int(b["id"]))
		for ship in group:
			pre_jump_positions[ship["id"]] = ship["position"]
			_jump(map_data, ship, source, destination)
		deadlines.erase(gate_id)
	state["regional_gate_deadlines"] = deadlines
	return pre_jump_positions

static func _jump(map_data: Dictionary, ship: Dictionary, source: Dictionary, destination: Dictionary) -> void:
	var region: Dictionary = map_data["regions"][int(destination["region"])]
	var center: Vector2 = region["center"]
	var exit: Vector2 = destination["position"]
	var entry: Vector2 = source["position"]
	# Preserve relative assembly offsets, translated inward away from the
	# return pad. Small ID-based offsets break exact overlaps deterministically.
	var offset: Vector2 = (ship["position"] as Vector2) - entry
	var spread: Vector2 = Vector2.from_angle(float(ship["id"]) * 2.399963) * 12.0
	var arrival: Vector2 = exit.move_toward(center, TOPOLOGY.ASSEMBLY_RADIUS * 2.0) + offset + spread
	arrival = center + (arrival - center).limit_length(maxf(0.0, float(region["radius"]) - 1.0))
	_arrive(map_data, ship, destination, arrival)

static func _arrive(map_data: Dictionary, ship: Dictionary, destination: Dictionary, arrival: Vector2) -> void:
	var region: Dictionary = map_data["regions"][int(destination["region"])]
	var nearest: int = -1
	var distance: float = INF
	for system in region["systems"]:
		var candidate: float = arrival.distance_squared_to(map_data["points"][system])
		if candidate < distance:
			distance = candidate
			nearest = int(system)
	ship["position"] = arrival
	ship["at"] = nearest
	ship["leg"] = 0.0
	ship["navigation_target"] = arrival
	ship["motion_velocity"] = Vector2.ZERO
	ship["motion_angular_velocity"] = 0.0
	ship["motion_thrust"] = Vector2.ZERO
	ship["motion_turn_thrust"] = 0.0
	ship["cruise_time"] = 0.0
	ship["regional_jump_sequence"] = int(ship.get("regional_jump_sequence", 0)) + 1
