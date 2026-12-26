class_name PlayerController
extends CharacterBody2D

enum State {
	IDLE,
	RUN,
	JUMP_RISE,
	AIR_FALL,
	ATTACK_STARTUP,
	ATTACK_ACTIVE,
	ATTACK_RECOVERY,
	DASH,
	PERFECT_DODGE_WINDOW,
	FLASH_COUNTER,
	HURT,
	DEAD,
}

const GRAVITY := 1650.0
const MAX_FALL_SPEED := 980.0
const RUN_SPEED := 385.0
const GROUND_ACCEL := 4600.0
const AIR_ACCEL := 2800.0
const JUMP_VELOCITY := -655.0
const LAUNCH_CHASE_VELOCITY := -625.0
const DASH_SPEED := 820.0
const DASH_TOTAL_FRAMES := 12
const DASH_INVULN_FRAMES := 14
const DASH_PERFECT_WINDOW_FRAMES := 10
const MAX_DODGE_CHARGES := 2
const DODGE_RECHARGE_SEC := 1.6
const REWARD_SPEED_BOOST_SEC := 2.0
const REWARD_SPEED_MULT := 1.48
const REWARD_HEAL_AMOUNT := 25
const PERFECT_DODGE_COUNTER_WINDOW := 18
const COYOTE_MAX_FRAMES := 6
const IAIDO_CHARGE_THRESHOLD := 18
const IAIDO_COMBO_CHARGE_THRESHOLD := 12
# Per-enemy enemy-step cooldown: prevents rebound/stomp farming on the same target every frame.
const STOMP_SAME_TARGET_COOLDOWN_FRAMES := 12
const DEPTH_EVADE_BAND_SCALE := 0.6

const PLAYER_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 4, "fps": 10.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 16.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 4, "fps": 20.0, "loop": false},
	&"Attack2": {"file": "Attack2.png", "frames": 4, "fps": 20.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 7, "fps": 10.0, "loop": false},
}

const RONIN_MH3_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 10, "fps": 12.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 16.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 3, "fps": 12.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 3, "fps": 12.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 7, "fps": 22.0, "loop": false},
	&"Attack2": {"file": "Attack2.png", "frames": 6, "fps": 22.0, "loop": false},
	&"Attack3": {"file": "Attack3.png", "frames": 9, "fps": 24.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 11, "fps": 12.0, "loop": false},
}

var state: State = State.IDLE
var runtime: CombatantRuntimeState = CombatantRuntimeState.new()
var moves: Dictionary = {}
var combo_graph: ComboGraphData
var active_hero_pack: StringName = &"ronin_mh3"

var current_move: MoveData = null
var move_frame: int = 0
var _move_hit_confirmed: bool = false
var _move_launched_target: bool = false
var _custom_chain_id: StringName = &""
var _custom_step_idx: int = -1
var skill_i_cd: float = 0.0
var skill_o_cd: float = 0.0
var skill_i_max_cd: float = 1.2
var skill_o_max_cd: float = 2.0
var ultimate_gauge: float = 100.0
var whetstone_buff_timer: float = 0.0
var wind_incense_timer: float = 0.0
var iron_armor_timer: float = 0.0
var burn_ticks_taken_neutral: int = 0
var burn_ticks_taken_enemy: int = 0
var speed_boost_timer: float = 0.0
var dodge_charges: int = MAX_DODGE_CHARGES
var dodge_recharge_timer: float = 0.0
var dodge_refresh_flash_timer: float = 0.0
var ult_refresh_flash_timer: float = 0.0
var _speed_afterimage_accum: float = 0.0
var _last_skill_slot: StringName = &""
var _segment_vfx_fired: Dictionary = {}
var _startup_glint_fired: bool = false
var _sheath_glint_fired: bool = false

var _state_frame: int = 0
var _coyote_frames: int = 0
var _dash_cooldown_frames: int = 0
var _perfect_counter_frames: int = 0
var _perfect_dodge_target: Node2D = null
var _dash_dir: int = 1
var _dash_dir_z: float = 0.0
var _dash_input_x: int = 0
var depth_z: float = 0.0
var depth_vel: float = 0.0
var _grounded_25d: bool = true
var _on_wall_25d: bool = false
var _hold_heavy_frames: int = 0
var _iaido_charge_frames: int = 0
var _iaido_charge_ready_fired: bool = false
var _pending_iaido_release: bool = false
var _prev_move_dir_x: int = 0
var _hit_shake_sign: float = 1.0
var _dash_start_x: float = 0.0
var _dash_exposed_ids: Dictionary = {}
var _stomp_last_target_id: int = 0
var _stomp_last_frame: int = -9999
var _drop_through_frames: int = 0
var _corner_snapped_this_frame: bool = false
var _double_jump_spin_frames: int = 0
var _fall_peak_vy: float = 0.0
var _run_dust_frames: int = 0

# Headless/test injection overrides
var test_mode: bool = false
var controls_locked := false
var ignore_menu_press := false
var _test_move_x: float = 0.0
var _test_move_z: float = 0.0
var _live_move_x: float = 0.0
var _live_move_z: float = 0.0
var _ink_ring_scale: float = 1.0
var _test_aim_dir: Vector2i = Vector2i.ZERO
var _test_hold_heavy: bool = false
var _prev_holding_heavy: bool = false

var animator: SpriteSheetAnimator
var input_buffer: InputBuffer
var hitbox: Hitbox
var hurtbox: Hurtbox
var dodge_sensor: Area2D
var _dodge_shape: CollisionShape2D
var _body_shape: CollisionShape2D

var slash_vfx: SlashVfx = null
var afterimage_pool: AfterimagePool = null
var scarf_trail: ScarfTrail = null
var weapon_trail: WeaponBladeTrail = null
var enemy_container: Node = null
var prop_container: Node = null
var projectile_container: Node = null
var feather_step_container: Node = null
var active_platforms: Array[Dictionary] = [
	{"x": -340.0, "y": 442.0, "width": 210.0},
	{"x": 340.0, "y": 442.0, "width": 210.0},
]
var arena_half_width: float = ArenaGridOverlay.ARENA_HALF_WIDTH
var plane_bounds: DepthPlane.ArenaBounds = null


func set_depth_z(new_z: float) -> void:
	var plane_y := global_position.y - depth_z
	depth_z = DepthPlane.clamp_z(new_z)
	global_position.y = plane_y + depth_z
	z_index = DepthPlane.actor_z_index(depth_z)


func get_plane_y() -> float:
	return global_position.y - depth_z


func is_grounded_25d() -> bool:
	return _grounded_25d


func is_depth_evading() -> bool:
	return (_grounded_25d or runtime.is_grounded) \
		and state in [State.IDLE, State.RUN] \
		and absf(_live_move_z) > 0.15


func incoming_z_band(base_band: float) -> float:
	if base_band <= 58.0 and is_depth_evading():
		return base_band * DEPTH_EVADE_BAND_SCALE
	return base_band


func get_ink_ring_scale() -> float:
	return _ink_ring_scale


func _get_effective_bounds() -> DepthPlane.ArenaBounds:
	if plane_bounds != null:
		return plane_bounds
	var fb := DepthPlane.ArenaBounds.new()
	fb.half_width = arena_half_width
	fb.platforms = active_platforms
	return fb


func _step_body_25d(delta: float) -> void:
	var bounds := _get_effective_bounds()
	var res := DepthPlane.resolve_step_25d(
		global_position.x,
		get_plane_y(),
		depth_z,
		velocity.x,
		velocity.y,
		depth_vel,
		delta,
		18.0,
		bounds,
		_drop_through_frames <= 0,
		_grounded_25d and runtime.is_grounded,
		true
	)
	depth_z = float(res["depth_z"])
	global_position = Vector2(float(res["x"]), float(res["plane_y"]) + depth_z)
	velocity.x = float(res["vx"])
	velocity.y = float(res["vy"])
	_grounded_25d = bool(res["grounded"])
	_on_wall_25d = bool(res["on_wall"])
	z_index = DepthPlane.actor_z_index(depth_z)


func _ready() -> void:
	collision_layer = 1 << 1 # Layer 2: PlayerBody
	collision_mask = (1 << 0) | (1 << 8) # Layer 1: WorldStatic + Layer 9: OneWayPlatforms
	floor_snap_length = 8.0

	moves = MoveLibrary.load_or_build_moves()
	combo_graph = MoveLibrary.load_or_build_combo_graph()
	runtime.reset(100, 0, 1)

	_body_shape = CollisionShape2D.new()
	var body_rect := RectangleShape2D.new()
	body_rect.size = Vector2(36.0, 96.0)
	_body_shape.shape = body_rect
	_body_shape.position = Vector2(0.0, -48.0)
	add_child(_body_shape)

	animator = SpriteSheetAnimator.new()
	add_child(animator)
	CustomComboManager.ensure_loaded()
	apply_hero_pack(CustomComboManager.hero_pack_id, false)

	input_buffer = InputBuffer.new()
	input_buffer.default_ttl_frames = SettingsManager.input_buffer_frames
	add_child(input_buffer)

	hitbox = Hitbox.new()
	hitbox.collision_layer = 1 << 4 # Layer 5: PlayerHitbox
	hitbox.collision_mask = 1 << 5  # Layer 6: EnemyHurtbox
	add_child(hitbox)

	hurtbox = Hurtbox.new()
	hurtbox.owner_actor = self
	hurtbox.box_size = Vector2(40.0, 94.0)
	hurtbox.box_offset = Vector2(0.0, -47.0)
	hurtbox.collision_layer = 1 << 3 # Layer 4: PlayerHurtbox
	hurtbox.collision_mask = 1 << 6  # Layer 7: EnemyHitbox
	add_child(hurtbox)

	dodge_sensor = Area2D.new()
	dodge_sensor.collision_layer = 1 << 7 # Layer 8: DodgeSensor
	dodge_sensor.collision_mask = 1 << 6  # Layer 7: EnemyHitbox
	dodge_sensor.monitoring = false
	dodge_sensor.monitorable = false
	_dodge_shape = CollisionShape2D.new()
	var d_rect := RectangleShape2D.new()
	d_rect.size = Vector2(78.0, 110.0)
	_dodge_shape.shape = d_rect
	_dodge_shape.position = Vector2(0.0, -55.0)
	_dodge_shape.disabled = true
	dodge_sensor.add_child(_dodge_shape)
	add_child(dodge_sensor)
	z_index = DepthPlane.actor_z_index(depth_z)

	CombatDirector.debug_flags_changed.connect(queue_redraw)


func get_facing() -> int:
	return runtime.facing


func apply_hero_pack(pack_id: StringName, with_vfx: bool = false) -> void:
	if animator == null:
		return
	var use_ronin := pack_id == &"ronin_mh3" and ResourceLoader.exists("res://assets/sprites/player_ronin/Idle.png")
	active_hero_pack = &"ronin_mh3" if use_ronin else &"ninja_mh2"
	if use_ronin:
		animator.setup_sprite_set("res://assets/sprites/player_ronin", RONIN_MH3_ANIMS, 1, 2.45, 19.0)
	else:
		animator.setup_sprite_set("res://assets/sprites/player_ninja", PLAYER_ANIMS, -1, 2.0, 28.0)
	animator.set_facing(runtime.facing)
	if with_vfx and slash_vfx != null:
		slash_vfx.spawn_spawn_smoke(global_position)
		slash_vfx.spawn_shockwave(global_position + Vector2(0.0, -52.0), 84.0, Color(0.95, 0.82, 0.42), 0.24)


func get_state_name() -> String:
	return State.keys()[state]


func reset_to_spawn(spawn_pos: Vector2, spawn_z: float = 0.0) -> void:
	controls_locked = false
	burn_ticks_taken_neutral = 0
	burn_ticks_taken_enemy = 0
	depth_z = DepthPlane.clamp_z(spawn_z)
	depth_vel = 0.0
	_dash_dir_z = 0.0
	_dash_input_x = 0
	_test_move_z = 0.0
	global_position = Vector2(spawn_pos.x, spawn_pos.y + depth_z)
	velocity = Vector2.ZERO
	_grounded_25d = true
	_on_wall_25d = false
	z_index = DepthPlane.actor_z_index(depth_z)
	runtime.reset(100, 0, 1)
	state = State.IDLE
	current_move = null
	move_frame = 0
	_state_frame = 0
	_coyote_frames = 0
	_dash_cooldown_frames = 0
	skill_i_cd = 0.0
	skill_o_cd = 0.0
	whetstone_buff_timer = 0.0
	wind_incense_timer = 0.0
	iron_armor_timer = 0.0
	speed_boost_timer = 0.0
	dodge_charges = get_max_dodge_charges()
	dodge_recharge_timer = 0.0
	_refresh_air_actions()
	dodge_refresh_flash_timer = 0.0
	ult_refresh_flash_timer = 0.0
	_speed_afterimage_accum = 0.0
	_last_skill_slot = &""
	_drop_through_frames = 0
	_double_jump_spin_frames = 0
	_fall_peak_vy = 0.0
	_run_dust_frames = 0
	_ink_ring_scale = 1.0
	collision_mask = (1 << 0) | (1 << 8)
	_perfect_counter_frames = 0
	_perfect_dodge_target = null
	_hold_heavy_frames = 0
	_iaido_charge_frames = 0
	_iaido_charge_ready_fired = false
	_pending_iaido_release = false
	_prev_holding_heavy = false
	_move_hit_confirmed = false
	_move_launched_target = false
	_segment_vfx_fired.clear()
	_startup_glint_fired = false
	_sheath_glint_fired = false
	if weapon_trail != null:
		weapon_trail.break_chain()
	if input_buffer != null:
		input_buffer.clear()
	if hitbox != null:
		hitbox.deactivate()
	if hurtbox != null:
		hurtbox.set_vulnerable(true)
	_set_dodge_sensor_enabled(false)
	if animator != null:
		animator.set_facing(runtime.facing)
		animator.set_charge_glow(0.0)
		animator.reset_transform_scale(runtime.facing)
		animator.play(&"Idle", true)
	if scarf_trail != null:
		scarf_trail.facing = runtime.facing
		scarf_trail.accent_mode = &"normal"
		scarf_trail.reset_at(global_position + Vector2(-7.0, -76.0))
	reset_physics_interpolation()


func inject_test_input(action: StringName, dir: Vector2i = Vector2i.ZERO, move_x: float = 0.0, hold_heavy: bool = false, move_z: float = 0.0) -> void:
	_test_move_x = move_x
	_test_aim_dir = dir
	_test_hold_heavy = hold_heavy
	_test_move_z = move_z
	if action != &"":
		input_buffer.push_action(action, dir, CombatDirector.physics_frame)


func set_test_axes(move_x: float, dir: Vector2i = Vector2i.ZERO, hold_heavy: bool = false, move_z: float = 0.0) -> void:
	_test_move_x = move_x
	_test_aim_dir = dir
	_test_hold_heavy = hold_heavy
	_test_move_z = move_z


func _input(event: InputEvent) -> void:
	if test_mode or controls_locked or ignore_menu_press or get_tree().paused:
		return
	if Engine.time_scale >= 0.65:
		return
	var move_vec := Input.get_vector("move_left", "move_right", "aim_up", "aim_down", 0.18)
	var dir_snap := Vector2i(
		1 if move_vec.x > 0.25 else (-1 if move_vec.x < -0.25 else 0),
		1 if move_vec.y > 0.35 else (-1 if move_vec.y < -0.35 else 0)
	)
	for action: StringName in InputBuffer.TRACKED_ACTIONS:
		if event.is_action_pressed(action, false):
			input_buffer.push_action(action, dir_snap, CombatDirector.physics_frame)
			if state == State.PERFECT_DODGE_WINDOW and action in [&"attack_light", &"attack_heavy", &"skill_i", &"skill_o", &"jump"]:
				CombatDirector.end_perfect_dodge_slowmo()


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return
	step_combat_tick(delta, not test_mode and not controls_locked)


