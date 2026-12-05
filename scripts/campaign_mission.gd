extends RefCounted
## Deterministic scenario rules. EconomyRules owns observations; GameSession
## owns solo launch; local UI consumes immutable ordered message snapshots.
const DIALOGUE = preload("res://scripts/campaign_dialogue.gd")

static func _radio(key: String) -> Dictionary:
	return DIALOGUE.live_action(1, key)

static func definition(chapter: int) -> Dictionary:
	if chapter < 1 or chapter > 8:
		return {}
	if chapter == 1:
		return {"chapter": 1, "seed": 8101, "layout": "Hub", "opponents": [],
			"settings": {"size": "Compact", "ai_difficulty": "Easy", "research_mode": "Individual"},
			"fail_on_no_base": true, "expedition_radio": true,
			"start_actions": [_radio("arrival"), _radio("arrival_reply")],
			"failure_actions": [_radio("failure")], "success_actions": [_radio("success")],
			"objectives": [
				{"id": "industry_ready", "text": "Build Industry at Meridian", "metric": "industry", "target": 1.0, "actions": [_radio("industry")]},
				{"id": "yard_ready", "text": "Expand shipyard capacity", "metric": "yard_capacity", "target": 2.0, "requires": ["industry_ready"], "actions": [_radio("yard")]},
				{"id": "build_scout", "text": "Construct a Scout", "metric": "scouts", "target": 1.0, "requires": ["yard_ready"], "actions": [_radio("scout"), _radio("scout_reply")]},
				{"id": "survey_systems", "text": "Survey neighboring systems", "metric": "surveyed_systems", "target": 2.0, "requires": ["build_scout"]},
				{"id": "survey_gate", "text": "Discover the alternate gateway", "metric": "alternate_gate", "target": 1.0, "requires": ["survey_systems"], "actions": [_radio("gate")]},
				{"id": "confirm_route", "text": "Send a Scout through the gateway", "metric": "scout_arrived", "target": 1.0, "requires": ["survey_gate"], "actions": [{"kind": "flag", "id": "route_surveyed"}, _radio("route_confirm"), _radio("route_reply")]}
			]}
	return {"chapter": chapter, "seed": 8100 + chapter, "layout": "Hub", "opponents": [2],
		"settings": {"size": "Compact", "ai_difficulty": "Easy", "research_mode": "Individual"},
		"objectives": [{"id": "preview", "text": "Preview transition (temporary)", "metric": "elapsed", "target": 5.0}]}

static func begin(spec: Dictionary) -> Dictionary:
	if spec.is_empty():
		return {}
	var rows: Array = []
	for entry in spec.get("objectives", []):
		var row: Dictionary = entry.duplicate(true)
		row["status"] = "active" if row.get("requires", []).is_empty() else "locked"
		row["progress"] = 0.0
		rows.append(row)
	var mission: Dictionary = {"chapter": int(spec["chapter"]), "objectives": rows, "status": "running",
		"flags": {}, "messages": [], "fail_on_no_base": bool(spec.get("fail_on_no_base", false)),
		"success_actions": spec.get("success_actions", []).duplicate(true),
		"failure_actions": spec.get("failure_actions", []).duplicate(true),
		"expedition_radio": bool(spec.get("expedition_radio", false)), "radio_state": {}}
	_actions(mission, {"id": "arrival", "actions": spec.get("start_actions", [])})
	return mission

static func _requirements_met(row: Dictionary, rows: Array) -> bool:
	for requirement in row.get("requires", []):
		var met: bool = false
		for predecessor in rows:
			if predecessor["id"] == requirement and predecessor["status"] == "complete":
				met = true
				break
		if not met:
			return false
	return true

static func _actions(mission: Dictionary, row: Dictionary) -> void:
	for action in row.get("actions", []):
		match str(action.get("kind", "")):
			"flag":
				mission["flags"][str(action["id"])] = true
			"message":
				mission["messages"].append({"id": str(row["id"]) + ":" + str(mission["messages"].size()),
					"speaker": str(action["speaker"]), "text": str(action["text"]),
					"line_id": str(action.get("line_id", "")), "audio": str(action.get("audio", ""))})

# One-shot contextual assistance, not a mission deadline. Replacements can
# always be built; loss of a Scout never itself fails the expedition.
static func _expedition_radio(mission: Dictionary, facts: Dictionary) -> bool:
	if not bool(mission.get("expedition_radio", false)) or not facts.has("scouts"):
		return false
	var radio: Dictionary = mission["radio_state"]
	var scouts: int = int(facts["scouts"])
	var changed: bool = false
	if scouts > 0:
		radio["had_scout"] = true
	elif bool(radio.get("had_scout", false)) and not bool(radio.get("loss_sent", false)):
		radio["loss_sent"] = true
		_actions(mission, {"id": "loss", "actions": [_radio("loss")]})
		changed = true
	for row in mission["objectives"]:
		if row["id"] != "build_scout" or row["status"] != "active":
			continue
		var now: float = float(facts.get("elapsed", 0.0))
		if not radio.has("scout_ready_at"):
			radio["scout_ready_at"] = now
		if scouts == 0 and not bool(radio.get("hint_sent", false)) and now - float(radio["scout_ready_at"]) >= 60.0:
			radio["hint_sent"] = true
			_actions(mission, {"id": "stall", "actions": [_radio("stall")]})
			changed = true
	return changed

static func advance(mission: Dictionary, facts: Dictionary) -> bool:
	if mission.get("status", "") != "running":
		return false
	if bool(mission.get("fail_on_no_base", false)) and facts.has("viable") and not bool(facts["viable"]):
		mission["status"] = "failed"
		_actions(mission, {"id": "failure", "actions": mission.get("failure_actions", [])})
		return true
	var changed: bool = false
	var rows: Array = mission["objectives"]
	for row in rows:
		if row["status"] == "locked" and _requirements_met(row, rows):
			row["status"] = "active"
			changed = true
		if row["status"] != "active":
			continue
		var metric: String = str(row["metric"])
		if not facts.has(metric):
			continue
		var target: float = float(row["target"])
		row["progress"] = clampf(float(facts[metric]), 0.0, target)
		if float(row["progress"]) >= target:
			row["status"] = "complete"
			_actions(mission, row)
			changed = true
	changed = _expedition_radio(mission, facts) or changed
	var primary_count: int = 0
	for row in rows:
		if bool(row.get("optional", false)):
			continue
		primary_count += 1
		if row["status"] != "complete":
			return changed
	if primary_count > 0:
		mission["status"] = "complete"
		_actions(mission, {"id": "success", "actions": mission.get("success_actions", [])})
		return true
	return changed
