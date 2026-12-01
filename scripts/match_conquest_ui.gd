extends RefCounted
## Objectives and Imperial Council standings; no client-side gameplay mutations.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const OBJECTIVES_WIDTH: float = 328.0
const HUD_INSET: float = 8.0
const CONTENT_RIGHT_MARGIN: float = HUD_INSET + 12.0
const COUNCIL_HEADING: String = "IMPERIAL COUNCIL"
const HEADER_TINT = Color("#b8d9ef")
const OUTLINE = Color("#101824")
const CATEGORY_HEIGHT: float = 31.0
const COMPLETION_DISPLAY_MS: int = 5000
const DONE_TINT = Color("#8ee2a9")

var session: Node
var map_canvas: Control
var objectives_overlay: Control
var header_height: float
var local_player: Callable
var color_index: Callable
var empire_color: Callable
var objectives_toggle: Button
var favor_toggle: Button
var favor_window: Window
var favor_summary: Label
var research_button: Button
var research_name: Label
var research_numbers: Label
var research_progress: ProgressBar
var research_window: Window
var research_rows: VBoxContainer
var research_signature: String = ""
var research_live: Dictionary = {}
var research_icon: Texture2D
var event_button: Button
var event_badge: Label
var event_window: Window
var event_title: Label
var event_description: Label
var event_status: Label
var event_actions: HBoxContainer
var event_approve: Button
var event_decline: Button
var objectives_expanded: bool = true
var favor_expanded: bool = false
var completion_seen: Dictionary = {}
var completion_clock: int = 0
var completion_player: int = -1

func build(owner: Control, session_node: Node, canvas: Control, overlay: Control, header: float, player_query: Callable, color_index_query: Callable, color_query: Callable, icon_query: Callable, _population_query: Callable) -> void:
	session = session_node
	map_canvas = canvas
	objectives_overlay = overlay
	header_height = header
	local_player = player_query
	color_index = color_index_query
	empire_color = color_query
	objectives_toggle = _make_toggle("−", "Collapse objectives", _toggle_objectives)
	favor_toggle = _make_toggle("...", "Open Imperial favor standings", _open_favor)
	research_icon = icon_query.call("auto_research")
	_build_favor_window(owner)
	_build_research_window(owner)
	_build_event_window(owner)
	layout()

func _make_toggle(label: String, hint: String, action: Callable) -> Button:
	var button := Button.new()
	map_canvas.add_child(button)
	button.z_index = 4
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 10)
	button.add_theme_stylebox_override("normal", HUD.surface(Color("#193448"), HUD.ACCENT.darkened(0.35), 1, 2))
	button.add_theme_stylebox_override("hover", HUD.surface(Color("#285268"), HUD.ACCENT, 1, 2))
	button.add_theme_stylebox_override("pressed", HUD.surface(Color("#24526a"), HUD.ACCENT, 1, 2))
	button.text = label
	button.tooltip_text = hint
	button.pressed.connect(action)
	return button

func pulse(_delta: float) -> void:
	var state: Dictionary = session.get("economy")
	_update_completion(state)

func _update_completion(state: Dictionary) -> void:
	var now: int = Time.get_ticks_msec()
	var player: int = int(local_player.call())
	if player != completion_player or state.is_empty():
		completion_seen.clear()
		completion_player = player
	var intro: Dictionary = ECONOMY.getting_started_status(state, player)
	if intro.is_empty():
		completion_seen.clear()
	else:
		for key in ["buildings", "shipyard"]:
			var done: bool = int(intro["building_count"]) == ECONOMY.GETTING_STARTED_BUILDINGS.size() if key == "buildings" else bool(intro["shipyard"])
			if done and not completion_seen.has(key):
				completion_seen[key] = now
			elif not done:
				completion_seen.erase(key)
	var old_height: float = _intro_height(intro)
	completion_clock = now
	if old_height != _intro_height(intro):
		layout()
		objectives_overlay.queue_redraw()

func _show_intro(key: String) -> bool:
	return not completion_seen.has(key) or completion_clock - int(completion_seen[key]) < COMPLETION_DISPLAY_MS

func _intro_height(status: Dictionary) -> float:
	if status.is_empty():
		return CATEGORY_HEIGHT
	var height: float = 0.0
	if _show_intro("buildings"):
		height += 46.0
	if _show_intro("shipyard"):
		height += 18.0
	return maxf(CATEGORY_HEIGHT, height + 14.0)

