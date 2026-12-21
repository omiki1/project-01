class_name HazardZone
extends Node2D

## Burning oil hazard strip spawned when an OIL_BRAZIER shatters.
## Every 0.5s (30 physics frames) deals 4 HP + 6 poise damage to enemies inside
## and continuously refreshes poise_recover_delay_frames to lock heavy armor regeneration.

const GLOW := preload("res://assets/arena/glow.tres")

var zone_width: float = 156.0
var duration_frames: int = 210 # 3.5s at 60Hz
var tick_interval_frames: int = 30 # 0.5s at 60Hz
var burn_damage: int = 4
var burn_poise: int = 6

var enemy_container: Node = null
var floating_text: FloatingTextLayer = null

var _age_frames: int = 0
var _time: float = 0.0
var _light := PointLight2D.new()


func _ready() -> void:
	z_index = 4
	_light.texture = GLOW
	_light.texture_scale = 2.6
	_light.position = Vector2(0.0, -22.0)
	_light.color = Color("ff8c2e")
	_light.energy = 0.90
	_light.shadow_enabled = false
	_light.range_z_min = -10
	_light.range_z_max = 10
	add_child(_light)


func get_world_rect() -> Rect2:
	return Rect2(global_position + Vector2(-zone_width * 0.5, -52.0), Vector2(zone_width, 56.0))


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return

	_age_frames += 1
	_time += delta
	var fade := clampf(float(duration_frames - _age_frames) / 28.0, 0.0, 1.0)
	_light.energy = (0.82 + 0.14 * sin(_time * 13.0)) * fade

	if _age_frames == 1 or (_age_frames % tick_interval_frames == 0):
		_apply_burn_tick()

	if _age_frames >= duration_frames:
		queue_free()
		return
	queue_redraw()


func _apply_burn_tick() -> void:
	if enemy_container == null:
		return
	var half_w := zone_width * 0.5
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		if absf(enemy.global_position.x - global_position.x) <= half_w + 18.0 \
			and absf(enemy.global_position.y - global_position.y) <= 56.0:
			enemy.apply_burn_tick(burn_damage, burn_poise)
			if floating_text != null:
				floating_text.spawn_text("灼烧 -%d韧" % burn_poise, enemy.global_position + Vector2(0.0, -118.0), Vector2(0.0, -45.0), Color(1.0, 0.66, 0.22), 14, 0.55)


func _draw_flame_plume(cx: float, base_y: float, width: float, height: float, sway: float, outer_col: Color, core_col: Color) -> void:
	var pts := PackedVector2Array()
	var steps := 10
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := u * PI
		var rx := cos(ang) * width * (1.0 - 0.55 * sin(ang))
		var ry := -sin(ang) * height
		pts.append(Vector2(cx + rx + sway * sin(ang) * sin(ang), base_y + ry))
	draw_colored_polygon(pts, outer_col)

	var inner := PackedVector2Array()
	for i in range(steps + 1):
		var u := float(i) / float(steps)
		var ang := u * PI
		var rx := cos(ang) * width * 0.48 * (1.0 - 0.45 * sin(ang))
		var ry := -sin(ang) * height * 0.60
		inner.append(Vector2(cx + rx + sway * 0.65 * sin(ang), base_y + ry))
	draw_colored_polygon(inner, core_col)


func _draw() -> void:
	var half_w := zone_width * 0.5
	var fade := clampf(float(duration_frames - _age_frames) / 28.0, 0.0, 1.0)
	var intro := clampf(float(_age_frames) / 8.0, 0.0, 1.0)
	var alpha := fade * intro

	# Feathered dark scorch pool + broad soft radial amber heat glow (zero harsh geometric borders)
	draw_texture_rect(GLOW, Rect2(-half_w - 18.0, -10.0, zone_width + 36.0, 22.0), false, Color(0.06, 0.03, 0.04, 0.72 * alpha))
	draw_texture_rect(GLOW, Rect2(-half_w - 34.0, -54.0, zone_width + 68.0, 74.0), false, Color(1.0, 0.46, 0.10, 0.48 * alpha))

	# Organic layered flame plumes (varied height/width/phase, amber-gold palette)
	var plume_count := 11
	for i in range(plume_count):
		var u := (float(i) + 0.5) / float(plume_count)
		var edge_taper := sin(u * PI)
		var fx := lerpf(-half_w + 10.0, half_w - 10.0, u) + sin(float(i) * 2.3) * 4.0
		var phase := _time * (8.2 + float(i % 4) * 1.9) + float(i) * 1.7
		var h := (16.0 + 22.0 * edge_taper + 10.0 * (0.5 + 0.5 * sin(phase))) * alpha
		var w := (9.0 + 5.5 * edge_taper) * (0.85 + 0.25 * cos(phase * 0.7))
		var sway := sin(phase * 0.65) * 6.5
		# Soft flame aura halo behind plume
		draw_texture_rect(GLOW, Rect2(fx - w * 1.7, -h * 1.15, w * 3.4, h * 1.35), false, Color(1.0, 0.42, 0.08, 0.26 * alpha))
		_draw_flame_plume(
			fx, 1.0, w, h, sway,
			Color(0.98, 0.44, 0.10, 0.76 * alpha),
			Color(1.0, 0.90, 0.52, 0.88 * alpha)
		)

	# Rising soft glowing ember sparks drifting off the burning oil
	for k in range(12):
		var life := fmod(_time * (1.25 + float(k % 3) * 0.35) + float(k) * 0.29, 1.0)
		var ex := lerpf(-half_w + 12.0, half_w - 12.0, fmod(float(k) * 0.37 + 0.11, 1.0)) + sin(_time * 4.5 + float(k)) * 9.0
		var ey := -8.0 - life * 58.0
		var ea := sin(life * PI) * alpha
		var er := lerpf(2.8, 1.0, life)
		draw_texture_rect(GLOW, Rect2(ex - 7.0, ey - 7.0, 14.0, 14.0), false, Color(1.0, 0.56, 0.14, 0.42 * ea))
		draw_circle(Vector2(ex, ey), er, Color(1.0, 0.92, 0.58, 0.95 * ea))

	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-half_w, -52.0, zone_width, 56.0), Color(1.0, 0.58, 0.16, 0.85), false, 1.5)
