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
const DASH_INVULN_FRAMES := 10
const DASH_PERFECT_WINDOW_FRAMES := 8
const PERFECT_DODGE_COUNTER_WINDOW := 18
const COYOTE_MAX_FRAMES := 6
const IAIDO_CHARGE_THRESHOLD := 18
const IAIDO_COMBO_CHARGE_THRESHOLD := 12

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
var skill_i_max_cd: float = 3.5
var skill_o_max_cd: float = 5.0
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
var _hold_heavy_frames: int = 0
var _iaido_charge_frames: int = 0
var _iaido_charge_ready_fired: bool = false
var _pending_iaido_release: bool = false
var _prev_move_dir_x: int = 0
var _hit_shake_sign: float = 1.0
var _dash_start_x: float = 0.0
var _dash_exposed_ids: Dictionary = {}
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
var active_platforms: Array[Dictionary] = [
	{"x": -340.0, "y": 442.0, "width": 210.0},
	{"x": 340.0, "y": 442.0, "width": 210.0},
]
var arena_half_width: float = ArenaGridOverlay.ARENA_HALF_WIDTH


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


func reset_to_spawn(spawn_pos: Vector2) -> void:
	controls_locked = false
	global_position = spawn_pos
	velocity = Vector2.ZERO
	runtime.reset(100, 0, 1)
	state = State.IDLE
	current_move = null
	move_frame = 0
	_state_frame = 0
	_coyote_frames = 0
	_dash_cooldown_frames = 0
	skill_i_cd = 0.0
	skill_o_cd = 0.0
	_last_skill_slot = &""
	_drop_through_frames = 0
	_double_jump_spin_frames = 0
	_fall_peak_vy = 0.0
	_run_dust_frames = 0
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
		scarf_trail.reset_at(spawn_pos + Vector2(-7.0, -76.0))
	reset_physics_interpolation()


func inject_test_input(action: StringName, dir: Vector2i = Vector2i.ZERO, move_x: float = 0.0, hold_heavy: bool = false) -> void:
	_test_move_x = move_x
	_test_aim_dir = dir
	_test_hold_heavy = hold_heavy
	if action != &"":
		input_buffer.push_action(action, dir, CombatDirector.physics_frame)


