extends RefCounted
## Per-match chat and notification history; client presentation only.
const HUD = preload("res://scripts/ui_theme.gd")
const ECONOMY = preload("res://scripts/economy_rules.gd")
const RULES = preload("res://scripts/lobby_rules.gd")
const COLORS = RULES.EMPIRE_COLORS

const NOTICE_HISTORY_LIMIT: int = 250
const NOTICE_LIFETIME_MS: int = 10000
const TACTICAL_BELL_MS: int = 30000
const ROUTINE_BELL_MS: int = 60000
const MILESTONE_BELL_MS: int = 120000
var tactical_hit_rects: Array[Dictionary] = []
var idle_warning: Button
var idle_targets: Array[Dictionary] = []
var idle_cursor: int = 0
var match_chat_edit: LineEdit
var match_chat_panel: PanelContainer
var match_chat_log: RichTextLabel
var match_chat_content: VBoxContainer
var notice_history: Array[Dictionary] = []
var notice_seen: Dictionary = {}
var campaign_notice_seen: Dictionary = {}
var notification_serial: int = 0
var notification_revision: int = 0
var notification_floor: int = 0
var notifications: Array[Dictionary] = []

var map_canvas: Control
var objectives_overlay: Control
var minimap: Control
var timer_panel: Control
var session: Node
var header_height: float
var objectives_width: float
var local_player: Callable
var color_index: Callable
var jump_location: Callable

func build(canvas: Control, overlay: Control, session_node: Node, header: float, objective_width: float, player_query: Callable, color_query: Callable, jump_query: Callable) -> void:
	map_canvas = canvas
	objectives_overlay = overlay
	session = session_node
	header_height = header
	objectives_width = objective_width
	local_player = player_query
	color_index = color_query
	jump_location = jump_query
	match_chat_panel = PanelContainer.new()
	match_chat_panel.z_index = 6
	match_chat_panel.add_theme_stylebox_override("panel", HUD.surface(Color("#0c1928d9"), Color("#45617b"), 6, 4))
	map_canvas.add_child(match_chat_panel)
	match_chat_content = VBoxContainer.new()
	match_chat_content.add_theme_constant_override("separation", 4)
	match_chat_panel.add_child(match_chat_content)
	match_chat_log = RichTextLabel.new()
	match_chat_log.size_flags_vertical = Control.SIZE_EXPAND_FILL
	match_chat_log.add_theme_font_size_override("normal_font_size", 13)
	match_chat_log.scroll_active = true
	match_chat_log.scroll_following = true
	match_chat_log.selection_enabled = true
	match_chat_log.meta_clicked.connect(_jump_history_alert)
	match_chat_content.add_child(match_chat_log)
	match_chat_edit = LineEdit.new()
	match_chat_edit.placeholder_text = "All chat · Enter sends · Esc closes"
	match_chat_edit.max_length = 250
	match_chat_content.add_child(match_chat_edit)
	match_chat_panel.hide()
	idle_warning = Button.new()
	idle_warning.z_index = 6
	idle_warning.focus_mode = Control.FOCUS_NONE
	idle_warning.add_theme_color_override("font_color", Color("#ffb16b"))
	idle_warning.add_theme_font_size_override("font_size", 13)
	idle_warning.pressed.connect(_jump_idle_harvester)
	map_canvas.add_child(idle_warning)
	idle_warning.hide()

func _jump_idle_harvester() -> void:
	if idle_targets.is_empty():
		return
	var ship: Dictionary = idle_targets[idle_cursor % idle_targets.size()]
	idle_cursor = (idle_cursor + 1) % idle_targets.size()
	jump_location.call({"point": ship["position"], "target": ship["id"]})

func attach_minimap(control: Control, timer: Control = null) -> void:
	minimap = control
	timer_panel = timer
	minimap.item_rect_changed.connect(layout)
	if is_instance_valid(timer_panel):
		timer_panel.item_rect_changed.connect(layout)

func is_built() -> bool:
	return is_instance_valid(match_chat_panel)

func is_open() -> bool:
	return is_built() and match_chat_panel.visible

func contains_point(point: Vector2) -> bool:
	return (is_open() and match_chat_panel.get_global_rect().has_point(point)) or (is_instance_valid(idle_warning) and idle_warning.visible and idle_warning.get_global_rect().has_point(point))

func open(state: Dictionary, alerts: Dictionary) -> void:
	sync_history(state, alerts)
	layout()
	_rebuild_notice_log()
	match_chat_panel.show()
	match_chat_log.call_deferred("scroll_to_line", maxi(0, match_chat_log.get_line_count() - 1))
	match_chat_edit.grab_focus()

