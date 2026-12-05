extends RefCounted
## Objectives and Imperial Council standings; no client-side gameplay mutations.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const OBJECTIVES_WIDTH: float = 370.0
const FAVOR_WIDTH: float = 250.0
const HUD_INSET: float = 8.0
const CONTENT_RIGHT_MARGIN: float = HUD_INSET + 12.0
const COUNCIL_HEADING: String = "EMPIRE FAVOR"
const HEADER_TINT = Color("#b8d9ef")
const OUTLINE = Color("#101824")
const DONE_TINT = Color("#8ee2a9")

var session: Node
var map_canvas: Control
var objectives_overlay: Control
var header_height: float
var world_bottom: float = 0.0
var local_player: Callable
var color_index: Callable
var empire_color: Callable
var objectives_toggle: Button
var favor_toggle: Button
var open_empire_tab: Callable
var empire_tab_visible: Callable
var favor_summary: Label
var favor_grid: GridContainer
var favor_signature: String = ""
var favor_icons: Array[Texture2D] = []
var research_button: Button
var research_name: Label
var research_numbers: Label
var research_progress: ProgressBar
var research_rows: VBoxContainer
var research_signature: String = ""
var research_live: Dictionary = {}
var observed_research: String = ""
var unread_research_start: String = "" # exact displayed message
var research_notice_born: int = 0
var last_notification_tick: int = 0
var previous_research: String = ""
var observed_research_projects: Dictionary = {}
var research_icon: Texture2D
var event_button: Button
var event_badge: Label
var notification_panel: PanelContainer
var notification_rows: VBoxContainer
var notification_signature: String = ""
var notification_seen_serial: int = 0
var notice_source: RefCounted
var event_window: Window
var event_title: Label
var event_description: Label
var event_status: Label
var event_actions: HBoxContainer
var event_approve: Button
var event_decline: Button
var objectives_expanded: bool = true
var favor_expanded: bool = true
var choice_panel: PanelContainer
var choice_rows: VBoxContainer
var choice_signature: String = ""

func build(owner: Control, session_node: Node, canvas: Control, overlay: Control, header: float, player_query: Callable, color_index_query: Callable, color_query: Callable, icon_query: Callable, _population_query: Callable, notice_history_source: RefCounted) -> void:
	session = session_node
	notice_source = notice_history_source
	map_canvas = canvas
	objectives_overlay = overlay
	header_height = header
	local_player = player_query
	color_index = color_index_query
	empire_color = color_query
	objectives_toggle = _make_toggle("−", "Collapse objectives", _toggle_objectives)
	favor_toggle = _make_toggle("−", "Collapse Empire favor standings", _toggle_favor)
	research_icon = icon_query.call("auto_research")
	favor_icons.assign([HUD.resource_icon("GC", 24), icon_query.call("attack"), research_icon, icon_query.call("hold")])
	_build_event_window(owner)
	choice_panel = PanelContainer.new()
	choice_panel.z_index = 6
	choice_panel.add_theme_stylebox_override("panel", HUD.surface(Color("#102337"), Color("#6c9bb7"), 8, 4))
	map_canvas.add_child(choice_panel)
	choice_rows = VBoxContainer.new()
	choice_panel.add_child(choice_rows)
	choice_panel.hide()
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
	_layout_radio_panel()
	if is_instance_valid(notification_panel) and notification_panel.visible:
		_layout_notifications()
	var now: int = Time.get_ticks_msec()
	if now - last_notification_tick >= 1000:
		last_notification_tick = now
		_refresh_events(state)
		_refresh_choices(state)
	if is_instance_valid(research_button):
		var pending: bool = ECONOMY.research_selection_pending(state, int(local_player.call()))
		var pulse_amount: float = (0.5 + 0.5 * sin(float(Time.get_ticks_msec()) * TAU / 1100.0)) if pending else 0.0
		research_button.modulate = Color.WHITE.lerp(Color(1.45, 1.26, 0.75), pulse_amount)

func _local_ballot_pending(state: Dictionary) -> bool:
	var player: int = int(local_player.call())
	return not ECONOMY.individual_research_enabled(state) and ECONOMY.research_selection_pending(state, player)

func dialog_visible() -> bool:
	return is_instance_valid(event_window) and event_window.visible

