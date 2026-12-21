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
const RUN_SPEED := 360.0
const GROUND_ACCEL := 2600.0
const AIR_ACCEL := 1800.0
const JUMP_VELOCITY := -610.0
const LAUNCH_CHASE_VELOCITY := -620.0
const DASH_SPEED := 780.0
const DASH_TOTAL_FRAMES := 12
const DASH_INVULN_FRAMES := 8
const DASH_PERFECT_WINDOW_FRAMES := 6
const PERFECT_DODGE_COUNTER_WINDOW := 12
const COYOTE_MAX_FRAMES := 6

const PLAYER_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 4, "fps": 9.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 14.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 4, "fps": 18.0, "loop": false},
	&"Attack2": {"file": "Attack2.png", "frames": 4, "fps": 18.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 7, "fps": 10.0, "loop": false},
}

var state: State = State.IDLE
var runtime: CombatantRuntimeState = CombatantRuntimeState.new()
var moves: Dictionary = {}
var combo_graph: ComboGraphData

var current_move: MoveData = null
var move_frame: int = 0
var _move_hit_confirmed: bool = false
var _move_launched_target: bool = false
var _segment_vfx_fired: Dictionary = {}

var _state_frame: int = 0
var _coyote_frames: int = 0
var _dash_cooldown_frames: int = 0
var _perfect_counter_frames: int = 0
var _dash_dir: int = 1
var _hold_heavy_frames: int = 0
var _hit_shake_sign: float = 1.0

# Headless/test injection overrides
var test_mode: bool = false
var _test_move_x: float = 0.0
var _test_aim_dir: Vector2i = Vector2i.ZERO
var _test_hold_heavy: bool = false

var animator: SpriteSheetAnimator
var input_buffer: InputBuffer
var hitbox: Hitbox
var hurtbox: Hurtbox
var dodge_sensor: Area2D
var _dodge_shape: CollisionShape2D
var _body_shape: CollisionShape2D

var slash_vfx: SlashVfx = null
var afterimage_pool: AfterimagePool = null
var enemy_container: Node = null


func _ready() -> void:
	collision_layer = 1 << 1 # Layer 2: PlayerBody
	collision_mask = 1 << 0  # Layer 1: WorldStatic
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
	# Martial Hero 2 faces left in source sheet (-1); scale 2.0 -> 108px height, feet at y=0.
	animator.setup_sprite_set("res://assets/sprites/player_ninja", PLAYER_ANIMS, -1, 2.0, 28.0)
	animator.set_facing(runtime.facing)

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
	d_rect.size = Vector2(76.0, 108.0)
	_dodge_shape.shape = d_rect
	_dodge_shape.position = Vector2(0.0, -54.0)
	_dodge_shape.disabled = true
	dodge_sensor.add_child(_dodge_shape)
	add_child(dodge_sensor)

	CombatDirector.debug_flags_changed.connect(queue_redraw)


func get_facing() -> int:
	return runtime.facing


func get_state_name() -> String:
	return State.keys()[state]


