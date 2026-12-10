extends RefCounted
## Seeded connected planet graph, independent of the rendering layer.
const SIZE := Vector2(2200, 1500)
const REGIONAL = preload("res://scripts/regional_topology.gd")

const TRAVEL_SPEED: float = 95.0
const MINER_TRAVEL_SPEED: float = TRAVEL_SPEED * 0.8
const STATION_ORBIT_RADIUS: float = 2400.0
const LONGEST_LINK_YEARS: float = 250.0
const SYSTEM_SPACING_MULTIPLIER: float = 2.0
const MAX_CONNECTIONS: int = 3
const EXTRA_LINK_CHANCE: float = 0.35
const ANTIMATTER := "Raw antimatter"
const LAYOUTS: Array[String] = ["Radial", "Grid", "Hex Grid", "Scramble", "Ribbon", "Hub", "Ring"]
const MODE_CONQUEST: String = "Conquest"
## Uniform output scale; generate at the original dimensions to preserve seeded topology and inventory.
const MAP_LINEAR_SCALE: float = 0.70
const RADIAL_STAR_SPACING: float = 13500.0
const RADIAL_INNER_MIN: float = 19800.0
const FRONTIER_RADIUS_FACTOR: float = 1.18
const DEFAULT_LAYOUT: String = "Radial"
const PIRATE_LEVELS: Array[String] = ["Mild", "Aggressive", "Hordes"]
const DEFAULT_PIRATES: String = "Aggressive"
const MAP_EXPLORED := "Explored"
const MAP_UNEXPLORED := "Unexplored"
const NEBULA_SEED_SALTS := {"Lots": 0, "Some": 0x4e42534d, "None": 0x4e424e4e}
const MAP_PRESETS = {"size": ["Compact", "Standard", "Vast"], "resources": ["Scarce", "Standard", "Abundant"], "habitability": ["Sparse", "Standard", "Rich"], "empire": ["Weak", "Standard", "Strong"], "economy": ["Modest", "Standard", "Advanced"], "ai_difficulty": ["Easy", "Normal", "Hard"], "map_knowledge": [MAP_EXPLORED, MAP_UNEXPLORED], "nebula_density": ["Lots", "Some", "None"]}
const PRESET_LABELS = {"size": "Galaxy size", "resources": "Resources", "habitability": "Habitability", "empire": "Empire strength", "economy": "Starting economy", "ai_difficulty": "AI difficulty", "map_knowledge": "Map knowledge", "nebula_density": "Nebula density"}

static func normalize_settings(settings: Dictionary = {}) -> Dictionary:
	var result: Dictionary = {}
	for key in MAP_PRESETS:
		var default_value: String = str(MAP_PRESETS[key][0 if key in ["map_knowledge", "nebula_density"] else 1])
		var value: String = str(settings.get(key, default_value))
		result[key] = value if MAP_PRESETS[key].has(value) else default_value
	return result

static func starts_explored(map_data: Dictionary) -> bool:
	return not map_data.has("tutorial_active_systems") and not map_data.has("campaign_route") and not map_data.has("campaign_narrows") \
		and not map_data.has("campaign_preview_chapter") and map_data.get("settings", {}).get("map_knowledge") == MAP_EXPLORED

static func reroll_seed(previous: int) -> int:
	var seed_value: int = int(randi())
	return seed_value + 1 if seed_value == previous else seed_value

static func preset_factor(settings: Dictionary, key: String, low: float, high: float) -> float:
	var choices: Array = MAP_PRESETS[key]
	var value: String = str(settings.get(key, "Standard"))
	return low if value == choices[0] else (high if value == choices[2] else 1.0)

# Clearance from a starting system to the edge of a special field, before
# the map's common travel-distance normalization.
const ANTIMATTER_CLEARANCE: float = 700.0
const ANTIMATTER_RADIUS: float = 96.0
const ASTEROID_INVENTORY_MULTIPLIER: float = 0.1
const ASTEROID_CLUSTER_SCALE: float = 0.55
const RANDOM_FIELD_AREA_MULTIPLIER: float = 10.0
const RANDOM_FIELD_OUTLINE_POINTS: int = 48
const RANDOM_FIELD_ROCK_MIN: int = 320
const RANDOM_FIELD_ROCK_MAX: int = 440
const ASTEROID_RADIUS_SCALE: float = 0.4
const ASTEROID_MAX_RADIUS: float = 24.0
const ORBIT_ROCK_MIN: int = 128
const ORBIT_ROCK_MAX: int = 160
const BELT_TRAVEL_YEARS: float = 12.0
# Keep existing belt and map generation geometry independent of station art/orbit.
const ORBIT_WORLD_RADIUS: float = (435.0 + MINER_TRAVEL_SPEED * BELT_TRAVEL_YEARS) * 1.10
const STAR_EDGE_BELT_RADII: float = 4.0
const STAR_SITE_CHANCE: float = 0.30
const ASTEROID_SITE_CHANCE: float = 0.35
const ASTEROID_ORBIT_STEP: float = 1.0
const MAX_CRYSTAL_SHARE: float = 0.35
const NEBULA_STAR_CLEARANCE: float = 0.30
const NEBULA_HOME_CLEARANCE: float = 0.46
const NEBULA_MIN_AREA: float = 0.09
const NEBULA_WIDTH_RADIUS_CELLS: int = 3

static func valid_layout(layout: String) -> bool:
	return LAYOUTS.has(layout)

static func default_layout_for_mode(mode: String) -> String:
	if mode == "Crown of the Sun":
		return "Hub"
	return "Scramble" if mode == MODE_CONQUEST else DEFAULT_LAYOUT

static func layout_for_mode(layout: String, mode: String, player_count: int) -> String:
	if REGIONAL.PRESETS.has(layout):
		return layout
	if mode != MODE_CONQUEST or not valid_layout(layout) or (layout == "Ribbon" and player_count > 4):
		return "Scramble" if mode == MODE_CONQUEST else DEFAULT_LAYOUT
	return layout

const SYSTEMS_PER_PLAYER: int = 8 # Historical approximate star budget.
const PATTERN_SITES_PER_PLAYER: int = 24

static func cluster_count_for(_player_count: int, _layout: String) -> int:
	return 0

static func planetless_systems(seed_value: int, count: int, edges: Array, homes: int) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 176911
	var protected: Dictionary = {homes: true}
	for home in range(homes):
		protected[home] = true
		for edge in edges:
			var neighbor: int = edge[1] if edge[0] == home else (edge[0] if edge[1] == home else -1)
			if neighbor >= homes:
				protected[neighbor] = true
				break
	var candidates: Array[int] = []
	for index in range(homes, count):
		if not protected.has(index):
			candidates.append(index)
	for index in range(candidates.size() - 1, 0, -1):
		var other: int = rng.randi_range(0, index)
		var swap: int = candidates[index]
		candidates[index] = candidates[other]
		candidates[other] = swap
	candidates.resize(mini(candidates.size(), floori(float(count) * 0.5)))
	candidates.sort()
	return candidates

static func neutral_habitability(seed_value: int, count: int, edges: Array, homes: int, empty: Array[int], chance: float = 0.55) -> Array[int]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 841217
	var protected: Dictionary = {}
	for edge in edges:
		if edge[0] < homes and edge[1] > homes:
			protected[edge[1]] = true
		elif edge[1] < homes and edge[0] > homes:
			protected[edge[0]] = true
	var habitable: Array[int] = []
	for index in range(homes + 1, count):
		if not empty.has(index) and (protected.has(index) or rng.randf() < chance):
			habitable.append(index)
	return habitable

static func generate_skirmish(seed_value: int, player_count: int, layout: String, pirates: String, settings: Dictionary, mode: String) -> Dictionary:
	if layout.is_empty():
		layout = default_layout_for_mode(mode)
	return generate(seed_value, player_count, layout, pirates, settings, mode, "", mode in [MODE_CONQUEST, "Crown of the Sun"])

