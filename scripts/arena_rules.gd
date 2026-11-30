extends RefCounted
## Authoritative standalone contest, no scene, audio, RPC or RTS dependencies.
const LOBBY = preload("res://scripts/lobby_rules.gd")
const FACILITY = preload("res://scripts/arena_facility.gd")
const START_HALF: float = 480.0 # Octagon apothem (center to face).
const WALL_COUNT: int = 8
const WALL_NORMALS: Array[Vector2] = [Vector2(1, 0), Vector2(0.7071067812, 0.7071067812), Vector2(0, 1), Vector2(-0.7071067812, 0.7071067812), Vector2(-1, 0), Vector2(-0.7071067812, -0.7071067812), Vector2(0, -1), Vector2(0.7071067812, -0.7071067812)]
const EXIT_HALF_WIDTH: float = 24.0
const END_HALF: float = 100.0
const ROUND_SECONDS: float = 90.0
const RESULT_SECONDS: float = 8.0
const NEAR_MISS_RADIUS: float = 38.0
const NEAR_CAPTURE_FRACTION: float = 0.7
const CAPTURE_SECONDS: float = 5.0
const CAPTURE_RADIUS: float = 58.0
const MARINE_RADIUS: float = 13.0
const MAX_HP: float = 100.0
const MAX_SHIELD: float = 100.0
const MOVE_SPEED: float = 185.0
const WALK_FRACTION: float = 0.5
const SHOT_LIFETIME: float = 1.5
const MUZZLE_OFFSET: float = MARINE_RADIUS + 5.0
const DODGE_SPEED: float = 440.0
const DODGE_DURATION: float = 0.22
const DODGE_COOLDOWN: float = 1.6
const SHOT_SPEED: float = 640.0
const SHOT_DAMAGE: float = 20.0
const SHOT_INTERVAL: float = 0.25
const CHARGE_SECONDS: float = 1.0
const CHARGED_DAMAGE: float = 50.0
const HEAT_MAX: float = 100.0
const TAP_HEAT: float = 22.0
const CHARGED_HEAT: float = 52.0
const HEAT_COOL_RATE: float = 24.0
const HEAT_COOL_DELAY: float = 0.35
const OVERHEAT_SECONDS: float = 3.0
const FOUL_FAVOR_DELTA: int = -10
const VERY_FOUL_FAVOR_DELTA: int = -25
const MAGAZINE: int = 8
const RELOAD_SECONDS: float = 1.2
const SHIELD_DELAY: float = 4.0
const SHIELD_REGEN: float = 12.0
const MAX_SHOTS: int = 96
const COVER_RADIUS: float = 27.0
const COVER_RETRACT_HALF: float = 245.0
# Eight equal posts, between the eight face-centered spawn lanes.
const COVER_CENTERS: Array[Vector2] = [Vector2(189.4, 78.45), Vector2(78.45, 189.4), Vector2(-78.45, 189.4), Vector2(-189.4, 78.45), Vector2(-189.4, -78.45), Vector2(-78.45, -189.4), Vector2(78.45, -189.4), Vector2(189.4, -78.45)]
const MAX_IMPACTS: int = 48
const OUTER_COVER_RADIUS: float = 19.0
const INNER_COVER_HP: int = 120
const OUTER_COVER_HP: int = 60
const COVER_COUNT: int = 16
const OUTER_COVER_RETRACT_HALF: float = 330.0
# Secondary barriers create protected approaches and flanking lanes.
const OUTER_COVER_CENTERS: Array[Vector2] = [Vector2(286.4, 118.63), Vector2(118.63, 286.4), Vector2(-118.63, 286.4), Vector2(-286.4, 118.63), Vector2(-286.4, -118.63), Vector2(-118.63, -286.4), Vector2(118.63, -286.4), Vector2(286.4, -118.63)]
const WALL_WAIT_SECONDS: float = 8.0
const WALL_SHRINK_SECONDS: float = ROUND_SECONDS - 18.0
const COVER_ROTATION_SPEED: float = 0.10
const RECHARGE_PAD_DISTANCE: float = 275.0
const RECHARGE_PAD_RADIUS: float = 24.0
const RECHARGE_PAD_RETRACT_HALF: float = 320.0
const RECHARGE_PAD_MULTIPLIER: float = 2.5
const AI_OPENING_SECONDS: float = 10.0
const AI_CAPTURE_SAFE_DISTANCE: float = 210.0
const AI_ENGAGE_DISTANCE: float = 175.0
const AI_COVER_REACH: float = 230.0
const AI_RETREAT_SHIELD: float = 0.40
const AI_RECOVER_SHIELD: float = 0.72
const AI_MISTAKE_CHANCE: float = 0.05
const AI_DECISION_SECONDS: float = 0.75

static func create(roster: Dictionary, prepare_seconds: float, countdown_seconds: float, facility: bool = false) -> Dictionary:
	var state: Dictionary = {"phase": "prepare", "phase_left": prepare_seconds, "countdown_seconds": countdown_seconds, "elapsed": 0.0, "half": START_HALF, "marines": {}, "shots": [], "capture_id": -1, "capture": 0.0, "winner": -1, "result_reason": "", "result_time": 0.0, "sequence": 0, "events": [], "impact_sequence": 0, "impacts": [], "cover_hp": [], "cover_positions": [], "cover_angle": 0.0, "cover_paused": false, "last_crowd_capture": -10.0, "last_standing_announced": false}
	state["facility"] = facility
	state["facility_doors"] = {}
	state["equipment"] = []
	state["equipment_wave"] = -1
	if facility:
		state["half"] = FACILITY.HALF
	for index in range(COVER_COUNT):
		state["cover_hp"].append(cover_max_hp(index))
		state["cover_positions"].append(cover_center(index))
	var ids: Array[int] = LOBBY.ordered_peers(roster)
	for i in range(ids.size()):
		var id: int = ids[i]
		var spawn: int = floori(float(i) * float(WALL_COUNT) / float(ids.size()))
		var position: Vector2 = FACILITY.spawn_position(spawn) if facility else Vector2.RIGHT.rotated(TAU * float(i) / float(ids.size())) * START_HALF * 0.73
		state["marines"][id] = {"position": position, "velocity": Vector2.ZERO, "exit_stall": 0.0, "aim": -position.normalized(), "hp": MAX_HP, "shield": MAX_SHIELD, "status": "active", "ai": bool(roster[id].get("ai", false)), "name": str(roster[id].get("name", "Marine")), "color": int(roster[id].get("color", 1)), "ammo": MAGAZINE, "reload": 0.0, "shot_cd": 0.0, "charge": 0.0, "trigger_held": false, "heat": 0.0, "heat_delay": 0.0, "overheat": 0.0, "last_shot_charge": 0.0, "ai_cover": -1, "ai_retreat": false, "ai_heat_wait": false, "ai_mode": "opening", "dodge": 0.0, "dodge_cd": 0.0, "dodge_dir": Vector2.ZERO, "damage_age": SHIELD_DELAY, "exit_dir": Vector2.ZERO, "foul": 0, "input_ack": 0, "shots_fired": 0, "shots_hit": 0, "shield_damage": 0.0, "downs": 0, "dodges": 0, "best_capture": 0.0}
		state["marines"][id]["upgrades"] = []
		state["marines"][id]["spawn"] = spawn
		state["marines"][id]["respawn_left"] = 0.0
		state["marines"][id]["nav_route"] = PackedVector2Array()
		state["marines"][id]["nav_goal"] = Vector2.INF
		state["marines"][id]["nav_at"] = -1.0
	if facility:
		FACILITY.update_doors(state)
	_emit(state, "round_prepare")
	return state

static func _emit(state: Dictionary, kind: String, offender: int = -1) -> void:
	state["sequence"] = int(state["sequence"]) + 1
	var events: Array = state["events"]
	events.append({"sequence": state["sequence"], "kind": kind, "offender": offender})
	if events.size() > 48:
		events.pop_front()

static func facility_enabled(state: Dictionary) -> bool:
	return bool(state.get("facility", false))

static func round_seconds(state: Dictionary) -> float:
	return FACILITY.ROUND_SECONDS if facility_enabled(state) else ROUND_SECONDS

static func objective_unlocked(state: Dictionary) -> bool:
	return not facility_enabled(state) or float(state["elapsed"]) >= FACILITY.UNLOCK_SECONDS

static func spawn_protected(state: Dictionary, marine: Dictionary) -> bool:
	return facility_enabled(state) and (marine["position"] as Vector2).distance_squared_to(FACILITY.spawn_position(int(marine["spawn"]))) <= FACILITY.SAFE_RADIUS * FACILITY.SAFE_RADIUS

