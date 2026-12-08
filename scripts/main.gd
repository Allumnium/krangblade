extends Control
## Solarchy menu and lobby view; networking is owned by /root/GameSession.

const RULES = preload("res://scripts/lobby_rules.gd")
const MAP = preload("res://scripts/planet_map.gd")
const REGIONAL_VIEW = preload("res://scripts/regional_view.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const FOG_OF_WAR = preload("res://scripts/fog_of_war.gd")
const ARENA = preload("res://scripts/arena_rules.gd")
const TERRITORY = preload("res://scripts/territory_view.gd")
const CELESTIAL = preload("res://scripts/celestial_view.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const BACKDROP = preload("res://scripts/space_background.gd")
const NEBULA_VIEW = preload("res://scripts/nebula_view.gd")
const MENU_FLYBYS = preload("res://scripts/menu_flybys.gd")
const SETTINGS = preload("res://scripts/match_settings.gd")
const HOTKEYS = preload("res://scripts/command_hotkeys.gd")
const CARD_UI = preload("res://scripts/command_card_ui.gd")
const CODEX = preload("res://scripts/codex.gd")
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const CAMPAIGN_DIALOGUE = preload("res://scripts/campaign_dialogue.gd")
const CAMPAIGN_MISSION = preload("res://scripts/campaign_mission.gd")
const SAVE_BROWSER = preload("res://scripts/save_browser.gd")
const SFX = preload("res://scripts/match_sfx.gd")
const SAVES = preload("res://scripts/local_saves.gd")
const TEXT := HUD.TEXT
const MUTED := HUD.MUTED
const TITLE_NEBULA_MAX_COVERAGE: float = 0.30
var _title_nebula_seed: int = randi()

const MENU_SPLASHES: Array[String] = [
	"Praise the Sun!", "Boop the Blazar", "Stars Were a Mistake",
	"Gravity Is Optional", "One More Orbit", "Have You Tried Warping?",
	"The Moon Owes Us Rent", "No Thoughts, Just Suns", "Pew Pew and Prosper",
	"Space Is a Feature", "Your Fleet Has Feelings", "Feed the Black Hole",
	"I Brake for Asteroids", "Powered by Tiny Stars", "Caution: Hot Star",
	"My Other Ship Is a Sun", "The Void Says Hi", "More Minerals, Less Broccoli",
	"Our Pylons Have Pylons", "Still Rotating the Block", "The Cake Went to Orbit",
	"Nice Planet. We Rolled a 1", "Save Before the Lava", "You Died of Space",
	"I Brought a Space Ladder", "Boss Music at the Mall", "No Loot in This Sun",
	"Final Boss: The Sun", "Prestige the Toaster", "Try a Barrel-ish Roll",
	"Press F for Pluto",
	"The Factory Must Orbit",
	"Needs More Struts",
	"404: Planet Not Found",
	"It's Dangerous to Orbit Alone",
	"A Wild Nebula Appeared!",
	"The Spice Must Float",
	"All Your Moons Are Belong to Us",
	"Don't Panic, Just Drift",
	"Warning: Contains Trace Amounts of Vacuum",
	"In Space, No One Can Hear You Alt-Tab",
	"Sir, This Is a Space Station",
	"Hey You, You're Finally in Orbit",
	"Sorry, Your Planet Is in Another Galaxy",
	"Wait, It's All Asteroids?",
	"You Wouldn't Download a Spaceship",
	"Would You Kindly Dock?",
	"Speedrun: Heat Death Any%",
	"Do Not Eat the Dark Matter",
	"Objects in Orbit Are Closer Than They Appear",
	"git push --force origin sun",
	"100% Organic, Free-Range Photons",
	"May the Thrust Be With You",
	"Hold My Rocket Fuel",
	"My Ship Runs on Spaghetti Code",
	"Please Insert 25 Cents to Refuel",
	"Now With 50% More Void!",
	"Achievement Unlocked: Left the Pad",
	"Locally Sourced Stardust",
	"Batteries Not Included (Sun Required)",
]

class MapPreview:
	extends Control
	var territory = TERRITORY.new()
	var fog = FOG_OF_WAR.new()
	var nebula_rows: Dictionary = {}
	var presentation_signature: Array = []

	func refresh_presentation(entries: Dictionary, ordered: Array[int], colors: Array[Color], viewer: int) -> void:
		var signature: Array = [get_meta("signature", []), ordered, colors, viewer]
		if signature == presentation_signature:
			return
		presentation_signature = signature
		var graph: Dictionary = get_meta("map", {})
		territory.prepare_preview(graph, entries, ordered, colors)
		fog.update({}, 0, 0, Vector2.ZERO)
		nebula_rows.clear()
		if not MAP.starts_explored(graph):
			var opening: Dictionary = ECONOMY.create_skirmish_opening(graph, entries, ordered, graph["mode"])
			fog.update(opening, viewer, 0, graph["size"])
			nebula_rows = fog.live_nebula_rows(graph)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color("#091522"))
		if bool(get_meta("arena", false)):
			var center: Vector2 = size * 0.5
			var radius: float = minf(size.x, size.y) * 0.38
			var outline: PackedVector2Array = ARENA.polygon(radius)
			for i in range(outline.size()):
				outline[i] += center
			outline.append(outline[0])
			draw_polyline(outline, Color("#456178"), 3.0, true)
			for normal in ARENA.WALL_NORMALS:
				draw_circle(center + normal * radius * 0.73, 3.0, Color("#a4b9c9"))
			draw_circle(center, radius * 0.17, Color("#d4ae60"))
			draw_arc(center, radius * 0.26, 0.0, TAU, 48, Color("#f3d492"), 2.0, true)
			return
		var graph: Dictionary = get_meta("map", {})
		if graph.is_empty():
			return
		var points: Array = graph["points"]
		var bounds: Vector2 = graph["size"]
		var available: Vector2 = (size - Vector2(24, 60)).max(Vector2.ONE)
		var scale_factor: float = minf(available.x / bounds.x, available.y / bounds.y)
		var offset: Vector2 = (size - bounds * scale_factor) * 0.5 + Vector2(0, 4)
		var obscured: bool = fog.texture != null
		territory.draw_claims(self, offset, bounds * scale_factor)
		REGIONAL_VIEW.draw(self, graph, func(point: Vector2) -> Vector2: return offset + point * scale_factor, scale_factor, func(_id: int) -> bool: return true, {}, 0.0, false, Callable(), {}, not obscured)
		if obscured:
			REGIONAL_VIEW.draw_visible_nebulae(self, nebula_rows, Rect2(offset, bounds * scale_factor), Vector2.ONE * ECONOMY.VISION_CELL * scale_factor)
		var colors: Array = get_meta("colors", [])
		for asteroid in graph["fields"]:
			if obscured and not fog.is_explored(asteroid["position"], bounds):
				continue
			var center: Vector2 = offset + asteroid["position"] * scale_factor
			var special: bool = bool(asteroid.get("antimatter", false))
			if special:
				var radius: float = maxf(4.0, float(asteroid["radius"]) * scale_factor)
				var tint := Color("#c295ff")
				draw_circle(center, radius, tint)
				draw_arc(center, radius + 2.0, 0.0, TAU, 24, tint, 1.0, true)

		for index in range(points.size()):
			if obscured and not fog.is_explored(points[index], bounds):
				continue
			var position: Vector2 = offset + points[index] * scale_factor
			var home: bool = index < colors.size()
			var empty: bool = graph.get("planetless", []).has(index)
			if index == int(graph.get("imperial_system", -1)):
				var crown := PackedVector2Array([position + Vector2(-9, -6), position + Vector2(-4, -2), position + Vector2(0, -9), position + Vector2(4, -2), position + Vector2(9, -6), position + Vector2(6, 5), position + Vector2(-6, 5)])
				draw_colored_polygon(crown, Color("#d8ad64"))
				draw_line(position + Vector2(-6, 8), position + Vector2(6, 8), Color("#d8ad64"), 2.0, true)
			elif empty:
				draw_arc(position, 2.5, 0.0, TAU, 12, Color("#8197ac"), 1.0, true)
			else:
				var tint: Color = colors[index] if home else (Color("#80c7a0") if graph.get("neutral_habitable", []).has(index) else Color("#b0c1d2"))
				draw_circle(position, 5.0 if home else 2.5, tint)
			if home:
				draw_arc(position, 6.0, 0.0, TAU, 20, colors[index], 1.0, true)
		var font: Font = HUD.BODY_FONT
		if obscured:
			fog.draw(self, Rect2(Vector2.ZERO, size), Rect2(offset, bounds * scale_factor), bounds)
			return
		draw_string(font, Vector2(10, 17), "%d systems · %d planetless · %d habitable neutrals" % [points.size(), graph.get("planetless", []).size(), graph.get("neutral_habitable", []).size()], HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 12, Color("#d5e0eb"))
		draw_string(font, Vector2(10, size.y - 9), "Cyan: gateways  |  Rings: regions" if graph.has("regions") else "Gold: Empire  |  Green: habitable  |  Hollow: planetless", HORIZONTAL_ALIGNMENT_LEFT, size.x - 20, 11, Color("#aebccd"))

const MENU_THEME = preload("res://assets/music/Orbital Cadence-menu.mp3")
var menu_music: AudioStreamPlayer
var music_transition: Tween
var story_music_key: String = ""
var menu_settings := SETTINGS.new()
var menu_hotkeys := HOTKEYS.new()
var menu_cards := CARD_UI.new()
var settings_dialog: AcceptDialog
var codex: CODEX
var network: Node
var screen: String = ""
var campaign_speaking: bool = false
var selected_campaign_run: String = ""
var save_browser: AcceptDialog
var menu_sfx = SFX.new()
var saved_lobby_hint: Label
var showing_saved_lobby: bool = false
var saved_ip: String = "127.0.0.1"
var name_edit: LineEdit
var address_edit: LineEdit
var chat_edit: LineEdit
var chat_log: RichTextLabel
var roster: VBoxContainer
var ready_button: Button
var start_button: Button
var status_label: Label
var multiplayer_status_label: Label
var solo_players: Dictionary = {}
var solo_roster: VBoxContainer
var solo_rows: Dictionary = {}
var solo_add_button: Button
var solo_start_button: Button
var solo_seed_edit: LineEdit
var solo_reroll: Button
var solo_mode_picker: OptionButton
var lobby_mode_picker: OptionButton
var solo_layout_picker: OptionButton
var lobby_layout_picker: OptionButton
var solo_pirate_picker: OptionButton
var lobby_pirate_picker: OptionButton
var solo_setting_pickers: Dictionary = {}
var lobby_setting_pickers: Dictionary = {}
var solo_preview: Control
var lobby_preview: Control
var lobby_seed_edit: LineEdit
var browser_list: VBoxContainer
var lobby_reroll: Button
var solo_random_seed: int = 0

func _ready() -> void:
	theme = HUD.create(true)
	network = get_node("/root/GameSession")
	network.connect("phase_changed", _on_phase_changed)
	network.connect("roster_changed", _refresh_roster)
	network.connect("chat_changed", _refresh_chat)
	network.connect("status_changed", _refresh_status)
	network.connect("lobbies_changed", _refresh_browser)
	_start_menu_music()
	menu_sfx.menu_only = true
	add_child(menu_sfx)
	get_tree().node_added.connect(_menu_node_added)
	var campaign_return: Dictionary = network.call("take_campaign_preview_return")
	selected_campaign_run = campaign_return.get("run_id", "")
	var briefing_chapter: int = campaign_return.get("briefing_chapter", 0)
	if briefing_chapter > 0:
		_show_campaign_poem(briefing_chapter)
	elif not campaign_return.is_empty():
		_show_campaign_menu()
	else:
		_on_phase_changed()

func _menu_node_added(node: Node) -> void:
	if is_ancestor_of(node):
		HUD.menu_feedback(node, menu_sfx.play_cue)

func _start_menu_music() -> void:
	if not is_inside_tree() or is_instance_valid(menu_music):
		return
	menu_music = AudioStreamPlayer.new()
	add_child(menu_music)
	menu_settings.configure(menu_music, menu_hotkeys, menu_cards, _settings_label, _settings_button, get_viewport_rect, menu_sfx.play_cue.bind("queueAdd"))
	menu_settings.load_settings()
	menu_hotkeys.load_overrides(menu_settings.settings, menu_cards)
	menu_settings.apply_settings()
	menu_music.volume_db = -3.0
	var track := MENU_THEME.duplicate() as AudioStreamMP3
	track.loop = true
	track.loop_offset = 0.0
	menu_music.stream = track
	# Start only after the destination screen is known.

func _set_menu_score(key: String, path: String = "") -> void:
	if not is_instance_valid(menu_music):
		return
	if story_music_key == key:
		return
	story_music_key = key
	if music_transition != null and music_transition.is_valid():
		music_transition.kill()
	var next: AudioStream = null
	if key == "menu":
		next = MENU_THEME.duplicate() as AudioStream
	elif not path.is_empty() and ResourceLoader.exists(path):
		next = load(path) as AudioStream
		if next != null:
			next = next.duplicate() as AudioStream
	if next is AudioStreamMP3:
		(next as AudioStreamMP3).loop = true
		(next as AudioStreamMP3).loop_offset = 0.0
	var switch_track: Callable = func() -> void:
		menu_music.stop()
		menu_music.stream = next
		menu_music.volume_db = -3.0
		if next != null:
			menu_music.play()
	if menu_music.playing:
		music_transition = create_tween()
		music_transition.tween_property(menu_music, "volume_db", -60.0, 0.8)
		music_transition.tween_callback(switch_track)
	else:
		switch_track.call()

func _root() -> VBoxContainer:
	_stop_campaign_voice()
	if screen == "campaign_poem":
		_set_menu_score("silence")
	elif screen != "campaign_story":
		_set_menu_score("menu")
	if screen != "multiplayer":
		network.call("stop_lobby_browser")
	for child in get_children():
		if child == menu_music or child == menu_sfx or child == settings_dialog or child == codex:
			continue
		remove_child(child)
		child.queue_free()
	var background := ColorRect.new()
	background.set_script(BACKDROP)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	if screen == "menu":
		_add_title_nebula(background)
		var flybys := MENU_FLYBYS.new()
		flybys.mixer = menu_sfx
		background.add_child(flybys)
		flybys.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var margins := MarginContainer.new()
	margins.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margins.add_theme_constant_override("margin_" + edge, 24)
	add_child(margins)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margins.add_child(column)
	return column

func _add_title_nebula(background: Control) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = _title_nebula_seed
	if rng.randf() < 0.10:
		return
	var coverage: float = rng.randf_range(0.0, TITLE_NEBULA_MAX_COVERAGE)
	var anchor := Vector2(rng.randf_range(0.25, 0.75), rng.randf_range(0.24, 0.70))
	var center: Vector2 = anchor * 1000.0
	var axes := Vector2(140.0, rng.randf_range(60.0, 100.0))
	var gas := NEBULA_VIEW.new()
	background.add_child(gas)
	gas.set_clouds([MAP.make_nebula(center, axes, rng.randf_range(-PI, PI), rng.randi())])
	var area: float = gas.gas_footprint()
	if area <= 0.0:
		return
	# Scale the feathered mesh, not just its core, against the viewport area.
	var fit_cloud := func() -> void:
		var extent: Vector2 = background.size
		var zoom: float = sqrt(extent.x * extent.y * coverage / area)
		gas.project(extent * anchor - center * zoom, zoom)
	background.resized.connect(fit_cloud)
	fit_cloud.call()

func _text(value: String, font_size: int = 18, color: Color = TEXT) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_font_size_override("font_size", font_size)
	label.add_theme_color_override("font_color", color)
	return label

func _button(title: String, handler: Callable, cue: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.custom_minimum_size = Vector2(120, 40)
	button.pressed.connect(handler)
	if not cue.is_empty():
		button.set_meta("menu_press_cue", cue)
	if title in ["TUTORIAL", "CAMPAIGN", "SINGLE PLAYER", "MULTIPLAYER", "HOST GAME", "JOIN GAME", "START MATCH"]:
		HUD.action(button)
	return button

func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", HUD.panel_box(14))
	HUD.menu_panel(panel)
	return panel

func _on_phase_changed() -> void:
	var phase: String = str(network.get("phase"))
	if phase == "lobby" or phase == "connecting":
		if screen != "lobby":
			_show_lobby()
		else:
			_refresh_roster()
	elif phase == "offline":
		if screen == "lobby" or (screen == "" and not str(network.get("status")).is_empty()):
			_show_multiplayer()
		elif screen == "":
			_show_menu()

func _show_menu() -> void:
	screen = "menu"
	var col := _root()
	col.add_spacer(false)
	_build_menu_brand(col)
	col.add_spacer(false)
	var center := CenterContainer.new()
	col.add_child(center)
	var navigation := HBoxContainer.new()
	navigation.add_theme_constant_override("separation", 16)
	center.add_child(navigation)
	var actions := VBoxContainer.new()
	actions.custom_minimum_size.x = 255
	actions.add_theme_constant_override("separation", 12)
	navigation.add_child(actions)
	var submenu_space := VBoxContainer.new()
	submenu_space.custom_minimum_size.x = 308
	navigation.add_child(submenu_space)
	var submenu := _panel()
	submenu.hide()
	submenu_space.add_child(submenu)
	var choices := VBoxContainer.new()
	choices.add_theme_constant_override("separation", 8)
	submenu.add_child(choices)
	var single := _title_button("SINGLE PLAYER", func() -> void: _expand_menu(submenu, choices, [
		["Campaign", _show_campaign_menu], ["Skirmish", _show_solo_setup],
		["Tutorial", _start_tutorial], ["Load Game", _open_saved_games]]), "menu_panel_open")
	actions.add_child(single)
	actions.add_child(_title_button("MULTIPLAYER", func() -> void: _expand_menu(submenu, choices, [
		["Host Game", _show_multiplayer.bind(true)], ["Join Game", _show_multiplayer],
		["Host Saved Game", _show_multiplayer.bind(true, true)]]), "menu_panel_open"))
	actions.add_child(_title_button("OPTIONS", _open_settings))
	actions.add_child(_title_button("CODEX", _open_codex))
	actions.add_child(_title_button("QUIT", func() -> void: get_tree().quit()))
	col.add_spacer(false)
	var version_label := _text("v%s" % str(ProjectSettings.get_setting("application/config/version")), 12, MUTED)
	version_label.name = "GameVersion"
	version_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	col.add_child(version_label)
	single.grab_focus()

func _title_button(title: String, handler: Callable, cue: String = "") -> Button:
	var button := _button(title, handler, cue)
	button.custom_minimum_size *= 1.5
	button.add_theme_font_size_override("font_size", roundi(HUD.MENU_BUTTON_FONT_SIZE * 1.5))
	return button

func _expand_menu(panel: PanelContainer, choices: VBoxContainer, entries: Array) -> void:
	for child in choices.get_children():
		choices.remove_child(child)
		child.queue_free()
	for entry in entries:
		choices.add_child(_title_button(entry[0], entry[1]))
	panel.show()
	(choices.get_child(0) as Button).grab_focus()

func _build_menu_brand(parent: VBoxContainer) -> void:
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", 3)
	parent.add_child(brand)
	var name_parts: PackedStringArray = str(ProjectSettings.get_setting("application/config/name")).split(" - ", false, 1)
	var title := _text(name_parts[0].to_upper(), 75, HUD.ACCENT)
	title.add_theme_font_override("font", HUD.DISPLAY_FONT)
	title.name = "GameTitle"
	title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	brand.add_child(title)
	HUD.title_glint(title)
	if name_parts.size() > 1:
		var subtitle := _text(name_parts[1].to_upper(), 33, HUD.ACCENT)
		subtitle.add_theme_font_override("font", HUD.DISPLAY_FONT)
		subtitle.name = "GameSubtitle"
		subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		subtitle.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		brand.add_child(subtitle)
		HUD.title_glint(subtitle)
	# Reserve fixed layout space; animate only the label's visual transform.
	var splash := _text(MENU_SPLASHES.pick_random(), 27, Color("#ffdc62"))
	splash.name = "MenuSplash"
	splash.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	splash.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	splash.custom_minimum_size.y = 54.0
	splash.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	splash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	splash.add_theme_color_override("font_outline_color", Color("#37250d"))
	splash.add_theme_constant_override("outline_size", 4)
	brand.add_child(splash)
	splash.resized.connect(func() -> void: splash.pivot_offset = splash.size * 0.5)
	splash.pivot_offset = splash.size * 0.5
	splash.rotation = deg_to_rad(-7.0)
	splash.scale = Vector2(0.94, 0.94)
	splash.modulate.a = 0.72
	# Label-bound tween stops with this menu, including when navigating away.
	var pulse := splash.create_tween().set_loops().set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN_OUT)
	pulse.tween_property(splash, "scale", Vector2(1.08, 1.08), 0.8)
	pulse.parallel().tween_property(splash, "modulate:a", 1.0, 0.8)
	pulse.tween_property(splash, "scale", Vector2(0.94, 0.94), 0.8)
	pulse.parallel().tween_property(splash, "modulate:a", 0.72, 0.8)

func _settings_label(value: String, font_size: int = 14) -> Label:
	var label: Label = _text(value, font_size)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label

func _settings_button(title_text: String, action: Callable, parent: Container) -> Button:
	var button: Button = _button(title_text, action)
	parent.add_child(button)
	return button

func _open_settings() -> void:
	if not is_instance_valid(settings_dialog):
		settings_dialog = AcceptDialog.new()
		settings_dialog.visible = false
		settings_dialog.borderless = true
		settings_dialog.theme = theme
		settings_dialog.transient = true
		settings_dialog.exclusive = false
		settings_dialog.popup_window = true
		settings_dialog.dialog_close_on_escape = true
		settings_dialog.unresizable = true
		settings_dialog.ok_button_text = "Done"
		add_child(settings_dialog)
		settings_dialog.close_requested.connect(settings_dialog.hide)
		HUD.action(settings_dialog.get_ok_button())
		menu_settings.build_menu(settings_dialog)
	menu_settings.open_menu_popup(settings_dialog)

func _open_codex() -> void:
	if not is_instance_valid(codex):
		codex = CODEX.new()
		codex.in_match = false
		codex.hide()
		add_child(codex)
	var available: Vector2 = get_viewport_rect().size
	codex.popup_centered(Vector2i(mini(1180, floori(available.x * 0.78)), mini(760, floori(available.y * 0.78))))

func _setup_header(col: VBoxContainer, title_text: String) -> void:
	var header := HBoxContainer.new()
	col.add_child(header)
	var title := _text(title_text, 32)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("BACK", _show_menu))

