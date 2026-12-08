extends RefCounted
## Client-only canonical hull silhouettes and texture caches for portraits, shields and world art.
const ECONOMY = preload("res://scripts/economy_rules.gd")
const CAMERA_VIEW = preload("res://scripts/camera_view.gd")
const SCIENCE_SPRITE = preload("res://assets/sprites/science-vessel/pixellab-top-down-science-vessel-space--1795754091586_d.png")
const SCOUT_SPRITE = preload("res://assets/sprites/scout/pixellab-top-down-white-slim-spaceship--1795945015633_d.png")
const FIGHTER_SPRITE = preload("res://assets/sprites/fighters/pixellab-top-down-white-large-space-shi-1795757475423_d.png")
const FREIGHTER_SPRITE = preload("res://assets/sprites/freighters/pixellab-top-down-white-large-space-shi-1796170314333_d.png")
const HARVESTER_SPRITE = preload("res://assets/sprites/harvester/pixellab-top-down-white-large-space-shi-1795933972030_d.png")
const STATION_SPRITE = preload("res://assets/sprites/space-station/pixellab-white-space-station-with-red-d-1796607597106_d.png")
const OUTPOST_SPRITE = preload("res://assets/sprites/space-station/pixellab-top-down-circular-white-large--1795936943442_d.png")
const SHIPYARD_SPRITE = preload("res://assets/sprites/shipyard/pixellab-top-down-rectangular-white-lar-1795940016505_d.png")
const INDUSTRY_SPRITE = preload("res://assets/sprites/ind-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612256343_d.png")
const AGRICULTURE_SPRITE = preload("res://assets/sprites/ag-module/pixellab-TOP-DOWN-ORTHOGRAPHIC-white-sp-1796612243152_d.png")
const WAREHOUSE_SPRITE = preload("res://assets/sprites/warehouse-module/pixellab-white-space-warehouse-with-red-1796612027006 (1).png")
# Emitter centers and falloff radii in diffuse-map UV space.
const INDUSTRY_EMITTER := Vector3(0.609, 0.582, 0.193)
const AGRICULTURE_EMITTER := Vector3(0.307, 0.262, 0.234)
# Client art extent; authority targeting geometry remains separate.
const STATION_RADIUS: float = 176.0
const STATION_TEXTURE_EXTENT: float = 1.10
const STATION_PORT_RADIUS: float = 256.0
# Leave room outside the ring even for replacement art that fills the module quad.
const AUTHORED_ATTACHMENT_PORT_RADIUS: float = 310.0
const STATION_RING_FRACTION: float = 0.83
const ATTACHMENT_HALF_SIZE: float = 36.0
const AUTHORED_ATTACHMENT_HALF_SIZE: float = STATION_RADIUS * STATION_TEXTURE_EXTENT * (256.0 / 512.0) / CAMERA_VIEW.SHIP_WORLD_SCALE
const SHIPYARD_HALF_LENGTH: float = 48.0
const SHIPYARD_HALF_WIDTH: float = SHIPYARD_HALF_LENGTH * 0.75
const HARVESTER_GRID: int = 4
const FREIGHTER_GRID: int = 4
const FIGHTER_GRID: int = 4
const SCOUT_GRID: int = 4
# Single-design and pre-match previews retain the first atlas cell.
const DEFAULT_SPRITE_VARIANT: int = 0
var sprite_textures: Dictionary = {}
var sprite_kinds: Dictionary = {}
var sprite_variants: Dictionary = {}
var faction_variants: Dictionary = {}
var local_variant_owner: int = 0
var variant_signature: Array = []

static func station_ring_point(center: Vector2, toward: Vector2, radius: float) -> Vector2:
	var axis: Vector2 = center.direction_to(toward)
	return center + (Vector2.UP if axis.is_zero_approx() else axis) * radius * STATION_RING_FRACTION

static func variant_count(kind: String) -> int:
	match kind:
		"scout": return SCOUT_GRID * SCOUT_GRID
		"fighter": return FIGHTER_GRID * FIGHTER_GRID
		"ship": return FREIGHTER_GRID * FREIGHTER_GRID
		"miner": return HARVESTER_GRID * HARVESTER_GRID
	return 1

# Use only the shared map seed and stable starting roster. Never consume
# simulation RNG or global random state, and never reshuffle on elimination.
func configure_variants(state: Dictionary, local_owner: int) -> void:
	local_variant_owner = local_owner
	if state.is_empty():
		return
	var owners: Array = state.get("starting_empires", state.get("teams", {}).keys()).duplicate()
	owners.sort()
	var imperial: int = int(state.get("imperial_owner", 0))
	if imperial > 0 and not owners.has(imperial):
		owners.append(imperial)
	if not owners.has(ECONOMY.PIRATE_OWNER):
		owners.append(ECONOMY.PIRATE_OWNER)
	var seed_value: int = int(state.get("map", {}).get("seed", 0))
	var signature: Array = [seed_value, owners]
	if signature == variant_signature:
		return
	variant_signature = signature
	faction_variants.clear()
	for kind in ["scout", "fighter", "ship", "miner"]:
		var count: int = variant_count(kind)
		var rng := RandomNumberGenerator.new()
		rng.seed = seed_value + 9137 + ["scout", "fighter", "ship", "miner"].find(kind) * 7919
		var available: Array[int] = []
		var assigned: Dictionary = {}
		for owner in owners:
			if available.is_empty():
				for index in range(count):
					available.append(index)
			var slot: int = rng.randi_range(0, available.size() - 1)
			assigned[int(owner)] = available[slot]
			available.remove_at(slot)
		faction_variants[kind] = assigned

func variant_for(kind: String, owner: int = 0) -> int:
	return int(faction_variants.get(kind, {}).get(local_variant_owner if owner == 0 else owner, DEFAULT_SPRITE_VARIANT))

func texture_variant(texture: Texture2D) -> int:
	return int(sprite_variants.get(texture, DEFAULT_SPRITE_VARIANT))

const AUTHORED_SPRITE_KINDS: Array[String] = ["science_ship", "fighter", "scout", "ship", "miner", "station", "shipyard", "pirate_base", "industry", "agriculture", "warehouse"]

