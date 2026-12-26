class_name ArenaMenu
extends Control

enum Page { TITLE, MODES, BOSS_RUSH, BATTLE, PAUSE, SCROLL, WORKSHOP, FINISH, RESULT, QUIT, SETTINGS, MAP_SELECT, TRIAL_SELECT, INK_GALLERY, TRAINING_SELECT }
const TITLE_ART := preload("res://assets/arena/title.png")
const SCROLL_ART := preload("res://assets/arena/scroll.png")
const INK := Color("080e1c")
const IVORY := Color("fff1d1")
const GOLD := Color("e8bf79")
const RED := Color("bf332b")
const MODES := ["", "木桩练习", "疾风轻兵", "霸体重甲", "混编对决", "三连实战", "影武精英", "空战妖鸦", "高台弓手", "月湖残亭", "三圣连战", "焚灯守·铁岳", "巡天鸦·归羽", "浪人剑圣·绯月"]
const MAIN := [["三连实战", "challenge"], ["自由演武", "modes"], ["月湖残亭", "chapter"], ["三圣连战", "boss_select"], ["临帖", "trial_select"], ["战场舆图", "map_select"], ["招式卷轴", "scroll"], ["武学构筑", "workshop"], ["系统设置", "settings"], ["墨卷回廊", "ink_gallery"], ["退出游戏", "quit"]]
const GALLERY_BUCKET_LABELS := ["三圣连战", "焚灯守 · 铁岳", "巡天鸦 · 归羽", "浪人剑圣 · 绯月", "月湖残亭 · 首章", "临帖 · 矢雨帖", "临帖 · 业火帖", "临帖 · 双影帖", "临帖 · 踏云帖", "临帖 · 残心帖", "自由演武", "临帖 · 无常帖"]
const GALLERY_EMPTY_GUIDES := [
	"通关三圣连战后，前三幅胜卷入藏此处", "击败焚灯守·铁岳后入藏", "击败巡天鸦·归羽后入藏", "击败浪人剑圣·绯月后入藏",
	"通关月湖残亭十五关后入藏", "通关此帖后入藏临帖卷阁", "通关此帖后入藏临帖卷阁", "通关此帖后入藏临帖卷阁",
	"通关此帖后入藏临帖卷阁", "通关此帖后入藏临帖卷阁", "自由演武只在结算页留痕，不入藏卷阁", "通关此帖后入藏临帖卷阁",
]
const MAP_CARD_SIZE := Vector2(326.0, 196.0)
const HEAVY := {"name": "重斩三连", "kb": "", "pad": "Y·Y·Y", "note": "崩山碎岳高破韧"}
const BOSS_RUSH_INFO := [
	{
		"action": "boss_rush", "bucket": "boss_rush", "label": "三圣连战 · Boss Rush", "title": "首章 Boss Rush · 三圣连战",
		"tag": "直线递增难度 · ×1.00 → ×1.12 → ×1.25", "color": Color("ffd28a"),
		"desc": "连续迎战全新巨型首领铁岳、归羽、绯月，血量/韧性/攻速逐战直线飙升！",
		"note": "每胜一场回复 35 生命并补满常备道具；中途败北可从当前首领重试。",
	},
	{
		"action": "boss_solo_0", "bucket": "boss_0", "label": "单挑 · 焚灯守·铁岳", "title": "焚灯守 · 铁岳  [难度 ★☆☆]",
		"tag": "新首领模组 · 巨型烈焰守将", "color": Color("ffa65c"),
		"desc": "1.95倍巨型体型；半血狂怒触发裂地横扫与碎岩重锤交替二连。",
		"note": "场景布置双火油盆；破盆灼烧可持续锁死铁岳的韧性回充。",
	},
	{
		"action": "boss_solo_1", "bucket": "boss_1", "label": "单挑 · 巡天鸦·归羽", "title": "巡天鸦 · 归羽  [难度 ★★☆]",
		"tag": "新首领模组 · 巨型苍穹猎影", "color": Color("88eeff"),
		"desc": "2.05倍巨型体型；全面超越铁岳，半血狂怒三连俯冲与五羽扇射，全可斩返。",
		"note": "场景布置翠竹跳垫与双灯柱；踏簧腾空、踩头破韧或瞬闪追击。",
	},
	{
		"action": "boss_solo_2", "bucket": "boss_2", "label": "单挑 · 浪人剑圣·绯月", "title": "浪人剑圣 · 绯月  [难度 ★★★]",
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
var ws_hover_preset := -1
var ws_hover_respec := false
var settings_tab: int = 0
var settings_row: int = 0
var settings_capturing_action: StringName = &""
var settings_notice: String = ""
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
var gallery_bucket := 0
var gallery_index := 0
var gallery_docs: Array = []
var gallery_doc: InkScrollDoc = null
var gallery_note := ""
var gallery_skipped := 0
var gallery_hover_bucket := -1
var _ink_gallery_last_bucket := 0
var scroll_preview: InkScrollView = null
var _scroll_moves_cache: Dictionary = {}
var _scroll_graph_cache: ComboGraphData = null
var _mode := 1
var _age := 0.0
var _clock := 0.0
var _title := SystemFont.new()
var _body := SystemFont.new()
var _numbers := SystemFont.new()
var _map_previews: Dictionary = {}
var moon_selection: StringName = &""
var trial_id_view: StringName = &""
var trial_earned_seals: Array[StringName] = []
var trial_new_seals: Array[StringName] = []
var training_progress: Dictionary = {}
var training_id_view: StringName = &""
var selected_chapter_id: StringName = ChapterLibrary.DEFAULT_CHAPTER_ID


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_title.font_names = ["LXGW WenKai", "KaiTi", "STKaiti", "Noto Serif CJK SC", "SimSun"]
	_title.font_weight = 700
	_body.font_names = ["Source Han Serif SC", "Noto Serif SC", "Noto Serif CJK SC", "Microsoft YaHei UI", "PingFang SC"]
	_body.font_weight = 600
	_numbers.font_names = ["Georgia", "Times New Roman", "DejaVu Serif"]
	for map_id: StringName in ArenaMapLibrary.MAP_ORDER:
		var preview_path := String(ArenaMapLibrary.get_map(map_id).get("preview", ""))
		if ResourceLoader.exists(preview_path):
			var preview: Resource = load(preview_path)
			if preview is Texture2D:
				_map_previews[map_id] = preview as Texture2D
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


func _chapter_option_label() -> String:
	return "霜烬古驿 · 二章" if selected_chapter_id == &"chapter2" else "月湖残亭"


func sync_title_chapter_option() -> void:
	if page == Page.TITLE and options.size() > 2 and options[2] is Array and options[2].size() >= 2 and String(options[2][1]) == "chapter":
		options[2][0] = _chapter_option_label()


func open(next: Page, index: int, mode: int) -> void:
	page = next
	_mode = mode
	_age = 0
	options = []
	match page:
		Page.TITLE:
			for item in MAIN:
				options.append(item.duplicate())
			sync_title_chapter_option()
		Page.MODES:
			for i in [1, 2, 3, 4, 6, 7, 8]:
				options.append([MODES[i], str(i)])
			options.append(["返回", "back"])
		Page.BOSS_RUSH:
			for info: Dictionary in BOSS_RUSH_INFO:
				options.append([String(info["label"]), String(info["action"])])
			# Wave 7 moon-edict cycle row: sits after the four boss entries and
			# before 返回, so boss_solo indices 1..3 are unchanged.
			options.append(["月令 · %s" % MoonLibrary.selection_label(moon_selection), "moon_cycle"])
			# 拆招谱 entry: sits after moon_cycle (index 5) and before 返回 (6).
			options.append(["拆招谱", "training_select"])
			options.append(["返回", "back"])
		Page.PAUSE:
			# Trial runs (wave mode 0) must not open the workshop: hide the
			# entry entirely so keyboard/mouse navigation skips it. ArenaSession
			# post-processes PAUSE by retry action and guards _workshop().
			var in_trial := mode == 0 or not trial_id_view.is_empty()
			options = [["继续战斗", "resume"], ["招式卷轴", "scroll"]]
			if not in_trial:
				options.append(["武学构筑", "workshop"])
			options.append(["重新挑战", "retry"])
			var retry_idx := options.size() - 1
			if in_trial:
				options[retry_idx][0] = "重试此帖"
			elif mode == 9:
				options[retry_idx][0] = retry_label
			elif mode >= 10 and mode <= 13:
				options[retry_idx][0] = "重试当前首领"
			options.append(["系统设置", "settings"])
			if mode == 1:
				options.append(["结束练习", "record"])
			options.append(["返回主菜单", "title"])
		Page.SETTINGS:
			pass
		Page.QUIT:
			options = [["留在演武场", "back"], ["确认退出", "exit"]]
		Page.MAP_SELECT:
			for map_id: StringName in ArenaMapLibrary.MAP_ORDER:
				var map_def := ArenaMapLibrary.get_map(map_id)
				options.append([String(map_def["title"]), String(map_id)])
		Page.TRIAL_SELECT:
			for trial_id: StringName in TrialLibrary.TRIAL_ORDER:
				var tdef := TrialLibrary.get_trial(trial_id)
				options.append([String(tdef.get("title", "")), String(trial_id)])
		Page.INK_GALLERY:
			pass
		Page.TRAINING_SELECT:
			var boss_short: Array[String] = ["铁岳", "归羽", "绯月"]
			for move_id: StringName in TrainingLibrary.TRAINING_ORDER:
				var mdef: Dictionary = TrainingLibrary.get_move(move_id)
				var mkind: int = int(mdef.get("boss_kind", 0))
				if not TrainingLibrary.is_boss_unlocked(mkind):
					options.append(["？？？ · 先击败此圣", "training_locked"])
				else:
					var have: int = int(training_progress.get(move_id, training_progress.get(String(move_id), 0)))
					var need: int = int(mdef.get("cycles_to_master", 3))
					var prog: String = "已悟" if have >= need else "页 %d/%d" % [have, need]
					var boss_name: String = boss_short[clampi(mkind, 0, boss_short.size() - 1)]
					options.append(["%s · %s %s" % [boss_name, String(mdef.get("title", "")), prog], "training:%s" % String(move_id)])
			options.append(["返回", "back"])
		Page.RESULT:
			options = [["再战一次", "retry"], ["选择对手", "modes"], ["返回主菜单", "title"]]
			if mode == 9:
				if selected_chapter_id == &"chapter2":
					options[0][0] = "重闯二章" if outcome == "胜利" else retry_label
					if outcome == "胜利":
						options[1] = ["返回首章 · 月湖残亭", "chapter1"]
				else:
					options[0][0] = "重闯首章" if outcome == "胜利" else retry_label
					if outcome == "胜利":
						options = [
							["重闯首章", "retry"],
							["首章 Boss Rush", "boss_rush"],
							["二章 · 霜烬古驿", "chapter2"],
							["返回主菜单", "title"],
						]
			elif mode >= 10 and mode <= 13:
				options[0][0] = ("重开三圣" if outcome == "胜利" else "重试当前首领") if mode == 10 else "再战此圣"
				options[1] = ["选择首领", "boss_select"]
	selected = clampi(index, 0, maxi(0, options.size() - 1))
	if page == Page.TRAINING_SELECT and not options.is_empty():
		var guard_steps := 0
		while _training_option_locked(selected) and guard_steps < options.size():
			selected = posmod(selected + 1, options.size())
			guard_steps += 1
	ws_hover_preset = -1
	ws_hover_respec = false
	settings_capturing_action = &""
	if page == Page.INK_GALLERY:
		load_gallery_bucket()
	_sync_scroll_preview()
	queue_redraw()


func _sync_scroll_preview() -> void:
	if scroll_preview == null:
		return
	if page == Page.RESULT and ink_doc != null:
		scroll_preview.visible = true
		scroll_preview.position = _origin() + Vector2(624, 50)
		scroll_preview.size = Vector2(620, 310)
		scroll_preview.set_model(ink_doc)
	elif page == Page.INK_GALLERY and gallery_doc != null:
		scroll_preview.visible = true
		scroll_preview.position = _origin() + Vector2(430, 150)
		scroll_preview.size = Vector2(760, 380)
		scroll_preview.set_model(gallery_doc)
	else:
		scroll_preview.visible = false
	if scroll_preview.visible:
		scroll_preview.queue_redraw()


func gallery_bucket_key() -> String:
	return InkShareCode.bucket_key_at(gallery_bucket)


func gallery_bucket_label() -> String:
	var idx := clampi(gallery_bucket, 0, GALLERY_BUCKET_LABELS.size() - 1)
	return GALLERY_BUCKET_LABELS[idx]


func load_gallery_bucket() -> void:
	gallery_bucket = clampi(gallery_bucket, 0, InkShareCode.BUCKETS.size() - 1)
	_ink_gallery_last_bucket = gallery_bucket
	gallery_index = 0
	gallery_note = ""
	gallery_skipped = 0
	gallery_hover_bucket = -1
	gallery_docs = []
	gallery_doc = null
	var key := gallery_bucket_key()
	if key != InkShareCode.PRACTICE_KEY:
		var loaded: Array = []
		for entry: Variant in InkGallery.entries(key):
			if not (entry is Dictionary):
				gallery_skipped += 1
				continue
			var doc := InkScrollDoc.from_dict(entry as Dictionary)
			if doc.doc_id.is_empty() or not doc.victory or doc.gallery_key != key:
				gallery_skipped += 1
				continue
			loaded.append(doc)
		loaded.sort_custom(_gallery_doc_less)
		if loaded.size() > InkGallery.MAX_PER_KEY:
			loaded.resize(InkGallery.MAX_PER_KEY)
		gallery_docs = loaded
	_apply_gallery_current()


func _gallery_doc_less(a: InkScrollDoc, b: InkScrollDoc) -> bool:
	if a.score != b.score:
		return a.score > b.score
	return a.doc_id < b.doc_id


func _apply_gallery_current() -> void:
	if gallery_docs.is_empty():
		gallery_index = 0
		gallery_doc = null
	else:
		gallery_index = posmod(gallery_index, gallery_docs.size())
		gallery_doc = gallery_docs[gallery_index] as InkScrollDoc
	if scroll_preview != null:
		scroll_preview.set_model(gallery_doc)
	_sync_scroll_preview()
	queue_redraw()


func gallery_step_bucket(direction: int) -> void:
	gallery_bucket = posmod(gallery_bucket + direction, InkShareCode.BUCKETS.size())
	load_gallery_bucket()


func gallery_step_entry(direction: int) -> void:
	if gallery_docs.is_empty():
		gallery_note = "此桶暂无藏卷"
		queue_redraw()
		return
	gallery_index = posmod(gallery_index + direction, gallery_docs.size())
	gallery_note = ""
	_apply_gallery_current()


func _gallery_bucket_rect(i: int) -> Rect2:
	return Rect2(94, 190 + i * 27, 300, 24)


func _gallery_prev_rect() -> Rect2:
	return Rect2(94, 518, 110, 36)


func _gallery_next_rect() -> Rect2:
	return Rect2(216, 518, 110, 36)


func _gallery_share_rect() -> Rect2:
	return Rect2(94, 562, 232, 36)


func gallery_click(pos: Vector2) -> StringName:
	if page != Page.INK_GALLERY:
		return &""
	var local := pos - _origin()
	for i in range(InkShareCode.BUCKETS.size()):
		if _gallery_bucket_rect(i).has_point(local):
			gallery_bucket = i
			load_gallery_bucket()
			return &"bucket"
	if _gallery_prev_rect().has_point(local):
		gallery_step_entry(-1)
		return &"prev"
	if _gallery_next_rect().has_point(local):
		gallery_step_entry(1)
		return &"next"
	if _gallery_share_rect().has_point(local):
		return &"share"
	return &""


func navigate(direction: int) -> void:
	if not options.is_empty():
		if page == Page.TRAINING_SELECT:
			var steps := 0
			while steps < options.size():
				selected = posmod(selected + direction, options.size())
				steps += 1
				if not _training_option_locked(selected):
					break
			return
		selected = posmod(selected + direction, options.size())


## Locked 拆招谱 rows (unbeaten saint) are display-only: keyboard navigation
## skips them and Enter/click is a no-op in ArenaSession.
func _training_option_locked(i: int) -> bool:
	if page != Page.TRAINING_SELECT or i < 0 or i >= TrainingLibrary.TRAINING_ORDER.size() or i >= options.size():
		return false
	if String(options[i][1]) == "training_locked":
		return true
	var def: Dictionary = TrainingLibrary.get_move(TrainingLibrary.TRAINING_ORDER[i])
	return not TrainingLibrary.is_boss_unlocked(int(def.get("boss_kind", -1)))


func _origin() -> Vector2:
	return ((size - Vector2(1280, 720)) * 0.5).round()


func _option_rect(i: int) -> Rect2:
	match page:
		Page.TITLE: return Rect2(94, 250 + i * 33, 360, 32)
		Page.MODES: return Rect2(94, 206 + i * 54, 320, 46)
		Page.BOSS_RUSH: return Rect2(94, 244 + i * 57, 430, 50)
		Page.MAP_SELECT: return _map_card_rect(i)
		Page.TRIAL_SELECT: return Rect2(94, 236 + i * 58, 430, 50)
		Page.TRAINING_SELECT: return Rect2(94, 198 + i * 29, 430, 27)
		Page.RESULT:
			if options.size() > 3:
				return Rect2(72 + i * 136, 494, 128, 50)
			return Rect2(72 + i * 177, 494, 164, 50)
		Page.QUIT: return Rect2(480, 325 + i * 70, 320, 56)
		_: return Rect2(480, 212 + i * 50, 320, 44)


func hover(pos: Vector2) -> bool:
	var local := pos - _origin()
	if page == Page.INK_GALLERY:
		gallery_hover_bucket = -1
		for i in range(InkShareCode.BUCKETS.size()):
			if _gallery_bucket_rect(i).has_point(local):
				gallery_hover_bucket = i
				return true
		if _gallery_prev_rect().has_point(local) or _gallery_next_rect().has_point(local) or _gallery_share_rect().has_point(local):
			return true
		return false
	if page == Page.MAP_SELECT:
		for i in range(options.size()):
			if _map_card_rect(i).has_point(local):
				selected = i
				return true
		return false
	if page == Page.SCROLL:
		return Rect2(1050, 115, 105, 52).has_point(local)
	if page == Page.WORKSHOP:
		return _hover_workshop(local)
	if page == Page.SETTINGS:
		return _hover_settings(local)
	for i in range(options.size()):
		if _option_rect(i).has_point(local):
			if _training_option_locked(i):
				return false
			selected = i
			return true
	return false


func _ws_item_card_rect() -> Rect2:
	return Rect2(136.0, 190.0, 496.0, 46.0)


func _ws_ult_card_rect() -> Rect2:
	return Rect2(648.0, 190.0, 496.0, 46.0)


func _ws_preset_rect(pi: int) -> Rect2:
	return Rect2(204.0 + float(pi) * 270.0, 242.0, 260.0, 26.0)


func _ws_respec_rect() -> Rect2:
	return Rect2(1016.0, 242.0, 128.0, 26.0)


func _ws_tree_row_y(bi: int) -> float:
	return 274.0 + float(bi) * 61.0


func _ws_tree_node_rect(bi: int, ti: int) -> Rect2:
	return Rect2(264.0 + float(ti) * 226.0, _ws_tree_row_y(bi), 202.0, 48.0)


func clear_workshop_hover() -> void:
	ws_hover_preset = -1
	ws_hover_respec = false


func _map_card_rect(i: int) -> Rect2:
	var col := i % 2
	var row := i / 2
	return Rect2(82.0 + float(col) * 340.0, 232.0 + float(row) * 208.0, MAP_CARD_SIZE.x, MAP_CARD_SIZE.y)


func navigate_map(key: Key) -> void:
	if page != Page.MAP_SELECT or options.is_empty():
		return
	var count := options.size()
	var col := selected % 2
	var row := selected / 2
	match key:
		KEY_LEFT, KEY_A:
			col = posmod(col - 1, 2)
		KEY_RIGHT, KEY_D:
			col = posmod(col + 1, 2)
		KEY_UP, KEY_W:
			row = posmod(row - 1, 2)
		KEY_DOWN, KEY_S:
			row = posmod(row + 1, 2)
		KEY_M:
			selected = posmod(selected + 1, count)
			return
		_:
			return
	selected = clampi(row * 2 + col, 0, count - 1)


func _hover_workshop(local: Vector2) -> bool:
	clear_workshop_hover()
	if Rect2(1044, 116, 116, 42).has_point(local):
		ws_row = -1
		return true
	if Rect2(138, 122, 134, 32).has_point(local) or Rect2(280, 122, 134, 32).has_point(local) or Rect2(422, 122, 134, 32).has_point(local):
		return true
	if ws_tab == 0:
		if _ws_item_card_rect().has_point(local):
			ws_row = 0
			ws_col = 0
			return true
		if _ws_ult_card_rect().has_point(local):
			ws_row = 0
			ws_col = 1
			return true
		for pi in range(ProgressionManager.PRESET_ORDER.size()):
			if _ws_preset_rect(pi).has_point(local):
				ws_hover_preset = pi
				return true
		if _ws_respec_rect().has_point(local):
			ws_hover_respec = true
			return true
		for bi in range(4):
			for ti in range(4):
				if _ws_tree_node_rect(bi, ti).has_point(local):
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
		clear_workshop_hover()
		queue_redraw()
		return &"tab"
	if Rect2(280, 122, 134, 32).has_point(local):
		ws_tab = 1
		ws_row = 0
		ws_col = 0
		clear_workshop_hover()
		queue_redraw()
		return &"tab"
	if Rect2(422, 122, 134, 32).has_point(local):
		ws_tab = 2
		ws_row = 0
		ws_col = 0
		clear_workshop_hover()
		queue_redraw()
		return &"tab"
	if ws_tab == 0:
		if _ws_item_card_rect().has_point(local):
			ws_row = 0
			ws_col = 0
			clear_workshop_hover()
			ProgressionManager.cycle_item(-1 if right_btn else 1)
			queue_redraw()
			return &"item"
		if _ws_ult_card_rect().has_point(local):
			ws_row = 0
			ws_col = 1
			clear_workshop_hover()
			ProgressionManager.cycle_ultimate(-1 if right_btn else 1)
			queue_redraw()
			return &"ultimate"
		for pi in range(ProgressionManager.PRESET_ORDER.size()):
			if _ws_preset_rect(pi).has_point(local):
				ws_hover_preset = pi
				ws_hover_respec = false
				if not right_btn:
					ProgressionManager.apply_build_preset(ProgressionManager.PRESET_ORDER[pi])
				queue_redraw()
				return &"build_preset"
		if _ws_respec_rect().has_point(local):
			ws_hover_preset = -1
			ws_hover_respec = true
			if not right_btn:
				ProgressionManager.respec_tree()
			queue_redraw()
			return &"respec"
		for bi in range(4):
			var branch_id: StringName = ProgressionManager.BRANCH_ORDER[bi]
			var nodes: Array = ProgressionManager.BRANCH_NODES[branch_id]
			for ti in range(nodes.size()):
				if _ws_tree_node_rect(bi, ti).has_point(local):
					ws_row = 1 + bi
					ws_col = ti
					clear_workshop_hover()
					if not right_btn:
						ProgressionManager.activate_tree_node(nodes[ti] as StringName)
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


func _draw_title_map_badge() -> void:
	var cur := ArenaMapLibrary.get_selected_map()
	var accent: Color = cur.get("accent", GOLD)
	var x := 116.0
	var y := 640.0
	_diamond(Vector2(x, y - 5.0), 3.2, accent)
	var badge := "当前舆图 · %s" % String(cur["title"])
	_text(badge, x + 12.0, y, 14, Color("c3d4dc"), _body)
	var bw := _body.get_string_size(badge, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text("M", x + bw + 68.0, y, 12, accent, _numbers)
	_text("切换", x + bw + 84.0, y, 13, Color("93a9b8"), _body)
	var seal_line := "关印 %d / %d   ·   帖印 %d / %d" % [ChallengeLedger.stage_seal_count(), ChallengeLedger.STAGE_SEAL_ORDER.size(), ChallengeLedger.trial_seal_count(), ChallengeLedger.TRIAL_IDS.size() * ChallengeLedger.TRIAL_SEAL_ORDER.size()]
	_text(seal_line, x, 687.0, 13, Color("a9bfca"), _body)


func _draw_trial_select_header() -> void:
	_text("T R I A L   C O P Y B O O K   ·   L I N T I E", 97, 95, 13, GOLD, _numbers)
	_text("临 帖 试 炼", 90, 154, 62, IVORY, _title)
	_text("照帖临写 · 六帖单房试炼 · 纯墨卷与帖印，不改任何战斗数值", 97, 190, 17, Color("f0cf8a"), _body)
	_rule(Vector2(300, 213), 418)
	var summary := "关印 %d / %d  ·  帖印 %d / %d" % [ChallengeLedger.stage_seal_count(), ChallengeLedger.STAGE_SEAL_ORDER.size(), ChallengeLedger.trial_seal_count(), ChallengeLedger.TRIAL_IDS.size() * ChallengeLedger.TRIAL_SEAL_ORDER.size()]
	var sw := _body.get_string_size(summary, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(summary, 1198.0 - sw, 191, 14, Color("a9c2cb"), _body)
	var tid := TrialLibrary.trial_id_at(selected)
	var def := TrialLibrary.get_trial(tid)
	if def.is_empty():
		return
	var accent: Color = def.get("accent", GOLD)
	var panel := Rect2(558, 230, 640, 400)
	draw_rect(panel, Color("071427e6"), true)
	draw_rect(panel, Color(accent, 0.55), false, 1.5)
	draw_line(panel.position + Vector2(26, 74), panel.position + Vector2(614, 74), Color(accent, 0.35), 1.0)
	_text(String(def.get("title", "")), 588, 282, 46, accent, _title)
	_text(String(def.get("base_label", "")), 854, 260, 15, Color("c6d4e0"), _body)
	_text("题 · %s" % String(def.get("tag", "")), 854, 285, 15, accent, _body)
	var yy := 324.0
	_text("题 解", 588, yy, 15, GOLD, _title)
	yy = _wrap_text(String(def.get("summary", "")), 588, yy + 27.0, 16, IVORY, 33) + 18.0
	_text("规 则 改 写", 588, yy, 15, GOLD, _title)
	for raw_rule: Variant in def.get("rules", []):
		yy = _wrap_text("· " + String(raw_rule), 588, yy + 24.0, 13, Color("d4dfea"), 39) + 13.0
	_text("默认构筑 · %s" % String(def.get("build_label", "")), 588, minf(yy + 26.0, 582.0), 13, accent, _body)
	var rec := ChallengeLedger.trial_record(tid)
	var clears := int(rec.get("clears", 0))
	var grade_label := "未临" if clears <= 0 else String(InkScrollDoc.GRADE_LABELS[clampi(int(rec.get("best_grade", 0)), 0, 3)])
	var best_time := float(rec.get("best_time", 0.0))
	var time_label := "--:--" if clears <= 0 else "%02d:%02d" % [floori(best_time / 60.0), int(best_time) % 60]
	_text("最佳墨卷 · 卷分 %d  %s  用时 %s  已临 %d 次" % [int(rec.get("best_score", 0)), grade_label, time_label, clears], 588, 608, 13, Color("d9e4ee"), _body)
	var seal_x := 588.0
	_text("帖印", seal_x, 628, 13, Color("9fb5c4"), _body)
	seal_x += 46.0
	for key: StringName in ChallengeLedger.TRIAL_SEAL_ORDER:
		var got := bool((rec.get("seals", {}) as Dictionary).get(String(key), false))
		var label := TrialLibrary.seal_label(key)
		draw_rect(Rect2(seal_x - 5.0, 613.0, 24.0, 20.0), Color(accent, 0.84) if got else Color(0.35, 0.42, 0.50, 0.45), true)
		_text(label, seal_x + 7.0, 628.0, 14, Color("0b1422") if got else Color("9fb2c1"), _title, true)
		seal_x += 34.0
	_text("悟印 · %s" % String(def.get("insight_desc", "")), seal_x + 10.0, 628.0, 12, Color("a9c5c9"), _body)


func _draw_training_select_header() -> void:
	_text("S I N G L E - M O V E   D R I L L   ·   T R A I N I N G", 97, 95, 13, GOLD, _numbers)
	_text("拆 招 谱", 90, 154, 62, IVORY, _title)
	_text("单招循环 · 无伤达标计页 · 三页已悟 · 不结算经验与解锁", 97, 190, 17, Color("f0cf8a"), _body)
	_rule(Vector2(300, 213), 418)
	var panel := Rect2(558, 230, 640, 400)
	if selected < 0 or selected >= TrainingLibrary.TRAINING_ORDER.size():
		_text("首 领 再 战", 610, 250, 31, GOLD, _title)
		_text("返回三圣连战页", 612, 278, 15, Color("c8d8e8"))
		_rule(Vector2(875, 301), 512)
		_text("从左侧选择已击败首领的一招进入拆练。", 612, 342, 20, IVORY, _title)
		_text("未解锁的首领显示「？？？ · 先击败此圣」，不可选。", 612, 376, 15, Color("c8d8e8"))
		return
	var move_id: StringName = TrainingLibrary.TRAINING_ORDER[selected]
	var def: Dictionary = TrainingLibrary.get_move(move_id)
	var mkind: int = int(def.get("boss_kind", 0))
	var accent: Color = ChapterBoss.COLORS[clampi(mkind, 0, ChapterBoss.COLORS.size() - 1)]
	var unlocked: bool = TrainingLibrary.is_boss_unlocked(mkind)
	_ui_panel(panel, accent if unlocked else Color("8fa5b8"))
	if not unlocked:
		_text("？？？", 588, 282, 46, Color("8fa5b8"), _title)
		_text("先击败此圣", 588, 330, 22, IVORY, _title)
		_text(ChapterBoss.NAMES[clampi(mkind, 0, ChapterBoss.NAMES.size() - 1)], 588, 362, 16, Color("c8d8e8"))
		_text("拆招谱对已击败的首领开放：本招为「%s」。" % String(def.get("title", "")), 588, 398, 15, Color("c8d8e8"))
		return
	var have: int = int(training_progress.get(move_id, training_progress.get(String(move_id), 0)))
	var need: int = int(def.get("cycles_to_master", 3))
	_text(String(def.get("title", "")), 588, 282, 46, accent, _title)
	_text(ChapterBoss.NAMES[clampi(mkind, 0, ChapterBoss.NAMES.size() - 1)], 854, 260, 15, Color("c6d4e0"), _body)
	_text("题 · %s" % String(def.get("prompt", "")), 854, 285, 15, accent, _body)
	var yy := 324.0
	_text("预 警", 588, yy, 15, GOLD, _title)
	var warn_idx: int = int(def.get("move", 0))
	var warn_text: String = String(ChapterBoss.WARNINGS[warn_idx]) if warn_idx >= 0 and warn_idx < ChapterBoss.WARNINGS.size() else String(def.get("title", ""))
	yy = _wrap_text(warn_text, 588, yy + 27.0, 16, IVORY, 33) + 18.0
	_text("达 标 反 制", 588, yy, 15, GOLD, _title)
	var tags_line := ""
	var acceptable: Array = def.get("acceptable", [])
	for raw_tag: Variant in acceptable:
		var tag_name: StringName = StringName(String(raw_tag))
		if not tags_line.is_empty():
			tags_line += " · "
		tags_line += TrainingLibrary.tag_label(tag_name)
	yy = _wrap_text(tags_line, 588, yy + 27.0, 15, Color("d4dfea"), 36) + 18.0
	_text("前摇 %d 帧 · 无伤完成 %d 页" % [int(def.get("telegraph_frames", 0)), need], 588, yy, 15, Color("c8d8e8"), _body)
	yy += 24.0
	_text("进 度", 588, yy, 15, GOLD, _title)
	var pips := ""
	for pi in range(need):
		pips += "悟 " if pi < have else "· "
	var prog_text: String = "已悟" if have >= need else "页 %d/%d" % [have, need]
	_text("%s  %s" % [pips.strip_edges(), prog_text], 650, yy, 16, accent if have >= need else IVORY, _body)
	_text("Enter 开练 · Esc 返回三圣连战 · 退出即清本轮进度（内存）", 588, 598, 13, Color("9fb5c4"), _body)


func _ui_panel(panel: Rect2, accent: Color) -> void:
	draw_rect(panel, Color("071427e6"), true)
	draw_rect(panel, Color(accent, 0.55), false, 1.5)
	draw_line(panel.position + Vector2(26, 74), panel.position + Vector2(614, 74), Color(accent, 0.35), 1.0)


func _draw_ink_gallery(pad: bool) -> void:
	_text("I N K   G A L L E R Y  ·  S C R O L L   A R C H I V E", 97, 95, 13, GOLD, _numbers)
	_text("墨 卷 回 廊", 90, 152, 54, IVORY, _title)
	_rule(Vector2(210, 174), 260)
	for i in range(InkShareCode.BUCKETS.size()):
		var rect := _gallery_bucket_rect(i)
		var is_current := i == gallery_bucket
		var is_hover := i == gallery_hover_bucket
		if is_current or is_hover:
			UiAssets.draw_nine_slice(self, &"panel_dark", rect.grow(-1.0), 5.0, Color(0.76, 0.20, 0.18, 0.90) if is_current else Color(0.50, 0.55, 0.65, 0.70))
			if is_current:
				UiAssets.draw_frame_tex(self, &"select_bracket", rect.grow(1.5), GOLD)
		_text(GALLERY_BUCKET_LABELS[i], rect.position.x + 12.0, rect.get_center().y + 6.0, 15, IVORY if is_current else Color("c3d0dc"), _title)
		if is_current and not gallery_docs.is_empty():
			var count_text := "%d 幅" % gallery_docs.size()
			var cw := _body.get_string_size(count_text, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			_text(count_text, rect.end.x - cw - 10.0, rect.get_center().y + 5.0, 13, GOLD, _body)
	var prev_r := _gallery_prev_rect()
	var next_r := _gallery_next_rect()
	var share_r := _gallery_share_rect()
	UiAssets.draw_nine_slice(self, &"panel_dark", prev_r, 5.0, Color(0.75, 0.78, 0.88, 0.80))
	UiAssets.draw_nine_slice(self, &"panel_dark", next_r, 5.0, Color(0.75, 0.78, 0.88, 0.80))
	UiAssets.draw_nine_slice(self, &"panel_dark", share_r, 5.0, Color(0.76, 0.20, 0.18, 0.90))
	_text("◀ 上一幅", prev_r.get_center().x, prev_r.get_center().y + 6.0, 15, IVORY, _title, true)
	_text("下一幅 ▶", next_r.get_center().x, next_r.get_center().y + 6.0, 15, IVORY, _title, true)
	_text("分享码 · Enter", share_r.get_center().x, share_r.get_center().y + 6.0, 15, IVORY, _title, true)
	if gallery_doc == null:
		var panel := Rect2(430, 150, 760, 380)
		draw_rect(panel, Color("071427e6"))
		draw_rect(panel, Color(GOLD, 0.40), false, 1.5)
		_text(gallery_bucket_label(), 810, 300, 28, GOLD, _title, true)
		_text(GALLERY_EMPTY_GUIDES[clampi(gallery_bucket, 0, GALLERY_EMPTY_GUIDES.size() - 1)], 810, 340, 17, IVORY, _body, true)
		_text("摘要码不含卷面 · 命中本机藏卷方可重现卷面", 810, 372, 13, Color("9fb5c4"), _body, true)
	else:
		var doc := gallery_doc
		_text("卷品 %s · 卷分 %d" % [doc.grade_label(), doc.score], 430, 562, 20, _grade_color(doc), _title)
		_text("%s · 第 %d / 共 %d 幅 · 用时 %02d:%02d" % [gallery_bucket_label(), gallery_index + 1, gallery_docs.size(), floori(doc.elapsed / 60.0), int(doc.elapsed) % 60], 430, 590, 16, Color("d9e4ee"), _body)
		_text(doc.title, 430, 614, 14, Color("9fb5c4"), _body)
	var note_text := gallery_note
	if note_text.is_empty() and gallery_skipped > 0:
		note_text = "%d 条藏卷已损坏，跳过" % gallery_skipped
	if not note_text.is_empty():
		var note_px := 15
		while note_px > 11 and _body.get_string_size(note_text, HORIZONTAL_ALIGNMENT_LEFT, -1, note_px).x > 740.0:
			note_px -= 1
		_text(note_text, 810, 642, note_px, Color("8fe0c6"), _body, true)
	var hint := "方向键  切桶/切卷      A  分享码      B  返回" if pad else "↑↓ 切桶   ←→ 切卷   Enter 分享码   K 验码   P 导出 PNG   Esc 返回"
	_text(hint, 640, 662, 15, Color("c3cfe2"), _body, true)


func _draw_map_select_header() -> void:
	_text("B A T T L E F I E L D   A T L A S", 97, 95, 13, GOLD, _numbers)
	_text("战场舆图", 90, 154, 62, IVORY, _title)
	_text("四境天候实时流转  ·  择一境而战", 97, 190, 17, GOLD, _body)
	_rule(Vector2(300, 213), 418)
	var summary := "4 境可选  ·  3 境新增动态天候"
	var sw := _body.get_string_size(summary, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	_text(summary, 1198.0 - sw, 191, 14, Color("a9c2cb"), _body)


func _draw_map_select_content(_pad: bool) -> void:
	for i in range(options.size()):
		_draw_map_card(i)
	_draw_map_detail()


func _draw_map_card(i: int) -> void:
	var card := _map_card_rect(i)
	if i < 0 or i >= options.size():
		return
	var map_id := StringName(String(options[i][1]))
	var def := ArenaMapLibrary.get_map(map_id)
	var accent: Color = def.get("accent", GOLD)
	var focused := selected == i
	var active := ArenaMapLibrary.get_selected_id() == map_id

	draw_rect(Rect2(card.position + Vector2(3.0, 4.0), card.size), Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(card, Color("091522f2") if focused else Color("091421e6"))
	draw_rect(card, Color(accent, 0.50 if focused else 0.24), false, 1.2)
	var preview_rect := Rect2(card.position.x + 4.0, card.position.y + 4.0, card.size.x - 8.0, 156.0)
	var tex: Texture2D = _map_previews.get(map_id, TITLE_ART) as Texture2D
	var mod := Color.WHITE if focused or active else Color(0.80, 0.84, 0.90, 0.92)
	draw_texture_rect(tex, preview_rect, false, mod)
	draw_rect(preview_rect, Color(accent, 0.62 if focused else 0.25), false, 1.0)
	# Index seal in the preview's top-left corner.
	var chip := Rect2(preview_rect.position + Vector2(8.0, 8.0), Vector2(36.0, 23.0))
	draw_rect(chip, Color("050a13d9"))
	draw_rect(chip, Color(accent, 0.76), false, 1.0)
	_text("%02d" % (i + 1), chip.position.x + 7.0, chip.position.y + 16.0, 13, accent, _numbers)
	if active:
		var stamp := Rect2(preview_rect.end.x - 76.0, preview_rect.position.y + 8.0, 68.0, 23.0)
		draw_rect(stamp, Color(accent.r * 0.24, accent.g * 0.24, accent.b * 0.26, 0.96))
		draw_rect(stamp, Color(accent, 0.88), false, 1.0)
		_text("当前使用" if not focused else "● 当前使用", stamp.get_center().x, stamp.position.y + 16.0, 12, Color(accent.lightened(0.24), 0.98), _body, true)
	_text(String(def["title"]), card.position.x + 13.0, card.position.y + 183.0, 23, IVORY if focused or active else Color("d4dce5"), _title)
	var tag := String(def["tag"])
	var tw := _body.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
	_text(tag, card.end.x - tw - 11.0, card.position.y + 182.0, 12, accent if focused or active else Color("8fa5b8"), _body)
	draw_line(Vector2(card.position.x + 10.0, card.end.y - 5.0), Vector2(card.end.x - 10.0, card.end.y - 5.0), Color(accent, 0.82 if focused else 0.26), 1.5)
	if focused:
		_draw_map_corner_frame(card.grow(2.0), GOLD, 13.0, 2.0)
	elif active:
		_draw_map_corner_frame(card.grow(1.0), Color(accent, 0.68), 8.0, 1.3)


func _draw_map_corner_frame(rect: Rect2, color: Color, arm: float, thick: float) -> void:
	# Crisp map-atlas framing drawn in vector: readable at any window size, unlike
	# stretching a 32px bracket sprite across a whole preview card.
	var x0 := rect.position.x
	var y0 := rect.position.y
	var x1 := rect.end.x
	var y1 := rect.end.y
	draw_line(Vector2(x0 + arm, y0), Vector2(x1 - arm, y0), Color(color, color.a * 0.30), 1.0)
	draw_line(Vector2(x0 + arm, y1), Vector2(x1 - arm, y1), Color(color, color.a * 0.30), 1.0)
	draw_line(Vector2(x0, y0 + arm), Vector2(x0, y1 - arm), Color(color, color.a * 0.30), 1.0)
	draw_line(Vector2(x1, y0 + arm), Vector2(x1, y1 - arm), Color(color, color.a * 0.30), 1.0)
	var corners: Array = [[x0, y0, 1.0, 1.0], [x1, y0, -1.0, 1.0], [x0, y1, 1.0, -1.0], [x1, y1, -1.0, -1.0]]
	for c: Array in corners:
		var p := Vector2(float(c[0]), float(c[1]))
		var hx := float(c[2])
		var hy := float(c[3])
		draw_line(p, p + Vector2(arm * hx, 0.0), color, thick, true)
		draw_line(p, p + Vector2(0.0, arm * hy), color, thick, true)
		draw_rect(Rect2(p + Vector2(2.5 * hx, 2.5 * hy), Vector2(2.5, 2.5)), color)


func _draw_map_detail() -> void:
	if selected < 0 or selected >= options.size():
		return
	var map_id := StringName(String(options[selected][1]))
	var def := ArenaMapLibrary.get_map(map_id)
	var accent: Color = def.get("accent", GOLD)
	var active := ArenaMapLibrary.get_selected_id() == map_id
	var panel := Rect2(756.0, 224.0, 442.0, 424.0)
	draw_rect(Rect2(panel.position + Vector2(4.0, 5.0), panel.size), Color(0.0, 0.0, 0.0, 0.34))
	draw_rect(panel, Color("091522f2"))
	draw_rect(panel, Color(accent, 0.34), false, 1.2)
	_draw_map_corner_frame(panel.grow(1.5), Color(accent, 0.88), 15.0, 1.8)
	draw_line(Vector2(panel.position.x + 20.0, panel.position.y + 9.0), Vector2(panel.position.x + 20.0, panel.end.y - 9.0), Color(accent, 0.74), 2.0)

	var x := panel.position.x + 34.0
	var right := panel.end.x - 22.0
	# Tag pill and live-use state.
	var tag := String(def["tag"])
	var tw := _body.get_string_size(tag, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	draw_rect(Rect2(x, panel.position.y + 16.0, tw + 22.0, 25.0), Color(accent.r * 0.16, accent.g * 0.16, accent.b * 0.19, 0.86))
	draw_rect(Rect2(x, panel.position.y + 16.0, tw + 22.0, 25.0), Color(accent, 0.72), false, 1.0)
	_text(tag, x + 11.0, panel.position.y + 34.0, 13, accent.lightened(0.22), _body)
	if active:
		var live := "● 当前战场"
		var lw := _body.get_string_size(live, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		_text(live, right - lw, panel.position.y + 34.0, 13, accent.lightened(0.22), _body)

	_text(String(def["title"]), x - 2.0, panel.position.y + 78.0, 43, accent.lightened(0.20), _title)
	_text(String(def["subtitle"]), x, panel.position.y + 106.0, 16, Color("d7e1e8"), _body)
	draw_line(Vector2(x, panel.position.y + 120.0), Vector2(right, panel.position.y + 120.0), Color(accent, 0.44), 1.5)

	var next_y := _wrap_map_text(String(def["desc"]), x, panel.position.y + 146.0, 14, Color("e1e7ec"), 25)
	var feature_title_y := maxf(panel.position.y + 207.0, next_y + 8.0)
	_diamond(Vector2(x - 9.0, feature_title_y - 5.0), 3.1, accent)
	_text("天 候 动 态", x, feature_title_y, 15, accent.lightened(0.12), _title)
	var list_y := feature_title_y + 25.0
	for raw_feature: Variant in def["features"]:
		_diamond(Vector2(x + 4.0, list_y - 5.0), 2.8, accent)
		_text(String(raw_feature), x + 17.0, list_y, 14, Color("d6e0e8"), _body)
		list_y += 25.0

	var src_y := panel.end.y - 58.0
	draw_line(Vector2(x, src_y - 17.0), Vector2(right, src_y - 17.0), Color(accent, 0.22), 1.0)
	_wrap_map_text("来源 · " + String(def["source"]), x, src_y, 12, Color("91a7b8"), 32)
	if not bool(def.get("is_custom", false)):
		_text("→ 其它三境：竹雾灵萤 / 赤金余烬 / 苍雷骤雨", x, panel.end.y - 14.0, 11, Color("91a7b8"), _body)


func _draw() -> void:
	var pad := CombatDirector.last_input_device == &"gamepad"
	var screen := Rect2(Vector2.ZERO, size)
	if page in [Page.TITLE, Page.MODES, Page.BOSS_RUSH, Page.QUIT, Page.MAP_SELECT, Page.TRIAL_SELECT, Page.INK_GALLERY, Page.TRAINING_SELECT]:
		_draw_title_art()
	elif page not in [Page.BATTLE, Page.FINISH]:
		if page in [Page.SCROLL, Page.WORKSHOP, Page.SETTINGS]:
			_draw_title_art()
		draw_rect(screen, Color("040917bb"))
	if page == Page.BOSS_RUSH:
		draw_rect(screen, Color("04091766"))
	elif page == Page.MAP_SELECT:
		draw_rect(screen, Color("040916cc"))
	elif page == Page.TRIAL_SELECT:
		draw_rect(screen, Color("040916d4"))
	elif page == Page.TRAINING_SELECT:
		draw_rect(screen, Color("040916d4"))
	elif page == Page.INK_GALLERY:
		draw_rect(screen, Color("040916d4"))
	if page == Page.QUIT:
		draw_rect(screen, Color("040917aa"))
	draw_set_transform(_origin())
	match page:
		Page.TITLE:
			_text("P R O J E C T     0 1", 111, 119, 16, GOLD, _numbers)
			_text("月夜演武", 89, 228, 98, IVORY, _title)
			_stamp(Vector2(492, 159))
			_rule(Vector2(308, 250), 397)
			_draw_title_map_badge()
		Page.MODES:
			_text("自由演武", 99, 153, 62, IVORY, _title)
			_rule(Vector2(254, 185), 300)
		Page.BOSS_RUSH:
			_text("三 圣 连 战", 94, 154, 64, IVORY, _title)
			_text("首 领 再 战 · 三圣轮战与单挑重温", 100, 192, 17, GOLD, _body)
			_rule(Vector2(300, 215), 394)
			_draw_boss_rush_panel()
		Page.PAUSE:
			_text("暂 停", 640, 146, 58, IVORY, _title, true)
			var pause_label: String = MODES[_mode] if _mode >= 0 and _mode < MODES.size() else ""
			if _mode == 9:
				pause_label = String(ChapterLibrary.get_chapter(selected_chapter_id).get("short_title", pause_label))
			if not training_id_view.is_empty():
				var tdef: Dictionary = TrainingLibrary.get_move(training_id_view)
				pause_label = "拆招谱 · %s" % String(tdef.get("title", "单招"))
			_text(pause_label + "    ·    " + _duration(), 640, 178, 18, GOLD, _body, true)
			_rule(Vector2(640, 198), 356)
			var pause_map := ArenaMapLibrary.get_selected_map()
			_text("M  切换战场舆图   ·   当前：%s" % String(pause_map["title"]), 640, 602, 15, Color("a9c5c9"), _body, true)
		Page.QUIT:
			_text("退出游戏？", 640, 251, 45, IVORY, _title, true)
			_rule(Vector2(640, 284), 340)
		Page.RESULT:
			_draw_record()
		Page.SCROLL:
			_draw_scroll(pad)
		Page.WORKSHOP:
			_draw_workshop(pad)
		Page.SETTINGS:
			_draw_settings(pad)
		Page.MAP_SELECT:
			_draw_map_select_header()
		Page.TRIAL_SELECT:
			_draw_trial_select_header()
		Page.TRAINING_SELECT:
			_draw_training_select_header()
		Page.INK_GALLERY:
			_draw_ink_gallery(pad)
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
	if page == Page.MAP_SELECT:
		_draw_map_select_content(pad)
	else:
		for i in range(options.size()):
			_draw_option(i)
	if not options.is_empty():
		var hint := "方向键  选择       A  确认       B  返回" if pad else "↑  ↓   选择       Enter   确认       Esc   返回"
		if page == Page.TITLE:
			if selected < options.size() and String(options[selected][1]) == "chapter":
				hint = "方向键  选择 / 切章       A  确认" if pad else "↑  ↓   选择       ←  →   切换章节       Enter   确认"
			else:
				hint = "方向键  选择       A  确认" if pad else "↑  ↓   选择       Enter   确认"
		elif page == Page.BOSS_RUSH:
			hint = "方向键  选择   A 确认   B 返回" if pad else "↑  ↓   选择       Enter   确认       Esc   返回"
		elif page == Page.RESULT:
			hint = "←  →   选择       A   确认       B   返回" if pad else "←  →   选择       Enter   确认       Esc   返回"
		elif page == Page.MAP_SELECT:
			hint = "方向键  浏览      A  选用      B  返回      仅换景，不改判定与数值" if pad else "← → ↑ ↓  浏览      Enter / 左键  选用      Esc / 右键  返回      仅换景，不改判定与数值"
			_text(hint, 640, 666, 15, Color("c3cfe2"), _body, true)
			draw_set_transform(Vector2.ZERO)
			if wipe > 0:
				_draw_wipe()
			return
		elif page == Page.TRIAL_SELECT:
			hint = "方向键  选帖      A  进入试炼      B  返回      纯墨卷与帖印 · 不改任何战斗数值" if pad else "↑ ↓   选帖      Enter / 左键  进入试炼      Esc / 右键  返回      纯墨卷与帖印 · 不改任何战斗数值"
		elif page == Page.TRAINING_SELECT:
			hint = "方向键  选招      A  开练      B  返回      未解锁不可选 · 进度不落盘" if pad else "↑ ↓   选招      Enter / 左键  开练      Esc / 右键  返回      未解锁不可选 · 进度不落盘"
		var centered := page not in [Page.TITLE, Page.MODES, Page.BOSS_RUSH, Page.TRAINING_SELECT]
		var hint_y := 662.0 if page == Page.TITLE else 655.0
		_text(hint, 640 if centered else 109, hint_y, 16, Color("c3cfe2"), _body, centered)
	if bgm_ref != null and page in [Page.TITLE, Page.MODES, Page.BOSS_RUSH, Page.PAUSE, Page.RESULT, Page.TRAINING_SELECT]:
		var bgm_caption := "♪ 配乐静音   [F7 恢复]" if bgm_ref.is_muted else ("♪ %s   [F6 切歌 · F7 静音]" % bgm_ref.get_track_label())
		var bw := _body.get_string_size(bgm_caption, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var bx := 1184.0 - bw
		var by := 690.0 if page in [Page.TITLE, Page.PAUSE, Page.RESULT] else 655.0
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


func _wrap_map_text(value: String, x: float, y: float, px: int, tint: Color, max_chars: int) -> float:
	# Word-aware wrap for bilingual atlas prose: CJK breaks by glyph, Latin by
	# word/hyphen so source titles never split in the middle of an English word.
	var soft_breaks := " \t-–—/·，。；：、！？）》"
	var cursor := 0
	var yy := y
	var length := value.length()
	while cursor < length:
		var end := mini(cursor + max_chars, length)
		if end < length:
			var floor_idx := maxi(cursor + 4, end - 12)
			for probe in range(end, floor_idx - 1, -1):
				if soft_breaks.find(value.substr(probe - 1, 1)) >= 0:
					end = probe
					break
		while end < length and value.substr(end, 1) == " ":
			end += 1
		var line := value.substr(cursor, end - cursor).strip_edges()
		if not line.is_empty():
			_text(line, x, yy, px, tint)
		cursor = end
		yy += float(px) + 7.0
	return yy


func _draw_boss_rush_panel() -> void:
	var panel := Rect2(570, 196, 610, 418)
	UiAssets.draw_nine_slice(self, &"panel_dark", panel, 8.0, Color(0.95, 0.94, 1.0, 0.96))
	UiAssets.draw_frame_tex(self, &"select_bracket", panel.grow(2.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.72))
	if selected == BOSS_RUSH_INFO.size():
		# Moon-edict row (index 4): describe the edict the next rush will carry.
		var resolved_id := MoonLibrary.moon_id_for(moon_selection)
		var mdef := MoonLibrary.get_moon(resolved_id)
		var mtint: Color = mdef.get("banner_color", GOLD)
		_text("月 相 试 炼", 610, 250, 31, mtint, _title)
		var msub := "月令 · %s" % MoonLibrary.selection_label(moon_selection)
		if moon_selection == MoonLibrary.DAILY_ID and resolved_id != &"":
			msub += " → %s" % String(mdef.get("title", ""))
		_text(msub, 612, 278, 15, Color("c8d8e8"))
		_rule(Vector2(875, 301), 512)
		if resolved_id == &"":
			_text("无月令 · 按原样三圣连战", 612, 342, 20, IVORY, _title)
			_text("血量/韧性/节奏与默认提案基线一致，战间回复 35。", 612, 376, 15, Color("c8d8e8"))
			_text("确认键切换 月令：无 → 每日 → 长夜 / 血月 / 残灯 / 静湖。", 612, 408, 15, Color("c8d8e8"))
		else:
			_text(String(mdef.get("title", "")), 612, 342, 20, IVORY, _title)
			_text("节奏 ×%.2f · 前摇 ×%.2f · 生命 ×%.2f · 韧性 ×%.2f" % [float(mdef.get("tempo_mult", 1.0)), float(mdef.get("telegraph_mult", 1.0)), float(mdef.get("hp_mult", 1.0)), float(mdef.get("poise_mult", 1.0))], 612, 374, 15, Color("c8d8e8"))
			_text("召唤亲卫：%s · 战间回复 %d · 配乐按月令（手动选曲优先）" % ["开" if bool(mdef.get("summons_enabled", true)) else "关", int(mdef.get("heal_between_hp", 35))], 612, 404, 15, Color("c8d8e8"))
			_text("仅作用于三圣连战；单挑与首章不挂月令。", 612, 434, 15, Color("c8d8e8"))
			_text("确认键切换月令。", 612, 464, 15, GOLD, _title)
		return
	if selected == BOSS_RUSH_INFO.size() + 1:
		# 拆招谱 row (index 5): describe the single-move drill entry.
		_text("拆 招 谱", 610, 250, 31, Color("ffb05c"), _title)
		_text("单招循环 · 三圣已击败招式", 612, 278, 15, Color("c8d8e8"))
		_rule(Vector2(875, 301), 512)
		_text("逐招拆练：无伤以对应反制达标计页，三页已悟。", 612, 342, 20, IVORY, _title)
		_text("每圣五招（绯月另有断潮/血斩/瞬斩）循环前摇→活跃→回收。", 612, 376, 15, Color("c8d8e8"))
		_text("不结算经验 · 不解锁必杀 · 不挂月令与借势 · 进度只存内存。", 612, 408, 15, Color("c8d8e8"))
		_text("未击败的首领在谱内显示「？？？ · 先击败此圣」。", 612, 440, 15, Color("c8d8e8"))
		_text("确认键进入拆招谱选招页。", 612, 472, 15, GOLD, _title)
		return
	if selected >= BOSS_RUSH_INFO.size():
		_text("首 领 再 战", 610, 250, 31, GOLD, _title)
		_text("三圣连战 / 单挑重温", 612, 278, 15, Color("c8d8e8"))
		_rule(Vector2(875, 301), 512)
		_text("选择左侧首领即可直接进入强化单挑。", 612, 342, 20, IVORY, _title)
		_text("单挑模式不受首章关卡进度限制，可反复挑战与练习。", 612, 376, 15, Color("c8d8e8"))
		_text("三圣连战按 铁岳 → 归羽 → 绯月 顺序连续决战。", 612, 408, 15, Color("c8d8e8"))
		return
	var info: Dictionary = BOSS_RUSH_INFO[selected]
	var boss_icons: Array[StringName] = [&"ult_boss_warden", &"ult_boss_kite", &"ult_boss_swordmaster"]
	if selected == 0:
		_text(String(info["title"]), 610, 250, 30, GOLD, _title)
		var cleared_tag := "  ·  首章已破" if ProgressionManager.chapter1_cleared else ""
		_text(String(info["tag"]) + cleared_tag, 612, 278, 14, Color("c8d8e8"))
		draw_line(Vector2(612, 296), Vector2(1150, 296), Color("976f45"))
		for bi in range(3):
			var y := 338.0 + float(bi) * 71.0
			var col: Color = ChapterBoss.COLORS[bi]
			var b_slot := Rect2(608, y - 24, 48, 48)
			UiAssets.draw_frame_tex(self, &"slot_dark", b_slot, Color.WHITE)
			UiAssets.draw_icon(self, boss_icons[bi], b_slot.get_center(), 34.0, Color(1.0, 0.56, 0.64) if bi == 2 else Color.WHITE)
			UiAssets.draw_frame_tex(self, &"select_round", b_slot, col)
			_text(ChapterBoss.NAMES[bi], 666, y, 22, IVORY, _title)
			for si in range(bi + 1):
				UiAssets.draw_icon(self, &"star", Vector2(886.0 + float(si) * 20.0, y - 8.0), 17.0, GOLD)
			_text(ChapterBoss.HINTS[bi], 666, y + 21, 14, Color("d5deea"))
			var r_hp := ChapterBoss.get_rush_hp(bi, bi)
			var r_poise := ChapterBoss.get_rush_poise(bi, bi)
			var r_mult := ChapterBoss.RUSH_HP_MULTS[bi]
			_text("连战生命 %d  ·  韧性 %d  ·  升压 ×%.2f  ·  体型 %.1f×" % [r_hp, r_poise, r_mult, ChapterBoss.BOSS_IDLE_PIXEL_HEIGHTS[bi] * ChapterBoss.SPRITE_SCALE_BY_KIND[bi] / 95.6], 666, y + 40, 12, col.lightened(0.18))
		_text(String(info["desc"]), 612, 546, 14, IVORY)
		_text(String(info["note"]), 612, 570, 13, GOLD)
		_text(_boss_record_text(StringName(String(info.get("bucket", "")))), 612, 594, 13, Color("c8d8e8"))
		return
	var idx := clampi(selected - 1, 0, 2)
	var tint: Color = ChapterBoss.COLORS[idx]
	var crest_slot := Rect2(1078, 224, 68, 68)
	UiAssets.draw_frame_tex(self, &"slot_dark", crest_slot, Color.WHITE)
	UiAssets.draw_icon(self, boss_icons[idx], crest_slot.get_center(), 48.0, Color(1.0, 0.56, 0.64) if idx == 2 else Color.WHITE)
	UiAssets.draw_frame_tex(self, &"select_bracket", crest_slot.grow(2.0), tint)
	_text(String(info["tag"]), 614, 244, 15, tint.lightened(0.1), _title)
	_text(String(info["title"]), 612, 296, 38, IVORY, _title)
	draw_line(Vector2(612, 314), Vector2(1150, 314), Color("976f45"))
	_text(ChapterBoss.HINTS[idx], 612, 348, 17, IVORY)
	UiAssets.draw_nine_slice(self, &"panel_dark", Rect2(612, 368, 536, 44), 6.0, tint.lerp(Color.WHITE, 0.25))
	_text("生命 %d" % ChapterBoss.MAX_HP_BY_KIND[idx], 630, 396, 20, IVORY, _title)
	_text("韧性 %d" % ChapterBoss.MAX_POISE_BY_KIND[idx], 766, 396, 20, IVORY, _title)
	_text("速度 %.0f" % ChapterBoss.MOVE_SPEED_BY_KIND[idx], 898, 396, 20, IVORY, _title)
	_text("身高 %.1f×" % (ChapterBoss.BOSS_IDLE_PIXEL_HEIGHTS[idx] * ChapterBoss.SPRITE_SCALE_BY_KIND[idx] / 95.6), 1012, 396, 20, tint.lightened(0.2), _title)
	_text("强 化 机 制", 612, 440, 16, GOLD, _title)
	var next_y := _wrap_text(String(info["desc"]), 612, 464, 15, IVORY, 34)
	_text("战 术 提 示", 612, next_y + 9.0, 15, GOLD, _title)
	var after_note := _wrap_text(String(info["note"]), 612, next_y + 30.0, 14, Color("cfdbe8"), 35)
	var record_y := after_note + 20.0
	_text(_boss_record_text(StringName(String(info.get("bucket", "")))), 612, record_y, 14, tint.lightened(0.25))
	_text("击破后永久解锁专属必杀与首领遗物", 612, maxf(597.0, record_y + 22.0), 13, tint.lightened(0.16))


## One-line local best record for a boss bucket, shown on the BOSS_RUSH panel.
func _boss_record_text(bucket_id: StringName) -> String:
	var rec := ChallengeLedger.boss_record(bucket_id)
	if rec.is_empty():
		return "最佳记录：尚无记录"
	var t := float(rec.get("best_time_sec", 0.0))
	var time_str := "%02d:%02d" % [floori(t / 60.0), int(t) % 60]
	var grade := clampi(int(rec.get("best_grade", 0)), 0, InkScrollDoc.GRADE_LABELS.size() - 1)
	var preset_label := _preset_display_label(StringName(String(rec.get("best_preset_id", "custom"))))
	return "最佳记录：用时 %s · 卷分 %d（%s）· %s" % [time_str, int(rec.get("best_score", 0)), InkScrollDoc.GRADE_LABELS[grade], preset_label]


func _preset_display_label(preset_id: StringName) -> String:
	if preset_id == &"" or preset_id == &"custom":
		return "自定义构建"
	if ProgressionManager.BUILD_PRESETS.has(preset_id):
		var pmeta: Dictionary = ProgressionManager.BUILD_PRESETS[preset_id]
		return String(pmeta.get("name", String(preset_id)))
	return String(preset_id)


func _draw_option(i: int) -> void:
	var rect := _option_rect(i)
	var focus := selected == i
	var center := rect.get_center()
	var left := rect.position.x
	var y := center.y
	if focus:
		UiAssets.draw_nine_slice(self, &"banner_scroll", rect.grow(3.0), 8.0, Color(0.76, 0.20, 0.18, 0.96))
		UiAssets.draw_frame_tex(self, &"select_bracket", rect.grow(2.0), GOLD)
		UiAssets.draw_icon(self, &"star", Vector2(left + 26.0 + sin(_clock * 4.0) * 3.0, y), 20.0, GOLD)
	elif page == Page.RESULT:
		UiAssets.draw_nine_slice(self, &"panel_dark", rect.grow(-2.0), 5.0, Color(0.88, 0.88, 0.96, 0.90))
	else:
		UiAssets.draw_nine_slice(self, &"panel_dark", rect.grow(-2.0), 5.0, Color(0.75, 0.78, 0.88, 0.62))
	var title_option := page in [Page.TITLE, Page.MODES, Page.BOSS_RUSH, Page.TRIAL_SELECT, Page.TRAINING_SELECT]
	var font_size := (15 if options.size() > 3 else 20) if page == Page.RESULT else (27 if page == Page.TITLE else (28 if page == Page.BOSS_RUSH else (31 if page in [Page.MODES, Page.TRIAL_SELECT] else (19 if page == Page.TRAINING_SELECT else 24))))
	var x := left + 54 if title_option else center.x
	var opt_tint: Color = IVORY if focus else Color("d8dde4")
	if _training_option_locked(i):
		opt_tint = Color("7d8b9b")
	_text(options[i][0], x, y + 9, font_size, opt_tint, _title, not title_option)
	if page == Page.TITLE and focus and String(options[i][1]) == "chapter":
		_text("◀ ▶ 切换章节", rect.end.x + 14.0, y + 6.0, 14, GOLD, _body)


func _duration() -> String:
	return "%02d:%02d" % [floori(elapsed / 60), int(elapsed) % 60]


func _draw_record() -> void:
	var label: String = MODES[_mode]
	if not trial_id_view.is_empty():
		var tdef := TrialLibrary.get_trial(trial_id_view)
		label = "%s    ·    %s" % [String(tdef.get("full_title", "临帖")), String(tdef.get("tag", ""))]
	elif _mode == 5:
		label += "    ·    已过 %d / 3 波" % cleared
	elif _mode == 9:
		if selected_chapter_id == &"chapter2":
			label = "霜烬古驿 · 二章骨架    ·    击败首领 %d / 1" % bosses
		else:
			label += "    ·    击败首领 %d / 3" % bosses
	elif _mode == 10:
		label += "    ·    已破 %d / 3 圣" % bosses
	elif _mode >= 11 and _mode <= 13:
		label += "    ·    强化首领再战"
	_text(label, 72, 95, 19, GOLD, _body)
	_text(outcome, 68, 190, 82, Color("ff8d77") if outcome == "败北" else IVORY, _title)
	_rule(Vector2(324, 215), 502)
	var kill_label := "击破首领" if _mode >= 10 and _mode <= 13 else "击败对手"
	var kill_value := ("%d / 3" % bosses if _mode == 10 else str(bosses)) if _mode >= 10 and _mode <= 13 else str(kills)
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
	elif doc.outcome == "演武录":
		archive_line = "练习收卷  ·  演武留痕，不入藏卷阁"
	else:
		archive_line = "此卷未入藏  ·  胜利之卷方可留阁"
	if not trial_id_view.is_empty() and doc.victory:
		var seal_parts: Array[String] = []
		for key: StringName in trial_earned_seals:
			seal_parts.append(TrialLibrary.seal_label(key) + ("·新" if key in trial_new_seals else ""))
		var seal_text := " ".join(seal_parts) if not seal_parts.is_empty() else "未得"
		archive_line = "临帖试炼 · 帖印 %s%s" % [seal_text, ("  ·  入藏第 %d 席" % ink_rank) if ink_rank > 0 else ""]
		archive_tint = GOLD
	_text(archive_line, cx, 552, 16, archive_tint, _title, true)
	var action_line := ink_note if not ink_note.is_empty() else "P  导出高清墨卷 PNG"
	_text(action_line, cx, 582, 14, GOLD if ink_note.is_empty() else Color("8fe0c6"), _body, true)


# GUIDE kb strings in CombatHUD.GUIDE use fixed J/K/L/Spc/W/S glyphs;
# re-express them through the live keybind labels so rebinding updates
# the scroll page (CombatHUD's own guide panel is owned elsewhere).
func _dynamic_guide_kb(raw: String) -> String:
	var light_lbl := SettingsManager.get_action_key_label(&"attack_light")
	var heavy_lbl := SettingsManager.get_action_key_label(&"attack_heavy")
	var dash_lbl := SettingsManager.get_action_key_label(&"dash")
	var jump_lbl := SettingsManager.get_action_key_label(&"jump")
	var up_lbl := SettingsManager.get_aim_key_label(&"aim_up")
	var down_lbl := SettingsManager.get_aim_key_label(&"aim_down")
	var out := ""
	var i := 0
	while i < raw.length():
		if raw.substr(i, 3) == "Spc":
			out += jump_lbl
			i += 3
			continue
		match raw[i]:
			"J":
				out += light_lbl
			"K":
				out += heavy_lbl
			"L":
				out += dash_lbl
			"W":
				out += up_lbl
			"S":
				out += down_lbl
			_:
				out += raw[i]
		i += 1
	return out


func _scroll_moves() -> Dictionary:
	if not moves_ref.is_empty():
		return moves_ref
	if _scroll_moves_cache.is_empty():
		_scroll_moves_cache = MoveLibrary.load_or_build_moves()
	return _scroll_moves_cache


func _scroll_graph() -> ComboGraphData:
	if _scroll_graph_cache == null:
		_scroll_graph_cache = MoveLibrary.load_or_build_combo_graph()
	return _scroll_graph_cache


## Truncate text with an ellipsis so it fits max_w px at px font size.
func _fit_text(value: String, px: int, max_w: float) -> String:
	if _body.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x <= max_w:
		return value
	var out := value
	while out.length() > 1 and _body.get_string_size(out + "…", HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > max_w:
		out = out.left(out.length() - 1)
	return out + "…"


func _short_chars(value: String, max_chars: int) -> String:
	if value.length() <= max_chars:
		return value
	return value.left(max_chars - 1) + "…"


func _scroll_short_name(move_id: StringName, moves: Dictionary) -> String:
	var mv: MoveData = moves.get(move_id, null)
	var full := mv.display_name if mv != null else String(move_id)
	return _short_chars(full, 7)


## Canonical teaching order inside a bucket; unlisted ids keep dict order.
func _ordered_ids(ids: Array, preferred: Array) -> Array:
	var out: Array = []
	for pid: StringName in preferred:
		if pid in ids and not (pid in out):
			out.append(pid)
	for mid: StringName in ids:
		if not (mid in out):
			out.append(mid)
	return out


func _scroll_buckets(moves: Dictionary) -> Dictionary:
	var buckets := {&"ground": [], &"air": [], &"special": [], &"skill": [], &"ult": []}
	for move_id: StringName in moves.keys():
		var mv: MoveData = moves[move_id]
		var group := MoveLibrary.classify_move(move_id, mv)
		(buckets[group] as Array).append(move_id)
	buckets[&"ground"] = _ordered_ids(buckets[&"ground"], [
		&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5", &"ground_x4_y",
		&"ground_launcher_xy", &"ground_upper_up_y", &"ground_breaker_xxy", &"ground_breaker_y2",
		&"ground_heavy_y", &"ground_heavy_y2", &"ground_heavy_y3",
		&"ground_flurry_xxxy", &"ground_flurry_y2", &"ground_iaido_hold_y", &"iaido_aftershock", &"ground_low_sweep",
	])
	buckets[&"air"] = _ordered_ids(buckets[&"air"], [
		&"air_x1", &"air_x2", &"air_x3", &"air_x4",
		&"air_whirlwind_xy", &"air_cyclone_lift", &"air_slam_y", &"air_helm_y",
	])
	buckets[&"special"] = _ordered_ids(buckets[&"special"], [
		&"dash_pierce_x", &"dash_pierce_x2", &"dash_cyclone_y", &"flash_counter",
	])
	buckets[&"skill"] = _ordered_ids(buckets[&"skill"], CustomComboManager.SKILL_ORDER)
	buckets[&"ult"] = _ordered_ids(buckets[&"ult"], ProgressionManager.ULTIMATE_ORDER)
	return buckets


func _scroll_key_label(action: StringName, pad: bool) -> String:
	if pad:
		return "Y" if action == &"attack_heavy" else "X"
	return SettingsManager.get_action_key_label(action)


func _draw_scroll_row(x: float, y: float, move_id: StringName, moves: Dictionary, graph: ComboGraphData, pad: bool, ink: Color, red: Color) -> void:
	var mv: MoveData = moves.get(move_id, null)
	var locked := not ProgressionManager.is_move_unlocked(move_id)
	var name_col := Color(Color("8a7f72"), 0.62) if locked else ink
	var data_col := Color(Color("8a7f72"), 0.55) if locked else Color("4a4238")
	var node_col := Color(Color("912d20"), 0.72) if locked else Color("6b5a44")
	draw_line(Vector2(x, y + 4.5), Vector2(x + 540.0, y + 4.5), Color(Color(ink), 0.07), 1.0)
	var full_name := mv.display_name if mv != null else String(move_id)
	_text(_fit_text(full_name, 12, 146.0), x, y, 12, name_col)
	var totals := MoveLibrary.get_move_totals(move_id, moves)
	var stats := "%d伤·%d韧" % [int(totals["damage"]), int(totals["poise"])]
	if int(totals["hits"]) > 1:
		stats += "·%d段" % int(totals["hits"])
	_text(_fit_text(stats, 11, 96.0), x + 152.0, y, 11, data_col)
	var succ := graph.get_successors(move_id, 2)
	var next_text := "终式"
	if not succ.is_empty():
		var parts: Array[String] = []
		for sid: StringName in succ:
			var sname := _scroll_short_name(sid, moves)
			if not ProgressionManager.is_move_unlocked(sid):
				sname += "·未学"
			parts.append(sname)
		next_text = "可接→" + "/".join(parts)
		var act := graph.get_successor_input_action(move_id)
		if act != &"":
			next_text += "(%s)" % _scroll_key_label(act, pad)
	_text(_fit_text(next_text, 11, 168.0), x + 254.0, y, 11, data_col)
	var node_label := ProgressionManager.get_move_node_label(move_id)
	if locked:
		node_label = "未学·" + node_label
	_text(_fit_text(node_label, 11, 112.0), x + 428.0, y, 11, node_col)


func _draw_scroll_group(x: float, header_y: float, title: String, ids: Array, moves: Dictionary, graph: ComboGraphData, pad: bool, ink: Color, red: Color, show_columns: bool) -> float:
	_text(title, x, header_y, 17, red, _title)
	if show_columns:
		_text("伤害·削韧", x + 152.0, header_y, 10, Color("6b5a44"))
		_text("可接派生", x + 254.0, header_y, 10, Color("6b5a44"))
		_text("所属节点", x + 428.0, header_y, 10, Color("6b5a44"))
	draw_line(Vector2(x, header_y + 8.0), Vector2(x + 540.0, header_y + 8.0), Color("976f45"), 1.0)
	var y := header_y + 24.0
	if show_columns:
		y += 12.0
	for move_id: StringName in ids:
		_draw_scroll_row(x, y, move_id, moves, graph, pad, ink, red)
		y += 15.5
	return y


func _draw_scroll(pad: bool) -> void:
	draw_rect(Rect2(-_origin(), size), Color("07142766"))
	draw_texture_rect(SCROLL_ART, Rect2(36, 12, 1208, 695), false)
	var red := Color("912d20")
	var ink := Color("232031")
	_text("招 式 卷 轴", 640, 167, 40, ink, _title, true)
	_text("返回  ×", 1068, 151, 18, red)
	var moves := _scroll_moves()
	var graph := _scroll_graph()
	var buckets := _scroll_buckets(moves)
	var learned := 0
	var total := 0
	for group: StringName in buckets.keys():
		for move_id: StringName in buckets[group]:
			total += 1
			if ProgressionManager.is_move_unlocked(move_id):
				learned += 1
	var legend := "灰显 = 未学习（标节点） · 伤韧 = 各段求和 · 已学 %d/%d" % [learned, total]
	_text(_fit_text(legend, 12, 540.0), 84, 196, 12, Color("6b5a44"))
	draw_line(Vector2(640, 205), Vector2(640, 660), Color("99753d88"))
	var col0 := 84.0
	var col1 := 656.0
	var ground_ids: Array = (buckets[&"ground"] as Array).duplicate()
	ground_ids.append_array(buckets[&"special"])
	var end0 := _draw_scroll_group(col0, 224.0, "壹 · 地面招式（基础 + 树招）", ground_ids, moves, graph, pad, ink, red, true)
	# Teaching notes under the ground list: combo-entry shorthand (dynamic key
	# labels) plus per-move定位 remarks from MoveLibrary.
	var note_y := end0 + 14.0
	var chain_kb := "X·X·X·X·X" if pad else _dynamic_guide_kb("J · J · J · J · J")
	_text(_fit_text("地面轻连入招：%s 逐段续接；↑+%s 直挑 / ↓+%s 扫地" % [chain_kb, _scroll_key_label(&"attack_heavy", pad), _scroll_key_label(&"attack_heavy", pad)], 11, 540.0), col0, note_y, 11, Color("6b5a44"))
	note_y += 16.0
	for move_id: StringName in moves.keys():
		var note := MoveLibrary.get_move_note(move_id)
		if note.is_empty():
			continue
		_text(_fit_text(note, 11, 540.0), col0, note_y, 11, red)
		note_y += 16.0
	var y1 := _draw_scroll_group(col1, 224.0, "贰 · 空中招式", buckets[&"air"], moves, graph, pad, ink, red, true)
	y1 = _draw_scroll_group(col1, y1 + 6.0, "叁 · 技能（%s / %s 槽）" % [_scroll_key_label(&"skill_i", pad) if not pad else "LB", _scroll_key_label(&"skill_o", pad) if not pad else "RB"], buckets[&"skill"], moves, graph, pad, ink, red, false)
	_draw_scroll_group(col1, y1 + 6.0, "肆 · 必杀", buckets[&"ult"], moves, graph, pad, ink, red, false)
	var hint := "左摇杆 移动    A 跳跃    B / RT 瞬步    X 轻击    Y 重击    LB / RB 双技    ↓ + A 下落" if pad else "%s/%s 移动   %s 跳跃   %s 瞬步   %s 轻击   %s 重击   %s / %s 双技   C 工坊   V 换动作" % [
		SettingsManager.get_action_key_label(&"move_left"), SettingsManager.get_action_key_label(&"move_right"),
		SettingsManager.get_action_key_label(&"jump"), SettingsManager.get_action_key_label(&"dash"),
		SettingsManager.get_action_key_label(&"attack_light"), SettingsManager.get_action_key_label(&"attack_heavy"),
		SettingsManager.get_action_key_label(&"skill_i"), SettingsManager.get_action_key_label(&"skill_o"),
	]
	var hint_px := 16
	while hint_px > 11 and _body.get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, hint_px).x > 1220.0:
		hint_px -= 1
	_text(hint, 640, 682, hint_px, ink, _body, true)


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

	# 3 Header Tabs & Close button (Crusenho pixel frames + real tab icons!)
	var tabs := [["武学招式树", red, &"tree"], ["物品行囊", jade_ink, &"item"], ["自创连段", cyan_ink, &"scroll"]]
	for ti in range(3):
		var tr := Rect2(138.0 + float(ti) * 142.0, 120.0, 136.0, 34.0)
		var tcol: Color = tabs[ti][1]
		UiAssets.draw_nine_slice(self, &"panel_scroll", tr, 5.0, tcol.lightened(0.18) if ws_tab == ti else Color(0.96, 0.92, 0.84, 0.94))
		if ws_tab == ti:
			UiAssets.draw_nine_slice(self, &"select_bracket", tr.grow(1.5), 5.0, tcol)
		UiAssets.draw_icon(self, tabs[ti][2], Vector2(tr.position.x + 19.0, tr.get_center().y), 20.0, Color.WHITE)
		_text(String(tabs[ti][0]), tr.get_center().x + 9.0, 143, 14, IVORY if ws_tab == ti else ink, _title, true)

	var titles := ["武 学 构 筑 树", "物 品 行 囊 · 藏 品", "自 创 连 段 工 坊"]
	_text(titles[clampi(ws_tab, 0, 2)], 790, 148, 28, ink, _title, true)
	var close_r := Rect2(1042.0, 124.0, 100.0, 28.0)
	UiAssets.draw_nine_slice(self, &"button_key", close_r, 5.0, Color(0.96, 0.88, 0.78, 0.92))
	UiAssets.draw_frame_tex(self, &"ui_cross", Rect2(close_r.end.x - 21.0, close_r.position.y + 7.0, 13.0, 13.0), red)
	_text("返回开战", close_r.position.x + 12.0, 144, 15, red)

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
	var enforce_tree := ProgressionManager.enforce_skill_tree
	var gold_ink := Color("9a5d08")
	var gold_rim := Color("c78618")

	# Status Bar (y=158..186)
	UiAssets.draw_nine_slice(self, &"panel_scroll", Rect2(136, 158, 1008, 28), 5.0, Color(0.95, 0.90, 0.80, 0.95))
	UiAssets.draw_icon(self, &"star", Vector2(152.0, 172.0), 18.0, Color.WHITE)
	var mode_txt := "悟剑 Lv.%d · 零数值膨胀" % lv if enforce_tree else "悟剑 Lv.%d · 自由演武可直接点亮宗师流派" % lv
	_text(mode_txt, 166, 177, 13, ink, _title)
	var xp_bar := Rect2(456, 166, 150, 12)
	var xp_ratio := 1.0 if xp_req <= 0 else clampf(float(xp_cur) / float(xp_req), 0.0, 1.0)
	UiAssets.draw_pixel_bar(self, &"bar_gold", &"bar_fill_gold", xp_bar, xp_ratio, Color(0.96, 0.88, 0.70), Color.WHITE)
	var xp_lbl := "已满级" if xp_req <= 0 else "%d/%d XP" % [xp_cur, xp_req]
	_text(xp_lbl, 614, 177, 12, muted)
	var pt_col := red if pts > 0 else muted
	UiAssets.draw_icon(self, &"tree", Vector2(740.0, 172.0), 18.0, Color.WHITE if pts > 0 else Color(0.75, 0.72, 0.68, 0.75))
	var pts_txt := "可用招式点: %d   (已习得 %d/16)" % [pts, ProgressionManager.get_unlocked_node_count()]
	if not enforce_tree:
		pts_txt = "可用招式点: %d  (已习得 %d/16 · 宗师 %d/4)" % [pts, ProgressionManager.get_unlocked_node_count(), ProgressionManager.get_active_keystones().size()]
	_text(pts_txt, 754, 177, 13, pt_col, _title)

	# Row 0: I (Quick Item) & O (Replaceable Boss Ultimate) (y=190..236)
	var r0_focus := ws_row == 0 and ws_hover_preset < 0 and not ws_hover_respec
	var item_id := ProgressionManager.equipped_item_id
	var item_meta := ProgressionManager.get_item_meta(item_id)
	var item_col: Color = item_meta.get("color", Color("54f0a8"))
	var i_card := _ws_item_card_rect()
	var i_sel := r0_focus and ws_col == 0
	UiAssets.draw_nine_slice(self, &"panel_scroll", i_card, 6.0, Color(1.0, 0.88, 0.80, 0.96) if i_sel else Color(0.98, 0.94, 0.86, 0.95))
	if i_sel:
		UiAssets.draw_nine_slice(self, &"select_bracket", i_card.grow(2.0), 5.0, red)
	var i_cap := Rect2(i_card.position.x + 7.0, i_card.position.y + 4.0, 38.0, 38.0)
	UiAssets.draw_frame_tex(self, &"slot_dark", i_cap, Color.WHITE)
	UiAssets.draw_icon(self, item_id, i_cap.get_center(), 28.0, Color.WHITE)
	UiAssets.draw_nine_slice(self, &"select_round", i_cap, 5.0, item_col)
	_text("LB" if pad else SettingsManager.get_action_key_label(&"skill_i"), i_cap.position.x + 6.0, i_cap.position.y + 12.0, 10, item_col, _title)
	_text("道具 · %s  (×%d)" % [String(item_meta["name"]), ProgressionManager.get_item_charges(item_id)], 190, 210, 15, red if i_sel else ink, _title)
	_text(String(item_meta["tag"]) + "   ◀ 按 I / 切行囊 ▶", 190, 228, 11, jade_ink)

	var ult_id := ProgressionManager.equipped_ultimate_id
	var ult_meta := ProgressionManager.get_ultimate_meta(ult_id)
	var ult_col: Color = ult_meta.get("color", Color("ff4d6d"))
	var unlocked_ults := ProgressionManager.get_unlocked_ultimates_list()
	var o_card := _ws_ult_card_rect()
	var o_sel := r0_focus and ws_col == 1
	UiAssets.draw_nine_slice(self, &"panel_scroll", o_card, 6.0, Color(1.0, 0.88, 0.80, 0.96) if o_sel else Color(0.98, 0.94, 0.86, 0.95))
	if o_sel:
		UiAssets.draw_nine_slice(self, &"select_bracket", o_card.grow(2.0), 5.0, red)
	var o_cap := Rect2(o_card.position.x + 7.0, o_card.position.y + 4.0, 38.0, 38.0)
	UiAssets.draw_frame_tex(self, &"slot_dark", o_cap, Color.WHITE)
	UiAssets.draw_icon(self, ult_id, o_cap.get_center(), 28.0, Color(1.0, 0.56, 0.64) if ult_id == &"ult_boss_swordmaster" else Color.WHITE)
	UiAssets.draw_nine_slice(self, &"select_round", o_cap, 5.0, ult_col)
	_text("RB" if pad else SettingsManager.get_action_key_label(&"skill_o"), o_cap.position.x + 6.0, o_cap.position.y + 12.0, 10, ult_col, _title)
	_text("必杀 · %s" % String(ult_meta["name"]), 702, 210, 15, red if o_sel else ink, _title)
	_text("已解锁 %d/4 首领必杀   ◀ 按 O / 点击替换 ▶" % unlocked_ults.size(), 702, 228, 11, red if unlocked_ults.size() > 1 else muted)

	# Quick Build Preset Bar & [R] Respec Button (y=242..268)
	_text("快切流派", 140, 260, 13, muted, _title)
	for pi in range(ProgressionManager.PRESET_ORDER.size()):
		var pid: StringName = ProgressionManager.PRESET_ORDER[pi]
		var pmeta: Dictionary = ProgressionManager.BUILD_PRESETS[pid]
		var pcol: Color = pmeta.get("color", gold_rim)
		var pr := _ws_preset_rect(pi)
		var is_active := ProgressionManager.active_preset_id == pid
		var is_hov := ws_hover_preset == pi
		var pill_tint := pcol.lerp(Color(1.0, 0.96, 0.86, 0.98), 0.72) if is_active else (Color(1.0, 0.93, 0.82, 0.98) if is_hov else Color(0.95, 0.90, 0.80, 0.92))
		UiAssets.draw_nine_slice(self, &"panel_scroll", pr, 4.0, pill_tint)
		if is_active:
			draw_rect(pr.grow(0.5), pcol.darkened(0.26), false, 2.2)
		elif is_hov:
			draw_rect(pr, pcol.darkened(0.18), false, 1.8)
		UiAssets.draw_icon(self, StringName(pmeta.get("icon", &"star")), Vector2(pr.position.x + 15.0, pr.get_center().y), 17.0, Color.WHITE)
		var title_str := "[%d] %s" % [pi + 1, String(pmeta["name"])]
		var title_w := _title.get_string_size(title_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x
		_text(title_str, pr.position.x + 27.0, pr.position.y + 18.0, 12, ink, _title)
		_text(String(pmeta["tag"]), pr.position.x + 33.0 + title_w, pr.position.y + 18.0, 10, Color("2e2638") if is_active else muted)

	var respec_r := _ws_respec_rect()
	UiAssets.draw_nine_slice(self, &"button_key", respec_r, 4.0, Color(1.0, 0.86, 0.78, 0.96) if ws_hover_respec else Color(0.96, 0.89, 0.79, 0.92))
	if ws_hover_respec:
		draw_rect(respec_r, red, false, 1.8)
	UiAssets.draw_icon(self, &"reset", Vector2(respec_r.position.x + 17.0, respec_r.get_center().y), 15.0, Color.WHITE)
	_text("[R] 洗点", respec_r.get_center().x + 8.0, respec_r.position.y + 18.0, 12, red, _title, true)

	# Rows 1..4: 4 Branches x 4 Tiers Visual Skill Tree (y=274..520)
	var detail_title := ""
	var detail_desc := ""
	var detail_extra := ""
	for bi in range(4):
		var branch_id: StringName = ProgressionManager.BRANCH_ORDER[bi]
		var b_meta: Dictionary = ProgressionManager.BRANCH_META[branch_id]
		var nodes: Array = ProgressionManager.BRANCH_NODES[branch_id]
		var ry := _ws_tree_row_y(bi)
		var row_focus := ws_row == 1 + bi and ws_hover_preset < 0 and not ws_hover_respec
		if row_focus:
			UiAssets.draw_nine_slice(self, &"panel_scroll", Rect2(132, ry - 4.0, 1016, 56.0), 5.0, Color(1.0, 0.94, 0.82, 0.65))
		var b_slot := Rect2(138.0, ry + 6.0, 36.0, 36.0)
		UiAssets.draw_frame_tex(self, &"slot_dark", b_slot, Color.WHITE)
		UiAssets.draw_icon(self, StringName("branch_" + String(branch_id)), b_slot.get_center(), 24.0, Color.WHITE)
		UiAssets.draw_nine_slice(self, &"select_round", b_slot, 5.0, b_meta.get("color", red))
		_text(String(b_meta.get("short", b_meta["name"])), 180, ry + 21, 14, red if row_focus else ink, _title)
		_text(String(b_meta["tag"]), 180, ry + 40, 12, muted)

		for ti in range(nodes.size()):
			var nid: StringName = nodes[ti]
			var cfg: Dictionary = ProgressionManager.TREE_NODES[nid]
			var is_keystone := bool(cfg.get("is_keystone", false))
			var learned := ProgressionManager.is_node_unlocked(nid)
			var can_learn := ProgressionManager.can_unlock_node(nid)
			var keystone_active := is_keystone and ProgressionManager.has_keystone(nid)
			var card := _ws_tree_node_rect(bi, ti)
			var is_sel := row_focus and ws_col == ti

			if ti < nodes.size() - 1:
				var next_id: StringName = nodes[ti + 1]
				var gold_link := ti == 2 and (learned or (not enforce_tree and ProgressionManager.has_keystone(next_id)))
				var line_col := gold_rim if gold_link else (jade_ink if learned else Color("8a786088"))
				var ly := ry + 24.0
				if gold_link:
					draw_line(Vector2(card.end.x, ly), Vector2(card.end.x + 24.0, ly), Color(1.0, 0.84, 0.28, 0.45), 5.5)
				draw_line(Vector2(card.end.x, ly), Vector2(card.end.x + 24.0, ly), line_col, 2.5 if (learned or gold_link) else 1.5)
				UiAssets.draw_frame_tex(self, &"ui_arrow", Rect2(card.end.x + 10.0, ly - 7.0, 14.0, 14.0), line_col)

			var card_mod := Color(0.92, 0.88, 0.78, 0.88)
			if is_keystone:
				if keystone_active:
					card_mod = Color(1.0, 0.92, 0.62, 0.98)
				elif not enforce_tree or can_learn:
					card_mod = Color(1.0, 0.95, 0.78, 0.96)
				else:
					card_mod = Color(0.95, 0.89, 0.74, 0.90)
			else:
				card_mod = Color(0.84, 0.96, 0.86, 0.96) if learned else (Color(0.84, 0.96, 1.0, 0.96) if can_learn else Color(0.92, 0.88, 0.78, 0.88))
			if is_sel:
				card_mod = Color(1.0, 0.90, 0.74, 0.98) if is_keystone else Color(1.0, 0.88, 0.78, 0.98)
			UiAssets.draw_nine_slice(self, &"panel_scroll", card, 5.0, card_mod)

			if is_sel:
				draw_rect(card.grow(1.5), red, false, 2.5)
			elif is_keystone:
				if keystone_active:
					draw_rect(card, gold_rim, false, 2.4)
					draw_rect(card.grow(-2.0), Color(1.0, 0.90, 0.45, 0.72), false, 1.0)
				elif not enforce_tree or can_learn:
					draw_rect(card, Color("b87a1e"), false, 1.8)
			elif learned:
				draw_rect(card, jade_ink, false, 2.0)
			elif can_learn:
				draw_rect(card, cyan_ink, false, 1.8)

			var n_slot := Rect2(card.position.x + 5.0, card.position.y + 6.0, 36.0, 36.0)
			var slot_lit := keystone_active or learned or can_learn or (is_keystone and not enforce_tree)
			UiAssets.draw_frame_tex(self, &"slot_dark", n_slot, Color.WHITE if slot_lit else Color(0.65, 0.65, 0.70, 0.82))
			UiAssets.draw_icon(self, nid, n_slot.get_center(), 26.0, Color.WHITE if slot_lit else Color(0.62, 0.62, 0.68, 0.65))
			if keystone_active or (not is_keystone and learned):
				UiAssets.draw_frame_tex(self, &"ui_check", Rect2(n_slot.end.x - 11.0, n_slot.position.y - 2.0, 13.0, 11.0), Color.WHITE)
			if is_keystone:
				UiAssets.draw_icon(self, &"star", Vector2(card.end.x - 11.0, card.position.y + 11.0), 14.0, Color.WHITE if keystone_active else Color(0.92, 0.78, 0.44, 0.78))

			var status_txt := ""
			var st_col := muted
			if is_keystone and not enforce_tree:
				status_txt = "已激活" if keystone_active else "可启用"
				st_col = jade_ink if keystone_active else gold_ink
			else:
				status_txt = "已习得" if learned else ("可学 %d点" % int(cfg["cost"]) if can_learn else ("前置·%d点" % int(cfg["cost"]) if cfg["parent"] != &"" and not ProgressionManager.is_node_unlocked(cfg["parent"]) else "需 %d点" % int(cfg["cost"])))
				st_col = jade_ink if learned else (red if can_learn else muted)

			_text(String(cfg["name"]), card.position.x + 46.0, card.position.y + 19.0, 13, (gold_ink if is_keystone and keystone_active else ink) if (slot_lit or is_sel) else muted, _title)
			_text(String(cfg["input"]), card.position.x + 46.0, card.position.y + 38.0, 10, (gold_ink if is_keystone else red) if slot_lit else muted)
			var sw := _body.get_string_size(status_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 10).x
			_text(status_txt, card.end.x - sw - 8.0, card.position.y + 38.0, 10, st_col)

			if is_sel:
				if is_keystone:
					detail_title = "★ %s  [%s]" % [String(cfg["name"]), String(cfg["input"])]
					detail_desc = String(cfg["desc"])
					if not enforce_tree:
						detail_extra = "自由演武已激活 · 按 Enter / 左键关闭该宗师流派" if keystone_active else "自由演武免点直启 · 按 Enter / 左键点亮宗师流派"
					else:
						detail_extra = "已习得 · 宗师核心生效中" if learned else ("按 Enter / 左键消耗 %d 点习得宗师核心" % int(cfg["cost"]) if can_learn else "需先习得本支三阶招式并持有 %d 招式点" % int(cfg["cost"]))
				else:
					detail_title = "%s  [%s]" % [String(cfg["name"]), String(cfg["input"])]
					detail_desc = String(cfg["desc"])
					detail_extra = "已习得" if learned else ("按 Enter / 左键消耗 %d 点习得" % int(cfg["cost"]) if can_learn else "需先习得前置节点或升级获取招式点")

	# Bottom Detail Panel (y=520..588, cleanly above parchment hairline at y=593)
	draw_line(Vector2(138, 520), Vector2(1142, 520), Color("976f45"))
	if ws_hover_preset >= 0 and ws_hover_preset < ProgressionManager.PRESET_ORDER.size():
		var hpid: StringName = ProgressionManager.PRESET_ORDER[ws_hover_preset]
		var hpmeta: Dictionary = ProgressionManager.BUILD_PRESETS[hpid]
		detail_title = "快切流派 [%d] · %s" % [ws_hover_preset + 1, String(hpmeta["name"])]
		detail_desc = String(hpmeta["tag"])
		detail_extra = "按 %d 或左键一键套用（自由演武点亮双宗师核心，首章按顺序自动配点）" % (ws_hover_preset + 1)
	elif ws_hover_respec:
		detail_title = "重置洗点 [R]"
		detail_desc = "退还全部招式点并重置当前构筑树（自由演武同时清空宗师核心）"
		detail_extra = "随时零损耗洗点 · 按 R 或左键执行"
	elif r0_focus:
		if ws_col == 0:
			detail_title = "%s 键道具 · %s" % [SettingsManager.get_action_key_label(&"skill_i"), String(item_meta["name"])]
			detail_desc = String(item_meta["desc"])
			detail_extra = "%s · 剩余 %d 次（战斗中按 %s 快捷轮切已拥有道具）" % [String(item_meta.get("source", "")), ProgressionManager.get_item_charges(item_id), SettingsManager.get_action_key_label(&"cycle_item") ]
		else:
			detail_title = "%s 键必杀 · %s" % [SettingsManager.get_action_key_label(&"skill_o"), String(ult_meta["name"])]
			detail_desc = String(ult_meta["desc"])
			var next_locked := ""
			for uid: StringName in ProgressionManager.ULTIMATE_ORDER:
				if not ProgressionManager.is_ultimate_unlocked(uid):
					next_locked = String(ProgressionManager.ULTIMATE_META[uid]["unlock_hint"])
					break
			detail_extra = "剑意满 100% 释放" + ("" if next_locked.is_empty() else " · 下一个解锁：" + next_locked)
	if detail_title.is_empty():
		detail_title = "四支四阶武学构筑（16 节点含 4 宗师核心）"
		detail_desc = "基础招式天生自带 · 按 1/2/3 快切流派 · 升级绝不膨胀数值"
	_text("%s   |   %s" % [detail_title, detail_desc], 640, 542, 14, ink, _body, true)
	if not detail_extra.is_empty():
		_text(detail_extra, 640, 563, 13, red, _body, true)
	var ws_hint := "↑↓←→ 选节点   A 研习/启用   Start/B 返回" if pad else "↑↓←→ 选节点   Enter/J 研习/启用   1/2/3 快切流派   I/O 切技   R 洗点   Tab 切页   Esc/C 返回"
	_text(ws_hint, 640, 584, 12, muted, _body, true)


func _draw_item_bag_tab(_pad: bool, red: Color, ink: Color, muted: Color, cyan_ink: Color, jade_ink: Color) -> void:
	var sections := [
		{"title": "常备战术道具（茶龛自动补满）", "items": ProgressionManager.CORE_ITEMS, "accent": jade_ink},
		{"title": "场景掉落奇物（打碎灯笼柱 / 火油盆 / 障子门获得 · 一次性消耗）", "items": ProgressionManager.DROP_ITEMS, "accent": Color("b86416")},
		{"title": "首领专属遗物（击败三场首领永久解锁 · 装配至 %s 键）" % SettingsManager.get_action_key_label(&"skill_i"), "items": ProgressionManager.BOSS_ITEMS, "accent": red},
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
			var card_mod := Color(1.0, 0.88, 0.80, 0.98) if is_sel else (Color(0.84, 0.96, 0.86, 0.95) if equipped else (Color(0.98, 0.94, 0.86, 0.95) if unlocked else Color(0.88, 0.85, 0.78, 0.82)))
			UiAssets.draw_nine_slice(self, &"panel_scroll", card, 5.0, card_mod)
			if is_sel:
				UiAssets.draw_frame_tex(self, &"select_bracket", card.grow(2.0), red)
			elif equipped:
				UiAssets.draw_frame_tex(self, &"select_round", card, jade_ink)
			var dot_col: Color = meta.get("color", cyan_ink)
			var i_slot := Rect2(card.position.x + 8.0, card.position.y + 11.0, 46.0, 46.0)
			UiAssets.draw_frame_tex(self, &"slot_dark", i_slot, Color.WHITE if unlocked else Color(0.60, 0.60, 0.66, 0.78))
			UiAssets.draw_icon(self, iid, i_slot.get_center(), 32.0, Color.WHITE if unlocked else Color(0.55, 0.55, 0.60, 0.55))
			UiAssets.draw_frame_tex(self, &"select_round", i_slot, dot_col if unlocked else Color(0.52, 0.50, 0.48, 0.55))
			_text(String(meta["name"]), card.position.x + 62, card.position.y + 25, 14, ink if unlocked else muted, _title)
			_text(String(meta["tag"]), card.position.x + 62, card.position.y + 44, 11, cyan_ink if unlocked else muted)
			var st_str := "已装配 ×%d" % charges if equipped else ("库存 ×%d" % charges if unlocked else ("未拾取" if meta["category"] == &"drop" else "首领未破"))
			var st_col := red if equipped else (jade_ink if unlocked else muted)
			var sw := _body.get_string_size(st_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
			_text(st_str, card.end.x - sw - 8.0, card.position.y + 62, 11, st_col)

	draw_line(Vector2(138, 526), Vector2(1142, 526), Color("976f45"))
	var sm := ProgressionManager.get_item_meta(sel_id)
	_text("%s   |   %s" % [String(sm["name"]), String(sm["desc"])], 640, 550, 15, ink, _body, true)
	_text("来源：%s   ·   战斗中按 %s 可直接轮切所有有库存道具" % [String(sm.get("source", "")), SettingsManager.get_action_key_label(&"cycle_item")], 640, 571, 13, red, _body, true)
	_text("↑↓←→ 浏览行囊   Enter / 左键 装配至 %s 键   Tab 切换武学树 / 自创连段   Esc / C 返回" % SettingsManager.get_action_key_label(&"skill_i"), 640, 593, 13, muted, _body, true)


## Why a custom-chain step cannot trigger in combat ("" = fine). Mirrors the
## validity rules CustomComboManager.resolve_next_step enforces: the move must
## sit in the chain's pool, match the chain's air state, and be learned.
func _custom_step_problem(chain_id: StringName, step: Dictionary, moves: Dictionary) -> String:
	var mid: StringName = step.get("move_id", &"")
	var mv: MoveData = moves.get(mid, null)
	var mname := mv.display_name if mv != null else String(mid)
	if not (mid in CustomComboManager.get_pool_for_chain(chain_id)):
		return "「%s」不在本链招式池" % mname
	if mv != null:
		if chain_id == &"air_light" and mv.required_air_state == MoveData.AirState.GROUND_ONLY:
			return "「%s」为地面招，空中链不可达" % mname
		if chain_id != &"air_light" and mv.required_air_state == MoveData.AirState.AIR_ONLY:
			return "「%s」为空中招，地面链不可达" % mname
	if not ProgressionManager.is_move_unlocked(mid):
		return "「%s」未学习（%s），实战将被拦下" % [mname, ProgressionManager.get_move_node_label(mid)]
	return ""


func _custom_chain_problems(chain_id: StringName, chain: Array, moves: Dictionary) -> Array[String]:
	var out: Array[String] = []
	for si in range(chain.size()):
		var problem := _custom_step_problem(chain_id, chain[si], moves)
		if not problem.is_empty():
			out.append("第%d步·%s" % [si + 1, problem])
	return out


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
	var active_chain_id: StringName = &"ground_light"
	var active_chain_title := String(CustomComboManager.CHAIN_LABELS[&"ground_light"])
	for ci in range(3):
		var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
		var chain := CustomComboManager.get_editable_chain(cid)
		var row_idx := 2 + ci
		var row_focus := ws_row == row_idx
		var ry := 256.0 + float(ci) * 80.0
		if row_focus:
			active_stats_chain = chain
			active_chain_id = cid
			active_chain_title = String(CustomComboManager.CHAIN_LABELS[cid])
			draw_rect(Rect2(132, ry - 6.0, 1016, 64.0), Color("b88b4822"))
		var cname := String(CustomComboManager.CHAIN_LABELS[cid])
		_text(cname, 144, ry + 22, 16, red if row_focus else ink, _title)
		var opener_hint := "%s/Y 起手" % SettingsManager.get_action_key_label(&"attack_heavy") if cid == &"ground_heavy" else ("空 %s/X 起手" % SettingsManager.get_action_key_label(&"attack_light") if cid == &"air_light" else "%s/X 起手" % SettingsManager.get_action_key_label(&"attack_light"))
		_text(opener_hint, 144, ry + 42, 12, muted)

		for si in range(chain.size()):
			var step: Dictionary = chain[si]
			var card := Rect2(270.0 + float(si) * 140.0, ry, 128.0, 52.0)
			var is_sel := row_focus and ws_col == si
			var is_heavy: bool = (step["input"] == &"attack_heavy")
			UiAssets.draw_nine_slice(self, &"panel_scroll", card, 5.0, Color(1.0, 0.88, 0.80, 0.98) if is_sel else Color(0.97, 0.93, 0.84, 0.94))
			if is_sel:
				UiAssets.draw_frame_tex(self, &"select_bracket", card.grow(2.0), red)
			else:
				UiAssets.draw_frame_tex(self, &"select_round", card, Color("a2402c99") if is_heavy else Color("2a687c99"))
			UiAssets.draw_icon(self, &"heavy" if is_heavy else &"light", Vector2(card.end.x - 16.0, card.position.y + 15.0), 17.0, Color.WHITE)
			var key_txt := ("Y 重" if pad else "%s 重" % SettingsManager.get_action_key_label(&"attack_heavy")) if is_heavy else ("X 轻" if pad else "%s 轻" % SettingsManager.get_action_key_label(&"attack_light"))
			_text("%d · %s" % [si + 1, key_txt], card.position.x + 8, card.position.y + 18, 12, red if is_heavy else cyan_ink)
			var mv: MoveData = moves_ref.get(step["move_id"], null)
			var mname := mv.display_name.split("·")[-1] if mv != null else String(step["move_id"])
			var step_locked := not ProgressionManager.is_move_unlocked(step["move_id"])
			var step_problem := _custom_step_problem(cid, step, moves_ref)
			var step_col := red if not step_problem.is_empty() else (muted if step_locked else ink)
			_text(mname, card.position.x + 8, card.position.y + 40, 14, step_col, _body)
			if si < chain.size() - 1:
				UiAssets.draw_frame_tex(self, &"ui_arrow", Rect2(card.end.x + 1.0, ry + 20.0, 12.0, 12.0), muted)
		if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
			var add_r := Rect2(270.0 + float(chain.size()) * 140.0, ry, 54.0, 52.0)
			var add_sel := row_focus and ws_col >= chain.size()
			UiAssets.draw_nine_slice(self, &"panel_scroll", add_r, 5.0, Color(0.84, 0.96, 1.0, 0.95) if add_sel else Color(0.92, 0.88, 0.78, 0.86))
			if add_sel:
				UiAssets.draw_frame_tex(self, &"select_bracket", add_r.grow(1.5), cyan_ink)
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
	var problems := _custom_chain_problems(active_chain_id, active_stats_chain, moves_ref)
	if problems.is_empty():
		_text("校验通过 · 每步符合本链空地状态且已学习", 640, 575, 13, Color("156b4d"), _body, true)
	else:
		var shown: Array[String] = []
		for pi in range(mini(problems.size(), 2)):
			shown.append(problems[pi])
		var problem_line := "；".join(shown)
		if problems.size() > 2:
			problem_line += " …共%d处" % problems.size()
		_text(_fit_text(problem_line, 12, 1016.0), 640, 575, 12, red, _body, true)
	var ws_hint := "↑↓ 选行   ←→ 选槽   A 换招   X 切轻重   Start/B 返回" if pad else "↑↓ 选行   ←→ 选槽   J/Enter 换招   K 切轻重   +/- 增删   R 复位   Tab 切武学树/行囊   Esc/C 返回"
	_text(ws_hint, 640, 600, 14, muted, _body, true)


func settings_row_count(tab: int = -1) -> int:
	var t := settings_tab if tab < 0 else tab
	match t:
		0:
			return 5
		1:
			return 10
		_:
			return 3 + SettingsManager.KEYBIND_ORDER.size()


func _settings_tab_rect(ti: int) -> Rect2:
	return Rect2(124.0 + float(ti) * 196.0, 92.0, 184.0, 38.0)


func _settings_reset_rect() -> Rect2:
	return Rect2(894.0, 92.0, 138.0, 38.0)


func _settings_back_rect() -> Rect2:
	return Rect2(1042.0, 92.0, 114.0, 38.0)


func _settings_audio_row_rect(row: int) -> Rect2:
	return Rect2(132.0, 168.0 + float(row) * 70.0, 1016.0, 62.0)


func _settings_bgm_prev_rect() -> Rect2:
	return Rect2(928.0, 534.0, 96.0, 36.0)


func _settings_bgm_next_rect() -> Rect2:
	return Rect2(1034.0, 534.0, 96.0, 36.0)


func _settings_slider_rects(row: int) -> Dictionary:
	var rr := _settings_audio_row_rect(row)
	var ry := rr.position.y
	return {
		"minus": Rect2(604.0, ry + 15.0, 34.0, 32.0),
		"bar": Rect2(648.0, ry + 19.0, 336.0, 24.0),
		"plus": Rect2(994.0, ry + 15.0, 34.0, 32.0),
	}


func _settings_display_row_rect(row: int) -> Rect2:
	return Rect2(132.0, 156.0 + float(row) * 43.0, 1016.0, 40.0)


func _settings_feel_row_rect(row: int) -> Rect2:
	return Rect2(132.0, 158.0 + float(row) * 48.0, 1016.0, 42.0)


func _settings_keybind_rect(idx: int) -> Rect2:
	var col := idx % 2
	var gr := idx >> 1
	return Rect2(132.0 + float(col) * 516.0, 336.0 + float(gr) * 49.0, 500.0, 43.0)


func _settings_segment_rect(base_x: float, y: float, total_w: float, h: float, index: int, count: int) -> Rect2:
	var gap := 8.0
	var seg_w := (total_w - float(count - 1) * gap) / float(maxi(1, count))
	return Rect2(base_x + float(index) * (seg_w + gap), y, seg_w, h)


func _hover_settings(local: Vector2) -> bool:
	if settings_capturing_action != &"":
		return false
	if _settings_back_rect().has_point(local) or _settings_reset_rect().has_point(local):
		return true
	for ti in range(3):
		if _settings_tab_rect(ti).has_point(local):
			return true
	if settings_tab == 0:
		for r in range(5):
			if _settings_audio_row_rect(r).has_point(local):
				settings_row = r
				return true
		if _settings_bgm_prev_rect().has_point(local) or _settings_bgm_next_rect().has_point(local):
			return true
		return false
	if settings_tab == 1:
		for r in range(10):
			if _settings_display_row_rect(r).has_point(local):
				settings_row = r
				return true
		return false
	for r in range(3):
		if _settings_feel_row_rect(r).has_point(local):
			settings_row = r
			return true
	for idx in range(SettingsManager.KEYBIND_ORDER.size()):
		if _settings_keybind_rect(idx).has_point(local):
			settings_row = 3 + idx
			return true
	return false


func toggle_bgm_auto() -> void:
	if bgm_ref == null:
		return
	if bgm_ref.manual_override:
		var tid := bgm_ref.restore_auto_track()
		settings_notice = "已恢复配乐自动编排 · %s" % bgm_ref.get_track_short(tid)
	elif bgm_ref.current_track_id != &"":
		bgm_ref.play_track(bgm_ref.current_track_id, true)
		settings_notice = "已手动锁定当前配乐 · %s" % bgm_ref.get_track_short()
	else:
		settings_notice = "暂无配乐可锁定"
	queue_redraw()


func settings_click(pos: Vector2, arena: CombatArena) -> StringName:
	SettingsManager.ensure_loaded()
	var local := pos - _origin()
	if _settings_back_rect().has_point(local):
		settings_capturing_action = &""
		settings_notice = ""
		queue_redraw()
		return &"close"
	if _settings_reset_rect().has_point(local):
		settings_capturing_action = &""
		SettingsManager.reset_defaults(arena)
		settings_notice = "已恢复全部默认设置"
		queue_redraw()
		return &"reset"
	for ti in range(3):
		if _settings_tab_rect(ti).has_point(local):
			settings_tab = ti
			settings_row = 0
			settings_capturing_action = &""
			settings_notice = ""
			queue_redraw()
			return &"tab"
	settings_capturing_action = &""
	settings_notice = ""

	if settings_tab == 0:
		for r in range(3):
			var rr := _settings_audio_row_rect(r)
			if not rr.has_point(local):
				continue
			settings_row = r
			var sr := _settings_slider_rects(r)
			var cur_val := SettingsManager.master_volume if r == 0 else (SettingsManager.bgm_volume if r == 1 else SettingsManager.sfx_volume)
			var next_val := cur_val
			var minus_r: Rect2 = sr["minus"]
			var bar_r: Rect2 = sr["bar"]
			var plus_r: Rect2 = sr["plus"]
			if minus_r.has_point(local):
				next_val = cur_val - 0.1
			elif plus_r.has_point(local):
				next_val = cur_val + 0.1
			elif bar_r.grow(4.0).has_point(local):
				next_val = snappedf(clampf((local.x - bar_r.position.x) / bar_r.size.x, 0.0, 1.0), 0.1)
			else:
				return &"focus"
			if r == 0:
				SettingsManager.set_master_volume(next_val, bgm_ref)
			elif r == 1:
				SettingsManager.set_bgm_volume(next_val, bgm_ref)
			else:
				SettingsManager.set_sfx_volume(next_val, bgm_ref)
			queue_redraw()
			return &"audio"
		if _settings_audio_row_rect(3).has_point(local):
			settings_row = 3
			SettingsManager.set_bgm_muted(not SettingsManager.bgm_muted, bgm_ref)
			queue_redraw()
			return &"audio"
		if _settings_audio_row_rect(4).has_point(local):
			settings_row = 4
			toggle_bgm_auto()
			queue_redraw()
			return &"bgm_auto"
		if bgm_ref != null:
			if _settings_bgm_prev_rect().has_point(local):
				bgm_ref.cycle_track(-1)
				queue_redraw()
				return &"bgm_track"
			if _settings_bgm_next_rect().has_point(local):
				bgm_ref.cycle_track(1)
				queue_redraw()
				return &"bgm_track"
		return &""

	if settings_tab == 1:
		for r in range(10):
			var rr := _settings_display_row_rect(r)
			if not rr.has_point(local):
				continue
			settings_row = r
			var cy := rr.position.y + 7.0
			match r:
				0:
					var picked := -1
					for oi in range(SettingsManager.DISPLAY_MODE_LABELS.size()):
						if _settings_segment_rect(692.0, cy, 440.0, 34.0, oi, 3).has_point(local):
							picked = oi
							break
					if picked >= 0:
						SettingsManager.set_display_mode(picked)
					else:
						SettingsManager.step_display_mode(1)
				1:
					SettingsManager.set_vsync_enabled(not SettingsManager.vsync_enabled)
				2:
					var picked := -1
					for oi in range(SettingsManager.SHAKE_PRESETS.size()):
						if _settings_segment_rect(692.0, cy, 440.0, 34.0, oi, 4).has_point(local):
							picked = oi
							break
					if picked >= 0:
						SettingsManager.set_shake_scale(SettingsManager.SHAKE_PRESETS[picked])
					else:
						SettingsManager.step_shake_scale(1)
				3:
					var picked := -1
					for oi in range(SettingsManager.FLASH_PRESETS.size()):
						if _settings_segment_rect(692.0, cy, 440.0, 34.0, oi, 4).has_point(local):
							picked = oi
							break
					if picked >= 0:
						SettingsManager.set_flash_scale(SettingsManager.FLASH_PRESETS[picked])
					else:
						SettingsManager.step_flash_scale(1)
				4:
					SettingsManager.set_show_fps(not SettingsManager.show_fps)
				5:
					SettingsManager.set_show_combo_guide_default(not SettingsManager.show_combo_guide_default)
				6:
					SettingsManager.set_show_hitboxes_default(not SettingsManager.show_hitboxes_default)
				7:
					var picked := -1
					for oi in range(SettingsManager.JOY_DEADZONE_PRESETS.size()):
						if _settings_segment_rect(692.0, cy, 440.0, 34.0, oi, 3).has_point(local):
							picked = oi
							break
					if picked >= 0:
						SettingsManager.set_joy_deadzone(SettingsManager.JOY_DEADZONE_PRESETS[picked])
					else:
						SettingsManager.step_joy_deadzone(1)
				8:
					SettingsManager.set_reduce_motion(not SettingsManager.reduce_motion)
				9:
					SettingsManager.set_show_alignment_band_default(not SettingsManager.show_alignment_band_default)
			queue_redraw()
			return &"display"
		return &""

	for r in range(3):
		var rr := _settings_feel_row_rect(r)
		if not rr.has_point(local):
			continue
		settings_row = r
		var cy := rr.position.y + 5.0
		match r:
			0:
				var picked := -1
				for oi in range(SettingsManager.INPUT_BUFFER_PRESETS.size()):
					if _settings_segment_rect(692.0, cy, 440.0, 32.0, oi, 3).has_point(local):
						picked = oi
						break
				if picked >= 0:
					SettingsManager.set_input_buffer_frames(SettingsManager.INPUT_BUFFER_PRESETS[picked], arena)
				else:
					SettingsManager.step_input_buffer_frames(1, arena)
			1:
				var picked := -1
				for oi in range(SettingsManager.HITSTOP_PRESETS.size()):
					if _settings_segment_rect(692.0, cy, 440.0, 32.0, oi, 3).has_point(local):
						picked = oi
						break
				if picked >= 0:
					SettingsManager.set_hitstop_scale(SettingsManager.HITSTOP_PRESETS[picked])
				else:
					SettingsManager.step_hitstop_scale(1)
			2:
				SettingsManager.set_rumble_enabled(not SettingsManager.rumble_enabled)
		queue_redraw()
		return &"feel"

	for idx in range(SettingsManager.KEYBIND_ORDER.size()):
		if _settings_keybind_rect(idx).has_point(local):
			settings_row = 3 + idx
			settings_capturing_action = SettingsManager.KEYBIND_ORDER[idx]
			queue_redraw()
			return &"capture"
	return &""


func _draw_settings(pad: bool) -> void:
	SettingsManager.ensure_loaded()
	var panel := Rect2(96.0, 68.0, 1088.0, 594.0)
	UiAssets.draw_nine_slice(self, &"panel_dark", panel, 8.0, Color(0.95, 0.94, 1.0, 0.97))
	UiAssets.draw_nine_slice(self, &"select_bracket", panel.grow(2.0), 6.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.78))

	var cyan := Color("88eefb")
	var jade := Color("54f0a8")
	var coral := Color("ff8d77")
	var muted := Color("9bb0c8")

	# Top Pixel Tabs
	var tab_defs := [
		["音频与声道", &"music", GOLD],
		["画面与反馈", &"star", cyan],
		["手感与键位", &"light", coral],
	]
	for ti in range(3):
		var tr := _settings_tab_rect(ti)
		var active := settings_tab == ti
		var tcol: Color = tab_defs[ti][2]
		UiAssets.draw_nine_slice(self, &"slot_dark", tr, 5.0, tcol.lerp(Color(0.24, 0.28, 0.42, 0.98), 0.55) if active else Color(0.76, 0.80, 0.90, 0.78))
		if active:
			UiAssets.draw_nine_slice(self, &"select_bracket", tr.grow(1.5), 5.0, tcol)
		UiAssets.draw_icon(self, tab_defs[ti][1], Vector2(tr.position.x + 24.0, tr.get_center().y), 20.0, tcol if active else muted)
		_text(String(tab_defs[ti][0]), tr.get_center().x + 12.0, tr.position.y + 25.0, 16, IVORY if active else muted, _title, true)

	# Top-right Pixel Action Buttons: [恢复默认 R] and [返回 Esc]
	var reset_r := _settings_reset_rect()
	UiAssets.draw_nine_slice(self, &"button_key", reset_r, 5.0, Color(0.36, 0.30, 0.28, 0.96))
	UiAssets.draw_icon(self, &"reset", Vector2(reset_r.position.x + 20.0, reset_r.get_center().y), 18.0, GOLD)
	_text("恢复默认 R", reset_r.position.x + 36.0, reset_r.position.y + 25.0, 14, GOLD, _title)

	var back_r := _settings_back_rect()
	UiAssets.draw_nine_slice(self, &"button_key", back_r, 5.0, Color(0.42, 0.22, 0.24, 0.96))
	UiAssets.draw_frame_tex(self, &"ui_cross", Rect2(back_r.position.x + 12.0, back_r.position.y + 12.0, 14.0, 14.0), coral)
	_text("返回 Esc", back_r.position.x + 34.0, back_r.position.y + 25.0, 14, IVORY, _title)

	draw_line(Vector2(124.0, 144.0), Vector2(1156.0, 144.0), Color("e6ba7766"))

	if settings_tab == 0:
		_draw_settings_audio_tab(cyan, jade, coral, muted)
	elif settings_tab == 1:
		_draw_settings_display_tab(cyan, jade, coral, muted)
	else:
		_draw_settings_feel_keybind_tab(cyan, jade, coral, muted)

	# Footer bar
	draw_line(Vector2(124.0, 592.0), Vector2(1156.0, 592.0), Color("e6ba7755"))
	if settings_capturing_action != &"":
		var pulse := 0.72 + 0.28 * sin(_clock * 9.0)
		var prompt := "正在绑定【%s】 — 请按下新按键 (Esc 取消)" % SettingsManager.get_action_label(settings_capturing_action)
		_text(prompt, 640.0, 620.0, 17, Color(cyan.r, cyan.g, cyan.b, pulse), _title, true)
		_text("不可绑定系统保留键 · 主键冲突自动互换 · 次级/纵深键不可占用", 640.0, 644.0, 13, GOLD, _body, true)
	else:
		var notice_text := settings_notice
		var notice_col := jade
		if not SettingsManager.save_error_notice.is_empty():
			notice_text = SettingsManager.save_error_notice
			notice_col = coral
		if not notice_text.is_empty():
			_text(notice_text, 640.0, 616.0, 15, notice_col, _title, true)
		var hint := "LB/RB 切页   方向键 选择/调节   A 确认/改键   B 返回" if pad else "Tab 切页   ↑↓ 选行   ←→ 调节   Enter 确认/改键   R 恢复默认   Esc 返回"
		_text(hint, 640.0, 644.0 if not notice_text.is_empty() else 630.0, 14, Color("c3cfe2"), _body, true)


func _draw_settings_row_frame(rr: Rect2, focused: bool, accent: Color) -> void:
	UiAssets.draw_nine_slice(self, &"slot_dark", rr, 5.0, Color(0.95, 0.92, 1.0, 0.96) if focused else Color(0.76, 0.80, 0.90, 0.74))
	if focused:
		UiAssets.draw_nine_slice(self, &"select_bracket", rr.grow(1.5), 5.0, accent)
		UiAssets.draw_frame_tex(self, &"ui_arrow", Rect2(rr.position.x + 10.0, rr.get_center().y - 7.0, 14.0, 14.0), accent)


func _draw_settings_toggle_pill(rect: Rect2, enabled: bool, on_txt: String, off_txt: String, on_col: Color, off_col: Color) -> void:
	var tint := on_col.lerp(Color(0.18, 0.24, 0.34, 0.98), 0.62) if enabled else off_col.lerp(Color(0.20, 0.22, 0.30, 0.96), 0.68)
	UiAssets.draw_nine_slice(self, &"button_key", rect, 5.0, tint)
	UiAssets.draw_nine_slice(self, &"select_round", rect, 5.0, on_col if enabled else off_col)
	var icon_id: StringName = &"ui_check" if enabled else &"ui_cross"
	UiAssets.draw_frame_tex(self, icon_id, Rect2(rect.position.x + 16.0, rect.get_center().y - 7.0, 14.0, 14.0), on_col if enabled else off_col)
	_text(on_txt if enabled else off_txt, rect.get_center().x + 8.0, rect.get_center().y + 6.0, 14, IVORY if enabled else Color("c8d4e4"), _title, true)


func _draw_settings_segments(base_x: float, y: float, total_w: float, h: float, labels: Array[String], active_idx: int, accent: Color) -> void:
	var n := labels.size()
	for oi in range(n):
		var sr := _settings_segment_rect(base_x, y, total_w, h, oi, n)
		var is_cur := oi == active_idx
		UiAssets.draw_nine_slice(self, &"button_key", sr, 4.0, accent.lerp(Color(0.20, 0.24, 0.36, 0.98), 0.52) if is_cur else Color(0.26, 0.30, 0.42, 0.86))
		if is_cur:
			UiAssets.draw_nine_slice(self, &"select_round", sr, 5.0, accent)
		_text(labels[oi], sr.get_center().x, sr.get_center().y + 5.5, 13, IVORY if is_cur else Color("9bb0c8"), _title if is_cur else _body, true)


func _draw_settings_audio_tab(cyan: Color, jade: Color, coral: Color, muted: Color) -> void:
	var slider_defs := [
		["主音量 · Master", "全局总输出音量（含限幅保护）", SettingsManager.master_volume, &"music", &"hp_bar_fill_gold", GOLD],
		["背景配乐 · BGM", "独立 BGM 声道（暂停自动柔化滤波）", SettingsManager.bgm_volume, &"music", &"hp_bar_fill_cyan", cyan],
		["战斗音效 · SFX", "刀剑斩击、破韧、格挡与环境拟音", SettingsManager.sfx_volume, &"light", &"hp_bar_fill_red", coral],
	]
	for r in range(3):
		var rr := _settings_audio_row_rect(r)
		var focused := settings_row == r
		var col: Color = slider_defs[r][5]
		var val: float = float(slider_defs[r][2])
		_draw_settings_row_frame(rr, focused, col)
		UiAssets.draw_icon(self, slider_defs[r][3], Vector2(rr.position.x + 44.0, rr.get_center().y), 24.0, col if focused else IVORY)
		_text(String(slider_defs[r][0]), rr.position.x + 70.0, rr.position.y + 27.0, 17, IVORY if focused else Color("dce4f0"), _title)
		_text(String(slider_defs[r][1]), rr.position.x + 70.0, rr.position.y + 49.0, 12, muted)

		var sr := _settings_slider_rects(r)
		var minus_r: Rect2 = sr["minus"]
		var bar_r: Rect2 = sr["bar"]
		var plus_r: Rect2 = sr["plus"]
		UiAssets.draw_nine_slice(self, &"button_key", minus_r, 4.0, Color(0.30, 0.34, 0.46, 0.96))
		_text("-", minus_r.get_center().x, minus_r.get_center().y + 6.0, 18, IVORY, _title, true)
		UiAssets.draw_pixel_bar(self, &"hp_bar_frame", slider_defs[r][4], bar_r, val, col.lightened(0.15), Color.WHITE)
		UiAssets.draw_nine_slice(self, &"button_key", plus_r, 4.0, Color(0.30, 0.34, 0.46, 0.96))
		_text("+", plus_r.get_center().x, plus_r.get_center().y + 6.0, 18, IVORY, _title, true)
		var pct := "静音" if val <= 0.001 else ("%d%%" % int(round(val * 100.0)))
		_text(pct, rr.end.x - 44.0, rr.get_center().y + 7.0, 16, col if focused else IVORY, _numbers, true)

	# Row 3: BGM Mute toggle
	var r3 := _settings_audio_row_rect(3)
	var f3 := settings_row == 3
	_draw_settings_row_frame(r3, f3, GOLD)
	UiAssets.draw_icon(self, &"music", Vector2(r3.position.x + 44.0, r3.get_center().y), 24.0, coral if SettingsManager.bgm_muted else jade)
	_text("背景配乐静音 · F7", r3.position.x + 70.0, r3.position.y + 27.0, 17, IVORY if f3 else Color("dce4f0"), _title)
	_text("与战斗中 F7 快捷键实时同步，静音时仍保留战斗拟音", r3.position.x + 70.0, r3.position.y + 49.0, 12, muted)
	_draw_settings_toggle_pill(Rect2(648.0, r3.position.y + 13.0, 200.0, 36.0), not SettingsManager.bgm_muted, "配乐开启", "配乐已静音", jade, coral)

	# Row 4: BGM auto-arrange toggle (manual F6/[ ] choices lock contextual routing)
	var r4 := _settings_audio_row_rect(4)
	var f4 := settings_row == 4
	var bgm_locked := bgm_ref != null and bgm_ref.manual_override
	_draw_settings_row_frame(r4, f4, GOLD)
	UiAssets.draw_icon(self, &"music", Vector2(r4.position.x + 44.0, r4.get_center().y), 24.0, coral if bgm_locked else jade)
	_text("配乐自动编排", r4.position.x + 70.0, r4.position.y + 27.0, 17, IVORY if f4 else Color("dce4f0"), _title)
	_text("手动锁定中 · 情境配乐已停用，点此恢复自动编排" if bgm_locked else "按菜单/战斗/首领场景自动切换 · F6/[ ] 手动切歌会锁定", r4.position.x + 70.0, r4.position.y + 49.0, 12, muted)
	_draw_settings_toggle_pill(Rect2(648.0, r4.position.y + 13.0, 200.0, 36.0), not bgm_locked, "自动编排", "手动锁定", jade, coral)

	# Live Current Track Indicator Card
	var track_card := Rect2(132.0, 518.0, 1016.0, 68.0)
	UiAssets.draw_nine_slice(self, &"panel_dark", track_card, 6.0, Color(0.88, 0.90, 0.98, 0.92))
	UiAssets.draw_nine_slice(self, &"select_round", track_card, 6.0, Color(GOLD.r, GOLD.g, GOLD.b, 0.55))
	var icon_box := Rect2(150.0, 530.0, 44.0, 44.0)
	UiAssets.draw_frame_tex(self, &"slot_dark", icon_box, Color.WHITE)
	UiAssets.draw_icon(self, &"music", icon_box.get_center(), 26.0, muted if SettingsManager.bgm_muted else GOLD)
	var track_title := bgm_ref.get_track_label() if bgm_ref != null else ""
	if track_title.is_empty():
		track_title = "月下竹影 · Moonlit Bamboo Echo"
	var status_tag := " [已静音]" if SettingsManager.bgm_muted else " [播放中]"
	if bgm_locked:
		status_tag += " · 手动锁定"
	_text("当前配乐  ·  " + track_title + status_tag, 210.0, 552.0, 16, muted if SettingsManager.bgm_muted else GOLD, _title)
	_text("按 F6 / [ ] 随时切换 7 首精选古风战曲  ·  或点击右侧按钮试听", 210.0, 576.0, 13, muted)
	var prev_btn := _settings_bgm_prev_rect()
	var next_btn := _settings_bgm_next_rect()
	UiAssets.draw_nine_slice(self, &"button_key", prev_btn, 4.0, Color(0.28, 0.34, 0.48, 0.95))
	_text("◀ 上一首", prev_btn.get_center().x, prev_btn.get_center().y + 5.5, 13, IVORY, _title, true)
	UiAssets.draw_nine_slice(self, &"button_key", next_btn, 4.0, Color(0.28, 0.34, 0.48, 0.95))
	_text("下一首 ▶", next_btn.get_center().x, next_btn.get_center().y + 5.5, 13, IVORY, _title, true)


func _draw_settings_display_tab(cyan: Color, jade: Color, coral: Color, muted: Color) -> void:
	var shake_labels: Array[String] = ["0%", "50%", "100%", "130%"]
	var flash_labels: Array[String] = ["0%", "35%", "70%", "100%"]
	var deadzone_labels: Array[String] = ["灵敏 0.10", "标准 0.20", "迟钝 0.35"]
	var row_meta := [
		["显示模式", "切换窗口化、无边框全屏或独占全屏", &"star"],
		["垂直同步 (VSync)", "开启以消除画面撕裂，关闭以降低极限延迟", &"advance"],
		["镜头震动强度", "控制斩击、破韧与首领重锤的镜头震动幅度", &"flame"],
		["受击闪屏强度", "调整极限一闪、拼刀与必杀释放时的屏幕闪烁", &"bolt"],
		["显示实时帧率 (FPS)", "在战斗右上角显示紧凑的像素 FPS 指示牌", &"hourglass"],
		["开战默认显示连段提示", "进入战斗时默认展开左侧招式连段表 (H 键可随时开关)", &"scroll"],
		["开战默认显示判定框", "进入战斗时默认开启攻防判定框调试视图", &"shield"],
		["手柄摇杆死区", "摇杆漂移过滤阈值，立即同步至全部手柄动作", &"advance"],
		["减弱动态效果", "降低天候摇曳与脉冲幅度，闪电全屏白闪另由闪屏档位门控", &"hourglass"],
		["对齐带显示", "敌脚下亮带提示同线可击（关闭则隐藏）", &"dash"],
	]
	for r in range(10):
		var rr := _settings_display_row_rect(r)
		var focused := settings_row == r
		_draw_settings_row_frame(rr, focused, cyan)
		UiAssets.draw_icon(self, row_meta[r][2], Vector2(rr.position.x + 42.0, rr.get_center().y), 20.0, cyan if focused else GOLD)
		_text(String(row_meta[r][0]), rr.position.x + 66.0, rr.position.y + 20.0, 15, IVORY if focused else Color("dce4f0"), _title)
		_text(String(row_meta[r][1]), rr.position.x + 66.0, rr.position.y + 36.0, 11, muted)
		var cy := rr.position.y + 7.0
		match r:
			0:
				_draw_settings_segments(692.0, cy, 440.0, 34.0, SettingsManager.DISPLAY_MODE_LABELS, SettingsManager.display_mode, cyan)
			1:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 34.0), SettingsManager.vsync_enabled, "已开启", "已关闭", jade, coral)
			2:
				_draw_settings_segments(692.0, cy, 440.0, 34.0, shake_labels, SettingsManager.get_shake_preset_index(), GOLD)
			3:
				_draw_settings_segments(692.0, cy, 440.0, 34.0, flash_labels, SettingsManager.get_flash_preset_index(), GOLD)
			4:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 34.0), SettingsManager.show_fps, "显示中", "隐藏", jade, muted)
			5:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 34.0), SettingsManager.show_combo_guide_default, "默认展开", "默认收起", jade, muted)
			6:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 34.0), SettingsManager.show_hitboxes_default, "默认开启", "默认关闭", coral, muted)
			7:
				_draw_settings_segments(692.0, cy, 440.0, 34.0, deadzone_labels, SettingsManager.get_joy_deadzone_preset_index(), GOLD)
			8:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 34.0), SettingsManager.reduce_motion, "减弱动态", "标准动态", jade, muted)
			9:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 34.0), SettingsManager.show_alignment_band_default, "默认开启", "默认关闭", jade, muted)


