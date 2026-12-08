extends RefCounted
## Per-match station and shipyard presentation, including construction and job overlays.
## Match owns selection, picking and visibility; authoritative rules own construction.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
const WORLD_RENDER_BATCHES = preload("res://scripts/world_render_batches.gd")
const COMMAND_CARD_UI = preload("res://scripts/command_card_ui.gd")

var map_canvas: Control
var world_batches: WORLD_RENDER_BATCHES
var hull_art: HULL_ART
var command_card_ui: COMMAND_CARD_UI
var screen_point: Callable
var station_radius: Callable
var job_icon: Callable
var draw_damage_bar: Callable
var shield_fraction: Callable
var ship_scale: Callable

func configure(canvas: Control, batches: WORLD_RENDER_BATCHES, art: HULL_ART, cards: COMMAND_CARD_UI, projection: Callable, radius_query: Callable, icon_query: Callable, damage_draw: Callable, shield_query: Callable, scale_query: Callable) -> void:
	map_canvas = canvas
	world_batches = batches
	hull_art = art
	command_card_ui = cards
	screen_point = projection
	station_radius = radius_query
	job_icon = icon_query
	draw_damage_bar = damage_draw
	shield_fraction = shield_query
	ship_scale = scale_query

const STATION_ROTATION_RATE: float = 0.008
const MODULE_DETAIL_SCALE: float = 0.3
const EMPTY_PORT_RADIUS: float = 11.0
const OVERVIEW_PORT_RADIUS: float = 9.0
const OVERVIEW_PORT_ICON_SIZE: float = 14.0
# Radial and tangential coordinates relative to each module's port.
const MODULE_OUTLINES = {
	"industry": [Vector2(1, 0.40), Vector2(0.55, 0.82), Vector2(-0.85, 0.82), Vector2(-1, 0), Vector2(-0.85, -0.82), Vector2(0.55, -0.82), Vector2(1, -0.40)],
	"agriculture": [Vector2(1, 0), Vector2(0.65, 0.68), Vector2(-0.55, 0.68), Vector2(-0.90, 0), Vector2(-0.55, -0.68), Vector2(0.65, -0.68)],
	"habitation": [Vector2(1, 0.25), Vector2(0.28, 0.95), Vector2(-0.48, 0.95), Vector2(-0.95, 0.30), Vector2(-0.95, -0.30), Vector2(-0.48, -0.95), Vector2(0.28, -0.95), Vector2(1, -0.25)],
	"warehouse": [Vector2(0.8, 0.8), Vector2(-0.8, 0.8), Vector2(-0.8, -0.8), Vector2(0.8, -0.8)],
	"laboratory": [Vector2(1.05, 0), Vector2(0.15, 0.80), Vector2(-0.85, 0.48), Vector2(-0.85, -0.48), Vector2(0.15, -0.80)],
	"fortification": [Vector2(1, 0.62), Vector2(0.13, 0.91), Vector2(-0.77, 0.47), Vector2(-1, 0), Vector2(-0.77, -0.47), Vector2(0.13, -0.91), Vector2(1, -0.62), Vector2(0.64, 0)],
}
static func station_angle(elapsed: float) -> float:
	return fposmod(elapsed * STATION_ROTATION_RATE, TAU)

static func port_visual_position(state: Dictionary, index: int, port: int, elapsed: float, attachment_variant: String = "") -> Vector2:
	var radius: float = HULL_ART.AUTHORED_ATTACHMENT_PORT_RADIUS if HULL_ART.has_authored_sprite(attachment_variant) else HULL_ART.STATION_PORT_RADIUS
	return ECONOMY.station_position(state, index, elapsed) + Vector2.from_angle(ECONOMY.station_port_angle(port, elapsed)) * radius

func _queue_port_connector(center: Vector2, port: Vector2, radius: float, scale: float, hull_extent: float) -> void:
	var from: Vector2 = HULL_ART.station_ring_point(center, port, radius)
	var to: Vector2 = port - center.direction_to(port) * hull_extent * 0.45
	world_batches.queue_station_connector(from, to, Color("#27343f"), maxf(2.0, scale * 8.0))
	world_batches.queue_station_connector(from, to, Color("#71838f"), maxf(1.0, scale * 3.0))

