extends RefCounted
## Per-match transient combat and transfer presentation. No authority mutations.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
const CELESTIAL_VIEW = preload("res://scripts/celestial_view.gd")
const WORLD_RENDER_BATCHES = preload("res://scripts/world_render_batches.gd")
const FIGHTER_MUZZLE: float = 12.0
const MINER_MUZZLE: Vector2 = Vector2(9.5, 1.6)
const DESTRUCTION_LIFETIME: float = 1.35
const MAX_VISIBLE_DESTRUCTIONS: int = 32

var last_destruction_sequence: int = 0
var ship_destructions: Array = []
var transfer_visuals: Dictionary = {}
var transfer_visual_seed: int = -1
var blaster_visuals: Dictionary = {} # local shot playback, fixed world origin after launch
var blaster_visual_seed: int = -1
var blaster_prune_frame: int = -1

# Show pickups, not ongoing extraction. Planetary output has its own overlay.
# Poses already enforce live hull visibility; never draw sensor-only contacts.
func draw_collection_text(state: Dictionary, poses: Dictionary, bounds: Rect2, canvas: Control, font: Font) -> void:
	var elapsed: float = float(state.get("elapsed", 0.0))
	for ship in state.get("ships", []):
		var id: int = int(ship["id"])
		if not poses.has(id) or not ship.has("collection_text"):
			continue
		var point: Vector2 = poses[id]["point"]
		if not bounds.grow(64.0).has_point(point):
			continue
		var batches: Dictionary = ship["collection_text"]
		for bucket in batches:
			var age: float = maxf(0.0, elapsed - float(bucket) * ECONOMY.COLLECTION_TEXT_INTERVAL)
			if age >= ECONOMY.COLLECTION_TEXT_LIFETIME:
				continue
			var batch: Dictionary = batches[bucket]
			var resources: Array = batch.keys()
			var fade: float = 1.0 - smoothstep(0.8, ECONOMY.COLLECTION_TEXT_LIFETIME, age)
			var row_width: float = 0.0
			var labels: Array[String] = []
			for resource in resources:
				var label: String = "+%.1f" % float(batch[resource])
				labels.append(label)
				row_width += font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 6.0
			var text_at: Vector2 = point + Vector2(-maxf(0.0, row_width - 6.0) * 0.5, -16.0 - age * 22.0)
			for index in range(resources.size()):
				var label: String = labels[index]
				var tint: Color = HUD.COLORS.get(resources[index], Color.WHITE)
				canvas.draw_string_outline(font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, 2, Color(Color("#0a111b"), fade))
				canvas.draw_string(font, text_at, label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(tint, fade))
				text_at.x += font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x + 6.0

func reset_destructions() -> void:
	ship_destructions.clear()
	last_destruction_sequence = 0

func sync_destructions(state: Dictionary, visual_clock: float, empire_color: Callable, hull_art: HULL_ART) -> void:
	while not ship_destructions.is_empty() and visual_clock - float(ship_destructions[0]["started"]) >= DESTRUCTION_LIFETIME:
		ship_destructions.pop_front()
	for event in state.get("ship_destructions", []):
		var sequence: int = int(event["sequence"])
		if sequence <= last_destruction_sequence:
			continue
		last_destruction_sequence = sequence
		var kind: String = event["kind"]
		var heading: Vector2 = event["heading"]
		var angle: float = heading.angle() if not heading.is_zero_approx() else -PI * 0.5
		var empire: Color = empire_color.call(int(event["owner"]))
		var hull: Color = empire.lightened(0.35)
		var rng := RandomNumberGenerator.new()
		rng.seed = sequence * 7919 + int(event["ship"])
		var vertices: Array = HULL_ART.HULL_OUTLINES.get(kind, HULL_ART.FREIGHTER_OUTLINE)
		if kind == "station":
			vertices = []
			for segment in range(16):
				vertices.append(Vector2.from_angle(TAU * float(segment) / 16.0) * 12.0)
		elif kind == "shipyard":
			vertices = [Vector2(-12, -8), Vector2(12, -8), Vector2(12, 8), Vector2(-12, 8)]
		var panels: Array = HULL_ART.HULL_PANELS.get(kind, [])
		var edge_color: Color = empire_color.call(int(event["owner"])).lightened(0.2)
		var fragments: Array = []
		for index in range(vertices.size()):
			var a: Vector2 = vertices[index]
			var b: Vector2 = vertices[(index + 1) % vertices.size()]
			var center: Vector2 = (a + b) * 0.5
			var velocity: Vector2 = center.normalized().rotated(rng.randf_range(-0.45, 0.45)) * rng.randf_range(12.0, 30.0)
			fragments.append({"offset": center, "half": (b - a) * 0.5, "velocity": velocity, "spin": rng.randf_range(-5.0, 5.0), "color": edge_color, "hull": hull})
		var sparks: Array = []
		# Emit from the actual interior panels rather than a generic fire palette.
		for panel in panels:
			var center: Vector2 = Vector2.ZERO
			var polygon: Array = panel[1]
			for vertex in polygon:
				center += vertex
			center /= float(polygon.size())
			for index in range(2):
				sparks.append(_destruction_spark(center, hull_art.panel_color(empire, panel[0]), rng))
		if panels.is_empty():
			# The freighter has dark cargo wells and resource-colored bays.
			for index in range(8):
				sparks.append(_destruction_spark(Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-5.0, 5.0)), Color("#182333"), rng))
			for resource in event.get("materials", []):
				for index in range(3):
					sparks.append(_destruction_spark(Vector2(rng.randf_range(-8.0, 8.0), rng.randf_range(-5.0, 5.0)), HUD.COLORS.get(resource, hull), rng))
		for index in range(5):
			sparks.append(_destruction_spark(Vector2.ZERO, hull, rng))
		ship_destructions.append({"position": event["position"], "angle": angle, "started": visual_clock, "fragments": fragments, "sparks": sparks, "scale": 3.2 if kind == "station" else HULL_ART.visual_scale(kind), "structure": not ECONOMY.SHIP_KINDS.has(kind)})
		if ship_destructions.size() > MAX_VISIBLE_DESTRUCTIONS:
			ship_destructions.pop_front()

