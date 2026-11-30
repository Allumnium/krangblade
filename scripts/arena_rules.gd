extends RefCounted
## Authoritative standalone contest, no scene, audio, RPC or RTS dependencies.
const LOBBY = preload("res://scripts/lobby_rules.gd")
const START_HALF: float = 480.0
const END_HALF: float = 100.0
const ROUND_SECONDS: float = 90.0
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
const MAGAZINE: int = 8
const RELOAD_SECONDS: float = 1.2
const SHIELD_DELAY: float = 4.0
const SHIELD_REGEN: float = 12.0
const MAX_SHOTS: int = 96

static func create(roster: Dictionary, prepare_seconds: float, countdown_seconds: float) -> Dictionary:
	var state: Dictionary = {"phase": "prepare", "phase_left": prepare_seconds, "countdown_seconds": countdown_seconds, "elapsed": 0.0, "half": START_HALF, "marines": {}, "shots": [], "capture_id": -1, "capture": 0.0, "winner": -1, "result_time": 0.0, "sequence": 0, "events": []}
	var ids: Array[int] = LOBBY.ordered_peers(roster)
	for i in range(ids.size()):
		var id: int = ids[i]
		var position: Vector2 = Vector2.RIGHT.rotated(TAU * float(i) / float(ids.size())) * START_HALF * 0.73
		state["marines"][id] = {"position": position, "aim": -position.normalized(), "hp": MAX_HP, "shield": MAX_SHIELD, "status": "active", "ai": bool(roster[id].get("ai", false)), "name": str(roster[id].get("name", "Marine")), "color": int(roster[id].get("color", 1)), "ammo": MAGAZINE, "reload": 0.0, "shot_cd": 0.0, "dodge": 0.0, "dodge_cd": 0.0, "dodge_dir": Vector2.ZERO, "damage_age": SHIELD_DELAY, "exit_dir": Vector2.ZERO, "foul": 0}
	_emit(state, "round_prepare")
	return state

static func _emit(state: Dictionary, kind: String) -> void:
	state["sequence"] = int(state["sequence"]) + 1
	var events: Array = state["events"]
	events.append({"sequence": state["sequence"], "kind": kind})
	if events.size() > 48:
		events.pop_front()

static func active(marine: Dictionary) -> bool:
	return str(marine.get("status", "")) == "active"

static func disconnect_marine(state: Dictionary, id: int) -> void:
	if state.get("marines", {}).has(id):
		state["marines"][id]["status"] = "exited"
		if int(state["capture_id"]) == id:
			_reset_capture(state)

static func _reset_capture(state: Dictionary) -> void:
	state["capture_id"] = -1
	state["capture"] = 0.0

static func _finish(state: Dictionary, winner: int) -> void:
	state["phase"] = "finished"
	state["winner"] = winner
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
	state["elapsed"] = float(state["elapsed"]) + dt
	state["half"] = lerpf(START_HALF, END_HALF, clampf((float(state["elapsed"]) - 8.0) / (ROUND_SECONDS - 18.0), 0.0, 1.0))
	var marines: Dictionary = state["marines"]
	var controls: Dictionary = {}
	for id in marines:
		var marine: Dictionary = marines[id]
		if active(marine):
			controls[id] = _ai_controls(state, id) if bool(marine["ai"]) else inputs.get(id, {})
			_step_marine(state, id, controls[id], dt)
		else:
			_step_exit(marine, float(state["half"]), dt)
	_step_shots(state, dt)
	_step_capture(state, controls, dt)
	if state["phase"] == "playing" and float(state["elapsed"]) >= ROUND_SECONDS:
		_finish(state, -1)

