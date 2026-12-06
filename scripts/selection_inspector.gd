extends RefCounted
## Selected entity portrait, weapon readout and multi-ship tile presentation.
## Match owns selection and command dispatch; health colors/queries remain shared.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")

var hull_art: HULL_ART
var health_color: Callable
var shield_fraction: Callable
var weapon_details: Label
var selection_portrait: VBoxContainer
var selection_portrait_art: TextureRect
var selection_portrait_health: Label
var selection_portrait_shield: Label
var selection_grid: GridContainer
var selection_tiles: Dictionary = {}
var selection_icons: Dictionary = {}
var preview_slot: VBoxContainer
var preview_spacer: Control
var preview_viewport: SubViewport
var preview_canvas: Control
var preview_ship: Dictionary = {}
var preview_pose: Dictionary = {}
var preview_texture: Texture2D
var preview_color: Callable
var preview_thrust: float = 0.0
const PORTRAIT_GREEN = Color("#55c88b")
const PORTRAIT_ORANGE = Color("#eaa04c")
const PORTRAIT_RED = Color("#e45b60")
const PORTRAIT_BLUE = Color("#80caff")

func configure(art: HULL_ART, color_query: Callable, shield_query: Callable) -> void:
	hull_art = art
	health_color = color_query
	shield_fraction = shield_query

# One stable type/id ordering drives both the tile grid and command focus.
static func ordered_ships(state: Dictionary, ids: Array[int], primary: int = -1) -> Array:
	var wanted: Dictionary = {}
	for id in ids:
		wanted[id] = true
	if primary >= 0:
		wanted[primary] = true
	var entries: Array = []
	for craft in state.get("ships", []) if not wanted.is_empty() else []:
		if wanted.has(int(craft["id"])):
			entries.append(craft)
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ka: String = str(a["kind"])
		var kb: String = str(b["kind"])
		return int(a["id"]) < int(b["id"]) if ka == kb else ka < kb)
	return entries

static func command_types(state: Dictionary, ids: Array[int], owner: int) -> Array[String]:
	var types: Array[String] = []
	for craft in ordered_ships(state, ids):
		var kind: String = str(craft["kind"])
		if int(craft["owner"]) == owner and kind != "probe" and not ECONOMY.is_static_structure(craft) and not ECONOMY.colony_morphing(craft) and not types.has(kind):
			types.append(kind)
	return types

static func next_type(types: Array[String], current: String, reverse: bool) -> String:
	if types.is_empty():
		return ""
	var index: int = types.find(current)
	if index < 0:
		return types[-1] if reverse else types[0]
	return types[posmod(index + (-1 if reverse else 1), types.size())]

static func preview_target(state: Dictionary, ids: Array[int], primary: int, focused_kind: String, owner: int) -> Dictionary:
	var entries: Array = ordered_ships(state, ids, primary)
	if not focused_kind.is_empty():
		for craft in entries:
			if str(craft["kind"]) == focused_kind and int(craft["owner"]) == owner:
				return craft
		return {}
	for craft in entries:
		if int(craft["id"]) == primary:
			return craft
	return entries[0] if not entries.is_empty() else {}

func build_preview(parent: Container, empire_color: Callable) -> void:
	preview_color = empire_color
	preview_slot = VBoxContainer.new()
	preview_slot.name = "SelectedUnitViewportColumn"
	preview_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview_slot.add_theme_constant_override("separation", 4)
	parent.add_child(preview_slot)
	preview_spacer = Control.new()
	preview_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_slot.add_child(preview_spacer)
	var panel := PanelContainer.new()
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", HUD.surface(HUD.CONSOLE_BACKGROUND, Color("#345570"), 2, 3))
	preview_slot.add_child(panel)
	var container := SubViewportContainer.new()
	container.name = "SelectedUnitViewport"
	container.stretch = true
	container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	container.focus_mode = Control.FOCUS_NONE
	container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(container)
	preview_viewport = SubViewport.new()
	preview_viewport.disable_3d = true
	preview_viewport.gui_disable_input = true
	preview_viewport.render_target_update_mode = SubViewport.UPDATE_WHEN_VISIBLE
	container.add_child(preview_viewport)
	preview_canvas = Control.new()
	preview_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	preview_canvas.clip_contents = true
	preview_canvas.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	preview_viewport.add_child(preview_canvas)
	preview_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	preview_canvas.draw.connect(_draw_preview)
	preview_canvas.resized.connect(preview_canvas.queue_redraw)

func layout_preview(width: float, inset: float) -> void:
	if is_instance_valid(preview_slot):
		preview_slot.custom_minimum_size.x = width
		preview_spacer.custom_minimum_size.y = inset

