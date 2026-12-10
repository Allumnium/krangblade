extends RefCounted
## Per-substep working set shared by the EconomyRules.step stages.
## Created and discarded inside one step call; never serialized.
const NATIVE_KERNELS = preload("res://scripts/combat_kernels.gd")

var profile: Dictionary = {}
var civilian_usec: int = 0
# Motion-only sleep fast path; diagnostics are not authoritative state.
var motion_sleep_enabled: bool = false
var motion_sleep_skips: int = 0
var direct_order_dispatches: int = 0
var deadline_schedule_enabled: bool = false
var persistent_avoidance_enabled: bool = false
var persistent_combat_enabled: bool = false
var persistent_logistics_enabled: bool = false

# Routing and civilian caches valid for this substep.
var graph: Dictionary = {}
var teams: Array[int] = []
var cache: Dictionary = {}
var budgets: Array = []

# Salvage and resource handoff indices built after combat.
var salvage_busy: Dictionary = {}
var salvage_cells: Dictionary = {}
var salvage_threats: Dictionary = {}
# Ordered survivor subsets built once after combat, before resource handoffs.
# Entries are live references; no membership changes before fleet allocation.
var handoff_receivers: Dictionary = {}
var handoff_miners: Array = []
var research_receivers: Dictionary = {}
var has_repairers: bool = false
var freighters: Array = []
var military_fleets: Dictionary = {}
var mining_receivers: Dictionary = {}
var mining_commitments: Dictionary = {}

# Formation and service lookups built before hull work.
var combat_positions: Dictionary = {}
var motion_headings: Dictionary = {}
var motion_velocities: Dictionary = {} # pre-movement target velocity snapshot
var idle_targets: Dictionary = {}
var coordinated: Dictionary = {}
var service_refs: Dictionary = {}
var ready_foundations: Array[Dictionary] = []
var guard_slots: Dictionary = {}
var guard_sweep_goals: Dictionary = {}
var guard_sweep_contacts: Dictionary = {}
var armada_trade: Dictionary = {} # per-substep shared trade movement intents
var armada_transit: Dictionary = {} # per-substep intermediate position-order waypoints
var damaged_cells: Dictionary = {}
# Frozen repair candidates only; target damage and friendliness stay live.
var repair_neighborhoods: Dictionary = {}

# Movement settlement inputs gathered during hull work.
var repaired_hulls: Dictionary = {}
var repair_parked: Dictionary = {}
var wander_candidates: Dictionary = {}

# Ordered mining queries share this scratch for one hull pass or one command.
class MiningDispatch:
	const NO_CLAIM := Vector2i(-1, -1)
	var fields_by_owner: Dictionary = {}
	var counts: Dictionary = {}
	var claims_by_hull: Dictionary = {}
	var claims_ready: bool = false

	static func claim_for(ship: Dictionary) -> Vector2i:
		if ship.get("kind", "") == "miner" and ship.get("mining_mode", "") in ["approach", "outbound", "mining"]:
			var field: int = int(ship.get("field", -1))
			var chunk: int = int(ship.get("chunk", -1))
			if field >= 0 and chunk >= 0:
				return Vector2i(field, chunk)
		return NO_CLAIM

	func begin_claims(ships: Array) -> void:
		if claims_ready:
			return
		claims_ready = true
		for ship in ships:
			if ship.get("kind", "") == "miner":
				refresh_claim(ship)

	func refresh_claim(ship: Dictionary) -> void:
		var id: int = int(ship.get("id", -1))
		var previous: Vector2i = claims_by_hull.get(id, NO_CLAIM)
		var current: Vector2i = claim_for(ship)
		if previous == current:
			return
		if previous != NO_CLAIM:
			var remaining: int = int(counts[previous]) - 1
			if remaining == 0:
				counts.erase(previous)
			else:
				counts[previous] = remaining
		if current == NO_CLAIM:
			claims_by_hull.erase(id)
		else:
			claims_by_hull[id] = current
			counts[current] = int(counts.get(current, 0)) + 1

# Field policy and geometry are shared by an owner's miners. Rock references
# stay live so the next hull sees depletion, and stock is read on each search.
class MiningField:
	var ore_by_resource: Dictionary = {}
	var entrances: Array[int] = []
	var anchors_by_origin: Dictionary = {}
	var depot_checked: bool = false
	var depot_position: Vector2 = Vector2.INF