# Show current production lanes, not queued future yard work.
func _draw_station_jobs(system: Dictionary, center: Vector2, radius: float, tint: Color) -> void:
	if radius < 22.0 or not Rect2(Vector2.ZERO, map_canvas.size).grow(radius).has_point(center):
		return
	var jobs: Array = []
	var infrastructure: Dictionary = ECONOMY.station_construction_job(system)
	if not infrastructure.is_empty():
		jobs.append(infrastructure)
	if jobs.is_empty():
		return
	var columns: int = mini(2, jobs.size())
	var rows: int = ceili(float(jobs.size()) / float(columns))
	var cell: float = radius * (0.46 if jobs.size() == 1 else (0.30 if rows == 1 else 0.20))
	var gap: float = maxf(1.0, cell * 0.1)
	var step: float = cell + gap
	for i in range(jobs.size()):
		var job: Dictionary = jobs[i]
		var row: int = floori(float(i) / float(columns))
		var in_row: int = mini(columns, jobs.size() - row * columns)
		var point: Vector2 = center + Vector2((float(i % columns) - float(in_row - 1) * 0.5) * step, (float(row) - float(rows - 1) * 0.5) * step)
		var icon: Texture2D = job_icon.call(job, int(system["owner"]))
		var icon_size: float = cell * 0.82
		world_batches.queue_structure_icon(icon, Rect2(point - Vector2(icon_size * 0.5, cell * 0.5), Vector2.ONE * icon_size))
		var width: float = cell * 0.92
		var height: float = maxf(1.0, cell * 0.09)
		var bar := Rect2(point + Vector2(-width * 0.5, cell * 0.39), Vector2(width, height))
		var fraction: float = clampf(float(job["progress"]) / maxf(ECONOMY.EPS, float(job["work"])), 0.0, 1.0)
		map_canvas.draw_rect(bar, Color("#101a26"))
		map_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y)), tint.lightened(0.35))

# Preview lives only for the authoritative assembly, with no separate timer.
func draw_colony_transform(ship: Dictionary, point: Vector2, heading: Vector2, scale: float, tint: Color, elapsed: float) -> void:
	var fraction: float = clampf(float(ship["colony_transform_progress"]) / ECONOMY.COLONY_TRANSFORM_TIME, 0.0, 1.0)
	var u: float = smoothstep(0.0, 1.0, fraction)
	var radius: float = station_radius.call() * u
	if radius > 0.5:
		world_batches.queue_overview_hull(hull_art.hull_texture("station", tint, true), point, station_angle(elapsed), radius * HULL_ART.STATION_TEXTURE_EXTENT)
	var texture: Texture2D = hull_art.hull_texture("colony_ship", tint, true)
	var half: float = hull_art.texture_half_size("colony_ship")
	map_canvas.draw_set_transform(point, heading.angle(), Vector2.ONE * scale * lerpf(1.0, 0.35, u))
	map_canvas.draw_texture_rect(texture, Rect2(-half, -half, half * 2.0, half * 2.0), false, Color(1.0, 1.0, 1.0, 1.0 - u))
	map_canvas.draw_set_transform(Vector2.ZERO)

func draw_station(state: Dictionary, index: int, tint: Color, elapsed: float, spin_elapsed: float, building_selection_kind: String, selected_buildings: Dictionary) -> void:
	var system: Dictionary = state["planets"][index]
	if not ECONOMY.has_station(system):
		return
	var center: Vector2 = screen_point.call(ECONOMY.station_position(state, index, elapsed))
	var radius: float = station_radius.call()
	if not Rect2(Vector2.ZERO, map_canvas.size).grow(radius * HULL_ART.STATION_TEXTURE_EXTENT + 8.0).has_point(center):
		return
	var selected_station: bool = building_selection_kind == "station" and selected_buildings.has(Vector2i(index, 0))
	world_batches.queue_overview_hull(hull_art.hull_texture("station", tint, true), center, station_angle(spin_elapsed), radius * HULL_ART.STATION_TEXTURE_EXTENT)
	_draw_station_jobs(system, center, radius, tint)
	if selected_station:
		world_batches.draw_selection_ring(center, radius + 4.0)
	var hp: float = float(system["station"]["hp"]) / ECONOMY.station_max_hp(system)
	draw_damage_bar.call(center, radius, hp, shield_fraction.call(system["station"]))
	var shield: float = shield_fraction.call(system["station"])
	if shield > 0.0 and radius * HULL_ART.STATION_TEXTURE_EXTENT >= 3.0:
		var texture: Texture2D = hull_art.hull_texture("station", tint, true)
		world_batches.queue_overview_hull(hull_art.shield_texture("station", texture), center, station_angle(spin_elapsed), radius * HULL_ART.STATION_TEXTURE_EXTENT * HULL_ART.shield_extent_multiplier(), false, -1.0, shield, world_batches.shield_impact(system["station"], float(state["elapsed"])))

