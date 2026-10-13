extends Node2D

# Viewport & Clean Layout Geometry (720 x 1280 Mobile Portrait)
const VIEW_W: float = 720.0
const VIEW_H: float = 1280.0

const WALL_LEFT: float = 16.0
const WALL_RIGHT: float = 704.0
const FLOOR_Y: float = 1150.0
const DROP_Y: float = 205.0
const DANGER_Y: float = 290.0

const DROP_COOLDOWN_TIME: float = 0.42
const DANGER_LIMIT_TIME: float = 2.60
const COMBO_WINDOW_TIME: float = 2.20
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

var combo_count: int = 0
var combo_timer: float = 0.0
var max_combo_reached: int = 1
var total_merges: int = 0
var highest_tier_reached: int = 0

# Danger & Game Over state
var max_danger_ratio: float = 0.0
var warning_sound_cooldown: float = 0.0
var is_game_over: bool = false

# Screen Shake & Visual Polish
var shake_strength: float = 0.0
var bg_time: float = 0.0

# Game Over Buttons
var _rect_btn_play_again := Rect2(180.0, 770.0, 360.0, 86.0)
var _rect_btn_home := Rect2(230.0, 876.0, 260.0, 68.0)

# Scene Nodes
var _monsters_container: Node2D
var _effects_container: Node2D
var _overlay_node: Node2D
var _walls_body: StaticBody2D
var _sfx: SoundFX
var _monster_scene: PackedScene = preload("res://scenes/Monster.tscn")

func _ready() -> void:
	randomize()
	_load_save_data()

	# Enforce 2D physics gravity
	ProjectSettings.set_setting("physics/2d/default_gravity", 980.0)
	ProjectSettings.set_setting("physics/2d/default_gravity_vector", Vector2(0, 1))

	_sfx = SoundFX.new()
	_sfx.name = "SoundFX"
	add_child(_sfx)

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
	print("[GAME] Main scene ready. Saved best score: %d" % best_score)

func _build_floor_and_walls() -> void:
	_walls_body = StaticBody2D.new()
	_walls_body.name = "FloorAndWalls"
	var wall_mat := PhysicsMaterial.new()
	wall_mat.bounce = 0.14
	wall_mat.friction = 0.22
	_walls_body.physics_material_override = wall_mat
	add_child(_walls_body)

	var thickness: float = 100.0
	var wall_top: float = 0.0
	var wall_h: float = VIEW_H + thickness

	# Left Screen Boundary Wall
	var left_col := CollisionShape2D.new()
	var left_shape := RectangleShape2D.new()
	left_shape.size = Vector2(thickness, wall_h)
	left_col.shape = left_shape
	left_col.position = Vector2(WALL_LEFT - thickness * 0.5, wall_top + wall_h * 0.5)
	_walls_body.add_child(left_col)

	# Right Screen Boundary Wall
	var right_col := CollisionShape2D.new()
	var right_shape := RectangleShape2D.new()
	right_shape.size = Vector2(thickness, wall_h)
	right_col.shape = right_shape
	right_col.position = Vector2(WALL_RIGHT + thickness * 0.5, wall_top + wall_h * 0.5)
	_walls_body.add_child(right_col)

	# Bottom Floor where monsters land
	var floor_col := CollisionShape2D.new()
	var floor_shape := RectangleShape2D.new()
	floor_shape.size = Vector2(VIEW_W + thickness * 2.0, thickness)
	floor_col.shape = floor_shape
	floor_col.position = Vector2(VIEW_W * 0.5, FLOOR_Y + thickness * 0.5)
	_walls_body.add_child(floor_col)

func _start_new_game() -> void:
	is_game_over = false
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
		child.queue_free()
	for child in _effects_container.get_children():
		child.queue_free()

	current_tier = _pick_spawn_tier()
	next_tier = _pick_spawn_tier()
	dropper_x = VIEW_W * 0.5
	can_drop = true
	drop_timer = 0.0
	is_dragging = false
	print("[GAME STATE] New Game started! Pack: '%s'. Current Dropper: Tier %d (%s), Next: Tier %d (%s)" % [
		MonsterData.PACKS[current_pack_idx]["name"],
		current_tier, MonsterData.get_monster_name(current_tier, current_pack_idx),
		next_tier, MonsterData.get_monster_name(next_tier, current_pack_idx)
	])
	queue_redraw()

