extends RefCounted
## Local saved preferences and settings/hotkey editor. No simulation state.
const HUD = preload("res://scripts/ui_theme.gd")
const HOTKEYS = preload("res://scripts/command_hotkeys.gd")
const CARD_UI = preload("res://scripts/command_card_ui.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
var preview_art := HULL_ART.new()

const MUSIC_MIX_GAIN: float = 0.075
const SETTINGS_PATH: String = "user://solarchy_settings.cfg"

var settings := ConfigFile.new()
var master_volume: float = 100.0
var master_muted: bool = false
var music_volume: float = 100.0
var sfx_volume: float = 100.0
var music_muted: bool = false
var sfx_muted: bool = false
var voices_volume: float = 70.0
var voices_muted: bool = false
var hotkey_dialog: Window
var hotkey_categories: ItemList
var hotkey_rows: VBoxContainer
var hotkey_heading: Label
var hotkey_scroll: ScrollContainer
var hotkey_status: Label
var hotkey_profile_caption: Label
var hotkey_pickers: Dictionary = {}
var hotkey_badges: Dictionary = {}
var hotkey_profile_picker: OptionButton
var hotkey_profile_name: LineEdit
var hotkey_save: Button
var draft_keys: Dictionary = {}
var draft_base: String = "Default"
var draft_source: String = "Default"
var draft_source_keys: Dictionary = {}
const UNDEFINED_PROFILE: String = "Undefined"
var capture_id: String = ""
var keyboard_pan_percent: float = 100.0
var mouse_pan_percent: float = 100.0
var wheel_zoom_percent: float = 100.0

var hotkeys: HOTKEYS
var command_card_ui: CARD_UI
var background_music: AudioStreamPlayer
var match_menu: AcceptDialog
var make_label: Callable
var make_button: Callable
var viewport_rect: Callable
var play_confirmation: Callable

func configure(music: AudioStreamPlayer, bindings: HOTKEYS, cards: CARD_UI, label_factory: Callable, button_factory: Callable, viewport_query: Callable, confirmation: Callable) -> void:
	background_music = music
	hotkeys = bindings
	command_card_ui = cards
	make_label = label_factory
	make_button = button_factory
	viewport_rect = viewport_query
	play_confirmation = confirmation

func load_settings() -> void:
	settings.load(SETTINGS_PATH)
	# Ignore obsolete scaling preferences from earlier releases.
	if settings.has_section_key("interface", "scale"):
		settings.erase_section_key("interface", "scale")
	_read_audio_settings()
	keyboard_pan_percent = clampf(float(settings.get_value("camera", "keyboard_pan", 100.0)), 0.0, 250.0)
	mouse_pan_percent = clampf(float(settings.get_value("camera", "edge_pan", 100.0)), 0.0, 250.0)
	wheel_zoom_percent = clampf(float(settings.get_value("camera", "wheel_zoom", 100.0)), 25.0, 250.0)

func _read_audio_settings() -> void:
	master_volume = clampf(float(settings.get_value("audio", "master", 100.0)), 0.0, 100.0)
	master_muted = bool(settings.get_value("audio", "master_muted", false))
	music_volume = clampf(float(settings.get_value("audio", "music", 100.0)), 0.0, 100.0)
	sfx_volume = clampf(float(settings.get_value("audio", "sfx", 100.0)), 0.0, 100.0)
	music_muted = bool(settings.get_value("audio", "music_muted", false))
	sfx_muted = bool(settings.get_value("audio", "sfx_muted", false))
	voices_volume = clampf(float(settings.get_value("audio", "voices", 70.0)), 0.0, 100.0)
	voices_muted = bool(settings.get_value("audio", "voices_muted", false))

func _audio_volume(channel: String) -> float:
	match channel:
		"Master": return master_volume
		"Music": return music_volume
		"Voices", "Assistant Voice": return voices_volume
	return sfx_volume

func _audio_muted(channel: String) -> bool:
	match channel:
		"Master": return master_muted
		"Music": return music_muted
		"Voices", "Assistant Voice": return voices_muted
	return sfx_muted

func apply_settings() -> void:
	for bus_name in ["Master", "Music", "SFX", "UI", "Voices", "Assistant Voice"]:
		var index: int = AudioServer.get_bus_index(bus_name)
		if index < 0:
			AudioServer.add_bus()
			index = AudioServer.bus_count - 1
			AudioServer.set_bus_name(index, bus_name)
		var volume: float = _audio_volume(bus_name) / 100.0
		if bus_name == "Music":
			volume *= MUSIC_MIX_GAIN
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(0.0001, volume)))
		AudioServer.set_bus_mute(index, _audio_muted(bus_name))
	background_music.bus = "Music"

