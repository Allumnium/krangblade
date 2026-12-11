extends RefCounted
## Client minimap presentation, coordinate conversion, pointer navigation and target hints.
## Match retains modal gating, authoritative command dispatch and camera updates.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const REGIONAL_VIEW = preload("res://scripts/regional_view.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const TERRITORY_VIEW = preload("res://scripts/territory_view.gd")
const FOG_OF_WAR = preload("res://scripts/fog_of_war.gd")
const CELESTIAL = preload("res://scripts/celestial_view.gd")
const SHIP_MOTION_VIEW = preload("res://scripts/ship_motion_view.gd")
const ALERTS = preload("res://scripts/tactical_alerts.gd")
const MINIMAP_HULL_SIDES: int = 10
const MINIMAP_HULL_RADIUS: float = 2.0
static var _hull_rim: PackedVector2Array = _make_hull_rim()

static func _make_hull_rim() -> PackedVector2Array:
	var rim := PackedVector2Array()
	for k in range(MINIMAP_HULL_SIDES):
		rim.append(Vector2.from_angle(TAU * float(k) / float(MINIMAP_HULL_SIDES)) * MINIMAP_HULL_RADIUS)
	return rim

var minimap: Control
var projection_size: Callable
var session: Node
var territory_view: TERRITORY_VIEW
var fog_state: FOG_OF_WAR
var ship_motion: SHIP_MOTION_VIEW
var state_query: Callable
var map_size: Callable
var world_point: Callable
var local_player: Callable
var ship_poses: Callable
var fog_visible: Callable
var ship_visible: Callable
var empire_color: Callable
var minimap_pan_drag: bool = false

func configure(surface: Control, session_node: Node, territory: TERRITORY_VIEW, fog: FOG_OF_WAR, motion: SHIP_MOTION_VIEW, snapshot_query: Callable, size_query: Callable, projection_query: Callable, world_query: Callable, player_query: Callable, pose_query: Callable, fog_query: Callable, visibility_query: Callable, color_query: Callable) -> void:
	minimap = surface
	projection_size = projection_query
	session = session_node
	territory_view = territory
	fog_state = fog
	ship_motion = motion
	state_query = snapshot_query
	map_size = size_query
	world_point = world_query
	local_player = player_query
	ship_poses = pose_query
	fog_visible = fog_query
	ship_visible = visibility_query
	empire_color = color_query

func _minimap_area() -> Rect2:
	var bounds: Vector2 = map_size.call().max(Vector2.ONE)
	var available: Vector2 = (minimap.size - Vector2(12, 12)).max(Vector2.ONE)
	var scale: float = minf(available.x / bounds.x, available.y / bounds.y)
	var extent: Vector2 = bounds * scale
	return Rect2((minimap.size - extent) * 0.5, extent)

func _minimap_point(point: Vector2, area: Rect2) -> Vector2:
	return area.position + point / map_size.call().max(Vector2.ONE) * area.size

func handle_input(event: InputEvent, pending_command: String, order_command: Callable, pan_camera: Callable) -> void:
	var move_camera: bool = false
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			minimap_pan_drag = event.pressed and pending_command.is_empty()
			move_camera = minimap_pan_drag
		if event.pressed and not state_query.call().is_empty() and (event.button_index == MOUSE_BUTTON_RIGHT or (event.button_index == MOUSE_BUTTON_LEFT and not pending_command.is_empty())):
			order_command.call(event)
			minimap.accept_event()
			return
	elif event is InputEventMouseMotion:
		move_camera = minimap_pan_drag and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0
	if move_camera and not state_query.call().is_empty():
		var area: Rect2 = _minimap_area()
		var fraction: Vector2 = ((event.position - area.position) / area.size).clamp(Vector2.ZERO, Vector2.ONE)
		var world: Vector2 = fraction * map_size.call()
		pan_camera.call(world)
	minimap.accept_event()

