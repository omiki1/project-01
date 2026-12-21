class_name SwordReturn
extends Node2D

## The idle sheet already contains a scabbard. Animate only the exposed blade,
## guard and forearm in local character coordinates, ending at the idle hilt.
var _progress := 0.0


func _init() -> void:
	visible = false
	z_index = 7


func pose(actor: PlayerController, progress: float) -> void:
	_progress = progress
	visible = progress < 0.86
	scale.x = actor.get_facing()
	actor.animator.set_lean_angle(0.085 * scale.x * sin(progress * PI))
	queue_redraw()


func _draw() -> void:
	var align := smoothstep(0.0, 0.37, _progress)
	var slide := smoothstep(0.34, 0.87, _progress)
	var opening := Vector2(8, -52)
	var tip := opening.lerp(Vector2(43, -88), 1.0 - align)
	var axis := Vector2.from_angle(lerpf(1.95, -0.34, align))
	var guard := tip + axis * (36.0 * (1.0 - slide))
	var hand := guard + axis * 5
	var elbow := Vector2(10, -62).lerp(hand, 0.45) + Vector2(-4, 9)
	var sleeve := PackedVector2Array([Vector2(0, -73), elbow, hand])
	draw_polyline(sleeve, Color("10131f"), 9)
	draw_polyline(sleeve, Color("343a75"), 5)
	draw_line(tip, guard, Color("12213d"), 4)
	draw_line(tip, guard, Color("d0f5ff"), 2)
	draw_line(guard, guard + axis * 15, Color("100f20"), 5)
	draw_line(guard - axis.orthogonal() * 5, guard + axis.orthogonal() * 5, Color("e8bb72"), 3)
	draw_circle(hand, 3, Color("9c5946"))