func set_test_axes(move_x: float, dir: Vector2i = Vector2i.ZERO, hold_heavy: bool = false) -> void:
	_test_move_x = move_x
	_test_aim_dir = dir
	_test_hold_heavy = hold_heavy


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
	var dir_snap := _test_aim_dir
	var holding_heavy := _test_hold_heavy

	if read_live_input:
		move_vec = Input.get_vector("move_left", "move_right", "aim_up", "aim_down", 0.18)
		dir_snap = Vector2i(
			1 if move_vec.x > 0.25 else (-1 if move_vec.x < -0.25 else 0),
			1 if move_vec.y > 0.35 else (-1 if move_vec.y < -0.35 else 0)
		)
		holding_heavy = Input.is_action_pressed("attack_heavy")
		# The mouse button or gamepad A/B that dismisses a menu also maps to combat.
		if not ignore_menu_press:
			input_buffer.sample_live_input(CombatDirector.physics_frame, dir_snap)
		ignore_menu_press = false

	var heavy_just_released := _prev_holding_heavy and not holding_heavy and not controls_locked
	_prev_holding_heavy = holding_heavy
	if holding_heavy:
		_hold_heavy_frames += 1
	else:
		_hold_heavy_frames = 0

	# Hitstop freeze — keeps InputBuffer & Hold-K charging alive in real time so multi-hit hitstop never slows charge!
	if runtime.hitstop_frames > 0:
		if holding_heavy and runtime.is_grounded and not (current_move != null and current_move.move_id == &"ground_iaido_hold_y"):
			_iaido_charge_frames += 1
			var hs_ratio := clampf(float(_iaido_charge_frames - 3) / float(maxi(1, IAIDO_COMBO_CHARGE_THRESHOLD - 3)), 0.0, 1.0)
			if animator != null:
				animator.set_charge_glow(hs_ratio)
			if _iaido_charge_frames >= IAIDO_COMBO_CHARGE_THRESHOLD and not _iaido_charge_ready_fired:
				_iaido_charge_ready_fired = true
				CombatDirector.charge_ready.emit(self, global_position + Vector2(0.0, -52.0))
				if slash_vfx != null:
					slash_vfx.spawn_charge_pulse(global_position + Vector2(0.0, -52.0), true)
		if heavy_just_released and (_iaido_charge_ready_fired or _iaido_charge_frames >= IAIDO_COMBO_CHARGE_THRESHOLD):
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

	# Variable jump height on early button release (live input only so tests stay deterministic)
	if read_live_input and state == State.JUMP_RISE and velocity.y < -220.0 and Input.is_action_just_released("jump"):
		velocity.y *= 0.58

	if not runtime.is_grounded:
		_fall_peak_vy = maxf(_fall_peak_vy, velocity.y)

	_state_frame += 1
	match state:
		State.IDLE, State.RUN, State.JUMP_RISE, State.AIR_FALL:
			_tick_locomotion(delta, move_vec)
		State.ATTACK_STARTUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY, State.FLASH_COUNTER:
			_tick_attack(delta, move_vec, holding_heavy)
		State.DASH:
			_tick_dash(delta)
		State.PERFECT_DODGE_WINDOW:
			_tick_perfect_dodge_window(delta, move_vec)
		State.HURT:
			_tick_hurt(delta)
		State.DEAD:
			velocity.x = move_toward(velocity.x, 0.0, GROUND_ACCEL * delta)
			velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)

	move_and_slide()
	_apply_ledge_corner_correction()
	var now_grounded := is_on_floor() or _corner_snapped_this_frame
	_corner_snapped_this_frame = false
	if now_grounded:
		if not runtime.is_grounded:
			var impact_t := clampf((_fall_peak_vy - 180.0) / 720.0, 0.0, 1.0)
			_fall_peak_vy = 0.0
			_double_jump_spin_frames = 0
			runtime.on_landed()
			animator.impulse_squash(lerpf(1.16, 1.36, impact_t), lerpf(0.86, 0.68, impact_t))
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, lerpf(0.45, 1.25, impact_t))
			if current_move != null and current_move.sustain_until_land:
				_enter_attack_recovery_after_land()
		_coyote_frames = COYOTE_MAX_FRAMES
	else:
		runtime.is_grounded = false
		if _coyote_frames > 0:
			_coyote_frames -= 1

	_resolve_active_hitbox()
	_resolve_perfect_dodge_sensor()
	_resolve_bamboo_springs()
	_sync_scarf_state()

	input_buffer.tick(false)
	if animator != null:
		animator.tick_visual(delta, false)
	queue_redraw()


func _update_iaido_charge(holding_heavy: bool, heavy_just_released: bool) -> void:
	# Allow continuous Hold-K charging seamlessly across IDLE, RUN, and ANY grounded attack!
	# Mid-combo charging accelerates to 12 frames (0.20s) so JJ+HoldK+TapK and JJJ+HoldK feel razor-snappy.
	var already_iaido := current_move != null and current_move.move_id == &"ground_iaido_hold_y"
	var in_attack := state in [State.ATTACK_STARTUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY]
	var can_charge := runtime.is_grounded and not already_iaido and state in [
		State.IDLE, State.RUN, State.ATTACK_STARTUP, State.ATTACK_ACTIVE, State.ATTACK_RECOVERY
	]
	var threshold := IAIDO_COMBO_CHARGE_THRESHOLD if in_attack else IAIDO_CHARGE_THRESHOLD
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
	elif _iaido_charge_frames >= IAIDO_CHARGE_THRESHOLD or (current_move != null and current_move.category == MoveData.MoveCategory.CHARGED_IAIDO):
		scarf_trail.accent_mode = &"charge"
	elif CombatDirector.combo_count >= 16:
		scarf_trail.accent_mode = &"flow_ss"
	elif CombatDirector.combo_count >= 11:
		scarf_trail.accent_mode = &"flow_s"
	else:
		scarf_trail.accent_mode = &"normal"


