class_name EnemyController
extends CharacterBody2D

enum Archetype {
	TRAINING_DUMMY,
	STRIKER_GRUNT,
	ARMORED_GUARD,
	SHADOW_RONIN,
	SKY_TENGU,
	BOW_ASHIGARU,
	REWARD_SPRITE,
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
const POISE_BREAK_VULN_FRAMES := 300
const POISE_RECOVER_DELAY_FRAMES := 180
const ELITE_BREAK_EXEC_HITS := 15
const MOB_BREAK_EXEC_HITS := 7
const BOSS_BREAK_BURST_HP_RATIO := 0.16

const FX_GLINT_TEX := preload("res://assets/vfx/fx_glint_star.png")
const FX_RING_TEX := preload("res://assets/vfx/fx_shockwave_ring.png")
const FX_VORTEX_TEX := preload("res://assets/vfx/fx_boss_vortex.png")
const FX_ARROW_TEX := preload("res://assets/vfx/proj_arrow.png")
const FX_SLASH_RED_TEX := preload("res://assets/vfx/slash_crimson_arc.png")

static var _reward_rng := RandomNumberGenerator.new()
static var _reward_rng_ready: bool = false
static var _align_winner_id: int = -1
static var _align_prev_id: int = -1
static var _align_cache_frame: int = -1

const ENEMY_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 8, "fps": 9.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 12.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 6, "fps": 14.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 4, "fps": 14.0, "loop": false, "skip_frames": [1]},
	&"Death": {"file": "Death.png", "frames": 6, "fps": 10.0, "loop": false},
}

const SHADOW_RONIN_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 10, "fps": 11.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 14.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 3, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 3, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack3.png", "frames": 9, "fps": 18.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 11, "fps": 11.0, "loop": false},
}

const GUARD_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 11, "fps": 10.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 11.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 3, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 3, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack2.png", "frames": 7, "fps": 14.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 4, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 11, "fps": 10.0, "loop": false},
}

const BOW_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 8, "fps": 10.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 13.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack3.png", "frames": 7, "fps": 15.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 8, "fps": 11.0, "loop": false},
}

const TENGU_ANIMS: Dictionary = {
	&"Idle": {"file": "Flight.png", "frames": 8, "fps": 13.0, "loop": true},
	&"Run": {"file": "Flight.png", "frames": 8, "fps": 16.0, "loop": true},
	&"Jump": {"file": "Flight.png", "frames": 8, "fps": 15.0, "loop": true},
	&"Fall": {"file": "Flight.png", "frames": 8, "fps": 12.0, "loop": true},
	&"Attack1": {"file": "Attack1.png", "frames": 8, "fps": 16.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 4, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 4, "fps": 10.0, "loop": false},
}

## Wave 11 / R4 演武工坊 dummy poise modes. IMMORTAL is the legacy behavior
## (9999 HP, no poise bar); the other modes only ever apply to TRAINING_DUMMY.
enum DummyMode {
	IMMORTAL,
	INFINITE_POISE,
	FIXED_POISE,
	RECOVER_POISE,
}

const DUMMY_FIXED_POISE := 80
const DUMMY_INFINITE_POISE := 9999

@export var archetype: Archetype = Archetype.TRAINING_DUMMY
@export var dummy_auto_return: bool = true
var dummy_mode: DummyMode = DummyMode.IMMORTAL
var dummy_lock_facing: bool = true
var _dummy_home_z: float = 0.0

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
var _hover_base_y: float = 370.0
var _dive_velocity: Vector2 = Vector2.ZERO
var _dive_depth_vel: float = 0.0
var _aim_dir: Vector2 = Vector2.LEFT
var _aim_depth_vel: float = 0.0
var _aim_locked: bool = false
var depth_z: float = 0.0
var depth_vel: float = 0.0
var _grounded_25d: bool = false
var _on_wall_25d: bool = false
var _ranged_shot_queued: bool = false
var _swing_hit_player: bool = false
var _swing_eligible: bool = false
var _swing_pending_judge: bool = false
var _whiff_backbreak_used: bool = false # 防刷：同一韧条内只允许 1 次空振背击兑现
var _bow_backhop_cooldown: int = 0
var _reward_dart_dir: int = 1
var _reward_hop_cd: int = 0
var break_exec_hits: int = 0
var _break_pip_pop_frames: int = 0
var is_reward_bounty: bool = false
var is_arrow_caller: bool = false
var last_hit_move_id: StringName = &""
var is_boss_minion: bool = false
var sprite_folder_used: String = ""
var is_circling: bool = false
var _circling_side: int = 0
var _circling_slot: Vector2 = Vector2.ZERO
var _token_denied_frames: int = 0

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
var projectile_container: Node = null
var arena_half_width: float = ArenaGridOverlay.ARENA_HALF_WIDTH
var plane_bounds: DepthPlane.ArenaBounds = null
var show_overhead_health := true


func set_depth_z(new_z: float) -> void:
	var plane_y := global_position.y - depth_z
	depth_z = DepthPlane.clamp_z(new_z)
	global_position.y = plane_y + depth_z
	z_index = DepthPlane.actor_z_index(depth_z)


func get_plane_y() -> float:
	return global_position.y - depth_z


func is_grounded_25d() -> bool:
	return _grounded_25d


func _get_attack_z_band() -> float:
	return DepthPlane.Z_HIT_BAND


func _get_effective_bounds() -> DepthPlane.ArenaBounds:
	if plane_bounds != null:
		return plane_bounds
	var fb := DepthPlane.ArenaBounds.new()
	fb.half_width = arena_half_width
	if target_player != null:
		fb.platforms = target_player.active_platforms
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
		20.0,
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


## Mirror of CombatArena's player bridge-gap rescue: an enemy knocked into the
## gap that falls past the rescue depth is teleported to the nearest deck lip.
## Current state is kept so hurt states land naturally (e.g. LAUNCHED -> KNOCKDOWN).
func _rescue_from_bridge_gap_if_needed() -> void:
	if state == State.DEAD:
		return
	if plane_bounds == null or not plane_bounds.has_bridge_gap:
		return
	if DepthPlane.get_plane_y(self) <= DepthPlane.FLOOR_Y + DepthPlane.GAP_RESCUE_DEPTH:
		return
	var mid_x := (plane_bounds.gap_start_x + plane_bounds.gap_end_x) * 0.5
	var safe_x := plane_bounds.gap_start_x - 36.0 if global_position.x <= mid_x else plane_bounds.gap_end_x + 36.0
	set_depth_z(0.0)
	global_position = Vector2(safe_x, DepthPlane.FLOOR_Y)
	velocity = Vector2.ZERO
	depth_vel = 0.0
	_grounded_25d = true
	runtime.is_grounded = true
	reset_physics_interpolation()


func _ready() -> void:
	texture_filter = TEXTURE_FILTER_NEAREST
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


