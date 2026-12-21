class_name CombatArena
extends Node2D

signal encounter_won(at: Vector2)
signal wave_cleared(stage: int)

const FLOOR_Y := ArenaGridOverlay.FLOOR_Y
const ARENA_HALF_WIDTH := ArenaGridOverlay.ARENA_HALF_WIDTH
const PLAYER_SPAWN := Vector2(-120.0, FLOOR_Y)
const SLAM_AOE_RADIUS := 148.0
const PROP_SHATTER_RADIUS := 138.0
const PLATFORM_Y := ArenaGridOverlay.PLATFORM_Y
const PLATFORM_WIDTH := ArenaGridOverlay.PLATFORM_WIDTH
const PLATFORM_XS := ArenaGridOverlay.PLATFORM_XS
const PROP_XS: Array[float] = [-495.0, 495.0]

var player: PlayerController
var camera_rig: CameraRig
var slash_vfx: SlashVfx
var afterimage_pool: AfterimagePool
var scarf_trail: ScarfTrail
var weapon_trail: WeaponBladeTrail
var floating_text: FloatingTextLayer
var combat_audio: CombatAudio
var impact_overlay: ImpactOverlay
var arena_grid: ArenaGridOverlay
var prop_container: Node2D
var enemy_container: Node2D
var combat_hud: CombatHUD
var debug_hud: DebugHUD
var session: ArenaSession

var _current_wave: int = 1
var _gauntlet_active: bool = false
var _gauntlet_stage: int = 0
var _gauntlet_transition_frames: int = 0


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	_build_world_bounds()

	arena_grid = ArenaGridOverlay.new()
	add_child(arena_grid)

	afterimage_pool = AfterimagePool.new()
	add_child(afterimage_pool)

	scarf_trail = ScarfTrail.new()
	add_child(scarf_trail)

	weapon_trail = WeaponBladeTrail.new()
	add_child(weapon_trail)

	slash_vfx = SlashVfx.new()
	add_child(slash_vfx)

	floating_text = FloatingTextLayer.new()
	add_child(floating_text)

	combat_audio = CombatAudio.new()
	add_child(combat_audio)

	prop_container = Node2D.new()
	prop_container.name = "PropContainer"
	add_child(prop_container)
	_build_breakable_props()

	enemy_container = Node2D.new()
	enemy_container.name = "EnemyContainer"
	add_child(enemy_container)

	player = PlayerController.new()
	player.name = "Player"
	player.slash_vfx = slash_vfx
	player.afterimage_pool = afterimage_pool
	player.scarf_trail = scarf_trail
	player.weapon_trail = weapon_trail
	player.enemy_container = enemy_container
	player.prop_container = prop_container
	add_child(player)
	scarf_trail.anchor_node = player
	player.reset_to_spawn(PLAYER_SPAWN)

	arena_grid.player_ref = player
	arena_grid.enemy_container_ref = enemy_container

	camera_rig = CameraRig.new()
	camera_rig.name = "CameraRig"
	camera_rig.target_node = player
	add_child(camera_rig)
	camera_rig.make_current()
	camera_rig.snap_to_target()
	arena_grid.camera_ref = camera_rig

	var impact_layer := CanvasLayer.new()
	impact_layer.name = "ImpactLayer"
	impact_layer.layer = 1
	impact_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(impact_layer)

	# Grade the world before screen flashes and HUD text.
	var grade := ColorRect.new()
	grade.name = "MoonlightGrade"
	grade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	grade.material = preload("res://assets/arena/ink_grade.tres")
	impact_layer.add_child(grade)
	grade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	impact_overlay = ImpactOverlay.new()
	impact_layer.add_child(impact_overlay)

	var hud_layer := CanvasLayer.new()
	hud_layer.name = "HUDLayer"
	hud_layer.layer = 5
	hud_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(hud_layer)

	combat_hud = CombatHUD.new()
	combat_hud.player = player
	hud_layer.add_child(combat_hud)

	debug_hud = DebugHUD.new()
	debug_hud.player = player
	debug_hud.enemy_container = enemy_container
	hud_layer.add_child(debug_hud)

	CombatDirector.slam_impacted.connect(_on_slam_impacted)
	CombatDirector.prop_shattered.connect(_on_prop_shattered)
	CombatDirector.enemy_defeated.connect(_on_enemy_defeated)

	spawn_wave(1)
	# Embedded arenas (including the simulation runner) are controlled by their host.
	if get_tree().current_scene == self:
		open_frontend()


