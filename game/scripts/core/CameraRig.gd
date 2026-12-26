class_name CameraRig
extends Camera2D

@export var lookahead_x: float = 78.0
@export var floor_y: float = 560.0
@export var base_camera_offset_y: float = -202.0
@export var arena_left: float = -768.0
@export var arena_right: float = 768.0
@export var arena_top: float = -340.0
@export var arena_bottom: float = 720.0

var target_node: Node2D = null
var duel_target: EnemyController
var _trauma: float = 0.0
var _zoom_punch: float = 0.0
var _lift_bias: float = 0.0
var _punch_offset: Vector2 = Vector2.ZERO
var _smoothed_lookahead: float = 78.0
var _noise := FastNoiseLite.new()
var _phase := 0.0
var _focus_time := -1.0
var _reward_time := -1.0
var _strike_time := -1.0
var _exec_time := -1.0
var _dodge_time := -1.0
const REWARD_CLOSEUP_DURATION := 1.20
var _impact := Vector2.ZERO
var _look_dir := 1
var _turn_frames := 0
var _anchor_floor_y: float = 560.0
var _smoothed_anchor_y: float = 560.0


func _init() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _ready() -> void:
	ignore_rotation = false
	limit_left = int(arena_left)
	limit_right = int(arena_right)
	limit_top = int(arena_top)
	limit_bottom = int(arena_bottom)
	_noise.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_noise.frequency = 1.0
	_noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	CombatDirector.camera_impulse_requested.connect(_on_camera_impulse)
	CombatDirector.hit_resolved.connect(_on_hit)
	CombatDirector.blade_clashed.connect(_on_blade_clashed)
	CombatDirector.elite_executed.connect(_on_elite_executed)
	CombatDirector.perfect_dodge_triggered.connect(_on_perfect_dodge)
	CombatDirector.reward_mob_defeated.connect(_on_reward_mob_defeated)


func _on_reward_mob_defeated(_enemy: Node, player: Node, world_pos: Vector2) -> void:
	if _focus_time >= 0.0:
		return
	_reward_time = 0.0
	_exec_time = -1.0
	_dodge_time = -1.0
	_strike_time = -1.0
	if player is Node2D:
		_impact = world_pos.lerp((player as Node2D).global_position + Vector2(0.0, -52.0), 0.35)
	else:
		_impact = world_pos


func is_reward_closeup_active() -> bool:
	return _reward_time >= 0.0


func _on_perfect_dodge(player: Node, enemy: Node) -> void:
	if _focus_time >= 0 or _exec_time >= 0:
		return
	_dodge_time = 0.0
	if player is Node2D and enemy is Node2D:
		_impact = ((player as Node2D).global_position + (enemy as Node2D).global_position) * 0.5 + Vector2(0.0, -52.0)
	elif player is Node2D:
		_impact = (player as Node2D).global_position + Vector2(0.0, -52.0)


func _on_elite_executed(_enemy: Node, world_pos: Vector2, _facing: int, is_elite: bool = true) -> void:
	if _focus_time >= 0:
		return
	if is_elite:
		_exec_time = 0.0
		_strike_time = -1.0
	else:
		_strike_time = 0.0
	_impact = world_pos


func _on_blade_clashed(_player: Node, _enemy: Node, world_pos: Vector2) -> void:
	if _focus_time >= 0:
		return
	_strike_time = 0.0
	_impact = world_pos


func _on_hit(attacker: Node, victim: Node, _effect: HitEffectData, move_id: StringName) -> void:
	if attacker != target_node or not victim is Node2D or _focus_time >= 0 or _strike_time >= 0:
		return
	if move_id in [
		&"ground_x4", &"ground_x5", &"ground_x4_y", &"ground_heavy_y3", &"ground_flurry_y2",
		&"ground_iaido_hold_y", &"iaido_aftershock", &"air_slam_y", &"air_x4", &"flash_counter",
		&"skill_crimson_cleave", &"skill_iaido_judgement", &"skill_thunder_flash",
		&"skill_meteor_drop", &"skill_phantom_barrage",
		&"ult_ronin_flash", &"ult_boss_warden", &"ult_boss_kite", &"ult_boss_swordmaster",
	]:
		_strike_time = 0.0
		_impact = (victim as Node2D).global_position + Vector2(0, -50)