func configure_archetype(p_type: Archetype, p_spawn: Vector2, p_force_bounty: bool = false, p_spawn_z: float = 0.0) -> void:
	var bounty_flag := p_force_bounty
	if p_type == Archetype.REWARD_SPRITE:
		bounty_flag = true
		if not _reward_rng_ready:
			_reward_rng.randomize()
			_reward_rng_ready = true
		p_type = Archetype.ARMORED_GUARD if (_reward_rng.randi() % 2 == 0) else Archetype.SHADOW_RONIN
	is_reward_bounty = bounty_flag
	is_arrow_caller = false
	archetype = p_type
	depth_z = DepthPlane.clamp_z(p_spawn_z)
	_dummy_home_z = depth_z
	depth_vel = 0.0
	_aim_depth_vel = 0.0
	_dive_depth_vel = 0.0
	var screen_spawn := Vector2(p_spawn.x, p_spawn.y + depth_z)
	spawn_position = screen_spawn
	global_position = screen_spawn
	velocity = Vector2.ZERO
	state = State.IDLE
	_state_frame = 0
	_idle_since_hit_frames = 0
	_attack_cooldown_frames = 25
	_token_denied_frames = 0
	is_circling = false
	_circling_side = 0
	_circling_slot = Vector2.ZERO
	_telegraph_glint_fired = false
	_jump_cooldown_frames = 0
	_drop_through_frames = 0
	_evade_cooldown_frames = 0
	_spam_pressure_count = 0
	_spam_decay_frames = 0
	_aim_locked = false
	_ranged_shot_queued = false
	_bow_backhop_cooldown = 0
	_reward_dart_dir = 1 if (get_instance_id() % 2 == 0) else -1
	_reward_hop_cd = 36
	break_exec_hits = 0
	_break_pip_pop_frames = 0
	_hover_base_y = minf(p_spawn.y, CombatArena.FLOOR_Y - 190.0)
	collision_mask = (1 << 0) | (1 << 8)
	_on_wall_25d = false
	z_index = DepthPlane.actor_z_index(depth_z)
	CombatDirector.release_attack_token(get_instance_id())
	CombatDirector.release_ranged_token(get_instance_id())

	var sprite_scale := 2.0
	var tint := Color.WHITE
	match archetype:
		Archetype.TRAINING_DUMMY:
			runtime.reset(9999, 0, -1)
			move_speed = 0.0
			tint = Color(0.84, 0.90, 0.96, 1.0)
		Archetype.STRIKER_GRUNT:
			runtime.reset(180, 50, -1)
			move_speed = 305.0
			attack_range = 104.0
			telegraph_frames = 20
			active_frames = 4
			recovery_frames = 15
			attack_damage = 12
			attack_box_size = Vector2(98.0, 60.0)
			attack_box_offset = Vector2(60.0, -52.0)
			tint = Color(1.0, 0.80, 0.80, 1.0)
		Archetype.ARMORED_GUARD:
			runtime.reset(360, 80, -1)
			move_speed = 195.0
			attack_range = 126.0
			telegraph_frames = 30
			active_frames = 5
			recovery_frames = 22
			attack_damage = 22
			attack_box_size = Vector2(126.0, 82.0)
			attack_box_offset = Vector2(72.0, -56.0)
			sprite_scale = 2.25
			tint = Color(1.0, 0.88, 0.65, 1.0)
		Archetype.SHADOW_RONIN:
			runtime.reset(300, 60, -1)
			move_speed = 345.0
			attack_range = 140.0
			telegraph_frames = 19
			active_frames = 5
			recovery_frames = 13
			attack_damage = 16
			attack_box_size = Vector2(124.0, 66.0)
			attack_box_offset = Vector2(72.0, -52.0)
			sprite_scale = 2.05
			tint = Color(0.88, 0.56, 0.72, 1.0)
		Archetype.SKY_TENGU:
			runtime.reset(160, 35, -1)
			move_speed = 285.0
			attack_range = 285.0
			telegraph_frames = 22
			active_frames = 12
			recovery_frames = 16
			attack_damage = 14
			attack_box_size = Vector2(96.0, 74.0)
			attack_box_offset = Vector2(28.0, -44.0)
			sprite_scale = 1.85
			tint = Color(0.56, 0.44, 0.66, 1.0)
		Archetype.BOW_ASHIGARU:
			runtime.reset(150, 40, -1)
			move_speed = 205.0
			attack_range = 580.0
			telegraph_frames = 30
			active_frames = 4
			recovery_frames = 18
			attack_damage = 14
			attack_box_size = Vector2(72.0, 56.0)
			attack_box_offset = Vector2(46.0, -52.0)
			sprite_scale = 1.92
			tint = Color(0.76, 0.84, 0.76, 1.0)
		Archetype.REWARD_SPRITE:
			runtime.reset(95, 0, -1)
			move_speed = 295.0
			attack_range = 80.0
			telegraph_frames = 24
			active_frames = 4
			recovery_frames = 24
			attack_damage = 0
			sprite_scale = 1.65
			tint = Color(1.0, 0.90, 0.42, 1.0)

	if archetype == Archetype.TRAINING_DUMMY:
		apply_dummy_mode(dummy_mode)

	if is_reward_bounty:
		sprite_scale *= 1.06
		tint = Color(1.0, 0.90, 0.44, 1.0)
	if animator != null:
		if archetype == Archetype.SHADOW_RONIN and ResourceLoader.exists("res://assets/sprites/player_ronin/Idle.png"):
			var ronin_tint := Color(1.0, 0.84, 0.42, 1.0) if is_reward_bounty else Color(0.84, 0.50, 0.78, 1.0)
			var ronin_scale := 2.64 if is_reward_bounty else 2.48
			sprite_folder_used = "res://assets/sprites/player_ronin"
			animator.setup_sprite_set(sprite_folder_used, SHADOW_RONIN_ANIMS, 1, ronin_scale, 19.0, ronin_tint)
		elif archetype == Archetype.ARMORED_GUARD and ResourceLoader.exists("res://assets/sprites/enemy_guard/Idle.png"):
			var guard_tint := Color(1.0, 0.90, 0.48, 1.0) if is_reward_bounty else Color(0.98, 0.94, 0.88, 1.0)
			var guard_scale := 2.56 if is_reward_bounty else 2.42
			sprite_folder_used = "res://assets/sprites/enemy_guard"
			animator.setup_sprite_set(sprite_folder_used, GUARD_ANIMS, 1, guard_scale, 24.0, guard_tint)
		elif archetype == Archetype.BOW_ASHIGARU and ResourceLoader.exists("res://assets/sprites/enemy_bow/Idle.png"):
			var bow_tint := Color(1.0, 0.90, 0.46, 1.0) if is_reward_bounty else Color(0.90, 0.96, 0.90, 1.0)
			var bow_scale := 2.46 if is_reward_bounty else 2.34
			sprite_folder_used = "res://assets/sprites/enemy_bow"
			animator.setup_sprite_set(sprite_folder_used, BOW_ANIMS, 1, bow_scale, 22.0, bow_tint)
		elif archetype == Archetype.SKY_TENGU and ResourceLoader.exists("res://assets/sprites/enemy_tengu/Flight.png"):
			var tengu_tint := Color(1.0, 0.90, 0.46, 1.0) if is_reward_bounty else Color(0.92, 0.80, 1.0, 1.0)
			var tengu_scale := 2.70 if is_reward_bounty else 2.55
			sprite_folder_used = "res://assets/sprites/enemy_tengu"
			animator.setup_sprite_set(sprite_folder_used, TENGU_ANIMS, 1, tengu_scale, 30.0, tengu_tint)
		else:
			sprite_folder_used = "res://assets/sprites/enemy_samurai"
			animator.setup_sprite_set(sprite_folder_used, ENEMY_ANIMS, 1, sprite_scale, 22.0, tint)
		animator.set_facing(runtime.facing)
		animator.set_poise_outline(runtime.poise > 0)
		if is_reward_bounty:
			animator.trigger_aura(Color(1.0, 0.88, 0.36, 1.0), 0.75)
	if hitbox != null:
		hitbox.deactivate()
	if hurtbox != null:
		hurtbox.set_vulnerable(true)
	_grounded_25d = false
	if archetype != Archetype.SKY_TENGU:
		if absf(p_spawn.y - DepthPlane.FLOOR_Y) <= 8.0:
			_grounded_25d = true
		elif DepthPlane.is_in_platform_z(depth_z):
			var bounds_chk := _get_effective_bounds()
			for plat: Dictionary in bounds_chk.platforms:
				if absf(p_spawn.y - float(plat.get("y", -9999.0))) <= 8.0:
					_grounded_25d = true
					break
	runtime.is_grounded = _grounded_25d
	reset_physics_interpolation()


func get_archetype_label() -> String:
	if is_reward_bounty:
		return "金铃赏英 · 影武" if archetype == Archetype.SHADOW_RONIN else "金铃赏英 · 重甲"
	if is_arrow_caller:
		return "掌矢弓手"
	match archetype:
		Archetype.TRAINING_DUMMY:
			return "木桩 Dummy"
		Archetype.STRIKER_GRUNT:
			return "高速杂兵 Grunt"
		Archetype.ARMORED_GUARD:
			return "重甲兵 Guard"
		Archetype.SHADOW_RONIN:
			return "影武精英 Ronin"
		Archetype.SKY_TENGU:
			return "空战妖鸦 Tengu"
		Archetype.BOW_ASHIGARU:
			return "高台弓手 Archer"
		Archetype.REWARD_SPRITE:
			return "金铃赏怪 Sprite"
	return "Enemy"


## Wave 11 / R4: poise for TRAINING_DUMMY only. HP stays 9999 in every mode so
## the dummy can never die; non-dummy archetypes ignore this entirely.
func apply_dummy_mode(mode: DummyMode) -> void:
	if archetype != Archetype.TRAINING_DUMMY:
		return
	dummy_mode = mode
	runtime.hp = runtime.max_hp
	runtime.poise_broken_frames = 0
	runtime.poise_recover_delay_frames = 0
	match mode:
		DummyMode.INFINITE_POISE:
			runtime.max_poise = DUMMY_INFINITE_POISE
			runtime.poise = DUMMY_INFINITE_POISE
		DummyMode.FIXED_POISE, DummyMode.RECOVER_POISE:
			runtime.max_poise = DUMMY_FIXED_POISE
			runtime.poise = DUMMY_FIXED_POISE
		_:
			runtime.max_poise = 0
			runtime.poise = 0
	if animator != null:
		animator.set_poise_outline(runtime.poise > 0)
	queue_redraw()


func _dummy_poise_locked() -> bool:
	return archetype == Archetype.TRAINING_DUMMY and dummy_mode == DummyMode.INFINITE_POISE


## Teleports the dummy to a workshop stand (plane coords, z = 0 lane) and
## records it as the auto-return home. Grounding mirrors configure_archetype.
func set_training_stand(stand_pos: Vector2, lock_facing: bool) -> void:
	if archetype != Archetype.TRAINING_DUMMY:
		return
	dummy_lock_facing = lock_facing
	_dummy_home_z = 0.0
	depth_z = 0.0
	depth_vel = 0.0
	spawn_position = stand_pos
	global_position = stand_pos
	velocity = Vector2.ZERO
	z_index = DepthPlane.actor_z_index(depth_z)
	_grounded_25d = false
	if absf(stand_pos.y - DepthPlane.FLOOR_Y) <= 8.0:
		_grounded_25d = true
	else:
		var bounds_chk := _get_effective_bounds()
		for plat: Dictionary in bounds_chk.platforms:
			if absf(stand_pos.y - float(plat.get("y", -9999.0))) <= 8.0:
				_grounded_25d = true
				break
	runtime.is_grounded = _grounded_25d
	if dummy_lock_facing and animator != null:
		animator.set_facing(runtime.facing)
	reset_physics_interpolation()


## Full practice reset: HP/poise per mode, juggle + bounce state, velocity,
## hurt state back to IDLE at the workshop stand. Combo ownership stays with
## CombatDirector/ArenaSession — this only resets the dummy itself.
func reset_training_dummy() -> void:
	if archetype != Archetype.TRAINING_DUMMY:
		return
	runtime.hp = runtime.max_hp
	runtime.poise = runtime.max_poise
	runtime.poise_broken_frames = 0
	runtime.poise_recover_delay_frames = 0
	runtime.exposed_back_frames = 0
	runtime.hitstop_frames = 0
	runtime.hitstun_frames = 0
	runtime.invuln_frames = 0
	runtime.clear_juggle_state()
	velocity = Vector2.ZERO
	depth_vel = 0.0
	depth_z = _dummy_home_z
	global_position = spawn_position
	z_index = DepthPlane.actor_z_index(depth_z)
	_wall_bounce_armed = false
	_wall_bounce_used = false
	_otg_used = false
	break_exec_hits = 0
	_break_pip_pop_frames = 0
	_idle_since_hit_frames = 0
	_grounded_25d = false
	if absf(get_plane_y() - DepthPlane.FLOOR_Y) <= 8.0:
		_grounded_25d = true
	else:
		var bounds_chk := _get_effective_bounds()
		for plat: Dictionary in bounds_chk.platforms:
			if absf(get_plane_y() - float(plat.get("y", -9999.0))) <= 8.0:
				_grounded_25d = true
				break
	runtime.is_grounded = _grounded_25d
	if hitbox != null:
		hitbox.deactivate()
	if hurtbox != null:
		hurtbox.set_vulnerable(true)
	_enter_state(State.IDLE)
	reset_physics_interpolation()
	queue_redraw()


