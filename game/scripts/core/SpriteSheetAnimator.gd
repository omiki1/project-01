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
		}

	if sprite != null:
		sprite.position = Vector2(0.0, _foot_offset_y)
		sprite.scale = _base_scale
		sprite.modulate = _base_modulate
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


func set_normalized_frame(progress: float) -> void:
	if not _animations.has(_current_anim) or sprite == null:
		return
	var total: int = int(_animations[_current_anim]["frames"])
	var idx: int = clampi(int(floor(progress * float(total))), 0, total - 1)
	_frame_index = idx
	sprite.frame = idx


func set_facing(facing: int) -> void:
	if sprite == null:
		return
	var sign_x: float = 1.0 if (facing * _default_facing) >= 0 else -1.0
	sprite.scale.x = absf(_base_scale.x) * sign_x


func set_squash_stretch(sx: float, sy: float, facing: int) -> void:
	if sprite == null:
		return
	var sign_x: float = 1.0 if (facing * _default_facing) >= 0 else -1.0
	sprite.scale = Vector2(absf(_base_scale.x) * sx * sign_x, _base_scale.y * sy)


func reset_transform_scale(facing: int) -> void:
	set_squash_stretch(1.0, 1.0, facing)


func trigger_hit_flash(frames: int, color: Color = Color.WHITE) -> void:
	_flash_frames_remaining = maxi(_flash_frames_remaining, frames)
	if shader_mat != null:
		shader_mat.set_shader_parameter("flash_color", color)
		shader_mat.set_shader_parameter("flash_modifier", 1.0)


func set_poise_outline(active: bool) -> void:
	if shader_mat != null:
		shader_mat.set_shader_parameter("outline_strength", 1.0 if active else 0.0)


func tick_visual(delta: float, frozen: bool, shake_offset: Vector2 = Vector2.ZERO) -> void:
	if sprite == null:
		return
	sprite.position = Vector2(shake_offset.x, _foot_offset_y + shake_offset.y)

	if _flash_frames_remaining > 0:
		_flash_frames_remaining -= 1
		if _flash_frames_remaining == 0 and shader_mat != null:
			shader_mat.set_shader_parameter("flash_modifier", 0.0)

	if frozen or not _animations.has(_current_anim):
		return

	var info: Dictionary = _animations[_current_anim]
	var total: int = int(info["frames"])
	if total <= 1:
		return
	_frame_timer += delta * _fps
	while _frame_timer >= 1.0:
		_frame_timer -= 1.0
		if _frame_index + 1 < total:
			_frame_index += 1
		elif _loop:
			_frame_index = 0
		sprite.frame = _frame_index