func reset_to_spawn(spawn_pos: Vector2) -> void:
	global_position = spawn_pos
	velocity = Vector2.ZERO
	runtime.reset(100, 0, 1)
	state = State.IDLE
	current_move = null
	move_frame = 0
	_state_frame = 0
	_coyote_frames = 0
	_dash_cooldown_frames = 0
	_perfect_counter_frames = 0
	_move_hit_confirmed = false
	_move_launched_target = false
	_segment_vfx_fired.clear()
	if input_buffer != null:
		input_buffer.clear()
	if hitbox != null:
		hitbox.deactivate()
	if hurtbox != null:
		hurtbox.set_vulnerable(true)
	_set_dodge_sensor_enabled(false)
	if animator != null:
		animator.set_facing(runtime.facing)
		animator.reset_transform_scale(runtime.facing)
		animator.play(&"Idle", true)
	# Godot 4 2D physics interpolation rule: clear history immediately after warp/reset.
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


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return
	step_combat_tick(delta, not test_mode)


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
		input_buffer.sample_live_input(CombatDirector.physics_frame, dir_snap)

	if holding_heavy:
		_hold_heavy_frames += 1
	else:
		_hold_heavy_frames = 0

	# Step 2: Hitstop freeze — keeps InputBuffer alive without decrementing TTL.
	if runtime.hitstop_frames > 0:
		runtime.hitstop_frames -= 1
		input_buffer.tick(true)
		_hit_shake_sign = -_hit_shake_sign
		if animator != null:
			animator.tick_visual(delta, true, Vector2(_hit_shake_sign * 2.5, 0.0))
		return

	if _dash_cooldown_frames > 0:
		_dash_cooldown_frames -= 1
	if runtime.invuln_frames > 0:
		runtime.invuln_frames -= 1
	if runtime.perfect_dodge_window_frames > 0:
		runtime.perfect_dodge_window_frames -= 1
	if _perfect_counter_frames > 0:
		_perfect_counter_frames -= 1

	hurtbox.set_vulnerable(runtime.invuln_frames <= 0 and state != State.DEAD)
	_set_dodge_sensor_enabled(runtime.perfect_dodge_window_frames > 0)

	# Step 3 & 4: State machine update + cancel hierarchy evaluation.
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

	# Step 5: Physics move & grounding snapshot.
	move_and_slide()
	var now_grounded := is_on_floor()
	if now_grounded:
		if not runtime.is_grounded:
			runtime.on_landed()
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, 0.55)
			if current_move != null and current_move.sustain_until_land:
				_enter_attack_recovery_after_land()
		_coyote_frames = COYOTE_MAX_FRAMES
	else:
		runtime.is_grounded = false
		if _coyote_frames > 0:
			_coyote_frames -= 1

	# Step 6 & 7: Active hitbox resolution & perfect dodge sensing.
	_resolve_active_hitbox()
	_resolve_perfect_dodge_sensor()

	input_buffer.tick(false)
	if animator != null:
		animator.tick_visual(delta, false)
	queue_redraw()


func _tick_locomotion(delta: float, move_vec: Vector2) -> void:
	if absf(move_vec.x) > 0.15:
		runtime.facing = 1 if move_vec.x > 0.0 else -1
		animator.set_facing(runtime.facing)

	# Priority: Dash > Jump > Heavy > Light
	var buffered := input_buffer.peek_highest_priority([&"dash", &"jump", &"attack_heavy", &"attack_light"])
	if buffered != null:
		if buffered.action == &"dash" and _can_dash():
			input_buffer.consume_entry(buffered)
			_start_dash(buffered.direction_snapshot.x)
			return
		if buffered.action == &"jump" and _can_jump():
			input_buffer.consume_entry(buffered)
			_start_jump()
			return
		if buffered.action == &"attack_heavy" or buffered.action == &"attack_light":
			if _try_start_move_from_edge(&"NONE", buffered, false):
				return

	var accel := GROUND_ACCEL if runtime.is_grounded else AIR_ACCEL
	var target_vx := move_vec.x * RUN_SPEED
	velocity.x = move_toward(velocity.x, target_vx, accel * delta)
	if not runtime.is_grounded:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		state = State.JUMP_RISE if velocity.y < 0.0 else State.AIR_FALL
		animator.play(&"Jump" if state == State.JUMP_RISE else &"Fall")
	else:
		velocity.y = 0.0
		if absf(move_vec.x) > 0.15:
			state = State.RUN
			animator.play(&"Run")
		else:
			state = State.IDLE
			animator.play(&"Idle")
	animator.reset_transform_scale(runtime.facing)


