extends RefCounted
## Local saved preferences and settings/hotkey editor. No simulation state.
const HUD = preload("res://scripts/ui_theme.gd")
const HOTKEYS = preload("res://scripts/command_hotkeys.gd")
const CARD_UI = preload("res://scripts/command_card_ui.gd")

const MUSIC_MIX_GAIN: float = 0.30
const SETTINGS_PATH: String = "user://solarchy_settings.cfg"

var settings := ConfigFile.new()
var master_volume: float = 100.0
var master_muted: bool = false
var music_volume: float = 100.0
var sfx_volume: float = 100.0
var ui_volume: float = 100.0
var music_muted: bool = false
var sfx_muted: bool = false
var ui_muted: bool = false
var hotkey_dialog: Window
var hotkey_categories: ItemList
var hotkey_rows: VBoxContainer
var hotkey_heading: Label
var hotkey_scroll: ScrollContainer
var hotkey_status: Label
var hotkey_pickers: Dictionary = {}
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

func configure(music: AudioStreamPlayer, bindings: HOTKEYS, cards: CARD_UI, label_factory: Callable, button_factory: Callable, viewport_query: Callable) -> void:
	background_music = music
	hotkeys = bindings
	command_card_ui = cards
	make_label = label_factory
	make_button = button_factory
	viewport_rect = viewport_query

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
	# Existing profiles used one channel for both effects; inherit it once.
	ui_volume = clampf(float(settings.get_value("audio", "ui", sfx_volume)), 0.0, 100.0)
	ui_muted = bool(settings.get_value("audio", "ui_muted", sfx_muted))

func _audio_volume(channel: String) -> float:
	match channel:
		"Master": return master_volume
		"Music": return music_volume
		"UI": return ui_volume
	return sfx_volume

func _audio_muted(channel: String) -> bool:
	match channel:
		"Master": return master_muted
		"Music": return music_muted
		"UI": return ui_muted
	return sfx_muted

func apply_settings() -> void:
	for bus_name in ["Master", "Music", "SFX", "UI"]:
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

func _save_settings() -> void:
	settings.set_value("audio", "master", master_volume)
	settings.set_value("audio", "master_muted", master_muted)
	settings.set_value("audio", "music", music_volume)
	settings.set_value("audio", "sfx", sfx_volume)
	settings.set_value("audio", "ui", ui_volume)
	settings.set_value("audio", "music_muted", music_muted)
	settings.set_value("audio", "sfx_muted", sfx_muted)
	settings.set_value("audio", "ui_muted", ui_muted)
	settings.set_value("camera", "keyboard_pan", keyboard_pan_percent)
	settings.set_value("camera", "edge_pan", mouse_pan_percent)
	settings.set_value("camera", "wheel_zoom", wheel_zoom_percent)
	if settings.has_section("hotkeys"):
		settings.erase_section("hotkeys")
	for id in hotkeys.overrides:
		settings.set_value("hotkeys", id, hotkeys.overrides[id])
	settings.save(SETTINGS_PATH)
	apply_settings()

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

