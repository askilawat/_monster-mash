extends Node2D

# Viewport & Clean Layout Geometry (720 x 1280 Mobile Portrait)
const VIEW_W: float = 720.0
const VIEW_H: float = 1280.0

const WALL_MARGIN: float = 10.0

var wall_left: float = 10.0
var wall_right: float = 710.0
var floor_y: float = 1225.0
var drop_y: float = 205.0
var danger_y: float = 330.0
var hud_top_y: float = 20.0
var screen_w: float = VIEW_W
var screen_h: float = VIEW_H

const DROP_COOLDOWN_TIME: float = 0.52
const DANGER_LIMIT_TIME: float = 2.00
const COMBO_WINDOW_TIME: float = 1.00
const SAVE_PATH: String = "user://monstar_mash_save.cfg"

# Game State
var score: int = 0
var display_score: float = 0.0
var best_score: int = 0
var is_new_best: bool = false
var current_pack_idx: int = 0

var current_tier: int = 0
var next_tier: int = 1
var dropper_x: float = 360.0
var can_drop: bool = true
var drop_timer: float = 0.0
var is_dragging: bool = false
var _spawn_history: Array[int] = []

var combo_count: int = 0
var combo_timer: float = 0.0
var max_combo_reached: int = 1
var total_merges: int = 0
var highest_tier_reached: int = 0

# Danger & Game Over state
var max_danger_ratio: float = 0.0
var warning_sound_cooldown: float = 0.0
var is_game_over: bool = false
var is_paused: bool = false
var is_muted: bool = false
var _resume_input_cooldown: float = 0.0
var _celebrated_best: bool = false
var _last_tick_x: float = 360.0
var _spam_streak: int = 0
var _time_since_last_drop: float = 2.0
var _drag_start_x: float = 360.0
var _did_drag_this_drop: bool = false
var _last_dropped_monster: Monster = null
var _drop_wait_elapsed: float = 0.0
var _used_revive_this_run: bool = false
var _ad_pending: bool = false

# Screen Shake & Visual Polish
var shake_strength: float = 0.0
var bg_time: float = 0.0

# HUD & Modal Buttons
var _rect_btn_hud_sound := Rect2(190.0, 39.0, 48.0, 48.0)
var _rect_btn_hud_pause := Rect2(482.0, 39.0, 48.0, 48.0)
var _rect_btn_pause_resume := Rect2(180.0, 500.0, 360.0, 76.0)
var _rect_btn_pause_restart := Rect2(180.0, 592.0, 360.0, 76.0)
var _rect_btn_pause_sound := Rect2(180.0, 684.0, 360.0, 76.0)
var _rect_btn_pause_home := Rect2(180.0, 776.0, 360.0, 76.0)
var _rect_btn_revive := Rect2(170.0, 732.0, 380.0, 74.0)
var _rect_btn_play_again := Rect2(180.0, 770.0, 360.0, 86.0)
var _rect_btn_home := Rect2(230.0, 876.0, 260.0, 68.0)

# Scene Nodes
var _monsters_container: Node2D
var _effects_container: Node2D
var _overlay_node: Node2D
var _walls_body: StaticBody2D
var _sfx: SoundFX
var _monster_scene: PackedScene = preload("res://scenes/Monster.tscn")

# Cached StyleBoxes (avoid per-frame allocations)
var _sb_best: StyleBoxFlat
var _sb_next: StyleBoxFlat
var _sb_modal_shadow: StyleBoxFlat
var _sb_go_card: StyleBoxFlat
var _sb_go_btn_shadow: StyleBoxFlat
var _sb_go_btn_top: StyleBoxFlat
var _sb_go_home_top: StyleBoxFlat
var _sb_revive_shadow: StyleBoxFlat
var _sb_revive_top: StyleBoxFlat
var _sb_pause_card: StyleBoxFlat
var _sb_pause_res: StyleBoxFlat
var _sb_pause_rst: StyleBoxFlat
var _sb_pause_snd_on: StyleBoxFlat
var _sb_pause_snd_off: StyleBoxFlat
var _sb_pause_hm: StyleBoxFlat

func _ready() -> void:
	randomize()
	get_tree().set_quit_on_go_back(false)

	# Enforce 2D physics gravity
	ProjectSettings.set_setting("physics/2d/default_gravity", 980.0)
	ProjectSettings.set_setting("physics/2d/default_gravity_vector", Vector2(0, 1))

	_sfx = SoundFX.new()
	_sfx.name = "SoundFX"
	add_child(_sfx)

	_load_save_data()
	MonsterData.preload_pack_textures(current_pack_idx)
	_init_styles()
	_update_layout_metrics()
	get_viewport().size_changed.connect(_on_viewport_size_changed)
	AdManager.banner_resized.connect(_on_banner_resized)
	AdManager.show_banner()
	_build_floor_and_walls()

	_monsters_container = Node2D.new()
	_monsters_container.name = "MonstersContainer"
	_monsters_container.z_index = 10
	add_child(_monsters_container)

	_effects_container = Node2D.new()
	_effects_container.name = "EffectsContainer"
	_effects_container.z_index = 30
	add_child(_effects_container)

	_overlay_node = Node2D.new()
	_overlay_node.name = "GameOverOverlay"
	_overlay_node.z_index = 60
	_overlay_node.draw.connect(_draw_game_over_overlay)
	add_child(_overlay_node)

	_start_new_game()
	if _sfx != null:
		_sfx.start_bgm()
		_sfx.set_bgm_ducked(false)
	print("[GAME] Main scene ready. Saved best score: %d" % best_score)

func _init_styles() -> void:
	_sb_best = StyleBoxFlat.new()
	_sb_best.bg_color = Color("#22143b")
	_sb_best.border_color = Color("#5e35b1")
	_sb_best.set_border_width_all(2)
	_sb_best.set_corner_radius_all(16)

	_sb_next = StyleBoxFlat.new()
	_sb_next.bg_color = Color("#22143b")
	_sb_next.border_color = Color("#8e65f0")
	_sb_next.set_border_width_all(2)
	_sb_next.set_corner_radius_all(16)

	_sb_modal_shadow = StyleBoxFlat.new()
	_sb_modal_shadow.bg_color = Color("#090412")
	_sb_modal_shadow.set_corner_radius_all(28)

	_sb_go_card = StyleBoxFlat.new()
	_sb_go_card.bg_color = Color("#261642")
	_sb_go_card.border_color = Color("#ffca28")
	_sb_go_card.set_border_width_all(4)
	_sb_go_card.set_corner_radius_all(28)

	_sb_go_btn_shadow = StyleBoxFlat.new()
	_sb_go_btn_shadow.bg_color = Color("#1b5e20")
	_sb_go_btn_shadow.set_corner_radius_all(22)

	_sb_go_btn_top = StyleBoxFlat.new()
	_sb_go_btn_top.bg_color = Color("#43a047")
	_sb_go_btn_top.border_color = Color("#a5d6a7")
	_sb_go_btn_top.set_border_width_all(3)
	_sb_go_btn_top.set_corner_radius_all(22)

	_sb_go_home_top = StyleBoxFlat.new()
	_sb_go_home_top.bg_color = Color("#5e35b1")
	_sb_go_home_top.border_color = Color("#b39ddb")
	_sb_go_home_top.set_border_width_all(2)
	_sb_go_home_top.set_corner_radius_all(18)

	_sb_revive_shadow = StyleBoxFlat.new()
	_sb_revive_shadow.bg_color = Color("#8c4a00")
	_sb_revive_shadow.set_corner_radius_all(22)

	_sb_revive_top = StyleBoxFlat.new()
	_sb_revive_top.bg_color = Color("#ff8f00")
	_sb_revive_top.border_color = Color("#ffe082")
	_sb_revive_top.set_border_width_all(3)
	_sb_revive_top.set_corner_radius_all(22)

	_sb_pause_card = StyleBoxFlat.new()
	_sb_pause_card.bg_color = Color("#261642")
	_sb_pause_card.border_color = Color("#8e65f0")
	_sb_pause_card.set_border_width_all(4)
	_sb_pause_card.set_corner_radius_all(28)

	_sb_pause_res = StyleBoxFlat.new()
	_sb_pause_res.bg_color = Color("#43a047")
	_sb_pause_res.border_color = Color("#a5d6a7")
	_sb_pause_res.set_border_width_all(3)
	_sb_pause_res.set_corner_radius_all(22)

	_sb_pause_rst = StyleBoxFlat.new()
	_sb_pause_rst.bg_color = Color("#3949ab")
	_sb_pause_rst.border_color = Color("#9fa8da")
	_sb_pause_rst.set_border_width_all(2)
	_sb_pause_rst.set_corner_radius_all(20)

	_sb_pause_snd_on = StyleBoxFlat.new()
	_sb_pause_snd_on.bg_color = Color("#2e1d52")
	_sb_pause_snd_on.border_color = Color("#4dd0e1")
	_sb_pause_snd_on.set_border_width_all(2)
	_sb_pause_snd_on.set_corner_radius_all(20)

	_sb_pause_snd_off = StyleBoxFlat.new()
	_sb_pause_snd_off.bg_color = Color("#4a1c2e")
	_sb_pause_snd_off.border_color = Color("#ef5350")
	_sb_pause_snd_off.set_border_width_all(2)
	_sb_pause_snd_off.set_corner_radius_all(20)

	_sb_pause_hm = StyleBoxFlat.new()
	_sb_pause_hm.bg_color = Color("#5e35b1")
	_sb_pause_hm.border_color = Color("#b39ddb")
	_sb_pause_hm.set_border_width_all(2)
	_sb_pause_hm.set_corner_radius_all(20)

