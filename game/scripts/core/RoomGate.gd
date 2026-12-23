class_name RoomGate
extends Node2D

## Visual & physical room lock-in talisman barrier (Anti-Invisible-Wall design).
## When locked: activates Layer 1 solid barrier + glowing vermilion/gold ofuda energy curtain.
## When unlocked (and marked is_exit): opens passage and lights a warm golden right-guide lantern.

const GLOW := preload("res://assets/arena/glow.tres")
const FIRE_WALL_TEX := preload("res://assets/vfx/fx_fire_wall.png")
const FLAME_PILLAR_TEX := preload("res://assets/vfx/fx_flame_pillar.png")
const RING_TEX := preload("res://assets/vfx/fx_shockwave_ring.png")

var is_exit: bool = false
var locked: bool = false

var _time: float = 0.0
var _lock_anim: float = 0.0
var _seal_tex: Texture2D = null
var _body: StaticBody2D
var _shape: CollisionShape2D
var _light := PointLight2D.new()


func _ready() -> void:
	z_index = 6
	texture_filter = TEXTURE_FILTER_NEAREST
	if ResourceLoader.exists("res://assets/arena/seal_gate.png"):
		var res := load("res://assets/arena/seal_gate.png")
		if res is Texture2D:
			_seal_tex = res as Texture2D

	_body = StaticBody2D.new()
	_body.collision_layer = 1 << 0 # Layer 1: WorldStatic
	_body.collision_mask = 0
	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	rect.size = Vector2(36.0, 420.0)
	_shape.shape = rect
	_shape.position = Vector2(0.0, -210.0)
	_shape.disabled = not locked
	_body.add_child(_shape)
	add_child(_body)

	_light.texture = GLOW
	_light.texture_scale = 2.4
	_light.position = Vector2(0.0, -140.0)
	_light.shadow_enabled = false
	_light.range_z_min = -10
	_light.range_z_max = 10
	add_child(_light)
	_sync_light()


func set_locked(p_locked: bool) -> void:
	if locked == p_locked:
		return
	locked = p_locked
	if _shape != null:
		_shape.set_deferred("disabled", not locked)
	_sync_light()
	queue_redraw()


func _sync_light() -> void:
	if locked:
		_light.enabled = true
		_light.color = Color("d84c36")
		_light.energy = 0.85
	elif is_exit:
		_light.enabled = true
		_light.color = Color("ffcf72")
		_light.energy = 0.72
	else:
		_light.enabled = false


func _process(delta: float) -> void:
	_time += delta
	var target_a := 1.0 if locked else 0.0
	_lock_anim = move_toward(_lock_anim, target_a, delta * 5.0)
	if locked:
		_light.energy = 0.78 + 0.16 * sin(_time * 7.2)
	elif is_exit:
		_light.energy = 0.64 + 0.14 * sin(_time * 4.2)
	queue_redraw()


func _draw() -> void:
	# Pillar base post
	if _seal_tex != null:
		var ts := _seal_tex.get_size()
		var scale_f := 220.0 / maxf(1.0, ts.y)
		var dw := ts.x * scale_f
		var dh := ts.y * scale_f
		var tint := Color(1.0, 0.92, 0.88, 0.96) if locked else Color(0.68, 0.72, 0.82, 0.78)
		draw_texture_rect(_seal_tex, Rect2(-dw * 0.5, -dh, dw, dh), false, tint)
	else:
		draw_rect(Rect2(-12.0, -220.0, 24.0, 220.0), Color("7a2422" if locked else "2a2e3e"), true)

	# Locked vermilion-gold mystical barrier curtain built from animated pixel VFX sheets
	if _lock_anim > 0.02:
		var h := 310.0 * _lock_anim
		var pulse := 0.78 + 0.22 * sin(_time * 8.5)
		draw_texture_rect(GLOW, Rect2(-38.0, -h - 16.0, 76.0, h + 32.0), false, Color(0.88, 0.34, 0.18, 0.30 * _lock_anim * pulse))
		var fw_cw := float(FIRE_WALL_TEX.get_width()) / 4.0
		var fw_ch := float(FIRE_WALL_TEX.get_height())
		var fp_cw := float(FLAME_PILLAR_TEX.get_width()) / 3.0
		var fp_ch := float(FLAME_PILLAR_TEX.get_height())
		for row in range(5):
			var ty := -36.0 - float(row) * 60.0 + sin(_time * 4.2 + float(row) * 0.9) * 3.0
			if ty > -h:
				var f_idx := int(floor(_time * 10.0 + float(row))) % 4
				draw_texture_rect_region(
					FIRE_WALL_TEX,
					Rect2(-24.0, ty - 30.0, 48.0, 60.0),
					Rect2(float(f_idx) * fw_cw, 0.0, fw_cw, fw_ch),
					Color(1.0, 0.68, 0.32, 0.84 * _lock_anim * pulse)
				)
				var p_idx := int(floor(_time * 12.0 + float(row) * 1.3)) % 3
				draw_texture_rect_region(
					FLAME_PILLAR_TEX,
					Rect2(-14.0, ty - 24.0, 28.0, 48.0),
					Rect2(float(p_idx) * fp_cw, 0.0, fp_cw, fp_ch),
					Color(1.0, 0.92, 0.62, 0.72 * _lock_anim)
				)
		var r_cw := float(RING_TEX.get_width()) / 4.0
		var r_ch := float(RING_TEX.get_height())
		var r_idx := int(floor(_time * 7.0)) % 4
		draw_texture_rect_region(
			RING_TEX,
			Rect2(-28.0, -148.0, 56.0, 56.0),
			Rect2(float(r_idx) * r_cw, 0.0, r_cw, r_ch),
			Color(1.0, 0.84, 0.42, 0.88 * _lock_anim)
		)
	elif is_exit:
		# Unlocked golden pixel passage crest guiding player smoothly rightward to next room
		var bob := sin(_time * 4.5) * 6.0
		var ax := -24.0 + bob
		var ay := -132.0
		draw_texture_rect(GLOW, Rect2(-56.0, -188.0, 112.0, 112.0), false, Color(1.0, 0.82, 0.40, 0.42))
		var badge_r := Rect2(ax - 20.0, ay - 20.0, 40.0, 40.0)
		UiAssets.draw_nine_slice(self, &"slot_warm", badge_r, 6.0, Color(1.0, 0.90, 0.62, 0.92))
		UiAssets.draw_icon(self, &"advance", Vector2(ax, ay), 26.0, Color(1.0, 0.96, 0.80, 0.98))