func _tick_locomotion(delta: float, move_vec: Vector2) -> void:
	var new_dir_x := 1 if move_vec.x > 0.15 else (-1 if move_vec.x < -0.15 else 0)
	if new_dir_x != 0:
		if runtime.is_grounded and _prev_move_dir_x != 0 and new_dir_x != _prev_move_dir_x and absf(velocity.x) > 180.0:
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, 0.45)
			animator.impulse_squash(1.16, 0.88)
		runtime.facing = new_dir_x
		animator.set_facing(runtime.facing)
	_prev_move_dir_x = new_dir_x

	# Priority: Dash > Ready I/O Active Skill > Jump / Enemy Step > Heavy > Light
	var loco_actions: Array[StringName] = [&"dash"]
	if skill_i_cd <= 0.0:
		loco_actions.append(&"skill_i")
	if skill_o_cd <= 0.0:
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
			_start_dash(buffered.direction_snapshot.x)
			return
		if buffered.action == &"jump":
			if not runtime.is_grounded and _try_enemy_step_stomp():
				input_buffer.consume_entry(buffered)
				return
			if runtime.is_grounded and buffered.direction_snapshot.y > 0 and global_position.y < CombatArena.FLOOR_Y - 24.0:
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

	var accel := GROUND_ACCEL if runtime.is_grounded else AIR_ACCEL
	var target_vx := move_vec.x * RUN_SPEED
	velocity.x = move_toward(velocity.x, target_vx, accel * delta)
	if not runtime.is_grounded:
		var fast_fall := velocity.y > 0.0 and move_vec.y > 0.35
		var air_g := GRAVITY * (1.42 if fast_fall else 1.0)
		velocity.y = minf(velocity.y + air_g * delta, MAX_FALL_SPEED)
		state = State.JUMP_RISE if velocity.y < 0.0 else State.AIR_FALL
		animator.play(&"Jump" if state == State.JUMP_RISE else &"Fall")
		if _double_jump_spin_frames > 0:
			_double_jump_spin_frames -= 1
			var spin_t := 1.0 - float(_double_jump_spin_frames) / 14.0
			animator.set_spin_angle(spin_t * TAU * float(runtime.facing))
			if _double_jump_spin_frames == 0:
				animator.reset_transform_scale(runtime.facing)
		else:
			animator.set_lean_angle(clampf(velocity.x / 1800.0, -0.16, 0.16) + (0.14 * float(runtime.facing) if fast_fall else 0.0))
	else:
		velocity.y = 0.0
		_double_jump_spin_frames = 0
		if absf(move_vec.x) > 0.15:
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


