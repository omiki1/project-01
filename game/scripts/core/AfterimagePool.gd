class_name AfterimagePool
extends Node2D

const POOL_SIZE := 5

class GhostSlot:
	extends RefCounted
	var sprite: Sprite2D
	var age: float = 1.0
	var duration: float = 0.18
	var base_color: Color = Color(0.22, 0.95, 1.0, 0.65)


var _slots: Array[GhostSlot] = []
var _next_idx: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 4
	for _i in range(POOL_SIZE):
		var slot := GhostSlot.new()
		slot.sprite = Sprite2D.new()
		slot.sprite.visible = false
		slot.sprite.centered = true
		slot.sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(slot.sprite)
		_slots.append(slot)


func spawn_ghost(source_sprite: Sprite2D, tint: Color = Color(0.22, 0.95, 1.0, 0.65), duration: float = 0.18) -> void:
	if source_sprite == null or source_sprite.texture == null or _slots.is_empty():
		return
	var slot: GhostSlot = _slots[_next_idx]
	_next_idx = (_next_idx + 1) % _slots.size()
	slot.sprite.texture = source_sprite.texture
	slot.sprite.hframes = source_sprite.hframes
	slot.sprite.vframes = source_sprite.vframes
	slot.sprite.frame = source_sprite.frame
	slot.sprite.global_position = source_sprite.global_position
	slot.sprite.scale = source_sprite.global_scale
	slot.sprite.modulate = tint
	slot.sprite.visible = true
	slot.base_color = tint
	slot.duration = duration
	slot.age = 0.0


func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	for slot: GhostSlot in _slots:
		if not slot.sprite.visible:
			continue
		slot.age += real_delta
		if slot.age >= slot.duration:
			slot.sprite.visible = false
			continue
		var alpha := (1.0 - slot.age / slot.duration) * slot.base_color.a
		slot.sprite.modulate = Color(slot.base_color.r, slot.base_color.g, slot.base_color.b, alpha)


func clear_all() -> void:
	for slot: GhostSlot in _slots:
		slot.sprite.visible = false
		slot.age = slot.duration