# Both setup screens use the same palette and disabled occupied swatches.
func _color_selector(players: Dictionary, id: int) -> OptionButton:
	var selector := OptionButton.new()
	selector.custom_minimum_size.x = 100
	for choice in range(1, RULES.MAX_PLAYERS + 1):
		var swatch := Image.create_empty(14, 14, false, Image.FORMAT_RGBA8)
		swatch.fill(RULES.EMPIRE_COLORS[choice])
		selector.add_icon_item(ImageTexture.create_from_image(swatch), RULES.COLOR_NAMES[choice], choice)
		selector.set_item_disabled(choice - 1, not RULES.color_available(players, id, choice))
	selector.select(int(players[id].get("color", 1)) - 1)
	return selector

func _show_solo_setup() -> void:
	screen = "solo_setup"
	solo_preview = null
	solo_random_seed = int(randi())
	solo_players.clear()
	for id in range(1, 5):
		solo_players[id] = {"team": id, "color": id}
	_build_match_setup(true)

# Both modes use the same layout, roster, map settings and preview.
func _build_match_setup(solo: bool) -> void:
	var col := _root()
	var header := HBoxContainer.new()
	col.add_child(header)
	var title := _text("Single player" if solo else "Multiplayer lobby", 28)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("BACK" if solo else "LEAVE", _show_menu if solo else _leave))
	if not solo:
		status_label = _text("", 13, MUTED)
		col.add_child(status_label)
	var content := HBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 12)
	col.add_child(content)
	var left := _panel()
	left.custom_minimum_size.x = 300
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_child(left)
	var left_col := VBoxContainer.new()
	left_col.add_theme_constant_override("separation", 8)
	left.add_child(left_col)
	left_col.add_child(_text("Players", 20))
	var rows := VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation", 4)
	left_col.add_child(rows)
	if solo:
		solo_roster = rows
	else:
		roster = rows
		_build_lobby_chat(left_col)
	var right := _panel()
	right.custom_minimum_size.x = 290
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.25
	content.add_child(right)
	var settings := VBoxContainer.new()
	settings.add_theme_constant_override("separation", 8)
	right.add_child(settings)
	settings.add_child(_text("Game settings", 20))
	var mode_picker := OptionButton.new()
	# Arena is retained for development fixtures but not offered in normal setup.
	for mode in RULES.PLAYABLE_MODES:
		mode_picker.add_item(mode)
	settings.add_child(mode_picker)
	var guide := _text("Defeat the Empire or earn Imperial favor by trading with it and fighting pirates.", 12, MUTED)
	guide.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	settings.add_child(guide)
	guide.hide()
	var layout_row := HBoxContainer.new()
	settings.add_child(layout_row)
	layout_row.add_child(_text("Map layout", 13, MUTED))
	var picker := _map_layout_picker()
	picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout_row.add_child(picker)
	var pirate_row := HBoxContainer.new()
	settings.add_child(pirate_row)
	pirate_row.add_child(_text("Pirates", 13, MUTED))
	var pirate_picker := OptionButton.new()
	pirate_picker.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for level in MAP.PIRATE_LEVELS:
		pirate_picker.add_item(level)
	pirate_picker.select(MAP.PIRATE_LEVELS.find(MAP.DEFAULT_PIRATES))
	pirate_picker.tooltip_text = "Changes pirate starting fleets, reinforcement speed and limits. All presets retain the two-minute grace period."
	pirate_row.add_child(pirate_picker)
	var preset_grid := GridContainer.new()
	preset_grid.columns = 2
	settings.add_child(preset_grid)
	var pickers: Dictionary = solo_setting_pickers if solo else lobby_setting_pickers
	pickers.clear()
	var defaults := MAP.normalize_settings()
	for key in MAP.MAP_PRESETS:
		preset_grid.add_child(_text(MAP.PRESET_LABELS[key], 13, MUTED))
		var choice := OptionButton.new()
		choice.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		for value in MAP.MAP_PRESETS[key]:
			choice.add_item(value)
		choice.select(MAP.MAP_PRESETS[key].find(defaults[key]))
		preset_grid.add_child(choice)
		pickers[key] = choice
		if solo and key == "map_knowledge":
			choice.item_selected.connect(func(_index: int) -> void: _reroll_solo_map())
		elif solo:
			choice.item_selected.connect(func(_index: int) -> void: _refresh_solo_preview())
		else:
			choice.item_selected.connect(_choose_lobby_setting.bind(str(key)))
	var seed_row := HBoxContainer.new()
	settings.add_child(seed_row)
	seed_row.add_child(_text("Map seed", 13, MUTED))
	var seed_edit := LineEdit.new()
	seed_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	seed_row.add_child(seed_edit)
	var reroll := _button("Reroll", _reroll_solo_map if solo else func() -> void: network.call("reroll_lobby_map"))
	seed_row.add_child(reroll)
	var preview := _new_map_preview(content)
	preview.custom_minimum_size = Vector2(300, 180)
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.size_flags_stretch_ratio = 1.5
	var footer := HBoxContainer.new()
	col.add_child(footer)
	footer.add_spacer(false)
	if solo:
		solo_reroll = reroll
		solo_mode_picker = mode_picker
		mode_picker.item_selected.connect(func(index: int) -> void:
			picker.select(MAP.LAYOUTS.find(MAP.default_layout_for_mode(RULES.PLAYABLE_MODES[index])))
			_refresh_solo_preview())
		solo_layout_picker = picker
		solo_pirate_picker = pirate_picker
		pirate_picker.item_selected.connect(func(_index: int) -> void: _refresh_solo_preview())
		solo_seed_edit = seed_edit
		solo_preview = preview
		seed_edit.placeholder_text = str(solo_random_seed)
		seed_edit.tooltip_text = "Enter an integer seed, or leave blank to use the displayed random seed."
		picker.item_selected.connect(func(_index: int) -> void: _refresh_solo_preview())
		seed_edit.text_changed.connect(func(_value: String) -> void: _refresh_solo_preview())
		solo_start_button = _button("START MATCH", _start_solo_from_setup)
		footer.add_child(solo_start_button)
		_refresh_solo_roster()
	else:
		lobby_mode_picker = mode_picker
		mode_picker.item_selected.connect(func(index: int) -> void: network.call("choose_game_mode", RULES.PLAYABLE_MODES[index]))
		lobby_layout_picker = picker
		lobby_pirate_picker = pirate_picker
		pirate_picker.item_selected.connect(func(index: int) -> void: network.call("choose_pirate_level", MAP.PIRATE_LEVELS[index]))
		lobby_seed_edit = seed_edit
		lobby_reroll = reroll
		lobby_preview = preview
		picker.item_selected.connect(func(index: int) -> void: network.call("choose_map_layout", MAP.LAYOUTS[index]))
		seed_edit.text_submitted.connect(func(_value: String) -> void: _apply_lobby_seed())
		seed_edit.focus_exited.connect(_apply_lobby_seed)
		ready_button = _button("READY", _toggle_ready)
		start_button = _button("START MATCH", _start_match)
		footer.add_child(ready_button)
		footer.add_child(start_button)
		_refresh_status()
		_refresh_roster()
		_refresh_chat()

