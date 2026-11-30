extends Node2D
## Presentation-only lighting, on the arena's separate world canvas.
## Fixed pools avoid node churn when a marine, cover post or projectile changes.
const RULES = preload("res://scripts/arena_rules.gd")
const LOBBY = preload("res://scripts/lobby_rules.gd")
const FACILITY = preload("res://scripts/arena_facility.gd")
const LIGHT_TEXTURE_SIZE: int = 256
const GATE_LIGHT_COUNT: int = 4
const MUZZLE_LIGHT_COUNT: int = 4
const SHOT_LIGHT_COUNT: int = 4
const COMBAT_LIGHT_RANGE: float = 500.0
var ambient: CanvasModulate
var radial_texture: GradientTexture2D
var gate_lights: Array[PointLight2D] = []
var module_light: PointLight2D
var muzzle_lights: Array[PointLight2D] = []
var shot_lights: Array[PointLight2D] = []
var cover_occluders: Array[LightOccluder2D] = []
var marine_occluders: Array[LightOccluder2D] = []
var wall_occluders: Array[LightOccluder2D] = []
var module_occluder: LightOccluder2D
var facility_occluders: Array[LightOccluder2D] = []

func _ready() -> void:
	ambient = CanvasModulate.new()
	ambient.color = Color(0.54, 0.59, 0.67, 1.0)
	add_child(ambient)
	radial_texture = make_radial_texture()
	for i in range(GATE_LIGHT_COUNT):
		gate_lights.append(_new_light(true))
	module_light = _new_light(false)
	for i in range(MUZZLE_LIGHT_COUNT):
		muzzle_lights.append(_new_light(false))
	for i in range(SHOT_LIGHT_COUNT):
		shot_lights.append(_new_light(false))
	var inner: OccluderPolygon2D = _circle_polygon(RULES.COVER_RADIUS)
	var outer: OccluderPolygon2D = _circle_polygon(RULES.OUTER_COVER_RADIUS)
	for i in range(RULES.COVER_COUNT):
		cover_occluders.append(_new_occluder(inner if i < RULES.WALL_COUNT else outer))
	var marine: OccluderPolygon2D = _circle_polygon(RULES.MARINE_RADIUS * 0.72)
	for i in range(LOBBY.MAX_PLAYERS):
		marine_occluders.append(_new_occluder(marine))
	var wall := OccluderPolygon2D.new()
	wall.polygon = PackedVector2Array([Vector2(-0.5, -3.5), Vector2(0.5, -3.5), Vector2(0.5, 3.5), Vector2(-0.5, 3.5)])
	for i in range(RULES.WALL_COUNT * 2):
		wall_occluders.append(_new_occluder(wall))
	var facility_wall := OccluderPolygon2D.new()
	var half_width: float = FACILITY.WALL_WIDTH * 0.5
	facility_wall.polygon = PackedVector2Array([Vector2(-0.5, -half_width), Vector2(0.5, -half_width), Vector2(0.5, half_width), Vector2(-0.5, half_width)])
	for segment in FACILITY.segments():
		facility_occluders.append(_new_occluder(facility_wall))
	module_occluder = _new_occluder(_circle_polygon(24.0))

static func make_radial_texture() -> GradientTexture2D:
	var gradient := Gradient.new()
	gradient.set_color(0, Color.WHITE)
	gradient.set_color(1, Color(1.0, 1.0, 1.0, 0.0))
	gradient.add_point(0.42, Color(1.0, 1.0, 1.0, 0.48))
	gradient.add_point(0.75, Color(1.0, 1.0, 1.0, 0.12))
	var texture := GradientTexture2D.new()
	texture.width = LIGHT_TEXTURE_SIZE
	texture.height = LIGHT_TEXTURE_SIZE
	texture.fill = GradientTexture2D.FILL_RADIAL
	texture.fill_from = Vector2(0.5, 0.5)
	texture.fill_to = Vector2(1.0, 0.5)
	texture.gradient = gradient
	return texture

func _new_light(cast_shadows: bool) -> PointLight2D:
	var light := PointLight2D.new()
	light.texture = radial_texture
	light.enabled = false
	light.shadow_enabled = cast_shadows
	light.shadow_filter = Light2D.SHADOW_FILTER_PCF5
	light.shadow_filter_smooth = 1.3
	light.shadow_color = Color(0.03, 0.05, 0.08, 0.8)
	add_child(light)
	return light

