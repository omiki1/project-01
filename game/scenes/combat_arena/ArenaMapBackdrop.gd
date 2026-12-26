class_name ArenaMapBackdrop
extends Node2D

## World-space renderer for the selectable dynamic battlefields.
## The default moonlit arena stays owned by ArenaGridOverlay. Custom maps draw
## palette-matched deck / props plus animated weather in this layer, while the
## painted sky and its shader live on an ArenaGridOverlay CanvasLayer behind it.

const FLOOR_Y := 560.0
const PLATFORM_Y := 442.0
const PLATFORM_WIDTH := 210.0
const GLOW := preload("res://assets/arena/glow.tres")
const RAIN_SLANT := 0.32

const THEME_STYLE: Dictionary = {
	&"mistveil": {
		"base": Color("04151d"), "gap_mist": Color(0.65, 0.92, 0.90, 0.32), "gap_mist2": Color(0.42, 0.78, 0.80, 0.20),
		"edge": Color("a9e6dd"), "lamp": Color("8ce6d8"), "plank": Color("182b31"), "plank_edge": Color("6c988f"),
		"ambient": Color(0.34, 0.72, 0.72),
	},
	&"emberfall": {
		"base": Color("0b0407"), "gap_mist": Color(1.0, 0.55, 0.23, 0.28), "gap_mist2": Color(0.90, 0.24, 0.08, 0.23),
		"edge": Color("ffad66"), "lamp": Color("ff8d43"), "plank": Color("24100e"), "plank_edge": Color("733520"),
		"ambient": Color(0.90, 0.35, 0.12),
	},
	&"stormspire": {
		"base": Color("020812"), "gap_mist": Color(0.58, 0.80, 0.96, 0.26), "gap_mist2": Color(0.36, 0.58, 0.80, 0.18),
		"edge": Color("92cae9"), "lamp": Color("91cdf2"), "plank": Color("0b2035"), "plank_edge": Color("426b88"),
		"ambient": Color(0.34, 0.60, 0.86),
	},
}

var owner_grid: Node2D = null
var map_id: StringName = &""
var theme_id: StringName = &""
var _sky_material: ShaderMaterial = null

var _def: Dictionary = {}
var _style: Dictionary = {}
var _deck_tex: Texture2D = null
var _pavilion_tex: Texture2D = null
var _lantern_tex: Texture2D = null
var _view_x: float = 0.0
var _view_y: float = 358.0
var _time: float = 0.0
var _rng := RandomNumberGenerator.new()

# Mistveil
var _fireflies: Array[Dictionary] = []
var _drizzle: Array[Dictionary] = []
# Emberfall
var _embers: Array[Dictionary] = []
var _ash: Array[Dictionary] = []
var _leaves: Array[Dictionary] = []
# Stormspire
var _rain: Array[Dictionary] = []
var _bolts: Array[Dictionary] = []
var _bolt_age: float = 99.0
var _next_strike: float = 1.55
var _strike_count: int = 0
var _flash: float = 0.0


func _ready() -> void:
	z_index = 0
	texture_filter = TEXTURE_FILTER_NEAREST
	visible = false
	set_process(false)


func set_view(view_x: float, view_y: float) -> void:
	_view_x = view_x
	_view_y = view_y


func _flash_gate() -> float:
	return SettingsManager.effective_flash_scale()


func configure(new_map_id: StringName, sky_rect: TextureRect = null, sky_material: ShaderMaterial = null) -> void:
	SettingsManager.ensure_loaded()
	map_id = new_map_id
	_def = ArenaMapLibrary.get_map(map_id)
	if sky_material != null:
		_sky_material = sky_material
	var custom := bool(_def.get("is_custom", false))
	visible = custom
	set_process(custom)
	if not custom:
		theme_id = &""
		_style = {}
		if sky_material != null:
			sky_material.set_shader_parameter("weather_mode", 0)
			sky_material.set_shader_parameter("anim_time", 0.0)
			sky_material.set_shader_parameter("lightning_flash", 0.0)
			sky_material.set_shader_parameter("flash_scale", _flash_gate())
		_flash = 0.0
		queue_redraw()
		return
	theme_id = map_id
	_style = THEME_STYLE.get(theme_id, {}) as Dictionary
	_deck_tex = _load_tex(ArenaMapLibrary.theme_asset(theme_id, "deck"))
	_pavilion_tex = _load_tex(ArenaMapLibrary.theme_asset(theme_id, "pavilion"))
	_lantern_tex = _load_tex(ArenaMapLibrary.theme_asset(theme_id, "lantern"))
	var sky_tex := _load_tex(ArenaMapLibrary.theme_asset(theme_id, "sky"))
	if sky_rect != null:
		sky_rect.texture = sky_tex
	if sky_material != null:
		sky_material.set_shader_parameter("weather_mode", int(_def.get("weather_mode", 1)))
		sky_material.set_shader_parameter("anim_time", 0.0)
		sky_material.set_shader_parameter("lightning_flash", 0.0)
		sky_material.set_shader_parameter("flash_scale", _flash_gate())
	_time = 0.0
	_flash = 0.0
	_bolt_age = 99.0
	_next_strike = 1.55
	_strike_count = 0
	_bolts.clear()
	_init_weather()
	queue_redraw()


func _load_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			return res as Texture2D
	return null


func get_lightning_flash() -> float:
	return _flash * _flash_gate() if theme_id == &"stormspire" else 0.0


func _wrap(value: float, lo: float, hi: float) -> float:
	return lo + fposmod(value - lo, hi - lo)


func _init_weather() -> void:
	_fireflies.clear()
	_drizzle.clear()
	_embers.clear()
	_ash.clear()
	_leaves.clear()
	_rain.clear()
	_rng.seed = 20261223
	match theme_id:
		&"mistveil":
			for i in range(30):
				_fireflies.append({
					"x": _rng.randf_range(0.02, 0.98), "y": _rng.randf_range(0.32, 0.95),
					"phase": _rng.randf_range(0.0, TAU), "sway": _rng.randf_range(0.18, 0.55),
					"speed": _rng.randf_range(0.010, 0.028), "rise": _rng.randf_range(0.007, 0.020),
					"radius": _rng.randf_range(1.35, 3.05), "warm": _rng.randf() < 0.23,
					"pulse": _rng.randf_range(1.2, 2.8),
				})
			for i in range(32):
				_drizzle.append({
					"x": _rng.randf_range(-0.02, 1.04), "y": _rng.randf_range(-0.05, 1.02),
					"speed": _rng.randf_range(0.16, 0.33), "length": _rng.randf_range(8.0, 21.0),
					"alpha": _rng.randf_range(0.07, 0.19),
				})
		&"emberfall":
			for i in range(68):
				_embers.append({
					"x": _rng.randf_range(-0.02, 1.02), "y": _rng.randf_range(-0.05, 1.03),
					"speed": _rng.randf_range(0.035, 0.115), "sway": _rng.randf_range(0.10, 0.36),
					"phase": _rng.randf_range(0.0, TAU), "radius": _rng.randf_range(0.9, 3.0),
					"hot": _rng.randf_range(0.0, 1.0), "pulse": _rng.randf_range(2.0, 6.0),
				})
			for i in range(30):
				_ash.append({
					"x": _rng.randf_range(-0.02, 1.02), "y": _rng.randf_range(-0.05, 1.03),
					"speed": _rng.randf_range(0.018, 0.048), "drift": _rng.randf_range(0.008, 0.030),
					"sway": _rng.randf_range(0.05, 0.18), "phase": _rng.randf_range(0.0, TAU),
					"radius": _rng.randf_range(0.9, 2.3), "alpha": _rng.randf_range(0.16, 0.42),
				})
			for i in range(16):
				_leaves.append({
					"x": _rng.randf_range(-0.05, 1.05), "y": _rng.randf_range(-0.08, 1.02),
					"speed": _rng.randf_range(0.045, 0.095), "drift": _rng.randf_range(-0.035, 0.020),
					"sway": _rng.randf_range(0.35, 1.45), "phase": _rng.randf_range(0.0, TAU),
					"size": _rng.randf_range(5.5, 12.0), "spin": _rng.randf_range(-2.8, 2.8),
					"tint": _rng.randf(), "front": i < 6, "rot": _rng.randf_range(0.0, TAU),
				})
		&"stormspire":
			for i in range(126):
				var front := i >= 96
				_rain.append({
					"x": _rng.randf_range(-0.06, 1.12), "y": _rng.randf_range(-0.12, 1.04),
					"speed": _rng.randf_range(0.78, 1.08) if front else _rng.randf_range(0.56, 0.94),
					"length": _rng.randf_range(24.0, 48.0) if front else _rng.randf_range(11.0, 27.0),
					"alpha": _rng.randf_range(0.16, 0.32) if front else _rng.randf_range(0.08, 0.21),
					"width": 1.65 if front else 1.05, "front": front,
				})


