extends Window
## Concise local player guide. No session or authority dependency.
const E = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const TOPICS = [
	["Getting started", "Overview", "opening start strategy time victory basics crown of the sun quick start"],
	["Economy", "Resources", "metals food crystals antimatter mining stock production galactic credits currency taxes treasury gc"],
	["Economy", "Population", "growth doubling reserve farming starvation settlements habitat"],
	["Economy", "Mining & resource drops", "miner asteroid crystals cargo repair debris"],
	["Economy", "Trade & storage", "freighter logistics import export warehouse thresholds blockade"],
	["Expansion", "Colonization", "settlement colony neutral systems conquest planetless"],
	["Expansion", "Infrastructure", "build upgrades housing refinery farms incubator warehouse"],
	["Fleet", "Ships & building", "fighter miner colony logistics crew build queue costs shipyard cannon wall depot"],
	["Fleet", "Combat", "laser pds armor plating matrix repair retreat"],
	["Interface", "Controls", "keyboard hotkeys camera movement patrol rally attack shift ctrl"],
	["Interface", "Diplomacy", "host guest authority lobby teams ai"],
	["Empire", "Favor & research", "imperial council voting science technology victory rp"]
]
var search_box: LineEdit
var navigation: ItemList
var article_scroll: ScrollContainer
var article: VBoxContainer
var active_topic: int = 0
var in_match: bool = true
var topic_search: Array[String] = []
var indexing_topic: bool = false
var search_fragments: PackedStringArray = []

func _ready() -> void:
	title = "Solarchy Codex"
	theme = HUD.create()
	# Keep document minimum sizes from growing the modal beyond its viewport.
	wrap_controls = false
	borderless = true
	unresizable = true
	transient = true
	exclusive = false
	popup_window = true
	close_requested.connect(hide)
	var frame := PanelContainer.new()
	frame.add_theme_stylebox_override("panel", HUD.surface(Color("#0b1622"), Color("#42647e"), 14, 5))
	add_child(frame)
	frame.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 12)
	frame.add_child(root)
	var heading := HBoxContainer.new()
	heading.add_theme_constant_override("separation", 10)
	root.add_child(heading)
	var emblem := _label(heading, "SOLARCHY  /  CODEX", 20, HUD.ACCENT)
	emblem.autowrap_mode = TextServer.AUTOWRAP_OFF
	emblem.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	emblem.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	emblem.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var version := _label(heading, "v%s" % ProjectSettings.get_setting("application/config/version"), 12, HUD.MUTED)
	version.autowrap_mode = TextServer.AUTOWRAP_OFF
	version.size_flags_horizontal = Control.SIZE_SHRINK_END
	version.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	var close := Button.new()
	close.text = "Close"
	close.custom_minimum_size = Vector2(82, 32)
	close.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	close.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	close.pressed.connect(hide)
	heading.add_child(close)
	root.add_child(HSeparator.new())
	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 14)
	root.add_child(split)
	var nav_panel := _panel(split, Color("#0a1420"), 10)
	nav_panel.custom_minimum_size.x = 218
	var nav := VBoxContainer.new()
	nav.add_theme_constant_override("separation", 8)
	nav_panel.add_child(nav)
	_label(nav, "TOPICS", 12, HUD.ACCENT)
	search_box = LineEdit.new()
	search_box.placeholder_text = "Search Codex…"
	search_box.clear_button_enabled = true
	nav.add_child(search_box)
	navigation = ItemList.new()
	navigation.size_flags_vertical = Control.SIZE_EXPAND_FILL
	navigation.custom_minimum_size.y = 0
	navigation.auto_height = false
	navigation.gui_input.connect(_navigation_motion)
	navigation.add_theme_stylebox_override("selected", _flat(Color("#204253"), 4))
	navigation.add_theme_stylebox_override("selected_focus", _flat(Color("#265369"), 4))
	navigation.add_theme_stylebox_override("hovered", _flat(Color("#172c3d"), 4))
	navigation.add_theme_constant_override("v_separation", 5)
	nav.add_child(navigation)
	if in_match:
		_label(nav, "Match continues while reading.", 11, HUD.MUTED)
	var pane := _panel(split, Color("#0b1622"), 8)
	pane.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	pane.size_flags_vertical = Control.SIZE_EXPAND_FILL
	article_scroll = ScrollContainer.new()
	article_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	article_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	article_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	article_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	article_scroll.clip_contents = true
	article_scroll.get_v_scroll_bar().mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	pane.add_child(article_scroll)
	article = VBoxContainer.new()
	article.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	article.add_theme_constant_override("separation", 10)
	article.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	article.mouse_filter = Control.MOUSE_FILTER_IGNORE
	article_scroll.add_child(article)
	search_box.text_changed.connect(_rebuild_navigation)
	navigation.item_selected.connect(_select_topic)
	_index_topics()
	_rebuild_navigation("")

