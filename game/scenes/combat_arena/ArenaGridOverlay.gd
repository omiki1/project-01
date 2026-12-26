class_name ArenaGridOverlay
extends Node2D

const PIXELS_PER_METER := 64.0
const ARENA_HALF_WIDTH := 768.0
const FLOOR_Y := 560.0
const CEILING_Y := -340.0
const PLATFORM_Y := FLOOR_Y - 118.0
const PLATFORM_WIDTH := 210.0
const PLATFORM_XS: Array[float] = [-340.0, 340.0]

const LAKE := preload("res://assets/arena/moonlake.png")
const PAVILION := preload("res://assets/arena/pavilion.png")
const DECK := preload("res://assets/arena/deck.png")
const LANTERN := preload("res://assets/arena/lantern.png")
const GLOW := preload("res://assets/arena/glow.tres")
const LAKE_SHADER := preload("res://assets/shaders/moonlake.gdshader")
const BATTLEFIELD_SKY_SHADER := preload("res://assets/shaders/battlefield_sky.gdshader")


class PlatformLayer:
	extends Node2D
	var owner_grid: ArenaGridOverlay
	func _draw() -> void:
		if owner_grid != null:
			owner_grid._draw_platforms_layer(self)


class ForegroundFramingLayer:
	extends Node2D
	var owner_grid: ArenaGridOverlay
	func _draw() -> void:
		if owner_grid != null:
			owner_grid._draw_foreground_framing(self)


var player_ref: Node2D
var enemy_container_ref: Node
var camera_ref: Camera2D

# Dynamic room layout properties (default to classic R1 arena for 100% compatibility)
var current_half_width: float = ARENA_HALF_WIDTH
var current_platforms: Array[Dictionary] = [
	{"x": -340.0, "y": PLATFORM_Y, "width": PLATFORM_WIDTH, "tier": 1},
	{"x": 340.0, "y": PLATFORM_Y, "width": PLATFORM_WIDTH, "tier": 1},
]
var has_bridge_gap: bool = false
var gap_start_x: float = -80.0
var gap_end_x: float = 80.0
var biome_tint: Color = Color.WHITE
var has_bamboo_mid: bool = false
var has_fg_eaves: bool = false
var has_torii_landmark: bool = false
var _biome_crimson_mood: float = 0.0
## Wave 5「描月」: 0 = no eclipse, 1 = full eclipse-cleared moon disc (CombatArena-driven).
var moon_eclipse_amount: float = 0.0

var _lake := Sprite2D.new()
var _platform_layer := PlatformLayer.new()
var _fg_layer := ForegroundFramingLayer.new()
var _sky_layer: CanvasLayer = null
var _sky_rect: TextureRect = null
var _sky_material: ShaderMaterial = null
var map_backdrop: ArenaMapBackdrop = null
var _bamboo_tex: Texture2D = null
var _torii_tex: Texture2D = null
var _eaves_tex: Texture2D = null
var _time := 0.0
var _view_x := 0.0
var _view_y := 358.0
var _motes: Array[Vector4] = []


