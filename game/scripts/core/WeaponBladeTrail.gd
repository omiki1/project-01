class_name WeaponBladeTrail
extends Node2D

## Real-time 60Hz katana-tip energy ribbon rendered with BLEND_MODE_ADD.
## Subdivides consecutive samples with Catmull-Rom splines and tapers both ends to 0px
## for silky-smooth liquid-light anime sword trails with zero polygonal kinks or triangulation errors.

const MAX_SAMPLES := 14
const SUBDIVISIONS := 5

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
	z_index = 22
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


static func _catmull_rom(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var t2 := t * t
	var t3 := t2 * t
	return 0.5 * (
		(2.0 * p1)
		+ (-p0 + p2) * t
		+ (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2
		+ (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3
	)


func _draw() -> void:
	if _samples.size() < 2:
		return

	# Split samples into contiguous non-broken chains
	var chains: Array[Array] = []
	var cur_chain: Array[TrailSample] = []
	for s: TrailSample in _samples:
		if s.break_before and not cur_chain.is_empty():
			if cur_chain.size() >= 2:
				chains.append(cur_chain)
			cur_chain = []
		cur_chain.append(s)
	if cur_chain.size() >= 2:
		chains.append(cur_chain)

	for chain: Array in chains:
		_draw_smooth_chain(chain)


func _draw_smooth_chain(chain: Array) -> void:
	var n := chain.size()
	var pts: PackedVector2Array = PackedVector2Array()
	var widths: PackedFloat32Array = PackedFloat32Array()
	var lives: PackedFloat32Array = PackedFloat32Array()
	var cores: Array[Color] = []
	var mids: Array[Color] = []
	var glows: Array[Color] = []

	for i in range(n - 1):
		var s0: TrailSample = chain[maxi(0, i - 1)]
		var s1: TrailSample = chain[i]
		var s2: TrailSample = chain[i + 1]
		var s3: TrailSample = chain[mini(n - 1, i + 2)]
		var l1 := 1.0 - clampf(s1.age / s1.duration, 0.0, 1.0)
		var l2 := 1.0 - clampf(s2.age / s2.duration, 0.0, 1.0)

		var steps := SUBDIVISIONS
		for k in range(steps + (1 if i == n - 2 else 0)):
			var t := float(k) / float(steps)
			var p := _catmull_rom(s0.pos, s1.pos, s2.pos, s3.pos, t)
			pts.append(p)
			widths.append(lerpf(s1.width, s2.width, t))
			lives.append(lerpf(l1, l2, t))
			cores.append(s1.core_color.lerp(s2.core_color, t))
			mids.append(s1.mid_color.lerp(s2.mid_color, t))
			glows.append(s1.glow_color.lerp(s2.glow_color, t))

	var total := pts.size()
	if total < 2:
		return

	for i in range(1, total):
		var a := pts[i - 1]
		var b := pts[i]
		if a.distance_squared_to(b) < 0.25:
			continue
		var chain_u := float(i) / float(total - 1)
		# Smoothly taper both tail (0.0) and blade-tip head (1.0) so zero blunt caps appear
		var head_taper := clampf((1.0 - chain_u) * 6.0, 0.12, 1.0)
		var tail_taper := pow(chain_u, 0.85)
		var taper := pow(lives[i], 1.15) * tail_taper * head_taper
		var w := widths[i] * taper
		if w <= 0.30:
			continue

		var g_col := Color(glows[i].r, glows[i].g, glows[i].b, glows[i].a * taper)
		var m_col := Color(mids[i].r, mids[i].g, mids[i].b, mids[i].a * taper)
		var c_col := Color(cores[i].r, cores[i].g, cores[i].b, cores[i].a * taper)

		draw_line(a, b, g_col, w * 2.15, true)
		draw_circle(b, w * 0.92, g_col)
		draw_line(a, b, m_col, w * 1.05, true)
		draw_circle(b, w * 0.44, m_col)
		draw_line(a, b, c_col, maxf(1.0, w * 0.34), true)