func _draw_settings_feel_keybind_tab(cyan: Color, jade: Color, coral: Color, muted: Color) -> void:
	var buffer_labels: Array[String] = ["紧凑 6f", "标准 10f", "宽松 14f"]
	var hitstop_labels: Array[String] = ["关闭 0%", "轻快 60%", "标准 100%"]
	var feel_meta := [
		["输入缓冲窗口", "预输入有效帧数，立即同步至角色指令缓冲", &"advance"],
		["命中顿帧强度", "调节斩击与重击命中时的卡肉顿帧时长", &"clash"],
		["手柄震动反馈", "斩击、受击与破韧时的手柄马达震动开关", &"poise_break"],
	]
	for r in range(3):
		var rr := _settings_feel_row_rect(r)
		var focused := settings_row == r
		_draw_settings_row_frame(rr, focused, coral)
		UiAssets.draw_icon(self, feel_meta[r][2], Vector2(rr.position.x + 42.0, rr.get_center().y), 19.0, coral if focused else GOLD)
		_text(String(feel_meta[r][0]), rr.position.x + 66.0, rr.position.y + 19.0, 15, IVORY if focused else Color("dce4f0"), _title)
		_text(String(feel_meta[r][1]), rr.position.x + 66.0, rr.position.y + 35.0, 11, muted)
		var cy := rr.position.y + 5.0
		match r:
			0:
				_draw_settings_segments(692.0, cy, 440.0, 32.0, buffer_labels, SettingsManager.get_input_buffer_preset_index(), cyan)
			1:
				_draw_settings_segments(692.0, cy, 440.0, 32.0, hitstop_labels, SettingsManager.get_hitstop_preset_index(), GOLD)
			2:
				_draw_settings_toggle_pill(Rect2(952.0, cy, 180.0, 32.0), SettingsManager.rumble_enabled, "已开启", "已关闭", jade, coral)

	draw_line(Vector2(132.0, 308.0), Vector2(1148.0, 308.0), Color("e6ba7755"))
	_text("键盘键位自定义  ·  点击或按 Enter 后输入新按键（冲突自动互换，HUD 键帽实时更新）", 136.0, 327.0, 13, GOLD, _title)

	for idx in range(SettingsManager.KEYBIND_ORDER.size()):
		var action: StringName = SettingsManager.KEYBIND_ORDER[idx]
		var card := _settings_keybind_rect(idx)
		var focused := settings_row == 3 + idx
		var capturing := settings_capturing_action == action
		var border_col := cyan if capturing else (GOLD if focused else Color(0.55, 0.62, 0.78, 0.45))
		UiAssets.draw_nine_slice(self, &"slot_dark", card, 5.0, Color(0.24, 0.42, 0.56, 0.98) if capturing else (Color(0.95, 0.92, 1.0, 0.96) if focused else Color(0.76, 0.80, 0.90, 0.78)))
		if capturing or focused:
			var pulse := 0.75 + 0.25 * sin(_clock * 9.0) if capturing else 1.0
			UiAssets.draw_nine_slice(self, &"select_bracket", card.grow(1.5), 5.0, Color(border_col.r, border_col.g, border_col.b, pulse))
		var icon_slot := Rect2(card.position.x + 10.0, card.position.y + 6.0, 31.0, 31.0)
		UiAssets.draw_frame_tex(self, &"slot_dark", icon_slot, Color.WHITE)
		UiAssets.draw_icon(self, SettingsManager.get_action_icon(action), icon_slot.get_center(), 20.0, cyan if capturing else Color.WHITE)
		_text(SettingsManager.get_action_label(action), card.position.x + 50.0, card.get_center().y + 6.0, 15, IVORY if (focused or capturing) else Color("dce4f0"), _title)

		var cap_w := 178.0 if capturing else 88.0
		var cap_r := Rect2(card.end.x - cap_w - 10.0, card.position.y + 6.0, cap_w, 31.0)
		UiAssets.draw_nine_slice(self, &"button_key", cap_r, 5.0, Color(0.18, 0.46, 0.58, 0.98) if capturing else (Color(0.42, 0.34, 0.24, 0.96) if focused else Color(0.24, 0.30, 0.44, 0.95)))
		var cap_txt := "请按下新按键…" if capturing else SettingsManager.get_action_key_label(action)
		_text(cap_txt, cap_r.get_center().x, cap_r.get_center().y + 5.5, 13 if capturing else 14, cyan if capturing else (GOLD if focused else IVORY), _title, true)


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
