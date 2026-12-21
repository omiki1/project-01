class_name SwordReturn
extends Node2D

## Pure luminous katana-sheath glint & settling aura on victory (fits every hero sprite pack
## cleanly with zero overlaid legacy forearm or short-blade geometry).
var _progress := 0.0


func _init() -> void:
	visible = false
	z_index = 7


func pose(actor: PlayerController, progress: float) -> void:
	_progress = progress
	visible = progress < 0.90
	scale.x = actor.get_facing()
	actor.animator.set_lean_angle(0.065 * scale.x * sin(progress * PI))
	queue_redraw()


func _draw() -> void:
	var t := clampf(_progress / 0.90, 0.0, 1.0)
	var center := Vector2(10.0, -52.0)
	# Subtle golden-cyan sheath energy gathering around the hilt before the final click glint
	var gather := sin(t * PI)
	if gather > 0.02:
		var r := lerpf(34.0, 8.0, smoothstep(0.0, 0.78, t))
		draw_arc(center, r, 0.0, TAU, 24, Color(0.96, 0.82, 0.44, gather * 0.48), 1.8, true)
	if t >= 0.56:
		var flash := sin(clampf((t - 0.56) / 0.34, 0.0, 1.0) * PI)
		var arm := 26.0 * flash
		var col_outer := Color(1.0, 0.84, 0.42, flash * 0.85)
		var col_core := Color(1.0, 0.98, 0.90, flash * 0.96)
		draw_line(center + Vector2(-arm, 0.0), center + Vector2(arm, 0.0), col_outer, 3.2, true)
		draw_line(center + Vector2(0.0, -arm * 0.85), center + Vector2(0.0, arm * 0.85), col_outer, 3.2, true)
		draw_line(center + Vector2(-arm * 0.65, 0.0), center + Vector2(arm * 0.65, 0.0), col_core, 1.4, true)
		draw_circle(center, 3.8 * flash, col_core)
