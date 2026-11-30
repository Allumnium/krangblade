extends RefCounted
## Client logistics lens widget and resource/traffic presentation.
## Reads the same simulation queries as the match; does not dispatch gameplay orders.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")
const CELESTIAL_VIEW = preload("res://scripts/celestial_view.gd")
const CAMERA_VIEW = preload("res://scripts/camera_view.gd")

var map_canvas: Control
var logistics_overlay: Control
var celestial_view: CELESTIAL_VIEW
var camera: CAMERA_VIEW
var screen_point: Callable
var station_radius: Callable
var fit_query: Callable
var local_player: Callable
var population_texture: Callable
var refresh_match: Callable
var logistics_lens: Button
var active_lens: String = ""
var ship_flags_enabled: bool = true
var ship_flags_lens: Button
# Local observed traffic only; fixed spatial budget, no network traffic.
const TRAFFIC_AXIS: int = 128
const TRAFFIC_INTERVAL: float = 0.5
const TRAFFIC_DEPOSIT: float = 0.25
const TRAFFIC_HALF_LIFE: float = 60.0
const TRAFFIC_MIN_WEIGHT: float = 0.02
const TRAFFIC_UPLOAD_INTERVAL_MS: int = 200
var traffic_enabled: bool = true
var traffic_lens: Button
var traffic_sprite: Sprite2D
var traffic_material: ShaderMaterial
var traffic_texture: ImageTexture
var traffic_counts: Dictionary = {}
var traffic_extent: Vector2 = Vector2.ZERO
var traffic_dimensions: Vector2i = Vector2i.ONE
var traffic_last_sample: float = -1.0
var traffic_last_upload: int = -1
var traffic_seed: int = -1
var traffic_dirty: Dictionary = {}
var traffic_image: Image

func build_traffic_layer(parent: Control) -> void:
	traffic_sprite = Sprite2D.new()
	traffic_sprite.centered = false
	traffic_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform sampler2D claim_low : filter_linear, repeat_disable;