func open_frontend() -> void:
	if session != null:
		return
	# The prototype's effects and debug layers used ALWAYS for manual frame stepping.
	# They must also freeze for a real menu pause. Only the session stays interactive.
	for child in find_children("*", "", true, false):
		if child.process_mode == Node.PROCESS_MODE_ALWAYS:
			child.process_mode = Node.PROCESS_MODE_INHERIT
	session = ArenaSession.new()
	session.arena = self
	add_child(session)


func _build_breakable_props() -> void:
	for px: float in PROP_XS:
		var prop := BreakableProp.new()
		prop.position = Vector2(px, FLOOR_Y)
		prop_container.add_child(prop)


func _reset_breakable_props() -> void:
	if prop_container == null:
		return
	for child: Node in prop_container.get_children():
		if child is BreakableProp:
			(child as BreakableProp).reset_prop()


func _build_world_bounds() -> void:
	var bounds := Node2D.new()
	bounds.name = "WorldBounds"
	add_child(bounds)

	var floor_body := StaticBody2D.new()
	floor_body.name = "FloorStatic"
	floor_body.collision_layer = 1 << 0
	floor_body.collision_mask = 0
	var floor_col := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(ARENA_HALF_WIDTH * 2.0 + 160.0, 120.0)
	floor_col.shape = floor_rect
	floor_col.position = Vector2(0.0, FLOOR_Y + 60.0)
	floor_body.add_child(floor_col)
	bounds.add_child(floor_body)

	for side: int in [-1, 1]:
		var wall := StaticBody2D.new()
		wall.name = "LeftWall" if side < 0 else "RightWall"
		wall.collision_layer = 1 << 0
		wall.collision_mask = 0
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(64.0, 1100.0)
		col.shape = rect
		col.position = Vector2(float(side) * (ARENA_HALF_WIDTH + 32.0), FLOOR_Y - 480.0)
		wall.add_child(col)
		bounds.add_child(wall)

	# Elevated One-Way Wooden Dojo Platforms (Layer 9 = 1 << 8, S+Space / Down+A drop-through)
	for plat_x: float in PLATFORM_XS:
		var plat := StaticBody2D.new()
		plat.name = "OneWayPlatform_%d" % int(plat_x)
		plat.collision_layer = 1 << 8
		plat.collision_mask = 0
		var p_col := CollisionShape2D.new()
		var p_rect := RectangleShape2D.new()
		p_rect.size = Vector2(PLATFORM_WIDTH, 16.0)
		p_col.shape = p_rect
		p_col.position = Vector2(plat_x, PLATFORM_Y + 8.0)
		p_col.one_way_collision = true
		p_col.one_way_collision_margin = 8.0
		plat.add_child(p_col)
		bounds.add_child(plat)


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf((event as InputEventJoypadMotion).axis_value) > 0.35):
		CombatDirector.set_input_device(&"gamepad")
	elif event is InputEventKey or event is InputEventMouseButton:
		CombatDirector.set_input_device(&"keyboard")


func _unhandled_input(event: InputEvent) -> void:
	if session != null and not session.is_fighting():
		return
	if not (event is InputEventKey):
		return
	var ke := event as InputEventKey
	if not ke.pressed or ke.echo:
		return
	match ke.keycode:
		KEY_TAB, KEY_H:
			CombatDirector.toggle_combo_guide()
		KEY_F1:
			CombatDirector.toggle_hitboxes()
		KEY_F2:
			CombatDirector.toggle_debug_hud()
		KEY_F3:
			CombatDirector.cycle_time_scale()
		KEY_F4:
			CombatDirector.request_single_step()
		KEY_F5, KEY_R:
			reset_arena()
		KEY_1:
			_gauntlet_active = false
			spawn_wave(1)
		KEY_2:
			_gauntlet_active = false
			spawn_wave(2)
		KEY_3:
			_gauntlet_active = false
			spawn_wave(3)
		KEY_4:
			_gauntlet_active = false
			spawn_wave(4)
		KEY_5:
			start_combat_gauntlet()
		KEY_6:
			_gauntlet_active = false
			spawn_wave(6)