func order_hint(mouse: InputEventMouseButton, state: Dictionary, pending_command: String) -> Dictionary:
	var area: Rect2 = _minimap_area()
	if not area.has_point(mouse.position):
		return {}
	var world: Vector2 = (mouse.position - area.position) / area.size * map_size.call()
	var hint: Dictionary = {"world": world, "entity": -1, "field": -1, "wreck": -1, "star": -1}
	if pending_command == "trade_route":
		var closest: float = 5.0
		for node in range(state["planets"].size()):
			if not fog_state.station_visible(state, node, map_size.call()):
				continue
			var dock: Vector2 = ECONOMY.station_position(state, node, float(state["elapsed"]))
			var distance: float = mouse.position.distance_to(_minimap_point(dock, area))
			if distance < closest:
				closest = distance
				hint["station"] = node
		return hint
	if not mouse.alt_pressed:
		hint["regional_gate"] = REGIONAL_VIEW.hit(state["map"], mouse.position, func(p: Vector2) -> Vector2: return _minimap_point(p, area), area.size.x / map_size.call().x, func(id: int) -> bool: return not ECONOMY.regional_gate_connection(state, local_player.call(), id).is_empty(), true)
	var graph: Dictionary = ECONOMY.military_graph(state)
	var count: int = int(graph["system_count"])
	var nearest: float = 5.0
	var node_hit: int = -1
	# Neutral star hits are contextual colony targets; other units retain
	# ordinary coordinate movement. Actual entities take precedence.
	if not mouse.alt_pressed and pending_command != "patrol":
		var poses: Dictionary = ship_poses.call(state, 0.0)
		nearest = 3.0
		for id in poses:
			var ship_point: Vector2 = poses[id]["world"]
			var distance: float = mouse.position.distance_to(_minimap_point(ship_point, area))
			if distance < nearest:
				nearest = distance
				hint["entity"] = id
		for ship in state["ships"]:
			var id: int = int(ship["id"])
			if poses.has(id) or not fog_state.is_sensor_contact(id):
				continue
			var distance: float = mouse.position.distance_to(_minimap_point(ship["position"], area))
			if distance < nearest:
				nearest = distance
				hint["entity"] = id
		if int(hint["entity"]) == -1:
			nearest = 5.0
			for node in ECONOMY.military_pois(state, local_player.call()):
				if node < count:
					if not fog_state.station_visible(state, node, map_size.call()):
						continue
					var station_point: Vector2 = ECONOMY.station_position(state, node, float(state["elapsed"]))
					var distance: float = mouse.position.distance_to(_minimap_point(station_point, area))
					if distance < nearest:
						nearest = distance
						node_hit = node
						hint["entity"] = ECONOMY.station_target_id(state, node)
						hint["field"] = -1
				elif bool(state["map"]["fields"][node - count].get("antimatter", false)):
					var distance: float = mouse.position.distance_to(_minimap_point(graph["points"][node], area))
					if distance < nearest:
						nearest = distance
						node_hit = node
						hint["field"] = node - count
						hint["entity"] = -1
		if pending_command == "transform" or (pending_command.is_empty() and node_hit < 0 and int(hint["entity"]) == -1):
			nearest = 4.0
			for index in range(count):
				if not fog_state.discovered(state, local_player.call(), "planets", index):
					continue
				var distance: float = mouse.position.distance_to(_minimap_point(graph["points"][index], area))
				if distance < nearest:
					nearest = distance
					hint["star"] = index
		if pending_command == "load" or (node_hit < 0 and int(hint["entity"]) == -1):
			nearest = 3.0
			for pile in state.get("salvage", {}).values():
				var distance: float = mouse.position.distance_to(_minimap_point(pile["position"], area))
				if distance < nearest:
					nearest = distance
					hint["wreck"] = int(pile["id"])
	return hint

