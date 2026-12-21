class_name ArenaMenu
extends Control

enum Page { TITLE, MODES, BATTLE, PAUSE, SCROLL, FINISH, RESULT, QUIT }
const TITLE_ART := preload("res://assets/arena/title.png")
const SCROLL_ART := preload("res://assets/arena/scroll.png")
const INK := Color("080e1c")
const IVORY := Color("fff1d1")
const GOLD := Color("e8bf79")
const RED := Color("bf332b")
const MODES := ["", "木桩练习", "疾风轻兵", "霸体重甲", "混编对决", "三连实战", "影武精英", "空战妖鸦", "高台弓手", "月湖残亭"]
const MAIN := [["三连实战", "challenge"], ["自由演武", "modes"], ["月湖残亭", "chapter"], ["招式卷轴", "scroll"], ["退出游戏", "quit"]]
const HEAVY := {"name": "重斩", "kb": "K", "pad": "Y", "note": "单发重击"}
var page := Page.TITLE
var options: Array = []
var selected := 0
var elapsed := 0.0
var kills := 0
var dodges := 0
var best_combo := 0
var cleared := 0
var wave_time := 0.0
var room_banner_title := ""
var room_banner_sub := ""
var room_banner_time := 0.0
var outcome := ""
var wipe := 0.0
var _mode := 1
var _age := 0.0
var _clock := 0.0
var _title := SystemFont.new()
var _body := SystemFont.new()
var _numbers := SystemFont.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	_title.font_names = ["LXGW WenKai", "KaiTi", "STKaiti", "Noto Serif CJK SC", "SimSun"]
	_title.font_weight = 700
	_body.font_names = ["Source Han Serif SC", "Noto Serif SC", "Noto Serif CJK SC", "Microsoft YaHei UI", "PingFang SC"]
	_body.font_weight = 600
	_numbers.font_names = ["Georgia", "Times New Roman", "DejaVu Serif"]


func reset_record() -> void:
	elapsed = 0
	kills = 0
	dodges = 0
	best_combo = 0
	cleared = 0
	wave_time = 0
	room_banner_title = ""
	room_banner_sub = ""
	room_banner_time = 0.0
	outcome = ""


func open(next: Page, index: int, mode: int) -> void:
	page = next
	_mode = mode
	_age = 0
	options = []
	match page:
		Page.TITLE:
			options = MAIN
		Page.MODES:
			for i in [1, 2, 3, 4, 6, 7, 8]:
				options.append([MODES[i], str(i)])
			options.append(["返回", "back"])
		Page.PAUSE:
			options = [["继续战斗", "resume"], ["招式卷轴", "scroll"], ["重新挑战", "retry"]]
			if mode == 1:
				options.append(["结束练习", "record"])
			options.append(["返回主菜单", "title"])
		Page.QUIT:
			options = [["留在演武场", "back"], ["确认退出", "exit"]]
		Page.RESULT:
			options = [["再战一次", "retry"], ["选择对手", "modes"], ["返回主菜单", "title"]]
	selected = clampi(index, 0, maxi(0, options.size() - 1))
	queue_redraw()


func navigate(direction: int) -> void:
	if not options.is_empty():
		selected = posmod(selected + direction, options.size())


func _origin() -> Vector2:
	return ((size - Vector2(1280, 720)) * 0.5).round()


func _option_rect(i: int) -> Rect2:
	match page:
		Page.TITLE: return Rect2(94, 296 + i * 62, 320, 52)
		Page.MODES: return Rect2(94, 206 + i * 54, 320, 46)
		Page.RESULT: return Rect2(295 + i * 235, 490, 220, 57)
		Page.QUIT: return Rect2(480, 325 + i * 70, 320, 56)
		_: return Rect2(480, 255 + i * 60, 320, 50)


func hover(pos: Vector2) -> bool:
	var local := pos - _origin()
	if page == Page.SCROLL:
		return Rect2(1050, 115, 105, 52).has_point(local)
	for i in range(options.size()):
		if _option_rect(i).has_point(local):
			selected = i
			return true
	return false


func _process(delta: float) -> void:
	var dt := delta / maxf(0.01, Engine.time_scale)
	_clock += dt
	_age += dt
	if page == Page.BATTLE:
		wave_time = maxf(0.0, wave_time - dt)
		room_banner_time = maxf(0.0, room_banner_time - dt)
	queue_redraw()


func _text(value: String, x: float, y: float, px: int, tint := IVORY, font: Font = _body, centered := false) -> void:
	if centered:
		x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * 0.5
	var pos := Vector2(x, y).round()
	if page != Page.SCROLL and tint.v > 0.5:
		draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color("060b18bb"))
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, tint)


func _diamond(at: Vector2, radius: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([at + Vector2.UP * radius, at + Vector2.RIGHT * radius,
		at + Vector2.DOWN * radius, at + Vector2.LEFT * radius]), color)


func _rule(center: Vector2, width: float) -> void:
	for side in [-1, 1]:
		draw_line(center + Vector2(side * 12, 0), center + Vector2(side * width * 0.5, 0), Color("d3a766ad"))
	_diamond(center, 6, GOLD)
	_diamond(center, 3, INK)


