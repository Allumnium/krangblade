extends RefCounted
## Immutable generated geography. Region IDs 0..players-1 belong to home
## regions; subsequent IDs are neutral. Gate IDs index paired directed endpoints.
const PRESETS: Array[String] = ["Hub", "Ring"]
const CHARGE_SECONDS: float = 20.0
const ASSEMBLY_RADIUS: float = 600.0
const CLUSTER_NAMES: Array[String] = [
	"Aster", "Aurora", "Borealis", "Corona", "Cygnus", "Draco", "Equinox", "Halcyon",
	"Lacerta", "Lyra", "Nadir", "Orion", "Pavo", "Perseus", "Vela", "Zenith",
]

static func generate(seed_value: int, players: int, spacing: float, preset: String) -> Dictionary:
	players = clampi(players, 1, 8)
	preset = preset if PRESETS.has(preset) else PRESETS[0]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 620731
	var rotation: float = rng.randf_range(0.0, TAU)
	var neutral_count: int = players if preset == "Ring" and players > 1 else 1
	var count: int = players + neutral_count
	var radius: float = spacing * 2.2
	var ring_radius: float = maxf(spacing * 6.0, spacing * 3.0 / sin(PI / float(maxi(2, count))))
	var extent: float = ring_radius + radius + spacing
	var origin := Vector2.ONE * extent
	var name_pool: Array[String] = CLUSTER_NAMES.duplicate()
	var naming_rng := RandomNumberGenerator.new()
	naming_rng.seed = seed_value ^ 349817
	var regions: Array = []
	for id in range(count):
		var center: Vector2 = origin
		if preset == "Ring" and players > 1:
			var slot: int = 2 * id if id < players else 2 * (id - players) + 1
			center += Vector2.from_angle(rotation + TAU * float(slot) / float(count)) * ring_radius
		elif id < players:
			center += Vector2.from_angle(rotation + TAU * float(id) / float(players)) * ring_radius
		var cluster_name: String = name_pool.pop_at(naming_rng.randi_range(0, name_pool.size() - 1))
		regions.append({"id": id, "name": cluster_name, "center": center, "radius": radius, "home": id if id < players else -1, "systems": []})
	var points: Array[Vector2] = []
	var system_regions: Array[int] = []
	var edges: Array = []
	# Preserve home indices, then the Imperial core at index players.
	for slot in range(4):
		for id in range(count):
			var region: Dictionary = regions[id]
			var point: Vector2 = region["center"] + Vector2.from_angle(rotation + PI * 0.25 + TAU * float(slot) / 4.0) * spacing * 0.72
			var index: int = points.size()
			points.append(point)
			system_regions.append(id)
			region["systems"].append(index)
			if slot > 0:
				edges.append([index - count, index])
			if slot == 3:
				edges.append([id, index])
	var gates: Array = []
	for player in range(players):
		_add_pair(gates, regions, player, players + (player if neutral_count > 1 else 0), spacing)
		if neutral_count > 1:
			_add_pair(gates, regions, players + player, (player + 1) % players, spacing)
	return {"preset": preset, "regions": regions, "system_regions": system_regions, "gates": gates, "points": points, "edges": edges, "size": origin * 2.0}

static func _add_pair(gates: Array, regions: Array, a: int, b: int, spacing: float) -> void:
	var center_a: Vector2 = regions[a]["center"]
	var center_b: Vector2 = regions[b]["center"]
	var direction: Vector2 = center_a.direction_to(center_b)
	var id: int = gates.size()
	gates.append({"id": id, "region": a, "destination": id + 1, "position": center_a + direction * spacing * 1.55})
	gates.append({"id": id + 1, "region": b, "destination": id, "position": center_b - direction * spacing * 1.55})

static func gate_name(topology: Dictionary, gate: Dictionary) -> String:
	if gate.has("name"):
		return str(gate["name"])
	var regions: Array = topology["regions"]
	var source: int = int(gate["region"])
	var destination: int = int(topology["gates"][gate["destination"]]["region"])
	return "%s – %s Gate" % [regions[mini(source, destination)]["name"], regions[maxi(source, destination)]["name"]]

static func region_at(topology: Dictionary, point: Vector2) -> int:
	for region in topology.get("regions", []):
		if point.distance_squared_to(region["center"]) <= pow(float(region["radius"]), 2.0):
			return int(region["id"])
	return -1

## Return source gate IDs in traversal order. An empty route means either
## same-region travel or an invalid/unreachable destination; callers check IDs.
static func gate_route(topology: Dictionary, start: int, goal: int, allowed: Variant = null) -> Array[int]:
	var regions: Array = topology.get("regions", [])
	var gates: Array = topology.get("gates", [])
	if start < 0 or goal < 0 or start >= regions.size() or goal >= regions.size() or start == goal:
		return []
	var queue: Array[int] = [start]
	var previous: Dictionary = {start: -1}
	var cursor: int = 0
	while cursor < queue.size():
		var current: int = queue[cursor]
		cursor += 1
		for gate in gates:
			if int(gate["region"]) != current or bool(gate.get("offline", false)) or (allowed != null and not allowed.has(gate["id"])):
				continue
			var next: int = int(gates[int(gate["destination"])]["region"])
			if previous.has(next):
				continue
			previous[next] = int(gate["id"])
			if next == goal:
				var route: Array[int] = []
				while next != start:
					var source: int = int(previous[next])
					route.push_front(source)
					next = int(gates[source]["region"])
				return route
			queue.append(next)
	return []
