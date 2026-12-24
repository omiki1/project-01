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

var _lake := Sprite2D.new()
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

	_fg_layer.owner_grid = self
	_fg_layer.z_index = 26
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
	_fg_layer.queue_redraw()


func _draw() -> void:
	if map_backdrop != null and map_backdrop.visible:
		return
	# Distant landmark silhouette (Torii + 5-story pagoda on left-center ridge, clear of right bg pagoda!)
	if has_torii_landmark and _torii_tex != null:
		var lx := _view_x * 0.82 - 420.0
		var ly := FLOOR_Y - 282.0
		draw_texture_rect(_torii_tex, Rect2(lx, ly, 348.0, 290.0), false, biome_tint * Color(0.92, 0.92, 0.98, 0.86))
		# Soft moonlit mist bank grounding the distant Torii & Pagoda bases along the lake waterline
		draw_texture_rect(GLOW, Rect2(lx - 48.0, FLOOR_Y - 46.0, 444.0, 74.0), false, Color(0.64, 0.84, 1.0, 0.34) * biome_tint)

	# Midground swaying bamboo parallax for bamboo courtyard & broken bridge corridor
	if has_bamboo_mid and _bamboo_tex != null:
		var sway := sin(_time * 1.1) * 5.0
		for i in range(-3, 4):
			var bx := float(i) * 460.0 + roundf(_view_x * 0.45) + sway
			draw_texture_rect(_bamboo_tex, Rect2(bx - 256.0, FLOOR_Y - 432.0, 512.0, 440.0), false, biome_tint * Color(0.88, 0.94, 0.96, 0.78))

	# The shrine recedes more slowly than the playable ledges.
	for side in [-1, 1]:
		_draw_pavilion(side)

	# Drifting lake mist ribbons
	for i in range(5):
		var x := wrapf(410.0 * i - _time * 13.0 + _view_x * 0.34, -1080.0, 1080.0)
		var y := FLOOR_Y - 75.0 + 18.0 * sin(_time * 0.31 + i)
		draw_texture_rect(GLOW, Rect2(x - 360.0, y - 48.0, 720.0, 96.0), false, Color("b0deff37") * biome_tint)

	# Main playable deck (with optional broken bridge misty chasm for C1 corridor!)
	if has_bridge_gap:
		# Keep the open gap transparent down to the animated moonlit lake below — NO opaque charcoal box!
		draw_rect(Rect2(-2400.0, FLOOR_Y, 2400.0 + gap_start_x, 450.0), Color("05091a"))
		draw_rect(Rect2(gap_end_x, FLOOR_Y, 2400.0 - gap_end_x, 450.0), Color("05091a"))
		# Soft moonlit mist ribbons hovering over the exposed water gap
		draw_texture_rect(GLOW, Rect2(gap_start_x - 42.0, FLOOR_Y + 6.0, (gap_end_x - gap_start_x) + 84.0, 88.0), false, Color(0.62, 0.84, 1.0, 0.36 + 0.08 * sin(_time * 2.4)))
		draw_texture_rect(GLOW, Rect2(gap_start_x - 24.0, FLOOR_Y + 54.0, (gap_end_x - gap_start_x) + 48.0, 96.0), false, Color(0.45, 0.72, 0.96, 0.24))
		_draw_deck_span(-current_half_width - 120.0, gap_start_x)
		_draw_deck_span(gap_end_x, current_half_width + 120.0)
		# Jagged splintered wooden plank ends & broken timber pilings framing the broken bridge naturally
		for edge_x: float in [gap_start_x, gap_end_x]:
			var inward := -1.0 if edge_x == gap_start_x else 1.0
			# Vertical charred bridge piling beneath deck lip
			draw_rect(Rect2(edge_x + (inward * 18.0 if inward < 0.0 else 0.0), FLOOR_Y + 6.0, 18.0, 170.0), Color("161322"))
			draw_rect(Rect2(edge_x + (inward * 14.0 if inward < 0.0 else 2.0), FLOOR_Y + 6.0, 6.0, 170.0), Color("2e2230"))
			# Splintered horizontal plank tips jutting raggedly into the chasm
			var splinters := PackedVector2Array([
				Vector2(edge_x + inward * 14.0, FLOOR_Y - 4.0),
				Vector2(edge_x - inward * 18.0, FLOOR_Y - 2.0),
				Vector2(edge_x - inward * 6.0, FLOOR_Y + 4.0),
				Vector2(edge_x - inward * 24.0, FLOOR_Y + 10.0),
				Vector2(edge_x - inward * 8.0, FLOOR_Y + 16.0),
				Vector2(edge_x - inward * 14.0, FLOOR_Y + 22.0),
				Vector2(edge_x + inward * 14.0, FLOOR_Y + 24.0),
			])
			draw_colored_polygon(splinters, Color("241a28"))
			draw_polyline(splinters, Color("6c5560"), 1.6, true)
	else:
		draw_rect(Rect2(-2400.0, FLOOR_Y, 4800.0, 450.0), Color("05091a"))
		for i in range(-3, 4):
			draw_texture(DECK, Vector2(i * 900 - 450, FLOOR_Y - 25), biome_tint)

	# Elevated One-Way Wooden L1 & L2 Platforms
	for plat: Dictionary in current_platforms:
		_draw_platform(float(plat.get("x", 0.0)), float(plat.get("y", PLATFORM_Y)), float(plat.get("width", PLATFORM_WIDTH)), int(plat.get("tier", 1)))

	# Lacquered end posts framing current room boundaries
	for side in [-1, 1]:
		draw_set_transform(Vector2(current_half_width * float(side), FLOOR_Y), 0, Vector2(float(side), 1))
		for j in range(10):
			draw_texture_rect_region(PAVILION, Rect2(0, -115 * (j + 1), 30, 115), Rect2(18, 221, 30, 115), biome_tint)
		draw_texture_rect_region(PAVILION, Rect2(-2, -78, 36, 78), Rect2(16, 380, 36, 78), biome_tint)
		draw_set_transform(Vector2.ZERO)

	_draw_motes()
	if CombatDirector.show_hitboxes:
		_draw_rulers()
	if is_instance_valid(player_ref):
		_draw_ground_shadow(player_ref.global_position, 35.0)
	if is_instance_valid(enemy_container_ref):
		for actor in enemy_container_ref.get_children():
			if actor is Node2D:
				_draw_ground_shadow(actor.global_position, 39.0)