func _ready() -> void:
	z_index = -10
	texture_filter = TEXTURE_FILTER_NEAREST
	_lake.texture = LAKE
	_lake.centered = false
	_lake.show_behind_parent = true
	var water := ShaderMaterial.new()
	water.shader = LAKE_SHADER
	_lake.material = water
	add_child(_lake)

	_platform_layer.owner_grid = self
	_platform_layer.z_as_relative = false
	_platform_layer.z_index = DepthPlane.PLATFORM_Z_INDEX
	_platform_layer.texture_filter = TEXTURE_FILTER_NEAREST
	add_child(_platform_layer)

	_fg_layer.owner_grid = self
	_fg_layer.z_as_relative = false
	_fg_layer.z_index = DepthPlane.FG_LAYER_Z_INDEX
	_fg_layer.texture_filter = TEXTURE_FILTER_NEAREST
	add_child(_fg_layer)

	# Screen-space painted sky + weather shader for selectable dynamic maps.
	_sky_layer = CanvasLayer.new()
	_sky_layer.name = "BattlefieldSky"
	_sky_layer.layer = -2
	add_child(_sky_layer)
	_sky_rect = TextureRect.new()
	_sky_rect.name = "SkyArt"
	_sky_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_sky_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_sky_rect.stretch_mode = TextureRect.STRETCH_SCALE
	_sky_rect.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	_sky_material = ShaderMaterial.new()
	_sky_material.shader = BATTLEFIELD_SKY_SHADER
	_sky_rect.material = _sky_material
	_sky_layer.add_child(_sky_rect)
	_sky_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sky_layer.visible = false

	map_backdrop = ArenaMapBackdrop.new()
	map_backdrop.name = "MapBackdrop"
	map_backdrop.owner_grid = self
	add_child(map_backdrop)

	_bamboo_tex = _load_optional_tex("res://assets/arena/bamboo_mid.png")
	_torii_tex = _load_optional_tex("res://assets/arena/torii_landmark.png")
	_eaves_tex = _load_optional_tex("res://assets/arena/eaves_fg.png")

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	for i in range(60):
		# Origin, drift speed and depth. Keep visual randomness out of combat RNG.
		_motes.append(Vector4(rng.randf_range(-1080, 1080), rng.randf_range(-480, FLOOR_Y),
			rng.randf_range(14, 45), rng.randf_range(0.4, 1.0)))
	_sync_battlefield_rendering()


func _load_optional_tex(path: String) -> Texture2D:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			return res as Texture2D
	return null


func apply_room_visuals(room: CombatRoomData) -> void:
	if room == null:
		reset_to_default_arena()
		return
	current_half_width = room.half_width
	current_platforms = room.platforms.duplicate(true)
	has_bridge_gap = room.has_bridge_gap
	gap_start_x = room.gap_start_x
	gap_end_x = room.gap_end_x
	biome_tint = room.biome_tint
	has_bamboo_mid = room.has_bamboo_mid
	has_fg_eaves = room.has_fg_eaves
	has_torii_landmark = room.has_torii_landmark
	_biome_crimson_mood = 0.92 if room.is_boss_room else 0.0
	_sync_battlefield_rendering()


func reset_to_default_arena() -> void:
	current_half_width = ARENA_HALF_WIDTH
	current_platforms = [
		{"x": -340.0, "y": PLATFORM_Y, "width": PLATFORM_WIDTH, "tier": 1},
		{"x": 340.0, "y": PLATFORM_Y, "width": PLATFORM_WIDTH, "tier": 1},
	]
	has_bridge_gap = false
	biome_tint = Color.WHITE
	has_bamboo_mid = false
	has_fg_eaves = false
	has_torii_landmark = false
	_biome_crimson_mood = 0.0
	_sync_battlefield_rendering()


func refresh_battlefield_map() -> void:
	## Re-applies the selected environment without touching room geometry, combat
	## state or progression. Safe to call mid-room, e.g. from the Pause map tab.
	_sync_battlefield_rendering()


func _sync_battlefield_rendering() -> void:
	if map_backdrop == null or _sky_layer == null:
		return
	# Ensure persisted selection is consulted even when this overlay is built
	# directly in a headless test before any menu opens.
	var map_id := ArenaMapLibrary.get_selected_id()
	var custom := ArenaMapLibrary.uses_custom_backdrop(map_id)
	_sky_layer.visible = custom
	_lake.visible = not custom
	_lake.modulate = biome_tint
	if _lake.material is ShaderMaterial:
		(_lake.material as ShaderMaterial).set_shader_parameter("crimson_mood", _biome_crimson_mood if not custom else 0.0)
	map_backdrop.configure(map_id, _sky_rect, _sky_material)
	queue_redraw()
	_platform_layer.queue_redraw()
	_fg_layer.queue_redraw()


func _process(delta: float) -> void:
	_time += delta
	sync_camera()


