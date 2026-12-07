extends RefCounted
## Local persistence only. Save slots are fixed names under one future Cloud root.

const ROOT := "user://saves"
const CHECKPOINT := "checkpoint"
const MANUAL_SLOTS: Array[String] = ["slot-1", "slot-2", "slot-3"]
const MAGIC := 0x534f4c53
const FORMAT := 1
const MAX_HEADER := 4096
const MAX_BYTES := 64 * 1024 * 1024

static var directory: String = ROOT

static func _path(slot: String) -> String:
	return directory.path_join(slot + ".solsave")

static func valid_slot(slot: String) -> bool:
	return slot == CHECKPOINT or slot in MANUAL_SLOTS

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

static func save_match(slot: String, data: Dictionary) -> bool:
	if not valid_slot(slot):
		return false
	var state: Dictionary = data["state"]
	return _write(_path(slot), {"chapter": data["chapter"], "tutorial": data["tutorial"], "elapsed": state["elapsed"],
		"saved_at": int(Time.get_unix_time_from_system())}, data)

static func match_info(slot: String) -> Dictionary:
	if not valid_slot(slot):
		return {}
	var info := _read(_path(slot), true)
	if not info.is_empty() and not info.has("error"):
		if not info.get("chapter") is int or not info.get("tutorial") is bool or not info.get("elapsed") is float or not is_finite(info["elapsed"]) or not info.get("saved_at") is int:
			return _error("Save is damaged.")
	return info

static func load_match(slot: String) -> Dictionary:
	return _read(_path(slot), false) if valid_slot(slot) else _error("Invalid save slot.")

static func campaign_progress() -> Dictionary:
	var result := _read(_path("campaign"), false)
	return {"chapter": 1} if result.is_empty() else result

static func save_campaign_progress(chapter: int) -> bool:
	return _write(_path("campaign"), {"kind": "campaign"}, {"chapter": chapter})
