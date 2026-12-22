class_name ArenaMenu
extends Control

enum Page { TITLE, MODES, BOSS_RUSH, BATTLE, PAUSE, SCROLL, WORKSHOP, FINISH, RESULT, QUIT }
const TITLE_ART := preload("res://assets/arena/title.png")
const SCROLL_ART := preload("res://assets/arena/scroll.png")
const INK := Color("080e1c")
const IVORY := Color("fff1d1")
const GOLD := Color("e8bf79")
const RED := Color("bf332b")
const MODES := ["", "木桩练习", "疾风轻兵", "霸体重甲", "混编对决", "三连实战", "影武精英", "空战妖鸦", "高台弓手", "月湖残亭", "三圣连战", "焚灯守·铁岳", "巡天鸦·归羽", "浪人剑圣·绯月"]
const MAIN := [["三连实战", "challenge"], ["自由演武", "modes"], ["月湖残亭", "chapter"], ["三圣连战", "boss_select"], ["招式卷轴", "scroll"], ["武学构筑", "workshop"], ["退出游戏", "quit"]]
const HEAVY := {"name": "重斩三连", "kb": "K·K·K", "pad": "Y·Y·Y", "note": "崩山碎岳高破韧"}
const BOSS_RUSH_INFO := [
	{
		"action": "boss_rush", "label": "三圣连战 · Boss Rush", "title": "首章 Boss Rush · 三圣连战",
		"tag": "直线递增难度 · ×1.00 → ×1.12 → ×1.25", "color": Color("ffd28a"),
		"desc": "连续迎战全新巨型首领铁岳、归羽、绯月，血量/韧性/攻速逐战直线飙升！",
		"note": "每胜一场回复 35 生命并补满常备道具；中途败北可从当前首领重试。",
	},
	{
		"action": "boss_solo_0", "label": "单挑 · 焚灯守·铁岳", "title": "焚灯守 · 铁岳  [难度 ★☆☆]",
		"tag": "新首领模组 · 巨型烈焰守将", "color": Color("ffa65c"),
		"desc": "1.95倍巨型体型；半血狂怒触发裂地横扫与碎岩重锤交替二连。",
		"note": "场景布置双火油盆；破盆灼烧可持续锁死铁岳的韧性回充。",
	},
	{
		"action": "boss_solo_1", "label": "单挑 · 巡天鸦·归羽", "title": "巡天鸦 · 归羽  [难度 ★★☆]",
		"tag": "新首领模组 · 巨型苍穹猎影", "color": Color("88eeff"),
		"desc": "2.05倍巨型体型；全面超越铁岳，半血狂怒三连俯冲与五羽扇射，全可斩返。",
		"note": "场景布置翠竹跳垫与双灯柱；踏簧腾空、踩头破韧或瞬闪追击。",
	},
	{
		"action": "boss_solo_2", "label": "单挑 · 浪人剑圣·绯月", "title": "浪人剑圣 · 绯月  [难度 ★★★]",
		"tag": "新首领模组 · 巨型血月剑圣", "color": Color("ff617a"),
		"desc": "2.22倍巨型体型；血月二阶段居合三连、三连坠空与全屏断潮全面提速。",
		"note": "场景布置双灯柱与中央火油盆；二阶段燃起双侧火带，引其入火削韧。",
	},
]
var page := Page.TITLE
var options: Array = []
var selected := 0
var moves_ref: Dictionary = {}
var bgm_ref: BgmPlayer = null
var ws_tab := 0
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
var ink_doc: InkScrollDoc = null
var ink_rank := 0
var ink_note := ""
var scroll_preview: InkScrollView = null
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
	scroll_preview = InkScrollView.new()
	scroll_preview.visible = false
	add_child(scroll_preview)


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
	ink_doc = null
	ink_rank = 0
	ink_note = ""
	if scroll_preview != null:
		scroll_preview.visible = false


func set_ink_document(doc: InkScrollDoc, rank: int = 0) -> void:
	ink_doc = doc
	ink_rank = rank
	ink_note = ""
	if scroll_preview != null:
		scroll_preview.set_model(doc)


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
		Page.BOSS_RUSH:
			for info: Dictionary in BOSS_RUSH_INFO:
				options.append([String(info["label"]), String(info["action"])])
			options.append(["返回", "back"])
		Page.PAUSE:
			options = [["继续战斗", "resume"], ["招式卷轴", "scroll"], ["武学构筑", "workshop"], ["重新挑战", "retry"]]
			if mode == 9:
				options[3][0] = retry_label
			elif mode >= 10 and mode <= 13:
				options[3][0] = "重试当前首领"
			if mode == 1:
				options.append(["结束练习", "record"])
			options.append(["返回主菜单", "title"])
		Page.QUIT:
			options = [["留在演武场", "back"], ["确认退出", "exit"]]
		Page.RESULT:
			options = [["再战一次", "retry"], ["选择对手", "modes"], ["返回主菜单", "title"]]
			if mode == 9:
				options[0][0] = "重闯首章" if outcome == "胜利" else retry_label
				if outcome == "胜利":
					options[1] = ["首章 Boss Rush", "boss_rush"]
			elif mode >= 10 and mode <= 13:
				options[0][0] = ("重开三圣" if outcome == "胜利" else "重试当前首领") if mode == 10 else "再战此圣"
				options[1] = ["选择首领", "boss_select"]
	selected = clampi(index, 0, maxi(0, options.size() - 1))
	_sync_scroll_preview()
	queue_redraw()


