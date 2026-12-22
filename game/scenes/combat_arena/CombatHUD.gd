class_name CombatHUD
extends Control

const PORTRAIT := preload("res://assets/arena/portrait.png")
const INK := Color("080f20")
const PAPER := Color("fff2d7")
const GOLD := Color("edc888")
const MUTED := Color("b3c4d8")
const CYAN := Color("88eefb")
const KEYBOARD := [["A D", "移动"], ["Space", "跳跃"], ["J", "轻击"], ["K", "重击"], ["I O", "双技"], ["L", "瞬步"], ["S+Space", "下落"]]
const GAMEPAD := [["摇杆", "移动"], ["A", "跳跃"], ["X", "轻击"], ["Y", "重击"], ["LB RB", "双技"], ["B", "瞬步"], ["↓+A", "下落"]]
const SHORTCUTS := [["C", "工坊"], ["V", "动作"], ["Tab", "卷轴"], ["H", "简表"], ["R", "重置"], ["Esc", "暂停"]]
const PAD_SHORTCUTS := [["View", "招式卷轴"], ["Start", "暂停"]]

const GUIDE = [
	{"moves": [&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5"], "name": "地面轻五段", "kb": "J·J·J·J·J", "pad": "X·X·X·X·X", "note": "绝影裂空双斩弹墙"},
	{"moves": [&"ground_x4_y"], "name": "断月四连绝闪", "kb": "J·J·J·J → K", "pad": "X·X·X·X → Y", "note": "4段瞬闪挑空起手"},
	{"moves": [&"ground_launcher_xy", &"__jump_chase"], "name": "挑空 / 轻重交织", "kb": "J·K·J·K / J→K+Space", "pad": "X·Y·X·Y / X→Y+A", "note": "挑空直连乱舞或升空"},
	{"moves": [&"ground_upper_up_y"], "name": "直挑升龙", "kb": "W + K", "pad": "↑ + Y", "note": "自带升空直切空战"},
	{"moves": [&"ground_breaker_xxy", &"ground_breaker_y2"], "name": "破甲交织追斩", "kb": "J·J·K·K·J / K·J·K·J", "pad": "X·X·Y·Y·X / Y·X·Y·X", "note": "高削韧升龙直切空连"},
	{"moves": [&"ground_flurry_xxxy", &"ground_flurry_y2"], "name": "乱舞→血月终结", "kb": "J·J·J·K → K", "pad": "X·X·X·Y → Y", "note": "4段连斩爆发处决"},
	{"moves": [&"ground_iaido_hold_y", &"iaido_aftershock"], "name": "连段蓄力拔刀", "kb": "JJ/JJJ+长按K → 短按K", "pad": "XX/XXX+长按Y → 短按Y", "note": "连段蓄力拔刀接残月追闪"},
	{"moves": [&"ground_low_sweep"], "name": "扫地逆浪", "kb": "S + K", "pad": "↓ + Y", "note": "倒地追击再挑起"},
	{"moves": [&"dash_pierce_x", &"dash_pierce_x2", &"dash_cyclone_y"], "name": "瞬步双刺 / 旋斩", "kb": "L → J·J / K", "pad": "B → X·X / Y", "note": "双连穿影直切连段"},
	{"moves": [&"air_x1", &"air_x2", &"air_whirlwind_xy", &"air_cyclone_lift"], "name": "滞空风车→回风", "kb": "空 J→K→J", "pad": "空 X→Y→X", "note": "磁吸双旋接再浮空"},
	{"moves": [&"air_x3", &"air_x4"], "name": "空三旋→绝影十字", "kb": "空 J·J·J·J", "pad": "空 X·X·X·X", "note": "四段滞空暗影连斩"},
	{"moves": [&"air_slam_y", &"air_helm_y"], "name": "螺旋坠地斩", "kb": "空连→K / 空 K", "pad": "空连→Y / 空 Y", "note": "砸地弹地+火焰震波"},
	{"moves": [&"flash_counter"], "name": "一闪 / 拼刀弹矢", "kb": "红闪 L→J / 对刀斩矢", "pad": "红闪 B→X / 对刀斩矢", "note": "反击破韧+减双技CD"},
	{"moves": [&"__rapid_break"], "name": "破招 / 穿背", "kb": "红闪抢重 / 瞬步穿背", "pad": "红闪抢Y / 瞬步穿背", "note": "破韧 ×2.2 / ×2.0"},
	{"moves": [&"enemy_step_stomp"], "name": "踩头 / 二段跳", "kb": "空 Space / 瞬追 L", "pad": "空 A / 瞬追 B", "note": "踩头破韧 / 二段腾空"},
]

var player: PlayerController
var boss: ChapterBoss
var bgm_player: BgmPlayer = null
var _body := SystemFont.new()
var _title := SystemFont.new()
var _numbers := SystemFont.new()
var _portrait_points := PackedVector2Array()
var _portrait_uv := PackedVector2Array()
var _wave := ""
var _tip := ""
var _accent := GOLD
var _tip_time := 0.0
var _punch := 0.0
var _trail := 1.0
var _recent_moves := ""


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_body.font_names = ["Source Han Serif SC", "Noto Serif SC", "Noto Serif CJK SC", "Microsoft YaHei UI", "PingFang SC"]
	_body.font_weight = 550
	_title.font_names = ["LXGW WenKai", "KaiTi", "STKaiti", "Noto Serif CJK SC", "SimSun"]
	_title.font_weight = 700
	_numbers.font_names = ["Source Han Serif SC", "Georgia", "Times New Roman", "DejaVu Serif"]
	_numbers.font_weight = 700
	_numbers.font_italic = true
	for i in range(64):
		var dir := Vector2.from_angle(i * TAU / 64)
		_portrait_points.append(Vector2(66, 62) + dir * 34)
		_portrait_uv.append(Vector2(0.5, 0.5) + dir * 0.5)
	CombatDirector.wave_status_changed.connect(_on_wave_status_changed)
	CombatDirector.combo_changed.connect(_on_combo_changed)
	CombatDirector.debug_flags_changed.connect(queue_redraw)


func _on_wave_status_changed(title_text: String, sub_text: String, accent: Color) -> void:
	_wave = title_text
	_tip = sub_text
	_accent = accent
	_tip_time = 4.0


func _on_combo_changed(count: int, _last_move: String) -> void:
	_punch = 1.0 if count > 0 else 0.0
	var history := CombatDirector.move_chain_history
	var parts := PackedStringArray()
	for entry in history.slice(maxi(0, history.size() - 3)):
		parts.append(entry.split("·")[-1])
	_recent_moves = "  ›  ".join(parts)


func _health() -> float:
	return clampf(float(player.runtime.hp) / maxi(player.runtime.max_hp, 1), 0.0, 1.0)


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.05)
	_tip_time = maxf(0.0, _tip_time - dt)
	_punch = maxf(0.0, _punch - dt * 6.0)
	_trail = maxf(_health(), _trail - dt * 0.31)
	queue_redraw()


func _draw() -> void:
	var pad := CombatDirector.last_input_device == &"gamepad"
	_fade(0.0, 130, Color("040a1bd6"), Color("040a1b00"))
	_draw_status()
	_draw_skill_slots(pad)
	if not CombatDirector.show_debug_hud:
		if is_instance_valid(boss) and boss.state != EnemyController.State.DEAD:
			_draw_duel()
		else:
			_draw_wave()
	if CombatDirector.combo_count > 0:
		_draw_combo()
	_draw_controls(pad)
	if CombatDirector.show_combo_guide:
		_draw_guide(pad)
	if player.state == PlayerController.State.DEAD:
		draw_rect(Rect2(Vector2.ZERO, size), Color("08091891"))
		_text(Vector2(size.x * 0.5, size.y * 0.44), "败  北", 54, Color("ff8975"), HORIZONTAL_ALIGNMENT_CENTER, _title)
		_text(Vector2(size.x * 0.5, size.y * 0.51), "按 R 或 F5 重新挑战本波", 18, PAPER, HORIZONTAL_ALIGNMENT_CENTER)


func _text(pos: Vector2, value: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = _body) -> void:
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		pos.x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	pos = pos.round()
	draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(INK, color.a * 0.8))
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _fade(y: float, height: float, top: Color, bottom: Color) -> void:
	draw_polygon(PackedVector2Array([Vector2(0, y), Vector2(size.x, y), Vector2(size.x, y + height),
		Vector2(0, y + height)]), PackedColorArray([top, top, bottom, bottom]))