func refresh_preview(ship: Dictionary) -> void:
	if not is_instance_valid(preview_canvas):
		return
	if int(preview_ship.get("id", -1)) != int(ship.get("id", -1)):
		preview_pose = {}
		preview_thrust = 0.0
	preview_ship = ship
	preview_texture = null
	if not ship.is_empty():
		preview_texture = hull_art.hull_texture(str(ship["kind"]), preview_color.call(int(ship["owner"])), true, int(ship["owner"]))
	preview_canvas.queue_redraw()

func preview_id() -> int:
	return int(preview_ship.get("id", -1))

func refresh_preview_pose(poses: Dictionary, thrust: float) -> void:
	if not is_instance_valid(preview_canvas) or preview_ship.is_empty():
		return
	preview_pose = poses.get(preview_id(), {})
	preview_thrust = thrust
	preview_canvas.queue_redraw()

func _draw_preview() -> void:
	var bounds := Rect2(Vector2.ZERO, preview_canvas.size)
	preview_canvas.draw_rect(bounds, Color("#07131f"))
	for i in range(18):
		var uv := Vector2(float(posmod(i * 137 + 29, 997)), float(posmod(i * 233 + 61, 991))) / Vector2(997.0, 991.0)
		preview_canvas.draw_circle(bounds.size * uv, 0.7, Color("#4f677a"))
	var font: Font = ThemeDB.fallback_font
	if preview_ship.is_empty() or preview_pose.is_empty() or preview_texture == null:
		preview_canvas.draw_string(font, Vector2(0.0, bounds.size.y * 0.5), "No unit", HORIZONTAL_ALIGNMENT_CENTER, bounds.size.x, 12, HUD.MUTED)
		return
	var kind: String = str(preview_ship["kind"])
	var name: String = str(ECONOMY.campaign_unit_definition(preview_ship).get("name", UI_TEXT.ship_kind_name(kind)))
	var direction: Vector2 = preview_pose.get("direction", Vector2.UP)
	var center: Vector2 = bounds.size * Vector2(0.5, 0.52)
	var radius: float = maxf(1.0, minf(bounds.size.x, bounds.size.y - 38.0) * 0.43)
	if preview_thrust > 0.01 and not ECONOMY.is_static_structure(preview_ship):
		var tail: Vector2 = center - direction * radius * 0.65
		preview_canvas.draw_line(tail, tail - direction * radius * clampf(preview_thrust, 0.05, 0.65), Color("#64c9ff"), 2.0, true)
	var shield: float = shield_fraction.call(preview_ship)
	if shield > 0.0:
		preview_canvas.draw_arc(center, radius * 0.95, 0.0, TAU, 48, Color(0.35, 0.72, 1.0, 0.18 + 0.42 * shield), 1.0, true)
	preview_canvas.draw_set_transform(center, direction.angle() + HULL_ART.sprite_heading_offset(kind))
	preview_canvas.draw_texture_rect(preview_texture, Rect2(-Vector2.ONE * radius, Vector2.ONE * radius * 2.0), false)
	preview_canvas.draw_set_transform(Vector2.ZERO)
	preview_canvas.draw_string(font, Vector2(2.0, 14.0), name, HORIZONTAL_ALIGNMENT_CENTER, maxf(0.0, bounds.size.x - 4.0), 12, Color.WHITE)
	var maximum: float = ECONOMY.hull_max_hp(preview_ship)
	var hp: float = float(preview_ship.get("hp", maximum))
	var ratio: float = clampf(hp / maxf(1.0, maximum), 0.0, 1.0)
	var bar := Rect2(Vector2(7.0, bounds.size.y - 10.0), Vector2(maxf(0.0, bounds.size.x - 14.0), 3.0))
	preview_canvas.draw_rect(bar, Color("#203545"))
	preview_canvas.draw_rect(Rect2(bar.position, Vector2(bar.size.x * ratio, bar.size.y)), damage_text_color(ratio))

func build_tiles(ship_overview: VBoxContainer) -> void:
	selection_grid = GridContainer.new()
	selection_grid.columns = 6
	selection_grid.add_theme_constant_override("h_separation", 3)
	selection_grid.add_theme_constant_override("v_separation", 3)
	ship_overview.add_child(selection_grid)

func build_weapons(overview: VBoxContainer, label_factory: Callable) -> void:
	weapon_details = label_factory.call("", 12)
	overview.add_child(weapon_details)
	weapon_details.hide()

