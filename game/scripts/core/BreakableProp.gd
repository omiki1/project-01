class_name BreakableProp
extends Node2D

## Interactive tactical arena prop supporting 6 archetypes:
## - LANTERN_PILLAR: 2 HP (1 heavy/knockback), shatters for +28 AoE poise burst.
## - OIL_BRAZIER: 1 HP, shatters to ignite a 3.5s burning oil HazardZone (-6 poise/0.5s, locks regen).
## - SHOJI_SCREEN: 1 HP, blocks 1 enemy arrow; player Dash slices cleanly through with zero slowdown.
## - BAMBOO_SPRING: indestructible spring pad, launches player/airborne enemy upward to L2 (Vy = -760).
## - TEA_SHRINE: 1 HP, shatters in decompression corridors to heal player +30 HP.
## - BRITTLE_WALL: 3 HP (1 enemy knockback slam), blocks projectiles undamaged, reveals hidden alcove cache.

enum PropKind {
	LANTERN_PILLAR,
	OIL_BRAZIER,
	SHOJI_SCREEN,
	BAMBOO_SPRING,
	TEA_SHRINE,
	BRITTLE_WALL,
}

const LANTERN := preload("res://assets/arena/lantern.png")
const GLOW := preload("res://assets/arena/glow.tres")
const FLAME_LOOP_TEX := preload("res://assets/vfx/fx_flame_loop.png")
const FLAME_PILLAR_TEX := preload("res://assets/vfx/fx_flame_pillar.png")
const SPARKLE_TEX := preload("res://assets/vfx/fx_sparkle_burst.png")
const PROP_WIDTH := 38.0
const PROP_HEIGHT := 108.0

@export var prop_kind: PropKind = PropKind.LANTERN_PILLAR
@export var secret_reward: StringName = &""

var max_hp: int = 2
var hp: int = 2
var broken: bool = false
var breached_by_enemy_slam: bool = false
var spring_cooldown_frames: int = 0
var depth_z: float = 0.0

var _prop_width: float = PROP_WIDTH
var _prop_height: float = PROP_HEIGHT
var _time: float = 0.0
var _shake_timer: float = 0.0
var _spring_anim: float = 0.0
var _phase_offset: float = 0.0
var _light := PointLight2D.new()
var _custom_tex: Texture2D = null


func _ready() -> void:
	depth_z = DepthPlane.clamp_z(depth_z)
	z_index = DepthPlane.actor_z_index(depth_z) - 1
	texture_filter = TEXTURE_FILTER_NEAREST
	_phase_offset = fposmod(position.x * 0.017, TAU)
	_light.texture = GLOW
	_light.shadow_enabled = false
	_light.range_z_min = -10
	_light.range_z_max = 220
	add_child(_light)
	configure_kind(prop_kind)


func configure_kind(kind: PropKind) -> void:
	prop_kind = kind
	_custom_tex = null
	match prop_kind:
		PropKind.LANTERN_PILLAR:
			max_hp = 2
			_prop_width = 38.0
			_prop_height = 108.0
			_light.texture_scale = 2.1
			_light.position = Vector2(0.0, -76.0)
			_light.color = Color("ff9a4e")
		PropKind.OIL_BRAZIER:
			max_hp = 1
			_prop_width = 56.0
			_prop_height = 54.0
			_light.texture_scale = 2.3
			_light.position = Vector2(0.0, -40.0)
			_light.color = Color("ff8c28")
			_try_load_custom("res://assets/arena/oil_brazier.png")
		PropKind.SHOJI_SCREEN:
			max_hp = 1
			_prop_width = 44.0
			_prop_height = 136.0
			_light.texture_scale = 1.6
			_light.position = Vector2(0.0, -68.0)
			_light.color = Color("e8dfc8")
			_try_load_custom("res://assets/arena/shoji_screen.png")
		PropKind.BAMBOO_SPRING:
			max_hp = 999
			_prop_width = 92.0
			_prop_height = 34.0
			_light.texture_scale = 1.8
			_light.position = Vector2(0.0, -18.0)
			_light.color = Color("4ee69a")
			_try_load_custom("res://assets/arena/bamboo_spring.png")
		PropKind.TEA_SHRINE:
			max_hp = 1
			_prop_width = 62.0
			_prop_height = 92.0
			_light.texture_scale = 2.2
			_light.position = Vector2(0.0, -52.0)
			_light.color = Color("5ce8b6")
			_try_load_custom("res://assets/arena/tea_shrine.png")
		PropKind.BRITTLE_WALL:
			max_hp = 3
			_prop_width = 48.0
			_prop_height = 176.0
			_light.texture_scale = 1.7
			_light.position = Vector2(0.0, -88.0)
			_light.color = Color("7ce8d4")
			_try_load_custom("res://assets/arena/brittle_wall.png")
	hp = max_hp
	broken = false
	breached_by_enemy_slam = false
	_shake_timer = 0.0
	_spring_anim = 0.0
	spring_cooldown_frames = 0
	queue_redraw()


