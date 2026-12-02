extends RefCounted
## Client-only command registry, key conflicts, badges and dispatch.
## match_settings owns settings persistence and the editor dialog.
# Command metadata is independent of live match controls. Menus and matches
# load and validate the same saved override IDs and default keys.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const SCOPES = ["General", "Fleet", "Shipyard", "Station", "Construction Build", "Station Trade", "Asteroid Field", "Planet", "Neutral System"]
const DEFINITIONS = {
	"stations": ["General", KEY_F1, "Select all stations"],
	"army": ["General", KEY_F2, "Select army (except scouts)"],
	"shipyards": ["General", KEY_F3, "Select all shipyards"],
	"empire": ["General", KEY_F4, "Empire"],
	"focus": ["General", KEY_MASK_CTRL | KEY_F, "Follow / focus selection"],
	"fleet_move": ["Fleet", KEY_M, "Move"],
	"fleet_stance": ["Fleet", KEY_W, "Combat stance"],
	"fleet_disband": ["Fleet", KEY_DELETE, "Disband"],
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
	"fleet_auto_logistics": ["Fleet", KEY_F, "Auto-Logistics"],
	"fleet_auto_repair": ["Fleet", KEY_K, "Auto-Repair"],
	"fleet_auto_mine": ["Fleet", KEY_G, "Auto-Mine Metal"],
	"fleet_auto_mine_crystal": ["Fleet", KEY_I, "Auto-Mine Crystal"],
	"fleet_auto_salvage": ["Fleet", KEY_V, "Auto-Salvage"],
	"fleet_guard": ["Fleet", KEY_U, "Guard sector · return to the chosen point after combat"],
	"fleet_transform": ["Fleet", KEY_J, "Transform into Space Station"],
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
	"yard_upgrade": ["Shipyard", KEY_U, "Upgrade to Medium"],
	"yard_upgrade_large": ["Shipyard", KEY_I, "Upgrade to Large"],
	"yard_station": ["Shipyard", KEY_Z, "Select Space Station"],
	"yard_clear": ["Shipyard", KEY_X, "Clear Rally"],
	"yard_rally": ["Shipyard", KEY_Y, "Rally"],
	"build_Metals": ["Station", KEY_R, "Industry"],
	"build_Food": ["Station", KEY_G, "Farm"],
	"build_Crystals": ["Station", KEY_C, "Incubator"],
	"build_warehouse": ["Station", KEY_W, "Warehouse"],
	"build_housing": ["Station", KEY_H, "Housing"],
	"build_build_cannon": ["Station", KEY_P, "Build Defense Cannon"],
	"build_build_wall": ["Station", KEY_B, "Build Perimeter Wall"],
	"build_build_depot": ["Station", KEY_F, "Build Resource Depot"],
	"build_cancel_site": ["Station", KEY_Y, "Cancel Site"],
	"build_upgrade_cannon": ["Station", KEY_O, "Upgrade Cannon"],
	"build_yard": ["Station", KEY_X, "Shipyard"],
	"station_dyson": ["Station", KEY_D, "Dyson Sphere"],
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
	"planet_build_Metals": ["Planet", KEY_R, "Industry"],
	"planet_build_Food": ["Planet", KEY_G, "Farm"],
	"planet_build_Crystals": ["Planet", KEY_C, "Incubator"],
	"planet_build_habitation": ["Planet", KEY_H, "Housing"],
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
	"Space Station": "Station",
	"Shipyard": "Shipyard",
	"Planet": "Planet",
	"Warp Gate": "warp_gate",
	"Asteroid Field": "Asteroid Field",
	"Neutral System": "Neutral System",
}
const EDITOR_AUTOCAST = {
	"fleet_auto_explore": "explore",
	"fleet_auto_mine": "mine_metal", "fleet_auto_mine_crystal": "mine_crystal", "fleet_auto_salvage": "salvage",
	"fleet_auto_repair": "repair", "fleet_auto_trade": "trade", "fleet_auto_logistics": "logistics",
	"fleet_collect": "collect", "fleet_auto_research": "research",
}

