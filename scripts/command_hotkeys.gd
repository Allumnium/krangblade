extends RefCounted
## Client-only command registry, key conflicts, badges and dispatch.
## match_settings owns settings persistence and the editor dialog.
# Command metadata is independent of live match controls. Menus and matches
# load and validate the same saved override IDs and default keys.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const SCOPES = ["General", "Fleet", "Shipyard", "Station", "Construction Build", "Station Trade", "Asteroid Field", "Planet", "Neutral System"]
const DEFINITIONS = {
	"stations": ["General", KEY_F1, "Select all stations"],
	"army": ["General", KEY_F2, "Select all army"],
	"shipyards": ["General", KEY_F3, "Select all shipyards"],
	"empire": ["General", KEY_F4, "Empire"],
	"focus": ["General", KEY_F, "Focus selection"],
	"fleet_move": ["Fleet", KEY_M, "Move"],
	"fleet_direct_control": ["Fleet", KEY_MASK_CTRL | KEY_D, "Direct Control"],
	"fleet_armada": ["Fleet", KEY_N, "Form / dissolve Armada"],
	"fleet_stop": ["Fleet", KEY_S, "Stop"],
	"fleet_hold": ["Fleet", KEY_H, "Hold Position"],
	"fleet_patrol": ["Fleet", KEY_P, "Patrol"],
	"fleet_attack": ["Fleet", KEY_A, "Attack Move"],
	"fleet_load": ["Fleet", KEY_L, "Load Cargo"],
	"fleet_unload": ["Fleet", KEY_D, "Drop Cargo"],
	"fleet_repair": ["Fleet", KEY_R, "Repair target"],
	"fleet_deliver_farm": ["Fleet", KEY_E, "Deliver Food to nearest station"],
	"fleet_collect": ["Fleet", KEY_C, "Collect Antimatter"],
	"fleet_auto_research": ["Fleet", KEY_Z, "Auto-Research"],
	"fleet_auto_trade": ["Fleet", KEY_T, "Auto-Trade"],
	"fleet_auto_logistics": ["Fleet", KEY_G, "Auto-Logistics"],
	"fleet_auto_repair": ["Fleet", KEY_B, "Auto-Repair"],
	"fleet_auto_mine": ["Fleet", KEY_G, "Auto-Mine Metal"],
	"fleet_auto_mine_crystal": ["Fleet", KEY_I, "Auto-Mine Crystal"],
	"fleet_auto_salvage": ["Fleet", KEY_V, "Auto-Salvage"],
	"fleet_auto_wander": ["Fleet", KEY_W, "Wander"],
	"fleet_guard": ["Fleet", KEY_U, "Guard sector · return to the chosen point after combat"],
	"fleet_transform": ["Fleet", KEY_J, "Transform into Space Station"],
	"fleet_auto_retreat": ["Fleet", KEY_K, "Auto-Retreat"],
	"fleet_auto_explore": ["Fleet", KEY_X, "Explore"],
	"fleet_scan": ["Fleet", KEY_Q, "Scan · launch a cloaked reconnaissance probe"],
	"fleet_build": ["Fleet", KEY_B, "Build static structures"],
	"fleet_cancel_site": ["Fleet", KEY_Y, "Cancel unfinished construction"],
	"fleet_upgrade_cannon": ["Fleet", KEY_O, "Upgrade completed Defensive Laser"],
	"yard_ship": ["Shipyard", KEY_D, "Freighter"],
	"yard_colony_ship": ["Shipyard", KEY_C, "Colony"],
	"yard_fighter": ["Shipyard", KEY_A, "Fighter"],
	"yard_miner": ["Shipyard", KEY_S, "Harvester"],
	"yard_science_ship": ["Shipyard", KEY_V, "Science vessel"],
	"yard_scout": ["Shipyard", KEY_Q, "Scout"],
	"yard_cruiser": ["Shipyard", KEY_E, "Cruiser"],
	"yard_destroyer": ["Shipyard", KEY_F, "Destroyer"],
	"yard_railgun_ship": ["Shipyard", KEY_G, "Railgun Ship"],
	"yard_construction_ship": ["Shipyard", KEY_H, "Construction Ship"],
	"yard_upgrade": ["Shipyard", KEY_U, "Upgrade to Medium"],
	"yard_upgrade_large": ["Shipyard", KEY_I, "Upgrade to Large"],
	"yard_station": ["Shipyard", KEY_Z, "Select Space Station"],
	"yard_clear": ["Shipyard", KEY_X, "Clear Rally"],
	"yard_rally": ["Shipyard", KEY_Y, "Rally"],
	"build_Metals": ["Station", KEY_R, "Metal Refinery"],
	"build_Organics": ["Station", KEY_G, "Farm"],
	"build_Crystals": ["Station", KEY_C, "Crystal Incubator"],
	"build_warehouse": ["Station", KEY_W, "Warehouse"],
	"build_housing": ["Station", KEY_H, "Habitation"],
	"build_pds": ["Station", KEY_P, "PDS"],
	"build_yard": ["Station", KEY_X, "Shipyard"],
	"station_port_1": ["Station", KEY_Z, "Select Shipyards"],
	"station_trade": ["Station", KEY_T, "Trade"],
	"fleet_build_depot": ["Construction Build", KEY_F, "Build Resource Depot"],
	"fleet_build_cannon": ["Construction Build", KEY_I, "Build Defensive Laser"],
	"fleet_build_wall": ["Construction Build", KEY_Z, "Build Wall"],
	"constructor_build_return": ["Construction Build", KEY_ESCAPE, "Return"],
	"trade_return": ["Station Trade", KEY_ESCAPE, "Return"],
	"field_enabled": ["Asteroid Field", KEY_G, "Mining"],
	"field_Metals": ["Asteroid Field", KEY_M, "Metals"],
	"field_Crystals": ["Asteroid Field", KEY_C, "Crystals"],
	"planet_build_Metals": ["Planet", KEY_R, "Metal Refinery"],
	"planet_build_Organics": ["Planet", KEY_G, "Farm"],
	"planet_build_Crystals": ["Planet", KEY_C, "Crystal Incubator"],
	"planet_build_habitation": ["Planet", KEY_H, "Habitation"],
	"planet_build_pds": ["Planet", KEY_P, "PDS"],
	"colonize": ["Neutral System", KEY_C, "Colonize"],
}
# Navigation is a view of existing binding IDs, never a second binding registry.
const EDITOR_CATEGORIES = {
	"Global": "General",
	"Fighter": "fighter",
	"Scout": "scout",
	"Cruiser": "cruiser",
	"Destroyer": "destroyer",
	"Railgun Ship": "railgun_ship",
	"Harvester": "miner",
	"Freighter": "ship",
	"Colony Ship": "colony_ship",
	"Science Vessel": "science_ship",
	"Construction Ship": "construction_ship",
	"Space Station": "Station",
	"Shipyard": "Shipyard",
	"Planet": "Planet",
	"Warp Gate": "warp_gate",
	"Asteroid Field": "Asteroid Field",
	"Neutral System": "Neutral System",
}
const EDITOR_AUTOCAST = {
	"fleet_auto_explore": "explore", "fleet_auto_wander": "wander",
	"fleet_auto_mine": "mine_metal", "fleet_auto_mine_crystal": "mine_crystal", "fleet_auto_salvage": "salvage",
	"fleet_auto_repair": "repair", "fleet_auto_trade": "trade", "fleet_auto_logistics": "logistics",
	"fleet_collect": "collect", "fleet_auto_retreat": "retreat", "fleet_auto_research": "research",
}