func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_on_back_requested()

func _on_back_requested() -> void:
	is_dragging = false
	_resume_input_cooldown = 0.25
	if is_game_over:
		_go_home()
	else:
		_toggle_pause()

func _toggle_pause() -> void:
	if is_game_over:
		return
	is_paused = not is_paused
	is_dragging = false
	if not is_paused:
		_resume_input_cooldown = 0.25
	if _sfx != null:
		_sfx.play_pause(is_paused)
		_sfx.set_bgm_ducked(is_paused)
	queue_redraw()

func _go_home() -> void:
	_save_best_score()
	if _sfx != null:
		_sfx.play_click()
	get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")

func _build_floor_and_walls() -> void:
	_walls_body = StaticBody2D.new()
	_walls_body.name = "FloorAndWalls"
	var wall_mat := PhysicsMaterial.new()
	wall_mat.bounce = 0.14
	wall_mat.friction = 0.22
	_walls_body.physics_material_override = wall_mat
	add_child(_walls_body)

	var thickness: float = 100.0
	var wall_top: float = -100.0
	var wall_h: float = screen_h + thickness * 2.0

	# Left Screen Boundary Wall
	var left_col := CollisionShape2D.new()
	left_col.name = "LeftWall"
	var left_shape := RectangleShape2D.new()
	left_shape.size = Vector2(thickness, wall_h)
	left_col.shape = left_shape
	left_col.position = Vector2(wall_left - thickness * 0.5, wall_top + wall_h * 0.5)
	_walls_body.add_child(left_col)

	# Right Screen Boundary Wall
	var right_col := CollisionShape2D.new()
	right_col.name = "RightWall"
	var right_shape := RectangleShape2D.new()
	right_shape.size = Vector2(thickness, wall_h)
	right_col.shape = right_shape
	right_col.position = Vector2(wall_right + thickness * 0.5, wall_top + wall_h * 0.5)
	_walls_body.add_child(right_col)

	# Bottom Floor where monsters land
	var floor_col := CollisionShape2D.new()
	floor_col.name = "FloorWall"
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(screen_w + thickness * 2.0, thickness)
	floor_col.shape = floor_shape
	floor_col.position = Vector2(screen_w * 0.5, floor_y + thickness * 0.5)
	_walls_body.add_child(floor_col)

func _on_banner_resized(_height_px: int) -> void:
	_on_viewport_size_changed()

func _on_viewport_size_changed() -> void:
	_update_layout_metrics()
	if _walls_body != null:
		var thickness: float = 100.0
		var wall_top: float = -100.0
		var wall_h: float = screen_h + thickness * 2.0
		var left_col := _walls_body.get_node_or_null("LeftWall") as CollisionShape2D
		if left_col != null and left_col.shape is RectangleShape2D:
			(left_col.shape as RectangleShape2D).size = Vector2(thickness, wall_h)
			left_col.position = Vector2(wall_left - thickness * 0.5, wall_top + wall_h * 0.5)
		var right_col := _walls_body.get_node_or_null("RightWall") as CollisionShape2D
		if right_col != null and right_col.shape is RectangleShape2D:
			(right_col.shape as RectangleShape2D).size = Vector2(thickness, wall_h)
			right_col.position = Vector2(wall_right + thickness * 0.5, wall_top + wall_h * 0.5)
		var floor_col := _walls_body.get_node_or_null("FloorWall") as CollisionShape2D
		if floor_col != null and floor_col.shape is RectangleShape2D:
			(floor_col.shape as RectangleShape2D).size = Vector2(screen_w + thickness * 2.0, thickness)
			floor_col.position = Vector2(screen_w * 0.5, floor_y + thickness * 0.5)
	queue_redraw()

func _update_layout_metrics() -> void:
	var vp_size := get_viewport_rect().size
	screen_w = maxf(vp_size.x, VIEW_W)
	screen_h = maxf(vp_size.y, VIEW_H)

	var top_safe_vp: float = 0.0
	var bottom_safe_vp: float = 0.0
	var win_size := DisplayServer.window_get_size()
	if win_size.y > 0:
		var safe_rect := DisplayServer.get_display_safe_area()
		if safe_rect.size.y > 0:
			var scale_y: float = screen_h / float(win_size.y)
			top_safe_vp = maxf(0.0, float(safe_rect.position.y) * scale_y)
			bottom_safe_vp = maxf(0.0, float(win_size.y - (safe_rect.position.y + safe_rect.size.y)) * scale_y)

	wall_left = WALL_MARGIN
	wall_right = screen_w - WALL_MARGIN
	hud_top_y = maxf(top_safe_vp + 14.0, 20.0)
	drop_y = hud_top_y + 185.0
	danger_y = drop_y + 125.0
	var banner_space: float = maxf(AdManager.get_banner_height_vp(screen_h), 120.0)
	var nav_bar_reserve: float = maxf(bottom_safe_vp, 96.0)
	AdManager.set_banner_bottom_margin(nav_bar_reserve, screen_h)
	floor_y = screen_h - nav_bar_reserve - banner_space - 22.0

	var modal_y: float = (screen_h - 740.0) * 0.5
	_rect_btn_revive = Rect2((screen_w - 380.0) * 0.5, modal_y + 492.0, 380.0, 74.0)
	_rect_btn_play_again = Rect2(180.0, modal_y + 530.0, 360.0, 86.0)
	_rect_btn_home = Rect2(230.0, modal_y + 636.0, 260.0, 68.0)

	var hud_btn_y: float = hud_top_y + 43.0 - 24.0
	_rect_btn_hud_sound = Rect2(214.0 - 24.0, hud_btn_y, 48.0, 48.0)
	_rect_btn_hud_pause = Rect2((screen_w - 214.0) - 24.0, hud_btn_y, 48.0, 48.0)

	var p_modal_y: float = (screen_h - 520.0) * 0.5
	var p_btn_x: float = (screen_w - 360.0) * 0.5
	_rect_btn_pause_resume = Rect2(p_btn_x, p_modal_y + 116.0, 360.0, 76.0)
	_rect_btn_pause_restart = Rect2(p_btn_x, p_modal_y + 208.0, 360.0, 76.0)
	_rect_btn_pause_sound = Rect2(p_btn_x, p_modal_y + 300.0, 360.0, 76.0)
	_rect_btn_pause_home = Rect2(p_btn_x, p_modal_y + 392.0, 360.0, 76.0)

