class_name ImpactOverlay
extends Control

## Screen-space impact feedback layer:
## - Smoothly fading anime cinema letterbox bars + razor diagonal screen-slash tear on signature hits
## - Tapered screen-perimeter focus speed-lines (inner 65% of screen stays 100% clear)
## - Cyan edge vignette pulse on Perfect Dodge slow-mo

var _flash_alpha: float = 0.0
var _flash_color: Color = Color.WHITE
var _speed_lines_alpha: float = 0.0
var _speed_lines_color: Color = Color(1.0, 0.85, 0.45)
var _vignette_alpha: float = 0.0
var _line_seed: float = 0.0

var _tear_alpha: float = 0.0
var _tear_color: Color = Color(1.0, 0.94, 0.65)
var _tear_angle: float = -0.14
var _cinema_alpha: float = 0.0
var _exec_vignette_alpha: float = 0.0
var _reward_vignette_alpha: float = 0.0
var _hurt_vignette_alpha: float = 0.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	CombatDirector.impact_flash_requested.connect(_on_impact_flash)
	CombatDirector.perfect_dodge_triggered.connect(_on_perfect_dodge)
	CombatDirector.skill_casted.connect(_on_skill_casted)
	CombatDirector.ultimate_casted.connect(_on_ultimate_casted)
	CombatDirector.blade_clashed.connect(_on_blade_clashed)
	CombatDirector.projectile_deflected.connect(_on_projectile_deflected)
	CombatDirector.elite_executed.connect(_on_elite_executed)
	CombatDirector.duel_finisher_triggered.connect(_on_duel_finisher_triggered)
	CombatDirector.reward_mob_defeated.connect(_on_reward_mob_defeated)
	CombatDirector.player_damaged.connect(_on_player_damaged)


func clear_all() -> void:
	_flash_alpha = 0.0
	_speed_lines_alpha = 0.0
	_vignette_alpha = 0.0
	_tear_alpha = 0.0
	_cinema_alpha = 0.0
	_exec_vignette_alpha = 0.0
	_reward_vignette_alpha = 0.0
	_hurt_vignette_alpha = 0.0
	queue_redraw()


func _on_impact_flash(intensity: float, color: Color, speed_lines: bool) -> void:
	_flash_alpha = maxf(_flash_alpha, intensity * 0.24)
	_flash_color = color
	if speed_lines:
		_speed_lines_alpha = maxf(_speed_lines_alpha, clampf(intensity * 1.25, 0.30, 0.72))
		_speed_lines_color = color
		_line_seed += 0.73
	if intensity >= 0.48 and speed_lines:
		_tear_alpha = maxf(_tear_alpha, clampf(intensity * 1.35, 0.74, 1.0))
		_tear_color = color
		_tear_angle = -0.12 if fmod(_line_seed, 2.0) < 1.0 else 0.16
		_cinema_alpha = maxf(_cinema_alpha, 0.92)
	queue_redraw()


func _on_perfect_dodge(_p: Node, _e: Node) -> void:
	_vignette_alpha = 0.88
	_speed_lines_alpha = 0.46
	_speed_lines_color = Color(0.30, 0.95, 1.0)
	_flash_alpha = maxf(_flash_alpha, 0.16)
	_flash_color = Color(0.24, 0.88, 1.0)
	_line_seed += 1.17
	queue_redraw()


func _on_skill_casted(_actor: Node, _slot: StringName, skill_id: StringName, is_synergy: bool) -> void:
	var meta := CustomComboManager.get_skill_meta(skill_id)
	var col: Color = meta.get("color", Color(0.32, 0.96, 1.0))
	_speed_lines_alpha = maxf(_speed_lines_alpha, 0.62 if is_synergy else 0.36)
	_speed_lines_color = Color(1.0, 0.90, 0.42) if is_synergy else col
	_flash_alpha = maxf(_flash_alpha, 0.14 if is_synergy else 0.08)
	_flash_color = col
	if is_synergy:
		_tear_alpha = maxf(_tear_alpha, 0.82)
		_tear_color = Color(1.0, 0.92, 0.46)
		_tear_angle = -0.14 if fmod(_line_seed, 2.0) < 1.0 else 0.14
	_line_seed += 0.91
	queue_redraw()