func sync_camera() -> void:
	if camera_ref != null:
		var center := camera_ref.get_screen_center_position()
		_view_x = center.x
		_view_y = center.y
		var view := get_viewport_rect().size
		var width := view.x + maxf(170.0, (view.x - current_half_width * 2.0) * 0.18 + 64.0)
		var scale_factor := width / LAKE.get_width()
		_lake.scale = Vector2(scale_factor, 1.5 * scale_factor)
		var top := center.y - view.y * 0.5
		_lake.position = Vector2(center.x * 0.82 - width * 0.5, minf(top, top * 0.77 - 38.0)).round()
	if map_backdrop != null:
		map_backdrop.set_view(_view_x, _view_y)
	queue_redraw()
	_platform_layer.queue_redraw()
	_fg_layer.queue_redraw()


## Wave 5「描月」full-moon disc. Drawn before the custom-backdrop early-out so the
## eclipse stays visible even when a custom map hides the lake surface.
func _draw_moon_eclipse() -> void:
	var amount := clampf(moon_eclipse_amount, 0.0, 1.0)
	if amount <= 0.001:
		return
	var deck_top := FLOOR_Y + DepthPlane.MIN_Z
	var cx := _view_x * 0.82 + 430.0
	var cy := deck_top - 430.0
	var r := 62.0
	var center := Vector2(cx, cy)
	draw_texture_rect(GLOW, Rect2(cx - r * 2.2, cy - r * 2.2, r * 4.4, r * 4.4), false, Color(1.0, 0.52, 0.54, 0.30 * amount))
	draw_circle(center, r, Color(1.0, 0.93, 0.86, 0.94 * amount))
	var shadow_x := lerpf(r * 0.85, r * 2.5, amount)
	draw_circle(center + Vector2(shadow_x, -r * 0.12), r * 0.94, Color(0.06, 0.045, 0.11, 0.96 * amount))
	draw_arc(center, r, 0.0, TAU, 48, Color(1.0, 0.68, 0.62, 0.85 * amount), 3.0)
	# Faint crater shading left visible on the cleared disc.
	draw_circle(center + Vector2(-r * 0.30, -r * 0.18), r * 0.16, Color(0.92, 0.80, 0.72, 0.35 * amount))
	draw_circle(center + Vector2(r * 0.12, r * 0.28), r * 0.11, Color(0.92, 0.80, 0.72, 0.30 * amount))