# Shared ship/site construction animation: a persistent blueprint, followed by
# the perimeter being traced and a progressively opaque hull fill.
static func draw_construction_shape(canvas: CanvasItem, hull: PackedVector2Array, progress: float, tint: Color, line_width: float) -> void:
	if hull.size() < 3:
		return
	var u: float = clampf(progress, 0.0, 1.0)
	var valid: bool = not Geometry2D.triangulate_polygon(hull).is_empty()
	if valid:
		canvas.draw_colored_polygon(hull, Color(tint, 0.12 + 0.70 * u))
	var outline: PackedVector2Array = hull.duplicate()
	outline.append(hull[0])
	canvas.draw_polyline(outline, Color(tint, 0.5), maxf(0.75, line_width), true)
	var edge_progress: float = u * 2.0 * float(hull.size())
	for k in range(mini(hull.size(), ceili(edge_progress))):
		var a: Vector2 = hull[k]
		var b: Vector2 = hull[(k + 1) % hull.size()]
		canvas.draw_line(a, a.lerp(b, clampf(edge_progress - float(k), 0.0, 1.0)), tint, maxf(0.75, line_width), true)

static func wall_field_width(scale: float) -> float:
	return maxf(3.0, scale * 28.0)

static func wall_node_axis(first: Vector2, second: Vector2 = Vector2.ZERO) -> Vector2:
	if first.is_zero_approx():
		return Vector2.RIGHT if second.is_zero_approx() else second
	# The ports are symmetric. Average the segment axes, not two outward
	# rays that cancel on a straight wall.
	return (first - second if first.dot(second) < 0.0 else first + second).normalized()

static func wall_node_axes(ships: Array, poses: Dictionary, local_owner: int = 0) -> Dictionary:
	var axes: Dictionary = {}
	for segment: Dictionary in ships:
		if segment["kind"] != "wall_segment":
			continue
		var owned_ghost: bool = local_owner > 0 and int(segment["owner"]) == local_owner and not ECONOMY.static_complete(segment)
		if not poses.has(int(segment["id"])) and not owned_ghost:
			continue
		var start: Vector2 = segment["wall_a"]
		var end: Vector2 = segment["wall_b"]
		var axis: Vector2 = start.direction_to(end)
		if axis.is_zero_approx():
			continue
		axes.get_or_add(int(segment["wall_a_id"]), []).append(axis)
		axes.get_or_add(int(segment["wall_b_id"]), []).append(-axis)
	return axes

static func wall_node_direction(axes: Dictionary, id: int) -> Vector2:
	var connected: Array = axes.get(id, [])
	if connected.is_empty():
		return Vector2.RIGHT
	return wall_node_axis(connected[0], connected[1] if connected.size() == 2 else Vector2.ZERO)

