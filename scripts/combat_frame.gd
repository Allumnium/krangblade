extends RefCounted
## Frozen combat snapshot shared by the EconomyRules combat phases.
## Built and consumed within a single _combat call; never stored or replicated.

# Hull and structure lookups (structures use negative target IDs).
var positions: Dictionary = {}
var by_id: Dictionary = {}
var team_by_id: Dictionary = {}
var health: Dictionary = {}
var yard_targets: Dictionary = {}
var station_targets: Dictionary = {}
var attachment_targets: Dictionary = {}

# Dense per-hull arrays indexed by hull_slots[id], in state["ships"] order.
var hull_slots: Dictionary = {}
var hull_positions := PackedVector2Array()
var hull_health := PackedFloat64Array()
var hull_teams := PackedInt32Array()
var previous_targets := PackedInt64Array()
var ship_sectors := PackedInt32Array()

# Spatial buckets: combat cells (LASER_RANGE) and physical sectors.
var cells: Dictionary = {}
var sectors: Dictionary = {}
var sector_teams: Dictionary = {}
# Conservative team occupancy envelopes for this combat snapshot only.
var activity_bounds: Dictionary = {}
var activity_hostile_bounds: Dictionary = {}
var activity_bounds_ready: bool = false

# Lazily filled per-team target caches.
var hostile_cache: Dictionary = {}
var positive_hostile_cache: Dictionary = {}
var sector_hostile_cache: Dictionary = {}
var laser_blocks: Dictionary = {}
# Ordered neighborhood views are read-only and last only this combat pass.
var laser_neighborhoods: Dictionary = {}
var structure_neighborhoods: Dictionary = {}
var missile_blocks: Dictionary = {}
var missile_neighborhoods: Dictionary = {}
var missile_splash_groups: Dictionary = {}
var pursuit_blocks: Dictionary = {}
var stance_cells: Dictionary = {}
var stance_cells_ready: bool = false
var stance_neighborhoods: Dictionary = {}
var stance_neighborhood_entries: int = 0
# Fine cells are built only when nearest-target or cloud-witness search needs them.
const TARGET_CELL_SIZE: float = 128.0
var target_cells: Dictionary = {}
var target_cells_ready: bool = false
var cloud_source_cells: Dictionary = {}
var cloud_source_cells_ready: bool = false
# Target and viewer team -> same-cloud witness result. Hull health is
# unchanged until damage settlement; live cloak checks are not cached.
var has_nebulae: bool = true
var cloud_witnesses: Dictionary = {}

# Simultaneous damage accumulation and lethal-hit attribution.
var damage: Dictionary = {}
var killed_by: Dictionary = {}

func sector_of(id: int) -> int:
	return ship_sectors[hull_slots[id]] if hull_slots.has(id) else -1

static func target_cell(point: Vector2) -> Vector2i:
	return Vector2i(floori(point.x / TARGET_CELL_SIZE), floori(point.y / TARGET_CELL_SIZE))

func index_target_cells() -> void:
	if target_cells_ready:
		return
	target_cells_ready = true
	for id in positions:
		var point: Vector2 = positions[id]
		if point.is_finite():
			var bucket: Array = target_cells.get_or_add(target_cell(point), [])
			bucket.append(id)

func nearby_target_cells(point: Vector2, radius: float) -> Array:
	index_target_cells()
	var center := target_cell(point)
	var reach: int = ceili(radius / TARGET_CELL_SIZE)
	var width: int = 2 * reach + 1
	var ordered: Array = []
	var limit: float = radius * radius
	if target_cells.size() <= width * width:
		for cell: Vector2i in target_cells:
			var distance: float = _target_cell_distance(cell, point)
			if distance <= limit:
				ordered.append([distance, target_cells[cell]])
	else:
		for x in range(center.x - reach, center.x + reach + 1):
			for y in range(center.y - reach, center.y + reach + 1):
				var cell := Vector2i(x, y)
				if target_cells.has(cell):
					var distance: float = _target_cell_distance(cell, point)
					if distance <= limit:
						ordered.append([distance, target_cells[cell]])
	ordered.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	return ordered

static func _target_cell_distance(cell: Vector2i, point: Vector2) -> float:
	var start := Vector2(cell) * TARGET_CELL_SIZE
	var end := start + Vector2.ONE * TARGET_CELL_SIZE
	return point.distance_squared_to(point.clamp(start, end))
