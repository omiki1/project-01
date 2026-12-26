class_name CombatArena
extends Node2D

signal encounter_won(at: Vector2)
signal wave_cleared(stage: int)
signal chapter_room_entered(room: CombatRoomData)
signal chapter_boss_started(wave_index: int)
signal boss_rush_started(boss_index: int, total_bosses: int)
signal chapter_room_transition_requested(next_room_index: int)

const FLOOR_Y := ArenaGridOverlay.FLOOR_Y
const ARENA_HALF_WIDTH := ArenaGridOverlay.ARENA_HALF_WIDTH
const PLAYER_SPAWN := Vector2(-120.0, FLOOR_Y)
const SLAM_AOE_RADIUS := 148.0
const PROP_SHATTER_RADIUS := 138.0
const PLATFORM_Y := ArenaGridOverlay.PLATFORM_Y
const PLATFORM_WIDTH := ArenaGridOverlay.PLATFORM_WIDTH
const PLATFORM_XS := ArenaGridOverlay.PLATFORM_XS
const PROP_XS: Array[float] = [-495.0, 495.0]
const BOSS_RUSH_MODE := 10
const BOSS_RUSH_SOLO_MODE_BASE := 11
const BOSS_RUSH_HEAL_BETWEEN := 35
const BOSS_RUSH_TRANSITION_FRAMES := 96
const BOSS_RUSH_ORDER := [ChapterBoss.Kind.WARDEN, ChapterBoss.Kind.KITE, ChapterBoss.Kind.SWORDMASTER]
const CRIMSON_ARENA_EXPAND_PX := 160.0
const CRIMSON_ARENA_MAX_HALF_WIDTH := 1080.0

var player: PlayerController
var camera_rig: CameraRig
var slash_vfx: SlashVfx
var afterimage_pool: AfterimagePool
var weapon_trail: WeaponBladeTrail
var floating_text: FloatingTextLayer
var combat_audio: CombatAudio
var bgm_player: BgmPlayer
var impact_overlay: ImpactOverlay
var arena_grid: ArenaGridOverlay
var world_bounds: Node2D
var prop_container: Node2D
var hazard_container: Node2D
var feather_step_container: Node2D
var projectile_container: Node2D
var gate_container: Node2D
var enemy_container: Node2D
var combat_hud: CombatHUD
var debug_hud: DebugHUD
var session: ArenaSession
var arrow_rain: ArrowRainController
var trial_active: bool = false
var current_trial_id: StringName = &""
var _seal_stats: Dictionary = {}
var _room_neutral_fire_ticks: int = 0
var _current_wave_player_damage: int = 0
var _room_items_used: int = 0
var _room_damage_events: int = 0
var _shrine_hint_shown: bool = false

var left_gate: RoomGate
var right_gate: RoomGate

var _current_wave: int = 1
## Wave 11 / R4 workshop: the single practice dummy of wave 1 (null elsewhere).
var training_dummy: EnemyController = null
var _gauntlet_active: bool = false
var _gauntlet_stage: int = 0
var _gauntlet_transition_sec: float = 0.0

# Campaign chapter state (Chapter 1: 15 stages, Chapter 2 skeleton: 5 stages)
var active_chapter_id: StringName = ChapterLibrary.DEFAULT_CHAPTER_ID
var chapter_active: bool = false
var chapter_rooms: Array[CombatRoomData] = []
var chapter_room_index: int = 0
var current_room: CombatRoomData = null
var room_locked: bool = false
var room_cleared: bool = false
var _room_wave_index: int = 0
var _room_wave_delay_sec: float = 0.0
var _room_transition_sent: bool = false
var _current_half_width: float = ARENA_HALF_WIDTH
var crimson_arena_expanded: bool = false
var _crimson_pre_expand_half_width: float = 0.0
var plane_bounds := DepthPlane.ArenaBounds.new()

# 独立首领再战模式（三圣连战 / 单挑重温），与首章进度、机关补给和检查点解耦。
var boss_rush_active: bool = false
var boss_rush_queue: Array[int] = []
var boss_rush_index: int = 0
var boss_rush_defeated: int = 0
var boss_rush_transition_frames: int = 0
# Moon-edict (Wave 7): `moon_rule` is the pending selection injected by
# ArenaSession before a fresh boss rush; `_moon_rule_active` is the rule
# captured for the current rush (kept across boss transitions and retries).
var moon_rule: Dictionary = {}
var _moon_rule_active: Dictionary = {}

# Wave 5 三圣借势 (F2) state: feather-step perches, hammer-ignite settlement, moon eclipse.
var _feather_steps: Array[FeatherStep] = []
var _hammer_pending: Dictionary = {}
var _hammer_settled: Dictionary = {}
var _moon_clash_count: int = 0
var _moon_eclipse_pending: bool = false
var _moon_eclipse_done: bool = false
var _moon_eclipse_active: bool = false
var _moon_boss: ChapterBoss = null

# 「拆招谱」single-move training state (parallel to trial; never settles XP,
# unlocks, seals or moon/borrow rewards). Progress lives only in memory.
var training_active: bool = false
var current_training_id: StringName = &""
var _training_boss: ChapterBoss = null
var _training_kind: int = -1
var _training_move_idx: int = -1
var _training_hits: Dictionary = {}
var _training_round_active: bool = false
var _training_round_damaged: bool = false
var _training_round_tags: Dictionary = {}
var _training_round_prev_sign: float = 0.0
var _training_prev_boss_state: int = -1


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE
	chapter_rooms = ChapterLibrary.build_rooms(active_chapter_id)

	world_bounds = Node2D.new()
	world_bounds.name = "WorldBounds"
	add_child(world_bounds)
	_rebuild_world_bounds(ARENA_HALF_WIDTH, _default_platforms(), false, 0.0, 0.0)

	arena_grid = ArenaGridOverlay.new()
	add_child(arena_grid)

	afterimage_pool = AfterimagePool.new()
	add_child(afterimage_pool)

	weapon_trail = WeaponBladeTrail.new()
	add_child(weapon_trail)

	slash_vfx = SlashVfx.new()
	add_child(slash_vfx)

	floating_text = FloatingTextLayer.new()
	add_child(floating_text)

	combat_audio = CombatAudio.new()
	add_child(combat_audio)

	bgm_player = BgmPlayer.new()
	add_child(bgm_player)

	hazard_container = Node2D.new()
	hazard_container.name = "HazardContainer"
	add_child(hazard_container)

	feather_step_container = Node2D.new()
	feather_step_container.name = "FeatherStepContainer"
	add_child(feather_step_container)
	add_to_group("feather_step_spawner")

	prop_container = Node2D.new()
	prop_container.name = "PropContainer"
	add_child(prop_container)
	_build_default_props()

	gate_container = Node2D.new()
	gate_container.name = "GateContainer"
	add_child(gate_container)

	enemy_container = Node2D.new()
	enemy_container.name = "EnemyContainer"
	add_child(enemy_container)

	player = PlayerController.new()
	player.name = "Player"
	player.slash_vfx = slash_vfx
	player.afterimage_pool = afterimage_pool
	player.weapon_trail = weapon_trail
	player.enemy_container = enemy_container
	player.prop_container = prop_container
	player.active_platforms = _default_platforms()
	player.arena_half_width = ARENA_HALF_WIDTH
	player.plane_bounds = plane_bounds
	add_child(player)

	# Mount ProjectileContainer AFTER Player so dash/dodge input resolves before enemy projectiles on the same 60Hz tick!
	projectile_container = Node2D.new()
	projectile_container.name = "ProjectileContainer"
	add_child(projectile_container)
	player.projectile_container = projectile_container
	player.feather_step_container = feather_step_container
	player.reset_to_spawn(PLAYER_SPAWN)

	arrow_rain = ArrowRainController.new()
	arrow_rain.name = "ArrowRainController"
	arrow_rain.player = player
	arrow_rain.enemy_container = enemy_container
	arrow_rain.projectile_container = projectile_container
	arrow_rain.slash_vfx = slash_vfx
	arrow_rain.floating_text = floating_text
	add_child(arrow_rain)
	move_child(arrow_rain, projectile_container.get_index() + 1)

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
	combat_hud.arena_ref = self
	combat_hud.bgm_player = bgm_player
	hud_layer.add_child(combat_hud)

	debug_hud = DebugHUD.new()
	debug_hud.player = player
	debug_hud.enemy_container = enemy_container
	hud_layer.add_child(debug_hud)

	CombatDirector.slam_impacted.connect(_on_slam_impacted)
	CombatDirector.prop_shattered.connect(_on_prop_shattered)
	CombatDirector.enemy_defeated.connect(_on_enemy_defeated)
	CombatDirector.boss_ult_hazard_requested.connect(_on_boss_ult_hazard_requested)
	CombatDirector.boss_summon_requested.connect(_on_boss_summon_requested)
	CombatDirector.boss_hazard_pillar_requested.connect(_on_boss_hazard_pillar_requested)
	CombatDirector.hazard_poise_broken.connect(_on_hazard_poise_broken)
	CombatDirector.player_projectile_hit.connect(_on_player_projectile_hit)
	CombatDirector.player_burn_damaged.connect(_on_player_burn_damaged)
	CombatDirector.player_damaged.connect(_on_player_damaged)
	CombatDirector.blade_clashed.connect(_on_blade_clashed)
	CombatDirector.borrow_moment_triggered.connect(_on_borrow_moment_triggered)
	CombatDirector.hit_resolved.connect(_on_hit_resolved)
	CombatDirector.item_used.connect(_on_item_used)
	CombatDirector.perfect_dodge_triggered.connect(_on_training_perfect_dodge)
	CombatDirector.projectile_deflected.connect(_on_training_projectile_deflected)

	if get_tree().current_scene == self:
		spawn_wave(1, false)
		open_frontend()
	else:
		spawn_wave(1)


func open_frontend() -> void:
	if session != null:
		return
	for child in find_children("*", "", true, false):
		if child == bgm_player or (bgm_player != null and bgm_player.is_ancestor_of(child)):
			continue
		if child.process_mode == Node.PROCESS_MODE_ALWAYS:
			child.process_mode = Node.PROCESS_MODE_INHERIT
	session = ArenaSession.new()
	session.arena = self
	add_child(session)


func _default_platforms() -> Array[Dictionary]:
	return [
		{"x": -340.0, "y": PLATFORM_Y, "width": PLATFORM_WIDTH, "tier": 1},
		{"x": 340.0, "y": PLATFORM_Y, "width": PLATFORM_WIDTH, "tier": 1},
	]


func _clear_container(container: Node) -> void:
	if container == null:
		return
	for child: Node in container.get_children():
		container.remove_child(child)
		child.queue_free()


func _build_default_props() -> void:
	_clear_container(prop_container)
	for px: float in PROP_XS:
		var prop := BreakableProp.new()
		prop.prop_kind = BreakableProp.PropKind.LANTERN_PILLAR
		prop.depth_z = 0.0
		prop.position = Vector2(px, FLOOR_Y + prop.depth_z)
		prop.z_index = DepthPlane.actor_z_index(prop.depth_z) - 1
		prop_container.add_child(prop)


func _build_room_props(specs: Array[Dictionary]) -> void:
	_clear_container(prop_container)
	for spec: Dictionary in specs:
		var prop := BreakableProp.new()
		prop.prop_kind = int(spec.get("kind", BreakableProp.PropKind.LANTERN_PILLAR)) as BreakableProp.PropKind
		prop.secret_reward = StringName(spec.get("reward", &""))
		var pz := DepthPlane.clamp_z(float(spec.get("z", 0.0)))
		prop.depth_z = pz
		prop.position = Vector2(float(spec.get("x", 0.0)), float(spec.get("y", FLOOR_Y)) + pz)
		prop.z_index = DepthPlane.actor_z_index(pz) - 1
		prop_container.add_child(prop)


func _reset_breakable_props() -> void:
	if prop_container == null:
		return
	for child: Node in prop_container.get_children():
		if child is BreakableProp:
			(child as BreakableProp).reset_prop()


