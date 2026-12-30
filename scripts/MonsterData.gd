class_name MonsterData
extends RefCounted

# 11 Evolution Tiers (Suika / Veggies Fall style progression)
# Radii are tuned for a 570px wide container on a 720x1280 mobile portrait screen.
const TIER_COUNT: int = 11
const MAX_SPAWN_TIER: int = 4 # Dropper spawns Tiers 0..4 (first 5 monsters)

const TIER_RADII: Array[float] = [
	26.0,  # Tier 0: Tiny (Dewdrop)
	35.0,  # Tier 1: Small (Pinko)
	45.0,  # Tier 2: Sprout (Dozer)
	56.0,  # Tier 3: Medium-Small (Tri-Sprout)
	68.0,  # Tier 4: Medium (Plumkin) - max dropper spawn
	82.0,  # Tier 5: Plump (Tealio)
	98.0,  # Tier 6: Chubby (Archy)
	116.0, # Tier 7: Big (Goggles)
	136.0, # Tier 8: Huge (Bloop)
	158.0, # Tier 9: Giant (Octo-Horn)
	182.0  # Tier 10: Mega Boss (Mega Chomper)
]

const TIER_SCORES: Array[int] = [
	2, 4, 8, 16, 32, 64, 128, 256, 512, 1024, 2500
]

const TIER_MASSES: Array[float] = [
	1.0, 1.5, 2.2, 3.0, 4.2, 5.6, 7.5, 10.0, 13.5, 18.0, 24.0
]

# Selectable Monster Packs using all 40 monster assets!
const PACKS: Array[Dictionary] = [
	{
		"name": "Classic Squad",
		"ids": [1, 3, 18, 16, 22, 20, 30, 6, 19, 4, 40],
		"names": [
			"Dewdrop", "Pinko", "Dozer", "Tri-Sprout", "Plumkin",
			"Tealio", "Archy", "Goggles", "Bloop", "Octo-Horn", "Mega Chomper"
		],
		"colors": [
			Color("#29b6f6"), Color("#f06292"), Color("#ffca28"), Color("#26c6da"),
			Color("#ad1457"), Color("#00acc1"), Color("#ba68c8"), Color("#9ccc65"),
			Color("#3949ab"), Color("#ff9800"), Color("#e64a19")
		]
	},
	{
		"name": "Horned Crew",
		"ids": [8, 2, 13, 25, 12, 24, 32, 33, 37, 39, 10],
		"names": [
			"Pebble", "Sproutling", "Mossy", "Bun-Bun", "Choco-Jaw",
			"Spikey", "Grimmy", "Tusk", "Fuzzball", "Cloudy", "Cater-Boss"
		],
		"colors": [
			Color("#d7ccc8"), Color("#8bc34a"), Color("#cddc39"), Color("#d32f2f"),
			Color("#8d6e63"), Color("#ff7043"), Color("#26a69a"), Color("#7e57c2"),
			Color("#ec407a"), Color("#42a5f5"), Color("#ab47bc")
		]
	},
	{
		"name": "Wacky Mutants",
		"ids": [5, 7, 11, 21, 26, 27, 28, 34, 38, 15, 9],
		"names": [
			"Froggo", "Egghead", "Beanie", "Tallboy", "Jell-O",
			"Puddle", "Slimey", "Wideload", "Squish", "Wingnut", "Giga-Crab"
		],
		"colors": [
			Color("#9575cd"), Color("#ef5350"), Color("#66bb6a"), Color("#ffa726"),
			Color("#29b6f6"), Color("#ab47bc"), Color("#26c6da"), Color("#ffca28"),
			Color("#ec407a"), Color("#7e57c2"), Color("#ef5350")
		]
	}
]

# Exact non-transparent pixel bounding boxes inside each 480x480 PNG:
# [width, height, center_x, center_y]
const PNG_METRICS: Dictionary = {
	1: [276.0, 240.0, 239.5, 239.5],
	2: [190.0, 262.0, 239.5, 229.5],
	3: [244.0, 258.0, 239.5, 229.5],
	4: [290.0, 282.0, 239.5, 219.5],
	5: [306.0, 204.0, 239.5, 259.5],
	6: [284.0, 244.0, 239.5, 239.5],
	7: [203.0, 282.0, 239.0, 219.5],
	8: [262.0, 222.0, 239.5, 249.5],
	9: [428.0, 225.0, 239.5, 239.0],
	10: [302.0, 269.0, 239.5, 219.0],
	11: [212.0, 300.0, 239.5, 199.5],
	12: [286.0, 292.0, 239.5, 208.5],
	13: [250.0, 281.0, 239.5, 211.0],
	14: [308.0, 226.0, 239.5, 239.5],
	15: [412.0, 279.0, 239.5, 268.0],
	16: [236.0, 280.0, 239.5, 212.5],
	17: [410.0, 216.0, 239.5, 255.5],
	18: [270.0, 249.0, 239.5, 240.0],
	19: [294.0, 272.0, 239.5, 227.5],
	20: [274.0, 272.0, 239.5, 227.5],
	21: [256.0, 306.0, 239.5, 209.5],
	22: [272.0, 264.0, 239.5, 231.5],
	23: [342.0, 210.0, 239.5, 259.5],
	24: [278.0, 305.0, 239.5, 211.0],
	25: [258.0, 258.0, 239.5, 257.5],
	26: [230.0, 300.0, 239.5, 239.5],
	27: [300.0, 226.0, 239.5, 270.5],
	28: [301.0, 227.0, 239.0, 270.0],
	29: [366.0, 234.0, 239.5, 266.5],
	30: [270.0, 258.0, 239.5, 255.5],
	31: [356.0, 261.0, 239.5, 259.0],
	32: [280.0, 309.0, 239.5, 229.0],
	33: [260.0, 300.0, 239.5, 229.5],
	34: [341.0, 236.0, 239.0, 260.5],
	35: [194.0, 318.0, 239.5, 219.5],
	36: [202.0, 314.0, 239.5, 220.5],
	37: [244.0, 302.0, 239.5, 229.5],
	38: [312.0, 234.0, 239.5, 269.5],
	39: [311.0, 268.0, 239.0, 245.5],
	40: [287.0, 286.0, 239.0, 235.5]
}

