class_name CombatHUD
extends Control

var player: PlayerController = null

var _hp_bar: ProgressBar
var _hp_label: Label
var _combo_box: VBoxContainer
var _rank_label: Label
var _combo_label: Label
var _combo_decay_bar: ProgressBar
var _chain_label: Label
var _move_label: Label
var _banner_panel: PanelContainer
var _banner_title: Label
var _banner_sub: Label
var _ko_label: Label
var _guide_panel: PanelContainer
var _guide_device_label: Label
var _guide_rows: Array[Dictionary] = []

var _combo_punch_scale: float = 1.0
var _banner_timer: float = 0.0
var _banner_duration: float = 2.4


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "PingFang SC"])
	var hud_theme := Theme.new()
	hud_theme.default_font = cjk_font
	theme = hud_theme

	# Top-left status & combat panel
	var panel := PanelContainer.new()
	panel.position = Vector2(18.0, 14.0)
	panel.custom_minimum_size = Vector2(360.0, 0.0)
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.05, 0.07, 0.11, 0.92)
	style.border_color = Color(0.32, 0.44, 0.58, 0.65)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	panel.add_theme_stylebox_override("panel", style)
	add_child(panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	panel.add_child(vbox)

	var title := Label.new()
	title.text = "PROJECT-01 · 月夜演武场"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", Color(0.90, 0.95, 1.0))
	vbox.add_child(title)

	var hp_row := HBoxContainer.new()
	vbox.add_child(hp_row)
	_hp_label = Label.new()
	_hp_label.text = "HP 100/100"
	_hp_label.custom_minimum_size = Vector2(92.0, 0.0)
	_hp_label.add_theme_font_size_override("font_size", 12)
	hp_row.add_child(_hp_label)

	_hp_bar = ProgressBar.new()
	_hp_bar.min_value = 0.0
	_hp_bar.max_value = 100.0
	_hp_bar.value = 100.0
	_hp_bar.show_percentage = false
	_hp_bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hp_bar.custom_minimum_size = Vector2(180.0, 14.0)
	var hp_bg := StyleBoxFlat.new()
	hp_bg.bg_color = Color(0.15, 0.19, 0.25, 0.95)
	hp_bg.set_corner_radius_all(3)
	var hp_fill := StyleBoxFlat.new()
	hp_fill.bg_color = Color(0.24, 0.84, 0.58, 0.98)
	hp_fill.set_corner_radius_all(3)
	_hp_bar.add_theme_stylebox_override("background", hp_bg)
	_hp_bar.add_theme_stylebox_override("fill", hp_fill)
	hp_row.add_child(_hp_bar)

	_move_label = Label.new()
	_move_label.text = "J/X 轻击 · K/Y 重击 · J->K 挑空 -> Space 追击 -> 空 J-J-K 坠地斩"
	_move_label.add_theme_font_size_override("font_size", 11)
	_move_label.add_theme_color_override("font_color", Color(0.70, 0.80, 0.90))
	vbox.add_child(_move_label)

	_build_combo_guide_panel()

	# Stylized right-mid Combo Rank & Chain display (auto-hides at 0 combo; hard-pinned inside x <= 1256)
	_combo_box = VBoxContainer.new()
	_combo_box.anchor_left = 1.0
	_combo_box.anchor_right = 1.0
	_combo_box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_combo_box.offset_left = -310.0
	_combo_box.offset_right = -24.0
	_combo_box.offset_top = 240.0
	_combo_box.offset_bottom = 370.0
	_combo_box.custom_minimum_size = Vector2(286.0, 0.0)
	_combo_box.visible = false
	_combo_box.add_theme_constant_override("separation", 3)
	add_child(_combo_box)

	var top_combo_row := HBoxContainer.new()
	top_combo_row.alignment = BoxContainer.ALIGNMENT_END
	top_combo_row.add_theme_constant_override("separation", 10)
	_combo_box.add_child(top_combo_row)

	_rank_label = Label.new()
	_rank_label.text = "S"
	_rank_label.add_theme_font_size_override("font_size", 42)
	_rank_label.add_theme_color_override("font_color", Color(1.0, 0.82, 0.28))
	_rank_label.add_theme_constant_override("outline_size", 5)
	_rank_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.96))
	top_combo_row.add_child(_rank_label)

	_combo_label = Label.new()
	_combo_label.text = "0 HITS"
	_combo_label.add_theme_font_size_override("font_size", 22)
	_combo_label.add_theme_color_override("font_color", Color(0.96, 0.98, 1.0))
	_combo_label.add_theme_constant_override("outline_size", 4)
	_combo_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.96))
	_combo_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	top_combo_row.add_child(_combo_label)

	_combo_decay_bar = ProgressBar.new()
	_combo_decay_bar.min_value = 0.0
	_combo_decay_bar.max_value = 150.0
	_combo_decay_bar.value = 0.0
	_combo_decay_bar.show_percentage = false
	_combo_decay_bar.custom_minimum_size = Vector2(220.0, 5.0)
	var d_bg := StyleBoxFlat.new()
	d_bg.bg_color = Color(0.12, 0.14, 0.18, 0.75)
	var d_fill := StyleBoxFlat.new()
	d_fill.bg_color = Color(1.0, 0.72, 0.26, 0.95)
	_combo_decay_bar.add_theme_stylebox_override("background", d_bg)
	_combo_decay_bar.add_theme_stylebox_override("fill", d_fill)
	_combo_box.add_child(_combo_decay_bar)

	_chain_label = Label.new()
	_chain_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_chain_label.custom_minimum_size = Vector2(286.0, 0.0)
	_chain_label.clip_text = true
	_chain_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_chain_label.add_theme_font_size_override("font_size", 11)
	_chain_label.add_theme_color_override("font_color", Color(0.88, 0.94, 1.0, 0.96))
	_chain_label.add_theme_constant_override("outline_size", 4)
	_chain_label.add_theme_color_override("font_outline_color", Color(0.02, 0.03, 0.06, 0.96))
	_combo_box.add_child(_chain_label)

	# Centered Wave / Encounter Banner (top-center, clear of left Combo Guide & right DebugHUD)
	_banner_panel = PanelContainer.new()
	_banner_panel.anchor_left = 0.5
	_banner_panel.anchor_right = 0.5
	_banner_panel.offset_left = -220.0
	_banner_panel.offset_right = 220.0
	_banner_panel.offset_top = 14.0
	_banner_panel.offset_bottom = 76.0
	_banner_panel.visible = false
	var b_style := StyleBoxFlat.new()
	b_style.bg_color = Color(0.05, 0.07, 0.11, 0.84)
	b_style.border_color = Color(0.45, 0.88, 1.0, 0.85)
	b_style.border_width_left = 4
	b_style.border_width_right = 4
	b_style.set_corner_radius_all(4)
	b_style.set_content_margin_all(10)
	_banner_panel.add_theme_stylebox_override("panel", b_style)
	add_child(_banner_panel)

	var b_box := VBoxContainer.new()
	b_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_banner_panel.add_child(b_box)
	_banner_title = Label.new()
	_banner_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_title.add_theme_font_size_override("font_size", 18)
	b_box.add_child(_banner_title)
	_banner_sub = Label.new()
	_banner_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_banner_sub.add_theme_font_size_override("font_size", 12)
	_banner_sub.add_theme_color_override("font_color", Color(0.78, 0.86, 0.94))
	b_box.add_child(_banner_sub)

	# Player KO recovery prompt
	_ko_label = Label.new()
	_ko_label.anchor_left = 0.5
	_ko_label.anchor_right = 0.5
	_ko_label.offset_left = -220.0
	_ko_label.offset_right = 220.0
	_ko_label.offset_top = 290.0
	_ko_label.offset_bottom = 350.0
	_ko_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ko_label.text = "已倒下 · 按 R 或 F5 立即重开本波"
	_ko_label.add_theme_font_size_override("font_size", 22)
	_ko_label.add_theme_color_override("font_color", Color(1.0, 0.42, 0.40))
	_ko_label.visible = false
	add_child(_ko_label)

	# Bottom concise keybind strip
	var hint := Label.new()
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = 18.0
	hint.offset_top = -32.0
	hint.offset_right = 1260.0
	hint.offset_bottom = -8.0
	hint.text = "Tab 出招表 | S+Space 下落高台 | 1 木桩 2 轻兵 3 重甲 4 混编 5 三连实战 6 影武精英 | R/F5 重置 | F1-F4 调试"
	hint.add_theme_font_size_override("font_size", 12)
	hint.add_theme_color_override("font_color", Color(0.74, 0.82, 0.90, 0.88))
	add_child(hint)

	CombatDirector.combo_changed.connect(_on_combo_changed)
	CombatDirector.perfect_dodge_triggered.connect(_on_perfect_dodge)
	CombatDirector.wave_status_changed.connect(_on_wave_status_changed)
	CombatDirector.debug_flags_changed.connect(_sync_guide_state)
	_sync_guide_state()