func _rebuild_world_bounds(half_width: float, platforms: Array[Dictionary], has_gap: bool, gap_start: float, gap_end: float) -> void:
	_current_half_width = half_width
	plane_bounds.half_width = half_width
	plane_bounds.platforms = platforms.duplicate(true)
	plane_bounds.has_bridge_gap = has_gap
	plane_bounds.gap_start_x = gap_start
	plane_bounds.gap_end_x = gap_end
	plane_bounds.left_gate_x = -half_width + 58.0
	plane_bounds.right_gate_x = half_width - 58.0
	_clear_container(world_bounds)

	if has_gap:
		# Split floor into left & right bridge decks around misty chasm gap
		var left_w := (half_width + 80.0) + gap_start
		var right_w := (half_width + 80.0) - gap_end
		_add_floor_slab("FloorLeft", (-half_width - 80.0) + left_w * 0.5, left_w)
		_add_floor_slab("FloorRight", gap_end + right_w * 0.5, right_w)
	else:
		_add_floor_slab("FloorStatic", 0.0, half_width * 2.0 + 160.0)

	for side: int in [-1, 1]:
		var wall := StaticBody2D.new()
		wall.name = "LeftWall" if side < 0 else "RightWall"
		wall.collision_layer = 1 << 0
		wall.collision_mask = 0
		var col := CollisionShape2D.new()
		var rect := RectangleShape2D.new()
		rect.size = Vector2(64.0, 1280.0)
		col.shape = rect
		col.position = Vector2(float(side) * (half_width + 32.0), FLOOR_Y - 560.0)
		wall.add_child(col)
		world_bounds.add_child(wall)

	# Elevated One-Way Wooden Dojo Platforms (Layer 9 = 1 << 8, S+Space / Down+A drop-through)
	for i in range(platforms.size()):
		var p: Dictionary = platforms[i]
		var px: float = float(p.get("x", 0.0))
		var py: float = float(p.get("y", PLATFORM_Y))
		var pw: float = float(p.get("width", PLATFORM_WIDTH))
		var plat := StaticBody2D.new()
		plat.name = "OneWayPlatform_%d" % i
		plat.collision_layer = 1 << 8
		plat.collision_mask = 0
		var p_col := CollisionShape2D.new()
		var p_rect := RectangleShape2D.new()
		p_rect.size = Vector2(pw, 16.0)
		p_col.shape = p_rect
		p_col.position = Vector2(px, py + 8.0)
		p_col.one_way_collision = true
		p_col.one_way_collision_margin = 8.0
		plat.add_child(p_col)
		world_bounds.add_child(plat)


func _add_floor_slab(slab_name: String, center_x: float, width: float) -> void:
	var floor_body := StaticBody2D.new()
	floor_body.name = slab_name
	floor_body.collision_layer = 1 << 0
	floor_body.collision_mask = 0
	var floor_col := CollisionShape2D.new()
	var floor_rect := RectangleShape2D.new()
	floor_rect.size = Vector2(width, 120.0)
	floor_col.shape = floor_rect
	floor_col.position = Vector2(center_x, FLOOR_Y + 60.0)
	floor_body.add_child(floor_col)
	world_bounds.add_child(floor_body)


func _setup_room_gates(room: CombatRoomData) -> void:
	_clear_container(gate_container)
	left_gate = null
	right_gate = null
	plane_bounds.gates_locked = false
	if room == null:
		return
	var has_next := chapter_room_index < chapter_rooms.size() - 1
	left_gate = RoomGate.new()
	left_gate.position = Vector2(-room.half_width + 58.0, FLOOR_Y)
	left_gate.is_exit = false
	left_gate.locked = false
	gate_container.add_child(left_gate)

	right_gate = RoomGate.new()
	right_gate.position = Vector2(room.half_width - 58.0, FLOOR_Y)
	right_gate.is_exit = has_next
	right_gate.locked = false
	gate_container.add_child(right_gate)
	plane_bounds.left_gate_x = left_gate.position.x
	plane_bounds.right_gate_x = right_gate.position.x


func _set_room_gates_locked(locked_state: bool) -> void:
	room_locked = locked_state
	plane_bounds.gates_locked = locked_state
	if left_gate != null:
		left_gate.set_locked(locked_state)
	if right_gate != null:
		right_gate.set_locked(locked_state)
	CombatDirector.room_gate_changed.emit(locked_state)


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
	var debug_key := ke.keycode in [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_F5] or (ke.keycode >= KEY_1 and ke.keycode <= KEY_9)
	if debug_key and not OS.is_debug_build():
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
		KEY_F5:
			reset_arena()
		KEY_1:
			spawn_wave(1)
		KEY_2:
			spawn_wave(2)
		KEY_3:
			spawn_wave(3)
		KEY_4:
			spawn_wave(4)
		KEY_5:
			start_combat_gauntlet()
		KEY_6:
			spawn_wave(6)
		KEY_7:
			spawn_wave(7)
		KEY_8:
			spawn_wave(8)
		KEY_9:
			start_chapter_campaign(0)


func _process(delta: float) -> void:
	if CombatDirector.is_paused_for_step():
		return
	var real_dt := delta / maxf(Engine.time_scale, 0.05)
	if _gauntlet_active and _gauntlet_transition_sec > 0.0:
		_gauntlet_transition_sec = maxf(0.0, _gauntlet_transition_sec - real_dt)
		if _gauntlet_transition_sec <= 0.0:
			_spawn_gauntlet_stage(_gauntlet_stage)
	if chapter_active and current_room != null and _room_wave_delay_sec > 0.0 and player.state != PlayerController.State.DEAD:
		_room_wave_delay_sec = maxf(0.0, _room_wave_delay_sec - real_dt)
		if _room_wave_delay_sec <= 0.0:
			_spawn_chapter_wave(_room_wave_index)


func _physics_process(delta: float) -> void:
	if CombatDirector.is_paused_for_step() and CombatDirector.single_step_requested:
		call_deferred("_clear_step_flag")

	_tick_moon_eclipse(delta)
	_tick_training(delta)

	if boss_rush_active and boss_rush_transition_frames > 0:
		boss_rush_transition_frames -= 1
		if boss_rush_transition_frames == 0:
			_begin_boss_rush_duel(boss_rush_index + 1, true)

	if chapter_active and current_room != null:
		_tick_chapter_room()


func _tick_chapter_room() -> void:
	if player.state == PlayerController.State.DEAD:
		return
	# Soft recovery on C1 broken bridge gap (non-lethal -10 HP mercy teleport to deck lip)
	if current_room.has_bridge_gap and player.state != PlayerController.State.DEAD and DepthPlane.get_plane_y(player) > FLOOR_Y + 92.0:
		var safe_x := current_room.gap_start_x - 36.0 if player.global_position.x <= (current_room.gap_start_x + current_room.gap_end_x) * 0.5 else current_room.gap_end_x + 36.0
		player.set_depth_z(0.0)
		player.global_position = Vector2(safe_x, FLOOR_Y - 6.0)
		player.velocity = Vector2.ZERO
		player.depth_vel = 0.0
		player.runtime.hp = maxi(1, player.runtime.hp - 10)
		player.reset_physics_interpolation()
		if floating_text != null:
			floating_text.spawn_text("-10", player.global_position + Vector2(0.0, -96.0), Vector2(0.0, -56.0), Color(0.58, 0.84, 1.0), 18, 0.72)
	_tick_shrine_hint()

	# Lock-in trigger when player advances past room threshold
	if not room_locked and not room_cleared and not current_room.waves.is_empty():
		if player.global_position.x >= current_room.lock_trigger_x:
			_set_room_gates_locked(true)
			_room_wave_index = 0
			_spawn_chapter_wave(0)

	# Unlocked exit gate transition to next room in Chapter 1
	if not trial_active and room_cleared and not _room_transition_sent and chapter_room_index < chapter_rooms.size() - 1:
		if player.global_position.x >= current_room.exit_x:
			_room_transition_sent = true
			if chapter_active and not trial_active:
				if current_room.seal_kind == &"keep_shrine":
					_evaluate_room_seal()
				if chapter_room_index == 0:
					_grant_chapter_xp(80)
					if floating_text != null:
						floating_text.spawn_text("首课修成 · 经验 +80", player.global_position + Vector2(0.0, -130.0), Vector2(0.0, -42.0), Color(1.0, 0.88, 0.48), 18, 1.05, true)
			if session != null:
				chapter_room_transition_requested.emit(chapter_room_index + 1)
			else:
				load_chapter_room(chapter_room_index + 1, true)


func _clear_step_flag() -> void:
	CombatDirector.consume_single_step_flag()


func _on_slam_impacted(slammed_enemy: Node, impact_pos: Vector2) -> void:
	var splash := HitEffectData.new()
	splash.damage = 8
	splash.poise_damage = 18
	splash.hitstun_frames = 16
	splash.hitstop_frames = 2
	splash.ground_knockback = Vector2(240.0, -140.0)
	splash.hit_flash_frames = 2

	var impact_z := DepthPlane.get_depth_z(slammed_enemy)
	var impact_plane_y := impact_pos.y - impact_z
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController) or child == slammed_enemy:
			continue
		var other := child as EnemyController
		if other.state == EnemyController.State.DEAD:
			continue
		if not DepthPlane.within_depth(other.depth_z, impact_z, DepthPlane.Z_AOE_BAND):
			continue
		var dx := other.global_position.x - impact_pos.x
		var dy := absf(other.get_plane_y() - impact_plane_y)
		if absf(dx) <= SLAM_AOE_RADIUS and dy <= 96.0:
			var push_dir := 1 if dx >= 0.0 else -1
			other.receive_hit(splash, push_dir, &"slam_aoe")
			if floating_text != null:
				floating_text.spawn_text("震荡!", other.global_position + Vector2(0.0, -96.0), Vector2(float(push_dir) * 40.0, -90.0), Color(1.0, 0.72, 0.34), 15, 0.62)