func _try_load_custom(path: String) -> void:
	if ResourceLoader.exists(path):
		var res := load(path)
		if res is Texture2D:
			_custom_tex = res as Texture2D


func reset_prop() -> void:
	hp = max_hp
	broken = false
	breached_by_enemy_slam = false
	_shake_timer = 0.0
	_spring_anim = 0.0
	spring_cooldown_frames = 0
	queue_redraw()


func is_destructible() -> bool:
	return prop_kind != PropKind.BAMBOO_SPRING


func blocks_projectiles() -> bool:
	return prop_kind in [PropKind.SHOJI_SCREEN, PropKind.LANTERN_PILLAR, PropKind.OIL_BRAZIER, PropKind.BRITTLE_WALL]


func takes_projectile_damage() -> bool:
	return prop_kind != PropKind.BRITTLE_WALL


func trigger_spring(actor: Node) -> bool:
	if prop_kind != PropKind.BAMBOO_SPRING or spring_cooldown_frames > 0:
		return false
	spring_cooldown_frames = 14
	_spring_anim = 1.0
	CombatDirector.bamboo_sprung.emit(actor, global_position + Vector2(0.0, -18.0))
	queue_redraw()
	return true


func get_world_rect() -> Rect2:
	return Rect2(global_position + Vector2(-_prop_width * 0.5, -_prop_height), Vector2(_prop_width, _prop_height))


func take_hit(weight: int, hit_dir: int, enemy_slam: bool = false) -> bool:
	if broken or not is_destructible():
		return false
	hp = maxi(0, hp - maxi(1, weight))
	_shake_timer = 0.16
	if hp <= 0:
		broken = true
		breached_by_enemy_slam = enemy_slam
		CombatDirector.prop_shattered.emit(self, global_position + Vector2(0.0, -_prop_height * 0.5), hit_dir)
		queue_redraw()
		return true
	queue_redraw()
	return false


func _physics_process(_delta: float) -> void:
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return
	if spring_cooldown_frames > 0:
		spring_cooldown_frames -= 1


func _process(delta: float) -> void:
	_time += delta
	_light.enabled = not broken
	var base_energy := 0.55 if prop_kind == PropKind.SHOJI_SCREEN else (0.44 + float(max_hp - hp) * 0.14 if prop_kind == PropKind.BRITTLE_WALL else 0.72)
	_light.energy = base_energy + 0.10 * sin(_time * 6.8 + _phase_offset)
	if _shake_timer > 0.0:
		_shake_timer = maxf(0.0, _shake_timer - delta)
	if _spring_anim > 0.0:
		_spring_anim = maxf(0.0, _spring_anim - delta * 3.8)
	queue_redraw()