func _start_new_game() -> void:
	is_game_over = false
	is_paused = false
	_used_revive_this_run = false
	_ad_pending = false
	_celebrated_best = false
	AdManager.notify_run_started()
	if _sfx != null:
		_sfx.set_bgm_ducked(false)
	score = 0
	display_score = 0.0
	is_new_best = false
	combo_count = 0
	combo_timer = 0.0
	max_combo_reached = 1
	total_merges = 0
	highest_tier_reached = 0
	max_danger_ratio = 0.0

	for child in _monsters_container.get_children():
		_monsters_container.remove_child(child)
		child.queue_free()
	for child in _effects_container.get_children():
		_effects_container.remove_child(child)
		child.queue_free()

	_spawn_history.clear()
	_spam_streak = 0
	_time_since_last_drop = 2.0
	_did_drag_this_drop = false
	_last_dropped_monster = null
	_drop_wait_elapsed = 0.0
	current_tier = _pick_spawn_tier(-1)
	_spawn_history.append(current_tier)
	next_tier = _pick_spawn_tier(current_tier)
	_spawn_history.append(next_tier)
	dropper_x = screen_w * 0.5
	_last_tick_x = dropper_x
	can_drop = true
	drop_timer = 0.0
	is_dragging = false
	print("[GAME STATE] New Game started! Pack: '%s'. Current Dropper: Tier %d (%s), Next: Tier %d (%s)" % [
		MonsterData.PACKS[current_pack_idx]["name"],
		current_tier, MonsterData.get_monster_name(current_tier, current_pack_idx),
		next_tier, MonsterData.get_monster_name(next_tier, current_pack_idx)
	])
	queue_redraw()

func _pick_spawn_tier(avoid_tier: int = -1) -> int:
	# If player is clicking turns rapidly (<500ms after cooldown ready),
	# strictly avoid spawning any tier already sitting in the top row of the pile.
	if _spam_streak >= 1 and _monsters_container != null:
		return _pick_anti_spam_tier(avoid_tier)

	# 5 Starter Tiers (0..4) with anti-repetition & anti-consecutive logic
	# Dewdrop (Tier 0), Pinko (Tier 1), Dozer (Tier 2), Tri-Sprout (Tier 3), Plumkin (Tier 4)
	var base_weights: Array[float] = [30.0, 26.0, 22.0, 15.0, 7.0]
	var candidate_weights: Array[float] = []

	for t in range(base_weights.size()):
		var w: float = base_weights[t]

		# 1. Strictly forbid the same monster consecutively
		if t == avoid_tier:
			w = 0.0
		else:
			var h_size: int = _spawn_history.size()
			# 2. Prevent immediate ping-pong (e.g. A -> B -> A)
			if h_size >= 2 and _spawn_history[h_size - 2] == t:
				w *= 0.20

			# 3. Penalize if already appeared frequently in the last 4 spawns
			var recent_count: int = 0
			var depth: int = mini(h_size, 4)
			for k in range(depth):
				if _spawn_history[h_size - 1 - k] == t:
					recent_count += 1
			if recent_count >= 2:
				w *= 0.10
			elif recent_count == 1:
				w *= 0.60

		candidate_weights.append(w)

	var total_w: float = 0.0
	for w in candidate_weights:
		total_w += w

	if total_w <= 0.001:
		for t in range(base_weights.size()):
			if t != avoid_tier:
				return t
		return 0

	var roll: float = randf() * total_w
	var accum: float = 0.0
	for t in range(candidate_weights.size()):
		accum += candidate_weights[t]
		if roll <= accum:
			return t

	return 0

func _pick_anti_spam_tier(avoid_tier: int) -> int:
	var monsters := _monsters_container.get_children()
	var min_y: float = floor_y
	var active_monsters: Array[Monster] = []
	for child in monsters:
		if child is Monster:
			var m := child as Monster
			if is_instance_valid(m) and not m.is_merging:
				active_monsters.append(m)
				if m.sim_pos.y - m.radius < min_y:
					min_y = m.sim_pos.y - m.radius

	# Top row = monsters whose center is within 210px of the highest monster on the board
	var top_row_limit_y: float = min_y + 210.0
	var top_row_counts: Array[int] = [0, 0, 0, 0, 0]
	var total_counts: Array[int] = [0, 0, 0, 0, 0]
	for m in active_monsters:
		if m.tier >= 0 and m.tier <= MonsterData.MAX_SPAWN_TIER:
			total_counts[m.tier] += 1
			if m.sim_pos.y <= top_row_limit_y:
				top_row_counts[m.tier] += 1

	var best_tier: int = 4
	var lowest_risk: float = 1e9

	# Check largest starter tiers first (4 -> 0) so non-matching bulky monsters fill up to danger line
	for t in range(MonsterData.MAX_SPAWN_TIER, -1, -1):
		var risk: float = 0.0
		if t == avoid_tier:
			risk += 500.0
		# Strictly penalize any tier already present in the top row
		risk += float(top_row_counts[t]) * 100.0
		# Also penalize tiers abundant anywhere on the board
		risk += float(total_counts[t]) * 4.0

		var t_r: float = MonsterData.TIER_RADII[t]
		for m in active_monsters:
			if m.tier == t and absf(m.sim_pos.x - dropper_x) < (m.radius + t_r) * 1.55:
				risk += 30.0
			elif m.tier == t + 1 and absf(m.sim_pos.x - dropper_x) < (m.radius + t_r) * 1.35:
				risk += 2.0

		if risk < lowest_risk:
			lowest_risk = risk
			best_tier = t

	return best_tier

func _clamp_dropper_x(raw_x: float) -> float:
	var base_r: float = MonsterData.TIER_RADII[current_tier]
	return clampf(raw_x, wall_left + base_r + 4.0, wall_right - base_r - 4.0)

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		var cpos: Vector2 = get_canvas_transform().affine_inverse() * st.position
		if st.pressed:
			_handle_pointer_down(cpos)
		else:
			_handle_pointer_up(cpos)
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if is_dragging and not is_game_over and not is_paused:
			var cpos: Vector2 = get_canvas_transform().affine_inverse() * sd.position
			if absf(cpos.x - _drag_start_x) >= 28.0:
				_did_drag_this_drop = true
			dropper_x = _clamp_dropper_x(cpos.x)
			if absf(dropper_x - _last_tick_x) >= 58.0:
				_last_tick_x = dropper_x
				if _sfx != null:
					_sfx.play_drag_tick()
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.device == -1:
			return
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var cpos: Vector2 = get_canvas_transform().affine_inverse() * mb.position
			if mb.pressed:
				_handle_pointer_down(cpos)
			else:
				_handle_pointer_up(cpos)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.device == -1:
			return
		if is_dragging and not is_game_over and not is_paused:
			var cpos: Vector2 = get_canvas_transform().affine_inverse() * mm.position
			if absf(cpos.x - _drag_start_x) >= 28.0:
				_did_drag_this_drop = true
			dropper_x = _clamp_dropper_x(cpos.x)

func _handle_pointer_down(pos: Vector2) -> void:
	if _ad_pending:
		return
	if is_game_over:
		var show_revive: bool = (not _used_revive_this_run and AdManager.is_rewarded_ready())
		var modal_y: float = (screen_h - 740.0) * 0.5
		var play_rect: Rect2 = Rect2(180.0, modal_y + 578.0, 360.0, 74.0) if show_revive else _rect_btn_play_again
		var home_rect: Rect2 = Rect2(230.0, modal_y + 662.0, 260.0, 58.0) if show_revive else _rect_btn_home

		if show_revive and _rect_btn_revive.has_point(pos):
			_ad_pending = true
			if _sfx != null:
				_sfx.play_click()
			AdManager.show_rewarded_revive(_on_revive_rewarded, _on_revive_closed)
		elif play_rect.has_point(pos):
			print("[UI] Game Over -> 'Play Again' button pressed")
			if _sfx != null:
				_sfx.play_click()
			_resume_input_cooldown = 0.25
			_ad_pending = true
			AdManager.show_interstitial_if_ready(func() -> void:
				_ad_pending = false
				_start_new_game()
			)
		elif home_rect.has_point(pos):
			print("[UI] Game Over -> 'Home' button pressed")
			_ad_pending = true
			AdManager.show_interstitial_if_ready(func() -> void:
				_ad_pending = false
				_go_home()
			)
		return

	if is_paused:
		if _rect_btn_pause_resume.has_point(pos):
			_toggle_pause()
		elif _rect_btn_pause_restart.has_point(pos):
			if _sfx != null:
				_sfx.play_click()
			_resume_input_cooldown = 0.25
			AdManager.notify_run_ended()
			_ad_pending = true
			AdManager.show_interstitial_if_ready(func() -> void:
				_ad_pending = false
				_start_new_game()
			)
		elif _rect_btn_pause_sound.has_point(pos):
			is_muted = not is_muted
			if _sfx != null:
				_sfx.muted = is_muted
				if not is_muted:
					_sfx.play_click()
			_save_best_score()
			queue_redraw()
		elif _rect_btn_pause_home.has_point(pos):
			_go_home()
		return

	if _resume_input_cooldown > 0.0:
		return

	if _rect_btn_hud_sound.grow(8.0).has_point(pos):
		is_muted = not is_muted
		_resume_input_cooldown = 0.20
		is_dragging = false
		if _sfx != null:
			_sfx.muted = is_muted
			if not is_muted:
				_sfx.play_click()
		_save_best_score()
		queue_redraw()
		return

	if _rect_btn_hud_pause.grow(8.0).has_point(pos):
		_toggle_pause()
		return

	# Drag monster left and right anywhere on screen
	is_dragging = true
	_drag_start_x = pos.x
	_did_drag_this_drop = false
	dropper_x = _clamp_dropper_x(pos.x)
	print("[INPUT] Pointer Down at (%.1f, %.1f) -> Dropper set to X: %.1f" % [pos.x, pos.y, dropper_x])

