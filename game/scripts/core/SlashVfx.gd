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
	var glow_color: Color = Color(0.2, 0.8, 1.0, 0.45)
	var scale_factor: float = 1.0


class SparkParticle:
	extends RefCounted
	var pos: Vector2
	var vel: Vector2
	var color: Color
	var size: float = 2.4
	var age: float = 0.0
	var duration: float = 0.30
	var gravity: float = 960.0


class AdditiveCanvas:
	extends Node2D
	var owner_vfx: SlashVfx
	func _draw() -> void:
		if owner_vfx != null:
			owner_vfx._draw_additive(self)


var _effects: Array[ActiveEffect] = []
var _sparks: Array[SparkParticle] = []
var _additive_layer: AdditiveCanvas
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 24
	_rng.randomize()

	_additive_layer = AdditiveCanvas.new()
	_additive_layer.owner_vfx = self
	_additive_layer.z_index = 2
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_additive_layer.material = add_mat
	add_child(_additive_layer)

	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(_on_armor_clanged)
	CombatDirector.poise_broken.connect(_on_poise_broken)
	CombatDirector.ground_bounced.connect(_on_ground_bounced)
	CombatDirector.slam_impacted.connect(_on_slam_impacted)
	CombatDirector.wall_bounced.connect(_on_wall_bounced)
	CombatDirector.counter_break_triggered.connect(_on_counter_break)
	CombatDirector.back_break_triggered.connect(_on_back_break)
	CombatDirector.enemy_stepped.connect(_on_enemy_stepped)
	CombatDirector.blink_chased.connect(_on_blink_chased)
	CombatDirector.enemy_defeated.connect(_on_enemy_defeated)


func _on_hit_visual(world_pos: Vector2, _dmg: int, facing: int, kind: StringName) -> void:
	match kind:
		&"iaido_beam":
			spawn_impact_star(world_pos, 115.0, Color(1.0, 0.96, 0.72), Color(1.0, 0.62, 0.22), 0.26)
			spawn_cut_line(world_pos, -0.08 * float(facing), 340.0, Color(1.0, 1.0, 0.90), Color(1.0, 0.72, 0.24), 0.30)
			spawn_cut_line(world_pos, 0.42 * float(facing), 210.0, Color(1.0, 0.95, 0.80), Color(1.0, 0.32, 0.18), 0.26)
			spawn_shockwave(world_pos, 150.0, Color(1.0, 0.82, 0.34), 0.32)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 380.0, -160.0), 22, Color(1.0, 0.92, 0.56), Color(1.0, 0.42, 0.20))
		&"flash_counter":
			spawn_impact_star(world_pos, 110.0, Color(1.0, 1.0, 1.0), Color(0.24, 0.96, 1.0), 0.26)
			spawn_cut_line(world_pos, -0.18 * float(facing), 300.0, Color(1.0, 1.0, 1.0), Color(0.22, 0.96, 1.0), 0.28)
			spawn_shockwave(world_pos, 130.0, Color(0.45, 0.98, 1.0), 0.30)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 340.0, -130.0), 20, Color(0.75, 0.98, 1.0), Color(1.0, 1.0, 1.0))
		&"slam":
			spawn_impact_star(world_pos, 96.0, Color(1.0, 0.92, 0.62), Color(1.0, 0.32, 0.18), 0.24)
			spawn_cut_line(world_pos, 0.95 * float(facing), 210.0, Color(1.0, 0.92, 0.65), Color(1.0, 0.30, 0.18), 0.25)
			spawn_shockwave(world_pos, 118.0, Color(1.0, 0.65, 0.24), 0.28)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 200.0, 290.0), 18, Color(1.0, 0.78, 0.32), Color(1.0, 0.32, 0.20))
		&"launcher":
			spawn_impact_star(world_pos, 86.0, Color(1.0, 0.94, 0.68), Color(1.0, 0.45, 0.22), 0.22)
			spawn_cut_line(world_pos, -1.14 * float(facing), 195.0, Color(1.0, 0.95, 0.70), Color(1.0, 0.42, 0.22), 0.24)
			spawn_shockwave(world_pos, 102.0, Color(1.0, 0.76, 0.30), 0.24)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 120.0, -370.0), 16, Color(1.0, 0.84, 0.38), Color(1.0, 0.38, 0.22))
		&"heavy":
			spawn_impact_star(world_pos, 78.0, Color(1.0, 0.90, 0.62), Color(1.0, 0.44, 0.22), 0.20)
			spawn_cut_line(world_pos, 0.32 * float(facing), 175.0, Color(1.0, 0.92, 0.68), Color(1.0, 0.42, 0.22), 0.21)
			spawn_shockwave(world_pos, 84.0, Color(1.0, 0.70, 0.28), 0.22)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 280.0, -145.0), 14, Color(1.0, 0.80, 0.34), Color(1.0, 0.38, 0.22))
		_:
			spawn_impact_star(world_pos, 48.0, Color(0.95, 0.99, 1.0), Color(0.32, 0.92, 1.0), 0.14)
			spawn_cut_line(world_pos, _rng.randf_range(-0.48, 0.48), 125.0, Color(0.96, 0.99, 1.0), Color(0.36, 0.92, 1.0), 0.16)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 220.0, -95.0), 9, Color(0.88, 0.98, 1.0), Color(0.35, 0.90, 1.0))