func _draw() -> void:
	var shake_x := sin(_time * 75.0) * 4.0 * (_shake_timer / 0.16) if _shake_timer > 0.0 else 0.0
	var ox := roundf(shake_x)
	draw_texture_rect(GLOW, Rect2(ox - _prop_width * 0.85, -6.0, _prop_width * 1.7, 14.0), false, Color("08071ce0"))

	match prop_kind:
		PropKind.LANTERN_PILLAR:
			_draw_lantern_pillar(ox)
		PropKind.OIL_BRAZIER:
			_draw_oil_brazier(ox)
		PropKind.SHOJI_SCREEN:
			_draw_shoji_screen(ox)
		PropKind.BAMBOO_SPRING:
			_draw_bamboo_spring(ox)
		PropKind.TEA_SHRINE:
			_draw_tea_shrine(ox)
		PropKind.BRITTLE_WALL:
			_draw_brittle_wall(ox)

	if CombatDirector.show_hitboxes and not broken:
		draw_rect(Rect2(-_prop_width * 0.5, -_prop_height, _prop_width, _prop_height), Color(1.0, 0.76, 0.24, 0.85), false, 1.5)


func _draw_custom_fit(tex: Texture2D, ox: float, max_w: float, max_h: float, squash_y: float = 1.0) -> void:
	var ts := tex.get_size()
	if ts.x <= 0.0 or ts.y <= 0.0:
		return
	var s := minf(max_w / ts.x, max_h / ts.y)
	var dw := ts.x * s
	var dh := ts.y * s * squash_y
	draw_texture_rect(tex, Rect2(ox - dw * 0.5, -dh, dw, dh), false)


func _draw_lantern_pillar(ox: float) -> void:
	if broken:
		var base := Rect2(ox - 15.0, -14.0, 30.0, 14.0)
		draw_texture_rect_region(LANTERN, base, Rect2(8, 94, 30, 14))
		draw_line(Vector2(ox - 10.0, -14.0), Vector2(ox - 2.0, -2.0), Color(0.06, 0.07, 0.10, 0.92), 2.2)
		draw_line(Vector2(ox + 6.0, -14.0), Vector2(ox + 12.0, -4.0), Color(0.06, 0.07, 0.10, 0.90), 1.8)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 13.0, -14.0), Vector2(ox - 12.0, -34.0), Vector2(ox - 5.0, -24.0),
			Vector2(ox + 1.0, -38.0), Vector2(ox + 7.0, -22.0), Vector2(ox + 13.0, -30.0), Vector2(ox + 13.0, -14.0),
		]), Color(0.36, 0.14, 0.17, 0.98))
		draw_polyline(PackedVector2Array([
			Vector2(ox - 12.0, -34.0), Vector2(ox - 5.0, -24.0), Vector2(ox + 1.0, -38.0),
			Vector2(ox + 7.0, -22.0), Vector2(ox + 13.0, -30.0),
		]), Color(0.95, 0.56, 0.28, 0.90), 1.8, true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox + 18.0, 0.0), Vector2(ox + 26.0, -10.0), Vector2(ox + 36.0, -4.0), Vector2(ox + 32.0, 0.0),
		]), Color(0.20, 0.23, 0.30, 0.95))
		var coal_a := 0.55 + 0.35 * sin(_time * 5.2 + _phase_offset)
		draw_circle(Vector2(ox - 2.0, -16.0), 9.0, Color(1.0, 0.48, 0.16, coal_a * 0.45))
		draw_circle(Vector2(ox - 2.0, -16.0), 4.0, Color(1.0, 0.86, 0.42, coal_a))
		return

	var flame := 0.42 + 0.05 * sin(_time * 6.8 + _phase_offset)
	draw_texture_rect(GLOW, Rect2(ox - 70.0, -146.0, 140.0, 140.0), false, Color(1.0, 0.39, 0.08, flame))
	draw_texture_rect(GLOW, Rect2(ox - 58.0, -10.0, 116.0, 33.0), false, Color(1.0, 0.49, 0.11, flame))
	draw_texture(LANTERN, Vector2(ox - floorf(LANTERN.get_width() * 0.5), -PROP_HEIGHT))
	draw_texture_rect(GLOW, Rect2(ox - 24.0, -100.0, 48.0, 48.0), false, Color(1.0, 0.78, 0.29, flame))
	if hp < max_hp:
		var crack := PackedVector2Array([Vector2(ox - 7.0, -49.0), Vector2(ox + 4.0, -41.0),
			Vector2(ox - 3.0, -36.0), Vector2(ox + 7.0, -25.0)])
		draw_polyline(crack, Color("391224"), 4.0)
		draw_polyline(crack, Color("ffde71"), 2.0)