func _draw() -> void:
	_draw_moon_eclipse()
	if map_backdrop != null and map_backdrop.visible:
		return
	var deck_top := FLOOR_Y + DepthPlane.MIN_Z
	var base_top := deck_top + 12.0
	var chasm_bottom := FLOOR_Y + DepthPlane.MAX_Z + 20.0

	# Distant landmark silhouette (Torii + 5-story pagoda on left-center ridge, clear of right bg pagoda!)
	if has_torii_landmark and _torii_tex != null:
		var lx := _view_x * 0.82 - 420.0
		var ly := deck_top - 278.0
		draw_texture_rect(_torii_tex, Rect2(lx, ly, 348.0, 290.0), false, biome_tint * Color(0.92, 0.92, 0.98, 0.86))
		# Soft moonlit mist bank grounding the distant Torii & Pagoda bases along the lake waterline
		draw_texture_rect(GLOW, Rect2(lx - 48.0, deck_top - 42.0, 444.0, 74.0), false, Color(0.64, 0.84, 1.0, 0.34) * biome_tint)

	# Midground swaying bamboo parallax for bamboo courtyard & broken bridge corridor
	if has_bamboo_mid and _bamboo_tex != null:
		var sway := sin(_time * 1.1) * 5.0
		for i in range(-3, 4):
			var bx := float(i) * 460.0 + roundf(_view_x * 0.45) + sway
			draw_texture_rect(_bamboo_tex, Rect2(bx - 256.0, deck_top - 426.0, 512.0, 440.0), false, biome_tint * Color(0.88, 0.94, 0.96, 0.78))

	# The shrine recedes more slowly than the playable ledges.
	for side in [-1, 1]:
		_draw_pavilion(side)

	# Drifting lake mist ribbons
	for i in range(5):
		var x := wrapf(410.0 * i - _time * 13.0 + _view_x * 0.34, -1080.0, 1080.0)
		var y := deck_top - 42.0 + 16.0 * sin(_time * 0.31 + i)
		draw_texture_rect(GLOW, Rect2(x - 360.0, y - 48.0, 720.0, 96.0), false, Color("b0deff37") * biome_tint)

	# Main playable deck (with optional broken bridge misty chasm for C1 corridor!)
	if has_bridge_gap:
		# Keep the open gap transparent down to the animated moonlit lake below — NO opaque charcoal box!
		draw_rect(Rect2(-2400.0, base_top, 2400.0 + gap_start_x, 520.0), Color("05091a"))
		draw_rect(Rect2(gap_end_x, base_top, 2400.0 - gap_end_x, 520.0), Color("05091a"))
		# Soft moonlit mist ribbons hovering over the exposed water gap
		draw_texture_rect(GLOW, Rect2(gap_start_x - 42.0, deck_top + 8.0, (gap_end_x - gap_start_x) + 84.0, 124.0), false, Color(0.62, 0.84, 1.0, 0.36 + 0.08 * sin(_time * 2.4)))
		draw_texture_rect(GLOW, Rect2(gap_start_x - 24.0, FLOOR_Y + 34.0, (gap_end_x - gap_start_x) + 48.0, 110.0), false, Color(0.45, 0.72, 0.96, 0.24))
		_draw_deck_span(-current_half_width - 120.0, gap_start_x)
		_draw_deck_span(gap_end_x, current_half_width + 120.0)
		_draw_depth_deck_framing(-current_half_width - 120.0, gap_start_x)
		_draw_depth_deck_framing(gap_end_x, current_half_width + 120.0)
		_draw_chasm_edges(gap_start_x, gap_end_x, deck_top, chasm_bottom)
	else:
		draw_rect(Rect2(-2400.0, base_top, 4800.0, 520.0), Color("05091a"))
		_draw_deck_span(-2400.0, 2400.0)
		_draw_depth_deck_framing(-2400.0, 2400.0)

	# Lacquered end posts framing current room boundaries across full 2.5D deck depth
	var post_base_y := FLOOR_Y + DepthPlane.MAX_Z + 4.0
	for side in [-1, 1]:
		draw_set_transform(Vector2(current_half_width * float(side), post_base_y), 0, Vector2(float(side), 1))
		for j in range(10):
			draw_texture_rect_region(PAVILION, Rect2(0, -115 * (j + 1), 30, 115), Rect2(18, 221, 30, 115), biome_tint)
		draw_texture_rect_region(PAVILION, Rect2(-2, -78, 36, 78), Rect2(16, 380, 36, 78), biome_tint)
		draw_set_transform(Vector2.ZERO)

	_draw_motes()
	if CombatDirector.show_hitboxes:
		_draw_rulers()
	_draw_actor_shadows(self, false)


func _draw_deck_span(x_min: float, x_max: float) -> void:
	var deck_top := FLOOR_Y + DepthPlane.MIN_Z
	var cursor := x_min
	var deck_w := float(DECK.get_width())
	var deck_h := float(DECK.get_height())
	while cursor < x_max:
		var seg_w := minf(deck_w, x_max - cursor)
		draw_texture_rect_region(DECK, Rect2(cursor, deck_top, seg_w, deck_h), Rect2(0.0, 0.0, seg_w, deck_h), biome_tint)
		cursor += seg_w


