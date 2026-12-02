extends RefCounted
## Per-match Empire dialog and war confirmation. Authority owns all rule changes.
const HUD = preload("res://scripts/ui_theme.gd")
const HOTKEYS = preload("res://scripts/command_hotkeys.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const TradeRange = preload("res://scripts/trade_range.gd")

var owner: Control
var session: Node
var local_player: Callable
var empire_color: Callable
var portrait_icon: Callable
var make_label: Callable
var empire_hotkey: Callable
var empire_dialog: Window
var tabs: TabContainer
var council_ui: RefCounted
var empire_rows: VBoxContainer
var diplomacy_rows: VBoxContainer
var diplomacy_signature: String = ""
var war_confirmation: ConfirmationDialog
var empire_controls: Dictionary = {}
var trade_controls: Dictionary = {}
var empire_signature: String = ""

func dialog_visible() -> bool:
	return is_instance_valid(empire_dialog) and empire_dialog.visible

func war_confirmation_visible() -> bool:
	return is_instance_valid(war_confirmation) and war_confirmation.visible

func _state() -> Dictionary:
	return session.get("economy")

func _me() -> int:
	return local_player.call()

func _label(value: String, font_size: int = 14) -> Label:
	return make_label.call(value, font_size)

func build(owner_node: Control, session_node: Node, player_query: Callable, color_query: Callable, portrait_query: Callable, label_factory: Callable, council: RefCounted, hotkey_query: Callable) -> void:
	owner = owner_node
	session = session_node
	local_player = player_query
	empire_color = color_query
	portrait_icon = portrait_query
	make_label = label_factory
	council_ui = council
	empire_hotkey = hotkey_query
	# Size the window from the viewport, never from dynamically added rows.
	empire_dialog = Window.new()
	empire_dialog.title = "Empire"
	empire_dialog.borderless = true
	empire_dialog.theme = owner.theme
	empire_dialog.transient = true
	empire_dialog.exclusive = false
	empire_dialog.popup_window = true
	empire_dialog.unresizable = true
	empire_dialog.wrap_controls = false
	empire_dialog.visible = false
	owner.add_child(empire_dialog)
	empire_dialog.close_requested.connect(empire_dialog.hide)
	empire_dialog.focus_exited.connect(_empire_focus_exited)
	empire_dialog.window_input.connect(_empire_window_input)
	var background := PanelContainer.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#45617b"), 12, 4))
	empire_dialog.add_child(background)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	background.add_child(content)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	content.add_child(header)
	var heading := _label("Empire", 22)
	heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(heading)
	var close := Button.new()
	close.text = "Close"
	close.tooltip_text = "Close Empire (Esc)"
	HUD.action(close)
	header.add_child(close)
	close.pressed.connect(empire_dialog.hide)

	# Each page owns a scroll region; the default entry is Favor.
	tabs = TabContainer.new()
	tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(tabs)
	council_ui.call("build_favor_tab", _tab_page(tabs, "Favor"))
	council_ui.call("build_research_tab", _tab_page(tabs, "Research"))
	council_ui.call("configure_empire_tabs", open, tab_visible)
	tabs.tab_changed.connect(_tab_changed)
	diplomacy_rows = _tab_page(tabs, "Diplomacy")
	var trade_rows: VBoxContainer = _tab_page(tabs, "Trade")
	_build_trade_controls(trade_rows)
	empire_rows = _tab_page(tabs, "Fleet Targets")

func _tab_page(tabs: TabContainer, title: String) -> VBoxContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	tabs.add_child(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 10)
	margin.add_theme_constant_override("margin_right", 10)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	scroll.add_child(margin)
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 6)
	margin.add_child(rows)
	return rows