static func editor_applies(category: String, id: String) -> bool:
	var kind: String = str(EDITOR_CATEGORIES.get(category, ""))
	var scope: String = str(DEFINITIONS[id][0])
	if kind == scope:
		return true
	if kind == "Station":
		return scope == "Station Trade"
	if kind == "construction_ship" and scope == "Construction Build":
		return true
	if kind == "warp_gate":
		return id == "fleet_transform"
	if scope != "Fleet" or not ECONOMY.SHIP_KINDS.has(kind):
		return false
	var hull: Dictionary = {"kind": kind}
	if EDITOR_AUTOCAST.has(id):
		return ECONOMY.supports_autocast(hull, str(EDITOR_AUTOCAST[id]))
	match id:
		"fleet_move", "fleet_stop", "fleet_hold", "fleet_direct_control", "fleet_armada": return true
		"fleet_patrol", "fleet_guard": return kind in ECONOMY.MILITARY_KINDS
		"fleet_attack": return ECONOMY.armed(hull)
		"fleet_load", "fleet_unload": return ECONOMY.supports_autocast(hull, "salvage") or kind == "construction_ship"
		"fleet_repair": return ECONOMY.supports_autocast(hull, "repair")
		"fleet_deliver_farm": return kind == "colony_ship"
		"fleet_transform": return kind in ["colony_ship", "science_ship"]
		"fleet_scan": return kind == "science_ship"
		"fleet_build", "fleet_cancel_site", "fleet_upgrade_cannon": return kind == "construction_ship"
	return false

