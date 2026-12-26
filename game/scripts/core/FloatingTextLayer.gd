class_name FloatingTextLayer
extends Node2D

## World-space numeric damage popups & real pixel-art sprite icon combat callouts (zero hand-drawn icon vectors!).

class PopItem:
	extends RefCounted
	var text: String = ""
	var icon_kind: StringName = &""
	var pos: Vector2
	var vel: Vector2
	var color: Color
	var accent_color: Color = Color.WHITE
	var outline_color: Color
	var font_size: int = 18
	var icon_size: float = 26.0
	var age: float = 0.0
	var duration: float = 0.62
	var is_banner: bool = false


# Cap on simultaneous popups; oldest damage numbers are evicted first, icons last.
const MAX_ITEMS := 80

var _items: Array[PopItem] = []
var _font: Font
var _rng := RandomNumberGenerator.new()
var _callout_cooldowns: Dictionary = {}
var _stagger_sign: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = DepthPlane.TEXT_Z_INDEX
	texture_filter = TEXTURE_FILTER_NEAREST
	_rng.randomize()

	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Georgia", "Segoe UI", "Microsoft YaHei UI", "DejaVu Sans"])
	sf.font_weight = 700
	_font = sf

	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(_on_armor_clanged)
	CombatDirector.poise_broken.connect(_on_poise_broken)
	CombatDirector.wall_bounced.connect(_on_wall_bounced)
	CombatDirector.charge_ready.connect(_on_charge_ready)
	CombatDirector.counter_break_triggered.connect(_on_counter_break)
	CombatDirector.back_break_triggered.connect(_on_back_break)
	CombatDirector.whiff_back_exposed.connect(_on_whiff_back_exposed)
	CombatDirector.enemy_stepped.connect(_on_enemy_stepped)
	CombatDirector.blink_chased.connect(_on_blink_chased)
	CombatDirector.enemy_evaded.connect(_on_enemy_evaded)
	CombatDirector.anti_air_triggered.connect(_on_anti_air)
	CombatDirector.player_healed.connect(_on_player_healed)
	CombatDirector.bamboo_sprung.connect(_on_bamboo_sprung)
	CombatDirector.skill_casted.connect(_on_skill_casted)
	CombatDirector.item_used.connect(_on_item_used)
	CombatDirector.ultimate_casted.connect(_on_ultimate_casted)
	CombatDirector.level_up_achieved.connect(_on_level_up)
	CombatDirector.blade_clashed.connect(_on_blade_clashed)
	CombatDirector.projectile_deflected.connect(_on_projectile_deflected)
	CombatDirector.elite_executed.connect(_on_elite_executed)
	CombatDirector.reward_mob_defeated.connect(_on_reward_mob_defeated)
	CombatDirector.player_damaged.connect(_on_player_damaged)


func _on_hit_visual(world_pos: Vector2, damage: int, facing: int, kind: StringName) -> void:
	var jitter := Vector2(facing * _rng.randf_range(48.0, 68.0), _rng.randf_range(-36.0, -20.0))
	var base_vel := Vector2(float(facing) * _rng.randf_range(34.0, 74.0), -110.0)
	match kind:
		&"iaido_beam":
			spawn_text("%d!!" % damage, world_pos + jitter, base_vel * 1.2, Color(1.0, 0.92, 0.42), 28, 0.80)
		&"flash_counter":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(0.55, 0.98, 1.0), 26, 0.76)
			_spawn_unique_icon(&"speed_wing", world_pos + Vector2(0.0, -108.0), Vector2(0.0, -56.0), Color(0.50, 0.98, 1.0), 26.0, 0.72)
		&"flurry":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.1, Color(1.0, 0.76, 0.46), 22, 0.64)
		&"whirlwind":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.08, Color(0.58, 0.96, 1.0), 21, 0.64)
		&"slam":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(1.0, 0.48, 0.26), 26, 0.76)
		&"launcher":
			spawn_text("%d" % damage, world_pos + jitter, Vector2(float(facing) * 42.0, -135.0), Color(1.0, 0.80, 0.34), 23, 0.70)
			_spawn_unique_icon(&"jump", world_pos + Vector2(0.0, -104.0), Vector2(0.0, -78.0), Color(1.0, 0.90, 0.48), 22.0, 0.64)
		&"heavy":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.05, Color(1.0, 0.74, 0.34), 23, 0.66)
		_:
			spawn_text("%d" % damage, world_pos + jitter, base_vel, Color(0.94, 0.97, 1.0), 18, 0.56)


