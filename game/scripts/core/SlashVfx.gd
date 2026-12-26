class_name SlashVfx
extends Node2D

## 100% Sprite-Sheet Animated VFX Engine (zero hand-drawn procedural geometry/polygons!).
## Drives 32 curated animated pixel-art VFX strips across additive & normal-blended passes.

const FLOOR_Y := 560.0
const VFX_DIR := "res://assets/vfx/"

const VFX_SHEET_DEFS: Dictionary = {
	# Original 16 CC0 Slash / Hit / Lightning / Fire strips
	&"slash_cyan_arc": {"file": "slash_cyan_arc.png", "frames": 6},
	&"slash_cyan_up": {"file": "slash_cyan_up.png", "frames": 6},
	&"slash_cyan_pierce": {"file": "slash_cyan_pierce.png", "frames": 6},
	&"slash_gold_arc": {"file": "slash_gold_arc.png", "frames": 6},
	&"slash_gold_burst": {"file": "slash_gold_burst.png", "frames": 6},
	&"slash_gold_beam": {"file": "slash_gold_beam.png", "frames": 6},
	&"slash_crimson_arc": {"file": "slash_crimson_arc.png", "frames": 6},
	&"slash_crimson_pierce": {"file": "slash_crimson_pierce.png", "frames": 6},
	&"slash_phantom_arc": {"file": "slash_phantom_arc.png", "frames": 6},
	&"slash_phantom_pierce": {"file": "slash_phantom_pierce.png", "frames": 6},
	&"hit_burst_ring": {"file": "hit_burst_ring.png", "frames": 14},
	&"hit_star_explode": {"file": "hit_star_explode.png", "frames": 15},
	&"hit_crimson_splash": {"file": "hit_crimson_splash.png", "frames": 13},
	&"fx_lightning_bolt": {"file": "fx_lightning_bolt.png", "frames": 10},
	&"fx_fire_burst": {"file": "fx_fire_burst.png", "frames": 14},
	&"fx_spark_ring": {"file": "fx_spark_ring.png", "frames": 7},
	# 16 New BDragon1727 Animated Pixel VFX & Projectile Strips
	&"proj_ember_orb": {"file": "proj_ember_orb.png", "frames": 4},
	&"proj_moon_wave": {"file": "proj_moon_wave.png", "frames": 4},
	&"proj_feather_dart": {"file": "proj_feather_dart.png", "frames": 5},
	&"proj_arrow": {"file": "proj_arrow.png", "frames": 5},
	&"proj_deflected_bolt": {"file": "proj_deflected_bolt.png", "frames": 5},
	&"fx_flame_loop": {"file": "fx_flame_loop.png", "frames": 4},
	&"fx_flame_pillar": {"file": "fx_flame_pillar.png", "frames": 3},
	&"fx_fire_wall": {"file": "fx_fire_wall.png", "frames": 4},
	&"fx_crimson_wave": {"file": "fx_crimson_wave.png", "frames": 4},
	&"fx_explosion_32": {"file": "fx_explosion_32.png", "frames": 4},
	&"fx_shockwave_ring": {"file": "fx_shockwave_ring.png", "frames": 4},
	&"fx_ground_halo": {"file": "fx_ground_halo.png", "frames": 4},
	&"fx_glint_star": {"file": "fx_glint_star.png", "frames": 4},
	&"fx_dust_puff": {"file": "fx_dust_puff.png", "frames": 4},
	&"fx_boss_vortex": {"file": "fx_boss_vortex.png", "frames": 4},
	&"fx_sparkle_burst": {"file": "fx_sparkle_burst.png", "frames": 6},
}


class SpriteFx:
	extends RefCounted
	var sheet_id: StringName
	var pos: Vector2
	var vel: Vector2 = Vector2.ZERO
	var gravity: float = 0.0
	var facing: int = 1
	var angle: float = 0.0
	var scale: Vector2 = Vector2.ONE
	var age: float = 0.0
	var duration: float = 0.22
	var tint: Color = Color.WHITE
	var additive: bool = true
	var bounce_floor_y: float = FLOOR_Y - 2.0


class DelayedCut:
	extends RefCounted
	var delay: float = 0.08
	var pos: Vector2
	var angle: float = 0.0
	var length: float = 220.0
	var core_color: Color = Color.WHITE
	var glow_color: Color = Color.CYAN
	var facing: int = 1
	var burst_sparks: int = 8


class AdditiveCanvas:
	extends Node2D
	var owner_vfx: SlashVfx
	func _draw() -> void:
		if owner_vfx != null:
			owner_vfx._draw_pass(self, true)


var _sprite_fx: Array[SpriteFx] = []
var _vfx_sheets: Dictionary = {}
var _delayed_cuts: Array[DelayedCut] = []
var _additive_layer: AdditiveCanvas
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = DepthPlane.VFX_Z_INDEX
	texture_filter = TEXTURE_FILTER_NEAREST
	_rng.randomize()
	_load_vfx_sheets()

	_additive_layer = AdditiveCanvas.new()
	_additive_layer.owner_vfx = self
	_additive_layer.z_index = 2
	_additive_layer.texture_filter = TEXTURE_FILTER_NEAREST
	var add_mat := CanvasItemMaterial.new()
	add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
	_additive_layer.material = add_mat
	add_child(_additive_layer)

	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(_on_armor_clanged)
	CombatDirector.poise_broken.connect(_on_poise_broken)
	CombatDirector.ground_bounced.connect(_on_ground_bounced)
	CombatDirector.slam_impacted.connect(_on_slam_impacted)
	CombatDirector.wall_bounced.connect(_on_wall_bounced)
	CombatDirector.counter_break_triggered.connect(_on_counter_break)
	CombatDirector.back_break_triggered.connect(_on_back_break)
	CombatDirector.enemy_stepped.connect(_on_enemy_stepped)
	CombatDirector.blink_chased.connect(_on_blink_chased)
	CombatDirector.enemy_evaded.connect(_on_enemy_evaded)
	CombatDirector.anti_air_triggered.connect(_on_anti_air)
	CombatDirector.prop_shattered.connect(_on_prop_shattered)
	CombatDirector.enemy_defeated.connect(_on_enemy_defeated)
	CombatDirector.bamboo_sprung.connect(_on_bamboo_sprung)
	CombatDirector.player_healed.connect(_on_player_healed)
	CombatDirector.skill_casted.connect(_on_skill_casted)
	CombatDirector.item_used.connect(_on_item_used)
	CombatDirector.ultimate_casted.connect(_on_ultimate_casted)
	CombatDirector.blade_clashed.connect(_on_blade_clashed)
	CombatDirector.projectile_deflected.connect(_on_projectile_deflected)
	CombatDirector.elite_executed.connect(_on_elite_executed)
	CombatDirector.perfect_dodge_triggered.connect(_on_perfect_dodge)
	CombatDirector.reward_mob_defeated.connect(_on_reward_mob_defeated)
	CombatDirector.player_damaged.connect(_on_player_damaged)


func _load_vfx_sheets() -> void:
	_vfx_sheets.clear()
	for sheet_id: StringName in VFX_SHEET_DEFS.keys():
		var cfg: Dictionary = VFX_SHEET_DEFS[sheet_id]
		var full_path := VFX_DIR + String(cfg["file"])
		if ResourceLoader.exists(full_path):
			var tex := ResourceLoader.load(full_path) as Texture2D
			if tex != null:
				_vfx_sheets[sheet_id] = {
					"texture": tex,
					"frames": int(cfg["frames"]),
				}