func _on_prop_shattered(prop: Node, impact_pos: Vector2, hit_dir: int) -> void:
	# Wave 5「引锤」: a hammer-smashed prop was pre-registered in _hammer_pending
	# before take_hit(), because prop_shattered fires synchronously inside it.
	var borrow_boss: ChapterBoss = null
	if prop != null and _hammer_pending.has(prop.get_instance_id()):
		var pending_boss: Variant = _hammer_pending[prop.get_instance_id()]
		_hammer_pending.erase(prop.get_instance_id())
		if pending_boss is ChapterBoss and is_instance_valid(pending_boss):
			var pb := pending_boss as ChapterBoss
			if pb.state != EnemyController.State.DEAD and pb.get_parent() == enemy_container:
				borrow_boss = pb
	var kind := BreakableProp.PropKind.LANTERN_PILLAR
	var prop_z := DepthPlane.get_depth_z(prop)
	if prop is BreakableProp:
		kind = (prop as BreakableProp).prop_kind

	match kind:
		BreakableProp.PropKind.OIL_BRAZIER:
			if borrow_boss != null:
				_spawn_fire(impact_pos.x, HazardZone.Allegiance.NEUTRAL, prop_z, 220.0, 240, 10)
				borrow_boss.apply_borrow_poise_damage(18)
				CombatDirector.borrow_moment_triggered.emit(player, borrow_boss, &"hammer_ignite", impact_pos)
				CombatDirector.wave_status_changed.emit("引锤 · 爆燃", "重锤借火油削韧，火中再站 4 秒续燃", Color("ffa65c"))
			else:
				_spawn_fire(impact_pos.x, HazardZone.Allegiance.NEUTRAL, prop_z)
			_grant_prop_drop(&"item_oil_gourd", impact_pos)
			CombatDirector.camera_impulse_requested.emit(0.32, 0.02, 0.0, Vector2.ZERO)
			if floating_text != null:
				floating_text.spawn_text("火油爆燃! 锁死回韧", Vector2(impact_pos.x, FLOOR_Y + prop_z - 120.0), Vector2(0.0, -48.0), Color(1.0, 0.62, 0.20), 17, 0.82, true)
			return
		BreakableProp.PropKind.SHOJI_SCREEN:
			_grant_prop_drop(&"item_paper_decoy", impact_pos)
			if floating_text != null:
				floating_text.spawn_text("破障!", impact_pos + Vector2(0.0, -48.0), Vector2(float(hit_dir) * 40.0, -54.0), Color(0.95, 0.92, 0.84), 16, 0.56)
			return
		BreakableProp.PropKind.TEA_SHRINE:
			var heal_amt := 30
			player.runtime.hp = mini(player.runtime.max_hp, player.runtime.hp + heal_amt)
			ProgressionManager.refill_items(99)
			CombatDirector.player_healed.emit(heal_amt, impact_pos)
			if floating_text != null:
				floating_text.spawn_text("道具补满!", impact_pos + Vector2(0.0, -118.0), Vector2(0.0, -46.0), Color("54f0a8"), 15, 0.85, true)
			return
		BreakableProp.PropKind.BRITTLE_WALL:
			var wall := prop as BreakableProp
			var by_slam := wall.breached_by_enemy_slam
			var reward_kind := wall.secret_reward
			CombatDirector.brittle_wall_breached.emit(prop, impact_pos, hit_dir, by_slam)
			if by_slam:
				var wall_burst := HitEffectData.new()
				wall_burst.damage = 20
				wall_burst.poise_damage = 34
				wall_burst.hitstun_frames = 22
				wall_burst.hitstop_frames = 4
				wall_burst.ground_knockback = Vector2(float(hit_dir) * 190.0, -210.0)
				wall_burst.air_knockback = Vector2(float(hit_dir) * 160.0, -250.0)
				wall_burst.hit_flash_frames = 2
				for child: Node in enemy_container.get_children():
					if not (child is EnemyController):
						continue
					var enemy := child as EnemyController
					if enemy.state == EnemyController.State.DEAD:
						continue
					if DepthPlane.within_depth(enemy.depth_z, prop_z, DepthPlane.Z_AOE_BAND) \
						and absf(enemy.global_position.x - impact_pos.x) <= PROP_SHATTER_RADIUS + 20.0:
						enemy.receive_hit(wall_burst, hit_dir, &"brittle_wall_breach")
				CombatDirector.camera_impulse_requested.emit(0.58, 0.08, 0.0, Vector2(float(hit_dir) * 14.0, 0.0))
				if floating_text != null:
					floating_text.spawn_text("破墙砸穿! +34破韧", impact_pos + Vector2(0.0, -96.0), Vector2(0.0, -56.0), Color(1.0, 0.84, 0.34), 18, 0.88, true)
			else:
				CombatDirector.camera_impulse_requested.emit(0.36, 0.03, 0.0, Vector2.ZERO)
			match reward_kind:
				&"alcove_cache":
					if player != null:
						if player.runtime.hp < player.runtime.max_hp:
							var before_hp := player.runtime.hp
							player.runtime.hp = mini(player.runtime.max_hp, player.runtime.hp + 20)
							var healed := player.runtime.hp - before_hp
							if healed > 0:
								CombatDirector.player_healed.emit(healed, impact_pos)
						player.ultimate_gauge = clampf(player.ultimate_gauge + 35.0, 0.0, 100.0)
					_grant_prop_drop(&"item_whetstone_oil", impact_pos)
					if floating_text != null:
						floating_text.spawn_text("隐藏暗格 · 拾得秘藏补给!", impact_pos + Vector2(0.0, -58.0), Vector2(0.0, -48.0), Color("7ce8d4"), 17, 0.95, true)
				&"oil_cache":
					if player != null:
						player.ultimate_gauge = clampf(player.ultimate_gauge + 25.0, 0.0, 100.0)
					_grant_prop_drop(&"item_oil_gourd", impact_pos)
					if floating_text != null:
						floating_text.spawn_text("破墙暗藏 · 拾得火油葫芦!", impact_pos + Vector2(0.0, -58.0), Vector2(0.0, -48.0), Color("ff9e3d"), 17, 0.90, true)
				_:
					if player != null:
						player.ultimate_gauge = clampf(player.ultimate_gauge + 20.0, 0.0, 100.0)
					_grant_prop_drop(&"item_lantern_bomb", impact_pos)
					if floating_text != null:
						floating_text.spawn_text("脆墙崩裂!", impact_pos + Vector2(0.0, -58.0), Vector2(0.0, -46.0), Color(0.92, 0.88, 0.78), 16, 0.72)
			return

	# Default LANTERN_PILLAR: +28 bonus poise shatter shock-burst + one-time Ember Bomb drop!
	_grant_prop_drop(&"item_lantern_bomb", impact_pos)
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
		if DepthPlane.within_depth(enemy.depth_z, prop_z, DepthPlane.Z_AOE_BAND) \
			and absf(enemy.global_position.x - impact_pos.x) <= PROP_SHATTER_RADIUS \
			and absf(enemy.get_plane_y() - FLOOR_Y) <= 130.0:
			var pillar_out := enemy.receive_hit(burst, hit_dir, &"prop_shatter")
			if bool(pillar_out.get("poise_broken", false)) and (chapter_active or trial_active) and not (enemy is ChapterBoss):
				_seal_bump(&"pillar_break", 1)
			if floating_text != null:
				floating_text.spawn_text("破柱震荡! +28破韧", enemy.global_position + Vector2(0.0, -178.0), Vector2(0.0, -54.0), Color(1.0, 0.84, 0.34), 17, 0.80, true)
	# Wave 5「引锤」lantern branch: keep the +28 burst above, add a guaranteed chip.
	if borrow_boss != null:
		borrow_boss.apply_borrow_poise_damage(12)
		CombatDirector.borrow_moment_triggered.emit(player, borrow_boss, &"hammer_ignite", impact_pos)
		CombatDirector.wave_status_changed.emit("引锤 · 借势", "重锤借灯柱震荡削韧", Color("ffa65c"))


func _grant_prop_drop(item_id: StringName, world_pos: Vector2) -> void:
	var res := ProgressionManager.grant_drop_item(item_id, 1)
	if bool(res.get("granted", false)):
		var meta := ProgressionManager.get_item_meta(item_id)
		var col: Color = meta.get("color", Color("ffbe42"))
		if floating_text != null:
			floating_text.spawn_text("拾得一次性道具 · %s +1 [Q切]" % String(meta.get("short", "")), Vector2(world_pos.x, world_pos.y - 148.0), Vector2(0.0, -52.0), col, 16, 1.05, true)


func _on_boss_ult_hazard_requested(world_pos: Vector2, facing: int, kind: StringName) -> void:
	var z := player.depth_z if player != null else 0.0
	if kind == &"warden_flames":
		_spawn_fire(clampf(world_pos.x - 165.0, -_current_half_width + 90.0, _current_half_width - 90.0), HazardZone.Allegiance.PLAYER, z)
		_spawn_fire(clampf(world_pos.x + 165.0, -_current_half_width + 90.0, _current_half_width - 90.0), HazardZone.Allegiance.PLAYER, z)
	elif kind == &"talisman_fire":
		_spawn_fire(clampf(world_pos.x + float(facing) * 36.0, -_current_half_width + 90.0, _current_half_width - 90.0), HazardZone.Allegiance.PLAYER, z)


func _on_boss_summon_requested(boss: Node, specs: Array) -> void:
	if training_active:
		return
	if not (boss is ChapterBoss) or boss.get_parent() != enemy_container:
		return
	var b := boss as ChapterBoss
	if b.state == EnemyController.State.DEAD:
		return
	var alive_minions := 0
	for child: Node in enemy_container.get_children():
		if child is EnemyController and (child as EnemyController).is_boss_minion and (child as EnemyController).state != EnemyController.State.DEAD:
			alive_minions += 1
	var capacity := maxi(0, 2 - alive_minions)
	if capacity <= 0:
		return
	var spawned := 0
	var b_col: Color = ChapterBoss.COLORS[b.kind]
	for spec: Dictionary in specs:
		if spawned >= capacity:
			break
		var kind := int(spec.get("kind", EnemyController.Archetype.STRIKER_GRUNT)) as EnemyController.Archetype
		var px := clampf(float(spec.get("x", 220.0)), -_current_half_width + 72.0, _current_half_width - 72.0)
		var py := float(spec.get("y", FLOOR_Y))
		if kind == EnemyController.Archetype.BOW_ASHIGARU and py < FLOOR_Y - 10.0 and player != null and not player.active_platforms.is_empty():
			var best_plat: Dictionary = player.active_platforms[0]
			var best_dx := absf(float(best_plat.get("x", 0.0)) - px)
			for plat: Dictionary in player.active_platforms:
				var d := absf(float(plat.get("x", 0.0)) - px)
				if d < best_dx:
					best_dx = d
					best_plat = plat
			px = float(best_plat.get("x", px))
			py = float(best_plat.get("y", FLOOR_Y))
		var pos := Vector2(px, py)
		var m := _spawn_enemy(kind, pos, EnemyController.new(), spec)
		m.is_boss_minion = true
		var scaled_hp := maxi(65, int(round(float(m.runtime.max_hp) * 0.72)))
		m.runtime.max_hp = scaled_hp
		m.runtime.hp = scaled_hp
		m._attack_cooldown_frames = 22
		if slash_vfx != null:
			slash_vfx.spawn_summon_portal(m.global_position, b_col)
		spawned += 1
	if spawned > 0:
		var call_titles := ["铁岳号令 · 焚灯亲卫援军!", "归羽啸空 · 妖鸦侍从降临!", "绯月召影 · 残影死士现身!"]
		CombatDirector.wave_status_changed.emit(
			call_titles[clampi(int(b.kind), 0, call_titles.size() - 1)],
			"击杀增援小怪可续连并回复剑意 · 击破首领将一并瓦解",
			b_col
		)


func _on_boss_hazard_pillar_requested(boss: Node, positions: Array, kind: StringName) -> void:
	if not (boss is ChapterBoss) or boss.get_parent() != enemy_container:
		return
	var b := boss as ChapterBoss
	var zone_z := b.get_hazard_zone_depth_z() if kind in [&"magma", &"judgement"] else b.depth_z
	if kind == &"charge_trail":
		for p: Vector2 in positions:
			_spawn_fire(clampf(p.x, -_current_half_width + 90.0, _current_half_width - 90.0), HazardZone.Allegiance.ENEMY, zone_z)
			if slash_vfx != null:
				slash_vfx.spawn_slam_pillar(p)
		return
	if kind == &"hammer_scorch":
		# Wave 5「引锤」: hammer_scorch is only emitted on HAMMER active frame 1.
		# If the hammer rect catches an unbroken brazier/lantern, the synchronous
		# prop_shattered (borrow fire + chip) replaces the enemy scorch fire.
		if _try_hammer_ignite(b):
			return
		for p: Vector2 in positions:
			_spawn_fire(clampf(p.x, -_current_half_width + 90.0, _current_half_width - 90.0), HazardZone.Allegiance.ENEMY, zone_z)
			if slash_vfx != null:
				slash_vfx.spawn_slam_pillar(p)
		return
	var is_magma := kind == &"magma"
	if is_magma:
		CombatDirector.camera_impulse_requested.emit(0.56, 0.04, 0.0, Vector2(0.0, 12.0))
		if not positions.is_empty():
			var mid_p: Vector2 = positions[positions.size() >> 1]
			_spawn_fire(clampf(mid_p.x, -_current_half_width + 90.0, _current_half_width - 90.0), HazardZone.Allegiance.ENEMY, zone_z)
	else:
		CombatDirector.camera_impulse_requested.emit(0.52, 0.05, 0.0, Vector2(float(b.runtime.facing) * 10.0, 0.0))
	var player_vulnerable := player != null and player.state != PlayerController.State.DEAD and player.hurtbox != null and player.hurtbox.monitorable
	var player_hit_rect := player.hurtbox.get_world_rect() if player_vulnerable else Rect2()
	var hit_triggered := false
	for p: Vector2 in positions:
		if slash_vfx != null:
			if is_magma:
				slash_vfx.spawn_magma_pillar(p)
			else:
				slash_vfx.spawn_judgement_burst(p, b.runtime.facing)
		if hit_triggered or not player_vulnerable:
			continue
		var zone_rect := Rect2(p.x - 56.0, FLOOR_Y + zone_z - 220.0, 112.0, 220.0) if is_magma else Rect2(p.x - 68.0, p.y - 68.0, 136.0, 136.0)
		if DepthPlane.rects_hit_25d(zone_rect, zone_z, player_hit_rect, player.depth_z, DepthPlane.Z_AOE_BAND):
			if CombatDirector.hit_registry.register_hit(b.get_instance_id(), b.runtime.active_attack_instance_id, 7, player.get_instance_id()):
				var eff := HitEffectData.new()
				eff.damage = b.attack_damage
				eff.hitstun_frames = 18
				eff.hitstop_frames = 5
				eff.ground_knockback = Vector2(220.0, -240.0 if is_magma else -110.0)
				eff.hit_flash_frames = 4
				var hit_dir := 1 if player.global_position.x >= p.x else -1
				player.receive_hit(eff, hit_dir)
				hit_triggered = true


## Wave 5「引锤」prop check for a HAMMER active-frame-1 strike. Returns true when
## at least one brazier/lantern shattered as borrow fire (enemy scorch suppressed).
func _try_hammer_ignite(boss: ChapterBoss) -> bool:
	if training_active:
		return false
	if boss.state == EnemyController.State.DEAD or boss.move != ChapterBoss.Move.HAMMER:
		return false
	var hammer_rect := boss.get_upcoming_attack_rect()
	var facing := boss.runtime.facing
	var ignited := false
	for child: Node in prop_container.get_children():
		if not (child is BreakableProp):
			continue
		var prop := child as BreakableProp
		if prop.broken or not prop.is_destructible():
			continue
		if prop.prop_kind not in [BreakableProp.PropKind.OIL_BRAZIER, BreakableProp.PropKind.LANTERN_PILLAR]:
			continue
		if not DepthPlane.rects_hit_25d(hammer_rect, boss.depth_z, prop.get_world_rect(), prop.depth_z, DepthPlane.Z_PROP_BAND):
			continue
		var settle_key := "%d:%d" % [boss.runtime.active_attack_instance_id, prop.get_instance_id()]
		if _hammer_settled.has(settle_key):
			continue
		_hammer_settled[settle_key] = true
		_hammer_pending[prop.get_instance_id()] = boss
		var shattered := prop.take_hit(2, facing)
		if not shattered:
			_hammer_pending.erase(prop.get_instance_id())
		else:
			ignited = true
	return ignited