class MiningOre:
	var chunks: Array[Dictionary] = []
	var claim_keys: Array[Vector2i] = []
	var points := PackedVector2Array()
	var lower := Vector2.INF
	var upper := -Vector2.INF
	var return_depot: Vector2 = Vector2.INF
	var return_costs := PackedFloat64Array()

	func add(chunk: Dictionary, field: int) -> void:
		var point: Vector2 = chunk["position"]
		chunks.append(chunk)
		claim_keys.append(Vector2i(field, int(chunk["id"])))
		points.append(point)
		lower = lower.min(point)
		upper = upper.max(point)

# Retain ordered bucket arrays while rebuilding the exact key-order view.
# The returned view is valid only until the next begin on this index.
class OrderedHullBuckets:
	var _retained: Dictionary = {}
	var _active: Dictionary = {}
	var _counts: Dictionary = {}

	func clear() -> void:
		_retained.clear()
		_active = {}
		_counts.clear()

	func begin() -> void:
		_active = {}
		_counts.clear()

	func append(key: Variant, hull: Variant) -> void:
		var slot: int = int(_counts.get(key, 0))
		if slot == 0:
			if not _retained.has(key):
				_retained[key] = []
			_active[key] = _retained[key]
		var bucket: Array = _active[key]
		if slot == bucket.size():
			bucket.append(hull)
		elif not is_same(bucket[slot], hull):
			bucket[slot] = hull
		_counts[key] = slot + 1

	# Ordered handoff entries wrap a live hull reference. Compare both
	# order and identity, not dictionary value equality.
	func append_ordered_hull(key: Variant, order: int, hull: Dictionary) -> void:
		var slot: int = int(_counts.get(key, 0))
		if slot == 0:
			if not _retained.has(key):
				_retained[key] = []
			_active[key] = _retained[key]
		var bucket: Array = _active[key]
		if slot == bucket.size():
			bucket.append([order, hull])
		else:
			var entry: Array = bucket[slot]
			if entry[0] != order or not is_same(entry[1], hull):
				bucket[slot] = [order, hull]
		_counts[key] = slot + 1

	func finish() -> Dictionary:
		for key in _retained.keys():
			var count: int = int(_counts.get(key, 0))
			if count == 0:
				_retained.erase(key)
			else:
				var bucket: Array = _retained[key]
				if bucket.size() != count:
					bucket.resize(count)
		return _active

# Timestamp-bucket calendar. Equal deadlines share a bucket; rescheduling
# replaces the old entry rather than accumulating stale heap nodes. Only
# inspect buckets when the earliest deadline changes or becomes due.
class DeadlineCalendar:
	var _by_key: Dictionary = {}
	var _buckets: Dictionary = {}
	var _earliest: float = INF
	var _dirty_minimum: bool = false

	func size() -> int:
		return _by_key.size()

	func clear() -> void:
		_by_key.clear()
		_buckets.clear()
		_earliest = INF
		_dirty_minimum = false

	func cancel(key: Variant) -> void:
		if not _by_key.has(key):
			return
		var old: float = float(_by_key[key])
		_by_key.erase(key)
		var bucket: Dictionary = _buckets[old]
		bucket.erase(key)
		if bucket.is_empty():
			_buckets.erase(old)
			if old == _earliest:
				_dirty_minimum = true

	func schedule(key: Variant, timestamp: float) -> void:
		if _by_key.has(key) and float(_by_key[key]) == timestamp:
			return
		cancel(key)
		_by_key[key] = timestamp
		if not _buckets.has(timestamp):
			_buckets[timestamp] = {}
		_buckets[timestamp][key] = true
		if timestamp < _earliest:
			_earliest = timestamp
			_dirty_minimum = false

	func _refresh_minimum() -> void:
		if not _dirty_minimum:
			return
		_earliest = INF
		for timestamp in _buckets:
			_earliest = minf(_earliest, float(timestamp))
		_dirty_minimum = false

	func take_due(now: float, lifetime: float = 0.0, strict_age: bool = false) -> Array:
		var due: Array = []
		_refresh_minimum()
		while not _buckets.is_empty():
			var ready: bool = now - _earliest > lifetime if strict_age else _earliest <= now
			if not ready:
				break
			var bucket: Dictionary = _buckets[_earliest]
			for key in bucket:
				due.append(key)
				_by_key.erase(key)
			_buckets.erase(_earliest)
			_dirty_minimum = true
			_refresh_minimum()
		return due

