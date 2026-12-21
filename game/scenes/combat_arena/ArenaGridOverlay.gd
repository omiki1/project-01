class_name ArenaGridOverlay
extends Node2D

## 4-Layer Parallax Moonlit Ink-Dojo Small Combat Stage.
## Strictly maintains low-contrast cool background values (L 10-24%) behind the aerial combat zone
## so foreground silhouettes, additive slashes, red telegraphs, and poise markers pop cleanly.

const PIXELS_PER_METER := 64.0
const ARENA_HALF_WIDTH := 768.0 # 24m total (-12m..+12m)
const FLOOR_Y := 560.0
const CEILING_Y := -340.0

var player_ref: Node2D = null
var enemy_container_ref: Node = null
var camera_ref: Camera2D = null

var _time: float = 0.0
var _stars: Array[Dictionary] = []
var _petals: Array[Dictionary] = []
var _bamboo: Array[Dictionary] = []


func _ready() -> void:
	z_index = -10
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221

	# Subtle distant stars in upper sky
	for _i in range(44):
		_stars.append({
			"x": rng.randf_range(-1050.0, 1050.0),
			"y": rng.randf_range(-240.0, 260.0),
			"size": rng.randf_range(0.9, 2.0),
			"phase": rng.randf_range(0.0, TAU),
		})

	# Drifting crimson maple petals & glowing lantern embers
	for _i in range(34):
		var is_petal := rng.randf() < 0.52
		_petals.append({
			"x": rng.randf_range(-ARENA_HALF_WIDTH - 120.0, ARENA_HALF_WIDTH + 120.0),
			"y": rng.randf_range(-40.0, FLOOR_Y - 18.0),
			"vx": rng.randf_range(-46.0, -16.0) if is_petal else rng.randf_range(-16.0, -4.0),
			"vy": rng.randf_range(12.0, 32.0) if is_petal else rng.randf_range(-18.0, -6.0),
			"size": rng.randf_range(3.2, 5.4) if is_petal else rng.randf_range(1.4, 2.8),
			"phase": rng.randf_range(0.0, TAU),
			"is_petal": is_petal,
		})

	# Swaying mid-distant bamboo stalks
	for i in range(-12, 13):
		if abs(i) % 3 == 1:
			continue
		_bamboo.append({
			"x": float(i) * 84.0 + rng.randf_range(-18.0, 18.0),
			"h": rng.randf_range(260.0, 410.0),
			"w": rng.randf_range(5.0, 9.0),
			"phase": rng.randf_range(0.0, TAU),
		})

	CombatDirector.debug_flags_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	_time += delta
	for p: Dictionary in _petals:
		p["x"] = float(p["x"]) + float(p["vx"]) * delta
		p["y"] = float(p["y"]) + float(p["vy"]) * delta
		if float(p["x"]) < -ARENA_HALF_WIDTH - 140.0:
			p["x"] = ARENA_HALF_WIDTH + 120.0
		if bool(p["is_petal"]) and float(p["y"]) > FLOOR_Y - 8.0:
			p["y"] = -30.0
		elif not bool(p["is_petal"]) and float(p["y"]) < -20.0:
			p["y"] = FLOOR_Y - 24.0
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font
	var cam_x := camera_ref.global_position.x if (camera_ref != null and is_instance_valid(camera_ref)) else 0.0

	# === LAYER 0: Smooth 24-strip night sky gradient (zero visible banding) ===
	var sky_top := -480.0
	var sky_h := FLOOR_Y - sky_top
	var strips := 24
	var col_top := Color(0.045, 0.060, 0.105, 1.0)
	var col_mid := Color(0.085, 0.112, 0.175, 1.0)
	var col_bot := Color(0.135, 0.168, 0.235, 1.0)
	for i in range(strips):
		var t0 := float(i) / float(strips)
		var y0 := sky_top + sky_h * t0
		var sh := sky_h / float(strips) + 1.5
		var c := col_top.lerp(col_mid, t0 * 2.0) if t0 < 0.5 else col_mid.lerp(col_bot, (t0 - 0.5) * 2.0)
		draw_rect(Rect2(-ARENA_HALF_WIDTH - 320.0, y0, (ARENA_HALF_WIDTH + 320.0) * 2.0, sh), c, true)

	# Distant twinkling stars (0.06x parallax)
	var p0 := cam_x * 0.94
	for st: Dictionary in _stars:
		var tw := 0.35 + 0.65 * (0.5 + 0.5 * sin(_time * 1.8 + float(st["phase"])))
		draw_circle(Vector2(float(st["x"]) + p0 * 0.08, float(st["y"])), float(st["size"]), Color(0.76, 0.84, 0.96, 0.36 * tw))

	# Full moon with smooth 16-layer atmospheric halo (zero visible concentric banding) + drifting clouds
	var moon_pos := Vector2(210.0 + cam_x * 0.84, 175.0)
	for r_i in range(16, 0, -1):
		var frac := float(r_i) / 16.0
		var rad := 62.0 + frac * 140.0
		var a := 0.013 * pow(1.0 - frac * 0.88, 1.35)
		draw_circle(moon_pos, rad, Color(0.42, 0.54, 0.72, a))
	draw_circle(moon_pos, 60.0, Color(0.84, 0.88, 0.94, 0.34))
	draw_circle(moon_pos + Vector2(-8.0, -6.0), 46.0, Color(0.92, 0.94, 0.98, 0.18))

	# Drifting moonlit cloud ribbons
	for ci in range(3):
		var cx := fmod(_time * (8.0 + float(ci) * 3.0) + float(ci) * 420.0, 1900.0) - 950.0 + cam_x * 0.72
		var cy := 130.0 + float(ci) * 58.0
		draw_rect(Rect2(cx - 120.0, cy, 240.0, 14.0), Color(0.22, 0.28, 0.38, 0.14), true)
		draw_rect(Rect2(cx - 80.0, cy - 8.0, 150.0, 10.0), Color(0.26, 0.32, 0.44, 0.11), true)

	# === LAYER 1 (0.18x Parallax): Layered misty mountains + 3-tier Pagoda silhouette ===
	var px1 := cam_x * 0.82
	var far_ridge := PackedVector2Array([
		Vector2(-1200.0 + px1, FLOOR_Y),
		Vector2(-860.0 + px1, 315.0),
		Vector2(-560.0 + px1, 395.0),
		Vector2(-240.0 + px1, 275.0),
		Vector2(120.0 + px1, 375.0),
		Vector2(420.0 + px1, 290.0),
		Vector2(760.0 + px1, 365.0),
		Vector2(1200.0 + px1, FLOOR_Y),
	])
	draw_colored_polygon(far_ridge, Color(0.085, 0.110, 0.165, 0.92))

	# Distant 3-tier Japanese pagoda silhouette perched on left-mid ridge
	_draw_pagoda_silhouette(Vector2(-240.0 + px1, 286.0), Color(0.075, 0.098, 0.148, 0.95))

	# === LAYER 2 (0.42x Parallax): Swaying bamboo grove + curved dojo eaves ===
	var px2 := cam_x * 0.58
	for bm: Dictionary in _bamboo:
		var bx := float(bm["x"]) + px2
		var bh := float(bm["h"])
		var bw := float(bm["w"])
		var sway := sin(_time * 1.35 + float(bm["phase"])) * 10.0
		var base := Vector2(bx, FLOOR_Y)
		var mid := Vector2(bx + sway * 0.45, FLOOR_Y - bh * 0.52)
		var top := Vector2(bx + sway, FLOOR_Y - bh)
		var b_col := Color(0.095, 0.125, 0.175, 0.72)
		draw_line(base, mid, b_col, bw, true)
		draw_line(mid, top, b_col, bw * 0.65, true)
		# Bamboo node rings & subtle leaves
		draw_line(mid + Vector2(-bw, 0.0), mid + Vector2(bw, 0.0), Color(0.16, 0.21, 0.28, 0.45), 1.5)
		draw_line(top, top + Vector2(22.0 + sway * 0.3, 14.0), b_col, 2.2, true)
		draw_line(top, top + Vector2(-18.0 + sway * 0.3, 18.0), b_col, 2.0, true)

	# Mid-distant dojo roof beam with upturned eaves
	var eave_y := 204.0
	draw_rect(Rect2(-ARENA_HALF_WIDTH - 60.0 + px2 * 0.2, eave_y, (ARENA_HALF_WIDTH + 60.0) * 2.0, 14.0), Color(0.11, 0.14, 0.20, 0.78), true)
	draw_line(Vector2(-ARENA_HALF_WIDTH, eave_y + 14.0), Vector2(ARENA_HALF_WIDTH, eave_y + 14.0), Color(0.24, 0.31, 0.42, 0.28), 2.0)

	# === LAYER 3 (0.72x Parallax): Courtyard railings, stone lanterns & fluttering dojo banners ===
	var px3 := cam_x * 0.28
	for i in range(-4, 5):
		var col_x := float(i) * 260.0 + px3
		# Timber pillar
		draw_rect(Rect2(col_x - 13.0, eave_y + 14.0, 26.0, FLOOR_Y - eave_y - 14.0), Color(0.12, 0.145, 0.20, 0.72), true)
		draw_line(Vector2(col_x - 13.0, eave_y + 14.0), Vector2(col_x - 13.0, FLOOR_Y), Color(0.25, 0.31, 0.40, 0.24), 1.2)
		# Fluttering crimson-indigo dojo cloth banner on odd pillars
		if i % 2 != 0:
			_draw_fluttering_banner(Vector2(col_x + 26.0, eave_y + 22.0), float(i))
		# Weathered stone lantern (石灯笼) on even courtyard intervals
		if i % 2 == 0 and i != 0:
			_draw_stone_lantern(Vector2(col_x + 92.0, FLOOR_Y), float(i))

	# Low courtyard wooden balustrade behind fighting lane
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y - 54.0), Vector2(ARENA_HALF_WIDTH, FLOOR_Y - 54.0), Color(0.16, 0.19, 0.25, 0.72), 4.0)
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y - 28.0), Vector2(ARENA_HALF_WIDTH, FLOOR_Y - 28.0), Color(0.14, 0.17, 0.22, 0.65), 2.5)
	for post_i in range(-10, 11):
		var rx := float(post_i) * 76.0
		draw_line(Vector2(rx, FLOOR_Y - 58.0), Vector2(rx, FLOOR_Y), Color(0.15, 0.18, 0.24, 0.65), 3.0)

	# Drifting dual-band floor-level moonlit ink mist
	var mist_shift := sin(_time * 0.42) * 36.0
	draw_rect(Rect2(-ARENA_HALF_WIDTH + mist_shift, FLOOR_Y - 40.0, ARENA_HALF_WIDTH * 2.0, 40.0), Color(0.20, 0.26, 0.35, 0.14), true)
	var mist_shift2 := cos(_time * 0.28) * 52.0
	draw_rect(Rect2(-ARENA_HALF_WIDTH + mist_shift2, FLOOR_Y - 22.0, ARENA_HALF_WIDTH * 2.0, 22.0), Color(0.32, 0.40, 0.54, 0.10), true)

	# Elevated One-Way Wooden Dojo Balconies (x = ±340, y = 442, width = 210px — mathematically reachable by 1 single jump!)
	for plat_x: float in [-340.0, 340.0]:
		_draw_elevated_dojo_platform(plat_x, FLOOR_Y - 118.0, 210.0)

	# === F1 Engineering Ruler Height Lines (1m..5m) ===
	if CombatDirector.show_hitboxes:
		for m in range(1, 6):
			var y := FLOOR_Y - float(m) * PIXELS_PER_METER
			var line_col := Color(0.32, 0.56, 0.74, 0.44) if m == 2 else Color(0.24, 0.34, 0.46, 0.28)
			draw_line(Vector2(-ARENA_HALF_WIDTH, y), Vector2(ARENA_HALF_WIDTH, y), line_col, 1.0)
			if font != null:
				draw_string(font, Vector2(-ARENA_HALF_WIDTH + 10.0, y - 4.0), "%dm" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.68, 0.80, 0.92, 0.88))
				draw_string(font, Vector2(ARENA_HALF_WIDTH - 34.0, y - 4.0), "%dm" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.68, 0.80, 0.92, 0.88))

	# === LAYER 4 (1.0x World Plane): Beveled Wooden Dojo Deck + Stone Foundation ===
	draw_rect(Rect2(-ARENA_HALF_WIDTH - 280.0, FLOOR_Y, (ARENA_HALF_WIDTH + 280.0) * 2.0, 260.0), Color(0.12, 0.145, 0.19, 1.0), true)
	# Wooden deck surface & beveled front edge
	draw_rect(Rect2(-ARENA_HALF_WIDTH, FLOOR_Y, ARENA_HALF_WIDTH * 2.0, 24.0), Color(0.21, 0.245, 0.30, 1.0), true)
	draw_rect(Rect2(-ARENA_HALF_WIDTH, FLOOR_Y + 24.0, ARENA_HALF_WIDTH * 2.0, 10.0), Color(0.15, 0.18, 0.23, 1.0), true)
	# Crisp moonlit specular rim line on footing plane (Y = FLOOR_Y)
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y), Vector2(ARENA_HALF_WIDTH, FLOOR_Y), Color(0.68, 0.76, 0.88, 0.95), 3.0)
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y + 24.0), Vector2(ARENA_HALF_WIDTH, FLOOR_Y + 24.0), Color(0.08, 0.10, 0.14, 0.92), 2.0)

	# Plank seams, stone masonry joints & subtle ruler ticks
	for meter in range(-12, 13):
		var x := float(meter) * PIXELS_PER_METER
		draw_line(Vector2(x, FLOOR_Y + 2.0), Vector2(x, FLOOR_Y + 23.0), Color(0.12, 0.14, 0.19, 0.60), 1.5)
		# Lower stone block seams (staggered brick masonry)
		var bx := x + 32.0
		draw_line(Vector2(bx, FLOOR_Y + 34.0), Vector2(bx, FLOOR_Y + 86.0), Color(0.08, 0.10, 0.14, 0.50), 1.5)
		if CombatDirector.show_hitboxes or meter % 2 == 0:
			var tick_h := 16.0 if meter == 0 else 9.0
			var col := Color(0.58, 0.70, 0.84, 0.78) if meter == 0 else Color(0.40, 0.48, 0.58, 0.45)
			draw_line(Vector2(x, FLOOR_Y + 25.0), Vector2(x, FLOOR_Y + 25.0 + tick_h), col, 2.0 if meter == 0 else 1.0)
			if font != null and (CombatDirector.show_hitboxes or meter % 4 == 0):
				draw_string(font, Vector2(x - 12.0, FLOOR_Y + 50.0), "%dm" % meter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.54, 0.62, 0.72, 0.65))
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y + 86.0), Vector2(ARENA_HALF_WIDTH, FLOOR_Y + 86.0), Color(0.08, 0.10, 0.14, 0.45), 1.5)

	# Ornate Crimson-Black Torii Boundary Gates & Swaying Paper Lanterns at ±768px
	for side: int in [-1, 1]:
		var wall_x := -ARENA_HALF_WIDTH - 52.0 if side < 0 else ARENA_HALF_WIDTH
		draw_rect(Rect2(wall_x, CEILING_Y, 52.0, FLOOR_Y - CEILING_Y + 260.0), Color(0.18, 0.16, 0.21, 1.0), true)
		var inner_edge := -ARENA_HALF_WIDTH if side < 0 else ARENA_HALF_WIDTH
		# Crimson lacquer accent pillar strip
		draw_rect(Rect2(inner_edge - (10.0 if side < 0 else 0.0), CEILING_Y + 120.0, 10.0, FLOOR_Y - CEILING_Y - 120.0), Color(0.46, 0.14, 0.16, 0.85), true)
		draw_line(Vector2(inner_edge, CEILING_Y), Vector2(inner_edge, FLOOR_Y), Color(0.62, 0.68, 0.76, 0.92), 2.0)

		# Lantern arm + warm glowing lantern + subtle floor reflection pool
		var sway := sin(_time * 1.9 + float(side)) * 4.5
		var lx := inner_edge - float(side) * 38.0 + sway
		var ly := 316.0
		draw_line(Vector2(inner_edge, 288.0), Vector2(lx, 288.0), Color(0.28, 0.26, 0.32), 3.5)
		draw_line(Vector2(lx, 288.0), Vector2(lx, ly - 14.0), Color(0.46, 0.42, 0.38), 1.5)
		var flicker := 0.88 + 0.12 * sin(_time * 7.5 + float(side) * 2.0)
		draw_circle(Vector2(lx, ly), 56.0, Color(1.0, 0.46, 0.20, 0.10 * flicker))
		draw_circle(Vector2(lx, ly), 26.0, Color(1.0, 0.56, 0.22, 0.24 * flicker))
		draw_rect(Rect2(lx - 10.0, ly - 14.0, 20.0, 28.0), Color(0.92, 0.30, 0.20, 0.94), true)
		draw_rect(Rect2(lx - 5.0, ly - 9.0, 10.0, 18.0), Color(1.0, 0.82, 0.42, 0.88 * flicker), true)
		# Warm reflection glint on wooden floor below lantern
		draw_rect(Rect2(lx - 26.0, FLOOR_Y + 3.0, 52.0, 16.0), Color(1.0, 0.56, 0.24, 0.08 * flicker), true)

	# Drifting crimson maple petals & glowing ember motes across combat stage
	for p: Dictionary in _petals:
		var px := float(p["x"])
		var py := float(p["y"])
		var sz := float(p["size"])
		var ph := float(p["phase"])
		if bool(p["is_petal"]):
			var ang := _time * 2.2 + ph
			var d := Vector2(cos(ang), sin(ang)) * sz
			var perp := Vector2(-d.y, d.x) * 0.48
			draw_colored_polygon(PackedVector2Array([Vector2(px, py) + d, Vector2(px, py) + perp, Vector2(px, py) - d, Vector2(px, py) - perp]), Color(0.86, 0.24, 0.28, 0.62))
		else:
			var pulse := 0.55 + 0.45 * sin(_time * 2.6 + ph)
			draw_circle(Vector2(px, py), sz, Color(1.0, 0.72, 0.34, 0.38 * pulse))

	# Dynamic ground contact shadows & subtle moonlit floor sheen beneath actors
	if player_ref != null and is_instance_valid(player_ref):
		_draw_ground_shadow(player_ref.global_position, 30.0)
	if enemy_container_ref != null and is_instance_valid(enemy_container_ref):
		for child: Node in enemy_container_ref.get_children():
			if child is Node2D:
				_draw_ground_shadow((child as Node2D).global_position, 34.0)


