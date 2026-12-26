class_name Projectile
extends Area2D

## Enemy & Boss projectiles (BowAshigaru Arrow, SkyTengu/Boss Kite Feather Dart,
## Boss Warden Ember Orb Fireball, Boss Swordmaster Crimson Moon Wave).
## Rendered exclusively with animated pixel-art VFX sprite strips (zero hand-drawn shapes).

enum Kind {
	ARROW,
	FEATHER_DART,
	EMBER_ORB,
	MOON_WAVE,
}

const SHEET_DEFS: Dictionary = {
	&"arrow": {"path": "res://assets/vfx/proj_arrow.png", "frames": 5},
	&"feather_dart": {"path": "res://assets/vfx/proj_feather_dart.png", "frames": 5},
	&"ember_orb": {"path": "res://assets/vfx/proj_ember_orb.png", "frames": 4},
	&"moon_wave": {"path": "res://assets/vfx/proj_moon_wave.png", "frames": 4},
	&"deflected": {"path": "res://assets/vfx/proj_deflected_bolt.png", "frames": 5},
}
static var _tex_cache: Dictionary = {}

var kind: Kind = Kind.ARROW
var velocity: Vector2 = Vector2.ZERO
var depth_z: float = 0.0
var depth_vel: float = 0.0
var damage: int = 12
var owner_enemy: Node = null
var attack_instance_id: int = 0
var dodged_by_player: bool = false
var reflected_by_player: bool = false
var custom_reflected_damage: int = 0
var custom_reflected_poise: int = 0
var max_lifetime_frames: int = 150
var arena_half_width: float = ArenaGridOverlay.ARENA_HALF_WIDTH
var source_tag: StringName = &""

var target_player: PlayerController = null
var enemy_container: Node = null
var prop_container: Node = null
var slash_vfx: SlashVfx = null

var _age_frames: int = 0
var _shape: CollisionShape2D
var _box_size: Vector2 = Vector2(34.0, 14.0)


static func _get_sheet(key: StringName) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key] as Texture2D
	var def: Dictionary = SHEET_DEFS.get(key, {})
	if def.is_empty():
		return null
	var tex := ResourceLoader.load(String(def["path"])) as Texture2D
	if tex != null:
		_tex_cache[key] = tex
	return tex


func _ready() -> void:
	depth_z = DepthPlane.clamp_z(depth_z)
	z_index = DepthPlane.actor_z_index(depth_z)
	texture_filter = TEXTURE_FILTER_NEAREST
	collision_layer = 1 << 6 # Layer 7: EnemyHitbox
	collision_mask = (1 << 0) | (1 << 3) | (1 << 7) # WorldStatic | PlayerHurtbox | DodgeSensor
	monitoring = false
	monitorable = true

	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	match kind:
		Kind.ARROW:
			_box_size = Vector2(36.0, 14.0)
		Kind.FEATHER_DART:
			_box_size = Vector2(28.0, 16.0)
		Kind.EMBER_ORB:
			_box_size = Vector2(38.0, 30.0)
		Kind.MOON_WAVE:
			_box_size = Vector2(34.0, 62.0)
	rect.size = _box_size
	_shape.shape = rect
	add_child(_shape)


func get_world_rect() -> Rect2:
	return Rect2(global_position - _box_size * 0.5, _box_size)