func _tick_attack(delta: float, move_vec: Vector2, holding_heavy: bool) -> void:
	if current_move == null:
		_return_to_locomotion()
		return

	# Priority 1: Dash Cancel (normal cancel window, instant hit-confirm escape, or 4f startup feint-cancel into Perfect Dodge!)
	var can_dash_cancel := _can_dash() and (
		(current_move.dash_cancel_start >= 0 and move_frame >= current_move.dash_cancel_start)
		or _move_hit_confirmed
		or (move_frame <= 4 and current_move.category != MoveData.MoveCategory.FLASH_COUNTER)
	)
	if can_dash_cancel and input_buffer.has_action(&"dash"):
		var dash_entry := input_buffer.consume_action(&"dash")
		_end_current_move()
		if not runtime.is_grounded and _try_air_blink_chase():
			return
		_start_dash(dash_entry.direction_snapshot.x)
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
				var dy := nearest.global_position.y - global_position.y
				magnet_y = clampf(magnet_y + dy * 2.2, -260.0, 90.0)
				if dx > 62.0:
					lunge_x = maxf(lunge_x, minf(dx * 2.8, 280.0))
		velocity.x = lunge_x * float(runtime.facing)
		if absf(magnet_y) > 0.01:
			velocity.y = magnet_y
			if magnet_y < 0.0:
				runtime.is_grounded = false

	# Friction & gravity during attack (AIR_SLAM hangs overhead during anticipation before plunging)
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

	velocity.x = float(_dash_dir) * DASH_SPEED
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
				if not prop.broken and prop.prop_kind == BreakableProp.PropKind.SHOJI_SCREEN and dash_rect.intersects(prop.get_world_rect()):
					prop.take_hit(1, _dash_dir)

	# Path 3 Rapid Poise-Break: dashing THROUGH an enemy exposes their back for 45f (2.0x poise damage!)
	if enemy_container != null:
		for child: Node in enemy_container.get_children():
			if not (child is EnemyController):
				continue
			var enemy := child as EnemyController
			if enemy.state == EnemyController.State.DEAD or _dash_exposed_ids.has(enemy.get_instance_id()):
				continue
			var crossed := (_dash_dir > 0 and _dash_start_x < enemy.global_position.x and global_position.x >= enemy.global_position.x + 12.0) \
				or (_dash_dir < 0 and _dash_start_x > enemy.global_position.x and global_position.x <= enemy.global_position.x - 12.0)
			if crossed and absf(global_position.y - enemy.global_position.y) <= 110.0:
				_dash_exposed_ids[enemy.get_instance_id()] = true
				enemy.mark_back_exposed(45)

	if _state_frame >= DASH_TOTAL_FRAMES:
		velocity.x *= 0.35
		animator.reset_transform_scale(runtime.facing)
		_return_to_locomotion()


func _tick_perfect_dodge_window(delta: float, move_vec: Vector2) -> void:
	velocity.x = move_toward(velocity.x, move_vec.x * 240.0, 1800.0 * delta)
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
		if _perfect_dodge_target != null and is_instance_valid(_perfect_dodge_target):
			var dx := _perfect_dodge_target.global_position.x - global_position.x
			if absf(dx) > 6.0:
				runtime.facing = 1 if dx >= 0.0 else -1
				animator.set_facing(runtime.facing)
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
	if entry.direction_snapshot.x != 0:
		runtime.facing = entry.direction_snapshot.x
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
	if current_move.move_id == &"skill_meteor_drop":
		_trigger_meteor_land_shockwave()
	move_frame = current_move.startup_frames + current_move.active_frames
	hitbox.deactivate()
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 1.35)


func _try_cast_buffered_skill(is_cancel: bool) -> bool:
	var ready_actions: Array[StringName] = []
	if skill_i_cd <= 0.0:
		ready_actions.append(&"skill_i")
	if skill_o_cd <= 0.0:
		ready_actions.append(&"skill_o")
	if ready_actions.is_empty():
		return false
	var entry := input_buffer.peek_highest_priority(ready_actions)
	if entry == null:
		return false
	var slot: StringName = &"i" if entry.action == &"skill_i" else &"o"
	var skill_id := CustomComboManager.get_skill_for_slot(slot)
	if not moves.has(skill_id):
		return false

	# Check I <-> O Skill Chain Synergy (canceling one skill into the other refunds 0.6s CD!)
	var is_synergy := is_cancel and current_move != null and current_move.category == MoveData.MoveCategory.ACTIVE_SKILL and _last_skill_slot != &"" and _last_skill_slot != slot
	if is_synergy:
		if _last_skill_slot == &"i":
			skill_i_cd = maxf(0.0, skill_i_cd - 0.6)
		else:
			skill_o_cd = maxf(0.0, skill_o_cd - 0.6)

	input_buffer.consume_entry(entry)
	if entry.direction_snapshot.x != 0:
		runtime.facing = entry.direction_snapshot.x
		animator.set_facing(runtime.facing)

	var meta := CustomComboManager.get_skill_meta(skill_id)
	var cd_val := float(meta.get("cd", 4.0))
	if slot == &"i":
		skill_i_max_cd = cd_val
		skill_i_cd = cd_val
	else:
		skill_o_max_cd = cd_val
		skill_o_cd = cd_val

	if current_move != null:
		_end_current_move()
	_last_skill_slot = slot
	_execute_skill_special_onset(skill_id)
	_start_move(skill_id)
	var sk_col: Color = meta.get("color", Color.CYAN)
	if animator != null:
		animator.trigger_aura(sk_col, 0.45)
	if afterimage_pool != null and animator != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(sk_col.r, sk_col.g, sk_col.b, 0.88), 0.24, Vector2(-float(runtime.facing) * 85.0, 0.0))
	CombatDirector.skill_casted.emit(self, slot, skill_id, is_synergy)
	return true


