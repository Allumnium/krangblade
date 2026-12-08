extends Node2D
## Client-only gas meshes feathered outside the authoritative cloud polygons.
const GAS_SHADER = preload("res://assets/shaders/nebula_gas.gdshader")
const DETAIL_START: float = 16.0
const DETAIL_FULL: float = 45.0

var outlines: Array = []
var gas_material := ShaderMaterial.new()
var foreground_material: ShaderMaterial
var foreground_layer: int

func enable_foreground(layer: int) -> void:
	foreground_material = ShaderMaterial.new()
	foreground_material.shader = GAS_SHADER
	foreground_material.set_shader_parameter("foreground", true)
	foreground_layer = layer

static func detail(projected_radius: float) -> float:
	return smoothstep(DETAIL_START, DETAIL_FULL, projected_radius)

func set_clouds(clouds: Array) -> void:
	if outlines == clouds:
		return
	outlines = clouds
	for mesh in get_children():
		remove_child(mesh)
		mesh.queue_free()
	gas_material.shader = GAS_SHADER
	for cloud in outlines:
		_add_cloud(cloud)

func project(origin: Vector2, world_scale: float) -> void:
	position = origin
	scale = Vector2.ONE * world_scale
	for mesh: Polygon2D in get_children():
		var strength: float = detail(mesh.scale.x * world_scale)
		mesh.visible = strength > 0.0
		if mesh.visible:
			mesh.self_modulate = Color(1.0, 1.0, 1.0, strength)

func gas_footprint() -> float:
	var area: float = 0.0
	for mesh: Polygon2D in get_children():
		if foreground_material != null and mesh.material == foreground_material:
			continue
		var polygon: PackedVector2Array = mesh.polygon
		var twice_area: float = 0.0
		for i in range(polygon.size()):
			twice_area += polygon[i].cross(polygon[(i + 1) % polygon.size()])
		area += absf(twice_area) * 0.5 * mesh.scale.x * mesh.scale.y
	return area

func _add_cloud(cloud: Dictionary) -> void:
	var center: Vector2 = cloud["center"]
	var radius: float = cloud["radius"]
	var outline: PackedVector2Array = cloud["outline"]
	var core_outline := outline
	var core_bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		core_bounds = core_bounds.expand(point)
	var feather: float = minf(core_bounds.size.x, core_bounds.size.y) * 0.18
	var expanded := Geometry2D.offset_polygon(outline, feather, Geometry2D.JOIN_ROUND)
	if expanded.size() == 1:
		outline = expanded[0]
	var triangle_indices := Geometry2D.triangulate_polygon(outline)
	if triangle_indices.is_empty():
		push_warning("Could not triangulate nebula at %s" % str(cloud["center"]))
		return
	var vertices := PackedVector2Array()
	var uv := PackedVector2Array()
	var triangles: Array[PackedInt32Array] = []
	var bounds := Rect2(outline[0], Vector2.ZERO)
	for point in outline:
		bounds = bounds.expand(point)
	var resolution := Vector2i((bounds.size / maxf(bounds.size.x, bounds.size.y) * 96.0).ceil()).max(Vector2i(2, 2))
	var pixel: Vector2 = bounds.size / Vector2(resolution - Vector2i.ONE)
	for point in outline:
		vertices.append((point - center) / radius)
		uv.append((point - bounds.position) / pixel + Vector2(0.5, 0.5))
	for i in range(0, triangle_indices.size(), 3):
		triangles.append(PackedInt32Array([triangle_indices[i], triangle_indices[i + 1], triangle_indices[i + 2]]))
	var mesh := Polygon2D.new()
	mesh.polygon = vertices
	mesh.polygons = triangles
	mesh.uv = uv
	mesh.texture = _edge_mask(outline, core_outline, bounds.position, pixel, resolution, feather)
	mesh.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	mesh.color = Color(1.0, fposmod(center.x * 0.00387, 1.0), fposmod(center.y * 0.00473, 1.0))
	mesh.position = center
	mesh.scale = Vector2.ONE * radius
	mesh.material = gas_material
	add_child(mesh)
	if foreground_material != null:
		var wisps: Polygon2D = mesh.duplicate()
		wisps.material = foreground_material
		wisps.z_index = foreground_layer
		add_child(wisps)

func _edge_mask(outline: PackedVector2Array, core: PackedVector2Array, origin: Vector2, pixel: Vector2, resolution: Vector2i, feather: float) -> ImageTexture:
	var mask := Image.create_empty(resolution.x, resolution.y, false, Image.FORMAT_RG8)
	for y in range(resolution.y):
		for x in range(resolution.x):
			var point := origin + Vector2(x, y) * pixel
			var fade: float = _edge_distance(point, outline, feather) / feather
			var seam: float = 1.0 - _edge_distance(point, core, feather) / feather
			mask.set_pixel(x, y, Color(fade, seam, 0.0))
	return ImageTexture.create_from_image(mask)

func _edge_distance(point: Vector2, outline: PackedVector2Array, limit: float) -> float:
	var distance: float = limit * limit
	for i in range(outline.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()])
		distance = minf(distance, point.distance_squared_to(nearest))
	return sqrt(distance)
