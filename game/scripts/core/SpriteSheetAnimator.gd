class_name SpriteSheetAnimator
extends Node2D

const HIT_FLASH_SHADER := preload("res://assets/shaders/hit_flash.gdshader")

var sprite: Sprite2D
var shader_mat: ShaderMaterial

var _animations: Dictionary = {}
var _current_anim: StringName = &""
var _frame_timer: float = 0.0
var _frame_index: int = 0
var _loop: bool = true
var _fps: float = 10.0
var _default_facing: int = 1
var _base_scale: Vector2 = Vector2(2.0, 2.0)
var _foot_offset_y: float = -56.0
var _flash_frames_remaining: int = 0
var _base_modulate: Color = Color.WHITE

# Smooth spring-damped procedural pose overlay (silky 60Hz squash/stretch/lean/spin)
var _cur_squash: Vector2 = Vector2.ONE
var _target_squash: Vector2 = Vector2.ONE
var _cur_rot: float = 0.0
var _target_rot: float = 0.0
var _direct_spin_active: bool = false
var _facing: int = 1
var _bob_time: float = 0.0
var _poise_outline: bool = false
var _charge_glow: float = 0.0
var _aura_color: Color = Color(0.32, 0.96, 1.0, 1.0)
var _aura_timer: float = 0.0
var _aura_duration: float = 0.32


func _ready() -> void:
	sprite = Sprite2D.new()
	sprite.centered = true
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	shader_mat = ShaderMaterial.new()
	shader_mat.shader = HIT_FLASH_SHADER
	sprite.material = shader_mat
	add_child(sprite)


func setup_sprite_set(
	folder_path: String,
	anim_defs: Dictionary,
	p_default_facing: int,
	p_scale: float,
	p_foot_y_from_center: float,
	p_tint: Color = Color.WHITE
) -> void:
	_default_facing = 1 if p_default_facing >= 0 else -1
	_base_scale = Vector2(p_scale, p_scale)
	_foot_offset_y = -p_foot_y_from_center * p_scale
	_base_modulate = p_tint
	_cur_squash = Vector2.ONE
	_target_squash = Vector2.ONE
	_cur_rot = 0.0
	_target_rot = 0.0
	_direct_spin_active = false
	_animations.clear()

	for anim_name: StringName in anim_defs.keys():
		var cfg: Dictionary = anim_defs[anim_name]
		var tex_path := "%s/%s" % [folder_path, String(cfg["file"])]
		var tex: Texture2D = ResourceLoader.load(tex_path)
		_animations[anim_name] = {
			"texture": tex,
			"frames": int(cfg["frames"]),
			"fps": float(cfg.get("fps", 12.0)),
			"loop": bool(cfg.get("loop", true)),
			"skip_frames": cfg.get("skip_frames", []),
		}

	if sprite != null:
		sprite.position = Vector2(0.0, _foot_offset_y)
		sprite.scale = _base_scale
		sprite.modulate = _base_modulate
		sprite.rotation = 0.0
	play(&"Idle", true)


func play(anim_name: StringName, force_restart: bool = false) -> void:
	if not _animations.has(anim_name):
		return
	if _current_anim == anim_name and not force_restart:
		return
	_current_anim = anim_name
	var info: Dictionary = _animations[anim_name]
	_frame_index = 0
	_frame_timer = 0.0
	_fps = float(info["fps"])
	_loop = bool(info["loop"])
	if sprite != null and info["texture"] != null:
		sprite.texture = info["texture"]
		sprite.hframes = int(info["frames"])
		sprite.vframes = 1
		sprite.frame = 0
	if shader_mat != null:
		shader_mat.set_shader_parameter("strip_smear", 1.0 if anim_name in [&"Attack1", &"Attack2", &"Attack3"] else 0.0)


func has_animation(anim_name: StringName) -> bool:
	return _animations.has(anim_name)


func get_frame_count(anim_name: StringName) -> int:
	if not _animations.has(anim_name):
		return 0
	return int(_animations[anim_name]["frames"])


func set_normalized_frame(progress: float) -> void:
	if not _animations.has(_current_anim) or sprite == null:
		return
	var total: int = int(_animations[_current_anim]["frames"])
	var idx: int = clampi(int(floor(progress * float(total))), 0, total - 1)
	_frame_index = idx
	sprite.frame = idx


func set_frame_direct(frame_idx: int) -> void:
	if not _animations.has(_current_anim) or sprite == null:
		return
	var total: int = int(_animations[_current_anim]["frames"])
	var idx: int = clampi(frame_idx, 0, total - 1)
	_frame_index = idx
	sprite.frame = idx


func set_facing(facing: int) -> void:
	_facing = 1 if facing >= 0 else -1
	_apply_scale()


