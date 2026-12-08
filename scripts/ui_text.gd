extends RefCounted
## Shared display labels and read-only rule previews. No simulation state.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")

static func ship_kind_name(kind: String) -> String:
	if kind == "warp_gate":
		return "Warp Gate"
	if kind == "science_ship":
		return "Disruptor"
	if kind == "railgun_ship":
		return "Railgun Ship"
	if kind == "construction_ship":
		return "Construction Ship"
	if kind == "resource_depot":
		return "Resource Depot"
	if kind == "pirate_base":
		return "Outpost"
	if kind == "defense_cannon":
		return "Defensive Laser"
	if kind == "wall_node":
		return "Wall Node"
	if kind == "wall_segment":
		return "Wall Segment"
	return {"ship": "Freighter", "miner": "Harvester", "colony_ship": "Colony"}.get(kind, kind.replace("_", " ").capitalize())

static func resource_amount(value: float, decimals: int = 0, _compact: bool = false) -> String:
	# Whole stocks and prices; fractional rates only when explicitly requested.
	var number: String = (("%.2f" if decimals >= 2 else "%.1f") % value).rstrip("0").trim_suffix(".") if decimals > 0 else "%.0f" % value
	return number

static func compact_amount(value: float) -> String:
	if value >= 1000000000.0:
		return "%.1fB" % (value / 1000000000.0)
	if value >= 1000000.0:
		return "%.1fM" % (value / 1000000.0)
	if value >= 1000.0:
		return "%.1fK" % (value / 1000.0)
	return "%.0f" % value

static func crew_text(crew: float) -> String:
	return "%.0f" % crew

static func roman_level(level: int) -> String:
	if level <= 0:
		return "0"
	var result: String = ""
	for pair in [[1000, "M"], [900, "CM"], [500, "D"], [400, "CD"], [100, "C"], [90, "XC"], [50, "L"], [40, "XL"], [10, "X"], [9, "IX"], [5, "V"], [4, "IV"], [1, "I"]]:
		while level >= int(pair[0]):
			result += str(pair[1])
			level -= int(pair[0])
	return result

static func blaster_summary(kind: String) -> String:
	return "Blasters ×%d | %.1f dmg ×%d | %.1fs/%.1fs | R%.0f" % [ECONOMY.blaster_count(kind), ECONOMY.BLASTER_DAMAGE, ECONOMY.BLASTER_SHOTS, ECONOMY.BLASTER_BURST, ECONOMY.BLASTER_PAUSE, ECONOMY.BLASTER_RANGE]

static func railgun_summary(kind: String) -> String:
	return "Railgun ×%d | %.0f dmg | %.0fs | R%.0f" % [ECONOMY.railgun_count(kind), ECONOMY.RAILGUN_DAMAGE, ECONOMY.RAILGUN_COOLDOWN, ECONOMY.RAILGUN_RANGE]

static func capital_weapon_summary(kind: String) -> String:
	var summary: String = "Lasers ×%d | %.0f dmg | 1s | R%.0f\nMissiles ×%d | %.0f dmg | %.0fs | R%.0f" % [ECONOMY.capital_lasers(kind), ECONOMY.LASER_DAMAGE, ECONOMY.LASER_RANGE, ECONOMY.missile_count(kind), ECONOMY.MISSILE_DAMAGE, ECONOMY.MISSILE_COOLDOWN, ECONOMY.MISSILE_RANGE] + "\n" + blaster_summary(kind)
	if ECONOMY.railgun_count(kind) > 0:
		summary += "\n" + railgun_summary(kind)
	return summary

static func colony_population_requirement() -> String:
	return "Requires %.0f station population" % ECONOMY.COLONY_MIN_ORIGIN_POPULATION

static func ship_stats(kind: String) -> String:
	var details: String = ""
	match kind:
		"ship": details = "Transports resources · Cargo %.0f" % ECONOMY.CARGO_CAPACITY
		"colony_ship": details = "%s\nSettles a neutral system · %.0f settlers\nCargo %.0f" % [colony_population_requirement(), ECONOMY.COLONY_POPULATION, ECONOMY.COLONY_CAPACITY]
		"scout": details = "Reconnaissance and exploration"
		"cruiser", "destroyer", "railgun_ship", "fighter": details = "Combat ship"
		"construction_ship": details = "Builds static structures by physical delivery · Cargo %.0f" % ECONOMY.CONSTRUCTION_SHIP_CAPACITY
		"miner": details = "Mining %s/s · Cargo %.0f" % [String.num(ECONOMY.MINER_RATE, 3), ECONOMY.MINER_CAPACITY]
		"science_ship": details = "Electronic warfare\nPulsar collector · 1 antimatter · %.0f s collection\nRepair %.0f HP/s\nHack: %.0f s cast / %.0f s cooldown" % [ECONOMY.SCIENCE_COLLECTION_YEARS, ECONOMY.SCIENCE_REPAIR_RATE, ECONOMY.HACK_DURATION, ECONOMY.SCAN_COOLDOWN]
	return "%s\nHP %.0f · %s\nUpkeep: {credit} %.1f/s" % [details, ECONOMY.ship_max_hp(kind), ECONOMY.size_name(ECONOMY.ship_size(kind)), ECONOMY.ship_upkeep(kind)]