func _destruction_spark(offset: Vector2, color: Color, rng: RandomNumberGenerator) -> Dictionary:
	var direction: Vector2 = Vector2.from_angle(rng.randf_range(0.0, TAU))
	return {"offset": offset, "velocity": direction * rng.randf_range(18.0, 42.0), "size": rng.randf_range(0.65, 1.65), "color": color}

func draw_destructions(viewport_bounds: Rect2, visual_clock: float, ship_scale: Callable, screen_point: Callable, world_batches: WORLD_RENDER_BATCHES) -> void:
	for effect in ship_destructions:
		var scale: float = maxf(0.2, ship_scale.call(bool(effect.get("structure", false)))) * float(effect.get("scale", 1.0))
		var point: Vector2 = screen_point.call(effect["position"])
		if not viewport_bounds.grow(maxf(80.0, 60.0 * scale)).has_point(point):
			continue
		var age: float = visual_clock - float(effect["started"])
		var fade: float = clampf(1.0 - age / DESTRUCTION_LIFETIME, 0.0, 1.0)
		if fade <= 0.0:
			continue
		# Local forward and lateral match the original hull transform.
		var forward: Vector2 = Vector2.from_angle(float(effect["angle"])) * scale
		var lateral: Vector2 = forward.orthogonal()
		var travel: float = (1.0 - exp(-2.2 * age)) / 2.2
		for particle in effect["sparks"]:
			var offset: Vector2 = particle["offset"] + particle["velocity"] * travel
			var position: Vector2 = point + forward * offset.x + lateral * offset.y
			world_batches.queue_projectile(position, maxf(0.65, float(particle["size"]) * scale * (0.55 + fade * 0.45)), Color(particle["color"], fade))
		# Each original outline segment detaches, drifts and tumbles.
		for fragment in effect["fragments"]:
			var offset: Vector2 = fragment["offset"] + fragment["velocity"] * travel
			var half: Vector2 = (fragment["half"] as Vector2).rotated(float(fragment["spin"]) * age)
			var center: Vector2 = point + forward * offset.x + lateral * offset.y
			var edge: Vector2 = forward * half.x + lateral * half.y
			world_batches.queue_beam(center - edge, center + edge, Color(fragment["hull"], fade), maxf(1.0, 2.0 * scale))
			world_batches.queue_beam(center - edge, center + edge, Color(fragment["color"], fade), maxf(0.6, scale))

# Same source-player hue for every beam. The wider translucent halo
# and brighter core retain readability without changing the allegiance.
# GPU instanced, color-modulated quads. The circle shader softens edges
# without per-projectile tessellation; beams retain their exact endpoints.
func draw_owned_laser(origin: Vector2, target: Vector2, owner: int, width: float, empire_color: Callable, world_batches: WORLD_RENDER_BATCHES) -> void:
	var tint: Color = empire_color.call(owner)
	world_batches.queue_beam(origin, target, Color(tint, 0.28), width * 3.0)
	world_batches.queue_beam(origin, target, tint.lightened(0.28), width)

