class_name UiAssets
extends RefCounted

## Unified Pixel-Art UI Asset Registry & 9-Slice Drawing Helpers.
## Replaces all hand-drawn vector UI shapes with real free pixel-art assets:
## - Shikashi's Fantasy Icons Pack v2 (CC BY 4.0, Matt Firth / shikashipx & game-icons.net)
## - Pixel Art Icon Pack - RPG (Free, Cainos)
## - Complete UI Essential Pack Free (CC BY 4.0, Crusenho)
## - Basic Pixel Health bar and Scroll bar (Free non-commercial, BDragon1727)

const ICON_DIR := "res://assets/ui/icons/"
const FRAME_DIR := "res://assets/ui/frames/"

const ICON_FILES: Dictionary = {
	# 10 Tactical Items (I)
	&"item_tea_elixir": "item_tea_elixir.png",
	&"item_thunder_talisman": "item_thunder_talisman.png",
	&"item_wind_incense": "item_wind_incense.png",
	&"item_whetstone_oil": "item_whetstone_oil.png",
	&"item_lantern_bomb": "item_lantern_bomb.png",
	&"item_oil_gourd": "item_oil_gourd.png",
	&"item_paper_decoy": "item_paper_decoy.png",
	&"item_boss_warden_bell": "item_boss_warden_bell.png",
	&"item_boss_kite_plume": "item_boss_kite_plume.png",
	&"item_boss_crimson_seal": "item_boss_crimson_seal.png",
	# 4 Replaceable Boss Ultimates (O)
	&"ult_ronin_flash": "ult_ronin_flash.png",
	&"ult_boss_warden": "ult_boss_warden.png",
	&"ult_boss_kite": "ult_boss_kite.png",
	&"ult_boss_swordmaster": "ult_boss_swordmaster.png",
	# 4 Skill Tree Branches + 16 Martial Skill Tree Nodes (12 Techniques + 4 Tier-4 Keystones)
	&"branch_flurry": "branch_flurry.png",
	&"branch_breaker": "branch_breaker.png",
	&"branch_aerial": "branch_aerial.png",
	&"branch_shadow": "branch_shadow.png",
	&"node_flurry_1": "node_flurry_1.png",
	&"node_flurry_2": "node_flurry_2.png",
	&"node_flurry_3": "node_flurry_3.png",
	&"node_flurry_4": "exec.png",
	&"node_breaker_1": "node_breaker_1.png",
	&"node_breaker_2": "node_breaker_2.png",
	&"node_breaker_3": "node_breaker_3.png",
	&"node_breaker_4": "poise_break.png",
	&"node_aerial_1": "node_aerial_1.png",
	&"node_aerial_2": "node_aerial_2.png",
	&"node_aerial_3": "node_aerial_3.png",
	&"node_aerial_4": "speed_wing.png",
	&"node_shadow_1": "node_shadow_1.png",
	&"node_shadow_2": "node_shadow_2.png",
	&"node_shadow_3": "node_shadow_3.png",
	&"node_shadow_4": "clash.png",
	# Core HUD, Status, Radar, Controls & World-Space Icons
	&"heart": "heart.png",
	&"dash": "dash.png",
	&"speed_wing": "speed_wing.png",
	&"bolt": "speed_wing.png",
	&"hourglass": "hourglass.png",
	&"bounty_crown": "bounty_crown.png",
	&"reward_bell": "bounty_crown.png",
	&"ult_refresh": "ult_refresh.png",
	&"star": "star.png",
	&"flame": "flame.png",
	&"poise_break": "poise_break.png",
	&"shield": "shield.png",
	&"clash": "clash.png",
	&"exec": "exec.png",
	&"broken_blade": "broken_blade.png",
	&"music": "music.png",
	&"move": "move.png",
	&"jump": "jump.png",
	&"up_arrow": "jump.png",
	&"light": "light.png",
	&"heavy": "heavy.png",
	&"item": "item.png",
	&"cycle": "cycle.png",
	&"ult": "ult.png",
	&"tree": "tree.png",
	&"scroll": "scroll.png",
	&"guide": "scroll.png",
	&"reset": "reset.png",
	&"pause": "pause.png",
	&"torii": "torii.png",
	&"warn": "warn.png",
	&"advance": "advance.png",
	&"bounce": "bounce.png",
	&"enemy_mob": "enemy_mob.png",
	&"enemy_heavy": "enemy_heavy.png",
	&"enemy_elite": "enemy_elite.png",
	&"enemy_air": "enemy_air.png",
	&"enemy_bow": "enemy_bow.png",
}

