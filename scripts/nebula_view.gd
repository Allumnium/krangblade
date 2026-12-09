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
		var strength: float = detail(float(mesh.get_meta("cloud_radius")) * world_scale)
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
		area += absf(twice_area) * 0.5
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
		vertices.append(point - center)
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
	mesh.set_meta("cloud_radius", radius)
	mesh.material = gas_material
	add_child(mesh)
	if foreground_material != null:
		var wisps: Polygon2D = mesh.duplicate()
		wisps.material = foreground_material
		wisps.z_index = foreground_layer
		add_child(wisps)

func _edge_mask(outline: PackedVector2Array, core: PackedVector2Array, origin: Vector2, pixel: Vector2, resolution: Vector2i, feather: float) -> ImageTexture:
	var outer_distance := _edge_distance_field(outline, origin, pixel, resolution, feather)
	var core_distance := _edge_distance_field(core, origin, pixel, resolution, feather)
	var mask := Image.create_empty(resolution.x, resolution.y, false, Image.FORMAT_RG8)
	for y in range(resolution.y):
		for x in range(resolution.x):
			var index: int = y * resolution.x + x
			var fade: float = sqrt(outer_distance[index]) / feather
			var seam: float = 1.0 - sqrt(core_distance[index]) / feather
			mask.set_pixel(x, y, Color(fade, seam, 0.0))
	return ImageTexture.create_from_image(mask)

func _edge_distance_field(outline: PackedVector2Array, origin: Vector2, pixel: Vector2, resolution: Vector2i, limit: float) -> PackedFloat64Array:
	var distances := PackedFloat64Array()
	distances.resize(resolution.x * resolution.y)
	distances.fill(limit * limit)
	# Clamping saturates the mask outside the feather band. Only sample each
	# segment's expanded bounds, rounded out to preserve boundary samples.
	for i in range(outline.size()):
		var start: Vector2 = outline[i]
		var finish: Vector2 = outline[(i + 1) % outline.size()]
		var lower := Vector2i(((start.min(finish) - Vector2.ONE * limit - origin) / pixel).floor()).max(Vector2i.ZERO)
		var upper := Vector2i(((start.max(finish) + Vector2.ONE * limit - origin) / pixel).ceil()).min(resolution - Vector2i.ONE)
		for y in range(lower.y, upper.y + 1):
			for x in range(lower.x, upper.x + 1):
				var point := origin + Vector2(x, y) * pixel
				var nearest := Geometry2D.get_closest_point_to_segment(point, start, finish)
				var index: int = y * resolution.x + x
				distances[index] = minf(distances[index], point.distance_squared_to(nearest))
	return distances