func get_vfx_audit() -> Dictionary:
	var missing: Array[String] = []
	for sheet_id: StringName in VFX_SHEET_DEFS.keys():
		if not _vfx_sheets.has(sheet_id):
			missing.append(String(VFX_SHEET_DEFS[sheet_id]["file"]))
	return {
		"expected": VFX_SHEET_DEFS.size(),
		"loaded": _vfx_sheets.size(),
		"missing": missing,
	}


func _flash_scale() -> float:
	return SettingsManager.effective_flash_scale()


func _scaled_near_white(col: Color) -> Color:
	if col.r >= 0.95 and col.g >= 0.95 and col.b >= 0.95:
		return Color(col.r, col.g, col.b, col.a * _flash_scale())
	return col


func spawn_sprite_fx(
	sheet_id: StringName,
	world_pos: Vector2,
	facing: int = 1,
	scale_vec: Vector2 = Vector2.ONE,
	angle_rad: float = 0.0,
	dur: float = 0.22,
	tint: Color = Color.WHITE,
	additive: bool = true,
	vel: Vector2 = Vector2.ZERO,
	gravity: float = 0.0
) -> void:
	if not _vfx_sheets.has(sheet_id):
		return
	var sfx := SpriteFx.new()
	sfx.sheet_id = sheet_id
	sfx.pos = world_pos
	sfx.vel = vel
	sfx.gravity = gravity
	sfx.bounce_floor_y = clampf(maxf(FLOOR_Y, world_pos.y + 42.0), FLOOR_Y + DepthPlane.MIN_Z, FLOOR_Y + DepthPlane.MAX_Z) - 2.0
	sfx.facing = 1 if facing >= 0 else -1
	sfx.scale = scale_vec
	sfx.angle = angle_rad
	sfx.duration = maxf(0.06, dur)
	sfx.tint = tint
	sfx.additive = additive
	_sprite_fx.append(sfx)
	_redraw_both()


func _on_reward_mob_defeated(_enemy: Node, player_node: Node, world_pos: Vector2) -> void:
	spawn_sprite_fx(&"hit_star_explode", world_pos, 1, Vector2(2.4, 2.4), 0.0, 0.36, Color(1.0, 0.90, 0.36))
	spawn_sprite_fx(&"fx_explosion_32", world_pos, 1, Vector2(3.2, 3.2), 0.0, 0.32, Color(1.0, 0.92, 0.44))
	spawn_sprite_fx(&"fx_spark_ring", world_pos, 1, Vector2(2.2, 2.2), 0.0, 0.32, Color(0.36, 0.98, 0.74))
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 14, Color(1.0, 0.92, 0.42), Color(0.36, 0.98, 0.74))
	if player_node is Node2D:
		var p_pos := (player_node as Node2D).global_position + Vector2(0.0, -52.0)
		spawn_sprite_fx(&"fx_shockwave_ring", p_pos, 1, Vector2(3.4, 3.4), 0.0, 0.32, Color(1.0, 0.92, 0.45))


func _on_hit_visual(world_pos: Vector2, _dmg: int, facing: int, kind: StringName) -> void:
	match kind:
		&"iaido_beam":
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.60, 1.60), _rng.randf_range(-0.25, 0.25), 0.28, Color(1.0, 0.92, 0.62, 0.96))
			spawn_sprite_fx(&"slash_gold_beam", world_pos, facing, Vector2(2.4, 1.15), -0.06 * float(facing), 0.26, Color(1.0, 0.96, 0.78, 0.96))
			spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -34.0), facing, Vector2(1.5, 1.45), 0.0, 0.26, Color(1.0, 0.88, 0.46, 0.92))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 340.0, -140.0), 10, Color(1.0, 0.92, 0.56), Color(1.0, 0.42, 0.20))
			schedule_delayed_cut(world_pos + Vector2(float(facing) * 14.0, -10.0), -0.68 * float(facing), 240.0, Color(1.0, 0.98, 0.86), Color(1.0, 0.64, 0.18), facing, 0.065, 6)
			schedule_delayed_cut(world_pos + Vector2(-float(facing) * 8.0, 6.0), 0.78 * float(facing), 215.0, Color(1.0, 0.96, 0.80), Color(1.0, 0.34, 0.16), facing, 0.115, 6)
		&"flash_counter":
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.50, 1.50), 0.0, 0.26, Color(0.58, 0.98, 1.0, 0.96))
			spawn_sprite_fx(&"slash_cyan_pierce", world_pos, facing, Vector2(2.2, 1.15), -0.16 * float(facing), 0.24, Color(0.86, 1.0, 1.0, 0.98))
			spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -32.0), facing, Vector2(1.45, 1.5), 0.0, 0.28, Color(0.55, 0.96, 1.0, 0.95))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 300.0, -120.0), 10, Color(0.75, 0.98, 1.0), Color.WHITE)
			schedule_delayed_cut(world_pos + Vector2(0.0, -10.0), 0.62 * float(facing), 235.0, Color(0.96, 1.0, 1.0), Color(0.20, 0.92, 1.0), facing, 0.065, 6)
			schedule_delayed_cut(world_pos + Vector2(0.0, 8.0), -0.82 * float(facing), 205.0, Color.WHITE, Color(0.36, 0.86, 1.0), facing, 0.115, 6)
		&"phantom":
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.38, 1.38), _rng.randf_range(-0.4, 0.4), 0.25, Color(0.84, 0.56, 1.0, 0.95))
			spawn_sprite_fx(&"slash_phantom_pierce", world_pos, facing, Vector2(1.8, 1.15), -0.45 * float(facing), 0.22, Color(0.92, 0.76, 1.0, 0.94))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 280.0, -140.0), 9, Color(0.92, 0.78, 1.0), Color(0.58, 0.22, 0.96))
			schedule_delayed_cut(world_pos + Vector2(float(facing) * 8.0, -8.0), 0.68 * float(facing), 215.0, Color(0.98, 0.92, 1.0), Color(0.72, 0.32, 1.0), facing, 0.07, 6)
		&"crimson_exec":
			spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(1.50, 1.50), _rng.randf_range(-0.4, 0.4), 0.26, Color(1.0, 0.42, 0.38, 0.96))
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.42, 1.42), 0.15, 0.26, Color(1.0, 0.66, 0.36, 0.96))
			spawn_sprite_fx(&"fx_fire_burst", world_pos + Vector2(0.0, -6.0), facing, Vector2(1.65, 1.65), 0.0, 0.30, Color(1.0, 0.64, 0.28, 0.90))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 320.0, -170.0), 11, Color(1.0, 0.78, 0.42), Color(1.0, 0.22, 0.26))
			schedule_delayed_cut(world_pos + Vector2(0.0, -12.0), 0.76 * float(facing), 240.0, Color(1.0, 0.96, 0.88), Color(1.0, 0.24, 0.28), facing, 0.065, 6)
			schedule_delayed_cut(world_pos + Vector2(0.0, 8.0), -0.68 * float(facing), 220.0, Color(1.0, 0.92, 0.76), Color(1.0, 0.56, 0.20), facing, 0.115, 6)
		&"flurry":
			spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(1.10, 1.10), _rng.randf_range(-0.5, 0.5), 0.20, Color(1.0, 0.58, 0.38, 0.92))
			spawn_sprite_fx(&"fx_glint_star", world_pos, facing, Vector2(2.1, 2.1), _rng.randf_range(-0.5, 0.5), 0.18, Color(1.0, 0.84, 0.48, 0.94))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 240.0, -120.0), 7, Color(1.0, 0.86, 0.50), Color(1.0, 0.30, 0.24))
			schedule_delayed_cut(world_pos, _rng.randf_range(-0.95, 0.95), 175.0, Color(1.0, 0.96, 0.84), Color(1.0, 0.42, 0.20), facing, 0.075, 5)
		&"whirlwind":
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.05, 1.05), _rng.randf_range(-0.5, 0.5), 0.20, Color(0.62, 0.96, 1.0, 0.92))
			spawn_sprite_fx(&"fx_shockwave_ring", world_pos, facing, Vector2(2.4, 2.4), 0.0, 0.20, Color(0.45, 0.94, 1.0, 0.88))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 220.0, -150.0), 7, Color(0.70, 0.98, 1.0), Color(1.0, 0.78, 0.34))
		&"slam":
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.38, 1.38), 0.0, 0.25, Color(1.0, 0.76, 0.36, 0.96))
			spawn_sprite_fx(&"fx_explosion_32", world_pos, facing, Vector2(2.8, 2.8), 0.0, 0.24, Color(1.0, 0.58, 0.24, 0.94))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 180.0, 260.0), 10, Color(1.0, 0.78, 0.32), Color(1.0, 0.32, 0.20))
		&"launcher":
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.32, 1.32), -0.35 * float(facing), 0.24, Color(1.0, 0.84, 0.46, 0.96))
			spawn_sprite_fx(&"fx_shockwave_ring", world_pos, facing, Vector2(2.6, 2.2), -0.25 * float(facing), 0.22, Color(1.0, 0.82, 0.38, 0.90))
			spawn_sprite_fx(&"fx_glint_star", world_pos, facing, Vector2(2.5, 2.5), -0.5, 0.20, Color(1.0, 0.90, 0.50, 0.96))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 120.0, -360.0), 10, Color(1.0, 0.84, 0.38), Color(1.0, 0.38, 0.22))
		&"heavy":
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.26, 1.26), _rng.randf_range(-0.4, 0.4), 0.23, Color(1.0, 0.80, 0.44, 0.96))
			spawn_sprite_fx(&"fx_explosion_32", world_pos, facing, Vector2(2.6, 2.6), 0.0, 0.22, Color(1.0, 0.74, 0.36, 0.92))
			spawn_sprite_fx(&"fx_shockwave_ring", world_pos, facing, Vector2(2.4, 2.4), 0.0, 0.20, Color(1.0, 0.78, 0.40, 0.86))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 270.0, -145.0), 9, Color(1.0, 0.80, 0.34), Color(1.0, 0.38, 0.22))
		_:
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(0.84, 0.84), _rng.randf_range(-0.5, 0.5), 0.17, Color(0.62, 0.96, 1.0, 0.94))
			spawn_sprite_fx(&"fx_spark_ring", world_pos, facing, Vector2(2.3, 2.3), _rng.randf_range(-0.6, 0.6), 0.17, Color(0.76, 0.98, 1.0, 0.95))
			spawn_sprite_fx(&"fx_glint_star", world_pos, facing, Vector2(1.9, 1.9), _rng.randf_range(-0.5, 0.5), 0.16, Color(0.92, 1.0, 1.0, 0.96))
			spawn_spark_burst(world_pos, Vector2(float(facing) * 230.0, -95.0), 7, Color(0.92, 0.98, 1.0), Color(0.35, 0.90, 1.0))