func _draw_depth_deck_framing(x_min: float, x_max: float) -> void:
	var w := x_max - x_min
	if w <= 0.0:
		return
	var back_y := FLOOR_Y + DepthPlane.MIN_Z
	var front_y := FLOOR_Y + DepthPlane.MAX_Z + 4.0
	# Back edge curb: subtle dark shadow edge + faint moonlit highlight
	draw_rect(Rect2(x_min, back_y - 1.0, w, 3.0), Color(0.03, 0.05, 0.11, 0.74) * biome_tint)
	draw_rect(Rect2(x_min, back_y + 2.0, w, 1.5), Color(0.68, 0.84, 1.0, 0.24) * biome_tint)
	# Subtle center lane plank seam at FLOOR_Y
	draw_rect(Rect2(x_min, FLOOR_Y - 0.5, w, 1.0), Color(0.03, 0.05, 0.12, 0.14))
	draw_rect(Rect2(x_min, FLOOR_Y + 0.5, w, 1.0), Color(0.70, 0.86, 1.0, 0.11) * biome_tint)
	# Front edge deck bevel: rim catchlight + crisp dark timber drop-off
	draw_rect(Rect2(x_min, front_y - 1.5, w, 1.5), Color(0.70, 0.86, 1.0, 0.22) * biome_tint)
	draw_rect(Rect2(x_min, front_y, w, 3.0), Color(0.03, 0.04, 0.10, 0.86))


func _draw_chasm_edges(gap_s: float, gap_e: float, chasm_top: float, chasm_bottom: float) -> void:
	var deck_front := FLOOR_Y + DepthPlane.MAX_Z + 4.0
	var piling_h := (chasm_bottom - deck_front) + 120.0
	var plank_tips: Array[float] = [18.0, 9.0, 26.0, 12.0, 22.0, 7.0, 25.0, 14.0]
	var plank_h := (deck_front - chasm_top) / float(plank_tips.size())
	for edge_x: float in [gap_s, gap_e]:
		var inward := -1.0 if is_equal_approx(edge_x, gap_s) else 1.0
		# Under-deck charred bridge piling descending below the broken deck front lip
		var px := edge_x + (inward * 18.0 if inward < 0.0 else 0.0)
		draw_rect(Rect2(px, deck_front - 4.0, 18.0, piling_h), Color("111728"))
		draw_rect(Rect2(edge_x + (inward * 15.0 if inward < 0.0 else 1.0), deck_front - 4.0, 5.0, piling_h), Color("2c3c5c"))
		draw_rect(Rect2(edge_x + (inward * 18.0 if inward < 0.0 else 0.0), deck_front - 4.0, 1.5, piling_h), Color(0.56, 0.72, 0.92, 0.32))
		# Textured snapped wooden plank ends seamlessly extending out from the Moonlake deck
		for i in range(plank_tips.size()):
			var py0 := chasm_top + float(i) * plank_h
			var py1 := py0 + plank_h - 1.5
			var jut := plank_tips[i]
			var uv_y := clampf(py0 - chasm_top, 0.0, 124.0)
			var uv_x := 220.0 + float(i % 4) * 58.0
			var strip_x := edge_x - 3.0 if inward < 0.0 else edge_x - jut
			var strip_w := jut + 3.0
			draw_texture_rect_region(DECK, Rect2(strip_x, py0, strip_w, plank_h - 1.5), Rect2(uv_x, uv_y, strip_w, plank_h - 1.5), biome_tint)
			var tip_x := edge_x - inward * jut
			var bevel := PackedVector2Array([
				Vector2(tip_x + inward * 4.0, py0),
				Vector2(tip_x - inward * 4.0, py0 + 2.5),
				Vector2(tip_x, (py0 + py1) * 0.5),
				Vector2(tip_x - inward * 3.0, py1 - 1.5),
				Vector2(tip_x + inward * 4.0, py1),
			])
			draw_colored_polygon(bevel, Color("141d34") * biome_tint)
			draw_line(Vector2(edge_x, py0), Vector2(tip_x, py0), Color(0.58, 0.76, 0.96, 0.30) * biome_tint, 1.0)
			draw_line(Vector2(edge_x, py1), Vector2(tip_x, py1), Color("090e1c"), 1.2)
			draw_polyline(bevel, Color("090e1c"), 1.2, false)


func _draw_platforms_layer(canvas: Node2D) -> void:
	if map_backdrop != null and map_backdrop.visible:
		map_backdrop.draw_platforms_layer(canvas)
		return
	for plat: Dictionary in current_platforms:
		_draw_platform(canvas, float(plat.get("x", 0.0)), float(plat.get("y", PLATFORM_Y)), float(plat.get("width", PLATFORM_WIDTH)), int(plat.get("tier", 1)))
	_draw_actor_shadows(canvas, true)