## Katana Slash-Deflect (斩矢弹返): reverses incoming projectile into a lethal player-owned counter bolt!
func deflect_by_player(player: PlayerController) -> bool:
	if reflected_by_player:
		return false
	reflected_by_player = true
	dodged_by_player = true
	target_player = player
	_age_frames = 0
	var prev_plane_y := global_position.y - depth_z
	depth_z = DepthPlane.clamp_z(player.depth_z)
	global_position.y = prev_plane_y + depth_z
	depth_vel = 0.0
	z_index = DepthPlane.actor_z_index(depth_z)
	var spd := maxf(velocity.length() * 1.45, 780.0)
	var ret_dir := -velocity.normalized()
	if ret_dir.length_squared() < 0.01:
		ret_dir = Vector2(float(player.runtime.facing), 0.0)
	if is_instance_valid(owner_enemy) and owner_enemy is Node2D:
		var owner_n := owner_enemy as Node2D
		var owner_z := DepthPlane.get_depth_z(owner_n)
		var owner_plane := Vector2(owner_n.global_position.x, DepthPlane.get_plane_y(owner_n) - 52.0)
		var my_plane := Vector2(global_position.x, global_position.y - depth_z)
		var to_owner_vec := owner_plane - my_plane
		if to_owner_vec.length_squared() > 0.01:
			ret_dir = ret_dir.lerp(to_owner_vec.normalized(), 0.72).normalized()
			var flight_t := clampf(to_owner_vec.length() / maxf(1.0, spd), 0.08, 1.0)
			depth_vel = clampf((owner_z - depth_z) / flight_t, -420.0, 420.0)
	velocity = ret_dir * spd
	queue_redraw()
	return true


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return

	_age_frames += 1
	var prev_z := depth_z
	depth_z = DepthPlane.clamp_z(depth_z + depth_vel * delta)
	var dz_applied := depth_z - prev_z
	global_position += velocity * delta + Vector2(0.0, dz_applied)
	z_index = DepthPlane.actor_z_index(depth_z)
	var plane_y := global_position.y - depth_z

	if _age_frames >= max_lifetime_frames \
		or absf(global_position.x) > arena_half_width + 32.0 \
		or plane_y >= CombatArena.FLOOR_Y + 6.0 \
		or plane_y < -420.0:
		_impact_and_free(false)
		return

	var my_rect := get_world_rect()

	# Cover / destructible prop collision (ShojiScreen blocks 1 projectile & shatters!)
	if prop_container != null:
		for child: Node in prop_container.get_children():
			if not (child is BreakableProp):
				continue
			var prop := child as BreakableProp
			if prop.broken or not prop.blocks_projectiles():
				continue
			if DepthPlane.rects_hit_25d(my_rect, depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND):
				if prop.takes_projectile_damage():
					var dir := 1 if velocity.x >= 0.0 else -1
					prop.take_hit(1, dir)
				_impact_and_free(true)
				return

	# Reflected player counter-bolt: strikes enemies for heavy damage + poise break!
	if reflected_by_player:
		if enemy_container != null:
			for child: Node in enemy_container.get_children():
				if not (child is EnemyController):
					continue
				var enemy := child as EnemyController
				if enemy.state == EnemyController.State.DEAD or enemy.hurtbox == null:
					continue
				if DepthPlane.rects_hit_25d(my_rect, depth_z, enemy.hurtbox.get_world_rect(), enemy.depth_z, DepthPlane.Z_PROJECTILE_BAND + 10.0):
					var r_eff := HitEffectData.new()
					r_eff.damage = custom_reflected_damage if custom_reflected_damage > 0 else (48 if kind in [Kind.EMBER_ORB, Kind.MOON_WAVE] else 38)
					r_eff.poise_damage = custom_reflected_poise if custom_reflected_poise > 0 else (56 if kind in [Kind.EMBER_ORB, Kind.MOON_WAVE] else 45)
					r_eff.hitstun_frames = 24
					r_eff.hitstop_frames = 6
					r_eff.is_launcher = true
					r_eff.launch_velocity = Vector2(120.0, -420.0)
					r_eff.ground_knockback = Vector2(240.0, -140.0)
					r_eff.air_knockback = Vector2(220.0, -240.0)
					r_eff.camera_shake_trauma = 0.52
					r_eff.camera_punch_px = 14.0
					r_eff.hit_flash_frames = 3
					var hit_dir := 1 if velocity.x >= 0.0 else -1
					var out := enemy.receive_hit(r_eff, hit_dir, &"deflected_projectile", global_position)
					if not bool(out.get("ignored", false)):
						CombatDirector.record_player_hit(target_player, enemy, r_eff, &"deflected_projectile", "斩矢弹返", global_position, hit_dir, out)
						CombatDirector.player_projectile_hit.emit(self, enemy, global_position)
					_impact_and_free(true)
					return
		queue_redraw()
		return

	# Player blade-deflect / perfect dodge / hurtbox checks
	if not dodged_by_player and target_player != null \
		and target_player.state != PlayerController.State.DEAD:
		if target_player.try_deflect_projectile(self):
			return
		if target_player.runtime.perfect_dodge_window_frames > 0:
			var d_rect := Rect2(target_player.global_position + Vector2(-39.0, -110.0), Vector2(78.0, 110.0))
			if DepthPlane.rects_hit_25d(my_rect, depth_z, d_rect, target_player.depth_z, DepthPlane.Z_DEFLECT_BAND):
				target_player.trigger_perfect_dodge_from_projectile(self)
				return
		if target_player.hurtbox != null and target_player.hurtbox.monitorable:
			if DepthPlane.rects_hit_25d(my_rect, depth_z, target_player.hurtbox.get_world_rect(), target_player.depth_z, DepthPlane.Z_PROJECTILE_BAND):
				var eff := HitEffectData.new()
				eff.damage = damage
				eff.hitstun_frames = 14 if kind in [Kind.EMBER_ORB, Kind.MOON_WAVE] else 12
				eff.hitstop_frames = 4 if kind in [Kind.EMBER_ORB, Kind.MOON_WAVE] else 3
				eff.ground_knockback = Vector2(200.0 if kind in [Kind.EMBER_ORB, Kind.MOON_WAVE] else 160.0, -70.0)
				eff.hit_flash_frames = 2
				var hit_dir := 1 if velocity.x >= 0.0 else -1
				if target_player.receive_hit(eff, hit_dir):
					_impact_and_free(true)
					return

	queue_redraw()