static func _step_marine(state: Dictionary, id: int, control: Dictionary, dt: float) -> void:
	var marine: Dictionary = state["marines"][id]
	for timer in ["shot_cd", "dodge", "dodge_cd", "reload"]:
		marine[timer] = maxf(0.0, float(marine[timer]) - dt)
	marine["damage_age"] = float(marine["damage_age"]) + dt
	if float(marine["damage_age"]) >= SHIELD_DELAY:
		marine["shield"] = minf(MAX_SHIELD, float(marine["shield"]) + SHIELD_REGEN * dt)
	var move: Vector2 = control.get("movement", Vector2.ZERO)
	var aim: Vector2 = control.get("aim", Vector2.ZERO)
	if aim.length_squared() > 0.01:
		marine["aim"] = aim.normalized()
	if bool(control.get("dodge", false)) and float(marine["dodge_cd"]) <= 0.0:
		marine["dodge"] = DODGE_DURATION
		marine["dodge_cd"] = DODGE_COOLDOWN
		marine["dodge_dir"] = move.normalized() if move.length_squared() > 0.01 else marine["aim"]
	var dodging: bool = float(marine["dodge"]) > 0.0
	var velocity: Vector2 = marine["dodge_dir"] * DODGE_SPEED if dodging else move.limit_length(1.0) * MOVE_SPEED
	marine["position"] = clamp_marine_position(marine["position"] + velocity * dt, float(state["half"]))
	# Unlimited plasma ammunition for the current prototype. Reloading can be restored later.
	if not dodging and bool(control.get("fire", false)) and float(marine["shot_cd"]) <= 0.0 and state["shots"].size() < MAX_SHOTS:
		marine["shot_cd"] = SHOT_INTERVAL
		state["shots"].append({"owner": id, "position": marine["position"] + marine["aim"] * MUZZLE_OFFSET, "velocity": marine["aim"] * SHOT_SPEED, "life": SHOT_LIFETIME})

static func clamp_marine_position(pos: Vector2, half: float) -> Vector2:
	var bound: float = maxf(0.0, half - MARINE_RADIUS)
	return pos.clamp(-Vector2.ONE * bound, Vector2.ONE * bound)

# Read-only ray query for the aim sight. Does not select or redirect shots.
static func aim_end(state: Dictionary, shooter: int, origin: Vector2, direction: Vector2) -> Vector2:
	if direction.length_squared() < 0.001:
		return origin
	var heading: Vector2 = direction.normalized()
	var distance: float = SHOT_SPEED * SHOT_LIFETIME
	var half: float = float(state["half"])
	for axis in range(2):
		if absf(heading[axis]) > 0.0001:
			var edge: float = signf(heading[axis]) * half
			distance = minf(distance, maxf(0.0, (edge - origin[axis]) / heading[axis]))
	for id in state["marines"]:
		var target: Dictionary = state["marines"][id]
		if id == shooter or str(target["status"]) in ["dead", "exited"] or float(target["dodge"]) > 0.0:
			continue
		var offset: Vector2 = target["position"] - origin
		var along: float = offset.dot(heading)
		var lateral_sq: float = offset.length_squared() - along * along
		var radius_sq: float = pow(MARINE_RADIUS + 4.0, 2.0)
		if along >= 0.0 and lateral_sq <= radius_sq:
			distance = minf(distance, maxf(0.0, along - sqrt(maxf(0.0, radius_sq - lateral_sq))))
	return origin + heading * distance

static func _step_exit(marine: Dictionary, half: float, dt: float) -> void:
	if str(marine["status"]) in ["dead", "exited"]:
		return
	var pos: Vector2 = marine["position"]
	var direction: Vector2 = marine["exit_dir"]
	if direction == Vector2.ZERO and maxf(absf(pos.x), absf(pos.y)) >= half - MARINE_RADIUS:
		direction = Vector2(signf(pos.x), 0.0) if absf(pos.x) >= absf(pos.y) else Vector2(0.0, signf(pos.y))
		marine["exit_dir"] = direction
	if direction != Vector2.ZERO:
		marine["position"] = pos + direction * MOVE_SPEED * dt
		var next_pos: Vector2 = marine["position"]
		if maxf(absf(next_pos.x), absf(next_pos.y)) >= half + 55.0:
			marine["status"] = "exited"

static func _step_shots(state: Dictionary, dt: float) -> void:
	var shots: Array = state["shots"]
	var marines: Dictionary = state["marines"]
	for i in range(shots.size() - 1, -1, -1):
		var shot: Dictionary = shots[i]
		var start: Vector2 = shot["position"]
		var end: Vector2 = start + shot["velocity"] * dt
		var closest: float = INF
		var victim: int = -1
		for id in marines:
			var marine: Dictionary = marines[id]
			if id == shot["owner"] or str(marine["status"]) in ["dead", "exited"] or float(marine["dodge"]) > 0.0:
				continue
			var center: Vector2 = marine["position"]
			var point: Vector2 = Geometry2D.get_closest_point_to_segment(center, start, end)
			var distance: float = start.distance_squared_to(point)
			if center.distance_squared_to(point) <= pow(MARINE_RADIUS + 4.0, 2.0) and distance < closest and _shot_in_arena(state, point):
				closest = distance
				victim = id
		if victim >= 0:
			apply_hit(state, int(shot["owner"]), victim, SHOT_DAMAGE)
			shots.remove_at(i)
			continue
		shot["position"] = end
		shot["life"] = float(shot["life"]) - dt
		if float(shot["life"]) <= 0.0 or not _shot_in_arena(state, end):
			shots.remove_at(i)