func _process(delta: float) -> void:
	if not visible or theme_id == &"":
		return
	# reduce_motion slows sway/pulse phases (_time) but particle ticks below
	# keep the full delta so rain/embers still fall at normal speed.
	_time += delta * SettingsManager.motion_scale()
	match theme_id:
		&"mistveil":
			_tick_mist(delta)
		&"emberfall":
			_tick_ember(delta)
		&"stormspire":
			_tick_storm(delta)
	if _sky_material != null:
		_sky_material.set_shader_parameter("anim_time", _time)
		_sky_material.set_shader_parameter("lightning_flash", _flash)
		_sky_material.set_shader_parameter("flash_scale", _flash_gate())
	queue_redraw()


func _tick_mist(delta: float) -> void:
	for p: Dictionary in _fireflies:
		var phase: float = float(p["phase"])
		p["x"] = _wrap(float(p["x"]) + (float(p["speed"]) + 0.007 * sin(_time * 0.7 + phase)) * delta, -0.03, 1.03)
		p["y"] = _wrap(float(p["y"]) - float(p["rise"]) * delta + 0.006 * sin(_time * 0.9 + phase * 1.7) * delta, 0.24, 1.03)
	for d: Dictionary in _drizzle:
		d["y"] = float(d["y"]) + float(d["speed"]) * delta
		d["x"] = float(d["x"]) - float(d["speed"]) * delta * 0.075
		if float(d["y"]) > 1.05 or float(d["x"]) < -0.06:
			d["y"] = -0.04
			d["x"] = _rng.randf_range(0.0, 1.08)


func _tick_ember(delta: float) -> void:
	for e: Dictionary in _embers:
		var ph: float = float(e["phase"])
		e["y"] = float(e["y"]) - float(e["speed"]) * delta
		e["x"] = float(e["x"]) + (sin(_time * 1.25 + ph) * float(e["sway"]) + 0.018) * delta
		if float(e["y"]) < -0.045:
			e["y"] = 1.035
			e["x"] = _rng.randf_range(-0.02, 1.02)
	for a: Dictionary in _ash:
		a["y"] = float(a["y"]) + float(a["speed"]) * delta
		a["x"] = float(a["x"]) + (float(a["drift"]) + sin(_time * 0.8 + float(a["phase"])) * float(a["sway"]) * 0.3) * delta
		if float(a["y"]) > 1.05:
			a["y"] = -0.05
			a["x"] = _rng.randf_range(-0.03, 0.98)
		if float(a["x"]) > 1.06:
			a["x"] = -0.04
	for l: Dictionary in _leaves:
		l["phase"] = float(l["phase"]) + delta * float(l["spin"])
		var ph: float = float(l["phase"])
		l["y"] = float(l["y"]) + float(l["speed"]) * delta
		l["x"] = float(l["x"]) + (float(l["drift"]) + sin(ph * 0.8) * float(l["sway"]) * 0.035) * delta
		l["rot"] = float(l["rot"]) + float(l["spin"]) * delta
		if float(l["y"]) > 1.08:
			l["y"] = -0.08
			l["x"] = _rng.randf_range(-0.05, 0.95)


func _tick_storm(delta: float) -> void:
	_next_strike -= delta
	if _next_strike <= 0.0:
		_trigger_lightning()
	_bolt_age += delta
	if _bolt_age < 0.36:
		var second_pulse := exp(-pow((_bolt_age - 0.135) / 0.040, 2.0)) * 0.62
		_flash = clampf(exp(-_bolt_age * 12.5) + second_pulse, 0.0, 1.0)
	else:
		_flash = 0.0
	for d: Dictionary in _rain:
		var speed: float = float(d["speed"])
		d["y"] = float(d["y"]) + speed * delta
		d["x"] = float(d["x"]) - speed * delta * 0.30
		if float(d["y"]) > 1.08 or float(d["x"]) < -0.10:
			d["y"] = _rng.randf_range(-0.16, -0.04)
			d["x"] = _rng.randf_range(0.0, 1.22)


func _trigger_lightning() -> void:
	_bolt_age = 0.0
	_strike_count += 1
	_next_strike = 2.6 + _rng.randf_range(0.0, 2.8)
	_bolts.clear()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7907 + _strike_count * 7919
	var bolt_total := 1 if _strike_count % 3 != 0 else 2
	for b in range(bolt_total):
		var sx := rng.randf_range(0.13, 0.66) if b == 0 else rng.randf_range(0.08, 0.52)
		var ex := clampf(sx + rng.randf_range(-0.07, 0.22), 0.08, 0.84)
		var ey := rng.randf_range(0.60, 0.81)
		var segments := 15
		var pts := PackedVector2Array()
		var drift_step := (ex - sx) / float(segments)
		for i in range(segments + 1):
			var t := float(i) / float(segments)
			var jitter := 0.0
			if i > 0 and i < segments:
				jitter = rng.randf_range(-1.0, 1.0) * 0.042 * (1.0 - t * 0.42)
			var bx := sx + drift_step * float(i) + jitter
			var by := 0.025 + (ey - 0.025) * t
			pts.append(Vector2(clampf(bx, 0.025, 0.94), by))
		_bolts.append({"points": pts, "glow_x": sx, "glow_y": 0.08, "branch": false, "weight": 1.0})
		var branches := rng.randi_range(2, 3)
		for k in range(branches):
			var origin_idx := rng.randi_range(3, segments - 4)
			var origin: Vector2 = pts[origin_idx] as Vector2
			var side := -1.0 if rng.randf() < 0.5 else 1.0
			var bpts := PackedVector2Array([origin])
			var bseg := rng.randi_range(4, 7)
			var angle := side * rng.randf_range(0.45, 1.05)
			var step_len := rng.randf_range(0.032, 0.068)
			var cur := origin
			for j in range(bseg):
				angle += rng.randf_range(-0.30, 0.30)
				cur += Vector2(sin(angle), cos(angle) * 0.92) * step_len
				bpts.append(Vector2(clampf(cur.x, 0.02, 0.94), clampf(cur.y, 0.03, 0.84)))
			_bolts.append({"points": bpts, "glow_x": origin.x, "glow_y": origin.y, "branch": true, "weight": 0.56})


# ---------------------------------------------------------------------------
# Drawing
# ---------------------------------------------------------------------------
func _view_rect() -> Rect2:
	var view := get_viewport_rect().size
	return Rect2(_view_x - view.x * 0.5, _view_y - view.y * 0.5, view.x, view.y)