func _save_settings() -> bool:
	settings.set_value("audio", "master", master_volume)
	settings.set_value("audio", "master_muted", master_muted)
	settings.set_value("audio", "music", music_volume)
	settings.set_value("audio", "sfx", sfx_volume)
	settings.set_value("audio", "music_muted", music_muted)
	settings.set_value("audio", "sfx_muted", sfx_muted)
	settings.set_value("audio", "voices", voices_volume)
	settings.set_value("audio", "voices_muted", voices_muted)
	for key in ["ui", "ui_muted", "assistant", "assistant_muted"]:
		if settings.has_section_key("audio", key):
			settings.erase_section_key("audio", key)
	settings.set_value("camera", "keyboard_pan", keyboard_pan_percent)
	settings.set_value("camera", "edge_pan", mouse_pan_percent)
	settings.set_value("camera", "wheel_zoom", wheel_zoom_percent)
	settings.set_value("hotkey_preferences", "active", hotkeys.profile_name)
	if settings.has_section("hotkey_profiles"):
		settings.erase_section("hotkey_profiles")
	for name in hotkeys.profiles:
		settings.set_value("hotkey_profiles", name, hotkeys.profiles[name])
	if settings.has_section("hotkeys"):
		settings.erase_section("hotkeys")
	var error := settings.save(SETTINGS_PATH)
	if error != OK:
		push_warning("Could not save preferences: %s" % error_string(error))
	apply_settings()
	return error == OK

func _bind_setting_slider(slider: HSlider, update: Callable) -> void:
	var drag := {"active": false, "saved": false}
	slider.drag_started.connect(func() -> void:
		drag.active = true
		drag.saved = false)
	slider.value_changed.connect(func(value: float) -> void:
		update.call(value)
		drag.saved = _save_settings()
		if not drag.active and drag.saved:
			play_confirmation.call())
	slider.drag_ended.connect(func(changed: bool) -> void:
		drag.active = false
		if changed and drag.saved:
			play_confirmation.call())
	slider.visibility_changed.connect(func() -> void: drag.active = false)

func open_menu_popup(menu: AcceptDialog) -> void:
	if menu.visible:
		menu.hide()
		return
	# The first opening and all later openings use the same explicit size.
	# Defer the popup until the newly created controls have laid out.
	var available: Vector2 = (viewport_rect.call() as Rect2).size
	var target := Vector2i(maxi(1, mini(460, floori(available.x) - 32)), maxi(1, mini(500, floori(available.y) - 32)))
	menu.size = target
	menu.call_deferred("popup_centered", target)

func build_menu(menu: AcceptDialog) -> void:
	match_menu = menu
	menu.wrap_controls = false
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	options.custom_minimum_size.x = 340
	match_menu.add_child(options)
	options.add_child(make_label.call("Options", 20))
	var tabs := TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	options.add_child(tabs)
	var audio := VBoxContainer.new()
	audio.name = "Audio"
	audio.add_theme_constant_override("separation", 12)
	tabs.add_child(audio)
	for channel in ["Master", "Music", "SFX", "Voices"]:
		var row := HBoxContainer.new()
		audio.add_child(row)
		row.add_theme_constant_override("separation", 10)
		var channel_label: Label = make_label.call("Effects" if channel == "SFX" else channel, 14)
		channel_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		channel_label.custom_minimum_size.x = 64
		channel_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(channel_label)
		var volume := HSlider.new()
		volume.max_value = 100.0
		volume.step = 1.0
		volume.value = _audio_volume(channel)
		volume.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		volume.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		volume.custom_minimum_size = Vector2(120, 24)
		row.add_child(volume)
		var mute := Button.new()
		mute.toggle_mode = true
		mute.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mute.custom_minimum_size = Vector2(36, 30)
		mute.button_pressed = _audio_muted(channel)
		_set_mute_icon(mute, mute.button_pressed)
		row.add_child(mute)
		_bind_setting_slider(volume, _set_audio_volume.bind(channel))
		mute.toggled.connect(func(value: bool) -> void:
			_set_mute_icon(mute, value)
			_audio_mute_changed(value, channel))
	var controls := VBoxContainer.new()
	controls.name = "Controls"
	controls.add_theme_constant_override("separation", 12)
	tabs.add_child(controls)
	_add_camera_setting(controls, "Keyboard scroll speed", "keyboard", keyboard_pan_percent, 0.0)
	_add_camera_setting(controls, "Mouse edge scroll speed", "edge", mouse_pan_percent, 0.0)
	_add_camera_setting(controls, "Mouse wheel zoom speed", "wheel", wheel_zoom_percent, 25.0)
	make_button.call("Hotkeys…", _open_hotkey_editor, controls)