func _sync_scroll_preview() -> void:
	if scroll_preview == null:
		return
	scroll_preview.visible = page == Page.RESULT and ink_doc != null
	if scroll_preview.visible:
		scroll_preview.position = _origin() + Vector2(624, 50)
		scroll_preview.size = Vector2(620, 310)
		scroll_preview.queue_redraw()


func navigate(direction: int) -> void:
	if not options.is_empty():
		selected = posmod(selected + direction, options.size())


func _origin() -> Vector2:
	return ((size - Vector2(1280, 720)) * 0.5).round()


func _option_rect(i: int) -> Rect2:
	match page:
		Page.TITLE: return Rect2(94, 280 + i * 48, 360, 44)
		Page.MODES: return Rect2(94, 206 + i * 54, 320, 46)
		Page.BOSS_RUSH: return Rect2(94, 244 + i * 57, 430, 50)
		Page.RESULT: return Rect2(72 + i * 177, 494, 164, 50)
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
	if Rect2(1044, 116, 116, 42).has_point(local):
		ws_row = -1
		return true
	if Rect2(138, 122, 134, 32).has_point(local) or Rect2(280, 122, 134, 32).has_point(local) or Rect2(422, 122, 134, 32).has_point(local):
		return true
	if ws_tab == 0:
		if Rect2(136, 198, 496, 54).has_point(local):
			ws_row = 0
			ws_col = 0
			return true
		if Rect2(648, 198, 496, 54).has_point(local):
			ws_row = 0
			ws_col = 1
			return true
		for bi in range(4):
			var ry := 268.0 + float(bi) * 63.0
			for ti in range(3):
				var r := Rect2(292.0 + float(ti) * 288.0, ry, 252.0, 50.0)
				if r.has_point(local):
					ws_row = 1 + bi
					ws_col = ti
					return true
		return false
	if ws_tab == 1:
		var lists := [ProgressionManager.CORE_ITEMS, ProgressionManager.DROP_ITEMS, ProgressionManager.BOSS_ITEMS]
		for ri in range(3):
			var ry := 204.0 + float(ri) * 108.0
			var items_arr: Array = lists[ri]
			var card_w := 238.0 if items_arr.size() == 4 else 318.0
			for ci in range(items_arr.size()):
				var r := Rect2(142.0 + float(ci) * (card_w + 16.0), ry, card_w, 68.0)
				if r.has_point(local):
					ws_row = ri
					ws_col = ci
					return true
		return false
	if Rect2(132, 166, 1016, 30).has_point(local):
		ws_row = 0
		return true
	if Rect2(132, 200, 1016, 30).has_point(local):
		ws_row = 1
		return true
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var ry := 256.0 + float(ci) * 80.0
		for si in range(chain.size()):
			var r := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 52.0)
			if r.has_point(local):
				ws_row = 2 + ci
				ws_col = si
				return true
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 52.0)
			if add_r.has_point(local):
				ws_row = 2 + ci
				ws_col = chain.size()
				return true
	return false