func _norm_to_world(rect: Rect2, nx: float, ny: float) -> Vector2:
	return rect.position + Vector2(nx * rect.size.x, ny * rect.size.y)


func _draw() -> void:
	if owner_grid == null or theme_id == &"":
		return
	var view_rect := _view_rect()
	_draw_atmosphere_back(view_rect)
	if theme_id == &"stormspire":
		_draw_lightning(view_rect)
	_draw_floor_and_deck(view_rect)
	_draw_boundary_posts()
	_draw_weather_back(view_rect)
	_draw_surface_finish(view_rect)
	_draw_actor_shadows(self, false)


func _draw_atmosphere_back(view_rect: Rect2) -> void:
	var deck_top := FLOOR_Y + DepthPlane.MIN_Z
	match theme_id:
		&"mistveil":
			# Cold mist rises below the painting and hides the meeting point of art and deck.
			var pulse := 0.88 + 0.12 * sin(_time * 0.35)
			draw_texture_rect(GLOW, Rect2(view_rect.position.x - 260.0, deck_top - 148.0, view_rect.size.x + 520.0, 330.0), false, Color(0.27, 0.55, 0.57, 0.19 * pulse))
		&"emberfall":
			var breathe := 0.72 + 0.28 * sin(_time * 1.7)
			draw_texture_rect(GLOW, Rect2(view_rect.position.x - 240.0, deck_top - 186.0, view_rect.size.x + 480.0, 410.0), false, Color(0.84, 0.22, 0.05, 0.22 * breathe))
		&"stormspire":
			draw_texture_rect(GLOW, Rect2(view_rect.position.x - 260.0, deck_top - 144.0, view_rect.size.x + 520.0, 310.0), false, Color(0.16, 0.31, 0.48, 0.18))


func _draw_floor_and_deck(view_rect: Rect2) -> void:
	var base: Color = _style.get("base", Color("05091a"))
	var half_w: float = owner_grid.current_half_width
	var deck_top := FLOOR_Y + DepthPlane.MIN_Z
	var base_top := deck_top + 12.0
	var chasm_bottom := FLOOR_Y + DepthPlane.MAX_Z + 20.0
	if owner_grid.has_bridge_gap:
		var gap_s: float = owner_grid.gap_start_x
		var gap_e: float = owner_grid.gap_end_x
		var left_x := view_rect.position.x - 140.0
		if gap_s > left_x:
			draw_rect(Rect2(left_x, base_top, gap_s - left_x, 520.0), base)
		var right_end := view_rect.end.x + 140.0
		if right_end > gap_e:
			draw_rect(Rect2(gap_e, base_top, right_end - gap_e, 520.0), base)
		# Leave the chasm transparent so the live themed sky shows through; add floating fog.
		draw_texture_rect(GLOW, Rect2(gap_s - 72.0, deck_top - 22.0, (gap_e - gap_s) + 144.0, 190.0), false, _style.get("gap_mist", Color(0.6, 0.86, 0.9, 0.25)))
		draw_texture_rect(GLOW, Rect2(gap_s - 34.0, FLOOR_Y + 26.0, (gap_e - gap_s) + 68.0, 120.0), false, _style.get("gap_mist2", Color(0.4, 0.7, 0.8, 0.2)))
		_draw_deck_span(-half_w - 120.0, gap_s)
		_draw_deck_span(gap_e, half_w + 120.0)
		_draw_depth_deck_framing(-half_w - 120.0, gap_s)
		_draw_depth_deck_framing(gap_e, half_w + 120.0)
		_draw_chasm_edges(gap_s, gap_e, deck_top, chasm_bottom)
	else:
		if _deck_tex == null:
			return
		var span_l := minf(-half_w - 240.0, view_rect.position.x - 260.0)
		var span_r := maxf(half_w + 240.0, view_rect.end.x + 260.0)
		draw_rect(Rect2(span_l, base_top, span_r - span_l, 520.0), base)
		_draw_deck_span(span_l, span_r)
		_draw_depth_deck_framing(span_l, span_r)


func _draw_deck_span(x_min: float, x_max: float) -> void:
	if _deck_tex == null:
		return
	var deck_top := FLOOR_Y + DepthPlane.MIN_Z
	var cursor := x_min
	var deck_w := float(_deck_tex.get_width())
	var deck_h := float(_deck_tex.get_height())
	while cursor < x_max:
		var seg_w := minf(deck_w, x_max - cursor)
		draw_texture_rect_region(_deck_tex, Rect2(cursor, deck_top, seg_w, deck_h), Rect2(0.0, 0.0, seg_w, deck_h))
		cursor += seg_w


func _draw_depth_deck_framing(x_min: float, x_max: float) -> void:
	var w := x_max - x_min
	if w <= 0.0:
		return
	var back_y := FLOOR_Y + DepthPlane.MIN_Z
	var front_y := FLOOR_Y + DepthPlane.MAX_Z + 4.0
	var shadow_col: Color = _style.get("base", Color("05091a"))
	var rim_col: Color = _style.get("edge", Color("bfddff"))
	var flash_boost := _flash * _flash_gate() * 0.12 if theme_id == &"stormspire" else 0.0
	# Back edge curb: subtle dark shadow edge + faint themed highlight
	draw_rect(Rect2(x_min, back_y - 1.0, w, 3.0), Color(shadow_col.r, shadow_col.g, shadow_col.b, 0.76))
	draw_rect(Rect2(x_min, back_y + 2.0, w, 1.5), Color(rim_col.r, rim_col.g, rim_col.b, 0.22 + flash_boost))
	# Subtle center lane plank seam at FLOOR_Y
	draw_rect(Rect2(x_min, FLOOR_Y - 0.5, w, 1.0), Color(shadow_col.r, shadow_col.g, shadow_col.b, 0.14))
	draw_rect(Rect2(x_min, FLOOR_Y + 0.5, w, 1.0), Color(rim_col.r, rim_col.g, rim_col.b, 0.11 + flash_boost * 0.4))
	# Front edge deck bevel: rim catchlight + crisp dark timber drop-off
	draw_rect(Rect2(x_min, front_y - 1.5, w, 1.5), Color(rim_col.r, rim_col.g, rim_col.b, 0.22 + flash_boost))
	draw_rect(Rect2(x_min, front_y, w, 3.0), Color(shadow_col.r, shadow_col.g, shadow_col.b, 0.88))


