class_name AfterimagePool
extends Node2D

## 12-slot luminous phantom silhouette pool for high-speed dashes, spins, blinks, and finishers.
## Mirrors sprite rotation as well as position/scale so 360-degree spins and corkscrew dives leave exact trails.

const POOL_SIZE := 12
const SILHOUETTE_SHADER := preload("res://assets/shaders/silhouette_ghost.gdshader")

class GhostSlot:
	extends RefCounted
	var sprite: Sprite2D
	var age: float = 1.0
	var duration: float = 0.20
	var base_color: Color = Color(0.22, 0.95, 1.0, 0.72)
	var end_color: Color = Color(0.14, 0.26, 0.78, 0.0)
	var base_scale: Vector2 = Vector2.ONE
	var drift_vel: Vector2 = Vector2.ZERO


var _slots: Array[GhostSlot] = []
var _next_idx: int = 0
var _ghost_material: ShaderMaterial


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4
	_ghost_material = ShaderMaterial.new()
	_ghost_material.shader = SILHOUETTE_SHADER
	for _i in range(POOL_SIZE):
		var slot := GhostSlot.new()
		slot.sprite = Sprite2D.new()
		slot.sprite.visible = false
		slot.sprite.centered = true
		slot.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		slot.sprite.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
		slot.sprite.z_as_relative = false
		slot.sprite.z_index = DepthPlane.BASE_Z_INDEX - 1
		slot.sprite.material = _ghost_material
		add_child(slot.sprite)
		_slots.append(slot)


func spawn_ghost(source_sprite: Sprite2D, tint: Color = Color(0.22, 0.95, 1.0, 0.72), duration: float = 0.20, drift: Vector2 = Vector2.ZERO) -> void:
	if source_sprite == null or source_sprite.texture == null or _slots.is_empty():
		return
	var slot: GhostSlot = _slots[_next_idx]
	_next_idx = (_next_idx + 1) % _slots.size()
	slot.sprite.texture = source_sprite.texture
	slot.sprite.hframes = source_sprite.hframes
	slot.sprite.vframes = source_sprite.vframes
	slot.sprite.frame = source_sprite.frame
	var gpos := source_sprite.global_position
	var max_y := (488.0 + DepthPlane.MAX_Z) if absf(source_sprite.global_rotation) > 0.25 else (504.0 + DepthPlane.MAX_Z)
	gpos.y = minf(gpos.y, max_y) # Keep normal and spinning ghosts cleanly above dojo floor highlight
	slot.sprite.global_position = gpos
	var actor_z := DepthPlane.BASE_Z_INDEX
	var p := source_sprite.get_parent()
	while p != null:
		if p is PlayerController or p is EnemyController:
			actor_z = (p as CanvasItem).z_index
			break
		p = p.get_parent()
	slot.sprite.z_index = clampi(actor_z - 1, 10, 200)
	slot.sprite.global_rotation = source_sprite.global_rotation
	slot.sprite.scale = source_sprite.global_scale
	slot.base_scale = source_sprite.global_scale
	slot.sprite.modulate = tint
	slot.sprite.visible = true
	slot.sprite.reset_physics_interpolation()
	slot.base_color = tint
	# Shift hot silhouettes toward deep indigo/crimson as they dissolve (anime chromatic echo!)
	if tint.r > 0.85 and tint.g < 0.65:
		slot.end_color = Color(0.48, 0.08, 0.26, 0.0)
	elif tint.r > 0.85 and tint.g >= 0.65:
		slot.end_color = Color(0.96, 0.34, 0.14, 0.0)
	else:
		slot.end_color = Color(0.16, 0.28, 0.86, 0.0)
	slot.drift_vel = drift
	slot.duration = duration
	slot.age = 0.0


func get_pool_capacity() -> int:
	return _slots.size()


func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	for slot: GhostSlot in _slots:
		if not slot.sprite.visible:
			continue
		slot.age += real_delta
		if slot.age >= slot.duration:
			slot.sprite.visible = false
			continue
		var t := clampf(slot.age / slot.duration, 0.0, 1.0)
		var alpha := pow(1.0 - t, 1.35) * slot.base_color.a
		var cur_rgb := slot.base_color.lerp(slot.end_color, pow(t, 0.85))
		slot.sprite.modulate = Color(cur_rgb.r, cur_rgb.g, cur_rgb.b, alpha)
		if slot.drift_vel.length_squared() > 0.1:
			slot.sprite.global_position += slot.drift_vel * real_delta * (1.0 - t * 0.6)
		var expand := 1.0 + t * 0.075
		slot.sprite.scale = Vector2(slot.base_scale.x * expand, slot.base_scale.y * expand)


func clear_all() -> void:
	for slot: GhostSlot in _slots:
		slot.sprite.visible = false
		slot.age = slot.duration
