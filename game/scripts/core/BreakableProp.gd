class_name BreakableProp
extends Node2D

## Interactive destructible dojo stone-timber lantern pillar.
## Shatters on 2 light hits, 1 heavy/launcher/iaido hit, or when a knocked-back enemy slams into it,
## unleashing an ember shock-burst that deals +28 bonus poise damage & stagger to nearby enemies.

const PROP_WIDTH := 38.0
const PROP_HEIGHT := 108.0

var max_hp: int = 2
var hp: int = 2
var broken: bool = false

var _time: float = 0.0
var _shake_timer: float = 0.0
var _phase_offset: float = 0.0


func _ready() -> void:
	z_index = 2
	_phase_offset = fmod(absf(position.x) * 0.017, TAU)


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
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
	queue_redraw()


func _draw() -> void:
	var shake_x := sin(_time * 75.0) * 4.0 * (_shake_timer / 0.16) if _shake_timer > 0.0 else 0.0
	var ox := shake_x

	# Base stone plinth (always remains as charred low rubble after shattering)
	draw_rect(Rect2(ox - 20.0, -14.0, 40.0, 14.0), Color(0.18, 0.21, 0.27, 0.96), true)
	draw_line(Vector2(ox - 20.0, -14.0), Vector2(ox + 20.0, -14.0), Color(0.46, 0.54, 0.64, 0.72), 1.5)

	if broken:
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

	# Intact crimson-lacquered wooden lantern pillar
	var timber := Color(0.28, 0.13, 0.16, 0.96)
	var trim := Color(0.56, 0.20, 0.22, 0.95)
	draw_rect(Rect2(ox - 11.0, -76.0, 22.0, 62.0), timber, true)
	draw_rect(Rect2(ox - 13.0, -76.0, 4.0, 62.0), trim, true)
	draw_rect(Rect2(ox + 9.0, -76.0, 4.0, 62.0), Color(0.14, 0.08, 0.11, 0.90), true)

	# Glowing paper lantern cage at top
	var flicker := 0.85 + 0.15 * sin(_time * 6.8 + _phase_offset)
	draw_circle(Vector2(ox, -88.0), 34.0, Color(1.0, 0.56, 0.20, 0.14 * flicker))
	draw_rect(Rect2(ox - 14.0, -100.0, 28.0, 24.0), Color(0.16, 0.15, 0.20, 0.96), true)
	draw_rect(Rect2(ox - 9.0, -96.0, 18.0, 16.0), Color(1.0, 0.72, 0.28, 0.92 * flicker), true)
	draw_rect(Rect2(ox - 5.0, -93.0, 10.0, 10.0), Color(1.0, 0.94, 0.68, 0.95 * flicker), true)
	# Eave roof cap
	draw_colored_polygon(PackedVector2Array([
		Vector2(ox - 22.0, -100.0), Vector2(ox - 12.0, -110.0),
		Vector2(ox + 12.0, -110.0), Vector2(ox + 22.0, -100.0),
	]), Color(0.18, 0.19, 0.25, 0.98))
	draw_line(Vector2(ox - 22.0, -100.0), Vector2(ox + 22.0, -100.0), Color(0.72, 0.42, 0.24, 0.80), 1.8)

	# Visible fracture lines when damaged (1 hit left to shatter!)
	if hp < max_hp:
		draw_line(Vector2(ox - 10.0, -64.0), Vector2(ox + 8.0, -44.0), Color(1.0, 0.82, 0.36, 0.95), 2.2)
		draw_line(Vector2(ox + 9.0, -58.0), Vector2(ox - 6.0, -34.0), Color(1.0, 0.60, 0.22, 0.90), 1.8)

	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-PROP_WIDTH * 0.5, -PROP_HEIGHT, PROP_WIDTH, PROP_HEIGHT), Color(1.0, 0.76, 0.24, 0.85), false, 1.5)