func step_combat_tick(delta: float, read_live_input: bool = true) -> void:
	var move_vec := Vector2(_test_move_x, float(_test_aim_dir.y))
	var move_z := _test_move_z
	var dir_snap := _test_aim_dir
	var holding_heavy := _test_hold_heavy

	if read_live_input:
		move_vec = Input.get_vector("move_left", "move_right", "aim_up", "aim_down", 0.18)
		move_z = move_vec.y
		dir_snap = Vector2i(
			1 if move_vec.x > 0.25 else (-1 if move_vec.x < -0.25 else 0),
			1 if move_vec.y > 0.35 else (-1 if move_vec.y < -0.35 else 0)
		)
		holding_heavy = Input.is_action_pressed("attack_heavy")
		# The mouse button or gamepad A/B that dismisses a menu also maps to combat.
		if not ignore_menu_press:
			input_buffer.sample_live_input(CombatDirector.physics_frame, dir_snap)
		ignore_menu_press = false
	_live_move_x = move_vec.x
	_live_move_z = move_z

	var heavy_just_released := _prev_holding_heavy and not holding_heavy and not controls_locked
	_prev_holding_heavy = holding_heavy
	if holding_heavy:
		_hold_heavy_frames += 1
	else:
		_hold_heavy_frames = 0

	# Hitstop freeze — keeps InputBuffer & Hold-K charging alive in real time so multi-hit hitstop never slows charge!
	if runtime.hitstop_frames > 0:
		var hs_threshold := get_iaido_charge_threshold(true)
		if holding_heavy and runtime.is_grounded and not (current_move != null and current_move.move_id == &"ground_iaido_hold_y"):
			_iaido_charge_frames += 1
			var hs_ratio := clampf(float(_iaido_charge_frames - 3) / float(maxi(1, hs_threshold - 3)), 0.0, 1.0)
			if animator != null:
				animator.set_charge_glow(hs_ratio)
			if _iaido_charge_frames >= hs_threshold and not _iaido_charge_ready_fired:
				_iaido_charge_ready_fired = true
				CombatDirector.charge_ready.emit(self, global_position + Vector2(0.0, -52.0))
				if slash_vfx != null:
					slash_vfx.spawn_charge_pulse(global_position + Vector2(0.0, -52.0), true)
		if heavy_just_released and (_iaido_charge_ready_fired or _iaido_charge_frames >= hs_threshold):
			_pending_iaido_release = true
		runtime.hitstop_frames -= 1
		input_buffer.tick(true)
		_hit_shake_sign = -_hit_shake_sign
		if animator != null:
			animator.tick_visual(delta, true, Vector2(_hit_shake_sign * 2.5, 0.0))
		return

	if _dash_cooldown_frames > 0:
		_dash_cooldown_frames -= 1
	if _drop_through_frames > 0:
		_drop_through_frames -= 1
		if _drop_through_frames == 0:
			collision_mask = (1 << 0) | (1 << 8)
	if runtime.invuln_frames > 0:
		runtime.invuln_frames -= 1
	if runtime.perfect_dodge_window_frames > 0:
		runtime.perfect_dodge_window_frames -= 1
	if _perfect_counter_frames > 0:
		_perfect_counter_frames -= 1

	hurtbox.set_vulnerable(runtime.invuln_frames <= 0 and state != State.DEAD)
	_set_dodge_sensor_enabled(runtime.perfect_dodge_window_frames > 0)

	# Update Hold-K/Y Charged Iaido gauge while grounded in locomotion or finishing recovery
	_update_iaido_charge(holding_heavy, heavy_just_released)
	var flow_cd := CombatDirector.get_flow_cooldown_scale()
	if skill_i_cd > 0.0:
		skill_i_cd = maxf(0.0, skill_i_cd - delta * flow_cd)
	if skill_o_cd > 0.0:
		skill_o_cd = maxf(0.0, skill_o_cd - delta * flow_cd)
	if whetstone_buff_timer > 0.0:
		whetstone_buff_timer = maxf(0.0, whetstone_buff_timer - delta)
	if wind_incense_timer > 0.0:
		wind_incense_timer = maxf(0.0, wind_incense_timer - delta)
	if iron_armor_timer > 0.0:
		iron_armor_timer = maxf(0.0, iron_armor_timer - delta)

	# Dodge charge cooldown recovery & real-time Reward Mob 2.0s speed boost
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	var max_dodges := get_max_dodge_charges()
	if dodge_charges > max_dodges:
		dodge_charges = max_dodges
	if dodge_charges < max_dodges:
		if dodge_recharge_timer <= 0.0:
			dodge_recharge_timer = DODGE_RECHARGE_SEC
		dodge_recharge_timer -= delta
		if dodge_recharge_timer <= 0.0:
			dodge_charges = mini(max_dodges, dodge_charges + 1)
			dodge_recharge_timer = DODGE_RECHARGE_SEC if dodge_charges < max_dodges else 0.0
	else:
		dodge_recharge_timer = 0.0
	if dodge_refresh_flash_timer > 0.0:
		dodge_refresh_flash_timer = maxf(0.0, dodge_refresh_flash_timer - real_dt)
	if ult_refresh_flash_timer > 0.0:
		ult_refresh_flash_timer = maxf(0.0, ult_refresh_flash_timer - real_dt)
	if speed_boost_timer > 0.0:
		speed_boost_timer = maxf(0.0, speed_boost_timer - real_dt)
		_speed_afterimage_accum += real_dt
		if _speed_afterimage_accum >= 0.065 and (velocity.length() > 140.0 or Vector2(velocity.x, depth_vel).length() > 140.0) and afterimage_pool != null and animator != null:
			_speed_afterimage_accum = 0.0
			afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 0.88, 0.36, 0.62), 0.18)
	else:
		_speed_afterimage_accum = 0.0

	# Variable jump height on early button release (live input only so tests stay deterministic)
	if read_live_input and state == State.JUMP_RISE and velocity.y < -220.0 and Input.is_action_just_released("jump"):
		velocity.y *= 0.58

	if not runtime.is_grounded:
		_fall_peak_vy = maxf(_fall_peak_vy, velocity.y)

	_state_frame += 1
	match state:
		State.IDLE, State.RUN, State.JUMP_RISE, State.AIR_FALL:
			_tick_locomotion(delta, move_vec, move_z)
		State.ATTACK_STARTUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY, State.FLASH_COUNTER:
			_tick_attack(delta, move_vec, move_z, holding_heavy)
		State.DASH:
			_tick_dash(delta)
		State.PERFECT_DODGE_WINDOW:
			_tick_perfect_dodge_window(delta, move_vec, move_z)
		State.HURT:
			_tick_hurt(delta)
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_ACCEL * delta)
			depth_vel = move_toward(depth_vel, 0.0, GROUND_ACCEL * delta)
			velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	_step_body_25d(delta)
	_apply_ledge_corner_correction()
	var now_grounded := _grounded_25d or _corner_snapped_this_frame
	_corner_snapped_this_frame = false
	if now_grounded:
		if not runtime.is_grounded:
			var impact_t := clampf((_fall_peak_vy - 180.0) / 720.0, 0.0, 1.0)
			_fall_peak_vy = 0.0
			_double_jump_spin_frames = 0
			runtime.on_landed()
			_refresh_air_actions()
			animator.impulse_squash(lerpf(1.16, 1.36, impact_t), lerpf(0.86, 0.68, impact_t))
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, lerpf(0.45, 1.25, impact_t))
			if current_move != null and (current_move.sustain_until_land or current_move.move_id == &"air_slam_y"):
				_enter_attack_recovery_after_land()
		else:
			_refresh_air_actions()
		_coyote_frames = COYOTE_MAX_FRAMES
	else:
		var max_air_cap := get_max_air_actions()
		runtime.air_dash_remaining = mini(runtime.air_dash_remaining, max_air_cap)
		runtime.air_jumps_remaining = mini(runtime.air_jumps_remaining, max_air_cap)
		runtime.is_grounded = false
		if _coyote_frames > 0:
			_coyote_frames -= 1

	_resolve_active_hitbox()
	_resolve_perfect_dodge_sensor()
	_resolve_bamboo_springs()
	_resolve_feather_steps()
	_sync_scarf_state()

	input_buffer.tick(false)
	if animator != null:
		animator.tick_visual(delta, false)
	_ink_ring_scale = move_toward(_ink_ring_scale, 0.6 if is_depth_evading() else 1.0, delta * 3.0)
	queue_redraw()


func _update_iaido_charge(holding_heavy: bool, heavy_just_released: bool) -> void:
	# Allow continuous Hold-K charging seamlessly across IDLE, RUN, and ANY grounded attack!
	# Mid-combo charging accelerates to 12 frames (0.20s) so JJ+HoldK+TapK and JJJ+HoldK feel razor-snappy.
	if not ProgressionManager.is_move_unlocked(&"ground_iaido_hold_y"):
		_iaido_charge_frames = 0
		_iaido_charge_ready_fired = false
		_pending_iaido_release = false
		animator.set_charge_glow(0.0)
		return
	var already_iaido := current_move != null and current_move.move_id == &"ground_iaido_hold_y"
	var in_attack := state in [State.ATTACK_STARTUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY]
	var can_charge := runtime.is_grounded and not already_iaido and state in [
		State.IDLE, State.RUN, State.ATTACK_STARTUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY
	]
	var threshold := get_iaido_charge_threshold(in_attack)
	var release_now := heavy_just_released or _pending_iaido_release
	if holding_heavy and can_charge:
		_pending_iaido_release = false
		_iaido_charge_frames += 1
		var ratio := clampf(float(_iaido_charge_frames - 3) / float(maxi(1, threshold - 3)), 0.0, 1.0)
		animator.set_charge_glow(ratio)
		if _iaido_charge_frames == 6 or _iaido_charge_frames == 10:
			if slash_vfx != null:
				slash_vfx.spawn_charge_pulse(global_position + Vector2(0.0, -52.0), false)
		if _iaido_charge_frames >= threshold and not _iaido_charge_ready_fired:
			_iaido_charge_ready_fired = true
			animator.trigger_hit_flash(3, Color(1.0, 0.94, 0.56))
			CombatDirector.charge_ready.emit(self, global_position + Vector2(0.0, -52.0))
			if slash_vfx != null:
				slash_vfx.spawn_charge_pulse(global_position + Vector2(0.0, -52.0), true)
	elif release_now and (_iaido_charge_frames >= threshold or _iaido_charge_ready_fired) and can_charge:
		_iaido_charge_frames = 0
		_iaido_charge_ready_fired = false
		_pending_iaido_release = false
		animator.set_charge_glow(0.0)
		_end_current_move()
		_start_move(&"ground_iaido_hold_y")
	elif not holding_heavy:
		_iaido_charge_frames = 0
		_iaido_charge_ready_fired = false
		_pending_iaido_release = false
		animator.set_charge_glow(0.0)


func _sync_scarf_state() -> void:
	if scarf_trail == null:
		return
	scarf_trail.facing = runtime.facing
	if state == State.PERFECT_DODGE_WINDOW or state == State.FLASH_COUNTER:
		scarf_trail.accent_mode = &"flash"
	elif _iaido_charge_ready_fired or _iaido_charge_frames >= get_iaido_charge_threshold(false) or (current_move != null and current_move.category == MoveData.MoveCategory.CHARGED_IAIDO):
		scarf_trail.accent_mode = &"charge"
	elif CombatDirector.combo_count >= 16:
		scarf_trail.accent_mode = &"flow_ss"
	elif CombatDirector.combo_count >= 11:
		scarf_trail.accent_mode = &"flow_s"
	else:
		scarf_trail.accent_mode = &"normal"


func _tick_locomotion(delta: float, move_vec: Vector2, move_z: float) -> void:
	var new_dir_x := 1 if move_vec.x > 0.15 else (-1 if move_vec.x < -0.15 else 0)
	if new_dir_x != 0:
		if runtime.is_grounded and _prev_move_dir_x != 0 and new_dir_x != _prev_move_dir_x and absf(velocity.x) > 180.0:
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, 0.45)
			animator.impulse_squash(1.16, 0.88)
		runtime.facing = new_dir_x
		animator.set_facing(runtime.facing)
	_prev_move_dir_x = new_dir_x

	# Priority: Dash > Ready Quick Item (I) / Full-Gauge Ultimate (O) > Jump / Enemy Step > Heavy > Light
	var loco_actions: Array[StringName] = [&"dash"]
	if _can_use_item():
		loco_actions.append(&"skill_i")
	if _can_cast_ultimate():
		loco_actions.append(&"skill_o")
	loco_actions.append_array([&"jump", &"attack_heavy", &"attack_light"])
	var buffered := input_buffer.peek_highest_priority(loco_actions)
	if buffered != null:
		if buffered.action in [&"skill_i", &"skill_o"]:
			if _try_cast_buffered_skill(false):
				return
		if buffered.action == &"dash" and _can_dash():
			input_buffer.consume_entry(buffered)
			if not runtime.is_grounded and _try_air_blink_chase():
				return
			var dash_z := move_z
			if not test_mode and absf(dash_z) <= 0.18 and buffered.direction_snapshot.y != 0:
				dash_z = float(buffered.direction_snapshot.y)
			_start_dash(buffered.direction_snapshot.x, dash_z)
			return
		if buffered.action == &"jump":
			if not runtime.is_grounded and _try_enemy_step_stomp():
				input_buffer.consume_entry(buffered)
				return
			if runtime.is_grounded and buffered.direction_snapshot.y > 0 and get_plane_y() < CombatArena.FLOOR_Y - 24.0:
				input_buffer.consume_entry(buffered)
				_start_platform_drop_through()
				return
			if _can_jump():
				input_buffer.consume_entry(buffered)
				_start_jump()
				return
			if not runtime.is_grounded and runtime.air_jumps_remaining > 0:
				input_buffer.consume_entry(buffered)
				_start_double_jump()
				return
		if buffered.action == &"attack_heavy" or buffered.action == &"attack_light":
			if _try_start_move_from_edge(&"NONE", buffered, false):
				return

	var speed_mult := REWARD_SPEED_MULT if speed_boost_timer > 0.0 else 1.0
	var bt_comp := 1.48 if (speed_boost_timer > 0.0 and CombatDirector.is_reward_bullet_time_active()) else 1.0
	var accel := (GROUND_ACCEL if runtime.is_grounded else AIR_ACCEL) * (1.45 if speed_boost_timer > 0.0 else 1.0) * bt_comp
	var plane_input := Vector2(move_vec.x, move_z)
	if plane_input.length_squared() > 1.0:
		plane_input = plane_input.normalized()
	var target_vx := plane_input.x * RUN_SPEED * speed_mult * bt_comp
	var z_speed := DepthPlane.PLAYER_DEPTH_SPEED if runtime.is_grounded else DepthPlane.PLAYER_AIR_DEPTH_SPEED
	var target_vz := plane_input.y * z_speed * speed_mult * bt_comp
	velocity.x = move_toward(velocity.x, target_vx, accel * delta)
	depth_vel = move_toward(depth_vel, target_vz, accel * 0.85 * delta)
	if not runtime.is_grounded:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		state = State.JUMP_RISE if velocity.y < 0.0 else State.AIR_FALL
		animator.play(&"Jump" if state == State.JUMP_RISE else &"Fall")
		if _double_jump_spin_frames > 0:
			_double_jump_spin_frames -= 1
			var spin_t := 1.0 - float(_double_jump_spin_frames) / 14.0
			animator.set_spin_angle(spin_t * TAU * float(runtime.facing))
			if _double_jump_spin_frames == 0:
				animator.reset_transform_scale(runtime.facing)
		else:
			animator.set_lean_angle(clampf(velocity.x / 1800.0, -0.16, 0.16))
	else:
		velocity.y = 0.0
		_double_jump_spin_frames = 0
		if absf(move_vec.x) > 0.15 or absf(move_z) > 0.15:
			state = State.RUN
			animator.play(&"Run")
			animator.set_lean_angle(0.11 * float(runtime.facing))
			_run_dust_frames += 1
			if _run_dust_frames >= 11 and slash_vfx != null:
				_run_dust_frames = 0
				slash_vfx.spawn_dust_ring(global_position, 0.30)
		else:
			state = State.IDLE
			_run_dust_frames = 0
			animator.play(&"Idle")
			animator.set_lean_angle(0.0)
	animator.set_squash_stretch(1.0, 1.0, runtime.facing)