func _execute_skill_special_onset(skill_id: StringName) -> void:
	match skill_id:
		&"skill_moon_vortex":
			# Magnetic 260px vacuum pulling nearby enemies straight into the cyclone!
			if enemy_container != null:
				var pull_center := global_position + Vector2(float(runtime.facing) * 56.0, 0.0)
				for child: Node in enemy_container.get_children():
					if not (child is EnemyController):
						continue
					var e := child as EnemyController
					if e.state == EnemyController.State.DEAD:
						continue
					if e.global_position.distance_to(global_position) <= 265.0:
						e.global_position.x = lerpf(e.global_position.x, pull_center.x, 0.55)
						e.reset_physics_interpolation()
		&"skill_blade_tempest":
			# Defensive gale heals +15 HP and refreshes mid-air mobility!
			var before_hp := runtime.hp
			runtime.hp = mini(runtime.max_hp, runtime.hp + 15)
			var healed := runtime.hp - before_hp
			runtime.air_dash_remaining = 1
			runtime.air_jumps_remaining = 1
			runtime.air_combo_used = false
			if healed > 0:
				CombatDirector.player_healed.emit(healed, global_position + Vector2(0.0, -56.0))
		&"skill_meteor_drop":
			# Leap high if grounded so the player arcs up and slams straight down!
			if runtime.is_grounded:
				global_position.y -= 18.0
				velocity.y = -470.0
				runtime.is_grounded = false


func _trigger_meteor_land_shockwave() -> void:
	CombatDirector.slam_impacted.emit(self, global_position)
	CombatDirector.camera_impulse_requested.emit(0.76, 0.06, 0.0, Vector2(0.0, 18.0))
	if enemy_container == null:
		return
	var aoe_eff := HitEffectData.new()
	aoe_eff.damage = 22
	aoe_eff.poise_damage = 36
	aoe_eff.hitstun_frames = 24
	aoe_eff.hitstop_frames = 4
	aoe_eff.is_launcher = true
	aoe_eff.launch_velocity = Vector2(90.0, -440.0)
	aoe_eff.ground_knockback = Vector2(180.0, -320.0)
	aoe_eff.air_knockback = Vector2(160.0, -360.0)
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var e := child as EnemyController
		if e.state == EnemyController.State.DEAD:
			continue
		if absf(e.global_position.x - global_position.x) <= 220.0 and absf(e.global_position.y - global_position.y) <= 130.0:
			var dir := 1 if e.global_position.x >= global_position.x else -1
			var out := e.receive_hit(aoe_eff, dir, &"skill_meteor_drop", global_position)
			if not bool(out.get("ignored", false)):
				CombatDirector.record_player_hit(self, e, aoe_eff, &"skill_meteor_drop", "天降·陨星震波", e.global_position + Vector2(0.0, -48.0), dir, out)


func _can_jump() -> bool:
	return runtime.is_grounded or _coyote_frames > 0


func _start_jump() -> void:
	velocity.y = JUMP_VELOCITY
	runtime.is_grounded = false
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
	_coyote_frames = 0
	state = State.AIR_FALL
	_state_frame = 0
	animator.play(&"Fall", true)
	animator.impulse_squash(0.88, 1.16)


func _start_launch_chase() -> void:
	velocity.y = LAUNCH_CHASE_VELOCITY
	velocity.x = float(runtime.facing) * 155.0
	runtime.is_grounded = false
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


