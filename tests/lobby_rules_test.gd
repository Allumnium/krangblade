extends SceneTree
const RULES = preload("res://scripts/lobby_rules.gd")

const ARENA = preload("res://scripts/arena_rules.gd")
const MARINE_ART = preload("res://scripts/marine_art.gd")

func _test_arena() -> void:
	assert(RULES.valid_mode(RULES.MODE_RTS) and RULES.valid_mode(RULES.MODE_ARENA))
	assert(not RULES.valid_mode("invalid"))
	var roster: Dictionary = {1: {"name": "One"}, 2: {"name": "Two"}}
	var state: Dictionary = ARENA.create(roster, 0.1, 0.1)
	ARENA.step(state, {}, 0.2)
	assert(state["phase"] == "countdown")
	ARENA.step(state, {}, 0.2)
	assert(state["phase"] == "playing")
	ARENA.apply_hit(state, 1, 2, 200.0)
	assert(state["marines"][2]["status"] == "downed")
	assert(state["marines"][2]["hp"] == ARENA.MAX_HP)
	ARENA.apply_hit(state, 1, 2, 20.0)
	assert(state["marines"][1]["foul"] == 1 and ARENA.active(state["marines"][1]))
	ARENA.apply_hit(state, 1, 2, 40.0)
	assert(state["marines"][1]["status"] == "disqualified")
	ARENA.apply_hit(state, 1, 2, 100.0)
	assert(state["marines"][2]["status"] == "dead" and state["marines"][1]["foul"] == 3)
	state = ARENA.create(roster, 0.0, 0.0)
	state["phase"] = "playing"
	state["marines"][1]["position"] = Vector2.ZERO
	state["marines"][2]["position"] = Vector2.ZERO
	var controls: Dictionary = {1: {"capture": true}}
	ARENA.step(state, controls, 0.1)
	assert(state["capture"] == 0.0)
	state["marines"][2]["position"] = Vector2(200, 0)
	ARENA.step(state, controls, 0.1)
	assert(state["capture"] > 0.0)
	ARENA.apply_hit(state, 2, 1, 10.0)
	assert(state["capture"] == 0.0)
	for i in range(51):
		ARENA.step(state, controls, 0.1)
	assert(state["phase"] == "finished" and state["winner"] == 1)
	print("PASS: arena capture, contesting, damage reset, shield overflow and graded fouls")

# Resource integrity only; no UI pose or layout assertions.
func _test_marine_resources() -> void:
	assert(MARINE_ART.POSES.size() == 8)
	var unique_paths: Dictionary = {}
	for pose in MARINE_ART.POSES:
		var frames: Array = MARINE_ART.POSES[pose]
		assert(frames.size() == 8)
		for texture in frames:
			assert(texture is Texture2D and texture.get_size() == Vector2(64, 64))
			assert(not unique_paths.has(texture.resource_path))
			unique_paths[texture.resource_path] = true
	assert(unique_paths.size() == 64)
	print("PASS: 64 distinct marine textures")

func _test_arena_movement_and_fire() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["marines"][1]["position"] = Vector2.ZERO
	state["marines"][2]["position"] = Vector2(200, 0)
	var endpoint: Vector2 = ARENA.aim_end(state, 1, Vector2.ZERO, Vector2.RIGHT)
	assert(is_equal_approx(endpoint.x, 200.0 - ARENA.MARINE_RADIUS - 4.0))
	assert(ARENA.aim_end(state, 1, Vector2.ZERO, Vector2.UP).is_equal_approx(Vector2(0, -ARENA.START_HALF)))
	ARENA.step(state, {1: {"movement": Vector2.DOWN * ARENA.WALK_FRACTION, "aim": Vector2.RIGHT}}, 0.1)
	assert(is_equal_approx(float(state["marines"][1]["position"].y), ARENA.MOVE_SPEED * ARENA.WALK_FRACTION * 0.1))
	assert(state["marines"][1]["aim"] == Vector2.RIGHT)
	# Empty legacy magazine cannot prevent shots in the unlimited-ammo prototype.
	state["marines"][1]["ammo"] = 0
	ARENA.step(state, {1: {"aim": Vector2.UP, "fire": true, "reload": true}}, 0.1)
	ARENA.step(state, {1: {"aim": Vector2.UP, "fire": false}}, 0.01)
	assert(state["shots"].size() == 1)
	assert(state["marines"][1]["reload"] == 0.0)
	print("PASS: independent aim, walking, clipped sight and unlimited fire")