func _input(event: InputEvent) -> void:
	if visible and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()
		hide()

func _flat(background: Color, margin: int = 6) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = background
	style.set_content_margin_all(margin)
	return style

func _panel(parent: Container, background: Color, margin: int = 9) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _flat(background, margin))
	parent.add_child(p)
	return p

func _label(parent: Container, value: String, points: int = 14, tint: Color = HUD.TEXT) -> Label:
	if indexing_topic:
		search_fragments.append(value)
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", points)
	l.add_theme_color_override("font_color", tint)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func _navigation_motion(event: InputEvent) -> void:
	if event is InputEventMouseMotion:
		var index: int = navigation.get_item_at_position(event.position, true)
		navigation.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if index >= 0 and navigation.is_item_selectable(index) else Control.CURSOR_ARROW

func _rebuild_navigation(query: String) -> void:
	navigation.clear()
	var previous: int = -1
	for i in range(TOPICS.size()):
		var entry: Array = TOPICS[i]
		if not query.strip_edges().is_empty() and not topic_search[i].contains(query.strip_edges().to_lower()):
			continue
		navigation.add_item(str(entry[1]))
		var row: int = navigation.item_count - 1
		navigation.set_item_metadata(row, i)
		navigation.set_item_tooltip(row, str(entry[1]))
		if i == active_topic:
			previous = row
	if previous >= 0:
		navigation.select(previous)
		navigation.ensure_current_is_visible()
		_show_topic(active_topic)
	elif navigation.item_count > 0:
		navigation.select(0)
		_select_topic(0)
	else:
		_clear_article()
		_label(article, "No matching topics", 24, HUD.ACCENT)
		_make_passive(article)
		article_scroll.set_deferred("scroll_vertical", 0)

func _select_topic(index: int) -> void:
	_show_topic(int(navigation.get_item_metadata(index)))

func _clear_article() -> void:
	for child in article.get_children():
		article.remove_child(child)
		child.queue_free()

func _index_topics() -> void:
	var visible_article: VBoxContainer = article
	indexing_topic = true
	topic_search.clear()
	for i in range(TOPICS.size()):
		article = VBoxContainer.new()
		search_fragments = PackedStringArray(TOPICS[i])
		_render_topic(i)
		topic_search.append(" ".join(search_fragments).to_lower())
		article.free()
	article = visible_article
	indexing_topic = false
	search_fragments.clear()

func _show_topic(index: int) -> void:
	active_topic = index
	_clear_article()
	_render_topic(index)
	_make_passive(article)
	article_scroll.set_deferred("scroll_vertical", 0)
	article_scroll.set_deferred("scroll_horizontal", 0)

func _render_topic(index: int) -> void:
	_label(article, str(TOPICS[index][1]), 27)
	article.add_child(HSeparator.new())
	match index:
		0: _overview()
		1: _resources()
		2: _population()
		3: _mining()
		4: _trade()
		5: _expansion()
		6: _infrastructure()
		7: _ships()
		8: _combat()
		9: _controls()
		10: _multiplayer()
		11: _council()

# Keep article links interactive while allowing ordinary text to scroll.
func _make_passive(node: Control) -> void:
	if node is LinkButton:
		return
	node.mouse_filter = Control.MOUSE_FILTER_IGNORE
	for child in node.get_children():
		if child is Control:
			_make_passive(child)

func _section(value: String) -> void:
	_label(article, value, 18, HUD.ACCENT)

func _article_text(parent: Container, value: String, points: int = 14, tint: Color = HUD.TEXT) -> void:
	if not value.contains(HUD.CREDIT_MARKER):
		_label(parent, value, points, tint)
		return
	if indexing_topic:
		search_fragments.append(value.replace(HUD.CREDIT_MARKER, "GC"))
	var rich: RichTextLabel = HUD.currency_label(points, tint)
	parent.add_child(rich)
	HUD.add_credit_text(rich, value, points)