func _build_trade_controls(parent: VBoxContainer) -> void:
	var hint := _label("Set stock limits for each resource. Freighters with Auto-Trade buy below the import limit and sell above the export limit. Trade needs a permitted non-hostile partner; trading with the Empire earns favor.", 12)
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.modulate = HUD.MUTED
	parent.add_child(hint)
	for resource in ECONOMY.RESOURCES:
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#284661"), 6, 8))
		parent.add_child(panel)
		var group := VBoxContainer.new()
		group.add_theme_constant_override("separation", 4)
		panel.add_child(group)
		var row := HBoxContainer.new()
		group.add_child(row)
		var resource_icon := TextureRect.new()
		HUD.fixed_icon(resource_icon, HUD.resource_icon(resource, 20), 20)
		row.add_child(resource_icon)
		var name_label := _label(HUD.resource_name(resource), 13)
		name_label.modulate = HUD.COLORS[resource]
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		var stock := _label("", 12)
		stock.autowrap_mode = TextServer.AUTOWRAP_OFF
		stock.custom_minimum_size.x = 112.0
		stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(stock)
		var price_row := HBoxContainer.new()
		price_row.custom_minimum_size.x = 78.0
		price_row.alignment = BoxContainer.ALIGNMENT_END
		price_row.add_theme_constant_override("separation", 2)
		row.add_child(price_row)
		var credit_icon := TextureRect.new()
		HUD.fixed_icon(credit_icon, HUD.resource_icon("GC", 12), 12)
		price_row.add_child(credit_icon)
		var price := _label("", 12)
		price.autowrap_mode = TextServer.AUTOWRAP_OFF
		price.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		price_row.add_child(price)
		var slider := TradeRange.new()
		slider.custom_minimum_size.y = 26
		group.add_child(slider)
		var switches := HBoxContainer.new()
		group.add_child(switches)
		var incoming := CheckBox.new()
		incoming.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		switches.add_child(incoming)
		var outgoing := CheckBox.new()
		outgoing.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		switches.add_child(outgoing)
		trade_controls[resource] = {"stock": stock, "price": price, "slider": slider, "import": incoming, "export": outgoing}
		slider.committed.connect(_commit_trade_policy.bind(resource))
		incoming.toggled.connect(_toggle_trade_policy.bind(resource))
		outgoing.toggled.connect(_toggle_trade_policy.bind(resource))

func _commit_trade_policy(minimum: float, maximum: float, resource: String) -> void:
	var entry: Dictionary = trade_controls[resource]
	session.call("request_thresholds", -1, resource, minimum, maximum, entry["import"].button_pressed, entry["export"].button_pressed)

func _toggle_trade_policy(_enabled: bool, resource: String) -> void:
	var entry: Dictionary = trade_controls[resource]
	var slider: TradeRange = entry["slider"]
	slider.import_enabled = entry["import"].button_pressed
	slider.export_enabled = entry["export"].button_pressed
	if slider.import_enabled and slider.export_enabled and slider.lower > slider.upper:
		slider.upper = slider.lower
	slider.queue_redraw()
	_commit_trade_policy(slider.lower, slider.upper, resource)

func _refresh_trade_controls(state: Dictionary) -> void:
	var stock: Dictionary = ECONOMY.empire_station_stock(state, _me())
	var inactive: bool = state.get("eliminated", []).has(_me()) or not state.get("match_result", {}).is_empty()
	for resource in trade_controls:
		var entry: Dictionary = trade_controls[resource]
		var slider: TradeRange = entry["slider"]
		var policy: Dictionary = ECONOMY.empire_trade_policy(state, _me(), resource)
		var capacity: float = ECONOMY.empire_storage_capacity(state, _me(), resource)
		entry["stock"].text = "%s / %s" % [UI_TEXT.resource_amount(float(stock[resource]), 0, true), UI_TEXT.resource_amount(capacity, 0, true)]
		entry["price"].text = "%.2f/t" % ECONOMY.market_price(state, resource)
		var imperial: int = int(state.get("imperial_owner", 0))
		entry["price"].tooltip_text = "Shared market price"
		if imperial > 0 and imperial != _me():
			entry["price"].tooltip_text += "\nImperial buy: %.2f/t · sell: %.2f/t (before export bonus)" % [ECONOMY.trade_price(state, imperial, _me(), resource), ECONOMY.trade_price(state, _me(), imperial, resource)]
		slider.set_stock(float(stock[resource]), capacity, HUD.COLORS[resource])
		slider.enabled = not inactive
		entry["import"].disabled = inactive
		entry["export"].disabled = inactive
		if slider.active_handle < 0:
			slider.import_enabled = bool(policy["import"])
			slider.export_enabled = bool(policy["export"])
			entry["import"].set_pressed_no_signal(slider.import_enabled)
			entry["export"].set_pressed_no_signal(slider.export_enabled)
			slider.set_range(float(policy["min"]), float(policy["max"]))
		entry["import"].text = "Buy below %d%%" % roundi(slider.lower)
		entry["export"].text = "Sell above %d%%" % roundi(slider.upper)