func _draw_chasm_edges(gap_s: float, gap_e: float, chasm_top: float, chasm_bottom: float) -> void:
	var deck_front := FLOOR_Y + DepthPlane.MAX_Z + 4.0
	var piling_h := (chasm_bottom - deck_front) + 120.0
	var plank_col: Color = _style.get("plank", Color("161322"))
	var plank_edge_col: Color = _style.get("plank_edge", Color("6c5560"))
	var edge_col: Color = _style.get("edge", Color("bfddff"))
	var base_col: Color = _style.get("base", Color("0b101e"))
	var plank_tips: Array[float] = [18.0, 9.0, 26.0, 12.0, 22.0, 7.0, 25.0, 14.0]
	var plank_h := (deck_front - chasm_top) / float(plank_tips.size())
	var edge_xs: Array[float] = [gap_s, gap_e]
	for edge_x: float in edge_xs:
		var inward := -1.0 if is_equal_approx(edge_x, gap_s) else 1.0
		var px := edge_x + (inward * 18.0 if inward < 0.0 else 0.0)
		draw_rect(Rect2(px, deck_front - 4.0, 18.0, piling_h), plank_col)
		draw_rect(Rect2(edge_x + (inward * 15.0 if inward < 0.0 else 1.0), deck_front - 4.0, 5.0, piling_h), plank_edge_col)
		draw_rect(Rect2(edge_x + (inward * 18.0 if inward < 0.0 else 0.0), deck_front - 4.0, 1.5, piling_h), Color(edge_col.r, edge_col.g, edge_col.b, 0.30))
		for i in range(plank_tips.size()):
			var py0 := chasm_top + float(i) * plank_h
			var py1 := py0 + plank_h - 1.5
			var jut := plank_tips[i]
			var uv_y := clampf(py0 - chasm_top, 0.0, 124.0)
			var uv_x := 220.0 + float(i % 4) * 58.0
			var strip_x := edge_x - 3.0 if inward < 0.0 else edge_x - jut
			var strip_w := jut + 3.0
			if _deck_tex != null:
				draw_texture_rect_region(_deck_tex, Rect2(strip_x, py0, strip_w, plank_h - 1.5), Rect2(uv_x, uv_y, strip_w, plank_h - 1.5))
			else:
				draw_rect(Rect2(strip_x, py0, strip_w, plank_h - 1.5), plank_col)
			var tip_x := edge_x - inward * jut
			var bevel := PackedVector2Array([
				Vector2(tip_x + inward * 4.0, py0),
				Vector2(tip_x - inward * 4.0, py0 + 2.5),
				Vector2(tip_x, (py0 + py1) * 0.5),
				Vector2(tip_x - inward * 3.0, py1 - 1.5),
				Vector2(tip_x + inward * 4.0, py1),
			])
			draw_colored_polygon(bevel, plank_col)
			draw_line(Vector2(edge_x, py0), Vector2(tip_x, py0), Color(edge_col.r, edge_col.g, edge_col.b, 0.30), 1.0)
			draw_line(Vector2(edge_x, py1), Vector2(tip_x, py1), base_col, 1.2)
			draw_polyline(bevel, base_col, 1.2, false)


func draw_platforms_layer(canvas: CanvasItem) -> void:
	if owner_grid == null or theme_id == &"" or canvas == null:
		return
	_draw_platforms(canvas)
	_draw_actor_shadows(canvas, true)


func _draw_platforms(canvas: CanvasItem) -> void:
	if _deck_tex == null or _lantern_tex == null:
		return
	var lamp_col: Color = _style.get("lamp", Color("ff9844"))
	var edge_col: Color = _style.get("edge", Color("bfddff"))
	var base_col: Color = _style.get("base", Color("110e20"))
	var plank_col: Color = _style.get("plank", Color("231929"))
	var plank_edge_col: Color = _style.get("plank_edge", Color("66313a"))
	for plat: Dictionary in owner_grid.current_platforms:
		var cx := float(plat.get("x", 0.0))
		var py := float(plat.get("y", PLATFORM_Y))
		var width := float(plat.get("width", PLATFORM_WIDTH))
		var tier := int(plat.get("tier", 1))
		canvas.draw_set_transform(Vector2(cx, py))
		var half := width * 0.5
		if tier <= 1:
			var leg_h := (FLOOR_Y + DepthPlane.PLATFORM_Z_MIN + 4.0) - py
			var post_span := minf(64.0, half - 32.0)
			for side: int in [-1, 1]:
				var x := float(side) * post_span
				var brace_y := minf(52.0, maxf(26.0, leg_h - 14.0))
				canvas.draw_line(Vector2(x, brace_y), Vector2(x + side * 28, 20.0), plank_col, 9.0)
				canvas.draw_line(Vector2(x, brace_y), Vector2(x + side * 28, 20.0), plank_edge_col, 3.0)
				var shaft_h := maxf(12.0, leg_h - 26.0)
				canvas.draw_texture_rect_region(_deck_tex, Rect2(x - 9, 20, 18, shaft_h), Rect2(440, 240, 20, 180))
				canvas.draw_rect(Rect2(x - 9, 20, 2.0, shaft_h), Color(edge_col.r, edge_col.g, edge_col.b, 0.22))
				canvas.draw_rect(Rect2(x + 7, 20, 2.0, shaft_h), Color(base_col.r, base_col.g, base_col.b, 0.72))
				canvas.draw_rect(Rect2(x - 14, leg_h - 2.0, 28, 5), Color(base_col.r, base_col.g, base_col.b, 0.58))
				canvas.draw_rect(Rect2(x - 11, leg_h - 16.0, 22, 16), plank_col)
				canvas.draw_rect(Rect2(x - 11, leg_h - 16.0, 22, 2), plank_edge_col)
		else:
			for side: int in [-1, 1]:
				var sx := float(side) * (half - 24.0)
				canvas.draw_line(Vector2(sx, -560.0), Vector2(sx, -12.0), plank_col, 5.0)
				canvas.draw_line(Vector2(sx, -560.0), Vector2(sx, -12.0), plank_edge_col, 1.6)
		# 2.5D top wooden balcony deck aligned with [PLATFORM_Z_MIN=-14 .. PLATFORM_Z_MAX=+10]
		var sample_w := minf(width, 260.0)
		canvas.draw_texture_rect_region(_deck_tex, Rect2(-half, -14.0, width, 24.0), Rect2(345, 42, sample_w, 48))
		canvas.draw_rect(Rect2(-half, -14.0, width, 2.0), Color(base_col.r, base_col.g, base_col.b, 0.74))
		canvas.draw_rect(Rect2(-half, -12.0, width, 1.0), Color(edge_col.r, edge_col.g, edge_col.b, 0.28))
		canvas.draw_rect(Rect2(-half, -2.0, width, 1.0), Color(base_col.r, base_col.g, base_col.b, 0.16))
		canvas.draw_rect(Rect2(-half, 8.5, width, 1.5), Color(edge_col.r, edge_col.g, edge_col.b, 0.72))
		# Dark timber fascia underneath (py + 10 .. py + 24)
		canvas.draw_texture_rect_region(_deck_tex, Rect2(-half, 10.0, width, 14.0), Rect2(345, 150, sample_w, 26), Color(0.78, 0.78, 0.84, 1.0))
		canvas.draw_rect(Rect2(-half, 10.0, width, 2.0), Color(base_col.r, base_col.g, base_col.b, 0.92))
		canvas.draw_rect(Rect2(-half + 4.0, 21.5, width - 8.0, 2.5), base_col)
		var lamp_side := -signf(cx) if absf(cx) > 10.0 else 1.0
		var hook := Vector2(lamp_side * (half - 13.0), 23.0)
		var lamp := hook + Vector2(3.0 * sin(_time * 1.7 + cx), 21.0)
		canvas.draw_line(hook, lamp, plank_col, 2.0)
		canvas.draw_texture_rect_region(_lantern_tex, Rect2(lamp.round() - Vector2(11, 10), Vector2(22, 20)), Rect2(12, 22, 22, 20))
		canvas.draw_texture_rect(GLOW, Rect2(lamp - Vector2(42, 42), Vector2(84, 84)), false, Color(lamp_col, 0.38 + 0.05 * sin(_time * 2.1 + cx)))
		canvas.draw_set_transform(Vector2.ZERO)


func _draw_boundary_posts() -> void:
	if _pavilion_tex == null:
		return
	var half_w: float = owner_grid.current_half_width
	var deck_mod: Color = _style.get("edge", Color.WHITE)
	var post_base_y := FLOOR_Y + DepthPlane.MAX_Z + 4.0
	for side: int in [-1, 1]:
		draw_set_transform(Vector2(half_w * float(side), post_base_y), 0.0, Vector2(float(side), 1.0))
		for j in range(10):
			draw_texture_rect_region(_pavilion_tex, Rect2(0, -115 * (j + 1), 30, 115), Rect2(18, 221, 30, 115))
		draw_texture_rect_region(_pavilion_tex, Rect2(-2, -78, 36, 78), Rect2(16, 380, 36, 78))
		# A thin wet/ember-lit inner edge reads as a playable boundary without changing collision.
		var pulse := 0.24 + 0.08 * sin(_time * 2.3 + float(side))
		draw_rect(Rect2(29, -900.0, 2.0, 900.0), Color(deck_mod, pulse))
		draw_set_transform(Vector2.ZERO)