func _handle_pointer_up(pos: Vector2) -> void:
	if is_game_over or is_paused or _resume_input_cooldown > 0.0:
		is_dragging = false
		return
	if is_dragging:
		is_dragging = false
		dropper_x = _clamp_dropper_x(pos.x)
		print("[INPUT] Pointer Up at (%.1f, %.1f) -> can_drop: %s" % [pos.x, pos.y, str(can_drop)])
		if can_drop:
			_drop_current_monster()

func _drop_current_monster() -> void:
	can_drop = false
	drop_timer = DROP_COOLDOWN_TIME
	if _sfx != null:
		_sfx.play_drop(current_tier)
	Input.vibrate_handheld(12)

	# Fast click: within 1.0s after cooldown becomes ready (0.52s + 1.00s = 1.52s)
	var is_fast_click: bool = (_time_since_last_drop < DROP_COOLDOWN_TIME + 1.00)
	var is_unaimed: bool = (not _did_drag_this_drop and _time_since_last_drop < 1.65)
	if is_fast_click or is_unaimed:
		_spam_streak = mini(_spam_streak + 1, 10)
	else:
		_spam_streak = 0
	_time_since_last_drop = 0.0
	_did_drag_this_drop = false
	# Single-drop cascade combos: starting a new drop resets the previous drop's combo chain
	combo_count = 0
	combo_timer = 0.0

	var spawn_pos := Vector2(_clamp_dropper_x(dropper_x), drop_y)
	print("[DROP] Dropped Tier %d (%s) at (%.1f, %.1f)" % [
		current_tier, MonsterData.get_monster_name(current_tier, current_pack_idx), spawn_pos.x, spawn_pos.y
	])
	var m: Monster = _spawn_monster(current_tier, spawn_pos, false)
	_last_dropped_monster = m
	_drop_wait_elapsed = 0.0
	m.sim_pos = spawn_pos
	m.sim_vel = Vector2(0.0, 260.0)
	m.sim_rot = 0.0
	m.angular_velocity = 0.0
	m.linear_velocity = m.sim_vel

	if current_tier > highest_tier_reached:
		highest_tier_reached = current_tier

	current_tier = next_tier
	next_tier = _pick_spawn_tier(current_tier)
	_spawn_history.append(next_tier)
	if _spawn_history.size() > 8:
		_spawn_history.pop_front()
	dropper_x = _clamp_dropper_x(dropper_x)
	print("[DROP] Next prepared: Tier %d (%s), Dropper now: Tier %d (%s)" % [
		next_tier, MonsterData.get_monster_name(next_tier, current_pack_idx),
		current_tier, MonsterData.get_monster_name(current_tier, current_pack_idx)
	])

func _spawn_monster(tier: int, pos: Vector2, is_merged: bool) -> Monster:
	var m: Monster = _monster_scene.instantiate() as Monster
	m.tier = tier
	m.pack_idx = current_pack_idx
	m.position = pos
	m.sim_pos = pos
	m.sim_rot = 0.0
	m.setup_monster(tier, current_pack_idx, is_merged)
	m.merge_requested.connect(_on_monster_merge_requested)
	m.bounce_occurred.connect(_on_monster_bounce)
	_monsters_container.add_child(m)
	print("[SPAWN] Monster spawned: Tier %d (%s) at (%.1f, %.1f), merged=%s, radius=%.1f" % [
		tier, MonsterData.get_monster_name(tier, current_pack_idx), pos.x, pos.y, str(is_merged), m.radius
	])
	return m

func _on_monster_bounce(speed: float) -> void:
	if _sfx != null:
		_sfx.play_bounce(speed)

func _on_monster_merge_requested(monster_a: Monster, monster_b: Monster) -> void:
	if is_game_over:
		return
	if not is_instance_valid(monster_a) or not is_instance_valid(monster_b):
		return
	if monster_a.is_merging or monster_b.is_merging:
		return
	if monster_a.tier != monster_b.tier:
		return

	print("[MERGE DETECTED] Pair of Tier %d (%s) colliding -> Scheduling merge" % [
		monster_a.tier, MonsterData.get_monster_name(monster_a.tier, current_pack_idx)
	])
	# Mark immediately to prevent duplicate collision events in the same frame
	monster_a.is_merging = true
	monster_b.is_merging = true
	call_deferred("_execute_merge", monster_a, monster_b)

func _execute_merge(monster_a: Monster, monster_b: Monster) -> void:
	if is_game_over:
		return
	if not is_instance_valid(monster_a) or not is_instance_valid(monster_b):
		return
	if monster_a.is_queued_for_deletion() or monster_b.is_queued_for_deletion():
		return

	var merged_tier: int = monster_a.tier
	var mid_pos: Vector2 = (monster_a.sim_pos + monster_b.sim_pos) * 0.5

	monster_a.queue_free()
	monster_b.queue_free()

	if combo_timer > 0.0:
		combo_count += 1
	else:
		combo_count = 1
	combo_timer = COMBO_WINDOW_TIME
	if combo_count > max_combo_reached:
		max_combo_reached = combo_count
	total_merges += 1

	var base_pts: int = MonsterData.TIER_SCORES[merged_tier]
	var combo_bonus: int = int(round(float(base_pts) * (1.0 + float(combo_count - 1) * 0.25)))
	_add_score(combo_bonus)

	var next_t: int = merged_tier + 1
	if next_t < MonsterData.TIER_COUNT:
		var new_r: float = MonsterData.TIER_RADII[next_t]
		var clamped_pos := Vector2(
			clampf(mid_pos.x, wall_left + new_r + 2.0, wall_right - new_r - 2.0),
			minf(mid_pos.y, floor_y - new_r - 2.0)
		)
		print("[MERGE EXECUTED] Merged 2x Tier %d -> New Tier %d (%s)! +%d pts, Combo: x%d" % [
			merged_tier, next_t, MonsterData.get_monster_name(next_t, current_pack_idx), combo_bonus, combo_count
		])
		var spawned: Monster = _spawn_monster(next_t, clamped_pos, true)
		spawned.sim_pos = clamped_pos
		spawned.sim_vel = Vector2(0.0, -60.0)
		spawned.sim_rot = 0.0
		spawned.linear_velocity = spawned.sim_vel
		spawned.angular_velocity = 0.0

		if next_t > highest_tier_reached:
			highest_tier_reached = next_t
			if _sfx != null:
				_sfx.play_powerup()

		var col: Color = MonsterData.get_monster_color(next_t, current_pack_idx)
		_spawn_merge_effect(clamped_pos, col, new_r, combo_bonus, combo_count)
		if _sfx != null:
			_sfx.play_merge(next_t, combo_count)
		Input.vibrate_handheld(clampi(18 + next_t * 3 + combo_count * 4, 18, 60))
		shake_strength = maxf(shake_strength, clampf(2.0 + float(next_t) * 0.85, 2.5, 11.0))
	else:
		print("[MEGA MERGE] MAXIMUM TIER %d EVOLVED! Boss points: +%d, Combo: x%d" % [
			merged_tier, combo_bonus, combo_count
		])
		var boss_col: Color = MonsterData.get_monster_color(MonsterData.TIER_COUNT - 1, current_pack_idx)
		var boss_r: float = MonsterData.TIER_RADII[MonsterData.TIER_COUNT - 1]
		_spawn_merge_effect(mid_pos, boss_col, boss_r, combo_bonus, combo_count)
		if _sfx != null:
			_sfx.play_mega_merge()
		Input.vibrate_handheld(65)
		shake_strength = 16.0

