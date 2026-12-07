extends AcceptDialog

const SAVES = preload("res://scripts/local_saves.gd")
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const HUD = preload("res://scripts/ui_theme.gd")

var _session: Node
var _writing: bool
var _pending: bool
var _confirming: int = -1
var _heading: Label
var _rows: ItemList
var _message: Label

func _ready() -> void:
	_session = get_node("/root/GameSession")
	_session.connect("save_finished", _save_finished)
	borderless = true
	transient = true
	popup_window = true
	exclusive = true
	dialog_hide_on_ok = false
	wrap_controls = false
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(450, 210)
	add_child(content)
	_heading = Label.new()
	_heading.add_theme_font_size_override("font_size", 20)
	content.add_child(_heading)
	_rows = ItemList.new()
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.item_selected.connect(_select)
	content.add_child(_rows)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_message)
	HUD.action(get_ok_button())
	HUD.action(add_cancel_button("Back"))
	confirmed.connect(_submit)

func open(writing: bool) -> void:
	_writing = writing
	_heading.text = "Save game" if writing else "Load game"
	_update_rows()
	popup_centered(Vector2i(530, 290))

func _update_rows() -> void:
	_rows.clear()
	_confirming = -1
	_message.text = ""
	var slots := SAVES.MANUAL_SLOTS.duplicate()
	if not _writing:
		slots.append(SAVES.CHECKPOINT)
	for slot in slots:
		var info: Dictionary = SAVES.match_info(slot)
		if not _writing and info.is_empty():
			continue
		var title: String = "Campaign checkpoint" if slot == SAVES.CHECKPOINT else "Slot %s" % slot.get_slice("-", 1)
		var summary := "Empty"
		if info.has("error"):
			summary = str(info["error"])
		elif not info.is_empty():
			var chapter: int = int(info.get("chapter", 0))
			var name_text: String = CAMPAIGN.TITLES[chapter - 1] if CAMPAIGN.valid_chapter(chapter) else ("Tutorial" if info.get("tutorial", false) else "Solo")
			var elapsed: int = maxi(0, int(info.get("elapsed", 0)))
			var saved_at: String = Time.get_datetime_string_from_unix_time(int(info.get("saved_at", 0)), true)
			summary = "%s  •  %02d:%02d  •  %s UTC" % [name_text, elapsed / 60, elapsed % 60, saved_at.substr(0, 16)]
		var row: int = _rows.add_item(title + " — " + summary)
		_rows.set_item_metadata(row, {"slot": slot, "occupied": not info.is_empty()})
	ok_button_text = "Save" if _writing else "Load"
	get_ok_button().disabled = true
	if _rows.item_count == 0:
		_message.text = "No saved games."

func _select(_index: int) -> void:
	_confirming = -1
	_message.text = ""
	ok_button_text = "Save" if _writing else "Load"
	get_ok_button().disabled = _pending

func _submit() -> void:
	var selected: PackedInt32Array = _rows.get_selected_items()
	if selected.is_empty() or _pending:
		return
	var index: int = selected[0]
	var row: Dictionary = _rows.get_item_metadata(index)
	var needs_confirm: bool = bool(row["occupied"]) if _writing else _session.get("phase") == "match"
	if needs_confirm and _confirming != index:
		_confirming = index
		_message.text = "Replace this save?" if _writing else "Unsaved progress will be lost."
		ok_button_text = "Overwrite" if _writing else "Load anyway"
		return
	if _writing:
		_pending = true
		get_ok_button().disabled = true
		_message.text = "Saving…"
		_session.call("request_save_game", row["slot"])
	else:
		var error: String = _session.call("load_game", row["slot"])
		if error.is_empty():
			hide()
		else:
			_message.text = error

func _save_finished(message: String, success: bool) -> void:
	if not _pending:
		return
	_pending = false
	if success:
		_update_rows()
	else:
		get_ok_button().disabled = false
	_message.text = message