const BLASTER_MUZZLES = {"scout": [Vector2(11, 0)], "fighter": [Vector2(1, -5), Vector2(1, 5)], "cruiser": [Vector2(17, 0), Vector2(5, -10), Vector2(5, 10)], "destroyer": [Vector2(34, -5), Vector2(34, 5), Vector2(14, -15), Vector2(14, 15)]}

# Visual-only kick from the existing authoritative shot timestamps.
# Do not change world position, picking, collision, or firing solutions.
static func weapon_recoil(ship: Dictionary, now: float, facing: Vector2) -> Vector2:
	var kick := Vector2.ZERO
	for event in ship.get("mounted_shots", []):
		var age: float = maxf(0.0, now - float(event["started"]))
		var weapon: String = str(event["type"])
		var magnitude: float = 4.0 if weapon == "railgun" else (1.8 if weapon == "missile" else (0.7 if weapon == "laser" else 1.4))
		var recovery: float = 0.28 if weapon == "railgun" else 0.16
		if age < recovery:
			var origin: Vector2 = event["origin"]
			var endpoint: Vector2 = event["endpoint"]
			kick -= origin.direction_to(endpoint) * magnitude * pow(1.0 - age / recovery, 2.0)
	if ship.get("mounted_shots", []).is_empty() and ship.has("blaster_fired"):
		var age: float = maxf(0.0, now - float(ship["blaster_fired"]))
		if age < 0.16:
			kick -= facing * 1.4 * pow(1.0 - age / 0.16, 2.0)
	return kick.limit_length(4.5)

func draw_mounted_shots(state: Dictionary, ship: Dictionary, pose: Dictionary, celestial_view: CELESTIAL_VIEW, project: Callable, empire_color: Callable, ship_scale: Callable, world_batches: WORLD_RENDER_BATCHES) -> void:
	var now: float = celestial_view.orbit_time(state)
	var tint: Color = empire_color.call(int(ship["owner"]))
	var scale: float = ship_scale.call()
	var seed_value: int = int(state["map"]["seed"])
	if blaster_visual_seed != seed_value:
		blaster_visual_seed = seed_value
		blaster_visuals.clear()
	if blaster_prune_frame != Engine.get_process_frames():
		blaster_prune_frame = Engine.get_process_frames()
		_prune_blaster_visuals(now)
	for event in ship.get("mounted_shots", []):
		var age: float = maxf(0.0, now - float(event["started"]))
		if now > float(event["until"]):
			continue
		var start: Vector2 = project.call(event["origin"])
		var end: Vector2 = project.call(event["endpoint"])
		var axis: Vector2 = start.direction_to(end)
		match str(event["type"]):
			"laser":
				draw_owned_laser(start, end, int(ship["owner"]), 1.0, empire_color, world_batches)
			"railgun":
				world_batches.queue_beam(start, end, Color("#739dff"), 4.0)
				world_batches.queue_beam(start, end, Color("#e7f2ff"), 1.5)
			"missile":
				var tip: Vector2 = start.lerp(end, clampf(age / 0.65, 0.0, 1.0))
				world_batches.queue_beam(tip - axis * 12.0, tip, Color("#ffb36b"), 2.0)
				world_batches.queue_projectile(tip, 2.0, Color("#fff2d2"))
			"blaster":
				var key: String = "%d:%s:%d" % [int(ship["id"]), str(event["started"]), int(event.get("mount", 0))]
				var mounts: Array = BLASTER_MUZZLES.get(ship["kind"], [Vector2.ZERO])
				var mount: Vector2 = mounts[clampi(int(event.get("mount", 0)), 0, mounts.size() - 1)]
				var playback: Dictionary = blaster_visuals.get(key, {})
				if playback.is_empty():
					# A fresh replicated shot begins at the actually rendered hull,
					# not a later point along a trajectory using the orbit clock.
					if float(state["elapsed"]) - float(event["started"]) > 0.35:
						continue
					playback = {"started": now, "origin": pose["world"], "heading": pose["direction"]}
					blaster_visuals[key] = playback
				var shot_age: float = maxf(0.0, now - float(playback["started"]))
				if shot_age < ECONOMY.BLASTER_TRAVEL:
					var heading: Vector2 = playback["heading"]
					start = project.call(playback["origin"]) + (heading * mount.x + heading.orthogonal() * mount.y) * scale
					var point: Vector2 = start.lerp(end, shot_age / ECONOMY.BLASTER_TRAVEL)
					var radius: float = clampf(scale * 0.9, 1.0, 3.5)
					world_batches.queue_projectile(point, radius * 1.8, Color(tint, 0.24))
					world_batches.queue_projectile(point, radius, tint.lightened(0.45))

