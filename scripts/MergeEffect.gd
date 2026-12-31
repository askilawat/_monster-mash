class_name MergeEffect
extends Node2D

var base_color: Color = Color.WHITE
var target_radius: float = 45.0
var score_text: String = "+10"
var combo_text: String = ""
var elapsed: float = 0.0
var duration: float = 0.85

var _particles: Array[Dictionary] = []

func setup(pos: Vector2, col: Color, radius: float, points: int, combo: int) -> void:
	global_position = pos
	base_color = col
	target_radius = maxf(radius, 28.0)
	score_text = ("+%d" % points) if points > 0 else ""
	if combo > 1:
		combo_text = "COMBO x%d!" % combo
	z_index = 40

	_particles.clear()
	var count := 14 + clampi(combo * 2, 0, 12)
	for i in range(count):
		var angle := (TAU * float(i) / float(count)) + randf_range(-0.18, 0.18)
		var speed := randf_range(target_radius * 1.8, target_radius * 4.2)
		var p_col := col.lightened(randf_range(0.1, 0.45)) if (i % 2 == 0) else Color(1.0, 0.95, 0.55)
		_particles.append({
			"pos": Vector2.ZERO,
			"vel": Vector2(cos(angle), sin(angle)) * speed,
			"size": randf_range(5.0, 11.0),
			"color": p_col
		})

func _process(delta: float) -> void:
	elapsed += delta
	if elapsed >= duration:
		queue_free()
		return
	for p in _particles:
		p["pos"] += p["vel"] * delta
		p["vel"] = p["vel"] * (1.0 - 3.5 * delta) + Vector2(0.0, 260.0 * delta)
	queue_redraw()

func _draw() -> void:
	var t := clampf(elapsed / duration, 0.0, 1.0)
	var ring_t := clampf(elapsed / 0.36, 0.0, 1.0)

	# 1. Shockwave ring & flash
	if ring_t < 1.0:
		var ease_out := 1.0 - pow(1.0 - ring_t, 3.0)
		var r := lerpf(target_radius * 0.35, target_radius * 1.55, ease_out)
		var alpha := (1.0 - ring_t) * 0.85
		draw_circle(Vector2.ZERO, r * 0.75, Color(1.0, 1.0, 1.0, (1.0 - ring_t) * 0.35))
		draw_arc(Vector2.ZERO, r, 0.0, TAU, 40, Color(base_color.r, base_color.g, base_color.b, alpha), lerpf(8.0, 1.5, ring_t), true)

	# 2. Juicy particles
	var p_alpha := clampf(1.0 - pow(t, 1.5), 0.0, 1.0)
	for p in _particles:
		var c: Color = p["color"]
		c.a = p_alpha
		var sz: float = p["size"] * (1.0 - t * 0.65)
		draw_circle(p["pos"], sz, c)
		draw_circle(p["pos"] + Vector2(-sz * 0.25, -sz * 0.25), sz * 0.4, Color(1, 1, 1, p_alpha * 0.7))

	# 3. Floating Score & Combo text
	var font: Font = MonsterData.get_font(false)
	if font != null:
		var text_alpha := clampf(1.0 - maxf(0.0, (t - 0.45) / 0.55), 0.0, 1.0)
		var float_y := -lerpf(12.0, 68.0, 1.0 - pow(1.0 - t, 2.2))
		var pop_scale := 1.0 + 0.28 * sin(minf(t * 4.5, 1.0) * PI)
		var fsize := int(26.0 * pop_scale)

		var pos := Vector2(-80.0, float_y)
		draw_string_outline(font, pos, score_text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, fsize, 8, Color(0.08, 0.05, 0.14, text_alpha))
		draw_string(font, pos, score_text, HORIZONTAL_ALIGNMENT_CENTER, 160.0, fsize, Color(1.0, 0.96, 0.35, text_alpha))

		if combo_text != "":
			var c_size := int(20.0 * pop_scale)
			var c_pos := Vector2(-110.0, float_y - 30.0)
			draw_string_outline(font, c_pos, combo_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, c_size, 7, Color(0.15, 0.04, 0.08, text_alpha))
			draw_string(font, c_pos, combo_text, HORIZONTAL_ALIGNMENT_CENTER, 220.0, c_size, Color(1.0, 0.48, 0.2, text_alpha))

