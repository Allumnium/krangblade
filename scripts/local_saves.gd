extends RefCounted
## Local persistence under one future Cloud root. Display names are never paths.

const ROOT := "user://saves"
const CHECKPOINT := "checkpoint"
const LEGACY_SLOTS: Array[String] = ["slot-1", "slot-2", "slot-3"]
const MANUAL_PREFIX := "manual-"
const RUN_PREFIX := "run-"
const LEGACY_RUN := "legacy"
const MAX_NAME_LENGTH := 64
const MAGIC := 0x534f4c53
const FORMAT := 1
const MAX_HEADER := 4096
const MAX_BYTES := 64 * 1024 * 1024

static var directory: String = ROOT

static func _path(slot: String) -> String:
	return directory.path_join(slot + ".solsave")

static func valid_slot(slot: String) -> bool:
	return slot == CHECKPOINT or valid_manual_slot(slot) or (slot.begins_with("checkpoint-") and _valid_id(slot.trim_prefix("checkpoint-"), RUN_PREFIX))

static func valid_manual_slot(slot: String) -> bool:
	if slot in LEGACY_SLOTS:
		return true
	return _valid_id(slot, MANUAL_PREFIX)

static func _valid_id(value: String, prefix: String) -> bool:
	if not value.begins_with(prefix) or value.length() != prefix.length() + 32:
		return false
	for i in range(prefix.length(), value.length()):
		if not value[i] in "0123456789abcdef":
			return false
	return true

static func valid_run_id(run_id: String) -> bool:
	return run_id == LEGACY_RUN or _valid_id(run_id, RUN_PREFIX)

static func checkpoint_slot(run_id: String) -> String:
	return CHECKPOINT if run_id == LEGACY_RUN else "checkpoint-" + run_id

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
	entries.sort_custom(_newest_first)
	return entries

static func _newest_first(a: Dictionary, b: Dictionary) -> bool:
	var a_time: int = int(a["info"].get("saved_at_ms", int(a["info"].get("saved_at", 0)) * 1000))
	var b_time: int = int(b["info"].get("saved_at_ms", int(b["info"].get("saved_at", 0)) * 1000))
	return a_time > b_time if a_time != b_time else a["slot"] < b["slot"]

static func display_title(slot: String, info: Dictionary) -> String:
	if slot == CHECKPOINT or slot.begins_with("checkpoint-"):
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
	if data.get("multiplayer", false):
		header["multiplayer"] = true
	if int(data["chapter"]) > 0:
		header["run_id"] = data.get("run_id", LEGACY_RUN)
		var fleet: Dictionary = {}
		for ship: Dictionary in state.get("ships", []):
			if ship.get("owner") == 1 and ship.get("hp", 0) > 0:
				var kind: String = ship["kind"]
				fleet[kind] = int(fleet.get(kind, 0)) + 1
		header["fleet"] = fleet
		for objective: Dictionary in state.get("campaign_mission", {}).get("objectives", []):
			if objective.get("status") == "active":
				header["objective"] = objective["text"]
				break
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
		if info.has("multiplayer") and not info["multiplayer"] is bool:
			return _error("Save is damaged.")
		if (info.has("objective") and not info["objective"] is String) or (info.has("fleet") and not info["fleet"] is Dictionary):
			return _error("Save is damaged.")
	return info

static func load_match(slot: String) -> Dictionary:
	return _read(_path(slot), false) if valid_slot(slot) else _error("Invalid save slot.")

static func delete_manual_match(slot: String) -> bool:
	return valid_manual_slot(slot) and DirAccess.remove_absolute(_path(slot)) == OK

static func campaign_progress(run_id: String = LEGACY_RUN) -> Dictionary:
	if not valid_run_id(run_id):
		return _error("Invalid campaign ID.")
	var result := _read(_path("campaign" if run_id == LEGACY_RUN else run_id), false)
	if result.get("deleted", false) or (result.is_empty() and run_id != LEGACY_RUN):
		return _error("Campaign not found.")
	if run_id == LEGACY_RUN and result.is_empty():
		var info := match_info(CHECKPOINT)
		return {"chapter": int(info.get("chapter", 1)), "name": "Original campaign"}
	return result

static func advance_campaign_progress(completed_chapter: int, fleet: Array, run_id: String = LEGACY_RUN) -> bool:
	var progress := campaign_progress(run_id)
	if progress.get("chapter") != completed_chapter:
		return false
	progress["chapter"] = completed_chapter + 1
	progress["fleet"] = fleet
	return _write(_path("campaign" if run_id == LEGACY_RUN else run_id), {"kind": "campaign"}, progress)

static func create_campaign_run(display_name: String) -> String:
	if not valid_display_name(display_name):
		return ""
	var bytes := Crypto.new().generate_random_bytes(16)
	if bytes.size() != 16:
		return ""
	var run_id: String = RUN_PREFIX + bytes.hex_encode()
	if FileAccess.file_exists(_path(run_id)) or not _write(_path(run_id), {"kind": "campaign"}, {"chapter": 1, "name": display_name.strip_edges()}):
		return ""
	return run_id

static func campaign_runs() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if not DirAccess.dir_exists_absolute(directory):
		return entries
	for filename in DirAccess.get_files_at(directory):
		var run_id: String = filename.get_basename()
		if filename.get_extension() != "solsave" or not _valid_id(run_id, RUN_PREFIX):
			continue
		var progress := campaign_progress(run_id)
		if progress.get("error") == "Campaign not found.":
			continue
		entries.append({"id": run_id, "name": progress.get("name", "Unreadable campaign")})
	var legacy := campaign_progress()
	if (FileAccess.file_exists(_path("campaign")) and legacy.get("error") != "Campaign not found.") or (not legacy.has("error") and FileAccess.file_exists(_path(CHECKPOINT))):
		entries.append({"id": LEGACY_RUN, "name": "Original campaign"})
	entries.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return str(a["name"]).naturalnocasecmp_to(str(b["name"])) < 0)
	return entries

static func delete_campaign_run(run_id: String) -> bool:
	if not valid_run_id(run_id) or campaign_progress(run_id).get("error") == "Campaign not found.":
		return false
	var checkpoint: String = _path(checkpoint_slot(run_id))
	if FileAccess.file_exists(checkpoint) and DirAccess.remove_absolute(checkpoint) != OK:
		return false
	if run_id == LEGACY_RUN:
		return _write(_path("campaign"), {"kind": "campaign"}, {"deleted": true})
	return DirAccess.remove_absolute(_path(run_id)) == OK

static func saved_games() -> Array[Dictionary]:
	var entries := manual_matches()
	for run in campaign_runs():
		var slot := checkpoint_slot(run["id"])
		var info := match_info(slot)
		if not info.is_empty():
			entries.append({"slot": slot, "info": info, "title": run["name"] + " · Checkpoint"})
	entries.sort_custom(_newest_first)
	return entries

static func local_saved_at(info: Dictionary) -> String:
	var offset: int = int(Time.get_time_zone_from_system()["bias"]) * 60
	return Time.get_datetime_string_from_unix_time(int(info["saved_at"]) + offset, true).substr(0, 16)