func _draw_oil_brazier(ox: float) -> void:
	if broken:
		# Toppled bronze basin shard resting on scorched deck
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 24.0, 0.0), Vector2(ox - 18.0, -13.0), Vector2(ox + 14.0, -11.0), Vector2(ox + 26.0, 0.0),
		]), Color(0.18, 0.21, 0.22, 0.94))
		draw_line(Vector2(ox - 18.0, -13.0), Vector2(ox + 14.0, -11.0), Color(0.72, 0.62, 0.44, 0.85), 1.6)
		return

	var flick := 0.46 + 0.08 * sin(_time * 8.4 + _phase_offset)
	draw_texture_rect(GLOW, Rect2(ox - 68.0, -96.0, 136.0, 108.0), false, Color(1.0, 0.52, 0.12, flick))
	if _custom_tex != null:
		_draw_custom_fit(_custom_tex, ox, 66.0, 66.0)
	else:
		# Antique bronze tripod bowl + dancing amber oil flame
		draw_line(Vector2(ox - 18.0, -18.0), Vector2(ox - 22.0, 0.0), Color("10131f"), 5.5)
		draw_line(Vector2(ox + 18.0, -18.0), Vector2(ox + 22.0, 0.0), Color("10131f"), 5.5)
		draw_line(Vector2(ox, -16.0), Vector2(ox, 0.0), Color("1e2729"), 4.0)
		var bowl := PackedVector2Array([
			Vector2(ox - 28.0, -34.0), Vector2(ox + 28.0, -34.0),
			Vector2(ox + 20.0, -14.0), Vector2(ox - 20.0, -14.0),
		])
		draw_colored_polygon(bowl, Color("2a3436"))
		draw_polyline(bowl, Color("10131f"), 2.2, true)
		draw_line(Vector2(ox - 27.0, -34.0), Vector2(ox + 27.0, -34.0), Color("bfddff"), 2.0)
	# Animated pixel-art flame crest from BDragon1727 sprite sheets (zero hand-drawn triangles!)
	var p_cw := float(FLAME_PILLAR_TEX.get_width()) / 3.0
	var p_ch := float(FLAME_PILLAR_TEX.get_height())
	var p_idx := posmod(int(floor(_time * 11.0 + _phase_offset)), 3)
	draw_texture_rect_region(
		FLAME_PILLAR_TEX,
		Rect2(ox - 19.0, -76.0, 38.0, 46.0),
		Rect2(float(p_idx) * p_cw, 0.0, p_cw, p_ch),
		Color(1.0, 0.92, 0.78, 0.94)
	)
	var l_cw := float(FLAME_LOOP_TEX.get_width()) / 4.0
	var l_ch := float(FLAME_LOOP_TEX.get_height())
	var l_idx := posmod(int(floor(_time * 13.0 + _phase_offset * 1.3)), 4)
	draw_texture_rect_region(
		FLAME_LOOP_TEX,
		Rect2(ox - 16.0, -64.0, 32.0, 32.0),
		Rect2(float(l_idx) * l_cw, 0.0, l_cw, l_ch),
		Color(1.0, 0.88, 0.62, 0.90)
	)