func _draw_pagoda_silhouette(base: Vector2, col: Color) -> void:
	# 3-tier traditional pagoda spire silhouette on distant mountain
	for tier in range(3):
		var ty := base.y - float(tier) * 26.0
		var half_w := 36.0 - float(tier) * 8.0
		draw_rect(Rect2(base.x - half_w * 0.55, ty - 18.0, half_w * 1.1, 18.0), col, true)
		var roof := PackedVector2Array([
			Vector2(base.x - half_w - 8.0, ty - 14.0),
			Vector2(base.x - half_w * 0.6, ty - 24.0),
			Vector2(base.x + half_w * 0.6, ty - 24.0),
			Vector2(base.x + half_w + 8.0, ty - 14.0),
		])
		draw_colored_polygon(roof, col)
	draw_line(Vector2(base.x, base.y - 78.0), Vector2(base.x, base.y - 104.0), col, 2.5)


func _draw_stone_lantern(base: Vector2, seed_f: float) -> void:
	var st_col := Color(0.15, 0.18, 0.24, 0.85)
	draw_rect(Rect2(base.x - 14.0, base.y - 10.0, 28.0, 10.0), st_col, true)
	draw_rect(Rect2(base.x - 6.0, base.y - 52.0, 12.0, 42.0), st_col, true)
	draw_rect(Rect2(base.x - 13.0, base.y - 72.0, 26.0, 20.0), st_col, true)
	var roof := PackedVector2Array([
		Vector2(base.x - 20.0, base.y - 70.0),
		Vector2(base.x, base.y - 84.0),
		Vector2(base.x + 20.0, base.y - 70.0),
	])
	draw_colored_polygon(roof, st_col)
	var flicker := 0.82 + 0.18 * sin(_time * 6.0 + seed_f * 1.7)
	draw_circle(Vector2(base.x, base.y - 62.0), 22.0, Color(1.0, 0.64, 0.24, 0.14 * flicker))
	draw_rect(Rect2(base.x - 5.0, base.y - 67.0, 10.0, 10.0), Color(1.0, 0.78, 0.36, 0.82 * flicker), true)