func _on_armor_clanged(_target: Node, world_pos: Vector2, _dmg: int) -> void:
	spawn_sprite_fx(&"fx_spark_ring", world_pos, 1, Vector2(2.4, 2.4), 0.0, 0.18, Color(1.0, 0.86, 0.42, 0.96))
	spawn_sprite_fx(&"fx_glint_star", world_pos, 1, Vector2(1.9, 1.9), 0.0, 0.17, Color(1.0, 0.92, 0.58, 0.94))
	spawn_spark_burst(world_pos, Vector2(0.0, -140.0), 6, Color(1.0, 0.88, 0.50), Color(0.84, 0.60, 0.20))


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	spawn_sprite_fx(&"hit_star_explode", world_pos, 1, Vector2(1.75, 1.75), 0.0, 0.32, Color(1.0, 0.88, 0.40, 0.98))
	spawn_sprite_fx(&"fx_explosion_32", world_pos, 1, Vector2(3.8, 3.8), 0.0, 0.30, Color(1.0, 0.80, 0.28, 0.95))
	spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -40.0), 1, Vector2(1.5, 1.6), 0.0, 0.30, Color(1.0, 0.84, 0.36, 0.94))
	spawn_spark_burst(world_pos, Vector2(0.0, -220.0), 12, Color(1.0, 0.92, 0.50), Color(1.0, 0.56, 0.16))


func _on_ground_bounced(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.5)
	spawn_ground_crack(world_pos, 1.15)
	spawn_shockwave(world_pos + Vector2(0.0, -8.0), 124.0, Color(1.0, 0.72, 0.30), 0.28)


func _on_slam_impacted(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.95)
	spawn_ground_crack(world_pos, 1.60)
	spawn_slam_pillar(world_pos)
	spawn_shockwave(world_pos + Vector2(0.0, -6.0), 178.0, Color(1.0, 0.52, 0.22), 0.34)
	spawn_sprite_fx(&"fx_fire_burst", world_pos + Vector2(0.0, -24.0), 1, Vector2(2.4, 2.1), 0.0, 0.34, Color(1.0, 0.76, 0.34, 0.94))
	spawn_sprite_fx(&"fx_explosion_32", world_pos + Vector2(0.0, -18.0), 1, Vector2(4.0, 3.2), 0.0, 0.30, Color(1.0, 0.72, 0.32, 0.94))
	spawn_spark_burst(world_pos + Vector2(0.0, -10.0), Vector2(0.0, -290.0), 12, Color(1.0, 0.84, 0.38), Color(1.0, 0.34, 0.18))


func _on_wall_bounced(_target: Node, world_pos: Vector2, normal_x: float) -> void:
	spawn_impact_star(world_pos, 96.0, Color(1.0, 0.94, 0.74), Color(1.0, 0.56, 0.24), 0.24)
	spawn_shockwave(world_pos, 112.0, Color(0.95, 0.78, 0.45), 0.26)
	spawn_spark_burst(world_pos, Vector2(normal_x * 240.0, -150.0), 9, Color(1.0, 0.88, 0.56), Color(0.75, 0.82, 0.92))


func _on_counter_break(_target: Node, world_pos: Vector2) -> void:
	spawn_sprite_fx(&"hit_burst_ring", world_pos, 1, Vector2(1.55, 1.55), 0.0, 0.28, Color(1.0, 0.44, 0.34, 0.96))
	spawn_sprite_fx(&"fx_explosion_32", world_pos, 1, Vector2(3.4, 3.4), 0.0, 0.28, Color(1.0, 0.32, 0.28, 0.94))
	spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -36.0), 1, Vector2(1.4, 1.5), 0.0, 0.26, Color(1.0, 0.46, 0.34, 0.94))
	spawn_spark_burst(world_pos, Vector2(0.0, -220.0), 10, Color(1.0, 0.42, 0.32), Color(1.0, 0.88, 0.48))


func _on_back_break(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 98.0, Color(1.0, 0.96, 0.76), Color(1.0, 0.76, 0.20), 0.24)
	spawn_shockwave(world_pos, 100.0, Color(1.0, 0.82, 0.28), 0.24)