func set_squash_stretch(sx: float, sy: float, facing: int, instant: bool = false) -> void:
	_facing = 1 if facing >= 0 else -1
	_target_squash = Vector2(sx, sy)
	if instant:
		_cur_squash = _target_squash
	_apply_scale()


func impulse_squash(sx: float, sy: float) -> void:
	_cur_squash = Vector2(sx, sy)
	_target_squash = Vector2.ONE
	_apply_scale()


func set_lean_angle(rad: float) -> void:
	_direct_spin_active = false
	_target_rot = rad


func set_spin_angle(rad: float) -> void:
	_direct_spin_active = true
	_cur_rot = rad
	_target_rot = rad
	if sprite != null:
		sprite.rotation = rad


func reset_transform_scale(facing: int) -> void:
	_facing = 1 if facing >= 0 else -1
	_target_squash = Vector2.ONE
	_direct_spin_active = false
	_target_rot = 0.0


func trigger_hit_flash(frames: int, color: Color = Color.WHITE) -> void:
	_flash_frames_remaining = maxi(_flash_frames_remaining, frames)
	if shader_mat != null:
		shader_mat.set_shader_parameter("flash_color", color)
		shader_mat.set_shader_parameter("flash_modifier", 1.0)


func set_poise_outline(active: bool) -> void:
	_poise_outline = active
	_sync_outline_shader()


func set_charge_glow(ratio: float) -> void:
	_charge_glow = clampf(ratio, 0.0, 1.0)
	_sync_outline_shader()


func trigger_aura(color: Color, duration_sec: float = 0.36) -> void:
	_aura_color = color
	_aura_duration = maxf(0.08, duration_sec)
	_aura_timer = _aura_duration
	_sync_outline_shader()


func _sync_outline_shader() -> void:
	if shader_mat == null:
		return
	if _charge_glow > 0.05:
		shader_mat.set_shader_parameter("outline_color", Color(1.0, 0.84, 0.30, 1.0))
		shader_mat.set_shader_parameter("outline_strength", _charge_glow)
	elif _aura_timer > 0.01:
		var strength := clampf(_aura_timer / _aura_duration, 0.0, 1.0)
		shader_mat.set_shader_parameter("outline_color", _aura_color)
		shader_mat.set_shader_parameter("outline_strength", strength)
	elif _poise_outline:
		shader_mat.set_shader_parameter("outline_color", Color(0.86, 0.62, 0.22, 1.0))
		shader_mat.set_shader_parameter("outline_strength", 1.0)
	else:
		shader_mat.set_shader_parameter("outline_strength", 0.0)


func _apply_scale() -> void:
	if sprite == null:
		return
	var sign_x: float = 1.0 if (_facing * _default_facing) >= 0 else -1.0
	sprite.scale = Vector2(absf(_base_scale.x) * _cur_squash.x * sign_x, _base_scale.y * _cur_squash.y)


func tick_visual(delta: float, frozen: bool, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if sprite == null:
		return

	# Spring-smooth squash/stretch & body lean (keeps motion silky even between pixel frames!)
	var spring_t := minf(1.0, delta * 22.0)
	_cur_squash = _cur_squash.lerp(_target_squash, spring_t)
	if not _direct_spin_active:
		_cur_rot = lerpf(_cur_rot, _target_rot, minf(1.0, delta * 18.0))
		sprite.rotation = _cur_rot
	_apply_scale()

	# Keep feet anchored cleanly to floor during vertical squash/stretch!
	var foot_compensation := (_cur_squash.y - 1.0) * _foot_offset_y
	_bob_time += delta
	var idle_bob := sin(_bob_time * 5.2) * 1.4 if (_current_anim == &"Idle" and not frozen) else 0.0
	sprite.position = Vector2(shake_offset.x, _foot_offset_y + foot_compensation + idle_bob + shake_offset.y)

	if _flash_frames_remaining > 0:
		_flash_frames_remaining -= 1
		if _flash_frames_remaining == 0 and shader_mat != null:
			shader_mat.set_shader_parameter("flash_modifier", 0.0)

	if _aura_timer > 0.0:
		_aura_timer = maxf(0.0, _aura_timer - delta)
		_sync_outline_shader()

	if frozen or not _animations.has(_current_anim):
		return

	var info: Dictionary = _animations[_current_anim]
	var total: int = int(info["frames"])
	var skips: Array = info.get("skip_frames", [])
	if total <= 1:
		return
	_frame_timer += delta * _fps
	while _frame_timer >= 1.0:
		_frame_timer -= 1.0
		if _frame_index + 1 < total:
			_frame_index += 1
		elif _loop:
			_frame_index = 0
		if skips.has(_frame_index) and _frame_index + 1 < total:
			_frame_index += 1
		sprite.frame = _frame_index