# Frozen contact workload. Dense slots follow the authoritative roster order;
# no entity Dictionary is read by the pair kernel. The owner reuses this
# buffer at the original separation/contact boundary and commits corrections
# through the existing movement rules. Never serialize or share across workers.
class ContactBatch:
	var ids := PackedInt64Array()
	var positions := PackedVector2Array()
	var previous := PackedVector2Array()
	var corrections := PackedVector2Array()
	var touched := PackedByteArray()
	var correction_order: Array[int] = []

	func begin(count: int) -> void:
		ids.resize(count)
		positions.resize(count)
		previous.resize(count)
		corrections.resize(count)
		touched.resize(count)

	func set_pose(slot: int, id: int, point: Vector2, before: Vector2) -> void:
		ids[slot] = id
		positions[slot] = point
		previous[slot] = before

	# Keep x/y cell and roster traversal order, including first-touch order.
	# Share candidate bucket lists for all slots in a cell; the bounding-box
	# check still uses each hull's exact position.
	func accumulate(cells: Dictionary, bounds: Dictionary, reach: float, epsilon: float) -> void:
		var backend: RefCounted = NATIVE_KERNELS.native_backend()
		if backend != null and backend.has_method("contact_batch"):
			var result: Array = backend.call("contact_batch", ids, positions, previous, cells, bounds, reach, epsilon)
			corrections = result[0]
			correction_order.assign(result[1])
			return
		accumulate_reference(cells, bounds, reach, epsilon)

	func accumulate_reference(cells: Dictionary, bounds: Dictionary, reach: float, epsilon: float) -> void:
		corrections.fill(Vector2.ZERO)
		touched.fill(0)
		correction_order.clear()
		var neighborhoods: Dictionary = {}
		var cutoff_squared: float = (reach - epsilon) * (reach - epsilon)
		var margin: float = maxf(0.001, cutoff_squared * 0.0001)
		for i in range(positions.size()):
			var pa: Vector2 = positions[i]
			var cell := Vector2i(floori(pa.x / reach), floori(pa.y / reach))
			if not neighborhoods.has(cell):
				var buckets: Array = []
				for x in range(-1, 2):
					for y in range(-1, 2):
						var key: Vector2i = cell + Vector2i(x, y)
						if bounds.has(key):
							buckets.append([bounds[key], cells[key]])
				neighborhoods[cell] = buckets
			for bucket in neighborhoods[cell]:
				var box: Rect2 = bucket[0]
				if pa.distance_squared_to(pa.clamp(box.position, box.end)) > cutoff_squared + margin:
					continue
				for j in bucket[1]:
					if int(j) <= i:
						continue
					var offset: Vector2 = pa - positions[j]
					if offset.length_squared() >= cutoff_squared:
						continue
					var distance: float = offset.length()
					var direction: Vector2
					if distance <= epsilon:
						var prior: Vector2 = previous[i] - previous[j]
						direction = prior.normalized().orthogonal() if prior.length_squared() > epsilon else Vector2.from_angle(float(posmod(ids[i] * 97 + ids[j] * 193, 360)) * PI / 180.0)
					else:
						direction = offset / distance
					var push: Vector2 = direction * (reach - distance) * 0.12
					if touched[i] == 0:
						touched[i] = 1
						correction_order.append(i)
					if touched[j] == 0:
						touched[j] = 1
						correction_order.append(int(j))
					corrections[i] += push
					corrections[j] -= push

# Frozen pre-movement poses and ordered dense-slot neighborhoods. Slots are
# valid only for this survivor roster/pass; IDs resolve coincident ties.
class SeparationBatch:
	var ids := PackedInt64Array()
	var positions := PackedVector2Array()
	var present := PackedByteArray()
	var _reach: float = 0.0
	var _reach_squared: float = 0.0
	var _index := OrderedHullBuckets.new()
	var _cells: Dictionary = {}
	var _neighborhoods: Dictionary = {}

	func begin(count: int, reach: float) -> void:
		ids.resize(count)
		positions.resize(count)
		present.resize(count)
		present.fill(0)
		_reach = reach
		_reach_squared = reach * reach
		_index.begin()
		_neighborhoods.clear()

	func append(slot: int, id: int, point: Vector2) -> void:
		ids[slot] = id
		positions[slot] = point
		present[slot] = 1
		_index.append(_cell(point), slot)

	func finish() -> void:
		_cells = _index.finish()

	func _cell(point: Vector2) -> Vector2i:
		return Vector2i(floori(point.x / _reach), floori(point.y / _reach))

	func neighbors(slot: int) -> PackedInt32Array:
		var cell: Vector2i = _cell(positions[slot])
		if not _neighborhoods.has(cell):
			var slots := PackedInt32Array()
			for x in range(-1, 2):
				for y in range(-1, 2):
					var key: Vector2i = cell + Vector2i(x, y)
					if _cells.has(key):
						for other in _cells[key]:
							slots.append(int(other))
			_neighborhoods[cell] = slots
		return _neighborhoods[cell]

	func native_forces(backend: RefCounted, active: PackedByteArray, epsilon: float) -> PackedVector2Array:
		return backend.call("separation_batch", ids, positions, active, _cells, _reach, epsilon)

	func force(slot: int, epsilon: float) -> Vector2:
		var before: Vector2 = positions[slot]
		var id: int = ids[slot]
		var result := Vector2.ZERO
		for other in neighbors(slot):
			if other == slot:
				continue
			var offset: Vector2 = before - positions[other]
			if offset.length_squared() >= _reach_squared:
				continue
			var distance: float = offset.length()
			var direction: Vector2
			if distance <= epsilon:
				var other_id: int = ids[other]
				var low: int = mini(id, other_id)
				var high: int = maxi(id, other_id)
				direction = Vector2.from_angle(float(posmod(low * 97 + high * 193, 360)) * PI / 180.0)
				if id > other_id:
					direction = -direction
			else:
				direction = offset / distance
			result += direction * (1.0 - distance / _reach)
		return result

