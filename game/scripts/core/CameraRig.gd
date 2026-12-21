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
var _trauma: float = 0.0
var _zoom_punch: float = 0.0
var _lift_bias: float = 0.0
var _punch_offset: Vector2 = Vector2.ZERO
var _smoothed_lookahead: float = 78.0
var _rng := RandomNumberGenerator.new()


func _init() -> void:
	process_callback = Camera2D.CAMERA2D_PROCESS_PHYSICS


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	limit_left = int(arena_left)
	limit_right = int(arena_right)
	limit_top = int(arena_top)
	limit_bottom = int(arena_bottom)
	_rng.randomize()
	CombatDirector.camera_impulse_requested.connect(_on_camera_impulse)


func _on_camera_impulse(trauma: float, zoom_punch: float, lift_bias: float, punch_vec: Vector2) -> void:
	_trauma = minf(1.0, _trauma + trauma)
	_zoom_punch = maxf(_zoom_punch, zoom_punch)
	_punch_offset += punch_vec
	if _punch_offset.length() > 28.0:
		_punch_offset = _punch_offset.normalized() * 28.0
	if absf(lift_bias) > 0.1:
		_lift_bias = lift_bias


func snap_to_target() -> void:
	if target_node == null:
		return
	var p := target_node.global_position
	global_position = Vector2(p.x + lookahead_x, floor_y + base_camera_offset_y)
	offset = Vector2.ZERO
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

	var facing := 1
	if target_node.has_method("get_facing"):
		facing = int(target_node.call("get_facing"))

	_smoothed_lookahead = lerpf(_smoothed_lookahead, lookahead_x * float(facing), minf(1.0, real_delta * 7.5))

	var height_above_floor := maxf(0.0, floor_y - target_pos.y)
	var extra_air_lift := maxf(0.0, height_above_floor - 110.0) * 0.74
	var desired_y := floor_y + base_camera_offset_y - extra_air_lift + _lift_bias
	var desired := Vector2(target_pos.x + _smoothed_lookahead, desired_y)

	global_position = global_position.lerp(desired, minf(1.0, real_delta * 11.0))

	_trauma = maxf(0.0, _trauma - real_delta * 2.9)
	_zoom_punch = lerpf(_zoom_punch, 0.0, minf(1.0, real_delta * 14.0))
	_lift_bias = lerpf(_lift_bias, 0.0, minf(1.0, real_delta * 6.5))
	_punch_offset = _punch_offset.lerp(Vector2.ZERO, minf(1.0, real_delta * 16.0))

	var shake_mag := _trauma * _trauma * 14.0
	offset = _punch_offset + Vector2(
		_rng.randf_range(-shake_mag, shake_mag),
		_rng.randf_range(-shake_mag, shake_mag)
	)
	var z := 1.0 + _zoom_punch
	zoom = Vector2(z, z)