static func has_authored_sprite(kind: String) -> bool:
	return kind in AUTHORED_SPRITE_KINDS

static func attachment_half_size(variant: String) -> float:
	return AUTHORED_ATTACHMENT_HALF_SIZE if has_authored_sprite(variant) else ATTACHMENT_HALF_SIZE

static func visual_scale(kind: String) -> float:
	match kind:
		"ship": return 0.5
		"wall_node": return 1.10
	return 1.0

static func sprite_heading_offset(kind: String) -> float:
	return -PI * 0.5 if has_authored_sprite(kind) else 0.0

# Canvas texture rectangles use the source image's top-down orientation,
# unlike the existing QuadMesh hull path. Authored noses point up in the
# source image; rotate UP onto the requested forward axis.
static func canvas_sprite_heading_offset(kind: String) -> float:
	return PI * 0.5 if has_authored_sprite(kind) else 0.0

# Nozzle positions in forward/lateral hull-local units, measured from
# the first diffuse atlas cells. Other hulls use their rear silhouette.
static func paired_nozzle(kind: String) -> Vector2:
	match kind:
		"fighter": return Vector2(-10.5, 4.0)
		"ship": return Vector2(-24.0, 8.0)
	return Vector2.ZERO

static func sprite_cell(atlas: Texture2D, columns: int, rows: int, variant: int = DEFAULT_SPRITE_VARIANT) -> Image:
	var source: Image = atlas.get_image()
	if source.is_compressed():
		source.decompress()
	var cell := Vector2i(source.get_width() / columns, source.get_height() / rows)
	var index: int = clampi(variant, 0, columns * rows - 1)
	var origin := Vector2i(index % columns, floori(float(index) / float(columns))) * cell
	return source.get_region(Rect2i(origin, cell))

# Preserve the rectangular drydock and its matching maps in the square
# instance pipeline. Pad, never stretch or independently rotate a map.
static func shipyard_image(source: Texture2D) -> Image:
	var image: Image = source.get_image()
	if image.is_compressed():
		image.decompress()
	image.convert(Image.FORMAT_RGBA8)
	var size: int = maxi(image.get_width(), image.get_height())
	var padded: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var offset: Vector2i = (Vector2i.ONE * size - image.get_size()) / 2
	padded.blit_rect(image, Rect2i(Vector2i.ZERO, image.get_size()), offset)
	return padded

static func sprite_image(kind: String, variant: int = DEFAULT_SPRITE_VARIANT) -> Image:
	if kind == "scout":
		return sprite_cell(SCOUT_SPRITE, SCOUT_GRID, SCOUT_GRID, variant)
	if kind == "fighter":
		return sprite_cell(FIGHTER_SPRITE, FIGHTER_GRID, FIGHTER_GRID, variant)
	if kind == "ship":
		return sprite_cell(FREIGHTER_SPRITE, FREIGHTER_GRID, FREIGHTER_GRID, variant)
	if kind == "miner":
		return sprite_cell(HARVESTER_SPRITE, HARVESTER_GRID, HARVESTER_GRID, variant)
	if kind == "station":
		return STATION_SPRITE.get_image()
	if kind == "pirate_base":
		return OUTPOST_SPRITE.get_image()
	if kind == "shipyard":
		return shipyard_image(SHIPYARD_SPRITE)
	if kind == "industry":
		return INDUSTRY_SPRITE.get_image()
	if kind == "agriculture":
		return AGRICULTURE_SPRITE.get_image()
	if kind == "warehouse":
		return WAREHOUSE_SPRITE.get_image()
	return SCIENCE_SPRITE.get_image()

func sprite_texture(kind: String, empire: Color, owner: int = 0) -> Texture2D:
	var variant: int = variant_for(kind, owner)
	var key: String = "%s:%s:%d" % [kind, empire.to_html(false), variant]
	if not sprite_textures.has(key):
		var image: Image = sprite_image(kind, variant)
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		var size := Vector2(image.get_size())
		var furnace_uv := Vector2(INDUSTRY_EMITTER.x, INDUSTRY_EMITTER.y)
		for y in range(image.get_height()):
			for x in range(image.get_width()):
				var c: Color = image.get_pixel(x, y)
				if c.a > 0.0:
					var value: float = maxf(c.r, maxf(c.g, c.b))
					var accent := Color(empire.r * value, empire.g * value, empire.b * value, c.a)
					# Recolor the authored decals, not neutral hull plating.
					# Authored trim is red except for the cyan Disruptor.
					var trim: bool = c.r > maxf(c.g, c.b) * 1.20 and c.r - minf(c.g, c.b) > 0.08 if kind != "science_ship" else minf(c.g, c.b) > c.r * 1.16 and maxf(c.g, c.b) - c.r > 0.07
					var furnace: bool = kind == "industry" and c.g > c.b + 0.08 and ((Vector2(x, y) + Vector2.ONE * 0.5) / size).distance_to(furnace_uv) < INDUSTRY_EMITTER.z
					if trim and not furnace:
						image.set_pixel(x, y, c.lerp(accent, 0.94))
		var texture: Texture2D = ImageTexture.create_from_image(image)
		sprite_textures[key] = texture
		sprite_kinds[texture] = kind
		sprite_variants[texture] = variant
	return sprite_textures[key]

func sprite_kind(texture: Texture2D) -> String:
	return str(sprite_kinds.get(texture, ""))

