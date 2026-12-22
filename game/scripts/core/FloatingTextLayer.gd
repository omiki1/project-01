class_name FloatingTextLayer
extends Node2D

## World-space floating damage numbers and technique callout banners.
## Automatic spatial de-confliction prevents multi-hit damage numbers or callouts from piling onto each other.

class PopText:
	extends RefCounted
	var text: String
	var pos: Vector2
	var vel: Vector2
	var color: Color
	var outline_color: Color
	var font_size: int
	var age: float = 0.0
	var duration: float = 0.62
	var is_banner: bool = false


var _items: Array[PopText] = []
var _font: Font
var _callout_font := SystemFont.new()
var _rng := RandomNumberGenerator.new()
var _callout_cooldowns: Dictionary = {}
var _stagger_sign: float = 1.0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 40
	_rng.randomize()

	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "PingFang SC"])
	_font = sf
	_callout_font.font_names = ["LXGW WenKai", "KaiTi", "STKaiti", "Noto Serif CJK SC", "SimSun"]
	_callout_font.font_weight = 700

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


func _on_hit_visual(world_pos: Vector2, damage: int, facing: int, kind: StringName) -> void:
	var jitter := Vector2(facing * _rng.randf_range(48.0, 68.0), _rng.randf_range(-36.0, -20.0))
	var base_vel := Vector2(float(facing) * _rng.randf_range(34.0, 74.0), -110.0)
	match kind:
		&"iaido_beam":
			spawn_text("%d!!" % damage, world_pos + jitter, base_vel * 1.2, Color(1.0, 0.92, 0.42), 28, 0.80)
			_spawn_unique_callout("居合拔刀", world_pos + Vector2(0.0, -118.0), Vector2(0.0, -56.0), Color(1.0, 0.98, 0.78), 19, 0.82)
		&"flash_counter":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(0.55, 0.98, 1.0), 26, 0.76)
			_spawn_unique_callout("一 闪", world_pos + Vector2(0.0, -114.0), Vector2(0.0, -56.0), Color(1.0, 1.0, 1.0), 18, 0.76)
		&"flurry":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.1, Color(1.0, 0.76, 0.46), 22, 0.64)
		&"whirlwind":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.08, Color(0.58, 0.96, 1.0), 21, 0.64)
		&"slam":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(1.0, 0.48, 0.26), 26, 0.76)
			_spawn_unique_callout("坠地斩", world_pos + Vector2(0.0, -114.0), Vector2(0.0, -54.0), Color(1.0, 0.84, 0.36), 17, 0.74)
		&"launcher":
			spawn_text("%d" % damage, world_pos + jitter, Vector2(float(facing) * 42.0, -135.0), Color(1.0, 0.80, 0.34), 23, 0.70)
			_spawn_unique_callout("挑 空", world_pos + Vector2(0.0, -110.0), Vector2(0.0, -78.0), Color(1.0, 0.90, 0.48), 17, 0.72)
		&"heavy":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.05, Color(1.0, 0.74, 0.34), 23, 0.66)
		_:
			spawn_text("%d" % damage, world_pos + jitter, base_vel, Color(0.94, 0.97, 1.0), 18, 0.56)


func _on_armor_clanged(_target: Node, world_pos: Vector2, damage: int) -> void:
	spawn_text("%d 霸体" % damage, world_pos + Vector2(0.0, -64.0), Vector2(_rng.randf_range(-34.0, 34.0), -82.0), Color(0.96, 0.82, 0.48), 16, 0.58)


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("破 韧", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -76.0), Color(1.0, 0.88, 0.30), 21, 0.88)


func _on_wall_bounced(_target: Node, world_pos: Vector2, normal_x: float) -> void:
	_spawn_unique_callout("弹 墙", world_pos + Vector2(normal_x * 28.0, -72.0), Vector2(normal_x * 48.0, -72.0), Color(1.0, 0.80, 0.38), 18, 0.78)


