extends RefCounted

## Deterministic scenario rules. EconomyRules owns observations; GameSession
## owns solo launch; local UI consumes immutable ordered message snapshots.
const DIALOGUE = preload("res://scripts/campaign_dialogue.gd")
const PLAYABLE_CHAPTERS: int = 2
const INVESTIGATION_RADIUS: float = 650.0
const RESCUE_CONTACT_RADIUS: float = 500.0
const RESCUE_SAFE_RADIUS: float = 650.0
const SCAVENGER_START_DISTANCE: float = 1200.0
const SCAVENGER_LEASH: float = 2400.0
const SCAVENGER_PACE: float = 0.78
const ESCAPE_PURSUIT_PACE: float = 1.18
const ESCAPE_PURSUIT_LEASH: float = 3600.0
const BOOST_DURATION: float = 10.0
const BOOST_RANGE: float = RESCUE_CONTACT_RADIUS + 50.0
const BOOST_SPEED_FACTOR: float = 1.65
const FIGHTER_BOOST_COOLDOWN: float = 20.0
const MISSILE_CAPACITY: int = 3
const MISSILE_COOLDOWN: float = 20.0
const GATE_SURVEY_RADIUS: float = 2200.0
const NARROWS_HAIL_RADIUS: float = 650.0
const NARROWS_RECOVERY_TONS: float = 4.0
const NARROWS_NADI: int = 2
const NARROWS_IMPERIAL: int = 3

