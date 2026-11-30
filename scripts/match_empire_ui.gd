extends RefCounted
## Per-match Empire dialog and war confirmation. Authority owns all rule changes.
const HUD = preload("res://scripts/ui_theme.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const TradeRange = preload("res://scripts/trade_range.gd")

var owner: Control
var session: Node
var local_player: Callable
var empire_color: Callable
var portrait_icon: Callable
var make_label: Callable
var empire_dialog: Window
var empire_rows: VBoxContainer
var diplomacy_rows: VBoxContainer
var diplomacy_signature: String = ""
var war_confirmation: ConfirmationDialog
var empire_controls: Dictionary = {}
var trade_controls: Dictionary = {}
var empire_signature: String = ""
var council_rows: VBoxContainer
var council_signature: String = ""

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

func build(owner_node: Control, session_node: Node, player_query: Callable, color_query: Callable, portrait_query: Callable, label_factory: Callable) -> void:
	owner = owner_node
	session = session_node
	local_player = player_query
	empire_color = color_query
	portrait_icon = portrait_query
	make_label = label_factory
	# Size the window from the viewport, never from dynamically added rows.
	empire_dialog = Window.new()
	empire_dialog.title = "Empire"
	empire_dialog.borderless = true
	empire_dialog.theme = owner.theme
	empire_dialog.transient = true
	empire_dialog.exclusive = true
	empire_dialog.unresizable = true
	empire_dialog.wrap_controls = false
	empire_dialog.visible = false
	owner.add_child(empire_dialog)
	empire_dialog.close_requested.connect(empire_dialog.hide)
	empire_dialog.window_input.connect(_empire_window_input)
	var background := PanelContainer.new()
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#45617b"), 12, 4))
	empire_dialog.add_child(background)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	background.add_child(content)
	var heading := Label.new()
	heading.text = "Empire"
	heading.add_theme_font_size_override("font_size", 20)
	content.add_child(heading)
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 12)
	content.add_child(split)
	var diplomacy_scroll := ScrollContainer.new()
	diplomacy_scroll.custom_minimum_size.x = 360
	diplomacy_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplomacy_scroll.size_flags_stretch_ratio = 1.0
	diplomacy_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	split.add_child(diplomacy_scroll)
	diplomacy_rows = VBoxContainer.new()
	diplomacy_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplomacy_rows.add_theme_constant_override("separation", 3)
	var left := VBoxContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	diplomacy_scroll.add_child(left)
	left.add_child(diplomacy_rows)
	left.add_child(HSeparator.new())
	_build_trade_controls(left)
	left.add_child(HSeparator.new())
	council_rows = VBoxContainer.new()
	left.add_child(council_rows)
	split.add_child(VSeparator.new())
	var fleet := VBoxContainer.new()
	fleet.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fleet.size_flags_stretch_ratio = 1.2
	split.add_child(fleet)
	fleet.add_child(_label("Fleet targets", 18))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	fleet.add_child(scroll)
	empire_rows = VBoxContainer.new()
	empire_rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empire_rows.add_theme_constant_override("separation", 3)
	scroll.add_child(empire_rows)
	var close := Button.new()
	close.text = "Close"
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	HUD.action(close)
	content.add_child(close)
	close.pressed.connect(empire_dialog.hide)

func _build_trade_controls(parent: VBoxContainer) -> void:
	parent.add_child(_label("Empire trade", 18))
	parent.add_child(_label("Import below minimum · Export above maximum", 12))
	for resource in ECONOMY.RESOURCES:
		var row := HBoxContainer.new()
		parent.add_child(row)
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
		parent.add_child(slider)
		var switches := HBoxContainer.new()
		parent.add_child(switches)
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
		entry["import"].text = "Import %d%%" % roundi(slider.lower)
		entry["export"].text = "Export %d%%" % roundi(slider.upper)

func _diplomacy_action(action: String, other: int, enabled: bool = true) -> void:
	session.call("request_diplomacy", action, other, enabled)