static func generate(base_seed: int, player_count: int = 3, _layout: String = "", pirates: String = DEFAULT_PIRATES, settings: Dictionary = {}, mode: String = "Crown of the Sun", regional_preset: String = "", sparse_skirmish: bool = false) -> Dictionary:
	settings = normalize_settings(settings)
	var density: String = settings["nebula_density"]
	# Keep the displayed seed reusable; Lots uses the original generation seed.
	var seed_value: int = base_seed ^ int(NEBULA_SEED_SALTS[density])
	var spacing_factor: float = preset_factor(settings, "size", 0.85, 1.30)
	var spacing: float = RADIAL_STAR_SPACING * spacing_factor
	var ore_factor: float = preset_factor(settings, "resources", 0.65, 1.50)
	var habitable_chance: float = 0.25 if settings["habitability"] == "Sparse" else (0.85 if settings["habitability"] == "Rich" else 0.55)
	player_count = clampi(player_count, 1, 8)
	var layout: String = layout_for_mode(_layout, mode, player_count)
	if REGIONAL.PRESETS.has(layout):
		regional_preset = layout
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var rotation: float = rng.randf_range(0.0, TAU)
	var ring_count: int = player_count * 2
	var inner_radius: float = maxf(RADIAL_INNER_MIN * spacing_factor, spacing / (2.0 * sin(PI / float(ring_count))))
	var outer_radius: float = inner_radius + spacing
	var home_radius: float = outer_radius + spacing
	var extent: float = maxf(home_radius * FRONTIER_RADIUS_FACTOR, home_radius + ORBIT_WORLD_RADIUS * 1.10 * STAR_EDGE_BELT_RADII + 1.0)
	var center := Vector2.ONE * extent
	var bounds: Vector2 = center * 2.0
	var points: Array[Vector2] = []
	for player in range(player_count):
		points.append(center + Vector2.from_angle(rotation + TAU * float(player) / float(player_count)) * home_radius)
	# Preserve home indices; reserve the next index for the Imperial core.
	var imperial_system: int = points.size()
	points.append(center)
	var inner_start: int = points.size()
	for k in range(ring_count):
		points.append(center + Vector2.from_angle(rotation + TAU * (float(k) + 0.5) / float(ring_count)) * inner_radius)
	var outer_start: int = points.size()
	for k in range(ring_count):
		points.append(center + Vector2.from_angle(rotation + TAU * (float(k) + 0.15) / float(ring_count)) * outer_radius)
	# Separate RNG retains symmetric homes/core and lane topology.
	var jitter := RandomNumberGenerator.new()
	jitter.seed = seed_value + 273091
	for index in range(inner_start, points.size()):
		points[index] += Vector2.from_angle(jitter.randf_range(0.0, TAU)) * jitter.randf_range(0.0, spacing * 0.10)
	var clusters: Array[int] = []
	clusters.resize(points.size())
	clusters.fill(-1)
	var degrees: Array[int] = []
	degrees.resize(points.size())
	degrees.fill(0)
	var edges: Array = []
	# Connected three-port graph for existing strategic queries.
	_add_edge(edges, degrees, [imperial_system, inner_start])
	for k in range(ring_count - 1):
		_add_edge(edges, degrees, [inner_start + k, inner_start + k + 1])
		_add_edge(edges, degrees, [outer_start + k, outer_start + k + 1])
	_add_edge(edges, degrees, [inner_start + ring_count - 1, outer_start + ring_count - 1])
	for player in range(player_count):
		_add_edge(edges, degrees, [player, outer_start + player * 2])
	if layout != DEFAULT_LAYOUT and not REGIONAL.PRESETS.has(regional_preset):
		var pattern: Dictionary = _conquest_pattern(layout, player_count, spacing, rng)
		points.assign(pattern["points"])
		edges = pattern["edges"]
		degrees.assign(pattern["degrees"])
		bounds = pattern["size"]
		center = bounds * 0.5
		clusters.resize(points.size())
		clusters.fill(-1)
	# Regional presets are opt-in playtest layouts; legacy and tutorial maps remain available.
	var regional: Dictionary = {}
	if REGIONAL.PRESETS.has(regional_preset):
		regional = REGIONAL.generate(seed_value, player_count, spacing, regional_preset)
		points.assign(regional["points"])
		edges = regional["edges"]
		bounds = regional["size"]
		center = bounds * 0.5
		clusters = []
		clusters.resize(points.size())
		clusters.fill(-1)
	# Pulsars temporarily disabled in generated matches. Legacy/synthetic fields remain supported.
	var fields: Array = []
	var field_edges: Array = []
	# Larger outer patches still fit the compact frontier, clear of stars,
	# their orbital belts, each other, and protected graph links.
	for player in range(player_count if layout == DEFAULT_LAYOUT and regional.is_empty() else 0):
		for slot in range(2):
			if degrees[player] >= MAX_CONNECTIONS:
				break
			var patch_radius: float = rng.randf_range(1100.0, 1800.0) * sqrt(RANDOM_FIELD_AREA_MULTIPLIER)
			for attempt in range(18):
				var angle: float = rotation + TAU * float(player) / float(player_count)
				angle += (-1.0 if slot == 0 else 1.0) * rng.randf_range(0.12, 0.38)
				var distance: float = home_radius + rng.randf_range(0.20, 0.82) * (extent - home_radius)
				var location: Vector2 = center + Vector2.from_angle(angle) * distance
				if not Rect2(Vector2.ONE * patch_radius, bounds - Vector2.ONE * patch_radius * 2.0).has_point(location):
					continue
				var clear: bool = true
				for star in points:
					if location.distance_to(star) < patch_radius + ORBIT_WORLD_RADIUS * 1.3 + ASTEROID_MAX_RADIUS:
						clear = false
						break
				if not clear:
					continue
				var field: Dictionary = _field_at(location, patch_radius, points, edges, fields, degrees, 0, player)
				if field.is_empty():
					continue
				field.merge({"Metals": rng.randf_range(1.0, 2.0), "Crystals": rng.randf_range(1.0, 2.0), "pattern_cluster": true})
				fields.append(field)
				break
	# Nonradial layouts keep the orbital pools and attempt a large extra home patch.
	if layout != DEFAULT_LAYOUT and regional.is_empty():
		for player in range(player_count):
			for attempt in range(24):
				var angle: float = rng.randf_range(0.0, TAU)
				var radius: float = rng.randf_range(1100.0, 1800.0) * sqrt(RANDOM_FIELD_AREA_MULTIPLIER)
				var location: Vector2 = points[player] + Vector2.from_angle(angle) * spacing * 0.75
				if not Rect2(Vector2.ONE * radius, bounds - Vector2.ONE * radius * 2.0).has_point(location):
					continue
				var clear: bool = true
				for star in points:
					if location.distance_to(star) < radius + ORBIT_WORLD_RADIUS * 1.3:
						clear = false
						break
				if not clear:
					continue
				var patch: Dictionary = _field_at(location, radius, points, edges, fields, degrees, 0, player)
				if not patch.is_empty():
					patch.merge({"Metals": rng.randf_range(1.0, 2.0), "Crystals": rng.randf_range(1.0, 2.0), "pattern_cluster": true})
					fields.append(patch)
					break
	# Preserve one orbital resource pool per star and existing rock identity.
	var rings: Array = []
	for anchor in range(points.size()):
		var star: Vector2 = points[anchor]
		var nearest: float = INF
		for other in range(points.size()):
			if other != anchor:
				nearest = minf(nearest, star.distance_to(points[other]))
		var room: float = nearest * 0.44
		for special in fields:
			if bool(special.get("antimatter", false)):
				room = minf(room, (star.distance_to(special["position"]) - float(special["radius"])) * 0.72)
		var orbit_radius: float = maxf(12.0, minf(ORBIT_WORLD_RADIUS * rng.randf_range(0.90, 1.10), room * 0.90))
		var phase: float = rng.randf_range(0.0, TAU)
		var node: Vector2 = star + Vector2.from_angle(phase) * orbit_radius * 0.45
		var rate: float = rng.randf_range(0.0015, 0.0035) * (1.0 if rng.randf() < 0.5 else -1.0)
		rings.append({"position": node, "radius": orbit_radius * 1.75, "anchor": anchor, "access": [anchor],
			"orbit_center": star, "orbit_radius": orbit_radius, "orbit_rate": rate,
			"Metals": rng.randf_range(1.0, 2.0), "Crystals": rng.randf_range(1.0, 2.0)})
	for edge in field_edges:
		edge[0] += rings.size()
		edge[1] += rings.size()
	fields = rings + fields
	for field in fields:
		_populate_field(field, rng)
		if not bool(field.get("antimatter", false)):
			for chunk in field["chunks"]:
				chunk["initial"] = float(chunk["initial"]) * ore_factor
				chunk["remaining"] = float(chunk["remaining"]) * ore_factor
		if bool(field.get("antimatter", false)):
			field["Metals"] = 0.0
			field["Crystals"] = 0.0
			field[ANTIMATTER] = 1.0
			for chunk in field["chunks"]:
				chunk["resource"] = ANTIMATTER
				chunk["remaining"] = floorf(float(chunk["remaining"]))
				chunk["initial"] = chunk["remaining"]
	# Scale only after all placement, clearance and seeded resource decisions.
	# Topology, RNG consumption, rock IDs, ore amounts and angular rates stay identical.
	for i in range(points.size()):
		points[i] *= MAP_LINEAR_SCALE
	for field in fields:
		_scale_generated_field(field, MAP_LINEAR_SCALE)
	_ensure_crystal_deposits(fields, points, player_count)
	if not regional.is_empty():
		for region in regional["regions"]:
			region["center"] *= MAP_LINEAR_SCALE
			region["radius"] *= MAP_LINEAR_SCALE
		for gate in regional["gates"]:
			gate["position"] *= MAP_LINEAR_SCALE
		for field in fields:
			field["region"] = regional["system_regions"][int(field["anchor"])]
		# Each region gets a neutral crystal belt without changing total ore.
		for region in regional["regions"]:
			_seed_crystal_deposit(fields[int(region["systems"][1])])
		if sparse_skirmish:
			# Keep the first star and the existing resource fields and gates in each
			# region. Fields retain their IDs, geometry and ore, but access now
			# routes through the remaining star rather than the removed anchors.
			points.resize(regional["regions"].size())
			clusters.resize(points.size())
			edges.clear()
			regional["system_regions"].resize(points.size())
			for region in regional["regions"]:
				region["systems"].resize(1)
			for field in fields:
				var anchor: int = int(regional["regions"][field["region"]]["systems"][0])
				field["anchor"] = anchor
				field["access"] = [anchor]
	var names: Array[String] = system_names(seed_value, points.size())
	if mode != MODE_CONQUEST:
		names[imperial_system] += " (Empire)"
	var empty: Array[int] = planetless_systems(seed_value, points.size(), edges, player_count)
	var result: Dictionary = {"seed": base_seed, "layout": layout, "mode": mode, "settings": settings, "pirates": "Disabled" if mode == MODE_CONQUEST else (pirates if PIRATE_LEVELS.has(pirates) else DEFAULT_PIRATES), "planetless": empty, "neutral_habitable": neutral_habitability(seed_value, points.size(), edges, player_count, empty, habitable_chance), "antimatter_home_clearance": spacing * MAP_LINEAR_SCALE, "names": names, "points": points, "edges": edges, "clusters": clusters, "fields": fields, "field_edges": field_edges, "size": bounds * MAP_LINEAR_SCALE, "cluster_sizes": [], "player_count": player_count, "max_junctions": points.size(), "imperial_system": -1 if mode == MODE_CONQUEST else imperial_system}
	if not regional.is_empty():
		result.merge({"regional_preset": regional["preset"], "regions": regional["regions"], "system_regions": regional["system_regions"], "gates": regional["gates"]})
		if sparse_skirmish:
			result["sparse_skirmish"] = true
			result["targeted_station_founding"] = true
	var clouds: Array = [] if density == "None" else _generated_nebulae(result, spacing * MAP_LINEAR_SCALE, seed_value)
	result["nebulae"] = _thin_nebulae(clouds, seed_value) if density == "Some" else clouds
	return result

