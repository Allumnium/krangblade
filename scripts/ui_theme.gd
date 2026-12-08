extends RefCounted
## Shared UI styles; gameplay and network state are not referenced here.
const TEXT := Color("#e2f0ff")
const MUTED := Color("#8ca5be")
const ACCENT := Color("#62cbe8")
const CREDIT_COLOR := Color("#e7c76b")
const CONSOLE_BACKGROUND := Color("#080c12")
const MENU_SURFACE = preload("res://assets/ui/menu_surface.gdshader")
const DISPLAY_FONT = preload("res://assets/fonts/_73A5E77 - Copy.TTF")
const BODY_FONT = preload("res://assets/fonts/Quantico/Quantico-Regular.ttf")
const ITALIC_FONT = preload("res://assets/fonts/Quantico/Quantico-Italic.ttf")
const MENU_BUTTON_FONT = preload("res://assets/fonts/Jersey_20/Jersey20-Regular.ttf")
const MENU_BUTTON_FONT_SIZE: int = 16
const BUTTON_FACE = preload("res://assets/ui/Btn_CharacterMenu_n.png")
const BUTTON_ACTIVE = preload("res://assets/ui/Btn_CharacterMenu_p.png")
const PANEL_FACE = preload("res://assets/ui/Panel_StoreItem.png")
const DIALOG_FACE = preload("res://assets/ui/Popup_GameTips.png")
const SLIDER_KNOB = preload("res://assets/ui/Btn_RandomName_p.png")
const COLORS = {
	"Metals": Color("#c1cedc"), "Food": Color("#8ed779"),
	"Crystals": Color("#c8a2ff"), "Raw antimatter": Color("#f279d7"),
	"GC": CREDIT_COLOR
}
const ICONS = {
	"Metals": preload("res://assets/ui/metals.svg"),
	"Food": preload("res://assets/ui/food.svg"),
	"Crystals": preload("res://assets/ui/crystals.svg"),
	"GC": preload("res://assets/ui/credits.svg")
}

# Rasterize fixed-size resource icons once at their actual HUD dimensions.
# World overlays and scalable portraits still use their original textures.
static var pixel_icons: Dictionary = {}
static var button_focus_styles: Dictionary[Texture2D, StyleBoxTexture] = {}
static var empty_button_focus := StyleBoxEmpty.new()

# Keep stable simulation, network, hotkey and art IDs separate from captions.
static func resource_name(resource: String) -> String:
	return resource

static func resource_icon(resource: String, pixels: int) -> Texture2D:
	var source: Texture2D = ICONS.get(resource)
	if source == null or source.get_width() == pixels:
		return source
	var key: String = "%s:%d" % [resource, pixels]
	if not pixel_icons.has(key):
		var image: Image = source.get_image()
		image.resize(pixels, pixels, Image.INTERPOLATE_LANCZOS)
		pixel_icons[key] = ImageTexture.create_from_image(image)
	return pixel_icons[key]

# Internal markup token, never displayed as a currency abbreviation.
const CREDIT_MARKER: String = "{credit}"
const RESOURCE_MARKERS := {"credit": "GC", "metals": "Metals", "crystals": "Crystals"}

static func add_credit_text(label: RichTextLabel, value: String, pixels: int = 14) -> void:
	var parts: PackedStringArray = value.split(CREDIT_MARKER)
	for i in range(parts.size()):
		if i > 0:
			label.add_image(resource_icon("GC", pixels), pixels, pixels)
		label.add_text(parts[i])

static func add_resource_text(label: RichTextLabel, value: String, pixels: int = 14) -> void:
	var parts := value.split("{")
	label.add_text(parts[0])
	for i in range(1, parts.size()):
		var part: String = parts[i]
		var end: int = part.find("}")
		var resource: String = RESOURCE_MARKERS.get(part.left(end), "") if end >= 0 else ""
		if resource.is_empty():
			label.add_text("{" + part)
		else:
			label.add_image(resource_icon(resource, pixels), pixels, pixels)
			label.add_text(part.substr(end + 1))

static func currency_label(points: int = 14, tint: Color = TEXT) -> RichTextLabel:
	var label := RichTextLabel.new()
	label.fit_content = true
	label.scroll_active = false
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.add_theme_font_size_override("normal_font_size", points)
	label.add_theme_color_override("default_color", tint)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