func empire_name(id: int) -> String:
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
	dialog.exclusive = true
	var parent: Node = empire_dialog if is_instance_valid(empire_dialog) and empire_dialog.visible else owner
	parent.add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		if ids.is_empty():
			session.call("request_diplomacy", "hostile", other, true)
		else:
			session.call("request_confirmed_attack", other, ids, target)
		dialog.queue_free())
	dialog.canceled.connect(dialog.queue_free)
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
	diplomacy_rows.add_child(_label("Diplomacy", 18))
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 6)
	grid.add_theme_constant_override("v_separation", 8)
	diplomacy_rows.add_child(grid)
	_diplomacy_heading(grid, "Force", 115, false)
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
		status_label.modulate = Color("#e48a8a") if hostile else HUD.MUTED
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
	if event.is_action_pressed("ui_cancel"):
		empire_dialog.set_input_as_handled()
		empire_dialog.hide()

func refresh(state: Dictionary) -> void:
	if state.is_empty():
		return
	_refresh_diplomacy_rows(state)
	_refresh_trade_controls(state)
	_refresh_council(state)
	var counts: Dictionary = ECONOMY.empire_fleet_counts(state, _me())
	var targets: Dictionary = state.get("empire_targets", {}).get(_me(), {})
	var visible_kinds: Array = []
	for kind in ["scout", "fighter", "miner", "construction_ship", "ship", "colony_ship", "science_ship", "cruiser", "destroyer", "railgun_ship"]:
		if ECONOMY.empire_ship_available(state, _me(), kind, counts) or targets.has(kind):
			visible_kinds.append(kind)
	var signature: String = str(visible_kinds)
	if signature != empire_signature:
		empire_signature = signature
		empire_controls.clear()
		for child in empire_rows.get_children():
			empire_rows.remove_child(child)
			child.queue_free()
		var header_panel := PanelContainer.new()
		header_panel.add_theme_stylebox_override("panel", HUD.surface(Color.TRANSPARENT, Color.TRANSPARENT, 4, 3))
		empire_rows.add_child(header_panel)
		var header := HBoxContainer.new()
		header.add_theme_constant_override("separation", 6)
		header_panel.add_child(header)
		var ship_header := _label("Ship", 12)
		ship_header.autowrap_mode = TextServer.AUTOWRAP_OFF
		ship_header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ship_header.modulate = HUD.MUTED
		header.add_child(ship_header)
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
			slider.value_changed.connect(_empire_preview.bind(kind, slider, counter))
			slider.value_changed.connect(func(value: float) -> void: target_input.set_value_no_signal(ECONOMY.empire_target_at_tick(value)))
			target_input.value_changed.connect(func(value: float) -> void:
				slider.set_value_no_signal(ECONOMY.empire_target_tick(int(value)))
				session.call("request_empire_target", kind, int(value)))
			empire_controls[kind] = {"slider": slider, "counter": counter, "target": target_input}
	for kind in empire_controls:
		var entry: Dictionary = empire_controls[kind]
		var slider: HSlider = entry["slider"]
		var desired: int = int(targets.get(kind, 0))
		var target_input: SpinBox = entry["target"]
		if not slider.has_focus() and not target_input.get_line_edit().has_focus() and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
			target_input.set_value_no_signal(desired)
			slider.set_value_no_signal(ECONOMY.empire_target_tick(desired))
		var counter: Label = entry["counter"]
		_empire_preview(slider.value, kind, slider, counter)

func _empire_preview(value: float, kind: String, _slider: HSlider, counter: Label) -> void:
	var counts: Dictionary = ECONOMY.empire_fleet_counts(_state(), _me())
	var live: int = int(counts["live"].get(kind, 0))
	var queued: int = int(counts["queued"].get(kind, 0))
	var desired: int = ECONOMY.empire_target_at_tick(value)
	counter.text = "%d / %d" % [live, queued]
	counter.tooltip_text = "%d active · %d queued" % [live, queued]
	counter.modulate = Color("#8ee2a9") if live + queued >= desired else Color("#e9cb7c")