func build_menu(menu: AcceptDialog, heading: String = "Menu") -> void:
	match_menu = menu
	menu.wrap_controls = false
	var options := VBoxContainer.new()
	options.add_theme_constant_override("separation", 12)
	options.custom_minimum_size.x = 340
	match_menu.add_child(options)
	options.add_child(make_label.call(heading, 20))
	for channel in ["Master", "Music", "SFX", "UI"]:
		var row := HBoxContainer.new()
		options.add_child(row)
		row.add_theme_constant_override("separation", 10)
		var channel_label: Label = make_label.call(channel, 14)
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
		volume.value_changed.connect(_audio_volume_changed.bind(channel))
		mute.toggled.connect(func(value: bool) -> void:
			_set_mute_icon(mute, value)
			_audio_mute_changed(value, channel))
	options.add_child(HSeparator.new())
	_add_camera_setting(options, "Keyboard scroll speed", "keyboard", keyboard_pan_percent, 0.0)
	_add_camera_setting(options, "Mouse edge scroll speed", "edge", mouse_pan_percent, 0.0)
	_add_camera_setting(options, "Mouse wheel zoom speed", "wheel", wheel_zoom_percent, 25.0)
	make_button.call("Hotkeys…", _open_hotkey_editor, options)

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
	slider.value_changed.connect(func(value: float) -> void:
		value_label.text = "%d%%" % roundi(value)
		match kind:
			"keyboard": keyboard_pan_percent = value
			"edge": mouse_pan_percent = value
			"wheel": wheel_zoom_percent = value
		_save_settings())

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
		panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#284661"), 12))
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
		close.text = "Done"
		close.pressed.connect(hotkey_dialog.hide)
		header.add_child(close)
		HUD.action(close)
		var split := HBoxContainer.new()
		split.add_theme_constant_override("separation", 12)
		split.size_flags_vertical = Control.SIZE_EXPAND_FILL
		body.add_child(split)
		hotkey_categories = ItemList.new()
		hotkey_categories.custom_minimum_size.x = 160
		hotkey_categories.size_flags_vertical = Control.SIZE_EXPAND_FILL
		hotkey_categories.auto_height = false
		split.add_child(hotkey_categories)
		var category_names: Array = HOTKEYS.EDITOR_CATEGORIES.keys()
		for category in category_names:
			hotkey_categories.add_item(str(category))
		hotkey_categories.item_selected.connect(_show_hotkey_category)
		var right := VBoxContainer.new()
		right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		split.add_child(right)
		hotkey_heading = make_label.call("", 16)
		right.add_child(hotkey_heading)
		hotkey_scroll = ScrollContainer.new()
		hotkey_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		hotkey_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
		hotkey_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
		right.add_child(hotkey_scroll)
		hotkey_rows = VBoxContainer.new()
		hotkey_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_rows.theme = HUD.compact()
		hotkey_rows.add_theme_constant_override("separation", 3)
		hotkey_scroll.add_child(hotkey_rows)
		var footer := HBoxContainer.new()
		body.add_child(footer)
		hotkey_status = make_label.call("", 12)
		hotkey_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hotkey_status.custom_minimum_size.y = 24
		footer.add_child(hotkey_status)
		var reset := Button.new()
		reset.text = "Reset all"
		reset.pressed.connect(_reset_hotkeys)
		footer.add_child(reset)
		hotkey_categories.select(0)
		_show_hotkey_category(0)
	var available: Vector2 = (viewport_rect.call() as Rect2).size
	hotkey_dialog.popup_centered(Vector2i(maxi(320, mini(850, floori(available.x) - 32)), maxi(240, mini(560, floori(available.y) - 32))))
	_refresh_hotkey_pickers()
	hotkey_status.text = "Changes save automatically."

func _hotkey_window_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		hotkey_dialog.set_input_as_handled()
		hotkey_dialog.hide()