func draw_wall_field(canvas: CanvasItem, a: Vector2, b: Vector2, scale: float, tint: Color, clock: float, progress: float, bounds: Rect2) -> void:
	var width: float = wall_field_width(scale)
	var length: float = a.distance_to(b)
	if length < 0.01 or not Rect2(a.min(b), (b - a).abs()).grow(width * 0.6).intersects(bounds):
		return
	var side: Vector2 = a.direction_to(b).orthogonal()
	var strength: float = clampf(progress, 0.0, 1.0)
	var opacity: float = lerpf(0.20, 1.0, strength)
	var blue := Color("#4bb9ff")
	var armor: Color = Color("#33475b").lerp(tint, 0.30)
	canvas.draw_line(a, b, Color("#111924", opacity), width, true)
	canvas.draw_line(a, b, Color(armor, opacity), width * 0.78, true)
	if width >= 8.0 and length >= 16.0:
		var shoulder: Vector2 = side * width * 0.35
		canvas.draw_line(a + shoulder, b + shoulder, Color(armor.lightened(0.34), opacity), maxf(1.0, width * 0.07), true)
		canvas.draw_line(a - shoulder, b - shoulder, Color(armor.lightened(0.34), opacity), maxf(1.0, width * 0.07), true)
		var ribs: int = clampi(roundi(length / width), 1, 8)
		for rib in range(1, ribs):
			var brace: Vector2 = a.lerp(b, float(rib) / float(ribs))
			canvas.draw_line(brace - shoulder, brace + shoulder, Color("#111924", opacity), maxf(1.0, width * 0.08), true)
	canvas.draw_line(a, b, Color("#142535", opacity), maxf(1.0, width * 0.27), true)
	var pulse: float = 0.73 + 0.12 * sin(clock * 2.1)
	canvas.draw_line(a, b, Color(blue.lerp(tint, 0.30), opacity * pulse), maxf(1.0, width * 0.12), true)

func draw_static_construction(canvas: CanvasItem, site: Dictionary, point: Vector2, scale: float, tint: Color, axis: Vector2 = Vector2.UP) -> void:
	var kind: String = str(site["kind"])
	var hull: PackedVector2Array
	if kind == "wall_segment":
		var a: Vector2 = screen_point.call(site["wall_a"])
		var b: Vector2 = screen_point.call(site["wall_b"])
		var progress: float = float(site.get("build_progress", 0.0))
		draw_wall_field(canvas, a, b, scale, tint, 0.0, progress * 0.45, canvas.get_viewport_rect())
		return
	else:
		hull = hull_art.polygon(point, axis * scale, axis.orthogonal() * scale, HULL_ART.HULL_OUTLINES.get(kind, HULL_ART.FREIGHTER_OUTLINE))
	draw_construction_shape(canvas, hull, float(site.get("build_progress", 0.0)), tint, 0.75 * scale)

func _draw_shipyard_construction(state: Dictionary, index: int, job: Dictionary, tint: Color, elapsed: float) -> void:
	var port: int = int(job.get("station_slot", job["level"]))
	var point: Vector2 = screen_point.call(port_visual_position(state, index, port, elapsed))
	var scale: float = ship_scale.call(true)
	if not Rect2(Vector2.ZERO, map_canvas.size).grow(maxf(16.0, (HULL_ART.SHIPYARD_HALF_LENGTH + 12.0) * scale)).has_point(point):
		return
	var u: float = clampf(float(job["progress"]) / maxf(ECONOMY.EPS, float(job["work"])), 0.0, 1.0)
	var angle: float = ECONOMY.station_port_angle(port, elapsed)
	var axis: Vector2 = Vector2.from_angle(angle)
	var half: float = HULL_ART.SHIPYARD_HALF_LENGTH * scale
	_queue_port_connector(screen_point.call(ECONOMY.station_position(state, index, elapsed)), point, station_radius.call(), scale, half)
	# A translucent full-size blueprint and growing authored hull retain
	# the berth and indicate work without the old unrelated rail geometry.
	world_batches.queue_overview_hull(hull_art.hull_texture("shipyard", tint, true), point, axis.orthogonal().angle(), half, true)
	if u > 0.0:
		world_batches.queue_overview_hull(hull_art.hull_texture("shipyard", tint, true), point, axis.orthogonal().angle(), half * smoothstep(0.0, 1.0, u))