static func editor_applies(category: String, id: String) -> bool:
	var kind: String = str(EDITOR_CATEGORIES.get(category, ""))
	var scope: String = str(DEFINITIONS[id][0])
	if kind == scope:
		return true
	if kind == "Station":
		return scope == "Station Trade"
	if kind == "construction_ship" and scope == "Construction Build":
		return false
	if kind == "warp_gate":
		return id == "fleet_transform"
	if scope != "Fleet" or not ECONOMY.SHIP_KINDS.has(kind):
		return false
	var hull: Dictionary = {"kind": kind}
	if EDITOR_AUTOCAST.has(id):
		return ECONOMY.supports_autocast(hull, str(EDITOR_AUTOCAST[id]))
	match id:
		"fleet_move", "fleet_stop", "fleet_hold", "fleet_armada", "fleet_disband": return true
		"fleet_stance": return ECONOMY.supports_autocast(hull, "aggressive")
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

const GRID_KEYS = [KEY_Q, KEY_W, KEY_E, KEY_R, KEY_A, KEY_S, KEY_D, KEY_F, KEY_Z, KEY_X, KEY_C, KEY_V, KEY_MASK_ALT | KEY_Z, KEY_MASK_ALT | KEY_X, KEY_MASK_ALT | KEY_C, KEY_MASK_ALT | KEY_V]

static func fleet_slots(kind: String, armada: bool, warp_available: bool) -> Dictionary:
	var slots: Dictionary = {}
	if kind == "warp_gate":
		slots["transform"] = 7
	elif kind in ECONOMY.SHIP_KINDS:
		slots = {"move": 0, "stop": 1, "hold": 2, "patrol": 3, "attack": 4}
		var hull: Dictionary = {"kind": kind}
		if armada:
			slots["armada"] = 10
		if (ECONOMY.supports_autocast(hull, "salvage") and kind != "science_ship") or kind == "construction_ship":
			slots["load"] = 5
			slots["unload"] = 6
		if ECONOMY.supports_autocast(hull, "repair"):
			slots["repair"] = 7
			slots["auto_repair"] = 12
		if ECONOMY.supports_autocast(hull, "aggressive"):
			slots["stance"] = 8
		if kind in ECONOMY.MILITARY_KINDS:
			slots["guard"] = 9
		if ECONOMY.supports_autocast(hull, "salvage"):
			slots["auto_salvage"] = 14
		if ECONOMY.supports_autocast(hull, "explore"):
			slots["auto_explore"] = 14
		match kind:
			"construction_ship":
				slots["build"] = 12
				slots["cancel_site"] = 8
				slots["upgrade_cannon"] = 7
			"miner":
				slots["auto_mine_crystal"] = 9
				slots["auto_mine"] = 13
			"ship":
				slots["auto_trade"] = 12
				slots["auto_logistics"] = 13
			"colony_ship":
				slots["transform"] = 7
				slots["deliver_farm"] = 8
			"science_ship":
				slots["scan"] = 5
				slots["collect"] = 13
				slots["auto_research"] = 6
				if warp_available:
					slots["transform"] = 11
		# Use an unused cell without displacing any existing hull ability.
		for index in [13, 11, 8, 7, 9, 5, 6, 12, 14, 10]:
			if not slots.values().has(index):
				slots["disband"] = index
				break
	return slots

static func preview_slots(category: String) -> Dictionary:
	var kind: String = str(EDITOR_CATEGORIES.get(category, ""))
	var slots: Dictionary = {}
	if kind == "Shipyard":
		return {"yard_scout": 0, "yard_fighter": 1, "yard_miner": 2, "yard_ship": 4, "yard_colony_ship": 5, "yard_cruiser": 6, "yard_upgrade": 7, "yard_science_ship": 8, "yard_destroyer": 9, "yard_railgun_ship": 10, "yard_upgrade_large": 11, "yard_station": 12, "yard_clear": 14, "yard_rally": 15}
	if kind == "Station":
		return {"build_Metals": 0, "build_Food": 1, "build_housing": 2, "build_warehouse": 3, "build_build_wall": 4, "build_build_cannon": 5, "build_build_depot": 8, "build_cancel_site": 9, "build_upgrade_cannon": 11, "build_yard": 6, "build_Crystals": 7, "station_dyson": 10, "station_port_1": 12, "station_trade": 14}
	if kind == "Planet":
		return {"planet_build_Metals": 0, "planet_build_Food": 1, "planet_build_habitation": 2, "planet_build_Crystals": 7}
	if kind == "Asteroid Field":
		return {"field_enabled": 12, "field_Metals": 13, "field_Crystals": 14}
	if kind == "Neutral System":
		return {"colonize": 0}
	if kind == "Construction Build":
		return {"fleet_build_depot": 0, "fleet_build_cannon": 1, "fleet_build_wall": 2, "constructor_build_return": 15}
	var layout: Dictionary = fleet_slots(kind, true, true)
	for id in layout:
		var binding: String = "fleet_" + str(id)
		if DEFINITIONS.has(binding):
			slots[binding] = layout[id]
	return slots