const FREIGHTER_OUTLINE: Array[Vector2] = [Vector2(23, 4), Vector2(19, 8), Vector2(-20, 8), Vector2(-20, -8), Vector2(19, -8), Vector2(23, -4)]
# Authored top-down silhouette and interior panel geometry in hull-local
# coordinates (forward, lateral). Freighter has five paired cargo rows.
const HULL_OUTLINES: Dictionary = {
	"ship": [Vector2(29, -6), Vector2(29, 6), Vector2(19, 11), Vector2(-15, 11), Vector2(-16, 16), Vector2(-28, 16), Vector2(-30, 9), Vector2(-30, -9), Vector2(-28, -16), Vector2(-16, -16), Vector2(-15, -11), Vector2(19, -11)],
	"construction_ship": [Vector2(22, -10), Vector2(12, -10), Vector2(12, -5), Vector2(-18, -10), Vector2(-24, -5), Vector2(-24, 5), Vector2(-18, 10), Vector2(12, 5), Vector2(12, 10), Vector2(22, 10), Vector2(16, 0)],
	"wall_node": [Vector2(14, -10), Vector2(14, 10), Vector2(5, 17), Vector2(-5, 17), Vector2(-14, 10), Vector2(-14, -10), Vector2(-5, -17), Vector2(5, -17)],
	"wall_segment": [Vector2(18, -4), Vector2(18, 4), Vector2(-18, 4), Vector2(-18, -4)],
	"defense_cannon": [Vector2(25, -8), Vector2(25, 8), Vector2(10, 8), Vector2(8, 20), Vector2(-15, 20), Vector2(-22, 10), Vector2(-22, -10), Vector2(-15, -20), Vector2(8, -20), Vector2(10, -8)],
	"resource_depot": [Vector2(22, -16), Vector2(28, -8), Vector2(28, 8), Vector2(22, 16), Vector2(-22, 16), Vector2(-28, 8), Vector2(-28, -8), Vector2(-22, -16)],
	"probe": [Vector2(8, 0), Vector2(3, 5), Vector2(-4, 5), Vector2(-7, 0), Vector2(-4, -5), Vector2(3, -5)],
	"railgun_ship": [Vector2(33, 0), Vector2(27, 3), Vector2(9, 3), Vector2(6, 9), Vector2(-12, 12), Vector2(-26, 9), Vector2(-30, 5), Vector2(-30, -5), Vector2(-26, -9), Vector2(-12, -12), Vector2(6, -9), Vector2(9, -3), Vector2(27, -3)],
	"scout": [Vector2(12, 0), Vector2(5, 3), Vector2(-1, 8), Vector2(-5, 11.5), Vector2(-3, 5), Vector2(-9, 1.5), Vector2(-10, 0), Vector2(-9, -1.5), Vector2(-3, -5), Vector2(-5, -11.5), Vector2(-1, -8), Vector2(5, -3)],
	"cruiser": [Vector2(25, 0), Vector2(19, 4), Vector2(13, 5), Vector2(6, 13), Vector2(-5, 13), Vector2(-9, 7), Vector2(-19, 7), Vector2(-25, 4), Vector2(-25, 0), Vector2(-25, -4), Vector2(-19, -7), Vector2(-9, -7), Vector2(-5, -13), Vector2(6, -13), Vector2(13, -5), Vector2(19, -4)],
	"destroyer": [Vector2(44, 0), Vector2(38, 7), Vector2(32, 7), Vector2(29, 18), Vector2(20, 20), Vector2(8, 16), Vector2(1, 10), Vector2(-12, 10), Vector2(-18, 23), Vector2(-32, 23), Vector2(-40, 17), Vector2(-40, 9), Vector2(-44, 6), Vector2(-44, 0), Vector2(-44, -6), Vector2(-40, -9), Vector2(-40, -17), Vector2(-32, -23), Vector2(-18, -23), Vector2(-12, -10), Vector2(1, -10), Vector2(8, -16), Vector2(20, -20), Vector2(29, -18), Vector2(32, -7), Vector2(38, -7)],
	"science_ship": [Vector2(14, 0), Vector2(12, 7), Vector2(7, 12), Vector2(0, 14), Vector2(-7, 12), Vector2(-12, 7), Vector2(-14, 0), Vector2(-12, -7), Vector2(-7, -12), Vector2(0, -14), Vector2(7, -12), Vector2(12, -7)],
	"fighter": [Vector2(10, 3), Vector2(5, 5), Vector2(3, 9), Vector2(5, 11), Vector2(-2, 14), Vector2(-7, 11), Vector2(-6, 5), Vector2(-11, 4), Vector2(-11, -4), Vector2(-6, -5), Vector2(-7, -11), Vector2(-2, -14), Vector2(5, -11), Vector2(3, -9), Vector2(5, -5), Vector2(10, -3)],
	"miner": [Vector2(9.7, 1.8), Vector2(5.5, 2.5), Vector2(1, 4.5), Vector2(-1, 7), Vector2(-6, 7), Vector2(-7.5, 4), Vector2(-9, 3), Vector2(-9, -3), Vector2(-7.5, -4), Vector2(-6, -7), Vector2(-1, -7), Vector2(1, -4.5), Vector2(5.5, -2.5), Vector2(9.7, -1.8), Vector2(5.5, -0.8), Vector2(5.5, 0.8)],
	"colony_ship": [Vector2(13, 0), Vector2(8, 3), Vector2(5, 3.5), Vector2(3, 6.5), Vector2(-5, 7), Vector2(-9, 4), Vector2(-11, 3), Vector2(-11, -3), Vector2(-9, -4), Vector2(-5, -7), Vector2(3, -6.5), Vector2(5, -3.5), Vector2(8, -3)]
}
const HULL_PANELS: Dictionary = {
	"construction_ship": [[Color("#d6ad6f"), [Vector2(17, -8), Vector2(9, -8), Vector2(-16, -5), Vector2(-16, 5), Vector2(9, 8), Vector2(17, 8), Vector2(8, 0)]]],
	"wall_node": [[Color("#24364b"), [Vector2(10, -8), Vector2(10, 8), Vector2(4, 13), Vector2(-4, 13), Vector2(-10, 8), Vector2(-10, -8), Vector2(-4, -13), Vector2(4, -13)]], [Color("#a4bacd"), [Vector2(12, -6), Vector2(7, -6), Vector2(7, 6), Vector2(12, 6)]], [Color("#a4bacd"), [Vector2(-12, -6), Vector2(-7, -6), Vector2(-7, 6), Vector2(-12, 6)]], [Color("#829bab"), [Vector2(-4, -15), Vector2(4, -15), Vector2(4, -8), Vector2(-4, -8)]], [Color("#829bab"), [Vector2(-4, 15), Vector2(4, 15), Vector2(4, 8), Vector2(-4, 8)]], [Color("#e8f5ff"), [Vector2(5, 0), Vector2(0, 5), Vector2(-5, 0), Vector2(0, -5)]]],
	"defense_cannon": [[Color("#b6c2cf"), [Vector2(22, -5), Vector2(22, 5), Vector2(-11, 5), Vector2(-11, -5)]], [Color("#745b3c"), [Vector2(5, -15), Vector2(5, 15), Vector2(-15, 15), Vector2(-15, -15)]]],
	"resource_depot": [[Color("#a2b5c9"), [Vector2(20, -12), Vector2(20, 12), Vector2(-20, 12), Vector2(-20, -12)]], [Color("#40546a"), [Vector2(12, -8), Vector2(12, 8), Vector2(-12, 8), Vector2(-12, -8)]]],
	"probe": [[Color("#9bd9dc"), [Vector2(6, 0), Vector2(1, 3), Vector2(-4, 0), Vector2(1, -3)]]],
	"railgun_ship": [[Color("#98b8d0"), [Vector2(31, 0), Vector2(8, 2), Vector2(-18, 3), Vector2(-18, -3), Vector2(8, -2)]], [Color("#384d63"), [Vector2(5, 7), Vector2(-12, 10), Vector2(-26, 7), Vector2(-26, -7), Vector2(-12, -10), Vector2(5, -7)]], [Color("#b5dfff"), [Vector2(27, 1), Vector2(3, 1), Vector2(3, -1), Vector2(27, -1)]]],
	"scout": [
		[Color("#a3b8c9"), [Vector2(11, 0), Vector2(3, 1.5), Vector2(-7, 1.5), Vector2(-8, 0), Vector2(-7, -1.5), Vector2(3, -1.5)]],
		[Color("#21364c"), [Vector2(5, 0), Vector2(1, 1.3), Vector2(-2, 1), Vector2(-2, -1), Vector2(1, -1.3)]],
		[Color("#556e87"), [Vector2(-1, 2), Vector2(-3, 4.5), Vector2(-7, 4.5), Vector2(-5, 2)]],
		[Color("#556e87"), [Vector2(-1, -2), Vector2(-3, -4.5), Vector2(-7, -4.5), Vector2(-5, -2)]],
		[Color("#9de6ff"), [Vector2(-9, 1.3), Vector2(-10, 1.3), Vector2(-10, -1.3), Vector2(-9, -1.3)]]
	],
	"cruiser": [
		[Color("#7189a2"), [Vector2(24, 0), Vector2(17, 3), Vector2(8, 4), Vector2(-19, 5), Vector2(-24, 0), Vector2(-19, -5), Vector2(8, -4), Vector2(17, -3)]],
		[Color("#b3c7da"), [Vector2(18, 0), Vector2(9, 2.8), Vector2(-13, 3.5), Vector2(-19, 0), Vector2(-13, -3.5), Vector2(9, -2.8)]],
		[Color("#21364c"), [Vector2(10, 0), Vector2(5, 2.1), Vector2(-1, 2.1), Vector2(-4, 0), Vector2(-1, -2.1), Vector2(5, -2.1)]],
		[Color("#394f65"), [Vector2(12, 5), Vector2(5, 12), Vector2(-4, 12), Vector2(-8, 6)]],
		[Color("#394f65"), [Vector2(12, -5), Vector2(5, -12), Vector2(-4, -12), Vector2(-8, -6)]],
		[Color("#a9bed1"), [Vector2(8, 7), Vector2(4, 10), Vector2(-2, 10), Vector2(0, 7)]],
		[Color("#a9bed1"), [Vector2(8, -7), Vector2(4, -10), Vector2(-2, -10), Vector2(0, -7)]],
		[Color("#bfd0df"), [Vector2(17, 2), Vector2(20, 2), Vector2(20, 3.5), Vector2(17, 3.5)]],
		[Color("#bfd0df"), [Vector2(17, -2), Vector2(20, -2), Vector2(20, -3.5), Vector2(17, -3.5)]],
		[Color("#21364c"), [Vector2(-10, 3.8), Vector2(-18, 3.8), Vector2(-21, 5.5), Vector2(-10, 5.5)]],
		[Color("#21364c"), [Vector2(-10, -3.8), Vector2(-18, -3.8), Vector2(-21, -5.5), Vector2(-10, -5.5)]],
		[Color("#9de6ff"), [Vector2(-22, 1.8), Vector2(-25, 1.8), Vector2(-25, 3.6), Vector2(-22, 3.6)]],
		[Color("#9de6ff"), [Vector2(-22, -1.8), Vector2(-25, -1.8), Vector2(-25, -3.6), Vector2(-22, -3.6)]]
	],
	"destroyer": [
		[Color("#60758c"), [Vector2(43, 0), Vector2(33, 5), Vector2(20, 8), Vector2(-33, 7), Vector2(-43, 0), Vector2(-33, -7), Vector2(20, -8), Vector2(33, -5)]],
		[Color("#b7c9db"), [Vector2(36, 0), Vector2(21, 4), Vector2(-13, 5), Vector2(-28, 0), Vector2(-13, -5), Vector2(21, -4)]],
		[Color("#203247"), [Vector2(15, 0), Vector2(8, 3.5), Vector2(-2, 3.5), Vector2(-7, 0), Vector2(-2, -3.5), Vector2(8, -3.5)]],
		[Color("#4b637a"), [Vector2(-9, 0), Vector2(-15, 5), Vector2(-28, 4), Vector2(-34, 0), Vector2(-28, -4), Vector2(-15, -5)]],
		[Color("#9de6ff"), [Vector2(-41, 4), Vector2(-44, 4), Vector2(-44, -4), Vector2(-41, -4)]],
		[Color("#394f65"), [Vector2(32, 8), Vector2(28, 17), Vector2(20, 19), Vector2(9, 15), Vector2(3, 9)]],
		[Color("#394f65"), [Vector2(32, -8), Vector2(28, -17), Vector2(20, -19), Vector2(9, -15), Vector2(3, -9)]],
		[Color("#a9bed1"), [Vector2(28, 9), Vector2(25, 15), Vector2(20, 16), Vector2(13, 13), Vector2(10, 9)]],
		[Color("#a9bed1"), [Vector2(28, -9), Vector2(25, -15), Vector2(20, -16), Vector2(13, -13), Vector2(10, -9)]],
		[Color("#bfd0df"), [Vector2(28, 11), Vector2(31, 11), Vector2(30, 14), Vector2(27, 14)]],
		[Color("#bfd0df"), [Vector2(28, -11), Vector2(31, -11), Vector2(30, -14), Vector2(27, -14)]],
		[Color("#bfd0df"), [Vector2(17, 15), Vector2(22, 15), Vector2(22, 17), Vector2(17, 17)]],
		[Color("#bfd0df"), [Vector2(17, -15), Vector2(22, -15), Vector2(22, -17), Vector2(17, -17)]],
		[Color("#263c52"), [Vector2(14, 6), Vector2(6, 6), Vector2(3, 9), Vector2(12, 9)]],
		[Color("#263c52"), [Vector2(14, -6), Vector2(6, -6), Vector2(3, -9), Vector2(12, -9)]],
		[Color("#7189a2"), [Vector2(-13, 9), Vector2(-19, 22), Vector2(-31, 22), Vector2(-39, 16), Vector2(-39, 9)]],
		[Color("#7189a2"), [Vector2(-13, -9), Vector2(-19, -22), Vector2(-31, -22), Vector2(-39, -16), Vector2(-39, -9)]],
		[Color("#a9bed1"), [Vector2(-18, 10), Vector2(-21, 19), Vector2(-30, 19), Vector2(-35, 15), Vector2(-32, 10)]],
		[Color("#a9bed1"), [Vector2(-18, -10), Vector2(-21, -19), Vector2(-30, -19), Vector2(-35, -15), Vector2(-32, -10)]],
		[Color("#24384d"), [Vector2(-23, 12), Vector2(-24, 17), Vector2(-30, 17), Vector2(-32, 13)]],
		[Color("#24384d"), [Vector2(-23, -12), Vector2(-24, -17), Vector2(-30, -17), Vector2(-32, -13)]],
		[Color("#9de6ff"), [Vector2(-36, 10), Vector2(-40, 10), Vector2(-40, 15), Vector2(-36, 15)]],
		[Color("#9de6ff"), [Vector2(-36, -10), Vector2(-40, -10), Vector2(-40, -15), Vector2(-36, -15)]],
		[Color("#8ea7bd"), [Vector2(-3, 6), Vector2(-9, 6), Vector2(-12, 8), Vector2(-3, 8)]],
		[Color("#8ea7bd"), [Vector2(-3, -6), Vector2(-9, -6), Vector2(-12, -8), Vector2(-3, -8)]]
	],
	"science_ship": [[Color("#7e9eb9"), [Vector2(12, 0), Vector2(8, 8), Vector2(0, 12), Vector2(-8, 8), Vector2(-12, 0), Vector2(-8, -8), Vector2(0, -12), Vector2(8, -8)]], [Color("#23374d"), [Vector2(7, 0), Vector2(5, 5), Vector2(0, 7), Vector2(-5, 5), Vector2(-7, 0), Vector2(-5, -5), Vector2(0, -7), Vector2(5, -5)]]],
	"fighter": [
		[Color("#6b493e"), [Vector2(2.5, 3), Vector2(-3, 8), Vector2(-7, 7.5), Vector2(-5, 3)]],
		[Color("#6b493e"), [Vector2(2.5, -3), Vector2(-3, -8), Vector2(-7, -7.5), Vector2(-5, -3)]],
		[Color("#ffcb9f"), [Vector2(11, 0), Vector2(5, 1.4), Vector2(-4, 1.5), Vector2(-7, 0), Vector2(-4, -1.5), Vector2(5, -1.4)]],
		[Color("#203b52"), [Vector2(6, 0), Vector2(2, 1.7), Vector2(-1, 1.2), Vector2(-1, -1.2), Vector2(2, -1.7)]],
		[Color("#e4a26f"), [Vector2(-3, 6), Vector2(-4.8, 7), Vector2(-6, 6), Vector2(-5, 4.5)]],
		[Color("#e4a26f"), [Vector2(-3, -6), Vector2(-4.8, -7), Vector2(-6, -6), Vector2(-5, -4.5)]],
		[Color("#263746"), [Vector2(-7, 2.2), Vector2(-10, 2.2), Vector2(-10, 0.4), Vector2(-7, 0.4)]],
		[Color("#263746"), [Vector2(-7, -2.2), Vector2(-10, -2.2), Vector2(-10, -0.4), Vector2(-7, -0.4)]],
		[Color("#a0eaff"), [Vector2(-9.3, 2), Vector2(-10, 2), Vector2(-10, 0.7), Vector2(-9.3, 0.7)]],
		[Color("#a0eaff"), [Vector2(-9.3, -2), Vector2(-10, -2), Vector2(-10, -0.7), Vector2(-9.3, -0.7)]]
	],
	"miner": [
		[Color("#66753e"), [Vector2(3, 6), Vector2(-4, 6), Vector2(-7, 3), Vector2(-3, 3), Vector2(2, 3)]],
		[Color("#66753e"), [Vector2(3, -6), Vector2(-4, -6), Vector2(-7, -3), Vector2(-3, -3), Vector2(2, -3)]],
		[Color("#dfe6ba"), [Vector2(4, 0), Vector2(2, 3), Vector2(-2, 3), Vector2(-4, 0), Vector2(-2, -3), Vector2(2, -3)]],
		[Color("#203b52"), [Vector2(3, 0), Vector2(1, 1.7), Vector2(-1, 1.7), Vector2(-1, -1.7), Vector2(1, -1.7)]],
		[Color("#344435"), [Vector2(-3, 5.5), Vector2(-5.5, 5.2), Vector2(-6, 3.4), Vector2(-3, 3.4)]],
		[Color("#344435"), [Vector2(-3, -5.5), Vector2(-5.5, -5.2), Vector2(-6, -3.4), Vector2(-3, -3.4)]],
		[Color("#b0f4a8"), [Vector2(9.5, 4.6), Vector2(7, 4.6), Vector2(7, 2.9), Vector2(9.5, 2.9)]],
		[Color("#b0f4a8"), [Vector2(9.5, -4.6), Vector2(7, -4.6), Vector2(7, -2.9), Vector2(9.5, -2.9)]],
		[Color("#9de6ff"), [Vector2(-7, 2.5), Vector2(-8, 2.5), Vector2(-8, -2.5), Vector2(-7, -2.5)]]
	],
	"colony_ship": [
		[Color("#695a88"), [Vector2(3, 6.5), Vector2(-5, 7), Vector2(-8, 4), Vector2(-4, 3), Vector2(3, 3)]],
		[Color("#695a88"), [Vector2(3, -6.5), Vector2(-5, -7), Vector2(-8, -4), Vector2(-4, -3), Vector2(3, -3)]],
		[Color("#e0d5f5"), [Vector2(12, 0), Vector2(7, 2.4), Vector2(-7, 2.4), Vector2(-9, 0), Vector2(-7, -2.4), Vector2(7, -2.4)]],
		[Color("#35465f"), [Vector2(9, 0), Vector2(5, 1.6), Vector2(3, 1.3), Vector2(3, -1.3), Vector2(5, -1.6)]],
		[Color("#35465f"), [Vector2(2, 5.7), Vector2(-1, 5.7), Vector2(-1, 3.8), Vector2(2, 3.8)]],
		[Color("#35465f"), [Vector2(-2, 5.8), Vector2(-5, 5.8), Vector2(-5, 3.8), Vector2(-2, 3.8)]],
		[Color("#35465f"), [Vector2(2, -5.7), Vector2(-1, -5.7), Vector2(-1, -3.8), Vector2(2, -3.8)]],
		[Color("#35465f"), [Vector2(-2, -5.8), Vector2(-5, -5.8), Vector2(-5, -3.8), Vector2(-2, -3.8)]],
		[Color("#a9e5f2"), [Vector2(1.6, 5.3), Vector2(-0.6, 5.3), Vector2(-0.6, 4.5), Vector2(1.6, 4.5)]],
		[Color("#a9e5f2"), [Vector2(-2.4, 5.3), Vector2(-4.6, 5.3), Vector2(-4.6, 4.5), Vector2(-2.4, 4.5)]],
		[Color("#a9e5f2"), [Vector2(1.6, -5.3), Vector2(-0.6, -5.3), Vector2(-0.6, -4.5), Vector2(1.6, -4.5)]],
		[Color("#a9e5f2"), [Vector2(-2.4, -5.3), Vector2(-4.6, -5.3), Vector2(-4.6, -4.5), Vector2(-2.4, -4.5)]],
		[Color("#293b54"), [Vector2(-7, 2.8), Vector2(-11, 2.8), Vector2(-11, -2.8), Vector2(-7, -2.8)]],
		[Color("#9de6ff"), [Vector2(-10, 2), Vector2(-11, 2), Vector2(-11, -2), Vector2(-10, -2)]]
	]
}