static func make_nebula(center: Vector2, axes: Vector2, angle: float, noise_seed: int) -> Dictionary:
	var noise := FastNoiseLite.new()
	noise.seed = noise_seed
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 0.85
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	var outline := PackedVector2Array()
	var bound: float = 0.0
	for i in range(48):
		var unit: Vector2 = Vector2.from_angle(TAU * float(i) / 48.0)
		var sample: Vector2 = unit * 2.3 + Vector2(13.7, 9.1)
		var length: float = 1.0 + noise.get_noise_2dv(sample) * 0.55
		var offset: Vector2 = (unit * axes * length).rotated(angle)
		outline.append(center + offset)
		bound = maxf(bound, offset.length())
	return {"center": center, "radius": bound + 0.1, "outline": outline}

static func in_nebula(map_data: Dictionary, point: Vector2) -> bool:
	return nebula_at(map_data, point) >= 0

static func nebula_at(map_data: Dictionary, point: Vector2) -> int:
	var clouds: Array = map_data.get("nebulae", [])
	for index in range(clouds.size()):
		var nebula: Dictionary = clouds[index]
		var radius: float = nebula["radius"]
		if point.distance_squared_to(nebula["center"]) <= radius * radius and Geometry2D.is_point_in_polygon(point, nebula["outline"]):
			return index
	return -1

static func nebulae_near(map_data: Dictionary, point: Vector2, reach: float) -> Array:
	var nearby: Array = []
	for cloud: Dictionary in map_data.get("nebulae", []):
		var radius: float = float(cloud["radius"]) + reach
		if point.distance_squared_to(cloud["center"]) <= radius * radius:
			nearby.append(cloud)
	return nearby

# Optional packed edge pairs are aligned to clouds and cover the whole ray.
static func nebula_clear_line(clouds: Array, origin: Vector2, target: Vector2, source_cloud: Dictionary, local_edges: Array[PackedVector2Array] = []) -> bool:
	if origin == target:
		return true
	for cloud_index in range(clouds.size()):
		var cloud: Dictionary = clouds[cloud_index]
		var center: Vector2 = cloud["center"]
		var radius: float = cloud["radius"]
		if Geometry2D.get_closest_point_to_segment(center, origin, target).distance_squared_to(center) > radius * radius:
			continue
		var outline: PackedVector2Array = cloud["outline"]
		var starts_inside: bool = is_same(cloud, source_cloud)
		var ends_inside: bool = target.distance_squared_to(center) <= radius * radius and Geometry2D.is_point_in_polygon(target, outline)
		if ends_inside and not starts_inside:
			return false
		# An observer inside can look out through the near edge, but
		# cannot see across another lobe of a concave cloud.
		var allowed_crossings: int = 1 if starts_inside and not ends_inside else 0
		var exit: Vector2 = Vector2.INF
		var edges: PackedVector2Array = outline if local_edges.is_empty() else local_edges[cloud_index]
		var stride: int = 1 if local_edges.is_empty() else 2
		for i in range(0, edges.size(), stride):
			var crossing: Variant = Geometry2D.segment_intersects_segment(origin, target, edges[i], edges[(i + 1) % edges.size()])
			if crossing == null or (exit.is_finite() and exit.is_equal_approx(crossing)):
				continue
			if allowed_crossings == 0:
				return false
			exit = crossing
			allowed_crossings -= 1
	return true

static func nebula_source(map_data: Dictionary, origin: Vector2) -> Dictionary:
	var index: int = nebula_at(map_data, origin)
	return map_data["nebulae"][index] if index >= 0 else {}

static func _generated_nebulae(map_data: Dictionary, spacing: float, seed_value: int) -> Array:
	var noise := FastNoiseLite.new()
	noise.seed = seed_value ^ 0x4e454255
	noise.noise_type = FastNoiseLite.TYPE_PERLIN
	noise.frequency = 1.0 / (spacing * 1.15)
	noise.fractal_type = FastNoiseLite.FRACTAL_FBM
	noise.fractal_octaves = 3
	noise.fractal_gain = 0.30
	var cell: float = spacing / 28.0
	var clouds: Array = []
	var regions: Array = map_data.get("regions", [])
	var bounds := Rect2(Vector2.ZERO, map_data["size"])
	if regions.is_empty():
		_trace_nebulae(clouds, noise, bounds, {}, cell, spacing, map_data)
	else:
		# Use the same world-space field in every playable disk, without tracing unreachable space.
		for region: Dictionary in regions:
			var reach: Vector2 = Vector2.ONE * float(region["radius"])
			_trace_nebulae(clouds, noise, Rect2(region["center"] - reach, reach * 2.0).intersection(bounds), region, cell, spacing, map_data)
	return clouds

