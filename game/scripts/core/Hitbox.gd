class_name Hitbox
extends Area2D

var owner_actor: Node = null
var active: bool = false
var attack_instance_id: int = 0
var segment_index: int = 0
var move_id: StringName = &""
var move_label: String = ""
var current_effect: HitEffectData = null
var facing: int = 1

var _shape_node: CollisionShape2D
var _rect_shape: RectangleShape2D


func _init() -> void:
	monitorable = true
	monitoring = false


func _ready() -> void:
	_shape_node = CollisionShape2D.new()
	_rect_shape = RectangleShape2D.new()
	_rect_shape.size = Vector2(64.0, 48.0)
	_shape_node.shape = _rect_shape
	_shape_node.disabled = true
	add_child(_shape_node)


func activate(
	p_owner: Node,
	p_instance_id: int,
	p_segment: HitboxSegmentData,
	p_move_id: StringName,
	p_move_label: String,
	p_facing: int
) -> void:
	owner_actor = p_owner
	attack_instance_id = p_instance_id
	segment_index = p_segment.segment_index
	move_id = p_move_id
	move_label = p_move_label
	current_effect = p_segment.effect
	facing = 1 if p_facing >= 0 else -1
	active = true

	var offset := Vector2(p_segment.box_offset.x * float(facing), p_segment.box_offset.y)
	_shape_node.position = offset
	_rect_shape.size = p_segment.box_size
	_shape_node.disabled = false
	monitoring = true
	queue_redraw()


func deactivate() -> void:
	active = false
	current_effect = null
	if _shape_node != null:
		_shape_node.disabled = true
	monitoring = false
	queue_redraw()


func get_world_rect() -> Rect2:
	var half := _rect_shape.size * 0.5
	var center := global_position + _shape_node.position
	return Rect2(center - half, _rect_shape.size)


func _draw() -> void:
	if not CombatDirector.show_hitboxes or not active:
		return
	var half := _rect_shape.size * 0.5
	var rect := Rect2(_shape_node.position - half, _rect_shape.size)
	draw_rect(rect, Color(1.0, 0.22, 0.28, 0.28), true)
	draw_rect(rect, Color(1.0, 0.30, 0.35, 0.95), false, 2.0)