func _strike(font: Font, point: Vector2, value: String, font_size: int, max_width: float) -> void:
	var length: float = minf(max_width, font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x)
	objectives_overlay.draw_line(point + Vector2(0, -4), point + Vector2(length, -4), DONE_TINT, 1.0)


func dialog_visible() -> bool:
	return (is_instance_valid(favor_window) and favor_window.visible) or (is_instance_valid(research_window) and research_window.visible) or (is_instance_valid(event_window) and event_window.visible)

func _heading_left(font: Font, heading: String) -> float:
	return map_canvas.size.x - CONTENT_RIGHT_MARGIN - font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x

func _favor_heading_y(state: Dictionary) -> float:
	var height: float = header_height + 54.0
	if objectives_expanded:
		height += CATEGORY_HEIGHT * ECONOMY.MISSION_CATEGORIES.size()
		height += _intro_height(ECONOMY.getting_started_status(state, int(local_player.call()))) - CATEGORY_HEIGHT
	return height

func _draw_heading(font: Font, label: String, y: float) -> void:
	var x: float = _heading_left(font, label)
	objectives_overlay.draw_string_outline(font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, OUTLINE)
	objectives_overlay.draw_string(font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, HEADER_TINT)
	objectives_overlay.draw_line(Vector2(x, y + 5.0), Vector2(map_canvas.size.x - CONTENT_RIGHT_MARGIN, y + 5.0), HEADER_TINT, 1.0)

func _favor_color(value: float) -> Color:
	if value > 0.0:
		return Color("#8ee2a9")
	if value < 0.0:
		return Color("#eb827d")
	return Color("#b8c5d2")

func _draw_favor_bar(x: float, y: float, width: float, value: float) -> void:
	var half: float = width * 0.5
	var amount: float = half * absf(value) / ECONOMY.IMPERIAL_FAVOR_MAX
	objectives_overlay.draw_rect(Rect2(x, y, half, 5.0), Color("#482b35"))
	objectives_overlay.draw_rect(Rect2(x + half, y, half, 5.0), Color("#29483e"))
	if amount > 0.0:
		objectives_overlay.draw_rect(Rect2(x + half - (amount if value < 0.0 else 0.0), y, amount, 5.0), _favor_color(value))
	objectives_overlay.draw_line(Vector2(x + half, y - 2.0), Vector2(x + half, y + 7.0), HEADER_TINT, 1.0)

func draw(state: Dictionary) -> void:
	if state.is_empty() or state.get("eliminated", []).has(local_player.call()):
		return
	var font: Font = ThemeDB.fallback_font
	var x: float = maxf(HUD_INSET + 8.0, map_canvas.size.x - HUD_INSET - OBJECTIVES_WIDTH)
	var edge: float = map_canvas.size.x - CONTENT_RIGHT_MARGIN
	var y: float = header_height + 24.0
	_draw_heading(font, "OBJECTIVES", y)
	if objectives_expanded:
		y += 24.0
		var intro: Dictionary = ECONOMY.getting_started_status(state, int(local_player.call()))
		for category in ECONOMY.MISSION_CATEGORIES:
			objectives_overlay.draw_string(font, Vector2(x, y), category, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, HEADER_TINT)
			if category == "Other" and not intro.is_empty() and (_show_intro("buildings") or _show_intro("shipyard")):
				_draw_getting_started(font, x + 8.0, edge, y, intro)
				y += _intro_height(intro)
			else:
				objectives_overlay.draw_string(font, Vector2(x + 8.0, y + 14.0), "No active objectives", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color("#8296a8"))
				y += CATEGORY_HEIGHT
	y = _favor_heading_y(state)
	_draw_heading(font, COUNCIL_HEADING, y)
	if bool(state.get("imperial_collapsed", false)):
		objectives_overlay.draw_string(font, Vector2(x, y + 21.0), "Empire collapsed · Council dissolved", HORIZONTAL_ALIGNMENT_LEFT, edge - x, 12, HEADER_TINT)
		return
	var value: float = ECONOMY.imperial_favor(state, int(local_player.call()))
	var value_text: String = "%+.1f / %.0f" % [value, ECONOMY.IMPERIAL_FAVOR_MAX]
	objectives_overlay.draw_string(font, Vector2(x, y + 21.0), "Your favor", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HEADER_TINT)
	objectives_overlay.draw_string(font, Vector2(edge - 112.0, y + 21.0), value_text, HORIZONTAL_ALIGNMENT_RIGHT, 112.0, 13, _favor_color(value))
	_draw_favor_bar(x, y + 28.0, maxf(1.0, edge - x), value)
	if favor_expanded:
		_draw_standings(state, font, x, edge, y + 49.0)