static func fixed_icon(control: TextureRect, texture: Texture2D, pixels: int) -> void:
	control.texture = texture
	control.custom_minimum_size = Vector2(pixels, pixels)
	control.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	control.stretch_mode = TextureRect.STRETCH_KEEP_CENTERED
	control.size_flags_vertical = Control.SIZE_SHRINK_CENTER

static func surface(bg: Color, edge: Color, margin: int = 8, radius: int = 5) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = bg
	style.border_color = edge
	style.set_border_width_all(1)
	style.set_corner_radius_all(radius)
	style.set_content_margin_all(margin)
	return style

static func _patch(texture: Texture2D, edges: Vector2, padding: int) -> StyleBoxTexture:
	var style := StyleBoxTexture.new()
	style.texture = texture
	for side in [SIDE_LEFT, SIDE_RIGHT]:
		style.set_texture_margin(side, edges.x)
	for side in [SIDE_TOP, SIDE_BOTTOM]:
		style.set_texture_margin(side, edges.y)
	style.set_content_margin_all(padding)
	return style

static func panel_box(padding: int = 10, dialog: bool = false) -> StyleBoxTexture:
	return _patch(DIALOG_FACE if dialog else PANEL_FACE, Vector2(12, 12), padding)

static func _button_box(texture: Texture2D, padding: int, warning: bool = false) -> StyleBoxTexture:
	var style := _patch(texture, Vector2(13, 9) if warning else Vector2(14, 9), padding)
	var gutter := Vector2(3, 3) if warning else Vector2(6, 6)
	style.region_rect = Rect2(gutter, texture.get_size() - gutter * 2.0)
	return style

# Continuous inner bevel of the normal and pressed character-menu faces,
# in source texture coordinates (excluding the decorative detached strokes).
const BUTTON_BEVEL := [Vector2(50, 20), Vector2(367, 20), Vector2(367, 107),
	Vector2(337, 137), Vector2(137, 137), Vector2(126, 147), Vector2(20, 147), Vector2(20, 50)]

static func button_bevel(button: Button) -> PackedVector2Array:
	var box_name := "disabled" if button.disabled else "normal"
	var face := button.get_theme_stylebox(box_name) as StyleBoxTexture
	var path := PackedVector2Array()
	if face == null:
		var flat := button.get_theme_stylebox(box_name) as StyleBoxFlat
		if flat != null:
			var corners := [Vector2.ZERO, Vector2(button.size.x, 0.0), button.size, Vector2(0.0, button.size.y)]
			for corner in range(4):
				var radius := minf(flat.get_corner_radius(corner), minf(button.size.x, button.size.y) * 0.5)
				var toward_center: Vector2 = Vector2.ONE - (corners[corner] / button.size) * 2.0
				var center: Vector2 = corners[corner] + toward_center * radius
				for step in range(5):
					var angle := PI + float(corner) * PI * 0.5 + float(step) * PI / 8.0
					path.append(center + Vector2.from_angle(angle) * radius)
		return path
	var first := Vector2(face.texture_margin_left, face.texture_margin_top)
	var last := Vector2(face.texture_margin_right, face.texture_margin_bottom)
	var source := face.region_rect.size
	var import_scale := face.texture.get_size() / Vector2(388.0, 168.0)
	for index in range(BUTTON_BEVEL.size()):
		var point: Vector2 = BUTTON_BEVEL[index] * import_scale - face.region_rect.position
		var delta: Vector2 = (BUTTON_BEVEL[(index + 1) % BUTTON_BEVEL.size()] - BUTTON_BEVEL[index]) * import_scale
		var stops: Array[float] = [0.0]
		for axis in range(2):
			if not is_zero_approx(delta[axis]):
				for seam: float in [first[axis], source[axis] - last[axis]]:
					var t: float = (seam - point[axis]) / delta[axis]
					if t > 0.0 and t < 1.0:
						stops.append(t)
		stops.sort()
		for t in stops:
			var offset := point + delta * t
			path.append(Vector2(
				_nine_slice_coordinate(offset.x, source.x, button.size.x, first.x, last.x),
				_nine_slice_coordinate(offset.y, source.y, button.size.y, first.y, last.y)))
	return path

static func _nine_slice_coordinate(value: float, source: float, target: float, first: float, last: float) -> float:
	if value <= first:
		return value
	if value >= source - last:
		return target - (source - value)
	return first + (value - first) * maxf(0.0, target - first - last) / (source - first - last)