func _draw() -> void:
	var pad := CombatDirector.last_input_device == &"gamepad"
	var screen := Rect2(Vector2.ZERO, size)
	if page in [Page.TITLE, Page.MODES, Page.QUIT]:
		_draw_title_art()
	elif page not in [Page.BATTLE, Page.FINISH]:
		if page == Page.SCROLL:
			_draw_title_art()
		draw_rect(screen, Color("040917bb"))
	if page == Page.QUIT:
		draw_rect(screen, Color("040917aa"))
	draw_set_transform(_origin())
	match page:
		Page.TITLE:
			_text("P R O J E C T     0 1", 111, 119, 16, GOLD, _numbers)
			_text("月夜演武", 89, 228, 98, IVORY, _title)
			_stamp(Vector2(492, 159))
			_rule(Vector2(308, 266), 397)
		Page.MODES:
			_text("自由演武", 99, 153, 62, IVORY, _title)
			_rule(Vector2(254, 185), 300)
		Page.PAUSE:
			_text("暂 停", 640, 172, 64, IVORY, _title, true)
			_text(MODES[_mode] + "    ·    " + _duration(), 640, 206, 18, GOLD, _body, true)
			_rule(Vector2(640, 230), 356)
		Page.QUIT:
			_text("退出游戏？", 640, 251, 45, IVORY, _title, true)
			_rule(Vector2(640, 284), 340)
		Page.RESULT:
			_draw_record()
		Page.SCROLL:
			_draw_scroll(pad)
		Page.BATTLE:
			if room_banner_time > 0.0 and not room_banner_title.is_empty():
				var ba := minf(1.0, minf(room_banner_time * 2.2, (2.4 - room_banner_time) * 4.5))
				_text(room_banner_title, 640, 148, 38, Color(IVORY, ba), _title, true)
				_text(room_banner_sub, 640, 182, 16, Color(GOLD, ba * 0.92), _body, true)
			elif wave_time > 0:
				_text("第 %d 波   清场" % cleared, 640, 145, 32, Color(GOLD, minf(wave_time * 5, 1)), _title, true)
		Page.FINISH:
			_draw_cinema(pad)
	for i in range(options.size()):
		_draw_option(i)
	if not options.is_empty():
		var hint := "方向键  选择       A  确认       B  返回" if pad else "↑  ↓   选择       Enter   确认       Esc   返回"
		if page == Page.TITLE:
			hint = "方向键  选择       A  确认" if pad else "↑  ↓   选择       Enter   确认"
		elif page == Page.RESULT:
			hint = "←  →   选择       A   确认       B   返回" if pad else "←  →   选择       Enter   确认       Esc   返回"
		var centered := page not in [Page.TITLE, Page.MODES]
		_text(hint, 640 if centered else 109, 655, 16, Color("c3cfe2"), _body, centered)
	draw_set_transform(Vector2.ZERO)
	if wipe > 0:
		_draw_wipe()


func _draw_title_art() -> void:
	var scale_factor := maxf(size.x / TITLE_ART.get_width(), size.y / TITLE_ART.get_height())
	var extent := TITLE_ART.get_size() * scale_factor
	# Keep the mask and the blade in frame when cropping to wide or tall windows.
	var origin := (size - extent) * Vector2(0.46, 0.22)
	draw_texture_rect(TITLE_ART, Rect2(origin, extent), false)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x * 0.57, 0), size * Vector2(0.57, 1),
		Vector2(0, size.y)]), PackedColorArray([Color("040915a0"), Color("04091500"), Color("04091500"), Color("040915e6")]))
	for i in range(27):
		var t := _clock * (0.45 + i % 4 * 0.13)
		var x := wrapf(234.0 * i - 89 * t + 16 * sin(t + i), -15, size.x + 15)
		var y := wrapf(171.0 * i + 70 * t, -15, size.y + 15)
		var p := Vector2(x, y)
		var d := Vector2.from_angle(t * 2.1 + i) * (3 + i % 6)
		draw_colored_polygon(PackedVector2Array([p - d, p + d.orthogonal() * 0.45, p + d,
			p - d.orthogonal() * 0.35]), Color("dc422abe") if x > 460 else Color("bb432363"))


func _stamp(pos: Vector2) -> void:
	draw_rect(Rect2(pos, Vector2(34, 63)), RED)
	draw_rect(Rect2(pos + Vector2(3, 3), Vector2(28, 57)), Color("ffd8a2"), false, 1)
	_text("演", pos.x + 6, pos.y + 26, 22, IVORY, _title)
	_text("武", pos.x + 6, pos.y + 52, 22, IVORY, _title)


