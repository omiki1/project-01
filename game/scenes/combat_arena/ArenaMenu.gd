class_name ArenaMenu
extends Control

enum Page { TITLE, MODES, BATTLE, PAUSE, SCROLL, WORKSHOP, FINISH, RESULT, QUIT }
const TITLE_ART := preload("res://assets/arena/title.png")
const SCROLL_ART := preload("res://assets/arena/scroll.png")
const INK := Color("080e1c")
const IVORY := Color("fff1d1")
const GOLD := Color("e8bf79")
const RED := Color("bf332b")
const MODES := ["", "木桩练习", "疾风轻兵", "霸体重甲", "混编对决", "三连实战", "影武精英", "空战妖鸦", "高台弓手", "月湖残亭"]
const MAIN := [["三连实战", "challenge"], ["自由演武", "modes"], ["月湖残亭", "chapter"], ["招式卷轴", "scroll"], ["自创连段", "workshop"], ["退出游戏", "quit"]]
const HEAVY := {"name": "重斩三连", "kb": "K·K·K", "pad": "Y·Y·Y", "note": "崩山碎岳高破韧"}
var page := Page.TITLE
var options: Array = []
var selected := 0
var moves_ref: Dictionary = {}
var bgm_ref: BgmPlayer = null
var ws_row := 0
var ws_col := 0
var elapsed := 0.0
var kills := 0
var dodges := 0
var best_combo := 0
var cleared := 0
var bosses := 0
var retry_label := ""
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
	bosses = 0
	retry_label = ""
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
			options = [["继续战斗", "resume"], ["招式卷轴", "scroll"], ["自创连段", "workshop"], ["重新挑战", "retry"]]
			if mode == 9:
				options[3][0] = retry_label
			if mode == 1:
				options.append(["结束练习", "record"])
			options.append(["返回主菜单", "title"])
		Page.QUIT:
			options = [["留在演武场", "back"], ["确认退出", "exit"]]
		Page.RESULT:
			options = [["再战一次", "retry"], ["选择对手", "modes"], ["返回主菜单", "title"]]
			if mode == 9:
				options[0][0] = "重闯首章" if outcome == "胜利" else retry_label
	selected = clampi(index, 0, maxi(0, options.size() - 1))
	queue_redraw()


func navigate(direction: int) -> void:
	if not options.is_empty():
		selected = posmod(selected + direction, options.size())


func _origin() -> Vector2:
	return ((size - Vector2(1280, 720)) * 0.5).round()


func _option_rect(i: int) -> Rect2:
	match page:
		Page.TITLE: return Rect2(94, 286 + i * 56, 320, 48)
		Page.MODES: return Rect2(94, 206 + i * 54, 320, 46)
		Page.RESULT: return Rect2(295 + i * 235, 490, 220, 57)
		Page.QUIT: return Rect2(480, 325 + i * 70, 320, 56)
		_: return Rect2(480, 238 + i * 54, 320, 48)


func hover(pos: Vector2) -> bool:
	var local := pos - _origin()
	if page == Page.SCROLL:
		return Rect2(1050, 115, 105, 52).has_point(local)
	if page == Page.WORKSHOP:
		return _hover_workshop(local)
	for i in range(options.size()):
		if _option_rect(i).has_point(local):
			selected = i
			return true
	return false


func _hover_workshop(local: Vector2) -> bool:
	if Rect2(1050, 115, 115, 52).has_point(local):
		ws_row = -1
		return true
	if Rect2(132, 166, 1016, 30).has_point(local):
		ws_row = 0
		return true
	if Rect2(132, 200, 1016, 30).has_point(local):
		ws_row = 1
		return true
	if Rect2(270, 240, 428, 52).has_point(local):
		ws_row = 2
		ws_col = 0
		return true
	if Rect2(714, 240, 428, 52).has_point(local):
		ws_row = 2
		ws_col = 1
		return true
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var ry := 332.0 + float(ci) * 66.0
		for si in range(chain.size()):
			var r := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 48.0)
			if r.has_point(local):
				ws_row = 3 + ci
				ws_col = si
				return true
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 48.0)
			if add_r.has_point(local):
				ws_row = 3 + ci
				ws_col = chain.size()
				return true
	return false