# Distinct campaign unit identities deliberately reuse proven hull behavior.
# Never add these IDs to the standard shipyard recipe roster.
const NAMED_UNITS = {
	"scout_marcus": {"hull": "scout", "name": "Scout - Marcus", "voice": "marcus", "disbandable": false, "hp_multiplier": 1.0, "abilities": ["engine_boost"]},
	"fighter_marcus": {"hull": "fighter", "name": "Fighter - Marcus", "voice": "marcus", "disbandable": false, "hp_multiplier": 1.5, "abilities": ["engine_boost", "relic_missile"]},
	"rescue_transport": {"hull": "ship", "name": "Damaged Transport", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"gate_evacuees": {"hull": "ship", "name": "Evacuation Transport", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"gate_escort": {"hull": "fighter", "name": "Meridian Escort", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"gate_raider": {"hull": "fighter", "name": "Gate Raider", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"rescue_scavenger": {"hull": "fighter", "name": "Scavenger", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"gate_sentry": {"hull": "fighter", "name": "Sentry", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"narrows_raider": {"hull": "fighter", "name": "Wreck Raider", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"narrows_flanker": {"hull": "fighter", "name": "Wreck Flanker", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"narrows_courier": {"hull": "ship", "name": "Nadi's Courier", "voice": "", "disbandable": false, "hp_multiplier": 0.7, "abilities": []},
	"narrows_pursuer": {"hull": "fighter", "name": "Courier Raider", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"narrows_freighter": {"hull": "ship", "name": "Nadi's Recovery Freighter", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"narrows_escort": {"hull": "fighter", "name": "Nadi's Escort", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []},
	"narrows_patrol": {"hull": "fighter", "name": "Imperial Interceptor", "voice": "", "disbandable": false, "hp_multiplier": 1.0, "abilities": []}
}

static func named_unit(id: String) -> Dictionary:
	return NAMED_UNITS.get(id, {}).duplicate(true)

# The distress beacon lies along the previous convoy leg, away from the star.
static func rescue_point(map_data: Dictionary) -> Vector2:
	var route: Dictionary = map_data["campaign_route"]
	if route.has("transport"):
		return route["transport"]
	var sites: Array = route["survey_systems"]
	var end: Vector2 = map_data["points"][int(sites[-1])]
	var previous: Vector2 = map_data["points"][int(sites[-2])]
	return end + end.direction_to(previous) * 850.0

static func _radio(key: String) -> Dictionary:
	return DIALOGUE.live_action(1, key)

static func definition(chapter: int, beacon_search: bool = true, gate_blockade: bool = true, contested_wreck: bool = true, recovery_flank: bool = true) -> Dictionary:
	if chapter < 1 or chapter > 8:
		return {}
	if chapter == 1:
		var spec: Dictionary = {"chapter": 1, "seed": 8101, "layout": "Hub", "opponents": [],
			"settings": {"size": "Compact", "ai_difficulty": "Easy"},
			"fail_on_no_base": true, "capabilities": {"economy": false, "construction": false, "combat": false, "diplomacy": false, "research": false, "groups": false, "logistics": false},
			"start_actions": [_radio("beacon_arrival" if beacon_search else "arrival"), _radio("arrival_reply")],
			"failure_actions": [_radio("failure")], "success_actions": [_radio("success")],
			"objectives": [
				{"id": "survey_systems", "text": "Inspect the escort beacon" if beacon_search else "Investigate convoy trail", "metric": "investigated_sites", "target": 1.0 if beacon_search else 3.0, "actions": [{"kind": "flag", "id": "rescue_available"}, _radio("beacon_record" if beacon_search else "rescue_signal")]},
				{"id": "rescue_contact", "text": "Find the damaged transport", "metric": "rescue_contact", "target": 1.0, "requires": ["survey_systems"], "actions": [{"kind": "flag", "id": "rescue_contacted"}, _radio("rescue_contact"), _radio("boost_warning" if beacon_search else "scavenger_warning")]},
				{"id": "rescue_escort", "text": "Escort the transport to Meridian", "metric": "rescue_safe", "target": 1.0, "requires": ["rescue_contact"], "actions": [{"kind": "flag", "id": "rescue_finished"}, _radio("captain_log" if beacon_search else "rescue_safe"), _radio("gate")]},
				{"id": "survey_gate", "text": "Discover the alternate gateway", "metric": "alternate_gate", "target": 1.0, "requires": ["rescue_escort"]},
				{"id": "confirm_route", "text": "Travel through the alternate gateway", "metric": "scout_arrived", "target": 1.0, "requires": ["survey_gate"], "actions": [{"kind": "flag", "id": "route_surveyed"}, _radio("route_confirm"), _radio("route_reply")]}
			]}
		if gate_blockade:
			var objectives: Array = spec["objectives"]
			objectives[2]["actions"].pop_back()
			objectives[3]["actions"] = [{"kind": "flag", "id": "blockade_surveyed"}, _radio("blockade"), _radio("relic")]
			objectives[4]["requires"] = ["clear_blockade"]
			objectives.insert(4, {"id": "collect_relic", "text": "Return to Meridian for the relic fighter", "metric": "fighter_ready", "target": 1.0,
				"requires": ["survey_gate"], "actions": [{"kind": "unlock", "id": "combat"}, _radio("fighter_ready")]})
			objectives.insert(5, {"id": "clear_blockade", "text": "Defeat the two pirates", "metric": "pirates_defeated", "target": 2.0,
				"requires": ["collect_relic"], "actions": [{"kind": "flag", "id": "blockade_cleared"}, _radio("blockade_cleared")]})
		return spec
	if chapter == 2:
		var spec: Dictionary = {"chapter": 2, "seed": 8102, "layout": "Hub", "opponents": [],
			"settings": {"size": "Compact", "ai_difficulty": "Easy"},
			"fail_on_no_base": true, "capabilities": {"economy": false, "construction": false, "diplomacy": false, "research": false},
			"start_actions": [DIALOGUE.live_action(2, "arrival")],
			"failure_actions": [DIALOGUE.live_action(2, "failure")], "success_actions": [DIALOGUE.live_action(2, "success")],
			"objectives": [
				{"id": "access_agreement", "text": "Meet Nadi at Ash Reach", "metric": "nadi_contact", "target": 1.0,
					"actions": [{"kind": "flag", "id": "passage_agreed"}, DIALOGUE.live_action(2, "trade"), DIALOGUE.live_action(2, "escort")]},
				{"id": "secure_wreck", "text": "Escort Nadi's freighter and clear the wreck", "metric": "wreck_safe", "target": 1.0,
					"requires": ["access_agreement"], "actions": [{"kind": "flag", "id": "wreck_secured"}, DIALOGUE.live_action(2, "wreck")]},
				{"id": "recover_wreck", "text": "Recover the convoy records", "metric": "wreck_loaded", "target": 1.0,
					"requires": ["secure_wreck"], "actions": [{"kind": "flag", "id": "records_loaded"}, DIALOGUE.live_action(2, "bag"), DIALOGUE.live_action(2, "recorder")]},
				{"id": "return_records", "text": "Return to Ash Reach", "metric": "records_delivered", "target": 1.0,
					"requires": ["recover_wreck"]}
			]}
		if contested_wreck:
			spec["objectives"][0]["actions"][2] = DIALOGUE.live_action(2, "loan")
			var recovery: Array = spec["objectives"][2]["actions"]
			recovery.pop_back()
			recovery.insert(1, DIALOGUE.live_action(2, "intercept"))
		if recovery_flank:
			spec["objectives"][1]["actions"][1] = DIALOGUE.live_action(2, "flank")
		return spec
	return {"chapter": chapter, "seed": 8100 + chapter, "layout": "Hub", "opponents": [2],
		"settings": {"size": "Compact", "ai_difficulty": "Easy"},
		"objectives": [{"id": "preview", "text": "Preview transition (temporary)", "metric": "elapsed", "target": 5.0}]}

static func add_gate_evacuation(spec: Dictionary) -> void:
	spec["start_actions"] = [_radio("evacuation")]
	spec["capabilities"]["combat"] = true
	spec["objectives"][0]["requires"] = ["evacuate_gate"]
	spec["objectives"].push_front({"id": "evacuate_gate", "text": "Escort the evacuation transport to Meridian",
		"metric": "evacuation_safe", "target": 1.0,
		"actions": [{"kind": "flag", "id": "evacuation_safe"}, _radio("evacuation_complete"), _radio("beacon_arrival")]})

static func add_narrows_interception(spec: Dictionary, stage_courier: bool) -> void:
	if stage_courier:
		spec["objectives"][0]["actions"][2] = DIALOGUE.live_action(2, "loan_courier")
	spec["objectives"][1]["actions"].append(DIALOGUE.live_action(2, "courier_attack"))
	spec["objectives"].insert(2, {"id": "screen_courier", "text": "Protect Nadi's courier to Ash Reach",
		"metric": "courier_safe", "target": 1.0, "requires": ["access_agreement" if stage_courier else "secure_wreck"],
		"actions": [{"kind": "flag", "id": "courier_safe"}, DIALOGUE.live_action(2, "courier_safe")]})

static func blocked_gates(state: Dictionary) -> Dictionary:
	var map_data: Dictionary = state.get("map", {})
	var route: Dictionary = map_data.get("campaign_route", {})
	if not route.has("primary_gate") or bool(state.get("campaign_mission", {}).get("flags", {}).get("blockade_cleared", false)):
		return {}
	var id: int = int(route["gate"])
	return {id: true, int(map_data["gates"][id]["destination"]): true}

# The chart shows a bearing until Marcus has personally surveyed the blockade.
static func hides_alternate_gate(state: Dictionary, gate: int) -> bool:
	var route: Dictionary = state.get("map", {}).get("campaign_route", {})
	return route.has("primary_gate") and gate == int(route["gate"]) and not state.get("campaign_mission", {}).get("flags", {}).get("blockade_surveyed", false)

static func alternate_gate_bearing(map_data: Dictionary) -> Vector2:
	var gate: Dictionary = map_data["gates"][int(map_data["campaign_route"]["gate"])]
	var position: Vector2 = gate["position"]
	var interior: Vector2 = map_data["regions"][int(gate["region"])]["center"]
	return position.move_toward(interior, GATE_SURVEY_RADIUS * 0.4)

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
		"flags": {}, "capabilities": spec.get("capabilities", {}).duplicate(true), "messages": [], "fail_on_no_base": bool(spec.get("fail_on_no_base", false)),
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
			"unlock":
				mission["capabilities"][str(action["id"])] = true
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