func _tick_attack(delta: float, move_vec: Vector2, holding_heavy: bool) -> void:
	if current_move == null:
		_return_to_locomotion()
		return

	# Check cancels in strict priority: Dash Cancel > Jump Cancel (Launcher on-hit) > Combo Chain Cancel
	var can_dash_cancel := current_move.dash_cancel_start >= 0 and move_frame >= current_move.dash_cancel_start and _can_dash()
	if can_dash_cancel and input_buffer.has_action(&"dash"):
		var dash_entry := input_buffer.consume_action(&"dash")
		_end_current_move()
		_start_dash(dash_entry.direction_snapshot.x)
		return

	# Launcher jump-cancel on hit confirm (press A) OR optional hold-Y auto-chase!
	var can_jump_cancel := current_move.jump_cancel_on_hit and _move_hit_confirmed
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

	# Chain cancel window
	var in_cancel_window := move_frame >= current_move.cancel_window_start and move_frame <= current_move.cancel_window_end
	var chain_allowed := current_move.allow_whiff_chain or _move_hit_confirmed
	if in_cancel_window and chain_allowed:
		var atk_entry := input_buffer.peek_highest_priority([&"attack_heavy", &"attack_light"])
		if atk_entry != null and _try_start_move_from_edge(current_move.move_id, atk_entry, false):
			return

	# Impulse applied on startup transition into active frame
	if move_frame == current_move.startup_frames:
		velocity.x = current_move.self_impulse.x * float(runtime.facing)
		if absf(current_move.self_impulse.y) > 0.01:
			velocity.y = current_move.self_impulse.y
			if current_move.self_impulse.y < 0.0:
				runtime.is_grounded = false

	# Friction & gravity during attack (AIR_SLAM hangs briefly during overhead anticipation before plunging)
	if runtime.is_grounded:
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, move_vec.x * 160.0, 600.0 * delta)
		var g_scale := current_move.self_gravity_scale
		if current_move.category == MoveData.MoveCategory.AIR_SLAM and move_frame < current_move.startup_frames:
			g_scale = 0.15
			velocity.y = clampf(velocity.y, -120.0, 40.0)
		velocity.y = minf(velocity.y + GRAVITY * g_scale * delta, MAX_FALL_SPEED)

	# Active invulnerability for Flash Counter
	if current_move.invuln_during_active and move_frame >= current_move.startup_frames and move_frame < current_move.startup_frames + current_move.active_frames:
		runtime.invuln_frames = maxi(runtime.invuln_frames, 2)

	# Visual squash/stretch & animation frame sync
	var total_f := maxi(1, current_move.total_frames())
	var progress := clampf(float(move_frame) / float(total_f), 0.0, 0.99)
	animator.set_normalized_frame(progress)
	if move_frame < current_move.startup_frames:
		state = State.FLASH_COUNTER if current_move.category == MoveData.MoveCategory.FLASH_COUNTER else State.ATTACK_STARTUP
		if current_move.category == MoveData.MoveCategory.LAUNCHER:
			animator.set_squash_stretch(1.18, 0.78, runtime.facing) # Deep crouch anticipation
		else:
			animator.set_squash_stretch(0.92, 1.06, runtime.facing)
	elif move_frame < current_move.startup_frames + current_move.active_frames:
		state = State.FLASH_COUNTER if current_move.category == MoveData.MoveCategory.FLASH_COUNTER else State.ATTACK_ACTIVE
		if current_move.category == MoveData.MoveCategory.LAUNCHER:
			animator.set_squash_stretch(0.88, 1.20, runtime.facing)
		else:
			animator.set_squash_stretch(1.12, 0.94, runtime.facing)
	else:
		state = State.ATTACK_RECOVERY
		animator.reset_transform_scale(runtime.facing)

	# Update Hitbox segments
	var active_seg := _find_active_segment(current_move, move_frame)
	if active_seg != null:
		hitbox.activate(self, runtime.active_attack_instance_id, active_seg, current_move.move_id, current_move.display_name, runtime.facing)
		if not _segment_vfx_fired.has(active_seg.segment_index):
			_segment_vfx_fired[active_seg.segment_index] = true
			CombatDirector.swing_started.emit(self, current_move.vfx_arc_tag)
			if slash_vfx != null:
				slash_vfx.spawn_slash(hitbox.get_world_rect(), runtime.facing, current_move.vfx_arc_tag)
			if afterimage_pool != null and current_move.category in [MoveData.MoveCategory.LAUNCHER, MoveData.MoveCategory.AIR_SLAM, MoveData.MoveCategory.FLASH_COUNTER]:
				var ghost_tint := Color(1.0, 0.72, 0.28, 0.72) if current_move.category != MoveData.MoveCategory.FLASH_COUNTER else Color(0.75, 0.98, 1.0, 0.90)
				afterimage_pool.spawn_ghost(animator.sprite, ghost_tint, 0.22)
	else:
		hitbox.deactivate()

	move_frame += 1
	var done := move_frame >= current_move.total_frames()
	if current_move.sustain_until_land and not runtime.is_grounded and move_frame >= current_move.startup_frames:
		# Keep diving until floor touch
		move_frame = mini(move_frame, current_move.startup_frames + current_move.active_frames - 1)
		done = false

	if done:
		_end_current_move()
		_return_to_locomotion()


