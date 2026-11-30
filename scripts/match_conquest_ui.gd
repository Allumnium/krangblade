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
var research_vote: Button
var objectives_expanded: bool = true
var favor_expanded: bool = false
var completion_seen: Dictionary = {}
var completion_clock: int = 0
var completion_player: int = -1

func build(_owner: Control, session_node: Node, canvas: Control, overlay: Control, header: float, player_query: Callable, color_index_query: Callable, color_query: Callable, _icon_query: Callable, _population_query: Callable) -> void:
	session = session_node
	map_canvas = canvas
	objectives_overlay = overlay
	header_height = header
	local_player = player_query
	color_index = color_index_query
	empire_color = color_query
	objectives_toggle = _make_toggle("−", "Collapse objectives", _toggle_objectives)
	favor_toggle = _make_toggle("+", "Expand Imperial favor standings", _toggle_favor)
	research_vote = _make_toggle("Vote", "Vote for Shield research or abstain", _toggle_research_vote)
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
	return false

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
	var value_text: String = "%+.0f" % value if not is_zero_approx(value) else "0"
	objectives_overlay.draw_string(font, Vector2(x, y + 21.0), "Your favor", HORIZONTAL_ALIGNMENT_LEFT, -1, 12, HEADER_TINT)
	objectives_overlay.draw_string(font, Vector2(edge - 52.0, y + 21.0), value_text, HORIZONTAL_ALIGNMENT_RIGHT, 52.0, 13, _favor_color(value))
	_draw_favor_bar(x, y + 28.0, maxf(1.0, edge - x), value)
	_draw_research(state, font, x, edge, y + 49.0)
	if favor_expanded:
		_draw_standings(state, font, x, edge, y + 112.0)

func _draw_research(state: Dictionary, font: Font, x: float, edge: float, y: float) -> void:
	var research: Dictionary = state.get("shared_research", {})
	var project: String = ECONOMY.SHIELD_PROJECT_ID
	var done: bool = research.get("completed", []).has(project)
	var active: bool = research.get("active", "") == project
	var progress: float = ECONOMY.SHIELD_RESEARCH_POINTS if done else (float(research.get("progress", 0.0)) if active else float(research.get("paused_progress", {}).get(project, 0.0)))
	var width: float = maxf(1.0, edge - x)
	var player: int = int(local_player.call())
	var contributions: Dictionary = research.get("contributions", {}).get(project, {})
	var best: float = 0.0
	for amount in contributions.values():
		best = maxf(best, float(amount))
	var leader: String = "—"
	var leaders: Array = []
	var roster: Dictionary = session.get("players")
	for id in contributions:
		if best > 0.0 and is_equal_approx(float(contributions[id]), best):
			leaders.append(str(roster.get(id, {}).get("name", "Empire" if ECONOMY.is_imperial_owner(state, int(id)) else "Player %d" % int(id))))
	if not leaders.is_empty():
		leader = ", ".join(leaders)
	var eligible: bool = ECONOMY.faction_has_shared_technology(state, player, project)
	objectives_overlay.draw_string(font, Vector2(x, y), "Shields · %s" % ("Unlocked" if done else ("Early access" if eligible else ("Researching" if active else "Available"))), HORIZONTAL_ALIGNMENT_LEFT, width - 72.0, 12, DONE_TINT if eligible else HEADER_TINT)
	objectives_overlay.draw_rect(Rect2(x, y + 7.0, width, 5.0), Color("#29404e"))
	objectives_overlay.draw_rect(Rect2(x, y + 7.0, width * clampf(progress / ECONOMY.SHIELD_RESEARCH_POINTS, 0.0, 1.0), 5.0), DONE_TINT)
	objectives_overlay.draw_string(font, Vector2(x, y + 27.0), "%.1f / %.0f RP · You: %.1f RP" % [progress, ECONOMY.SHIELD_RESEARCH_POINTS, float(contributions.get(player, 0.0))], HORIZONTAL_ALIGNMENT_LEFT, width, 11, HEADER_TINT)
	objectives_overlay.draw_string(font, Vector2(x, y + 43.0), "Lead: %s (%.1f RP)" % [leader, best], HORIZONTAL_ALIGNMENT_LEFT, width, 11, HEADER_TINT)

func _toggle_research_vote() -> void:
	var state: Dictionary = session.get("economy")
	var research: Dictionary = state.get("shared_research", {})
	var current: String = str(research.get("ballots", {}).get(int(local_player.call()), ""))
	session.request_research_vote("" if current == ECONOMY.SHIELD_PROJECT_ID else ECONOMY.SHIELD_PROJECT_ID)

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
	var research: Dictionary = state.get("shared_research", {})
	research_vote.visible = active and int(state.get("imperial_owner", 0)) > 0 and research.get("proposals", {}).has(ECONOMY.SHIELD_PROJECT_ID) and not research.get("completed", []).has(ECONOMY.SHIELD_PROJECT_ID)
	research_vote.text = "Abstain" if research.get("ballots", {}).get(int(local_player.call()), "") == ECONOMY.SHIELD_PROJECT_ID else "Vote"
	research_vote.position = Vector2(map_canvas.size.x - CONTENT_RIGHT_MARGIN - 68.0, _favor_heading_y(state) + 35.0)
	research_vote.size = Vector2(68.0, 17.0)

func refresh(state: Dictionary) -> void:
	_update_completion(state)
	layout()
