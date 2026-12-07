extends RefCounted
## Authority-only regional travel. Map endpoints are immutable; directed charge
## deadlines live in match state, never in the shared map template.
const TOPOLOGY = preload("res://scripts/regional_topology.gd")
const CAMPAIGN = preload("res://scripts/campaign_mission.gd")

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
