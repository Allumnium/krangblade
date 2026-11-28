extends RefCounted
## Planetary production inspector, surface buildings and upgrade deliveries.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const CELESTIAL_VIEW = preload("res://scripts/celestial_view.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")

var map_canvas: Control
var celestial_view: CELESTIAL_VIEW
var hull_art: HULL_ART
var screen_point: Callable
var station_radius: Callable
var job_icon: Callable

func configure(canvas: Control, celestial: CELESTIAL_VIEW, art: HULL_ART, projection: Callable, radius_query: Callable, icon_query: Callable) -> void:
	map_canvas = canvas
	celestial_view = celestial
	hull_art = art
	screen_point = projection
	station_radius = radius_query
	job_icon = icon_query

func production_sources(bodies: Array, resource: String) -> Array:
	var sources: Array = []
	for slot in range(bodies.size()):
		if bodies[slot]["resource"] == resource:
			sources.append(slot)
	if sources.is_empty() and not bodies.is_empty():
		sources.append(0)
	return sources

func production_rate(system: Dictionary, resource: String) -> float:
	if not ECONOMY.has_station(system) or bool(system.get("planet_blockaded", false)):
		return 0.0
	var output: float = ECONOMY.local_flow(system, "Production", resource)
	if resource == "Organics":
		output = maxf(0.0, output - ECONOMY.eco_organics(system))
	return output

func _draw_planet_cargo_pod(point: Vector2, axis: Vector2, size_factor: float, color: Color, alpha: float) -> void:
	var forward: Vector2 = axis * size_factor
	var side: Vector2 = axis.orthogonal() * size_factor
	var hull: PackedVector2Array = hull_art.polygon(point, forward, side, [Vector2(0.72, 0.32), Vector2(0.40, 0.48), Vector2(-0.55, 0.82), Vector2(-0.82, 0.61), Vector2(-0.82, -0.61), Vector2(-0.55, -0.82), Vector2(0.40, -0.48), Vector2(0.72, -0.32)])
	map_canvas.draw_colored_polygon(hull, Color(Color("#a9bfd2"), alpha))
	var cargo: PackedVector2Array = hull_art.polygon(point, forward, side, [Vector2(0.35, 0.30), Vector2(-0.58, 0.50), Vector2(-0.58, -0.50), Vector2(0.35, -0.30)])
	map_canvas.draw_colored_polygon(cargo, Color(color, alpha))
	for sign in [-1.0, 1.0]:
		var jet: Vector2 = point - forward * 0.38 + side * sign * 0.79
		map_canvas.draw_circle(jet, size_factor * 0.24, Color(Color("#526b80"), alpha), true)
		map_canvas.draw_line(jet - forward * 0.18, jet - forward * 0.67, Color(Color("#a1eaff"), alpha * 0.85), maxf(0.2, size_factor * 0.20), true)

func draw_upgrade_deliveries(state: Dictionary, index: int, center: Vector2, radius: float, detail: float) -> void:
	if detail < 0.05:
		return
	var system: Dictionary = state["planets"][index]
	var bodies: Array = celestial_view.system_visual(index, state)["bodies"]
	var elapsed: float = celestial_view.orbit_time(state)
	for item in system["queue"]:
		if not item.has("delivery_slot"):
			continue
		var slot: int = int(item["delivery_slot"])
		if slot < 0 or slot >= bodies.size():
			continue
		var fraction: float = 1.0 - clampf(float(item["delivery_remaining"]) / ECONOMY.PLANET_UPGRADE_DELIVERY_TIME, 0.0, 1.0)
		var origin: Vector2 = screen_point.call(ECONOMY.station_position(state, index, elapsed))
		var destination: Vector2 = center + celestial_view.body_position(bodies[slot], radius, elapsed)
		if item["kind"] in ["economy_building", "production"]:
			destination += ECONOMY.planetary_building_offset(radius * float(bodies[slot]["size"]) * 0.55, str(item["target"]))
		var point: Vector2 = origin.lerp(destination, fraction)
		var pod_size: float = clampf(radius * 0.025, 2.0, 8.0) * 0.75
		var color: Color = HUD.COLORS.get(str(item["target"]), Color("#d7b774")) if item["kind"] in ["economy_building", "production"] else Color("#d7b774")
		_draw_planet_cargo_pod(point, origin.direction_to(destination), pod_size, color, detail)
		var icon: Texture2D = job_icon.call(item, int(system["owner"]))
		var icon_size: float = pod_size * 0.85
		if icon_size >= 4.0:
			map_canvas.draw_texture_rect(icon, Rect2(point - Vector2.ONE * icon_size * 0.5, Vector2.ONE * icon_size), false, Color(1.0, 1.0, 1.0, detail))