func clear_hit_rects() -> void:
	tactical_hit_rects.clear()

func jump_tactical_alert(point: Vector2) -> bool:
	for hit in tactical_hit_rects:
		if (hit["rect"] as Rect2).has_point(point):
			jump_location.call(hit["alert"])
			return true
	return false

func _jump_history_alert(meta: Variant) -> void:
	if meta is Dictionary:
		jump_location.call(meta)

func layout() -> void:
	if not is_instance_valid(match_chat_panel) or not is_instance_valid(minimap):
		return
	var width: float = _notification_width()
	var bottom: float = _notification_bottom()
	if is_instance_valid(idle_warning) and idle_warning.visible:
		idle_warning.size = Vector2(width, 26.0)
		idle_warning.position = Vector2(_notification_left(), bottom - idle_warning.size.y)
		bottom -= idle_warning.size.y + 4.0
	var height: float = minf(300.0, maxf(80.0, bottom - header_height - 12.0))
	match_chat_panel.size = Vector2(width, height)
	match_chat_panel.position = Vector2(_notification_left(), bottom - match_chat_panel.size.y)

func close() -> void:
	if is_instance_valid(match_chat_panel):
		match_chat_edit.release_focus()
		match_chat_panel.hide()
		match_chat_edit.clear()

func _notification_width() -> float:
	var available: float = maxf(80.0, map_canvas.size.x - objectives_width - 16.0)
	return minf(clampf(minimap.size.x + 80.0, 260.0, 420.0), available) if is_instance_valid(minimap) else minf(320.0, available)

func _notification_left() -> float:
	return minimap.global_position.x - map_canvas.global_position.x if is_instance_valid(minimap) else 8.0

func _notification_bottom() -> float:
	return minimap.global_position.y - map_canvas.global_position.y - 6.0 - (timer_panel.size.y if is_instance_valid(timer_panel) else 0.0) if is_instance_valid(minimap) else map_canvas.size.y * 0.6

func _append_notice(entry: Dictionary) -> void:
	if bool(entry.get("notification", false)):
		notification_revision += 1
		notifications.append(entry)
		if notifications.size() > 40:
			notifications.pop_front()
		if entry.get("action", "") != "research":
			notification_serial += 1
			entry["serial"] = notification_serial
	notice_history.append(entry)
	if notice_history.size() > NOTICE_HISTORY_LIMIT:
		notice_history.pop_front()
		if is_instance_valid(match_chat_panel) and match_chat_panel.visible:
			_rebuild_notice_log()
	elif is_instance_valid(match_chat_panel) and match_chat_panel.visible:
		_append_notice_log(entry)

func _append_notice_log(entry: Dictionary) -> void:
	if not match_chat_log.get_parsed_text().is_empty():
		match_chat_log.newline()
	match_chat_log.push_color(entry["tint"])
	if entry.has("alert"):
		match_chat_log.push_meta(entry["alert"])
	if bool(entry.get("currency", false)):
		HUD.add_credit_text(match_chat_log, str(entry["text"]), 13)
	else:
		match_chat_log.add_text(entry["text"])
	if entry.has("alert"):
		match_chat_log.pop()
	match_chat_log.pop()

func _rebuild_notice_log() -> void:
	match_chat_log.clear()
	for entry in notice_history:
		_append_notice_log(entry)

func expire_notifications(now: int) -> bool:
	var changed: bool = false
	for i in range(notifications.size() - 1, -1, -1):
		var entry: Dictionary = notifications[i]
		var lifetime: int = TACTICAL_BELL_MS if entry.has("alert") else (MILESTONE_BELL_MS if entry.get("action", "") == "favor" else ROUTINE_BELL_MS)
		if now - int(entry["born"]) >= lifetime:
			notifications.remove_at(i)
			changed = true
	if changed:
		notification_revision += 1
	return changed

func unread_notification_count(seen_serial: int) -> int:
	var count: int = 0
	for entry in notifications:
		if int(entry.get("serial", 0)) > seen_serial:
			count += 1
	return count

func notification_entries() -> Array[Dictionary]:
	expire_notifications(Time.get_ticks_msec())
	var entries: Array[Dictionary] = notifications.duplicate()
	entries.reverse()
	return entries

func post_research_start(message: String) -> void:
	_append_notice({"text": message, "tint": Color("#8ee2a9"), "born": Time.get_ticks_msec(), "notification": true, "action": "research"})

func jump_notification(alert: Dictionary) -> void:
	jump_location.call(alert)

func local_console_notice(message: String) -> void:
	_append_notice({"text": message, "tint": HUD.MUTED, "born": Time.get_ticks_msec()})