func _on_ultimate_casted(_actor: Node, ult_id: StringName) -> void:
	var meta := ProgressionManager.get_ultimate_meta(ult_id)
	var col: Color = meta.get("color", Color("ff4d6d"))
	_speed_lines_alpha = maxf(_speed_lines_alpha, 0.82)
	_speed_lines_color = col
	_flash_alpha = maxf(_flash_alpha, 0.22)
	_flash_color = col
	_tear_alpha = maxf(_tear_alpha, 0.92)
	_tear_color = col
	_tear_angle = -0.14 if fmod(_line_seed, 2.0) < 1.0 else 0.16
	_cinema_alpha = maxf(_cinema_alpha, 0.88)
	_line_seed += 1.27
	queue_redraw()


func _on_blade_clashed(_player: Node, _enemy: Node, _world_pos: Vector2) -> void:
	_flash_alpha = maxf(_flash_alpha, 0.22)
	_flash_color = Color(1.0, 0.94, 0.62)
	_speed_lines_alpha = maxf(_speed_lines_alpha, 0.68)
	_speed_lines_color = Color(1.0, 0.88, 0.42)
	_tear_alpha = maxf(_tear_alpha, 0.88)
	_tear_color = Color(1.0, 0.92, 0.56)
	_tear_angle = 0.18
	_line_seed += 1.31
	queue_redraw()


func _on_projectile_deflected(_player: Node, _proj: Node, _world_pos: Vector2) -> void:
	_flash_alpha = maxf(_flash_alpha, 0.14)
	_flash_color = Color(0.45, 0.98, 1.0)
	_speed_lines_alpha = maxf(_speed_lines_alpha, 0.44)
	_speed_lines_color = Color(0.32, 0.96, 1.0)
	_line_seed += 0.83
	queue_redraw()


func _on_elite_executed(_enemy: Node, _world_pos: Vector2, facing: int, is_elite: bool = true) -> void:
	_flash_alpha = maxf(_flash_alpha, 0.28 if is_elite else 0.18)
	_flash_color = Color(1.0, 0.28, 0.26) if is_elite else Color(1.0, 0.72, 0.28)
	_speed_lines_alpha = 0.90 if is_elite else 0.68
	_speed_lines_color = Color(1.0, 0.82, 0.38)
	_tear_alpha = 1.0 if is_elite else 0.82
	_tear_color = Color(1.0, 0.28, 0.28) if is_elite else Color(1.0, 0.78, 0.30)
	_tear_angle = -0.18 * float(facing)
	_cinema_alpha = 1.0 if is_elite else 0.72
	_exec_vignette_alpha = 0.88 if is_elite else 0.48
	_line_seed += 1.61
	queue_redraw()


## Wave 11 胜负手 entry: white-core crimson-edge tear (the _draw tear already
## paints a white core line over _tear_color) plus full cinema bars.
func _on_duel_finisher_triggered(_boss: Node, _world_pos: Vector2) -> void:
	_flash_alpha = maxf(_flash_alpha, 0.30)
	_flash_color = Color(1.0, 0.96, 0.92)
	_speed_lines_alpha = 0.88
	_speed_lines_color = Color(1.0, 0.30, 0.36)
	_tear_alpha = 1.0
	_tear_color = Color(1.0, 0.16, 0.24)
	_tear_angle = -0.06
	_cinema_alpha = maxf(_cinema_alpha, 1.0)
	_exec_vignette_alpha = maxf(_exec_vignette_alpha, 0.70)
	_line_seed += 1.83
	queue_redraw()


func _on_reward_mob_defeated(_enemy: Node, _player: Node, _world_pos: Vector2) -> void:
	_reward_vignette_alpha = 0.95
	_cinema_alpha = 1.0
	_tear_alpha = 0.96
	_tear_color = Color(1.0, 0.90, 0.36)
	_tear_angle = -0.15
	_speed_lines_alpha = maxf(_speed_lines_alpha, 0.80)
	_speed_lines_color = Color(1.0, 0.88, 0.36)
	_flash_alpha = maxf(_flash_alpha, 0.22)
	_flash_color = Color(1.0, 0.90, 0.42)
	_line_seed += 1.43
	queue_redraw()


func _on_player_damaged(_player: Node, damage: int) -> void:
	_hurt_vignette_alpha = maxf(_hurt_vignette_alpha, clampf(0.58 + float(damage) * 0.015, 0.65, 1.0))
	_flash_alpha = maxf(_flash_alpha, 0.24)
	_flash_color = Color(1.0, 0.14, 0.18)
	queue_redraw()


