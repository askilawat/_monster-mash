extends Node2D

const VIEW_W: float = 720.0
const VIEW_H: float = 1280.0
const SAVE_PATH: String = "user://monstar_mash_save.cfg"

var _time: float = 0.0
var _best_score: int = 0
var _current_pack_idx: int = 0
var _starting: bool = false
var _is_muted: bool = false
var _sfx: SoundFX
var _mascots: Array[Dictionary] = []
var _particles: Array[Dictionary] = []

var _sb_play_shadow: StyleBoxFlat
var _sb_play_face: StyleBoxFlat
var _sb_play_gloss: StyleBoxFlat
var _sb_dock: StyleBoxFlat
var _sb_trophy: StyleBoxFlat

func _ready() -> void:
	get_tree().set_quit_on_go_back(true)
	AdManager.hide_banner()
	_init_styles()
	_sfx = SoundFX.new()
	_sfx.name = "SoundFX"
	add_child(_sfx)

	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		_best_score = int(cfg.get_value("stats", "best_score", 0))
		_current_pack_idx = clampi(int(cfg.get_value("stats", "pack_idx", 0)), 0, MonsterData.PACKS.size() - 1)
		_is_muted = bool(cfg.get_value("settings", "muted", false))
		if _sfx != null:
			_sfx.muted = _is_muted

	_refresh_mascots()
	MonsterData.preload_pack_textures(_current_pack_idx)

	# Ambient floating cosmic dust particles
	for i in range(16):
		_particles.append({
			"x": randf() * VIEW_W,
			"y": randf() * VIEW_H,
			"speed": randf_range(16.0, 42.0),
			"radius": randf_range(2.0, 4.5),
			"alpha": randf_range(0.12, 0.35),
			"phase": randf() * TAU
		})

	if _sfx != null:
		_sfx.muted = _is_muted
		_sfx.start_bgm()
		_sfx.set_bgm_ducked(true)

	print("[START SCREEN] Ready. High score loaded: %d | Pack: %d (%s)" % [
		_best_score, _current_pack_idx, MonsterData.PACKS[_current_pack_idx]["name"]
	])

func _init_styles() -> void:
	_sb_play_shadow = StyleBoxFlat.new()
	_sb_play_shadow.bg_color = Color("#144d18")
	_sb_play_shadow.set_corner_radius_all(32)

	_sb_play_face = StyleBoxFlat.new()
	_sb_play_face.bg_color = Color("#43a047")
	_sb_play_face.border_color = Color("#b9f6ca")
	_sb_play_face.set_border_width_all(4)
	_sb_play_face.set_corner_radius_all(32)

	_sb_play_gloss = StyleBoxFlat.new()
	_sb_play_gloss.bg_color = Color(1.0, 1.0, 1.0, 0.18)
	_sb_play_gloss.set_corner_radius_all(20)

	_sb_dock = StyleBoxFlat.new()
	_sb_dock.bg_color = Color(0.12, 0.07, 0.22, 0.80)
	_sb_dock.border_color = Color(0.55, 0.38, 0.85, 0.35)
	_sb_dock.set_border_width_all(2)
	_sb_dock.set_corner_radius_all(32)

	_sb_trophy = StyleBoxFlat.new()
	_sb_trophy.bg_color = Color(0.12, 0.07, 0.24, 0.85)
	_sb_trophy.border_color = Color("#ffca28")
	_sb_trophy.set_border_width_all(2)
	_sb_trophy.set_corner_radius_all(23)

func _refresh_mascots() -> void:
	_mascots.clear()
	var pack_info: Dictionary = MonsterData.PACKS[_current_pack_idx]
	var ids: Array = pack_info["ids"]

	# 3 Expressive Showcase Characters:
	# 1. Center Boss (Tier 10)
	_mascots.append({
		"id": ids[10],
		"tier": 10,
		"rel_pos": Vector2(0.0, 20.0),
		"radius": 96.0,
		"phase": 0.0,
		"squash": Vector2.ONE,
		"last_draw_pos": Vector2.ZERO
	})
	# 2. Left Buddy (Tier 0 starter)
	_mascots.append({
		"id": ids[0],
		"tier": 0,
		"rel_pos": Vector2(-195.0, -20.0),
		"radius": 52.0,
		"phase": 1.6,
		"squash": Vector2.ONE,
		"last_draw_pos": Vector2.ZERO
	})
	# 3. Right Buddy (Tier 3 mid-tier)
	_mascots.append({
		"id": ids[3],
		"tier": 3,
		"rel_pos": Vector2(195.0, -15.0),
		"radius": 58.0,
		"phase": 3.2,
		"squash": Vector2.ONE,
		"last_draw_pos": Vector2.ZERO
	})