func _add_camera_setting(parent: Container, title_text: String, kind: String, initial: float, minimum: float) -> void:
	var row := HBoxContainer.new()
	parent.add_child(row)
	var caption: Label = make_label.call(title_text, 13)
	caption.autowrap_mode = TextServer.AUTOWRAP_OFF
	caption.custom_minimum_size.x = 170
	row.add_child(caption)
	var slider := HSlider.new()
	slider.min_value = minimum
	slider.max_value = 250.0
	slider.step = 5.0
	slider.value = initial
	slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	slider.custom_minimum_size = Vector2(100, 24)
	row.add_child(slider)
	var value_label: Label = make_label.call("%d%%" % roundi(initial), 12)
	value_label.custom_minimum_size.x = 45
	value_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	row.add_child(value_label)
	var update := func(value: float) -> void:
		value_label.text = "%d%%" % roundi(value)
		match kind:
			"keyboard": keyboard_pan_percent = value
			"edge": mouse_pan_percent = value
			"wheel": wheel_zoom_percent = value
	_bind_setting_slider(slider, update)

func _open_hotkey_editor() -> void:
	if not is_instance_valid(hotkey_dialog):
		hotkey_dialog = Window.new()
		hotkey_dialog.title = "Hotkeys"
		hotkey_dialog.borderless = true
		hotkey_dialog.theme = match_menu.theme
		hotkey_dialog.transient = true
		hotkey_dialog.exclusive = false
		hotkey_dialog.popup_window = true
		hotkey_dialog.unresizable = true
		hotkey_dialog.wrap_controls = false
		hotkey_dialog.hide()
		match_menu.add_child(hotkey_dialog)
		hotkey_dialog.close_requested.connect(hotkey_dialog.hide)
		hotkey_dialog.window_input.connect(_hotkey_window_input)
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", HUD.panel_box(12, true))
		hotkey_dialog.add_child(panel)
		panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		var body := VBoxContainer.new()
		body.add_theme_constant_override("separation", 8)
		panel.add_child(body)
		var header := HBoxContainer.new()
		body.add_child(header)
		var title_label: Label = make_label.call("Hotkeys", 20)
		title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		header.add_child(title_label)
		var close := Button.new()
		close.text = "Cancel"
		close.pressed.connect(hotkey_dialog.hide)
		header.add_child(close)
		HUD.action(close)
		body.add_child(HSeparator.new())
		var profile_row := HBoxContainer.new()
		profile_row.add_theme_constant_override("separation", 8)
		body.add_child(profile_row)
		var profile_label: Label = make_label.call("Profile", 13)
		profile_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		profile_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		profile_row.add_child(profile_label)
		hotkey_profile_picker = OptionButton.new()
		hotkey_profile_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_profile_picker.fit_to_longest_item = false
		hotkey_profile_picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		hotkey_profile_picker.custom_minimum_size.x = 112
		profile_row.add_child(hotkey_profile_picker)
		hotkey_profile_picker.item_selected.connect(_choose_hotkey_profile)
		hotkey_profile_name = LineEdit.new()
		hotkey_profile_name.placeholder_text = "Save as…"
		hotkey_profile_name.max_length = 48
		hotkey_profile_name.expand_to_text_length = false
		hotkey_profile_name.custom_minimum_size.x = 100
		hotkey_profile_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_profile_name.text_changed.connect(func(_value: String) -> void: _refresh_hotkey_pickers())
		profile_row.add_child(hotkey_profile_name)
		hotkey_profile_caption = make_label.call("", 12)
		hotkey_profile_caption.add_theme_color_override("font_color", HUD.MUTED)
		body.add_child(hotkey_profile_caption)
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 12)
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(split)
		hotkey_categories = ItemList.new()
		hotkey_categories.custom_minimum_size.x = 150
		hotkey_categories.clip_contents = true
		hotkey_categories.add_theme_font_size_override("font_size", 12)
		hotkey_categories.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hotkey_categories.auto_height = false
		split.add_child(hotkey_categories)
		var category_names: Array = HOTKEYS.EDITOR_CATEGORIES.keys()
		for category in category_names:
			hotkey_categories.add_item(str(category))
		hotkey_categories.item_selected.connect(_show_hotkey_category)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.clip_contents = true
		split.add_child(right)
		hotkey_heading = make_label.call("", 16)
		right.add_child(hotkey_heading)
		hotkey_scroll = ScrollContainer.new()
		hotkey_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		hotkey_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_scroll.clip_contents = true
		hotkey_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		hotkey_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(hotkey_scroll)
		hotkey_rows = VBoxContainer.new()
		hotkey_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_rows.theme = HUD.compact(true)
		hotkey_rows.add_theme_constant_override("separation", 3)
		hotkey_scroll.add_child(hotkey_rows)
		body.add_child(HSeparator.new())
		hotkey_status = make_label.call("", 12)
		hotkey_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_status.custom_minimum_size.y = 18
		hotkey_status.autowrap_mode = TextServer.AUTOWRAP_OFF
		hotkey_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		body.add_child(hotkey_status)
		var footer := HBoxContainer.new()
		footer.alignment = BoxContainer.ALIGNMENT_END
		footer.add_theme_constant_override("separation", 8)
		body.add_child(footer)
		var reset := Button.new()
		reset.text = "Reset to preset"
		reset.pressed.connect(_reset_hotkeys)
		footer.add_child(reset)
		hotkey_save = Button.new()
		hotkey_save.text = "Save & use"
		hotkey_save.pressed.connect(_save_hotkey_profile)
		footer.add_child(hotkey_save)
		HUD.action(hotkey_save)
		hotkey_categories.select(0)
	_reload_profile_picker()
	var available: Vector2 = (viewport_rect.call() as Rect2).size
	var target := Vector2i(maxi(1, mini(820, floori(available.x) - 24)), maxi(1, mini(640, floori(available.y) - 24)))
	hotkey_dialog.size = target
	hotkey_dialog.call_deferred("popup_centered", target)
	_refresh_hotkey_pickers()

