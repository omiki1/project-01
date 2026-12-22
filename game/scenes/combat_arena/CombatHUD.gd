class_name CombatHUD
extends Control

const PORTRAIT := preload("res://assets/arena/portrait.png")
const INK := Color("080f20")
const PAPER := Color("fff2d7")
const GOLD := Color("edc888")
const MUTED := Color("9bb0c8")
const CYAN := Color("88eefb")
const JADE := Color("54f0a8")
const CRIMSON := Color("ff5666")
const AMBER := Color("ffbd4a")

const KEYBOARD_ICONS := [
	["AD", &"move"], ["Spc", &"jump"], ["J", &"light"], ["K", &"heavy"],
	["L", &"dash"], ["I", &"item"], ["Q", &"cycle"], ["O", &"ult"],
]
const GAMEPAD_ICONS := [
	["LS", &"move"], ["A", &"jump"], ["X", &"light"], ["Y", &"heavy"],
	["B", &"dash"], ["LB", &"item"], ["LT", &"cycle"], ["RB", &"ult"],
]
const SHORTCUT_ICONS := [
	["C", &"tree"], ["Tab", &"scroll"], ["H", &"guide"], ["R", &"reset"], ["Esc", &"pause"],
]
const PAD_SHORTCUT_ICONS := [
	["View", &"scroll"], ["Start", &"pause"],
]