func _tick_dash(delta: float) -> void:
	# Allow Dash + X pierce opener on ground after frame 2
	if runtime.is_grounded and _state_frame >= 2:
		var light_entry := input_buffer.peek_highest_priority([&"attack_light"])
		if light_entry != null and _try_start_move_from_edge(&"NONE", light_entry, true):
			return

	velocity.x = float(_dash_dir) * DASH_SPEED
	velocity.y = 0.0
	animator.set_squash_stretch(1.22, 0.84, runtime.facing)

	if _state_frame % 2 == 0 and afterimage_pool != null and animator != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.22, 0.95, 1.0, 0.65), 0.18)

	if _state_frame >= DASH_TOTAL_FRAMES:
		velocity.x *= 0.35
		animator.reset_transform_scale(runtime.facing)
		_return_to_locomotion()


func _tick_perfect_dodge_window(delta: float, move_vec: Vector2) -> void:
	velocity.x = move_toward(velocity.x, move_vec.x * 200.0, 1400.0 * delta)
	if not runtime.is_grounded:
		velocity.y = minf(velocity.y + GRAVITY * 0.35 * delta, MAX_FALL_SPEED)

	var counter_entry := input_buffer.peek_highest_priority([&"attack_heavy", &"attack_light"])
	if counter_entry != null:
		input_buffer.consume_entry(counter_entry)
		_perfect_counter_frames = 0
		_start_move(&"flash_counter")
		return

	if _perfect_counter_frames <= 0:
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
		# Still allow quick air_helm_y slam if pressing heavy
		if entry.action != &"attack_heavy":
			return false

	var next_id := combo_graph.find_next_move(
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
	var inst_id := runtime.next_attack_instance_id()
	CombatDirector.hit_registry.prune_attacker_old_instances(get_instance_id(), inst_id)
	hitbox.deactivate()

	if m.required_air_state == MoveData.AirState.AIR_ONLY and m.category == MoveData.MoveCategory.AIR_SLAM:
		runtime.air_combo_used = true
	if m.move_id == &"air_x3":
		runtime.air_combo_used = true

	state = State.FLASH_COUNTER if m.category == MoveData.MoveCategory.FLASH_COUNTER else State.ATTACK_STARTUP
	animator.play(m.animation_name, true)
	if m.category == MoveData.MoveCategory.FLASH_COUNTER and afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 1.0, 1.0, 0.85), 0.25)


func _end_current_move() -> void:
	current_move = null
	move_frame = 0
	_segment_vfx_fired.clear()
	hitbox.deactivate()
	animator.reset_transform_scale(runtime.facing)


func _enter_attack_recovery_after_land() -> void:
	if current_move == null:
		return
	move_frame = current_move.startup_frames + current_move.active_frames
	hitbox.deactivate()
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 1.2)


func _can_jump() -> bool:
	return runtime.is_grounded or _coyote_frames > 0


func _start_jump() -> void:
	velocity.y = JUMP_VELOCITY
	runtime.is_grounded = false
	_coyote_frames = 0
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 0.7)


func _start_launch_chase() -> void:
	velocity.y = LAUNCH_CHASE_VELOCITY
	velocity.x = float(runtime.facing) * 140.0
	runtime.is_grounded = false
	runtime.air_combo_used = false
	_coyote_frames = 0
	state = State.JUMP_RISE
	_state_frame = 0
	animator.play(&"Jump", true)
	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.55, 0.95, 1.0, 0.80), 0.22)
	if slash_vfx != null:
		slash_vfx.spawn_dust_ring(global_position, 0.9)


func _can_dash() -> bool:
	if _dash_cooldown_frames > 0:
		return false
	if runtime.is_grounded:
		return true
	return runtime.air_dash_remaining > 0


func _start_dash(input_dir_x: int) -> void:
	if not runtime.is_grounded:
		runtime.air_dash_remaining = maxi(0, runtime.air_dash_remaining - 1)
	if input_dir_x != 0:
		runtime.facing = input_dir_x
		animator.set_facing(runtime.facing)
	_dash_dir = runtime.facing
	_dash_cooldown_frames = 18
	runtime.invuln_frames = DASH_INVULN_FRAMES
	runtime.perfect_dodge_window_frames = DASH_PERFECT_WINDOW_FRAMES
	state = State.DASH
	_state_frame = 0
	animator.play(&"Run", true)
	if afterimage_pool != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(0.22, 0.95, 1.0, 0.75), 0.20)


