class_name ChapterBoss
extends EnemyController

## A solo duel uses the normal combat hitbox, clash, dodge and break rules.
signal crimson_phase_started

enum Kind { WARDEN, KITE, SWORDMASTER }
enum Move { SWEEP, HAMMER, DIVE, CUT, MOON, FAN }
const NAMES := ["焚灯守 · 铁岳", "巡天鸦 · 归羽", "浪人剑圣 · 绯月"]
const COLORS := [Color("ffa65c"), Color("88eeff"), Color("ff617a")]
const HINTS := ["火油可削韧，跃过扫地斩", "避开落点，落地后追击", "近身重击拼刀，红闪瞬步反击"]
const WARNINGS := ["焚地横扫  ·  跳跃", "碎岩重劈  ·  穿背", "坠空斩  ·  离开落点", "居合连斩  ·  瞬步", "绯月断潮  ·  上高台或一闪", "三羽散射  ·  挥刀弹返"]
const FAN_ANGLES := [-0.42, 0.0, 0.42]
const ENRAGED_FAN_ANGLES := [-0.58, -0.29, 0.0, 0.29, 0.58]
## 强化后的首领档案：玩家侧零数值膨胀，首领侧采用独立的高压决战规格。
const MAX_HP_BY_KIND: Array[int] = [560, 500, 1000]
const MAX_POISE_BY_KIND: Array[int] = [124, 96, 168]
const MOVE_SPEED_BY_KIND: Array[float] = [215.0, 340.0, 348.0]
const SPRITE_SCALE_BY_KIND: Array[float] = [3.25, 3.10, 3.50]
const HURTBOX_BY_KIND: Array[Vector2] = [Vector2(64.0, 124.0), Vector2(56.0, 112.0), Vector2(64.0, 132.0)]
const FLOOR := ArenaGridOverlay.FLOOR_Y

var kind: Kind
var phase := 1
var move := Move.SWEEP
var _sequence := 0
var _followups := 0
var _followup_move := -1
var _takeoff := Vector2.ZERO
var _landing := Vector2.ZERO


func configure_duel(id: Kind) -> void:
	kind = id
	show_overhead_health = false
	var hp: int = MAX_HP_BY_KIND[id]
	var poise: int = MAX_POISE_BY_KIND[id]
	runtime.reset(hp, poise, -1 if target_player.position.x < position.x else 1)
	phase = 1
	_followups = 0
	_followup_move = -1
	_attack_cooldown_frames = 55
	move_speed = MOVE_SPEED_BY_KIND[id]
	var sprite_scale: float = SPRITE_SCALE_BY_KIND[id]
	match kind:
		Kind.WARDEN:
			animator.setup_sprite_set("res://assets/sprites/enemy_samurai", ENEMY_ANIMS, 1, sprite_scale, 22, Color("ffc486"))
		Kind.KITE:
			animator.setup_sprite_set("res://assets/sprites/enemy_samurai", ENEMY_ANIMS, 1, sprite_scale, 22, Color("90ddff"))
		Kind.SWORDMASTER:
			animator.setup_sprite_set("res://assets/sprites/player_ronin", SHADOW_RONIN_ANIMS, 1, sprite_scale, 19, Color("ff8b9e"))
	animator.set_facing(runtime.facing)
	animator.trigger_aura(COLORS[kind], 0.75)
	if hurtbox != null:
		var h_box: Vector2 = HURTBOX_BY_KIND[id]
		hurtbox.set_box_size(h_box, Vector2(0.0, -h_box.y * 0.5))


func get_archetype_label() -> String:
	return NAMES[kind]


func get_visual_scale() -> float:
	return SPRITE_SCALE_BY_KIND[kind]


func is_enraged() -> bool:
	if kind == Kind.SWORDMASTER:
		return phase >= 2
	return runtime.hp * 2 <= runtime.max_hp


func is_air_chase_target() -> bool:
	return kind == Kind.KITE and not runtime.is_grounded


func _minimum_hp() -> int:
	# A burn or overkill must also go through the phase change.
	return runtime.max_hp / 2 if kind == Kind.SWORDMASTER and phase == 1 else 0


func get_break_exec_threshold() -> int:
	return 0 if _minimum_hp() > 0 else ELITE_BREAK_EXEC_HITS