func _draw_getting_started(font: Font, x: float, edge: float, y: float, status: Dictionary) -> void:
	var total: int = ECONOMY.GETTING_STARTED_BUILDINGS.size()
	var count: int = int(status["building_count"])
	var width: float = maxf(1.0, edge - x)
	var counter_width: float = 48.0
	if _show_intro("buildings"):
		var title_color: Color = DONE_TINT if count == total else HEADER_TINT
		objectives_overlay.draw_string(font, Vector2(x, y + 15.0), "Getting Started", HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, width - counter_width), 12, title_color)
		objectives_overlay.draw_string(font, Vector2(edge - counter_width, y + 15.0), "%d/%d" % [count, total], HORIZONTAL_ALIGNMENT_RIGHT, counter_width, 12, title_color)
		var i: int = 0
		for key in ECONOMY.GETTING_STARTED_BUILDINGS:
			var done: bool = bool(status["buildings"][key])
			var point := Vector2(x + float(i % 2) * width * 0.5, y + 29.0 + float(i / 2) * 14.0)
			# A filled square plus green text communicates completion without relying on color alone.
			objectives_overlay.draw_rect(Rect2(point + Vector2(0, -8), Vector2(7, 7)), DONE_TINT if done else Color("#8296a8"), done)
			objectives_overlay.draw_string(font, point + Vector2(12, 0), str(ECONOMY.GETTING_STARTED_BUILDINGS[key]), HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, width * 0.5 - 12.0), 11, DONE_TINT if done else Color("#b8c5d2"))
			i += 1
		if count == total:
			_strike(font, Vector2(x, y + 15.0), "Getting Started", 12, width - counter_width)
	if _show_intro("shipyard"):
		var yard_y: float = y + (61.0 if _show_intro("buildings") else 15.0)
		var yard_done: bool = bool(status["shipyard"])
		var yard_color: Color = DONE_TINT if yard_done else HEADER_TINT
		objectives_overlay.draw_string(font, Vector2(x, yard_y), "Upgrade a shipyard to Medium", HORIZONTAL_ALIGNMENT_LEFT, maxf(1.0, width - counter_width), 12, yard_color)
		objectives_overlay.draw_string(font, Vector2(edge - counter_width, yard_y), "1/1" if yard_done else "0/1", HORIZONTAL_ALIGNMENT_RIGHT, counter_width, 12, yard_color)
		if yard_done:
			_strike(font, Vector2(x, yard_y), "Upgrade a shipyard to Medium", 12, width - counter_width)

func _draw_standings(state: Dictionary, font: Font, x: float, edge: float, y: float) -> void:
	var roster: Dictionary = session.get("players")
	var players: Array = state.get("imperial_favor", {}).keys()
	players.sort_custom(func(a, b) -> bool:
		var color_a: int = color_index.call(int(a))
		var color_b: int = color_index.call(int(b))
		return int(a) < int(b) if color_a == color_b else color_a < color_b)
	var width: float = maxf(1.0, edge - x)
	var name_width: float = maxf(1.0, width * 0.44)
	var bar_width: float = maxf(1.0, width - name_width - 48.0)
	for player in players:
		var id: int = int(player)
		var name_text: String = str(roster.get(id, {}).get("name", "Player %d" % id))
		var value: float = ECONOMY.imperial_favor(state, id)
		var value_text: String = "%+.0f" % value if not is_zero_approx(value) else "0"
		objectives_overlay.draw_string_outline(font, Vector2(x, y), name_text, HORIZONTAL_ALIGNMENT_LEFT, name_width, 12, 4, OUTLINE)
		objectives_overlay.draw_string(font, Vector2(x, y), name_text, HORIZONTAL_ALIGNMENT_LEFT, name_width, 12, empire_color.call(id))
		_draw_favor_bar(x + name_width + 4.0, y - 7.0, bar_width, value)
		objectives_overlay.draw_string(font, Vector2(edge - 40.0, y), value_text, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 12, _favor_color(value))
		y += 18.0