static func active(marine: Dictionary) -> bool:
	return str(marine.get("status", "")) == "active"

static func disconnect_marine(state: Dictionary, id: int) -> void:
	if state.get("marines", {}).has(id):
		state["marines"][id]["status"] = "exited"
		if int(state["capture_id"]) == id:
			_reset_capture(state)

static func _reset_capture(state: Dictionary) -> void:
	if float(state["capture"]) >= CAPTURE_SECONDS * NEAR_CAPTURE_FRACTION and state["phase"] == "playing":
		_emit(state, "capture_denied")
	state["capture_id"] = -1
	state["capture"] = 0.0

static func _finish(state: Dictionary, winner: int, reason: String = "") -> void:
	state["phase"] = "finished"
	state["winner"] = winner
	state["result_reason"] = "Module secured" if winner >= 0 else ("Time expired" if reason.is_empty() else reason)
	state["result_time"] = 0.0
	state["shots"].clear()
	if winner >= 0:
		_emit(state, "victory")

static func step(state: Dictionary, inputs: Dictionary, dt: float) -> void:
	if state.is_empty() or dt <= 0.0:
		return
	var phase: String = state["phase"]
	if phase == "finished":
		state["result_time"] = float(state["result_time"]) + dt
		return
	if phase != "playing":
		state["phase_left"] = maxf(0.0, float(state["phase_left"]) - dt)
		if float(state["phase_left"]) <= 0.0:
			if phase == "prepare":
				state["phase"] = "countdown"
				state["phase_left"] = state["countdown_seconds"]
				_emit(state, "countdown")
			else:
				state["phase"] = "playing"
		return
	var previous_elapsed: float = float(state["elapsed"])
	var previous_half: float = float(state["half"])
	state["elapsed"] = previous_elapsed + dt
	if facility_enabled(state):
		FACILITY.update_doors(state)
		if previous_elapsed < FACILITY.UNLOCK_SECONDS and objective_unlocked(state):
			_emit(state, "objective_unlocked")
	else:
		state["half"] = lerpf(START_HALF, END_HALF, clampf((float(state["elapsed"]) - WALL_WAIT_SECONDS) / WALL_SHRINK_SECONDS, 0.0, 1.0))
		if previous_elapsed < WALL_WAIT_SECONDS and float(state["elapsed"]) >= WALL_WAIT_SECONDS:
			_emit(state, "walls_closing")
		if previous_half > 150.0 and float(state["half"]) <= 150.0:
			_emit(state, "final_ring")
		_step_moving_cover(state, dt)
	var marines: Dictionary = state["marines"]
	var controls: Dictionary = {}
	for id in marines:
		var marine: Dictionary = marines[id]
		if active(marine):
			controls[id] = _ai_with_mistakes(state, id) if bool(marine["ai"]) else inputs.get(id, {})
			_step_marine(state, id, controls[id], dt)
			if not bool(marine["ai"]):
				marine["input_ack"] = maxi(int(marine["input_ack"]), int(controls[id].get("sequence", 0)))
		else:
			if facility_enabled(state):
				_step_facility_return(state, id, dt)
			else:
				_step_exit(state, id, dt)
	if facility_enabled(state):
		FACILITY.update_doors(state)
	_step_shots(state, dt)
	if facility_enabled(state):
		_step_equipment(state)
	var remaining: int = 0
	var evacuating: int = 0
	for marine in marines.values():
		if active(marine):
			remaining += 1
		elif str(marine["status"]) not in ["dead", "exited"]:
			evacuating += 1
	if not facility_enabled(state) and remaining == 1 and marines.size() > 1 and not bool(state["last_standing_announced"]):
		state["last_standing_announced"] = true
		_emit(state, "last_standing")
	_step_capture(state, controls, dt)
	if state["phase"] == "playing":
		if remaining == 0 and evacuating == 0:
			_finish(state, -1, "All contestants eliminated")
		elif float(state["elapsed"]) >= round_seconds(state):
			_finish(state, -1)

static func _step_marine(state: Dictionary, id: int, control: Dictionary, dt: float) -> void:
	var marine: Dictionary = state["marines"][id]
	for timer in ["shot_cd", "dodge", "dodge_cd", "reload"]:
		marine[timer] = maxf(0.0, float(marine[timer]) - dt)
	marine["damage_age"] = float(marine["damage_age"]) + dt
	if float(marine["damage_age"]) >= SHIELD_DELAY:
		marine["shield"] = minf(max_shield(marine), float(marine["shield"]) + shield_recharge_rate(state, marine) * dt)
	var move: Vector2 = control.get("movement", Vector2.ZERO)
	var aim: Vector2 = control.get("aim", Vector2.ZERO)
	if aim.length_squared() > 0.01:
		marine["aim"] = aim.normalized()
	if bool(control.get("dodge", false)) and float(marine["dodge_cd"]) <= 0.0:
		marine["dodge"] = DODGE_DURATION
		marine["dodges"] = int(marine["dodges"]) + 1
		marine["dodge_cd"] = DODGE_COOLDOWN / equipment_multiplier(marine, "dodge")
		marine["dodge_dir"] = move.normalized() if move.length_squared() > 0.01 else marine["aim"]
	var dodging: bool = float(marine["dodge"]) > 0.0
	var velocity: Vector2 = marine["dodge_dir"] * DODGE_SPEED if dodging else move.limit_length(1.0) * MOVE_SPEED * equipment_multiplier(marine, "speed")
	var origin: Vector2 = marine["position"]
	marine["position"] = move_marine(state, id, origin, velocity * dt)
	marine["velocity"] = ((marine["position"] as Vector2) - origin) / maxf(dt, 0.001)
	_step_weapon(state, id, control, dt, dodging)

# Charge and heat advance only on the authority clock. A trigger release fires
# once; stale input/focus loss and a dodge cancel rather than discharging.
static func _step_weapon(state: Dictionary, id: int, control: Dictionary, dt: float, dodging: bool) -> void:
	var marine: Dictionary = state["marines"][id]
	var was_overheated: bool = float(marine["overheat"]) > 0.0
	marine["overheat"] = maxf(0.0, float(marine["overheat"]) - dt)
	marine["heat_delay"] = maxf(0.0, float(marine["heat_delay"]) - dt)
	if was_overheated:
		marine["heat"] = HEAT_MAX * float(marine["overheat"]) / OVERHEAT_SECONDS
	elif float(marine["heat_delay"]) <= 0.0:
		marine["heat"] = maxf(0.0, float(marine["heat"]) - HEAT_COOL_RATE * equipment_multiplier(marine, "cooling") * dt)
	var held: bool = bool(control.get("fire", false))
	var was_held: bool = bool(marine["trigger_held"])
	if dodging or control.is_empty() or bool(control.get("cancel_fire", false)) or was_overheated or spawn_protected(state, marine):
		marine["charge"] = 0.0
		marine["trigger_held"] = false
		return
	if held:
		marine["trigger_held"] = true
		marine["charge"] = minf(CHARGE_SECONDS, float(marine["charge"]) + dt * equipment_multiplier(marine, "charge"))
	elif was_held:
		var fraction: float = clampf((float(marine["charge"]) - 0.12) / (CHARGE_SECONDS - 0.12), 0.0, 1.0)
		marine["trigger_held"] = false
		marine["charge"] = 0.0
		if float(marine["shot_cd"]) <= 0.0 and state["shots"].size() < MAX_SHOTS:
			_fire_plasma(state, id, fraction)

static func _fire_plasma(state: Dictionary, id: int, fraction: float) -> void:
	var marine: Dictionary = state["marines"][id]
	var damage: float = roundf(lerpf(SHOT_DAMAGE, CHARGED_DAMAGE, fraction) * equipment_multiplier(marine, "damage"))
	marine["shot_cd"] = SHOT_INTERVAL
	marine["shots_fired"] = int(marine["shots_fired"]) + 1
	marine["last_shot_charge"] = fraction
	marine["heat"] = minf(HEAT_MAX, float(marine["heat"]) + lerpf(TAP_HEAT, CHARGED_HEAT, fraction))
	marine["heat_delay"] = HEAT_COOL_DELAY
	if float(marine["heat"]) >= HEAT_MAX:
		marine["overheat"] = OVERHEAT_SECONDS
	var origin: Vector2 = marine["position"]
	var heading: Vector2 = marine["aim"]
	var wall_hit: float = _wall_distance(origin, heading, float(state["half"]), MUZZLE_OFFSET)
	if facility_enabled(state):
		wall_hit = FACILITY.ray_distance(state, origin, heading, wall_hit)
	var cover_hit: Vector2 = _cover_contact(state, origin, heading, wall_hit)
	if cover_hit.y >= 0.0:
		_hit_cover(state, int(cover_hit.y), origin + heading * cover_hit.x, damage)
	elif wall_hit < MUZZLE_OFFSET and (facility_enabled(state) or not _shot_in_arena(state, origin + heading * MUZZLE_OFFSET)):
		_emit_impact(state, origin + heading * wall_hit, "wall")
	else:
		state["shots"].append({"owner": id, "position": origin + heading * MUZZLE_OFFSET, "velocity": heading * SHOT_SPEED * equipment_multiplier(marine, "projectile"), "life": SHOT_LIFETIME, "damage": damage, "charge": fraction})