func layout(console_center: Control, building_group_grid: GridContainer) -> void:
	if is_instance_valid(selection_grid):
		selection_grid.columns = maxi(1, floori(maxf(38.0, console_center.size.x - 20.0) / 41.0))
		building_group_grid.columns = selection_grid.columns
	if is_instance_valid(selection_portrait):
		var portrait_width: float = clampf(floorf(console_center.size.x * 0.22), 70.0, 108.0)
		selection_portrait.custom_minimum_size.x = portrait_width
		selection_portrait_art.custom_minimum_size.y = minf(portrait_width, 90.0)

func build_portrait(parent: Container, label_factory: Callable, focus_selection: Callable) -> void:
	selection_portrait = VBoxContainer.new()
	selection_portrait.custom_minimum_size.x = 90.0
	selection_portrait.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	selection_portrait.add_theme_constant_override("separation", 1)
	parent.add_child(selection_portrait)
	selection_portrait_art = TextureRect.new()
	selection_portrait_art.custom_minimum_size.y = 90.0
	selection_portrait_art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	selection_portrait_art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	selection_portrait_art.mouse_filter = Control.MOUSE_FILTER_STOP
	selection_portrait_art.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT and event.pressed and event.double_click:
			focus_selection.call()
			selection_portrait_art.accept_event())
	selection_portrait.add_child(selection_portrait_art)
	selection_portrait_health = label_factory.call("", 12)
	selection_portrait_health.autowrap_mode = TextServer.AUTOWRAP_OFF
	selection_portrait_health.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selection_portrait.add_child(selection_portrait_health)
	selection_portrait_shield = label_factory.call("", 11)
	selection_portrait_shield.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	selection_portrait_shield.add_theme_color_override("font_color", Color("#80caff"))
	selection_portrait.add_child(selection_portrait_shield)
	selection_portrait.move_child(selection_portrait_shield, selection_portrait_health.get_index())
	selection_portrait_shield.hide()
	selection_portrait.hide()

func refresh_portrait(ship: Dictionary, system: Dictionary, body_selected: bool, yard_selected: bool, grouped: bool, selection_count: int, selected_yard: int, selected_body: int, building_selection_kind: String) -> void:
	var kind: String = ""
	var hp: float = 0.0
	var maximum: float = 0.0
	var effect: float = 0.0
	if not ship.is_empty() and selection_count <= 1:
		kind = str(ship["kind"])
		maximum = ECONOMY.hull_max_hp(ship)
		hp = float(ship.get("hp", maximum))
		effect = float(ship.get("territory_regen", 0.0))
	elif not grouped and not system.is_empty():
		if yard_selected:
			var yard: Dictionary = system["yards"][selected_yard]
			kind = "shipyard"
			maximum = ECONOMY.YARD_HP * int(yard["level"])
			hp = float(yard.get("hp", maximum))
			effect = float(yard.get("territory_regen", 0.0))
		elif body_selected:
			var battery: Dictionary = system.get("pds", {}).get(selected_body, {})
			kind = "planet" if battery.is_empty() else "pds"
			if not battery.is_empty():
				maximum = ECONOMY.PDS_HP
				hp = float(battery.get("hp", maximum))
				effect = float(battery.get("territory_regen", 0.0))
		elif building_selection_kind == "station" and ECONOMY.has_station(system):
			kind = "station"
			maximum = ECONOMY.station_max_hp(system)
			hp = float(system["station"].get("hp", maximum))
			effect = float(system["station"].get("territory_regen", 0.0))
	selection_portrait.visible = not kind.is_empty()
	if kind.is_empty():
		return
	var fraction: float = clampf(hp / maximum, 0.0, 1.0) if maximum > 0.0 else 1.0
	var tint: Color = damage_text_color(fraction) if maximum > 0.0 else HUD.MUTED
	var owner: int = int(ship.get("owner", system.get("owner", 0)))
	selection_portrait_art.texture = damage_portrait(kind, owner, fraction) if maximum > 0.0 else hull_art.selection_portrait_icon(kind, owner)
	selection_portrait_art.modulate = Color.WHITE if maximum > 0.0 else HUD.MUTED
	selection_portrait_health.visible = maximum > 0.0
	selection_portrait_health.text = "%.0f / %.0f" % [hp, maximum] if maximum > 0.0 else ""
	if effect > 0.0 and hp < maximum:
		selection_portrait_health.text += "\nRepairing +%.0f/s" % effect
	selection_portrait_health.add_theme_color_override("font_color", tint)
	var entity: Dictionary = ship if not ship.is_empty() else (system.get("station", {}) if kind == "station" else {})
	var shield_max: float = float(entity.get("shield_max", 0.0))
	selection_portrait_shield.visible = shield_max > 0.0
	var shield_hp: float = float(entity.get("shield", 0.0))
	selection_portrait_shield.text = "%.0f / %.0f" % [shield_hp, shield_max]
	selection_portrait_shield.add_theme_color_override("font_color", damage_text_color(shield_hp / maxf(1.0, shield_max), true))