func _draw_deck_span(x_min: float, x_max: float) -> void:
	var cursor := x_min
	var deck_w := float(DECK.get_width())
	var deck_h := float(DECK.get_height())
	while cursor < x_max:
		var seg_w := minf(deck_w, x_max - cursor)
		draw_texture_rect_region(DECK, Rect2(cursor, FLOOR_Y - 25.0, seg_w, deck_h), Rect2(0.0, 0.0, seg_w, deck_h), biome_tint)
		cursor += seg_w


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
	draw_set_transform(Vector2(offset_x, FLOOR_Y - 18.0), 0, Vector2(-side, 1))
	draw_texture(PAVILION, Vector2(-36, -458), Color("d3c8cf") * biome_tint)
	var flicker := 0.34 + sin(_time * 4.1 + side) * 0.04
	draw_texture_rect(GLOW, Rect2(88, -400, 150, 150), false, Color(1.0, 0.44, 0.09, flicker))
	draw_texture_rect(GLOW, Rect2(-26, -327, 112, 112), false, Color("fc631f53"))
	draw_set_transform(Vector2.ZERO)


func _draw_platform(cx: float, py: float, width: float, tier: int) -> void:
	draw_set_transform(Vector2(cx, py))
	var half := width * 0.5
	if tier <= 1:
		var leg_h := FLOOR_Y - py
		var post_span := minf(64.0, half - 32.0)
		for side in [-1, 1]:
			var x: float = float(side) * post_span
			draw_line(Vector2(x, 46), Vector2(x + side * 28, 12), Color("231929"), 9)
			draw_line(Vector2(x, 46), Vector2(x + side * 28, 12), Color("66313a"), 3)
			draw_texture_rect_region(DECK, Rect2(x - 9, 14, 18, leg_h - 20.0), Rect2(441, 107, 18, 97), biome_tint)
			draw_rect(Rect2(x - 11, leg_h - 26.0, 22, 17), Color("15192a"))
			draw_rect(Rect2(x - 11, leg_h - 26.0, 22, 2), Color("947153"))
	else:
		# L2 Hanging Rafter suspended cleanly all the way above viewport top (y < 0, never terminates in mid-sky!)
		for side in [-1, 1]:
			var sx := float(side) * (half - 24.0)
			draw_line(Vector2(sx, -560.0), Vector2(sx, 2.0), Color("161a2a"), 5.0)
			draw_line(Vector2(sx, -560.0), Vector2(sx, 2.0), Color("746276"), 1.6)
	draw_texture_rect_region(DECK, Rect2(-half, -4, width, 23), Rect2(345, 54, minf(width, 260.0), 23), biome_tint)
	draw_rect(Rect2(-half, 0, width, 1), Color("bfddff"))
	draw_rect(Rect2(-half + 5, 18, width - 10, 3), Color("110e20"))
	# Small pendant light marks pass-through ledge affordance
	var lamp_side := -signf(cx) if absf(cx) > 10.0 else 1.0
	var hook := Vector2(lamp_side * (half - 13.0), 18.0)
	var lamp := hook + Vector2(3.0 * sin(_time * 1.7 + cx), 21.0)
	draw_line(hook, lamp, Color("351923"), 2)
	draw_texture_rect_region(LANTERN, Rect2(lamp.round() - Vector2(11, 10), Vector2(22, 20)), Rect2(12, 22, 22, 20))
	draw_texture_rect(GLOW, Rect2(lamp - Vector2(40, 40), Vector2(80, 80)), false, Color("ff762756"))
	draw_set_transform(Vector2.ZERO)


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