func _reload_profile_picker() -> void:
	hotkey_profile_picker.clear()
	hotkey_profile_picker.add_item(UNDEFINED_PROFILE)
	hotkey_profile_picker.set_item_disabled(0, true)
	for name in ["Default", "Grid"] + hotkeys.profiles.keys():
		hotkey_profile_picker.add_item(str(name))
		if name == hotkeys.profile_name:
			hotkey_profile_picker.select(hotkey_profile_picker.item_count - 1)
	_choose_hotkey_profile(hotkey_profile_picker.selected)

func _choose_hotkey_profile(index: int) -> void:
	capture_id = ""
	if index <= 0:
		return
	var name: String = hotkey_profile_picker.get_item_text(index)
	draft_source = name
	var data: Dictionary = hotkeys.profiles.get(name, {"base": name, "keys": {}})
	draft_base = str(data["base"])
	draft_keys = data["keys"].duplicate()
	draft_source_keys = draft_keys.duplicate()
	hotkey_profile_caption.text = "Grid · shared position bindings" if draft_base == "Grid" else "Default · individual command bindings"
	hotkey_profile_name.text = "" if name in ["Default", "Grid"] else name
	_show_hotkey_category(hotkey_categories.get_selected_items()[0])

func _hotkey_window_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if capture_id.is_empty():
		if event.keycode == KEY_ESCAPE:
			hotkey_dialog.set_input_as_handled()
			hotkey_dialog.hide()
		return
	hotkey_dialog.set_input_as_handled()
	if event.keycode == KEY_ESCAPE:
		capture_id = ""
		_refresh_hotkey_pickers()
		return
	var plain: int = event.physical_keycode
	if plain in [KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_META]:
		return
	var key: int = 0 if plain == KEY_BACKSPACE else HOTKEYS.chord(event)
	if not hotkeys.valid_key(key):
		hotkey_status.text = "Reserved key. Press another key or Esc to cancel."
		return
	if key == hotkeys.value(capture_id, {}, draft_base):
		draft_keys.erase(capture_id)
	else:
		draft_keys[capture_id] = key
	capture_id = ""
	_refresh_hotkey_pickers()