func _on_enemy_stepped(_player: Node, _target: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 90.0, Color(0.36, 0.96, 1.0), 0.24)
	spawn_spark_burst(world_pos, Vector2(0.0, 160.0), 7, Color(0.55, 0.98, 1.0), Color(1.0, 0.86, 0.36))


func _on_perfect_dodge(player: Node, _enemy: Node) -> void:
	if not (player is Node2D):
		return
	var center := (player as Node2D).global_position + Vector2(0.0, -52.0)
	spawn_shockwave(center, 162.0, Color(0.28, 0.96, 1.0), 0.36)
	spawn_glint_star(center + Vector2(0.0, -8.0), Color.WHITE, Color(0.26, 0.96, 1.0), 78.0, 0.30)
	spawn_sprite_fx(&"fx_spark_ring", center, 1, Vector2(3.1, 3.1), 0.0, 0.26, Color(0.45, 0.98, 1.0, 0.98))
	spawn_sprite_fx(&"fx_lightning_bolt", center + Vector2(0.0, -24.0), 1, Vector2(1.25, 1.35), 0.0, 0.24, Color(0.35, 0.96, 1.0, 0.92))
	spawn_spark_burst(center, Vector2(0.0, -140.0), 10, Color.WHITE, Color(0.24, 0.94, 1.0))


func _on_player_damaged(player: Node, _damage: int) -> void:
	if not (player is Node2D):
		return
	var pos := (player as Node2D).global_position + Vector2(0.0, -54.0)
	spawn_sprite_fx(&"hit_crimson_splash", pos, 1, Vector2(1.25, 1.25), _rng.randf_range(-0.5, 0.5), 0.24, Color(1.0, 0.24, 0.30, 0.96))
	spawn_sprite_fx(&"fx_shockwave_ring", pos, 1, Vector2(2.6, 2.6), 0.0, 0.22, Color(1.0, 0.28, 0.32, 0.90))
	spawn_spark_burst(pos, Vector2(0.0, -150.0), 9, Color(1.0, 0.72, 0.62), Color(1.0, 0.16, 0.22))


func spawn_dodge_burst(world_pos: Vector2, facing: int) -> void:
	var chest := world_pos + Vector2(-float(facing) * 12.0, -48.0)
	spawn_sprite_fx(&"fx_shockwave_ring", chest, facing, Vector2(2.1, 1.7), 0.0, 0.18, Color(0.34, 0.96, 1.0, 0.86))
	spawn_sprite_fx(&"slash_cyan_pierce", chest, facing, Vector2(1.35, 0.78), 0.0, 0.16, Color(0.55, 0.98, 1.0, 0.78))
	spawn_dust_ring(world_pos, 0.82)


func spawn_blink_streak(from_pos: Vector2, to_pos: Vector2, col: Color = Color(0.36, 0.96, 1.0, 0.95)) -> void:
	var mid := (from_pos + to_pos) * 0.5 + Vector2(0.0, -50.0)
	var ang := (to_pos - from_pos).angle()
	var dist_scale := clampf(from_pos.distance_to(to_pos) / 115.0, 1.3, 3.2)
	spawn_sprite_fx(&"slash_cyan_pierce", mid, 1, Vector2(dist_scale, 1.05), ang, 0.24, col)
	spawn_glint_star(from_pos + Vector2(0.0, -52.0), Color.WHITE, col, 64.0, 0.18)
	spawn_shockwave(to_pos + Vector2(0.0, -50.0), 86.0, col, 0.22)


func spawn_magma_pillar(world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_fire_burst", world_pos + Vector2(0.0, -44.0), 1, Vector2(2.6, 3.2), 0.0, 0.42, Color(1.0, 0.62, 0.22, 0.98))
	spawn_sprite_fx(&"fx_flame_pillar", world_pos + Vector2(0.0, -68.0), 1, Vector2(3.6, 5.2), 0.0, 0.40, Color(1.0, 0.82, 0.36, 0.96))
	spawn_sprite_fx(&"fx_explosion_32", world_pos + Vector2(0.0, -24.0), 1, Vector2(3.6, 2.8), 0.0, 0.32, Color(1.0, 0.52, 0.16, 0.94))
	spawn_dust_ring(world_pos, 1.55)
	spawn_spark_burst(world_pos + Vector2(0.0, -20.0), Vector2(0.0, -340.0), 12, Color(1.0, 0.90, 0.46), Color(1.0, 0.32, 0.14))


func spawn_gale_vortex(world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_boss_vortex", world_pos, 1, Vector2(4.6, 4.6), 0.0, 0.34, Color(0.45, 0.96, 1.0, 0.90))
	spawn_sprite_fx(&"fx_shockwave_ring", world_pos, 1, Vector2(4.2, 4.2), 0.0, 0.30, Color(0.68, 0.98, 1.0, 0.92))
	spawn_spark_burst(world_pos, Vector2(0.0, -180.0), 10, Color(0.86, 1.0, 1.0), Color(0.28, 0.88, 1.0))


func spawn_judgement_burst(world_pos: Vector2, facing: int = 1) -> void:
	spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(1.75, 1.75), _rng.randf_range(-0.6, 0.6), 0.30, Color(1.0, 0.24, 0.34, 0.98))
	spawn_sprite_fx(&"slash_crimson_arc", world_pos, facing, Vector2(2.3, 2.1), -0.65 * float(facing), 0.26, Color(1.0, 0.32, 0.42, 0.96))
	spawn_sprite_fx(&"slash_crimson_arc", world_pos, -facing, Vector2(2.2, 2.0), 0.72 * float(facing), 0.26, Color(1.0, 0.82, 0.56, 0.96))
	spawn_sprite_fx(&"fx_shockwave_ring", world_pos, 1, Vector2(3.2, 3.2), 0.0, 0.24, Color(1.0, 0.30, 0.42, 0.92))
	spawn_spark_burst(world_pos, Vector2(0.0, -190.0), 11, Color(1.0, 0.90, 0.82), Color(1.0, 0.18, 0.28))


func spawn_summon_portal(world_pos: Vector2, col: Color) -> void:
	spawn_sprite_fx(&"fx_boss_vortex", world_pos + Vector2(0.0, -48.0), 1, Vector2(3.2, 3.2), 0.0, 0.36, Color(col.r, col.g, col.b, 0.92))
	spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -68.0), 1, Vector2(1.3, 1.5), 0.0, 0.28, col)
	spawn_dust_ring(world_pos, 1.15)
	spawn_spark_burst(world_pos + Vector2(0.0, -40.0), Vector2(0.0, -210.0), 9, Color.WHITE, col)