const FRAME_FILES: Dictionary = {
	&"panel_dark": "panel_dark.png",
	&"panel_neutral": "panel_neutral.png",
	&"panel_scroll": "panel_scroll.png",
	&"slot_dark": "slot_dark.png",
	&"slot_light": "slot_light.png",
	&"slot_warm": "slot_warm.png",
	&"select_bracket": "select_bracket.png",
	&"select_round": "select_round.png",
	&"banner_scroll": "banner_scroll.png",
	&"banner_flat": "banner_flat.png",
	&"button_key": "button_key.png",
	&"bar_track": "bar_track.png",
	&"bar_gold": "bar_gold.png",
	&"bar_fill_red": "bar_fill_red.png",
	&"bar_fill_gold": "bar_fill_gold.png",
	&"bar_fill_white": "bar_fill_white.png",
	&"bar_fill_dark": "bar_fill_dark.png",
	&"ui_arrow": "ui_arrow.png",
	&"ui_check": "ui_check.png",
	&"ui_cross": "ui_cross.png",
	&"ui_menu": "ui_menu.png",
	&"hp_bar_frame": "hp_bar_frame.png",
	&"hp_bar_fill_red": "hp_bar_fill_red.png",
	&"hp_bar_fill_gold": "hp_bar_fill_gold.png",
	&"hp_bar_fill_cyan": "hp_bar_fill_cyan.png",
	&"boss_bar_frame": "boss_bar_frame.png",
	&"boss_bar_fill_red": "boss_bar_fill_red.png",
	&"boss_bar_fill_gold": "boss_bar_fill_gold.png",
	&"boss_crest_frame": "boss_crest_frame.png",
}

static var _icon_cache: Dictionary = {}
static var _frame_cache: Dictionary = {}


static func get_icon(id: StringName) -> Texture2D:
	if _icon_cache.has(id):
		return _icon_cache[id] as Texture2D
	var fname: String = String(ICON_FILES.get(id, ""))
	if fname.is_empty():
		return null
	var full_path := ICON_DIR + fname
	var tex: Texture2D = ResourceLoader.load(full_path) as Texture2D
	if tex != null:
		_icon_cache[id] = tex
	return tex


static func get_frame(id: StringName) -> Texture2D:
	if _frame_cache.has(id):
		return _frame_cache[id] as Texture2D
	var fname: String = String(FRAME_FILES.get(id, ""))
	if fname.is_empty():
		return null
	var full_path := FRAME_DIR + fname
	var tex: Texture2D = ResourceLoader.load(full_path) as Texture2D
	if tex != null:
		_frame_cache[id] = tex
	return tex


static func draw_icon(canvas: CanvasItem, id: StringName, center: Vector2, size_px: float, modulate: Color = Color.WHITE) -> void:
	var tex := get_icon(id)
	if tex == null:
		return
	var half := size_px * 0.5
	var dst := Rect2(roundf(center.x - half), roundf(center.y - half), roundf(size_px), roundf(size_px))
	canvas.draw_texture_rect(tex, dst, false, modulate)


static func draw_frame_tex(canvas: CanvasItem, id: StringName, rect: Rect2, modulate: Color = Color.WHITE) -> void:
	var tex := get_frame(id)
	if tex == null:
		return
	canvas.draw_texture_rect(tex, rect, false, modulate)