static func _thin_nebulae(clouds: Array, seed_value: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x4e425448
	var remaining: int = ceili(clouds.size() * 0.5)
	var kept: Array = []
	for index in range(clouds.size()):
		if remaining == 0:
			break
		if rng.randi_range(0, clouds.size() - index - 1) < remaining:
			kept.append(clouds[index])
			remaining -= 1
	return kept

static func _trace_nebulae(clouds: Array, noise: FastNoiseLite, bounds: Rect2, region: Dictionary, cell: float, spacing: float, map_data: Dictionary) -> void:
	var origin: Vector2 = (bounds.position / cell).ceil() * cell
	var dimensions := Vector2i(((bounds.end - origin) / cell).floor())
	var mask := BitMap.new()
	mask.create(dimensions)
	var region_center: Vector2 = region.get("center", Vector2.ZERO)
	var region_limit: float = pow(float(region.get("radius", INF)) - cell * 1.5, 2.0)
	for y in range(1, dimensions.y - 1):
		for x in range(1, dimensions.x - 1):
			var point := origin + Vector2(x, y) * cell
			if point.distance_squared_to(region_center) <= region_limit and noise.get_noise_2dv(point) > 0.15:
				mask.set_bit(x, y, true)
	# Carve clearance before tracing, so a lobe in a star lane survives
	# even when its original noise contour extended toward a nearby system.
	var points: Array = map_data["points"]
	for index in range(points.size()):
		var clearance := spacing * (NEBULA_HOME_CLEARANCE if index < int(map_data["player_count"]) else NEBULA_STAR_CLEARANCE)
		_clear_nebula_disk(mask, origin, cell, points[index], clearance)
	for gate: Dictionary in map_data.get("gates", []):
		_clear_nebula_disk(mask, origin, cell, gate["position"], REGIONAL.ASSEMBLY_RADIUS)
	mask = _open_nebula_mask(mask)
	for outline: PackedVector2Array in mask.opaque_to_polygons(Rect2i(Vector2i.ZERO, dimensions), 1.1):
		for i in range(outline.size()):
			outline[i] = origin + outline[i] * cell
		var triangles := Geometry2D.triangulate_polygon(outline)
		if triangles.is_empty():
			continue
		var area: float = 0.0
		var largest: float = 0.0
		var center := Vector2.ZERO
		for i in range(0, triangles.size(), 3):
			var a := outline[triangles[i]]
			var b := outline[triangles[i + 1]]
			var c := outline[triangles[i + 2]]
			var triangle_area: float = absf((b - a).cross(c - a)) * 0.5
			area += triangle_area
			if triangle_area > largest:
				largest = triangle_area
				center = (a + b + c) / 3.0
		if area < spacing * spacing * NEBULA_MIN_AREA:
			continue
		var radius: float = 0.0
		for vertex in outline:
			radius = maxf(radius, center.distance_to(vertex))
		var cloud := {"center": center, "radius": radius + 0.1, "outline": outline}
		if _nebula_is_clear(cloud, map_data, spacing):
			clouds.append(cloud)

static func _open_nebula_mask(mask: BitMap) -> BitMap:
	# Keep the union of disks that fit entirely in the carved mask.
	var radius: int = NEBULA_WIDTH_RADIUS_CELLS
	var dimensions := mask.get_size()
	var opened := BitMap.new()
	opened.create(dimensions)
	var disk_rows := PackedInt32Array()
	for dy in range(-radius, radius + 1):
		disk_rows.append(floori(sqrt(float(radius * radius - dy * dy))))
	for y in range(radius, dimensions.y - radius):
		for x in range(radius, dimensions.x - radius):
			if not mask.get_bit(x, y):
				continue
			var fits: bool = true
			for row in range(disk_rows.size()):
				var half: int = disk_rows[row]
				for dx in range(-half, half + 1):
					if not mask.get_bit(x + dx, y + row - radius):
						fits = false
						break
				if not fits:
					break
			if fits:
				for row in range(disk_rows.size()):
					var half: int = disk_rows[row]
					opened.set_bit_rect(Rect2i(x - half, y + row - radius, 2 * half + 1, 1), true)
	return opened

static func _clear_nebula_disk(mask: BitMap, origin: Vector2, cell: float, point: Vector2, clearance: float) -> void:
	var center := (point - origin) / cell
	# Leave room for the lattice edge and contour simplification.
	var radius := clearance / cell + 2.5
	var dimensions := mask.get_size()
	for y in range(maxi(0, ceili(center.y - radius)), mini(dimensions.y, floori(center.y + radius) + 1)):
		var half := sqrt(maxf(0.0, radius * radius - pow(float(y) - center.y, 2.0)))
		var left := maxi(0, ceili(center.x - half))
		var right := mini(dimensions.x, floori(center.x + half) + 1)
		if left < right:
			mask.set_bit_rect(Rect2i(left, y, right - left, 1), false)

static func _nebula_is_clear(cloud: Dictionary, map_data: Dictionary, spacing: float) -> bool:
	var points: Array = map_data["points"]
	for index in range(points.size()):
		var clearance := spacing * (NEBULA_HOME_CLEARANCE if index < int(map_data["player_count"]) else NEBULA_STAR_CLEARANCE)
		if _nebula_touches(cloud, points[index], clearance):
			return false
	for gate: Dictionary in map_data.get("gates", []):
		if _nebula_touches(cloud, gate["position"], REGIONAL.ASSEMBLY_RADIUS):
			return false
	return true

static func _nebula_touches(cloud: Dictionary, point: Vector2, clearance: float) -> bool:
	if point.distance_squared_to(cloud["center"]) > pow(float(cloud["radius"]) + clearance, 2.0):
		return false
	var outline: PackedVector2Array = cloud["outline"]
	if Geometry2D.is_point_in_polygon(point, outline):
		return true
	for i in range(outline.size()):
		var nearest := Geometry2D.get_closest_point_to_segment(point, outline[i], outline[(i + 1) % outline.size()])
		if point.distance_squared_to(nearest) <= clearance * clearance:
			return true
	return false

# Preserve the usual frontier-only crystal distribution whenever possible.
# If placement produced no standalone ordinary fields, give each home a
# nearby neutral orbital deposit instead (distinct belts where possible).
# No extra RNG draws, topology changes or added ore tonnage.
static func _ensure_crystal_deposits(fields: Array, points: Array[Vector2], player_count: int) -> void:
	var ordinary_patch: Dictionary = {}
	for index in range(points.size(), fields.size()):
		var field: Dictionary = fields[index]
		if bool(field.get("antimatter", false)) or field.get("chunks", []).is_empty():
			continue
		if ordinary_patch.is_empty():
			ordinary_patch = field
		for chunk in field["chunks"]:
			if chunk["resource"] == "Crystals" and float(chunk["initial"]) > 0.0:
				return
	if not ordinary_patch.is_empty():
		_seed_crystal_deposit(ordinary_patch)
		return
	var chosen: Dictionary = {}
	for player in range(player_count):
		var nearest: int = -1
		var distance: float = INF
		for anchor in range(player_count, points.size()):
			if chosen.has(anchor) or anchor >= fields.size() or fields[anchor].get("chunks", []).is_empty():
				continue
			var candidate_distance: float = points[player].distance_squared_to(points[anchor])
			if candidate_distance < distance:
				distance = candidate_distance
				nearest = anchor
		if nearest >= 0:
			chosen[nearest] = true
			_seed_crystal_deposit(fields[nearest])

static func _seed_crystal_deposit(field: Dictionary) -> void:
	var chunks: Array = (field["chunks"] as Array).filter(func(chunk: Dictionary) -> bool: return chunk["resource"] != "")
	if chunks.size() < 2:
		return
	const FALLBACK_SHARE: float = 0.20
	var crystal_count: int = clampi(roundi(float(chunks.size()) * FALLBACK_SHARE), 1, chunks.size() - 1)
	var totals: Dictionary = {"Metals": 0.0, "Crystals": 0.0}
	for index in range(chunks.size()):
		var chunk: Dictionary = chunks[index]
		var ore: String = "Crystals" if index < crystal_count else "Metals"
		chunk["resource"] = ore
		totals[ore] += float(chunk["initial"])
	var total: float = float(totals["Metals"]) + float(totals["Crystals"])
	for chunk in chunks:
		var ore: String = chunk["resource"]
		var share: float = FALLBACK_SHARE if ore == "Crystals" else 1.0 - FALLBACK_SHARE
		var amount: float = float(chunk["initial"]) * total * share / float(totals[ore])
		chunk["initial"] = amount
		chunk["remaining"] = amount
	field["Crystals"] = 1.0

# Preserve homes first and the common orbit/resource generation path. Ribbon
# uses one arm per faction; the four-way junction is split to keep three ports.
static func _conquest_pattern(layout: String, players: int, spacing: float, rng: RandomNumberGenerator) -> Dictionary:
	var points: Array[Vector2] = []
	var edges: Array = []
	var degrees: Array[int] = []
	if layout == "Ribbon":
		var directions: Array[Vector2] = [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]
		for player in range(players):
			points.append(directions[player] * spacing * 5.0)
		var junction: int = points.size()
		points.append(Vector2(-0.3, 0.0) * spacing if players == 4 else Vector2.ZERO)
		if players == 4:
			points.append(Vector2(0.3, 0.0) * spacing)
			edges.append([junction, junction + 1])
		for player in range(players):
			var previous: int = player
			for segment in range(4, 0, -1):
				var node: int = points.size()
				points.append(directions[player] * spacing * float(segment))
				edges.append([previous, node])
				previous = node
			edges.append([previous, junction + 1 if players == 4 and player in [1, 3] else junction])
	else:
		var cols: int = maxi(3, ceili(sqrt(float(players * 5 + 1))))
		var rows: int = maxi(2, ceili(float(players * 5 + 1) / float(cols)))
		var raw: Array[Vector2] = []
		for row in range(rows):
			for col in range(cols):
				var point := Vector2(float(col), float(row))
				if layout == "Hex Grid":
					point = Vector2(float(col) + 0.5 * float(row % 2), float(row) * sqrt(3.0) * 0.5)
				elif layout == "Scramble":
					point += Vector2(rng.randf_range(-0.28, 0.28), rng.randf_range(-0.28, 0.28))
				raw.append(point * spacing)
		var perimeter: Array[int] = []
		for col in range(cols):
			perimeter.append(col)
		for row in range(1, rows):
			perimeter.append(row * cols + cols - 1)
		for col in range(cols - 2, -1, -1):
			perimeter.append((rows - 1) * cols + col)
		for row in range(rows - 2, 0, -1):
			perimeter.append(row * cols)
		var ordered: Array[int] = []
		var phase: int = rng.randi_range(0, perimeter.size() - 1)
		for player in range(players):
			ordered.append(perimeter[(phase + floori(float(player * perimeter.size()) / float(players))) % perimeter.size()])
		for index in range(raw.size()):
			if not ordered.has(index):
				ordered.append(index)
		for index in ordered:
			points.append(raw[index])
		var previous: int = -1
		for row in range(rows):
			for offset in range(cols):
				var col: int = offset if row % 2 == 0 else cols - 1 - offset
				var node: int = ordered.find(row * cols + col)
				if previous >= 0:
					edges.append([previous, node])
				previous = node
		degrees.resize(points.size())
		degrees.fill(0)
		for edge in edges:
			degrees[edge[0]] += 1
			degrees[edge[1]] += 1
		for a in range(points.size()):
			for b in range(a + 1, points.size()):
				if degrees[a] >= MAX_CONNECTIONS or degrees[b] >= MAX_CONNECTIONS or edges.has([a, b]) or edges.has([b, a]):
					continue
				if points[a].distance_to(points[b]) <= spacing * 1.13:
					_add_edge(edges, degrees, [a, b])
	degrees.resize(points.size())
	degrees.fill(0)
	for edge in edges:
		degrees[edge[0]] += 1
		degrees[edge[1]] += 1
	var low: Vector2 = points[0]
	var high: Vector2 = points[0]
	for point in points:
		low = low.min(point)
		high = high.max(point)
	var margin: Vector2 = Vector2.ONE * spacing * 1.25
	for index in range(points.size()):
		points[index] += margin - low
	return {"points": points, "edges": edges, "degrees": degrees, "size": high - low + margin * 2.0}

## First tutorial chapter: only the player home and its orbital mining field
## exist in the authoritative topology. No hidden competing factions.
# Chapter 1 uses the established regional geometry, a fixed scenario seed,
# named local systems and explicit route bindings. No rival home is generated.
static func campaign_expedition(seed_value: int, settings: Dictionary = {}) -> Dictionary:
	var result: Dictionary = generate(seed_value, 1, "Hub", DEFAULT_PIRATES, settings, MODE_CONQUEST)
	result["regions"][0]["name"] = "Meridian"
	result["regions"][1]["name"] = "Narrows"
	var home: Array = result["regions"][0]["systems"]
	var frontier: Array = result["regions"][1]["systems"]
	var local_names: Array[String] = ["Meridian", "Vesper", "Hearth", "Far Lantern"]
	var frontier_names: Array[String] = ["Narrows Approach", "Ash Reach", "Longwatch", "Pale Harbor"]
	for i in range(home.size()):
		result["names"][int(home[i])] = local_names[i]
	for i in range(frontier.size()):
		result["names"][int(frontier[i])] = frontier_names[i]
	var meridian: Vector2 = result["points"][int(home[0])]
	var axis: Vector2 = meridian.direction_to(result["regions"][0]["center"])
	var side: Vector2 = axis.orthogonal()
	var transport: Vector2 = meridian + axis * 5700.0
	result["nebulae"] = [make_nebula(transport - axis * 2100.0, Vector2(1000, 720), axis.angle(), 8101)]
	var gates: Array = result["gates"]
	var near: Vector2 = result["regions"][0]["center"]
	var far: Vector2 = result["regions"][1]["center"]
	var forward: Vector2 = near.direction_to(far)
	var north: Vector2 = forward.orthogonal()
	if north.y > 0.0:
		north = -north
	var offset: Vector2 = (forward * 0.42 + north).normalized() * float(result["regions"][0]["radius"]) * 0.72
	gates[0]["name"] = "Alternate Gate"
	gates[1]["name"] = "Alternate Gate"
	gates[0]["uncharted"] = true
	gates[1]["uncharted"] = true
	gates.append({"id": 2, "region": 0, "destination": 3, "position": near + offset, "name": "Northern Gate", "offline": true})
	gates.append({"id": 3, "region": 1, "destination": 2, "position": far + offset, "name": "Northern Gate", "offline": true})
	var blockade: Vector2 = gates[0]["position"]
	var closure: Vector2 = gates[2]["position"]
	var evacuation_axis: Vector2 = closure.direction_to(meridian)
	var evacuation_start: Vector2 = closure + evacuation_axis * 800.0
	result["campaign_route"] = {"home_system": int(home[0]), "gate": 0, "primary_gate": 2, "destination_region": 1,
		"blockade_posts": [blockade - forward * 300.0 - north * 950.0, blockade + north * 1100.0],
		"beacon": meridian + axis * 2700.0 + side * 1500.0, "search_center": transport + side * 650.0,
		"search_radius": 1350.0, "transport": transport, "transport_system": int(home[0]),
		"evacuation_start": evacuation_start, "evacuation_posts": [
			evacuation_start + evacuation_axis * 2800.0 + evacuation_axis.orthogonal() * 950.0,
			evacuation_start + evacuation_axis * 3700.0 - evacuation_axis.orthogonal() * 1200.0]}
	return result

static func campaign_narrows(seed_value: int, settings: Dictionary = {}) -> Dictionary:
	var result: Dictionary = generate(seed_value, 1, "Hub", DEFAULT_PIRATES, settings, MODE_CONQUEST)
	var region: Dictionary = result["regions"][0]
	region["name"] = "Narrows"
	result["regions"][1]["name"] = "Haven Approach"
	var home: int = int(region["home"])
	result["names"][home] = "Ash Reach"
	var star: Vector2 = result["points"][home]
	var inward: Vector2 = star.direction_to(region["center"])
	var wreck: Vector2 = star + inward * 5300.0 + inward.orthogonal() * 1800.0
	var arrival: Vector2 = star - inward * 2150.0
	var courier_start: Vector2 = wreck - inward.orthogonal() * 3300.0
	result["gates"][0]["name"] = "Haven Gate"
	result["gates"][1]["name"] = "Haven Gate"
	# Passage is the outcome of the mission, not a way to leave the escort.
	result["gates"][0]["offline"] = true
	result["gates"][1]["offline"] = true
	result["nebulae"] = [make_nebula(wreck + inward.orthogonal() * 2050.0, Vector2(1200, 800), inward.angle(), seed_value)]
	result["campaign_narrows"] = {"home_system": home, "arrival": arrival, "wreck": wreck,
		"raider_post": wreck - inward * 900.0 - inward.orthogonal() * 900.0,
		"patrol_post": star.lerp(wreck, 0.5), "flanker_post": wreck + inward * 1900.0,
		"courier_start": courier_start, "courier_ambush": courier_start + inward * 750.0, "stage_courier": true}
	return result

static func tutorial_opening(seed_value: int) -> Dictionary:
	var generated: Dictionary = generate(seed_value, 1)
	var map_data: Dictionary = generated.duplicate()
	map_data.erase("nebulae")
	# Reserve the four star indices before any structure or route gets an ID.
	# Only the home belt exists in the live field roster until expansion.
	var source_indices: Array[int] = [0, 4, 2, 1]
	var points: Array[Vector2] = []
	var belts: Array = []
	# A home sector plus an empty western exploration strip.
	# Future sectors extend to the right without shifting existing coordinates.
	var half: float = 3500.0
	for source in source_indices:
		var source_field: Dictionary = generated["fields"][source]
		var star: Vector2 = generated["points"][source]
		var center: Vector2 = source_field["position"]
		half = maxf(half, center.distance_to(star) + float(source_field.get("rock_extent", source_field["radius"])) + 400.0)
	half = ceilf(half / 500.0) * 500.0
	var west_padding: float = maxf(half * 2.0, 10000.0)
	for source in source_indices:
		var slot: int = points.size()
		var point := Vector2(west_padding + half + float(slot) * half * 2.0, half)
		points.append(point)
		var field: Dictionary = generated["fields"][source].duplicate(true)
		_translate_tutorial_field(field, point - (generated["points"][source] as Vector2))
		field["anchor"] = slot
		field["access"] = [slot]
		belts.append(field)
	map_data["points"] = points
	map_data["names"] = ["Home", "Frontier", "Neighbor", "Imperial Core (Empire)"]
	map_data["clusters"] = [-1, -1, -1, -1]
	map_data["fields"] = [belts[0]]
	map_data["tutorial_belts"] = belts.slice(1)
	map_data["tutorial_active_systems"] = 1
	map_data["tutorial_sector_size"] = half * 2.0
	map_data["tutorial_west_padding"] = west_padding
	map_data["size"] = Vector2(west_padding + half * 2.0, half * 2.0)
	map_data["edges"] = []
	map_data["field_edges"] = []
	map_data["planetless"] = []
	map_data["neutral_habitable"] = [1]
	map_data["imperial_system"] = -1
	map_data["max_junctions"] = points.size()
	return map_data

# Replace the topology dictionary to invalidate identity-based graph caches.
# Previously active fields retain their live ore and stable indices.
static func tutorial_unlock_frontier(map_data: Dictionary) -> Dictionary:
	if int(map_data.get("tutorial_active_systems", 0)) != 1:
		return map_data
	return tutorial_unlock_next(map_data)

static func tutorial_unlock_next(map_data: Dictionary) -> Dictionary:
	var active: int = int(map_data.get("tutorial_active_systems", 0))
	if active < 1 or active >= 4:
		return map_data
	var expanded: Dictionary = map_data.duplicate()
	expanded["fields"] = map_data["fields"].duplicate()
	expanded["fields"].append(map_data["tutorial_belts"][active - 1].duplicate(true))
	expanded["edges"] = map_data["edges"].duplicate(true)
	expanded["edges"].append([active - 1, active])
	expanded["tutorial_active_systems"] = active + 1
	var sector_size: float = float(map_data["tutorial_sector_size"])
	expanded["size"] = Vector2(float(map_data.get("tutorial_west_padding", 0.0)) + sector_size * float(active + 1), sector_size)
	if active == 3:
		expanded["imperial_system"] = 3
	return expanded

static func _translate_tutorial_field(field: Dictionary, offset: Vector2) -> void:
	for key in ["position", "orbit_center"]:
		if field.has(key):
			field[key] += offset
	var outline: Array = field["outline"]
	for i in range(outline.size()):
		outline[i] += offset
	for lobe in field.get("belt_lobes", []):
		lobe["position"] += offset
	for rock in field["chunks"]:
		rock["position"] += offset

static func _scale_generated_field(field: Dictionary, factor: float) -> void:
	for key in ["position", "radius", "rock_extent", "orbit_center", "orbit_radius"]:
		if field.has(key):
			field[key] *= factor
	var outline: Array = field["outline"]
	for i in range(outline.size()):
		outline[i] *= factor
	for lobe in field.get("belt_lobes", []):
		lobe["position"] *= factor
		lobe["radius"] *= factor
	for rock in field["chunks"]:
		rock["position"] *= factor
		rock["radius"] *= factor
		if rock.has("orbit_offset"):
			rock["orbit_offset"] *= factor


# Existing seeded spin is uniform and immutable: use it to assign each
# rock to one of three mixed-speed cohorts without new RNG or wire state.
static func asteroid_size_fraction(rock: Dictionary) -> float:
	if rock["resource"] == "":
		return 1.0
	var initial: float = float(rock["initial"])
	return clampf(float(rock["remaining"]) / initial, 0.0, 1.0) if initial > 0.0 else 0.0

static func asteroid_orbit_group(rock: Dictionary) -> int:
	return clampi(floori(float(rock.get("rotation", 0.0)) / TAU * 3.0), 0, 2)

static func asteroid_orbit_transforms(field: Dictionary, elapsed: float) -> Array[Transform2D]:
	var transforms: Array[Transform2D] = []
	if not field.has("orbit_center"):
		return transforms
	var phase: float = maxf(0.0, elapsed) * float(field["orbit_rate"])
	var center: Vector2 = field["orbit_center"]
	for factor in [-1.1, 0.55, 1.1]:
		transforms.append(Transform2D(fposmod(phase * float(factor), TAU), center))
	return transforms

static func asteroid_orbit_position(rock: Dictionary, transforms: Array[Transform2D]) -> Vector2:
	if transforms.is_empty() or not rock.has("orbit_offset"):
		return rock["position"]
	return transforms[asteroid_orbit_group(rock)] * (rock["orbit_offset"] as Vector2)

# Authority and compact replica keep the same inexpensive coarse updates.
# Presentation evaluates these same transforms at the continuous planet clock.
static func update_asteroid_orbits(map_data: Dictionary, elapsed: float) -> void:
	var time: float = floorf(maxf(0.0, elapsed) / ASTEROID_ORBIT_STEP + 0.00001) * ASTEROID_ORBIT_STEP
	for field in map_data.get("fields", []):
		if not field.has("orbit_center"):
			continue
		var transforms: Array[Transform2D] = asteroid_orbit_transforms(field, time)
		for rock in field.get("chunks", []):
			rock["position"] = asteroid_orbit_position(rock, transforms)

static func _belt_outline(lobes: Array) -> PackedVector2Array:
	var outline := PackedVector2Array()
	for lobe in lobes:
		var ring := PackedVector2Array()
		for vertex in range(16):
			ring.append((lobe["position"] as Vector2) + Vector2.from_angle(TAU * float(vertex) / 16.0) * float(lobe["radius"]))
		if outline.is_empty():
			outline = ring
		else:
			var merged: Array[PackedVector2Array] = Geometry2D.merge_polygons(outline, ring)
			if merged.size() == 1:
				outline = merged[0]
			else:
				# Never substitute a convex hull that could close an open
				# passage if the polygon union unexpectedly fails.
				return PackedVector2Array()
	return outline

static func terrain_contains(field: Dictionary, point: Vector2) -> bool:
	if field.has("belt_lobes") or bool(field.get("pattern_cluster", false)):
		return Geometry2D.is_point_in_polygon(point, PackedVector2Array(field["outline"]))
	return point.distance_to(field["position"]) <= float(field["radius"])

static func polygon_blocks_segment(polygon: PackedVector2Array, a: Vector2, b: Vector2) -> bool:
	if Geometry2D.is_point_in_polygon(a, polygon) or Geometry2D.is_point_in_polygon(b, polygon):
		return true
	for i in range(polygon.size()):
		if Geometry2D.segment_intersects_segment(a, b, polygon[i], polygon[(i + 1) % polygon.size()]) != null:
			return true
	return false

static func _field_at(center: Vector2, radius: float, points: Array[Vector2], edges: Array, fields: Array, degrees: Array[int], first_node: int, required_anchor: int = -1) -> Dictionary:
	var field: Dictionary = _safe_field(center, radius, points, edges, fields)
	if field.is_empty():
		return {}
	var best: int = -1
	var distance: float = INF
	for node in range(first_node, points.size()):
		if degrees[node] >= MAX_CONNECTIONS or (required_anchor >= 0 and node != required_anchor):
			continue
		var clear: bool = true
		for other in fields:
			var position: Vector2 = other["position"]
			if Geometry2D.get_closest_point_to_segment(position, center, points[node]).distance_to(position) <= float(other["radius"]):
				clear = false
				break
		if clear and center.distance_squared_to(points[node]) < distance:
			best = node
			distance = center.distance_squared_to(points[node])
	if best < 0:
		return {}
	field["anchor"] = best
	field["access"] = [best]
	degrees[best] += 1
	return field

static func _ordinary_field(anchor: int, points: Array[Vector2], edges: Array, fields: Array, degrees: Array[int], rng: RandomNumberGenerator, protected_pair: Array = []) -> Dictionary:
	var start: float = rng.randf_range(0.0, TAU)
	for ring in range(5):
		for angle in range(16):
			var center: Vector2 = points[anchor] + Vector2.from_angle(start + TAU * float(angle) / 16.0) * (190.0 + float(ring) * 60.0)
			if protected_pair.size() == 2 and Geometry2D.get_closest_point_to_segment(center, protected_pair[0]["position"], protected_pair[1]["position"]).distance_to(center) <= 84.0:
				continue
			var field: Dictionary = _field_at(center, 84.0, points, edges, fields, degrees, 0, anchor)
			if not field.is_empty():
				field.merge({"Metals": rng.randf_range(1.0, 2.0), "Crystals": rng.randf_range(1.0, 2.0)})
				return field
	return {}

static func _safe_field(center: Vector2, radius: float, points: Array[Vector2], edges: Array, fields: Array) -> Dictionary:
	var anchor: int = -1
	var nearest: float = INF
	for i in range(points.size()):
		var distance: float = center.distance_to(points[i])
		if distance < radius + 45.0:
			return {}
		if distance < nearest:
			nearest = distance
			anchor = i
	for edge in edges:
		if Geometry2D.get_closest_point_to_segment(center, points[edge[0]], points[edge[1]]).distance_to(center) <= radius:
			return {}
	for field in fields:
		if center.distance_to(field["position"]) < radius + float(field["radius"]) + 30.0:
			return {}
		if Geometry2D.get_closest_point_to_segment(field["position"], points[anchor], center).distance_to(field["position"]) <= float(field["radius"]):
			return {}
		if Geometry2D.get_closest_point_to_segment(center, points[int(field["anchor"])], field["position"]).distance_to(center) <= radius:
			return {}
	return {"position": center, "radius": radius, "anchor": anchor}

static func system_names(seed_value: int, count: int) -> Array[String]:
	var prefixes := ["Astra", "Vey", "Kor", "Nyx", "Sol", "Tha", "Zer", "Eri", "Vor", "Ly", "Or", "Kael", "Nex", "Quor", "Vel", "Syr", "Ae", "Tal", "Iri", "Xan", "Dra", "Cyr", "Mer", "Rhy"]
	var suffixes := ["ion", "aris", "eth", "ora", "axis", "eon", "ara", "os", "ium", "aris", "una", "ath", "yra", "el", "on", "is", "eus", "arae", "ex", "ova"]
	var pool: Array[String] = []
	for prefix in prefixes:
		for suffix in suffixes:
			var name: String = prefix + suffix
			if not pool.has(name):
				pool.append(name)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 81173
	var names: Array[String] = []
	for i in range(count):
		var pick: int = rng.randi_range(0, pool.size() - 1)
		names.append(pool[pick])
		pool.remove_at(pick)
	return names

# Geometry stays inside the conservative obstacle radius used for route checks.
static func _populate_field(field: Dictionary, rng: RandomNumberGenerator) -> void:
	var center: Vector2 = field["position"]
	var radius: float = float(field["radius"])
	var rotation: float = rng.randf_range(0.0, TAU)
	var flatten: float = rng.randf_range(0.45, 0.95)
	var outline: Array[Vector2] = []
	for i in range(12):
		var angle: float = TAU * float(i) / 12.0
		var length: float = rng.randf_range(0.65, 0.96)
		outline.append(center + (Vector2.from_angle(angle) * Vector2(1.0, flatten) * radius * length).rotated(rotation))
	var patch: bool = bool(field.get("pattern_cluster", false))
	var patch_noise: FastNoiseLite
	var patch_polygon := PackedVector2Array()
	if patch:
		patch_noise = FastNoiseLite.new()
		patch_noise.seed = rng.randi_range(1, 2147483646)
		patch_noise.noise_type = FastNoiseLite.TYPE_PERLIN
		patch_noise.frequency = 2.1
		patch_noise.fractal_octaves = 4
		outline.clear()
		for i in range(RANDOM_FIELD_OUTLINE_POINTS):
			var axis: Vector2 = Vector2.from_angle(TAU * float(i) / float(RANDOM_FIELD_OUTLINE_POINTS))
			var reach: float = clampf(0.77 + patch_noise.get_noise_2dv(axis) * 0.45, 0.48, 0.98)
			outline.append(center + (axis * Vector2(1.0, lerpf(0.72, 1.0, flatten)) * radius * reach).rotated(rotation))
		patch_polygon = PackedVector2Array(outline)
	field["outline"] = outline
	var lobes: Array = field.get("belt_lobes", [])
	if not lobes.is_empty():
		outline.assign(Array(_belt_outline(lobes)))
		field["outline"] = outline
	var chunks: Array = []
	var special: bool = bool(field.get("antimatter", false))
	var count: int = 4 * clampi(roundi(7.0 + radius / 100.0), 9, 28)
	var orbital: bool = field.has("orbit_center")
	if not special:
		count = rng.randi_range(ORBIT_ROCK_MIN, ORBIT_ROCK_MAX) if orbital else (rng.randi_range(RANDOM_FIELD_ROCK_MIN, RANDOM_FIELD_ROCK_MAX) if patch else rng.randi_range(32, 44))
	var profile: float = rng.randf()
	# Seeded variety: some pure-metal fields, and other fields containing
	# between 10% and 35% crystals by initial tonnage (not just rock count).
	# Antimatter keeps its separate inventory and concentration.
	var crystal_share: float = 0.0 if profile < 0.15 or special else rng.randf_range(0.10, MAX_CRYSTAL_SHARE)
	if orbital:
		crystal_share = 0.0
	var crystal_count: int = ceili(count * crystal_share)
	var metal_count: int = count - crystal_count
	var slots: Array[int] = []
	for i in range(count):
		slots.append(i)
	for i in range(count - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var swap: int = slots[i]
		slots[i] = slots[j]
		slots[j] = swap
	if metal_count == count:
		field["Crystals"] = 0.0
	var totals: Dictionary = {"Metals": 0.0, "Crystals": 0.0}
	for i in range(count):
		var angle: float = rng.randf_range(0.0, TAU)
		var distance: float = sqrt(rng.randf()) * (0.52 if special else 0.59 * ASTEROID_CLUSTER_SCALE)
		var offset: Vector2 = (Vector2.from_angle(angle) * Vector2(1.0, flatten) * radius * distance).rotated(rotation)
		var rock_radius: float = radius
		if patch:
			# Bounded rejection sampling: Perlin density creates knots,
			# streams and sparse pockets, while the outline clips the patch.
			var fallback: Vector2 = Vector2.ZERO
			for attempt in range(40):
				var trial: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU)) * sqrt(rng.randf()) * radius
				if not Geometry2D.is_point_in_polygon(center + trial, patch_polygon):
					continue
				fallback = trial
				var density: float = clampf(0.5 + patch_noise.get_noise_2dv(trial / radius * 2.8 + Vector2(13.0, 7.0)) * 1.6, 0.04, 1.0)
				if rng.randf() < density * density:
					break
			offset = fallback
			# Keep individual rock scale comparable to the former fields.
			rock_radius = radius / sqrt(RANDOM_FIELD_AREA_MULTIPLIER)
		elif orbital:
			# Stratify angle with jitter, and scatter across a thick annulus.
			var theta: float = rotation + TAU * (float(i) + rng.randf_range(-0.36, 0.36)) / float(count)
			var orbit_radius: float = float(field["orbit_radius"])
			offset = (field["orbit_center"] as Vector2) - center + Vector2.from_angle(theta) * orbit_radius * rng.randf_range(0.87, 1.13)
			rock_radius = maxf(orbit_radius, 1450.0)
		elif not lobes.is_empty():
			var lobe: Dictionary = lobes[i % lobes.size()]
			rock_radius = float(lobe["radius"])
			# Best of several seeded samples avoids rock piles while keeping
			# an organic distribution instead of an artificial grid.
			var best_clearance: float = -1.0
			for attempt in range(6):
				var trial: Vector2 = (lobe["position"] as Vector2) - center + Vector2.from_angle(rng.randf_range(0.0, TAU)) * sqrt(rng.randf()) * rock_radius * 0.89 * (1.0 if special else ASTEROID_CLUSTER_SCALE)
				var clearance: float = INF
				for existing in chunks:
					clearance = minf(clearance, (center + trial).distance_to(existing["position"]) - (float(existing["radius"]) if special else minf(float(existing["radius"]) * ASTEROID_RADIUS_SCALE, ASTEROID_MAX_RADIUS)))
				if clearance > best_clearance:
					best_clearance = clearance
					offset = trial
		var size_factor: float = rng.randf_range(0.0225, 0.0425) if special else lerpf(0.012, 0.065, pow(rng.randf(), 1.7))
		var slot: int = slots[i]
		var resource: String = "Metals" if slot < metal_count else "Crystals"
		var amount: float = rng.randf_range(90.0, 260.0) * float(field[resource]) * ASTEROID_INVENTORY_MULTIPLIER
		# Every fifth slot within each ore group is barren. Use the existing
		# shuffle so geometry and later RNG draws stay the same.
		if not special and (slot if slot < metal_count else slot - metal_count) % 5 == 4:
			resource = ""
			amount = 0.0
		else:
			totals[resource] += amount
		var shape: Array[float] = []
		for vertex in range(7 if special else rng.randi_range(5, 10)):
			shape.append(rng.randf_range(0.62, 1.0))
		chunks.append({"id": i, "position": center + offset, "resource": resource,
			"remaining": amount, "initial": amount, "radius": rock_radius * size_factor * (1.0 if special else 4.0),
			"rotation": rng.randf_range(0.0, TAU), "shape": shape})
	# Apply the visual/harvesting radius reduction after placement; the tighter
	# cluster sampling above does not change counts, RNG draws or resource quantities.
	if not special:
		for chunk in chunks:
			var original: float = float(chunk["radius"])
			# Vary the ceiling using an existing seeded angle, avoiding a pile
			# of identically sized max-radius rocks without consuming RNG.
			var cap: float = ASTEROID_MAX_RADIUS * lerpf(0.5, 1.0, float(chunk["rotation"]) / TAU)
			chunk["radius"] = minf(original * ASTEROID_RADIUS_SCALE, cap)
			if orbital:
				chunk["orbit_offset"] = (chunk["position"] as Vector2) - (field["orbit_center"] as Vector2)
	# Preserve the generated total while normalizing individual ore amounts.
	# Otherwise random rock sizes and concentration can exceed the cap.
	if crystal_count > 0:
		var total: float = float(totals["Metals"]) + float(totals["Crystals"])
		for chunk in chunks:
			var ore: String = chunk["resource"]
			if ore.is_empty():
				continue
			var share: float = crystal_share if ore == "Crystals" else 1.0 - crystal_share
			var amount: float = float(chunk["initial"]) * total * share / float(totals[ore])
			chunk["initial"] = amount
			chunk["remaining"] = amount
	# Keep placement/strategic pool radius independent of rock geometry.
	var rock_extent: float = radius
	if orbital:
		rock_extent = maxf(rock_extent, center.distance_to(field["orbit_center"]) + float(field["orbit_radius"]) * 1.16 + ASTEROID_MAX_RADIUS)
	for chunk in chunks:
		rock_extent = maxf(rock_extent, center.distance_to(chunk["position"]) + float(chunk["radius"]))
	field["rock_extent"] = rock_extent
	field["chunks"] = chunks