func _process(delta: float) -> void:
	if _flash_alpha <= 0.001 and _speed_lines_alpha <= 0.001 and _vignette_alpha <= 0.001 and _tear_alpha <= 0.001 and _cinema_alpha <= 0.001 and _exec_vignette_alpha <= 0.001 and _reward_vignette_alpha <= 0.001 and _hurt_vignette_alpha <= 0.001:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	_flash_alpha = maxf(0.0, _flash_alpha - real_delta * 3.8)
	_speed_lines_alpha = maxf(0.0, _speed_lines_alpha - real_delta * 2.8)
	_vignette_alpha = maxf(0.0, _vignette_alpha - real_delta * 1.45)
	_tear_alpha = maxf(0.0, _tear_alpha - real_delta * 2.4)
	_cinema_alpha = maxf(0.0, _cinema_alpha - real_delta * 2.6)
	_exec_vignette_alpha = maxf(0.0, _exec_vignette_alpha - real_delta * 2.1)
	_hurt_vignette_alpha = maxf(0.0, _hurt_vignette_alpha - real_delta * 2.9)
	if CombatDirector.is_reward_bullet_time_active():
		_reward_vignette_alpha = maxf(0.62, _reward_vignette_alpha - real_delta * 0.45)
		_cinema_alpha = maxf(0.70, _cinema_alpha - real_delta * 0.45)
	else:
		_reward_vignette_alpha = maxf(0.0, _reward_vignette_alpha - real_delta * 2.4)
	queue_redraw()


