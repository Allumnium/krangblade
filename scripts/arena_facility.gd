extends RefCounted
## Shared fixed facility geometry. Stable segment IDs are also door IDs.
## All queries operate in world space; only the authority updates door state.
const HALF: float = 800.0
const SECTORS: int = 8
const WALL_WIDTH: float = 14.0
const DOOR_RANGE: float = 66.0
const DOOR_HALF: float = 48.0
const SPAWN_RADIUS: float = 670.0
const STATION_RADIUS: float = 38.0
const SAFE_RADIUS: float = 64.0
const ROUND_SECONDS: float = 300.0
const UNLOCK_SECONDS: float = 60.0
const NAV_CLEARANCE: float = 15.0
static var _segments: Array[Dictionary] = []
static var _nodes: PackedVector2Array = PackedVector2Array()
static var _edges: Array[PackedInt32Array] = []

static func axis(index: int) -> Vector2:
	return Vector2.RIGHT.rotated(TAU * float(posmod(index, SECTORS)) / float(SECTORS))

static func spawn_position(index: int) -> Vector2:
	return axis(index) * SPAWN_RADIUS

static func recovery_seconds(elapsed: float) -> float:
	return 5.0 + 2.0 * floorf(clampf(elapsed, 0.0, ROUND_SECONDS) / 60.0)

static func _add_wall(a: Vector2, b: Vector2, door: bool = false) -> void:
	var length: float = a.distance_to(b)
	var along: Vector2 = (b - a) / length
	_segments.append({"a": a, "b": b, "door": door, "center": (a + b) * 0.5, "length": length, "along": along, "across": along.orthogonal()})

static func segments() -> Array[Dictionary]:
	if not _segments.is_empty():
		return _segments
	for i in range(SECTORS):
		var n: Vector2 = axis(i)
		var tangent: Vector2 = n.orthogonal()
		var separator: Vector2 = n.rotated(PI / 8.0)
		_add_wall(separator * 225.0, separator * 385.0)
		_add_wall(separator * 475.0, separator * 750.0)
		# Offset the two doorways in opposite directions to break long
		# sightlines; open ring corridors connect all eight sectors.
		for j in range(2):
			var radius: float = 300.0 if j == 0 else 530.0
			var width: float = radius * tan(PI / 8.0)
			var offset: float = 38.0 if j == 0 else -38.0
			var center: Vector2 = n * radius
			var a: Vector2 = center + tangent * (offset - DOOR_HALF)
			var b: Vector2 = center + tangent * (offset + DOOR_HALF)
			_add_wall(center - tangent * width, a)
			_add_wall(a, b, true)
			_add_wall(b, center + tangent * width)
	return _segments

static func door_open(state: Dictionary, index: int) -> bool:
	return bool(state.get("facility_doors", {}).get(index, false))

static func update_doors(state: Dictionary) -> void:
	var opened: Dictionary = {}
	var walls: Array[Dictionary] = segments()
	for i in range(walls.size()):
		var wall: Dictionary = walls[i]
		if not bool(wall["door"]):
			continue
		var center: Vector2 = ((wall["a"] as Vector2) + (wall["b"] as Vector2)) * 0.5
		for marine in state["marines"].values():
			if str(marine["status"]) in ["dead", "exited"]:
				continue
			if center.distance_squared_to(marine["position"]) <= DOOR_RANGE * DOOR_RANGE:
				opened[i] = true
				break
	state["facility_doors"] = opened

# Ray against an oriented thick wall rectangle, optionally expanded by
# marine radius for conservative collision/navigation. Returns INF on miss.
static func _contact(origin: Vector2, heading: Vector2, limit: float, wall: Dictionary, clearance: float) -> float:
	var length: float = wall["length"]
	var width: float = WALL_WIDTH * 0.5 + clearance
	# Broad-phase avoids slab math for remote sectors.
	var reach: float = length * 0.5 + limit + width * 2.0
	if origin.distance_squared_to(wall["center"]) > reach * reach:
		return INF
	var offset: Vector2 = origin - (wall["a"] as Vector2)
	var axis_x: Vector2 = wall["along"]
	var axis_y: Vector2 = wall["across"]
	var low: float = 0.0
	var high: float = limit
	for i in range(2):
		var direction: Vector2 = axis_x if i == 0 else axis_y
		var p: float = offset.dot(direction)
		var d: float = heading.dot(direction)
		var min_edge: float = -clearance if i == 0 else -width
		var max_edge: float = length + clearance if i == 0 else width
		if absf(d) < 0.00001:
			if p < min_edge or p > max_edge:
				return INF
		else:
			var first: float = (min_edge - p) / d
			var last: float = (max_edge - p) / d
			low = maxf(low, minf(first, last))
			high = minf(high, maxf(first, last))
			if low > high:
				return INF
	return low