func _apply_lobby_seed() -> void:
	if screen != "lobby" or not multiplayer.is_server() or not is_instance_valid(lobby_seed_edit) or str(network.get("game_mode")) == RULES.MODE_ARENA:
		return
	var value: String = lobby_seed_edit.text.strip_edges()
	if value.is_valid_int():
		network.call("choose_lobby_seed", value.to_int())
	lobby_seed_edit.text = str(network.get("lobby_map_seed"))

func _build_lobby_chat(parent: Container) -> void:
	parent.add_child(_text("Chat", 20))
	chat_log = RichTextLabel.new()
	chat_log.custom_minimum_size.y = 64
	chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	chat_log.scroll_following = true
	parent.add_child(chat_log)
	var chat_row := HBoxContainer.new()
	parent.add_child(chat_row)
	chat_edit = LineEdit.new()
	chat_edit.max_length = 250
	chat_edit.placeholder_text = "Type message..."
	chat_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chat_edit.text_submitted.connect(func(_v: String) -> void: _send_chat())
	chat_row.add_child(chat_edit)
	chat_row.add_child(_button("SEND", _send_chat))

func _refresh_solo_roster() -> void:
	_build_roster_rows(solo_roster, solo_players, true)
	_refresh_solo_preview()

func _build_roster_rows(parent: VBoxContainer, entries: Dictionary, solo: bool) -> void:
	for child in parent.get_children():
		parent.remove_child(child)
		child.queue_free()
	if solo:
		solo_rows.clear()
	var is_host: bool = solo or multiplayer.is_server()
	var editable: bool = solo or str(network.get("phase")) == "lobby"
	var headings := HBoxContainer.new()
	parent.add_child(headings)
	var player_heading := _text("Player", 13, MUTED)
	player_heading.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	headings.add_child(player_heading)
	for heading in ["Color"]:
		var label := _text(heading, 13, MUTED)
		label.custom_minimum_size.x = 100
		headings.add_child(label)
	var spacer := Control.new()
	spacer.custom_minimum_size.x = 40
	headings.add_child(spacer)
	for id in RULES.ordered_peers(entries):
		var entry: Dictionary = entries[id]
		var ai: bool = id != 1 if solo else bool(entry.get("ai", false))
		var row := HBoxContainer.new()
		row.custom_minimum_size.y = 36
		row.add_theme_constant_override("separation", 4)
		parent.add_child(row)
		var name_text: String = ("Player" if id == 1 else "AI %d" % (id - 1)) if solo else str(entry.get("name", "Player"))
		var title := _text(name_text, 14, RULES.EMPIRE_COLORS[int(entry.get("color", 1))])
		title.clip_text = true
		title.tooltip_text = name_text
		title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(title)
		var color := _color_selector(entries, id)
		color.disabled = not editable or (not solo and id != multiplayer.get_unique_id() and not (is_host and ai))
		color.item_selected.connect(_solo_color_selected.bind(id) if solo else _color_selected.bind(id))
		row.add_child(color)
		if not solo and not ai:
			var ready := _text("✓" if bool(entry.get("ready", false)) else "…", 14, MUTED)
			ready.custom_minimum_size.x = 40
			ready.tooltip_text = "Ready" if bool(entry.get("ready", false)) else "Waiting"
			row.add_child(ready)
		else:
			var remove := _button("×", _remove_solo_player.bind(id) if solo else Callable(network, "remove_lobby_ai").bind(id))
			remove.custom_minimum_size = Vector2(40, 32)
			remove.disabled = not editable or not is_host or not ai
			remove.tooltip_text = "Remove AI player"
			row.add_child(remove)
			if solo:
				solo_rows[id] = {"color": color, "remove": remove}
	if is_host:
		var add_row := HBoxContainer.new()
		parent.add_child(add_row)
		var add_button := _button("+ Add player", _add_solo_player if solo else Callable(network, "add_lobby_ai"))
		add_button.disabled = not editable or entries.size() >= RULES.MAX_PLAYERS
		add_row.add_child(add_button)
		if solo:
			solo_add_button = add_button