func _draw_shoji_screen(ox: float) -> void:
	if broken:
		# Broken wooden bottom rail + torn white washi strips
		draw_rect(Rect2(ox - 20.0, -12.0, 40.0, 12.0), Color("1f1c24"), true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 16.0, -12.0), Vector2(ox - 12.0, -28.0), Vector2(ox - 4.0, -18.0), Vector2(ox - 2.0, -12.0),
		]), Color(0.90, 0.87, 0.80, 0.82))
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox + 6.0, -12.0), Vector2(ox + 14.0, -24.0), Vector2(ox + 18.0, -12.0),
		]), Color(0.90, 0.87, 0.80, 0.78))
		return

	draw_texture_rect(GLOW, Rect2(ox - 44.0, -140.0, 88.0, 146.0), false, Color(0.92, 0.88, 0.78, 0.18))
	if _custom_tex != null:
		_draw_custom_fit(_custom_tex, ox, 58.0, 138.0)
	else:
		# High-contrast warm ivory washi paper grid framed in dark charcoal wood
		draw_rect(Rect2(ox - 20.0, -136.0, 40.0, 136.0), Color("14151e"), true)
		draw_rect(Rect2(ox - 16.0, -132.0, 32.0, 114.0), Color("e6dfce"), true)
		draw_rect(Rect2(ox - 16.0, -18.0, 32.0, 16.0), Color("282430"), true)
		# Shoji wooden lattice bars
		draw_line(Vector2(ox, -132.0), Vector2(ox, -18.0), Color("1a1922"), 2.2)
		for row in range(1, 5):
			var ry := -132.0 + float(row) * 22.8
			draw_line(Vector2(ox - 16.0, ry), Vector2(ox + 16.0, ry), Color("1a1922"), 2.0)
		draw_line(Vector2(ox - 20.0, -136.0), Vector2(ox + 20.0, -136.0), Color("bfddff"), 1.6)


func _draw_bamboo_spring(ox: float) -> void:
	var squash := 1.0 - _spring_anim * 0.34
	var pulse := 0.34 + 0.14 * sin(_time * 5.0 + _phase_offset)
	draw_texture_rect(GLOW, Rect2(ox - 64.0, -52.0, 128.0, 64.0), false, Color(0.28, 0.88, 0.56, pulse))
	if _custom_tex != null:
		_draw_custom_fit(_custom_tex, ox, 102.0, 42.0, squash)
	else:
		var arch_h := 24.0 * squash
		draw_rect(Rect2(ox - 42.0, -10.0, 16.0, 10.0), Color("231c28"), true)
		draw_rect(Rect2(ox + 26.0, -10.0, 16.0, 10.0), Color("231c28"), true)
		var pts := PackedVector2Array()
		for i in range(9):
			var u := float(i) / 8.0
			var bx := lerpf(-44.0, 44.0, u)
			var by := -8.0 - sin(u * PI) * arch_h
			pts.append(Vector2(ox + bx, by))
		draw_polyline(pts, Color("10131f"), 11.0, true)
		draw_polyline(pts, Color("45b87a"), 7.0, true)
		draw_polyline(pts, Color("b4ffd6"), 2.2, true)
	# Rising pixel-art spring affordance icon + jade sparkle burst
	var chev_y := -42.0 - fmod(_time * 20.0, 14.0)
	var chev_a := 0.55 + 0.35 * sin(_time * 5.0 + _phase_offset)
	UiAssets.draw_icon(self, &"up_arrow", Vector2(ox, chev_y), 18.0, Color(0.56, 0.98, 0.78, chev_a))
	var sp_cw := float(SPARKLE_TEX.get_width()) / 6.0
	var sp_ch := float(SPARKLE_TEX.get_height())
	var sp_idx := posmod(int(floor(_time * 8.0 + _phase_offset)), 6)
	draw_texture_rect_region(
		SPARKLE_TEX,
		Rect2(ox - 12.0, -32.0, 24.0, 24.0),
		Rect2(float(sp_idx) * sp_cw, 0.0, sp_cw, sp_ch),
		Color(0.52, 0.98, 0.74, 0.55)
	)


