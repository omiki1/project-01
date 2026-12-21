class_name EnemyController
extends CharacterBody2D

enum Archetype {
	TRAINING_DUMMY,
	STRIKER_GRUNT,
	ARMORED_GUARD,
	SHADOW_RONIN,
}

enum State {
	IDLE,
	APPROACH,
	JUMP_TELEGRAPH,
	LEAPING,
	EVADE_BACKSTEP,
	ATTACK_TELEGRAPH,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	GROUND_HITSTUN,
	LAUNCHED,
	AIR_JUGGLED,
	SLAMMED_FALL,
	GROUND_BOUNCE,
	KNOCKDOWN,
	WAKEUP_INVULN,
	DEAD,
}

const GRAVITY := 1650.0
const MAX_FALL_SPEED := 1020.0
const KNOCKDOWN_FRAMES := 24
const WAKEUP_INVULN_FRAMES := 16
const POISE_BREAK_VULN_FRAMES := 240
const POISE_RECOVER_DELAY_FRAMES := 180

const ENEMY_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 8, "fps": 9.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 12.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 6, "fps": 14.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 4, "fps": 14.0, "loop": false, "skip_frames": [1]},
	&"Death": {"file": "Death.png", "frames": 6, "fps": 10.0, "loop": false},
}

@export var archetype: Archetype = Archetype.TRAINING_DUMMY
@export var dummy_auto_return: bool = true

var state: State = State.IDLE
var runtime: CombatantRuntimeState = CombatantRuntimeState.new()
var spawn_position: Vector2 = Vector2.ZERO
var test_mode: bool = false

var _state_frame: int = 0
var _idle_since_hit_frames: int = 0
var _attack_cooldown_frames: int = 0
var _telegraph_glint_fired: bool = false
var _hit_shake_sign: float = 1.0
var _dead_cleanup_frames: int = 0
var _wall_bounce_armed: bool = false
var _wall_bounce_used: bool = false
var _otg_used: bool = false
var _jump_cooldown_frames: int = 0
var _drop_through_frames: int = 0
var _evade_cooldown_frames: int = 0
var _evade_dir: int = -1
var _spam_pressure_count: int = 0
var _spam_decay_frames: int = 0

# Archetype tuning
var move_speed: float = 0.0
var attack_range: float = 96.0
var telegraph_frames: int = 22
var active_frames: int = 4
var recovery_frames: int = 20
var attack_damage: int = 12
var attack_box_size: Vector2 = Vector2(96.0, 62.0)
var attack_box_offset: Vector2 = Vector2(62.0, -52.0)

var animator: SpriteSheetAnimator
var hitbox: Hitbox
var hurtbox: Hurtbox
var _body_shape: CollisionShape2D

var target_player: PlayerController = null
var slash_vfx: SlashVfx = null
var afterimage_pool: AfterimagePool = null
var prop_container: Node = null


func _ready() -> void:
	collision_layer = 1 << 2 # Layer 3: EnemyBody
	collision_mask = (1 << 0) | (1 << 8) # Layer 1: WorldStatic + Layer 9: OneWayPlatforms
	floor_snap_length = 8.0

	_body_shape = CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(40.0, 96.0)
	_body_shape.shape = body_rect
	_body_shape.position = Vector2(0.0, -48.0)
	add_child(_body_shape)

	animator = SpriteSheetAnimator.new()
	add_child(animator)

	hitbox = Hitbox.new()
	hitbox.collision_layer = 1 << 6 # Layer 7: EnemyHitbox
	hitbox.collision_mask = (1 << 3) | (1 << 7) # PlayerHurtbox + DodgeSensor
	add_child(hitbox)

	hurtbox = Hurtbox.new()
	hurtbox.owner_actor = self
	hurtbox.box_size = Vector2(48.0, 98.0)
	hurtbox.box_offset = Vector2(0.0, -49.0)
	hurtbox.collision_layer = 1 << 5 # Layer 6: EnemyHurtbox
	hurtbox.collision_mask = 1 << 4  # Layer 5: PlayerHitbox
	add_child(hurtbox)

	configure_archetype(archetype, global_position)
	CombatDirector.debug_flags_changed.connect(queue_redraw)


