class_name Hurtbox
extends Area2D

@export var box_size: Vector2 = Vector2(44.0, 96.0)
@export var box_offset: Vector2 = Vector2(0.0, -48.0)

var owner_actor: Node = null
var _shape_node: CollisionShape2D
var _rect_shape: RectangleShape2D


func _ready() -> void:
	monitorable = true
	monitoring = false
	_shape_node = CollisionShape2D.new()
	_rect_shape = RectangleShape2D.new()
	_rect_shape.size = box_size
	_shape_node.shape = _rect_shape
	_shape_node.position = box_offset
	add_child(_shape_node)
	CombatDirector.debug_flags_changed.connect(queue_redraw)


func set_vulnerable(enabled: bool) -> void:
	if _shape_node != null:
		_shape_node.disabled = not enabled
	monitorable = enabled
	queue_redraw()


func set_box_size(new_size: Vector2, new_offset: Vector2 = Vector2.ZERO) -> void:
	box_size = new_size
	box_offset = new_offset
	if _rect_shape != null:
		_rect_shape.size = new_size
	if _shape_node != null:
		_shape_node.position = box_offset
	queue_redraw()


func get_world_rect() -> Rect2:
	var half := _rect_shape.size * 0.5
	var center := global_position + _shape_node.position
	return Rect2(center - half, _rect_shape.size)


func _draw() -> void:
	if not CombatDirector.show_hitboxes:
		return
	var half := _rect_shape.size * 0.5
	var rect := Rect2(_shape_node.position - half, _rect_shape.size)
	var col := Color(0.24, 0.65, 1.0, 0.85) if monitorable else Color(0.6, 0.6, 0.6, 0.45)
	draw_rect(rect, Color(col.r, col.g, col.b, 0.16), true)
	draw_rect(rect, col, false, 2.0)
