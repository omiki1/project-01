class_name SlashVfx
extends Node2D

const FLOOR_Y := 560.0

class ActiveEffect:
	extends RefCounted
	var kind: StringName
	var rect: Rect2
	var facing: int = 1
	var pos: Vector2
	var angle: float = 0.0
	var age: float = 0.0
	var duration: float = 0.16
	var primary_color: Color = Color.WHITE
	var secondary_color: Color = Color.CYAN
	var glow_color: Color = Color(0.2, 0.8, 1.0, 0.35)
	var scale_factor: float = 1.0


class SparkParticle:
	extends RefCounted
	var pos: Vector2
	var prev_pos: Vector2
	var vel: Vector2
	var color: Color
	var size: float = 2.4
	var age: float = 0.0
	var duration: float = 0.28
	var gravity: float = 920.0


var _effects: Array[ActiveEffect] = []
var _sparks: Array[SparkParticle] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 25
	_rng.randomize()

	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(_on_armor_clanged)
	CombatDirector.poise_broken.connect(_on_poise_broken)
	CombatDirector.ground_bounced.connect(_on_ground_bounced)
	CombatDirector.slam_impacted.connect(_on_slam_impacted)
	CombatDirector.enemy_defeated.connect(_on_enemy_defeated)


func _on_hit_visual(world_pos: Vector2, _dmg: int, facing: int, kind: StringName) -> void:
	match kind:
		&"flash_counter":
			spawn_cut_line(world_pos, -0.18 * float(facing), 260.0, Color(1.0, 1.0, 1.0), Color(0.22, 0.96, 1.0), 0.26)
			spawn_shockwave(world_pos, 115.0, Color(0.45, 0.98, 1.0), 0.28)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 320.0, -120.0), 16, Color(0.75, 0.98, 1.0), Color(1.0, 1.0, 1.0))
		&"slam":
			spawn_cut_line(world_pos, 0.95 * float(facing), 195.0, Color(1.0, 0.92, 0.65), Color(1.0, 0.30, 0.18), 0.24)
			spawn_shockwave(world_pos, 105.0, Color(1.0, 0.65, 0.24), 0.26)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 180.0, 260.0), 16, Color(1.0, 0.78, 0.32), Color(1.0, 0.32, 0.20))
		&"launcher":
			spawn_cut_line(world_pos, -1.12 * float(facing), 185.0, Color(1.0, 0.95, 0.70), Color(1.0, 0.42, 0.22), 0.24)
			spawn_shockwave(world_pos, 92.0, Color(1.0, 0.76, 0.30), 0.24)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 120.0, -340.0), 14, Color(1.0, 0.84, 0.38), Color(1.0, 0.38, 0.22))
		&"heavy":
			spawn_cut_line(world_pos, 0.35 * float(facing), 165.0, Color(1.0, 0.92, 0.68), Color(1.0, 0.42, 0.22), 0.20)
			spawn_shockwave(world_pos, 72.0, Color(1.0, 0.70, 0.28), 0.20)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 260.0, -140.0), 12, Color(1.0, 0.80, 0.34), Color(1.0, 0.38, 0.22))
		_:
			spawn_cut_line(world_pos, _rng.randf_range(-0.45, 0.45), 115.0, Color(0.96, 0.99, 1.0), Color(0.42, 0.92, 1.0), 0.15)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 210.0, -90.0), 7, Color(0.88, 0.98, 1.0), Color(0.40, 0.90, 1.0))


func _on_armor_clanged(_target: Node, world_pos: Vector2, _dmg: int) -> void:
	spawn_shockwave(world_pos, 48.0, Color(0.90, 0.72, 0.34), 0.16)
	spawn_spark_burst(world_pos, Vector2(0.0, -140.0), 8, Color(1.0, 0.86, 0.48), Color(0.82, 0.60, 0.22))


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 130.0, Color(1.0, 0.84, 0.26), 0.32)
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 20, Color(1.0, 0.92, 0.50), Color(1.0, 0.58, 0.16))