func _tick_attack(delta: float, move_vec: Vector2, move_z: float, holding_heavy: bool) -> void:
	if current_move == null:
		_return_to_locomotion()
		return

	# Priority 1: Universal Attack-to-Dodge Cancel for normal attacks; protect 100% Resolve Ultimates until hit/window!
	var is_active_skill := current_move.category == MoveData.MoveCategory.ACTIVE_SKILL
	var can_dash_cancel := _can_dash() and current_move.category != MoveData.MoveCategory.FLASH_COUNTER and (
		(_move_hit_confirmed or (current_move.dash_cancel_start >= 0 and move_frame >= current_move.dash_cancel_start))
		if is_active_skill else move_frame >= 1
	)
	if can_dash_cancel and input_buffer.has_action(&"dash"):
		var dash_entry := input_buffer.consume_action(&"dash")
		_end_current_move()
		if not runtime.is_grounded and _try_air_blink_chase():
			return
		var dash_z := move_z
		if not test_mode and absf(dash_z) <= 0.18 and dash_entry.direction_snapshot.y != 0:
			dash_z = float(dash_entry.direction_snapshot.y)
		_start_dash(dash_entry.direction_snapshot.x, dash_z)
		return

	# Priority 1.2: Active Skill Cancel (any normal attack OR cross-slot I <-> O skill synergy!)
	if move_frame >= 4 and (_move_hit_confirmed or move_frame >= current_move.startup_frames):
		if _try_cast_buffered_skill(true):
			return

	# Priority 1.5: Mid-air Enemy Step Stomp cancel (Ninja Gaiden Wind Path / DMC Enemy Step)
	if not runtime.is_grounded and move_frame >= 4 and input_buffer.has_action(&"jump"):
		if _try_enemy_step_stomp():
			input_buffer.consume_action(&"jump")
			_end_current_move()
			return

	# Priority 2: Launcher Jump-Cancel on hit (press Space/A OR hold K/Y auto-chase)
	var can_jump_cancel := current_move.jump_cancel_on_hit and _move_hit_confirmed and not current_move.auto_rise_with_launch
	if can_jump_cancel:
		if input_buffer.has_action(&"jump"):
			input_buffer.consume_action(&"jump")
			_end_current_move()
			_start_launch_chase()
			return
		if CombatDirector.auto_chase_enabled and current_move.auto_chase_on_hold and holding_heavy and _hold_heavy_frames >= 10:
			_end_current_move()
			_start_launch_chase()
			return

	# Priority 3: Chain Cancel Window (auto-opens smooth cancel when inside a Player Custom Combo sequence!)
	var has_custom_next := CustomComboManager.has_next_custom_step(_custom_chain_id, _custom_step_idx)
	var cw_start := current_move.cancel_window_start
	var cw_end := current_move.cancel_window_end
	if has_custom_next and (cw_start >= 90 or cw_end >= 90):
		cw_start = current_move.startup_frames + maxi(2, current_move.active_frames - 2)
		cw_end = current_move.total_frames() - 1
	var in_cancel_window := move_frame >= cw_start and move_frame <= cw_end
	var chain_allowed := current_move.allow_whiff_chain or _move_hit_confirmed or has_custom_next
	if in_cancel_window and chain_allowed:
		var atk_entry := input_buffer.peek_highest_priority([&"attack_heavy", &"attack_light"])
		if atk_entry != null and _try_start_move_from_edge(current_move.move_id, atk_entry, false):
			return

	# Priority 3.5: Crisp grounded late-recovery Jump Cancel (final 3f of normal recovery trims movement tail lag)
	var late_rec_start := current_move.total_frames() - 3
	if runtime.is_grounded and move_frame >= late_rec_start and current_move.category not in [MoveData.MoveCategory.FLASH_COUNTER, MoveData.MoveCategory.ACTIVE_SKILL]:
		if input_buffer.has_action(&"jump") and _can_jump():
			input_buffer.consume_action(&"jump")
			_end_current_move()
			_start_jump()
			return

	# Apply smart micro-homing lunge impulse on active burst frame
	if move_frame == current_move.startup_frames:
		var lunge_x := current_move.self_impulse.x
		var magnet_y := current_move.self_impulse.y
		var nearest := _find_nearest_enemy_in_front(current_move.homing_range)
		if nearest != null:
			var dx := absf(nearest.global_position.x - global_position.x)
			if runtime.is_grounded:
				if dx > 66.0:
					lunge_x = maxf(lunge_x, minf(dx * 3.2, 420.0))
				elif current_move.category in [MoveData.MoveCategory.GROUND_LIGHT, MoveData.MoveCategory.GROUND_HEAVY, MoveData.MoveCategory.LAUNCHER] and dx < 58.0:
					# Prevent normal ground swings from clipping straight through enemy center!
					lunge_x = minf(lunge_x, 45.0)
			elif not runtime.is_grounded and current_move.category != MoveData.MoveCategory.AIR_SLAM:
				# Gentle vertical magnet locks player eye-level with juggled enemy!
				var dy := nearest.get_plane_y() - get_plane_y()
				magnet_y = clampf(magnet_y + dy * 2.2, -260.0, 90.0)
				if dx > 62.0:
					lunge_x = maxf(lunge_x, minf(dx * 2.8, 280.0))
		velocity.x = lunge_x * float(runtime.facing)
		if absf(magnet_y) > 0.01:
			velocity.y = magnet_y
			if magnet_y < 0.0:
				runtime.is_grounded = false
				_grounded_25d = false

	# Friction & gravity during attack (AIR_SLAM hangs overhead during anticipation before plunging)
	depth_vel = move_toward(depth_vel, 0.0, 2200.0 * delta)
	if runtime.is_grounded and not current_move.auto_rise_with_launch:
		velocity.x = move_toward(velocity.x, 0.0, 1350.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, move_vec.x * 190.0, 620.0 * delta)
		var g_scale := current_move.self_gravity_scale
		if (current_move.category == MoveData.MoveCategory.AIR_SLAM or current_move.move_id == &"skill_meteor_drop") and move_frame < current_move.startup_frames:
			g_scale = 0.18 if current_move.move_id != &"skill_meteor_drop" else 0.55
			if current_move.move_id != &"skill_meteor_drop":
				velocity.y = clampf(velocity.y, -130.0, 35.0)
		velocity.y = minf(velocity.y + GRAVITY * g_scale * delta, MAX_FALL_SPEED)

	if current_move.invuln_during_active and move_frame >= current_move.startup_frames and move_frame < current_move.startup_frames + current_move.active_frames:
		runtime.invuln_frames = maxi(runtime.invuln_frames, 2)

	# Silky procedural choreography overlay per MotionStyle
	_apply_attack_choreography(current_move, move_frame)

	# Update Hitbox segments (supports multi-hit 2-hit & 3-hit combos!)
	var active_seg := _find_active_segment(current_move, move_frame)
	if active_seg != null:
		hitbox.activate(self, runtime.active_attack_instance_id, active_seg, current_move.move_id, current_move.display_name, runtime.facing)
		if not _segment_vfx_fired.has(active_seg.segment_index):
			_segment_vfx_fired[active_seg.segment_index] = true
			CombatDirector.swing_started.emit(self, current_move.vfx_arc_tag)
			if slash_vfx != null:
				slash_vfx.spawn_slash(hitbox.get_world_rect(), runtime.facing, current_move.vfx_arc_tag)
			if afterimage_pool != null and (
				current_move.category in [
					MoveData.MoveCategory.LAUNCHER,
					MoveData.MoveCategory.AIR_SLAM,
					MoveData.MoveCategory.FLASH_COUNTER,
					MoveData.MoveCategory.CHARGED_IAIDO,
					MoveData.MoveCategory.AIR_HEAVY,
					MoveData.MoveCategory.DASH_ATTACK,
				]
				or current_move.move_id in [&"ground_x4", &"ground_x5", &"ground_x4_y", &"ground_flurry_xxxy", &"ground_flurry_y2", &"ground_breaker_xxy", &"ground_heavy_y3", &"air_x4"]
			):
				var ghost_tint := Color(1.0, 0.72, 0.28, 0.74)
				if current_move.category == MoveData.MoveCategory.FLASH_COUNTER:
					ghost_tint = Color(0.45, 0.96, 1.0, 0.92)
				elif current_move.category == MoveData.MoveCategory.CHARGED_IAIDO:
					ghost_tint = Color(1.0, 0.90, 0.36, 0.92)
				elif current_move.vfx_arc_tag == &"phantom":
					ghost_tint = Color(0.76, 0.38, 1.0, 0.86)
				elif current_move.vfx_arc_tag in [&"flurry", &"crimson_exec"]:
					ghost_tint = Color(1.0, 0.30, 0.28, 0.84)
				elif current_move.move_id in [&"ground_x4", &"dash_pierce_x", &"dash_pierce_x2", &"dash_cyclone_y", &"air_whirlwind_xy"]:
					ghost_tint = Color(0.28, 0.92, 1.0, 0.76)
				afterimage_pool.spawn_ghost(animator.sprite, ghost_tint, 0.24)
	else:
		hitbox.deactivate()

	move_frame += 1
	var done := move_frame >= current_move.total_frames()
	if current_move.sustain_until_land and not runtime.is_grounded and move_frame >= current_move.startup_frames:
		move_frame = mini(move_frame, current_move.startup_frames + current_move.active_frames - 1)
		done = false

	if done:
		_end_current_move()
		_return_to_locomotion()


func _apply_attack_choreography(m: MoveData, f: int) -> void:
	var in_startup := f < m.startup_frames
	var in_active := f >= m.startup_frames and f < m.startup_frames + m.active_frames

	if in_startup:
		state = State.FLASH_COUNTER if m.category == MoveData.MoveCategory.FLASH_COUNTER else State.ATTACK_STARTUP
		# Dynamic non-linear ACT wind-up (adapts cleanly to both 4f MH2 and 6f/7f/9f MH3 sheets)
		var st_t := clampf(float(f) / float(maxi(1, m.startup_frames)), 0.0, 1.0)
		animator.set_normalized_frame(lerpf(0.0, 0.26, st_t))
		if not _startup_glint_fired and f >= 1 and slash_vfx != null and m.category in [
			MoveData.MoveCategory.LAUNCHER,
			MoveData.MoveCategory.GROUND_HEAVY,
			MoveData.MoveCategory.AIR_SLAM,
			MoveData.MoveCategory.CHARGED_IAIDO,
			MoveData.MoveCategory.FLASH_COUNTER,
		]:
			_startup_glint_fired = true
			var glint_off := Vector2(-12.0 * float(runtime.facing), -78.0 if m.category == MoveData.MoveCategory.AIR_SLAM else -56.0)
			var g_col := Color(0.32, 0.96, 1.0) if m.category == MoveData.MoveCategory.FLASH_COUNTER else Color(1.0, 0.72, 0.22)
			slash_vfx.spawn_glint_star(global_position + glint_off, Color(1.0, 1.0, 0.92), g_col, 48.0, 0.16)
		match m.motion_style:
			MoveData.MotionStyle.SLASH_UPWARD:
				animator.set_squash_stretch(1.24, 0.74, runtime.facing)
				animator.set_lean_angle(-0.20 * float(runtime.facing))
			MoveData.MotionStyle.CORKSCREW_PLUNGE:
				animator.set_squash_stretch(0.86, 1.22, runtime.facing)
				animator.set_lean_angle(-0.36 * float(runtime.facing))
			MoveData.MotionStyle.LOW_SLIDE:
				animator.set_squash_stretch(1.28, 0.70, runtime.facing)
				animator.set_lean_angle(0.26 * float(runtime.facing))
			MoveData.MotionStyle.IAIDO_DASH:
				animator.set_squash_stretch(1.22, 0.76, runtime.facing)
				animator.set_lean_angle(-0.18 * float(runtime.facing))
			_:
				animator.set_squash_stretch(0.90, 1.10, runtime.facing)
				animator.set_lean_angle(-0.16 * float(runtime.facing))
	elif in_active:
		state = State.FLASH_COUNTER if m.category == MoveData.MoveCategory.FLASH_COUNTER else State.ATTACK_ACTIVE
		var active_f := f - m.startup_frames
		var active_t := clampf(float(active_f) / float(maxi(1, m.active_frames)), 0.0, 1.0)
		# Explosive non-linear snap across full blade sweep (scales to 4f MH2 & 6f/7f/9f MH3!)
		if m.hitbox_segments.size() > 1:
			var seg_t := fmod(active_t * float(m.hitbox_segments.size()), 1.0)
			animator.set_normalized_frame(lerpf(0.32, 0.78, seg_t))
		else:
			animator.set_normalized_frame(lerpf(0.32, 0.78, active_t))
		if active_f == 0 and runtime.is_grounded and slash_vfx != null and m.move_id in [
			&"ground_launcher_xy", &"ground_upper_up_y", &"ground_iaido_hold_y",
			&"ground_low_sweep", &"dash_pierce_x", &"ground_flurry_xxxy",
		]:
			slash_vfx.spawn_dust_ring(global_position, 0.85)
		match m.motion_style:
			MoveData.MotionStyle.SPIN_360:
				animator.set_squash_stretch(1.08, 0.94, runtime.facing)
				animator.set_spin_angle(active_t * TAU * float(runtime.facing))
				if f % 2 == 0 and afterimage_pool != null:
					afterimage_pool.spawn_ghost(animator.sprite, Color(0.18, 0.96, 1.0, 0.88), 0.22)
			MoveData.MotionStyle.CORKSCREW_PLUNGE:
				animator.set_squash_stretch(0.84, 1.26, runtime.facing)
				animator.set_spin_angle(lerpf(0.35, TAU * 1.15, active_t) * float(runtime.facing))
				if afterimage_pool != null:
					afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 0.44, 0.12, 0.88), 0.24)
			MoveData.MotionStyle.SLASH_UPWARD:
				animator.set_squash_stretch(0.82, 1.26, runtime.facing)
				animator.set_lean_angle(0.20 * float(runtime.facing))
			MoveData.MotionStyle.IAIDO_DASH:
				animator.set_squash_stretch(1.30, 0.80, runtime.facing)
				animator.set_lean_angle(0.30 * float(runtime.facing))
				if afterimage_pool != null:
					var g_col := Color(0.18, 0.96, 1.0, 0.90) if m.category == MoveData.MoveCategory.FLASH_COUNTER else (
						Color(1.0, 0.20, 0.34, 0.86) if m.move_id == &"ground_flurry_xxxy" else Color(1.0, 0.84, 0.18, 0.90)
					)
					afterimage_pool.spawn_ghost(animator.sprite, g_col, 0.24)
			MoveData.MotionStyle.LOW_SLIDE:
				animator.set_squash_stretch(1.28, 0.72, runtime.facing)
				animator.set_lean_angle(0.34 * float(runtime.facing))
			_:
				animator.set_squash_stretch(1.18, 0.90, runtime.facing)
				animator.set_lean_angle(0.24 * float(runtime.facing))
	else:
		state = State.ATTACK_RECOVERY
		var rec_f := f - (m.startup_frames + m.active_frames)
		var rec_t := clampf(float(rec_f) / float(maxi(1, m.recovery_frames)), 0.0, 1.0)
		animator.set_normalized_frame(lerpf(0.80, 0.99, rec_t))
		animator.reset_transform_scale(runtime.facing)
		if not _sheath_glint_fired and rec_f == 3 and slash_vfx != null and m.move_id in [
			&"ground_x4", &"ground_x5", &"ground_x4_y", &"ground_flurry_xxxy", &"ground_flurry_y2",
			&"ground_iaido_hold_y", &"iaido_aftershock", &"flash_counter", &"ground_breaker_xxy", &"ground_heavy_y3",
		]:
			_sheath_glint_fired = true
			var scabbard_pos := global_position + Vector2(-10.0 * float(runtime.facing), -48.0)
			var s_col := Color(0.36, 0.96, 1.0) if m.move_id == &"flash_counter" else Color(1.0, 0.86, 0.34)
			slash_vfx.spawn_glint_star(scabbard_pos, Color(1.0, 1.0, 0.96), s_col, 42.0, 0.20)

	_emit_blade_trail_sample(m, f)


