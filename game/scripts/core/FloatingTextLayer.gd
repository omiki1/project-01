class_name FloatingTextLayer
extends Node2D

## World-space numeric damage popups & icon-only combat event badges (zero prose banners!).
## Automatic spatial de-confliction keeps multi-hit numbers and event icons readable.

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
	var icon_radius: float = 12.0
	var age: float = 0.0
	var duration: float = 0.62
	var is_banner: bool = false


var _items: Array[PopItem] = []
var _font: Font
var _rng := RandomNumberGenerator.new()
var _callout_cooldowns: Dictionary = {}
var _stagger_sign: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 40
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


func _on_hit_visual(world_pos: Vector2, damage: int, facing: int, kind: StringName) -> void:
	var jitter := Vector2(facing * _rng.randf_range(48.0, 68.0), _rng.randf_range(-36.0, -20.0))
	var base_vel := Vector2(float(facing) * _rng.randf_range(34.0, 74.0), -110.0)
	match kind:
		&"iaido_beam":
			spawn_text("%d!!" % damage, world_pos + jitter, base_vel * 1.2, Color(1.0, 0.92, 0.42), 28, 0.80)
		&"flash_counter":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(0.55, 0.98, 1.0), 26, 0.76)
			_spawn_unique_icon(&"bolt", world_pos + Vector2(0.0, -108.0), Vector2(0.0, -56.0), Color(0.50, 0.98, 1.0), Color.WHITE, 13.0, 0.72)
		&"flurry":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.1, Color(1.0, 0.76, 0.46), 22, 0.64)
		&"whirlwind":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.08, Color(0.58, 0.96, 1.0), 21, 0.64)
		&"slam":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(1.0, 0.48, 0.26), 26, 0.76)
		&"launcher":
			spawn_text("%d" % damage, world_pos + jitter, Vector2(float(facing) * 42.0, -135.0), Color(1.0, 0.80, 0.34), 23, 0.70)
			_spawn_unique_icon(&"up_arrow", world_pos + Vector2(0.0, -104.0), Vector2(0.0, -78.0), Color(1.0, 0.86, 0.38), Color.WHITE, 11.0, 0.64)
		&"heavy":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.05, Color(1.0, 0.74, 0.34), 23, 0.66)
		_:
			spawn_text("%d" % damage, world_pos + jitter, base_vel, Color(0.94, 0.97, 1.0), 18, 0.56)


func _on_armor_clanged(_target: Node, world_pos: Vector2, damage: int) -> void:
	spawn_text("%d" % damage, world_pos + Vector2(0.0, -64.0), Vector2(_rng.randf_range(-34.0, 34.0), -82.0), Color(0.96, 0.82, 0.48), 16, 0.54)
	_spawn_unique_icon(&"shield", world_pos + Vector2(0.0, -88.0), Vector2(0.0, -48.0), Color(0.96, 0.80, 0.42), Color.WHITE, 9.5, 0.50)


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"poise_break", world_pos + Vector2(0.0, -98.0), Vector2(0.0, -72.0), Color(1.0, 0.88, 0.30), Color(0.38, 0.96, 1.0), 15.0, 0.82)


func _on_wall_bounced(_target: Node, world_pos: Vector2, normal_x: float) -> void:
	_spawn_unique_icon(&"bounce", world_pos + Vector2(normal_x * 24.0, -72.0), Vector2(normal_x * 48.0, -68.0), Color(1.0, 0.80, 0.38), Color.WHITE, 11.0, 0.68)


func _on_charge_ready(_actor: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"bolt", world_pos + Vector2(0.0, -78.0), Vector2(0.0, -52.0), Color(1.0, 0.94, 0.44), Color.WHITE, 12.0, 0.66)


func _on_counter_break(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"clash", world_pos + Vector2(0.0, -102.0), Vector2(0.0, -74.0), Color(1.0, 0.38, 0.32), Color(1.0, 0.90, 0.42), 14.0, 0.78)


func _on_back_break(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"poise_break", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -70.0), Color(1.0, 0.86, 0.34), Color.WHITE, 13.0, 0.74)