func _draw_foreground_framing(canvas: Node2D) -> void:
	if map_backdrop != null and map_backdrop.visible:
		map_backdrop.draw_foreground(canvas)
		return
	if not has_fg_eaves or _eaves_tex == null or camera_ref == null:
		return
	var view := get_viewport_rect().size
	var half_v := view * 0.5
	var top_y := _view_y - half_v.y - 8.0
	var left_x := _view_x - half_v.x - 10.0 + (_view_x * 0.08)
	var right_x := _view_x + half_v.x + 10.0 + (_view_x * 0.08)
	# Subtle dark-ink architectural framing eaves at extreme top-left and top-right corners only
	canvas.draw_texture_rect(_eaves_tex, Rect2(left_x, top_y, 260.0, 175.0), false, Color(1, 1, 1, 0.78))
	canvas.draw_set_transform(Vector2(right_x, top_y), 0.0, Vector2(-1.0, 1.0))
	canvas.draw_texture_rect(_eaves_tex, Rect2(0.0, 0.0, 260.0, 175.0), false, Color(1, 1, 1, 0.78))
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_pavilion(side: int) -> void:
	var offset_x := maxf(540.0, current_half_width - 122.0) * float(side) + roundf(_view_x * 0.44)
	draw_set_transform(Vector2(offset_x, FLOOR_Y + DepthPlane.MIN_Z + 12.0), 0, Vector2(-side, 1))
	draw_texture(PAVILION, Vector2(-36, -458), Color("d3c8cf") * biome_tint)
	var flicker := 0.34 + sin(_time * 4.1 + side) * 0.04
	draw_texture_rect(GLOW, Rect2(88, -400, 150, 150), false, Color(1.0, 0.44, 0.09, flicker))
	draw_texture_rect(GLOW, Rect2(-26, -327, 112, 112), false, Color("fc631f53"))
	draw_set_transform(Vector2.ZERO)


