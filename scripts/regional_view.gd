extends RefCounted
## Shared presentation for the setup preview, world overlay and minimap.
const TOPOLOGY = preload("res://scripts/regional_topology.gd")
const NEBULA_VIEW = preload("res://scripts/nebula_view.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const TINT := Color("#77c9e6")
const CHARGING := Color("#ffcf83")
const UNKNOWN := Color("#8795a3")
const NEBULA_TINT := Color("#b48ae9")

static func marker_radius(scale: float, compact: bool) -> float:
	return 4.5 if compact else clampf(TOPOLOGY.ASSEMBLY_RADIUS * scale * 0.30, 12.0, 44.0)

static func hit(map_data: Dictionary, point: Vector2, project: Callable, scale: float, known: Callable, compact: bool = false) -> int:
	var best: int = -1
	var distance: float = marker_radius(scale, compact) + 4.0
	for gate in map_data.get("gates", []):
		if not known.call(int(gate["id"])):
			continue
		var delta: float = point.distance_to(project.call(gate["position"]))
		if delta < distance:
			distance = delta
			best = int(gate["id"])
	return best

static func draw_nebulae(canvas: Control, map_data: Dictionary, project: Callable, scale: float, detailed: bool) -> void:
	var bounds := Rect2(Vector2.ZERO, canvas.size)
	for cloud in map_data.get("nebulae", []):
		var center: Vector2 = project.call(cloud["center"])
		var radius: float = float(cloud["radius"]) * scale
		if not bounds.grow(radius).has_point(center):
			continue
		var gas_detail: float = NEBULA_VIEW.detail(radius) if detailed else 0.0
		if gas_detail < 1.0:
			var footprint := PackedVector2Array()
			for vertex in cloud["outline"]:
				footprint.append(project.call(vertex))
			canvas.draw_colored_polygon(footprint, Color(NEBULA_TINT, (0.32 if detailed else 0.48) * (1.0 - gas_detail)))

static func draw_visible_nebulae(canvas: Control, rows: Dictionary, area: Rect2, cell: Vector2) -> void:
	for y in rows:
		for span: Vector2i in rows[y]:
			var band := Rect2(area.position + Vector2(span.x, y) * cell, Vector2(span.y - span.x + 1, 1.0) * cell)
			band = band.intersection(area)
			if band.has_area():
				canvas.draw_rect(band, Color(NEBULA_TINT, 0.48))

static func draw(canvas: Control, map_data: Dictionary, project: Callable, scale: float, known: Callable, deadlines: Dictionary, elapsed: float, detailed: bool, status_known: Callable = Callable(), blocked: Dictionary = {}, show_nebulae: bool = true) -> void:
	var bounds := Rect2(Vector2.ZERO, canvas.size)
	if show_nebulae:
		draw_nebulae(canvas, map_data, project, scale, detailed)
	if not map_data.has("regions"):
		return
	var gates: Array = map_data["gates"]
	var label_obstacles: Array[Rect2] = []
	for region in map_data["regions"]:
		var center: Vector2 = project.call(region["center"])
		var radius: float = float(region["radius"]) * scale
		if not bounds.grow(radius).has_point(center):
			continue
		canvas.draw_arc(center, radius, 0.0, TAU, clampi(ceili(radius * 0.4), 48, 256), Color(TINT, 0.42), 1.5 if detailed else 1.0, true)
		if detailed or not status_known.is_valid():
			var label_point: Vector2 = center - Vector2(0.0, radius + 5.0)
			if bounds.has_point(label_point):
				var font_size: int = 13 if detailed else 11
				var label: String = region["name"]
				var width: float = HUD.BODY_FONT.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
				var baseline: Vector2 = label_point - Vector2(width * 0.5, 0.0)
				_draw_label(canvas, baseline, label, font_size, TINT)
				if detailed:
					label_obstacles.append(Rect2(baseline - Vector2(0.0, font_size), Vector2(width, font_size + 3)))
	var gate_labels: Array = []
	for gate in gates:
		var id: int = int(gate["id"])
		var partner: Dictionary = gates[int(gate["destination"])]
		var other: int = int(partner["id"])
		if id < other and not bool(gate.get("offline", false)) and not blocked.has(id) and _charted_link(gate, partner, known):
			var start: Vector2 = project.call(gate["position"])
			var end: Vector2 = project.call(partner["position"])
			# Avoid generating thousands of dashes at close-up zoom.
			if start.distance_to(end) <= bounds.size.length() * 3.0:
				canvas.draw_dashed_line(start, end, Color(TINT, 0.36), 1.0, 6.0 if detailed else 3.0, true, true)
	for gate in gates:
		var id: int = int(gate["id"])
		var surveyed: bool = bool(known.call(id))
		if bool(gate.get("uncharted", false)) and not surveyed:
			continue
		var point: Vector2 = project.call(gate["position"])
		var radius: float = marker_radius(scale, not detailed)
		if not bounds.grow(radius + 40.0).has_point(point):
			continue
		var live: bool = not status_known.is_valid() or bool(status_known.call(id))
		var offline: bool = bool(gate.get("offline", false))
		var blockaded: bool = surveyed and blocked.has(id)
		var charging: bool = live and not offline and not blockaded and deadlines.has(id)
		var tint: Color = CHARGING if charging else (TINT if live else UNKNOWN)
		if offline or blockaded:
			tint = UNKNOWN if offline else CHARGING
		canvas.draw_circle(point, radius + 2.0, Color("#08131e"))
		canvas.draw_arc(point, radius, 0.0, TAU, 32, tint, 2.0 if detailed else 1.2, true)
		if offline:
			var cross: Vector2 = Vector2.ONE * radius * 0.36
			canvas.draw_line(point - cross, point + cross, tint, 1.3, true)
			canvas.draw_line(point - cross.orthogonal(), point + cross.orthogonal(), tint, 1.3, true)
		else:
			canvas.draw_arc(point, radius * 0.55, 0.0, TAU, 24, Color(tint, 0.65), 1.0, true)
		if detailed:
			var assembly: float = TOPOLOGY.ASSEMBLY_RADIUS * scale
			if assembly > radius + 4.0:
				canvas.draw_arc(point, assembly, 0.0, TAU, 48, Color(tint, 0.26), 1.0, true)
			var label: String = TOPOLOGY.gate_name(map_data, gate)
			if charging:
				var remaining: float = maxf(0.0, float(deadlines[id]) - elapsed)
				var progress: float = clampf(1.0 - remaining / TOPOLOGY.CHARGE_SECONDS, 0.0, 1.0)
				canvas.draw_arc(point, radius + 4.0, -PI * 0.5, -PI * 0.5 + TAU * progress, 32, tint, 3.0, true)
				label += " · %ds" % ceili(remaining)
			elif offline or blockaded:
				label += " · Offline" if offline else " · Blockaded"
			elif status_known.is_valid():
				label += " · Ready" if live else " · Unknown"
			var partner_point: Vector2 = project.call(gates[gate["destination"]]["position"])
			gate_labels.append([point, radius, label, tint, partner_point.x >= point.x])
			label_obstacles.append(Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0).grow(4.0))
	for label in gate_labels:
		_draw_gate_label(canvas, bounds, label[0], label[1], label[2], label[3], label[4], label_obstacles)