# Regular octagon expressed as eight shared half-planes, n.dot(p) <= half.
static func wall_extent(half: float) -> float:
	return maxf(0.0, half) * tan(PI / 8.0)

static func wall_normal(pos: Vector2) -> Vector2:
	var best: Vector2 = WALL_NORMALS[0]
	var support: float = pos.dot(best)
	for normal in WALL_NORMALS:
		var candidate: float = pos.dot(normal)
		if candidate > support:
			support = candidate
			best = normal
	return best

static func wall_support(pos: Vector2) -> float:
	return pos.dot(wall_normal(pos))

static func polygon(half: float) -> PackedVector2Array:
	var points := PackedVector2Array()
	var extent: float = wall_extent(half)
	for normal in WALL_NORMALS:
		points.append(normal * half + normal.rotated(PI * 0.5) * extent)
	return points

static func clamp_marine_position(pos: Vector2, half: float) -> Vector2:
	var bound: float = maxf(0.0, half - MARINE_RADIUS)
	if wall_support(pos) <= bound:
		return pos
	var closest: Vector2 = Vector2.ZERO
	var best: float = INF
	var extent: float = wall_extent(bound)
	for normal in WALL_NORMALS:
		var tangent: Vector2 = normal.rotated(PI * 0.5)
		var candidate: Vector2 = normal * bound + tangent * clampf(pos.dot(tangent), -extent, extent)
		var distance: float = pos.distance_squared_to(candidate)
		if distance < best:
			closest = candidate
			best = distance
	return closest

static func cover_active(state: Dictionary) -> bool:
	return not facility_enabled(state) and float(state["half"]) > COVER_RETRACT_HALF

static func outer_cover_active(state: Dictionary) -> bool:
	return not facility_enabled(state) and float(state["half"]) > OUTER_COVER_RETRACT_HALF

# Allow an already overlapping body to move outward, including if the
# contracting wall pushed it into contact. Never block scripted evacuation.
static func _separating(from: Vector2, to: Vector2, center: Vector2, radius: float) -> bool:
	var after: float = to.distance_squared_to(center)
	return after >= radius * radius or after > from.distance_squared_to(center) + 0.0001

# Stable IDs: inner 0–7, outer 8–15. Damage is round-local authority state.
static func cover_center(index: int) -> Vector2:
	return COVER_CENTERS[index] if index < WALL_COUNT else OUTER_COVER_CENTERS[index - WALL_COUNT]

static func cover_position(state: Dictionary, index: int) -> Vector2:
	return state["cover_positions"][index]

# All surviving inner pillars rotate in sync, but stop before touching a
# marine. No crushing, damage, teleportation or moving rubble.
static func _step_moving_cover(state: Dictionary, dt: float) -> void:
	state["cover_paused"] = false
	if not cover_active(state) or float(state["elapsed"]) <= WALL_WAIT_SECONDS:
		return
	# Bound angular substeps even for direct rule tests with large dt.
	var steps: int = maxi(1, ceili(dt / 0.05))
	for step_index in range(steps):
		var next_angle: float = fposmod(float(state["cover_angle"]) + COVER_ROTATION_SPEED * dt / float(steps), TAU)
		for index in range(WALL_COUNT):
			if not cover_solid(state, index):
				continue
			var next_pos: Vector2 = cover_center(index).rotated(next_angle)
			for marine in state["marines"].values():
				if str(marine["status"]) in ["dead", "exited"]:
					continue
				if next_pos.distance_squared_to(marine["position"]) < pow(COVER_RADIUS + MARINE_RADIUS + 1.0, 2.0):
					state["cover_paused"] = true
					return
		state["cover_angle"] = next_angle
		for index in range(WALL_COUNT):
			if cover_solid(state, index):
				state["cover_positions"][index] = cover_center(index).rotated(next_angle)

static func recharge_pads_active(state: Dictionary) -> bool:
	return facility_enabled(state) or float(state["half"]) > RECHARGE_PAD_RETRACT_HALF

static func recharge_pad_position(index: int, state: Dictionary = {}) -> Vector2:
	return FACILITY.spawn_position(index) if facility_enabled(state) else WALL_NORMALS[index] * RECHARGE_PAD_DISTANCE

static func recharge_pad_at(state: Dictionary, pos: Vector2) -> int:
	if not recharge_pads_active(state):
		return -1
	for index in range(WALL_COUNT):
		var radius: float = FACILITY.STATION_RADIUS if facility_enabled(state) else RECHARGE_PAD_RADIUS
		if pos.distance_squared_to(recharge_pad_position(index, state)) <= radius * radius:
			return index
	return -1

static func shield_recharge_rate(state: Dictionary, marine: Dictionary) -> float:
	if not active(marine) or float(marine["damage_age"]) < SHIELD_DELAY:
		return 0.0
	if facility_enabled(state):
		return SHIELD_REGEN * RECHARGE_PAD_MULTIPLIER if recharge_pad_at(state, marine["position"]) == int(marine["spawn"]) else 0.0
	return SHIELD_REGEN * (RECHARGE_PAD_MULTIPLIER if recharge_pad_at(state, marine["position"]) >= 0 else 1.0)

static func cover_radius(index: int) -> float:
	return COVER_RADIUS if index < WALL_COUNT else OUTER_COVER_RADIUS

static func cover_max_hp(index: int) -> int:
	return INNER_COVER_HP if index < WALL_COUNT else OUTER_COVER_HP

static func cover_solid(state: Dictionary, index: int) -> bool:
	return int(state["cover_hp"][index]) > 0 and (cover_active(state) if index < WALL_COUNT else outer_cover_active(state))

static func _position_clear(state: Dictionary, id: int, from: Vector2, to: Vector2) -> bool:
	if facility_enabled(state):
		if not FACILITY.movement_clear(state, from, to, MARINE_RADIUS):
			return false
		for other_id in state["marines"]:
			if other_id != id and not _separating(from, to, FACILITY.spawn_position(int(state["marines"][other_id]["spawn"])), FACILITY.SAFE_RADIUS + MARINE_RADIUS):
				return false
	for index in range(COVER_COUNT):
		if cover_solid(state, index) and not _separating(from, to, cover_position(state, index), cover_radius(index) + MARINE_RADIUS):
			return false
	# Evacuees cannot be body-blocked by armed contestants. They still
	# respect solid cover while approaching their exit.
	if not active(state["marines"].get(id, {})):
		return true
	for other_id in state["marines"]:
		if other_id == id:
			continue
		var other: Dictionary = state["marines"][other_id]
		if bool(other.get("hidden", false)) or str(other["status"]) in ["dead", "exited"] or other["exit_dir"] != Vector2.ZERO:
			continue
		if not _separating(from, to, other["position"], MARINE_RADIUS * 2.0):
			return false
	return true

# Shared bounded movement query for authority and render-only prediction.
# Substeps and axis sliding avoid tunneling during rolls and large test steps.
static func move_marine(state: Dictionary, id: int, origin: Vector2, displacement: Vector2) -> Vector2:
	var half: float = float(state["half"])
	var pos: Vector2 = clamp_marine_position(origin, half)
	var steps: int = maxi(1, ceili(displacement.length() / 6.0))
	var stride: Vector2 = displacement / float(steps)
	for _index in range(steps):
		var proposed: Vector2 = clamp_marine_position(pos + stride, half)
		if _position_clear(state, id, pos, proposed):
			pos = proposed
		else:
			var horizontal: Vector2 = clamp_marine_position(pos + Vector2(stride.x, 0.0), half)
			if _position_clear(state, id, pos, horizontal):
				pos = horizontal
			var vertical: Vector2 = clamp_marine_position(pos + Vector2(0.0, stride.y), half)
			if _position_clear(state, id, pos, vertical):
				pos = vertical
	return pos