func step_combat_tick(delta: float) -> void:
	if kind == Kind.SWORDMASTER and phase == 1 and runtime.hp <= _minimum_hp():
		phase = 2
		_sequence = 0
		_followups = 0
		_enter_state(State.IDLE)
		velocity = Vector2.ZERO
		_followups = 0
		_followup_move = -1
		runtime.poise = runtime.max_poise
		runtime.poise_broken_frames = 0
		runtime.invuln_frames = 30
		hurtbox.set_vulnerable(false)
		_attack_cooldown_frames = 42
		animator.trigger_aura(COLORS[kind], 0.8)
		crimson_phase_started.emit()
	super.step_combat_tick(delta)


func _tick_approach(delta: float) -> void:
	if target_player == null or target_player.state == PlayerController.State.DEAD:
		_enter_state(State.IDLE)
		return
	var gap := target_player.global_position - global_position
	runtime.facing = 1 if gap.x >= 0 else -1
	animator.set_facing(runtime.facing)
	var distance := absf(gap.x)
	var flying := kind == Kind.KITE and runtime.poise > 0
	var reach := 560.0 if flying or phase == 2 else 185.0
	if kind == Kind.WARDEN:
		reach = 310.0 if _sequence % 2 == 0 and gap.y > -75 else 196.0
	if flying:
		var altitude := FLOOR - 190 + 22 * sin(CombatDirector.physics_frame * 0.08)
		velocity.y = clampf((altitude - position.y) * 5, -360, 360)
	else:
		if is_on_floor() and position.y < FLOOR - 40 and gap.y > 60:
			_drop_through_frames = 12
			collision_mask = 1
			position.y += 3
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	var closing := distance > (245 if flying else 94)
	var pressure_speed := move_speed * (1.10 if kind == Kind.SWORDMASTER and phase == 2 else 1.0)
	velocity.x = runtime.facing * pressure_speed if closing else 0.0
	animator.play(&"Jump" if flying else (&"Run" if closing else &"Idle"))
	if _attack_cooldown_frames > 0 or distance > reach or (not flying and not is_on_floor()):
		return
	if CombatDirector.request_attack_token(get_instance_id(), true):
		_start_enemy_attack()


func _start_enemy_attack() -> void:
	var gap := target_player.global_position - global_position
	_followups = 0
	_followup_move = -1
	match kind:
		Kind.WARDEN:
			move = Move.SWEEP if _sequence % 2 == 0 and gap.y > -75 else Move.HAMMER
			if is_enraged():
				_followups = 1
				_followup_move = int(Move.HAMMER if move == Move.SWEEP else Move.SWEEP)
		Kind.KITE:
			move = Move.FAN if _sequence % 2 == 1 and runtime.poise > 0 else Move.DIVE
			_followups = 2 if move == Move.DIVE and is_enraged() else 0
		Kind.SWORDMASTER:
			if phase == 2 and _sequence % 3 == 0:
				move = Move.MOON
			elif phase == 2 and (_sequence % 3 == 1 or absf(gap.x) > 200):
				move = Move.DIVE
				_followups = 2
			else:
				move = Move.CUT
				_followups = 2 if phase == 2 else 1
	_sequence += 1
	_prepare_strike(false)


func _prepare_strike(chained: bool) -> void:
	velocity = Vector2.ZERO
	var aim := target_player.global_position
	runtime.facing = 1 if aim.x >= position.x else -1
	animator.set_facing(runtime.facing)
	active_frames = 6
	recovery_frames = 34
	match move:
		Move.SWEEP:
			_set_strike(32 if chained else 42, 20 if chained else 24, Vector2(462, 52), Vector2(212, -26))
		Move.HAMMER:
			_set_strike(27 if chained else 35, 24 if chained else 30, Vector2(260, 224), Vector2(122, -112))
		Move.DIVE:
			_takeoff = global_position
			_landing = Vector2(clampf(aim.x, -arena_half_width + 50, arena_half_width - 50), FLOOR)
			_set_strike(30 if chained else 46, 18 if chained else 24, Vector2(184, 152), Vector2(0, -76))
			recovery_frames = 54
			# Fall through one-way platforms to the marked landing, even from the tower roof.
			_drop_through_frames = telegraph_frames + active_frames + 2
			collision_mask = 1
		Move.CUT:
			var high := aim.y < position.y - 80
			var height := 232.0 if high else 124.0
			_set_strike(21 if chained else 28, 16 if chained else 20, Vector2(238, height), Vector2(102, -height / 2))
		Move.FAN:
			_ranged_shot_queued = true
			_set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		Move.MOON:
			_set_strike(64, 36, Vector2(arena_half_width * 2, 104), Vector2(-position.x * runtime.facing, FLOOR - position.y - 52))
			recovery_frames = 60
	super._start_enemy_attack()


