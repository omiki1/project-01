class_name FloatingTextLayer
extends Node2D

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


var _items: Array[PopText] = []
var _font: Font
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 40
	_rng.randomize()

	var sf := SystemFont.new()
	sf.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "PingFang SC"])
	_font = sf

	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(_on_armor_clanged)
	CombatDirector.poise_broken.connect(_on_poise_broken)
	CombatDirector.perfect_dodge_triggered.connect(_on_perfect_dodge)


func _on_hit_visual(world_pos: Vector2, damage: int, facing: int, kind: StringName) -> void:
	var jitter := Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-16.0, -4.0))
	var base_vel := Vector2(float(facing) * _rng.randf_range(28.0, 68.0), -115.0)
	match kind:
		&"flash_counter":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.2, Color(0.55, 0.98, 1.0), 28, 0.78)
			spawn_text("一闪 FLASH!", world_pos + Vector2(0.0, -34.0), Vector2(0.0, -75.0), Color(1.0, 1.0, 1.0), 18, 0.75)
		&"slam":
			spawn_text("%d!" % damage, world_pos + jitter, base_vel * 1.15, Color(1.0, 0.45, 0.24), 28, 0.78)
			spawn_text("坠地斩 SLAM!", world_pos + Vector2(0.0, -34.0), Vector2(0.0, -68.0), Color(1.0, 0.82, 0.34), 17, 0.74)
		&"launcher":
			spawn_text("%d" % damage, world_pos + jitter, Vector2(float(facing) * 35.0, -155.0), Color(1.0, 0.78, 0.30), 24, 0.72)
			spawn_text("挑空 LAUNCH!", world_pos + Vector2(0.0, -30.0), Vector2(0.0, -105.0), Color(1.0, 0.88, 0.46), 16, 0.72)
		&"heavy":
			spawn_text("%d" % damage, world_pos + jitter, base_vel * 1.05, Color(1.0, 0.72, 0.32), 23, 0.68)
		_:
			spawn_text("%d" % damage, world_pos + jitter, base_vel, Color(0.94, 0.97, 1.0), 18, 0.56)


func _on_armor_clanged(_target: Node, world_pos: Vector2, damage: int) -> void:
	spawn_text("%d 霸体" % damage, world_pos + Vector2(0.0, -24.0), Vector2(_rng.randf_range(-30.0, 30.0), -85.0), Color(0.88, 0.74, 0.44), 16, 0.58)


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	spawn_text("破韧 BREAK!", world_pos + Vector2(0.0, -48.0), Vector2(0.0, -90.0), Color(1.0, 0.86, 0.28), 22, 0.90)


func _on_perfect_dodge(player: Node, _enemy: Node) -> void:
	if player is Node2D:
		spawn_text("极限闪避!", (player as Node2D).global_position + Vector2(0.0, -116.0), Vector2(0.0, -65.0), Color(0.28, 0.96, 1.0), 20, 0.82)


func spawn_text(text: String, pos: Vector2, vel: Vector2, color: Color, font_size: int, duration: float = 0.62) -> void:
	var item := PopText.new()
	item.text = text
	item.pos = pos
	item.vel = vel
	item.color = color
	item.outline_color = Color(0.05, 0.06, 0.09, 0.95)
	item.font_size = font_size
	item.duration = duration
	_items.append(item)
	queue_redraw()


func clear_all() -> void:
	_items.clear()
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
			item.vel.y += 240.0 * real_delta
			item.vel.x = move_toward(item.vel.x, 0.0, 140.0 * real_delta)
			alive.append(item)
	_items = alive
	queue_redraw()


func _draw() -> void:
	if _font == null:
		return
	for item: PopText in _items:
		var t := clampf(item.age / item.duration, 0.0, 1.0)
		var alpha := 1.0 if t < 0.65 else (1.0 - (t - 0.65) / 0.35)
		var pop_scale := 1.38 - 0.38 * clampf(t / 0.16, 0.0, 1.0)
		var sz := maxi(10, int(round(float(item.font_size) * pop_scale)))
		var col := Color(item.color.r, item.color.g, item.color.b, alpha)
		var out_col := Color(item.outline_color.r, item.outline_color.g, item.outline_color.b, alpha * 0.92)
		var text_w := _font.get_string_size(item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var draw_pos := item.pos - Vector2(text_w * 0.5, 0.0)
		draw_string_outline(_font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 4, out_col)
		draw_string(_font, draw_pos, item.text, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