static func _circle_polygon(radius: float) -> OccluderPolygon2D:
	var shape := OccluderPolygon2D.new()
	var vertices := PackedVector2Array()
	for i in range(12):
		vertices.append(Vector2.RIGHT.rotated(TAU * float(i) / 12.0) * radius)
	shape.polygon = vertices
	return shape

func _new_occluder(shape: OccluderPolygon2D) -> LightOccluder2D:
	var occluder := LightOccluder2D.new()
	occluder.occluder = shape
	occluder.hide()
	add_child(occluder)
	return occluder

func _place_light(light: PointLight2D, point: Vector2, radius: float, tint: Color, strength: float) -> void:
	light.position = point
	light.texture_scale = radius * 2.0 / float(LIGHT_TEXTURE_SIZE)
	light.color = tint
	light.energy = strength
	light.enabled = true

# Shared with wall art so the visible exit gap and the light blocker agree.
static func door_open(state: Dictionary, normal: Vector2) -> bool:
	if RULES.facility_enabled(state):
		return false
	var half: float = float(state["half"])
	for marine in state["marines"].values():
		if marine["exit_dir"] != normal or str(marine["status"]) in ["dead", "exited"]:
			continue
		var point: Vector2 = marine["position"]
		if point.dot(normal) >= half - 45.0 and absf(point.cross(normal)) < RULES.EXIT_HALF_WIDTH + 12.0:
			return true
	return false

func _place_wall(occluder: LightOccluder2D, normal: Vector2, half: float, start: float, finish: float) -> void:
	var tangent: Vector2 = normal.rotated(PI * 0.5)
	var length: float = finish - start
	if length <= 0.0:
		occluder.hide()
		return
	occluder.position = normal * half + tangent * ((start + finish) * 0.5)
	occluder.rotation = tangent.angle()
	occluder.scale = Vector2(length, 1.0)
	occluder.show()