var entries: Dictionary = {}
var overrides: Dictionary = {}
var mode: String = "Default"
var profile_name: String = "Default"
var profiles: Dictionary = {}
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
	label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	label.offset_left = 2.0
	label.offset_right = -2.0
	label.offset_top = 1.0
	label.offset_bottom = 15.0
	label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	label.clip_text = true
	button.resized.connect(_fit_badge.bind(button, label))
	entries[id]["button"] = button
	entries[id]["badge"] = label

func _fit_badge(button: Button, label: Label) -> void:
	if not is_instance_valid(button) or not is_instance_valid(label):
		return
	var font: Font = label.get_theme_font("font")
	var points: int = 12
	var width: float = maxf(1.0, button.size.x - 4.0)
	while points > 8 and font.get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width:
		points -= 1
	label.add_theme_font_size_override("font_size", points)

func value(id: String, candidate: Dictionary, base: String = "") -> int:
	if id.begins_with("grid_"):
		return int(candidate.get(id, GRID_KEYS[int(id.trim_prefix("grid_"))]))
	return int(candidate.get(id, entries[id]["default"]))

func key_name(key: int) -> String:
	if key == 0:
		return "Unbound"
	var prefix: String = ""
	if key & KEY_MASK_CTRL:
		prefix += "Ctrl+"
	if key & KEY_MASK_ALT:
		prefix += "Alt+"
	if key & KEY_MASK_SHIFT:
		prefix += "Shift+"
	if key & KEY_MASK_META:
		prefix += "Meta+"
	var plain: int = key & KEY_CODE_MASK
	return prefix + ("Esc" if plain == KEY_ESCAPE else OS.get_keycode_string(plain))

static func chord(event: InputEventKey) -> int:
	var key: int = event.physical_keycode
	if event.ctrl_pressed:
		key |= KEY_MASK_CTRL
	if event.alt_pressed:
		key |= KEY_MASK_ALT
	if event.shift_pressed:
		key |= KEY_MASK_SHIFT
	if event.meta_pressed:
		key |= KEY_MASK_META
	return key

func binding_ids(base: String) -> Array[String]:
	var ids: Array[String] = []
	for id in entries:
		if base != "Grid" or entries[id]["scope"] == "General":
			ids.append(str(id))
	if base == "Grid":
		for i in range(16):
			ids.append("grid_%d" % i)
	return ids

func title_for(id: String) -> String:
	return "Grid row %d, column %d" % [int(id.trim_prefix("grid_")) / 4 + 1, int(id.trim_prefix("grid_")) % 4 + 1] if id.begins_with("grid_") else str(entries[id]["title"])

func valid_key(key: int) -> bool:
	if key == 0:
		return true
	var plain: int = key & KEY_CODE_MASK
	return plain > 0 and plain not in [KEY_ESCAPE, KEY_TAB, KEY_BACKTAB, KEY_SPACE, KEY_LEFT, KEY_RIGHT, KEY_UP, KEY_DOWN, KEY_SHIFT, KEY_CTRL, KEY_ALT, KEY_META, KEY_ENTER, KEY_KP_ENTER] and not (plain >= KEY_0 and plain <= KEY_9)

func conflict_ids(id: String, candidate: Dictionary, base: String) -> Array[String]:
	var conflicts: Array[String] = []
	var key: int = value(id, candidate, base)
	if key == 0 or key == KEY_ESCAPE:
		return conflicts
	var scope: String = "Grid" if id.begins_with("grid_") else str(entries[id]["scope"])
	for other in binding_ids(base):
		if other == id or value(other, candidate, base) != key:
			continue
		var other_scope: String = "Grid" if other.begins_with("grid_") else str(entries[other]["scope"])
		if scope == other_scope or scope == "General" or other_scope == "General":
			conflicts.append(other)
	return conflicts

func conflict(id: String, key: int, candidate: Dictionary) -> String:
	var trial: Dictionary = candidate.duplicate()
	trial[id] = key
	var conflicts: Array[String] = conflict_ids(id, trial, mode)
	return "" if conflicts.is_empty() else title_for(conflicts[0])

