extends RefCounted
## Local resource header, storage strips and station-only hover presentation.
## Reads simulation queries; never writes authoritative state.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")

var make_label: Callable
var make_population_row: Callable
var state_query: Callable
var local_player: Callable
var system_name: Callable
var global_resource_fills: Dictionary = {}
var global_resource_segments: Dictionary = {}
var global_resource_strips: Dictionary = {}
var global_resource_labels: Dictionary = {}
var global_resource_trends: Dictionary = {}
var global_resource_tiles: Dictionary = {}
var resource_hover_panel: PanelContainer
var resource_hover_label: Label
var hovered_resource: String = ""
var global_population_label: Label
var food_bonus_label: Label
var food_bonus_icon: TextureRect
var food_bonus_close: Label
var population_rate_label: Label
var global_credit_label: Label

func build(row: Container, label_factory: Callable, population_factory: Callable, snapshot_query: Callable, player_query: Callable, name_query: Callable) -> void:
	make_label = label_factory
	make_population_row = population_factory
	state_query = snapshot_query
	local_player = player_query
	system_name = name_query
	_build_global_bar(row)
	global_population_label = _global_stat(row, "0", Color("#b9d9ed"), true)
	_build_credit_stat(row)

func is_built() -> bool:
	return is_instance_valid(global_population_label)

func hide_hover() -> void:
	resource_hover_panel.hide()

func _draw_resource_fill(strip: Control, resource: String) -> void:
	var fraction: float = float(global_resource_fills.get(resource, 0.0))
	var segments: Array = global_resource_segments.get(resource, [])
	strip.draw_rect(Rect2(Vector2.ZERO, strip.size), Color("#081421"))
	var width: float = strip.size.x * fraction
	strip.draw_rect(Rect2(Vector2.ZERO, Vector2(width, strip.size.y)), Color(HUD.COLORS.get(resource, Color("#b9d9ed")), 0.38))
	var x: float = 0.0
	for i in range(segments.size()):
		var segment: Dictionary = segments[i]
		var w: float = width * float(segment["share"])
		if segment.has("color"):
			strip.draw_rect(Rect2(Vector2(x, 0), Vector2(w, strip.size.y)), segment["color"])
		if i > 0:
			strip.draw_line(Vector2(x, 0), Vector2(x, strip.size.y), Color("#081421"), 1.0)
		x += w
	_draw_trend(strip, resource)

func _draw_trend(strip: Control, resource: String) -> void:
	var annual: float = float(global_resource_trends.get(resource, 0.0))
	var displayed: float = roundf(annual * 10.0) / 10.0
	var caption: String = ("%+.1f" % displayed if displayed != 0.0 else "0") + "/s"
	var tint: Color = Color("#8ee2a9") if displayed > 0.0 else (Color("#f49a9a") if displayed < 0.0 else Color.WHITE)
	strip.draw_string(ThemeDB.fallback_font, Vector2(0.0, 11.0), caption, HORIZONTAL_ALIGNMENT_CENTER, strip.size.x, 11, tint)


func _build_global_bar(stats: Container) -> void:
	for resource in ECONOMY.RESOURCES:
		var tile := PanelContainer.new()
		tile.custom_minimum_size.x = 104.0
		tile.add_theme_stylebox_override("panel", HUD.surface(Color("#12233780"), Color("#28466100"), 2, 3))
		stats.add_child(tile)
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 0)
		tile.add_child(stack)
		var line := HBoxContainer.new()
		stack.add_child(line)
		var icon := TextureRect.new()
		HUD.fixed_icon(icon, HUD.resource_icon(resource, 16), 16)
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		line.add_child(icon)
		var value: Label = make_label.call("0", 15)
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.clip_text = true
		value.add_theme_font_size_override("font_size", 15)
		value.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		value.add_theme_color_override("font_color", HUD.COLORS[resource])
		line.add_child(value)
		global_resource_labels[resource] = value
		global_resource_tiles[resource] = tile
		global_resource_fills[resource] = 0.0
		var strip := Control.new()
		strip.custom_minimum_size.y = 14.0
		strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		stack.add_child(strip)
		global_resource_strips[resource] = strip
		global_resource_segments[resource] = []
		strip.draw.connect(_draw_resource_fill.bind(strip, resource))