func _on_blink_chased(_player: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	var mid := (from_pos + to_pos) * 0.5 + Vector2(0.0, -48.0)
	var ang := (to_pos - from_pos).angle()
	spawn_sprite_fx(&"slash_cyan_pierce", mid, 1, Vector2(2.2, 0.95), ang, 0.22, Color(0.68, 0.98, 1.0, 0.94))
	spawn_glint_star(from_pos + Vector2(0.0, -52.0), Color(0.96, 1.0, 1.0), Color(0.26, 0.92, 1.0), 56.0, 0.16)
	spawn_shockwave(to_pos + Vector2(0.0, -48.0), 68.0, Color(0.32, 0.96, 1.0), 0.20)


func _on_enemy_evaded(_enemy: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	var mid := (from_pos + to_pos) * 0.5 + Vector2(0.0, -52.0)
	var ang := (to_pos - from_pos).angle()
	spawn_sprite_fx(&"slash_crimson_pierce", mid, 1, Vector2(1.9, 0.90), ang, 0.20, Color(1.0, 0.36, 0.58, 0.92))
	spawn_glint_star(from_pos + Vector2(0.0, -56.0), Color(1.0, 0.92, 0.96), Color(1.0, 0.20, 0.44), 58.0, 0.18)
	spawn_shockwave(from_pos + Vector2(0.0, -52.0), 74.0, Color(1.0, 0.24, 0.48), 0.20)


func _on_anti_air(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 96.0, Color(0.96, 1.0, 1.0), Color(0.24, 0.94, 1.0), 0.24)
	spawn_shockwave(world_pos, 108.0, Color(0.32, 0.96, 1.0), 0.26)
	spawn_spark_burst(world_pos, Vector2(0.0, -250.0), 8, Color(0.65, 0.98, 1.0), Color(1.0, 0.92, 0.48))


func _on_prop_shattered(prop: Node, world_pos: Vector2, hit_dir: int) -> void:
	var kind := BreakableProp.PropKind.LANTERN_PILLAR
	if prop is BreakableProp:
		kind = (prop as BreakableProp).prop_kind
	if kind == BreakableProp.PropKind.SHOJI_SCREEN:
		spawn_dust_ring(world_pos, 1.4)
		spawn_spark_burst(world_pos, Vector2(float(hit_dir) * 200.0, -140.0), 9, Color(0.95, 0.93, 0.88), Color(0.74, 0.70, 0.62))
		return
	if kind == BreakableProp.PropKind.TEA_SHRINE:
		spawn_impact_star(world_pos, 72.0, Color(0.92, 1.0, 0.96), Color(0.36, 0.91, 0.71), 0.26)
		spawn_shockwave(world_pos, 96.0, Color(0.36, 0.91, 0.71), 0.28)
		spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 10, Color(0.88, 1.0, 0.94), Color(0.30, 0.86, 0.66))
		return
	var prop_floor_y := FLOOR_Y + DepthPlane.get_depth_z(prop)
	if kind == BreakableProp.PropKind.BRITTLE_WALL:
		spawn_dust_ring(Vector2(world_pos.x, prop_floor_y), 1.85)
		spawn_shockwave(world_pos, 118.0, Color(0.56, 0.92, 0.84), 0.30)
		spawn_spark_burst(world_pos, Vector2(float(hit_dir) * 220.0, -240.0), 14, Color(0.82, 0.80, 0.74), Color(0.48, 0.88, 0.80))
		spawn_spark_burst(Vector2(world_pos.x, prop_floor_y - 36.0), Vector2(float(hit_dir) * 140.0, -180.0), 10, Color(0.58, 0.56, 0.52), Color(0.32, 0.34, 0.38))
		return
	if kind == BreakableProp.PropKind.OIL_BRAZIER:
		spawn_sprite_fx(&"fx_fire_burst", Vector2(world_pos.x, prop_floor_y - 34.0), hit_dir, Vector2(2.4, 2.4), 0.0, 0.42, Color(1.0, 0.86, 0.48, 0.96))
		spawn_sprite_fx(&"fx_explosion_32", Vector2(world_pos.x, prop_floor_y - 24.0), hit_dir, Vector2(3.2, 3.2), 0.0, 0.30, Color(1.0, 0.62, 0.20, 0.94))
		spawn_spark_burst(world_pos, Vector2(float(hit_dir) * 160.0, -250.0), 10, Color(1.0, 0.92, 0.52), Color(1.0, 0.46, 0.12))
		return
	spawn_sprite_fx(&"fx_explosion_32", world_pos + Vector2(0.0, -12.0), hit_dir, Vector2(2.8, 2.8), 0.0, 0.28, Color(1.0, 0.74, 0.28, 0.94))
	spawn_dust_ring(Vector2(world_pos.x, prop_floor_y), 1.35)
	spawn_spark_burst(Vector2(world_pos.x, prop_floor_y - 46.0), Vector2(float(hit_dir) * 190.0, -280.0), 10, Color(1.0, 0.90, 0.48), Color(1.0, 0.48, 0.16))


func _on_bamboo_sprung(_actor: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 92.0, Color(0.36, 0.94, 0.64), 0.24)
	spawn_spark_burst(world_pos, Vector2(0.0, -290.0), 8, Color(0.84, 1.0, 0.90), Color(0.28, 0.78, 0.50))


func _on_player_healed(_amount: int, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 84.0, Color(0.36, 0.91, 0.71), 0.28)
	spawn_spark_burst(world_pos, Vector2(0.0, -190.0), 7, Color(0.86, 1.0, 0.94), Color(0.36, 0.91, 0.71))


func _on_skill_casted(actor: Node, _slot: StringName, skill_id: StringName, is_synergy: bool) -> void:
	if not (actor is Node2D):
		return
	var pos := (actor as Node2D).global_position + Vector2(0.0, -54.0)
	var meta := CustomComboManager.get_skill_meta(skill_id)
	var col: Color = meta.get("color", Color.CYAN)
	spawn_shockwave(pos, 132.0 if is_synergy else 96.0, col, 0.28)
	spawn_spark_burst(pos, Vector2(0.0, -160.0), 9 if is_synergy else 6, Color(1.0, 0.98, 0.90), col)
	if is_synergy:
		spawn_glint_star(pos, Color(1.0, 0.98, 0.86), Color(1.0, 0.78, 0.26), 88.0, 0.24)
	match skill_id:
		&"skill_thunder_flash":
			spawn_sprite_fx(&"fx_lightning_bolt", pos + Vector2(0.0, -24.0), 1, Vector2(1.5, 1.5), 0.0, 0.26, col)
		&"skill_dragon_ascend", &"skill_crimson_cleave", &"skill_meteor_drop":
			spawn_sprite_fx(&"fx_fire_burst", pos + Vector2(0.0, 12.0), 1, Vector2(1.9, 1.9), 0.0, 0.30, col)
		&"skill_moon_vortex", &"skill_blade_tempest":
			spawn_sprite_fx(&"hit_burst_ring", pos, 1, Vector2(1.55, 1.55), 0.0, 0.28, col)
		&"skill_phantom_barrage":
			spawn_sprite_fx(&"slash_phantom_arc", pos, 1, Vector2(1.7, 1.7), 0.0, 0.26, col)
		&"skill_iaido_judgement":
			spawn_sprite_fx(&"hit_star_explode", pos, 1, Vector2(1.5, 1.5), 0.0, 0.26, col)


func _on_item_used(actor: Node, item_id: StringName, _rem: int) -> void:
	if not (actor is Node2D):
		return
	var pos := (actor as Node2D).global_position + Vector2(0.0, -54.0)
	var meta := ProgressionManager.get_item_meta(item_id)
	var col: Color = meta.get("color", Color("54f0a8"))
	spawn_shockwave(pos, 148.0 if item_id == &"item_thunder_talisman" else 92.0, col, 0.28)
	spawn_spark_burst(pos, Vector2(0.0, -190.0), 8, Color(1.0, 0.98, 0.90), col)
	if item_id == &"item_thunder_talisman":
		spawn_sprite_fx(&"fx_fire_burst", pos + Vector2(0.0, 12.0), 1, Vector2(2.1, 2.1), 0.0, 0.34, col)
		spawn_sprite_fx(&"fx_lightning_bolt", pos + Vector2(0.0, -24.0), 1, Vector2(1.5, 1.6), 0.0, 0.28, Color("ffd866"))
	elif item_id == &"item_whetstone_oil":
		spawn_glint_star(pos, Color(1.0, 0.96, 0.80), col, 72.0, 0.26)
		spawn_sprite_fx(&"fx_fire_burst", pos, 1, Vector2(1.3, 1.3), 0.0, 0.26, col)
	elif item_id == &"item_wind_incense":
		spawn_sprite_fx(&"hit_burst_ring", pos, 1, Vector2(1.5, 1.5), 0.0, 0.26, col)


func _on_ultimate_casted(actor: Node, ult_id: StringName) -> void:
	if not (actor is Node2D):
		return
	var pos := (actor as Node2D).global_position + Vector2(0.0, -56.0)
	var meta := ProgressionManager.get_ultimate_meta(ult_id)
	var col: Color = meta.get("color", Color("ff4d6d"))
	spawn_shockwave(pos, 168.0, col, 0.36)
	spawn_glint_star(pos, Color.WHITE, col, 96.0, 0.28)
	spawn_spark_burst(pos, Vector2(0.0, -220.0), 12, Color(1.0, 0.98, 0.90), col)
	match ult_id:
		&"ult_ronin_flash":
			spawn_sprite_fx(&"fx_lightning_bolt", pos + Vector2(0.0, -28.0), 1, Vector2(1.7, 1.8), 0.0, 0.30, col)
		&"ult_boss_warden":
			spawn_sprite_fx(&"fx_fire_burst", pos + Vector2(0.0, 14.0), 1, Vector2(2.4, 2.2), 0.0, 0.38, col)
		&"ult_boss_kite":
			spawn_sprite_fx(&"hit_burst_ring", pos, 1, Vector2(1.85, 1.85), 0.0, 0.32, col)
		&"ult_boss_swordmaster":
			spawn_sprite_fx(&"slash_phantom_arc", pos, 1, Vector2(2.2, 2.2), 0.0, 0.34, col)
			spawn_sprite_fx(&"hit_crimson_splash", pos, 1, Vector2(1.8, 1.8), 0.0, 0.32, col)


func _on_blade_clashed(_player: Node, _enemy: Node, world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_spark_ring", world_pos, 1, Vector2(2.8, 2.8), 0.0, 0.22, Color(1.0, 0.92, 0.52, 0.98))
	spawn_sprite_fx(&"hit_star_explode", world_pos, 1, Vector2(1.50, 1.50), 0.0, 0.26, Color(1.0, 0.90, 0.56, 0.96))
	spawn_sprite_fx(&"fx_glint_star", world_pos, 1, Vector2(3.2, 3.2), 0.35, 0.24, Color(1.0, 0.96, 0.72, 0.98))
	spawn_spark_burst(world_pos, Vector2(0.0, -170.0), 12, Color(1.0, 0.96, 0.78), Color(1.0, 0.68, 0.20))


func _on_projectile_deflected(player: Node, _proj: Node, world_pos: Vector2) -> void:
	var facing := 1
	if player is PlayerController:
		facing = (player as PlayerController).runtime.facing
	spawn_sprite_fx(&"fx_spark_ring", world_pos, facing, Vector2(2.3, 2.3), 0.0, 0.20, Color(0.56, 0.98, 1.0, 0.98))
	spawn_sprite_fx(&"slash_cyan_pierce", world_pos, facing, Vector2(1.6, 0.9), -0.45 * float(facing), 0.20, Color(0.84, 1.0, 1.0, 0.96))
	spawn_spark_burst(world_pos, Vector2(float(facing) * 240.0, -110.0), 8, Color(0.84, 1.0, 1.0), Color(1.0, 0.88, 0.42))


func _on_elite_executed(_enemy: Node, world_pos: Vector2, facing: int, is_elite: bool = true) -> void:
	var scale_m := 1.0 if is_elite else 0.76
	spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(2.0, 2.0) * scale_m, 0.0, 0.40 if is_elite else 0.30, Color(1.0, 0.84, 0.46, 0.98))
	spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(2.0, 2.0) * scale_m, -0.22 * float(facing), 0.40 if is_elite else 0.30, Color(1.0, 0.34, 0.34, 0.98))
	spawn_sprite_fx(&"slash_crimson_pierce", world_pos, facing, Vector2(2.8, 1.4) * scale_m, -0.34 * float(facing), 0.36, Color(1.0, 0.88, 0.76, 0.98))
	spawn_sprite_fx(&"slash_gold_beam", world_pos, facing, Vector2(2.5, 1.2) * scale_m, 0.52 * float(facing), 0.34, Color(1.0, 0.84, 0.42, 0.96))
	spawn_spark_burst(world_pos, Vector2(float(facing) * 280.0, -160.0), 14 if is_elite else 9, Color(1.0, 0.92, 0.56), Color(1.0, 0.24, 0.28))
	if is_elite:
		spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -40.0), facing, Vector2(1.75, 1.80), 0.0, 0.36, Color(1.0, 0.52, 0.36, 0.95))
	schedule_delayed_cut(world_pos + Vector2(float(facing) * 16.0, -14.0), -0.78 * float(facing), 290.0 * scale_m, Color(1.0, 0.98, 0.88), Color(1.0, 0.24, 0.28), facing, 0.045, 6)
	schedule_delayed_cut(world_pos + Vector2(-float(facing) * 12.0, 10.0), 0.84 * float(facing), 265.0 * scale_m, Color(1.0, 0.96, 0.78), Color(1.0, 0.72, 0.22), facing, 0.095, 6)
	if is_elite:
		schedule_delayed_cut(world_pos, 0.06 * float(facing), 360.0, Color(1.0, 1.0, 0.92), Color(1.0, 0.26, 0.32), facing, 0.150, 7)