static func _charted_link(gate: Dictionary, partner: Dictionary, known: Callable) -> bool:
	var source_known: bool = known.call(int(gate["id"]))
	var partner_known: bool = known.call(int(partner["id"]))
	return (source_known and partner_known) if gate.get("uncharted", false) or partner.get("uncharted", false) else (source_known or partner_known)

static func _draw_gate_label(canvas: Control, bounds: Rect2, point: Vector2, radius: float, text: String, tint: Color, toward_right: bool, obstacles: Array[Rect2]) -> void:
	var width: float = HUD.BODY_FONT.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	var size := Vector2(width, 15.0)
	var gap: float = radius + 6.0
	var right: Vector2 = point + Vector2(gap, -size.y * 0.5)
	var left: Vector2 = point - Vector2(gap + width, size.y * 0.5)
	var origins: Array[Vector2] = [
		right if toward_right else left,
		point - Vector2(width * 0.5, gap + size.y),
		point + Vector2(-width * 0.5, gap),
		left if toward_right else right,
	]
	for origin in origins:
		var rect := Rect2(origin, size)
		var padded: Rect2 = rect.grow(2.0)
		if not bounds.encloses(rect) or obstacles.any(func(other: Rect2) -> bool: return padded.intersects(other)):
			continue
		_draw_label(canvas, origin + Vector2(0.0, 12.0), text, 12, tint)
		obstacles.append(rect)
		return

static func _draw_label(canvas: Control, point: Vector2, text: String, font_size: int, tint: Color) -> void:
	var font: Font = HUD.BODY_FONT
	canvas.draw_string_outline(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 3, Color("#08131e"))
	canvas.draw_string(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, tint)