func _diamond(pos: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([pos + Vector2.UP * r, pos + Vector2.RIGHT * r,
		pos + Vector2.DOWN * r, pos + Vector2.LEFT * r]), color)


func _draw_status() -> void:
	_text(Vector2(114, 47), "月夜演武场", 25, PAPER, HORIZONTAL_ALIGNMENT_LEFT, _title)
	var health := _health()
	var value := "%d  /  %d" % [player.runtime.hp, player.runtime.max_hp]
	_text(Vector2(354, 46), value, 16, Color("ff9381") if health <= 0.25 else PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	# The gold trailing edge catches up after receiving damage.
	draw_colored_polygon(PackedVector2Array([Vector2(76, 55), Vector2(370, 55), Vector2(352, 75), Vector2(76, 75)]), INK)
	draw_line(Vector2(84, 54), Vector2(375, 54), GOLD)
	draw_line(Vector2(92, 76), Vector2(350, 76), Color("c39152"))
	draw_rect(Rect2(100, 59, 253 * _trail, 12), GOLD)
	draw_rect(Rect2(100, 59, 253 * health, 12), Color("bb2032"))
	draw_rect(Rect2(100, 59, 253 * health, 7), Color("ec4044"))
	draw_rect(Rect2(100, 59, 253 * health, 2), Color("ff9981"))
	if health > 0.0 and health <= 0.25:
		var pulse := 0.35 + 0.25 * sin(Time.get_ticks_msec() * 0.005)
		draw_rect(Rect2(100, 59, 253 * health, 12), Color(0.31, 0.02, 0.08, pulse))
	for i in range(1, 5):
		draw_rect(Rect2(100 + i * 51, 59, 1, 12), Color("3212259c"))
	_diamond(Vector2(370, 64), 5, GOLD)
	var center := Vector2(66, 62)
	draw_circle(center, 40, INK)
	draw_circle(center, 39, GOLD, false, 1.5, true)
	draw_colored_polygon(_portrait_points, Color.WHITE, _portrait_uv, PORTRAIT)
	draw_circle(center, 34, Color("bc905d"), false, 1, true)
	_diamond(center + Vector2(0, 39), 4, GOLD)
	CustomComboManager.ensure_loaded()
	var pack_short := "狂刀浪客" if player.active_hero_pack == &"ronin_mh3" else "鬼面影忍"
	var style_short := String(CustomComboManager.PRESET_LABELS.get(CustomComboManager.preset_id, "官方默认")).split(" · ")[0]
	var badge_col := GOLD if CustomComboManager.preset_id != &"default" else MUTED
	_text(Vector2(114, 96), "%s  ·  %s" % [pack_short, style_short], 13, badge_col)


func _draw_skill_slots(pad: bool) -> void:
	CustomComboManager.ensure_loaded()
	var slots := [
		{"key": "LB" if pad else "I", "id": CustomComboManager.skill_i_id, "cd": player.skill_i_cd, "max_cd": player.skill_i_max_cd},
		{"key": "RB" if pad else "O", "id": CustomComboManager.skill_o_id, "cd": player.skill_o_cd, "max_cd": player.skill_o_max_cd},
	]
	var cur_mid: StringName = player.current_move.move_id if player.current_move != null else &""
	for i in range(2):
		var s: Dictionary = slots[i]
		var sk_id: StringName = s["id"]
		var meta: Dictionary = CustomComboManager.get_skill_meta(sk_id)
		var col: Color = meta.get("color", CYAN)
		var cd_rem: float = float(s["cd"])
		var cd_max: float = maxf(0.1, float(s["max_cd"]))
		var ready: bool = cd_rem <= 0.0
		var active: bool = cur_mid == sk_id
		var x := 398.0 + float(i) * 158.0
		var card := Rect2(x, 30.0, 148.0, 44.0)

		draw_rect(card, Color("091224e6"))
		if not ready:
			var frac := clampf(1.0 - cd_rem / cd_max, 0.0, 1.0)
			draw_rect(Rect2(card.position.x + 1.0, card.position.y + 1.0, (card.size.x - 2.0) * frac, card.size.y - 2.0), Color(col.r, col.g, col.b, 0.16))
		elif active:
			draw_rect(card.grow(2.0), Color(col.r, col.g, col.b, 0.28))
		var border_col := Color(col.r, col.g, col.b, 0.95 if (ready or active) else 0.34)
		draw_rect(card, border_col, false, 2.0 if active else (1.5 if ready else 1.0))

		# Key cap on left
		var cap := Rect2(x + 5.0, 35.0, 32.0, 34.0)
		draw_rect(cap, Color("131f36f2"))
		draw_rect(cap, border_col, false, 1.2)
		_text(Vector2(cap.position.x + 16.0, cap.position.y + 23.0), String(s["key"]), 15, col if ready else MUTED, HORIZONTAL_ALIGNMENT_CENTER, _title)

		# Skill name + status / countdown
		var short_name := String(meta.get("short", String(sk_id)))
		_text(Vector2(x + 44.0, 50.0), short_name, 14, PAPER if ready else MUTED)
		if ready:
			_text(Vector2(x + 44.0, 67.0), "就绪  ·  可取消", 11, col)
		else:
			_text(Vector2(x + 44.0, 67.0), "冷却  %.1fs" % cd_rem, 11, GOLD)

	if bgm_player != null and bgm_player.current_track_id != &"":
		var bgm_txt := "♪ 配乐静音  [F7 恢复]" if bgm_player.is_muted else ("♪ %s  [F6 切歌 · F7 静音]" % bgm_player.get_track_short())
		_text(Vector2(398.0, 93.0), bgm_txt, 12, MUTED if bgm_player.is_muted else GOLD)


func _draw_duel() -> void:
	var right := size.x - 36
	var width := minf(495, size.x - 785)
	var left := right - width
	var tint: Color = ChapterBoss.COLORS[boss.kind]
	var hp := float(boss.runtime.hp) / boss.runtime.max_hp
	var poise := float(boss.runtime.poise) / boss.runtime.max_poise
	var tag := "首 领"
	if boss.kind == ChapterBoss.Kind.SWORDMASTER:
		tag = "壹  ·  居合" if boss.phase == 1 else "贰  ·  血月"
	_text(Vector2(left, 41), tag, 18, tint, HORIZONTAL_ALIGNMENT_LEFT, _title)
	_text(Vector2(right, 43), boss.get_archetype_label(), 27, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, _title)
	draw_rect(Rect2(left - 3, 51, width + 6, 23), Color("080b1def"))
	draw_rect(Rect2(left, 54, width * hp, 10), Color("bc273b"))
	draw_rect(Rect2(left, 54, width * hp, 3), tint)
	draw_rect(Rect2(left, 68, width * poise, 3), GOLD)
	for i in range(1, 4):
		draw_line(Vector2(left + width * i / 4, 54), Vector2(left + width * i / 4, 71), INK, 2)
	for x in [left, right]:
		_diamond(Vector2(x, 59), 5, GOLD)
	var tip: String = ChapterBoss.HINTS[boss.kind]
	if boss.state in [EnemyController.State.ATTACK_TELEGRAPH, EnemyController.State.ATTACK_ACTIVE]:
		tip = ChapterBoss.WARNINGS[boss.move]
		tint = Color("ff8975")
	elif boss.runtime.poise_broken_frames > 0:
		tip = "破韧  ·  趁势追击"
		tint = CYAN
	elif boss.phase == 2:
		tip = "火焰削韧  ·  提防三连坠斩"
	_text(Vector2(right, 96), tip, 16, tint, HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_wave() -> void:
	var right := size.x - 36
	_text(Vector2(right, 48), _wave, 25, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, _title)
	draw_line(Vector2(right - 222, 61), Vector2(right - 10, 61), Color("e5be80b0"))
	_diamond(Vector2(right - 3, 61), 4, GOLD)
	if _tip_time > 0:
		var alpha := minf(1.0, _tip_time * 2.0)
		_text(Vector2(right, 86), _tip, 14, Color(_accent, alpha), HORIZONTAL_ALIGNMENT_RIGHT)


func _draw_combo() -> void:
	var right := size.x - 37
	var y := 310.0 if CombatDirector.show_debug_hud else 205.0
	var rank := CombatDirector.get_combo_rank()
	var accent := _rank_color(rank)
	var stamp := Vector2(right - 149, y - 22)
	draw_circle(stamp, 43, Color("0a1121bb"), true, -1.0, true)
	draw_arc(stamp, 39, 0.2, 5.8, 48, Color(accent, 0.55), 2, true)
	_text(Vector2(right - 50, y), str(CombatDirector.combo_count), 38, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, _numbers)
	_text(Vector2(right, y), "连击", 22, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, _title)
	var rank_size := 45 if rank == "SS" else 57
	_text(Vector2(stamp.x, y - 3), rank, int(rank_size + 9 * _punch), accent, HORIZONTAL_ALIGNMENT_CENTER, _numbers)
	y += 14
	var decay := float(CombatDirector.combo_decay_frames) / maxi(1, CombatDirector.combo_decay_max_frames)
	draw_rect(Rect2(right - 190, y + 11, 190, 4), INK)
	draw_rect(Rect2(right - 190 * decay, y + 11, 190 * decay, 3), accent)
	_text(Vector2(right, y + 37), _recent_moves, 14, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	var flow_scale := CombatDirector.get_flow_cooldown_scale()
	if flow_scale > 1.01:
		var pct := int(round((flow_scale - 1.0) * 100.0))
		_text(Vector2(right, y + 57), "势能激昂  ·  双技冷却加速 +%d%%" % pct, 12, accent, HORIZONTAL_ALIGNMENT_RIGHT)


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


func _draw_controls(pad: bool) -> void:
	_fade(size.y - 112, 112, Color("060c1b00"), Color("060c1bf9"))
	var y := size.y - 37
	var x := 34.0
	for item in (GAMEPAD if pad else KEYBOARD):
		x += _key_hint(x, y, item, false)
	x = size.x - 34
	var shortcuts := PAD_SHORTCUTS if pad else SHORTCUTS
	for i in range(shortcuts.size() - 1, -1, -1):
		x -= _key_hint(x, y, shortcuts[i], true)


func _key_hint(x: float, y: float, item: Array, right: bool) -> float:
	var key_width := maxf(26, _body.get_string_size(item[0], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x + 14)
	var width := key_width + 8 + _body.get_string_size(item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
	if right:
		x -= width
	var rect := Rect2(x, y - 13, key_width, 26)
	draw_rect(rect, Color("10192cf5"))
	draw_rect(rect, Color("c59e6a") if right else Color("78879a"), false, 1)
	_text(Vector2(x + key_width / 2, y + 5), item[0], 13, GOLD if right else PAPER, HORIZONTAL_ALIGNMENT_CENTER)
	_text(Vector2(x + key_width + 8, y + 5), item[1], 14, PAPER)
	return width + 18


func _draw_guide(pad: bool) -> void:
	var panel := Rect2(26, 114, 460, 527)
	draw_rect(panel, Color("071024f5"))
	draw_rect(panel, Color("a4865c"), false, 1)
	_text(Vector2(46, 150), "招 式 谱", 25, GOLD, HORIZONTAL_ALIGNMENT_LEFT, _title)
	_text(Vector2(464, 148), ("手柄" if pad else "键鼠") + "    H 收起", 14, PAPER, HORIZONTAL_ALIGNMENT_RIGHT)
	var help := "左摇杆移动    A 跳跃    B / RT 瞬步    X 轻击    Y 重击" if pad else "方向键移动    L / Shift 瞬步    J / 左键轻击    K / 右键重击"
	_text(Vector2(46, 177), help, 13, MUTED)
	draw_line(Vector2(46, 191), Vector2(464, 191), Color("977e57"))
	var move_id: StringName = player.current_move.move_id if player.current_move != null else &""
	var chasing := player.state == PlayerController.State.JUMP_RISE and not player.runtime.is_grounded
	for i in range(GUIDE.size()):
		var row: Dictionary = GUIDE[i]
		var active: bool = move_id in row.moves or (chasing and &"__jump_chase" in row.moves)
		var y := 214 + 24 * i
		if active:
			draw_rect(Rect2(32, y - 17, 448, 24), Color("205063"))
			_diamond(Vector2(39, y - 5), 4, GOLD)
		_text(Vector2(49, y), row.name, 14, CYAN if active else PAPER)
		_text(Vector2(161, y), row.pad if pad else row.kb, 13, CYAN if active else GOLD)
		_text(Vector2(330, y), row.note, 13, MUTED)
	draw_line(Vector2(46, 567), Vector2(464, 567), Color("977e57"))
	_text(Vector2(46, 594), "1 木桩    2 轻兵    3 重甲    4 混编    5 三连实战    6 影武精英", 14, GOLD)
	_text(Vector2(46, 619), "F1 标尺与判定框    F2 调试    F3 变速    F4 逐帧    F5 重置", 13, MUTED)