func _diplomacy_action(action: String, other: int, enabled: bool = true) -> void:
	session.call("request_diplomacy", action, other, enabled)

func empire_name(id: int) -> String:
	if id == ECONOMY.PIRATE_OWNER:
		return "Pirates"
	if ECONOMY.is_imperial_owner(session.get("economy"), id):
		return "The Empire"
	var roster: Dictionary = session.get("players")
	return str(roster.get(id, {}).get("name", "Empire %d" % id))

func confirm_war(other: int, ids: Array = [], target: int = -1) -> void:
	if is_instance_valid(war_confirmation):
		return
	war_confirmation = ConfirmationDialog.new()
	var dialog: ConfirmationDialog = war_confirmation
	dialog.title = "Declare war?"
	dialog.borderless = true
	dialog.dialog_text = "Declare war on %s?" % empire_name(other)
	if not ids.is_empty():
		dialog.dialog_text += "\nThe selected armed ships will attack."
	dialog.ok_button_text = "Declare war"
	dialog.theme = owner.theme
	dialog.transient = true
	dialog.exclusive = false
	dialog.popup_window = true
	var parent: Node = empire_dialog if is_instance_valid(empire_dialog) and empire_dialog.visible else owner
	parent.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		if ids.is_empty():
			session.call("request_diplomacy", "hostile", other, true)
		else:
			session.call("request_confirmed_attack", other, ids, target)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
	dialog.close_requested.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(360, 160))

# Checkboxes show confirmed state, not optimistic client-side mutations.
# Restore the displayed value until the next authoritative publication.
func _stance_checkbox(grid: GridContainer, checked: bool, disabled: bool, hint: String, action: Callable) -> void:
	var box := CheckBox.new()
	box.button_pressed = checked
	box.disabled = disabled
	box.tooltip_text = hint
	box.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	box.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(box)
	box.toggled.connect(func(_enabled: bool) -> void:
		box.set_pressed_no_signal(checked)
		action.call())

func _diplomacy_heading(grid: GridContainer, value: String, width: float, centered: bool = true) -> void:
	var label := _label(value, 12)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.custom_minimum_size.x = width
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER if centered else HORIZONTAL_ALIGNMENT_LEFT
	label.modulate = HUD.MUTED
	grid.add_child(label)