static func _button_focus(face: StyleBoxTexture) -> StyleBoxTexture:
	if not button_focus_styles.has(face.texture):
		var source := face.texture.get_image().get_region(Rect2i(face.region_rect))
		var bounds := Rect2i(Vector2i.ZERO, source.get_size())
		var outline := Image.create_empty(bounds.size.x, bounds.size.y, false, Image.FORMAT_RGBA8)
		# Trace the opaque face, not the soft glow baked into the artwork.
		var samples := [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN,
			Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1), Vector2i(1, 1)]
		for y in range(bounds.size.y):
			for x in range(bounds.size.x):
				var point := Vector2i(x, y)
				if source.get_pixelv(point).a < 0.5:
					continue
				for offset: Vector2i in samples:
					var sample := point + offset
					if not bounds.has_point(sample) or source.get_pixelv(sample).a < 0.5:
						outline.set_pixelv(point, Color.WHITE)
						break
		var style: StyleBoxTexture = face.duplicate()
		style.texture = ImageTexture.create_from_image(outline)
		style.region_rect = Rect2(bounds)
		style.modulate_color = Color("#a1edffd9")
		style.set_content_margin_all(0)
		button_focus_styles[face.texture] = style
	return button_focus_styles[face.texture]

static func warning_dialog(dialog: ConfirmationDialog) -> void:
	dialog.transparent_bg = true
	dialog.theme_type_variation = &"WarningDialog"
	var button := dialog.get_ok_button()
	var normal := _button_box(preload("res://assets/ui/Btn_Rectangle01Red_n.png"), 8, true)
	var active := _button_box(preload("res://assets/ui/Btn_Rectangle01Red_p.png"), 8, true)
	button.add_theme_stylebox_override("normal", normal)
	button.add_theme_stylebox_override("hover", active)
	button.add_theme_stylebox_override("pressed", active)
	button.add_theme_stylebox_override("hover_pressed", active)
	button.add_theme_stylebox_override("focus", _button_focus(normal))

static func _bar(texture: Texture2D, tint: Color = Color.WHITE) -> StyleBoxTexture:
	var style := _patch(texture, Vector2(5, 1), 0)
	style.modulate_color = tint
	return style

static func blocked_progress(bar: ProgressBar) -> void:
	bar.add_theme_stylebox_override("background", _bar(preload("res://assets/ui/Progress_Cp_Bg.png")))
	var fill := _bar(preload("res://assets/ui/Progress_Cp.png"))
	fill.axis_stretch_horizontal = StyleBoxTexture.AXIS_STRETCH_MODE_TILE
	bar.add_theme_stylebox_override("fill", fill)

static func shield_progress(bar: ProgressBar) -> void:
	bar.add_theme_stylebox_override("background", _bar(preload("res://assets/ui/Progress_CharacterAttribute_bg.png"), Color("#34516b")))
	bar.add_theme_stylebox_override("fill", _bar(preload("res://assets/ui/Progress_CharacterAttribute.png"), Color("#6fbaff")))