static func system_bonus_text(p: Dictionary) -> String:
	var lines: PackedStringArray = []
	var names: Dictionary = {"Metals": "Metal production", "Crystals": "Crystal production"}
	for resource in ECONOMY.ACTIVE_PRODUCTION:
		var percent: int = roundi(ECONOMY.production_modifier(p, resource) * 100.0)
		if percent != 100:
			lines.append("%s %d%%" % [names[resource], percent])
	var advanced: int = roundi(float(p.get("advanced_bonus", 1.0)) * 100.0)
	if advanced != 100:
		lines.append("Advanced manufacturing %d%% (future)" % advanced)
	return "\n".join(lines)

# Preserve meaningful small production increments instead of rounding
# both the reference and local value to the same hundredth of a unit.
static func signed_yield(value: float) -> String:
	if is_zero_approx(value):
		return "+0"
	if absf(value) < 0.0001:
		return "+<0.0001" if value > 0.0 else "−<0.0001"
	var number: String = "%+.4f" % value if absf(value) < 0.001 else ("%+.3f" % value if absf(value) < 0.1 else "%+.2f" % value)
	return number.rstrip("0").trim_suffix(".")

static func attachment_effect(state: Dictionary, system: Dictionary, kind: String, level: int = 1, preview: bool = false) -> String:
	match kind:
		"industry", ECONOMY.INCUBATOR:
			var resource: String = "Metals" if kind == "industry" else "Crystals"
			if kind == ECONOMY.INCUBATOR and not ECONOMY.production_available(system, resource):
				return "Requires a {crystals} deposit."
			var icon: String = "{metals}" if kind == "industry" else "{crystals}"
			return "Produces %s %s/s" % [icon, resource_amount(ECONOMY.attachment_production_per_level(system, resource) * level, 2)]
		"agriculture":
			var growth: float = ECONOMY.AGRICULTURE_POPULATION_GROWTH * level
			var tax_gain: float = ECONOMY.station_resident_tax(system, growth)
			return "%s\nEach growth sec: {credit} +%s/s tax\n%s" % [agriculture_effect(level), String.num(tax_gain, 4), _tax_at_capacity(system, ECONOMY.station_population_capacity(system))]
		"habitation":
			var extra: float = ECONOMY.HABITATION_POPULATION_CAPACITY * level
			var capacity: float = ECONOMY.station_population_capacity(system) + (extra if preview else 0.0)
			return "%s\n%s ({credit} %s/s)" % [habitation_effect(level), _tax_at_capacity(system, capacity), signed_yield(ECONOMY.station_resident_tax(system, extra))]
		"warehouse":
			return "Storage: +%.0f each {metals} {crystals}" % (ECONOMY.WAREHOUSE_CAPACITY_PER_LEVEL * level)
		"laboratory":
			return "Research: %s RP/s\nUses {crystals} %s/s locally" % [resource_amount(ECONOMY.research_points_per_second(state, int(system["owner"])) * level, 2), resource_amount(ECONOMY.RESEARCH_CRYSTALS_PER_SECOND * level, 2)]
		"fortification":
			return "Fires at hostiles: %.0f damage/shot · %.0f range." % [ECONOMY.PDS_DAMAGE * level, ECONOMY.PDS_RANGE]
		"shipyard":
			return "Builds ships up to %s size. Upgrade for larger hulls." % ECONOMY.size_name(ECONOMY.max_size(level))
	return ""

static func _tax_at_capacity(system: Dictionary, capacity: float) -> String:
	return "Tax at %.0f cap: {credit} %s/s" % [capacity, resource_amount(ECONOMY.station_resident_tax(system, capacity), 2)]

static func permanent_station_blocker(p: Dictionary, key: String) -> String:
	if key in ECONOMY.RESOURCES or key == "pds":
		if not ECONOMY.has_planets(p):
			return "Requires a planet — none in this system"
		if key in ECONOMY.RESOURCES and not ECONOMY.production_available(p, key):
			return "No planetary %s deposit" % key.to_lower()
	return ""

static func habitation_effect(level: int = 1) -> String:
	return "+%.0f resident capacity" % (ECONOMY.HABITATION_POPULATION_CAPACITY * level)

static func agriculture_effect(level: int = 1) -> String:
	var growth: float = ECONOMY.AGRICULTURE_POPULATION_GROWTH * level
	return "+%s %s/sec" % [resource_amount(growth, 2), "resident" if growth == 1.0 else "residents"]

static func economy_building_effect(p: Dictionary, resource: String) -> String:
	if not ECONOMY.production_available(p, resource):
		return permanent_station_blocker(p, resource)
	if resource == "Food":
		return agriculture_effect()
	var baseline: Dictionary = p.duplicate()
	var buildings: Dictionary = p.get("buildings", {}).duplicate()
	buildings[resource] = ECONOMY.next_building_level(p, resource) - 1
	baseline["buildings"] = buildings
	var preview: Dictionary = baseline.duplicate()
	var upgraded: Dictionary = buildings.duplicate()
	upgraded[resource] = int(buildings[resource]) + 1
	preview["buildings"] = upgraded
	var actual: float = ECONOMY.rate(preview, resource) - ECONOMY.rate(baseline, resource)
	return "%s: %s/s" % [HUD.resource_name(resource), signed_yield(actual)]