func _test_cover_and_collision() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	var cover: Vector2 = ARENA.COVER_CENTERS[0]
	state["marines"][1]["position"] = cover - Vector2(100, 0)
	state["marines"][2]["position"] = cover + Vector2(70, 0)
	var start: Vector2 = state["marines"][1]["position"]
	var stopped: Vector2 = ARENA.move_marine(state, 1, start, Vector2(140, 0))
	assert(stopped.x < cover.x and stopped.distance_to(cover) >= ARENA.COVER_RADIUS + ARENA.MARINE_RADIUS - 0.01)
	assert(ARENA.aim_end(state, 1, start, Vector2.RIGHT).is_equal_approx(cover - Vector2(ARENA.COVER_RADIUS, 0)))
	ARENA.step(state, {1: {"aim": Vector2.RIGHT, "fire": true}}, 0.1)
	ARENA.step(state, {1: {"aim": Vector2.RIGHT, "fire": false}}, 0.1)
	for i in range(4):
		ARENA.step(state, {}, 0.1)
	assert(state["marines"][2]["shield"] == ARENA.MAX_SHIELD)
	assert(not state["impacts"].is_empty() and state["impacts"][0]["kind"] == "cover")
	state["marines"][1]["position"] = Vector2(-70, 0)
	state["marines"][2]["position"] = Vector2.ZERO
	stopped = ARENA.move_marine(state, 1, Vector2(-70, 0), Vector2(140, 0))
	assert(stopped.x < 0.0 and stopped.length() >= ARENA.MARINE_RADIUS * 2.0 - 0.01)
	state["half"] = ARENA.COVER_RETRACT_HALF
	assert(not ARENA.cover_active(state))
	assert(ARENA.move_marine(state, 1, cover - Vector2(60, 0), Vector2(60, 0)).is_equal_approx(cover))
	print("PASS: cover movement and projectile blocking, marine collision and retraction")

func _test_octagon() -> void:
	var roster: Dictionary = {}
	for id in range(1, 9):
		roster[id] = {}
	var state: Dictionary = ARENA.create(roster, 0.0, 0.0)
	assert(ARENA.polygon(ARENA.START_HALF).size() == 8)
	for id in roster:
		var pos: Vector2 = state["marines"][id]["position"]
		assert(is_equal_approx(pos.length(), ARENA.START_HALF * 0.73))
		assert(pos.normalized().dot(ARENA.WALL_NORMALS[id - 1]) > 0.999)
	var diagonal: Vector2 = Vector2.ONE.normalized()
	var clamped: Vector2 = ARENA.clamp_marine_position(diagonal * 900.0, ARENA.START_HALF)
	assert(absf(ARENA.wall_support(clamped) - (ARENA.START_HALF - ARENA.MARINE_RADIUS)) < 0.01)
	# Remove other targets from the ray; diagonal face should match cardinal range.
	for id in roster:
		state["marines"][id]["status"] = "exited"
	assert(ARENA.aim_end(state, 1, Vector2.ZERO, diagonal).distance_to(diagonal * ARENA.START_HALF) < 0.02)
	state["phase"] = "playing"
	state["marines"][2]["status"] = "downed"
	state["marines"][2]["position"] = diagonal * (ARENA.START_HALF - ARENA.MARINE_RADIUS)
	ARENA.step(state, {}, 0.1)
	assert(state["marines"][2]["exit_dir"].dot(diagonal) > 0.999)
	for i in range(5):
		ARENA.step(state, {}, 0.1)
	assert(state["marines"][2]["status"] == "exited")
	print("PASS: eight spawn lanes, diagonal clamp, ray and evacuation")

func _test_arena_staged_cover_and_stats() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	var post: Vector2 = ARENA.OUTER_COVER_CENTERS[0]
	var heading: Vector2 = -post.normalized()
	var origin: Vector2 = post - heading * 65.0
	state["marines"][1]["position"] = origin
	state["marines"][2]["position"] = Vector2.ZERO
	assert(ARENA.outer_cover_active(state) and ARENA.cover_active(state))
	assert(ARENA.aim_end(state, 1, origin, heading).distance_to(post - heading * ARENA.OUTER_COVER_RADIUS) < 0.02)
	var stopped: Vector2 = ARENA.move_marine(state, 1, origin, heading * 65.0)
	assert(stopped.distance_to(post) >= ARENA.OUTER_COVER_RADIUS + ARENA.MARINE_RADIUS - 0.01)
	state["half"] = ARENA.OUTER_COVER_RETRACT_HALF
	assert(not ARENA.outer_cover_active(state) and ARENA.cover_active(state))
	state["half"] = ARENA.COVER_RETRACT_HALF
	assert(not ARENA.cover_active(state))
	ARENA.apply_hit(state, 1, 2, 200.0)
	assert(state["marines"][1]["shield_damage"] == ARENA.MAX_SHIELD)
	assert(state["marines"][1]["downs"] == 1)
	ARENA.apply_hit(state, 1, 2, 20.0)
	assert(state["marines"][1]["shield_damage"] == ARENA.MAX_SHIELD)
	state["marines"][1]["position"] = Vector2.ZERO
	assert(ARENA.capture_candidates(state) == [1])
	ARENA.step(state, {1: {"capture": true}}, 0.1)
	assert(float(state["marines"][1]["best_capture"]) > 0.0)
	print("PASS: staged cover, objective eligibility and round statistics")