func _pick_spawn_tier() -> int:
	# Weighted random among first 5 tiers (0..4)
	var weights: Array[float] = [34.0, 28.0, 20.0, 12.0, 6.0]
	var roll: float = randf() * 100.0
	var accum: float = 0.0
	for t in range(weights.size()):
		accum += weights[t]
		if roll <= accum:
			return t
	return 0

func _clamp_dropper_x(raw_x: float) -> float:
	var r: float = MonsterData.TIER_RADII[current_tier]
	return clampf(raw_x, WALL_LEFT + r + 4.0, WALL_RIGHT - r - 4.0)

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
		if is_dragging and not is_game_over:
			var cpos: Vector2 = get_canvas_transform().affine_inverse() * sd.position
			dropper_x = _clamp_dropper_x(cpos.x)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			var cpos: Vector2 = get_canvas_transform().affine_inverse() * mb.position
			if mb.pressed:
				_handle_pointer_down(cpos)
			else:
				_handle_pointer_up(cpos)
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if is_dragging and not is_game_over:
			var cpos: Vector2 = get_canvas_transform().affine_inverse() * mm.position
			dropper_x = _clamp_dropper_x(cpos.x)

func _handle_pointer_down(pos: Vector2) -> void:
	if is_game_over:
		if _rect_btn_play_again.has_point(pos):
			print("[UI] Game Over -> 'Play Again' button pressed")
			_sfx.play_click()
			_start_new_game()
		elif _rect_btn_home.has_point(pos):
			print("[UI] Game Over -> 'Home' button pressed")
			_sfx.play_click()
			get_tree().change_scene_to_file("res://scenes/StartScreen.tscn")
		return

	# Drag monster left and right anywhere on screen
	is_dragging = true
	dropper_x = _clamp_dropper_x(pos.x)
	print("[INPUT] Pointer Down at (%.1f, %.1f) -> Dropper set to X: %.1f" % [pos.x, pos.y, dropper_x])

func _handle_pointer_up(pos: Vector2) -> void:
	if is_game_over:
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
	_sfx.play_drop()

	var spawn_pos := Vector2(_clamp_dropper_x(dropper_x), DROP_Y)
	print("[DROP] Dropped Tier %d (%s) at (%.1f, %.1f)" % [
		current_tier, MonsterData.get_monster_name(current_tier, current_pack_idx), spawn_pos.x, spawn_pos.y
	])
	var m: Monster = _spawn_monster(current_tier, spawn_pos, false)
	m.angular_velocity = 0.0
	m.linear_velocity = Vector2(0.0, 240.0)
	m.apply_central_impulse(Vector2(0.0, 260.0))

	if current_tier > highest_tier_reached:
		highest_tier_reached = current_tier

	current_tier = next_tier
	next_tier = _pick_spawn_tier()
	dropper_x = _clamp_dropper_x(dropper_x)
	print("[DROP] Next prepared: Tier %d (%s)" % [
		current_tier, MonsterData.get_monster_name(current_tier, current_pack_idx)
	])

func _spawn_monster(tier: int, pos: Vector2, is_merged: bool) -> Monster:
	var m: Monster = _monster_scene.instantiate() as Monster
	m.tier = tier
	m.pack_idx = current_pack_idx
	m.position = pos
	m.setup_monster(tier, current_pack_idx, is_merged)
	m.merge_requested.connect(_on_monster_merge_requested)
	m.bounce_occurred.connect(_on_monster_bounce)
	_monsters_container.add_child(m)
	print("[SPAWN] Monster spawned: Tier %d (%s) at (%.1f, %.1f), merged=%s, radius=%.1f" % [
		tier, MonsterData.get_monster_name(tier, current_pack_idx), pos.x, pos.y, str(is_merged), m.radius
	])
	return m

