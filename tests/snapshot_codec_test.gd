extends SceneTree
## Pure snapshot codec regression: no networking, mutation or scene required.
const CODEC = preload("res://scripts/snapshot_codec.gd")

func _initialize() -> void:
	var map_template: Dictionary = {
		"seed": 7,
		"fields": [{"type": "ore", "chunks": [
			{"id": 10, "remaining": 50.0, "kind": "Metals"},
			{"id": 11, "remaining": 30.0, "kind": "Crystals"},
			{"id": 12, "initial": 0.0, "remaining": 0.0, "resource": ""}
		]}]
	}
	var current: Dictionary = map_template.duplicate(true)
	current["fields"][0]["chunks"][0]["remaining"] = 12.0
	current["fields"][0]["chunks"].remove_at(1)
	var updates: Variant = CODEC.encode_map_ore(current, map_template)
	assert(updates is Array)
	assert(updates[0][10] == 12.0 and updates[0][11] == -1.0)
	assert(CODEC.restore_map_ore(map_template, updates) == current)
	assert(float(map_template["fields"][0]["chunks"][0]["remaining"]) == 50.0)
	assert(CODEC.restore_map_ore(map_template, [{"invalid_id": -1.0}]).is_empty())
	assert(CODEC.restore_map_ore(map_template, [{10: -2.0}]).is_empty())
	var incompatible: Dictionary = current.duplicate(true)
	incompatible["seed"] = 9
	assert(CODEC.encode_map_ore(incompatible, map_template) == null)

	var live_planets: Array = [{"home": true, "size_factor": 1.5, "population": 42.0, "stock": {"Metals": 90.0}}]
	var template: Array = CODEC.planet_template(live_planets)
	var compacted: Array = CODEC.compact_planets(live_planets, template)
	assert(compacted.size() == 1 and not compacted[0].has("home"))
	assert(CODEC.restore_planets(compacted, template) == live_planets)
	assert(live_planets[0]["home"])
	var wrong_planets: Array = live_planets.duplicate(true)
	wrong_planets[0]["home"] = false
	assert(CODEC.compact_planets(wrong_planets, template).is_empty())
	assert(CODEC.restore_planets([{"home": true}], template).is_empty())

	var state: Dictionary = {"map": current, "planets": live_planets, "next_ai": 3, "ai_waves": {}, "next_operation_id": 8, "_pirate_epoch": 5, "owner": 1, "favor_milestones": {1: [80, 90]}, "shared_research": {"active": "b", "cost": 10.0, "progress": 2.0, "completed": ["a"], "proposals": {"b": 10.0, "c": 20.0}, "revealed": ["a", "b", "c"], "ballots": {1: "c"}, "paused_progress": {"c": 3.0}, "contributions": {"b": {1: 2.0}}}, "getting_started": {1: {"Metals": true, "shipyard": true}, 2: {}}, "ships": [{"id": 1, "shared_technologies": ["a"]}, {"id": 2}]}
	var wire: Dictionary = CODEC.encode_replica(state, map_template, true, template)
	assert(not wire.has("map") and wire.has("_wire_ore"))
	assert(wire.has("_wire_planet_template") and wire.has("_wire_map_template"))
	assert(not wire.has("next_ai") and not wire.has("ai_waves") and not wire.has("next_operation_id") and not wire.has("_pirate_epoch"))
	assert(CODEC.restore_map_ore(wire["_wire_map_template"], wire["_wire_ore"]) == current)
	assert(CODEC.restore_planets(wire["planets"], wire["_wire_planet_template"]) == live_planets)
	assert(wire["shared_research"] == state["shared_research"] and wire["ships"] == state["ships"])
	assert(wire["getting_started"] == state["getting_started"])
	assert(state.has("map") and state.has("next_ai"))
	var full: Dictionary = CODEC.encode_replica(state, {}, false, [])
	assert(full.has("map") and not full.has("_wire_ore"))
	var sites: Array = live_planets.duplicate(true)
	sites.append({"planetless": true, "deep_space_position": Vector2(330.5, 416.25), "owner": 2, "station": {"hp": 100.0}})
	state["planets"] = sites
	var joined: Dictionary = CODEC.encode_replica(state, map_template, true, CODEC.planet_template(sites))
	assert(joined["_wire_planet_template"] == template and not joined.has("map"))
	assert(CODEC.restore_planets(joined["planets"], template) == sites)
	assert(CODEC.planet_roster_valid(sites, 1, live_planets))
	var destroyed: Array = sites.duplicate(true)
	destroyed[1]["station"] = {}
	destroyed[1]["owner"] = 0
	assert(CODEC.planet_roster_valid(destroyed, 1, sites))
	assert(CODEC.restore_planets(CODEC.compact_planets(destroyed, template), template) == destroyed)
	assert(not CODEC.planet_roster_valid(live_planets, 1, sites))
	destroyed[1]["deep_space_position"] = Vector2.ZERO
	assert(not CODEC.planet_roster_valid(destroyed, 1, sites))
	destroyed[1]["deep_space_position"] = Vector2.INF
	assert(CODEC.compact_planets(destroyed, template).is_empty())
	print("PASS: snapshot codec deltas, bad input and append-only deep-space station round-trip")
	quit()