func _on_enemy_defeated(_enemy: Node, world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_explosion_32", world_pos, 1, Vector2(3.6, 3.6), 0.0, 0.32, Color(1.0, 0.42, 0.34, 0.96))
	spawn_sprite_fx(&"fx_dust_puff", world_pos, 1, Vector2(2.8, 2.8), 0.0, 0.38, Color(0.75, 0.65, 0.72, 0.82), false)
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 12, Color(1.0, 0.84, 0.42), Color(1.0, 0.30, 0.34))


func schedule_delayed_cut(
	world_pos: Vector2,
	angle: float,
	length: float,
	core_col: Color,
	glow_col: Color,
	facing: int,
	delay_sec: float = 0.08,
	sparks: int = 6
) -> void:
	var dc := DelayedCut.new()
	dc.pos = world_pos
	dc.angle = angle
	dc.length = length
	dc.core_color = core_col
	dc.glow_color = glow_col
	dc.facing = facing
	dc.delay = maxf(0.02, delay_sec)
	dc.burst_sparks = sparks
	_delayed_cuts.append(dc)


func get_pending_delayed_count() -> int:
	return _delayed_cuts.size()


func _process(delta: float) -> void:
	if _sprite_fx.is_empty() and _delayed_cuts.is_empty():
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)

	if not _delayed_cuts.is_empty():
		var cut_write := 0
		for cut_read in range(_delayed_cuts.size()):
			var dc := _delayed_cuts[cut_read]
			dc.delay -= real_delta
			if dc.delay <= 0.0:
				spawn_cut_line(dc.pos, dc.angle, dc.length, dc.core_color, dc.glow_color, 0.24)
				spawn_impact_star(dc.pos, 64.0, dc.core_color, dc.glow_color, 0.18)
				spawn_spark_burst(dc.pos, Vector2(float(dc.facing) * 190.0, -110.0), dc.burst_sparks, dc.core_color, dc.glow_color)
			else:
				_delayed_cuts[cut_write] = dc
				cut_write += 1
		_delayed_cuts.resize(cut_write)

	var sfx_write := 0
	for sfx_read in range(_sprite_fx.size()):
		var sfx := _sprite_fx[sfx_read]
		sfx.age += real_delta
		if sfx.age < sfx.duration:
			if sfx.vel != Vector2.ZERO or sfx.gravity != 0.0:
				sfx.pos += sfx.vel * real_delta
				sfx.vel.y += sfx.gravity * real_delta
				if sfx.pos.y >= sfx.bounce_floor_y and sfx.vel.y > 0.0:
					sfx.pos.y = sfx.bounce_floor_y
					sfx.vel.y = -sfx.vel.y * 0.30
					sfx.vel.x *= 0.65
			_sprite_fx[sfx_write] = sfx
			sfx_write += 1
	_sprite_fx.resize(sfx_write)
	_redraw_both()