func _can_dash() -> bool:
	if _dash_cooldown_frames > 0:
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
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		var dx := absf(enemy.global_position.x - global_position.x)
		var dy := enemy.global_position.y - global_position.y # positive when player is above enemy feet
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

			velocity.y = -585.0
			runtime.is_grounded = false
			runtime.air_dash_remaining = 1
			runtime.air_jumps_remaining = 1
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
			or (enemy.archetype == EnemyController.Archetype.BOW_ASHIGARU and enemy.global_position.y < CombatArena.FLOOR_Y - 40.0)
		if not chaseable:
			continue
		var d := global_position.distance_to(enemy.global_position)
		if d > 86.0 and d < best_dist:
			best_dist = d
			best = enemy
	if best == null:
		return false

	var from_pos := global_position
	var side := -1 if best.global_position.x >= from_pos.x else 1
	var target_x := clampf(best.global_position.x + float(side) * 58.0, -arena_half_width + 36.0, arena_half_width - 36.0)
	var target_y := minf(best.global_position.y, CombatArena.FLOOR_Y - 12.0)

	runtime.air_dash_remaining = maxi(0, runtime.air_dash_remaining - 1)
	runtime.air_combo_used = false
	runtime.facing = -side
	animator.set_facing(runtime.facing)
	runtime.invuln_frames = maxi(runtime.invuln_frames, 8)
	_dash_cooldown_frames = 14

	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.32, 0.96, 1.0, 0.90), 0.26)
	if weapon_trail != null:
		weapon_trail.break_chain()
	global_position = Vector2(target_x, target_y)
	velocity = Vector2(float(runtime.facing) * 90.0, -140.0)
	reset_physics_interpolation()
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	animator.impulse_squash(1.24, 0.82)
	CombatDirector.blink_chased.emit(self, from_pos, global_position)
	return true


func _start_dash(input_dir_x: int) -> void:
	if not runtime.is_grounded:
		runtime.air_dash_remaining = maxi(0, runtime.air_dash_remaining - 1)
	if input_dir_x != 0:
		runtime.facing = input_dir_x
		animator.set_facing(runtime.facing)
	_dash_dir = runtime.facing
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
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.24, 0.96, 1.0, 0.80), 0.22)
	if runtime.is_grounded and slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 0.65)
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
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var e := child as EnemyController
		if e.state == EnemyController.State.DEAD:
			continue
		var dx := (e.global_position.x - global_position.x) * float(runtime.facing)
		var dy := absf(e.global_position.y - global_position.y)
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
	if not clash_rect.intersects(enemy_rect):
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
	runtime.hitstop_frames = maxi(runtime.hitstop_frames, 7)
	skill_i_cd = maxf(0.0, skill_i_cd - 0.8)
	skill_o_cd = maxf(0.0, skill_o_cd - 0.8)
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
	if not hitbox.get_world_rect().grow(12.0).intersects(proj.get_world_rect()):
		return false
	if not proj.deflect_by_player(self):
		return false
	runtime.invuln_frames = maxi(runtime.invuln_frames, 10)
	runtime.hitstop_frames = maxi(runtime.hitstop_frames, 4)
	skill_i_cd = maxf(0.0, skill_i_cd - 0.5)
	skill_o_cd = maxf(0.0, skill_o_cd - 0.5)
	if animator != null:
		animator.trigger_aura(Color(0.32, 0.96, 1.0), 0.34)
	CombatDirector.projectile_deflected.emit(self, proj, proj.global_position)
	CombatDirector.camera_impulse_requested.emit(0.34, 0.04, 0.0, Vector2(float(runtime.facing) * 10.0, 0.0))
	CombatDirector.trigger_joy_rumble(0.32, 0.48, 0.07)
	return true