# Unit ray against a circle. Returns first surface contact, not center
# projection. Used by sights and projectile collision, including cover.
static func _circle_distance(origin: Vector2, heading: Vector2, center: Vector2, radius: float, limit: float) -> float:
	var offset: Vector2 = center - origin
	var distance_sq: float = offset.length_squared()
	if distance_sq <= radius * radius:
		return 0.0
	var along: float = offset.dot(heading)
	if along < 0.0:
		return INF
	var lateral_sq: float = maxf(0.0, distance_sq - along * along)
	if lateral_sq > radius * radius:
		return INF
	var contact: float = maxf(0.0, along - sqrt(radius * radius - lateral_sq))
	return contact if contact <= limit else INF

# Return distance and stable cover index; no allocations in the ray loop.
static func _cover_contact(state: Dictionary, origin: Vector2, heading: Vector2, limit: float) -> Vector2:
	var result := Vector2(INF, -1.0)
	for index in range(COVER_COUNT):
		if not cover_solid(state, index):
			continue
		var distance: float = _circle_distance(origin, heading, cover_position(state, index), cover_radius(index), limit)
		if distance < result.x:
			result = Vector2(distance, float(index))
	return result

static func _cover_distance(state: Dictionary, origin: Vector2, heading: Vector2, limit: float) -> float:
	var distance: float = _cover_contact(state, origin, heading, limit).x
	if facility_enabled(state):
		var wall: float = FACILITY.ray_distance(state, origin, heading, limit)
		if wall < limit:
			distance = minf(distance, wall)
	return distance

static func _hit_cover(state: Dictionary, index: int, point: Vector2, damage: float = SHOT_DAMAGE) -> void:
	if not cover_solid(state, index):
		return
	state["cover_hp"][index] = maxi(0, int(state["cover_hp"][index]) - roundi(damage))
	if int(state["cover_hp"][index]) == 0:
		_emit_impact(state, cover_position(state, index), "cover_break")
	else:
		_emit_impact(state, point, "cover")

static func _wall_distance(origin: Vector2, heading: Vector2, half: float, limit: float) -> float:
	var distance: float = limit
	for normal in WALL_NORMALS:
		var outward: float = heading.dot(normal)
		if outward > 0.0001:
			distance = minf(distance, maxf(0.0, (half - origin.dot(normal)) / outward))
	return distance

# Read-only ray query for the aim sight. No target assistance.
static func aim_end(state: Dictionary, shooter: int, origin: Vector2, direction: Vector2) -> Vector2:
	if direction.length_squared() < 0.001:
		return origin
	var heading: Vector2 = direction.normalized()
	var distance: float = _wall_distance(origin, heading, float(state["half"]), SHOT_SPEED * SHOT_LIFETIME)
	distance = minf(distance, _cover_distance(state, origin, heading, distance))
	for id in state["marines"]:
		var target: Dictionary = state["marines"][id]
		if id == shooter or str(target["status"]) in ["dead", "exited"] or float(target["dodge"]) > 0.0 or spawn_protected(state, target):
			continue
		distance = minf(distance, _circle_distance(origin, heading, target["position"], MARINE_RADIUS + 4.0, distance))
	return origin + heading * distance

# Defeated contestants immediately leave through the nearest face-centered
# door. Approach inside the shared collision geometry before crossing the wall.
# Reuse the same route for AI navigation and automatic return. Replan
# periodically or when the requested destination changes substantially.
static func _facility_direction(state: Dictionary, marine: Dictionary, goal: Vector2) -> Vector2:
	var pos: Vector2 = marine["position"]
	if FACILITY.path_clear(state, pos, goal, FACILITY.NAV_CLEARANCE, true):
		return (goal - pos).normalized()
	var path: PackedVector2Array = marine["nav_route"]
	var previous: Vector2 = marine["nav_goal"]
	if path.is_empty() or not previous.is_finite() or previous.distance_to(goal) > 55.0 or float(state["elapsed"]) >= float(marine["nav_at"]):
		path = FACILITY.route(pos, goal)
		marine["nav_goal"] = goal
		marine["nav_at"] = float(state["elapsed"]) + 1.0
	while path.size() > 1 and pos.distance_to(path[0]) < 11.0:
		path.remove_at(0)
	marine["nav_route"] = path
	return (path[0] - pos).normalized() if not path.is_empty() else (goal - pos).normalized()

static func _step_facility_return(state: Dictionary, id: int, dt: float) -> void:
	var marine: Dictionary = state["marines"][id]
	var status: String = marine["status"]
	if status in ["dead", "exited"]:
		return
	var goal: Vector2 = FACILITY.spawn_position(int(marine["spawn"]))
	if status == "recovering":
		marine["respawn_left"] = maxf(0.0, float(marine["respawn_left"]) - dt)
		marine["velocity"] = Vector2.ZERO
		if float(marine["respawn_left"]) <= 0.0:
			marine["status"] = "active"
			marine["shield"] = max_shield(marine)
			marine["hp"] = MAX_HP
			marine["exit_dir"] = Vector2.ZERO
			marine["dodge_dir"] = Vector2.ZERO
			marine["ai_retreat"] = false
			marine["ai_heat_wait"] = false
			marine["nav_route"] = PackedVector2Array()
			for key in ["charge", "heat", "heat_delay", "overheat", "dodge", "dodge_cd", "shot_cd"]:
				marine[key] = 0.0
			marine["trigger_held"] = false
			marine["damage_age"] = SHIELD_DELAY
		return
	var pos: Vector2 = marine["position"]
	if pos.distance_to(goal) <= 8.0:
		marine["position"] = goal
		marine["velocity"] = Vector2.ZERO
		marine["exit_dir"] = Vector2.ZERO
		if status == "disqualified":
			marine["status"] = "exited"
		else:
			marine["status"] = "recovering"
			marine["respawn_left"] = FACILITY.recovery_seconds(float(state["elapsed"]))
		return
	var desired: Vector2 = _facility_direction(state, marine, goal)
	var stride: float = minf(MOVE_SPEED * dt, pos.distance_to(goal))
	var next: Vector2 = move_marine(state, id, pos, desired * stride)
	if next.distance_to(pos) < stride * 0.1 and not desired.is_zero_approx():
		next = move_marine(state, id, pos, _steer_ai(state, id, pos, desired) * stride)
		marine["nav_at"] = -1.0
	marine["position"] = next
	marine["velocity"] = (next - pos) / maxf(dt, 0.001)
	marine["exit_dir"] = desired

static func _step_exit(state: Dictionary, id: int, dt: float) -> void:
	var marine: Dictionary = state["marines"][id]
	if str(marine["status"]) in ["dead", "exited"]:
		return
	var half: float = float(state["half"])
	var pos: Vector2 = marine["position"]
	var direction: Vector2 = marine["exit_dir"]
	if direction == Vector2.ZERO:
		direction = wall_normal(pos)
		marine["exit_dir"] = direction
	var tangent: Vector2 = direction.rotated(PI * 0.5)
	var across: float = absf(pos.dot(tangent))
	var outward: float = pos.dot(direction)
	if across <= EXIT_HALF_WIDTH - MARINE_RADIUS and outward >= half - MARINE_RADIUS - 1.0:
		marine["position"] = pos + direction * MOVE_SPEED * dt
		marine["velocity"] = direction * MOVE_SPEED
		var next_pos: Vector2 = marine["position"]
		if next_pos.dot(direction) >= half + 55.0:
			marine["status"] = "exited"
		return
	var goal: Vector2 = direction * (half - MARINE_RADIUS)
	var offset: Vector2 = goal - pos
	var desired: Vector2 = offset.normalized()
	var movement: Vector2 = _steer_ai(state, id, pos, desired)
	var next_pos: Vector2 = move_marine(state, id, pos, movement * minf(MOVE_SPEED * dt, offset.length()))
	marine["position"] = next_pos
	marine["velocity"] = (next_pos - pos) / maxf(dt, 0.001)
	if next_pos.distance_to(pos) < MOVE_SPEED * dt * 0.15 and offset.length() > 15.0:
		marine["exit_stall"] = float(marine["exit_stall"]) + dt
	else:
		marine["exit_stall"] = maxf(0.0, float(marine["exit_stall"]) - dt * 0.5)
	if float(marine["exit_stall"]) >= 1.2:
		# Choose a neighboring door if a post traps the direct route.
		var best_direction: Vector2 = direction
		var best_score: float = INF
		for candidate in WALL_NORMALS:
			if candidate.dot(direction) < 0.65 or candidate == direction:
				continue
			var candidate_goal: Vector2 = candidate * (half - MARINE_RADIUS)
			var candidate_offset: Vector2 = candidate_goal - next_pos
			var distance: float = candidate_offset.length()
			var blocked: bool = _cover_distance(state, next_pos, candidate_offset.normalized(), distance) < distance - 1.0
			var score: float = distance + (150.0 if blocked else 0.0)
			if score < best_score:
				best_score = score
				best_direction = candidate
		marine["exit_dir"] = best_direction
		marine["exit_stall"] = 0.0