func _exit_tree() -> void:
	CombatDirector.release_attack_token(get_instance_id())
	CombatDirector.release_ranged_token(get_instance_id())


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
	if _token_denied_frames > 0:
		_token_denied_frames -= 1
	if _jump_cooldown_frames > 0:
		_jump_cooldown_frames -= 1
	if _evade_cooldown_frames > 0:
		_evade_cooldown_frames -= 1
	if _bow_backhop_cooldown > 0:
		_bow_backhop_cooldown -= 1
	if _break_pip_pop_frames > 0:
		_break_pip_pop_frames -= 1
	if break_exec_hits > 0 and (runtime.poise_broken_frames <= 0 or CombatDirector.combo_count == 0):
		break_exec_hits = 0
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
				_whiff_backbreak_used = false
		elif runtime.poise < runtime.max_poise:
			if runtime.poise_recover_delay_frames > 0:
				runtime.poise_recover_delay_frames -= 1
			elif _state_frame % 6 == 0:
				runtime.poise = mini(runtime.max_poise, runtime.poise + 2)
				if runtime.poise >= runtime.max_poise:
					_whiff_backbreak_used = false
		# Workshop RECOVER_POISE dummy: refill the moment the break window ends,
		# in any hurt state, so the next break-timing sample starts clean.
		if archetype == Archetype.TRAINING_DUMMY and dummy_mode == DummyMode.RECOVER_POISE \
				and runtime.poise == 0 and runtime.poise_broken_frames == 0 and runtime.max_poise > 0:
			runtime.poise = runtime.max_poise
		animator.set_poise_outline(runtime.poise > 0)

	hurtbox.set_vulnerable(runtime.invuln_frames <= 0 and state != State.DEAD)

	_rescue_from_bridge_gap_if_needed()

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
			depth_vel = move_toward(depth_vel, 0.0, 1400.0 * delta)
			velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
			_dead_cleanup_frames += 1
			if animator != null and animator.sprite != null and _dead_cleanup_frames > 28:
				var fade := clampf(1.0 - float(_dead_cleanup_frames - 28) / 24.0, 0.0, 1.0)
				animator.sprite.modulate.a = fade
			if _dead_cleanup_frames >= 52:
				queue_free()
				return

	var pre_move_vx := velocity.x
	_step_body_25d(delta)
	var now_floor := _grounded_25d
	runtime.is_grounded = now_floor

	# Wall-Bounce! Heavy knockback slamming into left/right arena walls rebounds cleanly back into combat.
	if _wall_bounce_armed and not _wall_bounce_used and _on_wall_25d and absf(pre_move_vx) >= 180.0 and state in [State.GROUND_HITSTUN, State.LAUNCHED, State.AIR_JUGGLED]:
		_wall_bounce_used = true
		_wall_bounce_armed = false
		var normal_x := -1.0 if pre_move_vx > 0.0 else 1.0
		velocity = Vector2(normal_x * 260.0, -390.0)
		runtime.is_grounded = false
		_grounded_25d = false
		runtime.hitstop_frames = maxi(runtime.hitstop_frames, SettingsManager.scale_hitstop(5))
		_enter_state(State.AIR_JUGGLED)
		CombatDirector.wall_bounced.emit(self, global_position + Vector2(0.0, -52.0), normal_x)
		CombatDirector.camera_impulse_requested.emit(0.45, 0.04, 0.0, Vector2(-normal_x * 14.0, 0.0))

	# Knockback Prop Shatter + Bamboo Spring bounce for launched enemies!
	if prop_container != null:
		var my_rect := hurtbox.get_world_rect()
		for p_child: Node in prop_container.get_children():
			if not (p_child is BreakableProp):
				continue
			var prop := p_child as BreakableProp
			if prop.prop_kind == BreakableProp.PropKind.BAMBOO_SPRING and prop.spring_cooldown_frames <= 0 \
				and state in [State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE, State.SLAMMED_FALL] \
				and DepthPlane.rects_hit_25d(my_rect, depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND):
				if prop.trigger_spring(self):
					velocity.y = -720.0
					runtime.is_grounded = false
					_grounded_25d = false
					_enter_state(State.LAUNCHED)
					break
			elif not prop.broken and prop.is_destructible() and absf(pre_move_vx) >= 165.0 \
				and state in [State.GROUND_HITSTUN, State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE] \
				and DepthPlane.rects_hit_25d(my_rect, depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND):
				var slam_dir := 1 if pre_move_vx > 0.0 else -1
				if prop.prop_kind == BreakableProp.PropKind.BRITTLE_WALL:
					prop.take_hit(3, slam_dir, true)
					if state != State.DEAD:
						velocity = Vector2(-signf(pre_move_vx) * 210.0, -320.0)
						runtime.is_grounded = false
						_grounded_25d = false
						_enter_state(State.AIR_JUGGLED)
				else:
					prop.take_hit(2, slam_dir)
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
				_grounded_25d = false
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

	if _swing_pending_judge:
		_swing_pending_judge = false
		_judge_whiff_now()
	_resolve_enemy_hitbox()
	if animator != null:
		animator.tick_visual(delta, false)
	queue_redraw()


func _tick_idle(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)
	depth_vel = 0.0 if archetype == Archetype.TRAINING_DUMMY else move_toward(depth_vel, 0.0, 1600.0 * delta)
	velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"Idle")

	if archetype == Archetype.TRAINING_DUMMY:
		# Workshop lock-facing ON (default) preserves the legacy static facing;
		# OFF turns the dummy toward the player while idle.
		if not dummy_lock_facing and target_player != null and target_player.state != PlayerController.State.DEAD:
			var want_facing: int = 1 if target_player.global_position.x >= global_position.x else -1
			if want_facing != runtime.facing:
				runtime.facing = want_facing
				if animator != null:
					animator.set_facing(want_facing)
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
	var dy := target_player.get_plane_y() - get_plane_y() # negative when player is higher
	runtime.facing = 1 if dx >= 0.0 else -1
	animator.set_facing(runtime.facing)

	# Specialized Air Archetype: SkyTengu hovers without gravity at ~3m and dives or fires darts
	if archetype == Archetype.SKY_TENGU:
		_tick_sky_tengu_approach(delta, dx, dy)
		return

	# Specialized Ranged Archetype: BowAshigaru holds high perch, backhops if crowded, snipes with ranged token
	if archetype == Archetype.BOW_ASHIGARU:
		_tick_bow_ashigaru_approach(delta, dx, dy)
		return

	# Reward Mob Archetype: lively golden-bell spirit darting at mid-range without stealing attack tokens
	if archetype == Archetype.REWARD_SPRITE:
		_tick_reward_sprite_approach(delta, dx, dy)
		return

	# Drop down through elevated one-way platform if player is below
	var my_plane_y := get_plane_y()
	var on_elevated := _grounded_25d and my_plane_y < CombatArena.FLOOR_Y - 40.0
	if on_elevated and dy > 60.0 and _drop_through_frames <= 0:
		_drop_through_frames = 10
		collision_mask = 1 << 0
		global_position.y += 3.0
		velocity.y = 120.0
		depth_vel = 0.0
		runtime.is_grounded = false
		_grounded_25d = false
		return

	# Vertical Leap AI: StrikerGrunt & ShadowRonin leap onto elevated platforms or intercept high players!
	var can_leap_archetype := archetype in [Archetype.STRIKER_GRUNT, Archetype.SHADOW_RONIN]
	if can_leap_archetype and _grounded_25d and _jump_cooldown_frames <= 0 and dy < -76.0 and absf(dx) <= 220.0 and absf(dx) >= 20.0:
		_enter_state(State.JUMP_TELEGRAPH)
		return

	# Keep pursuing player's landing X & Z even while player is airborne (AC-07 Ninja Gaiden crowd pressure!)
	var in_z_range := DepthPlane.within_depth(depth_z, target_player.depth_z, DepthPlane.Z_HIT_BAND * 0.90)
	var player_reachable_y := absf(dy) < 72.0
	var is_circler := _is_melee_ground_circler()
	var melee_siblings: Array[Dictionary] = _collect_melee_ground_siblings() if is_circler else []
	var has_melee_sibling := not melee_siblings.is_empty()
	var my_id := get_instance_id()
	var has_token := CombatDirector.has_attack_token(my_id)
	var in_circle_range := absf(dx) <= 320.0 and player_reachable_y
	var want_circle := is_circler and (not has_token) and in_circle_range and (
		(_attack_cooldown_frames > 0 and has_melee_sibling)
		or _token_denied_frames > 0
		or (CombatDirector.get_active_token_count() > 0 and has_melee_sibling)
	)

	# Even while circling, seize a free attack token the moment range & cooldown allow
	if want_circle and _attack_cooldown_frames <= 0 and absf(dx) <= attack_range * 1.15 and in_z_range and player_reachable_y:
		var is_elite_c := archetype in [Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN]
		if CombatDirector.request_attack_token(my_id, is_elite_c):
			_token_denied_frames = 0
			is_circling = false
			_start_enemy_attack()
			return
		_token_denied_frames = 18

	if not want_circle:
		# 2.5D side-axis pursuit (stay on platform Z band while standing on an elevated eave)
		var goal_z := target_player.depth_z
		if on_elevated:
			goal_z = clampf(goal_z, DepthPlane.PLATFORM_Z_MIN + 4.0, DepthPlane.PLATFORM_Z_MAX - 4.0)
		var dz := goal_z - depth_z
		if absf(dz) > 16.0:
			depth_vel = move_toward(depth_vel, signf(dz) * move_speed * 0.65, 1600.0 * delta)
		else:
			depth_vel = move_toward(depth_vel, 0.0, 1800.0 * delta)

		if absf(dx) > attack_range * 0.85 or not in_z_range:
			is_circling = false
			if absf(dx) > attack_range * 0.85:
				velocity.x = float(runtime.facing) * move_speed
			else:
				velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
			animator.play(&"Run")
		else:
			if _attack_cooldown_frames <= 0 and player_reachable_y:
				var is_elite := archetype in [Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN]
				if CombatDirector.request_attack_token(my_id, is_elite):
					_token_denied_frames = 0
					is_circling = false
					_start_enemy_attack()
					return
				_token_denied_frames = 18
				if is_circler and in_circle_range:
					want_circle = true
				else:
					# Denied token: stay aggressively close and press in instead of drifting back passively
					is_circling = false
					var press_vx := float(runtime.facing) * 65.0 if absf(dx) > 68.0 else -float(runtime.facing) * 24.0
					velocity.x = move_toward(velocity.x, press_vx, 1400.0 * delta)
					animator.play(&"Run")
			else:
				is_circling = false
				velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
				animator.play(&"Idle")

	if want_circle:
		is_circling = true
		var eff_bounds := _get_effective_bounds()
		var eff_half_w := eff_bounds.half_width
		if eff_bounds.gates_locked:
			eff_half_w = minf(eff_half_w, minf(absf(eff_bounds.left_gate_x), absf(eff_bounds.right_gate_x)))
		var slot := CirclingRing.compute_slot(
			my_id,
			global_position,
			depth_z,
			target_player.global_position,
			target_player.depth_z,
			melee_siblings,
			eff_half_w,
			on_elevated,
			CombatDirector.physics_frame,
			_circling_side
		)
		_circling_side = int(slot.get("side", _circling_side))
		var target_x := float(slot.get("target_x", global_position.x))
		var target_z := float(slot.get("target_z", depth_z))
		_circling_slot = Vector2(target_x, target_z)
		var slot_dx := target_x - global_position.x
		var slot_dz := target_z - depth_z
		var circle_vx := clampf(slot_dx * 4.5, -move_speed * 0.72, move_speed * 0.72) if absf(slot_dx) > 10.0 else 0.0
		var circle_vz := clampf(slot_dz * 4.0, -move_speed * 0.58, move_speed * 0.58) if absf(slot_dz) > 8.0 else 0.0
		velocity.x = move_toward(velocity.x, circle_vx, 1400.0 * delta)
		depth_vel = move_toward(depth_vel, circle_vz, 1400.0 * delta)
		if absf(velocity.x) > 18.0 or absf(depth_vel) > 18.0:
			animator.play(&"Run")
		else:
			animator.play(&"Idle")

	# 2.5D (X, Z) crowd-spacing repulsion: spread enemy packs naturally across depth lanes
	var sep := _compute_sibling_repulsion_xz()
	if absf(sep.x) > 0.1:
		velocity.x += sep.x
	if absf(sep.y) > 0.1:
		if not (on_elevated and ((depth_z <= DepthPlane.PLATFORM_Z_MIN + 6.0 and sep.y < 0.0) or (depth_z >= DepthPlane.PLATFORM_Z_MAX - 6.0 and sep.y > 0.0))):
			depth_vel += sep.y

	velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)


