class_name WeaponBladeTrail
extends Node2D

## Real-time 60Hz katana-tip sparkle & glint trail rendered exclusively with pixel-art VFX sprite sheets.

const MAX_SAMPLES := 14
const SUBDIVISIONS := 3
const SPARKLE_TEX := preload("res://assets/vfx/fx_sparkle_burst.png")
const GLINT_TEX := preload("res://assets/vfx/fx_glint_star.png")

class TrailSample:
	extends RefCounted
	var pos: Vector2
	var width: float = 10.0
	var core_color: Color = Color(0.96, 0.99, 1.0, 0.95)
	var mid_color: Color = Color(0.28, 0.92, 1.0, 0.64)
	var glow_color: Color = Color(0.14, 0.60, 1.0, 0.28)
	var age: float = 0.0
	var duration: float = 0.18
	var break_before: bool = false


var _samples: Array[TrailSample] = []
var _pending_break: bool = true


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = DepthPlane.TRAIL_Z_INDEX
	texture_filter = TEXTURE_FILTER_NEAREST
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	material = add_mat


func break_chain() -> void:
	_pending_break = true


func push_tip(
	world_pos: Vector2,
	width: float,
	core_col: Color,
	mid_col: Color,
	glow_col: Color,
	duration: float = 0.18
) -> void:
	var s := TrailSample.new()
	s.pos = world_pos
	s.width = width
	s.core_color = core_col
	s.mid_color = mid_col
	s.glow_color = glow_col
	s.duration = duration
	s.break_before = _pending_break
	_pending_break = false
	_samples.append(s)
	if _samples.size() > MAX_SAMPLES:
		_samples.pop_front()
		if not _samples.is_empty():
			_samples[0].break_before = true
	queue_redraw()


func clear_all() -> void:
	_samples.clear()
	_pending_break = true
	queue_redraw()


func get_sample_count() -> int:
	return _samples.size()


func _process(delta: float) -> void:
	if _samples.is_empty():
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	var alive: Array[TrailSample] = []
	var broken := false
	for s: TrailSample in _samples:
		s.age += real_delta
		if s.age < s.duration:
			if broken:
				s.break_before = true
				broken = false
			alive.append(s)
		else:
			broken = true
	_samples = alive
	if _samples.is_empty():
		_pending_break = true
	queue_redraw()


func _draw() -> void:
	if _samples.is_empty():
		return
	var sp_cw := float(SPARKLE_TEX.get_width()) / 6.0
	var sp_ch := float(SPARKLE_TEX.get_height())
	var gl_cw := float(GLINT_TEX.get_width()) / 4.0
	var gl_ch := float(GLINT_TEX.get_height())

	for i in range(_samples.size()):
		var s: TrailSample = _samples[i]
		var t := clampf(s.age / maxf(0.01, s.duration), 0.0, 0.999)
		var life := 1.0 - t
		var f_idx := clampi(int(floor(t * 6.0)), 0, 5)
		var sz := maxf(14.0, s.width * 2.4 * life)
		var col := Color(s.mid_color.r, s.mid_color.g, s.mid_color.b, s.mid_color.a * life * 0.95)
		draw_texture_rect_region(
			SPARKLE_TEX,
			Rect2(s.pos.x - sz * 0.5, s.pos.y - sz * 0.5, sz, sz),
			Rect2(float(f_idx) * sp_cw, 0.0, sp_cw, sp_ch),
			col
		)

	var lead: TrailSample = _samples[_samples.size() - 1]
	var lead_t := clampf(lead.age / maxf(0.01, lead.duration), 0.0, 0.999)
	if lead_t < 0.72:
		var gf := clampi(int(floor(lead_t * 4.0)), 0, 3)
		var gsz := maxf(24.0, lead.width * 3.0 * (1.0 - lead_t))
		var gcol := Color(lead.core_color.r, lead.core_color.g, lead.core_color.b, (1.0 - lead_t) * 0.92)
		draw_texture_rect_region(
			GLINT_TEX,
			Rect2(lead.pos.x - gsz * 0.5, lead.pos.y - gsz * 0.5, gsz, gsz),
			Rect2(float(gf) * gl_cw, 0.0, gl_cw, gl_ch),
			gcol
		)