func _physics_process(_delta: float) -> void:
	if CombatDirector.is_paused_for_step() and CombatDirector.single_step_requested:
		call_deferred("_clear_step_flag")

	if _gauntlet_active and _gauntlet_transition_frames > 0:
		_gauntlet_transition_frames -= 1
		if _gauntlet_transition_frames == 0:
			_spawn_gauntlet_stage(_gauntlet_stage)


func _clear_step_flag() -> void:
	CombatDirector.consume_single_step_flag()


## Air-Slam AoE shockwave splash (Ninja Gaiden Izuna Drop crowd pushback):
## when a slammed enemy impacts the floor, stagger & push back other nearby enemies.
func _on_slam_impacted(slammed_enemy: Node, impact_pos: Vector2) -> void:
	var splash := HitEffectData.new()
	splash.damage = 8
	splash.poise_damage = 18
	splash.hitstun_frames = 16
	splash.hitstop_frames = 2
	splash.ground_knockback = Vector2(240.0, -140.0)
	splash.hit_flash_frames = 2

	for child: Node in enemy_container.get_children():
		if not (child is EnemyController) or child == slammed_enemy:
			continue
		var other := child as EnemyController
		if other.state == EnemyController.State.DEAD:
			continue
		var dx := other.global_position.x - impact_pos.x
		var dy := absf(other.global_position.y - impact_pos.y)
		if absf(dx) <= SLAM_AOE_RADIUS and dy <= 96.0:
			var push_dir := 1 if dx >= 0.0 else -1
			other.receive_hit(splash, push_dir, &"slam_aoe")
			if floating_text != null:
				floating_text.spawn_text("震荡!", other.global_position + Vector2(0.0, -96.0), Vector2(float(push_dir) * 40.0, -90.0), Color(1.0, 0.72, 0.34), 15, 0.62)


func _on_prop_shattered(_prop: Node, impact_pos: Vector2, hit_dir: int) -> void:
	var burst := HitEffectData.new()
	burst.damage = 14
	burst.poise_damage = 28
	burst.hitstun_frames = 20
	burst.hitstop_frames = 3
	burst.ground_knockback = Vector2(float(hit_dir) * 180.0, -190.0)
	burst.air_knockback = Vector2(float(hit_dir) * 150.0, -240.0)
	burst.hit_flash_frames = 2
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		if absf(enemy.global_position.x - impact_pos.x) <= PROP_SHATTER_RADIUS and absf(enemy.global_position.y - FLOOR_Y) <= 130.0:
			enemy.receive_hit(burst, hit_dir, &"prop_shatter")
			if floating_text != null:
				floating_text.spawn_text("破柱震荡! +28破韧", enemy.global_position + Vector2(0.0, -178.0), Vector2(0.0, -54.0), Color(1.0, 0.84, 0.34), 17, 0.80, true)


func _on_enemy_defeated(enemy: Node, pos: Vector2) -> void:
	var remaining := 0
	for child: Node in enemy_container.get_children():
		if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
			remaining += 1
	var is_elite := enemy is EnemyController and (enemy as EnemyController).archetype in [EnemyController.Archetype.ARMORED_GUARD, EnemyController.Archetype.SHADOW_RONIN]
	if remaining == 0 or is_elite:
		CombatDirector.trigger_kill_slowmo(pos)
	if remaining == 0 and (not _gauntlet_active or _gauntlet_stage == 3):
		encounter_won.emit(pos)
	if not _gauntlet_active:
		return
	if remaining == 0:
		if _gauntlet_stage < 3:
			wave_cleared.emit(_gauntlet_stage)
			_gauntlet_stage += 1
			_gauntlet_transition_frames = 55
			player.runtime.hp = mini(player.runtime.max_hp, player.runtime.hp + 25)
			CombatDirector.wave_status_changed.emit("第 %d 波清空!" % (_gauntlet_stage - 1), "生命恢复 +25 · 下一波即将进场", Color(0.42, 0.94, 0.72))
		else:
			_gauntlet_active = false
			CombatDirector.wave_status_changed.emit("演武通关 · VICTORY", "按 5 再战三连实战 · 按 1 返回木桩练习", Color(1.0, 0.84, 0.32))


