extends RefCounted
## Client-only marine pose atlas. Explicit preloads keep all directions in exports.
const POSES: Dictionary = {
	"Idle": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/Idle/rotations/north-east.png"),
	],
	"walking": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/walking/rotations/north-east.png"),
	],
	"running": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/running/rotations/north-east.png"),
	],
	"rolling": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/rolling/rotations/north-east.png"),
	],
	"kneeling": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/kneeling/rotations/north-east.png"),
	],
	"shooting": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/shooting/rotations/north-east.png"),
	],
	"dying": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/dying/rotations/north-east.png"),
	],
	"reaching_out_with_ha": [
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/south-east.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/south.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/south-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/north-west.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/north.png"),
		preload("res://assets/sprites/space-marine/space_marine_in_white_armor_with_plasma_blaster_an/reaching_out_with_ha/rotations/north-east.png"),
	],
}

# Godot screen coordinates: +X east, +Y south. No mirroring or rotating
# authored eight-direction art; each 45-degree sector selects its own image.
static func direction_index(direction: Vector2) -> int:
	if direction.length_squared() < 0.0001:
		return 2
	return posmod(roundi(direction.angle() / (PI / 4.0)), 8)

# Distance-driven cycles reuse the supplied authored poses in every direction.
# Advance only on actual travel, so stationary or blocked marines do not march.
const WALK_CYCLE: Array[String] = ["Idle", "walking"]
const RUN_CYCLE: Array[String] = ["Idle", "walking", "running", "walking"]
const WALK_FRAME_DISTANCE: float = 26.0
const RUN_FRAME_DISTANCE: float = 18.0

static func locomotion_pose(pose: String, travel: float) -> String:
	if pose == "walking":
		return WALK_CYCLE[posmod(floori(travel / WALK_FRAME_DISTANCE), WALK_CYCLE.size())]
	if pose == "running":
		return RUN_CYCLE[posmod(floori(travel / RUN_FRAME_DISTANCE), RUN_CYCLE.size())]
	return pose

static func texture_for(pose: String, direction: Vector2) -> Texture2D:
	var directions: Array = POSES.get(pose, POSES["Idle"])
	return directions[direction_index(direction)] as Texture2D
