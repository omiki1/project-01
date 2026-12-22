class_name SlashVfx
extends Node2D

const FLOOR_Y := 560.0
const HAZE := preload("res://assets/arena/glow.tres")
const VFX_DIR := "res://assets/vfx/"

## 16 curated CC0 animated VFX sprite strips loaded at startup (0 scene-tree churn).
const VFX_SHEET_DEFS: Dictionary = {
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
}

class SpriteFx:
	extends RefCounted
	var sheet_id: StringName
	var pos: Vector2
	var facing: int = 1
	var angle: float = 0.0
	var scale: Vector2 = Vector2.ONE
	var age: float = 0.0
	var duration: float = 0.22
	var tint: Color = Color.WHITE

class ActiveEffect:
	extends RefCounted
	var kind: StringName
	var rect: Rect2
	var facing: int = 1
	var pos: Vector2
	var angle: float = 0.0
	var age: float = 0.0
	var duration: float = 0.16
	var primary_color: Color = Color.WHITE
	var secondary_color: Color = Color.CYAN
	var glow_color: Color = Color(0.2, 0.8, 1.0, 0.34)
	var scale_factor: float = 1.0


class SparkParticle:
	extends RefCounted
	var pos: Vector2
	var vel: Vector2
	var color: Color
	var size: float = 2.4
	var age: float = 0.0
	var duration: float = 0.30
	var gravity: float = 960.0


class DebrisChunk:
	extends RefCounted
	var pos: Vector2
	var vel: Vector2
	var rot: float = 0.0
	var ang_vel: float = 0.0
	var half_size: Vector2 = Vector2(8.0, 3.5)
	var color: Color = Color(0.54, 0.18, 0.20)
	var edge_color: Color = Color(1.0, 0.72, 0.32)
	var age: float = 0.0
	var duration: float = 0.58


class InkDroplet:
	extends RefCounted
	var pos: Vector2
	var vel: Vector2
	var radius: float = 5.0
	var color: Color = Color(0.05, 0.07, 0.12, 0.92)
	var age: float = 0.0
	var duration: float = 0.40


class DelayedCut:
	extends RefCounted
	var delay: float = 0.08
	var pos: Vector2
	var angle: float = 0.0
	var length: float = 220.0
	var core_color: Color = Color.WHITE
	var glow_color: Color = Color.CYAN
	var facing: int = 1
	var burst_sparks: int = 10


class AdditiveCanvas:
	extends Node2D
	var owner_vfx: SlashVfx
	func _draw() -> void:
		if owner_vfx != null:
			owner_vfx._draw_additive(self)


var _effects: Array[ActiveEffect] = []
var _sprite_fx: Array[SpriteFx] = []
var _vfx_sheets: Dictionary = {}
var _sparks: Array[SparkParticle] = []
var _debris: Array[DebrisChunk] = []
var _ink_drops: Array[InkDroplet] = []
var _delayed_cuts: Array[DelayedCut] = []
var _additive_layer: AdditiveCanvas
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	z_index = 24
	_rng.randomize()
	_load_vfx_sheets()

	_additive_layer = AdditiveCanvas.new()
	_additive_layer.owner_vfx = self
	_additive_layer.z_index = 2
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


func spawn_sprite_fx(
	sheet_id: StringName,
	world_pos: Vector2,
	facing: int = 1,
	scale_vec: Vector2 = Vector2.ONE,
	angle_rad: float = 0.0,
	dur: float = 0.22,
	tint: Color = Color.WHITE
) -> void:
	if not _vfx_sheets.has(sheet_id):
		return
	var sfx := SpriteFx.new()
	sfx.sheet_id = sheet_id
	sfx.pos = world_pos
	sfx.facing = 1 if facing >= 0 else -1
	sfx.scale = scale_vec
	sfx.angle = angle_rad
	sfx.duration = maxf(0.06, dur)
	sfx.tint = tint
	_sprite_fx.append(sfx)
	_redraw_both()


func _on_reward_mob_defeated(_enemy: Node, player_node: Node, world_pos: Vector2) -> void:
	spawn_sprite_fx(&"hit_star_explode", world_pos, 1, Vector2(2.3, 2.3), 0.0, 0.34, Color(1.0, 0.90, 0.36))
	spawn_sprite_fx(&"fx_spark_ring", world_pos, 1, Vector2(2.1, 2.1), 0.0, 0.30, Color(0.36, 0.98, 0.74))
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 26, Color(1.0, 0.92, 0.42), Color(0.36, 0.98, 0.74))
	if player_node is Node2D:
		var p_pos := (player_node as Node2D).global_position + Vector2(0.0, -52.0)
		spawn_sprite_fx(&"fx_spark_ring", p_pos, 1, Vector2(1.9, 1.9), 0.0, 0.28, Color(1.0, 0.92, 0.45))


func _on_hit_visual(world_pos: Vector2, _dmg: int, facing: int, kind: StringName) -> void:
	match kind:
		&"iaido_beam":
			spawn_impact_star(world_pos, 86.0, Color(1.0, 0.96, 0.78), Color(1.0, 0.58, 0.18), 0.24)
			spawn_cut_line(world_pos, -0.06 * float(facing), 360.0, Color(1.0, 1.0, 0.90), Color(1.0, 0.70, 0.22), 0.28)
			spawn_cut_line(world_pos, 0.44 * float(facing), 210.0, Color(1.0, 0.94, 0.78), Color(1.0, 0.32, 0.16), 0.24)
			spawn_shockwave(world_pos, 118.0, Color(1.0, 0.76, 0.28), 0.28)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 390.0, -165.0), 18, Color(1.0, 0.92, 0.56), Color(1.0, 0.42, 0.20))
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.45, 1.45), _rng.randf_range(-0.3, 0.3), 0.28, Color(1.0, 0.92, 0.64, 0.95))
			spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -34.0), facing, Vector2(1.5, 1.45), 0.0, 0.26, Color(1.0, 0.88, 0.46, 0.90))
			# Delayed anime Judgement-Cut secondary cross-slashing detonation
			schedule_delayed_cut(world_pos + Vector2(float(facing) * 14.0, -10.0), -0.68 * float(facing), 240.0, Color(1.0, 0.98, 0.86), Color(1.0, 0.64, 0.18), facing, 0.065, 10)
			schedule_delayed_cut(world_pos + Vector2(-float(facing) * 8.0, 6.0), 0.78 * float(facing), 215.0, Color(1.0, 0.96, 0.80), Color(1.0, 0.34, 0.16), facing, 0.115, 10)
			spawn_ink_splatter(world_pos, Vector2(float(facing) * 280.0, -110.0), 10, false)
		&"flash_counter":
			spawn_impact_star(world_pos, 88.0, Color(1.0, 1.0, 1.0), Color(0.24, 0.96, 1.0), 0.24)
			spawn_cut_line(world_pos, -0.16 * float(facing), 310.0, Color(1.0, 1.0, 1.0), Color(0.22, 0.96, 1.0), 0.26)
			spawn_shockwave(world_pos, 114.0, Color(0.45, 0.98, 1.0), 0.26)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 340.0, -130.0), 18, Color(0.75, 0.98, 1.0), Color(1.0, 1.0, 1.0))
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.38, 1.38), 0.0, 0.26, Color(0.58, 0.98, 1.0, 0.96))
			spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -32.0), facing, Vector2(1.45, 1.5), 0.0, 0.28, Color(0.55, 0.96, 1.0, 0.95))
			# Delayed electric cyan cross-tears
			schedule_delayed_cut(world_pos + Vector2(0.0, -10.0), 0.62 * float(facing), 235.0, Color(0.96, 1.0, 1.0), Color(0.20, 0.92, 1.0), facing, 0.065, 9)
			schedule_delayed_cut(world_pos + Vector2(0.0, 8.0), -0.82 * float(facing), 205.0, Color(1.0, 1.0, 1.0), Color(0.36, 0.86, 1.0), facing, 0.115, 9)
		&"phantom":
			spawn_impact_star(world_pos, 78.0, Color(0.96, 0.86, 1.0), Color(0.70, 0.28, 1.0), 0.22)
			spawn_cut_line(world_pos, -0.45 * float(facing), 255.0, Color(0.98, 0.92, 1.0), Color(0.72, 0.30, 1.0), 0.24)
			spawn_shockwave(world_pos, 102.0, Color(0.74, 0.34, 1.0), 0.24)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 310.0, -155.0), 16, Color(0.92, 0.78, 1.0), Color(0.58, 0.22, 0.96))
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.25, 1.25), _rng.randf_range(-0.4, 0.4), 0.25, Color(0.84, 0.56, 1.0, 0.95))
			schedule_delayed_cut(world_pos + Vector2(float(facing) * 8.0, -8.0), 0.68 * float(facing), 215.0, Color(0.98, 0.92, 1.0), Color(0.72, 0.32, 1.0), facing, 0.07, 9)
		&"crimson_exec":
			spawn_impact_star(world_pos, 92.0, Color(1.0, 0.92, 0.86), Color(1.0, 0.20, 0.28), 0.26)
			spawn_cut_line(world_pos, -0.32 * float(facing), 330.0, Color(1.0, 0.96, 0.90), Color(1.0, 0.22, 0.28), 0.28)
			spawn_shockwave(world_pos, 128.0, Color(1.0, 0.26, 0.28), 0.28)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 360.0, -190.0), 20, Color(1.0, 0.78, 0.42), Color(1.0, 0.22, 0.26))
			spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(1.35, 1.35), _rng.randf_range(-0.4, 0.4), 0.26, Color(1.0, 0.42, 0.38, 0.92))
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.32, 1.32), 0.15, 0.26, Color(1.0, 0.66, 0.36, 0.95))
			spawn_sprite_fx(&"fx_fire_burst", world_pos + Vector2(0.0, -6.0), facing, Vector2(1.6, 1.6), 0.0, 0.30, Color(1.0, 0.64, 0.28, 0.86))
			schedule_delayed_cut(world_pos + Vector2(0.0, -12.0), 0.76 * float(facing), 240.0, Color(1.0, 0.96, 0.88), Color(1.0, 0.24, 0.28), facing, 0.065, 10)
			schedule_delayed_cut(world_pos + Vector2(0.0, 8.0), -0.68 * float(facing), 220.0, Color(1.0, 0.92, 0.76), Color(1.0, 0.56, 0.20), facing, 0.115, 10)
			spawn_ink_splatter(world_pos, Vector2(float(facing) * 290.0, -140.0), 12, true)
		&"flurry":
			spawn_impact_star(world_pos, 68.0, Color(1.0, 0.95, 0.80), Color(1.0, 0.36, 0.26), 0.19)
			spawn_cut_line(world_pos, _rng.randf_range(-0.85, 0.85), 195.0, Color(1.0, 0.96, 0.84), Color(1.0, 0.38, 0.22), 0.21)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 260.0, -140.0), 12, Color(1.0, 0.86, 0.50), Color(1.0, 0.30, 0.24))
			spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(0.95, 0.95), _rng.randf_range(-0.5, 0.5), 0.20, Color(1.0, 0.52, 0.36, 0.85))
			schedule_delayed_cut(world_pos, _rng.randf_range(-0.95, 0.95), 175.0, Color(1.0, 0.96, 0.84), Color(1.0, 0.42, 0.20), facing, 0.075, 8)
		&"whirlwind":
			spawn_impact_star(world_pos, 60.0, Color(0.94, 0.99, 1.0), Color(0.26, 0.90, 1.0), 0.18)
			spawn_cut_line(world_pos, -0.35 * float(facing), 165.0, Color(0.96, 1.0, 1.0), Color(0.28, 0.88, 1.0), 0.19)
			spawn_shockwave(world_pos, 78.0, Color(0.42, 0.92, 1.0), 0.20)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 240.0, -165.0), 12, Color(0.70, 0.98, 1.0), Color(1.0, 0.78, 0.34))
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(0.92, 0.92), _rng.randf_range(-0.5, 0.5), 0.20, Color(0.62, 0.96, 1.0, 0.90))
		&"slam":
			spawn_impact_star(world_pos, 82.0, Color(1.0, 0.92, 0.62), Color(1.0, 0.32, 0.18), 0.22)
			spawn_cut_line(world_pos, 0.95 * float(facing), 210.0, Color(1.0, 0.92, 0.65), Color(1.0, 0.30, 0.18), 0.24)
			spawn_shockwave(world_pos, 106.0, Color(1.0, 0.65, 0.24), 0.26)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 200.0, 290.0), 16, Color(1.0, 0.78, 0.32), Color(1.0, 0.32, 0.20))
			spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.28, 1.28), 0.0, 0.25, Color(1.0, 0.76, 0.36, 0.94))
		&"launcher":
			spawn_impact_star(world_pos, 72.0, Color(1.0, 0.94, 0.68), Color(1.0, 0.45, 0.22), 0.20)
			spawn_cut_line(world_pos, -1.14 * float(facing), 195.0, Color(1.0, 0.95, 0.70), Color(1.0, 0.42, 0.22), 0.22)
			spawn_shockwave(world_pos, 92.0, Color(1.0, 0.76, 0.30), 0.22)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 120.0, -370.0), 14, Color(1.0, 0.84, 0.38), Color(1.0, 0.38, 0.22))
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.08, 1.08), -0.35 * float(facing), 0.22, Color(1.0, 0.84, 0.46, 0.92))
		&"heavy":
			spawn_impact_star(world_pos, 68.0, Color(1.0, 0.90, 0.62), Color(1.0, 0.44, 0.22), 0.19)
			spawn_cut_line(world_pos, 0.32 * float(facing), 175.0, Color(1.0, 0.92, 0.68), Color(1.0, 0.42, 0.22), 0.20)
			spawn_shockwave(world_pos, 78.0, Color(1.0, 0.70, 0.28), 0.20)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 280.0, -145.0), 12, Color(1.0, 0.80, 0.34), Color(1.0, 0.38, 0.22))
			spawn_sprite_fx(&"hit_burst_ring", world_pos, facing, Vector2(1.02, 1.02), _rng.randf_range(-0.4, 0.4), 0.21, Color(1.0, 0.80, 0.44, 0.92))
			spawn_ink_splatter(world_pos, Vector2(float(facing) * 220.0, -120.0), 7, false)
		_:
			spawn_impact_star(world_pos, 46.0, Color(0.95, 0.99, 1.0), Color(0.32, 0.92, 1.0), 0.14)
			spawn_cut_line(world_pos, _rng.randf_range(-0.48, 0.48), 125.0, Color(0.96, 0.99, 1.0), Color(0.36, 0.92, 1.0), 0.16)
			spawn_spark_burst(world_pos, Vector2(float(facing) * 220.0, -95.0), 9, Color(0.88, 0.98, 1.0), Color(0.35, 0.90, 1.0))
			spawn_sprite_fx(&"fx_spark_ring", world_pos, facing, Vector2(2.0, 2.0), _rng.randf_range(-0.6, 0.6), 0.16, Color(0.68, 0.98, 1.0, 0.92))


