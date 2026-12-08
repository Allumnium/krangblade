extends SceneTree
const ECON = preload("res://scripts/economy_rules.gd")
const MAP = preload("res://scripts/planet_map.gd")
const FOG = preload("res://scripts/fog_of_war.gd")
const CELESTIAL = preload("res://scripts/celestial_view.gd")

func _initialize() -> void:
	call_deferred("_run")

func _run() -> void:
	_test_research_facility_prerequisite()
	_test_match_end_reveal()
	_test_explored_map()
	_test_asteroid_memory()
	_test_field_culling()
	_test_static_structure_vision()
	_test_coarse_mask_deltas()
	_test_disk_span_parity()
	_test_row_algebra()
	_test_asteroid_tiles()
	var state: Dictionary = ECON.create(MAP.generate(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.initialize_diplomacy(state)
	var cache: Dictionary = {}
	var fog = FOG.new()
	var size: Vector2 = state["map"]["size"]
	state["fog_of_war"] = false
	var point: Vector2 = state["map"]["points"][0]
	state["ships"] = [{"id": 1, "kind": "fighter", "owner": 1, "position": point + Vector2(3500, 0)}]
	for tick in range(18):
		match tick:
			1: state["ships"][0]["position"] += Vector2(90, 0)
			2: state["ships"][0]["kind"] = "scout"
			3: state["planets"][0]["buildings"]["test"] = 4
			4: state["planets"][0]["yards"].clear()
			5: state["planets"][0]["pds"].clear()
			6:
				assert(ECON.diplomacy_offer_alliance(state, 1, 2))
				assert(ECON.diplomacy_offer_alliance(state, 2, 1))
			7: assert(ECON.diplomacy_set_permission(state, 2, 1, "vision", false))
			8: state["planets"][0]["station"].clear()
			9: state["planets"][0]["owner"] = 2
			10: state["ships"].clear()
			11: state["planets"][0]["owner"] = 1
			12: state["planets"][0]["station"] = {"hp": 1000.0, "orbit_phase": 1.0}
			13: state["planets"][0]["station"]["orbit_phase"] = 2.0
			14: state["map"]["points"][0] += Vector2(80, 160)
			15: state["planets"][0]["pds"][0] = {"hp": 100.0}
			16: state["planets"][0]["buildings"].clear()
		state["elapsed"] = float(tick) * 11.0
		var expected: Dictionary = ECON.team_vision(state, 1)
		var actual: Dictionary = ECON.team_vision(state, 1, cache)
		assert(actual == expected, "Coverage differs at transition %d" % tick)
		actual.clear()
		assert(ECON.team_vision(state, 1, cache) == expected, "Published coverage aliases retained cache")
		fog.update(state, 1, tick, size)
		assert(_expand_rows(fog._live) == expected)
		assert(ECON.team_sensor_contacts(state, 1, fog._live, true) == ECON.team_sensor_contacts(state, 1, expected))
		for index in range(state["map"].get("fields", []).size()):
			var view: Dictionary = fog.rock_view(index)
			for rock in view.get("live", []):
				assert(fog.is_visible(rock["position"], size) and bool(rock.get("surveyed", false)))
			for rock in view.get("hidden", []):
				assert(not fog.is_visible(rock["position"], size) and bool(rock.get("surveyed", false)))
		_assert_mask_parity(fog, expected)
		# Identical coverage at a new publication must still observe current visible data.
		var visible_index: int = -1
		for i in range(state["planets"].size()):
			if fog.is_visible(state["map"]["points"][i], size):
				visible_index = i
				break
		if visible_index >= 0:
			state["planets"][visible_index]["stock"]["Metals"] += 1.0
			fog.update(state, 1, tick + 100, size)
			assert(fog._systems[visible_index]["stock"]["Metals"] == state["planets"][visible_index]["stock"]["Metals"])
			assert(fog.observed_time(visible_index) == state["elapsed"])
	fog.update({}, 1, 999, Vector2.ZERO)
	assert(fog._live.is_empty() and fog._ship_vision_cache.is_empty() and fog.texture == null)
	print("PASS: exact static and orbital vision cache, detached masks, diplomacy, ownership, geometry, fog pixels and live observation")
	quit()


func _test_asteroid_tiles() -> void:
	var atlas_tiles: Dictionary = {}
	for resource in ["", "Metals", "Crystals"]:
		var variants: Dictionary = {}
		for id in range(64):
			var tile: int = CELESTIAL.asteroid_tile(id, resource)
			assert(tile >= 0 and tile < 64)
			variants[tile] = true
		assert(variants.size() in [21, 22])
		for tile in variants:
			assert(not atlas_tiles.has(tile), "Asteroid variants overlap between resource types")
			atlas_tiles[tile] = true
	assert(atlas_tiles.size() == 64)


func _rows_from_cells(cells: Dictionary) -> Dictionary:
	var rows: Dictionary = {}
	for cell: Vector2i in cells:
		if not rows.has(cell.y):
			rows[cell.y] = []
		rows[cell.y].append(Vector2i(cell.x, cell.x))
	return ECON.vision_rows_union({}, rows)

func _expand_rows(rows: Dictionary) -> Dictionary:
	var cells: Dictionary = {}
	for y in rows:
		for span: Vector2i in rows[y]:
			for x in range(span.x, span.y + 1):
				cells[Vector2i(x, y)] = true
	return cells

func _test_row_algebra() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 827
	for trial in range(24):
		var first: Dictionary = {}
		var second: Dictionary = {}
		for i in range(250):
			var point := Vector2i(rng.randi_range(-20, 20), rng.randi_range(-8, 8))
			first[point] = true
			point = Vector2i(rng.randi_range(-20, 20), rng.randi_range(-8, 8))
			second[point] = true
		var expected_union: Dictionary = first.duplicate()
		expected_union.merge(second, true)
		var expected_diff: Dictionary = first.duplicate()
		for key in second:
			expected_diff.erase(key)
		var a: Dictionary = _rows_from_cells(first)
		var b: Dictionary = _rows_from_cells(second)
		assert(_expand_rows(ECON.vision_rows_union(a, b)) == expected_union)
		assert(_expand_rows(ECON.vision_rows_difference(a, b)) == expected_diff)
		assert(_expand_rows(a) == first and _expand_rows(b) == second)

# Independent original square-scan oracle, including off-center and negative coordinates.
func _test_disk_span_parity() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 827
	for index in range(32):
		var point := Vector2(rng.randf_range(-500.0, 90000.0), rng.randf_range(-500.0, 90000.0))
		if index % 4 == 0:
			point = Vector2(ECON.vision_cell(point)) * ECON.VISION_CELL
		var radius: float = float([0.0, 80.0, 120.0, 1000.0, 3400.0, 6800.0][index % 6])
		var center: Vector2i = ECON.vision_cell(point)
		var reach: int = ceili(radius / ECON.VISION_CELL)
		var expected: Dictionary = {}
		for y in range(center.y - reach, center.y + reach + 1):
			for x in range(center.x - reach, center.x + reach + 1):
				var cell := Vector2i(x, y)
				if ((Vector2(cell) + Vector2.ONE * 0.5) * ECON.VISION_CELL).distance_squared_to(point) <= radius * radius:
					expected[cell] = true
		var actual: Dictionary = {}
		ECON._stamp_vision(actual, point, radius)
		assert(actual == expected, "Disk span parity at case %d" % index)

# Independent coarse aggregation reference, including large radial maps.
func _assert_mask_parity(fog: RefCounted, expected: Dictionary) -> void:
	var image: Image = fog._mask_image
	var dimensions: Vector2i = image.get_size()
	var stride: int = fog._mask_stride
	var live_pixels: Dictionary = {}
	var explored_pixels: Dictionary = {}
	for cell in expected:
		var pixel := Vector2i(floori(float(cell.x) / float(stride)), floori(float(cell.y) / float(stride)))
		live_pixels[pixel] = true
	for cell in _expand_rows(fog._explored):
		var pixel := Vector2i(floori(float(cell.x) / float(stride)), floori(float(cell.y) / float(stride)))
		explored_pixels[pixel] = true
	for y in range(dimensions.y):
		for x in range(dimensions.x):
			var pixel := Vector2i(x, y)
			var expected_alpha: float = 0.0 if live_pixels.has(pixel) else (0.48 if fog.map_explored or explored_pixels.has(pixel) else 1.0)
			assert(absf(image.get_pixelv(pixel).a - expected_alpha) <= 1.0 / 255.0 + 0.00001, "Fog mask differs")

func _test_coarse_mask_deltas() -> void:
	var fog = FOG.new()
	var size := Vector2(200000, 200000)
	var a := Vector2i(12, 12)
	var b := Vector2i(13, 12)
	var c := Vector2i(15, 12)
	var prior: Dictionary = {}
	for cells in [[a, b], [b], [a], [c], [], [a, c]]:
		var next: Dictionary = {}
		for cell in cells:
			next[cell] = true
		fog._live = _rows_from_cells(next)
		fog._explored = ECON.vision_rows_union(fog._explored, fog._live)
		fog._update_mask(prior, size)
		assert(fog._mask_stride == 3)
		var dimensions: Vector2i = fog._mask_image.get_size()
		var expected_counts := PackedInt32Array()
		expected_counts.resize(dimensions.x * dimensions.y)
		for cell in next:
			var pixel: Vector2i = fog._mask_cell(cell)
			expected_counts[pixel.y * dimensions.x + pixel.x] += 1
		assert(fog._mask_live == expected_counts, "Coarse live counts differ")
		prior = fog._live
	_assert_mask_parity(fog, _expand_rows(prior))
	# Geometry/stride change must rebuild rather than reusing old counts.
	fog._update_mask(prior, Vector2(2000, 2000))
	assert(fog._mask_stride == 1)
	_assert_mask_parity(fog, _expand_rows(prior))

# Exact coverage parity when moving hulls overlap static wall sensors,
# including source ownership, position and removal changes.
func _test_static_structure_vision() -> void:
	var state: Dictionary = ECON.create(MAP.generate(827, 2, "Radial"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.initialize_diplomacy(state)
	var center: Vector2 = state["map"]["points"][0]
	var wall: Dictionary = {"id": 100, "kind": "wall_segment", "owner": 1, "position": center + Vector2(8000, 0)}
	var mobile: Dictionary = {"id": 101, "kind": "fighter", "owner": 1, "position": wall["position"]}
	state["ships"] = [wall, mobile]
	var row_cache: Dictionary = {}
	assert(_expand_rows(ECON.team_vision_rows(state, 1, row_cache)) == ECON.team_vision(state, 1))
	var cache: Dictionary = {}
	var expected: Dictionary = ECON.team_vision(state, 1)
	assert(ECON.team_vision(state, 1, cache) == expected)
	var fixed: Dictionary = cache["fixed_cells"]
	mobile["position"] += Vector2(400, 160)
	assert(ECON.team_vision(state, 1, cache) == ECON.team_vision(state, 1))
	assert(is_same(fixed, cache["fixed_cells"]), "Mobile movement rebuilt wall vision")
	wall["position"] += Vector2(400, 0)
	assert(ECON.team_vision(state, 1, cache) == ECON.team_vision(state, 1))
	assert(not is_same(fixed, cache["fixed_cells"]), "Wall relocation failed to invalidate vision")
	wall["owner"] = 2
	assert(ECON.team_vision(state, 1, cache) == ECON.team_vision(state, 1))
	assert(cache["static_sources"].is_empty())
	wall["owner"] = 1
	assert(ECON.team_vision(state, 1, cache) == ECON.team_vision(state, 1))
	state["ships"].remove_at(0)
	assert(ECON.team_vision(state, 1, cache) == ECON.team_vision(state, 1))
	assert(cache["static_sources"].is_empty())

# Compare bounded-field fast path against the unbounded original scan,
# including hidden depletion, remembered orbit positions and reveal.
func _test_field_culling() -> void:
	var fast = FOG.new()
	var reference = FOG.new()
	var size := Vector2(20000, 20000)
	var center := Vector2(6000, 6000)
	var rock: Dictionary = {"id": 1, "position": center + Vector2(900, 0), "remaining": 10.0, "initial": 10.0, "radius": 8.0}
	var field: Dictionary = {"position": center, "radius": 500.0, "rock_extent": 1100.0, "chunks": [rock]}
	fast._initial_map = {"fields": [field]}
	reference._initial_map = fast._initial_map
	fast._seed_rock_memory()
	reference._seed_rock_memory()
	var state: Dictionary = {"map": {"fields": [field]}}
	for step in range(8):
		match step:
			2: rock["remaining"] = 4.0
			3: rock["position"] = center + Vector2(-900, 0)
			5: field["chunks"].clear()
			7:
				fast.observing = true
				reference.observing = true
		var cells: Dictionary = {}
		if step in [0, 4, 6]:
			cells[ECON.vision_cell(rock["position"])] = true
		elif step == 3:
			cells[ECON.vision_cell(center + Vector2(900, 0))] = true
		fast._live = _rows_from_cells(cells)
		reference._live = fast._live
		fast._observe_rocks(state, size)
		var extent: float = field["rock_extent"]
		field.erase("rock_extent")
		reference._observe_rocks(state, size)
		field["rock_extent"] = extent
		assert(fast.rock_view(0) == reference.rock_view(0), "Field view differs at %d" % step)
		assert(fast.rock_at(0, 1) == reference.rock_at(0, 1), "Rock memory differs at %d" % step)

# Unexplored terrain is not published; live observation is remembered without
# exposing unseen depletion. Revisiting removes a depleted rock.
func _test_asteroid_memory() -> void:
	var fog = FOG.new()
	var size := Vector2(10000, 10000)
	var point := Vector2(1000, 1000)
	var distant := Vector2(9000, 9000)
	var chunk: Dictionary = {"id": 1, "position": point, "remaining": 10.0, "initial": 10.0, "radius": 8.0, "resource": "Metals", "rotation": 0.0}
	var unseen: Dictionary = chunk.duplicate()
	unseen["id"] = 2
	unseen["position"] = distant
	var fields: Array = [{"position": point, "radius": 10000.0, "chunks": [chunk, unseen]}]
	fog._initial_map = {"fields": fields}
	fog._seed_rock_memory()
	var state: Dictionary = {"map": {"fields": fields}}
	fog._observe_rocks(state, size)
	assert(fog.rock_view(0)["live"].is_empty() and fog.rock_view(0)["hidden"].is_empty())
	assert(fog.rock_at(0, 2).is_empty())
	fog._live = _rows_from_cells({ECON.vision_cell(point): true})
	fog._observe_rocks(state, size)
	assert(fog.rock_view(0)["live"].size() == 1 and fog.rock_view(0)["hidden"].is_empty())
	fog._live.clear()
	chunk["remaining"] = 4.0
	fog._observe_rocks(state, size)
	assert(fog.rock_view(0)["live"].is_empty() and fog.rock_view(0)["hidden"].size() == 1)
	assert(float(fog.rock_at(0, 1)["remaining"]) == 10.0 and fog.rock_at(0, 2).is_empty())
	fields[0]["chunks"].remove_at(0)
	fog._observe_rocks(state, size)
	assert(fog.rock_view(0)["hidden"].size() == 1)
	fog._live = _rows_from_cells({ECON.vision_cell(point): true})
	fog._observe_rocks(state, size)
	assert(fog.rock_view(0)["hidden"].is_empty() and fog.rock_at(0, 1).is_empty())


func _test_explored_map() -> void:
	var players := {1: {"team": 1}, 2: {"team": 2}}
	var map_data := MAP.generate(827, 2, "Hub", MAP.DEFAULT_PIRATES, {}, "Conquest")
	var state := ECON.create(map_data, players, [1, 2], false)
	state["fog_of_war"] = true
	var size: Vector2 = map_data["size"]
	var remote: int = int(map_data["regions"][1]["home"])
	var point: Vector2 = map_data["points"][remote]
	var fog = FOG.new()
	fog.update(state, 1, 1, size)
	assert(fog.is_explored(point, size) and not fog.is_visible(point, size) and not fog.observing)
	assert(fog.terrain_known(state, 1, "planets", remote) and not fog.discovered(state, 1, "planets", remote))
	assert(int(fog.system_view(state, remote, size)["owner"]) == 0)
	assert(not ECON.has_station(fog.station_observed_state(state, size)["planets"][remote]))
	var pixel: Vector2i = fog._mask_cell(ECON.vision_cell(point))
	assert(absf(fog._mask_image.get_pixelv(pixel).a - 0.48) <= 1.0 / 255.0)
	map_data["settings"]["map_knowledge"] = MAP.MAP_UNEXPLORED
	assert(fog.update(state, 1, 1, size))
	assert(not fog.is_explored(point, size) and not fog.terrain_known(state, 1, "planets", remote))
	assert(fog._mask_image.get_pixelv(pixel).a == 1.0)
	assert(not MAP.starts_explored(MAP.campaign_expedition(827)) and not MAP.starts_explored(MAP.campaign_narrows(827)))
	assert(not MAP.starts_explored(MAP.tutorial_opening(827)))
	print("PASS: default explored terrain, hidden enemy infrastructure, and opt-in unexplored fog")

func _test_match_end_reveal() -> void:
	var state: Dictionary = ECON.create(MAP.generate(827, 2, "Grid"), {1: {"team": 1}, 2: {"team": 2}}, [1, 2], false)
	ECON.initialize_diplomacy(state)
	state["fog_of_war"] = true
	state["match_result"] = {}
	var size: Vector2 = state["map"]["size"]
	var views: Array = [FOG.new(), FOG.new()]
	for player in [1, 2]:
		var fog = views[player - 1]
		fog.update(state, player, 1, size)
		assert(not fog.observing and fog.texture != null)
	state["match_result"] = {"winner": 1, "team": 1}
	for player in [1, 2]:
		var fog = views[player - 1]
		assert(fog.update(state, player, 1, size), "Result must invalidate unchanged motion revision")
		assert(fog.observing and fog.texture == null and not fog.revealed)
		for index in range(state["planets"].size()):
			assert(fog.discovered(state, player, "planets", index))
			assert(fog.is_visible(state["map"]["points"][index], size))
			assert(fog.system_view(state, index, size) == state["planets"][index])
		for index in range(state["map"].get("fields", []).size()):
			assert(fog.discovered(state, player, "fields", index))
			assert(fog.field_view(state, index, size) == state["map"]["fields"][index])
		assert(not fog.discovered(state, player, "planets", -1))
		assert(not fog.discovered(state, player, "planets", state["planets"].size()))
		fog.update({}, player, 2, Vector2.ZERO)
		assert(not fog.observing and not fog.revealed)
	state["match_result"] = {}
	for player in [1, 2]:
		var fog = views[player - 1]
		fog.update(state, player, 3, size)
		assert(not fog.observing and fog.texture != null)


func _test_research_facility_prerequisite() -> void:
	var system := {"owner": 1, "station": {"hp": 1000.0}, "attachments": []}
	var state := {"planets": [system], "eliminated": []}
	assert(not ECON.has_research_facility(state, 1))
	assert(not ECON.supports_autocast({"kind": "science_ship"}, "research"))
	assert(ECON.supports_autocast({"kind": "science_ship"}, "scan"))
	var module := {"kind": "laboratory", "completed": false, "hp": 100.0}
	system["attachments"].append(module)
	assert(not ECON.has_research_facility(state, 1))
	module["completed"] = true
	assert(ECON.has_research_facility(state, 1))
	assert(not ECON.has_research_facility(state, 2))
	module["hp"] = 0.0
	assert(not ECON.has_research_facility(state, 1))
