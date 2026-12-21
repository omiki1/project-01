class_name RoomGate
extends Node2D

## Visual & physical room lock-in talisman barrier (Anti-Invisible-Wall design).
## When locked: activates Layer 1 solid barrier + glowing vermilion/gold ofuda energy curtain.
## When unlocked (and marked is_exit): opens passage and lights a warm golden right-guide lantern.

const GLOW := preload("res://assets/arena/glow.tres")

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

	# Locked vermilion-gold mystical barrier curtain (avoids #FF2A44 enemy telegraph crimson)
	if _lock_anim > 0.02:
		var h := 320.0 * _lock_anim
		var pulse := 0.75 + 0.25 * sin(_time * 8.5)
		draw_rect(Rect2(-16.0, -h, 32.0, h), Color(0.78, 0.22, 0.17, 0.26 * _lock_anim * pulse), true)
		draw_line(Vector2(-8.0, 0.0), Vector2(-8.0, -h), Color(0.95, 0.76, 0.38, 0.75 * _lock_anim), 2.0)
		draw_line(Vector2(8.0, 0.0), Vector2(8.0, -h), Color(0.95, 0.76, 0.38, 0.75 * _lock_anim), 2.0)
		for row in range(4):
			var ty := -52.0 - float(row) * 64.0 + sin(_time * 4.0 + float(row)) * 4.0
			if ty > -h:
				draw_rect(Rect2(-7.0, ty - 14.0, 14.0, 28.0), Color(0.98, 0.88, 0.62, 0.88 * _lock_anim), true)
				draw_line(Vector2(0.0, ty - 10.0), Vector2(0.0, ty + 10.0), Color(0.76, 0.18, 0.16, 0.92 * _lock_anim), 2.0)
	elif is_exit:
		# Unlocked golden passage indicator guiding player smoothly rightward to next room
		var bob := sin(_time * 4.5) * 6.0
		var ax := -26.0 + bob
		var ay := -132.0
		draw_texture_rect(GLOW, Rect2(-52.0, -184.0, 104.0, 104.0), false, Color(1.0, 0.82, 0.40, 0.36))
		draw_polyline(PackedVector2Array([
			Vector2(ax - 12.0, ay - 14.0), Vector2(ax + 4.0, ay), Vector2(ax - 12.0, ay + 14.0),
		]), Color(1.0, 0.92, 0.64, 0.95), 3.2, true)
		draw_polyline(PackedVector2Array([
			Vector2(ax - 24.0, ay - 11.0), Vector2(ax - 11.0, ay), Vector2(ax - 24.0, ay + 11.0),
		]), Color(1.0, 0.80, 0.42, 0.62), 2.2, true)