static func _emit_impact(state: Dictionary, point: Vector2, kind: String, recipient: int = -1, direction: Vector2 = Vector2.ZERO) -> void:
	state["impact_sequence"] = int(state["impact_sequence"]) + 1
	var impacts: Array = state["impacts"]
	impacts.append({"sequence": state["impact_sequence"], "point": point, "kind": kind, "recipient": recipient, "direction": direction})
	if impacts.size() > MAX_IMPACTS:
		impacts.pop_front()

static func _step_shots(state: Dictionary, dt: float) -> void:
	var shots: Array = state["shots"]
	var marines: Dictionary = state["marines"]
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		var start: Vector2 = shot["position"]
		var velocity: Vector2 = shot["velocity"]
		var step_distance: float = velocity.length() * minf(dt, float(shot["life"]))
		var heading: Vector2 = velocity.normalized()
		var end: Vector2 = start + heading * step_distance
		var cover_contact: Vector2 = _cover_contact(state, start, heading, step_distance)
		var wall_contact: float = FACILITY.ray_distance(state, start, heading, _wall_distance(start, heading, float(state["half"]), step_distance)) if facility_enabled(state) else INF
		var closest: float = minf(cover_contact.x, wall_contact) if wall_contact < step_distance else cover_contact.x
		var victim: int = -1
		for id in marines:
			var marine: Dictionary = marines[id]
			if id == shot["owner"] or str(marine["status"]) in ["dead", "exited"] or float(marine["dodge"]) > 0.0 or spawn_protected(state, marine):
				continue
			var distance: float = _circle_distance(start, heading, marine["position"], MARINE_RADIUS + 4.0, step_distance)
			if distance < closest and _shot_in_arena(state, start + heading * distance):
				closest = distance
				victim = id
		# A near miss is purely a presentation event, clipped by first contact.
		var travelled: float = minf(closest, _wall_distance(start, heading, float(state["half"]), step_distance))
		var near_ids: Array = shot.get("near_ids", [])
		for id in marines:
			if id == shot["owner"] or id == victim or near_ids.has(id) or not active(marines[id]):
				continue
			var offset: Vector2 = (marines[id]["position"] as Vector2) - start
			var along: float = offset.dot(heading)
			var across: float = absf(offset.cross(heading))
			if along >= 0.0 and along < travelled and across > MARINE_RADIUS + 4.0 and across <= NEAR_MISS_RADIUS:
				near_ids.append(id)
				_emit_impact(state, start + heading * along, "near_miss", id)
		shot["near_ids"] = near_ids
		if victim >= 0:
			var target: Dictionary = marines[victim]
			var damage: float = float(shot.get("damage", SHOT_DAMAGE))
			var impact_kind: String = "armor" if not active(target) else ("shield_break" if float(target["shield"]) <= damage else "shield")
			var contact: Vector2 = start + heading * closest
			var impact_direction: Vector2 = (contact - (target["position"] as Vector2)).normalized()
			if impact_direction == Vector2.ZERO:
				impact_direction = -heading
			_emit_impact(state, contact, impact_kind, victim, impact_direction)
			var shooter: Dictionary = marines[int(shot["owner"])]
			shooter["shots_hit"] = int(shooter["shots_hit"]) + 1
			apply_hit(state, int(shot["owner"]), victim, damage)
			shots.remove_at(i)
			continue
		if wall_contact < step_distance and wall_contact <= cover_contact.x:
			_emit_impact(state, start + heading * wall_contact, "wall")
			shots.remove_at(i)
			continue
		if cover_contact.y >= 0.0:
			_hit_cover(state, int(cover_contact.y), start + heading * cover_contact.x, float(shot.get("damage", SHOT_DAMAGE)))
			shots.remove_at(i)
			continue
		shot["position"] = end
		shot["life"] = float(shot["life"]) - dt
		if not _shot_in_arena(state, end):
			var boundary_contact: float = _wall_distance(start, heading, float(state["half"]), step_distance)
			_emit_impact(state, start + heading * boundary_contact, "wall")
			shots.remove_at(i)
		elif float(shot["life"]) <= 0.0:
			shots.remove_at(i)

static func _shot_in_arena(state: Dictionary, pos: Vector2) -> bool:
	var half: float = float(state["half"])
	if wall_support(pos) <= half:
		return true
	for marine in state["marines"].values():
		var direction: Vector2 = marine["exit_dir"]
		if direction == Vector2.ZERO or str(marine["status"]) in ["exited", "dead"]:
			continue
		var outward: float = pos.dot(direction)
		var across: float = absf(pos.cross(direction))
		var evac_pos: Vector2 = marine["position"]
		if evac_pos.dot(direction) >= half - 45.0 and absf(evac_pos.cross(direction)) < EXIT_HALF_WIDTH + 12.0 and outward >= half and outward <= half + 60.0 and across < EXIT_HALF_WIDTH:
			# Extend the exit corridor outward; its projection on the face must be inside the arena.
			var threshold_point: Vector2 = pos - direction * (outward - half)
			if wall_support(threshold_point) <= half + 0.01:
				return true
	return false

# Settlement policy for the future RTS tournament. Standalone rounds never
# apply Imperial favor. Use the final highest severity once per contestant.
static func imperial_foul_favor_delta(severity: int) -> int:
	match severity:
		2:
			return FOUL_FAVOR_DELTA
		3:
			return VERY_FOUL_FAVOR_DELTA
	return 0

static func apply_hit(state: Dictionary, attacker: int, victim: int, damage: float) -> void:
	var marines: Dictionary = state["marines"]
	if attacker == victim or not marines.has(attacker) or not marines.has(victim) or damage <= 0.0:
		return
	var target: Dictionary = marines[victim]
	if str(target["status"]) in ["exited", "dead"] or float(target["dodge"]) > 0.0 or spawn_protected(state, target):
		return
	target["damage_age"] = 0.0
	if int(state["capture_id"]) == victim:
		_reset_capture(state)
	if active(target):
		# Normal shield damage interrupts capture, not weapon charging.
		var shield_before: float = float(target["shield"])
		target["shield"] = maxf(0.0, shield_before - damage)
		var scorer: Dictionary = marines[attacker]
		scorer["shield_damage"] = float(scorer["shield_damage"]) + shield_before - float(target["shield"])
		if float(target["shield"]) <= 0.0:
			scorer["downs"] = int(scorer["downs"]) + 1
			target["status"] = "downed"
			if facility_enabled(state):
				_drop_equipment(state, target)
			target["exit_dir"] = wall_normal(target["position"])
			target["charge"] = 0.0
			target["trigger_held"] = false
			_emit(state, "marine_downed")
		return # Never overflow a shield-breaking hit into health.
	target["hp"] = maxf(0.0, float(target["hp"]) - damage)
	var severity: int = 3 if float(target["hp"]) <= 0.0 else (2 if float(target["hp"]) < MAX_HP * 0.5 else 1)
	var offender: Dictionary = marines[attacker]
	if severity > int(offender["foul"]):
		offender["foul"] = severity
		_emit(state, ["", "warning", "foul_play", "very_foul_play"][severity], attacker)
	if severity >= 2 and (active(offender) or (facility_enabled(state) and str(offender["status"]) in ["downed", "recovering"])):
		offender["status"] = "disqualified"
		offender["exit_dir"] = wall_normal(offender["position"])
		offender["charge"] = 0.0
		offender["trigger_held"] = false
		if int(state["capture_id"]) == attacker:
			_reset_capture(state)
	if severity == 3:
		if facility_enabled(state) and str(target["status"]) == "downed":
			# A killed ordinary contestant still has unlimited respawns.
			target["position"] = FACILITY.spawn_position(int(target["spawn"]))
			target["velocity"] = Vector2.ZERO
			target["status"] = "recovering"
			target["respawn_left"] = FACILITY.recovery_seconds(float(state["elapsed"]))
		else:
			target["status"] = "dead"

static func capture_candidates(state: Dictionary) -> Array[int]:
	var candidates: Array[int] = []
	if not objective_unlocked(state):
		return candidates
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var pos: Vector2 = marine["position"]
		if active(marine) and pos.length() <= CAPTURE_RADIUS:
			candidates.append(id)
	return candidates