func _is_melee_ground_circler() -> bool:
	if self is ChapterBoss:
		return false
	return archetype in [Archetype.STRIKER_GRUNT, Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN]


func _collect_melee_ground_siblings() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var parent := get_parent()
	if parent == null:
		return result
	var my_py := get_plane_y()
	for sibling: Node in parent.get_children():
		if sibling == self or not (sibling is EnemyController) or (sibling is ChapterBoss):
			continue
		var other := sibling as EnemyController
		if other.state == State.DEAD:
			continue
		if other.archetype not in [Archetype.STRIKER_GRUNT, Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN]:
			continue
		if absf(other.get_plane_y() - my_py) > 48.0:
			continue
		var oid := other.get_instance_id()
		result.append({
			"id": oid,
			"x": other.global_position.x,
			"z": other.depth_z,
			"side": other._circling_side,
			"has_token": CombatDirector.has_attack_token(oid),
		})
	return result


func _compute_sibling_repulsion_xz() -> Vector2:
	var parent := get_parent()
	if parent == null:
		return Vector2.ZERO
	var push := Vector2.ZERO
	var my_py := get_plane_y()
	for sibling: Node in parent.get_children():
		if sibling == self or not (sibling is EnemyController):
			continue
		var other := sibling as EnemyController
		if other.state == State.DEAD or other.archetype == Archetype.SKY_TENGU:
			continue
		if absf(other.get_plane_y() - my_py) > 48.0:
			continue
		var sdx := global_position.x - other.global_position.x
		var sdz := depth_z - other.depth_z
		var dist_vec := Vector2(sdx, sdz * 1.15)
		var dist := dist_vec.length()
		if dist < 48.0:
			var dir := dist_vec / dist if dist >= 1.0 else Vector2(
				1.0 if get_instance_id() > other.get_instance_id() else -1.0,
				0.65 if (get_instance_id() % 2 == 0) else -0.65
			).normalized()
			var mag := (48.0 - dist) * 3.8
			push.x += dir.x * mag
			push.y += dir.y * mag * 0.85
	return Vector2(clampf(push.x, -140.0, 140.0), clampf(push.y, -110.0, 110.0))


func _tick_sky_tengu_approach(delta: float, dx: float, _dy: float) -> void:
	var hover_target_y := _hover_base_y + sin(float(CombatDirector.physics_frame) * 0.08 + float(get_instance_id() % 7)) * 16.0
	var my_plane_y := get_plane_y()
	velocity.y = clampf((hover_target_y - my_plane_y) * 5.2, -260.0, 260.0)
	var dz := target_player.depth_z - depth_z
	depth_vel = move_toward(depth_vel, clampf(dz * 3.2, -move_speed * 0.75, move_speed * 0.75), 900.0 * delta)
	var adx := absf(dx)
	if adx > 240.0:
		velocity.x = move_toward(velocity.x, float(runtime.facing) * move_speed, 900.0 * delta)
	elif adx < 135.0:
		velocity.x = move_toward(velocity.x, -float(runtime.facing) * move_speed * 0.75, 900.0 * delta)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 800.0 * delta)
	animator.play(&"Jump")

	if _attack_cooldown_frames <= 0 and absf(my_plane_y - hover_target_y) < 65.0:
		if adx <= 300.0 and CombatDirector.request_attack_token(get_instance_id(), false):
			_ranged_shot_queued = false
			_start_enemy_attack()
		elif adx > 180.0 and adx <= 540.0 and CombatDirector.request_ranged_token(get_instance_id()):
			_ranged_shot_queued = true
			_start_enemy_attack()


func _tick_bow_ashigaru_approach(delta: float, dx: float, _dy: float) -> void:
	var adx := absf(dx)
	var on_elevated := get_plane_y() < CombatArena.FLOOR_Y - 24.0
	# Evasive back-hop if player rushes into melee range!
	if _grounded_25d and adx <= 115.0 and _bow_backhop_cooldown <= 0:
		var away := -runtime.facing
		var margin := arena_half_width - 96.0
		if not ((away < 0 and global_position.x < -margin) or (away > 0 and global_position.x > margin)):
			_bow_backhop_cooldown = 68
			velocity = Vector2(float(away) * 380.0, -240.0)
			depth_vel = 0.0
			runtime.is_grounded = false
			_grounded_25d = false
			_enter_state(State.LEAPING)
			return

	if is_arrow_caller:
		# Arrow callers hold their post and channel the rain; CombatArena's ArrowRainController
		# owns their volley cadence. They never request a normal ranged token.
		velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)
		depth_vel = move_toward(depth_vel, 0.0, 1600.0 * delta)
		if target_player != null and absf(dx) > 4.0:
			runtime.facing = 1 if dx > 0.0 else -1
			animator.set_facing(runtime.facing)
		animator.play(&"Idle")
		velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		return

	if on_elevated:
		depth_vel = move_toward(depth_vel, 0.0, 1600.0 * delta)
	else:
		var dz := target_player.depth_z - depth_z
		if absf(dz) > 22.0:
			depth_vel = move_toward(depth_vel, signf(dz) * move_speed * 0.48, 1200.0 * delta)
		else:
			depth_vel = move_toward(depth_vel, 0.0, 1600.0 * delta)

	if adx > attack_range:
		velocity.x = float(runtime.facing) * move_speed
		animator.play(&"Run")
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1600.0 * delta)
		animator.play(&"Idle")
		if _attack_cooldown_frames <= 0 and adx >= 85.0 and _grounded_25d:
			if CombatDirector.request_ranged_token(get_instance_id()):
				_ranged_shot_queued = true
				_start_enemy_attack()

	velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)


func _tick_reward_sprite_approach(delta: float, dx: float, _dy: float) -> void:
	if _reward_hop_cd > 0:
		_reward_hop_cd -= 1
	var adx := absf(dx)
	var wall_limit := arena_half_width - 135.0
	if global_position.x <= -wall_limit:
		_reward_dart_dir = 1
	elif global_position.x >= wall_limit:
		_reward_dart_dir = -1
	elif adx < 135.0:
		_reward_dart_dir = -1 if dx >= 0.0 else 1
	elif adx > 310.0:
		_reward_dart_dir = 1 if dx >= 0.0 else -1
	elif _state_frame % 75 == 0:
		_reward_dart_dir = -_reward_dart_dir

	runtime.facing = _reward_dart_dir
	animator.set_facing(runtime.facing)
	velocity.x = move_toward(velocity.x, float(_reward_dart_dir) * move_speed, 1800.0 * delta)
	var weave_z := clampf(
		sin(float(CombatDirector.physics_frame) * 0.045 + float(get_instance_id() % 11)) * 46.0,
		DepthPlane.MIN_Z + 12.0,
		DepthPlane.MAX_Z - 12.0
	)
	depth_vel = move_toward(depth_vel, clampf((weave_z - depth_z) * 2.8, -145.0, 145.0), 1200.0 * delta)
	if _grounded_25d:
		if _reward_hop_cd <= 0 and adx < 240.0:
			_reward_hop_cd = 62
			velocity.y = -470.0
			runtime.is_grounded = false
			_grounded_25d = false
			animator.play(&"Jump")
			if afterimage_pool != null and animator != null:
				afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 0.88, 0.36, 0.72), 0.22)
		else:
			velocity.y = 18.0
			animator.play(&"Run")
	else:
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		animator.play(&"Jump" if velocity.y < 0.0 else &"Fall")
	if _state_frame % 12 == 0 and afterimage_pool != null and animator != null:
		afterimage_pool.spawn_ghost(animator.sprite, Color(1.0, 0.86, 0.34, 0.44), 0.16)


func _tick_jump_telegraph(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 1800.0 * delta)
	velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"Idle")
	animator.set_squash_stretch(1.24, 0.76, runtime.facing)
	if _state_frame >= 7:
		if target_player != null:
			var dx := target_player.global_position.x - global_position.x
			runtime.facing = 1 if dx >= 0.0 else -1
			animator.set_facing(runtime.facing)
		velocity = Vector2(float(runtime.facing) * 265.0, -685.0)
		runtime.is_grounded = false
		_grounded_25d = false
		_jump_cooldown_frames = 45
		if slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 0.65)
		_enter_state(State.LEAPING)


func _tick_leaping(delta: float) -> void:
	velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	if target_player != null and target_player.get_plane_y() < CombatArena.FLOOR_Y - 40.0:
		var plat_z := clampf(target_player.depth_z, DepthPlane.PLATFORM_Z_MIN + 4.0, DepthPlane.PLATFORM_Z_MAX - 4.0)
		depth_vel = move_toward(depth_vel, clampf((plat_z - depth_z) * 4.0, -180.0, 180.0), 1200.0 * delta)
	else:
		depth_vel = move_toward(depth_vel, 0.0, 1200.0 * delta)
	animator.play(&"Jump" if velocity.y < 0.0 else &"Fall")
	if _grounded_25d and _state_frame >= 6:
		if slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 0.55)
		_enter_state(State.APPROACH)


func _tick_evade_backstep(delta: float) -> void:
	velocity.x = float(_evade_dir) * 620.0
	depth_vel = move_toward(depth_vel, 0.0, 1800.0 * delta)
	velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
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
	_swing_hit_player = false
	_swing_eligible = _is_whiff_eligible()
	_swing_pending_judge = false
	_telegraph_glint_fired = false
	_enter_state(State.ATTACK_TELEGRAPH)
	animator.play(&"Attack1", true)