func _draw() -> void:
	var vp := get_viewport_rect().size
	if vp.x <= 1.0 or vp.y <= 1.0:
		return
	var fs := clampf(SettingsManager.flash_scale, 0.2, 1.0)

	# Crisp jet-black anime cinema letterbox bars with glowing accent hairline edge
	if _cinema_alpha > 0.01:
		var bar_h := vp.y * 0.072 * clampf(_cinema_alpha * 1.4, 0.0, 1.0)
		var ink := Color(0.0, 0.0, 0.0, 0.96 * _cinema_alpha * fs)
		var rim := Color(_tear_color.r, _tear_color.g, _tear_color.b, 0.72 * _cinema_alpha * fs)
		draw_rect(Rect2(0.0, 0.0, vp.x, bar_h), ink, true)
		draw_rect(Rect2(0.0, vp.y - bar_h, vp.x, bar_h), ink, true)
		draw_line(Vector2(0.0, bar_h), Vector2(vp.x, bar_h), rim, 2.0)
		draw_line(Vector2(0.0, vp.y - bar_h), Vector2(vp.x, vp.y - bar_h), rim, 2.0)

	# Subtle screen-edge impact tint (never washes out center silhouettes)
	if _flash_alpha > 0.005:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(_flash_color.r, _flash_color.g, _flash_color.b, _flash_alpha * 0.34 * fs), true)

	# Tapered outer-perimeter anime focus wedges (keeps inner 65% crystal clear!)
	if _speed_lines_alpha > 0.01:
		var center := vp * Vector2(0.5, 0.52)
		var outer_r := vp.length() * 0.66
		var count := 24
		for i in range(count):
			var ang := (float(i) / float(count)) * TAU + _line_seed
			var inner_r := lerpf(vp.y * 0.56, vp.y * 0.68, fmod(absf(sin(ang * 7.3)), 1.0))
			var dir := Vector2(cos(ang), sin(ang))
			var perp := Vector2(-dir.y, dir.x)
			var tip := center + dir * inner_r
			var base := center + dir * outer_r
			var half_w := 4.5 if i % 3 == 0 else 2.4
			var col := Color(_speed_lines_color.r, _speed_lines_color.g, _speed_lines_color.b, _speed_lines_alpha * fs * (0.48 if i % 2 == 0 else 0.28))
			draw_colored_polygon(PackedVector2Array([tip, base + perp * half_w, base - perp * half_w]), col)

	# Razor diagonal anime screen-slash tear with dark ink rim contrast
	if _tear_alpha > 0.01:
		var center := vp * Vector2(0.5, 0.54)
		var dir := Vector2(cos(_tear_angle), sin(_tear_angle))
		var perp := Vector2(-dir.y, dir.x)
		var half_span := vp.length() * 0.56 * lerpf(0.76, 1.06, 1.0 - _tear_alpha)
		var a := center - dir * half_span
		var b := center + dir * half_span
		var dark_w := 9.0 * _tear_alpha
		draw_colored_polygon(PackedVector2Array([a, center + perp * dark_w, b, center - perp * dark_w]), Color(0.02, 0.02, 0.05, _tear_alpha * 0.52 * fs))
		var mid_w := 4.2 * _tear_alpha
		draw_colored_polygon(PackedVector2Array([a, center + perp * mid_w, b, center - perp * mid_w]), Color(_tear_color.r, _tear_color.g, _tear_color.b, _tear_alpha * 0.78 * fs))
		draw_line(a, b, Color(1.0, 1.0, 0.96, _tear_alpha * 0.94 * fs), 1.6 * _tear_alpha, true)

	# Perfect-dodge bullet-time cool atmospheric veil + crisp cyan perimeter glow
	if _vignette_alpha > 0.01:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.04, 0.14, 0.24, _vignette_alpha * 0.22 * fs), true)
		var edge_w := 24.0
		var col := Color(0.20, 0.92, 1.0, _vignette_alpha * 0.48 * fs)
		draw_rect(Rect2(0.0, 0.0, vp.x, edge_w), col, true)
		draw_rect(Rect2(0.0, vp.y - edge_w, vp.x, edge_w), col, true)
		draw_rect(Rect2(0.0, edge_w, edge_w, vp.y - edge_w * 2.0), col, true)
		draw_rect(Rect2(vp.x - edge_w, edge_w, edge_w, vp.y - edge_w * 2.0), col, true)

	# Poise-Break Execution bullet-time crimson-gold perimeter frame
	if _exec_vignette_alpha > 0.01:
		var e_w := 28.0
		var e_col := Color(0.86, 0.14, 0.20, _exec_vignette_alpha * 0.58 * fs)
		draw_rect(Rect2(0.0, 0.0, vp.x, e_w), e_col, true)
		draw_rect(Rect2(0.0, vp.y - e_w, vp.x, e_w), e_col, true)
		draw_rect(Rect2(0.0, e_w, e_w, vp.y - e_w * 2.0), e_col, true)
		draw_rect(Rect2(vp.x - e_w, e_w, e_w, vp.y - e_w * 2.0), e_col, true)

	# Reward Mob 1.2s bullet-time golden-jade Sandevistan perimeter glow
	if _reward_vignette_alpha > 0.01:
		draw_rect(Rect2(Vector2.ZERO, vp), Color(0.10, 0.14, 0.04, _reward_vignette_alpha * 0.14 * fs), true)
		var rw := 22.0
		var r_col := Color(1.0, 0.84, 0.26, _reward_vignette_alpha * 0.44 * fs)
		draw_rect(Rect2(0.0, 0.0, vp.x, rw), r_col, true)
		draw_rect(Rect2(0.0, vp.y - rw, vp.x, rw), r_col, true)
		draw_rect(Rect2(0.0, rw, rw, vp.y - rw * 2.0), r_col, true)
		draw_rect(Rect2(vp.x - rw, rw, rw, vp.y - rw * 2.0), r_col, true)

	# Feathered crimson damage perimeter vignette when player gets struck (4 smooth inset bands, zero hard edge)
	if _hurt_vignette_alpha > 0.01:
		var base_a := _hurt_vignette_alpha * maxf(0.15, fs)
		var band_weights: Array[float] = [0.46, 0.28, 0.14, 0.06]
		var band_thick := 14.0
		for bi in range(band_weights.size()):
			var inset := float(bi) * band_thick
			var span_x := vp.x - inset * 2.0
			var span_y := vp.y - inset * 2.0 - band_thick * 2.0
			if span_x <= 0.0 or span_y <= 0.0:
				break
			var h_col := Color(0.92, 0.10, 0.16, base_a * band_weights[bi])
			draw_rect(Rect2(inset, inset, span_x, band_thick), h_col, true)
			draw_rect(Rect2(inset, vp.y - inset - band_thick, span_x, band_thick), h_col, true)
			draw_rect(Rect2(inset, inset + band_thick, band_thick, span_y), h_col, true)
			draw_rect(Rect2(vp.x - inset - band_thick, inset + band_thick, band_thick, span_y), h_col, true)