## Wave 5「踏羽」: a deflected Kite feather dart that ends its flight in-bounds
## leaves a one-shot FeatherStep perch for the player via the arena spawner group.
func _maybe_leave_feather_step() -> void:
	if kind != Kind.FEATHER_DART or not reflected_by_player:
		return
	if not is_instance_valid(owner_enemy) or not (owner_enemy is ChapterBoss):
		return
	if (owner_enemy as ChapterBoss).kind != ChapterBoss.Kind.KITE:
		return
	var plane_y := global_position.y - depth_z
	if plane_y > CombatArena.FLOOR_Y - 40.0:
		return
	if absf(global_position.x) > arena_half_width - 64.0:
		return
	for spawner: Node in get_tree().get_nodes_in_group("feather_step_spawner"):
		if spawner != null and spawner.has_method("_spawn_feather_step_at"):
			spawner.call("_spawn_feather_step_at", global_position, depth_z, owner_enemy)
			break


func _impact_and_free(spawn_sparks: bool) -> void:
	_maybe_leave_feather_step()
	if spawn_sparks and slash_vfx != null:
		if reflected_by_player:
			slash_vfx.spawn_sprite_fx(&"hit_burst_ring", global_position, 1, Vector2(1.4, 1.4), 0.0, 0.24, Color(0.45, 0.98, 1.0))
		elif kind == Kind.EMBER_ORB:
			slash_vfx.spawn_sprite_fx(&"fx_fire_burst", global_position, 1, Vector2(1.6, 1.6), 0.0, 0.28, Color(1.0, 0.84, 0.48))
			slash_vfx.spawn_sprite_fx(&"fx_explosion_32", global_position, 1, Vector2(2.0, 2.0), 0.0, 0.24, Color(1.0, 0.68, 0.28))
		elif kind == Kind.MOON_WAVE:
			slash_vfx.spawn_sprite_fx(&"hit_crimson_splash", global_position, 1, Vector2(1.5, 1.5), 0.0, 0.24, Color(1.0, 0.42, 0.48))
		else:
			slash_vfx.spawn_sprite_fx(&"fx_explosion_32", global_position, 1, Vector2(1.3, 1.3), 0.0, 0.20, Color(1.0, 0.72, 0.48))
	queue_free()


func _draw() -> void:
	var ang := velocity.angle()
	var sheet_key: StringName = &"arrow"
	var draw_scale := Vector2(2.6, 2.2)
	var tint := Color.WHITE
	if reflected_by_player:
		sheet_key = &"deflected"
		draw_scale = Vector2(3.2, 2.8)
		tint = Color(0.82, 0.98, 1.0, 1.0)
	else:
		match kind:
			Kind.ARROW:
				sheet_key = &"arrow"
				draw_scale = Vector2(2.8, 2.2)
				tint = Color(1.0, 0.86, 0.76)
			Kind.FEATHER_DART:
				sheet_key = &"feather_dart"
				draw_scale = Vector2(2.6, 2.4)
				tint = Color(0.58, 0.94, 1.0) if (owner_enemy is ChapterBoss) else Color(1.0, 0.46, 0.66)
			Kind.EMBER_ORB:
				sheet_key = &"ember_orb"
				draw_scale = Vector2(2.5, 2.5)
				tint = Color(1.0, 0.90, 0.66)
			Kind.MOON_WAVE:
				sheet_key = &"moon_wave"
				draw_scale = Vector2(3.2, 4.2)
				tint = Color(1.0, 0.34, 0.48)

	var tex := _get_sheet(sheet_key)
	if tex != null:
		var frames := int(SHEET_DEFS[sheet_key]["frames"])
		var f_idx := (_age_frames / 3) % maxi(1, frames)
		var cw := float(tex.get_width()) / float(frames)
		var ch := float(tex.get_height())
		var src := Rect2(float(f_idx) * cw, 0.0, cw, ch)
		draw_set_transform(Vector2.ZERO, ang, draw_scale)
		draw_texture_rect_region(tex, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), src, tint)
		draw_set_transform(Vector2.ZERO)

	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-_box_size * 0.5, _box_size), Color(1.0, 0.22, 0.30, 0.88), false, 1.5)