func _select_pack(new_idx: int) -> void:
	_current_pack_idx = clampi(new_idx, 0, MonsterData.PACKS.size() - 1)
	_refresh_mascots()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		cfg = ConfigFile.new()
	cfg.set_value("stats", "pack_idx", _current_pack_idx)
	cfg.save(SAVE_PATH)
	if _sfx != null:
		_sfx.play_powerup()
	Input.vibrate_handheld(20)
	for m in _mascots:
		m["squash"] = Vector2(0.82, 1.25)
	queue_redraw()

func _toggle_mute() -> void:
	_is_muted = !_is_muted
	if _sfx != null:
		_sfx.muted = _is_muted
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		cfg = ConfigFile.new()
	cfg.set_value("settings", "muted", _is_muted)
	cfg.save(SAVE_PATH)
	if not _is_muted and _sfx != null:
		_sfx.play_click()
	queue_redraw()

func _process(delta: float) -> void:
	_time += delta

	# Lerp mascot squashes back to neutral
	for m in _mascots:
		m["squash"] = m["squash"].lerp(Vector2.ONE, minf(delta * 12.0, 1.0))

	# Ambient particles drift
	var v_size := get_viewport_rect().size
	var cur_w := maxf(v_size.x, VIEW_W)
	var cur_h := maxf(v_size.y, VIEW_H)
	for p in _particles:
		p["y"] -= p["speed"] * delta
		p["x"] += sin(_time * 1.5 + p["phase"]) * 12.0 * delta
		if p["y"] < -20.0:
			p["y"] = cur_h + 20.0
			p["x"] = randf() * cur_w

	queue_redraw()

func _unhandled_input(event: InputEvent) -> void:
	if _starting:
		return

	var click_pos := Vector2.ZERO
	var is_click := false

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == -1:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			click_pos = get_canvas_transform().affine_inverse() * mb.position
			is_click = true
	elif event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed:
			click_pos = get_canvas_transform().affine_inverse() * st.position
			is_click = true

	if not is_click:
		return

	var v_size := get_viewport_rect().size
	var screen_w := maxf(v_size.x, VIEW_W)
	var screen_h := maxf(v_size.y, VIEW_H)
	var cx := screen_w * 0.5

	# 1. Audio toggle button (top right with symmetric padding)
	var top_bar_pad_x: float = 36.0
	var top_bar_y: float = maxf(66.0, _get_top_safe_vp(screen_h) + 38.0)
	var audio_pos := Vector2(screen_w - top_bar_pad_x - 26.0, top_bar_y)
	if (click_pos - audio_pos).length() < 36.0:
		_toggle_mute()
		return

	# 2. Main PLAY button (centered)
	var play_y := screen_h * 0.70
	var btn_w := 380.0
	var btn_h := 100.0
	var btn_rect := Rect2(cx - btn_w * 0.5, play_y - btn_h * 0.5, btn_w, btn_h)
	if btn_rect.grow(16.0).has_point(click_pos):
		_start_game()
		return

	# 3. Squad Selection Dock Buttons (bottom)
	var squad_y := screen_h * 0.84
	var spacing := 96.0
	for i in range(MonsterData.PACKS.size()):
		var tok_pos := Vector2(cx + float(i - 1) * spacing, squad_y)
		if (click_pos - tok_pos).length() < 42.0:
			if i != _current_pack_idx:
				_select_pack(i)
			return

	# 4. Interactive Mascot touch (squish & squeak on tap!)
	for m in _mascots:
		var draw_pos: Vector2 = m.get("last_draw_pos", Vector2.ZERO)
		var r: float = m.get("radius", 60.0)
		if (click_pos - draw_pos).length() < r * 1.3:
			m["squash"] = Vector2(1.38, 0.68)
			if _sfx != null:
				_sfx.play_merge(m.get("tier", 0), 1)
			Input.vibrate_handheld(15)
			queue_redraw()
			return