func _build_credit_stat(parent: Container) -> void:
	var tile := PanelContainer.new()
	tile.custom_minimum_size.x = 80.0
	tile.add_theme_stylebox_override("panel", HUD.surface(Color("#12233780"), Color("#28466100"), 2, 3))
	parent.add_child(tile)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", 0)
	tile.add_child(stack)
	var balance_row := HBoxContainer.new()
	balance_row.add_theme_constant_override("separation", 2)
	balance_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(balance_row)
	var credit_icon := TextureRect.new()
	HUD.fixed_icon(credit_icon, HUD.resource_icon("GC", 16), 16)
	credit_icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	balance_row.add_child(credit_icon)
	global_credit_label = make_label.call("0", 15)
	global_credit_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	global_credit_label.add_theme_color_override("font_color", HUD.CREDIT_COLOR)
	balance_row.add_child(global_credit_label)
	var strip := Control.new()
	strip.custom_minimum_size.y = 14.0
	strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stack.add_child(strip)
	global_resource_strips["credits"] = strip
	strip.draw.connect(_draw_trend.bind(strip, "credits"))
	global_resource_tiles["credits"] = tile

func _global_stat(parent: Container, value: String, tint: Color, population: bool = false) -> Label:
	var tile := PanelContainer.new()
	tile.add_theme_stylebox_override("panel", HUD.surface(Color("#12233780"), Color("#28466100"), 2, 3))
	parent.add_child(tile)
	var label: Label = make_label.call(value, 12)
	label.autowrap_mode = TextServer.AUTOWRAP_OFF
	label.add_theme_color_override("font_color", tint)
	label.mouse_filter = Control.MOUSE_FILTER_PASS
	if population:
		tile.custom_minimum_size.x = 156.0
		label.add_theme_font_size_override("font_size", 15)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
		label.clip_text = false
		label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var stack := VBoxContainer.new()
		stack.add_theme_constant_override("separation", 0)
		tile.add_child(stack)
		var population_row: HBoxContainer = make_population_row.call(stack)
		population_row.add_child(label)
		var food_bonus_row := HBoxContainer.new()
		food_bonus_row.add_theme_constant_override("separation", 1)
		population_row.add_child(food_bonus_row)
		food_bonus_label = make_label.call("(+0%", 11)
		food_bonus_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		food_bonus_label.add_theme_color_override("font_color", Color("#8ee2a9"))
		food_bonus_row.add_child(food_bonus_label)
		food_bonus_icon = TextureRect.new()
		HUD.fixed_icon(food_bonus_icon, HUD.resource_icon("Food", 12), 12)
		food_bonus_row.add_child(food_bonus_icon)
		food_bonus_close = make_label.call(")", 11)
		food_bonus_close.autowrap_mode = TextServer.AUTOWRAP_OFF
		food_bonus_row.add_child(food_bonus_close)
		population_rate_label = make_label.call("0/s", 11)
		population_rate_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		stack.add_child(population_rate_label)
		global_resource_tiles["population"] = tile
	else:
		tile.add_theme_stylebox_override("panel", HUD.surface(Color.TRANSPARENT, Color.TRANSPARENT, 4, 3))
		tile.add_child(label)
	return label

static func resource_delta(p: Dictionary, resource: String) -> float:
	return ECONOMY.rate(p, resource) - ECONOMY.consumption(p, resource)

static func set_resource_delta(label: Label, annual: float, parentheses: bool = false) -> void:
	var displayed: float = roundf(annual * 10.0) / 10.0
	var amount: String = ("+" if displayed > 0.0 else "") + "%.1f" % displayed
	label.text = ("(%s/s)" % amount if displayed != 0.0 else "") if parentheses else amount
	label.visible = not parentheses or displayed != 0.0
	label.add_theme_color_override("font_color", Color("#7cdb9b") if displayed > 0.0 else (Color("#eb8585") if displayed < 0.0 else Color.WHITE))

