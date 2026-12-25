class_name RoomGate
extends Node2D

## Visual & physical room lock-in talisman barrier (Anti-Invisible-Wall design).
## When locked: activates Layer 1 solid barrier + glowing vermilion/gold ofuda energy curtain.
## When unlocked (and marked is_exit): opens passage and lights a warm golden right-guide lantern.

const GLOW := preload("res://assets/arena/glow.tres")
const FLAME_PILLAR_TEX := preload("res://assets/vfx/fx_flame_pillar.png")
const RING_TEX := preload("res://assets/vfx/fx_shockwave_ring.png")
const SPARKLE_TEX := preload("res://assets/vfx/fx_sparkle_burst.png")

var is_exit: bool = false
var locked: bool = false

var _time: float = 0.0
var _lock_anim: float = 0.0
var _seal_tex: Texture2D = null
var _body: StaticBody2D
var _shape: CollisionShape2D
var _light := PointLight2D.new()


func _ready() -> void:
	z_index = DepthPlane.BASE_Z_INDEX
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
	rect.size = Vector2(36.0, 560.0)
	_shape.shape = rect
	_shape.position = Vector2(0.0, -180.0)
	_shape.disabled = not locked
	_body.add_child(_shape)
	add_child(_body)

	_light.texture = GLOW
	_light.texture_scale = 2.4
	_light.position = Vector2(0.0, -140.0)
	_light.shadow_enabled = false
	_light.range_z_min = -10
	_light.range_z_max = 220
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

	# Locked vermilion-gold mystical seal aura grounded cleanly along the 220px pillar height
	if _lock_anim > 0.02:
		var h := 204.0 * _lock_anim
		var pulse := 0.78 + 0.22 * sin(_time * 8.5)
		draw_rect(Rect2(-5.0, DepthPlane.MIN_Z, 10.0, DepthPlane.MAX_Z - DepthPlane.MIN_Z), Color(1.0, 0.44, 0.18, 0.26 * _lock_anim * pulse), true)
		draw_line(Vector2(0.0, DepthPlane.MIN_Z), Vector2(0.0, DepthPlane.MAX_Z), Color(1.0, 0.86, 0.42, 0.72 * _lock_anim * pulse), 2.2)
		draw_texture_rect(GLOW, Rect2(-52.0, -h - 24.0, 104.0, h + 40.0), false, Color(0.92, 0.36, 0.16, 0.34 * _lock_anim * pulse))
		draw_texture_rect(GLOW, Rect2(-22.0, -h - 10.0, 44.0, h + 16.0), false, Color(1.0, 0.76, 0.32, 0.28 * _lock_anim * pulse))
		var fp_cw := float(FLAME_PILLAR_TEX.get_width()) / 3.0
		var fp_ch := float(FLAME_PILLAR_TEX.get_height())
		# Seamless tapered base flame plumes hugging the stone plinth + sides (never blocking the roof cap or floating above!)
		for i in range(3):
			var ox := (float(i) - 1.0) * 18.0
			var p_idx := int(floor(_time * 11.0 + float(i) * 1.1)) % 3
			var fh := (68.0 if i == 1 else 52.0) * _lock_anim
			var fw := 34.0 if i == 1 else 26.0
			draw_texture_rect_region(
				FLAME_PILLAR_TEX,
				Rect2(ox - fw * 0.5, -fh + 4.0, fw, fh),
				Rect2(float(p_idx) * fp_cw, 0.0, fp_cw, fp_ch),
				Color(1.0, 0.78, 0.38, 0.78 * _lock_anim * pulse)
			)
		# Rising golden talisman ember motes drifting seamlessly up the pillar
		var sp_cw := float(SPARKLE_TEX.get_width()) / 6.0
		var sp_ch := float(SPARKLE_TEX.get_height())
		for k in range(4):
			var life := fmod(_time * (0.85 + float(k) * 0.15) + float(k) * 0.25, 1.0)
			var sx := sin(_time * 3.8 + float(k) * 1.7) * 18.0
			var sy := -16.0 - life * (h - 24.0)
			var sa := sin(life * PI) * _lock_anim
			var sf := clampi(int(floor(life * 6.0)), 0, 5)
			draw_texture_rect_region(
				SPARKLE_TEX,
				Rect2(sx - 12.0, sy - 12.0, 24.0, 24.0),
				Rect2(float(sf) * sp_cw, 0.0, sp_cw, sp_ch),
				Color(1.0, 0.88, 0.44, 0.86 * sa)
			)
		var r_cw := float(RING_TEX.get_width()) / 4.0
		var r_ch := float(RING_TEX.get_height())
		var r_idx := int(floor(_time * 7.0)) % 4
		draw_texture_rect_region(
			RING_TEX,
			Rect2(-30.0, -138.0, 60.0, 60.0),
			Rect2(float(r_idx) * r_cw, 0.0, r_cw, r_ch),
			Color(1.0, 0.84, 0.42, 0.78 * _lock_anim)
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
