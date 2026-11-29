extends RefCounted
## Pure motion primitives. The existing navigation remains authoritative;
## these helpers do not move a hull or introduce a separate physics world.
const REVERSE_RATIOS: Array[float] = [0.50, 0.35, 0.25]
const STRAFE_RATIOS: Array[float] = [0.60, 0.40, 0.25]
const TURN_DEGREES: Array[float] = [180.0, 90.0, 45.0]
const TURN_ACCEL_DEGREES: Array[float] = [360.0, 120.0, 30.0]
const ACCEL_TIMES: Array[float] = [0.5, 1.0, 2.0]
const BRAKE_FACTOR: float = 1.5

static func profile(size_class: int, forward: float) -> Dictionary:
	var i: int = clampi(size_class, 1, 3) - 1
	var accel: float = maxf(0.0, forward) / ACCEL_TIMES[i]
	return {"forward": forward, "reverse": forward * REVERSE_RATIOS[i], "strafe": forward * STRAFE_RATIOS[i], "acceleration": accel, "braking": accel * BRAKE_FACTOR, "turn_speed": deg_to_rad(TURN_DEGREES[i]), "turn_acceleration": deg_to_rad(TURN_ACCEL_DEGREES[i])}

static func facing(previous: Vector2, displacement: Vector2, desired: Vector2 = Vector2.ZERO) -> Vector2:
	if not desired.is_zero_approx():
		return desired.normalized()
	if not displacement.is_zero_approx():
		return displacement.normalized()
	return previous

static func angular_delta(previous: Vector2, current: Vector2) -> float:
	if previous.is_zero_approx() or current.is_zero_approx():
		return 0.0
	return previous.angle_to(current)

static func stopping_distance(speed: float, braking: float) -> float:
	return speed * speed / (2.0 * braking) if braking > 0.0 else INF

static func safe_approach_speed(distance: float, braking: float, maximum: float) -> float:
	return minf(maximum, sqrt(2.0 * maxf(0.0, distance) * maxf(0.0, braking)))

# Brake relative to a receding destination, retaining ordinary stationary braking.
static func moving_approach_speed(distance: float, braking: float, maximum: float, target_speed: float) -> float:
	var carried: float = maxf(0.0, target_speed)
	return minf(maximum, sqrt(carried * carried + 2.0 * maxf(0.0, distance) * maxf(0.0, braking)))

# Signed shortest-path angular controller, in radians. Stop at the target
# without an overshoot step. This is pure groundwork; navigation has not
# yet switched to this controller.
static func angular_step(angle: float, angular_velocity: float, target: float, max_turn: float, angular_accel: float, dt: float) -> Vector2:
	if dt <= 0.0 or angular_accel <= 0.0 or max_turn <= 0.0:
		return Vector2(angle, angular_velocity)
	var error: float = wrapf(target - angle, -PI, PI)
	var desired: float = signf(error) * safe_approach_speed(absf(error), angular_accel, max_turn)
	var omega: float = clampf(move_toward(angular_velocity, desired, angular_accel * dt), -max_turn, max_turn)
	var step: float = omega * dt
	# Do not snap a hull rotating away from the target or truncate a
	# braking maneuver at high speed; bounded acceleration wins.
	if absf(error) <= 0.0001 and absf(omega) <= angular_accel * dt:
		return Vector2(target, 0.0)
	if signf(step) == signf(error) and absf(step) >= absf(error) and absf(omega) <= angular_accel * dt:
		return Vector2(target, 0.0)
	return Vector2(wrapf(angle + step, -PI, PI), omega)

# Limit simultaneous forward/reverse and lateral components to an ellipse,
# preserving direction rather than granting a diagonal speed bonus.
static func directional_limit(velocity: Vector2, axis: Vector2, forward: float, reverse: float, strafe: float) -> Vector2:
	if axis.is_zero_approx():
		return Vector2.ZERO
	var heading: Vector2 = axis.normalized()
	var longitudinal: float = velocity.dot(heading)
	var lateral: float = velocity.dot(heading.orthogonal())
	var along_limit: float = forward if longitudinal >= 0.0 else reverse
	if along_limit <= 0.0:
		longitudinal = 0.0
	if strafe <= 0.0:
		lateral = 0.0
	var ratio: float = Vector2(longitudinal / maxf(0.0001, along_limit), lateral / maxf(0.0001, strafe)).length()
	return (heading * longitudinal + heading.orthogonal() * lateral) / maxf(1.0, ratio)

# Accelerate a world-space vector toward the desired velocity. Braking
# uses the stronger counterthrust whenever speed falls or direction reverses.
static func linear_step(velocity: Vector2, desired: Vector2, acceleration: float, braking: float, dt: float) -> Vector2:
	if dt <= 0.0:
		return velocity
	var slowing: bool = desired.length_squared() < velocity.length_squared() or velocity.dot(desired) < 0.0
	return velocity.move_toward(desired, maxf(0.0, braking if slowing else acceleration) * dt)

# Forward flight loses speed continuously with angular misalignment, rather
# than switching to a tactical cap at a small angle. At 90 degrees the
# normal strafe limit applies, and at 180 degrees the reverse limit applies.
static func steering_speed_limit(direction: Vector2, axis: Vector2, forward: float, reverse: float, strafe: float) -> float:
	if direction.is_zero_approx() or axis.is_zero_approx():
		return 0.0
	var angle: float = absf(axis.angle_to(direction))
	if angle <= PI * 0.5:
		return lerpf(forward, strafe, angle / (PI * 0.5))
	return lerpf(strafe, reverse, (angle - PI * 0.5) / (PI * 0.5))
