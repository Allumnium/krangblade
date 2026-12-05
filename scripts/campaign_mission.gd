extends RefCounted
## Deterministic, scene-free campaign objective runner. EconomyRules owns facts
## and final match outcome; GameSession owns scenario launch; UI reads snapshots.
## No static mutable mission state, RPC, scene access or wall-clock timers.

static func definition(chapter: int) -> Dictionary:
	if chapter < 1 or chapter > 8:
		return {}
	var objectives: Array = []
	if chapter == 1:
		objectives = [
			{"id": "build_scout", "text": "Construct a Scout", "metric": "scouts", "target": 1.0, "actions": [{"kind": "message", "speaker": "Sable", "text": "Scout ready. Survey a gateway."}]},
			{"id": "survey_gate", "text": "Survey a gateway", "metric": "gates", "target": 1.0, "requires": ["build_scout"], "actions": [{"kind": "flag", "id": "route_surveyed"}, {"kind": "message", "speaker": "Sable", "text": "We have a possible route. Let's investigate."}]}
		]
	else:
		objectives = [{"id": "preview", "text": "Preview transition (temporary)", "metric": "elapsed", "target": 5.0}]
	return {"chapter": chapter, "seed": 8100 + chapter, "layout": "Hub", "opponents": [2], "settings": {"size": "Compact", "ai_difficulty": "Easy", "research_mode": "Individual"}, "objectives": objectives, "fail_on_no_base": chapter == 1}

static func begin(spec: Dictionary) -> Dictionary:
	if spec.is_empty():
		return {}
	var rows: Array = []
	for entry in spec.get("objectives", []):
		var row: Dictionary = entry.duplicate(true)
		row["status"] = "active" if row.get("requires", []).is_empty() else "locked"
		row["progress"] = 0.0
		rows.append(row)
	return {"chapter": int(spec["chapter"]), "objectives": rows, "status": "running", "flags": {}, "messages": [], "fail_on_no_base": bool(spec.get("fail_on_no_base", false))}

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
				mission["messages"].append({"id": str(row["id"]) + ":" + str(mission["messages"].size()), "speaker": str(action["speaker"]), "text": str(action["text"])})

## Facts are sampled after each simulation step. Success latches, actions
## fire exactly once, and optional objectives never block mission completion.
## Authored objective order is deterministic; prerequisites may unlock later
## rows during the same substep. Missing metrics cannot complete an objective.
static func advance(mission: Dictionary, facts: Dictionary) -> bool:
	if mission.get("status", "") != "running":
		return false
	if bool(mission.get("fail_on_no_base", false)) and facts.has("viable") and not bool(facts["viable"]):
		mission["status"] = "failed"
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
	var primary_count: int = 0
	for row in rows:
		if bool(row.get("optional", false)):
			continue
		primary_count += 1
		if row["status"] != "complete":
			return changed
	if primary_count > 0:
		mission["status"] = "complete"
		return true
	return changed