func _toggle_objectives() -> void:
	objectives_expanded = not objectives_expanded
	objectives_toggle.text = "−" if objectives_expanded else "+"
	objectives_toggle.tooltip_text = "Collapse objectives" if objectives_expanded else "Expand objectives"
	layout()
	objectives_overlay.queue_redraw()

func _build_favor_window(owner: Control) -> void:
	favor_window = Window.new()
	favor_window.title = "Imperial Favor"
	favor_window.theme = owner.theme
	favor_window.transient = true
	favor_window.exclusive = true
	favor_window.wrap_controls = false
	favor_window.visible = false
	owner.add_child(favor_window)
	favor_window.close_requested.connect(favor_window.hide)
	favor_window.window_input.connect(func(event: InputEvent) -> void:
		if event.is_action_pressed("ui_cancel"):
			favor_window.set_input_as_handled()
			favor_window.hide())
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#45617b"), 12, 4))
	favor_window.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	content.add_child(_research_label("Imperial Favor Standings", 20))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	favor_summary = _research_label("", 14)
	favor_summary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	favor_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(favor_summary)
	var close := Button.new()
	close.text = "Close"
	HUD.action(close)
	content.add_child(close)
	close.pressed.connect(favor_window.hide)

func _open_favor() -> void:
	if str(session.get("phase")) != "match":
		return
	var viewport: Vector2 = map_canvas.get_viewport_rect().size
	favor_window.popup_centered(Vector2i(maxi(1, mini(620, int(viewport.x) - 32)), maxi(1, mini(680, int(viewport.y) - 32))))
	_refresh_favor(session.get("economy"))

func _refresh_favor(state: Dictionary) -> void:
	if not is_instance_valid(favor_window) or not favor_window.visible:
		return
	var roster: Dictionary = session.get("players")
	var players: Array = state.get("imperial_favor", {}).keys()
	players.sort_custom(func(a, b) -> bool:
		var av: float = ECONOMY.imperial_favor(state, int(a))
		var bv: float = ECONOMY.imperial_favor(state, int(b))
		return int(a) < int(b) if av == bv else av > bv)
	var lines := PackedStringArray()
	lines.append("First surviving faction to reach %.0f favor wins." % ECONOMY.IMPERIAL_FAVOR_MAX)
	if bool(state.get("imperial_collapsed", false)):
		lines.append("Council dissolved — only conquest can now decide the match.")
	else:
		lines.append("Trade with the Empire, fund research and defeat pirates to earn favor. Rival losses reduce it; favor drifts toward zero.")
	for player in players:
		var id: int = int(player)
		var score: float = ECONOMY.imperial_favor(state, id)
		var name_text: String = str(roster.get(id, {}).get("name", "Player %d" % id))
		var status: String = " (defeated)" if state.get("eliminated", []).has(id) else ""
		lines.append("\n%s%s — %+.2f / %.0f" % [name_text, status, score, ECONOMY.IMPERIAL_FAVOR_MAX])
		var totals: Dictionary = ECONOMY.imperial_favor_breakdown(state, id)
		var sources: Array = totals.keys()
		sources.sort()
		if sources.is_empty():
			lines.append("    No favor changes yet.")
		for source in sources:
			lines.append("    %s: %+.2f" % [source, float(totals[source])])
	var summary: String = "\n".join(lines)
	if favor_summary.text != summary:
		favor_summary.text = summary

func _toggle_favor() -> void:
	favor_expanded = not favor_expanded
	favor_toggle.text = "−" if favor_expanded else "+"
	favor_toggle.tooltip_text = "Collapse Imperial favor standings" if favor_expanded else "Expand Imperial favor standings"
	objectives_overlay.queue_redraw()

func layout() -> void:
	if not is_instance_valid(objectives_toggle):
		return
	var state: Dictionary = session.get("economy")
	var font: Font = ThemeDB.fallback_font
	var height: float = ceilf(font.get_height(13))
	var active: bool = not state.is_empty() and not state.get("eliminated", []).has(local_player.call())
	objectives_toggle.visible = active
	objectives_toggle.position = Vector2(_heading_left(font, "OBJECTIVES") - height - 4.0, roundf(header_height + 24.0 - font.get_ascent(13)))
	objectives_toggle.size = Vector2(height, height)
	favor_toggle.visible = active and not bool(state.get("imperial_collapsed", false))
	favor_toggle.position = Vector2(_heading_left(font, COUNCIL_HEADING) - height - 4.0, roundf(_favor_heading_y(state) - font.get_ascent(13)))
	favor_toggle.size = Vector2(height, height)