static func create(menu_buttons: bool = false) -> Theme:
	var result := Theme.new()
	result.default_font = BODY_FONT
	result.default_font_size = 13
	result.set_font("bold_font", "RichTextLabel", preload("res://assets/fonts/Quantico/Quantico-Bold.ttf"))
	result.set_font("italics_font", "RichTextLabel", ITALIC_FONT)
	result.set_font("bold_italics_font", "RichTextLabel", preload("res://assets/fonts/Quantico/Quantico-BoldItalic.ttf"))
	if menu_buttons:
		for type in ["Button", "MenuButton", "OptionButton", "CheckBox", "CheckButton"]:
			result.set_font("font", type, MENU_BUTTON_FONT)
			result.set_font_size("font_size", type, MENU_BUTTON_FONT_SIZE)
	result.set_color("font_color", "Label", TEXT)
	result.set_stylebox("panel", "TooltipPanel", surface(Color("#101b29"), Color("#6385a4"), 7, 3))
	result.set_color("font_color", "TooltipLabel", Color.WHITE)
	result.set_font_size("font_size", "TooltipLabel", 14)
	result.set_color("default_color", "RichTextLabel", TEXT)
	result.set_stylebox("panel", "PanelContainer", panel_box())
	result.set_stylebox("panel", "TabContainer", panel_box(6))
	result.set_stylebox("tab_selected", "TabContainer", surface(Color("#193c52"), ACCENT, 7, 3))
	result.set_stylebox("tab_unselected", "TabContainer", surface(Color("#122337"), Color("#284661"), 7, 3))
	result.set_stylebox("tab_hovered", "TabContainer", surface(Color("#23475e"), ACCENT, 7, 3))
	result.set_color("font_selected_color", "TabContainer", TEXT)
	result.set_color("font_unselected_color", "TabContainer", MUTED)
	result.set_color("font_hovered_color", "TabContainer", TEXT)
	result.set_stylebox("panel", "PopupMenu", panel_box(6))
	result.set_stylebox("panel", "AcceptDialog", panel_box(16, true))
	result.set_type_variation(&"WarningDialog", &"ConfirmationDialog")
	result.set_stylebox("panel", "WarningDialog", _patch(preload("res://assets/ui/Popup_Warning.png"), Vector2(12, 12), 16))
	result.set_stylebox("embedded_border", "Window", surface(Color("#0c1928"), ACCENT, 8))
	result.set_color("title_color", "Window", TEXT)
	result.set_color("font_color", "AcceptDialog", TEXT)
	var normal := _button_box(BUTTON_FACE, 7)
	var hover: StyleBoxTexture = normal.duplicate()
	hover.modulate_color = Color(1.32, 1.32, 1.32)
	var pressed := _button_box(BUTTON_ACTIVE, 7)
	var disabled := surface(Color("#101c29"), Color("#263748"), 7)
	var focus := surface(Color.TRANSPARENT, ACCENT, 0)
	focus.draw_center = false
	focus.set_border_width_all(2)
	var button_focus := _button_focus(normal)
	for type in ["Button", "OptionButton"]:
		result.set_stylebox("normal", type, normal)
		result.set_stylebox("hover", type, hover)
		result.set_stylebox("pressed", type, pressed)
		result.set_stylebox("hover_pressed", type, pressed)
		result.set_stylebox("disabled", type, disabled)
		result.set_stylebox("focus", type, button_focus)
		result.set_color("font_color", type, TEXT)
		result.set_color("font_hover_color", type, Color.WHITE)
		result.set_color("font_pressed_color", type, Color.WHITE)
		result.set_color("font_disabled_color", type, Color("#607387"))
	for type in ["CheckBox", "CheckButton"]:
		for state in ["normal", "hover", "pressed", "hover_pressed", "disabled"]:
			result.set_stylebox(state, type, StyleBoxEmpty.new())
		result.set_stylebox("focus", type, focus)
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color"]:
			result.set_color(state, type, TEXT)
		result.set_color("font_disabled_color", type, MUTED)
	var check_on = preload("res://assets/ui/Checkbox_On.png")
	var check_off = preload("res://assets/ui/Checkbox_Off.png")
	var switch_on = preload("res://assets/ui/Switch_On.png")
	var switch_off = preload("res://assets/ui/Switch_Off.png")
	for suffix in ["", "_disabled", "_mirrored", "_disabled_mirrored"]:
		result.set_icon("checked" + suffix, "CheckBox", check_on)
		result.set_icon("unchecked" + suffix, "CheckBox", check_off)
		result.set_icon("checked" + suffix, "CheckButton", switch_on)
		result.set_icon("unchecked" + suffix, "CheckButton", switch_off)
	var slider_track := _patch(preload("res://assets/ui/Slider1_bg.png"), Vector2(5, 1), 0)
	var slider_fill := _patch(preload("res://assets/ui/Slider1.png"), Vector2(5, 1), 0)
	for track in [slider_track, slider_fill]:
		track.set_content_margin(SIDE_TOP, 4)
		track.set_content_margin(SIDE_BOTTOM, 4)
	result.set_stylebox("slider", "HSlider", slider_track)
	result.set_stylebox("grabber_area", "HSlider", slider_fill)
	result.set_stylebox("grabber_area_highlight", "HSlider", slider_fill)
	result.set_icon("grabber", "HSlider", SLIDER_KNOB)
	result.set_icon("grabber_highlight", "HSlider", SLIDER_KNOB)
	result.set_stylebox("normal", "LineEdit", surface(Color("#081523"), Color("#2b4660"), 6))
	result.set_stylebox("read_only", "LineEdit", disabled)
	result.set_stylebox("focus", "LineEdit", focus)
	result.set_color("font_color", "LineEdit", TEXT)
	result.set_color("font_placeholder_color", "LineEdit", MUTED)
	result.set_color("caret_color", "LineEdit", ACCENT)
	result.set_stylebox("panel", "ItemList", surface(Color("#081522"), Color("#284661"), 5))
	result.set_stylebox("selected", "ItemList", surface(Color("#24526a"), ACCENT, 4))
	result.set_stylebox("selected_focus", "ItemList", result.get_stylebox("selected", "ItemList"))
	result.set_color("font_color", "ItemList", TEXT)
	result.set_constant("v_separation", "ItemList", 5)
	result.set_stylebox("background", "ProgressBar", _bar(preload("res://assets/ui/ProgressLv_bg.png")))
	result.set_stylebox("fill", "ProgressBar", _bar(preload("res://assets/ui/ProgressLv.png")))
	result.set_color("font_color", "ProgressBar", TEXT)
	result.set_color("font_outline_color", "ProgressBar", CONSOLE_BACKGROUND)
	result.set_constant("outline_size", "ProgressBar", 2)
	result.set_stylebox("scroll", "VScrollBar", surface(Color("#0a1420"), Color("#192d40"), 2))
	result.set_stylebox("grabber", "VScrollBar", surface(Color("#355a74"), Color("#487b97"), 3))
	result.set_stylebox("grabber_highlight", "VScrollBar", surface(Color("#477f99"), ACCENT, 3))
	result.set_stylebox("grabber_pressed", "VScrollBar", surface(Color("#477f99"), ACCENT, 3))
	result.set_color("font_color", "PopupMenu", TEXT)
	result.set_stylebox("hover", "PopupMenu", surface(Color("#1d3b51"), ACCENT, 4))
	return result

