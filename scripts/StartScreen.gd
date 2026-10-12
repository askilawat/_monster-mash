extends Node2D

const VIEW_W: float = 720.0
const VIEW_H: float = 1280.0
const SAVE_PATH: String = "user://monstar_mash_save.cfg"

var _time: float = 0.0
var _best_score: int = 0
var _btn_start_rect := Rect2(140.0, 770.0, 440.0, 120.0)
var _was_pressed: bool = false
var _starting: bool = false
var _sfx: SoundFX
var _showcase_monsters: Array[Dictionary] = []

func _ready() -> void:
	_sfx = SoundFX.new()
	add_child(_sfx)

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		_best_score = int(cfg.get_value("stats", "best_score", 0))

	var demo_configs: Array[Dictionary] = [
		{"id": 1, "pos": Vector2(145, 520), "radius": 52.0, "phase": 0.0},
		{"id": 3, "pos": Vector2(575, 510), "radius": 56.0, "phase": 1.2},
		{"id": 18, "pos": Vector2(215, 655), "radius": 46.0, "phase": 2.4},
		{"id": 16, "pos": Vector2(505, 650), "radius": 48.0, "phase": 3.6},
		{"id": 40, "pos": Vector2(360, 545), "radius": 88.0, "phase": 0.7}
	]
	for cfg_item in demo_configs:
		_showcase_monsters.append(cfg_item)
	print("[START SCREEN] Ready. High score loaded: %d" % _best_score)

func _process(delta: float) -> void:
	_time += delta
	if not _starting:
		var is_down: bool = Input.is_mouse_button_pressed(MOUSE_BUTTON_LEFT)
		if is_down and not _was_pressed:
			var pos: Vector2 = get_global_mouse_position()
			if _btn_start_rect.grow(20.0).has_point(pos):
				_start_game()
				return
		_was_pressed = is_down
	queue_redraw()

func _input(event: InputEvent) -> void:
	if _starting:
		return
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			var canvas_pos: Vector2 = get_canvas_transform().affine_inverse() * st.position
			if _btn_start_rect.grow(20.0).has_point(canvas_pos) or _btn_start_rect.grow(20.0).has_point(get_global_mouse_position()):
				_start_game()

func _start_game() -> void:
	if _starting:
		return
	_starting = true
	print("[START SCREEN] 'START' button pressed! Transitioning to Main.tscn...")
	_sfx.play_click()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _draw() -> void:
	var font_reg: Font = MonsterData.get_font(false)
	var font_ita: Font = MonsterData.get_font(true)

	# Background sky & floor preview
	draw_rect(Rect2(-100, -100, VIEW_W + 200, VIEW_H + 200), Color("#1a1030"))
	draw_circle(Vector2(VIEW_W * 0.5, 520.0), 310.0, Color(0.35, 0.22, 0.65, 0.22))
	draw_circle(Vector2(VIEW_W * 0.5, 520.0), 210.0, Color(0.48, 0.32, 0.82, 0.18))

	# Bottom decorative ground
	draw_rect(Rect2(0, 1130, VIEW_W, 150), Color("#2d1b4e"))
	draw_rect(Rect2(0, 1130, VIEW_W, 14), Color("#8e65f0"))

	# Title Text
	if font_reg != null:
		var title_y1: float = 210.0 + sin(_time * 2.5) * 6.0
		var title_y2: float = 295.0 + sin(_time * 2.5 + 0.4) * 6.0
		draw_string_outline(font_reg, Vector2(0, title_y1), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, 16, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, title_y1), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, Color("#ffdf5d"))

		draw_string_outline(font_reg, Vector2(0, title_y2), "MASH", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, 16, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, title_y2), "MASH", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 72, Color("#ff6e40"))

	if font_ita != null:
		draw_string_outline(font_ita, Vector2(0, 355), "DROP & MERGE MONSTERS!", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, 6, Color("#0d051a"))
		draw_string(font_ita, Vector2(0, 355), "DROP & MERGE MONSTERS!", HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 20, Color("#b39ddb"))

	# Showcase Monsters
	for item in _showcase_monsters:
		var mid: int = item["id"]
		var base_pos: Vector2 = item["pos"]
		var r: float = item["radius"]
		var ph: float = item["phase"]
		var bob_y: float = sin(_time * 3.2 + ph) * 12.0
		var draw_pos := base_pos + Vector2(0, bob_y)

		draw_circle(draw_pos, r * 1.05, Color(1.0, 1.0, 1.0, 0.10))
		var tex: Texture2D = MonsterData.get_texture(mid)
		if tex != null:
			var tf: Dictionary = MonsterData.get_sprite_transform_for_radius(mid, r)
			var sc: Vector2 = tf["scale"]
			var off: Vector2 = tf["offset"]
			draw_set_transform(draw_pos + off, sin(_time * 2.0 + ph) * 0.08, sc)
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# Best Score if exists
	if _best_score > 0 and font_reg != null:
		draw_string_outline(font_reg, Vector2(0, 735), "BEST SCORE: %d" % _best_score, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, 6, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, 735), "BEST SCORE: %d" % _best_score, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 22, Color("#4dd0e1"))

	# START Button
	var pulse: float = 1.0 + 0.03 * sin(_time * 5.0)
	var btn_rect := _btn_start_rect.grow((pulse - 1.0) * 80.0)

	var sb_shadow := StyleBoxFlat.new()
	sb_shadow.bg_color = Color("#1b5e20")
	sb_shadow.set_corner_radius_all(30)
	draw_style_box(sb_shadow, Rect2(btn_rect.position + Vector2(0, 8), btn_rect.size))

	var sb_btn := StyleBoxFlat.new()
	sb_btn.bg_color = Color("#43a047")
	sb_btn.border_color = Color("#c8e6c9")
	sb_btn.set_border_width_all(4)
	sb_btn.set_corner_radius_all(30)
	draw_style_box(sb_btn, btn_rect)

	if font_reg != null:
		var text_y := btn_rect.position.y + btn_rect.size.y * 0.5 + 14.0
		draw_string_outline(font_reg, Vector2(btn_rect.position.x, text_y), "START", HORIZONTAL_ALIGNMENT_CENTER, btn_rect.size.x, 42, 10, Color("#0a290d"))
		draw_string(font_reg, Vector2(btn_rect.position.x, text_y), "START", HORIZONTAL_ALIGNMENT_CENTER, btn_rect.size.x, 42, Color.WHITE)