func _solo_color_selected(index: int, id: int) -> void:
	if solo_players.has(id) and RULES.color_available(solo_players, id, index + 1):
		solo_players[id]["color"] = index + 1
	_refresh_solo_roster()

func _add_solo_player() -> void:
	if solo_players.size() >= RULES.MAX_PLAYERS:
		return
	var id: int = solo_players.size() + 1
	solo_players[id] = {"team": id, "color": RULES.free_color(solo_players)}
	_refresh_solo_roster()

func _remove_solo_player(id: int) -> void:
	if id == 1 or not solo_players.has(id):
		return
	solo_players.erase(id)
	var compact: Dictionary = {}
	for old_id in RULES.ordered_peers(solo_players):
		compact[compact.size() + 1] = solo_players[old_id]
	solo_players = compact
	for player_id in solo_players:
		solo_players[player_id]["team"] = player_id
	_refresh_solo_roster()

func _choose_lobby_setting(index: int, key: String) -> void:
	network.call("choose_map_setting", key, MAP.MAP_PRESETS[key][index])
	if key == "map_knowledge":
		lobby_seed_edit.text = str(network.get("lobby_map_seed"))

func _solo_map_settings() -> Dictionary:
	var settings: Dictionary = {}
	for key in solo_setting_pickers:
		settings[key] = MAP.MAP_PRESETS[key][solo_setting_pickers[key].selected]
	return MAP.normalize_settings(settings)