func _set_strike(windup: int, damage: int, extent: Vector2, center: Vector2) -> void:
	telegraph_frames = windup
	attack_damage = damage
	attack_box_size = extent
	attack_box_offset = center


func _tick_attack_telegraph(delta: float) -> void:
	super._tick_attack_telegraph(delta)
	if move == Move.FAN:
		velocity = Vector2.ZERO
	elif move == Move.DIVE:
		var t := float(_state_frame) / telegraph_frames if state == State.ATTACK_TELEGRAPH else 1.0
		var peak := Vector2(_landing.x, FLOOR - 258)
		var next := _takeoff.lerp(peak, smoothstep(0.0, 0.62, t)).lerp(_landing, smoothstep(0.74, 1.0, t))
		velocity = (next - global_position) / delta
		if t > 0.72 and _state_frame % 2 == 0 and afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.16)


func get_upcoming_attack_rect() -> Rect2:
	if move == Move.DIVE:
		return Rect2(_landing + Vector2(0, -76) - attack_box_size * 0.5, attack_box_size)
	return super.get_upcoming_attack_rect()


func _tick_attack_active(delta: float) -> void:
	if move == Move.DIVE:
		velocity = Vector2.ZERO
		if _state_frame == 1 and slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 1.25)
	super._tick_attack_active(delta)
	if move == Move.FAN:
		velocity = Vector2.ZERO


func _fire_projectile() -> void:
	var angles: Array = ENRAGED_FAN_ANGLES if is_enraged() else FAN_ANGLES
	for angle: float in angles:
		_launch_projectile(Projectile.Kind.FEATHER_DART, _aim_dir.rotated(angle))


func _tick_attack_recovery(delta: float) -> void:
	if _followups > 0 and _state_frame >= 6 and target_player.state != PlayerController.State.DEAD:
		if CombatDirector.request_attack_token(get_instance_id(), true):
			_followups -= 1
			if _followup_move >= 0:
				move = _followup_move as Move
				_followup_move = -1
			_prepare_strike(true)
			return
	super._tick_attack_recovery(delta)
	if state == State.IDLE:
		if kind == Kind.SWORDMASTER and phase == 2:
			_attack_cooldown_frames = 14
		elif is_enraged():
			_attack_cooldown_frames = 18
		else:
			_attack_cooldown_frames = 26


func _draw() -> void:
	if state == State.DEAD:
		return
	var accent: Color = COLORS[kind]
	var center := Vector2(0, -72)
	var time := CombatDirector.physics_frame * 0.045
	match kind:
		Kind.WARDEN:
			for i in range(7):
				var p := center + Vector2.from_angle(time * 0.4 + TAU * i / 7) * 84
				draw_circle(p, 8, Color("311e24"))
				draw_arc(p, 7, 0, TAU, 12, accent, 2, true)
				draw_circle(p, 2.4, Color("ffe4ab"))
		Kind.KITE:
			for side: float in [-1.0, 1.0]:
				for i in range(6):
					var root := center + Vector2(side * 14, 0)
					var tip := center + Vector2(side * (130 - 10 * i), -70 + 19 * i + sin(time * 4) * 16)
					var ridge := (root + tip) / 2 + Vector2(0, -25)
					draw_colored_polygon(PackedVector2Array([root, ridge, tip, ridge + Vector2(0, 16)]), Color("13253c"))
					draw_line(ridge, tip, accent, 1.6, true)
		Kind.SWORDMASTER:
			var radius := 88.0 if phase == 2 else 70.0
			draw_arc(center, radius, 0, TAU, 64, Color(accent, 0.48), 1.6, true)
			for i in range(phase * 3):
				var a := time + TAU * i / (phase * 3)
				draw_arc(center, radius, a, a + 0.38, 10, accent, 4, true)
	if state in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		_draw_warning()
	super._draw()