func spawn_slash(world_rect: Rect2, facing: int, tag: StringName) -> void:
	var f := 1 if facing >= 0 else -1
	var pos := world_rect.get_center()
	var sx := clampf(world_rect.size.x / 110.0, 0.95, 2.5)
	var sy := clampf(world_rect.size.y / 78.0, 0.95, 2.2)
	match tag:
		&"launcher":
			spawn_sprite_fx(&"slash_gold_burst", pos + Vector2(0.0, -8.0), f, Vector2(1.45 * sx, 1.50), -0.45 * float(f), 0.24, Color(1.0, 0.96, 0.82, 0.96))
			spawn_spark_burst(Vector2(pos.x, minf(FLOOR_Y + DepthPlane.MAX_Z - 6.0, pos.y + 32.0)), Vector2(float(f) * 80.0, -320.0), 6, Color(1.0, 0.88, 0.45), Color(1.0, 0.40, 0.16))
		&"heavy", &"slam":
			spawn_sprite_fx(&"slash_gold_arc", pos, f, Vector2(1.55 * sx, 1.45 * sy), 0.15 * float(f) if tag == &"slam" else -0.10 * float(f), 0.25, Color(1.0, 0.95, 0.85, 0.95))
			if tag == &"heavy":
				spawn_spark_burst(pos, Vector2(float(f) * 240.0, -100.0), 6, Color(1.0, 0.84, 0.42), Color(1.0, 0.36, 0.14))
		&"iaido_beam":
			spawn_glint_star(Vector2(world_rect.position.x if f > 0 else world_rect.end.x, pos.y), Color(1.0, 1.0, 0.92), Color(1.0, 0.74, 0.22), 82.0, 0.24)
			spawn_sprite_fx(&"slash_gold_beam", pos, f, Vector2(2.65, 1.35), -0.68 * float(f), 0.28, Color(1.0, 0.98, 0.88, 0.96))
		&"phantom":
			spawn_sprite_fx(&"slash_phantom_arc", pos, f, Vector2(1.65, 1.50), -0.18 * float(f), 0.24, Color(0.94, 0.82, 1.0, 0.96))
			spawn_sprite_fx(&"slash_phantom_pierce", pos + Vector2(float(f) * 16.0, -4.0), f, Vector2(1.60, 1.25), -0.55 * float(f), 0.22, Color(0.98, 0.90, 1.0, 0.94))
		&"crimson_exec":
			spawn_sprite_fx(&"slash_crimson_arc", pos, f, Vector2(1.80, 1.65), -0.12 * float(f), 0.26, Color(1.0, 0.92, 0.88, 0.96))
			spawn_sprite_fx(&"slash_crimson_pierce", pos, f, Vector2(1.90, 1.30), -0.62 * float(f), 0.24, Color(1.0, 0.96, 0.90, 0.94))
		&"flurry":
			spawn_sprite_fx(&"slash_crimson_arc", pos, f, Vector2(1.42, 1.32), _rng.randf_range(-0.45, 0.45), 0.20, Color(1.0, 0.90, 0.82, 0.94))
		&"whirlwind":
			spawn_sprite_fx(&"slash_cyan_arc", pos, f, Vector2(1.55, 1.48), 0.35 * float(f), 0.22, Color(0.84, 0.98, 1.0, 0.95))
		&"otg_sweep":
			var sweep_y := clampf(world_rect.end.y, FLOOR_Y + DepthPlane.MIN_Z - 320.0, FLOOR_Y + DepthPlane.MAX_Z)
			spawn_sprite_fx(&"slash_gold_arc", Vector2(pos.x, sweep_y - 18.0), f, Vector2(1.50, 1.10), 0.55 * float(f), 0.22, Color(1.0, 0.94, 0.80, 0.94))
			spawn_spark_burst(Vector2(pos.x, sweep_y - 4.0), Vector2(float(f) * 240.0, -190.0), 6, Color(1.0, 0.86, 0.44), Color(1.0, 0.38, 0.16))
		&"flash_counter":
			spawn_sprite_fx(&"slash_cyan_pierce", pos, f, Vector2(2.45, 1.38), -0.68 * float(f), 0.26, Color(0.86, 1.0, 1.0, 0.98))
		&"light_up":
			spawn_sprite_fx(&"slash_cyan_up", pos, f, Vector2(1.26, 1.24), -0.20 * float(f), 0.18, Color(0.88, 0.98, 1.0, 0.94))
		&"light_thrust":
			spawn_sprite_fx(&"slash_cyan_pierce", pos, f, Vector2(1.48, 0.98), -0.72 * float(f), 0.18, Color(0.90, 0.99, 1.0, 0.94))
		_:
			spawn_sprite_fx(&"slash_cyan_arc", pos, f, Vector2(1.24, 1.16), _rng.randf_range(-0.22, 0.22), 0.17, Color(0.88, 0.98, 1.0, 0.92))


func spawn_glint_star(world_pos: Vector2, _core_col: Color, glow_col: Color, size_px: float = 48.0, dur: float = 0.18) -> void:
	var s := clampf(size_px / 28.0, 1.2, 4.2)
	var tint := glow_col.lightened(0.25)
	tint.a *= _flash_scale()
	spawn_sprite_fx(&"fx_glint_star", world_pos, 1, Vector2(s, s), _rng.randf_range(-0.4, 0.4), dur, tint)


func spawn_impact_star(world_pos: Vector2, size_px: float, _core_col: Color, glow_col: Color, dur: float) -> void:
	var s := clampf(size_px / 32.0, 1.3, 4.8)
	var tint := glow_col.lightened(0.2)
	tint.a *= _flash_scale()
	spawn_sprite_fx(&"fx_explosion_32", world_pos, 1, Vector2(s, s), _rng.randf_range(-0.35, 0.35), dur, tint)


func spawn_slam_pillar(world_pos: Vector2) -> void:
	var floor_y := clampf(world_pos.y, FLOOR_Y + DepthPlane.MIN_Z - 320.0, FLOOR_Y + DepthPlane.MAX_Z)
	var base := Vector2(world_pos.x, floor_y - 56.0)
	spawn_sprite_fx(&"fx_flame_pillar", base, 1, Vector2(3.8, 3.6), 0.0, 0.34, Color(1.0, 0.84, 0.46, 0.95))
	spawn_sprite_fx(&"fx_fire_burst", Vector2(world_pos.x, floor_y - 22.0), 1, Vector2(2.2, 1.8), 0.0, 0.32, Color(1.0, 0.68, 0.28, 0.92))