func _start_game() -> void:
	if _starting:
		return
	_starting = true
	print("[START SCREEN] Starting game with Pack '%s'..." % MonsterData.PACKS[_current_pack_idx]["name"])
	_sfx.play_click()
	get_tree().change_scene_to_file("res://scenes/Main.tscn")

func _get_top_safe_vp(cur_screen_h: float) -> float:
	var win_size := DisplayServer.window_get_size()
	if win_size.y <= 0:
		return 0.0
	var safe_rect := DisplayServer.get_display_safe_area()
	if safe_rect.size.y <= 0:
		return 0.0
	var scale_y: float = cur_screen_h / float(win_size.y)
	return maxf(0.0, float(safe_rect.position.y) * scale_y)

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

	var v_size := get_viewport_rect().size
	var screen_w := maxf(v_size.x, VIEW_W)
	var screen_h := maxf(v_size.y, VIEW_H)
	var cx := screen_w * 0.5

	# 1. Full Screen Deep Cosmic Background
	draw_rect(Rect2(-100, -100, screen_w + 200, screen_h + 200), Color("#110826"))

	# Ambient floating magic dust
	for p in _particles:
		var pulse: float = p["alpha"] * (0.7 + 0.3 * sin(_time * 2.5 + p["phase"]))
		draw_circle(Vector2(p["x"], p["y"]), p["radius"], Color(0.72, 0.55, 1.0, pulse))

	# Stage ambient lighting
	var stage_y := screen_h * 0.43
	var stage_center := Vector2(cx, stage_y)
	draw_circle(stage_center, 280.0, Color(0.35, 0.18, 0.65, 0.18))
	draw_circle(stage_center, 190.0, Color(0.48, 0.28, 0.85, 0.22))
	draw_circle(stage_center, 115.0, Color(0.62, 0.38, 0.95, 0.16))

	# 2. Bottom World Terrain (Hugs physical device chin)
	var ground_y := screen_h - 75.0
	draw_rect(Rect2(-50, ground_y, screen_w + 100, screen_h - ground_y + 100), Color("#261444"))
	draw_line(Vector2(-50, ground_y), Vector2(screen_w + 50, ground_y), Color("#7c4dff"), 5.0)
	draw_line(Vector2(-50, ground_y + 3), Vector2(screen_w + 50, ground_y + 3), Color("#b388ff"), 2.0)

	# 3. Top Bar (Trophy on Left, Audio on Right with symmetric top_bar_pad_x)
	var top_bar_pad_x: float = 36.0
	var top_bar_y: float = maxf(66.0, _get_top_safe_vp(screen_h) + 38.0)
	_draw_trophy_badge(top_bar_pad_x, top_bar_y, _best_score, font_reg)
	_draw_audio_button(Vector2(screen_w - top_bar_pad_x - 26.0, top_bar_y), _is_muted)

	# 4. Big Cartoon Title Logo
	var title_y := screen_h * 0.17
	_draw_title(cx, title_y, font_reg)

	# 5. Mascot Showcase (Interactive & Lively)
	for m in _mascots:
		var mid: int = m["id"]
		var rel: Vector2 = m["rel_pos"]
		var r: float = m["radius"]
		var ph: float = m["phase"]
		var sq: Vector2 = m["squash"]

		var bob_y := sin(_time * 2.6 + ph) * 8.0
		var breath_x := 1.0 + 0.025 * sin(_time * 2.0 + ph)
		var breath_y := 1.0 - 0.025 * sin(_time * 2.0 + ph)
		var draw_pos := stage_center + rel + Vector2(0, bob_y)
		m["last_draw_pos"] = draw_pos

		# Shadow underneath
		draw_circle(draw_pos + Vector2(0, r * 0.90), r * 0.62, Color(0.04, 0.02, 0.08, 0.38))
		# Soft glow halo
		draw_circle(draw_pos, r * 1.08, Color(1.0, 1.0, 1.0, 0.08))

		var tex: Texture2D = MonsterData.get_texture(mid)
		if tex != null:
			var tf := MonsterData.get_sprite_transform_for_radius(mid, r)
			var base_sc: Vector2 = tf["scale"]
			var off: Vector2 = tf["offset"]
			var final_sc := base_sc * sq * Vector2(breath_x, breath_y)
			var rot := sin(_time * 1.8 + ph) * 0.04
			draw_set_transform(draw_pos + off, rot, final_sc)
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 6. Juicy PLAY Button (Center-Aligned)
	var play_y := screen_h * 0.70
	var btn_w := 380.0
	var btn_h := 100.0
	var btn_rect := Rect2(cx - btn_w * 0.5, play_y - btn_h * 0.5, btn_w, btn_h)
	_draw_play_button(btn_rect, font_reg)

	# 7. Visual Squad Selection Dock (Padded Container with Centered Tokens)
	var squad_y := screen_h * 0.84
	_draw_squad_dock(squad_y, screen_w, font_reg)