## Wave 5「踏羽」spawner (called by Projectile via the feather_step_spawner group).
## Caps living perches at 6 with FIFO eviction of the oldest.
func _spawn_feather_step_at(world_pos: Vector2, step_z: float, source_boss: Node) -> void:
	if training_active:
		return
	if feather_step_container == null:
		return
	_prune_feather_steps()
	while _feather_steps.size() >= 6:
		var oldest: FeatherStep = _feather_steps.pop_front()
		if is_instance_valid(oldest):
			(oldest as FeatherStep).consume()
	var step := FeatherStep.new()
	step.depth_z = DepthPlane.clamp_z(step_z)
	step.position = Vector2(world_pos.x, world_pos.y)
	step.source_boss = source_boss
	feather_step_container.add_child(step)
	_feather_steps.append(step)


func _prune_feather_steps() -> void:
	var alive: Array[FeatherStep] = []
	for step in _feather_steps:
		if is_instance_valid(step) and not step.consumed and not step.is_queued_for_deletion():
			alive.append(step)
	_feather_steps = alive


func _clear_borrow_state() -> void:
	_clear_container(feather_step_container)
	_feather_steps.clear()
	_hammer_pending.clear()
	_hammer_settled.clear()
	_moon_clash_count = 0
	_moon_eclipse_pending = false
	_moon_eclipse_done = false
	_moon_eclipse_active = false
	_moon_boss = null
	_training_reset_round()
	if arena_grid != null:
		arena_grid.moon_eclipse_amount = 0.0


## Wave 5「描月」: retry a pending eclipse each physics frame until it can land
## (boss alive, in-container, not invulnerable), then drive the overlay moon.
func _tick_moon_eclipse(_delta: float) -> void:
	if training_active:
		return
	if _moon_eclipse_pending:
		_try_settle_moon_eclipse()
	var target := 0.0
	if _moon_eclipse_active:
		if is_instance_valid(_moon_boss) and _moon_boss.get_parent() == enemy_container \
			and _moon_boss.state != EnemyController.State.DEAD \
			and _moon_boss.runtime.poise_broken_frames > 0:
			target = 1.0
		else:
			_moon_eclipse_active = false
	if arena_grid != null:
		var current := arena_grid.moon_eclipse_amount
		var next_amount := move_toward(current, target, 1.0 / 30.0)
		if not is_equal_approx(next_amount, current):
			arena_grid.moon_eclipse_amount = next_amount
			arena_grid.queue_redraw()


func _try_settle_moon_eclipse() -> void:
	if not is_instance_valid(_moon_boss) or _moon_boss.get_parent() != enemy_container \
		or _moon_boss.kind != ChapterBoss.Kind.SWORDMASTER \
		or _moon_boss.state == EnemyController.State.DEAD:
		_moon_eclipse_pending = false
		_moon_boss = null
		return
	if _moon_boss.runtime.invuln_frames > 0:
		return
	if _moon_boss.apply_force_poise_break():
		_moon_eclipse_pending = false
		_moon_eclipse_done = true
		_moon_eclipse_active = true
		CombatDirector.borrow_moment_triggered.emit(player, _moon_boss, &"moon_eclipse", _moon_boss.global_position)
		CombatDirector.wave_status_changed.emit("描月 · 月蚀", "三度拼刀引月蚀，破防窗已开", Color("ff617a"))
		if floating_text != null:
			floating_text.spawn_text("月蚀破防!", _moon_boss.global_position + Vector2(0.0, -150.0), Vector2(0.0, -52.0), Color("ff617a"), 19, 0.9, true)


func _on_borrow_moment_triggered(_player: Node, _boss: Node, borrow_kind: StringName, world_pos: Vector2) -> void:
	if training_active:
		return
	if borrow_kind != &"feather_step":
		return
	if floating_text != null:
		floating_text.spawn_text("踏羽!", world_pos + Vector2(0.0, -120.0), Vector2(0.0, -52.0), Color("88eeff"), 17, 0.75, true)


func _shatter_boss_minions(boss_col: Color) -> void:
	if enemy_container == null:
		return
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var m := child as EnemyController
		if not m.is_boss_minion or m.state == EnemyController.State.DEAD:
			continue
		m._enter_state(EnemyController.State.DEAD)
		m.set_physics_process(false)
		if slash_vfx != null:
			slash_vfx.spawn_summon_portal(m.global_position, boss_col)
		m.queue_free()


func _xp_for_enemy(enemy: Node) -> int:
	if enemy is ChapterBoss:
		return 160
	if enemy is EnemyController:
		var ec := enemy as EnemyController
		var bounty_bonus := 25 if ec.is_reward_bounty else 0
		match ec.archetype:
			EnemyController.Archetype.STRIKER_GRUNT, EnemyController.Archetype.BOW_ASHIGARU:
				return 25 + bounty_bonus
			EnemyController.Archetype.SKY_TENGU:
				return 30 + bounty_bonus
			EnemyController.Archetype.ARMORED_GUARD:
				return 55 + bounty_bonus
			EnemyController.Archetype.SHADOW_RONIN:
				return 65 + bounty_bonus
			EnemyController.Archetype.REWARD_SPRITE:
				return 65
	return 0


func _grant_chapter_xp(amount: int) -> void:
	if not chapter_active or trial_active or training_active or amount <= 0:
		return
	var res := ProgressionManager.grant_xp(amount)
	if bool(res.get("leveled_up", false)):
		CombatDirector.level_up_achieved.emit(int(res["new_level"]), int(res["skill_points"]))


func _on_enemy_defeated(enemy: Node, pos: Vector2) -> void:
	if training_active:
		# 拆招谱 never settles: a slain training boss is restored to full HP
		# instead of granting XP, ultimates, rush progression or victory.
		if enemy == _training_boss:
			_on_training_boss_defeated()
		return
	if enemy.get_parent() != enemy_container:
		return
	if enemy is ChapterBoss:
		_shatter_boss_minions(ChapterBoss.COLORS[(enemy as ChapterBoss).kind])
	var remaining := 0
	for child: Node in enemy_container.get_children():
		if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
			remaining += 1
	if remaining == 0 and arrow_rain != null:
		arrow_rain.clear_all()
	var is_reward_mob := enemy is EnemyController and (enemy as EnemyController).is_reward_bounty
	var is_elite := enemy is EnemyController and (enemy as EnemyController).archetype in [EnemyController.Archetype.ARMORED_GUARD, EnemyController.Archetype.SHADOW_RONIN]
	if (chapter_active or trial_active) and enemy is EnemyController:
		var fallen := enemy as EnemyController
		if not (enemy is ChapterBoss) and String(fallen.last_hit_move_id).begins_with("air_"):
			_seal_bump(&"air_finisher", 1)
			if _player_on_l2_platform():
				_seal_bump(&"l2_air_finisher", 1)
	if is_reward_mob:
		if player != null and player.state != PlayerController.State.DEAD:
			player.apply_reward_mob_boon(pos)
			CombatDirector.trigger_reward_bullet_time(player, enemy, pos, CombatDirector.REWARD_BULLET_TIME_DURATION, CombatDirector.REWARD_BULLET_TIME_SCALE)
	elif remaining == 0 or is_elite:
		CombatDirector.trigger_kill_slowmo(pos)

	if boss_rush_active:
		_handle_boss_rush_defeat(enemy, pos)
		return

	if chapter_active:
		_grant_chapter_xp(_xp_for_enemy(enemy))
		if enemy is ChapterBoss:
			var b := enemy as ChapterBoss
			var b_res := ProgressionManager.unlock_boss_ultimate(int(b.kind))
			var uid: StringName = b_res.get("ult_id", &"")
			var bi_id: StringName = b_res.get("boss_item_id", &"")
			if uid != &"":
				var u_name := String(ProgressionManager.get_ultimate_meta(uid).get("name", ""))
				var bi_name := String(ProgressionManager.get_item_meta(bi_id).get("name", "")) if bi_id != &"" else ""
				CombatDirector.boss_ultimate_unlocked.emit(uid, b.get_archetype_label())
				CombatDirector.wave_status_changed.emit(
					"首领击破 · 习得必杀【%s】!" % u_name,
					"同获首领道具【%s】与 +2 招式点 · 按 C 装配 / Q 切换" % bi_name,
					ChapterBoss.COLORS[b.kind]
				)

	if chapter_active and current_room != null:
		if remaining == 0 and room_locked:
			if _room_wave_index + 1 < current_room.waves.size():
				_room_wave_index += 1
				_room_wave_delay_sec = 45.0 / 60.0
				if current_room.waves[_room_wave_index].has("boss"):
					_room_wave_delay_sec = 90.0 / 60.0
					CombatDirector.wave_status_changed.emit("首领将至", "整备机关 · 生命至少恢复至 65", Color("ffbc74"))
				else:
					CombatDirector.wave_status_changed.emit("%s · 波次推进" % current_room.room_title, "下一波敌人即将进场", Color(1.0, 0.78, 0.36))
			else:
				room_cleared = true
				_seal_stats["twin_perfect"] = 1 if _current_wave_player_damage == 0 else 0
				_evaluate_room_seal()
				_grant_chapter_xp(50)
				if trial_active:
					for projectile in projectile_container.get_children():
						projectile.set_physics_process(false)
						projectile.queue_free()
					encounter_won.emit(pos)
					return
				# The last blow may be a reflected dart still resolving its hit.
				for projectile in projectile_container.get_children():
					projectile.set_physics_process(false)
					projectile.queue_free()
				_set_room_gates_locked(false)
				if current_room.is_boss_room or chapter_room_index >= chapter_rooms.size() - 1:
					if active_chapter_id == &"chapter2":
						ProgressionManager.mark_chapter2_cleared()
						CombatDirector.wave_status_changed.emit("霜烬古驿 · 五关骨架通关!", "归鞘结算 · 二章骨架试锋完成", Color(0.68, 0.90, 1.0))
					else:
						ProgressionManager.mark_chapter1_cleared()
						CombatDirector.wave_status_changed.emit("月湖残亭 · 全 15 关通关!", "归鞘结算 · 首章 Boss Rush 线性升压试炼已就绪", Color(1.0, 0.86, 0.36))
					encounter_won.emit(pos)
				else:
					wave_cleared.emit(chapter_room_index + 1)
					if not (enemy is ChapterBoss):
						CombatDirector.wave_status_changed.emit("%s · 结界解封" % current_room.room_title, "向右跨过金灯门框进入下一关 · 按 C 研习招式树", Color(0.46, 0.96, 0.76))
		return

	if remaining == 0 and (not _gauntlet_active or _gauntlet_stage == 3):
		encounter_won.emit(pos)
	if not _gauntlet_active:
		return
	if remaining == 0:
		if _gauntlet_stage < 3:
			wave_cleared.emit(_gauntlet_stage)
			_gauntlet_stage += 1
			_gauntlet_transition_sec = 55.0 / 60.0
			player.runtime.hp = mini(player.runtime.max_hp, player.runtime.hp + 25)
			CombatDirector.wave_status_changed.emit("第 %d 波清空!" % (_gauntlet_stage - 1), "生命恢复 +25 · 下一波即将进场", Color(0.42, 0.94, 0.72))
		else:
			_gauntlet_active = false
			CombatDirector.wave_status_changed.emit("演武通关 · VICTORY", "按 5 再战三连实战 · 按 9 进入月湖残亭闯关", Color(1.0, 0.84, 0.32))


func _handle_boss_rush_defeat(enemy: Node, pos: Vector2) -> void:
	if not (enemy is ChapterBoss):
		return
	var boss := enemy as ChapterBoss
	var reward := ProgressionManager.unlock_boss_ultimate(int(boss.kind))
	var ult_id: StringName = reward.get("ult_id", &"")
	var ult_name := String(ProgressionManager.get_ultimate_meta(ult_id).get("name", "首领必杀"))
	boss_rush_defeated = maxi(boss_rush_defeated, boss_rush_index + 1)
	if boss_rush_index + 1 < boss_rush_queue.size():
		boss_rush_transition_frames = BOSS_RUSH_TRANSITION_FRAMES
		var next_kind: int = boss_rush_queue[boss_rush_index + 1]
		CombatDirector.wave_status_changed.emit(
			"首领击破 · %s" % boss.get_archetype_label(),
			"已得【%s】 · 下一圣「%s」将至" % [ult_name, ChapterBoss.NAMES[next_kind]],
			ChapterBoss.COLORS[next_kind]
		)
		return
	boss_rush_active = false
	boss_rush_transition_frames = 0
	CombatDirector.wave_status_changed.emit(
		"三圣连战 · 全胜!",
		"已得【%s】 · 三圣试炼完成" % ult_name,
		Color(1.0, 0.84, 0.36)
	)
	encounter_won.emit(pos)