func _show_hotkey_category(index: int) -> void:
	capture_id = ""
	var category: String = str(HOTKEYS.EDITOR_CATEGORIES.keys()[index])
	hotkey_heading.text = category
	for child in hotkey_rows.get_children():
		hotkey_rows.remove_child(child)
		child.queue_free()
	hotkey_pickers.clear()
	hotkey_badges.clear()
	hotkey_scroll.scroll_vertical = 0
	if category == "Global":
		hotkey_rows.add_child(make_label.call("Fixed: arrows, Esc, Tab, Space and numbered control groups.", 12))
		for id in hotkeys.entries:
			if hotkeys.entries[id]["scope"] == "General":
				_add_binding_tile(hotkey_rows, str(id), str(hotkeys.entries[id]["title"]), false)
	else:
		var preview: Dictionary = HOTKEYS.preview_slots(category)
		var grid := GridContainer.new()
		grid.columns = 4
		grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_theme_constant_override("h_separation", 6)
		grid.add_theme_constant_override("v_separation", 6)
		hotkey_rows.add_child(grid)
		for i in range(16):
			var command: String = ""
			for id in preview:
				if int(preview[id]) == i:
					command = str(id)
					break
			var binding: String = "grid_%d" % i if draft_base == "Grid" else command
			var title: String = _preview_caption(category, command) if not command.is_empty() else ""
			_add_binding_tile(grid, binding, title, true, command)
		if draft_base == "Default":
			for id in hotkeys.entries:
				if HOTKEYS.editor_applies(category, str(id)) and not preview.has(id):
					_add_binding_tile(hotkey_rows, str(id), HOTKEYS.editor_title(category, str(id)), false)
		else:
			hotkey_rows.add_child(make_label.call("Grid keys apply to positions on every command card. Fourth row uses Alt+ZXCV.", 12))
		hotkey_rows.add_child(make_label.call("Preview includes commands unlocked later; actual availability varies.", 12))
	_refresh_hotkey_pickers()

func _preview_icon(command: String) -> Texture2D:
	if command.is_empty():
		return null
	var kind: String = command.trim_prefix("yard_")
	if command.begins_with("yard_") and HOTKEYS.ECONOMY.SHIP_KINDS.has(kind):
		return preview_art.production_icon(kind, HUD.ACCENT)
	if command in ["fleet_auto_mine", "field_Metals"]:
		return HUD.resource_icon("Metals", 32)
	if command in ["fleet_auto_mine_crystal", "field_Crystals"]:
		return HUD.resource_icon("Crystals", 32)
	var icon: String = command.trim_prefix("fleet_").trim_prefix("planet_build_").trim_prefix("build_")
	var overrides: Dictionary = {"fleet_stance": "hold", "fleet_armada": "guard", "fleet_auto_repair": "repair", "fleet_auto_trade": "trade", "fleet_deliver_farm": "unload", "yard_upgrade": "upgrade", "yard_upgrade_large": "upgrade", "yard_station": "select_station", "yard_clear": "clear_rally", "yard_rally": "rally", "station_dyson": "dyson_sphere", "station_port_1": "yard", "station_trade": "trade", "build_housing": "habitation", "constructor_build_return": "return", "trade_return": "return", "field_enabled": "auto_mine", "colonize": "transform"}
	return command_card_ui.icon(str(overrides.get(command, icon)), 40)

func _preview_caption(category: String, command: String) -> String:
	var concise: Dictionary = {"fleet_guard": "Guard", "fleet_scan": "Hack", "fleet_armada": "Armada", "fleet_transform": "Transform", "fleet_deliver_farm": "Deliver Cargo", "fleet_upgrade_cannon": "Upgrade Laser", "fleet_cancel_site": "Cancel Site", "fleet_build": "Build", "fleet_build_depot": "Depot", "fleet_build_cannon": "Defense Laser", "fleet_build_wall": "Wall", "fleet_collect": "Collect", "yard_upgrade": "Upgrade: Medium", "yard_upgrade_large": "Upgrade: Large", "yard_construction_ship": "Constructor", "yard_station": "Station", "yard_clear": "Clear Rally", "station_port_1": "Shipyards", "station_dyson": "Dyson Sphere", "planet_build_pds": "PDS", "fleet_stance": "Stance", "fleet_auto_explore": "Explore"}
	if command == "fleet_transform":
		if category == "Science Vessel":
			return "Warp Gate"
		if category == "Warp Gate":
			return "Cycle Link"
	return str(concise.get(command, HOTKEYS.editor_title(category, command)))