func _test_destructible_cover() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	var index: int = ARENA.WALL_COUNT
	var center: Vector2 = ARENA.cover_center(index)
	var heading: Vector2 = -center.normalized()
	var origin: Vector2 = center - heading * 64.0
	state["marines"][1]["position"] = origin
	state["marines"][2]["position"] = center + heading * 45.0
	# Three real plasma projectiles break the outer post, no spillover.
	for shot_index in range(3):
		state["marines"][1]["shot_cd"] = 0.0
		ARENA.step(state, {1: {"aim": heading, "fire": true}}, 0.1)
		ARENA.step(state, {1: {"aim": heading, "fire": false}}, 0.1)
		assert(state["cover_hp"][index] == ARENA.OUTER_COVER_HP - (shot_index + 1) * int(ARENA.SHOT_DAMAGE))
		assert(state["marines"][2]["shield"] == ARENA.MAX_SHIELD)
	assert(not ARENA.cover_solid(state, index))
	assert(state["impacts"][-1]["kind"] == "cover_break")
	assert(ARENA.move_marine(state, 1, origin, heading * 64.0).is_equal_approx(center))
	assert(ARENA.aim_end(state, 1, origin, heading).distance_to(center + heading * (45.0 - ARENA.MARINE_RADIUS - 4.0)) < 0.02)
	state["marines"][1]["shot_cd"] = 0.0
	ARENA.step(state, {1: {"aim": heading, "fire": true}}, 0.1)
	ARENA.step(state, {1: {"aim": heading, "fire": false}}, 0.1)
	ARENA.step(state, {}, 0.1)
	assert(state["marines"][2]["shield"] == ARENA.MAX_SHIELD - ARENA.SHOT_DAMAGE)
	assert(state["marines"][1]["shots_hit"] == 1)
	var reset: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	assert(reset["cover_hp"][index] == ARENA.OUTER_COVER_HP)
	print("PASS: destructible cover damage, no spillover, collision and round reset")

func _test_moving_cover_and_recharge() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["elapsed"] = ARENA.WALL_WAIT_SECONDS
	var old: Vector2 = ARENA.cover_position(state, 0)
	ARENA.step(state, {}, 0.1)
	assert(ARENA.cover_position(state, 0).distance_to(old) > 0.1)
	var angle: float = float(state["cover_angle"])
	var next_pos: Vector2 = ARENA.cover_center(0).rotated(angle + ARENA.COVER_ROTATION_SPEED * 0.05)
	state["marines"][1]["position"] = next_pos
	ARENA.step(state, {}, 0.05)
	assert(state["cover_paused"] and is_equal_approx(float(state["cover_angle"]), angle))
	state["marines"][1]["position"] = ARENA.recharge_pad_position(0)
	state["marines"][2]["position"] = Vector2.ZERO
	var marine: Dictionary = state["marines"][1]
	marine["shield"] = 40.0
	marine["damage_age"] = 0.0
	assert(ARENA.shield_recharge_rate(state, marine) == 0.0)
	marine["damage_age"] = ARENA.SHIELD_DELAY
	assert(is_equal_approx(ARENA.shield_recharge_rate(state, marine), ARENA.SHIELD_REGEN * ARENA.RECHARGE_PAD_MULTIPLIER))
	ARENA.step(state, {}, 0.1)
	assert(is_equal_approx(float(marine["shield"]), 40.0 + ARENA.SHIELD_REGEN * ARENA.RECHARGE_PAD_MULTIPLIER * 0.1))
	state["half"] = ARENA.RECHARGE_PAD_RETRACT_HALF
	assert(ARENA.recharge_pad_at(state, marine["position"]) == -1)
	assert(ARENA.shield_recharge_rate(state, marine) == ARENA.SHIELD_REGEN)
	marine["status"] = "downed"
	assert(ARENA.shield_recharge_rate(state, marine) == 0.0)
	print("PASS: rotating cover safety, recharge boost, damage delay and shutdown")