func post_save_error(message: String) -> void:
	post_action_error(message)

func post_action_error(message: String) -> void:
	_append_notice({"text": message, "tint": Color("#e9a276"), "born": Time.get_ticks_msec(), "notification": true})

func clear_history() -> void:
	notice_history.clear()
	notifications.clear()
	notification_floor = notification_serial
	notification_revision += 1
	match_chat_log.clear()
	tactical_hit_rects.clear()
	objectives_overlay.queue_redraw()

# Called at the moment the local dialogue queue presents a line, even if
# audio is disabled or missing. IDs remain seen after clearing chat.
func post_campaign_message(chapter: int, message: Dictionary) -> void:
	var id: String = str(message.get("id", ""))
	var speaker: String = str(message.get("speaker", ""))
	var dialogue: String = str(message.get("text", ""))
	var identity: String = str([chapter, id])
	if id.is_empty() or speaker.is_empty() or dialogue.is_empty() or campaign_notice_seen.has(identity):
		return
	campaign_notice_seen[identity] = true
	_append_notice({"text": "%s: %s" % [speaker, dialogue], "tint": Color("#b8d9ef"), "born": Time.get_ticks_msec()})

func sync_history(state: Dictionary, alerts: Dictionary) -> void:
	if not is_instance_valid(match_chat_panel) or str(session.get("phase")) != "match" or state.is_empty():
		return
	idle_targets = ECONOMY.idle_harvesters(state, int(local_player.call()))
	idle_warning.text = "Warning: %d idle harvesters" % idle_targets.size()
	var was_visible: bool = idle_warning.visible
	idle_warning.visible = not idle_targets.is_empty()
	if was_visible != idle_warning.visible:
		layout()
	var now: int = Time.get_ticks_msec()
	var current: Dictionary = {}
	var incoming: Array[Dictionary] = []
	for item in session.get("match_chat"):
		var key: String = "chat:" + str([item["sender"], item["received_ms"], item["text"]])
		current[key] = true
		if not notice_seen.has(key):
			var index: int = clampi(int(item.get("sender_color", color_index.call(int(item["sender"])))), 0, RULES.MAX_PLAYERS)
			incoming.append({"text": str(item["text"]), "tint": COLORS[index], "born": int(item["received_ms"])})
	for key in alerts:
		var alert: Dictionary = alerts[key]
		var identity: String = "alert:" + str([key, alert["born"]])
		current[identity] = true
		if not notice_seen.has(identity):
			var tint := Color("#ffb16b") if str(key).begins_with("approach:") else Color("#ff7777")
			incoming.append({"text": str(alert["text"]), "tint": tint, "born": int(alert["born"]), "alert": alert.duplicate(true), "notification": true})
	var roster: Dictionary = session.get("players")
	for event in state.get("favor_purchase_events", []):
		var identity: String = "favor_purchase:" + str(event["id"])
		current[identity] = true
		if notice_seen.has(identity):
			continue
		var buyer: String = str(roster.get(event["player"], {}).get("name", "Empire %d" % int(event["player"])))
		incoming.append({"text": "%s purchased 5 Imperial Favor for 10,000 GC" % buyer, "tint": Color("#e9cb7c"), "born": now, "notification": true, "action": "favor"})
	var milestones: Dictionary = state.get("favor_milestones", {})
	for player in milestones:
		for threshold in milestones[player]:
			var identity: String = "favor_milestone:" + str([player, threshold])
			current[identity] = true
			if notice_seen.has(identity):
				continue
			var name_text: String = str(roster.get(player, {}).get("name", "Empire %d" % int(player)))
			var message: String = "%s reached %d favor · %d points from victory!" % [name_text, int(threshold), int(ECONOMY.IMPERIAL_FAVOR_MAX) - int(threshold)]
			incoming.append({"text": message, "tint": Color("#ff7777") if int(threshold) == 90 else Color("#ffb16b"), "born": now, "notification": true, "action": "favor"})
	var transfers: Dictionary = state.get("defeat_credit_transfers", {})
	for defeated in transfers:
		var identity: String = "defeat_gc:" + str(defeated)
		current[identity] = true
		if notice_seen.has(identity):
			continue
		var payouts: Dictionary = transfers[defeated]
		var total: float = 0.0
		for amount in payouts.values():
			total += float(amount)
		var name_text: String = str(roster.get(defeated, {}).get("name", "Player")).left(20)
		var message: String = "%s defeated · {credit} %.2f shared among %d allies" % [name_text, total, payouts.size()]
		if payouts.has(local_player.call()):
			message += " · You received {credit} %.2f" % float(payouts[local_player.call()])
		incoming.append({"text": message, "tint": Color("#e9cb7c"), "born": now, "currency": true, "notification": true})
	for event in state.get("objective_events", []):
		if int(event["player"]) != local_player.call():
			continue
		var identity: String = "objective:" + str([event.get("objective", ""), event.get("reward", ""), event["elapsed"]])
		current[identity] = true
		if notice_seen.has(identity):
			continue
		var name_text: String = str(roster.get(event["player"], {}).get("name", "Player")).left(20)
		var message: String
		var tint := Color("#e9cb7c")
		if event.has("reward"):
			message = "%s acquired %s (Unique)" % [name_text, ECONOMY.CONQUEST_REWARDS[event["reward"]][0]]
			tint = Color("#c7aaff")
		else:
			message = "%s completed %s · +%d CP" % [name_text, ECONOMY.objective_label(str(event["objective"])), int(event["award"])]
			if not bool(event["first"]):
				tint = Color("#b8d9ef")
		incoming.append({"text": message, "tint": tint, "born": now, "notification": true})
	incoming.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["born"]) < int(b["born"]))
	notice_seen = current
	for entry in incoming:
		_append_notice(entry)