func _draw_warning() -> void:
	var active := state == State.ATTACK_ACTIVE
	var t := 1.0 if active else clampf(float(_state_frame) / float(maxi(1, telegraph_frames)), 0.0, 1.0)
	match move:
		Move.FAN:
			_draw_feather_volley_forecast(t, active)
		Move.SWEEP:
			_draw_sweep_forecast(_local_attack_rect(), t, active)
		Move.HAMMER:
			_draw_hammer_forecast(_local_attack_rect(), t, active)
		Move.DIVE:
			_draw_dive_forecast(t, active)
		Move.CUT:
			_draw_cut_forecast(_local_attack_rect(), t, active)
		Move.MOON:
			_draw_moon_tide_forecast(t, active)


func _local_attack_rect() -> Rect2:
	var rect := get_upcoming_attack_rect()
	rect.position -= global_position
	return rect


func _draw_ellipse_fill(center: Vector2, rx: float, ry: float, color: Color, steps: int = 36) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var points := PackedVector2Array()
	for i in range(steps):
		var angle := TAU * float(i) / float(steps)
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	draw_colored_polygon(points, color)


func _draw_ellipse_arc(center: Vector2, rx: float, ry: float, start_angle: float, end_angle: float, color: Color, width: float = 2.0, steps: int = 24) -> void:
	if rx <= 0.1 or ry <= 0.1:
		return
	var points := PackedVector2Array()
	for i in range(steps + 1):
		var angle := lerpf(start_angle, end_angle, float(i) / float(steps))
		points.append(center + Vector2(cos(angle) * rx, sin(angle) * ry))
	draw_polyline(points, color, width, true)


func _draw_ink_petal(center: Vector2, direction: Vector2, length: float, half_width: float, color: Color) -> void:
	if direction.length_squared() < 0.0001 or length <= 0.1:
		return
	var forward := direction.normalized()
	var side := Vector2(-forward.y, forward.x) * half_width
	draw_colored_polygon(PackedVector2Array([
		center - forward * length * 0.56,
		center + side + forward * length * 0.08,
		center + forward * length * 0.56,
		center - side + forward * length * 0.08,
	]), color)


func _draw_rhombus(center: Vector2, rx: float, ry: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		center + Vector2(0.0, -ry),
		center + Vector2(rx, 0.0),
		center + Vector2(0.0, ry),
		center + Vector2(-rx, 0.0),
	]), color)


## 和纸浪纹：用连续柔边墨带替代矩形预警框；顶部与底部均为流动曲线。
func _draw_ground_wave_ribbon(x0: float, x1: float, base_y: float, height: float, phase: float, fill: Color, segments: int = 28, depth: float = 6.0) -> void:
	if absf(x1 - x0) < 2.0 or height <= 0.1:
		return
	var previous_top := Vector2.ZERO
	var previous_bottom := Vector2.ZERO
	for i in range(segments + 1):
		var u := float(i) / float(segments)
		var x := lerpf(x0, x1, u)
		var taper := pow(maxf(0.001, sin(clampf(u, 0.012, 0.988) * PI)), 0.70)
		var swell := 0.58 + 0.26 * sin(u * PI * 2.4 - phase) + 0.16 * sin(u * PI * 4.8 + phase * 0.6)
		var top := Vector2(x, base_y - height * taper * swell + sin(u * PI * 5.0 - phase * 0.8) * height * 0.045)
		var bottom := Vector2(x, base_y + depth * taper + sin(u * PI * 3.0 + phase) * 1.4)
		if i > 0:
			# 每段拆为双三角，端点不退化，避免凹/退化多边形三角化失败。
			draw_colored_polygon(PackedVector2Array([previous_top, top, bottom]), fill)
			draw_colored_polygon(PackedVector2Array([previous_top, bottom, previous_bottom]), fill)
		previous_top = top
		previous_bottom = bottom


