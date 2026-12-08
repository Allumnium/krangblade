extends RefCounted
## Local persistence under one future Cloud root. Display names are never paths.

const ROOT := "user://saves"
const CHECKPOINT := "checkpoint"
const LEGACY_SLOTS: Array[String] = ["slot-1", "slot-2", "slot-3"]
const MANUAL_PREFIX := "manual-"
const MAX_NAME_LENGTH := 64
const MAGIC := 0x534f4c53
const FORMAT := 1
const MAX_HEADER := 4096
const MAX_BYTES := 64 * 1024 * 1024

static var directory: String = ROOT

static func _path(slot: String) -> String:
	return directory.path_join(slot + ".solsave")

static func valid_slot(slot: String) -> bool:
	return slot == CHECKPOINT or valid_manual_slot(slot)

static func valid_manual_slot(slot: String) -> bool:
	if slot in LEGACY_SLOTS:
		return true
	if not slot.begins_with(MANUAL_PREFIX) or slot.length() != MANUAL_PREFIX.length() + 32:
		return false
	for i in range(MANUAL_PREFIX.length(), slot.length()):
		if not slot[i] in "0123456789abcdef":
			return false
	return true

static func new_manual_slot() -> String:
	var bytes := Crypto.new().generate_random_bytes(16)
	if bytes.size() != 16:
		return ""
	var slot: String = MANUAL_PREFIX + bytes.hex_encode()
	return "" if FileAccess.file_exists(_path(slot)) else slot

static func valid_display_name(display_name: String) -> bool:
	return not display_name.strip_edges().is_empty() and display_name.length() <= MAX_NAME_LENGTH \
		and not display_name.contains("\n") and not display_name.contains("\r") and not display_name.contains("\t")

static func manual_matches() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(directory):
		return entries
	for filename in DirAccess.get_files_at(directory):
		if filename.get_extension() != "solsave":
			continue
		var slot: String = filename.get_basename()
		if not valid_manual_slot(slot):
			continue
		var info: Dictionary = match_info(slot)
		if not info.is_empty():
			entries.append({"slot": slot, "info": info})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var a_time: int = int(a["info"].get("saved_at_ms", int(a["info"].get("saved_at", 0)) * 1000))
		var b_time: int = int(b["info"].get("saved_at_ms", int(b["info"].get("saved_at", 0)) * 1000))
		return a_time > b_time if a_time != b_time else a["slot"] < b["slot"])
	return entries

static func display_title(slot: String, info: Dictionary) -> String:
	if slot == CHECKPOINT:
		return "Campaign checkpoint"
	if info.has("name"):
		return info["name"]
	return "Slot %s" % slot.get_slice("-", 1) if slot in LEGACY_SLOTS else "Unnamed save"

static func _error(message: String) -> Dictionary:
	return {"error": message}

static func _digest(bytes: PackedByteArray) -> PackedByteArray:
	var hash := HashingContext.new()
	if hash.start(HashingContext.HASH_SHA256) != OK or hash.update(bytes) != OK:
		return PackedByteArray()
	return hash.finish()

static func _write(path: String, header: Dictionary, data: Dictionary) -> bool:
	if DirAccess.make_dir_recursive_absolute(directory) != OK:
		return false
	var bytes := var_to_bytes(data)
	var metadata := var_to_bytes(header)
	if bytes.is_empty() or bytes.size() > MAX_BYTES or metadata.size() > MAX_HEADER:
		return false
	var digest := _digest(bytes)
	if digest.size() != 32:
		return false
	var temporary: String = "%s.%d.tmp" % [path, OS.get_process_id()]
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	var written: bool = (file.store_32(MAGIC) and file.store_32(FORMAT) and file.store_32(metadata.size())
		and file.store_buffer(metadata) and file.store_buffer(digest) and file.store_buffer(bytes))
	file.flush()
	written = written and file.get_error() == OK
	file.close()
	if written and DirAccess.rename_absolute(temporary, path) == OK:
		return true
	DirAccess.remove_absolute(temporary)
	return false

static func _read(path: String, header_only: bool) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return _error("Could not open save.")
	var length: int = file.get_length()
	if length < 48 or length > MAX_BYTES + MAX_HEADER + 44 or file.get_32() != MAGIC:
		return _error("Save is damaged.")
	if file.get_32() != FORMAT:
		return _error("Save version is not supported.")
	var header_size: int = file.get_32()
	if header_size < 4 or header_size > MAX_HEADER or length < header_size + 48:
		return _error("Save is damaged.")
	var header: Variant = bytes_to_var(file.get_buffer(header_size))
	if not header is Dictionary:
		return _error("Save is damaged.")
	if header_only:
		return header
	var digest: PackedByteArray = file.get_buffer(32)
	var bytes: PackedByteArray = file.get_buffer(length - file.get_position())
	if digest != _digest(bytes):
		return _error("Save is damaged.")
	var data: Variant = bytes_to_var(bytes)
	return data if data is Dictionary else _error("Save is damaged.")

static func save_match(slot: String, data: Dictionary, display_name: String = "") -> bool:
	if not valid_slot(slot) or (not display_name.is_empty() and not valid_display_name(display_name)):
		return false
	var state: Dictionary = data["state"]
	var now: float = Time.get_unix_time_from_system()
	var header := {"chapter": data["chapter"], "tutorial": data["tutorial"], "elapsed": state["elapsed"],
		"saved_at": int(now), "saved_at_ms": int(now * 1000.0), "layout": data.get("layout", "")}
	if not display_name.is_empty():
		header["name"] = display_name.strip_edges()
	return _write(_path(slot), header, data)

static func match_info(slot: String) -> Dictionary:
	if not valid_slot(slot):
		return {}
	var info := _read(_path(slot), true)
	if not info.is_empty() and not info.has("error"):
		if not info.get("chapter") is int or not info.get("tutorial") is bool or not info.get("elapsed") is float or not is_finite(info["elapsed"]) or not info.get("saved_at") is int:
			return _error("Save is damaged.")
		if info.has("name") and (not info["name"] is String or not valid_display_name(info["name"])):
			return _error("Save is damaged.")
		if info.has("saved_at_ms") and not info["saved_at_ms"] is int:
			return _error("Save is damaged.")
	return info

static func load_match(slot: String) -> Dictionary:
	return _read(_path(slot), false) if valid_slot(slot) else _error("Invalid save slot.")

static func delete_manual_match(slot: String) -> bool:
	return valid_manual_slot(slot) and DirAccess.remove_absolute(_path(slot)) == OK

static func campaign_progress() -> Dictionary:
	var result := _read(_path("campaign"), false)
	return {"chapter": 1} if result.is_empty() else result

static func advance_campaign_progress(completed_chapter: int, fleet: Array) -> bool:
	if campaign_progress().get("chapter") != completed_chapter:
		return false
	return _write(_path("campaign"), {"kind": "campaign"}, {"chapter": completed_chapter + 1, "fleet": fleet})
