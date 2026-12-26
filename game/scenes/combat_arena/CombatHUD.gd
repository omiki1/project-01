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

# When DebugHUD is shown its panel covers the top-right (y 14..225); shift the
# boss/wave header below it so both stay visible. Crest lands at y 18 + 217 = 235.
const DEBUG_TOP_DY := 217.0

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

# kb templates use {L}=attack_light, {H}=attack_heavy, {D}=dash, {Jmp}=jump tokens via _guide_kb_text().
# W/S/↑ direction hints stay literal: they are not rebindable SettingsManager actions.
const GUIDE = [
	{"moves": [&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5"], "icon": &"light", "kb": "{L} · {L} · {L} · {L} · {L}", "pad": "X · X · X · X · X"},
	{"moves": [&"ground_x4_y"], "icon": &"ult", "kb": "{L} · {L} · {L} · {L} → {H}", "pad": "X · X · X · X → Y"},
	{"moves": [&"ground_launcher_xy", &"__jump_chase"], "icon": &"jump", "kb": "{L} · {H} · {Jmp}", "pad": "X · Y · A"},
	{"moves": [&"ground_upper_up_y"], "icon": &"jump", "kb": "W + {H}", "pad": "↑ + Y"},
	{"moves": [&"ground_breaker_xxy", &"ground_breaker_y2"], "icon": &"heavy", "kb": "{L} · {L} · {H} · {H}", "pad": "X · X · Y · Y"},
	{"moves": [&"ground_flurry_xxxy", &"ground_flurry_y2"], "icon": &"ult", "kb": "{L} · {L} · {L} · {H} → {H}", "pad": "X · X · X · Y → Y"},
	{"moves": [&"ground_iaido_hold_y", &"iaido_aftershock"], "icon": &"light", "kb": "{L}{L} + [{H}] → {H}", "pad": "XX + [Y] → Y"},
	{"moves": [&"ground_low_sweep"], "icon": &"heavy", "kb": "S + {H}", "pad": "↓ + Y"},
	{"moves": [&"dash_pierce_x", &"dash_pierce_x2", &"dash_cyclone_y"], "icon": &"dash", "kb": "{D} → {L} · {L} / {H}", "pad": "B → X · X / Y"},
	{"moves": [&"air_x1", &"air_x2", &"air_whirlwind_xy", &"air_cyclone_lift"], "icon": &"jump", "kb": "↑ {L} · {H} · {L}", "pad": "↑ X · Y · X"},
	{"moves": [&"air_slam_y", &"air_helm_y"], "icon": &"heavy", "kb": "↑ {H}", "pad": "↑ Y"},
	{"moves": [&"flash_counter"], "icon": &"dash", "kb": "! {D} → {L}", "pad": "! B → X"},
	{"moves": [], "icon": &"dash", "kb": "W/S 错位 · 空振破绽", "pad": "↑↓ 错位 · 空振破绽"},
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
		_portrait_points.append(Vector2(62.0, 58.0) + dir * 30.0)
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
	var top_dy := DEBUG_TOP_DY if CombatDirector.show_debug_hud else 0.0
	if is_instance_valid(boss) and boss.state != EnemyController.State.DEAD:
		_draw_duel(top_dy)
	else:
		_draw_wave(top_dy)
	if SettingsManager.show_fps:
		_draw_fps_pill()
	if CombatDirector.combo_count > 0:
		_draw_combo()
	_draw_controls(pad)
	if CombatDirector.show_combo_guide:
		_draw_guide(pad)
	_draw_workshop()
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


func _draw_status() -> void:
	var health := _health()
	var t_now := Time.get_ticks_msec() * 0.001

	# Pixel-Art Vitality Plate + BDragon Health Bar + Heart Asset Icon
	var hp_panel := Rect2(86.0, 26.0, 272.0, 32.0)
	UiAssets.draw_nine_slice(self, &"panel_dark", hp_panel, 5.0, Color(0.95, 0.92, 0.96, 0.94))
	var heart_mod := Color(1.0, 0.72 + 0.28 * sin(t_now * 9.0), 0.72) if health <= 0.25 else Color.WHITE
	UiAssets.draw_icon(self, &"heart", Vector2(107.0, 42.0), 22.0, heart_mod)
	var bar_rect := Rect2(122.0, 30.0, 228.0, 24.0)
	var fill_mod := Color(1.0, 0.65 + 0.35 * sin(t_now * 10.0), 0.65) if (health > 0.0 and health <= 0.25) else Color.WHITE
	UiAssets.draw_pixel_bar(
		self, &"hp_bar_frame", &"hp_bar_fill_red", bar_rect, health,
		Color(1.0, 0.92, 0.78), fill_mod,
		&"hp_bar_fill_gold", _trail, Color(1.0, 0.90, 0.56, 0.85)
	)

	# Portrait Frame (Crusenho dark pixel frame + round portrait sprite)
	var p_frame := Rect2(26.0, 22.0, 72.0, 72.0)
	UiAssets.draw_nine_slice(self, &"slot_dark", p_frame, 6.0, Color(0.96, 0.90, 0.84, 0.98))
	UiAssets.draw_frame_tex(self, &"select_round", p_frame.grow(2.0), Color(GOLD.r, GOLD.g, GOLD.b, 0.92))
	draw_colored_polygon(_portrait_points, Color.WHITE, _portrait_uv, PORTRAIT)

	# Dodge Charge Pixel Slots + Live Cooldown Fill Bar + Boot Icon (2 base, 3 with Shadow Capstone)
	var slot_y := 64.0
	var slot_x := 104.0
	var slot_w := 44.0
	var slot_h := 24.0
	var max_dodges := player.get_max_dodge_charges()
	var recharge_prog := player.get_dodge_recharge_progress()
	var refresh_glow := clampf(player.dodge_refresh_flash_timer / 0.85, 0.0, 1.0)
	for di in range(max_dodges):
		var sx := slot_x + float(di) * (slot_w + 7.0)
		var rect := Rect2(sx, slot_y, slot_w, slot_h)
		var ready := di < player.dodge_charges
		var recharging := di == player.dodge_charges
		var slot_tint := Color(0.55, 0.96, 1.0, 0.96) if ready else Color(0.52, 0.58, 0.70, 0.86)
		if refresh_glow > 0.15:
			slot_tint = Color(1.0, 0.92, 0.56, 1.0)
		UiAssets.draw_nine_slice(self, &"slot_dark", rect, 5.0, slot_tint)
		if recharging and recharge_prog > 0.02:
			var fill_r := Rect2(sx + 4.0, slot_y + 4.0, (slot_w - 8.0) * recharge_prog, slot_h - 8.0)
			UiAssets.draw_frame_tex(self, &"bar_fill_white", fill_r, Color(CYAN.r, CYAN.g, CYAN.b, 0.42))
		elif ready:
			UiAssets.draw_frame_tex(self, &"bar_fill_white", rect.grow(-4.0), Color(CYAN.r, CYAN.g, CYAN.b, 0.22))
		if refresh_glow > 0.05:
			UiAssets.draw_frame_tex(self, &"select_bracket", rect.grow(3.0 * refresh_glow), Color(AMBER.r, AMBER.g, AMBER.b, refresh_glow))
		var icon_mod := Color(1.0, 0.94, 0.62) if refresh_glow > 0.2 else (Color.WHITE if ready else Color(0.65, 0.74, 0.88, 0.35 + 0.45 * recharge_prog if recharging else 0.28))
		UiAssets.draw_icon(self, &"dash", rect.get_center(), 18.0, icon_mod)

	# Active Buffs: Pixel Slot Frame + Radial Countdown + Real Buff Sprite Icon
	var buff_x := slot_x + float(max_dodges) * (slot_w + 7.0) + 18.0
	var buff_y := slot_y + slot_h * 0.5
	var active_buffs: Array[Dictionary] = []
	if player.speed_boost_timer > 0.0:
		active_buffs.append({"icon": &"speed_wing", "frac": clampf(player.speed_boost_timer / PlayerController.REWARD_SPEED_BOOST_SEC, 0.0, 1.0), "col": AMBER})
	if CombatDirector.is_reward_bullet_time_active():
		active_buffs.append({"icon": &"hourglass", "frac": clampf(CombatDirector.get_reward_bullet_time_remaining() / CombatDirector.REWARD_BULLET_TIME_DURATION, 0.0, 1.0), "col": CYAN})
	if player.iron_armor_timer > 0.0:
		active_buffs.append({"icon": &"item_boss_warden_bell", "frac": clampf(player.iron_armor_timer / 6.0, 0.0, 1.0), "col": Color("ffa65c")})
	if player.whetstone_buff_timer > 0.0:
		active_buffs.append({"icon": &"item_whetstone_oil", "frac": clampf(player.whetstone_buff_timer / 10.0, 0.0, 1.0), "col": Color("ff6e42")})
	if player.wind_incense_timer > 0.0:
		active_buffs.append({"icon": &"item_wind_incense", "frac": clampf(player.wind_incense_timer / 8.0, 0.0, 1.0), "col": CYAN})
	for bi in range(active_buffs.size()):
		var b: Dictionary = active_buffs[bi]
		var bc := Vector2(buff_x + float(bi) * 32.0, buff_y)
		var bcol: Color = b["col"]
		var b_rect := Rect2(bc.x - 13.0, bc.y - 13.0, 26.0, 26.0)
		UiAssets.draw_frame_tex(self, &"slot_dark", b_rect, Color(0.95, 0.95, 1.0, 0.94))
		var sweep_h := 20.0 * float(b["frac"])
		UiAssets.draw_frame_tex(self, &"bar_fill_white", Rect2(bc.x - 10.0, bc.y + 10.0 - sweep_h, 20.0, sweep_h), Color(bcol.r, bcol.g, bcol.b, 0.28))
		UiAssets.draw_icon(self, b["icon"], bc, 18.0, Color.WHITE)
		UiAssets.draw_frame_tex(self, &"select_round", b_rect.grow(1.0), bcol)

	# Chapter 1 Compact Stage Progress (Lantern Icon + Pixel Pip Track + Skill Point Tome Badge)
	ProgressionManager.ensure_loaded()
	if arena_ref != null and arena_ref.chapter_active:
		if arena_ref.trial_active:
			var tdef := TrialLibrary.get_trial(arena_ref.current_trial_id)
			var title_col := GOLD if tdef.is_empty() else Color(tdef.get("accent", GOLD))
			UiAssets.draw_icon(self, &"scroll", Vector2(112.0, 100.0), 18.0, Color.WHITE)
			_glyph(Vector2(128.0, 105.0), "临帖 · %s" % String(tdef.get("title", "")), 15, title_col, HORIZONTAL_ALIGNMENT_LEFT, _body)
			_glyph(Vector2(128.0, 123.0), "单房试炼 · 墨卷与帖印不入数值", 11, Color("b9c8d9"), HORIZONTAL_ALIGNMENT_LEFT, _body)
	if arena_ref != null and arena_ref.chapter_active and not arena_ref.trial_active:
		var total_stages := maxi(1, arena_ref.chapter_rooms.size())
		var cur_stage := arena_ref.chapter_room_index
		var py := 100.0
		UiAssets.draw_icon(self, &"torii", Vector2(112.0, py), 18.0, Color.WHITE)
		var pip_x := 128.0
		for si in range(total_stages):
			var is_boss := si in [4, 9, 14]
			var px := pip_x + float(si) * 11.5
			if is_boss:
				var b_mod := CRIMSON if si == cur_stage else (GOLD if si < cur_stage else Color(0.45, 0.35, 0.42, 0.72))
				UiAssets.draw_icon(self, &"star", Vector2(px, py), 14.0 if si == cur_stage else 11.0, b_mod)
			else:
				var s_mod := CYAN if si == cur_stage else (GOLD if si < cur_stage else Color(0.35, 0.42, 0.55, 0.70))
				var pr := Rect2(px - 3.5, py - 3.5, 7.0, 7.0) if si == cur_stage else Rect2(px - 2.5, py - 2.5, 5.0, 5.0)
				UiAssets.draw_frame_tex(self, &"slot_light", pr, s_mod)
		if ProgressionManager.skill_points > 0:
			var pulse := 0.78 + 0.22 * sin(t_now * 7.5)
			var sp_c := Vector2(pip_x + float(total_stages) * 11.5 + 16.0, py)
			UiAssets.draw_icon(self, &"tree", sp_c, 20.0, Color(1.0, 0.94, 0.56, pulse))
			_glyph(sp_c + Vector2(13.0, 5.0), "+%d" % ProgressionManager.skill_points, 12, AMBER, HORIZONTAL_ALIGNMENT_LEFT, _numbers)


func _draw_skill_slots(pad: bool) -> void:
	ProgressionManager.ensure_loaded()
	var cur_mid: StringName = player.current_move.move_id if player.current_move != null else &""
	var t_now := Time.get_ticks_msec() * 0.001

	# Slot 0 (I / LB): Pixel Slot Frame + Real Item Icon + Charges + Keycap Sprite
	var item_id := ProgressionManager.equipped_item_id
	var item_meta := ProgressionManager.get_item_meta(item_id)
	var item_col: Color = item_meta.get("color", JADE)
	var charges := ProgressionManager.get_item_charges(item_id)
	var max_charges := maxi(1, int(item_meta.get("max_charges", 3)))
	var item_ready := player.skill_i_cd <= 0.0 and charges > 0
	var i_card := Rect2(372.0, 24.0, 58.0, 58.0)
	UiAssets.draw_nine_slice(self, &"slot_dark", i_card, 6.0, Color(0.95, 0.95, 1.0, 0.96))
	if charges > 0 and player.skill_i_cd > 0.0:
		var cd_frac := clampf(player.skill_i_cd / maxf(0.1, player.skill_i_max_cd), 0.0, 1.0)
		UiAssets.draw_frame_tex(self, &"bar_fill_dark", Rect2(i_card.position.x + 4.0, i_card.position.y + 4.0, i_card.size.x - 8.0, (i_card.size.y - 8.0) * cd_frac), Color(0.05, 0.06, 0.10, 0.78))
	elif item_ready:
		UiAssets.draw_frame_tex(self, &"bar_fill_white", i_card.grow(-5.0), Color(item_col.r, item_col.g, item_col.b, 0.16))
	UiAssets.draw_icon(self, item_id, i_card.get_center() + Vector2(0.0, -3.0), 34.0, Color.WHITE if charges > 0 else Color(0.55, 0.58, 0.65, 0.55))
	UiAssets.draw_frame_tex(self, &"select_bracket", i_card.grow(1.0), Color(item_col.r, item_col.g, item_col.b, 0.92 if item_ready else 0.34))

	# Category corner badge
	var cat: StringName = item_meta.get("category", &"core")
	if cat == &"boss":
		UiAssets.draw_icon(self, &"star", Vector2(i_card.end.x - 9.0, i_card.position.y + 9.0), 14.0, CRIMSON)
	elif cat == &"drop":
		UiAssets.draw_icon(self, &"star", Vector2(i_card.end.x - 9.0, i_card.position.y + 9.0), 12.0, AMBER)

	# Pixel Keycap Badge (I / LB)
	var i_key_lbl := "LB" if pad else SettingsManager.get_action_key_label(&"skill_i")
	var i_cap_w := maxf(22.0, _title.get_string_size(i_key_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10.0)
	var i_cap := Rect2(i_card.position.x - 5.0, i_card.position.y - 5.0, i_cap_w, 18.0)
	UiAssets.draw_nine_slice(self, &"button_key", i_cap, 4.0, Color(0.28, 0.34, 0.48, 0.98))
	_glyph(Vector2(i_cap.get_center().x, i_cap.position.y + 13.0), i_key_lbl, 11, item_col if item_ready else MUTED, HORIZONTAL_ALIGNMENT_CENTER, _title)

	# Charge pips along bottom of I card (pixel squares)
	var pip_count := maxi(charges, mini(max_charges, 4))
	var pip_span := float(pip_count - 1) * 9.0
	for pi in range(pip_count):
		var px := i_card.get_center().x - pip_span * 0.5 + float(pi) * 9.0
		var py := i_card.end.y - 7.0
		var p_col := item_col if pi < charges else Color(0.22, 0.28, 0.38, 0.85)
		UiAssets.draw_frame_tex(self, &"slot_light", Rect2(px - 3.0, py - 3.0, 6.0, 6.0), p_col)

	# Slot 1 (O / RB): Boss Ultimate Pixel Slot + Liquid Resolve Gauge + Refresh Flash
	var ult_id := ProgressionManager.equipped_ultimate_id
	var ult_meta := ProgressionManager.get_ultimate_meta(ult_id)
	var ult_col: Color = ult_meta.get("color", CRIMSON)
	var gauge_frac := clampf(player.ultimate_gauge / 100.0, 0.0, 1.0)
	var ult_ready := player.ultimate_gauge >= 100.0 and player.skill_o_cd <= 0.0
	var ult_active := cur_mid == ult_id
	var ult_flash := clampf(player.ult_refresh_flash_timer / 0.95, 0.0, 1.0)
	var o_card := Rect2(442.0, 24.0, 58.0, 58.0)
	UiAssets.draw_nine_slice(self, &"slot_dark", o_card, 6.0, Color(1.0, 0.92, 0.64) if ult_flash > 0.15 else Color(0.95, 0.95, 1.0, 0.96))
	var fill_h := (o_card.size.y - 8.0) * gauge_frac
	UiAssets.draw_frame_tex(
		self, &"bar_fill_white",
		Rect2(o_card.position.x + 4.0, o_card.end.y - 4.0 - fill_h, o_card.size.x - 8.0, fill_h),
		Color(ult_col.r, ult_col.g, ult_col.b, 0.38 if ult_ready else 0.22)
	)
	var ult_icon_mod := Color(1.0, 0.56, 0.64) if ult_id == &"ult_boss_swordmaster" else Color.WHITE
	if not ult_ready:
		ult_icon_mod = Color(ult_icon_mod.r * 0.72, ult_icon_mod.g * 0.72, ult_icon_mod.b * 0.78, 0.72)
	UiAssets.draw_icon(self, ult_id, o_card.get_center(), 36.0, ult_icon_mod)
	if ult_flash > 0.05:
		UiAssets.draw_frame_tex(self, &"select_bracket", o_card.grow(5.0 * ult_flash), Color(AMBER.r, AMBER.g, AMBER.b, ult_flash))
	elif ult_ready or ult_active:
		var upulse := 0.62 + 0.38 * sin(t_now * 9.0)
		UiAssets.draw_frame_tex(self, &"select_bracket", o_card.grow(2.5), Color(ult_col.r, ult_col.g, ult_col.b, upulse))
	else:
		UiAssets.draw_frame_tex(self, &"select_bracket", o_card.grow(1.0), Color(ult_col.r, ult_col.g, ult_col.b, 0.38))

	var o_key_lbl := "RB" if pad else SettingsManager.get_action_key_label(&"skill_o")
	var o_cap_w := maxf(22.0, _title.get_string_size(o_key_lbl, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x + 10.0)
	var o_cap := Rect2(o_card.position.x - 5.0, o_card.position.y - 5.0, o_cap_w, 18.0)
	UiAssets.draw_nine_slice(self, &"button_key", o_cap, 4.0, Color(0.28, 0.34, 0.48, 0.98))
	_glyph(Vector2(o_cap.get_center().x, o_cap.position.y + 13.0), o_key_lbl, 11, AMBER if ult_flash > 0.2 else (ult_col if ult_ready else MUTED), HORIZONTAL_ALIGNMENT_CENTER, _title)

	# Mini Stocked Item Belt beside O card + [Q] Cycle Pixel Button
	var belt := ProgressionManager.get_belt_items()
	var bx := 512.0
	var by := 26.0
	for bi_i in range(mini(belt.size(), 6)):
		var bid: StringName = belt[bi_i]
		var b_meta := ProgressionManager.get_item_meta(bid)
		var b_col: Color = b_meta.get("color", CYAN)
		var b_ch := ProgressionManager.get_item_charges(bid)
		var b_sel := bid == item_id
		var chip := Rect2(bx, by, 28.0, 28.0)
		UiAssets.draw_frame_tex(self, &"slot_dark", chip, Color.WHITE if b_sel else Color(0.75, 0.80, 0.88, 0.86))
		UiAssets.draw_icon(self, bid, chip.get_center() + Vector2(0.0, -1.0), 20.0, Color.WHITE if b_ch > 0 else Color(0.55, 0.58, 0.65, 0.45))
		if b_sel:
			UiAssets.draw_frame_tex(self, &"select_bracket", chip.grow(1.0), b_col)
		var shown_dots := mini(b_ch, 3)
		for di in range(shown_dots):
			UiAssets.draw_frame_tex(self, &"bar_fill_white", Rect2(bx + 6.0 + float(di) * 6.0, by + 23.0, 4.0, 3.0), b_col)
		bx += 31.0
	var q_rect := Rect2(bx, by + 3.0, 22.0, 22.0)
	UiAssets.draw_frame_tex(self, &"button_key", q_rect, Color(0.32, 0.38, 0.52, 0.94))
	UiAssets.draw_icon(self, &"cycle", q_rect.get_center(), 15.0, GOLD)

	# Compact BGM Harp Badge + Active Tier-4 Capstone Keystone Badges
	var next_badge_x := 513.0
	if bgm_player != null and bgm_player.current_track_id != &"":
		var mc := Vector2(525.0, 72.0)
		var muted_now := bgm_player.is_muted
		var m_rect := Rect2(mc.x - 12.0, mc.y - 12.0, 24.0, 24.0)
		UiAssets.draw_frame_tex(self, &"slot_dark", m_rect, Color(0.78, 0.80, 0.86, 0.88))
		UiAssets.draw_icon(self, &"music", mc, 17.0, MUTED if muted_now else GOLD)
		if muted_now:
			UiAssets.draw_frame_tex(self, &"ui_cross", Rect2(mc.x - 7.0, mc.y - 7.0, 14.0, 14.0), CRIMSON)
		next_badge_x = 545.0
	var active_keys := ProgressionManager.get_active_keystones()
	for ki in range(active_keys.size()):
		var kid: StringName = active_keys[ki]
		var k_rect := Rect2(next_badge_x + float(ki) * 28.0, 60.0, 24.0, 24.0)
		UiAssets.draw_frame_tex(self, &"slot_dark", k_rect, Color(1.0, 0.94, 0.78, 0.96))
		UiAssets.draw_icon(self, kid, k_rect.get_center(), 17.0, Color.WHITE)
		UiAssets.draw_frame_tex(self, &"select_round", k_rect.grow(1.0), AMBER)


func _draw_duel(y_off: float = 0.0) -> void:
	var right := size.x - 36.0
	var width := minf(430.0, size.x - 790.0)
	var left := right - width
	var tint: Color = ChapterBoss.COLORS[boss.kind]
	var hp := clampf(float(boss.runtime.hp) / maxi(1, boss.runtime.max_hp), 0.0, 1.0)
	var poise := clampf(float(boss.runtime.poise) / maxi(1, boss.runtime.max_poise), 0.0, 1.0)

	# Winged BDragon Boss Crest Frame + Boss Signature Sprite Icon
	var crest_rect := Rect2(right - 74.0, 18.0 + y_off, 74.0, 30.0)
	UiAssets.draw_frame_tex(self, &"boss_crest_frame", crest_rect, tint.lightened(0.25))
	var boss_icon: StringName = &"ult_boss_warden"
	if boss.kind == ChapterBoss.Kind.KITE:
		boss_icon = &"ult_boss_kite"
	elif boss.kind == ChapterBoss.Kind.SWORDMASTER:
		boss_icon = &"ult_boss_swordmaster"
	var b_icon_mod := Color(1.0, 0.56, 0.64) if boss.kind == ChapterBoss.Kind.SWORDMASTER else Color.WHITE
	UiAssets.draw_icon(self, boss_icon, crest_rect.get_center(), 24.0, b_icon_mod)

	# Phase / Enrage / Boss Rush Escalation Stars (real sprite icons!)
	var phase_total := 2 if boss.kind == ChapterBoss.Kind.SWORDMASTER else 1
	for pi in range(phase_total):
		var pc := Vector2(left + 10.0 + float(pi) * 18.0, 36.0 + y_off)
		var active_p := (boss.phase >= pi + 1)
		UiAssets.draw_icon(self, &"star", pc, 15.0, tint if active_p else Color(0.28, 0.32, 0.42, 0.70))
	if boss.is_enraged():
		UiAssets.draw_icon(self, &"flame", Vector2(left + 12.0 + float(phase_total) * 18.0 + 4.0, 35.0 + y_off), 19.0, Color.WHITE)
	if boss.rush_tier >= 0:
		var tier_stars := boss.rush_tier + 1
		for si in range(tier_stars):
			UiAssets.draw_icon(self, &"star", Vector2(right - 88.0 - float(si) * 18.0, 35.0 + y_off), 17.0, AMBER)

	# Angled Chamfered Pixel Boss HP Bar + Pixel Poise Bar
	UiAssets.draw_pixel_bar(
		self, &"boss_bar_frame", &"boss_bar_fill_red",
		Rect2(left, 48.0 + y_off, width, 24.0), hp,
		tint.lightened(0.18), Color.WHITE
	)
	UiAssets.draw_pixel_bar(
		self, &"bar_gold", &"bar_fill_gold",
		Rect2(left + 8.0, 72.0 + y_off, width - 16.0, 9.0), poise,
		Color(0.95, 0.85, 0.65), Color.WHITE
	)

	# Boss Live Attack Telegraph Name Banner & Active Minion Counter
	var state_c := Vector2(right - 16.0, 98.0 + y_off)
	if boss.state in [EnemyController.State.ATTACK_TELEGRAPH, EnemyController.State.ATTACK_ACTIVE]:
		var w_idx := clampi(int(boss.move), 0, ChapterBoss.WARNINGS.size() - 1)
		var warn_txt := String(ChapterBoss.WARNINGS[w_idx])
		var tw := _title.get_string_size(warn_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		var pill_w := maxf(164.0, tw + 40.0)
		var pill_r := Rect2(right - pill_w, 85.0 + y_off, pill_w, 26.0)
		var pulse_a := 0.72 + 0.28 * sin(Time.get_ticks_msec() * 0.016)
		UiAssets.draw_nine_slice(self, &"panel_dark", pill_r, 5.0, Color(0.24, 0.08, 0.14, 0.94))
		UiAssets.draw_nine_slice(self, &"select_bracket", pill_r.grow(1.0), 5.0, Color(tint.r, tint.g, tint.b, pulse_a))
		UiAssets.draw_icon(self, &"warn", Vector2(pill_r.position.x + 15.0, pill_r.get_center().y), 18.0, Color.WHITE)
		_glyph(Vector2(pill_r.position.x + 29.0, pill_r.position.y + 18.0), warn_txt, 13, Color(1.0, 0.94, 0.80), HORIZONTAL_ALIGNMENT_LEFT, _title)
	elif boss.runtime.poise_broken_frames > 0:
		UiAssets.draw_icon(self, &"poise_break", state_c, 22.0, CYAN)
	elif boss.is_enraged():
		UiAssets.draw_icon(self, &"flame", state_c, 20.0, Color.WHITE)

	if arena_ref != null and arena_ref.enemy_container != null:
		var minion_count := 0
		for ch: Node in arena_ref.enemy_container.get_children():
			if ch is EnemyController and (ch as EnemyController).is_boss_minion and (ch as EnemyController).state != EnemyController.State.DEAD:
				minion_count += 1
		if minion_count > 0:
			var m_pill := Rect2(left, 86.0 + y_off, 62.0, 24.0)
			UiAssets.draw_nine_slice(self, &"slot_dark", m_pill, 4.0, Color(0.95, 0.86, 0.86, 0.92))
			UiAssets.draw_icon(self, &"enemy_mob", Vector2(m_pill.position.x + 15.0, m_pill.get_center().y), 16.0, tint)
			_glyph(Vector2(m_pill.position.x + 28.0, m_pill.position.y + 17.0), "×%d" % minion_count, 13, Color(1.0, 0.95, 0.86), HORIZONTAL_ALIGNMENT_LEFT, _numbers)


func _draw_wave(y_off: float = 0.0) -> void:
	if arena_ref == null or arena_ref.enemy_container == null:
		return
	var right := size.x - 36.0
	var y := 46.0 + y_off
	var t_now := Time.get_ticks_msec() * 0.001

	var alive_icons: Array[StringName] = []
	var has_reward := false
	for ch: Node in arena_ref.enemy_container.get_children():
		if not (ch is EnemyController):
			continue
		var e := ch as EnemyController
		if e.state == EnemyController.State.DEAD or e.archetype == EnemyController.Archetype.TRAINING_DUMMY:
			continue
		if e.is_reward_bounty:
			has_reward = true
			alive_icons.append(&"bounty_crown")
			continue
		match e.archetype:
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

	if alive_icons.is_empty():
		if arena_ref.chapter_active and arena_ref.room_cleared:
			var shift := sin(t_now * 6.0) * 4.0
			UiAssets.draw_icon(self, &"advance", Vector2(right - 22.0 + shift, y), 26.0, JADE)
		else:
			UiAssets.draw_icon(self, &"light", Vector2(right - 18.0, y), 22.0, GOLD)
		return

	var x := right - 16.0
	var shown := mini(alive_icons.size(), 8)
	for i in range(shown - 1, -1, -1):
		var ik: StringName = alive_icons[i]
		var is_bounty := ik == &"bounty_crown"
		var is_big := ik in [&"bounty_crown", &"enemy_elite", &"enemy_heavy"]
		var box_sz := 28.0 if is_big else 24.0
		var col := AMBER if is_bounty else (CRIMSON if ik == &"enemy_elite" else (GOLD if ik == &"enemy_heavy" else (Color("b590ff") if ik == &"enemy_air" else (JADE if ik == &"enemy_bow" else Color("ff7670")))))
		var slot_r := Rect2(x - box_sz * 0.5, y - box_sz * 0.5, box_sz, box_sz)
		UiAssets.draw_frame_tex(self, &"slot_dark", slot_r, Color(1.0, 0.92, 0.62) if is_bounty else Color(0.88, 0.90, 0.96, 0.92))
		UiAssets.draw_icon(self, ik, Vector2(x, y), box_sz - 6.0, Color.WHITE)
		if is_bounty:
			var pulse := 0.72 + 0.28 * sin(t_now * 8.5)
			UiAssets.draw_frame_tex(self, &"select_bracket", slot_r.grow(2.0), Color(AMBER.r, AMBER.g, AMBER.b, pulse))
		else:
			UiAssets.draw_frame_tex(self, &"select_round", slot_r, Color(col.r, col.g, col.b, 0.72))
		x -= (box_sz + 6.0)

	# Wave progress pips beneath enemy radar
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
			var wcol := CYAN if wi == wave_cur else (GOLD if wi < wave_cur else Color(0.32, 0.38, 0.48, 0.75))
			UiAssets.draw_frame_tex(self, &"slot_light", Rect2(wx - 4.5, 72.0 + y_off, 9.0, 9.0), wcol)
	if has_reward:
		var pulse := 0.76 + 0.24 * sin(t_now * 8.0)
		UiAssets.draw_icon(self, &"star", Vector2(right - 14.0 - float(maxi(wave_tot, 1)) * 16.0 - 10.0, 76.0 + y_off), 16.0, Color(1.0, 0.92, 0.42, pulse))


func _draw_combo() -> void:
	var right := size.x - 38.0
	var y := 304.0 if CombatDirector.show_debug_hud else 196.0
	if CombatDirector.show_debug_hud and is_instance_valid(boss) and boss.state != EnemyController.State.DEAD:
		y += DEBUG_TOP_DY
	var rank := CombatDirector.get_combo_rank()
	var accent := _rank_color(rank)
	var stamp_rect := Rect2(right - 156.0, y - 58.0, 76.0, 76.0)
	UiAssets.draw_nine_slice(self, &"slot_dark", stamp_rect, 6.0, Color(0.92, 0.94, 1.0, 0.86))
	UiAssets.draw_frame_tex(self, &"select_round", stamp_rect.grow(2.0), Color(accent.r, accent.g, accent.b, 0.88))
	var rank_size := 42 if rank == "SS" else 52
	_glyph(Vector2(stamp_rect.get_center().x, y - 3.0), rank, int(rank_size + 8.0 * _punch), accent, HORIZONTAL_ALIGNMENT_CENTER, _numbers)
	_glyph(Vector2(right - 4.0, y - 4.0), str(CombatDirector.combo_count), 38, PAPER, HORIZONTAL_ALIGNMENT_RIGHT, _numbers)
	y += 14.0
	var decay := float(CombatDirector.combo_decay_frames) / maxi(1, CombatDirector.combo_decay_max_frames)
	UiAssets.draw_pixel_bar(self, &"bar_track", &"bar_fill_white", Rect2(right - 160.0, y + 6.0, 160.0, 10.0), decay, Color(0.85, 0.82, 0.78), accent)
	if CombatDirector.get_flow_cooldown_scale() > 1.01:
		UiAssets.draw_icon(self, &"flame", Vector2(right - 12.0, y + 28.0), 20.0, Color.WHITE)
		UiAssets.draw_icon(self, &"speed_wing", Vector2(right - 34.0, y + 28.0), 20.0, accent)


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


func _draw_fps_pill() -> void:
	var fps := int(round(Engine.get_frames_per_second()))
	var label := "%d FPS" % fps
	var w := maxf(76.0, _title.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 20.0)
	var pill_y := 234.0 if CombatDirector.show_debug_hud else 108.0
	if CombatDirector.show_debug_hud and is_instance_valid(boss) and boss.state != EnemyController.State.DEAD:
		pill_y += 140.0
	var pill := Rect2(size.x - 36.0 - w, pill_y, w, 24.0)
	UiAssets.draw_nine_slice(self, &"slot_dark", pill, 5.0, Color(0.84, 0.90, 0.98, 0.92))
	var col := JADE if fps >= 55 else (GOLD if fps >= 30 else CRIMSON)
	_glyph(Vector2(pill.get_center().x, pill.position.y + 16.5), label, 12, col, HORIZONTAL_ALIGNMENT_CENTER, _title)


func _draw_controls(pad: bool) -> void:
	_fade(size.y - 84.0, 84.0, Color("060c1b00"), Color("060c1bf0"))
	var y := size.y - 30.0
	var x := 28.0
	var controls: Array = GAMEPAD_ICONS
	if not pad:
		var left_cap := SettingsManager.get_action_key_label(&"move_left")
		var right_cap := SettingsManager.get_action_key_label(&"move_right")
		var move_cap := "WASD" if (left_cap == "A" and right_cap == "D") else ("WS/" + left_cap + right_cap)
		controls = [
			[move_cap, &"move"],
			[SettingsManager.get_action_key_label(&"jump"), &"jump"],
			[SettingsManager.get_action_key_label(&"attack_light"), &"light"],
			[SettingsManager.get_action_key_label(&"attack_heavy"), &"heavy"],
			[SettingsManager.get_action_key_label(&"dash"), &"dash"],
			[SettingsManager.get_action_key_label(&"skill_i"), &"item"],
			[SettingsManager.get_action_key_label(&"cycle_item"), &"cycle"],
			[SettingsManager.get_action_key_label(&"skill_o"), &"ult"],
		]
	for item: Array in controls:
		x += _icon_key_hint(x, y, item, false)
	x = size.x - 28.0
	var shortcuts := PAD_SHORTCUT_ICONS if pad else SHORTCUT_ICONS
	for i in range(shortcuts.size() - 1, -1, -1):
		x -= _icon_key_hint(x, y, shortcuts[i], true)


func _icon_key_hint(x: float, y: float, item: Array, right: bool) -> float:
	var key_str: String = item[0]
	var icon_kind: StringName = item[1]
	var key_w := maxf(26.0, _title.get_string_size(key_str, HORIZONTAL_ALIGNMENT_LEFT, -1, 12).x + 14.0)
	var icon_box := 22.0
	var total_w := key_w + 4.0 + icon_box
	if right:
		x -= total_w
	var k_rect := Rect2(x, y - 13.0, key_w, 26.0)
	UiAssets.draw_nine_slice(self, &"button_key", k_rect, 5.0, Color(0.36, 0.32, 0.26, 0.95) if right else Color(0.24, 0.30, 0.44, 0.94))
	_glyph(Vector2(x + key_w * 0.5, y + 4.5), key_str, 12, GOLD if right else PAPER, HORIZONTAL_ALIGNMENT_CENTER, _title)
	var ic := Vector2(x + key_w + 4.0 + icon_box * 0.5, y)
	UiAssets.draw_icon(self, icon_kind, ic, 20.0, Color.WHITE)
	return total_w + 12.0


func _draw_defeat_icon_overlay() -> void:
	draw_rect(Rect2(Vector2.ZERO, size), Color("08091894"))
	var c := size * Vector2(0.5, 0.45)
	var main_r := Rect2(c.x - 46.0, c.y - 46.0, 92.0, 92.0)
	UiAssets.draw_nine_slice(self, &"slot_dark", main_r, 8.0, Color(0.85, 0.32, 0.36, 0.95))
	UiAssets.draw_frame_tex(self, &"select_bracket", main_r.grow(3.0), CRIMSON)
	UiAssets.draw_icon(self, &"broken_blade", c, 54.0, Color.WHITE)
	var rc := c + Vector2(0.0, 74.0)
	var rr := Rect2(rc.x - 20.0, rc.y - 20.0, 40.0, 40.0)
	UiAssets.draw_frame_tex(self, &"button_key", rr, Color(0.32, 0.36, 0.48, 0.96))
	UiAssets.draw_icon(self, &"reset", rc, 24.0, GOLD)


## --- Wave 11 / R4 演武工坊 panel (drawn only in a fighting wave-1 battle) --

const WORKSHOP_MODE_LABELS: Array[String] = ["不死", "无限韧性", "固定韧性 80", "破韧回满"]
const WORKSHOP_STAND_LABELS: Array[String] = ["近 96px", "中 192px", "高台 L1"]
const WORKSHOP_ROW_H := 27.0


func workshop_panel_rect() -> Rect2:
	return Rect2(26.0, 118.0, 360.0, 472.0)


func _workshop_rows_top() -> float:
	return workshop_panel_rect().position.y + 256.0


func workshop_row_rect(row: int) -> Rect2:
	var panel := workshop_panel_rect()
	return Rect2(panel.position.x + 10.0, _workshop_rows_top() + float(row) * WORKSHOP_ROW_H, panel.size.x - 20.0, WORKSHOP_ROW_H - 2.0)


func workshop_click(pos: Vector2, is_right: bool) -> void:
	if arena_ref == null or arena_ref.session == null or not arena_ref.session.workshop_panel_open:
		return
	var ses := arena_ref.session
	var row := -1
	for r in range(ArenaSession.WORKSHOP_ROW_COUNT):
		if workshop_row_rect(r).has_point(pos):
			row = r
			break
	if row < 0:
		return
	if ses.workshop_selected_row != row:
		ses.workshop_select_row(row)
	elif row >= 4:
		ses.workshop_activate_row(row)
	elif is_right:
		ses.workshop_cycle(-1)
	else:
		ses.workshop_cycle(1)


func _draw_workshop() -> void:
	if arena_ref == null or arena_ref.session == null:
		return
	var ses := arena_ref.session
	if not ses.workshop_panel_open or ses.training_stats == null:
		return
	var stats := ses.training_stats
	var panel := workshop_panel_rect()
	UiAssets.draw_nine_slice(self, &"panel_dark", panel, 7.0, Color(0.92, 0.94, 1.0, 0.96))
	UiAssets.draw_frame_tex(self, &"banner_flat", Rect2(panel.position.x + 10.0, panel.position.y + 6.0, panel.size.x - 20.0, 28.0), Color(0.30, 0.36, 0.24, 0.95))
	UiAssets.draw_icon(self, &"guide", Vector2(panel.position.x + 28.0, panel.position.y + 20.0), 20.0, Color.WHITE)
	_glyph(Vector2(panel.position.x + 48.0, panel.position.y + 25.0), "演武工坊 · 木桩练习", 16, PAPER, HORIZONTAL_ALIGNMENT_LEFT, _title)
	var x := panel.position.x + 18.0
	var y := panel.position.y + 52.0
	var now_frame: int = CombatDirector.physics_frame
	_glyph(Vector2(x, y), "近10秒 DPS %d" % stats.recent_dps(now_frame), 15, AMBER, HORIZONTAL_ALIGNMENT_LEFT, _numbers)
	_glyph(Vector2(x + 170.0, y), "整局 %d" % stats.session_dps(ses.menu.elapsed), 12, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _numbers)
	y += 20.0
	_glyph(Vector2(x, y), "最高连段 %d · 总命中 %d · 总伤 %d" % [stats.max_combo, stats.total_hits, stats.total_damage], 13, PAPER, HORIZONTAL_ALIGNMENT_LEFT, _body)
	y += 20.0
	var break_text: String = ""
	if ses.workshop_dummy_mode == 0:
		break_text = "破韧：不死模式（无韧性条）"
	elif stats.poise_break_count <= 0:
		break_text = "破韧：暂无记录"
	else:
		break_text = "破韧：最近 %df · 最佳 %df · 共 %d 次" % [stats.last_break_frames, stats.best_break_frames, stats.poise_break_count]
	_glyph(Vector2(x, y), break_text, 13, CYAN, HORIZONTAL_ALIGNMENT_LEFT, _body)
	y += 24.0
	_glyph(Vector2(x, y), "每招命中（Top 5）", 13, JADE, HORIZONTAL_ALIGNMENT_LEFT, _body)
	y += 19.0
	var rows: Array = stats.top_moves(5)
	if rows.is_empty():
		_glyph(Vector2(x, y), "（暂无命中）", 12, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body)
		y += 18.0
	else:
		for row_raw: Variant in rows:
			var row: Array = row_raw
			var line: String = "%s ×%d · %d伤" % [String(row[0]), int(row[1]), int(row[2])]
			_glyph(Vector2(x, y), line, 12, PAPER, HORIZONTAL_ALIGNMENT_LEFT, _body)
			y += 18.0
	while y < panel.position.y + 236.0:
		y += 18.0
	_glyph(Vector2(x, y), "最近输入", 13, JADE, HORIZONTAL_ALIGNMENT_LEFT, _body)
	y += 18.0
	_glyph(Vector2(x, y), stats.recent_inputs_text(), 12, Color("ffd9a0"), HORIZONTAL_ALIGNMENT_LEFT, _body)
	var slowmo_tier: float = CombatDirector.PRACTICE_SCALES[clampi(ses.workshop_slowmo_index, 0, CombatDirector.PRACTICE_SCALES.size() - 1)]
	var slowmo_text: String = "%.2f×" % slowmo_tier
	if CombatDirector.is_practice_slowmo_active():
		slowmo_text += " 生效"
	var row_labels: Array[String] = [
		"韧性模式  ‹ %s ›" % WORKSHOP_MODE_LABELS[clampi(ses.workshop_dummy_mode, 0, 3)],
		"假人站位  ‹ %s ›" % WORKSHOP_STAND_LABELS[clampi(ses.workshop_stand, 0, 2)],
		"慢放节奏  ‹ %s ›" % slowmo_text,
		"锁定朝向  ‹ %s ›" % ("开" if ses.workshop_lock_facing else "关"),
		"[重置假人]  Enter",
		"[清空统计]  Enter",
	]
	for r in range(row_labels.size()):
		var rect := workshop_row_rect(r)
		if r == ses.workshop_selected_row:
			UiAssets.draw_frame_tex(self, &"bar_fill_white", rect, Color(0.18, 0.56, 0.68, 0.55))
			UiAssets.draw_frame_tex(self, &"select_bracket", rect.grow(1.0), Color(0.88, 0.94, 1.0, 0.9))
		var col: Color = CYAN if r == ses.workshop_selected_row else PAPER
		_glyph(Vector2(rect.position.x + 10.0, rect.get_center().y + 5.0), row_labels[r], 14, col, HORIZONTAL_ALIGNMENT_LEFT, _body)
	var foot_y := panel.position.y + panel.size.y - 14.0
	_glyph(Vector2(panel.position.x + 18.0, foot_y), "↑↓ 选择 · ←→ 切换 · Enter 执行 · G 关闭", 11, MUTED, HORIZONTAL_ALIGNMENT_LEFT, _body)


func _guide_kb_text(template: String) -> String:
	return template.replace("{L}", SettingsManager.get_action_key_label(&"attack_light")).replace("{H}", SettingsManager.get_action_key_label(&"attack_heavy")).replace("{D}", SettingsManager.get_action_key_label(&"dash")).replace("{Jmp}", SettingsManager.get_action_key_label(&"jump"))


func _draw_guide(pad: bool) -> void:
	var panel := Rect2(26.0, 118.0, 314.0, 344.0)
	UiAssets.draw_nine_slice(self, &"panel_dark", panel, 7.0, Color(0.92, 0.94, 1.0, 0.96))
	UiAssets.draw_frame_tex(self, &"banner_flat", Rect2(36.0, 124.0, 294.0, 28.0), Color(0.38, 0.32, 0.24, 0.95))
	UiAssets.draw_icon(self, &"guide", Vector2(54.0, 138.0), 20.0, Color.WHITE)
	var move_id: StringName = player.current_move.move_id if player.current_move != null else &""
	var chasing := player.state == PlayerController.State.JUMP_RISE and not player.runtime.is_grounded
	for i in range(GUIDE.size()):
		var row: Dictionary = GUIDE[i]
		var active: bool = move_id in row.moves or (chasing and &"__jump_chase" in row.moves)
		var ry := 174.0 + 23.0 * float(i)
		if active:
			UiAssets.draw_frame_tex(self, &"bar_fill_white", Rect2(34.0, ry - 11.0, 298.0, 21.0), Color(0.18, 0.56, 0.68, 0.72))
		UiAssets.draw_icon(self, row.icon, Vector2(52.0, ry - 1.0), 17.0, Color.WHITE if active else Color(0.92, 0.88, 0.80, 0.90))
		var row_txt: String = row.pad if pad else _guide_kb_text(String(row.kb))
		var row_px := 13
		if _title.get_string_size(row_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, row_px).x > 250.0:
			row_px = 11
		_glyph(Vector2(74.0, ry + 4.0), row_txt, row_px, CYAN if active else PAPER, HORIZONTAL_ALIGNMENT_LEFT, _title)