func _draw_platform(canvas: CanvasItem, cx: float, py: float, width: float, tier: int) -> void:
	canvas.draw_set_transform(Vector2(cx, py))
	var half := width * 0.5
	if tier <= 1:
		var leg_h := (FLOOR_Y + DepthPlane.PLATFORM_Z_MIN + 4.0) - py
		var post_span := minf(64.0, half - 32.0)
		for side in [-1, 1]:
			var x: float = float(side) * post_span
			var brace_y := minf(52.0, maxf(26.0, leg_h - 14.0))
			canvas.draw_line(Vector2(x, brace_y), Vector2(x + side * 28, 20.0), Color("231929"), 9)
			canvas.draw_line(Vector2(x, brace_y), Vector2(x + side * 28, 20.0), Color("66313a"), 3)
			var shaft_h := maxf(12.0, leg_h - 26.0)
			canvas.draw_texture_rect_region(DECK, Rect2(x - 9, 20, 18, shaft_h), Rect2(440, 240, 20, 180), biome_tint)
			canvas.draw_rect(Rect2(x - 9, 20, 2.0, shaft_h), Color(0.56, 0.72, 0.92, 0.24) * biome_tint)
			canvas.draw_rect(Rect2(x + 7, 20, 2.0, shaft_h), Color(0.03, 0.04, 0.10, 0.72))
			canvas.draw_rect(Rect2(x - 14, leg_h - 2.0, 28, 5), Color(0.02, 0.03, 0.08, 0.55))
			canvas.draw_rect(Rect2(x - 11, leg_h - 16.0, 22, 16), Color("15192a"))
			canvas.draw_rect(Rect2(x - 11, leg_h - 16.0, 22, 2), Color("947153"))
	else:
		# L2 Hanging Rafter suspended cleanly all the way above viewport top (y < 0, never terminates in mid-sky!)
		for side in [-1, 1]:
			var sx := float(side) * (half - 24.0)
			canvas.draw_line(Vector2(sx, -560.0), Vector2(sx, -12.0), Color("161a2a"), 5.0)
			canvas.draw_line(Vector2(sx, -560.0), Vector2(sx, -12.0), Color("746276"), 1.6)
	# 2.5D top wooden balcony deck aligned with [PLATFORM_Z_MIN=-14 .. PLATFORM_Z_MAX=+10]
	var sample_w := minf(width, 260.0)
	canvas.draw_texture_rect_region(DECK, Rect2(-half, -14.0, width, 24.0), Rect2(345, 42, sample_w, 48), biome_tint)
	canvas.draw_rect(Rect2(-half, -14.0, width, 2.0), Color(0.04, 0.06, 0.14, 0.72))
	canvas.draw_rect(Rect2(-half, -12.0, width, 1.0), Color(0.72, 0.86, 1.0, 0.28) * biome_tint)
	canvas.draw_rect(Rect2(-half, -2.0, width, 1.0), Color(0.03, 0.05, 0.12, 0.16))
	canvas.draw_rect(Rect2(-half, 8.5, width, 1.5), Color("bfddff") * Color(1.0, 1.0, 1.0, 0.72))
	# Dark timber fascia underneath (py + 10 .. py + 24)
	canvas.draw_texture_rect_region(DECK, Rect2(-half, 10.0, width, 14.0), Rect2(345, 150, sample_w, 26), biome_tint * Color(0.78, 0.80, 0.88, 1.0))
	canvas.draw_rect(Rect2(-half, 10.0, width, 2.0), Color("0d0b1a"))
	canvas.draw_rect(Rect2(-half + 4.0, 21.5, width - 8.0, 2.5), Color("110e20"))
	# Small pendant light marks pass-through ledge affordance
	var lamp_side := -signf(cx) if absf(cx) > 10.0 else 1.0
	var hook := Vector2(lamp_side * (half - 13.0), 23.0)
	var lamp := hook + Vector2(3.0 * sin(_time * 1.7 + cx), 21.0)
	canvas.draw_line(hook, lamp, Color("351923"), 2)
	canvas.draw_texture_rect_region(LANTERN, Rect2(lamp.round() - Vector2(11, 10), Vector2(22, 20)), Rect2(12, 22, 22, 20))
	canvas.draw_texture_rect(GLOW, Rect2(lamp - Vector2(40, 40), Vector2(80, 80)), false, Color("ff762756"))
	canvas.draw_set_transform(Vector2.ZERO)


func _draw_motes() -> void:
	for i in range(_motes.size()):
		var mote := _motes[i]
		var t := _time * mote.z
		var phase := i + _time * 1.7
		var x := wrapf(mote.x - t + 21.0 * sin(phase) + _view_x * (1.0 - mote.w), -1080.0, 1080.0)
		if i % 2 == 0:
			var y := wrapf(mote.y + t * 0.64 + 7.0 * cos(phase), -480.0, FLOOR_Y)
			draw_set_transform(Vector2(x, y), phase * 0.8, Vector2(mote.w, mote.w * (0.65 + 0.35 * sin(phase))))
			draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(-1,-2), Vector2(2,-5),
				Vector2(2,-2), Vector2(7,0), Vector2(1,2), Vector2(-2,5), Vector2(-2,2)]), Color("d33339cf"))
			draw_set_transform(Vector2.ZERO)
		else:
			var y := wrapf(mote.y - t * 0.36, 160.0, FLOOR_Y)
			var pulse := 0.45 + 0.4 * sin(phase)
			draw_texture_rect(GLOW, Rect2(x - 6, y - 6, 12, 12), false, Color(1, 0.55, 0.18, pulse))
			draw_circle(Vector2(x, y), 1.5 * mote.w, Color(1, 0.87, 0.52, pulse))


func _shadow_radius_for_actor(actor: Node2D) -> float:
	if actor is EnemyController:
		var enemy := actor as EnemyController
		if not (enemy is ChapterBoss) and enemy.archetype == EnemyController.Archetype.ARMORED_GUARD:
			return 40.0
		return 36.0
	return 34.0