func _draw_fluttering_banner(top_anchor: Vector2, seed_f: float) -> void:
	var w := 24.0
	var h := 92.0
	var sway1 := sin(_time * 2.4 + seed_f) * 6.0
	var sway2 := sin(_time * 2.4 + seed_f - 1.1) * 11.0
	var poly := PackedVector2Array([
		top_anchor + Vector2(-w * 0.5, 0.0),
		top_anchor + Vector2(w * 0.5, 0.0),
		top_anchor + Vector2(w * 0.5 + sway1, h * 0.55),
		top_anchor + Vector2(w * 0.35 + sway2, h),
		top_anchor + Vector2(-w * 0.35 + sway2, h - 8.0),
		top_anchor + Vector2(-w * 0.5 + sway1, h * 0.55),
	])
	draw_colored_polygon(poly, Color(0.28, 0.12, 0.16, 0.62))
	draw_line(top_anchor + Vector2(-w * 0.65, 0.0), top_anchor + Vector2(w * 0.65, 0.0), Color(0.45, 0.38, 0.30, 0.8), 2.5)
	draw_line(top_anchor + Vector2(sway1 * 0.4, 18.0), top_anchor + Vector2(sway2 * 0.7, h - 22.0), Color(0.85, 0.68, 0.34, 0.35), 2.0)


