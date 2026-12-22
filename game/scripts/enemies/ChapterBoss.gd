class_name ChapterBoss
extends EnemyController

## A solo duel uses the normal combat hitbox, clash, dodge and break rules.
signal crimson_phase_started

enum Kind { WARDEN, KITE, SWORDMASTER }
enum Move { SWEEP, HAMMER, DIVE, CUT, MOON, FAN }
const NAMES := ["焚灯守 · 铁岳", "巡天鸦 · 归羽", "浪人剑圣 · 绯月"]
const COLORS := [Color("ffa65c"), Color("88eeff"), Color("ff617a")]
const HINTS := ["火油可削韧，跃过扫地斩", "避开落点，落地后追击", "近身重击拼刀，红闪瞬步反击"]
const WARNINGS := ["焚地横扫  ·  跳跃", "碎岩重劈  ·  穿背", "坠空斩  ·  离开落点", "二连居合  ·  瞬步", "绯月断潮  ·  上高台或一闪", "三羽散射  ·  挥刀弹返"]
const FAN_ANGLES := [-0.42, 0.0, 0.42]
const FLOOR := ArenaGridOverlay.FLOOR_Y

var kind: Kind
var phase := 1
var move := Move.SWEEP
var _sequence := 0
var _followups := 0
var _takeoff := Vector2.ZERO
var _landing := Vector2.ZERO


func configure_duel(id: Kind) -> void:
	kind = id
	show_overhead_health = false
	var hp: int = [420, 380, 760][id]
	var poise: int = [100, 76, 140][id]
	runtime.reset(hp, poise, -1 if target_player.position.x < position.x else 1)
	_attack_cooldown_frames = 55
	move_speed = 190 if kind == Kind.WARDEN else 320
	match kind:
		Kind.WARDEN:
			animator.setup_sprite_set("res://assets/sprites/enemy_samurai", ENEMY_ANIMS, 1, 2.65, 22, Color("ffc486"))
		Kind.KITE:
			animator.setup_sprite_set("res://assets/sprites/enemy_samurai", ENEMY_ANIMS, 1, 2.25, 22, Color("90ddff"))
		Kind.SWORDMASTER:
			animator.setup_sprite_set("res://assets/sprites/player_ronin", SHADOW_RONIN_ANIMS, 1, 2.9, 19, Color("ff8b9e"))
	animator.set_facing(runtime.facing)
	animator.trigger_aura(COLORS[kind], 0.75)


func get_archetype_label() -> String:
	return NAMES[kind]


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
	velocity.x = runtime.facing * move_speed if closing else 0.0
	animator.play(&"Jump" if flying else (&"Run" if closing else &"Idle"))
	if _attack_cooldown_frames > 0 or distance > reach or (not flying and not is_on_floor()):
		return
	if CombatDirector.request_attack_token(get_instance_id(), true):
		_start_enemy_attack()


func _start_enemy_attack() -> void:
	var gap := target_player.global_position - global_position
	_followups = 0
	match kind:
		Kind.WARDEN:
			move = Move.SWEEP if _sequence % 2 == 0 and gap.y > -75 else Move.HAMMER
		Kind.KITE:
			move = Move.FAN if _sequence % 2 == 1 and runtime.poise > 0 else Move.DIVE
			_followups = 1 if move == Move.DIVE and runtime.hp * 2 < runtime.max_hp else 0
		Kind.SWORDMASTER:
			if phase == 2 and _sequence % 3 == 0:
				move = Move.MOON
			elif phase == 2 and (_sequence % 3 == 1 or absf(gap.x) > 200):
				move = Move.DIVE
				_followups = 2
			else:
				move = Move.CUT
				_followups = 1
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
			_set_strike(42, 17, Vector2(450, 48), Vector2(207, -24))
		Move.HAMMER:
			_set_strike(35, 20, Vector2(244, 218), Vector2(114, -109))
		Move.DIVE:
			_takeoff = global_position
			_landing = Vector2(clampf(aim.x, -arena_half_width + 50, arena_half_width - 50), FLOOR)
			_set_strike(30 if chained else 46, 12, Vector2(166, 144), Vector2(0, -72))
			recovery_frames = 54
			# Fall through one-way platforms to the marked landing, even from the tower roof.
			_drop_through_frames = telegraph_frames + active_frames + 2
			collision_mask = 1
		Move.CUT:
			var high := aim.y < position.y - 80
			var height := 215.0 if high else 116.0
			_set_strike(21 if chained else 28, 13, Vector2(222, height), Vector2(96, -height / 2))
		Move.FAN:
			_ranged_shot_queued = true
			_set_strike(40, 8, Vector2.ZERO, Vector2.ZERO)
		Move.MOON:
			_set_strike(64, 26, Vector2(arena_half_width * 2, 88), Vector2(-position.x * runtime.facing, FLOOR - position.y - 44))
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
		return Rect2(_landing + Vector2(0, -72) - attack_box_size * 0.5, attack_box_size)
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
	for angle: float in FAN_ANGLES:
		_launch_projectile(Projectile.Kind.FEATHER_DART, _aim_dir.rotated(angle))