func _heading_left(font: Font, heading: String) -> float:
	return map_canvas.size.x - CONTENT_RIGHT_MARGIN - font.get_string_size(heading, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x

func _favor_heading_y(_state: Dictionary) -> float:
	var bottom: float = world_bottom if world_bottom > 0.0 else map_canvas.size.y
	return bottom - 12.0

func _favor_content_top(state: Dictionary) -> float:
	var count: int = 0
	for player in state.get("imperial_favor", {}):
		if not state.get("eliminated", []).has(player):
			count += 1
	if not favor_expanded:
		count = mini(count, 1)
	return _favor_heading_y(state) - 42.0 - 18.0 * maxi(0, count - 1)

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
	if (bool(session.get("tutorial_active")) and not state.has("imperial_owner")) or state.is_empty() or state.get("eliminated", []).has(local_player.call()):
		return
	var font: Font = ThemeDB.fallback_font
	var x: float = maxf(HUD_INSET + 8.0, map_canvas.size.x - HUD_INSET - OBJECTIVES_WIDTH)
	var edge: float = map_canvas.size.x - CONTENT_RIGHT_MARGIN
	var y: float = header_height + 24.0
	if state.has("campaign_mission"):
		_draw_heading(font, "OBJECTIVES", y)
		if objectives_expanded:
			_draw_campaign_objectives(state["campaign_mission"], font, x, edge, y + 24.0)
		return
	if not bool(session.get("tutorial_active")):
		_draw_heading(font, "OBJECTIVES", y)
	if objectives_expanded and not bool(session.get("tutorial_active")):
		_draw_victory_objectives(font, x + 8.0, edge, y + 9.0, state)
	y = _favor_heading_y(state)
	x = maxf(HUD_INSET + 8.0, edge - FAVOR_WIDTH)
	if ECONOMY.conquest_enabled(state):
		_draw_heading(font, "TERRITORY CONTROL", y)
		_draw_conquest_standings(state, font, x, edge, _favor_content_top(state) + 18.0)
		return
	_draw_heading(font, COUNCIL_HEADING, y)
	if bool(state.get("imperial_collapsed", false)):
		objectives_overlay.draw_string(font, Vector2(x, y - 21.0), "Empire collapsed · Council dissolved", HORIZONTAL_ALIGNMENT_LEFT, edge - x, 12, HEADER_TINT)
		return
	y = _favor_content_top(state)
	var value: float = ECONOMY.imperial_favor(state, int(local_player.call()))
	var value_text: String = "%+.1f / %.0f" % [value, ECONOMY.IMPERIAL_FAVOR_MAX]
	objectives_overlay.draw_string(font, Vector2(x, y), "Your favor", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HEADER_TINT)
	objectives_overlay.draw_string(font, Vector2(edge - 112.0, y), value_text, HORIZONTAL_ALIGNMENT_RIGHT, 112.0, 13, _favor_color(value))
	_draw_favor_bar(x, y + 7.0, maxf(1.0, edge - x), value)
	_draw_standings(state, font, x, edge, y + 25.0, not favor_expanded)

var campaign_message: Dictionary = {}

func _draw_campaign_objectives(mission: Dictionary, font: Font, x: float, edge: float, y: float) -> void:
	for row in mission.get("objectives", []):
		if row["status"] == "locked":
			continue
		var done: bool = row["status"] == "complete"
		var suffix: String = " ✓" if done else "  %d/%d" % [floori(float(row["progress"])), ceili(float(row["target"]))]
		var label: String = ("Optional: " if bool(row.get("optional", false)) else "") + str(row["text"]) + suffix
		objectives_overlay.draw_string_outline(font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_RIGHT, edge - x, 12, 4, OUTLINE)
		objectives_overlay.draw_string(font, Vector2(x, y), label, HORIZONTAL_ALIGNMENT_RIGHT, edge - x, 12, DONE_TINT if done else HEADER_TINT)
		y += 19.0

# Presentation-only radio panel, independent of the objectives toggle.
var radio_panel: PanelContainer
var radio_portrait: TextureRect
var radio_name: Label
var radio_text: Label

func show_campaign_message(message: Dictionary) -> void:
	campaign_message = message
	if not is_instance_valid(radio_panel):
		radio_panel = PanelContainer.new()
		radio_panel.name = "CampaignRadioPanel"
		radio_panel.z_index = 5
		radio_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radio_panel.add_theme_stylebox_override("panel", HUD.surface(Color("#102337"), Color("#6c9bb7"), 8, 4))
		map_canvas.add_child(radio_panel)
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radio_panel.add_child(row)
		radio_portrait = TextureRect.new()
		radio_portrait.custom_minimum_size = Vector2(112, 112)
		radio_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		radio_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		radio_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(radio_portrait)
		var words := VBoxContainer.new()
		words.mouse_filter = Control.MOUSE_FILTER_IGNORE
		words.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(words)
		radio_name = Label.new()
		radio_name.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radio_name.add_theme_color_override("font_color", HEADER_TINT)
		words.add_child(radio_name)
		radio_text = Label.new()
		radio_text.mouse_filter = Control.MOUSE_FILTER_IGNORE
		radio_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		words.add_child(radio_text)
	var speaker: String = str(message.get("speaker", ""))
	radio_name.text = speaker
	radio_text.text = str(message.get("text", ""))
	radio_portrait.texture = CAMPAIGN.speaker_portrait(speaker, CAMPAIGN.cue_expression(message))
	radio_portrait.visible = radio_portrait.texture != null
	radio_panel.show()
	_layout_radio_panel()

func clear_campaign_message() -> void:
	campaign_message.clear()
	if is_instance_valid(radio_panel):
		radio_panel.hide()

func _layout_radio_panel() -> void:
	if not is_instance_valid(radio_panel) or not radio_panel.visible:
		return
	var bottom: float = world_bottom if world_bottom > 0.0 else map_canvas.size.y
	var width: float = minf(620.0, maxf(1.0, map_canvas.size.x - 32.0))
	radio_panel.size = Vector2(width, 0.0)
	radio_panel.position = Vector2((map_canvas.size.x - width) * 0.5, maxf(header_height, bottom - radio_panel.size.y - 10.0))


func _draw_victory_objectives(font: Font, x: float, edge: float, y: float, _state: Dictionary) -> void:
	if ECONOMY.conquest_enabled(_state):
		objectives_overlay.draw_string(font, Vector2(x, y + 15.0), "- Hold 60% of systems for 60s", HORIZONTAL_ALIGNMENT_RIGHT, edge - x, 12, HEADER_TINT)
		objectives_overlay.draw_string(font, Vector2(x, y + 31.0), "or be the last surviving faction", HORIZONTAL_ALIGNMENT_RIGHT, edge - x, 12, HEADER_TINT)
		return
	objectives_overlay.draw_string(font, Vector2(x, y + 15.0), "- Defeat Empire or earn 100 favor", HORIZONTAL_ALIGNMENT_RIGHT, edge - x, 12, HEADER_TINT)


func _draw_conquest_standings(state: Dictionary, font: Font, x: float, edge: float, y: float) -> void:
	var scores: Dictionary = ECONOMY.conquest_control(state)
	var players: Array = scores.keys()
	players.sort_custom(func(a, b) -> bool: return int(a) < int(b) if scores[a] == scores[b] else float(scores[a]) > float(scores[b]))
	var roster: Dictionary = session.get("players")
	for player in players:
		if state.get("eliminated", []).has(player):
			continue
		var value: float = float(scores[player])
		var caption: String = str(roster.get(player, {}).get("name", "Player %d" % int(player)))
		var amount: String = "%.1f%%" % value
		if state.get("conquest_since", {}).has(player):
			amount += " · %ds" % ceili(ECONOMY.conquest_hold_remaining(state, int(player)))
		objectives_overlay.draw_string_outline(font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, edge - x - 100.0, 12, 4, OUTLINE)
		objectives_overlay.draw_string(font, Vector2(x, y), caption, HORIZONTAL_ALIGNMENT_LEFT, edge - x - 100.0, 12, empire_color.call(int(player)))
		objectives_overlay.draw_string(font, Vector2(edge - 100.0, y), amount, HORIZONTAL_ALIGNMENT_RIGHT, 100.0, 12, HEADER_TINT)
		y += 18.0
		if not favor_expanded:
			break

func _draw_standings(state: Dictionary, font: Font, x: float, edge: float, y: float, leader_only: bool = false) -> void:
	if is_instance_valid(favor_escort_button):
		favor_escort_button.disabled = not ECONOMY.favor_escorts_available(state, int(local_player.call()))
	var roster: Dictionary = session.get("players")
	var players: Array = state.get("imperial_favor", {}).keys()
	players.sort_custom(func(a, b) -> bool:
		var av: float = ECONOMY.imperial_favor(state, int(a))
		var bv: float = ECONOMY.imperial_favor(state, int(b))
		return int(a) < int(b) if av == bv else av > bv)
	var width: float = maxf(1.0, edge - x)
	var name_width: float = maxf(1.0, width * 0.56)
	var bar_width: float = maxf(1.0, width - name_width - 48.0)
	for player in players:
		var id: int = int(player)
		if state.get("eliminated", []).has(id):
			continue
		var name_text: String = str(roster.get(id, {}).get("name", "Player %d" % id))
		if leader_only:
			name_text = "Leader: " + name_text
		var hostile: bool = ECONOMY.empires_hostile(state, int(local_player.call()), id)
		var suffix: String = " (hostile)" if hostile else ""
		var suffix_width: float = font.get_string_size(suffix, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		var label_width: float = maxf(1.0, name_width - suffix_width)
		var value: float = ECONOMY.imperial_favor(state, id)
		var value_text: String = "%+.0f" % value if not is_zero_approx(value) else "0"
		objectives_overlay.draw_string_outline(font, Vector2(x, y), name_text, HORIZONTAL_ALIGNMENT_LEFT, label_width, 12, 4, OUTLINE)
		objectives_overlay.draw_string(font, Vector2(x, y), name_text, HORIZONTAL_ALIGNMENT_LEFT, label_width, 12, empire_color.call(id))
		if hostile:
			var suffix_x: float = x + minf(label_width, font.get_string_size(name_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x)
			objectives_overlay.draw_string_outline(font, Vector2(suffix_x, y), suffix, HORIZONTAL_ALIGNMENT_LEFT, suffix_width, 12, 4, OUTLINE)
			objectives_overlay.draw_string(font, Vector2(suffix_x, y), suffix, HORIZONTAL_ALIGNMENT_LEFT, suffix_width, 12, empire_color.call(id))
		_draw_favor_bar(x + name_width + 4.0, y - 7.0, bar_width, value)
		objectives_overlay.draw_string(font, Vector2(edge - 40.0, y), value_text, HORIZONTAL_ALIGNMENT_RIGHT, 40.0, 12, _favor_color(value))
		y += 18.0
		if leader_only:
			break

func _toggle_objectives() -> void:
	objectives_expanded = not objectives_expanded
	objectives_toggle.text = "−" if objectives_expanded else "+"
	objectives_toggle.tooltip_text = "Collapse objectives" if objectives_expanded else "Expand objectives"
	layout()
	objectives_overlay.queue_redraw()

func configure_empire_tabs(opener: Callable, visibility: Callable) -> void:
	open_empire_tab = opener
	empire_tab_visible = visibility

var favor_escort_button: Button
var favor_funding_button: Button
var favor_purchase_button: Button
var favor_repeat_button: Button
var favor_bounty_rows: VBoxContainer
var favor_bounty_signature: String = ""

func build_favor_tab(stack: VBoxContainer) -> void:
	favor_summary = _research_label("", 13)
	favor_summary.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	stack.add_child(favor_summary)
	favor_grid = GridContainer.new()
	favor_grid.columns = 6
	favor_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	favor_grid.add_theme_constant_override("h_separation", 4)
	favor_grid.add_theme_constant_override("v_separation", 6)
	stack.add_child(favor_grid)
	if bool(session.get("tutorial_active")):
		return
	favor_escort_button = Button.new()
	favor_escort_button.text = "5 Fighter Escorts — 10 Favor"
	favor_escort_button.tooltip_text = "Imperial fighters automatically guard your freighters. One active wing per faction."
	favor_escort_button.pressed.connect(func() -> void: session.call("request_operation", -1, "favor_escorts", ""))
	stack.add_child(favor_escort_button)
	favor_funding_button = Button.new()
	favor_funding_button.text = "Emergency Funding: 500 GC — 5 Favor"
	favor_funding_button.pressed.connect(func() -> void: session.call("request_operation", -1, "favor_funding", ""))
	stack.add_child(favor_funding_button)
	var purchase_row := HBoxContainer.new()
	stack.add_child(purchase_row)
	favor_purchase_button = Button.new()
	favor_purchase_button.text = "Buy 5 Favor — 10,000 GC"
	favor_purchase_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	favor_purchase_button.pressed.connect(func() -> void: session.call("request_operation", -1, "favor_purchase", ""))
	purchase_row.add_child(favor_purchase_button)
	favor_repeat_button = Button.new()
	favor_repeat_button.text = "Repeat: Off"
	favor_repeat_button.tooltip_text = "Automatically buy favor whenever affordable and the cooldown expires."
	favor_repeat_button.pressed.connect(func() -> void:
		var state: Dictionary = session.get("economy")
		var enabled: bool = bool(state.get("favor_purchase_repeat", {}).get(int(local_player.call()), false))
		session.call("request_operation", -1, "favor_purchase_repeat", "off" if enabled else "on"))
	purchase_row.add_child(favor_repeat_button)
	favor_bounty_rows = VBoxContainer.new()
	stack.add_child(favor_bounty_rows)
	favor_bounty_signature = ""

func tutorial_trade_cells() -> Array:
	var controls: Array = []
	if is_instance_valid(favor_grid):
		for i in range(favor_grid.get_child_count()):
			if i % favor_grid.columns == 1:
				controls.append(favor_grid.get_child(i))
	return controls

func _open_favor() -> void:
	if str(session.get("phase")) != "match" or not open_empire_tab.is_valid():
		return
	close_notifications()
	open_empire_tab.call(0)

func _favor_number(value: float) -> String:
	var rounded: float = roundf(value * 10.0) / 10.0
	if is_zero_approx(rounded):
		return "0"
	return ("%+.0f" % rounded) if is_equal_approx(rounded, roundf(rounded)) else ("%+.1f" % rounded)

func _favor_cell(value: String, tint: Color, heading: bool = false, symbol: Texture2D = null) -> void:
	var panel := PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#192e40") if heading else Color("#122337"), Color("#284661"), 4, 5))
	favor_grid.add_child(panel)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	panel.add_child(row)
	if symbol != null:
		var icon := TextureRect.new()
		icon.texture = symbol
		icon.custom_minimum_size = Vector2(18, 18)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		row.add_child(icon)
	var label := _research_label(value, 12)
	label.modulate = tint
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.clip_text = true
	label.tooltip_text = value
	row.add_child(label)

func _refresh_favor(state: Dictionary) -> void:
	if not is_instance_valid(favor_grid) or not empire_tab_visible.is_valid() or not empire_tab_visible.call(0):
		return
	_refresh_favor_services(state)
	var roster: Dictionary = session.get("players")
	var players: Array = state.get("imperial_favor", {}).keys()
	players.sort_custom(func(a, b) -> bool:
		var av: float = ECONOMY.imperial_favor(state, int(a))
		var bv: float = ECONOMY.imperial_favor(state, int(b))
		return int(a) < int(b) if av == bv else av > bv)
	favor_summary.text = "Defeat Empire -or- Earn 100 Favor\nTrade, pirate destruction and research earn favor. Aggression reduces it. Contributions decay toward zero." if not bool(state.get("imperial_collapsed", false)) else "Imperial capital destroyed — match ended."
	if bool(session.get("tutorial_active")):
		favor_summary.text = "Trade, pirate destruction and research earn Imperial favor."
	var rows: Array = []
	var show_other: bool = false
	for player in players:
		var id: int = int(player)
		var totals: Dictionary = ECONOMY.imperial_favor_breakdown(state, id)
		var trade: float = float(totals.get("Imperial trade", 0.0))
		var pirates: float = float(totals.get("Pirate destruction", 0.0))
		var science: float = float(totals.get("Research", 0.0))
		var aggression: float = float(totals.get("Imperial asset destruction", 0.0)) + float(totals.get("Defensive combat", 0.0)) + float(totals.get("Rival asset destruction", 0.0))
		var score: float = ECONOMY.imperial_favor(state, id)
		var other: float = score - trade - pirates - science - aggression
		show_other = show_other or _favor_number(other) != "0"
		var name_text: String = str(roster.get(id, {}).get("name", "Player %d" % id))
		if state.get("eliminated", []).has(id):
			name_text += " (out)"
		elif ECONOMY.empires_hostile(state, int(local_player.call()), id):
			name_text += " (hostile)"
		var values: Array = []
		for value in [trade, pirates, science, aggression, other, score]:
			values.append(_favor_number(float(value)))
		rows.append({"id": id, "name": name_text, "values": values})
	var signature: String = str([show_other, rows])
	if signature == favor_signature:
		return
	favor_signature = signature
	for child in favor_grid.get_children():
		favor_grid.remove_child(child)
		child.queue_free()
	_favor_cell("Faction", HEADER_TINT, true)
	for i in range(4):
		_favor_cell(["Trade", "Pirates", "Research", "Aggression"][i], HEADER_TINT, true, favor_icons[i])
	favor_grid.columns = 7 if show_other else 6
	if show_other:
		_favor_cell("Other", HEADER_TINT, true)
	_favor_cell("Total", HEADER_TINT, true)
	for entry in rows:
		_favor_cell(entry["name"], empire_color.call(int(entry["id"])))
		for i in range(entry["values"].size()):
			if i == 4 and not show_other:
				continue
			var value: String = entry["values"][i]
			_favor_cell(value, _favor_color(float(value)))

func _toggle_favor() -> void:
	favor_expanded = not favor_expanded
	favor_toggle.text = "−" if favor_expanded else "+"
	favor_toggle.tooltip_text = "Collapse Empire favor standings" if favor_expanded else "Expand Empire favor standings"
	objectives_overlay.queue_redraw()

func layout() -> void:
	if not is_instance_valid(objectives_toggle):
		return
	var state: Dictionary = session.get("economy")
	var font: Font = ThemeDB.fallback_font
	var height: float = ceilf(font.get_height(13))
	var active: bool = (not bool(session.get("tutorial_active")) or state.has("imperial_owner")) and not state.is_empty() and not state.get("eliminated", []).has(local_player.call())
	objectives_toggle.visible = active and not bool(session.get("tutorial_active"))
	objectives_toggle.position = Vector2(_heading_left(font, "OBJECTIVES") - height - 4.0, roundf(header_height + 24.0 - font.get_ascent(13)))
	objectives_toggle.size = Vector2(height, height)
	favor_toggle.visible = active and not state.has("campaign_mission") and not bool(state.get("imperial_collapsed", false))
	favor_toggle.position = Vector2(_heading_left(font, "TERRITORY CONTROL" if ECONOMY.conquest_enabled(state) else COUNCIL_HEADING) - height - 4.0, roundf(_favor_heading_y(state) - font.get_ascent(13)))
	favor_toggle.size = Vector2(height, height)
	_layout_notifications()
	_layout_choice_panel()

func _layout_choice_panel() -> void:
	if not is_instance_valid(choice_panel) or not choice_panel.visible:
		return
	var extent: Vector2 = choice_panel.get_combined_minimum_size()
	choice_panel.size = extent
	choice_panel.position = Vector2(maxf(8.0, (map_canvas.size.x - extent.x) * 0.5), 60.0)

func _choice_button(row: HBoxContainer, label: String, action: Callable, disabled: bool = false) -> void:
	var button := Button.new()
	button.text = label
	button.disabled = disabled
	button.focus_mode = Control.FOCUS_NONE
	HUD.action(button)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.custom_minimum_size.y = 36.0
	row.add_child(button)
	button.pressed.connect(action)

func _choice_details(row: HBoxContainer, action: Callable) -> void:
	var stack: VBoxContainer = row.get_parent() as VBoxContainer
	if row.get_child_count() == 0:
		row.hide()
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	stack.add_child(footer)
	var button := Button.new()
	button.text = "Details"
	button.flat = true
	button.focus_mode = Control.FOCUS_NONE
	button.add_theme_font_size_override("font_size", 11)
	button.pressed.connect(action)
	footer.add_child(button)

func _choice_row(message: String, sender: String = "", sender_id: int = 0, suffix: String = "") -> HBoxContainer:
	var stack := VBoxContainer.new()
	choice_rows.add_child(stack)
	var label := Label.new()
	label.text = message
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size.x = minf(310.0, maxf(160.0, map_canvas.size.x - 32.0))
	stack.add_child(label)
	if not sender.is_empty():
		var name_label := Label.new()
		name_label.text = sender
		name_label.modulate = empire_color.call(sender_id)
		name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		stack.add_child(name_label)
		if not suffix.is_empty():
			var status := Label.new()
			status.text = suffix
			status.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			stack.add_child(status)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	stack.add_child(row)
	return row

func _refresh_choices(state: Dictionary) -> void:
	if not is_instance_valid(choice_panel):
		return
	var me: int = int(local_player.call())
	var offers: Array = []
	var roster: Dictionary = session.get("players")
	if not state.is_empty() and state.get("match_result", {}).is_empty() and not state.get("eliminated", []).has(me):
		for pair in state.get("diplomacy", {}):
			if pair.x != me and pair.y != me:
				continue
			var other: int = pair.y if pair.x == me else pair.x
			if state.get("eliminated", []).has(other):
				continue
			var entry: Dictionary = state["diplomacy"][pair]
			for action in ["peace"]:
				var proposer: int = int(entry.get(action + "_offer", 0))
				if proposer == other or proposer == me:
					offers.append([other, action, proposer == other, str(roster.get(other, {}).get("name", "Empire" if ECONOMY.is_imperial_owner(state, other) else "Player %d" % other))])
	var projects: Array = ECONOMY.research_state_for(state, int(local_player.call())).get("proposals", {}).keys() if _local_ballot_pending(state) else []
	var cooldown: bool = not projects.is_empty() and ECONOMY.research_vote_remaining(state, me) > 0.0
	var signature: String = str([offers, projects, cooldown])
	if signature == choice_signature:
		return
	choice_signature = signature
	for child in choice_rows.get_children():
		choice_rows.remove_child(child)
		child.queue_free()
	# Incoming choices precede outgoing status and research; each remains until resolved.
	for incoming in [true, false]:
		for offer in offers:
			if bool(offer[2]) != incoming:
				continue
			var other: int = int(offer[0])
			var action: String = str(offer[1])
			var name: String = "Truce" if action == "peace" else "Cooperation"
			var row: HBoxContainer = _choice_row("%s offer from" % name if incoming else "%s offer sent to" % name, str(offer[3]), other, "" if incoming else "Pending")
			if incoming:
				_choice_button(row, "Accept", Callable(session, "request_diplomacy").bind("accept_" + action, other, true))
				_choice_button(row, "Decline", Callable(session, "request_diplomacy").bind("decline_" + action, other, true))
				if action == "peace":
					_choice_button(row, "Always Decline", Callable(session, "request_diplomacy").bind("always_decline_peace", other, true))
			_choice_details(row, open_empire_tab.bind(2))
	if not projects.is_empty():
		var row: HBoxContainer = _choice_row("Council research vote")
		for project in projects:
			_choice_button(row, _research_title(str(project)), _vote_research.bind(str(project)), cooldown)
		_choice_details(row, _open_research)
	choice_panel.visible = choice_rows.get_child_count() > 0
	_layout_choice_panel()

func refresh(state: Dictionary) -> void:
	layout()
	_refresh_research(state)
	_refresh_events(state)
	if not ECONOMY.conquest_enabled(state):
		_refresh_favor(state)
	_refresh_choices(state)

const COUNCIL_DETAILS = {
	"crystal_incubation": ["Unlock Crystal Incubators","Build planetary Crystal Incubators."],
	"fleet_standardization": ["Halve Fighter Upkeep","Fighter upkeep reduced by 50%."],
	"harvester_standardization": ["Halve Harvester Upkeep","Harvester upkeep reduced by 50%."],
	"railgun_technology": ["Unlock Railgun Ship","Build Railgun Ships."],
	"destroyer_doctrine": ["Unlock Destroyer","Build Destroyers."],
	"planetary_engineering": ["Miniaturization","Unlocks levels IV and V for all economy buildings."],
	"planetary_enrichment": ["Upgrade Habitable Worlds to Rich","Converts Habitable worlds to Rich worlds."],
	"reinforced_hulls": ["Medium & Large Ship Armor +1","Medium and large ships gain one armor point."],
	"shield": ["Unlock Energy Shields","Ships gain shields equal to 30% of maximum HP; stations gain 50%."],
	"pirate_early_warning": ["Reveal Pirates Through Fog","Reveals pirate positions through fog of war."],
	"autonomous_peacekeepers": ["Deploy Imperial Trade Escorts","Deploys autonomous Imperial trade escorts."]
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
	research_button.visible = false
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

# The badge counts actionable ballots/invitations and unread research starts.
# Ballots clear on response; research-start alerts clear when research is viewed.
func build_event_header(row: Container, bell_icon: Texture2D) -> void:
	event_button = Button.new()
	event_button.custom_minimum_size = Vector2(42, 40)
	event_button.focus_mode = Control.FOCUS_NONE
	event_button.icon = bell_icon
	event_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	event_button.expand_icon = true
	event_button.add_theme_constant_override("icon_max_width", 24)
	HUD.action(event_button)
	row.add_child(event_button)
	event_button.tooltip_text = "Research votes and Imperial events"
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
	_build_notifications()

func _build_event_window(owner: Control) -> void:
	event_window = Window.new()
	event_window.borderless = true
	event_window.theme = owner.theme
	event_window.transient = true
	event_window.exclusive = false
	event_window.popup_window = true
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

func _build_notifications() -> void:
	notification_panel = PanelContainer.new()
	notification_panel.z_index = 12
	notification_panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#45617b"), 8, 4))
	map_canvas.add_child(notification_panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 5)
	notification_panel.add_child(content)
	content.add_child(_research_label("Notifications", 15))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	content.add_child(scroll)
	notification_rows = VBoxContainer.new()
	notification_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(notification_rows)
	notification_panel.hide()

func _layout_notifications() -> void:
	if not is_instance_valid(notification_panel) or not is_instance_valid(event_button) or not notification_panel.visible:
		return
	var anchor: Rect2 = event_button.get_global_rect()
	var origin: Vector2 = map_canvas.get_global_rect().position
	var width: float = minf(340.0, maxf(1.0, map_canvas.size.x - 16.0))
	var y: float = anchor.end.y - origin.y + 4.0
	notification_panel.position = Vector2(clampf(anchor.end.x - origin.x - width, 8.0, maxf(8.0, map_canvas.size.x - width - 8.0)), y)
	notification_panel.size = Vector2(width, minf(300.0, maxf(1.0, map_canvas.size.y - y - 8.0)))

func notifications_contain(point: Vector2) -> bool:
	return is_instance_valid(notification_panel) and notification_panel.visible and notification_panel.get_global_rect().has_point(point)

func close_notifications() -> bool:
	if not is_instance_valid(notification_panel) or not notification_panel.visible:
		return false
	notification_panel.hide()
	return true

func dismiss_notifications_outside(point: Vector2) -> void:
	if not notifications_contain(point) and is_instance_valid(event_button) and not event_button.get_global_rect().has_point(point):
		close_notifications()

func _open_events() -> void:
	if str(session.get("phase")) != "match" or close_notifications():
		return
	notification_panel.show()
	notification_signature = ""
	_layout_notifications()
	_refresh_events(session.get("economy"))

func _open_contest_event() -> void:
	close_notifications()
	var viewport: Vector2 = map_canvas.get_viewport_rect().size
	var target := Vector2i(maxi(1, mini(460, int(viewport.x) - 32)), maxi(1, mini(340, int(viewport.y) - 32)))
	event_window.popup_centered(target)

func _notification_row(message: String, tint: Color, action: Callable = Callable()) -> void:
	if action.is_valid():
		var button := Button.new()
		button.text = message
		button.clip_text = true
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		button.tooltip_text = message
		button.focus_mode = Control.FOCUS_NONE
		HUD.action(button, tint)
		notification_rows.add_child(button)
		button.pressed.connect(_activate_notification.bind(action))
	else:
		var label := _research_label(message, 12)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.modulate = tint
		notification_rows.add_child(label)

func activate_latest_notification() -> bool:
	for entry in notice_source.call("notification_entries"):
		if entry.has("alert"):
			_activate_notification(Callable(notice_source, "jump_notification").bind(entry["alert"]))
			return true
		if entry.get("action", "") == "research":
			_activate_notification(_open_research)
			return true
		if entry.get("action", "") == "favor":
			_activate_notification(_open_favor)
			return true
	if _local_ballot_pending(session.get("economy")):
		_activate_notification(_open_research)
		return true
	return false

func _activate_notification(action: Callable) -> void:
	close_notifications()
	action.call()

func _refresh_notification_rows(ballot_pending: bool, invitation_pending: bool) -> void:
	if not is_instance_valid(notification_panel) or not notification_panel.visible:
		return
	var signature: String = str([ballot_pending, invitation_pending, unread_research_start, notice_source.get("notification_revision")])
	if signature == notification_signature:
		return
	notification_signature = signature
	for child in notification_rows.get_children():
		notification_rows.remove_child(child)
		child.queue_free()
	if not unread_research_start.is_empty():
		_notification_row(unread_research_start + "  ›", DONE_TINT, _open_research)
	if ballot_pending:
		_notification_row("Research vote available  ›", HEADER_TINT, _open_research)
	if invitation_pending:
		_notification_row("Imperial event awaiting response  ›", HEADER_TINT, _open_contest_event)
	var entries: Array = notice_source.call("notification_entries")
	for entry in entries:
		var message: String = str(entry["text"]).replace("{credit}", "GC")
		if entry.has("alert"):
			_notification_row(message, entry["tint"], Callable(notice_source, "jump_notification").bind(entry["alert"]))
		elif entry.get("action", "") == "research":
			if message != unread_research_start:
				_notification_row(message + "  ›", entry["tint"], _open_research)
		elif entry.get("action", "") == "favor":
			_notification_row(message + "  ›", entry["tint"], _open_favor)
		else:
			_notification_row(message, entry["tint"])
	if notification_rows.get_child_count() == 0:
		_notification_row("No notifications yet.", HUD.MUTED)
	_layout_notifications()

func _vote_event(approve: bool) -> void:
	session.call("request_shield_contest_vote", approve)

func _refresh_events(state: Dictionary) -> void:
	if not is_instance_valid(event_window):
		return
	var player: int = int(local_player.call())
	var contest: Dictionary = state.get("shield_contest", {})
	var voting: bool = contest.get("phase", "") == "voting" and not bool(state.get("imperial_collapsed", false)) and state.get("match_result", {}).is_empty()
	var entrants: Array = contest.get("entrants", [])
	var votes: Dictionary = contest.get("votes", {})
	var eligible: bool = voting and entrants.has(player) and not state.get("eliminated", []).has(player) and not ECONOMY.is_imperial_owner(state, player)
	var research: Dictionary = ECONOMY.research_state_for(state, int(local_player.call()))
	var ballot_pending: bool = _local_ballot_pending(state)
	var active: String = str(research.get("active", ""))
	var can_notify: bool = not state.is_empty() and not bool(state.get("imperial_collapsed", false)) and state.get("match_result", {}).is_empty() and not state.get("eliminated", []).has(player)
	var now: int = Time.get_ticks_msec()
	notice_source.call("expire_notifications", now)
	if not can_notify:
		observed_research = ""
		previous_research = ""
		observed_research_projects.clear()
		unread_research_start = ""
	else:
		if not active.is_empty() and active != observed_research:
			var title: String = _research_title(active)
			if not previous_research.is_empty() and previous_research != active and not research.get("completed", []).has(previous_research):
				unread_research_start = ("Research switching to %s" if ECONOMY.individual_research_enabled(state) else "Vote passed, research switching to %s") % title
			elif observed_research_projects.has(active):
				unread_research_start = ("Research resuming on %s" if ECONOMY.individual_research_enabled(state) else "Vote passed, research resuming on %s") % title
			else:
				unread_research_start = ("Research starting on %s" if ECONOMY.individual_research_enabled(state) else "Vote passed, research starting on %s") % title
			observed_research_projects[active] = true
			research_notice_born = now
			notice_source.call("post_research_start", unread_research_start)
			previous_research = active
		observed_research = active
		if (empire_tab_visible.is_valid() and empire_tab_visible.call(1)) or now - research_notice_born >= 60000:
			unread_research_start = ""
	event_actions.visible = eligible
	if not voting:
		event_title.text = "No active invitations"
		event_description.text = "New Imperial events will appear here."
		event_status.text = ""
		return
	var yes: int = 0
	for id in entrants:
		if bool(votes.get(id, false)):
			yes += 1
	event_title.text = "Shield Contest"
	event_description.text = "The Imperial Council invites competing factions to a marine arena tournament. If at least half approve, all entrants join and the RTS pauses until the contest ends.\n\nWinner: +15 Imperial Favor."
	var response: String = "Awaiting your response" if not votes.has(player) else ("You approved" if bool(votes[player]) else "You declined")
	if not eligible:
		response = "You are not eligible to vote"
	event_status.text = "%d / %d approvals required · %s" % [yes, ceili(float(entrants.size()) / 2.0), response]
	event_approve.disabled = votes.has(player) and bool(votes.get(player, false))
	event_decline.disabled = votes.has(player) and not bool(votes.get(player, false))

func build_research_tab(stack: VBoxContainer) -> void:
	research_rows = stack
	research_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	(research_rows.get_parent() as Control).size_flags_vertical = Control.SIZE_EXPAND_FILL
	research_rows.add_theme_constant_override("separation", 4)

func _open_research() -> void:
	if str(session.get("phase")) != "match" or not open_empire_tab.is_valid():
		return
	close_notifications()
	unread_research_start = ""
	open_empire_tab.call(1)
	_refresh_events(session.get("economy"))

func _research_title(project: String) -> String:
	if project == "autonomous_peacekeepers" and (ECONOMY.individual_research_enabled(session.get("economy")) or ECONOMY.conquest_enabled(session.get("economy"))):
		return "Deploy Trade Escorts"
	return str(COUNCIL_DETAILS.get(project, ["No active research"])[0])

func _refresh_research(state: Dictionary) -> void:
	if not is_instance_valid(research_button):
		return
	var unlocked: bool = ECONOMY.has_research_facility(state, int(local_player.call()))
	research_button.visible = unlocked
	if not unlocked:
		if is_instance_valid(research_rows) and research_signature != "facility_locked":
			research_signature = "facility_locked"
			research_live.clear()
			for child in research_rows.get_children():
				research_rows.remove_child(child)
				child.queue_free()
			var message := _research_label("Build a research facility to unlock research", 16)
			message.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			message.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			message.size_flags_vertical = Control.SIZE_EXPAND_FILL
			message.custom_minimum_size.y = 180.0
			research_rows.add_child(message)
		return
	var research: Dictionary = ECONOMY.research_state_for(state, int(local_player.call()))
	var active: String = str(research.get("active", ""))
	var individual: bool = ECONOMY.individual_research_enabled(state)
	var collapsed: bool = bool(state.get("imperial_collapsed", false))
	var cost: float = float(research.get("cost", 0.0))
	var progress: float = float(research.get("progress", 0.0))
	var proposal_wait: float = ECONOMY.research_proposal_remaining(state)
	var active_title: String = "Council dissolved" if collapsed else (("Choose research" if individual else "Vote for research") if active.is_empty() and not research.get("proposals", {}).is_empty() else _research_title(active))
	if proposal_wait > 0.0 and not collapsed:
		active_title = "First proposals" if research.get("revealed", []).is_empty() else "Next proposals"
	research_name.text = active_title
	research_progress.max_value = maxf(cost, 1.0)
	research_progress.value = progress if not active.is_empty() else 0.0
	research_numbers.text = ("Choose a project" if individual else "Vote needed · Click to vote") if ECONOMY.research_selection_pending(state, int(local_player.call())) else ("%d / %d RP" % [floori(progress), roundi(cost)] if not active.is_empty() else "—")
	if proposal_wait > 0.0 and not collapsed:
		research_numbers.text = "%ds" % ceili(proposal_wait)
	research_button.tooltip_text = active_title + "\n" + research_numbers.text + "\nOpen research"
	if not is_instance_valid(research_rows) or not empire_tab_visible.is_valid() or not empire_tab_visible.call(1):
		return
	var player: int = int(local_player.call())
	var proposals: Dictionary = research.get("proposals", {})
	var completed: Array = research.get("completed", [])
	var revealed: Array = research.get("revealed", proposals.keys())
	var ballot: String = active if individual else str(research.get("ballots", {}).get(player, ""))
	var contest: Dictionary = state.get("shield_contest", {})
	var eligible: bool = ECONOMY.research_voter_eligible(state, player) and not collapsed and state.get("match_result", {}).is_empty()
	var signature: String = str([individual, active, proposals, completed, revealed, ballot, eligible, collapsed, contest, ceili(proposal_wait)])
	if signature != research_signature:
		research_signature = signature
		_build_research_rows(active, proposals, completed, revealed, ballot, eligible, collapsed, contest, proposal_wait, individual)
	var cooldown: float = ECONOMY.research_vote_remaining(state, player)
	var tally: Dictionary = ECONOMY.shared_research_tally(state).get("projects", {})
	var required: int = ECONOMY.research_votes_required(state)
	for project in research_live:
		var item: Dictionary = research_live[project]
		var vote: Button = item["vote"]
		var vote_label: String = ("Active" if project == active else "Research") if individual else "Vote"
		vote.text = "%s  %ds" % [vote_label, ceili(cooldown)] if cooldown > 0.0 else vote_label
		vote.disabled = not eligible or ballot == project or cooldown > 0.0
		var mask: Control = item["mask"]
		mask.set_meta("fraction", clampf(cooldown / ECONOMY.RESEARCH_VOTE_COOLDOWN, 0.0, 1.0))
		mask.queue_redraw()
		var project_cost: float = float(proposals.get(project, 0.0))
		var amount: float = progress if project == active else float(research.get("paused_progress", {}).get(project, 0.0))
		var bar: ProgressBar = item["bar"]
		bar.max_value = maxf(project_cost, 1.0)
		bar.value = amount
		var contributions: Dictionary = research.get("contributions", {}).get(project, {})
		var votes: Dictionary = tally.get(project, {})
		if not individual:
			_refresh_voter_dots(item["voters"], project, state, research.get("ballots", {}))
		var line: Label = item["line"]
		line.text = "%d / %d RP" % [floori(amount), roundi(project_cost)] if individual else "%d/%d RP  ·  Votes %d/%d  ·  Weight %.0f" % [floori(amount), roundi(project_cost), int(votes.get("voters", 0)), required, float(votes.get("weight", 0.0))]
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
		line.tooltip_text = "Saved progress: %.1f RP" % amount if individual else "Your contribution: %.1f RP\n%s" % [float(contributions.get(player, 0.0)), lead.text]

func _build_research_rows(active: String, proposals: Dictionary, completed: Array, revealed: Array, ballot: String, eligible: bool, collapsed: bool, contest: Dictionary, proposal_wait: float = 0.0, individual: bool = false) -> void:
	research_live.clear()
	for child in research_rows.get_children():
		research_rows.remove_child(child)
		child.queue_free()
	if collapsed:
		research_rows.add_child(_research_label("Council dissolved", 16))
	else:
		research_rows.add_child(_research_label("Individual research · Research facilities contribute to your selected project" if individual else "Council ballot · 50% support required", 13))
		for project in proposals:
			if not completed.has(project):
				_research_card(str(project), "Researching" if project == active else ("Available" if individual else "Candidate"), true, eligible, ballot, individual)
		if proposals.is_empty():
			research_rows.add_child(_research_label("Next proposals in %ds" % ceili(proposal_wait) if proposal_wait > 0.0 else "No remaining proposals"))
	if not collapsed and contest.get("phase", "") == "voting":
		var invitation := Button.new()
		invitation.text = "Shield Contest invitation"
		HUD.action(invitation)
		invitation.pressed.connect(_open_contest_event)
		research_rows.add_child(invitation)
	research_rows.add_child(HSeparator.new())
	var history := GridContainer.new()
	history.columns = 2
	history.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	research_rows.add_child(_research_label("Completed / excluded" if individual else "Completed / undiscovered", 13))
	research_rows.add_child(history)
	for project in ECONOMY.research_catalog(session.get("economy")):
		if proposals.has(project) and not collapsed and not completed.has(project):
			continue
		var locked: bool = completed.has(ECONOMY.COUNCIL_EXCLUSIONS.get(project, ""))
		var known: bool = completed.has(project) or revealed.has(project) or locked
		var status: String = "Complete" if completed.has(project) else ("Disabled" if locked else "Inactive")
		var tile := _research_label(("%s · %s" % [_research_title(project), status]) if known else "?", 12)
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tile.clip_text = true
		tile.mouse_filter = Control.MOUSE_FILTER_STOP
		var detail: String = "Deploys autonomous escorts for your own freighters." if (individual or ECONOMY.conquest_enabled(session.get("economy"))) and project == "autonomous_peacekeepers" else str(COUNCIL_DETAILS[project][1])
		tile.tooltip_text = "%s · %s\n%s" % [_research_title(project), status, detail] if known else "Undiscovered technology"
		tile.modulate = DONE_TINT if completed.has(project) else HUD.MUTED
		history.add_child(tile)

func _research_card(project: String, status: String, candidate: bool, eligible: bool, ballot: String, individual: bool = false) -> void:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HUD.surface(Color("#122337"), DONE_TINT if status == "Researching" else Color("#284661"), 4, 4))
	research_rows.add_child(panel)
	var stack := VBoxContainer.new()
	panel.add_child(stack)
	stack.add_theme_constant_override("separation", 2)
	var header := HBoxContainer.new()
	stack.add_child(header)
	var title: String = _research_title(project)
	var heading := _research_label("%s · %s" % [title, status], 14)
	heading.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var detail: Array = COUNCIL_DETAILS.get(project, ["", ""])
	heading.mouse_filter = Control.MOUSE_FILTER_STOP
	heading.tooltip_text = "Deploys autonomous escorts for your own freighters." if (individual or ECONOMY.conquest_enabled(session.get("economy"))) and project == "autonomous_peacekeepers" else str(detail[1])
	var excluded: String = str(ECONOMY.COUNCIL_EXCLUSIONS.get(project, ""))
	if not excluded.is_empty():
		var description := _research_label("Disables " + _research_title(excluded), 12)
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
	lead.hide()
	stack.add_child(lead)
	research_live[project] = {"bar": bar, "line": line, "lead": lead}
	var voters := HBoxContainer.new()
	voters.alignment = BoxContainer.ALIGNMENT_END
	voters.add_theme_constant_override("separation", 3)
	header.add_child(voters)
	research_live[project]["voters"] = voters
	var vote := Button.new()
	vote.text = "Research" if individual else "Vote"
	vote.disabled = not eligible or ballot == project
	vote.tooltip_text = ("Active project" if ballot == project else "Select project; previous progress is saved") if individual else ("Your current vote" if ballot == project else "Support this proposal")
	HUD.action(vote)
	header.add_child(vote)
	vote.custom_minimum_size.x = 108
	var mask := Control.new()
	mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vote.add_child(mask)
	mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mask.draw.connect(_draw_vote_cooldown.bind(mask))
	research_live[project]["vote"] = vote
	research_live[project]["mask"] = mask
	vote.pressed.connect(_vote_research.bind(project))

func _refresh_voter_dots(container: HBoxContainer, project: String, state: Dictionary, ballots: Dictionary) -> void:
	var voters: Array = []
	for id in ballots:
		if str(ballots[id]) == project and ECONOMY.research_voter_eligible(state, int(id)):
			voters.append(int(id))
	voters.sort()
	var signature: String = str(voters)
	if str(container.get_meta("voter_signature", "")) == signature:
		return
	container.set_meta("voter_signature", signature)
	for child in container.get_children():
		container.remove_child(child)
		child.queue_free()
	var roster: Dictionary = session.get("players")
	for id in voters:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(12, 12)
		dot.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		dot.mouse_filter = Control.MOUSE_FILTER_PASS
		dot.tooltip_text = str(roster.get(id, {}).get("name", "Player %d" % id))
		var style := StyleBoxFlat.new()
		style.bg_color = empire_color.call(id)
		style.set_corner_radius_all(6)
		dot.add_theme_stylebox_override("panel", style)
		container.add_child(dot)

func _draw_vote_cooldown(mask: Control) -> void:
	var fraction: float = float(mask.get_meta("fraction", 0.0))
	if fraction > 0.0:
		mask.draw_rect(Rect2(Vector2(0, mask.size.y - 3), Vector2(mask.size.x * fraction, 3)), HUD.ACCENT)

func _vote_research(project: String) -> void:
	session.call("request_research_vote", project)

func _refresh_favor_services(state: Dictionary) -> void:
	if not is_instance_valid(favor_funding_button):
		return
	var me: int = int(local_player.call())
	favor_escort_button.disabled = not ECONOMY.favor_escorts_available(state, me)
	var funding_cooldown: float = ECONOMY.emergency_funding_remaining(state, me)
	favor_funding_button.disabled = not ECONOMY.emergency_funding_available(state, me)
	favor_funding_button.text = "Emergency Funding: 500 GC — 5 Favor" + (" · %ds" % ceili(funding_cooldown) if funding_cooldown > 0.0 else "")
	var cooldown: float = ECONOMY.favor_purchase_remaining(state, me)
	var repeating: bool = bool(state.get("favor_purchase_repeat", {}).get(me, false))
	favor_purchase_button.disabled = not ECONOMY.favor_purchase_available(state, me)
	favor_purchase_button.text = "Buy 5 Favor — 10,000 GC" + (" · %ds" % ceili(cooldown) if cooldown > 0.0 else "")
	favor_repeat_button.text = "Repeat: On" if repeating else "Repeat: Off"
	favor_repeat_button.disabled = not repeating and not ECONOMY.favor_purchase_eligible(state, me)
	var roster: Dictionary = session.get("players")
	var rows: Array = []
	for target in state.get("imperial_favor", {}):
		var id: int = int(target)
		var remaining: int = ceili(ECONOMY.bounty_remaining(state, id))
		if remaining <= 0 and (id == me or not ECONOMY.empires_hostile(state, me, id) or state.get("eliminated", []).has(id)):
			continue
		rows.append([id, str(roster.get(id, {}).get("name", "Player %d" % id)), remaining, int(state.get("imperial_bounties", {}).get(id, {}).get("budget", 0)), ECONOMY.bounty_available(state, me, id)])
	var signature: String = str(rows)
	if signature == favor_bounty_signature:
		return
	favor_bounty_signature = signature
	for child in favor_bounty_rows.get_children():
		favor_bounty_rows.remove_child(child)
		child.queue_free()
	favor_bounty_rows.add_child(_research_label("Imperial Bounty — 20 Favor", 13))
	if rows.is_empty():
		favor_bounty_rows.add_child(_research_label("No hostile rivals eligible", 12))
	for row in rows:
		if int(row[2]) > 0:
			favor_bounty_rows.add_child(_research_label("%s · %ds · %d GC remaining" % [row[1], row[2], row[3]], 12))
			continue
		var button := Button.new()
		button.text = "Place bounty on " + str(row[1])
		button.disabled = not bool(row[4])
		button.tooltip_text = "180 seconds; up to 2,000 GC paid for destroying the target's assets."
		button.pressed.connect(Callable(session, "request_operation").bind(-1, "favor_bounty", str(row[0])))
		favor_bounty_rows.add_child(button)