func _draw_option(i: int) -> void:
	var rect := _option_rect(i)
	var focus := selected == i
	var center := rect.get_center()
	var left := rect.position.x
	var y := center.y
	if focus:
		# A swept vermilion brush stroke, with short dry-brush tails.
		var right := rect.end.x
		draw_colored_polygon(PackedVector2Array([Vector2(left, y - 21), Vector2(right - 12, y - 24),
			Vector2(right - 30, y - 16), Vector2(right + 6, y - 18), Vector2(right - 15, y + 8),
			Vector2(right, y + 9), Vector2(right - 30, y + 21), Vector2(left - 3, y + 24),
			Vector2(left + 8, y + 9), Vector2(left - 8, y + 7)]), Color("a72520f2"))
		draw_line(Vector2(left + 12, y + 26), Vector2(right, y + 19), RED, 2)
		draw_line(Vector2(left - 5, y - 24), Vector2(right - 48, y - 26), Color("e59958ae"))
		_diamond(Vector2(left + 22 + sin(_clock * 4) * 3, y), 7, GOLD)
		_diamond(Vector2(left + 22 + sin(_clock * 4) * 3, y), 3, RED)
	elif page == Page.RESULT:
		draw_rect(rect.grow(-3), Color("0c1526cb"))
		draw_rect(rect.grow(-3), Color("b4996599"), false, 1)
	var title_option := page in [Page.TITLE, Page.MODES]
	var font_size := 31 if title_option else 26
	var x := left + 54 if title_option else center.x
	_text(options[i][0], x, y + 10, font_size, IVORY if focus else Color("d8dde4"), _title, not title_option)


func _duration() -> String:
	return "%02d:%02d" % [floori(elapsed / 60), int(elapsed) % 60]


func _draw_record() -> void:
	var label: String = MODES[_mode]
	if _mode == 5:
		label += "    ·    已过 %d / 3 波" % cleared
	_text(label, 640, 133, 20, GOLD, _body, true)
	_text(outcome, 640, 244, 90, Color("ff8d77") if outcome == "败北" else IVORY, _title, true)
	_rule(Vector2(640, 286), 766)
	var stats := [["战斗用时", _duration()], ["击败对手", str(kills)], ["最高连击", str(best_combo)], ["极限闪避", str(dodges)]]
	for i in range(stats.size()):
		var x := 355 + i * 190
		_text(stats[i][0], x, 347, 19, GOLD, _body, true)
		_text(stats[i][1], x, 409, 43, IVORY, _numbers, true)
		if i > 0:
			draw_line(Vector2(x - 95, 340), Vector2(x - 95, 408), Color("e6ba7766"))
	_rule(Vector2(640, 448), 766)


func _draw_scroll(pad: bool) -> void:
	draw_rect(Rect2(-_origin(), size), Color("07142766"))
	draw_texture_rect(SCROLL_ART, Rect2(36, 12, 1208, 695), false)
	var red := Color("912d20")
	var ink := Color("232031")
	_text("招 式 卷 轴", 640, 167, 40, ink, _title, true)
	_text("返回  ×", 1068, 151, 18, red)
	draw_line(Vector2(640, 205), Vector2(640, 529), Color("99753d88"))
	var rows := CombatHUD.GUIDE.duplicate()
	rows.insert(1, HEAVY)
	for col in range(2):
		var x := 142 + col * 525
		_text("壹  地面剑术" if col == 0 else "贰  追击反制", x, 213, 20, red, _title)
		_text("手柄" if pad else "键鼠", x + 144, 212, 16, red)
		_text("要领", x + 325, 212, 16, red)
		draw_line(Vector2(x, 226), Vector2(x + 470, 226), Color("976f45"))
		for j in range(8):
			var row: Dictionary = rows[col * 8 + j]
			var y := 255 + j * 38
			_text(row.name, x, y, 17, ink)
			_text(row.pad if pad else row.kb, x + 144, y, 16, red)
			_text(row.note, x + 323, y, 15, ink)
	var hint := "左摇杆 移动     A 跳跃     B / RT 瞬步     X 轻击     Y 重击     ↓ + A 下落" if pad else "A / D 移动     Space 跳跃     L / Shift 瞬步     J 轻击     K 重击     S + Space 下落"
	_text(hint, 640, 574, 17, ink, _body, true)


func _draw_cinema(pad: bool) -> void:
	var bar := 58.0 * smoothstep(0.0, 0.18, _age)
	for y in [0.0, size.y - bar]:
		draw_rect(Rect2(-_origin() + Vector2(0, y), Vector2(size.x, bar)), INK)
	if _age > 0.22:
		_text("A   跳过" if pad else "Enter   跳过", 1125, size.y - _origin().y - 22, 15, GOLD)


func _draw_wipe() -> void:
	# Overlapping slanted bands completely cover the frame during the scene swap.
	var ratio := smoothstep(0.0, 0.46, minf(wipe, 1.0 - wipe))
	var tilt := 0.12 * size.x
	var edge := lerpf(-tilt, size.y * 0.5 + tilt, ratio)
	for side in [0, 1]:
		draw_set_transform(size if side else Vector2.ZERO, PI if side else 0.0)
		draw_colored_polygon(PackedVector2Array([Vector2(0, -2 * tilt - 2), Vector2(size.x, -2 * tilt - 2),
			Vector2(size.x, edge - tilt), Vector2(0, edge)]), INK)
		if ratio < 1.0:
			draw_line(Vector2(0, edge), Vector2(size.x, edge - tilt), GOLD, 2.0)
	draw_set_transform(Vector2.ZERO)
