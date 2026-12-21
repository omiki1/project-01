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

	var half_w := PackedFloat32Array()
	half_w.resize(total)
	for i in range(total):
		var chain_u := float(i) / float(total - 1)
		var head_taper := clampf((1.0 - chain_u) * 6.5, 0.08, 1.0)
		var tail_taper := pow(chain_u, 0.82)
		var taper := pow(lives[i], 1.15) * tail_taper * head_taper
		half_w[i] = widths[i] * taper

	# Draw mathematically convex per-segment trapezoid strips (zero bowtie self-intersections, zero additive beads!)
	for i in range(1, total):
		var a := pts[i - 1]
		var b := pts[i]
		var seg := b - a
		var seg_len_sq := seg.length_squared()
		if seg_len_sq < 1.0:
			continue
		var wa := half_w[i - 1]
		var wb := half_w[i]
		if wa <= 0.40 and wb <= 0.40:
			continue
		var t_dir := seg / sqrt(seg_len_sq)
		var seg_n := Vector2(-t_dir.y, t_dir.x)

		var taper_a := clampf(lives[i - 1] * pow(float(i - 1) / float(total - 1), 0.7), 0.0, 1.0)
		var taper_b := clampf(lives[i] * pow(float(i) / float(total - 1), 0.7), 0.0, 1.0)
		var alpha_s := maxf(taper_a, taper_b)
		var g_col := Color(glows[i].r, glows[i].g, glows[i].b, glows[i].a * alpha_s * 0.85)
		var m_col := Color(mids[i].r, mids[i].g, mids[i].b, mids[i].a * alpha_s * 0.92)
		var c_col := Color(cores[i].r, cores[i].g, cores[i].b, cores[i].a * alpha_s)

		_draw_convex_ribbon_seg(a, b, seg_n, wa * 1.45, wb * 1.45, g_col)
		_draw_convex_ribbon_seg(a, b, seg_n, wa * 0.72, wb * 0.72, m_col)
		# Razor specular edge along leading blade spine
		draw_line(a + seg_n * (wa * 0.28), b + seg_n * (wb * 0.28), c_col, maxf(1.2, (wa + wb) * 0.16), true)

	# Crisp blade-tip specular star glint on fresh leading head
	var tip_life := lives[total - 1]
	if tip_life > 0.35:
		var tip := pts[total - 1]
		var tip_col := cores[total - 1]
		var star_r := widths[total - 1] * tip_life * 0.75
		var c_tip := Color(tip_col.r, tip_col.g, tip_col.b, tip_life * 0.85)
		draw_line(tip + Vector2(-star_r, 0.0), tip + Vector2(star_r, 0.0), c_tip, 1.8, true)
		draw_line(tip + Vector2(0.0, -star_r), tip + Vector2(0.0, star_r), c_tip, 1.8, true)


func _draw_convex_ribbon_seg(a: Vector2, b: Vector2, n: Vector2, wa: float, wb: float, col: Color) -> void:
	if wa < 0.35:
		if wb >= 0.35:
			draw_colored_polygon(PackedVector2Array([a, b + n * wb, b - n * wb]), col)
		return
	if wb < 0.35:
		draw_colored_polygon(PackedVector2Array([a + n * wa, b, a - n * wa]), col)
		return
	draw_colored_polygon(PackedVector2Array([a + n * wa, b + n * wb, b - n * wb, a - n * wa]), col)