func _draw_ship_under_construction(kind: String, owner: int, point: Vector2, axis: Vector2, scale: float, progress: float, tint: Color) -> void:
	if HULL_ART.has_authored_sprite(kind):
		var half: float = hull_art.texture_half_size(kind) * HULL_ART.visual_scale(kind) * scale
		var rect := Rect2(-Vector2.ONE * half, Vector2.ONE * half * 2.0)
		map_canvas.draw_set_transform(point, axis.angle() + HULL_ART.canvas_sprite_heading_offset(kind))
		map_canvas.draw_texture_rect(hull_art.hull_texture(kind, tint, true, owner), rect, false, Color(1.0, 1.0, 1.0, 0.70 * progress))
		map_canvas.draw_texture_rect(hull_art.construction_outline(kind, owner), rect, false, Color(tint.lightened(0.45), lerpf(0.55, 1.0, progress)))
		map_canvas.draw_set_transform(Vector2.ZERO)
		return
	var shape: Array = HULL_ART.HULL_OUTLINES.get(kind, HULL_ART.FREIGHTER_OUTLINE)
	var hull: PackedVector2Array = hull_art.polygon(point, axis * scale * 0.5, -axis.orthogonal() * scale * 0.5, shape)
	draw_construction_shape(map_canvas, hull, progress, tint, 0.75 * scale)

func draw_shipyards(state: Dictionary, index: int, tint: Color, elapsed: float, selected: int, selected_yard: int, building_selection_kind: String, selected_buildings: Dictionary) -> void:
	if float(ship_scale.call(true)) < MODULE_DETAIL_SCALE:
		return
	var planet: Dictionary = state["planets"][index]
	var center: Vector2 = screen_point.call(ECONOMY.station_position(state, index, elapsed))
	var pending: Dictionary = ECONOMY.station_construction_job(planet)
	if pending.get("kind", "") == "yard":
		_draw_shipyard_construction(state, index, pending, tint, elapsed)
	for slot in range(planet["yards"].size()):
		var yard: Dictionary = planet["yards"][slot]
		var scale: float = ship_scale.call(true) * pow(1.2, int(yard["level"]) - 1)
		var port: int = ECONOMY.shipyard_port(planet, slot)
		var angle: float = ECONOMY.station_port_angle(port, elapsed)
		var axis: Vector2 = Vector2.from_angle(angle)
		var side: Vector2 = axis.orthogonal()
		var point: Vector2 = screen_point.call(port_visual_position(state, index, port, elapsed))
		if not Rect2(Vector2.ZERO, map_canvas.size).grow(maxf(16.0, (HULL_ART.SHIPYARD_HALF_LENGTH + 12.0) * scale)).has_point(point):
			continue
		var half: float = HULL_ART.SHIPYARD_HALF_LENGTH * scale
		_queue_port_connector(center, point, station_radius.call(), scale, half)
		world_batches.queue_overview_hull(hull_art.hull_texture("shipyard", tint, true), point, side.angle(), half)
		if (selected == index and selected_yard == slot) or (building_selection_kind == "shipyard" and selected_buildings.has(Vector2i(index, slot))):
			world_batches.draw_selection_ring(point, maxf(9.0, (HULL_ART.SHIPYARD_HALF_LENGTH + 8.0) * scale))
		var health: float = float(yard.get("hp", ECONOMY.YARD_HP * int(yard["level"]))) / (ECONOMY.YARD_HP * int(yard["level"]))
		draw_damage_bar.call(point, maxf(8.0, (HULL_ART.SHIPYARD_HALF_LENGTH + 6.0) * scale), health, -1.0)
		for job in planet["queue"]:
			if int(job["id"]) != int(yard["job"]):
				continue
			if job["kind"] == "yard_upgrade":
				var icon: Texture2D = command_card_ui.icon("upgrade")
				var icon_size: float = 14.0 * scale
				world_batches.queue_structure_icon(icon, Rect2(point - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size))
				var fraction: float = clampf(float(job["progress"]) / maxf(ECONOMY.EPS, float(job["work"])), 0.0, 1.0)
				var bar := Rect2(point + Vector2(-7.0, 8.0) * scale, Vector2(14.0 * scale, maxf(1.0, 1.5 * scale)))
				map_canvas.draw_rect(bar, Color("#101a26"))
				map_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * fraction, bar.size.y)), tint.lightened(0.35))
				break
			if not ECONOMY.SHIP_KINDS.has(job["kind"]):
				continue
			var u: float = clampf(float(job["progress"]) / float(job["work"]), 0.0, 1.0)
			_draw_ship_under_construction(str(job["kind"]), int(planet["owner"]), point, side, scale, u, tint)
			break


