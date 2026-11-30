extends RefCounted
## Client-only pose history. Arrival timestamps use a local monotonic clock.
const RULES = preload("res://scripts/arena_rules.gd")
const BUFFER_SECONDS: float = 0.10
const MAX_HISTORY: int = 12
const MAX_PENDING: int = 16
const MAX_REPLAY_SECONDS: float = 0.14
const MAX_LEAD: float = 32.0
var samples: Array[Dictionary] = []
var pending: Array[Dictionary] = []
var latest_elapsed: float = -1.0

func reset() -> void:
	samples.clear()
	pending.clear()
	latest_elapsed = -1.0

func observe(state: Dictionary, own_id: int, now: float) -> void:
	if state.get("phase", "") != "playing":
		reset()
		return
	var elapsed: float = float(state["elapsed"])
	if elapsed <= latest_elapsed:
		return
	latest_elapsed = elapsed
	var poses: Dictionary = {}
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		poses[id] = {"position": marine["position"], "status": marine["status"]}
	samples.append({"time": now, "poses": poses})
	while samples.size() > MAX_HISTORY:
		samples.pop_front()
	var own: Dictionary = state["marines"].get(own_id, {})
	var ack: int = int(own.get("input_ack", 0))
	while not pending.is_empty() and (int(pending[0]["sequence"]) <= ack or now - float(pending[0]["time"]) > MAX_REPLAY_SECONDS):
		pending.pop_front()
	if own.is_empty() or not RULES.active(own) or float(own["dodge"]) > 0.0:
		pending.clear()

func sent(sequence: int, movement: Vector2, now: float) -> void:
	if sequence <= 0:
		return
	pending.append({"sequence": sequence, "movement": movement, "time": now})
	while pending.size() > MAX_PENDING:
		pending.pop_front()

func remote_position(id: int, actual: Vector2, status: String, now: float) -> Vector2:
	if samples.is_empty():
		return actual
	var target: float = now - BUFFER_SECONDS
	while samples.size() > 2 and float(samples[1]["time"]) <= target:
		samples.pop_front()
	var older: Dictionary = samples[0]
	var newer: Dictionary = samples[0]
	for sample in samples:
		newer = sample
		if float(sample["time"]) >= target:
			break
		older = sample
	var a: Dictionary = older["poses"].get(id, {})
	var b: Dictionary = newer["poses"].get(id, {})
	if a.is_empty() or b.is_empty() or a["status"] != status or b["status"] != status:
		return actual
	var start: Vector2 = a["position"]
	var finish: Vector2 = b["position"]
	if start.distance_to(finish) > 100.0:
		return actual
	var span: float = float(newer["time"]) - float(older["time"])
	var weight: float = clampf((target - float(older["time"])) / span, 0.0, 1.0) if span > 0.0001 else 1.0
	return start.lerp(finish, weight)

# Held-state protocol, not deterministic fixed-tick command replay. Replay
# unacknowledged durations only for the visual position; the server advances
# its own latest input at the physics rate and never trusts client time.
func predicted_position(state: Dictionary, id: int, actual: Vector2, movement: Vector2, now: float, since_send: float) -> Vector2:
	var result: Vector2 = actual
	var remaining: float = MAX_REPLAY_SECONDS
	var speed: float = RULES.MOVE_SPEED * RULES.equipment_multiplier(state["marines"].get(id, {}), "speed")
	for i in range(pending.size()):
		var sample: Dictionary = pending[i]
		var start: float = maxf(float(sample["time"]), now - MAX_REPLAY_SECONDS)
		var finish: float = float(pending[i + 1]["time"]) if i + 1 < pending.size() else now
		var duration: float = clampf(finish - start, 0.0, remaining)
		if duration > 0.0:
			result = RULES.move_marine(state, id, result, (sample["movement"] as Vector2) * speed * duration)
			remaining -= duration
	if pending.is_empty():
		result = RULES.move_marine(state, id, result, movement * speed * minf(since_send, MAX_REPLAY_SECONDS))
	return RULES.move_marine(state, id, actual, (result - actual).limit_length(MAX_LEAD))