var production_icons: Dictionary = {}
var hull_textures: Dictionary = {}
var shield_textures: Dictionary = {}
var selection_portrait_icons: Dictionary = {}
var construction_outlines: Dictionary = {}

func ship_flag_offset(kind: String) -> float:
	# Forward-axis coordinates; freighter cargo bays end at -17.
	if kind == "ship":
		return -23.0
	if kind == "fighter":
		return -7.0
	if kind == "science_ship":
		return -10.0
	var rear: float = 0.0
	for vertex in HULL_OUTLINES.get(kind, []):
		rear = minf(rear, (vertex as Vector2).x)
	return rear * 0.70

static func harvester_bay_center(index: int) -> Vector2:
	return Vector2(-4.0, -5.5 if index == 0 else 5.5)

func freighter_bay_center(index: int) -> Vector2:
	return Vector2(14.0 - float(floori(float(index) / 2.0)) * 7.0, -3.5 if index % 2 == 0 else 3.5)

func freighter_bay_vertices(index: int) -> Array:
	var center: Vector2 = freighter_bay_center(index)
	return [center + Vector2(3, 3), center + Vector2(-3, 3), center + Vector2(-3, -3), center + Vector2(3, -3)]

func portrait_points(vertices: Array, factor: float = 1.0) -> String:
	var coordinates: PackedStringArray = []
	for vertex in vertices:
		var v: Vector2 = vertex
		coordinates.append("%.2f,%.2f" % [32.0 + v.y * 1.85 * factor, 32.0 - v.x * 1.85 * factor])
	return " ".join(coordinates)