func workshop_click(pos: Vector2, right_btn: bool = false) -> StringName:
	var local := pos - _origin()
	if Rect2(1044, 116, 116, 42).has_point(local):
		return &"close"
	if Rect2(138, 122, 134, 32).has_point(local):
		ws_tab = 0
		ws_row = 0
		ws_col = 0
		queue_redraw()
		return &"tab"
	if Rect2(280, 122, 134, 32).has_point(local):
		ws_tab = 1
		ws_row = 0
		ws_col = 0
		queue_redraw()
		return &"tab"
	if Rect2(422, 122, 134, 32).has_point(local):
		ws_tab = 2
		ws_row = 0
		ws_col = 0
		queue_redraw()
		return &"tab"
	if ws_tab == 0:
		if Rect2(136, 198, 496, 54).has_point(local):
			ws_row = 0
			ws_col = 0
			ProgressionManager.cycle_item(-1 if right_btn else 1)
			queue_redraw()
			return &"item"
		if Rect2(648, 198, 496, 54).has_point(local):
			ws_row = 0
			ws_col = 1
			ProgressionManager.cycle_ultimate(-1 if right_btn else 1)
			queue_redraw()
			return &"ultimate"
		for bi in range(4):
			var branch_id: StringName = ProgressionManager.BRANCH_ORDER[bi]
			var nodes: Array = ProgressionManager.BRANCH_NODES[branch_id]
			var ry := 268.0 + float(bi) * 63.0
			for ti in range(3):
				var r := Rect2(292.0 + float(ti) * 288.0, ry, 252.0, 50.0)
				if r.has_point(local):
					ws_row = 1 + bi
					ws_col = ti
					ProgressionManager.unlock_node(nodes[ti])
					queue_redraw()
					return &"tree"
		return &""
	if ws_tab == 1:
		var lists := [ProgressionManager.CORE_ITEMS, ProgressionManager.DROP_ITEMS, ProgressionManager.BOSS_ITEMS]
		for ri in range(3):
			var ry := 204.0 + float(ri) * 108.0
			var items_arr: Array = lists[ri]
			var card_w := 238.0 if items_arr.size() == 4 else 318.0
			for ci in range(items_arr.size()):
				var r := Rect2(142.0 + float(ci) * (card_w + 16.0), ry, card_w, 68.0)
				if r.has_point(local):
					ws_row = ri
					ws_col = ci
					ProgressionManager.set_equipped_item(items_arr[ci])
					queue_redraw()
					return &"item"
		return &""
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
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var ry := 256.0 + float(ci) * 80.0
		for si in range(chain.size()):
			var r := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 52.0)
			if r.has_point(local):
				ws_row = 2 + ci
				ws_col = si
				if right_btn:
					CustomComboManager.toggle_slot_input(cid, si)
				else:
					CustomComboManager.cycle_slot_move(cid, si, 1)
				queue_redraw()
				return &"edit"
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 52.0)
			if add_r.has_point(local):
				ws_row = 2 + ci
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
	if page in [Page.TITLE, Page.MODES, Page.BOSS_RUSH, Page.QUIT]:
		_draw_title_art()
	elif page not in [Page.BATTLE, Page.FINISH]:
		if page in [Page.SCROLL, Page.WORKSHOP]:
			_draw_title_art()
		draw_rect(screen, Color("040917bb"))
	if page == Page.BOSS_RUSH:
		draw_rect(screen, Color("04091766"))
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
		Page.BOSS_RUSH:
			_text("三 圣 连 战", 94, 154, 64, IVORY, _title)
			_text("首 领 再 战 · 三圣轮战与单挑重温", 100, 192, 17, GOLD, _body)
			_rule(Vector2(300, 215), 394)
			_draw_boss_rush_panel()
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
		elif page == Page.BOSS_RUSH:
			hint = "方向键  选择   A 确认   B 返回" if pad else "↑  ↓   选择       Enter   确认       Esc   返回"
		elif page == Page.RESULT:
			hint = "←  →   选择       A   确认       B   返回" if pad else "←  →   选择       Enter   确认       Esc   返回"
		var centered := page not in [Page.TITLE, Page.MODES, Page.BOSS_RUSH]
		_text(hint, 640 if centered else 109, 655, 16, Color("c3cfe2"), _body, centered)
	if bgm_ref != null and page in [Page.TITLE, Page.MODES, Page.BOSS_RUSH, Page.PAUSE, Page.RESULT]:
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


func _wrap_text(value: String, x: float, y: float, px: int, tint: Color, max_chars: int, font: Font = _body) -> float:
	var punct := "，。；：、！？）》"
	var cursor := 0
	var yy := y
	while cursor < value.length():
		var end := mini(cursor + max_chars, value.length())
		while end < value.length() and punct.find(value.substr(end, 1)) >= 0:
			end += 1
		_text(value.substr(cursor, end - cursor), x, yy, px, tint, font)
		cursor = end
		yy += float(px) + 7.0
	return yy