func _spawn_merge_effect(pos: Vector2, col: Color, radius: float, points: int, combo: int) -> void:
	var fx := MergeEffect.new()
	_effects_container.add_child(fx)
	fx.setup(pos, col, radius, points, combo)

func _add_score(points: int) -> void:
	var prev_best := best_score
	score += points
	print("[SCORE] +%d pts -> Current Score: %d (Best: %d)" % [points, score, best_score])
	if score > best_score:
		best_score = score
		is_new_best = true
		if not _celebrated_best and prev_best > 0:
			_celebrated_best = true
			if _sfx != null:
				_sfx.play_new_best()
			Input.vibrate_handheld(35)
		_save_best_score()
		print("[SCORE] *** NEW HIGH SCORE: %d ***" % best_score)

func _process(delta: float) -> void:
	if _resume_input_cooldown > 0.0:
		_resume_input_cooldown = maxf(0.0, _resume_input_cooldown - delta)

	if is_paused:
		return

	bg_time += delta
	if not is_game_over:
		_time_since_last_drop += delta

	display_score = lerpf(display_score, float(score), minf(delta * 12.0, 1.0))
	if absf(display_score - float(score)) < 0.5:
		display_score = float(score)

	if not can_drop and not is_game_over:
		drop_timer -= delta
		_drop_wait_elapsed += delta
		var settled := (
			_last_dropped_monster == null
			or not is_instance_valid(_last_dropped_monster)
			or _last_dropped_monster.has_landed
			or _last_dropped_monster.is_merging
			or _drop_wait_elapsed >= 1.35
		)
		if drop_timer <= 0.0 and settled:
			can_drop = true
			_last_dropped_monster = null

	if combo_timer > 0.0:
		combo_timer = maxf(0.0, combo_timer - delta)
		if combo_timer <= 0.0:
			combo_count = 0

	if warning_sound_cooldown > 0.0:
		warning_sound_cooldown -= delta

	if shake_strength > 0.05:
		position = Vector2(
			randf_range(-shake_strength, shake_strength),
			randf_range(-shake_strength, shake_strength)
		)
		shake_strength = lerpf(shake_strength, 0.0, minf(delta * 10.0, 1.0))
	else:
		position = Vector2.ZERO
		shake_strength = 0.0

	queue_redraw()

func _physics_process(raw_delta: float) -> void:
	if is_game_over or is_paused:
		return
	var delta := minf(raw_delta, 0.033)

	var monsters: Array[Monster] = []
	for child in _monsters_container.get_children():
		if child is Monster:
			var m := child as Monster
			if is_instance_valid(m) and not m.is_queued_for_deletion() and not m.is_merging:
				monsters.append(m)

	var count := monsters.size()
	if count == 0:
		return

	# Step 1: Advance gravity & velocity for all monsters
	var prev_positions: Array[Vector2] = []
	prev_positions.resize(count)
	for i in range(count):
		var m: Monster = monsters[i]
		prev_positions[i] = m.sim_pos

		# Continuous downward gravity
		m.sim_vel.y += 980.0 * m.gravity_scale * delta
		if not m.has_landed and m.life_time < 0.35 and m.sim_vel.y < 260.0:
			m.sim_vel.y = maxf(m.sim_vel.y + 450.0 * delta, 260.0)

		m.sim_pos += m.sim_vel * delta

		var min_x: float = wall_left + m.radius + 1.0
		var max_x: float = wall_right - m.radius - 1.0
		var floor_limit: float = floor_y - m.radius

		if m.sim_pos.x < min_x:
			m.sim_pos.x = min_x
			if m.sim_vel.x < 0.0:
				m.sim_vel.x = -m.sim_vel.x * 0.15
		elif m.sim_pos.x > max_x:
			m.sim_pos.x = max_x
			if m.sim_vel.x > 0.0:
				m.sim_vel.x = -m.sim_vel.x * 0.15

		if m.sim_pos.y >= floor_limit:
			m.sim_pos.y = floor_limit
			if m.sim_vel.y > 0.0:
				m.sim_vel.y = 0.0
			m.sim_vel.x = move_toward(m.sim_vel.x, 0.0, 850.0 * delta)
			if absf(m.sim_vel.x) < 14.0:
				m.sim_vel.x = 0.0
			if not m.has_landed:
				m.has_landed = true
				var spd := m.sim_vel.length()
				if spd > 140.0:
					m.play_impact_squash(spd)
					_on_monster_bounce(spd)
		else:
			m.sim_vel.x = move_toward(m.sim_vel.x, 0.0, 160.0 * delta)
			if absf(m.sim_vel.x) < 8.0:
				m.sim_vel.x = 0.0

	# Step 2: 8 Relaxation Passes of Damped Anti-Overlap Circle Solver
	for pass_idx in range(8):
		for i in range(count):
			var ma: Monster = monsters[i]
			if not is_instance_valid(ma) or ma.is_merging:
				continue

			for j in range(i + 1, count):
				var mb: Monster = monsters[j]
				if not is_instance_valid(mb) or mb.is_merging:
					continue

				var delta_pos := mb.sim_pos - ma.sim_pos
				var min_dist: float = ma.radius + mb.radius

				# Same tier monsters: Trigger merge on touch (squared-distance broadphase)
				if ma.tier == mb.tier:
					var merge_thr := min_dist + 0.8
					if delta_pos.length_squared() <= merge_thr * merge_thr:
						_on_monster_merge_requested(ma, mb)
						break
					continue

				# Different tier monsters: Squared-distance broadphase skips sqrt for non-overlapping pairs
				var dist_sq := delta_pos.length_squared()
				if dist_sq < min_dist * min_dist:
					var dist := sqrt(dist_sq)
					var overlap: float = min_dist - dist
					# Contact deadzone / slop: ignore sub-pixel micro overlaps to prevent chain vibration
					if overlap <= 0.15:
						continue

					var normal: Vector2 = delta_pos / dist if dist > 0.001 else Vector2(0.0, -1.0)
					var a_on_floor := (ma.sim_pos.y >= floor_y - ma.radius - 2.0)
					var b_on_floor := (mb.sim_pos.y >= floor_y - mb.radius - 2.0)

					# Break symmetry only for active falling impacts that are almost perfectly vertical
					if absf(delta_pos.x) < 2.0 and ((not a_on_floor and ma.sim_vel.y > 60.0) or (not b_on_floor and mb.sim_vel.y > 60.0)):
						var room_left := minf(ma.sim_pos.x - wall_left, mb.sim_pos.x - wall_left)
						var room_right := minf(wall_right - ma.sim_pos.x, wall_right - mb.sim_pos.x)
						var dir_sign := 1.0 if room_right >= room_left else -1.0
						delta_pos.x = 2.0 * dir_sign
						dist = delta_pos.length()
						normal = delta_pos / dist

					# Grounded monsters resist horizontal displacement (ground friction stability)
					var eff_mass_a: float = ma.mass * (3.5 if a_on_floor else 1.0)
					var eff_mass_b: float = mb.mass * (3.5 if b_on_floor else 1.0)
					var total_mass: float = eff_mass_a + eff_mass_b
					var ratio_a: float = eff_mass_b / total_mass
					var ratio_b: float = eff_mass_a / total_mass

					# Relaxation damping: smoothly resolve overlap without acoustic shockwaves
					var move_amt: float = (overlap - 0.10) * 0.85

					ma.sim_pos -= normal * (move_amt * ratio_a)
					mb.sim_pos += normal * (move_amt * ratio_b)

					# Clamp inside container walls and floor
					ma.sim_pos.x = clampf(ma.sim_pos.x, wall_left + ma.radius + 1.0, wall_right - ma.radius - 1.0)
					ma.sim_pos.y = minf(ma.sim_pos.y, floor_y - ma.radius)
					mb.sim_pos.x = clampf(mb.sim_pos.x, wall_left + mb.radius + 1.0, wall_right - mb.radius - 1.0)
					mb.sim_pos.y = minf(mb.sim_pos.y, floor_y - mb.radius)

					if pass_idx == 0:
						var rel_vel := mb.sim_vel - ma.sim_vel
						var v_norm := rel_vel.dot(normal)
						if v_norm < -50.0:
							# High-speed impact bounce
							var bounce_factor: float = 0.08 if v_norm < -120.0 else 0.0
							var impulse := -(1.0 + bounce_factor) * v_norm
							ma.sim_vel -= normal * (impulse * ratio_a)
							mb.sim_vel += normal * (impulse * ratio_b)
						elif v_norm < 0.0:
							# Resting contact damping: absorb relative velocity along normal to stop vibration
							ma.sim_vel -= normal * (v_norm * ratio_a * 0.7)
							mb.sim_vel += normal * (v_norm * ratio_b * 0.7)

					ma.has_landed = true
					mb.has_landed = true

	# Step 3: Commit final non-overlapping positions & rotation to nodes and PhysicsServer2D
	for i in range(count):
		var m: Monster = monsters[i]
		if not is_instance_valid(m) or m.is_merging:
			continue
		var move_delta: Vector2 = m.sim_pos - prev_positions[i]
		var on_floor := (m.sim_pos.y >= floor_y - m.radius - 1.0)

		if on_floor:
			m.sim_rot = 0.0
			if absf(m.sim_vel.x) < 16.0:
				m.sim_vel.x = 0.0
		elif m.has_landed:
			# Rotate only when actively falling downward AND rolling left/right off another monster
			if move_delta.y > 0.35 and absf(move_delta.x) > 0.50:
				m.sim_rot += clampf((move_delta.x / m.radius) * 0.45, -0.05, 0.05)
			# Resting sleep damping: zero out lingering micro-velocities in crowded stacks
			if m.sim_vel.length() < 18.0:
				m.sim_vel = Vector2.ZERO

		m.global_position = m.sim_pos
		m.rotation = m.sim_rot
		m.linear_velocity = m.sim_vel
		m.angular_velocity = 0.0

		PhysicsServer2D.body_set_state(
			m.get_rid(),
			PhysicsServer2D.BODY_STATE_TRANSFORM,
			Transform2D(m.sim_rot, m.sim_pos)
		)
		PhysicsServer2D.body_set_state(
			m.get_rid(),
			PhysicsServer2D.BODY_STATE_LINEAR_VELOCITY,
			m.sim_vel
		)

	# 2. Danger Line evaluation
	var highest_danger: float = 0.0
	for m in monsters:
		if not is_instance_valid(m) or m.is_merging:
			continue
		if m.has_landed and m.life_time > 0.6:
			var top_edge: float = m.sim_pos.y - m.radius * 0.70
			if top_edge < danger_y:
				m.danger_time += delta
				var ratio := clampf(m.danger_time / DANGER_LIMIT_TIME, 0.0, 1.0)
				if ratio > highest_danger:
					highest_danger = ratio
				if m.danger_time >= DANGER_LIMIT_TIME:
					_trigger_game_over()
					return
			else:
				m.danger_time = maxf(0.0, m.danger_time - delta * 1.5)
		else:
			m.danger_time = 0.0

	max_danger_ratio = highest_danger
	if max_danger_ratio > 0.35 and warning_sound_cooldown <= 0.0:
		warning_sound_cooldown = 0.55
		_sfx.play_warning()

