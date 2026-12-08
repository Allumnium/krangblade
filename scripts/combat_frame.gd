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
# Target and viewer team -> same-cloud witness result. Hull health is
# unchanged until damage settlement; live cloak checks are not cached.
var has_nebulae: bool = true
var cloud_witnesses: Dictionary = {}

# Simultaneous damage accumulation and lethal-hit attribution.
var damage: Dictionary = {}
var killed_by: Dictionary = {}

func sector_of(id: int) -> int:
	return ship_sectors[hull_slots[id]] if hull_slots.has(id) else -1