func draw(selected: int, selected_units: Array[int], selected_field: int, selected_rock: int = -1, station_selected: bool = false, objective_zones: Array = [], clock: float = 0.0, alerts: Dictionary = {}) -> void:
	var surface := Rect2(Vector2.ZERO, minimap.size)
	minimap.draw_rect(surface, HUD.CONSOLE_BACKGROUND)
	var state: Dictionary = state_query.call()
	if state.is_empty() or minimap.size.x < 12.0 or minimap.size.y < 12.0:
		return
	var area: Rect2 = _minimap_area()
	minimap.draw_rect(area, Color("#090f17"))
	var graph: Dictionary = ECONOMY.military_graph(state)
	var points: Array = graph["points"]
	var count: int = int(graph["system_count"])
	var viewer: int = local_player.call()
	var locations: Array[Vector2] = []
	var known: Array[bool] = []
	for i in range(points.size()):
		locations.append(_minimap_point(points[i], area))
		known.append(fog_state.terrain_known(state, viewer, "planets" if i < count else "fields", i if i < count else i - count))
	territory_view.draw_claims(minimap, area.position, area.size)
	var project := func(p: Vector2) -> Vector2: return _minimap_point(p, area)
	var regional_scale: float = area.size.x / map_size.call().x
	if fog_state.observing or fog_state.map_explored:
		REGIONAL_VIEW.draw_nebulae(minimap, state["map"], project, regional_scale, false)
	else:
		var cell: Vector2 = area.size / map_size.call() * ECONOMY.VISION_CELL
		REGIONAL_VIEW.draw_visible_nebulae(minimap, fog_state.live_nebula_rows(state["map"]), area, cell)
	for i in range(points.size()):
		var tint := Color("#40566b")
		if i < count and (known[i] or not state["map"].has("regions")):
			minimap.draw_circle(locations[i], 1.8, Color("#a3b0bb") if known[i] else tint)
		elif i >= count and known[i] and bool(state["map"]["fields"][i - count].get("antimatter", false)):
			tint = HUD.COLORS[ECONOMY.ANTIMATTER]
			minimap.draw_rect(Rect2(locations[i] - Vector2.ONE * 1.8, Vector2.ONE * 3.6), tint, false, 1.0)
		if (i < count and i == selected and not station_selected and selected_units.is_empty() and selected_field < 0) or (i >= count and i - count == selected_field and selected_rock < 0 and bool(state["map"]["fields"][i - count].get("antimatter", false))):
			minimap.draw_arc(locations[i], 4.5, 0.0, TAU, 12, HUD.ACCENT, 1.0, true)
	var station_view: Dictionary = fog_state.station_observed_state(state, map_size.call())
	for i in range(state["planets"].size()):
		var system: Dictionary = station_view["planets"][i]
		if not ECONOMY.has_station(system):
			continue
		var seen: float = float(state["elapsed"]) if fog_state.station_visible(state, i, map_size.call()) else fog_state.station_observed_time(i)
		var at: Vector2 = _minimap_point(ECONOMY.station_position(station_view, i, seen), area)
		minimap.draw_circle(at, 2.4, Color("#c94550") if int(system["owner"]) == ECONOMY.PIRATE_OWNER else empire_color.call(int(system["owner"])))
		if station_selected and i == selected:
			minimap.draw_arc(at, 4.5, 0.0, TAU, 12, HUD.ACCENT, 1.0, true)
	for pile in state.get("salvage", {}).values():
		if not fog_visible.call(pile["position"]):
			continue
		var point: Vector2 = _minimap_point(pile["position"], area)
		if area.has_point(point):
			minimap.draw_circle(point, 1.0, HUD.COLORS[pile["resource"]])
	if fog_state.texture != null:
		var corner: Vector2 = _minimap_point(Vector2.ZERO, area)
		var far: Vector2 = _minimap_point(map_size.call(), area)
		minimap.draw_texture_rect_region(fog_state.texture, Rect2(corner, far - corner), Rect2(Vector2.ZERO, map_size.call() / fog_state.mask_world_cell()))
	var gate_status: Dictionary = ECONOMY.regional_gate_status_ids(state, viewer)
	REGIONAL_VIEW.draw(minimap, state["map"], project, regional_scale, func(id: int) -> bool: return fog_state.discovered(state, viewer, "gates", id), state.get("regional_gate_deadlines", {}), float(state["elapsed"]), false, func(id: int) -> bool: return gate_status.has(id) or fog_visible.call(state["map"]["gates"][id]["position"]), ECONOMY.CAMPAIGN_MISSION.blocked_gates(state), false, ECONOMY.REGIONAL_TRANSIT.public_gateway_activity(state), ECONOMY.REGIONAL_TRANSIT.public_hyperspace_trails(state))
	# Mirror the main map's live hull visibility and interpolation; do not
	# reveal undiscovered system ownership. Reuse this frame's pose cache and
	# submit every hull dot as one triangle batch.
	var hull_points := PackedVector2Array()
	var hull_colors := PackedColorArray()
	var hull_indices := PackedInt32Array()
	var owner_tints: Dictionary = {}
	var selected_lookup: Dictionary = {}
	for id in selected_units:
		selected_lookup[id] = true
	var selected_points: Array[Vector2] = []
	var poses: Dictionary = ship_poses.call(state, 0.0)
	for id in poses:
		var pose: Dictionary = poses[id]
		var point: Vector2 = _minimap_point(pose["world"], area)
		if not area.has_point(point):
			continue
		var owner: int = int(pose["owner"])
		var tint: Color
		if owner_tints.has(owner):
			tint = owner_tints[owner]
		else:
			tint = Color("#c94550") if owner == ECONOMY.PIRATE_OWNER else (empire_color.call(owner) as Color).lightened(0.2)
			owner_tints[owner] = tint
		var base: int = hull_points.size()
		hull_points.append(point)
		hull_colors.append(tint)
		for k in range(MINIMAP_HULL_SIDES):
			hull_points.append(point + _hull_rim[k])
			hull_colors.append(tint)
			hull_indices.append(base)
			hull_indices.append(base + 1 + k)
			hull_indices.append(base + 1 + (k + 1) % MINIMAP_HULL_SIDES)
		if selected_lookup.has(id):
			selected_points.append(point)
	if not hull_indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(minimap.get_canvas_item(), hull_indices, hull_points, hull_colors)
	for point in selected_points:
		minimap.draw_arc(point, 2.6, 0.0, TAU, 10, Color.WHITE, 1.0, true)
	var corner: Vector2 = _minimap_point(world_point.call(Vector2.ZERO), area)
	# Show the stable camera framing area, excluding the bottom deck.
	var end: Vector2 = _minimap_point(world_point.call(projection_size.call()), area)
	var camera_rect := Rect2(corner, end - corner)
	# Preserve a visible indicator at extreme close-up zoom levels.
	var visible_extent: Vector2 = camera_rect.size.max(Vector2(3, 3))
	var visible_rect := Rect2(camera_rect.get_center() - visible_extent * 0.5, visible_extent)
	minimap.draw_rect(area, Color("#35536a"), false, 1.0)
	var clipped: Rect2 = visible_rect.intersection(area)
	if clipped.has_area():
		minimap.draw_rect(clipped, Color(HUD.ACCENT, 0.08))
		minimap.draw_rect(clipped, HUD.ACCENT, false, 1.2)
	# Objective cues are scenario-supplied and drawn above fog and camera.
	_draw_objective_zones(objective_zones, area, clock)
	_draw_alerts(alerts, area, Time.get_ticks_msec())