# Physical modules occupy the same orbital ports as shipyards.
# At overview zoom, show each port's role at its orbital bearing.
func draw_attachments(state: Dictionary, index: int, tint: Color, elapsed: float, selected_buildings: Dictionary, show_port_markers: bool) -> void:
	var system: Dictionary = state["planets"][index]
	var center: Vector2 = screen_point.call(ECONOMY.station_position(state, index, elapsed))
	var scale: float = ship_scale.call(true)
	if scale < MODULE_DETAIL_SCALE:
		if not show_port_markers:
			_draw_overview_ports(map_canvas, state, index, elapsed, tint)
		return
	var pending: Dictionary = ECONOMY.station_construction_job(system)
	var entries: Array = system.get("attachments", []).duplicate()
	if pending.get("kind", "") == "attachment":
		var target: String = str(pending["target"])
		entries.append({"kind": ECONOMY.attachment_family(target), "specialization": target, "station_slot": pending["station_slot"], "level": 1, "completed": false, "progress": float(pending["progress"]) / maxf(ECONOMY.EPS, float(pending["work"]))})
	for module in entries:
		var port: int = int(module["station_slot"])
		var variant: String = ECONOMY.attachment_variant(module)
		var authored: bool = HULL_ART.has_authored_sprite(variant)
		var point: Vector2 = screen_point.call(port_visual_position(state, index, port, elapsed, variant))
		var radius: float = HULL_ART.attachment_half_size(variant) * scale
		var cull_radius: float = radius * sqrt(2.0) if authored else radius
		if not Rect2(Vector2.ZERO, map_canvas.size).grow(cull_radius + 4.0).has_point(point):
			continue
		var axis: Vector2 = center.direction_to(point)
		var side: Vector2 = axis.orthogonal()
		var completed: bool = bool(module.get("completed", false))
		_queue_port_connector(center, point, station_radius.call(), scale, radius)
		if completed and authored:
			var emit: bool = variant == "agriculture" or (variant == "industry" and float(system["stock"]["Metals"]) > 0.0)
			world_batches.queue_overview_hull(hull_art.hull_texture(variant, tint, true), point, axis.angle() + HULL_ART.sprite_heading_offset(variant), radius, false, -1.0, 1.0, 0.0, emit)
		else:
			var shape := PackedVector2Array()
			for vertex: Vector2 in MODULE_OUTLINES[str(module["kind"])]:
				shape.append(point + (axis * vertex.x + side * vertex.y) * radius)
			if not completed:
				draw_construction_shape(map_canvas, shape, float(module.get("progress", 0.0)), tint, scale)
				continue
			map_canvas.draw_colored_polygon(shape, Color("#293b4b"))
			var outline: PackedVector2Array = shape.duplicate()
			outline.append(shape[0])
			map_canvas.draw_polyline(outline, tint, maxf(1.0, scale), true)
			var icon: Texture2D = command_card_ui.icon(COMMAND_CARD_UI.attachment_icon(variant))
			world_batches.queue_structure_icon(icon, Rect2(point - Vector2.ONE * radius * 0.6, Vector2.ONE * radius * 1.2))
		if selected_buildings.has(Vector2i(index, port)):
			world_batches.draw_selection_ring(point, radius + 4.0)
		var maximum: float = ECONOMY.YARD_HP * int(module.get("level", 1))
		draw_damage_bar.call(point, radius, float(module.get("hp", maximum)) / maximum, -1.0)

func station_port_marker_center(state: Dictionary, index: int, port: int, elapsed: float) -> Vector2:
	if float(ship_scale.call(true)) >= MODULE_DETAIL_SCALE:
		return screen_point.call(port_visual_position(state, index, port, elapsed))
	var station: Vector2 = screen_point.call(ECONOMY.station_position(state, index, elapsed))
	return station + Vector2.from_angle(ECONOMY.station_port_angle(port, elapsed)) * _overview_port_ring_radius()