func _on_enemy_stepped(_player: Node, _target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"up_arrow", world_pos + Vector2(0.0, -68.0), Vector2(0.0, -72.0), Color(0.45, 0.96, 1.0), Color.WHITE, 12.0, 0.70)


func _on_blink_chased(_player: Node, _from_pos: Vector2, to_pos: Vector2) -> void:
	_spawn_unique_icon(&"dash", to_pos + Vector2(0.0, -110.0), Vector2(0.0, -56.0), Color(0.38, 0.96, 1.0), Color.WHITE, 11.0, 0.60)


func _on_enemy_evaded(_enemy: Node, from_pos: Vector2, _to_pos: Vector2) -> void:
	_spawn_unique_icon(&"dash", from_pos + Vector2(0.0, -138.0), Vector2(0.0, -48.0), Color(1.0, 0.38, 0.58), Color.WHITE, 11.0, 0.66)


func _on_anti_air(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"up_arrow", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -76.0), Color(0.42, 0.96, 1.0), Color(1.0, 0.90, 0.42), 13.0, 0.72)


func _on_player_healed(amount: int, world_pos: Vector2) -> void:
	spawn_text("+%d" % amount, world_pos + Vector2(18.0, -92.0), Vector2(0.0, -62.0), Color(0.38, 0.96, 0.74), 20, 0.82)
	_spawn_unique_icon(&"heart", world_pos + Vector2(-14.0, -92.0), Vector2(0.0, -62.0), Color(0.38, 0.96, 0.74), Color.WHITE, 10.5, 0.82)


func _on_bamboo_sprung(_actor: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"up_arrow", world_pos + Vector2(0.0, -74.0), Vector2(0.0, -76.0), Color(0.46, 0.96, 0.72), Color.WHITE, 12.0, 0.60)


func _on_skill_casted(_actor: Node, _slot: StringName, _skill_id: StringName, _is_synergy: bool) -> void:
	pass


func _on_item_used(actor: Node, item_id: StringName, _rem: int) -> void:
	if not (actor is Node2D):
		return
	var meta := ProgressionManager.get_item_meta(item_id)
	var col: Color = meta.get("color", Color("54f0a8"))
	_spawn_unique_icon(&"star", (actor as Node2D).global_position + Vector2(0.0, -116.0), Vector2(0.0, -56.0), col, Color.WHITE, 12.0, 0.72)


func _on_ultimate_casted(actor: Node, ult_id: StringName) -> void:
	if not (actor is Node2D):
		return
	var meta := ProgressionManager.get_ultimate_meta(ult_id)
	var col: Color = meta.get("color", Color("ff4d6d"))
	_spawn_unique_icon(&"clash", (actor as Node2D).global_position + Vector2(0.0, -126.0), Vector2(0.0, -56.0), col, Color(1.0, 0.92, 0.50), 16.0, 0.88)


func _on_level_up(_new_level: int, _points: int) -> void:
	var arena := get_parent()
	if arena is CombatArena and (arena as CombatArena).player != null:
		var pos := (arena as CombatArena).player.global_position + Vector2(0.0, -138.0)
		_spawn_unique_icon(&"star", pos, Vector2(0.0, -54.0), Color("ffe078"), Color("54f0a8"), 15.0, 1.0)


func _on_blade_clashed(_player: Node, _enemy: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"clash", world_pos + Vector2(0.0, -92.0), Vector2(0.0, -68.0), Color(1.0, 0.92, 0.42), Color.WHITE, 14.5, 0.82)


func _on_projectile_deflected(_player: Node, _proj: Node, world_pos: Vector2) -> void:
	_spawn_unique_icon(&"clash", world_pos + Vector2(0.0, -68.0), Vector2(0.0, -64.0), Color(0.36, 0.98, 1.0), Color.WHITE, 13.0, 0.76)


func _on_elite_executed(_enemy: Node, world_pos: Vector2, _facing: int, is_elite: bool = true) -> void:
	_spawn_unique_icon(&"exec", world_pos + Vector2(0.0, -112.0), Vector2(0.0, -52.0), Color(1.0, 0.30, 0.32) if is_elite else Color(1.0, 0.80, 0.34), Color(1.0, 0.94, 0.56), 18.0 if is_elite else 14.0, 0.94)