func ui_radius(kind: String) -> float:
	if kind == "pirate_base":
		return 30.0
	return float({"ship": 32.0, "cruiser": 27.0, "destroyer": 46.0, "railgun_ship": 33.0, "warp_gate": 44.0}.get(kind, 15.0))

func portrait_scale(kind: String) -> float:
	return float({"ship": 0.6, "cruiser": 0.52, "destroyer": 0.30, "railgun_ship": 0.42}.get(kind, 1.0))

func texture_half_size(kind: String) -> float:
	if kind == "scout":
		return 12.5
	if kind == "fighter":
		return 15.0
	if kind == "science_ship":
		return 18.0
	if kind == "ship":
		return 32.0
	if kind == "miner":
		return 10.0
	return 50.0 if kind == "destroyer" else 40.0

func production_icon(kind: String, tint: Color, pixels: int = 64, owner: int = 0) -> Texture2D:
	if has_authored_sprite(kind):
		return sprite_texture(kind, tint, owner)
	var key: String = "%s:%s:%d" % [kind, tint.to_html(false), pixels]
	if not production_icons.has(key):
		var portrait_factor: float = portrait_scale(kind)
		var outline: String = portrait_points(HULL_OUTLINES.get(kind, FREIGHTER_OUTLINE), portrait_factor)
		var art: String = '<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64"><g transform="translate(32 32) scale(1.13) translate(-32 -32)">'
		art += '<polygon points="%s" fill="#18283c" stroke="#%s" stroke-width="1.8" stroke-linejoin="round"/>' % [outline, tint.lightened(0.35).to_html(false)]
		for panel in HULL_PANELS.get(kind, []):
			var color: Color = panel_color(tint, panel[0])
			art += '<polygon points="%s" fill="#%s"/>' % [portrait_points(panel[1], portrait_factor), color.lightened(0.12).to_html(false)]
		if kind == "ship":
			for bay in range(ECONOMY.FREIGHTER_BAY_COUNT):
				art += '<polygon points="%s" fill="#32465c" stroke="#9bb6cb" stroke-width="0.8"/>' % portrait_points(freighter_bay_vertices(bay), 0.6)
		art += '<polygon points="%s" fill="none" stroke="#%s" stroke-width="1.25" stroke-linejoin="round"/></g></svg>' % [outline, tint.lightened(0.50).to_html(false)]
		var image := Image.new()
		image.load_svg_from_string(art, float(pixels) / 64.0)
		production_icons[key] = ImageTexture.create_from_image(image)
	return production_icons[key]