func _draw_weather_back(view_rect: Rect2) -> void:
	match theme_id:
		&"mistveil":
			_draw_mist_back(view_rect)
		&"emberfall":
			_draw_ember_back(view_rect)
		&"stormspire":
			_draw_rain(self, view_rect, false)


func _draw_mist_back(view_rect: Rect2) -> void:
	# Drifting layered fog bands.
	var band_specs := [[0.018, 0.17, 520.0, 450.0, 0.11, 0.0], [0.031, 0.23, 690.0, 420.0, 0.13, 270.0], [-0.024, 0.29, 780.0, 440.0, 0.11, 560.0], [0.040, 0.22, 640.0, 470.0, 0.085, 880.0]]
	for spec: Array in band_specs:
		var speed: float = float(spec[0])
		var ypos: float = float(spec[1])
		var ww: float = float(spec[2])
		var hh: float = float(spec[3])
		var alpha: float = float(spec[4])
		var offset: float = float(spec[5])
		var span := view_rect.size.x + ww * 1.4
		var px := view_rect.position.x - ww * 0.7 + fposmod(_time * speed * 60.0 + offset, span)
		var py := FLOOR_Y - 640.0 + ypos * 820.0 + sin(_time * 0.34 + offset) * 15.0
		draw_texture_rect(GLOW, Rect2(px, py, ww, hh), false, Color(0.58, 0.84, 0.86, alpha * (0.82 + 0.18 * sin(_time * 0.42 + offset))))
	# Soft drizzle and dew tail-lines.
	for d: Dictionary in _drizzle:
		var from := _norm_to_world(view_rect, float(d["x"]), float(d["y"]))
		var length: float = float(d["length"])
		draw_line(from, from + Vector2(-length * 0.076, length), Color(0.72, 0.93, 0.92, float(d["alpha"])), 1.0, true)
	# Spirit fireflies with wide cold halos and pin-point cores.
	for p: Dictionary in _fireflies:
		var pos := _norm_to_world(view_rect, float(p["x"]), float(p["y"]))
		var radius: float = float(p["radius"])
		var pulse := 0.50 + 0.5 * sin(_time * float(p["pulse"]) + float(p["phase"]))
		var col := Color(1.0, 0.79, 0.41) if bool(p["warm"]) else Color(0.49, 0.94, 0.86)
		var dir := Vector2(-0.40, 0.30) * radius
		draw_line(pos.round(), (pos - dir).round(), Color(0.54, 0.86, 0.82, 0.12 + 0.10 * pulse), maxf(1.0, radius * 0.75), true)
		draw_texture_rect(GLOW, Rect2(pos - Vector2(radius * 5.3, radius * 5.3), Vector2(radius * 10.6, radius * 10.6)), false, Color(col, 0.25 + 0.29 * pulse))
		draw_circle(pos.round(), radius * (0.70 + 0.22 * pulse), Color(col.lightened(0.32), 0.92))


func _draw_ember_back(view_rect: Rect2) -> void:
	# Pulsing furnace light on the far deck edges.
	for i in range(6):
		var nx := 0.08 + float(i) * 0.168 + 0.032 * sin(_time * 0.45 + i * 1.7)
		var pos := _norm_to_world(view_rect, nx, 0.92 + 0.02 * sin(_time * 0.7 + i))
		var breathe := 0.5 + 0.5 * sin(_time * (1.05 + float(i % 3) * 0.24) + float(i) * 1.9)
		draw_texture_rect(GLOW, Rect2(pos.x - 122.0, pos.y - 56.0, 244.0, 146.0), false, Color(1.0, 0.40, 0.085, 0.10 + 0.10 * breathe))
	# Drifting ash motes.
	for a: Dictionary in _ash:
		var apos := _norm_to_world(view_rect, float(a["x"]), float(a["y"]))
		var ar: float = float(a["radius"])
		draw_circle(apos.round(), ar, Color(0.63, 0.51, 0.43, float(a["alpha"]) * (0.7 + 0.3 * sin(_time * 1.1 + float(a["phase"])))))
	# Rising sparks: tiny deep-orange specks up to bright gold cinders.
	for e: Dictionary in _embers:
		var pos := _norm_to_world(view_rect, float(e["x"]), float(e["y"]))
		var radius: float = float(e["radius"])
		var hot: float = float(e["hot"])
		var flick := 0.38 + 0.62 * pow(0.5 + 0.5 * sin(_time * float(e["pulse"]) + float(e["phase"])), 0.7)
		var col := Color(1.0, 0.37, 0.075).lerp(Color(1.0, 0.82, 0.40), hot)
		if radius > 2.0:
			draw_texture_rect(GLOW, Rect2(pos - Vector2(radius * 5.2, radius * 5.2), Vector2(radius * 10.4, radius * 10.4)), false, Color(col, 0.28 + 0.28 * flick))
			draw_line(pos.round(), (pos + Vector2(1.8 + 1.6 * hot, -radius * 2.7 * (0.5 + 0.5 * hot))).round(), Color(1.0, 0.65, 0.27, 0.25 + 0.35 * flick), maxf(1.0, radius * 0.78), true)
		draw_circle(pos.round(), maxf(0.75, radius * (0.68 + 0.25 * flick)), Color(col.lightened(0.14), minf(1.0, 0.46 + 0.52 * flick)))


func _draw_rain(canvas: CanvasItem, view_rect: Rect2, front: bool) -> void:
	for d: Dictionary in _rain:
		if bool(d["front"]) != front:
			continue
		var from := _norm_to_world(view_rect, float(d["x"]), float(d["y"]))
		var length: float = float(d["length"])
		var vector := Vector2(-length * RAIN_SLANT, length)
		var alpha: float = float(d["alpha"])
		var col := Color(0.68, 0.84, 0.97, alpha * (0.74 + 0.32 * _flash * _flash_gate()))
		canvas.draw_line(from, from + vector, col, float(d["width"]), true)


func _draw_lightning(view_rect: Rect2) -> void:
	if _bolt_age > 0.30 or _bolts.is_empty():
		return
	var fade := clampf(1.0 - _bolt_age / 0.30, 0.0, 1.0)
	var gate := _flash_gate()
	# Visible afterglow flicker as the ionised channel clears.
	fade *= 0.80 + 0.20 * sin(_bolt_age * 93.0 + 0.4)
	var rect := view_rect.grow(40.0)
	for bolt: Dictionary in _bolts:
		var normalized_pts: PackedVector2Array = bolt["points"] as PackedVector2Array
		var pts := PackedVector2Array()
		for p: Vector2 in normalized_pts:
			pts.append(_norm_to_world(view_rect, p.x, p.y))
		var is_branch: bool = bool(bolt["branch"])
		var weight: float = float(bolt["weight"])
		var core_w := (1.4 if is_branch else 3.3) * weight + 0.3
		draw_polyline(pts, Color(0.20, 0.48, 0.92, fade * 0.19), core_w * 8.5, true)
		draw_polyline(pts, Color(0.43, 0.73, 1.0, fade * 0.48), core_w * 3.4, true)
		draw_polyline(pts, Color(0.92, 0.98, 1.0, fade * 0.98), core_w, true)
		if not is_branch:
			var glow_center := _norm_to_world(view_rect, float(bolt["glow_x"]), float(bolt["glow_y"]))
			draw_texture_rect(GLOW, Rect2(glow_center.x - 220.0, glow_center.y - 155.0, 440.0, 310.0), false, Color(0.46, 0.70, 1.0, fade * 0.48 * (0.35 + 0.65 * gate)))
	# Whole-screen wash is fully gated by flash_scale; at the 0% preset only
	# the bolt channel and its local glow above remain.
	draw_rect(rect, Color(0.50, 0.74, 1.0, fade * 0.045 * gate))