func _on_armor_clanged(_target: Node, world_pos: Vector2, _dmg: int) -> void:
	spawn_impact_star(world_pos, 52.0, Color(1.0, 0.90, 0.52), Color(0.88, 0.62, 0.20), 0.16)
	spawn_shockwave(world_pos, 56.0, Color(0.94, 0.74, 0.32), 0.18)
	spawn_spark_burst(world_pos, Vector2(0.0, -150.0), 10, Color(1.0, 0.88, 0.50), Color(0.84, 0.60, 0.20))


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 128.0, Color(1.0, 0.96, 0.68), Color(1.0, 0.68, 0.16), 0.32)
	spawn_shockwave(world_pos, 148.0, Color(1.0, 0.84, 0.26), 0.34)
	spawn_spark_burst(world_pos, Vector2(0.0, -230.0), 24, Color(1.0, 0.92, 0.50), Color(1.0, 0.56, 0.16))


func _on_ground_bounced(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.5)
	spawn_ground_crack(world_pos, 1.15)
	spawn_shockwave(world_pos + Vector2(0.0, -8.0), 120.0, Color(1.0, 0.72, 0.30), 0.28)


func _on_slam_impacted(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.9)
	spawn_ground_crack(world_pos, 1.55)
	spawn_slam_pillar(world_pos)
	spawn_shockwave(world_pos + Vector2(0.0, -6.0), 170.0, Color(1.0, 0.52, 0.22), 0.34)
	spawn_spark_burst(world_pos + Vector2(0.0, -10.0), Vector2(0.0, -310.0), 22, Color(1.0, 0.84, 0.38), Color(1.0, 0.34, 0.18))


func _on_wall_bounced(_target: Node, world_pos: Vector2, normal_x: float) -> void:
	spawn_impact_star(world_pos, 92.0, Color(1.0, 0.94, 0.74), Color(1.0, 0.56, 0.24), 0.24)
	spawn_shockwave(world_pos, 108.0, Color(0.95, 0.78, 0.45), 0.26)
	spawn_spark_burst(world_pos, Vector2(normal_x * 260.0, -160.0), 18, Color(1.0, 0.88, 0.56), Color(0.75, 0.82, 0.92))


func _on_counter_break(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 118.0, Color(1.0, 0.92, 0.86), Color(1.0, 0.24, 0.22), 0.28)
	spawn_shockwave(world_pos, 134.0, Color(1.0, 0.30, 0.26), 0.30)
	spawn_spark_burst(world_pos, Vector2(0.0, -240.0), 20, Color(1.0, 0.42, 0.32), Color(1.0, 0.88, 0.48))


func _on_back_break(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 96.0, Color(1.0, 0.96, 0.76), Color(1.0, 0.76, 0.20), 0.24)
	spawn_shockwave(world_pos, 98.0, Color(1.0, 0.82, 0.28), 0.24)


func _on_enemy_stepped(_player: Node, _target: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 86.0, Color(0.36, 0.96, 1.0), 0.24)
	spawn_spark_burst(world_pos, Vector2(0.0, 180.0), 14, Color(0.55, 0.98, 1.0), Color(1.0, 0.86, 0.36))