func _emit_blade_trail_sample(m: MoveData, f: int) -> void:
	if weapon_trail == null:
		return
	var start_f := maxi(0, m.startup_frames - 2)
	var end_f := m.startup_frames + m.active_frames + 2
	if f < start_f or f > end_f:
		return

	var span := float(maxi(1, end_f - start_f))
	var u := clampf(float(f - start_f) / span, 0.0, 1.0)
	var f_sign := float(runtime.facing)
	var origin := global_position + Vector2(0.0, -54.0)
	var tip_local := Vector2.ZERO
	var width := 10.5

	match m.motion_style:
		MoveData.MotionStyle.SLASH_FORWARD:
			var ang := lerpf(-1.18, 0.92, u)
			tip_local = Vector2(cos(ang) * 82.0 * f_sign, sin(ang) * 58.0)
			width = 12.5 if m.category == MoveData.MoveCategory.GROUND_HEAVY else 9.5
		MoveData.MotionStyle.SLASH_UPWARD:
			var ang := lerpf(1.22, -1.48, u)
			tip_local = Vector2(cos(ang) * 86.0 * f_sign, sin(ang) * 76.0 - 8.0)
			width = 13.0 if m.category == MoveData.MoveCategory.LAUNCHER else 10.0
		MoveData.MotionStyle.THRUST:
			tip_local = Vector2(lerpf(18.0, 118.0, sin(u * PI * 0.85)) * f_sign, sin(u * PI * 3.0) * 6.0)
			width = 8.5
		MoveData.MotionStyle.SPIN_360:
			var ang := u * TAU * 1.15 * f_sign - PI * 0.5
			tip_local = Vector2(cos(ang) * 76.0, sin(ang) * 56.0)
			width = 11.5
		MoveData.MotionStyle.CORKSCREW_PLUNGE:
			tip_local = Vector2(sin(u * TAU * 1.8) * 54.0 * f_sign, lerpf(-58.0, 32.0, u))
			width = 13.5
		MoveData.MotionStyle.IAIDO_DASH:
			tip_local = Vector2(lerpf(-28.0, 138.0, pow(u, 0.65)) * f_sign, sin(u * PI) * -8.0)
			width = 14.5
		MoveData.MotionStyle.LOW_SLIDE:
			tip_local = Vector2(lerpf(-12.0, 112.0, u) * f_sign, 36.0 - sin(u * PI) * 10.0)
			width = 11.5

	var core := Color(0.95, 0.99, 1.0, 0.95)
	var mid := Color(0.24, 0.88, 1.0, 0.64)
	var glow := Color(0.12, 0.58, 1.0, 0.28)
	match m.vfx_arc_tag:
		&"launcher", &"heavy", &"slam", &"otg_sweep":
			core = Color(1.0, 0.96, 0.80, 0.96)
			mid = Color(1.0, 0.52, 0.16, 0.66)
			glow = Color(1.0, 0.22, 0.10, 0.30)
		&"iaido_beam":
			core = Color(1.0, 1.0, 0.90, 0.98)
			mid = Color(1.0, 0.72, 0.18, 0.72)
			glow = Color(1.0, 0.34, 0.10, 0.32)
		&"flurry":
			core = Color(1.0, 0.95, 0.84, 0.96)
			mid = Color(1.0, 0.38, 0.24, 0.68)
			glow = Color(0.96, 0.16, 0.32, 0.30)
		&"phantom":
			core = Color(0.98, 0.92, 1.0, 0.98)
			mid = Color(0.68, 0.28, 1.0, 0.74)
			glow = Color(0.42, 0.12, 0.92, 0.34)
		&"crimson_exec":
			core = Color(1.0, 0.95, 0.88, 0.98)
			mid = Color(1.0, 0.22, 0.28, 0.76)
			glow = Color(0.90, 0.10, 0.18, 0.36)
		&"flash_counter":
			core = Color(1.0, 1.0, 1.0, 0.98)
			mid = Color(0.24, 0.96, 1.0, 0.72)
			glow = Color(0.12, 0.66, 1.0, 0.32)

	var trail_life := 0.24 if m.category in [
		MoveData.MoveCategory.LAUNCHER,
		MoveData.MoveCategory.GROUND_HEAVY,
		MoveData.MoveCategory.AIR_SLAM,
		MoveData.MoveCategory.CHARGED_IAIDO,
		MoveData.MoveCategory.FLASH_COUNTER,
		MoveData.MoveCategory.ACTIVE_SKILL,
	] else 0.19
	var flow_scale := 1.18 if CombatDirector.combo_count >= 11 else 1.0
	weapon_trail.push_tip(origin + tip_local, width * flow_scale, core, mid, glow, trail_life)


func _tick_dash(delta: float) -> void:
	if _state_frame >= 2 and _try_cast_buffered_skill(true):
		return
	if runtime.is_grounded and _state_frame >= 2:
		var atk := input_buffer.peek_highest_priority([&"attack_heavy", &"attack_light"])
		if atk != null and _try_start_move_from_edge(&"NONE", atk, true):
			return

	var dash_mult := (1.22 if speed_boost_timer > 0.0 else 1.0) * (1.35 if (speed_boost_timer > 0.0 and CombatDirector.is_reward_bullet_time_active()) else 1.0)
	if absf(_dash_dir_z) > 0.25 and _dash_input_x == 0:
		velocity.x = float(_dash_dir) * DASH_SPEED * 0.22 * dash_mult
		depth_vel = signf(_dash_dir_z) * DepthPlane.PLAYER_DASH_DEPTH_SPEED * dash_mult
	elif absf(_dash_dir_z) > 0.25 and _dash_input_x != 0:
		velocity.x = float(_dash_dir) * DASH_SPEED * 0.85 * dash_mult
		depth_vel = signf(_dash_dir_z) * DepthPlane.PLAYER_DASH_DEPTH_SPEED * 0.72 * dash_mult
	else:
		velocity.x = float(_dash_dir) * DASH_SPEED * dash_mult
		depth_vel = 0.0
	velocity.y = 0.0
	animator.set_squash_stretch(1.26, 0.80, runtime.facing)
	animator.set_lean_angle(0.24 * float(runtime.facing))

	if _state_frame % 2 == 0 and afterimage_pool != null and animator != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.24, 0.95, 1.0, 0.72), 0.20)

	# Dash-Through Shoji Screen auto-shatter (zero slowdown, crisp paper burst!)
	if prop_container != null:
		var dash_rect := Rect2(global_position + Vector2(-24.0, -96.0), Vector2(48.0, 96.0))
		for p_child: Node in prop_container.get_children():
			if p_child is BreakableProp:
				var prop := p_child as BreakableProp
				if not prop.broken and prop.prop_kind == BreakableProp.PropKind.SHOJI_SCREEN and DepthPlane.rects_hit_25d(dash_rect, depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND):
					prop.take_hit(1, _dash_dir)

	# Path 3 Rapid Poise-Break: dashing THROUGH an enemy exposes their back for 45f (2.0x poise damage!)
	if enemy_container != null:
		var my_plane_y := get_plane_y()
		for child: Node in enemy_container.get_children():
			if not (child is EnemyController):
				continue
			var enemy := child as EnemyController
			if enemy.state == EnemyController.State.DEAD or _dash_exposed_ids.has(enemy.get_instance_id()):
				continue
			var crossed := (_dash_dir > 0 and _dash_start_x < enemy.global_position.x and global_position.x >= enemy.global_position.x + 12.0) \
				or (_dash_dir < 0 and _dash_start_x > enemy.global_position.x and global_position.x <= enemy.global_position.x - 12.0)
			if crossed and DepthPlane.within_depth(depth_z, enemy.depth_z, DepthPlane.Z_HIT_BAND + 12.0) and absf(my_plane_y - enemy.get_plane_y()) <= 110.0:
				_dash_exposed_ids[enemy.get_instance_id()] = true
				enemy.mark_back_exposed(75 if ProgressionManager.has_keystone(&"node_shadow_4") else 45)

	if _state_frame >= DASH_TOTAL_FRAMES:
		velocity.x *= 0.35
		depth_vel *= 0.35
		animator.reset_transform_scale(runtime.facing)
		_return_to_locomotion()


func _tick_perfect_dodge_window(delta: float, move_vec: Vector2, move_z: float) -> void:
	velocity.x = move_toward(velocity.x, move_vec.x * 240.0, 1800.0 * delta)
	depth_vel = move_toward(depth_vel, move_z * 140.0, 1800.0 * delta)
	if not runtime.is_grounded:
		velocity.y = minf(velocity.y + GRAVITY * 0.35 * delta, MAX_FALL_SPEED)

	if _try_cast_buffered_skill(true):
		_perfect_counter_frames = 0
		_perfect_dodge_target = null
		CombatDirector.end_perfect_dodge_slowmo()
		return

	var counter_entry := input_buffer.peek_highest_priority([&"attack_heavy", &"attack_light"])
	if counter_entry != null:
		input_buffer.consume_entry(counter_entry)
		_perfect_counter_frames = 0
		if _perfect_dodge_target != null and is_instance_valid(_perfect_dodge_target) \
			and not (_perfect_dodge_target is EnemyController and (_perfect_dodge_target as EnemyController).state == EnemyController.State.DEAD):
			var dx := _perfect_dodge_target.global_position.x - global_position.x
			if absf(dx) > 6.0:
				runtime.facing = 1 if dx >= 0.0 else -1
				animator.set_facing(runtime.facing)
			# Auto-snap into sweet-spot slash distance (X & Z) so Perfect Dodge Counter NEVER whiffs at mid-range!
			var target_z := DepthPlane.get_depth_z(_perfect_dodge_target)
			var dist_x := absf(dx)
			if (dist_x > 78.0 and dist_x <= 340.0) or absf(target_z - depth_z) > 12.0:
				var from_pos := global_position
				if dist_x > 78.0 and dist_x <= 340.0:
					var approach_side := -1.0 if dx >= 0.0 else 1.0
					var snap_x := clampf(_perfect_dodge_target.global_position.x + approach_side * 66.0, -arena_half_width + 36.0, arena_half_width - 36.0)
					global_position.x = snap_x
				set_depth_z(target_z)
				var target_plane_y := DepthPlane.get_plane_y(_perfect_dodge_target)
				if absf(target_plane_y - get_plane_y()) <= 130.0 and not runtime.is_grounded:
					global_position.y = minf(target_plane_y, CombatArena.FLOOR_Y - 10.0) + depth_z
				reset_physics_interpolation()
				if slash_vfx != null:
					slash_vfx.spawn_blink_streak(from_pos, global_position, Color(0.32, 0.96, 1.0, 0.96))
		_perfect_dodge_target = null
		CombatDirector.end_perfect_dodge_slowmo()
		_start_move(&"flash_counter")
		return

	if input_buffer.has_action(&"jump"):
		if _can_jump():
			input_buffer.consume_action(&"jump")
			_perfect_counter_frames = 0
			_perfect_dodge_target = null
			CombatDirector.end_perfect_dodge_slowmo()
			_start_jump()
			return
		if not runtime.is_grounded and runtime.air_jumps_remaining > 0:
			input_buffer.consume_action(&"jump")
			_perfect_counter_frames = 0
			_perfect_dodge_target = null
			CombatDirector.end_perfect_dodge_slowmo()
			_start_double_jump()
			return

	if _perfect_counter_frames <= 0:
		_perfect_dodge_target = null
		_return_to_locomotion()


func _tick_hurt(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1100.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 1400.0 * delta)
	if not runtime.is_grounded:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	runtime.hitstun_frames -= 1
	if runtime.hitstun_frames <= 0:
		_return_to_locomotion()


func _try_start_move_from_edge(from_move_id: StringName, entry: InputBuffer.Entry, in_dash: bool) -> bool:
	if not runtime.is_grounded and from_move_id == &"NONE" and runtime.air_combo_used:
		if entry.action != &"attack_heavy":
			return false

	var custom_hit := CustomComboManager.resolve_next_step(
		_custom_chain_id,
		_custom_step_idx,
		from_move_id,
		entry.action,
		runtime.is_grounded,
		entry.direction_snapshot,
		in_dash
	)
	var next_id: StringName = &""
	if not custom_hit.is_empty():
		next_id = custom_hit["move_id"]
		_custom_chain_id = custom_hit["chain_id"]
		_custom_step_idx = int(custom_hit["step_idx"])
	else:
		_custom_chain_id = &""
		_custom_step_idx = -1
		next_id = combo_graph.find_next_move(
			from_move_id,
			entry.action,
			runtime.is_grounded,
			entry.direction_snapshot,
			runtime.facing,
			_move_hit_confirmed,
			in_dash
		)
	if next_id == &"" or not moves.has(next_id):
		return false

	input_buffer.consume_entry(entry)
	var turn_dir := entry.direction_snapshot.x
	if turn_dir == 0 and absf(_live_move_x) > 0.25:
		turn_dir = 1 if _live_move_x > 0.0 else -1
	if turn_dir != 0:
		runtime.facing = turn_dir
		animator.set_facing(runtime.facing)
	_start_move(next_id)
	return true


func _start_move(move_id: StringName) -> void:
	var m: MoveData = moves[move_id]
	current_move = m
	move_frame = 0
	_state_frame = 0
	_move_hit_confirmed = false
	_move_launched_target = false
	_segment_vfx_fired.clear()
	_startup_glint_fired = false
	_sheath_glint_fired = false
	if weapon_trail != null:
		weapon_trail.break_chain()
	var inst_id := runtime.next_attack_instance_id()
	CombatDirector.hit_registry.prune_attacker_old_instances(get_instance_id(), inst_id)
	hitbox.deactivate()

	if m.required_air_state == MoveData.AirState.AIR_ONLY and m.category == MoveData.MoveCategory.AIR_SLAM:
		runtime.air_combo_used = true
	if m.move_id == &"air_x4":
		runtime.air_combo_used = true

	state = State.FLASH_COUNTER if m.category == MoveData.MoveCategory.FLASH_COUNTER else State.ATTACK_STARTUP
	var play_anim := m.animation_name
	if not animator.has_animation(play_anim):
		play_anim = &"Attack2" if animator.has_animation(&"Attack2") else &"Attack1"
	animator.play(play_anim, true)
	if m.category in [MoveData.MoveCategory.FLASH_COUNTER, MoveData.MoveCategory.CHARGED_IAIDO] and afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 1.0, 1.0, 0.90), 0.28)