func _draw_surface_finish(view_rect: Rect2) -> void:
	# Modest, readable surface treatment scattered across the full 2.5D depth belt.
	var belt_top := FLOOR_Y + DepthPlane.MIN_Z + 8.0
	var belt_bottom := FLOOR_Y + DepthPlane.MAX_Z - 6.0
	var belt_span := belt_bottom - belt_top
	var has_gap: bool = owner_grid != null and owner_grid.has_bridge_gap
	var gap_s: float = owner_grid.gap_start_x if has_gap else 0.0
	var gap_e: float = owner_grid.gap_end_x if has_gap else 0.0
	match theme_id:
		&"mistveil":
			# Thin wet glints sliding across the 2.5D deck belt.
			for i in range(6):
				var gx := view_rect.position.x + _wrap(_time * (9.5 + float(i) * 2.6) + float(i) * 237.0, 0.0, view_rect.size.x + 260.0) - 130.0
				if has_gap and gx > gap_s - 40.0 and gx < gap_e + 40.0:
					continue
				var depth_t := fposmod(float(i) * 0.6180339 + 0.17, 1.0)
				var gy := belt_top + depth_t * belt_span
				var half_w := lerpf(74.0, 98.0, depth_t)
				draw_texture_rect(GLOW, Rect2(gx - half_w, gy - 6.0, half_w * 2.0, 12.0), false, Color(0.52, 0.92, 0.88, 0.14 + 0.05 * sin(_time * 1.3 + float(i))))
			# Low, slow mist curling over different lanes of the walkable deck belt.
			for i in range(4):
				var mx := view_rect.position.x - 150.0 + fposmod(_time * (6.5 + float(i) * 1.8) + float(i) * 390.0, view_rect.size.x + 420.0)
				var my := lerpf(belt_top - 12.0, belt_bottom - 36.0, float(i) / 3.0)
				draw_texture_rect(GLOW, Rect2(mx - 240.0, my, 480.0, 62.0), false, Color(0.56, 0.86, 0.86, 0.08))
		&"emberfall":
			# Warm breathing bands framing the deck edges across the full depth belt.
			var breath := 0.72 + 0.28 * sin(_time * 1.95)
			draw_texture_rect(GLOW, Rect2(view_rect.position.x - 220.0, belt_top - 14.0, 510.0, belt_span + 44.0), false, Color(1.0, 0.32, 0.055, 0.16 * breath))
			draw_texture_rect(GLOW, Rect2(view_rect.end.x - 290.0, belt_top - 14.0, 510.0, belt_span + 44.0), false, Color(1.0, 0.32, 0.055, 0.16 * breath))
			for i in range(6):
				var lx := view_rect.position.x + _wrap(_time * (10.0 + float(i) * 2.2) + float(i) * 241.0, 0.0, view_rect.size.x)
				if has_gap and lx > gap_s - 48.0 and lx < gap_e + 48.0:
					continue
				var depth_t := fposmod(float(i) * 0.6180339 + 0.23, 1.0)
				var ly := belt_top + depth_t * belt_span
				var pulse := 0.5 + 0.5 * sin(_time * (2.1 + float(i) * 0.33) + float(i) * 1.8)
				var gw := lerpf(152.0, 204.0, depth_t)
				var gh := lerpf(24.0, 34.0, depth_t)
				draw_texture_rect(GLOW, Rect2(lx - gw * 0.5, ly - gh * 0.5, gw, gh), false, Color(1.0, 0.58, 0.19, 0.075 + 0.08 * pulse))
		&"stormspire":
			var eflash := _flash * _flash_gate()
			# Rain impacts: expanding elliptical rings and tiny crowns scattered across the full depth belt.
			for i in range(26):
				var seed_hash := fposmod(float(i) * 0.6180339 + 0.127, 1.0)
				var depth_t := fposmod(float(i) * 0.381966 + 0.091, 1.0)
				var speed := 1.45 + fposmod(float(i) * 0.371, 1.0) * 1.25
				var phase := fposmod(_time * speed + float(i) * 0.273, 1.0)
				var nx := 0.035 + seed_hash * 0.93
				var center := _norm_to_world(view_rect, nx, 0.0)
				if has_gap and center.x > gap_s + 6.0 and center.x < gap_e - 6.0:
					continue
				center.y = belt_top + depth_t * belt_span
				var persp := lerpf(0.82, 1.16, depth_t)
				var radius := (3.0 + phase * (10.0 + 10.0 * seed_hash)) * persp
				var alpha := (1.0 - phase) * (1.0 - phase) * (0.22 + 0.18 * eflash)
				draw_set_transform(center, 0.0, Vector2(1.0, 0.34))
				draw_arc(Vector2.ZERO, radius, 0.0, TAU, 18, Color(0.64, 0.84, 1.0, alpha), 1.2, true)
				draw_set_transform(Vector2.ZERO)
				if phase < 0.34:
					var crown := (1.0 - phase / 0.34)
					var px := center.x
					draw_line(Vector2(px - 2.0, center.y - 1.0), Vector2(px - 4.5, center.y - 5.0 - 4.0 * crown), Color(0.74, 0.90, 1.0, 0.25 * crown), 1.1, true)
					draw_line(Vector2(px + 1.7, center.y - 1.0), Vector2(px + 4.2, center.y - 4.0 - 3.5 * crown), Color(0.74, 0.90, 1.0, 0.23 * crown), 1.1, true)
			# Lightning sheen rolling across the wet depth belt.
			if eflash > 0.01:
				draw_texture_rect(GLOW, Rect2(view_rect.position.x - 150.0, belt_top - 18.0, view_rect.size.x + 300.0, belt_span + 46.0), false, Color(0.52, 0.73, 1.0, 0.19 * eflash))
				draw_rect(Rect2(view_rect.position.x, FLOOR_Y + DepthPlane.MIN_Z + 2.0, view_rect.size.x, 1.8), Color(0.70, 0.86, 1.0, 0.14 * eflash))
				draw_rect(Rect2(view_rect.position.x, FLOOR_Y + DepthPlane.MAX_Z + 2.0, view_rect.size.x, 2.0), Color(0.70, 0.86, 1.0, 0.16 * eflash))


func _draw_actor_shadows(canvas: CanvasItem, only_platform_top: bool) -> void:
	if owner_grid == null:
		return
	if is_instance_valid(owner_grid.player_ref):
		_draw_ground_shadow(canvas, owner_grid.player_ref, 34.0, only_platform_top)
	if is_instance_valid(owner_grid.enemy_container_ref):
		for actor: Node in owner_grid.enemy_container_ref.get_children():
			if actor is Node2D:
				var actor_node := actor as Node2D
				_draw_ground_shadow(canvas, actor_node, _shadow_radius_for_actor(actor_node), only_platform_top)


func _shadow_radius_for_actor(actor: Node2D) -> float:
	if actor is EnemyController:
		var enemy := actor as EnemyController
		if not (enemy is ChapterBoss) and enemy.archetype == EnemyController.Archetype.ARMORED_GUARD:
			return 40.0
		return 36.0
	return 34.0


