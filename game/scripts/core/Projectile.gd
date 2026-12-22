class_name Projectile
extends Area2D

## Enemy projectile (BowAshigaru sniper arrow / SkyTengu crimson feather dart).
## Uses Layer 7 (EnemyHitbox) so PlayerController's DodgeSensor naturally triggers
## Perfect Dodge slow-mo and Flash Counter, and collides cleanly with BreakableProps.

enum Kind {
	ARROW,
	FEATHER_DART,
}

var kind: Kind = Kind.ARROW
var velocity: Vector2 = Vector2.ZERO
var damage: int = 12
var owner_enemy: Node = null
var attack_instance_id: int = 0
var dodged_by_player: bool = false
var reflected_by_player: bool = false
var custom_reflected_damage: int = 0
var custom_reflected_poise: int = 0
var max_lifetime_frames: int = 150
var arena_half_width: float = ArenaGridOverlay.ARENA_HALF_WIDTH

var target_player: PlayerController = null
var enemy_container: Node = null
var prop_container: Node = null
var slash_vfx: SlashVfx = null

var _age_frames: int = 0
var _shape: CollisionShape2D
var _box_size: Vector2 = Vector2(34.0, 14.0)


func _ready() -> void:
	z_index = 14
	collision_layer = 1 << 6 # Layer 7: EnemyHitbox
	collision_mask = (1 << 0) | (1 << 3) | (1 << 7) # WorldStatic | PlayerHurtbox | DodgeSensor
	monitoring = false
	monitorable = true

	_shape = CollisionShape2D.new()
	var rect := RectangleShape2D.new()
	_box_size = Vector2(36.0, 12.0) if kind == Kind.ARROW else Vector2(26.0, 16.0)
	rect.size = _box_size
	_shape.shape = rect
	add_child(_shape)


func get_world_rect() -> Rect2:
	return Rect2(global_position - _box_size * 0.5, _box_size)


## Katana Slash-Deflect (斩矢弹返): reverses incoming arrow/dart into a lethal player-owned counter bolt!
func deflect_by_player(player: PlayerController) -> bool:
	if reflected_by_player:
		return false
	reflected_by_player = true
	dodged_by_player = true
	target_player = player
	_age_frames = 0
	var spd := maxf(velocity.length() * 1.45, 780.0)
	var ret_dir := -velocity.normalized()
	if ret_dir.length_squared() < 0.01:
		ret_dir = Vector2(float(player.runtime.facing), 0.0)
	if is_instance_valid(owner_enemy) and owner_enemy is Node2D:
		var to_owner := ((owner_enemy as Node2D).global_position + Vector2(0.0, -52.0) - global_position).normalized()
		if to_owner.length_squared() > 0.01:
			ret_dir = ret_dir.lerp(to_owner, 0.72).normalized()
	velocity = ret_dir * spd
	queue_redraw()
	return true


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return

	_age_frames += 1
	global_position += velocity * delta

	# Wall / floor / ceiling / lifetime expiration
	if _age_frames >= max_lifetime_frames \
		or absf(global_position.x) > arena_half_width + 24.0 \
		or global_position.y >= CombatArena.FLOOR_Y + 4.0 \
		or global_position.y < -420.0:
		_impact_and_free(false)
		return

	var my_rect := get_world_rect()

	# Cover / destructible prop collision (ShojiScreen blocks 1 arrow & shatters!)
	if prop_container != null:
		for child: Node in prop_container.get_children():
			if not (child is BreakableProp):
				continue
			var prop := child as BreakableProp
			if prop.broken or not prop.blocks_projectiles():
				continue
			if my_rect.intersects(prop.get_world_rect()):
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
				if my_rect.intersects(enemy.hurtbox.get_world_rect()):
					var r_eff := HitEffectData.new()
					r_eff.damage = custom_reflected_damage if custom_reflected_damage > 0 else 38
					r_eff.poise_damage = custom_reflected_poise if custom_reflected_poise > 0 else 45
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
			if my_rect.intersects(d_rect):
				target_player.trigger_perfect_dodge_from_projectile(self)
				return
		if target_player.hurtbox != null and target_player.hurtbox.monitorable:
			if my_rect.intersects(target_player.hurtbox.get_world_rect()):
				var eff := HitEffectData.new()
				eff.damage = damage
				eff.hitstun_frames = 12
				eff.hitstop_frames = 3
				eff.ground_knockback = Vector2(160.0, -70.0)
				eff.hit_flash_frames = 2
				var hit_dir := 1 if velocity.x >= 0.0 else -1
				if target_player.receive_hit(eff, hit_dir):
					_impact_and_free(true)
					return

	queue_redraw()