func _on_armor_clanged(_target: Node, world_pos: Vector2, _dmg: int) -> void:
	spawn_impact_star(world_pos, 54.0, Color(1.0, 0.90, 0.52), Color(0.88, 0.62, 0.20), 0.16)
	spawn_shockwave(world_pos, 58.0, Color(0.94, 0.74, 0.32), 0.18)
	spawn_spark_burst(world_pos, Vector2(0.0, -150.0), 10, Color(1.0, 0.88, 0.50), Color(0.84, 0.60, 0.20))
	spawn_sprite_fx(&"fx_spark_ring", world_pos, 1, Vector2(2.4, 2.4), 0.0, 0.18, Color(1.0, 0.86, 0.42, 0.95))


func _on_poise_broken(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 132.0, Color(1.0, 0.96, 0.68), Color(1.0, 0.68, 0.16), 0.32)
	spawn_shockwave(world_pos, 152.0, Color(1.0, 0.84, 0.26), 0.34)
	spawn_spark_burst(world_pos, Vector2(0.0, -230.0), 24, Color(1.0, 0.92, 0.50), Color(1.0, 0.56, 0.16))
	spawn_sprite_fx(&"hit_star_explode", world_pos, 1, Vector2(1.65, 1.65), 0.0, 0.32, Color(1.0, 0.88, 0.40, 0.98))
	spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -40.0), 1, Vector2(1.5, 1.6), 0.0, 0.30, Color(1.0, 0.84, 0.36, 0.92))


func _on_ground_bounced(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.5)
	spawn_ground_crack(world_pos, 1.15)
	spawn_shockwave(world_pos + Vector2(0.0, -8.0), 124.0, Color(1.0, 0.72, 0.30), 0.28)


func _on_slam_impacted(_target: Node, world_pos: Vector2) -> void:
	spawn_dust_ring(world_pos, 1.95)
	spawn_ground_crack(world_pos, 1.60)
	spawn_slam_pillar(world_pos)
	spawn_shockwave(world_pos + Vector2(0.0, -6.0), 178.0, Color(1.0, 0.52, 0.22), 0.34)
	spawn_shockwave(world_pos + Vector2(0.0, -4.0), 115.0, Color(1.0, 0.90, 0.52), 0.24)
	spawn_spark_burst(world_pos + Vector2(0.0, -10.0), Vector2(0.0, -320.0), 24, Color(1.0, 0.84, 0.38), Color(1.0, 0.34, 0.18))
	spawn_sprite_fx(&"fx_fire_burst", world_pos + Vector2(0.0, -24.0), 1, Vector2(2.3, 2.0), 0.0, 0.34, Color(1.0, 0.76, 0.34, 0.90))


func _on_wall_bounced(_target: Node, world_pos: Vector2, normal_x: float) -> void:
	spawn_impact_star(world_pos, 96.0, Color(1.0, 0.94, 0.74), Color(1.0, 0.56, 0.24), 0.24)
	spawn_shockwave(world_pos, 112.0, Color(0.95, 0.78, 0.45), 0.26)
	spawn_spark_burst(world_pos, Vector2(normal_x * 270.0, -165.0), 18, Color(1.0, 0.88, 0.56), Color(0.75, 0.82, 0.92))


func _on_counter_break(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 122.0, Color(1.0, 0.92, 0.86), Color(1.0, 0.24, 0.22), 0.28)
	spawn_shockwave(world_pos, 138.0, Color(1.0, 0.30, 0.26), 0.30)
	spawn_spark_burst(world_pos, Vector2(0.0, -240.0), 20, Color(1.0, 0.42, 0.32), Color(1.0, 0.88, 0.48))
	spawn_sprite_fx(&"hit_burst_ring", world_pos, 1, Vector2(1.45, 1.45), 0.0, 0.28, Color(1.0, 0.44, 0.34, 0.96))
	spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -36.0), 1, Vector2(1.4, 1.5), 0.0, 0.26, Color(1.0, 0.46, 0.34, 0.94))


func _on_back_break(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 98.0, Color(1.0, 0.96, 0.76), Color(1.0, 0.76, 0.20), 0.24)
	spawn_shockwave(world_pos, 100.0, Color(1.0, 0.82, 0.28), 0.24)


func _on_enemy_stepped(_player: Node, _target: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 90.0, Color(0.36, 0.96, 1.0), 0.24)
	spawn_spark_burst(world_pos, Vector2(0.0, 180.0), 14, Color(0.55, 0.98, 1.0), Color(1.0, 0.86, 0.36))


func _on_perfect_dodge(player: Node, _enemy: Node) -> void:
	if not (player is Node2D):
		return
	var center := (player as Node2D).global_position + Vector2(0.0, -52.0)
	spawn_shockwave(center, 142.0, Color(0.28, 0.96, 1.0), 0.34)
	spawn_shockwave(center, 74.0, Color(0.92, 0.99, 1.0), 0.22)
	spawn_glint_star(center + Vector2(0.0, -8.0), Color(1.0, 1.0, 1.0), Color(0.26, 0.96, 1.0), 66.0, 0.28)
	spawn_sprite_fx(&"fx_spark_ring", center, 1, Vector2(2.6, 2.6), 0.0, 0.24, Color(0.45, 0.98, 1.0, 0.95))