func _build_combo_guide_panel() -> void:
	_guide_panel = PanelContainer.new()
	_guide_panel.position = Vector2(18.0, 106.0)
	_guide_panel.custom_minimum_size = Vector2(360.0, 0.0)
	_guide_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var g_style := StyleBoxFlat.new()
	g_style.bg_color = Color(0.04, 0.06, 0.10, 0.92)
	g_style.border_color = Color(0.28, 0.40, 0.54, 0.58)
	g_style.set_border_width_all(1)
	g_style.set_corner_radius_all(6)
	g_style.set_content_margin_all(9)
	_guide_panel.add_theme_stylebox_override("panel", g_style)
	add_child(_guide_panel)

	var gbox := VBoxContainer.new()
	gbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_theme_constant_override("separation", 3)
	_guide_panel.add_child(gbox)

	var top_row := HBoxContainer.new()
	top_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_child(top_row)

	var gtitle := Label.new()
	gtitle.text = "按键与连段表 [Tab 收起]"
	gtitle.add_theme_font_size_override("font_size", 12)
	gtitle.add_theme_color_override("font_color", Color(0.45, 0.90, 1.0))
	gtitle.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gtitle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(gtitle)

	_guide_device_label = Label.new()
	_guide_device_label.text = "键盘 / 手柄"
	_guide_device_label.add_theme_font_size_override("font_size", 11)
	_guide_device_label.add_theme_color_override("font_color", Color(1.0, 0.80, 0.34))
	_guide_device_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_row.add_child(_guide_device_label)

	var keys_lbl := Label.new()
	keys_lbl.text = "移动 A/D(←/→) · 跳 Space(A) · 闪避 L/Shift(B/RT)\n轻击 J/左键(X) · 重击 K/右键(Y) · 急坠修饰 S(↓)"
	keys_lbl.add_theme_font_size_override("font_size", 10)
	keys_lbl.add_theme_color_override("font_color", Color(0.74, 0.82, 0.90))
	keys_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_child(keys_lbl)

	var sep := ColorRect.new()
	sep.custom_minimum_size = Vector2(0.0, 1.0)
	sep.color = Color(0.30, 0.42, 0.56, 0.45)
	sep.mouse_filter = Control.MOUSE_FILTER_IGNORE
	gbox.add_child(sep)

	var defs: Array[Dictionary] = [
		{"moves": [&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4"], "name": "地面轻四段", "kb": "J·J·J·J", "pad": "X·X·X·X", "note": "含二连刺+弹墙收刀"},
		{"moves": [&"ground_launcher_xy"], "name": "★ 轻重挑空斩", "kb": "J → K", "pad": "X → Y", "note": "挑空起手"},
		{"moves": [&"__jump_chase"], "name": "★ 升空追击", "kb": "Space / 长按 K", "pad": "A / 长按 Y", "note": "挑空命中跳取消"},
		{"moves": [&"ground_upper_up_y"], "name": "★ 直挑升龙", "kb": "W + K", "pad": "↑ + Y", "note": "自带升空直切空战"},
		{"moves": [&"ground_breaker_xxy"], "name": "破韧裂地劈", "kb": "J → J → K", "pad": "X → X → Y", "note": "高削韧破重甲"},
		{"moves": [&"ground_flurry_xxxy"], "name": "★ 三连居合乱舞", "kb": "J·J·J → K", "pad": "X·X·X → Y", "note": "三段连斩+弹墙"},
		{"moves": [&"ground_iaido_hold_y"], "name": "★ 蓄力拔刀斩", "kb": "长按 K → 松开", "pad": "长按 Y → 松开", "note": "340px 贯穿高破韧"},
		{"moves": [&"ground_low_sweep"], "name": "扫地逆浪(OTG)", "kb": "S + K", "pad": "↓ + Y", "note": "倒地追击再挑起"},
		{"moves": [&"dash_pierce_x", &"dash_cyclone_y"], "name": "瞬步刺 / 旋斩", "kb": "L/Shift → J / K", "pad": "B → X / Y", "note": "突进或二连破阵"},
		{"moves": [&"air_x1", &"air_x2", &"air_whirlwind_xy"], "name": "★ 滞空斩 / 风车", "kb": "空 J·J / 空 J→K", "pad": "空 X·X / 空 X→Y", "note": "磁吸悬停+双连旋斩"},
		{"moves": [&"air_slam_y", &"air_helm_y"], "name": "★ 螺旋坠地斩", "kb": "空连→K / 空 K", "pad": "空连→Y / 空 Y", "note": "砸地弹地+震荡波"},
		{"moves": [&"air_x3"], "name": "空三旋踢", "kb": "空 J·J·J", "pad": "空 X·X·X", "note": "横向吹飞撞墙"},
		{"moves": [&"flash_counter"], "name": "★ 极限一闪", "kb": "红闪 L/Shift→J/K", "pad": "红闪 B→X/Y", "note": "慢放瞬碎满韧性"},
		{"moves": [&"__rapid_break"], "name": "★ 破招 / 穿背", "kb": "红闪抢重 / 瞬步穿背", "pad": "红闪抢Y / 瞬步穿背", "note": "破韧 ×2.2 / ×2.0"},
		{"moves": [&"enemy_step_stomp"], "name": "★ 风路踩头 / 瞬闪", "kb": "空贴头Space / 空L追", "pad": "空贴头A / 空B瞬追", "note": "-35韧刷空 / 瞬追浮空"},
	]

	_guide_rows.clear()
	for d: Dictionary in defs:
		var row := HBoxContainer.new()
		row.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 6)
		gbox.add_child(row)

		var name_l := Label.new()
		name_l.text = String(d["name"])
		name_l.custom_minimum_size = Vector2(96.0, 0.0)
		name_l.add_theme_font_size_override("font_size", 11)
		name_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(name_l)

		var input_l := Label.new()
		input_l.custom_minimum_size = Vector2(148.0, 0.0)
		input_l.add_theme_font_size_override("font_size", 11)
		input_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(input_l)

		var note_l := Label.new()
		note_l.text = String(d["note"])
		note_l.add_theme_font_size_override("font_size", 10)
		note_l.add_theme_color_override("font_color", Color(0.62, 0.72, 0.82))
		note_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		row.add_child(note_l)

		_guide_rows.append({
			"moves": d["moves"],
			"kb": d["kb"],
			"pad": d["pad"],
			"is_key": String(d["name"]).begins_with("★"),
			"name_lbl": name_l,
			"input_lbl": input_l,
		})


func _sync_guide_state() -> void:
	if _guide_panel == null:
		return
	_guide_panel.visible = CombatDirector.show_combo_guide
	var is_pad := CombatDirector.last_input_device == &"gamepad"
	_guide_device_label.text = "当前: 手柄 (切键盘自动换)" if is_pad else "当前: 键盘 (切手柄自动换)"
	for r: Dictionary in _guide_rows:
		var inp_lbl := r["input_lbl"] as Label
		if is_pad:
			inp_lbl.text = "%s (%s)" % [String(r["pad"]), String(r["kb"])]
		else:
			inp_lbl.text = "%s (%s)" % [String(r["kb"]), String(r["pad"])]


func _on_combo_changed(count: int, last_move: String) -> void:
	if count <= 0:
		_combo_box.visible = false
		_move_label.text = "X/J 轻击 · Y/K 重击 · X->Y 挑空 -> A 追击 -> Air X-X-Y 坠地斩"
		return

	_combo_box.visible = true
	_combo_punch_scale = 1.32
	var rank := CombatDirector.get_combo_rank()
	_rank_label.text = rank
	_rank_label.add_theme_color_override("font_color", _rank_color(rank))
	_combo_label.text = "%d HITS" % count
	var recent := CombatDirector.move_chain_history.slice(maxi(0, CombatDirector.move_chain_history.size() - 3))
	var compact_parts: Array[String] = []
	for entry: String in recent:
		var segs := entry.split("·")
		compact_parts.append(segs[segs.size() - 1] if segs.size() > 1 else entry)
	_chain_label.text = " -> ".join(compact_parts)
	if last_move != "":
		_move_label.text = "命中: %s" % last_move


func _rank_color(rank: String) -> Color:
	match rank:
		"SS":
			return Color(1.0, 0.34, 0.28)
		"S":
			return Color(1.0, 0.82, 0.26)
		"A":
			return Color(1.0, 0.60, 0.24)
		"B":
			return Color(0.35, 0.92, 1.0)
		"C":
			return Color(0.55, 0.92, 0.72)
		_:
			return Color(0.84, 0.88, 0.94)


func _on_perfect_dodge(_p: Node, _e: Node) -> void:
	_move_label.text = "极限闪避! 12帧内按 X/Y 发动一闪反击!"


func _on_wave_status_changed(title_text: String, sub_text: String, accent: Color) -> void:
	_banner_title.text = title_text
	_banner_title.add_theme_color_override("font_color", accent)
	_banner_sub.text = sub_text
	var sb := _banner_panel.get_theme_stylebox("panel") as StyleBoxFlat
	if sb != null:
		sb.border_color = accent
	_banner_panel.visible = true
	_banner_panel.modulate.a = 1.0
	_banner_timer = _banner_duration


func _process(delta: float) -> void:
	var real_delta := delta / maxf(Engine.time_scale, 0.05)

	if player != null:
		_hp_bar.max_value = float(player.runtime.max_hp)
		_hp_bar.value = float(player.runtime.hp)
		_hp_label.text = "HP %d/%d" % [player.runtime.hp, player.runtime.max_hp]
		_ko_label.visible = player.state == PlayerController.State.DEAD
		_update_guide_highlight()

	if _combo_box.visible:
		_combo_decay_bar.max_value = float(CombatDirector.combo_decay_max_frames)
		_combo_decay_bar.value = float(CombatDirector.combo_decay_frames)
		_combo_punch_scale = lerpf(_combo_punch_scale, 1.0, minf(1.0, real_delta * 14.0))
		_rank_label.pivot_offset = _rank_label.size * 0.5
		_rank_label.scale = Vector2(_combo_punch_scale, _combo_punch_scale)

	if _banner_timer > 0.0:
		_banner_timer = maxf(0.0, _banner_timer - real_delta)
		if _banner_timer < 0.45:
			_banner_panel.modulate.a = _banner_timer / 0.45
		if _banner_timer <= 0.0:
			_banner_panel.visible = false


func _update_guide_highlight() -> void:
	if _guide_panel == null or not _guide_panel.visible or player == null:
		return
	var active_id: StringName = player.current_move.move_id if player.current_move != null else &""
	var is_jump_chase := player.state == PlayerController.State.JUMP_RISE and not player.runtime.is_grounded
	for r: Dictionary in _guide_rows:
		var move_list: Array = r["moves"]
		var matched := (active_id != &"" and move_list.has(active_id)) or (is_jump_chase and move_list.has(&"__jump_chase"))
		var name_l := r["name_lbl"] as Label
		var inp_l := r["input_lbl"] as Label
		if matched:
			name_l.add_theme_color_override("font_color", Color(1.0, 0.88, 0.34))
			inp_l.add_theme_color_override("font_color", Color(0.42, 0.96, 1.0))
		elif bool(r["is_key"]):
			name_l.add_theme_color_override("font_color", Color(0.96, 0.84, 0.56))
			inp_l.add_theme_color_override("font_color", Color(0.86, 0.92, 0.98))
		else:
			name_l.add_theme_color_override("font_color", Color(0.80, 0.86, 0.92))
			inp_l.add_theme_color_override("font_color", Color(0.76, 0.84, 0.92))