# Frozen, capped steering candidates. The packed arrays are indexed by
# snapshot insertion order, not by stable entity ID. Rebuild membership at
# the original phase boundary and cache ordered neighbor slots per cell.
class AvoidanceBatch:
	var ids := PackedInt64Array()
	var positions := PackedVector2Array()
	var _index := OrderedHullBuckets.new()
	var _cells: Dictionary = {}
	var _neighborhoods: Dictionary = {}

	func refresh(source: Dictionary, width: float, cap: int) -> void:
		ids.resize(source.size())
		positions.resize(source.size())
		_index.begin()
		_neighborhoods.clear()
		var counts: Dictionary = {}
		var slot: int = 0
		for id in source:
			var point: Vector2 = source[id]
			var cell := Vector2i(floori(point.x / width), floori(point.y / width))
			var count: int = int(counts.get(cell, 0))
			if count >= cap:
				continue
			counts[cell] = count + 1
			ids[slot] = int(id)
			positions[slot] = point
			_index.append(cell, slot)
			slot += 1
		_cells = _index.finish()

	func neighbors(cell: Vector2i) -> PackedInt32Array:
		if _neighborhoods.has(cell):
			return _neighborhoods[cell]
		var slots := PackedInt32Array()
		for x in range(-1, 2):
			for y in range(-1, 2):
				var key: Vector2i = cell + Vector2i(x, y)
				if _cells.has(key):
					for slot in _cells[key]:
						slots.append(int(slot))
		if _neighborhoods.size() < 4096:
			_neighborhoods[cell] = slots
		return slots

	func clear_corridor(cell: Vector2i, id: int) -> bool:
		var slots: PackedInt32Array = neighbors(cell)
		return slots.is_empty() or (slots.size() == 1 and ids[slots[0]] == id)

	# Preserve first nearest tie and shared-endpoint exemptions. Reject a
	# candidate that cannot beat the current forward distance before doing
	# the cross product and endpoint distance calculation.
	func blocker(cell: Vector2i, id: int, before: Vector2, target: Vector2, axis: Vector2, lookahead: float, clearance: float, epsilon: float) -> Vector2:
		var slots: PackedInt32Array = neighbors(cell)
		if slots.is_empty() or (slots.size() == 1 and ids[slots[0]] == id):
			return Vector2.ZERO
		var backend: RefCounted = NATIVE_KERNELS.native_backend()
		if backend != null and backend.has_method("avoidance_blocker"):
			return backend.call("avoidance_blocker", ids, positions, slots, id, before, target, axis, lookahead, clearance, epsilon)
		return blocker_reference(slots, id, before, target, axis, lookahead, clearance, epsilon)

	func blocker_reference(slots: PackedInt32Array, id: int, before: Vector2, target: Vector2, axis: Vector2, lookahead: float, clearance: float, epsilon: float) -> Vector2:
		var nearest: float = INF
		var result := Vector2.ZERO
		var clearance_squared: float = clearance * clearance
		for slot in slots:
			if ids[slot] == id:
				continue
			var other: Vector2 = positions[slot]
			var offset: Vector2 = other - before
			var forward: float = offset.dot(axis)
			if forward <= epsilon or forward > lookahead or forward >= nearest:
				continue
			if absf(axis.cross(offset)) >= clearance or other.distance_squared_to(target) <= clearance_squared:
				continue
			if forward < nearest:
				nearest = forward
				result = offset
		return result