func _on_blink_chased(_player: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"blink_warp"
	fx.pos = from_pos
	fx.rect = Rect2(to_pos, Vector2.ZERO)
	fx.duration = 0.22
	fx.primary_color = Color(0.94, 0.99, 1.0, 0.95)
	fx.secondary_color = Color(0.24, 0.92, 1.0, 0.72)
	fx.glow_color = Color(0.14, 0.64, 1.0, 0.36)
	_effects.append(fx)
	spawn_shockwave(to_pos + Vector2(0.0, -48.0), 64.0, Color(0.32, 0.96, 1.0), 0.20)
	_redraw_both()


func _on_enemy_defeated(_enemy: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 96.0, Color(1.0, 0.55, 0.58), Color(0.92, 0.22, 0.34), 0.32)
	spawn_shockwave(world_pos, 110.0, Color(0.96, 0.34, 0.44), 0.36)
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 26, Color(1.0, 0.42, 0.50), Color(0.32, 0.24, 0.42))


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
			sp.vel.y += sp.gravity * real_delta
			sp.pos += sp.vel * real_delta
			if sp.pos.y > FLOOR_Y:
				sp.pos.y = FLOOR_Y
				sp.vel.y = -absf(sp.vel.y) * 0.48
				sp.vel.x *= 0.74
			alive_sparks.append(sp)
	_sparks = alive_sparks

	queue_redraw()
	if _additive_layer != null:
		_additive_layer.queue_redraw()


func spawn_slash(world_rect: Rect2, facing: int, tag: StringName) -> void:
	var fx := ActiveEffect.new()
	fx.kind = tag
	fx.rect = world_rect
	fx.facing = 1 if facing >= 0 else -1
	fx.pos = world_rect.get_center()
	match tag:
		&"launcher":
			fx.duration = 0.24
			fx.primary_color = Color(1.0, 0.96, 0.78, 0.95)
			fx.secondary_color = Color(1.0, 0.58, 0.16, 0.68)
			fx.glow_color = Color(1.0, 0.24, 0.10, 0.30)
		&"heavy", &"slam":
			fx.duration = 0.26
			fx.primary_color = Color(1.0, 0.94, 0.74, 0.95)
			fx.secondary_color = Color(1.0, 0.46, 0.14, 0.68)
			fx.glow_color = Color(1.0, 0.18, 0.08, 0.32)
		&"iaido_beam":
			fx.duration = 0.34
			fx.primary_color = Color(1.0, 1.0, 0.88, 0.98)
			fx.secondary_color = Color(1.0, 0.68, 0.16, 0.74)
			fx.glow_color = Color(1.0, 0.34, 0.10, 0.34)
		&"flurry":
			fx.duration = 0.20
			fx.primary_color = Color(1.0, 0.94, 0.80, 0.95)
			fx.secondary_color = Color(1.0, 0.44, 0.22, 0.66)
			fx.glow_color = Color(0.95, 0.18, 0.32, 0.28)
		&"whirlwind":
			fx.duration = 0.24
			fx.primary_color = Color(0.94, 0.99, 1.0, 0.95)
			fx.secondary_color = Color(0.24, 0.86, 1.0, 0.64)
			fx.glow_color = Color(1.0, 0.62, 0.18, 0.26)
		&"otg_sweep":
			fx.duration = 0.22
			fx.primary_color = Color(1.0, 0.92, 0.72, 0.95)
			fx.secondary_color = Color(1.0, 0.48, 0.18, 0.66)
			fx.glow_color = Color(1.0, 0.22, 0.12, 0.28)
		&"flash_counter":
			fx.duration = 0.30
			fx.primary_color = Color(1.0, 1.0, 1.0, 0.98)
			fx.secondary_color = Color(0.20, 0.92, 1.0, 0.72)
			fx.glow_color = Color(0.12, 0.68, 1.0, 0.32)
		_:
			fx.duration = 0.16
			fx.primary_color = Color(0.94, 0.99, 1.0, 0.92)
			fx.secondary_color = Color(0.22, 0.82, 1.0, 0.56)
			fx.glow_color = Color(0.12, 0.58, 1.0, 0.24)
	_effects.append(fx)
	_redraw_both()