func _on_monster_bounce(speed: float) -> void:
	print("[PHYSICS] Monster bounce sound played (impact speed: %.1f)" % speed)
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

	var merged_tier: int = monster_a.tier
	var mid_pos: Vector2 = (monster_a.global_position + monster_b.global_position) * 0.5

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
			clampf(mid_pos.x, WALL_LEFT + new_r + 2.0, WALL_RIGHT - new_r - 2.0),
			minf(mid_pos.y, FLOOR_Y - new_r - 2.0)
		)
		print("[MERGE EXECUTED] Merged 2x Tier %d -> New Tier %d (%s)! +%d pts, Combo: x%d" % [
			merged_tier, next_t, MonsterData.get_monster_name(next_t, current_pack_idx), combo_bonus, combo_count
		])
		var spawned: Monster = _spawn_monster(next_t, clamped_pos, true)
		spawned.linear_velocity = Vector2(0.0, -60.0)
		spawned.angular_velocity = 0.0

		if next_t > highest_tier_reached:
			highest_tier_reached = next_t

		var col: Color = MonsterData.get_monster_color(next_t, current_pack_idx)
		_spawn_merge_effect(clamped_pos, col, new_r, combo_bonus, combo_count)
		_sfx.play_merge(next_t, combo_count)
		shake_strength = maxf(shake_strength, clampf(2.0 + float(next_t) * 0.85, 2.5, 11.0))
	else:
		print("[MEGA MERGE] MAXIMUM TIER %d EVOLVED! Boss points: +%d, Combo: x%d" % [
			merged_tier, combo_bonus, combo_count
		])
		var boss_col: Color = MonsterData.get_monster_color(MonsterData.TIER_COUNT - 1, current_pack_idx)
		_spawn_merge_effect(mid_pos, boss_col, 210.0, combo_bonus, combo_count)
		_sfx.play_mega_merge()
		shake_strength = 16.0

func _spawn_merge_effect(pos: Vector2, col: Color, radius: float, points: int, combo: int) -> void:
	var fx := MergeEffect.new()
	_effects_container.add_child(fx)
	fx.setup(pos, col, radius, points, combo)

func _add_score(points: int) -> void:
	score += points
	print("[SCORE] +%d pts -> Current Score: %d (Best: %d)" % [points, score, best_score])
	if score > best_score:
		best_score = score
		is_new_best = true
		_save_best_score()
		print("[SCORE] *** NEW HIGH SCORE: %d ***" % best_score)

func _process(delta: float) -> void:
	bg_time += delta

	display_score = lerpf(display_score, float(score), minf(delta * 12.0, 1.0))
	if absf(display_score - float(score)) < 0.5:
		display_score = float(score)

	if not can_drop and not is_game_over:
		drop_timer -= delta
		if drop_timer <= 0.0:
			can_drop = true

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

