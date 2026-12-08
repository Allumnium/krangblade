extends AcceptDialog

const SAVES = preload("res://scripts/local_saves.gd")
const CAMPAIGN = preload("res://scripts/campaign_preview.gd")
const HUD = preload("res://scripts/ui_theme.gd")

signal back_requested

var _session: Node
var _writing: bool
var _hosting: bool
var _host_name: String
var _pending: bool
var _confirming: bool
var _heading: Label
var _name_row: HBoxContainer
var _save_name: LineEdit
var _rows: ItemList
var _message: Label
var _back: Button
var _new_save: Button
var _delete: Button
var _delete_dialog: ConfirmationDialog
var _delete_slot: String
var _filter: OptionButton

func _init() -> void:
	set_meta("menu_confirm_feedback", true)

func _ready() -> void:
	_session = get_node("/root/GameSession")
	_session.connect("save_finished", _save_finished)
	borderless = true
	transient = true
	popup_window = true
	exclusive = true
	dialog_hide_on_ok = false
	wrap_controls = false
	unresizable = true
	var content := VBoxContainer.new()
	content.custom_minimum_size = Vector2(380, 220)
	add_child(content)
	HUD.menu_panel(content)
	_heading = Label.new()
	_heading.add_theme_font_size_override("font_size", 20)
	content.add_child(_heading)
	_filter = OptionButton.new()
	for caption in ["All Games", "Campaign", "Skirmish", "Tutorial"]:
		_filter.add_item(caption)
	_filter.item_selected.connect(func(_index: int) -> void: _update_rows())
	content.add_child(_filter)
	_rows = ItemList.new()
	_rows.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_rows.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_rows.item_selected.connect(_select)
	_rows.item_activated.connect(func(_index: int) -> void: _submit())
	content.add_child(_rows)
	_name_row = HBoxContainer.new()
	content.add_child(_name_row)
	_save_name = LineEdit.new()
	_save_name.placeholder_text = "Save name"
	_save_name.max_length = SAVES.MAX_NAME_LENGTH
	_save_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_name.text_changed.connect(func(_text: String) -> void: _reset_action())
	_save_name.text_submitted.connect(func(_text: String) -> void: _submit())
	_name_row.add_child(_save_name)
	_new_save = Button.new()
	_new_save.text = "Clear selection"
	_new_save.pressed.connect(_start_new_save)
	HUD.action(_new_save)
	_name_row.add_child(_new_save)
	_message = Label.new()
	_message.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_message)
	HUD.action(get_ok_button())
	_back = add_cancel_button("Back")
	HUD.action(_back)
	_delete = add_button("Delete", true)
	_delete.pressed.connect(_confirm_delete)
	_delete_dialog = ConfirmationDialog.new()
	_delete_dialog.borderless = true
	_delete_dialog.transient = true
	_delete_dialog.exclusive = true
	_delete_dialog.ok_button_text = "Delete"
	HUD.warning_dialog(_delete_dialog)
	_delete_dialog.confirmed.connect(_delete_selected)
	add_child(_delete_dialog)
	confirmed.connect(_submit)
	canceled.connect(func() -> void: back_requested.emit())

func open(writing: bool, hosting: bool = false, host_name: String = "") -> void:
	_writing = writing
	_hosting = hosting
	_host_name = host_name
	_heading.text = "Save game" if writing else ("Host saved game" if hosting else "Load game")
	_name_row.visible = writing
	_filter.visible = not writing and not hosting
	_filter.select(0)
	_delete.visible = not writing
	_update_rows()
	popup_centered(Vector2i(640, 370))
	if writing:
		_save_name.grab_focus()

