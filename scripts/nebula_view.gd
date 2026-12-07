extends Node2D
## Client-only gas meshes clipped by the authoritative cloud polygons.
const GAS_SHADER = preload("res://assets/shaders/nebula_gas.gdshader")
const DETAIL_START: float = 16.0
const DETAIL_FULL: float = 45.0

var outlines: Array = []
var gas_material := ShaderMaterial.new()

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

func _add_cloud(cloud: Dictionary) -> void:
	var center: Vector2 = cloud["center"]
	var radius: float = cloud["radius"]
	var outline: PackedVector2Array = cloud["outline"]
	var vertices := PackedVector2Array()
	var depths := PackedColorArray()
	var triangles: Array[PackedInt32Array] = []
	var phase: Vector2 = Vector2(fposmod(center.x * 0.00387, 1.0), fposmod(center.y * 0.00473, 1.0))
	for i in range(outline.size()):
		vertices.append((outline[i] - center) / radius)
		depths.append(Color(0.0, phase.x, phase.y))
		triangles.append(PackedInt32Array([outline.size(), i, (i + 1) % outline.size()]))
	# Generated outlines are star-shaped. The fan interpolates feather depth
	# from their exact edge to the center without a separate mask texture.
	vertices.append(Vector2.ZERO)
	depths.append(Color(1.0, phase.x, phase.y))
	var mesh := Polygon2D.new()
	mesh.polygon = vertices
	mesh.internal_vertex_count = 1
	mesh.vertex_colors = depths
	mesh.polygons = triangles
	mesh.position = center
	mesh.scale = Vector2.ONE * radius
	mesh.material = gas_material
	add_child(mesh)