func _trigger_game_over() -> void:
	if is_game_over:
		return
	is_game_over = true
	is_dragging = false
	AdManager.notify_run_ended()
	print("[GAME OVER] Triggered! Final Score: %d, Merges: %d, Highest Tier: %d (%s), Max Combo: x%d" % [
		score, total_merges, highest_tier_reached, MonsterData.get_monster_name(highest_tier_reached, current_pack_idx), max_combo_reached
	])
	if _sfx != null:
		_sfx.play_game_over()
		_sfx.set_bgm_ducked(true)
	Input.vibrate_handheld(60)
	_save_best_score()
	queue_redraw()

func _on_revive_rewarded() -> void:
	_ad_pending = false
	_used_revive_this_run = true
	is_game_over = false
	is_dragging = false
	can_drop = true
	drop_timer = 0.0
	_last_dropped_monster = null
	max_danger_ratio = 0.0
	_resume_input_cooldown = 0.30

	# Clear up to 4 topmost monsters near/above the danger line so the player can continue cleanly
	var active: Array[Monster] = []
	for child in _monsters_container.get_children():
		if child is Monster:
			var m := child as Monster
			if is_instance_valid(m) and not m.is_merging:
				m.danger_time = 0.0
				active.append(m)

	active.sort_custom(func(a: Monster, b: Monster) -> bool:
		return (a.sim_pos.y - a.radius) < (b.sim_pos.y - b.radius)
	)

	var cleared: int = 0
	for m in active:
		if cleared >= 4 and (m.sim_pos.y - m.radius) >= danger_y + 40.0:
			break
		if (m.sim_pos.y - m.radius) < danger_y + 120.0 or cleared < 3:
			var col: Color = MonsterData.get_monster_color(m.tier, current_pack_idx)
			_spawn_merge_effect(m.sim_pos, col, m.radius, 0, 1)
			m.is_merging = true
			m.queue_free()
			cleared += 1

	if _sfx != null:
		_sfx.play_powerup()
		_sfx.set_bgm_ducked(false)
	Input.vibrate_handheld(40)
	queue_redraw()

func _on_revive_closed() -> void:
	_ad_pending = false
	queue_redraw()

func _load_save_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score = int(cfg.get_value("stats", "best_score", 0))
		current_pack_idx = clampi(int(cfg.get_value("stats", "pack_idx", 0)), 0, MonsterData.PACKS.size() - 1)
		is_muted = bool(cfg.get_value("settings", "muted", false))
		if _sfx != null:
			_sfx.muted = is_muted

func _save_best_score() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		cfg = ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.set_value("stats", "pack_idx", current_pack_idx)
	var m: bool = _sfx.muted if _sfx != null else is_muted
	cfg.set_value("settings", "muted", m)
	cfg.save(SAVE_PATH)