func _body(value: String) -> void:
	_article_text(article, value, 14)

func _note(value: String) -> void:
	var p := _panel(article, Color("#101f2c"), 9)
	var style := _flat(Color("#101f2c"), 9)
	style.border_color = HUD.MUTED.darkened(0.4)
	style.border_width_left = 2
	p.add_theme_stylebox_override("panel", style)
	_label(p, value, 13, HUD.MUTED)

func _table(headers: Array, rows: Array) -> void:
	var grid := GridContainer.new()
	grid.columns = headers.size()
	grid.add_theme_constant_override("h_separation", 0)
	grid.add_theme_constant_override("v_separation", 1)
	article.add_child(grid)
	for h in headers:
		var head := _panel(grid, Color("#142635"), 7)
		head.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var style := _flat(Color("#142635"), 7)
		style.border_color = Color("#345064")
		style.border_width_bottom = 1
		head.add_theme_stylebox_override("panel", style)
		_label(head, str(h), 12, HUD.ACCENT)
	for i in range(rows.size()):
		for value in rows[i]:
			var cell := _panel(grid, Color("#0f1e2b") if i % 2 == 0 else Color("#0b1622"), 7)
			cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			_article_text(cell, str(value), 13)

func _resource_card(resource: String, description: String, display_name: String = "") -> void:
	var p := _panel(article, Color("#0d1a25"), 8)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	p.add_child(row)
	var image := TextureRect.new()
	HUD.fixed_icon(image, HUD.resource_icon(resource, 36), 36)
	row.add_child(image)
	var text := VBoxContainer.new()
	text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(text)
	_label(text, HUD.resource_name(resource) if display_name.is_empty() else display_name, 18, HUD.COLORS[resource])
	_article_text(text, description)

func _related(indices: Array[int]) -> void:
	_section("See also")
	var links := HFlowContainer.new()
	links.add_theme_constant_override("h_separation", 16)
	article.add_child(links)
	for index in indices:
		var link := LinkButton.new()
		link.text = str(TOPICS[index][1]) + " →"
		link.add_theme_color_override("font_color", HUD.ACCENT)
		link.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		link.mouse_force_pass_scroll_events = true
		link.pressed.connect(_follow_topic.bind(index))
		links.add_child(link)

func _follow_topic(index: int) -> void:
	active_topic = index
	search_box.set_text("")
	_rebuild_navigation("")

func _overview() -> void:
	_body("Solarchy is a real-time space strategy game. Build an economy, expand into new systems and lead fleets of autonomous ships.")
	_section("Crown of the Sun")
	_body("Rival factions compete for the favor of a powerful central Empire, initially friendly to everyone. Trade, research and fighting pirates earn favor; aggression can cost it.")
	_table(["Victory", "How to win"], [["Favor", "Reach %.0f Imperial favor." % E.IMPERIAL_FAVOR_MAX], ["Conquest", "Destroy the Imperial capital or become the last surviving side."]])
	_section("Conquest")
	_body("Control 60% of star systems for 60 consecutive seconds or be the last surviving faction. No Empire or pirates. Scramble and Individual research are the defaults; other layouts and Shared research are optional.")
	_section("Campaign preview")
	_body("Chapter 1: follow convoy trail markers, escort the damaged transport away from a scavenger and escape through the alternate gateway. Radio messages appear in chat and play recorded audio when available. Chapters 2–8 are temporary previews.")
	_section("First steps")
	_note("Choose Tutorial for guided exploration, construction, colonization, trade, fleet orders, research and Imperial favor. Follow glowing controls and objects.")
	_table(["Priority", "Action"], [["Economy", "Mine Metals and use station ports for Industry, Agriculture and Habitation."], ["Fleet", "Upgrade your shipyard; build escorts and a Scout."], ["Expansion", "Build a Colony Ship and claim a neutral system."]])
	_note("Pirates become hostile after the opening grace period.")
	_related([1, 5, 7, 11, 9])

func _resources() -> void:
	_resource_card("Metals", "Construction. Mine asteroids or build Industry.")
	_resource_card("Food", "Supports population growth and construction. Stations produce a little Food, and Agriculture adds more.")
	_resource_card("Crystals", "Advanced construction and research. Mine frontier deposits or build researched Incubators at stations with crystal deposits.")
	_resource_card("GC", "Galactic Credits pay for construction and fleet upkeep. Earn them through taxes and trade.", "Galactic Credits")
	_note("The top bar shows shared spendable stock, not cargo aboard ships or depots. Unpaid ships may defect.")
	_related([2, 3, 4, 6])