func _on_reward_mob_defeated(_enemy: Node, player_node: Node, world_pos: Vector2) -> void:
	# 3-icon golden-jade arc over player: Speed Wing + Hourglass Bullet-Time + Dash Refresh! (Heart pops from player_healed)
	var base := (player_node as Node2D).global_position + Vector2(0.0, -116.0) if player_node is Node2D else world_pos + Vector2(0.0, -90.0)
	_spawn_icon_item(&"bolt", base + Vector2(-36.0, 4.0), Vector2(-24.0, -64.0), Color("ffd859"), Color("54f0a8"), 12.5, 0.96)
	_spawn_icon_item(&"hourglass", base + Vector2(0.0, -8.0), Vector2(0.0, -72.0), Color("68f0ff"), Color("ffd859"), 12.5, 0.96)
	_spawn_icon_item(&"dash", base + Vector2(36.0, 4.0), Vector2(24.0, -64.0), Color("54f0a8"), Color.WHITE, 12.5, 0.96)


func _spawn_unique_icon(icon_kind: StringName, pos: Vector2, vel: Vector2, color: Color, accent: Color, radius: float, duration: float) -> void:
	var now_ms := Time.get_ticks_msec()
	var key := String(icon_kind)
	if _callout_cooldowns.has(key) and now_ms - int(_callout_cooldowns[key]) < 150:
		return
	_callout_cooldowns[key] = now_ms
	_spawn_icon_item(icon_kind, pos, vel, color, accent, radius, duration)


func _spawn_icon_item(icon_kind: StringName, pos: Vector2, vel: Vector2, color: Color, accent: Color, radius: float, duration: float) -> void:
	var item := PopItem.new()
	item.icon_kind = icon_kind
	item.pos = pos
	item.vel = vel
	item.color = color
	item.accent_color = accent
	item.outline_color = Color(0.03, 0.04, 0.08, 0.96)
	item.icon_radius = radius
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
	var alive: Array[PopItem] = []
	for item: PopItem in _items:
		item.age += real_delta
		if item.age < item.duration:
			item.pos += item.vel * real_delta
			item.vel.y += (150.0 if item.icon_kind != &"" else 220.0) * real_delta
			item.vel.x = move_toward(item.vel.x, 0.0, 140.0 * real_delta)
			alive.append(item)
	_items = alive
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
		var acc := Color(item.accent_color.r, item.accent_color.g, item.accent_color.b, alpha)
		var out_col := Color(item.outline_color.r, item.outline_color.g, item.outline_color.b, alpha * 0.92)
		if item.icon_kind != &"":
			var p := Vector2(clampf(item.pos.x, view.position.x + 22.0, view.end.x - 22.0), item.pos.y)
			var r := item.icon_radius * pop_scale
			draw_circle(p, r * 1.28, out_col)
			draw_circle(p, r * 1.28, Color(col.r, col.g, col.b, alpha * 0.65), false, 1.5, true)
			_draw_world_icon(item.icon_kind, p, r, col, acc)
			continue
		var sz := maxi(10, int(round(float(item.font_size) * pop_scale)))
		var text_w := _font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var draw_pos := item.pos - Vector2(text_w * 0.5, 0.0)
		draw_pos.x = clampf(draw_pos.x, view.position.x + 8.0, view.end.x - text_w - 8.0)
		draw_string_outline(_font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, out_col)
		draw_string(_font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)