# Surface structures follow their planet and grow from their delivery site.
# No live resource effects are exposed for last-seen enemy worlds.
func draw_planet_buildings(system: Dictionary, bodies: Array, slot: int, point: Vector2, radius: float, detail: float, elapsed: float, remembered: bool) -> void:
	if radius < 5.0 or detail < 0.05 or int(system.get("owner", 0)) <= 0:
		return
	for resource in ECONOMY.RESOURCES:
		var level: int = ECONOMY.planet_building_level(system, bodies, slot, resource)
		if level <= 0:
			continue
		var offset: Vector2 = ECONOMY.planetary_building_offset(radius, resource)
		var anchor: Vector2 = point + offset
		var outward: Vector2 = offset.normalized()
		var tangent: Vector2 = outward.orthogonal()
		var width: float = maxf(2.0, radius * 0.24)
		# Diminishing growth keeps advanced towers readable without hiding planets.
		var height: float = maxf(3.0, radius * (0.26 + 0.22 * log(float(level))))
		var tint: Color = HUD.COLORS[resource]
		# Seat both bottom corners on the circumference.
		var half: float = width * 0.5
		var inset: float = radius - sqrt(maxf(0.0, radius * radius - half * half))
		var foot: Vector2 = anchor - outward * inset
		var top: Vector2 = anchor + outward * height
		var left: Vector2 = tangent * half
		var right: Vector2 = -left
		map_canvas.draw_colored_polygon(PackedVector2Array([foot + left, foot + right, top + right, top + left]), Color(tint.darkened(0.28), detail))
		var stripe: Vector2 = tangent * width * 0.28
		map_canvas.draw_colored_polygon(PackedVector2Array([foot + left, foot + left - stripe, top + left - stripe, top + left]), Color(tint, detail))
		var roof: float = maxf(1.0, width * 0.12)
		var roof_top: Vector2 = top + outward * roof
		map_canvas.draw_colored_polygon(PackedVector2Array([top + left, top + right, roof_top + right, roof_top + left]), Color(tint.lightened(0.25), detail))
		if remembered:
			continue
		var cycle: Dictionary = system.get("planet_production_cycles", {}).get(resource, {})
		var progress: float = clampf(float(cycle.get("progress", 0.0)) / ECONOMY.PLANET_PRODUCTION_DISPLAY_CYCLE, 0.0, 1.0)
		var bar_width: float = maxf(5.0, width)
		var indicator: Vector2 = roof_top + outward * (4.0 + bar_width * 0.35)
		var bar := Rect2(indicator - Vector2(bar_width * 0.5, 1.0), Vector2(bar_width, 2.0))
		map_canvas.draw_rect(bar, Color(Color("#152331"), detail))
		if progress > 0.0:
			map_canvas.draw_rect(Rect2(bar.position, Vector2(bar_width * progress, 2.0)), Color(tint, detail))
		var age: float = elapsed - float(cycle.get("completed_at", -1.0))
		var amount: float = float(cycle.get("last_amount", 0.0)) * float(level) / maxf(1.0, float(system.get("buildings", {}).get(resource, 0)))
		if amount > ECONOMY.EPS and age >= 0.0 and age < 0.9:
			var label: String = "+%s" % String.num(amount, 3)
			var font: Font = ThemeDB.fallback_font
			var label_width: float = font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			var text_at: Vector2 = indicator + outward * (7.0 + age * 12.0) + Vector2(-label_width * 0.5, 3.0)
			map_canvas.draw_string_outline(font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(Color("#0a111b"), detail * (1.0 - age / 0.9)))
			map_canvas.draw_string(font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(tint, detail * (1.0 - age / 0.9)))