func _population() -> void:
	_body("Station residents pay taxes, provide ship crews and consume Food. A station produces 0.25 Food/s and supports 750 Pop before housing. Each Habitation level adds 250 Pop capacity and increases growth. Habitable systems grow faster. Running out of Food or space stops growth. Existing residents stay if capacity drops.")
	_body("Planetless systems use orbital housing.")
	_related([1, 5, 6])

func _mining() -> void:
	_body("Harvesters automatically mine permitted ores when storage is available. Right-click an ore-bearing asteroid to target it. Barren rocks contain no ore, and mined-out rocks disappear. Freighters with Auto-Logistics support distant miners.")
	_body("Fly any ship over dropped Metals, Food or Crystals to collect them directly into shared storage. Uncollected amounts remain if storage is full. Floating colored numbers show collected amounts.")
	_related([1, 4, 7])

func _trade() -> void:
	_table(["Freighter mode", "Purpose"], [["Auto-Trade (T)", "Buy and sell with known non-hostile factions."], ["Auto-Logistics (G)", "Move resources within your team and support mining and construction."]])
	_body("In Empire → Trade, enable imports and set import and export stock thresholds for each resource. Player imports are disabled by default. Trade permission starts enabled with the central Empire only; both sides must permit trade. Imperial administration consumes Metals and Crystals to keep its market supplied with buying opportunities. Warehouses increase storage. Trade with the central Empire earns favor.")
	_related([1, 3, 6, 10, 11])

func _expansion() -> void:
	_body("Select a surveyed neutral system to compare its planet count and production modifiers. Build a Colony Ship at a Medium or Large shipyard. Right-click a neutral system or use its Colonize command. The ship becomes a station with a Small shipyard.")
	_body("Build production and supply the new colony. Habitable systems support better population growth; orbital housing supports planetless systems.")
	_note("Stations establish territory. Destroying one removes its claim. Pirates may claim systems or establish frontier outposts.")
	_related([2, 6, 7, 8])

func _infrastructure() -> void:
	_body("Select a station or planet to build. Hover commands for costs, requirements and output.")
	_table(["Building", "Purpose"], [["Industry / Farm", "5 Metal / Food per second per level (base)"], ["Housing", "Population growth"], ["Warehouse", "More storage"], ["Incubator", "Industry module that produces Crystals"], ["Shipyard", "Ship production"], ["Defense Cannon", "Prebuilt static defense; not constructible"], ["Perimeter Wall", "Asteroid-belt barrier"], ["Depot", "Resource buffer"]])
	_body("Defense Cannons cannot be constructed or upgraded. Existing cannons remain operational. Stations can place depot blueprints within owned territory. Confirm a perimeter to queue missing wall sections. Sites wait for resources and share one construction lane with station upgrades. Right-click cancels placement; use Cancel Site to remove a queued ghost.")
	_related([1, 5, 7, 8, 11])

func _ships() -> void:
	_body("Economy buildings have three levels. Miniaturization unlocks levels IV and V.")
	_body("Stations start with three module ports. Expand adds two more. Select a station or one of its modules, then click + to build at that port. The Modules card can also use the first free port. On the overview map, filled markers show completed modules and bright outlines show reserved ports. Zoom in to select modules individually. Ctrl plus a number assigns a module to a control group. Select a completed module to inspect, upgrade or dismantle it. Dismantling returns half of what you paid for the finished structure and its upgrades. Enemy ships can destroy a module without destroying the station. Industry and Agriculture add Metals and Food production; Habitation adds resident capacity and growth; Warehouse adds Metals and Crystals capacity. Laboratories consume Crystals for research. Fortifications fire independently from their ports. More levels increase their damage. Select a shipyard to build ships. Upgrade it to unlock larger hulls; some also require research. Fleet upkeep uses Galactic Credits.")
	_table(["Role", "Purpose"], [["Harvester", "Mine and repair"], ["Freighter", "Trade and logistics"], ["Scout", "Explore"], ["Disruptor", "Hack hostile ships (5 s cast, 60 s cooldown; right-click for auto)"], ["Colony Ship", "Claim systems; no upkeep"], ["Warships", "Protect and attack"]])
	_body("Issue Explore to survey fog. Another order ends exploration until you issue Explore again. Click a ship’s portrait to follow it; pan to stop following.")
	_body("Use Rally to set a launch destination or follow an allied visible target. Construction commands queue one build per eligible structure. Build replacements manually; ship work can be automated, not construction.")
	_body("Hub and Ring preview maps have disconnected regions; combat and vision stay within each region. Gate locations are always charted; live charge status is visible on links touching regions containing your ships or structures. Explore to survey connections, then right-click a known gateway to jump. Charging takes 20 simulation seconds, and ships can be attacked while waiting. The full map is revealed after the match ends.")
	_body("At overview zoom, nearby visible ships of the same faction share a numbered icon. Click it to select those ships; they remain independent. Use control groups or drag a formation line to coordinate movement. Assigning ships or structures to a group removes them from their previous group. Selected owned ships show individual command lines.")
	_related([3, 4, 5, 8, 9, 11])