static func blocked(a: Vector2, b: Vector2, fields: Array) -> bool:
	for field in fields:
		if not bool(field.get("antimatter", false)):
			continue
		var center: Vector2 = field["position"]
		if field.has("belt_lobes"):
			for lobe in field["belt_lobes"]:
				var lobe_center: Vector2 = lobe["position"]
				if Geometry2D.get_closest_point_to_segment(lobe_center, a, b).distance_to(lobe_center) <= float(lobe["radius"]):
					return true
		elif Geometry2D.get_closest_point_to_segment(center, a, b).distance_to(center) <= float(field["radius"]):
			return true
	return false

static func _new_junctions(pair: Array, degrees: Array[int]) -> int:
	return int(degrees[pair[0]] == 2) + int(degrees[pair[1]] == 2)

static func _edge_allowed(pair: Array, degrees: Array[int], budget: int) -> bool:
	return degrees[pair[0]] < MAX_CONNECTIONS and degrees[pair[1]] < MAX_CONNECTIONS and _new_junctions(pair, degrees) <= budget

static func _edge_score(points: Array[Vector2], pair: Array, _degrees: Array[int]) -> float:
	return points[pair[0]].distance_to(points[pair[1]])

static func _add_edge(edges: Array, degrees: Array[int], pair: Array) -> void:
	edges.append(pair)
	degrees[pair[0]] += 1
	degrees[pair[1]] += 1