func workshop_click(pos: Vector2, right_btn: bool = false) -> StringName:
	var local := pos - _origin()
	if Rect2(1050, 115, 115, 52).has_point(local):
		return &"close"
	if Rect2(132, 166, 1016, 30).has_point(local):
		ws_row = 0
		CustomComboManager.cycle_preset(-1 if right_btn else 1)
		queue_redraw()
		return &"preset"
	if Rect2(132, 200, 1016, 30).has_point(local):
		ws_row = 1
		CustomComboManager.cycle_hero_pack(-1 if right_btn else 1)
		queue_redraw()
		return &"hero_pack"
	if Rect2(270, 240, 428, 52).has_point(local):
		ws_row = 2
		ws_col = 0
		CustomComboManager.cycle_skill_slot(&"i", -1 if right_btn else 1)
		queue_redraw()
		return &"skill"
	if Rect2(714, 240, 428, 52).has_point(local):
		ws_row = 2
		ws_col = 1
		CustomComboManager.cycle_skill_slot(&"o", -1 if right_btn else 1)
		queue_redraw()
		return &"skill"
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var ry := 332.0 + float(ci) * 66.0
		for si in range(chain.size()):
			var r := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 48.0)
			if r.has_point(local):
				ws_row = 3 + ci
				ws_col = si
				if right_btn:
					CustomComboManager.toggle_slot_input(cid, si)
				else:
					CustomComboManager.cycle_slot_move(cid, si, 1)
				queue_redraw()
				return &"edit"
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 48.0)
			if add_r.has_point(local):
				ws_row = 3 + ci
				CustomComboManager.add_slot(cid)
				ws_col = CustomComboManager.get_editable_chain(cid).size() - 1
				queue_redraw()
				return &"edit"
	return &""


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
	if page not in [Page.SCROLL, Page.WORKSHOP] and tint.v > 0.5:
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
		if page in [Page.SCROLL, Page.WORKSHOP]:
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
		Page.WORKSHOP:
			_draw_workshop(pad)
		Page.BATTLE:
			if room_banner_time > 0.0 and not room_banner_title.is_empty():
				var ba := minf(1.0, minf(room_banner_time * 2.2, (2.4 - room_banner_time) * 4.5))
				_text(room_banner_title, 640, 148, 38, Color(IVORY, ba), _title, true)
				_text(room_banner_sub, 640, 182, 16, Color(GOLD, ba * 0.92), _body, true)
			elif wave_time > 0:
				var message := "结界已解  ·  向右前行" if _mode == 9 else "第 %d 波   清场" % cleared
				_text(message, 640, 145, 32, Color(GOLD, minf(wave_time * 5, 1)), _title, true)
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
	if bgm_ref != null and page in [Page.TITLE, Page.MODES, Page.PAUSE, Page.RESULT]:
		var bgm_caption := "♪ 配乐静音   [F7 恢复]" if bgm_ref.is_muted else ("♪ %s   [F6 切歌 · F7 静音]" % bgm_ref.get_track_label())
		var bw := _body.get_string_size(bgm_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var bx := 1184.0 - bw
		var by := 690.0 if page in [Page.PAUSE, Page.RESULT] else 655.0
		_text(bgm_caption, bx, by, 14, Color("8ea2b8") if bgm_ref.is_muted else GOLD, _body, false)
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
	elif _mode == 9:
		label += "    ·    击败首领 %d / 3" % bosses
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
	var hint := "左摇杆 移动    A 跳跃    B / RT 瞬步    X 轻击    Y 重击    LB / RB 双技    ↓ + A 下落" if pad else "A/D 移动   Space 跳跃   L 瞬步   J 轻击   K 重击   I / O 双技   C 工坊   V 换动作"
	_text(hint, 640, 574, 16, ink, _body, true)


func _draw_workshop(pad: bool) -> void:
	CustomComboManager.ensure_loaded()
	draw_rect(Rect2(-_origin(), size), Color("07142766"))
	draw_texture_rect(SCROLL_ART, Rect2(36, 12, 1208, 695), false)
	var red := Color("912d20")
	var ink := Color("232031")
	var muted := Color("5b5046")
	var cyan_ink := Color("125c73")
	_text("自 创 连 段 · 技 能 工 坊", 640, 150, 34, ink, _title, true)
	_text("返回开战  ×", 1054, 146, 17, red)

	# Row 0: Preset selector
	var r0_focus := ws_row == 0
	if r0_focus:
		draw_rect(Rect2(132, 166, 1016, 30), Color("912d2022"))
		draw_rect(Rect2(132, 166, 1016, 30), red, false, 1.5)
	_text("战斗流派", 146, 187, 17, red if r0_focus else ink, _title)
	var preset_label := String(CustomComboManager.PRESET_LABELS.get(CustomComboManager.preset_id, ""))
	_text("◀   " + preset_label + "   ▶", 640, 187, 18, red if r0_focus else ink, _body, true)

	# Row 1: Action Pack selector
	var r1_focus := ws_row == 1
	if r1_focus:
		draw_rect(Rect2(132, 200, 1016, 30), Color("125c7324"))
		draw_rect(Rect2(132, 200, 1016, 30), cyan_ink, false, 1.5)
	_text("角色动作包", 146, 221, 17, cyan_ink if r1_focus else ink, _title)
	var pack_label := String(CustomComboManager.HERO_PACK_LABELS.get(CustomComboManager.hero_pack_id, ""))
	_text("◀   " + pack_label + "   ▶", 640, 221, 17, cyan_ink if r1_focus else ink, _body, true)

	# Row 2: I / O Dual Active Skill Slots
	var r2_focus := ws_row == 2
	if r2_focus:
		draw_rect(Rect2(132, 236, 1016, 80), Color("b88b4826"))
		draw_rect(Rect2(132, 236, 1016, 80), Color("912d2088"), false, 1.2)
	_text("I / O 技能", 144, 264, 17, red if r2_focus else ink, _title)
	_text("LB / RB 释放" if pad else "按 I / O 释放", 144, 284, 12, muted)

	var slot_keys: Array[StringName] = [&"i", &"o"]
	for sk_i in range(2):
		var sk_slot: StringName = slot_keys[sk_i]
		var sk_id: StringName = CustomComboManager.get_skill_for_slot(sk_slot)
		var sk_meta: Dictionary = CustomComboManager.get_skill_meta(sk_id)
		var sk_col: Color = sk_meta.get("color", Color("46e8ff"))
		var card_x := 270.0 if sk_i == 0 else 714.0
		var sk_card := Rect2(card_x, 240.0, 428.0, 52.0)
		var sk_sel := r2_focus and ws_col == sk_i
		draw_rect(sk_card, Color("a7252024") if sk_sel else Color("f6ebd2d8"))
		draw_rect(sk_card, red if sk_sel else Color(sk_col.r * 0.65, sk_col.g * 0.65, sk_col.b * 0.65, 0.9), false, 2.2 if sk_sel else 1.2)
		# Key cap badge
		var cap_rect := Rect2(card_x + 6.0, 246.0, 46.0, 40.0)
		draw_rect(cap_rect, Color("141d31f0"))
		draw_rect(cap_rect, sk_col, false, 1.4)
		var cap_txt := ("LB" if pad else "I") if sk_i == 0 else ("RB" if pad else "O")
		_text(cap_txt, cap_rect.position.x + 23.0, cap_rect.position.y + 26.0, 17, sk_col, _title, true)
		# Name, tag, CD, desc
		var sk_name := String(sk_meta.get("name", String(sk_id)))
		var sk_tag := String(sk_meta.get("tag", ""))
		var sk_desc := String(sk_meta.get("desc", ""))
		var sk_cd := float(sk_meta.get("cd", 4.0))
		_text(sk_name, card_x + 60.0, 261.0, 16, red if sk_sel else ink, _title)
		_text(sk_tag, card_x + 178.0, 260.0, 12, cyan_ink)
		var cd_str := "CD %.1fs" % sk_cd
		var cd_w := _body.get_string_size(cd_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(cd_str, sk_card.end.x - cd_w - 10.0, 260.0, 12, muted)
		_text(sk_desc, card_x + 60.0, 282.0, 12, muted)

	var syn_label := CustomComboManager.get_skill_synergy_label()
	_text(syn_label, 706, 310, 13, red if r2_focus else cyan_ink, _body, true)

	draw_line(Vector2(138, 322), Vector2(1142, 322), Color("976f45"))

	# Rows 3..5: 3 Editable Custom Chains (1..6 steps each!)
	var active_stats_chain: Array = CustomComboManager.get_editable_chain(&"ground_light")
	var active_chain_title := String(CustomComboManager.CHAIN_LABELS[&"ground_light"])
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var row_idx := 3 + ci
		var row_focus := ws_row == row_idx
		var ry := 332.0 + float(ci) * 66.0
		if row_focus:
			active_stats_chain = chain
			active_chain_title = String(CustomComboManager.CHAIN_LABELS[cid])
			draw_rect(Rect2(132, ry - 5.0, 1016, 58.0), Color("b88b4822"))
		var cname := String(CustomComboManager.CHAIN_LABELS[cid])
		_text(cname, 144, ry + 20, 16, red if row_focus else ink, _title)
		var opener_hint := "K/Y 起手" if cid == &"ground_heavy" else ("空 J/X 起手" if cid == &"air_light" else "J/X 起手")
		_text(opener_hint, 144, ry + 40, 12, muted)

		for si in range(chain.size()):
			var step: Dictionary = chain[si]
			var card := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 48.0)
			var is_sel := row_focus and ws_col == si
			var is_heavy: bool = (step["input"] == &"attack_heavy")
			var fill_col := Color("a725202e") if is_sel else Color("f6ebd2cc")
			var border_col := red if is_sel else (Color("a2402c99") if is_heavy else Color("2a687c99"))
			draw_rect(card, fill_col)
			draw_rect(card, border_col, false, 2.2 if is_sel else 1.1)
			var key_txt := ("Y 重" if pad else "K 重") if is_heavy else ("X 轻" if pad else "J 轻")
			_text("%d · %s" % [si + 1, key_txt], card.position.x + 8, card.position.y + 16, 12, red if is_heavy else cyan_ink)
			var mv: MoveData = moves_ref.get(step["move_id"], null)
			var mname := mv.display_name.split("·")[-1] if mv != null else String(step["move_id"])
			_text(mname, card.position.x + 8, card.position.y + 37, 14, ink, _body)
			if si < chain.size() - 1:
				_text("→", card.end.x + 2, ry + 30, 14, muted)
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 48.0)
			var add_sel := row_focus and ws_col >= chain.size()
			draw_rect(add_r, Color("125c732e") if add_sel else Color("e9ddc0aa"))
			draw_rect(add_r, cyan_ink if add_sel else Color("976f4588"), false, 1.5 if add_sel else 1.0)
			_text("+增", add_r.position.x + 27, add_r.position.y + 30, 14, cyan_ink, _body, true)

	# Live Telemetry Card (Dual Skill Pair when on Row 2, else Active Custom Chain)
	draw_line(Vector2(138, 526), Vector2(1142, 526), Color("976f45"))
	if r2_focus:
		var pair_steps: Array = [
			{"move_id": CustomComboManager.skill_i_id, "input": &"skill_i"},
			{"move_id": CustomComboManager.skill_o_id, "input": &"skill_o"},
		]
		var sk_stats := CustomComboManager.compute_chain_stats(pair_steps, moves_ref)
		var sk_i_short := String(CustomComboManager.get_skill_meta(CustomComboManager.skill_i_id)["short"])
		var sk_o_short := String(CustomComboManager.get_skill_meta(CustomComboManager.skill_o_id)["short"])
		var sk_tags: Array[String] = []
		if sk_stats["breaks_guard"]:
			sk_tags.append("一轮破重甲80韧")
		if sk_stats["launcher"]:
			sk_tags.append("含挑空")
		if sk_stats["wall_bounce"]:
			sk_tags.append("含弹墙")
		if sk_stats["slam"]:
			sk_tags.append("含坠击")
		var sk_tag_str := ("   [" + " · ".join(sk_tags) + "]") if not sk_tags.is_empty() else ""
		var sk_line := "双技连携  %s + %s  |  打击 %d 段  ·  伤害 %d  ·  削韧 %d%s" % [
			sk_i_short, sk_o_short, sk_stats["hits"], sk_stats["damage"], sk_stats["poise"], sk_tag_str
		]
		_text(sk_line, 640, 553, 17, red if sk_stats["breaks_guard"] else ink, _body, true)
	else:
		var stats := CustomComboManager.compute_chain_stats(active_stats_chain, moves_ref)
		var tags: Array[String] = []
		if stats["breaks_guard"]:
			tags.append("一轮破重甲80韧")
		if stats["launcher"]:
			tags.append("含挑空")
		if stats["wall_bounce"]:
			tags.append("含弹墙")
		if stats["slam"]:
			tags.append("含坠击")
		var tag_str := ("   [" + " · ".join(tags) + "]") if not tags.is_empty() else ""
		var stat_line := "%s  |  %d 招  ·  总打击 %d 段  ·  总伤害 %d  ·  总削韧 %d%s" % [
			active_chain_title, stats["steps"], stats["hits"], stats["damage"], stats["poise"], tag_str
		]
		_text(stat_line, 640, 553, 17, red if stats["breaks_guard"] else ink, _body, true)

	var ws_hint := "↑↓ 选行   ←→ 选槽/切流派   A 换招/换技   X 切轻重   Start/B 返回" if pad else "↑↓ 选行   ←→ 选槽   J/Enter/左键 换招换技   K/右键 切轻重/反切   I/O 快切技能   +/- 增删   R 复位   Esc/C 返回"
	_text(ws_hint, 640, 583, 14, muted, _body, true)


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