static func ray_distance(state: Dictionary, origin: Vector2, heading: Vector2, limit: float, clearance: float = 0.0, ignore_doors: bool = false) -> float:
	var walls: Array[Dictionary] = segments()
	var closest: float = limit
	for i in range(walls.size()):
		var wall: Dictionary = walls[i]
		if bool(wall["door"]) and (ignore_doors or door_open(state, i)):
			continue
		closest = minf(closest, _contact(origin, heading, closest, wall, clearance))
	return closest

static func path_clear(state: Dictionary, a: Vector2, b: Vector2, clearance: float = 0.0, ignore_doors: bool = false) -> bool:
	var distance: float = a.distance_to(b)
	if distance <= 0.001:
		return true
	return ray_distance(state, a, (b - a) / distance, distance, clearance, ignore_doors) >= distance - 0.001

static func movement_clear(state: Dictionary, a: Vector2, b: Vector2, radius: float) -> bool:
	if a.is_equal_approx(b):
		return true
	# Permit escape from a wall overlap, but never a deeper move into it.
	var walls: Array[Dictionary] = segments()
	var delta: Vector2 = b - a
	for i in range(walls.size()):
		var wall: Dictionary = walls[i]
		if bool(wall["door"]) and door_open(state, i):
			continue
		var hit: float = _contact(a, delta.normalized(), delta.length(), wall, radius)
		if hit >= delta.length() - 0.001:
			continue
		if hit <= 0.001:
			var start: Vector2 = wall["a"]
			var end: Vector2 = wall["b"]
			var old_distance: float = a.distance_to(Geometry2D.get_closest_point_to_segment(a, start, end))
			var new_distance: float = b.distance_to(Geometry2D.get_closest_point_to_segment(b, start, end))
			if new_distance > old_distance + 0.001:
				continue
		return false
	return true

static func _ensure_nav() -> void:
	if not _nodes.is_empty():
		return
	_nodes.append(Vector2.ZERO)
	for i in range(SECTORS):
		var n: Vector2 = axis(i)
		var tangent: Vector2 = n.orthogonal()
		for p in [Vector2(170, 0), Vector2(250, 38), Vector2(350, 38), Vector2(450, 0), Vector2(480, -38), Vector2(580, -38), Vector2(SPAWN_RADIUS, 0)]:
			_nodes.append(n * p.x + tangent * p.y)
	for i in range(_nodes.size()):
		var links := PackedInt32Array()
		for j in range(_nodes.size()):
			if i != j and _nodes[i].distance_squared_to(_nodes[j]) <= 340.0 * 340.0 and path_clear({}, _nodes[i], _nodes[j], NAV_CLEARANCE, true):
				links.append(j)
		_edges.append(links)

# Small deterministic waypoint Dijkstra. Doors are planned as open because
# they automatically open on approach; movement still respects actual state.
static func route(from: Vector2, to: Vector2) -> PackedVector2Array:
	if path_clear({}, from, to, NAV_CLEARANCE, true):
		return PackedVector2Array([to])
	_ensure_nav()
	var size: int = _nodes.size()
	var costs := PackedFloat32Array()
	costs.resize(size)
	costs.fill(INF)
	var parent := PackedInt32Array()
	parent.resize(size)
	parent.fill(-1)
	var closed := PackedByteArray()
	closed.resize(size)
	for i in range(size):
		if path_clear({}, from, _nodes[i], NAV_CLEARANCE, true):
			costs[i] = from.distance_to(_nodes[i])
	var best: int = -1
	var best_cost: float = INF
	for _step in range(size):
		var current: int = -1
		var low: float = INF
		for i in range(size):
			if closed[i] == 0 and costs[i] < low:
				current = i
				low = costs[i]
		if current < 0 or low >= best_cost:
			break
		closed[current] = 1
		if path_clear({}, _nodes[current], to, NAV_CLEARANCE, true):
			var total: float = low + _nodes[current].distance_to(to)
			if total < best_cost:
				best = current
				best_cost = total
		for next in _edges[current]:
			var candidate: float = low + _nodes[current].distance_to(_nodes[next])
			if candidate < costs[next]:
				costs[next] = candidate
				parent[next] = current
	if best < 0:
		return PackedVector2Array()
	var result := PackedVector2Array([to])
	while best >= 0:
		result.insert(0, _nodes[best])
		best = parent[best]
	return result