func _draw_world_icon(kind: StringName, c: Vector2, r: float, col: Color, acc: Color) -> void:
	match kind:
		&"poise_break":
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.68, -r * 0.52), c + Vector2(-r * 0.10, -r * 0.68),
				c + Vector2(-r * 0.14, r * 0.64), c + Vector2(-r * 0.68, r * 0.12),
			]), col, 2.2, true)
			draw_polyline(PackedVector2Array([
				c + Vector2(r * 0.68, -r * 0.52), c + Vector2(r * 0.10, -r * 0.68),
				c + Vector2(r * 0.14, r * 0.64), c + Vector2(r * 0.68, r * 0.12),
			]), col, 2.2, true)
			draw_line(c + Vector2(-r * 0.18, -r * 0.42), c + Vector2(r * 0.18, r * 0.42), acc, 2.0, true)
		&"shield":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.62, -r * 0.58), c + Vector2(r * 0.62, -r * 0.58),
				c + Vector2(r * 0.52, r * 0.28), c + Vector2(0.0, r * 0.78), c + Vector2(-r * 0.52, r * 0.28),
			]), col)
		&"clash", &"exec":
			draw_line(c + Vector2(-r * 0.75, r * 0.75), c + Vector2(r * 0.75, -r * 0.75), col, 2.6, true)
			draw_line(c + Vector2(-r * 0.75, -r * 0.75), c + Vector2(r * 0.75, r * 0.75), col, 2.6, true)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -r * 0.42), c + Vector2(r * 0.42, 0.0),
				c + Vector2(0.0, r * 0.42), c + Vector2(-r * 0.42, 0.0),
			]), acc)
		&"bolt":
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(r * 0.24, -r * 0.88), c + Vector2(-r * 0.48, r * 0.06),
				c + Vector2(r * 0.06, r * 0.06), c + Vector2(-r * 0.24, r * 0.88),
				c + Vector2(r * 0.50, -r * 0.10), c,
			]), col)
		&"hourglass":
			draw_line(c + Vector2(-r * 0.58, -r * 0.74), c + Vector2(r * 0.58, -r * 0.74), col, 2.0, true)
			draw_line(c + Vector2(-r * 0.58, r * 0.74), c + Vector2(r * 0.58, r * 0.74), col, 2.0, true)
			draw_colored_polygon(PackedVector2Array([c + Vector2(-r * 0.48, -r * 0.66), c + Vector2(r * 0.48, -r * 0.66), c]), col)
			draw_colored_polygon(PackedVector2Array([c, c + Vector2(r * 0.48, r * 0.66), c + Vector2(-r * 0.48, r * 0.66)]), acc)
		&"dash":
			for ox: float in [-r * 0.36, r * 0.22]:
				draw_polyline(PackedVector2Array([
					Vector2(c.x + ox - r * 0.38, c.y - r * 0.54),
					Vector2(c.x + ox + r * 0.34, c.y),
					Vector2(c.x + ox - r * 0.38, c.y + r * 0.54),
				]), col, 2.2, true)
		&"up_arrow":
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.54, 0.0), c + Vector2(0.0, -r * 0.68), c + Vector2(r * 0.54, 0.0),
			]), acc, 2.4, true)
			draw_line(c + Vector2(0.0, -r * 0.62), c + Vector2(0.0, r * 0.66), col, 2.4, true)
		&"heart":
			draw_circle(c + Vector2(-r * 0.38, -r * 0.18), r * 0.44, col)
			draw_circle(c + Vector2(r * 0.38, -r * 0.18), r * 0.44, col)
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(-r * 0.80, -r * 0.04), c + Vector2(r * 0.80, -r * 0.04), c + Vector2(0.0, r * 0.84),
			]), col)
		&"bounce":
			draw_polyline(PackedVector2Array([
				c + Vector2(-r * 0.58, r * 0.42), c, c + Vector2(r * 0.58, -r * 0.48),
			]), col, 2.4, true)
			draw_circle(c, r * 0.22, acc)
		_:
			draw_colored_polygon(PackedVector2Array([
				c + Vector2(0.0, -r * 0.88), c + Vector2(r * 0.30, -r * 0.30),
				c + Vector2(r * 0.88, 0.0), c + Vector2(r * 0.30, r * 0.30),
				c + Vector2(0.0, r * 0.88), c + Vector2(-r * 0.30, r * 0.30),
				c + Vector2(-r * 0.88, 0.0), c + Vector2(-r * 0.30, -r * 0.30),
			]), col)
			draw_circle(c, r * 0.24, acc)