func _on_armor_clanged(_target: Node, world_pos: Vector2, damage: int) -> void:
	spawn_text("%d" % damage, world_pos + Vector2(0.0, -64.0), Vector2(_rng.randf_range(-34.0, 34.0), -82.0), Color(0.96, 0.82, 0.48), 16, 0.54)
	_spawn_unique_icon(&"shield", world_pos + Vector2(0.0, -88.0), Vector2(0.0, -48.0), Color(0.96, 0.86, 0.52), 20.0, 0.50)


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"poise_break", world_pos + Vector2(0.0, -98.0), Vector2(0.0, -72.0), Color(1.0, 0.90, 0.38), 30.0, 0.82)


func _on_wall_bounced(_target: Node, world_pos: Vector2, normal_x: float) -> void:
	_spawn_unique_icon(&"bounce", world_pos + Vector2(normal_x * 24.0, -72.0), Vector2(normal_x * 48.0, -68.0), Color(1.0, 0.84, 0.42), 22.0, 0.68)


func _on_charge_ready(_actor: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"speed_wing", world_pos + Vector2(0.0, -78.0), Vector2(0.0, -52.0), Color(1.0, 0.94, 0.44), 24.0, 0.66)


func _on_counter_break(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"clash", world_pos + Vector2(0.0, -102.0), Vector2(0.0, -74.0), Color(1.0, 0.46, 0.38), 28.0, 0.78)


func _on_back_break(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"poise_break", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -70.0), Color(1.0, 0.88, 0.36), 26.0, 0.74)


func _on_whiff_back_exposed(_enemy: Node, world_pos: Vector2) -> void:
	var now_ms := Time.get_ticks_msec()
	if _callout_cooldowns.has("whiff_back_exposed") and now_ms - int(_callout_cooldowns["whiff_back_exposed"]) < 150:
		return
	_callout_cooldowns["whiff_back_exposed"] = now_ms
	spawn_text("空振 · 破绽", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -70.0), Color(1.0, 0.88, 0.36), 18, 0.70)


func _on_enemy_stepped(_player: Node, _target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"jump", world_pos + Vector2(0.0, -68.0), Vector2(0.0, -72.0), Color(0.45, 0.96, 1.0), 24.0, 0.70)


func _on_blink_chased(_player: Node, _from_pos: Vector2, to_pos: Vector2) -> void:
	_spawn_unique_icon(&"dash", to_pos + Vector2(0.0, -110.0), Vector2(0.0, -56.0), Color(0.38, 0.96, 1.0), 22.0, 0.60)


func _on_enemy_evaded(_enemy: Node, from_pos: Vector2, _to_pos: Vector2) -> void:
	_spawn_unique_icon(&"dash", from_pos + Vector2(0.0, -138.0), Vector2(0.0, -48.0), Color(1.0, 0.42, 0.62), 22.0, 0.66)


func _on_anti_air(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"jump", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -76.0), Color(0.42, 0.96, 1.0), 26.0, 0.72)


func _on_player_damaged(player_node: Node, damage: int) -> void:
	if not (player_node is Node2D):
		return
	var base := (player_node as Node2D).global_position + Vector2(0.0, -96.0)
	spawn_text("-%d" % damage, base + Vector2(20.0, 0.0), Vector2(22.0, -88.0), Color(1.0, 0.24, 0.30), 24, 0.78)
	_spawn_unique_icon(&"warn", base + Vector2(-24.0, -4.0), Vector2(-12.0, -76.0), Color(1.0, 0.34, 0.36), 22.0, 0.68)


func _on_player_healed(amount: int, world_pos: Vector2) -> void:
	spawn_text("+%d" % amount, world_pos + Vector2(20.0, -92.0), Vector2(0.0, -62.0), Color(0.38, 0.96, 0.74), 20, 0.82)
	_spawn_unique_icon(&"heart", world_pos + Vector2(-14.0, -94.0), Vector2(0.0, -62.0), Color(0.55, 1.0, 0.78), 22.0, 0.82)