func _draw_boss_rush_panel() -> void:
	var panel := Rect2(570, 196, 610, 418)
	draw_rect(panel, Color("050d1bf0"))
	draw_rect(panel, Color("d6ae70c8"), false, 1.4)
	for corner in [panel.position, Vector2(panel.end.x, panel.position.y), Vector2(panel.position.x, panel.end.y), panel.end]:
		_diamond(corner, 4, GOLD)
	if selected >= BOSS_RUSH_INFO.size():
		_text("首 领 再 战", 610, 250, 31, GOLD, _title)
		_text("三圣连战 / 单挑重温", 612, 278, 15, Color("c8d8e8"))
		_rule(Vector2(875, 301), 512)
		_text("选择左侧首领即可直接进入强化单挑。", 612, 342, 20, IVORY, _title)
		_text("单挑模式不受首章关卡进度限制，可反复挑战与练习。", 612, 376, 15, Color("c8d8e8"))
		_text("三圣连战按 铁岳 → 归羽 → 绯月 顺序连续决战。", 612, 408, 15, Color("c8d8e8"))
		return
	var info: Dictionary = BOSS_RUSH_INFO[selected]
	if selected == 0:
		_text(String(info["title"]), 610, 250, 30, GOLD, _title)
		var cleared_tag := "  ·  首章已破" if ProgressionManager.chapter1_cleared else ""
		_text(String(info["tag"]) + cleared_tag, 612, 278, 14, Color("c8d8e8"))
		draw_line(Vector2(612, 296), Vector2(1150, 296), Color("976f45"))
		var stars := ["★☆☆", "★★☆", "★★★"]
		for bi in range(3):
			var y := 338.0 + float(bi) * 71.0
			var col: Color = ChapterBoss.COLORS[bi]
			draw_rect(Rect2(612, y - 25, 6, 58), col)
			_text("%s   %s" % [ChapterBoss.NAMES[bi], stars[bi]], 634, y, 23, IVORY, _title)
			_text(ChapterBoss.HINTS[bi], 634, y + 21, 14, Color("d5deea"))
			var r_hp := ChapterBoss.get_rush_hp(bi, bi)
			var r_poise := ChapterBoss.get_rush_poise(bi, bi)
			var r_mult := ChapterBoss.RUSH_HP_MULTS[bi]
			_text("连战生命 %d  ·  韧性 %d  ·  升压 ×%.2f  ·  体型 %.1f×" % [r_hp, r_poise, r_mult, ChapterBoss.BOSS_IDLE_PIXEL_HEIGHTS[bi] * ChapterBoss.SPRITE_SCALE_BY_KIND[bi] / 95.6], 634, y + 40, 12, col.lightened(0.18))
		_text(String(info["desc"]), 612, 556, 14, IVORY)
		_text(String(info["note"]), 612, 583, 13, GOLD)
		return
	var idx := clampi(selected - 1, 0, 2)
	var tint: Color = ChapterBoss.COLORS[idx]
	_text(String(info["tag"]), 614, 244, 15, tint.lightened(0.1), _title)
	_text(String(info["title"]), 612, 296, 38, IVORY, _title)
	draw_line(Vector2(612, 314), Vector2(1150, 314), Color("976f45"))
	_text(ChapterBoss.HINTS[idx], 612, 348, 17, IVORY)
	draw_rect(Rect2(612, 368, 536, 44), Color(tint.r, tint.g, tint.b, 0.13))
	draw_rect(Rect2(612, 368, 536, 44), Color(tint.r, tint.g, tint.b, 0.58), false, 1.1)
	_text("生命 %d" % ChapterBoss.MAX_HP_BY_KIND[idx], 630, 396, 20, IVORY, _title)
	_text("韧性 %d" % ChapterBoss.MAX_POISE_BY_KIND[idx], 766, 396, 20, IVORY, _title)
	_text("速度 %.0f" % ChapterBoss.MOVE_SPEED_BY_KIND[idx], 898, 396, 20, IVORY, _title)
	_text("身高 %.1f×" % (ChapterBoss.BOSS_IDLE_PIXEL_HEIGHTS[idx] * ChapterBoss.SPRITE_SCALE_BY_KIND[idx] / 95.6), 1012, 396, 20, tint.lightened(0.2), _title)
	_text("强 化 机 制", 612, 440, 16, GOLD, _title)
	var next_y := _wrap_text(String(info["desc"]), 612, 464, 15, IVORY, 34)
	_text("战 术 提 示", 612, next_y + 9.0, 15, GOLD, _title)
	_wrap_text(String(info["note"]), 612, next_y + 30.0, 14, Color("cfdbe8"), 35)
	_text("击破后永久解锁专属必杀与首领遗物", 612, 597, 13, tint.lightened(0.16))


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
	var title_option := page in [Page.TITLE, Page.MODES, Page.BOSS_RUSH]
	var font_size := 20 if page == Page.RESULT else (28 if page == Page.BOSS_RUSH else (31 if title_option else 26))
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
	elif _mode == 10:
		label += "    ·    已破 %d / 3 圣" % bosses
	elif _mode >= 11 and _mode <= 13:
		label += "    ·    强化首领再战"
	_text(label, 72, 95, 19, GOLD, _body)
	_text(outcome, 68, 190, 82, Color("ff8d77") if outcome == "败北" else IVORY, _title)
	_rule(Vector2(324, 215), 502)
	var kill_label := "击破首领" if _mode >= 10 and _mode <= 13 else "击败对手"
	var kill_value := ("%d / 3" % bosses if _mode == 10 else str(kills)) if _mode >= 10 and _mode <= 13 else str(kills)
	var stats := [["战斗用时", _duration()], [kill_label, kill_value], ["最高连击", str(best_combo)], ["极限闪避", str(dodges)]]
	for i in range(stats.size()):
		var x := 88.0 + float(i % 2) * 258.0
		var y := 278.0 + float(i / 2) * 91.0
		_text(stats[i][0], x, y, 17, GOLD, _body)
		_text(stats[i][1], x, y + 44.0, 38, IVORY, _numbers)
	draw_line(Vector2(72, 452), Vector2(576, 452), Color("e6ba7755"))
	if ink_doc != null:
		var t := ink_doc.tally
		var stats_line := "招式 %d 击  ·  破韧 %d  ·  拼刀 %d  ·  弹箭 %d  ·  处决 %d" % [
			t.total_hits(), t.poise_breaks, t.blade_clashes, t.projectile_deflects, t.executions
		]
		_text(stats_line, 76, 469, 14, Color("b9c8d9"), _body)
		_draw_scroll_appraisal(ink_doc)


func _grade_color(doc: InkScrollDoc) -> Color:
	match doc.grade:
		InkScrollDoc.Grade.DIVINE:
			return Color("ff9b7e")
		InkScrollDoc.Grade.EXQUISITE:
			return Color("f0cb7e")
		InkScrollDoc.Grade.SKILLED:
			return Color("78cfbf")
		_:
			return Color("9eb2c8")