func _end_current_move() -> void:
	current_move = null
	move_frame = 0
	_custom_chain_id = &""
	_custom_step_idx = -1
	_segment_vfx_fired.clear()
	_startup_glint_fired = false
	_sheath_glint_fired = false
	if weapon_trail != null:
		weapon_trail.break_chain()
	hitbox.deactivate()
	animator.reset_transform_scale(runtime.facing)


func _enter_attack_recovery_after_land() -> void:
	if current_move == null:
		return
	if current_move.move_id in [&"skill_meteor_drop", &"ult_boss_kite"]:
		_trigger_meteor_land_shockwave(current_move.move_id)
	elif current_move.move_id in [&"air_slam_y", &"air_helm_y"] and ProgressionManager.has_keystone(&"node_aerial_4"):
		_trigger_aerial_twin_flame_burst()
	move_frame = current_move.startup_frames + current_move.active_frames
	hitbox.deactivate()
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 1.35)


func _refresh_air_actions() -> void:
	var max_air := get_max_air_actions()
	runtime.air_dash_remaining = max_air
	runtime.air_jumps_remaining = max_air


func sync_keystone_resources() -> void:
	var max_d := get_max_dodge_charges()
	dodge_charges = mini(dodge_charges, max_d)
	if dodge_charges >= max_d:
		dodge_recharge_timer = 0.0
	var max_air := get_max_air_actions()
	if runtime.is_grounded:
		runtime.air_dash_remaining = max_air
		runtime.air_jumps_remaining = max_air
	else:
		runtime.air_dash_remaining = mini(runtime.air_dash_remaining, max_air)
		runtime.air_jumps_remaining = mini(runtime.air_jumps_remaining, max_air)


func get_max_dodge_charges() -> int:
	return 3 if ProgressionManager.has_keystone(&"node_shadow_4") else MAX_DODGE_CHARGES


func get_max_air_actions() -> int:
	return 2 if ProgressionManager.has_keystone(&"node_aerial_4") else 1


func get_iaido_charge_threshold(in_attack: bool) -> int:
	if ProgressionManager.has_keystone(&"node_breaker_4"):
		return 8 if in_attack else 12
	return IAIDO_COMBO_CHARGE_THRESHOLD if in_attack else IAIDO_CHARGE_THRESHOLD


func _emit_keystone_hit_feedback(target: EnemyController, out: Dictionary, hit_pos: Vector2, facing_dir: int, kind: StringName) -> void:
	if bool(out.get("ignored", false)):
		return
	var actual_dmg := int(out.get("actual_damage", 0))
	if actual_dmg > 0:
		CombatDirector.hit_visual_event.emit(hit_pos, actual_dmg, facing_dir, kind)
	if bool(out.get("poise_broken", false)):
		CombatDirector.poise_broken.emit(target, hit_pos)


func _trigger_flurry_phantom_echo(target: EnemyController) -> void:
	if target == null or target.state == EnemyController.State.DEAD:
		return
	var prev_state := target.state
	var prev_vel := target.velocity
	var prev_hitstop := target.runtime.hitstop_frames
	var prev_wall_armed := target._wall_bounce_armed
	var preserve_kinematics := prev_state in [
		EnemyController.State.LAUNCHED,
		EnemyController.State.AIR_JUGGLED,
		EnemyController.State.SLAMMED_FALL,
		EnemyController.State.GROUND_BOUNCE,
	] or prev_wall_armed
	var echo_eff := HitEffectData.new()
	echo_eff.damage = 12
	echo_eff.poise_damage = 10
	echo_eff.hitstun_frames = 12
	echo_eff.hitstop_frames = 0
	echo_eff.ground_knockback = Vector2(70.0, 0.0)
	echo_eff.air_knockback = Vector2(55.0, -140.0)
	echo_eff.hit_flash_frames = 2
	var out := target.receive_hit(echo_eff, runtime.facing, &"keystone_phantom_echo", global_position)
	if target.state != EnemyController.State.DEAD:
		if preserve_kinematics:
			target.state = prev_state
			target.velocity = prev_vel
			target._wall_bounce_armed = prev_wall_armed
		target.runtime.hitstop_frames = maxi(prev_hitstop, target.runtime.hitstop_frames)
	var tp := target.global_position + Vector2(0.0, -54.0)
	_emit_keystone_hit_feedback(target, out, tp, runtime.facing, &"phantom")
	if slash_vfx != null:
		slash_vfx.spawn_sprite_fx(&"slash_phantom_pierce", tp, runtime.facing, Vector2(1.75, 1.15), -0.45 * float(runtime.facing), 0.22, Color(0.42, 0.96, 1.0, 0.96))
		slash_vfx.schedule_delayed_cut(tp, 0.58 * float(runtime.facing), 230.0, Color.WHITE, Color(0.76, 0.44, 1.0), runtime.facing, 0.055, 6)


func _trigger_breaker_poise_shockwave(origin: Vector2, primary: EnemyController) -> void:
	if slash_vfx != null:
		slash_vfx.spawn_shockwave(origin + Vector2(0.0, -48.0), 185.0, Color(1.0, 0.84, 0.30), 0.30)
		slash_vfx.spawn_ground_crack(origin, 1.35)
	CombatDirector.camera_impulse_requested.emit(0.38, 0.03, 0.0, Vector2(0.0, 8.0))
	if enemy_container == null:
		return
	var wave_eff := HitEffectData.new()
	wave_eff.damage = 14
	wave_eff.poise_damage = 25
	wave_eff.hitstun_frames = 18
	wave_eff.hitstop_frames = 0
	wave_eff.ground_knockback = Vector2(160.0, -180.0)
	wave_eff.air_knockback = Vector2(140.0, -210.0)
	wave_eff.hit_flash_frames = 2
	var origin_z := primary.depth_z if primary != null else depth_z
	var origin_plane_y := origin.y - origin_z
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController) or child == primary:
			continue
		var other := child as EnemyController
		if other.state == EnemyController.State.DEAD:
			continue
		if DepthPlane.within_depth(other.depth_z, origin_z, DepthPlane.Z_AOE_BAND) \
			and absf(other.global_position.x - origin.x) <= 185.0 \
			and absf(other.get_plane_y() - origin_plane_y) <= 115.0:
			var push_dir := 1 if other.global_position.x >= origin.x else -1
			var out := other.receive_hit(wave_eff, push_dir, &"keystone_breaker_shockwave", origin)
			_emit_keystone_hit_feedback(other, out, other.global_position + Vector2(0.0, -52.0), push_dir, &"heavy")


func _trigger_aerial_twin_flame_burst() -> void:
	if slash_vfx != null:
		slash_vfx.spawn_slam_pillar(global_position + Vector2(-115.0, 0.0))
		slash_vfx.spawn_slam_pillar(global_position + Vector2(115.0, 0.0))
	CombatDirector.camera_impulse_requested.emit(0.46, 0.04, 0.0, Vector2(0.0, 12.0))
	if enemy_container == null:
		return
	var flame_eff := HitEffectData.new()
	flame_eff.damage = 18
	flame_eff.poise_damage = 26
	flame_eff.hitstun_frames = 20
	flame_eff.hitstop_frames = 2
	flame_eff.ground_knockback = Vector2(180.0, -240.0)
	flame_eff.air_knockback = Vector2(160.0, -280.0)
	flame_eff.hit_flash_frames = 3
	var my_plane_y := get_plane_y()
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var e := child as EnemyController
		if e.state == EnemyController.State.DEAD:
			continue
		if DepthPlane.within_depth(e.depth_z, depth_z, DepthPlane.Z_AOE_BAND) \
			and absf(e.global_position.x - global_position.x) <= 215.0 \
			and absf(e.get_plane_y() - my_plane_y) <= 120.0:
			var push_dir := 1 if e.global_position.x >= global_position.x else -1
			var out := e.receive_hit(flame_eff, push_dir, &"keystone_aerial_flames", global_position)
			_emit_keystone_hit_feedback(e, out, e.global_position + Vector2(0.0, -52.0), push_dir, &"slam")


func _apply_shadow_keystone_dodge_bonus(attacker: Node) -> void:
	if not ProgressionManager.has_keystone(&"node_shadow_4"):
		return
	var max_d := get_max_dodge_charges()
	dodge_charges = mini(max_d, dodge_charges + 1)
	if dodge_charges >= max_d:
		dodge_recharge_timer = 0.0
	dodge_refresh_flash_timer = maxf(dodge_refresh_flash_timer, 0.55)
	if attacker is EnemyController and (attacker as EnemyController).state != EnemyController.State.DEAD:
		var enemy := attacker as EnemyController
		var clone_eff := HitEffectData.new()
		clone_eff.damage = 16
		clone_eff.poise_damage = 22
		clone_eff.hitstun_frames = 14
		clone_eff.hitstop_frames = 0
		clone_eff.ground_knockback = Vector2(90.0, 0.0)
		clone_eff.air_knockback = Vector2(80.0, -150.0)
		clone_eff.hit_flash_frames = 2
		var dir := 1 if enemy.global_position.x >= global_position.x else -1
		var out := enemy.receive_hit(clone_eff, dir, &"keystone_shadow_clone", global_position)
		var ep := enemy.global_position + Vector2(0.0, -56.0)
		_emit_keystone_hit_feedback(enemy, out, ep, dir, &"flash_counter")
		if afterimage_pool != null and animator != null:
			afterimage_pool.spawn_ghost(animator.sprite, Color(0.54, 0.92, 1.0, 0.94), 0.34, Vector2(float(dir) * 42.0, 0.0))
		if slash_vfx != null:
			slash_vfx.spawn_sprite_fx(&"slash_phantom_arc", ep, dir, Vector2(1.85, 1.65), -0.25 * float(dir), 0.24, Color(0.56, 0.94, 1.0, 0.96))
			slash_vfx.spawn_spark_burst(ep, Vector2(float(dir) * 200.0, -120.0), 8, Color(0.84, 0.98, 1.0), Color(0.76, 0.42, 1.0))


func add_ultimate_gauge(base_amount: float) -> void:
	if base_amount <= 0.0:
		return
	var flow_mult := CombatDirector.get_flow_cooldown_scale()
	var incense_mult := 1.65 if wind_incense_timer > 0.0 else 1.0
	var flurry_mult := 1.25 if ProgressionManager.has_keystone(&"node_flurry_4") else 1.0
	ultimate_gauge = clampf(ultimate_gauge + base_amount * flow_mult * incense_mult * flurry_mult, 0.0, 100.0)


func _can_use_item() -> bool:
	return skill_i_cd <= 0.0 and ProgressionManager.get_item_charges() > 0


func _can_cast_ultimate() -> bool:
	return skill_o_cd <= 0.0 and ultimate_gauge >= 100.0


func _try_cast_buffered_skill(is_cancel: bool) -> bool:
	var ready_actions: Array[StringName] = []
	if _can_use_item():
		ready_actions.append(&"skill_i")
	if _can_cast_ultimate():
		ready_actions.append(&"skill_o")
	if ready_actions.is_empty():
		return false
	var entry := input_buffer.peek_highest_priority(ready_actions)
	if entry == null:
		return false
	if entry.action == &"skill_i":
		return _execute_quick_item(entry)
	return _execute_boss_ultimate(entry, is_cancel)


func _execute_quick_item(entry: InputBuffer.Entry) -> bool:
	var item_id := ProgressionManager.equipped_item_id
	if not ProgressionManager.consume_item_charge(item_id):
		return false
	input_buffer.consume_entry(entry)
	var meta := ProgressionManager.get_item_meta(item_id)
	var cd_val := float(meta.get("cd", 1.2))
	skill_i_max_cd = cd_val
	skill_i_cd = cd_val
	var item_col: Color = meta.get("color", Color("54f0a8"))
	if animator != null:
		animator.trigger_aura(item_col, 0.45)

	match item_id:
		&"item_tea_elixir":
			var before_hp := runtime.hp
			runtime.hp = mini(runtime.max_hp, runtime.hp + 38)
			runtime.invuln_frames = maxi(runtime.invuln_frames, 12)
			var healed := runtime.hp - before_hp
			CombatDirector.player_healed.emit(maxi(1, healed), global_position + Vector2(0.0, -56.0))
		&"item_thunder_talisman":
			runtime.invuln_frames = maxi(runtime.invuln_frames, 8)
			CombatDirector.camera_impulse_requested.emit(0.56, 0.05, 0.0, Vector2(float(runtime.facing) * 14.0, -4.0))
			CombatDirector.boss_ult_hazard_requested.emit(global_position + Vector2(float(runtime.facing) * 90.0, 0.0), runtime.facing, &"talisman_fire")
			if enemy_container != null:
				var tal_eff := HitEffectData.new()
				tal_eff.damage = 24
				tal_eff.poise_damage = 55
				tal_eff.hitstun_frames = 24
				tal_eff.hitstop_frames = 4
				tal_eff.ground_knockback = Vector2(210.0, -110.0)
				tal_eff.air_knockback = Vector2(180.0, -250.0)
				tal_eff.camera_shake_trauma = 0.44
				tal_eff.camera_punch_px = 12.0
				for child: Node in enemy_container.get_children():
					if not (child is EnemyController):
						continue
					var e := child as EnemyController
					if e.state == EnemyController.State.DEAD:
						continue
					if DepthPlane.within_depth(e.depth_z, depth_z, DepthPlane.Z_AOE_BAND) \
						and Vector2(e.global_position.x - global_position.x, e.get_plane_y() - get_plane_y()).length() <= 265.0:
						var dir := 1 if e.global_position.x >= global_position.x else -1
						var out := e.receive_hit(tal_eff, dir, &"item_thunder_talisman", global_position)
						if not bool(out.get("ignored", false)):
							CombatDirector.record_player_hit(self, e, tal_eff, &"item_thunder_talisman", "破甲雷火符", e.global_position + Vector2(0.0, -52.0), dir, out)
		&"item_wind_incense":
			_refresh_air_actions()
			runtime.air_combo_used = false
			wind_incense_timer = 8.0
			ultimate_gauge = clampf(ultimate_gauge + 35.0, 0.0, 100.0)
		&"item_whetstone_oil":
			whetstone_buff_timer = 10.0
		&"item_lantern_bomb":
			# One-time Lantern Prop Drop: 300px ember blast (36 dmg + 70 poise + launch!)
			runtime.invuln_frames = maxi(runtime.invuln_frames, 10)
			CombatDirector.camera_impulse_requested.emit(0.70, 0.07, 0.0, Vector2(0.0, -14.0))
			if enemy_container != null:
				var bomb_eff := HitEffectData.new()
				bomb_eff.damage = 36
				bomb_eff.poise_damage = 70
				bomb_eff.hitstun_frames = 26
				bomb_eff.hitstop_frames = 6
				bomb_eff.is_launcher = true
				bomb_eff.launch_velocity = Vector2(120.0, -540.0)
				bomb_eff.ground_knockback = Vector2(220.0, -320.0)
				bomb_eff.air_knockback = Vector2(200.0, -360.0)
				bomb_eff.camera_shake_trauma = 0.56
				bomb_eff.camera_punch_px = 16.0
				for child: Node in enemy_container.get_children():
					if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
						var e := child as EnemyController
						if DepthPlane.within_depth(e.depth_z, depth_z, DepthPlane.Z_AOE_BAND) \
							and Vector2(e.global_position.x - global_position.x, e.get_plane_y() - get_plane_y()).length() <= 305.0:
							var dir := 1 if e.global_position.x >= global_position.x else -1
							var out := e.receive_hit(bomb_eff, dir, &"item_lantern_bomb", global_position)
							if not bool(out.get("ignored", false)):
								CombatDirector.record_player_hit(self, e, bomb_eff, &"item_lantern_bomb", "灯火爆炎珠", e.global_position + Vector2(0.0, -52.0), dir, out)
		&"item_oil_gourd":
			# One-time Oil Brazier Drop: twin blazing fire zones + 8s fire whetstone buff!
			whetstone_buff_timer = maxf(whetstone_buff_timer, 8.0)
			CombatDirector.boss_ult_hazard_requested.emit(global_position, runtime.facing, &"warden_flames")
		&"item_paper_decoy":
			# One-time Shoji Screen Drop: instant 0.56s Bullet-Time + 24f invuln + 25 Resolve!
			runtime.invuln_frames = maxi(runtime.invuln_frames, 24)
			ultimate_gauge = clampf(ultimate_gauge + 25.0, 0.0, 100.0)
			CombatDirector.trigger_perfect_dodge_slowmo(self, self, 0.56, 0.18)
		&"item_boss_warden_bell":
			# Boss Relic (Warden): 6s Super-Armor + 50% DR + 280px 65-poise flame ring!
			iron_armor_timer = 6.0
			runtime.invuln_frames = maxi(runtime.invuln_frames, 12)
			CombatDirector.camera_impulse_requested.emit(0.68, 0.07, 0.0, Vector2(0.0, 10.0))
			if enemy_container != null:
				var bell_eff := HitEffectData.new()
				bell_eff.damage = 28
				bell_eff.poise_damage = 65
				bell_eff.hitstun_frames = 26
				bell_eff.hitstop_frames = 6
				bell_eff.ground_knockback = Vector2(280.0, -140.0)
				bell_eff.air_knockback = Vector2(240.0, -240.0)
				for child: Node in enemy_container.get_children():
					if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
						var e := child as EnemyController
						if DepthPlane.within_depth(e.depth_z, depth_z, DepthPlane.Z_AOE_BAND) \
							and Vector2(e.global_position.x - global_position.x, e.get_plane_y() - get_plane_y()).length() <= 285.0:
							var dir := 1 if e.global_position.x >= global_position.x else -1
							var out := e.receive_hit(bell_eff, dir, &"item_boss_warden_bell", global_position)
							if not bool(out.get("ignored", false)):
								CombatDirector.record_player_hit(self, e, bell_eff, &"item_boss_warden_bell", "镇狱焚灯铃", e.global_position + Vector2(0.0, -52.0), dir, out)
		&"item_boss_kite_plume":
			# Boss Relic (Kite): 3 piercing feathers + sky lift + air mobility reset + 30 Resolve!
			_refresh_air_actions()
			runtime.air_combo_used = false
			ultimate_gauge = clampf(ultimate_gauge + 30.0, 0.0, 100.0)
			velocity.y = minf(velocity.y, -420.0)
			runtime.is_grounded = false
			_grounded_25d = false
			_spawn_boss_item_plumes()
		&"item_boss_crimson_seal":
			# Boss Relic (Swordmaster): +65 Resolve + 0.48s Bullet-Time + 12s Fire Whetstone!
			ultimate_gauge = clampf(ultimate_gauge + 65.0, 0.0, 100.0)
			whetstone_buff_timer = maxf(whetstone_buff_timer, 12.0)
			runtime.invuln_frames = maxi(runtime.invuln_frames, 18)
			CombatDirector.trigger_perfect_dodge_slowmo(self, self, 0.48, 0.20)

	CombatDirector.item_used.emit(self, item_id, ProgressionManager.get_item_charges(item_id))
	return true