func spawn_impact_star(world_pos: Vector2, size_px: float, core_col: Color, glow_col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"impact_star"
	fx.pos = world_pos
	fx.scale_factor = size_px
	fx.angle = _rng.randf_range(-0.35, 0.35)
	fx.primary_color = core_col
	fx.secondary_color = glow_col
	fx.duration = dur
	_effects.append(fx)
	_redraw_both()


func spawn_slam_pillar(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"slam_pillar"
	fx.pos = Vector2(world_pos.x, FLOOR_Y)
	fx.duration = 0.32
	fx.primary_color = Color(1.0, 0.92, 0.66, 0.92)
	fx.secondary_color = Color(1.0, 0.42, 0.18, 0.65)
	_effects.append(fx)
	_redraw_both()


func spawn_charge_pulse(world_pos: Vector2, fully_ready: bool) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"charge_ring"
	fx.pos = world_pos
	fx.scale_factor = 78.0 if fully_ready else 52.0
	fx.duration = 0.22 if fully_ready else 0.14
	fx.primary_color = Color(1.0, 0.96, 0.74, 0.95) if fully_ready else Color(1.0, 0.72, 0.24, 0.65)
	_effects.append(fx)
	if fully_ready:
		spawn_impact_star(world_pos, 72.0, Color(1.0, 1.0, 0.88), Color(1.0, 0.76, 0.24), 0.20)
	_redraw_both()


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
	_redraw_both()


func spawn_shockwave(world_pos: Vector2, max_radius: float, col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"shockwave"
	fx.pos = world_pos
	fx.scale_factor = max_radius
	fx.primary_color = col
	fx.duration = dur
	_effects.append(fx)
	_redraw_both()


func spawn_ground_crack(world_pos: Vector2, scale_f: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"ground_crack"
	fx.pos = Vector2(world_pos.x, FLOOR_Y)
	fx.scale_factor = scale_f
	fx.duration = 1.8
	fx.primary_color = Color(0.06, 0.07, 0.10, 0.88)
	fx.secondary_color = Color(1.0, 0.60, 0.22, 0.80)
	_effects.append(fx)
	_redraw_both()


func spawn_spawn_smoke(world_pos: Vector2) -> void:
	spawn_shockwave(world_pos + Vector2(0.0, -48.0), 68.0, Color(0.55, 0.72, 0.95), 0.28)
	spawn_spark_burst(world_pos + Vector2(0.0, -42.0), Vector2(0.0, -120.0), 10, Color(0.72, 0.84, 0.98), Color(0.32, 0.45, 0.65))


func spawn_spark_burst(origin: Vector2, bias_vel: Vector2, count: int, col_a: Color, col_b: Color) -> void:
	for i in range(count):
		var sp := SparkParticle.new()
		sp.pos = origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(130.0, 460.0)
		sp.vel = Vector2(cos(ang), sin(ang)) * spd + bias_vel * _rng.randf_range(0.45, 0.98)
		sp.color = col_a if i % 2 == 0 else col_b
		sp.size = _rng.randf_range(1.8, 3.8)
		sp.duration = _rng.randf_range(0.18, 0.40)
		_sparks.append(sp)
	_redraw_both()


func spawn_dust_ring(world_pos: Vector2, scale_factor: float = 1.0) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"dust_ring"
	fx.pos = Vector2(world_pos.x, FLOOR_Y)
	fx.rect = Rect2(fx.pos - Vector2(68.0 * scale_factor, 18.0), Vector2(136.0 * scale_factor, 36.0))
	fx.scale_factor = scale_factor
	fx.duration = 0.32
	fx.primary_color = Color(0.84, 0.88, 0.94, 0.68)
	fx.secondary_color = Color(1.0, 0.72, 0.32, 0.50)
	_effects.append(fx)
	_redraw_both()


func spawn_telegraph_glint(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"telegraph"
	fx.pos = world_pos
	fx.duration = 0.28
	fx.primary_color = Color(1.0, 0.14, 0.26, 1.0)
	fx.secondary_color = Color(1.0, 0.95, 0.96, 1.0)
	_effects.append(fx)
	_redraw_both()


func clear_all() -> void:
	_effects.clear()
	_sparks.clear()
	_redraw_both()


func _redraw_both() -> void:
	queue_redraw()
	if _additive_layer != null:
		_additive_layer.queue_redraw()


## Normal-blended pass: opaque ground cracks and grounded dust puffs
func _draw() -> void:
	for fx: ActiveEffect in _effects:
		var t := clampf(fx.age / fx.duration, 0.0, 1.0)
		if fx.kind == &"ground_crack":
			var alpha := 1.0 - pow(t, 1.8)
			var w := 60.0 * fx.scale_factor
			var c := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, alpha)
			draw_line(fx.pos + Vector2(-w * 0.95, 1.0), fx.pos + Vector2(-w * 0.35, 12.0), c, 2.8)
			draw_line(fx.pos + Vector2(-w * 0.35, 12.0), fx.pos + Vector2(w * 0.22, 6.0), c, 2.8)
			draw_line(fx.pos + Vector2(w * 0.22, 6.0), fx.pos + Vector2(w * 0.90, 15.0), c, 2.4)
			draw_line(fx.pos + Vector2(-w * 0.15, 2.0), fx.pos + Vector2(w * 0.12, 20.0), c, 2.2)
		elif fx.kind == &"dust_ring":
			var alpha := 1.0 - t * t
			var p_col := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, fx.primary_color.a * alpha)
			var rx := fx.rect.size.x * lerpf(0.25, 1.18, pow(t, 0.58))
			var ry := fx.rect.size.y * lerpf(0.85, 0.28, t)
			draw_line(fx.pos + Vector2(-rx, -1.0), fx.pos + Vector2(rx, -1.0), p_col, 6.0 * (1.0 - t) + 1.5)
			for side: int in [-1, 1]:
				var puff_pos := fx.pos + Vector2(float(side) * rx * 0.72, -ry * 0.55)
				draw_circle(puff_pos, lerpf(11.0, 24.0, t) * fx.scale_factor * (1.0 - t * 0.45), Color(p_col.r, p_col.g, p_col.b, p_col.a * 0.45))


## Additive-blended pass (BLEND_MODE_ADD): radiant luminous blade trails, stars, beams, pillars & sparks!
func _draw_additive(canvas: Node2D) -> void:
	for fx: ActiveEffect in _effects:
		var t: float = clampf(fx.age / fx.duration, 0.0, 1.0)
		var alpha: float = 1.0 - t * t
		var p_col := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, fx.primary_color.a * alpha)
		var s_col := Color(fx.secondary_color.r, fx.secondary_color.g, fx.secondary_color.b, fx.secondary_color.a * alpha)
		var g_col := Color(fx.glow_color.r, fx.glow_color.g, fx.glow_color.b, fx.glow_color.a * alpha)

		match fx.kind:
			&"ground_crack":
				var glow_a := maxf(0.0, 1.0 - t * 3.8)
				if glow_a > 0.01:
					var w := 62.0 * fx.scale_factor
					canvas.draw_line(fx.pos + Vector2(-w, 0.0), fx.pos + Vector2(w, 0.0), Color(fx.secondary_color.r, fx.secondary_color.g, fx.secondary_color.b, glow_a), 6.0)
			&"dust_ring":
				pass
			&"impact_star":
				var sz := fx.scale_factor * lerpf(1.25, 0.25, pow(t, 0.55))
				var thick := lerpf(10.0, 1.5, t)
				for k in range(2):
					var a := fx.angle + float(k) * (PI * 0.5)
					var d := Vector2(cos(a), sin(a)) * sz
					var perp := Vector2(-d.y, d.x).normalized() * thick
					var diamond := PackedVector2Array([fx.pos + d, fx.pos + perp, fx.pos - d, fx.pos - perp])
					canvas.draw_colored_polygon(diamond, s_col)
					var core_d := d * 0.65
					var core_p := perp * 0.42
					canvas.draw_colored_polygon(PackedVector2Array([fx.pos + core_d, fx.pos + core_p, fx.pos - core_d, fx.pos - core_p]), p_col)
				canvas.draw_circle(fx.pos, sz * 0.22, Color(s_col.r, s_col.g, s_col.b, s_col.a * 0.45))
			&"slam_pillar":
				var h := lerpf(24.0, 260.0, pow(t, 0.4))
				var w := lerpf(58.0, 10.0, t)
				canvas.draw_rect(Rect2(fx.pos.x - w * 0.5, fx.pos.y - h, w, h), s_col, true)
				canvas.draw_rect(Rect2(fx.pos.x - w * 0.22, fx.pos.y - h * 0.9, w * 0.44, h * 0.9), p_col, true)
			&"charge_ring":
				var r := lerpf(fx.scale_factor, 10.0, pow(t, 0.7))
				canvas.draw_arc(fx.pos, r, 0.0, TAU, 24, p_col, lerpf(3.5, 1.5, t), true)
			&"blink_warp":
				var a := fx.pos + Vector2(0.0, -52.0)
				var b := fx.rect.position + Vector2(0.0, -52.0)
				canvas.draw_line(a, b, g_col, 24.0 * alpha, true)
				canvas.draw_line(a, b, s_col, 10.0 * alpha, true)
				canvas.draw_line(a, b, p_col, 3.5 * alpha, true)
			&"shockwave":
				var r := lerpf(14.0, fx.scale_factor, pow(t, 0.52))
				canvas.draw_arc(fx.pos, r, 0.0, TAU, 32, p_col, lerpf(7.0, 1.0, t), true)
				canvas.draw_arc(fx.pos, r * 0.78, 0.0, TAU, 24, Color(p_col.r, p_col.g, p_col.b, p_col.a * 0.45), lerpf(3.5, 0.5, t), true)
			&"cut_line":
				var half_len := fx.scale_factor * 0.5 * lerpf(0.65, 1.20, pow(t, 0.35))
				var dir := Vector2(cos(fx.angle), sin(fx.angle))
				var a := fx.pos - dir * half_len
				var b := fx.pos + dir * half_len
				canvas.draw_line(a, b, s_col, lerpf(12.0, 1.5, t), true)
				canvas.draw_line(a, b, p_col, lerpf(4.5, 0.6, t), true)
			&"telegraph":
				var pulse := sin(t * PI)
				var sz := lerpf(12.0, 48.0, pulse)
				canvas.draw_line(fx.pos + Vector2(-sz, 0.0), fx.pos + Vector2(sz, 0.0), p_col, 5.5 * pulse + 1.0)
				canvas.draw_line(fx.pos + Vector2(0.0, -sz), fx.pos + Vector2(0.0, sz), p_col, 5.5 * pulse + 1.0)
				canvas.draw_arc(fx.pos, sz * 0.55, 0.0, TAU, 24, p_col, 2.8, true)
				canvas.draw_circle(fx.pos, sz * 0.24, s_col)
			&"iaido_beam":
				var lx := fx.rect.position.x - 45.0
				var rx := fx.rect.end.x + 65.0
				var my := fx.pos.y
				canvas.draw_line(Vector2(lx, my), Vector2(rx, my), g_col, 48.0 * alpha)
				canvas.draw_line(Vector2(lx, my), Vector2(rx, my), s_col, 20.0 * alpha)
				canvas.draw_line(Vector2(lx, my), Vector2(rx, my), p_col, 7.0 * alpha)
				# Speed shards streaking along the iaido cut
				for k in range(-2, 3):
					var oy := float(k) * 14.0
					canvas.draw_line(Vector2(lx + 30.0, my + oy), Vector2(rx - 20.0, my + oy * 0.4), Color(s_col.r, s_col.g, s_col.b, s_col.a * 0.4), 1.8)
			&"whirlwind":
				var r := fx.rect.size.x * 0.48 * lerpf(0.75, 1.08, t)
				var spin_off := t * TAU * 1.4 * float(fx.facing)
				canvas.draw_arc(fx.pos, r, spin_off, spin_off + PI * 1.45, 22, g_col, 14.0 * alpha, true)
				canvas.draw_arc(fx.pos, r * 0.88, spin_off + 0.4, spin_off + PI * 1.35, 22, s_col, 7.0 * alpha, true)
				canvas.draw_arc(fx.pos, r * 0.84, spin_off + 0.6, spin_off + PI * 1.15, 20, p_col, 2.8 * alpha, true)
			&"flurry":
				for k in range(3):
					var ang := (-0.42 + float(k) * 0.42) * float(fx.facing)
					var d := Vector2(cos(ang), sin(ang)) * (fx.rect.size.x * 0.62)
					canvas.draw_line(fx.pos - d, fx.pos + d, g_col, 14.0 * alpha)
					canvas.draw_line(fx.pos - d, fx.pos + d, s_col, 6.0 * alpha)
					canvas.draw_line(fx.pos - d, fx.pos + d, p_col, 2.5 * alpha)
			&"otg_sweep":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, 0.08 * PI, 0.48 * PI, p_col, s_col, g_col, false, t)
			&"launcher":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.58 * PI, 0.34 * PI, p_col, s_col, g_col, true, t)
			&"slam":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.48 * PI, 0.48 * PI, p_col, s_col, g_col, false, t)
				for k in range(-1, 2):
					var off := Vector2(float(k) * 20.0, -22.0)
					canvas.draw_line(
						fx.pos + off - Vector2(26.0 * float(fx.facing), 58.0),
						fx.pos + off + Vector2(30.0 * float(fx.facing), 58.0),
						s_col,
						3.4 * alpha
					)
			&"flash_counter":
				var left_x := fx.rect.position.x - 85.0
				var right_x := fx.rect.end.x + 85.0
				var mid_y := fx.pos.y
				canvas.draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), g_col, 38.0 * alpha)
				canvas.draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), s_col, 16.0 * alpha)
				canvas.draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), p_col, 6.0 * alpha)
			&"light_thrust":
				var tip := fx.pos + Vector2(fx.rect.size.x * 0.62 * float(fx.facing), 0.0)
				var base := fx.pos - Vector2(fx.rect.size.x * 0.45 * float(fx.facing), 0.0)
				var h := fx.rect.size.y * 0.36 * (1.0 - t * 0.4)
				canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(0.0, -h * 1.4), tip, base + Vector2(0.0, h * 1.4)]), g_col)
				canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(0.0, -h), tip, base + Vector2(0.0, h)]), s_col)
				canvas.draw_line(base, tip, p_col, 5.0 * alpha)
			_:
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.36 * PI, 0.36 * PI, p_col, s_col, g_col, fx.kind == &"light_up", t)

	# Glowing velocity spark streaks
	for sp: SparkParticle in _sparks:
		var t := clampf(sp.age / sp.duration, 0.0, 1.0)
		var alpha := 1.0 - t
		var col := Color(sp.color.r, sp.color.g, sp.color.b, alpha)
		var tail := sp.pos - sp.vel * 0.032
		canvas.draw_line(tail, sp.pos, Color(col.r, col.g, col.b, alpha * 0.45), sp.size * 2.2 * (1.0 - t * 0.4), true)
		canvas.draw_line(tail, sp.pos, col, sp.size * (1.0 - t * 0.5), true)


