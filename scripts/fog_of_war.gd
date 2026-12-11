extends RefCounted
## Per-client live and explored fog cells with a shared map/minimap mask.
## This is presentation state, not authority or network visibility enforcement.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const MAP = preload("res://scripts/planet_map.gd")

var _live: Dictionary = {} # Exact, sorted disjoint x intervals keyed by cell y.
var _sensor_contacts: Dictionary = {}
var observing: bool = false
var revealed: bool = false
var map_explored: bool = false
var _mask_stride: int = 1
var _mask_live := PackedInt32Array() # Dense coarse pixel counts; exact vision remains unchanged.
var _ship_vision_cache: Dictionary = {}
var _explored: Dictionary = {}
var texture: ImageTexture
var _mask_image: Image
var _origin := Vector2.ZERO
var extent := Vector2.ZERO
var _revision: Array = []
var _map_identity: Array = []
var _systems: Dictionary = {}
var _stations: Dictionary = {}
var _fields: Dictionary = {}
var _rock_memory: Array = []
var _rock_views: Array = []
var _initial_map: Dictionary = {}
var _observed_at: Dictionary = {}
var profile: Dictionary = {}

func update(state: Dictionary, player: int, motion_revision: Variant, map_size: Vector2) -> bool:
	if state.is_empty():
		observing = false
		revealed = false
		map_explored = false
		_mask_live.clear()
		_live.clear()
		_sensor_contacts.clear()
		_ship_vision_cache.clear()
		_explored.clear()
		_systems.clear()
		_stations.clear()
		_fields.clear()
		_rock_memory.clear()
		_rock_views.clear()
		_initial_map = {}
		_observed_at.clear()
		_revision.clear()
		_map_identity.clear()
		texture = null
		_mask_image = null
		return false
	var next_explored: bool = MAP.starts_explored(state["map"])
	var identity: Array = [player, state["map"].get("seed", 0), map_size, state["map"]["points"]]
	# A tutorial expansion keeps the existing star and field coordinates;
	# resize the mask but do not discard previously observed sites or rocks.
	if identity != _map_identity and state["map"].has("tutorial_active_systems") and _map_identity.size() == 4 and _map_identity[0] == identity[0] and _map_identity[1] == identity[1] and _map_identity[3] == identity[3]:
		_map_identity = identity
		_mask_image = null
		_revision.clear()
	if identity != _map_identity or next_explored != map_explored:
		map_explored = next_explored
		_map_identity = identity
		_mask_image = null
		_live.clear()
		_sensor_contacts.clear()
		_ship_vision_cache.clear()
		_explored.clear()
		_systems.clear()
		_stations.clear()
		_fields.clear()
		_rock_memory.clear()
		_rock_views.clear()
		_initial_map = {}
		_observed_at.clear()
		_revision.clear()
		_initial_map = state["map"]
		if _initial_map.has("layout") and not _initial_map.has("tutorial_active_systems"):
			_initial_map = MAP.generate(int(_initial_map["seed"]), int(_initial_map.get("player_count", state.get("starting_empires", []).size())), str(_initial_map["layout"]), str(_initial_map.get("pirates", MAP.DEFAULT_PIRATES)), _initial_map.get("settings", {}), str(_initial_map.get("mode", "Crown of the Sun")), str(_initial_map.get("regional_preset", "")), bool(_initial_map.get("sparse_skirmish", false)))
		_seed_rock_memory()
		_seed_starting_memory(state, player)
	var team: int = ECONOMY._combat_group(state, player)
	var next_observing: bool = revealed or not state.get("match_result", {}).is_empty() or state.get("eliminated", []).has(player)
	var revision: Array = [state.get("elapsed"), motion_revision, team, state["ships"].size(), state.get("diplomacy_revision", 0), next_observing, state["map"].get("tutorial_active_systems", 0)]
	if revision == _revision:
		return false
	_revision = revision
	profile.clear()
	if next_observing:
		observing = true
		_sensor_contacts.clear()
		texture = null
		_mask_image = null
		var reveal_started: int = Time.get_ticks_usec()
		_observe_rocks(state, map_size)
		profile["rocks"] = float(Time.get_ticks_usec() - reveal_started) / 1000.0
		return true
	if observing:
		_mask_image = null
	observing = false
	var started: int = Time.get_ticks_usec()
	var prior_live: Dictionary = _live
	_live = ECONOMY.team_vision_rows(state, team, _ship_vision_cache)
	profile["vision"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	_sensor_contacts = ECONOMY.team_sensor_contacts(state, team, _live, true)
	profile["sensors"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	var coverage_changed: bool = _live != prior_live
	if coverage_changed and not map_explored:
		_explored = ECONOMY.vision_rows_union(_explored, _live)
	_observe_sites(state, player, map_size)
	profile["sites"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	_observe_rocks(state, map_size)
	profile["rocks"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	if coverage_changed or _mask_image == null:
		_update_mask(prior_live, map_size)
	profile["mask"] = float(Time.get_ticks_usec() - started) / 1000.0
	return true

# The explored set only grows until map identity changes. A cell leaving
# live vision becomes explored, and a newly live cell becomes transparent.
# Keep the exact original colors and bounds; do not upload unchanged masks.
func mask_world_cell() -> float:
	return ECONOMY.VISION_CELL * float(_mask_stride)

func _mask_cell(cell: Vector2i) -> Vector2i:
	return Vector2i(floori(float(cell.x) / float(_mask_stride)), floori(float(cell.y) / float(_mask_stride)))

func discovered(state: Dictionary, player: int, kind: String, index: int) -> bool:
	if kind == "planets" and index >= int(state.get("map", {}).get("tutorial_active_systems", 2147483647)):
		return false
	if revealed or not state.get("match_result", {}).is_empty():
		return index >= 0 and ((kind == "planets" and index < state.get("planets", []).size()) or (kind == "fields" and index < state.get("map", {}).get("fields", []).size()) or (kind == "gates" and index < state.get("map", {}).get("gates", []).size()))
	if kind == "gates" and state.get("regional_public_gates", {}).has(index):
		return true
	if kind == "gates" and ECONOMY.CAMPAIGN_MISSION.hides_alternate_gate(state, index):
		return false
	return ECONOMY.discovered(state, player, kind, index)

func terrain_known(state: Dictionary, player: int, kind: String, index: int) -> bool:
	return (map_explored and kind in ["planets", "fields"]) or discovered(state, player, kind, index)

func _update_mask(prior_live: Dictionary, map_size: Vector2) -> void:
	# Bound presentation texture uploads independently of exact gameplay sight.
	# A coarse texel is transparent when any of its exact vision cells is live.
	# Entity visibility and picking still use the original 80-unit cells.
	var stride: int = maxi(1, ceili(maxf(map_size.x, map_size.y) / (ECONOMY.VISION_CELL * 1023.0)))
	var stride_changed: bool = stride != _mask_stride
	_mask_stride = stride
	var dimensions := Vector2i(floori(map_size.x / mask_world_cell()) + 1, floori(map_size.y / mask_world_cell()) + 1)
	var explored_color := Color(0.015, 0.025, 0.04, 0.48)
	var live_color := Color(0.0, 0.0, 0.0, 0.0)
	var rebuild: bool = stride_changed or _mask_image == null or _mask_image.get_size() != dimensions
	var changed: bool = rebuild
	if rebuild:
		_mask_live.resize(dimensions.x * dimensions.y)
		_mask_live.fill(0)
		_mask_image = Image.create(dimensions.x, dimensions.y, false, Image.FORMAT_RGBA8)
		_mask_image.fill(explored_color if map_explored else Color(0.015, 0.025, 0.04, 1.0))
		for y in _explored:
			var py: int = floori(float(y) / float(_mask_stride))
			if py < 0 or py >= dimensions.y:
				continue
			for span: Vector2i in _explored[y]:
				var first: int = maxi(0, floori(float(span.x) / float(_mask_stride)))
				var last: int = mini(dimensions.x - 1, floori(float(span.y) / float(_mask_stride)))
				if first <= last:
					_mask_image.fill_rect(Rect2i(first, py, last - first + 1, 1), explored_color)
		var initial_counts: Dictionary = {}
		_accumulate_mask_spans(initial_counts, _live, 1, dimensions)
		for pixel in initial_counts:
			_mask_live[pixel.y * dimensions.x + pixel.x] = int(initial_counts[pixel])
			_mask_image.set_pixelv(pixel, live_color)
	else:
		# Only convert changed exact cells into coarse coordinates. Accumulate
		# net deltas first, so moves inside a single texel never flicker or
		# trigger a full texture upload.
		var deltas: Dictionary = {}
		_accumulate_mask_spans(deltas, ECONOMY.vision_rows_difference(prior_live, _live), -1, dimensions)
		_accumulate_mask_spans(deltas, ECONOMY.vision_rows_difference(_live, prior_live), 1, dimensions)
		for pixel in deltas:
			var offset: int = pixel.y * dimensions.x + pixel.x
			var old_count: int = _mask_live[offset]
			var next_count: int = old_count + int(deltas[pixel])
			if next_count <= 0:
				_mask_live[offset] = 0
				if old_count > 0:
					_mask_image.set_pixelv(pixel, explored_color)
					changed = true
			else:
				_mask_live[offset] = next_count
				if old_count == 0:
					_mask_image.set_pixelv(pixel, live_color)
					changed = true
	if texture == null or texture.get_size() != Vector2(dimensions):
		texture = ImageTexture.create_from_image(_mask_image)
	elif changed:
		texture.update(_mask_image)
	_origin = Vector2.ZERO
	extent = Vector2(dimensions) * mask_world_cell()

# Convert only changed row intervals into net coarse-pixel counts.
func _accumulate_mask_spans(deltas: Dictionary, rows: Dictionary, sign_value: int, dimensions: Vector2i) -> void:
	for y in rows:
		var py: int = floori(float(y) / float(_mask_stride))
		if py < 0 or py >= dimensions.y:
			continue
		for span: Vector2i in rows[y]:
			var first: int = maxi(0, floori(float(span.x) / float(_mask_stride)))
			var last: int = mini(dimensions.x - 1, floori(float(span.y) / float(_mask_stride)))
			for px in range(first, last + 1):
				var count: int = mini(span.y, (px + 1) * _mask_stride - 1) - maxi(span.x, px * _mask_stride) + 1
				var pixel := Vector2i(px, py)
				deltas[pixel] = int(deltas.get(pixel, 0)) + count * sign_value

# Reconstruct the opening survey once; late snapshots must not expose
# current enemy buildings, population or depleted ore outside live sight.
func _seed_starting_memory(state: Dictionary, player: int) -> void:
	var ordered: Array[int] = []
	ordered.assign(state.get("starting_empires", []))
	if ordered.is_empty():
		return
	var team: int = ECONOMY._combat_group(state, player)
	var regions: Array = []
	for region in state.get("starting_survey", []):
		if ECONOMY._shares_group_vision(state, team, ECONOMY._combat_group(state, int(region["owner"]))):
			regions.append(region)
	if not map_explored:
		_explored = ECONOMY.starting_vision_rows(regions)
	if regions.is_empty() and not map_explored:
		return
	var players: Dictionary = {}
	for owner in ordered:
		players[owner] = {"team": int(state["teams"].get(owner, owner))}
	var initial_map: Dictionary = _initial_map
	var initial: Dictionary = ECONOMY.create(initial_map, players, ordered, false)
	if map_explored:
		for index in range(initial["planets"].size()):
			var system: Dictionary = initial["planets"][index]
			_systems[index] = {"owner": 0, "home": false, "station": {}, "planetless": system["planetless"],
				"size_factor": system["size_factor"], "abundance": system["abundance"], "bonuses": system["bonuses"]}
			if system.has("map_habitable"):
				_systems[index]["map_habitable"] = system["map_habitable"]
		for index in range(initial_map.get("fields", []).size()):
			var field: Dictionary = initial_map["fields"][index]
			if bool(field.get("antimatter", false)):
				_fields[index] = field.duplicate(true)
			else:
				for rock in field.get("chunks", []):
					var known_rock: Dictionary = rock.duplicate()
					known_rock["surveyed"] = true
					_rock_memory[index][int(rock["id"])] = known_rock
	for region in regions:
		var center: Vector2 = region["center"]
		var squared: float = float(region["radius"]) ** 2
		for index in range(initial_map["points"].size()):
			if center.distance_squared_to(initial_map["points"][index]) <= squared:
				_systems[index] = (initial["planets"][index] as Dictionary).duplicate(true)
				_observed_at[index] = 0.0
		var fields: Array = initial_map.get("fields", [])
		for index in range(fields.size()):
			if center.distance_squared_to(fields[index]["position"]) <= squared:
				_fields[index] = (fields[index] as Dictionary).duplicate(true)
			if index < _rock_memory.size() and not bool(fields[index].get("antimatter", false)):
				for asteroid in fields[index].get("chunks", []):
					if center.distance_squared_to(asteroid["position"]) <= squared:
						var observed: Dictionary = asteroid.duplicate()
						observed["surveyed"] = true
						_rock_memory[index][int(asteroid["id"])] = observed

# Site memory is presentation-only and never written back to replicated state.
# Deep copies prevent in-place solo/host updates from changing remembered data.
func _observe_sites(state: Dictionary, player: int, map_size: Vector2) -> void:
	var points: Array = state["map"]["points"]
	for index in range(state["planets"].size()):
		if index < points.size() and terrain_known(state, player, "planets", index) and is_visible(points[index], map_size):
			_systems[index] = (state["planets"][index] as Dictionary).duplicate(true)
			_observed_at[index] = float(state["elapsed"])
		if station_visible(state, index, map_size):
			var observed: Dictionary = _systems[index] if _observed_at.get(index, -1.0) == float(state["elapsed"]) else (state["planets"][index] as Dictionary).duplicate(true)
			_stations[index] = {"system": observed, "time": float(state["elapsed"])}
		elif _stations.has(index):
			var memory: Dictionary = _stations[index]
			var last_point: Vector2 = ECONOMY.station_position(state, index, float(memory["time"]))
			if is_visible(last_point, map_size):
				_stations.erase(index)
	var fields: Array = state["map"].get("fields", [])
	for index in range(fields.size()):
		if bool(fields[index].get("antimatter", false)) and terrain_known(state, player, "fields", index) and is_visible(fields[index]["position"], map_size):
			_fields[index] = (fields[index] as Dictionary).duplicate(true)

# Only surveyed rocks enter memory. Starting survey seeds historical ore;
# other rocks enter on actual sight, never from unexplored geography.
func _seed_rock_memory() -> void:
	for field in _initial_map.get("fields", []):
		_rock_memory.append({})
		_rock_views.append({})

# Generated rock_extent conservatively encloses static rocks and every
# orbital position, including their last observed positions. Unknown/custom
# field geometry falls back to the exact per-rock scan.
func _field_may_be_visible(field: Dictionary) -> bool:
	if observing or not field.has("rock_extent") or not field.has("position"):
		return true
	var center: Vector2 = field["position"]
	var radius: float = float(field["rock_extent"])
	if not center.is_finite() or not is_finite(radius) or radius < 0.0:
		return true
	# One extra world cell protects against float rounding at cell boundaries.
	var margin: float = radius + ECONOMY.VISION_CELL
	var lo: Vector2i = ECONOMY.vision_cell(center - Vector2.ONE * margin)
	var hi: Vector2i = ECONOMY.vision_cell(center + Vector2.ONE * margin)
	for y in range(lo.y, hi.y + 1):
		if not _live.has(y):
			continue
		for span: Vector2i in _live[y]:
			if span.x > hi.x:
				break
			if span.y >= lo.x:
				return true
	return false

func _observe_rocks(state: Dictionary, map_size: Vector2) -> void:
	var fields: Array = state["map"].get("fields", [])
	while _rock_memory.size() < fields.size():
		_rock_memory.append({})
		_rock_views.append({})
	for index in range(mini(fields.size(), _rock_memory.size())):
		var field: Dictionary = fields[index]
		if bool(field.get("antimatter", false)):
			continue
		var memory: Dictionary = _rock_memory[index]
		if not _field_may_be_visible(field):
			# Preserve the same memory objects/order, but only rebuild the
			# hidden view when a previously visible field leaves sight.
			var previous_view: Dictionary = _rock_views[index]
			if previous_view.is_empty() or not previous_view.get("live", []).is_empty():
				_rock_views[index] = {"live": [], "hidden": memory.values()}
			continue
		var live_ids: Dictionary = {}
		for chunk in field.get("chunks", []):
			if is_visible(chunk["position"], map_size):
				var id: int = int(chunk["id"])
				var previous: Dictionary = memory.get(id, {})
				if not bool(previous.get("surveyed", false)) or previous.get("remaining", -1.0) != chunk["remaining"] or previous.get("position") != chunk["position"]:
					var observed: Dictionary = chunk.duplicate()
					observed["surveyed"] = true
					memory[id] = observed
				live_ids[id] = true
		var visible_rocks: Array = []
		var hidden_rocks: Array = []
		for id in memory.keys():
			var rock: Dictionary = memory[id]
			if live_ids.has(id):
				visible_rocks.append(rock)
			elif is_visible(rock["position"], map_size):
				memory.erase(id)
			else:
				hidden_rocks.append(rock)
		# Only last-observed rocks populate the minimap memory. The main view
		# consumes live only; no concatenated per-frame terrain list is needed.
		_rock_views[index] = {"live": visible_rocks, "hidden": hidden_rocks}

func rock_view(index: int) -> Dictionary:
	if index < 0 or index >= _rock_views.size():
		return {}
	return _rock_views[index]

func rock_at(index: int, id: int) -> Dictionary:
	if index < 0 or index >= _rock_memory.size():
		return {}
	return _rock_memory[index].get(id, {})

# Station observation is independent of star visibility/discovery.
func station_visible(state: Dictionary, index: int, map_size: Vector2) -> bool:
	return index >= 0 and index < state.get("planets", []).size() and ECONOMY.has_station(state["planets"][index]) and is_visible(ECONOMY.station_position(state, index, float(state["elapsed"])), map_size)

func station_observed_state(state: Dictionary, map_size: Vector2) -> Dictionary:
	var view: Dictionary = state.duplicate()
	var systems: Array = []
	for index in range(state["planets"].size()):
		if station_visible(state, index, map_size):
			systems.append(state["planets"][index])
		else:
			systems.append(_stations.get(index, {}).get("system", {"owner": 0, "station": {}, "yards": [], "queue": []}))
	view["planets"] = systems
	return view

func station_observed_time(index: int) -> float:
	return float(_stations.get(index, {}).get("time", 0.0))

func system_view(state: Dictionary, index: int, map_size: Vector2) -> Dictionary:
	if index < 0 or index >= state.get("planets", []).size():
		return {}
	if is_visible(ECONOMY.station_position(state, index, float(state["elapsed"])), map_size):
		return state["planets"][index]
	if index >= ECONOMY.navigation_system_count(state["map"]):
		return _stations.get(index, {}).get("system", {})
	return _systems.get(index, {})

func field_view(state: Dictionary, index: int, map_size: Vector2) -> Dictionary:
	var fields: Array = state.get("map", {}).get("fields", [])
	if index < 0 or index >= fields.size():
		return {}
	if is_visible(fields[index]["position"], map_size):
		return fields[index]
	return _fields.get(index, {})

func observed_time(index: int) -> float:
	return float(_observed_at.get(index, 0.0))

# A shallow view for structure rendering and colonization previews. Unknown
# systems are neutral placeholders, not secretly read from current state.
func observed_state(state: Dictionary, map_size: Vector2) -> Dictionary:
	var view: Dictionary = state.duplicate()
	var systems: Array = []
	for index in range(state["planets"].size()):
		var remembered: Dictionary = system_view(state, index, map_size)
		systems.append(remembered if not remembered.is_empty() else {"owner": 0, "station": {}, "home": false})
	view["planets"] = systems
	return view

func is_explored(point: Vector2, map_size: Vector2) -> bool:
	return point.is_finite() and Rect2(Vector2.ZERO, map_size).has_point(point) and (map_explored or observing or ECONOMY.vision_rows_has(_explored, ECONOMY.vision_cell(point)) or ECONOMY.vision_rows_has(_live, ECONOMY.vision_cell(point)))

func is_sensor_contact(id: int) -> bool:
	return not observing and _sensor_contacts.has(id)

func live_nebula_rows(map_data: Dictionary) -> Dictionary:
	return ECONOMY.visible_nebula_rows(map_data, _live)

func is_visible(point: Vector2, map_size: Vector2) -> bool:
	return point.is_finite() and Rect2(Vector2.ZERO, map_size).has_point(point) and (observing or ECONOMY.vision_rows_has(_live, ECONOMY.vision_cell(point)))

func draw(overlay: Control, bounds: Rect2, map_rect: Rect2, map_size: Vector2) -> void:
	if texture == null:
		return
	var inside: Rect2 = bounds.intersection(map_rect)
	var dark := Color(0.015, 0.025, 0.04, 1.0)
	if not inside.has_area():
		overlay.draw_rect(bounds, dark)
		return
	# Cover every exterior pixel, independent of camera zoom or pan.
	overlay.draw_rect(Rect2(bounds.position, Vector2(bounds.size.x, inside.position.y)), dark)
	overlay.draw_rect(Rect2(Vector2(0, inside.end.y), Vector2(bounds.size.x, bounds.end.y - inside.end.y)), dark)
	overlay.draw_rect(Rect2(Vector2(0, inside.position.y), Vector2(inside.position.x, inside.size.y)), dark)
	overlay.draw_rect(Rect2(Vector2(inside.end.x, inside.position.y), Vector2(bounds.end.x - inside.end.x, inside.size.y)), dark)
	# Submit only the visible part of the mask, even at extreme zoom.
	var source_scale: Vector2 = (map_size / mask_world_cell()) / map_rect.size
	var source := Rect2((inside.position - map_rect.position) * source_scale, inside.size * source_scale)
	overlay.draw_texture_rect_region(texture, inside, source)
