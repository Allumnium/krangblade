extends Control
## Planet map and inspector. Host/solo session owns all simulation mutations.
const MAP = preload("res://scripts/planet_map.gd")
const HUD = preload("res://scripts/ui_theme.gd")
const UI_TEXT = preload("res://scripts/ui_text.gd")
const CostButton = preload("res://scripts/cost_button.gd")
const QUEUE_VIEW = preload("res://scripts/construction_queue_view.gd")
const COMMAND_CARD_UI = preload("res://scripts/command_card_ui.gd")
const COMMAND_HOTKEYS = preload("res://scripts/command_hotkeys.gd")
const MATCH_SETTINGS = preload("res://scripts/match_settings.gd")
const MATCH_NOTICE_UI = preload("res://scripts/match_notice_ui.gd")
const HULL_ART = preload("res://scripts/hull_art.gd")
const FOG_OF_WAR = preload("res://scripts/fog_of_war.gd")
const REGIONAL_VIEW = preload("res://scripts/regional_view.gd")
const TERRITORY_VIEW = preload("res://scripts/territory_view.gd")
const CAMERA_VIEW = preload("res://scripts/camera_view.gd")
const UI_COMMAND_DETAILS = {
	"move": "Move directly to any point inside the map.",
	"stop": "Cancel orders and stop.",
	"hold": "Hold position; weapons remain active.",
	"patrol": "Patrol a route. Shift adds waypoints.",
	"attack": "Attack or attack-move. Neutral targets require war confirmation.",
	"load": "Load cargo from a resource depot.",
	"unload": "Deliver cargo or drop in space.",
	"repair": "Repair a friendly ship or structure.",
	"deliver_farm": "Unload carried cargo at a nearby station.",
	"guard": "Click to guard a point or escort a ship. Drag to sweep an area for visible intruders.",
	"transform": "Establish a station in an eligible neutral system.",
	"auto_explore": "Surveys fog and avoids detected hostiles. Another order ends exploration.",
	"stance": "Defensive: engage nearby enemies, briefly chase and protect visible allies when idle. Aggressive: seek sensed enemies when idle.",
	"auto_mine": "Automatically mine Metals and deliver cargo.",
	"auto_mine_crystal": "Automatically mine Crystals and deliver cargo.",
	"auto_repair": "Automatically repair nearby eligible damaged friendly units and structures.",
	"trade_route": "Select a foreign station.",
	"auto_logistics": "Support team miners, supply construction and depots, and redistribute cargo within your team.",
	"collect": "Select a Pulsar to collect antimatter; right-click toggles automatic collection.",
}
const CODEX = preload("res://scripts/codex.gd")
const BACKDROP = preload("res://scripts/space_background.gd")
const NEBULA_VIEW = preload("res://scripts/nebula_view.gd")
const PLANET = preload("res://assets/ui/planet.svg")
const SFX = preload("res://scripts/match_sfx.gd")
const MATCH_AUDIO_TRACKER = preload("res://scripts/match_audio_tracker.gd")
const MATCH_DEVELOPER_TOOLS = preload("res://scripts/match_developer_tools.gd")
const MATCH_CONQUEST_UI = preload("res://scripts/match_conquest_ui.gd")
const CONTROL_GROUP_MANAGER = preload("res://scripts/control_group_manager.gd")
const MATCH_EMPIRE_UI = preload("res://scripts/match_empire_ui.gd")
const MATCH_RESOURCE_HUD = preload("res://scripts/match_resource_hud.gd")
const SHIP_MOTION_VIEW = preload("res://scripts/ship_motion_view.gd")
const WORLD_RENDER_BATCHES = preload("res://scripts/world_render_batches.gd")
const CELESTIAL_VIEW = preload("res://scripts/celestial_view.gd")
const WORLD_EFFECTS = preload("res://scripts/world_effects.gd")
const PLANET_TRAFFIC = preload("res://scripts/planet_traffic_view.gd")
const STRUCTURE_VIEW = preload("res://scripts/structure_view.gd")
const ORDER_VIEW = preload("res://scripts/order_view.gd")
const MINIMAP_VIEW = preload("res://scripts/minimap_view.gd")
const LOGISTICS_VIEW = preload("res://scripts/logistics_view.gd")
const SELECTION_INSPECTOR = preload("res://scripts/selection_inspector.gd")
const TACTICAL_ALERTS = preload("res://scripts/tactical_alerts.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const RULES = preload("res://scripts/lobby_rules.gd")
const COLORS = RULES.EMPIRE_COLORS
const CONSOLE_WIDE_WIDTH: float = 1240.0
const OVERVIEW_WIDTH: float = 286.0
const YARD_WIDTH: float = 252.0
const HEADER_HEIGHT: float = 42.0
const LENS_STRIP_WIDTH: float = 32.0
const AUTOCAST_SLOTS = {"auto_mine": "mine_metal", "auto_mine_crystal": "mine_crystal", "auto_salvage": "salvage", "auto_repair": "repair", "auto_logistics": "logistics", "scan": "scan"}
const TRADE_MAX_EXTRA_HEIGHT: float = 48.0
# Projected system radius in logical screen pixels, independent of selection.

var session: Node
var developer_tools := MATCH_DEVELOPER_TOOLS.new()
var conquest_ui := MATCH_CONQUEST_UI.new()
var empire_ui := MATCH_EMPIRE_UI.new()
var resource_hud := MATCH_RESOURCE_HUD.new()
var ship_motion := SHIP_MOTION_VIEW.new()
var world_batches := WORLD_RENDER_BATCHES.new()
# Independent rendering resources; shared read-only simulation, art and fog.
var preview_batches := WORLD_RENDER_BATCHES.new()
var preview_celestial := CELESTIAL_VIEW.new()
var preview_structures := STRUCTURE_VIEW.new()
var preview_traffic := PLANET_TRAFFIC.new()
var preview_rendering: bool = false
var preview_poses: Dictionary = {}
var preview_center: Vector2 = Vector2.ZERO
var preview_fit: float = 1.0
var preview_zoom: float = 1.0
var preview_elapsed: float = 0.0
var celestial_view := CELESTIAL_VIEW.new()
# Draw callbacks are synchronous; camera geometry is fixed for their duration.
var _draw_projection_active: bool = false
var _pose_vision_memo: Dictionary = {}
var _pose_vision_team: int = 0
# Full service target map reused until the authority publishes a change.
var _service_refs_cache: Dictionary = {}
var _service_refs_state: Dictionary = {}
var _service_refs_signature: Array = []
var _draw_projection_size: Vector2
var _draw_map_size: Vector2
var _draw_world_center: Vector2
var _draw_fit: float
var _draw_zoom: float
var world_effects := WORLD_EFFECTS.new()
var planet_traffic := PLANET_TRAFFIC.new()
var structure_view := STRUCTURE_VIEW.new()
var order_view := ORDER_VIEW.new()
var minimap_view := MINIMAP_VIEW.new()
var logistics_view := LOGISTICS_VIEW.new()
var selection_inspector := SELECTION_INSPECTOR.new()
var sound_mixer: Node
# EVA speech is client-local and never changes simulation or network state.
var eva_player: AudioStreamPlayer
var eva_last: Dictionary = {}
var eva_tutorial_text: String = ""
var eva_pending_tutorial: String = ""
var eva_pending_construction: Array[String] = []
var eva_priority: int = 0
var eva_research: String = ""
var eva_completed: Array = []
var eva_income_red: bool = false
var eva_initialized: bool = false
const EVA_TUTORIAL = {
	"Build a Scout\nConstruct a replacement Scout at your shipyard.": "tutorial_build_scout",
	"Select your Scout\nScouts reveal unknown space and detect distant ships. Select the glowing Scout.": "tutorial_select_scout",
	"Explore the sector\nClick Explore to automatically scout unknown space to the west.": "tutorial_explore_scout",
	"Frontier secured!\nYour second station has its own production, storage and shipyard. The next sector is opening.": "tutorial_frontier_secured",
	"Build a Colony Ship\nColony Ships establish stations in neutral systems. Select your Medium shipyard and build one. If needed, allow population and resources to recover.": "tutorial_build_colony_ship",
	"Claim the frontier\nYour Colony Ship is establishing the new station. Wait for it to finish.": "tutorial_colonization_wait",
	"Claim the frontier\nClick Colonize to send your Colony Ship to the neutral star.": "tutorial_send_colony_ship",
	"Claim the frontier\nThe gold minimap objective marks the Frontier. Right-click the marked star on the minimap, or left-click to pan there and right-click the glowing neutral star.": "tutorial_frontier_minimap",
	"Claim the frontier\nSelect the glowing Colony Ship. Then send it to the neutral star.": "tutorial_select_colony_ship",
	"Build Industry\nHarvesters mine asteroids and deliver resources automatically. Select your station and choose Industry to produce Metals. Wait until construction finishes.": "tutorial_build_industry",
	"Build Housing\nMore residents provide tax income and ship crews. Build Housing at your station.": "tutorial_build_housing",
	"Upgrade your shipyard\nSelect the shipyard beside your station. Choose Upgrade to Medium to unlock more ships.": "tutorial_upgrade_shipyard_medium",
	"Construct a Fighter\nFighters defend your territory and engage hostile ships. Select your shipyard and queue a Fighter. Ships cost credits to maintain. Disband releases a ship with its crew and cargo, without a refund; it will become a pirate.": "tutorial_build_fighter",
	"Tutorial session ended. Return to the menu to replay.": "tutorial_session_ended",
	"Open trade\nOpen Empire → Diplomacy. Enable Trade with Neighbor; both sides must permit it.": "tutorial_enable_neighbor_trade",
	"Make a trade\nFreighters transport resources and trade between empires. Build one at a shipyard, then allow it to trade.": "tutorial_build_freighter",
	"Defend your territory\nSelect a Fighter, choose Patrol or Move, and order it to a point in your territory. Ships engage enemies automatically; watch for attack and loss alerts.": "tutorial_patrol_territory",
	"Combat\nSensors detect ships beyond vision without revealing the surrounding space. Select your Fighter to see its sensing radius. Attack the training pirate. If health runs low, move back into allied territory to repair.": "tutorial_attack_pirate",
	"Combat\nBuild a replacement Fighter at your Shipyard.": "tutorial_replace_fighter",
	"The Imperial Core is opening.": "tutorial_imperial_core_opening",
	"Tutorial objectives complete.": "tutorial_objectives_complete",
	"Repair your Fighter\nMove your damaged Fighter into allied territory. Wait for its health to recover before attacking again.": "tutorial_repair_fighter",
	"Defend your territory\nBuild a replacement Fighter at your Shipyard.": "tutorial_replace_fighter",
	"Prepare a shipyard\nBuild a Shipyard at an owned station.": "tutorial_build_shipyard",
	"Prepare a shipyard\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait",
	"Prepare a shipyard\nSelect a Small shipyard and upgrade it to Medium.": "tutorial_upgrade_shipyard_medium",
	"Imperial trade\nBuild a replacement Freighter at your Shipyard.": "tutorial_build_freighter",
	"Build a Colony Ship\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait",
	"Build Industry\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait",
	"Build a Farm\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait",
	"Build Housing\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait",
	"Upgrade your shipyard\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait",
	"Construct a Fighter\nConstruction underway. Wait for the queued job to complete.": "tutorial_construction_wait"
}

var campaign_radio: AudioStreamPlayer
var campaign_radio_seen: Dictionary = {}
var campaign_radio_queue: Array[Dictionary] = []
var campaign_radio_read_until: int = 0
var unit_voice: AudioStreamPlayer
var unit_voice_last_ms: int = -3000
var unit_intro_ready_ms: int = 0
const UNIT_INTRO_ALTERNATES = {
	"fighter": "fighter_command_2",
	"cruiser": "cruiser_command_3",
	"destroyer": "destroyer_command_2",
	"railgun": "railgun_command_2",
	"scout": "scout_command_3",
	"harvester": "harvester_command_3",
	"freighter": "freighter_command_3",
	"lab": "lab_command_5",
	"colony": "colony_command_5",
}
var unit_voice_command_ms: int = -6000
var unit_voice_last_command: String = ""
var unit_voice_last_line: String = ""
var unit_voice_selection_ms: Dictionary = {}
var unit_voice_streams: Dictionary = {}
var mining_audio_elapsed: float = 0.0
var audio_tracker := MATCH_AUDIO_TRACKER.new()
var alert_tracker := TACTICAL_ALERTS.new()
const MUSIC_DIRECTOR = preload("res://scripts/music_director.gd")
var music_director := MUSIC_DIRECTOR.new()
var background_music: AudioStreamPlayer

var map_canvas: Control
var space_backdrop: ColorRect
var nebula_view := NEBULA_VIEW.new()
var header_panel: PanelContainer
var inspector_panel: PanelContainer
var inspector_slot: Control
var overview_panel: PanelContainer
var console_panel: PanelContainer
var minimap: Control
var match_timer_panel: PanelContainer
var match_timer_label: Label
var lens_column: VBoxContainer
var weapon_arc_lens: bool = false
var weapon_arc_button: Button
var console_columns: HBoxContainer
var console_center: VBoxContainer
var console_center_spacer: Control
var console_right_body: VBoxContainer
var console_profile: Control
var empty_selection: Label
var command_grids: Dictionary = {}
var hotkeys := COMMAND_HOTKEYS.new()
var match_settings := MATCH_SETTINGS.new()
var notice_ui := MATCH_NOTICE_UI.new()
var station_commands: VBoxContainer
var star_command_grid: GridContainer
var star_station_button: Button
var star_dyson_button: Button
var foreign_trade_grid: GridContainer
var station_primary_grid: GridContainer
var attachment_command_grid: GridContainer
var attachment_build_buttons: Dictionary = {}
var attachment_upgrade_button: Button
var attachment_dismantle_button: Button
var attachment_dismantle_dialog: ConfirmationDialog
var attachment_dismantle_request: Array = []
var attachment_status: RichTextLabel
var attachment_status_key: Array[String] = []
var selected_attachment_port: int = -1
var selected_empty_port: int = 0
var station_select_yards_button: Button
var station_upgrade_buttons: Dictionary = {}
var constructor_build_grid: GridContainer
var constructor_build_open: bool = false
var station_trade: VBoxContainer
var station_trade_back: Button
var station_build_buttons: Dictionary = {}
var queue_view := QUEUE_VIEW.new()
var command_card_ui := COMMAND_CARD_UI.new()
var station_card: String = "primary"
const TUTORIAL_TRANSITION_MS: int = 3000
var tutorial_presented_step: String = ""
var tutorial_transition_until_ms: int = 0
var tutorial_replay: Button
var tutorial_hint: Label
var tutorial_heading: Label
var tutorial_locate: Button
var tutorial_exit: Button
var tutorial_focus_target: Dictionary = {}
var tutorial_focused_target: Dictionary = {}
var tutorial_goal_zones: Array = []
var tutorial_exit_requested: bool = false
var tutorial_world_system: int = -1
var tutorial_panel: PanelContainer
var tutorial_highlight: Control
var tutorial_targets: Array[Control] = []
var tutorial_world_kind: String = ""
var tutorial_world_ship: int = -1
var tutorial_map_extent := Vector2.ZERO
var tutorial_world_point := Vector2.INF
var tutorial_world_radius: float = 0.0
var station_selected_index: int = -1
var station_queue: HFlowContainer
var station_queue_rows: Dictionary = {}
var station_details: VBoxContainer
var station_columns: HBoxContainer
var yard_columns: HBoxContainer
var station_queue_panel: VBoxContainer
var station_queue_heading: Label
var population_label: Label
var raw_antimatter_label: Label
var population_delta_label: Label
var camera := CAMERA_VIEW.new()
var drag_button: int = 0
var hull_art := HULL_ART.new()
var interaction_scroll: ScrollContainer
var interaction_panel: VBoxContainer
var objectives_overlay: Control
var send_colony_button: Button
var selected: int = -1
var selected_body: int = -1
var selected_yard: int = -1
var selected_yard_count: int = 0
var building_selection_kind: String = ""
var selected_buildings: Dictionary = {}
var parked_building_types: Dictionary = {}
var building_group_panel: VBoxContainer
var building_group_grid: GridContainer
var building_group_title: Label
var building_group_rows: Dictionary = {}
var selection_double_click: bool = false
var yard_overview: VBoxContainer
var yard_title: Label
var yard_context: Label
var yard_status: Label
var yard_detail: Label
var yard_costs: GridContainer
var yard_progress: ProgressBar
var yard_upgrades: Dictionary = {}
var yard_cancel: Button
var direct_control_id: int = -1
var direct_control_started_ms: int = 0
var direct_control_confirmed: bool = false
var direct_input_elapsed: float = 0.0
var direct_fire_held: bool = false
var direct_fire_pending: bool = false
var direct_click_aim: Vector2 = Vector2.ZERO
var selected_ship_id: int = -1
var selected_units: Array[int] = []
var global_army_selection: bool = false
var command_kind: String = ""
var command_selection: Array[int] = []
var control_group_manager := CONTROL_GROUP_MANAGER.new()
var last_control_group_recall: int = -1
var last_control_group_recall_ms: int = -1000
var control_group_strip: HBoxContainer
var global_selection_strip: HBoxContainer
var selection_start: Vector2 = Vector2.ZERO
var selection_end: Vector2 = Vector2.ZERO
var selecting_units: bool = false
var formation_button: int = 0
var circle_drag_button: int = 0
var circle_drag_center: Vector2 = Vector2.INF
var circle_drag_edge: Vector2 = Vector2.INF
var circle_drag_screen: Vector2 = Vector2.ZERO
var formation_path := PackedVector2Array()
var formation_pointer := Vector2.ZERO
var formation_length: float = 0.0
var formation_mode: String = ""
var formation_append: bool = false
var formation_force_position: bool = false
var selected_field: int = -1
var selected_regional_gate: int = -1
var selected_rock: int = -1
var field_command_grid: GridContainer
var field_commands: Dictionary = {}
var planet_overview: VBoxContainer
var body_overview: VBoxContainer
var body_title: Label
var body_context: Label
var body_status: Label
var ship_overview: VBoxContainer
var ship_title: Label
var ship_owner_label: Label
var preview_camera_ready: bool = false
var ship_detail: RichTextLabel
var ship_population: Label
var ship_task: Label
var colony_morph_progress: ProgressBar
var fleet_scroll: ScrollContainer
var fleet_overview: VBoxContainer
var depot_controls: VBoxContainer
var depot_policy_rows: Dictionary = {}
var depot_policy_id: int = -1
var fleet_title: Label
var fleet_detail: Label
var hold_button: Button
var unload_button: Button
var yard_command_scroll: VBoxContainer
var yard_command_card: VBoxContainer
var yard_command_grid: GridContainer
var yard_commands: Dictionary = {}
var yard_top_slots: Array[Control] = []
var yard_bottom_slots: Array[Control] = []
var yard_row_spacers: Array[Control] = []
var yard_layout_key: Array = []
var yard_queue: HFlowContainer
var yard_queue_rows: Dictionary = {}
var command_card: GridContainer
var command_buttons: Dictionary = {}
var pending_command: String = ""
var _disband_confirmation: Array[int] = []
var _disband_icon: TextureRect
var wall_drag_start: Vector2 = Vector2.INF
var wall_drag_end: Vector2 = Vector2.INF
var fleet_cargo: HBoxContainer
var fleet_cargo_footer: HBoxContainer
var fleet_cargo_labels: Dictionary = {}
var initial_selection_done: bool = false
var game_visual_clock: float = 0.0
var info: Label
var visual_clock: float = 0.0
var population_icons: Dictionary = {}
var production_summary: VBoxContainer
var production_values: Dictionary = {}
var system_owner_label: Label
var neutral_system_details: VBoxContainer
var neutral_system_values: Dictionary = {}
var leave: Button
var match_menu: AcceptDialog
var match_menu_heading: Label
var match_options: AcceptDialog
var leave_confirmation: ConfirmationDialog
var codex: Window
var match_result_dialog: AcceptDialog
var result_retry_checkpoint: Button
var result_next_mission: Button
var result_action_error: Label
var match_result_shown: bool = false
var result_statistics: ScrollContainer
var result_content: VBoxContainer
var result_graph: PerformanceGraph
var defeated_shown: bool = false
var menu_exit: Button
var match_result_available: Button
var save_browser: AcceptDialog
var menu_save: Button
var menu_load: Button

func _ready() -> void:
	theme = HUD.create()
	session = get_node("/root/GameSession")
	hull_art.configure_variants(_state(), _me())
	developer_tools.session = session
	developer_tools.reveal_requested = _reveal_debug_map
	developer_tools.mining_audio_requested = _mining_audio_debug
	session.connect("phase_changed", _refresh)
	session.connect("status_changed", _refresh)
	session.connect("economy_changed", _on_economy_changed)
	sound_mixer = SFX.new()
	background_music = AudioStreamPlayer.new()
	add_child(background_music)
	music_director.configure(self, background_music)
	match_settings.configure(background_music, hotkeys, command_card_ui, _label, _button, get_viewport_rect, sound_mixer.play_cue.bind("queueAdd"))
	match_settings.load_settings()
	match_settings.apply_settings()
	add_child(sound_mixer)
	campaign_radio = AudioStreamPlayer.new()
	campaign_radio.bus = "Voices"
	add_child(campaign_radio)
	unit_voice = AudioStreamPlayer.new()
	unit_voice.bus = "Voices"
	unit_voice.volume_db = -8.0
	add_child(unit_voice)
	eva_player = AudioStreamPlayer.new()
	eva_player.bus = "Assistant Voice"
	add_child(eva_player)
	eva_player.finished.connect(_eva_finish)
	alert_tracker.voice_event = _eva_alert
	get_tree().node_added.connect(_sound_button_added)
	session.connect("chat_changed", _sound_chat)
	_build_ui()
	if bool(session.get("restored_game")):
		var mission: Dictionary = _state().get("campaign_mission", {})
		for message in mission.get("messages", []):
			campaign_radio_seen[str(message["id"])] = true
			notice_ui.post_campaign_message(int(mission["chapter"]), message)
	session.connect("save_finished", _on_save_finished)
	session.connect("checkpoint_failed", notice_ui.post_save_error)
	if OS.is_debug_build():
		developer_tools.music_host = self
		developer_tools.music_director = music_director
		developer_tools.build_chat_controls(notice_ui.match_chat_content, _button, notice_ui.local_console_notice, notice_ui.clear_history)
	hotkeys.load_overrides(match_settings.settings, command_card_ui)
	resource_hud.build_hover(self)
	match_settings.apply_settings()
	_on_economy_changed()
	session.call("match_scene_loaded")

func _exit_tree() -> void:
	if get_tree().node_added.is_connected(_sound_button_added):
		get_tree().node_added.disconnect(_sound_button_added)
	if Input.mouse_mode == Input.MOUSE_MODE_CONFINED:
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	music_director.stop()

func _label(value: String, font_size: int = 14) -> Label:
	var label := Label.new()
	label.text = value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.add_theme_font_size_override("font_size", font_size)
	return label

func _button(text: String, action: Callable, parent: Container, with_recipe: bool = false) -> Button:
	var b: Button = CostButton.new()
	b.text = text
	b.pressed.connect(action)
	b.custom_minimum_size.y = 23 if is_instance_valid(console_panel) and console_panel.is_ancestor_of(parent) else 32
	parent.add_child(b)
	return b

func _build_ui() -> void:
	_build_map_layers()
	_build_match_notices()
	_build_world_effect_batches()
	_build_match_header()
	_build_match_dialogs()
	_build_command_deck()
	_build_right_body()
	var selection_content: VBoxContainer = _build_selection_overview()
	_build_fleet_and_yard_cards(console_right_body, selection_content)
	_build_station_overview()
	_build_station_interaction(console_right_body)
	_build_trade_controls()
	_connect_match_ui_layout()
	if bool(session.get("tutorial_active")):
		_build_tutorial_opening_hint()

func _build_tutorial_opening_hint() -> void:
	tutorial_panel = PanelContainer.new()
	tutorial_panel.z_index = 5
	tutorial_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	tutorial_panel.add_theme_stylebox_override("panel", HUD.panel_box(8, true))
	add_child(tutorial_panel)
	var column := VBoxContainer.new()
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_panel.add_child(column)
	tutorial_heading = _label("TUTORIAL · HOME SYSTEM", 14)
	tutorial_heading.add_theme_color_override("font_color", HUD.ACCENT)
	tutorial_heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tutorial_heading.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(tutorial_heading)
	tutorial_hint = _label("", 13)
	tutorial_hint.custom_minimum_size.x = 420.0
	tutorial_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tutorial_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	column.add_child(tutorial_hint)
	tutorial_replay = Button.new()
	tutorial_replay.text = "Replay instruction"
	tutorial_replay.pressed.connect(_eva_replay)
	column.add_child(tutorial_replay)
	tutorial_locate = Button.new()
	tutorial_locate.text = "Focus camera"
	tutorial_locate.focus_mode = Control.FOCUS_NONE
	tutorial_locate.pressed.connect(_tutorial_focus_camera)
	column.add_child(tutorial_locate)
	tutorial_locate.hide()
	tutorial_exit = Button.new()
	tutorial_exit.text = "Return to main menu"
	tutorial_exit.pressed.connect(_leave)
	column.add_child(tutorial_exit)
	tutorial_exit.hide()
	tutorial_highlight = Control.new()
	tutorial_highlight.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tutorial_highlight.z_index = 8
	add_child(tutorial_highlight)
	tutorial_highlight.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tutorial_highlight.draw.connect(_draw_tutorial_glows)
	_layout_tutorial_panel()

# The action target is independent of the pulsing guidance target.
func _tutorial_focus_point(state: Dictionary) -> Vector2:
	if state.is_empty() or tutorial_focus_target.is_empty():
		return Vector2.INF
	if tutorial_focus_target.has("ship"):
		var id: int = int(tutorial_focus_target["ship"])
		for craft in state["ships"]:
			if int(craft["id"]) != id:
				continue
			if int(craft["owner"]) != _me() and id != int(state.get("tutorial_lesson", {}).get("combat_target", -1)):
				return Vector2.INF
			return ship_motion.world_position(craft, state["map"]["points"], session)
	elif tutorial_focus_target.has("system"):
		var index: int = int(tutorial_focus_target["system"])
		if index >= 0 and index < int(state["map"].get("tutorial_active_systems", 0)):
			return state["map"]["points"][index]
	return Vector2.INF

func _tutorial_focus_camera() -> void:
	var state: Dictionary = _state()
	var point: Vector2 = _tutorial_focus_point(state)
	if not point.is_finite():
		_refresh_tutorial_opening_hint(state)
		return
	if tutorial_focus_target.has("ship"):
		var extent := Vector2(650.0, 650.0)
		camera.zoom = maxf(camera.zoom, _bounds_zoom(Rect2(-extent, extent * 2.0)))
	_minimap_pan_to(point)
	tutorial_focused_target = tutorial_focus_target.duplicate()

# Apply once, never hide/show a held button during per-frame refresh.
func _tutorial_apply_actions(state: Dictionary) -> void:
	var available: bool = _tutorial_focus_point(state).is_finite()
	if available:
		var caption: String = str(tutorial_focus_target.get("caption", "Focus camera"))
		if tutorial_locate.text != caption:
			tutorial_locate.text = caption
	if tutorial_locate.visible != available:
		tutorial_locate.visible = available
	if available and tutorial_focus_target != tutorial_focused_target:
		_tutorial_mark_visible(tutorial_locate)
	if tutorial_exit.visible != tutorial_exit_requested:
		tutorial_exit.visible = tutorial_exit_requested
	if tutorial_exit_requested:
		_tutorial_mark_visible(tutorial_exit)

func _tutorial_goal_zone(state: Dictionary, index: int, caption: String) -> void:
	if index < 0 or index >= int(state["map"].get("tutorial_active_systems", 0)):
		return
	var radius: float = float(state["map"].get("tutorial_sector_size", 7000.0)) * 0.22
	tutorial_goal_zones.append({"point": state["map"]["points"][index], "radius": radius, "label": caption})

func _layout_tutorial_panel() -> void:
	if not is_instance_valid(tutorial_panel):
		return
	var width: float = minf(350.0, maxf(220.0, size.x - 24.0))
	tutorial_hint.custom_minimum_size.x = width - 16.0
	tutorial_panel.size = Vector2(width, tutorial_panel.get_combined_minimum_size().y)
	tutorial_panel.position = Vector2(8.0, header_panel.position.y + header_panel.size.y + 10.0)

func _tutorial_mark_visible(button: Control) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree() and not tutorial_targets.has(button):
		tutorial_targets.append(button)

func _tutorial_mark_button(button: Control, fallback: Control = null) -> void:
	if is_instance_valid(button) and button.is_visible_in_tree():
		_tutorial_mark_visible(button)
	else:
		_tutorial_mark_visible(fallback)
		if fallback == global_selection_strip.get_child(2):
			_tutorial_mark_visible(station_select_yards_button)
			tutorial_world_kind = "shipyard"
		elif fallback == global_selection_strip.get_child(0):
			tutorial_world_kind = "station"

func _tutorial_mark_station_module(kind: String, fallback: Control) -> void:
	var module_button: Control = attachment_build_buttons.get(kind)
	if is_instance_valid(module_button) and module_button.is_visible_in_tree():
		_tutorial_mark_visible(module_button)
	else:
		_tutorial_mark_button(module_button, fallback)

func _update_tutorial_highlight(state: Dictionary, poses: Dictionary) -> void:
	if not is_instance_valid(tutorial_highlight):
		return
	_layout_tutorial_panel()
	tutorial_world_point = Vector2.INF
	if not state.is_empty():
		var home: Dictionary = state["planets"][0]
		match tutorial_world_kind:
			"station":
				if ECONOMY.has_station(home):
					tutorial_world_point = _screen_point(ECONOMY.station_position(state, 0, celestial_view.orbit_time(state)))
					tutorial_world_radius = maxf(14.0, _station_radius() + 4.0)
			"shipyard":
				if not home["yards"].is_empty():
					tutorial_world_point = _screen_point(_building_world(state, Vector2i(0, 0), "shipyard"))
					tutorial_world_radius = maxf(14.0, HULL_ART.SHIPYARD_HALF_LENGTH * _ship_scale() + 4.0)
			"ship":
				if poses.has(tutorial_world_ship):
					var pose: Dictionary = poses[tutorial_world_ship]
					tutorial_world_point = _screen_point(pose["world"])
					tutorial_world_radius = maxf(14.0, hull_art.ui_radius(str(pose["kind"])) * _ship_scale() * HULL_ART.visual_scale(str(pose["kind"])) + 4.0)
				elif tutorial_world_ship == int(state.get("tutorial_lesson", {}).get("combat_target", -1)):
					for craft in state["ships"]:
						if int(craft["id"]) == tutorial_world_ship:
							tutorial_world_point = _screen_point(craft["position"])
							tutorial_world_radius = 18.0
							break
			"frontier":
				if tutorial_world_system >= 0 and tutorial_world_system < int(state["map"].get("tutorial_active_systems", 0)):
					tutorial_world_point = _screen_point(state["map"]["points"][tutorial_world_system])
				tutorial_world_radius = maxf(18.0, 44.0 * _fit() * camera.zoom)
	tutorial_highlight.queue_redraw()

func _draw_tutorial_glows() -> void:
	if empire_ui.dialog_visible() or _match_menu_open() or (is_instance_valid(codex) and codex.visible):
		return
	var pulse: float = 0.55 + 0.45 * (0.5 + 0.5 * sin(visual_clock * TAU / 1.2))
	var inverse: Transform2D = tutorial_highlight.get_global_transform().affine_inverse()
	for button in tutorial_targets:
		if not is_instance_valid(button) or not button.is_visible_in_tree():
			continue
		var bounds: Rect2 = button.get_global_rect()
		var rect := Rect2(inverse * bounds.position, bounds.size)
		# Layered translucent light, a bright core and an animated outer rim.
		tutorial_highlight.draw_rect(rect, Color(1.0, 0.77, 0.30, 0.12 * pulse))
		for layer in range(7, 0, -1):
			tutorial_highlight.draw_rect(rect.grow(float(layer) * 1.6), Color(1.0, 0.72, 0.18, 0.042 * pulse * float(8 - layer)), false, 2.0, true)
		tutorial_highlight.draw_rect(rect.grow(2.0), Color(1.0, 0.91, 0.53, pulse), false, 2.5, true)
	if tutorial_world_point.is_finite() and Rect2(Vector2.ZERO, _projection_size()).has_point(tutorial_world_point):
		var center: Vector2 = inverse * (map_canvas.get_global_rect().position + tutorial_world_point)
		var radius: float = tutorial_world_radius
		# The broad light overlaps the entity itself; the soft outer rings
		# remain visible when the object is represented by a tiny flag.
		for layer in range(12, 0, -1):
			tutorial_highlight.draw_circle(center, radius + float(layer) * 1.8, Color(1.0, 0.76, 0.24, 0.013 * pulse), true, -1.0, true)
		tutorial_highlight.draw_arc(center, radius + 4.0 + 5.0 * pulse, 0.0, TAU, 64, Color(1.0, 0.91, 0.55, pulse), 2.5, true)

# Group changing selection, repair and construction-wait cues into the
# same lesson; a new actionable lesson gets one real-time transition.
func _tutorial_step_key(hint: String) -> String:
	var heading: String = hint.get_slice("\n", 0)
	if heading in ["Repair your Fighter", "Combat"]:
		return "Combat"
	if heading in ["Prepare a shipyard", "Earn Imperial favor"]:
		return "Earn Imperial favor"
	if heading == "Make a trade":
		return "Build Freighter" if str(EVA_TUTORIAL.get(hint, "")) == "tutorial_build_freighter" else "Make a trade"
	if heading == "Claim the frontier" and str(EVA_TUTORIAL.get(hint, "")) == "tutorial_select_colony_ship":
		return "Select Colony Ship"
	return heading

func _tutorial_present_hint(hint: String) -> bool:
	var step: String = _tutorial_step_key(hint)
	var now: int = Time.get_ticks_msec()
	var ended: bool = str(EVA_TUTORIAL.get(hint, "")) == "tutorial_session_ended"
	if not tutorial_presented_step.is_empty() and step != tutorial_presented_step and not ended:
		if tutorial_transition_until_ms == 0:
			tutorial_transition_until_ms = now + TUTORIAL_TRANSITION_MS
		if now < tutorial_transition_until_ms:
			# Do not expose the next world, command, modal or minimap cue early.
			tutorial_targets.clear()
			tutorial_world_kind = ""
			tutorial_world_ship = -1
			tutorial_world_system = -1
			tutorial_world_point = Vector2.INF
			tutorial_focus_target.clear()
			tutorial_goal_zones.clear()
			tutorial_exit_requested = false
			tutorial_panel.hide()
			tutorial_replay.disabled = true
			eva_pending_tutorial = ""
			empire_ui.tutorial_guide("", -1, [], visual_clock)
			return false
	tutorial_transition_until_ms = 0
	tutorial_panel.show()
	tutorial_presented_step = step
	tutorial_replay.disabled = false
	if tutorial_hint.text != hint:
		tutorial_hint.text = hint
		_eva_tutorial(hint)
	return true

func _refresh_tutorial_opening_hint(state: Dictionary) -> void:
	if not is_instance_valid(tutorial_hint) or state.is_empty():
		return
	var progress: Dictionary = ECONOMY.getting_started_status(state, _me())
	var buildings: Dictionary = progress.get("buildings", {})
	var hint: String
	var active: int = int(state["map"].get("tutorial_active_systems", 1))
	var stations: Control = global_selection_strip.get_child(0)
	var yards: Control = global_selection_strip.get_child(2)
	tutorial_targets.clear()
	tutorial_world_kind = ""
	tutorial_world_ship = -1
	tutorial_world_system = -1
	tutorial_focus_target.clear()
	tutorial_goal_zones.clear()
	tutorial_exit_requested = false
	tutorial_heading.text = "TUTORIAL · FRONTIER" if active >= 2 else "TUTORIAL · HOME SYSTEM"
	if active >= 3:
		_refresh_tutorial_later_hint(state, yards)
		_tutorial_apply_actions(state)
		return
	if active >= 2:
		var owns_frontier: bool = int(state["planets"][1]["owner"]) == _me() and ECONOMY.has_station(state["planets"][1])
		if not owns_frontier:
			_tutorial_goal_zone(state, 1, "Frontier")
			tutorial_world_system = 1
		if owns_frontier:
			hint = "Frontier secured!\nYour second station has its own production, storage and shipyard. The next sector is opening."
		elif not state["ships"].any(func(ship: Dictionary) -> bool: return int(ship["owner"]) == _me() and ship["kind"] == "colony_ship"):
			hint = "Build a Colony Ship\nColony Ships establish stations in neutral systems. Select your Medium shipyard and build one. If needed, allow population and resources to recover."
			_tutorial_mark_button(yard_commands.get("colony_ship"), yards)
		else:
			var colony: Dictionary = {}
			for craft in state["ships"]:
				if int(craft["owner"]) == _me() and craft["kind"] == "colony_ship":
					colony = craft
					if selected_units.has(int(craft["id"])):
						break
			if ECONOMY.colony_en_route(state, _me(), 1) or ECONOMY.colony_morphing(colony):
				hint = "Claim the frontier\nYour Colony Ship is establishing the new station. Wait for it to finish."
				tutorial_world_kind = "frontier"
			elif selected == 1 and send_colony_button.is_visible_in_tree():
				hint = "Claim the frontier\nClick Colonize to send your Colony Ship to the neutral star."
				_tutorial_mark_visible(send_colony_button)
				tutorial_world_kind = "frontier"
			elif selected_units.has(int(colony["id"])):
				hint = "Claim the frontier\nThe gold minimap objective marks the Frontier. Right-click the marked star on the minimap, or left-click to pan there and right-click the glowing neutral star."
				tutorial_world_kind = "frontier"
			else:
				hint = "Claim the frontier\nSelect the glowing Colony Ship. Then send it to the neutral star."
				_tutorial_ship_cue(colony)
	elif not bool(state.get("tutorial_lesson", {}).get("explored", false)):
		var scout: Dictionary = _tutorial_owned_hull(state, "scout")
		if scout.is_empty():
			hint = "Build a Scout\nConstruct a replacement Scout at your shipyard."
			_tutorial_mark_button(yard_commands.get("scout"), yards)
		elif selected_units.has(int(scout["id"])) and is_instance_valid(command_buttons.get("auto_explore")) and command_buttons.get("auto_explore").is_visible_in_tree():
			hint = "Explore the sector\nClick Explore to automatically scout unknown space to the west."
			_tutorial_mark_visible(command_buttons.get("auto_explore"))
		else:
			hint = "Select your Scout\nScouts reveal unknown space and detect distant ships. Select the glowing Scout."
			_tutorial_ship_cue(scout)
		_tutorial_present_hint(hint)
		_tutorial_apply_actions(state)
		return
	elif not bool(buildings.get("Metals", false)):
		hint = "Build Industry\nSelect your station to build Industry."
		_tutorial_mark_station_module("industry", stations)
	elif not bool(buildings.get("Food", false)):
		hint = "Build Agriculture\nSelect your station to build Agriculture."
		_tutorial_mark_station_module("agriculture", stations)
	elif not bool(progress.get("shipyard", false)):
		hint = "Upgrade your shipyard\nSelect the shipyard beside your station. Choose Upgrade to Medium to unlock more ships."
		_tutorial_mark_button(yard_upgrades.get(2), yards)
	else:
		hint = "Construct a Fighter\nFighters defend your territory and engage hostile ships. Select your shipyard and queue a Fighter. Ships cost credits to maintain. Disband releases a ship with its crew and cargo, without a refund; it will become a pirate."
		_tutorial_mark_button(yard_commands.get("fighter"), yards)
	if active <= 2 and not tutorial_targets.is_empty() and not state["planets"].is_empty():
		var job_kind: String = ""
		var job_target: String = ""
		if active == 1:
			if not bool(buildings.get("Metals", false)):
				job_kind = "attachment"
				job_target = "industry"
			elif not bool(buildings.get("Food", false)):
				job_kind = "attachment"
				job_target = "agriculture"
			elif not bool(progress.get("shipyard", false)):
				job_kind = "yard_upgrade"
			else:
				job_kind = "fighter"
		elif not state["ships"].any(func(ship: Dictionary) -> bool: return int(ship["owner"]) == _me() and ship["kind"] == "colony_ship"):
			job_kind = "colony_ship"
		if not job_kind.is_empty() and state["planets"][0]["queue"].any(func(job: Dictionary) -> bool: return str(job["kind"]) == job_kind and (job_target.is_empty() or str(job.get("target", "")) == job_target)):
			hint = hint.get_slice("\n", 0) + "\nConstruction underway. Wait for the queued job to complete."
			tutorial_targets.clear()
			tutorial_world_kind = ""
	_tutorial_present_hint(hint)
	_tutorial_apply_actions(state)

func _tutorial_owned_hull(state: Dictionary, kind: String) -> Dictionary:
	var first: Dictionary = {}
	for craft in state["ships"]:
		if int(craft["owner"]) == _me() and craft["kind"] == kind:
			if selected_units.has(int(craft["id"])):
				return craft
			if first.is_empty():
				first = craft
	return first

func _tutorial_ship_cue(craft: Dictionary) -> void:
	if craft.is_empty():
		return
	tutorial_world_kind = "ship"
	tutorial_world_ship = int(craft["id"])
	tutorial_focus_target = {"ship": tutorial_world_ship, "caption": "Locate " + UI_TEXT.ship_kind_name(str(craft["kind"]))}

func _tutorial_has_queued_hull(state: Dictionary, kind: String) -> bool:
	for system in state["planets"]:
		if int(system["owner"]) == _me() and system["queue"].any(func(job: Dictionary) -> bool: return str(job["kind"]) == kind):
			return true
	return false

func _refresh_tutorial_later_hint(state: Dictionary, yards: Control) -> void:
	var lesson: Dictionary = state.get("tutorial_lesson", {})
	var active: int = int(state["map"]["tutorial_active_systems"])
	var empire_button: Control = global_selection_strip.get_child(3)
	var hint: String = ""
	var modal_hint: String = ""
	var modal_tab: int = -1
	var modal_controls: Array = []
	tutorial_heading.text = "TUTORIAL · NEIGHBOR" if active == 3 else "TUTORIAL · EMPIRE"
	if not state.get("match_result", {}).is_empty() or state.get("eliminated", []).has(_me()):
		hint = "Tutorial session ended. Return to the menu to replay."
		tutorial_exit_requested = true
	elif bool(lesson.get("complete", false)):
		tutorial_heading.text = "TUTORIAL COMPLETE"
		hint = "Win Crown of Suns by reaching 100 Imperial favor or defeating the Empire."
		tutorial_exit_requested = true
		_tutorial_mark_visible(tutorial_exit)
	elif active == 3:
		if not ECONOMY.diplomacy_allows(state, _me(), 2, "trade"):
			hint = "Open trade\nOpen Empire → Diplomacy. Enable Trade with Neighbor; both sides must permit it."
			modal_hint = "Enable Trade in the Neighbor row."
			modal_tab = 2
			modal_controls = [empire_ui.tutorial_trade_box]
			_tutorial_mark_visible(empire_button)
		elif not bool(lesson.get("neighbor_trade", false)):
			var freighter: Dictionary = _tutorial_owned_hull(state, "ship")
			hint = "Make a trade\nSelect a Freighter, choose Trade Route, then select the Neighbor's station."
			if freighter.is_empty():
				hint = "Make a trade\nFreighters transport resources and trade between empires. Build one at a shipyard, then allow it to trade."
				if not _tutorial_has_queued_hull(state, "ship"):
					_tutorial_mark_button(yard_commands.get("ship"), yards)
			else:
				_tutorial_ship_cue(freighter)
				if selected_units.has(int(freighter["id"])):
					_tutorial_mark_visible(command_buttons.get("trade_route"))
		elif not bool(lesson.get("patrol", false)):
			hint = "Defend your territory\nSelect a Fighter, choose Patrol or Move, and order it to a point in your territory. Ships engage enemies automatically; watch for attack and loss alerts."
			var fighter: Dictionary = _tutorial_owned_hull(state, "fighter")
			if fighter.is_empty():
				hint = "Defend your territory\nBuild a replacement Fighter at your Shipyard."
				if not _tutorial_has_queued_hull(state, "fighter"):
					_tutorial_mark_button(yard_commands.get("fighter"), yards)
			else:
				_tutorial_ship_cue(fighter)
				if selected_units.has(int(fighter["id"])):
					_tutorial_mark_visible(command_buttons.get("patrol"))
					_tutorial_mark_visible(command_buttons.get("move"))
				else:
					_tutorial_mark_visible(global_selection_strip.get_child(1))
		elif not bool(lesson.get("combat", false)):
			hint = "Combat\nSensors detect ships beyond vision without revealing the surrounding space. Select your Fighter to see its sensing radius. Attack the training pirate. If health runs low, move back into allied territory to repair."
			var fighter: Dictionary = _tutorial_owned_hull(state, "fighter")
			if fighter.is_empty():
				hint = "Combat\nBuild a replacement Fighter at your Shipyard."
				if not _tutorial_has_queued_hull(state, "fighter"):
					_tutorial_mark_button(yard_commands.get("fighter"), yards)
			elif float(fighter["hp"]) < ECONOMY.hull_max_hp(fighter) * 0.45:
				hint = "Repair your Fighter\nMove your damaged Fighter into allied territory. Wait for its health to recover before attacking again."
				_tutorial_ship_cue(fighter)
				_tutorial_goal_zone(state, 1, "Repair in allied territory")
				if selected_units.has(int(fighter["id"])):
					_tutorial_mark_visible(command_buttons.get("move"))
			elif not selected_units.has(int(fighter["id"])):
				_tutorial_ship_cue(fighter)
				_tutorial_mark_visible(global_selection_strip.get_child(1))
			else:
				_tutorial_mark_visible(command_buttons.get("attack"))
				var target_id: int = int(lesson.get("combat_target", -1))
				for craft in state["ships"]:
					if int(craft["id"]) == target_id:
						_tutorial_ship_cue(craft)
						tutorial_focus_target["caption"] = "Locate pirate"
						break
		else:
			hint = "The Imperial Core is opening."
	elif not bool(lesson.get("imperial_trade", false)):
		hint = "Imperial trade\nSet a Trade Route to the Imperial station. The return earns favor."
		tutorial_world_system = 3
		tutorial_world_kind = "frontier"
		_tutorial_goal_zone(state, 3, "Empire")
		tutorial_focus_target = {"system": 3, "caption": "Locate Empire"}
		_tutorial_mark_visible(empire_button)
		modal_hint = "The Trade column records favor earned from Imperial transactions."
		modal_tab = 0
		modal_controls = []
		if empire_ui.dialog_visible():
			modal_controls = conquest_ui.tutorial_trade_cells()
		var freighter: Dictionary = _tutorial_owned_hull(state, "ship")
		if freighter.is_empty():
			hint = "Imperial trade\nBuild a replacement Freighter at your Shipyard."
			tutorial_focus_target.clear()
			tutorial_goal_zones.clear()
			tutorial_world_kind = ""
			if not _tutorial_has_queued_hull(state, "ship"):
				_tutorial_mark_button(yard_commands.get("ship"), yards)
		else:
			_tutorial_ship_cue(freighter)
			if selected_units.has(int(freighter["id"])):
				_tutorial_mark_visible(command_buttons.get("trade_route"))
	elif not ECONOMY.has_research_facility(state, _me()):
		var lab_site := _find_laboratory_port()
		var station_shortcut: Control = global_selection_strip.get_child(0)
		if lab_site.x >= 0 and lab_site.y == 0:
			hint = "Expand a station\nLaboratories require a completed expansion."
			_tutorial_mark_button(station_upgrade_buttons["station_expansion"], station_shortcut)
		else:
			hint = "Build a Laboratory\nUse a free port at an expanded station."
			_tutorial_mark_station_module("laboratory", station_shortcut)
	elif ECONOMY.research_selection_pending(state, _me()):
		hint = "Choose a project\nOpen Empire → Research."
		_tutorial_mark_button(conquest_ui.research_button, empire_button)
	else:
		hint = "Start research\nSupply your Laboratory's station with Crystals."
	if _tutorial_present_hint(hint):
		empire_ui.tutorial_guide(modal_hint, modal_tab, modal_controls, visual_clock)

func _build_map_layers() -> void:
	space_backdrop = ColorRect.new()
	space_backdrop.set_script(BACKDROP)
	space_backdrop.name = "SpaceBackdrop"
	add_child(space_backdrop)
	space_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_territory_layer()
	map_canvas = Control.new()
	add_child(map_canvas)
	map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# The scene is full-bleed; only HUD controls have a safe-area inset.
	map_canvas.clip_contents = true
	map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	map_canvas.gui_input.connect(_map_input)
	map_canvas.draw.connect(_draw_map)
	nebula_view.show_behind_parent = true
	map_canvas.add_child(nebula_view)
	fog_overlay = Control.new()
	map_canvas.add_child(fog_overlay)
	fog_overlay.z_index = 2
	fog_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	fog_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	fog_overlay.draw.connect(_draw_fog)
	nebula_view.enable_foreground(fog_overlay.z_index)
	queued_order_overlay = Control.new()
	map_canvas.add_child(queued_order_overlay)
	queued_order_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	queued_order_overlay.z_index = 3
	queued_order_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	queued_order_overlay.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	queued_order_overlay.draw.connect(_draw_queued_order_overlay)
	logistics_view.configure(map_canvas)
	objectives_overlay = Control.new()
	map_canvas.add_child(objectives_overlay)
	objectives_overlay.z_index = 4
	objectives_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	objectives_overlay.draw.connect(_draw_objectives_overlay)


func _build_world_effect_batches() -> void:
	world_batches.build(map_canvas)
	structure_view.configure(map_canvas, world_batches, hull_art, command_card_ui, _screen_point, _station_radius, _job_icon, _draw_damage_bar, _shield_fraction, _ship_scale)
	planet_traffic.configure(map_canvas, celestial_view, hull_art, _screen_point, _station_radius, _job_icon)
	order_view.configure(queued_order_overlay, hull_art, celestial_view, camera, _ship_scale, _screen_point, _station_radius, _planet_radius, _salvage_radius, _fit, _me, _fog_visible)
	map_canvas.resized.connect(_map_resized)


func _build_match_notices() -> void:
	notice_ui.build(map_canvas, objectives_overlay, session, HEADER_HEIGHT, MATCH_CONQUEST_UI.OBJECTIVES_WIDTH, _me, _empire_color_index, _jump_notice_location)
	conquest_ui.build(self, session, map_canvas, objectives_overlay, HEADER_HEIGHT, _me, _empire_color_index, _empire_color, command_card_ui.icon, _population_texture, notice_ui)

func _build_match_header() -> void:
	header_panel = PanelContainer.new()
	header_panel.z_index = 4
	header_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(header_panel)
	var header_style := StyleBoxEmpty.new()
	header_style.set_content_margin_all(2.0)
	header_panel.add_theme_stylebox_override("panel", header_style)
	header_panel.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	header_panel.offset_left = 8
	header_panel.offset_right = -8
	header_panel.offset_top = 8
	header_panel.offset_bottom = 8 + HEADER_HEIGHT
	var row := HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 4)
	header_panel.add_child(row)
	var header_spacer := Control.new()
	header_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(header_spacer)
	var help := _button("", _open_codex, row)
	help.icon = _command_icon('<circle cx="16" cy="16" r="13"/><path d="M11 12Q11 6 17 7Q23 8 21 13Q20 15 17 17V20M17 25H17.1"/>', 24)
	help.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	help.expand_icon = true
	help.add_theme_constant_override("icon_max_width", 24)
	help.custom_minimum_size.x = 36
	help.tooltip_text = "Solarchy Codex"
	help.focus_mode = Control.FOCUS_NONE
	leave = _button("MENU", _open_menu, row)
	leave.add_theme_font_override("font", HUD.MENU_BUTTON_FONT)
	leave.add_theme_font_size_override("font_size", HUD.MENU_BUTTON_FONT_SIZE)
	leave.custom_minimum_size.y = 28
	help.custom_minimum_size.y = 28
	row.move_child(leave, 0)
	row.move_child(help, 1)
	row.move_child(row.get_child(row.get_child_count() - 1), 2)
	conquest_ui.build_research_header(row)
	resource_hud.build(row, _label, _population_row, _state, _me, _system_name)
	header_panel.minimum_size_changed.connect(_layout_match_header)
	_layout_match_header()

func _layout_match_header() -> void:
	if not is_inside_tree() or not is_instance_valid(header_panel) or not is_instance_valid(map_canvas):
		return
	# Reserve the right column only when all header tiles fit at their minimum widths.
	var reserved: float = 0.0 if _state().get("eliminated", []).has(_me()) else MATCH_CONQUEST_UI.OBJECTIVES_WIDTH + 4.0
	var alongside: bool = header_panel.get_combined_minimum_size().x <= maxf(0.0, size.x - 16.0 - reserved)
	header_panel.offset_right = -8.0 - (reserved if alongside else 0.0)
	conquest_ui.header_height = 0.0 if alongside else HEADER_HEIGHT
	conquest_ui.world_bottom = map_canvas.size.y - (console_panel.size.y + 8.0 if is_instance_valid(console_panel) else 0.0)
	conquest_ui.layout()
	objectives_overlay.queue_redraw()
	_layout_tutorial_panel()


func _build_match_dialogs() -> void:
	codex = CODEX.new()
	codex.hide()
	codex.add_to_group("menu_feedback")
	add_child(codex)
	var menu_theme := HUD.create(true)
	match_menu = _setup_menu_dialog(AcceptDialog.new(), menu_theme)
	match_menu.ok_button_text = "Resume Game"
	match_menu.confirmed.connect(_resume_from_menu)
	match_menu.canceled.connect(_resume_from_menu)
	HUD.action(match_menu.get_ok_button())
	var menu_actions := VBoxContainer.new()
	menu_actions.custom_minimum_size.x = 260
	menu_actions.add_theme_constant_override("separation", 8)
	match_menu.add_child(menu_actions)
	HUD.menu_panel(menu_actions)
	match_menu_heading = _label("Game menu", 20)
	match_menu_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	menu_actions.add_child(match_menu_heading)
	if bool(session.get("is_solo")) or multiplayer.is_server():
		menu_save = _menu_button(menu_actions, "Save game", &"save")
	if bool(session.get("is_solo")):
		menu_load = _menu_button(menu_actions, "Load game", &"load")
	if is_instance_valid(menu_save):
		save_browser = preload("res://scripts/save_browser.gd").new()
		save_browser.theme = menu_theme
		save_browser.add_to_group("menu_feedback")
		add_child(save_browser)
		save_browser.connect("back_requested", _return_to_game_menu)
	_menu_button(menu_actions, "Options", &"options")
	var results := _menu_button(menu_actions, "Match results", &"results")
	results.hide()
	match_result_available = results
	menu_actions.add_child(HSeparator.new())
	menu_exit = _menu_button(menu_actions, "Return to main menu", &"leave")
	HUD.action(menu_exit, Color("#e9a276"))
	match_options = _setup_menu_dialog(AcceptDialog.new(), menu_theme)
	match_options.ok_button_text = "Back"
	match_options.confirmed.connect(_return_to_game_menu)
	match_options.canceled.connect(_return_to_game_menu)
	HUD.action(match_options.get_ok_button())
	match_settings.build_menu(match_options)
	leave_confirmation = _setup_menu_dialog(ConfirmationDialog.new(), menu_theme) as ConfirmationDialog
	leave_confirmation.cancel_button_text = "Back"
	HUD.warning_dialog(leave_confirmation)
	HUD.action(leave_confirmation.get_cancel_button())
	leave_confirmation.canceled.connect(_return_to_game_menu)
	leave_confirmation.confirmed.connect(_leave)
	match_result_dialog = AcceptDialog.new()
	match_result_dialog.borderless = true
	match_result_dialog.theme = menu_theme
	match_result_dialog.unresizable = true
	match_result_dialog.transient = true
	match_result_dialog.exclusive = false
	match_result_dialog.popup_window = true
	match_result_dialog.ok_button_text = "Review map"
	add_child(match_result_dialog)
	match_result_dialog.close_requested.connect(match_result_dialog.hide)
	if int(session.get("campaign_preview_chapter")) > 0:
		result_retry_checkpoint = match_result_dialog.add_button("Retry checkpoint", true, "retry_checkpoint")
		result_retry_checkpoint.hide()
		result_next_mission = match_result_dialog.add_button("Next mission", true, "next_mission")
		result_next_mission.hide()
	match_result_dialog.add_button("Campaign" if int(session.get("campaign_preview_chapter")) > 0 else "Leave match", false, "leave")
	result_statistics = ScrollContainer.new()
	result_statistics.hide()
	match_result_dialog.add_child(result_statistics)
	result_content = VBoxContainer.new()
	result_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	result_statistics.add_child(result_content)
	match_result_dialog.custom_action.connect(func(action: StringName) -> void:
		if action == &"leave":
			match_result_dialog.hide()
			_leave()
			return
		var error: String
		match action:
			&"retry_checkpoint":
				error = session.retry_campaign_checkpoint()
			&"next_mission":
				error = session.open_next_campaign_briefing()
			_:
				return
		if error.is_empty():
			match_result_dialog.hide()
		else:
			result_action_error.text = error
			result_action_error.show())

func _setup_menu_dialog(dialog: AcceptDialog, menu_theme: Theme) -> AcceptDialog:
	dialog.hide()
	dialog.borderless = true
	dialog.theme = menu_theme
	dialog.transient = true
	dialog.popup_window = true
	dialog.unresizable = true
	dialog.add_to_group("menu_feedback")
	add_child(dialog)
	return dialog

func _menu_button(parent: Container, caption: String, action: StringName) -> Button:
	var button: Button = _button(caption, _menu_action.bind(action), parent)
	HUD.action(button)
	return button


func _build_command_deck() -> void:
	# One reserved, bottom-anchored command deck. The camera uses the map
	# rectangle above it regardless of selection or visible inspector content.
	console_panel = PanelContainer.new()
	console_panel.z_index = 4
	console_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(console_panel)
	console_panel.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_WIDE)
	console_panel.offset_left = 8
	console_panel.offset_right = -8
	console_panel.offset_bottom = -8
	console_panel.theme = HUD.compact()
	console_panel.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	console_profile = Control.new()
	console_profile.mouse_filter = Control.MOUSE_FILTER_IGNORE
	console_profile.z_index = -1
	console_panel.add_child(console_profile)
	console_profile.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	console_profile.draw.connect(_draw_console_profile)
	console_profile.resized.connect(console_profile.queue_redraw)
	var deck := HBoxContainer.new()
	deck.mouse_filter = Control.MOUSE_FILTER_IGNORE
	deck.add_theme_constant_override("separation", 4)
	console_panel.add_child(deck)
	minimap = Control.new()
	minimap.mouse_filter = Control.MOUSE_FILTER_STOP
	minimap.focus_mode = Control.FOCUS_NONE
	minimap.tooltip_text = "Left click or drag: camera · Right click: command · Shift: queue"
	minimap.clip_contents = true
	minimap.size_flags_horizontal = Control.SIZE_FILL
	minimap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	deck.add_child(minimap)
	minimap_view.configure(minimap, session, territory_view, fog_state, ship_motion, _state, _map_size, _projection_size, _world_point, _me, _ship_poses, _fog_visible, _ship_visible, _empire_color)
	minimap.draw.connect(_draw_minimap)
	minimap.gui_input.connect(_minimap_input)
	minimap.resized.connect(minimap.queue_redraw)
	# Attached above the map without taking any space from the deck.
	match_timer_panel = PanelContainer.new()
	match_timer_panel.theme = HUD.compact()
	match_timer_panel.add_theme_stylebox_override("panel", HUD.surface(HUD.CONSOLE_BACKGROUND, Color("#284661"), 2, 2))
	match_timer_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match_timer_panel.z_index = 4
	add_child(match_timer_panel)
	match_timer_label = _label("00:00", 11)
	match_timer_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	match_timer_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	match_timer_label.add_theme_color_override("font_color", HUD.MUTED)
	match_timer_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	match_timer_panel.add_child(match_timer_label)
	minimap.item_rect_changed.connect(_layout_match_timer)
	match_timer_panel.resized.connect(_layout_match_timer)
	notice_ui.attach_minimap(minimap, match_timer_panel)
	_layout_match_timer()
	# A persistent vertical lens strip belongs immediately beside the minimap.
	lens_column = VBoxContainer.new()
	lens_column.custom_minimum_size.x = LENS_STRIP_WIDTH
	lens_column.size_flags_horizontal = Control.SIZE_FILL
	lens_column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lens_column.add_theme_constant_override("separation", 3)
	deck.add_child(lens_column)
	lens_column.draw.connect(func() -> void:
		lens_column.draw_rect(Rect2(Vector2.ZERO, lens_column.size), HUD.CONSOLE_BACKGROUND))
	lens_column.resized.connect(lens_column.queue_redraw)
	logistics_view.build(lens_column, LENS_STRIP_WIDTH, _button, _command_icon)
	territory_view.build_lens(lens_column, LENS_STRIP_WIDTH, _button, _command_icon, map_canvas.queue_redraw, minimap.queue_redraw)
	weapon_arc_button = _button("", _toggle_weapon_arcs, lens_column)
	weapon_arc_button.icon = _command_icon('<path d="M16 27L5 8A22 22 0 0 1 27 8Z"/><path d="M16 27V5" stroke-opacity=".65"/>')
	weapon_arc_button.custom_minimum_size = Vector2.ONE * LENS_STRIP_WIDTH
	weapon_arc_button.focus_mode = Control.FOCUS_NONE
	weapon_arc_button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	weapon_arc_button.expand_icon = true
	weapon_arc_button.add_theme_constant_override("icon_max_width", 24)
	weapon_arc_button.tooltip_text = "Weapon arcs · off"
	# The center and contextual command panel remain independent of selection.
	console_columns = deck
	console_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	empty_selection = _label("Select a system, ship or asteroid field", 14)
	empty_selection.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	empty_selection.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	empty_selection.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	empty_selection.add_theme_color_override("font_color", HUD.MUTED)
	console_center = VBoxContainer.new()
	console_center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	console_center.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	console_center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	console_columns.add_child(console_center)
	console_center_spacer = Control.new()
	console_center_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	console_center.add_child(console_center_spacer)
	_build_control_group_strip()
	_build_global_selection_strip()
	console_center.add_child(empty_selection)
	selection_inspector.build_preview(deck)
	selection_inspector.preview_display.gui_input.connect(_on_unit_camera_input)
	selection_inspector.preview_slot.item_rect_changed.connect(_layout_control_group_strip)
	var preview_canvas: Control = selection_inspector.preview_canvas
	preview_batches.selection_rings_enabled = false
	preview_batches.build(preview_canvas)
	preview_structures.configure(preview_canvas, preview_batches, hull_art, command_card_ui, _screen_point, _station_radius, _job_icon, _draw_damage_bar, _shield_fraction, _ship_scale)
	preview_traffic.configure(preview_canvas, preview_celestial, hull_art, _screen_point, _station_radius, _job_icon)
	preview_canvas.draw.connect(_draw_unit_camera)
	selection_inspector.preview_fog.draw.connect(_draw_unit_camera_fog)
	# Keep the right wing's footprint in the normal deck; its actual panel
	# may extend upward for Trade without resizing the minimap or camera.
	inspector_slot = Control.new()
	inspector_slot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	inspector_slot.size_flags_horizontal = Control.SIZE_FILL
	inspector_slot.size_flags_vertical = Control.SIZE_EXPAND_FILL
	console_columns.add_child(inspector_slot)
	inspector_panel = PanelContainer.new()
	inspector_slot.add_child(inspector_panel)
	inspector_panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	command_card_ui.setup_info(self, inspector_panel, inspector_slot)
	inspector_slot.resized.connect(_layout_right_panel)
	inspector_slot.item_rect_changed.connect(_layout_control_group_strip)
	# Both wings use the same fixed width; only the center expands.
	inspector_panel.size_flags_horizontal = Control.SIZE_FILL
	inspector_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_panel.add_theme_stylebox_override("panel", HUD.surface(HUD.CONSOLE_BACKGROUND, Color("#28466100"), 3, 3))
	developer_tools.build_perf(self, lens_column, _button, _label, _command_icon, LENS_STRIP_WIDTH)


func _build_right_body() -> void:
	# Tabs and fleet commands each own a bounded scroll viewport. A
	# ScrollContainer around a TabContainer collapses its page to zero height.
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inspector_panel.add_child(body)
	console_right_body = body


func _build_selection_overview() -> VBoxContainer:
	selection_inspector.configure(hull_art, _health_color, _shield_fraction)
	overview_panel = PanelContainer.new()
	console_center.add_child(overview_panel)
	overview_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview_panel.add_theme_stylebox_override("panel", HUD.surface(HUD.CONSOLE_BACKGROUND, Color("#28466100"), 3, 3))
	var selection_content := VBoxContainer.new()
	overview_panel.add_child(selection_content)
	var selection_row := HBoxContainer.new()
	selection_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	selection_row.add_theme_constant_override("separation", 8)
	selection_content.add_child(selection_row)
	selection_inspector.build_portrait(selection_row, _label, _focus_selection)
	var overview_scroll := ScrollContainer.new()
	overview_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overview_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	selection_row.add_child(overview_scroll)
	var overview := VBoxContainer.new()
	overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	overview.add_theme_constant_override("separation", 3)
	overview_scroll.add_child(overview)
	planet_overview = VBoxContainer.new()
	planet_overview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	planet_overview.add_theme_constant_override("separation", 3)
	overview.add_child(planet_overview)
	_build_body_overview(overview)
	_build_yard_overview(overview)
	building_group_panel = VBoxContainer.new()
	overview.add_child(building_group_panel)
	building_group_title = _label("", 16)
	building_group_panel.add_child(building_group_title)
	building_group_grid = GridContainer.new()
	building_group_grid.columns = 6
	building_group_grid.add_theme_constant_override("h_separation", 3)
	building_group_grid.add_theme_constant_override("v_separation", 3)
	building_group_panel.add_child(building_group_grid)
	building_group_panel.hide()
	ship_overview = VBoxContainer.new()
	ship_overview.add_theme_constant_override("separation", 4)
	overview.add_child(ship_overview)
	ship_title = _label("", 16)
	var ship_header := HBoxContainer.new()
	ship_overview.add_child(ship_header)
	ship_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_header.add_child(ship_title)
	ship_owner_label = _label("", 11)
	ship_owner_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ship_owner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	ship_owner_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	ship_owner_label.clip_text = true
	ship_owner_label.custom_minimum_size.x = 72
	ship_header.add_child(ship_owner_label)
	selection_inspector.build_tiles(ship_overview)
	ship_task = _label("", 13)
	ship_task.add_theme_color_override("font_color", HUD.ACCENT)
	ship_overview.add_child(ship_task)
	ship_task.hide()
	ship_detail = HUD.currency_label(13)
	ship_overview.add_child(ship_detail)
	colony_morph_progress = ProgressBar.new()
	colony_morph_progress.custom_minimum_size = Vector2(100, 10)
	colony_morph_progress.step = 0.0
	colony_morph_progress.show_percentage = true
	colony_morph_progress.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ship_overview.add_child(colony_morph_progress)
	colony_morph_progress.hide()
	var crew_row := _population_row(ship_overview)
	ship_population = _label("", 13)
	ship_population.mouse_filter = Control.MOUSE_FILTER_PASS
	ship_population.tooltip_text = "Crew"
	ship_population.autowrap_mode = TextServer.AUTOWRAP_OFF
	ship_population.add_theme_color_override("font_color", Color("#b9d9ed"))
	crew_row.add_child(ship_population)
	crew_row.hide()
	selection_inspector.build_weapons(overview, _label)
	return selection_content


func _build_fleet_and_yard_cards(body: VBoxContainer, selection_content: VBoxContainer) -> void:
	fleet_scroll = ScrollContainer.new()
	fleet_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	fleet_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(fleet_scroll)
	fleet_overview = VBoxContainer.new()
	fleet_overview.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fleet_overview.add_theme_constant_override("separation", 3)
	fleet_scroll.add_child(fleet_overview)
	fleet_title = _label("", 16)
	ship_overview.add_child(fleet_title)
	fleet_detail = _label("", 14)
	ship_overview.add_child(fleet_detail)
	_build_command_card(fleet_overview)
	_build_depot_controls(fleet_overview)
	_build_yard_command_card(body)
	fleet_cargo_footer = HBoxContainer.new()
	selection_content.add_child(fleet_cargo_footer)
	var cargo_title: Label = _label("CARGO", 11)
	cargo_title.add_theme_color_override("font_color", HUD.MUTED)
	cargo_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	fleet_cargo_footer.add_child(cargo_title)
	var cargo_scroll := ScrollContainer.new()
	cargo_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	cargo_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	cargo_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	fleet_cargo_footer.add_child(cargo_scroll)
	fleet_cargo = HBoxContainer.new()
	fleet_cargo.add_theme_constant_override("separation", 7)
	cargo_scroll.add_child(fleet_cargo)
	_build_fleet_cargo_row()
	fleet_cargo_footer.hide()
	_build_field_command_card(fleet_overview)


func _build_depot_controls(parent: VBoxContainer) -> void:
	depot_controls = VBoxContainer.new()
	parent.add_child(depot_controls)
	depot_controls.add_child(_label("Automatic logistics", 13))
	for resource in ECONOMY.RESOURCES:
		depot_controls.add_child(_label(HUD.resource_name(resource), 11))
		var rows: Dictionary = {}
		for key in ["receive", "dispatch"]:
			var row := HBoxContainer.new()
			depot_controls.add_child(row)
			var check := CheckBox.new()
			check.text = "Receive up to" if key == "receive" else "Dispatch above"
			check.add_theme_font_size_override("font_size", 10)
			_compact_trade_check(check)
			check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			row.add_child(check)
			var percent := SpinBox.new()
			percent.min_value = 0.0
			percent.max_value = 100.0
			percent.step = 1.0
			percent.suffix = "%"
			row.add_child(percent)
			rows[key] = {"check": check, "percent": percent}
			check.toggled.connect(_depot_policy_changed.bind(resource, key))
			percent.value_changed.connect(_depot_policy_changed.bind(resource, key))
		depot_policy_rows[resource] = rows
	depot_controls.hide()

func _refresh_depot_controls(ship: Dictionary, phase: String) -> void:
	var available: bool = selected_units.size() == 1 and ship.get("kind", "") == "resource_depot" and int(ship.get("owner", 0)) == _me() and ECONOMY.static_complete(ship) and phase == "match"
	depot_controls.visible = available
	var id: int = int(ship.get("id", -1)) if available else -1
	var changed: bool = depot_policy_id != id
	depot_policy_id = id
	if not available:
		return
	for resource in ECONOMY.RESOURCES:
		var policy: Dictionary = ECONOMY.depot_policy(ship, resource)
		for key in ["receive", "dispatch"]:
			var controls: Dictionary = depot_policy_rows[resource][key]
			var percent: SpinBox = controls["percent"]
			controls["check"].set_pressed_no_signal(bool(policy[key]))
			if changed or not percent.get_line_edit().has_focus():
				percent.set_value_no_signal(float(policy["ceiling" if key == "receive" else "floor"]))

func _depot_policy_changed(_value: Variant, resource: String, key: String) -> void:
	if depot_policy_id < 0 or not depot_controls.visible:
		return
	var rows: Dictionary = depot_policy_rows[resource]
	var floor_control: SpinBox = rows["dispatch"]["percent"]
	var ceiling_control: SpinBox = rows["receive"]["percent"]
	if floor_control.value > ceiling_control.value:
		if key == "receive":
			floor_control.set_value_no_signal(ceiling_control.value)
		else:
			ceiling_control.set_value_no_signal(floor_control.value)
	session.call("request_depot_policy", depot_policy_id, resource, floor_control.value, ceiling_control.value, rows["receive"]["check"].button_pressed, rows["dispatch"]["check"].button_pressed)

func _build_station_overview() -> void:
	var system_header := HBoxContainer.new()
	planet_overview.add_child(system_header)
	info = _label("", 14)
	info.clip_text = true
	info.autowrap_mode = TextServer.AUTOWRAP_OFF
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	system_header.add_child(info)
	system_owner_label = _label("", 11)
	system_owner_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	system_owner_label.clip_text = true
	system_owner_label.custom_minimum_size.x = 72
	system_owner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	system_header.add_child(system_owner_label)
	station_columns = HBoxContainer.new()
	station_columns.add_theme_constant_override("separation", 8)
	station_columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	planet_overview.add_child(station_columns)
	_build_neutral_system_details()
	attachment_status = HUD.currency_label(12)
	station_columns.add_child(attachment_status)
	attachment_status.hide()
	population_label = _label("", 13)
	population_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	population_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	population_label.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	station_details = VBoxContainer.new()
	station_details.add_theme_constant_override("separation", 3)
	station_details.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	station_columns.add_child(station_details)
	var population_row: HBoxContainer = _population_row(station_details)
	population_row.add_child(population_label)
	population_delta_label = _label("", 11)
	population_delta_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	population_row.add_child(population_delta_label)
	production_summary = HUD.section(station_details, "Resources", true)
	production_summary.get_child(0).hide()
	production_summary.add_theme_constant_override("separation", 1)
	_build_production_summary()
	raw_antimatter_label = _label("", 12)
	raw_antimatter_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	raw_antimatter_label.add_theme_color_override("font_color", HUD.COLORS[ECONOMY.ANTIMATTER])
	production_summary.add_child(raw_antimatter_label)
	raw_antimatter_label.hide()
	station_queue_panel = VBoxContainer.new()
	station_queue_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	station_queue_panel.custom_minimum_size.x = 65
	station_columns.add_child(station_queue_panel)
	station_queue_heading = _label("Queue (0)", 11)
	station_queue_heading.add_theme_color_override("font_color", HUD.MUTED)
	station_queue_heading.autowrap_mode = TextServer.AUTOWRAP_OFF
	station_queue_panel.add_child(station_queue_heading)
	station_queue = queue_view.build(station_queue_panel)
	station_queue.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	station_queue.alignment = FlowContainer.ALIGNMENT_BEGIN
	station_queue_panel.hide()


func _build_station_interaction(body: VBoxContainer) -> void:
	interaction_scroll = ScrollContainer.new()
	interaction_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	interaction_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(interaction_scroll)
	interaction_panel = VBoxContainer.new()
	interaction_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	interaction_panel.add_theme_constant_override("separation", 8)
	interaction_scroll.add_child(interaction_panel)
	var neutral_grid: GridContainer = command_card_ui.create_grid(interaction_panel)
	send_colony_button = _station_button(neutral_grid, "Colonize", "transform", _send_colony)
	send_colony_button.gui_input.connect(_colonize_autocast_input)
	command_card_ui.set_hint(send_colony_button, "Send the nearest available Colony to this sector. Right-click to send a Colony as soon as one is available.")
	hotkeys.register(send_colony_button, "colonize")
	command_card_ui.fill_grid(neutral_grid)
	foreign_trade_grid = command_card_ui.create_grid(body)
	_station_button(foreign_trade_grid, "Trade", "trade", _open_trade)
	command_card_ui.fill_grid(foreign_trade_grid)
	foreign_trade_grid.hide()
	star_command_grid = command_card_ui.create_grid(body)
	star_station_button = _station_button(star_command_grid, "Select\nStation", "station", _select_yard_station)
	star_dyson_button = _station_button(star_command_grid, "Dyson\nSphere", "dyson_sphere", _operation.bind("dyson_sphere", ""))
	hotkeys.register(star_dyson_button, "station_dyson")
	star_command_grid.hide()
	_build_station_command_card(body)


func _build_trade_controls() -> void:
	for grid in command_grids.values():
		for card in grid.get_children():
			card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN


func _connect_match_ui_layout() -> void:
	resized.connect(_layout_console)
	console_panel.resized.connect(_map_resized, CONNECT_DEFERRED)
	inspector_panel.resized.connect(_layout_command_grids)
	inspector_slot.resized.connect(_layout_command_grids)
	inspector_panel.resized.connect(console_profile.queue_redraw)
	console_center.resized.connect(console_profile.queue_redraw)
	console_center.resized.connect(_layout_command_grids)
	lens_column.resized.connect(console_profile.queue_redraw)
	console_columns.resized.connect(console_profile.queue_redraw)
	_layout_console()


func _layout_match_timer() -> void:
	if not is_instance_valid(match_timer_panel) or not is_instance_valid(minimap):
		return
	match_timer_panel.size = Vector2(maxf(64.0, match_timer_panel.get_combined_minimum_size().x), match_timer_panel.get_combined_minimum_size().y)
	match_timer_panel.global_position = minimap.global_position - Vector2(0.0, match_timer_panel.size.y)

func _layout_console() -> void:
	if not is_instance_valid(console_panel) or not is_instance_valid(station_commands):
		return
	# Keep a stable, useful map at both normal and small window sizes.
	var height: float = roundf(0.9 * minf(clampf(size.y * 0.36, 220.0, 320.0), maxf(135.0, size.y - HEADER_HEIGHT - 180.0)))
	console_panel.offset_top = -8.0 - height
	# The scene still draws behind the stepped HUD. Only the camera's
	# projection reserves the bottom deck; world layers stay full-screen.
	# Symmetric wings occupy at most 48% of the deck together at the
	# usual window sizes. The center receives all remaining width.
	var wing_width: float = clampf(floorf((size.x - 28.0 - LENS_STRIP_WIDTH) * 0.24), 180.0, 320.0)
	minimap.custom_minimum_size.x = wing_width
	inspector_slot.custom_minimum_size.x = wing_width
	inspector_panel.custom_minimum_size.x = wing_width
	if is_instance_valid(control_group_strip):
		_layout_control_group_strip()
	# SC2-style raised wings: minimap and commands use the full deck height;
	# selection details begin 20% lower, leaving more map visible centrally.
	console_center_spacer.custom_minimum_size.y = roundf(height * 0.20)
	selection_inspector.layout_preview(clampf(floorf(size.x * 0.13), 96.0, 184.0), console_center_spacer.custom_minimum_size.y)
	console_profile.queue_redraw()
	# Do not force the center wider than its allotted column.
	overview_panel.custom_minimum_size.x = 0.0
	_layout_right_panel()
	_layout_command_grids()

func _layout_right_panel() -> void:
	if not is_instance_valid(inspector_slot) or not is_instance_valid(inspector_panel):
		return
	var extra: float = 0.0
	if station_card == "trade" and station_selected_index >= 0 and is_instance_valid(station_commands) and station_commands.visible and command_grids.has("Trade") and is_instance_valid(station_trade_back):
		var page: GridContainer = command_grids["Trade"]
		var padding: float = inspector_panel.get_theme_stylebox("panel").get_minimum_size().y
		var required: float = page.get_combined_minimum_size().y + station_trade_back.get_combined_minimum_size().y + float(station_trade.get_theme_constant("separation")) + padding + 4.0
		var top_limit: float = header_panel.global_position.y + header_panel.size.y + 4.0
		var available: float = maxf(0.0, inspector_slot.global_position.y - top_limit)
		# Three resources usually fit in the standard wing. Extend only to
		# cover a small shortfall; the scroll viewport handles smaller windows.
		extra = ceilf(clampf(required - inspector_slot.size.y, 0.0, minf(TRADE_MAX_EXTRA_HEIGHT, available)))
	inspector_panel.offset_top = -extra
	console_profile.queue_redraw()

func _draw_console_profile() -> void:
	# The three physical panel silhouettes are drawn independently. The
	# center starts lower; the left minimap and right commands extend into
	# the map instead of sharing a rectangular full-width background.
	if not is_instance_valid(console_center) or not is_instance_valid(inspector_panel):
		return
	var bounds: Rect2 = Rect2(Vector2.ZERO, console_profile.size)
	var center_left: float = console_center.global_position.x - console_profile.global_position.x
	var right_left: float = inspector_panel.global_position.x - console_profile.global_position.x
	var center_top: float = console_center_spacer.global_position.y + console_center_spacer.size.y - console_profile.global_position.y
	var fill: Color = HUD.CONSOLE_BACKGROUND
	var edge := Color("#345570")
	var left_width: float = lens_column.global_position.x + lens_column.size.x - console_profile.global_position.x
	var left_rect := Rect2(Vector2.ZERO, Vector2(left_width, bounds.size.y))
	var center_rect := Rect2(Vector2(center_left, center_top), Vector2(console_center.size.x, maxf(0.0, bounds.size.y - center_top)))
	var right_top: float = inspector_panel.global_position.y - console_profile.global_position.y
	var right_rect := Rect2(Vector2(right_left, right_top), Vector2(maxf(0.0, bounds.size.x - right_left), maxf(0.0, bounds.size.y - right_top)))
	var rects: Array[Rect2] = [left_rect, center_rect, right_rect]
	for rect in rects:
		if rect.has_area():
			console_profile.draw_rect(rect, fill)
			console_profile.draw_rect(rect.grow(-0.5), Color(edge, 0.35), false, 1.0)

func _layout_command_grids() -> void:
	var width: float = inspector_panel.size.x - 34.0
	var padding: Vector2 = inspector_panel.get_theme_stylebox("panel").get_minimum_size()
	var slot_width: float = maxf(36.0, floorf((inspector_panel.custom_minimum_size.x - padding.x - 9.0) / 4.0))
	var slot_height: float = floorf((inspector_slot.size.y - padding.y - 9.0) / 4.0) if inspector_slot.size.y > 0.0 else 52.0
	var slot_size := Vector2(slot_width, maxf(32.0, slot_height))
	for grid in [command_card, field_command_grid, yard_command_grid, station_primary_grid, constructor_build_grid, star_command_grid, attachment_command_grid]:
		if not is_instance_valid(grid):
			continue
		for slot in grid.get_children():
			slot.custom_minimum_size = slot_size
			var face: Control = slot
			if not slot is Button and slot.get_child_count() > 0 and slot.get_child(0) is Button:
				face = slot.get_child(0)
			if not face is Button or not face.has_meta("caption"):
				continue
			_fit_command_caption(face.get_meta("caption"), slot_width)
	if is_instance_valid(station_trade_back):
		station_trade_back.custom_minimum_size = Vector2(slot_width, 36.0)
	selection_inspector.layout(console_center, building_group_grid)
	for title in command_grids:
		var grid: GridContainer = command_grids[title]
		var cell_width: float = 160.0 if title == "Trade" else 222.0
		grid.columns = clampi(floori(width / cell_width), 1, 3)
	_layout_right_panel()

func _minimap_input(event: InputEvent) -> void:
	if direct_control_id >= 0:
		minimap.accept_event()
		return
	if _match_menu_open() or (is_instance_valid(codex) and codex.visible):
		return
	minimap_view.handle_input(event, pending_command, _minimap_order, _minimap_pan_to)

func _minimap_pan_to(world: Vector2) -> void:
	camera.following = false
	_center_world(world)
	_position_territory()
	map_canvas.queue_redraw()
	minimap.queue_redraw()

func _minimap_order(mouse: InputEventMouseButton) -> void:
	var state: Dictionary = _state()
	var hint: Dictionary = minimap_view.order_hint(mouse, state, pending_command)
	if hint.is_empty():
		return
	var point: Vector2 = _screen_point(hint["world"])
	var mode: String = pending_command
	if mode == "trade_route" and mouse.button_index == MOUSE_BUTTON_RIGHT:
		pending_command = ""
		_refresh_command_mode()
	elif mode in ["repair", "unload", "load", "collect", "guard", "scan", "transform", "trade_route"]:
		_execute_pending_command(point, mouse.shift_pressed, hint)
	elif mode == "rally" or (mode.is_empty() and selected_yard >= 0):
		_set_rally_at(point, hint, mouse.alt_pressed)
		pending_command = ""
		_refresh_command_mode()
	else:
		_command_at(point, mouse.alt_pressed, mode == "patrol", mode not in ["attack", "patrol"], mode == "attack", mouse.shift_pressed, mode.is_empty(), hint)
		if not mouse.shift_pressed:
			pending_command = ""
			_refresh_command_mode()

func _draw_minimap() -> void:
	var zones: Array = tutorial_goal_zones
	var state: Dictionary = _state()
	var mission: Dictionary = state.get("campaign_mission", {})
	if state.get("map", {}).has("campaign_narrows") and mission.get("status") == "running":
		zones = _narrows_objective_markers(state, mission)
		if zones.size() > 1:
			zones[0].erase("label")
	elif mission.get("status") == "running":
		var route: Dictionary = state.get("map", {}).get("campaign_route", {})
		if route.has("beacon"):
			var marker: Dictionary = _escort_search_marker(state, route, mission["flags"])
			if not marker.is_empty():
				zones = [marker]
	minimap_view.draw(selected, selected_units, selected_field, selected_rock, building_selection_kind == "station", zones, visual_clock, alert_tracker.alerts)

func _population_texture(pixels: int = 24) -> Texture2D:
	if not population_icons.has(pixels):
		var image := Image.new()
		image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="%d" height="%d" viewBox="0 0 24 24" fill="#b9d9ed"><circle cx="12" cy="6" r="4"/><path d="M4 22v-4a8 8 0 0 1 16 0v4z"/></svg>' % [pixels, pixels])
		population_icons[pixels] = ImageTexture.create_from_image(image)
	return population_icons[pixels]

func _population_row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 4)
	parent.add_child(row)
	var icon := TextureRect.new()
	HUD.fixed_icon(icon, _population_texture(14), 14)
	icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(icon)
	return row

func _set_cost_tooltip(button: Button, description: String, cost: Dictionary = {}, crew: float = 0.0, available: Dictionary = {}, kind: String = "") -> void:
	var cost_button: CostButton = button as CostButton
	cost_button.set_recipe(cost, crew, _population_texture() if crew > 0.0 else null, available, kind)
	var shortcut: String = str(button.get_meta("hotkey", ""))
	command_card_ui.set_hint(button, description if shortcut.is_empty() else (description + "\n[" + shortcut + "]" if not description.is_empty() else "[" + shortcut + "]"))

func _available_cost_resources(p: Dictionary, yard: int = -1) -> Dictionary:
	var available: Dictionary = ECONOMY.empire_station_stock(_state(), int(p["owner"]))
	available["GC"] = ECONOMY.credit_balance(_state(), _me())
	available["Population"] = ECONOMY.available_crew_population(p, yard, "", _state())
	return available

# A surveyed, unclaimed system has potential yields but no operating station.
func _build_neutral_system_details() -> void:
	neutral_system_details = VBoxContainer.new()
	neutral_system_details.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	neutral_system_details.add_theme_constant_override("separation", 2)
	station_columns.add_child(neutral_system_details)
	for key in ["Planets"] + ECONOMY.RESOURCES:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 4)
		neutral_system_details.add_child(row)
		if ECONOMY.RESOURCES.has(key):
			var icon := TextureRect.new()
			HUD.fixed_icon(icon, HUD.resource_icon(key, 16), 16)
			row.add_child(icon)
		var caption := _label(HUD.resource_name(key) if ECONOMY.RESOURCES.has(key) else key, 12)
		caption.autowrap_mode = TextServer.AUTOWRAP_OFF
		caption.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(caption)
		var value := _label("", 12)
		value.autowrap_mode = TextServer.AUTOWRAP_OFF
		value.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		value.custom_minimum_size.x = 48
		row.add_child(value)
		neutral_system_values[key] = value
	neutral_system_details.hide()

func _refresh_neutral_system_details(p: Dictionary) -> void:
	neutral_system_values["Planets"].text = str(int(p.get("planet_count", 0)))
	for resource in ECONOMY.RESOURCES:
		var value: Label = neutral_system_values[resource]
		_set_production_bonus(value, p, resource, true)

func _build_production_summary() -> void:
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 2)
	production_summary.add_child(header)
	var blank := Control.new()
	blank.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(blank)
	for column in [["Lv", 18], ["/s", 44]]:
		var title_label := _label(str(column[0]), 10)
		title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		title_label.custom_minimum_size.x = float(column[1])
		title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		title_label.add_theme_color_override("font_color", HUD.MUTED)
		header.add_child(title_label)
	for resource in ECONOMY.RESOURCES:
		var row := HBoxContainer.new()
		production_summary.add_child(row)
		row.add_theme_constant_override("separation", 2)
		var icon := TextureRect.new()
		HUD.fixed_icon(icon, HUD.resource_icon(resource, 16), 16)
		row.add_child(icon)
		var name_label := _label(HUD.resource_name(resource), 12)
		name_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(name_label)
		var stock := _label("", 11)
		stock.autowrap_mode = TextServer.AUTOWRAP_OFF
		stock.custom_minimum_size.x = 48
		stock.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(stock)
		stock.hide()
		var level := _label("", 11)
		level.autowrap_mode = TextServer.AUTOWRAP_OFF
		level.custom_minimum_size.x = 18
		level.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(level)
		var rate_label := _label("", 11)
		rate_label.autowrap_mode = TextServer.AUTOWRAP_OFF
		rate_label.custom_minimum_size.x = 44
		rate_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		row.add_child(rate_label)
		production_values[resource] = {"row": row, "stock": stock, "level": level, "rate": rate_label}

func _body_name(system_index: int, slot: int) -> String:
	var suffixes: Array[String] = ["I", "II", "III", "IV", "V", "VI"]
	return _system_name(system_index) + " " + suffixes[slot]

func _build_yard_overview(parent: Container) -> void:
	yard_overview = VBoxContainer.new()
	yard_overview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	yard_overview.add_theme_constant_override("separation", 3)
	parent.add_child(yard_overview)
	yard_title = _label("", 16)
	yard_overview.add_child(yard_title)
	yard_context = _label("", 12)
	yard_context.add_theme_color_override("font_color", HUD.MUTED)
	yard_overview.add_child(yard_context)
	yard_columns = HBoxContainer.new()
	yard_columns.add_theme_constant_override("separation", 8)
	yard_overview.add_child(yard_columns)
	var yard_work := VBoxContainer.new()
	yard_work.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yard_columns.add_child(yard_work)
	yard_status = _label("", 12)
	yard_work.add_child(yard_status)
	yard_queue = queue_view.build(yard_work)
	yard_overview.hide()

func _build_yard_command_card(parent: VBoxContainer) -> void:
	yard_command_scroll = VBoxContainer.new()
	yard_command_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	parent.add_child(yard_command_scroll)
	yard_command_card = VBoxContainer.new()
	yard_command_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	yard_command_scroll.add_child(yard_command_card)
	var grid: GridContainer = command_card_ui.create_grid(yard_command_card)
	yard_command_grid = grid
	for kind in ECONOMY.SHIP_KINDS:
		if kind == "construction_ship":
			continue
		var button := CostButton.new()
		var caption: String = {"ship": "Freighter", "colony_ship": "Colony", "fighter": "Fighter", "miner": "Harvester", "science_ship": "Disruptor", "scout": "Scout", "cruiser": "Cruiser", "destroyer": "Destroyer", "railgun_ship": "Railgun", "construction_ship": "Constructor"}[kind]
		var art: TextureRect = command_card_ui.set_face(button, caption, hull_art.production_icon(kind, HUD.ACCENT))
		button.set_meta("portrait", art)
		button.pressed.connect(_build_at_yard.bind(kind))
		grid.add_child(button)
		yard_commands[kind] = button
		hotkeys.register(button, "yard_" + kind)
	# Rows 1–3: Small, Medium and Large. A locked class shows only
	# its next eligible upgrade; unlocked ships begin in column one.
	for target_level in [2, 3]:
		var upgrade: Button = _button("", _upgrade_selected_yards.bind(target_level), grid, true)
		command_card_ui.set_face(upgrade, "Upgrade", command_card_ui.icon("upgrade"))
		yard_upgrades[target_level] = upgrade
		hotkeys.register(upgrade, "yard_upgrade" if target_level == 2 else "yard_upgrade_large")
	yard_top_slots.assign([yard_commands["scout"], yard_commands["fighter"], yard_commands["miner"], command_card_ui.add_spacer(grid)])
	for i in range(8):
		yard_row_spacers.append(command_card_ui.add_spacer(grid))
	var station_button := _button("", _select_yard_station, grid)
	command_card_ui.set_face(station_button, "Station", command_card_ui.icon("select_station"))
	command_card_ui.set_hint(station_button, "Select parent station")
	hotkeys.register(station_button, "yard_station")
	var dismantle_button := _button("", _confirm_shipyard_dismantle, grid)
	command_card_ui.set_face(dismantle_button, "Dismantle", command_card_ui.icon("cancel"))
	yard_commands["dismantle"] = dismantle_button
	var clear := _button("", func() -> void:
		pending_command = ""
		_refresh_command_mode()
		for ref in _selected_yards(_state(), true):
			session.call("request_shipyard_rally", ref.x, ref.y, -1, Vector2.ZERO), grid)
	command_card_ui.set_face(clear, "Clear", command_card_ui.icon("clear_rally"))
	command_card_ui.set_hint(clear, "Clear Rally")
	yard_commands["clear"] = clear
	hotkeys.register(clear, "yard_clear")
	var rally_button := CostButton.new()
	command_card_ui.set_face(rally_button, "Rally", command_card_ui.icon("rally"))
	rally_button.toggle_mode = true
	command_card_ui.set_hint(rally_button, "Rally\nClick anywhere or a friendly ship/structure. Alt-click for a fixed point.")
	rally_button.pressed.connect(_arm_command.bind("rally"))
	grid.add_child(rally_button)
	yard_commands["rally"] = rally_button
	hotkeys.register(rally_button, "yard_rally")
	yard_bottom_slots.assign([station_button, dismantle_button, clear, rally_button])
	_layout_yard_classes(1, true, false, [])
	yard_command_scroll.hide()

# Use canonical construction eligibility, not affordability, to decide which
# hulls exist in the card. A group displays the union of fitting unlocked hulls.
func _yard_researched_kinds(state: Dictionary, refs: Array) -> Array[String]:
	var kinds: Array[String] = []
	for kind in ECONOMY.SHIP_KINDS:
		if kind == "construction_ship":
			continue
		for ref in refs:
			var system: Dictionary = state["planets"][ref.x]
			if ECONOMY.yard_fits(system, ref.y, kind) and ECONOMY.council_ship_available(state, int(system["owner"]), kind):
				kinds.append(str(kind))
				break
	return kinds

func _layout_yard_classes(level: int, show_medium_upgrade: bool, show_large_upgrade: bool, researched_kinds: Array[String]) -> void:
	# A technology can finish while the selection and yard level stay the same.
	var key: Array = [level, show_medium_upgrade, show_large_upgrade, researched_kinds]
	if key == yard_layout_key:
		return
	yard_layout_key = key
	var ordered: Array[Control] = []
	ordered.append_array(yard_top_slots)
	var spacer_index: int = 0
	for target_level in [2, 3]:
		var kinds: Array = ["ship", "colony_ship", "cruiser"] if target_level == 2 else ["science_ship", "destroyer", "railgun_ship"]
		var row: Array[Control] = []
		for kind in kinds:
			var button: Button = yard_commands[kind]
			button.visible = level >= target_level and researched_kinds.has(kind)
			if button.visible:
				row.append(button)
		var upgrade: Button = yard_upgrades[target_level]
		upgrade.visible = show_medium_upgrade if target_level == 2 else show_large_upgrade
		if upgrade.visible:
			row.append(upgrade)
		while row.size() < 4:
			yard_row_spacers[spacer_index].show()
			row.append(yard_row_spacers[spacer_index])
			spacer_index += 1
		ordered.append_array(row)
	for i in range(spacer_index, yard_row_spacers.size()):
		yard_row_spacers[i].hide()
	ordered.append_array(yard_bottom_slots)
	for i in range(ordered.size()):
		if ordered[i].get_index() != i:
			yard_command_grid.move_child(ordered[i], i)
	if hotkeys.mode == "Grid":
		hotkeys.sync_bindings(command_card_ui)

func _select_yard_station() -> void:
	# For grouped yards, select the primary yard's parent station.
	_select_building_ref(Vector2i(selected, 0), "station")

# Shared command-card art. Keep silhouettes legible at compact native UI sizes.
func _station_button(grid: GridContainer, caption: String, key: String, action: Callable) -> Button:
	var button: Button = _button("", action, grid, true)
	var art: TextureRect = command_card_ui.set_face(button, caption, command_card_ui.icon(key))
	var navigation: Dictionary = {"build": "Build\nConstruct resource production, housing, storage, defenses or shipyards.", "trade": "Trade Routes", "return": "Return"}
	if navigation.has(key):
		command_card_ui.set_hint(button, navigation[key])
	button.set_meta("portrait", art)
	return button

func _build_station_command_card(parent: Container) -> void:
	station_commands = VBoxContainer.new()
	station_commands.size_flags_vertical = Control.SIZE_EXPAND_FILL
	station_commands.alignment = BoxContainer.ALIGNMENT_BEGIN
	parent.add_child(station_commands)
	station_primary_grid = command_card_ui.create_grid(station_commands)
	var modules := {0: "industry", 1: "agriculture", 2: "habitation", 3: "warehouse", 8: "laboratory", 9: "fortification", 10: ECONOMY.INCUBATOR}
	var module_hotkeys := {"industry": "build_Metals", "agriculture": "build_Food", "habitation": "build_housing", "warehouse": "build_warehouse"}
	for slot in range(16):
		if modules.has(slot):
			var kind: String = modules[slot]
			if kind == ECONOMY.INCUBATOR:
				var button: Button = _station_button(station_primary_grid, "Incubator", "Crystals", _build_attachment.bind(kind))
				var spacer: Control = command_card_ui.add_spacer(station_primary_grid)
				spacer.custom_minimum_size = button.custom_minimum_size
				button.reparent(spacer, false)
				button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
				button.hide()
				attachment_build_buttons[kind] = button
				hotkeys.register(button, "build_Crystals")
			else:
				var button: Button = _station_button(station_primary_grid, kind.capitalize(), COMMAND_CARD_UI.attachment_icon(kind), _build_attachment.bind(kind))
				attachment_build_buttons[kind] = button
				if module_hotkeys.has(kind):
					hotkeys.register(button, module_hotkeys[kind])
		elif slot == 7:
			station_upgrade_buttons["station_expansion"] = _station_button(station_primary_grid, "Expand", "upgrade", _station_upgrade_pressed.bind("station_expansion"))
		elif slot == 6:
			var button: Button = _station_button(station_primary_grid, "Shipyard", "yard", _station_build.bind("yard"))
			station_build_buttons["yard"] = button
			hotkeys.register(button, "build_yard")
		elif slot == 12:
			station_select_yards_button = _station_button(station_primary_grid, "Shipyards", "yard", _station_select_yards)
			hotkeys.register(station_select_yards_button, "station_port_1")
		elif slot == 14:
			hotkeys.register(_station_button(station_primary_grid, "Trade", "trade", _open_trade), "station_trade")
		else:
			command_card_ui.add_spacer(station_primary_grid)
	attachment_command_grid = command_card_ui.create_grid(parent)
	_station_button(attachment_command_grid, "Select\nStation", "station", _select_yard_station)
	attachment_upgrade_button = _station_button(attachment_command_grid, "Upgrade", "upgrade", _upgrade_attachment)
	attachment_dismantle_button = _station_button(attachment_command_grid, "Dismantle", "cancel", _confirm_attachment_dismantle)
	attachment_dismantle_dialog = ConfirmationDialog.new()
	attachment_dismantle_dialog.borderless = true
	attachment_dismantle_dialog.title = "Dismantle module?"
	attachment_dismantle_dialog.ok_button_text = "Dismantle"
	HUD.warning_dialog(attachment_dismantle_dialog)
	attachment_dismantle_dialog.confirmed.connect(_dismantle_attachment)
	add_child(attachment_dismantle_dialog)
	attachment_command_grid.hide()
	station_trade = VBoxContainer.new()
	station_trade.size_flags_vertical = Control.SIZE_EXPAND_FILL
	station_commands.add_child(station_trade)
	_sync_station_card()
	station_commands.hide()

func _station_card_to(card: String) -> void:
	_clear_empty_station_port()
	map_canvas.queue_redraw()
	station_card = card
	_sync_station_card()

func _sync_station_card() -> void:
	station_primary_grid.visible = station_card == "primary"
	station_trade.visible = station_card == "trade"
	_layout_right_panel()

func _build_attachment(kind: String) -> void:
	var state: Dictionary = _state()
	var operation: String = "yard" if kind == "shipyard" else "attachment"
	if selected_empty_port > 0:
		if _can_select_station_ports(state) and (operation == "yard" or _module_build_available(state, state["planets"][selected], kind, selected_empty_port)):
			var target: String = "port:%d" % selected_empty_port if operation == "yard" else "%s:%d" % [kind, selected_empty_port]
			session.call("request_operation", selected, operation, target)
		else:
			_refresh()
		return
	for index in _owned_station_selection(state):
		var system: Dictionary = state["planets"][index]
		if _module_build_available(state, system, kind, ECONOMY.free_attachment_port(system)):
			session.call("request_operation", index, "attachment", kind)

func _upgrade_attachment() -> void:
	if building_selection_kind == "attachment" and selected_attachment_port > 0:
		session.call("request_operation", selected, "attachment_upgrade", str(selected_attachment_port))

func _confirm_attachment_dismantle() -> void:
	if building_selection_kind != "attachment" or selected_attachment_port <= 0:
		return
	var state: Dictionary = _state()
	var system: Dictionary = state["planets"][selected]
	var module: Dictionary = ECONOMY.attachment_at_port(system, selected_attachment_port)
	if module.is_empty() or int(system["owner"]) != _me():
		return
	_show_dismantle_dialog(selected, "attachment_dismantle", selected_attachment_port, int(module["id"]), ECONOMY.attachment_variant(module).capitalize(), {"GC": ECONOMY.attachment_refund(module)})

func _confirm_shipyard_dismantle() -> void:
	var state: Dictionary = _state()
	var yards: Array[Vector2i] = _selected_yards(state, true)
	if yards.size() != 1:
		return
	var ref: Vector2i = yards[0]
	var system: Dictionary = state["planets"][ref.x]
	var yard: Dictionary = system["yards"][ref.y]
	_show_dismantle_dialog(ref.x, "yard_dismantle", ECONOMY.shipyard_port(system, ref.y), int(yard.get("construction_id", -1)), "Shipyard", ECONOMY.shipyard_dismantle_refund(yard))

func _show_dismantle_dialog(index: int, operation: String, port: int, construction_id: int, label: String, refund: Dictionary) -> void:
	attachment_dismantle_request = [index, operation, "%d:%d" % [port, construction_id]]
	var amounts: PackedStringArray = []
	for resource in refund:
		amounts.append("%s %s" % [UI_TEXT.resource_amount(float(refund[resource]), 2), resource])
	attachment_dismantle_dialog.dialog_text = "Dismantle %s?" % label if amounts.is_empty() else "Dismantle %s and recover %s?" % [label, ", ".join(amounts)]
	attachment_dismantle_dialog.popup_centered()

func _dismantle_attachment() -> void:
	session.call("request_operation", int(attachment_dismantle_request[0]), str(attachment_dismantle_request[1]), str(attachment_dismantle_request[2]))
	attachment_dismantle_request.clear()

func _module_build_available(state: Dictionary, system: Dictionary, kind: String, port: int) -> bool:
	return (ECONOMY.campaign_allows(state, _me(), "construction") and not ECONOMY.attachment_needs_expansion(system, kind)
		and (kind != ECONOMY.INCUBATOR or ECONOMY.incubator_can_build(system, state))
		and ECONOMY.attachment_port_available(system, port) and ECONOMY.station_queue_count(system) < ECONOMY.STATION_QUEUE_LIMIT
		and ECONOMY.construction_affordable(state, system, ECONOMY.attachment_recipe(kind)))

func _refresh_attachment_build(p: Dictionary) -> void:
	var state: Dictionary = _state()
	var indices: Array[int] = [selected]
	if selected_empty_port == 0:
		indices = _owned_station_selection(state)
	for kind in attachment_build_buttons:
		var button: Button = attachment_build_buttons[kind]
		var incubator: bool = kind == ECONOMY.INCUBATOR
		button.visible = not incubator or ECONOMY.incubator_researched(state, _me())
		var available: bool = false
		var recipe: Dictionary = ECONOMY.attachment_recipe(kind)
		var preview_system: Dictionary = p
		var needs_expansion: bool = not indices.is_empty()
		for index in indices:
			var system: Dictionary = state["planets"][index]
			needs_expansion = needs_expansion and ECONOMY.attachment_needs_expansion(system, kind)
			var port: int = selected_empty_port if selected_empty_port > 0 else ECONOMY.free_attachment_port(system)
			if _module_build_available(state, system, kind, port):
				available = true
				preview_system = system
				break
		button.disabled = not available
		command_card_ui.set_build_available(button, available)
		var hint: String = kind.capitalize() + "\n" + UI_TEXT.attachment_effect(state, preview_system, kind, 1, true)
		_set_cost_tooltip(button, hint, recipe, 0.0, _available_cost_resources(preview_system))
		if needs_expansion:
			command_card_ui.add_build_blocker(button, "Requires completed station expansion")

func _station_build(key: String) -> void:
	var p: Dictionary = _planet()
	if p.is_empty() or int(p["owner"]) != _me() or station_selected_index != selected:
		return
	if key in ["build_cannon", "build_wall", "build_depot", "cancel_site", "upgrade_cannon"]:
		var mode: String = {"build_cannon": "station_cannon", "build_wall": "station_perimeter", "build_depot": "station_depot", "cancel_site": "station_cancel", "upgrade_cannon": "station_upgrade_cannon"}[key]
		_arm_command(mode)
		return
	if not _any_selected_station_buildable(key, p):
		return
	if key == "yard" and selected_empty_port > 0:
		_build_attachment("shipyard")
		return
	if key == "housing" and building_selection_kind != "station":
		key = "habitation" if ECONOMY.has_planets(p) else "orbital_housing"
	if key in ["yard", "pds"]:
		_operation(key)
	else:
		_operation("economy", key)

# Snapshot the active station group before dispatching requests or changing selection.
func _owned_station_selection(state: Dictionary) -> Array[int]:
	var result: Array[int] = []
	if building_selection_kind == "station":
		for ref in selected_buildings:
			if _building_valid(state, ref, "station") and int(state["planets"][ref.x]["owner"]) == _me():
				result.append(ref.x)
	elif _building_valid(state, Vector2i(selected, 0), "station") and int(state["planets"][selected]["owner"]) == _me():
		result.append(selected)
	return result

func _station_select_yards() -> void:
	var state: Dictionary = _state()
	if station_selected_index != selected:
		return
	var refs: Dictionary = {}
	for index in _owned_station_selection(state):
		var count: int = state["planets"][index]["yards"].size()
		for slot in range(count):
			refs[Vector2i(index, slot)] = count
	if refs.is_empty():
		return
	_clear_building_selection()
	building_selection_kind = "shipyard"
	selected_buildings = refs
	_set_building_primary(state, refs.keys()[0], "shipyard")
	camera.following = false
	pending_command = ""
	_refresh()

func _station_upgrade_pressed(kind: String) -> void:
	if station_selected_index == selected:
		_operation(kind)

# Rank only applicable upgrades, including paid queued tiers. Costs for these
# economy upgrades increase monotonically with tier.
func _station_preview_tier(p: Dictionary, key: String, state: Dictionary) -> int:
	if key in ECONOMY.RESOURCES:
		return ECONOMY.next_building_level(p, key) if ECONOMY.building_available(p, key, state) else 0
	match key:
		"warehouse":
			var tier: int = ECONOMY.next_warehouse_level(p)
			return tier if tier <= ECONOMY.building_level_cap(p, state) else 0
		"housing":
			if ECONOMY.has_planets(p):
				var tier: int = ECONOMY.next_habitation_level(p)
				return tier if tier <= ECONOMY.habitation_level_cap(p, state) else 0
			var orbital_tier: int = ECONOMY.next_orbital_housing_level(p)
			return orbital_tier if orbital_tier <= ECONOMY.building_level_cap(p, state) else 0
		"yard":
			return ECONOMY.next_shipyard_slot(p)
		"pds":
			return 1 if ECONOMY.next_pds(p) >= 0 and ECONOMY.pds_job(p).is_empty() else 0
	return 1 if not bool(p["station"].get(key, false)) and not ECONOMY.has_queued_job(p, key, "") and (key != "dyson_sphere" or p.get("conquest_rewards", []).has(key)) else 0

func _station_upgrade_preview(primary: Dictionary, key: String, state: Dictionary, indices: Array[int]) -> Dictionary:
	if indices.size() <= 1:
		return primary
	var best: Dictionary = {}
	var best_tier: int = 0
	var best_ready: bool = false
	for index in indices:
		var candidate: Dictionary = state["planets"][index]
		var tier: int = _station_preview_tier(candidate, key, state)
		if tier <= 0:
			continue
		var ready: bool = ECONOMY.station_queue_count(candidate) < ECONOMY.STATION_QUEUE_LIMIT
		if best.is_empty() or (ready and not best_ready) or (ready == best_ready and tier < best_tier):
			best = candidate
			best_tier = tier
			best_ready = ready
	return best if not best.is_empty() else primary

func _refresh_station_primary(primary: Dictionary, owned: bool) -> void:
	var yard_count: int = 0
	var state: Dictionary = _state()
	var indices: Array[int] = _owned_station_selection(state)
	for index in indices:
		yard_count += state["planets"][index]["yards"].size()
	station_select_yards_button.disabled = not owned or yard_count == 0
	command_card_ui.set_hint(station_select_yards_button, "Select all %d completed shipyards at selected stations" % yard_count)
	(station_select_yards_button.get_meta("portrait") as TextureRect).modulate = Color(0.55, 0.55, 0.55) if station_select_yards_button.disabled else Color.WHITE
	for kind in station_upgrade_buttons:
		var button: Button = station_upgrade_buttons[kind]
		var p: Dictionary = _station_upgrade_preview(primary, kind, state, indices)
		if kind == "dyson_sphere":
			button.visible = p.get("conquest_rewards", []).has(kind) or bool(p["station"].get(kind, false))
		var installed: bool = bool(p["station"].get(kind, false))
		command_card_ui.set_level_badge(button, 1 if installed else 0)
		var pending: bool = ECONOMY.has_queued_job(p, kind, "")
		button.disabled = not owned or not ECONOMY.campaign_allows(state, _me(), "construction") or not _any_selected_station_buildable(kind, p)
		command_card_ui.set_build_available(button, not button.disabled)
		var hint: String = "Station Expansion · %.0f s\n+2 ports. Unlocks Habitation and Laboratory." if kind == "station_expansion" else "Dyson Sphere · %.0f s\nRequires Dyson Sphere technology\n−50%% local ship material and {credit} costs"
		if indices.size() > 1:
			hint += "\nCost per eligible station"
		_set_cost_tooltip(button, hint % ECONOMY.nominal_work(kind, 1), ECONOMY.construction_cost(p, kind, 1) if not installed and not pending else {}, 0.0, _available_cost_resources(p))
		if button.disabled and ECONOMY.station_queue_count(p) >= ECONOMY.STATION_QUEUE_LIMIT:
			command_card_ui.add_build_blocker(button, "Station queue full (%d/%d)" % [ECONOMY.station_queue_count(p), ECONOMY.STATION_QUEUE_LIMIT])
		if installed or pending:
			command_card_ui.add_build_blocker(button, "Already installed" if installed else "Upgrade already queued")
		if kind == "dyson_sphere" and not p.get("conquest_rewards", []).has(kind) and not installed:
			command_card_ui.add_build_blocker(button, "Requires Dyson Sphere technology")
		if button.disabled and not owned:
			command_card_ui.add_build_blocker(button, "Requires an owned station")
		(button.get_meta("portrait") as TextureRect).modulate = Color(0.55, 0.55, 0.55) if button.disabled and not installed else Color.WHITE

func _refresh_station_build(primary: Dictionary, owned: bool) -> void:
	var state: Dictionary = _state()
	var indices: Array[int] = _owned_station_selection(state) if owned else []
	for key in station_build_buttons:
		var button: Button = station_build_buttons[key]
		var p: Dictionary = primary
		if state.get("map", {}).has("tutorial_active_systems") and (key in ECONOMY.RESOURCES or key in ["housing", "warehouse"]):
			button.hide()
			continue
		if key in ["build_cannon", "build_wall", "build_depot", "cancel_site", "upgrade_cannon"]:
			var can_place: bool = owned and (key == "cancel_site" or p.get("station_sites", []).size() < ECONOMY.STATION_SITE_LIMIT)
			if key == "build_wall":
				can_place = can_place and not ECONOMY.station_perimeter_points(state, selected).is_empty()
			button.disabled = not can_place
			command_card_ui.set_build_available(button, can_place, false)
			var recipe: Dictionary = ECONOMY.static_recipe("defense_cannon" if key == "build_cannon" else "resource_depot" if key == "build_depot" else "")
			var description: String = {"build_cannon": "Place in owned territory. Waits for resources.", "build_wall": "Confirm the asteroid-belt perimeter. Builds missing sections sequentially. Full ring: %d Metals." % (ECONOMY.IMPERIAL_WALL_SEGMENTS * int(ECONOMY.static_recipe("wall_node")["Metals"] + ECONOMY.static_recipe("wall_segment")["Metals"])), "build_depot": "Place in owned territory. Waits for resources.", "cancel_site": "Click an unfinished site assigned to this station.", "upgrade_cannon": "Click a completed cannon in owned territory."}[key]
			_set_cost_tooltip(button, description, recipe, 0.0, _available_cost_resources(p))
			continue
		p = _station_upgrade_preview(primary, key, state, indices)
		var kind: String = key
		var recipe: Dictionary = {}
		var name_text: String = ""
		var description: String = ""
		var work: float = ECONOMY.nominal_work("economy_building", 1)
		var eligible: bool = true
		var available: bool = false
		var current_level: int = 0
		var display_level: int = 0
		(button as CostButton).effect_resource = key if key in ECONOMY.RESOURCES else ""
		if key in ECONOMY.RESOURCES:
			current_level = int(p.get("buildings", {}).get(key, 0))
			name_text = str(ECONOMY.ECONOMY_BUILDINGS[key]["name"])
			recipe = ECONOMY.building_cost(p, key)
			eligible = ECONOMY.production_available(p, key) and ECONOMY.next_production_upgrade_level(p, key) <= ECONOMY.building_level_cap(p, state)
			available = ECONOMY.building_available(p, key, _state())
			var next_level: int = ECONOMY.next_building_level(p, key)
			display_level = next_level
			work = ECONOMY.nominal_work("economy_building", next_level)
			description = UI_TEXT.economy_building_effect(p, key)
			if ECONOMY.next_production_upgrade_level(p, key) > ECONOMY.building_level_cap(p, state):
				recipe = {}
				display_level = ECONOMY.building_level_cap(p, state)
				description = "Maximum level built or queued"
			if next_level > current_level + 1:
				description += "\n%d queued" % (next_level - current_level - 1)
		elif key == "warehouse":
			var level: int = ECONOMY.next_warehouse_level(p) - 1
			current_level = int(p.get("warehouse_level", 0))
			name_text = "Warehouse"
			eligible = level < ECONOMY.building_level_cap(p, state)
			display_level = mini(level + 1, ECONOMY.building_level_cap(p, state))
			available = ECONOMY.warehouse_available(p, _state())
			work = ECONOMY.nominal_work("warehouse", level + 1)
			description = "Storage: {metals} %s · {crystals} %s" % [UI_TEXT.resource_amount(ECONOMY.storage_capacity(p, "Metals"), 0), UI_TEXT.resource_amount(ECONOMY.storage_capacity(p, "Crystals"), 0)]
			if eligible:
				recipe = ECONOMY.base_recipe_cost("warehouse", level + 1)
				var preview: Dictionary = p.duplicate()
				preview["warehouse_level"] = level + 1
				var previous: Dictionary = p.duplicate()
				previous["warehouse_level"] = level
				description = "{metals} +%s · {crystals} +%s" % [UI_TEXT.resource_amount(ECONOMY.storage_capacity(preview, "Metals") - ECONOMY.storage_capacity(previous, "Metals"), 0), UI_TEXT.resource_amount(ECONOMY.storage_capacity(preview, "Crystals") - ECONOMY.storage_capacity(previous, "Crystals"), 0)]
				if level > current_level:
					description += "\n%d queued" % (level - current_level)
		elif key == "housing":
			kind = "habitation" if ECONOMY.has_planets(p) else "orbital_housing"
			var caption: Label = button.get_meta("caption")
			caption.text = "Housing" if kind == "habitation" else "Orbital\nhousing"
			(button.get_meta("portrait") as TextureRect).texture = command_card_ui.icon(kind)
			if kind == "habitation":
				var level: int = int(p.get("habitation_level", 0))
				var next_level: int = ECONOMY.next_habitation_level(p)
				work = ECONOMY.nominal_work(kind, next_level)
				current_level = level
				name_text = "Housing"
				eligible = next_level <= ECONOMY.habitation_level_cap(p, _state())
				display_level = mini(next_level, ECONOMY.habitation_level_cap(p, _state()))
				available = ECONOMY.habitation_available(p, _state())
				recipe = ECONOMY.habitation_cost(p) if eligible else {}
				description = UI_TEXT.habitation_effect() if eligible else "Maximum Housing level built or queued"
				if next_level > level + 1:
					description += "\n%d queued" % (next_level - level - 1)
			else:
				var next_level: int = ECONOMY.next_orbital_housing_level(p)
				display_level = next_level
				work = ECONOMY.nominal_work("orbital_housing", next_level)
				current_level = int(p.get("orbital_housing", 0))
				name_text = "Orbital Eco-Housing"
				recipe = ECONOMY.base_recipe_cost("orbital_housing", next_level)
				available = ECONOMY.orbital_housing_available(p, _state())
				description = UI_TEXT.habitation_effect()
				eligible = next_level <= ECONOMY.building_level_cap(p, state)
				if not eligible:
					recipe = {}
					display_level = ECONOMY.building_level_cap(p, state)
					description = "Maximum level built or queued"
				if next_level > current_level + 1:
					description += "\n%d queued" % (next_level - current_level - 1)
		elif key == "yard":
			var slot: int = ECONOMY.next_shipyard_slot(p)
			name_text = "Build Shipyard"
			eligible = slot > 0
			if eligible:
				recipe = ECONOMY.base_recipe_cost("yard", slot)
				work = ECONOMY.nominal_work("yard", slot)
			available = eligible
			description = "All shipyard slots occupied"
			if eligible:
				description = "+1 Small shipyard"
		elif key == "pds":
			name_text = "Planetary Defense System (PDS)"
			current_level = p.get("pds", {}).size()
			eligible = ECONOMY.next_pds(p) >= 0
			available = eligible and ECONOMY.pds_job(p).is_empty()
			recipe = ECONOMY.base_recipe_cost("pds", 1)
			work = ECONOMY.nominal_work("pds", 1)
			description = "Planet-mounted laser attacks nearby hostiles · %.0f damage · Range %.0f\nInvulnerable until station destroyed" % [ECONOMY.PDS_DAMAGE, ECONOMY.PDS_RANGE]
		command_card_ui.set_level_badge(button, current_level)
		if key != "yard":
			name_text += " " + UI_TEXT.roman_level(display_level if display_level > 0 else current_level + (1 if eligible else 0))
		available = owned and available and ECONOMY.station_queue_count(p) < ECONOMY.STATION_QUEUE_LIMIT and ECONOMY.construction_affordable(_state(), p, recipe)
		var grouped: bool = building_selection_kind == "station" and selected_buildings.size() > 1
		var can_build: bool = owned and (_any_selected_station_buildable(key, p) if grouped else available and eligible)
		var permanent_reason: String = UI_TEXT.permanent_station_blocker(p, key)
		var impossible: bool = not indices.is_empty()
		for index in indices:
			impossible = impossible and not UI_TEXT.permanent_station_blocker(state["planets"][index], key).is_empty()
		button.disabled = not owned or not can_build
		command_card_ui.set_build_available(button, can_build, impossible)
		(button.get_meta("portrait") as TextureRect).modulate = Color.WHITE if can_build else (Color(0.78, 0.50, 0.50) if impossible else Color(0.55, 0.55, 0.55))
		if grouped and not recipe.is_empty():
			description += "\nLowest applicable tier · Cost per station; other tiers may differ"
		_set_cost_tooltip(button, name_text + (" · %.1f s" % work if not recipe.is_empty() else "") + "\n" + description, recipe, 0.0, _available_cost_resources(p))
		if not permanent_reason.is_empty():
			command_card_ui.add_build_blocker(button, permanent_reason)
		elif key == "warehouse" or kind in ["habitation", "orbital_housing"] or key in ECONOMY.RESOURCES:
			if not eligible:
				command_card_ui.add_build_blocker(button, "Maximum level built or queued")
		elif key == "pds":
			if not eligible:
				command_card_ui.add_build_blocker(button, "All planets already defended")
			elif not ECONOMY.pds_job(p).is_empty():
				command_card_ui.add_build_blocker(button, "PDS already queued")
		elif key == "yard" and not eligible:
			command_card_ui.add_build_blocker(button, description)
		if not can_build and ECONOMY.station_queue_count(p) >= ECONOMY.STATION_QUEUE_LIMIT:
			command_card_ui.add_build_blocker(button, "Station queue full (%d/%d)" % [ECONOMY.station_queue_count(p), ECONOMY.STATION_QUEUE_LIMIT])
		if grouped and not can_build:
			command_card_ui.add_build_blocker(button, "No selected station can build this now")
		if not owned:
			command_card_ui.add_build_blocker(button, "Requires an owned station")

func _yard_build_available(system: Dictionary, slot: int, kind: String) -> bool:
	var state: Dictionary = _state()
	return ECONOMY.council_ship_available(state, int(system["owner"]), kind) and ECONOMY.yard_fits(system, slot, kind) and ECONOMY.shipyard_operational(system, slot) and ECONOMY.shipyard_queue_count(system, slot) < ECONOMY.SHIPYARD_QUEUE_LIMIT and ECONOMY.construction_affordable(state, system, ECONOMY.construction_cost(system, kind, 1), kind, slot)

func _build_at_yard(kind: String) -> void:
	var state: Dictionary = _state()
	for ref in _selected_yards(state, true):
		var system: Dictionary = state["planets"][ref.x]
		if _yard_build_available(system, ref.y, kind):
			session.call("request_operation", ref.x, "shipyard_build", "%d:%s" % [ref.y, kind])

func _upgrade_selected_yards(target_level: int) -> void:
	var state: Dictionary = _state()
	for ref in _selected_yards(state, true):
		var system: Dictionary = state["planets"][ref.x]
		if int(system["yards"][ref.y]["level"]) == target_level - 1 and _yard_can_upgrade(system, ref.y):
			session.call("request_operation", ref.x, "yard_upgrade", str(ref.y))

func _yard_can_upgrade(system: Dictionary, slot: int) -> bool:
	if not ECONOMY.shipyard_operational(system, slot) or int(system["yards"][slot]["level"]) >= ECONOMY.MAX_SHIPYARD_LEVEL or ECONOMY.shipyard_queue_count(system, slot) >= ECONOMY.SHIPYARD_QUEUE_LIMIT:
		return false
	for job in system["queue"]:
		if job["kind"] == "yard_upgrade" and int(job["target"]) == slot:
			return false
	return ECONOMY.construction_affordable(_state(), system, ECONOMY.base_recipe_cost("yard_upgrade", int(system["yards"][slot]["level"]) + 1))

func _refresh_yard_overview(system: Dictionary, owned: bool) -> void:
	var yard: Dictionary = system["yards"][selected_yard]
	var level: int = int(yard["level"])
	var operating: bool = ECONOMY.shipyard_operational(system, selected_yard)
	yard_title.text = "%s Shipyard %d · Lv %d" % [ECONOMY.size_name(level), ECONOMY.shipyard_port(system, selected_yard), level]
	yard_context.text = _system_name(selected)
	var jobs: Array = []
	var waiting: Array = []
	var active_id: int = int(yard["job"])
	for job in system["queue"]:
		var upgrade: bool = job["kind"] == "yard_upgrade" and int(job["target"]) == selected_yard
		if int(job["id"]) == active_id:
			jobs.push_front(job)
		elif upgrade or int(job.get("yard_slot", -1)) == selected_yard:
			if ECONOMY.construction_blockers(system, job, selected_yard, _state()).is_empty():
				jobs.append(job)
			else:
				waiting.append(job)
	jobs.append_array(waiting)
	yard_status.text = "Offline" if not operating else ("Idle" if jobs.is_empty() else "Waiting for population" if active_id < 0 and waiting.size() == jobs.size() else "%d queued" % jobs.size())
	queue_view.refresh(yard_queue, yard_queue_rows, system, jobs, owned, active_id, _button, _cancel_job, _job_icon, _planet())
	for kind in ECONOMY.SHIP_KINDS:
		if not yard_commands.has(kind):
			continue
		var button: Button = yard_commands[kind]
		var recipe: Dictionary = ECONOMY.construction_cost(system, kind, 1)
		button.disabled = not owned or not ECONOMY.yard_fits(system, selected_yard, kind) or not ECONOMY.council_ship_available(_state(), int(system["owner"]), kind)
		var available: bool = owned and _yard_build_available(system, selected_yard, kind)
		command_card_ui.set_build_available(button, available)
		var portrait: TextureRect = button.get_meta("portrait")
		portrait.texture = hull_art.production_icon(kind, _empire_color(int(system["owner"])), 64, int(system["owner"]))
		portrait.modulate = Color.WHITE if available else Color(0.55, 0.55, 0.55)
		_set_cost_tooltip(button, "%s · %.1f s\n%s" % [UI_TEXT.ship_kind_name(kind), ECONOMY.nominal_work(kind, 1) / ECONOMY.yard_speed(level), UI_TEXT.ship_stats(kind)], recipe, float(ECONOMY.CREW_COSTS[kind]), _available_cost_resources(system, selected_yard), kind)
		if not ECONOMY.ship_origin_population_met(system, kind, _state()):
			(button as CostButton).unmet_requirements.append(UI_TEXT.colony_population_requirement())
		if not ECONOMY.ship_crew_available(system, kind, selected_yard, _state()):
			command_card_ui.set_hint(button, command_card_ui.hint(button) + "\nInsufficient unreserved population")
			(button as CostButton).unmet_requirements.append("Insufficient unreserved population")
		if not ECONOMY.yard_fits(system, selected_yard, kind):
			command_card_ui.add_build_blocker(button, "Requires %s shipyard (Lv %d)" % [ECONOMY.size_name(ECONOMY.ship_size(kind)), ECONOMY.ship_size(kind)])
		if not operating:
			command_card_ui.add_build_blocker(button, "Shipyard offline — requires %s residents" % UI_TEXT.compact_amount(ECONOMY.yard_staff_required(system, selected_yard)))
		if ECONOMY.shipyard_queue_count(system, selected_yard) >= ECONOMY.SHIPYARD_QUEUE_LIMIT:
			command_card_ui.add_build_blocker(button, "Shipyard queue full (%d/%d)" % [ECONOMY.shipyard_queue_count(system, selected_yard), ECONOMY.SHIPYARD_QUEUE_LIMIT])
		if not owned:
			command_card_ui.add_build_blocker(button, "Requires an owned shipyard")
	var rally: Dictionary = yard.get("rally", {})
	var rally_button: Button = yard_commands["rally"]
	rally_button.disabled = not owned
	rally_button.set_pressed_no_signal(pending_command == "rally")
	yard_commands["clear"].disabled = not owned or rally.is_empty()
	yard_commands["dismantle"].disabled = not owned
	for target_level in [2, 3]:
		var upgrade: Button = yard_upgrades[target_level]
		var eligible: bool = level == target_level - 1
		upgrade.disabled = not owned or not eligible or not _yard_can_upgrade(system, selected_yard)
		command_card_ui.set_build_available(upgrade, not upgrade.disabled)
		if level >= target_level:
			_set_cost_tooltip(upgrade, ECONOMY.size_name(target_level) + " unlocked")
			command_card_ui.add_build_blocker(upgrade, "Already unlocked")
		else:
			var hint: String = "Upgrade to %s · %.0f s\nUnlocks %s ships · %.1f× build speed\n+%.0f HP · Fully repairs yard" % [ECONOMY.size_name(target_level), ECONOMY.nominal_work("yard_upgrade", target_level), ECONOMY.size_name(target_level), ECONOMY.yard_speed(target_level) / ECONOMY.yard_speed(1), ECONOMY.YARD_HP]
			if not eligible:
				hint += "\nRequires " + ECONOMY.size_name(target_level - 1) + " shipyard"
			_set_cost_tooltip(upgrade, hint, ECONOMY.base_recipe_cost("yard_upgrade", target_level), 0.0, _available_cost_resources(system, selected_yard))
			if not operating:
				command_card_ui.add_build_blocker(upgrade, hint.get_slice("\n", 1))
			if not eligible:
				command_card_ui.add_build_blocker(upgrade, "Requires " + ECONOMY.size_name(target_level - 1) + " shipyard")
			if ECONOMY.shipyard_queue_count(system, selected_yard) >= ECONOMY.SHIPYARD_QUEUE_LIMIT:
				command_card_ui.add_build_blocker(upgrade, "Shipyard queue full")
			if ECONOMY.has_queued_job(system, "yard_upgrade", str(selected_yard)):
				command_card_ui.add_build_blocker(upgrade, "Upgrade already queued")
			if not owned:
				command_card_ui.add_build_blocker(upgrade, "Requires an owned shipyard")


func _job_icon(job: Dictionary, owner: int) -> Texture2D:
	if bool(job.get("spatial", false)):
		return command_card_ui.icon({"defense_cannon": "build_cannon", "resource_depot": "build_depot", "wall_node": "build_wall", "wall_segment": "build_wall"}.get(job["kind"], "build"), 44)
	if ECONOMY.SHIP_KINDS.has(job["kind"]):
		return hull_art.production_icon(str(job["kind"]), _empire_color(owner), 44, owner)
	if job["kind"] == "yard":
		return command_card_ui.icon("yard", 44)
	if job["kind"] in ["yard_upgrade", "station_expansion", "attachment_upgrade"]:
		return command_card_ui.icon("upgrade", 44)
	if job["kind"] == "attachment":
		return command_card_ui.icon(COMMAND_CARD_UI.attachment_icon(str(job["target"])), 44)
	return command_card_ui.icon(str(job["target"]) if job["kind"] in ["economy_building", "production"] else str(job["kind"]), 44)

func _refresh_station_queue(system: Dictionary, owned: bool) -> void:
	var jobs: Array = []
	for job in system["queue"]:
		if int(job["size"]) == 0 and job["kind"] != "yard_upgrade" and not job.has("delivery_slot"):
			jobs.append(job)
	station_queue_panel.show()
	var spatial: Array = system.get("station_sites", [])
	station_queue_heading.text = "Queue (%d/%d)" % [jobs.size(), ECONOMY.STATION_QUEUE_LIMIT] + (" · %d spatial sites" % spatial.size() if not spatial.is_empty() else "")
	var active_id: int = int(jobs[0]["id"]) if not jobs.is_empty() else -1
	var active_site: Dictionary = ECONOMY.station_spatial_active(_state(), system)
	if not active_site.is_empty():
		active_id = int(active_site["id"])
	var spatial_refs: Dictionary = _frame_service_refs(_state()) if not spatial.is_empty() else {}
	for site_id in spatial.slice(0, 8):
		var site: Dictionary = spatial_refs.get(site_id, {}).get("entity", {})
		if site.is_empty() or ECONOMY.static_complete(site):
			continue
		jobs.append({"id": site_id, "kind": site["kind"], "spatial": true, "order_id": site.get("station_order_id", site_id), "progress": site["build_progress"], "work": 1.0, "funded": bool(site.get("station_funded", false))})
	jobs.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a.get("order_id", a["id"])) < int(b.get("order_id", b["id"])))
	queue_view.refresh(station_queue, station_queue_rows, system, jobs, owned, active_id, _button, _cancel_job, _job_icon, _planet())

func _build_body_overview(parent: Container) -> void:
	body_overview = VBoxContainer.new()
	body_overview.add_theme_constant_override("separation", 8)
	parent.add_child(body_overview)
	var header := HBoxContainer.new()
	body_overview.add_child(header)
	body_title = _label("", 19)
	body_title.autowrap_mode = TextServer.AUTOWRAP_OFF
	body_title.clip_text = true
	body_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(body_title)
	body_context = _label("", 12)
	body_context.autowrap_mode = TextServer.AUTOWRAP_OFF
	body_context.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	body_context.clip_text = true
	body_context.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_context.add_theme_color_override("font_color", HUD.MUTED)
	header.add_child(body_context)
	body_status = _label("", 12)
	body_overview.add_child(body_status)
	body_overview.hide()

func _refresh_body_overview(system: Dictionary) -> void:
	var owner: int = int(system["owner"])
	var owner_name: String = "Neutral" if owner == 0 else _empire_name(owner)
	body_title.text = _body_name(selected, selected_body)
	body_context.text = "%s\n%s" % [_system_name(selected), owner_name]
	var has_battery: bool = system.get("pds", {}).has(selected_body)
	var bodies: Array = celestial_view.system_visual(selected, _state())["bodies"]
	var lines: PackedStringArray = ["Type: " + str(bodies[selected_body].get("type", "Desolate"))]
	for resource in ECONOMY.ACTIVE_PRODUCTION:
		var sources: Array = planet_traffic.production_sources(bodies, resource)
		var total_level: int = int(system.get("buildings", {}).get(resource, 0))
		var local_level: int = ECONOMY.planet_building_level(system, bodies, selected_body, resource)
		if (total_level > 0 and local_level <= 0) or (total_level <= 0 and not sources.has(selected_body)):
			continue
		var share: float = float(local_level) / float(total_level) if total_level > 0 else 1.0 / float(sources.size())
		var output: float = planet_traffic.production_rate(system, resource) * share
		lines.append("%s · %.2f/s" % [HUD.resource_name(resource), output])
	if lines.size() == 1:
		lines.append("No resource production")
	if has_battery:
		lines.append("PDS · Operational")
	# The paid queue is authoritative; delivery is still part of the upgrade.
	# Only show our own construction, not another faction's private queue.
	if owner == _me():
		var active: Dictionary = ECONOMY.station_construction_job(system)
		for job in system.get("queue", []):
			if ECONOMY.planetary_upgrade_slot(_state(), selected, job) != selected_body:
				continue
			var label: String = "Housing" if job["kind"] == "habitation" else ("PDS" if job["kind"] == "pds" else str(ECONOMY.ECONOMY_BUILDINGS.get(job["target"], {}).get("name", job["target"])))
			if job["kind"] != "pds":
				label += " · Lv %d" % int(job["level"])
			var status: String = "Queued"
			if job.has("delivery_slot"):
				status = "Delivering · %.0f%%" % (100.0 * clampf(1.0 - float(job["delivery_remaining"]) / ECONOMY.PLANET_UPGRADE_DELIVERY_TIME, 0.0, 1.0))
			elif not active.is_empty() and job["id"] == active["id"]:
				status = "Upgrading · %.0f%%" % (100.0 * clampf(float(job["progress"]) / maxf(ECONOMY.EPS, float(job["work"])), 0.0, 1.0))
			lines.append("%s — %s" % [label, status])
	body_status.text = "\n".join(lines)
	body_status.visible = true

func _build_fleet_cargo_row() -> void:
	for resource in ECONOMY.RESOURCES + [ECONOMY.ANTIMATTER]:
		var pair := HBoxContainer.new()
		pair.tooltip_text = HUD.resource_name(resource)
		fleet_cargo.add_child(pair)
		var icon := TextureRect.new()
		var texture: Texture2D = HUD.resource_icon(resource, 16)
		if resource == ECONOMY.ANTIMATTER:
			var image := Image.new()
			image.load_svg_from_string('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24"><path fill="#f279d7" d="M12 1L22 12L12 23L2 12Z"/><path fill="#4e2356" d="M12 5L17 12L12 19L7 12Z"/></svg>')
			texture = ImageTexture.create_from_image(image)
		HUD.fixed_icon(icon, texture, 16)
		pair.add_child(icon)
		var amount := _label("", 12)
		amount.autowrap_mode = TextServer.AUTOWRAP_OFF
		amount.add_theme_color_override("font_color", HUD.COLORS[resource])
		pair.add_child(amount)
		fleet_cargo_labels[resource] = amount

var fog_state := FOG_OF_WAR.new()
var territory_view := TERRITORY_VIEW.new()
var fog_overlay: Control
var queued_order_overlay: Control

func _reveal_debug_map() -> void:
	if not OS.is_debug_build() or str(session.get("phase")) != "match":
		return
	fog_state.revealed = true
	_refresh_territory(_state())
	_refresh()
	minimap.queue_redraw()

func _update_fog(state: Dictionary) -> void:
	fog_state.update(state, _me(), session.get("motion_revision"), Vector2.ZERO if state.is_empty() else _map_size())

func _fog_visible(point: Vector2) -> bool:
	return fog_state.is_visible(point, _map_size())

func _draw_queued_order_overlay() -> void:
	if session == null:
		return
	var state: Dictionary = _state()
	if state.is_empty():
		return
	_begin_draw_projection()
	_draw_command_overlay_content(state)
	if _can_select_station_ports(state):
		structure_view.draw_station_port_markers(queued_order_overlay, state, selected, celestial_view.orbit_time(state), _empire_color(_me()), selected_empty_port)
	_draw_projection_active = false

# Authored last-known convoy coordinates are public briefing information, not live fog data.
func _draw_convoy_trail(state: Dictionary) -> void:
	var mission: Dictionary = state.get("campaign_mission", {})
	if mission.get("status", "") != "running":
		return
	if int(mission["chapter"]) == 2 and state["map"].has("campaign_narrows"):
		for marker: Dictionary in _narrows_objective_markers(state, mission):
			_draw_narrows_objective(marker)
		return
	if int(mission["chapter"]) != 1:
		return
	var route: Dictionary = state["map"].get("campaign_route", {})
	if route.is_empty():
		return
	var visited: int = 0
	for row in mission["objectives"]:
		if row["id"] == "survey_systems":
			visited = int(row["progress"])
			break
	var tint := Color("#e4c279")
	if route.has("beacon"):
		_draw_escort_search(state, route, mission, tint)
		return
	var points: Array = state["map"]["points"]
	var sites: Array = route["survey_systems"]
	var legs: Array = route.get("trail_legs", [])
	if not legs.is_empty():
		var trail: ImageTexture = logistics_view.historical_trail(legs, visited + 1, _map_size(), tint)
		queued_order_overlay.draw_texture_rect(trail, Rect2(_screen_point(Vector2.ZERO), _map_size() * _fit() * camera.zoom), false)
	for i in range(mini(visited + 1, sites.size())):
		var point: Vector2 = _screen_point(points[int(sites[i])])
		var color: Color = Color(tint, 0.4) if i < visited else tint
		queued_order_overlay.draw_arc(point, 15.0, 0.0, TAU, 32, color, 2.0, true)
		if i == visited:
			queued_order_overlay.draw_arc(point, 21.0, 0.0, TAU, 32, color, 1.0, true)
		var label: String = "Trail %d%s" % [i + 1, " · Investigate" if i == visited else (" · Clear" if i < visited else "")]
		var font: Font = get_theme_default_font()
		queued_order_overlay.draw_string_outline(font, point + Vector2(-55, -26), label, HORIZONTAL_ALIGNMENT_CENTER, 110, 12, 4, Color.BLACK)
		queued_order_overlay.draw_string(font, point + Vector2(-55, -26), label, HORIZONTAL_ALIGNMENT_CENTER, 110, 12, color)
	var flags: Dictionary = mission.get("flags", {})
	if bool(flags.get("rescue_available", false)) and not bool(flags.get("rescue_finished", false)):
		var contacted: bool = bool(flags.get("rescue_contacted", false))
		var destination: Vector2 = ECONOMY.station_position(state, int(route["home_system"]), celestial_view.orbit_time(state)) if contacted else ECONOMY.CAMPAIGN_MISSION.rescue_point(state["map"])
		var marker: Vector2 = _screen_point(destination)
		var label: String = "Meridian · Escort destination" if contacted else "Distress signal"
		var font: Font = get_theme_default_font()
		queued_order_overlay.draw_arc(marker, 25.0, 0.0, TAU, 40, tint, 2.0, true)
		queued_order_overlay.draw_string_outline(font, marker + Vector2(-100, 40), label, HORIZONTAL_ALIGNMENT_CENTER, 200, 12, 4, Color.BLACK)
		queued_order_overlay.draw_string(font, marker + Vector2(-100, 40), label, HORIZONTAL_ALIGNMENT_CENTER, 200, 12, tint)

func _narrows_objective_marker(state: Dictionary, flags: Dictionary) -> Dictionary:
	var route: Dictionary = state["map"]["campaign_narrows"]
	if flags.get("passage_agreed", false) and not flags.get("records_loaded", false):
		return {"point": route["wreck"], "radius": ECONOMY.CAMPAIGN_MISSION.NARROWS_HAIL_RADIUS, "label": "Convoy wreck"}
	var dock: Vector2 = ECONOMY.station_position(state, int(route["home_system"]), celestial_view.orbit_time(state))
	var radius: float = ECONOMY.STATION_DOCK_RANGE if flags.get("records_loaded", false) else ECONOMY.CAMPAIGN_MISSION.NARROWS_HAIL_RADIUS
	return {"point": dock, "radius": radius}

func _narrows_objective_markers(state: Dictionary, mission: Dictionary) -> Array[Dictionary]:
	var flags: Dictionary = mission["flags"]
	var markers: Array[Dictionary] = [_narrows_objective_marker(state, flags)]
	var courier_id: int = int(mission["radio_state"].get("narrows_courier_id", -1))
	if courier_id >= 0 and not flags.get("courier_safe", false):
		for ship: Dictionary in state["ships"]:
			if int(ship["id"]) == courier_id:
				var point: Vector2 = ship_motion.world_position(ship, state["map"]["points"], session)
				markers.append({"point": point, "radius": ECONOMY.STATION_DOCK_RANGE, "label": "Courier"})
				break
	return markers

func _draw_narrows_objective(marker: Dictionary) -> void:
	var point: Vector2 = _screen_point(marker["point"])
	if not Rect2(Vector2.ZERO, queued_order_overlay.size).grow(22.0).has_point(point):
		return
	var tint := Color("#e4c279")
	queued_order_overlay.draw_arc(point, 19.0, 0.0, TAU, 40, tint, 1.5, true)
	if marker.has("label"):
		var label: String = marker["label"]
		var font: Font = get_theme_default_font()
		var baseline: Vector2 = point + Vector2(-100, -26)
		queued_order_overlay.draw_string_outline(font, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, 200, 12, 4, Color.BLACK)
		queued_order_overlay.draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, 200, 12, tint)

func _escort_search_marker(state: Dictionary, route: Dictionary, flags: Dictionary) -> Dictionary:
	if route.has("evacuation_start") and not flags.get("evacuation_safe", false):
		return {"point": ECONOMY.station_position(state, int(route["home_system"]), celestial_view.orbit_time(state)),
			"label": "Meridian", "radius": ECONOMY.CAMPAIGN_MISSION.RESCUE_SAFE_RADIUS}
	if flags.get("rescue_finished", false):
		if ECONOMY.CAMPAIGN_MISSION.hides_alternate_gate(state, int(route["gate"])):
			return {"point": ECONOMY.CAMPAIGN_MISSION.alternate_gate_bearing(state["map"]), "label": "Alternate route", "radius": ECONOMY.CAMPAIGN_MISSION.GATE_SURVEY_RADIUS * 0.6, "area": true}
		if route.has("primary_gate") and not flags.get("blockade_cleared", false):
			for row in state["campaign_mission"]["objectives"]:
				if row["id"] == "collect_relic" and row["status"] == "active":
					return {"point": ECONOMY.station_position(state, int(route["home_system"]), celestial_view.orbit_time(state)), "label": "", "radius": ECONOMY.STATION_DOCK_RANGE}
		return {}
	if flags.get("rescue_contacted", false):
		return {"point": ECONOMY.station_position(state, int(route["home_system"]), celestial_view.orbit_time(state)), "label": "Meridian", "radius": ECONOMY.CAMPAIGN_MISSION.RESCUE_SAFE_RADIUS}
	if flags.get("rescue_available", false):
		return {"point": route["search_center"], "label": "Distress bearing", "radius": route["search_radius"], "area": true}
	return {"point": route["beacon"], "label": "Escort beacon", "radius": ECONOMY.CAMPAIGN_MISSION.INVESTIGATION_RADIUS}

func _draw_escort_search(state: Dictionary, route: Dictionary, mission: Dictionary, tint: Color) -> void:
	var marker: Dictionary = _escort_search_marker(state, route, mission["flags"])
	if marker.is_empty():
		return
	var font: Font = get_theme_default_font()
	if mission["radio_state"].get("boost_prompt", false):
		var prompt: String = "Paused · Plot a course, then use Marcus’s Engine Boost"
		var top := Vector2(queued_order_overlay.size.x * 0.5 - 190.0, 76.0)
		queued_order_overlay.draw_string_outline(font, top, prompt, HORIZONTAL_ALIGNMENT_CENTER, 380, 14, 5, Color.BLACK)
		queued_order_overlay.draw_string(font, top, prompt, HORIZONTAL_ALIGNMENT_CENTER, 380, 14, tint)
	var label: String = marker["label"]
	var radius: float = 23.0 if label.is_empty() else 18.0
	if marker.get("area", false):
		radius = maxf(radius, float(marker["radius"]) * _fit() * camera.zoom)
	var point: Vector2 = _screen_point(marker["point"])
	if not Rect2(Vector2.ZERO, queued_order_overlay.size).grow(radius + 32.0).has_point(point):
		return
	queued_order_overlay.draw_arc(point, radius, 0.0, TAU, 48, tint, 1.5, true)
	if label.is_empty():
		return
	var baseline: Vector2 = point + Vector2(-150, -radius - 7.0)
	queued_order_overlay.draw_string_outline(font, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, 300, 12, 4, Color.BLACK)
	queued_order_overlay.draw_string(font, baseline, label, HORIZONTAL_ALIGNMENT_CENTER, 300, 12, tint)

# Command intent is UI, not world geometry. Keep it above all fog, including
# unexplored space, while limiting live entity targets to observed information.
func _draw_command_overlay_content(state: Dictionary) -> void:
	var viewport_bounds := Rect2(Vector2.ZERO, map_canvas.size)
	var gate_status: Dictionary = ECONOMY.regional_gate_status_ids(state, _me())
	REGIONAL_VIEW.draw(queued_order_overlay, state["map"], _screen_point, _fit() * camera.zoom, func(id: int) -> bool: return fog_state.discovered(state, _me(), "gates", id), state.get("regional_gate_deadlines", {}), float(state["elapsed"]), true, func(id: int) -> bool: return gate_status.has(id) or _fog_visible(state["map"]["gates"][id]["position"]), ECONOMY.CAMPAIGN_MISSION.blocked_gates(state), true, ECONOMY.REGIONAL_TRANSIT.public_gateway_activity(state), ECONOMY.REGIONAL_TRANSIT.public_hyperspace_trails(state))
	_draw_convoy_trail(state)
	var poses: Dictionary = {}
	var service_refs: Dictionary = {}
	var sensed_points: Dictionary = {}
	var all_refs: Dictionary = _frame_service_refs(state)
	if not selected_units.is_empty():
		poses = _ship_poses(state)
		for id in all_refs:
			var ref: Dictionary = all_refs[id]
			var own: bool = int(ref.get("owner", -1)) == _me()
			var visible: bool = poses.has(id) if ref.get("kind", "") == "ship" else _fog_visible(ref.get("position", Vector2.INF))
			if own or visible:
				service_refs[id] = ref
			elif ref.get("kind", "") == "ship" and not fog_state.observing and fog_state.is_sensor_contact(id):
				sensed_points[id] = _sensor_marker_point(state, ref["entity"])
	_draw_construction_preview(state)
	if pending_command == "trade_route":
		_draw_trade_route_preview(state)
	var hack_poses: Dictionary = _ship_poses(state)
	for lab in state["ships"]:
		if not lab.has("hack_target") or not hack_poses.has(int(lab["id"])):
			continue
		var origin: Vector2 = hack_poses[int(lab["id"])]["point"]
		var target_id: int = int(lab["hack_target"])
		var progress: float = clampf((float(state["elapsed"]) - float(lab["hack_started"])) / ECONOMY.HACK_DURATION, 0.0, 1.0)
		if hack_poses.has(target_id):
			var endpoint: Vector2 = hack_poses[target_id]["point"]
			queued_order_overlay.draw_line(origin, endpoint, Color(0.4, 0.9, 1.0, 0.45 + 0.35 * sin(visual_clock * 12.0)), 3.0, true)
			queued_order_overlay.draw_line(origin, endpoint, Color("#d7faff"), 1.0, true)
		var bar := Rect2(origin + Vector2(-18.0, -28.0), Vector2(36.0, 4.0))
		queued_order_overlay.draw_rect(bar, Color("#18262c"))
		queued_order_overlay.draw_rect(Rect2(bar.position, Vector2(bar.size.x * progress, bar.size.y)), Color("#65e6ff"))
	var wall_axes: Dictionary
	var wall_axes_ready: bool = false
	for site in state["ships"]:
		if int(site.get("owner", 0)) != _me() or not ECONOMY.is_static_structure(site) or ECONOMY.static_complete(site):
			continue
		var point: Vector2 = _screen_point(site["position"])
		var scale: float = _ship_scale() * HULL_ART.visual_scale(str(site["kind"]))
		if site["kind"] == "wall_segment" or viewport_bounds.grow(maxf(80.0, 80.0 * scale)).has_point(point):
			var axis := Vector2.UP
			if site["kind"] == "wall_node":
				if not wall_axes_ready:
					wall_axes = STRUCTURE_VIEW.wall_node_axes(state["ships"], hack_poses, _me())
					wall_axes_ready = true
				axis = STRUCTURE_VIEW.wall_node_direction(wall_axes, int(site["id"]))
			structure_view.draw_static_construction(queued_order_overlay, site, point, scale, HUD.ACCENT, axis)
	for ref in _selected_yards(state, true):
		var rally: Dictionary = state["planets"][ref.x]["yards"][ref.y].get("rally", {})
		if not rally.is_empty():
			var start: Vector2 = _screen_point(_building_world(state, ref, "shipyard"))
			var target: Vector2 = _screen_point(ECONOMY.rally_position(state, _me(), rally, all_refs))
			var rally_tint := Color("#ff605c")
			order_view.draw_command_line(queued_order_overlay, start, target, Color(rally_tint, 0.65))
			var pole_top: Vector2 = target + Vector2(0, -23)
			var flag := PackedVector2Array([pole_top, pole_top + Vector2(15, 0), pole_top + Vector2(10, 5), pole_top + Vector2(15, 10), pole_top + Vector2(0, 10)])
			queued_order_overlay.draw_line(target, pole_top, Color("#111b26"), 4.0, true)
			queued_order_overlay.draw_line(target, pole_top, rally_tint, 2.0, true)
			queued_order_overlay.draw_colored_polygon(flag, rally_tint)
			flag.append(flag[0])
			queued_order_overlay.draw_polyline(flag, Color("#111b26"), 1.0, true)
	for gate in state["ships"]:
		if gate.get("kind", "") != "warp_gate" or int(gate["owner"]) != _me():
			continue
		var target: Dictionary = all_refs.get(int(gate.get("warp_destination", -1)), {}).get("entity", {})
		if target.get("kind", "") == "warp_gate" and int(target["owner"]) == _me():
			queued_order_overlay.draw_line(_screen_point(gate["position"]), _screen_point(target["position"]), Color("#855bbf80"), 2.0, true)
	if not selected_units.is_empty():
		order_view.draw_ship_target_rings(state, poses, service_refs, selected_units, selected_ship_id)
	if selected_units.size() > 1:
		order_view.draw_group_formation_ghosts(state, viewport_bounds, selected_units)
	if not selected_units.is_empty():
		var order_graph: Dictionary = ECONOMY.military_graph(state)
		var drawn_sectors: Dictionary = {}
		for craft in state["ships"]:
			var id: int = int(craft["id"])
			if not selected_units.has(id) or not poses.has(id) or int(craft["owner"]) != _me():
				continue
			var start: Vector2 = poses[id]["point"]
			order_view.draw_single_command_line(state, order_graph, craft, start, poses, service_refs, sensed_points)
			var active_order: Dictionary = craft.get("unit_order", {})
			var order_tint: Color = order_view.order_color(craft, active_order)
			if craft.has("patrol_from"):
				var from: Vector2 = _screen_point(craft["patrol_start_point"])
				var to: Vector2 = _screen_point(craft["patrol_end_point"])
				if (craft.get("patrol_waypoints", []) as Array).is_empty():
					order_view.draw_command_line(queued_order_overlay, from, to, Color("#b880fa"))
				order_view.draw_formation_order_ghost(craft, active_order, viewport_bounds.grow(60.0 * maxf(0.42, _ship_scale())))
			elif craft.has("launch_rally") and not bool(craft.get("retreating", false)):
				var destination: Vector2 = _screen_point(ECONOMY.rally_position(state, _me(), craft["launch_rally"], all_refs))
				var rally_tint := Color("#ff605c")
				order_view.draw_command_route(order_graph, craft, start, destination, rally_tint)
				order_view.draw_destination_ghost(craft["kind"], destination, destination - start, rally_tint)
			elif active_order.get("kind", "") == "follow" and poses.has(int(active_order["target"])):
				var destination: Vector2 = poses[int(active_order["target"])]["point"]
				order_view.draw_command_route(order_graph, craft, start, destination, HUD.ACCENT)
			elif active_order.get("kind", "") == "colonize" and ECONOMY.unit_order_running(craft):
				var star: int = int(active_order["target"])
				if star >= 0 and star < state["planets"].size():
					var center: Vector2 = _screen_point(state["map"]["points"][star])
					queued_order_overlay.draw_arc(center, 4.5, 0.0, TAU, 20, Color(1.0, 1.0, 1.0, 0.65), 0.9, true)
			elif active_order.get("kind", "") in ["sector", "sector_entry"] and ECONOMY.unit_order_running(craft):
				order_view.draw_sector_target(order_graph, int(active_order["target"]), order_tint, drawn_sectors)
			elif active_order.get("kind", "") == "position" and ECONOMY.unit_order_running(craft):
				var endpoint: Vector2 = ECONOMY.unit_order_point(state, order_graph, craft, active_order)
				if endpoint.is_finite():
					var destination: Vector2 = _screen_point(endpoint)
					order_view.draw_destination_ghost(craft["kind"], destination, active_order.get("heading", destination - start), order_tint)
			elif craft.has("local_move_target") and not bool(craft.get("retreating", false)) and active_order.get("kind", "") not in ["attack", "follow", "repair", "deposit", "salvage", "mine", "warp_travel", "regional_gate"]:
				var destination: Vector2 = _screen_point(craft["local_move_target"])
				order_view.draw_destination_ghost(craft["kind"], destination, active_order.get("heading", destination - start), order_tint)
	if not selected_units.is_empty():
		# The queue renderer cheaply skips ships without queued/patrol legs.
		order_view.draw_queued_chains(queued_order_overlay, state, poses, service_refs, sensed_points, selected_units, viewport_bounds, _fog_visible)
	if formation_button != 0 and formation_mode != "guard":
		order_view.draw_formation_preview(state, formation_mode, formation_path, _formation_orders)
	_draw_guard_circle_overlay(state)
	if selecting_units and selection_start.distance_to(selection_end) > 5.0:
		var rect: Rect2 = Rect2(selection_start, selection_end - selection_start).abs()
		queued_order_overlay.draw_rect(rect, Color(HUD.ACCENT, 0.12))
		queued_order_overlay.draw_rect(rect, HUD.ACCENT, false, 1.0)

func _draw_guard_circle_overlay(state: Dictionary) -> void:
	if pending_command == "guard" and circle_drag_button != 0:
		var radius: float = circle_drag_center.distance_to(circle_drag_edge)
		var tint: Color = HUD.ACCENT if ECONOMY.guard_circle_valid(state, circle_drag_center, radius) else Color("#ff6666")
		_draw_world_circle(circle_drag_center, radius, tint, true)
	var entries: Array = _selected_ship_entries(state)
	if entries.is_empty() or entries.size() != selected_units.size():
		return
	var common: Dictionary = entries[0].get("unit_order", {})
	if common.get("kind", "") != "guard" or not common.has("radius"):
		return
	for ship in entries:
		var order: Dictionary = ship.get("unit_order", {})
		if int(ship["owner"]) != _me() or order.get("kind", "") != "guard" or order.get("point") != common["point"] or order.get("radius") != common["radius"]:
			return
	_draw_world_circle(common["point"], float(common["radius"]), HUD.ACCENT, false)

func _draw_world_circle(center: Vector2, radius: float, tint: Color, preview: bool) -> void:
	var point: Vector2 = _screen_point(center)
	var screen_radius: float = radius * _fit() * camera.zoom
	if screen_radius < 1.0:
		return
	if preview:
		queued_order_overlay.draw_circle(point, screen_radius, Color(tint, 0.07), true, -1.0, true)
	queued_order_overlay.draw_arc(point, screen_radius, 0.0, TAU, 128, Color(tint, 0.85), 1.5, true)

func _finish_guard_circle(point: Vector2, append: bool) -> void:
	circle_drag_button = 0
	var state: Dictionary = _state()
	var radius: float = circle_drag_center.distance_to(_world_point(point))
	if circle_drag_screen.distance_to(point) < 5.0:
		_execute_pending_command(point, append)
		return
	var graph: Dictionary = ECONOMY.military_graph(state)
	var node: int = ECONOMY.patrol_node(state, graph, _me(), circle_drag_center)
	var ids: Array[int] = []
	for craft in _selected_ship_entries(state):
		if _command_entry(craft) and craft["kind"] in ECONOMY.MILITARY_KINDS:
			ids.append(int(craft["id"]))
	if node >= 0 and ECONOMY.guard_circle_valid(state, circle_drag_center, radius):
		_issue_order(ids, {"kind": "guard", "target": node, "point": circle_drag_center, "radius": radius}, false)
		pending_command = ""
		_refresh_command_mode()

func _draw_construction_preview(state: Dictionary) -> void:
	if pending_command not in ["build_depot", "build_cannon", "build_wall", "station_cannon", "station_depot", "station_perimeter", "transform"] or _match_menu_open() or (is_instance_valid(codex) and codex.visible):
		return
	var mouse: Vector2 = map_canvas.get_local_mouse_position()
	if not _in_visible_playfield(mouse) or (notice_ui.contains_point(map_canvas.get_global_mouse_position()) or conquest_ui.notifications_contain(map_canvas.get_global_mouse_position())):
		return
	var point: Vector2 = _world_point(mouse)
	if pending_command == "transform":
		var site: Vector2 = ECONOMY.foundation_point(state, _star_hit(mouse, state), point)
		if site.is_finite():
			order_view.draw_destination_ghost("station", _screen_point(site), Vector2.UP, HUD.ACCENT, queued_order_overlay, true)
	elif pending_command == "station_perimeter":
		var perimeter: PackedVector2Array = ECONOMY.station_perimeter_points(state, selected)
		if not perimeter.is_empty():
			perimeter.append(perimeter[0])
			order_view.draw_wall_preview(perimeter, queued_order_overlay)
	elif pending_command in ["station_cannon", "station_depot"]:
		var valid: bool = ECONOMY.station_site_position_valid(state, _me(), selected, point)
		var kind: String = "defense_cannon" if pending_command == "station_cannon" else "resource_depot"
		order_view.draw_destination_ghost(kind, mouse, Vector2.UP, HUD.ACCENT if valid else Color.INDIAN_RED, queued_order_overlay, true)
	elif pending_command == "build_wall":
		var start: Vector2 = wall_drag_start if wall_drag_start.is_finite() else point
		var points: PackedVector2Array = ECONOMY.wall_preview_points(state, _me(), start, point)
		order_view.draw_wall_preview(points, queued_order_overlay)
	else:
		var kind: String = "resource_depot" if pending_command == "build_depot" else "defense_cannon"
		order_view.draw_destination_ghost(kind, mouse, Vector2.UP, HUD.ACCENT, queued_order_overlay, true)

func _draw_trade_route_preview(state: Dictionary) -> void:
	if _match_menu_open() or (is_instance_valid(codex) and codex.visible):
		return
	var mouse: Vector2 = map_canvas.get_local_mouse_position()
	if not _in_visible_playfield(mouse):
		return
	var target: int = _station_hit(mouse, state)
	if target < 0:
		return
	var owner_gc: int = 0
	var partner_gc: int = 0
	for craft in _selected_ship_entries(state):
		if _command_entry(craft):
			var quote: Dictionary = ECONOMY.trade_route_quote(state, craft, target)
			owner_gc += int(quote.get("owner_gc", 0))
			partner_gc += int(quote.get("partner_gc", 0))
	var text: String = "%d GC to you · %d GC to partner / round trip" % [owner_gc, partner_gc] if owner_gc > 0 else "Trade route unavailable"
	var font: Font = get_theme_default_font()
	var baseline := Vector2(clampf(mouse.x - 150.0, 0.0, maxf(0.0, map_canvas.size.x - 300.0)), maxf(16.0, mouse.y - 24.0))
	queued_order_overlay.draw_string_outline(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 300, 12, 4, Color.BLACK)
	queued_order_overlay.draw_string(font, baseline, text, HORIZONTAL_ALIGNMENT_CENTER, 300, 12, HUD.TEXT)

func _draw_fog() -> void:
	_begin_draw_projection()
	_draw_fog_content()
	_draw_projection_active = false

func _draw_fog_content() -> void:
	var scale: float = _fit() * camera.zoom
	var bounds := Rect2(Vector2.ZERO, map_canvas.size)
	if fog_state.texture != null:
		fog_state.draw(fog_overlay, bounds, Rect2(_screen_point(Vector2.ZERO), _map_size() * scale), _map_size())
	var state: Dictionary = _state()
	if state.is_empty():
		return
	var poses: Dictionary = _ship_poses(state)
	var selected_ids: Dictionary = {}
	for id in selected_units:
		selected_ids[id] = true
	if selected_ship_id >= 0:
		selected_ids[selected_ship_id] = true
	for ship in state["ships"]:
		var id: int = int(ship["id"])
		var owner: int = int(ship["owner"])
		if selected_ids.size() == 1 and selected_ids.has(id) and owner == _me() and ship["kind"] in ECONOMY.SHIP_KINDS and poses.has(id):
			var radius: float = ECONOMY.hull_sensor_radius(state, ship) * scale
			var center: Vector2 = poses[id]["point"]
			if radius >= 3.0 and bounds.grow(radius).has_point(center):
				var origin: Vector2 = ship["position"]
				var nearby := MAP.nebulae_near(state["map"], origin, radius / scale)
				# Sample at fixed screen-space spacing; bound work at extreme zoom.
				var dots: int = clampi(ceili(TAU * radius / 9.0), 12, 2048)
				for i in range(dots):
					var dot: Vector2 = center + Vector2.from_angle(TAU * float(i) / float(dots)) * radius
					if bounds.grow(2.0).has_point(dot) and MAP.nebula_clear_line(nearby, origin, origin + (dot - center) / scale, {}):
						fog_overlay.draw_circle(dot, 1.25, Color(0.30, 0.85, 0.90, 0.82), true, -1.0, true)
		if not fog_state.observing and not poses.has(id) and fog_state.is_sensor_contact(id):
			var point: Vector2 = _sensor_marker_point(state, ship)
			if bounds.has_point(point):
				fog_overlay.draw_circle(point, 3.0, _overview_flag_color(owner), true, -1.0, true)

func _sensor_marker_point(state: Dictionary, ship: Dictionary) -> Vector2:
	return _screen_point(ship_motion.world_position(ship, state["map"]["points"], session))

func _draw_rock_selection(canvas: Control, rock: Dictionary, scale: float, position: Vector2) -> void:
	var radius: float = maxf(4.0, float(rock["radius"]) * scale * sqrt(MAP.asteroid_size_fraction(rock)) + 3.0)
	canvas.draw_arc(_screen_point(position), radius, 0.0, TAU, 24, Color(HUD.ACCENT, 0.70), 0.8, true)

# Names are static generated map geography, not live tactical information.
func _ship_visible(state: Dictionary, ship: Dictionary) -> bool:
	if ECONOMY.REGIONAL_TRANSIT.in_hyperspace(ship):
		return int(ship["owner"]) == _me()
	if fog_state.revealed or not state.get("match_result", {}).is_empty() or state.get("eliminated", []).has(_me()):
		return true
	var team: int = ECONOMY.combat_group(state, _me())
	if ECONOMY.shares_group_vision(state, team, ECONOMY.combat_group(state, int(ship["owner"]))):
		return true
	return _fog_visible(ship.get("position", Vector2.INF)) and ECONOMY.ship_visible_to_team(state, ship, team)

func _selected_ship(state: Dictionary) -> Dictionary:
	if selected_ship_id < 0:
		return {}
	for ship in state.get("ships", []):
		if int(ship["id"]) == selected_ship_id and _ship_visible(state, ship):
			return ship
	return {}

# Keep a bound callable for the tactical alert tracker.
func _ship_kind_name(kind: String) -> String:
	return UI_TEXT.ship_kind_name(kind)

func _build_field_command_card(parent: Container) -> void:
	field_command_grid = command_card_ui.create_grid(parent)
	# Keep the bottom row for persistent modes, as on ship cards.
	while field_command_grid.get_child_count() < 12:
		command_card_ui.add_spacer(field_command_grid)
	for key in ["enabled", "Metals", "Crystals"]:
		var slot: Control = command_card_ui.add_spacer(field_command_grid)
		var button := Button.new()
		slot.add_child(button)
		var caption: String = "Mining" if key == "enabled" else key
		var art: Texture2D = command_card_ui.icon("auto_mine") if key == "enabled" else HUD.resource_icon(key, 32)
		command_card_ui.set_face(button, caption, art)
		button.custom_minimum_size = Vector2.ZERO
		button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		button.toggle_mode = true
		button.pressed.connect(_toggle_field_command.bind(key))
		button.gui_input.connect(_field_toggle_input.bind(key, button))
		button.set_meta("mode_border", command_card_ui.add_outline(button, Color(HUD.ACCENT, 0.85)))
		field_commands[key] = button
		hotkeys.register(button, "field_" + key)
	command_card_ui.fill_grid(field_command_grid)
	field_command_grid.hide()

func _field_toggle_input(event: InputEvent, key: String, button: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not button.disabled:
		_toggle_field_command(key)
		button.accept_event()

func _toggle_field_command(key: String) -> void:
	var state: Dictionary = _state()
	if str(session.get("phase")) != "match" or state.is_empty() or selected_field < 0 or selected_rock >= 0 or not fog_state.discovered(state, _me(), "fields", selected_field):
		return
	var policy: Dictionary = ECONOMY.mining_policy(state, _me(), selected_field).duplicate()
	var special: bool = bool(state["map"]["fields"][selected_field].get("antimatter", false))
	if key != "enabled" and (special or not bool(policy["enabled"])):
		return
	policy[key] = not bool(policy[key])
	session.call("request_mining_policy", selected_field, bool(policy["enabled"]), bool(policy["Metals"]), bool(policy["Crystals"]))

func _refresh_field_commands(state: Dictionary, special: bool) -> void:
	var policy: Dictionary = ECONOMY.mining_policy(state, _me(), selected_field)
	for key in field_commands:
		var button: Button = field_commands[key]
		var enabled: bool = bool(policy[key])
		button.visible = key == "enabled" or not special
		button.disabled = str(session.get("phase")) != "match" or (key != "enabled" and not bool(policy["enabled"]))
		button.set_pressed_no_signal(enabled)
		var border: Control = button.get_meta("mode_border")
		border.visible = enabled and not button.disabled
		border.queue_redraw()
		var caption: String = "Mining" if key == "enabled" else key
		var hint: String = str(button.get_meta("hotkey", ""))
		var detail: String = "Allow automatic mining in this field." if key == "enabled" else "Allow Harvesters to mine " + key + " here."
		command_card_ui.set_hint(button, "%s · %s\n%s\nClick to toggle [%s]" % [caption, "On" if enabled else "Off", detail, hint])

func _command_icon(path: String, pixels: int = 32) -> Texture2D:
	return HUD.command_icon(path, pixels)

func _command_slot(id: String, hint: String, action: Callable, existing_slot: Control = null) -> Button:
	var button := CostButton.new()
	command_card_ui.register_info(button, hint)
	button.expand_icon = true
	button.add_theme_constant_override("icon_max_width", 32)
	button.focus_mode = Control.FOCUS_NONE
	button.icon = command_card_ui.icon({"auto_repair": "repair", "trade_route": "trade", "deliver_farm": "unload"}.get(id, id))
	button.icon_alignment = HORIZONTAL_ALIGNMENT_CENTER
	command_card_ui.set_hint(button, hint + "\n" + UI_COMMAND_DETAILS.get(id, ""))
	button.toggle_mode = true
	button.pressed.connect(action)
	var slot: Control = existing_slot if existing_slot != null else command_card_ui.add_spacer(command_card)
	slot.add_child(button)
	button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	command_buttons[id] = button
	button.set_meta("active_border", command_card_ui.add_outline(button, Color("#7de4ff")))
	var binding: String = "fleet_auto_trade" if id == "trade_route" else "fleet_" + id
	if COMMAND_HOTKEYS.DEFINITIONS.has(binding):
		hotkeys.register(button, binding)
	return button

func _build_command_card(parent: VBoxContainer) -> void:
	command_card = command_card_ui.create_grid(parent)
	_command_slot("move", "Move", _arm_command.bind("move"))
	_command_slot("stop", "Stop", _stop_selected)
	hold_button = _command_slot("hold", "Hold Position", _hold_selected)
	_command_slot("patrol", "Patrol", _arm_command.bind("patrol"))
	_command_slot("attack", "Attack Move", _arm_command.bind("attack"))
	_command_slot("load", "Load Cargo", _arm_command.bind("load"))
	unload_button = _command_slot("unload", "Drop Cargo", _arm_command.bind("unload"))
	_command_slot("repair", "Repair target", _arm_command.bind("repair"))
	_command_slot("deliver_farm", "Deliver cargo to nearest station", _deliver_farm_selected)
	var stance: Button = _command_slot("stance", "Defensive stance", _toggle_autocast.bind("aggressive"), command_card.get_child(8))
	stance.set_meta("stance_art", command_card_ui.set_face(stance, "Defensive", command_card_ui.icon("hold")))
	stance.hide()
	_command_slot("trade_route", "Trade Route", _arm_command.bind("trade_route"))
	for id in ["collect", "auto_farm", "auto_repair", "auto_mine", "auto_salvage", "reserved", "auto_explore", "auto_mine_crystal", "auto_logistics"]:
		if id in ["collect", "auto_farm", "reserved"]:
			command_card_ui.add_spacer(command_card)
			continue
		if id == "auto_explore":
			command_card_ui.fill_grid(command_card)
			_command_slot("guard", "Guard · defend a point or area, or escort a ship", _arm_command.bind("guard"))
			_command_slot("transform", "Transform into Space Station", _transform_selected)
			_command_slot(id, "Explore", _explore_selected).toggle_mode = false
			continue
		var mode: String = AUTOCAST_SLOTS[id]
		var title_text: String = _autocast_title(mode)
		var action: Callable = _arm_command.bind("collect") if mode == "collect" else _toggle_autocast.bind(mode)
		var button: Button = _command_slot(id, title_text, action, command_card.get_child(9) if mode == "mine_crystal" else null)
		if mode in ["mine_metal", "mine_crystal"]:
			button.icon = HUD.resource_icon("Metals" if mode == "mine_metal" else "Crystals", 32)
		button.gui_input.connect(_autocast_input.bind(mode, button))
		var mask := Control.new()
		mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
		button.add_child(mask)
		mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		mask.draw.connect(_draw_autocast_cooldown.bind(mask, button))
		button.set_meta("cooldown_mask", mask)
		button.set_meta("auto_border", command_card_ui.add_outline(button, HUD.ACCENT, func() -> float: return visual_clock))

	# Science vessels cannot load cargo; Scan shares that existing slot.
	var hack: Button = _command_slot("scan", "Hack · take control of a hostile ship", _arm_command.bind("scan"), command_card.get_child(5))
	hack.gui_input.connect(_autocast_input.bind("scan", hack))
	var hack_mask := Control.new()
	hack_mask.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hack.add_child(hack_mask)
	hack_mask.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hack_mask.draw.connect(_draw_autocast_cooldown.bind(hack_mask, hack))
	hack.set_meta("cooldown_mask", hack_mask)
	hack.set_meta("auto_border", command_card_ui.add_outline(hack, HUD.ACCENT, func() -> float: return visual_clock))
	hack.hide()
	var boost: Button = _command_slot("engine_boost", "Engine Boost · Speed up nearby allies", _campaign_ability_selected.bind("engine_boost"), command_card.get_child(5))
	command_card_ui.set_face(boost, "Engine\nBoost", command_card_ui.icon("move"))
	boost.toggle_mode = false
	boost.hide()
	var missile: Button = _command_slot("relic_missile", "Missile · Fires at a pirate in range", _campaign_ability_selected.bind("relic_missile"), command_card.get_child(6))
	command_card_ui.set_face(missile, "Missile", command_card_ui.icon("relic_missile"))
	missile.toggle_mode = false
	missile.hide()
	var build: Button = _command_slot("build", "Build static structures", _constructor_card_to.bind(true), command_card.get_child(12))
	command_card_ui.set_face(build, "Build", command_card_ui.icon("build"))
	build.hide()
	_command_slot("cancel_site", "Cancel unfinished construction", _arm_command.bind("cancel_site"), command_card.get_child(8)).hide()
	_command_slot("upgrade_cannon", "Upgrade completed Defensive Laser", _arm_command.bind("upgrade_cannon"), command_card.get_child(7)).hide()
	var warp: Button = _command_slot("warp_build", "Deploy Warp Gate", _warp_build_selected)
	command_card_ui.set_face(warp, "Warp\nGate", command_card_ui.icon("transform"))
	warp.hide()
	warp.get_parent().hide()
	var disband: Button = _command_slot("disband", "Disband selected owned ships · they leave with their cargo and crew and become pirates. No refund.", _disband_selected, command_card.get_child(13))
	_disband_icon = command_card_ui.set_face(disband, "Disband", command_card_ui.icon("disband"))
	command_card_ui.set_hint(disband, "Disband selected owned ships · they leave with their cargo and crew and become pirates. No refund.")
	disband.toggle_mode = false
	disband.hide()
	constructor_build_grid = command_card_ui.create_grid(parent)
	for entry in [["build_depot", "Resource\nDepot", "Build Resource Depot · 600 Metals, 40 Crystals"], ["build_cannon", "Defensive\nLaser", "Build Defensive Laser · 500 Metals, 60 Crystals"], ["build_wall", "Wall", "Build Wall · click node or drag a connected chain"]]:
		var id: String = entry[0]
		var button: Button = _command_slot(id, entry[2], _arm_command.bind(id), command_card_ui.add_spacer(constructor_build_grid))
		command_card_ui.set_face(button, entry[1], command_card_ui.icon(id))
	while constructor_build_grid.get_child_count() < 15:
		command_card_ui.add_spacer(constructor_build_grid)
	_station_button(constructor_build_grid, "Return", "return", _constructor_card_to.bind(false))
	constructor_build_grid.hide()

func _constructor_card_to(_open: bool) -> void:
	constructor_build_open = false
	pending_command = ""
	wall_drag_start = Vector2.INF
	wall_drag_end = Vector2.INF
	command_card.visible = not command_kind.is_empty() and not constructor_build_open
	constructor_build_grid.visible = constructor_build_open
	_refresh_command_mode()

func _autocast_title(mode: String) -> String:
	match mode:
		"mine_metal": return "Auto-Mine Metal"
		"mine_crystal": return "Auto-Mine Crystal"
		"scan": return "Hack"
	return "Auto-" + mode.capitalize()

func _autocast_units(state: Dictionary, mode: String) -> Array:
	var units: Array = []
	for ship in _selected_ship_entries(state):
		if _command_entry(ship) and ECONOMY.supports_autocast(ship, mode):
			units.append(ship)
	return units

func _toggle_autocast(mode: String) -> void:
	var units: Array = _autocast_units(_state(), mode)
	if units.is_empty():
		return
	var all_on: bool = units.all(func(ship: Dictionary) -> bool: return ECONOMY.autocast_enabled(ship, mode))
	var ids: Array = units.map(func(ship: Dictionary) -> int: return int(ship["id"]))
	session.call("request_autocast", ids, mode, not all_on)

func _explore_selected() -> void:
	pending_command = ""
	var ids: Array = _autocast_units(_state(), "explore").map(func(ship: Dictionary) -> int: return int(ship["id"]))
	_issue_order(ids, {"kind": "explore"})
	_refresh_command_mode()

func _autocast_input(event: InputEvent, mode: String, button: Button) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not button.disabled:
		_toggle_autocast(mode)
		button.accept_event()

func _draw_autocast_cooldown(mask: Control, button: Button) -> void:
	var fraction: float = clampf(float(mask.get_meta("fraction", 0.0)), 0.0, 1.0)
	if fraction <= 0.0 or mask.size.x <= 0.0 or mask.size.y <= 0.0:
		return
	var bevel := HUD.button_bevel(button)
	var shade := Color(0.0, 0.0, 0.0, 0.65)
	if bevel.size() < 3:
		return
	if fraction >= 0.9999:
		mask.draw_colored_polygon(bevel, shade)
		return
	var center: Vector2 = mask.size * 0.5
	# Extend the clockwise wipe beyond the bevel, then clip it to the face.
	var polygon := PackedVector2Array([center])
	var segments: int = maxi(2, ceili(fraction * 96.0))
	for i in range(segments + 1):
		var angle: float = -PI * 0.5 + TAU * (1.0 - fraction + fraction * float(i) / float(segments))
		polygon.append(center + Vector2.from_angle(angle) * mask.size.length())
	for section in Geometry2D.intersect_polygons(polygon, bevel):
		mask.draw_colored_polygon(section, shade)

func _refresh_autocast_cards() -> void:
	var state: Dictionary = _state()
	if command_buttons.has("stance"):
		var stance: Button = command_buttons["stance"]
		var units: Array = _autocast_units(state, "aggressive")
		var aggressive_count: int = 0
		for ship in units:
			aggressive_count += int(ECONOMY.autocast_enabled(ship, "aggressive"))
		var aggressive: bool = not units.is_empty() and aggressive_count == units.size()
		var mixed: bool = aggressive_count > 0 and not aggressive
		stance.visible = not units.is_empty()
		stance.disabled = units.is_empty()
		stance.set_pressed_no_signal(aggressive)
		var caption: Label = stance.get_meta("caption")
		caption.text = "Mixed" if mixed else ("Aggressive" if aggressive else "Defensive")
		var art: TextureRect = stance.get_meta("stance_art")
		art.texture = command_card_ui.icon("attack" if aggressive else "hold")
		command_card_ui.set_hint(stance, caption.text + " stance · click to switch\n" + UI_COMMAND_DETAILS["stance"])
	var guard: Button = command_buttons["guard"]
	guard.disabled = not _selected_ship_entries(state).any(func(craft: Dictionary) -> bool: return _command_entry(craft) and craft["kind"] in ECONOMY.MILITARY_KINDS)
	for id in AUTOCAST_SLOTS:
		if not command_buttons.has(id):
			continue
		var button: Button = command_buttons[id]
		var mode: String = AUTOCAST_SLOTS[id]
		var units: Array = _autocast_units(state, mode)
		var enabled_count: int = 0
		var remaining: float = ECONOMY.SCAN_COOLDOWN if mode == "scan" and not units.is_empty() else 0.0
		for ship in units:
			if ECONOMY.autocast_enabled(ship, mode):
				enabled_count += 1
				if mode != "scan":
					remaining = maxf(remaining, ECONOMY.autocast_remaining(state, ship, mode))
			if mode == "scan":
				remaining = minf(remaining, ECONOMY.autocast_remaining(state, ship, mode))
		button.visible = not units.is_empty()
		button.disabled = units.is_empty()
		button.set_pressed_no_signal(enabled_count > 0 or (mode == "scan" and pending_command == "scan"))
		var border: Control = button.get_meta("auto_border")
		border.visible = enabled_count > 0
		border.queue_redraw()
		var mask: Control = button.get_meta("cooldown_mask")
		var duration: float = ECONOMY.autocast_duration(mode)
		mask.set_meta("cooldown_end", float(state.get("elapsed", 0.0)) + remaining if remaining > 0.0 else -1.0)
		mask.set_meta("cooldown_duration", duration)
		var title_text: String = _autocast_title(mode)
		var status: String = "Off" if enabled_count == 0 else ("On" if enabled_count == units.size() else "%d/%d on" % [enabled_count, units.size()])
		var speed: float = maxf(1.0, float(state.get("time_speed", 1)))
		if remaining > ECONOMY.EPS:
			status += " · %.1f s remaining%s" % [remaining / speed, " (paused)" if int(state.get("time_speed", 1)) == 0 else ""]
		var shortcut: String = str(button.get_meta("hotkey", ""))
		command_card_ui.set_hint(button, "%s · %s\nToggle [%s]" % [title_text, status, shortcut])
		if duration > 0.0:
			command_card_ui.set_hint(button, command_card_ui.hint(button) + "\nCooldown: %.1f s" % duration)
		if mode in ["mine_metal", "mine_crystal", "salvage", "repair", "trade", "logistics", "research"]:
			command_card_ui.set_hint(button, command_card_ui.hint(button) + "\n" + UI_COMMAND_DETAILS.get(id, ""))
		if mode == "scan":
			command_card_ui.set_hint(button, "Hack · Auto: %s\n[%s] Select hostile ship · Right-click: Auto\n%.0f s takeover · %.0f s cooldown · One Disruptor per target" % [status, shortcut, ECONOMY.HACK_DURATION, duration])
		elif mode == "retreat":
			command_card_ui.set_hint(button, command_card_ui.hint(button) + "\nRetreat at %.0f%% HP; resume after repair." % (100.0 * ECONOMY.AUTO_REPAIR_HP_FRACTION))

# Focus selects a layout only. All availability and dispatch use the full
# owned selection, independently of the active card.
func _layout_fleet_card(state: Dictionary) -> void:
	var slots: Dictionary = COMMAND_HOTKEYS.fleet_slots(command_kind, false, state.get("objectives", {}).get(_me(), {}).get("rewards", []).has("warp_gate"))
	if command_kind == "ship" and state.get("map", {}).has("campaign_narrows"):
		for id in slots.keys():
			if id not in ["move", "stop", "hold", "patrol"]:
				slots.erase(id)
	var pilot: Dictionary = _selected_marcus(state)
	if not pilot.is_empty():
		slots.erase("disband")
	if not pilot.is_empty() and command_kind == pilot["kind"] and (command_kind == "fighter" or ECONOMY.engine_boost_available(state, pilot)):
		slots["engine_boost"] = 5
		var boost: Button = command_buttons["engine_boost"]
		boost.disabled = not ECONOMY.engine_boost_available(state, pilot)
		var boost_hint: String = "Engine Boost · Speed up nearby allies for %.0f s" % ECONOMY.CAMPAIGN_MISSION.BOOST_DURATION
		if command_kind == "scout":
			boost_hint += " and resume"
		else:
			boost_hint += _campaign_cooldown_hint(state, pilot, "engine_boost")
		command_card_ui.set_hint(boost, boost_hint)
		if command_kind == "fighter":
			slots["relic_missile"] = 6
			var missile: Button = command_buttons["relic_missile"]
			var ammo: int = int(pilot.get("relic_missiles", 0))
			var caption: Label = missile.get_meta("caption")
			caption.text = "Missile %d/%d" % [ammo, ECONOMY.CAMPAIGN_MISSION.MISSILE_CAPACITY]
			missile.disabled = ECONOMY.relic_missile_target(state, pilot) < 0
			var hint: String = "Missile · Fires at your target or nearest pirate in range"
			if ammo == 0:
				hint = "Return to Ash Reach to rearm" if state["map"].has("campaign_narrows") else "Return to Meridian to rearm"
			else:
				hint += _campaign_cooldown_hint(state, pilot, "relic_missile")
			command_card_ui.set_hint(missile, hint)
	for index in range(command_card.get_child_count()):
		command_card.get_child(index).visible = index < 16
	for id in command_buttons:
		var button: Button = command_buttons[id]
		if button.get_parent().get_parent() != command_card:
			continue # Constructor submenu has its own fixed layout.
		button.visible = slots.has(id) and (ECONOMY.campaign_allows(state, _me(), "combat") or id in ["move", "stop", "hold", "auto_explore", "engine_boost"])
		if button.visible:
			var slot: Control = command_card.get_child(int(slots[id]))
			if button.get_parent() != slot:
				button.reparent(slot, false)
				button.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

func _campaign_cooldown_hint(state: Dictionary, pilot: Dictionary, ability: String) -> String:
	if ECONOMY.hull_in_nebula(state, pilot):
		return " · Disabled in nebula"
	var remaining: float = ECONOMY.campaign_ability_remaining(state, pilot, ability)
	return " · %ds" % ceili(remaining) if remaining > ECONOMY.EPS else ""

func _selected_marcus(state: Dictionary) -> Dictionary:
	for ship in _selected_ship_entries(state):
		if _command_entry(ship) and ship.get("campaign_unit", "") in ["scout_marcus", "fighter_marcus"]:
			return ship
	return {}

func _campaign_ability_selected(ability: String) -> void:
	var pilot: Dictionary = _selected_marcus(_state())
	if not pilot.is_empty():
		session.request_unit_orders([{"ids": [pilot["id"]], "order": {"kind": ability}}])

func _arm_command(mode: String) -> void:
	if mode == "scan" and not _autocast_units(_state(), "scan").any(func(craft: Dictionary) -> bool: return ECONOMY.science_scan_ready(_state(), craft)):
		return
	circle_drag_button = 0
	wall_drag_start = Vector2.INF
	wall_drag_end = Vector2.INF
	pending_command = mode if pending_command != mode else ""
	_refresh_command_mode()

func _active_command(ship: Dictionary) -> String:
	if bool(ship.get("retreating", false)):
		return ""
	if bool(ship.get("holding", false)):
		return "hold"
	if ECONOMY.autocast_enabled(ship, "explore"):
		return "auto_explore"
	if not ECONOMY.unit_order_running(ship):
		return ""
	var order: Dictionary = ship.get("unit_order", {})
	match str(order.get("kind", "")):
		"direct_control": return "direct_control"
		"guard": return "guard"
		"follow": return "guard" if bool(order.get("guard", false)) else "move"
		"position", "sector", "sector_entry": return "move" if bool(order.get("move_only", false)) else "attack"
		"attack": return "attack"
		"patrol": return "patrol"
		"found_station": return "transform"
		"trade_route": return "trade_route"
		"repair": return "repair"
		"deposit", "drop", "unload": return "unload"
		"salvage": return "load"
		"collect": return "collect"
		"mine": return "auto_mine"
	return ""

func _refresh_command_mode() -> void:
	if not is_instance_valid(command_card):
		return
	var active: Dictionary = {}
	for ship in _selected_ship_entries(_state()):
		if _command_entry(ship):
			var command: String = _active_command(ship)
			if not command.is_empty():
				active[command] = true
	for id in command_buttons:
		var button: Button = command_buttons[id]
		if button.toggle_mode:
			button.set_pressed_no_signal(id == pending_command or active.has(id) or (id == "direct_control" and direct_control_id >= 0))
		var border: Control = button.get_meta("active_border")
		border.visible = active.has(id)
		border.queue_redraw()
	_refresh_autocast_cards()
	var explore: Button = command_buttons["auto_explore"]
	explore.disabled = _autocast_units(_state(), "explore").is_empty()
	_layout_fleet_card(_state())
	var disband: Button = command_buttons["disband"]
	if not _disband_confirmation.is_empty() and (not disband.is_visible_in_tree() or not pending_command.is_empty() or _disband_confirmation != _selected_owned_units(_state(), true)):
		_set_disband_confirmation([])
	if hotkeys.mode == "Grid":
		hotkeys.sync_bindings(command_card_ui)
	if direct_control_id >= 0:
		for id in command_buttons:
			if id != "direct_control":
				command_buttons[id].hide()
	if is_instance_valid(yard_command_card):
		yard_commands["rally"].set_pressed_no_signal(pending_command == "rally")
	map_canvas.mouse_default_cursor_shape = Control.CURSOR_CROSS if not pending_command.is_empty() or direct_control_id >= 0 else Control.CURSOR_ARROW

# Shelved player feature: no command card or hotkey entry point.
# Retain the client pilot and authority implementation for future use.
func _toggle_direct_control() -> void:
	if direct_control_id >= 0:
		_exit_direct_control()
		return
	var ship: Dictionary = _selected_ship(_state())
	if ship.is_empty() or selected_units.size() > 1 or not _is_commandable_ship(ship) or not ship["kind"] in ECONOMY.SHIP_KINDS:
		return
	direct_control_id = int(ship["id"])
	direct_control_started_ms = Time.get_ticks_msec()
	direct_control_confirmed = false
	direct_input_elapsed = 0.1
	direct_fire_held = false
	direct_fire_pending = false
	pending_command = ""
	formation_button = 0
	selecting_units = false
	drag_button = 0
	camera.following = true
	_issue_order([direct_control_id], {"kind": "direct_control"})
	_refresh()

func _exit_direct_control(send_stop: bool = true) -> void:
	var id: int = direct_control_id
	direct_control_id = -1
	direct_control_confirmed = false
	direct_fire_held = false
	direct_fire_pending = false
	if send_stop and id >= 0:
		session.call("request_direct_input", id, Vector3.ZERO, Vector2.ZERO, false)
		_issue_order([id], {"kind": "stop"})
	_refresh()

func _update_direct_control(state: Dictionary, poses: Dictionary, delta: float) -> void:
	if direct_control_id < 0:
		return
	if selected_ship_id != direct_control_id or selected_units.size() > 1:
		_exit_direct_control()
		return
	if not poses.has(direct_control_id):
		_exit_direct_control(false)
		return
	camera.following = true
	_center_world(poses[direct_control_id]["world"])
	direct_input_elapsed += delta
	if direct_input_elapsed < 0.1:
		return
	direct_input_elapsed = 0.0
	var ship: Dictionary = _selected_ship(state)
	if ship.is_empty() or not _is_commandable_ship(ship):
		_exit_direct_control(false)
		return
	if ECONOMY.direct_control_active(ship):
		direct_control_confirmed = true
	elif direct_control_confirmed:
		_exit_direct_control(false)
		return
	elif Time.get_ticks_msec() - direct_control_started_ms > 2000:
		_exit_direct_control()
		return
	var controls := Vector3.ZERO
	var focus: Control = get_viewport().gui_get_focus_owner()
	var enabled: bool = get_window().has_focus() and not notice_ui.is_open() and not _dev_console_modal_open() and not empire_ui.war_confirmation_visible() and not (focus is LineEdit or focus is TextEdit)
	if enabled and not Input.is_physical_key_pressed(KEY_CTRL):
		controls.x = float(Input.is_physical_key_pressed(KEY_E)) - float(Input.is_physical_key_pressed(KEY_Q))
		controls.y = float(Input.is_physical_key_pressed(KEY_W)) - float(Input.is_physical_key_pressed(KEY_S))
		controls.z = float(Input.is_physical_key_pressed(KEY_D)) - float(Input.is_physical_key_pressed(KEY_A))
	else:
		direct_fire_held = false
		direct_fire_pending = false
	direct_fire_held = direct_fire_held and Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
	var cursor: Vector2 = map_canvas.get_local_mouse_position()
	var aim: Vector2 = direct_click_aim if direct_fire_pending else _world_point(cursor)
	var fire: bool = enabled and (direct_fire_pending or (direct_fire_held and Rect2(Vector2.ZERO, map_canvas.size).has_point(cursor)))
	session.call("request_direct_input", direct_control_id, controls, aim, fire)
	direct_fire_pending = false

func _disband_selected() -> void:
	var owned: Array[int] = _selected_owned_units(_state(), true)
	for craft in _state().get("ships", []):
		if owned.has(int(craft["id"])) and not ECONOMY.campaign_unit_disbandable(craft):
			_set_disband_confirmation([])
			return
	if owned.is_empty():
		_set_disband_confirmation([])
		return
	pending_command = ""
	if _disband_confirmation != owned:
		_set_disband_confirmation(owned)
		_refresh_command_mode()
		return
	_set_disband_confirmation([])
	sound_mixer.play_cue("order")
	_voice_disband(owned)
	session.call("request_disband", owned)
	_refresh_command_mode()

func _set_disband_confirmation(ids: Array[int]) -> void:
	if _disband_confirmation == ids:
		return
	_disband_confirmation = ids
	var button: Button = command_buttons["disband"]
	var caption: Label = button.get_meta("caption")
	var confirming: bool = not ids.is_empty()
	caption.text = "Confirm\nDisband" if confirming else "Disband"
	_disband_icon.visible = not confirming
	caption.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	caption.size_flags_vertical = Control.SIZE_EXPAND_FILL if confirming else Control.SIZE_FILL
	caption.add_theme_constant_override("line_spacing", -3 if confirming else 0)
	_fit_command_caption(caption, button.size.x)

func _fit_command_caption(caption: Label, slot_width: float) -> void:
	var lines := caption.text.split("\n")
	var font_size := 11
	while font_size > 8:
		var fits := true
		for line in lines:
			if HUD.BODY_FONT.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x > slot_width - 4.0:
				fits = false
				break
		if fits:
			break
		font_size -= 1
	caption.add_theme_font_size_override("font_size", font_size)

func _stop_selected() -> void:
	pending_command = ""
	var owned: Array[int] = _selected_owned_units(_state(), true)
	if not owned.is_empty():
		_issue_order(owned, {"kind": "stop"}, Input.is_key_pressed(KEY_SHIFT))
	_refresh_command_mode()

func _issue_order(ids: Array, order: Dictionary, append: bool = false) -> void:
	if not ids.is_empty():
		sound_mixer.play_cue("order")
		_voice_order([{"ids": ids, "order": order}], append)
		session.call("request_unit_orders", [{"ids": ids, "order": order}], append)

func _execute_pending_command(point: Vector2, append: bool = false, minimap_hint: Dictionary = {}) -> void:
	var mode: String = pending_command
	pending_command = ""
	_refresh_command_mode()
	if mode == "transform":
		var state: Dictionary = _state()
		var anchor: int = _star_hit(point, state) if minimap_hint.is_empty() else int(minimap_hint.get("star", -1))
		var site: Vector2 = ECONOMY.foundation_point(state, anchor, minimap_hint.get("world", _world_point(point)))
		if not site.is_finite():
			notice_ui.post_action_error("Cannot found station here.")
			return
		var ids: Array[int] = []
		for craft in _selected_ship_entries(state):
			if _can_target_foundation(craft):
				ids.append(int(craft["id"]))
		_issue_order(ids, {"kind": "found_station", "target": anchor, "point": site})
	elif mode == "trade_route":
		var state: Dictionary = _state()
		var target: int = _station_hit(point, state) if minimap_hint.is_empty() else int(minimap_hint.get("station", -1))
		var ids: Array[int] = []
		for craft in _selected_ship_entries(state):
			if _command_entry(craft) and not ECONOMY.trade_route_quote(state, craft, target).is_empty():
				ids.append(int(craft["id"]))
		if ids.is_empty():
			notice_ui.post_action_error("No eligible trade route to this station.")
		else:
			_issue_order(ids, {"kind": "trade_route", "target": target})
	elif mode in ["station_cannon", "station_depot"]:
		var world: Vector2 = minimap_hint.get("world", _world_point(point))
		if ECONOMY.station_site_position_valid(_state(), _me(), selected, world):
			session.call("request_operation", selected, mode, "%.6f:%.6f" % [world.x, world.y])
		pending_command = mode
		_refresh_command_mode()
	elif mode == "station_perimeter":
		session.call("request_operation", selected, mode, "")
	elif mode in ["station_cancel", "station_upgrade_cannon"]:
		var target: int = _entity_hit(_state(), point) if minimap_hint.is_empty() else int(minimap_hint["entity"])
		if target >= 0:
			session.call("request_operation", selected, mode, str(target))
	elif mode == "rally":
		_set_rally_at(point, minimap_hint, Input.is_key_pressed(KEY_ALT))
	elif mode == "load":
		var state: Dictionary = _state()
		var target: int = _entity_hit(state, point) if minimap_hint.is_empty() else int(minimap_hint["entity"])
		var depot: Dictionary = ECONOMY.service_targets(state, target).get(target, {}).get("entity", {})
		if depot.get("kind", "") == "resource_depot" and ECONOMY.static_complete(depot):
			var loaders: Array[int] = []
			for craft in _selected_ship_entries(state):
				if _command_entry(craft) and craft["kind"] in ["ship", "construction_ship"] and ECONOMY.cargo_free(craft) > ECONOMY.EPS:
					loaders.append(int(craft["id"]))
			_issue_order(loaders, {"kind": "load_depot", "target": target}, false)
	elif mode == "guard":
		var state: Dictionary = _state()
		var graph: Dictionary = ECONOMY.military_graph(state)
		var world: Vector2 = minimap_hint.get("world", _world_point(point))
		var node: int = ECONOMY.patrol_node(state, graph, _me(), world)
		var ids: Array[int] = []
		for craft in _selected_ship_entries(state):
			if _command_entry(craft) and craft["kind"] in ECONOMY.MILITARY_KINDS:
				ids.append(int(craft["id"]))
		var entity: int = _entity_hit(state, point) if minimap_hint.is_empty() else int(minimap_hint.get("entity", -1))
		var ref: Dictionary = ECONOMY.service_targets(state, entity).get(entity, {}) if entity > 0 else {}
		if ref.get("kind", "") == "ship" and ECONOMY.friendly_service_target(state, _me(), ref):
			ids.erase(entity)
			_issue_order(ids, {"kind": "follow", "target": entity, "guard": true}, append)
		elif node >= 0:
			_issue_order(ids, {"kind": "guard", "target": node, "point": world}, append)
	elif mode == "collect":
		var state: Dictionary = _state()
		var graph: Dictionary = ECONOMY.military_graph(state)
		var field: int = int(minimap_hint.get("field", -1))
		if minimap_hint.is_empty():
			var node: int = ECONOMY.sector_at(graph, _world_point(point), ECONOMY.military_pois(state, _me()))
			var generated_count: int = int(graph["system_count"])
			if node >= generated_count:
				field = node - generated_count
		var eligible: Array[int] = []
		for craft in _autocast_units(state, "collect"):
			if ECONOMY.science_target_valid(state, graph, craft, field):
				eligible.append(int(craft["id"]))
		_issue_order(eligible, {"kind": "collect", "target": field}, append)
	elif mode in ["build_depot", "build_cannon"]:
		_issue_order(_selected_builders(), {"kind": mode, "point": minimap_hint.get("world", _world_point(point))}, false)
	elif mode in ["cancel_site", "upgrade_cannon"]:
		var target: int = _entity_hit(_state(), point) if minimap_hint.is_empty() else int(minimap_hint["entity"])
		if target >= 0:
			_issue_order(_selected_builders(), {"kind": mode, "target": target}, false)
	elif mode == "scan":
		var scan_state: Dictionary = _state()
		var target: int = _entity_hit(scan_state, point) if minimap_hint.is_empty() else int(minimap_hint.get("entity", -1))
		var ready: Array[int] = []
		for craft in _selected_ship_entries(scan_state):
			if _command_entry(craft) and ECONOMY.science_scan_ready(scan_state, craft) and ECONOMY.hack_target_valid(scan_state, craft, target) and not ECONOMY.hack_target_reserved(scan_state, target):
				ready.append(int(craft["id"]))
		_issue_order(ready, {"kind": "scan", "target": target}, false)
	elif mode == "repair":
		var target: int = _entity_hit(_state(), point) if minimap_hint.is_empty() else int(minimap_hint["entity"])
		if target != -1:
			var miners: Array[int] = _selected_repairers()
			miners.erase(target)
			_issue_order(miners, {"kind": "repair", "target": target}, append)
	elif mode == "unload":
		var state: Dictionary = _state()
		var target: int = _entity_hit(state, point) if minimap_hint.is_empty() else int(minimap_hint["entity"])
		var ref: Dictionary = ECONOMY.service_targets(state).get(target, {})
		var owned: Array[int] = _selected_owned_units(state)
		var orders: Array = []
		for ship in state["ships"]:
			if not owned.has(int(ship["id"])) or ECONOMY.cargo_total(ship) <= ECONOMY.EPS or ship["kind"] == "science_ship":
				continue
			if ECONOMY.friendly_service_target(state, _me(), ref):
				if ECONOMY.can_deposit(state, ship, target):
					orders.append({"ids": [ship["id"]], "order": {"kind": "deposit", "target": target}})
			elif ship["kind"] != "colony_ship":
				orders.append({"ids": [ship["id"]], "order": {"kind": "drop", "point": minimap_hint.get("world", _world_point(point))}})
		if not orders.is_empty():
			sound_mixer.play_cue("order")
			session.call("request_unit_orders", orders, append)
	if append and mode != "rally":
		pending_command = mode
		_refresh_command_mode()

func _set_rally_at(point: Vector2, hint: Dictionary = {}, force_position: bool = false) -> void:
	var state: Dictionary = _state()
	var yards: Array[Vector2i] = _selected_yards(state, true)
	if yards.is_empty():
		return
	var world: Vector2 = hint.get("world", _world_point(point))
	if not world.is_finite() or not Rect2(Vector2.ZERO, _map_size()).has_point(world):
		return
	var entity: int = -1
	if not force_position:
		entity = int(hint.get("entity", -1)) if not hint.is_empty() else _entity_hit(state, point)
		if entity != -1 and not ECONOMY.rally_target_allowed(state, _me(), _frame_service_refs(state).get(entity, {})):
			entity = -1
	for ref in yards:
		session.call("request_shipyard_rally", ref.x, ref.y, ref.x, world, entity)
	sound_mixer.play_cue("order")

func _draw_damage_bar(point: Vector2, radius: float, fraction: float, shield: float = -1.0, cargo: Dictionary = {}, capacity: float = 0.0, show_empty_cargo: bool = false, cargo_opacity: float = 1.0) -> void:
	if preview_rendering:
		return # Status is already in the details panel; no rotating HUD bars.
	var show_health: bool = fraction < 1.0
	var show_shield: bool = shield >= 0.0 and shield < 1.0
	var show_cargo: bool = false
	if capacity > ECONOMY.EPS and cargo_opacity > 0.001:
		show_cargo = show_empty_cargo
		if not show_cargo:
			for resource in ECONOMY.RESOURCES + [ECONOMY.ANTIMATTER]:
				if float(cargo.get(resource, 0.0)) > ECONOMY.EPS:
					show_cargo = true
					break
	if not show_health and not show_shield and not show_cargo:
		return
	var width: float = clampf(radius * 2.0, 18.0, 100.0)
	var base: Vector2 = point + Vector2(-width * 0.5, -maxf(8.0, radius) - 6.0)
	if show_health:
		world_batches.queue_health_rect(Rect2(base - Vector2.ONE, Vector2(width + 2.0, 5.0)), Color("#0a111b"))
		world_batches.queue_health_rect(Rect2(base, Vector2(width, 3.0)), Color("#283748"))
		world_batches.queue_health_rect(Rect2(base, Vector2(width * clampf(fraction, 0.0, 1.0), 3.0)), _health_color(fraction))
	if show_shield:
		var shield_base: Vector2 = base + Vector2(0, 4) if show_health else base
		world_batches.queue_health_rect(Rect2(shield_base - Vector2.ONE, Vector2(width + 2.0, 5.0)), Color("#0a111b"))
		world_batches.queue_health_rect(Rect2(shield_base, Vector2(width, 3.0)), Color("#203f5c"))
		world_batches.queue_health_rect(Rect2(shield_base, Vector2(width * clampf(shield, 0.0, 1.0), 3.0)), Color("#6fbaff"))
	if show_cargo:
		# Place cargo above the damage rows, or at their usual anchor when
		# neither row is needed. Use the same unrotated screen-space batch.
		# Maintain at least three screen pixels per five-unit division.
		var cargo_width: float = ceilf(maxf(width, ceilf(capacity / 5.0) * 3.0))
		var cargo_base: Vector2 = base - Vector2((cargo_width - width) * 0.5, 5.0 if show_health or show_shield else 0.0)
		_draw_cargo_bar(cargo_base, cargo_width, cargo, capacity, cargo_opacity)

func _draw_cargo_bar(base: Vector2, width: float, cargo: Dictionary, capacity: float, opacity: float) -> void:
	base = base.round()
	width = roundf(width)
	world_batches.queue_health_rect(Rect2(base - Vector2.ONE, Vector2(width + 2.0, 5.0)), Color(Color("#0a111b"), opacity))
	world_batches.queue_health_rect(Rect2(base, Vector2(width, 3.0)), Color(Color("#283748"), opacity))
	# Preserve proportional capacity, with a one-pixel minimum so a single
	# antimatter item is not invisible in a large hold at ordinary zoom.
	var resources: Array = ECONOMY.RESOURCES + [ECONOMY.ANTIMATTER]
	var lengths: Array[float] = []
	var total: float = 0.0
	for resource in resources:
		var amount: float = maxf(0.0, float(cargo.get(resource, 0.0)))
		var length: float = maxf(1.0, width * amount / capacity) if amount > ECONOMY.EPS else 0.0
		lengths.append(length)
		total += length
	var fit: float = minf(1.0, width / maxf(1.0, total))
	var offset: float = 0.0
	for i in range(resources.size()):
		var length: float = minf(width - offset, lengths[i] * fit)
		if length > 0.0:
			world_batches.queue_health_rect(Rect2(base + Vector2(offset, 0.0), Vector2(length, 3.0)), Color(HUD.COLORS[resources[i]], opacity))
			offset += length
	# Fixed five-unit ticks, independent of resource color boundaries.
	for unit in range(5, ceili(capacity), 5):
		var x: float = clampf(roundf(width * float(unit) / capacity), 1.0, width - 1.0)
		world_batches.queue_health_rect(Rect2(base + Vector2(x, 0.0), Vector2(1.0, 3.0)), Color(0.025, 0.055, 0.085, opacity))

func _shield_fraction(entity: Dictionary) -> float:
	var maximum: float = float(entity.get("shield_max", 0.0))
	return float(entity.get("shield", 0.0)) / maximum if maximum > 0.0 else -1.0

func _health_color(fraction: float) -> Color:
	return Color("#e45b60") if fraction < 0.2 else (Color("#eac64a") if fraction < 0.5 else Color("#55c88b"))

func _select_tile(id: int) -> void:
	_clear_building_selection()
	var shift: bool = Input.is_key_pressed(KEY_SHIFT)
	var control: bool = Input.is_key_pressed(KEY_CTRL)
	if control:
		var kind: String = ""
		var ships: Array = _state().get("ships", [])
		for craft in ships:
			if int(craft["id"]) == id:
				kind = craft["kind"]
				break
		for craft in ships:
			if selected_units.has(int(craft["id"])) and (craft["kind"] == kind) == shift:
				selected_units.erase(int(craft["id"]))
	elif shift:
		selected_units.erase(id)
	else:
		selected_units.assign([id])
	selected_ship_id = selected_units[0] if not selected_units.is_empty() else -1
	selected = -1
	selected_body = -1
	selected_yard = -1
	selected_field = -1
	selected_rock = -1
	camera.following = false
	pending_command = ""
	_refresh()

func _refresh_field_panels(state: Dictionary) -> void:
	if selected_rock >= 0:
		var rock: Dictionary = fog_state.rock_at(selected_field, selected_rock)
		ship_title.text = "Asteroid"
		var resource: String = str(rock.get("resource", ""))
		ship_detail.text = "Unsurveyed" if not bool(rock.get("surveyed", false)) else ("No ore" if resource.is_empty() else "%s · %s" % [resource, UI_TEXT.resource_amount(float(rock["remaining"]))])
		ship_detail.tooltip_text = ""
		fleet_title.hide()
		fleet_detail.hide()
		field_command_grid.hide()
		command_card.hide()
		fleet_cargo_footer.hide()
		pending_command = ""
		_refresh_command_mode()
		return
	var field: Dictionary = fog_state.field_view(state, selected_field, _map_size())
	ship_title.text = _poi_name(ECONOMY.navigation_system_count(state["map"]) + selected_field)
	if field.is_empty():
		ship_detail.text = "Survey unavailable"
		field_command_grid.hide()
		command_card.hide()
		return
	var special: bool = bool(field.get("antimatter", false))
	var stock: Dictionary = ECONOMY.field_inventory(field)
	var total: float = float(stock["Metals"]) + float(stock["Crystals"])
	if special:
		ship_detail.text = "Science vessels collect 1 unit / 30 s" if float(stock[ECONOMY.ANTIMATTER]) >= 1.0 - ECONOMY.EPS else "Depleted"
	elif total <= ECONOMY.EPS:
		ship_detail.text = "Depleted"
	else:
		var metals: int = roundi(100.0 * float(stock["Metals"]) / total)
		ship_detail.text = "Metals ~%d%% · %s\nCrystals ~%d%% · %s" % [metals, UI_TEXT.resource_amount(float(stock["Metals"])), 100 - metals, UI_TEXT.resource_amount(float(stock["Crystals"]))]
	var access_names: PackedStringArray = []
	var graph: Dictionary = ECONOMY.military_graph(state)
	for anchor in graph["adjacent"][int(graph["system_count"]) + selected_field]:
		access_names.append(_poi_name(anchor))
	ship_detail.tooltip_text = "%d chunks remaining · Access: %s" % [field["chunks"].size(), ", ".join(access_names)]
	fleet_title.text = "Mining"
	fleet_detail.hide()
	command_card.hide()
	pending_command = ""
	_refresh_command_mode()
	fleet_cargo_footer.hide()
	field_command_grid.visible = not special
	if not special:
		_refresh_field_commands(state, special)

func _refresh_regional_gate_panel(state: Dictionary, gate: Dictionary) -> void:
	var id: int = int(gate["id"])
	ship_title.text = ECONOMY.REGIONAL_TOPOLOGY.gate_name(state["map"], gate)
	ship_detail.text = ""
	ship_detail.tooltip_text = ""
	if bool(gate.get("offline", false)):
		ship_detail.text = "Offline"
	elif fog_state.discovered(state, _me(), "gates", id) and ECONOMY.CAMPAIGN_MISSION.blocked_gates(state).has(id):
		ship_detail.text = "Blockaded"
	elif not ECONOMY.regional_gate_status_ids(state, _me()).has(id) and not _fog_visible(gate["position"]):
		ship_detail.text = "Status unknown"
	else:
		var deadlines: Dictionary = state.get("regional_gate_deadlines", {})
		if ECONOMY.REGIONAL_TRANSIT.gateway_is_open(state, gate):
			ship_detail.text = "Open"
		elif ECONOMY.REGIONAL_TRANSIT.gateway_charge_progress(state, gate) > 0.0:
			ship_detail.text = "Charging"
		elif deadlines.has(id):
			ship_detail.text = "Charging · %ds" % ceili(maxf(0.0, float(deadlines[id]) - float(state["elapsed"])))
	ship_detail.visible = not ship_detail.text.is_empty()

func _task_target(state: Dictionary, target: int) -> String:
	if target == -1:
		return "target"
	var ref: Dictionary = ECONOMY.service_targets(state, target).get(target, {})
	if ref.is_empty():
		return "target"
	if ref.get("kind", "") == "station":
		return "%s station" % _system_name(int(ref["node"]))
	if ref.get("kind", "") == "yard":
		return "%s shipyard" % _system_name(int(ref["node"]))
	var entity: Dictionary = ref["entity"]
	if not _ship_visible(state, entity):
		return "target"
	return UI_TEXT.ship_kind_name(str(entity.get("kind", "ship")))

func _task_resources(ship: Dictionary) -> String:
	var names: PackedStringArray = []
	for resource in ECONOMY.RESOURCES + [ECONOMY.ANTIMATTER]:
		if float(ship.get("cargo", {}).get(resource, 0.0)) > ECONOMY.EPS:
			names.append(str(resource))
	return ", ".join(names) if not names.is_empty() else "cargo"

func _ship_task_text(state: Dictionary, ship: Dictionary) -> String:
	var kind: String = str(ship["kind"])
	var order: Dictionary = ship.get("unit_order", {})
	var task: String = str(order.get("kind", ""))
	var target: int = int(order.get("target", -1))
	var dest: int = int(ship.get("dest", -1))
	var cargo: String = _task_resources(ship)
	if bool(ship.get("retreating", false)):
		return "Retreating for repairs"
	if ECONOMY.direct_control_active(ship):
		return "Under direct control"
	var attack: int = int(ship.get("combat_target", -1))
	if attack != -1:
		return "Attacking %s" % _task_target(state, attack)
	if ship.has("repair_order"):
		return "Repairing %s" % _task_target(state, int(ship["repair_order"]))
	if ship.has("construction_target"):
		return ("Collecting materials for %s" if bool(ship.get("construction_loading", false)) else "Constructing %s") % _task_target(state, int(ship["construction_target"]))
	if bool(ship.get("holding", false)):
		return "Holding position"
	if int(ship.get("salvage_target", -1)) >= 0 or int(ship.get("auto_salvage_target", -1)) >= 0:
		return "Collecting salvage"
	if ship.get("campaign_unit", "") == "narrows_freighter" and ship.get("salvage_delivery", false):
		var home: int = state["map"]["campaign_narrows"]["home_system"]
		return "Returning to %s" % _system_name(home)
	match task:
		"attack": return "Attacking %s" % _task_target(state, target)
		"follow": return ("Escorting %s" if bool(order.get("guard", false)) else "Following %s") % _task_target(state, target)
		"guard": return "Guarding area" if order.has("radius") else "Guarding position"
		"patrol": return "Patrolling"
		"colonize": return "Colonizing %s" % _system_name(dest)
		"found_station": return "Founding station"
		"trade_route":
			return ("Trading with %s" % _system_name(target)) if order.get("phase", "") == "outbound" else ("Returning to %s" % _system_name(int(order["home"])))
		"collect": return "Collecting antimatter"
		"deposit", "drop", "unload": return "Delivering %s" % cargo
		"load": return "Loading cargo"
		"position", "sector_entry": return "Moving"
	if kind == "ship":
		if ship.has("resource_stage"):
			return "Collecting mining cargo"
		if ship.has("construction_supply_site"):
			return "Delivering construction materials"
		if dest >= 0:
			return "Delivering %s to %s" % [cargo, _system_name(dest)]
		return "Awaiting orders"
	if kind == "miner":
		var mode: String = str(ship.get("mining_mode", "idle"))
		if mode in ["mining", "outbound", "approach"]:
			return "Mining %s" % str(ship.get("mining_resource", "asteroids"))
		if mode in ["return", "delivery"]:
			if mode == "delivery" and dest < 0:
				return "Waiting for storage"
			return "Delivering %s%s" % [cargo, " to " + _system_name(dest) if dest >= 0 else ""]
		var room: bool = false
		var enabled: bool = false
		for resource in ["Metals", "Crystals"]:
			if not ECONOMY.mining_resource_enabled(ship, resource):
				continue
			enabled = true
			for station in state["planets"]:
				if int(station["owner"]) == int(ship["owner"]) and ECONOMY.has_station(station) and ECONOMY.empire_storage_free(state, station, resource) - float(ship["cargo"].get(resource, 0.0)) + ECONOMY.EPS >= minf(ECONOMY.MINER_AUTO_TRIP_ROOM, ECONOMY.cargo_free(ship)):
					room = true
					break
		if not bool(ship.get("manual_mine", false)):
			if not enabled:
				return "Mining disabled"
			if not room:
				return "Waiting for storage"
		return "Seeking asteroids"
	if bool(ship.get("explore_auto", false)) or task == "explore":
		return "Exploring"
	if not ship.get("route", []).is_empty():
		return "Traveling to %s" % _system_name(dest) if dest >= 0 else "Traveling"
	return "Awaiting orders"

func _refresh_ship_panels(state: Dictionary, ship: Dictionary) -> void:
	field_command_grid.hide()
	var kind: String = ship.get("kind", "ship")
	var owner: int = int(ship["owner"])
	var ship_capacity: float = ECONOMY.cargo_capacity(kind)
	ship_title.text = ("Pirate " if int(ship["owner"]) == ECONOMY.PIRATE_OWNER else ("Independent " if bool(ship.get("rogue", false)) else "")) + str(ECONOMY.campaign_unit_definition(ship).get("name", UI_TEXT.ship_kind_name(kind)))
	# Hull statistics remain separate from the live task line.
	var status: String = ""
	var statistics: PackedStringArray = []
	if kind == "colony_ship":
		status = "Cargo %.1f / %.0f" % [ECONOMY.cargo_total(ship), ECONOMY.COLONY_CAPACITY]
	elif kind == "science_ship":
		status = "Antimatter: 1 unit · Full hold" if float(ship["cargo"].get(ECONOMY.ANTIMATTER, 0.0)) > ECONOMY.EPS else "Crystals %.1f / %.0f" % [float(ship["cargo"].get("Crystals", 0.0)), ECONOMY.SCIENCE_CAPACITY]
	if ECONOMY.is_static_structure(ship):
		status = "Construction: %.0f%%" % (float(ship.get("build_progress", 0.0)) * 100.0)
		if kind == "defense_cannon":
			status = "Defensive Laser Lv %d · 2 × %.0f damage · R%.0f" % [ECONOMY.cannon_level(ship), ECONOMY.cannon_damage(ship), ECONOMY.cannon_range(ship)]
			if not ECONOMY.static_complete(ship):
				status += "\nConstruction: %.0f%%" % (float(ship.get("build_progress", 0.0)) * 100.0)
		elif kind in ["wall_node", "wall_segment"]:
			status = ("Wall Node" if kind == "wall_node" else "Wall Segment") + (" · Complete" if ECONOMY.static_complete(ship) else " · %.0f%%" % (float(ship["build_progress"]) * 100.0))
		elif ECONOMY.static_complete(ship):
			status = "Resource Depot"
			for resource in ECONOMY.RESOURCES:
				status += "\n%s: %.1f / %.1f" % [HUD.resource_name(resource), float(ship["cargo"].get(resource, 0.0)), ECONOMY.depot_capacity(resource)]
	var kills: int = int(ship.get("kills", 0))
	if kills > 0:
		statistics.append("Kills: %d" % kills)
	var picked: float = float(ship.get("tons_picked", 0.0))
	var dropped: float = float(ship.get("tons_dropped", 0.0))
	if ship_capacity > ECONOMY.EPS and picked + dropped > 0.0:
		statistics.append("Cargo handled: %.1f (↑ %.1f / ↓ %.1f)" % [picked + dropped, picked, dropped])
	if kind == "warp_gate":
		var destination: Dictionary = ECONOMY.warp_gate(state, owner, int(ship.get("warp_destination", -1)))
		status = "Linked to %s" % _system_name(int(destination["at"])) if not destination.is_empty() else "Unlinked · deploy another gate"
	if owner == _me():
		var upkeep: float = ECONOMY.hull_upkeep(state, ship)
		if upkeep > 0.0:
			statistics.append("Upkeep: %.1f credits/s" % upkeep)
			if ship.has("unpaid_since"):
				status += "\nWages unpaid · %.1f s" % ECONOMY.unpaid_wage_years(state, ship)
	var morphing: bool = ECONOMY.colony_morphing(ship)
	if morphing:
		ship_title.text = "Morphing · Space Station"
		status = ""
	ship_detail.clear()
	HUD.add_credit_text(ship_detail, status.strip_edges(), 13)
	ship_detail.tooltip_text = ""
	var multiple: bool = selected_units.size() > 1
	colony_morph_progress.visible = morphing and not multiple
	if morphing:
		colony_morph_progress.value = 100.0 * float(ship["colony_transform_progress"]) / ECONOMY.COLONY_TRANSFORM_TIME
	ship_title.visible = not multiple
	ship_detail.visible = not multiple and not status.strip_edges().is_empty()
	fleet_title.text = "Fleet"
	fleet_detail.visible = true
	var owned_count: int = 0
	var capacity: float = 0.0
	var cargo: Dictionary = ECONOMY.empty_stock()
	for craft in state["ships"]:
		if not selected_units.has(int(craft["id"])):
			continue
		owned_count += int(int(craft["owner"]) == _me())
		var craft_capacity: float = ECONOMY.cargo_capacity(str(craft["kind"]))
		if craft_capacity <= ECONOMY.EPS:
			continue
		capacity += craft_capacity
		for resource in ECONOMY.RESOURCES + [ECONOMY.ANTIMATTER]:
			cargo[resource] = float(cargo.get(resource, 0.0)) + float(craft.get("cargo", {}).get(resource, 0.0))
	var crew: float = float(ship.get("crew", 0.0))
	ship_population.text = UI_TEXT.crew_text(crew)
	ship_population.get_parent().visible = not multiple and crew > ECONOMY.EPS
	ship_owner_label.text = _empire_name(owner)
	ship_owner_label.tooltip_text = ship_owner_label.text
	ship_owner_label.add_theme_color_override("font_color", _empire_color(owner).lerp(HUD.MUTED, 0.28))
	var mobile: bool = not multiple and not morphing and not ECONOMY.is_static_structure(ship)
	if mobile:
		var velocity: Vector2 = ship.get("motion_velocity", Vector2.ZERO)
		if velocity.length_squared() > ECONOMY.EPS and int(state.get("time_speed", 1)) > 0:
			statistics.append("Speed: %.0f u/s" % velocity.length())
	if not multiple:
		selection_inspector.selection_portrait_art.tooltip_text = "\n".join(statistics)
	ship_task.visible = mobile and owner == _me()
	if ship_task.visible:
		ship_task.text = _ship_task_text(state, ship)
	_sync_command_kind(state)
	command_card.visible = not command_kind.is_empty() and not constructor_build_open
	constructor_build_grid.visible = constructor_build_open
	var loaded_owned: bool = false
	var combat_owned: bool = false
	var can_load: bool = false
	var has_cargo_hold: bool = false
	var has_farm: bool = false
	var loaded_farm: bool = false
	var has_repairers: bool = not _selected_repairers().is_empty()
	for craft in _selected_ship_entries(state):
		if _command_entry(craft):
			loaded_owned = loaded_owned or (craft["kind"] != "science_ship" and ECONOMY.cargo_total(craft) > ECONOMY.EPS)
			combat_owned = combat_owned or ECONOMY.armed(craft)
			can_load = can_load or ((craft["kind"] in ["ship", "miner", "science_ship", "construction_ship"]) and ECONOMY.cargo_free(craft) > ECONOMY.EPS)
			has_cargo_hold = has_cargo_hold or craft["kind"] in ["ship", "miner", "science_ship", "construction_ship"]
			has_farm = has_farm or craft["kind"] == "colony_ship"
			loaded_farm = loaded_farm or (craft["kind"] == "colony_ship" and ECONOMY.cargo_total(craft) > ECONOMY.EPS)
	for id in command_buttons:
		var button: Button = command_buttons[id]
		button.visible = (id != "repair" or has_repairers) and (id not in ["load", "unload"] or has_cargo_hold)
		button.disabled = command_kind.is_empty() or owned_count == 0 or (id == "attack" and not combat_owned) or (id == "patrol" and not _selected_ship_entries(state).any(func(craft: Dictionary) -> bool: return _command_entry(craft) and craft["kind"] in ECONOMY.MILITARY_KINDS)) or (id == "repair" and not has_repairers) or (id == "load" and not can_load) or (id == "unload" and not loaded_owned)
	var has_builders: bool = false
	for build_id in ["build", "build_depot", "cancel_site", "build_cannon", "upgrade_cannon", "build_wall"]:
		command_buttons[build_id].visible = has_builders
		command_buttons[build_id].disabled = not command_buttons[build_id].visible or owned_count == 0
	var scan: Button = command_buttons["scan"]
	scan.visible = _selected_ship_entries(state).any(func(craft: Dictionary) -> bool: return _command_entry(craft) and craft["kind"] == "science_ship")
	scan.disabled = not scan.visible # Right-click can change autocast during cooldown.
	var transform: Button = command_buttons["transform"]
	var graph: Dictionary = ECONOMY.military_graph(state)
	var science: bool = command_kind == "science_ship" and state.get("objectives", {}).get(_me(), {}).get("rewards", []).has("warp_gate")
	var gate: bool = command_kind == "warp_gate"
	transform.visible = command_kind == "colony_ship" or science or gate
	command_buttons["warp_build"].hide()
	command_buttons["warp_build"].disabled = true
	if gate:
		for button in command_buttons.values():
			button.visible = button == transform
			button.disabled = button != transform
		transform.disabled = ECONOMY.warp_gate_choices(state, _me(), int(ship.get("id", -1))).is_empty() or owned_count == 0
		command_card_ui.set_hint(transform, "Cycle link destination · right-click an owned linked gate with ships to travel")
	elif science:
		transform.disabled = not _selected_ship_entries(state).any(func(craft: Dictionary) -> bool: return _command_entry(craft) and ECONOMY.can_build_warp_gate(state, graph, craft))
		command_card_ui.set_hint(transform, "Deploy Warp Gate · 1 antimatter + {credit} %.0f; one gate per owned system" % ECONOMY.WARP_GATE_CREDIT_COST)
	elif ECONOMY.station_founding_enabled(state):
		transform.disabled = not _selected_ship_entries(state).any(_can_target_foundation)
		command_card_ui.set_hint(transform, "Found Station")
	else:
		transform.disabled = not _selected_ship_entries(state).any(func(craft: Dictionary) -> bool: return _command_entry(craft) and ECONOMY.unit_order_valid(state, graph, craft, {"kind": "transform"}, true))
		command_card_ui.set_hint(transform, "Transform into Space Station · construction fee prepaid with colony ship")
	command_buttons["deliver_farm"].visible = has_farm
	command_buttons["deliver_farm"].disabled = not loaded_farm
	if direct_control_id == int(ship["id"]):
		ship_title.text += " · Control"
	if command_kind.is_empty() or not command_buttons.has(pending_command) or (command_buttons[pending_command] as Button).disabled:
		pending_command = ""
	_refresh_command_mode()
	var multiple_hulls: bool = selected_units.size() > 1
	fleet_title.hide()
	fleet_detail.visible = multiple_hulls
	var cargo_amount: float = ECONOMY.cargo_total({"cargo": cargo})
	if multiple_hulls:
		_refresh_cluster_details(state, cargo_amount, capacity)
	fleet_cargo_footer.visible = cargo_amount > ECONOMY.EPS
	if fleet_cargo_footer.visible:
		for resource in ECONOMY.RESOURCES + [ECONOMY.ANTIMATTER]:
			var amount: float = float(cargo.get(resource, 0.0))
			fleet_cargo_labels[resource].text = "%.0f" % amount
			fleet_cargo_labels[resource].tooltip_text = "%.0f items" % amount if resource == ECONOMY.ANTIMATTER else "%.1f" % amount
			fleet_cargo_labels[resource].get_parent().visible = amount > ECONOMY.EPS

# Aggregate the current selection, never a persistent formation.
func _refresh_cluster_details(state: Dictionary, cargo_amount: float, capacity: float) -> void:
	var speed: float = 0.0
	var owners: Dictionary = {}
	var count: int = 0
	for craft in _selected_ship_entries(state):
		if not _ship_visible(state, craft):
			continue
		owners[int(craft["owner"])] = true
		var velocity: Vector2 = craft.get("motion_velocity", Vector2.ZERO)
		speed += velocity.length() if int(state.get("time_speed", 1)) > 0 else 0.0
		count += 1
	var owner_name: String = _empire_name(int(owners.keys()[0])) if owners.size() == 1 else "Mixed selection"
	ship_owner_label.text = owner_name
	ship_owner_label.tooltip_text = owner_name
	ship_owner_label.add_theme_color_override("font_color", _empire_color(int(owners.keys()[0])).lerp(HUD.MUTED, 0.28) if owners.size() == 1 else HUD.MUTED)
	fleet_detail.text = "Average speed: %.0f u/s" % (speed / float(maxi(1, count)))
	if capacity > ECONOMY.EPS:
		fleet_detail.text += " · Cargo: %.1f / %.0f" % [cargo_amount, capacity]
	fleet_detail.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func _build_territory_layer() -> void:
	territory_view.build(self)
	logistics_view.build_traffic_layer(self)

func _refresh_territory(state: Dictionary) -> void:
	if state.is_empty():
		territory_view.refresh(state, 0, Vector2.ZERO, Callable(), Callable())
		return
	var fog_started: int = Time.get_ticks_usec() if _profiling_publication else 0
	_update_fog(state)
	if _profiling_publication:
		publication_profile["fog"] = float(Time.get_ticks_usec() - fog_started) / 1000.0
		for key in fog_state.profile:
			publication_profile["fog_" + key] = fog_state.profile[key]
	if territory_view.refresh(state, _me(), _map_size(), _empire_color, _fog_visible):
		territory_view.bind_traffic_mask(logistics_view.traffic_material)
		_position_territory()

func _position_territory() -> void:
	territory_view.set_geometry(_screen_point(Vector2.ZERO), _map_size() * _fit() * camera.zoom)
	logistics_view.position_traffic(_screen_point(Vector2.ZERO), _map_size() * _fit() * camera.zoom)

func _show_system_rings(index: int) -> bool:
	if index != selected or selected_body >= 0 or selected_yard >= 0 or not building_selection_kind.is_empty():
		return false
	var p: Dictionary = _planet()
	return not p.is_empty() and int(p["owner"]) == 0 and not ECONOMY.has_station(p)

func _inspector_page(title_text: String) -> GridContainer:
	var scroll := ScrollContainer.new()
	scroll.name = title_text
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	station_trade.add_child(scroll)
	var page_content := VBoxContainer.new()
	page_content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_content.add_theme_constant_override("separation", 5)
	scroll.add_child(page_content)
	var page := GridContainer.new()
	page.add_theme_constant_override("h_separation", 5)
	page.add_theme_constant_override("v_separation", 2)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_content.add_child(page)
	command_grids[title_text] = page
	var footer := HBoxContainer.new()
	footer.alignment = BoxContainer.ALIGNMENT_END
	station_trade.add_child(footer)
	station_trade_back = _button("", _station_card_to.bind("primary"), footer)
	command_card_ui.set_face(station_trade_back, "Return", command_card_ui.icon("return"))
	command_card_ui.set_hint(station_trade_back, "Return")
	hotkeys.register(station_trade_back, "trade_return")
	station_trade_back.size_flags_horizontal = Control.SIZE_SHRINK_END
	return page

func _compact_trade_check(check: CheckBox) -> void:
	for style_name in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var style: StyleBox = check.get_theme_stylebox(style_name).duplicate()
		style.set_content_margin_all(0)
		check.add_theme_stylebox_override(style_name, style)

func _state() -> Dictionary:
	return session.get("economy")

func _planet() -> Dictionary:
	var state: Dictionary = _state()
	if state.is_empty() or selected < 0 or selected >= state["planets"].size():
		return {}
	if building_selection_kind in ["station", "attachment"]:
		return state["planets"][selected] if fog_state.station_visible(state, selected, _map_size()) else {}
	if selected_yard >= 0 and _building_valid(state, Vector2i(selected, selected_yard), "shipyard"):
		return state["planets"][selected]
	if not fog_state.discovered(state, _me(), "planets", selected):
		return {}
	return fog_state.system_view(state, selected, _map_size())

func _me() -> int:
	return session.call("local_faction_id")

func _operation(kind: String, target: String = "") -> void:
	if building_selection_kind == "station" and selected_buildings.size() > 1:
		var state: Dictionary = _state()
		for ref in selected_buildings:
			if _building_valid(state, ref, "station") and int(state["planets"][ref.x]["owner"]) == _me():
				var local_target: String = target
				if kind == "economy" and target == "housing":
					local_target = "habitation" if ECONOMY.has_planets(state["planets"][ref.x]) else "orbital_housing"
				session.call("request_operation", ref.x, kind, local_target)
		return
	if kind == "economy" and target == "housing":
		target = "habitation" if ECONOMY.has_planets(_planet()) else "orbital_housing"
	session.call("request_operation", selected, kind, target)

func _cancel_job(id: int) -> void:
	session.call("request_cancel", selected, id)

func _refresh() -> void:
	# A disconnect notification can arrive while the match scene exits.
	if not is_inside_tree() or multiplayer == null:
		return
	if is_instance_valid(map_canvas):
		map_canvas.queue_redraw()
	if not resource_hud.is_built():
		return
	var state: Dictionary = _state()
	hull_art.configure_variants(state, _me())
	_update_fog(state)
	ship_motion.invalidate_poses()
	_sync_command_kind(state)
	var phase: String = str(session.get("phase"))
	if not state.get("match_result", {}).is_empty():
		music_director.play_result()
	elif phase == "match":
		music_director.start()
	else:
		music_director.stop()
	var seconds: int = maxi(0, floori(float(state.get("elapsed", 0.0))))
	var clock: String = "%02d:%02d" % [floori(float(seconds) / 60.0), seconds % 60]
	if match_timer_label.text != clock:
		match_timer_label.text = clock
	resource_hud.refresh(state)
	var civilian: bool = not ECONOMY.campaign_allows(state, _me(), "economy")
	global_selection_strip.visible = not civilian
	control_group_strip.visible = ECONOMY.campaign_allows(state, _me(), "groups")
	for lens in lens_column.get_children():
		if lens is BaseButton:
			lens.visible = not civilian
	_eva_sync(state)
	conquest_ui.refresh(state)
	_refresh_tutorial_opening_hint(state)
	_refresh_global_selection_buttons(state)
	if empire_ui.dialog_visible():
		empire_ui.refresh(state)
	_refresh_match_result(state)
	var speed_started: int = Time.get_ticks_usec() if _profiling_publication else 0
	developer_tools.refresh_speed(state)
	if _profiling_publication:
		publication_profile["developer_speed"] = float(Time.get_ticks_usec() - speed_started) / 1000.0
	var in_campaign: bool = int(session.get("campaign_preview_chapter")) > 0
	match_menu.ok_button_text = "Resume Mission" if in_campaign else "Resume Game"
	if match_menu.visible:
		_refresh_game_menu_heading(state)
	menu_exit.text = "Exit to Campaign Menu" if in_campaign else "Exit to Main Menu"
	if not bool(session.get("is_solo")) and multiplayer.is_server():
		menu_exit.text = "Return to lobby"
	if phase == "loading" and multiplayer.is_server():
		menu_exit.text = "Cancel start"
	var planets: Array = state.get("planets", [])
	if not initial_selection_done and civilian:
		for craft in state.get("ships", []):
			if int(craft["owner"]) == _me():
				initial_selection_done = true
				selected_ship_id = int(craft["id"])
				selected_units = [selected_ship_id]
				_center_world(craft["position"])
				if craft.get("campaign_unit", "") in ["scout_marcus", "fighter_marcus"]:
					call_deferred("_frame_campaign_opening", selected_ship_id)
				break
	if not initial_selection_done and not planets.is_empty():
		for i in range(planets.size()):
			if int(planets[i]["owner"]) == _me() and bool(planets[i].get("home", false)):
				initial_selection_done = true
				selected = i
				building_selection_kind = "station"
				selected_buildings[Vector2i(i, 0)] = 0
				control_group_manager.control_groups[1] = {"kind": "station", "refs": {Vector2i(i, 0): 0}}
				if not planets[i]["yards"].is_empty():
					control_group_manager.control_groups[2] = {"kind": "shipyard", "refs": {Vector2i(i, 0): planets[i]["yards"].size()}}
				# Center the initial camera on the player's home station.
				_frame_starting_station(i)
				# The first snapshot can arrive before the HUD containers have
				# settled; frame again using the final unobstructed viewport.
				call_deferred("_frame_starting_station", i)
				break
	var ship: Dictionary = _selected_ship(state)
	var living: Array[int] = []
	for craft in state.get("ships", []):
		if selected_units.has(int(craft["id"])) and _ship_visible(state, craft):
			living.append(int(craft["id"]))
	selected_units = living
	_refresh_control_groups(state)
	if ship.is_empty():
		selected_ship_id = selected_units[0] if not selected_units.is_empty() else -1
		ship = _selected_ship(state)
	_prune_building_selection(state)
	var p: Dictionary = _planet()
	if selected_field >= 0 and selected_rock >= 0 and (fog_state.rock_at(selected_field, selected_rock).is_empty() or not _fog_visible(fog_state.rock_at(selected_field, selected_rock).get("position", Vector2.INF))):
		selected_field = -1
		selected_rock = -1
	var field_selected: bool = selected_field >= 0 and (selected_rock >= 0 or fog_state.discovered(state, _me(), "fields", selected_field))
	var ship_selected: bool = not ship.is_empty()
	var gates: Array = state.get("map", {}).get("gates", [])
	var gate_selected: bool = not ship_selected and not field_selected and selected_regional_gate >= 0 and selected_regional_gate < gates.size()
	if not ship_selected:
		constructor_build_open = false
		constructor_build_grid.hide()
	if not ship_selected and not field_selected and p.is_empty():
		camera.following = false
	var other_selected: bool = ship_selected or field_selected or gate_selected
	var body_selected: bool = not other_selected and not p.is_empty() and selected_body >= 0 and selected_body < int(p.get("planet_count", 0))
	if not body_selected:
		selected_body = -1
	# Slot indices compact after destruction. Return to the system rather
	# than silently retargeting an upgrade at a different shipyard.
	var yard_selected: bool = not other_selected and not body_selected and not p.is_empty() and selected_yard >= 0 and selected_yard < p.get("yards", []).size() and selected_yard_count == p.get("yards", []).size()
	if not yard_selected:
		if selected_yard >= 0:
			camera.following = false
		selected_yard = -1
	# A star/sector selection is not a station selection.
	var station_selected: bool = building_selection_kind == "station"
	var attachment_selected: bool = building_selection_kind == "attachment" and selected_attachment_port > 0 and not p.is_empty()
	var system_live: bool = not p.is_empty() and (fog_state.station_visible(state, selected, _map_size()) if station_selected or p.has("deep_space_position") else _building_valid(state, Vector2i(selected, selected_yard), "shipyard") if yard_selected else _fog_visible(state["map"]["points"][selected]))
	inspector_panel.visible = true
	overview_panel.visible = true
	empty_selection.visible = false
	overview_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	planet_overview.visible = not p.is_empty() and not other_selected and not body_selected and not yard_selected and selected_buildings.size() <= 1
	var grouped_buildings: bool = selected_buildings.size() > 1
	selection_inspector.refresh_portrait(ship, p, body_selected, yard_selected, grouped_buildings, selected_units.size(), selected_yard, selected_body, building_selection_kind)
	selection_inspector.refresh_weapons(ship, p, body_selected, yard_selected, grouped_buildings, selected_units.size(), selected_body, building_selection_kind, ship_overview, ship_detail, body_status, planet_overview)
	body_overview.visible = body_selected and not grouped_buildings
	yard_overview.visible = yard_selected and not grouped_buildings
	var details_parent: HBoxContainer = yard_columns if yard_overview.visible else station_columns
	if station_details.get_parent() != details_parent:
		station_details.reparent(details_parent, false)
		details_parent.move_child(station_details, 0)
	station_details.visible = station_selected or yard_selected
	neutral_system_details.visible = planet_overview.visible and not station_selected and not attachment_selected
	attachment_status.visible = attachment_selected
	_refresh_building_group(state)
	var own_system: bool = system_live and int(p.get("owner", -1)) == _me()
	var owned_station: bool = station_selected and not other_selected and not body_selected and not yard_selected and own_system and ECONOMY.has_station(p)
	var right_needed: bool = (field_selected and selected_rock < 0) or (ship_selected and state["ships"].any(func(craft: Dictionary) -> bool: return selected_units.has(int(craft["id"])) and int(craft["owner"]) == _me())) or (yard_selected and not _selected_yards(state, true).is_empty()) or owned_station or (not other_selected and not yard_selected and not body_selected and not grouped_buildings and not p.is_empty() and int(p["owner"]) == 0)
	var foreign_sector: bool = not other_selected and not yard_selected and not body_selected and not grouped_buildings and not p.is_empty() and int(p.get("owner", 0)) > 0 and int(p.get("owner", 0)) != _me() and fog_state.discovered(state, _me(), "planets", selected)
	foreign_trade_grid.visible = foreign_sector and not civilian and not attachment_selected
	var star_selected: bool = not other_selected and not body_selected and not yard_selected and not station_selected and not attachment_selected and not grouped_buildings and not p.is_empty()
	star_command_grid.visible = star_selected and not civilian
	star_station_button.disabled = not star_selected or not fog_state.station_visible(state, selected, _map_size())
	star_dyson_button.visible = star_selected and own_system and ECONOMY.has_station(p) and (p.get("conquest_rewards", []).has("dyson_sphere") or bool(p.get("station", {}).get("dyson_sphere", false)))
	star_dyson_button.disabled = not star_dyson_button.visible or not ECONOMY.station_upgrade_available(p, "dyson_sphere", state)
	if star_dyson_button.visible:
		_set_cost_tooltip(star_dyson_button, "Dyson Sphere", ECONOMY.construction_cost(p, "dyson_sphere", 1), 0.0, _available_cost_resources(p))
	console_right_body.visible = right_needed or foreign_sector or star_command_grid.visible or attachment_selected
	attachment_command_grid.visible = attachment_selected and not civilian
	inspector_panel.self_modulate.a = 1.0
	inspector_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	console_profile.queue_redraw()
	station_commands.visible = owned_station
	var station_index: int = selected if owned_station else -1
	if station_index != station_selected_index:
		station_selected_index = station_index
		if selected_empty_port == 0:
			station_card = "primary"
	if selected_empty_port > 0 and (not owned_station or not ECONOMY.campaign_allows(state, _me(), "construction") or not ECONOMY.attachment_port_available(p, selected_empty_port)):
		_clear_empty_station_port()
	_sync_station_card()
	yard_command_scroll.visible = yard_selected
	interaction_scroll.visible = not civilian and not other_selected and not body_selected and not yard_selected and not p.is_empty() and int(p["owner"]) == 0 and not grouped_buildings
	ship_overview.visible = other_selected
	ship_population.get_parent().hide()
	ship_task.hide()
	colony_morph_progress.hide()
	ship_title.visible = other_selected
	ship_owner_label.visible = ship_selected
	ship_detail.visible = other_selected
	_sync_command_kind(state)
	selection_inspector.refresh_tiles(state, selected_units, selected_ship_id, _select_tile, command_kind, _me())
	selection_inspector.preview_slot.visible = not gate_selected
	selection_inspector.refresh_preview(SELECTION_INSPECTOR.preview_target(state, selected_units, selected_ship_id, command_kind, _me()) if ship_selected else {})
	if not ship_selected and not (yard_selected and not _selected_yards(state, true).is_empty() and pending_command == "rally"):
		pending_command = ""
		_refresh_command_mode()
	fleet_scroll.visible = ship_selected or field_selected
	fleet_overview.visible = fleet_scroll.visible
	field_command_grid.visible = field_selected and not civilian
	_refresh_depot_controls(ship, phase)
	fleet_title.visible = other_selected
	fleet_detail.visible = other_selected
	fleet_cargo_footer.hide()
	station_queue_panel.hide()
	if attachment_selected:
		var module: Dictionary = ECONOMY.attachment_at_port(p, selected_attachment_port)
		var kind: String = ECONOMY.attachment_variant(module)
		var level: int = int(module.get("level", 1))
		info.text = kind.capitalize()
		system_owner_label.text = _empire_name(int(p["owner"]))
		system_owner_label.add_theme_color_override("font_color", _empire_color(int(p["owner"])))
		var status_heading: String = "Level %d · %.0f / %.0f HP\nPort %d · %s\n" % [level, float(module.get("hp", 0.0)), ECONOMY.YARD_HP * level, selected_attachment_port, _system_name(selected)]
		var status_effect: String = UI_TEXT.attachment_effect(state, p, kind, level)
		var status_key: Array[String] = [status_heading, status_effect]
		if status_key != attachment_status_key:
			attachment_status_key = status_key
			attachment_status.clear()
			attachment_status.add_text(status_heading)
			HUD.add_resource_text(attachment_status, status_effect, 12)
		var upgrade_level: int = ECONOMY.attachment_upgrade_level(p, selected_attachment_port, state)
		var recipe: Dictionary = ECONOMY.attachment_recipe(kind, upgrade_level)
		attachment_upgrade_button.disabled = int(p["owner"]) != _me() or upgrade_level == 0 or ECONOMY.station_queue_count(p) >= ECONOMY.STATION_QUEUE_LIMIT or not ECONOMY.construction_affordable(state, p, recipe)
		attachment_dismantle_button.disabled = int(p["owner"]) != _me() or module.is_empty()
		var upgrade_hint: String = "Upgrade module"
		if upgrade_level > 0 and kind in ["agriculture", "habitation"]:
			upgrade_hint += "\n" + UI_TEXT.attachment_effect(state, p, kind, upgrade_level - level, true)
		_set_cost_tooltip(attachment_upgrade_button, upgrade_hint, recipe, 0.0, _available_cost_resources(p))
		return
	if yard_selected:
		_refresh_local_resources(p)
		_refresh_yard_overview(p, own_system and phase == "match")
		if grouped_buildings:
			_refresh_group_yard_commands(state)
		else:
			var yard_level: int = int(p["yards"][selected_yard]["level"])
			_layout_yard_classes(yard_level, yard_level == 1, yard_level == 2, _yard_researched_kinds(state, [Vector2i(selected, selected_yard)]))
		return
	if body_selected:
		if not grouped_buildings:
			_refresh_body_overview(p)
		return
	if field_selected:
		_refresh_field_panels(state)
		return
	if gate_selected:
		_refresh_regional_gate_panel(state, gates[selected_regional_gate])
		return
	if ship_selected:
		_refresh_ship_panels(state, ship)
		return
	var owned: bool = station_selected and system_live and int(p.get("owner", 0)) == _me() and phase == "match"
	_refresh_colony_choices(state, p, phase)
	if p.is_empty():
		info.text = "Select a system."
		raw_antimatter_label.hide()
		system_owner_label.text = ""
		population_label.text = ""
		population_delta_label.text = ""
		return
	var owner: int = int(p["owner"])
	var name_text: String = "Neutral" if owner == 0 else _empire_name(owner)
	info.text = ("Space Station · " if building_selection_kind == "station" and not p.has("deep_space_position") else "") + _system_name(selected)
	info.tooltip_text = info.text + (" · Home" if bool(p["home"]) else "")
	if station_selected and ECONOMY.has_station(p):
		info.tooltip_text += "\nSpace Station · %.0f / %.0f HP" % [float(p["station"]["hp"]), ECONOMY.station_max_hp(p)]
	system_owner_label.text = name_text
	system_owner_label.tooltip_text = system_owner_label.text
	system_owner_label.add_theme_color_override("font_color", _empire_color(owner).lerp(HUD.MUTED, 0.28))
	if neutral_system_details.visible:
		_refresh_neutral_system_details(p)
	_refresh_local_resources(p)
	if building_selection_kind == "station" and not grouped_buildings:
		_refresh_station_queue(p, owned)
	if owned_station:
		_refresh_station_primary(p, owned)
		_refresh_station_build(p, owned)
		_refresh_attachment_build(p)

func _set_production_bonus(label: Label, p: Dictionary, resource: String, neutral_preview: bool = false) -> void:
	if neutral_preview and not ECONOMY.production_available(p, resource):
		label.text = "N/A"
		label.add_theme_color_override("font_color", HUD.MUTED)
		label.tooltip_text = "Planetary %s production unavailable" % HUD.resource_name(resource).to_lower()
		return
	var delta: int = roundi(100.0 * ECONOMY.production_modifier(p, resource)) - 100
	label.text = ("0%" if neutral_preview else "—") if delta == 0 else "%+d%%" % delta
	label.add_theme_color_override("font_color", HUD.ACCENT if delta > 0 else (Color("#e4a479") if delta < 0 else HUD.MUTED))
	if neutral_preview:
		label.tooltip_text = "%s production modifier relative to base output" % HUD.resource_name(resource)

func _refresh_local_resources(p: Dictionary) -> void:
	for resource in ECONOMY.RESOURCES:
		production_values[resource]["level"].text = str(ECONOMY.station_production_level(p, resource))
		var annual: float = ECONOMY.rate(p, resource)
		var delta_label: Label = production_values[resource]["rate"]
		MATCH_RESOURCE_HUD.set_resource_delta(delta_label, annual)
	raw_antimatter_label.hide()
	population_label.text = UI_TEXT.compact_amount(float(p.get("population", 0.0)))
	MATCH_RESOURCE_HUD.set_population_delta(population_delta_label, MATCH_RESOURCE_HUD.local_population_rate(p))

func _system_name(index: int) -> String:
	var state: Dictionary = _state()
	var names: Array = state.get("map", {}).get("names", [])
	if index >= names.size() and index < state.get("planets", []).size() and state["planets"][index].has("deep_space_position"):
		return "Deep-Space Station"
	return str(names[index]) if index >= 0 and index < names.size() else "Unknown"

func _refresh_match_result(state: Dictionary) -> void:
	if not is_instance_valid(match_result_dialog):
		return
	var result: Dictionary = state.get("match_result", {})
	if not result.is_empty() and not match_result_shown:
		# Let terminal communications finish before the result popup covers
		# the playfield. The scene still processes while simulation speed is 0.
		if result.get("reason") in ["campaign_complete", "campaign_failed"] and (campaign_radio.playing or Time.get_ticks_msec() < campaign_radio_read_until or not campaign_radio_queue.is_empty() or campaign_radio_seen.size() < state.get("campaign_mission", {}).get("messages", []).size()):
			return
		match_result_shown = true
		if is_instance_valid(codex):
			codex.hide()
		var team: int = int(result["team"])
		var winner: int = int(result.get("winner", team))
		match_result_dialog.title = "Match summary"
		match_result_dialog.dialog_text = ""
		var outcome: String = "Draw" if team == 0 else ("%s wins!" % _empire_name(winner) if result.has("winner") else "Team %d wins!" % team)
		var reason: String = "Conquest"
		if result.get("reason", "") == "campaign_preview":
			outcome = "Mission complete"
			reason = "Campaign preview — automatic victory"
		elif result.get("reason", "") == "campaign_complete":
			outcome = "Mission complete"
			reason = "Campaign objectives completed"
		elif result.get("reason", "") == "campaign_failed":
			outcome = "Mission failed"
			reason = "Expedition lost"
		elif result.get("reason", "") == "favor":
			reason = "%.0f Imperial favor" % ECONOMY.IMPERIAL_FAVOR_MAX
		elif result.get("reason", "") == "territory":
			reason = "Held 60% of star systems for 60 seconds"
		elif result.get("reason", "") == "conquest" and ECONOMY.conquest_enabled(state):
			reason = "Last faction with stations"
		elif result.get("reason", "") == "imperial_capital":
			reason = "Imperial capital destroyed"
		if team == 0 and result.get("reason", "") != "campaign_failed":
			reason = "No surviving victor"
		match_result_dialog.ok_button_text = "Review map"
		_build_result_statistics(state, outcome, reason)
		match_result_available.show()
		if not _match_menu_open():
			_open_match_results.call_deferred()
	elif result.is_empty() and state.get("eliminated", []).has(_me()) and not defeated_shown:
		defeated_shown = true
		if is_instance_valid(codex):
			codex.hide()
		result_statistics.hide()
		match_result_dialog.title = "Observe the match"
		match_result_dialog.dialog_text = "Your empire’s campaign has ended.\nYour remaining ships will continue autonomously."
		match_result_dialog.ok_button_text = "Observe match"
		match_result_dialog.popup_centered.call_deferred(Vector2i(320, 140))

func _open_match_results() -> void:
	if is_instance_valid(result_retry_checkpoint):
		result_retry_checkpoint.visible = session.can_retry_campaign_checkpoint()
	if is_instance_valid(result_next_mission):
		result_next_mission.visible = session.next_campaign_briefing_chapter() > 0
	var available: Vector2 = get_viewport_rect().size
	var target := Vector2i(mini(900, int(available.x) - 32), mini(700, int(available.y) - 32))
	result_statistics.custom_minimum_size = Vector2(maxi(200, target.x - 50), maxi(100, target.y - 110))
	match_result_dialog.popup_centered(target)

func _result_label(parent: Container, value: String, tint: Color = Color.WHITE) -> Label:
	var label := Label.new()
	label.text = value
	label.add_theme_color_override("font_color", tint)
	parent.add_child(label)
	return label

func _build_result_statistics(state: Dictionary, outcome: String, reason: String) -> void:
	for child in result_content.get_children():
		result_content.remove_child(child)
		child.queue_free()
	result_statistics.show()
	var banner := _result_label(result_content, outcome, HUD.ACCENT)
	banner.add_theme_font_size_override("font_size", 24)
	banner.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_result_label(result_content, "%s  ·  %.1f minutes" % [reason, float(state.get("elapsed", 0.0)) / 60.0], HUD.MUTED)
	if state["match_result"].get("reason") in ["campaign_failed", "campaign_complete"]:
		result_action_error = _result_label(result_content, "", Color("#e9a276"))
		result_action_error.hide()
	var rows: Dictionary = state.get("match_statistics", {})
	if rows.is_empty():
		return
	var ids: Array = rows.keys()
	ids.sort_custom(func(a: int, b: int) -> bool: return float(ECONOMY.match_performance(rows[a])["total"]) > float(ECONOMY.match_performance(rows[b])["total"]))
	var tabs := TabBar.new()
	var metrics: Array[String] = ["total", "combat", "science", "economy", "fleet", "population", "systems"]
	var tab_names: Array[String] = ["Overview", "Combat", "Science", "Economy", "Fleet", "Population", "Systems"]
	var headings: Array[String] = ["Total score", "Combat score", "Science score", "Economy score", "Fleet strength (max HP)", "Population", "Owned systems"]
	if ECONOMY.match_used_favor(state):
		metrics.append("favor")
		tab_names.append("Favor")
		headings.append("Imperial favor")
	for heading in tab_names:
		tabs.add_tab(heading)
	result_content.add_child(tabs)
	var graph_heading := _result_label(result_content, "Total score", HUD.MUTED)
	result_graph = PerformanceGraph.new()
	result_graph.custom_minimum_size = Vector2(0, 230)
	result_graph.history = state.get("match_history", [])
	for id in ids:
		result_graph.colors[id] = _empire_color(int(id))
	result_content.add_child(result_graph)
	result_content.add_child(HSeparator.new())
	_result_label(result_content, "FACTION ACCOMPLISHMENTS", HUD.ACCENT)
	var table := GridContainer.new()
	table.add_theme_constant_override("h_separation", 14)
	table.add_theme_constant_override("v_separation", 7)
	result_content.add_child(table)
	var note := _result_label(result_content, "Performance scores are informational; they do not determine victory.", HUD.MUTED)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tabs.tab_changed.connect(func(index: int) -> void:
		result_graph.metric = metrics[index]
		graph_heading.text = headings[index]
		result_graph.queue_redraw()
		_fill_result_table(table, state, rows, ids, metrics[index])
		note.visible = index < 4)
	_fill_result_table(table, state, rows, ids, "total")

func _fill_result_table(table: GridContainer, state: Dictionary, rows: Dictionary, ids: Array, metric: String) -> void:
	for child in table.get_children():
		table.remove_child(child)
		child.queue_free()
	var columns: Array = []
	match metric:
		"total":
			columns = [["Total", "score:total"], ["Combat", "score:combat"], ["Science", "score:science"], ["Economy", "score:economy"]]
		"combat":
			columns = [["Score", "score:combat"], ["Ships killed", "ships_destroyed"], ["Structures killed", "structures_destroyed"], ["Ships lost", "ships_lost"], ["Structures lost", "structures_lost"]]
		"science":
			columns = [["Score", "score:science"], ["Research (RP)", "research"], ["Projects", "technologies"]]
		"economy":
			columns = [["Score", "score:economy"], ["Mined (t)", "mined"], ["Produced (t)", "produced"], ["Trade (GC)", "trade"], ["Income (GC)", "income"]]
		"fleet":
			columns = [["Fleet HP", "history:fleet"], ["Ships built", "ships_built"], ["Ships lost", "ships_lost"]]
		"population":
			columns = [["Population", "history:population"], ["Colonies founded", "colonies"]]
		"systems":
			columns = [["Owned systems", "history:systems"], ["Colonies founded", "colonies"], ["Construction", "construction"]]
		"favor":
			columns = [["Final favor", "favor"]]
			for id in ids:
				var sources: Dictionary = ECONOMY.imperial_favor_breakdown(state, int(id))
				for source in sources:
					var column: Array = [str(source), "favor:" + str(source)]
					if not columns.has(column):
						columns.append(column)
	table.columns = columns.size() + 1
	_result_label(table, "Faction", HUD.MUTED)
	for column in columns:
		var header := _result_label(table, str(column[0]), HUD.MUTED)
		header.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var history: Array = state.get("match_history", [])
	for id in ids:
		var row: Dictionary = rows[id]
		var scores: Dictionary = ECONOMY.match_performance(row)
		var latest: Dictionary = {} if history.is_empty() else history.back()["players"].get(id, {})
		var favor_sources: Dictionary = ECONOMY.imperial_favor_breakdown(state, int(id)) if metric == "favor" else {}
		_result_label(table, "● " + _empire_name(int(id)), _empire_color(int(id)))
		for column in columns:
			var key: String = str(column[1])
			var value: float = 0.0
			if key.begins_with("score:"):
				value = float(scores.get(key.trim_prefix("score:"), 0.0))
			elif key.begins_with("history:"):
				value = float(latest.get(key.trim_prefix("history:"), 0.0))
			elif key.begins_with("favor:"):
				value = float(favor_sources.get(key.trim_prefix("favor:"), 0.0))
			elif key == "favor":
				value = ECONOMY.imperial_favor(state, int(id))
			else:
				value = float(row.get(key, 0.0))
			var fractional: bool = metric == "favor" or key in ["research", "mined", "produced"]
			var label := _result_label(table, ("%.1f" if fractional else "%.0f") % value)
			label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT

class PerformanceGraph extends Control:
	var history: Array = []
	var colors: Dictionary = {}
	var metric: String = "total"

	func _draw() -> void:
		if history.is_empty() or size.x < 100.0:
			return
		var plot := Rect2(70, 12, maxf(1.0, size.x - 100.0), maxf(1.0, size.y - 44.0))
		var low: float = 0.0
		var high: float = 1.0
		var end: float = maxf(1.0, float(history.back()["time"]))
		for sample in history:
			for id in colors:
				var value: float = float(sample["players"].get(id, {}).get(metric, 0.0))
				low = minf(low, value)
				high = maxf(high, value)
		var font: Font = HUD.BODY_FONT
		for i in range(5):
			var t: float = float(i) / 4.0
			var y: float = plot.end.y - t * plot.size.y
			draw_line(Vector2(plot.position.x, y), Vector2(plot.end.x, y), Color("#344353"))
			draw_string(font, Vector2(2, y + 4), "%.1f" % lerpf(low, high, t), HORIZONTAL_ALIGNMENT_LEFT, 65, 12, Color("#aebccd"))
			var x: float = plot.position.x + t * plot.size.x
			draw_string(font, Vector2(x - 14, plot.end.y + 20), "%.1fm" % (end * t / 60.0), HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color("#aebccd"))
		for id in colors:
			var points := PackedVector2Array()
			for sample in history:
				var value: float = float(sample["players"].get(id, {}).get(metric, 0.0))
				points.append(Vector2(plot.position.x + float(sample["time"]) / end * plot.size.x, plot.end.y - (value - low) / (high - low) * plot.size.y))
			if points.size() > 1:
				draw_polyline(points, colors[id], 2.0, true)
			elif points.size() == 1:
				draw_circle(points[0], 3.0, colors[id])

func _match_menu_open() -> bool:
	return ((is_instance_valid(match_menu) and match_menu.visible)
		or (is_instance_valid(match_options) and match_options.visible)
		or (is_instance_valid(leave_confirmation) and leave_confirmation.visible)
		or (is_instance_valid(save_browser) and save_browser.visible))

func _open_codex() -> void:
	if _match_menu_open() or codex.visible:
		return
	drag_button = 0
	formation_button = 0
	selecting_units = false
	pending_command = ""
	_refresh_command_mode()
	resource_hud.hide_hover()
	# Bound both axes by the actual match viewport, not desktop resolution.
	var available: Vector2 = get_viewport_rect().size
	var target := Vector2i(mini(1180, floori(available.x * 0.78)), mini(760, floori(available.y * 0.78)))
	codex.popup_centered(target)

func _open_menu() -> void:
	if _match_menu_open():
		return
	drag_button = 0
	formation_button = 0
	circle_drag_button = 0
	selecting_units = false
	_show_game_menu()

func _show_game_menu() -> void:
	_set_disband_confirmation([])
	session.call("set_solo_menu_paused", true)
	_refresh_game_menu_heading(_state())
	if is_instance_valid(menu_save):
		menu_save.disabled = not session.call("can_save_game")
	if is_instance_valid(menu_load):
		menu_load.disabled = not session.call("can_load_game")
	match_menu.reset_size()
	match_menu.popup_centered()
	match_menu.get_ok_button().grab_focus()

func _refresh_game_menu_heading(state: Dictionary) -> void:
	var paused: bool = session.call("solo_menu_paused") or int(state.get("time_speed", 1)) == 0
	match_menu_heading.text = "Game menu (Paused)" if paused else "Game menu"

func _return_to_game_menu() -> void:
	_show_game_menu.call_deferred()

func _resume_from_menu() -> void:
	session.call("set_solo_menu_paused", false)

func _menu_action(action: StringName) -> void:
	if action == &"results":
		match_menu.hide()
		_resume_from_menu()
		_open_match_results()
	elif action == &"options":
		match_menu.hide()
		match_settings.open_menu_popup(match_options)
	elif action == &"leave":
		match_menu.hide()
		if str(session.get("phase")) != "match" or not _state().get("match_result", {}).is_empty():
			_leave()
			return
		leave_confirmation.ok_button_text = menu_exit.text
		leave_confirmation.dialog_text = "Unsaved progress will be lost." if bool(session.get("is_solo")) else "End the match for everyone?" if multiplayer.is_server() else "Disconnect from this match?"
		leave_confirmation.popup_centered()
		leave_confirmation.get_cancel_button().grab_focus()
	elif action in [&"save", &"load"] and is_instance_valid(save_browser):
		match_menu.hide()
		save_browser.call("open", action == &"save")

func _on_save_finished(message: String, success: bool) -> void:
	if not success and not (is_instance_valid(save_browser) and save_browser.visible):
		notice_ui.post_save_error(message)

func _leave() -> void:
	if bool(session.get("is_solo")):
		session.call("leave_solo")
	elif multiplayer.is_server():
		if str(session.get("phase")) == "loading":
			session.call("cancel_loading")
		else:
			session.call("return_to_lobby")
	else:
		session.call("leave_session")
		get_tree().call_deferred("change_scene_to_file", "res://scenes/main.tscn")

func _refresh_colony_choices(state: Dictionary, p: Dictionary, phase: String) -> void:
	if ECONOMY.station_founding_enabled(state):
		send_colony_button.hide()
		send_colony_button.disabled = true
		return
	var neutral: bool = not p.is_empty() and int(p.get("owner", -1)) == 0 and phase == "match"
	send_colony_button.visible = neutral
	# A hidden target must use last-known ownership; the host still validates
	# the actual destination when the command is issued.
	var preview: Dictionary = fog_state.observed_state(state, _map_size()) if neutral else state
	var id: int = ECONOMY.nearest_idle_colony(preview, _me(), selected) if neutral else -1
	var en_route: bool = neutral and ECONOMY.colony_en_route(state, _me(), selected)
	var auto: bool = ECONOMY.colonize_autocast_enabled(state, _me(), selected)
	# Keep the right-click target enabled even without an available hull.
	send_colony_button.disabled = not neutral or state.get("eliminated", []).has(_me())
	var caption: Label = send_colony_button.get_meta("caption")
	caption.text = "Colony\nEn Route" if en_route else ("Colonize\nAuto" if auto else "Colonize")
	caption.modulate = HUD.ACCENT if auto else Color.WHITE
	var hint: String = "Colony already en route" if en_route else ("Send nearest available Colony to this sector" if id >= 0 else "No available Colonies")
	hint += "\nRight-click: send a Colony Ship as soon as one is available · Auto: " + ("On" if auto else "Off")
	var shortcut: String = str(send_colony_button.get_meta("hotkey", ""))
	command_card_ui.set_hint(send_colony_button, hint if shortcut.is_empty() else hint + "\n[" + shortcut + "]")

func _colonize_autocast_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_RIGHT and event.pressed and not send_colony_button.disabled:
		var enabled: bool = ECONOMY.colonize_autocast_enabled(_state(), _me(), selected)
		session.call("request_colonize", -3 if enabled else -2, selected)
		send_colony_button.accept_event()

func _send_colony() -> void:
	if not send_colony_button.disabled:
		# -1 requests authoritative nearest-available selection.
		session.call("request_colonize", -1, selected)

func _reset_view() -> void:
	camera.reset()
	map_canvas.queue_redraw()

# The bottom console reserves a fixed viewport, independent of selection.
func _projection_size() -> Vector2:
	if _draw_projection_active:
		return _draw_projection_size
	# Reserve the console footprint for camera framing, but let stars and
	# planets continue rendering underneath its opaque stepped panels.
	var hud_height: float = console_panel.size.y + 8.0 if is_instance_valid(console_panel) else 0.0
	return Vector2(map_canvas.size.x, maxf(1.0, map_canvas.size.y - hud_height))

func _map_resized() -> void:
	if not is_inside_tree():
		return
	_layout_match_header()
	notice_ui.layout()
	# Resize changes the world-space extent, not the requested camera target.
	camera.zoom = minf(camera.zoom, _max_zoom())
	camera.constrain(_projection_size(), _map_size())
	map_canvas.queue_redraw()
	if is_instance_valid(minimap):
		minimap.queue_redraw()

func _map_size() -> Vector2:
	if _draw_projection_active:
		return _draw_map_size
	return _state().get("map", {}).get("size", MAP.SIZE)

func _fit() -> float:
	if _draw_projection_active:
		return _draw_fit
	return camera.fit(_projection_size(), _map_size())

func _begin_draw_projection() -> void:
	_draw_projection_active = false
	_draw_projection_size = _projection_size()
	_draw_map_size = _map_size()
	_draw_fit = camera.fit(_draw_projection_size, _draw_map_size)
	_draw_world_center = camera.world_center(_draw_map_size)
	_draw_zoom = camera.zoom
	_draw_projection_active = true

func _screen_point(point: Vector2) -> Vector2:
	if _draw_projection_active:
		return _draw_projection_size * 0.5 + (point - _draw_world_center) * _draw_fit * _draw_zoom
	return camera.screen_point(point, _projection_size(), _map_size())

func _world_point(point: Vector2) -> Vector2:
	return camera.world_point(point, _projection_size(), _map_size())

func _camera_world_center() -> Vector2:
	if _draw_projection_active:
		return _draw_world_center
	return camera.world_center(_map_size())

func _camera_center() -> Vector2:
	return _projection_size() * 0.5

func _max_zoom() -> float:
	return camera.max_zoom(size.x, _projection_size(), _map_size())

func _zoom_at(point: Vector2, direction: float) -> void:
	camera.zoom_at(point, direction, size.x, _projection_size(), _map_size())
	map_canvas.queue_redraw()

func _planet_radius(index: int, state: Dictionary) -> float:
	return celestial_view.system_world_radius(index, state) * _fit() * _render_zoom()

func _draw_system(index: int, state: Dictionary, pos: Vector2, radius: float, tint: Color, remembered_time: float = -1.0) -> float:
	if not Rect2(Vector2.ZERO, map_canvas.size).grow(radius + 32.0).has_point(pos):
		return 0.0
	var system: Dictionary = state["planets"][index]
	var remembered: bool = remembered_time >= 0.0
	var orbit_elapsed: float = remembered_time if remembered else celestial_view.orbit_time(state)
	var color: Color = celestial_view.planet_color(system)
	var star_radius: float = celestial_view.star_draw_radius(radius)
	var star_color: Color = Color("#fff0c4").lerp(color.lightened(0.25), 0.30) if ECONOMY.has_planets(system) else Color("#8ea2bc")
	var detail: float = celestial_view.planet_detail_opacity(index, radius)
	var bodies: Array = celestial_view.system_visual(index, state)["bodies"]
	for slot in range(bodies.size()):
		var body: Dictionary = bodies[slot]
		var point: Vector2 = pos + celestial_view.body_position(body, radius, orbit_elapsed)
		var body_radius: float = radius * float(body["size"]) * 0.55
		if Rect2(Vector2.ZERO, map_canvas.size).grow(body_radius).has_point(point):
			celestial_view.draw_lit_body(map_canvas, Vector2i(index, slot), body, point, body_radius, 1.0, world_batches.planet_material(body))
			if detail > 0.001:
				planet_traffic.draw_planet_buildings(system, bodies, slot, point, body_radius, detail, float(state["elapsed"]), remembered)
				if system.get("pds", {}).has(slot):
					celestial_view.draw_pds_frame(point, body_radius, detail, map_canvas)
					if detail >= 0.5:
						_draw_damage_bar(point, body_radius + 4.0, float(system["pds"][slot].get("hp", ECONOMY.PDS_HP)) / ECONOMY.PDS_HP)
				if (index == selected and selected_body == slot) or (building_selection_kind == "pds" and selected_buildings.has(Vector2i(index, slot))):
					world_batches.draw_selection_ring(point, body_radius + 4.0, Color(HUD.ACCENT, detail))
					map_canvas.draw_string(get_theme_default_font(), point + Vector2(-90.0, -body_radius - 7.0), _body_name(index, slot) + " · " + str(body.get("type", "Desolate")), HORIZONTAL_ALIGNMENT_CENTER, 180, 12, Color(HUD.TEXT, detail))
	if not remembered:
		planet_traffic.draw_upgrade_deliveries(state, index, pos, radius, detail)
	celestial_view.draw_star(index, pos, star_radius, star_color, not ECONOMY.has_planets(system), map_canvas, remembered_time if remembered else visual_clock)
	if bool(system.get("station", {}).get("dyson_sphere", false)):
		celestial_view.draw_pds_frame(pos, star_radius * 1.18, 1.0, map_canvas)
		map_canvas.draw_arc(pos, star_radius * 1.35, 0.0, TAU, 48, Color("#e5b66c"), 1.5, true)
	if detail < 0.5:
		var defense_health: float = 1.0
		for battery in system.get("pds", {}).values():
			defense_health = minf(defense_health, float(battery.get("hp", ECONOMY.PDS_HP)) / ECONOMY.PDS_HP)
		_draw_damage_bar(pos, star_radius + 4.0, defense_health)
	if detail < 0.999 and not system.get("pds", {}).is_empty():
		map_canvas.draw_arc(pos, star_radius + 3.0, -PI * 0.8, PI * 0.8, 18, Color(Color("#bdcbd6"), 1.0 - detail), 1.5, true)
	if detail < 0.999:
		# A small battery marker stays on its actual planet even at overview zoom.
		for slot in system.get("pds", {}):
			if int(slot) >= 0 and int(slot) < bodies.size():
				var point: Vector2 = pos + celestial_view.body_position(bodies[int(slot)], radius, orbit_elapsed)
				map_canvas.draw_circle(point, 2.0, Color(Color("#bdcbd6"), 1.0 - detail), true)
	if detail < 0.3 and building_selection_kind == "pds":
		# Retain a selection marker when F frames a distant battery group and
		# the individual planet surfaces are subpixel at overview zoom.
		for slot in system.get("pds", {}):
			if selected_buildings.has(Vector2i(index, int(slot))) and int(slot) < bodies.size():
				var point: Vector2 = pos + celestial_view.body_position(bodies[int(slot)], radius, orbit_elapsed)
				world_batches.draw_selection_ring(point, 6.0)
	if _show_system_rings(index):
		map_canvas.draw_arc(pos, maxf(5.0, star_radius) + 3.0, 0.0, TAU, 48, Color(tint, 0.65), 1.5, true)
	return detail

func _empire_color_index(owner: int) -> int:
	if owner == 0:
		return 0
	var roster: Dictionary = session.get("players")
	return clampi(int(roster.get(owner, {}).get("color", 0)), 0, RULES.MAX_PLAYERS)

func _overview_flag_color(owner: int) -> Color:
	return Color("#8b2028") if owner == ECONOMY.PIRATE_OWNER else _empire_color(owner).lightened(0.18)

func _empire_color(owner: int) -> Color:
	if ECONOMY.is_imperial_owner(_state(), owner):
		return ECONOMY.IMPERIAL_COLOR
	if owner == ECONOMY.PIRATE_OWNER:
		return Color("#85888b")
	return COLORS[_empire_color_index(owner)]


func _star_hit(point: Vector2, state: Dictionary) -> int:
	var hit: int = -1
	var nearest: float = INF
	var points: Array = state["map"]["points"]
	for index in range(points.size()):
		if not fog_state.discovered(state, _me(), "planets", index):
			continue
		var distance: float = point.distance_to(_screen_point(points[index]))
		if distance <= maxf(9.0, celestial_view.star_draw_radius(_planet_radius(index, state))) and distance < nearest:
			hit = index
			nearest = distance
	return hit

func _body_hit(point: Vector2, state: Dictionary) -> Vector2i:
	var hit := Vector2i(-1, -1)
	var nearest: float = INF
	for index in range(ECONOMY.navigation_system_count(state["map"])):
		if not fog_state.discovered(state, _me(), "planets", index) or not _fog_visible(state["map"]["points"][index]):
			continue
		var radius: float = _planet_radius(index, state)
		if celestial_view.planet_detail_opacity(index, radius) < 0.3:
			continue
		var center: Vector2 = _screen_point(state["map"]["points"][index])
		if point.distance_to(center) > radius + 32.0:
			continue
		var bodies: Array = celestial_view.system_visual(index, state)["bodies"]
		for slot in range(bodies.size()):
			var body: Dictionary = bodies[slot]
			var position: Vector2 = center + celestial_view.body_position(body, radius, celestial_view.orbit_time(state))
			var body_radius: float = radius * float(body["size"]) * 0.55
			var distance: float = point.distance_to(position)
			if distance <= body_radius + 3.0 and distance < nearest:
				hit = Vector2i(index, slot)
				nearest = distance
	return hit

func _yard_hit(point: Vector2, state: Dictionary) -> Vector2i:
	if _ship_scale(true) < STRUCTURE_VIEW.MODULE_DETAIL_SCALE:
		return Vector2i(-1, -1)
	var hit := Vector2i(-1, -1)
	var nearest: float = INF
	var elapsed: float = celestial_view.orbit_time(state)
	for index in range(state["planets"].size()):
		var accessible: bool = fog_state.station_visible(state, index, _map_size()) if state["planets"][index].has("deep_space_position") else fog_state.discovered(state, _me(), "planets", index)
		if not accessible:
			continue
		for slot in range(state["planets"][index]["yards"].size()):
			var scale: float = _ship_scale(true) * pow(1.2, int(state["planets"][index]["yards"][slot]["level"]) - 1)
			var port: int = ECONOMY.shipyard_port(state["planets"][index], slot)
			var center: Vector2 = _screen_point(STRUCTURE_VIEW.port_visual_position(state, index, port, elapsed))
			var axis: Vector2 = Vector2.from_angle(ECONOMY.station_port_angle(port, elapsed))
			var offset: Vector2 = point - center
			if not _fog_visible(ECONOMY.shipyard_position(state, index, slot, elapsed)):
				continue
			var distance: float = offset.length_squared()
			if absf(offset.dot(axis)) <= HULL_ART.SHIPYARD_HALF_WIDTH * scale + 3.0 and absf(offset.dot(axis.orthogonal())) <= HULL_ART.SHIPYARD_HALF_LENGTH * scale + 3.0 and distance < nearest:
				nearest = distance
				hit = Vector2i(index, slot)
	return hit

func _station_radius() -> float:
	# Scale the projected art, not its orbital position or simulation radius.
	return HULL_ART.STATION_RADIUS * _fit() * _render_zoom()

func _station_hit(point: Vector2, state: Dictionary) -> int:
	var hit: int = -1
	var nearest: float = INF
	for index in range(state["planets"].size()):
		if not fog_state.station_visible(state, index, _map_size()):
			continue
		var center: Vector2 = _screen_point(ECONOMY.station_position(state, index, celestial_view.orbit_time(state)))
		var distance: float = point.distance_to(center)
		var hit_radius: float = _station_radius() + 3.0
		if WORLD_RENDER_BATCHES.ship_flag_opacity(_ship_scale()) > 0.0:
			hit_radius = maxf(hit_radius, WORLD_RENDER_BATCHES.STATION_FLAG_RADIUS + 5.0)
		if distance <= hit_radius and distance < nearest:
			hit = index
			nearest = distance
	return hit

func _clear_building_selection() -> void:
	selected_regional_gate = -1
	global_army_selection = false
	parked_building_types.clear()
	selected_buildings = {}
	building_selection_kind = ""
	selected_attachment_port = -1
	_clear_empty_station_port()

func _clear_empty_station_port() -> void:
	if selected_empty_port > 0:
		selected_empty_port = 0
		station_card = "primary"

func _build_control_group_strip() -> void:
	control_group_strip = HBoxContainer.new()
	control_group_strip.z_index = 4
	control_group_strip.theme = HUD.compact()
	control_group_strip.add_theme_constant_override("separation", 2)
	add_child(control_group_strip)
	control_group_strip.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
	control_group_strip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	console_center.resized.connect(_layout_control_group_strip)
	console_center_spacer.resized.connect(_layout_control_group_strip)
	console_center_spacer.item_rect_changed.connect(_layout_control_group_strip)
	for number in [1, 2, 3, 4, 5, 6, 7, 8, 9, 0]:
		var button := _button(str(number), _recall_control_group.bind(number), control_group_strip)
		button.focus_mode = Control.FOCUS_NONE
		button.custom_minimum_size = Vector2(CONTROL_GROUP_MANAGER.EMPTY_GROUP_WIDTH, 24)
		button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		button.clip_text = true
		button.expand_icon = true
		button.add_theme_constant_override("icon_max_width", CONTROL_GROUP_MANAGER.GROUP_ICON_WIDTH)
		button.add_theme_font_size_override("font_size", 11)
		button.disabled = true
		control_group_manager.control_group_buttons[number] = button
	control_group_strip.minimum_size_changed.connect(_layout_control_group_strip, CONNECT_DEFERRED)
	_layout_control_group_strip()

func _layout_control_group_strip() -> void:
	if not is_instance_valid(control_group_strip):
		return
	var left: float = console_center_spacer.global_position.x
	var right: float = console_center.global_position.x + console_center.size.x
	if is_instance_valid(selection_inspector.preview_slot):
		right = selection_inspector.preview_slot.global_position.x + selection_inspector.preview_slot.size.x
	var bottom: float = console_center_spacer.global_position.y + console_center_spacer.size.y + console_center.get_theme_constant("separation") - 3.0
	var group_min: float = control_group_strip.get_combined_minimum_size().x
	var group_right: float = right
	var group_bottom: float = bottom
	if is_instance_valid(global_selection_strip):
		global_selection_strip.size = global_selection_strip.get_combined_minimum_size()
		global_selection_strip.global_position = Vector2(right - global_selection_strip.size.x, bottom - global_selection_strip.size.y)
		group_right = global_selection_strip.global_position.x - 6.0
		# At very narrow widths keep both strips usable without overlapping.
		if group_right - left < group_min:
			group_right = right
			group_bottom = global_selection_strip.global_position.y - 3.0
	var strip_width: float = maxf(group_min, group_right - left)
	control_group_strip.size = Vector2(strip_width, 26.0)
	control_group_strip.global_position = Vector2(left + maxf(0.0, (group_right - left - control_group_strip.size.x) * 0.5), group_bottom - control_group_strip.size.y)

func _prune_control_group(state: Dictionary, group: Dictionary) -> Dictionary:
	return control_group_manager.prune(state, group, _me(), _building_valid)

func _current_control_group(state: Dictionary) -> Dictionary:
	if not selected_units.is_empty():
		return _prune_control_group(state, {"kind": "units", "ids": selected_units})
	if not selected_buildings.is_empty():
		return _prune_control_group(state, {"kind": building_selection_kind, "refs": selected_buildings})
	if selected < 0 or selected >= state.get("planets", []).size():
		return {}
	var kind: String = "shipyard" if selected_yard >= 0 else "planet" if selected_body >= 0 else "system"
	var ref := Vector2i(selected, selected_yard if selected_yard >= 0 else selected_body if selected_body >= 0 else 0)
	return _prune_control_group(state, {"kind": kind, "refs": {ref: selected_yard_count if kind == "shipyard" else 0}})

func _assign_control_group(number: int, additive: bool = false) -> void:
	last_control_group_recall = -1
	var state: Dictionary = _state()
	control_group_manager.assign(state, number, _current_control_group(state), additive, _me(), _building_valid)
	_refresh_control_groups(state)

func _refresh_control_groups(state: Dictionary) -> void:
	control_group_manager.refresh(state, _me(), _building_valid, hull_art, command_card_ui)

func _recall_control_group(number: int, additive: bool = false) -> void:
	var state: Dictionary = _state()
	var group: Dictionary = _prune_control_group(state, control_group_manager.control_groups.get(number, {}))
	if group.is_empty():
		_refresh_control_groups(state)
		return
	var now: int = Time.get_ticks_msec()
	var center_group: bool = not additive and last_control_group_recall == number and now - last_control_group_recall_ms <= 400
	last_control_group_recall = number if not additive and not center_group else -1
	last_control_group_recall_ms = now
	var kind: String = group["kind"]
	var previous: Dictionary = _current_control_group(state) if additive else {}
	_clear_building_selection()
	selected = -1
	selected_body = -1
	selected_yard = -1
	selected_field = -1
	selected_rock = -1
	selected_ship_id = -1
	selected_units.clear()
	camera.following = false
	pending_command = ""
	formation_button = 0
	if kind == "units":
		if previous.get("kind", "") == kind:
			selected_units.assign(previous["ids"])
		for id in group["ids"]:
			if not selected_units.has(id):
				selected_units.append(id)
		selected_ship_id = selected_units[0]
	else:
		var refs: Dictionary = group["refs"].duplicate()
		if previous.get("kind", "") == kind and kind in ["shipyard", "station", "pds"]:
			refs.merge(previous["refs"])
		var first: Vector2i = refs.keys()[0]
		_set_building_primary(state, first, kind)
		if kind == "planet":
			selected_body = first.y
		elif kind in ["shipyard", "station", "pds", "attachment"]:
			building_selection_kind = kind
			selected_buildings = refs
	_refresh_command_mode()
	_refresh()
	if center_group:
		# Center once at the existing zoom without enabling persistent follow.
		_follow_selection(state, _ship_poses(state), true)
		_position_territory()
		map_canvas.queue_redraw()

func _building_valid(state: Dictionary, ref: Vector2i, kind: String, expected_count: int = -1) -> bool:
	var planets: Array = state.get("planets", [])
	if ref.x < 0 or ref.x >= planets.size() or ref.y < 0:
		return false
	var system: Dictionary = planets[ref.x]
	if kind == "attachment":
		var module: Dictionary = ECONOMY.attachment_at_port(system, ref.y)
		return not module.is_empty() and (expected_count < 0 or int(module.get("id", -1)) == expected_count) and fog_state.station_visible(state, ref.x, _map_size()) and _fog_visible(ECONOMY.shipyard_port_position(state, ref.x, ref.y, celestial_view.orbit_time(state)))
	if kind == "station":
		return ref.y == 0 and fog_state.station_visible(state, ref.x, _map_size())
	if kind == "shipyard":
		return ref.y < system["yards"].size() and (expected_count < 0 or expected_count == system["yards"].size()) and _fog_visible(ECONOMY.shipyard_position(state, ref.x, ref.y, float(state["elapsed"])))
	return kind == "pds" and fog_state.discovered(state, _me(), "planets", ref.x) and _fog_visible(state["map"]["points"][ref.x]) and system.get("pds", {}).has(ref.y)

func _building_world(state: Dictionary, ref: Vector2i, kind: String) -> Vector2:
	if kind == "attachment":
		var module: Dictionary = ECONOMY.attachment_at_port(state["planets"][ref.x], ref.y)
		return STRUCTURE_VIEW.port_visual_position(state, ref.x, ref.y, celestial_view.orbit_time(state), ECONOMY.attachment_variant(module))
	if kind == "shipyard":
		var port: int = ECONOMY.shipyard_port(state["planets"][ref.x], ref.y)
		return STRUCTURE_VIEW.port_visual_position(state, ref.x, port, celestial_view.orbit_time(state))
	if kind == "station":
		return ECONOMY.station_position(state, ref.x, celestial_view.orbit_time(state))
	var body: Dictionary = celestial_view.system_visual(ref.x, state)["bodies"][ref.y]
	return (state["map"]["points"][ref.x] as Vector2) + celestial_view.body_position(body, celestial_view.system_world_radius(ref.x, state), celestial_view.orbit_time(state))

func _selected_yards(state: Dictionary, owned_only: bool = false) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	if building_selection_kind == "shipyard":
		for ref in selected_buildings:
			if _building_valid(state, ref, "shipyard", int(selected_buildings[ref])) and (not owned_only or int(state["planets"][ref.x]["owner"]) == _me()):
				result.append(ref)
	else:
		var ref := Vector2i(selected, selected_yard)
		if _building_valid(state, ref, "shipyard", selected_yard_count) and (not owned_only or int(state["planets"][ref.x]["owner"]) == _me()):
			result.append(ref)
	return result

func _set_building_primary(state: Dictionary, ref: Vector2i, kind: String) -> void:
	_clear_empty_station_port()
	selected = ref.x
	selected_attachment_port = ref.y if kind == "attachment" else -1
	selected_yard = ref.y if kind == "shipyard" else -1
	selected_body = ref.y if kind == "pds" else -1
	selected_yard_count = state["planets"][ref.x]["yards"].size()
	selected_units.clear()
	selected_ship_id = -1
	selected_field = -1
	selected_rock = -1

func _select_building_ref(ref: Vector2i, kind: String) -> void:
	var state: Dictionary = _state()
	if not _building_valid(state, ref, kind, int(selected_buildings.get(ref, -1))):
		return
	_clear_building_selection()
	_set_building_primary(state, ref, kind)
	if kind in ["station", "attachment"]:
		building_selection_kind = kind
		selected_buildings[ref] = int(ECONOMY.attachment_at_port(state["planets"][ref.x], ref.y).get("id", -1)) if kind == "attachment" else 0
	camera.following = false
	pending_command = ""
	_refresh()

func _select_visible_buildings(state: Dictionary, first: Vector2i, kind: String) -> void:
	building_selection_kind = kind
	selected_buildings[first] = state["planets"][first.x]["yards"].size()
	for index in range(state["planets"].size()):
		var system: Dictionary = state["planets"][index]
		var deep_space: bool = system.has("deep_space_position")
		if not (fog_state.station_visible(state, index, _map_size()) if deep_space else fog_state.discovered(state, _me(), "planets", index)):
			continue
		if kind == "pds" and (deep_space or celestial_view.planet_detail_opacity(index, _planet_radius(index, state)) < 0.3):
			continue
		var slots: Array = range(system["yards"].size()) if kind == "shipyard" else ([0] if ECONOMY.has_station(system) else []) if kind == "station" else system.get("pds", {}).keys()
		for slot in slots:
			var ref := Vector2i(index, int(slot))
			if _building_valid(state, ref, kind) and _in_visible_playfield(_screen_point(_building_world(state, ref, kind))):
				selected_buildings[ref] = system["yards"].size()

func _in_visible_playfield(point: Vector2) -> bool:
	# The center recess exposes a little more map than the reserved camera
	# viewport. Include that space but not objects obscured by the console.
	var global_point: Vector2 = map_canvas.get_global_transform() * point
	if is_instance_valid(global_selection_strip) and global_selection_strip.get_global_rect().has_point(global_point):
		return false
	if is_instance_valid(control_group_strip) and control_group_strip.get_global_rect().has_point(global_point):
		return false
	for panel in [minimap, match_timer_panel, lens_column, overview_panel, inspector_panel]:
		if panel.visible and panel.get_global_rect().has_point(global_point):
			return false
	return Rect2(Vector2.ZERO, map_canvas.size).has_point(point)

func _prune_building_selection(state: Dictionary) -> void:
	for kind in parked_building_types.keys():
		var refs: Dictionary = parked_building_types[kind]
		for ref in refs.keys():
			if not _building_valid(state, ref, kind, int(refs[ref])):
				refs.erase(ref)
		if refs.is_empty():
			parked_building_types.erase(kind)
	if building_selection_kind.is_empty():
		return
	for ref in selected_buildings.keys():
		if not _building_valid(state, ref, building_selection_kind, int(selected_buildings[ref])):
			selected_buildings.erase(ref)
	if selected_buildings.is_empty() and not parked_building_types.is_empty():
		building_selection_kind = parked_building_types.keys()[0]
		selected_buildings = parked_building_types[building_selection_kind]
		parked_building_types.erase(building_selection_kind)
		_set_building_primary(state, selected_buildings.keys()[0], building_selection_kind)
	if selected_buildings.is_empty():
		_clear_building_selection()
		selected_yard = -1
		selected_body = -1
		camera.following = false
		return
	var current := Vector2i(selected, selected_attachment_port if building_selection_kind == "attachment" else selected_yard if building_selection_kind == "shipyard" else 0 if building_selection_kind == "station" else selected_body)
	if not selected_buildings.has(current):
		_set_building_primary(state, selected_buildings.keys()[0], building_selection_kind)

func _refresh_building_group(state: Dictionary) -> void:
	var group: bool = selected_buildings.size() > 1 or not parked_building_types.is_empty()
	building_group_panel.visible = group
	if not group:
		for button in building_group_rows.values():
			building_group_grid.remove_child(button)
			button.queue_free()
		building_group_rows.clear()
		return
	var kind: String = building_selection_kind
	building_group_title.text = "%d %s" % [selected_buildings.size(), "shipyards" if kind == "shipyard" else "space stations" if kind == "station" else "planetary defenses"]
	if not parked_building_types.is_empty():
		building_group_title.text += " · Tab"
	for ref in building_group_rows.keys():
		if not selected_buildings.has(ref) or building_group_rows[ref].get_meta("kind") != kind:
			var old: Button = building_group_rows[ref]
			building_group_grid.remove_child(old)
			old.queue_free()
			building_group_rows.erase(ref)
	for ref in selected_buildings:
		var system: Dictionary = state["planets"][ref.x]
		if not building_group_rows.has(ref):
			var row: Button = _button("", _select_building_tile.bind(ref, kind), building_group_grid)
			SELECTION_INSPECTOR.style_selection_tile(row)
			row.set_meta("kind", kind)
			building_group_rows[ref] = row
		var button: Button = building_group_rows[ref]
		var name_text: String = "%s · Shipyard %d · Lv %d" % [_system_name(ref.x), ECONOMY.shipyard_port(system, ref.y), int(system["yards"][ref.y]["level"])] if kind == "shipyard" else _system_name(ref.x) + " · Space Station" if kind == "station" else _body_name(ref.x, ref.y)
		var maximum: float = ECONOMY.station_max_hp(system) if kind == "station" else ECONOMY.PDS_HP if kind == "pds" else ECONOMY.YARD_HP * int(system["yards"][ref.y]["level"])
		var entity: Dictionary = system["station"] if kind == "station" else system["pds"][ref.y] if kind == "pds" else system["yards"][ref.y]
		var hp: float = float(entity.get("hp", maximum))
		button.icon = selection_inspector.damage_portrait(kind, int(system["owner"]), clampf(hp / maximum, 0.0, 1.0))
		var shield: float = _shield_fraction(entity)
		var shield_bar: ProgressBar = button.get_meta("shield_bar")
		shield_bar.visible = shield >= 0.0 and shield < 1.0
		shield_bar.value = maxf(0.0, shield)
		command_card_ui.set_hint(button, "%s · %.0f / %.0f HP%s" % [name_text, hp, maximum, "" if int(system["owner"]) == _me() else " · Foreign"])

func _select_building_tile(ref: Vector2i, kind: String) -> void:
	if Input.is_key_pressed(KEY_SHIFT):
		selected_buildings.erase(ref)
		_refresh()
	else:
		_select_building_ref(ref, kind)

func _refresh_group_yard_commands(state: Dictionary) -> void:
	var refs: Array[Vector2i] = _selected_yards(state, true)
	# Mixed owned selections expose unlocked ships plus any remaining
	# upgrades; ship buttons always precede the upgrade in their row.
	var display_refs: Array[Vector2i] = refs if not refs.is_empty() else _selected_yards(state)
	var max_level: int = 1
	var show_medium: bool = false
	var show_large: bool = false
	for ref in display_refs:
		var level: int = int(state["planets"][ref.x]["yards"][ref.y]["level"])
		max_level = maxi(max_level, level)
		show_medium = show_medium or level == 1
		show_large = show_large or level == 2
	_layout_yard_classes(max_level, show_medium, show_large, _yard_researched_kinds(state, display_refs))
	var available: Dictionary = {}
	for ref in refs:
		var local: Dictionary = _available_cost_resources(state["planets"][ref.x], ref.y)
		for resource in local:
			available[resource] = maxf(float(available.get(resource, 0.0)), float(local[resource]))
	for kind in ECONOMY.SHIP_KINDS:
		if not yard_commands.has(kind):
			continue
		var eligible: bool = false
		var can_toggle: bool = false
		var population_met: bool = false
		var crew_available: float = 0.0
		var operating_fit: bool = false
		var queue_space: bool = false
		for ref in refs:
			var system: Dictionary = state["planets"][ref.x]
			if not ECONOMY.council_ship_available(state, int(system["owner"]), kind):
				continue
			eligible = eligible or _yard_build_available(system, ref.y, kind)
			population_met = population_met or (ECONOMY.yard_fits(system, ref.y, kind) and ECONOMY.ship_origin_population_met(system, kind, _state()))
			if ECONOMY.yard_fits(system, ref.y, kind):
				crew_available = maxf(crew_available, ECONOMY.available_crew_population(system, ref.y, kind, state))
				if ECONOMY.shipyard_operational(system, ref.y):
					operating_fit = true
					queue_space = queue_space or ECONOMY.shipyard_queue_count(system, ref.y) < ECONOMY.SHIPYARD_QUEUE_LIMIT
			can_toggle = can_toggle or ECONOMY.yard_fits(system, ref.y, kind)
		var button: Button = yard_commands[kind]
		button.disabled = not can_toggle
		command_card_ui.set_build_available(button, eligible)
		var portrait: TextureRect = button.get_meta("portrait")
		portrait.texture = hull_art.production_icon(kind, _empire_color(_me()))
		portrait.modulate = Color.WHITE if eligible else Color(0.55, 0.55, 0.55)
		_set_cost_tooltip(button, "%s · Cost per ship\n1 per eligible yard\n%s" % [UI_TEXT.ship_kind_name(kind), UI_TEXT.ship_stats(kind)], ECONOMY.construction_cost(state["planets"][refs[0].x] if not refs.is_empty() else {}, kind, 1), float(ECONOMY.CREW_COSTS[kind]), available.merged({"Population": crew_available}, true), kind)
		if crew_available + ECONOMY.EPS < float(ECONOMY.CREW_COSTS[kind]) and not refs.is_empty():
			command_card_ui.set_hint(button, command_card_ui.hint(button) + "\nInsufficient unreserved population")
			(button as CostButton).unmet_requirements.append("Insufficient unreserved population")
		if kind == "colony_ship" and not refs.is_empty() and not population_met:
			(button as CostButton).unmet_requirements.append(UI_TEXT.colony_population_requirement())
		if not eligible:
			if refs.is_empty():
				command_card_ui.add_build_blocker(button, "Requires an owned shipyard")
			elif not can_toggle:
				command_card_ui.add_build_blocker(button, "Requires %s shipyard" % ECONOMY.size_name(ECONOMY.ship_size(kind)))
			elif not operating_fit:
				command_card_ui.add_build_blocker(button, "Matching shipyards offline — insufficient staffing")
			elif not queue_space:
				command_card_ui.add_build_blocker(button, "Matching shipyard queues full")
			else:
				command_card_ui.add_build_blocker(button, "No selected shipyard meets all requirements")
	var can_clear: bool = false
	var can_upgrade: Dictionary = {2: false, 3: false}
	for ref in refs:
		var system: Dictionary = state["planets"][ref.x]
		var next_level: int = int(system["yards"][ref.y]["level"]) + 1
		if can_upgrade.has(next_level) and _yard_can_upgrade(system, ref.y):
			can_upgrade[next_level] = true
		can_clear = can_clear or not system["yards"][ref.y].get("rally", {}).is_empty()
	for target_level in [2, 3]:
		var upgrade: Button = yard_upgrades[target_level]
		upgrade.disabled = not can_upgrade[target_level]
		command_card_ui.set_build_available(upgrade, not upgrade.disabled)
		_set_cost_tooltip(upgrade, "Upgrade eligible %s shipyards to %s\nUnlocks next ship class · Faster construction\nFully repairs each yard" % [ECONOMY.size_name(target_level - 1), ECONOMY.size_name(target_level)], ECONOMY.base_recipe_cost("yard_upgrade", target_level), 0.0, available)
		if upgrade.disabled:
			var reasons: Array[String] = []
			for ref in refs:
				var system: Dictionary = state["planets"][ref.x]
				if int(system["yards"][ref.y]["level"]) != target_level - 1:
					continue
				if not ECONOMY.shipyard_operational(system, ref.y) and not reasons.has("Insufficient shipyard staffing"):
					reasons.append("Insufficient shipyard staffing")
				if ECONOMY.shipyard_queue_count(system, ref.y) >= ECONOMY.SHIPYARD_QUEUE_LIMIT and not reasons.has("Shipyard queue full"):
					reasons.append("Shipyard queue full")
				if ECONOMY.has_queued_job(system, "yard_upgrade", str(ref.y)) and not reasons.has("Upgrade already queued"):
					reasons.append("Upgrade already queued")
			for reason in reasons:
				command_card_ui.add_build_blocker(upgrade, reason)
			command_card_ui.add_build_blocker(upgrade, "No selected shipyard meets all requirements")
	yard_commands["rally"].disabled = refs.is_empty()
	yard_commands["clear"].disabled = not can_clear
	yard_commands["dismantle"].disabled = refs.size() != 1

func _attachment_hit(point: Vector2, state: Dictionary) -> Vector2i:
	var scale: float = _ship_scale(true)
	if scale < STRUCTURE_VIEW.MODULE_DETAIL_SCALE:
		return Vector2i(-1, -1)
	var result := Vector2i(-1, -1)
	var closest: float = INF
	var elapsed: float = celestial_view.orbit_time(state)
	for index in range(state["planets"].size()):
		if not fog_state.station_visible(state, index, _map_size()):
			continue
		for module in state["planets"][index].get("attachments", []):
			var ref := Vector2i(index, int(module.get("station_slot", 0)))
			if not _building_valid(state, ref, "attachment"):
				continue
			var variant: String = ECONOMY.attachment_variant(module)
			var offset: Vector2 = point - _screen_point(STRUCTURE_VIEW.port_visual_position(state, index, ref.y, elapsed, variant))
			var distance: float = offset.length()
			var radius: float = HULL_ART.attachment_half_size(variant) * scale
			var hit: bool = distance <= radius * 1.42 + 3.0
			if HULL_ART.has_authored_sprite(variant):
				var axis: Vector2 = Vector2.from_angle(ECONOMY.station_port_angle(ref.y, elapsed))
				hit = maxf(absf(offset.dot(axis)), absf(offset.dot(axis.orthogonal()))) <= radius + 3.0
			if hit and distance < closest:
				result = ref
				closest = distance
	return result

func _can_select_station_ports(state: Dictionary) -> bool:
	if building_selection_kind not in ["station", "attachment"] and selected_yard < 0:
		return false
	if str(session.get("phase")) != "match" or not _building_valid(state, Vector2i(selected, 0), "station") or int(state["planets"][selected]["owner"]) != _me() or not ECONOMY.campaign_allows(state, _me(), "construction"):
		return false
	if building_selection_kind == "attachment":
		var ref := Vector2i(selected, selected_attachment_port)
		return _building_valid(state, ref, "attachment", int(selected_buildings.get(ref, -1)))
	if selected_yard >= 0:
		return _building_valid(state, Vector2i(selected, selected_yard), "shipyard", selected_yard_count)
	return building_selection_kind == "station"

func _empty_station_port_hit(point: Vector2, state: Dictionary) -> int:
	if not _can_select_station_ports(state):
		return 0
	var system: Dictionary = state["planets"][selected]
	var elapsed: float = celestial_view.orbit_time(state)
	for port in range(1, ECONOMY.station_port_count(system) + 1):
		if ECONOMY.attachment_port_available(system, port) and point.distance_to(structure_view.station_port_marker_center(state, selected, port, elapsed)) <= STRUCTURE_VIEW.EMPTY_PORT_RADIUS:
			return port
	return 0

func _select_empty_station_port(state: Dictionary, index: int, port: int) -> void:
	if building_selection_kind != "station" or selected != index or selected_buildings.size() != 1 or not parked_building_types.is_empty():
		var station_ref := Vector2i(index, 0)
		_clear_building_selection()
		_set_building_primary(state, station_ref, "station")
		building_selection_kind = "station"
		selected_buildings[station_ref] = 0
	selected_empty_port = port
	camera.following = false
	_refresh()

func _find_laboratory_port() -> Vector2i:
	var state: Dictionary = _state()
	var planets: Array = state.get("planets", [])
	var owner: int = _me()
	if str(session.get("phase")) != "match" or not ECONOMY.campaign_allows(state, owner, "construction"):
		return Vector2i(-1, 0)
	var fallback := Vector2i(-1, 0)
	var expansion_site := Vector2i(-1, 0)
	for index in planets.size():
		var system: Dictionary = planets[index]
		if int(system["owner"]) != owner or not _building_valid(state, Vector2i(index, 0), "station"):
			continue
		if ECONOMY.attachment_needs_expansion(system, "laboratory"):
			if expansion_site.x < 0 or index == selected:
				expansion_site = Vector2i(index, 0)
			continue
		var port: int = ECONOMY.free_attachment_port(system)
		if port > 0:
			if index == selected:
				return Vector2i(index, port)
			if fallback.x < 0:
				fallback = Vector2i(index, port)
	return fallback if fallback.x >= 0 else expansion_site

func _locate_laboratory_port() -> void:
	var ref := _find_laboratory_port()
	if ref.x < 0:
		conquest_ui.refresh(_state())
		return
	empire_ui.close()
	if ref.y > 0:
		_select_empty_station_port(_state(), ref.x, ref.y)
	else:
		_select_building_ref(ref, "station")
	_frame_starting_station(ref.x)

func _select_at(point: Vector2, additive: bool = false, double_click: bool = false) -> void:
	var state: Dictionary = _state()
	if state.is_empty() or str(session.get("phase")) != "match":
		return
	last_control_group_recall = -1
	if not additive:
		var port: int = _empty_station_port_hit(point, state)
		if port > 0:
			_select_empty_station_port(state, selected, port)
			return
	if building_selection_kind == "attachment" and additive:
		_clear_building_selection()
	if additive and not double_click and selected_units.is_empty():
		var yard: Vector2i = _yard_hit(point, state)
		var station: int = _station_hit(point, state)
		var body: Vector2i = _body_hit(point, state)
		var kind: String = "shipyard" if yard.x >= 0 else "station" if station >= 0 else "pds" if body.x >= 0 and state["planets"][body.x].get("pds", {}).has(body.y) else ""
		if not kind.is_empty():
			var ref: Vector2i = yard if kind == "shipyard" else Vector2i(station, 0) if kind == "station" else body
			if int(state["planets"][ref.x]["owner"]) == _me():
				if kind != building_selection_kind:
					if not selected_buildings.is_empty():
						parked_building_types[building_selection_kind] = selected_buildings
					selected_buildings = parked_building_types.get(kind, {})
					parked_building_types.erase(kind)
					building_selection_kind = kind
				selected_buildings[ref] = state["planets"][ref.x]["yards"].size()
				_set_building_primary(state, ref, kind)
				pending_command = ""
				_refresh()
				return
	_clear_building_selection()
	if double_click:
		additive = false
	var graph: Dictionary = ECONOMY.military_graph(state)
	var hit: int = ECONOMY.sector_at(graph, _world_point(point), ECONOMY.military_pois(state, _me()))
	# Objects have priority over the sector's background geometry.
	# Use the same interpolated physical pose for selection and rendering.
	var poses: Dictionary = _ship_poses(state)
	var picked: Dictionary = _ship_click_hit(state, poses, point)
	var next_ship: int = int(picked.get("id", -1))
	var ship_distance: float = float(picked.get("distance", INF))
	if not additive:
		var attachment_hit: Vector2i = _attachment_hit(point, state)
		if attachment_hit.x >= 0 and (next_ship < 0 or point.distance_to(_screen_point(_building_world(state, attachment_hit, "attachment"))) <= ship_distance):
			_select_building_ref(attachment_hit, "attachment")
			return
	var body_hit: Vector2i = _body_hit(point, state) if not additive else Vector2i(-1, -1)
	var yard_hit: Vector2i = _yard_hit(point, state) if not additive else Vector2i(-1, -1)
	if yard_hit.x >= 0:
		var yard_distance: float = point.distance_to(_screen_point(_building_world(state, yard_hit, "shipyard")))
		if yard_distance <= ship_distance or next_ship < 0:
			selected = yard_hit.x
			selected_yard = yard_hit.y
			selected_yard_count = state["planets"][selected]["yards"].size()
			selected_body = -1
			selected_ship_id = -1
			selected_units.clear()
			selected_field = -1
			selected_rock = -1
			camera.following = false
			if double_click:
				_select_visible_buildings(state, yard_hit, "shipyard")
			var focus: Control = get_viewport().gui_get_focus_owner()
			if is_instance_valid(focus):
				focus.release_focus()
			_refresh()
			return
	if not additive:
		var station_hit: int = _station_hit(point, state)
		if station_hit >= 0 and (next_ship < 0 or point.distance_to(_screen_point(ECONOMY.station_position(state, station_hit, celestial_view.orbit_time(state)))) < ship_distance):
			var ref := Vector2i(station_hit, 0)
			_set_building_primary(state, ref, "station")
			building_selection_kind = "station"
			selected_buildings[ref] = 0
			camera.following = false
			if double_click:
				_select_visible_buildings(state, ref, "station")
			_refresh()
			return
	if body_hit.x >= 0 and not bool(picked.get("icon", false)):
		selected = body_hit.x
		selected_yard = -1
		selected_body = body_hit.y
		camera.following = false
		selected_ship_id = -1
		selected_units.clear()
		selected_field = -1
		selected_rock = -1
		if double_click and state["planets"][selected].get("pds", {}).has(selected_body):
			_select_visible_buildings(state, body_hit, "pds")
		var focus: Control = get_viewport().gui_get_focus_owner()
		if is_instance_valid(focus):
			focus.release_focus()
		_refresh()
		return
	if additive and not selected_units.is_empty() and next_ship < 0:
		return
	selected_body = -1
	selected_yard = -1
	selected_ship_id = next_ship
	if not additive:
		selected_units.clear()
	var members: Array = picked.get("members", [])
	for craft in state["ships"]:
		if int(craft["id"]) == selected_ship_id:
			if additive and members.size() < 2 and selected_units.has(selected_ship_id):
				selected_units.erase(selected_ship_id)
				selected_ship_id = selected_units[0] if not selected_units.is_empty() else -1
			elif members.size() < 2 and not selected_units.has(selected_ship_id):
				selected_units.append(selected_ship_id)
			if double_click:
				var kind: String = str(picked.get("kind", craft["kind"]))
				var team: int = ECONOMY.combat_group(state, _me())
				if ECONOMY.combat_group(state, int(craft["owner"])) != team:
					selected_units.clear()
					selected_ship_id = -1
				for other in state["ships"]:
					var id: int = int(other["id"])
					if ECONOMY.combat_group(state, int(other["owner"])) == team and other["kind"] == kind and poses.has(id) and _in_visible_playfield(poses[id]["point"]) and not selected_units.has(id):
						selected_units.append(id)
				if not selected_units.is_empty():
					selected_ship_id = selected_units[0]
			break
	# Clicking a count marker selects its currently visible members once.
	if not double_click and members.size() >= 2:
		var remove_group: bool = additive and members.all(func(member: Variant) -> bool: return selected_units.has(int(member)))
		if not additive:
			selected_units.clear()
		for member in members:
			if remove_group:
				selected_units.erase(int(member))
			elif not selected_units.has(int(member)):
				selected_units.append(int(member))
		selected_ship_id = selected_units[0] if not selected_units.is_empty() else -1
	selected_field = -1
	selected_rock = -1
	if selected_ship_id < 0:
		var asteroid_hit: Vector2i = _asteroid_hit(point, state, false)
		if asteroid_hit.x >= 0:
			selected_field = asteroid_hit.x
			selected_rock = asteroid_hit.y
		if hit >= int(graph["system_count"]):
			hit = -1
	# Direct star hits remain selectable independently of old sector geometry.
	if selected_ship_id < 0 and selected_field < 0:
		var star: int = _star_hit(point, state)
		if star >= 0:
			hit = star
		elif not additive:
			var gates: Array = state["map"].get("gates", [])
			selected_regional_gate = REGIONAL_VIEW.hit(state["map"], point, _screen_point, _fit() * camera.zoom, func(id: int) -> bool: return not bool(gates[id].get("uncharted", false)) or fog_state.discovered(state, _me(), "gates", id))
	selected = -1 if selected_ship_id >= 0 or selected_field >= 0 or selected_regional_gate >= 0 else hit
	if not additive and not double_click and members.size() < 2:
		_voice_selected_ship(state)
	camera.following = false
	var focused: Control = get_viewport().gui_get_focus_owner()
	if is_instance_valid(focused):
		focused.release_focus()
	_refresh()

func _select_box(rect: Rect2, additive: bool) -> void:
	var state: Dictionary = _state()
	if state.is_empty() or str(session.get("phase")) != "match":
		return
	last_control_group_recall = -1
	_clear_building_selection()
	if not additive:
		selected_units.clear()
	var poses: Dictionary = _ship_poses(state)
	# Keep only commandable hulls in a box selection, including Shift-add.
	var commandable: Dictionary = {}
	for craft in state.get("ships", []):
		if _is_commandable_ship(craft):
			commandable[int(craft["id"])] = true
	for id in selected_units.duplicate():
		if not commandable.has(id):
			selected_units.erase(id)
	for craft in state.get("ships", []):
		if not commandable.has(int(craft["id"])):
			continue
		var id: int = int(craft["id"])
		if poses.has(id) and rect.has_point(poses[id]["point"]) and not selected_units.has(id):
			selected_units.append(id)
	if WORLD_RENDER_BATCHES.ship_flag_opacity(_ship_scale()) > 0.001:
		for marker in _overview_clusters(state, poses).values():
			if not rect.has_point(marker["point"]):
				continue
			for member in marker["members"]:
				var id: int = int(member)
				if commandable.has(id) and not selected_units.has(id):
					selected_units.append(id)
	selected_ship_id = selected_units[0] if not selected_units.is_empty() else -1
	camera.following = false
	selected = -1
	selected_body = -1
	selected_yard = -1
	selected_field = -1
	selected_rock = -1
	_refresh()

func _entity_hit(state: Dictionary, point: Vector2, prefer_hostile_station: bool = false) -> int:
	# Docked ships can overlap the station; its central face must remain a
	# usable deposit/attack/repair target even when a hull is docked there.
	var station: int = _station_hit(point, state)
	if station >= 0:
		var center: Vector2 = _screen_point(ECONOMY.station_position(state, station, celestial_view.orbit_time(state)))
		if (prefer_hostile_station and ECONOMY.empires_hostile(state, _me(), int(state["planets"][station]["owner"]))) or point.distance_to(center) <= maxf(5.0, _station_radius() * 0.55):
			return ECONOMY.station_target_id(state, station)
	var picked: Dictionary = _ship_click_hit(state, _ship_poses(state), point)
	var target: int = int(picked.get("id", -1))
	if station >= 0 and bool(picked.get("icon", false)) and WORLD_RENDER_BATCHES.ship_flag_opacity(_ship_scale()) > 0.001:
		var center: Vector2 = _screen_point(ECONOMY.station_position(state, station, celestial_view.orbit_time(state)))
		if point.distance_to(center) <= WORLD_RENDER_BATCHES.STATION_FLAG_RADIUS + 5.0 and point.distance_to(center) < float(picked["distance"]):
			return ECONOMY.station_target_id(state, station)
	if target != -1:
		return target
	var attachment: Vector2i = _attachment_hit(point, state)
	if attachment.x >= 0:
		return ECONOMY.attachment_target_id(ECONOMY.attachment_at_port(state["planets"][attachment.x], attachment.y))
	var yard: Vector2i = _yard_hit(point, state)
	if yard.x >= 0:
		return ECONOMY.shipyard_target_id(state, yard.x, yard.y)
	if station >= 0:
		return ECONOMY.station_target_id(state, station)
	var body: Vector2i = _body_hit(point, state)
	if body.x >= 0 and state["planets"][body.x].get("pds", {}).has(body.y):
		return ECONOMY.planetary_defense_target_id(state, body.x, body.y)
	# Commands can hit the same sensor circles drawn above fog without
	# making those hulls selectable or revealing their ship details.
	var nearest: float = 5.0
	var contact: int = -1
	for ship in state["ships"]:
		var id: int = int(ship["id"])
		if not fog_state.is_sensor_contact(id):
			continue
		var center: Vector2 = _sensor_marker_point(state, ship)
		var distance: float = point.distance_to(center)
		if distance < nearest:
			nearest = distance
			contact = id
	return contact

# Return (internal pool, rock id); pulsars retain id -1. Empty belt
# space has no selectable object. Use the same snapshot as rendering.
func _asteroid_hit(point: Vector2, state: Dictionary, mining: bool) -> Vector2i:
	var result := Vector2i(-1, -1)
	var best: float = INF
	var scale: float = _fit() * camera.zoom
	for index in range(state["map"].get("fields", []).size()):
		var field: Dictionary = state["map"]["fields"][index]
		var known: bool = fog_state.discovered(state, _me(), "fields", index)
		var distance: float = point.distance_to(_screen_point(field["position"]))
		if bool(field.get("antimatter", false)):
			if known and distance <= maxf(9.0, float(field["radius"]) * scale * 0.16) and distance < best:
				best = distance
				result = Vector2i(index, -1)
			continue
		if distance > float(field.get("rock_extent", field["radius"])) * scale + 4.0 or (mining and not known):
			continue
		var transforms: Array[Transform2D] = MAP.asteroid_orbit_transforms(field, celestial_view.orbit_time(state))
		for rock in fog_state.rock_view(index).get("live", []):
			if mining and (not bool(rock.get("surveyed", false)) or rock["resource"] == ""):
				continue
			var fraction: float = MAP.asteroid_size_fraction(rock)
			var hit_radius: float = maxf(2.5, float(rock["radius"]) * scale * sqrt(fraction))
			var d: float = point.distance_to(_screen_point(MAP.asteroid_orbit_position(rock, transforms)))
			if fraction > 0.0 and d < best and d <= hit_radius:
				best = d
				result = Vector2i(index, int(rock["id"]))
	return result

func _command_at(point: Vector2, force_position: bool = false, patrol: bool = false, move_only: bool = true, explicit_attack: bool = false, append: bool = false, contextual: bool = false, minimap_hint: Dictionary = {}) -> void:
	var state: Dictionary = _state()
	var owned: Array[int] = _selected_owned_units(state, true)
	if state.is_empty() or owned.is_empty():
		return
	var graph: Dictionary = ECONOMY.military_graph(state)
	var world: Vector2 = minimap_hint.get("world", _world_point(point))
	if not force_position and not patrol and not explicit_attack:
		var gate_id: int = int(minimap_hint.get("regional_gate", -1)) if not minimap_hint.is_empty() else REGIONAL_VIEW.hit(state["map"], point, _screen_point, _fit() * camera.zoom, func(id: int) -> bool: return not ECONOMY.regional_gate_connection(state, _me(), id).is_empty())
		if gate_id >= 0:
			var gate_order: Dictionary = {"kind": "regional_gate", "target": gate_id}
			var eligible: Array[int] = []
			for craft in state["ships"]:
				if owned.has(int(craft["id"])) and ECONOMY.unit_order_valid(state, graph, craft, gate_order, append):
					eligible.append(int(craft["id"]))
			_issue_order(eligible, gate_order, append)
			return
	if patrol:
		var anchor: int = ECONOMY.patrol_node(state, graph, _me(), world)
		var fighters: Array[int] = []
		for craft in state["ships"]:
			if owned.has(int(craft["id"])) and craft["kind"] in ECONOMY.MILITARY_KINDS:
				fighters.append(int(craft["id"]))
		if anchor >= 0:
			_issue_order(fighters, {"kind": "patrol", "target": anchor, "point": world}, append)
		return
	var target: int = -1
	if not force_position and (contextual or explicit_attack or move_only):
		target = _entity_hit(state, point, explicit_attack) if minimap_hint.is_empty() else int(minimap_hint["entity"])
	var ref: Dictionary = ECONOMY.service_targets(state).get(target, {})
	if state.has("diplomacy") and explicit_attack and not ref.is_empty():
		var other: int = int(ref.get("owner", 0))
		if other > 0 and other != _me() and not ECONOMY.empires_hostile(state, _me(), other):
			if ECONOMY.diplomatic_relation(state, _me(), other) == ECONOMY.DIPLO_NEUTRAL and ref.get("kind", "") != "pds":
				var armed_ids: Array[int] = []
				for craft in state["ships"]:
					if owned.has(int(craft["id"])) and int(craft["owner"]) == _me() and ECONOMY.armed(craft):
						armed_ids.append(int(craft["id"]))
				if not armed_ids.is_empty():
					_confirm_war(other, armed_ids, target)
			# Do not turn a rejected attack on an ally/truce into movement.
			return
	var wreck: int = -1
	if contextual and not force_position:
		wreck = _salvage_hit(state, point) if minimap_hint.is_empty() else int(minimap_hint["wreck"])
	var pile: Dictionary = state.get("salvage", {}).get(wreck, {})
	var field: int = -1
	var rock_id: int = -1
	if contextual and not force_position and not minimap_hint.is_empty():
		field = int(minimap_hint["field"])
	elif contextual and not force_position:
		var asteroid_hit: Vector2i = _asteroid_hit(point, state, true)
		field = asteroid_hit.x
		rock_id = asteroid_hit.y
	# Only a direct hit on a known neutral star is a settlement command.
	# Empty space inside a legacy sector remains an ordinary move.
	var colony_target: int = -1
	if not ECONOMY.station_founding_enabled(state) and contextual and not force_position and not explicit_attack and ref.is_empty() and field < 0 and wreck < 0:
		colony_target = _star_hit(point, state) if minimap_hint.is_empty() else int(minimap_hint.get("star", -1))
		if colony_target >= 0:
			var system: Dictionary = fog_state.system_view(state, colony_target, _map_size())
			if system.is_empty() or int(system.get("owner", -1)) != 0 or ECONOMY.has_station(system):
				colony_target = -1
	var entries: Array = []
	for craft in state["ships"]:
		var id: int = int(craft["id"])
		if not owned.has(id):
			continue
		var order: Dictionary = {}
		var armed: bool = ECONOMY.armed(craft)
		if explicit_attack and not armed:
			continue
		if not append and ECONOMY.can_recover_campaign_wreck(craft, pile):
			order = {"kind": "salvage", "target": wreck}
		elif (contextual or explicit_attack) and not ref.is_empty() and armed and (ECONOMY.hostile_hull(state, _me(), ref) or (explicit_attack and int(ref.get("owner", 0)) == ECONOMY.PIRATE_OWNER and ECONOMY.can_provoke_pirates(state, _me(), ref))):
			order = {"kind": "attack", "target": target}
		elif contextual and ref.get("entity", {}).get("kind", "") == "warp_gate" and int(ref.get("owner", -1)) == _me() and ECONOMY.warp_order_valid(state, craft, target):
			order = {"kind": "warp_travel", "target": target}
		elif (contextual or (move_only and not explicit_attack)) and ECONOMY.move_follow_target(state, _me(), ref):
			if id == target:
				continue
			order = {"kind": "follow", "target": target, "guard": contextual and craft["kind"] in ECONOMY.MILITARY_KINDS and ECONOMY.friendly_service_target(state, _me(), ref)}
		elif contextual and ref.get("kind") == "station" and ECONOMY.can_deposit(state, craft, target):
			order = {"kind": "deposit", "target": target}
		elif colony_target >= 0 and craft["kind"] == "colony_ship":
			order = {"kind": "colonize", "target": colony_target}
		elif field >= 0 and bool(state["map"]["fields"][field].get("antimatter", false)) and craft["kind"] == "science_ship" and ECONOMY.cargo_total(craft) <= ECONOMY.EPS:
			order = {"kind": "collect", "target": field}
		elif wreck >= 0:
			var drop_point: Vector2 = pile["position"]
			var destination: int = ECONOMY.patrol_node(state, graph, _me(), drop_point)
			if destination < 0:
				continue
			order = {"kind": "position", "target": destination, "point": drop_point, "move_only": move_only}
		elif field >= 0 and rock_id >= 0 and craft["kind"] == "miner" and not bool(state["map"]["fields"][field].get("antimatter", false)):
			order = {"kind": "mine", "target": field, "chunk": rock_id}
		else:
			var endpoint: Vector2 = ref.get("position", world)
			# PDS combat references are attached to the sector star. A
			# non-attack move must instead reach the clicked orbital body.
			if ref.get("kind") == "pds":
				var pds_node: int = int(ref["node"])
				endpoint = _building_world(state, Vector2i(pds_node, int(ref["slot"])), "pds")
			var destination: int = ECONOMY.patrol_node(state, graph, _me(), endpoint)
			if destination < 0:
				continue
			order = {"kind": "position", "target": destination, "point": endpoint, "move_only": move_only}
		entries.append({"ids": [id], "order": order})
	if not entries.is_empty():
		sound_mixer.play_cue("order")
		_voice_order(entries, append)
		session.call("request_unit_orders", entries, append)

func _command_kinds(state: Dictionary) -> Array[String]:
	return SELECTION_INSPECTOR.command_types(state, selected_units, _me())

func _sync_command_kind(state: Dictionary) -> void:
	var kinds: Array[String] = _command_kinds(state)
	if command_selection != selected_units or not kinds.has(command_kind):
		constructor_build_open = false
		command_selection.assign(selected_units)
		command_kind = kinds[0] if not kinds.is_empty() else ""

# Selected ship dictionaries in roster order; avoids scanning every hull
# with an Array search, and skips the roster entirely when nothing is selected.
func _selected_ship_entries(state: Dictionary) -> Array:
	if selected_units.is_empty():
		return []
	var lookup: Dictionary = {}
	for id in selected_units:
		lookup[id] = true
	var entries: Array = []
	for craft in state.get("ships", []):
		if lookup.has(int(craft["id"])):
			entries.append(craft)
	return entries

# Shared eligibility for box selection and command dispatch, independent of active type.
func _is_commandable_ship(craft: Dictionary) -> bool:
	return int(craft["owner"]) == _me() and craft.get("kind", "") not in ["warp_gate", "probe"] and not ECONOMY.is_static_structure(craft) and not ECONOMY.colony_morphing(craft)

func _command_entry(craft: Dictionary) -> bool:
	return _is_commandable_ship(craft)

func _cycle_command_kind(reverse: bool) -> bool:
	var state: Dictionary = _state()
	if not building_selection_kind.is_empty() and not parked_building_types.is_empty():
		var kinds: Array = parked_building_types.keys()
		kinds.append(building_selection_kind)
		kinds.sort()
		var next: String = kinds[posmod(kinds.find(building_selection_kind) + (-1 if reverse else 1), kinds.size())]
		parked_building_types[building_selection_kind] = selected_buildings
		selected_buildings = parked_building_types[next]
		parked_building_types.erase(next)
		building_selection_kind = next
		_set_building_primary(state, selected_buildings.keys()[0], next)
		pending_command = ""
		_refresh()
		return true
	_sync_command_kind(state)
	var kinds: Array[String] = _command_kinds(state)
	if kinds.size() < 2:
		return false
	command_kind = SELECTION_INSPECTOR.next_type(kinds, command_kind, reverse)
	constructor_build_open = false
	pending_command = ""
	formation_button = 0
	_refresh()
	return true

func _selected_repairers() -> Array[int]:
	var miners: Array[int] = []
	for craft in _selected_ship_entries(_state()):
		if _command_entry(craft) and ECONOMY.supports_autocast(craft, "repair"):
			miners.append(int(craft["id"]))
	return miners

func _selected_owned_units(state: Dictionary, all_types: bool = false) -> Array[int]:
	var owned: Array[int] = []
	for craft in _selected_ship_entries(state):
		if _is_commandable_ship(craft) and (all_types or _command_entry(craft)):
			owned.append(int(craft["id"]))
	return owned

func _any_selected_holding() -> bool:
	for craft in _selected_ship_entries(_state()):
		if _command_entry(craft) and bool(craft.get("holding", false)):
			return true
	return false

func _hold_selected() -> void:
	pending_command = ""
	var owned: Array[int] = _selected_owned_units(_state(), true)
	if not owned.is_empty():
		if Input.is_key_pressed(KEY_SHIFT):
			_issue_order(owned, {"kind": "hold"}, true)
		else:
			session.call("request_unit_hold", owned, _any_selected_holding())
	_refresh_command_mode()

func _can_target_foundation(craft: Dictionary) -> bool:
	return _command_entry(craft) and craft["kind"] == "colony_ship" and not bool(craft.get("rogue", false))

func _transform_selected() -> void:
	var state: Dictionary = _state()
	var graph: Dictionary = ECONOMY.military_graph(state)
	var ids: Array[int] = []
	if command_kind == "warp_gate":
		var gate: Dictionary = _selected_ship(state)
		var choices: Array[int] = ECONOMY.warp_gate_choices(state, _me(), int(gate.get("id", -1)))
		if not gate.is_empty() and not choices.is_empty():
			var next: int = (choices.find(int(gate.get("warp_destination", -1))) + 1) % choices.size()
			_issue_order([int(gate["id"])], {"kind": "warp_link", "target": choices[next]})
		return
	if command_kind == "science_ship":
		_warp_build_selected()
		return
	if command_kind == "colony_ship" and ECONOMY.station_founding_enabled(state):
		_arm_command("transform")
		return
	for ship in _selected_ship_entries(state):
		if _command_entry(ship) and ECONOMY.unit_order_valid(state, graph, ship, {"kind": "transform"}, Input.is_key_pressed(KEY_SHIFT)):
			ids.append(int(ship["id"]))
	if not ids.is_empty():
		_issue_order(ids, {"kind": "transform"}, Input.is_key_pressed(KEY_SHIFT))

func _warp_build_selected() -> void:
	var state: Dictionary = _state()
	var graph: Dictionary = ECONOMY.military_graph(state)
	var ids: Array[int] = []
	for craft in _selected_ship_entries(state):
		if _command_entry(craft) and ECONOMY.can_build_warp_gate(state, graph, craft):
			ids.append(int(craft["id"]))
	_issue_order(ids, {"kind": "warp_build"})

func _selected_builders() -> Array[int]:
	var ids: Array[int] = []
	for craft in _selected_ship_entries(_state()):
		if _command_entry(craft) and craft["kind"] == "construction_ship":
			ids.append(int(craft["id"]))
	return ids

func _deliver_farm_selected() -> void:
	var ids: Array[int] = []
	for ship in _selected_ship_entries(_state()):
		if ship["kind"] == "colony_ship" and _command_entry(ship) and ECONOMY.cargo_total(ship) > ECONOMY.EPS:
			ids.append(int(ship["id"]))
	pending_command = ""
	_issue_order(ids, {"kind": "unload"}, Input.is_key_pressed(KEY_SHIFT))
	_refresh_command_mode()

func _unload_selected() -> void:
	_arm_command("unload")

func _formation_orders(state: Dictionary) -> Array:
	var entries: Array = []
	var owned: Array[int] = _selected_owned_units(state, true)
	if owned.is_empty() or formation_path.is_empty():
		return entries
	var graph: Dictionary = ECONOMY.military_graph(state)
	var stroke: PackedVector2Array = formation_path
	var groups: Dictionary = {}
	for ship in state["ships"]:
		if not owned.has(int(ship["id"])) or bool(ship.get("retreating", false)) or (formation_mode == "attack" and not ECONOMY.armed(ship)) or (formation_mode == "patrol" and not ship["kind"] in ECONOMY.MILITARY_KINDS):
			continue
		var id: int = int(ship["id"])
		var element: int = id
		if not groups.has(element):
			groups[element] = []
		groups[element].append(ship)
	if groups.is_empty():
		return entries
	var dragged: bool = formation_length >= ORDER_VIEW.MIN_FORMATION_DRAG
	if not dragged:
		return entries
	var origins: Dictionary = {}
	for element in groups:
		var center: Vector2 = Vector2.ZERO
		for ship in groups[element]:
			center += ECONOMY.unit_order_origin(state, graph, ship) if formation_append and dragged else ship["position"]
		origins[element] = center / float(groups[element].size())
	var layout: Array = []
	if groups.size() == 1:
		var element: int = groups.keys()[0]
		var point: Vector2 = stroke[0]
		var heading: Vector2 = (stroke[-1] - point).normalized() if dragged else (origins[element] as Vector2).direction_to(point)
		if heading.is_zero_approx():
			heading = Vector2.RIGHT if groups[element].size() > 1 else groups[element][0].get("heading", Vector2.UP)
		layout.append({"id": element, "point": point, "heading": heading})
	else:
		layout = ECONOMY.polyline_formation_slots(origins, stroke)
	for slot in layout:
		var units: Array = groups[slot["id"]]
		var center: Vector2 = slot["point"]
		var heading: Vector2 = slot["heading"]
		var offsets: Dictionary = ECONOMY.armada_slots(units, heading) if units.size() > 1 else {}
		var ids: Array = []
		var ghosts: Array = []
		var valid: bool = true
		var command: Dictionary = {"kind": "patrol" if formation_mode == "patrol" else "position", "target": ECONOMY.patrol_node(state, graph, _me(), center), "point": center, "move_only": formation_mode != "attack", "heading": heading}
		for ship in units:
			ids.append(int(ship["id"]))
			var point: Vector2 = (center + offsets.get(int(ship["id"]), Vector2.ZERO)).clamp(Vector2.ZERO, (state["map"]["size"] as Vector2) - Vector2.ONE)
			var order: Dictionary = command.duplicate()
			order["point"] = point
			order["target"] = ECONOMY.patrol_node(state, graph, _me(), point)
			valid = ECONOMY.unit_order_valid(state, graph, ship, order, formation_append) and valid
			ghosts.append({"ids": [ship["id"]], "order": order, "hull": ship["kind"], "single_element": groups.size() == 1})
		for ghost in ghosts:
			ghost["valid"] = valid
		if not ghosts.is_empty():
			ghosts[0]["dispatch"] = {"ids": ids, "order": command}
		entries.append_array(ghosts)
	return entries

func _append_formation_point(point: Vector2, force: bool = false) -> void:
	var distance: float = formation_pointer.distance_to(point)
	if distance <= 0.0 or (distance < 2.0 and not force):
		return
	formation_pointer = point
	formation_length += distance
	if formation_path.size() >= 2048:
		formation_path.remove_at(1)
	formation_path.append(_world_point(point))

func _begin_formation(mouse: InputEventMouseButton) -> void:
	formation_button = mouse.button_index
	formation_path = PackedVector2Array([_world_point(mouse.position)])
	formation_pointer = mouse.position
	formation_length = 0.0
	formation_mode = pending_command
	formation_append = mouse.shift_pressed
	formation_force_position = mouse.alt_pressed
	selecting_units = false

func _finish_formation(point: Vector2) -> void:
	_append_formation_point(point, true)
	var entries: Array = _formation_orders(_state())
	formation_button = 0
	if entries.is_empty() or formation_length < ORDER_VIEW.MIN_FORMATION_DRAG:
		_command_at(point, formation_force_position, formation_mode == "patrol", formation_mode not in ["attack", "patrol"], formation_mode == "attack", formation_append, formation_mode.is_empty())
	else:
		var valid: Array = []
		for entry in entries:
			if entry["valid"] and entry.has("dispatch"):
				valid.append(entry["dispatch"])
		if not valid.is_empty():
			sound_mixer.play_cue("order")
			_voice_order(valid, formation_append)
			session.call("request_unit_orders", valid, formation_append)
	if not formation_append:
		pending_command = ""
		_refresh_command_mode()

func _map_input(event: InputEvent) -> void:
	if developer_tools.music_dialog_open() or _match_menu_open() or (is_instance_valid(codex) and codex.visible):
		return
	if (notice_ui.contains_point(map_canvas.get_global_mouse_position()) or conquest_ui.notifications_contain(map_canvas.get_global_mouse_position())):
		return
	if direct_control_id >= 0:
		if event is InputEventMouseButton:
			var pilot_mouse: InputEventMouseButton = event
			if pilot_mouse.button_index == MOUSE_BUTTON_LEFT:
				direct_fire_held = pilot_mouse.pressed
				if pilot_mouse.pressed:
					direct_click_aim = _world_point(pilot_mouse.position)
					direct_fire_pending = true
					direct_input_elapsed = 0.1
			elif pilot_mouse.pressed and pilot_mouse.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
				_zoom_at(map_canvas.size * 0.5, match_settings.wheel_zoom_percent / 100.0 * (1.0 if pilot_mouse.button_index == MOUSE_BUTTON_WHEEL_UP else -1.0))
		map_canvas.accept_event()
		return
	if event is InputEventMouseButton:
		var mouse: InputEventMouseButton = event
		if mouse.button_index == MOUSE_BUTTON_LEFT and mouse.pressed and notice_ui.jump_tactical_alert(mouse.position):
			map_canvas.accept_event()
			return
		if mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT] and pending_command == "guard":
			if mouse.pressed and circle_drag_button == 0:
				circle_drag_button = mouse.button_index
				circle_drag_screen = mouse.position
				circle_drag_center = _world_point(mouse.position)
				circle_drag_edge = circle_drag_center
			elif not mouse.pressed and circle_drag_button == mouse.button_index:
				_finish_guard_circle(mouse.position, mouse.shift_pressed)
			map_canvas.queue_redraw()
			map_canvas.accept_event()
			return
		if mouse.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
			# Either button can confirm an armed order; ordinary right drag
			# still forms a move line and ordinary left drag selects.
			if formation_button != 0:
				if mouse.button_index != formation_button and mouse.pressed:
					formation_button = 0
					pending_command = ""
					_refresh_command_mode()
				else:
					if mouse.button_index == formation_button and not mouse.pressed:
						_finish_formation(mouse.position)
					map_canvas.queue_redraw()
					map_canvas.accept_event()
					return
			if mouse.pressed and (pending_command in ["move", "attack", "patrol"] or (mouse.button_index == MOUSE_BUTTON_RIGHT and pending_command.is_empty() and selected_yard < 0)):
				_begin_formation(mouse)
				map_canvas.queue_redraw()
				map_canvas.accept_event()
				return
		match mouse.button_index:
			MOUSE_BUTTON_MIDDLE:
				if mouse.pressed and mouse.double_click:
					drag_button = 0
					camera.toggle_quick_zoom(mouse.position, size.x, _projection_size(), _map_size())
				elif mouse.pressed:
					camera.following = false
					drag_button = MOUSE_BUTTON_MIDDLE
				else:
					drag_button = 0
			MOUSE_BUTTON_RIGHT:
				if mouse.pressed:
					if pending_command in ["repair", "unload", "load", "rally", "collect", "guard", "scan", "build_depot", "cancel_site", "build_cannon", "upgrade_cannon"]:
						_execute_pending_command(mouse.position, mouse.shift_pressed)
					elif not pending_command.is_empty() and pending_command not in ["move", "attack", "patrol"]:
						pending_command = ""
						_refresh_command_mode()
					elif selected_yard >= 0:
						_set_rally_at(mouse.position, {}, mouse.alt_pressed)
			MOUSE_BUTTON_LEFT:
				if pending_command == "build_wall":
					if mouse.pressed:
						wall_drag_start = _world_point(mouse.position)
						wall_drag_end = wall_drag_start
					elif wall_drag_start.is_finite():
						_issue_order(_selected_builders(), {"kind": "build_wall", "start": wall_drag_start, "point": _world_point(mouse.position)}, false)
						wall_drag_start = Vector2.INF
						wall_drag_end = Vector2.INF
						pending_command = ""
						_refresh_command_mode()
					map_canvas.queue_redraw()
					map_canvas.accept_event()
					return
				if not pending_command.is_empty():
					if mouse.pressed:
						selecting_units = false
						_execute_pending_command(mouse.position, mouse.shift_pressed)
					map_canvas.accept_event()
					return
				if mouse.pressed:
					selecting_units = true
					selection_double_click = mouse.double_click
					selection_start = mouse.position
					selection_end = mouse.position
				elif selecting_units:
					selecting_units = false
					if selection_start.distance_to(mouse.position) > 5.0:
						_select_box(Rect2(selection_start, mouse.position - selection_start).abs(), mouse.shift_pressed)
					else:
						_select_at(mouse.position, mouse.shift_pressed, selection_double_click)
					selection_double_click = false
			MOUSE_BUTTON_WHEEL_UP:
				if mouse.pressed:
					_zoom_at(mouse.position, match_settings.wheel_zoom_percent / 100.0)
			MOUSE_BUTTON_WHEEL_DOWN:
				if mouse.pressed:
					_zoom_at(mouse.position, -match_settings.wheel_zoom_percent / 100.0)
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event
		if pending_command == "guard" and circle_drag_button != 0:
			circle_drag_edge = _world_point(motion.position)
		elif pending_command == "build_wall" and wall_drag_start.is_finite():
			wall_drag_end = _world_point(motion.position)
		elif formation_button != 0:
			_append_formation_point(motion.position)
		elif selecting_units:
			selection_end = motion.position
		elif drag_button != 0:
			if motion.button_mask == 0:
				drag_button = 0
			else:
				_center_world(_camera_world_center() - motion.relative / (_fit() * camera.zoom))
	map_canvas.queue_redraw()
	map_canvas.accept_event()

func _fighter_path(ship: Dictionary) -> Array[int]:
	var path: Array[int] = [int(ship["at"])]
	for node in ship["route"]:
		path.append(int(node))
	return path

func _poi_name(node: int) -> String:
	var map_data: Dictionary = _state().get("map", {})
	var count: int = ECONOMY.navigation_system_count(map_data)
	if node < count:
		return _system_name(node)
	var index: int = node - count
	var fields: Array = map_data.get("fields", [])
	return "Pulsar" if index < fields.size() and bool(fields[index].get("antimatter", false)) else "Asteroid Field"

# UI cues are local, while world cues use the same authority snapshots as
# combat visuals. No audio events or additional network traffic are required.
func _sound_button_added(node: Node) -> void:
	if not (node is BaseButton or node is ItemList or node is Window) or not is_ancestor_of(node):
		return
	var scope: Node = node
	while scope != self:
		if scope.is_in_group("menu_feedback"):
			HUD.menu_feedback(node, sound_mixer.play_cue)
			return
		scope = scope.get_parent()

func _eva_play(line: String, priority: int = 1, force: bool = false, cooldown_ms: int = 12000) -> bool:
	# Do not reveal the familiar EVA voice before the Act I conclusion.
	if int(session.get("campaign_preview_chapter")) > 0:
		return false
	if not is_instance_valid(eva_player) or match_settings.voices_muted or match_settings.voices_volume <= 0.0 or match_settings.master_muted:
		return false
	var now: int = Time.get_ticks_msec()
	if not force and now - int(eva_last.get(line, -60000)) < cooldown_ms:
		return false
	if eva_player.playing and not force and priority <= eva_priority:
		return false
	var path: String = "res://assets/audio/eva/%s.mp3" % line
	if not ResourceLoader.exists(path):
		return false
	var stream: AudioStream = load(path) as AudioStream
	if stream == null:
		return false
	eva_player.stop()
	if is_instance_valid(unit_voice):
		unit_voice.stop()
	eva_player.stream = stream
	eva_priority = priority
	eva_last[line] = now
	eva_player.play()
	return true

func _eva_tutorial(hint: String) -> void:
	if hint == eva_tutorial_text:
		return
	var first: bool = eva_tutorial_text.is_empty()
	var previous_line: String = str(EVA_TUTORIAL.get(eva_tutorial_text, ""))
	eva_tutorial_text = hint
	eva_pending_tutorial = str(EVA_TUTORIAL.get(hint, ""))
	if not first and previous_line == eva_pending_tutorial:
		eva_pending_tutorial = ""
		return
	if first and _eva_play("welcome", 4, true):
		return
	_eva_finish()

func _eva_finish() -> void:
	var line: String = eva_pending_tutorial
	eva_pending_tutorial = ""
	if not line.is_empty() and _eva_play(line, 4, true):
		return
	_eva_play_pending_construction()

func _eva_construction(cues: Array[String]) -> void:
	for cue in cues:
		if not eva_pending_construction.has(cue):
			eva_pending_construction.append(cue)
	_eva_play_pending_construction()

func _eva_play_pending_construction() -> void:
	if int(session.get("campaign_preview_chapter")) > 0 or match_settings.voices_muted or match_settings.voices_volume <= 0.0 or match_settings.master_muted:
		eva_pending_construction.clear()
		return
	while is_instance_valid(eva_player) and not eva_player.playing and not eva_pending_construction.is_empty():
		var cue: String = eva_pending_construction.pop_front()
		if not ResourceLoader.exists("res://assets/audio/eva/%s.mp3" % cue):
			push_warning("Missing EVA construction recording: " + cue)
			continue
		_eva_play(cue, 1, false, 0)

func _eva_replay() -> void:
	if tutorial_transition_until_ms > 0:
		return
	eva_pending_tutorial = ""
	_eva_play(str(EVA_TUTORIAL.get(eva_tutorial_text, "")), 4, true)

func _eva_alert(line: String) -> void:
	_eva_play(line, 3 if line.begins_with("loss") else 2)

func _eva_sync(state: Dictionary) -> void:
	if state.is_empty() or str(session.get("phase")) != "match":
		return
	var research: Dictionary = ECONOMY.research_state_for(state, _me())
	var active: String = str(research.get("active", ""))
	var completed: Array = research.get("completed", [])
	var red: bool = roundf(float(resource_hud.global_resource_trends.get("credits", 0.0)) * 10.0) < 0.0
	if eva_initialized:
		if completed.size() > eva_completed.size():
			_eva_play("research_complete", 2)
		elif active != eva_research and not active.is_empty():
			_eva_play("research_start" if eva_research.is_empty() or completed.has(eva_research) else "research_change", 2)
		if red != eva_income_red:
			_eva_play("income_red" if red else "income_recovered", 2)
	elif red:
		_eva_play("income_red", 2)
	eva_initialized = true
	eva_research = active
	eva_completed = completed.duplicate()
	eva_income_red = red

# Local playback only: authority owns message publication and objective facts.
func _pulse_campaign_radio() -> void:
	if not is_instance_valid(campaign_radio) or int(session.get("campaign_preview_chapter")) <= 0:
		return
	var mission: Dictionary = _state().get("campaign_mission", {})
	if mission.is_empty():
		return
	for message in mission.get("messages", []):
		var message_id: String = str(message.get("id", ""))
		if message_id.is_empty() or campaign_radio_seen.has(message_id):
			continue
		campaign_radio_seen[message_id] = true
		campaign_radio_queue.append(message.duplicate(true))
	var muted: bool = match_settings.master_muted or match_settings.voices_muted or match_settings.voices_volume <= 0.0
	if muted and campaign_radio.playing:
		campaign_radio.stop()
	if campaign_radio.playing:
		return
	if Time.get_ticks_msec() < campaign_radio_read_until:
		return
	while not campaign_radio_queue.is_empty():
		var message: Dictionary = campaign_radio_queue.pop_front()
		notice_ui.post_campaign_message(int(mission["chapter"]), message)
		campaign_radio_read_until = Time.get_ticks_msec() + clampi(str(message.get("text", "")).length() * 45, 2200, 7000)
		var path: String = str(message.get("audio", ""))
		if muted or path.is_empty() or not ResourceLoader.exists(path):
			return
		var stream := load(path) as AudioStream
		if stream == null:
			return
		if is_instance_valid(unit_voice):
			unit_voice.stop()
		campaign_radio.stream = stream
		campaign_radio_read_until = 0
		campaign_radio.play()
		return


func _play_unit_voice(line: String, selected_id: int = -1, command: String = "") -> bool:
	if is_instance_valid(campaign_radio) and (campaign_radio.playing or not campaign_radio_queue.is_empty()):
		return false
	if (is_instance_valid(eva_player) and eva_player.playing) or line.is_empty() or not is_instance_valid(unit_voice) or (command.is_empty() and unit_voice.playing) or match_settings.voices_muted or match_settings.voices_volume <= 0.0 or match_settings.master_muted:
		return false
	var now: int = Time.get_ticks_msec()
	if command.is_empty() and now - unit_voice_last_ms < 3000:
		return false
	if not command.is_empty() and command == unit_voice_last_command and now - unit_voice_command_ms < 6000:
		return false
	if selected_id >= 0 and now - int(unit_voice_selection_ms.get(selected_id, -15000)) < 15000:
		return false
	if not unit_voice_streams.has(line):
		var path: String = "res://assets/audio/unit_voices/%s.mp3" % line
		if not ResourceLoader.exists(path):
			push_warning("Missing unit voice: " + path)
			return false
		unit_voice_streams[line] = load(path)
	var stream: AudioStream = unit_voice_streams[line] as AudioStream
	if stream == null:
		push_warning("Invalid unit voice: " + line)
		return false
	unit_voice.stop()
	unit_voice.stream = stream
	unit_voice.play()
	unit_voice_last_line = line
	if not command.is_empty():
		unit_voice_last_command = command
		unit_voice_command_ms = now
	unit_voice_last_ms = now
	if selected_id >= 0:
		unit_voice_selection_ms[selected_id] = now
		for old_id in unit_voice_selection_ms.keys():
			if now - int(unit_voice_selection_ms[old_id]) >= 15000:
				unit_voice_selection_ms.erase(old_id)
	return true

func _unit_voice_role(craft: Dictionary) -> String:
	if craft.has("campaign_unit"):
		var role: String = str(ECONOMY.campaign_unit_definition(craft).get("voice", ""))
		if not role.is_empty():
			return role
	return str({"fighter": "fighter", "cruiser": "cruiser", "destroyer": "destroyer", "railgun_ship": "railgun", "scout": "scout", "miner": "harvester", "colony_ship": "colony", "ship": "freighter", "science_ship": "lab"}.get(str(craft.get("kind", "")), ""))

func _voice_selected_ship(state: Dictionary) -> void:
	if selected_units.size() != 1:
		return
	var craft: Dictionary = _selected_ship(state)
	if craft.is_empty() or ECONOMY.is_static_structure(craft) or craft.get("kind", "") in ["probe", "warp_gate"]:
		return
	if int(craft["owner"]) == ECONOMY.PIRATE_OWNER or bool(craft.get("rogue", false)):
		return
	var owner: int = int(craft["owner"])
	var line: String = ""
	if ECONOMY.is_imperial_owner(state, owner):
		line = "imperial_select"
	elif owner == _me():
		var role: String = _unit_voice_role(craft)
		line = role + "_select" if not role.is_empty() else ""
	_play_unit_voice(line, int(craft["id"]))

func _voice_order(entries: Array, append: bool) -> void:
	if not is_instance_valid(unit_voice):
		return
	var state: Dictionary = _state()
	if state.is_empty():
		return
	var candidates: Dictionary = {}
	for entry in entries:
		var order: Dictionary = entry["order"]
		if not str(order.get("kind", "")).is_empty():
			for id in entry["ids"]:
				candidates[int(id)] = order
	if candidates.is_empty():
		return
	var graph: Dictionary = ECONOMY.military_graph(state)
	for craft in state["ships"]:
		var id: int = int(craft["id"])
		if not candidates.has(id) or not _is_commandable_ship(craft):
			continue
		var order: Dictionary = candidates[id]
		if not ECONOMY.unit_order_valid(state, graph, craft, order, append):
			continue
		var role: String = _unit_voice_role(craft)
		var action: String = "attack" if order["kind"] == "attack" else "move"
		var line: String = role + "_" + action
		if role.is_empty() or not ResourceLoader.exists("res://assets/audio/unit_voices/%s.mp3" % line):
			# Never fall back to a different crew (legacy military line uses pirate voice).
			line = role + "_move"
			if role.is_empty() or not ResourceLoader.exists("res://assets/audio/unit_voices/%s.mp3" % line):
				line = ""
		var command: String = str(order["kind"])
		var options: Array[String] = []
		if command in ["position", "attack"] and not line.is_empty():
			options.append(line)
		for i in range(1, 6):
			var variant: String = "%s_command_%d" % [role, i]
			if ResourceLoader.exists("res://assets/audio/unit_voices/%s.mp3" % variant):
				options.append(variant)
		if options.is_empty():
			if line.is_empty():
				continue
			options.append(line)
		if options.size() > 1:
			options.erase(unit_voice_last_line)
		_play_unit_voice(str(options.pick_random()), -1, command)
		return

func _voice_disband(ids: Array) -> void:
	for craft in _state().get("ships", []):
		if not ids.has(int(craft["id"])) or not _is_commandable_ship(craft):
			continue
		var role: String = _unit_voice_role(craft)
		_play_unit_voice(role + "_disband", -1, "disband")
		return

func _voice_commissioned_ships(ships: Array[Dictionary]) -> void:
	var now := Time.get_ticks_msec()
	if now < unit_intro_ready_ms:
		return
	var craft: Dictionary = ships.pick_random()
	var role: String = "harvester" if craft["kind"] == "construction_ship" else _unit_voice_role(craft)
	var line: String = role + "_select"
	var alternate: String = UNIT_INTRO_ALTERNATES[role]
	if line == unit_voice_last_line or (alternate != unit_voice_last_line and randf() < 0.5):
		line = alternate
	if _play_unit_voice(line, int(craft["id"])):
		unit_intro_ready_ms = now + randi_range(18000, 30000)

func _sound_chat() -> void:
	if str(session.get("phase")) == "match" and not session.get("match_chat").is_empty():
		notice_ui.sync_history(_state(), alert_tracker.alerts)
		sound_mixer.play_cue("notice")

func _sync_upgrade_audio(state: Dictionary) -> void:
	if state.is_empty() or str(session.get("phase")) != "match":
		return
	audio_tracker.sync_upgrade_audio(state, _me(), sound_mixer, _voice_commissioned_ships, _eva_construction)

func _sync_world_audio(state: Dictionary) -> void:
	if state.is_empty() or str(session.get("phase")) != "match":
		sound_mixer.set_mining_gain(0.0)
		return
	var center: Vector2 = _camera_world_center()
	var radius: float = clampf(_projection_size().length() / maxf(0.0001, _fit() * camera.zoom) * 0.55, 650.0, 9000.0)
	sound_mixer.set_world_view(center, radius, camera.zoom, _fit() * camera.zoom)
	audio_tracker.sync_world_audio(state, _me(), center, radius, camera.zoom, _ship_visible, sound_mixer)
	_sync_mining_view()

func _sync_mining_view() -> void:
	if str(session.get("phase")) != "match" or _state().is_empty():
		sound_mixer.set_mining_gain(0.0)
		return
	var projection: float = _fit() * camera.zoom
	var center: Vector2 = _camera_world_center()
	var radius: float = SFX.viewport_audio_radius(_projection_size(), projection)
	sound_mixer.set_world_view(center, clampf(radius, 650.0, 9000.0), camera.zoom, projection)
	audio_tracker.sync_mining_view(center, projection, sound_mixer)

func _sync_thrust_audio(state: Dictionary, poses: Dictionary) -> void:
	var gain: float = 0.0
	var strongest: Variant = null
	if int(state.get("time_speed", 1)) > 0 and state.get("match_result", {}).is_empty() and str(session.get("phase")) == "match":
		var center: Vector2 = _camera_world_center()
		var projection_scale: float = _fit() * camera.zoom
		var radius: float = SFX.viewport_audio_radius(_projection_size(), projection_scale) * 0.6
		for id in poses:
			var pose: Dictionary = poses[id]
			if not ECONOMY.SHIP_KINDS.has(pose["kind"]):
				continue
			var intensity: float = ship_motion.thrust_for(int(id))
			if intensity > 0.035:
				var candidate: float = SFX.thrust_spatial_gain(intensity, (pose["world"] as Vector2).distance_to(center), radius, projection_scale) * SFX.thrust_size_gain(ECONOMY.ship_size(str(pose["kind"])))
				if candidate > gain:
					gain = candidate
					strongest = pose["world"]
	sound_mixer.set_thrust_gain(gain, strongest)

func _mining_audio_debug(preview: bool) -> String:
	if preview:
		sound_mixer.preview_mining()
	return "Visible active miners: %d | snapshot age %d ms | %s%s" % [audio_tracker.mining_points.size(), Time.get_ticks_msec() - audio_tracker.mining_snapshot_ms, sound_mixer.mining_diagnostics(), " | preview for 8 seconds" if preview else ""]

func _alert_off_camera(point: Vector2) -> bool:
	return not Rect2(Vector2(0, HEADER_HEIGHT), (_projection_size() - Vector2(0, HEADER_HEIGHT)).max(Vector2.ONE)).has_point(_screen_point(point))

func _jump_notice_location(alert: Dictionary) -> void:
	var destination: Vector2 = alert["point"]
	var target: int = int(alert.get("target", -1))
	var state: Dictionary = _state()
	var attack: bool = str(alert.get("text", "")).contains("under attack")
	camera.following = false
	formation_button = 0
	selecting_units = false
	if target >= 0:
		for ship in state.get("ships", []):
			if int(ship["id"]) != target or not ECONOMY.empires_allied(state, _me(), int(ship["owner"])):
				continue
			destination = ship["position"]
			if attack:
				_clear_building_selection()
				selected = -1
				selected_yard = -1
				selected_body = -1
				selected_field = -1
				selected_rock = -1
				selected_units.assign([target])
				selected_ship_id = target
				pending_command = ""
				camera.following = true
				_refresh()
			break
	elif attack and target < -1:
		var yard: Vector2i = ECONOMY.shipyard_target_location(state, target)
		for index in range(state["planets"].size()):
			var system: Dictionary = state["planets"][index]
			if not ECONOMY.empires_allied(state, _me(), int(system["owner"])):
				continue
			if target == ECONOMY.station_target_id(state, index) and ECONOMY.has_station(system):
				_select_building_ref(Vector2i(index, 0), "station")
				destination = ECONOMY.station_position(state, index, celestial_view.orbit_time(state))
				camera.following = true
				break
			if yard.x == index:
				_select_building_ref(yard, "shipyard")
				destination = _building_world(state, yard, "shipyard")
				camera.following = true
				break
	_center_world(destination)
	_position_territory()
	map_canvas.queue_redraw()

func _sync_tactical_alerts(state: Dictionary) -> void:
	if state.is_empty() or str(session.get("phase")) != "match":
		alert_tracker.reset()
		notice_ui.clear_hit_rects()
		return
	var muted_ids: Array = selected_units.duplicate()
	if selected_ship_id >= 0 and not muted_ids.has(selected_ship_id):
		muted_ids.append(selected_ship_id)
	if building_selection_kind == "station":
		for ref in selected_buildings:
			muted_ids.append(ECONOMY.station_target_id(state, ref.x))
		if selected >= 0:
			muted_ids.append(ECONOMY.station_target_id(state, selected))
	elif building_selection_kind == "shipyard":
		for ref in selected_buildings:
			muted_ids.append(ECONOMY.shipyard_target_id(state, ref.x, ref.y))
		if selected >= 0 and selected_yard >= 0:
			muted_ids.append(ECONOMY.shipyard_target_id(state, selected, selected_yard))
	alert_tracker.sync(state, _me(), Time.get_ticks_msec(), _alert_off_camera, _ship_kind_name, Callable(sound_mixer, "play_cue"), muted_ids)

var publication_profile: Dictionary = {}
var _profiling_publication: bool = false
var _seen_foundation_failures: Dictionary = {}
var _foundation_feedback_ready: bool = false

func _sync_foundation_feedback(state: Dictionary) -> void:
	if not ECONOMY.station_founding_enabled(state):
		return
	var failures: Dictionary = {}
	var new_failure: bool = false
	for craft in state["ships"]:
		if int(craft["owner"]) == _me() and craft.has("foundation_failed_at"):
			var id: int = craft["id"]
			var failed_at: float = craft["foundation_failed_at"]
			failures[id] = failed_at
			new_failure = new_failure or _seen_foundation_failures.get(id, -1.0) != failed_at
	if new_failure and _foundation_feedback_ready:
		notice_ui.post_action_error("Cannot found station here.")
	_seen_foundation_failures = failures
	_foundation_feedback_ready = true

func _on_economy_changed() -> void:
	publication_profile.clear()
	_profiling_publication = true
	var state: Dictionary = _state()
	nebula_view.set_clouds(state.get("map", {}).get("nebulae", []))
	if bool(session.get("tutorial_active")) and not state.is_empty():
		var next_extent: Vector2 = state["map"]["size"]
		if tutorial_map_extent != Vector2.ZERO and next_extent != tutorial_map_extent:
			var center: Vector2 = camera.world_center(tutorial_map_extent)
			camera.zoom = clampf(camera.zoom * camera.fit(_projection_size(), tutorial_map_extent) / camera.fit(_projection_size(), next_extent), CAMERA_VIEW.MIN_ZOOM, _max_zoom())
			_center_world(center)
		tutorial_map_extent = next_extent
	var started: int = Time.get_ticks_usec()
	_refresh_territory(state)
	publication_profile["territory_fog"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	_sync_upgrade_audio(state)
	_sync_world_audio(state)
	publication_profile["audio"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	_sync_tactical_alerts(state)
	_sync_foundation_feedback(state)
	notice_ui.sync_history(state, alert_tracker.alerts)
	publication_profile["alerts_history"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	ship_motion.sync(state, session)
	publication_profile["motion"] = float(Time.get_ticks_usec() - started) / 1000.0
	started = Time.get_ticks_usec()
	_refresh()
	publication_profile["inspector"] = float(Time.get_ticks_usec() - started) / 1000.0
	_profiling_publication = false

func _input(event: InputEvent) -> void:
	if developer_tools.music_dialog_open():
		if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_ESCAPE:
			developer_tools.close_music_dialog()
			get_viewport().set_input_as_handled()
		return
	# Reserve Tab before GUI controls can consume it; no station fallback.
	if event is InputEventKey and event.physical_keycode in [KEY_TAB, KEY_BACKTAB]:
		if event.pressed and not event.echo and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed and direct_control_id < 0 and is_instance_valid(match_menu) and str(session.get("phase")) == "match" and not _dev_console_modal_open() and not notice_ui.is_open():
			var focus: Control = get_viewport().gui_get_focus_owner()
			if not (focus is LineEdit or focus is TextEdit):
				_cycle_command_kind(event.shift_pressed or event.physical_keycode == KEY_BACKTAB)
		get_viewport().set_input_as_handled()
		return
	if empire_ui.dialog_visible() and not empire_ui.war_confirmation_visible():
		if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE]:
			if empire_ui.dismiss_outside(get_viewport().get_mouse_position()):
				get_viewport().set_input_as_handled()
				return
		if event is InputEventKey and event.pressed and not event.echo and COMMAND_HOTKEYS.chord(event) == _empire_hotkey():
			empire_ui.toggle()
			get_viewport().set_input_as_handled()
			return
	if event is InputEventMouseButton and event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
		if is_instance_valid(map_canvas):
			conquest_ui.dismiss_notifications_outside(map_canvas.get_global_mouse_position())
	if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE and conquest_ui.close_notifications():
		get_viewport().set_input_as_handled()
		return
	if empire_ui.war_confirmation_visible():
		return
	if not event is InputEventKey or not event.pressed or event.echo or not notice_ui.is_built() or str(session.get("phase")) != "match":
		return
	var key: int = event.keycode
	var enter: bool = key in [KEY_ENTER, KEY_KP_ENTER]
	if notice_ui.is_open():
		if enter or key == KEY_ESCAPE:
			var message: String = notice_ui.match_chat_edit.text.strip_edges()
			if enter and message.begins_with("/"):
				notice_ui.match_chat_edit.clear()
				if OS.is_debug_build():
					developer_tools.submit_command(message)
				else:
					notice_ui.local_console_notice("Unknown command.")
				if OS.is_debug_build() and message.get_slice(" ", 0).to_lower() == "/music":
					notice_ui.close()
				else:
					notice_ui.layout()
					notice_ui.match_chat_edit.grab_focus()
			else:
				if enter and not message.is_empty():
					session.call("send_chat", message)
				notice_ui.close()
			get_viewport().set_input_as_handled()
		return
	if not enter or event.alt_pressed or event.ctrl_pressed or event.meta_pressed or _dev_console_modal_open():
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	notice_ui.open(_state(), alert_tracker.alerts)
	get_viewport().set_input_as_handled()

func _unhandled_key_input(event: InputEvent) -> void:
	if developer_tools.music_dialog_open() or empire_ui.war_confirmation_visible():
		return
	if (notice_ui.is_open()):
		return
	if not event is InputEventKey or not event.pressed or event.echo:
		return
	if not is_instance_valid(match_menu) or str(session.get("phase")) != "match":
		return
	var key: int = event.physical_keycode
	if direct_control_id >= 0 and not _dev_console_modal_open():
		if key == KEY_ESCAPE:
			_exit_direct_control()
		get_viewport().set_input_as_handled()
		return
	if is_instance_valid(codex) and codex.visible:
		if key == KEY_ESCAPE:
			codex.hide()
			get_viewport().set_input_as_handled()
		return
	if is_instance_valid(match_result_dialog) and match_result_dialog.visible:
		return
	if is_instance_valid(match_settings.hotkey_dialog) and match_settings.hotkey_dialog.visible:
		return
	if _match_menu_open() and not match_menu.visible:
		return
	if key == KEY_ESCAPE:
		if match_menu.visible:
			match_menu.hide()
		elif not _disband_confirmation.is_empty():
			_set_disband_confirmation([])
		elif not pending_command.is_empty() or formation_button != 0 or selecting_units:
			formation_button = 0
			selecting_units = false
			pending_command = ""
			_refresh_command_mode()
		elif not hotkeys.trigger(KEY_ESCAPE):
			_open_menu()
		get_viewport().set_input_as_handled()
		return
	if match_menu.visible or (is_instance_valid(codex) and codex.visible) or (is_instance_valid(match_result_dialog) and match_result_dialog.visible):
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var binding: int = COMMAND_HOTKEYS.chord(event)
	if key >= KEY_0 and key <= KEY_9 and not event.alt_pressed and not event.meta_pressed:
		if not ECONOMY.campaign_allows(_state(), _me(), "groups"):
			return
		var number: int = key - KEY_0
		if event.ctrl_pressed:
			_assign_control_group(number)
		elif event.shift_pressed:
			_assign_control_group(number, true)
		else:
			_recall_control_group(number)
	elif key == KEY_SPACE and not event.ctrl_pressed and not event.alt_pressed and not event.meta_pressed:
		if conquest_ui.dialog_visible() or not conquest_ui.activate_latest_notification():
			return
	elif binding == _empire_hotkey():
		_toggle_empire()
	elif binding == hotkeys.value("focus", hotkeys.overrides):
		_focus_selection()
	elif binding == hotkeys.value("army", hotkeys.overrides):
		_select_all_military()
	elif not hotkeys.trigger(binding):
		return
	get_viewport().set_input_as_handled()

func _build_global_selection_strip() -> void:
	global_selection_strip = HBoxContainer.new()
	global_selection_strip.theme = HUD.compact()
	global_selection_strip.z_index = 5
	global_selection_strip.add_theme_constant_override("separation", 3)
	add_child(global_selection_strip)
	for entry in [["stations", "Stations", "station"], ["army", "Army", "fighter"], ["shipyards", "Shipyards", "shipyard"]]:
		var action: Callable = _select_all_military if entry[0] == "army" else _select_all_buildings.bind(entry[2])
		var button: Button = _button("", action, global_selection_strip)
		command_card_ui.set_face(button, entry[1], hull_art.selection_portrait_icon(entry[2]))
		command_card_ui.set_hint(button, "Select all owned military ships except scouts" if entry[0] == "army" else "Select all owned " + str(entry[1]).to_lower())
		hotkeys.register(button, entry[0])
	var empire_button: Button = _button("", _toggle_empire, global_selection_strip)
	command_card_ui.set_face(empire_button, "Empire", _command_icon('<circle cx="16" cy="16" r="6"/><circle cx="5" cy="6" r="3"/><circle cx="27" cy="6" r="3"/><circle cx="16" cy="28" r="2"/><path d="M8 9L12 12M24 9L20 12M16 22V26"/>'))
	command_card_ui.set_hint(empire_button, "Empire\nFavor, research, diplomacy & trade")
	hotkeys.register(empire_button, "empire")
	conquest_ui.find_laboratory_port = _find_laboratory_port
	conquest_ui.locate_laboratory_port = _locate_laboratory_port
	empire_ui.build(self, session, _me, _empire_color, hull_art.selection_portrait_icon, _label, conquest_ui, _empire_hotkey)
	for button in global_selection_strip.get_children():
		button.custom_minimum_size = Vector2(52, 40)
		var caption: Label = button.get_meta("caption")
		caption.add_theme_font_size_override("font_size", 10)
	global_selection_strip.resized.connect(_layout_control_group_strip)
	_layout_control_group_strip()

func _refresh_global_selection_buttons(state: Dictionary) -> void:
	if not is_instance_valid(global_selection_strip):
		return
	var has_station: bool = false
	var has_army: bool = false
	var has_yard: bool = false
	var player: int = _me()
	for system in state.get("planets", []):
		if int(system["owner"]) != player:
			continue
		has_station = has_station or ECONOMY.has_station(system)
		has_yard = has_yard or not system["yards"].is_empty()
		if has_station and has_yard:
			break
	for craft in state.get("ships", []):
		if _global_army_eligible(craft, player):
			has_army = true
			break
	var station_button: Button = global_selection_strip.get_child(0)
	var army_button: Button = global_selection_strip.get_child(1)
	var yard_button: Button = global_selection_strip.get_child(2)
	station_button.disabled = not has_station
	army_button.disabled = not has_army
	yard_button.disabled = not has_yard

func _select_all_buildings(kind: String) -> void:
	var state: Dictionary = _state()
	if state.is_empty() or str(session.get("phase")) != "match":
		return
	_clear_building_selection()
	selected_units.clear()
	selected_ship_id = -1
	selected = -1
	selected_body = -1
	selected_yard = -1
	selected_field = -1
	selected_rock = -1
	for node in range(state["planets"].size()):
		var system: Dictionary = state["planets"][node]
		if int(system["owner"]) != _me():
			continue
		if kind == "station" and ECONOMY.has_station(system):
			selected_buildings[Vector2i(node, 0)] = 0
		elif kind == "shipyard":
			for slot in range(system["yards"].size()):
				selected_buildings[Vector2i(node, slot)] = system["yards"].size()
	if not selected_buildings.is_empty():
		building_selection_kind = kind
		_set_building_primary(state, selected_buildings.keys()[0], kind)
	last_control_group_recall = -1
	camera.following = false
	pending_command = ""
	formation_button = 0
	selecting_units = false
	_refresh()

static func _global_army_eligible(craft: Dictionary, player: int) -> bool:
	return int(craft["owner"]) == player and craft["kind"] in ECONOMY.MILITARY_KINDS and craft["kind"] != "scout"

func _select_all_military() -> void:
	if not ECONOMY.campaign_allows(_state(), _me(), "combat"):
		return
	var state: Dictionary = _state()
	if state.is_empty() or str(session.get("phase")) != "match":
		return
	_clear_building_selection()
	selected = -1
	selected_body = -1
	selected_yard = -1
	selected_field = -1
	selected_rock = -1
	selected_units.clear()
	global_army_selection = true
	for craft in state["ships"]:
		if _global_army_eligible(craft, _me()):
			selected_units.append(int(craft["id"]))
	selected_ship_id = selected_units[0] if not selected_units.is_empty() else -1
	var now: int = Time.get_ticks_msec()
	var center_army: bool = last_control_group_recall == -2 and now - last_control_group_recall_ms <= 400
	last_control_group_recall = -1 if center_army else -2
	last_control_group_recall_ms = now
	camera.following = false
	pending_command = ""
	formation_button = 0
	selecting_units = false
	_refresh_command_mode()
	_refresh()
	if center_army and not selected_units.is_empty():
		_follow_selection(state, _ship_poses(state), true)
		_position_territory()
		map_canvas.queue_redraw()

func _keyboard_pan(delta: float) -> void:
	if direct_control_id >= 0 or developer_tools.music_dialog_open():
		return
	if empire_ui.war_confirmation_visible():
		return
	if (notice_ui.is_open()):
		return
	if str(session.get("phase")) != "match" or _match_menu_open() or (is_instance_valid(codex) and codex.visible) or (is_instance_valid(match_result_dialog) and match_result_dialog.visible):
		return
	if not get_window().has_focus():
		return
	var focus: Control = get_viewport().gui_get_focus_owner()
	if focus is LineEdit or focus is TextEdit:
		return
	var direction := Vector2(
		float(Input.is_physical_key_pressed(KEY_RIGHT)) - float(Input.is_physical_key_pressed(KEY_LEFT)),
		float(Input.is_physical_key_pressed(KEY_DOWN)) - float(Input.is_physical_key_pressed(KEY_UP)))
	var edge_direction := Vector2.ZERO
	# Do not edge-scroll while dragging a selection, order or UI control.
	if Input.mouse_mode == Input.MOUSE_MODE_CONFINED and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_RIGHT) and not Input.is_mouse_button_pressed(MOUSE_BUTTON_MIDDLE):
		var bounds: Rect2 = get_viewport_rect()
		var cursor: Vector2 = get_viewport().get_mouse_position() - bounds.position
		if Rect2(Vector2.ZERO, bounds.size).has_point(cursor):
			const EDGE_MARGIN: float = 12.0
			var edge := Vector2(
				float(cursor.x >= bounds.size.x - EDGE_MARGIN) - float(cursor.x < EDGE_MARGIN),
				float(cursor.y >= bounds.size.y - EDGE_MARGIN) - float(cursor.y < EDGE_MARGIN))
			edge_direction = edge
	var velocity: Vector2 = direction.normalized() * match_settings.keyboard_pan_percent / 100.0 + edge_direction.normalized() * match_settings.mouse_pan_percent / 100.0
	velocity = velocity.limit_length(maxf(match_settings.keyboard_pan_percent, match_settings.mouse_pan_percent) / 100.0)
	_pan_camera(velocity, delta)

func _sync_match_mouse_mode() -> void:
	var active: bool = str(session.get("phase")) == "match" and get_window().has_focus()
	var modal: bool = developer_tools.music_dialog_open() or notice_ui.is_open() or conquest_ui.dialog_visible() or empire_ui.dialog_visible() or empire_ui.war_confirmation_visible() or _match_menu_open() or (is_instance_valid(codex) and codex.visible) or (is_instance_valid(match_result_dialog) and match_result_dialog.visible)
	var target: Input.MouseMode = Input.MOUSE_MODE_CONFINED if active and not modal else Input.MOUSE_MODE_VISIBLE
	if Input.mouse_mode != target:
		Input.mouse_mode = target

func _pan_camera(direction: Vector2, delta: float) -> void:
	if not direction.is_zero_approx():
		camera.pan(direction, delta, _projection_size(), _map_size())
		map_canvas.queue_redraw()

func _process(delta: float) -> void:
	conquest_ui.pulse(delta)
	_pulse_campaign_radio()
	if int(session.get("campaign_preview_chapter")) > 0 and not match_result_shown and not _state().get("match_result", {}).is_empty():
		_refresh_match_result(_state())
	if circle_drag_button != 0 and (pending_command != "guard" or not Input.is_mouse_button_pressed(circle_drag_button)):
		circle_drag_button = 0
		map_canvas.queue_redraw()
	if formation_button != 0 and not Input.is_mouse_button_pressed(formation_button):
		formation_button = 0
		map_canvas.queue_redraw()
	if selecting_units and not Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT):
		selecting_units = false
		map_canvas.queue_redraw()
	_sync_match_mouse_mode()
	_keyboard_pan(delta)
	resource_hud.update_hover(self, codex, station_details, overview_panel, population_label, production_values, selected, _planet)
	command_card_ui.refresh_info(get_viewport())
	developer_tools.update_perf(delta)
	visual_clock += delta
	game_visual_clock += delta * float(_state().get("time_speed", 1))
	ship_motion.advance(delta)
	var state: Dictionary = _state()
	if not state.is_empty() and str(session.get("phase")) == "match":
		music_director.advance(delta, state, _me(), fog_state)
		developer_tools.update_info(delta, state, _me(), music_director.intensity, music_director.playing_level)
	if not state.is_empty():
		celestial_view.update_orbit_clock(state, delta)
		_update_autocast_overlays(celestial_view.orbit_time(state))
		celestial_view.update_planet_detail(state, delta, _fit(), camera.zoom)
		var poses: Dictionary = _ship_poses(state, delta)
		_update_unit_camera(state, poses, delta)
		if direct_control_id >= 0:
			_update_direct_control(state, poses, delta)
		else:
			_follow_selection(state, poses)
		if is_instance_valid(tutorial_hint):
			_refresh_tutorial_opening_hint(state)
			_update_tutorial_highlight(state, poses)
		mining_audio_elapsed += delta
		if mining_audio_elapsed >= 0.1:
			mining_audio_elapsed = 0.0
			_sync_mining_view()
			_sync_thrust_audio(state, poses)
		if is_instance_valid(space_backdrop):
			space_backdrop.call("set_camera_pose", _camera_world_center(), _fit() * camera.zoom, camera.zoom)
		world_effects.sync_destructions(state, visual_clock, _empire_color, hull_art)
	else:
		celestial_view.reset_clocks()
		camera.following = false
		world_effects.reset_destructions()
	if is_instance_valid(map_canvas):
		_position_territory()
		map_canvas.queue_redraw()
	if is_instance_valid(minimap):
		minimap.queue_redraw()

func _update_autocast_overlays(render_time: float) -> void:
	for id in AUTOCAST_SLOTS:
		if not command_buttons.has(id):
			continue
		var button: Button = command_buttons[id]
		var border: Control = button.get_meta("auto_border")
		if border.is_visible_in_tree():
			border.queue_redraw()
		var mask: Control = button.get_meta("cooldown_mask")
		if not mask.is_visible_in_tree():
			continue
		var duration: float = float(mask.get_meta("cooldown_duration", 0.0))
		var remaining: float = float(mask.get_meta("cooldown_end", -1.0)) - render_time
		var fraction: float = clampf(remaining / duration, 0.0, 1.0) if duration > 0.0 else 0.0
		if fraction != float(mask.get_meta("fraction", 0.0)):
			mask.set_meta("fraction", fraction)
			mask.queue_redraw()

func _orbit_offset(slot: int, radius: float, time: float) -> Vector2:
	var ring: int = floori(float(slot) / 8.0)
	var angle: float = TAU * float(slot % 8) / 8.0 + time * (0.48 / (1.0 + float(ring) * 0.2)) + float(ring) * 0.35
	return Vector2.from_angle(angle) * (radius + 12.0 + float(ring) * 13.0)

func _orbit_direction(offset: Vector2) -> Vector2:
	return Vector2(-offset.y, offset.x).normalized()

func _draw_owned_laser(origin: Vector2, target: Vector2, owner: int, width: float) -> void:
	world_effects.draw_owned_laser(origin, target, owner, width, _empire_color, world_batches)

func _fighter_beam_origin(pose: Dictionary) -> Vector2:
	return (pose["point"] as Vector2) + (pose["direction"] as Vector2) * WORLD_EFFECTS.FIGHTER_MUZZLE * _ship_scale()

func _draw_blaster_tracers(state: Dictionary, ship: Dictionary, poses: Dictionary) -> void:
	world_effects.draw_blaster_tracers(state, ship, poses, celestial_view, _screen_point, _empire_color, _ship_scale, world_batches)

func _draw_ship_laser(ship: Dictionary, pose: Dictionary, endpoint: Vector2, width: float) -> Dictionary:
	var draw_pose: Dictionary = pose.duplicate()
	world_effects.draw_ship_laser(ship, draw_pose, endpoint, width, _ship_scale, _empire_color, world_batches)
	return draw_pose

func _ship_scale(_structure: bool = false) -> float:
	return CAMERA_VIEW.ship_art_scale(_fit(), _render_zoom())

func _focus_selection() -> void:
	var state: Dictionary = _state()
	if state.is_empty():
		return
	camera.follow_ship_id = -1
	camera.follow_structure = _selected_structure_target(state) if selected_buildings.size() <= 1 and parked_building_types.is_empty() else {}
	camera.following = true
	_follow_selection(state, _ship_poses(state))
	_position_territory()
	map_canvas.queue_redraw()

func _bounds_zoom(bounds: Rect2) -> float:
	return camera.bounds_zoom(bounds, size.x, _projection_size(), _map_size())

func _center_world(point: Vector2) -> void:
	camera.set_world_center(point, _projection_size(), _map_size())

func _frame_campaign_opening(id: int) -> void:
	if selected_ship_id != id or camera.following:
		return
	var state: Dictionary = _state()
	var pilot: Dictionary = _selected_ship(state)
	if pilot.is_empty():
		return
	var mission: Dictionary = state.get("campaign_mission", {})
	var flags: Dictionary = mission.get("flags", {})
	if mission.get("status") != "running":
		return
	var route: Dictionary = state.get("map", {}).get("campaign_route", {})
	var target: Vector2
	var radius: float
	if route.has("beacon") and not flags.get("rescue_available", false):
		if route.has("evacuation_start") and not flags.get("evacuation_safe", false):
			target = route["evacuation_start"]
			radius = 420.0
		else:
			target = route["beacon"]
			radius = ECONOMY.CAMPAIGN_MISSION.INVESTIGATION_RADIUS
	elif state["map"].has("campaign_narrows") and not flags.get("passage_agreed", false):
		var marker: Dictionary = _narrows_objective_marker(state, flags)
		target = marker["point"]
		radius = marker["radius"]
	else:
		return
	var bounds: Rect2 = Rect2(pilot["position"], Vector2.ZERO).expand(target).grow(radius + 300.0)
	camera.zoom = _bounds_zoom(bounds)
	_center_world(bounds.get_center())
	_position_territory()
	map_canvas.queue_redraw()
	minimap.queue_redraw()

func _frame_starting_station(index: int) -> void:
	var state: Dictionary = _state()
	if selected != index or index < 0 or index >= state.get("planets", []).size() or selected_ship_id >= 0 or selected_yard >= 0 or selected_body >= 0 or selected_buildings.size() > 1:
		return
	if bool(session.get("tutorial_active")):
		camera.zoom = clampf(camera.fit(_projection_size(), Vector2.ONE * float(state["map"]["tutorial_sector_size"])) / maxf(0.0001, _fit()), CAMERA_VIEW.MIN_ZOOM, _max_zoom())
		_center_world(state["map"]["points"][index])
		_position_territory()
		map_canvas.queue_redraw()
		return
	# Frame the station, attached yard and starting fleet at tactical scale.
	var extent := Vector2(500.0, 500.0)
	camera.zoom = _bounds_zoom(Rect2(-extent, extent * 2.0))
	_center_world(ECONOMY.station_position(state, index, celestial_view.orbit_time(state)))
	_position_territory()
	map_canvas.queue_redraw()

func _follow_selection(state: Dictionary, poses: Dictionary, center_only: bool = false) -> void:
	if (not camera.following and not center_only) or selecting_units or drag_button != 0 or str(session.get("phase")) != "match":
		return
	if not camera.follow_structure.is_empty():
		var target: Dictionary = camera.follow_structure
		if target == _selected_structure_target(state):
			_center_world(_building_world(state, target["ref"], target["kind"]))
		else:
			camera.following = false
		return
	var ids: Array = selected_units if not selected_units.is_empty() else [selected_ship_id]
	if camera.follow_ship_id >= 0:
		if ids.has(camera.follow_ship_id) and poses.has(camera.follow_ship_id):
			_center_world(poses[camera.follow_ship_id]["world"])
		else:
			camera.following = false
		return
	var positions: Array[Vector2] = []
	for id in ids:
		if poses.has(id):
			positions.append(poses[id]["world"])
	var tracking_ships: bool = not positions.is_empty()
	if positions.is_empty():
		for ref in selected_buildings:
			if _building_valid(state, ref, building_selection_kind, int(selected_buildings[ref])):
				positions.append(_building_world(state, ref, building_selection_kind))
	if not positions.is_empty():
		# Equal weight per hull, not per extreme of its bounding box.
		# Preserve the original bounds center for building-only selections.
		if tracking_ships:
			var sum: Vector2 = Vector2.ZERO
			for point in positions:
				sum += point
			_center_world(sum / float(positions.size()))
		else:
			var bounds := Rect2(positions[0], Vector2.ZERO)
			for point in positions:
				bounds = bounds.expand(point)
			_center_world(bounds.get_center())
		return
	var fields: Array = state["map"].get("fields", [])
	if selected_field >= 0 and selected_field < fields.size():
		var rock: Dictionary = fog_state.rock_at(selected_field, selected_rock)
		if selected_rock >= 0 and not rock.is_empty():
			var position: Vector2 = rock["position"]
			if _fog_visible(position):
				position = MAP.asteroid_orbit_position(rock, MAP.asteroid_orbit_transforms(fields[selected_field], celestial_view.orbit_time(state)))
			_center_world(position)
		elif selected_rock < 0 and fog_state.discovered(state, _me(), "fields", selected_field):
			_center_world(fields[selected_field]["position"])
		return
	if selected >= 0 and selected < state["planets"].size() and (fog_state.discovered(state, _me(), "planets", selected) or fog_state.station_visible(state, selected, _map_size())):
		var system: Dictionary = state["planets"][selected]
		var center: Vector2 = system["deep_space_position"] if system.has("deep_space_position") else state["map"]["points"][selected]
		if selected_yard >= 0 and selected_yard < system["yards"].size():
			_center_world(_building_world(state, Vector2i(selected, selected_yard), "shipyard"))
		elif selected_body >= 0 and selected_body < int(system.get("planet_count", 0)):
			_center_world(_building_world(state, Vector2i(selected, selected_body), "pds"))
		else:
			_center_world(center)
		return
	camera.following = false

func _ship_poses(state: Dictionary, delta: float = 0.0) -> Dictionary:
	_pose_vision_memo.clear()
	_pose_vision_team = ECONOMY.combat_group(state, _me())
	# Freeze the same projection once instead of per hull.
	var was_active: bool = _draw_projection_active
	if not was_active:
		_begin_draw_projection()
	var projection: Array = [_draw_projection_size * 0.5, _draw_world_center, _draw_fit, _draw_zoom]
	_draw_projection_active = was_active
	return ship_motion.poses(state, delta, session, _pose_ship_visible, _screen_point, projection)

func _frame_service_refs(state: Dictionary) -> Dictionary:
	var signature: Array = [session.get("snapshot_revision"), session.get("motion_revision"), state.get("elapsed"), state["ships"].size()]
	if not is_same(state, _service_refs_state) or signature != _service_refs_signature:
		_service_refs_cache = ECONOMY.service_targets(state)
		_service_refs_state = state
		_service_refs_signature = signature
	return _service_refs_cache

# _ship_visible with the owner's shared-vision result memoized per pose pass.
func _pose_ship_visible(state: Dictionary, ship: Dictionary) -> bool:
	if ECONOMY.REGIONAL_TRANSIT.in_hyperspace(ship):
		return int(ship["owner"]) == _me()
	if fog_state.observing:
		return true
	var owner: int = int(ship["owner"])
	var shared: Variant = _pose_vision_memo.get(owner)
	if shared == null:
		shared = ECONOMY.shares_group_vision(state, _pose_vision_team, ECONOMY.combat_group(state, owner))
		_pose_vision_memo[owner] = shared
	if bool(shared):
		return true
	return _fog_visible(ship.get("position", Vector2.INF)) and ECONOMY.ship_visible_to_team(state, ship, _pose_vision_team)

func _salvage_radius(pile: Dictionary) -> float:
	return maxf(3.0, sqrt(float(pile["amount"])) * 1.6 * _fit() * _render_zoom())

func _salvage_hit(state: Dictionary, point: Vector2) -> int:
	var hit: int = -1
	var nearest: float = INF
	for pile in state.get("salvage", {}).values():
		var distance: float = point.distance_to(_screen_point(pile["position"]))
		var reach: float = 19.0 if pile.has("recovery_ship") else maxf(7.0, _salvage_radius(pile) + 3.0)
		if distance <= reach and (distance < nearest or pile.has("recovery_ship")):
			nearest = distance
			hit = int(pile["id"])
			if pile.has("recovery_ship"):
				break
	return hit

# A shared white alpha falloff supplies soft local halos without HDR/bloom
# or a particle emitter per resource. Tint at draw time to preserve identity.
func _draw_salvage(state: Dictionary, poses: Dictionary, viewport_bounds: Rect2, font: Font) -> void:
	if state.get("salvage", {}).is_empty():
		return
	var hovered: int = -1 if preview_rendering else _salvage_hit(state, map_canvas.get_local_mouse_position())
	var ships_by_id: Dictionary = {}
	for ship in state["ships"]:
		ships_by_id[int(ship["id"])] = ship
	for pile in state.get("salvage", {}).values():
		if not _fog_visible(pile["position"]):
			continue
		var point: Vector2 = _screen_point(pile["position"])
		var radius: float = _salvage_radius(pile)
		if not viewport_bounds.grow(radius * 2.6 + 24.0).has_point(point):
			continue
		var tint: Color = HUD.COLORS[pile["resource"]]
		world_batches.draw_resource_glow(point, radius * 2.6, tint, 0.58)
		var rotation: float = float(pile["id"]) * 2.4 + game_visual_clock * 0.08
		var axis: Vector2 = Vector2.from_angle(rotation) * radius
		var side: Vector2 = axis.orthogonal() * 0.68
		var shape := PackedVector2Array([point + axis, point + side, point - axis, point - side])
		map_canvas.draw_colored_polygon(shape, tint.lerp(Color.WHITE, 0.12))
		shape.append(shape[0])
		map_canvas.draw_polyline(shape, tint.lightened(0.45), 1.0, true)
		var claimant: int = int(pile["claim"])
		if ships_by_id.has(claimant) and poses.has(claimant):
			var craft: Dictionary = ships_by_id[claimant]
			var color: Color = _empire_color(int(craft["owner"]))
			map_canvas.draw_arc(point, radius + 3.0, 0.0, TAU, 20, Color(color, 0.8), 1.0, true)
			if bool(craft.get("tractor_active", false)):
				var start: Vector2 = poses[claimant]["point"]
				map_canvas.draw_line(start, point, Color(color, 0.22), 5.0, true)
				map_canvas.draw_line(start, point, color.lightened(0.45), 1.5, true)
				var pulse: float = fposmod(visual_clock * 1.8, 1.0)
				map_canvas.draw_circle(point.lerp(start, pulse), 2.0, tint.lightened(0.5))
			elif selected_units.size() == 1 and selected_units.has(claimant):
				map_canvas.draw_line(poses[claimant]["point"], point, Color(color, 0.45), 1.0, true)
		if int(pile["id"]) == hovered and not pile.has("recovery_ship"):
			var remaining: float = maxf(0.0, float(pile.get("expires_at", float(pile["born"]) + ECONOMY.SALVAGE_MAX_LIFETIME)) - float(state["elapsed"]))
			map_canvas.draw_string(font, point + Vector2(9, -9), "%s · %.1f · %ds%s" % [HUD.resource_name(str(pile["resource"])), float(pile["amount"]), ceili(remaining), " · Claimed" if claimant >= 0 else ""], HORIZONTAL_ALIGNMENT_LEFT, -1, 12, tint.lightened(0.35))

func _transfer_anchor(state: Dictionary, poses: Dictionary, refs: Dictionary, id: int, _resource: String, bay: int) -> Vector2:
	var ref: Dictionary = refs.get(id, {})
	if ref.get("kind", "") == "station":
		var node: int = int(ref["node"])
		if not fog_state.discovered(state, _me(), "planets", node):
			return Vector2.INF
		return _screen_point(ECONOMY.station_position(state, node, celestial_view.orbit_time(state)))
	if not poses.has(id):
		return Vector2.INF
	var pose: Dictionary = poses[id]
	var kind: String = str(pose["kind"])
	var offset: Vector2 = Vector2.ZERO
	if kind == "ship":
		offset = hull_art.freighter_bay_center(bay)
	elif kind == "miner":
		offset = HULL_ART.harvester_bay_center(bay)
	elif kind == "colony_ship":
		offset = Vector2(4.0 - float(bay) * 2.65, 0.0)
	var axis: Vector2 = pose["direction"]
	return (pose["point"] as Vector2) + (axis * offset.x + axis.orthogonal() * offset.y) * _ship_scale() * HULL_ART.visual_scale(kind)

func _toggle_weapon_arcs() -> void:
	weapon_arc_lens = not weapon_arc_lens
	weapon_arc_button.tooltip_text = "Weapon arcs · " + ("on" if weapon_arc_lens else "off")
	weapon_arc_button.modulate = HUD.ACCENT if weapon_arc_lens else Color.WHITE
	map_canvas.queue_redraw()

func _draw_weapon_arcs(ship: Dictionary, pose: Dictionary) -> void:
	var center: Vector2 = pose["point"]
	var heading: Vector2 = pose["direction"]
	var projection: float = _fit() * camera.zoom
	var seen: Dictionary = {}
	for mount in ECONOMY.weapon_mounts(str(ship["kind"])):
		var key: Array = [mount["range"], mount["arc"], mount["offset"]]
		if seen.has(key):
			continue
		seen[key] = true
		var radius: float = float(mount["range"]) * projection
		if radius < 3.0:
			continue
		var width: float = deg_to_rad(float(mount["arc"]))
		var start: float = heading.angle() + deg_to_rad(float(mount["offset"])) - width * 0.5
		var tint := Color(0.48, 0.75, 0.92, 0.16)
		map_canvas.draw_arc(center, radius, start, start + width, clampi(ceili(radius * width / 24.0), 12, 96), tint, 1.0, true)
		if width < TAU - 0.001:
			for angle in [start, start + width]:
				map_canvas.draw_line(center, center + Vector2.from_angle(angle) * radius, Color(tint, 0.075), 1.0, true)

# Use the same world renderer with an isolated canvas and batches. No second
# simulation, no extra visibility query and no mutation of the main pose cache.
# Celestial and resource selections are presentation targets, never combat entities.
func _preview_world_subject(state: Dictionary) -> Dictionary:
	if building_selection_kind == "attachment":
		var ref := Vector2i(selected, selected_attachment_port)
		if _building_valid(state, ref, "attachment", int(selected_buildings.get(ref, -1))):
			var module: Dictionary = ECONOMY.attachment_at_port(state["planets"][ref.x], ref.y)
			return {"point": _building_world(state, ref, "attachment"), "radius": HULL_ART.attachment_half_size(ECONOMY.attachment_variant(module)) * CAMERA_VIEW.SHIP_WORLD_SCALE}
		return {}
	if selected_field >= 0 and selected_field < state.get("map", {}).get("fields", []).size():
		if selected_rock >= 0:
			var rock: Dictionary = fog_state.rock_at(selected_field, selected_rock)
			if not rock.is_empty() and _fog_visible(rock.get("position", Vector2.INF)):
				return {"point": rock["position"], "radius": maxf(1.0, float(rock["radius"]))}
		elif fog_state.discovered(state, _me(), "fields", selected_field):
			var field: Dictionary = state["map"]["fields"][selected_field]
			return {"point": field["position"], "radius": maxf(1.0, float(field.get("rock_extent", field["radius"])))}
		return {}
	if selected < 0 or selected >= ECONOMY.navigation_system_count(state["map"]) or not fog_state.discovered(state, _me(), "planets", selected):
		return {}
	if selected_body >= 0 and building_selection_kind != "pds":
		var bodies: Array = celestial_view.system_visual(selected, state)["bodies"]
		if selected_body < bodies.size():
			var body: Dictionary = bodies[selected_body]
			var radius: float = celestial_view.system_world_radius(selected, state)
			return {"point": _building_world(state, Vector2i(selected, selected_body), "pds"), "radius": radius * float(body["size"]) * 0.55}
	if selected_body < 0 and selected_yard < 0 and building_selection_kind.is_empty():
		return {"point": state["map"]["points"][selected], "radius": celestial_view.star_draw_radius(celestial_view.system_world_radius(selected, state))}
	return {}

func _update_unit_camera(state: Dictionary, poses: Dictionary, delta: float) -> void:
	var id: int = selection_inspector.preview_id()
	var structure_kind: String = ("shipyard" if selected_yard >= 0 else building_selection_kind) if id < 0 else ""
	var subject: Dictionary = _preview_world_subject(state) if id < 0 else {}
	var ref := Vector2i(selected, selected_yard if structure_kind == "shipyard" else selected_body if structure_kind == "pds" else 0)
	var structure_valid: bool = structure_kind in ["station", "shipyard", "pds"] and _building_valid(state, ref, structure_kind, selected_yard_count if structure_kind == "shipyard" else -1)
	if (not poses.has(id) and not structure_valid and subject.is_empty()) or selection_inspector.preview_display.size.x < 4.0 or selection_inspector.preview_display.size.y < 4.0:
		preview_camera_ready = false
		preview_poses.clear()
		selection_inspector.hide_camera()
		return
	preview_elapsed += delta
	if preview_elapsed < 1.0 / 30.0 and selection_inspector.preview_image.visible:
		return
	var frame_dt: float = preview_elapsed
	preview_elapsed = 0.0
	var pose: Dictionary = poses.get(id, {})
	var kind: String = structure_kind if structure_valid else "station" if not subject.is_empty() else str(pose["kind"])
	preview_center = _building_world(state, ref, structure_kind) if structure_valid else subject["point"] if not subject.is_empty() else pose["world"]
	var square: Vector2 = Vector2(selection_inspector.preview_viewport.size)
	var panel: Vector2 = selection_inspector.preview_display.size
	# Keep the selected hull around half the panel's shorter dimension.
	var art_extent: float = maxf(1.0, hull_art.texture_half_size(kind) * HULL_ART.visual_scale(kind))
	var art_scale: float = minf(panel.x, panel.y) * 0.27 / art_extent
	preview_fit = camera.fit(square, _map_size())
	preview_zoom = art_scale / maxf(0.000001, CAMERA_VIEW.ship_art_scale(preview_fit, 1.0))
	if not subject.is_empty() and not structure_valid:
		preview_zoom = minf(panel.x, panel.y) * 0.27 / maxf(0.000001, float(subject["radius"]) * preview_fit)
	elif structure_kind == "station" and structure_valid:
		preview_zoom = minf(panel.x, panel.y) * 0.20 / maxf(0.000001, HULL_ART.STATION_RADIUS * preview_fit)
	elif structure_valid:
		preview_zoom = minf(panel.x, panel.y) * 0.27 / maxf(0.000001, HULL_ART.SHIPYARD_HALF_LENGTH * CAMERA_VIEW.ship_art_scale(preview_fit, 1.0))
	preview_poses = {}
	var midpoint: Vector2 = square * 0.5
	for ship_id in poses:
		var entry: Dictionary = poses[ship_id]
		var world: Vector2 = entry["world"]
		# Keep offscreen endpoints for beams, lights and transfers, but no
		# movement or selection metadata is needed in the second projection.
		preview_poses[ship_id] = {"point": midpoint + (world - preview_center) * preview_fit * preview_zoom, "world": world, "direction": entry["direction"], "kind": entry["kind"]}
	# Match the main orbital clock exactly; detail fades belong to this camera.
	preview_celestial.orbit_seed = celestial_view.orbit_seed
	preview_celestial.orbit_visual_time = celestial_view.orbit_visual_time
	preview_celestial.update_planet_detail(state, frame_dt, preview_fit, preview_zoom)
	preview_camera_ready = true
	selection_inspector.show_camera(Vector2.UP if structure_valid or not subject.is_empty() else pose["direction"])
	selection_inspector.preview_canvas.queue_redraw()
	selection_inspector.preview_fog.queue_redraw()
	selection_inspector.preview_viewport.render_target_update_mode = SubViewport.UPDATE_ONCE

func _on_unit_camera_input(event: InputEvent) -> void:
	if not event is InputEventMouseButton or event.button_index != MOUSE_BUTTON_LEFT or not event.pressed:
		return
	selection_inspector.preview_display.accept_event()
	if not preview_camera_ready or not selection_inspector.preview_image.visible:
		return
	var state: Dictionary = _state()
	var id: int = selection_inspector.preview_id()
	var poses: Dictionary = _ship_poses(state)
	var point: Vector2
	if poses.has(id):
		camera.following = true
		camera.follow_ship_id = id
		camera.follow_structure.clear()
		point = poses[id]["world"]
	else:
		var target: Dictionary = _selected_structure_target(state)
		if not target.is_empty():
			camera.following = true
			camera.follow_ship_id = -1
			camera.follow_structure = target
			point = _building_world(state, target["ref"], target["kind"])
		else:
			var subject: Dictionary = _preview_world_subject(state)
			if subject.is_empty():
				return
			camera.following = false
			point = subject["point"]
	_center_world(point)
	_position_territory()
	map_canvas.queue_redraw()

func _selected_structure_target(state: Dictionary) -> Dictionary:
	if selected_ship_id >= 0 or not selected_units.is_empty():
		return {}
	var kind: String = "shipyard" if selected_yard >= 0 else building_selection_kind
	if kind.is_empty() and selected_body >= 0:
		kind = "pds"
	var slot: int
	match kind:
		"station": slot = 0
		"shipyard": slot = selected_yard
		"attachment": slot = selected_attachment_port
		"pds": slot = selected_body
		_: return {}
	var ref := Vector2i(selected, slot)
	var identity: int = selected_yard_count if kind == "shipyard" else int(selected_buildings.get(ref, -1)) if kind == "attachment" else -1
	if not _building_valid(state, ref, kind, identity):
		return {}
	return {"kind": kind, "ref": ref, "identity": identity}

func _draw_unit_camera_fog() -> void:
	if not preview_camera_ready or fog_state.texture == null:
		return
	var square: Vector2 = Vector2(selection_inspector.preview_viewport.size)
	var scale: float = preview_fit * preview_zoom
	var map_rect := Rect2(square * 0.5 - preview_center * scale, _map_size() * scale)
	fog_state.draw(selection_inspector.preview_fog, Rect2(Vector2.ZERO, square), map_rect, _map_size())

func _draw_unit_camera() -> void:
	if not preview_camera_ready:
		return
	# The drawing calls are synchronous; all canvas-bound instances have
	# their own nodes and GPU buffers. Restore the main context immediately.
	var main_canvas: Control = map_canvas
	var main_batches: WORLD_RENDER_BATCHES = world_batches
	var main_celestial: CELESTIAL_VIEW = celestial_view
	var main_structures: STRUCTURE_VIEW = structure_view
	var main_traffic: PLANET_TRAFFIC = planet_traffic
	var main_projection: Array = [_draw_projection_active, _draw_projection_size, _draw_map_size, _draw_world_center, _draw_fit, _draw_zoom]
	map_canvas = selection_inspector.preview_canvas
	world_batches = preview_batches
	celestial_view = preview_celestial
	structure_view = preview_structures
	planet_traffic = preview_traffic
	_draw_map_size = _state().get("map", {}).get("size", MAP.SIZE)
	_draw_projection_size = Vector2(selection_inspector.preview_viewport.size)
	_draw_world_center = preview_center
	_draw_fit = preview_fit
	_draw_zoom = preview_zoom
	_draw_projection_active = true
	preview_rendering = true
	_draw_map_content()
	preview_rendering = false
	map_canvas = main_canvas
	world_batches = main_batches
	celestial_view = main_celestial
	structure_view = main_structures
	planet_traffic = main_traffic
	_draw_projection_active = main_projection[0]
	_draw_projection_size = main_projection[1]
	_draw_map_size = main_projection[2]
	_draw_world_center = main_projection[3]
	_draw_fit = main_projection[4]
	_draw_zoom = main_projection[5]

func _render_zoom() -> float:
	return _draw_zoom if _draw_projection_active else camera.zoom

func _draw_map() -> void:
	_begin_draw_projection()
	nebula_view.project(_screen_point(Vector2.ZERO), _draw_fit * _draw_zoom)
	_draw_map_content()
	_draw_projection_active = false

# Client-only light sources, using the already visibility-filtered hull poses.
func _prepare_world_lighting(state: Dictionary, points: Array, poses: Dictionary, bounds: Rect2, render_scale: float, station_view: Dictionary) -> void:
	var stars: Array = []
	var lamps: Array = []
	var flag_lights: Array = []
	var center: Vector2 = bounds.get_center()
	var radius: float = 10800.0 * render_scale
	var blockers: Array = []
	var station_blockers: Array = []
	for index in range(points.size()):
		if not fog_state.terrain_known(state, _me(), "planets", index) or not fog_state.is_explored(points[index], _map_size()):
			continue
		var pos: Vector2 = _screen_point(points[index])
		if not bounds.grow(radius).has_point(pos):
			continue
		var tint: Color = Color("#ffe6bb") if ECONOMY.has_planets(fog_state.system_view(state, index, _map_size())) else Color("#a7c9ff")
		var stellar_ring: float = celestial_view.star_draw_radius(_planet_radius(index, state))
		_keep_near_light(stars, [pos, radius, tint, 1.55, center.distance_squared_to(pos), true, stellar_ring])
		world_batches.draw_resource_glow(pos, 1800.0 * render_scale, tint, 0.045)
		# Only nearby visible planets cast eclipses, and only onto other planets.
		if not _fog_visible(points[index]):
			continue
		var system_radius: float = _planet_radius(index, state)
		for body in celestial_view.system_visual(index, state)["bodies"]:
			var at: Vector2 = pos + celestial_view.body_position(body, system_radius, celestial_view.orbit_time(state))
			var disc_radius: float = system_radius * float(body["size"]) * 0.55
			if disc_radius > 0.0 and bounds.grow(disc_radius * 2.0).has_point(at):
				_keep_near_light(blockers, [at, disc_radius, null, 0.0, center.distance_squared_to(at)])
	# A station shadow follows its observed pose, not star sight.
	for index in range(points.size()):
		if not ECONOMY.has_station(station_view["planets"][index]):
			continue
		var station_time: float = celestial_view.orbit_time(state) if fog_state.station_visible(state, index, _map_size()) else fog_state.station_observed_time(index)
		var station_at: Vector2 = _screen_point(ECONOMY.station_position(station_view, index, station_time))
		var station_extent: float = _station_radius()
		if bounds.grow(station_extent * 4.0).has_point(station_at):
			_keep_near_light(station_blockers, [station_at, station_extent, null, 0.0, center.distance_squared_to(station_at)])
	var scale: float = _ship_scale()
	var running: bool = int(state.get("time_speed", 1)) > 0
	for ship in state["ships"]:
		var id: int = int(ship["id"])
		if not poses.has(id) or bool(ship.get("cloaked", false)) or ECONOMY.is_static_structure(ship):
			continue
		var pose: Dictionary = poses[id]
		var pos: Vector2 = pose["point"]
		var hull_scale: float = scale * HULL_ART.visual_scale(str(ship["kind"]))
		if hull_scale <= 0.0 or not bounds.grow(120.0 * hull_scale).has_point(pos):
			continue
		if _ship_has_flag(ship):
			var flag_radius: float = WORLD_RENDER_BATCHES.FLAG_LIGHT_RADIUS * hull_scale
			if bounds.grow(flag_radius).has_point(pos):
				_keep_near_light(flag_lights, [pos, flag_radius, Color.WHITE, WORLD_RENDER_BATCHES.FLAG_LIGHT_STRENGTH, center.distance_squared_to(pos)])
		var direction: Vector2 = pose["direction"]
		var force: Vector2 = ship_motion.thrust_vector_for(id) if running else Vector2.ZERO
		var thrust: float = force.length()
		if thrust <= 0.035:
			continue
		var force_axis: Vector2 = force.normalized()
		if direction.dot(force_axis) > 0.9:
			pos = world_batches.exhaust_center(str(ship["kind"]), pos, direction, hull_scale, thrust)
		else:
			pos -= force_axis * hull_art.ui_radius(str(ship["kind"])) * hull_scale
		var radius_px: float = (22.0 + 18.0 * thrust) * hull_scale
		var strength: float = 0.32 * thrust
		if bounds.grow(radius_px).has_point(pos):
			_keep_near_light(lamps, [pos, radius_px, _empire_color(int(ship["owner"])), strength, center.distance_squared_to(pos)])
	var impacts: Array = world_effects.impact_lights(state, poses, _frame_service_refs(state), bounds, scale, celestial_view.orbit_time(state), _screen_point, _fog_visible, _empire_color)
	# Keep the total 16-source shader budget. Combat impacts retain priority;
	# active mining impacts then flags take priority over exhaust lights.
	var remaining: int = maxi(0, 16 - stars.size() - impacts.size())
	var mining_lights: Array = world_effects.mining_lights(state, poses, bounds, scale, celestial_view.orbit_time(state), _screen_point, _fog_visible, _empire_color).slice(0, remaining) if remaining > 0 else []
	for entry in impacts:
		world_batches.queue_lamp_glow(entry[0], float(entry[1]) * 0.55, entry[2], minf(0.9, float(entry[3])))
	for entry in mining_lights:
		world_batches.queue_lamp_glow(entry[0], float(entry[1]) * 0.55, entry[2], 0.35)
	world_batches.set_world_lights((stars + impacts + mining_lights + flag_lights + lamps).slice(0, 16), blockers, station_blockers)

# Each visible member adds 5% of the standard ship marker radius.
func _cluster_flag_radius(count: int) -> float:
	return WORLD_RENDER_BATCHES.SHIP_FLAG_RADIUS * minf(1.5, 1.0 + float(count) * 0.05)

# Screen-space clusters are rebuilt from visible poses only. An anchored
# radius prevents long chains of overlapping neighbors becoming one marker.
func _overview_clusters(state: Dictionary, poses: Dictionary) -> Dictionary:
	var markers: Dictionary = {}
	var buckets: Dictionary = {}
	var nearby_ships: Dictionary = {}
	var eligible: Array[Dictionary] = []
	var flag_radius: float = WORLD_RENDER_BATCHES.SHIP_FLAG_RADIUS
	var base_radius: float = flag_radius * 3.0
	var max_radius: float = lerpf(base_radius, flag_radius * 8.0, WORLD_RENDER_BATCHES.ship_flag_opacity(_ship_scale()))
	for ship in state["ships"]:
		var id: int = int(ship["id"])
		if not poses.has(id) or not _ship_has_flag(ship) or ECONOMY.colony_morphing(ship):
			continue
		# Static pirate installations keep their own role icon.
		if ECONOMY.is_static_structure(ship):
			continue
		var owner: int = int(ship["owner"])
		var point: Vector2 = poses[id]["point"]
		var bucket := Vector3i(owner, floori(point.x / max_radius), floori(point.y / max_radius))
		nearby_ships.get_or_add(bucket, []).append(point)
		eligible.append(ship)
	for ship in eligible:
		var id: int = int(ship["id"])
		var owner: int = int(ship["owner"])
		var point: Vector2 = poses[id]["point"]
		var bucket := Vector3i(owner, floori(point.x / max_radius), floori(point.y / max_radius))
		var chosen: int = -1
		var best: float = INF
		for x in range(-1, 2):
			for y in range(-1, 2):
				var lookup_bucket := bucket + Vector3i(0, x, y)
				for candidate in buckets.get(lookup_bucket, []):
					var anchor: Dictionary = markers[candidate]
					var distance: float = point.distance_squared_to(anchor["anchor"])
					if distance <= anchor["merge_radius_squared"] and (distance < best or (distance == best and int(candidate) < chosen)):
						chosen = int(candidate)
						best = distance
		if chosen < 0:
			chosen = id
			buckets.get_or_add(bucket, []).append(id)
			var crowd: float = _overview_crowding(nearby_ships, bucket, point, max_radius)
			var radius: float = lerpf(base_radius, max_radius, crowd)
			markers[id] = {"anchor": point, "merge_radius_squared": radius * radius, "point": Vector2.ZERO, "count": 0, "id": id, "owner": owner, "priority": -1, "role": WORLD_RENDER_BATCHES.FLAG_COLONY, "members": []}
		var marker: Dictionary = markers[chosen]
		marker["point"] += point
		marker["members"].append(id)
		marker["count"] += 1
		var priority: int = WORLD_RENDER_BATCHES.armada_flag_priority(str(ship["kind"]))
		if priority > int(marker["priority"]):
			marker["priority"] = priority
			marker["role"] = WORLD_RENDER_BATCHES.ship_flag_role(str(ship["kind"]))
			marker["kind"] = ship["kind"]
	for marker in markers.values():
		marker["point"] /= float(marker["count"])
	return markers

# Count once per anchor, not per ship. Even in a dense blob, stop as soon
# as the radius has reached its cap.
func _overview_crowding(nearby_ships: Dictionary, bucket: Vector3i, point: Vector2, radius: float) -> float:
	var count: int = 0
	var radius_squared: float = radius * radius
	for x in range(-1, 2):
		for y in range(-1, 2):
			for neighbor: Vector2 in nearby_ships.get(bucket + Vector3i(0, x, y), []):
				if point.distance_squared_to(neighbor) <= radius_squared:
					count += 1
					if count >= 24:
						return 1.0
	return inverse_lerp(4.0, 24.0, maxf(4.0, float(count)))

# The same marker layout serves rendering and picking. Commands that need
# one physical entity use the stable representative; selection uses members.
func _ship_click_hit(state: Dictionary, poses: Dictionary, point: Vector2) -> Dictionary:
	var scale: float = _ship_scale()
	if WORLD_RENDER_BATCHES.ship_flag_opacity(scale) > 0.001:
		var markers: Dictionary = _overview_clusters(state, poses)
		var nearest: float = INF
		var result: Dictionary = {}
		var grouped: Dictionary = {}
		for marker in markers.values():
			if int(marker["count"]) < 2:
				continue
			for member in marker["members"]:
				grouped[member] = true
			var distance: float = point.distance_to(marker["point"])
			if distance <= _cluster_flag_radius(int(marker["count"])) + 5.0 and distance < nearest:
				nearest = distance
				result = {"id": marker["id"], "distance": distance, "icon": true, "members": marker["members"], "kind": marker["kind"]}
		for ship in state["ships"]:
			var id: int = int(ship["id"])
			if grouped.has(id) or not poses.has(id) or not _ship_has_flag(ship) or ECONOMY.colony_morphing(ship):
				continue
			var distance: float = point.distance_to(poses[id]["point"])
			if distance <= WORLD_RENDER_BATCHES.SHIP_FLAG_RADIUS + 5.0 and distance < nearest:
				nearest = distance
				result = {"id": id, "distance": distance, "icon": true}
		if not result.is_empty():
			return result
	var nearest: float = INF
	var result: Dictionary = {}
	for id in poses:
		var distance: float = point.distance_to(poses[id]["point"])
		var kind: String = str(poses[id]["kind"])
		if distance <= maxf(5.0, hull_art.ui_radius(kind) * scale * HULL_ART.visual_scale(kind)) and distance < nearest:
			nearest = distance
			result = {"id": int(id), "distance": distance, "icon": false}
	return result

func _ship_has_flag(ship: Dictionary) -> bool:
	var owner: int = int(ship["owner"])
	return (owner == ECONOMY.PIRATE_OWNER and ship["kind"] == "pirate_base") or ((owner == ECONOMY.PIRATE_OWNER or (owner > 0 and not bool(ship.get("rogue", false)))) and not ECONOMY.is_static_structure(ship) and str(ship["kind"]) != "probe")

func _keep_near_light(lights: Array, entry: Array) -> void:
	if lights.size() >= 8 and float(entry[4]) >= float(lights.back()[4]):
		return
	var index: int = lights.size()
	while index > 0 and float(entry[4]) < float(lights[index - 1][4]):
		index -= 1
	lights.insert(index, entry)
	if lights.size() > 8:
		lights.pop_back()

func _draw_map_content() -> void:
	if not preview_rendering:
		_update_fog(_state())
		fog_overlay.queue_redraw()
		queued_order_overlay.queue_redraw()
		objectives_overlay.queue_redraw()
	celestial_view.begin_frame()
	planet_traffic.begin_frame()
	world_batches.begin_frame()
	if session == null:
		return
	var state: Dictionary = _state()
	if state.is_empty():
		return
	celestial_view.prepare_map(state)
	var viewport_bounds := Rect2(Vector2.ZERO, map_canvas.size)
	var render_scale: float = _fit() * _render_zoom()
	var points: Array = state["map"]["points"]
	var poses: Dictionary = preview_poses if preview_rendering else _ship_poses(state)
	if not preview_rendering:
		logistics_view.sample_traffic(state, poses, _map_size(), _empire_color)
		logistics_view.position_traffic(_screen_point(Vector2.ZERO), _map_size() * render_scale)
	var remembered_state: Dictionary = fog_state.observed_state(state, _map_size())
	var station_view: Dictionary = fog_state.station_observed_state(state, _map_size())
	_prepare_world_lighting(state, points, poses, viewport_bounds, render_scale, station_view)
	celestial_view.set_asteroid_lights(map_canvas, world_batches.world_lights)
	var font: Font = HUD.BODY_FONT
	var fields: Array = state["map"].get("fields", [])
	for field_index in range(fields.size()):
		var field: Dictionary = fields[field_index]
		var center: Vector2 = _screen_point(field["position"])
		if not viewport_bounds.grow(float(field.get("rock_extent", field["radius"])) * render_scale * 2.0 + 40.0).has_point(center):
			continue
		if not bool(field.get("antimatter", false)):
			var rock_view: Dictionary = fog_state.rock_view(field_index)
			var rocks: Array = rock_view.get("live", [])
			if fog_state.map_explored:
				rocks = rocks + rock_view.get("hidden", [])
			var transforms: Array[Transform2D] = MAP.asteroid_orbit_transforms(field, celestial_view.orbit_time(state))
			celestial_view.draw_asteroid_chunks({"chunks": rocks}, viewport_bounds, render_scale, map_canvas, _draw_projection_size * 0.5, _draw_world_center, _draw_fit, _draw_zoom, visual_clock, field_index, transforms)
			if selected_field == field_index and selected_rock >= 0:
				var rock: Dictionary = fog_state.rock_at(field_index, selected_rock)
				if not rock.is_empty() and _fog_visible(rock["position"]):
					_draw_rock_selection(map_canvas, rock, render_scale, MAP.asteroid_orbit_position(rock, transforms))
			continue
		if not fog_state.terrain_known(state, _me(), "fields", field_index):
			if bool(field.get("antimatter", false)):
				map_canvas.draw_string(font, center + Vector2(-10, 5), "?", HORIZONTAL_ALIGNMENT_CENTER, 20, 14, HUD.MUTED)
			continue
		var field_live: bool = _fog_visible(field["position"])
		field = fog_state.field_view(state, field_index, _map_size())
		if field.is_empty():
			continue
		var boundary := PackedVector2Array()
		for vertex in field["outline"]:
			boundary.append(_screen_point(vertex))
		if not boundary.is_empty():
			var special: bool = bool(field.get("antimatter", false))
			var edge_tint: Color = HUD.COLORS[ECONOMY.ANTIMATTER] if special else Color("#b9ac77")
			if selected_field == field_index:
				boundary.append(boundary[0])
				map_canvas.draw_polyline(boundary, HUD.ACCENT, 1.5, true)
			if special:
				map_canvas.draw_string(font, center + Vector2(-60, float(field["radius"]) * render_scale + 14.0), "Pulsar", HORIZONTAL_ALIGNMENT_CENTER, 120, 12, edge_tint)
		if bool(field.get("antimatter", false)):
			var pulse: float = 0.5 + 0.5 * sin(visual_clock * 3.0) if field_live else 0.5
			var star_radius: float = float(field["radius"]) * render_scale * 0.16
			var glow: Color = HUD.COLORS[ECONOMY.ANTIMATTER]
			world_batches.draw_resource_glow(center, star_radius * 2.0, glow, 0.6 + pulse * 0.4)
			map_canvas.draw_circle(center, star_radius, glow.lightened(0.7), true, -1.0, true)
			var axis: Vector2 = Vector2.from_angle(visual_clock * 0.8 if field_live else 0.0)
			map_canvas.draw_line(center - axis * star_radius * 4.0, center + axis * star_radius * 4.0, Color(glow, 0.45 + pulse * 0.4), maxf(1.0, star_radius * 0.45), true)
			continue
	for i in range(points.size()):
		var pos: Vector2 = _screen_point(points[i])
		if not fog_state.terrain_known(state, _me(), "planets", i):
			continue
		var live: bool = _fog_visible(points[i])
		var system: Dictionary = fog_state.system_view(state, i, _map_size())
		if system.is_empty():
			# Discovery may precede the first local observation.
			map_canvas.draw_circle(pos, 3.0, HUD.MUTED)
			continue
		var view: Dictionary = state if live else remembered_state
		var seen_at: float = float(state["elapsed"]) if live else fog_state.observed_time(i)
		var radius: float = _planet_radius(i, view)
		var tint: Color = _empire_color(int(system["owner"]))
		_draw_system(i, view, pos, radius, tint, -1.0 if live else seen_at)
		if _show_system_rings(i):
			var phase: float = 0.6 + 0.35 * sin(visual_clock * 3.0)
			for angle in range(4):
				var start: float = float(angle) * TAU / 4.0 + 0.1
				map_canvas.draw_arc(pos, maxf(5.0, celestial_view.star_draw_radius(radius)) + 8.0, start, start + 1.15, 14, Color(HUD.ACCENT, phase), 2.0, true)
	# Separate draw pass: stations are independent of star sight and position.
	var show_port_markers: bool = not preview_rendering and _can_select_station_ports(state)
	for i in range(station_view["planets"].size()):
		var system: Dictionary = station_view["planets"][i]
		if not ECONOMY.has_station(system):
			continue
		var structure_time: float = celestial_view.orbit_time(state) if fog_state.station_visible(state, i, _map_size()) else fog_state.station_observed_time(i)
		var tint: Color = _empire_color(int(system["owner"]))
		structure_view.draw_station(station_view, i, tint, structure_time, structure_time, building_selection_kind, selected_buildings)
		if int(system["owner"]) != 0:
			var alpha: float = WORLD_RENDER_BATCHES.ship_flag_opacity(_ship_scale())
			var at: Vector2 = _screen_point(ECONOMY.station_position(station_view, i, structure_time))
			if alpha > 0.0 and viewport_bounds.grow(100.0).has_point(at):
				var flag_tint: Color = _overview_flag_color(int(system["owner"]))
				world_batches.queue_ship_flag(at, WORLD_RENDER_BATCHES.STATION_FLAG_RADIUS, Color(flag_tint, alpha), WORLD_RENDER_BATCHES.FLAG_STATION)
				world_batches.queue_station_name(at - Vector2(0, structure_view.station_name_lift()), _system_name(i), Color(flag_tint, alpha))
		structure_view.draw_shipyards(station_view, i, tint, structure_time, selected, selected_yard, building_selection_kind, selected_buildings)
		structure_view.draw_attachments(station_view, i, tint, structure_time, selected_buildings if building_selection_kind == "attachment" else {}, show_port_markers and i == selected)
	var pose_overrides: Dictionary = {}
	_draw_salvage(state, poses, viewport_bounds, font)
	var service_refs: Dictionary = _frame_service_refs(state)
	for index in range(state["planets"].size()):
		var star_live: bool = index < points.size() and fog_state.discovered(state, _me(), "planets", index) and _fog_visible(points[index])
		var station_live: bool = fog_state.station_visible(state, index, _map_size())
		if not star_live and not station_live:
			continue
		var system: Dictionary = state["planets"][index]
		var station: Dictionary = system.get("station", {}) if station_live else {}
		if float(station.get("missile_until", -1.0)) >= float(state["elapsed"]) and station.has("missile_endpoint"):
			var launch: Vector2 = _screen_point(station["missile_origin"])
			var impact: Vector2 = _screen_point(station["missile_endpoint"])
			var phase: float = clampf(1.0 - (float(station["missile_until"]) - celestial_view.orbit_time(state)) / 0.65, 0.0, 1.0)
			var tip: Vector2 = launch.lerp(impact, phase)
			world_batches.queue_beam(tip - launch.direction_to(impact) * 12.0, tip, Color("#ffb36b"), 2.0)
			world_batches.queue_projectile(tip, 2.0, Color("#fff2d2"))
		var weapons: Array = station.get("weapons", [])
		for emitter in range(weapons.size()):
			var weapon: Dictionary = weapons[emitter]
			var target: int = int(weapon["target"])
			if (not poses.has(target) and not weapon.has("wall_laser_endpoint")) or float(weapon["laser_until"]) < float(state["elapsed"]):
				continue
			var center: Vector2 = _screen_point(ECONOMY.station_position(state, index, float(state["elapsed"])))
			var endpoint: Vector2 = _screen_point(weapon["wall_laser_endpoint"]) if weapon.has("wall_laser_endpoint") else poses[target]["point"]
			var offset: Vector2 = center.direction_to(endpoint).orthogonal() * (float(emitter) * 2.0 - float(weapons.size() - 1)) * 4.0 * _ship_scale(true)
			_draw_owned_laser(center + offset, endpoint, int(system["owner"]), 1.5)
		if station_live:
			for module in system.get("attachments", []):
				var target: int = int(module.get("target", -1))
				if float(module.get("laser_until", -1.0)) < float(state["elapsed"]) or (not poses.has(target) and not module.has("wall_laser_endpoint")):
					continue
				var origin: Vector2 = _screen_point(_building_world(state, Vector2i(index, int(module["station_slot"])), "attachment"))
				var endpoint: Vector2 = _screen_point(module["wall_laser_endpoint"]) if module.has("wall_laser_endpoint") else poses[target]["point"]
				_draw_owned_laser(origin, endpoint, int(system["owner"]), 2.0)
		var defenses: Dictionary = state["planets"][index].get("pds", {}) if star_live else {}
		if defenses.is_empty():
			continue
		var radius: float = _planet_radius(index, state)
		for slot in defenses:
			var battery: Dictionary = defenses[slot]
			var target: int = int(battery["target"])
			if (not poses.has(target) and not battery.has("wall_laser_endpoint")) or float(battery["laser_until"]) < float(state["elapsed"]):
				continue
			var origin: Vector2 = _screen_point(points[index])
			if celestial_view.planet_detail_opacity(index, radius) >= 0.5:
				origin += celestial_view.body_position(celestial_view.system_visual(index, state)["bodies"][slot], radius, celestial_view.orbit_time(state))
			var endpoint: Vector2 = _screen_point(battery["wall_laser_endpoint"]) if battery.has("wall_laser_endpoint") else poses[target]["point"]
			_draw_owned_laser(origin, endpoint, int(state["planets"][index]["owner"]), 2.0)
	for ship in state["ships"]:
		var shooter: int = int(ship["id"])
		if not poses.has(shooter):
			continue
		if float(ship.get("cannon_until", -1.0)) >= float(state["elapsed"]) and ship.has("cannon_endpoint"):
			var pose: Dictionary = poses[shooter]
			var direction: Vector2 = pose["direction"]
			var scale: float = _ship_scale() * HULL_ART.visual_scale("defense_cannon")
			var endpoints: Array = ship.get("cannon_endpoints", [ship["cannon_endpoint"], ship["cannon_endpoint"]])
			for emitter in range(endpoints.size()):
				var offset: float = -4.0 if emitter == 0 else 4.0
				var origin: Vector2 = (pose["point"] as Vector2) + (direction * 22.0 + direction.orthogonal() * offset) * scale
				_draw_owned_laser(origin, _screen_point(endpoints[emitter]), int(ship["owner"]), 1.5)
		if not ECONOMY.weapon_mounts(str(ship["kind"])).is_empty():
			world_effects.draw_mounted_shots(state, ship, poses[shooter], celestial_view, _screen_point, _empire_color, _ship_scale, world_batches)
		else:
			if ship.has("blaster_fired"):
				_draw_blaster_tracers(state, ship, poses)
			if float(ship.get("railgun_until", -1.0)) >= float(state["elapsed"]) and ship.has("railgun_endpoint"):
				var rail_origin: Vector2 = _screen_point(ship["railgun_origin"])
				var rail_end: Vector2 = _screen_point(ship["railgun_endpoint"])
				world_batches.queue_beam(rail_origin, rail_end, Color("#739dff"), 4.0)
				world_batches.queue_beam(rail_origin, rail_end, Color("#e7f2ff"), 1.5)
			if float(ship.get("missile_until", -1.0)) >= float(state["elapsed"]) and ship.has("missile_endpoint"):
				var a: Vector2 = _screen_point(ship["missile_origin"])
				var b: Vector2 = _screen_point(ship["missile_endpoint"])
				var phase: float = clampf(1.0 - (float(ship["missile_until"]) - celestial_view.orbit_time(state)) / 0.65, 0.0, 1.0)
				var axis: Vector2 = a.direction_to(b)
				for launcher in range(ECONOMY.missile_count(str(ship["kind"]))):
					var offset: Vector2 = axis.orthogonal() * (float(launcher) - float(ECONOMY.missile_count(str(ship["kind"])) - 1) * 0.5) * 6.0 * sin(phase * PI)
					var launch: Vector2 = a
					if poses.has(shooter):
						var facing: Vector2 = poses[shooter]["direction"]
						var mount: Vector2 = Vector2(4, 0) if ship["kind"] == "cruiser" else Vector2(8, -8 if launcher == 0 else 8)
						launch += (facing * mount.x + facing.orthogonal() * mount.y) * _ship_scale()
					var tip: Vector2 = launch.lerp(b, phase) + offset
					world_batches.queue_beam(tip - axis * 12.0, tip, Color("#ffb36b"), 2.0)
					world_batches.queue_projectile(tip, 2.0, Color("#fff2d2"))
			var target: int = int(ship.get("combat_target", -1))
			var yard_target: int = int(ship.get("yard_target", -1))
			var wall_beam: bool = ship.has("wall_laser_endpoint") and float(ship.get("wall_laser_until", -1.0)) >= float(state["elapsed"])
			if wall_beam:
				pose_overrides[shooter] = _draw_ship_laser(ship, pose_overrides.get(shooter, poses[shooter]), _screen_point(ship["wall_laser_endpoint"]), 1.5 if yard_target < -1 else 1.0)
			if not wall_beam and poses.has(shooter) and yard_target < -1 and float(ship.get("yard_laser_until", -1.0)) >= float(state["elapsed"]):
				var target_ref: Dictionary = service_refs.get(yard_target, {})
				var target_kind: String = target_ref.get("kind", "")
				var endpoint: Vector2 = target_ref.get("position", Vector2.INF)
				if target_kind == "attachment":
					endpoint = _building_world(state, Vector2i(int(target_ref["node"]), int(target_ref["entity"]["station_slot"])), "attachment")
				elif target_kind == "yard":
					endpoint = _building_world(state, Vector2i(int(target_ref["node"]), int(target_ref["slot"])), "shipyard")
				elif target_kind == "pds":
					var pds_index: int = int(target_ref["node"])
					var radius: float = _planet_radius(pds_index, state)
					if celestial_view.planet_detail_opacity(pds_index, radius) >= 0.5:
						endpoint = _building_world(state, Vector2i(pds_index, int(target_ref["slot"])), "pds")
				if endpoint.is_finite():
					pose_overrides[shooter] = _draw_ship_laser(ship, pose_overrides.get(shooter, poses[shooter]), _screen_point(endpoint), 1.5)
			if not wall_beam and poses.has(shooter) and poses.has(target) and float(ship.get("laser_until", 0.0)) >= float(state["elapsed"]):
				pose_overrides[shooter] = _draw_ship_laser(ship, pose_overrides.get(shooter, poses[shooter]), poses[target]["point"], 1.0)
		if bool(ship.get("retreating", false)) and poses.has(shooter) and (ship["route"] as Array).is_empty():
			var site: int = int(ship.get("repair_site", -1))
			if site >= 0 and site < state["planets"].size():
				var world: Vector2 = ECONOMY.station_position(state, site, float(state["elapsed"]))
				if int(ship["at"]) == site and (ship["position"] as Vector2).distance_to(world) <= ECONOMY.STATION_REPAIR_RANGE + ECONOMY.EPS and ECONOMY.repair_site_safe(state, ECONOMY.military_graph(state), int(ship["owner"]), site):
					var hub: Vector2 = _screen_point(ECONOMY.station_position(state, site, celestial_view.orbit_time(state)))
					var end: Vector2 = poses[shooter]["point"]
					var aim: Vector2 = hub.direction_to(end)
					if not aim.is_zero_approx():
						for side in [-1.0, 1.0]:
							var muzzle: Vector2 = hub + (aim * 0.8 + aim.orthogonal() * side * 0.35) * _station_radius()
							world_batches.queue_beam(muzzle, end, Color("#59e8a4"), 1.4)
		var repair: int = int(ship.get("repair_target", -1))
		if poses.has(shooter) and service_refs.has(repair):
			var origin: Vector2 = poses[shooter]["point"]
			var endpoint: Vector2 = poses[repair]["point"] if poses.has(repair) else _screen_point(service_refs[repair].get("repair_position", service_refs[repair]["position"]))
			if str(service_refs[repair].get("kind", "")) == "pds":
				var ref: Dictionary = service_refs[repair]
				endpoint = _screen_point(_building_world(state, Vector2i(int(ref["node"]), int(ref["slot"])), "pds"))
			var axis: Vector2 = origin.direction_to(endpoint)
			if not axis.is_zero_approx():
				if bool(ship.get("holding", false)):
					axis = poses[shooter]["direction"]
				for side in [-1.0, 1.0]:
					var muzzle: Vector2 = origin + (axis * WORLD_EFFECTS.MINER_MUZZLE.x + axis.orthogonal() * side * WORLD_EFFECTS.MINER_MUZZLE.y) * _ship_scale()
					world_batches.queue_beam(muzzle, endpoint, Color("#59e8a4"), 1.4)
	var ship_scale: float = _ship_scale()
	var flag_opacity: float = WORLD_RENDER_BATCHES.ship_flag_opacity(ship_scale)
	var overview_clusters: Dictionary = _overview_clusters(state, poses) if flag_opacity > 0.001 else {}
	var clustered_hulls: Dictionary = {}
	for marker in overview_clusters.values():
		if int(marker["count"]) >= 2:
			for member in marker["members"]:
				clustered_hulls[member] = true
	var ship_metrics_cache: Dictionary = {}
	var hull_bounds_by_kind: Dictionary = {}
	var owner_color_cache: Dictionary = {}
	var hull_texture_cache: Dictionary = {}
	var simulation_running: bool = int(state.get("time_speed", 1)) > 0
	var preview_ship_id: int = selection_inspector.preview_id() if preview_rendering else -1
	var wall_axes: Dictionary
	var wall_axes_ready: bool = false
	var selected_lookup: Dictionary = {}
	for id in selected_units:
		selected_lookup[id] = true
	for ship in state["ships"]:
		var ship_id: int = int(ship["id"])
		if not poses.has(ship_id):
			continue
		var kind: String = str(ship["kind"])
		var base_pose: Dictionary = poses[ship_id]
		var point: Vector2 = base_pose["point"]
		var scale: float = ship_scale * HULL_ART.visual_scale(kind)
		var hull_bounds: Rect2
		if hull_bounds_by_kind.has(kind):
			hull_bounds = hull_bounds_by_kind[kind]
		else:
			hull_bounds = viewport_bounds.grow(maxf(32.0, 80.0 * scale))
			hull_bounds_by_kind[kind] = hull_bounds
		var midpoint_visible: bool = hull_bounds.has_point(point)
		if not midpoint_visible and kind != "wall_segment":
			continue
		var pose: Dictionary = pose_overrides.get(ship_id, base_pose)
		var direction: Vector2 = pose["direction"]
		if kind == "wall_node":
			if not wall_axes_ready:
				wall_axes = STRUCTURE_VIEW.wall_node_axes(state["ships"], poses)
				wall_axes_ready = true
			direction = STRUCTURE_VIEW.wall_node_direction(wall_axes, ship_id)
		var owner: int = int(ship["owner"])
		if ship_id == preview_ship_id:
			selection_inspector.show_camera(direction)
		var empire: Color
		if owner_color_cache.has(owner):
			empire = owner_color_cache[owner]
		else:
			empire = _empire_color(owner)
			owner_color_cache[owner] = empire
		if kind == "wall_segment":
			if ECONOMY.static_complete(ship):
				structure_view.draw_wall_field(map_canvas, _screen_point(ship["wall_a"]), _screen_point(ship["wall_b"]), scale, empire, visual_clock, 1.0, viewport_bounds)
			elif owner != _me():
				structure_view.draw_static_construction(map_canvas, ship, point, scale, empire)
		if not midpoint_visible:
			continue
		var side: Vector2 = direction.orthogonal() * scale
		direction *= scale
		var cloaked: bool = bool(ship.get("cloaked", false))
		if not cloaked and scale >= 0.65 and not ECONOMY.is_static_structure(ship) and simulation_running:
			var engine_axis: Vector2 = poses[ship_id]["direction"]
			var force: Vector2 = ship_motion.thrust_vector_for(ship_id)
			var torque: float = ship_motion.turn_thrust_for(ship_id)
			world_batches.queue_directional_exhaust(kind, point, engine_axis, force, torque, scale, ship_id, viewport_bounds, empire)
			var thrust: float = force.length()
			if thrust > 0.035:
				var plume: Vector2 = point - force.normalized() * hull_art.ui_radius(kind) * scale
				if engine_axis.dot(force.normalized()) > 0.9:
					plume = world_batches.exhaust_center(kind, point, engine_axis, scale, thrust)
				world_batches.queue_lamp_glow(plume, (9.0 + 8.0 * thrust) * scale, empire, 0.22 * thrust)

		var hull_selected: bool = not preview_rendering and (ship_id == selected_ship_id or selected_lookup.has(ship_id))
		if hull_selected:
			if weapon_arc_lens and owner == _me() and selected_units.size() <= 32:
				_draw_weapon_arcs(ship, poses[ship_id])
			var radius: float = maxf(5.0, hull_art.ui_radius(kind) * scale)
			world_batches.draw_selection_ring(point, radius)
		# All zoom levels use the same world-space hull and centered flag.
		var metrics: Dictionary = ship_metrics_cache.get(kind, {})
		if metrics.is_empty():
			metrics = {"radius": hull_art.ui_radius(kind), "max_hp": ECONOMY.ship_max_hp(kind), "half_size": hull_art.texture_half_size(kind), "cargo_capacity": ECONOMY.cargo_capacity(kind) if kind in ECONOMY.SHIP_KINDS else 0.0}
			ship_metrics_cache[kind] = metrics
		var half_size: float = float(metrics["half_size"])
		var shield: float = _shield_fraction(ship)
		var has_flag: bool = _ship_has_flag(ship) and not ECONOMY.colony_morphing(ship)
		var visible_flag_opacity: float = flag_opacity * (0.45 if cloaked else 1.0) if has_flag else 0.0
		if not preview_rendering:
			var maximum_hp: float = ECONOMY.hull_max_hp(ship) if ECONOMY.is_static_structure(ship) else float(metrics["max_hp"])
			var display_capacity: float = 1.0 if kind == "science_ship" and float(ship.get("cargo", {}).get(ECONOMY.ANTIMATTER, 0.0)) > ECONOMY.EPS else float(metrics["cargo_capacity"])
			_draw_damage_bar(point, float(metrics["radius"]) * scale, float(ship.get("hp", maximum_hp)) / maximum_hp, shield, ship.get("cargo", {}), display_capacity, hull_selected, 1.0 - visible_flag_opacity)
		if kind == "colony_ship" and ship.has("colony_transform_progress"):
			structure_view.draw_colony_transform(ship, point, direction.normalized(), scale, empire, float(state["elapsed"]))
			continue
		if kind == "wall_segment":
			continue
		if ECONOMY.is_static_structure(ship) and not ECONOMY.static_complete(ship):
			if owner != _me():
				var construction_axis: Vector2 = direction.normalized() if kind == "wall_node" else Vector2.UP
				structure_view.draw_static_construction(map_canvas, ship, point, scale, empire, construction_axis)
			continue
		if kind == "warp_gate":
			var gate_radius: float = 44.0 * scale
			map_canvas.draw_circle(point, gate_radius, Color("#382b58"), true, -1.0, true)
			map_canvas.draw_arc(point, gate_radius, 0.0, TAU, 32, empire, scale * 2.0, true)
			map_canvas.draw_arc(point, gate_radius * 0.72, 0.0, TAU, 32, Color("#b998ff"), scale * 2.0, true)
			map_canvas.draw_circle(point, gate_radius * 0.48, Color("#151225"), true, -1.0, true)
			continue
		# hull_texture formats a string key; resolve it once per kind/owner.
		var owner_textures: Dictionary = hull_texture_cache.get(kind, {})
		if owner_textures.is_empty():
			hull_texture_cache[kind] = owner_textures
		var texture: Texture2D = owner_textures.get(owner)
		if texture == null:
			texture = hull_art.hull_texture(kind, empire, true, owner)
			owner_textures[owner] = texture
		var draw_order: float = -1.0 if ECONOMY.is_static_structure(ship) else float(ECONOMY.ship_size(kind)) * 1000.0 + half_size * HULL_ART.visual_scale(kind)
		var art_angle: float = direction.angle() + HULL_ART.sprite_heading_offset(kind)
		if kind == "pirate_base":
			art_angle = celestial_view.orbit_time(state) * 0.12
			world_batches.queue_lamp_glow(point, 25.0 * scale, Color("#ffb66a"), 0.48)
			var yard_point: Vector2 = _screen_point(ECONOMY.pirate_yard_position(ship))
			var yard_scale: float = ship_scale
			world_batches.queue_station_connector(point, yard_point, Color("#536273"), maxf(1.0, yard_scale * 5.0))
			var yard_rect := Rect2(yard_point - Vector2(18, 11) * yard_scale, Vector2(36, 22) * yard_scale)
			var yard_axis: Vector2 = point.direction_to(yard_point)
			world_batches.queue_overview_hull(hull_art.hull_texture("shipyard", empire, true), yard_point, yard_axis.orthogonal().angle(), HULL_ART.SHIPYARD_HALF_LENGTH * yard_scale)
			if ship.has("pirate_yard_kind"):
				var completion: float = clampf(1.0 - (float(ship["pirate_yard_ready"]) - float(state["elapsed"])) / ECONOMY.PIRATE_YARD_BUILD_TIME, 0.0, 1.0)
				map_canvas.draw_rect(Rect2(yard_rect.position, Vector2(yard_rect.size.x * completion, yard_rect.size.y)), Color("#ba785c80"))
		var art_point: Vector2 = point
		if kind in ECONOMY.SHIP_KINDS and not ECONOMY.colony_morphing(ship) and scale >= 0.65:
			# Cosmetic drift only: stable independent phases, fading under thrust.
			var idle_weight: float = ship_motion.drift_weight_for(ship_id)
			var phase: float = float(posmod(ship_id * 137, 997)) * TAU / 997.0
			var drift_axis: Vector2 = Vector2.from_angle(phase)
			var drift_time: float = game_visual_clock * (0.65 + float(posmod(ship_id * 53, 31)) * 0.012)
			art_point += (drift_axis * sin(drift_time + phase) + drift_axis.orthogonal() * sin(drift_time * 0.73 + phase * 1.7) * 0.65) * 2.5 * scale * idle_weight
		if not ECONOMY.is_static_structure(ship) and simulation_running and scale >= 0.65:
			art_point += WORLD_EFFECTS.weapon_recoil(ship, celestial_view.orbit_time(state), direction.normalized()) * scale
		# Anchor the beam to the same cosmetic drift as the sprite. Draw on
		# the parent canvas, behind the mobile hull batches.
		if not cloaked and WORLD_EFFECTS.mining_beam_active(ship) and scale >= 0.65:
			var rock: Vector2 = _screen_point(ECONOMY.mining_visual_rock(state, ship, celestial_view.orbit_time(state)))
			for sign in [-1.0, 1.0]:
				var emitter: Vector2 = art_point + direction * 5.0 + side * sign * WORLD_EFFECTS.MINER_MUZZLE.y
				var impact: Vector2 = rock + side * sign * 2.0
				var width: float = maxf(0.6, scale * 0.42)
				map_canvas.draw_line(emitter, impact, Color(empire, 0.18), width * 2.6, true)
				map_canvas.draw_line(emitter, impact, empire.lightened(0.30), width, true)
				var beam_axis: Vector2 = emitter.direction_to(impact)
				for k in range(4):
					var phase: float = fposmod(game_visual_clock * 1.8 + float(k) * 0.25 + sign * 0.1, 1.0)
					var wave: Vector2 = emitter.lerp(impact, phase)
					var wing: Vector2 = beam_axis.orthogonal() * width * 1.5 * sin(phase * PI)
					map_canvas.draw_line(wave - wing, wave + wing, Color(empire.lightened(0.6), sin(phase * PI) * 0.65), width * 0.65, true)
				for k in range(3):
					var age: float = fposmod(game_visual_clock * 3.0 + float(k) / 3.0, 1.0)
					var spark: Vector2 = impact - beam_axis * age * 6.0 * scale + beam_axis.orthogonal() * sign * age * float(k + 1) * scale
					map_canvas.draw_circle(spark, maxf(0.5, width * (1.0 - age)), Color(1.0, 0.85, 0.45, 1.0 - age))
		if shield > 0.0 and half_size * scale >= 3.0 and visible_flag_opacity < 0.98:
			world_batches.queue_overview_hull(hull_art.shield_texture(kind, texture), art_point, art_angle, half_size * scale * HULL_ART.shield_extent_multiplier(), cloaked, draw_order - 0.1 if draw_order >= 0.0 else -1.0, shield, WORLD_RENDER_BATCHES.shield_impact(ship, float(state["elapsed"])))
		world_batches.queue_overview_hull(texture, art_point, art_angle, half_size * scale, cloaked, draw_order, 0.0 if cloaked else 1.0)
		if visible_flag_opacity > 0.001 and not clustered_hulls.has(ship_id):
			var flag_tint: Color = _overview_flag_color(owner)
			world_batches.queue_ship_flag(point, WORLD_RENDER_BATCHES.SHIP_FLAG_RADIUS, Color(flag_tint, visible_flag_opacity), WORLD_RENDER_BATCHES.ship_flag_role(kind))
	for marker in overview_clusters.values():
		if int(marker["count"]) < 2:
			continue
		var center: Vector2 = marker["point"]
		if not viewport_bounds.grow(32.0).has_point(center):
			continue
		var tint: Color = _overview_flag_color(int(marker["owner"]))
		var radius: float = _cluster_flag_radius(int(marker["count"]))
		world_batches.queue_ship_flag(center, radius, Color(tint, flag_opacity), int(marker["role"]))
		world_batches.queue_fleet_count(center - Vector2(0.0, radius + 4.0), int(marker["count"]), Color(tint.lightened(0.3), flag_opacity))
	# Council intelligence is an icon-only contact, never a fog reveal.
	if not preview_rendering and not fog_state.observing and ECONOMY.faction_has_shared_technology(state, _me(), "pirate_early_warning"):
		for ship in state["ships"]:
			if int(ship["owner"]) != ECONOMY.PIRATE_OWNER or poses.has(int(ship["id"])):
				continue
			if fog_state.is_sensor_contact(int(ship["id"])):
				continue
			var point: Vector2 = _screen_point(ship_motion.world_position(ship, points, session))
			if viewport_bounds.grow(32.0).has_point(point):
				world_batches.queue_ship_flag(point, WORLD_RENDER_BATCHES.SHIP_FLAG_RADIUS, _overview_flag_color(ECONOMY.PIRATE_OWNER), WORLD_RENDER_BATCHES.ship_flag_role(str(ship["kind"])), true)
	world_effects.draw_destructions(viewport_bounds, visual_clock, _ship_scale, _screen_point, world_batches)
	world_batches.flush_world(visual_clock, hull_art)
	var transfer_poses: Dictionary = poses
	if not pose_overrides.is_empty():
		transfer_poses = poses.duplicate()
		for id in pose_overrides:
			transfer_poses[id] = pose_overrides[id]
	world_effects.draw_cargo_transfers(state, transfer_poses, service_refs, viewport_bounds, visual_clock, _ship_scale, map_canvas, _transfer_anchor, _station_radius())
	world_batches.flush_indicators()
	if not preview_rendering:
		world_effects.draw_collection_text(state, transfer_poses, viewport_bounds, map_canvas, font)

func _draw_objectives_overlay() -> void:
	if session == null:
		return
	var state: Dictionary = _state()
	if state.is_empty():
		return
	conquest_ui.draw(state)
	notice_ui.draw(HUD.BODY_FONT)

func _empire_name(id: int) -> String:
	return empire_ui.empire_name(id)

func _confirm_war(other: int, ids: Array = [], target: int = -1) -> void:
	empire_ui.confirm_war(other, ids, target)

func _open_empire() -> void:
	if not ECONOMY.campaign_allows(_state(), _me(), "diplomacy"):
		return
	empire_ui.open()

func _open_trade() -> void:
	if not ECONOMY.campaign_allows(_state(), _me(), "diplomacy"):
		return
	empire_ui.open(3)

func _toggle_empire() -> void:
	if not ECONOMY.campaign_allows(_state(), _me(), "diplomacy"):
		return
	empire_ui.toggle()

func _empire_hotkey() -> int:
	return hotkeys.value("empire", hotkeys.overrides)

func _any_selected_station_buildable(key: String, primary: Dictionary) -> bool:
	if building_selection_kind != "station" or selected_buildings.size() <= 1:
		return _station_buildable(key, primary)
	var state: Dictionary = _state()
	for ref in selected_buildings:
		if _building_valid(state, ref, "station"):
			var p: Dictionary = state["planets"][ref.x]
			if int(p["owner"]) == _me() and _station_buildable(key, p):
				return true
	return false

func _station_buildable(key: String, p: Dictionary) -> bool:
	if ECONOMY.station_queue_count(p) >= ECONOMY.STATION_QUEUE_LIMIT:
		return false
	if key in ECONOMY.RESOURCES:
		return ECONOMY.building_available(p, key, _state()) and ECONOMY.construction_affordable(_state(), p, ECONOMY.building_cost(p, key))
	match key:
		"warehouse":
			return ECONOMY.warehouse_available(p, _state()) and ECONOMY.construction_affordable(_state(), p, ECONOMY.base_recipe_cost("warehouse", ECONOMY.next_warehouse_level(p)))
		"housing":
			if ECONOMY.has_planets(p):
				return ECONOMY.habitation_available(p, _state()) and ECONOMY.construction_affordable(_state(), p, ECONOMY.habitation_cost(p))
			return ECONOMY.orbital_housing_available(p, _state()) and ECONOMY.construction_affordable(_state(), p, ECONOMY.base_recipe_cost("orbital_housing", ECONOMY.next_orbital_housing_level(p)))
		"yard":
			var level: int = ECONOMY.next_shipyard_slot(p)
			return level > 0 and ECONOMY.construction_affordable(_state(), p, ECONOMY.base_recipe_cost("yard", level))
		"pds":
			return ECONOMY.next_pds(p) >= 0 and ECONOMY.pds_job(p).is_empty() and ECONOMY.construction_affordable(_state(), p, ECONOMY.base_recipe_cost("pds", 1))
	return ECONOMY.station_upgrade_available(p, key, _state()) and ECONOMY.construction_affordable(_state(), p, ECONOMY.base_recipe_cost(key, 1))

# Local debug-build command registry. No evaluation and no development RPCs.
func _dev_console_modal_open() -> bool:
	if developer_tools.music_dialog_open() or conquest_ui.dialog_visible() or empire_ui.dialog_visible():
		return true
	for dialog in [match_menu, match_result_dialog, codex, match_settings.hotkey_dialog]:
		if is_instance_valid(dialog) and dialog.visible:
			return true
	return false