func _return_to_locomotion() -> void:
	state = State.IDLE if runtime.is_grounded else State.AIR_FALL
	_state_frame = 0
	animator.play(&"Idle" if runtime.is_grounded else &"Fall")


func _find_active_segment(m: MoveData, frame_idx: int) -> HitboxSegmentData:
	for seg: HitboxSegmentData in m.hitbox_segments:
		if frame_idx >= seg.start_frame and frame_idx <= seg.end_frame:
			return seg
	return null


func _set_dodge_sensor_enabled(enabled: bool) -> void:
	if dodge_sensor != null:
		dodge_sensor.monitoring = enabled
	if _dodge_shape != null:
		_dodge_shape.disabled = not enabled


func _resolve_active_hitbox() -> void:
	if not hitbox.active or hitbox.current_effect == null or enemy_container == null:
		return
	var attack_rect := hitbox.get_world_rect()
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD or not enemy.hurtbox.monitorable:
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

		var outcome: Dictionary = enemy.receive_hit(hitbox.current_effect, runtime.facing, hitbox.move_id)
		_move_hit_confirmed = true
		if bool(outcome.get("launched", false)):
			_move_launched_target = true
		runtime.hitstop_frames = maxi(runtime.hitstop_frames, int(outcome.get("attacker_hitstop", hitbox.current_effect.hitstop_frames)))
		var spark_pos := (attack_rect.get_center() + enemy.hurtbox.get_world_rect().get_center()) * 0.5
		CombatDirector.record_player_hit(self, enemy, hitbox.current_effect, hitbox.move_id, hitbox.move_label, spark_pos, runtime.facing, outcome)


func _resolve_perfect_dodge_sensor() -> void:
	if runtime.perfect_dodge_window_frames <= 0 or enemy_container == null:
		return
	var sensor_rect := Rect2(global_position + _dodge_shape.position - Vector2(38.0, 54.0), Vector2(76.0, 108.0))
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if not enemy.hitbox.active:
			continue
		if not sensor_rect.intersects(enemy.hitbox.get_world_rect()):
			continue
		if not CombatDirector.hit_registry.register_perfect_dodge(enemy.get_instance_id(), enemy.hitbox.attack_instance_id):
			continue
		# Trigger Perfect Dodge Slow-Mo + open Flash Counter window!
		runtime.perfect_dodge_window_frames = 0
		runtime.invuln_frames = maxi(runtime.invuln_frames, 14)
		_perfect_counter_frames = PERFECT_DODGE_COUNTER_WINDOW
		state = State.PERFECT_DODGE_WINDOW
		_state_frame = 0
		if afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 1.0, 1.0, 0.95), 0.28)
		CombatDirector.trigger_perfect_dodge_slowmo(self, enemy)
		return


func receive_hit(effect: HitEffectData, attacker_facing: int) -> bool:
	if runtime.invuln_frames > 0 or state == State.DEAD:
		return false
	_end_current_move()
	runtime.hp = maxi(0, runtime.hp - effect.damage)
	runtime.hitstun_frames = effect.hitstun_frames
	runtime.hitstop_frames = effect.hitstop_frames
	velocity = Vector2(effect.ground_knockback.x * float(attacker_facing), effect.ground_knockback.y)
	animator.trigger_hit_flash(effect.hit_flash_frames, Color(1.0, 0.35, 0.35, 1.0))
	CombatDirector.reset_combo()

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
	# Green body pushbox
	var body_rect := Rect2(Vector2(-18.0, -96.0), Vector2(36.0, 96.0))
	draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.14), true)
	draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.85), false, 1.5)
	# Cyan perfect-dodge sensor when active
	if runtime.perfect_dodge_window_frames > 0:
		var d_rect := Rect2(Vector2(-38.0, -108.0), Vector2(76.0, 108.0))
		draw_rect(d_rect, Color(0.20, 0.95, 1.0, 0.18), true)
		draw_rect(d_rect, Color(0.20, 0.95, 1.0, 0.95), false, 2.0)
