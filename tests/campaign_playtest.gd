extends SceneTree

const SAVES = preload("res://scripts/local_saves.gd")
const ECON = preload("res://scripts/economy_rules.gd")

class Attempt:
	var chapter: int
	var active_ms: int = 0
	var splits: Dictionary = {}
	var accelerated: bool = false
	var _sample_ms: int
	var _counting: bool = false

	func _init(chapter_number: int, now_ms: int) -> void:
		chapter = chapter_number
		_sample_ms = now_ms

	func sample(now_ms: int, speed: int, focused: bool, objectives: Array) -> void:
		if _counting:
			active_ms += now_ms - _sample_ms
		_sample_ms = now_ms
		_counting = focused and speed == 1
		accelerated = accelerated or speed > 1
		for objective: Dictionary in objectives:
			if objective["status"] == "complete" and not splits.has(objective["id"]):
				splits[objective["id"]] = active_ms

	func report(outcome: String) -> Dictionary:
		var eligible: bool = outcome == "campaign_complete" and not accelerated
		return {"chapter": chapter, "outcome": outcome, "active_ms": active_ms, "objectives_ms": splits,
			"speed_changed": accelerated, "eligible": eligible,
			"within_target": eligible and active_ms >= 600_000 and active_ms <= 1_200_000}

var _session: Node
var _attempt: Attempt
var _seen_chapters: Dictionary = {}

func _initialize() -> void:
	_open.call_deferred()

func _open() -> void:
	SAVES.directory = "user://playtest-%d-%d" % [int(Time.get_unix_time_from_system()), OS.get_process_id()]
	print("Campaign playtest profile: ", ProjectSettings.globalize_path(SAVES.directory))
	_session = root.get_node("GameSession")
	_session.phase_changed.connect(_on_phase_changed)
	_session.economy_changed.connect(_sample)
	_session.solo_menu_pause_changed.connect(_sample)
	root.focus_entered.connect(_sample)
	root.focus_exited.connect(_sample)
	scene_changed.connect(_on_scene_changed)
	var result := change_scene_to_file("res://scenes/main.tscn")
	if result != OK:
		push_error("Campaign playtest could not open the main menu: %s." % error_string(result))
		quit(1)

func _on_scene_changed() -> void:
	var chapter: int = _session.campaign_preview_chapter
	if _session.phase != "match" or chapter < 1 or chapter > ECON.CAMPAIGN_MISSION.PLAYABLE_CHAPTERS:
		return
	if _session.restored_game or _seen_chapters.has(chapter):
		print("Campaign playtest: Chapter %d is a resumed or repeated attempt; not timed." % chapter)
		return
	_seen_chapters[chapter] = true
	_attempt = Attempt.new(chapter, Time.get_ticks_msec())
	_sample()

func _on_phase_changed() -> void:
	if _session.phase != "match":
		_attempt = null

func _sample() -> void:
	if _attempt == null or _session.phase != "match":
		return
	var state: Dictionary = _session.economy
	var outcome: String = state["match_result"].get("reason", "")
	_attempt.sample(Time.get_ticks_msec(), 0 if _session.solo_menu_paused() else int(state["time_speed"]), root.has_focus(), state["campaign_mission"]["objectives"])
	if not outcome.is_empty():
		var summary: Dictionary = _attempt.report(outcome)
		summary["version"] = ProjectSettings.get_setting("application/config/version")
		print("CAMPAIGN_PLAYTEST ", JSON.stringify(summary))
		_attempt = null
