class_name BreakableProp
extends Node2D

## Interactive destructible dojo stone-timber lantern pillar.
## Shatters on 2 light hits, 1 heavy/launcher/iaido hit, or when a knocked-back enemy slams into it,
## unleashing an ember shock-burst that deals +28 bonus poise damage & stagger to nearby enemies.

const LANTERN := preload("res://assets/arena/lantern.png")
const GLOW := preload("res://assets/arena/glow.tres")
const PROP_WIDTH := 38.0
const PROP_HEIGHT := 108.0

var max_hp: int = 2
var hp: int = 2
var broken: bool = false

var _time: float = 0.0
var _shake_timer: float = 0.0
var _phase_offset: float = 0.0
var _light := PointLight2D.new()


func _ready() -> void:
	z_index = -1
	texture_filter = TEXTURE_FILTER_NEAREST
	_phase_offset = fmod(position.x * 0.017, TAU)
	_light.texture = GLOW
	_light.texture_scale = 2.1
	_light.position = Vector2(0, -76)
	_light.color = Color("ff9a4e")
	_light.shadow_enabled = false
	_light.range_z_min = -10
	_light.range_z_max = 0
	add_child(_light)


func reset_prop() -> void:
	hp = max_hp
	broken = false
	_shake_timer = 0.0
	queue_redraw()


func get_world_rect() -> Rect2:
	return Rect2(global_position + Vector2(-PROP_WIDTH * 0.5, -PROP_HEIGHT), Vector2(PROP_WIDTH, PROP_HEIGHT))


func take_hit(weight: int, hit_dir: int) -> bool:
	if broken:
		return false
	hp = maxi(0, hp - maxi(1, weight))
	_shake_timer = 0.16
	if hp <= 0:
		broken = true
		CombatDirector.prop_shattered.emit(self, global_position + Vector2(0.0, -54.0), hit_dir)
		queue_redraw()
		return true
	queue_redraw()
	return false


func _process(delta: float) -> void:
	_time += delta
	_light.enabled = not broken
	_light.energy = 0.65 + 0.10 * sin(_time * 6.8 + _phase_offset)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
	queue_redraw()


func _draw() -> void:
	var shake_x := sin(_time * 75.0) * 4.0 * (_shake_timer / 0.16) if _shake_timer > 0.0 else 0.0
	var ox := roundf(shake_x)

	draw_texture_rect(GLOW, Rect2(ox - 36, -6, 72, 14), false, Color("08071ce0"))
	if broken:
		var base := Rect2(ox - 15, -14, 30, 14)
		draw_texture_rect_region(LANTERN, base, Rect2(8, 94, 30, 14))
		# Cracked stone plinth + iconic jagged crimson-wood shattered stump + fallen roof shard + glowing ember coals
		draw_line(Vector2(ox - 10.0, -14.0), Vector2(ox - 2.0, -2.0), Color(0.06, 0.07, 0.10, 0.92), 2.2)
		draw_line(Vector2(ox + 6.0, -14.0), Vector2(ox + 12.0, -4.0), Color(0.06, 0.07, 0.10, 0.90), 1.8)
		# Jagged broken crimson-lacquered wooden pillar stump
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 13.0, -14.0), Vector2(ox - 12.0, -34.0), Vector2(ox - 5.0, -24.0),
			Vector2(ox + 1.0, -38.0), Vector2(ox + 7.0, -22.0), Vector2(ox + 13.0, -30.0), Vector2(ox + 13.0, -14.0),
		]), Color(0.36, 0.14, 0.17, 0.98))
		draw_polyline(PackedVector2Array([
			Vector2(ox - 12.0, -34.0), Vector2(ox - 5.0, -24.0), Vector2(ox + 1.0, -38.0),
			Vector2(ox + 7.0, -22.0), Vector2(ox + 13.0, -30.0),
		]), Color(0.95, 0.56, 0.28, 0.90), 1.8, true)
		# Fallen stone roof shard resting beside stump
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox + 18.0, 0.0), Vector2(ox + 26.0, -10.0), Vector2(ox + 36.0, -4.0), Vector2(ox + 32.0, 0.0),
		]), Color(0.20, 0.23, 0.30, 0.95))
		var coal_a := 0.55 + 0.35 * sin(_time * 5.2 + _phase_offset)
		draw_circle(Vector2(ox - 2.0, -16.0), 9.0, Color(1.0, 0.48, 0.16, coal_a * 0.45))
		draw_circle(Vector2(ox - 2.0, -16.0), 4.0, Color(1.0, 0.86, 0.42, coal_a))
		return

	var flame := 0.42 + 0.05 * sin(_time * 6.8 + _phase_offset)
	draw_texture_rect(GLOW, Rect2(ox - 70, -146, 140, 140), false, Color(1, 0.39, 0.08, flame))
	draw_texture_rect(GLOW, Rect2(ox - 58, -10, 116, 33), false, Color(1, 0.49, 0.11, flame))
	draw_texture(LANTERN, Vector2(ox - floorf(LANTERN.get_width() * 0.5), -PROP_HEIGHT))
	draw_texture_rect(GLOW, Rect2(ox - 24, -100, 48, 48), false, Color(1, 0.78, 0.29, flame))
	if hp < max_hp:
		var crack := PackedVector2Array([Vector2(ox - 7, -49), Vector2(ox + 4, -41),
			Vector2(ox - 3, -36), Vector2(ox + 7, -25)])
		draw_polyline(crack, Color("391224"), 4.0)
		draw_polyline(crack, Color("ffde71"), 2.0)

	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-PROP_WIDTH * 0.5, -PROP_HEIGHT, PROP_WIDTH, PROP_HEIGHT), Color(1.0, 0.76, 0.24, 0.85), false, 1.5)