static func draw_nine_slice(canvas: CanvasItem, frame_id: StringName, rect: Rect2, border_px: float = 6.0, modulate: Color = Color.WHITE) -> void:
	var tex := get_frame(frame_id)
	if tex == null:
		return
	var ts := tex.get_size()
	var sm := minf(border_px, minf(ts.x * 0.35, ts.y * 0.35))
	var dm := minf(border_px * 1.5, minf(rect.size.x * 0.40, rect.size.y * 0.40))
	if rect.size.x <= dm * 2.0 + 1.0 or rect.size.y <= dm * 2.0 + 1.0:
		canvas.draw_texture_rect(tex, rect, false, modulate)
		return
	var sx: Array[float] = [0.0, sm, ts.x - sm, ts.x]
	var sy: Array[float] = [0.0, sm, ts.y - sm, ts.y]
	var dx: Array[float] = [rect.position.x, rect.position.x + dm, rect.end.x - dm, rect.end.x]
	var dy: Array[float] = [rect.position.y, rect.position.y + dm, rect.end.y - dm, rect.end.y]
	for ry in range(3):
		for rx in range(3):
			var d_rect := Rect2(dx[rx], dy[ry], dx[rx + 1] - dx[rx], dy[ry + 1] - dy[ry])
			var s_rect := Rect2(sx[rx], sy[ry], sx[rx + 1] - sx[rx], sy[ry + 1] - sy[ry])
			if d_rect.size.x > 0.1 and d_rect.size.y > 0.1 and s_rect.size.x > 0.1 and s_rect.size.y > 0.1:
				canvas.draw_texture_rect_region(tex, d_rect, s_rect, modulate)


static func draw_pixel_bar(
	canvas: CanvasItem,
	frame_id: StringName,
	fill_id: StringName,
	rect: Rect2,
	ratio: float,
	frame_mod: Color = Color.WHITE,
	fill_mod: Color = Color.WHITE,
	trail_id: StringName = &"",
	trail_ratio: float = 0.0,
	trail_mod: Color = Color.WHITE
) -> void:
	var f_tex := get_frame(frame_id)
	var fill_tex := get_frame(fill_id)
	if f_tex == null or fill_tex == null:
		return
	var bg_tex := get_frame(&"bar_fill_dark")
	if bg_tex != null:
		canvas.draw_texture_rect(bg_tex, rect.grow(-2.0), false, Color(0.18, 0.18, 0.26, 0.94))
	var fsz := fill_tex.get_size()
	var tr := clampf(trail_ratio, 0.0, 1.0)
	if trail_id != &"" and tr > 0.005:
		var t_tex := get_frame(trail_id)
		if t_tex != null:
			var tsz := t_tex.get_size()
			var dst_t := Rect2(rect.position.x, rect.position.y, rect.size.x * tr, rect.size.y)
			var src_t := Rect2(0.0, 0.0, tsz.x * tr, tsz.y)
			canvas.draw_texture_rect_region(t_tex, dst_t, src_t, trail_mod)
	var r := clampf(ratio, 0.0, 1.0)
	if r > 0.005:
		var dst_f := Rect2(rect.position.x, rect.position.y, rect.size.x * r, rect.size.y)
		var src_f := Rect2(0.0, 0.0, fsz.x * r, fsz.y)
		canvas.draw_texture_rect_region(fill_tex, dst_f, src_f, fill_mod)
	canvas.draw_texture_rect(f_tex, rect, false, frame_mod)


static func get_asset_audit() -> Dictionary:
	var missing: Array[String] = []
	var icons_ok := 0
	for k: StringName in ICON_FILES.keys():
		if get_icon(k) != null:
			icons_ok += 1
		else:
			missing.append("icon:" + String(k))
	var frames_ok := 0
	for k: StringName in FRAME_FILES.keys():
		if get_frame(k) != null:
			frames_ok += 1
		else:
			missing.append("frame:" + String(k))
	return {
		"icons_loaded": icons_ok,
		"icons_expected": ICON_FILES.size(),
		"frames_loaded": frames_ok,
		"frames_expected": FRAME_FILES.size(),
		"missing": missing,
	}