func _on_bamboo_sprung(_actor: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"jump", world_pos + Vector2(0.0, -74.0), Vector2(0.0, -76.0), Color(0.46, 0.96, 0.72), 24.0, 0.60)


func _on_skill_casted(_actor: Node, _slot: StringName, _skill_id: StringName, _is_synergy: bool) -> void:
	pass


func _on_item_used(actor: Node, item_id: StringName, _rem: int) -> void:
	if not (actor is Node2D):
		return
	var meta := ProgressionManager.get_item_meta(item_id)
	var col: Color = meta.get("color", Color("54f0a8"))
	_spawn_unique_icon(item_id, (actor as Node2D).global_position + Vector2(0.0, -118.0), Vector2(0.0, -56.0), col, 28.0, 0.74)


func _on_ultimate_casted(actor: Node, ult_id: StringName) -> void:
	if not (actor is Node2D):
		return
	var meta := ProgressionManager.get_ultimate_meta(ult_id)
	var col: Color = meta.get("color", Color("ff4d6d"))
	_spawn_unique_icon(ult_id, (actor as Node2D).global_position + Vector2(0.0, -128.0), Vector2(0.0, -56.0), col, 34.0, 0.90)


func _on_level_up(_new_level: int, _points: int) -> void:
	var arena := get_parent()
	if arena is CombatArena and (arena as CombatArena).player != null:
		var pos := (arena as CombatArena).player.global_position + Vector2(0.0, -138.0)
		_spawn_unique_icon(&"tree", pos, Vector2(0.0, -54.0), Color("ffe078"), 30.0, 1.0)


func _on_blade_clashed(_player: Node, _enemy: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"clash", world_pos + Vector2(0.0, -92.0), Vector2(0.0, -68.0), Color(1.0, 0.92, 0.42), 28.0, 0.82)


func _on_projectile_deflected(_player: Node, _proj: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"clash", world_pos + Vector2(0.0, -68.0), Vector2(0.0, -64.0), Color(0.36, 0.98, 1.0), 26.0, 0.76)


func _on_elite_executed(enemy: Node, world_pos: Vector2, _facing: int, is_elite: bool = true) -> void:
	if enemy is ChapterBoss:
		_spawn_unique_icon(&"poise_break", world_pos + Vector2(0.0, -116.0), Vector2(0.0, -56.0), Color(1.0, 0.76, 0.28), 34.0, 0.92)
		return
	_spawn_unique_icon(&"exec", world_pos + Vector2(0.0, -112.0), Vector2(0.0, -52.0), Color(1.0, 0.34, 0.34) if is_elite else Color(1.0, 0.80, 0.34), 34.0 if is_elite else 28.0, 0.94)


func _on_reward_mob_defeated(_enemy: Node, player_node: Node, world_pos: Vector2) -> void:
	# 4-icon golden-jade arc over player: Speed + Hourglass + Dash Refresh + O Ultimate Refresh!
	var base := (player_node as Node2D).global_position + Vector2(0.0, -118.0) if player_node is Node2D else world_pos + Vector2(0.0, -90.0)
	_spawn_icon_item(&"speed_wing", base + Vector2(-54.0, 6.0), Vector2(-30.0, -62.0), Color("ffd859"), 26.0, 1.0)
	_spawn_icon_item(&"hourglass", base + Vector2(-18.0, -8.0), Vector2(-10.0, -72.0), Color("68f0ff"), 26.0, 1.0)
	_spawn_icon_item(&"dash", base + Vector2(18.0, -8.0), Vector2(10.0, -72.0), Color("54f0a8"), 26.0, 1.0)
	_spawn_icon_item(&"ult_refresh", base + Vector2(54.0, 6.0), Vector2(30.0, -62.0), Color("ff617a"), 28.0, 1.05)


func _spawn_unique_icon(icon_kind: StringName, pos: Vector2, vel: Vector2, color: Color, size_px: float, duration: float) -> void:
	var now_ms := Time.get_ticks_msec()
	var key := String(icon_kind)
	if _callout_cooldowns.has(key) and now_ms - int(_callout_cooldowns[key]) < 150:
		return
	_callout_cooldowns[key] = now_ms
	_spawn_icon_item(icon_kind, pos, vel, color, size_px, duration)