func _tick_attack_telegraph(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 1800.0 * delta)
	if archetype == Archetype.SKY_TENGU:
		velocity.y = move_toward(velocity.y, -48.0 if _state_frame < 12 else 0.0, 900.0 * delta)
	else:
		velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.set_normalized_frame(clampf(float(_state_frame) / float(telegraph_frames) * 0.55, 0.0, 0.55))
	animator.set_squash_stretch(0.90, 1.08, runtime.facing)

	# BowAshigaru / SkyTengu ranged aim tracking (tracks first 24f, locks final 12f so player can cleanly dodge!)
	if _ranged_shot_queued and target_player != null:
		var origin_plane := Vector2(global_position.x + float(runtime.facing) * 20.0, get_plane_y() - 56.0)
		var target_plane := Vector2(target_player.global_position.x, target_player.get_plane_y() - 48.0)
		var lock_frame := maxi(6, telegraph_frames - 12)
		if _state_frame <= lock_frame:
			_aim_locked = false
			var raw_dir := target_plane - origin_plane
			_aim_dir = raw_dir.normalized() if raw_dir.length_squared() > 1.0 else Vector2(float(runtime.facing), 0.0)
			var proj_speed := 540.0 if archetype == Archetype.SKY_TENGU else 740.0
			var flight_t := clampf(raw_dir.length() / proj_speed, 0.12, 1.2)
			_aim_depth_vel = clampf((target_player.depth_z - depth_z) / flight_t, -260.0, 260.0)
			runtime.facing = 1 if _aim_dir.x >= 0.0 else -1
			animator.set_facing(runtime.facing)
		else:
			_aim_locked = true

	var glint_at := maxi(4, telegraph_frames - 12) if _ranged_shot_queued else int(telegraph_frames * 0.45)
	if not _telegraph_glint_fired and _state_frame >= glint_at:
		_telegraph_glint_fired = true
		var glint_pos := global_position + Vector2(22.0 * float(runtime.facing), -76.0)
		animator.trigger_hit_flash(3, Color(1.0, 0.16, 0.27, 1.0))
		CombatDirector.telegraph_pinged.emit(self, glint_pos)
		if slash_vfx != null:
			slash_vfx.spawn_telegraph_glint(glint_pos)

	if _state_frame >= telegraph_frames:
		if archetype == Archetype.SKY_TENGU and not _ranged_shot_queued and target_player != null:
			var target_plane := Vector2(target_player.global_position.x, target_player.get_plane_y() - 32.0)
			var my_plane := Vector2(global_position.x, get_plane_y())
			var dive_vec := target_plane - my_plane
			var dive_dist := maxf(1.0, dive_vec.length())
			_dive_velocity = (dive_vec / dive_dist if dive_dist > 1.0 else Vector2(float(runtime.facing), 0.6)) * 560.0
			var dive_t := clampf(dive_dist / 560.0, 0.18, 0.75)
			_dive_depth_vel = clampf((target_player.depth_z - depth_z) / dive_t, -280.0, 280.0)
		_enter_state(State.ATTACK_ACTIVE)


func _tick_attack_active(delta: float) -> void:
	if _ranged_shot_queued:
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
		depth_vel = move_toward(depth_vel, 0.0, 1400.0 * delta)
		if archetype != Archetype.SKY_TENGU:
			velocity.y = 0.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
		else:
			velocity.y = move_toward(velocity.y, 0.0, 900.0 * delta)
		animator.set_normalized_frame(0.78)
		if _state_frame == 1:
			_fire_projectile()
		if _state_frame >= 4:
			_ranged_shot_queued = false
			_aim_locked = false
			_enter_state(State.ATTACK_RECOVERY)
		return

	if archetype == Archetype.SKY_TENGU:
		velocity = _dive_velocity
		depth_vel = _dive_depth_vel
		animator.set_normalized_frame(0.78)
		animator.set_squash_stretch(1.18, 0.86, runtime.facing)
		if _state_frame % 3 == 0 and afterimage_pool != null and animator != null:
			afterimage_pool.spawn_ghost(animator.sprite, Color(0.95, 0.22, 0.44, 0.72), 0.20)
	else:
		velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
		depth_vel = move_toward(depth_vel, 0.0, 1400.0 * delta)
		velocity.y = 0.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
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

	if _state_frame >= active_frames or (archetype == Archetype.SKY_TENGU and _grounded_25d):
		hitbox.deactivate()
		if _swing_eligible:
			_swing_pending_judge = true
		animator.reset_transform_scale(runtime.facing)
		_enter_state(State.ATTACK_RECOVERY)


func _fire_projectile() -> void:
	var kind := Projectile.Kind.FEATHER_DART if archetype == Archetype.SKY_TENGU else Projectile.Kind.ARROW
	_launch_projectile(kind, _aim_dir, _aim_depth_vel)


func _launch_projectile(kind: Projectile.Kind, direction: Vector2, p_depth_vel: float = 0.0) -> void:
	if projectile_container == null:
		return
	var proj := Projectile.new()
	proj.kind = kind
	var speed := 740.0
	match kind:
		Projectile.Kind.FEATHER_DART:
			speed = 540.0
		Projectile.Kind.EMBER_ORB:
			speed = 520.0
		Projectile.Kind.MOON_WAVE:
			speed = 640.0
		_:
			speed = 740.0
	proj.velocity = direction * speed
	proj.depth_z = depth_z
	proj.depth_vel = p_depth_vel
	proj.damage = attack_damage
	proj.owner_enemy = self
	proj.attack_instance_id = runtime.active_attack_instance_id
	proj.target_player = target_player
	proj.enemy_container = get_parent()
	proj.prop_container = prop_container
	proj.slash_vfx = slash_vfx
	proj.arena_half_width = arena_half_width
	var launch_y := -74.0 if kind == Projectile.Kind.EMBER_ORB else -56.0
	proj.global_position = global_position + Vector2(float(runtime.facing) * 28.0, launch_y)
	projectile_container.add_child(proj)
	CombatDirector.swing_started.emit(self, &"feather_dart" if kind != Projectile.Kind.ARROW else &"arrow")
	if slash_vfx != null:
		slash_vfx.spawn_spark_burst(proj.global_position, direction * 160.0, 6, Color(1.0, 0.92, 0.78), Color(1.0, 0.34, 0.34))


func _tick_attack_recovery(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 1800.0 * delta)
	if archetype == Archetype.SKY_TENGU:
		velocity.y = move_toward(velocity.y, 0.0, 1200.0 * delta)
	else:
		velocity.y = 0.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.set_normalized_frame(0.95)
	if _state_frame >= recovery_frames:
		match archetype:
			Archetype.STRIKER_GRUNT:
				_attack_cooldown_frames = 18
			Archetype.SHADOW_RONIN:
				_attack_cooldown_frames = 20
			Archetype.SKY_TENGU:
				_attack_cooldown_frames = 24
			Archetype.BOW_ASHIGARU:
				_attack_cooldown_frames = 30
			_:
				_attack_cooldown_frames = 32
		_enter_state(State.IDLE)


func _tick_ground_hitstun(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1400.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 1600.0 * delta)
	velocity.y = 18.0 if _grounded_25d else minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	animator.play(&"TakeHit")
	runtime.hitstun_frames -= 1
	if runtime.hitstun_frames <= 0:
		_enter_state(State.IDLE)


func _tick_air_juggled(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 260.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 800.0 * delta)
	var grav_scale := runtime.juggle_gravity_scale()
	velocity.y = minf(velocity.y + GRAVITY * grav_scale * delta, MAX_FALL_SPEED)
	animator.play(&"TakeHit" if velocity.y < 0.0 else &"Fall")
	animator.set_lean_angle(clampf(-velocity.y / 1350.0, -0.34, 0.34) * float(runtime.facing))


func _tick_slammed_fall(delta: float) -> void:
	depth_vel = move_toward(depth_vel, 0.0, 1000.0 * delta)
	velocity.y = minf(velocity.y + GRAVITY * 1.9 * delta, 1200.0)
	animator.play(&"Fall")
	animator.set_lean_angle(0.42 * float(runtime.facing))


func _tick_ground_bounce(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 320.0 * delta)
	depth_vel = move_toward(depth_vel, 0.0, 1000.0 * delta)
	velocity.y = minf(velocity.y + GRAVITY * 1.15 * delta, MAX_FALL_SPEED)
	animator.play(&"TakeHit")
	animator.set_lean_angle(clampf(-velocity.y / 1100.0, -0.38, 0.38) * float(runtime.facing))


func _tick_knockdown(delta: float) -> void:
	velocity.x = move_toward(velocity.x, 0.0, 1800.0 * delta)
	depth_vel = 0.0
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
	depth_vel = 0.0
	velocity.y = 0.0
	animator.play(&"Idle")
	if _state_frame >= WAKEUP_INVULN_FRAMES:
		if runtime.max_poise > 0 and runtime.poise_broken_frames <= 0:
			runtime.poise = runtime.max_poise
			_whiff_backbreak_used = false
		_enter_state(State.IDLE)


func _enter_state(next_state: State) -> void:
	state = next_state
	_state_frame = 0
	if next_state != State.APPROACH:
		is_circling = false
		_token_denied_frames = 0
	if next_state not in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		CombatDirector.release_attack_token(get_instance_id())
		CombatDirector.release_ranged_token(get_instance_id())
		_aim_locked = false
		_ranged_shot_queued = false
	if next_state != State.ATTACK_ACTIVE and hitbox != null:
		hitbox.deactivate()
	if animator != null:
		animator.reset_transform_scale(runtime.facing)


func mark_back_exposed(frames: int = 45) -> void:
	runtime.exposed_back_frames = maxi(runtime.exposed_back_frames, frames)
	queue_redraw()


## Blade Clash stagger (拼刀弹反): cancels enemy's active swing, shatters heavy poise, and opens a wide punish window!
func receive_blade_clash(player_facing: int, poise_dmg: int = 45) -> Dictionary:
	hitbox.deactivate()
	CombatDirector.release_attack_token(get_instance_id())
	CombatDirector.release_ranged_token(get_instance_id())
	runtime.poise_recover_delay_frames = POISE_RECOVER_DELAY_FRAMES
	var poise_broken_now := false
	if runtime.max_poise > 0 and runtime.poise > 0 and not _dummy_poise_locked():
		runtime.poise = maxi(0, runtime.poise - poise_dmg)
		if runtime.poise == 0:
			poise_broken_now = true
			runtime.poise_broken_frames = POISE_BREAK_VULN_FRAMES
			CombatDirector.poise_broken.emit(self, global_position + Vector2(0.0, -56.0))
	runtime.hitstun_frames = 28
	runtime.hitstop_frames = SettingsManager.scale_hitstop(8)
	velocity = Vector2(float(player_facing) * 280.0, -70.0 if _grounded_25d else -180.0)
	_enter_state(State.GROUND_HITSTUN if _grounded_25d else State.AIR_JUGGLED)
	if animator != null:
		animator.trigger_hit_flash(4, Color(1.0, 0.90, 0.42, 1.0))
		animator.impulse_squash(0.80, 1.22)
		animator.set_lean_angle(-0.28 * float(player_facing))
		animator.play(&"TakeHit", true)
	return {"poise_broken": poise_broken_now}


## M3 Burning Oil HazardZone DoT: deals steady poise + HP burn and locks poise auto-recovery!
func apply_burn_tick(dmg: int, poise_dmg: int, source_allegiance: int = HazardZone.Allegiance.NEUTRAL) -> bool:
	if state == State.DEAD or runtime.invuln_frames > 0:
		return false
	var broke_poise := false
	runtime.poise_recover_delay_frames = POISE_RECOVER_DELAY_FRAMES
	runtime.hp = maxi(_minimum_hp(), runtime.hp - maxi(1, dmg))
	if animator != null:
		animator.trigger_hit_flash(2, Color(1.0, 0.56, 0.18, 1.0))
	if runtime.max_poise > 0 and runtime.poise > 0 and not _dummy_poise_locked():
		runtime.poise = maxi(0, runtime.poise - poise_dmg)
		if runtime.poise == 0:
			runtime.poise_broken_frames = POISE_BREAK_VULN_FRAMES
			CombatDirector.poise_broken.emit(self, global_position + Vector2(0.0, -56.0))
			broke_poise = true
			CombatDirector.hazard_poise_broken.emit(self, source_allegiance)
	if runtime.hp <= 0 and archetype != Archetype.TRAINING_DUMMY:
		_dead_cleanup_frames = 0
		last_hit_move_id = &""
		_enter_state(State.DEAD)
		animator.play(&"Death", true)
		CombatDirector.enemy_defeated.emit(self, global_position + Vector2(0.0, -48.0))
	return broke_poise