func _on_camera_impulse(trauma: float, zoom_punch: float, lift_bias: float, punch_vec: Vector2) -> void:
	# Preserve direction on impact without multiplying shake for a multi-target hit.
	var shake_s := clampf(SettingsManager.shake_scale, 0.0, 1.5)
	var scaled_trauma := trauma * shake_s
	_trauma = minf(1.0, maxf(_trauma, scaled_trauma) + minf(_trauma, scaled_trauma) * 0.22)
	_zoom_punch = maxf(_zoom_punch, zoom_punch * (0.35 + 0.65 * minf(1.0, shake_s)))
	var scaled_punch := punch_vec * shake_s
	if scaled_punch.length_squared() >= _punch_offset.length_squared():
		_punch_offset = scaled_punch.limit_length(22.0 * maxf(1.0, shake_s))
	if absf(lift_bias) > 0.1:
		_lift_bias = lift_bias


func set_room_bounds(left: float, right: float, top: float, bottom: float = 720.0) -> void:
	arena_left = left
	arena_right = right
	arena_top = top
	arena_bottom = bottom
	limit_left = int(arena_left)
	limit_right = int(arena_right)
	limit_top = int(arena_top)
	limit_bottom = int(arena_bottom)


func focus_finisher(impact: Vector2) -> void:
	_impact = impact
	_focus_time = 0.0


func _compute_anchor_y(target_plane_y: float) -> float:
	if target_plane_y > floor_y + 4.0:
		return floor_y
	# Blend L1 platform anchor gently (0.32x lift = ~38px) so the full 2.5D foreground deck stays cleanly above the bottom HUD bar.
	if target_plane_y >= floor_y - 150.0 and target_plane_y < floor_y - 10.0:
		return lerpf(floor_y, target_plane_y, 0.32)
	return target_plane_y


func snap_to_target() -> void:
	if target_node == null:
		return
	var p := target_node.global_position
	var target_plane_y := DepthPlane.get_plane_y(target_node)
	var target_z := DepthPlane.get_depth_z(target_node)
	var is_grounded := true
	if target_node is PlayerController:
		is_grounded = (target_node as PlayerController).runtime.is_grounded
	_anchor_floor_y = _compute_anchor_y(target_plane_y) if is_grounded else floor_y
	_smoothed_anchor_y = _anchor_floor_y
	global_position = Vector2(p.x + lookahead_x, _anchor_floor_y + base_camera_offset_y + target_z * 0.10)
	offset = Vector2.ZERO
	_focus_time = -1.0
	_reward_time = -1.0
	_strike_time = -1.0
	_exec_time = -1.0
	_dodge_time = -1.0
	_look_dir = 1
	_turn_frames = 0
	_smoothed_lookahead = lookahead_x
	rotation = 0
	zoom = Vector2.ONE
	_trauma = 0.0
	_zoom_punch = 0.0
	_lift_bias = 0.0
	_punch_offset = Vector2.ZERO
	reset_physics_interpolation()