func _draw_elevated_dojo_platform(cx: float, top_y: float, width: float) -> void:
	var half_w := width * 0.5
	# Dark timber diagonal support brackets connecting to courtyard beams
	var bracket_col := Color(0.14, 0.16, 0.22, 0.92)
	draw_line(Vector2(cx - half_w + 18.0, top_y + 14.0), Vector2(cx - half_w + 46.0, top_y + 42.0), bracket_col, 4.5, true)
	draw_line(Vector2(cx + half_w - 18.0, top_y + 14.0), Vector2(cx + half_w - 46.0, top_y + 42.0), bracket_col, 4.5, true)
	draw_rect(Rect2(cx - half_w + 42.0, top_y + 14.0, 8.0, FLOOR_Y - top_y - 14.0), Color(0.11, 0.13, 0.18, 0.55), true)
	draw_rect(Rect2(cx + half_w - 50.0, top_y + 14.0, 8.0, FLOOR_Y - top_y - 14.0), Color(0.11, 0.13, 0.18, 0.55), true)

	# Beveled wooden deck slab + crimson lacquer underside accent
	draw_rect(Rect2(cx - half_w, top_y, width, 13.0), Color(0.22, 0.25, 0.32, 0.98), true)
	draw_rect(Rect2(cx - half_w + 4.0, top_y + 13.0, width - 8.0, 4.0), Color(0.50, 0.16, 0.18, 0.92), true)
	# Crisp moonlit specular footing line (signals standable one-way ledge!)
	draw_line(Vector2(cx - half_w, top_y), Vector2(cx + half_w, top_y), Color(0.66, 0.78, 0.92, 0.95), 2.5)
	for seam in range(-2, 3):
		var sx := cx + float(seam) * 42.0
		draw_line(Vector2(sx, top_y + 1.0), Vector2(sx, top_y + 12.0), Color(0.11, 0.13, 0.18, 0.65), 1.2)

	# Tiny warm under-hanging paper lantern on inner edge
	var lx := cx + (half_w - 14.0 if cx < 0.0 else -half_w + 14.0)
	var sway := sin(_time * 2.2 + cx * 0.01) * 2.5
	var ly := top_y + 28.0
	draw_line(Vector2(lx, top_y + 15.0), Vector2(lx + sway, ly - 7.0), Color(0.45, 0.40, 0.36), 1.2)
	var flicker := 0.85 + 0.15 * sin(_time * 7.2 + cx)
	draw_circle(Vector2(lx + sway, ly), 22.0, Color(1.0, 0.54, 0.20, 0.12 * flicker))
	draw_rect(Rect2(lx + sway - 5.0, ly - 7.0, 10.0, 14.0), Color(0.92, 0.34, 0.20, 0.92), true)
	draw_rect(Rect2(lx + sway - 2.5, ly - 4.0, 5.0, 8.0), Color(1.0, 0.88, 0.52, 0.92 * flicker), true)


func _draw_ground_shadow(actor_pos: Vector2, base_radius: float) -> void:
	var surface_y := FLOOR_Y
	var plat_y := FLOOR_Y - 118.0
	if actor_pos.y <= plat_y + 6.0 and (absf(actor_pos.x + 340.0) <= 108.0 or absf(actor_pos.x - 340.0) <= 108.0):
		surface_y = plat_y
	var height := maxf(0.0, surface_y - actor_pos.y)
	var factor := clampf(1.0 - height / 360.0, 0.25, 1.0)
	var rx := base_radius * factor
	var ry := 6.5 * factor
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var a := float(i) / float(segs) * TAU
		pts.append(Vector2(actor_pos.x + cos(a) * rx, surface_y + 2.0 + sin(a) * ry))
	draw_colored_polygon(pts, Color(0.02, 0.03, 0.05, 0.60 * factor))
