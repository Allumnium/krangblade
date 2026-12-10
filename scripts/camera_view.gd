extends RefCounted
## Client camera state and world/screen projection. No node or selection dependencies.
## View geometry is supplied by the match controller, preserving HUD framing.
const KEYBOARD_PAN_SPEED: float = 420.0
const MIN_ZOOM: float = 1.0 / 1.10
const MAP_EDGE_MARGIN: float = 0.05
const FIGHTER_HULL_LENGTH: float = 22.0
const CLOSEUP_SCREEN_FRACTION: float = 0.3
const SHIP_WORLD_SCALE: float = 1.5

var zoom: float = 1.0
var world: Vector2 = Vector2.INF
var follow_ship_id: int = -1
var follow_structure: Dictionary = {}
var following: bool = false:
	set(value):
		following = value
		if not value:
			follow_ship_id = -1
			follow_structure.clear()

func reset() -> void:
	following = false
	zoom = 1.0
	world = Vector2.INF

func fit(projection_size: Vector2, map_size: Vector2) -> float:
	var area: Vector2 = projection_size - Vector2(24, 52)
	return maxf(0.0001, minf(area.x / map_size.x, area.y / map_size.y))

func world_center(map_size: Vector2) -> Vector2:
	return world if world.is_finite() else map_size * 0.5

# Constrain the camera center, not the viewport edges. The visible
# rectangle can extend outside the playable map at any zoom level.
func set_world_center(point: Vector2, _projection_size: Vector2, map_size: Vector2) -> void:
	if not point.is_finite():
		return
	var extent: Vector2 = map_size.max(Vector2.ONE)
	var margin: Vector2 = extent * MAP_EDGE_MARGIN
	world = point.clamp(-margin, extent + margin)

func constrain(projection_size: Vector2, map_size: Vector2) -> void:
	if world.is_finite():
		set_world_center(world, projection_size, map_size)

func screen_point(point: Vector2, projection_size: Vector2, map_size: Vector2) -> Vector2:
	return projection_size * 0.5 + (point - world_center(map_size)) * fit(projection_size, map_size) * zoom

func world_point(point: Vector2, projection_size: Vector2, map_size: Vector2) -> Vector2:
	return world_center(map_size) + (point - projection_size * 0.5) / (fit(projection_size, map_size) * zoom)

static func ship_art_scale(projection_fit: float, camera_zoom: float) -> float:
	return SHIP_WORLD_SCALE * projection_fit * camera_zoom

func max_zoom(viewport_width: float, projection_size: Vector2, map_size: Vector2) -> float:
	# Limit the fighter close-up to 30% of the viewport width.
	var target_scale: float = viewport_width * CLOSEUP_SCREEN_FRACTION / FIGHTER_HULL_LENGTH
	return maxf(MIN_ZOOM * 1.01, target_scale / ship_art_scale(fit(projection_size, map_size), 1.0))

func zoom_at(point: Vector2, direction: float, viewport_width: float, projection_size: Vector2, map_size: Vector2) -> void:
	var anchor: Vector2 = projection_size * 0.5 if following else point
	var anchored_world: Vector2 = world_point(anchor, projection_size, map_size)
	var maximum: float = max_zoom(viewport_width, projection_size, map_size)
	# Reversible log-space steps become finer near the close-up limit.
	var log_span: float = log(maximum / MIN_ZOOM)
	var log_zoom: float = log(zoom / MIN_ZOOM)
	var rate: float = (0.25 - 0.06) / log_span
	var limit: float = 0.25 / rate
	var next_log: float = limit - (limit - log_zoom) * exp(-rate * direction)
	zoom = clampf(MIN_ZOOM * exp(next_log), MIN_ZOOM, maximum)
	set_world_center(anchored_world - (anchor - projection_size * 0.5) / (fit(projection_size, map_size) * zoom), projection_size, map_size)

func toggle_quick_zoom(point: Vector2, viewport_width: float, projection_size: Vector2, map_size: Vector2) -> void:
	var maximum: float = max_zoom(viewport_width, projection_size, map_size)
	# Split the logarithmic zoom range at its geometric midpoint.
	if zoom >= sqrt(MIN_ZOOM * maximum):
		zoom = MIN_ZOOM
		set_world_center(map_size * 0.5, projection_size, map_size)
	else:
		var target: Vector2 = world_point(point, projection_size, map_size)
		zoom = maximum
		set_world_center(target, projection_size, map_size)
	following = false

func pan(direction: Vector2, delta: float, projection_size: Vector2, map_size: Vector2) -> void:
	following = false
	set_world_center(world_center(map_size) + direction * KEYBOARD_PAN_SPEED * delta / (fit(projection_size, map_size) * zoom), projection_size, map_size)

func bounds_zoom(bounds: Rect2, viewport_width: float, projection_size: Vector2, map_size: Vector2) -> float:
	var available: Vector2 = projection_size * 0.78
	var extent: Vector2 = bounds.size.max(Vector2.ONE)
	return clampf(minf(available.x / extent.x, available.y / extent.y) / fit(projection_size, map_size), MIN_ZOOM, max_zoom(viewport_width, projection_size, map_size))