func _refresh_diplomacy_rows(state: Dictionary) -> void:
	if not is_instance_valid(diplomacy_rows):
		return
	var active: bool = state.has("diplomacy")
	diplomacy_rows.visible = active
	if not active:
		diplomacy_signature = ""
		return
	var me: int = _me()
	var others: Array = state["teams"].keys()
	others.erase(me)
	others.sort()
	var rows: Array = []
	for id in others:
		var other: int = int(id)
		var entry: Dictionary = state["diplomacy"].get(ECONOMY._diplomacy_pair(me, other), {})
		rows.append([other, empire_name(other), ECONOMY.diplomatic_relation(state, me, other), entry, state.get("eliminated", []).has(other)])
	var signature: String = str([rows, state.get("eliminated", []).has(me), state.get("match_result", {})])
	if signature == diplomacy_signature:
		return
	diplomacy_signature = signature
	for child in diplomacy_rows.get_children():
		diplomacy_rows.remove_child(child)
		child.queue_free()
	var intro_label := _label("Manage relations and permissions with other factions.", 12)
	intro_label.modulate = HUD.MUTED
	diplomacy_rows.add_child(intro_label)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	diplomacy_rows.add_child(grid)
	_diplomacy_heading(grid, "Faction", 145, false)
	_diplomacy_heading(grid, "Hostile", 53)
	_diplomacy_heading(grid, "Open\nBorders", 61)
	_diplomacy_heading(grid, "Vision", 48)
	_diplomacy_heading(grid, "Trade", 48)
	for data in rows:
		var other: int = int(data[0])
		var relation: String = str(data[2])
		var entry: Dictionary = data[3]
		var inactive: bool = bool(data[4]) or state.get("eliminated", []).has(me) or not state.get("match_result", {}).is_empty()
		var hostile: bool = relation == ECONOMY.DIPLO_WAR
		var allied: bool = relation == ECONOMY.DIPLO_ALLIED
		var truce: bool = relation == ECONOMY.DIPLO_TRUCE
		var peace_offer: int = int(entry.get("peace_offer", 0))
		var cooperation_offer: int = int(entry.get("alliance_offer", 0))
		var name_cell := VBoxContainer.new()
		name_cell.add_theme_constant_override("separation", 0)
		name_cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(name_cell)
		var name_label := _label(str(data[1]), 14)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.clip_text = true
		name_label.tooltip_text = str(data[1])
		name_label.modulate = empire_color.call(other)
		name_cell.add_child(name_label)
		var status: String = "Hostile" if hostile else ("Cooperating" if allied else "Neutral")
		if bool(data[4]):
			status = "Eliminated"
		elif truce:
			status = "Truce · %ds left" % maxi(0, ceili(float(entry.get("until", 0.0)) - float(state.get("elapsed", 0.0))))
		elif hostile and peace_offer != 0:
			status = "Peace offered" if peace_offer == me else "Peace requested"
		elif not hostile and not allied and cooperation_offer != 0:
			status = "Offer sent" if cooperation_offer == me else "Offer received"
		var status_label := _label(status, 11)
		status_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		status_label.clip_text = true
		status_label.tooltip_text = status + (" · Repair shared" if allied else "")
		status_label.modulate = Color("#e48a8a") if hostile else (Color("#8ee2a9") if allied else HUD.MUTED)
		name_cell.add_child(status_label)
		var hostile_action: Callable = _diplomacy_action.bind("hostile", other, false) if hostile else confirm_war.bind(other, [], -1)
		var hostile_hint: String = "Request or accept peace (requires mutual consent)." if hostile else "Declare war (confirmation required)."
		if truce:
			hostile_hint = status
		_stance_checkbox(grid, hostile, inactive or truce or (hostile and peace_offer == me), hostile_hint, hostile_action)
		var grant: bool = ECONOMY.open_borders(state, me, other)
		var incoming: bool = ECONOMY.open_borders(state, other, me)
		_stance_checkbox(grid, grant, inactive or hostile, "Allow their ships through your walls. Their permission: " + ("Open" if incoming else "Closed"), _diplomacy_action.bind("open_borders", other, not grant))
		for permission in ["vision", "trade"]:
			var local_enabled: bool = (allied or permission == "trade") and not hostile and bool(entry.get(permission, {}).get(me, true))
			var effective: bool = ECONOMY.diplomacy_allows(state, me, other, permission)
			var hint: String = "%s: %s" % [permission.capitalize(), "Mutually enabled" if effective else "Not mutually enabled"]
			var action: Callable = _diplomacy_action.bind(permission, other, not local_enabled)
			if permission == "trade":
				hint = "Trade with non-hostile forces. Either side can close trade. " + ("Open" if effective else "Closed")
			elif not allied:
				hint = "Request or accept cooperation; mutual acceptance enables vision and repair."
				action = _diplomacy_action.bind("alliance", other, true)
			_stance_checkbox(grid, local_enabled, inactive or hostile or (permission == "vision" and (truce or (not allied and cooperation_offer == me))), hint, action)

func _empire_window_input(event: InputEvent) -> void:
	if war_confirmation_visible():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.is_action_pressed("ui_cancel") or HOTKEYS.chord(event) == int(empire_hotkey.call()):
			empire_dialog.set_input_as_handled()
			empire_dialog.hide()

func toggle() -> void:
	if war_confirmation_visible():
		return
	if dialog_visible():
		empire_dialog.hide()
	else:
		open()

func dismiss_outside(point: Vector2) -> bool:
	if not dialog_visible() or war_confirmation_visible():
		return false
	if owner.get_window().gui_embed_subwindows and Rect2(Vector2(empire_dialog.position), Vector2(empire_dialog.size)).has_point(point):
		return false
	empire_dialog.hide()
	return true