func _open_saved_games(hosting: bool = false) -> void:
	if not is_instance_valid(save_browser):
		save_browser = SAVE_BROWSER.new()
		save_browser.theme = theme
		add_child(save_browser)
	save_browser.call("open", false, hosting, name_edit.text if hosting else "")

func _show_campaign_menu(error: String = "") -> void:
	screen = "campaign"
	var col := _root()
	var heading := HBoxContainer.new()
	col.add_child(heading)
	var title := _text("Campaign", 26, HUD.ACCENT)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heading.add_child(title)
	heading.add_child(_button("Back", _show_menu))
	var layout := HBoxContainer.new()
	layout.add_theme_constant_override("separation", 16)
	layout.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(layout)
	var library := _panel()
	library.custom_minimum_size.x = 235
	layout.add_child(library)
	var choices := VBoxContainer.new()
	library.add_child(choices)
	choices.add_child(_button("New Campaign", _new_campaign))
	var runs := ItemList.new()
	runs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	runs.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	choices.add_child(runs)
	var panel := _panel()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	layout.add_child(panel)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(scroll)
	var details := VBoxContainer.new()
	details.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	details.add_theme_constant_override("separation", 10)
	scroll.add_child(details)
	for entry in SAVES.campaign_runs():
		var index: int = runs.add_item(entry["name"])
		runs.set_item_metadata(index, entry["id"])
		if entry["id"] == selected_campaign_run:
			runs.select(index)
	runs.item_selected.connect(func(index: int) -> void:
		selected_campaign_run = runs.get_item_metadata(index)
		_campaign_run_details(details))
	_campaign_run_details(details, error)

func _campaign_run_details(details: VBoxContainer, error: String = "") -> void:
	for child in details.get_children():
		details.remove_child(child)
		child.queue_free()
	if not error.is_empty():
		details.add_child(_text(error, 14, MUTED))
	if selected_campaign_run.is_empty():
		details.add_child(_text("Select a campaign or start a new one.", 16, MUTED))
		return
	var progress: Dictionary = network.call("campaign_progress", selected_campaign_run)
	if progress.has("error"):
		details.add_child(_text(str(progress["error"]), 14, MUTED))
		details.add_child(_button("Delete Campaign", _confirm_campaign_delete))
		return
	details.add_child(_text(str(progress.get("name", "Original campaign")), 14, HUD.ACCENT))
	var chapter: int = int(progress["chapter"])
	var last_playable: int = CAMPAIGN_MISSION.PLAYABLE_CHAPTERS
	var shown_chapter: int = mini(chapter, last_playable)
	details.add_child(_text("Chapter %d · %s" % [shown_chapter, CAMPAIGN.TITLES[shown_chapter - 1]], 22))
	var art := TextureRect.new()
	art.texture = CAMPAIGN.splash_illustration(shown_chapter)
	art.custom_minimum_size.y = 210
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	details.add_child(art)
	var checkpoint: Dictionary = SAVES.match_info(SAVES.checkpoint_slot(selected_campaign_run))
	var has_checkpoint: bool = checkpoint.get("chapter") == chapter
	var objective := _text(str(checkpoint.get("objective", CAMPAIGN_DIALOGUE.briefing(shown_chapter))) if has_checkpoint else CAMPAIGN_DIALOGUE.briefing(shown_chapter), 16)
	objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	details.add_child(objective)
	if has_checkpoint:
		details.add_child(_text("Checkpoint · " + SAVES.local_saved_at(checkpoint), 14, MUTED))
	var fleet: Dictionary = checkpoint.get("fleet", progress.get("ship_counts", {})) if has_checkpoint else progress.get("ship_counts", {})
	if not fleet.is_empty():
		var ships: PackedStringArray = []
		for kind in fleet:
			ships.append("%d × %s" % [fleet[kind], str(kind).capitalize()])
		details.add_child(_text("Fleet · " + " · ".join(ships), 14, MUTED))
	var actions := HFlowContainer.new()
	details.add_child(actions)
	if chapter > last_playable:
		details.add_child(_text("Next mission not available yet.", 14, MUTED))
		actions.add_child(_button("Replay Mission", _show_campaign_poem.bind(last_playable)))
	elif has_checkpoint:
		actions.add_child(_button("Load Checkpoint", _continue_campaign))
		actions.add_child(_button("Restart Mission", _confirm_campaign_restart.bind(chapter)))
	else:
		if checkpoint.has("error"):
			details.add_child(_text(str(checkpoint["error"]), 14, MUTED))
		actions.add_child(_button("Begin Mission", _show_campaign_poem.bind(chapter)))
	actions.add_child(_button("Delete Campaign", _confirm_campaign_delete))

func _new_campaign() -> void:
	var dialog := ConfirmationDialog.new()
	dialog.borderless = true
	dialog.transient = true
	dialog.exclusive = true
	dialog.dialog_text = "Name your campaign."
	dialog.ok_button_text = "Create"
	var field := LineEdit.new()
	field.max_length = SAVES.MAX_NAME_LENGTH
	field.text = "Campaign %d" % (SAVES.campaign_runs().size() + 1)
	dialog.add_child(field)
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		var run_id: String = SAVES.create_campaign_run(field.text)
		dialog.queue_free()
		if run_id.is_empty():
			_show_campaign_menu("Could not create campaign. Enter a valid name.")
			return
		selected_campaign_run = run_id
		_show_campaign_menu())
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered(Vector2i(340, 130))
	field.grab_focus()
	field.select_all()

func _confirm_campaign_delete() -> void:
	var run_id: String = selected_campaign_run
	var dialog := ConfirmationDialog.new()
	dialog.borderless = true
	dialog.transient = true
	dialog.exclusive = true
	dialog.dialog_text = "Delete this campaign and its checkpoint? Manual saves will remain."
	dialog.ok_button_text = "Delete"
	HUD.warning_dialog(dialog)
	add_child(dialog)
	dialog.confirmed.connect(func() -> void:
		dialog.queue_free()
		var deleted: bool = SAVES.delete_campaign_run(run_id)
		if deleted:
			selected_campaign_run = ""
		_show_campaign_menu("" if deleted else "Could not delete campaign."))
	dialog.canceled.connect(dialog.queue_free)
	dialog.popup_centered()

func _continue_campaign() -> void:
	var error: String = network.call("load_game", SAVES.checkpoint_slot(selected_campaign_run))
	if not error.is_empty():
		_show_campaign_menu(error)

func _confirm_campaign_restart(chapter: int) -> void:
	var confirm := ConfirmationDialog.new()
	confirm.borderless = true
	confirm.transient = true
	confirm.exclusive = true
	confirm.dialog_text = "Restart from the beginning of this mission? The checkpoint will be replaced. Manual saves will remain."
	confirm.ok_button_text = "Restart"
	HUD.warning_dialog(confirm)
	add_child(confirm)
	confirm.confirmed.connect(func() -> void:
		confirm.queue_free()
		_show_campaign_poem(chapter))
	confirm.canceled.connect(confirm.queue_free)
	confirm.popup_centered()

func _campaign_page() -> VBoxContainer:
	var col := _root()
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	scroll.add_child(body)
	return body