func configure_archetype(p_type: Archetype, p_spawn: Vector2) -> void:
	archetype = p_type
	spawn_position = p_spawn
	global_position = p_spawn
	velocity = Vector2.ZERO
	state = State.IDLE
	_state_frame = 0
	_idle_since_hit_frames = 0
	_attack_cooldown_frames = 25
	_telegraph_glint_fired = false
	_jump_cooldown_frames = 0
	_drop_through_frames = 0
	_evade_cooldown_frames = 0
	_spam_pressure_count = 0
	_spam_decay_frames = 0
	collision_mask = (1 << 0) | (1 << 8)
	CombatDirector.release_attack_token(get_instance_id())

	var sprite_scale := 2.0
	var tint := Color.WHITE
	match archetype:
		Archetype.TRAINING_DUMMY:
			runtime.reset(9999, 0, -1)
			move_speed = 0.0
			tint = Color(0.84, 0.90, 0.96, 1.0)
		Archetype.STRIKER_GRUNT:
			runtime.reset(120, 0, -1)
			move_speed = 255.0
			attack_range = 92.0
			telegraph_frames = 22
			active_frames = 4
			recovery_frames = 20
			attack_damage = 12
			attack_box_size = Vector2(98.0, 60.0)
			attack_box_offset = Vector2(60.0, -52.0)
			tint = Color(1.0, 0.80, 0.80, 1.0)
		Archetype.ARMORED_GUARD:
			runtime.reset(260, 80, -1)
			move_speed = 155.0
			attack_range = 114.0
			telegraph_frames = 32
			active_frames = 5
			recovery_frames = 28
			attack_damage = 22
			attack_box_size = Vector2(126.0, 82.0)
			attack_box_offset = Vector2(72.0, -56.0)
			sprite_scale = 2.25
			tint = Color(1.0, 0.88, 0.65, 1.0)
		Archetype.SHADOW_RONIN:
			runtime.reset(210, 60, -1)
			move_speed = 295.0
			attack_range = 128.0
			telegraph_frames = 20
			active_frames = 5
			recovery_frames = 18
			attack_damage = 16
			attack_box_size = Vector2(124.0, 66.0)
			attack_box_offset = Vector2(72.0, -52.0)
			sprite_scale = 2.05
			tint = Color(0.88, 0.56, 0.72, 1.0)

	if animator != null:
		# Martial Hero 1 faces right in source sheet (+1).
		animator.setup_sprite_set("res://assets/sprites/enemy_samurai", ENEMY_ANIMS, 1, sprite_scale, 22.0, tint)
		animator.set_facing(runtime.facing)
		animator.set_poise_outline(runtime.poise > 0)
	if hitbox != null:
		hitbox.deactivate()
	if hurtbox != null:
		hurtbox.set_vulnerable(true)
	reset_physics_interpolation()


func get_archetype_label() -> String:
	match archetype:
		Archetype.TRAINING_DUMMY:
			return "木桩 Dummy"
		Archetype.STRIKER_GRUNT:
			return "高速杂兵 Grunt"
		Archetype.ARMORED_GUARD:
			return "重甲兵 Guard"
		Archetype.SHADOW_RONIN:
			return "影武精英 Ronin"
	return "Enemy"


func _exit_tree() -> void:
	CombatDirector.release_attack_token(get_instance_id())


func get_state_name() -> String:
	return State.keys()[state]


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return
	step_combat_tick(delta)