# Prune even when no ships are firing; the normal light collection runs once per frame.
func _prune_blaster_visuals(now: float) -> void:
	for key in blaster_visuals.keys():
		if now - float(blaster_visuals[key]["started"]) > ECONOMY.BLASTER_VISUAL_HISTORY + 0.5:
			blaster_visuals.erase(key)

func draw_blaster_tracers(state: Dictionary, ship: Dictionary, poses: Dictionary, celestial_view: CELESTIAL_VIEW, screen_point: Callable, empire_color: Callable, ship_scale: Callable, world_batches: WORLD_RENDER_BATCHES) -> void:
	if not ship.has("blaster_fired"):
		return
	var age: float = maxf(0.0, celestial_view.orbit_time(state) - float(ship["blaster_fired"]))
	if age >= ECONOMY.BLASTER_TRAVEL:
		return
	var mounts: Array = {"scout": [Vector2(11, 0)], "fighter": [Vector2(1, -5), Vector2(1, 5)], "cruiser": [Vector2(17, 0), Vector2(5, -10), Vector2(5, 10)], "destroyer": [Vector2(34, -5), Vector2(34, 5), Vector2(14, -15), Vector2(14, 15)]}.get(ship["kind"], [])
	var start: Vector2 = screen_point.call(ship["blaster_origin"])
	var endpoint: Vector2 = screen_point.call(ship["blaster_endpoint"])
	var direction: Vector2 = ship.get("blaster_heading", poses.get(int(ship["id"]), {}).get("direction", start.direction_to(endpoint)))
	var tint: Color = empire_color.call(int(ship["owner"])).lightened(0.45)
	var scale: float = ship_scale.call()
	for prior in range(int(ship.get("blaster_visual_shot", 0)) + 1):
		var travel: float = (age + float(prior) * ECONOMY.BLASTER_SHOT_INTERVAL) / ECONOMY.BLASTER_TRAVEL
		if travel >= 1.0:
			break
		for mount in mounts:
			var muzzle: Vector2 = start + (direction * mount.x + direction.orthogonal() * mount.y) * scale
			var point: Vector2 = muzzle.lerp(endpoint, travel)
			var radius: float = clampf(scale * 0.9, 1.0, 3.5)
			world_batches.queue_projectile(point, radius * 1.8, Color(tint, 0.24))
			world_batches.queue_projectile(point, radius, tint)

func draw_ship_laser(ship: Dictionary, pose: Dictionary, endpoint: Vector2, width: float, ship_scale: Callable, empire_color: Callable, world_batches: WORLD_RENDER_BATCHES) -> void:
	if ship["kind"] in ["scout", "fighter"]:
		return
	if ship["kind"] != "miner":
		var mounts: Array = {"cruiser": [Vector2(20, 3), Vector2(20, -3)], "destroyer": [Vector2(30, 12), Vector2(30, -12), Vector2(21, 16), Vector2(21, -16)]}.get(ship["kind"], [Vector2(FIGHTER_MUZZLE, 0)])
		var axis: Vector2 = pose["direction"]
		for mount in mounts:
			draw_owned_laser((pose["point"] as Vector2) + (axis * mount.x + axis.orthogonal() * mount.y) * ship_scale.call(), endpoint, int(ship["owner"]), width, empire_color, world_batches)
		return
	var point: Vector2 = pose["point"]
	var direction: Vector2 = pose["direction"] if bool(ship.get("holding", false)) else point.direction_to(endpoint)
	if direction.is_zero_approx():
		direction = pose["direction"]
	pose["direction"] = direction
	var scale: float = ship_scale.call()
	for sign in [-1.0, 1.0]:
		var origin: Vector2 = point + (direction * MINER_MUZZLE.x + direction.orthogonal() * sign * MINER_MUZZLE.y) * scale
		draw_owned_laser(origin, endpoint, int(ship["owner"]), maxf(0.65, width * 0.65), empire_color, world_batches)