func _spawn_boss_item_plumes() -> void:
	if projectile_container == null:
		return
	var base_dir := Vector2(float(runtime.facing), 0.08).normalized()
	for ang: float in [-0.24, 0.0, 0.24]:
		var dart := Projectile.new()
		dart.kind = Projectile.Kind.FEATHER_DART
		dart.reflected_by_player = true
		dart.dodged_by_player = true
		dart.custom_reflected_damage = 16
		dart.custom_reflected_poise = 22
		dart.velocity = base_dir.rotated(ang) * 800.0
		dart.depth_z = depth_z
		dart.target_player = self
		dart.enemy_container = enemy_container
		dart.prop_container = prop_container
		dart.slash_vfx = slash_vfx
		dart.arena_half_width = arena_half_width
		dart.global_position = global_position + Vector2(float(runtime.facing) * 24.0, -64.0)
		projectile_container.add_child(dart)


func _execute_boss_ultimate(entry: InputBuffer.Entry, _is_cancel: bool) -> bool:
	var ult_id := ProgressionManager.equipped_ultimate_id
	if not moves.has(ult_id):
		return false
	input_buffer.consume_entry(entry)
	if entry.direction_snapshot.x != 0:
		runtime.facing = entry.direction_snapshot.x
		animator.set_facing(runtime.facing)
	ultimate_gauge = 0.0
	skill_o_max_cd = 2.0
	skill_o_cd = 2.0
	runtime.invuln_frames = maxi(runtime.invuln_frames, 22)

	if current_move != null:
		_end_current_move()
	_last_skill_slot = &"o"
	_execute_ultimate_special_onset(ult_id)
	_start_move(ult_id)
	var meta := ProgressionManager.get_ultimate_meta(ult_id)
	var u_col: Color = meta.get("color", Color("ff617a"))
	if animator != null:
		animator.trigger_aura(u_col, 0.65)
	if afterimage_pool != null and animator != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(u_col.r, u_col.g, u_col.b, 0.92), 0.30, Vector2(-float(runtime.facing) * 90.0, 0.0))
	CombatDirector.ultimate_casted.emit(self, ult_id)
	CombatDirector.skill_casted.emit(self, &"o", ult_id, false)
	return true


func _execute_ultimate_special_onset(ult_id: StringName) -> void:
	match ult_id:
		&"ult_ronin_flash":
			if slash_vfx != null:
				var aim := global_position + Vector2(float(runtime.facing) * 160.0, -56.0)
				slash_vfx.schedule_delayed_cut(aim + Vector2(0.0, -14.0), 0.55 * float(runtime.facing), 260.0, Color.WHITE, Color("46e8ff"), runtime.facing, 0.08, 12)
				slash_vfx.schedule_delayed_cut(aim + Vector2(0.0, 10.0), -0.48 * float(runtime.facing), 240.0, Color.WHITE, Color("ffd866"), runtime.facing, 0.14, 12)
		&"ult_boss_warden":
			# Signature Warden boss ultimate: twin blazing fire strips on both sides!
			CombatDirector.boss_ult_hazard_requested.emit(global_position, runtime.facing, &"warden_flames")
		&"ult_boss_kite":
			# Signature Kite boss ultimate: soar skyward + unleash 5 piercing azure feather darts!
			if runtime.is_grounded:
				global_position.y -= 24.0
				velocity.y = -480.0
				runtime.is_grounded = false
				_grounded_25d = false
			_spawn_kite_feather_volley()
		&"ult_boss_swordmaster":
			# Signature Swordmaster boss ultimate: crimson blood-moon tide + brief cinematic slow-mo + 3 cross-cuts!
			CombatDirector.play_cinematic_slowmo(0.24, 0.30)
			if slash_vfx != null:
				var center := global_position + Vector2(float(runtime.facing) * 200.0, -58.0)
				slash_vfx.schedule_delayed_cut(center + Vector2(-40.0, -18.0), 0.62 * float(runtime.facing), 320.0, Color("fff4d6"), Color("ff3b5c"), runtime.facing, 0.07, 14)
				slash_vfx.schedule_delayed_cut(center + Vector2(20.0, 4.0), -0.54 * float(runtime.facing), 340.0, Color("fff4d6"), Color("ff4d6d"), runtime.facing, 0.13, 14)
				slash_vfx.schedule_delayed_cut(center + Vector2(60.0, -8.0), 0.12 * float(runtime.facing), 380.0, Color.WHITE, Color("ff2848"), runtime.facing, 0.19, 16)


func _spawn_kite_feather_volley() -> void:
	if projectile_container == null:
		return
	var base_dir := Vector2(float(runtime.facing), 0.22).normalized()
	for ang: float in [-0.46, -0.23, 0.0, 0.23, 0.46]:
		var dart := Projectile.new()
		dart.kind = Projectile.Kind.FEATHER_DART
		dart.reflected_by_player = true
		dart.dodged_by_player = true
		dart.custom_reflected_damage = 14
		dart.custom_reflected_poise = 18
		dart.velocity = base_dir.rotated(ang) * 760.0
		dart.depth_z = depth_z
		dart.target_player = self
		dart.enemy_container = enemy_container
		dart.prop_container = prop_container
		dart.slash_vfx = slash_vfx
		dart.arena_half_width = arena_half_width
		dart.global_position = global_position + Vector2(float(runtime.facing) * 24.0, -68.0)
		projectile_container.add_child(dart)


func _trigger_meteor_land_shockwave(move_id: StringName = &"ult_boss_kite") -> void:
	CombatDirector.slam_impacted.emit(self, global_position)
	CombatDirector.camera_impulse_requested.emit(0.76, 0.06, 0.0, Vector2(0.0, 18.0))
	if enemy_container == null:
		return
	var aoe_eff := HitEffectData.new()
	aoe_eff.damage = 26 if move_id == &"ult_boss_kite" else 22
	aoe_eff.poise_damage = 44 if move_id == &"ult_boss_kite" else 36
	aoe_eff.hitstun_frames = 24
	aoe_eff.hitstop_frames = 4
	aoe_eff.is_launcher = true
	aoe_eff.launch_velocity = Vector2(90.0, -460.0)
	aoe_eff.ground_knockback = Vector2(180.0, -320.0)
	aoe_eff.air_knockback = Vector2(160.0, -360.0)
	var label := "苍穹羽岚·裂地冲击" if move_id == &"ult_boss_kite" else "天降·陨星震波"
	var my_plane_y := get_plane_y()
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var e := child as EnemyController
		if e.state == EnemyController.State.DEAD:
			continue
		if DepthPlane.within_depth(e.depth_z, depth_z, DepthPlane.Z_AOE_BAND) \
			and absf(e.global_position.x - global_position.x) <= 240.0 \
			and absf(e.get_plane_y() - my_plane_y) <= 135.0:
			var dir := 1 if e.global_position.x >= global_position.x else -1
			var out := e.receive_hit(aoe_eff, dir, move_id, global_position)
			if not bool(out.get("ignored", false)):
				CombatDirector.record_player_hit(self, e, aoe_eff, move_id, label, e.global_position + Vector2(0.0, -48.0), dir, out)


func _can_jump() -> bool:
	return runtime.is_grounded or _coyote_frames > 0


func _start_jump() -> void:
	velocity.y = JUMP_VELOCITY
	runtime.is_grounded = false
	_grounded_25d = false
	_coyote_frames = 0
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	animator.impulse_squash(0.82, 1.24)
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 0.75)


func _start_double_jump() -> void:
	runtime.air_jumps_remaining = maxi(0, runtime.air_jumps_remaining - 1)
	velocity.y = -610.0
	runtime.is_grounded = false
	_grounded_25d = false
	_coyote_frames = 0
	_double_jump_spin_frames = 14
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	animator.impulse_squash(0.80, 1.24)
	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.45, 0.96, 1.0, 0.84), 0.22, Vector2(0.0, 70.0))
	if slash_vfx != null:
		slash_vfx.spawn_air_jump_ring(global_position)
	CombatDirector.swing_started.emit(self, &"dash")


func _start_platform_drop_through() -> void:
	_drop_through_frames = 10
	collision_mask = 1 << 0 # Temporarily ignore Layer 9 one-way platforms; main floor stays solid
	global_position.y += 3.0
	velocity.y = 140.0
	runtime.is_grounded = false
	_grounded_25d = false
	_coyote_frames = 0
	state = State.AIR_FALL
	_state_frame = 0
	animator.play(&"Fall", true)
	animator.impulse_squash(0.88, 1.16)


func _start_launch_chase() -> void:
	velocity.y = LAUNCH_CHASE_VELOCITY
	velocity.x = float(runtime.facing) * 155.0
	runtime.is_grounded = false
	_grounded_25d = false
	runtime.air_combo_used = false
	_coyote_frames = 0
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	animator.impulse_squash(0.78, 1.28)
	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.55, 0.96, 1.0, 0.85), 0.24)
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 0.95)


func get_dodge_recharge_progress() -> float:
	if dodge_charges >= get_max_dodge_charges():
		return 1.0
	if dodge_recharge_timer <= 0.0:
		return 0.0
	return clampf(1.0 - dodge_recharge_timer / maxf(0.01, DODGE_RECHARGE_SEC), 0.0, 1.0)


func get_effective_run_speed() -> float:
	return RUN_SPEED * (REWARD_SPEED_MULT if speed_boost_timer > 0.0 else 1.0)


func refresh_dodge_charges() -> void:
	dodge_charges = get_max_dodge_charges()
	dodge_recharge_timer = 0.0
	_dash_cooldown_frames = 0
	_refresh_air_actions()
	dodge_refresh_flash_timer = 0.85


func apply_reward_mob_boon(_world_pos: Vector2 = Vector2.ZERO) -> int:
	speed_boost_timer = REWARD_SPEED_BOOST_SEC
	refresh_dodge_charges()
	ultimate_gauge = 100.0
	skill_o_cd = 0.0
	ult_refresh_flash_timer = 0.95
	var healed := mini(REWARD_HEAL_AMOUNT, runtime.max_hp - runtime.hp)
	if healed > 0:
		runtime.hp += healed
		CombatDirector.player_healed.emit(healed, global_position)
	if animator != null:
		animator.trigger_aura(Color(1.0, 0.88, 0.36, 1.0), 0.95)
	if slash_vfx != null:
		slash_vfx.spawn_spark_burst(global_position + Vector2(0.0, -52.0), Vector2(0.0, -180.0), 18, Color(1.0, 0.92, 0.42), Color(0.36, 0.96, 0.72))
	return healed


func _consume_dodge_charge() -> void:
	dodge_charges = maxi(0, dodge_charges - 1)
	if dodge_charges < get_max_dodge_charges() and dodge_recharge_timer <= 0.0:
		dodge_recharge_timer = DODGE_RECHARGE_SEC


func _can_dash() -> bool:
	if _dash_cooldown_frames > 0 or dodge_charges <= 0:
		return false
	if runtime.is_grounded:
		return true
	return runtime.air_dash_remaining > 0