func _on_blink_chased(_player: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"blink_warp"
	fx.pos = from_pos
	fx.rect = Rect2(to_pos, Vector2.ZERO)
	fx.duration = 0.24
	fx.primary_color = Color(0.94, 0.99, 1.0, 0.95)
	fx.secondary_color = Color(0.24, 0.92, 1.0, 0.70)
	fx.glow_color = Color(0.14, 0.64, 1.0, 0.32)
	_effects.append(fx)
	spawn_glint_star(from_pos + Vector2(0.0, -52.0), Color(0.96, 1.0, 1.0), Color(0.26, 0.92, 1.0), 56.0, 0.16)
	spawn_shockwave(to_pos + Vector2(0.0, -48.0), 68.0, Color(0.32, 0.96, 1.0), 0.20)
	_redraw_both()


func _on_enemy_evaded(_enemy: Node, from_pos: Vector2, to_pos: Vector2) -> void:
	spawn_glint_star(from_pos + Vector2(0.0, -56.0), Color(1.0, 0.92, 0.96), Color(1.0, 0.20, 0.44), 58.0, 0.18)
	spawn_shockwave(from_pos + Vector2(0.0, -52.0), 74.0, Color(1.0, 0.24, 0.48), 0.20)
	var fx := ActiveEffect.new()
	fx.kind = &"blink_warp"
	fx.pos = from_pos
	fx.rect = Rect2(to_pos, Vector2.ZERO)
	fx.duration = 0.20
	fx.primary_color = Color(1.0, 0.90, 0.96, 0.92)
	fx.secondary_color = Color(1.0, 0.22, 0.46, 0.68)
	fx.glow_color = Color(0.86, 0.12, 0.34, 0.30)
	_effects.append(fx)
	_redraw_both()


func _on_anti_air(_target: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 96.0, Color(0.96, 1.0, 1.0), Color(0.24, 0.94, 1.0), 0.24)
	spawn_shockwave(world_pos, 108.0, Color(0.32, 0.96, 1.0), 0.26)
	spawn_spark_burst(world_pos, Vector2(0.0, -280.0), 16, Color(0.65, 0.98, 1.0), Color(1.0, 0.92, 0.48))


func _on_prop_shattered(prop: Node, world_pos: Vector2, hit_dir: int) -> void:
	var kind := BreakableProp.PropKind.LANTERN_PILLAR
	if prop is BreakableProp:
		kind = (prop as BreakableProp).prop_kind
	if kind == BreakableProp.PropKind.SHOJI_SCREEN:
		spawn_spark_burst(world_pos, Vector2(float(hit_dir) * 220.0, -160.0), 16, Color(0.95, 0.93, 0.88), Color(0.74, 0.70, 0.62))
		_spawn_custom_debris(world_pos, hit_dir, Color(0.92, 0.89, 0.82), Color(0.20, 0.18, 0.24), 14)
		return
	if kind == BreakableProp.PropKind.TEA_SHRINE:
		spawn_impact_star(world_pos, 72.0, Color(0.92, 1.0, 0.96), Color(0.36, 0.91, 0.71), 0.26)
		spawn_shockwave(world_pos, 96.0, Color(0.36, 0.91, 0.71), 0.28)
		spawn_spark_burst(world_pos, Vector2(0.0, -240.0), 18, Color(0.88, 1.0, 0.94), Color(0.30, 0.86, 0.66))
		return
	if kind == BreakableProp.PropKind.OIL_BRAZIER:
		spawn_impact_star(world_pos, 76.0, Color(1.0, 0.94, 0.66), Color(1.0, 0.52, 0.14), 0.26)
		spawn_shockwave(Vector2(world_pos.x, FLOOR_Y - 12.0), 132.0, Color(1.0, 0.56, 0.16), 0.30)
		spawn_spark_burst(world_pos, Vector2(float(hit_dir) * 180.0, -280.0), 22, Color(1.0, 0.92, 0.52), Color(1.0, 0.46, 0.12))
		spawn_sprite_fx(&"fx_fire_burst", Vector2(world_pos.x, FLOOR_Y - 34.0), hit_dir, Vector2(2.4, 2.4), 0.0, 0.42, Color(1.0, 0.86, 0.48, 0.96))
		_spawn_custom_debris(world_pos, hit_dir, Color(0.24, 0.28, 0.30), Color(1.0, 0.66, 0.22), 10)
		return
	# Ground-hugging ember shockwave + rotating crimson-wood splinters & stone chunks (never clips below floor!)
	spawn_impact_star(world_pos + Vector2(0.0, -8.0), 62.0, Color(1.0, 0.94, 0.72), Color(1.0, 0.48, 0.16), 0.22)
	var gw := ActiveEffect.new()
	gw.kind = &"ground_wave"
	gw.pos = Vector2(world_pos.x, FLOOR_Y - 2.0)
	gw.scale_factor = 148.0
	gw.duration = 0.30
	gw.primary_color = Color(1.0, 0.76, 0.28, 0.88)
	gw.secondary_color = Color(1.0, 0.40, 0.16, 0.58)
	_effects.append(gw)
	spawn_dust_ring(Vector2(world_pos.x, FLOOR_Y), 1.35)
	spawn_spark_burst(Vector2(world_pos.x, FLOOR_Y - 46.0), Vector2(float(hit_dir) * 210.0, -310.0), 18, Color(1.0, 0.90, 0.48), Color(1.0, 0.48, 0.16))
	_spawn_prop_debris(Vector2(world_pos.x, FLOOR_Y - 48.0), hit_dir)


func _on_bamboo_sprung(_actor: Node, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 92.0, Color(0.36, 0.94, 0.64), 0.24)
	spawn_spark_burst(world_pos, Vector2(0.0, -320.0), 14, Color(0.84, 1.0, 0.90), Color(0.28, 0.78, 0.50))


func _on_player_healed(_amount: int, world_pos: Vector2) -> void:
	spawn_shockwave(world_pos, 84.0, Color(0.36, 0.91, 0.71), 0.28)
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 12, Color(0.86, 1.0, 0.94), Color(0.36, 0.91, 0.71))


func _on_skill_casted(actor: Node, _slot: StringName, skill_id: StringName, is_synergy: bool) -> void:
	if not (actor is Node2D):
		return
	var pos := (actor as Node2D).global_position + Vector2(0.0, -54.0)
	var meta := CustomComboManager.get_skill_meta(skill_id)
	var col: Color = meta.get("color", Color.CYAN)
	spawn_shockwave(pos, 132.0 if is_synergy else 96.0, col, 0.28)
	spawn_spark_burst(pos, Vector2(0.0, -180.0), 16 if is_synergy else 10, Color(1.0, 0.98, 0.90), col)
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
	spawn_spark_burst(pos, Vector2(0.0, -210.0), 16, Color(1.0, 0.98, 0.90), col)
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
	spawn_shockwave(pos, 96.0, Color(1.0, 0.98, 0.90), 0.24)
	spawn_glint_star(pos, Color.WHITE, col, 96.0, 0.28)
	spawn_spark_burst(pos, Vector2(0.0, -240.0), 22, Color(1.0, 0.98, 0.90), col)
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
	spawn_impact_star(world_pos, 118.0, Color(1.0, 0.98, 0.86), Color(1.0, 0.76, 0.24), 0.28)
	spawn_cut_line(world_pos, 0.62, 235.0, Color(1.0, 1.0, 0.94), Color(1.0, 0.78, 0.26), 0.26)
	spawn_cut_line(world_pos, -0.62, 235.0, Color(1.0, 1.0, 0.94), Color(0.36, 0.94, 1.0), 0.26)
	spawn_shockwave(world_pos, 138.0, Color(1.0, 0.86, 0.36), 0.30)
	spawn_spark_burst(world_pos, Vector2(0.0, -180.0), 22, Color(1.0, 0.96, 0.78), Color(1.0, 0.68, 0.20))
	spawn_sprite_fx(&"fx_spark_ring", world_pos, 1, Vector2(2.8, 2.8), 0.0, 0.22, Color(1.0, 0.92, 0.52, 0.98))
	spawn_sprite_fx(&"hit_star_explode", world_pos, 1, Vector2(1.42, 1.42), 0.0, 0.26, Color(1.0, 0.90, 0.56, 0.95))
	spawn_ink_splatter(world_pos, Vector2(0.0, -140.0), 9, false)


func _on_projectile_deflected(player: Node, _proj: Node, world_pos: Vector2) -> void:
	var facing := 1
	if player is PlayerController:
		facing = (player as PlayerController).runtime.facing
	spawn_impact_star(world_pos, 84.0, Color(0.96, 1.0, 1.0), Color(0.28, 0.96, 1.0), 0.22)
	spawn_cut_line(world_pos, -0.52 * float(facing), 175.0, Color(1.0, 1.0, 1.0), Color(0.30, 0.96, 1.0), 0.22)
	spawn_shockwave(world_pos, 92.0, Color(0.32, 0.96, 1.0), 0.24)
	spawn_spark_burst(world_pos, Vector2(float(facing) * 260.0, -120.0), 14, Color(0.84, 1.0, 1.0), Color(1.0, 0.88, 0.42))
	spawn_sprite_fx(&"fx_spark_ring", world_pos, facing, Vector2(2.3, 2.3), 0.0, 0.20, Color(0.56, 0.98, 1.0, 0.98))


