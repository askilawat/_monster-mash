extends Node2D

const VIEW_W: float = 720.0
const VIEW_H: float = 1280.0
const SAVE_PATH: String = "user://monstar_mash_save.cfg"

var _time: float = 0.0
var _best_score: int = 0
var _current_pack_idx: int = 0
var _starting: bool = false
var _sfx: SoundFX
var _showcase_monsters: Array[Dictionary] = []

# Interactive UI bounds
var _btn_start_rect := Rect2(140.0, 862.0, 440.0, 106.0)
var _btn_pack_prev_rect := Rect2(130.0, 698.0, 64.0, 58.0)
var _btn_pack_next_rect := Rect2(526.0, 698.0, 64.0, 58.0)
var _btn_pack_body_rect := Rect2(198.0, 698.0, 324.0, 58.0)

func _ready() -> void:
	_sfx = SoundFX.new()
	_sfx.name = "SoundFX"
	add_child(_sfx)

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		_best_score = int(cfg.get_value("stats", "best_score", 0))
		_current_pack_idx = clampi(int(cfg.get_value("stats", "pack_idx", 0)), 0, MonsterData.PACKS.size() - 1)

	_refresh_showcase_monsters()
	print("[START SCREEN] Ready. High score loaded: %d | Pack: %d (%s)" % [
		_best_score, _current_pack_idx, MonsterData.PACKS[_current_pack_idx]["name"]
	])

func _refresh_showcase_monsters() -> void:
	_showcase_monsters.clear()
	var pack_info: Dictionary = MonsterData.PACKS[_current_pack_idx]
	var ids: Array = pack_info["ids"]

	# 5 balanced showcase monsters with symmetrical positioning
	# Center Boss (Tier 10)
	_showcase_monsters.append({"id": ids[10], "pos": Vector2(360.0, 510.0), "radius": 84.0, "phase": 0.0})
	# Upper-left (Tier 0)
	_showcase_monsters.append({"id": ids[0], "pos": Vector2(160.0, 440.0), "radius": 46.0, "phase": 1.5})
	# Upper-right (Tier 1)
	_showcase_monsters.append({"id": ids[1], "pos": Vector2(560.0, 440.0), "radius": 50.0, "phase": 3.0})
	# Lower-left (Tier 3)
	_showcase_monsters.append({"id": ids[3], "pos": Vector2(205.0, 595.0), "radius": 48.0, "phase": 4.5})
	# Lower-right (Tier 4)
	_showcase_monsters.append({"id": ids[4], "pos": Vector2(515.0, 595.0), "radius": 52.0, "phase": 2.2})

func _select_pack(new_idx: int) -> void:
	_current_pack_idx = clampi(new_idx, 0, MonsterData.PACKS.size() - 1)
	_refresh_showcase_monsters()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		cfg = ConfigFile.new()
	cfg.set_value("stats", "pack_idx", _current_pack_idx)
	cfg.save(SAVE_PATH)
	_sfx.play_click()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta
	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if _starting:
		return

	var click_pos := Vector2.ZERO
	var is_click := false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			click_pos = get_canvas_transform().affine_inverse() * mb.position
			is_click = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			click_pos = get_canvas_transform().affine_inverse() * st.position
			is_click = true

	if is_click:
		if _btn_start_rect.grow(16.0).has_point(click_pos):
			_start_game()
		elif _btn_pack_prev_rect.grow(8.0).has_point(click_pos):
			var prev_idx := (_current_pack_idx - 1 + MonsterData.PACKS.size()) % MonsterData.PACKS.size()
			_select_pack(prev_idx)
		elif _btn_pack_next_rect.grow(8.0).has_point(click_pos):
			var next_idx := (_current_pack_idx + 1) % MonsterData.PACKS.size()
			_select_pack(next_idx)
		elif _btn_pack_body_rect.has_point(click_pos):
			var cycle_idx := (_current_pack_idx + 1) % MonsterData.PACKS.size()
			_select_pack(cycle_idx)