func _draw_sweep_forecast(rect: Rect2, t: float, active: bool) -> void:
	var accent: Color = COLORS[kind]
	var phase := float(CombatDirector.physics_frame) * 0.16
	var strength := clampf(0.58 + 0.42 * t + (0.22 if active else 0.0), 0.0, 1.3)
	var x0 := rect.position.x + 8.0
	var x1 := rect.end.x - 8.0
	var base_y := rect.end.y - 4.0
	# 多层半透明朱砂 / 暖金浪纹，自下而上收束成浪脊。
	_draw_ground_wave_ribbon(x0, x1, base_y, 48.0 * strength, phase, Color(0.34, 0.08, 0.08, 0.16 + 0.09 * t), 28, 8.0)
	_draw_ground_wave_ribbon(x0, x1, base_y - 1.0, 35.0 * strength, phase + 0.55, Color(accent.r * 0.88, accent.g * 0.58, accent.b * 0.38, 0.19 + 0.13 * t), 26, 6.0)
	_draw_ground_wave_ribbon(x0, x1, base_y - 2.0, 21.0 * strength, phase + 1.05, Color(1.0, 0.72, 0.38, 0.18 + 0.18 * t), 24, 3.5)
	_draw_ground_wave_ribbon(x0, x1, base_y - 3.0, 10.0 * strength, phase + 1.55, Color(1.0, 0.92, 0.72, 0.13 + 0.24 * t + (0.14 if active else 0.0)), 22, 1.0)
	# 沿浪脊翻卷的火星花瓣。
	for i in range(7):
		var u := fposmod(float(i) / 7.0 + phase * 0.008, 1.0)
		var x := lerpf(x0, x1, u)
		var crest := base_y - 43.0 * strength * pow(maxf(0.001, sin(u * PI)), 0.85) * (0.64 + 0.24 * sin(u * PI * 3.2 - phase * 1.3))
		var lift := 3.0 + 7.0 * (0.5 + 0.5 * sin(float(i) * 2.2 + phase * 1.7))
		var tangent := Vector2(cos(float(i) * 1.9 + phase) * 0.55, -1.0)
		var ember_alpha := clampf((0.22 + 0.36 * t) * (0.62 + 0.38 * sin(phase * 1.4 + float(i))), 0.0, 0.76)
		_draw_ink_petal(Vector2(x, crest - lift), tangent, 6.5 + 2.2 * float(i % 3), 2.2, Color(1.0, 0.84, 0.55, ember_alpha))


func _draw_hammer_forecast(rect: Rect2, t: float, active: bool) -> void:
	var accent: Color = COLORS[kind]
	var phase := float(CombatDirector.physics_frame) * 0.11
	var pulse := 0.5 + 0.5 * sin(phase * 2.0)
	var center := Vector2(rect.get_center().x, rect.end.y - 6.0)
	var strength := clampf(0.68 + 0.32 * t + (0.18 if active else 0.0), 0.0, 1.3)
	var rx := rect.size.x * 0.47 * strength
	var ry := 27.0 * strength
	# 地面投影墨晕与暖色冲击环。
	_draw_ellipse_fill(center + Vector2(0.0, 2.0), rx * 1.16, ry * 1.28, Color(0.05, 0.04, 0.07, 0.22))
	_draw_ellipse_fill(center, rx, ry, Color(accent.r * 0.82, accent.g * 0.52, accent.b * 0.42, 0.13 + 0.11 * t + (0.06 if active else 0.0)))
	for k in range(3):
		var scale := 1.0 - float(k) * 0.21 + 0.025 * sin(phase * 1.8 + float(k))
		var spin := phase * 0.42 * (1.0 if k % 2 == 0 else -1.0)
		for half in range(2):
			var a0 := spin + float(half) * PI + float(k) * 0.68
			_draw_ellipse_arc(center + Vector2(0.0, -float(k) * 1.5), rx * scale, ry * scale, a0, a0 + PI * 0.78, Color(1.0, 0.77, 0.45, 0.28 + 0.29 * t - 0.04 * float(k)), 2.7 - 0.55 * float(k), 24)
	# 墨心底与重锤符印。
	_draw_ellipse_fill(center, rx * 0.52, ry * 0.52, Color(0.10, 0.06, 0.07, 0.21 + 0.08 * t))
	if rx > 12.0 and ry > 6.0:
		draw_polyline(PackedVector2Array([
			center + Vector2(-rx * 0.46, 0.0),
			center + Vector2(0.0, -ry * 0.64),
			center + Vector2(rx * 0.46, 0.0),
			center + Vector2(0.0, ry * 0.64),
			center + Vector2(-rx * 0.46, 0.0),
		]), Color(1.0, 0.87, 0.60, 0.34 + 0.33 * t + (0.15 if active else 0.0)), 2.2, true)
	# 向符心收束的金色余烬。
	for i in range(8):
		var angle := phase * 0.16 + TAU * float(i) / 8.0
		var radius := 1.08 + 0.10 * sin(phase * 1.6 + float(i) * 1.3)
		var pos := center + Vector2(cos(angle) * rx * radius, sin(angle) * ry * radius * 0.86)
		var toward := Vector2(-cos(angle) * rx, -sin(angle) * ry * 0.86).normalized()
		var ember_size := 8.0 + 3.0 * sin(phase * 2.1 + float(i))
		_draw_ink_petal(pos, toward, ember_size, ember_size * 0.36, Color(1.0, 0.80 + 0.08 * pulse, 0.50, 0.27 + 0.30 * t))
	_draw_rhombus(center, 4.0 + 4.5 * pulse, 7.0 + 7.0 * pulse, Color(1.0, 0.93, 0.72, 0.30 + 0.38 * t + (0.16 if active else 0.0)))