static var _texture_cache: Dictionary = {}
static var _tier_shape_cache: Array[CircleShape2D] = []
static var _shared_phys_mat: PhysicsMaterial = null
static var _font_regular: Font = null
static var _font_italic: Font = null

static func preload_pack_textures(pack_idx: int = 0) -> void:
	var p: Dictionary = PACKS[clampi(pack_idx, 0, PACKS.size() - 1)]
	var ids: Array = p["ids"]
	for id in ids:
		get_texture(int(id))

static func get_tier_shape(tier: int) -> CircleShape2D:
	if _tier_shape_cache.is_empty():
		for t in range(TIER_COUNT):
			var c := CircleShape2D.new()
			c.radius = TIER_RADII[t]
			_tier_shape_cache.append(c)
	return _tier_shape_cache[clampi(tier, 0, _tier_shape_cache.size() - 1)]

static func get_monster_physics_material() -> PhysicsMaterial:
	if _shared_phys_mat == null:
		_shared_phys_mat = PhysicsMaterial.new()
		_shared_phys_mat.bounce = 0.12
		_shared_phys_mat.friction = 0.65
	return _shared_phys_mat

static func get_monster_id(tier: int, pack_idx: int = 0) -> int:
	var p: Dictionary = PACKS[ clampi(pack_idx, 0, PACKS.size() - 1) ]
	var ids: Array = p["ids"]
	return ids[ clampi(tier, 0, ids.size() - 1) ]

static func get_monster_name(tier: int, pack_idx: int = 0) -> String:
	var p: Dictionary = PACKS[ clampi(pack_idx, 0, PACKS.size() - 1) ]
	var names: Array = p["names"]
	return names[ clampi(tier, 0, names.size() - 1) ]

static func get_monster_color(tier: int, pack_idx: int = 0) -> Color:
	var p: Dictionary = PACKS[ clampi(pack_idx, 0, PACKS.size() - 1) ]
	var colors: Array = p["colors"]
	return colors[ clampi(tier, 0, colors.size() - 1) ]

static func get_texture(monster_id: int) -> Texture2D:
	if _texture_cache.has(monster_id):
		return _texture_cache[monster_id]
	var res_path := "res://assets/monsters/%d.png" % monster_id
	var tex: Texture2D = null
	if ResourceLoader.exists(res_path):
		tex = load(res_path) as Texture2D
	if tex == null:
		var img := Image.new()
		var abs_path := ProjectSettings.globalize_path(res_path)
		if img.load(abs_path) == OK:
			tex = ImageTexture.create_from_image(img)
	if tex != null:
		_texture_cache[monster_id] = tex
	return tex

static func get_monster_radii(monster_id: int, base_radius: float) -> Vector2:
	var m: Array = PNG_METRICS.get(monster_id, [276.0, 276.0, 240.0, 240.0])
	var bw: float = m[0]
	var bh: float = m[1]
	var aspect: float = clampf(bw / maxf(bh, 1.0), 0.72, 1.38)
	var rx: float = base_radius * sqrt(aspect)
	var ry: float = base_radius / sqrt(aspect)
	return Vector2(rx, ry)

static func get_sprite_transform_for_radius(monster_id: int, target_radius: float) -> Dictionary:
	var m: Array = PNG_METRICS.get(monster_id, [276.0, 276.0, 240.0, 240.0])
	var bw: float = m[0]
	var bh: float = m[1]
	var cx: float = m[2]
	var cy: float = m[3]
	# Average body diameter fits the collision circle snugly so monsters touch with zero floating gap
	var avg_dim: float = (bw + bh) * 0.5
	var target_diameter: float = target_radius * 2.0
	var scale_factor: float = target_diameter / maxf(avg_dim, 1.0)
	var offset := Vector2(240.0 - cx, 240.0 - cy) * scale_factor
	return {
		"scale": Vector2(scale_factor, scale_factor),
		"offset": offset
	}

static func get_sprite_transform(monster_id: int, rx: float, ry: float) -> Dictionary:
	return get_sprite_transform_for_radius(monster_id, (rx + ry) * 0.5)

static func get_font(italic: bool = false) -> Font:
	if italic:
		if _font_italic != null:
			return _font_italic
		var path_i := "res://assets/fonts/Kaph-Italic.ttf"
		if ResourceLoader.exists(path_i):
			_font_italic = load(path_i) as Font
		if _font_italic == null:
			var ff := FontFile.new()
			if ff.load_dynamic_font(ProjectSettings.globalize_path(path_i)) == OK:
				_font_italic = ff
		return _font_italic
	else:
		if _font_regular != null:
			return _font_regular
		var path_r := "res://assets/fonts/Kaph-Regular.ttf"
		if ResourceLoader.exists(path_r):
			_font_regular = load(path_r) as Font
		if _font_regular == null:
			var ff := FontFile.new()
			if ff.load_dynamic_font(ProjectSettings.globalize_path(path_r)) == OK:
				_font_regular = ff
		return _font_regular