func spawn_charge_pulse(world_pos: Vector2, fully_ready: bool) -> void:
	var s := 2.9 if fully_ready else 2.0
	spawn_sprite_fx(&"fx_shockwave_ring", world_pos, 1, Vector2(s, s), 0.0, 0.22 if fully_ready else 0.16, Color(1.0, 0.92, 0.56) if fully_ready else Color(1.0, 0.72, 0.26))
	if fully_ready:
		spawn_glint_star(world_pos, Color(1.0, 1.0, 0.92), Color(1.0, 0.78, 0.22), 78.0, 0.24)


func spawn_cut_line(world_pos: Vector2, angle: float, length: float, _core_col: Color, glow_col: Color, dur: float) -> void:
	var sx := clampf(length / 130.0, 1.1, 3.2)
	var sheet := &"slash_crimson_pierce" if glow_col.r > glow_col.b + 0.2 else &"slash_cyan_pierce"
	spawn_sprite_fx(sheet, world_pos, 1, Vector2(sx, 0.95), angle, dur, glow_col.lightened(0.25))


func spawn_shockwave(world_pos: Vector2, max_radius: float, col: Color, dur: float) -> void:
	var s := clampf(max_radius / 26.0, 1.8, 6.2)
	spawn_sprite_fx(&"fx_shockwave_ring", world_pos, 1, Vector2(s, s), 0.0, dur, col.lightened(0.18))


func spawn_ground_crack(world_pos: Vector2, scale_f: float) -> void:
	var pos := Vector2(world_pos.x, minf(world_pos.y, FLOOR_Y + DepthPlane.MAX_Z) - 6.0)
	spawn_sprite_fx(&"fx_ground_halo", pos, 1, Vector2(3.0 * scale_f, 1.8 * scale_f), 0.0, 0.52, Color(1.0, 0.68, 0.30, 0.88))
	spawn_sprite_fx(&"fx_dust_puff", pos, 1, Vector2(2.6 * scale_f, 1.5 * scale_f), 0.0, 0.45, Color(0.55, 0.52, 0.58, 0.72), false)


func spawn_air_jump_ring(world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_ground_halo", world_pos + Vector2(0.0, -4.0), 1, Vector2(2.6, 1.6), 0.0, 0.24, Color(0.42, 0.96, 1.0, 0.95))
	spawn_spark_burst(world_pos, Vector2(0.0, 110.0), 5, Color(0.82, 0.98, 1.0), Color(0.30, 0.88, 1.0))


func spawn_ink_splatter(origin: Vector2, bias_vel: Vector2, count: int = 6, include_crimson: bool = false) -> void:
	var capped := mini(count, 8)
	for i in range(capped):
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(95.0, 290.0)
		var vel := Vector2(cos(ang), sin(ang)) * spd + bias_vel * _rng.randf_range(0.30, 0.75)
		var col := Color(0.90, 0.20, 0.26, 0.88) if (include_crimson and i % 3 == 0) else Color(0.14, 0.16, 0.24, 0.82)
		spawn_sprite_fx(&"fx_dust_puff", origin, 1, Vector2(0.75, 0.75), ang, _rng.randf_range(0.22, 0.38), col, false, vel, 720.0)


func spawn_spawn_smoke(world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_dust_puff", world_pos + Vector2(0.0, -28.0), 1, Vector2(2.8, 2.8), 0.0, 0.36, Color(0.62, 0.76, 0.94, 0.80), false)
	spawn_spark_burst(world_pos + Vector2(0.0, -28.0), Vector2(0.0, -120.0), 4, Color(0.62, 0.78, 0.96), Color(0.28, 0.40, 0.62))


func spawn_spark_burst(origin: Vector2, bias_vel: Vector2, count: int, col_a: Color, col_b: Color) -> void:
	col_a = _scaled_near_white(col_a)
	col_b = _scaled_near_white(col_b)
	var capped := mini(maxi(2, int(ceil(float(count) * 0.55))), 12)
	for i in range(capped):
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(110.0, 380.0)
		var vel := Vector2(cos(ang), sin(ang)) * spd + bias_vel * _rng.randf_range(0.40, 0.90)
		var col := col_a if i % 2 == 0 else col_b
		var s := _rng.randf_range(1.1, 1.8)
		spawn_sprite_fx(&"fx_sparkle_burst", origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0)), 1, Vector2(s, s), ang, _rng.randf_range(0.20, 0.38), col, true, vel, 820.0)


func spawn_dust_ring(world_pos: Vector2, scale_factor: float = 1.0) -> void:
	var base := Vector2(world_pos.x, minf(world_pos.y, FLOOR_Y + DepthPlane.MAX_Z) - 10.0)
	for side: int in [-1, 1]:
		spawn_sprite_fx(
			&"fx_dust_puff",
			base + Vector2(float(side) * 20.0 * scale_factor, 0.0),
			side,
			Vector2(1.9 * scale_factor, 1.2 * scale_factor),
			0.0,
			0.32,
			Color(0.84, 0.88, 0.94, 0.78),
			false,
			Vector2(float(side) * 95.0 * scale_factor, -16.0),
			0.0
		)


func spawn_telegraph_glint(world_pos: Vector2) -> void:
	spawn_sprite_fx(&"fx_glint_star", world_pos, 1, Vector2(2.6, 2.6), 0.0, 0.28, Color(1.0, 0.24, 0.32, 0.98))
	spawn_sprite_fx(&"fx_shockwave_ring", world_pos, 1, Vector2(2.2, 2.2), 0.0, 0.24, Color(1.0, 0.36, 0.42, 0.90))


func clear_all() -> void:
	_sprite_fx.clear()
	_delayed_cuts.clear()
	_redraw_both()


func _redraw_both() -> void:
	queue_redraw()
	if _additive_layer != null:
		_additive_layer.queue_redraw()


func _draw() -> void:
	_draw_pass(self, false)


func _draw_pass(canvas: Node2D, want_additive: bool) -> void:
	for sfx: SpriteFx in _sprite_fx:
		if sfx.additive != want_additive:
			continue
		var info: Dictionary = _vfx_sheets.get(sfx.sheet_id, {})
		if info.is_empty():
			continue
		var tex: Texture2D = info["texture"]
		var frames: int = int(info["frames"])
		var t: float = clampf(sfx.age / sfx.duration, 0.0, 0.999)
		var f_idx: int = clampi(int(floor(t * float(frames))), 0, frames - 1)
		var cell_w := float(tex.get_width()) / float(frames)
		var cell_h := float(tex.get_height())
		var src := Rect2(float(f_idx) * cell_w, 0.0, cell_w, cell_h)
		var fade := 1.0 if t < 0.72 else clampf((1.0 - t) / 0.28, 0.0, 1.0)
		var pop := lerpf(0.88, 1.08, minf(1.0, t * 2.2))
		var mod := Color(sfx.tint.r, sfx.tint.g, sfx.tint.b, sfx.tint.a * fade)
		canvas.draw_set_transform(sfx.pos, sfx.angle, Vector2(float(sfx.facing) * sfx.scale.x * pop, sfx.scale.y * pop))
		canvas.draw_texture_rect_region(tex, Rect2(-cell_w * 0.5, -cell_h * 0.5, cell_w, cell_h), src, mod)
	canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