func select_chapter(chapter_id: StringName) -> bool:
	if not ChapterLibrary.is_valid_chapter(chapter_id):
		return false
	active_chapter_id = chapter_id
	chapter_rooms = ChapterLibrary.build_rooms(chapter_id)
	return true


func start_chapter_campaign(room_idx: int = 0, chapter_id: StringName = ChapterLibrary.DEFAULT_CHAPTER_ID) -> void:
	if trial_active:
		return
	select_chapter(chapter_id)
	_current_wave = 9
	_gauntlet_active = false
	_gauntlet_transition_sec = 0.0
	trial_active = false
	current_trial_id = &""
	chapter_active = true
	ProgressionManager.enforce_skill_tree = true
	if room_idx == 0:
		ProgressionManager.start_new_chapter_run()
	load_chapter_room(room_idx, false)
	if room_idx == 0:
		player.ultimate_gauge = 40.0


func start_trial(trial_id: StringName) -> bool:
	var def := TrialLibrary.get_trial(trial_id)
	if def.is_empty():
		return false
	var room := TrialLibrary.build_trial_room(trial_id)
	if room == null:
		return false
	trial_active = true
	current_trial_id = trial_id
	load_chapter_room(int(def.get("base_room_index", 0)), false, room)
	player.ultimate_gauge = 100.0
	player.dodge_charges = PlayerController.MAX_DODGE_CHARGES
	return true


func stop_trial() -> void:
	trial_active = false
	current_trial_id = &""
	chapter_active = false
	if arrow_rain != null:
		arrow_rain.clear_all()


## 「拆招谱」training lifecycle. Progress (_training_hits) is memory-only and
## is cleared by stop_training / a fresh (non-preserved) start_training_boss.
func _clear_training_state(clear_progress: bool = true) -> void:
	training_active = false
	current_training_id = &""
	_training_boss = null
	_training_kind = -1
	_training_move_idx = -1
	if clear_progress:
		_training_hits.clear()
	_training_reset_round()
	_training_prev_boss_state = -1
	if combat_hud != null:
		combat_hud.boss = null
	if camera_rig != null:
		camera_rig.duel_target = null


func _training_reset_round() -> void:
	_training_round_active = false
	_training_round_damaged = false
	_training_round_tags.clear()
	_training_round_prev_sign = 0.0


func stop_training() -> void:
	_clear_training_state(true)


func get_training_hits(move_id: StringName) -> int:
	return int(_training_hits.get(move_id, 0))


func is_training_mastered(move_id: StringName) -> bool:
	var def: Dictionary = TrainingLibrary.by_id(move_id)
	if def.is_empty():
		return false
	return get_training_hits(move_id) >= int(def.get("cycles_to_master", 3))


func get_training_progress_snapshot() -> Dictionary:
	return _training_hits.duplicate()


func start_training_boss(p_kind: int, p_move_idx: int, preserve_progress: bool = false) -> bool:
	var def: Dictionary = TrainingLibrary.entry_for(p_kind, p_move_idx)
	if def.is_empty():
		return false
	var saved_hits: Dictionary = _training_hits.duplicate() if preserve_progress else {}
	chapter_active = false
	trial_active = false
	current_trial_id = &""
	boss_rush_active = false
	boss_rush_queue.clear()
	boss_rush_index = 0
	boss_rush_defeated = 0
	boss_rush_transition_frames = 0
	_gauntlet_active = false
	_gauntlet_transition_sec = 0.0
	_current_wave = 0
	_clear_training_state(false)
	_clear_moon_state()
	_ensure_default_arena_layout()
	_training_hits = saved_hits
	CombatDirector.reset_arena_state()
	if slash_vfx != null:
		slash_vfx.clear_all()
	if afterimage_pool != null:
		afterimage_pool.clear_all()
	if weapon_trail != null:
		weapon_trail.clear_all()
	if floating_text != null:
		floating_text.clear_all()
	if impact_overlay != null:
		impact_overlay.clear_all()
	_clear_enemies()
	_clear_container(hazard_container)
	_clear_container(projectile_container)
	_clear_borrow_state()
	_build_room_props(_boss_rush_props(p_kind as ChapterBoss.Kind))
	training_active = true
	_training_kind = p_kind
	_training_move_idx = p_move_idx
	current_training_id = StringName(def.get("id", &""))
	player.reset_to_spawn(PLAYER_SPAWN)
	player.runtime.hp = player.runtime.max_hp
	player.ultimate_gauge = 100.0
	player.dodge_charges = PlayerController.MAX_DODGE_CHARGES
	if not _spawn_training_boss():
		_clear_training_state()
		return false
	_training_reset_round()
	_training_prev_boss_state = -1
	camera_rig.snap_to_target()
	var tag_text := ""
	var acceptable: Array = def.get("acceptable", [])
	for raw_tag: Variant in acceptable:
		var tag_name: StringName = StringName(String(raw_tag))
		if not tag_text.is_empty():
			tag_text += " / "
		tag_text += TrainingLibrary.tag_label(tag_name)
	var need: int = int(def.get("cycles_to_master", 3))
	var have: int = get_training_hits(current_training_id)
	CombatDirector.wave_status_changed.emit(
		"拆招谱 · %s" % String(def.get("title", "")),
		"%s · 无伤达成 %s 计页 %d/%d" % [String(def.get("prompt", "")), tag_text, have, need],
		ChapterBoss.COLORS[p_kind]
	)
	return true


func _training_spawn_pos() -> Vector2:
	var x: float = clampf(player.position.x + (390.0 if player.position.x <= 0.0 else -390.0), -440.0, 440.0)
	return Vector2(x, FLOOR_Y - (190.0 if _training_kind == int(ChapterBoss.Kind.KITE) else 0.0))


func _spawn_training_boss() -> bool:
	if player == null:
		return false
	var boss_type: EnemyController.Archetype = EnemyController.Archetype.SHADOW_RONIN if _training_kind == int(ChapterBoss.Kind.SWORDMASTER) else EnemyController.Archetype.ARMORED_GUARD
	var boss := ChapterBoss.new()
	_spawn_enemy(boss_type, _training_spawn_pos(), boss)
	boss.configure_duel(_training_kind as ChapterBoss.Kind, -1)
	boss.forced_move = _training_move_idx
	boss.summons_enabled = false
	boss.crimson_phase_started.connect(_on_crimson_phase)
	_training_boss = boss
	# combat_hud.boss deliberately stays null: the boss HP bar is hidden in
	# training (only the per-move judgement feedback is shown).
	camera_rig.duel_target = boss
	return true


func _reset_training_duo() -> void:
	_clear_container(projectile_container)
	_clear_container(hazard_container)
	player.reset_to_spawn(PLAYER_SPAWN)
	player.runtime.hp = player.runtime.max_hp
	player.ultimate_gauge = 100.0
	player.reset_physics_interpolation()
	if _training_boss != null and is_instance_valid(_training_boss):
		var boss: ChapterBoss = _training_boss
		boss.set_depth_z(0.0)
		boss.global_position = _training_spawn_pos()
		boss.velocity = Vector2.ZERO
		boss.depth_vel = 0.0
		boss.configure_duel(_training_kind as ChapterBoss.Kind, -1)
		boss.forced_move = _training_move_idx
		boss.summons_enabled = false
		boss._dead_cleanup_frames = 0
		boss._enter_state(EnemyController.State.IDLE)
		boss.set_physics_process(true)
		if boss.hurtbox != null:
			boss.hurtbox.set_vulnerable(true)
		if boss.animator != null and boss.animator.sprite != null:
			boss.animator.sprite.modulate.a = 1.0
		boss.reset_physics_interpolation()
	_training_reset_round()
	_training_prev_boss_state = -1
	if camera_rig != null:
		camera_rig.snap_to_target()


func _on_training_boss_defeated() -> void:
	_clear_container(projectile_container)
	_clear_container(hazard_container)
	_reset_training_duo()
	var def: Dictionary = TrainingLibrary.by_id(current_training_id)
	CombatDirector.wave_status_changed.emit(
		"拆招谱 · 首领不倒",
		"%s · 已回满血，继续无伤拆招" % String(def.get("title", "单招")),
		Color(1.0, 0.84, 0.36)
	)


func _training_note_tag(tag: StringName) -> void:
	if training_active and _training_round_active:
		_training_round_tags[tag] = true


func _training_note_damaged(who: Node) -> void:
	if training_active and _training_round_active and who == player:
		_training_round_damaged = true


func _on_training_perfect_dodge(who: Node, enemy: Node) -> void:
	if who == player and enemy == _training_boss:
		_training_note_tag(TrainingLibrary.TAG_PERFECT_DODGE)


func _on_training_projectile_deflected(who: Node, _projectile: Node, _world_pos: Vector2) -> void:
	if who == player:
		_training_note_tag(TrainingLibrary.TAG_DEFLECT)


func _tick_training(_delta: float) -> void:
	if not training_active:
		return
	if _training_boss == null or not is_instance_valid(_training_boss) or _training_boss.get_parent() != enemy_container:
		_training_boss = null
		if _spawn_training_boss():
			_training_reset_round()
			_training_prev_boss_state = -1
		return
	if player != null and player.state == PlayerController.State.DEAD:
		_reset_training_duo()
		var dead_def: Dictionary = TrainingLibrary.by_id(current_training_id)
		CombatDirector.wave_status_changed.emit(
			"拆招谱 · 力竭重来",
			"%s · 双方已重置，本轮重新计数" % String(dead_def.get("title", "单招")),
			Color(1.0, 0.55, 0.45)
		)
		return
	var boss: ChapterBoss = _training_boss
	if _training_round_active:
		_training_sample_round(boss)
	var boss_state: int = int(boss.state)
	if boss_state == int(EnemyController.State.ATTACK_TELEGRAPH) and _training_prev_boss_state != int(EnemyController.State.ATTACK_TELEGRAPH) and int(boss.move) == _training_move_idx:
		if _training_round_active:
			_training_evaluate_round()
		_training_begin_round()
	elif _training_round_active and _training_round_damaged:
		_training_void_round()
	_training_prev_boss_state = boss_state


func _training_begin_round() -> void:
	_training_round_tags.clear()
	_training_round_damaged = false
	_training_round_active = true
	if _training_boss != null and is_instance_valid(_training_boss) and player != null:
		_training_round_prev_sign = signf(player.global_position.x - _training_boss.global_position.x)
		_training_sample_round(_training_boss)


func _training_sample_round(boss: ChapterBoss) -> void:
	if player == null or boss == null:
		return
	if not _training_round_damaged:
		var cur_sign: float = signf(player.global_position.x - boss.global_position.x)
		if cur_sign != 0.0:
			if _training_round_prev_sign != 0.0 and cur_sign != _training_round_prev_sign:
				_training_note_tag(TrainingLibrary.TAG_BACK_STEP)
			_training_round_prev_sign = cur_sign
	if player.state == PlayerController.State.DASH:
		_training_note_tag(TrainingLibrary.TAG_DASH_THROUGH)
	if boss.state == EnemyController.State.ATTACK_ACTIVE and player.get_plane_y() <= boss.get_plane_y() - 80.0:
		_training_note_tag(TrainingLibrary.TAG_JUMP_OVER)


func _training_void_round() -> void:
	_training_reset_round()
	if floating_text != null and player != null:
		floating_text.spawn_text("受击 · 本轮作废", player.global_position + Vector2(0.0, -110.0), Vector2(0.0, -40.0), Color(1.0, 0.45, 0.38), 17, 0.8, true)