func refresh(state: Dictionary) -> void:
	_update_completion(state)
	layout()
	_refresh_research(state)
	_refresh_events(state)
	_refresh_favor(state)

const COUNCIL_DETAILS = {
	"fleet_standardization": ["Fleet Standardization", "Fighter upkeep reduced by 50%."],
	"harvester_standardization": ["Harvester Standardization", "Harvester upkeep reduced by 50%."],
	"railgun_technology": ["Railgun Technology", "Unlocks railgun ships."],
	"destroyer_doctrine": ["Destroyer Doctrine", "Unlocks destroyers."],
	"planetary_engineering": ["Planetary Engineering", "Raises the habitation upgrade cap by five."],
	"planetary_enrichment": ["Planetary Enrichment", "Converts Habitable worlds to Rich worlds."],
	"reinforced_hulls": ["Reinforced Hulls", "Medium and large hulls gain one point of armor."],
	"shield": ["Energy Shields", "Unlocks ship energy shields."],
	"pirate_early_warning": ["Pirate Early Warning Network", "Reveals pirate positions through fog of war."],
	"autonomous_peacekeepers": ["Autonomous Peacekeepers", "Deploys autonomous Imperial trade escorts."]
}


func _research_label(value: String, font_size: int = 13) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _research_bar() -> ProgressBar:
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size.y = 6
	bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bar.add_theme_stylebox_override("background", HUD.surface(Color("#29404e"), Color.TRANSPARENT, 0, 1))
	bar.add_theme_stylebox_override("fill", HUD.surface(DONE_TINT, Color.TRANSPARENT, 0, 1))
	return bar

func build_research_header(row: Container) -> void:
	research_button = Button.new()
	research_button.custom_minimum_size = Vector2(194, 40)
	research_button.focus_mode = Control.FOCUS_NONE
	HUD.action(research_button)
	row.add_child(research_button)
	var content := HBoxContainer.new()
	research_button.add_child(content)
	content.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	content.offset_left = 5
	content.offset_right = -5
	content.offset_top = 3
	content.offset_bottom = -3
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var badge := PanelContainer.new()
	badge.custom_minimum_size = Vector2(34, 34)
	badge.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color("#122337")
	circle.border_color = HEADER_TINT
	circle.set_border_width_all(1)
	circle.set_corner_radius_all(17)
	circle.set_content_margin_all(3)
	badge.add_theme_stylebox_override("panel", circle)
	content.add_child(badge)
	var symbol := TextureRect.new()
	symbol.texture = research_icon
	symbol.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	symbol.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	symbol.mouse_filter = Control.MOUSE_FILTER_IGNORE
	badge.add_child(symbol)
	var stack := VBoxContainer.new()
	stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stack.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	stack.add_theme_constant_override("separation", 0)
	stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(stack)
	research_name = _research_label("Research", 12)
	research_name.clip_text = true
	research_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(research_name)
	research_progress = _research_bar()
	stack.add_child(research_progress)
	research_numbers = _research_label("0 / 0 RP", 10)
	research_numbers.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	research_numbers.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(research_numbers)
	research_button.pressed.connect(_open_research)

# The badge represents actionable invitations, not a forced popup. Reading
# the window does not clear it; responding or expiration does.
func build_event_header(row: Container, bell_icon: Texture2D) -> void:
	var standings := Button.new()
	standings.text = "Favor"
	standings.tooltip_text = "Imperial favor standings and victory progress"
	HUD.action(standings)
	row.add_child(standings)
	standings.pressed.connect(_open_favor)
	event_button = Button.new()
	event_button.custom_minimum_size = Vector2(42, 40)
	event_button.focus_mode = Control.FOCUS_NONE
	event_button.icon = bell_icon
	event_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_button.expand_icon = true
	event_button.add_theme_constant_override("icon_max_width", 24)
	HUD.action(event_button)
	row.add_child(event_button)
	event_button.hide()
	event_button.tooltip_text = "Imperial events"
	event_button.pressed.connect(_open_events)
	event_badge = _research_label("1", 11)
	event_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
	event_badge.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_badge.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	event_badge.add_theme_color_override("font_color", Color.WHITE)
	var circle := StyleBoxFlat.new()
	circle.bg_color = Color("#c73540")
	circle.set_corner_radius_all(9)
	event_badge.add_theme_stylebox_override("normal", circle)
	event_button.add_child(event_badge)
	event_badge.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	event_badge.offset_left = -19
	event_badge.offset_top = 1
	event_badge.offset_right = -1
	event_badge.offset_bottom = 19
	event_badge.hide()