func invalid_ids(candidate: Dictionary, base: String) -> Array[String]:
	var bad: Array[String] = []
	for id in binding_ids(base):
		if (value(id, candidate, base) != KEY_ESCAPE and not valid_key(value(id, candidate, base))) or not conflict_ids(id, candidate, base).is_empty():
			bad.append(id)
	return bad

func _sanitize(raw: Dictionary, base: String) -> Dictionary:
	var candidate: Dictionary = {}
	for id in binding_ids(base):
		if not raw.has(id) or value(id, {}, base) == KEY_ESCAPE:
			continue
		var key: int = int(raw[id])
		if valid_key(key):
			candidate[id] = key
	# Keep all valid saved sets, including swapped keys. Repair legacy conflicts individually.
	for id in invalid_ids(candidate, base):
		candidate.erase(id)
	for id in invalid_ids(candidate, base):
		candidate.erase(id)
	return candidate

func load_overrides(settings: ConfigFile, card_ui: RefCounted) -> void:
	profiles = {}
	if settings.has_section("hotkey_profiles"):
		for name in settings.get_section_keys("hotkey_profiles"):
			var data: Variant = settings.get_value("hotkey_profiles", name)
			if data is Dictionary and data.get("base", "") in ["Default", "Grid"] and data.get("keys", {}) is Dictionary:
				profiles[name] = {"base": data["base"], "keys": _sanitize(data["keys"], data["base"])}
	elif settings.has_section("hotkeys"):
		var legacy: Dictionary = {}
		for id in settings.get_section_keys("hotkeys"):
			legacy[id] = settings.get_value("hotkeys", id)
		var keys: Dictionary = _sanitize(legacy, "Default")
		if not keys.is_empty():
			profiles["Custom"] = {"base": "Default", "keys": keys}
	var chosen: String = str(settings.get_value("hotkey_preferences", "active", "Custom" if profiles.has("Custom") else "Default"))
	if chosen not in ["Default", "Grid"] and not profiles.has(chosen):
		chosen = "Default"
	select_profile(chosen, card_ui)

func select_profile(name: String, card_ui: RefCounted) -> void:
	profile_name = name
	var data: Dictionary = profiles.get(name, {"base": name, "keys": {}})
	mode = str(data["base"])
	overrides = data["keys"].duplicate()
	sync_bindings(card_ui)

func _grid_index(button: Button) -> int:
	var cell: Node = button
	var parent: Node = cell.get_parent()
	while parent != null and not parent is GridContainer:
		cell = parent
		parent = cell.get_parent()
	if not parent is GridContainer or parent.columns != 4:
		return -1
	var index: int = 0
	for child in parent.get_children():
		if child == cell:
			return index if index < 16 else -1
		if child is Control and child.visible:
			index += 1
	return -1

func effective_key(id: String, button: Button) -> int:
	if mode == "Grid" and entries[id]["scope"] != "General":
		var index: int = _grid_index(button)
		if index >= 0:
			return value("grid_%d" % index, overrides)
	return value(id, overrides)

func sync_bindings(card_ui: RefCounted) -> void:
	_buttons_by_key.clear()
	for id in entries:
		var entry: Dictionary = entries[id]
		if not entry.has("button"):
			continue
		var button: Button = entry["button"]
		if not is_instance_valid(button):
			continue
		var key: int = effective_key(id, button)
		var hint: String = key_name(key)
		var old: String = str(button.get_meta("hotkey", ""))
		if old != hint:
			if not old.is_empty():
				card_ui.set_hint(button, card_ui.hint(button).replace("\n[" + old + "]", "").replace(" [" + old + "]", ""))
			button.set_meta("hotkey", hint)
			card_ui.set_hint(button, card_ui.hint(button) + ("\n" if not card_ui.hint(button).is_empty() else "") + "[" + hint + "]")
		var badge: Label = entry["badge"]
		var badge_text: String = "" if key == 0 else hint
		if badge.text != badge_text:
			badge.text = badge_text
			_fit_badge(button, badge)
		if key == 0:
			continue
		var shortcuts: Array = _buttons_by_key.get(key, [])
		shortcuts.append(button)
		_buttons_by_key[key] = shortcuts

func trigger(key: int) -> bool:
	# Resolve current physical positions, not stale cached layouts.
	for id in entries:
		var button: Button = entries[id].get("button")
		if not is_instance_valid(button) or not button.is_visible_in_tree() or button.disabled:
			continue
		if effective_key(id, button) == key or (key == KEY_ESCAPE and int(entries[id]["default"]) == KEY_ESCAPE):
			button.pressed.emit()
			return true
	return false
