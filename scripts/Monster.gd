class_name Monster
extends RigidBody2D

signal merge_requested(monster_a: Monster, monster_b: Monster)
signal bounce_occurred(speed: float)

var tier: int = 0
var pack_idx: int = 0
var monster_id: int = 1
var radius: float = 24.0
var radius_x: float = 24.0
var radius_y: float = 24.0
var is_merging: bool = false
var has_landed: bool = false
var life_time: float = 0.0
var danger_time: float = 0.0

var _visual_root: Node2D
var _sprite: Sprite2D
var _collision_shape: CollisionShape2D
var _base_sprite_scale: Vector2 = Vector2.ONE
var _bounce_cooldown: float = 0.0
var _wobble_phase: float = 0.0

func _ready() -> void:
	if get_tree() != null and get_tree().current_scene == self:
		get_tree().call_deferred("change_scene_to_file", "res://scenes/StartScreen.tscn")
		return
	_wobble_phase = randf() * TAU
	contact_monitor = true
	max_contacts_reported = 8
	continuous_cd = RigidBody2D.CCD_MODE_CAST_SHAPE
	can_sleep = false
	sleeping = false
	freeze = false

	var mat := PhysicsMaterial.new()
	mat.bounce = 0.12
	mat.friction = 0.65
	physics_material_override = mat
	gravity_scale = 1.25
	linear_damp = 0.15
	angular_damp = 8.0

	_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
	if _collision_shape == null:
		_collision_shape = CollisionShape2D.new()
		_collision_shape.name = "CollisionShape2D"
		add_child(_collision_shape)

	_visual_root = get_node_or_null("VisualRoot") as Node2D
	if _visual_root == null:
		_visual_root = Node2D.new()
		_visual_root.name = "VisualRoot"
		add_child(_visual_root)

	_sprite = _visual_root.get_node_or_null("Sprite2D") as Sprite2D
	if _sprite == null:
		_sprite = Sprite2D.new()
		_sprite.name = "Sprite2D"
		_visual_root.add_child(_sprite)

	body_entered.connect(_on_body_entered)
	_apply_tier_config()
	print("[MONSTER #%d] Node ready in scene tree" % get_instance_id())

func setup_monster(new_tier: int, new_pack_idx: int, is_merged_spawn: bool = false) -> void:
	tier = clampi(new_tier, 0, MonsterData.TIER_COUNT - 1)
	pack_idx = new_pack_idx
	can_sleep = false
	sleeping = false
	freeze = false
	sim_pos = position
	_apply_tier_config()
	print("[MONSTER #%d] Configured -> Tier %d (%s), Radius: %.1f, Mass: %.1f, MergedSpawn: %s" % [
		get_instance_id(), tier, MonsterData.get_monster_name(tier, pack_idx), radius, mass, str(is_merged_spawn)
	])
	if is_merged_spawn:
		has_landed = true
		play_pop_animation(true)
	else:
		play_pop_animation(false)

func refresh_pack(new_pack_idx: int) -> void:
	pack_idx = new_pack_idx
	_apply_tier_config()
	play_pop_animation(false)

func _apply_tier_config() -> void:
	var base_r: float = MonsterData.TIER_RADII[tier]
	monster_id = MonsterData.get_monster_id(tier, pack_idx)
	var radii: Vector2 = MonsterData.get_monster_radii(monster_id, base_r)
	radius_x = radii.x
	radius_y = radii.y
	radius = (radii.x + radii.y) * 0.5
	mass = MonsterData.TIER_MASSES[tier]

	if _collision_shape == null:
		_collision_shape = get_node_or_null("CollisionShape2D") as CollisionShape2D
		if _collision_shape == null:
			_collision_shape = CollisionShape2D.new()
			_collision_shape.name = "CollisionShape2D"
			add_child(_collision_shape)

	# 16-point ConvexPolygon ellipse matching the exact visual shape of the monster
	var poly := ConvexPolygonShape2D.new()
	var pts: PackedVector2Array = []
	for k in range(16):
		var a := float(k) * TAU / 16.0
		pts.append(Vector2(cos(a) * radius_x, sin(a) * radius_y))
	poly.points = pts
	_collision_shape.shape = poly

	if _visual_root == null:
		_visual_root = get_node_or_null("VisualRoot") as Node2D
		if _visual_root == null:
			_visual_root = Node2D.new()
			_visual_root.name = "VisualRoot"
			add_child(_visual_root)

	if _sprite == null:
		_sprite = _visual_root.get_node_or_null("Sprite2D") as Sprite2D
		if _sprite == null:
			_sprite = Sprite2D.new()
			_sprite.name = "Sprite2D"
			_visual_root.add_child(_sprite)

	var tex: Texture2D = MonsterData.get_texture(monster_id)
	_sprite.texture = tex
	var tf: Dictionary = MonsterData.get_sprite_transform(monster_id, radius_x, radius_y)
	_base_sprite_scale = tf["scale"]
	_sprite.scale = _base_sprite_scale
	_sprite.position = tf["offset"]
	queue_redraw()