func _draw_tea_shrine(ox: float) -> void:
	if broken:
		draw_rect(Rect2(ox - 24.0, -14.0, 48.0, 14.0), Color("232833"), true)
		draw_line(Vector2(ox - 24.0, -14.0), Vector2(ox + 24.0, -14.0), Color("5ce8b6"), 1.6)
		return
	var pulse := 0.44 + 0.14 * sin(_time * 4.4 + _phase_offset)
	draw_texture_rect(GLOW, Rect2(ox - 66.0, -110.0, 132.0, 120.0), false, Color(0.36, 0.91, 0.71, pulse))
	if _custom_tex != null:
		_draw_custom_fit(_custom_tex, ox, 76.0, 96.0)
	else:
		# Weathered stone hokora shrine with serene jade healing glow
		draw_rect(Rect2(ox - 24.0, -68.0, 48.0, 68.0), Color("10131f"), true)
		draw_rect(Rect2(ox - 21.0, -65.0, 42.0, 63.0), Color("303a48"), true)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 34.0, -66.0), Vector2(ox, -92.0), Vector2(ox + 34.0, -66.0),
		]), Color("252c38"))
		draw_polyline(PackedVector2Array([
			Vector2(ox - 34.0, -66.0), Vector2(ox, -92.0), Vector2(ox + 34.0, -66.0),
		]), Color("bfddff"), 1.8, true)
		draw_circle(Vector2(ox, -44.0), 11.0, Color(0.36, 0.91, 0.71, 0.92))
		draw_circle(Vector2(ox, -44.0), 5.0, Color(0.92, 1.0, 0.96, 1.0))