func _draw_scroll_appraisal(doc: InkScrollDoc) -> void:
	var cx := 934.0
	var tint := _grade_color(doc)
	_text("墨 卷 题 品  ·  " + doc.grade_label(), cx, 414, 31, tint, _title, true)
	_text("卷分 %d / 100    %s" % [doc.score, doc.outcome], cx, 443, 15, GOLD, _body, true)
	var t := doc.tally
	draw_line(Vector2(650, 458), Vector2(1218, 458), Color("e6ba7755"))
	var line_a := "招式覆盖 %d / 6      最高连段 %d      守势 %d" % [t.distinct_hit_families(), t.max_combo, t.defense_events()]
	var line_b := "终式 %d      墨损 %d      用时 %s" % [t.finisher_events(), t.damage_taken, _duration()]
	_text(line_a, cx, 484, 15, Color("d5deea"), _body, true)
	_text(line_b, cx, 508, 15, Color("d5deea"), _body, true)
	var archive_line := ""
	var archive_tint := Color("8ea2b8")
	if ink_rank > 0:
		archive_line = "已入藏卷阁  ·  第 %d 席" % ink_rank
		archive_tint = GOLD
	elif doc.victory and not doc.gallery_key.is_empty():
		archive_line = "本卷未入前三  ·  再战可刷新墨卷"
	elif doc.victory:
		archive_line = "演武留痕  ·  不入藏卷阁"
	else:
		archive_line = "此卷未入藏  ·  胜利之卷方可留阁"
	_text(archive_line, cx, 552, 16, archive_tint, _title, true)
	var action_line := ink_note if not ink_note.is_empty() else "P  导出高清墨卷 PNG"
	_text(action_line, cx, 582, 14, GOLD if ink_note.is_empty() else Color("8fe0c6"), _body, true)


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
	ProgressionManager.ensure_loaded()
	draw_rect(Rect2(-_origin(), size), Color("07142766"))
	draw_texture_rect(SCROLL_ART, Rect2(36, 12, 1208, 695), false)
	var red := Color("912d20")
	var ink := Color("232031")
	var muted := Color("5b5046")
	var cyan_ink := Color("125c73")
	var jade_ink := Color("156b4d")

	# 3 Header Tabs & Close button
	var tabs := [["武学招式树", red], ["物品行囊", jade_ink], ["自创连段", cyan_ink]]
	for ti in range(3):
		var tr := Rect2(138.0 + float(ti) * 142.0, 122.0, 134.0, 32.0)
		var tcol: Color = tabs[ti][1]
		draw_rect(tr, tcol if ws_tab == ti else Color("e9ddc0cc"))
		draw_rect(tr, tcol, false, 1.5)
		_text(String(tabs[ti][0]), tr.get_center().x, 144, 15, IVORY if ws_tab == ti else ink, _title, true)

	var titles := ["武 学 构 筑 树", "物 品 行 囊 · 藏 品", "自 创 连 段 工 坊"]
	_text(titles[clampi(ws_tab, 0, 2)], 790, 148, 28, ink, _title, true)
	_text("返回开战  ×", 1054, 145, 17, red)

	if ws_tab == 0:
		_draw_skill_tree_tab(pad, red, ink, muted, cyan_ink, jade_ink)
	elif ws_tab == 1:
		_draw_item_bag_tab(pad, red, ink, muted, cyan_ink, jade_ink)
	else:
		_draw_custom_combo_tab(pad, red, ink, muted, cyan_ink)