func _combat() -> void:
	_table(["Order", "Purpose"], [["Attack Move", "Engage along the route"], ["Move", "Travel to a point or follow a non-hostile ship"], ["Guard", "Defend a point, escort a ship or drag a patrol circle"], ["Hold", "Stay in position"]])
	_body("Defensive ships protect nearby allies; aggressive ships actively seek enemies. Damaged ships automatically seek safe repairs unless overridden. Friendly territory repairs ships and structures after %.0f seconds without damage." % E.FRIENDLY_REGEN_DAMAGE_DELAY)
	_body("Pirates are peaceful for two minutes, then become increasingly aggressive until minute four. Destroy outposts to stop their reinforcements.")
	_related([6, 7, 9, 10, 11])

func _controls() -> void:
	_table(["Input", "Action"], [["Left click / drag", "Select / box select"], ["Shift + select / order", "Add selection / queue order"], ["Right click / drag", "Context order / formation"], ["Wheel / middle drag", "Zoom / pan"], ["Ctrl+F", "Follow / focus selection"], ["Tab", "Cycle selected unit or structure types (reverse with Shift)"], ["Space", "Latest actionable notification"], ["F1 / F2 / F3 / F4", "Stations / army / shipyards / Empire"], ["Ctrl + 0–9 / 0–9", "Assign / recall group"]])
	_note("Hover commands for details. Choose Default or Grid, or save a custom hotkey profile in Settings. The match continues while reading the Codex.")
	_related([7, 8, 10])

func _multiplayer() -> void:
	_body("Play solo or with up to eight players and AI factions. The host sets map and difficulty options.")
	_table(["Empire → Diplomacy", "Purpose"], [["Hostile", "Declare war or offer peace"], ["Open Borders", "Permit passage through walls"], ["Vision", "Share vision"], ["Trade", "Permit trade"]])
	_body("The Empire grants vision and trade to every non-hostile empire. Below −80 favor, pirates become friendly and share vision; alignment ends above −75. Click the selected-unit camera to center the map on its subject.")
	_body("Attacking neutral factions requires confirmation. Mutual peace creates a temporary truce.")
	_related([4, 8, 11])

func _council() -> void:
	_section("Imperial favor")
	_body("Trade with the Empire, contribute research and destroy pirates to gain favor. Attacking rivals costs favor; attacking Imperial assets costs more. Favor gradually decays toward zero.")
	_body("The HUD shows favor standings (leader remains visible when collapsed). Empire → Favor shows contributions. Reach %.0f favor to win." % E.IMPERIAL_FAVOR_MAX)
	_section("Research")
	_body("Vote on one of two proposals in Empire → Research. A proposal needs at least half of surviving competing factions to support it. Favor weights competing qualifying votes.")
	_body("Scouts cost 25 Metals; Fighters cost 50 Metals before modifiers. Build a Laboratory in a station module port to unlock research. Each laboratory level consumes local Crystals to produce research points. Shared research unlocks completed technologies for everyone; some exclude alternatives. In Individual research, each faction selects its own project, unlocks and exclusions, pays half the base RP, and retains progress when switching.")
	_note("Shared research: first Council proposals appear after 60 seconds; later proposals wait 10 seconds after completion. The research tab remains locked without a facility; the top-bar indicator appears when one is owned.")
	_related([0, 1, 4, 7, 10])