func _on_elite_executed(_enemy: Node, world_pos: Vector2, facing: int, is_elite: bool = true) -> void:
	# Dramatic crimson-gold X-execution slashes + bullet-time delayed cross-cuts + Sumi-e ink burst!
	var scale_m := 1.0 if is_elite else 0.76
	spawn_impact_star(world_pos, 152.0 * scale_m, Color(1.0, 0.96, 0.84), Color(1.0, 0.20, 0.26) if is_elite else Color(1.0, 0.62, 0.20), 0.42 if is_elite else 0.30)
	spawn_cut_line(world_pos, -0.34 * float(facing), 410.0 * scale_m, Color(1.0, 0.98, 0.88), Color(1.0, 0.22, 0.28) if is_elite else Color(1.0, 0.66, 0.20), 0.42 if is_elite else 0.30)
	spawn_cut_line(world_pos, 0.52 * float(facing), 340.0 * scale_m, Color(1.0, 0.94, 0.72), Color(1.0, 0.62, 0.18), 0.38 if is_elite else 0.28)
	spawn_shockwave(world_pos, 184.0 * scale_m, Color(1.0, 0.26, 0.30) if is_elite else Color(1.0, 0.72, 0.26), 0.44 if is_elite else 0.32)
	spawn_shockwave(world_pos, 122.0 * scale_m, Color(1.0, 0.90, 0.48), 0.32 if is_elite else 0.24)
	spawn_spark_burst(world_pos, Vector2(float(facing) * 320.0, -180.0), 32 if is_elite else 20, Color(1.0, 0.92, 0.56), Color(1.0, 0.24, 0.28))
	spawn_ink_splatter(world_pos, Vector2(float(facing) * 260.0, -160.0), 26 if is_elite else 16, true)
	spawn_sprite_fx(&"hit_star_explode", world_pos, facing, Vector2(1.95, 1.95) * scale_m, 0.0, 0.40 if is_elite else 0.30, Color(1.0, 0.84, 0.46, 0.98))
	spawn_sprite_fx(&"hit_crimson_splash", world_pos, facing, Vector2(1.95, 1.95) * scale_m, -0.22 * float(facing), 0.40 if is_elite else 0.30, Color(1.0, 0.34, 0.34, 0.98))
	if is_elite:
		spawn_sprite_fx(&"fx_lightning_bolt", world_pos + Vector2(0.0, -40.0), facing, Vector2(1.75, 1.80), 0.0, 0.36, Color(1.0, 0.52, 0.36, 0.95))
	schedule_delayed_cut(world_pos + Vector2(float(facing) * 16.0, -14.0), -0.78 * float(facing), 290.0 * scale_m, Color(1.0, 0.98, 0.88), Color(1.0, 0.24, 0.28), facing, 0.045, 10)
	schedule_delayed_cut(world_pos + Vector2(-float(facing) * 12.0, 10.0), 0.84 * float(facing), 265.0 * scale_m, Color(1.0, 0.96, 0.78), Color(1.0, 0.72, 0.22), facing, 0.095, 10)
	if is_elite:
		schedule_delayed_cut(world_pos, 0.06 * float(facing), 360.0, Color(1.0, 1.0, 0.92), Color(1.0, 0.26, 0.32), facing, 0.150, 12)


func _spawn_custom_debris(origin: Vector2, hit_dir: int, col: Color, edge: Color, count: int) -> void:
	for _i in range(count):
		var d := DebrisChunk.new()
		d.pos = origin + Vector2(_rng.randf_range(-14.0, 14.0), _rng.randf_range(-32.0, 18.0))
		d.vel = Vector2(float(hit_dir) * _rng.randf_range(90.0, 290.0) + _rng.randf_range(-120.0, 120.0), _rng.randf_range(-360.0, -120.0))
		d.rot = _rng.randf_range(0.0, TAU)
		d.ang_vel = _rng.randf_range(-14.0, 14.0)
		d.half_size = Vector2(_rng.randf_range(5.0, 10.0), _rng.randf_range(2.5, 5.5))
		d.color = col
		d.edge_color = edge
		d.duration = _rng.randf_range(0.45, 0.70)
		_debris.append(d)


func _spawn_prop_debris(origin: Vector2, hit_dir: int) -> void:
	for i in range(14):
		var d := DebrisChunk.new()
		d.pos = origin + Vector2(_rng.randf_range(-16.0, 16.0), _rng.randf_range(-34.0, 20.0))
		var vx := float(hit_dir) * _rng.randf_range(90.0, 310.0) + _rng.randf_range(-130.0, 130.0)
		var vy := _rng.randf_range(-440.0, -170.0)
		d.vel = Vector2(vx, vy)
		d.rot = _rng.randf_range(0.0, TAU)
		d.ang_vel = _rng.randf_range(-14.0, 14.0)
		if i % 3 == 0:
			# Dark stone cap/pedestal chunk
			d.half_size = Vector2(_rng.randf_range(5.5, 9.0), _rng.randf_range(4.5, 7.0))
			d.color = Color(0.24, 0.27, 0.34, 0.98)
			d.edge_color = Color(0.66, 0.74, 0.84, 0.85)
		elif i % 3 == 1:
			# Crimson-lacquered wood splinter
			d.half_size = Vector2(_rng.randf_range(10.0, 16.0), _rng.randf_range(2.6, 4.2))
			d.color = Color(0.62, 0.18, 0.20, 0.98)
			d.edge_color = Color(1.0, 0.56, 0.30, 0.90)
		else:
			# Torn glowing paper-lantern ember scrap
			d.half_size = Vector2(_rng.randf_range(6.0, 9.5), _rng.randf_range(4.0, 6.0))
			d.color = Color(1.0, 0.72, 0.24, 0.96)
			d.edge_color = Color(1.0, 0.96, 0.72, 0.95)
		d.duration = _rng.randf_range(0.45, 0.75)
		_debris.append(d)
	_redraw_both()


func _on_enemy_defeated(_enemy: Node, world_pos: Vector2) -> void:
	spawn_impact_star(world_pos, 108.0, Color(1.0, 0.62, 0.62), Color(0.92, 0.22, 0.34), 0.34)
	spawn_shockwave(world_pos, 128.0, Color(0.96, 0.34, 0.44), 0.36)
	spawn_spark_burst(world_pos, Vector2(0.0, -210.0), 26, Color(1.0, 0.42, 0.50), Color(0.32, 0.24, 0.42))
	spawn_sprite_fx(&"hit_crimson_splash", world_pos, 1, Vector2(1.65, 1.65), _rng.randf_range(-0.4, 0.4), 0.32, Color(1.0, 0.36, 0.36, 0.96))
	spawn_ink_splatter(world_pos, Vector2(0.0, -180.0), 16, true)


func schedule_delayed_cut(
	world_pos: Vector2,
	angle: float,
	length: float,
	core_col: Color,
	glow_col: Color,
	facing: int,
	delay_sec: float,
	sparks: int = 10
) -> void:
	var dc := DelayedCut.new()
	dc.pos = world_pos
	dc.angle = angle
	dc.length = length
	dc.core_color = core_col
	dc.glow_color = glow_col
	dc.facing = facing
	dc.delay = delay_sec
	dc.burst_sparks = sparks
	_delayed_cuts.append(dc)


func get_pending_delayed_count() -> int:
	return _delayed_cuts.size()


func _process(delta: float) -> void:
	if _effects.is_empty() and _sprite_fx.is_empty() and _sparks.is_empty() and _debris.is_empty() and _ink_drops.is_empty() and _delayed_cuts.is_empty():
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)

	if not _delayed_cuts.is_empty():
		var remaining_delayed: Array[DelayedCut] = []
		for dc: DelayedCut in _delayed_cuts:
			dc.delay -= real_delta
			if dc.delay <= 0.0:
				spawn_cut_line(dc.pos, dc.angle, dc.length, dc.core_color, dc.glow_color, 0.24)
				spawn_impact_star(dc.pos, dc.length * 0.34, dc.core_color, dc.glow_color, 0.18)
				spawn_spark_burst(dc.pos, Vector2(float(dc.facing) * 180.0, -120.0), dc.burst_sparks, dc.core_color, dc.glow_color)
				spawn_sprite_fx(&"slash_crimson_pierce" if dc.glow_color.r > 0.8 else &"slash_cyan_pierce", dc.pos, dc.facing, Vector2(1.4, 0.95), dc.angle, 0.18, Color(dc.core_color.r, dc.core_color.g, dc.core_color.b, 0.88))
			else:
				remaining_delayed.append(dc)
		_delayed_cuts = remaining_delayed

	var alive_fx: Array[ActiveEffect] = []
	for fx: ActiveEffect in _effects:
		fx.age += real_delta
		if fx.age < fx.duration:
			alive_fx.append(fx)
	_effects = alive_fx

	var alive_sfx: Array[SpriteFx] = []
	for sfx: SpriteFx in _sprite_fx:
		sfx.age += real_delta
		if sfx.age < sfx.duration:
			alive_sfx.append(sfx)
	_sprite_fx = alive_sfx

	var alive_sparks: Array[SparkParticle] = []
	for sp: SparkParticle in _sparks:
		sp.age += real_delta
		if sp.age < sp.duration:
			sp.vel.y += sp.gravity * real_delta
			sp.pos += sp.vel * real_delta
			if sp.pos.y > FLOOR_Y - 2.0:
				sp.pos.y = FLOOR_Y - 2.0
				sp.vel.y = -absf(sp.vel.y) * 0.48
				sp.vel.x *= 0.74
			alive_sparks.append(sp)
	_sparks = alive_sparks

	var alive_debris: Array[DebrisChunk] = []
	for d: DebrisChunk in _debris:
		d.age += real_delta
		if d.age < d.duration:
			d.vel.y += 1180.0 * real_delta
			d.pos += d.vel * real_delta
			d.rot += d.ang_vel * real_delta
			if d.pos.y > FLOOR_Y - 3.0:
				d.pos.y = FLOOR_Y - 3.0
				d.vel.y = -absf(d.vel.y) * 0.36
				d.vel.x *= 0.70
				d.ang_vel *= 0.65
			alive_debris.append(d)
	_debris = alive_debris

	var alive_ink: Array[InkDroplet] = []
	for ink: InkDroplet in _ink_drops:
		ink.age += real_delta
		if ink.age < ink.duration:
			ink.vel.y += 760.0 * real_delta
			ink.vel *= pow(0.30, real_delta)
			ink.pos += ink.vel * real_delta
			if ink.pos.y > FLOOR_Y - 2.0:
				ink.pos.y = FLOOR_Y - 2.0
				ink.vel.y = 0.0
				ink.vel.x *= 0.45
			alive_ink.append(ink)
	_ink_drops = alive_ink

	queue_redraw()
	if _additive_layer != null:
		_additive_layer.queue_redraw()