func _training_evaluate_round() -> void:
	var was_damaged: bool = _training_round_damaged
	var tags_snapshot: Dictionary = _training_round_tags.duplicate()
	_training_reset_round()
	if was_damaged:
		return
	var def: Dictionary = TrainingLibrary.by_id(current_training_id)
	if def.is_empty():
		return
	var acceptable: Array = def.get("acceptable", [])
	var matched_tag: StringName = &""
	for raw_tag: Variant in acceptable:
		var tag_name: StringName = StringName(String(raw_tag))
		if bool(tags_snapshot.get(tag_name, false)):
			matched_tag = tag_name
			break
	if matched_tag == &"":
		return
	var need: int = int(def.get("cycles_to_master", 3))
	var now: int = mini(need, get_training_hits(current_training_id) + 1)
	_training_hits[current_training_id] = now
	var mastered: bool = now >= need
	var title_text: String = String(def.get("title", "单招"))
	var accent: Color = ChapterBoss.COLORS[_training_kind] if _training_kind >= 0 and _training_kind < ChapterBoss.COLORS.size() else Color(1.0, 0.84, 0.36)
	if floating_text != null and player != null:
		var msg: String = "已悟 · %s" % title_text if mastered else "命中 %d/%d · %s" % [now, need, TrainingLibrary.tag_label(matched_tag)]
		floating_text.spawn_text(msg, player.global_position + Vector2(0.0, -130.0), Vector2(0.0, -46.0), accent.lightened(0.25), 19, 1.0, true)
	if slash_vfx != null and player != null:
		slash_vfx.spawn_glint_star(player.global_position + Vector2(0.0, -56.0), Color.WHITE, Color("ffcf78"), 48, 0.22)
	if combat_audio != null:
		combat_audio.play_clip(&"sword_draw", -9.0, 0.78)
	CombatDirector.wave_status_changed.emit(
		"拆招谱 · %s %s %d/%d" % [title_text, "已悟" if mastered else "命中页", now, need],
		"%s · %s" % [String(def.get("prompt", "")), TrainingLibrary.tag_label(matched_tag)],
		accent
	)


func load_chapter_room(room_idx: int, preserve_hp: bool = true, room_override: CombatRoomData = null) -> void:
	CombatDirector.end_slowmo()
	var clamped_idx := clampi(room_idx, 0, maxi(0, chapter_rooms.size() - 1))
	_reset_crimson_arena_state(false)
	_clear_training_state()
	_clear_moon_state()
	boss_rush_active = false
	boss_rush_transition_frames = 0
	boss_rush_queue.clear()
	boss_rush_index = 0
	boss_rush_defeated = 0
	chapter_room_index = clamped_idx
	current_room = room_override if room_override != null else chapter_rooms[clamped_idx]
	chapter_active = true
	ProgressionManager.enforce_skill_tree = true
	if bgm_player != null:
		bgm_player.play_for_chapter_room(clamped_idx)
	room_locked = false
	room_cleared = current_room.waves.is_empty()
	_room_wave_index = 0
	_room_wave_delay_sec = 0.0
	_room_transition_sent = false

	var saved_hp := player.runtime.hp
	var saved_gauge := player.ultimate_gauge
	_clear_enemies()
	_clear_container(projectile_container)
	_clear_container(hazard_container)
	_clear_borrow_state()
	if arrow_rain != null:
		arrow_rain.arena_half_width = current_room.half_width
		arrow_rain.reset_room_stats()
	_reset_room_seal_tracking()
	slash_vfx.clear_all()
	afterimage_pool.clear_all()
	weapon_trail.clear_all()
	floating_text.clear_all()
	impact_overlay.clear_all()
	CombatDirector.hit_registry.clear()

	_rebuild_world_bounds(current_room.half_width, current_room.platforms, current_room.has_bridge_gap, current_room.gap_start_x, current_room.gap_end_x)
	arena_grid.apply_room_visuals(current_room)
	_build_room_props(current_room.props)
	_setup_room_gates(current_room)

	player.active_platforms = current_room.platforms.duplicate(true)
	player.arena_half_width = current_room.half_width
	player.reset_to_spawn(Vector2(current_room.player_spawn_x, FLOOR_Y))
	if preserve_hp and saved_hp > 0:
		player.runtime.hp = clampi(saved_hp, 1, player.runtime.max_hp)
		player.ultimate_gauge = saved_gauge
	else:
		player.ultimate_gauge = 60.0

	camera_rig.set_room_bounds(-current_room.half_width, current_room.half_width, current_room.ceiling_y, 720.0)
	camera_rig.snap_to_target()
	arena_grid.sync_camera()

	CombatDirector.wave_status_changed.emit(current_room.room_title, current_room.room_subtitle, Color(0.92, 0.84, 0.56))
	chapter_room_entered.emit(current_room)


func _spawn_chapter_wave(wave_idx: int) -> void:
	if current_room == null or wave_idx < 0 or wave_idx >= current_room.waves.size():
		return
	_current_wave_player_damage = 0
	_clear_enemies()
	_clear_container(projectile_container)
	_clear_borrow_state()
	var w: Dictionary = current_room.waves[wave_idx]
	if w.has("boss"):
		_start_duel(w.boss as ChapterBoss.Kind)
		return
	var enemies_list: Array = w.get("enemies", [])
	var caller: EnemyController = null
	for spec_raw in enemies_list:
		var spec: Dictionary = spec_raw
		var kind := int(spec.get("kind", EnemyController.Archetype.STRIKER_GRUNT)) as EnemyController.Archetype
		var pos := Vector2(float(spec.get("x", 180.0)), float(spec.get("y", FLOOR_Y)))
		var spawned := _spawn_enemy(kind, pos, EnemyController.new(), spec)
		if spawned.is_arrow_caller:
			caller = spawned
	if not enemies_list.is_empty() and arrow_rain != null:
		arrow_rain.arena_half_width = _current_half_width
		if bool(w.get("continuous_arrow_rain", false)):
			var cont_opts: Dictionary = w.get("arrow_rain", {})
			arrow_rain.begin(cont_opts, null, true)
		elif caller != null:
			var rain_opts: Dictionary = w.get("arrow_rain", {})
			arrow_rain.begin(rain_opts, caller, false)
	CombatDirector.wave_status_changed.emit(
		String(w.get("banner", current_room.room_title)),
		String(w.get("sub", current_room.room_subtitle)),
		w.get("color", Color(0.95, 0.82, 0.45))
	)


func _ensure_default_arena_layout() -> void:
	if (trial_active or chapter_active) and session != null and session.is_fighting():
		return
	chapter_active = false
	trial_active = false
	current_trial_id = &""
	boss_rush_active = false
	boss_rush_transition_frames = 0
	boss_rush_queue.clear()
	boss_rush_index = 0
	boss_rush_defeated = 0
	_clear_training_state()
	_reset_crimson_arena_state(false)
	ProgressionManager.enforce_skill_tree = false
	ProgressionManager.refill_items(99)
	if arrow_rain != null:
		arrow_rain.clear_all()
		arrow_rain.reset_room_stats()
	_reset_room_seal_tracking()
	current_room = null
	room_locked = false
	plane_bounds.gates_locked = false
	room_cleared = false
	_room_wave_delay_sec = 0.0
	_room_transition_sent = false
	_clear_container(gate_container)
	_clear_container(hazard_container)
	_clear_borrow_state()
	_clear_container(projectile_container)
	left_gate = null
	right_gate = null
	var def_plats := _default_platforms()
	_rebuild_world_bounds(ARENA_HALF_WIDTH, def_plats, false, 0.0, 0.0)
	arena_grid.reset_to_default_arena()
	player.active_platforms = def_plats
	player.arena_half_width = ARENA_HALF_WIDTH
	camera_rig.set_room_bounds(-ARENA_HALF_WIDTH, ARENA_HALF_WIDTH, -340.0, 720.0)
	_build_default_props()


func start_combat_gauntlet() -> void:
	if trial_active or chapter_active:
		return
	_ensure_default_arena_layout()
	_current_wave = 5
	_gauntlet_active = true
	_gauntlet_stage = 1
	_gauntlet_transition_sec = 0.0
	player.reset_to_spawn(PLAYER_SPAWN)
	player.ultimate_gauge = 100.0
	camera_rig.snap_to_target()
	_spawn_gauntlet_stage(1)


