class_name InkScrollView
extends Control

const SCROLL_ART := preload("res://assets/arena/scroll.png")
const INK_DARK := Color("241b1c")
const INK_SOFT := Color("4c4240")
const INK_JADE := Color("2f5852")
const INK_CINNABAR := Color("a52a25")
const INK_GOLD := Color("966223")
const PAPER_MIST := Color("f1e5cd")

var model: InkScrollDoc = null
var _title := SystemFont.new()
var _body := SystemFont.new()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title.font_names = ["LXGW WenKai", "KaiTi", "STKaiti", "Noto Serif CJK SC", "SimSun"]
	_title.font_weight = 700
	_body.font_names = ["Source Han Serif SC", "Noto Serif SC", "Noto Serif CJK SC", "Microsoft YaHei UI", "PingFang SC"]
	_body.font_weight = 600
	queue_redraw()


func set_model(doc: InkScrollDoc) -> void:
	model = doc
	queue_redraw()


func _draw() -> void:
	draw_texture_rect(SCROLL_ART, Rect2(Vector2.ZERO, size), false)
	if model == null:
		return
	var inner := Rect2(size.x * 0.086, size.y * 0.192, size.x * 0.822, size.y * 0.592)
	for motif: InkMotif in model.motifs:
		_draw_motif(inner, motif)
	_draw_inscription(inner)


func _at(inner: Rect2, normalized: Vector2) -> Vector2:
	return inner.position + Vector2(normalized.x * inner.size.x, normalized.y * inner.size.y)


func _unit(inner: Rect2) -> float:
	return inner.size.y / 210.0


func _draw_inscription(inner: Rect2) -> void:
	var unit := _unit(inner)
	var title_px := clampi(roundi(25.0 * unit), 15, 42)
	var sub_px := clampi(roundi(12.5 * unit), 9, 22)
	var foot_px := clampi(roundi(14.0 * unit), 10, 24)
	var title_pos := Vector2(inner.position.x + 13.0 * unit, inner.position.y + 30.0 * unit)
	draw_string_outline(_title, title_pos, model.title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px, 5, Color(PAPER_MIST, 0.94))
	draw_string(_title, title_pos, model.title, HORIZONTAL_ALIGNMENT_LEFT, -1, title_px, INK_DARK)
	var sub_text := "%s  ·  %s" % [model.subtitle, model.outcome]
	draw_string_outline(_body, title_pos + Vector2(2.0, sub_px + 9.0 * unit), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, 4, Color(PAPER_MIST, 0.90))
	draw_string(_body, title_pos + Vector2(2.0, sub_px + 9.0 * unit), sub_text, HORIZONTAL_ALIGNMENT_LEFT, -1, sub_px, INK_SOFT)
	var foot := "卷品 · %s     卷分 %d" % [model.grade_label(), model.score]
	var foot_pos := Vector2(inner.position.x + 14.0 * unit, inner.end.y - 12.0 * unit)
	draw_string_outline(_title, foot_pos, foot, HORIZONTAL_ALIGNMENT_LEFT, -1, foot_px, 4, Color(PAPER_MIST, 0.92))
	draw_string(_title, foot_pos, foot, HORIZONTAL_ALIGNMENT_LEFT, -1, foot_px, INK_DARK)
	var mark := "无伤" if model.no_damage() and model.victory else ("%02d:%02d" % [int(model.elapsed) / 60, int(model.elapsed) % 60])
	var mark_w := _body.get_string_size(mark, HORIZONTAL_ALIGNMENT_LEFT, -1, foot_px).x
	var mark_pos := Vector2(inner.end.x - mark_w - 14.0 * unit, inner.end.y - 12.0 * unit)
	draw_string_outline(_body, mark_pos, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, foot_px, 4, Color(PAPER_MIST, 0.92))
	draw_string(_body, mark_pos, mark, HORIZONTAL_ALIGNMENT_LEFT, -1, foot_px, INK_CINNABAR if mark == "无伤" else INK_SOFT)