func refresh_weapons(ship: Dictionary, system: Dictionary, body_selected: bool, yard_selected: bool, grouped: bool, selection_count: int, selected_body: int, building_selection_kind: String, ship_overview: VBoxContainer, ship_detail: Control, body_status: Label, planet_overview: VBoxContainer) -> void:
	var details: String = ""
	var parent: Control = weapon_details.get_parent()
	var at: int = -1
	if not grouped:
		if not ship.is_empty() and selection_count == 1:
			parent = ship_overview
			at = ship_detail.get_index() + 1
			match str(ship["kind"]):
				"cruiser", "destroyer": details = UI_TEXT.capital_weapon_summary(str(ship["kind"]))
				"railgun_ship": details = UI_TEXT.railgun_summary(str(ship["kind"]))
				"scout", "fighter": details = UI_TEXT.blaster_summary(str(ship["kind"]))
				"miner": details = "Mining laser ×2\n%.1f damage each · 1 shot/s (1×) · Range %.0f\n+200%% vs asteroids · %.1f/s nominal" % [ECONOMY.MINER_LASER_DAMAGE / 2.0, ECONOMY.LASER_RANGE, ECONOMY.MINER_RATE]
		elif not system.is_empty() and not yard_selected:
			if body_selected and system.get("pds", {}).has(selected_body):
				parent = body_status.get_parent()
				at = body_status.get_index() + 1
				details = "Planetary defense laser\n%.0f damage · 1 shot/s (1×) · Range %.0f" % [ECONOMY.PDS_DAMAGE, ECONOMY.PDS_RANGE]
			elif not body_selected and building_selection_kind == "station" and ECONOMY.has_station(system):
				parent = planet_overview
				at = 1
				details = "Station lasers ×%d\n%.1f damage each · 1 shot/s (1×) · Range %.0f" % [system["station"].get("weapons", []).size(), ECONOMY.LASER_DAMAGE, ECONOMY.LASER_RANGE]
	if weapon_details.get_parent() != parent:
		weapon_details.reparent(parent, false)
		parent.move_child(weapon_details, at)
	weapon_details.text = details
	weapon_details.visible = not details.is_empty()

# Cosmetic five-region wear approximation from canonical total HP, not part HP.
# Quantize to eleven cached states per hull variant; no image generation per frame.
static func damage_step(fraction: float) -> int:
	return clampi(ceili((1.0 - clampf(fraction, 0.0, 1.0)) * 10.0 - 0.00001), 0, 10)

static func damage_text_color(fraction: float, shield: bool = false) -> Color:
	if shield:
		return PORTRAIT_BLUE
	if fraction <= 0.33:
		return PORTRAIT_RED
	if fraction <= 0.66:
		return PORTRAIT_ORANGE
	return PORTRAIT_GREEN

static func damage_region_color(uv: Vector2, step: int) -> Color:
	# Upper-left, lower-right, core, upper-right, lower-left.
	var region: int = 2
	if absf(uv.x - 0.5) > 0.16:
		if uv.x < 0.5:
			region = 0 if uv.y < 0.5 else 4
		else:
			region = 3 if uv.y < 0.5 else 1
	var orange_at: Array[int] = [1, 3, 5, 7, 9]
	var red_at: Array[int] = [4, 6, 8, 9, 10]
	return PORTRAIT_RED if step >= red_at[region] else (PORTRAIT_ORANGE if step >= orange_at[region] else PORTRAIT_GREEN)

func damage_portrait(kind: String, owner: int, fraction: float) -> Texture2D:
	var step: int = damage_step(fraction)
	var variant: int = hull_art.variant_for(kind, owner)
	var key: String = "%s:%d:%d" % [kind, variant, step]
	if not selection_icons.has(key):
		var image: Image = hull_art.selection_portrait_icon(kind, owner).get_image()
		var extent: float = float(maxi(image.get_width(), image.get_height()))
		if extent > 96.0:
			image.resize(maxi(1, roundi(float(image.get_width()) * 96.0 / extent)), maxi(1, roundi(float(image.get_height()) * 96.0 / extent)), Image.INTERPOLATE_LANCZOS)
		image.convert(Image.FORMAT_RGBA8)
		var size: Vector2 = Vector2(image.get_size())
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var pixel: Color = image.get_pixel(x, y)
				if pixel.a > 0.0:
					var color: Color = damage_region_color((Vector2(x, y) + Vector2(0.5, 0.5)) / size, step)
					image.set_pixel(x, y, Color(color, pixel.a))
		selection_icons[key] = ImageTexture.create_from_image(image)
	return selection_icons[key]

