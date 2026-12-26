class_name FeatherStep
extends Node2D

## Wave 5 三号借势 (F2)「踏羽」: a one-shot rebound perch left behind when a
## player-deflected Kite feather dart ends its flight. Pure rectangle detection
## (no CollisionShape2D), mirroring HazardZone/BambooSpring resolution patterns.

const STEP_WIDTH := 72.0
const STEP_HEIGHT := 14.0
const LIFETIME_FRAMES := 240
const FADE_FRAMES := 28

const GLOW := preload("res://assets/arena/glow.tres")
const DART_TEX := preload("res://assets/vfx/proj_feather_dart.png")

var depth_z: float = 0.0
var consumed: bool = false
var source_boss: Node = null

var _age_frames: int = 0
var _time: float = 0.0


func _ready() -> void:
	depth_z = DepthPlane.clamp_z(depth_z)
	z_index = DepthPlane.hazard_z_index(depth_z) + 2
	texture_filter = TEXTURE_FILTER_NEAREST


func get_world_rect() -> Rect2:
	return Rect2(global_position + Vector2(-STEP_WIDTH * 0.5, -STEP_HEIGHT), Vector2(STEP_WIDTH, STEP_HEIGHT))


func consume() -> void:
	if consumed:
		return
	consumed = true
	queue_free()


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return
	_age_frames += 1
	_time += delta
	if _age_frames >= LIFETIME_FRAMES:
		queue_free()
		return
	queue_redraw()


func _draw() -> void:
	var fade := clampf(float(LIFETIME_FRAMES - _age_frames) / float(FADE_FRAMES), 0.0, 1.0)
	var intro := clampf(float(_age_frames) / 6.0, 0.0, 1.0)
	var alpha := fade * intro
	if alpha <= 0.0:
		return
	var half_w := STEP_WIDTH * 0.5
	var bob := sin(_time * 5.0) * 1.5
	# Soft cyan perch glow under the feathers (existing glow asset only).
	draw_texture_rect(GLOW, Rect2(-half_w - 14.0, -STEP_HEIGHT - 12.0 + bob, STEP_WIDTH + 28.0, 30.0), false, Color(0.45, 0.92, 1.0, 0.38 * alpha))
	draw_texture_rect(GLOW, Rect2(-half_w, -STEP_HEIGHT - 2.0 + bob, STEP_WIDTH, 12.0), false, Color(0.75, 0.98, 1.0, 0.30 * alpha))
	# Twin settled feather darts lying flat as the step surface.
	if DART_TEX != null:
		var frames := 5
		var cw := float(DART_TEX.get_width()) / float(frames)
		var ch := float(DART_TEX.get_height())
		for i in range(2):
			var fx := -18.0 + float(i) * 36.0
			var tilt := -0.10 if i == 0 else 0.10
			var f_idx := 1 if i == 0 else 3
			draw_set_transform(Vector2(fx, -STEP_HEIGHT * 0.55 + bob), tilt, Vector2(2.2, 2.0))
			draw_texture_rect_region(DART_TEX, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), Rect2(float(f_idx) * cw, 0.0, cw, ch), Color(0.62, 0.95, 1.0, 0.92 * alpha))
			draw_set_transform(Vector2.ZERO)
	else:
		draw_line(Vector2(-half_w, -7.0 + bob), Vector2(half_w, -7.0 + bob), Color(0.53, 0.93, 1.0, 0.9 * alpha), 3.0)
	# Spine highlight so the usable surface reads at a glance.
	draw_line(Vector2(-half_w + 4.0, -STEP_HEIGHT + 1.0 + bob), Vector2(half_w - 4.0, -STEP_HEIGHT + 1.0 + bob), Color(0.85, 1.0, 1.0, 0.75 * alpha), 1.6)
	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-half_w, -STEP_HEIGHT, STEP_WIDTH, STEP_HEIGHT), Color(0.53, 0.93, 1.0, 0.9), false, 1.5)