# Complete nearby lattice loops wherever spare ports permit. Keep at least
# one port in each cluster and avoid spending a home's final port on an
# optional bridge, so ordinary and protected deposits still have access.
static func _add_lattice_bridges(points: Array[Vector2], centers: Array[Vector2], groups: Array, spacing: float, connected: Dictionary, edges: Array, degrees: Array[int], homes: int) -> void:
	var candidates: Array[Vector2i] = []
	var spare: Array[int] = []
	for group in groups:
		var ports: int = 0
		for node in group:
			ports += MAX_CONNECTIONS - degrees[node]
		spare.append(ports)
	for a in range(groups.size()):
		for b in range(a + 1, groups.size()):
			var key := Vector2i(a, b)
			if not connected.has(key) and centers[a].distance_to(centers[b]) <= spacing * 1.05:
				candidates.append(key)
	while not candidates.is_empty():
		var best_index: int = -1
		var best_pair: Array = []
		var best_distance: float = INF
		for index in range(candidates.size()):
			var key: Vector2i = candidates[index]
			if spare[key.x] <= 1 or spare[key.y] <= 1:
				continue
			for a in groups[key.x]:
				if degrees[a] >= MAX_CONNECTIONS - int(a < homes):
					continue
				for b in groups[key.y]:
					if degrees[b] >= MAX_CONNECTIONS - int(b < homes):
						continue
					var distance: float = points[a].distance_squared_to(points[b])
					if distance < best_distance:
						best_distance = distance
						best_index = index
						best_pair = [mini(a, b), maxi(a, b)]
		if best_index < 0:
			break
		var chosen: Vector2i = candidates.pop_at(best_index)
		_add_edge(edges, degrees, best_pair)
		spare[chosen.x] -= 1
		spare[chosen.y] -= 1