## Path 4 Rapid Poise-Break: Ninja Gaiden Wind Path / DMC Enemy Step (Air Stomp).
## Pressing Space/A near an enemy head in mid-air deals 35 poise damage, interrupts telegraph,
## bounces player upward, and refreshes air-dash + air-combo quotas!
func _try_enemy_step_stomp() -> bool:
	if enemy_container == null:
		return false
	var my_plane_y := get_plane_y()
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		if enemy.get_instance_id() == _stomp_last_target_id and CombatDirector.physics_frame - _stomp_last_frame < STOMP_SAME_TARGET_COOLDOWN_FRAMES:
			continue
		if not DepthPlane.within_depth(depth_z, enemy.depth_z, 46.0):
			continue
		var dx := absf(enemy.global_position.x - global_position.x)
		var dy := enemy.get_plane_y() - my_plane_y # positive when player is above enemy feet
		if dx <= 78.0 and dy >= 10.0 and dy <= 155.0:
			var stomp_eff := HitEffectData.new()
			stomp_eff.damage = 10
			stomp_eff.poise_damage = 35
			stomp_eff.hitstun_frames = 20
			stomp_eff.hitstop_frames = 4
			stomp_eff.ground_knockback = Vector2(40.0, 0.0)
			stomp_eff.air_knockback = Vector2(30.0, -160.0)
			stomp_eff.camera_shake_trauma = 0.34
			stomp_eff.camera_punch_px = 8.0
			stomp_eff.hit_flash_frames = 2
			var outcome := enemy.receive_hit(stomp_eff, runtime.facing, &"enemy_step_stomp", global_position)
			if bool(outcome.get("ignored", false)):
				continue
			_stomp_last_target_id = enemy.get_instance_id()
			_stomp_last_frame = CombatDirector.physics_frame

			velocity.y = -585.0
			runtime.is_grounded = false
			_grounded_25d = false
			_refresh_air_actions()
			runtime.air_combo_used = false
			runtime.invuln_frames = maxi(runtime.invuln_frames, 6)
			state = State.JUMP_RISE
			_state_frame = 0
			animator.play(&"Jump", true)
			animator.impulse_squash(0.78, 1.28)
			var stomp_pos := enemy.global_position + Vector2(0.0, -94.0)
			CombatDirector.enemy_stepped.emit(self, enemy, stomp_pos)
			CombatDirector.record_player_hit(self, enemy, stomp_eff, &"enemy_step_stomp", "风路踩头", stomp_pos, runtime.facing, outcome)
			return true
	return false


## High-Speed Air Blink Chase (Ninja Gaiden / DMC Trick-Up style):
## Dashing mid-air while a launched/juggled/wall-bounced enemy is within 380px
## warps directly to sweet-spot attack range beside them with a luminous warp streak!
func _try_air_blink_chase() -> bool:
	if enemy_container == null or runtime.air_dash_remaining <= 0:
		return false
	var best: EnemyController = null
	var best_dist := 390.0
	var my_plane_y := get_plane_y()
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		var chaseable := enemy.state in [
			EnemyController.State.LAUNCHED,
			EnemyController.State.AIR_JUGGLED,
			EnemyController.State.GROUND_BOUNCE,
		] or (enemy.runtime.max_poise > 0 and enemy.runtime.poise_broken_frames > 0) \
			or enemy.is_air_chase_target() \
			or (enemy.archetype == EnemyController.Archetype.BOW_ASHIGARU and enemy.get_plane_y() < CombatArena.FLOOR_Y - 40.0)
		if not chaseable:
			continue
		var d := Vector3(enemy.global_position.x - global_position.x, enemy.get_plane_y() - my_plane_y, enemy.depth_z - depth_z).length()
		if d > 86.0 and d < best_dist:
			best_dist = d
			best = enemy
	if best == null:
		return false

	var from_pos := global_position
	var side := -1 if best.global_position.x >= from_pos.x else 1
	var target_x := clampf(best.global_position.x + float(side) * 58.0, -arena_half_width + 36.0, arena_half_width - 36.0)
	var target_z := best.depth_z
	var target_y := minf(best.get_plane_y(), CombatArena.FLOOR_Y - 12.0) + target_z

	runtime.air_dash_remaining = maxi(0, runtime.air_dash_remaining - 1)
	_consume_dodge_charge()
	runtime.air_combo_used = false
	runtime.facing = -side
	animator.set_facing(runtime.facing)
	runtime.invuln_frames = maxi(runtime.invuln_frames, 8)
	_dash_cooldown_frames = 14

	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.32, 0.96, 1.0, 0.90), 0.26)
	if weapon_trail != null:
		weapon_trail.break_chain()
	set_depth_z(target_z)
	global_position = Vector2(target_x, target_y)
	velocity = Vector2(float(runtime.facing) * 90.0, -140.0)
	depth_vel = 0.0
	runtime.is_grounded = false
	_grounded_25d = false
	reset_physics_interpolation()
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	animator.impulse_squash(1.24, 0.82)
	CombatDirector.blink_chased.emit(self, from_pos, global_position)
	return true


func _start_dash(input_dir_x: int, input_dir_z: float = 0.0) -> void:
	if not runtime.is_grounded:
		runtime.air_dash_remaining = maxi(0, runtime.air_dash_remaining - 1)
	_consume_dodge_charge()
	if input_dir_x != 0:
		runtime.facing = input_dir_x
		animator.set_facing(runtime.facing)
	_dash_dir = runtime.facing
	_dash_input_x = input_dir_x
	_dash_dir_z = input_dir_z if absf(input_dir_z) > 0.25 else 0.0
	_dash_start_x = global_position.x
	_dash_exposed_ids.clear()
	_dash_cooldown_frames = 12
	runtime.invuln_frames = DASH_INVULN_FRAMES
	runtime.perfect_dodge_window_frames = DASH_PERFECT_WINDOW_FRAMES
	state = State.DASH
	_state_frame = 0
	animator.play(&"Run", true)
	animator.impulse_squash(1.30, 0.78)
	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.24, 0.96, 1.0, 0.88), 0.24)
	if slash_vfx != null:
		slash_vfx.spawn_dodge_burst(global_position, _dash_dir)
	CombatDirector.swing_started.emit(self, &"dash")


func _return_to_locomotion() -> void:
	_custom_chain_id = &""
	_custom_step_idx = -1
	_last_skill_slot = &""
	state = State.IDLE if runtime.is_grounded else State.AIR_FALL
	_state_frame = 0
	animator.reset_transform_scale(runtime.facing)
	animator.play(&"Idle" if runtime.is_grounded else &"Fall")


func _find_active_segment(m: MoveData, frame_idx: int) -> HitboxSegmentData:
	for seg: HitboxSegmentData in m.hitbox_segments:
		if frame_idx >= seg.start_frame and frame_idx <= seg.end_frame:
			return seg
	return null


func _find_nearest_enemy_in_front(max_dist: float) -> EnemyController:
	if enemy_container == null:
		return null
	var best: EnemyController = null
	var best_dist := max_dist
	var my_plane_y := get_plane_y()
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var e := child as EnemyController
		if e.state == EnemyController.State.DEAD:
			continue
		if not DepthPlane.within_depth(e.depth_z, depth_z, DepthPlane.Z_AOE_BAND):
			continue
		var dx := (e.global_position.x - global_position.x) * float(runtime.facing)
		var dy := absf(e.get_plane_y() - my_plane_y)
		if dx >= -24.0 and dx <= best_dist and dy <= 160.0:
			best_dist = dx
			best = e
	return best


func _set_dodge_sensor_enabled(enabled: bool) -> void:
	if dodge_sensor != null:
		dodge_sensor.monitoring = enabled
	if _dodge_shape != null:
		_dodge_shape.disabled = not enabled


## Order-independent Blade Clash handler (called from BOTH EnemyController and PlayerController)
## so scene-tree tick order never steals a clash when player and enemy blades meet!
func try_clash_enemy_attack(enemy: EnemyController, enemy_rect: Rect2) -> bool:
	if state == State.DEAD or current_move == null or enemy == null:
		return false
	var in_clash_swing := hitbox.active or (state == State.ATTACK_STARTUP and move_frame >= maxi(1, current_move.startup_frames - 4))
	if not in_clash_swing:
		return false
	var can_clash_heavy := current_move.category != MoveData.MoveCategory.GROUND_LIGHT
	if not can_clash_heavy and (enemy is ChapterBoss or enemy.archetype == EnemyController.Archetype.ARMORED_GUARD):
		return false
	# The sword can be parried up close. Hitting the distant shockwave cannot stagger its caster.
	if enemy is ChapterBoss and absf(enemy.global_position.x - global_position.x) > 165:
		return false
	var clash_rect := hitbox.get_world_rect() if hitbox.active else Rect2(global_position + Vector2(float(runtime.facing) * 32.0 - 52.0, -96.0), Vector2(104.0, 92.0))
	var clash_band := DepthPlane.Z_FULL_LANE_BAND if (enemy is ChapterBoss and (enemy as ChapterBoss).move == ChapterBoss.Move.MOON) else DepthPlane.Z_DEFLECT_BAND
	if not DepthPlane.rects_hit_25d(clash_rect, depth_z, enemy_rect, enemy.depth_z, clash_band):
		return false
	if not CombatDirector.hit_registry.register_hit(
		get_instance_id(),
		runtime.active_attack_instance_id,
		99,
		enemy.get_instance_id()
	):
		return true
	var clash_pos := (clash_rect.get_center() + enemy_rect.get_center()) * 0.5
	runtime.invuln_frames = maxi(runtime.invuln_frames, 16)
	runtime.hitstop_frames = maxi(runtime.hitstop_frames, SettingsManager.scale_hitstop(7))
	skill_i_cd = maxf(0.0, skill_i_cd - 0.8)
	skill_o_cd = maxf(0.0, skill_o_cd - 0.8)
	add_ultimate_gauge(20.0)
	_move_hit_confirmed = true
	if animator != null:
		animator.trigger_aura(Color(1.0, 0.90, 0.42), 0.40)
		animator.impulse_squash(1.22, 0.86)
	enemy.receive_blade_clash(runtime.facing, 45)
	CombatDirector.blade_clashed.emit(self, enemy, clash_pos)
	CombatDirector.camera_impulse_requested.emit(0.56, 0.06, 0.0, Vector2(float(runtime.facing) * 14.0, -4.0))
	CombatDirector.impact_flash_requested.emit(0.46, Color(1.0, 0.92, 0.52), true)
	CombatDirector.trigger_joy_rumble(0.55, 0.78, 0.11)
	return true


func try_deflect_projectile(proj: Projectile) -> bool:
	if proj == null or proj.reflected_by_player or not hitbox.active:
		return false
	if not DepthPlane.rects_hit_25d(hitbox.get_world_rect().grow(12.0), depth_z, proj.get_world_rect(), proj.depth_z, DepthPlane.Z_DEFLECT_BAND):
		return false
	if not proj.deflect_by_player(self):
		return false
	runtime.invuln_frames = maxi(runtime.invuln_frames, 10)
	runtime.hitstop_frames = maxi(runtime.hitstop_frames, SettingsManager.scale_hitstop(4))
	skill_i_cd = maxf(0.0, skill_i_cd - 0.5)
	skill_o_cd = maxf(0.0, skill_o_cd - 0.5)
	add_ultimate_gauge(14.0)
	if animator != null:
		animator.trigger_aura(Color(0.32, 0.96, 1.0), 0.34)
	CombatDirector.projectile_deflected.emit(self, proj, proj.global_position)
	CombatDirector.camera_impulse_requested.emit(0.34, 0.04, 0.0, Vector2(float(runtime.facing) * 10.0, 0.0))
	CombatDirector.trigger_joy_rumble(0.32, 0.48, 0.07)
	return true


## Shared feedback path for a deflected falling arrow created by ArrowRainController.
func register_arrow_rain_deflect(proj: Projectile, impact_pos: Vector2) -> void:
	runtime.invuln_frames = maxi(runtime.invuln_frames, 10)
	runtime.hitstop_frames = maxi(runtime.hitstop_frames, SettingsManager.scale_hitstop(4))
	skill_i_cd = maxf(0.0, skill_i_cd - 0.5)
	skill_o_cd = maxf(0.0, skill_o_cd - 0.5)
	add_ultimate_gauge(14.0)
	if animator != null:
		animator.trigger_aura(Color(0.32, 0.96, 1.0), 0.34)
	CombatDirector.projectile_deflected.emit(self, proj, impact_pos)
	CombatDirector.camera_impulse_requested.emit(0.34, 0.04, 0.0, Vector2(float(runtime.facing) * 10.0, 0.0))
	CombatDirector.trigger_joy_rumble(0.32, 0.48, 0.07)


func _resolve_active_hitbox() -> void:
	if not hitbox.active or hitbox.current_effect == null or enemy_container == null:
		return
	var attack_rect := hitbox.get_world_rect()
	var hit_z_band := DepthPlane.Z_AOE_BAND if (current_move != null and current_move.category in [MoveData.MoveCategory.AIR_SLAM, MoveData.MoveCategory.ACTIVE_SKILL]) else DepthPlane.Z_HIT_BAND

	# Katana Projectile Slash-Deflect (斩矢弹返): reflect incoming enemy arrows/darts back as lethal bolts!
	if projectile_container != null:
		for p_child: Node in projectile_container.get_children():
			if p_child is Projectile:
				try_deflect_projectile(p_child as Projectile)

	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue

		# Blade Clash / Active Parry (拼刀弹反)
		if enemy.hitbox != null and enemy.hitbox.active and try_clash_enemy_attack(enemy, enemy.hitbox.get_world_rect()):
			continue

		var allow_otg := hitbox.current_effect.hits_otg and enemy.state in [EnemyController.State.KNOCKDOWN, EnemyController.State.GROUND_BOUNCE]
		if not enemy.hurtbox.monitorable and not allow_otg:
			continue
		if not DepthPlane.rects_hit_25d(attack_rect, depth_z, enemy.hurtbox.get_world_rect(), enemy.depth_z, hit_z_band):
			continue
		if not CombatDirector.hit_registry.register_hit(
			get_instance_id(),
			hitbox.attack_instance_id,
			hitbox.segment_index,
			enemy.get_instance_id()
		):
			continue

		var whetstone_mult: float = float(ProgressionManager.get_item_meta(&"item_whetstone_oil").get("poise_mult", 1.35))
		var extra_poise: float = whetstone_mult if whetstone_buff_timer > 0.0 else 1.0
		var outcome: Dictionary = enemy.receive_hit(hitbox.current_effect, runtime.facing, hitbox.move_id, global_position, extra_poise)
		if bool(outcome.get("ignored", false)):
			continue
		if not String(hitbox.move_id).begins_with("ult_"):
			add_ultimate_gauge(9.0 if hitbox.current_effect.hitstop_frames >= 5 else 5.0)
		var first_confirm := not _move_hit_confirmed
		if first_confirm and hitbox.move_id == &"ult_ronin_flash":
			ultimate_gauge = clampf(ultimate_gauge + 20.0, 0.0, 100.0)
		if not bool(outcome.get("armor_held", false)) or current_move == null or current_move.category != MoveData.MoveCategory.GROUND_LIGHT:
			_move_hit_confirmed = true
		# Aerial hit-confirm buoyancy catch: prevents premature drop during high-speed air juggles
		if first_confirm and not runtime.is_grounded and current_move != null \
			and current_move.category in [MoveData.MoveCategory.AIR_LIGHT, MoveData.MoveCategory.AIR_HEAVY] \
			and not hitbox.current_effect.is_ground_slam and velocity.y > -58.0:
			velocity.y = -58.0
		if bool(outcome.get("launched", false)):
			_move_launched_target = true
		if bool(outcome.get("poise_broken", false)):
			# Rapid poise-break reward: refresh air-dash & build Resolve gauge!
			add_ultimate_gauge(14.0)
			_refresh_air_actions()
			runtime.air_combo_used = false
			if ProgressionManager.has_keystone(&"node_breaker_4"):
				_trigger_breaker_poise_shockwave(enemy.global_position, enemy)
		if bool(outcome.get("elite_executed", false)):
			# Poise-Break Execution KO reward: CD refund + Resolve gauge burst + aerial reset!
			var cd_refund := 1.2 if bool(outcome.get("executed_is_elite", true)) else 0.6
			skill_i_cd = maxf(0.0, skill_i_cd - cd_refund)
			skill_o_cd = maxf(0.0, skill_o_cd - cd_refund)
			add_ultimate_gauge(22.0 if bool(outcome.get("executed_is_elite", true)) else 14.0)
			_refresh_air_actions()
			runtime.air_combo_used = false
			if animator != null:
				animator.trigger_aura(Color(1.0, 0.32, 0.28, 1.0) if bool(outcome.get("executed_is_elite", true)) else Color(1.0, 0.76, 0.28, 1.0), 0.54)
		elif bool(outcome.get("boss_break_burst", false)):
			# Boss 15-hit non-lethal extra damage burst reward!
			skill_i_cd = maxf(0.0, skill_i_cd - 1.0)
			skill_o_cd = maxf(0.0, skill_o_cd - 1.0)
			add_ultimate_gauge(20.0)
			_refresh_air_actions()
			runtime.air_combo_used = false
			if animator != null:
				animator.trigger_aura(Color(1.0, 0.76, 0.28, 1.0), 0.62)
		var raw_hs := int(outcome.get("attacker_hitstop", hitbox.current_effect.hitstop_frames))
		var eff_hs := SettingsManager.scale_hitstop(raw_hs)
		runtime.hitstop_frames = maxi(runtime.hitstop_frames, eff_hs)
		if bool(outcome.get("poise_broken", false)):
			CombatDirector.trigger_joy_rumble(0.55, 0.90, 0.15)
		elif raw_hs >= 5:
			CombatDirector.trigger_joy_rumble(0.35, 0.55, 0.09)
		else:
			CombatDirector.trigger_joy_rumble(0.16, 0.0, 0.045)
		var spark_pos := (attack_rect.get_center() + enemy.hurtbox.get_world_rect().get_center()) * 0.5
		CombatDirector.record_player_hit(self, enemy, hitbox.current_effect, hitbox.move_id, hitbox.move_label, spark_pos, runtime.facing, outcome)
		if ProgressionManager.has_keystone(&"node_flurry_4") and CombatDirector.combo_count > 0 and CombatDirector.combo_count % 4 == 0 and enemy.state != EnemyController.State.DEAD:
			_trigger_flurry_phantom_echo(enemy)

	# Interactive destructible dojo lantern pillars
	if prop_container != null:
		for p_child: Node in prop_container.get_children():
			if not (p_child is BreakableProp):
				continue
			var prop := p_child as BreakableProp
			if prop.broken or not DepthPlane.rects_hit_25d(attack_rect, depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND):
				continue
			if not CombatDirector.hit_registry.register_hit(
				get_instance_id(),
				hitbox.attack_instance_id,
				hitbox.segment_index,
				prop.get_instance_id()
			):
				continue
			var weight := 2 if (hitbox.current_effect.poise_damage >= 18 or hitbox.current_effect.is_launcher or hitbox.current_effect.is_ground_slam) else 1
			var shattered := prop.take_hit(weight, runtime.facing)
			runtime.hitstop_frames = maxi(runtime.hitstop_frames, SettingsManager.scale_hitstop(3 if shattered else 2))
			if slash_vfx != null and not shattered:
				slash_vfx.spawn_spark_burst(prop.global_position + Vector2(0.0, -54.0), Vector2(float(runtime.facing) * 180.0, -140.0), 10, Color(1.0, 0.84, 0.36), Color(0.72, 0.42, 0.24))