func _tile_style(background: Color, edge: Color) -> StyleBoxFlat:
	return HUD.surface(background, edge, 3, 4)

func _add_binding_tile(parent: Container, id: String, title: String, tile: bool, command: String = "") -> void:
	var button := Button.new()
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size = Vector2(76, 82) if tile else Vector2(100, 32)
	button.clip_contents = true
	button.focus_mode = Control.FOCUS_NONE
	button.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	if tile:
		parent.add_child(button)
		button.set_meta("hotkey_tile", true)
		var art := TextureRect.new()
		art.texture = _preview_icon(command)
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(art)
		art.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		art.offset_left = 12
		art.offset_right = -12
		art.offset_top = 22
		art.offset_bottom = 50
		var caption: Label = make_label.call(title, 11)
		caption.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		caption.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		caption.max_lines_visible = 2
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(caption)
		caption.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
		caption.offset_left = 3
		caption.offset_right = -3
		caption.offset_top = -30
		caption.offset_bottom = -3
		var key_label: Label = make_label.call("", 12)
		key_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		key_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		key_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		key_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		key_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(key_label)
		key_label.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
		key_label.offset_left = 4
		key_label.offset_right = -5
		key_label.offset_top = 2
		key_label.offset_bottom = 20
		if not id.is_empty():
			hotkey_badges[id] = key_label
	else:
		var row := HBoxContainer.new()
		parent.add_child(row)
		var caption: Label = make_label.call(title, 13)
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		button.size_flags_horizontal = Control.SIZE_SHRINK_END
		button.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		row.add_child(button)
	if id.is_empty():
		button.disabled = true
		button.mouse_default_cursor_shape = Control.CURSOR_ARROW
		button.add_theme_stylebox_override("disabled", _tile_style(Color("#0b1520"), Color("#203244")))
		return
	hotkey_pickers[id] = button
	button.set_meta("binding_title", HOTKEYS.editor_title(hotkey_heading.text, command) if not command.is_empty() else hotkeys.title_for(id))
	button.disabled = hotkeys.value(id, {}, draft_base) == KEY_ESCAPE
	button.pressed.connect(func() -> void:
		capture_id = id
		_refresh_hotkey_pickers())

func _sync_draft_profile_picker() -> void:
	var changed: bool = false
	for id in hotkeys.binding_ids(draft_base):
		if hotkeys.value(id, draft_keys, draft_base) != hotkeys.value(id, draft_source_keys, draft_base):
			changed = true
			break
	if changed:
		hotkey_profile_picker.select(0)
		return
	var desired: String = draft_source
	for index in range(1, hotkey_profile_picker.item_count):
		if hotkey_profile_picker.get_item_text(index) == desired:
			hotkey_profile_picker.select(index)
			break

