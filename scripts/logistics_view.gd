extends RefCounted
## Client-local Ship trails presentation; no gameplay orders or network state.
const ECONOMY = preload("res://scripts/economy_rules.gd")

var map_canvas: Control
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

# Historical traffic shares the live trail raster, filtering and opacity curve,
# but is not deposited in the decaying live traffic counts.
var historical_texture: ImageTexture
var historical_key: Array = []

static func _trail_opacity(weight: float) -> float:
	return minf(0.15, weight * 0.025)

func historical_trail(legs: Array, revealed: int, extent: Vector2, tint: Color) -> ImageTexture:
	var key: Array = [legs, revealed, extent, tint]
	if key == historical_key and historical_texture != null:
		return historical_texture
	historical_key = key.duplicate(true)
	var factor: float = float(TRAFFIC_AXIS) / maxf(1.0, maxf(extent.x, extent.y))
	var dims := Vector2i(maxi(2, ceili(extent.x * factor)), maxi(2, ceili(extent.y * factor)))
	var raster := Image.create(dims.x, dims.y, false, Image.FORMAT_RGBA8)
	var color := Color(tint, _trail_opacity(log(1.0 + 65535.0)))
	for i in range(mini(revealed, legs.size())):
		var leg: Array = legs[i]
		for j in range(1, leg.size()):
			var a: Vector2 = leg[j - 1] / extent.max(Vector2.ONE) * Vector2(dims)
			var b: Vector2 = leg[j] / extent.max(Vector2.ONE) * Vector2(dims)
			var steps: int = maxi(1, ceili(a.distance_to(b) * 2.0))
			for k in range(steps + 1):
				var cell := Vector2i(a.lerp(b, float(k) / steps).floor())
				if Rect2i(Vector2i.ZERO, dims).has_point(cell):
					raster.set_pixel(cell.x, cell.y, color)
	historical_texture = ImageTexture.create_from_image(raster)
	return historical_texture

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
		traffic_image.set_pixel(int(index) % traffic_dimensions.x, floori(float(index) / traffic_dimensions.x), Color(rgb.x, rgb.y, rgb.z, _trail_opacity(total)))
	traffic_dirty.clear()
	if traffic_texture == null:
		traffic_texture = ImageTexture.create_from_image(traffic_image)
		traffic_sprite.texture = traffic_texture
	else:
		traffic_texture.update(traffic_image)
	traffic_sprite.show()


func configure(canvas: Control) -> void:
	map_canvas = canvas

func build(parent: Container, strip_width: float, make_button: Callable, make_icon: Callable) -> void:
	traffic_lens = make_button.call("", _toggle_traffic, parent, false)
	traffic_lens.icon = make_icon.call('<path d="M4 26C7 8 18 25 28 5M4 18C10 3 18 16 23 5M12 28C17 17 27 23 29 14"/>', 32)
	traffic_lens.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	traffic_lens.expand_icon = true
	traffic_lens.add_theme_constant_override("icon_max_width", 24)
	traffic_lens.custom_minimum_size = Vector2.ONE * strip_width
	traffic_lens.toggle_mode = true
	traffic_lens.focus_mode = Control.FOCUS_NONE
	traffic_lens.tooltip_text = "Ship trails"
	traffic_lens.set_pressed_no_signal(traffic_enabled)