func _enforce_item_cap() -> void:
	while _items.size() >= MAX_ITEMS:
		var evict_idx := -1
		for i in range(_items.size()):
			if _items[i].icon_kind == &"" and not _items[i].is_banner:
				evict_idx = i
				break
		if evict_idx < 0:
			evict_idx = 0
		_items.remove_at(evict_idx)


func _spawn_icon_item(icon_kind: StringName, pos: Vector2, vel: Vector2, color: Color, size_px: float, duration: float) -> void:
	_enforce_item_cap()
	var item := PopItem.new()
	item.icon_kind = icon_kind
	item.pos = pos
	item.vel = vel
	item.color = color
	item.outline_color = Color(0.03, 0.04, 0.08, 0.96)
	item.icon_size = size_px
	item.duration = duration
	item.is_banner = true
	_items.append(item)
	queue_redraw()


func spawn_text(text: String, pos: Vector2, vel: Vector2, color: Color, font_size: int, duration: float = 0.62, is_banner: bool = false) -> void:
	var resolved_pos := pos
	for _pass in range(6):
		var collided := false
		for existing: PopItem in _items:
			if existing.age > 0.40 or existing.icon_kind != &"":
				continue
			if absf(resolved_pos.x - existing.pos.x) < 62.0 and absf(resolved_pos.y - existing.pos.y) < 28.0:
				resolved_pos.y -= 28.0
				resolved_pos.x += _stagger_sign * 24.0
				_stagger_sign = -_stagger_sign
				collided = true
				break
		if not collided:
			break

	_enforce_item_cap()
	var item := PopItem.new()
	item.text = text
	item.pos = resolved_pos
	item.vel = vel
	item.color = color
	item.outline_color = Color(0.03, 0.04, 0.07, 0.98)
	item.font_size = font_size
	item.duration = duration
	item.is_banner = is_banner
	_items.append(item)
	queue_redraw()


func clear_all() -> void:
	_items.clear()
	_callout_cooldowns.clear()
	queue_redraw()


func _process(delta: float) -> void:
	if _items.is_empty():
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)
	var write_idx := 0
	for read_idx in range(_items.size()):
		var item := _items[read_idx]
		item.age += real_delta
		if item.age < item.duration:
			item.pos += item.vel * real_delta
			item.vel.y += (150.0 if item.icon_kind != &"" else 220.0) * real_delta
			item.vel.x = move_toward(item.vel.x, 0.0, 140.0 * real_delta)
			_items[write_idx] = item
			write_idx += 1
	_items.resize(write_idx)
	queue_redraw()


func _draw() -> void:
	if _font == null:
		return
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	for item: PopItem in _items:
		var t := clampf(item.age / item.duration, 0.0, 1.0)
		var alpha := 1.0 if t < 0.65 else (1.0 - (t - 0.65) / 0.35)
		var pop_scale := 1.32 - 0.32 * clampf(t / 0.16, 0.0, 1.0)
		var col := Color(item.color.r, item.color.g, item.color.b, alpha)
		var out_col := Color(item.outline_color.r, item.outline_color.g, item.outline_color.b, alpha * 0.92)
		if item.icon_kind != &"":
			var p := Vector2(clampf(item.pos.x, view.position.x + 24.0, view.end.x - 24.0), item.pos.y)
			var sz_px := item.icon_size * pop_scale
			var slot_r := Rect2(p.x - sz_px * 0.62, p.y - sz_px * 0.62, sz_px * 1.24, sz_px * 1.24)
			UiAssets.draw_frame_tex(self, &"slot_dark", slot_r, Color(0.95, 0.95, 1.0, alpha * 0.90))
			UiAssets.draw_frame_tex(self, &"select_round", slot_r, Color(col.r, col.g, col.b, alpha * 0.85))
			UiAssets.draw_icon(self, item.icon_kind, p, sz_px, Color(1.0, 1.0, 1.0, alpha))
			continue
		var sz := maxi(10, int(round(float(item.font_size) * pop_scale)))
		var text_w := _font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var draw_pos := item.pos - Vector2(text_w * 0.5, 0.0)
		draw_pos.x = clampf(draw_pos.x, view.position.x + 8.0, view.end.x - text_w - 8.0)
		draw_string_outline(_font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, out_col)
		draw_string(_font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
