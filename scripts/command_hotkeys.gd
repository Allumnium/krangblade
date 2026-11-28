extends RefCounted
## Client-only command registry, key conflicts, badges and dispatch.
## match_settings owns settings persistence and the editor dialog.
# Command metadata is independent of live match controls. Menus and matches
# load and validate the same saved override IDs and default keys.
const SCOPES = ["General", "Fleet", "Shipyard", "Station", "Construction Build", "Station Trade", "Asteroid Field", "Planet", "Neutral System"]
const DEFINITIONS = {
	"stations": ["General", KEY_F1, "Select all stations"],
	"army": ["General", KEY_F2, "Select all army"],
	"shipyards": ["General", KEY_F3, "Select all shipyards"],
	"empire": ["General", KEY_F4, "Empire"],
	"focus": ["General", KEY_F, "Focus selection"],
	"fleet_move": ["Fleet", KEY_M, "Move"],
	"fleet_stop": ["Fleet", KEY_S, "Stop"],
	"fleet_hold": ["Fleet", KEY_H, "Hold Position"],
	"fleet_patrol": ["Fleet", KEY_P, "Patrol"],
	"fleet_attack": ["Fleet", KEY_A, "Attack Move"],
	"fleet_load": ["Fleet", KEY_L, "Load Cargo"],
	"fleet_unload": ["Fleet", KEY_D, "Drop Cargo"],
	"fleet_repair": ["Fleet", KEY_R, "Repair target"],
	"fleet_deliver_farm": ["Fleet", KEY_E, "Deliver Organics to nearest station"],
	"fleet_collect": ["Fleet", KEY_C, "Collect Antimatter"],
	"fleet_auto_farm": ["Fleet", KEY_N, "Auto-Farm"],
	"fleet_auto_trade": ["Fleet", KEY_T, "Auto-Trade"],
	"fleet_auto_repair": ["Fleet", KEY_B, "Auto-Repair"],
	"fleet_auto_mine": ["Fleet", KEY_G, "Auto-Mine"],
	"fleet_auto_salvage": ["Fleet", KEY_V, "Auto-Salvage"],
	"fleet_auto_wander": ["Fleet", KEY_W, "Wander"],
	"fleet_guard": ["Fleet", KEY_U, "Guard sector · return to the chosen point after combat"],
	"fleet_transform": ["Fleet", KEY_J, "Transform into Space Station"],
	"fleet_auto_retreat": ["Fleet", KEY_K, "Auto-Retreat"],
	"fleet_auto_explore": ["Fleet", KEY_X, "Explore"],
	"fleet_scan": ["Fleet", KEY_Q, "Scan · launch a cloaked reconnaissance probe"],
	"fleet_build": ["Fleet", KEY_B, "Build static structures"],
	"fleet_cancel_site": ["Fleet", KEY_Y, "Cancel unfinished construction"],
	"fleet_upgrade_cannon": ["Fleet", KEY_O, "Upgrade completed Defense Cannon"],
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
	"station_plating": ["Station", KEY_V, "Plating"],
	"station_matrix": ["Station", KEY_L, "Lasers"],
	"station_port_1": ["Station", KEY_Z, "Select Shipyards"],
	"station_trade": ["Station", KEY_T, "Trade"],
	"fleet_build_depot": ["Construction Build", KEY_F, "Build Resource Depot"],
	"fleet_build_cannon": ["Construction Build", KEY_I, "Build Defense Cannon"],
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
		if default_key != KEY_ESCAPE and ((key >= KEY_A and key <= KEY_Z) or (key >= KEY_F1 and key <= KEY_F12)) and key != default_key:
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