func _tick_attack_recovery(delta: float) -> void:
	if _followups > 0 and _state_frame >= 6 and target_player.state != PlayerController.State.DEAD:
		if CombatDirector.request_attack_token(get_instance_id(), true):
			_followups -= 1
			_prepare_strike(true)
			return
	super._tick_attack_recovery(delta)
	if state == State.IDLE:
		_attack_cooldown_frames = 20 if phase == 2 else 38


func _draw() -> void:
	if state == State.DEAD:
		return
	var accent: Color = COLORS[kind]
	var center := Vector2(0, -60)
	var time := CombatDirector.physics_frame * 0.045
	match kind:
		Kind.WARDEN:
			for i in range(7):
				var p := center + Vector2.from_angle(time * 0.4 + TAU * i / 7) * 70
				draw_circle(p, 7, Color("311e24"))
				draw_arc(p, 6, 0, TAU, 12, accent, 2, true)
				draw_circle(p, 2, Color("ffe4ab"))
		Kind.KITE:
			for side: float in [-1.0, 1.0]:
				for i in range(6):
					var root := center + Vector2(side * 12, 0)
					var tip := center + Vector2(side * (108 - 8 * i), -58 + 16 * i + sin(time * 4) * 14)
					var ridge := (root + tip) / 2 + Vector2(0, -21)
					draw_colored_polygon(PackedVector2Array([root, ridge, tip, ridge + Vector2(0, 16)]), Color("13253c"))
					draw_line(ridge, tip, accent, 1.6, true)
		Kind.SWORDMASTER:
			var radius := 72.0 if phase == 2 else 57.0
			draw_arc(center, radius, 0, TAU, 64, Color(accent, 0.48), 1.6, true)
			for i in range(phase * 3):
				var a := time + TAU * i / (phase * 3)
				draw_arc(center, radius, a, a + 0.38, 10, accent, 4, true)
	if state in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		_draw_warning()
	super._draw()


func _draw_warning() -> void:
	if move == Move.FAN:
		var origin := Vector2(runtime.facing * 24, -56)
		for angle: float in FAN_ANGLES:
			var tip := origin + _aim_dir.rotated(angle) * 505
			draw_line(origin, tip, Color("ff3356cc") if _aim_locked else Color("ff718b73"), 2, true)
		return
	var rect := get_upcoming_attack_rect()
	rect.position -= global_position
	var active := state == State.ATTACK_ACTIVE
	var t := 1.0 if active else float(_state_frame) / telegraph_frames
	var edge := Color("ff324c").lerp(Color("ffe5ac"), t * t)
	draw_rect(rect, Color("ff2841", 0.32 if active else 0.07 + t * 0.12))
	var base := rect.end.y - 3
	draw_line(Vector2(rect.position.x, base), Vector2(rect.end.x, base), Color("ff2a44"), 3)
	var half := rect.size.x * 0.5
	for side: float in [-1.0, 1.0]:
		var x := rect.get_center().x + side * half
		draw_line(Vector2(x, base), Vector2(x, rect.position.y), Color(edge, 0.6), 1.5)
		draw_line(Vector2(x, base), Vector2(x - side * half * t, base), edge, 3)
	if move == Move.DIVE:
		draw_line(Vector2(0, -45), rect.get_center(), Color(edge, 0.6), 2)
	if active and move in [Move.SWEEP, Move.MOON]:
		var a := Vector2(rect.position.x, rect.get_center().y)
		var b := Vector2(rect.end.x, rect.get_center().y)
		draw_line(a, b, Color("fe293eaa"), 18, true)
		draw_line(a, b, Color("fff4bb"), 4, true)