func _physics_process(delta: float) -> void:
	if is_game_over:
		return

	var monsters: Array[Monster] = []
	for child in _monsters_container.get_children():
		if child is Monster:
			var m := child as Monster
			if not m.is_merging:
				monsters.append(m)

	# 1. Circle collision & Anti-overlap separation solver (2 passes for rock-solid stability)
	var count := monsters.size()
	for pass_idx in range(2):
		for i in range(count):
			var ma: Monster = monsters[i]
			if not is_instance_valid(ma) or ma.is_merging:
				continue
			var pos_a: Vector2 = ma.global_position
			var r_a: float = ma.radius

			for j in range(i + 1, count):
				var mb: Monster = monsters[j]
				if not is_instance_valid(mb) or mb.is_merging:
					continue
				var pos_b: Vector2 = mb.global_position
				var r_b: float = mb.radius

				var delta_pos := pos_b - pos_a
				var dist := delta_pos.length()
				var min_dist := r_a + r_b

				# Same tier monsters: Trigger merge on touch
				if ma.tier == mb.tier:
					if dist <= min_dist + 2.5:
						_on_monster_merge_requested(ma, mb)
						break
					continue

				# Different tier monsters: STRICT ZERO-OVERLAP SEPARATION
				if dist < min_dist:
					var overlap := min_dist - dist
					var normal: Vector2 = delta_pos / dist if dist > 0.001 else Vector2(randf_range(-0.5, 0.5), -1.0).normalized()

					var mass_a: float = maxf(ma.mass, 0.1)
					var mass_b: float = maxf(mb.mass, 0.1)
					var total_mass: float = mass_a + mass_b
					var ratio_a: float = mass_b / total_mass
					var ratio_b: float = mass_a / total_mass

					# Displace positions to eliminate overlap completely
					pos_a -= normal * (overlap * ratio_a)
					pos_b += normal * (overlap * ratio_b)

					# Keep inside container boundaries
					pos_a.x = clampf(pos_a.x, WALL_LEFT + r_a + 1.0, WALL_RIGHT - r_a - 1.0)
					pos_a.y = minf(pos_a.y, FLOOR_Y - r_a)
					pos_b.x = clampf(pos_b.x, WALL_LEFT + r_b + 1.0, WALL_RIGHT - r_b - 1.0)
					pos_b.y = minf(pos_b.y, FLOOR_Y - r_b)

					# If clamping against floor/walls left residual overlap, push the upper/freer monster out
					var rem_delta := pos_b - pos_a
					var rem_dist := rem_delta.length()
					if rem_dist < min_dist and rem_dist > 0.001:
						var rem_overlap := min_dist - rem_dist
						var rem_n := rem_delta / rem_dist
						if pos_a.y >= pos_b.y:
							pos_b += rem_n * rem_overlap
							pos_b.x = clampf(pos_b.x, WALL_LEFT + r_b + 1.0, WALL_RIGHT - r_b - 1.0)
							pos_b.y = minf(pos_b.y, FLOOR_Y - r_b)
						else:
							pos_a -= rem_n * rem_overlap
							pos_a.x = clampf(pos_a.x, WALL_LEFT + r_a + 1.0, WALL_RIGHT - r_a - 1.0)
							pos_a.y = minf(pos_a.y, FLOOR_Y - r_a)

					ma.global_position = pos_a
					mb.global_position = pos_b

					PhysicsServer2D.body_set_state(
						ma.get_rid(),
						PhysicsServer2D.BODY_STATE_TRANSFORM,
						Transform2D(ma.rotation, pos_a)
					)
					PhysicsServer2D.body_set_state(
						mb.get_rid(),
						PhysicsServer2D.BODY_STATE_TRANSFORM,
						Transform2D(mb.rotation, pos_b)
					)

					# Resolve normal velocity without micro-bouncing when resting
					var rel_vel := mb.linear_velocity - ma.linear_velocity
					var v_norm := rel_vel.dot(normal)
					if v_norm < 0.0:
						var bounce_factor: float = 0.12 if absf(v_norm) > 65.0 else 0.0
						var impulse := -(1.0 + bounce_factor) * v_norm
						ma.linear_velocity -= normal * (impulse * ratio_a)
						mb.linear_velocity += normal * (impulse * ratio_b)

					ma.angular_velocity = 0.0
					mb.angular_velocity = 0.0
					ma.has_landed = true
					mb.has_landed = true

	# 2. Danger Line evaluation
	var highest_danger: float = 0.0
	for m in monsters:
		if not is_instance_valid(m) or m.is_merging:
			continue
		if m.has_landed and m.life_time > 1.1:
			var top_edge: float = m.global_position.y - m.radius * 0.65
			if top_edge < DANGER_Y and m.linear_velocity.length() < 185.0:
				m.danger_time += delta
				var ratio := clampf(m.danger_time / DANGER_LIMIT_TIME, 0.0, 1.0)
				if ratio > highest_danger:
					highest_danger = ratio
				if m.danger_time >= DANGER_LIMIT_TIME:
					_trigger_game_over()
					return
			else:
				m.danger_time = maxf(0.0, m.danger_time - delta * 2.2)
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
	print("[GAME OVER] Triggered! Final Score: %d, Merges: %d, Highest Tier: %d (%s), Max Combo: x%d" % [
		score, total_merges, highest_tier_reached, MonsterData.get_monster_name(highest_tier_reached, current_pack_idx), max_combo_reached
	])
	_sfx.play_game_over()
	_save_best_score()
	queue_redraw()

