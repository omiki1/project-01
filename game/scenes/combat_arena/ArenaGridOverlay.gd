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

var player_ref: Node2D
var enemy_container_ref: Node
var camera_ref: Camera2D

var _lake := Sprite2D.new()
var _time := 0.0
var _view_x := 0.0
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

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261221
	for i in range(60):
		# Origin, drift speed and depth. Keep visual randomness out of combat RNG.
		_motes.append(Vector4(rng.randf_range(-960, 960), rng.randf_range(-400, FLOOR_Y),
			rng.randf_range(14, 45), rng.randf_range(0.4, 1.0)))


func _process(delta: float) -> void:
	_time += delta
	sync_camera()


func sync_camera() -> void:
	if camera_ref != null:
		# The camera node follows the actor beyond its limits. Use the visible center.
		var center := camera_ref.get_screen_center_position()
		_view_x = center.x
		var view := get_viewport_rect().size
		var width := view.x + maxf(170.0, (view.x - 1536.0) * 0.18 + 64.0)
		var scale_factor := width / LAKE.get_width()
		_lake.scale = Vector2(scale_factor, 1.5 * scale_factor)
		var top := center.y - view.y * 0.5
		_lake.position = Vector2(center.x * 0.82 - width * 0.5, minf(top, top * 0.77 - 38.0)).round()
	queue_redraw()


func _draw() -> void:
	# The shrine recedes more slowly than the playable ledges.
	for side in [-1, 1]:
		_draw_pavilion(side)
	for i in range(5):
		var x := wrapf(410.0 * i - _time * 13.0 + _view_x * 0.34, -1025.0, 1025.0)
		var y := FLOOR_Y - 75.0 + 18.0 * sin(_time * 0.31 + i)
		draw_texture_rect(GLOW, Rect2(x - 360, y - 48, 720, 96), false, Color("b0deff37"))

	# The contact line passes through the wet surface, just behind its front lip.
	draw_rect(Rect2(-2400, FLOOR_Y, 4800, 450), Color("05091a"))
	for i in range(-2, 3):
		draw_texture(DECK, Vector2(i * 900 - 450, FLOOR_Y - 25))
	for x in PLATFORM_XS:
		_draw_platform(x)
	for side in [-1, 1]:
		# Lacquered end posts frame the walls when a wide viewport sees beyond them.
		draw_set_transform(Vector2(ARENA_HALF_WIDTH * side, FLOOR_Y), 0, Vector2(side, 1))
		for j in range(9):
			draw_texture_rect_region(PAVILION, Rect2(0, -115 * (j + 1), 30, 115), Rect2(18, 221, 30, 115))
		draw_texture_rect_region(PAVILION, Rect2(-2, -78, 36, 78), Rect2(16, 380, 36, 78))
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


func _draw_pavilion(side: int) -> void:
	draw_set_transform(Vector2(646.0 * side + roundf(_view_x * 0.44), FLOOR_Y - 18), 0, Vector2(-side, 1))
	draw_texture(PAVILION, Vector2(-36, -458), Color("d3c8cf"))
	var flicker := 0.34 + sin(_time * 4.1 + side) * 0.04
	draw_texture_rect(GLOW, Rect2(88, -400, 150, 150), false, Color(1.0, 0.44, 0.09, flicker))
	draw_texture_rect(GLOW, Rect2(-26, -327, 112, 112), false, Color("fc631f53"))
	draw_set_transform(Vector2.ZERO)