func spawn_slash(world_rect: Rect2, facing: int, tag: StringName) -> void:
	var fx := ActiveEffect.new()
	fx.kind = tag
	fx.rect = world_rect
	fx.facing = 1 if facing >= 0 else -1
	fx.pos = world_rect.get_center()
	match tag:
		&"launcher":
			fx.duration = 0.25
			fx.primary_color = Color(1.0, 0.96, 0.80, 0.95)
			fx.secondary_color = Color(1.0, 0.58, 0.16, 0.68)
			fx.glow_color = Color(1.0, 0.24, 0.10, 0.30)
			spawn_spark_burst(Vector2(fx.pos.x, minf(FLOOR_Y - 6.0, fx.pos.y + 32.0)), Vector2(float(fx.facing) * 90.0, -340.0), 10, Color(1.0, 0.88, 0.45), Color(1.0, 0.40, 0.16))
			spawn_sprite_fx(&"slash_gold_burst", fx.pos + Vector2(0.0, -8.0), fx.facing, Vector2(1.45, 1.50), -0.45 * float(fx.facing), 0.24, Color(1.0, 0.96, 0.82, 0.95))
		&"heavy", &"slam":
			fx.duration = 0.27
			fx.primary_color = Color(1.0, 0.94, 0.74, 0.95)
			fx.secondary_color = Color(1.0, 0.46, 0.14, 0.68)
			fx.glow_color = Color(1.0, 0.18, 0.08, 0.32)
			spawn_sprite_fx(&"slash_gold_arc", fx.pos, fx.facing, Vector2(1.55, 1.45), 0.15 * float(fx.facing) if tag == &"slam" else -0.10 * float(fx.facing), 0.25, Color(1.0, 0.95, 0.85, 0.94))
			if tag == &"heavy":
				spawn_spark_burst(fx.pos, Vector2(float(fx.facing) * 260.0, -110.0), 10, Color(1.0, 0.84, 0.42), Color(1.0, 0.36, 0.14))
		&"iaido_beam":
			fx.duration = 0.36
			fx.primary_color = Color(1.0, 1.0, 0.90, 0.98)
			fx.secondary_color = Color(1.0, 0.68, 0.16, 0.72)
			fx.glow_color = Color(1.0, 0.32, 0.10, 0.32)
			spawn_glint_star(Vector2(fx.rect.position.x if fx.facing > 0 else fx.rect.end.x, fx.pos.y), Color(1.0, 1.0, 0.92), Color(1.0, 0.74, 0.22), 82.0, 0.24)
			spawn_sprite_fx(&"slash_gold_beam", fx.pos, fx.facing, Vector2(2.65, 1.35), -0.68 * float(fx.facing), 0.28, Color(1.0, 0.98, 0.88, 0.96))
		&"phantom":
			fx.duration = 0.26
			fx.primary_color = Color(0.96, 0.90, 1.0, 0.96)
			fx.secondary_color = Color(0.68, 0.28, 1.0, 0.72)
			fx.glow_color = Color(0.45, 0.14, 0.92, 0.32)
			spawn_sprite_fx(&"slash_phantom_arc", fx.pos, fx.facing, Vector2(1.60, 1.45), -0.18 * float(fx.facing), 0.24, Color(0.94, 0.82, 1.0, 0.95))
			spawn_sprite_fx(&"slash_phantom_pierce", fx.pos + Vector2(float(fx.facing) * 16.0, -4.0), fx.facing, Vector2(1.55, 1.20), -0.55 * float(fx.facing), 0.22, Color(0.98, 0.90, 1.0, 0.92))
		&"crimson_exec":
			fx.duration = 0.28
			fx.primary_color = Color(1.0, 0.94, 0.86, 0.98)
			fx.secondary_color = Color(1.0, 0.24, 0.28, 0.76)
			fx.glow_color = Color(0.92, 0.12, 0.18, 0.34)
			spawn_sprite_fx(&"slash_crimson_arc", fx.pos, fx.facing, Vector2(1.75, 1.60), -0.12 * float(fx.facing), 0.26, Color(1.0, 0.92, 0.88, 0.96))
			spawn_sprite_fx(&"slash_crimson_pierce", fx.pos, fx.facing, Vector2(1.85, 1.25), -0.62 * float(fx.facing), 0.24, Color(1.0, 0.96, 0.90, 0.92))
		&"flurry":
			fx.duration = 0.22
			fx.primary_color = Color(1.0, 0.95, 0.82, 0.96)
			fx.secondary_color = Color(1.0, 0.42, 0.20, 0.66)
			fx.glow_color = Color(0.95, 0.18, 0.30, 0.28)
			spawn_sprite_fx(&"slash_crimson_arc", fx.pos, fx.facing, Vector2(1.38, 1.28), _rng.randf_range(-0.45, 0.45), 0.20, Color(1.0, 0.90, 0.82, 0.92))
		&"whirlwind":
			fx.duration = 0.26
			fx.primary_color = Color(0.94, 0.99, 1.0, 0.95)
			fx.secondary_color = Color(0.24, 0.86, 1.0, 0.64)
			fx.glow_color = Color(1.0, 0.62, 0.18, 0.26)
			spawn_sprite_fx(&"slash_cyan_arc", fx.pos, fx.facing, Vector2(1.50, 1.45), 0.35 * float(fx.facing), 0.22, Color(0.84, 0.98, 1.0, 0.94))
		&"otg_sweep":
			fx.duration = 0.24
			fx.primary_color = Color(1.0, 0.92, 0.72, 0.95)
			fx.secondary_color = Color(1.0, 0.48, 0.18, 0.66)
			fx.glow_color = Color(1.0, 0.22, 0.12, 0.28)
			spawn_spark_burst(Vector2(fx.pos.x, FLOOR_Y - 4.0), Vector2(float(fx.facing) * 280.0, -210.0), 10, Color(1.0, 0.86, 0.44), Color(1.0, 0.38, 0.16))
			spawn_sprite_fx(&"slash_gold_arc", Vector2(fx.pos.x, FLOOR_Y - 18.0), fx.facing, Vector2(1.45, 1.05), 0.55 * float(fx.facing), 0.22, Color(1.0, 0.94, 0.80, 0.92))
		&"flash_counter":
			fx.duration = 0.32
			fx.primary_color = Color(1.0, 1.0, 1.0, 0.98)
			fx.secondary_color = Color(0.20, 0.92, 1.0, 0.72)
			fx.glow_color = Color(0.12, 0.68, 1.0, 0.32)
			spawn_sprite_fx(&"slash_cyan_pierce", fx.pos, fx.facing, Vector2(2.40, 1.35), -0.68 * float(fx.facing), 0.26, Color(0.86, 1.0, 1.0, 0.98))
		&"light_up":
			fx.duration = 0.18
			fx.primary_color = Color(0.94, 0.99, 1.0, 0.92)
			fx.secondary_color = Color(0.22, 0.82, 1.0, 0.56)
			fx.glow_color = Color(0.12, 0.58, 1.0, 0.24)
			spawn_sprite_fx(&"slash_cyan_up", fx.pos, fx.facing, Vector2(1.22, 1.20), -0.20 * float(fx.facing), 0.18, Color(0.88, 0.98, 1.0, 0.90))
		&"light_thrust":
			fx.duration = 0.18
			fx.primary_color = Color(0.94, 0.99, 1.0, 0.92)
			fx.secondary_color = Color(0.22, 0.82, 1.0, 0.56)
			fx.glow_color = Color(0.12, 0.58, 1.0, 0.24)
			spawn_sprite_fx(&"slash_cyan_pierce", fx.pos, fx.facing, Vector2(1.45, 0.95), -0.72 * float(fx.facing), 0.17, Color(0.90, 0.99, 1.0, 0.90))
		_:
			fx.duration = 0.17
			fx.primary_color = Color(0.94, 0.99, 1.0, 0.92)
			fx.secondary_color = Color(0.22, 0.82, 1.0, 0.56)
			fx.glow_color = Color(0.12, 0.58, 1.0, 0.24)
			spawn_sprite_fx(&"slash_cyan_arc", fx.pos, fx.facing, Vector2(1.18, 1.12), _rng.randf_range(-0.22, 0.22), 0.17, Color(0.88, 0.98, 1.0, 0.88))
	_effects.append(fx)
	_redraw_both()


func spawn_glint_star(world_pos: Vector2, core_col: Color, glow_col: Color, size_px: float = 48.0, dur: float = 0.18) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"glint_star"
	fx.pos = world_pos
	fx.scale_factor = size_px
	fx.primary_color = core_col
	fx.secondary_color = glow_col
	fx.duration = dur
	_effects.append(fx)
	_redraw_both()