func _show_campaign_poem(chapter: int) -> void:
	if not CAMPAIGN.valid_chapter(chapter):
		_show_campaign_menu()
		return
	screen = "campaign_poem"
	var col := _root()
	col.get_parent().hide()
	var stage := Control.new()
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(stage)
	var art := TextureRect.new()
	art.texture = CAMPAIGN.splash_illustration(chapter)
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var shade := TextureRect.new()
	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0, 0, 0, 0.38), Color(0, 0, 0, 0.88)])
	var shading := GradientTexture2D.new()
	shading.gradient = gradient
	shading.width = 256
	shading.height = 256
	shading.fill_from = Vector2(0.5, 0.0)
	shading.fill_to = Vector2(0.5, 1.0)
	shade.texture = shading
	shade.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(shade)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var heading := _text("ACT I  ·  %02d  ·  %s" % [chapter, CAMPAIGN.TITLES[chapter - 1]], 16, Color("#dedbd3"))
	heading.position = Vector2(24, 18)
	heading.add_theme_constant_override("outline_size", 4)
	stage.add_child(heading)
	var final_chapter: bool = chapter == CAMPAIGN.COUNT
	var panel := VBoxContainer.new()
	stage.add_child(panel)
	panel.anchor_left = 0.15
	panel.anchor_top = 0.14
	panel.anchor_right = 0.85
	panel.anchor_bottom = 1.0
	panel.offset_bottom = -22
	panel.add_theme_constant_override("separation", 12)
	var briefing := _text(CAMPAIGN_DIALOGUE.briefing(chapter), 22, Color("#f0eee8"))
	briefing.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	briefing.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	briefing.add_theme_constant_override("outline_size", 4)
	panel.add_child(briefing)
	if chapter > CAMPAIGN_MISSION.PLAYABLE_CHAPTERS:
		var preview_note := _text("Mission preview — gameplay not yet implemented", 14, Color("#dedbd3"))
		preview_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(preview_note)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	panel.add_child(scroll)
	var poetry := VBoxContainer.new()
	poetry.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	poetry.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(poetry)
	poetry.add_spacer(false)
	var verse := _text(CAMPAIGN.poem(chapter), 15 if final_chapter else 19, Color(0.89, 0.87, 0.83, 0.74))
	verse.add_theme_font_override("font", HUD.ITALIC_FONT)
	verse.add_theme_constant_override("outline_size", 2)
	verse.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	verse.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	poetry.add_child(verse)
	if final_chapter:
		var credit := _text(CAMPAIGN.CREDIT, 13, Color("#c1bdb4"))
		credit.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		credit.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		poetry.add_child(credit)
	var actions := HBoxContainer.new()
	panel.add_child(actions)
	actions.add_child(_button("Back", _show_campaign_menu))
	actions.add_spacer(false)
	var advance := _button("Begin mission", _start_campaign_match.bind(chapter))
	actions.add_child(advance)
	advance.grab_focus()
	# Animations are owned by the page and stop automatically on navigation.
	# Controls remain visible and usable from the first frame.
	art.modulate.a = 0.0
	var fade := stage.create_tween()
	fade.tween_property(art, "modulate:a", 1.0, 1.5)

func _show_campaign_story(chapter: int, ending: bool, index: int = 0) -> void:
	var pages: Array = CAMPAIGN.story_pages(chapter, ending)
	if index < 0 or index >= pages.size():
		_show_campaign_menu()
		return
	screen = "campaign_story"
	_root()
	# Remove the generic menu backdrop; the illustration is the entire stage.
	for child in get_children():
		if child != menu_music and child != menu_sfx and child != settings_dialog and child != codex:
			remove_child(child)
			child.queue_free()
	var entry: Dictionary = pages[index]
	var score: String = CAMPAIGN.scene_music_path(entry)
	_set_menu_score(score if not score.is_empty() else "silence", score)
	var stage := Control.new()
	add_child(stage)
	stage.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var art := TextureRect.new()
	art.texture = CAMPAIGN.illustration(str(entry["art"]))
	art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage.add_child(art)
	art.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var panel := PanelContainer.new()
	panel.name = "CampaignDialoguePanel"
	stage.add_child(panel)
	panel.anchor_left = 0.04
	panel.anchor_right = 0.96
	panel.anchor_top = 0.68
	panel.anchor_bottom = 0.98
	panel.offset_top = -24
	panel.offset_bottom = -8
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.035, 0.055, 0.08, 0.90)
	style.border_color = Color("#45617b")
	style.border_width_top = 2
	style.content_margin_left = 24
	style.content_margin_right = 24
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	panel.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4)
	panel.add_child(col)
	var header := HBoxContainer.new()
	col.add_child(header)
	var speaker_name := _text("", 19, HUD.ACCENT)
	speaker_name.name = "CampaignSpeakerName"
	speaker_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(speaker_name)
	header.add_child(_text("ACT I  ·  %02d  ·  %s  ·  %d / %d" % [chapter, str(entry["title"]), index + 1, pages.size()], 12, MUTED))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	var player := AudioStreamPlayer.new()
	player.name = "CampaignVoice"
	player.bus = "Voices"
	add_child(player)
	var labels: Array[Label] = []
	var lines: Array = entry["lines"]
	for cue in lines:
		var speaker: String = str(cue["speaker"])
		var text: String = str(cue["text"])
		var label := _text(text if speaker == "Narrator" else "%s: %s" % [speaker, text], 18)
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.add_child(label)
		labels.append(label)
		label.hide()
	var state: Dictionary = {"index": 0, "paused": false, "read_all": false}
	state["show_speaker"] = func(cue: Dictionary) -> void:
		var speaker: String = str(cue.get("speaker", "Narrator"))
		speaker_name.text = "Narration" if speaker == "Narrator" else speaker
	var controls := HBoxContainer.new()
	col.add_child(controls)
	var pause_button := Button.new()
	pause_button.text = "Pause"
	controls.add_child(pause_button)
	pause_button.pressed.connect(func() -> void:
		state["paused"] = not bool(state["paused"])
		player.stream_paused = bool(state["paused"])
		pause_button.text = "Resume" if bool(state["paused"]) else "Pause")
	var play_next: Callable = func() -> void:
		_campaign_book_next(player, lines, labels, scroll, state)
	player.finished.connect(play_next)
	controls.add_child(_button("Next line", func() -> void:
		player.stop()
		player.stream_paused = false
		state["paused"] = false
		pause_button.text = "Pause"
		play_next.call()))
	controls.add_child(_button("Replay", func() -> void:
		player.stop()
		player.stream_paused = false
		state["index"] = 0
		state["read_all"] = false
		state["paused"] = false
		pause_button.text = "Pause"
		for label in labels:
			label.hide()
		play_next.call()))
	controls.add_child(_button("Read all", func() -> void:
		player.stop()
		state["index"] = lines.size()
		state["read_all"] = true
		speaker_name.text = "Transcript"
		for label in labels:
			label.show()
			label.modulate = Color.WHITE))
	var actions := HBoxContainer.new()
	col.add_child(actions)
	actions.add_child(_button("Campaign", _show_campaign_menu))
	if index > 0:
		actions.add_child(_button("Previous", _show_campaign_story.bind(chapter, ending, index - 1)))
	actions.add_spacer(false)
	if index + 1 < pages.size():
		actions.add_child(_button("Continue", _show_campaign_story.bind(chapter, ending, index + 1)))
	elif not ending:
		var objective := _text(CAMPAIGN_DIALOGUE.briefing(chapter), 14, MUTED)
		objective.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		col.add_child(objective)
		actions.add_child(_button("Begin mission", _start_campaign_match.bind(chapter)))
	play_next.call()

func _campaign_book_next(player: AudioStreamPlayer, lines: Array, labels: Array[Label], scroll: ScrollContainer, state: Dictionary) -> void:
	if not is_instance_valid(player) or not player.is_inside_tree():
		return
	if bool(state.get("read_all", false)) or int(state["index"]) >= lines.size():
		return
	for label in labels:
		label.hide()
		label.modulate = Color.WHITE
	var index: int = int(state["index"])
	state["index"] = index + 1
	var label: Label = labels[index]
	label.show()
	var cue: Dictionary = lines[index]
	var show_speaker: Callable = state["show_speaker"]
	show_speaker.call(cue)
	scroll.ensure_control_visible.call_deferred(label)
	# Silent, muted, or missing recordings remain readable until Next line.
	if menu_settings.master_muted or menu_settings.voices_muted or menu_settings.voices_volume <= 0.0:
		return
	var path: String = str(cue.get("audio", ""))
	if path.is_empty() or not ResourceLoader.exists(path):
		return
	var stream := load(path) as AudioStream
	if stream == null:
		return
	player.stream = stream
	player.play()


func _start_campaign_match(chapter: int) -> void:
	_stop_campaign_voice()
	if not bool(network.call("start_campaign", chapter, selected_campaign_run)):
		_show_campaign_menu("Could not start mission.")

func _stop_campaign_voice() -> void:
	var recorded := get_node_or_null("CampaignVoice") as AudioStreamPlayer
	if recorded != null:
		recorded.stop()
	if campaign_speaking:
		DisplayServer.tts_stop()
		campaign_speaking = false