func _load_save_data() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		best_score = int(cfg.get_value("stats", "best_score", 0))

func _save_best_score() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("stats", "best_score", best_score)
	cfg.save(SAVE_PATH)

func _draw() -> void:
	var font_reg: Font = MonsterData.get_font(false)

	# 1. Clean Background
	draw_rect(Rect2(-40, -40, VIEW_W + 80, VIEW_H + 80), Color("#1a1030"))

	# Side Boundary Borders (Left & Right walls)
	draw_rect(Rect2(0, 0, WALL_LEFT, FLOOR_Y), Color("#2d1b4e"))
	draw_line(Vector2(WALL_LEFT, 0), Vector2(WALL_LEFT, FLOOR_Y), Color("#8e65f0"), 4.0)
	draw_rect(Rect2(WALL_RIGHT, 0, VIEW_W - WALL_RIGHT, FLOOR_Y), Color("#2d1b4e"))
	draw_line(Vector2(WALL_RIGHT, 0), Vector2(WALL_RIGHT, FLOOR_Y), Color("#8e65f0"), 4.0)

	# 2. Floor at the Bottom where monsters land
	draw_rect(Rect2(0, FLOOR_Y, VIEW_W, VIEW_H - FLOOR_Y + 40), Color("#2d1b4e"))
	draw_rect(Rect2(0, FLOOR_Y, VIEW_W, 18), Color("#8e65f0"))
	draw_line(Vector2(0, FLOOR_Y), Vector2(VIEW_W, FLOOR_Y), Color("#d1c4e9"), 4.0)

	# 3. Danger Line (only visible when monsters pile high or faintly as a top limit)
	var danger_col := Color(1.0, 0.25, 0.3, 0.45 + max_danger_ratio * 0.5) if max_danger_ratio > 0.05 else Color(1.0, 1.0, 1.0, 0.10)
	var cur_x: float = WALL_LEFT + 12.0
	while cur_x < WALL_RIGHT - 12.0:
		var end_x := minf(cur_x + 18.0, WALL_RIGHT - 12.0)
		draw_line(Vector2(cur_x, DANGER_Y), Vector2(end_x, DANGER_Y), danger_col, 3.0 if max_danger_ratio <= 0.1 else 5.0)
		cur_x += 30.0

	# 4. Score Number at the Top
	if font_reg != null:
		var score_str := str(int(round(display_score)))
		draw_string_outline(font_reg, Vector2(0, 102), score_str, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, 14, Color("#0d051a"))
		draw_string(font_reg, Vector2(0, 102), score_str, HORIZONTAL_ALIGNMENT_CENTER, VIEW_W, 64, Color("#ffdf5d"))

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

	# Subtle horizontal track line showing the drag rail at DROP_Y
	draw_line(Vector2(WALL_LEFT + 24.0, DROP_Y), Vector2(WALL_RIGHT - 24.0, DROP_Y), Color(1.0, 1.0, 1.0, 0.08), 3.0)

	# Vertical dotted aim line down to the floor
	if can_drop:
		var step_y: float = DROP_Y + r + 10.0
		while step_y < FLOOR_Y - 12.0:
			draw_circle(Vector2(dx, step_y), 3.0, Color(col.r, col.g, col.b, 0.45 if is_dragging else 0.25))
			step_y += 22.0

		# Monster ready to drop at top position
		draw_circle(Vector2(dx, DROP_Y), r * 0.98, Color(col.r, col.g, col.b, 0.18))
		var mid: int = MonsterData.get_monster_id(current_tier, current_pack_idx)
		var tex: Texture2D = MonsterData.get_texture(mid)
		if tex != null:
			var tf: Dictionary = MonsterData.get_sprite_transform_for_radius(mid, r)
			var sc: Vector2 = tf["scale"]
			var off: Vector2 = tf["offset"]
			draw_set_transform(Vector2(dx, DROP_Y) + off, 0.0, sc)
			draw_texture(tex, -tex.get_size() * 0.5)
			draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

