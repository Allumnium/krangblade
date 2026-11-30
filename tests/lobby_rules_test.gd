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
	assert(state["shots"].size() == 1)
	assert(state["marines"][1]["reload"] == 0.0)
	print("PASS: independent aim, walking, clipped sight and unlimited fire")

func _initialize() -> void:
	_test_arena()
	_test_arena_movement_and_fire()
	_test_marine_resources()
	assert(not RULES.can_start({1: {"ready": true, "team": 1}}))
	assert(not RULES.valid_team(0) and not RULES.valid_team(9))
	assert(RULES.valid_team(1) and RULES.valid_team(8))
	var cases: Array[Array] = [
		[1, 1, 1, 1, 1, 1, 1, 1],
		[1, 2, 3, 4, 5, 6, 7, 8],
		[1, 2, 2, 2, 2, 2, 2, 2],
		[1, 1, 2, 2, 3, 3, 3, 3]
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
	print("PASS: 2–8 teams, mixed AI readiness and load barrier")
	quit(0)