func _build_event_window(owner: Control) -> void:
	event_window = Window.new()
	event_window.borderless = true
	event_window.theme = owner.theme
	event_window.transient = true
	event_window.exclusive = true
	event_window.unresizable = true
	event_window.wrap_controls = false
	event_window.visible = false
	owner.add_child(event_window)
	event_window.close_requested.connect(event_window.hide)
	event_window.window_input.connect(_event_window_input)
	var panel := PanelContainer.new()
	event_window.add_child(panel)
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#45617b"), 12, 4))
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 10)
	panel.add_child(content)
	content.add_child(_research_label("Imperial Events", 20))
	content.add_child(HSeparator.new())
	event_title = _research_label("", 18)
	content.add_child(event_title)
	event_description = _research_label("")
	event_description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	event_description.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_child(event_description)
	event_status = _research_label("")
	event_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(event_status)
	event_actions = HBoxContainer.new()
	event_actions.add_theme_constant_override("separation", 8)
	content.add_child(event_actions)
	event_approve = Button.new()
	event_approve.text = "Approve"
	event_decline = Button.new()
	event_decline.text = "Decline"
	for button in [event_approve, event_decline]:
		HUD.action(button)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		event_actions.add_child(button)
	event_approve.pressed.connect(_vote_event.bind(true))
	event_decline.pressed.connect(_vote_event.bind(false))
	var close := Button.new()
	close.text = "Close"
	HUD.action(close)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	content.add_child(close)
	close.pressed.connect(event_window.hide)

func _event_window_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		event_window.set_input_as_handled()
		event_window.hide()

func _open_events() -> void:
	if str(session.get("phase")) != "match":
		return
	_refresh_events(session.get("economy"))
	var viewport: Vector2 = map_canvas.get_viewport_rect().size
	var target := Vector2i(maxi(1, mini(460, int(viewport.x) - 32)), maxi(1, mini(340, int(viewport.y) - 32)))
	event_window.popup_centered(target)

func _vote_event(approve: bool) -> void:
	session.call("request_shield_contest_vote", approve)

func _refresh_events(state: Dictionary) -> void:
	if not is_instance_valid(event_button):
		return
	var player: int = int(local_player.call())
	var contest: Dictionary = state.get("shield_contest", {})
	var voting: bool = contest.get("phase", "") == "voting" and not bool(state.get("imperial_collapsed", false)) and state.get("match_result", {}).is_empty()
	var entrants: Array = contest.get("entrants", [])
	var votes: Dictionary = contest.get("votes", {})
	var eligible: bool = voting and entrants.has(player) and not state.get("eliminated", []).has(player) and not ECONOMY.is_imperial_owner(state, player)
	var pending: int = 1 if eligible and not votes.has(player) else 0
	event_badge.visible = pending > 0
	event_badge.text = str(pending)
	event_button.tooltip_text = "Imperial events · %d awaiting response" % pending if pending > 0 else "Imperial events"
	event_actions.visible = eligible
	if not voting:
		event_title.text = "No active invitations"
		event_description.text = "New Imperial events will appear here. A red badge indicates an invitation awaiting your response."
		event_status.text = ""
		return
	var yes: int = 0
	for id in entrants:
		if bool(votes.get(id, false)):
			yes += 1
	event_title.text = "Shield Contest"
	event_description.text = "The Imperial Council invites competing factions to a marine arena tournament. If at least half approve, all entrants join and the RTS pauses until the contest ends.\n\nWinner: early access to Energy Shields and +15 Imperial Favor."
	var response: String = "Awaiting your response" if not votes.has(player) else ("You approved" if bool(votes[player]) else "You declined")
	if not eligible:
		response = "You are not eligible to vote"
	event_status.text = "%d / %d approvals required · %s" % [yes, ceili(float(entrants.size()) / 2.0), response]
	event_approve.disabled = votes.has(player) and bool(votes.get(player, false))
	event_decline.disabled = votes.has(player) and not bool(votes.get(player, false))