func _empire_focus_exited() -> void:
	# Defer until the focus transfer completes; never dismiss a nested confirmation.
	_close_if_parent_focused.call_deferred()

func _close_if_parent_focused() -> void:
	if dialog_visible() and not war_confirmation_visible() and is_instance_valid(owner) and owner.get_window().has_focus():
		empire_dialog.hide()

func refresh(state: Dictionary) -> void:
	if state.is_empty():
		return
	_refresh_diplomacy_rows(state)
	_refresh_trade_controls(state)
	var counts: Dictionary = ECONOMY.empire_fleet_counts(state, _me())
	var targets: Dictionary = state.get("empire_targets", {}).get(_me(), {})
	var visible_kinds: Array = []
	for kind in ["scout", "fighter", "miner", "construction_ship", "ship", "colony_ship", "science_ship", "cruiser", "destroyer", "railgun_ship"]:
		if ECONOMY.council_ship_available(state, _me(), kind) and (ECONOMY.empire_ship_available(state, _me(), kind, counts) or targets.has(kind)):
			visible_kinds.append(kind)
	var signature: String = str(visible_kinds)
	if signature != empire_signature:
		empire_signature = signature
		empire_controls.clear()
		for child in empire_rows.get_children():
			empire_rows.remove_child(child)
			child.queue_free()
		var hint := _label("Optional automatic ship production. A target replaces missing ships as resources and yards permit; 0 disables replacement. Upkeep shows the ongoing credit cost at the target size.", 12)
		hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		hint.modulate = HUD.MUTED
		empire_rows.add_child(hint)
		var header_panel := PanelContainer.new()
		header_panel.add_theme_stylebox_override("panel", HUD.surface(Color.TRANSPARENT, Color.TRANSPARENT, 4, 3))
		empire_rows.add_child(header_panel)
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 6)
		header_panel.add_child(header)
		var ship_header := _label("Ship", 12)
		ship_header.autowrap_mode = TextServer.AUTOWRAP_OFF
		ship_header.custom_minimum_size.x = 163
		ship_header.modulate = HUD.MUTED
		header.add_child(ship_header)
		var upkeep_header := _label("Upkeep/s", 12)
		upkeep_header.custom_minimum_size.x = 82
		upkeep_header.modulate = HUD.MUTED
		header.add_child(upkeep_header)
		var slider_header := Control.new()
		slider_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		slider_header.custom_minimum_size.x = 45
		header.add_child(slider_header)
		var count_header := _label("Active / queued", 12)
		count_header.autowrap_mode = TextServer.AUTOWRAP_OFF
		count_header.custom_minimum_size.x = 100
		count_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		count_header.modulate = HUD.MUTED
		header.add_child(count_header)
		var target_header := _label("Target", 12)
		target_header.autowrap_mode = TextServer.AUTOWRAP_OFF
		target_header.custom_minimum_size.x = 86
		target_header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		target_header.modulate = HUD.MUTED
		header.add_child(target_header)
		for kind in visible_kinds:
			var panel := PanelContainer.new()
			panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#284661"), 4, 3))
			empire_rows.add_child(panel)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 6)
			panel.add_child(row)
			var portrait := TextureRect.new()
			portrait.texture = portrait_icon.call(kind)
			portrait.custom_minimum_size = Vector2(23, 23)
			portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			row.add_child(portrait)
			var name_label := _label(UI_TEXT.ship_kind_name(kind), 13)
			name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
			name_label.clip_text = false
			name_label.tooltip_text = UI_TEXT.ship_kind_name(kind)
			name_label.custom_minimum_size.x = 134
			row.add_child(name_label)
			var upkeep_cell := HBoxContainer.new()
			upkeep_cell.custom_minimum_size.x = 82
			upkeep_cell.add_theme_constant_override("separation", 3)
			row.add_child(upkeep_cell)
			var credit_icon := TextureRect.new()
			HUD.fixed_icon(credit_icon, HUD.resource_icon("GC", 14), 14)
			upkeep_cell.add_child(credit_icon)
			var upkeep := _label("", 12)
			upkeep.autowrap_mode = TextServer.AUTOWRAP_OFF
			upkeep.modulate = HUD.CREDIT_COLOR
			upkeep.tooltip_text = "Projected upkeep per second at target fleet size"
			upkeep_cell.add_child(upkeep)
			var slider := HSlider.new()
			slider.max_value = ECONOMY.EMPIRE_TARGET_STEPS.size() - 1
			slider.step = 0.005
			slider.tick_count = 0
			slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
			slider.custom_minimum_size.x = 45
			slider.tooltip_text = "Fleet target: drag from 0 to 500 ships, or enter an exact number."
			row.add_child(slider)
			var counter := _label("", 12)
			counter.autowrap_mode = TextServer.AUTOWRAP_OFF
			counter.custom_minimum_size.x = 100
			counter.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
			row.add_child(counter)
			var target_input := SpinBox.new()
			target_input.min_value = 0
			target_input.max_value = 500
			target_input.step = 1
			target_input.custom_minimum_size.x = 86
			target_input.tooltip_text = "Target ships"
			target_input.get_line_edit().add_theme_font_size_override("font_size", 13)
			row.add_child(target_input)
			slider.drag_ended.connect(_empire_slider_released.bind(kind, slider))
			slider.value_changed.connect(_empire_preview.bind(kind, slider, counter, upkeep))
			slider.value_changed.connect(func(value: float) -> void: target_input.set_value_no_signal(ECONOMY.empire_target_at_tick(value)))
			target_input.value_changed.connect(func(value: float) -> void:
				slider.set_value_no_signal(ECONOMY.empire_target_tick(int(value)))
				upkeep.text = "%.1f" % (value * ECONOMY.ship_upkeep(kind))
				session.call("request_empire_target", kind, int(value)))
			empire_controls[kind] = {"slider": slider, "counter": counter, "target": target_input, "upkeep": upkeep}
	for kind in empire_controls:
		var entry: Dictionary = empire_controls[kind]
		var slider: HSlider = entry["slider"]
		var desired: int = int(targets.get(kind, 0))
		var target_input: SpinBox = entry["target"]
		if not slider.has_focus() and not target_input.get_line_edit().has_focus() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			target_input.set_value_no_signal(desired)
			slider.set_value_no_signal(ECONOMY.empire_target_tick(desired))
		var counter: Label = entry["counter"]
		_empire_preview(slider.value, kind, slider, counter, entry["upkeep"])