## Wave 5 三圣借势 (F2): poise-only borrow damage (hammer ignite / lantern chip).
## Mirrors apply_burn_tick's DEAD/invuln guards, never touches HP, and never emits
## hazard_poise_broken (that channel feeds Fire-Oil seal counters in CombatArena).
## Returns true only when this call broke poise (mirrors apply_burn_tick).
func apply_borrow_poise_damage(amount: int) -> bool:
	if state == State.DEAD or runtime.invuln_frames > 0 or amount <= 0 or _dummy_poise_locked():
		return false
	if runtime.max_poise <= 0 or runtime.poise <= 0:
		return false
	runtime.poise_recover_delay_frames = POISE_RECOVER_DELAY_FRAMES
	runtime.poise = maxi(0, runtime.poise - amount)
	if runtime.poise == 0:
		runtime.poise_broken_frames = POISE_BREAK_VULN_FRAMES
		CombatDirector.poise_broken.emit(self, global_position + Vector2(0.0, -56.0))
		return true
	return false


## Wave 5 三圣借势 (F2): forced poise break for the Crimson moon eclipse.
## Same DEAD/invuln guards; clears poise, opens the standard 300f break window,
## resets exec pips, and emits poise_broken only on a fresh break (a refresh of an
## already-open window stays silent so InkRecorder poise_breaks is not inflated).
## Never emits hazard_poise_broken. Returns true when the break landed.
func apply_force_poise_break() -> bool:
	if state == State.DEAD or runtime.invuln_frames > 0 or _dummy_poise_locked():
		return false
	if runtime.max_poise <= 0:
		return false
	var was_broken := runtime.poise == 0 and runtime.poise_broken_frames > 0
	runtime.poise = 0
	runtime.poise_broken_frames = POISE_BREAK_VULN_FRAMES
	runtime.poise_recover_delay_frames = POISE_RECOVER_DELAY_FRAMES
	break_exec_hits = 0
	if not was_broken:
		CombatDirector.poise_broken.emit(self, global_position + Vector2(0.0, -56.0))
	return true


func _minimum_hp() -> int:
	return 1 if archetype == Archetype.TRAINING_DUMMY else 0


func is_air_chase_target() -> bool:
	return archetype == Archetype.SKY_TENGU


func is_elite() -> bool:
	return archetype in [Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN]


func get_upcoming_attack_rect() -> Rect2:
	var center := global_position + Vector2(attack_box_offset.x * float(runtime.facing), attack_box_offset.y)
	return Rect2(center - attack_box_size * 0.5, attack_box_size)


func get_upcoming_attack_depth_z() -> float:
	return depth_z


func get_upcoming_attack_z_band() -> float:
	return DepthPlane.Z_DEFLECT_BAND


func has_super_armor_poise() -> bool:
	# Elites (ArmoredGuard, ShadowRonin) & hovering SkyTengu resist hitstun while poise holds;
	# Light ground mobs (StrikerGrunt, BowAshigaru) carry a breakable Posture bar without super-armor!
	return archetype in [Archetype.ARMORED_GUARD, Archetype.SHADOW_RONIN, Archetype.SKY_TENGU]


func get_break_exec_threshold() -> int:
	if is_elite():
		return ELITE_BREAK_EXEC_HITS
	if archetype in [Archetype.STRIKER_GRUNT, Archetype.BOW_ASHIGARU, Archetype.SKY_TENGU]:
		return MOB_BREAK_EXEC_HITS
	return 0


