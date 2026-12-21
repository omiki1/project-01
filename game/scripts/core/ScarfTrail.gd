class_name ScarfTrail
extends Node2D

## 7-node Verlet physics ninja scarf anchored to the player's collar.
## Uses tapered stroke segments + round caps so sharp 180-degree whips never trigger polygon triangulation errors.

const NODE_COUNT := 7
const SEG_LEN := 9.5

var anchor_node: Node2D = null
var facing: int = 1
var accent_mode: StringName = &"normal" # normal | charge | flash

var _points: PackedVector2Array = PackedVector2Array()
var _prev_points: PackedVector2Array = PackedVector2Array()
var _time: float = 0.0


func _ready() -> void:
	z_index = 6
	_points.resize(NODE_COUNT)
	_prev_points.resize(NODE_COUNT)
	reset_at(Vector2.ZERO)


func reset_at(anchor_world: Vector2) -> void:
	for i in range(NODE_COUNT):
		var p := anchor_world + Vector2(-float(i) * SEG_LEN * float(facing), float(i) * 1.8)
		_points[i] = p
		_prev_points[i] = p
	queue_redraw()


func _physics_process(delta: float) -> void:
	if anchor_node == null or not is_instance_valid(anchor_node):
		return
	_time += delta
	var head := anchor_node.global_position + Vector2(-7.0 * float(facing), -76.0)
	_points[0] = head
	_prev_points[0] = head

	var wind_x := -float(facing) * (150.0 + 65.0 * sin(_time * 6.5))
	var wind_y := 55.0 + 35.0 * cos(_time * 8.2)
	var damping := 0.84

	for i in range(1, NODE_COUNT):
		var cur := _points[i]
		var vel := (cur - _prev_points[i]) * damping
		_prev_points[i] = cur
		var wave := sin(_time * 12.0 - float(i) * 0.75) * 18.0
		_points[i] = cur + vel + Vector2(wind_x, wind_y + wave) * delta * delta * 18.0

	for _iter in range(3):
		_points[0] = head
		for i in range(1, NODE_COUNT):
			var prev := _points[i - 1]
			var diff := _points[i] - prev
			var dist := diff.length()
			if dist > 0.001:
				_points[i] = prev + (diff / dist) * SEG_LEN

	queue_redraw()


func _draw() -> void:
	if _points.size() < 2:
		return
	var base_col := Color(0.86, 0.16, 0.22, 0.94)
	var edge_col := Color(1.0, 0.44, 0.36, 0.85)
	var glow_col := Color(0.0, 0.0, 0.0, 0.0)
	match accent_mode:
		&"charge":
			base_col = Color(1.0, 0.68, 0.18, 0.96)
			edge_col = Color(1.0, 0.95, 0.62, 0.95)
			glow_col = Color(1.0, 0.72, 0.22, 0.30)
		&"flash":
			base_col = Color(0.24, 0.92, 1.0, 0.96)
			edge_col = Color(0.92, 1.0, 1.0, 0.95)
			glow_col = Color(0.24, 0.94, 1.0, 0.34)
		&"flow_s":
			base_col = Color(0.96, 0.26, 0.20, 0.96)
			edge_col = Color(1.0, 0.84, 0.34, 0.95)
			glow_col = Color(1.0, 0.50, 0.18, 0.26)
		&"flow_ss":
			base_col = Color(1.0, 0.36, 0.24, 0.98)
			edge_col = Color(1.0, 0.96, 0.72, 0.98)
			glow_col = Color(1.0, 0.82, 0.28, 0.36)

	for i in range(NODE_COUNT - 1):
		var t := float(i) / float(NODE_COUNT - 1)
		var width := lerpf(8.8, 2.4, t)
		var a := _points[i]
		var b := _points[i + 1]
		if glow_col.a > 0.01:
			draw_line(a, b, glow_col, width * 1.95, true)
		draw_line(a, b, base_col, width, true)
		draw_circle(b, width * 0.48, base_col)
		draw_line(a + Vector2(0.0, -width * 0.28), b + Vector2(0.0, -width * 0.25), edge_col, maxf(1.0, width * 0.22), true)