# Currency notices use the same SVG in the canvas and history. Lay out
# short generated notices by word so icon and text respect the overlay width.
func _currency_notice_layout(font: Font, message: String, width: float, point: Vector2 = Vector2.ZERO, tint: Color = Color.WHITE, draw_text: bool = false) -> float:
	var x: float = 0.0
	var y: float = 0.0
	var line_height: float = font.get_height(13)
	var gap: float = font.get_string_size(" ", HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	for word in message.split(" ", false):
		var currency: bool = word == HUD.CREDIT_MARKER
		var w: float = 13.0 if currency else font.get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		if x > 0.0 and x + w > width:
			x = 0.0
			y += line_height
		if draw_text:
			var at: Vector2 = point + Vector2(x, y)
			if currency:
				objectives_overlay.draw_texture_rect(HUD.resource_icon("GC", 13), Rect2(at - Vector2(0.0, font.get_ascent(13)), Vector2(13.0, 13.0)), false, Color(1.0, 1.0, 1.0, tint.a))
			else:
				objectives_overlay.draw_string_outline(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, 4, Color(0.04, 0.08, 0.13, tint.a))
				objectives_overlay.draw_string(font, at, word, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, tint)
		x += w + gap
	return y + line_height

func _draw_notice_text(font: Font, point: Vector2, message: String, width: float, tint: Color) -> float:
	var height: float = font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, width, 13).y
	objectives_overlay.draw_multiline_string_outline(font, point, message, HORIZONTAL_ALIGNMENT_LEFT, width, 13, -1, 4, Color(0.04, 0.08, 0.13, tint.a))
	objectives_overlay.draw_multiline_string(font, point, message, HORIZONTAL_ALIGNMENT_LEFT, width, 13, -1, tint)
	return height

func draw(font: Font) -> void:
	tactical_hit_rects.clear()
	if is_instance_valid(match_chat_panel) and match_chat_panel.visible:
		return
	var bottom: float = _notification_bottom()
	if is_instance_valid(idle_warning) and idle_warning.visible:
		bottom -= idle_warning.size.y + 4.0
	var width: float = _notification_width() - 12.0
	var left: float = _notification_left() + 4.0
	var now: int = Time.get_ticks_msec()
	var visible_count: int = 0
	for index in range(notice_history.size() - 1, -1, -1):
		var entry: Dictionary = notice_history[index]
		var age: int = now - int(entry["born"])
		if age >= NOTICE_LIFETIME_MS:
			continue
		var message: String = entry["text"]
		var currency: bool = bool(entry.get("currency", false))
		var height: float = _currency_notice_layout(font, message, width) if currency else font.get_multiline_string_size(message, HORIZONTAL_ALIGNMENT_LEFT, width, 13).y
		var top: float = bottom - height
		if top < header_height + 8.0:
			break
		var tint: Color = entry["tint"]
		tint.a = clampf(float(NOTICE_LIFETIME_MS - age) / 2000.0, 0.0, 1.0)
		if currency:
			_currency_notice_layout(font, message, width, Vector2(left, top + font.get_ascent(13)), tint, true)
		else:
			_draw_notice_text(font, Vector2(left, top + font.get_ascent(13)), message, width, tint)
		if entry.has("alert"):
			tactical_hit_rects.append({"rect": Rect2(left - 4.0, top, width + 8.0, height), "alert": entry["alert"]})
		bottom = top - 6.0
		visible_count += 1
		if visible_count >= 5:
			break