func _draw_ground_shadow(canvas: CanvasItem, actor: Node2D, radius: float, only_platform_top: bool) -> void:
	if not is_instance_valid(actor):
		return
	if actor is EnemyController and (actor as EnemyController).state == EnemyController.State.DEAD:
		return
	var x := actor.global_position.x
	var z := DepthPlane.get_depth_z(actor)
	var plane_y := DepthPlane.get_plane_y(actor)
	if owner_grid.has_bridge_gap and x > owner_grid.gap_start_x + 8.0 and x < owner_grid.gap_end_x - 8.0 and plane_y >= FLOOR_Y - 12.0:
		return
	var surface := FLOOR_Y
	if DepthPlane.is_in_platform_z(z):
		for plat: Dictionary in owner_grid.current_platforms:
			var px := float(plat.get("x", 0.0))
			var py := float(plat.get("y", PLATFORM_Y))
			var hw := float(plat.get("width", PLATFORM_WIDTH)) * 0.5
			if plane_y <= py + 6.0 and absf(x - px) <= hw:
				surface = minf(surface, py)
	var is_on_platform := surface < FLOOR_Y - 1.0
	if is_on_platform != only_platform_top:
		return
	if not is_on_platform and owner_grid.has_bridge_gap and x > owner_grid.gap_start_x + 8.0 and x < owner_grid.gap_end_x - 8.0:
		return
	var scale_factor := clampf(1.0 - (surface - plane_y) / 380.0, 0.36, 1.0)
	var alpha := clampf(0.46 + 0.50 * scale_factor, 0.46, 0.96)
	var center := Vector2(x, surface + z + 2.0)
	var ink_ring_scale: float = 1.0
	if actor is PlayerController:
		ink_ring_scale = (actor as PlayerController).get_ink_ring_scale()
	var extent := Vector2(radius * 1.48, 10.5 * ink_ring_scale) * scale_factor
	canvas.draw_texture_rect(GLOW, Rect2(center - extent, extent * 2.0), false, Color(0.01, 0.01, 0.05, alpha))
	var core := Vector2(radius * 0.82, 5.2 * ink_ring_scale) * scale_factor
	canvas.draw_texture_rect(GLOW, Rect2(center - core, core * 2.0), false, Color(0.0, 0.0, 0.03, alpha * 0.72))


# ---------------------------------------------------------------------------
# Foreground framing, near-camera weather & sprites drawn by ArenaGridOverlay's
# existing high-z ForegroundFramingLayer.
# ---------------------------------------------------------------------------
func draw_foreground(canvas: CanvasItem) -> void:
	if theme_id == &"" or canvas == null:
		return
	var view_rect := _view_rect()
	match theme_id:
		&"mistveil":
			_draw_mist_foreground(canvas, view_rect)
		&"emberfall":
			_draw_ember_foreground(canvas, view_rect)
		&"stormspire":
			_draw_storm_foreground(canvas, view_rect)


func _draw_mist_foreground(canvas: CanvasItem, view_rect: Rect2) -> void:
	# Swaying bamboo sprays frame the top corners only: never cover the duelling belt.
	var left_sway := sin(_time * 0.85) * 6.0
	var right_sway := sin(_time * 0.72 + 1.4) * 5.0
	_draw_bamboo_spray(canvas, Vector2(view_rect.position.x + 58.0, view_rect.position.y - 20.0), 1.0, _time * 0.70, 1.0, 190.0)
	_draw_bamboo_spray(canvas, Vector2(view_rect.end.x - 52.0, view_rect.position.y - 24.0), -1.0, _time * 0.62 + 1.3, 0.92, 168.0)
	# Near-camera fireflies drift above the fight, larger and warmer than the distant specks.
	for i in range(7):
		var nx := 0.05 + 0.9 * fposmod(float(i) * 0.391 + 0.12 + 0.025 * sin(_time * 0.31 + i), 1.0)
		var ny := 0.38 + 0.42 * fposmod(float(i) * 0.237 + 0.16 + 0.018 * _time * (0.2 + 0.03 * float(i)), 1.0)
		var pos := _norm_to_world(view_rect, nx, ny)
		var pulse := 0.5 + 0.5 * sin(_time * (1.05 + float(i) * 0.22) + float(i) * 1.7 + left_sway * 0.1)
		var warm := i == 2 or i == 5
		var col := Color(1.0, 0.84, 0.48) if warm else Color(0.57, 0.95, 0.86)
		canvas.draw_texture_rect(GLOW, Rect2(pos - Vector2(24.0, 24.0), Vector2(48.0, 48.0)), false, Color(col, 0.20 + 0.20 * pulse))
		canvas.draw_circle(pos.round(), 2.0 + pulse * 1.1, Color(col, 0.84))
	# Light veils of water colour at the extreme edges.
	canvas.draw_texture_rect(GLOW, Rect2(view_rect.position.x - 160.0, view_rect.end.y - 190.0, 360.0, 250.0), false, Color(0.45, 0.78, 0.82, 0.11 + 0.03 * sin(_time * 0.45)))
	canvas.draw_texture_rect(GLOW, Rect2(view_rect.end.x - 220.0, view_rect.position.y + 90.0, 360.0, 250.0), false, Color(0.45, 0.78, 0.82, 0.075 + 0.025 * sin(_time * 0.38 + 1.0)))
	# Delicate twig shadow shapes in the margins.
	for k in range(3):
		var by := view_rect.position.y + 86.0 + float(k) * 47.0
		var bx := view_rect.position.x + (58.0 + left_sway * 0.8 + float(k) * 18.0)
		canvas.draw_line(Vector2(bx, by), Vector2(bx + 70.0 + float(k) * 18.0, by + 18.0 + 8.0 * right_sway * 0.1), Color(0.035, 0.12, 0.15, 0.64), 2.0, true)
		_draw_leaf(canvas, Vector2(bx + 74.0 + float(k) * 18.0, by + 20.0), 24.0, -0.45 + 0.15 * k + right_sway * 0.015, Color(0.04, 0.14, 0.17, 0.77))


func _draw_bamboo_spray(canvas: CanvasItem, root: Vector2, dir: float, phase: float, scale_mul: float, reach: float) -> void:
	# A procedural ink-bamboo corner spray, anchored in screen-world space.
	var c_stalk := Color(0.025, 0.10, 0.13, 0.88)
	var c_leaf := Color(0.035, 0.135, 0.16, 0.84)
	var c_edge := Color(0.34, 0.62, 0.61, 0.30)
	for s in range(2):
		var base_pt := root + Vector2(dir * (float(s) * 28.0 + 12.0), 24.0 + float(s) * 34.0)
		var p1 := base_pt + Vector2(dir * 22.0, 50.0 * scale_mul)
		var p2 := p1 + Vector2(dir * (60.0 - float(s) * 20.0) + sin(phase + float(s)) * 8.0, 78.0 * scale_mul)
		var p3 := p2 + Vector2(dir * (84.0 - float(s) * 14.0) + sin(phase + 0.8 + float(s)) * 10.0, 64.0 * scale_mul)
		canvas.draw_line(base_pt, p1, c_stalk, 6.0 - float(s) * 1.5, true)
		canvas.draw_line(p1, p2, c_stalk, 5.2 - float(s) * 1.5, true)
		canvas.draw_line(p2, p3, c_stalk, 3.7 - float(s) * 1.0, true)
		canvas.draw_line(base_pt + Vector2(2.0, 0.0), p1 + Vector2(2.0, 0.0), c_edge, 1.0, true)
		canvas.draw_line(p1, Vector2(p3.x, p3.y), Color(0.025, 0.10, 0.13, 0.0), 1.0)
		var tips: Array[Vector2] = [p1, p2, p3, p2 + Vector2(dir * 46.0, -22.0)]
		for ti in range(tips.size()):
			var base_tip: Vector2 = tips[ti]
			for li in range(4):
				var angle := dir * (PI * 0.5) + dir * (-0.92 + float(li) * 0.46 + ti * 0.12) + sin(phase + float(ti + li) * 1.3) * 0.08
				var length := (float(reach) * 0.34) * (0.68 + 0.25 * sin(float(li) * 1.9 + float(ti)))
				var start := base_tip + Vector2(dir * float(li - 1) * 5.0, -4.0 + float(li) * 3.0)
				_draw_leaf(canvas, start, length * scale_mul, angle, c_leaf)
				_draw_leaf(canvas, start + Vector2(dir * 3.0, -5.0), length * scale_mul * 0.56, angle + dir * 0.27, Color(0.07, 0.23, 0.24, 0.72))