func _resolve_active_hitbox() -> void:
	if not hitbox.active or hitbox.current_effect == null or enemy_container == null:
		return
	var attack_rect := hitbox.get_world_rect()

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
		if not attack_rect.intersects(enemy.hurtbox.get_world_rect()):
			continue
		if not CombatDirector.hit_registry.register_hit(
			get_instance_id(),
			hitbox.attack_instance_id,
			hitbox.segment_index,
			enemy.get_instance_id()
		):
			continue

		var outcome: Dictionary = enemy.receive_hit(hitbox.current_effect, runtime.facing, hitbox.move_id, global_position)
		if bool(outcome.get("ignored", false)):
			continue
		if not bool(outcome.get("armor_held", false)) or current_move == null or current_move.category != MoveData.MoveCategory.GROUND_LIGHT:
			_move_hit_confirmed = true
		if bool(outcome.get("launched", false)):
			_move_launched_target = true
		if bool(outcome.get("poise_broken", false)):
			# Rapid poise-break reward: refresh air-dash & unlock instant launcher follow-up!
			runtime.air_dash_remaining = 1
			runtime.air_jumps_remaining = 1
			runtime.air_combo_used = false
		if bool(outcome.get("elite_executed", false)):
			# Poise-Break Execution KO reward (6-hit Elite / 3-hit Mob): CD refund + aerial reset + aura!
			var cd_refund := 1.2 if bool(outcome.get("executed_is_elite", true)) else 0.6
			skill_i_cd = maxf(0.0, skill_i_cd - cd_refund)
			skill_o_cd = maxf(0.0, skill_o_cd - cd_refund)
			runtime.air_dash_remaining = 1
			runtime.air_jumps_remaining = 1
			runtime.air_combo_used = false
			if animator != null:
				animator.trigger_aura(Color(1.0, 0.32, 0.28, 1.0) if bool(outcome.get("executed_is_elite", true)) else Color(1.0, 0.76, 0.28, 1.0), 0.54)
		var eff_hs := int(outcome.get("attacker_hitstop", hitbox.current_effect.hitstop_frames))
		runtime.hitstop_frames = maxi(runtime.hitstop_frames, eff_hs)
		if bool(outcome.get("poise_broken", false)):
			CombatDirector.trigger_joy_rumble(0.55, 0.90, 0.15)
		elif eff_hs >= 5:
			CombatDirector.trigger_joy_rumble(0.35, 0.55, 0.09)
		else:
			CombatDirector.trigger_joy_rumble(0.16, 0.0, 0.045)
		var spark_pos := (attack_rect.get_center() + enemy.hurtbox.get_world_rect().get_center()) * 0.5
		CombatDirector.record_player_hit(self, enemy, hitbox.current_effect, hitbox.move_id, hitbox.move_label, spark_pos, runtime.facing, outcome)

	# Interactive destructible dojo lantern pillars
	if prop_container != null:
		for p_child: Node in prop_container.get_children():
			if not (p_child is BreakableProp):
				continue
			var prop := p_child as BreakableProp
			if prop.broken or not attack_rect.intersects(prop.get_world_rect()):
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
			runtime.hitstop_frames = maxi(runtime.hitstop_frames, 3 if shattered else 2)
			if slash_vfx != null and not shattered:
				slash_vfx.spawn_spark_burst(prop.global_position + Vector2(0.0, -54.0), Vector2(float(runtime.facing) * 180.0, -140.0), 10, Color(1.0, 0.84, 0.36), Color(0.72, 0.42, 0.24))


func _resolve_perfect_dodge_sensor() -> void:
	if runtime.perfect_dodge_window_frames <= 0 or enemy_container == null:
		return
	var sensor_rect := Rect2(global_position + _dodge_shape.position - Vector2(44.0, 56.0), Vector2(88.0, 112.0))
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
		elif enemy.state == EnemyController.State.ATTACK_TELEGRAPH and not enemy._ranged_shot_queued and enemy._state_frame >= maxi(1, enemy.telegraph_frames - 4):
			threat_rect = enemy.get_upcoming_attack_rect()
			can_dodge_swing = true
		if not can_dodge_swing or not sensor_rect.intersects(threat_rect):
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
		CombatDirector.trigger_joy_rumble(0.65, 0.18, 0.095)
		return

	# Also allow Perfect Dodge against enemy Projectiles (BowAshigaru arrows & SkyTengu feather darts)!
	if projectile_container != null:
		for p_child: Node in projectile_container.get_children():
			if not (p_child is Projectile):
				continue
			var proj := p_child as Projectile
			if proj.dodged_by_player or not sensor_rect.intersects(proj.get_world_rect()):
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
	CombatDirector.trigger_joy_rumble(0.65, 0.18, 0.095)