func _show_hotkey_category(index: int) -> void:
	var category: String = str(HOTKEYS.EDITOR_CATEGORIES.keys()[index])
	hotkey_heading.text = category
	for child in hotkey_rows.get_children():
		hotkey_rows.remove_child(child)
		child.queue_free()
	hotkey_pickers.clear()
	hotkey_scroll.scroll_vertical = 0
	if category == "Global":
		var fixed: Label = make_label.call("Fixed: arrow keys, Esc, 0–9 control groups and mouse gestures.", 12)
		hotkey_rows.add_child(fixed)
	var previous_scope: String = ""
	for id in hotkeys.entries:
		if not HOTKEYS.editor_applies(category, str(id)):
			continue
		var entry: Dictionary = hotkeys.entries[id]
		var scope: String = str(entry["scope"])
		if scope != previous_scope and scope in ["Construction Build", "Station Trade"]:
			var heading: Label = make_label.call(scope, 13)
			heading.add_theme_color_override("font_color", HUD.ACCENT)
			hotkey_rows.add_child(heading)
		previous_scope = scope
		var row := HBoxContainer.new()
		hotkey_rows.add_child(row)
		var caption: Label = make_label.call(HOTKEYS.editor_title(category, str(id)), 13)
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		caption.tooltip_text = str(entry["title"])
		row.add_child(caption)
		var shared: Array[String] = HOTKEYS.editor_shared_categories(str(id))
		if shared.size() > 1:
			var link: Label = make_label.call("Shared · %d" % shared.size(), 11)
			link.autowrap_mode = TextServer.AUTOWRAP_OFF
			link.add_theme_color_override("font_color", HUD.ACCENT)
			link.mouse_filter = Control.MOUSE_FILTER_STOP
			link.tooltip_text = "Changing this key also affects:\n" + "\n".join(shared)
			row.add_child(link)
		var picker := OptionButton.new()
		picker.custom_minimum_size.x = 86
		var default_key: int = int(entry["default"])
		if default_key == (KEY_MASK_CTRL | KEY_D):
			picker.add_item("Ctrl+D (fixed)", default_key)
			picker.custom_minimum_size.x = 125
			picker.disabled = true
		elif default_key == KEY_ESCAPE:
			picker.add_item("Esc (fixed)", KEY_ESCAPE)
			picker.disabled = true
		else:
			for key in range(KEY_A, KEY_Z + 1):
				picker.add_item(hotkeys.key_name(key), key)
			for key in range(KEY_F1, KEY_F12 + 1):
				picker.add_item(hotkeys.key_name(key), key)
		row.add_child(picker)
		hotkey_pickers[id] = picker
		picker.item_selected.connect(_hotkey_changed.bind(str(id), picker))
	_refresh_hotkey_pickers()

func _refresh_hotkey_pickers() -> void:
	for id in hotkey_pickers:
		var picker: OptionButton = hotkey_pickers[id]
		var index: int = picker.get_item_index(hotkeys.value(id, hotkeys.overrides))
		if index >= 0:
			picker.select(index)

func _hotkey_changed(index: int, id: String, picker: OptionButton) -> void:
	var key: int = picker.get_item_id(index)
	var conflict: String = hotkeys.conflict(id, key, hotkeys.overrides)
	if not conflict.is_empty():
		hotkey_status.text = "%s is already assigned to %s." % [hotkeys.key_name(key), conflict]
		_refresh_hotkey_pickers()
		return
	if key == int(hotkeys.entries[id]["default"]):
		hotkeys.overrides.erase(id)
	else:
		hotkeys.overrides[id] = key
	hotkeys.sync_bindings(command_card_ui)
	_save_settings()
	hotkey_status.text = "Saved."

func _reset_hotkeys() -> void:
	hotkeys.overrides.clear()
	hotkeys.sync_bindings(command_card_ui)
	_refresh_hotkey_pickers()
	_save_settings()
	hotkey_status.text = "Default hotkeys restored."

func _set_mute_icon(button: Button, muted: bool) -> void:
	var speaker: String = '<path d="M4 12H10L17 6V26L10 20H4Z"/>'
	button.icon = HUD.command_icon(speaker + ('<path d="M4 29L29 4"/>' if muted else '<path d="M21 11Q27 16 21 21M25 7Q32 16 25 25"/>'))
	command_card_ui.set_hint(button, "Unmute" if muted else "Mute")
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 24)

func _audio_volume_changed(value: float, channel: String) -> void:
	match channel:
		"Master": master_volume = value
		"Music": music_volume = value
		"SFX": sfx_volume = value
		"UI": ui_volume = value
	_save_settings()

func _audio_mute_changed(value: bool, channel: String) -> void:
	match channel:
		"Master": master_muted = value
		"Music": music_muted = value
		"SFX": sfx_muted = value
		"UI": ui_muted = value
	_save_settings()