func _update_rows() -> void:
	_rows.clear()
	_save_name.clear()
	var entries := SAVES.manual_matches() if _writing else SAVES.saved_games()
	var multiplayer_saves: bool = _hosting or (_writing and not bool(_session.get("is_solo")))
	for entry in entries:
		var slot: String = entry["slot"]
		var info: Dictionary = entry["info"]
		if not info.has("error") and info.get("multiplayer", false) != multiplayer_saves:
			continue
		if _hosting and info.has("error"):
			continue
		var chapter: int = int(info.get("chapter", 0))
		var is_campaign: bool = CAMPAIGN.valid_chapter(chapter)
		var category: int = 1 if is_campaign else 3 if info.get("tutorial", false) else 2
		if _filter.selected != 0 and (_filter.selected != category or info.has("error")):
			continue
		var title: String = entry.get("title", SAVES.display_title(slot, info))
		var summary: String
		if info.has("error"):
			summary = str(info["error"])
		else:
			var name_text: String = "Multiplayer" if multiplayer_saves else ("Campaign · " + CAMPAIGN.TITLES[chapter - 1] if is_campaign else ("Tutorial" if category == 3 else "Skirmish"))
			var layout: String = str(info.get("layout", ""))
			if category == 2 and not layout.is_empty():
				name_text += " · " + layout
			var elapsed: int = maxi(0, int(info.get("elapsed", 0)))
			summary = "%s  •  %02d:%02d  •  %s" % [name_text, elapsed / 60, elapsed % 60, SAVES.local_saved_at(info)]
		var caption: String = title + " — " + summary
		var row: int = _rows.add_item(caption)
		_rows.set_item_metadata(row, {"slot": slot, "title": title})
		_rows.set_item_tooltip(row, caption)
	_reset_action()

func _start_new_save() -> void:
	_rows.deselect_all()
	_save_name.clear()
	_save_name.grab_focus()
	_reset_action()

func _select(index: int) -> void:
	if _writing:
		_save_name.text = _rows.get_item_metadata(index)["title"]
	_reset_action()

func _reset_action() -> void:
	_confirming = false
	var selected: PackedInt32Array = _rows.get_selected_items()
	ok_button_text = ("Save as New" if selected.is_empty() else "Overwrite") if _writing else ("Host" if _hosting else "Load")
	_new_save.visible = _writing and not selected.is_empty()
	_delete.disabled = _pending or selected.is_empty() or not SAVES.valid_manual_slot(_rows.get_item_metadata(selected[0])["slot"])
	get_ok_button().disabled = _pending or (not SAVES.valid_display_name(_save_name.text) if _writing else selected.is_empty())
	_message.text = ("No multiplayer saves." if _hosting else "No saved games.") if not _writing and _rows.item_count == 0 else ""

func _confirm_delete() -> void:
	var selected: PackedInt32Array = _rows.get_selected_items()
	if _writing or _pending or selected.is_empty():
		return
	var entry: Dictionary = _rows.get_item_metadata(selected[0])
	if not SAVES.valid_manual_slot(entry["slot"]):
		return
	_delete_slot = entry["slot"]
	_delete_dialog.dialog_text = "Delete \"%s\"?" % entry["title"]
	_delete_dialog.popup_centered()

func _delete_selected() -> void:
	if not SAVES.delete_manual_match(_delete_slot):
		_message.text = "Could not delete save."
		return
	_update_rows()

func _submit() -> void:
	if get_ok_button().disabled:
		return
	var selected: PackedInt32Array = _rows.get_selected_items()
	var slot: String = "" if selected.is_empty() else _rows.get_item_metadata(selected[0])["slot"]
	var needs_confirm: bool = not slot.is_empty() if _writing else _session.get("phase") == "match"
	if needs_confirm and not _confirming:
		_confirming = true
		_message.text = "Replace this save?" if _writing else "Unsaved progress will be lost."
		ok_button_text = "Confirm overwrite" if _writing else "Load anyway"
		return
	if _writing:
		if slot.is_empty():
			slot = SAVES.new_manual_slot()
			if slot.is_empty():
				_message.text = "Could not create a save ID."
				return
		_set_pending(true)
		get_ok_button().disabled = true
		_message.text = "Saving…"
		_session.call("request_save_game", slot, _save_name.text)
	else:
		var error: String = _session.call("host_saved_game", slot, _host_name) if _hosting else _session.call("load_game", slot)
		if error.is_empty():
			hide()
		else:
			_message.text = error

func _save_finished(message: String, success: bool) -> void:
	if not _pending:
		return
	_set_pending(false)
	if success:
		_update_rows()
	else:
		_reset_action()
	_message.text = message

func _set_pending(value: bool) -> void:
	_pending = value
	_back.disabled = value
	_new_save.disabled = value
	dialog_close_on_escape = not value
	_rows.mouse_filter = Control.MOUSE_FILTER_IGNORE if value else Control.MOUSE_FILTER_STOP
	_rows.focus_mode = Control.FOCUS_NONE if value else Control.FOCUS_ALL
	_save_name.editable = not value