func _empire_resource_delta(state: Dictionary, resource: String) -> float:
	var player: int = local_player.call()
	var samples: Dictionary = state.get("resource_rates", {}).get(player, {})
	if samples.has(resource):
		return float(samples[resource])
	var total: float = 0.0
	for system in state.get("planets", []):
		if int(system["owner"]) == player:
			total += ECONOMY.rate(system, resource)
	if resource == "Food":
		total -= ECONOMY.empire_residents(state, player) / ECONOMY.POPULATION_PER_FOOD_RATE
	return total


func build_hover(owner: Control) -> void:
	resource_hover_panel = PanelContainer.new()
	resource_hover_panel.z_index = 50
	resource_hover_panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928"), Color("#42647e"), 9))
	owner.add_child(resource_hover_panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	resource_hover_panel.add_child(scroll)
	resource_hover_label = make_label.call("", 12)
	resource_hover_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	resource_hover_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	scroll.add_child(resource_hover_label)
	resource_hover_panel.hide()

static func local_population_rate(p: Dictionary) -> float:
	return float(p.get("demographic_rate", 0.0)) - float(p.get("crew_rate", 0.0))

static func set_population_delta(label: Label, rate: float) -> void:
	label.text = "%+.2f/s" % rate
	label.add_theme_color_override("font_color", Color("#8ee2a9") if rate >= 0.0 else Color("#f49a9a"))

func _local_breakdown(p: Dictionary, resource: String, selected: int) -> String:
	if resource == "population":
		var parts: PackedStringArray = ["%s · Population %+.2f/s" % [system_name.call(selected), local_population_rate(p)],
			"Growth: %+.2f/s before Food · %+.2f/s after Food" % [ECONOMY.station_population_growth(p), float(p.get("demographic_rate", 0.0))]]
		var recruitment: float = float(p.get("crew_rate", 0.0))
		if recruitment > 0.0:
			parts.append("Crew recruitment: −%.2f/s" % recruitment)
		return "\n".join(parts)
	return "%s · %.1f/s production\nWarehouse contribution: %.0f\nOutput: %.1f%%" % [HUD.resource_name(resource), ECONOMY.rate(p, resource), ECONOMY.storage_capacity(p, resource), 100.0 * ECONOMY.production_modifier(p, resource)]

func update_hover(owner: Control, codex: Window, station_details: VBoxContainer, overview_panel: PanelContainer, population_label: Label, production_values: Dictionary, selected: int, planet_query: Callable) -> void:
	if not is_instance_valid(resource_hover_panel):
		return
	if is_instance_valid(codex) and codex.visible:
		resource_hover_panel.hide()
		return
	var mouse: Vector2 = owner.get_global_mouse_position()
	var resource: String = ""
	var local_visible: bool = station_details.is_visible_in_tree() and overview_panel.get_global_rect().has_point(mouse) and not planet_query.call().is_empty()
	if resource.is_empty() and local_visible:
		if population_label.is_visible_in_tree() and population_label.get_parent().get_global_rect().has_point(mouse):
			resource = "local:population"
		else:
			for key in production_values:
				if production_values[key]["row"].is_visible_in_tree() and production_values[key]["row"].get_global_rect().has_point(mouse):
					resource = "local:" + str(key)
					break
	if resource.is_empty() and resource_hover_panel.visible and resource_hover_panel.get_global_rect().has_point(mouse):
		resource = hovered_resource
	if resource.is_empty() or state_query.call().is_empty():
		resource_hover_panel.hide()
		hovered_resource = ""
		return
	if not resource.begins_with("local:") or planet_query.call().is_empty() or not station_details.is_visible_in_tree():
		resource_hover_panel.hide()
		hovered_resource = ""
		return
	var value: String = _local_breakdown(planet_query.call(), resource.trim_prefix("local:"), selected)
	if resource_hover_label.text != value:
		resource_hover_label.text = value
	hovered_resource = resource
	var tile_rect: Rect2 = population_label.get_parent().get_global_rect() if resource == "local:population" else production_values[resource.trim_prefix("local:")]["row"].get_global_rect()
	var viewport: Vector2 = owner.get_viewport_rect().size
	var width: float = minf(420.0, viewport.x - 16.0)
	var available: float = tile_rect.position.y - 8.0
	var height: float = minf(maxf(40.0, available), maxf(105.0, 20.0 * float(value.count("\n") + 2)))
	resource_hover_panel.size = Vector2(width, height).round()
	var popup_y: float = tile_rect.position.y - height
	resource_hover_panel.global_position = Vector2(clampf(tile_rect.position.x, 8.0, viewport.x - width - 8.0), clampf(popup_y, 8.0, maxf(8.0, viewport.y - height - 8.0))).round()
	resource_hover_panel.show()

# All holdings count toward the amount, but only station capacity sets the
# scale. Overflow saturates the strip while retaining category proportions.
static func station_capacity_fill(amount: float, capacity: float) -> float:
	return clampf(amount / capacity, 0.0, 1.0) if capacity > ECONOMY.EPS else 0.0

func refresh(state: Dictionary) -> void:
	var personal: bool = not ECONOMY.campaign_allows(state, int(local_player.call()), "economy")
	if personal:
		for key in global_resource_tiles:
			global_resource_tiles[key].visible = key == "credits"
		global_resource_strips["credits"].hide()
		global_credit_label.text = UI_TEXT.compact_amount(ECONOMY.credit_balance(state, int(local_player.call())))
		global_credit_label.add_theme_color_override("font_color", HUD.CREDIT_COLOR)
		return
	global_resource_strips["credits"].show()
	var totals: Dictionary = ECONOMY.empire_totals(state, local_player.call())
	var credit_income: float = ECONOMY.base_galactic_income(state, int(local_player.call())) + ECONOMY.resident_tax_income(state, int(local_player.call())) - float(totals["upkeep"])
	var unpaid: int = int(totals["unpaid_ships"])
	var credit_balance: float = ECONOMY.credit_balance(state, local_player.call())
	var spendable: Dictionary = ECONOMY.empire_station_stock(state, int(local_player.call()))
	var any_resources: bool = credit_balance != 0.0 or float(totals["population"]) != 0.0
	for resource in ECONOMY.RESOURCES:
		any_resources = any_resources or float(spendable[resource]) != 0.0
	for tile in global_resource_tiles.values():
		tile.visible = any_resources
	if not any_resources and is_instance_valid(resource_hover_panel):
		resource_hover_panel.hide()
	global_credit_label.text = "%s%s" % [UI_TEXT.compact_amount(credit_balance), " !" if unpaid > 0 else ""]
	global_credit_label.add_theme_color_override("font_color", Color("#ff7777") if unpaid > 0 else HUD.CREDIT_COLOR)
	# Credits have no storage ceiling; normalize against the treasury, with
	# the starting balance as a floor to avoid exaggerated near-zero trends.
	global_resource_trends["credits"] = credit_income
	global_resource_strips["credits"].queue_redraw()
	for resource in ECONOMY.RESOURCES:
		var value: float = float(spendable[resource])
		var annual: float = _empire_resource_delta(state, resource)
		global_resource_labels[resource].text = UI_TEXT.resource_amount(value, 0, true)
		var reference: float = float(totals["storage_reference"][resource])
		global_resource_trends[resource] = annual
		global_resource_fills[resource] = station_capacity_fill(value, reference)
		var tile: PanelContainer = global_resource_tiles[resource]
		# A single spendable pool, with no fleet or depot stock in the bar.
		global_resource_segments[resource] = []
		global_resource_strips[resource].queue_redraw()
		tile.tooltip_text = ""
	var population_total: float = ECONOMY.empire_residents(state, int(local_player.call()), true)
	var population_net: float = 0.0
	for p in state.get("planets", []):
		if int(p["owner"]) == local_player.call():
			population_net += local_population_rate(p)
	global_population_label.text = UI_TEXT.compact_amount(population_total)
	set_population_delta(population_rate_label, population_net)
	var modifier: float = ECONOMY.food_growth_modifier(float(spendable["Food"]), float(totals["storage_reference"]["Food"]))
	var percent: int = roundi(modifier * 100.0)
	var tint: Color = Color("#8ee2a9") if percent > 0 else (Color("#f49a9a") if percent < 0 else HUD.MUTED)
	food_bonus_label.text = "(%+d%%" % percent
	food_bonus_label.add_theme_color_override("font_color", tint)
	food_bonus_close.add_theme_color_override("font_color", tint)
	global_population_label.tooltip_text = ""