func _spawn_gauntlet_stage(stage: int) -> void:
	_clear_enemies()
	_clear_container(projectile_container)
	match stage:
		1:
			if bgm_player != null:
				bgm_player.play_for_wave(5, 1)
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(160.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(310.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.REWARD_SPRITE, Vector2(440.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("实战演武 · 第 1/3 波", "敌群与金铃赏怪现身", Color(0.45, 0.90, 1.0))
		2:
			if bgm_player != null:
				bgm_player.play_for_wave(5, 2)
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(220.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-360.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(360.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(340.0, PLATFORM_Y))
			CombatDirector.wave_status_changed.emit("实战演武 · 第 2/3 波", "重甲领衔三轻兵包抄", Color(1.0, 0.76, 0.30))
		3:
			if bgm_player != null:
				bgm_player.play_for_wave(5, 3)
			_spawn_enemy(EnemyController.Archetype.SHADOW_RONIN, Vector2(210.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(360.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-240.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.REWARD_SPRITE, Vector2(340.0, PLATFORM_Y))
			CombatDirector.wave_status_changed.emit("实战演武 · 最终波 3/3", "影武重甲与金铃赏怪齐出", Color(1.0, 0.34, 0.44))


func _clear_enemies() -> void:
	training_dummy = null
	if arrow_rain != null:
		arrow_rain.clear_all()
	for child: Node in enemy_container.get_children():
		enemy_container.remove_child(child)
		child.queue_free()


func spawn_wave(wave_id: int, update_bgm: bool = true) -> void:
	if trial_active:
		return
	if chapter_active and wave_id != 9:
		return
	if wave_id == 9:
		start_chapter_campaign(0)
		return
	if wave_id >= BOSS_RUSH_MODE and wave_id <= BOSS_RUSH_SOLO_MODE_BASE + 2:
		start_boss_rush(wave_id)
		return
	_gauntlet_active = false
	_clear_training_state()
	_clear_moon_state()
	if chapter_active or boss_rush_active or crimson_arena_expanded or _current_half_width != ARENA_HALF_WIDTH or _current_wave in [7, 8, 9, 10, 11, 12, 13]:
		_ensure_default_arena_layout()
	else:
		_reset_crimson_arena_state(false)
		_clear_container(projectile_container)
		_clear_container(hazard_container)
		_clear_borrow_state()
		_reset_breakable_props()
	_current_wave = wave_id
	_gauntlet_transition_sec = 0.0
	_clear_enemies()
	if update_bgm and bgm_player != null:
		bgm_player.play_for_wave(wave_id)

	match wave_id:
		1:
			# Workshop stand (session-owned) once a session exists; headless/test
			# arenas without a session keep the legacy 90px spawn untouched.
			var dummy_pos := Vector2(90.0, FLOOR_Y)
			if session != null:
				dummy_pos = training_stand_position(session.workshop_stand)
			training_dummy = _spawn_enemy(EnemyController.Archetype.TRAINING_DUMMY, dummy_pos)
			if session != null:
				session.apply_workshop_config()
			CombatDirector.wave_status_changed.emit("自由演武 · 木桩练习", "轻击接重击挑空，跳起追击后重劈落地", Color(0.55, 0.88, 1.0))
		2:
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(210.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("疾风对决 · 高速轻兵", "观察红闪预警，试打瞬步极限闪避与一闪反击", Color(1.0, 0.52, 0.48))
		3:
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(230.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("破甲对决 · 重甲兵", "两次轻击接重劈或一闪破韧，再挑空", Color(1.0, 0.78, 0.32))
		4:
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(160.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(360.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.REWARD_SPRITE, Vector2(-280.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("混编对决", "", Color(1.0, 0.44, 0.36))
		6:
			_spawn_enemy(EnemyController.Archetype.SHADOW_RONIN, Vector2(220.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("精英对决 · 影武者", "小心影步反击，见红闪时抢攻或闪避", Color(0.98, 0.32, 0.56))
		7:
			_build_room_props([
				{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -495.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 495.0, "y": FLOOR_Y},
			])
			_spawn_enemy(EnemyController.Archetype.SKY_TENGU, Vector2(210.0, FLOOR_Y - 195.0))
			_spawn_enemy(EnemyController.Archetype.SKY_TENGU, Vector2(-340.0, FLOOR_Y - 210.0))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(320.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.REWARD_SPRITE, Vector2(400.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("空战演武 · 妖鸦", "", Color(0.76, 0.56, 1.0))
		8:
			_build_room_props([
				{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 40.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 200.0, "y": FLOOR_Y},
			])
			_spawn_enemy(EnemyController.Archetype.BOW_ASHIGARU, Vector2(340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(220.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(360.0, FLOOR_Y))
			_spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-340.0, PLATFORM_Y))
			_spawn_enemy(EnemyController.Archetype.REWARD_SPRITE, Vector2(-260.0, FLOOR_Y))
			CombatDirector.wave_status_changed.emit("远程演武", "", Color(0.55, 0.94, 0.72))


## Wave 11 / R4 workshop stands, measured from the player spawn lane:
## 0 = 近 96px, 1 = 中 192px, 2 = 高台 L1 (right eave). Plane coords, z = 0.
func training_stand_position(tier: int) -> Vector2:
	match tier:
		0:
			return Vector2(PLAYER_SPAWN.x + 96.0, FLOOR_Y)
		2:
			return Vector2(340.0, PLATFORM_Y)
		_:
			return Vector2(PLAYER_SPAWN.x + 192.0, FLOOR_Y)


func get_training_dummy() -> EnemyController:
	if training_dummy != null and is_instance_valid(training_dummy):
		return training_dummy
	return null


## Workshop reset button: dummy HP/poise/stand/juggle-tracked state, the live
## combo counter, and any buffered player input. Stats live in
## ArenaSession/TrainingStats and are cleared by the caller.
func reset_training_dummy() -> void:
	var dummy := get_training_dummy()
	if dummy != null:
		dummy.reset_training_dummy()
	CombatDirector.reset_combo()
	if player != null and player.input_buffer != null:
		player.input_buffer.clear()


func _boss_rush_queue_for_mode(mode: int) -> Array[int]:
	var queue: Array[int] = []
	var solo_idx := mode - BOSS_RUSH_SOLO_MODE_BASE
	if solo_idx >= 0 and solo_idx < BOSS_RUSH_ORDER.size():
		queue.append(int(BOSS_RUSH_ORDER[solo_idx]))
	else:
		for kind: int in BOSS_RUSH_ORDER:
			queue.append(int(kind))
	return queue


func _clear_moon_state() -> void:
	moon_rule = {}
	_moon_rule_active = {}
	_training_reset_round()


func active_moon_id() -> StringName:
	var rule := _applied_moon_rule()
	return StringName(rule.get("id", &"")) if not rule.is_empty() else &""


func active_moon_rule() -> Dictionary:
	return _applied_moon_rule().duplicate(true)


func _applied_moon_rule() -> Dictionary:
	if _moon_rule_active.is_empty():
		return {}
	if StringName(_moon_rule_active.get("id", &"")) == &"":
		return {}
	return _moon_rule_active


func _moon_heal_between() -> int:
	var rule := _applied_moon_rule()
	if rule.is_empty():
		return BOSS_RUSH_HEAL_BETWEEN
	return maxi(0, int(rule.get("heal_between_hp", BOSS_RUSH_HEAL_BETWEEN)))


func start_boss_rush(mode: int = BOSS_RUSH_MODE) -> void:
	if (trial_active or chapter_active) and session != null and session.is_fighting():
		return
	var resolved_mode := clampi(mode, BOSS_RUSH_MODE, BOSS_RUSH_SOLO_MODE_BASE + BOSS_RUSH_ORDER.size() - 1)
	_current_wave = resolved_mode
	_gauntlet_active = false
	_gauntlet_transition_sec = 0.0
	_ensure_default_arena_layout()
	boss_rush_active = true
	boss_rush_queue = _boss_rush_queue_for_mode(resolved_mode)
	boss_rush_index = 0
	boss_rush_defeated = 0
	boss_rush_transition_frames = 0
	# Moon edicts dress only the three-saint rush (queue > 1), never solo duels.
	_moon_rule_active = moon_rule.duplicate(true) if boss_rush_queue.size() > 1 else {}
	player.reset_to_spawn(PLAYER_SPAWN)
	player.ultimate_gauge = clampf(float(_moon_rule_active.get("ult_gauge_start", 100.0)), 0.0, 100.0)
	camera_rig.snap_to_target()
	_begin_boss_rush_duel(0, false)


func _begin_boss_rush_duel(index: int, heal_between: bool = false) -> void:
	if boss_rush_queue.is_empty():
		return
	boss_rush_index = clampi(index, 0, boss_rush_queue.size() - 1)
	_clear_enemies()
	_clear_container(hazard_container)
	_clear_borrow_state()
	_clear_container(projectile_container)
	if heal_between:
		var before_hp := player.runtime.hp
		player.runtime.hp = mini(player.runtime.max_hp, before_hp + _moon_heal_between())
		if player.runtime.hp > before_hp:
			CombatDirector.player_healed.emit(player.runtime.hp - before_hp, player.global_position)
		player.set_depth_z(0.0)
		player.global_position = PLAYER_SPAWN
		player.velocity = Vector2.ZERO
		player.depth_vel = 0.0
		player.reset_physics_interpolation()
		ProgressionManager.refill_items(99)
	_start_duel(boss_rush_queue[boss_rush_index] as ChapterBoss.Kind)


func retry_boss_rush(boss_index: int, hp: int, ultimate_gauge: float = 100.0) -> void:
	var mode := _current_wave if _current_wave >= BOSS_RUSH_MODE and _current_wave <= BOSS_RUSH_SOLO_MODE_BASE + 2 else BOSS_RUSH_MODE
	CombatDirector.reset_arena_state()
	impact_overlay.clear_all()
	slash_vfx.clear_all()
	afterimage_pool.clear_all()
	weapon_trail.clear_all()
	floating_text.clear_all()
	_clear_container(projectile_container)
	_clear_container(hazard_container)
	_clear_borrow_state()
	_ensure_default_arena_layout()
	_current_wave = mode
	boss_rush_active = true
	boss_rush_queue = _boss_rush_queue_for_mode(mode)
	boss_rush_index = clampi(boss_index, 0, boss_rush_queue.size() - 1)
	boss_rush_defeated = boss_rush_index
	boss_rush_transition_frames = 0
	player.reset_to_spawn(PLAYER_SPAWN)
	player.runtime.hp = clampi(hp, 1, player.runtime.max_hp)
	player.ultimate_gauge = clampf(ultimate_gauge, 0.0, 100.0)
	camera_rig.snap_to_target()
	_begin_boss_rush_duel(boss_rush_index, false)


func _boss_rush_props(id: ChapterBoss.Kind) -> Array[Dictionary]:
	match id:
		ChapterBoss.Kind.WARDEN:
			return [
				{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -250.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 250.0, "y": FLOOR_Y},
			]
		ChapterBoss.Kind.KITE:
			return [
				{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -560.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 560.0, "y": FLOOR_Y},
			]
		_:
			return [
				{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -560.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 560.0, "y": FLOOR_Y},
				{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 0.0, "y": FLOOR_Y},
			]


func _start_duel(id: ChapterBoss.Kind) -> void:
	_clear_training_state()
	_reset_crimson_arena_state(true)
	CombatDirector.end_slowmo()
	_clear_container(hazard_container)
	_clear_borrow_state()
	var duel_props: Array[Dictionary] = []
	if boss_rush_active:
		duel_props = _boss_rush_props(id)
	elif current_room != null:
		duel_props = current_room.props
	_build_room_props(duel_props)
	if floating_text != null:
		floating_text.spawn_text("炉火重燃 · 机关恢复", Vector2(0.0, FLOOR_Y - 176.0), Vector2(0.0, -40.0), Color(1.0, 0.82, 0.46), 20, 1.15, true)
	var healed := maxi(0, mini(player.runtime.max_hp, 65) - player.runtime.hp)
	if healed > 0 and player.state != PlayerController.State.DEAD:
		player.runtime.hp += healed
		CombatDirector.player_healed.emit(healed, player.global_position)
	var x := clampf(player.position.x + (390 if player.position.x <= 0 else -390), -440, 440)
	var pos := Vector2(x, FLOOR_Y - (190 if id == ChapterBoss.Kind.KITE else 0))
	var type := EnemyController.Archetype.SHADOW_RONIN if id == ChapterBoss.Kind.SWORDMASTER else EnemyController.Archetype.ARMORED_GUARD
	var boss := ChapterBoss.new()
	_spawn_enemy(type, pos, boss)
	var rush_tier := boss_rush_index if (boss_rush_active and boss_rush_queue.size() > 1) else -1
	boss.configure_duel(id, rush_tier)
	# Moon edict applies only inside the three-saint rush (wave 10): scale the
	# freshly configured pools generically and hand tempo/telegraph/summons
	# hooks to the boss. Solo duels and chapter bosses keep the baseline.
	var applied_moon: Dictionary = {}
	if boss_rush_active and boss_rush_queue.size() > 1:
		applied_moon = _applied_moon_rule()
	if not applied_moon.is_empty():
		boss.configure_moon(applied_moon)
		var hp_mult := float(applied_moon.get("hp_mult", 1.0))
		var poise_mult := float(applied_moon.get("poise_mult", 1.0))
		if not is_equal_approx(hp_mult, 1.0):
			boss.runtime.max_hp = maxi(1, int(round(float(boss.runtime.max_hp) * hp_mult)))
			boss.runtime.hp = boss.runtime.max_hp
		if not is_equal_approx(poise_mult, 1.0):
			boss.runtime.max_poise = maxi(1, int(round(float(boss.runtime.max_poise) * poise_mult)))
			boss.runtime.poise = boss.runtime.max_poise
	boss.crimson_phase_started.connect(_on_crimson_phase)
	combat_hud.boss = boss
	camera_rig.duel_target = boss
	var duel_sub: String = String(ChapterBoss.HINTS[id])
	if not applied_moon.is_empty():
		duel_sub = "%s · 月令「%s」" % [duel_sub, String(applied_moon.get("title", "月令"))]
	CombatDirector.wave_status_changed.emit(ChapterBoss.NAMES[id], duel_sub, ChapterBoss.COLORS[id])
	if boss_rush_active:
		if bgm_player != null:
			if not applied_moon.is_empty():
				# Manual track override is respected inside play_track itself.
				bgm_player.play_track(StringName(applied_moon.get("bgm_track", &"")))
			else:
				bgm_player.play_for_boss_rush(int(id))
		boss_rush_started.emit(boss_rush_index, boss_rush_queue.size())
	else:
		chapter_boss_started.emit(_room_wave_index)


func _reset_crimson_arena_state(restore_bounds: bool = false) -> void:
	var was_expanded := crimson_arena_expanded
	var prev_hw := _crimson_pre_expand_half_width
	crimson_arena_expanded = false
	_crimson_pre_expand_half_width = 0.0
	if not restore_bounds or not was_expanded or prev_hw <= 0.0 or is_equal_approx(_current_half_width, prev_hw):
		return
	_rebuild_world_bounds(prev_hw, plane_bounds.platforms, plane_bounds.has_bridge_gap, plane_bounds.gap_start_x, plane_bounds.gap_end_x)
	if arena_grid != null:
		arena_grid.current_half_width = prev_hw
		arena_grid.biome_tint = current_room.biome_tint if current_room != null else Color.WHITE
		arena_grid.queue_redraw()
	if left_gate != null:
		left_gate.position.x = -prev_hw + 58.0
		plane_bounds.left_gate_x = left_gate.position.x
	if right_gate != null:
		right_gate.position.x = prev_hw - 58.0
		plane_bounds.right_gate_x = right_gate.position.x
	if player != null:
		player.arena_half_width = prev_hw
	if enemy_container != null:
		for child: Node in enemy_container.get_children():
			if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
				(child as EnemyController).arena_half_width = prev_hw
	if arrow_rain != null:
		arrow_rain.arena_half_width = prev_hw
	if camera_rig != null:
		camera_rig.set_room_bounds(-prev_hw, prev_hw, current_room.ceiling_y if current_room != null else -340.0, 720.0)


func _expand_crimson_arena() -> void:
	if crimson_arena_expanded:
		return
	crimson_arena_expanded = true
	_crimson_pre_expand_half_width = _current_half_width
	var new_hw := minf(CRIMSON_ARENA_MAX_HALF_WIDTH, _current_half_width + CRIMSON_ARENA_EXPAND_PX)
	_rebuild_world_bounds(new_hw, plane_bounds.platforms, plane_bounds.has_bridge_gap, plane_bounds.gap_start_x, plane_bounds.gap_end_x)
	if arena_grid != null:
		arena_grid.current_half_width = new_hw
		arena_grid.biome_tint = Color(1.12, 0.74, 0.78)
		arena_grid.queue_redraw()
	if left_gate != null:
		left_gate.position.x = -new_hw + 58.0
		plane_bounds.left_gate_x = left_gate.position.x
	if right_gate != null:
		right_gate.position.x = new_hw - 58.0
		plane_bounds.right_gate_x = right_gate.position.x
	if player != null:
		player.arena_half_width = new_hw
	if enemy_container != null:
		for child: Node in enemy_container.get_children():
			if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
				(child as EnemyController).arena_half_width = new_hw
	if arrow_rain != null:
		arrow_rain.arena_half_width = new_hw
	if camera_rig != null:
		camera_rig.set_room_bounds(-new_hw, new_hw, current_room.ceiling_y if current_room != null else -400.0, 720.0)
	var flank_x := new_hw - 120.0
	_spawn_fire(-flank_x, HazardZone.Allegiance.ENEMY, 0.0, 168.0, 360)
	_spawn_fire(flank_x, HazardZone.Allegiance.ENEMY, 0.0, 168.0, 360)


func _on_crimson_phase() -> void:
	# Wave 5「描月」: new phase re-arms counting; a pending eclipse is forfeit.
	# Visuals keep the current boss ref so the moon fades as the break window closes.
	_moon_clash_count = 0
	_moon_eclipse_pending = false
	_moon_eclipse_done = false
	if training_active:
		return
	if prop_container != null:
		for child: Node in prop_container.get_children():
			if not (child is BreakableProp):
				continue
			var prop := child as BreakableProp
			if prop.prop_kind == BreakableProp.PropKind.LANTERN_PILLAR and not prop.broken:
				prop.take_hit(prop.hp, -1 if prop.position.x > 0.0 else 1)
				_spawn_fire(prop.position.x, HazardZone.Allegiance.ENEMY, prop.depth_z)
				if slash_vfx != null:
					slash_vfx.spawn_slam_pillar(prop.global_position)
	_expand_crimson_arena()
	CombatDirector.play_cinematic_slowmo(0.24, 0.28)
	CombatDirector.impact_flash_requested.emit(0.68, Color("ff3b5c"), true)
	CombatDirector.camera_impulse_requested.emit(0.76, 0.08, 0.0, Vector2.ZERO)
	CombatDirector.wave_status_changed.emit("绯月 · 破柱燃殿", "承重灯柱尽碎 · 战场外扩，火海封边！", Color("ff7080"))


func _spawn_fire(x: float, allegiance: int, z: float = 0.0, width: float = 156.0, duration_frames: int = 210, burn_poise: int = 6) -> void:
	if allegiance not in [HazardZone.Allegiance.PLAYER, HazardZone.Allegiance.NEUTRAL, HazardZone.Allegiance.ENEMY]:
		return
	var hz := HazardZone.new()
	hz.zone_width = width
	hz.duration_frames = duration_frames
	hz.burn_poise = burn_poise
	hz.depth_z = DepthPlane.clamp_z(z)
	hz.position = Vector2(x, FLOOR_Y + hz.depth_z)
	hz.allegiance = allegiance
	hz.player = player
	hz.enemy_container = enemy_container
	hz.floating_text = floating_text
	hazard_container.add_child(hz)
	CombatDirector.hazard_zone_spawned.emit(hz.global_position, hz.zone_width, float(duration_frames) / 60.0)


func retry_chapter(room_index: int, boss_wave: int, hp: int, chapter_id: StringName = &"") -> void:
	CombatDirector.reset_arena_state()
	var target_chapter := chapter_id if chapter_id != &"" else active_chapter_id
	select_chapter(target_chapter)
	load_chapter_room(room_index, false)
	player.runtime.hp = hp
	if boss_wave >= 0:
		_room_wave_index = boss_wave
		_set_room_gates_locked(true)
		_spawn_chapter_wave(boss_wave)


func _reset_room_seal_tracking() -> void:
	_seal_stats.clear()
	_room_neutral_fire_ticks = 0
	_current_wave_player_damage = 0
	_room_items_used = 0
	_room_damage_events = 0
	_shrine_hint_shown = false


func _tick_shrine_hint() -> void:
	if _shrine_hint_shown or not chapter_active or trial_active or current_room == null:
		return
	if current_room.seal_kind != &"keep_shrine" or prop_container == null or floating_text == null:
		return
	if player.state == PlayerController.State.DEAD:
		return
	for child: Node in prop_container.get_children():
		if not (child is BreakableProp):
			continue
		var prop := child as BreakableProp
		if prop.prop_kind != BreakableProp.PropKind.TEA_SHRINE or prop.broken:
			continue
		if absf(player.global_position.x - prop.global_position.x) <= 168.0:
			_shrine_hint_shown = true
			floating_text.spawn_text("破龛回春：+30 HP 并补满道具    /    护龛留印：保持完整走到出口", prop.global_position + Vector2(0.0, -150.0), Vector2(0.0, -34.0), Color(0.76, 1.0, 0.90), 17, 1.55, true)
		return


func _seal_bump(kind: StringName, amount: int = 1) -> void:
	_seal_stats[kind] = int(_seal_stats.get(kind, 0)) + amount


func get_seal_stat(kind: StringName) -> int:
	return int(_seal_stats.get(kind, 0))


func get_room_neutral_fire_ticks() -> int:
	return _room_neutral_fire_ticks


func get_current_wave_damage_taken() -> int:
	return _current_wave_player_damage


func get_room_items_used() -> int:
	return _room_items_used


func get_room_damage_events() -> int:
	return _room_damage_events


func _on_hazard_poise_broken(enemy: Node, source_allegiance: int) -> void:
	if not (chapter_active or trial_active):
		return
	if source_allegiance != HazardZone.Allegiance.NEUTRAL:
		return
	_seal_bump(&"fire_break", 1)
	if enemy is ChapterBoss:
		_seal_bump(&"fire_break_boss", 1)


func _on_player_projectile_hit(projectile: Node, target: Node, _world_pos: Vector2) -> void:
	if not (chapter_active or trial_active) or not (target is EnemyController):
		return
	if not (projectile is Projectile):
		return
	var proj := projectile as Projectile
	_seal_bump(&"deflect_hit", 1)
	if proj.source_tag == &"arrow_rain":
		_seal_bump(&"deflect_fall", 1)
	if proj.kind == Projectile.Kind.FEATHER_DART and target is ChapterBoss and (target as ChapterBoss).kind == ChapterBoss.Kind.KITE:
		_seal_bump(&"deflect_feather", 1)


func _on_player_burn_damaged(_who: Node, _damage: int, source_allegiance: int) -> void:
	if training_active:
		_training_note_damaged(_who)
		return
	if not (chapter_active or trial_active):
		return
	if source_allegiance == HazardZone.Allegiance.NEUTRAL:
		_room_neutral_fire_ticks += 1


func _on_player_damaged(_who: Node, damage: int) -> void:
	if training_active:
		if damage > 0:
			_training_note_damaged(_who)
		return
	if chapter_active or trial_active:
		_current_wave_player_damage += maxi(0, damage)
		_room_damage_events += 1


func _on_item_used(_actor: Node, _item_id: StringName, _remaining: int) -> void:
	if chapter_active or trial_active:
		_room_items_used += 1


func _on_blade_clashed(_who: Node, enemy: Node, _world_pos: Vector2) -> void:
	if training_active:
		# Sampled for 拆招谱 only; 描月 counting stays out of training.
		if enemy == _training_boss:
			_training_note_tag(TrainingLibrary.TAG_CLASH)
		return
	if chapter_active or trial_active:
		_seal_bump(&"blade_clash", 1)
	# Wave 5「描月」: count only deduplicated clashes vs a living Swordmaster boss
	# (the signal already gated heavy-attack / range / HitRegistry dedupe).
	if enemy is ChapterBoss:
		var b := enemy as ChapterBoss
		if b.kind == ChapterBoss.Kind.SWORDMASTER and b.state != EnemyController.State.DEAD \
			and b.get_parent() == enemy_container and not _moon_eclipse_done and not _moon_eclipse_pending:
			_moon_boss = b
			_moon_clash_count += 1
			if _moon_clash_count >= 3:
				_moon_eclipse_pending = true


func _on_hit_resolved(attacker: Node, target: Node, _effect: HitEffectData, move_id: StringName) -> void:
	if not (chapter_active or trial_active) or attacker != player or not (target is EnemyController):
		return
	if move_id == &"flash_counter" and (target as EnemyController).archetype == EnemyController.Archetype.SHADOW_RONIN:
		_seal_bump(&"dodge_counter_hit", 1)


func _player_on_l2_platform() -> bool:
	if player == null or current_room == null:
		return false
	var player_plane_y := DepthPlane.get_plane_y(player)
	if player_plane_y > FLOOR_Y - 220.0:
		return false
	for raw_plat: Variant in current_room.platforms:
		var plat: Dictionary = raw_plat
		var py := float(plat.get("y", PLATFORM_Y))
		if py > FLOOR_Y - 220.0:
			continue
		var px := float(plat.get("x", 0.0))
		var pw := float(plat.get("width", 200.0))
		if absf(player.global_position.x - px) <= pw * 0.5 + 24.0 and absf(player_plane_y - py) <= 32.0:
			return true
	return false


func _has_intact_shrine() -> bool:
	if prop_container == null:
		return false
	for child: Node in prop_container.get_children():
		if child is BreakableProp:
			var prop := child as BreakableProp
			if prop.prop_kind == BreakableProp.PropKind.TEA_SHRINE and not prop.broken:
				return true
	return false


func _evaluate_room_seal() -> bool:
	if not chapter_active or trial_active or current_room == null or current_room.seal_id == &"":
		return false
	var kind := current_room.seal_kind
	var target := current_room.seal_target
	var achieved := false
	match kind:
		&"pillar_break", &"deflect_hit", &"deflect_fall", &"deflect_feather", &"air_finisher", &"l2_air_finisher", &"dodge_counter_hit", &"fire_break_boss", &"blade_clash", &"twin_perfect":
			achieved = get_seal_stat(kind) >= target
		&"fire_break":
			achieved = get_seal_stat(&"fire_break") >= target and _room_neutral_fire_ticks == 0
		&"triple_no_fire":
			achieved = _room_neutral_fire_ticks == 0
		&"keep_shrine":
			achieved = _has_intact_shrine()
	if not achieved:
		return false
	var newly := ChallengeLedger.award_stage_seal(current_room.seal_id)
	CombatDirector.seal_unlocked.emit(current_room.seal_id, current_room.seal_title)
	if floating_text != null:
		floating_text.spawn_text("%s关印 · %s" % ["新获" if newly else "再得", current_room.seal_title], player.global_position + Vector2(0.0, -142.0), Vector2(0.0, -42.0), Color(1.0, 0.86, 0.46), 18, 1.0, true)
	return true


func _spawn_enemy(kind: EnemyController.Archetype, pos: Vector2, enemy := EnemyController.new(), opts: Dictionary = {}) -> EnemyController:
	enemy.archetype = kind
	enemy.target_player = player
	enemy.slash_vfx = slash_vfx
	enemy.afterimage_pool = afterimage_pool
	enemy.prop_container = prop_container
	enemy.projectile_container = projectile_container
	enemy.arena_half_width = _current_half_width
	enemy.plane_bounds = plane_bounds
	var spawn_z := DepthPlane.clamp_z(float(opts.get("z", 0.0)))
	enemy.global_position = Vector2(pos.x, pos.y + spawn_z)
	enemy_container.add_child(enemy)
	enemy.configure_archetype(kind, pos, bool(opts.get("bounty", false)), spawn_z)
	if StringName(opts.get("role", &"")) == &"arrow_caller":
		enemy.is_arrow_caller = true
	if slash_vfx != null:
		slash_vfx.spawn_spawn_smoke(enemy.global_position)
	return enemy


func reset_arena(wave_id: int = 0, update_bgm: bool = true, chapter_id: StringName = ChapterLibrary.DEFAULT_CHAPTER_ID) -> void:
	_clear_training_state()
	_reset_crimson_arena_state(false)
	if wave_id >= 1 and wave_id <= BOSS_RUSH_SOLO_MODE_BASE + BOSS_RUSH_ORDER.size() - 1:
		_current_wave = wave_id
	CombatDirector.reset_arena_state()
	impact_overlay.clear_all()
	slash_vfx.clear_all()
	afterimage_pool.clear_all()
	weapon_trail.clear_all()
	floating_text.clear_all()
	_clear_container(projectile_container)
	_clear_container(hazard_container)
	_clear_borrow_state()
	if _current_wave == 9:
		start_chapter_campaign(0, chapter_id)
	elif _current_wave == 5:
		start_combat_gauntlet()
	elif _current_wave >= BOSS_RUSH_MODE and _current_wave <= BOSS_RUSH_SOLO_MODE_BASE + BOSS_RUSH_ORDER.size() - 1:
		start_boss_rush(_current_wave)
	else:
		_gauntlet_active = false
		_ensure_default_arena_layout()
		player.reset_to_spawn(PLAYER_SPAWN)
		player.ultimate_gauge = 100.0
		camera_rig.snap_to_target()
		spawn_wave(_current_wave, update_bgm)
	apply_selected_battlefield_map()


func apply_selected_battlefield_map() -> void:
	## Switches only the environment presentation. Combatants, room geometry,
	## time scale, hazards and progression are intentionally left untouched.
	if arena_grid != null:
		arena_grid.refresh_battlefield_map()