# Preserve the required ring and spoke connections, but grant the shortest
# eligible bridge first instead of preferring nodes with fewer than two lanes.
# Every cluster has enough spare ports for its required bridges. Revisit the
# chosen endpoints once all bridges exist to remove avoidable long links.
static func _connect_radial_bridges(points: Array[Vector2], groups: Array, bridges: Array, edges: Array, degrees: Array[int]) -> void:
	var pending: Array = bridges.duplicate()
	var chosen: Array = []
	while not pending.is_empty():
		var best: float = INF
		var best_index: int = -1
		var best_pair: Array = []
		for index in range(pending.size()):
			var bridge: Array = pending[index]
			var pair: Array = _closest_pair(points, groups[bridge[0]], groups[bridge[1]], [], degrees, points.size())
			if pair.is_empty():
				continue
			var distance: float = _edge_score(points, pair, degrees)
			if distance < best:
				best = distance
				best_index = index
				best_pair = pair
		chosen.append({"bridge": pending.pop_at(best_index), "edge": edges.size()})
		_add_edge(edges, degrees, best_pair)
	var improved: bool = true
	while improved:
		improved = false
		for entry in chosen:
			var index: int = entry["edge"]
			var bridge: Array = entry["bridge"]
			var old: Array = edges[index]
			degrees[old[0]] -= 1
			degrees[old[1]] -= 1
			var pair: Array = _closest_pair(points, groups[bridge[0]], groups[bridge[1]], [], degrees, points.size())
			if _edge_score(points, pair, degrees) < _edge_score(points, old, degrees) - 0.001:
				edges[index] = pair
				improved = true
			var current: Array = edges[index]
			degrees[current[0]] += 1
			degrees[current[1]] += 1