static func _step_capture(state: Dictionary, controls: Dictionary, dt: float) -> void:
	var candidates: Array[int] = capture_candidates(state)
	if candidates.size() != 1 or not bool(controls.get(candidates[0], {}).get("capture", false)):
		_reset_capture(state)
		return
	var id: int = candidates[0]
	if float(state["marines"][id]["damage_age"]) <= 0.0:
		_reset_capture(state)
		return
	if int(state["capture_id"]) != id:
		_reset_capture(state)
		state["capture_id"] = id
	var previous_capture: float = float(state["capture"])
	state["capture"] = minf(CAPTURE_SECONDS, previous_capture + dt)
	if previous_capture < CAPTURE_SECONDS * NEAR_CAPTURE_FRACTION and float(state["capture"]) >= CAPTURE_SECONDS * NEAR_CAPTURE_FRACTION and float(state["elapsed"]) - float(state["last_crowd_capture"]) >= 4.0:
		state["last_crowd_capture"] = state["elapsed"]
		_emit(state, "capture_near")
	var capturer: Dictionary = state["marines"][id]
	capturer["best_capture"] = maxf(float(capturer["best_capture"]), float(state["capture"]))
	if float(state["capture"]) >= CAPTURE_SECONDS:
		_finish(state, id)

# One deterministic roll per meaningful decision interval, not per physics
# tick. Distinct peer offsets avoid synchronized lapses across the roster.
static func _ai_mistake_roll(id: int, decision: int) -> float:
	var mixed: int = hash(Vector2i(id, decision))
	return float(posmod(mixed, 10000)) / 10000.0

static func _ai_with_mistakes(state: Dictionary, id: int) -> Dictionary:
	var control: Dictionary = _ai_controls(state, id)
	var decision: int = floori(float(state["elapsed"]) / AI_DECISION_SECONDS + float(posmod(id, 8)) / 8.0)
	if _ai_mistake_roll(id, decision) < AI_MISTAKE_CHANCE:
		_ai_apply_mistake(control)
	return control

# A lapse means hesitation, not intentionally firing at a defeated marine.
# Cancel a held trigger so the mistake cannot accidentally release a shot.
static func _ai_apply_mistake(control: Dictionary) -> void:
	control["movement"] = Vector2.ZERO
	control["fire"] = false
	control["cancel_fire"] = true
	control["capture"] = false
	control["dodge"] = false

static func _ai_controls(state: Dictionary, id: int) -> Dictionary:
	if facility_enabled(state):
		return _facility_ai(state, id)
	var marine: Dictionary = state["marines"][id]
	var pos: Vector2 = marine["position"]
	var aim: Vector2 = marine["aim"]
	var target_pos: Vector2 = pos
	var target_id: int = -1
	var threat_pos: Vector2 = pos
	var closest: float = INF
	var best_score: float = INF
	var fire: bool = false
	var opponent_count: int = 0
	var urgent_capture: bool = int(state["capture_id"]) >= 0 and int(state["capture_id"]) != id and float(state["capture"]) >= CAPTURE_SECONDS * 0.35
	for other_id in state["marines"]:
		var other: Dictionary = state["marines"][other_id]
		if other_id == id or not active(other):
			continue
		opponent_count += 1
		var offset: Vector2 = other["position"] - pos
		var distance: float = offset.length()
		if distance * distance < closest:
			closest = distance * distance
			threat_pos = other["position"]
		if distance < 0.001:
			continue
		var heading: Vector2 = offset / distance
		var clear: bool = distance < 420.0 and float(other["dodge"]) <= 0.0 and aim_end(state, id, pos, heading).distance_to(other["position"]) <= MARINE_RADIUS + 5.0
		# Prefer an exposed opponent over shooting through cover, especially a capturer.
		var score: float = distance + (0.0 if clear else 500.0)
		if other_id == int(state["capture_id"]):
			score -= 800.0 if urgent_capture else 350.0
		score -= (1.0 - float(other["shield"]) / max_shield(other)) * 45.0
		if score < best_score:
			best_score = score
			target_pos = other["position"]
			target_id = other_id
			aim = heading
			fire = clear
	# Lead moving opponents using observed authority velocity, only if the
	# projected path stays inside the walls and clear of solid cover.
	if fire and target_id >= 0:
		var target: Dictionary = state["marines"][target_id]
		var predicted: Vector2 = _ai_intercept(pos, target_pos, target["velocity"])
		var predicted_offset: Vector2 = predicted - pos
		var predicted_distance: float = predicted_offset.length()
		if predicted_distance > 0.01 and wall_support(predicted) <= float(state["half"]) and _cover_distance(state, pos, predicted_offset.normalized(), predicted_distance) >= predicted_distance - 0.01:
			aim = predicted_offset.normalized()
	# Explicit foul safety covers the entire unobstructed projectile path,
	# not only contestants standing between us and the intended target.
	if fire:
		var target_distance: float = _wall_distance(pos, aim, float(state["half"]), SHOT_SPEED * SHOT_LIFETIME)
		target_distance = _cover_distance(state, pos, aim, target_distance)
		for other_id in state["marines"]:
			var other: Dictionary = state["marines"][other_id]
			if other_id == id or str(other["status"]) not in ["downed", "disqualified"]:
				continue
			var offset: Vector2 = other["position"] - pos
			if offset.dot(aim) > 0.0 and offset.dot(aim) < target_distance and absf(offset.cross(aim)) < MARINE_RADIUS + 8.0:
				fire = false
				break
	# Retreat hysteresis avoids repeatedly switching direction at the same HP.
	var shield_fraction: float = float(marine["shield"]) / max_shield(marine)
	var heat: float = float(marine["heat"])
	var recovering: bool = bool(marine["ai_retreat"]) and shield_fraction < AI_RECOVER_SHIELD
	marine["ai_retreat"] = opponent_count > 0 and (recovering or shield_fraction < AI_RETREAT_SHIELD)
	var retreat: bool = bool(marine["ai_retreat"]) and not urgent_capture
	var heat_wait: bool = float(marine["overheat"]) > 0.0 or (bool(marine["ai_heat_wait"]) and heat > 35.0) or heat >= 78.0
	marine["ai_heat_wait"] = heat_wait
	var safe_opening: bool = float(state["elapsed"]) >= AI_OPENING_SECONDS and closest > AI_CAPTURE_SAFE_DISTANCE * AI_CAPTURE_SAFE_DISTANCE and shield_fraction >= 0.6
	var final_chance: bool = float(state["half"]) < 145.0 and closest > 95.0 * 95.0 and shield_fraction >= 0.45
	var commit_capture: bool = opponent_count == 0 or urgent_capture or (not retreat and (int(state["capture_id"]) == id or safe_opening or final_chance))
	var desired: Vector2 = Vector2.ZERO
	var mode: String = "engage"
	if commit_capture:
		desired = -pos.normalized() if pos.length() > CAPTURE_RADIUS * 0.55 else Vector2.ZERO
		mode = "contest" if urgent_capture else "capture"
	elif retreat or heat_wait:
		mode = "recover"
		var pad: int = _safe_recharge_pad(state, pos, threat_pos) if retreat else -1
		if pad >= 0:
			var to_pad: Vector2 = recharge_pad_position(pad) - pos
			desired = to_pad.normalized() if to_pad.length() > RECHARGE_PAD_RADIUS * 0.45 else Vector2.ZERO
		else:
			var shelter: Vector2 = _ai_cover_goal(state, id, pos, threat_pos, true)
			if shelter.is_finite():
				desired = (shelter - pos).normalized() if pos.distance_to(shelter) > 9.0 else Vector2.ZERO
			elif closest < AI_ENGAGE_DISTANCE * AI_ENGAGE_DISTANCE:
				desired = (pos - threat_pos).normalized()
			elif pos.length() > float(state["half"]) - 30.0:
				desired = -pos.normalized()
	else:
		# Stagger peek windows by stable peer ID. Stay near cover and alternate
		# between exposed firing angles and protected reset positions.
		var hide: bool = fposmod(float(state["elapsed"]) + float(posmod(id, 7)) * 0.57, 4.2) < 1.1
		var cover_goal: Vector2 = _ai_cover_goal(state, id, pos, target_pos, hide)
		if cover_goal.is_finite() and closest > 80.0 * 80.0:
			mode = "cover" if hide else "peek"
			desired = (cover_goal - pos).normalized() if pos.distance_to(cover_goal) > 9.0 else Vector2.ZERO
		else:
			var away: Vector2 = (pos - threat_pos).normalized()
			if away == Vector2.ZERO:
				away = Vector2.RIGHT.rotated(float(posmod(id, 8)) * TAU / 8.0)
			var tangent: Vector2 = away.rotated(PI * 0.5 if posmod(id, 2) == 0 else -PI * 0.5)
			var range_error: float = clampf((AI_ENGAGE_DISTANCE - sqrt(closest)) / 85.0, -1.0, 1.0)
			desired = (tangent * 0.8 + away * range_error).normalized()
			# Don't press against the shrinking wall or drift into the module
			# just to exchange fire. The final ring deliberately forces contact.
			if wall_support(pos) > float(state["half"]) - 42.0:
				desired = (desired - pos.normalized() * 1.4).normalized()
			elif pos.length() < CAPTURE_RADIUS + 25.0 and float(state["half"]) > 150.0:
				desired = (desired + pos.normalized() * 1.1).normalized()
	marine["ai_mode"] = mode
	var dodge: bool = false
	if float(marine["dodge_cd"]) <= 0.0 and int(state["capture_id"]) != id:
		for shot in state["shots"]:
			if int(shot["owner"]) == id:
				continue
			var shot_pos: Vector2 = shot["position"]
			var shot_dir: Vector2 = (shot["velocity"] as Vector2).normalized()
			var offset: Vector2 = pos - shot_pos
			if offset.dot(shot_dir) > 0.0 and offset.dot(shot_dir) < 100.0 and absf(offset.cross(shot_dir)) < MARINE_RADIUS + 8.0:
				var left: Vector2 = shot_dir.rotated(PI * 0.5)
				var right: Vector2 = -left
				var left_room: float = move_marine(state, id, pos, left * 70.0).distance_to(pos)
				var right_room: float = move_marine(state, id, pos, right * 70.0).distance_to(pos)
				if maxf(left_room, right_room) >= 30.0:
					desired = left if left_room >= right_room else right
					dodge = true
				break
	var move: Vector2 = desired if dodge else _steer_ai(state, id, pos, desired)
	# AI uses the same hold/release state machine, cancelling unsafe releases.
	var charge_goal: float = 0.10 if urgent_capture or closest < 150.0 * 150.0 or heat > 45.0 else CHARGE_SECONDS
	var can_shoot: bool = fire and (not heat_wait or urgent_capture) and not dodge
	var hold_fire: bool = can_shoot and (float(marine["charge"]) < charge_goal if bool(marine["trigger_held"]) else float(marine["shot_cd"]) <= charge_goal)
	return {"movement": move, "aim": aim, "fire": hold_fire, "cancel_fire": not can_shoot, "capture": commit_capture, "reload": false, "dodge": dodge}