static func editor_shared_categories(id: String) -> Array[String]:
	var categories: Array[String] = []
	for category in EDITOR_CATEGORIES:
		if editor_applies(str(category), id):
			categories.append(str(category))
	return categories

static func editor_title(category: String, id: String) -> String:
	if id == "fleet_transform":
		if category == "Science Vessel":
			return "Deploy Warp Gate"
		if category == "Warp Gate":
			return "Cycle link destination"
	match id:
		"fleet_guard": return "Guard sector"
		"fleet_scan": return "Scan"
		"fleet_deliver_farm": return "Deliver Food"
	return str(DEFINITIONS[id][2])

var entries: Dictionary = {}
var overrides: Dictionary = {}
var _buttons_by_key: Dictionary = {}

func _init() -> void:
	for id in DEFINITIONS:
		var definition: Array = DEFINITIONS[id]
		entries[id] = {"scope": definition[0], "default": definition[1], "title": definition[2]}

func register(button: Button, id: String) -> void:
	assert(entries.has(id))
	var label := Label.new()
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	label.add_theme_font_size_override("font_size", 13)
	label.add_theme_color_override("font_color", Color("#e3f3ff"))
	label.add_theme_color_override("font_outline_color", Color("#101b29"))
	label.add_theme_constant_override("outline_size", 3)
	button.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	label.offset_left = -34.0
	label.offset_right = -2.0
	label.offset_top = 0.0
	label.offset_bottom = 18.0
	entries[id]["button"] = button
	entries[id]["badge"] = label

func value(id: String, candidate: Dictionary) -> int:
	return int(candidate.get(id, entries[id]["default"]))

func key_name(key: int) -> String:
	if key == (KEY_MASK_CTRL | KEY_D):
		return "Ctrl+D"
	return "Esc" if key == KEY_ESCAPE else OS.get_keycode_string(key)

func conflict(id: String, key: int, candidate: Dictionary) -> String:
	var scope: String = entries[id]["scope"]
	for other in entries:
		if other == id:
			continue
		# Construction ships cannot use Auto-Repair; these two main-card actions never coexist.
		if (id == "fleet_build" and other == "fleet_auto_repair") or (id == "fleet_auto_repair" and other == "fleet_build"):
			continue
		var other_scope: String = entries[other]["scope"]
		if (scope == other_scope or scope == "General" or other_scope == "General") and value(other, candidate) == key:
			return str(entries[other]["title"])
	return ""

func load_overrides(settings: ConfigFile, card_ui: RefCounted) -> void:
	var candidate: Dictionary = {}
	for id in entries:
		var default_key: int = int(entries[id]["default"])
		var key: int = int(settings.get_value("hotkeys", id, default_key))
		if default_key != KEY_ESCAPE and default_key != (KEY_MASK_CTRL | KEY_D) and ((key >= KEY_A and key <= KEY_Z) or (key >= KEY_F1 and key <= KEY_F12)) and key != default_key:
			candidate[id] = key
	for id in candidate.keys():
		if not conflict(id, int(candidate[id]), candidate).is_empty():
			candidate.clear()
			break
	overrides = candidate
	sync_bindings(card_ui)

func sync_bindings(card_ui: RefCounted) -> void:
	_buttons_by_key.clear()
	for id in entries:
		var entry: Dictionary = entries[id]
		if not entry.has("button"):
			continue
		var button: Button = entry["button"]
		var key: int = value(id, overrides)
		var hint: String = key_name(key)
		var old: String = str(button.get_meta("hotkey", ""))
		if not old.is_empty():
			card_ui.set_hint(button, card_ui.hint(button).replace("\n[" + old + "]", "").replace(" [" + old + "]", ""))
			if card_ui.hint(button) == "[" + old + "]":
				card_ui.set_hint(button, "")
		button.set_meta("hotkey", hint)
		card_ui.set_hint(button, card_ui.hint(button) + ("\n" if not card_ui.hint(button).is_empty() else "") + "[" + hint + "]")
		var badge: Label = entry["badge"]
		badge.text = hint
		var shortcuts: Array = _buttons_by_key.get(key, [])
		shortcuts.append(button)
		_buttons_by_key[key] = shortcuts

func trigger(key: int) -> bool:
	for candidate in _buttons_by_key.get(key, []):
		var button: Button = candidate
		if is_instance_valid(button) and button.is_visible_in_tree() and not button.disabled:
			button.pressed.emit()
			return true
	return false