static func _closest_pair(points: Array[Vector2], a: Array, b: Array, excluded: Array, degrees: Array[int], budget: int) -> Array:
	var best: float = INF
	var pair: Array = []
	for i in a:
		for j in b:
			if i == j or excluded.has(j):
				continue
			var candidate: Array = [mini(i, j), maxi(i, j)]
			if not _edge_allowed(candidate, degrees, budget):
				continue
			var score: float = _edge_score(points, candidate, degrees)
			if score < best:
				best = score
				pair = candidate
	return pair

static func linked(map_data: Dictionary, a: int, b: int) -> bool:
	return (map_data.get("edges", []) as Array).has([mini(a, b), maxi(a, b)])

static func path(map_data: Dictionary, planet_teams: Array[int], team: int, start: int, goal: int) -> Array[int]:
	var count: int = (map_data.get("points", []) as Array).size()
	if start < 0 or goal < 0 or start >= count or goal >= count:
		return []
	if planet_teams[start] != team or planet_teams[goal] != team:
		return []
	var points: Array = map_data["points"]
	var distances: Dictionary = {start: 0.0}
	var previous: Dictionary = {}
	var open: Array[int] = [start]
	var visited: Dictionary = {}
	while not open.is_empty():
		var current: int = open[0]
		for i in open:
			if float(distances[i]) < float(distances[current]):
				current = i
		open.erase(current)
		if current == goal:
			var result: Array[int] = [goal]
			while current != start:
				current = int(previous[current])
				result.push_front(current)
			return result
		visited[current] = true
		for i in range(count):
			if visited.has(i) or planet_teams[i] != team or not linked(map_data, current, i):
				continue
			var distance: float = float(distances[current]) + (points[current] as Vector2).distance_to(points[i])
			if distance < float(distances.get(i, INF)):
				distances[i] = distance
				previous[i] = current
				if not open.has(i):
					open.append(i)
	return []

static func route_length(map_data: Dictionary, route: Array[int]) -> float:
	if route.is_empty():
		return INF
	var points: Array = map_data["points"]
	var length: float = 0.0
	for i in range(1, route.size()):
		length += (points[route[i - 1]] as Vector2).distance_to(points[route[i]])
	return length