func _draw() -> void:
	var font_reg: Font = MonsterData.get_font(false)
	var screen_size := get_viewport_rect().size
	var screen_w := maxf(screen_size.x, VIEW_W)
	var screen_h := maxf(screen_size.y, VIEW_H)

	# 1. Clean Background
	draw_rect(Rect2(-100, -100, screen_w + 200, screen_h + 200), Color("#1a1030"))

	# Side Boundary Borders (Left & Right walls)
	draw_rect(Rect2(0, 0, wall_left, floor_y), Color("#2d1b4e"))
	draw_line(Vector2(wall_left, 0), Vector2(wall_left, floor_y), Color("#8e65f0"), 4.0)
	draw_rect(Rect2(wall_right, 0, screen_w - wall_right, floor_y), Color("#2d1b4e"))
	draw_line(Vector2(wall_right, 0), Vector2(wall_right, floor_y), Color("#8e65f0"), 4.0)

	# 2. Floor at the Bottom where monsters land
	draw_rect(Rect2(0, floor_y, screen_w, screen_h - floor_y + 100), Color("#2d1b4e"))
	draw_rect(Rect2(0, floor_y, screen_w, 18), Color("#8e65f0"))
	draw_line(Vector2(0, floor_y), Vector2(screen_w, floor_y), Color("#d1c4e9"), 4.0)


	# 3. Danger Line (with warning flash when monsters stack high)
	var danger_col := Color(1.0, 0.25, 0.3, 0.65 + max_danger_ratio * 0.35) if max_danger_ratio > 0.05 else Color(1.0, 1.0, 1.0, 0.14)
	var cur_x: float = wall_left + 12.0
	while cur_x < wall_right - 12.0:
		var end_x := minf(cur_x + 18.0, wall_right - 12.0)
		draw_line(Vector2(cur_x, danger_y), Vector2(end_x, danger_y), danger_col, 3.5 if max_danger_ratio <= 0.1 else 5.5)
		cur_x += 30.0

	if max_danger_ratio > 0.15 and font_reg != null:
		var warn_pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.015)
		draw_string_outline(font_reg, Vector2(0, danger_y - 10), "! DANGER !", HORIZONTAL_ALIGNMENT_CENTER, screen_w, 20, 5, Color(0.2, 0.0, 0.0, warn_pulse))
		draw_string(font_reg, Vector2(0, danger_y - 10), "! DANGER !", HORIZONTAL_ALIGNMENT_CENTER, screen_w, 20, Color(1.0, 0.2, 0.3, warn_pulse))

	# 4. Top HUD: BEST Score (Left), Current Score (Center), NEXT Monster (Right)
	if font_reg != null:
		var card_w: float = 116.0
		var card_h: float = 86.0
		var card_y: float = hud_top_y
		var pad_x: float = 14.0

		var best_card_x: float = wall_left + pad_x
		var next_card_x: float = wall_right - card_w - pad_x

		# Best Score Card (Top Left)
		draw_style_box(_sb_best, Rect2(best_card_x, card_y, card_w, card_h))
		draw_string(font_reg, Vector2(best_card_x, card_y + 22.0), "BEST", HORIZONTAL_ALIGNMENT_CENTER, card_w, 13, Color("#b39ddb"))
		draw_string_outline(font_reg, Vector2(best_card_x, card_y + 64.0), str(best_score), HORIZONTAL_ALIGNMENT_CENTER, card_w, 24, 6, Color("#0d051a"))
		draw_string(font_reg, Vector2(best_card_x, card_y + 64.0), str(best_score), HORIZONTAL_ALIGNMENT_CENTER, card_w, 24, Color("#4dd0e1"))

		# Current Score (Center - Cleanly separated label and hero score count)
		var score_str := str(int(round(display_score)))
		var lbl_score_y := card_y + 20.0
		var val_score_y := card_y + 82.0
		draw_string_outline(font_reg, Vector2(0, lbl_score_y), "SCORE", HORIZONTAL_ALIGNMENT_CENTER, screen_w, 13, 4, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, lbl_score_y), "SCORE", HORIZONTAL_ALIGNMENT_CENTER, screen_w, 13, Color("#b39ddb"))
		draw_string_outline(font_reg, Vector2(0, val_score_y), score_str, HORIZONTAL_ALIGNMENT_CENTER, screen_w, 44, 7, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, val_score_y), score_str, HORIZONTAL_ALIGNMENT_CENTER, screen_w, 44, Color("#ffdf5d"))

		# Live Combo Badge & Timer Bar below Score
		if combo_count >= 2 and combo_timer > 0.0:
			var combo_ratio := clampf(combo_timer / COMBO_WINDOW_TIME, 0.0, 1.0)
			var pulse := 1.0 + 0.06 * sin(bg_time * 16.0)
			var c_text := "COMBO x%d!" % combo_count
			var c_y := card_y + 108.0
			draw_string_outline(font_reg, Vector2(0, c_y), c_text, HORIZONTAL_ALIGNMENT_CENTER, screen_w, int(17 * pulse), 5, Color("#1a0612"))
			draw_string(font_reg, Vector2(0, c_y), c_text, HORIZONTAL_ALIGNMENT_CENTER, screen_w, int(17 * pulse), Color("#ff7043"))
			var bar_w := 120.0
			var bar_x := (screen_w - bar_w) * 0.5
			draw_rect(Rect2(bar_x, c_y + 6.0, bar_w, 5.0), Color(0.1, 0.04, 0.18, 0.7))
			draw_rect(Rect2(bar_x, c_y + 6.0, bar_w * combo_ratio, 5.0), Color("#ffab40"))

		# NEXT Monster Preview Card (Top Right)
		draw_style_box(_sb_next, Rect2(next_card_x, card_y, card_w, card_h))
		draw_string(font_reg, Vector2(next_card_x, card_y + 22.0), "NEXT", HORIZONTAL_ALIGNMENT_CENTER, card_w, 13, Color("#ffd54f"))

		# Draw Next Monster Icon inside Card (perfectly centered horizontally & vertically in preview slot)
		var next_mid: int = MonsterData.get_monster_id(next_tier, current_pack_idx)
		var next_tex: Texture2D = MonsterData.get_texture(next_mid)
		if next_tex != null:
			var center_next := Vector2(next_card_x + card_w * 0.5, card_y + 54.0)
			var preview_r: float = 23.0
			draw_circle(center_next, preview_r + 2.0, Color(0.12, 0.07, 0.22, 0.65))
			var tf_next: Dictionary = MonsterData.get_sprite_transform_for_radius(next_mid, preview_r)
			var sc_next: Vector2 = tf_next["scale"]
			var off_next: Vector2 = tf_next["offset"]
			draw_set_transform(center_next + off_next, 0.0, sc_next)
			draw_texture(next_tex, -next_tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

		# HUD Sound On/Off Button (Left of Score)
		var snd_c := _rect_btn_hud_sound.get_center()
		draw_circle(snd_c, 22.0, Color("#22143b"))
		draw_arc(snd_c, 22.0, 0.0, TAU, 28, Color("#5e35b1") if not is_muted else Color("#ef5350"), 2.0, true)
		var spk_col := Color("#b39ddb")
		var ox := snd_c.x - (3.0 if not is_muted else 0.0)
		var oy := snd_c.y
		draw_rect(Rect2(ox - 6.0, oy - 5.0, 5.0, 10.0), spk_col)
		var cone := PackedVector2Array([
			Vector2(ox - 1.0, oy - 5.0),
			Vector2(ox + 5.0, oy - 10.0),
			Vector2(ox + 5.0, oy + 10.0),
			Vector2(ox - 1.0, oy + 5.0)
		])
		draw_colored_polygon(cone, spk_col)
		if not is_muted:
			draw_arc(Vector2(ox + 4.0, oy), 6.0, -0.65, 0.65, 8, spk_col, 2.2)
			draw_arc(Vector2(ox + 4.0, oy), 11.0, -0.65, 0.65, 8, spk_col, 2.2)
		else:
			draw_line(snd_c + Vector2(-11.0, -11.0), snd_c + Vector2(11.0, 11.0), Color("#ef5350"), 2.8)

		# HUD Pause Button (Right of Score)
		var pause_c := _rect_btn_hud_pause.get_center()
		draw_circle(pause_c, 22.0, Color("#22143b"))
		draw_arc(pause_c, 22.0, 0.0, TAU, 28, Color("#8e65f0"), 2.0, true)
		var bar_col := Color("#ffd54f")
		draw_rect(Rect2(pause_c.x - 6.0, pause_c.y - 7.0, 4.0, 14.0), bar_col)
		draw_rect(Rect2(pause_c.x + 2.0, pause_c.y - 7.0, 4.0, 14.0), bar_col)

	# 5. Monster at Top Position (Drag Left/Right, Release to Drop)
	if not is_game_over:
		_draw_top_monster()

	# 6. Game Over Overlay
	if _overlay_node != null:
		_overlay_node.queue_redraw()

func _draw_top_monster() -> void:
	var dx: float = _clamp_dropper_x(dropper_x)
	var r: float = MonsterData.TIER_RADII[current_tier]
	var col: Color = MonsterData.get_monster_color(current_tier, current_pack_idx)

	# Subtle horizontal track line showing the drag rail at drop_y
	draw_line(Vector2(wall_left + 16.0, drop_y), Vector2(wall_right - 16.0, drop_y), Color(1.0, 1.0, 1.0, 0.08), 3.0)

	# Vertical dotted aim line down to the floor
	if can_drop:
		var mid: int = MonsterData.get_monster_id(current_tier, current_pack_idx)
		var base_r: float = MonsterData.TIER_RADII[current_tier]

		var step_y: float = drop_y + base_r + 10.0
		while step_y < floor_y - 12.0:
			draw_circle(Vector2(dx, step_y), 3.0, Color(col.r, col.g, col.b, 0.45 if is_dragging else 0.25))
			step_y += 22.0

		# Monster ready to drop at top position (gentle breathing + bobbing)
		var tex: Texture2D = MonsterData.get_texture(mid)
		if tex != null:
			var tf: Dictionary = MonsterData.get_sprite_transform_for_radius(mid, base_r)
			var breath := 1.0 + 0.035 * sin(bg_time * 4.5)
			var bob_y := sin(bg_time * 3.5) * 3.0
			var sc: Vector2 = tf["scale"] * breath
			var off: Vector2 = tf["offset"]
			draw_set_transform(Vector2(dx, drop_y + bob_y) + off, 0.0, sc)
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_game_over_overlay() -> void:
	if _overlay_node == null:
		return
	if is_paused and not is_game_over:
		_draw_pause_overlay()
		return
	if not is_game_over:
		return
	var font_reg: Font = MonsterData.get_font(false)
	var font_ita: Font = MonsterData.get_font(true)

	_overlay_node.draw_rect(Rect2(-100, -100, screen_w + 200, screen_h + 200), Color(0.05, 0.02, 0.11, 0.84))

	var modal_y: float = (screen_h - 740.0) * 0.5
	var modal := Rect2(84, modal_y, 552, 740)
	_overlay_node.draw_style_box(_sb_modal_shadow, Rect2(modal.position + Vector2(0, 10), modal.size))
	_overlay_node.draw_style_box(_sb_go_card, modal)

	if font_reg != null:
		_overlay_node.draw_string_outline(font_reg, Vector2(modal.position.x, modal.position.y + 74), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 42, 10, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 74), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 42, Color("#ff5252"))

		if is_new_best and font_ita != null:
			_overlay_node.draw_string_outline(font_ita, Vector2(modal.position.x, modal.position.y + 114), "NEW BEST SCORE!", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 20, 6, Color("#0d051a"))
			_overlay_node.draw_string(font_ita, Vector2(modal.position.x, modal.position.y + 114), "NEW BEST SCORE!", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 20, Color("#ffdf5d"))

		_overlay_node.draw_string_outline(font_reg, Vector2(modal.position.x, modal.position.y + 162.0), "SCORE", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 16, 4, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 162.0), "SCORE", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 16, Color("#b39ddb"))
		_overlay_node.draw_string_outline(font_reg, Vector2(modal.position.x, modal.position.y + 226.0), str(score), HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 48, 8, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 226.0), str(score), HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 48, Color.WHITE)

		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 272.0), "BEST: %d" % best_score, HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 18, Color("#4dd0e1"))

	var center_m := Vector2(VIEW_W * 0.5, modal.position.y + 395.0)
	var col_m: Color = MonsterData.get_monster_color(highest_tier_reached, current_pack_idx)
	_overlay_node.draw_circle(center_m, 72.0, Color(col_m.r, col_m.g, col_m.b, 0.28))
	_overlay_node.draw_arc(center_m, 72.0, 0.0, TAU, 48, Color("#ffca28"), 3.0, true)

	var mid: int = MonsterData.get_monster_id(highest_tier_reached, current_pack_idx)
	var tex: Texture2D = MonsterData.get_texture(mid)
	if tex != null:
		var tf: Dictionary = MonsterData.get_sprite_transform_for_radius(mid, 58.0)
		var sc: Vector2 = tf["scale"]
		var off: Vector2 = tf["offset"]
		_overlay_node.draw_set_transform(center_m + off, 0.0, sc)
		_overlay_node.draw_texture(tex, -tex.get_size() * 0.5)
		_overlay_node.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	var show_revive: bool = (not _used_revive_this_run and AdManager.is_rewarded_ready())
	var play_rect: Rect2 = Rect2(180.0, modal_y + 578.0, 360.0, 74.0) if show_revive else _rect_btn_play_again
	var home_rect: Rect2 = Rect2(230.0, modal_y + 662.0, 260.0, 58.0) if show_revive else _rect_btn_home

	# Optional Rewarded Revive Button (1 per run)
	if show_revive:
		_overlay_node.draw_style_box(_sb_revive_shadow, Rect2(_rect_btn_revive.position + Vector2(0, 5), _rect_btn_revive.size))
		_overlay_node.draw_style_box(_sb_revive_top, _rect_btn_revive)
		if font_reg != null:
			var rvy := _rect_btn_revive.position.y + _rect_btn_revive.size.y * 0.5 + 8.0
			_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_revive.position.x, rvy), "REVIVE (WATCH AD)", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_revive.size.x, 21, 6, Color("#3e1e00"))
			_overlay_node.draw_string(font_reg, Vector2(_rect_btn_revive.position.x, rvy), "REVIVE (WATCH AD)", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_revive.size.x, 21, Color.WHITE)

	# Play Again Button
	_overlay_node.draw_style_box(_sb_go_btn_shadow, Rect2(play_rect.position + Vector2(0, 6), play_rect.size))
	_overlay_node.draw_style_box(_sb_go_btn_top, play_rect)

	if font_reg != null:
		var ty := play_rect.position.y + play_rect.size.y * 0.5 + 10.0
		_overlay_node.draw_string_outline(font_reg, Vector2(play_rect.position.x, ty), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, play_rect.size.x, 26, 7, Color("#0a290d"))
		_overlay_node.draw_string(font_reg, Vector2(play_rect.position.x, ty), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, play_rect.size.x, 26, Color.WHITE)

	# Home Button
	_overlay_node.draw_style_box(_sb_go_home_top, home_rect)

	if font_reg != null:
		var hy := home_rect.position.y + home_rect.size.y * 0.5 + 8.0
		_overlay_node.draw_string_outline(font_reg, Vector2(home_rect.position.x, hy), "HOME", HORIZONTAL_ALIGNMENT_CENTER, home_rect.size.x, 20, 6, Color("#120824"))
		_overlay_node.draw_string(font_reg, Vector2(home_rect.position.x, hy), "HOME", HORIZONTAL_ALIGNMENT_CENTER, home_rect.size.x, 20, Color.WHITE)