func _physics_process(delta: float) -> void:
	if target_node == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	var target_pos: Vector2 = target_node.global_position
	var target_plane_y := DepthPlane.get_plane_y(target_node)
	var target_z := DepthPlane.get_depth_z(target_node)

	var facing := 1
	if target_node.has_method("get_facing"):
		facing = int(target_node.call("get_facing"))

	_turn_frames = _turn_frames + 1 if facing != _look_dir else 0
	if _turn_frames >= 8:
		_look_dir = facing
		_turn_frames = 0
	_smoothed_lookahead = lerpf(_smoothed_lookahead, lookahead_x * _look_dir, minf(1.0, real_delta * 6.5))

	# Itay Keren Platform Locking: keep Y rock-steady during normal ground hops (apex <= 130px),
	# only migrate floor anchor when landing on a new tier or rising > 135px above anchor!
	var is_grounded := false
	if target_node is PlayerController:
		is_grounded = (target_node as PlayerController).runtime.is_grounded
	if is_grounded:
		_anchor_floor_y = _compute_anchor_y(target_plane_y)
	elif target_plane_y > _anchor_floor_y + 48.0:
		_anchor_floor_y = minf(floor_y, _compute_anchor_y(target_plane_y))
	_smoothed_anchor_y = lerpf(_smoothed_anchor_y, _anchor_floor_y, minf(1.0, real_delta * 7.5))

	var height_above_anchor := maxf(0.0, _smoothed_anchor_y - target_plane_y)
	var extra_air_lift := maxf(0.0, height_above_anchor - 150.0) * 0.72
	var desired_y := _smoothed_anchor_y + base_camera_offset_y + target_z * 0.10 - extra_air_lift + _lift_bias
	var desired := Vector2(target_pos.x + _smoothed_lookahead, desired_y)
	if is_instance_valid(duel_target) and duel_target.state != EnemyController.State.DEAD:
		var gap_x := duel_target.global_position.x - target_pos.x
		var gap_y := DepthPlane.get_plane_y(duel_target) - target_plane_y
		desired.x = target_pos.x + clampf(gap_x * 0.44, -360, 360)
		desired.y += clampf(gap_y * 0.2, -65, 65)

	var step_paused := CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested
	var focus_zoom := 1.0
	if _focus_time >= 0.0:
		if not step_paused:
			_focus_time += real_delta
		var approach := smoothstep(0.0, 0.28, _focus_time)
		var settle := smoothstep(0.32, 0.95, _focus_time)
		var chest := target_pos + Vector2(0, -56)
		var midpoint := chest.lerp(_impact, 0.5)
		var framing := minf(1.7, 900.0 / maxf(1.0, chest.distance_to(_impact)))
		focus_zoom = lerpf(1.0, lerpf(maxf(1.0, framing), 2.32, settle), approach)
		desired = desired.lerp(midpoint.lerp(chest, settle), approach)
	elif _reward_time >= 0.0:
		# Dramatic 1.2s Kill-Cam Close-Up on Bounty Elite defeat (击杀奖励精英怪特写)
		if not step_paused:
			_reward_time += real_delta
		var rw := smoothstep(0.0, 0.14, _reward_time) * (1.0 - smoothstep(0.72, REWARD_CLOSEUP_DURATION, _reward_time))
		focus_zoom += 0.38 * rw
		desired = desired.lerp(_impact, 0.42 * rw)
		if _reward_time >= REWARD_CLOSEUP_DURATION:
			_reward_time = -1.0
	elif _exec_time >= 0.0:
		# Dramatic bullet-time close-up for Poise-Break 4-Hit Elite Execution KO!
		if not step_paused:
			_exec_time += real_delta
		var ew := smoothstep(0.0, 0.07, _exec_time) * (1.0 - smoothstep(0.24, 0.48, _exec_time))
		focus_zoom += 0.28 * ew
		desired = desired.lerp(_impact, 0.26 * ew)
		if _exec_time >= 0.48:
			_exec_time = -1.0
	elif _dodge_time >= 0.0:
		# Clean bullet-time focus breath on Perfect Dodge (no distracting text needed!)
		if not step_paused:
			_dodge_time += real_delta
		var dw := smoothstep(0.0, 0.08, _dodge_time) * (1.0 - smoothstep(0.36, 0.58, _dodge_time))
		focus_zoom += 0.11 * dw
		desired = desired.lerp(_impact, 0.14 * dw)
		if _dodge_time >= 0.58:
			_dodge_time = -1.0
	elif _strike_time >= 0.0:
		# Brief accent for a combo finisher while other opponents still need to be visible.
		if not step_paused:
			_strike_time += real_delta
		var weight := smoothstep(0.0, 0.05, _strike_time) * (1.0 - smoothstep(0.06, 0.3, _strike_time))
		focus_zoom += 0.08 * weight
		desired = desired.lerp(_impact, 0.12 * weight)
		if _strike_time >= 0.3:
			_strike_time = -1.0
	global_position = global_position.lerp(desired, 1.0 - exp(-real_delta * 13.0))

	_trauma = maxf(0.0, _trauma - real_delta * 2.9)
	_zoom_punch = lerpf(_zoom_punch, 0.0, minf(1.0, real_delta * 14.0))
	_lift_bias = lerpf(_lift_bias, 0.0, minf(1.0, real_delta * 6.5))
	_punch_offset = _punch_offset.lerp(Vector2.ZERO, minf(1.0, real_delta * 16.0))

	_phase += real_delta * 23.0
	var shake_s := clampf(SettingsManager.shake_scale, 0.0, 1.5)
	var intensity := _trauma * _trauma
	var shake := Vector2(_noise.get_noise_1d(_phase), _noise.get_noise_1d(_phase + 71.0))
	offset = Vector2.ZERO if shake_s <= 0.001 else ((_punch_offset + shake * intensity * 12.0) / focus_zoom)
	rotation = 0.0 if shake_s <= 0.001 else (deg_to_rad(1.2) * intensity * _noise.get_noise_1d(_phase + 127.0))
	var z := focus_zoom + _zoom_punch
	zoom = Vector2(z, z)