func _draw_leaf(canvas: CanvasItem, origin: Vector2, length: float, angle: float, color: Color) -> void:
	var dir := Vector2(cos(angle), sin(angle))
	var side := Vector2(-dir.y, dir.x)
	var tip := origin + dir * length
	var mid := origin + dir * (length * 0.42)
	var bend := side * (length * 0.10)
	canvas.draw_colored_polygon(PackedVector2Array([origin, mid + bend + side * length * 0.14, tip, mid + bend - side * length * 0.12]), color)
	canvas.draw_line(origin, tip, Color(color.r * 1.4, color.g * 1.4, color.b * 1.4, color.a * 0.34), 0.8, true)


func _draw_ember_foreground(canvas: CanvasItem, view_rect: Rect2) -> void:
	# A handful of larger red maple leaves spin through the foreground margins.
	# reduce_motion drops the spinning near-camera leaves entirely.
	for leaf: Dictionary in _leaves:
		if SettingsManager.reduce_motion or not bool(leaf["front"]):
			continue
		var pos := _norm_to_world(view_rect, float(leaf["x"]), float(leaf["y"]))
		# Avoid the dead-centre combat corridor for most of each leaf's fall.
		if leaf["x"] > 0.34 and leaf["x"] < 0.68:
			pos.x += (0.32 if leaf["x"] < 0.51 else -0.32) * 0.22 * view_rect.size.x
		var size: float = float(leaf["size"])
		var tint: float = float(leaf["tint"])
		var color := Color("ff6b28").lerp(Color("b6221e"), tint)
		color.a = 0.86
		_draw_maple_leaf(canvas, pos, size, float(leaf["rot"]), color, float(leaf["phase"]))
	# Full-screen bake-heat wash is negligible for readability but sells the fire.
	canvas.draw_texture_rect(GLOW, Rect2(view_rect.position.x - 200.0, view_rect.end.y - 250.0, 470.0, 280.0), false, Color(1.0, 0.29, 0.055, 0.09 + 0.035 * sin(_time * 1.6)))
	canvas.draw_texture_rect(GLOW, Rect2(view_rect.end.x - 270.0, view_rect.end.y - 260.0, 470.0, 290.0), false, Color(1.0, 0.29, 0.055, 0.085 + 0.035 * sin(_time * 1.32 + 1.4)))
	# Close embers (only edge-biased) for depth.
	for i in range(10):
		var nx := 0.07 + 0.86 * fposmod(float(i) * 0.419 + 0.07 + 0.022 * sin(_time * 0.41 + i), 1.0)
		if nx > 0.34 and nx < 0.67:
			nx = 0.12 + fposmod(nx * 1.71, 0.22) if i % 2 == 0 else 0.77 + fposmod(nx * 1.39, 0.19)
		var ny := 0.58 + 0.42 * fposmod(float(i) * 0.267 + _time * (0.036 + float(i % 3) * 0.009), 1.0)
		var pos := _norm_to_world(view_rect, nx, ny)
		var flick := 0.45 + 0.55 * sin(_time * (3.1 + float(i) * 0.31) + float(i) * 1.8)
		flick = 0.35 + 0.65 * absf(flick)
		canvas.draw_texture_rect(GLOW, Rect2(pos - Vector2(22.0, 22.0), Vector2(44.0, 44.0)), false, Color(1.0, 0.42, 0.10, 0.18 * flick))
		canvas.draw_circle(pos.round(), 1.6 + 1.3 * flick, Color(1.0, 0.67, 0.30, 0.70 + 0.25 * flick))


func _draw_maple_leaf(canvas: CanvasItem, pos: Vector2, size: float, rot: float, color: Color, phase: float) -> void:
	# Five-lobed silhouette; flipping uses the leaf's spin phase to suggest tumbling in air.
	var pts := PackedVector2Array()
	var radii: Array[float] = [0.36, 0.92, 0.44, 0.82, 0.42, 1.0, 0.16, 0.86, 0.42, 0.62, 0.27, 0.30, 0.15, 0.14, 0.11]
	var angles_deg: Array[float] = [-158.0, -134.0, -110.0, -78.0, -46.0, -14.0, 28.0, 64.0, 104.0, 132.0, 160.0, 198.0, 246.0, 272.0, 304.0]
	var flip := 0.42 + 0.58 * absf(cos(phase))
	for i in range(radii.size()):
		var ang := deg_to_rad(angles_deg[i]) + rot
		var r := radii[i] * size
		pts.append(pos + Vector2(cos(ang) * r * flip, sin(ang) * r))
	canvas.draw_colored_polygon(pts, color)
	# Midrib and side veins.
	canvas.draw_line(pos, pos + Vector2(cos(rot - 0.46) * size * flip, sin(rot - 0.46) * size), Color(1.0, 0.63, 0.32, 0.42), maxf(1.0, size * 0.055), true)
	var stem_end := pos + Vector2(cos(rot + 0.52) * size * flip, sin(rot + 0.52) * size)
	canvas.draw_line(pos, stem_end, Color(0.22, 0.08, 0.06, 0.82), maxf(1.0, size * 0.085), true)


func _draw_storm_foreground(canvas: CanvasItem, view_rect: Rect2) -> void:
	if not SettingsManager.reduce_motion:
		_draw_rain(canvas, view_rect, true)
	# Lightning turns near raindrops silver and briefly rim-lights the frame corners.
	var gate := _flash_gate()
	if _flash > 0.015:
		canvas.draw_rect(view_rect, Color(0.50, 0.72, 1.0, 0.055 * _flash * gate))
		canvas.draw_texture_rect(GLOW, Rect2(view_rect.position.x - 210.0, view_rect.position.y - 190.0, 560.0, 460.0), false, Color(0.53, 0.78, 1.0, 0.20 * _flash * (0.35 + 0.65 * gate)))
		canvas.draw_texture_rect(GLOW, Rect2(view_rect.end.x - 350.0, view_rect.position.y - 210.0, 580.0, 480.0), false, Color(0.53, 0.78, 1.0, 0.16 * _flash * (0.35 + 0.65 * gate)))
	else:
		# Rolling low rain bloom, just enough to add foreground depth.
		var drift := 0.5 + 0.5 * sin(_time * 0.42)
		canvas.draw_texture_rect(GLOW, Rect2(view_rect.position.x - 230.0, view_rect.end.y - 190.0, 540.0, 240.0), false, Color(0.30, 0.48, 0.67, 0.065 + 0.025 * drift))
		canvas.draw_texture_rect(GLOW, Rect2(view_rect.end.x - 330.0, view_rect.end.y - 200.0, 550.0, 260.0), false, Color(0.30, 0.48, 0.67, 0.06 + 0.02 * (1.0 - drift)))