func _draw_dive_forecast(t: float, active: bool) -> void:
	var accent: Color = COLORS[kind]
	var phase := float(CombatDirector.physics_frame) * 0.12
	var pulse := 0.5 + 0.5 * sin(phase * 2.3)
	var center := to_local(_landing + Vector2(0.0, -4.0))
	var strength := clampf(0.72 + 0.28 * t + (0.15 if active else 0.0), 0.0, 1.25)
	var rx := 88.0 * strength
	var ry := 27.0 * strength
	# 青羽落点：水面墨晕与两重旋弧，敌方俯冲越近越亮。
	_draw_ellipse_fill(center + Vector2(0.0, 2.0), rx * 1.24, ry * 1.32, Color(accent.r * 0.20, accent.g * 0.40, accent.b * 0.55, 0.17 + 0.07 * t))
	_draw_ellipse_fill(center, rx * 0.78, ry * 0.78, Color(accent.r * 0.38, accent.g * 0.78, accent.b * 0.95, 0.11 + 0.10 * t))
	for k in range(3):
		var scale := 1.0 - float(k) * 0.22 + 0.02 * pulse
		var spin := phase * 0.34 * (1.0 if k % 2 == 0 else -1.0)
		for segment in range(2):
			var a0 := spin + float(segment) * PI + float(k) * 0.82
			_draw_ellipse_arc(center, rx * scale, ry * scale, a0, a0 + PI * 0.74, Color(accent.r, accent.g, accent.b, 0.34 + 0.28 * t + 0.12 * pulse), 2.8 - 0.45 * float(k), 24)
	for i in range(4):
		var angle := phase * 0.28 + TAU * float(i) / 4.0
		var pos := center + Vector2(cos(angle) * rx * 0.88, sin(angle) * ry * 0.88)
		var tangent := Vector2(-sin(angle) * rx, cos(angle) * ry).normalized()
		_draw_ink_petal(pos, tangent, 18.0 + 3.0 * sin(phase + float(i)), 5.0, Color(accent.r, accent.g, accent.b, 0.34 + 0.30 * t))
	_draw_ink_petal(center + Vector2(0.0, -9.0), Vector2(0.0, 1.0), 24.0, 7.0, Color(1.0, 0.91, 0.62, 0.34 + 0.30 * t))
	# 从高空飘向落点的青羽，取代原先从首领指向地面的直线。
	for i in range(4):
		var fall := fposmod(float(i) / 4.0 + phase * 0.035, 1.0)
		var yy := center.y - 126.0 + fall * 94.0
		var xx := center.x + sin(fall * PI * 1.1 + float(i) * 1.9) * 10.0
		var alpha := (1.0 - fall * 0.48) * (0.29 + 0.38 * t)
		_draw_ink_petal(Vector2(xx, yy), Vector2(sin(float(i) + phase * 0.5) * 0.16, 1.0), 15.0 + fall * 5.0, 4.2, Color(accent.r, accent.g, accent.b, alpha))


func _draw_arc_ribbon(center: Vector2, rx: float, ry: float, facing: int, start_angle: float, end_angle: float, thickness: float, fill: Color, taper_power: float = 1.0, steps: int = 30) -> void:
	if absf(end_angle - start_angle) < 0.01 or rx <= thickness + 2.0 or ry <= thickness + 2.0:
		return
	var has_previous := false
	var previous_outer := Vector2.ZERO
	var previous_inner := Vector2.ZERO
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var angle := lerpf(start_angle, end_angle, u)
		var outer := center + Vector2(cos(angle) * rx * float(facing), sin(angle) * ry)
		var taper := pow(maxf(0.001, sin(u * PI)), 0.72)
		var band := thickness * (0.24 + 0.76 * taper) * taper_power
		var inner := center + Vector2(cos(angle) * maxf(1.0, rx - band) * float(facing), sin(angle) * maxf(1.0, ry - band))
		if has_previous:
			# 分段三角扇绘制月牙带，避免凹多边形三角化失败。
			draw_colored_polygon(PackedVector2Array([previous_outer, outer, inner]), fill)
			draw_colored_polygon(PackedVector2Array([previous_outer, inner, previous_inner]), fill)
		previous_outer = outer
		previous_inner = inner
		has_previous = true