func _draw_pause_overlay() -> void:
	var font_reg: Font = MonsterData.get_font(false)
	_overlay_node.draw_rect(Rect2(-100, -100, screen_w + 200, screen_h + 200), Color(0.05, 0.02, 0.11, 0.80))

	var modal_y: float = (screen_h - 520.0) * 0.5
	var modal := Rect2((screen_w - 512.0) * 0.5, modal_y, 512, 520)
	_overlay_node.draw_style_box(_sb_modal_shadow, Rect2(modal.position + Vector2(0, 10), modal.size))
	_overlay_node.draw_style_box(_sb_pause_card, modal)

	if font_reg != null:
		_overlay_node.draw_string_outline(font_reg, Vector2(modal.position.x, modal.position.y + 76.0), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 40, 10, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 76.0), "PAUSED", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 40, Color("#ffdf5d"))

	# Resume Button
	_overlay_node.draw_style_box(_sb_pause_res, _rect_btn_pause_resume)
	if font_reg != null:
		var ry := _rect_btn_pause_resume.position.y + _rect_btn_pause_resume.size.y * 0.5 + 9.0
		_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_pause_resume.position.x, ry), "RESUME", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_resume.size.x, 26, 7, Color("#0a290d"))
		_overlay_node.draw_string(font_reg, Vector2(_rect_btn_pause_resume.position.x, ry), "RESUME", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_resume.size.x, 26, Color.WHITE)

	# Restart Button
	_overlay_node.draw_style_box(_sb_pause_rst, _rect_btn_pause_restart)
	if font_reg != null:
		var sy := _rect_btn_pause_restart.position.y + _rect_btn_pause_restart.size.y * 0.5 + 8.0
		_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_pause_restart.position.x, sy), "RESTART", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_restart.size.x, 22, 6, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(_rect_btn_pause_restart.position.x, sy), "RESTART", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_restart.size.x, 22, Color.WHITE)

	# Sound Toggle Button
	_overlay_node.draw_style_box(_sb_pause_snd_on if not is_muted else _sb_pause_snd_off, _rect_btn_pause_sound)
	if font_reg != null:
		var snd_lbl := "SOUND: ON" if not is_muted else "SOUND: OFF"
		var snd_col := Color("#e0f7fa") if not is_muted else Color("#ffcdd2")
		var ny := _rect_btn_pause_sound.position.y + _rect_btn_pause_sound.size.y * 0.5 + 8.0
		_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_pause_sound.position.x, ny), snd_lbl, HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_sound.size.x, 22, 6, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(_rect_btn_pause_sound.position.x, ny), snd_lbl, HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_sound.size.x, 22, snd_col)

	# Home Button
	_overlay_node.draw_style_box(_sb_pause_hm, _rect_btn_pause_home)
	if font_reg != null:
		var hy := _rect_btn_pause_home.position.y + _rect_btn_pause_home.size.y * 0.5 + 8.0
		_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_pause_home.position.x, hy), "HOME", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_home.size.x, 22, 6, Color("#120824"))
		_overlay_node.draw_string(font_reg, Vector2(_rect_btn_pause_home.position.x, hy), "HOME", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_pause_home.size.x, 22, Color.WHITE)