func draw_cargo_transfers(state: Dictionary, poses: Dictionary, refs: Dictionary, bounds: Rect2, visual_clock: float, ship_scale: Callable, map_canvas: Control, transfer_anchor: Callable, station_radius: float) -> void:
	var seed_value: int = int(state["map"]["seed"])
	if transfer_visual_seed != seed_value:
		transfer_visual_seed = seed_value
		transfer_visuals.clear()
	var events: Dictionary = state.get("cargo_transfers", {})
	for key in transfer_visuals.keys():
		if not events.has(key):
			transfer_visuals.erase(key)
	for key in events:
		var event: Dictionary = events[key]
		var old: Dictionary = transfer_visuals.get(key, {})
		if int(old.get("seq", -1)) != int(event["seq"]):
			var start: float = float(old.get("start", visual_clock)) if visual_clock - float(old.get("last", -100.0)) < 0.65 else visual_clock
			old = {"seq": event["seq"], "start": start, "last": visual_clock}
			transfer_visuals[key] = old
		var age: float = visual_clock - float(old["last"])
		if age > 0.65:
			continue
		var resource: String = event["resource"]
		var source: int = int(event["source"])
		var target: int = int(event["target"])
		var from: Vector2 = transfer_anchor.call(state, poses, refs, source, resource, int(event["from_bay"]))
		var to: Vector2 = transfer_anchor.call(state, poses, refs, target, resource, int(event["to_bay"]))
		if not from.is_finite() or not to.is_finite():
			continue
		var a: Vector2 = HULL_ART.station_ring_point(from, to, station_radius) if refs.get(source, {}).get("kind", "") == "station" else from
		var b: Vector2 = HULL_ART.station_ring_point(to, from, station_radius) if refs.get(target, {}).get("kind", "") == "station" else to
		if not bounds.grow(30.0).has_point(a) and not bounds.grow(30.0).has_point(b):
			continue
		var color: Color = HUD.COLORS[resource]
		var count: int = clampi(ceili(sqrt(float(event["amount"])) * 2.0), 2, 8)
		var radius: float = clampf(ship_scale.call() * 1.2, 0.9, 3.5)
		for i in range(count):
			var phase: float = fposmod((visual_clock - float(old["start"])) * 2.8 + float(i) / float(count), 1.0)
			var point: Vector2 = a.lerp(b, phase)
			var alpha: float = (1.0 - age / 0.65) * smoothstep(0.0, 0.15, phase) * (1.0 - smoothstep(0.85, 1.0, phase))
			map_canvas.draw_circle(point, radius * 2.0, Color(color, alpha * 0.18), true, -1.0, true)
			map_canvas.draw_rect(Rect2(point - Vector2.ONE * radius, Vector2.ONE * radius * 2.0), Color(color.lightened(0.2), alpha))


# Read the same replicated visual hit endpoints as the weapon renderer.
# No new combat events or simulation mutations. Limit retained flashes to 4.
func _impact_entry(lights: Array, world: Vector2, color: Color, strength: float, radius: float, bounds: Rect2, project: Callable, visible: Callable) -> void:
	if strength <= 0.0 or not world.is_finite() or not visible.call(world):
		return
	var point: Vector2 = project.call(world)
	if not bounds.grow(radius).has_point(point):
		return
	var distance: float = bounds.get_center().distance_squared_to(point)
	var priority: float = distance / maxf(0.1, strength)
	# Merge multiple simultaneous hits on the same target.
	for entry in lights:
		if (entry[0] as Vector2).distance_squared_to(point) < pow(radius * 0.0625, 2.0):
			entry[3] = minf(2.5, maxf(float(entry[3]), strength) + 0.15)
			return
	var index: int = lights.size()
	while index > 0 and priority < float(lights[index - 1][4]):
		index -= 1
	if index >= 4:
		return
	lights.insert(index, [point, radius, color, strength, priority])
	if lights.size() > 4:
		lights.pop_back()

func _impact_target(id: int, poses: Dictionary, refs: Dictionary) -> Vector2:
	if poses.has(id):
		return poses[id]["world"]
	var ref: Dictionary = refs.get(id, {})
	if ref.get("kind", "") == "ship":
		return Vector2.INF
	return ref.get("position", Vector2.INF)

static func mining_beam_active(ship: Dictionary) -> bool:
	return bool(ship.get("mining_active", false)) and ship.get("mining_mode", "") == "mining" and not ECONOMY.salvage_active(ship) and not bool(ship.get("holding", false)) and ship.has("mining_rock")

