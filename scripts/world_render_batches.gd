extends RefCounted
## Per-match GPU instance batches and their texture/extent caches.
## The match decides draw order and submits projected geometry; no gameplay state.
const HUD = preload("res://scripts/ui_theme.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const CELESTIAL_VIEW = preload("res://scripts/celestial_view.gd")
const BLASTER_MUZZLES := {
	"scout": [Vector2(11, 0)],
	"fighter": [Vector2(1, -5), Vector2(1, 5)],
	"cruiser": [Vector2(17, 0), Vector2(5, -10), Vector2(5, 10)],
	"destroyer": [Vector2(34, -5), Vector2(34, 5), Vector2(14, -15), Vector2(14, 15)]
}
const CLOAK_OPACITY: float = 0.30
const EXHAUST_SIZE_MULTIPLIER: float = 2.0
var map_canvas: Control
const SHIP_FLAG_RADIUS: float = 4.0
const STATION_FLAG_RADIUS: float = SHIP_FLAG_RADIUS * 2.0
const FLAG_FADE_START_SCALE: float = 0.28
const FLAG_FADE_END_SCALE: float = 0.72

static func ship_flag_opacity(art_scale: float) -> float:
	return 1.0 - smoothstep(FLAG_FADE_START_SCALE, FLAG_FADE_END_SCALE, art_scale)
const FLAG_COMBAT: int = 0
const FLAG_SPECIALIST: int = 1
const FLAG_ECONOMY: int = 2
const FLAG_STATION: int = 3
const FLAG_BUILDER: int = 4
const FLAG_COLONY: int = 5
const FLAG_ARMADA_MEMBER: int = 6
const FLAG_PIRATE_BASE: int = 7
const ARMADA_MEMBER_RADIUS: float = 1.5
const FLAG_LIGHT_RADIUS: float = 95.0
const FLAG_LIGHT_STRENGTH: float = 0.70
var mobile_hulls: Node2D
var structure_hulls: Node2D
var shipyard_hulls: Node2D
var station_connectors: Node2D
var station_connector_segments: Array = []
var station_hulls: Node2D
var outpost_hulls: Node2D
var ship_flag_batch: MultiMeshInstance2D
var ship_flag_entries: Array = []
var sensor_flag_batch: MultiMeshInstance2D
var sensor_flag_entries: Array = []
var station_name_overlay: Control
var structure_icon_overlay: Control
var fleet_count_overlay: Control
var fleet_count_entries: Array = []
var structure_icons: Array = []
var station_name_entries: Array = []
var health_batch: MultiMeshInstance2D
var ring_batch: MultiMeshInstance2D
var health_entries: Array = []
var ring_entries: Array = []
var selection_rings_enabled: bool = true
var beam_batch: MultiMeshInstance2D
var projectile_batch: MultiMeshInstance2D
var beam_instances: Array = []
var projectile_instances: Array = []
var exhaust_batch: MultiMeshInstance2D
var exhaust_instances: Array = []
var exhaust_extents: Dictionary = {}
var overview_batches: Dictionary = {}
var overview_instances: Dictionary = {}
var cloaked_overview_batches: Dictionary = {}
var cloaked_overview_instances: Dictionary = {}
var resource_glow_texture: Texture2D
var lamp_glow_batch: MultiMeshInstance2D
var lamp_glow_entries: Array = []
const HULL_LIGHTING = preload("res://assets/shaders/world_hull_lighting.gdshader")
const SHIELD_GLOW = preload("res://assets/shaders/ship_shield_glow.gdshader")
var shield_glow_material: ShaderMaterial
var vector_lighting: ShaderMaterial
var authored_lighting: Dictionary = {}
var world_lights: Array = []
var shadow_discs: Array = []
var shadow_uniforms := PackedVector4Array()
var planet_lighting: ShaderMaterial
var metal_planet_lighting: Array[ShaderMaterial] = []

func _lighting_material(kind: String, variant: int = 0) -> ShaderMaterial:
	var material := ShaderMaterial.new()
	material.shader = HULL_LIGHTING
	material.set_shader_parameter("authored_sprite", HULL_ART.has_authored_sprite(kind))
	if kind == "science_ship":
		material.set_shader_parameter("normal_map", preload("res://assets/sprites/science-vessel/pixellab-top-down-science-vessel-space--1795754091586_n.png"))
		material.set_shader_parameter("occlusion_map", preload("res://assets/sprites/science-vessel/pixellab-top-down-science-vessel-space--1795754091586_o.png"))
		material.set_shader_parameter("height_map", preload("res://assets/sprites/science-vessel/pixellab-top-down-science-vessel-space--1795754091586_p.png"))
		material.set_shader_parameter("specular_map", preload("res://assets/sprites/science-vessel/pixellab-top-down-science-vessel-space--1795754091586_s.png"))
	elif kind == "scout":
		material.set_shader_parameter("normal_map", ImageTexture.create_from_image(HULL_ART.sprite_cell(preload("res://assets/sprites/scout/pixellab-top-down-white-slim-spaceship--1795945015633_n.png"), HULL_ART.SCOUT_GRID, HULL_ART.SCOUT_GRID, variant)))
		material.set_shader_parameter("occlusion_map", ImageTexture.create_from_image(HULL_ART.sprite_cell(preload("res://assets/sprites/scout/pixellab-top-down-white-slim-spaceship--1795945015633_o.png"), HULL_ART.SCOUT_GRID, HULL_ART.SCOUT_GRID, variant)))
		material.set_shader_parameter("height_map", ImageTexture.create_from_image(HULL_ART.sprite_cell(preload("res://assets/sprites/scout/pixellab-top-down-white-slim-spaceship--1795945015633_p.png"), HULL_ART.SCOUT_GRID, HULL_ART.SCOUT_GRID, variant)))
		material.set_shader_parameter("specular_map", ImageTexture.create_from_image(HULL_ART.sprite_cell(preload("res://assets/sprites/scout/pixellab-top-down-white-slim-spaceship--1795945015633_s.png"), HULL_ART.SCOUT_GRID, HULL_ART.SCOUT_GRID, variant)))
	elif kind == "fighter":
		material.set_shader_parameter("normal_map", _fighter_map(preload("res://assets/sprites/fighters/pixellab-top-down-white-large-space-shi-1795757475423_n.png"), variant))
		material.set_shader_parameter("occlusion_map", _fighter_map(preload("res://assets/sprites/fighters/pixellab-top-down-white-large-space-shi-1795757475423_o.png"), variant))
		material.set_shader_parameter("height_map", _fighter_map(preload("res://assets/sprites/fighters/pixellab-top-down-white-large-space-shi-1795757475423_p.png"), variant))
		material.set_shader_parameter("specular_map", _fighter_map(preload("res://assets/sprites/fighters/pixellab-top-down-white-large-space-shi-1795757475423_s.png"), variant))
	elif kind == "ship":
		material.set_shader_parameter("normal_map", _freighter_map(preload("res://assets/sprites/freighters/pixellab-top-down-white-large-space-shi-1796170314333_n.png"), variant))
		material.set_shader_parameter("occlusion_map", _freighter_map(preload("res://assets/sprites/freighters/pixellab-top-down-white-large-space-shi-1796170314333_o.png"), variant))
		material.set_shader_parameter("height_map", _freighter_map(preload("res://assets/sprites/freighters/pixellab-top-down-white-large-space-shi-1796170314333_p.png"), variant))
		material.set_shader_parameter("specular_map", _freighter_map(preload("res://assets/sprites/freighters/pixellab-top-down-white-large-space-shi-1796170314333_s.png"), variant))
	elif kind == "miner":
		material.set_shader_parameter("normal_map", _harvester_map(preload("res://assets/sprites/harvester/pixellab-top-down-white-large-space-shi-1795933972030_n.png"), variant))
		material.set_shader_parameter("occlusion_map", _harvester_map(preload("res://assets/sprites/harvester/pixellab-top-down-white-large-space-shi-1795933972030_o.png"), variant))
		material.set_shader_parameter("height_map", _harvester_map(preload("res://assets/sprites/harvester/pixellab-top-down-white-large-space-shi-1795933972030_p.png"), variant))
		material.set_shader_parameter("specular_map", _harvester_map(preload("res://assets/sprites/harvester/pixellab-top-down-white-large-space-shi-1795933972030_s.png"), variant))
	elif kind == "station":
		material.set_shader_parameter("normal_map", preload("res://assets/sprites/space-station/pixellab-white-space-station-with-red-d-1796607597106_n.png"))
		material.set_shader_parameter("occlusion_map", preload("res://assets/sprites/space-station/pixellab-white-space-station-with-red-d-1796607597106_o.png"))
		material.set_shader_parameter("height_map", preload("res://assets/sprites/space-station/pixellab-white-space-station-with-red-d-1796607597106_p.png"))
		material.set_shader_parameter("specular_map", preload("res://assets/sprites/space-station/pixellab-white-space-station-with-red-d-1796607597106_s.png"))
	elif kind == "pirate_base":
		material.set_shader_parameter("normal_map", preload("res://assets/sprites/space-station/pixellab-top-down-circular-white-large--1795936943442_n.png"))
		material.set_shader_parameter("occlusion_map", preload("res://assets/sprites/space-station/pixellab-top-down-circular-white-large--1795936943442_o.png"))
		material.set_shader_parameter("height_map", preload("res://assets/sprites/space-station/pixellab-top-down-circular-white-large--1795936943442_p.png"))
		material.set_shader_parameter("specular_map", preload("res://assets/sprites/space-station/pixellab-top-down-circular-white-large--1795936943442_s.png"))
	elif kind == "shipyard":
		material.set_shader_parameter("normal_map", ImageTexture.create_from_image(HULL_ART.shipyard_image(preload("res://assets/sprites/shipyard/pixellab-top-down-rectangular-white-lar-1795940016505_n.png"))))
		material.set_shader_parameter("occlusion_map", ImageTexture.create_from_image(HULL_ART.shipyard_image(preload("res://assets/sprites/shipyard/pixellab-top-down-rectangular-white-lar-1795940016505_o.png"))))
		material.set_shader_parameter("height_map", ImageTexture.create_from_image(HULL_ART.shipyard_image(preload("res://assets/sprites/shipyard/pixellab-top-down-rectangular-white-lar-1795940016505_p.png"))))
		material.set_shader_parameter("specular_map", ImageTexture.create_from_image(HULL_ART.shipyard_image(preload("res://assets/sprites/shipyard/pixellab-top-down-rectangular-white-lar-1795940016505_s.png"))))
	elif kind == "industry":
		material.set_shader_parameter("normal_map", preload("res://assets/sprites/ind-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612256343_n.png"))
		material.set_shader_parameter("occlusion_map", preload("res://assets/sprites/ind-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612256343_o.png"))
		material.set_shader_parameter("height_map", preload("res://assets/sprites/ind-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612256343_p.png"))
		material.set_shader_parameter("specular_map", preload("res://assets/sprites/ind-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612256343_s.png"))
		material.set_shader_parameter("module_emitter", HULL_ART.INDUSTRY_EMITTER)
		material.set_shader_parameter("module_emitter_color", Vector3(1.0, 0.35, 0.035))
	elif kind == "agriculture":
		material.set_shader_parameter("normal_map", preload("res://assets/sprites/ag-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612243152_n.png"))
		material.set_shader_parameter("occlusion_map", preload("res://assets/sprites/ag-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612243152_o.png"))
		material.set_shader_parameter("height_map", preload("res://assets/sprites/ag-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612243152_p.png"))
		material.set_shader_parameter("specular_map", preload("res://assets/sprites/ag-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612243152_s.png"))
		material.set_shader_parameter("module_emitter", HULL_ART.AGRICULTURE_EMITTER)
		material.set_shader_parameter("module_emitter_color", Vector3(0.25, 0.68, 0.43))
	elif kind == "warehouse":
		material.set_shader_parameter("normal_map", preload("res://assets/sprites/warehouse-module/pixellab-white-space-warehouse-with-red-1796612027006 (1)_n.png"))
	return material

func _harvester_map(atlas: Texture2D, variant: int = 0) -> Texture2D:
	return ImageTexture.create_from_image(HULL_ART.sprite_cell(atlas, HULL_ART.HARVESTER_GRID, HULL_ART.HARVESTER_GRID, variant))

func _freighter_map(atlas: Texture2D, variant: int = 0) -> Texture2D:
	return ImageTexture.create_from_image(HULL_ART.sprite_cell(atlas, HULL_ART.FREIGHTER_GRID, HULL_ART.FREIGHTER_GRID, variant))

func _fighter_map(atlas: Texture2D, variant: int = 0) -> Texture2D:
	return ImageTexture.create_from_image(HULL_ART.sprite_cell(atlas, HULL_ART.FIGHTER_GRID, HULL_ART.FIGHTER_GRID, variant))

# Allocate only designs actually rendered, and share them between colors.
func _variant_lighting(kind: String, variant: int) -> ShaderMaterial:
	if variant == 0:
		return authored_lighting.get(kind, vector_lighting)
	var key: String = "%s:%d" % [kind, variant]
	if not authored_lighting.has(key):
		var material: ShaderMaterial = _lighting_material(kind, variant)
		for parameter in ["light_points", "light_colors", "light_count"]:
			material.set_shader_parameter(parameter, vector_lighting.get_shader_parameter(parameter))
		authored_lighting[key] = material
	return authored_lighting[key]

func _build_metal_planet_materials() -> void:
	for variant in range(CELESTIAL_VIEW.METAL_PLANET_VARIANTS):
		var material: ShaderMaterial = _lighting_material("")
		material.set_shader_parameter("spherical_surface", true)
		material.set_shader_parameter("authored_sprite", true)
		material.set_shader_parameter("normal_map", CELESTIAL_VIEW.metal_planet_map(preload("res://assets/sprites/metal_planet/pixellab-top-down-lustrous-grey-rocky-p-1795763765639_n.png"), variant))
		material.set_shader_parameter("occlusion_map", CELESTIAL_VIEW.metal_planet_map(preload("res://assets/sprites/metal_planet/pixellab-top-down-lustrous-grey-rocky-p-1795763765639_o.png"), variant))
		material.set_shader_parameter("height_map", CELESTIAL_VIEW.metal_planet_map(preload("res://assets/sprites/metal_planet/pixellab-top-down-lustrous-grey-rocky-p-1795763765639_p.png"), variant))
		material.set_shader_parameter("specular_map", CELESTIAL_VIEW.metal_planet_map(preload("res://assets/sprites/metal_planet/pixellab-top-down-lustrous-grey-rocky-p-1795763765639_s.png"), variant))
		metal_planet_lighting.append(material)

func planet_material(body: Dictionary) -> ShaderMaterial:
	if body.get("resource", "") == "Metals":
		return metal_planet_lighting[CELESTIAL_VIEW.metal_planet_variant(int(body["surface_seed"]))]
	return planet_lighting

func set_world_lights(lights: Array, blockers: Array = [], station_blockers: Array = []) -> void:
	world_lights = lights
	shadow_discs = blockers
	var positions := PackedVector4Array()
	var colors := PackedVector4Array()
	var canvas_transform: Transform2D = map_canvas.get_global_transform_with_canvas()
	var radius_scale: float = canvas_transform.x.length()
	positions.resize(16)
	colors.resize(16)
	shadow_uniforms.resize(8)
	for i in range(mini(8, blockers.size())):
		var pos: Vector2 = canvas_transform * (blockers[i][0] as Vector2)
		shadow_uniforms[i] = Vector4(pos.x, pos.y, float(blockers[i][1]) * radius_scale, 0.0)
	for i in range(mini(16, lights.size())):
		var entry: Array = lights[i]
		var pos: Vector2 = canvas_transform * (entry[0] as Vector2)
		var tint: Color = entry[2]
		positions[i] = Vector4(pos.x, pos.y, float(entry[1]) * radius_scale, float(entry[3]))
		var stellar: bool = entry.size() > 5 and bool(entry[5])
		# Alpha encodes 1 + projected stellar ring radius; local lights use zero.
		var ring_radius: float = float(entry[6]) * radius_scale if stellar and entry.size() > 6 else 0.0
		colors[i] = Vector4(tint.r, tint.g, tint.b, 1.0 + ring_radius if stellar else 0.0)
	var station_uniforms := PackedVector4Array()
	station_uniforms.resize(8)
	for i in range(mini(8, station_blockers.size())):
		var at: Vector2 = canvas_transform * (station_blockers[i][0] as Vector2)
		station_uniforms[i] = Vector4(at.x, at.y, float(station_blockers[i][1]) * radius_scale, 0.0)
	var materials: Array = [vector_lighting, planet_lighting]
	materials.append_array(authored_lighting.values())
	materials.append_array(metal_planet_lighting)
	for material in materials:
		material.set_shader_parameter("light_points", positions)
		material.set_shader_parameter("light_colors", colors)
		material.set_shader_parameter("light_count", mini(16, lights.size()))
		if material == planet_lighting or metal_planet_lighting.has(material):
			material.set_shader_parameter("shadow_discs", shadow_uniforms)
			material.set_shader_parameter("shadow_count", mini(8, blockers.size()))
		elif material == authored_lighting.get("shipyard"):
			material.set_shader_parameter("receive_station_shadows", true)
			material.set_shader_parameter("shadow_discs", station_uniforms)
			material.set_shader_parameter("shadow_count", mini(8, station_blockers.size()))

func light_level(point: Vector2, normal: Vector2 = Vector2.ZERO, _receiver: Vector2 = Vector2.INF) -> float:
	var amount: float = 0.20
	for entry in world_lights:
		var ring_radius: float = float(entry[6]) if entry.size() > 6 and bool(entry[5]) else 0.0
		var sample_count: int = 6 if ring_radius > 0.0 else 1
		for sample_index in range(sample_count):
			var source: Vector2 = (entry[0] as Vector2) + Vector2.from_angle(TAU * float(sample_index) / 6.0) * ring_radius
			var delta: Vector2 = source - point
			var falloff: float = maxf(0.0, 1.0 - delta.length() / maxf(0.001, float(entry[1])))
			if falloff <= 0.0:
				continue
			var facing: float = 1.0 if normal.is_zero_approx() else 0.035 + 0.965 * maxf(0.0, normal.dot(delta.normalized()))
			amount += falloff * falloff * float(entry[3]) * facing / float(sample_count)
	if amount > 0.72:
		amount = 0.72 + 0.28 * (1.0 - exp(-(amount - 0.72) / 0.28))
	return clampf(amount, 0.20, 1.0)


# Persistent packed transform staging, one stream per texture/opacity.
class HullInstanceStream:
	var buffer := PackedFloat32Array()
	var count: int = 0
	var draw_order: float = -1.0

	func append_transform(t: Transform2D, flag_light: float, impact: float, module_light: bool) -> void:
		if count * 12 >= buffer.size():
			buffer.resize(maxi(64, count * 2) * 12)
		var offset: int = count * 12
		buffer[offset] = t.x.x
		buffer[offset + 1] = t.y.x
		buffer[offset + 3] = t.origin.x
		buffer[offset + 4] = t.x.y
		buffer[offset + 5] = t.y.y
		buffer[offset + 7] = t.origin.y
		buffer[offset + 8] = flag_light
		buffer[offset + 9] = impact
		buffer[offset + 10] = float(module_light)
		count += 1

func build(canvas: Control) -> void:
	map_canvas = canvas
	vector_lighting = _lighting_material("")
	shield_glow_material = ShaderMaterial.new()
	shield_glow_material.shader = SHIELD_GLOW
	authored_lighting.clear()
	for kind in HULL_ART.AUTHORED_SPRITE_KINDS:
		authored_lighting[kind] = _lighting_material(kind)
	planet_lighting = _lighting_material("")
	planet_lighting.set_shader_parameter("spherical_surface", true)
	_build_metal_planet_materials()
	_build_exhaust_batch()
	lamp_glow_batch = _build_effect_batch(false)
	lamp_glow_batch.texture = _resource_glow()
	var glow_shader := Shader.new()
	glow_shader.code = "shader_type canvas_item; render_mode unshaded, blend_add;"
	var glow_material := ShaderMaterial.new()
	glow_material.shader = glow_shader
	lamp_glow_batch.material = glow_material
	beam_batch = _build_effect_batch(false)
	projectile_batch = _build_effect_batch(true)
	health_batch = _build_effect_batch(false)
	health_batch.z_index = 2
	ring_batch = _build_ring_batch()
	# Keep shipyards above the larger station, but below the smaller Outpost.
	structure_hulls = Node2D.new()
	structure_hulls.show_behind_parent = true
	map_canvas.add_child(structure_hulls)
	var background: Node = map_canvas.get_node_or_null("CelestialBackground")
	map_canvas.move_child(structure_hulls, background.get_index() + 1 if background != null else 0)
	station_connectors = Node2D.new()
	structure_hulls.add_child(station_connectors)
	station_connectors.draw.connect(_draw_station_connectors)
	station_hulls = Node2D.new()
	structure_hulls.add_child(station_hulls)
	shipyard_hulls = Node2D.new()
	structure_hulls.add_child(shipyard_hulls)
	outpost_hulls = Node2D.new()
	structure_hulls.add_child(outpost_hulls)
	mobile_hulls = Node2D.new()
	map_canvas.add_child(mobile_hulls)
	ship_flag_batch = _build_effect_batch(false, true)
	ship_flag_batch.z_index = 3
	# One instanced quad per flag: a role glyph in empire color and a soft halo.
	var flag_shader := Shader.new()
	flag_shader.code = """
shader_type canvas_item;
render_mode unshaded;
varying float role;
void vertex() {
	role = INSTANCE_CUSTOM.x;
}
float segment_distance(vec2 p, vec2 a, vec2 b) {
	vec2 ab = b - a;
	return length(p - a - ab * clamp(dot(p - a, ab) / dot(ab, ab), 0.0, 1.0));
}
// All role geometry uses the same centered UV basis. Keep the
// existing approved silhouettes when migrating from the old Y-flipped basis.
float sword(vec2 p) {
	float blade = segment_distance(p, vec2(-0.52, -0.52), vec2(0.70, 0.70));
	float guard = segment_distance(p, vec2(-0.70, -0.18), vec2(-0.18, -0.70));
	return min(blade, guard);
}
float cube(vec2 p) {
	vec2 top = vec2(0.0, 0.78);
	vec2 left = vec2(-0.70, 0.38);
	vec2 right = vec2(0.70, 0.38);
	vec2 mid = vec2(0.0, -0.02);
	vec2 bottom = vec2(0.0, -0.82);
	vec2 low_left = vec2(-0.70, -0.42);
	vec2 low_right = vec2(0.70, -0.42);
	float d = segment_distance(p, top, left);
	d = min(d, segment_distance(p, top, right));
	d = min(d, segment_distance(p, left, mid));
	d = min(d, segment_distance(p, right, mid));
	d = min(d, segment_distance(p, mid, bottom));
	d = min(d, segment_distance(p, left, low_left));
	d = min(d, segment_distance(p, right, low_right));
	d = min(d, segment_distance(p, low_left, bottom));
	return min(d, segment_distance(p, low_right, bottom));
}
float eye(vec2 p) {
	float outline = abs(length(vec2(p.x, abs(p.y) + 0.65)) - 1.0);
	return min(outline, max(0.0, length(p) - 0.22));
}
float wrench(vec2 p) {
	// Project onto the authored wrench's diagonal axes in the shared basis.
	vec2 q = vec2(dot(p, vec2(-0.7071, 0.7071)), dot(p, vec2(0.7071, 0.7071)));
	float handle = segment_distance(q, vec2(0.0, -0.70), vec2(0.0, 0.20));
	float jaw = max(abs(length(q - vec2(0.0, 0.43)) - 0.32), q.y - 0.52);
	return min(handle, jaw);
}
float colony_flag(vec2 p) {
	vec2 top = vec2(0.55, -0.70);
	vec2 tip = vec2(-0.70, -0.70);
	vec2 notch = vec2(-0.42, -0.35);
	vec2 lower_tip = vec2(-0.70, 0.0);
	vec2 base = vec2(0.55, 0.0);
	float d = segment_distance(p, vec2(0.55, 0.80), top);
	d = min(d, segment_distance(p, top, tip));
	d = min(d, segment_distance(p, tip, notch));
	d = min(d, segment_distance(p, notch, lower_tip));
	return min(d, segment_distance(p, lower_tip, base));
}
void fragment() {
	vec2 uv = UV * 2.0 - 1.0;
	vec2 p = uv * 2.65;
	float d;
	if (role < 0.0714) {
		d = min(sword(p), sword(vec2(-p.x, p.y)));
	} else if (role < 0.2143) {
		d = eye(p);
	} else if (role < 0.3571) {
		d = cube(p);
	} else if (role < 0.5) {
		d = min(abs(length(p) - 0.72), abs(length(p) - 0.30));
	} else if (role < 0.6429) {
		d = wrench(p);
	} else if (role < 0.7857) {
		d = colony_flag(vec2(p.x, -p.y));
	} else if (role < 0.9286) {
		d = max(0.0, length(p) - 0.42);
	} else {
		float head = max(0.0, length(vec2(p.x, p.y + 0.16)) - 0.67);
		float jaw = max(abs(p.x) - 0.40, abs(p.y - 0.48) - 0.25);
		float eyes = min(length(p - vec2(-0.26, -0.17)), length(p - vec2(0.26, -0.17)));
		d = max(min(head, jaw), 0.18 - eyes);
	}
	float aa = max(0.055, fwidth(d));
	float ink = 1.0 - smoothstep(0.095, 0.095 + aa, d);
	float backing = 1.0 - smoothstep(0.22, 0.22 + aa, d);
	float halo = 0.42 * pow(max(0.0, 1.0 - length(uv)), 2.0);
	vec3 tint = mix(COLOR.rgb, vec3(1.0), 0.15);
	vec3 rgb = mix(vec3(1.0), vec3(0.035, 0.055, 0.08), backing);
	rgb = mix(rgb, tint, ink);
	COLOR = vec4(rgb, COLOR.a * max(backing * 0.95, max(ink, halo)));
}
"""
	var flag_material := ShaderMaterial.new()
	flag_material.shader = flag_shader
	ship_flag_batch.material = flag_material
	# Sensor-only flags sit above fog; ordinary hull flags keep their layer.
	sensor_flag_batch = _build_effect_batch(false, true)
	sensor_flag_batch.z_index = 3
	sensor_flag_batch.material = flag_material
	structure_icon_overlay = Control.new()
	structure_icon_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	structure_icon_overlay.z_index = 3
	map_canvas.add_child(structure_icon_overlay)
	structure_icon_overlay.draw.connect(_draw_structure_icons)
	# Same z as sensor flags, but later sibling order: names cover all map
	# icons while remaining below the HUD (z=4).
	station_name_overlay = Control.new()
	station_name_overlay.name = "StationNames"
	map_canvas.add_child(station_name_overlay)
	station_name_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	station_name_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	station_name_overlay.z_index = 3
	station_name_overlay.draw.connect(_draw_station_names)
	# Counts draw last on the world layer, under the HUD (z=4).
	fleet_count_overlay = Control.new()
	fleet_count_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fleet_count_overlay.z_index = 3
	map_canvas.add_child(fleet_count_overlay)
	fleet_count_overlay.draw.connect(_draw_fleet_counts)

func queue_fleet_count(point: Vector2, count: int, tint: Color) -> void:
	fleet_count_entries.append([point, str(count), tint])

func _draw_fleet_counts() -> void:
	var font: Font = HUD.BODY_FONT
	for entry in fleet_count_entries:
		var text: String = entry[1]
		var tint: Color = entry[2]
		var width: float = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var point: Vector2 = (entry[0] as Vector2) - Vector2(width * 0.5, 0.0)
		fleet_count_overlay.draw_string_outline(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 3, Color(0.02, 0.03, 0.05, tint.a))
		fleet_count_overlay.draw_string(font, point, text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)

func queue_station_name(point: Vector2, name_text: String, tint: Color) -> void:
	station_name_entries.append([point, name_text, tint])

func queue_structure_icon(texture: Texture2D, bounds: Rect2) -> void:
	structure_icons.append([texture, bounds])

func _draw_structure_icons() -> void:
	for icon in structure_icons:
		structure_icon_overlay.draw_texture_rect(icon[0], icon[1], false)

func _draw_station_names() -> void:
	var font: Font = HUD.BODY_FONT
	for entry in station_name_entries:
		var name_text: String = entry[1]
		var tint: Color = entry[2]
		var width: float = font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var point: Vector2 = (entry[0] as Vector2) + Vector2(-width * 0.5, -STATION_FLAG_RADIUS - 5.0)
		station_name_overlay.draw_string_outline(font, point, name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, 4, Color(0.02, 0.03, 0.05, tint.a))
		station_name_overlay.draw_string(font, point, name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, tint)

func begin_frame() -> void:
	fleet_count_entries.clear()
	fleet_count_overlay.queue_redraw()
	structure_icons.clear()
	structure_icon_overlay.queue_redraw()
	station_connector_segments.clear()
	station_name_entries.clear()
	station_name_overlay.queue_redraw()
	ship_flag_entries.clear()
	ship_flag_batch.hide()
	sensor_flag_entries.clear()
	sensor_flag_batch.hide()
	lamp_glow_entries.clear()
	lamp_glow_batch.hide()
	health_entries.clear()
	ring_entries.clear()
	health_batch.hide()
	ring_batch.hide()
	beam_instances.clear()
	projectile_instances.clear()
	beam_batch.hide()
	projectile_batch.hide()
	exhaust_instances.clear()
	exhaust_batch.hide()
	for stream in overview_instances.values():
		stream.count = 0
	for batch in overview_batches.values():
		batch.hide()
	for stream in cloaked_overview_instances.values():
		stream.count = 0
	for batch in cloaked_overview_batches.values():
		batch.hide()

func flush_world(visual_clock: float, hull_art: HULL_ART) -> void:
	station_connectors.queue_redraw()
	_flush_effect_batch(lamp_glow_batch, lamp_glow_entries)
	_flush_exhaust(visual_clock)
	_flush_effect_batch(beam_batch, beam_instances)
	_flush_effect_batch(projectile_batch, projectile_instances)
	_flush_overview_hulls(hull_art)
	_flush_effect_batch(ship_flag_batch, ship_flag_entries)
	_flush_effect_batch(sensor_flag_batch, sensor_flag_entries)

func queue_station_connector(from: Vector2, to: Vector2, tint: Color, width: float) -> void:
	station_connector_segments.append([from, to, tint, width])

func _draw_station_connectors() -> void:
	for segment in station_connector_segments:
		station_connectors.draw_line(segment[0], segment[1], segment[2], segment[3], true)

func flush_indicators() -> void:
	_flush_effect_batch(health_batch, health_entries)
	_flush_effect_batch(ring_batch, ring_entries)

static func armada_flag_priority(kind: String) -> int:
	match kind:
		"colony_ship": return 5
		"ship", "miner": return 4
		"fighter", "cruiser", "destroyer", "railgun_ship": return 3
		"science_ship", "scout": return 2
		"construction_ship": return 1
	return 0

static func ship_flag_role(kind: String) -> int:
	if kind == "pirate_base":
		return FLAG_PIRATE_BASE
	if kind in ["fighter", "cruiser", "destroyer", "railgun_ship"]:
		return FLAG_COMBAT
	if kind in ["science_ship", "scout"]:
		return FLAG_SPECIALIST
	if kind == "construction_ship":
		return FLAG_BUILDER
	if kind == "colony_ship":
		return FLAG_COLONY
	return FLAG_ECONOMY

func queue_ship_flag(point: Vector2, radius: float, tint: Color, role: int = FLAG_ECONOMY, sensor_only: bool = false) -> void:
	var entries: Array = sensor_flag_entries if sensor_only else ship_flag_entries
	entries.append([Transform2D(0.0, Vector2.ONE * radius * 10.0, 0.0, point), tint, float(role) / 7.0])

func queue_health_rect(rect: Rect2, tint: Color) -> void:
	if rect.size.x <= 0.0 or not rect.intersects(Rect2(Vector2.ZERO, map_canvas.size), true):
		return
	health_entries.append([Transform2D(0.0, rect.size, 0.0, rect.get_center()), tint])

func _build_effect_batch(round_sprite: bool, custom_data: bool = false) -> MultiMeshInstance2D:
	var batch := MultiMeshInstance2D.new()
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.use_custom_data = custom_data
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh.mesh = quad
	batch.multimesh = mesh
	if round_sprite:
		var shader := Shader.new()
		shader.code = """
shader_type canvas_item;
render_mode unshaded;
void fragment() {
	float edge = 1.0 - smoothstep(0.85, 1.0, length(UV * 2.0 - 1.0));
	COLOR.a *= edge;
}
"""
		var material := ShaderMaterial.new()
		material.shader = shader
		batch.material = material
	map_canvas.add_child(batch)
	batch.hide()
	return batch

func queue_beam(origin: Vector2, target: Vector2, tint: Color, width: float) -> void:
	var axis: Vector2 = target - origin
	var length: float = axis.length()
	if length <= 0.001:
		return
	var bounds := Rect2(origin, axis).abs().grow(width)
	if not bounds.intersects(Rect2(Vector2.ZERO, map_canvas.size), true):
		return
	beam_instances.append([Transform2D(axis.angle(), Vector2(length, width), 0.0, (origin + target) * 0.5), tint])

func queue_blaster_volley(kind: String, start: Vector2, endpoint: Vector2, direction: Vector2, tint: Color, scale: float, travel: float) -> void:
	var radius := clampf(scale * 0.9, 1.0, 3.5)
	for mount: Vector2 in BLASTER_MUZZLES.get(kind, []):
		var muzzle := start + (direction * mount.x + direction.orthogonal() * mount.y) * scale
		var point := muzzle.lerp(endpoint, travel)
		queue_projectile(point, radius * 1.8, Color(tint, 0.24))
		queue_projectile(point, radius, tint)

func queue_projectile(point: Vector2, radius: float, tint: Color) -> void:
	if not Rect2(Vector2.ZERO, map_canvas.size).grow(radius).has_point(point):
		return
	projectile_instances.append([Transform2D(0.0, Vector2.ONE * radius * 2.0, 0.0, point), tint])

func _flush_effect_batch(batch: MultiMeshInstance2D, entries: Array) -> void:
	if entries.is_empty():
		return
	var mesh: MultiMesh = batch.multimesh
	if mesh.instance_count < entries.size():
		mesh.instance_count = maxi(entries.size(), maxi(64, mesh.instance_count * 2))
	var stride: int = 16 if mesh.use_custom_data else 12
	var buffer := PackedFloat32Array()
	buffer.resize(mesh.instance_count * stride)
	for i in range(entries.size()):
		var t: Transform2D = entries[i][0]
		var tint: Color = entries[i][1]
		var offset: int = i * stride
		buffer[offset] = t.x.x
		buffer[offset + 1] = t.y.x
		buffer[offset + 3] = t.origin.x
		buffer[offset + 4] = t.x.y
		buffer[offset + 5] = t.y.y
		buffer[offset + 7] = t.origin.y
		buffer[offset + 8] = tint.r
		buffer[offset + 9] = tint.g
		buffer[offset + 10] = tint.b
		buffer[offset + 11] = tint.a
		if mesh.use_custom_data:
			buffer[offset + 12] = float(entries[i][2])
	mesh.buffer = buffer
	mesh.visible_instance_count = entries.size()
	batch.show()

func _build_ring_batch() -> MultiMeshInstance2D:
	var batch: MultiMeshInstance2D = _build_effect_batch(false)
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
varying float radius;
void vertex() {
	radius = max(1.0, length(MODEL_MATRIX[0].xy) * 0.5 - 2.0);
}
void fragment() {
	vec2 p = (UV * 2.0 - 1.0) * (radius + 2.0);
	float angle = atan(p.y, p.x);
	float count = clamp(floor(6.2831853 * radius / 9.0 + 0.5), 6.0, 128.0);
	float phase = fract(angle / 6.2831853 * count);
	float rim = 1.0 - smoothstep(0.12, 0.85, abs(length(p) - radius));
	float dash = 1.0 - smoothstep(0.67, 0.75, phase);
	COLOR.a *= rim * dash * 0.72;
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	batch.material = material
	batch.z_index = 2
	return batch

func draw_selection_ring(point: Vector2, radius: float, tint: Color = HUD.ACCENT) -> void:
	if not selection_rings_enabled:
		return
	var extent: float = radius + 2.0
	if not Rect2(Vector2.ZERO, map_canvas.size).grow(extent).has_point(point):
		return
	ring_entries.append([Transform2D(0.0, Vector2.ONE * extent * 2.0, 0.0, point), tint])

func _resource_glow() -> Texture2D:
	if is_instance_valid(resource_glow_texture):
		return resource_glow_texture
	var image := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in range(64):
		for x in range(64):
			var radius: float = ((Vector2(x + 0.5, y + 0.5) - Vector2(32.0, 32.0)) / 32.0).length()
			var alpha: float = pow(maxf(0.0, 1.0 - radius * radius), 3.0)
			image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
	resource_glow_texture = ImageTexture.create_from_image(image)
	return resource_glow_texture

const SHIP_EXPLOSION_FLASH_TIME: float = 0.42

func queue_ship_explosion_flash(point: Vector2, scale: float, age: float) -> void:
	var life: float = clampf(1.0 - age / SHIP_EXPLOSION_FLASH_TIME, 0.0, 1.0)
	if life <= 0.0:
		return
	queue_lamp_glow(point, (11.0 + 24.0 * (1.0 - life)) * scale, Color("#ff9b45"), life)
	queue_projectile(point, (4.0 + 10.0 * life) * scale, Color(Color("#fff1cc"), life))

func queue_lamp_glow(point: Vector2, radius: float, tint: Color, strength: float) -> void:
	if not Rect2(Vector2.ZERO, map_canvas.size).grow(radius).has_point(point):
		return
	lamp_glow_entries.append([Transform2D(0.0, Vector2.ONE * radius * 2.0, 0.0, point), Color(tint, strength)])

func draw_resource_glow(point: Vector2, radius: float, tint: Color, strength: float) -> void:
	var extent: float = maxf(1.5, radius)
	map_canvas.draw_texture_rect(_resource_glow(), Rect2(point - Vector2.ONE * extent, Vector2.ONE * extent * 2.0), false, Color(tint.lightened(0.12), strength))

# One GPU-instanced quad batch per cached overview texture. Keep detailed
# hulls and gameplay/picking on their existing paths.
func _build_exhaust_batch() -> void:
	exhaust_batch = MultiMeshInstance2D.new()
	var mesh := MultiMesh.new()
	mesh.transform_format = MultiMesh.TRANSFORM_2D
	mesh.use_colors = true
	mesh.use_custom_data = true
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE
	mesh.mesh = quad
	exhaust_batch.multimesh = mesh
	var shader := Shader.new()
	shader.code = """
shader_type canvas_item;
render_mode unshaded;
uniform float visual_time;
varying vec4 plume;
varying vec3 engine_tint;
void vertex() {
	plume = INSTANCE_CUSTOM;
	engine_tint = COLOR.rgb;
}
void fragment() {
	float t = 1.0 - UV.x;
	float y = abs(UV.y * 2.0 - 1.0);
	float taper = max(0.0, 1.0 - t);
	float sheath = (1.0 - smoothstep(taper * 0.75, taper + 0.04, y)) * (1.0 - smoothstep(0.8, 1.0, t));
	float core_width = max(0.0, 0.45 * (1.0 - t / 0.4));
	float core = (1.0 - smoothstep(core_width * 0.7, core_width + 0.025, y)) * (1.0 - smoothstep(0.32, 0.4, t));
	float phase = fract(t * 5.0 - visual_time * 4.5 + plume.y);
	float sparks = (1.0 - smoothstep(0.06, 0.22, abs(phase - 0.5))) * (1.0 - smoothstep(0.12, 0.35, y)) * taper;
	float alpha = clamp(plume.x * (0.34 * sheath + 0.9 * core + 0.45 * sparks), 0.0, 1.0);
	COLOR = vec4(mix(engine_tint, mix(engine_tint, vec3(1.0), 0.28), core), alpha * 0.46);
}
"""
	var material := ShaderMaterial.new()
	material.shader = shader
	exhaust_batch.material = material
	map_canvas.add_child(exhaust_batch)
	exhaust_batch.hide()

func _exhaust_extent(kind: String) -> Vector2:
	if not exhaust_extents.has(kind):
		var rear: float = 0.0
		var nose: float = 0.0
		for vertex in HULL_ART.HULL_OUTLINES.get(kind, HULL_ART.FREIGHTER_OUTLINE):
			rear = minf(rear, vertex.x)
			nose = maxf(nose, vertex.x)
		exhaust_extents[kind] = Vector2(rear, maxf(0.5, (nose - rear) / 18.0))
	return exhaust_extents[kind]

# Use the same plume geometry for emitted light and the rendered exhaust.
func engine_center(kind: String, point: Vector2, direction: Vector2, scale: float) -> Vector2:
	var nozzle: Vector2 = HULL_ART.paired_nozzle(kind)
	return point + direction.normalized() * (nozzle.x if not nozzle.is_zero_approx() else _exhaust_extent(kind).x) * scale

func exhaust_center(kind: String, point: Vector2, direction: Vector2, scale: float, thrust: float) -> Vector2:
	var extent: Vector2 = _exhaust_extent(kind)
	var plume_length: float = extent.y * lerpf(3.0, 14.0, thrust) * scale * EXHAUST_SIZE_MULTIPLIER
	return engine_center(kind, point, direction, scale) - direction.normalized() * plume_length * 0.5

func queue_exhaust(kind: String, point: Vector2, direction: Vector2, scale: float, thrust: float, id: int, bounds: Rect2, tint: Color = Color.WHITE) -> void:
	var extent: Vector2 = _exhaust_extent(kind)
	var engine: Vector2 = engine_center(kind, point, direction, scale)
	var plume_length: float = extent.y * lerpf(3.0, 14.0, thrust) * scale * EXHAUST_SIZE_MULTIPLIER
	var nozzle: Vector2 = HULL_ART.paired_nozzle(kind)
	var paired: bool = not nozzle.is_zero_approx()
	var plume_width: float = extent.y * lerpf(0.65, 1.35, thrust) * scale * EXHAUST_SIZE_MULTIPLIER * (0.62 if paired else 1.0)
	if not bounds.grow(maxf(24.0, plume_length + nozzle.y * scale + 8.0)).has_point(engine):
		return
	var center: Vector2 = exhaust_center(kind, point, direction, scale, thrust)
	for sign in ([-1.0, 1.0] if paired else [0.0]):
		var at: Vector2 = center + direction.normalized().orthogonal() * nozzle.y * sign * scale
		exhaust_instances.append([Transform2D(direction.angle(), Vector2(plume_length, plume_width * 2.0), 0.0, at), thrust, fposmod(float(id) * 0.173 + sign * 0.15, 1.0), tint])

# Small maneuver jets use the same GPU stream as the main engines. Force
# points toward acceleration; exhaust leaves the opposite side of the hull.
func queue_maneuver_jet(point: Vector2, force: Vector2, hull_extent: float, scale: float, strength: float, phase: float, tint: Color) -> void:
	if strength <= 0.035 or force.is_zero_approx():
		return
	var axis: Vector2 = force.normalized()
	var length: float = lerpf(3.0, 12.0, strength) * scale * EXHAUST_SIZE_MULTIPLIER
	var width: float = lerpf(0.8, 2.0, strength) * scale
	var at: Vector2 = point - axis * (hull_extent + length * 0.5)
	exhaust_instances.append([Transform2D(axis.angle(), Vector2(length, width * 2.0), 0.0, at), strength, phase, tint])

func queue_directional_exhaust(kind: String, point: Vector2, heading: Vector2, force: Vector2, torque: float, scale: float, id: int, bounds: Rect2, tint: Color) -> void:
	if heading.is_zero_approx():
		return
	var axis: Vector2 = heading.normalized()
	var side: Vector2 = axis.orthogonal()
	var along: float = force.dot(axis)
	var lateral: float = force.dot(side)
	var extent: Vector2 = _exhaust_extent(kind)
	var phase: float = fposmod(float(id) * 0.173, 1.0)
	if along > 0.035:
		queue_exhaust(kind, point, axis, scale, along, id, bounds, tint)
	elif along < -0.035:
		queue_maneuver_jet(point, -axis, absf(extent.x) * scale, scale, -along, phase, tint)
	if absf(lateral) > 0.035:
		queue_maneuver_jet(point, side * signf(lateral), absf(extent.x) * scale * 0.55, scale, absf(lateral), phase, tint)
	if absf(torque) > 0.035:
		var arm: Vector2 = axis * absf(extent.x) * scale * 0.65
		var turn_force: Vector2 = side * signf(torque)
		queue_maneuver_jet(point + arm, turn_force, absf(extent.x) * scale * 0.4, scale, absf(torque) * 0.7, phase, tint)
		queue_maneuver_jet(point - arm, -turn_force, absf(extent.x) * scale * 0.4, scale, absf(torque) * 0.7, phase + 0.5, tint)

func _flush_exhaust(visual_clock: float) -> void:
	if exhaust_instances.is_empty():
		return
	var mesh: MultiMesh = exhaust_batch.multimesh
	if mesh.instance_count < exhaust_instances.size():
		mesh.instance_count = maxi(exhaust_instances.size(), maxi(64, mesh.instance_count * 2))
	var buffer := PackedFloat32Array()
	buffer.resize(mesh.instance_count * 16)
	for i in range(exhaust_instances.size()):
		var entry: Array = exhaust_instances[i]
		var t: Transform2D = entry[0]
		var offset: int = i * 16
		buffer[offset] = t.x.x
		buffer[offset + 1] = t.y.x
		buffer[offset + 3] = t.origin.x
		buffer[offset + 4] = t.x.y
		buffer[offset + 5] = t.y.y
		buffer[offset + 7] = t.origin.y
		var tint: Color = entry[3]
		buffer[offset + 8] = tint.r
		buffer[offset + 9] = tint.g
		buffer[offset + 10] = tint.b
		buffer[offset + 11] = 1.0
		buffer[offset + 12] = entry[1]
		buffer[offset + 13] = entry[2]
	mesh.buffer = buffer
	mesh.visible_instance_count = exhaust_instances.size()
	(exhaust_batch.material as ShaderMaterial).set_shader_parameter("visual_time", visual_clock)
	exhaust_batch.show()

static func shield_impact(entity: Dictionary, elapsed: float) -> float:
	var age: float = elapsed - float(entity.get("shield_hit", -INF))
	return clampf(1.0 - age / 0.45, 0.0, 1.0) if age >= 0.0 else 0.0

func queue_overview_hull(texture: Texture2D, point: Vector2, angle: float, extent: float, cloaked: bool = false, draw_order: float = -1.0, flag_light: float = 1.0, impact: float = 0.0, module_light: bool = false) -> void:
	var instances: Dictionary = cloaked_overview_instances if cloaked else overview_instances
	if not instances.has(texture):
		instances[texture] = HullInstanceStream.new()
	var stream: HullInstanceStream = instances[texture]
	stream.draw_order = draw_order
	stream.append_transform(Transform2D(angle, Vector2.ONE * extent * 2.0, 0.0, point), flag_light, 0.0 if cloaked else impact, module_light)

func _flush_overview_hulls(hull_art: HULL_ART) -> void:
	_flush_hull_batches(hull_art, overview_instances, overview_batches, 1.0)
	_flush_hull_batches(hull_art, cloaked_overview_instances, cloaked_overview_batches, CLOAK_OPACITY)

func _flush_hull_batches(hull_art: HULL_ART, instances: Dictionary, batches: Dictionary, opacity: float) -> void:
	for texture in instances:
		var stream: HullInstanceStream = instances[texture]
		if stream.count == 0:
			continue
		if not batches.has(texture):
			var instance := MultiMeshInstance2D.new()
			var quad := QuadMesh.new()
			quad.size = Vector2.ONE
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_2D
			mm.use_custom_data = true
			mm.mesh = quad
			instance.multimesh = mm
			instance.texture = texture
			instance.self_modulate = Color(1.0, 1.0, 1.0, opacity)
			if hull_art.is_shield_texture(texture):
				instance.material = shield_glow_material
				instance.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
				instance.z_index = 0 if stream.draw_order >= 0.0 else 1
			elif not hull_art.sprite_kind(texture).is_empty():
				var kind: String = hull_art.sprite_kind(texture)
				instance.material = _variant_lighting(kind, hull_art.texture_variant(texture))
				instance.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
			else:
				instance.material = vector_lighting
			if stream.draw_order >= 0.0:
				# Sort only at batch creation, across all owners and cloak states.
				# Keep all mobile hulls below flags and fog, regardless of size.
				instance.set_meta("draw_order", stream.draw_order)
				mobile_hulls.add_child(instance)
				for sibling in mobile_hulls.get_children():
					if sibling != instance and float(sibling.get_meta("draw_order")) < stream.draw_order:
						mobile_hulls.move_child(instance, sibling.get_index())
						break
			else:
				match hull_art.sprite_kind(texture):
					"shipyard", "industry", "agriculture", "warehouse": shipyard_hulls.add_child(instance)
					"station": station_hulls.add_child(instance)
					"pirate_base": outpost_hulls.add_child(instance)
					_: map_canvas.add_child(instance)
			batches[texture] = instance
		var batch: MultiMeshInstance2D = batches[texture]
		var mesh: MultiMesh = batch.multimesh
		var capacity: int = stream.buffer.size() / 12
		if mesh.instance_count != capacity:
			mesh.instance_count = capacity
		mesh.buffer = stream.buffer
		mesh.visible_instance_count = stream.count
		batch.show()

