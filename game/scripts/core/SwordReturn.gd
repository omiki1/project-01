class_name SwordReturn
extends Node2D

## Luminous katana-sheath glint & settling aura on victory using real pixel-art VFX sprite strips.
const RING_TEX := preload("res://assets/vfx/fx_shockwave_ring.png")
const GLINT_TEX := preload("res://assets/vfx/fx_glint_star.png")

var _progress := 0.0


func _init() -> void:
	visible = false
	z_index = 7
	texture_filter = TEXTURE_FILTER_NEAREST


func pose(actor: PlayerController, progress: float) -> void:
	_progress = progress
	visible = progress < 0.90
	scale.x = actor.get_facing()
	actor.animator.set_lean_angle(0.065 * scale.x * sin(progress * PI))
	queue_redraw()


func _draw() -> void:
	var t := clampf(_progress / 0.90, 0.0, 0.999)
	var center := Vector2(10.0, -52.0)
	var gather := sin(t * PI)
	if gather > 0.02:
		var rcw := float(RING_TEX.get_width()) / 4.0
		var rch := float(RING_TEX.get_height())
		var rf := clampi(int(floor((1.0 - t) * 4.0)), 0, 3)
		var rsz := lerpf(64.0, 22.0, smoothstep(0.0, 0.78, t))
		draw_texture_rect_region(
			RING_TEX,
			Rect2(center.x - rsz * 0.5, center.y - rsz * 0.5, rsz, rsz),
			Rect2(float(rf) * rcw, 0.0, rcw, rch),
			Color(1.0, 0.86, 0.48, gather * 0.78)
		)
	if t >= 0.52:
		var ft := clampf((t - 0.52) / 0.38, 0.0, 0.999)
		var flash := sin(ft * PI)
		var gcw := float(GLINT_TEX.get_width()) / 4.0
		var gch := float(GLINT_TEX.get_height())
		var gf := clampi(int(floor(ft * 4.0)), 0, 3)
		var gsz := 58.0 * (0.65 + 0.55 * flash)
		draw_texture_rect_region(
			GLINT_TEX,
			Rect2(center.x - gsz * 0.5, center.y - gsz * 0.5, gsz, gsz),
			Rect2(float(gf) * gcw, 0.0, gcw, gch),
			Color(1.0, 0.94, 0.66, flash * 0.96)
		)