func _draw_cut_forecast(rect: Rect2, t: float, active: bool) -> void:
	var accent: Color = COLORS[kind]
	var center := Vector2(0.0, -72.0)
	var facing := runtime.facing
	var far_x := maxf(absf(rect.position.x), absf(rect.end.x))
	var rx := clampf(far_x * 0.94, 110.0, 240.0)
	var ry := maxf(82.0, rect.size.y * 0.78)
	var span := 1.04
	var phase := float(CombatDirector.physics_frame) * 0.12
	var strength := clampf(0.68 + 0.32 * t + (0.16 if active else 0.0), 0.0, 1.28)
	# 居合月牙：扇形淡墨底、朱砂外弧与香槟金刃脊。
	_draw_arc_ribbon(center, rx * strength, ry * strength, facing, -span, span, 52.0, Color(accent.r * 0.56, accent.g * 0.18, accent.b * 0.28, 0.10 + 0.11 * t))
	_draw_arc_ribbon(center, rx * strength, ry * strength, facing, -span, span, 21.0, Color(accent.r, accent.g, accent.b, 0.17 + 0.23 * t))
	_draw_arc_ribbon(center, maxf(1.0, rx * strength - 8.0), maxf(1.0, ry * strength - 8.0), facing, -span, span, 6.0, Color(1.0, 0.86, 0.66, 0.18 + 0.25 * t + (0.12 if active else 0.0)), 0.55)
	var sweep_half := span * (0.18 + 0.38 * t)
	var sweep_center := sin(phase * 0.55) * span * 0.22
	var a0 := clampf(sweep_center - sweep_half, -span, span)
	var a1 := clampf(sweep_center + sweep_half, -span, span)
	if a1 - a0 > 0.08:
		_draw_arc_ribbon(center, maxf(1.0, rx * strength - 17.0), maxf(1.0, ry * strength - 17.0), facing, a0, a1, 10.0, Color(1.0, 0.95, 0.83, 0.21 + 0.22 * t), 1.0, 18)
	if active:
		_draw_arc_ribbon(center, maxf(1.0, rx * strength - 3.0), maxf(1.0, ry * strength - 3.0), facing, -span * 0.88, span * 0.88, 12.0, Color(1.0, 0.92, 0.76, 0.24), 0.8, 26)
	# 沿刀弧飘散的落樱。
	for i in range(5):
		var angle := lerpf(-span * 0.78, span * 0.78, (float(i) + 0.5) / 5.0) + sin(phase * 0.7 + float(i) * 1.4) * 0.06
		var pos := center + Vector2(cos(angle) * maxf(1.0, rx * strength - 20.0) * float(facing), sin(angle) * maxf(1.0, ry * strength - 20.0))
		var tangent := Vector2(-sin(angle) * ry * float(facing), cos(angle) * rx)
		_draw_ink_petal(pos, tangent, 11.0 + 2.0 * sin(phase + float(i)), 3.8, Color(1.0, 0.79 + 0.08 * sin(phase * 2.0 + float(i)), 0.76, 0.25 + 0.33 * t))