func _draw_skill_tree_tab(pad: bool, red: Color, ink: Color, muted: Color, cyan_ink: Color, jade_ink: Color) -> void:
	var lv := ProgressionManager.level
	var xp_cur := ProgressionManager.xp
	var xp_req := ProgressionManager.xp_needed_for_next_level()
	var pts := ProgressionManager.skill_points
	draw_rect(Rect2(136, 162, 1008, 28), Color("e6d7b4cc"))
	draw_rect(Rect2(136, 162, 1008, 28), Color("976f45aa"), false, 1.0)
	_text("悟剑 Lv.%d  （零数值膨胀 · 升级仅获招式点）" % lv, 148, 181, 14, ink, _title)
	var xp_bar := Rect2(500, 170, 190, 12)
	draw_rect(xp_bar, Color("202230cc"))
	var xp_ratio := 1.0 if xp_req <= 0 else clampf(float(xp_cur) / float(xp_req), 0.0, 1.0)
	draw_rect(Rect2(xp_bar.position.x + 1, xp_bar.position.y + 1, (xp_bar.size.x - 2) * xp_ratio, xp_bar.size.y - 2), Color("d99a32"))
	var xp_lbl := "已满级" if xp_req <= 0 else "%d / %d XP" % [xp_cur, xp_req]
	_text(xp_lbl, 700, 181, 12, muted)
	var pt_col := red if pts > 0 else muted
	_text("可用招式点: %d    (已习得 %d/12)" % [pts, ProgressionManager.get_unlocked_node_count()], 820, 181, 14, pt_col, _title)

	# Row 0: I (Quick Item) & O (Replaceable Boss Ultimate)
	var r0_focus := ws_row == 0
	var item_id := ProgressionManager.equipped_item_id
	var item_meta := ProgressionManager.get_item_meta(item_id)
	var item_col: Color = item_meta.get("color", Color("54f0a8"))
	var i_card := Rect2(136, 198, 496, 54)
	var i_sel := r0_focus and ws_col == 0
	draw_rect(i_card, Color("a7252024") if i_sel else Color("f6ebd2e0"))
	draw_rect(i_card, red if i_sel else jade_ink, false, 2.2 if i_sel else 1.2)
	var i_cap := Rect2(144, 204, 48, 42)
	draw_rect(i_cap, Color("141d31f0"))
	draw_rect(i_cap, item_col, false, 1.4)
	_text("LB" if pad else "I", i_cap.get_center().x, 231, 17, item_col, _title, true)
	_text("道具 · %s  (×%d)" % [String(item_meta["name"]), ProgressionManager.get_item_charges(item_id)], 202, 220, 16, red if i_sel else ink, _title)
	_text(String(item_meta["tag"]) + "   ◀ 按 I / 切行囊 ▶", 202, 241, 12, jade_ink)

	var ult_id := ProgressionManager.equipped_ultimate_id
	var ult_meta := ProgressionManager.get_ultimate_meta(ult_id)
	var ult_col: Color = ult_meta.get("color", Color("ff4d6d"))
	var unlocked_ults := ProgressionManager.get_unlocked_ultimates_list()
	var o_card := Rect2(648, 198, 496, 54)
	var o_sel := r0_focus and ws_col == 1
	draw_rect(o_card, Color("a7252024") if o_sel else Color("f6ebd2e0"))
	draw_rect(o_card, red if o_sel else Color("8a2436"), false, 2.2 if o_sel else 1.2)
	var o_cap := Rect2(656, 204, 48, 42)
	draw_rect(o_cap, Color("141d31f0"))
	draw_rect(o_cap, ult_col, false, 1.4)
	_text("RB" if pad else "O", o_cap.get_center().x, 231, 17, ult_col, _title, true)
	_text("必杀 · %s" % String(ult_meta["name"]), 714, 220, 16, red if o_sel else ink, _title)
	_text("已解锁 %d/4 首领必杀   ◀ 按 O / 点击替换 ▶" % unlocked_ults.size(), 714, 241, 12, red if unlocked_ults.size() > 1 else muted)

	# Rows 1..4: 4 Branches x 3 Tiers Visual Skill Tree
	var detail_title := ""
	var detail_desc := ""
	var detail_extra := ""
	for bi in range(4):
		var branch_id: StringName = ProgressionManager.BRANCH_ORDER[bi]
		var b_meta: Dictionary = ProgressionManager.BRANCH_META[branch_id]
		var nodes: Array = ProgressionManager.BRANCH_NODES[branch_id]
		var ry := 268.0 + float(bi) * 63.0
		var row_focus := ws_row == 1 + bi
		if row_focus:
			draw_rect(Rect2(132, ry - 4.0, 1016, 58.0), Color("b88b4822"))
		_text(String(b_meta["name"]), 142, ry + 22, 16, red if row_focus else ink, _title)
		_text(String(b_meta["tag"]), 142, ry + 42, 12, muted)

		for ti in range(3):
			var nid: StringName = nodes[ti]
			var cfg: Dictionary = ProgressionManager.TREE_NODES[nid]
			var learned := ProgressionManager.is_node_unlocked(nid)
			var can_learn := ProgressionManager.can_unlock_node(nid)
			var card := Rect2(292.0 + float(ti) * 288.0, ry, 252.0, 50.0)
			var is_sel := row_focus and ws_col == ti

			if ti < 2:
				var line_col := jade_ink if learned else Color("8a786088")
				var ly := ry + 25.0
				draw_line(Vector2(card.end.x, ly), Vector2(card.end.x + 36.0, ly), line_col, 2.5 if learned else 1.5)
				_text("▶", card.end.x + 22.0, ly + 5.0, 12, line_col)

			var fill_col := Color("d7edd8e8") if learned else (Color("d8f3f9e8") if can_learn else Color("ede2c8bb"))
			if is_sel:
				fill_col = Color("f9dcc8f0")
			var border_col := red if is_sel else (jade_ink if learned else (cyan_ink if can_learn else Color("8c7d6b99")))
			draw_rect(card, fill_col)
			draw_rect(card, border_col, false, 2.4 if is_sel else (1.8 if (learned or can_learn) else 1.0))

			var status_txt := "✓ 已习得" if learned else ("★ 可学 %d点" % int(cfg["cost"]) if can_learn else ("需前置 · %d点" % int(cfg["cost"]) if cfg["parent"] != &"" and not ProgressionManager.is_node_unlocked(cfg["parent"]) else "需 %d点" % int(cfg["cost"])))
			var st_col := jade_ink if learned else (red if can_learn else muted)
			_text(String(cfg["name"]), card.position.x + 10, card.position.y + 20, 15, ink if (learned or can_learn or is_sel) else muted, _title)
			_text(String(cfg["input"]), card.position.x + 10, card.position.y + 40, 13, red if (learned or can_learn) else muted)
			var sw := _body.get_string_size(status_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_text(status_txt, card.end.x - sw - 8.0, card.position.y + 40, 12, st_col)

			if is_sel:
				detail_title = "%s  [%s]" % [String(cfg["name"]), String(cfg["input"])]
				detail_desc = String(cfg["desc"])
				detail_extra = "已习得" if learned else ("按 Enter / 左键消耗 %d 点习得" % int(cfg["cost"]) if can_learn else "需先习得前置节点或升级获取招式点")

	draw_line(Vector2(138, 526), Vector2(1142, 526), Color("976f45"))
	if r0_focus:
		if ws_col == 0:
			detail_title = "I 键道具 · %s" % String(item_meta["name"])
			detail_desc = String(item_meta["desc"])
			detail_extra = "%s · 剩余 %d 次（战斗中按 Q 快捷轮切已拥有道具）" % [String(item_meta.get("source", "")), ProgressionManager.get_item_charges(item_id)]
		else:
			detail_title = "O 键必杀 · %s" % String(ult_meta["name"])
			detail_desc = String(ult_meta["desc"])
			var next_locked := ""
			for uid: StringName in ProgressionManager.ULTIMATE_ORDER:
				if not ProgressionManager.is_ultimate_unlocked(uid):
					next_locked = String(ProgressionManager.ULTIMATE_META[uid]["unlock_hint"])
					break
			detail_extra = "剑意满 100% 释放" + ("" if next_locked.is_empty() else " · 下一个解锁：" + next_locked)
	if detail_title.is_empty():
		detail_title = "基础招式天生自带：J·J·J / J·K 挑空 / K 重斩 / 空 J·J / 瞬步刺 / 极限一闪"
		detail_desc = "选择树节点按 Enter 研习高段数招式 · 升级不膨胀数值"
	_text("%s   |   %s" % [detail_title, detail_desc], 640, 550, 15, ink, _body, true)
	if not detail_extra.is_empty():
		_text(detail_extra, 640, 571, 13, red, _body, true)
	var ws_hint := "↑↓←→ 选节点   A 研习/切换   Start/B 返回" if pad else "↑↓←→ 选节点   Enter/J 研习   I/O 快切   R 洗点   Tab 切行囊/连段   Esc/C 返回"
	_text(ws_hint, 640, 593, 13, muted, _body, true)


func _draw_item_bag_tab(_pad: bool, red: Color, ink: Color, muted: Color, cyan_ink: Color, jade_ink: Color) -> void:
	var sections := [
		{"title": "常备战术道具（茶龛自动补满）", "items": ProgressionManager.CORE_ITEMS, "accent": jade_ink},
		{"title": "场景掉落奇物（打碎灯笼柱 / 火油盆 / 障子门获得 · 一次性消耗）", "items": ProgressionManager.DROP_ITEMS, "accent": Color("b86416")},
		{"title": "首领专属遗物（击败三场首领永久解锁 · 装配至 I 键）", "items": ProgressionManager.BOSS_ITEMS, "accent": red},
	]
	var sel_id: StringName = ProgressionManager.equipped_item_id
	for ri in range(3):
		var sec: Dictionary = sections[ri]
		var sy := 178.0 + float(ri) * 108.0
		_text(String(sec["title"]), 142, sy + 14, 15, sec["accent"], _title)
		var items_arr: Array = sec["items"]
		var card_w := 238.0 if items_arr.size() == 4 else 318.0
		var ry := 204.0 + float(ri) * 108.0
		for ci in range(items_arr.size()):
			var iid: StringName = items_arr[ci]
			var meta := ProgressionManager.get_item_meta(iid)
			var unlocked := ProgressionManager.is_item_unlocked(iid)
			var charges := ProgressionManager.get_item_charges(iid)
			var equipped := ProgressionManager.equipped_item_id == iid
			var is_sel := ws_row == ri and ws_col == ci
			if is_sel:
				sel_id = iid
			var card := Rect2(142.0 + float(ci) * (card_w + 16.0), ry, card_w, 68.0)
			var fill_col := Color("f8dcc8f0") if is_sel else (Color("d7edd8e4") if equipped else (Color("f6ebd2d8") if unlocked else Color("e6dec899")))
			var border_col := red if is_sel else (jade_ink if equipped else (cyan_ink if unlocked else Color("8c7d6b88")))
			draw_rect(card, fill_col)
			draw_rect(card, border_col, false, 2.4 if (is_sel or equipped) else 1.1)
			var dot_col: Color = meta.get("color", cyan_ink)
			draw_rect(Rect2(card.position.x + 8, card.position.y + 10, 6, 48), dot_col if unlocked else Color("88827a88"))
			_text(String(meta["name"]), card.position.x + 22, card.position.y + 26, 15, ink if unlocked else muted, _title)
			_text(String(meta["tag"]), card.position.x + 22, card.position.y + 46, 12, cyan_ink if unlocked else muted)
			var st_str := "★ 已装配 ×%d" % charges if equipped else ("库存 ×%d" % charges if unlocked else ("未拾取" if meta["category"] == &"drop" else "首领未破"))
			var st_col := red if equipped else (jade_ink if unlocked else muted)
			var sw := _body.get_string_size(st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
			_text(st_str, card.end.x - sw - 8.0, card.position.y + 62, 12, st_col)

	draw_line(Vector2(138, 526), Vector2(1142, 526), Color("976f45"))
	var sm := ProgressionManager.get_item_meta(sel_id)
	_text("%s   |   %s" % [String(sm["name"]), String(sm["desc"])], 640, 550, 15, ink, _body, true)
	_text("来源：%s   ·   战斗中按 Q 可直接轮切所有有库存道具" % String(sm.get("source", "")), 640, 571, 13, red, _body, true)
	_text("↑↓←→ 浏览行囊   Enter / 左键 装配至 I 键   Tab 切换武学树 / 自创连段   Esc / C 返回", 640, 593, 13, muted, _body, true)


func _draw_custom_combo_tab(pad: bool, red: Color, ink: Color, muted: Color, cyan_ink: Color) -> void:
	var r0_focus := ws_row == 0
	if r0_focus:
		draw_rect(Rect2(132, 166, 1016, 30), Color("912d2022"))
		draw_rect(Rect2(132, 166, 1016, 30), red, false, 1.5)
	_text("战斗流派", 146, 187, 17, red if r0_focus else ink, _title)
	var preset_label := String(CustomComboManager.PRESET_LABELS.get(CustomComboManager.preset_id, ""))
	_text("◀   " + preset_label + "   ▶", 640, 187, 18, red if r0_focus else ink, _body, true)

	var r1_focus := ws_row == 1
	if r1_focus:
		draw_rect(Rect2(132, 200, 1016, 30), Color("125c7324"))
		draw_rect(Rect2(132, 200, 1016, 30), cyan_ink, false, 1.5)
	_text("角色动作包", 146, 221, 17, cyan_ink if r1_focus else ink, _title)
	var pack_label := String(CustomComboManager.HERO_PACK_LABELS.get(CustomComboManager.hero_pack_id, ""))
	_text("◀   " + pack_label + "   ▶", 640, 221, 17, cyan_ink if r1_focus else ink, _body, true)

	draw_line(Vector2(138, 240), Vector2(1142, 240), Color("976f45"))

	var active_stats_chain: Array = CustomComboManager.get_editable_chain(&"ground_light")
	var active_chain_title := String(CustomComboManager.CHAIN_LABELS[&"ground_light"])
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var row_idx := 2 + ci
		var row_focus := ws_row == row_idx
		var ry := 256.0 + float(ci) * 80.0
		if row_focus:
			active_stats_chain = chain
			active_chain_title = String(CustomComboManager.CHAIN_LABELS[cid])
			draw_rect(Rect2(132, ry - 6.0, 1016, 64.0), Color("b88b4822"))
		var cname := String(CustomComboManager.CHAIN_LABELS[cid])
		_text(cname, 144, ry + 22, 16, red if row_focus else ink, _title)
		var opener_hint := "K/Y 起手" if cid == &"ground_heavy" else ("空 J/X 起手" if cid == &"air_light" else "J/X 起手")
		_text(opener_hint, 144, ry + 42, 12, muted)

		for si in range(chain.size()):
			var step: Dictionary = chain[si]
			var card := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 52.0)
			var is_sel := row_focus and ws_col == si
			var is_heavy: bool = (step["input"] == &"attack_heavy")
			var fill_col := Color("a725202e") if is_sel else Color("f6ebd2cc")
			var border_col := red if is_sel else (Color("a2402c99") if is_heavy else Color("2a687c99"))
			draw_rect(card, fill_col)
			draw_rect(card, border_col, false, 2.2 if is_sel else 1.1)
			var key_txt := ("Y 重" if pad else "K 重") if is_heavy else ("X 轻" if pad else "J 轻")
			_text("%d · %s" % [si + 1, key_txt], card.position.x + 8, card.position.y + 18, 12, red if is_heavy else cyan_ink)
			var mv: MoveData = moves_ref.get(step["move_id"], null)
			var mname := mv.display_name.split("·")[-1] if mv != null else String(step["move_id"])
			_text(mname, card.position.x + 8, card.position.y + 40, 14, ink, _body)
			if si < chain.size() - 1:
				_text("→", card.end.x + 2, ry + 32, 14, muted)
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 52.0)
			var add_sel := row_focus and ws_col >= chain.size()
			draw_rect(add_r, Color("125c732e") if add_sel else Color("e9ddc0aa"))
			draw_rect(add_r, cyan_ink if add_sel else Color("976f4588"), false, 1.5 if add_sel else 1.0)
			_text("+增", add_r.position.x + 27, add_r.position.y + 32, 14, cyan_ink, _body, true)

	draw_line(Vector2(138, 526), Vector2(1142, 526), Color("976f45"))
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
	var ws_hint := "↑↓ 选行   ←→ 选槽   A 换招   X 切轻重   Start/B 返回" if pad else "↑↓ 选行   ←→ 选槽   J/Enter 换招   K 切轻重   +/- 增删   R 复位   Tab 切武学树/行囊   Esc/C 返回"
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