func _draw_brittle_wall(ox: float) -> void:
	var pulse := 0.34 + 0.12 * sin(_time * 4.6 + _phase_offset)
	if broken:
		# Recessed dark timber archway hinting at the opened hidden alcove + shattered rubble base
		draw_rect(Rect2(ox - 24.0, -176.0, 48.0, 176.0), Color(0.07, 0.08, 0.11, 0.88), true)
		draw_rect(Rect2(ox - 16.0, -162.0, 32.0, 148.0), Color(0.04, 0.05, 0.08, 0.92), true)
		draw_texture_rect(GLOW, Rect2(ox - 34.0, -148.0, 68.0, 128.0), false, Color(0.45, 0.92, 0.80, 0.14 + 0.05 * sin(_time * 3.8 + _phase_offset)))
		draw_rect(Rect2(ox - 24.0, -176.0, 8.0, 176.0), Color("1f1b24"), true)
		draw_rect(Rect2(ox + 16.0, -176.0, 8.0, 176.0), Color("1f1b24"), true)
		draw_rect(Rect2(ox - 26.0, -176.0, 52.0, 14.0), Color("28232e"), true)
		draw_line(Vector2(ox - 26.0, -176.0), Vector2(ox + 26.0, -176.0), Color(0.62, 0.86, 0.84, 0.45), 1.6)
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 30.0, 0.0), Vector2(ox - 24.0, -16.0), Vector2(ox - 8.0, -11.0),
			Vector2(ox + 4.0, -18.0), Vector2(ox + 18.0, -10.0), Vector2(ox + 30.0, 0.0),
		]), Color("353944"))
		draw_colored_polygon(PackedVector2Array([
			Vector2(ox - 18.0, 0.0), Vector2(ox - 12.0, -9.0), Vector2(ox + 10.0, -12.0), Vector2(ox + 20.0, 0.0),
		]), Color("252832"))
		draw_line(Vector2(ox - 24.0, -16.0), Vector2(ox + 4.0, -18.0), Color(0.76, 0.78, 0.82, 0.55), 1.4)
		return

	# Subtle emerald/gold light seeping from behind the hidden alcove
	var dmg_stage := clampi(max_hp - hp, 0, 2)
	var seep_alpha := 0.18 + float(dmg_stage) * 0.14 + pulse * 0.20
	draw_texture_rect(GLOW, Rect2(ox - 58.0, -174.0, 116.0, 174.0), false, Color(0.49, 0.91, 0.83, seep_alpha * 0.65))
	draw_texture_rect(GLOW, Rect2(ox - 40.0, -126.0, 80.0, 96.0), false, Color(0.98, 0.84, 0.46, seep_alpha * 0.42))

	if _custom_tex != null:
		_draw_custom_fit(_custom_tex, ox, 56.0, 178.0)
	else:
		# Dark timber-and-plaster dojo wall (48x176) with vertical wooden studs & plaster panels
		draw_rect(Rect2(ox - 24.0, -176.0, 48.0, 176.0), Color("14151e"), true)
		draw_rect(Rect2(ox - 20.0, -172.0, 40.0, 168.0), Color("3c404c"), true)
		# Lower timber wainscot & upper lintel cross-beams
		draw_rect(Rect2(ox - 20.0, -34.0, 40.0, 32.0), Color("24202b"), true)
		draw_rect(Rect2(ox - 22.0, -176.0, 44.0, 10.0), Color("24202b"), true)
		draw_rect(Rect2(ox - 20.0, -106.0, 40.0, 7.0), Color("231f2a"), true)
		# Vertical wooden studs
		draw_rect(Rect2(ox - 24.0, -176.0, 6.0, 176.0), Color("1e1a24"), true)
		draw_rect(Rect2(ox - 2.0, -172.0, 4.0, 168.0), Color("231f2a"), true)
		draw_rect(Rect2(ox + 18.0, -176.0, 6.0, 176.0), Color("1e1a24"), true)
		# Subtle plaster stone-block seam shading
		draw_line(Vector2(ox - 18.0, -140.0), Vector2(ox + 18.0, -140.0), Color(0.18, 0.20, 0.26, 0.72), 1.5)
		draw_line(Vector2(ox - 18.0, -70.0), Vector2(ox + 18.0, -70.0), Color(0.18, 0.20, 0.26, 0.72), 1.5)
		draw_line(Vector2(ox - 24.0, -176.0), Vector2(ox + 24.0, -176.0), Color("bfddff"), 1.6)

	# Glowing diagonal mortar cracks (brighter & wider as hp drops 3 -> 2 -> 1)
	var crack_w := 2.0 + float(dmg_stage) * 1.15
	var glow_col := Color(0.56, 0.94, 0.84, 0.62 + float(dmg_stage) * 0.16)
	var core_col := Color(1.0, 0.92, 0.62, 0.75 + float(dmg_stage) * 0.12)
	var main_crack := PackedVector2Array([
		Vector2(ox - 14.0, -146.0),
		Vector2(ox - 3.0, -124.0),
		Vector2(ox + 9.0, -102.0),
		Vector2(ox - 4.0, -78.0),
		Vector2(ox + 11.0, -52.0),
	])
	draw_polyline(main_crack, Color("10121a"), crack_w + 2.4, true)
	draw_polyline(main_crack, glow_col, crack_w, true)
	draw_polyline(main_crack, core_col, maxf(1.2, crack_w * 0.45), true)
	if dmg_stage >= 1:
		var branch_a := PackedVector2Array([
			Vector2(ox + 9.0, -102.0),
			Vector2(ox + 17.0, -118.0),
			Vector2(ox + 14.0, -134.0),
		])
		draw_polyline(branch_a, Color("10121a"), crack_w + 1.8, true)
		draw_polyline(branch_a, glow_col, crack_w * 0.85, true)
	if dmg_stage >= 2:
		var branch_b := PackedVector2Array([
			Vector2(ox - 4.0, -78.0),
			Vector2(ox - 16.0, -64.0),
			Vector2(ox - 12.0, -40.0),
		])
		draw_polyline(branch_b, Color("10121a"), crack_w + 2.0, true)
		draw_polyline(branch_b, core_col, crack_w * 0.9, true)