func _empire_preview(value: float, kind: String, _slider: HSlider, counter: Label, upkeep: Label) -> void:
	var counts: Dictionary = ECONOMY.empire_fleet_counts(_state(), _me())
	var live: int = int(counts["live"].get(kind, 0))
	var queued: int = int(counts["queued"].get(kind, 0))
	var desired: int = ECONOMY.empire_target_at_tick(value)
	upkeep.text = "%.1f" % (float(desired) * ECONOMY.ship_upkeep(kind))
	counter.text = "%d / %d" % [live, queued]
	counter.tooltip_text = "%d active · %d queued" % [live, queued]
	counter.modulate = Color("#8ee2a9") if live + queued >= desired else Color("#e9cb7c")

func _empire_slider_released(changed: bool, kind: String, slider: HSlider) -> void:
	if changed:
		session.call("request_empire_target", kind, ECONOMY.empire_target_at_tick(slider.value))
	slider.release_focus()

func tab_visible(index: int) -> bool:
	return dialog_visible() and is_instance_valid(tabs) and tabs.current_tab == index

func _tab_changed(_index: int) -> void:
	if dialog_visible():
		council_ui.call("refresh", _state())

func open(index: int = 0) -> void:
	if str(session.get("phase")) != "match":
		return
	var viewport: Vector2 = owner.get_viewport_rect().size
	var target := Vector2i(maxi(1, mini(780, int(viewport.x) - 32)), maxi(1, mini(520, int(viewport.y) - 32)))
	tabs.current_tab = index
	# Set the outer dimensions before populating the scroll content.
	empire_dialog.size = target
	refresh(_state())
	if not empire_dialog.visible:
		empire_dialog.popup_centered(target)
	council_ui.call("refresh", _state())