func mining_lights(state: Dictionary, poses: Dictionary, bounds: Rect2, scale: float, now: float, project: Callable, visible: Callable, empire_color: Callable) -> Array:
	var lights: Array = []
	if scale <= 0.0:
		return lights
	var radius: float = 32.0 * scale
	for ship in state["ships"]:
		if not poses.has(int(ship["id"])) or bool(ship.get("cloaked", false)) or not mining_beam_active(ship):
			continue
		var rock: Vector2 = ECONOMY.mining_visual_rock(state, ship, now)
		var tint: Color = empire_color.call(int(ship["owner"]))
		_impact_entry(lights, rock, tint.lightened(0.20), 0.65, radius, bounds, project, visible)
	return lights

func impact_lights(state: Dictionary, poses: Dictionary, refs: Dictionary, bounds: Rect2, scale: float, now: float, project: Callable, visible: Callable, empire_color: Callable) -> Array:
	var lights: Array = []
	if scale <= 0.0:
		return lights
	var elapsed: float = float(state["elapsed"])
	var radius: float = 48.0 * scale
	for ship in state["ships"]:
		if not poses.has(int(ship["id"])):
			continue
		var tint: Color = empire_color.call(int(ship["owner"]))
		if not ECONOMY.weapon_mounts(str(ship["kind"])).is_empty():
			for event in ship.get("mounted_shots", []):
				var age: float = now - float(event["started"])
				var delay: float = ECONOMY.BLASTER_TRAVEL if event["type"] == "blaster" else (0.65 if event["type"] == "missile" else 0.0)
				if age >= delay and age < delay + 0.18:
					_impact_entry(lights, event["endpoint"], tint, 1.3 * (1.0 - (age - delay) / 0.18), radius, bounds, project, visible)
			continue
		if ship.has("blaster_fired") and ship.has("blaster_endpoint"):
			var age: float = now - float(ship["blaster_fired"])
			for prior in range(int(ship.get("blaster_visual_shot", 0)) + 1):
				var since_hit: float = age + float(prior) * ECONOMY.BLASTER_SHOT_INTERVAL - ECONOMY.BLASTER_TRAVEL
				if since_hit >= 0.0 and since_hit < 0.18:
					_impact_entry(lights, ship["blaster_endpoint"], tint, 1.3 * (1.0 - since_hit / 0.18), radius, bounds, project, visible)
		for prefix in ["railgun", "cannon", "wall_laser"]:
			if ship.has(prefix + "_endpoint") and float(ship.get(prefix + "_until", -1.0)) >= elapsed:
				_impact_entry(lights, ship[prefix + "_endpoint"], tint, 1.5, radius, bounds, project, visible)
		if ship.has("missile_endpoint"):
			var since_hit: float = now - float(ship.get("missile_until", -10.0))
			if since_hit >= 0.0 and since_hit < 0.35:
				_impact_entry(lights, ship["missile_endpoint"], Color("#ffad65"), 2.5 * (1.0 - since_hit / 0.35), radius * 1.8, bounds, project, visible)
		if ship.get("kind", "") not in ["scout", "fighter"]:
			if float(ship.get("laser_until", -1.0)) >= elapsed:
				_impact_entry(lights, _impact_target(int(ship.get("combat_target", -1)), poses, refs), tint, 1.1, radius, bounds, project, visible)
			if float(ship.get("yard_laser_until", -1.0)) >= elapsed:
				_impact_entry(lights, _impact_target(int(ship.get("yard_target", -1)), poses, refs), tint, 1.1, radius, bounds, project, visible)
	for index in range(state["planets"].size()):
		if not visible.call(state["map"]["points"][index]):
			continue
		var system: Dictionary = state["planets"][index]
		var tint: Color = empire_color.call(int(system["owner"]))
		var station: Dictionary = system.get("station", {})
		if station.has("missile_endpoint"):
			var since_hit: float = now - float(station.get("missile_until", -10.0))
			if since_hit >= 0.0 and since_hit < 0.35:
				_impact_entry(lights, station["missile_endpoint"], Color("#ffad65"), 2.5 * (1.0 - since_hit / 0.35), radius * 1.8, bounds, project, visible)
		var weapons: Array = station.get("weapons", []).duplicate()
		weapons.append_array(system.get("pds", {}).values())
		for weapon in weapons:
			if float(weapon.get("laser_until", -1.0)) >= elapsed:
				var target: Vector2 = weapon.get("wall_laser_endpoint", _impact_target(int(weapon.get("target", -1)), poses, refs))
				_impact_entry(lights, target, tint, 1.4, radius, bounds, project, visible)
	return lights