func _draw_title(cx: float, base_y: float, font: Font) -> void:
	if font == null:
		return
	var bob := sin(_time * 2.2) * 6.0
	var y1 := base_y + bob
	var y2 := base_y + 72.0 + bob * 0.8

	# MONSTAR 3D layered cartoon shadow
	for off_step in [10.0, 7.0, 4.0]:
		draw_string(font, Vector2(0, y1 + off_step), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, 66, Color("#0a0414"))
	draw_string_outline(font, Vector2(0, y1), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, 66, 16, Color("#1a0833"))
	draw_string(font, Vector2(0, y1), "MONSTAR", HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, 66, Color("#ffd54f"))

	# MASH 3D layered cartoon shadow
	for off_step in [12.0, 8.0, 4.0]:
		draw_string(font, Vector2(0, y2 + off_step), "MASH", HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, 80, Color("#0a0414"))
	draw_string_outline(font, Vector2(0, y2), "MASH", HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, 80, 18, Color("#1a0833"))
	draw_string(font, Vector2(0, y2), "MASH", HORIZONTAL_ALIGNMENT_CENTER, cx * 2.0, 80, Color("#ff6e40"))

	# Sparkling stars around title
	var star_t1 := fmod(_time * 2.5, TAU)
	var star_s1 := 8.0 + sin(star_t1) * 3.5
	_draw_star(Vector2(cx - 170.0, y1 - 25.0), star_s1, Color(1.0, 0.95, 0.6, 0.85))

	var star_t2 := fmod(_time * 2.5 + 2.0, TAU)
	var star_s2 := 7.0 + sin(star_t2) * 3.0
	_draw_star(Vector2(cx + 165.0, y2 + 10.0), star_s2, Color(1.0, 0.9, 0.7, 0.85))

func _draw_star(center: Vector2, size: float, col: Color) -> void:
	var pts := PackedVector2Array([
		center + Vector2(0, -size),
		center + Vector2(size * 0.25, -size * 0.25),
		center + Vector2(size, 0),
		center + Vector2(size * 0.25, size * 0.25),
		center + Vector2(0, size),
		center + Vector2(-size * 0.25, size * 0.25),
		center + Vector2(-size, 0),
		center + Vector2(-size * 0.25, -size * 0.25)
	])
	draw_colored_polygon(pts, col)

