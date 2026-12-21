class_name ImpactOverlay
extends Control

## Screen-space impact feedback layer:
## - Brief 1-3 frame dramatic flash & radial anime speed lines on heavy/launcher/slam/flash-counter hits
## - Cyan edge vignette pulse on Perfect Dodge slow-mo

var _flash_alpha: float = 0.0
var _flash_color: Color = Color.WHITE
var _speed_lines_alpha: float = 0.0
var _speed_lines_color: Color = Color(1.0, 0.85, 0.45)
var _vignette_alpha: float = 0.0
var _line_seed: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	CombatDirector.impact_flash_requested.connect(_on_impact_flash)
	CombatDirector.perfect_dodge_triggered.connect(_on_perfect_dodge)


func _on_impact_flash(intensity: float, color: Color, speed_lines: bool) -> void:
	_flash_alpha = maxf(_flash_alpha, intensity * 0.34)
	_flash_color = color
	if speed_lines:
		_speed_lines_alpha = maxf(_speed_lines_alpha, clampf(intensity * 1.45, 0.35, 0.85))
		_speed_lines_color = color
		_line_seed += 0.73
	queue_redraw()


func _on_perfect_dodge(_p: Node, _e: Node) -> void:
	_vignette_alpha = 0.62
	_speed_lines_alpha = 0.75
	_speed_lines_color = Color(0.28, 0.96, 1.0)
	_line_seed += 1.17
	queue_redraw()


func _process(delta: float) -> void:
	if _flash_alpha <= 0.001 and _speed_lines_alpha <= 0.001 and _vignette_alpha <= 0.001:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	_flash_alpha = maxf(0.0, _flash_alpha - real_delta * 3.8)
	_speed_lines_alpha = maxf(0.0, _speed_lines_alpha - real_delta * 3.2)
	_vignette_alpha = maxf(0.0, _vignette_alpha - real_delta * 2.1)
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return

	# Subtle screen-edge impact tint (never washes out the silhouettes)
	if _flash_alpha > 0.005:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha * 0.45), true)

	# Radial anime impact speed-lines around outer perimeter
	if _speed_lines_alpha > 0.01:
		var center := vp * Vector2(0.5, 0.52)
		var outer_r := vp.length() * 0.62
		var count := 28
		for i in range(count):
			var ang := (float(i) / float(count)) * TAU + _line_seed
			var inner_r := lerpf(vp.y * 0.38, vp.y * 0.54, fmod(absf(sin(ang * 7.3)), 1.0))
			var p0 := center + Vector2(cos(ang), sin(ang)) * inner_r
			var p1 := center + Vector2(cos(ang), sin(ang)) * outer_r
			var w := 2.8 if i % 3 == 0 else 1.4
			var col := Color(_speed_lines_color.r, _speed_lines_color.g, _speed_lines_color.b, _speed_lines_alpha * (0.75 if i % 2 == 0 else 0.45))
			draw_line(p0, p1, col, w)

	# Perfect-dodge cyan edge vignette frame
	if _vignette_alpha > 0.01:
		var edge_w := 22.0
		var col := Color(0.18, 0.92, 1.0, _vignette_alpha * 0.55)
		draw_rect(Rect2(0.0, 0.0, vp.x, edge_w), col, true)
		draw_rect(Rect2(0.0, vp.y - edge_w, vp.x, edge_w), col, true)
		draw_rect(Rect2(0.0, edge_w, edge_w, vp.y - edge_w * 2.0), col, true)
		draw_rect(Rect2(vp.x - edge_w, edge_w, edge_w, vp.y - edge_w * 2.0), col, true)