func _on_ground_bounced(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.45)
	spawn_ground_crack(world_pos, 1.1)
	spawn_shockwave(world_pos + Vector2(0.0, -8.0), 110.0, Color(1.0, 0.72, 0.30), 0.26)


func _on_slam_impacted(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.75)
	spawn_ground_crack(world_pos, 1.45)
	spawn_shockwave(world_pos + Vector2(0.0, -6.0), 155.0, Color(1.0, 0.52, 0.22), 0.32)
	spawn_spark_burst(world_pos + Vector2(0.0, -10.0), Vector2(0.0, -280.0), 18, Color(1.0, 0.80, 0.36), Color(0.95, 0.35, 0.18))


func _on_enemy_defeated(_enemy: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 96.0, Color(0.92, 0.34, 0.42), 0.34)
	spawn_spark_burst(world_pos, Vector2(0.0, -190.0), 22, Color(0.96, 0.36, 0.44), Color(0.18, 0.16, 0.24))


func _process(delta: float) -> void:
	if _effects.is_empty() and _sparks.is_empty():
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)

	var alive_fx: Array[ActiveEffect] = []
	for fx: ActiveEffect in _effects:
		fx.age += real_delta
		if fx.age < fx.duration:
			alive_fx.append(fx)
	_effects = alive_fx

	var alive_sparks: Array[SparkParticle] = []
	for sp: SparkParticle in _sparks:
		sp.age += real_delta
		if sp.age < sp.duration:
			sp.prev_pos = sp.pos
			sp.vel.y += sp.gravity * real_delta
			sp.pos += sp.vel * real_delta
			if sp.pos.y > FLOOR_Y:
				sp.pos.y = FLOOR_Y
				sp.vel.y = -absf(sp.vel.y) * 0.45
				sp.vel.x *= 0.72
			alive_sparks.append(sp)
	_sparks = alive_sparks
	queue_redraw()


func spawn_slash(world_rect: Rect2, facing: int, tag: StringName) -> void:
	var fx := ActiveEffect.new()
	fx.kind = tag
	fx.rect = world_rect
	fx.facing = 1 if facing >= 0 else -1
	fx.pos = world_rect.get_center()
	match tag:
		&"launcher":
			fx.duration = 0.22
			fx.primary_color = Color(1.0, 0.96, 0.80, 1.0)
			fx.secondary_color = Color(1.0, 0.68, 0.24, 0.95)
			fx.glow_color = Color(1.0, 0.28, 0.18, 0.42)
		&"heavy", &"slam":
			fx.duration = 0.24
			fx.primary_color = Color(1.0, 0.94, 0.76, 1.0)
			fx.secondary_color = Color(1.0, 0.56, 0.20, 0.95)
			fx.glow_color = Color(1.0, 0.22, 0.16, 0.44)
		&"flash_counter":
			fx.duration = 0.28
			fx.primary_color = Color(1.0, 1.0, 1.0, 1.0)
			fx.secondary_color = Color(0.28, 0.96, 1.0, 0.96)
			fx.glow_color = Color(0.18, 0.78, 1.0, 0.48)
		_:
			fx.duration = 0.14
			fx.primary_color = Color(0.96, 0.99, 1.0, 0.96)
			fx.secondary_color = Color(0.40, 0.90, 1.0, 0.88)
			fx.glow_color = Color(0.22, 0.72, 1.0, 0.34)
	_effects.append(fx)
	queue_redraw()