const GUIDE = [
	{"moves": [&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5"], "icon": &"light", "kb": "J · J · J · J · J", "pad": "X · X · X · X · X"},
	{"moves": [&"ground_x4_y"], "icon": &"ult", "kb": "J · J · J · J → K", "pad": "X · X · X · X → Y"},
	{"moves": [&"ground_launcher_xy", &"__jump_chase"], "icon": &"jump", "kb": "J · K · Spc", "pad": "X · Y · A"},
	{"moves": [&"ground_upper_up_y"], "icon": &"jump", "kb": "W + K", "pad": "↑ + Y"},
	{"moves": [&"ground_breaker_xxy", &"ground_breaker_y2"], "icon": &"heavy", "kb": "J · J · K · K", "pad": "X · X · Y · Y"},
	{"moves": [&"ground_flurry_xxxy", &"ground_flurry_y2"], "icon": &"ult", "kb": "J · J · J · K → K", "pad": "X · X · X · Y → Y"},
	{"moves": [&"ground_iaido_hold_y", &"iaido_aftershock"], "icon": &"light", "kb": "JJ + [K] → K", "pad": "XX + [Y] → Y"},
	{"moves": [&"ground_low_sweep"], "icon": &"heavy", "kb": "S + K", "pad": "↓ + Y"},
	{"moves": [&"dash_pierce_x", &"dash_pierce_x2", &"dash_cyclone_y"], "icon": &"dash", "kb": "L → J · J / K", "pad": "B → X · X / Y"},
	{"moves": [&"air_x1", &"air_x2", &"air_whirlwind_xy", &"air_cyclone_lift"], "icon": &"jump", "kb": "↑ J · K · J", "pad": "↑ X · Y · X"},
	{"moves": [&"air_slam_y", &"air_helm_y"], "icon": &"heavy", "kb": "↑ K", "pad": "↑ Y"},
	{"moves": [&"flash_counter"], "icon": &"dash", "kb": "! L → J", "pad": "! B → X"},
]

var player: PlayerController
var arena_ref: CombatArena = null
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


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	texture_filter = TEXTURE_FILTER_NEAREST
	_body.font_names = ["Source Han Serif SC", "Noto Serif SC", "Microsoft YaHei UI", "Segoe UI", "DejaVu Sans"]
	_body.font_weight = 650
	_title.font_names = ["Georgia", "Times New Roman", "Segoe UI", "DejaVu Serif"]
	_title.font_weight = 700
	_numbers.font_names = ["Georgia", "Times New Roman", "DejaVu Serif"]
	_numbers.font_weight = 700
	_numbers.font_italic = true
	for i in range(64):
		var dir := Vector2.from_angle(i * TAU / 64.0)
		_portrait_points.append(Vector2(62.0, 58.0) + dir * 32.0)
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


func _health() -> float:
	if player == null:
		return 1.0
	return clampf(float(player.runtime.hp) / maxi(player.runtime.max_hp, 1), 0.0, 1.0)


func _process(delta: float) -> void:
	var dt := delta / maxf(Engine.time_scale, 0.05)
	_tip_time = maxf(0.0, _tip_time - dt)
	_punch = maxf(0.0, _punch - dt * 6.0)
	_trail = maxf(_health(), _trail - dt * 0.31)
	queue_redraw()


func _draw() -> void:
	if player == null:
		return
	var pad := CombatDirector.last_input_device == &"gamepad"
	_fade(0.0, 118.0, Color("040a1bd2"), Color("040a1b00"))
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
		_draw_defeat_icon_overlay()


func _glyph(pos: Vector2, value: String, px: int, color: Color, align := HORIZONTAL_ALIGNMENT_LEFT, font: Font = _numbers) -> void:
	if align != HORIZONTAL_ALIGNMENT_LEFT:
		pos.x -= font.get_string_size(value, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x * (0.5 if align == HORIZONTAL_ALIGNMENT_CENTER else 1.0)
	pos = pos.round()
	draw_string_outline(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, 4, Color(INK, color.a * 0.85))
	draw_string(font, pos, value, HORIZONTAL_ALIGNMENT_LEFT, -1, px, color)


func _fade(y: float, height: float, top: Color, bottom: Color) -> void:
	draw_polygon(
		PackedVector2Array([Vector2(0.0, y), Vector2(size.x, y), Vector2(size.x, y + height), Vector2(0.0, y + height)]),
		PackedColorArray([top, top, bottom, bottom])
	)


func _diamond(pos: Vector2, r: float, color: Color) -> void:
	draw_colored_polygon(PackedVector2Array([
		pos + Vector2(0.0, -r), pos + Vector2(r, 0.0),
		pos + Vector2(0.0, r), pos + Vector2(-r, 0.0),
	]), color)


func _draw_status() -> void:
	var health := _health()
	var t_now := Time.get_ticks_msec() * 0.001

	# Vitality Bar (Heart icon + beveled crimson-gold bar, zero text labels)
	draw_colored_polygon(PackedVector2Array([
		Vector2(82.0, 34.0), Vector2(348.0, 34.0), Vector2(334.0, 54.0), Vector2(82.0, 54.0),
	]), Color("070d1ef0"))
	draw_line(Vector2(88.0, 33.0), Vector2(352.0, 33.0), GOLD, 1.3)
	draw_line(Vector2(92.0, 55.0), Vector2(333.0, 55.0), Color("c39152"), 1.2)
	_draw_icon(&"heart", Vector2(107.0, 44.0), 7.5, Color("ff7c86") if health <= 0.25 else CRIMSON, PAPER)
	var bar_x := 120.0
	var bar_w := 214.0
	draw_rect(Rect2(bar_x, 38.0, bar_w, 12.0), Color("161224"))
	draw_rect(Rect2(bar_x, 38.0, bar_w * _trail, 12.0), GOLD)
	draw_rect(Rect2(bar_x, 38.0, bar_w * health, 12.0), Color("bb2032"))
	draw_rect(Rect2(bar_x, 38.0, bar_w * health, 6.0), Color("f0464e"))
	draw_rect(Rect2(bar_x, 38.0, bar_w * health, 2.0), Color("ff9e86"))
	if health > 0.0 and health <= 0.25:
		var pulse := 0.35 + 0.28 * sin(t_now * 8.0)
		draw_rect(Rect2(bar_x, 38.0, bar_w * health, 12.0), Color(1.0, 0.2, 0.25, pulse))
	for i in range(1, 5):
		draw_rect(Rect2(bar_x + bar_w * float(i) / 5.0, 38.0, 1.0, 12.0), Color("281022a8"))
	_diamond(Vector2(346.0, 44.0), 4.5, GOLD)

	# Portrait Medallion
	var center := Vector2(62.0, 58.0)
	draw_circle(center, 38.0, INK)
	draw_circle(center, 37.0, GOLD, false, 1.6, true)
	draw_colored_polygon(_portrait_points, Color.WHITE, _portrait_uv, PORTRAIT)
	draw_circle(center, 32.0, Color("bc905d"), false, 1.0, true)
	_diamond(center + Vector2(0.0, 37.0), 3.8, GOLD)

	# Dodge Charge Slots & Live Cooldown Sweep Icons (directly beneath HP bar!)
	var slot_y := 63.0
	var slot_x := 106.0
	var slot_w := 38.0
	var slot_h := 20.0
	var recharge_prog := player.get_dodge_recharge_progress()
	var refresh_glow := clampf(player.dodge_refresh_flash_timer / 0.85, 0.0, 1.0)
	for di in range(PlayerController.MAX_DODGE_CHARGES):
		var sx := slot_x + float(di) * (slot_w + 7.0)
		var rect := Rect2(sx, slot_y, slot_w, slot_h)
		var ready := di < player.dodge_charges
		var recharging := di == player.dodge_charges
		draw_rect(rect, Color("091224eb"))
		if ready:
			draw_rect(rect.grow(-1.5), Color(0.18, 0.82, 0.96, 0.24))
		elif recharging:
			var fill_w := (slot_w - 3.0) * recharge_prog
			draw_rect(Rect2(sx + 1.5, slot_y + 1.5, fill_w, slot_h - 3.0), Color(0.28, 0.86, 1.0, 0.34))
			if fill_w > 1.5:
				draw_line(Vector2(sx + 1.5 + fill_w, slot_y + 1.5), Vector2(sx + 1.5 + fill_w, slot_y + slot_h - 1.5), CYAN, 1.5)
		if refresh_glow > 0.01:
			draw_rect(rect.grow(2.5 * refresh_glow), Color(1.0, 0.88, 0.36, 0.45 * refresh_glow), false, 2.0)
		var border_col := AMBER if refresh_glow > 0.2 else (CYAN if ready else (Color("6798b8") if recharging else Color("34465e")))
		draw_rect(rect, border_col, false, 1.5 if ready else 1.0)
		var icon_col := AMBER if refresh_glow > 0.2 else (CYAN if ready else Color(0.45, 0.62, 0.78, 0.45 + 0.45 * recharge_prog if recharging else 0.28))
		_draw_icon(&"dash", rect.get_center(), 7.5, icon_col, PAPER if ready else icon_col)

	# Live Active Buff Circular Icon Badges with Radial Countdown Rings (zero text!)
	var buff_x := slot_x + float(PlayerController.MAX_DODGE_CHARGES) * (slot_w + 7.0) + 18.0
	var buff_y := slot_y + slot_h * 0.5
	var active_buffs: Array[Dictionary] = []
	if player.speed_boost_timer > 0.0:
		active_buffs.append({"icon": &"speed_wing", "frac": clampf(player.speed_boost_timer / PlayerController.REWARD_SPEED_BOOST_SEC, 0.0, 1.0), "col": AMBER, "accent": JADE})
	if CombatDirector.is_reward_bullet_time_active():
		active_buffs.append({"icon": &"hourglass", "frac": clampf(CombatDirector.get_reward_bullet_time_remaining() / CombatDirector.REWARD_BULLET_TIME_DURATION, 0.0, 1.0), "col": CYAN, "accent": AMBER})
	if player.iron_armor_timer > 0.0:
		active_buffs.append({"icon": &"item_boss_warden_bell", "frac": clampf(player.iron_armor_timer / 6.0, 0.0, 1.0), "col": Color("ffa65c"), "accent": GOLD})
	if player.whetstone_buff_timer > 0.0:
		active_buffs.append({"icon": &"item_whetstone_oil", "frac": clampf(player.whetstone_buff_timer / 10.0, 0.0, 1.0), "col": Color("ff6e42"), "accent": AMBER})
	if player.wind_incense_timer > 0.0:
		active_buffs.append({"icon": &"item_wind_incense", "frac": clampf(player.wind_incense_timer / 8.0, 0.0, 1.0), "col": CYAN, "accent": PAPER})
	for bi in range(active_buffs.size()):
		var b: Dictionary = active_buffs[bi]
		var bc := Vector2(buff_x + float(bi) * 30.0, buff_y)
		var bcol: Color = b["col"]
		draw_circle(bc, 12.5, Color("091224f0"))
		draw_arc(bc, 12.5, 0.0, TAU, 24, Color(bcol.r, bcol.g, bcol.b, 0.25), 2.0, true)
		var sweep := TAU * float(b["frac"])
		draw_arc(bc, 12.5, -PI * 0.5, -PI * 0.5 + sweep, 24, bcol, 2.4, true)
		_draw_icon(b["icon"], bc, 7.0, bcol, b["accent"])

	# Chapter 1 Compact Icon-Only Stage Pips + Skill Point Gem Indicator
	ProgressionManager.ensure_loaded()
	if arena_ref != null and arena_ref.chapter_active:
		var total_stages := maxi(1, arena_ref.chapter_rooms.size())
		var cur_stage := arena_ref.chapter_room_index
		var py := 95.0
		_draw_icon(&"torii", Vector2(112.0, py), 6.5, GOLD, PAPER)
		var pip_x := 126.0
		for si in range(total_stages):
			var is_boss := si in [4, 9, 14]
			var px := pip_x + float(si) * 10.5
			if is_boss:
				var b_col := CRIMSON if si == cur_stage else (GOLD if si < cur_stage else Color("6c4452"))
				_diamond(Vector2(px, py), 4.2 if si == cur_stage else 3.2, b_col)
			else:
				var s_col := CYAN if si == cur_stage else (GOLD if si < cur_stage else Color("43556d"))
				draw_circle(Vector2(px, py), 3.2 if si == cur_stage else 2.2, s_col)
		if ProgressionManager.skill_points > 0:
			var pulse := 0.70 + 0.30 * sin(t_now * 7.5)
			var sp_c := Vector2(pip_x + float(total_stages) * 10.5 + 14.0, py)
			draw_circle(sp_c, 9.5, Color(1.0, 0.85, 0.30, 0.22 * pulse))
			_draw_icon(&"tree", sp_c, 6.5, Color(1.0, 0.90, 0.36, pulse), PAPER)
			_glyph(sp_c + Vector2(12.0, 4.5), "+%d" % ProgressionManager.skill_points, 12, AMBER, HORIZONTAL_ALIGNMENT_LEFT, _numbers)


func _draw_skill_slots(pad: bool) -> void:
	ProgressionManager.ensure_loaded()
	var cur_mid: StringName = player.current_move.move_id if player.current_move != null else &""
	var t_now := Time.get_ticks_msec() * 0.001

	# Slot 0 (I / LB): Pure Icon Emblem Card + Charge Pips + Category Jewel
	var item_id := ProgressionManager.equipped_item_id
	var item_meta := ProgressionManager.get_item_meta(item_id)
	var item_col: Color = item_meta.get("color", JADE)
	var charges := ProgressionManager.get_item_charges(item_id)
	var max_charges := maxi(1, int(item_meta.get("max_charges", 3)))
	var item_ready := player.skill_i_cd <= 0.0 and charges > 0
	var i_card := Rect2(374.0, 26.0, 56.0, 56.0)
	draw_rect(i_card, Color("091224ec"))
	if charges > 0 and player.skill_i_cd > 0.0:
		var cd_frac := clampf(player.skill_i_cd / maxf(0.1, player.skill_i_max_cd), 0.0, 1.0)
		draw_rect(Rect2(i_card.position.x + 1.0, i_card.position.y + 1.0, i_card.size.x - 2.0, (i_card.size.y - 2.0) * cd_frac), Color(0.02, 0.04, 0.08, 0.72))
	elif item_ready:
		draw_rect(i_card.grow(-2.0), Color(item_col.r, item_col.g, item_col.b, 0.14))
	var i_border := Color(item_col.r, item_col.g, item_col.b, 0.94 if item_ready else 0.36)
	draw_rect(i_card, i_border, false, 1.8 if item_ready else 1.1)
	_draw_icon(item_id, i_card.get_center() + Vector2(0.0, -2.0), 15.0, item_col if charges > 0 else MUTED, PAPER if charges > 0 else MUTED)
	# Category corner jewel (top-right)
	var cat: StringName = item_meta.get("category", &"core")
	if cat == &"drop":
		_diamond(Vector2(i_card.end.x - 7.0, i_card.position.y + 7.0), 3.8, AMBER)
	elif cat == &"boss":
		_draw_icon(&"star", Vector2(i_card.end.x - 8.0, i_card.position.y + 8.0), 4.5, CRIMSON, GOLD)
	else:
		draw_circle(Vector2(i_card.end.x - 7.0, i_card.position.y + 7.0), 2.8, JADE)
	# Keycap badge (top-left)
	var i_cap := Rect2(i_card.position.x - 4.0, i_card.position.y - 4.0, 20.0, 16.0)
	draw_rect(i_cap, Color("131f36f5"))
	draw_rect(i_cap, i_border, false, 1.0)
	_glyph(Vector2(i_cap.get_center().x, i_cap.position.y + 12.5), "LB" if pad else "I", 11, item_col if item_ready else MUTED, HORIZONTAL_ALIGNMENT_CENTER, _title)
	# Charge pips along bottom of I card
	var pip_count := maxi(charges, mini(max_charges, 4))
	var pip_span := float(pip_count - 1) * 9.0
	for pi in range(pip_count):
		var px := i_card.get_center().x - pip_span * 0.5 + float(pi) * 9.0
		var py := i_card.end.y - 6.0
		if pi < charges:
			draw_circle(Vector2(px, py), 3.0, item_col)
			draw_circle(Vector2(px, py), 1.3, PAPER)
		else:
			draw_circle(Vector2(px, py), 2.5, Color("26344a"))

	# Slot 1 (O / RB): Boss Ultimate Icon Emblem with Liquid Resolve Gauge Fill
	var ult_id := ProgressionManager.equipped_ultimate_id
	var ult_meta := ProgressionManager.get_ultimate_meta(ult_id)
	var ult_col: Color = ult_meta.get("color", CRIMSON)
	var gauge_frac := clampf(player.ultimate_gauge / 100.0, 0.0, 1.0)
	var ult_ready := player.ultimate_gauge >= 100.0 and player.skill_o_cd <= 0.0
	var ult_active := cur_mid == ult_id
	var o_card := Rect2(442.0, 26.0, 56.0, 56.0)
	draw_rect(o_card, Color("091224ec"))
	var fill_h := (o_card.size.y - 2.0) * gauge_frac
	draw_rect(Rect2(o_card.position.x + 1.0, o_card.end.y - 1.0 - fill_h, o_card.size.x - 2.0, fill_h), Color(ult_col.r, ult_col.g, ult_col.b, 0.34 if ult_ready else 0.18))
	if ult_ready or ult_active:
		var upulse := 0.55 + 0.45 * sin(t_now * 9.0)
		draw_rect(o_card.grow(2.5), Color(ult_col.r, ult_col.g, ult_col.b, 0.36 * upulse), false, 2.2)
	var o_border := Color(ult_col.r, ult_col.g, ult_col.b, 0.98 if (ult_ready or ult_active) else 0.44)
	draw_rect(o_card, o_border, false, 2.0 if (ult_ready or ult_active) else 1.2)
	_draw_icon(ult_id, o_card.get_center(), 16.0, ult_col if ult_ready else Color(ult_col.r, ult_col.g, ult_col.b, 0.62), PAPER if ult_ready else MUTED)
	# Keycap badge (top-left)
	var o_cap := Rect2(o_card.position.x - 4.0, o_card.position.y - 4.0, 20.0, 16.0)
	draw_rect(o_cap, Color("131f36f5"))
	draw_rect(o_cap, o_border, false, 1.0)
	_glyph(Vector2(o_cap.get_center().x, o_cap.position.y + 12.5), "RB" if pad else "O", 11, ult_col if ult_ready else MUTED, HORIZONTAL_ALIGNMENT_CENTER, _title)

	# Mini Icon-Only Stocked Item Belt beside O card + Q Cycle Icon
	var belt := ProgressionManager.get_belt_items()
	var bx := 512.0
	var by := 29.0
	for bi_i in range(mini(belt.size(), 6)):
		var bid: StringName = belt[bi_i]
		var b_meta := ProgressionManager.get_item_meta(bid)
		var b_col: Color = b_meta.get("color", CYAN)
		var b_ch := ProgressionManager.get_item_charges(bid)
		var b_sel := bid == item_id
		var chip := Rect2(bx, by, 26.0, 26.0)
		draw_rect(chip, Color("132238f0") if b_sel else Color("080f1ed4"))
		draw_rect(chip, b_col if b_sel else Color(b_col.r, b_col.g, b_col.b, 0.34), false, 1.6 if b_sel else 1.0)
		_draw_icon(bid, chip.get_center() + Vector2(0.0, -1.5), 7.5, b_col if b_ch > 0 else MUTED, PAPER if b_sel else b_col)
		# Tiny charge dots along bottom edge of mini chip
		var shown_dots := mini(b_ch, 3)
		for di in range(shown_dots):
			draw_circle(Vector2(bx + 7.0 + float(di) * 6.0, by + 22.5), 1.6, b_col)
		bx += 30.0
	# Tiny [Q] Cycle Icon button right after belt
	var q_rect := Rect2(bx, by + 3.0, 20.0, 20.0)
	draw_rect(q_rect, Color("0c162be0"))
	draw_rect(q_rect, Color("6c829e"), false, 1.0)
	_draw_icon(&"cycle", q_rect.get_center(), 6.0, GOLD, PAPER)

	# Compact BGM Note Icon Badge (no track text!)
	if bgm_player != null and bgm_player.current_track_id != &"":
		var mc := Vector2(522.0, 70.0)
		var muted_now := bgm_player.is_muted
		draw_circle(mc, 10.5, Color("091224d8"))
		draw_circle(mc, 10.5, MUTED if muted_now else GOLD, false, 1.1, true)
		_draw_icon(&"music", mc, 6.0, MUTED if muted_now else GOLD, PAPER)
		if muted_now:
			draw_line(mc + Vector2(-6.5, -6.5), mc + Vector2(6.5, 6.5), CRIMSON, 1.8, true)


func _draw_duel() -> void:
	var right := size.x - 36.0
	var width := minf(440.0, size.x - 790.0)
	var left := right - width
	var tint: Color = ChapterBoss.COLORS[boss.kind]
	var hp := clampf(float(boss.runtime.hp) / maxi(1, boss.runtime.max_hp), 0.0, 1.0)
	var poise := clampf(float(boss.runtime.poise) / maxi(1, boss.runtime.max_poise), 0.0, 1.0)

	# Boss Crest Emblem Icon (right side above bar, zero Chinese text)
	var crest_c := Vector2(right - 16.0, 36.0)
	draw_circle(crest_c, 15.0, Color("091020f0"))
	draw_circle(crest_c, 15.0, tint, false, 1.6, true)
	var boss_icon: StringName = &"ult_boss_warden"
	if boss.kind == ChapterBoss.Kind.KITE:
		boss_icon = &"ult_boss_kite"
	elif boss.kind == ChapterBoss.Kind.SWORDMASTER:
		boss_icon = &"ult_boss_swordmaster"
	_draw_icon(boss_icon, crest_c, 9.5, tint, PAPER)

	# Phase / Enrage pips on left side above bar
	var phase_total := 2 if boss.kind == ChapterBoss.Kind.SWORDMASTER else 1
	for pi in range(phase_total):
		var pc := Vector2(left + 10.0 + float(pi) * 18.0, 38.0)
		var active_p := (boss.phase >= pi + 1)
		_diamond(pc, 5.5, tint if active_p else Color("2a3346"))
	if boss.is_enraged():
		_draw_icon(&"flame", Vector2(left + 10.0 + float(phase_total) * 18.0 + 4.0, 37.0), 7.0, Color("ff8c4a"), AMBER)
	# Boss Rush linear difficulty escalation stars (★ / ★★ / ★★★ — pure icon display!)
	if boss.rush_tier >= 0:
		var tier_stars := boss.rush_tier + 1
		for si in range(tier_stars):
			_draw_icon(&"star", Vector2(right - 46.0 - float(si) * 16.0, 37.0), 6.2, AMBER, PAPER)

	# Boss HP + Poise Bar
	draw_rect(Rect2(left - 3.0, 54.0, width + 6.0, 23.0), Color("080b1def"))
	draw_rect(Rect2(left, 57.0, width * hp, 10.0), Color("bc273b"))
	draw_rect(Rect2(left, 57.0, width * hp, 3.0), tint)
	draw_rect(Rect2(left, 71.0, width * poise, 3.0), GOLD)
	for i in range(1, 4):
		draw_line(Vector2(left + width * float(i) / 4.0, 57.0), Vector2(left + width * float(i) / 4.0, 74.0), INK, 2.0)
	for x in [left, right]:
		_diamond(Vector2(x, 62.0), 5.0, GOLD)

	# Boss Live State Icon (Telegraph warning triangle / Poise broken shield / Enrage flame — zero text!)
	var state_c := Vector2(right - 16.0, 94.0)
	if boss.state in [EnemyController.State.ATTACK_TELEGRAPH, EnemyController.State.ATTACK_ACTIVE]:
		_draw_icon(&"warn", state_c, 9.5, CRIMSON, PAPER)
	elif boss.runtime.poise_broken_frames > 0:
		_draw_icon(&"poise_break", state_c, 9.5, CYAN, PAPER)
	elif boss.is_enraged():
		_draw_icon(&"flame", state_c, 9.0, Color("ff8c4a"), AMBER)


func _draw_wave() -> void:
	if arena_ref == null or arena_ref.enemy_container == null:
		return
	var right := size.x - 36.0
	var y := 48.0
	var t_now := Time.get_ticks_msec() * 0.001

	# Collect alive enemies & detect Reward Mob presence
	var alive_icons: Array[StringName] = []
	var has_reward := false
	for ch: Node in arena_ref.enemy_container.get_children():
		if not (ch is EnemyController):
			continue
		var e := ch as EnemyController
		if e.state == EnemyController.State.DEAD or e.archetype == EnemyController.Archetype.TRAINING_DUMMY:
			continue
		match e.archetype:
			EnemyController.Archetype.REWARD_SPRITE:
				has_reward = true
				alive_icons.append(&"reward_bell")
			EnemyController.Archetype.ARMORED_GUARD:
				alive_icons.append(&"enemy_heavy")
			EnemyController.Archetype.SHADOW_RONIN:
				alive_icons.append(&"enemy_elite")
			EnemyController.Archetype.SKY_TENGU:
				alive_icons.append(&"enemy_air")
			EnemyController.Archetype.BOW_ASHIGARU:
				alive_icons.append(&"enemy_bow")
			_:
				alive_icons.append(&"enemy_mob")

	# Subtle ornamental gold divider line
	draw_line(Vector2(right - 196.0, 66.0), Vector2(right - 8.0, 66.0), Color("e5be8090"), 1.2)
	_diamond(Vector2(right - 3.0, 66.0), 3.6, GOLD)

	if alive_icons.is_empty():
		# Open Gate / Advance Forward pulsing jade chevron icon when room cleared!
		if arena_ref.chapter_active and arena_ref.room_cleared:
			var shift := sin(t_now * 6.0) * 4.0
			_draw_icon(&"advance", Vector2(right - 22.0 + shift, y), 11.0, JADE, PAPER)
		else:
			_draw_icon(&"light", Vector2(right - 18.0, y), 9.0, GOLD, PAPER)
		return

	# Draw enemy radar icon pips (max 8 individual silhouettes; compact counter if more)
	var x := right - 14.0
	var shown := mini(alive_icons.size(), 8)
	for i in range(shown - 1, -1, -1):
		var ik: StringName = alive_icons[i]
		var col := AMBER if ik == &"reward_bell" else (CRIMSON if ik == &"enemy_elite" else (GOLD if ik == &"enemy_heavy" else (Color("b590ff") if ik == &"enemy_air" else (JADE if ik == &"enemy_bow" else Color("ff7670")))))
		var r := 10.5 if ik in [&"reward_bell", &"enemy_elite", &"enemy_heavy"] else 8.5
		if ik == &"reward_bell":
			var pulse := 0.72 + 0.28 * sin(t_now * 8.5)
			draw_circle(Vector2(x, y), 13.0 * pulse, Color(1.0, 0.86, 0.30, 0.24))
		draw_circle(Vector2(x, y), r, Color("0a1122e0"))
		draw_circle(Vector2(x, y), r, col, false, 1.4, true)
		_draw_icon(ik, Vector2(x, y), r * 0.62, col, PAPER)
		x -= (r * 2.0 + 7.0)

	# Wave progress diamonds beneath divider (for Gauntlet or Chapter multi-wave rooms)
	var wave_cur := 0
	var wave_tot := 0
	if arena_ref.chapter_active and arena_ref.current_room != null and not arena_ref.current_room.waves.is_empty():
		wave_cur = arena_ref._room_wave_index
		wave_tot = arena_ref.current_room.waves.size()
	elif arena_ref._gauntlet_active:
		wave_cur = maxi(0, arena_ref._gauntlet_stage - 1)
		wave_tot = 3
	if wave_tot > 1:
		for wi in range(wave_tot):
			var wx := right - 14.0 - float(wave_tot - 1 - wi) * 16.0
			var wcol := CYAN if wi == wave_cur else (GOLD if wi < wave_cur else Color("3b4c64"))
			_diamond(Vector2(wx, 80.0), 4.5 if wi == wave_cur else 3.4, wcol)
	if has_reward:
		var pulse := 0.72 + 0.28 * sin(t_now * 8.0)
		_draw_icon(&"star", Vector2(right - 14.0 - float(maxi(wave_tot, 1)) * 16.0 - 8.0, 80.0), 6.0 * pulse, AMBER, JADE)


func _draw_combo() -> void:
	var right := size.x - 38.0
	var y := 304.0 if CombatDirector.show_debug_hud else 196.0
	var rank := CombatDirector.get_combo_rank()
	var accent := _rank_color(rank)
	var stamp := Vector2(right - 118.0, y - 20.0)
	draw_circle(stamp, 39.0, Color("0a1121c4"), true, -1.0, true)
	draw_arc(stamp, 35.0, 0.2, 5.8, 48, Color(accent, 0.65), 2.2, true)
	var rank_size := 42 if rank == "SS" else 52
	_glyph(Vector2(stamp.x, y - 3.0), rank, int(rank_size + 8.0 * _punch), accent, HORIZONTAL_ALIGNMENT_CENTER, _numbers)
	_glyph(Vector2(right - 4.0, y - 4.0), str(CombatDirector.combo_count), 38, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, _numbers)
	y += 14.0
	var decay := float(CombatDirector.combo_decay_frames) / maxi(1, CombatDirector.combo_decay_max_frames)
	draw_rect(Rect2(right - 160.0, y + 6.0, 160.0, 4.0), INK)
	draw_rect(Rect2(right - 160.0 * decay, y + 6.0, 160.0 * decay, 3.0), accent)
	if CombatDirector.get_flow_cooldown_scale() > 1.01:
		_draw_icon(&"flame", Vector2(right - 10.0, y + 24.0), 8.0, accent, AMBER)
		_draw_icon(&"speed_wing", Vector2(right - 28.0, y + 24.0), 7.5, accent, PAPER)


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
	_fade(size.y - 84.0, 84.0, Color("060c1b00"), Color("060c1bf0"))
	var y := size.y - 30.0
	var x := 30.0
	for item in (GAMEPAD_ICONS if pad else KEYBOARD_ICONS):
		x += _icon_key_hint(x, y, item, false)
	x = size.x - 30.0
	var shortcuts := PAD_SHORTCUT_ICONS if pad else SHORTCUT_ICONS
	for i in range(shortcuts.size() - 1, -1, -1):
		x -= _icon_key_hint(x, y, shortcuts[i], true)


func _icon_key_hint(x: float, y: float, item: Array, right: bool) -> float:
	var key_str: String = item[0]
	var icon_kind: StringName = item[1]
	var key_w := maxf(24.0, _title.get_string_size(key_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 12.0)
	var icon_box := 22.0
	var total_w := key_w + 4.0 + icon_box
	if right:
		x -= total_w
	var k_rect := Rect2(x, y - 12.0, key_w, 24.0)
	draw_rect(k_rect, Color("10192cf0"))
	draw_rect(k_rect, Color("c59e6a") if right else Color("78879a"), false, 1.0)
	_glyph(Vector2(x + key_w * 0.5, y + 4.5), key_str, 12, GOLD if right else PAPER, HORIZONTAL_ALIGNMENT_CENTER, _title)
	var ic := Vector2(x + key_w + 4.0 + icon_box * 0.5, y)
	_draw_icon(icon_kind, ic, 7.5, GOLD if right else CYAN, PAPER)
	return total_w + 14.0


func _draw_defeat_icon_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("08091894"))
	var c := size * Vector2(0.5, 0.45)
	draw_circle(c, 46.0, Color("140a14e8"))
	draw_circle(c, 46.0, CRIMSON, false, 2.2, true)
	_draw_icon(&"broken_blade", c, 24.0, CRIMSON, PAPER)
	var rc := c + Vector2(0.0, 74.0)
	draw_circle(rc, 18.0, Color("10192ce8"))
	draw_circle(rc, 18.0, GOLD, false, 1.6, true)
	_draw_icon(&"reset", rc, 9.5, GOLD, PAPER)


func _draw_guide(pad: bool) -> void:
	var panel := Rect2(26.0, 114.0, 310.0, 344.0)
	draw_rect(panel, Color("071024f2"))
	draw_rect(panel, Color("a4865c"), false, 1.2)
	_draw_icon(&"guide", Vector2(48.0, 136.0), 9.0, GOLD, PAPER)
	draw_line(Vector2(38.0, 154.0), Vector2(324.0, 154.0), Color("977e57"))
	var move_id: StringName = player.current_move.move_id if player.current_move != null else &""
	var chasing := player.state == PlayerController.State.JUMP_RISE and not player.runtime.is_grounded
	for i in range(GUIDE.size()):
		var row: Dictionary = GUIDE[i]
		var active: bool = move_id in row.moves or (chasing and &"__jump_chase" in row.moves)
		var ry := 172.0 + 23.0 * float(i)
		if active:
			draw_rect(Rect2(32.0, ry - 11.0, 298.0, 21.0), Color("205063"))
		_draw_icon(row.icon, Vector2(50.0, ry - 1.0), 6.5, CYAN if active else GOLD, PAPER)
		_glyph(Vector2(72.0, ry + 4.0), row.pad if pad else row.kb, 13, CYAN if active else PAPER, HORIZONTAL_ALIGNMENT_LEFT, _title)


## Bespoke procedural vector icon library (replaces all combat text labels with high-contrast icons).
func _draw_icon(kind: StringName, c: Vector2, r: float, col: Color, accent: Color) -> void:
	match kind:
		&"heart":
			draw_circle(c + Vector2(-r * 0.42, -r * 0.22), r * 0.48, col)
			draw_circle(c + Vector2(r * 0.42, -r * 0.22), r * 0.48, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.88, -r * 0.05),
				c + Vector2(r * 0.88, -r * 0.05),
				c + Vector2(0.0, r * 0.92),
			]), col)
			draw_circle(c + Vector2(-r * 0.34, -r * 0.30), r * 0.16, accent)

		&"dash":
			# Twin sleek wind-chevron wings
			for offset_x: float in [-r * 0.42, r * 0.22]:
				var ox: float = c.x + offset_x
				var pts := PackedVector2Array([
					Vector2(ox - r * 0.45, c.y - r * 0.62),
					Vector2(ox + r * 0.38, c.y),
					Vector2(ox - r * 0.45, c.y + r * 0.62),
				])
				draw_polyline(pts, col, 2.2, true)
			draw_line(c + Vector2(-r * 0.95, 0.0), c + Vector2(-r * 0.30, 0.0), accent, 1.4, true)

		&"speed_wing":
			# Winged lightning bolt for 2.0s Reward Speed Boost
			var bolt := PackedVector2Array([
				c + Vector2(r * 0.25, -r * 0.95),
				c + Vector2(-r * 0.55, r * 0.05),
				c + Vector2(r * 0.05, r * 0.05),
				c + Vector2(-r * 0.28, r * 0.95),
				c + Vector2(r * 0.58, -r * 0.12),
				c + Vector2(0.0, -r * 0.12),
			])
			draw_colored_polygon(bolt, col)
			draw_line(c + Vector2(-r * 0.90, -r * 0.35), c + Vector2(-r * 0.35, -r * 0.35), accent, 1.5, true)
			draw_line(c + Vector2(-r * 0.82, r * 0.35), c + Vector2(-r * 0.38, r * 0.35), accent, 1.5, true)

		&"hourglass":
			# Precision hourglass for 1.2s Bullet-Time
			draw_line(c + Vector2(-r * 0.68, -r * 0.82), c + Vector2(r * 0.68, -r * 0.82), col, 2.0, true)
			draw_line(c + Vector2(-r * 0.68, r * 0.82), c + Vector2(r * 0.68, r * 0.82), col, 2.0, true)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.56, -r * 0.72), c + Vector2(r * 0.56, -r * 0.72), c,
			]), Color(col.r, col.g, col.b, 0.55))
			draw_colored_polygon(PackedVector2Array([
				c, c + Vector2(r * 0.56, r * 0.72), c + Vector2(-r * 0.56, r * 0.72),
			]), accent)
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.58, -r * 0.78), c + Vector2(r * 0.58, r * 0.78),
				c + Vector2(-r * 0.58, r * 0.78), c + Vector2(r * 0.58, -r * 0.78),
			]), col, 1.4, true)

		&"move":
			draw_line(c + Vector2(-r * 0.85, 0.0), c + Vector2(r * 0.85, 0.0), col, 1.8, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.42, -r * 0.45), c + Vector2(-r * 0.88, 0.0), c + Vector2(-r * 0.42, r * 0.45)]), accent, 1.8, true)
			draw_polyline(PackedVector2Array([c + Vector2(r * 0.42, -r * 0.45), c + Vector2(r * 0.88, 0.0), c + Vector2(r * 0.42, r * 0.45)]), accent, 1.8, true)

		&"jump":
			draw_arc(c + Vector2(0.0, r * 0.55), r * 0.78, PI * 1.15, PI * 1.85, 14, col, 2.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.36, -r * 0.35), c + Vector2(0.0, -r * 0.82), c + Vector2(r * 0.36, -r * 0.35)]), accent, 2.0, true)
			draw_line(c + Vector2(0.0, -r * 0.76), c + Vector2(0.0, r * 0.30), col, 1.8, true)

		&"light":
			# Sleek diagonal katana blade
			draw_line(c + Vector2(-r * 0.78, r * 0.78), c + Vector2(r * 0.82, -r * 0.82), accent, 2.4, true)
			draw_line(c + Vector2(-r * 0.46, r * 0.14), c + Vector2(-r * 0.14, r * 0.46), col, 2.2, true)

		&"heavy":
			# Heavy downward cleaver slash arc + impact star
			draw_arc(c, r * 0.72, -PI * 0.85, PI * 0.25, 14, col, 2.8, true)
			_diamond(c + Vector2(r * 0.36, r * 0.36), r * 0.34, accent)

		&"item", &"item_tea_elixir":
			# Jade gourd bottle
			draw_circle(c + Vector2(0.0, r * 0.28), r * 0.52, col)
			draw_circle(c + Vector2(0.0, -r * 0.26), r * 0.32, col)
			draw_line(c + Vector2(-r * 0.22, -r * 0.66), c + Vector2(r * 0.22, -r * 0.66), accent, 2.0, true)
			draw_circle(c + Vector2(-r * 0.15, r * 0.18), r * 0.15, accent)

		&"item_thunder_talisman":
			draw_rect(Rect2(c - Vector2(r * 0.48, r * 0.74), Vector2(r * 0.96, r * 1.48)), Color(col.r, col.g, col.b, 0.28))
			draw_rect(Rect2(c - Vector2(r * 0.48, r * 0.74), Vector2(r * 0.96, r * 1.48)), col, false, 1.6)
			draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.14, -r * 0.52), c + Vector2(-r * 0.20, 0.0),
				c + Vector2(r * 0.16, 0.0), c + Vector2(-r * 0.14, r * 0.52),
			]), accent, 2.0, true)

		&"item_wind_incense":
			draw_arc(c + Vector2(0.0, r * 0.24), r * 0.54, 0.0, PI, 14, col, 2.4, true)
			draw_line(c + Vector2(-r * 0.56, r * 0.24), c + Vector2(r * 0.56, r * 0.24), col, 2.0, true)
			draw_polyline(PackedVector2Array([c + Vector2(-r * 0.22, r * 0.08), c + Vector2(-r * 0.36, -r * 0.36), c + Vector2(-r * 0.05, -r * 0.74)]), accent, 1.6, true)
			draw_polyline(PackedVector2Array([c + Vector2(r * 0.22, r * 0.08), c + Vector2(r * 0.08, -r * 0.36), c + Vector2(r * 0.36, -r * 0.74)]), col, 1.6, true)

		&"item_whetstone_oil", &"flame":
			var outer := PackedVector2Array([
				c + Vector2(0.0, -r * 0.92), c + Vector2(r * 0.62, r * 0.08),
				c + Vector2(r * 0.38, r * 0.80), c + Vector2(0.0, r * 0.94),
				c + Vector2(-r * 0.38, r * 0.80), c + Vector2(-r * 0.62, r * 0.08),
			])
			draw_colored_polygon(outer, col)
			var inner := PackedVector2Array([
				c + Vector2(0.0, -r * 0.32), c + Vector2(r * 0.28, r * 0.35),
				c + Vector2(0.0, r * 0.72), c + Vector2(-r * 0.28, r * 0.35),
			])
			draw_colored_polygon(inner, accent)

		&"item_lantern_bomb":
			draw_circle(c + Vector2(0.0, r * 0.14), r * 0.58, col)
			draw_circle(c + Vector2(0.0, r * 0.14), r * 0.30, accent)
			draw_line(c + Vector2(0.0, -r * 0.44), c + Vector2(r * 0.34, -r * 0.84), accent, 1.8, true)
			_diamond(c + Vector2(r * 0.42, -r * 0.86), r * 0.24, Color("fff2a6"))

		&"item_oil_gourd":
			draw_circle(c + Vector2(0.0, r * 0.26), r * 0.54, col)
			draw_circle(c + Vector2(0.0, -r * 0.24), r * 0.30, col)
			_draw_icon(&"flame", c + Vector2(0.0, r * 0.24), r * 0.34, accent, PAPER)

		&"item_paper_decoy":
			# Origami substitute paper figure
			draw_circle(c + Vector2(0.0, -r * 0.54), r * 0.26, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.68, -r * 0.20), c + Vector2(r * 0.68, -r * 0.20),
				c + Vector2(r * 0.34, r * 0.16), c + Vector2(r * 0.46, r * 0.82),
				c + Vector2(0.0, r * 0.44), c + Vector2(-r * 0.46, r * 0.82),
				c + Vector2(-r * 0.34, r * 0.16),
			]), col)
			draw_circle(c + Vector2(0.0, -r * 0.54), r * 0.11, accent)

		&"item_boss_warden_bell", &"reward_bell":
			# Ornate temple bell silhouette
			draw_arc(c + Vector2(0.0, -r * 0.68), r * 0.24, PI, TAU, 10, accent, 1.8, true)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.42, -r * 0.50), c + Vector2(r * 0.42, -r * 0.50),
				c + Vector2(r * 0.66, r * 0.54), c + Vector2(-r * 0.66, r * 0.54),
			]), col)
			draw_line(c + Vector2(-r * 0.72, r * 0.54), c + Vector2(r * 0.72, r * 0.54), accent, 2.0, true)
			draw_circle(c + Vector2(0.0, r * 0.74), r * 0.18, accent)

		&"item_boss_kite_plume", &"ult_boss_kite":
			for ang_deg: float in [-28.0, 0.0, 28.0]:
				var dir := Vector2.UP.rotated(deg_to_rad(ang_deg))
				var perp := Vector2(-dir.y, dir.x)
				var base := c + Vector2(0.0, r * 0.68)
				var tip := base + dir * r * 1.48
				var mid := base.lerp(tip, 0.55)
				draw_colored_polygon(PackedVector2Array([base, mid + perp * r * 0.22, tip, mid - perp * r * 0.22]), col)
				draw_line(base, tip, accent, 1.1, true)

		&"item_boss_crimson_seal", &"ult_boss_swordmaster":
			# Blood crescent moon + diagonal crimson slash
			draw_arc(c, r * 0.68, -PI * 0.78, PI * 0.78, 20, col, 3.2, true)
			draw_line(c + Vector2(-r * 0.76, r * 0.52), c + Vector2(r * 0.80, -r * 0.56), accent, 2.2, true)
			_diamond(c + Vector2(r * 0.32, -r * 0.24), r * 0.22, accent)

		&"ult", &"ult_ronin_flash":
			# Crossed lightning katanas + burst diamond
			draw_line(c + Vector2(-r * 0.78, r * 0.78), c + Vector2(r * 0.78, -r * 0.78), col, 2.4, true)
			draw_line(c + Vector2(-r * 0.78, -r * 0.78), c + Vector2(r * 0.78, r * 0.78), col, 2.4, true)
			_diamond(c, r * 0.42, accent)

		&"ult_boss_warden":
			# Shattering hammer & twin flame pillars
			draw_rect(Rect2(c - Vector2(r * 0.64, r * 0.70), Vector2(r * 1.28, r * 0.56)), col)
			draw_line(c, c + Vector2(0.0, r * 0.84), accent, 2.6, true)
			draw_line(c + Vector2(-r * 0.78, r * 0.74), c + Vector2(r * 0.78, r * 0.74), col, 2.0, true)

		&"cycle":
			draw_arc(c, r * 0.66, -PI * 0.8, PI * 0.15, 14, col, 1.8, true)
			draw_arc(c, r * 0.66, PI * 0.2, PI * 1.15, 14, accent, 1.8, true)
			draw_circle(c + Vector2(r * 0.60, -r * 0.20), 1.8, col)
			draw_circle(c + Vector2(-r * 0.60, r * 0.20), 1.8, accent)

		&"music":
			draw_circle(c + Vector2(-r * 0.25, r * 0.44), r * 0.30, col)
			draw_line(c + Vector2(r * 0.02, r * 0.40), c + Vector2(r * 0.02, -r * 0.66), col, 1.9, true)
			draw_line(c + Vector2(r * 0.02, -r * 0.66), c + Vector2(r * 0.60, -r * 0.40), accent, 2.1, true)

		&"torii":
			draw_line(c + Vector2(-r * 0.90, -r * 0.56), c + Vector2(r * 0.90, -r * 0.56), col, 2.4, true)
			draw_line(c + Vector2(-r * 0.72, -r * 0.20), c + Vector2(r * 0.72, -r * 0.20), accent, 1.6, true)
			draw_line(c + Vector2(-r * 0.48, -r * 0.52), c + Vector2(-r * 0.52, r * 0.82), col, 2.0, true)
			draw_line(c + Vector2(r * 0.48, -r * 0.52), c + Vector2(r * 0.52, r * 0.82), col, 2.0, true)

		&"tree":
			draw_line(c + Vector2(0.0, r * 0.76), c + Vector2(0.0, -r * 0.58), col, 1.8, true)
			draw_line(c + Vector2(0.0, r * 0.10), c + Vector2(-r * 0.58, -r * 0.32), col, 1.6, true)
			draw_line(c + Vector2(0.0, r * 0.10), c + Vector2(r * 0.58, -r * 0.32), col, 1.6, true)
			draw_circle(c + Vector2(0.0, -r * 0.64), r * 0.24, accent)
			draw_circle(c + Vector2(-r * 0.62, -r * 0.36), r * 0.20, col)
			draw_circle(c + Vector2(r * 0.62, -r * 0.36), r * 0.20, col)

		&"scroll":
			draw_rect(Rect2(c - Vector2(r * 0.64, r * 0.54), Vector2(r * 1.28, r * 1.08)), Color(col.r, col.g, col.b, 0.25))
			draw_rect(Rect2(c - Vector2(r * 0.64, r * 0.54), Vector2(r * 1.28, r * 1.08)), col, false, 1.5)
			draw_line(c + Vector2(-r * 0.78, -r * 0.62), c + Vector2(-r * 0.78, r * 0.62), accent, 2.2, true)
			draw_line(c + Vector2(r * 0.78, -r * 0.62), c + Vector2(r * 0.78, r * 0.62), accent, 2.2, true)

		&"guide":
			draw_rect(Rect2(c - Vector2(r * 0.64, r * 0.66), Vector2(r * 1.28, r * 1.32)), col, false, 1.5)
			draw_line(c + Vector2(0.0, -r * 0.64), c + Vector2(0.0, r * 0.64), accent, 1.4, true)
			draw_line(c + Vector2(-r * 0.44, -r * 0.24), c + Vector2(-r * 0.14, -r * 0.24), accent, 1.2, true)
			draw_line(c + Vector2(r * 0.14, -r * 0.24), c + Vector2(r * 0.44, -r * 0.24), accent, 1.2, true)

		&"reset":
			draw_arc(c, r * 0.66, -PI * 0.7, PI * 0.88, 16, col, 2.0, true)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.52, -r * 0.82), c + Vector2(-r * 0.12, -r * 0.42), c + Vector2(-r * 0.72, -r * 0.24),
			]), accent)

		&"pause":
			draw_rect(Rect2(c + Vector2(-r * 0.48, -r * 0.62), Vector2(r * 0.34, r * 1.24)), col)
			draw_rect(Rect2(c + Vector2(r * 0.14, -r * 0.62), Vector2(r * 0.34, r * 1.24)), col)

		&"warn":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -r * 0.90), c + Vector2(r * 0.86, r * 0.72), c + Vector2(-r * 0.86, r * 0.72),
			]), col)
			draw_line(c + Vector2(0.0, -r * 0.34), c + Vector2(0.0, r * 0.20), accent, 2.2, true)
			draw_circle(c + Vector2(0.0, r * 0.46), r * 0.14, accent)

		&"poise_break":
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.68, -r * 0.56), c + Vector2(-r * 0.10, -r * 0.72),
				c + Vector2(-r * 0.16, r * 0.68), c + Vector2(-r * 0.68, r * 0.14),
				c + Vector2(-r * 0.68, -r * 0.56),
			]), col, 1.8, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.68, -r * 0.56), c + Vector2(r * 0.10, -r * 0.72),
				c + Vector2(r * 0.16, r * 0.68), c + Vector2(r * 0.68, r * 0.14),
				c + Vector2(r * 0.68, -r * 0.56),
			]), col, 1.8, true)
			draw_line(c + Vector2(-r * 0.14, -r * 0.35), c + Vector2(r * 0.14, r * 0.35), accent, 1.8, true)

		&"advance":
			for ox: float in [-r * 0.35, r * 0.30]:
				draw_polyline(PackedVector2Array([
					Vector2(c.x + ox - r * 0.35, c.y - r * 0.60),
					Vector2(c.x + ox + r * 0.35, c.y),
					Vector2(c.x + ox - r * 0.35, c.y + r * 0.60),
				]), col, 2.6, true)

		&"broken_blade":
			draw_line(c + Vector2(-r * 0.78, r * 0.78), c + Vector2(-r * 0.08, r * 0.08), col, 3.2, true)
			draw_line(c + Vector2(r * 0.16, -r * 0.24), c + Vector2(r * 0.78, -r * 0.78), accent, 3.2, true)
			draw_line(c + Vector2(-r * 0.58, r * 0.26), c + Vector2(-r * 0.26, r * 0.58), accent, 2.6, true)

		&"enemy_mob":
			_diamond(c, r * 0.75, col)
			draw_circle(c, r * 0.24, accent)

		&"enemy_heavy":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.68, -r * 0.60), c + Vector2(r * 0.68, -r * 0.60),
				c + Vector2(r * 0.56, r * 0.30), c + Vector2(0.0, r * 0.82),
				c + Vector2(-r * 0.56, r * 0.30),
			]), col)
			draw_line(c + Vector2(-r * 0.36, -r * 0.14), c + Vector2(r * 0.36, -r * 0.14), accent, 1.8, true)

		&"enemy_elite":
			# Horned oni mask silhouette
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.62, -r * 0.78), c + Vector2(-r * 0.26, -r * 0.34),
				c + Vector2(r * 0.26, -r * 0.34), c + Vector2(r * 0.62, -r * 0.78),
				c + Vector2(r * 0.68, r * 0.18), c + Vector2(0.0, r * 0.78),
				c + Vector2(-r * 0.68, r * 0.18),
			]), col)
			draw_circle(c + Vector2(-r * 0.24, 0.0), r * 0.15, accent)
			draw_circle(c + Vector2(r * 0.24, 0.0), r * 0.15, accent)

		&"enemy_air":
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.85, -r * 0.20), c + Vector2(-r * 0.35, -r * 0.58),
				c, c + Vector2(r * 0.35, -r * 0.58), c + Vector2(r * 0.85, -r * 0.20),
			]), col, 2.2, true)
			draw_circle(c + Vector2(0.0, r * 0.22), r * 0.22, accent)

		&"enemy_bow":
			draw_arc(c + Vector2(-r * 0.18, 0.0), r * 0.74, -PI * 0.44, PI * 0.44, 14, col, 2.0, true)
			draw_line(c + Vector2(-r * 0.50, 0.0), c + Vector2(r * 0.78, 0.0), accent, 1.6, true)

		&"star":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -r), c + Vector2(r * 0.34, -r * 0.34),
				c + Vector2(r, 0.0), c + Vector2(r * 0.34, r * 0.34),
				c + Vector2(0.0, r), c + Vector2(-r * 0.34, r * 0.34),
				c + Vector2(-r, 0.0), c + Vector2(-r * 0.34, -r * 0.34),
			]), col)
			draw_circle(c, r * 0.26, accent)

		_:
			_diamond(c, r * 0.65, col)