func update_lighting(state: Dictionary, shown_positions: Dictionary, camera: Vector2, local_id: int, local_aim: Vector2) -> void:
	if not is_instance_valid(ambient):
		return
	for light in muzzle_lights:
		light.enabled = false
	for light in shot_lights:
		light.enabled = false
	if state.is_empty():
		for light in gate_lights:
			light.enabled = false
		module_light.enabled = false
		for occluder in cover_occluders + marine_occluders + wall_occluders + facility_occluders:
			occluder.hide()
		module_occluder.hide()
		return
	var half: float = float(state["half"])
	var pressure: float = 0.0 if RULES.facility_enabled(state) else clampf((RULES.START_HALF - half) / (RULES.START_HALF - RULES.END_HALF), 0.0, 1.0)
	# Cool stadium floodlights gradually warm as the arena contracts.
	ambient.color = Color(0.55, 0.60, 0.68).lerp(Color(0.66, 0.55, 0.49), pressure * 0.65)
	for i in range(GATE_LIGHT_COUNT):
		var normal: Vector2 = RULES.WALL_NORMALS[i * 2]
		var tint: Color = Color("#b9e4ff") if i % 2 == 0 else Color("#ffe5c1")
		tint = tint.lerp(Color("#ff9a61"), pressure * 0.65)
		_place_light(gate_lights[i], normal * (half - 42.0), half * 0.93 + 130.0, tint, 0.78)
	var module_tint: Color = Color("#ffd28b")
	var capture_id: int = int(state["capture_id"])
	if RULES.capture_candidates(state).size() > 1:
		module_tint = Color("#ff895f")
	elif state["marines"].has(capture_id):
		module_tint = LOBBY.EMPIRE_COLORS[int(state["marines"][capture_id]["color"])].lightened(0.25)
	_place_light(module_light, Vector2.ZERO, 155.0, module_tint, 0.65)
	module_occluder.show()
	for i in range(cover_occluders.size()):
		var occluder: LightOccluder2D = cover_occluders[i]
		occluder.visible = RULES.cover_solid(state, i)
		if occluder.visible:
			occluder.position = RULES.cover_position(state, i)
	for i in range(RULES.WALL_COUNT):
		var normal: Vector2 = RULES.WALL_NORMALS[i]
		var extent: float = RULES.wall_extent(half)
		if door_open(state, normal):
			_place_wall(wall_occluders[i * 2], normal, half, -extent, -RULES.EXIT_HALF_WIDTH)
			_place_wall(wall_occluders[i * 2 + 1], normal, half, RULES.EXIT_HALF_WIDTH, extent)
		else:
			_place_wall(wall_occluders[i * 2], normal, half, -extent, extent)
			wall_occluders[i * 2 + 1].hide()
	var walls: Array[Dictionary] = FACILITY.segments()
	for i in range(facility_occluders.size()):
		var occluder: LightOccluder2D = facility_occluders[i]
		var wall: Dictionary = walls[i]
		occluder.visible = RULES.facility_enabled(state) and not (bool(wall["door"]) and FACILITY.door_open(state, i))
		if occluder.visible:
			var a: Vector2 = wall["a"]
			var b: Vector2 = wall["b"]
			occluder.position = (a + b) * 0.5
			occluder.rotation = (b - a).angle()
			occluder.scale = Vector2(a.distance_to(b), 1.0)
	var marines: Dictionary = state["marines"]
	var ids: Array = marines.keys()
	ids.sort()
	for i in range(marine_occluders.size()):
		var occluder: LightOccluder2D = marine_occluders[i]
		if i >= ids.size():
			occluder.hide()
			continue
		var id: int = ids[i]
		var marine: Dictionary = marines[id]
		occluder.visible = str(marine["status"]) not in ["exited", "dead"]
		if occluder.visible:
			occluder.position = shown_positions.get(id, marine["position"])
			occluder.scale = Vector2.ONE * (0.72 if float(marine["dodge"]) > 0.0 else 1.0)
	# Prioritize the local marine, then nearby opponents. Short-lived
	# combat lights do not cast shadows; the four fixed floodlights do.
	ids.sort_custom(func(x: int, y: int) -> bool:
		if x == local_id:
			return y != local_id
		if y == local_id:
			return false
		var dx: float = camera.distance_squared_to(shown_positions.get(x, marines[x]["position"]))
		var dy: float = camera.distance_squared_to(shown_positions.get(y, marines[y]["position"]))
		return x < y if dx == dy else dx < dy)
	var used: int = 0
	for id in ids:
		if used >= muzzle_lights.size():
			break
		var marine: Dictionary = marines[id]
		if not RULES.active(marine) or state["phase"] != "playing":
			continue
		var point: Vector2 = shown_positions.get(id, marine["position"])
		if point.distance_squared_to(camera) > COMBAT_LIGHT_RANGE * COMBAT_LIGHT_RANGE:
			continue
		var charge: float = float(marine["charge"]) / RULES.CHARGE_SECONDS
		var flash: float = clampf((float(marine["shot_cd"]) - RULES.SHOT_INTERVAL + 0.14) / 0.14, 0.0, 1.0)
		var strength: float = maxf(charge * 0.65, flash)
		if strength <= 0.03:
			continue
		var aim: Vector2 = local_aim if id == local_id and local_aim != Vector2.ZERO else marine["aim"]
		var muzzle: Vector2 = point + aim * RULES.MUZZLE_OFFSET
		var sight_end: Vector2 = RULES.aim_end(state, id, point, aim)
		if (sight_end - point).dot(aim) < RULES.MUZZLE_OFFSET:
			muzzle = sight_end
		_place_light(muzzle_lights[used], muzzle, 40.0 + strength * 42.0, Color("#6bd8ff"), strength * 0.9)
		used += 1
	var shots: Array = state["shots"]
	used = 0
	# Recent projectiles first, bounded to four nearby visible sources.
	for i in range(shots.size() - 1, -1, -1):
		if used >= shot_lights.size():
			break
		var shot: Dictionary = shots[i]
		var point: Vector2 = shot["position"]
		if point.distance_squared_to(camera) > COMBAT_LIGHT_RANGE * COMBAT_LIGHT_RANGE:
			continue
		var charge: float = float(shot.get("charge", 0.0))
		_place_light(shot_lights[used], point, 43.0 + charge * 40.0, Color("#68d5ff"), 0.55 + charge * 0.45)
		used += 1