func refresh_tiles(state: Dictionary, selected_units: Array[int], selected_ship_id: int, select_tile: Callable, focused_kind: String, owner: int) -> void:
	var living: Dictionary = {}
	var ordered: Array = ordered_ships(state, selected_units, selected_ship_id)
	for index in range(ordered.size()):
		var craft: Dictionary = ordered[index]
		var id: int = int(craft["id"])
		living[id] = true
		var tile: Button
		if selection_tiles.has(id):
			tile = selection_tiles[id]
		else:
			tile = Button.new()
			style_selection_tile(tile)
			tile.pressed.connect(select_tile.bind(id))
			selection_grid.add_child(tile)
			selection_tiles[id] = tile
		if tile.get_index() != index:
			selection_grid.move_child(tile, index)
		var focused: bool = not focused_kind.is_empty() and str(craft["kind"]) == focused_kind and int(craft["owner"]) == owner
		if not tile.has_meta("command_focused") or bool(tile.get_meta("command_focused")) != focused:
			tile.set_meta("command_focused", focused)
			tile.add_theme_stylebox_override("normal", HUD.surface(HUD.CONSOLE_BACKGROUND, Color.WHITE if focused else PORTRAIT_GREEN, 2, 2))
			tile.add_theme_stylebox_override("hover", HUD.surface(HUD.CONSOLE_BACKGROUND.lightened(0.06), Color.WHITE if focused else PORTRAIT_GREEN.lightened(0.2), 2, 2))
		var maximum: float = ECONOMY.hull_max_hp(craft)
		var hp: float = clampf(float(craft.get("hp", maximum)) / maxf(1.0, maximum), 0.0, 1.0)
		tile.icon = damage_portrait(str(craft["kind"]), int(craft["owner"]), hp)
		var shield_bar: ProgressBar = tile.get_meta("shield_bar")
		var shield: float = shield_fraction.call(craft)
		shield_bar.visible = shield >= 0.0 and shield < 1.0
		shield_bar.value = maxf(0.0, shield)
		tile.tooltip_text = "%s · HP %.0f / %.0f\nCrew: %s" % [UI_TEXT.ship_kind_name(str(craft["kind"])), float(craft.get("hp", maximum)), maximum, UI_TEXT.crew_text(float(craft.get("crew", 0.0)))]
	for id in selection_tiles.keys():
		if not living.has(id):
			var tile: Button = selection_tiles[id]
			selection_grid.remove_child(tile)
			tile.queue_free()
			selection_tiles.erase(id)
	selection_grid.visible = living.size() > 1

static func style_selection_tile(tile: Button) -> void:
	tile.custom_minimum_size = Vector2(38, 38)
	tile.focus_mode = Control.FOCUS_NONE
	tile.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tile.expand_icon = true
	tile.add_theme_constant_override("icon_max_width", 32)
	for color_name in ["icon_normal_color", "icon_hover_color", "icon_pressed_color", "icon_hover_pressed_color", "icon_focus_color", "icon_disabled_color"]:
		tile.add_theme_color_override(color_name, Color.WHITE)
	tile.add_theme_stylebox_override("normal", HUD.surface(HUD.CONSOLE_BACKGROUND, Color("#284661"), 2, 2))
	tile.add_theme_stylebox_override("hover", HUD.surface(HUD.CONSOLE_BACKGROUND.lightened(0.06), HUD.ACCENT, 2, 2))
	tile.add_theme_stylebox_override("pressed", HUD.surface(HUD.CONSOLE_BACKGROUND.lightened(0.10), Color.WHITE, 2, 2))
	var shield := ProgressBar.new()
	shield.show_percentage = false
	shield.max_value = 1.0
	shield.step = 0.0
	shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shield.add_theme_stylebox_override("background", HUD.surface(Color("#203f5c"), Color("#203f5c"), 0, 0))
	shield.add_theme_stylebox_override("fill", HUD.surface(Color("#6fbaff"), Color("#6fbaff"), 0, 0))
	tile.add_child(shield)
	shield.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	shield.offset_top = -4.0
	shield.offset_bottom = -1.0
	shield.hide()
	tile.set_meta("shield_bar", shield)