func spawn_cut_line(world_pos: Vector2, angle: float, length: float, core_col: Color, glow_col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"cut_line"
	fx.pos = world_pos
	fx.angle = angle
	fx.scale_factor = length
	fx.primary_color = core_col
	fx.secondary_color = glow_col
	fx.duration = dur
	_effects.append(fx)
	queue_redraw()


func spawn_shockwave(world_pos: Vector2, max_radius: float, col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"shockwave"
	fx.pos = world_pos
	fx.scale_factor = max_radius
	fx.primary_color = col
	fx.duration = dur
	_effects.append(fx)
	queue_redraw()


func spawn_ground_crack(world_pos: Vector2, scale_f: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"ground_crack"
	fx.pos = Vector2(world_pos.x, FLOOR_Y)
	fx.scale_factor = scale_f
	fx.duration = 1.6
	fx.primary_color = Color(0.08, 0.09, 0.12, 0.85)
	fx.secondary_color = Color(1.0, 0.62, 0.25, 0.70)
	_effects.append(fx)
	queue_redraw()


func spawn_spawn_smoke(world_pos: Vector2) -> void:
	spawn_shockwave(world_pos + Vector2(0.0, -48.0), 68.0, Color(0.55, 0.68, 0.88), 0.28)
	spawn_spark_burst(world_pos + Vector2(0.0, -42.0), Vector2(0.0, -120.0), 10, Color(0.72, 0.82, 0.96), Color(0.32, 0.42, 0.58))


func spawn_spark_burst(origin: Vector2, bias_vel: Vector2, count: int, col_a: Color, col_b: Color) -> void:
	for i in range(count):
		var sp := SparkParticle.new()
		sp.pos = origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
		sp.prev_pos = sp.pos
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(120.0, 420.0)
		sp.vel = Vector2(cos(ang), sin(ang)) * spd + bias_vel * _rng.randf_range(0.45, 0.95)
		sp.color = col_a if i % 2 == 0 else col_b
		sp.size = _rng.randf_range(1.8, 3.6)
		sp.duration = _rng.randf_range(0.18, 0.38)
		_sparks.append(sp)
	queue_redraw()


func spawn_hit_spark(world_pos: Vector2, heavy: bool = false) -> void:
	spawn_spark_burst(
		world_pos,
		Vector2(0.0, -140.0),
		10 if heavy else 5,
		Color(1.0, 0.85, 0.45) if heavy else Color(0.85, 0.96, 1.0),
		Color(1.0, 0.34, 0.22) if heavy else Color(0.40, 0.90, 1.0)
	)


func spawn_dust_ring(world_pos: Vector2, scale_factor: float = 1.0) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"dust_ring"
	fx.pos = Vector2(world_pos.x, FLOOR_Y)
	fx.rect = Rect2(fx.pos - Vector2(68.0 * scale_factor, 18.0), Vector2(136.0 * scale_factor, 36.0))
	fx.scale_factor = scale_factor
	fx.duration = 0.32
	fx.primary_color = Color(0.86, 0.89, 0.94, 0.72)
	fx.secondary_color = Color(1.0, 0.75, 0.35, 0.55)
	_effects.append(fx)
	queue_redraw()


func spawn_telegraph_glint(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"telegraph"
	fx.pos = world_pos
	fx.duration = 0.26
	fx.primary_color = Color(1.0, 0.16, 0.28, 1.0)
	fx.secondary_color = Color(1.0, 0.92, 0.94, 1.0)
	_effects.append(fx)
	queue_redraw()


func clear_all() -> void:
	_effects.clear()
	_sparks.clear()
	queue_redraw()


func _draw() -> void:
	# Draw lingering ground cracks first (underneath slash arcs)
	for fx: ActiveEffect in _effects:
		if fx.kind != &"ground_crack":
			continue
		var t := clampf(fx.age / fx.duration, 0.0, 1.0)
		var alpha := 1.0 - pow(t, 1.8)
		var w := 56.0 * fx.scale_factor
		var glow_a := maxf(0.0, 1.0 - t * 3.5)
		if glow_a > 0.01:
			draw_line(fx.pos + Vector2(-w, 1.0), fx.pos + Vector2(w, 1.0), Color(fx.secondary_color.r, fx.secondary_color.g, fx.secondary_color.b, glow_a), 5.0)
		var c := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, alpha)
		draw_line(fx.pos + Vector2(-w * 0.9, 1.0), fx.pos + Vector2(-w * 0.35, 11.0), c, 2.5)
		draw_line(fx.pos + Vector2(-w * 0.35, 11.0), fx.pos + Vector2(w * 0.2, 6.0), c, 2.5)
		draw_line(fx.pos + Vector2(w * 0.2, 6.0), fx.pos + Vector2(w * 0.85, 14.0), c, 2.0)
		draw_line(fx.pos + Vector2(-w * 0.15, 2.0), fx.pos + Vector2(w * 0.1, 18.0), c, 2.0)

	# Draw main slash arcs, shockwaves, dust rings, cut lines, telegraph glints
	for fx: ActiveEffect in _effects:
		if fx.kind == &"ground_crack":
			continue
		var t: float = clampf(fx.age / fx.duration, 0.0, 1.0)
		var alpha: float = 1.0 - t * t
		var p_col := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, fx.primary_color.a * alpha)
		var s_col := Color(fx.secondary_color.r, fx.secondary_color.g, fx.secondary_color.b, fx.secondary_color.a * alpha)
		var g_col := Color(fx.glow_color.r, fx.glow_color.g, fx.glow_color.b, fx.glow_color.a * alpha)

		match fx.kind:
			&"shockwave":
				var r := lerpf(14.0, fx.scale_factor, pow(t, 0.55))
				var width := lerpf(6.5, 1.0, t)
				draw_arc(fx.pos, r, 0.0, TAU, 28, p_col, width, true)
			&"cut_line":
				var half_len := fx.scale_factor * 0.5 * lerpf(0.65, 1.15, pow(t, 0.4))
				var dir := Vector2(cos(fx.angle), sin(fx.angle))
				var a := fx.pos - dir * half_len
				var b := fx.pos + dir * half_len
				draw_line(a, b, s_col, lerpf(10.0, 1.5, t), true)
				draw_line(a, b, p_col, lerpf(4.0, 0.5, t), true)
			&"dust_ring":
				var rx := fx.rect.size.x * lerpf(0.25, 1.15, pow(t, 0.6))
				var ry := fx.rect.size.y * lerpf(0.8, 0.3, t)
				draw_line(fx.pos + Vector2(-rx, -1.0), fx.pos + Vector2(rx, -1.0), p_col, 6.0 * (1.0 - t) + 1.5)
				for side: int in [-1, 1]:
					var puff_pos := fx.pos + Vector2(float(side) * rx * 0.72, -ry * 0.55)
					draw_circle(puff_pos, lerpf(12.0, 22.0, t) * fx.scale_factor * (1.0 - t * 0.5), Color(p_col.r, p_col.g, p_col.b, p_col.a * 0.55))
			&"telegraph":
				var pulse := sin(t * PI)
				var sz := lerpf(10.0, 44.0, pulse)
				draw_line(fx.pos + Vector2(-sz, 0.0), fx.pos + Vector2(sz, 0.0), p_col, 5.0 * pulse + 1.0)
				draw_line(fx.pos + Vector2(0.0, -sz), fx.pos + Vector2(0.0, sz), p_col, 5.0 * pulse + 1.0)
				draw_arc(fx.pos, sz * 0.52, 0.0, TAU, 20, p_col, 2.5, true)
				draw_circle(fx.pos, sz * 0.22, s_col)
			&"launcher":
				_draw_luminous_blade_arc(fx.rect, fx.facing, -0.58 * PI, 0.34 * PI, p_col, s_col, g_col, true, t)
			&"slam":
				_draw_luminous_blade_arc(fx.rect, fx.facing, -0.48 * PI, 0.48 * PI, p_col, s_col, g_col, false, t)
				for k in range(-1, 2):
					var off := Vector2(float(k) * 20.0, -20.0)
					draw_line(
						fx.pos + off - Vector2(24.0 * float(fx.facing), 52.0),
						fx.pos + off + Vector2(28.0 * float(fx.facing), 54.0),
						s_col,
						3.0 * alpha
					)
			&"flash_counter":
				var left_x := fx.rect.position.x - 70.0
				var right_x := fx.rect.end.x + 70.0
				var mid_y := fx.pos.y
				draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), g_col, 32.0 * alpha)
				draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), s_col, 14.0 * alpha)
				draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), p_col, 5.0 * alpha)
			&"light_thrust":
				var tip := fx.pos + Vector2(fx.rect.size.x * 0.58 * float(fx.facing), 0.0)
				var base := fx.pos - Vector2(fx.rect.size.x * 0.45 * float(fx.facing), 0.0)
				var h := fx.rect.size.y * 0.34 * (1.0 - t * 0.4)
				var cone := PackedVector2Array([base + Vector2(0.0, -h), tip, base + Vector2(0.0, h)])
				draw_colored_polygon(cone, s_col)
				draw_line(base, tip, p_col, 4.5 * alpha)
			_:
				_draw_luminous_blade_arc(fx.rect, fx.facing, -0.36 * PI, 0.36 * PI, p_col, s_col, g_col, fx.kind == &"light_up", t)

	# Draw flying bounce-capable spark streaks on top
	for sp: SparkParticle in _sparks:
		var t := clampf(sp.age / sp.duration, 0.0, 1.0)
		var alpha := 1.0 - t
		var col := Color(sp.color.r, sp.color.g, sp.color.b, alpha)
		var tail := sp.pos - sp.vel * 0.028
		draw_line(tail, sp.pos, col, sp.size * (1.0 - t * 0.5), true)