func _resolve_perfect_dodge_sensor() -> void:
	if runtime.perfect_dodge_window_frames <= 0 or enemy_container == null:
		return
	var sensor_rect := Rect2(global_position + _dodge_shape.position - Vector2(56.0, 60.0), Vector2(112.0, 120.0))
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		var threat_rect := Rect2()
		var can_dodge_swing := false
		if enemy.hitbox.active:
			threat_rect = enemy.hitbox.get_world_rect()
			can_dodge_swing = true
		elif enemy.state == EnemyController.State.ATTACK_ACTIVE and enemy is ChapterBoss \
			and (enemy as ChapterBoss).move in [ChapterBoss.Move.MAGMA_PILLARS, ChapterBoss.Move.JUDGEMENT_CUT] \
			and enemy._state_frame <= 4:
			threat_rect = enemy.get_upcoming_attack_rect()
			can_dodge_swing = true
		elif enemy.state == EnemyController.State.ATTACK_TELEGRAPH and not enemy._ranged_shot_queued and enemy._state_frame >= maxi(1, enemy.telegraph_frames - 8):
			threat_rect = enemy.get_upcoming_attack_rect()
			can_dodge_swing = true
		var threat_z := enemy.depth_z if enemy.hitbox.active else enemy.get_upcoming_attack_depth_z()
		var dodge_band := enemy.get_upcoming_attack_z_band()
		if not can_dodge_swing or not DepthPlane.rects_hit_25d(sensor_rect, depth_z, threat_rect, threat_z, dodge_band):
			continue
		var swing_id := enemy.hitbox.attack_instance_id if enemy.hitbox.active else enemy.runtime.active_attack_instance_id
		if not CombatDirector.hit_registry.register_perfect_dodge(enemy.get_instance_id(), swing_id):
			continue
		runtime.perfect_dodge_window_frames = 0
		runtime.invuln_frames = maxi(runtime.invuln_frames, 16)
		_perfect_counter_frames = PERFECT_DODGE_COUNTER_WINDOW
		_perfect_dodge_target = enemy
		state = State.PERFECT_DODGE_WINDOW
		_state_frame = 0
		if afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 1.0, 1.0, 0.95), 0.34, Vector2(-float(runtime.facing) * 70.0, 0.0))
		if animator != null:
			animator.trigger_aura(Color(0.28, 0.96, 1.0), 0.56)
		CombatDirector.trigger_perfect_dodge_slowmo(self, enemy)
		add_ultimate_gauge(18.0)
		_apply_shadow_keystone_dodge_bonus(enemy)
		CombatDirector.trigger_joy_rumble(0.65, 0.18, 0.095)
		return

	# Also allow Perfect Dodge against enemy Projectiles (BowAshigaru arrows & SkyTengu feather darts)!
	if projectile_container != null:
		for p_child: Node in projectile_container.get_children():
			if not (p_child is Projectile):
				continue
			var proj := p_child as Projectile
			if proj.dodged_by_player or not DepthPlane.rects_hit_25d(sensor_rect, depth_z, proj.get_world_rect(), proj.depth_z, DepthPlane.Z_DEFLECT_BAND):
				continue
			trigger_perfect_dodge_from_projectile(proj)
			return


func trigger_perfect_dodge_from_projectile(proj: Projectile) -> void:
	if proj == null or proj.dodged_by_player or runtime.perfect_dodge_window_frames <= 0:
		return
	proj.dodged_by_player = true
	runtime.perfect_dodge_window_frames = 0
	runtime.invuln_frames = maxi(runtime.invuln_frames, 16)
	_perfect_counter_frames = PERFECT_DODGE_COUNTER_WINDOW
	var source: Node = proj.owner_enemy if is_instance_valid(proj.owner_enemy) else proj
	_perfect_dodge_target = source as Node2D if source is Node2D else null
	state = State.PERFECT_DODGE_WINDOW
	_state_frame = 0
	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 1.0, 1.0, 0.95), 0.34, Vector2(-float(runtime.facing) * 70.0, 0.0))
	if animator != null:
		animator.trigger_aura(Color(0.28, 0.96, 1.0), 0.56)
	CombatDirector.trigger_perfect_dodge_slowmo(self, source)
	add_ultimate_gauge(18.0)
	_apply_shadow_keystone_dodge_bonus(source)
	CombatDirector.trigger_joy_rumble(0.65, 0.18, 0.095)


## M1 Thorson Ledge Corner Correction: if player apex grazes within <= 12px below a one-way
## platform top edge and within +/-14px of its outer rim, smoothly lift onto the platform!
func _apply_ledge_corner_correction() -> void:
	if _grounded_25d or _drop_through_frames > 0 or state not in [State.JUMP_RISE, State.AIR_FALL]:
		return
	if not DepthPlane.is_in_platform_z(depth_z):
		return
	if velocity.y < -130.0 or velocity.y > 90.0:
		return
	var plane_y := get_plane_y()
	for plat: Dictionary in active_platforms:
		var px: float = float(plat.get("x", 0.0))
		var py: float = float(plat.get("y", 442.0))
		var half_w: float = float(plat.get("width", 210.0)) * 0.5
		var dy := plane_y - py
		if dy <= 0.0 or dy > 12.0:
			continue
		var left_edge := px - half_w
		var right_edge := px + half_w
		var near_left := global_position.x >= left_edge - 14.0 and global_position.x <= left_edge + 18.0
		var near_right := global_position.x >= right_edge - 18.0 and global_position.x <= right_edge + 14.0
		if near_left or near_right:
			global_position.y = py + depth_z
			if near_left and global_position.x < left_edge + 4.0:
				global_position.x = left_edge + 4.0
			elif near_right and global_position.x > right_edge - 4.0:
				global_position.x = right_edge - 4.0
			velocity.y = 0.0
			_grounded_25d = true
			_corner_snapped_this_frame = true
			return


## M3 Bamboo Spring launch pad interaction: launches player upward to L2 (Vy = -760)
## and refreshes air dash + air combo quotas for vertical chain combos!
func _resolve_bamboo_springs() -> void:
	if prop_container == null or state == State.DEAD:
		return
	var feet_rect := Rect2(global_position + Vector2(-18.0, -24.0), Vector2(36.0, 28.0))
	for p_child: Node in prop_container.get_children():
		if not (p_child is BreakableProp):
			continue
		var prop := p_child as BreakableProp
		if prop.prop_kind != BreakableProp.PropKind.BAMBOO_SPRING or prop.spring_cooldown_frames > 0:
			continue
		if DepthPlane.rects_hit_25d(feet_rect, depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND) and velocity.y >= -60.0:
			if prop.trigger_spring(self):
				velocity.y = -980.0
				runtime.is_grounded = false
				_grounded_25d = false
				_refresh_air_actions()
				runtime.air_combo_used = false
				_coyote_frames = 0
				state = State.JUMP_RISE
				_state_frame = 0
				animator.play(&"Jump", true)
				animator.impulse_squash(0.76, 1.30)
				if slash_vfx != null:
					slash_vfx.spawn_dust_ring(prop.global_position, 1.05)
				return


## Wave 5「踏羽」: stepping onto a settled deflected feather rebounds the player
## (vy=-585, same as enemy-step stomp), refreshes air dash/jump + air combo, and
## grants 6f invulnerability. One-shot per FeatherStep; rising (vy < -60), grounded,
## and wrong-depth passes never consume it.
func _resolve_feather_steps() -> void:
	if feather_step_container == null or state == State.DEAD:
		return
	if runtime.is_grounded or _grounded_25d:
		return
	if velocity.y < -60.0:
		return
	var feet_rect := Rect2(global_position + Vector2(-18.0, -24.0), Vector2(36.0, 28.0))
	for child: Node in feather_step_container.get_children():
		if not (child is FeatherStep):
			continue
		var step := child as FeatherStep
		if step.consumed or step.is_queued_for_deletion():
			continue
		if not DepthPlane.rects_hit_25d(feet_rect, depth_z, step.get_world_rect(), step.depth_z, 42.0):
			continue
		step.consume()
		velocity.y = -585.0
		runtime.is_grounded = false
		_grounded_25d = false
		_refresh_air_actions()
		runtime.air_combo_used = false
		runtime.invuln_frames = maxi(runtime.invuln_frames, 6)
		state = State.JUMP_RISE
		_state_frame = 0
		animator.play(&"Jump", true)
		animator.impulse_squash(0.78, 1.28)
		if slash_vfx != null:
			slash_vfx.spawn_dust_ring(step.global_position, 0.9)
		var boss_node: Node = step.source_boss if is_instance_valid(step.source_boss) else null
		CombatDirector.borrow_moment_triggered.emit(self, boss_node, &"feather_step", step.global_position)
		return


func receive_hit(effect: HitEffectData, attacker_facing: int) -> bool:
	if runtime.invuln_frames > 0 or state == State.DEAD:
		return false
	if iron_armor_timer > 0.0:
		# Warden Boss Relic (镇狱焚灯铃): Super-Armor + 50% damage reduction!
		var reduced := maxi(1, int(ceil(float(effect.damage) * 0.5)))
		runtime.hp = maxi(0, runtime.hp - reduced)
		runtime.invuln_frames = maxi(runtime.invuln_frames, 10)
		animator.trigger_hit_flash(3, Color("ffa65c"))
		CombatDirector.camera_impulse_requested.emit(0.32, 0.02, 0.0, Vector2(float(attacker_facing) * 8.0, 2.0))
		CombatDirector.player_damaged.emit(self, reduced)
		if runtime.hp <= 0:
			_end_current_move()
			state = State.DEAD
			animator.play(&"Death", true)
		return true
	_end_current_move()
	_iaido_charge_frames = 0
	_iaido_charge_ready_fired = false
	_pending_iaido_release = false
	animator.set_charge_glow(0.0)
	runtime.hp = maxi(0, runtime.hp - effect.damage)
	runtime.hitstun_frames = effect.hitstun_frames
	runtime.hitstop_frames = SettingsManager.scale_hitstop(maxi(4, effect.hitstop_frames))
	if runtime.hp > 0:
		runtime.invuln_frames = maxi(runtime.invuln_frames, 22)
	velocity = Vector2(effect.ground_knockback.x * float(attacker_facing), effect.ground_knockback.y)
	animator.trigger_hit_flash(maxi(3, effect.hit_flash_frames), Color(1.0, 0.28, 0.30, 1.0))
	animator.impulse_squash(0.80, 1.22)
	CombatDirector.camera_impulse_requested.emit(0.56, 0.04, 0.0, Vector2(float(attacker_facing) * 14.0, 4.0))
	CombatDirector.trigger_joy_rumble(0.45, 0.72, 0.11)
	CombatDirector.reset_combo()
	CombatDirector.player_damaged.emit(self, effect.damage)

	if runtime.hp <= 0:
		state = State.DEAD
		animator.play(&"Death", true)
	else:
		state = State.HURT
		animator.play(&"TakeHit", true)
	return true


## Neutral oil / enemy boss-fire tick: damages HP only, never hitstuns, knocks back or interrupts a move.
## Respects existing invulnerability and death state so dashes and finishing beats stay fair.
func apply_burn_damage(amount: int, source_allegiance: int = HazardZone.Allegiance.NEUTRAL) -> bool:
	if amount <= 0 or state == State.DEAD or runtime.hp <= 0 or runtime.invuln_frames > 0:
		return false
	if hurtbox != null and not hurtbox.monitorable:
		return false
	runtime.hp = maxi(0, runtime.hp - amount)
	if source_allegiance == HazardZone.Allegiance.ENEMY:
		burn_ticks_taken_enemy += 1
	else:
		burn_ticks_taken_neutral += 1
	if animator != null:
		animator.trigger_hit_flash(2, Color(1.0, 0.58, 0.22, 1.0))
	CombatDirector.player_burn_damaged.emit(self, amount, source_allegiance)
	CombatDirector.player_damaged.emit(self, amount)
	if runtime.hp <= 0:
		_end_current_move()
		state = State.DEAD
		if animator != null:
			animator.play(&"Death", true)
	return true


func _draw() -> void:
	if not CombatDirector.show_hitboxes:
		return
	var body_rect := Rect2(Vector2(-18.0, -96.0), Vector2(36.0, 96.0))
	draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.14), true)
	draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.85), false, 1.5)
	if runtime.perfect_dodge_window_frames > 0:
		var d_rect := Rect2(Vector2(-56.0, -115.0), Vector2(112.0, 120.0))
		draw_rect(d_rect, Color(0.20, 0.95, 1.0, 0.18), true)
		draw_rect(d_rect, Color(0.20, 0.95, 1.0, 0.95), false, 2.0)
