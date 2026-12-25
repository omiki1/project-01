class_name HazardZone
extends Node2D

## Burning oil hazard strip spawned when an OIL_BRAZIER shatters or Boss fire attacks ignite the deck.
## Rendered exclusively with animated pixel-art flame sprite sheets (zero hand-drawn flame polygons).

enum Allegiance { PLAYER, NEUTRAL, ENEMY }

const GLOW := preload("res://assets/arena/glow.tres")
const FLAME_PILLAR_TEX := preload("res://assets/vfx/fx_flame_pillar.png")
const FLAME_LOOP_TEX := preload("res://assets/vfx/fx_flame_loop.png")
const SPARKLE_TEX := preload("res://assets/vfx/fx_sparkle_burst.png")

var zone_width: float = 156.0
var duration_frames: int = 210 # 3.5s at 60Hz
var tick_interval_frames: int = 30 # 0.5s at 60Hz
var burn_damage: int = 4
var burn_poise: int = 6
const PLAYER_BURN_DAMAGE := 3
var allegiance: Allegiance = Allegiance.NEUTRAL
var depth_z: float = 0.0
var player: PlayerController = null

var enemy_container: Node = null
var floating_text: FloatingTextLayer = null

var _age_frames: int = 0
var _time: float = 0.0
var _light := PointLight2D.new()


func _ready() -> void:
	depth_z = DepthPlane.clamp_z(depth_z)
	z_index = DepthPlane.hazard_z_index(depth_z)
	texture_filter = TEXTURE_FILTER_NEAREST
	_light.texture = GLOW
	_light.texture_scale = 2.6
	_light.position = Vector2(0.0, -22.0)
	_light.color = Color("ff8c2e")
	_light.energy = 0.90
	_light.shadow_enabled = false
	_light.range_z_min = -10
	_light.range_z_max = 220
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
	var half_w := zone_width * 0.5
	var my_plane_y := DepthPlane.get_plane_y(self)
	if allegiance != Allegiance.ENEMY and enemy_container != null:
		for child: Node in enemy_container.get_children():
			if not (child is EnemyController):
				continue
			var enemy := child as EnemyController
			if enemy.state == EnemyController.State.DEAD:
				continue
			if DepthPlane.within_depth(enemy.depth_z, depth_z, DepthPlane.Z_HAZARD_BAND) \
				and absf(enemy.global_position.x - global_position.x) <= half_w + 18.0 \
				and absf(DepthPlane.get_plane_y(enemy) - my_plane_y) <= 56.0:
				enemy.apply_burn_tick(burn_damage, burn_poise, int(allegiance))
				if floating_text != null:
					floating_text.spawn_text("-%d" % burn_poise, enemy.global_position + Vector2(0.0, -118.0), Vector2(0.0, -45.0), Color(1.0, 0.66, 0.22), 15, 0.55)
	if allegiance != Allegiance.PLAYER and player != null:
		if DepthPlane.within_depth(player.depth_z, depth_z, DepthPlane.Z_HAZARD_BAND) \
			and absf(player.global_position.x - global_position.x) <= half_w + 22.0 \
			and absf(DepthPlane.get_plane_y(player) - my_plane_y) <= 110.0:
			if player.apply_burn_damage(PLAYER_BURN_DAMAGE, int(allegiance)):
				if floating_text != null:
					floating_text.spawn_text("-%d" % PLAYER_BURN_DAMAGE, player.global_position + Vector2(0.0, -112.0), Vector2(0.0, -42.0), Color(1.0, 0.60, 0.22), 15, 0.55)