func _empire_slider_released(changed: bool, kind: String, slider: HSlider) -> void:
	if changed:
		session.call("request_empire_target", kind, ECONOMY.empire_target_at_tick(slider.value))
	slider.release_focus()

func open() -> void:
	if str(session.get("phase")) != "match":
		return
	var viewport: Vector2 = owner.get_viewport_rect().size
	var target := Vector2i(maxi(1, mini(980, int(viewport.x) - 32)), maxi(1, mini(620, int(viewport.y) - 32)))
	# Set the outer dimensions before populating the scroll content.
	empire_dialog.size = target
	refresh(_state())
	empire_dialog.popup_centered(target)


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

func _refresh_council(state: Dictionary) -> void:
	if not is_instance_valid(council_rows):
		return
	var research: Dictionary = state.get("shared_research", {})
	council_rows.visible = not research.get("proposals", {}).is_empty()
	if not council_rows.visible:
		return
	var tally: Dictionary = ECONOMY.shared_research_tally(state)
	var active: String = str(research.get("active", ""))
	var ballot: String = str(research.get("ballots", {}).get(_me(), ""))
	var eligible: bool = ECONOMY._research_voter_eligible(state, _me()) and state.get("match_result", {}).is_empty()
	var contest: Dictionary = state.get("shield_contest", {})
	var signature: String = str([contest, active, ballot, eligible, research.get("completed", []), research.get("proposals", {}), roundi(float(research.get("progress", 0.0))), tally])
	if signature == council_signature:
		return
	council_signature = signature
	for child in council_rows.get_children():
		council_rows.remove_child(child)
		child.queue_free()
	council_rows.add_child(_label("Imperial Council", 18))
	var active_name: String = str(COUNCIL_DETAILS.get(active, ["No active research"])[0])
	council_rows.add_child(_label("%s · %d / %d RP" % [active_name, roundi(float(research.get("progress", 0.0))), roundi(float(research.get("cost", 0.0)))], 12))
	for project in ECONOMY.COUNCIL_TECHNOLOGIES:
		var detail: Array = COUNCIL_DETAILS[project]
		var excluded: String = str(ECONOMY.COUNCIL_EXCLUSIONS.get(project, ""))
		var complete: bool = research.get("completed", []).has(project)
		var locked: bool = research.get("completed", []).has(excluded)
		var button := Button.new()
		button.text = str(detail[0]) + (" · Complete" if complete else " · Locked" if locked else " · Voted" if ballot == project else "")
		button.disabled = not eligible or complete or locked or not research.get("proposals", {}).has(project)
		button.tooltip_text = str(detail[1])
		if not excluded.is_empty():
			button.tooltip_text += "\nExclusive with " + str(COUNCIL_DETAILS[excluded][0])
		HUD.action(button)
		council_rows.add_child(button)
		button.pressed.connect(_vote_council.bind(str(project)))
	if contest.get("phase", "") == "voting":
		council_rows.add_child(_label("Shield Contest vote", 16))
		var yes: int = 0
		for id in contest.get("entrants", []):
			if bool(contest.get("votes", {}).get(id, false)):
				yes += 1
		council_rows.add_child(_label("%d / %d approvals required" % [yes, ceili(float(contest.get("entrants", []).size()) / 2.0)], 12))
		var vote := CheckBox.new()
		vote.text = "Approve Shield Contest"
		vote.button_pressed = bool(contest.get("votes", {}).get(_me(), false))
		vote.disabled = not contest.get("entrants", []).has(_me())
		council_rows.add_child(vote)
		vote.toggled.connect(func(approve: bool) -> void: session.call("request_shield_contest_vote", approve))
	var abstain := Button.new()
	abstain.text = "Abstain"
	abstain.disabled = not eligible or ballot.is_empty()
	HUD.action(abstain)
	council_rows.add_child(abstain)
	abstain.pressed.connect(_vote_council.bind(""))

func _vote_council(project: String) -> void:
	session.call("request_research_vote", project)