func selection_portrait_icon(kind: String, owner: int = 0) -> Texture2D:
	var variant: int = variant_for(kind, owner)
	var key: String = "%s:%d" % [kind, variant]
	if has_authored_sprite(kind) and not selection_portrait_icons.has(key):
		# Preserve the existing health-tinted portrait contract using the new art.
		var source: Image = sprite_image(kind, variant)
		if source.is_compressed():
			source.decompress()
		var image := Image.create(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
		for y in range(source.get_height()):
			for x in range(source.get_width()):
				var pixel: Color = source.get_pixel(x, y)
				if pixel.a <= 0.0:
					continue
				var edge: bool = _sprite_alpha_edge(source, x, y)
				var alpha: float = pixel.a if edge else pixel.a * lerpf(0.18, 0.80, pixel.get_luminance())
				image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
		selection_portrait_icons[key] = ImageTexture.create_from_image(image)
	if not selection_portrait_icons.has(key):
		# White wireframe art is tinted at runtime by current health, without
		# recreating textures as combat snapshots arrive.
		var art: String = '<svg xmlns="http://www.w3.org/2000/svg" width="128" height="128" viewBox="0 0 64 64"><g fill="none" stroke="#ffffff" stroke-width="1.25" stroke-linecap="round" stroke-linejoin="round">'
		if kind == "station":
			art += '<circle cx="32" cy="32" r="25"/><circle cx="32" cy="32" r="19"/><circle cx="32" cy="32" r="9"/>'
			for slot in range(3):
				art += '<g transform="rotate(%d 32 32)"><path d="M28 23V13H36V23M27 7V3H37V7"/></g>' % (120 * slot)
			for segment in range(12):
				art += '<path transform="rotate(%d 32 32)" d="M32 7V13" stroke-width="0.7"/>' % (30 * segment)
		elif kind == "warp_gate":
			art += '<circle cx="32" cy="32" r="27"/><circle cx="32" cy="32" r="20"/><circle cx="32" cy="32" r="14"/><path d="M32 5V12M32 52V59M5 32H12M52 32H59M13 13L18 18M46 46L51 51M13 51L18 46M46 18L51 13"/>'
		elif kind == "shipyard":
			# Open berth, paired gantries and cross braces match the map art.
			art += '<path d="M12 5L7 10V54L12 59H22L25 51V13L22 5ZM52 5L57 10V54L52 59H42L39 51V13L42 5ZM22 8H42M22 56H42M22 13H42M22 51H42"/>'
			for y in [19, 32, 45]:
				art += '<rect x="10" y="%d" width="11" height="7"/><rect x="43" y="%d" width="11" height="7"/>' % [y - 3, y - 3]
		elif kind in ["planet", "pds"]:
			art += '<circle cx="32" cy="32" r="25"/><ellipse cx="32" cy="32" rx="11" ry="25" stroke-width="0.8"/><path d="M12 17Q32 26 52 17M7 32H57M12 47Q32 38 52 47" stroke-width="0.8"/>'
			if kind == "pds":
				art += '<circle cx="32" cy="32" r="28"/><path d="M32 1V7M32 57V63M1 32H7M57 32H63"/>'
		else:
			art += '<polygon points="%s"/>' % portrait_points(HULL_OUTLINES.get(kind, FREIGHTER_OUTLINE), portrait_scale(kind))
			for panel in HULL_PANELS.get(kind, []):
				art += '<polygon points="%s" stroke-width="0.55" opacity="0.68"/>' % portrait_points(panel[1], portrait_scale(kind))
			if kind == "ship":
				for bay in range(ECONOMY.FREIGHTER_BAY_COUNT):
					art += '<polygon points="%s" stroke-width="0.7"/>' % portrait_points(freighter_bay_vertices(bay), 0.6)
		var image := Image.new()
		image.load_svg_from_string(art + '</g></svg>')
		selection_portrait_icons[key] = ImageTexture.create_from_image(image)
	return selection_portrait_icons[key]

func hull_texture(kind: String, empire: Color, detailed: bool, owner: int = 0) -> Texture2D:
	if has_authored_sprite(kind):
		return sprite_texture(kind, empire, owner)
	var key: String = "%s:%s:%s" % [kind, empire.to_html(false), str(detailed)]
	if not hull_textures.has(key):
		var vertices: Array = HULL_OUTLINES.get(kind, FREIGHTER_OUTLINE if kind == "ship" else [Vector2(9, 0), Vector2(-6, 5), Vector2(-3, 0), Vector2(-6, -5)])
		var outline: String = hull_svg_points(vertices)
		var half: float = texture_half_size(kind)
		var art: String = '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="%s %s %s %s">' % [-half, -half, half * 2.0, half * 2.0]
		art += '<polygon points="%s" fill="#%s"/>' % [outline, empire.lightened(0.35).to_html(false)]
		if detailed and kind not in ["ship", "science_ship"]:
			for panel in HULL_PANELS.get(kind, []):
				art += '<polygon points="%s" fill="#%s"/>' % [hull_svg_points(panel[1]), panel_color(empire, panel[0]).to_html(false)]
		if detailed and kind == "wall_node":
			art += '<circle cx="0" cy="0" r="5" fill="#123f68" stroke="#7cdeff" stroke-width="1.2"/><circle cx="0" cy="0" r="2.6" fill="#d9f9ff"/><path d="M-10 -2H-7M7 -2H10M-10 2H-7M7 2H10" stroke="#6bd7ff" stroke-width="0.9"/>'
		art += '<polygon points="%s" fill="none" stroke="#08111b" stroke-width="2.5" stroke-linejoin="round"/>' % outline
		art += '<polygon points="%s" fill="none" stroke="#%s" stroke-width="1" stroke-linejoin="round"/></svg>' % [outline, empire.lightened(0.2).to_html(false)]
		var image := Image.new()
		image.load_svg_from_string(art)
		hull_textures[key] = ImageTexture.create_from_image(image)
	return hull_textures[key]

static func _sprite_alpha_edge(source: Image, x: int, y: int) -> bool:
	return x == 0 or y == 0 or x == source.get_width() - 1 or y == source.get_height() - 1 or \
		minf(minf(source.get_pixel(x - 1, y).a, source.get_pixel(x + 1, y).a), minf(source.get_pixel(x, y - 1).a, source.get_pixel(x, y + 1).a)) < 0.5

func construction_outline(kind: String, owner: int) -> Texture2D:
	var variant: int = variant_for(kind, owner)
	var key: String = "%s:%d" % [kind, variant]
	if not construction_outlines.has(key):
		var source: Image = sprite_image(kind, variant)
		if source.is_compressed():
			source.decompress()
		var image := Image.create_empty(source.get_width(), source.get_height(), false, Image.FORMAT_RGBA8)
		for y in range(source.get_height()):
			for x in range(source.get_width()):
				var alpha: float = source.get_pixel(x, y).a
				if alpha >= 0.5 and _sprite_alpha_edge(source, x, y):
					image.set_pixel(x, y, Color(1.0, 1.0, 1.0, alpha))
		construction_outlines[key] = ImageTexture.create_from_image(image)
	return construction_outlines[key]

# Fixed 96px source grid plus 12px margin on every side. Cache once per
# actual art variant; faction recolors preserve alpha. Red stores distance
# falloff, green stores the original hull alpha (no glow over armor).
const SHIELD_MASK_SIZE: int = 96
const SHIELD_MASK_PAD: int = 12

func shield_texture(kind: String, source: Texture2D) -> Texture2D:
	var key: String = "%s:%d" % [kind, texture_variant(source)]
	if not shield_textures.has(key):
		var image: Image = source.get_image()
		if image.is_compressed():
			image.decompress()
		image.convert(Image.FORMAT_RGBA8)
		image.resize(SHIELD_MASK_SIZE, SHIELD_MASK_SIZE, Image.INTERPOLATE_BILINEAR)
		var side: int = SHIELD_MASK_SIZE + SHIELD_MASK_PAD * 2
		var distance := PackedFloat32Array()
		distance.resize(side * side)
		distance.fill(float(SHIELD_MASK_PAD))
		var alpha := PackedFloat32Array()
		alpha.resize(side * side)
		for y in range(SHIELD_MASK_SIZE):
			for x in range(SHIELD_MASK_SIZE):
				var index: int = (y + SHIELD_MASK_PAD) * side + x + SHIELD_MASK_PAD
				alpha[index] = image.get_pixel(x, y).a
				if alpha[index] > 0.25:
					distance[index] = 0.0
		# Two chamfer passes approximate Euclidean distance in O(pixel count).
		for y in range(1, side):
			for x in range(1, side - 1):
				var index: int = y * side + x
				distance[index] = minf(distance[index], minf(distance[index - 1] + 1.0, distance[index - side] + 1.0))
				distance[index] = minf(distance[index], minf(distance[index - side - 1] + 1.4142, distance[index - side + 1] + 1.4142))
		for y in range(side - 2, -1, -1):
			for x in range(side - 2, 0, -1):
				var index: int = y * side + x
				distance[index] = minf(distance[index], minf(distance[index + 1] + 1.0, distance[index + side] + 1.0))
				distance[index] = minf(distance[index], minf(distance[index + side - 1] + 1.4142, distance[index + side + 1] + 1.4142))
		var mask := Image.create(side, side, false, Image.FORMAT_RGBA8)
		for y in range(side):
			for x in range(side):
				var index: int = y * side + x
				mask.set_pixel(x, y, Color(1.0 - clampf(distance[index] / float(SHIELD_MASK_PAD), 0.0, 1.0), alpha[index], 0.0, 1.0))
		shield_textures[key] = ImageTexture.create_from_image(mask)
	return shield_textures[key]

static func shield_extent_multiplier() -> float:
	return float(SHIELD_MASK_SIZE + SHIELD_MASK_PAD * 2) / float(SHIELD_MASK_SIZE)

func hull_svg_points(vertices: Array) -> String:
	var coordinates: PackedStringArray = []
	for vertex in vertices:
		coordinates.append("%.2f,%.2f" % [vertex.x, vertex.y])
	return " ".join(coordinates)

func panel_color(empire: Color, original: Color) -> Color:
	# Use the original value contrast as a shading template, not its class
	# hue; keep the dark cockpit and bright lights readable on every color.
	var value: float = original.get_luminance()
	return empire.darkened(0.72).lerp(empire.lightened(0.75), clampf(value, 0.0, 1.0))

func polygon(origin: Vector2, forward: Vector2, lateral: Vector2, vertices: Array) -> PackedVector2Array:
	var result := PackedVector2Array()
	for vertex in vertices:
		result.append(origin + forward * vertex.x + lateral * vertex.y)
	return result

func is_shield_texture(texture: Texture2D) -> bool:
	return shield_textures.values().has(texture)