func _draw_moon_tide_forecast(t: float, active: bool) -> void:
	var accent: Color = COLORS[kind]
	var xa := to_local(Vector2(-arena_half_width - 96.0, FLOOR))
	var xb := to_local(Vector2(arena_half_width + 96.0, FLOOR))
	var x0 := xa.x
	var x1 := xb.x
	var floor_y := xa.y
	var phase := float(CombatDirector.physics_frame) * 0.085
	var strength := 0.72 + 0.28 * t + (0.14 if active else 0.0)
	# 绯月断潮：四层流动墨潮，波峰翻卷、波谷沉入地面，不设任何矩形边框。
	_draw_ground_wave_ribbon(x0, x1, floor_y + 1.0, 96.0 * strength, phase * 0.92, Color(0.24, 0.035, 0.09, 0.22 + 0.07 * t), 34, 10.0)
	_draw_ground_wave_ribbon(x0, x1, floor_y + 3.0, 74.0 * strength, phase * 0.92 + 0.6, Color(accent.r * 0.72, accent.g * 0.30, accent.b * 0.38, 0.18 + 0.09 * t), 32, 8.0)
	_draw_ground_wave_ribbon(x0, x1, floor_y + 5.0, 50.0 * strength, phase * 0.92 + 1.15, Color(accent.r, accent.g, accent.b, 0.16 + 0.12 * t + (0.10 if active else 0.0)), 30, 7.0)
	_draw_ground_wave_ribbon(x0, x1, floor_y + 6.0, 28.0 * strength, phase * 0.92 + 1.65, Color(1.0, 0.80, 0.67, 0.11 + 0.09 * t), 28, 5.0)
	if active:
		_draw_ground_wave_ribbon(x0, x1, floor_y + 4.0, 66.0 * strength, phase * 0.92 + 0.9, Color(1.0, 0.82, 0.70, 0.13), 30, 6.0)
	# 潮流内部的曲线水纹（非直线）。
	for lane in range(3):
		var points := PackedVector2Array()
		for i in range(49):
			var u := float(i) / 48.0
			var x := lerpf(x0, x1, u)
			var envelope := pow(maxf(0.0001, sin(u * PI)), 0.65)
			var y := floor_y - (18.0 + float(lane) * 15.0) * strength * envelope * (0.70 + 0.25 * sin(u * PI * 5.4 - phase * (1.2 + float(lane) * 0.21) + float(lane) * 1.7))
			points.append(Vector2(x, y))
		draw_polyline(points, Color(1.0, 0.76, 0.64, 0.13 + 0.11 * t), 1.5, true)
	# 随潮水漂流的血月花瓣与细碎金粉。
	for i in range(18):
		var u := fposmod(float(i) / 18.0 + phase * 0.008, 1.0)
		var x := lerpf(x0, x1, u)
		var envelope := pow(maxf(0.0001, sin(u * PI)), 0.80)
		var crest_y := floor_y - 78.0 * strength * envelope * (0.64 + 0.22 * sin(u * PI * 4.2 - phase))
		var px := x + sin(phase * 0.8 + float(i) * 2.1) * 9.0
		var py := crest_y - 4.0 + sin(phase * 1.1 + float(i)) * 5.0
		_draw_ink_petal(Vector2(px, py), Vector2(cos(phase * 0.5 + float(i)), sin(phase * 0.5 + float(i)) * 0.6), 6.0 + float(i % 3) * 2.0, 2.4, Color(1.0, 0.80, 0.72, (0.18 + 0.26 * t) * envelope))


func _draw_feather_volley_forecast(t: float, active: bool) -> void:
	var origin := Vector2(float(runtime.facing) * 24.0, -56.0)
	var angles: Array = ENRAGED_FAN_ANGLES if is_enraged() else FAN_ANGLES
	var phase := float(CombatDirector.physics_frame) * 0.12
	var base_color: Color = COLORS[kind]
	var tint := base_color.lerp(Color("ffecbd"), 0.22 + 0.38 * (1.0 if _aim_locked else 0.0))
	for j in range(angles.size()):
		var angle: float = float(angles[j])
		var direction := _aim_dir.rotated(angle)
		if direction.length_squared() < 0.001:
			direction = Vector2(float(runtime.facing), 0.0)
		direction = direction.normalized()
		var side := Vector2(-direction.y, direction.x)
		for i in range(10):
			var u := (float(i) + 0.4) / 10.0
			var distance := 46.0 + u * 430.0
			var drift := sin(phase - u * 6.0 + float(j) * 1.7) * 5.0 * (0.25 + 0.75 * u)
			var pos := origin + direction * distance + side * drift
			var pulse := 0.78 + 0.22 * sin(phase * 1.6 - u * 8.0 + float(j))
			var feather_len := (9.0 + u * 12.0) * pulse
			var taper := pow(maxf(0.001, sin(clampf(u, 0.02, 0.98) * PI)), 0.55)
			var alpha := (0.26 + 0.38 * t) * taper + (0.16 if active else 0.0)
			_draw_ink_petal(pos, direction, feather_len, feather_len * 0.32, Color(tint.r, tint.g, tint.b, clampf(alpha, 0.0, 0.86)))
			if i % 2 == 0:
				draw_circle(pos - direction * feather_len * 0.12, 1.0 + u * 1.4, Color(1.0, 0.95, 0.83, clampf(alpha * 1.2, 0.0, 0.9)))