func _draw_ground_shadow(pos: Vector2, radius: float) -> void:
	if has_bridge_gap and pos.x > gap_start_x + 8.0 and pos.x < gap_end_x - 8.0 and pos.y >= FLOOR_Y - 12.0:
		return
	var surface := FLOOR_Y
	for plat: Dictionary in current_platforms:
		var px: float = float(plat.get("x", 0.0))
		var py: float = float(plat.get("y", PLATFORM_Y))
		var hw: float = float(plat.get("width", PLATFORM_WIDTH)) * 0.5
		if pos.y <= py + 6.0 and absf(pos.x - px) <= hw:
			surface = minf(surface, py)
	var factor := clampf(1.0 - (surface - pos.y) / 360.0, 0.25, 1.0)
	var extent := Vector2(radius * 1.5, 10) * factor
	draw_texture_rect(GLOW, Rect2(Vector2(pos.x, surface + 2) - extent, extent * 2),
		false, Color(0.01, 0.01, 0.06, factor))


func _draw_rulers() -> void:
	for meter in range(-14, 15):
		var x := meter * PIXELS_PER_METER
		if absf(x) <= current_half_width:
			draw_line(Vector2(x, FLOOR_Y), Vector2(x, FLOOR_Y + (16 if meter % 2 == 0 else 9)), Color("5c759c90"), 1.5)
	for meter in range(1, 7):
		var y := FLOOR_Y - meter * PIXELS_PER_METER
		draw_line(Vector2(-current_half_width, y), Vector2(current_half_width, y), Color("4c689640"), 1.0)
	draw_line(Vector2(-current_half_width, FLOOR_Y), Vector2(current_half_width, FLOOR_Y), Color("70bfffcc"), 2.0)
	for side in [-1, 1]:
		draw_line(Vector2(current_half_width * float(side), CEILING_Y), Vector2(current_half_width * float(side), FLOOR_Y + 40), Color("f56a62cc"), 2.5)