# Two bounded time-of-flight refinements. AI does not use client-supplied
# velocities, predicted hits or assisted damage; shots still collide normally.
# Facility-specific navigation: only choose visible opponents. Patrol a
# ring while locked, retreat to own station, then converge on the module.
static func _facility_ai(state: Dictionary, id: int) -> Dictionary:
	var marine: Dictionary = state["marines"][id]
	var pos: Vector2 = marine["position"]
	var aim: Vector2 = marine["aim"]
	var goal: Vector2 = Vector2.ZERO
	var target_id: int = -1
	var best: float = INF
	for other_id in state["marines"]:
		var other: Dictionary = state["marines"][other_id]
		if other_id == id or not active(other) or spawn_protected(state, other):
			continue
		var target_pos: Vector2 = other["position"]
		var distance: float = pos.distance_to(target_pos)
		if distance <= 420.0 and distance < best and FACILITY.path_clear(state, pos, target_pos):
			best = distance
			target_id = other_id
	var shield: float = float(marine["shield"]) / max_shield(marine)
	var retreat: bool = shield < AI_RETREAT_SHIELD or (bool(marine["ai_retreat"]) and shield < AI_RECOVER_SHIELD)
	marine["ai_retreat"] = retreat
	var urgent: bool = objective_unlocked(state) and int(state["capture_id"]) >= 0 and int(state["capture_id"]) != id and float(state["capture"]) >= CAPTURE_SECONDS * 0.35
	var capture: bool = objective_unlocked(state) and (urgent or not retreat)
	var mode: String = "capture"
	if retreat and not urgent:
		goal = FACILITY.spawn_position(int(marine["spawn"]))
		mode = "recover"
	elif not objective_unlocked(state):
		var lane: int = posmod(int(marine["spawn"]) + floori(float(state["elapsed"]) / 9.0), WALL_COUNT)
		goal = FACILITY.axis(lane) * 450.0
		mode = "patrol"
	if target_id >= 0 and not urgent and not retreat and not (capture and pos.length() <= CAPTURE_RADIUS * 0.65):
		var target: Dictionary = state["marines"][target_id]
		var away: Vector2 = (pos - (target["position"] as Vector2)).normalized()
		var tangent: Vector2 = away.orthogonal() * (1.0 if posmod(id, 2) == 0 else -1.0)
		var desired: Vector2 = (tangent * 0.8 + away * clampf((AI_ENGAGE_DISTANCE - best) / 85.0, -1.0, 1.0)).normalized()
		goal = pos + desired * 80.0
		mode = "engage"
	if not retreat and not urgent and target_id < 0 and (mode == "patrol" or pos.length() > CAPTURE_RADIUS * 2.0):
		var pickup_distance: float = 300.0 if mode == "patrol" else 140.0
		for pickup in state.get("equipment", []):
			var point: Vector2 = pickup["position"]
			if pos.distance_to(point) < pickup_distance and FACILITY.path_clear(state, pos, point):
				pickup_distance = pos.distance_to(point)
				goal = point
				mode = "equipment"
	var move: Vector2 = _facility_direction(state, marine, goal) if pos.distance_to(goal) > 10.0 else Vector2.ZERO
	var fire: bool = false
	if target_id >= 0 and not spawn_protected(state, marine):
		var target: Dictionary = state["marines"][target_id]
		var point: Vector2 = target["position"]
		var predicted: Vector2 = _ai_intercept(pos, point, target["velocity"], SHOT_SPEED * equipment_multiplier(marine, "projectile"))
		if FACILITY.path_clear(state, pos, predicted):
			point = predicted
		aim = (point - pos).normalized()
		var hit_distance: float = FACILITY.ray_distance(state, pos, aim, SHOT_SPEED * equipment_multiplier(marine, "projectile") * SHOT_LIFETIME)
		fire = true
		for other_id in state["marines"]:
			var other: Dictionary = state["marines"][other_id]
			if other_id == id or str(other["status"]) not in ["downed", "disqualified"]:
				continue
			var offset: Vector2 = other["position"] - pos
			if offset.dot(aim) > 0.0 and offset.dot(aim) < hit_distance and absf(offset.cross(aim)) < MARINE_RADIUS + 8.0:
				fire = false
				break
	var heat: float = float(marine["heat"])
	var heat_wait: bool = float(marine["overheat"]) > 0.0 or heat >= 78.0 or (bool(marine["ai_heat_wait"]) and heat > 35.0)
	marine["ai_heat_wait"] = heat_wait
	var dodge: bool = false
	if float(marine["dodge_cd"]) <= 0.0 and not (capture and pos.length() <= CAPTURE_RADIUS):
		for shot in state["shots"]:
			if int(shot["owner"]) == id:
				continue
			var direction: Vector2 = (shot["velocity"] as Vector2).normalized()
			var offset: Vector2 = pos - (shot["position"] as Vector2)
			if offset.dot(direction) > 0.0 and offset.dot(direction) < 100.0 and absf(offset.cross(direction)) < MARINE_RADIUS + 8.0 and FACILITY.path_clear(state, shot["position"], pos):
				for candidate in [direction.orthogonal(), -direction.orthogonal()]:
					if move_marine(state, id, pos, candidate * 70.0).distance_to(pos) >= 30.0:
						move = candidate
						dodge = true
						break
				break
	if not dodge and not move.is_zero_approx():
		# Automatic doors open before reaching the contact plane. Only
		# probe alternate headings when the immediate step is obstructed.
		if move_marine(state, id, pos, move * 12.0).distance_to(pos) < 6.0:
			move = _steer_ai(state, id, pos, move)
	var can_shoot: bool = fire and not dodge and (not heat_wait or urgent)
	var charge_goal: float = 0.10 if urgent or best < 150.0 or heat > 45.0 else CHARGE_SECONDS
	var hold: bool = can_shoot and (float(marine["charge"]) < charge_goal if bool(marine["trigger_held"]) else float(marine["shot_cd"]) <= charge_goal)
	marine["ai_mode"] = mode
	return {"movement": move, "aim": aim, "fire": hold, "cancel_fire": not can_shoot, "capture": capture, "reload": false, "dodge": dodge}