func spawn_impact_star(world_pos: Vector2, size_px: float, core_col: Color, glow_col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"impact_star"
	fx.pos = world_pos
	fx.scale_factor = size_px
	fx.angle = _rng.randf_range(-0.35, 0.35)
	fx.primary_color = core_col
	fx.secondary_color = glow_col
	fx.duration = dur
	_effects.append(fx)
	_redraw_both()


func spawn_slam_pillar(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"slam_pillar"
	fx.pos = Vector2(world_pos.x, FLOOR_Y)
	fx.duration = 0.34
	fx.primary_color = Color(1.0, 0.94, 0.70, 0.94)
	fx.secondary_color = Color(1.0, 0.42, 0.18, 0.64)
	_effects.append(fx)
	_redraw_both()


func spawn_charge_pulse(world_pos: Vector2, fully_ready: bool) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"charge_ring"
	fx.pos = world_pos
	fx.scale_factor = 84.0 if fully_ready else 58.0
	fx.duration = 0.22 if fully_ready else 0.16
	fx.primary_color = Color(1.0, 0.96, 0.74, 0.95) if fully_ready else Color(1.0, 0.72, 0.24, 0.65)
	fx.secondary_color = Color(1.0, 0.56, 0.18, 0.58)
	_effects.append(fx)
	if fully_ready:
		spawn_glint_star(world_pos, Color(1.0, 1.0, 0.92), Color(1.0, 0.78, 0.22), 78.0, 0.24)
	_redraw_both()


func spawn_cut_line(world_pos: Vector2, angle: float, length: float, core_col: Color, glow_col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"cut_line"
	fx.pos = world_pos
	fx.angle = angle
	fx.scale_factor = length
	fx.primary_color = core_col
	fx.secondary_color = glow_col
	fx.duration = dur
	_effects.append(fx)
	_redraw_both()


func spawn_shockwave(world_pos: Vector2, max_radius: float, col: Color, dur: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"shockwave"
	fx.pos = world_pos
	fx.scale_factor = max_radius
	fx.primary_color = col
	fx.duration = dur
	_effects.append(fx)
	_redraw_both()


func spawn_ground_crack(world_pos: Vector2, scale_f: float) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"ground_crack"
	fx.pos = Vector2(world_pos.x, minf(world_pos.y, FLOOR_Y))
	fx.scale_factor = scale_f
	fx.duration = 1.8
	fx.primary_color = Color(0.06, 0.07, 0.10, 0.88)
	fx.secondary_color = Color(1.0, 0.60, 0.22, 0.80)
	_effects.append(fx)
	_redraw_both()


func spawn_air_jump_ring(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"air_jump_ring"
	fx.pos = world_pos + Vector2(0.0, -4.0)
	fx.scale_factor = 74.0
	fx.duration = 0.24
	fx.primary_color = Color(0.92, 0.99, 1.0, 0.92)
	fx.secondary_color = Color(0.32, 0.94, 1.0, 0.66)
	_effects.append(fx)
	spawn_spark_burst(world_pos, Vector2(0.0, 120.0), 8, Color(0.82, 0.98, 1.0), Color(0.30, 0.88, 1.0))
	_redraw_both()


func spawn_ink_splatter(origin: Vector2, bias_vel: Vector2, count: int = 8, include_crimson: bool = false) -> void:
	for i in range(count):
		var drop := InkDroplet.new()
		drop.pos = origin + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-10.0, 10.0))
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(95.0, 340.0)
		drop.vel = Vector2(cos(ang), sin(ang)) * spd + bias_vel * _rng.randf_range(0.35, 0.85)
		drop.radius = _rng.randf_range(3.2, 8.2)
		if include_crimson and i % 3 == 0:
			drop.color = Color(0.76, 0.14, 0.20, 0.94)
		else:
			drop.color = Color(0.05, 0.06, 0.11, 0.92)
		drop.duration = _rng.randf_range(0.24, 0.46)
		_ink_drops.append(drop)
	_redraw_both()


func spawn_spawn_smoke(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"spawn_wisp"
	fx.pos = world_pos
	fx.duration = 0.32
	fx.primary_color = Color(0.42, 0.56, 0.78, 0.42)
	_effects.append(fx)
	spawn_spark_burst(world_pos + Vector2(0.0, -28.0), Vector2(0.0, -135.0), 6, Color(0.62, 0.78, 0.96), Color(0.28, 0.40, 0.62))
	_redraw_both()


func spawn_spark_burst(origin: Vector2, bias_vel: Vector2, count: int, col_a: Color, col_b: Color) -> void:
	for i in range(count):
		var sp := SparkParticle.new()
		sp.pos = origin + Vector2(_rng.randf_range(-8.0, 8.0), _rng.randf_range(-8.0, 8.0))
		var ang := _rng.randf_range(0.0, TAU)
		var spd := _rng.randf_range(130.0, 460.0)
		sp.vel = Vector2(cos(ang), sin(ang)) * spd + bias_vel * _rng.randf_range(0.45, 0.98)
		sp.color = col_a if i % 2 == 0 else col_b
		sp.size = _rng.randf_range(1.8, 3.8)
		sp.duration = _rng.randf_range(0.18, 0.40)
		_sparks.append(sp)
	_redraw_both()


func spawn_dust_ring(world_pos: Vector2, scale_factor: float = 1.0) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"dust_ring"
	fx.pos = Vector2(world_pos.x, minf(world_pos.y, FLOOR_Y))
	fx.rect = Rect2(fx.pos - Vector2(68.0 * scale_factor, 18.0), Vector2(136.0 * scale_factor, 36.0))
	fx.scale_factor = scale_factor
	fx.duration = 0.32
	fx.primary_color = Color(0.84, 0.88, 0.94, 0.68)
	fx.secondary_color = Color(1.0, 0.72, 0.32, 0.50)
	_effects.append(fx)
	_redraw_both()


func spawn_telegraph_glint(world_pos: Vector2) -> void:
	var fx := ActiveEffect.new()
	fx.kind = &"telegraph"
	fx.pos = world_pos
	fx.duration = 0.28
	fx.primary_color = Color(1.0, 0.14, 0.26, 1.0)
	fx.secondary_color = Color(1.0, 0.95, 0.96, 1.0)
	_effects.append(fx)
	_redraw_both()


func clear_all() -> void:
	_effects.clear()
	_sprite_fx.clear()
	_sparks.clear()
	_debris.clear()
	_ink_drops.clear()
	_delayed_cuts.clear()
	_redraw_both()


func _redraw_both() -> void:
	queue_redraw()
	if _additive_layer != null:
		_additive_layer.queue_redraw()


## Normal-blended pass: opaque ground cracks and grounded dust puffs
func _draw() -> void:
	for fx: ActiveEffect in _effects:
		var t := clampf(fx.age / fx.duration, 0.0, 1.0)
		if fx.kind == &"ground_crack":
			var alpha := 1.0 - pow(t, 1.8)
			var w := 60.0 * fx.scale_factor
			var c := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, alpha)
			draw_line(fx.pos + Vector2(-w * 0.95, 1.0), fx.pos + Vector2(-w * 0.35, 12.0), c, 2.8)
			draw_line(fx.pos + Vector2(-w * 0.35, 12.0), fx.pos + Vector2(w * 0.22, 6.0), c, 2.8)
			draw_line(fx.pos + Vector2(w * 0.22, 6.0), fx.pos + Vector2(w * 0.90, 15.0), c, 2.4)
			draw_line(fx.pos + Vector2(-w * 0.15, 2.0), fx.pos + Vector2(w * 0.12, 20.0), c, 2.2)
		elif fx.kind == &"dust_ring":
			var alpha := 1.0 - t * t
			var p_col := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, fx.primary_color.a * alpha)
			var rx := fx.rect.size.x * lerpf(0.25, 1.18, pow(t, 0.58))
			var ry := fx.rect.size.y * lerpf(0.85, 0.28, t)
			draw_line(fx.pos + Vector2(-rx, -1.0), fx.pos + Vector2(rx, -1.0), p_col, 6.0 * (1.0 - t) + 1.5)
			for side: int in [-1, 1]:
				var puff_pos := fx.pos + Vector2(float(side) * rx * 0.72, -ry * 0.55)
				var spread := Vector2(46, 17) * fx.scale_factor * (0.6 + t)
				draw_texture_rect(HAZE, Rect2(puff_pos - spread, spread * 2), false, Color(p_col, p_col.a * 0.65))
		elif fx.kind == &"spawn_wisp":
			var alpha := (1.0 - t) * fx.primary_color.a
			for k in range(-1, 2):
				var wp := fx.pos + Vector2(float(k) * 18.0 * (1.0 + t * 0.6), -lerpf(12.0, 74.0, t) - absf(float(k)) * 8.0)
				var wisp := Vector2(30.0 - t * 16.0, 18.0 + t * 27.0)
				draw_texture_rect(HAZE, Rect2(wp - wisp, wisp * 2), false, Color(fx.primary_color, alpha))

	# Opaque rotating crimson-wood splinters, stone chunks & torn lantern scraps
	for d: DebrisChunk in _debris:
		var dt := clampf(d.age / d.duration, 0.0, 1.0)
		var da := 1.0 if dt < 0.65 else (1.0 - (dt - 0.65) / 0.35)
		var cs := cos(d.rot)
		var sn := sin(d.rot)
		var rx := Vector2(cs, sn) * d.half_size.x
		var ry := Vector2(-sn, cs) * d.half_size.y
		var poly := PackedVector2Array([d.pos - rx - ry, d.pos + rx - ry, d.pos + rx + ry, d.pos - rx + ry])
		draw_colored_polygon(poly, Color(d.color.r, d.color.g, d.color.b, d.color.a * da))
		draw_polyline(PackedVector2Array([poly[0], poly[1], poly[2], poly[3], poly[0]]), Color(d.edge_color.r, d.edge_color.g, d.edge_color.b, d.edge_color.a * da), 1.4, true)

	# Sumi-e opaque ink-wash brush droplets behind additive blade luminance for crisp contrast
	for ink: InkDroplet in _ink_drops:
		var it := clampf(ink.age / ink.duration, 0.0, 1.0)
		var ia := (1.0 - it * it) * ink.color.a
		var r := ink.radius * lerpf(1.15, 0.25, it)
		var col := Color(ink.color.r, ink.color.g, ink.color.b, ia)
		var tail := ink.pos - ink.vel * 0.024
		draw_line(tail, ink.pos, col, maxf(1.2, r * 1.15), true)
		draw_circle(ink.pos, r, col)


## Additive-blended pass (BLEND_MODE_ADD): radiant luminous blade trails, stars, beams, pillars & sparks!
func _draw_additive(canvas: Node2D) -> void:
	# 1. Draw real CC0 frame-by-frame animated VFX sprite strips in additive luminescence!
	for sfx: SpriteFx in _sprite_fx:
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

	for fx: ActiveEffect in _effects:
		var t: float = clampf(fx.age / fx.duration, 0.0, 1.0)
		var alpha: float = 1.0 - t * t
		var p_col := Color(fx.primary_color.r, fx.primary_color.g, fx.primary_color.b, fx.primary_color.a * alpha)
		var s_col := Color(fx.secondary_color.r, fx.secondary_color.g, fx.secondary_color.b, fx.secondary_color.a * alpha)
		var g_col := Color(fx.glow_color.r, fx.glow_color.g, fx.glow_color.b, fx.glow_color.a * alpha)

		match fx.kind:
			&"ground_crack":
				var glow_a := maxf(0.0, 1.0 - t * 3.8)
				if glow_a > 0.01:
					var w := 62.0 * fx.scale_factor
					canvas.draw_line(fx.pos + Vector2(-w, 0.0), fx.pos + Vector2(w, 0.0), Color(fx.secondary_color.r, fx.secondary_color.g, fx.secondary_color.b, glow_a), 6.0)
			&"dust_ring", &"spawn_wisp":
				pass
			&"ground_wave":
				# Upper-hemisphere ground-skimming elliptical shockwave (strictly above FLOOR_Y!)
				var rx := lerpf(24.0, fx.scale_factor, pow(t, 0.48))
				var ry := rx * 0.34
				var pts := PackedVector2Array()
				var pts_inner := PackedVector2Array()
				for s in range(19):
					var ang := lerpf(PI, TAU, float(s) / 18.0)
					pts.append(fx.pos + Vector2(cos(ang) * rx, sin(ang) * ry))
					pts_inner.append(fx.pos + Vector2(cos(ang) * rx * 0.72, sin(ang) * ry * 0.72))
				canvas.draw_polyline(pts, Color(s_col.r, s_col.g, s_col.b, s_col.a * 0.85), lerpf(7.0, 1.5, t), true)
				canvas.draw_polyline(pts_inner, Color(p_col.r, p_col.g, p_col.b, p_col.a * 0.90), lerpf(3.4, 0.8, t), true)
			&"air_jump_ring":
				# Crisp double-jump elliptical wind-step ring beneath feet
				var rx := lerpf(18.0, fx.scale_factor, pow(t, 0.45))
				var ry := rx * 0.28
				var ring := PackedVector2Array()
				for s in range(25):
					var ang := (float(s) / 24.0) * TAU
					ring.append(fx.pos + Vector2(cos(ang) * rx, sin(ang) * ry))
				canvas.draw_polyline(ring, s_col, lerpf(6.0, 1.2, t), true)
				canvas.draw_polyline(ring, p_col, lerpf(2.4, 0.6, t), true)
			&"glint_star":
				var pulse := sin(t * PI)
				var sz := fx.scale_factor * lerpf(0.25, 1.15, pulse)
				var thick := maxf(1.2, lerpf(4.5, 1.0, t))
				for k in range(2):
					var a := float(k) * (PI * 0.5)
					var d := Vector2(cos(a), sin(a)) * sz
					var perp := Vector2(-d.y, d.x).normalized() * thick
					canvas.draw_colored_polygon(PackedVector2Array([fx.pos + d, fx.pos + perp, fx.pos - d, fx.pos - perp]), s_col)
					canvas.draw_colored_polygon(PackedVector2Array([fx.pos + d * 0.62, fx.pos + perp * 0.42, fx.pos - d * 0.62, fx.pos - perp * 0.42]), p_col)
				var diag_sz := sz * 0.45
				for k in range(2):
					var a := PI * 0.25 + float(k) * (PI * 0.5)
					var d := Vector2(cos(a), sin(a)) * diag_sz
					canvas.draw_line(fx.pos - d, fx.pos + d, p_col, 1.6 * pulse + 0.5, true)
				canvas.draw_circle(fx.pos, sz * 0.14, p_col)
			&"impact_star":
				var sz := fx.scale_factor * lerpf(1.18, 0.25, pow(t, 0.55))
				var thick := lerpf(7.5, 1.4, t)
				var star_s := Color(s_col.r, s_col.g, s_col.b, s_col.a * 0.68)
				var star_p := Color(p_col.r, p_col.g, p_col.b, p_col.a * 0.85)
				for k in range(2):
					var a := fx.angle + float(k) * (PI * 0.5)
					var d := Vector2(cos(a), sin(a)) * sz
					var perp := Vector2(-d.y, d.x).normalized() * thick
					var diamond := PackedVector2Array([fx.pos + d, fx.pos + perp, fx.pos - d, fx.pos - perp])
					canvas.draw_colored_polygon(diamond, star_s)
					var core_d := d * 0.60
					var core_p := perp * 0.38
					canvas.draw_colored_polygon(PackedVector2Array([fx.pos + core_d, fx.pos + core_p, fx.pos - core_d, fx.pos - core_p]), star_p)
				canvas.draw_circle(fx.pos, sz * 0.16, Color(star_s.r, star_s.g, star_s.b, star_s.a * 0.36))
			&"slam_pillar":
				var h := lerpf(24.0, 275.0, pow(t, 0.38))
				var w := lerpf(62.0, 10.0, t)
				canvas.draw_rect(Rect2(fx.pos.x - w * 0.5, fx.pos.y - h, w, h), s_col, true)
				canvas.draw_rect(Rect2(fx.pos.x - w * 0.22, fx.pos.y - h * 0.92, w * 0.44, h * 0.92), p_col, true)
				# Helical ember wind wrapping the slam eruption pillar
				for side: int in [-1, 1]:
					var pts := PackedVector2Array()
					for s in range(9):
						var u := float(s) / 8.0
						var sx := fx.pos.x + sin(u * PI * 2.2 + t * 8.0) * (w * 0.72) * float(side)
						var sy := fx.pos.y - u * h
						pts.append(Vector2(sx, sy))
					canvas.draw_polyline(pts, p_col, 2.4 * alpha, true)
			&"charge_ring":
				var r := lerpf(fx.scale_factor, 10.0, pow(t, 0.7))
				canvas.draw_arc(fx.pos, r, 0.0, TAU, 24, p_col, lerpf(3.5, 1.5, t), true)
				# Inward-converging golden energy needles (charge vortex!)
				for k in range(6):
					var ang := (float(k) / 6.0) * TAU + t * 2.2
					var outer := fx.pos + Vector2(cos(ang), sin(ang)) * (r + 22.0 * (1.0 - t))
					var inner := fx.pos + Vector2(cos(ang), sin(ang)) * maxf(6.0, r - 6.0)
					canvas.draw_line(outer, inner, s_col, 2.6 * alpha, true)
					canvas.draw_line(outer * 0.5 + inner * 0.5, inner, p_col, 1.4 * alpha, true)
			&"blink_warp":
				var a := fx.pos + Vector2(0.0, -52.0)
				var b := fx.rect.position + Vector2(0.0, -52.0)
				canvas.draw_line(a, b, g_col, 26.0 * alpha, true)
				canvas.draw_line(a, b, s_col, 10.5 * alpha, true)
				canvas.draw_line(a, b, p_col, 3.6 * alpha, true)
				# Speed tick accents perpendicular along the warp path
				var dir := (b - a).normalized()
				var perp := Vector2(-dir.y, dir.x)
				for k in range(1, 4):
					var mid := a.lerp(b, float(k) * 0.25)
					canvas.draw_line(mid - perp * 16.0 * alpha, mid + perp * 16.0 * alpha, p_col, 1.8 * alpha, true)
			&"shockwave":
				var r := lerpf(14.0, fx.scale_factor, pow(t, 0.52))
				var sw_col := Color(p_col.r, p_col.g, p_col.b, p_col.a * 0.62)
				canvas.draw_arc(fx.pos, r, 0.0, TAU, 32, sw_col, lerpf(5.0, 0.9, t), true)
				canvas.draw_arc(fx.pos, r * 0.78, 0.0, TAU, 24, Color(sw_col.r, sw_col.g, sw_col.b, sw_col.a * 0.36), lerpf(2.4, 0.4, t), true)
			&"cut_line":
				var half_len := fx.scale_factor * 0.5 * lerpf(0.65, 1.24, pow(t, 0.35))
				var dir := Vector2(cos(fx.angle), sin(fx.angle))
				var perp := Vector2(-dir.y, dir.x)
				var a := fx.pos - dir * half_len
				var b := fx.pos + dir * half_len
				a.y = minf(a.y, FLOOR_Y - 1.5)
				b.y = minf(b.y, FLOOR_Y - 1.5)
				var thick := lerpf(8.5, 1.0, t)
				# Tapered diamond blade scar (sharper than blunt line caps & never clips below floor!)
				canvas.draw_colored_polygon(PackedVector2Array([a, fx.pos + perp * thick, b, fx.pos - perp * thick]), s_col)
				canvas.draw_colored_polygon(PackedVector2Array([a, fx.pos + perp * (thick * 0.36), b, fx.pos - perp * (thick * 0.36)]), p_col)
			&"telegraph":
				var pulse := sin(t * PI)
				var sz := lerpf(12.0, 48.0, pulse)
				canvas.draw_line(fx.pos + Vector2(-sz, 0.0), fx.pos + Vector2(sz, 0.0), p_col, 5.5 * pulse + 1.0)
				canvas.draw_line(fx.pos + Vector2(0.0, -sz), fx.pos + Vector2(0.0, sz), p_col, 5.5 * pulse + 1.0)
				canvas.draw_arc(fx.pos, sz * 0.55, 0.0, TAU, 24, p_col, 2.8, true)
				canvas.draw_circle(fx.pos, sz * 0.24, s_col)
			&"iaido_beam":
				var lx := fx.rect.position.x - 52.0
				var rx := fx.rect.end.x + 74.0
				var my := fx.pos.y
				# Razor space-rending horizontal katana beam (kept tight so silhouettes read cleanly)
				var mid_x := (lx + rx) * 0.5
				var beam_h := 16.0 * alpha
				canvas.draw_colored_polygon(PackedVector2Array([
					Vector2(lx, my),
					Vector2(mid_x, my - beam_h),
					Vector2(rx, my),
					Vector2(mid_x, my + beam_h),
				]), g_col)
				canvas.draw_colored_polygon(PackedVector2Array([
					Vector2(lx + 10.0, my),
					Vector2(mid_x, my - beam_h * 0.42),
					Vector2(rx - 10.0, my),
					Vector2(mid_x, my + beam_h * 0.42),
				]), s_col)
				canvas.draw_line(Vector2(lx, my), Vector2(rx, my), p_col, 4.6 * alpha, true)
				for k in range(-2, 3):
					var oy := float(k) * 14.0
					var shift := float(k) * 24.0 * t * float(fx.facing)
					canvas.draw_line(Vector2(lx + 24.0 + shift, my + oy), Vector2(rx - 18.0 + shift * 0.3, my + oy * 0.35), Color(s_col.r, s_col.g, s_col.b, s_col.a * 0.44), 1.8, true)
			&"whirlwind":
				var r := fx.rect.size.x * 0.48 * lerpf(0.75, 1.12, t)
				var spin_off := t * TAU * 1.5 * float(fx.facing)
				# Counter-rotating dual cyan-gold cyclone rings
				canvas.draw_arc(fx.pos, r, spin_off, spin_off + PI * 1.5, 24, g_col, 13.0 * alpha, true)
				canvas.draw_arc(fx.pos, r * 0.88, spin_off + 0.35, spin_off + PI * 1.38, 22, s_col, 6.5 * alpha, true)
				canvas.draw_arc(fx.pos, r * 0.64, -spin_off * 1.25, -spin_off * 1.25 + PI * 1.25, 20, Color(1.0, 0.84, 0.38, 0.56 * alpha), 4.2 * alpha, true)
				# 3 orbiting curved crescent wind-blades
				for b_idx in range(3):
					var ba := spin_off + float(b_idx) * (TAU / 3.0)
					canvas.draw_arc(fx.pos, r * 0.96, ba, ba + 0.68, 8, p_col, 3.2 * alpha, true)
			&"flurry":
				# Multi-angle suspended diamond slash scars (anime flurry Z-star!)
				var angles: Array[float] = [-0.62, 0.08, 0.68, -0.26]
				for k in range(angles.size()):
					var ang := angles[k] * float(fx.facing)
					var d := Vector2(cos(ang), sin(ang)) * (fx.rect.size.x * lerpf(0.54, 0.72, float(k % 2)))
					var perp := Vector2(-d.y, d.x).normalized()
					var offset := Vector2(float(k - 1.5) * 14.0 * float(fx.facing), float((k % 2) * 2 - 1) * 12.0)
					var c_pos := fx.pos + offset
					var thick := lerpf(9.5, 2.0, t)
					canvas.draw_colored_polygon(PackedVector2Array([c_pos - d, c_pos + perp * thick, c_pos + d, c_pos - perp * thick]), g_col)
					canvas.draw_colored_polygon(PackedVector2Array([c_pos - d * 0.9, c_pos + perp * (thick * 0.52), c_pos + d * 0.9, c_pos - perp * (thick * 0.52)]), s_col)
					canvas.draw_line(c_pos - d * 0.85, c_pos + d * 0.85, p_col, 2.4 * alpha, true)
			&"otg_sweep":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, 0.08 * PI, 0.50 * PI, p_col, s_col, g_col, false, t)
				# Ground-hugging skimming molten wave line
				var gx0 := fx.pos.x - fx.rect.size.x * 0.45 * float(fx.facing)
				var gx1 := fx.pos.x + fx.rect.size.x * 0.68 * float(fx.facing)
				canvas.draw_line(Vector2(gx0, FLOOR_Y - 3.0), Vector2(gx1, FLOOR_Y - 5.0), s_col, 8.0 * alpha, true)
				canvas.draw_line(Vector2(gx0, FLOOR_Y - 3.0), Vector2(gx1, FLOOR_Y - 5.0), p_col, 3.0 * alpha, true)
			&"launcher":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.58 * PI, 0.34 * PI, p_col, s_col, g_col, true, t)
				# Lush tapered rising double-helix dragon flame + electric cyan wind ribbons spiraling skyward!
				var base_y := minf(FLOOR_Y - 4.0, fx.pos.y + 72.0)
				var rise_h := 255.0 * lerpf(0.75, 1.15, t)
				for side: int in [-1, 1]:
					var strand_col := Color(1.0, 0.56, 0.14, 0.76 * alpha) if side > 0 else Color(0.24, 0.94, 1.0, 0.74 * alpha)
					var glow_s := Color(strand_col.r, strand_col.g, strand_col.b, strand_col.a * 0.36)
					var prev_p := Vector2.ZERO
					for s in range(17):
						var u := float(s) / 16.0
						var amp := lerpf(38.0, 12.0, u)
						var cur_p := Vector2(fx.pos.x + sin(u * PI * 3.0 + t * 11.0) * amp * float(side), base_y - u * rise_h)
						if s > 0:
							var taper := lerpf(1.0, 0.18, u)
							canvas.draw_line(prev_p, cur_p, glow_s, 17.0 * taper * alpha, true)
							canvas.draw_line(prev_p, cur_p, strand_col, 7.6 * taper * alpha, true)
							canvas.draw_line(prev_p, cur_p, p_col, 2.8 * taper * alpha, true)
						prev_p = cur_p
			&"heavy":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.42 * PI, 0.44 * PI, p_col, s_col, g_col, false, t)
				# Secondary sweeping power wave + jagged energy spikes
				var r := fx.rect.size.x * 0.72 * lerpf(0.82, 1.14, t)
				var c := fx.pos - Vector2(fx.rect.size.x * 0.24 * float(fx.facing), 0.0)
				for k in range(5):
					var ang := lerpf(-0.34 * PI, 0.36 * PI, float(k) / 4.0)
					var dir := Vector2(cos(ang) * float(fx.facing), sin(ang))
					canvas.draw_line(c + dir * (r * 0.78), c + dir * (r * 1.16), p_col, 2.4 * alpha, true)
			&"slam":
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.48 * PI, 0.48 * PI, p_col, s_col, g_col, false, t)
				# Helical corkscrew flame ribbons spiraling smoothly down the dive axis
				for side: int in [-1, 1]:
					var spiral := PackedVector2Array()
					for s in range(25):
						var u := float(s) / 24.0
						var sx := fx.pos.x + sin(u * PI * 2.5 - t * 12.0) * 32.0 * float(side)
						var sy := fx.pos.y - 76.0 + u * 150.0
						spiral.append(Vector2(sx, sy))
					canvas.draw_polyline(spiral, s_col, 4.0 * alpha, true)
					canvas.draw_polyline(spiral, p_col, 1.6 * alpha, true)
			&"flash_counter":
				var left_x := fx.rect.position.x - 95.0
				var right_x := fx.rect.end.x + 95.0
				var mid_y := fx.pos.y
				var mid_x := (left_x + right_x) * 0.5
				var tear_h := 22.0 * alpha
				canvas.draw_colored_polygon(PackedVector2Array([
					Vector2(left_x, mid_y),
					Vector2(mid_x, mid_y - tear_h),
					Vector2(right_x, mid_y),
					Vector2(mid_x, mid_y + tear_h),
				]), g_col)
				canvas.draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), s_col, 12.0 * alpha, true)
				canvas.draw_line(Vector2(left_x, mid_y), Vector2(right_x, mid_y), p_col, 4.8 * alpha, true)
				# Jagged electric cyan lightning arc weaving across the flash tear
				var bolt := PackedVector2Array()
				for s in range(9):
					var u := float(s) / 8.0
					var bx := lerpf(left_x + 20.0, right_x - 20.0, u)
					var zig := (1.0 if s % 2 == 0 else -1.0) * (14.0 * sin(u * PI)) * (1.0 - t * 0.4)
					bolt.append(Vector2(bx, mid_y + zig))
				canvas.draw_polyline(bolt, p_col, 2.2 * alpha, true)
			&"light_thrust":
				var tip := fx.pos + Vector2(fx.rect.size.x * 0.66 * float(fx.facing), 0.0)
				var base := fx.pos - Vector2(fx.rect.size.x * 0.45 * float(fx.facing), 0.0)
				var h := fx.rect.size.y * 0.34 * (1.0 - t * 0.4)
				canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(0.0, -h * 1.4), tip, base + Vector2(0.0, h * 1.4)]), g_col)
				canvas.draw_colored_polygon(PackedVector2Array([base + Vector2(0.0, -h), tip, base + Vector2(0.0, h)]), s_col)
				canvas.draw_line(base, tip, p_col, 4.8 * alpha, true)
				# Twin sonic pressure cone rings perpendicular to thrust axis
				for r_idx in range(2):
					var frac := 0.32 + float(r_idx) * 0.32
					var rc := base.lerp(tip, frac)
					var ry := lerpf(18.0, 44.0, t) * (1.0 - float(r_idx) * 0.25)
					var rx := ry * 0.34
					var ring := PackedVector2Array()
					for s in range(17):
						var a := (float(s) / 16.0) * TAU
						ring.append(rc + Vector2(cos(a) * rx, sin(a) * ry))
					canvas.draw_polyline(ring, s_col if r_idx == 0 else p_col, 2.6 * alpha, true)
			_:
				_draw_luminous_blade_arc(canvas, fx.rect, fx.facing, -0.36 * PI, 0.36 * PI, p_col, s_col, g_col, fx.kind == &"light_up", t)

	# Glowing velocity spark streaks (clamped strictly above FLOOR_Y so needles never pierce floor!)
	for sp: SparkParticle in _sparks:
		var t := clampf(sp.age / sp.duration, 0.0, 1.0)
		var alpha := 1.0 - t
		var col := Color(sp.color.r, sp.color.g, sp.color.b, alpha)
		var head := Vector2(sp.pos.x, minf(sp.pos.y, FLOOR_Y - 1.5))
		var tail := sp.pos - sp.vel * 0.030
		tail.y = minf(tail.y, FLOOR_Y - 1.5)
		canvas.draw_line(tail, head, Color(col.r, col.g, col.b, alpha * 0.45), sp.size * 2.1 * (1.0 - t * 0.4), true)
		canvas.draw_line(tail, head, col, sp.size * (1.0 - t * 0.5), true)