func _draw() -> void:
	var half_w := zone_width * 0.5
	var fade := clampf(float(duration_frames - _age_frames) / 28.0, 0.0, 1.0)
	var intro := clampf(float(_age_frames) / 8.0, 0.0, 1.0)
	var alpha := fade * intro

	# Soft radial light pool beneath flames (texture asset only)
	draw_texture_rect(GLOW, Rect2(-half_w - 18.0, -10.0, zone_width + 36.0, 22.0), false, Color(0.06, 0.03, 0.04, 0.70 * alpha))
	draw_texture_rect(GLOW, Rect2(-half_w - 30.0, -52.0, zone_width + 60.0, 72.0), false, Color(1.0, 0.46, 0.10, 0.44 * alpha))

	# Animated roaring pixel flame tongues tiled cleanly along the oil strip
	var pillar_cw := float(FLAME_PILLAR_TEX.get_width()) / 3.0
	var pillar_ch := float(FLAME_PILLAR_TEX.get_height())
	var loop_cw := float(FLAME_LOOP_TEX.get_width()) / 4.0
	var loop_ch := float(FLAME_LOOP_TEX.get_height())
	var count := 7
	for i in range(count):
		var u := (float(i) + 0.5) / float(count)
		var taper := 0.72 + 0.42 * sin(u * PI)
		var fx := lerpf(-half_w + 14.0, half_w - 14.0, u)
		var f_idx := int(floor(_time * 11.0 + float(i) * 0.9)) % 3
		var dw := 28.0 * taper
		var dh := 54.0 * taper * alpha
		draw_texture_rect_region(
			FLAME_PILLAR_TEX,
			Rect2(fx - dw * 0.5, -dh + 4.0, dw, dh),
			Rect2(float(f_idx) * pillar_cw, 0.0, pillar_cw, pillar_ch),
			Color(1.0, 0.92, 0.78, 0.92 * alpha)
		)
		var lf_idx := int(floor(_time * 13.0 + float(i) * 1.3)) % 4
		var lsz := 24.0 * taper
		draw_texture_rect_region(
			FLAME_LOOP_TEX,
			Rect2(fx - lsz * 0.5 + 8.0, -lsz + 3.0, lsz, lsz),
			Rect2(float(lf_idx) * loop_cw, 0.0, loop_cw, loop_ch),
			Color(1.0, 0.86, 0.62, 0.85 * alpha)
		)

	# Rising pixel-art ember sparkles from sprite sheet
	var sp_cw := float(SPARKLE_TEX.get_width()) / 6.0
	var sp_ch := float(SPARKLE_TEX.get_height())
	for k in range(5):
		var life := fmod(_time * (1.1 + float(k % 3) * 0.3) + float(k) * 0.23, 1.0)
		var ex := lerpf(-half_w + 16.0, half_w - 16.0, fmod(float(k) * 0.37 + 0.13, 1.0)) + sin(_time * 4.0 + float(k)) * 8.0
		var ey := -12.0 - life * 50.0
		var ea := sin(life * PI) * alpha
		var sf := clampi(int(floor(life * 6.0)), 0, 5)
		draw_texture_rect_region(
			SPARKLE_TEX,
			Rect2(ex - 11.0, ey - 11.0, 22.0, 22.0),
			Rect2(float(sf) * sp_cw, 0.0, sp_cw, sp_ch),
			Color(1.0, 0.86, 0.45, 0.88 * ea)
		)

	# Allegiance trim: friendly fire gets a cyan-gold return ring, boss fire gets a crimson brush rim.
	# Neutral oil fire keeps the plain amber look players already know.
	if allegiance == Allegiance.PLAYER:
		draw_arc(Vector2(0.0, -5.0), maxf(8.0, half_w - 8.0), PI, TAU, 20, Color(0.42, 0.96, 1.0, 0.72 * alpha), 2.2)
		draw_arc(Vector2(0.0, -3.0), maxf(6.0, half_w - 14.0), PI, TAU, 20, Color(1.0, 0.88, 0.48, 0.58 * alpha), 1.4)
	elif allegiance == Allegiance.ENEMY:
		draw_arc(Vector2(0.0, -5.0), maxf(8.0, half_w - 6.0), PI, TAU, 20, Color(1.0, 0.22, 0.30, 0.78 * alpha), 2.6)

	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-half_w, -52.0, zone_width, 56.0), Color(1.0, 0.58, 0.16, 0.85), false, 1.5)