static func compact(menu_buttons: bool = false) -> Theme:
	var result: Theme = create(menu_buttons)
	result.default_font_size = 12
	result.set_stylebox("panel", "PanelContainer", panel_box(3))
	result.set_stylebox("panel", "TabContainer", panel_box(3))
	for type in ["HBoxContainer", "VBoxContainer"]:
		result.set_constant("separation", type, 3)
	for type in ["Button", "OptionButton", "LineEdit"]:
		for name in ["normal", "hover", "pressed", "hover_pressed", "disabled", "read_only"]:
			if result.has_stylebox(name, type):
				var style: StyleBox = result.get_stylebox(name, type).duplicate()
				style.set_content_margin_all(3)
				result.set_stylebox(name, type, style)
	for name in ["panel", "tab_selected", "tab_unselected", "tab_hovered"]:
		var style: StyleBox = result.get_stylebox(name, "TabContainer").duplicate()
		style.set_content_margin_all(3)
		result.set_stylebox(name, "TabContainer", style)
	return result

static func action(button: Button, accent: Color = ACCENT, dense: bool = false) -> void:
	var face := _button_box(BUTTON_FACE, 3 if dense else 7)
	face.modulate_color = Color(1.15, 1.15, 1.15)
	button.add_theme_stylebox_override("normal", face)
	button.add_theme_color_override("font_color", accent.lightened(0.25))

class MenuLight extends ColorRect:
	var shader_material := ShaderMaterial.new()
	var sweep: Tween
	var active: bool = false
	var reveal: float = 0.0

	func _ready() -> void:
		resized.connect(_sync_size)
		_sync_size()

	func _sync_size() -> void:
		shader_material.set_shader_parameter("surface_size", size)

	func _set_reveal(value: float) -> void:
		reveal = value
		shader_material.set_shader_parameter("reveal", value)

	func sync_button(button: Button) -> void:
		var highlighted: bool = not button.disabled and (button.is_hovered() or button.get_meta("menu_arrow_focus", false))
		if highlighted == active:
			return
		active = highlighted
		if sweep != null:
			sweep.kill()
		sweep = create_tween().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
		sweep.tween_method(_set_reveal, reveal, 1.0 if active else 0.0, 0.48 if active else 0.15)