func _draw_motif(inner: Rect2, motif: InkMotif) -> void:
	match motif.kind:
		InkMotif.Kind.BAMBOO:
			_draw_bamboo(inner, motif)
		InkMotif.Kind.ROCK:
			_draw_rock(inner, motif)
		InkMotif.Kind.WIND:
			_draw_wind(inner, motif)
		InkMotif.Kind.MOON:
			_draw_moon(inner, motif)
		InkMotif.Kind.PLUM:
			_draw_plum(inner, motif)
		InkMotif.Kind.FEATHER:
			_draw_feather(inner, motif)
		InkMotif.Kind.STAIN:
			_draw_stain(inner, motif)
		InkMotif.Kind.SEAL:
			_draw_seal(inner, motif)


func _petal(center: Vector2, tip: Vector2, half_width: float, color: Color) -> void:
	var direction := tip - center
	if direction.length_squared() < 0.001:
		return
	var axis := direction.normalized()
	var side := Vector2(-axis.y, axis.x) * half_width
	draw_colored_polygon(PackedVector2Array([
		center - axis * half_width * 0.5,
		center + side + axis * direction.length() * 0.18,
		tip,
		center - side + axis * direction.length() * 0.18,
	]), color)


func _curve_point(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, t: float) -> Vector2:
	var u := 1.0 - t
	return p0 * u * u * u + p1 * 3.0 * u * u * t + p2 * 3.0 * u * t * t + p3 * t * t * t