func receive_hit(effect: HitEffectData, attacker_facing: int, move_id: StringName, attacker_pos: Vector2 = Vector2.ZERO, extra_poise_mult: float = 1.0) -> Dictionary:
	if state == State.DEAD:
		return {"ignored": true, "launched": false, "poise_broken": false, "armor_held": false, "attacker_hitstop": 0}
	# Invuln authority for direct AoE/projectile callers that bypass hurtbox.monitorable
	# (wakeup, Ronin evade, Boss phase-2). KNOCKDOWN OTG stays exempt: melee allow_otg
	# already bypasses monitorable there, and invuln_frames is never set during KNOCKDOWN.
	if runtime.invuln_frames > 0 and state != State.KNOCKDOWN:
		return {"ignored": true, "launched": false, "poise_broken": false, "armor_held": false, "attacker_hitstop": 0}
	if state == State.KNOCKDOWN:
		if not effect.hits_otg or _otg_used:
			return {"ignored": true, "launched": false, "poise_broken": false, "armor_held": false, "attacker_hitstop": 0}
		_otg_used = true
	last_hit_move_id = move_id

	var exec_threshold := get_break_exec_threshold()
	var already_poise_broken := exec_threshold > 0 and runtime.poise == 0 and runtime.poise_broken_frames > 0
	_idle_since_hit_frames = 0
	runtime.poise_recover_delay_frames = POISE_RECOVER_DELAY_FRAMES

	# Rapid Poise-Break Multipliers:
	# Path 1: Counter-Break (2.2x poise & 1.25x dmg when striking enemy during ATTACK_TELEGRAPH with heavy/breaker!)
	var is_light_string := move_id in [&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5"]
	var is_counter_break := (not is_light_string) and state == State.ATTACK_TELEGRAPH and _state_frame >= 4 and (effect.poise_damage >= 20 or effect.is_launcher or move_id == &"enemy_step_stomp")
	# Path 3: Back-Break (2.0x poise when genuinely attacking from behind OR after Dash-Through exposure!)
	# Require attacker_pos to be meaningfully behind our center (>= 16px) so light-attack lunge overlap never grants free Back-Break!
	var struck_from_behind := attacker_facing == runtime.facing and (attacker_pos == Vector2.ZERO or (attacker_pos.x - global_position.x) * float(runtime.facing) < -16.0)
	var is_back_break := (not is_counter_break) and (runtime.exposed_back_frames > 0 or (struck_from_behind and not is_light_string and runtime.max_poise > 0 and runtime.poise > 0))
	if is_back_break:
		runtime.exposed_back_frames = 0
		_whiff_backbreak_used = true
	if is_counter_break:
		runtime.exposed_back_frames = 0

	# Elite Evasive Counter AI (ShadowRonin): backstep-dodges repeated grounded spam when holding poise!
	var ronin_evade_state := state in [State.IDLE, State.APPROACH, State.GROUND_HITSTUN, State.ATTACK_RECOVERY] \
		or (state == State.ATTACK_TELEGRAPH and _state_frame < 10)
	if archetype == Archetype.SHADOW_RONIN and runtime.poise > 0 and _evade_cooldown_frames <= 0 and (_grounded_25d or runtime.is_grounded) \
		and ronin_evade_state \
		and not is_counter_break and not is_back_break \
		and move_id not in [&"flash_counter", &"ground_iaido_hold_y", &"enemy_step_stomp", &"prop_shatter"]:
		_spam_pressure_count += 1
		_spam_decay_frames = 85
		if _spam_pressure_count >= 2:
			_spam_pressure_count = 0
			_evade_cooldown_frames = 140
			runtime.invuln_frames = 10
			var away_dir := attacker_facing # Away from attacker facing +1 is +1 (right); flip if near wall!
			var wall_margin := arena_half_width - 150.0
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
	# Heavy iron armor resists mindless frontal light-spam poise chipping (rewards heavy/breaker/counter/back-break/skills!)
	if poise_mult == 1.0 and runtime.max_poise >= 60 and move_id in [&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5"]:
		poise_mult = 0.45
	var effective_poise_dmg := int(round(float(effect.poise_damage + bonus_poise) * poise_mult * extra_poise_mult))

	# Armored Guard Mitigation (0.45x while super-armor holds) vs Poise-Broken Amplification (1.35x)
	# Creates a clean 3.0x DPS incentive rewarding intentional poise-break over mindless light-mashing!
	var dmg_mult := 1.0
	var armor_will_hold := has_super_armor_poise() and runtime.max_poise > 0 and runtime.poise > effective_poise_dmg and not is_counter_break
	if armor_will_hold:
		dmg_mult *= 0.45
	elif runtime.max_poise > 0 and runtime.poise_broken_frames > 0:
		dmg_mult *= 1.35
	if is_counter_break:
		dmg_mult *= 1.25
	var actual_damage := maxi(1, int(round(float(effect.damage) * dmg_mult)))

	runtime.hp = maxi(_minimum_hp(), runtime.hp - actual_damage)
	animator.trigger_hit_flash(effect.hit_flash_frames, Color(1.0, 0.38, 0.32) if is_counter_break else Color.WHITE)
	if effect.is_launcher:
		animator.impulse_squash(0.76, 1.28)
		animator.set_lean_angle(-0.30 * float(attacker_facing))
	elif effect.is_ground_slam:
		animator.impulse_squash(1.26, 0.76)
	else:
		animator.impulse_squash(0.84, 1.18)
		animator.set_lean_angle(-0.22 * float(attacker_facing))

	var attacker_hitstop := effect.hitstop_frames + (3 if is_counter_break else 0)
	var launched := false
	var poise_broken_now := false

	if runtime.max_poise > 0 and runtime.poise > 0 and not _dummy_poise_locked():
		runtime.poise = maxi(0, runtime.poise - effective_poise_dmg)
		if runtime.poise == 0:
			poise_broken_now = true
			break_exec_hits = 0
			runtime.poise_broken_frames = POISE_BREAK_VULN_FRAMES
			attacker_hitstop = maxi(attacker_hitstop, 9 if is_elite() else 5)
			animator.trigger_hit_flash(5, Color(1.0, 0.86, 0.26, 1.0))
		elif runtime.hp > 0 and has_super_armor_poise() and not is_counter_break:
			var armor_hs := mini(3, effect.hitstop_frames)
			runtime.hitstop_frames = maxi(runtime.hitstop_frames, SettingsManager.scale_hitstop(armor_hs))
			return {
				"launched": false, "poise_broken": false, "armor_held": true,
				"counter_break": false, "back_break": is_back_break, "actual_damage": actual_damage,
				"attacker_hitstop": armor_hs,
			}

	# Poise-Break Execution Finisher (破韧连击终结):
	# - Bosses (ChapterBoss): 15 follow-up hits NEVER kill; deal heavy extra HP damage (>= 1 HP floor) and reset seals!
	# - Elites (ArmoredGuard / ShadowRonin / Bounty Elites): 15 follow-up hits = Execution KO + 0.36s bullet-time!
	# - Mobs (StrikerGrunt / BowAshigaru / SkyTengu): 7 follow-up hits = Execution KO + 0.22s mini bullet-time!
	if already_poise_broken and runtime.hp > 0:
		break_exec_hits = mini(exec_threshold, break_exec_hits + 1)
		_break_pip_pop_frames = 10
		if break_exec_hits == exec_threshold - 1 and animator != null:
			animator.trigger_aura(Color(1.0, 0.22, 0.28, 1.0), 0.55)
		elif break_exec_hits >= exec_threshold:
			var exec_pos := global_position + Vector2(0.0, -54.0)
			if self is ChapterBoss:
				var bonus_dmg := maxi(1, int(round(float(runtime.max_hp) * BOSS_BREAK_BURST_HP_RATIO)))
				var floor_hp := maxi(1, _minimum_hp())
				var hp_before := runtime.hp
				runtime.hp = maxi(floor_hp, runtime.hp - bonus_dmg)
				var dealt_bonus := maxi(0, hp_before - runtime.hp)
				actual_damage += dealt_bonus
				break_exec_hits = 0
				attacker_hitstop = maxi(attacker_hitstop, 9)
				runtime.hitstop_frames = SettingsManager.scale_hitstop(attacker_hitstop)
				animator.trigger_hit_flash(6, Color(1.0, 0.54, 0.22, 1.0))
				animator.trigger_aura(Color(1.0, 0.78, 0.28, 1.0), 0.72)
				velocity = Vector2(float(attacker_facing) * 240.0, -140.0)
				_enter_state(State.GROUND_HITSTUN)
				runtime.hitstun_frames = 22
				CombatDirector.trigger_elite_execution_slowmo(self, exec_pos, attacker_facing, true, 0.28, 0.22)
				return {
					"launched": false, "poise_broken": false, "armor_held": false,
					"counter_break": is_counter_break, "back_break": is_back_break,
					"elite_executed": false, "boss_break_burst": true, "boss_bonus_damage": bonus_dmg,
					"executed_is_elite": true,
					"actual_damage": actual_damage, "attacker_hitstop": attacker_hitstop,
				}
			var elite_flag := is_elite()
			actual_damage = maxi(actual_damage, runtime.hp)
			runtime.hp = 0
			attacker_hitstop = maxi(attacker_hitstop, 10 if elite_flag else 7)
			runtime.hitstop_frames = SettingsManager.scale_hitstop(attacker_hitstop)
			velocity = Vector2(float(attacker_facing) * (440.0 if elite_flag else 360.0), -240.0 if elite_flag else -190.0)
			_dead_cleanup_frames = 0
			_enter_state(State.DEAD)
			animator.trigger_hit_flash(6, Color(1.0, 0.24, 0.28, 1.0))
			animator.play(&"Death", true)
			CombatDirector.trigger_elite_execution_slowmo(self, exec_pos, attacker_facing, elite_flag)
			CombatDirector.enemy_defeated.emit(self, exec_pos)
			return {
				"launched": false, "poise_broken": false, "armor_held": false,
				"counter_break": is_counter_break, "back_break": is_back_break,
				"elite_executed": true, "executed_is_elite": elite_flag,
				"actual_damage": actual_damage, "attacker_hitstop": attacker_hitstop,
			}

	if runtime.hp <= 0 and archetype != Archetype.TRAINING_DUMMY:
		runtime.hitstop_frames = SettingsManager.scale_hitstop(attacker_hitstop)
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

	# M1 Asymmetric Hitstop: heavy strikes (>= 5f) freeze target +2f longer than attacker
	# so the player enjoys snappy jump-cancel / dash-cancel tempo leadership!
	var target_hitstop := SettingsManager.scale_hitstop(attacker_hitstop + (2 if effect.hitstop_frames >= 5 else 0))
	runtime.hitstop_frames = target_hitstop
	hitbox.deactivate()
	if effect.causes_wall_bounce:
		_wall_bounce_armed = true

	var is_airborne_target := (not _grounded_25d) or state in [State.LAUNCHED, State.AIR_JUGGLED, State.GROUND_BOUNCE, State.SLAMMED_FALL]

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
		_grounded_25d = false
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


func _is_whiff_eligible() -> bool:
	if _whiff_backbreak_used:
		return false
	if _ranged_shot_queued:
		return false
	if telegraph_frames < 12:
		return false
	if _get_attack_z_band() > 46.0:
		return false
	if archetype in [Archetype.TRAINING_DUMMY, Archetype.REWARD_SPRITE, Archetype.SKY_TENGU]:
		return false
	return true


func _judge_whiff_now() -> void:
	if not _swing_eligible:
		return
	if _swing_hit_player:
		return
	if target_player == null or target_player.state == PlayerController.State.DEAD:
		return
	if not target_player.hurtbox.monitorable:
		return
	var atk_rect: Rect2 = hitbox.get_world_rect()
	var pl_rect: Rect2 = target_player.hurtbox.get_world_rect()
	var in_plane: bool = DepthPlane.to_plane_rect(atk_rect, depth_z).intersects(DepthPlane.to_plane_rect(pl_rect, target_player.depth_z))
	if not in_plane:
		return
	var dz: float = absf(target_player.depth_z - depth_z)
	var band: float = target_player.incoming_z_band(_get_attack_z_band())
	if dz <= band:
		return
	mark_back_exposed(45)
	CombatDirector.whiff_back_exposed.emit(self, global_position + Vector2(0.0, -52.0))


func _resolve_enemy_hitbox() -> void:
	if not hitbox.active or hitbox.current_effect == null or target_player == null:
		return
	if target_player.state == PlayerController.State.DEAD:
		return
	# Order-independent Blade Clash check BEFORE dealing damage to player!
	if target_player.try_clash_enemy_attack(self, hitbox.get_world_rect()):
		return
	if not target_player.hurtbox.monitorable:
		return
	if not DepthPlane.rects_hit_25d(hitbox.get_world_rect(), depth_z, target_player.hurtbox.get_world_rect(), target_player.depth_z, target_player.incoming_z_band(_get_attack_z_band())):
		return
	if not CombatDirector.hit_registry.register_hit(
		get_instance_id(),
		hitbox.attack_instance_id,
		hitbox.segment_index,
		target_player.get_instance_id()
	):
		return
	if target_player.receive_hit(hitbox.current_effect, runtime.facing):
		_swing_hit_player = true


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
	var fill_id := &"bar_fill_gold" if is_reward_bounty else &"bar_fill_red"
	var fill_mod := Color.WHITE if is_reward_bounty else (Color("ff6ca8") if archetype == Archetype.SHADOW_RONIN else Color.WHITE)
	var left := -width * 0.5
	UiAssets.draw_pixel_bar(self, &"bar_gold" if is_reward_bounty else &"bar_track", fill_id, Rect2(left - 2.0, y - 2.0, width + 4.0, 10.0), ratio, Color(1.0, 0.92, 0.65) if is_reward_bounty else Color(0.88, 0.88, 0.94), fill_mod)
	if is_reward_bounty:
		var pulse := 0.86 + 0.14 * sin(float(CombatDirector.physics_frame) * 0.22)
		UiAssets.draw_icon(self, &"bounty_crown", Vector2(0.0, y - 16.0), 22.0 * pulse, Color.WHITE)


func _alignment_display_band() -> float:
	if state in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		return _get_attack_z_band()
	return 40.0


func _alignment_center_z() -> float:
	if state in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		return get_upcoming_attack_depth_z()
	return depth_z


func _alignment_should_skip_draw() -> bool:
	# Only the attack states consult `move` — in non-attack states Boss `move` is stale
	# (e.g. MOON after the swing) and must NOT suppress the default 40 band.
	if state in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		if self is ChapterBoss:
			var boss: ChapterBoss = self as ChapterBoss
			if boss != null and boss.move in [ChapterBoss.Move.MOON, ChapterBoss.Move.MAGMA_PILLARS, ChapterBoss.Move.JUDGEMENT_CUT]:
				return true
		if _alignment_display_band() > 58.0:
			return true
	return false


func _alignment_is_eligible() -> bool:
	if target_player == null or target_player.state == PlayerController.State.DEAD:
		return false
	if state == State.DEAD:
		return false
	if hurtbox == null or not hurtbox.monitorable:
		return false
	if _alignment_should_skip_draw():
		return false
	if not DepthPlane.is_alignment_in_band(target_player.depth_z, _alignment_center_z(), _alignment_display_band()):
		return false
	var dx_abs: float = absf(target_player.global_position.x - global_position.x)
	var dy_abs: float = absf(target_player.get_plane_y() - get_plane_y())
	return DepthPlane.is_alignment_in_range(dx_abs, dy_abs)


func _alignment_ensure_winner() -> void:
	var frame: int = CombatDirector.physics_frame
	if frame == _align_cache_frame:
		return
	var parent: Node = get_parent()
	if parent == null:
		return
	var candidates: Array[Dictionary] = []
	for child: Node in parent.get_children():
		if not (child is EnemyController):
			continue
		var enemy: EnemyController = child as EnemyController
		if enemy == null or not is_instance_valid(enemy):
			continue
		if enemy.state == State.DEAD:
			continue
		if enemy.hurtbox == null or not enemy.hurtbox.monitorable:
			continue
		if not enemy._alignment_is_eligible():
			continue
		var player: PlayerController = enemy.target_player
		if player == null:
			continue
		var dx_abs: float = absf(player.global_position.x - enemy.global_position.x)
		var dy_abs: float = absf(player.get_plane_y() - enemy.get_plane_y())
		var cand: Dictionary = {
			"id": enemy.get_instance_id(),
			"score": DepthPlane.alignment_score(dx_abs, dy_abs),
			"dz_abs": absf(player.depth_z - enemy._alignment_center_z()),
		}
		candidates.append(cand)
	_align_winner_id = DepthPlane.pick_alignment_winner(candidates, _align_prev_id)
	_align_prev_id = _align_winner_id
	_align_cache_frame = frame


func _draw_alignment_band() -> void:
	if not CombatDirector.show_alignment_band:
		return
	if state == State.DEAD:
		return
	if _alignment_should_skip_draw():
		return
	_alignment_ensure_winner()
	var b_disp: float = _alignment_display_band()
	var c_z: float = _alignment_center_z()
	var center: Vector2 = Vector2(0.0, c_z - depth_z)
	var ry: float = b_disp
	var rx: float = clampf(get_upcoming_attack_rect().size.x * 0.5 + 8.0, 40.0, 80.0)
	var is_winner: bool = get_instance_id() == _align_winner_id
	var is_candidate: bool = _alignment_is_eligible()
	var fill_col: Color = Color(0.10, 0.11, 0.16, 0.10)
	var outline_col: Color = Color(0.10, 0.11, 0.16, 0.30)
	var outline_w: float = 1.5
	if is_winner:
		outline_col = Color(1.0, 0.78, 0.24, 0.85 + 0.15 * sin(float(CombatDirector.physics_frame) * 0.35))
		fill_col = Color(1.0, 0.75, 0.20, 0.16)
		outline_w = 2.5
	elif is_candidate:
		fill_col = Color(0.10, 0.11, 0.16, 0.14)
		outline_col = Color(0.10, 0.11, 0.16, 0.5)
	var points: PackedVector2Array = PackedVector2Array()
	for i in range(25):
		var ang: float = TAU * float(i) / 24.0
		points.append(center + Vector2(cos(ang) * rx, sin(ang) * ry))
	if not (self is ChapterBoss):
		draw_colored_polygon(points, fill_col)
	draw_polyline(points, outline_col, outline_w, true)


func _draw() -> void:
	if state == State.DEAD:
		return
	_draw_alignment_band()
	# Floating status bars (HP + segmented Poise + Poise-Broken / Back-Weakpoint / Counter-Telegraph markers)
	var bar_w := 70.0
	var top_y := -130.0 if archetype == Archetype.ARMORED_GUARD else -118.0
	if show_overhead_health:
		_draw_vitality(bar_w, top_y)
	else:
		top_y = -118.0

	if runtime.max_poise > 0 and (show_overhead_health or runtime.poise_broken_frames > 0):
		if runtime.poise > 0:
			var poise_ratio := clampf(float(runtime.poise) / float(runtime.max_poise), 0.0, 1.0)
			UiAssets.draw_pixel_bar(self, &"bar_gold", &"bar_fill_gold", Rect2(-bar_w * 0.5 - 1.0, top_y + 8.0, bar_w + 2.0, 8.0), poise_ratio, Color(0.95, 0.86, 0.68), Color.WHITE)
		elif runtime.poise_broken_frames > 0:
			var pulse := 0.55 + 0.45 * sin(float(CombatDirector.physics_frame) * 0.35)
			UiAssets.draw_pixel_bar(self, &"bar_track", &"bar_fill_white", Rect2(-bar_w * 0.5 - 1.0, top_y + 8.0, bar_w + 2.0, 8.0), 1.0, Color(0.55, 0.96, 1.0), Color(0.28, 0.94, 1.0, pulse))
			var pip_total := get_break_exec_threshold()
			if pip_total > 0:
				# Poise-Break Execution Seals: Mobs = 7 (1 row); Elites / Bosses = 15 (2 compact rows: 7 top + 8 bottom)
				var pop_scale := 1.0 + 0.38 * (float(_break_pip_pop_frames) / 10.0)
				var two_rows := pip_total > 8
				var bot_row_count := 8 if two_rows else pip_total
				var top_row_count := pip_total - bot_row_count if two_rows else 0
				var spacing := 10.5 if two_rows else 11.5
				var base_y := (top_y - 26.0) if is_reward_bounty else (top_y - 14.0)
				for pi in range(pip_total):
					var in_top := two_rows and pi >= bot_row_count
					var row_idx := (pi - bot_row_count) if in_top else pi
					var row_cnt := top_row_count if in_top else bot_row_count
					var px := (float(row_idx) - float(row_cnt - 1) * 0.5) * spacing
					var py := base_y - (10.5 if in_top else 0.0)
					var filled := pi < break_exec_hits
					var final_warn := (not filled) and break_exec_hits == pip_total - 1
					var sz := 8.0 if two_rows else 8.8
					if filled and pi == break_exec_hits - 1 and _break_pip_pop_frames > 0:
						sz *= pop_scale
					elif final_warn:
						sz *= lerpf(0.92, 1.28, pulse)
					var pip_col := Color(1.0, 0.28, 0.30) if (filled and is_elite()) else (Color(1.0, 0.68, 0.22) if filled else (Color(1.0, 0.36, 0.30, pulse) if final_warn else Color(0.26, 0.30, 0.40, 0.85)))
					if self is ChapterBoss and filled:
						pip_col = Color(1.0, 0.78, 0.24)
					UiAssets.draw_frame_tex(self, &"slot_light", Rect2(px - sz * 0.5, py - sz * 0.5, sz, sz), pip_col)

	# Back-Exposure Weakpoint pixel glint sprite (Path 3 Dash-Through Back Break)
	if runtime.exposed_back_frames > 0 and state != State.DEAD:
		var bx := -28.0 * float(runtime.facing)
		var gf := (CombatDirector.physics_frame / 4) % 4
		var gcw := float(FX_GLINT_TEX.get_width()) / 4.0
		var gch := float(FX_GLINT_TEX.get_height())
		draw_texture_rect_region(FX_GLINT_TEX, Rect2(bx - 18.0, -74.0, 36.0, 36.0), Rect2(float(gf) * gcw, 0.0, gcw, gch), Color(1.0, 0.88, 0.32, 0.96))

	# Crimson Counter-Break sprite ring + directional melee danger forecast during telegraph (Path 1 Counter-Break)
	if state == State.ATTACK_TELEGRAPH and _state_frame >= 4 and not (self is ChapterBoss):
		var ct := clampf(float(_state_frame) / float(maxi(1, telegraph_frames)), 0.0, 1.0)
		var rf := clampi(int(floor(ct * 4.0)), 0, 3)
		var rcw := float(FX_RING_TEX.get_width()) / 4.0
		var rch := float(FX_RING_TEX.get_height())
		var sz := lerpf(72.0, 28.0, ct)
		var rc := Vector2(20.0 * float(runtime.facing), -62.0)
		draw_texture_rect_region(FX_RING_TEX, Rect2(rc.x - sz * 0.5, rc.y - sz * 0.5, sz, sz), Rect2(float(rf) * rcw, 0.0, rcw, rch), Color(1.0, 0.26, 0.30, 0.96))
		if not _ranged_shot_queued:
			var warn_local := Rect2(Vector2(attack_box_offset.x * float(runtime.facing), attack_box_offset.y) - attack_box_size * 0.5, attack_box_size)
			var sf := clampi(int(floor(ct * 6.0)), 0, 5)
			var scw := float(FX_SLASH_RED_TEX.get_width()) / 6.0
			var sch := float(FX_SLASH_RED_TEX.get_height())
			var warn_center := warn_local.get_center()
			draw_set_transform(warn_center, 0.0, Vector2(float(runtime.facing) * (warn_local.size.x / maxf(1.0, scw)), warn_local.size.y / maxf(1.0, sch)))
			draw_texture_rect_region(FX_SLASH_RED_TEX, Rect2(-scw * 0.5, -sch * 0.5, scw, sch), Rect2(float(sf) * scw, 0.0, scw, sch), Color(1.0, 0.24, 0.30, 0.22 + 0.42 * ct))
			draw_set_transform(Vector2.ZERO)
			if ct >= 0.52:
				var gc_f := floori(float(CombatDirector.physics_frame) / 3.0) % 4
				var gc_w := float(FX_GLINT_TEX.get_width()) / 4.0
				var gc_h := float(FX_GLINT_TEX.get_height())
				draw_texture_rect_region(FX_GLINT_TEX, Rect2(rc.x - 24.0, rc.y - 24.0, 48.0, 48.0), Rect2(float(gc_f) * gc_w, 0.0, gc_w, gc_h), Color(1.0, 0.88, 0.48, 0.92))

	# Sprite-sheet auras for specialized archetypes (zero hand-drawn wings/bows!)
	if archetype == Archetype.SKY_TENGU:
		var vf := (CombatDirector.physics_frame / 5) % 4
		var vcw := float(FX_VORTEX_TEX.get_width()) / 4.0
		var vch := float(FX_VORTEX_TEX.get_height())
		draw_texture_rect_region(FX_VORTEX_TEX, Rect2(-44.0, -96.0, 88.0, 88.0), Rect2(float(vf) * vcw, 0.0, vcw, vch), Color(0.68, 0.42, 0.96, 0.36))
	elif archetype == Archetype.BOW_ASHIGARU and state == State.ATTACK_TELEGRAPH and _ranged_shot_queued:
		var f := float(runtime.facing)
		var origin := Vector2(f * 22.0, -56.0)
		var ang := _aim_dir.angle()
		var af := (CombatDirector.physics_frame / 4) % 5
		var acw := float(FX_ARROW_TEX.get_width()) / 5.0
		var ach := float(FX_ARROW_TEX.get_height())
		var tint_a := Color(1.0, 0.22, 0.32, 0.95) if _aim_locked else Color(1.0, 0.48, 0.44, 0.55)
		for k in range(3):
			var pos := origin + _aim_dir * (60.0 + float(k) * 110.0)
			draw_set_transform(pos, ang, Vector2(2.2, 1.8))
			draw_texture_rect_region(FX_ARROW_TEX, Rect2(-acw * 0.5, -ach * 0.5, acw, ach), Rect2(float(af) * acw, 0.0, acw, ach), tint_a)
		draw_set_transform(Vector2.ZERO)
	if is_reward_bounty:
		var t_ang := float(CombatDirector.physics_frame) * 0.08
		var center := Vector2(0.0, -56.0)
		for orb_i in range(2):
			var oa := t_ang * 1.4 + float(orb_i) * PI
			var op := center + Vector2(cos(oa) * 38.0, sin(oa) * 18.0)
			UiAssets.draw_icon(self, &"star", op, 18.0, Color(1.0, 0.92, 0.45, 0.96))

	if is_arrow_caller and archetype == Archetype.BOW_ASHIGARU:
		var flag_pulse := 0.80 + 0.20 * sin(float(CombatDirector.physics_frame) * 0.16)
		var pole_x := 24.0 * float(runtime.facing)
		var pole_top := Vector2(pole_x, -138.0)
		var pole_bottom := Vector2(pole_x, -76.0)
		draw_line(pole_bottom, pole_top, Color(0.10, 0.08, 0.12, 0.95), 3.0)
		draw_line(pole_bottom, pole_top, Color(1.0, 0.82, 0.42, 0.92), 1.4)
		var dir_sign := float(runtime.facing)
		draw_colored_polygon(PackedVector2Array([
			pole_top,
			pole_top + Vector2(28.0 * dir_sign, 5.0),
			pole_top + Vector2(18.0 * dir_sign, 14.0),
			pole_top + Vector2(30.0 * dir_sign, 24.0),
			pole_top + Vector2(0.0, 26.0),
		]), Color(0.88, 0.22, 0.20, 0.94 * flag_pulse))
		draw_polyline(PackedVector2Array([
			pole_top,
			pole_top + Vector2(28.0 * dir_sign, 5.0),
			pole_top + Vector2(18.0 * dir_sign, 14.0),
			pole_top + Vector2(30.0 * dir_sign, 24.0),
			pole_top + Vector2(0.0, 26.0),
			pole_top,
		]), Color(1.0, 0.88, 0.48, 0.94), 1.4, true)
		UiAssets.draw_icon(self, &"star", pole_top + Vector2(0.0, -10.0), 14.0, Color(1.0, 0.90, 0.52, flag_pulse))

	if CombatDirector.show_hitboxes:
		var body_rect := Rect2(Vector2(-20.0, -96.0), Vector2(40.0, 96.0))
		draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.14), true)
		draw_rect(body_rect, Color(0.25, 0.95, 0.45, 0.85), false, 1.5)