func _draw_game_over_overlay() -> void:
	if not is_game_over or _overlay_node == null:
		return
	var font_reg: Font = MonsterData.get_font(false)
	var font_ita: Font = MonsterData.get_font(true)

	_overlay_node.draw_rect(Rect2(-40, -40, VIEW_W + 80, VIEW_H + 80), Color(0.05, 0.02, 0.11, 0.84))

	var modal := Rect2(84, 240, 552, 740)
	var sb_shadow := StyleBoxFlat.new()
	sb_shadow.bg_color = Color("#090412")
	sb_shadow.set_corner_radius_all(28)
	_overlay_node.draw_style_box(sb_shadow, Rect2(modal.position + Vector2(0, 10), modal.size))

	var sb_card := StyleBoxFlat.new()
	sb_card.bg_color = Color("#261642")
	sb_card.border_color = Color("#ffca28")
	sb_card.set_border_width_all(4)
	sb_card.set_corner_radius_all(28)
	_overlay_node.draw_style_box(sb_card, modal)

	if font_reg != null:
		_overlay_node.draw_string_outline(font_reg, Vector2(modal.position.x, modal.position.y + 74), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 42, 10, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 74), "GAME OVER", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 42, Color("#ff5252"))

		if is_new_best and font_ita != null:
			_overlay_node.draw_string_outline(font_ita, Vector2(modal.position.x, modal.position.y + 114), "NEW BEST SCORE!", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 20, 6, Color("#0d051a"))
			_overlay_node.draw_string(font_ita, Vector2(modal.position.x, modal.position.y + 114), "NEW BEST SCORE!", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 20, Color("#ffdf5d"))

		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 170), "SCORE", HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 18, Color("#b39ddb"))
		_overlay_node.draw_string_outline(font_reg, Vector2(modal.position.x, modal.position.y + 230), str(score), HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 52, 10, Color("#0d051a"))
		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 230), str(score), HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 52, Color.WHITE)

		_overlay_node.draw_string(font_reg, Vector2(modal.position.x, modal.position.y + 275), "BEST: %d" % best_score, HORIZONTAL_ALIGNMENT_CENTER, modal.size.x, 18, Color("#4dd0e1"))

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

	# Play Again Button
	var btn_shadow := StyleBoxFlat.new()
	btn_shadow.bg_color = Color("#1b5e20")
	btn_shadow.set_corner_radius_all(22)
	_overlay_node.draw_style_box(btn_shadow, Rect2(_rect_btn_play_again.position + Vector2(0, 6), _rect_btn_play_again.size))

	var btn_top := StyleBoxFlat.new()
	btn_top.bg_color = Color("#43a047")
	btn_top.border_color = Color("#a5d6a7")
	btn_top.set_border_width_all(3)
	btn_top.set_corner_radius_all(22)
	_overlay_node.draw_style_box(btn_top, _rect_btn_play_again)

	if font_reg != null:
		var ty := _rect_btn_play_again.position.y + _rect_btn_play_again.size.y * 0.5 + 10.0
		_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_play_again.position.x, ty), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_play_again.size.x, 26, 7, Color("#0a290d"))
		_overlay_node.draw_string(font_reg, Vector2(_rect_btn_play_again.position.x, ty), "PLAY AGAIN", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_play_again.size.x, 26, Color.WHITE)

	# Home Button
	var home_top := StyleBoxFlat.new()
	home_top.bg_color = Color("#5e35b1")
	home_top.border_color = Color("#b39ddb")
	home_top.set_border_width_all(2)
	home_top.set_corner_radius_all(18)
	_overlay_node.draw_style_box(home_top, _rect_btn_home)

	if font_reg != null:
		var hy := _rect_btn_home.position.y + _rect_btn_home.size.y * 0.5 + 8.0
		_overlay_node.draw_string_outline(font_reg, Vector2(_rect_btn_home.position.x, hy), "HOME", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_home.size.x, 20, 6, Color("#120824"))
		_overlay_node.draw_string(font_reg, Vector2(_rect_btn_home.position.x, hy), "HOME", HORIZONTAL_ALIGNMENT_CENTER, _rect_btn_home.size.x, 20, Color.WHITE)
