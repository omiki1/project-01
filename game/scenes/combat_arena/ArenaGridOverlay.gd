class_name ArenaGridOverlay
extends Node2D

const PIXELS_PER_METER := 64.0
const ARENA_HALF_WIDTH := 768.0 # 24m total (-12m..+12m)
const FLOOR_Y := 560.0
const CEILING_Y := -340.0

var player_ref: Node2D = null
var enemy_container_ref: Node = null

var _time: float = 0.0
var _embers: Array[Dictionary] = []


func _ready() -> void:
	z_index = -10
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	for _i in range(28):
		_embers.append({
			"x": rng.randf_range(-ARENA_HALF_WIDTH, ARENA_HALF_WIDTH),
			"y": rng.randf_range(40.0, FLOOR_Y - 24.0),
			"spd_x": rng.randf_range(-18.0, -6.0),
			"spd_y": rng.randf_range(-14.0, -4.0),
			"size": rng.randf_range(1.4, 3.0),
			"phase": rng.randf_range(0.0, TAU),
			"warm": rng.randf() < 0.45,
		})
	CombatDirector.debug_flags_changed.connect(queue_redraw)


func _process(delta: float) -> void:
	_time += delta
	for e: Dictionary in _embers:
		e["x"] = float(e["x"]) + float(e["spd_x"]) * delta
		e["y"] = float(e["y"]) + float(e["spd_y"]) * delta
		if float(e["x"]) < -ARENA_HALF_WIDTH:
			e["x"] = ARENA_HALF_WIDTH
		if float(e["y"]) < 20.0:
			e["y"] = FLOOR_Y - 28.0
	queue_redraw()