func _draw_luminous_blade_arc(
	canvas: Node2D,
	rect: Rect2,
	facing: int,
	start_a: float,
	end_a: float,
	core_col: Color,
	mid_col: Color,
	glow_col: Color,
	rising: bool,
	t: float
) -> void:
	var center := rect.get_center() - Vector2(rect.size.x * 0.28 * float(facing), 0.0)
	var rx := rect.size.x * 0.74
	var ry := rect.size.y * 0.54
	var steps := 16
	var tail_trim := t * 0.42

	var outer_glow := PackedVector2Array()
	var inner_glow := PackedVector2Array()
	var outer_mid := PackedVector2Array()
	var inner_mid := PackedVector2Array()
	var core_line := PackedVector2Array()

	for i in range(steps + 1):
		var frac := lerpf(tail_trim, 1.0, float(i) / float(steps))
		var ang := lerpf(end_a, start_a, frac) if rising else lerpf(start_a, end_a, frac)
		var local_u := float(i) / float(steps)
		var taper := pow(sin(local_u * PI), 0.85) * lerpf(0.18, 1.0, local_u)
		var dir := Vector2(cos(ang) * rx * float(facing), sin(ang) * ry)

		outer_glow.append(center + dir * 1.12)
		inner_glow.append(center + dir * (1.0 - 0.42 * taper))
		outer_mid.append(center + dir * 1.03)
		inner_mid.append(center + dir * (1.0 - 0.24 * taper))
		core_line.append(center + dir * 0.99)

	var glow_poly := PackedVector2Array()
	for p in outer_glow:
		glow_poly.append(p)
	for i in range(inner_glow.size() - 1, -1, -1):
		glow_poly.append(inner_glow[i])

	var mid_poly := PackedVector2Array()
	for p in outer_mid:
		mid_poly.append(p)
	for i in range(inner_mid.size() - 1, -1, -1):
		mid_poly.append(inner_mid[i])

	canvas.draw_colored_polygon(glow_poly, glow_col)
	canvas.draw_colored_polygon(mid_poly, mid_col)
	canvas.draw_polyline(core_line, core_col, 3.8 * (1.0 - t * 0.45), true)