func _draw_platform(cx: float) -> void:
	draw_set_transform(Vector2(cx, PLATFORM_Y))
	var half := PLATFORM_WIDTH * 0.5
	for side in [-1, 1]:
		var x: float = side * 64.0
		draw_line(Vector2(x, 46), Vector2(x + side * 28, 12), Color("231929"), 9)
		draw_line(Vector2(x, 46), Vector2(x + side * 28, 12), Color("66313a"), 3)
		draw_texture_rect_region(DECK, Rect2(x - 9, 14, 18, 97), Rect2(441, 107, 18, 97))
		draw_rect(Rect2(x - 11, 92, 22, 17), Color("15192a"))
		draw_rect(Rect2(x - 11, 92, 22, 2), Color("947153"))
	draw_texture_rect_region(DECK, Rect2(-half, -4, PLATFORM_WIDTH, 23), Rect2(345, 54, PLATFORM_WIDTH, 23))
	draw_rect(Rect2(-half, 0, PLATFORM_WIDTH, 1), Color("bfddff"))
	draw_rect(Rect2(-half + 5, 18, PLATFORM_WIDTH - 10, 3), Color("110e20"))
	# A small pendant light marks the inner end of each pass-through ledge.
	var hook := Vector2(-signf(cx) * (half - 13), 18)
	var lamp := hook + Vector2(3.0 * sin(_time * 1.7 + cx), 21)
	draw_line(hook, lamp, Color("351923"), 2)
	draw_texture_rect_region(LANTERN, Rect2(lamp.round() - Vector2(11, 10), Vector2(22, 20)), Rect2(12, 22, 22, 20))
	draw_texture_rect(GLOW, Rect2(lamp - Vector2(40, 40), Vector2(80, 80)), false, Color("ff762756"))
	draw_set_transform(Vector2.ZERO)


func _draw_motes() -> void:
	for i in range(_motes.size()):
		var mote := _motes[i]
		var t := _time * mote.z
		var phase := i + _time * 1.7
		var x := wrapf(mote.x - t + 21.0 * sin(phase) + _view_x * (1.0 - mote.w), -960.0, 960.0)
		if i % 2 == 0:
			var y := wrapf(mote.y + t * 0.64 + 7.0 * cos(phase), -400.0, FLOOR_Y)
			draw_set_transform(Vector2(x, y), phase * 0.8, Vector2(mote.w, mote.w * (0.65 + 0.35 * sin(phase))))
			draw_colored_polygon(PackedVector2Array([Vector2(-7, 0), Vector2(-1,-2), Vector2(2,-5),
				Vector2(2,-2), Vector2(7,0), Vector2(1,2), Vector2(-2,5), Vector2(-2,2)]), Color("d33339cf"))
			draw_set_transform(Vector2.ZERO)
		else:
			var y := wrapf(mote.y - t * 0.36, 200.0, FLOOR_Y)
			var pulse := 0.45 + 0.4 * sin(phase)
			draw_texture_rect(GLOW, Rect2(x - 6, y - 6, 12, 12), false, Color(1, 0.55, 0.18, pulse))
			draw_circle(Vector2(x, y), 1.5 * mote.w, Color(1, 0.87, 0.52, pulse))


func _draw_ground_shadow(pos: Vector2, radius: float) -> void:
	var surface := FLOOR_Y
	for x in PLATFORM_XS:
		if pos.y <= PLATFORM_Y + 6 and absf(pos.x - x) <= PLATFORM_WIDTH * 0.5:
			surface = PLATFORM_Y
	var factor := clampf(1.0 - (surface - pos.y) / 360.0, 0.25, 1.0)
	var extent := Vector2(radius * 1.5, 10) * factor
	draw_texture_rect(GLOW, Rect2(Vector2(pos.x, surface + 2) - extent, extent * 2),
		false, Color(0.01, 0.01, 0.06, factor))


func _draw_rulers() -> void:
	for m in range(1, 6):
		var y := FLOOR_Y - m * PIXELS_PER_METER
		draw_line(Vector2(-ARENA_HALF_WIDTH, y), Vector2(ARENA_HALF_WIDTH, y), Color("acdffe77"))
		for side in [-1, 1]:
			draw_string(ThemeDB.fallback_font, Vector2(_view_x + side * 600 - 8, y - 4),
				"%dm" % m, HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
	for m in range(-12, 13):
		var x := m * PIXELS_PER_METER
		draw_line(Vector2(x, FLOOR_Y), Vector2(x, FLOOR_Y + 30), Color("bee4ffbb"))
		draw_string(ThemeDB.fallback_font, Vector2(x - 12, FLOOR_Y + 48), "%dm" % m,
			HORIZONTAL_ALIGNMENT_LEFT, -1, 13)