func step_combat_tick(delta: float) -> void:
	if runtime.hitstop_frames > 0:
		runtime.hitstop_frames -= 1
		_hit_shake_sign = -_hit_shake_sign
		if animator != null:
			animator.tick_visual(delta, true, Vector2(_hit_shake_sign * 3.5, 0.0))
		return

	_state_frame += 1
	_idle_since_hit_frames += 1
	if _attack_cooldown_frames > 0:
		_attack_cooldown_frames -= 1
	if _jump_cooldown_frames > 0:
		_jump_cooldown_frames -= 1
	if _evade_cooldown_frames > 0:
		_evade_cooldown_frames -= 1
	if _spam_decay_frames > 0:
		_spam_decay_frames -= 1
		if _spam_decay_frames == 0:
			_spam_pressure_count = 0
	if _drop_through_frames > 0:
		_drop_through_frames -= 1
		if _drop_through_frames == 0:
			collision_mask = (1 << 0) | (1 << 8)
	if runtime.invuln_frames > 0:
		runtime.invuln_frames -= 1
	if runtime.exposed_back_frames > 0:
		runtime.exposed_back_frames -= 1

	# Dummy infinite HP auto-refill after 3s out of combat
	if archetype == Archetype.TRAINING_DUMMY and _idle_since_hit_frames >= 180:
		runtime.hp = runtime.max_hp

	# ArmoredGuard poise break timer & auto recovery
	if runtime.max_poise > 0:
		if runtime.poise_broken_frames > 0:
			runtime.poise_broken_frames -= 1
			if runtime.poise_broken_frames == 0 and state in [State.IDLE, State.APPROACH]:
				runtime.poise = runtime.max_poise
		elif runtime.poise < runtime.max_poise:
			if runtime.poise_recover_delay_frames > 0:
				runtime.poise_recover_delay_frames -= 1
			elif _state_frame % 6 == 0:
				runtime.poise = mini(runtime.max_poise, runtime.poise + 2)
		animator.set_poise_outline(runtime.poise > 0)

	hurtbox.set_vulnerable(runtime.invuln_frames <= 0 and state != State.DEAD)

	match state:
		State.IDLE:
			_tick_idle(delta)
		State.APPROACH:
			_tick_approach(delta)
		State.JUMP_TELEGRAPH:
			_tick_jump_telegraph(delta)
		State.LEAPING:
			_tick_leaping(delta)
		State.EVADE_BACKSTEP:
			_tick_evade_backstep(delta)
		State.ATTACK_TELEGRAPH:
			_tick_attack_telegraph(delta)
		State.ATTACK_ACTIVE:
			_tick_attack_active(delta)
		State.ATTACK_RECOVERY:
			_tick_attack_recovery(delta)
		State.GROUND_HITSTUN:
			_tick_ground_hitstun(delta)
		State.LAUNCHED, State.AIR_JUGGLED:
			_tick_air_juggled(delta)
		State.SLAMMED_FALL:
			_tick_slammed_fall(delta)
		State.GROUND_BOUNCE:
			_tick_ground_bounce(delta)
		State.KNOCKDOWN:
			_tick_knockdown(delta)
		State.WAKEUP_INVULN:
			_tick_wakeup(delta)
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, 1200.0 * delta)
			velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
			_dead_cleanup_frames += 1
			if animator != null and animator.sprite != null and _dead_cleanup_frames > 28:
				var fade := clampf(1.0 - float(_dead_cleanup_frames - 28) / 24.0, 0.0, 1.0)
				animator.sprite.modulate.a = fade
			if _dead_cleanup_frames >= 52:
				queue_free()
				return

	var pre_move_vx := velocity.x
	move_and_slide()
	var now_floor := is_on_floor()
	runtime.is_grounded = now_floor

	# Wall-Bounce! Heavy knockback slamming into left/right arena walls rebounds cleanly back into combat.
	if _wall_bounce_armed and not _wall_bounce_used and is_on_wall() and absf(pre_move_vx) >= 180.0 and state in [State.GROUND_HITSTUN, State.LAUNCHED, State.AIR_JUGGLED]:
		_wall_bounce_used = true
		_wall_bounce_armed = false
		var normal_x := -1.0 if pre_move_vx > 0.0 else 1.0
		velocity = Vector2(normal_x * 260.0, -390.0)
		runtime.is_grounded = false
		runtime.hitstop_frames = maxi(runtime.hitstop_frames, 5)
		_enter_state(State.AIR_JUGGLED)
		CombatDirector.wall_bounced.emit(self, global_position + Vector2(0.0, -52.0), normal_x)
		CombatDirector.camera_impulse_requested.emit(0.45, 0.04, 0.0, Vector2(-normal_x * 14.0, 0.0))

	# Knockback Prop Shatter: slamming a launched/hitstunned enemy into a dojo lantern pillar shatters it!
	if prop_container != null and absf(pre_move_vx) >= 165.0 and state in [State.GROUND_HITSTUN, State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE]:
		var my_rect := hurtbox.get_world_rect()
		for p_child: Node in prop_container.get_children():
			if p_child is BreakableProp:
				var prop := p_child as BreakableProp
				if not prop.broken and my_rect.intersects(prop.get_world_rect()):
					prop.take_hit(2, 1 if pre_move_vx > 0.0 else -1)
					break

	# Landing transitions for airborne hurt states
	if now_floor:
		if state == State.SLAMMED_FALL:
			CombatDirector.slam_impacted.emit(self, global_position)
			if not runtime.ground_bounce_used:
				runtime.ground_bounce_used = true
				velocity.y = -360.0 # ~0.9x character height crisp bounce
				velocity.x *= 0.45
				runtime.is_grounded = false
				_enter_state(State.GROUND_BOUNCE)
				CombatDirector.ground_bounced.emit(self, global_position)
			else:
				_enter_state(State.KNOCKDOWN)
		elif state in [State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE] and velocity.y >= 0.0 and _state_frame >= 4:
			_enter_state(State.KNOCKDOWN)
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, 0.8)

	# Airborne tumble tilt makes launched/juggled posture unmistakably legible
	if animator != null and animator.sprite != null:
		if state in [State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE]:
			var target_rot := -0.26 * float(runtime.facing) if velocity.y < 0.0 else 0.22 * float(runtime.facing)
			animator.sprite.rotation = lerpf(animator.sprite.rotation, target_rot, 0.25)
		elif state == State.SLAMMED_FALL:
			animator.sprite.rotation = lerpf(animator.sprite.rotation, 0.42 * float(runtime.facing), 0.35)
		else:
			animator.sprite.rotation = lerpf(animator.sprite.rotation, 0.0, 0.35)

	_resolve_enemy_hitbox()
	if animator != null:
		animator.tick_visual(delta, false)
	queue_redraw()