static func _shot_in_arena(state: Dictionary, pos: Vector2) -> bool:
	var half: float = float(state["half"])
	if maxf(absf(pos.x), absf(pos.y)) <= half:
		return true
	for marine in state["marines"].values():
		var direction: Vector2 = marine["exit_dir"]
		if direction == Vector2.ZERO or str(marine["status"]) in ["exited", "dead"]:
			continue
		var outward: float = pos.dot(direction)
		var across: float = absf((pos - (marine["position"] as Vector2)).cross(direction))
		if outward >= half and outward <= half + 60.0 and across < 24.0:
			return true
	return false

static func apply_hit(state: Dictionary, attacker: int, victim: int, damage: float) -> void:
	var marines: Dictionary = state["marines"]
	if attacker == victim or not marines.has(attacker) or not marines.has(victim) or damage <= 0.0:
		return
	var target: Dictionary = marines[victim]
	if str(target["status"]) in ["exited", "dead"] or float(target["dodge"]) > 0.0:
		return
	target["damage_age"] = 0.0
	if int(state["capture_id"]) == victim:
		_reset_capture(state)
	if active(target):
		target["shield"] = maxf(0.0, float(target["shield"]) - damage)
		if float(target["shield"]) <= 0.0:
			target["status"] = "downed"
			_emit(state, "marine_downed")
		return # Never overflow a shield-breaking hit into health.
	target["hp"] = maxf(0.0, float(target["hp"]) - damage)
	var severity: int = 3 if float(target["hp"]) <= 0.0 else (2 if float(target["hp"]) < MAX_HP * 0.5 else 1)
	var offender: Dictionary = marines[attacker]
	if severity > int(offender["foul"]):
		offender["foul"] = severity
		_emit(state, ["", "warning", "foul_play", "very_foul_play"][severity])
	if severity >= 2 and active(offender):
		offender["status"] = "disqualified"
		if int(state["capture_id"]) == attacker:
			_reset_capture(state)
	if severity == 3:
		target["status"] = "dead"

static func _step_capture(state: Dictionary, controls: Dictionary, dt: float) -> void:
	var candidates: Array[int] = []
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var pos: Vector2 = marine["position"]
		if active(marine) and pos.length() <= CAPTURE_RADIUS:
			candidates.append(id)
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
	state["capture"] = float(state["capture"]) + dt
	if float(state["capture"]) >= CAPTURE_SECONDS:
		_finish(state, id)

static func _ai_controls(state: Dictionary, id: int) -> Dictionary:
	var marine: Dictionary = state["marines"][id]
	var pos: Vector2 = marine["position"]
	var aim: Vector2 = marine["aim"]
	var closest: float = INF
	for other_id in state["marines"]:
		var other: Dictionary = state["marines"][other_id]
		if other_id == id or not active(other):
			continue
		var offset: Vector2 = other["position"] - pos
		if offset.length_squared() < closest:
			closest = offset.length_squared()
			aim = offset.normalized()
	var fire: bool = closest < 420.0 * 420.0
	# Avoid firing through a kneeling marine in the direction of the target.
	if fire:
		for other_id in state["marines"]:
			var other: Dictionary = state["marines"][other_id]
			if other_id == id or str(other["status"]) not in ["downed", "disqualified"]:
				continue
			var offset: Vector2 = other["position"] - pos
			if offset.dot(aim) > 0.0 and offset.length_squared() < closest and absf(offset.cross(aim)) < MARINE_RADIUS + 8.0:
				fire = false
				break
	var move: Vector2 = -pos.normalized() if pos.length() > CAPTURE_RADIUS * 0.55 else Vector2.ZERO
	if closest < 45.0 * 45.0:
		move = aim.rotated(PI * 0.5)
	return {"movement": move, "aim": aim, "fire": fire, "capture": true, "reload": false, "dodge": false}