func _build_research_window(owner: Control) -> void:
	research_window = Window.new()
	research_window.borderless = true
	research_window.theme = owner.theme
	research_window.transient = true
	research_window.exclusive = true
	research_window.unresizable = true
	research_window.wrap_controls = false
	research_window.visible = false
	owner.add_child(research_window)
	research_window.close_requested.connect(research_window.hide)
	research_window.window_input.connect(_research_window_input)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#45617b"), 12, 4))
	research_window.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	panel.add_child(content)
	content.add_child(_research_label("Imperial Research", 20))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	research_rows = VBoxContainer.new()
	research_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_rows.add_theme_constant_override("separation", 8)
	scroll.add_child(research_rows)
	var close := Button.new()
	close.text = "Close"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	HUD.action(close)
	content.add_child(close)
	close.pressed.connect(research_window.hide)

func _research_window_input(event: InputEvent) -> void:
	if event.is_action_pressed("ui_cancel"):
		research_window.set_input_as_handled()
		research_window.hide()

func _open_research() -> void:
	if str(session.get("phase")) != "match":
		return
	var viewport: Vector2 = map_canvas.get_viewport_rect().size
	var target := Vector2i(maxi(1, mini(660, int(viewport.x) - 32)), maxi(1, mini(680, int(viewport.y) - 32)))
	research_window.size = target
	research_signature = ""
	research_window.popup_centered(target)
	_refresh_research(session.get("economy"))

func _research_title(project: String) -> String:
	return str(COUNCIL_DETAILS.get(project, ["No active research"])[0])

func _refresh_research(state: Dictionary) -> void:
	if not is_instance_valid(research_button):
		return
	var research: Dictionary = state.get("shared_research", {})
	var active: String = str(research.get("active", ""))
	var collapsed: bool = bool(state.get("imperial_collapsed", false))
	var cost: float = float(research.get("cost", 0.0))
	var progress: float = float(research.get("progress", 0.0))
	var active_title: String = "Council dissolved" if collapsed else _research_title(active)
	research_name.text = active_title
	research_progress.max_value = maxf(cost, 1.0)
	research_progress.value = progress if not active.is_empty() else 0.0
	research_numbers.text = "%d / %d RP" % [floori(progress), roundi(cost)] if not active.is_empty() else "—"
	research_button.tooltip_text = active_title + "\n" + research_numbers.text + "\nOpen research"
	if not is_instance_valid(research_window) or not research_window.visible:
		return
	var player: int = int(local_player.call())
	var proposals: Dictionary = research.get("proposals", {})
	var completed: Array = research.get("completed", [])
	var revealed: Array = research.get("revealed", proposals.keys())
	var ballot: String = str(research.get("ballots", {}).get(player, ""))
	var contest: Dictionary = state.get("shield_contest", {})
	var eligible: bool = ECONOMY.research_voter_eligible(state, player) and not collapsed and state.get("match_result", {}).is_empty()
	var signature: String = str([active, proposals, completed, revealed, ballot, eligible, collapsed, contest])
	if signature != research_signature:
		research_signature = signature
		_build_research_rows(active, proposals, completed, revealed, ballot, eligible, collapsed, contest)
	var tally: Dictionary = ECONOMY.shared_research_tally(state).get("projects", {})
	for project in research_live:
		var item: Dictionary = research_live[project]
		var project_cost: float = float(proposals.get(project, 0.0))
		var amount: float = progress if project == active else float(research.get("paused_progress", {}).get(project, 0.0))
		var bar: ProgressBar = item["bar"]
		bar.max_value = maxf(project_cost, 1.0)
		bar.value = amount
		var contributions: Dictionary = research.get("contributions", {}).get(project, {})
		var votes: Dictionary = tally.get(project, {})
		var line: Label = item["line"]
		line.text = "%d / %d RP  ·  You: %.1f RP  ·  Votes: %.0f (%d)" % [floori(amount), roundi(project_cost), float(contributions.get(player, 0.0)), float(votes.get("weight", 0.0)), int(votes.get("voters", 0))]
		var best: float = 0.0
		var leaders: Array[String] = []
		var roster: Dictionary = session.get("players")
		for id in contributions:
			best = maxf(best, float(contributions[id]))
		for id in contributions:
			if best > 0.0 and is_equal_approx(float(contributions[id]), best):
				leaders.append(str(roster.get(id, {}).get("name", "Empire" if ECONOMY.is_imperial_owner(state, int(id)) else "Player %d" % int(id))))
		var lead: Label = item["lead"]
		lead.text = "Lead: " + (", ".join(leaders) + " (%.1f RP)" % best if not leaders.is_empty() else "—")
		lead.tooltip_text = lead.text