func _refresh_hotkey_pickers() -> void:
	if not is_instance_valid(hotkey_save):
		return
	_sync_draft_profile_picker()
	var bad: Array[String] = hotkeys.invalid_ids(draft_keys, draft_base)
	for id in hotkey_pickers:
		var button: Button = hotkey_pickers[id]
		var display: String = "Press key…" if id == capture_id else hotkeys.key_name(hotkeys.value(id, draft_keys, draft_base))
		if hotkey_badges.has(id):
			(hotkey_badges[id] as Label).text = display
		else:
			button.text = display
		var conflicted: bool = bad.has(id)
		var capturing: bool = id == capture_id
		var edge: Color = Color("#e87979") if conflicted else (HUD.ACCENT if capturing else Color("#36536b"))
		var fill: Color = Color("#381e28") if conflicted else (Color("#1a394b") if capturing else Color("#142638"))
		button.add_theme_stylebox_override("normal", _tile_style(fill, edge))
		button.add_theme_stylebox_override("hover", _tile_style(fill.lightened(0.10), edge.lightened(0.12)))
		button.add_theme_stylebox_override("pressed", _tile_style(fill.lightened(0.16), edge))
		if hotkey_badges.has(id):
			(hotkey_badges[id] as Label).add_theme_color_override("font_color", Color("#ff9a9a") if conflicted else HUD.ACCENT)
		else:
			button.add_theme_color_override("font_color", Color("#ff9a9a") if conflicted else HUD.TEXT)
		var conflicts: Array[String] = hotkeys.conflict_ids(id, draft_keys, draft_base)
		var titles: PackedStringArray = []
		for other in conflicts:
			titles.append(hotkeys.title_for(other))
		button.tooltip_text = str(button.get_meta("binding_title", "")) + "\n" + ("Conflicts with: " + ", ".join(titles) if not titles.is_empty() else "Click, then press a key. Backspace clears.")
	for index in range(hotkey_categories.item_count):
		var category: String = str(HOTKEYS.EDITOR_CATEGORIES.keys()[index])
		var flagged: bool = false
		for id in bad:
			if id.begins_with("grid_"):
				flagged = flagged or category != "Global"
			elif HOTKEYS.editor_applies(category, id):
				flagged = true
		hotkey_categories.set_item_custom_fg_color(index, Color("#ff8585") if flagged else Color.WHITE)
	var name: String = hotkey_profile_name.text.strip_edges()
	var needs_name: bool = (not draft_keys.is_empty() and name.is_empty()) or name.to_lower() in ["default", "grid", "undefined"] or name.length() > 48 or name.contains("=") or name.contains("[") or name.contains("]") or name.contains(";")
	hotkey_save.disabled = not bad.is_empty() or not capture_id.is_empty() or needs_name
	if not capture_id.is_empty():
		hotkey_status.text = "Press any key · Backspace clears · Esc cancels"
	elif not bad.is_empty():
		hotkey_status.text = "%d conflicting bindings · resolve before saving" % bad.size()
	elif needs_name:
		hotkey_status.text = "Enter a valid custom profile name (up to 48 characters)."
	else:
		hotkey_status.text = "Ready to save and use."
	hotkey_status.add_theme_color_override("font_color", Color("#ff9a9a") if not bad.is_empty() else HUD.MUTED)
	hotkey_status.tooltip_text = hotkey_status.text

func _save_hotkey_profile() -> void:
	if not hotkeys.invalid_ids(draft_keys, draft_base).is_empty() or not capture_id.is_empty():
		return
	var name: String = hotkey_profile_name.text.strip_edges()
	if name.is_empty():
		if not draft_keys.is_empty():
			return
		name = draft_base
	elif name.to_lower() in ["default", "grid", "undefined"] or name.length() > 48 or name.contains("=") or name.contains("[") or name.contains("]") or name.contains(";"):
		return
	var changed: bool = name != hotkeys.profile_name
	if name not in ["Default", "Grid"]:
		changed = changed or hotkeys.profiles.get(name) != {"base": draft_base, "keys": draft_keys}
		hotkeys.profiles[name] = {"base": draft_base, "keys": draft_keys.duplicate()}
	hotkeys.select_profile(name, command_card_ui)
	if _save_settings() and changed:
		play_confirmation.call()
	hotkey_dialog.hide()

func _reset_hotkeys() -> void:
	capture_id = ""
	draft_keys.clear()
	_refresh_hotkey_pickers()

func _set_mute_icon(button: Button, muted: bool) -> void:
	var speaker: String = '<path d="M4 12H10L17 6V26L10 20H4Z"/>'
	button.icon = HUD.command_icon(speaker + ('<path d="M4 29L29 4"/>' if muted else '<path d="M21 11Q27 16 21 21M25 7Q32 16 25 25"/>'))
	command_card_ui.set_hint(button, "Unmute" if muted else "Mute")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 24)

func _set_audio_volume(value: float, channel: String) -> void:
	match channel:
		"Master": master_volume = value
		"Music": music_volume = value
		"SFX": sfx_volume = value
		"Voices": voices_volume = value

func _audio_mute_changed(value: bool, channel: String) -> void:
	match channel:
		"Master": master_muted = value
		"Music": music_muted = value
		"SFX": sfx_muted = value
		"Voices": voices_muted = value
	if _save_settings():
		play_confirmation.call()