func _draw_actor_shadows(canvas: CanvasItem, only_platform_top: bool) -> void:
	if is_instance_valid(player_ref):
		_draw_ground_shadow(canvas, player_ref, 34.0, only_platform_top)
	if is_instance_valid(enemy_container_ref):
		for actor in enemy_container_ref.get_children():
			if actor is Node2D:
				var actor_node := actor as Node2D
				_draw_ground_shadow(canvas, actor_node, _shadow_radius_for_actor(actor_node), only_platform_top)


func _draw_ground_shadow(canvas: CanvasItem, actor: Node2D, radius: float, only_platform_top: bool) -> void:
	if not is_instance_valid(actor):
		return
	if actor is EnemyController and (actor as EnemyController).state == EnemyController.State.DEAD:
		return
	var x := actor.global_position.x
	var z := DepthPlane.get_depth_z(actor)
	var plane_y := DepthPlane.get_plane_y(actor)
	if has_bridge_gap and x > gap_start_x + 8.0 and x < gap_end_x - 8.0 and plane_y >= FLOOR_Y - 12.0:
		return
	var surface := FLOOR_Y
	if DepthPlane.is_in_platform_z(z):
		for plat: Dictionary in current_platforms:
			var px: float = float(plat.get("x", 0.0))
			var py: float = float(plat.get("y", PLATFORM_Y))
			var hw: float = float(plat.get("width", PLATFORM_WIDTH)) * 0.5
			if plane_y <= py + 6.0 and absf(x - px) <= hw:
				surface = minf(surface, py)
	var is_on_platform := surface < FLOOR_Y - 1.0
	if is_on_platform != only_platform_top:
		return
	if not is_on_platform and has_bridge_gap and x > gap_start_x + 8.0 and x < gap_end_x - 8.0:
		return
	var scale_factor := clampf(1.0 - (surface - plane_y) / 380.0, 0.36, 1.0)
	var alpha := clampf(0.46 + 0.50 * scale_factor, 0.46, 0.96)
	var center := Vector2(x, surface + z + 2.0)
	var ink_ring_scale: float = 1.0
	if actor is PlayerController:
		ink_ring_scale = (actor as PlayerController).get_ink_ring_scale()
	var extent := Vector2(radius * 1.48, 10.5 * ink_ring_scale) * scale_factor
	canvas.draw_texture_rect(GLOW, Rect2(center - extent, extent * 2.0), false, Color(0.01, 0.01, 0.06, alpha))
	var core := Vector2(radius * 0.82, 5.2 * ink_ring_scale) * scale_factor
	canvas.draw_texture_rect(GLOW, Rect2(center - core, core * 2.0), false, Color(0.0, 0.0, 0.03, alpha * 0.72))


func _draw_rulers() -> void:
	var back_y := FLOOR_Y + DepthPlane.MIN_Z
	var front_y := FLOOR_Y + DepthPlane.MAX_Z
	for meter in range(-14, 15):
		var x := meter * PIXELS_PER_METER
		if absf(x) <= current_half_width:
			draw_line(Vector2(x, FLOOR_Y), Vector2(x, FLOOR_Y + (16 if meter % 2 == 0 else 9)), Color("5c759c90"), 1.5)
	for meter in range(1, 7):
		var y := FLOOR_Y - meter * PIXELS_PER_METER
		draw_line(Vector2(-current_half_width, y), Vector2(current_half_width, y), Color("4c689640"), 1.0)
	draw_line(Vector2(-current_half_width, back_y), Vector2(current_half_width, back_y), Color("66d4ff78"), 1.5)
	draw_line(Vector2(-current_half_width, front_y), Vector2(current_half_width, front_y), Color("66d4ff78"), 1.5)
	draw_line(Vector2(-current_half_width, FLOOR_Y), Vector2(current_half_width, FLOOR_Y), Color("70bfffcc"), 2.0)
	for side in [-1, 1]:
		draw_line(Vector2(current_half_width * float(side), CEILING_Y), Vector2(current_half_width * float(side), front_y + 12.0), Color("f56a62cc"), 2.5)