## M1 Thorson Ledge Corner Correction: if player apex grazes within <= 12px below a one-way
## platform top edge and within +/-14px of its outer rim, smoothly lift onto the platform!
func _apply_ledge_corner_correction() -> void:
	if is_on_floor() or _drop_through_frames > 0 or state not in [State.JUMP_RISE, State.AIR_FALL]:
		return
	if velocity.y < -130.0 or velocity.y > 90.0:
		return
	for plat: Dictionary in active_platforms:
		var px: float = float(plat.get("x", 0.0))
		var py: float = float(plat.get("y", 442.0))
		var half_w: float = float(plat.get("width", 210.0)) * 0.5
		var dy := global_position.y - py
		if dy <= 0.0 or dy > 12.0:
			continue
		var left_edge := px - half_w
		var right_edge := px + half_w
		var near_left := global_position.x >= left_edge - 14.0 and global_position.x <= left_edge + 18.0
		var near_right := global_position.x >= right_edge - 18.0 and global_position.x <= right_edge + 14.0
		if near_left or near_right:
			global_position.y = py
			if near_left and global_position.x < left_edge + 4.0:
				global_position.x = left_edge + 4.0
			elif near_right and global_position.x > right_edge - 4.0:
				global_position.x = right_edge - 4.0
			velocity.y = 0.0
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
		if feet_rect.intersects(prop.get_world_rect()) and velocity.y >= -60.0:
			if prop.trigger_spring(self):
				velocity.y = -980.0
				runtime.is_grounded = false
				runtime.air_dash_remaining = 1
				runtime.air_jumps_remaining = 1
				runtime.air_combo_used = false
				_coyote_frames = 0
				state = State.JUMP_RISE
				_state_frame = 0
				animator.play(&"Jump", true)
				animator.impulse_squash(0.76, 1.30)
				if slash_vfx != null:
					slash_vfx.spawn_dust_ring(prop.global_position, 1.05)
				return


func receive_hit(effect: HitEffectData, attacker_facing: int) -> bool:
	if runtime.invuln_frames > 0 or state == State.DEAD:
		return false
	_end_current_move()
	_iaido_charge_frames = 0
	_iaido_charge_ready_fired = false
	_pending_iaido_release = false
	animator.set_charge_glow(0.0)
	runtime.hp = maxi(0, runtime.hp - effect.damage)
	runtime.hitstun_frames = effect.hitstun_frames
	runtime.hitstop_frames = effect.hitstop_frames
	velocity = Vector2(effect.ground_knockback.x * float(attacker_facing), effect.ground_knockback.y)
	animator.trigger_hit_flash(effect.hit_flash_frames, Color(1.0, 0.35, 0.35, 1.0))
	animator.impulse_squash(0.84, 1.18)
	CombatDirector.reset_combo()
	CombatDirector.player_damaged.emit(self, effect.damage)

	if runtime.hp <= 0:
		state = State.DEAD
		animator.play(&"Death", true)
	else:
		state = State.HURT
		animator.play(&"TakeHit", true)
	return true


func _draw() -> void:
	if not CombatDirector.show_hitboxes:
		return
	var body_rect := Rect2(Vector2(-18.0, -96.0), Vector2(36.0, 96.0))
	draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.14), true)
	draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.85), false, 1.5)
	if runtime.perfect_dodge_window_frames > 0:
		var d_rect := Rect2(Vector2(-39.0, -110.0), Vector2(78.0, 110.0))
		draw_rect(d_rect, Color(0.20, 0.95, 1.0, 0.18), true)
		draw_rect(d_rect, Color(0.20, 0.95, 1.0, 0.95), false, 2.0)