func _campaign_play_dialogue(entry: Dictionary, status_label: Label) -> void:
	_stop_campaign_voice()
	var existing := get_node_or_null("CampaignVoice") as AudioStreamPlayer
	if existing != null:
		existing.stop()
	if menu_settings.master_muted or menu_settings.voices_muted or menu_settings.voices_volume <= 0.0:
		status_label.text = "Voice audio is muted in Settings."
		return
	var path: String = str(entry.get("audio", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		if existing == null:
			existing = AudioStreamPlayer.new()
			existing.name = "CampaignVoice"
			existing.bus = "Voices"
			add_child(existing)
		existing.stream = load(path) as AudioStream
		existing.play()
		status_label.text = ""
		return
	if DisplayServer.get_name() == "headless":
		status_label.text = "Voice preview unavailable."
		return
	var voices: PackedStringArray = DisplayServer.tts_get_voices_for_language("en")
	if voices.is_empty():
		status_label.text = "No system speech voice available. Recorded dialogue is pending."
		return
	var volume: int = roundi(menu_settings.voices_volume)
	DisplayServer.tts_speak(str(entry["dialogue"]), voices[0], volume, 1.0, 1.0, 0, true)
	campaign_speaking = true
	status_label.text = "Temporary system voice · final recording pending"

func _start_tutorial() -> void:
	network.call("start_tutorial")

func _start_solo_from_setup() -> void:
	var opponents: Array = []
	var colors: Array = []
	for id in RULES.ordered_peers(solo_players):
		colors.append(int(solo_players[id]["color"]))
		if id != 1:
			opponents.append(int(id))
	var seed_text: String = solo_seed_edit.text.strip_edges()
	if not seed_text.is_empty() and not seed_text.is_valid_int():
		solo_seed_edit.grab_focus()
		return
	var map_seed: int = solo_random_seed if seed_text.is_empty() else seed_text.to_int()
	network.call("start_solo", 1, opponents, colors, map_seed, MAP.LAYOUTS[solo_layout_picker.selected], RULES.PLAYABLE_MODES[solo_mode_picker.selected], MAP.PIRATE_LEVELS[solo_pirate_picker.selected], _solo_map_settings())

func _show_multiplayer(hosting: bool = false, restoring: bool = false) -> void:
	screen = "multiplayer"
	var col := _root()
	_setup_header(col, "HOST SAVED GAME" if restoring else ("HOST GAME" if hosting else "JOIN GAME"))
	var panel := _panel()
	col.add_child(panel)
	var form := VBoxContainer.new()
	form.add_theme_constant_override("separation", 10)
	panel.add_child(form)
	form.add_child(_text("DISPLAY NAME", 13, MUTED))
	name_edit = LineEdit.new()
	name_edit.text = str(network.get("display_name"))
	name_edit.max_length = 24
	form.add_child(name_edit)
	address_edit = LineEdit.new()
	address_edit.text = saved_ip
	if not hosting:
		form.add_child(_text("HOST IP ADDRESS", 13, MUTED))
	form.add_child(address_edit)
	address_edit.visible = not hosting
	if restoring:
		form.add_child(_button("Choose save", _open_saved_games.bind(true)))
	else:
		form.add_child(_button("HOST GAME" if hosting else "JOIN GAME", _host if hosting else _join))
	multiplayer_status_label = _text(str(network.get("status")), 14, MUTED)
	form.add_child(multiplayer_status_label)
	if hosting:
		return
	var browser_panel := _panel()
	browser_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(browser_panel)
	var browser := VBoxContainer.new()
	browser_panel.add_child(browser)
	var browser_header := HBoxContainer.new()
	browser.add_child(browser_header)
	var browser_title := _text("Available games (LAN)", 20)
	browser_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser_header.add_child(browser_title)
	browser_header.add_child(_button("REFRESH", func() -> void: network.call("start_lobby_browser", address_edit.text)))
	var browser_scroll := ScrollContainer.new()
	browser_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	browser_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	browser.add_child(browser_scroll)
	browser_list = VBoxContainer.new()
	browser_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	browser_scroll.add_child(browser_list)
	network.call("start_lobby_browser", address_edit.text)
	_refresh_browser()

func _refresh_browser() -> void:
	if screen != "multiplayer" or not is_instance_valid(browser_list):
		return
	for child in browser_list.get_children():
		browser_list.remove_child(child)
		child.queue_free()
	var available: Dictionary = network.get("discovered_lobbies")
	if available.is_empty():
		var empty := _text("No games discovered. Direct IP joining is still available.", 14, MUTED)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		browser_list.add_child(empty)
		return
	var addresses: Array = available.keys()
	addresses.sort()
	for address in addresses:
		var info: Dictionary = available[address]
		var row := HBoxContainer.new()
		browser_list.add_child(row)
		var label := _text("%s · %d/8 · %s · %s" % [info["name"], int(info["players"]), info["layout"], address], 14)
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		label.clip_text = true
		label.tooltip_text = label.text
		row.add_child(label)
		var join_button := _button("JOIN GAME", _join_discovered.bind(str(address)))
		row.add_child(join_button)

func _join_discovered(address: String) -> void:
	address_edit.text = address
	_join()

func _host() -> void:
	if not bool(network.call("host_game", name_edit.text)):
		_show_multiplayer(true)

func _join() -> void:
	saved_ip = address_edit.text
	if not bool(network.call("join_game", name_edit.text, saved_ip)):
		_show_multiplayer()

func _show_lobby() -> void:
	screen = "lobby"
	showing_saved_lobby = not str(network.get("restore_title")).is_empty()
	if not showing_saved_lobby:
		_build_match_setup(false)
		return
	var col := _root()
	var header := HBoxContainer.new()
	col.add_child(header)
	var title_text: String = network.get("restore_title")
	var title := _text(title_text, 28)
	title.clip_text = true
	title.tooltip_text = title_text
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title)
	header.add_child(_button("Leave lobby", _leave))
	col.add_child(_text("%s · %s" % [network.get("game_mode"), network.get("map_layout")], 14, MUTED))
	var panel := _panel()
	col.add_child(panel)
	roster = VBoxContainer.new()
	roster.add_theme_constant_override("separation", 4)
	panel.add_child(roster)
	saved_lobby_hint = _text("", 14, MUTED)
	col.add_child(saved_lobby_hint)
	_build_lobby_chat(col)
	var footer := HBoxContainer.new()
	col.add_child(footer)
	status_label = _text("", 14, MUTED)
	status_label.clip_text = true
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(status_label)
	ready_button = _button("Ready", _toggle_ready)
	start_button = _button("Resume match", Callable(network, "start_match"))
	footer.add_child(ready_button)
	footer.add_child(start_button)
	_refresh_status()
	_refresh_roster()
	_refresh_chat()

func _refresh_saved_roster(entries: Dictionary) -> void:
	for child in roster.get_children():
		roster.remove_child(child)
		child.queue_free()
	var is_host: bool = multiplayer.is_server()
	var is_lobby: bool = network.get("phase") == "lobby"
	var local_id: int = network.call("local_faction_id")
	var occupants: Dictionary = network.get("restore_occupants")
	for faction in RULES.ordered_peers(entries):
		var entry: Dictionary = entries[faction]
		var ai: bool = entry.get("ai", false)
		var color: int = entry["color"]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 12)
		roster.add_child(row)
		var saved_name: String = str(entry["name"]).trim_suffix(" (AI)") if ai else entry["name"]
		var name_text: String = "%s · %s" % [RULES.COLOR_NAMES[color], saved_name]
		var label := _text(name_text, 16, RULES.EMPIRE_COLORS[color])
		label.clip_text = true
		label.tooltip_text = name_text
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(label)
		if is_host and faction != 1 and not ai:
			var picker := OptionButton.new()
			picker.custom_minimum_size.x = 220
			picker.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
			picker.add_item("Unassigned", 0)
			var options: Dictionary = network.call("restore_guest_options", faction)
			for peer_id in options:
				picker.add_item(options[peer_id], peer_id)
			picker.select(picker.get_item_index(network.call("restore_assigned_peer", faction)))
			picker.disabled = not is_lobby or options.is_empty()
			picker.item_selected.connect(func(index: int) -> void:
				var error: String = network.call("assign_restore_faction", faction, picker.get_item_id(index))
				if not error.is_empty():
					_refresh_roster()
					saved_lobby_hint.text = error
					saved_lobby_hint.show())
			row.add_child(picker)
		else:
			var occupant_name: String = "AI" if ai else str(occupants.get(faction, "Unassigned"))
			var occupant := _text(occupant_name, 14, MUTED)
			occupant.custom_minimum_size.x = 220
			occupant.clip_text = true
			occupant.tooltip_text = occupant_name
			row.add_child(occupant)
		var ready_text: String = ""
		if faction != 1 and not ai and occupants.has(faction):
			ready_text = "Ready" if entry["ready"] else "Waiting"
		var ready := _text(ready_text, 14, MUTED)
		ready.custom_minimum_size.x = 64
		row.add_child(ready)
	ready_button.visible = not is_host and local_id > 0
	ready_button.disabled = not is_lobby
	ready_button.text = "Unready" if entries.get(local_id, {}).get("ready", false) else "Ready"
	start_button.visible = is_host
	start_button.disabled = not bool(network.call("can_start"))
	saved_lobby_hint.text = "Waiting for a faction assignment." if not is_host and local_id == 0 else ""
	saved_lobby_hint.visible = not saved_lobby_hint.text.is_empty()
	chat_edit.editable = is_lobby

