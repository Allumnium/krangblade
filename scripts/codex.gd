extends Window
## Local, read-only game encyclopedia. No session or authority dependency.
const E = preload("res://scripts/economy_rules.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")
const TOPICS = [
	["Getting started", "Quick start", "opening start strategy time victory basics"],
	["Economy", "Resources", "metals food crystals antimatter mining stock production galactic credits currency taxes treasury gc"],
	["Economy", "Population", "growth doubling reserve farming starvation settlements habitat"],
	["Economy", "Mining & salvage", "miner asteroid crystals cargo repair debris"],
	["Economy", "Trade & storage", "freighter logistics import export warehouse thresholds blockade"],
	["Expansion", "Colonization", "settlement colony neutral systems conquest planetless"],
	["Expansion", "Infrastructure", "build upgrades housing refinery farms incubator warehouse"],
	["Fleet", "Ships & building", "fighter miner colony logistics crew build queue costs shipyard constructor depot"],
	["Fleet", "Combat", "laser pds armor plating matrix repair retreat"],
	["Interface", "Controls", "keyboard hotkeys camera movement patrol rally attack shift ctrl"],
	["Interface", "Diplomacy", "host guest authority lobby teams ai"]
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
		11: _shield_contest()

# All article elements are informational. Wheel input reaches the scroll pane.
func _make_passive(node: Control) -> void:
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

func _recipe(cost: Dictionary, kind: String = "") -> String:
	var values: PackedStringArray = []
	for resource in E.RESOURCES:
		if cost.has(resource):
			values.append("%.0f %s" % [float(cost[resource]), HUD.resource_name(resource)])
	if not cost.is_empty():
		values.append("{credit} %.0f" % E.construction_credit_cost(cost, kind))
	return " · ".join(values)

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

func _shield_contest() -> void:
	_body("Select Shield Contest in solo setup or the multiplayer lobby. In Crown of the Sun, reaching 240 RP in Energy Shields research triggers an invitation in the top-bar notification bell. Click the bell to approve or decline; the red count tracks unanswered invitations. If at least half of eligible factions approve, all contestants enter and the RTS pauses until the tournament ends. Five-minute fixed facility round; the central module unlocks after 60 seconds. Hold E for five uninterrupted seconds to win. Damage, leaving or contesting resets progress.")
	_table(["Control", "Action"], [["WASD", "Run"], ["Shift", "Walk"], ["Mouse / LMB", "Aim / tap or hold and release to fire"], ["Space", "Dodge"], ["E", "Capture"], ["F1", "Rules"], ["Tab", "Next spectator"]])
	_body("Broken shields disarm marines, who return to their own protected spawn station. Unlimited respawns; recovery takes 5 seconds plus 2 per completed minute, locked on arrival. Only your own spawn station recharges shields after 4 damage-free seconds; weapons are disabled within protected zones. Doors open automatically on approach and walls block movement and plasma. Attacking defeated marines warns, disqualifies below half HP, and is very foul play on death. Tap for 20 damage, hold 1s for 50; equal shot speed, passive heat cooling, 3s overheat lock. Shield hits preserve charging unless broken. Cyan silhouette field and HUD bars show shields and HP. F1 shows rules; Space dodges. Timeout is a draw. Results return to lobby; solo Rematch is available.")

func _overview() -> void:
	_body("Start with a station, Small shipyard, 3 Harvesters and a Freighter. Build your own resource production. Every home system starts with normal Metal and Food production and −50% Crystal production.")
	_table(["Priority", "Action"], [["1. Supplies", "Mine Metals. Build a Farm and keep food in stock."], ["2. Fleet", "Upgrade your shipyard and build a defensive fleet."], ["3. Expand", "Build a Colony and send it to a neutral system."], ["4. Defend", "Protect mining ships, supply routes and stations."]])
	_section("Imperial Council")
	_body("Discovery objectives unlock in order: complete Industry, Farm and Housing upgrades (250 GC), then upgrade a shipyard to Medium (500 GC), then colonize another system (750 GC). Each reward is paid once, including when completed out of order. The Empire objective shows either victory path with Reward: Win. The Empire window opens on the Favor tab with public standings and source breakdowns. Favor starts at zero and drifts toward zero at 1 point per simulation minute; signed contributions shrink proportionally. Completed Imperial trade earns 1 favor per 100 GC settled. Imperial buy/sell quotes vary up to 25% with favor. Destroying pirates earns favor; destroying rival ships and structures costs favor, especially civilian ships. Defenders pay 20% of the normal penalty; Imperial assets triple it. Open the Empire Research tab, top-bar research tile or research notification to vote on the two current proposals. Colored dots show each supporting faction. Your selected proposal's Vote button becomes Abstain to withdraw support. Completed research plays a fanfare. A 30-second cooldown follows each vote or withdrawal; new ballots reset it. AI factions assess their own circumstances and can change votes. Research start, switch and resume notices open research. Tactical notices expire from the bell after 30 s, routine notices after 60 s and favor milestones after 120 s; pending votes remain until answered. Attack notices repeat only after 30 s without damage to that target. Chat retains recent history. Tactical alerts in the bell jump to their location; attack alerts select and follow the surviving friendly target. Each proposal requires at least half of surviving competing factions to vote for it; the Empire does not vote. Losing quorum pauses research without losing work. Favor weights break competition between qualifying proposals. The Research tab shows progress, completed technologies and undiscovered slots. Completing a technology can disable its counterpart. The Empire reveals replacements after completion, resets votes and retains unfinished work unless disabled. Progress and leading contributors are public. AI factions also fund research with physical supplies. Destroying the Imperial capital dissolves the Council and ends research; earned technologies remain. Further missions are pending.")
	_section("Exploration")
	_body("Toggle Explore on a Scout to immediately replace its orders with scouting. Scouts seek nearby unexplored space first, then refresh dark areas, and avoid sensor-detected hostiles. Ship sensors reach twice as far as vision and show flags through fog. Science Vessels have %.0f sight and %.0f sensor range." % [E.sight_radius("science_ship"), E.sensor_radius("science_ship")])
	_section("Victory")
	_body("First surviving faction to reach %.0f Imperial favor wins individually. Open the Empire Favor tab for ranked scores and actual gains/losses by source. Destroy the Imperial capital to win immediately; only the faction credited with its destruction wins. Ordinary conquest ends a match when only one competing side survives. Energy Shields follows normal research; the arena is shelved. An empire is defeated when it loses its stations and cannot establish a new colony. Defeated players can observe the full map. Match results compare cumulative combat, science and economy scores with faction-colored timelines. Score does not determine victory. Search the Codex by title or article text." % E.IMPERIAL_FAVOR_MAX)

func _resources() -> void:
	_resource_card("Metals", "Construction. Mine asteroids or build Industry.")
	_resource_card("Food", "Feeds residents and is used in construction. Build Farms; import shortages.", "Food")
	_resource_card("Crystals", "Advanced construction. Mine pink deposits; Crystal Incubation research unlocks planetary Incubators.")
	_resource_card("GC", "Empire-wide currency for construction and ship upkeep. Income: {credit} %.0f/s plus %.1f%% of resident Pop per second." % [E.BASE_GALACTIC_INCOME, E.RESIDENT_TAX_RATE * 100.0], "Galactic Credits")
	_body("Owned stations share spendable stock and storage capacity. Ship and depot cargo is separate. No free planetary production; build upgrades first.")
	_section("Starting resources")
	var rows: Array = []
	for r in E.RESOURCES:
		rows.append([r, "%.0f" % float(E.STARTING_STOCK[r])])
	rows.append(["{credit}", "%.0f" % E.STARTING_GC])
	_table(["Resource", "Amount"], rows)
	_section("Upkeep")
	_body("Ships need {credit} to remain loyal. Repeated missed wages in the last minute increase defection risk, even between successful payments. After %.0f s continuously unpaid they defect and seek pirates. Stations and gates have no upkeep. Disband releases selected owned ships immediately: they keep cargo and crew, flee and may join pirates. No refund." % E.ROGUE_GRACE_YEARS)
	_body("Freighters may keep loading or unloading continuously, but must wait 3 simulation seconds after their last transfer before reversing cargo direction.")
	_section("Antimatter")
	_body("Science Vessels carry up to 10 Crystals or one Antimatter item (full hold). Deliver Crystals using another cargo ship’s Unload command. Pulsars are temporarily absent from generated maps. Auto-Research (Z) is enabled by default and prepares Crystal supplies from nearby owned cargo ships or a physical station dock. Stationary vessels generate 1 Research Point/s while consuming 0.2 Crystals/s.")
	_body("All factions, including the Empire, unlock technologies only when research reaches 100%. The Empire starts with Fighters and Cruisers instead of locked capital hulls; its Crystal Incubators require research too. Contributions still earn Imperial favor, but there are no early-access rewards. Council project costs vary from 100 to 1,000 RP, displayed on each proposal.")

func _population() -> void:
	_body("Homes start with %.0f residents. Station economic upgrades cost Galactic Credits only; shipyards and PDS retain material requirements. Residents pay taxes, consume Food and provide ship crews. Population has fixed base growth and no capacity or starvation losses." % (E.HOME_POPULATION + E.ORBITAL_HOUSING_POPULATION))
	_table(["Growth source", "Effect"], [["Each station", "+%.1f Pop/s" % E.STATION_POPULATION_GROWTH], ["Each Housing or orbital housing level", "+%.1f Pop/s" % E.HABITATION_POPULATION_GROWTH], ["Habitable or Rich system", "+%.0f%% growth" % (E.HABITABLE_GROWTH_BONUS * 100.0)], ["Empire Food storage", "−100%% at empty; +%.0f%% at half-full" % (E.FOOD_GROWTH_BONUS * 100.0)]])
	_body("Every %.0f resident Pop consume 1 Food/s. Growth scales continuously with Food; empty storage halts growth without killing residents." % E.POPULATION_PER_FOOD_RATE)
	_body("Orbital housing also produces %.2f Food/s per level." % E.ECO_HOUSING_FOOD)

func _mining() -> void:
	_body("Select a Harvester and right-click an asteroid to mine it. Both mining toggles start enabled; Metal takes priority when both ores can be delivered. Direct asteroid orders override the filters. Up to two Harvesters can claim an asteroid; extra direct orders wait for a slot. Manual mining orders redirect partial loads; full holds unload first. Miners only extract ore with warehouse space and can mine another permitted ore if partial cargo cannot unload. Cargo prioritizes nearby owned stations; distant miners may use Freighters. Harvesters lead moving rocks, then mine in place until out of range.")
	_table(["Mining", "Value"], [["Tractor range", "%.0f" % E.TRACTOR_RANGE], ["Station transfer range", "%.0f" % E.STATION_DOCK_RANGE], ["Harvester hold", "%.0f" % E.MINER_CAPACITY], ["Extraction", "%.1f/s" % E.MINER_RATE], ["Mining range (rock surface)", "%.0f" % E.MINING_RANGE], ["Freighter hold", "%.0f" % E.CARGO_CAPACITY]])
	_body("Freighters with Auto-Logistics support team miners and transport internal resources. Freighters pause autonomous travel while receiving nearby cargo and for 3 s after the last pickup, or until full. Existing blocked cargo waits for storage or pickup; resources are not discarded. Asteroids do not block movement.")
	_section("Salvage & repair")
	_body("Damaged ships rest at safe own or allied stations when idle. Friendly station territory regenerates %.1f%% of maximum HP per second, rounded up, including walls and structures. The effect appears in selected unit details." % (E.FRIENDLY_REGEN_FRACTION * 100.0))
	_body("Auto-Salvage collects nearby wreck debris (%.0f t/s for Freighters, %.0f t/s for other eligible hulls). Harvesters prioritize salvage over mining. Mining, Salvage, Auto-Trade, Auto-Logistics and Collect resume after %.0f s. Stop remains a separate pause." % [E.FREIGHTER_TRACTOR_RATE * E.SALVAGE_PICKUP_MULTIPLIER, E.TRACTOR_RATE * E.SALVAGE_PICKUP_MULTIPLIER, E.autocast_duration("salvage")])
	_table(["Repair ship", "HP/s"], [["Harvester", "%.0f" % E.MINER_REPAIR_RATE], ["Science Vessel", "%.0f" % E.SCIENCE_REPAIR_RATE]])

func _trade() -> void:
	_body("Construction draws from all owned station stock. The top bar shows spendable resources only, excluding ship cargo and resource depots. Production and owned-station deposits use combined warehouse capacity. Destroyed warehouses drop resources that no longer fit. Blockades do not stop planetary output. Trade permission defaults to open with non-hostile empires.")
	_body("Auto-Trade (T) buys and sells across teams at discovered stations. Auto-Logistics (G) supports team miners, internal station freight, depots and construction. Both start enabled. Station names appear above their colored overview icons. Diplomatic allies on other teams remain trading partners. Imports pay at pickup; exports pay at delivery and earn a 10% {credit} bonus. Shared prices rise on purchases and fall on sales.")
	_body("Trading Armadas choose one pickup and delivery route for their combined cargo. Freighters dock individually; Auto-Logistics permits local mining, depot and construction support in friendly territory. The fleet reforms before shared travel. Autonomous civilian navigation favors detours around locally detected hostile armed hulls and stations, including pirate bases after the grace period. Manual orders retain priority; avoidance is not guaranteed.")
	_section("Empire → Trade")
	_table(["Setting", "Effect"], [["Import", "Request stock below the minimum (default %.0f%%)." % E.DEFAULT_IMPORT_PERCENT], ["Export", "Offer surplus above the maximum (default %.0f%%)." % E.DEFAULT_EXPORT_PERCENT]])
	_body("Enable Import and Export separately for each resource. Full stations cannot accept more cargo.")
	_section("Warehouse capacity")
	var rows: Array = []
	for i in range(E.WAREHOUSE_CAPACITIES.size()):
		var metal: float = E.BASE_METAL_CAPACITY + E.WAREHOUSE_CAPACITY_PER_LEVEL * i
		rows.append(["Base" if i == 0 else "Level %d" % i, "%.0f" % metal, "%.0f" % float(E.WAREHOUSE_CAPACITIES[i]), "—" if i == 0 else _recipe(E.base_recipe_cost("warehouse", i))])
	_table(["Tier", "Metals", "Crystals", "Cost"], rows)
	_body("Food capacity equals current resident population and is not increased by warehouses.")

func _expansion() -> void:
	_body("Build a Colony at a Medium or larger shipyard. Colonies do not produce food. Select it and right-click a neutral system, or select the system and choose Colonize.")
	_body("Stations orbit halfway from the star to its asteroid belt. The Colony travels to that orbit and transforms in %.0f s. Transformation cannot be canceled. All settlers become residents." % E.COLONY_TRANSFORM_TIME)
	_table(["Colony requirement", "Amount"], [["Settlers", "%.0f Pop" % E.COLONY_POPULATION], ["Cost", _recipe(E._cost("colony_ship", 1), "colony_ship")]])
	_section("New systems")
	_body("Colonies include a Small shipyard, but no free production. Supply food and materials. Planetless systems use orbital housing instead of planetary production. Orbital asteroid belts contain only Metals; Crystal asteroids occur in frontier fields. Planetary Crystal Incubators remain a separate research-unlocked source. Match setup also offers galaxy size, resource abundance, habitability, Empire strength, starting economy and AI difficulty presets. Easy limits pirate expeditions; Normal and Hard prioritize scouting, Imperial trade, research and favor-producing combat, with Hard committing more ships. All difficulties use the same economy and favor rules. Neutral sectors vary by seed; nearby expansion systems are habitable. The setup preview marks the Imperial capital with a crown and habitable neutral systems in green. Pirate presets Mild, Aggressive (default) and Hordes change starting forces and reinforcements; all retain the two-minute grace period.")
	_body("Territory comes from completed stations, not ships. Pirate-controlled stations mark dark-red territory. Territory alone does not block movement. Territory lens defaults to Full; click to cycle Full, Outline and None on the map and minimap. Ship trails show recent observed moving ship traffic in faction colors outside territory, enabled by default. Trails fade over time unless reinforced by continuing traffic.")
	_section("The Empire & pirates")
	_body("The central Empire starts allied with every player. Pirates fly dark red flags. They remain neutral and do not attack for the first two simulation minutes. Between minutes two and four, factions gradually begin hunting and firing; after four minutes all use normal aggressive behavior. They pursue safe prey until destroyed or defended, establish frontier bases and claim neutral stars. Non-sector outposts have skull markers, four blasters and an attached yard. Reinforcements finish at the yard after construction; destroy the installation to stop production. New outposts prefer asteroid patches. Idle pirate fleets periodically regroup near surviving bases or claimed stations. AI factions hunt detected pirates and group compatible freighters and escorts into convoy Armadas.")

func _infrastructure() -> void:
	_body("Select a station to build infrastructure. Select a planet to place an eligible building or PDS on that planet. Both use the same station queue.")
	_body("Right-click eligible station build commands to repeat them automatically. Orders wait until affordable. You can queue multiple production and warehouse tiers. Launched planetary upgrades always land and leave the station queue. Planetary buildings survive station destruction and can be inherited by new colonies. Economic buildings share one GC price per target level; existing level limits apply. PDS and shipyards use separate recipes.")
	_table(["Building", "Purpose"], [["Industry", "Produces Metals"], ["Farm", "Produces Food and supports population"], ["Incubator", "Requires Crystal Incubation research; produces %.2f Crystals/s per level before modifiers" % E.CRYSTALS_PER_LEVEL], ["Housing", "Adds fixed population growth"], ["Warehouse", "Adds 500 Metals and Crystals capacity per level"], ["PDS", "Planetary Defense System: laser attacks nearby hostiles"], ["Shipyard", "Builds ships"]])
	var tier_prices: PackedStringArray = []
	for level in range(1, E.ECONOMY_UPGRADE_CREDIT_COSTS.size() + 1):
		tier_prices.append("%.0f" % E.economy_upgrade_credit_cost(level))
	_body("Building levels 1–6: {credit} %s. Higher repeatable levels cost {credit} %.0f." % [" / ".join(tier_prices), E.economy_upgrade_credit_cost(7)])
	_body("Each production level adds fixed base output, multiplied by the system’s fixed resource modifier. Planet bars share one production clock. Hover commands for cost and output.")
	_note("Station and shipyard queues each hold %d jobs. Unit orders hold %d including the active order. Canceling returns prepaid credits; canceled ship materials drop at the yard." % [E.STATION_QUEUE_LIMIT, E.MAX_UNIT_ORDERS])
	_section("Planet types")
	_table(["Type", "Resources"], [["Desolate", "No primary deposit"], ["Crystal", "Crystals"], ["Metal-rich", "Metals"], ["Habitable", "Food"], ["Rich", "Metals and Food"]])
	_body("System resource modifiers still determine output. Rich worlds accept both metal and organic buildings.")
	_section("Static structures")
	_body("Select a Construction Ship → Build → choose a structure → click the map. Placed blueprints remain visible and fill as Constructors deliver materials. Freighters can resupply them.")
	_table(["Structure", "Use"], [["Resource Depot", "Store physical resources; configure automatic receiving and dispatch. Freighters retrieve needed stock before imports and prefer exports before storing excess."], ["Wall", "Click to place nodes or drag a connected chain. Blue energy fields mark completed walls; closed walls block hostile movement and weapons."], ["Defensive Laser", "Rotates toward hostile targets and fires two forward lasers (5 damage each, 1000 range). Upgrade durability with a Constructor."]])
	_body("Cancel unfinished sites to refund undelivered stock. Delivered materials become salvage. Static structures do not create territory.")

func _ships() -> void:
	_body("Ship details show current task and velocity. Ships accelerate, brake and rotate according to hull size. Railgun Ships have enhanced linear speed, not rotation. Short moves can strafe; cruise is forward-only. Ships may overlap and gently steer apart while moving. Armadas plan a shared slot-relative travel corridor during coordinated moves and trade transit. Leading ships slow for stragglers, which retain catch-up speed; individual final slots, obstacle avoidance, combat and repair remain independent. Escorts cruise with their leader. Guards regroup after combat. Armada attack participants reform after their target is gone unless given another order; AI fleets regroup before redeployment. Select multiple owned mobile ships within mutual sight range and press N to form an Armada; click a member to select the group. N dissolves an existing Armada. Click to place its formation; drag to rotate it. Multiple Armadas and loose ships occupy separate line slots. Zoom out to see one Armada icon with its visible ship count above it and small faction-colored dots over members. Click a visible Armada icon or member to inspect the group; only owned fleets can receive commands. Details show owner, average speed, cargo and behavior of visible members; foreign behavior is limited to observable movement/combat. Its size grows 5% per member, capped at 150%. Icon priority: colony flag, economy cube, combat, specialist, builder. Larger hulls use wider formation slots. Tab / Shift+Tab cycles selected ship types and outlines the active portraits in white. Each type keeps its command card; displayed commands affect every eligible selected ship. Construction Build is bottom-left. Mixed fleets retain individual crew, weapons, cargo and upkeep.")
	_body("Flags show empire color and role (pirate flags are dark red): swords = combat, eye = specialist, cube = economy, wrench = builder, flag = Colony Ship, larger rings = station. Flags fade when zooming in; sensor contacts remain visible. Select the orbiting station itself to manage it.")
	_body("Travel and pursuit share %.0f× forward cruise. Turning reduces speed progressively; strafe and reverse remain slower. Combat ships lead moving targets, close further against fleeing ships and aim inside their shortest weapon range. Pirate groups form Armadas and pursue in formation before engaging independently." % E.CRUISE_SPEED_MULTIPLIER)
	_body("Select a Shipyard to build ships. Factions receive consistent randomly assigned hull designs where variants exist. Upgrade to Medium or Large to unlock more hulls. Destroyers and Railgun Ships appear only when their Council technology is unlocked. Construction reserves local materials, {credit} and crew.")
	var rows: Array = []
	for kind in E.SHIP_KINDS:
		rows.append([UI_TEXT.ship_kind_name(kind), E.size_name(E.ship_size(kind)), _recipe(E._cost(kind, 1), kind), "%.0f" % float(E.CREW_COSTS[kind])])
	_table(["Ship", "Yard", "Cost", "Crew"], rows)
	_section("Control")
	_body("Select one owned ship and click the steering wheel or press Ctrl+D. W/S thrust, A/D turn, Q/E strafe. Hold W to reach cruise speed; turns reduce forward speed progressively. Click/hold to fire within weapon arcs. Esc or Ctrl+D exits. Camera stays centered; automation pauses.")
	_section("Locomotion")
	rows = []
	for kind in E.SHIP_KINDS:
		var motion: Dictionary = E.locomotion_profile(kind)
		rows.append([UI_TEXT.ship_kind_name(kind), "%.0f / %.0f / %.0f" % [motion["forward"], motion["reverse"], motion["strafe"]], "%.0f / %.0f" % [motion["acceleration"], motion["braking"]], "%.0f / %.0f" % [rad_to_deg(motion["turn_speed"]), rad_to_deg(motion["turn_acceleration"])]])
	_table(["Ship", "Fwd / Rev / Strafe", "Accel / Brake", "°/s / °/s²"], rows)
	_section("Additional shipyards")
	rows = []
	for i in range(1, E.MAX_SHIPYARDS + 1):
		rows.append([str(i), _recipe(E._cost("yard", i), "yard")])
	_table(["Slot", "Base cost"], rows)
	_section("Shipyard upgrades")
	rows = []
	for i in range(1, E.MAX_SHIPYARD_LEVEL + 1):
		rows.append([E.size_name(i), "%.0f×" % (E.yard_speed(i) / E.yard_speed(1))])
	_table(["Yard", "Build speed"], rows)
	_body("Set a Rally point for new ships anywhere inside the map, including unexplored space. Click an owned or vision-sharing allied ship or structure to track its moving location; Alt-click for a fixed point. New ships travel to the target's vicinity and resume normal behavior; lost targets clear the rally, so new ships launch at their own shipyard; ships already en route resume normal behavior. Right-click eligible build commands to repeat them, or use Empire → Fleet targets to maintain desired counts of unlocked ships.")
	_section("Fleet upkeep")
	_body("Opening Council choice: Fighter or Harvester upkeep reduction (%.0f RP each, mutually exclusive)." % E.COUNCIL_RESEARCH_COSTS["fleet_standardization"])
	_body("Fleet Targets displays projected GC upkeep per second at the desired ship count.")
	rows = []
	for kind in E.SHIP_KINDS:
		rows.append([UI_TEXT.ship_kind_name(kind), "{credit} %.1f/s" % E.ship_upkeep(kind)])
	_table(["Ship", "Upkeep"], rows)

func _combat() -> void:
	_body("Weapons fire within mount arcs and choose targets independently. Ships favor the shortest mounted weapon’s maximum range, kite shorter-range enemies and circle longer-range enemies. Toggle Weapon arcs lens for selected ships.")
	_body("Defensive: attack in weapon range, chase briefly, protect nearby allies under attack when idle. Aggressive: seek enemies within sensor range when idle. Click the stance card to switch. Explicit combat orders override stance; exploring Scouts avoid hostiles.")
	_table(["Command", "Effect"], [["Attack Move", "Engage enemies along the route."], ["Move", "Prioritize destination; defensive ships only return fire."], ["Guard", "Defend a point or escort a ship in a circular formation with matching facing."], ["Hold", "Maintain position; fire according to stance."], ["Auto-Retreat", "On by default for mobile ships. Seek a safe friendly station at 80% hull or less; idle damaged ships also rest. Explicit Move, Hold and direct control take priority."]])
	_section("Weapons")
	_table(["Weapon", "Damage", "Range", "Arc"], [["Blaster", "%.1f" % E.BLASTER_DAMAGE, "%.0f" % E.LASER_RANGE, "90°"], ["Capital laser", "%.0f" % E.LASER_DAMAGE, "%.0f" % E.LASER_RANGE, "180°"], ["Mining laser", "%.1f" % E.MINER_LASER_DAMAGE, "%.0f" % E.LASER_RANGE, "90°"], ["Missile", "%.0f" % E.MISSILE_DAMAGE, "%.0f" % E.MISSILE_RANGE, "360°"], ["Railgun", "%.0f" % E.RAILGUN_DAMAGE, "%.0f" % E.RAILGUN_RANGE, "30°"], ["PDS", "%.0f" % E.PDS_DAMAGE, "%.0f" % E.PDS_RANGE, "360°"]])
	_section("Defenses")
	_body("Stations have built-in defensive weapons. Arm planets with a Planetary Defense System (PDS) laser to attack nearby hostiles.")
	_body("Ships start without shields. Shield research unlocks 30% max HP shields on mobile ships and 50% on stations; recharge 5%/s after five seconds without damage. Science Vessel Scan reveals an area temporarily.")
	_note("Damaged ships automatically seek safe allied stations or available repair ships within their sensor range. Manual orders suppress withdrawal for 30 seconds; direct control and colony transformation take precedence.")

func _controls() -> void:
	_note("Default hotkeys. Change bindings and camera speed in Settings.")
	_body("Music rises quickly with detected threats and combat, then settles slowly. War adds one intensity level; war with every remaining rival adds two (maximum five). Music volume and mute are independent of game sounds.")
	_table(["Input", "Action"], [["Left click / drag", "Select / box select"], ["Shift + select", "Add to selection"], ["Double-click", "Select visible owned ships of same type"], ["Right click / drag", "Contextual order / facing (one ship) or formation (group)"], ["A / M / P", "Attack / move / patrol"], ["S / H", "Stop / hold"], ["L / D / R", "Load / drop / repair"], ["Shift + order", "Queue command"], ["Tab / Shift+Tab", "Cycle selected unit types or owned stations"], ["Space", "Activate latest actionable notification"], ["Arrows / middle drag", "Pan camera"], ["Mouse wheel", "Zoom"], ["F", "Focus selection"], ["F1 / F2 / F3 / F4", "Stations / army (except scouts) / shipyards / Empire"], ["Ctrl + 0–9", "Assign control group"], ["Shift + 0–9", "Add to group"], ["0–9 / double tap", "Recall / center group"], ["Enter", "Chat and notifications"], ["Esc", "Cancel / return / menu"]])
	_body("Hover commands for costs and requirements. Toggle automatic ship abilities; lit borders show enabled modes. Right-click eligible build cards to repeat construction.")

func _multiplayer() -> void:
	_body("Up to eight independent players or AI empires. Open Empire (F4) for the Diplomacy, Trade and Fleet Targets tabs.")
	_table(["Setting", "Effect"], [["Hostile", "Declare war; clear to offer or accept peace."], ["Open Borders", "Allow the other empire through your walls."], ["Vision", "Request cooperation and shared vision."], ["Trade", "Allow trade with a non-hostile empire; either side may close it."]])
	_body("Neutral attacks require confirmation. Mutual peace starts a 100 s truce. Opening the in-game menu or Codex does not pause the match.")
	_body("All displayed rates and durations use normal (1×) game speed. Station buildings and upgrades require 6 seconds per target level (before bonuses); planetary deliveries add their separate travel time. Ship production times depend on the hull and shipyard.")