func _draw_luminous_blade_arc(
	canvas: Node2D,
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
	var rx := rect.size.x * 0.74
	var ry := rect.size.y * 0.54
	var steps := 16
	var tail_trim := t * 0.42

	var outer_glow := PackedVector2Array()
	var inner_glow := PackedVector2Array()
	var outer_mid := PackedVector2Array()
	var inner_mid := PackedVector2Array()
	var core_line := PackedVector2Array()

	for i in range(steps + 1):
		var frac := lerpf(tail_trim, 1.0, float(i) / float(steps))
		var ang := lerpf(end_a, start_a, frac) if rising else lerpf(start_a, end_a, frac)
		var local_u := float(i) / float(steps)
		var taper := pow(sin(local_u * PI), 0.85) * lerpf(0.18, 1.0, local_u)
		var dir := Vector2(cos(ang) * rx * float(facing), sin(ang) * ry)

		outer_glow.append(center + dir * 1.12)
		inner_glow.append(center + dir * (1.0 - 0.42 * taper))
		outer_mid.append(center + dir * 1.03)
		inner_mid.append(center + dir * (1.0 - 0.24 * taper))
		core_line.append(center + dir * 0.99)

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

	canvas.draw_colored_polygon(glow_poly, glow_col)
	canvas.draw_colored_polygon(mid_poly, mid_col)
	canvas.draw_polyline(core_line, core_col, 3.8 * (1.0 - t * 0.45), true)