func play_pop_animation(is_merge: bool) -> void:
	if _visual_root == null:
		return
	var tw := create_tween()
	if is_merge:
		_visual_root.scale = Vector2(0.25, 0.25)
		tw.tween_property(_visual_root, "scale", Vector2(1.22, 0.84), 0.09).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.tween_property(_visual_root, "scale", Vector2(0.92, 1.08), 0.08).set_trans(Tween.TRANS_SINE)
		tw.tween_property(_visual_root, "scale", Vector2.ONE, 0.10).set_trans(Tween.TRANS_ELASTIC).set_ease(Tween.EASE_OUT)
	else:
		_visual_root.scale = Vector2(0.85, 1.15)
		tw.tween_property(_visual_root, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func play_impact_squash(intensity: float) -> void:
	if _visual_root == null or is_merging:
		return
	var amt := clampf(intensity / 650.0, 0.04, 0.16)
	var tw := create_tween()
	tw.tween_property(_visual_root, "scale", Vector2(1.0 + amt, 1.0 - amt * 0.85), 0.05)
	tw.tween_property(_visual_root, "scale", Vector2.ONE, 0.12).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)

var sim_pos: Vector2 = Vector2.ZERO
var sim_vel: Vector2 = Vector2.ZERO
var sim_rot: float = 0.0

func _integrate_forces(state: PhysicsDirectBodyState2D) -> void:
	if is_merging:
		return
	state.transform = Transform2D(sim_rot, sim_pos)
	state.linear_velocity = sim_vel
	state.angular_velocity = 0.0
	state.sleeping = false

var _debug_tick: int = 0

func _physics_process(delta: float) -> void:
	if is_merging:
		return
	life_time += delta
	_debug_tick += 1
	if not has_landed and (_debug_tick <= 4 or _debug_tick % 20 == 0):
		print("[MONSTER #%d Y-TRACK] tick=%d | Y=%.1f | Vy=%.1f | Rot=%.1f°" % [
			get_instance_id(), _debug_tick, global_position.y, linear_velocity.y, rad_to_deg(rotation)
		])
	if _bounce_cooldown > 0.0:
		_bounce_cooldown -= delta

	# Continuously check contacts so two resting same-tier monsters never miss a merge
	var bodies := get_colliding_bodies()
	for b in bodies:
		if b is Monster:
			var other := b as Monster
			if not other.is_merging and other.tier == tier and other != self:
				merge_requested.emit(self, other)
				return
		elif not has_landed and life_time > 0.08:
			has_landed = true
			print("[PHYSICS LANDED] Monster #%d (Tier %d) landed on surface: %s at Y=%.1f" % [
				get_instance_id(), tier, b.name, global_position.y
			])

	if danger_time > 0.0:
		queue_redraw()

func _on_body_entered(body: Node) -> void:
	if is_merging:
		return
	if body is Monster:
		var other := body as Monster
		has_landed = true
		other.has_landed = true
		print("[PHYSICS CONTACT] Monster #%d (Tier %d) hit Monster #%d (Tier %d)" % [
			get_instance_id(), tier, other.get_instance_id(), other.tier
		])
		if not other.is_merging and other.tier == tier and other != self:
			merge_requested.emit(self, other)
			return
	else:
		if not has_landed:
			has_landed = true
			print("[PHYSICS LANDED] Monster #%d (Tier %d) landed on surface: %s" % [
				get_instance_id(), tier, body.name
			])

	var spd := linear_velocity.length()
	if not has_landed:
		has_landed = true
		if spd > 90.0:
			play_impact_squash(spd)
			if _bounce_cooldown <= 0.0:
				_bounce_cooldown = 0.12
				bounce_occurred.emit(spd)
	elif spd > 180.0 and _bounce_cooldown <= 0.0:
		_bounce_cooldown = 0.14
		play_impact_squash(spd * 0.6)
		bounce_occurred.emit(spd * 0.7)

func _draw() -> void:
	# Danger warning halo ONLY when monster is overflowing above the top danger line
	if danger_time > 0.25:
		var pulse := 0.55 + 0.45 * sin(Time.get_ticks_msec() * 0.018)
		var warn_col := Color(1.0, 0.18, 0.22, pulse * 0.85)
		draw_arc(Vector2.ZERO, maxf(radius_x, radius_y) + 4.0, 0.0, TAU, 48, warn_col, 4.5, true)