func _draw_alerts(alerts: Dictionary, area: Rect2, now: int) -> void:
	for key in alerts:
		var alert: Dictionary = alerts[key]
		var age: int = now - int(alert.get("born", now))
		if age < 0 or age >= ALERTS.LIFETIME_MS:
			continue
		var world: Vector2 = alert.get("point", Vector2.INF)
		if not world.is_finite():
			continue
		var center: Vector2 = _minimap_point(world, area)
		if not area.has_point(center):
			continue
		var phase: float = fposmod(float(age) / 900.0, 1.0)
		var fade: float = 1.0 - smoothstep(7500.0, float(ALERTS.LIFETIME_MS), float(age))
		var tint := Color(1.0, 0.28, 0.25, fade)
		minimap.draw_circle(center, 2.5, tint, true, -1.0, true)
		minimap.draw_arc(center, 4.0 + phase * 8.0, 0.0, TAU, 24, Color(tint, fade * (1.0 - phase)), 1.5, true)

static func objective_zone_geometry(zone: Dictionary, area: Rect2, world_size: Vector2) -> Dictionary:
	var point: Vector2 = zone.get("point", Vector2.INF)
	var radius: float = float(zone.get("radius", 0.0))
	if not point.is_finite() or not is_finite(radius) or radius <= 0.0 or not Rect2(Vector2.ZERO, world_size).has_point(point) or not area.has_area():
		return {}
	var scale: Vector2 = area.size / world_size.max(Vector2.ONE)
	return {"center": area.position + point * scale, "radius": maxf(7.0, radius * minf(scale.x, scale.y))}

func _draw_objective_zones(zones: Array, area: Rect2, clock: float) -> void:
	if zones.is_empty():
		return
	var bounds: Vector2 = map_size.call()
	var pulse: float = 0.5 + 0.5 * sin(clock * TAU / 1.2)
	var gold := Color("#ffd166")
	var font: Font = minimap.get_theme_default_font()
	for zone in zones:
		if not zone is Dictionary:
			continue
		var geometry: Dictionary = objective_zone_geometry(zone, area, bounds)
		if geometry.is_empty():
			continue
		var center: Vector2 = geometry["center"]
		var radius: float = minf(float(geometry["radius"]), minf(area.size.x, area.size.y) * 0.4)
		minimap.draw_circle(center, radius, Color(gold, 0.08 + pulse * 0.10), true, -1.0, true)
		minimap.draw_arc(center, radius + pulse * 2.0, 0.0, TAU, 40, Color(gold, 0.65 + pulse * 0.35), 1.5, true)
		for axis in [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]:
			minimap.draw_line(center + axis * (radius - 3.0), center + axis * (radius + 3.0), gold, 2.0, true)
		var diamond := PackedVector2Array([center + Vector2.UP * 4.0, center + Vector2.RIGHT * 4.0, center + Vector2.DOWN * 4.0, center + Vector2.LEFT * 4.0, center + Vector2.UP * 4.0])
		minimap.draw_polyline(diamond, gold, 1.4, true)
		var caption: String = str(zone.get("label", ""))
		if caption.is_empty():
			continue
		var width: float = font.get_string_size(caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var label_at := Vector2(clampf(center.x - width * 0.5, area.position.x, maxf(area.position.x, area.end.x - width)), center.y - radius - 5.0)
		if label_at.y < area.position.y + 12.0:
			label_at.y = minf(area.end.y - 2.0, center.y + radius + 13.0)
		minimap.draw_string_outline(font, label_at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, 3, Color("#090f17"))
		minimap.draw_string(font, label_at, caption, HORIZONTAL_ALIGNMENT_LEFT, -1.0, 11, gold)