func _initialize() -> void:
	assert(RULES.EMPIRE_COLORS.size() == RULES.MAX_PLAYERS + 1)
	assert(RULES.COLOR_NAMES.size() == RULES.EMPIRE_COLORS.size())
	assert(not RULES.color_available({}, 1, 0) and not RULES.color_available({}, 1, RULES.MAX_PLAYERS + 1))
	var palette: Dictionary = {}
	var color_roster: Dictionary = {}
	for choice in range(1, RULES.MAX_PLAYERS + 1):
		var tint: Color = RULES.EMPIRE_COLORS[choice]
		assert(tint.s > 0.25 and not palette.has(tint))
		palette[tint] = true
		assert(RULES.free_color(color_roster) == choice)
		color_roster[choice] = {"color": choice}
	assert(RULES.free_color(color_roster) == 0)
	_test_arena()
	_test_fixed_facility()
	_test_ai_mistakes_and_local_reprimands()
	_test_shield_impact_direction()
	_test_approved_arena_rules()
	_test_facility_equipment()
	_test_facility_visibility()
	_test_weapon_charge_heat()
	_test_immediate_evacuation()
	_test_crowd_and_near_miss()
	_test_ai_lead_and_empty_arena()
	_test_ai_capture_priority()
	_test_ai_cover_strategy()
	_test_moving_cover_and_recharge()
	_test_destructible_cover()
	_test_arena_staged_cover_and_stats()
	_test_octagon()
	_test_cover_and_collision()
	_test_arena_movement_and_fire()
	_test_marine_resources()
	assert(not RULES.can_start({1: {"ready": true, "team": 1}}))
	assert(not RULES.valid_team(0) and not RULES.valid_team(RULES.MAX_PLAYERS + 1))
	assert(RULES.valid_team(1) and RULES.valid_team(RULES.MAX_PLAYERS))
	var cases: Array[Array] = [
		[1, 1, 1, 1, 1, 1],
		[1, 2, 3, 4, 5, 6],
		[1, 2, 2, 2, 2, 2],
		[1, 1, 2, 2, 3, 3]
	]
	for teams in cases:
		var players: Dictionary = {}
		for index in range(teams.size()):
			players[index + 1] = {"team": teams[index], "ready": true}
		assert(RULES.can_start(players))
		var loaded: Dictionary = {1: true}
		assert(not RULES.all_loaded(players, loaded))
		for id in players.keys():
			loaded[id] = true
		assert(RULES.all_loaded(players, loaded))
		var extra_peer: int = players.size() + 1
		players[extra_peer] = {"team": 1, "ready": true}
		var overflow_loaded: Dictionary = loaded.duplicate()
		overflow_loaded[extra_peer] = true
		assert(not RULES.can_start(players) and not RULES.all_loaded(players, overflow_loaded))
		players.erase(extra_peer)
		RULES.reset_guest_ready(players)
		assert(not RULES.can_start(players))
		assert(bool(players[1]["ready"]))
		for id in players.keys():
			if int(id) != 1:
				assert(not bool(players[id]["ready"]))
	var coop: Dictionary = {1: {"ready": true, "team": 1}, 5: {"ready": true, "team": 1}}
	assert(RULES.can_start(coop))
	assert(RULES.ordered_peers(coop) == [1, 5])
	var bot_id: int = RULES.FIRST_AI_ID
	var mixed: Dictionary = {1: {"ready": true, "team": 1}, 5: {"ready": true, "team": 2}, bot_id: {"ready": true, "team": 3, "ai": true}}
	assert(bot_id > 2147483647)
	assert(RULES.ordered_peers(mixed) == [1, 5, bot_id])
	assert(RULES.can_start(mixed))
	assert(RULES.all_loaded(mixed, {1: true, 5: true}))
	RULES.reset_guest_ready(mixed)
	assert(mixed[bot_id]["ready"] and not mixed[5]["ready"])
	assert(not RULES.can_start(mixed))
	print("PASS: six-player limit, mixed AI readiness and load barrier")
	quit(0)