func _draw_luminous_blade_arc(
	rect: Rect2,
	facing: int,
	start_a: float,
	end_a: float,
	core_col: Color,
	mid_col: Color,
	glow_col: Color,
	rising: bool,
	t: float
) -> void:
	var center := rect.get_center() - Vector2(rect.size.x * 0.28 * float(facing), 0.0)
	var rx := rect.size.x * 0.72
	var ry := rect.size.y * 0.52
	var steps := 14
	var tail_trim := t * 0.35

	var outer_glow := PackedVector2Array()
	var inner_glow := PackedVector2Array()
	var outer_mid := PackedVector2Array()
	var inner_mid := PackedVector2Array()
	var core_line := PackedVector2Array()

	for i in range(steps + 1):
		var frac := lerpf(tail_trim, 1.0, float(i) / float(steps))
		var ang := lerpf(end_a, start_a, frac) if rising else lerpf(start_a, end_a, frac)
		# Sharp razor taper toward leading tip (frac=1) and trailing tail (frac=tail_trim)
		var local_u := float(i) / float(steps)
		var taper := pow(sin(local_u * PI), 0.75) * lerpf(0.25, 1.0, local_u)
		var dir := Vector2(cos(ang) * rx * float(facing), sin(ang) * ry)

		outer_glow.append(center + dir * 1.08)
		inner_glow.append(center + dir * (1.0 - 0.44 * taper))
		outer_mid.append(center + dir * 1.02)
		inner_mid.append(center + dir * (1.0 - 0.28 * taper))
		core_line.append(center + dir * 0.98)

	var glow_poly := PackedVector2Array()
	for p in outer_glow:
		glow_poly.append(p)
	for i in range(inner_glow.size() - 1, -1, -1):
		glow_poly.append(inner_glow[i])

	var mid_poly := PackedVector2Array()
	for p in outer_mid:
		mid_poly.append(p)
	for i in range(inner_mid.size() - 1, -1, -1):
		mid_poly.append(inner_mid[i])

	draw_colored_polygon(glow_poly, glow_col)
	draw_colored_polygon(mid_poly, mid_col)
	draw_polyline(core_line, core_col, 3.5 * (1.0 - t * 0.5), true)