func _start_game() -> void:
	if _starting:
		return
	_starting = true
	print("[START SCREEN] Starting game with Pack '%s'..." % MonsterData.PACKS[_current_pack_idx]["name"])
	_sfx.play_click()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _format_number(val: int) -> String:
	var s := str(val)
	var res := ""
	var count := 0
	for i in range(s.length() - 1, -1, -1):
		res = s[i] + res
		count += 1
		if count % 3 == 0 and i > 0:
			res = "," + res
	return res

func _draw() -> void:
	var font_reg: Font = MonsterData.get_font(false)
	var font_ita: Font = MonsterData.get_font(true)

	# 1. Background Sky & Atmosphere
	draw_rect(Rect2(-100, -100, VIEW_W + 200, VIEW_H + 200), Color("#1a1030"))

	# Stage ambient glow rings
	var stage_center := Vector2(VIEW_W * 0.5, 510.0)
	draw_circle(stage_center, 270.0, Color(0.36, 0.20, 0.68, 0.16))
	draw_circle(stage_center, 185.0, Color(0.48, 0.30, 0.85, 0.20))
	draw_circle(stage_center, 110.0, Color(0.62, 0.42, 0.95, 0.14))

	# 2. Header & Title Section (Y: 130 - 330)
	var float_offset := sin(_time * 2.2) * 5.0

	if font_reg != null:
		var y1: float = 175.0 + float_offset
		var y2: float = 255.0 + float_offset * 0.8
		draw_string_outline(font_reg, Vector2(0, y1), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 62, 16, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, y1), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 62, Color("#ffd54f"))

		draw_string_outline(font_reg, Vector2(0, y2), "MASH", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, 18, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, y2), "MASH", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, Color("#ff6e40"))

	# Subtitle Capsule Pill
	var subtitle_rect := Rect2(200.0, 292.0, 320.0, 34.0)
	var sb_sub := StyleBoxFlat.new()
	sb_sub.bg_color = Color(0.24, 0.14, 0.44, 0.50)
	sb_sub.border_color = Color(0.58, 0.42, 0.88, 0.35)
	sb_sub.set_border_width_all(2)
	sb_sub.set_corner_radius_all(17)
	draw_style_box(sb_sub, subtitle_rect)

	if font_ita != null:
		draw_string_outline(font_ita, Vector2(subtitle_rect.position.x, subtitle_rect.position.y + 24.0), "DROP & MERGE PUZZLE", HORIZONTAL_ALIGNMENT_CENTER, subtitle_rect.size.x, 16, 4, Color("#0d051a"))
		draw_string(font_ita, Vector2(subtitle_rect.position.x, subtitle_rect.position.y + 24.0), "DROP & MERGE PUZZLE", HORIZONTAL_ALIGNMENT_CENTER, subtitle_rect.size.x, 16, Color("#d1c4e9"))

	# 3. Showcase Monsters (Y: 360 - 660)
	for item in _showcase_monsters:
		var mid: int = item["id"]
		var base_pos: Vector2 = item["pos"]
		var r: float = item["radius"]
		var ph: float = item["phase"]
		var bob_y: float = sin(_time * 2.8 + ph) * 8.0
		var rot: float = sin(_time * 1.8 + ph) * 0.05
		var draw_pos := base_pos + Vector2(0, bob_y)

		# Shadow underneath
		draw_circle(draw_pos + Vector2(0, r * 0.88), r * 0.58, Color(0.04, 0.02, 0.08, 0.35))
		# Soft glow halo
		draw_circle(draw_pos, r * 1.06, Color(1.0, 1.0, 1.0, 0.08))

		var tex: Texture2D = MonsterData.get_texture(mid)
		if tex != null:
			var tf: Dictionary = MonsterData.get_sprite_transform_for_radius(mid, r)
			var sc: Vector2 = tf["scale"]
			var off: Vector2 = tf["offset"]
			draw_set_transform(draw_pos + off, rot, sc)
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 4. Pack Selector Pill (Y: 698 - 756)
	var pack_info: Dictionary = MonsterData.PACKS[_current_pack_idx]
	var pack_col: Color = pack_info["colors"][0]

	var sb_pack := StyleBoxFlat.new()
	sb_pack.bg_color = Color("#22133e")
	sb_pack.border_color = pack_col.lerp(Color.WHITE, 0.25)
	sb_pack.set_border_width_all(2)
	sb_pack.set_corner_radius_all(29)
	var pack_full_rect := Rect2(130.0, 698.0, 460.0, 58.0)
	draw_style_box(sb_pack, pack_full_rect)

	# Left / Right Arrow buttons
	if font_reg != null:
		draw_string_outline(font_reg, Vector2(142.0, 737.0), "◀", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 24, 4, Color("#0d051a"))
		draw_string(font_reg, Vector2(142.0, 737.0), "◀", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 24, pack_col)

		draw_string_outline(font_reg, Vector2(540.0, 737.0), "▶", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 24, 4, Color("#0d051a"))
		draw_string(font_reg, Vector2(540.0, 737.0), "▶", HORIZONTAL_ALIGNMENT_CENTER, 38.0, 24, pack_col)

		# Center Pack Name
		var pack_name: String = pack_info["name"]
		draw_string_outline(font_reg, Vector2(198.0, 736.0), pack_name, HORIZONTAL_ALIGNMENT_CENTER, 324.0, 21, 6, Color("#0d051a"))
		draw_string(font_reg, Vector2(198.0, 736.0), pack_name, HORIZONTAL_ALIGNMENT_CENTER, 324.0, 21, Color.WHITE)

	# 3 Dot indicators under pack selector (Y: 768)
	var dot_center_x := VIEW_W * 0.5
	for p_idx in range(MonsterData.PACKS.size()):
		var dx := dot_center_x + float(p_idx - 1) * 26.0
		if p_idx == _current_pack_idx:
			var active_rect := Rect2(dx - 10.0, 766.0, 20.0, 7.0)
			var sb_dot := StyleBoxFlat.new()
			sb_dot.bg_color = pack_col
			sb_dot.set_corner_radius_all(4)
			draw_style_box(sb_dot, active_rect)
		else:
			draw_circle(Vector2(dx, 769.5), 3.5, Color(0.48, 0.36, 0.68, 0.45))

	# 5. Best Score Badge (Y: 788 - 840)
	var score_badge_rect := Rect2(180.0, 788.0, 360.0, 52.0)
	var sb_score := StyleBoxFlat.new()
	sb_score.bg_color = Color(0.08, 0.16, 0.28, 0.85)
	sb_score.border_color = Color("#26c6da")
	sb_score.set_border_width_all(2)
	sb_score.set_corner_radius_all(26)
	draw_style_box(sb_score, score_badge_rect)

	if font_reg != null:
		var score_label: String = "★ BEST: %s" % _format_number(_best_score) if _best_score > 0 else "★ TAP TO PLAY ★"
		var score_col: Color = Color("#80deea") if _best_score > 0 else Color("#b2ebf2")
		draw_string_outline(font_reg, Vector2(score_badge_rect.position.x, score_badge_rect.position.y + 34.0), score_label, HORIZONTAL_ALIGNMENT_CENTER, score_badge_rect.size.x, 21, 6, Color("#051923"))
		draw_string(font_reg, Vector2(score_badge_rect.position.x, score_badge_rect.position.y + 34.0), score_label, HORIZONTAL_ALIGNMENT_CENTER, score_badge_rect.size.x, 21, score_col)

	# 6. Start Button (Y: 862 - 968)
	var pulse: float = 1.0 + 0.02 * sin(_time * 4.5)
	var btn_rect := _btn_start_rect.grow((pulse - 1.0) * 50.0)

	# Shadow
	var sb_shadow := StyleBoxFlat.new()
	sb_shadow.bg_color = Color("#1b5e20")
	sb_shadow.set_corner_radius_all(32)
	draw_style_box(sb_shadow, Rect2(btn_rect.position + Vector2(0, 8), btn_rect.size))

	# Main Body
	var sb_btn := StyleBoxFlat.new()
	sb_btn.bg_color = Color("#43a047")
	sb_btn.border_color = Color("#c8e6c9")
	sb_btn.set_border_width_all(4)
	sb_btn.set_corner_radius_all(32)
	draw_style_box(sb_btn, btn_rect)

	# Glossy highlight
	var sb_gloss := StyleBoxFlat.new()
	sb_gloss.bg_color = Color(1.0, 1.0, 1.0, 0.14)
	sb_gloss.set_corner_radius_all(20)
	var gloss_rect := Rect2(btn_rect.position.x + 10.0, btn_rect.position.y + 5.0, btn_rect.size.x - 20.0, btn_rect.size.y * 0.44)
	draw_style_box(sb_gloss, gloss_rect)

	if font_reg != null:
		var text_y := btn_rect.position.y + btn_rect.size.y * 0.5 + 13.0
		draw_string_outline(font_reg, Vector2(btn_rect.position.x, text_y), "START GAME", HORIZONTAL_ALIGNMENT_CENTER, btn_rect.size.x, 38, 10, Color("#0a290d"))
		draw_string(font_reg, Vector2(btn_rect.position.x, text_y), "START GAME", HORIZONTAL_ALIGNMENT_CENTER, btn_rect.size.x, 38, Color.WHITE)

	# 7. How To Play Quick Guide (Y: 1000 - 1160)
	var guide_rect := Rect2(100.0, 1000.0, 520.0, 160.0)
	var sb_guide := StyleBoxFlat.new()
	sb_guide.bg_color = Color(0.16, 0.10, 0.30, 0.65)
	sb_guide.border_color = Color(0.55, 0.38, 0.85, 0.30)
	sb_guide.set_border_width_all(2)
	sb_guide.set_corner_radius_all(24)
	draw_style_box(sb_guide, guide_rect)

	if font_reg != null:
		draw_string_outline(font_reg, Vector2(guide_rect.position.x, 1032.0), "HOW TO PLAY", HORIZONTAL_ALIGNMENT_CENTER, guide_rect.size.x, 15, 4, Color("#0d051a"))
		draw_string(font_reg, Vector2(guide_rect.position.x, 1032.0), "HOW TO PLAY", HORIZONTAL_ALIGNMENT_CENTER, guide_rect.size.x, 15, Color("#b39ddb"))

		var tip_x := guide_rect.position.x + 24.0
		var tip_w := guide_rect.size.x - 48.0
		draw_circle(Vector2(tip_x + 6.0, 1066.0), 4.0, Color("#ffd54f"))
		draw_string(font_reg, Vector2(tip_x + 20.0, 1072.0), "Slide & release to drop monsters", HORIZONTAL_ALIGNMENT_LEFT, tip_w, 16, Color("#e0e0e0"))

		draw_circle(Vector2(tip_x + 6.0, 1102.0), 4.0, Color("#29b6f6"))
		draw_string(font_reg, Vector2(tip_x + 20.0, 1108.0), "Match identical monsters to evolve", HORIZONTAL_ALIGNMENT_LEFT, tip_w, 16, Color("#e0e0e0"))

		draw_circle(Vector2(tip_x + 6.0, 1138.0), 4.0, Color("#ff7043"))
		draw_string(font_reg, Vector2(tip_x + 20.0, 1144.0), "Don't let monsters pass top line!", HORIZONTAL_ALIGNMENT_LEFT, tip_w, 16, Color("#ffcc80"))

	# 8. Bottom Ground (Y: 1225 - 1280) - matches Main.gd FLOOR_Y = 1225
	draw_rect(Rect2(0, 1225, VIEW_W, 55), Color("#2d1b4e"))
	draw_line(Vector2(0, 1225), Vector2(VIEW_W, 1225), Color("#8e65f0"), 6.0)