func _test_ai_capture_priority() -> void:
	var state: Dictionary = ARENA.create({1: {"ai": true}, 2: {}, 3: {}, 4: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["half"] = 240.0
	state["marines"][1]["position"] = Vector2(-100, 0)
	state["marines"][2]["position"] = Vector2(-100, 50)
	state["marines"][3]["position"] = Vector2.ZERO
	state["marines"][4]["position"] = Vector2(80, 80)
	state["capture_id"] = 3
	state["capture"] = 3.0
	state["marines"][1]["shield"] = 20.0
	var control: Dictionary = ARENA._ai_controls(state, 1)
	assert(control["aim"].dot(Vector2.RIGHT) > 0.99 and control["fire"])
	assert(control["capture"] and control["movement"].dot(Vector2.RIGHT) > 0.5)
	state["marines"][4]["position"] = Vector2(-50, 0)
	state["marines"][4]["status"] = "downed"
	control = ARENA._ai_controls(state, 1)
	assert(not control["fire"] or control["aim"].dot(Vector2.RIGHT) < 0.9)
	print("PASS: AI capture priority, urgent contesting and foul safety")

func _test_weapon_charge_heat() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["marines"][1]["position"] = Vector2.ZERO
	state["marines"][2]["position"] = Vector2(180, 0)
	var marine: Dictionary = state["marines"][1]
	for i in range(20):
		ARENA._step_marine(state, 1, {"aim": Vector2.RIGHT, "fire": true}, 0.05)
	assert(state["shots"].is_empty() and is_equal_approx(float(marine["charge"]), ARENA.CHARGE_SECONDS))
	ARENA._step_marine(state, 1, {"fire": false}, 0.01)
	assert(state["shots"].size() == 1 and state["shots"][0]["damage"] == ARENA.CHARGED_DAMAGE)
	assert(is_equal_approx(float(marine["heat"]), ARENA.CHARGED_HEAT))
	marine["shot_cd"] = 0.0
	marine["heat"] = 90.0
	ARENA._step_marine(state, 1, {"fire": true}, 0.05)
	ARENA._step_marine(state, 1, {"fire": false}, 0.05)
	assert(state["shots"][-1]["damage"] == ARENA.SHOT_DAMAGE and marine["overheat"] > 0.0)
	var count: int = int(marine["shots_fired"])
	ARENA._step_marine(state, 1, {"fire": true}, 0.1)
	ARENA._step_marine(state, 1, {"fire": false}, 0.1)
	assert(marine["shots_fired"] == count)
	ARENA._step_marine(state, 1, {}, ARENA.OVERHEAT_SECONDS)
	assert(marine["overheat"] == 0.0 and marine["heat"] == 0.0)
	ARENA._step_marine(state, 1, {"fire": true}, 0.05)
	ARENA._step_marine(state, 1, {}, 0.05)
	assert(marine["shots_fired"] == count and marine["charge"] == 0.0)
	print("PASS: charge/release, heat, overheat lockout and stale input cancellation")

func _test_immediate_evacuation() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["marines"][1]["position"] = Vector2(-100, 0)
	state["marines"][2]["position"] = Vector2(100, 30)
	ARENA.apply_hit(state, 1, 2, 200.0)
	var marine: Dictionary = state["marines"][2]
	var start: Vector2 = marine["position"]
	assert(marine["exit_dir"] == Vector2.RIGHT and not ARENA.active(marine))
	for i in range(10):
		ARENA.step(state, {}, 0.05)
	assert((marine["position"] as Vector2).distance_to(start) > 20.0)
	for i in range(100):
		ARENA.step(state, {}, 0.05)
		if marine["status"] == "exited":
			break
	assert(marine["status"] == "exited" and marine["hp"] == ARENA.MAX_HP)
	print("PASS: immediate automatic evacuation through face-centered door")

func _test_ai_cover_strategy() -> void:
	var state: Dictionary = ARENA.create({1: {"ai": true}, 2: {}, 3: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["marines"][1]["position"] = Vector2(330, 75)
	state["marines"][2]["position"] = Vector2(100, 75)
	state["marines"][3]["position"] = Vector2(-200, 0)
	var marine: Dictionary = state["marines"][1]
	var control: Dictionary = ARENA._ai_controls(state, 1)
	assert(not control["capture"] and int(marine["ai_cover"]) >= 0)
	assert(str(marine["ai_mode"]) in ["cover", "peek"])
	var shelter: Vector2 = ARENA._ai_cover_goal(state, 1, marine["position"], state["marines"][2]["position"], true)
	assert(shelter.is_finite() and shelter.length() > ARENA.CAPTURE_RADIUS)
	marine["shield"] = 20.0
	control = ARENA._ai_controls(state, 1)
	assert(marine["ai_retreat"] and marine["ai_mode"] == "recover" and not control["capture"])
	marine["shield"] = 55.0
	control = ARENA._ai_controls(state, 1)
	assert(marine["ai_retreat"])
	state["marines"][2]["status"] = "exited"
	state["marines"][3]["status"] = "exited"
	control = ARENA._ai_controls(state, 1)
	assert(control["capture"] and marine["ai_mode"] == "capture")
	print("PASS: AI opening cover, retreat hysteresis and last survivor capture")

func _test_crowd_and_near_miss() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["half"] = 240.0
	state["marines"][1]["position"] = Vector2(-80, 0)
	state["marines"][2]["position"] = Vector2(0, 28)
	state["shots"].append({"owner": 1, "position": Vector2(-30, 0), "velocity": Vector2.RIGHT * ARENA.SHOT_SPEED, "life": 1.0, "damage": ARENA.SHOT_DAMAGE})
	ARENA._step_shots(state, 0.1)
	assert(state["impacts"][-1]["kind"] == "near_miss" and state["impacts"][-1]["recipient"] == 2)
	assert(state["marines"][2]["shield"] == ARENA.MAX_SHIELD)
	state["marines"][1]["position"] = Vector2(200, 0)
	ARENA._step_capture(state, {2: {"capture": true}}, ARENA.CAPTURE_SECONDS * 0.72)
	assert(state["events"][-1]["kind"] == "capture_near")
	ARENA._step_capture(state, {}, 0.05)
	assert(state["events"][-1]["kind"] == "capture_denied")
	print("PASS: damage-free near miss, capture crowd cues and interruption")

func _test_ai_lead_and_empty_arena() -> void:
	var origin := Vector2.ZERO
	var target := Vector2(200.0, 0.0)
	var moving := Vector2(0.0, ARENA.MOVE_SPEED)
	var lead: Vector2 = ARENA._ai_intercept(origin, target, moving)
	assert(lead.y > 45.0 and lead.y <= 80.0 and lead.x == target.x)
	assert(ARENA._ai_intercept(origin, target, Vector2.ZERO) == target)
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["marines"][1]["status"] = "dead"
	state["marines"][2]["status"] = "exited"
	ARENA.step(state, {}, 0.05)
	assert(state["phase"] == "finished" and state["winner"] == -1)
	assert(state["result_reason"] == "All contestants eliminated")
	print("PASS: bounded AI lead and draw after all contestants eliminated")

func _test_approved_arena_rules() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	var target: Dictionary = state["marines"][2]
	target["charge"] = 0.65
	target["trigger_held"] = true
	ARENA.apply_hit(state, 1, 2, 20.0)
	assert(is_equal_approx(float(target["charge"]), 0.65) and target["trigger_held"])
	assert(ARENA.active(target))
	ARENA.apply_hit(state, 1, 2, 80.0)
	assert(not ARENA.active(target) and target["charge"] == 0.0 and not target["trigger_held"])
	assert(target["hp"] == ARENA.MAX_HP)
	assert(ARENA.imperial_foul_favor_delta(0) == 0 and ARENA.imperial_foul_favor_delta(1) == 0)
	ARENA.apply_hit(state, 1, 2, 20.0)
	assert(ARENA.imperial_foul_favor_delta(int(state["marines"][1]["foul"])) == 0)
	ARENA.apply_hit(state, 1, 2, 40.0)
	assert(ARENA.imperial_foul_favor_delta(int(state["marines"][1]["foul"])) == -10)
	ARENA.apply_hit(state, 1, 2, 40.0)
	assert(ARENA.imperial_foul_favor_delta(int(state["marines"][1]["foul"])) == -25)
	state = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	ARENA._fire_plasma(state, 1, 0.0)
	ARENA._fire_plasma(state, 1, 1.0)
	assert(state["shots"].size() == 2)
	assert((state["shots"][0]["velocity"] as Vector2).is_equal_approx(state["shots"][1]["velocity"]))
	assert(state["shots"][0]["damage"] == ARENA.SHOT_DAMAGE and state["shots"][1]["damage"] == ARENA.CHARGED_DAMAGE)
	print("PASS: approved charge interruption, equal projectile speed and foul favor mapping")

func _test_shield_impact_direction() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	state["phase"] = "playing"
	state["half"] = 240.0
	state["marines"][1]["position"] = Vector2(-100, 0)
	state["marines"][2]["position"] = Vector2.ZERO
	state["shots"].append({"owner": 1, "position": Vector2(-80, 0), "velocity": Vector2.RIGHT * ARENA.SHOT_SPEED, "life": 1.0, "damage": ARENA.SHOT_DAMAGE})
	ARENA._step_shots(state, 0.15)
	var event: Dictionary = state["impacts"][-1]
	assert(event["kind"] == "shield" and event["recipient"] == 2)
	assert((event["direction"] as Vector2).is_equal_approx(Vector2.LEFT))
	assert(state["marines"][2]["shield"] == ARENA.MAX_SHIELD - ARENA.SHOT_DAMAGE)
	state["marines"][2]["shield"] = 10.0
	state["shots"].append({"owner": 1, "position": Vector2(80, 0), "velocity": Vector2.LEFT * ARENA.SHOT_SPEED, "life": 1.0, "damage": ARENA.SHOT_DAMAGE})
	ARENA._step_shots(state, 0.15)
	event = state["impacts"][-1]
	assert(event["kind"] == "shield_break" and event["recipient"] == 2)
	assert((event["direction"] as Vector2).is_equal_approx(Vector2.RIGHT))
	assert(state["marines"][2]["shield"] == 0.0 and state["marines"][2]["hp"] == ARENA.MAX_HP)
	print("PASS: shield impact recipient/direction and shield-break overflow")

func _test_ai_mistakes_and_local_reprimands() -> void:
	var count: int = 0
	for id in range(1, 9):
		for decision in range(1000):
			var roll: float = ARENA._ai_mistake_roll(id, decision)
			assert(roll >= 0.0 and roll < 1.0)
			assert(roll == ARENA._ai_mistake_roll(id, decision))
			if roll < ARENA.AI_MISTAKE_CHANCE:
				count += 1
	assert(count > 280 and count < 520)
	var control: Dictionary = {"movement": Vector2.RIGHT, "aim": Vector2.UP, "fire": true, "cancel_fire": false, "capture": true, "dodge": true}
	ARENA._ai_apply_mistake(control)
	assert(control["movement"] == Vector2.ZERO and control["aim"] == Vector2.UP)
	assert(not control["fire"] and control["cancel_fire"] and not control["capture"] and not control["dodge"])
	var audio = preload("res://scripts/match_sfx.gd")
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0)
	ARENA.apply_hit(state, 1, 2, ARENA.MAX_SHIELD)
	assert(audio.arena_event_audible(state["events"][-1], 1) and audio.arena_event_audible(state["events"][-1], 2))
	for damage in [20.0, 40.0, 40.0]:
		ARENA.apply_hit(state, 1, 2, damage)
		var event: Dictionary = state["events"][-1]
		assert(event["offender"] == 1)
		assert(audio.arena_event_audible(event, 1) and not audio.arena_event_audible(event, 2))
	assert(not audio.arena_event_audible({"kind": "warning"}, 1))
	print("PASS: deterministic AI hesitation and offender-only reprimands")

func _test_fixed_facility() -> void:
	var facility = preload("res://scripts/arena_facility.gd")
	var roster: Dictionary = {}
	for id in range(1, 9):
		roster[id] = {}
	var state: Dictionary = ARENA.create(roster, 0.0, 0.0, true)
	state["phase"] = "playing"
	assert(state["half"] == facility.HALF and ARENA.round_seconds(state) == 300.0)
	for id in state["marines"]:
		var marine: Dictionary = state["marines"][id]
		var point: Vector2 = facility.spawn_position(int(marine["spawn"]))
		assert(marine["position"].is_equal_approx(point))
		var path: PackedVector2Array = facility.route(point, Vector2.ZERO)
		assert(not path.is_empty() and path[-1].is_equal_approx(Vector2.ZERO))
		var from: Vector2 = point
		for next in path:
			assert(facility.path_clear({}, from, next, facility.NAV_CLEARANCE, true))
			from = next
	var tangent: Vector2 = facility.axis(0).orthogonal()
	var door_a: Vector2 = Vector2(250, 0) + tangent * 38.0
	var door_b: Vector2 = Vector2(350, 0) + tangent * 38.0
	assert(not facility.path_clear({}, door_a, door_b))
	assert(facility.path_clear({}, door_a, door_b, facility.NAV_CLEARANCE, true))
	state["marines"][1]["position"] = door_a
	facility.update_doors(state)
	assert(facility.path_clear(state, door_a, door_b, facility.NAV_CLEARANCE))
	var own: Dictionary = state["marines"][1]
	own["position"] = Vector2.ZERO
	assert(ARENA.capture_candidates(state).is_empty())
	assert(ARENA.shield_recharge_rate(state, own) == 0.0)
	state["elapsed"] = 60.0
	assert(ARENA.capture_candidates(state).has(1))
	ARENA.apply_hit(state, 2, 1, ARENA.MAX_SHIELD)
	assert(own["status"] == "downed")
	var spawn: Vector2 = facility.spawn_position(int(own["spawn"]))
	own["position"] = spawn
	ARENA._step_facility_return(state, 1, 0.01)
	assert(own["status"] == "recovering" and own["respawn_left"] == 7.0)
	state["elapsed"] = 121.0
	ARENA._step_facility_return(state, 1, 7.0)
	assert(ARENA.active(own) and own["shield"] == ARENA.MAX_SHIELD)
	assert(ARENA.shield_recharge_rate(state, own) > 0.0)
	ARENA.apply_hit(state, 2, 1, 20.0)
	assert(own["shield"] == ARENA.MAX_SHIELD)
	assert(facility.recovery_seconds(240.0) == 13.0)
	var enemy: Dictionary = state["marines"][2]
	own["position"] = door_a
	enemy["position"] = door_b
	state["facility_doors"] = {}
	state["shots"].append({"owner": 1, "position": door_a, "velocity": Vector2.RIGHT * ARENA.SHOT_SPEED, "life": 1.0, "damage": ARENA.SHOT_DAMAGE})
	ARENA._step_shots(state, 0.2)
	assert(state["shots"].is_empty() and enemy["shield"] == ARENA.MAX_SHIELD and state["impacts"][-1]["kind"] == "wall")
	ARENA.apply_hit(state, 1, 2, ARENA.MAX_SHIELD)
	ARENA.apply_hit(state, 1, 2, 60.0)
	assert(own["status"] == "disqualified" and enemy["status"] == "downed")
	own["position"] = spawn
	ARENA._step_facility_return(state, 1, 0.01)
	assert(own["status"] == "exited")
	print("PASS: facility routes, doors, swept wall hits, capture lock, spawn protection, recovery and permanent DQ")

func _test_facility_equipment() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0, true)
	state["phase"] = "playing"
	ARENA._step_equipment(state)
	assert(state["equipment"].size() == 8)
	var pickup: Dictionary = state["equipment"][0]
	pickup["kind"] = "shield"
	var marine: Dictionary = state["marines"][1]
	marine["position"] = pickup["position"]
	ARENA._step_equipment(state)
	assert(marine["upgrades"].size() == 1 and state["equipment"].size() == 7)
	marine["upgrades"] = ["damage", "damage", "speed"]
	marine["shield"] = ARENA.max_shield(marine)
	assert(is_equal_approx(ARENA.equipment_multiplier(marine, "damage"), 1.2))
	ARENA.apply_hit(state, 2, 1, ARENA.MAX_SHIELD)
	assert(marine["status"] == "downed" and marine["upgrades"].size() == 2)
	assert(state["equipment"].size() == 8)
	ARENA._step_equipment(state)
	assert(marine["upgrades"].size() == 2)
	state["elapsed"] = ARENA.EQUIPMENT_INTERVAL
	ARENA._step_equipment(state)
	assert(state["equipment"].size() == 9)
	print("PASS: facility equipment collection, stacking, defeat drop and replenishment")

func _test_facility_visibility() -> void:
	var state: Dictionary = ARENA.create({1: {}, 2: {}}, 0.0, 0.0, true)
	state["phase"] = "playing"
	state["marines"][1]["position"] = Vector2(450, 0)
	state["marines"][2]["position"] = Vector2(670, 0)
	state["facility_doors"] = {}
	var snapshot: Dictionary = ARENA.snapshot_for(state, 1)
	assert(snapshot["marines"][2].get("hidden", false))
	assert(snapshot["marines"][2]["position"] == Vector2.ZERO)
	assert(state["marines"][2]["position"] == Vector2(670, 0))
	state["marines"][2]["position"] = Vector2(460, 0)
	snapshot = ARENA.snapshot_for(state, 1)
	assert(not snapshot["marines"][2].get("hidden", false))
	assert(snapshot["marines"][2]["position"] == Vector2(460, 0))
	var marine: Dictionary = state["marines"][1]
	marine["upgrades"] = ["shield", "shield", "charge", "projectile", "dodge"]
	assert(is_equal_approx(ARENA.max_shield(marine), 120.0))
	assert(is_equal_approx(ARENA.equipment_multiplier(marine, "charge"), 1.1))
	assert(is_equal_approx(ARENA.equipment_multiplier(marine, "projectile"), 1.1))
	assert(is_equal_approx(ARENA.equipment_multiplier(marine, "dodge"), 1.1))
	print("PASS: facility snapshot masking and expanded equipment")