static func _ai_intercept(origin: Vector2, target: Vector2, velocity: Vector2, projectile_speed: float = SHOT_SPEED) -> Vector2:
	var time: float = minf(0.5, origin.distance_to(target) / projectile_speed)
	for i in range(2):
		var estimate: Vector2 = target + (velocity * time).limit_length(80.0)
		time = minf(0.5, origin.distance_to(estimate) / projectile_speed)
	return target + (velocity * time).limit_length(80.0)

# Choose a legal firing/shelter position relative to actual moving cover.
# Score distance, exposure, crowding and a small preference for the last post.
# No expensive path search: the existing shared steering handles local routing.
static func _ai_cover_goal(state: Dictionary, id: int, pos: Vector2, threat: Vector2, hide: bool) -> Vector2:
	var marine: Dictionary = state["marines"][id]
	var best_point := Vector2(INF, INF)
	var best_index: int = -1
	var best_score: float = INF
	for index in range(COVER_COUNT):
		if not cover_solid(state, index):
			continue
		var center: Vector2 = cover_position(state, index)
		var away: Vector2 = (center - threat).normalized()
		if away == Vector2.ZERO or center.distance_to(threat) < 60.0 or center.distance_to(pos) > AI_COVER_REACH:
			continue
		var clearance: float = cover_radius(index) + MARINE_RADIUS + 12.0
		var tangent: Vector2 = away.rotated(PI * 0.5)
		# Peek far enough sideways for the target ray to pass the post.
		for side in ([1.0] if hide else [-1.0, 1.0]):
			var point: Vector2 = center + away * clearance if hide else center + away * (clearance * 0.25) + tangent * side * (clearance + 14.0)
			if wall_support(point) > float(state["half"]) - MARINE_RADIUS - 5.0 or point.length() < CAPTURE_RADIUS + 20.0:
				continue
			var clear: bool = true
			for other_index in range(COVER_COUNT):
				if other_index != index and cover_solid(state, other_index) and point.distance_to(cover_position(state, other_index)) < cover_radius(other_index) + MARINE_RADIUS + 5.0:
					clear = false
					break
			if not clear:
				continue
			var score: float = pos.distance_to(point) + absf(point.distance_to(threat) - AI_ENGAGE_DISTANCE) * 0.25
			if index == int(marine["ai_cover"]):
				score -= 30.0
			var preferred_side: float = 1.0 if posmod(id, 2) == 0 else -1.0
			if side != preferred_side:
				score += 8.0
			for other_id in state["marines"]:
				var other: Dictionary = state["marines"][other_id]
				if other_id != id and active(other):
					var separation: float = point.distance_to(other["position"])
					score += maxf(0.0, 95.0 - separation) * 1.8
			if score < best_score:
				best_score = score
				best_point = point
				best_index = index
	marine["ai_cover"] = best_index
	return best_point

static func _safe_recharge_pad(state: Dictionary, pos: Vector2, threat: Vector2) -> int:
	if not recharge_pads_active(state):
		return -1
	var best: int = -1
	var closest: float = 155.0 * 155.0
	for index in range(WALL_COUNT):
		var point: Vector2 = recharge_pad_position(index)
		var distance: float = pos.distance_squared_to(point)
		if distance < closest and point.distance_to(threat) >= maxf(110.0, pos.distance_to(threat) - 15.0):
			closest = distance
			best = index
	return best

static func _steer_ai(state: Dictionary, id: int, pos: Vector2, desired: Vector2) -> Vector2:
	if desired.length_squared() < 0.001:
		return Vector2.ZERO
	var best: Vector2 = Vector2.ZERO
	var best_score: float = -INF
	for angle in [0.0, PI / 4.0, -PI / 4.0, PI / 2.0, -PI / 2.0, PI * 0.75, -PI * 0.75]:
		var candidate: Vector2 = desired.rotated(angle)
		var displacement: Vector2 = move_marine(state, id, pos, candidate * 35.0) - pos
		var score: float = displacement.dot(desired) + displacement.length() * 0.45 - absf(angle) * 2.0
		if score > best_score:
			best_score = score
			best = candidate
	return best

# Facility equipment is round-local and collected only by active contestants.
const EQUIPMENT_TYPES: Array[String] = ["damage", "speed", "cooling", "shield", "dodge", "projectile", "charge"]
const EQUIPMENT_INTERVAL: float = 20.0
const EQUIPMENT_RADIUS: float = 24.0

static func equipment_multiplier(marine: Dictionary, kind: String) -> float:
	var upgrades: Array = marine.get("upgrades", [])
	return 1.0 + 0.10 * float(upgrades.count(kind))

static func _drop_equipment(state: Dictionary, marine: Dictionary) -> void:
	var upgrades: Array = marine.get("upgrades", [])
	if upgrades.is_empty():
		return
	var index: int = randi_range(0, upgrades.size() - 1)
	var kind: String = upgrades.pop_at(index)
	marine["shield"] = minf(float(marine["shield"]), max_shield(marine))
	state["equipment"].append({"kind": kind, "position": marine["position"], "slot": -1})

static func _step_equipment(state: Dictionary) -> void:
	var pickups: Array = state["equipment"]
	var wave: int = floori(float(state["elapsed"]) / EQUIPMENT_INTERVAL)
	if wave > int(state["equipment_wave"]):
		state["equipment_wave"] = wave
		for slot in range(WALL_COUNT):
			var occupied: bool = false
			for pickup in pickups:
				if int(pickup["slot"]) == slot:
					occupied = true
					break
			if not occupied:
				pickups.append({"kind": EQUIPMENT_TYPES[randi_range(0, EQUIPMENT_TYPES.size() - 1)], "position": FACILITY.axis(slot) * 450.0, "slot": slot})
	for index in range(pickups.size() - 1, -1, -1):
		var pickup: Dictionary = pickups[index]
		var winner: int = -1
		var nearest: float = EQUIPMENT_RADIUS
		for id in state["marines"]:
			var marine: Dictionary = state["marines"][id]
			if not active(marine) or spawn_protected(state, marine):
				continue
			var pos: Vector2 = marine["position"]
			var point: Vector2 = pickup["position"]
			var distance: float = pos.distance_to(point)
			if distance <= nearest and FACILITY.path_clear(state, pos, point):
				if distance < nearest or winner < 0 or int(id) < winner:
					winner = int(id)
					nearest = distance
		if winner >= 0:
			state["marines"][winner]["upgrades"].append(pickup["kind"])
			if pickup["kind"] == "shield":
				state["marines"][winner]["shield"] = minf(max_shield(state["marines"][winner]), float(state["marines"][winner]["shield"]) + MAX_SHIELD * 0.10)
			pickups.remove_at(index)

# Public roster identity is retained, but hidden combatants have no live pose.
static func visible_to(state: Dictionary, viewer: int, point: Vector2) -> bool:
	if not facility_enabled(state) or state.get("phase") != "playing":
		return true
	var own: Dictionary = state["marines"].get(viewer, {})
	if own.is_empty() or str(own["status"]) in ["dead", "exited"]:
		return true
	return FACILITY.path_clear(state, own["position"], point)

static func snapshot_for(state: Dictionary, viewer: int) -> Dictionary:
	if not facility_enabled(state) or state.get("phase") != "playing":
		return state
	var result: Dictionary = state.duplicate(true)
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		if id == viewer or visible_to(state, viewer, marine["position"]):
			continue
		var hidden: Dictionary = result["marines"][id]
		hidden["hidden"] = true
		for key in ["position", "velocity", "aim", "exit_dir", "dodge_dir"]:
			hidden[key] = Vector2.ZERO
		hidden["nav_route"] = PackedVector2Array()
		hidden["nav_goal"] = Vector2.ZERO
		hidden["upgrades"] = []
		for key in ["charge", "heat", "overheat", "shots_fired", "last_shot_charge"]:
			hidden[key] = 0
	for key in ["shots", "equipment", "impacts"]:
		var entries: Array = result.get(key, [])
		for i in range(entries.size() - 1, -1, -1):
			var point: Vector2 = entries[i]["point"] if key == "impacts" else entries[i]["position"]
			if not visible_to(state, viewer, point):
				entries.remove_at(i)
	return result

static func max_shield(marine: Dictionary) -> float:
	return MAX_SHIELD * equipment_multiplier(marine, "shield")