func _refresh_status() -> void:
	if screen == "lobby" and is_instance_valid(status_label):
		status_label.text = str(network.get("status"))
	elif screen == "multiplayer" and is_instance_valid(multiplayer_status_label):
		multiplayer_status_label.text = str(network.get("status"))

func _reroll_solo_map() -> void:
	var text: String = solo_seed_edit.text.strip_edges()
	var previous: int = text.to_int() if text.is_valid_int() else solo_random_seed
	solo_random_seed = MAP.reroll_seed(previous)
	solo_seed_edit.text = ""
	solo_seed_edit.placeholder_text = str(solo_random_seed)
	_refresh_solo_preview()

func _refresh_solo_preview() -> void:
	if not is_instance_valid(solo_preview) or not is_instance_valid(solo_seed_edit):
		return
	var is_arena: bool = false
	var conquest: bool = RULES.PLAYABLE_MODES[solo_mode_picker.selected] == RULES.MODE_CONQUEST
	solo_layout_picker.disabled = is_arena
	solo_pirate_picker.disabled = conquest
	solo_setting_pickers["empire"].disabled = conquest
	for index in range(MAP.LAYOUTS.size()):
		solo_layout_picker.set_item_disabled(index, MAP.layout_for_mode(MAP.LAYOUTS[index], RULES.PLAYABLE_MODES[solo_mode_picker.selected], solo_players.size()) != MAP.LAYOUTS[index])
	if solo_layout_picker.is_item_disabled(solo_layout_picker.selected):
		solo_layout_picker.select(MAP.LAYOUTS.find(MAP.default_layout_for_mode(RULES.PLAYABLE_MODES[solo_mode_picker.selected])))
	solo_seed_edit.editable = not is_arena
	solo_reroll.visible = not is_arena
	solo_preview.set_meta("arena", is_arena)
	if is_arena:
		solo_preview.queue_redraw()
		return
	var value: String = solo_seed_edit.text.strip_edges()
	if not value.is_empty() and not value.is_valid_int():
		solo_preview.set_meta("map", {})
		solo_preview.set_meta("signature", [])
		solo_preview.queue_redraw()
		return
	var seed_value: int = solo_random_seed if value.is_empty() else value.to_int()
	_update_map_preview(solo_preview, solo_players, seed_value, MAP.LAYOUTS[solo_layout_picker.selected], MAP.PIRATE_LEVELS[solo_pirate_picker.selected], _solo_map_settings(), RULES.PLAYABLE_MODES[solo_mode_picker.selected])

func _new_map_preview(parent: Container) -> Control:
	var preview := MapPreview.new()
	preview.custom_minimum_size = Vector2(340, 280)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	preview.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(preview)
	preview.resized.connect(preview.queue_redraw)
	return preview

func _update_map_preview(preview: Control, entries: Dictionary, seed_value: int, layout: String, pirates: String, settings: Dictionary, mode: String, viewer: int = 1) -> void:
	settings = MAP.normalize_settings(settings)
	if entries.is_empty():
		preview.set_meta("map", {})
		preview.set_meta("signature", [])
		preview.queue_redraw()
		return
	var signature: Array = [seed_value, entries.size(), layout, pirates, settings, mode]
	if preview.get_meta("signature", []) != signature:
		preview.set_meta("map", MAP.generate_skirmish(seed_value, entries.size(), layout, pirates, settings, mode))
		preview.set_meta("signature", signature)
	var colors: Array[Color] = []
	var ordered: Array[int] = []
	ordered.assign(RULES.ordered_peers(entries))
	for id in ordered:
		colors.append(RULES.EMPIRE_COLORS[int(entries[id]["color"])])
	preview.set_meta("colors", colors)
	(preview as MapPreview).refresh_presentation(entries, ordered, colors, viewer)
	preview.queue_redraw()

func _map_layout_picker() -> OptionButton:
	var picker := OptionButton.new()
	for layout in MAP.LAYOUTS:
		picker.add_item(layout + " (Preview)" if layout in ["Hub", "Ring"] else layout)
	picker.select(0)
	picker.tooltip_text = "Hub and Ring are experimental regional maps with jump gateways."
	picker.disabled = true
	return picker

func _refresh_roster() -> void:
	if screen != "lobby" or not is_instance_valid(roster):
		return
	if showing_saved_lobby != (not str(network.get("restore_title")).is_empty()):
		_show_lobby()
		return
	var roster_data: Dictionary = network.get("players")
	if showing_saved_lobby:
		_refresh_saved_roster(roster_data)
		return
	var is_host: bool = multiplayer.is_server()
	var is_lobby: bool = str(network.get("phase")) == "lobby"
	_build_roster_rows(roster, roster_data, false)
	lobby_mode_picker.select(maxi(0, RULES.PLAYABLE_MODES.find(str(network.get("game_mode")))))
	lobby_mode_picker.disabled = not is_host or not is_lobby
	var is_arena: bool = str(network.get("game_mode")) == RULES.MODE_ARENA
	var conquest: bool = str(network.get("game_mode")) == RULES.MODE_CONQUEST
	lobby_preview.set_meta("arena", is_arena)
	lobby_layout_picker.select(maxi(0, MAP.LAYOUTS.find(str(network.get("map_layout")))))
	lobby_layout_picker.disabled = is_arena or not is_host or not is_lobby
	for index in range(MAP.LAYOUTS.size()):
		lobby_layout_picker.set_item_disabled(index, MAP.layout_for_mode(MAP.LAYOUTS[index], str(network.get("game_mode")), roster_data.size()) != MAP.LAYOUTS[index])
	lobby_pirate_picker.select(maxi(0, MAP.PIRATE_LEVELS.find(str(network.get("pirate_level")))))
	lobby_pirate_picker.disabled = not is_lobby or not is_host or is_arena or conquest
	var settings: Dictionary = MAP.normalize_settings(network.get("map_settings"))
	for key in lobby_setting_pickers:
		var choice: OptionButton = lobby_setting_pickers[key]
		choice.select(MAP.MAP_PRESETS[key].find(settings[key]))
		choice.disabled = not is_lobby or not is_host or is_arena or (conquest and key == "empire")
	var seed_value: int = int(network.get("lobby_map_seed"))
	if not lobby_seed_edit.has_focus():
		lobby_seed_edit.text = str(seed_value)
	lobby_seed_edit.editable = is_lobby and is_host and not is_arena
	lobby_reroll.visible = is_host and not is_arena
	lobby_reroll.disabled = not is_lobby
	if is_arena:
		lobby_preview.queue_redraw()
	else:
		_update_map_preview(lobby_preview, roster_data, seed_value, str(network.get("map_layout")), str(network.get("pirate_level")), settings, str(network.get("game_mode")), multiplayer.get_unique_id())
	ready_button.visible = not is_host
	ready_button.disabled = not is_lobby or not roster_data.has(multiplayer.get_unique_id())
	var my_entry: Dictionary = roster_data.get(multiplayer.get_unique_id(), {})
	ready_button.text = "UNREADY" if bool(my_entry.get("ready", false)) else "READY"
	start_button.visible = is_host
	start_button.disabled = not bool(network.call("can_start"))
	chat_edit.editable = is_lobby

func _refresh_chat() -> void:
	if screen != "lobby" or not is_instance_valid(chat_log):
		return
	chat_log.clear()
	var messages: Array = network.get("history")
	for item in messages:
		chat_log.add_text(str((item as Dictionary).get("text", "")) + "\n")

func _color_selected(index: int, id: int) -> void:
	network.call("choose_color", id, index + 1)


func _toggle_ready() -> void:
	network.call("toggle_ready")

func _start_match() -> void:
	_apply_lobby_seed()
	network.call("start_match")

func _send_chat() -> void:
	if not is_instance_valid(chat_edit) or chat_edit.text.strip_edges().is_empty():
		return
	network.call("send_chat", chat_edit.text)
	chat_edit.clear()

func _leave() -> void:
	network.call("leave_session")
	_show_multiplayer()