func _tick_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"Idle")

	if archetype == Archetype.TRAINING_DUMMY:
		if dummy_auto_return and _idle_since_hit_frames >= 180 and absf(global_position.x - spawn_position.x) > 12.0:
			global_position.x = move_toward(global_position.x, spawn_position.x, 220.0 * delta)
		return

	if target_player != null and target_player.state != PlayerController.State.DEAD:
		_enter_state(State.APPROACH)


func _tick_approach(delta: float) -> void:
	if target_player == null or target_player.state == PlayerController.State.DEAD:
		_enter_state(State.IDLE)
		return
	var dx := target_player.global_position.x - global_position.x
	var dy := target_player.global_position.y - global_position.y # negative when player is higher
	runtime.facing = 1 if dx >= 0.0 else -1
	animator.set_facing(runtime.facing)

	# Drop down through elevated one-way platform if player is below
	if is_on_floor() and global_position.y < CombatArena.FLOOR_Y - 40.0 and dy > 60.0 and _drop_through_frames <= 0:
		_drop_through_frames = 10
		collision_mask = 1 << 0
		global_position.y += 3.0
		velocity.y = 120.0
		return

	# Vertical Leap AI: StrikerGrunt & ShadowRonin leap onto elevated platforms or intercept high players!
	var can_leap_archetype := archetype in [Archetype.STRIKER_GRUNT, Archetype.SHADOW_RONIN]
	if can_leap_archetype and is_on_floor() and _jump_cooldown_frames <= 0 and dy < -76.0 and absf(dx) <= 220.0 and absf(dx) >= 20.0:
		_enter_state(State.JUMP_TELEGRAPH)
		return

	# Keep pursuing player's landing X even while player is airborne (AC-07 Ninja Gaiden crowd pressure!)
	if absf(dx) > attack_range * 0.85:
		velocity.x = float(runtime.facing) * move_speed
		animator.play(&"Run")
	else:
		var player_reachable_y := absf(dy) < 72.0
		if _attack_cooldown_frames <= 0 and player_reachable_y:
			var is_elite := archetype in [Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN]
			if CombatDirector.request_attack_token(get_instance_id(), is_elite):
				_start_enemy_attack()
				return
			# Denied token: maintain subtle peripheral circling pressure instead of freezing
			velocity.x = move_toward(velocity.x, -float(runtime.facing) * 52.0, 1100.0 * delta)
			animator.play(&"Run")
		else:
			velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
			animator.play(&"Idle")

	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)


func _tick_jump_telegraph(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"Idle")
	animator.set_squash_stretch(1.24, 0.76, runtime.facing)
	if _state_frame >= 7:
		if target_player != null:
			var dx := target_player.global_position.x - global_position.x
			runtime.facing = 1 if dx >= 0.0 else -1
			animator.set_facing(runtime.facing)
		velocity = Vector2(float(runtime.facing) * 265.0, -685.0)
		runtime.is_grounded = false
		_jump_cooldown_frames = 75
		if slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 0.65)
		_enter_state(State.LEAPING)


func _tick_leaping(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"Jump" if velocity.y < 0.0 else &"Fall")
	if is_on_floor() and _state_frame >= 6:
		if slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 0.55)
		_enter_state(State.APPROACH)


func _tick_evade_backstep(delta: float) -> void:
	velocity.x = float(_evade_dir) * 620.0
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"Run")
	animator.set_squash_stretch(1.24, 0.80, runtime.facing)
	animator.set_lean_angle(0.22 * float(_evade_dir))
	if _state_frame % 2 == 0 and afterimage_pool != null and animator != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 0.18, 0.44, 0.90), 0.28)
	if _state_frame >= 11:
		velocity.x *= 0.25
		if target_player != null:
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
			animator.set_facing(runtime.facing)
		CombatDirector.request_attack_token(get_instance_id(), true)
		_start_enemy_attack()


func _start_enemy_attack() -> void:
	runtime.next_attack_instance_id()
	_telegraph_glint_fired = false
	_enter_state(State.ATTACK_TELEGRAPH)
	animator.play(&"Attack1", true)