func _curve_points(p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(steps + 1):
		points.append(_curve_point(p0, p1, p2, p3, float(i) / float(steps)))
	return points


func _draw_bamboo(inner: Rect2, motif: InkMotif) -> void:
	var unit := _unit(inner)
	var base := _at(inner, motif.pos)
	var length := inner.size.y * (0.40 + 0.055 * float(motif.variant % 3)) * motif.scale
	var lean := motif.rotation + (float(motif.variant % 3) - 1.0) * 0.045
	var axis := Vector2(sin(lean), -cos(lean))
	var top := base + axis * length
	var stalk_color := Color(INK_JADE, 0.58)
	for seg in range(4):
		var p0 := base.lerp(top, float(seg) / 4.0)
		var p1 := base.lerp(top, float(seg + 1) / 4.0)
		draw_line(p0, p1, stalk_color, maxf(1.4, 2.5 * unit * motif.scale), true)
		var joint := p0.lerp(p1, 0.12)
		draw_line(joint - Vector2(2.6, 0.0) * unit, joint + Vector2(2.6, 0.0) * unit, Color(INK_DARK, 0.52), maxf(1.0, 1.35 * unit), true)
	var leaves := clampi(int(round(motif.value)), 5, 22)
	for i in range(leaves):
		var t := 0.24 + 0.74 * (float(i) + 0.5) / float(leaves)
		var attach := base.lerp(top, t)
		var side := 1.0 if i % 2 == 0 else -1.0
		var tilt := 0.18 + 0.52 * (0.5 + 0.5 * sin(float(i) * 2.37 + float(motif.variant)))
		var direction := Vector2(side * cos(tilt), sin(tilt) + 0.08 * sin(float(i) * 1.31))
		var leaf_len := inner.size.y * (0.070 + 0.012 * sin(float(i) * 1.8)) * motif.scale
		var leaf_color := Color(INK_JADE if i % 3 != 0 else INK_SOFT, 0.62 + 0.16 * sin(float(i) * 1.7))
		_petal(attach, attach + direction.normalized() * leaf_len, maxf(1.1, 2.0 * unit * motif.scale), leaf_color)


func _draw_rock(inner: Rect2, motif: InkMotif) -> void:
	var unit := _unit(inner)
	var base := _at(inner, motif.pos)
	var strength := clampf(motif.value / 12.0, 0.6, 1.5)
	var width := inner.size.x * (0.18 + 0.04 * float(motif.variant % 3)) * motif.scale
	var height := inner.size.y * (0.16 + 0.025 * float(motif.variant % 3)) * motif.scale
	var peak_shift := (float((motif.variant * 37) % 9) - 4.0) * 0.022 * width
	var far := PackedVector2Array([
		base + Vector2(-width * 0.60, 0.0),
		base + Vector2(-width * 0.31, -height * 0.53),
		base + Vector2(-width * 0.15, -height * 0.42),
		base + Vector2(peak_shift, -height),
		base + Vector2(peak_shift + width * 0.20, -height * 0.58),
		base + Vector2(width * 0.46, -height * 0.30),
		base + Vector2(width * 0.64, 0.0),
	])
	draw_colored_polygon(far, Color(INK_SOFT, 0.22 + 0.08 * strength))
	var near := PackedVector2Array([
		base + Vector2(-width * 0.48, 0.0),
		base + Vector2(-width * 0.12, -height * 0.42),
		base + Vector2(width * 0.02, -height * 0.34),
		base + Vector2(width * 0.27, -height * 0.66),
		base + Vector2(width * 0.50, 0.0),
	])
	draw_colored_polygon(near, Color(INK_DARK, 0.28 + 0.08 * strength))
	draw_line(base + Vector2(peak_shift, -height), base + Vector2(peak_shift + width * 0.12, -height * 0.32), Color(INK_DARK, 0.36), maxf(1.0, 1.35 * unit), true)
	draw_line(base + Vector2(-width * 0.31, -height * 0.50), base + Vector2(-width * 0.14, -height * 0.18), Color(INK_SOFT, 0.30), maxf(0.8, 1.0 * unit), true)


func _draw_wind(inner: Rect2, motif: InkMotif) -> void:
	var unit := _unit(inner)
	var center := _at(inner, motif.pos)
	var strength := clampf(motif.value / 10.0, 0.55, 1.4)
	var width := inner.size.x * 0.29 * motif.scale
	var amplitude := inner.size.y * 0.036 * motif.scale
	var phase := float(motif.variant)
	for strand in range(3):
		var points := PackedVector2Array()
		var steps := 34
		for i in range(steps + 1):
			var u := float(i) / float(steps)
			var x := center.x - width * 0.5 + width * u
			var envelope := sin(u * PI)
			var y := center.y + float(strand - 1) * inner.size.y * 0.055 * motif.scale + sin(u * TAU * 1.15 + phase * 1.37 + float(strand) * 1.8) * amplitude * (0.45 + 0.55 * envelope)
			points.append(Vector2(x, y))
		var alpha := (0.32 + 0.10 * strand) * clampf(0.72 + 0.25 * strength, 0.6, 1.15)
		draw_polyline(points, Color(INK_JADE if strand != 1 else INK_SOFT, alpha), maxf(1.2, (1.8 + 0.35 * strength) * unit * motif.scale), true)
		var tip := points[points.size() - 1]
		var before := points[points.size() - 3]
		_petal(tip - (tip - before).normalized() * 13.0 * unit, tip + (tip - before).normalized() * 5.0 * unit, maxf(1.3, 2.1 * unit), Color(INK_JADE, alpha * 0.9))


func _draw_moon(inner: Rect2, motif: InkMotif) -> void:
	var center := _at(inner, motif.pos)
	var radius := inner.size.y * 0.135 * motif.scale
	var ink := Color(INK_CINNABAR, 0.78)
	draw_circle(center, radius * 1.46, Color(INK_CINNABAR, 0.055), true, -1.0, true)
	draw_circle(center, radius * 1.23, Color(INK_CINNABAR, 0.075), true, -1.0, true)
	if motif.variant >= 2:
		draw_circle(center, radius, ink, true, -1.0, true)
		draw_circle(center + Vector2(-radius * 0.24, radius * 0.12), radius * 0.16, Color(INK_CINNABAR.darkened(0.18), 0.28), true, -1.0, true)
		draw_circle(center + Vector2(radius * 0.22, -radius * 0.25), radius * 0.10, Color(INK_CINNABAR.darkened(0.12), 0.24), true, -1.0, true)
	else:
		var cut_offset := radius * (0.43 if motif.variant <= 0 else 0.23)
		var cut_radius := radius * (0.92 if motif.variant <= 0 else 0.88)
		var pieces := Geometry2D.clip_polygons(_circle_points(center, radius, 40), _circle_points(center + Vector2(cut_offset, -radius * 0.045), cut_radius, 36))
		for piece in pieces:
			if piece.size() >= 3:
				draw_colored_polygon(piece, ink)
	draw_arc(center, radius + 4.0, -2.7, -0.45, 22, Color(INK_GOLD, 0.60), maxf(1.0, 1.35 * _unit(inner)), true)
	draw_arc(center, radius + 4.0, 0.35, 2.4, 18, Color(INK_GOLD, 0.36), maxf(0.8, 1.0 * _unit(inner)), true)


func _circle_points(center: Vector2, radius: float, steps: int) -> PackedVector2Array:
	var points := PackedVector2Array()
	for i in range(steps):
		points.append(center + Vector2.from_angle(TAU * float(i) / float(steps)) * radius)
	return points


func _draw_plum(inner: Rect2, motif: InkMotif) -> void:
	var unit := _unit(inner)
	var anchor := _at(inner, motif.pos)
	var start := Vector2(inner.end.x - 3.0 * unit, anchor.y + inner.size.y * 0.075 * motif.scale)
	var end := Vector2(anchor.x - inner.size.x * 0.245, anchor.y - inner.size.y * 0.115 * motif.scale)
	var c1 := start - Vector2(inner.size.x * 0.07, inner.size.y * 0.015) * motif.scale
	var c2 := end + Vector2(inner.size.x * 0.075, inner.size.y * 0.055) * motif.scale
	var path := _curve_points(start, c1, c2, end, 28)
	draw_polyline(path, Color(INK_SOFT, 0.88), maxf(1.6, 3.0 * unit * motif.scale), true)
	var twig_a0 := _curve_point(start, c1, c2, end, 0.43)
	var twig_a1 := twig_a0 + Vector2(-inner.size.x * 0.085, -inner.size.y * 0.13) * motif.scale
	var twig_a2 := twig_a0 + Vector2(-inner.size.x * 0.035, -inner.size.y * 0.17) * motif.scale
	var twig_a3 := twig_a0 + Vector2(-inner.size.x * 0.105, -inner.size.y * 0.175) * motif.scale
	draw_polyline(_curve_points(twig_a0, twig_a1, twig_a2, twig_a3, 14), Color(INK_SOFT, 0.78), maxf(1.2, 2.0 * unit * motif.scale), true)
	var twig_b0 := _curve_point(start, c1, c2, end, 0.67)
	var twig_b3 := twig_b0 + Vector2(inner.size.x * 0.065, -inner.size.y * 0.12) * motif.scale
	var twig_b1 := twig_b0 + Vector2(inner.size.x * 0.02, -inner.size.y * 0.035) * motif.scale
	var twig_b2 := twig_b3 + Vector2(-inner.size.x * 0.025, inner.size.y * 0.02) * motif.scale
	draw_polyline(_curve_points(twig_b0, twig_b1, twig_b2, twig_b3, 12), Color(INK_SOFT, 0.72), maxf(1.1, 1.7 * unit * motif.scale), true)
	var flowers := clampi(int(round(motif.value)), 2, 10)
	for i in range(flowers):
		var t := 0.13 + 0.79 * (float(i) + 0.5) / float(flowers)
		var origin := _curve_point(start, c1, c2, end, t)
		if i % 3 == 1:
			origin = _curve_point(twig_a0, twig_a1, twig_a2, twig_a3, 0.35 + 0.45 * fposmod(float(i) * 0.37, 1.0))
		elif i % 3 == 2:
			origin = _curve_point(twig_b0, twig_b1, twig_b2, twig_b3, 0.36 + 0.42 * fposmod(float(i) * 0.29, 1.0))
		var center := origin + Vector2(sin(float(i) * 2.17 + float(motif.variant)) * 4.5, cos(float(i) * 1.61) * 3.6) * unit * motif.scale
		var flower_r := inner.size.y * 0.025 * motif.scale * (0.86 + 0.20 * absf(sin(float(i) * 1.9)))
		for petal in range(5):
			var angle := TAU * float(petal) / 5.0 + float(i) * 0.71 + float(motif.variant) * 0.3
			var pc := center + Vector2.from_angle(angle) * flower_r * 0.58
			var color := CINNABAR_COMPOSED(0.78 + 0.12 * sin(float(i + petal) * 1.2))
			draw_circle(pc, flower_r * 0.52, color, true, -1.0, true)
		draw_circle(center, maxf(1.2, flower_r * 0.24), Color(INK_GOLD, 0.88), true, -1.0, true)


func CINNABAR_COMPOSED(alpha: float) -> Color:
	return Color(INK_CINNABAR.r, INK_CINNABAR.g, INK_CINNABAR.b, clampf(alpha, 0.0, 0.92))


func _draw_feather(inner: Rect2, motif: InkMotif) -> void:
	var unit := _unit(inner)
	var center := _at(inner, motif.pos)
	var direction := Vector2.from_angle(motif.rotation)
	var side := Vector2(-direction.y, direction.x)
	var length := inner.size.y * 0.105 * motif.scale
	var width := inner.size.y * 0.020 * motif.scale
	draw_colored_polygon(PackedVector2Array([
		center - direction * length * 0.62,
		center + side * width + direction * length * 0.12,
		center + direction * length * 0.58,
		center - side * width + direction * length * 0.12,
	]), Color(INK_JADE.lightened(0.08), 0.72))
	draw_line(center - direction * length * 0.80, center + direction * length * 0.55, Color(INK_GOLD, 0.68), maxf(0.8, 1.0 * unit), true)
	draw_line(center, center + side * width * 0.92 + direction * length * 0.28, Color(INK_JADE, 0.48), maxf(0.7, 0.8 * unit), true)
	draw_line(center, center - side * width * 0.92 + direction * length * 0.28, Color(INK_JADE, 0.48), maxf(0.7, 0.8 * unit), true)


func _draw_stain(inner: Rect2, motif: InkMotif) -> void:
	var center := _at(inner, motif.pos)
	var unit := _unit(inner)
	var radius := (7.0 + 6.0 * motif.scale + minf(10.0, motif.value * 0.055)) * unit
	for k in range(7):
		var angle := float(k) * 2.35 + float(motif.variant) * 1.4
		var reach := radius * (0.24 + 0.40 * absf(sin(float(k) * 1.73 + float(motif.variant))))
		var r := radius * (0.50 + 0.28 * absf(cos(float(k) * 1.41)))
		draw_circle(center + Vector2.from_angle(angle) * reach, r, Color(INK_DARK, 0.105 + 0.028 * float(k % 3)), true, -1.0, true)
	for k in range(4):
		var drop := center + Vector2.from_angle(float(k) * 1.9 + float(motif.variant)) * radius * (1.35 + 0.28 * float(k))
		draw_circle(drop, maxf(0.9, radius * 0.10), Color(INK_DARK, 0.22), true, -1.0, true)


func _draw_seal(inner: Rect2, motif: InkMotif) -> void:
	var center := _at(inner, motif.pos)
	var label := motif.label if not motif.label.is_empty() else "墨"
	var unit := _unit(inner)
	var side := inner.size.y * 0.205 * motif.scale
	var width := side if label.length() == 1 else side * 1.22
	draw_set_transform(center, motif.rotation, Vector2.ONE)
	draw_rect(Rect2(-width * 0.5, -side * 0.5, width, side), Color(INK_CINNABAR, 0.86), true)
	draw_rect(Rect2(-width * 0.5 + 2.3 * unit, -side * 0.5 + 2.3 * unit, width - 4.6 * unit, side - 4.6 * unit), Color(PAPER_MIST, 0.84), false, maxf(1.0, 1.3 * unit))
	var font_size := int(side * (0.52 if label.length() == 1 else 0.34))
	var text_w := _title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size).x
	draw_string(_title, Vector2(-text_w * 0.5, font_size * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size, Color("fff1d6"))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