func _draw_play_button(rect: Rect2, font: Font) -> void:
	var pulse := 1.0 + 0.022 * sin(_time * 4.8)
	var btn := rect.grow((pulse - 1.0) * 45.0)

	# 3D Depth Shadow
	draw_style_box(_sb_play_shadow, Rect2(btn.position.x, btn.position.y + 10.0, btn.size.x, btn.size.y))

	# Main Face
	draw_style_box(_sb_play_face, btn)

	# Specular Gloss Curve
	var gloss_rect := Rect2(btn.position.x + 12.0, btn.position.y + 6.0, btn.size.x - 24.0, btn.size.y * 0.44)
	draw_style_box(_sb_play_gloss, gloss_rect)

	# Mathematical horizontal & vertical centering of [ ▶ PLAY ] compound lockup
	var font_size: int = 42
	var text_w: float = 135.0
	if font != null:
		text_w = font.get_string_size("PLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

	var icon_w: float = 24.0
	var icon_h: float = 30.0
	var gap: float = 18.0
	var total_w: float = icon_w + gap + text_w

	var btn_center: Vector2 = btn.position + btn.size * 0.5
	var content_start_x: float = btn_center.x - total_w * 0.5

	# Play Triangle Icon (Left edge at content_start_x, right edge at content_start_x + icon_w)
	var tri_shadow := PackedVector2Array([
		Vector2(content_start_x, btn_center.y - icon_h * 0.5 + 2.0),
		Vector2(content_start_x + icon_w, btn_center.y + 2.0),
		Vector2(content_start_x, btn_center.y + icon_h * 0.5 + 2.0)
	])
	draw_colored_polygon(tri_shadow, Color("#0a290d"))

	var tri_front := PackedVector2Array([
		Vector2(content_start_x, btn_center.y - icon_h * 0.5),
		Vector2(content_start_x + icon_w, btn_center.y),
		Vector2(content_start_x, btn_center.y + icon_h * 0.5)
	])
	draw_colored_polygon(tri_front, Color.WHITE)

	# "PLAY" Text (Left edge at content_start_x + icon_w + gap, right edge at content_start_x + total_w)
	if font != null:
		var text_x := content_start_x + icon_w + gap
		var text_y := btn_center.y + 14.0
		draw_string_outline(font, Vector2(text_x, text_y), "PLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 10, Color("#0a290d"))
		draw_string(font, Vector2(text_x, text_y), "PLAY", HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color.WHITE)

func _draw_squad_dock(center_y: float, screen_w: float, font: Font) -> void:
	var cx := screen_w * 0.5
	var dock_w := 340.0
	var dock_h := 88.0
	var dock_rect := Rect2(cx - dock_w * 0.5, center_y - dock_h * 0.5, dock_w, dock_h)

	# Squad Name label above the dock (Center-aligned)
	if font != null:
		var pack_name: String = MonsterData.PACKS[_current_pack_idx]["name"]
		var pack_col: Color = MonsterData.PACKS[_current_pack_idx]["colors"][0]
		var label_y := dock_rect.position.y - 12.0
		draw_string_outline(font, Vector2(0, label_y), pack_name, HORIZONTAL_ALIGNMENT_CENTER, screen_w, 16, 5, Color("#0d051a"))
		draw_string(font, Vector2(0, label_y), pack_name, HORIZONTAL_ALIGNMENT_CENTER, screen_w, 16, pack_col.lerp(Color.WHITE, 0.3))

	# Dock Background & Outer Border
	draw_style_box(_sb_dock, dock_rect)

	# 3 Squad Tokens centered horizontally inside the dock
	var spacing := 96.0
	for i in range(MonsterData.PACKS.size()):
		var tok_x := cx + float(i - 1) * spacing
		var tok_pos := Vector2(tok_x, center_y)
		var is_active := (i == _current_pack_idx)
		var base_r := 32.0 if is_active else 26.0
		var bounce := sin(_time * 4.0) * 2.5 if is_active else 0.0
		var draw_pos := tok_pos + Vector2(0, -bounce)

		# Drop shadow
		draw_circle(draw_pos + Vector2(0, 4.0), base_r, Color(0.05, 0.02, 0.10, 0.45))

		# Token background circle
		draw_circle(draw_pos, base_r, Color("#22133e"))

		# Monster Face inside token
		var leader_id: int = MonsterData.PACKS[i]["ids"][0]
		var tex: Texture2D = MonsterData.get_texture(leader_id)
		if tex != null:
			var tf := MonsterData.get_sprite_transform_for_radius(leader_id, base_r * 0.88)
			var sc: Vector2 = tf["scale"]
			var off: Vector2 = tf["offset"]
			draw_set_transform(draw_pos + off, 0.0, sc)
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# Border ring
		if is_active:
			draw_arc(draw_pos, base_r + 2.0, 0.0, TAU, 32, Color("#ffd54f"), 3.5, true)
		else:
			draw_arc(draw_pos, base_r + 1.0, 0.0, TAU, 24, Color(1.0, 1.0, 1.0, 0.22), 1.5, true)

func _draw_trophy_badge(left_x: float, center_y: float, score: int, font: Font) -> void:
	if score <= 0:
		return
	var text := _format_number(score)
	var font_size := 19
	var text_w := 60.0
	if font != null:
		text_w = font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x

	# 18px trophy icon + 10px gap + text_w
	var icon_w := 18.0
	var gap := 10.0
	var total_content_w := icon_w + gap + text_w
	var badge_w := maxf(total_content_w + 32.0, 136.0)
	var badge_h := 46.0
	var rect := Rect2(left_x, center_y - badge_h * 0.5, badge_w, badge_h)

	draw_style_box(_sb_trophy, rect)

	# Content centered horizontally inside badge
	var content_start_x := rect.position.x + (rect.size.x - total_content_w) * 0.5

	# Little Gold Trophy icon
	var tx := content_start_x + icon_w * 0.5
	var ty := center_y
	var cup := PackedVector2Array([
		Vector2(tx - 7.0, ty - 8.0),
		Vector2(tx + 7.0, ty - 8.0),
		Vector2(tx + 5.0, ty + 2.0),
		Vector2(tx - 5.0, ty + 2.0)
	])
	draw_colored_polygon(cup, Color("#ffd54f"))
	draw_line(Vector2(tx, ty + 2.0), Vector2(tx, ty + 6.0), Color("#ffb300"), 3.0)
	draw_line(Vector2(tx - 6.0, ty + 7.0), Vector2(tx + 6.0, ty + 7.0), Color("#ffd54f"), 3.0)

	if font != null:
		var text_x := content_start_x + icon_w + gap
		draw_string_outline(font, Vector2(text_x, ty + 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, 5, Color("#0d051a"))
		draw_string(font, Vector2(text_x, ty + 7.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("#fff9c4"))

func _draw_audio_button(center: Vector2, muted: bool) -> void:
	var btn_r := 26.0
	draw_circle(center, btn_r, Color(0.16, 0.09, 0.30, 0.85))
	draw_arc(center, btn_r, 0.0, TAU, 32, Color(0.65, 0.45, 0.95, 0.45), 2.0, true)

	var spk_col := Color("#b39ddb")

	if not muted:
		# Unmuted: speaker shifted -4px to center the combined [speaker + waves] lockup
		var ox := center.x - 4.0
		var oy := center.y
		draw_rect(Rect2(ox - 7.0, oy - 6.0, 6.0, 12.0), spk_col)
		var cone := PackedVector2Array([
			Vector2(ox - 1.0, oy - 6.0),
			Vector2(ox + 6.0, oy - 12.0),
			Vector2(ox + 6.0, oy + 12.0),
			Vector2(ox - 1.0, oy + 6.0)
		])
		draw_colored_polygon(cone, spk_col)
		draw_arc(Vector2(ox + 5.0, oy), 7.0, -0.65, 0.65, 8, spk_col, 2.5)
		draw_arc(Vector2(ox + 5.0, oy), 13.0, -0.65, 0.65, 8, spk_col, 2.5)
	else:
		# Muted: speaker centered with a clean diagonal red slash
		var ox := center.x
		var oy := center.y
		draw_rect(Rect2(ox - 7.0, oy - 6.0, 6.0, 12.0), spk_col)
		var cone := PackedVector2Array([
			Vector2(ox - 1.0, oy - 6.0),
			Vector2(ox + 6.0, oy - 12.0),
			Vector2(ox + 6.0, oy + 12.0),
			Vector2(ox - 1.0, oy + 6.0)
		])
		draw_colored_polygon(cone, spk_col)
		draw_line(Vector2(center.x - 13.0, center.y - 13.0), Vector2(center.x + 13.0, center.y + 13.0), Color("#ef5350"), 3.0)
