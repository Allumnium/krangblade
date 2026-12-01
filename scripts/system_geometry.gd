extends RefCounted
const PLANET_REVOLUTION_MULTIPLIER: float = 0.2
## Pure deterministic system geometry; no simulation mutation or cached state.

# Planet types and bodies are derived from immutable system data, not simulated entities.
# Separate RNG keeps the economy's seeded resource generation unchanged.
static func system_bodies(system: Dictionary, seed_value: int, index: int, extracted: Array) -> Array:
	if bool(system.get("planetless", false)):
		return []
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value + 31013 + index * 7919
	var weights: Dictionary = {}
	var richness: float = 0.0
	for resource in extracted:
		var amount: float = float(system["abundance"].get(resource, 0.0))
		weights[resource] = amount
		richness += amount
	var organic: float = maxf(0.0, float(system["bonuses"].get("Food", 1.0)) - 1.0)
	weights["Food"] = organic * 2.0
	richness += organic
	var count: int = clampi(roundi(2.0 + richness * 0.64 + rng.randf_range(-0.65, 0.65)), 2, 6)
	var bodies: Array = []
	var system_speed: float = 0.825
	for i in range(count):
		var total: float = 0.8
		for resource in weights:
			total += float(weights[resource])
		var choice: float = rng.randf_range(0.0, total)
		var material: String = ""
		for resource in weights:
			choice -= float(weights[resource])
			if choice < 0.0:
				material = resource
				break
		var orbit: float = lerpf(0.38, 0.90, float(i) / float(count - 1))
		var phase: float = rng.randf_range(0.0, TAU)
		# Preserve the existing seeded draws; share one stellar speed factor
		# so angular velocity always decreases as orbital radius increases.
		var speed_sample: float = rng.randf_range(0.65, 1.0)
		if i == 0:
			system_speed = speed_sample
		bodies.append({"resource": material, "orbit": orbit,
			"phase": phase, "speed": PLANET_REVOLUTION_MULTIPLIER * system_speed * pow(0.38 / orbit, 1.5),
			"size": rng.randf_range(0.035, 0.095), "surface_seed": rng.randi_range(1, 2147483646),
			"surface_angle": rng.randf_range(0.0, TAU), "muted": rng.randf_range(0.0, 0.65), "bands": rng.randf() < 0.3})
		var body: Dictionary = bodies.back()
		body["type"] = planet_type(system, material, int(body["surface_seed"]))
	if system.has("map_habitable"):
		if bool(system["map_habitable"]):
			if not bodies.any(func(body: Dictionary) -> bool: return body["type"] in ["Habitable", "Rich"]):
				var chosen: int = 0
				for i in range(bodies.size()):
					if bodies[i]["type"] == "Desolate":
						chosen = i
						break
				bodies[chosen]["resource"] = "Food"
				bodies[chosen]["type"] = "Habitable"
		else:
			for body in bodies:
				if body["type"] in ["Habitable", "Rich"]:
					if body["resource"] == "Metals":
						body["type"] = "Metal-rich"
					else:
						body["resource"] = ""
						body["type"] = "Desolate"
	return bodies

# Rich worlds occur in systems with both strong metal deposits and organic
# productivity. Keep the original primary material for surface art and RNG.
static func planet_type(system: Dictionary, material: String, surface_seed: int) -> String:
	if material in ["Metals", "Food"] and float(system.get("abundance", {}).get("Metals", 0.0)) >= 1.5 and float(system.get("bonuses", {}).get("Food", 1.0)) >= 1.3 and posmod(surface_seed, 3) == 0:
		return "Rich"
	match material:
		"Metals": return "Metal-rich"
		"Food": return "Habitable"
		"Crystals": return "Crystal"
	return "Desolate"

static func body_supports_resource(body: Dictionary, resource: String) -> bool:
	return str(body.get("resource", "")) == resource or (body.get("type", "") == "Rich" and resource in ["Metals", "Food"])

# Match the rendered orbit geometry using the authoritative simulation clock.
static func body_position(body: Dictionary, radius: float, elapsed: float) -> Vector2:
	var angle: float = float(body["phase"]) + elapsed * float(body["speed"]) * 0.22
	var orbit_radius: float = radius * float(body["orbit"])
	return Vector2(cos(angle) * orbit_radius, sin(angle) * orbit_radius * 0.75)

static func system_world_radius(state: Dictionary, index: int, base_radius: float) -> float:
	var points: Array = state["map"]["points"]
	var closest: float = INF
	for i in range(points.size()):
		if i != index:
			closest = minf(closest, (points[index] as Vector2).distance_to(points[i]))
	var radius: float = minf(base_radius * float(state["planets"][index].get("size_factor", 1.0)), closest * 0.39)
	# Generated rings are indexed by their anchor; keep outer planets inside
	# even a belt squeezed by the edge or a neighboring Pulsar.
	var fields: Array = state["map"].get("fields", [])
	if index < fields.size():
		var field: Dictionary = fields[index]
		if field.has("orbit_center") and int(field.get("anchor", -1)) == index:
			radius = minf(radius, float(field["orbit_radius"]) * 0.90)
	return radius