func _draw() -> void:
	var font := ThemeDB.fallback_font

	# Tier 1: Deep Moonlit Ink-Dojo night sky gradient (low-contrast cool palette behind air juggles)
	var sky_bands := [
		[-460.0, 80.0, Color(0.07, 0.09, 0.14, 1.0)],
		[80.0, 260.0, Color(0.09, 0.12, 0.18, 1.0)],
		[260.0, 420.0, Color(0.11, 0.15, 0.22, 1.0)],
		[420.0, FLOOR_Y, Color(0.13, 0.17, 0.24, 1.0)],
	]
	for b in sky_bands:
		draw_rect(Rect2(-ARENA_HALF_WIDTH - 260.0, float(b[0]), (ARENA_HALF_WIDTH + 260.0) * 2.0, float(b[1]) - float(b[0])), b[2], true)

	# Full moon with soft layered atmospheric glow
	var moon_pos := Vector2(220.0, 200.0)
	draw_circle(moon_pos, 138.0, Color(0.20, 0.26, 0.36, 0.16))
	draw_circle(moon_pos, 102.0, Color(0.24, 0.31, 0.42, 0.26))
	draw_circle(moon_pos, 72.0, Color(0.72, 0.78, 0.86, 0.24))
	draw_circle(moon_pos, 64.0, Color(0.82, 0.86, 0.92, 0.20))

	# Distant misty mountain ridge silhouette
	var ridge := PackedVector2Array([
		Vector2(-1020.0, FLOOR_Y),
		Vector2(-720.0, 360.0),
		Vector2(-480.0, 425.0),
		Vector2(-240.0, 310.0),
		Vector2(40.0, 400.0),
		Vector2(340.0, 330.0),
		Vector2(620.0, 395.0),
		Vector2(1020.0, FLOOR_Y),
	])
	draw_colored_polygon(ridge, Color(0.10, 0.13, 0.19, 0.88))

	# Distant dojo hall silhouette & wooden rafters
	for i in range(-6, 7):
		var px := float(i) * 240.0
		draw_rect(Rect2(px - 15.0, 195.0, 30.0, FLOOR_Y - 195.0), Color(0.13, 0.16, 0.22, 0.62), true)
		draw_line(Vector2(px - 15.0, 195.0), Vector2(px - 15.0, FLOOR_Y), Color(0.22, 0.27, 0.35, 0.22), 1.0)
	# Swept dojo roof beam
	draw_rect(Rect2(-ARENA_HALF_WIDTH - 40.0, 182.0, (ARENA_HALF_WIDTH + 40.0) * 2.0, 16.0), Color(0.15, 0.18, 0.25, 0.82), true)
	draw_line(Vector2(-ARENA_HALF_WIDTH, 198.0), Vector2(ARENA_HALF_WIDTH, 198.0), Color(0.26, 0.32, 0.42, 0.32), 2.0)

	# Low drifting ink mist ribbon above floor
	var mist_shift := sin(_time * 0.45) * 32.0
	draw_rect(Rect2(-ARENA_HALF_WIDTH + mist_shift, FLOOR_Y - 46.0, ARENA_HALF_WIDTH * 2.0, 46.0), Color(0.18, 0.23, 0.31, 0.18), true)

	# Ambient floating lantern embers / dust motes
	for e: Dictionary in _embers:
		var pulse := 0.55 + 0.45 * sin(_time * 2.4 + float(e["phase"]))
		var col := Color(1.0, 0.68, 0.32, 0.38 * pulse) if bool(e["warm"]) else Color(0.55, 0.78, 0.96, 0.28 * pulse)
		draw_circle(Vector2(float(e["x"]), float(e["y"])), float(e["size"]), col)

	# Optional F1 engineering height lines (1m..5m above floor)
	if CombatDirector.show_hitboxes:
		for m in range(1, 6):
			var y := FLOOR_Y - float(m) * PIXELS_PER_METER
			var line_col := Color(0.32, 0.52, 0.68, 0.42) if m == 2 else Color(0.24, 0.32, 0.42, 0.28)
			draw_line(Vector2(-ARENA_HALF_WIDTH, y), Vector2(ARENA_HALF_WIDTH, y), line_col, 1.0)
			if font != null:
				draw_string(font, Vector2(-ARENA_HALF_WIDTH + 10.0, y - 4.0), "%dm" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.65, 0.78, 0.90, 0.85))
				draw_string(font, Vector2(ARENA_HALF_WIDTH - 34.0, y - 4.0), "%dm" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 12, Color(0.65, 0.78, 0.90, 0.85))

	# Tier 2: Crisp stone & dojo plank arena deck (bottom ~22%)
	draw_rect(Rect2(-ARENA_HALF_WIDTH - 260.0, FLOOR_Y, (ARENA_HALF_WIDTH + 260.0) * 2.0, 260.0), Color(0.16, 0.19, 0.24, 1.0), true)
	draw_rect(Rect2(-ARENA_HALF_WIDTH, FLOOR_Y, ARENA_HALF_WIDTH * 2.0, 22.0), Color(0.24, 0.28, 0.34, 1.0), true)
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y), Vector2(ARENA_HALF_WIDTH, FLOOR_Y), Color(0.66, 0.74, 0.84, 0.95), 3.0)
	draw_line(Vector2(-ARENA_HALF_WIDTH, FLOOR_Y + 22.0), Vector2(ARENA_HALF_WIDTH, FLOOR_Y + 22.0), Color(0.11, 0.13, 0.17, 0.9), 2.0)

	# Subtle deck plank joints + 1m = 64px ruler ticks
	for meter in range(-12, 13):
		var x := float(meter) * PIXELS_PER_METER
		draw_line(Vector2(x, FLOOR_Y + 2.0), Vector2(x, FLOOR_Y + 21.0), Color(0.14, 0.16, 0.21, 0.55), 1.5)
		if CombatDirector.show_hitboxes or meter % 2 == 0:
			var tick_h := 16.0 if meter == 0 else 10.0
			var col := Color(0.55, 0.66, 0.78, 0.75) if meter == 0 else Color(0.40, 0.46, 0.56, 0.45)
			draw_line(Vector2(x, FLOOR_Y + 22.0), Vector2(x, FLOOR_Y + 22.0 + tick_h), col, 2.0 if meter == 0 else 1.0)
			if font != null and (CombatDirector.show_hitboxes or meter % 4 == 0):
				draw_string(font, Vector2(x - 12.0, FLOOR_Y + 46.0), "%dm" % meter, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.55, 0.62, 0.72, 0.65))

	# Weathered arena gate pillars + warm swaying paper lanterns at bounds
	for side: int in [-1, 1]:
		var wall_x := -ARENA_HALF_WIDTH - 48.0 if side < 0 else ARENA_HALF_WIDTH
		draw_rect(Rect2(wall_x, CEILING_Y, 48.0, FLOOR_Y - CEILING_Y + 260.0), Color(0.22, 0.25, 0.31, 1.0), true)
		var inner_edge := -ARENA_HALF_WIDTH if side < 0 else ARENA_HALF_WIDTH
		draw_line(Vector2(inner_edge, CEILING_Y), Vector2(inner_edge, FLOOR_Y), Color(0.54, 0.60, 0.68, 0.9), 2.0)

		# Lantern hanging slightly inward from each pillar
		var sway := sin(_time * 1.9 + float(side)) * 4.0
		var lx := inner_edge - float(side) * 34.0 + sway
		var ly := 310.0
		draw_line(Vector2(inner_edge, 286.0), Vector2(lx, 286.0), Color(0.32, 0.36, 0.44), 3.0)
		draw_line(Vector2(lx, 286.0), Vector2(lx, ly - 14.0), Color(0.45, 0.42, 0.38), 1.5)
		draw_circle(Vector2(lx, ly), 44.0, Color(1.0, 0.48, 0.22, 0.12))
		draw_circle(Vector2(lx, ly), 22.0, Color(1.0, 0.56, 0.24, 0.24))
		draw_rect(Rect2(lx - 9.0, ly - 13.0, 18.0, 26.0), Color(0.95, 0.34, 0.22, 0.92), true)
		draw_rect(Rect2(lx - 5.0, ly - 9.0, 10.0, 18.0), Color(1.0, 0.78, 0.40, 0.85), true)

	# Dynamic ground contact shadows under player & every enemy (essential for 2D air-juggle alignment!)
	if player_ref != null and is_instance_valid(player_ref):
		_draw_ground_shadow(player_ref.global_position, 28.0)
	if enemy_container_ref != null and is_instance_valid(enemy_container_ref):
		for child: Node in enemy_container_ref.get_children():
			if child is Node2D:
				_draw_ground_shadow((child as Node2D).global_position, 32.0)


func _draw_ground_shadow(actor_pos: Vector2, base_radius: float) -> void:
	var height := maxf(0.0, FLOOR_Y - actor_pos.y)
	var factor := clampf(1.0 - height / 360.0, 0.25, 1.0)
	var rx := base_radius * factor
	var ry := 6.5 * factor
	var pts := PackedVector2Array()
	var segs := 16
	for i in range(segs):
		var a := float(i) / float(segs) * TAU
		pts.append(Vector2(actor_pos.x + cos(a) * rx, FLOOR_Y + 2.0 + sin(a) * ry))
	draw_colored_polygon(pts, Color(0.02, 0.03, 0.05, 0.58 * factor))