func _tick_attack_telegraph(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.set_normalized_frame(clampf(float(_state_frame) / float(telegraph_frames) * 0.55, 0.0, 0.55))
	animator.set_squash_stretch(0.90, 1.08, runtime.facing)

	if not _telegraph_glint_fired and _state_frame >= int(telegraph_frames * 0.45):
		_telegraph_glint_fired = true
		var glint_pos := global_position + Vector2(22.0 * float(runtime.facing), -76.0)
		animator.trigger_hit_flash(3, Color(1.0, 0.16, 0.27, 1.0))
		CombatDirector.telegraph_pinged.emit(self, glint_pos)
		if slash_vfx != null:
			slash_vfx.spawn_telegraph_glint(glint_pos)

	if _state_frame >= telegraph_frames:
		_enter_state(State.ATTACK_ACTIVE)


func _tick_attack_active(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.set_normalized_frame(0.78)
	animator.set_squash_stretch(1.12, 0.94, runtime.facing)

	if _state_frame == 1:
		var seg := HitboxSegmentData.new()
		seg.segment_index = 0
		seg.box_offset = attack_box_offset
		seg.box_size = attack_box_size
		var eff := HitEffectData.new()
		eff.damage = attack_damage
		eff.hitstun_frames = 14
		eff.hitstop_frames = 4
		eff.ground_knockback = Vector2(220.0, -90.0)
		eff.hit_flash_frames = 2
		seg.effect = eff
		hitbox.activate(self, runtime.active_attack_instance_id, seg, &"enemy_attack", "Enemy Slash", runtime.facing)
		if slash_vfx != null:
			slash_vfx.spawn_slash(hitbox.get_world_rect(), runtime.facing, &"heavy")

	if _state_frame >= active_frames:
		hitbox.deactivate()
		animator.reset_transform_scale(runtime.facing)
		_enter_state(State.ATTACK_RECOVERY)


func _tick_attack_recovery(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.set_normalized_frame(0.95)
	if _state_frame >= recovery_frames:
		_attack_cooldown_frames = 42 if archetype == Archetype.STRIKER_GRUNT else 65
		_enter_state(State.IDLE)


func _tick_ground_hitstun(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	velocity.y = 0.0 if is_on_floor() else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"TakeHit")
	runtime.hitstun_frames -= 1
	if runtime.hitstun_frames <= 0:
		_enter_state(State.IDLE)


func _tick_air_juggled(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
	var grav_scale := runtime.juggle_gravity_scale()
	velocity.y = minf(velocity.y + GRAVITY * grav_scale * delta, MAX_FALL_SPEED)
	animator.play(&"TakeHit" if velocity.y < 0.0 else &"Fall")


func _tick_slammed_fall(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * 1.9 * delta, 1200.0)
	animator.play(&"Fall")


func _tick_ground_bounce(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
	velocity.y = minf(velocity.y + GRAVITY * 1.15 * delta, MAX_FALL_SPEED)
	animator.play(&"TakeHit")


func _tick_knockdown(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	velocity.y = 0.0
	animator.play(&"Death")
	animator.set_normalized_frame(0.85)
	if _state_frame >= KNOCKDOWN_FRAMES:
		runtime.invuln_frames = WAKEUP_INVULN_FRAMES
		runtime.clear_juggle_state()
		_wall_bounce_armed = false
		_wall_bounce_used = false
		_otg_used = false
		_enter_state(State.WAKEUP_INVULN)


func _tick_wakeup(delta: float) -> void:
	velocity.x = 0.0
	velocity.y = 0.0
	animator.play(&"Idle")
	if _state_frame >= WAKEUP_INVULN_FRAMES:
		if runtime.max_poise > 0 and runtime.poise_broken_frames <= 0:
			runtime.poise = runtime.max_poise
		_enter_state(State.IDLE)


func _enter_state(next_state: State) -> void:
	state = next_state
	_state_frame = 0
	if next_state not in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		CombatDirector.release_attack_token(get_instance_id())
	if next_state != State.ATTACK_ACTIVE and hitbox != null:
		hitbox.deactivate()
	if animator != null:
		animator.reset_transform_scale(runtime.facing)


func mark_back_exposed(frames: int = 45) -> void:
	runtime.exposed_back_frames = maxi(runtime.exposed_back_frames, frames)
	queue_redraw()


func receive_hit(effect: HitEffectData, attacker_facing: int, move_id: StringName, attacker_pos: Vector2 = Vector2.ZERO) -> Dictionary:
	if state == State.KNOCKDOWN:
		if not effect.hits_otg or _otg_used:
			return {"ignored": true, "launched": false, "poise_broken": false, "armor_held": false, "attacker_hitstop": 0}
		_otg_used = true

	_idle_since_hit_frames = 0
	runtime.poise_recover_delay_frames = POISE_RECOVER_DELAY_FRAMES

	# Rapid Poise-Break Multipliers:
	# Path 1: Counter-Break (2.2x poise & 1.25x dmg when striking enemy during ATTACK_TELEGRAPH!)
	var is_counter_break := state == State.ATTACK_TELEGRAPH and _state_frame >= 4 and (effect.poise_damage >= 14 or effect.is_launcher or move_id == &"enemy_step_stomp")
	# Path 3: Back-Break (2.0x poise when attacking from behind OR after Dash-Through exposure!)
	var struck_from_behind := attacker_facing == runtime.facing
	var is_back_break := (not is_counter_break) and (runtime.exposed_back_frames > 0 or (struck_from_behind and runtime.max_poise > 0 and runtime.poise > 0))
	if is_back_break:
		runtime.exposed_back_frames = 0

	# Elite Evasive Counter AI (ShadowRonin): backstep-dodges repeated grounded spam when holding poise!
	if archetype == Archetype.SHADOW_RONIN and runtime.poise > 0 and _evade_cooldown_frames <= 0 and is_on_floor() \
		and state in [State.IDLE, State.APPROACH, State.GROUND_HITSTUN, State.ATTACK_RECOVERY] \
		and not is_counter_break and not is_back_break \
		and move_id not in [&"flash_counter", &"ground_iaido_hold_y", &"enemy_step_stomp", &"prop_shatter"]:
		_spam_pressure_count += 1
		_spam_decay_frames = 85
		if _spam_pressure_count >= 2:
			_spam_pressure_count = 0
			_evade_cooldown_frames = 140
			runtime.invuln_frames = 10
			var away_dir := attacker_facing # Away from attacker facing +1 is +1 (right); flip if near wall!
			var wall_margin := ArenaGridOverlay.ARENA_HALF_WIDTH - 150.0
			if (away_dir < 0 and global_position.x < -wall_margin) or (away_dir > 0 and global_position.x > wall_margin):
				away_dir = -away_dir
			_evade_dir = away_dir
			var from_pos := global_position
			_enter_state(State.EVADE_BACKSTEP)
			if afterimage_pool != null and animator != null:
				afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 0.18, 0.44, 0.94), 0.30)
			CombatDirector.enemy_evaded.emit(self, from_pos, from_pos + Vector2(float(_evade_dir) * 124.0, 0.0))
			return {"ignored": true, "evaded": true, "launched": false, "poise_broken": false, "armor_held": false, "attacker_hitstop": 0}

	# Anti-Air interception bonus when striking a leaping enemy out of mid-air!
	var is_anti_air := state == State.LEAPING
	var bonus_poise := 15 if is_anti_air else 0
	if is_anti_air:
		CombatDirector.anti_air_triggered.emit(self, global_position + Vector2(0.0, -56.0))

	var poise_mult := 2.2 if is_counter_break else (2.0 if is_back_break else 1.0)
	var effective_poise_dmg := int(round(float(effect.poise_damage + bonus_poise) * poise_mult))

	# Poise-broken damage amplification (1.35x) + Counter bonus (1.25x)
	var dmg_mult := 1.0
	if runtime.max_poise > 0 and runtime.poise_broken_frames > 0:
		dmg_mult *= 1.35
	if is_counter_break:
		dmg_mult *= 1.25
	var actual_damage := maxi(1, int(round(float(effect.damage) * dmg_mult)))

	runtime.hp = maxi(1 if archetype == Archetype.TRAINING_DUMMY else 0, runtime.hp - actual_damage)
	animator.trigger_hit_flash(effect.hit_flash_frames, Color(1.0, 0.38, 0.32) if is_counter_break else Color.WHITE)
	animator.impulse_squash(0.84, 1.18)

	var attacker_hitstop := effect.hitstop_frames + (3 if is_counter_break else 0)
	var launched := false
	var poise_broken_now := false

	if runtime.max_poise > 0 and runtime.poise > 0:
		runtime.poise = maxi(0, runtime.poise - effective_poise_dmg)
		if runtime.poise == 0:
			poise_broken_now = true
			runtime.poise_broken_frames = POISE_BREAK_VULN_FRAMES
			attacker_hitstop = maxi(attacker_hitstop, 9)
			animator.trigger_hit_flash(5, Color(1.0, 0.86, 0.26, 1.0))
		elif not is_counter_break:
			runtime.hitstop_frames = maxi(runtime.hitstop_frames, mini(3, effect.hitstop_frames))
			return {
				"launched": false, "poise_broken": false, "armor_held": true,
				"counter_break": false, "back_break": is_back_break, "actual_damage": actual_damage,
				"attacker_hitstop": mini(3, effect.hitstop_frames),
			}

	if runtime.hp <= 0 and archetype != Archetype.TRAINING_DUMMY:
		runtime.hitstop_frames = attacker_hitstop
		velocity = Vector2(effect.ground_knockback.x * float(attacker_facing), -160.0)
		_dead_cleanup_frames = 0
		_enter_state(State.DEAD)
		animator.play(&"Death", true)
		CombatDirector.enemy_defeated.emit(self, global_position + Vector2(0.0, -48.0))
		return {
			"launched": false, "poise_broken": poise_broken_now, "armor_held": false,
			"counter_break": is_counter_break, "back_break": is_back_break, "actual_damage": actual_damage,
			"attacker_hitstop": attacker_hitstop,
		}

	runtime.hitstop_frames = attacker_hitstop
	hitbox.deactivate()
	if effect.causes_wall_bounce:
		_wall_bounce_armed = true

	var is_airborne_target := (not is_on_floor()) or state in [State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE, State.SLAMMED_FALL]

	if effect.is_ground_slam and is_airborne_target:
		runtime.juggle_points += maxi(1, effect.juggle_cost)
		velocity = Vector2(effect.slam_velocity.x * float(attacker_facing), effect.slam_velocity.y)
		_enter_state(State.SLAMMED_FALL)
	elif effect.is_launcher or is_anti_air or (is_counter_break and runtime.poise == 0 and effect.poise_damage >= 20):
		runtime.juggle_points = maxi(1, runtime.juggle_points + maxi(1, effect.juggle_cost))
		var lift := runtime.juggle_lift_scale()
		var launch_v := effect.launch_velocity if effect.is_launcher else Vector2(70.0, -540.0)
		velocity = Vector2(launch_v.x * float(attacker_facing), launch_v.y * maxf(0.45, lift))
		runtime.is_grounded = false
		launched = true
		_enter_state(State.LAUNCHED)
	elif is_airborne_target:
		runtime.juggle_points += maxi(1, effect.juggle_cost)
		var lift_scale := runtime.juggle_lift_scale()
		var push_scale := runtime.juggle_push_scale()
		var vx := effect.air_knockback.x * push_scale * float(attacker_facing)
		if effect.pull_inward and attacker_pos != Vector2.ZERO:
			var sweet_x := attacker_pos.x + float(attacker_facing) * 62.0
			vx = clampf((sweet_x - global_position.x) * 4.5, -220.0, 220.0)
		velocity = Vector2(vx, effect.air_knockback.y * lift_scale)
		_enter_state(State.AIR_JUGGLED)
	else:
		runtime.hitstun_frames = effect.hitstun_frames + (14 if poise_broken_now else 0) + (8 if is_counter_break else 0)
		var gvx := effect.ground_knockback.x * float(attacker_facing)
		if effect.pull_inward and attacker_pos != Vector2.ZERO:
			var sweet_x := attacker_pos.x + float(attacker_facing) * 62.0
			gvx = clampf((sweet_x - global_position.x) * 4.5, -200.0, 200.0)
		velocity = Vector2(gvx, effect.ground_knockback.y)
		_enter_state(State.GROUND_HITSTUN)

	return {
		"launched": launched, "poise_broken": poise_broken_now, "armor_held": false,
		"counter_break": is_counter_break, "back_break": is_back_break, "actual_damage": actual_damage,
		"attacker_hitstop": attacker_hitstop,
	}


func _resolve_enemy_hitbox() -> void:
	if not hitbox.active or hitbox.current_effect == null or target_player == null:
		return
	if target_player.state == PlayerController.State.DEAD or not target_player.hurtbox.monitorable:
		return
	if not hitbox.get_world_rect().intersects(target_player.hurtbox.get_world_rect()):
		return
	if not CombatDirector.hit_registry.register_hit(
		get_instance_id(),
		hitbox.attack_instance_id,
		hitbox.segment_index,
		target_player.get_instance_id()
	):
		return
	target_player.receive_hit(hitbox.current_effect, runtime.facing)


func _draw_vitality(width: float, y: float) -> void:
	if archetype == Archetype.TRAINING_DUMMY:
		var center := Vector2(0, y)
		var mark := PackedVector2Array()
		for i in range(33):
			var a := TAU * i / 32.0
			mark.append(center + Vector2(10 * sin(a), 4.5 * sin(2 * a)))
		for side in [-1, 1]:
			draw_line(center + Vector2(16 * side, 0), center + Vector2(33 * side, 0), Color("ffe0a4"), 1.5)
		draw_polyline(mark, Color("10152c"), 4, true)
		draw_polyline(mark, Color("fff0c3"), 2, true)
		return

	var ratio := clampf(float(runtime.hp) / maxi(1, runtime.max_hp), 0.0, 1.0)
	var tint := Color("ec4281") if archetype == Archetype.SHADOW_RONIN else Color("f64b46")
	var left := -width * 0.5
	draw_rect(Rect2(left - 2, y - 2, width + 4, 10), Color("121226"))
	draw_rect(Rect2(left, y, width * ratio, 6), tint)
	draw_rect(Rect2(left, y, width * ratio, 2), tint.lightened(0.4))
	for side in [-1, 1]:
		var cap := Vector2((width * 0.5 + 2) * side, y + 3)
		draw_colored_polygon(PackedVector2Array([cap + Vector2.UP * 4, cap + Vector2.RIGHT * 3,
			cap + Vector2.DOWN * 4, cap + Vector2.LEFT * 3]), Color("ffdc9f"))


func _draw() -> void:
	if state == State.DEAD:
		return
	# Floating status bars (HP + segmented Poise + Poise-Broken / Back-Weakpoint / Counter-Telegraph markers)
	var bar_w := 70.0
	var top_y := -130.0 if archetype == Archetype.ARMORED_GUARD else -118.0
	_draw_vitality(bar_w, top_y)

	if runtime.max_poise > 0:
		draw_rect(Rect2(-bar_w * 0.5 - 1.0, top_y + 8.0, bar_w + 2.0, 7.0), Color(0.04, 0.05, 0.08, 0.90), true)
		if runtime.poise > 0:
			var poise_ratio := clampf(float(runtime.poise) / float(runtime.max_poise), 0.0, 1.0)
			draw_rect(Rect2(-bar_w * 0.5, top_y + 9.0, bar_w * poise_ratio, 5.0), Color(0.96, 0.74, 0.24), true)
			# Segment ticks every 25% so poise chunks read crisply
			for s in range(1, 4):
				var sx := -bar_w * 0.5 + bar_w * float(s) * 0.25
				draw_line(Vector2(sx, top_y + 9.0), Vector2(sx, top_y + 14.0), Color(0.06, 0.07, 0.10, 0.85), 1.0)
		elif runtime.poise_broken_frames > 0:
			var pulse := 0.55 + 0.45 * sin(float(CombatDirector.physics_frame) * 0.35)
			draw_rect(Rect2(-bar_w * 0.5, top_y + 9.0, bar_w, 5.0), Color(0.28, 0.94, 1.0, pulse), true)
			# Small cyan launch chevron above head signaling LAUNCHABLE window!
			var cy := top_y - 10.0 - pulse * 4.0
			draw_polyline(PackedVector2Array([Vector2(-8.0, cy + 5.0), Vector2(0.0, cy), Vector2(8.0, cy + 5.0)]), Color(0.35, 0.96, 1.0, 0.95), 2.2, true)

	# Back-Exposure Weakpoint golden diamond (Path 3 Dash-Through Back Break)
	if runtime.exposed_back_frames > 0 and state != State.DEAD:
		var bx := -28.0 * float(runtime.facing)
		var by := -56.0
		var r := 9.0 + sin(float(CombatDirector.physics_frame) * 0.4) * 2.0
		var pts := PackedVector2Array([Vector2(bx, by - r), Vector2(bx + r, by), Vector2(bx, by + r), Vector2(bx - r, by), Vector2(bx, by - r)])
		draw_polyline(pts, Color(1.0, 0.86, 0.28, 0.95), 2.2, true)

	# Crimson Counter-Break ring during telegraph danger phase (Path 1 Counter-Break)
	if state == State.ATTACK_TELEGRAPH and _state_frame >= 4:
		var ct := clampf(float(_state_frame) / float(maxi(1, telegraph_frames)), 0.0, 1.0)
		var rad := lerpf(36.0, 14.0, ct)
		draw_arc(Vector2(18.0 * float(runtime.facing), -62.0), rad, 0.0, TAU, 20, Color(1.0, 0.22, 0.28, 0.85), 2.0, true)

	if CombatDirector.show_hitboxes:
		var body_rect := Rect2(Vector2(-20.0, -96.0), Vector2(40.0, 96.0))
		draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.14), true)
		draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.85), false, 1.5)