func station_name_lift() -> float:
	if float(ship_scale.call(true)) >= MODULE_DETAIL_SCALE:
		return 0.0
	return _overview_port_ring_radius() + EMPTY_PORT_RADIUS - WORLD_RENDER_BATCHES.STATION_FLAG_RADIUS

func _overview_port_ring_radius() -> float:
	var edge: float = maxf(WORLD_RENDER_BATCHES.STATION_FLAG_RADIUS, float(station_radius.call()))
	return maxf(edge + EMPTY_PORT_RADIUS + 7.0, 2.0 * EMPTY_PORT_RADIUS + 5.0)

func draw_station_port_markers(canvas: Control, state: Dictionary, index: int, elapsed: float, tint: Color, active_port: int) -> void:
	var system: Dictionary = state["planets"][index]
	if float(ship_scale.call(true)) < MODULE_DETAIL_SCALE:
		_draw_overview_ports(canvas, state, index, elapsed, tint, true, active_port)
		return
	var bounds: Rect2 = Rect2(Vector2.ZERO, canvas.size).grow(EMPTY_PORT_RADIUS)
	for port in range(1, ECONOMY.station_port_count(system) + 1):
		if not ECONOMY.attachment_port_available(system, port):
			continue
		var point: Vector2 = station_port_marker_center(state, index, port, elapsed)
		if bounds.has_point(point):
			_draw_empty_port_button(canvas, point, port == active_port)

func _draw_empty_port_button(canvas: Control, point: Vector2, active: bool) -> void:
	var edge: Color = HUD.ACCENT.lightened(0.35 if active else 0.0)
	canvas.draw_circle(point, EMPTY_PORT_RADIUS, Color("#183649") if active else Color("#122131"), true, -1.0, true)
	canvas.draw_circle(point, EMPTY_PORT_RADIUS, edge, false, 2.5 if active else 1.5, true)
	canvas.draw_line(point - Vector2(4, 0), point + Vector2(4, 0), edge, 2.0, true)
	canvas.draw_line(point - Vector2(0, 4), point + Vector2(0, 4), edge, 2.0, true)

func _draw_overview_ports(canvas: Control, state: Dictionary, index: int, elapsed: float, tint: Color, show_build_buttons: bool = false, active_port: int = 0) -> void:
	var system: Dictionary = state["planets"][index]
	var radius: float = EMPTY_PORT_RADIUS if show_build_buttons else OVERVIEW_PORT_RADIUS
	var bounds: Rect2 = Rect2(Vector2.ZERO, canvas.size).grow(radius)
	var count: int = ECONOMY.station_port_count(system)
	for port in range(1, count + 1):
		var point: Vector2 = station_port_marker_center(state, index, port, elapsed)
		if not bounds.has_point(point):
			continue
		var module: Dictionary = ECONOMY.attachment_at_port(system, port)
		var icon_kind: String = ""
		if ECONOMY.shipyard_at_port(system, port) >= 0:
			icon_kind = "shipyard_port"
		elif ECONOMY.attachment_live(module):
			icon_kind = COMMAND_CARD_UI.attachment_icon(ECONOMY.attachment_variant(module))
		if not icon_kind.is_empty():
			canvas.draw_circle(point, OVERVIEW_PORT_RADIUS, Color("#122131", tint.a), true, -1.0, true)
			canvas.draw_circle(point, OVERVIEW_PORT_RADIUS, Color(tint, tint.a * 0.7), false, 1.0, true)
			var size: Vector2 = Vector2.ONE * OVERVIEW_PORT_ICON_SIZE
			var icon: Texture2D = command_card_ui.icon(icon_kind)
			var icon_rect := Rect2((point - size * 0.5).round(), size)
			if canvas == map_canvas:
				world_batches.queue_structure_icon(icon, icon_rect)
			else:
				canvas.draw_texture_rect(icon, icon_rect, false)
		elif not ECONOMY.attachment_port_available(system, port):
			canvas.draw_circle(point, 4.0, tint, false, 1.5, true)
		elif show_build_buttons:
			_draw_empty_port_button(canvas, point, port == active_port)
		else:
			canvas.draw_circle(point, 2.0, Color("#526775", tint.a), false, 1.0, true)