func _build_research_rows(active: String, proposals: Dictionary, completed: Array, revealed: Array, ballot: String, eligible: bool, collapsed: bool, contest: Dictionary) -> void:
	research_live.clear()
	for child in research_rows.get_children():
		research_rows.remove_child(child)
		child.queue_free()
	if collapsed:
		research_rows.add_child(_research_label("Council dissolved", 16))
	else:
		research_rows.add_child(_research_label("Council ballot", 16))
		for project in proposals:
			if not completed.has(project):
				_research_card(str(project), "Researching" if project == active else "Candidate", true, eligible, ballot)
		if proposals.is_empty():
			research_rows.add_child(_research_label("No remaining proposals"))
		var abstain := Button.new()
		abstain.text = "Abstain"
		abstain.disabled = not eligible or ballot.is_empty()
		HUD.action(abstain)
		research_rows.add_child(abstain)
		abstain.pressed.connect(_vote_research.bind(""))
	if not collapsed and contest.get("phase", "") == "voting":
		var invitation := _research_label("Shield Contest invitation available — open the notification bell in the top bar.")
		invitation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		research_rows.add_child(invitation)
	research_rows.add_child(HSeparator.new())
	research_rows.add_child(_research_label("Completed", 16))
	if completed.is_empty():
		research_rows.add_child(_research_label("None"))
	for project in completed:
		_research_card(str(project), "Complete", false, false, ballot)
	research_rows.add_child(_research_label("Unavailable / undiscovered", 16))
	var unknown := GridContainer.new()
	unknown.columns = 5
	for project in ECONOMY.COUNCIL_TECHNOLOGIES:
		if completed.has(project) or (proposals.has(project) and not collapsed):
			continue
		var locked: bool = completed.has(ECONOMY.COUNCIL_EXCLUSIONS.get(project, ""))
		if revealed.has(project) or locked:
			_research_card(str(project), "Excluded" if locked else "Inactive", false, false, ballot)
		else:
			var blank := PanelContainer.new()
			blank.custom_minimum_size = Vector2(42, 40)
			blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			blank.add_theme_stylebox_override("panel", HUD.surface(Color("#101d2b"), Color("#29404e"), 4, 4))
			var question := _research_label("?", 21)
			question.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			question.modulate = HUD.MUTED
			blank.add_child(question)
			unknown.add_child(blank)
	if unknown.get_child_count() > 0:
		research_rows.add_child(unknown)
	else:
		unknown.free()

func _research_card(project: String, status: String, candidate: bool, eligible: bool, ballot: String) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#122337"), DONE_TINT if status == "Researching" else Color("#284661"), 7, 4))
	research_rows.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	var heading := _research_label("%s · %s" % [_research_title(project), status], 15)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(heading)
	var detail: Array = COUNCIL_DETAILS.get(project, ["", ""])
	var description := _research_label(str(detail[1]))
	var excluded: String = str(ECONOMY.COUNCIL_EXCLUSIONS.get(project, ""))
	if not excluded.is_empty():
		description.text += "\nExcludes " + _research_title(excluded)
	description.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(description)
	if not candidate:
		return
	var bar := _research_bar()
	stack.add_child(bar)
	var line := _research_label("", 12)
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(line)
	var lead := _research_label("", 12)
	lead.clip_text = true
	stack.add_child(lead)
	research_live[project] = {"bar": bar, "line": line, "lead": lead}
	var vote := Button.new()
	vote.text = "Voted" if ballot == project else "Vote"
	vote.disabled = not eligible or ballot == project
	HUD.action(vote)
	stack.add_child(vote)
	vote.pressed.connect(_vote_research.bind(project))

func _vote_research(project: String) -> void:
	session.call("request_research_vote", project)