func _on_charge_ready(_actor: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("居合就绪 · 松开重击", world_pos + Vector2(0.0, -76.0), Vector2(0.0, -54.0), Color(1.0, 0.94, 0.48), 16, 0.72)


func _on_counter_break(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("破招  ×2.2 破韧", world_pos + Vector2(0.0, -104.0), Vector2(0.0, -78.0), Color(1.0, 0.38, 0.32), 18, 0.84)


func _on_back_break(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("穿背  ×2.0 破韧", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -72.0), Color(1.0, 0.86, 0.34), 17, 0.80)


func _on_enemy_stepped(_player: Node, _target: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("风路踩头  -35 韧性", world_pos + Vector2(0.0, -68.0), Vector2(0.0, -70.0), Color(0.45, 0.96, 1.0), 17, 0.78)


func _on_blink_chased(_player: Node, _from_pos: Vector2, to_pos: Vector2) -> void:
	_spawn_unique_callout("瞬闪追击", to_pos + Vector2(0.0, -112.0), Vector2(0.0, -58.0), Color(0.38, 0.96, 1.0), 16, 0.65)


func _on_enemy_evaded(_enemy: Node, from_pos: Vector2, _to_pos: Vector2) -> void:
	_spawn_unique_callout("影步闪避", from_pos + Vector2(0.0, -160.0), Vector2(0.0, -48.0), Color(1.0, 0.38, 0.58), 18, 0.76)


func _on_anti_air(_target: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("空斩拦截  +15 破韧", world_pos + Vector2(0.0, -96.0), Vector2(0.0, -78.0), Color(0.42, 0.96, 1.0), 17, 0.78)


func _on_player_healed(amount: int, world_pos: Vector2) -> void:
	_spawn_unique_callout("茶龛回血 +%d" % amount, world_pos + Vector2(0.0, -92.0), Vector2(0.0, -62.0), Color(0.38, 0.94, 0.74), 18, 0.88)


func _on_bamboo_sprung(_actor: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("翠竹腾空!", world_pos + Vector2(0.0, -74.0), Vector2(0.0, -74.0), Color(0.46, 0.96, 0.72), 16, 0.65)


func _on_skill_casted(actor: Node, _slot: StringName, skill_id: StringName, is_synergy: bool) -> void:
	if not (actor is Node2D) or String(skill_id).begins_with("ult_"):
		return
	var meta := CustomComboManager.get_skill_meta(skill_id)
	var title := String(meta.get("name", String(skill_id)))
	var col: Color = meta.get("color", Color(1.0, 0.88, 0.36))
	var pos := (actor as Node2D).global_position + Vector2(0.0, -124.0)
	if is_synergy:
		_spawn_unique_callout("双技连携 · " + title + "  -0.6s", pos, Vector2(0.0, -64.0), Color(1.0, 0.92, 0.42), 20, 0.92)
	else:
		_spawn_unique_callout("奥义 · " + title, pos, Vector2(0.0, -60.0), col, 18, 0.82)


func _on_item_used(actor: Node, item_id: StringName, rem: int) -> void:
	if not (actor is Node2D):
		return
	var meta := ProgressionManager.get_item_meta(item_id)
	var col: Color = meta.get("color", Color("54f0a8"))
	var pos := (actor as Node2D).global_position + Vector2(0.0, -118.0)
	_spawn_unique_callout("道具 · %s (余%d)" % [String(meta.get("short", "")), rem], pos, Vector2(0.0, -58.0), col, 17, 0.82)


func _on_ultimate_casted(actor: Node, ult_id: StringName) -> void:
	if not (actor is Node2D):
		return
	var meta := ProgressionManager.get_ultimate_meta(ult_id)
	var col: Color = meta.get("color", Color("ff4d6d"))
	var pos := (actor as Node2D).global_position + Vector2(0.0, -128.0)
	_spawn_unique_callout("必杀 · " + String(meta.get("name", "")), pos, Vector2(0.0, -56.0), col, 23, 0.98)


func _on_level_up(new_level: int, points: int) -> void:
	var arena := get_parent()
	if arena is CombatArena and (arena as CombatArena).player != null:
		var pos := (arena as CombatArena).player.global_position + Vector2(0.0, -142.0)
		_spawn_unique_callout("悟剑 Lv.%d · 获招式点 (余 %d)" % [new_level, points], pos, Vector2(0.0, -54.0), Color("ffe078"), 20, 1.15)


func _on_blade_clashed(_player: Node, _enemy: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("拼刀弹反!  -0.8s 冷却", world_pos + Vector2(0.0, -92.0), Vector2(0.0, -68.0), Color(1.0, 0.92, 0.42), 20, 0.90)


func _on_projectile_deflected(_player: Node, _proj: Node, world_pos: Vector2) -> void:
	_spawn_unique_callout("斩矢弹返!", world_pos + Vector2(0.0, -68.0), Vector2(0.0, -64.0), Color(0.36, 0.98, 1.0), 19, 0.82)


func _on_elite_executed(_enemy: Node, world_pos: Vector2, _facing: int, is_elite: bool = true) -> void:
	if is_elite:
		_spawn_unique_callout("破韧十连 · 一刀绝命!", world_pos + Vector2(0.0, -116.0), Vector2(0.0, -52.0), Color(1.0, 0.90, 0.40), 26, 1.05)
	else:
		_spawn_unique_callout("破韧六连 · 瞬杀!", world_pos + Vector2(0.0, -104.0), Vector2(0.0, -56.0), Color(1.0, 0.86, 0.42), 21, 0.86)


func _spawn_unique_callout(text: String, pos: Vector2, vel: Vector2, color: Color, font_size: int, duration: float) -> void:
	var now_ms := Time.get_ticks_msec()
	if _callout_cooldowns.has(text) and now_ms - int(_callout_cooldowns[text]) < 180:
		return
	_callout_cooldowns[text] = now_ms
	spawn_text(text, pos, vel, color, font_size, duration, true)


func spawn_text(text: String, pos: Vector2, vel: Vector2, color: Color, font_size: int, duration: float = 0.62, is_banner: bool = false) -> void:
	var resolved_pos := pos
	# Keep technique banners above and beside the target as the fighters rise.
	if is_banner:
		var screen_x := (get_canvas_transform() * pos).x
		resolved_pos.x += 94.0 if screen_x < get_viewport_rect().size.x * 0.75 else -94.0
		resolved_pos.y -= 12.0
	# Spatial de-confliction: nudge overlapping recent numbers/banners cleanly apart
	for _pass in range(7):
		var collided := false
		for existing: PopText in _items:
			if existing.age > 0.40:
				continue
			var min_dx := 136.0 if (is_banner or existing.is_banner) else 72.0
			var min_dy := 32.0 if (is_banner or existing.is_banner) else 30.0
			if absf(resolved_pos.x - existing.pos.x) < min_dx and absf(resolved_pos.y - existing.pos.y) < min_dy:
				resolved_pos.y -= min_dy
				if not is_banner:
					resolved_pos.x += _stagger_sign * 28.0
					_stagger_sign = -_stagger_sign
				collided = true
				break
		if not collided:
			break

	var item := PopText.new()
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
	var alive: Array[PopText] = []
	for item: PopText in _items:
		item.age += real_delta
		if item.age < item.duration:
			item.pos += item.vel * real_delta
			item.vel.y += 220.0 * real_delta
			item.vel.x = move_toward(item.vel.x, 0.0, 140.0 * real_delta)
			alive.append(item)
	_items = alive
	queue_redraw()


func _draw() -> void:
	if _font == null:
		return
	var view := get_canvas_transform().affine_inverse() * get_viewport_rect()
	for item: PopText in _items:
		var t := clampf(item.age / item.duration, 0.0, 1.0)
		var alpha := 1.0 if t < 0.65 else (1.0 - (t - 0.65) / 0.35)
		var pop_scale := 1.30 - 0.30 * clampf(t / 0.16, 0.0, 1.0)
		var sz := maxi(10, int(round(float(item.font_size) * pop_scale)))
		var col := Color(item.color.r, item.color.g, item.color.b, alpha)
		var out_col := Color(item.outline_color.r, item.outline_color.g, item.outline_color.b, alpha * 0.96)
		var font := _callout_font if item.is_banner else _font
		var text_w := font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var draw_pos := item.pos - Vector2(text_w * 0.5, 0.0)
		draw_pos.x = clampf(draw_pos.x, view.position.x + 8, view.end.x - text_w - 8)
		draw_string_outline(font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, out_col)
		draw_string(font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