uniform sampler2D claim_high : filter_linear, repeat_disable;
uniform sampler2D claim_extra : filter_linear, repeat_disable;
uniform bool has_claims = false;
uniform float claim_threshold = 0.0745098;
void fragment() {
	vec4 trail = texture(TEXTURE, UV);
	if (has_claims) {
		vec4 v = max(max(texture(claim_low, UV), texture(claim_high, UV)), texture(claim_extra, UV));
		float strongest = max(max(v.r, v.g), max(v.b, v.a));
		trail.a *= 1.0 - smoothstep(claim_threshold - 0.008, claim_threshold, strongest);
	}
	COLOR = trail;
}
"""
	traffic_material = ShaderMaterial.new()
	traffic_material.shader = shader
	traffic_material.set_shader_parameter("claim_threshold", float(ECONOMY.TERRITORY_CLAIM_THRESHOLD) / 255.0)
	traffic_sprite.material = traffic_material
	parent.add_child(traffic_sprite)
	traffic_sprite.hide()

func position_traffic(origin: Vector2, display_size: Vector2) -> void:
	if not is_instance_valid(traffic_sprite):
		return
	traffic_sprite.position = origin
	traffic_sprite.scale = display_size / Vector2(traffic_dimensions)

func _toggle_traffic() -> void:
	traffic_enabled = not traffic_enabled
	if traffic_enabled:
		traffic_last_upload = -1 # Refresh accumulated changes even if paused.
	traffic_lens.set_pressed_no_signal(traffic_enabled)
	traffic_sprite.visible = traffic_enabled and traffic_texture != null
	map_canvas.queue_redraw()

func sample_traffic(state: Dictionary, poses: Dictionary, map_extent: Vector2, empire_color: Callable) -> void:
	var now: float = float(state.get("elapsed", 0.0))
	var seed: int = int(state["map"].get("seed", 0))
	if seed != traffic_seed or map_extent != traffic_extent or now < traffic_last_sample:
		traffic_seed = seed
		traffic_extent = map_extent
		var factor: float = float(TRAFFIC_AXIS) / maxf(1.0, maxf(map_extent.x, map_extent.y))
		traffic_dimensions = Vector2i(maxi(2, ceili(map_extent.x * factor)), maxi(2, ceili(map_extent.y * factor)))
		traffic_counts.clear()
		traffic_dirty.clear()
		traffic_image = Image.create(traffic_dimensions.x, traffic_dimensions.y, false, Image.FORMAT_RGBA8)
		traffic_last_sample = -1.0
		traffic_last_upload = -1
		traffic_texture = null
		traffic_sprite.texture = null
		traffic_sprite.hide()
	if now - traffic_last_sample < TRAFFIC_INTERVAL or int(state.get("time_speed", 1)) <= 0:
		_upload_traffic(empire_color)
		return
	var decay: float = pow(0.5, maxf(0.0, now - traffic_last_sample) / TRAFFIC_HALF_LIFE)
	if traffic_last_sample >= 0.0:
		for index in traffic_counts.keys():
			var counts: Dictionary = traffic_counts[index]
			for owner in counts.keys():
				var remaining: float = float(counts[owner]) * decay
				if remaining < TRAFFIC_MIN_WEIGHT:
					counts.erase(owner)
				else:
					counts[owner] = remaining
			if counts.is_empty():
				traffic_counts.erase(index)
			traffic_dirty[index] = true
	traffic_last_sample = now
	# Poses are already visibility-filtered, including cloak and shared vision.
	# Accumulate moving hull samples, not idle fleets, probes or structures.
	for pose in poses.values():
		var owner: int = int(pose.get("owner", 0))
		if owner <= 0 or not ECONOMY.SHIP_KINDS.has(str(pose["kind"])) or (pose["velocity"] as Vector2).length_squared() <= 1.0:
			continue
		var uv: Vector2 = (pose["world"] as Vector2) / traffic_extent.max(Vector2.ONE)
		if uv.x < 0.0 or uv.y < 0.0 or uv.x >= 1.0 or uv.y >= 1.0:
			continue
		var cell := Vector2i((uv * Vector2(traffic_dimensions)).floor())
		var index: int = cell.y * traffic_dimensions.x + cell.x
		var counts: Dictionary = traffic_counts.get(index, {})
		var old: float = float(counts.get(owner, 0.0))
		if old >= 65535:
			continue
		counts[owner] = minf(65535.0, old + TRAFFIC_DEPOSIT)
		traffic_counts[index] = counts
		traffic_dirty[index] = true
	_upload_traffic(empire_color)

func _upload_traffic(empire_color: Callable) -> void:
	if traffic_dirty.is_empty() or not traffic_enabled:
		return
	var ticks: int = Time.get_ticks_msec()
	if traffic_last_upload >= 0 and ticks - traffic_last_upload < TRAFFIC_UPLOAD_INTERVAL_MS:
		return
	traffic_last_upload = ticks
	var palette: Dictionary = {}
	for index in traffic_dirty:
		var counts: Dictionary = traffic_counts.get(index, {})
		var total: float = 0.0
		var rgb: Vector3 = Vector3.ZERO
		for owner in counts:
			if not palette.has(owner):
				palette[owner] = empire_color.call(int(owner))
			var tint: Color = palette[owner]
			var weight: float = log(1.0 + float(counts[owner]))
			total += weight
			rgb += Vector3(tint.r, tint.g, tint.b) * weight
		if total <= 0.0:
			traffic_image.set_pixel(int(index) % traffic_dimensions.x, floori(float(index) / traffic_dimensions.x), Color(0, 0, 0, 0))
			continue
		rgb /= total
		traffic_image.set_pixel(int(index) % traffic_dimensions.x, floori(float(index) / traffic_dimensions.x), Color(rgb.x, rgb.y, rgb.z, minf(0.15, total * 0.025)))
	traffic_dirty.clear()
	if traffic_texture == null:
		traffic_texture = ImageTexture.create_from_image(traffic_image)
		traffic_sprite.texture = traffic_texture
	else:
		traffic_texture.update(traffic_image)
	traffic_sprite.show()


func configure(canvas: Control, overlay: Control, celestial: CELESTIAL_VIEW, camera_view: CAMERA_VIEW, projection: Callable, radius_query: Callable, fit: Callable, player_query: Callable, icon_query: Callable, refresh_query: Callable) -> void:
	map_canvas = canvas
	logistics_overlay = overlay
	celestial_view = celestial
	camera = camera_view
	screen_point = projection
	station_radius = radius_query
	fit_query = fit
	local_player = player_query
	population_texture = icon_query
	refresh_match = refresh_query

func build(parent: Container, strip_width: float, make_button: Callable, make_icon: Callable) -> void:
	logistics_lens = make_button.call("", _toggle_lens.bind("logistics"), parent, false)
	# Linked cargo crates suggest the resource storage / logistics overlay.
	logistics_lens.icon = make_icon.call('<rect x="3" y="3" width="10" height="10" rx="1"/><rect x="19" y="19" width="10" height="10" rx="1"/><path d="M13 8H24V19M20 15L24 19L28 15M8 3V7M24 24V29"/>', 32)
	logistics_lens.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	logistics_lens.expand_icon = true
	logistics_lens.add_theme_constant_override("icon_max_width", 24)
	logistics_lens.custom_minimum_size = Vector2.ONE * strip_width
	logistics_lens.toggle_mode = true
	logistics_lens.set_pressed_no_signal(active_lens == "logistics")
	logistics_lens.focus_mode = Control.FOCUS_NONE
	logistics_lens.tooltip_text = "Logistics lens · System resource storage"
	ship_flags_lens = make_button.call("", _toggle_ship_flags, parent, false)
	ship_flags_lens.icon = make_icon.call('<path d="M16 3L26 24L16 20L6 24Z"/><circle cx="16" cy="25" r="4" fill="#fff"/>', 32)
	ship_flags_lens.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ship_flags_lens.expand_icon = true
	ship_flags_lens.add_theme_constant_override("icon_max_width", 24)
	ship_flags_lens.custom_minimum_size = Vector2.ONE * strip_width
	ship_flags_lens.toggle_mode = true
	ship_flags_lens.focus_mode = Control.FOCUS_NONE
	ship_flags_lens.tooltip_text = "Flags · Combat: swords · Specialist: eye · Economy: cube · Builder: wrench · Station: rings"
	ship_flags_lens.set_pressed_no_signal(ship_flags_enabled)
	traffic_lens = make_button.call("", _toggle_traffic, parent, false)
	traffic_lens.icon = make_icon.call('<path d="M4 26C7 8 18 25 28 5M4 18C10 3 18 16 23 5M12 28C17 17 27 23 29 14"/>', 32)
	traffic_lens.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	traffic_lens.expand_icon = true
	traffic_lens.add_theme_constant_override("icon_max_width", 24)
	traffic_lens.custom_minimum_size = Vector2.ONE * strip_width
	traffic_lens.toggle_mode = true
	traffic_lens.focus_mode = Control.FOCUS_NONE
	traffic_lens.tooltip_text = "Pheromones · Recent observed ship traffic outside territory"
	traffic_lens.set_pressed_no_signal(traffic_enabled)

func _toggle_ship_flags() -> void:
	ship_flags_enabled = not ship_flags_enabled
	ship_flags_lens.set_pressed_no_signal(ship_flags_enabled)
	map_canvas.queue_redraw()


func _toggle_lens(kind: String) -> void:
	refresh_match.call()
	active_lens = "" if active_lens == kind else kind
	logistics_lens.set_pressed_no_signal(active_lens == "logistics")
	map_canvas.queue_redraw()

func draw(state: Dictionary, font: Font) -> void:
	if active_lens != "logistics":
		return
	var team: int = ECONOMY._combat_group(state, local_player.call())
	var points: Array = state["map"]["points"]
	for i in range(points.size()):
		var system: Dictionary = state["planets"][i]
		if int(system["owner"]) == 0 or ECONOMY._combat_group(state, int(system["owner"])) != team or not ECONOMY.discovered(state, local_player.call(), "planets", i):
			continue
		if not ECONOMY.has_station(system):
			continue
		var pos: Vector2 = screen_point.call(ECONOMY.station_position(state, i, float(state["elapsed"])))
		var radius: float = station_radius.call()
		if not Rect2(Vector2.ZERO, map_canvas.size).grow(radius + 80.0).has_point(pos):
			continue
		var spacing: float = float(celestial_view.system_visual(i, state)["spacing"]) * fit_query.call() * camera.zoom
		var scale: float = clampf(spacing / 150.0, 0.22, 1.0)
		var origin: Vector2 = pos + Vector2(-94.0 * scale, radius + 5.0 * scale)
		logistics_overlay.draw_rect(Rect2(origin - Vector2.ONE * 3.0 * scale, Vector2(194, 34.0 + 32.0 * float(maxi(0, ceili(float(ECONOMY.RESOURCES.size()) / 3.0) - 1))) * scale), Color("#0c192899"))
		for r in range(ECONOMY.RESOURCES.size()):
			var resource: String = ECONOMY.RESOURCES[r]
			var cell: Vector2 = origin + Vector2(float(r % 3) * 47.0, floorf(float(r) / 3.0) * 32.0) * scale
			var fraction: float = clampf(float(system["stock"][resource]) / ECONOMY.storage_capacity(system, resource), 0.0, 1.0)
			logistics_overlay.draw_rect(Rect2(cell, Vector2(44, 14) * scale), Color("#263b5080"))
			logistics_overlay.draw_rect(Rect2(cell, Vector2(44.0 * fraction, 14) * scale), HUD.COLORS[resource].darkened(0.4))
			logistics_overlay.draw_texture_rect(HUD.ICONS[resource], Rect2(cell, Vector2(13, 13) * scale), false)
			if scale >= 0.8:
				logistics_overlay.draw_string(font, cell + Vector2(15, 11) * scale, UI_TEXT.resource_amount(float(system["stock"][resource]), 0, true), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
			var grade: int = ECONOMY.specialization_grade(system, resource)
			if grade != 0 and scale >= 0.55:
				var badge_pos: Vector2 = cell + Vector2(8, 16) * scale
				logistics_overlay.draw_texture_rect(HUD.ICONS[resource], Rect2(badge_pos, Vector2(11, 11) * scale), false)
				var marks: String = ("+" if grade > 0 else "-").repeat(absi(grade))
				logistics_overlay.draw_string(font, badge_pos + Vector2(13, 10) * scale, marks, HORIZONTAL_ALIGNMENT_LEFT, -1, maxi(9, roundi(13 * scale)), Color("#79e59a") if grade > 0 else Color("#ff7777"))
		var pop_cell: Vector2 = origin + Vector2(141, 0) * scale
		var population: float = float(system["population"])
		logistics_overlay.draw_rect(Rect2(pop_cell, Vector2(50, 14) * scale), Color("#263b5080"))
		logistics_overlay.draw_texture_rect(population_texture.call(24), Rect2(pop_cell, Vector2(13, 13) * scale), false)
		if scale >= 0.8:
			logistics_overlay.draw_string(font, pop_cell + Vector2(15, 11) * scale, "%.1fk" % (population / 1000.0) if population >= 1000 else str(int(population)), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color.WHITE)
	# Aggregate loaded shipments at their origin and final destination.
	var traffic: Dictionary = {}
	for ship in state["ships"]:
		if ECONOMY._combat_group(state, int(ship["owner"])) != team or ship["kind"] != "ship" or ECONOMY._cargo_total(ship) <= ECONOMY.EPS:
			continue
		for endpoint in ["source", "dest"]:
			var node: int = int(ship.get(endpoint, -1))
			if node < 0 or node >= points.size():
				continue
			var lane: Array[int] = ECONOMY._path(state, ECONOMY.planet_teams(state), int(state["planets"][node]["team"]) if state["planets"][node].has("team") else int(ECONOMY.planet_teams(state)[node]), int(ship["source"]), int(ship["dest"]), {})
			if lane.size() < 2:
				continue
			var neighbor: int = lane[1] if endpoint == "source" else lane[lane.size() - 2]
			if not traffic.has(node):
				traffic[node] = {}
			var key: Vector2i = Vector2i(neighbor, 0 if endpoint == "source" else 1)
			if not traffic[node].has(key):
				traffic[node][key] = ECONOMY.empty_stock()
			for resource in ECONOMY.RESOURCES:
				traffic[node][key][resource] += float(ship["cargo"][resource])
	for node in traffic:
		if ECONOMY._combat_group(state, int(state["planets"][node]["owner"])) != team or not ECONOMY.has_station(state["planets"][node]) or not ECONOMY.discovered(state, local_player.call(), "planets", node):
			continue
		var center: Vector2 = screen_point.call(ECONOMY.station_position(state, node, float(state["elapsed"])))
		var radius: float = station_radius.call()
		for key in traffic[node]:
			var endpoint: String = "source" if key.y == 0 else "dest"
			for k in range(ECONOMY.RESOURCES.size()):
				var resource: String = ECONOMY.RESOURCES[k]
				var cargo: float = traffic[node][key][resource]
				if cargo <= ECONOMY.EPS:
					continue
				var radial: Vector2 = (screen_point.call(points[key.x]) - center).normalized()
				var axis: Vector2 = radial if endpoint == "source" else -radial
				var normal: Vector2 = axis.orthogonal()
				var base: Vector2 = center + radial * minf(radius + 24.0 + float(k) * 13.0, center.distance_to(screen_point.call(points[key.x])) * 0.48)
				var count: int = clampi(ceili(3.0 * cargo / ECONOMY.CARGO_CAPACITY), 1, 3)
				logistics_overlay.draw_texture_rect(HUD.ICONS[resource], Rect2(base + radial * 14.0 - Vector2(5, 5), Vector2(10, 10)), false)
				for j in range(count):
					var tip: Vector2 = base + axis * float(j * 5)
					logistics_overlay.draw_polyline(PackedVector2Array([tip - axis * 4.0 + normal * 3.0, tip, tip - axis * 4.0 - normal * 3.0]), HUD.COLORS[resource], 1.5, true)