func start_combat_gauntlet() -> void:
	_current_wave = 5
	_gauntlet_active = true
	_gauntlet_stage = 1
	_gauntlet_transition_frames = 0
	player.reset_to_spawn(PLAYER_SPAWN)
	camera_rig.snap_to_target()
	_spawn_gauntlet_stage(1)


func _spawn_gauntlet_stage(stage: int) -> void:
	_clear_enemies()
	match stage:
		1:
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(180.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(340.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("实战演武 · 第 1/3 波", "双轻兵突袭 · 挑空后用下劈震退围攻的敌人", Color(0.45, 0.90, 1.0))
		2:
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(220.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-360.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("实战演武 · 第 2/3 波", "重甲配轻兵 · 两次轻击接重击破韧后挑空", Color(1.0, 0.76, 0.30))
		3:
			_spawn_enemy(EnemyController.Archetype.SHADOW_RONIN, Vector2(210.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(360.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-340.0, PLATFORM_Y))
			CombatDirector.wave_status_changed.emit("实战演武 · 最终波 3/3", "影武精英 + 重甲 + 高台轻兵 · 巧用破柱与反击一闪", Color(1.0, 0.34, 0.44))


func _clear_enemies() -> void:
	for child: Node in enemy_container.get_children():
		enemy_container.remove_child(child)
		child.queue_free()


func spawn_wave(wave_id: int) -> void:
	_current_wave = wave_id
	_gauntlet_transition_frames = 0
	_clear_enemies()
	_reset_breakable_props()

	match wave_id:
		1:
			_spawn_enemy(EnemyController.Archetype.TRAINING_DUMMY, Vector2(90.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("自由演武 · 木桩练习", "轻击接重击挑空，跳起追击后重劈落地", Color(0.55, 0.88, 1.0))
		2:
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(210.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("疾风对决 · 高速轻兵", "观察红闪预警，试打瞬步极限闪避与一闪反击", Color(1.0, 0.52, 0.48))
		3:
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(230.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("破甲对决 · 重甲兵", "两次轻击接重劈或一闪破韧，再挑空", Color(1.0, 0.78, 0.32))
		4:
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(180.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(360.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("混编对决 · 双轻兵与重甲", "借高台拉开距离，击碎灯柱震退敌人", Color(1.0, 0.44, 0.36))
		6:
			_spawn_enemy(EnemyController.Archetype.SHADOW_RONIN, Vector2(220.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("精英对决 · 影武者", "小心影步反击，见红闪时抢攻或闪避", Color(0.98, 0.32, 0.56))


func _spawn_enemy(kind: EnemyController.Archetype, pos: Vector2) -> EnemyController:
	var enemy := EnemyController.new()
	enemy.archetype = kind
	enemy.target_player = player
	enemy.slash_vfx = slash_vfx
	enemy.afterimage_pool = afterimage_pool
	enemy.prop_container = prop_container
	enemy.global_position = pos
	enemy_container.add_child(enemy)
	enemy.configure_archetype(kind, pos)
	if slash_vfx != null:
		slash_vfx.spawn_spawn_smoke(pos)
	return enemy


func reset_arena(wave_id: int = 0) -> void:
	if wave_id in [1, 2, 3, 4, 5, 6]:
		_current_wave = wave_id
	CombatDirector.reset_arena_state()
	impact_overlay.clear_all()
	slash_vfx.clear_all()
	afterimage_pool.clear_all()
	weapon_trail.clear_all()
	floating_text.clear_all()
	_reset_breakable_props()
	player.reset_to_spawn(PLAYER_SPAWN)
	camera_rig.snap_to_target()
	if _current_wave == 5:
		start_combat_gauntlet()
	else:
		_gauntlet_active = false
		spawn_wave(_current_wave)