func _impact_and_free(spawn_sparks: bool) -> void:
	if spawn_sparks and slash_vfx != null:
		var col := Color(0.32, 0.96, 1.0) if reflected_by_player else (Color(1.0, 0.36, 0.32) if kind == Kind.ARROW else Color(1.0, 0.24, 0.44))
		slash_vfx.spawn_spark_burst(global_position, -velocity.normalized() * 140.0 + Vector2(0.0, -70.0), 12 if reflected_by_player else 8, Color(1.0, 0.94, 0.80), col)
	queue_free()


func _draw() -> void:
	var ang := velocity.angle()
	draw_set_transform(Vector2.ZERO, ang)
	if reflected_by_player:
		# Electric cyan-gold deflected counter-bolt streak!
		draw_line(Vector2(-68.0, 0.0), Vector2(20.0, 0.0), Color(0.24, 0.94, 1.0, 0.45), 11.0, true)
		draw_line(Vector2(-44.0, 0.0), Vector2(22.0, 0.0), Color(0.88, 1.0, 1.0, 0.96), 3.6, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(26.0, 0.0), Vector2(8.0, -7.0), Vector2(12.0, 0.0), Vector2(8.0, 7.0),
		]), Color(1.0, 0.96, 0.72, 1.0))
	elif kind == Kind.ARROW:
		# Glowing crimson-gold fletched samurai arrow with crisp flight streak
		draw_line(Vector2(-48.0, 0.0), Vector2(14.0, 0.0), Color(1.0, 0.22, 0.30, 0.38), 5.0, true)
		draw_line(Vector2(-24.0, 0.0), Vector2(16.0, 0.0), Color(0.16, 0.14, 0.18, 0.95), 4.0, true)
		draw_line(Vector2(-22.0, 0.0), Vector2(15.0, 0.0), Color(1.0, 0.88, 0.64, 0.98), 2.0, true)
		# Broadhead arrowhead
		draw_colored_polygon(PackedVector2Array([
			Vector2(21.0, 0.0), Vector2(10.0, -5.0), Vector2(13.0, 0.0), Vector2(10.0, 5.0),
		]), Color(1.0, 0.96, 0.86, 1.0))
		# Crimson feather fletching
		draw_line(Vector2(-22.0, 0.0), Vector2(-28.0, -5.0), Color(1.0, 0.26, 0.34, 0.96), 2.0, true)
		draw_line(Vector2(-22.0, 0.0), Vector2(-28.0, 5.0), Color(1.0, 0.26, 0.34, 0.96), 2.0, true)
	else:
		# SkyTengu ink-crimson razor feather dart
		draw_line(Vector2(-34.0, 0.0), Vector2(10.0, 0.0), Color(1.0, 0.20, 0.42, 0.42), 6.0, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(16.0, 0.0), Vector2(-2.0, -6.5), Vector2(-14.0, 0.0), Vector2(-2.0, 6.5),
		]), Color(0.10, 0.09, 0.16, 0.96))
		draw_polyline(PackedVector2Array([
			Vector2(16.0, 0.0), Vector2(-2.0, -6.5), Vector2(-14.0, 0.0), Vector2(-2.0, 6.5), Vector2(16.0, 0.0),
		]), Color(1.0, 0.28, 0.44, 0.95), 1.8, true)
		draw_line(Vector2(-8.0, 0.0), Vector2(13.0, 0.0), Color(1.0, 0.84, 0.86, 0.95), 1.5, true)
	draw_set_transform(Vector2.ZERO)

	if CombatDirector.show_hitboxes:
		draw_rect(Rect2(-_box_size * 0.5, _box_size), Color(1.0, 0.22, 0.30, 0.88), false, 1.5)