class MenuFocus extends Node:
	var arrow_event := 0
	var focused: Button
	var empty_focus: StyleBoxEmpty

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS
		get_window().gui_focus_changed.connect(_focus_changed)

	func _input(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			arrow_event = 0
			_set_focused(null)
		elif event is InputEventKey and event.pressed:
			if event.keycode not in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
				arrow_event = 0
				return
			var event_id := event.get_instance_id()
			arrow_event = event_id
			_set_focused(get_window().gui_get_focus_owner() as Button)
			_clear_arrow_event.call_deferred(event_id)

	func _clear_arrow_event(event_id: int) -> void:
		if arrow_event == event_id:
			arrow_event = 0

	func _focus_changed(control: Control) -> void:
		_set_focused(control as Button if arrow_event != 0 else null)

	func _set_focused(button: Button) -> void:
		if button == focused:
			return
		if is_instance_valid(focused):
			focused.set_meta("menu_arrow_focus", false)
			focused.add_theme_stylebox_override("focus", empty_focus)
		focused = button if is_instance_valid(button) and button.has_meta("menu_focus_style") else null
		if is_instance_valid(focused):
			focused.set_meta("menu_arrow_focus", true)
			focused.add_theme_stylebox_override("focus", focused.get_meta("menu_focus_style"))

static func title_glint(label: Label) -> void:
	var material := ShaderMaterial.new()
	material.shader = MENU_SURFACE
	material.set_shader_parameter("title_glyph", true)
	material.set_shader_parameter("reveal", 0.0)
	label.material = material
	var sync_size := func() -> void: material.set_shader_parameter("surface_size", label.size)
	label.resized.connect(sync_size)
	sync_size.call()
	var sweep := label.create_tween().set_loops()
	sweep.tween_interval(1.0)
	sweep.tween_method(func(value: float) -> void: material.set_shader_parameter("reveal", value), 0.0, 1.0, 0.86)

static func _menu_light(control: Control, is_panel: bool) -> MenuLight:
	var light := MenuLight.new()
	light.mouse_filter = Control.MOUSE_FILTER_IGNORE
	light.shader_material.shader = MENU_SURFACE
	light.shader_material.set_shader_parameter("panel", is_panel)
	light.material = light.shader_material
	control.add_child(light, false, Node.INTERNAL_MODE_FRONT)
	light.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	return light

static func menu_panel(control: Control) -> void:
	_menu_light(control, true)

static func menu_feedback(node: Node, play_cue: Callable) -> void:
	if not (node is Button or (node is Window and not node is Popup)) or node.has_meta("menu_feedback"):
		return
	node.set_meta("menu_feedback", true)
	if node is Window:
		node.transparent_bg = true
		node.about_to_popup.connect(play_cue.bind("menu_panel_open"))
		if node is ConfirmationDialog or (node is AcceptDialog and node.has_meta("menu_confirm_feedback")):
			node.get_ok_button().set_meta("menu_press_cue", "")
			node.confirmed.connect(play_cue.bind("menu_accept"))
	elif node is Button:
		var button: Button = node
		_install_button_light.call_deferred(button.get_instance_id())
		if button.has_meta("menu_press_cue"):
			button.pressed.connect(func() -> void:
				var cue: String = button.get_meta("menu_press_cue", "")
				if not cue.is_empty():
					play_cue.call(cue))

static func _install_button_light(button_id: int) -> void:
	var button := instance_from_id(button_id) as Button
	if not is_instance_valid(button) or not button.is_inside_tree():
		return
	var window := button.get_window()
	if window.get_node_or_null("MenuFocusInput") == null:
		var input := MenuFocus.new()
		input.name = "MenuFocusInput"
		input.empty_focus = empty_button_focus
		window.add_child(input, false, Node.INTERNAL_MODE_FRONT)
	button.set_meta("menu_focus_style", button.get_theme_stylebox("focus"))
	button.add_theme_stylebox_override("focus", empty_button_focus)
	var light := _menu_light(button, false)
	button.draw.connect(light.sync_button.bind(button))
	button.queue_redraw()

static func section(parent: Container, title_text: String, dense: bool = false) -> VBoxContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", panel_box(3 if dense else 9))
	parent.add_child(panel)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 2 if dense else 6)
	panel.add_child(body)
	var title := Label.new()
	title.text = title_text
	title.add_theme_color_override("font_color", ACCENT)
	title.add_theme_font_size_override("font_size", 12)
	body.add_child(title)
	return body

static func command_icon(path: String, pixels: int = 32) -> Texture2D:
	var image := Image.new()
	var svg: String = '<svg xmlns="http://www.w3.org/2000/svg" width="32" height="32" viewBox="0 0 32 32"><g fill="none" stroke="#c5e5f5" stroke-width="2.3" stroke-linecap="round" stroke-linejoin="round">' + path + '</g></svg>'
	image.load_svg_from_string(svg, float(pixels) / 32.0)
	return ImageTexture.create_from_image(image)

