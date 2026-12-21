class_name MoveLibrary
extends RefCounted

## Canonical 13-move catalog and ComboGraphData matching
## project-docs/iterations/战斗系统与测试场方案/2026-12-21-战斗系统与场景架构设计.md.

const MOVES_DIR := "res://data/moves/"
const COMBO_GRAPH_PATH := "res://data/combos/player_combo_graph.tres"


static func load_or_build_moves() -> Dictionary:
	var moves: Dictionary = {}
	var built := build_default_moves()
	for move_id: StringName in built.keys():
		var path := "%s%s.tres" % [MOVES_DIR, String(move_id)]
		if ResourceLoader.exists(path):
			var loaded := ResourceLoader.load(path)
			if loaded is MoveData:
				moves[move_id] = loaded
				continue
		moves[move_id] = built[move_id]
	return moves


static func load_or_build_combo_graph() -> ComboGraphData:
	if ResourceLoader.exists(COMBO_GRAPH_PATH):
		var loaded := ResourceLoader.load(COMBO_GRAPH_PATH)
		if loaded is ComboGraphData:
			return loaded
	return build_default_combo_graph()


static func export_all_to_disk() -> int:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(MOVES_DIR))
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://data/combos/"))

	var moves := build_default_moves()
	var count := 0
	for move_id: StringName in moves.keys():
		var path := "%s%s.tres" % [MOVES_DIR, String(move_id)]
		var err := ResourceSaver.save(moves[move_id], path)
		if err != OK:
			push_error("Failed saving move %s: %d" % [path, err])
		else:
			count += 1

	var graph := build_default_combo_graph()
	var graph_err := ResourceSaver.save(graph, COMBO_GRAPH_PATH)
	if graph_err != OK:
		push_error("Failed saving combo graph %s: %d" % [COMBO_GRAPH_PATH, graph_err])
	return count


static func _make_segment(
	seg_idx: int,
	start_f: int,
	end_f: int,
	offset: Vector2,
	size: Vector2,
	effect: HitEffectData
) -> HitboxSegmentData:
	var seg := HitboxSegmentData.new()
	seg.segment_index = seg_idx
	seg.start_frame = start_f
	seg.end_frame = end_f
	seg.box_offset = offset
	seg.box_size = size
	seg.effect = effect
	return seg


static func _make_effect(cfg: Dictionary) -> HitEffectData:
	var ef := HitEffectData.new()
	for k: String in cfg.keys():
		ef.set(k, cfg[k])
	return ef


static func build_default_moves() -> Dictionary:
	var moves: Dictionary = {}

	# 1. ground_x1: 地面轻一（横斩）
	var m := MoveData.new()
	m.move_id = &"ground_x1"
	m.display_name = "地面轻一·横斩"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 10
	m.cancel_window_start = 5
	m.cancel_window_end = 13
	m.dash_cancel_start = 5
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(120.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(64.0, -52.0), Vector2(104.0, 56.0), _make_effect({
		"damage": 10, "poise_damage": 8, "hitstun_frames": 15, "hitstop_frames": 2,
		"ground_knockback": Vector2(80.0, 0.0), "air_knockback": Vector2(60.0, -210.0),
		"camera_shake_trauma": 0.14, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 2. ground_x2: 地面轻二（斜挑）
	m = MoveData.new()
	m.move_id = &"ground_x2"
	m.display_name = "地面轻二·斜挑"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 11
	m.cancel_window_start = 5
	m.cancel_window_end = 14
	m.dash_cancel_start = 5
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(140.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"light_up"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(68.0, -60.0), Vector2(110.0, 74.0), _make_effect({
		"damage": 12, "poise_damage": 10, "hitstun_frames": 16, "hitstop_frames": 2,
		"ground_knockback": Vector2(90.0, 0.0), "air_knockback": Vector2(65.0, -220.0),
		"camera_shake_trauma": 0.16, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 3. ground_x3: 地面轻三（突刺）
	m = MoveData.new()
	m.move_id = &"ground_x3"
	m.display_name = "地面轻三·突刺"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 6
	m.active_frames = 4
	m.recovery_frames = 15
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 9
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(260.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light_thrust"
	m.hitbox_segments = [_make_segment(0, 6, 9, Vector2(82.0, -52.0), Vector2(132.0, 56.0), _make_effect({
		"damage": 18, "poise_damage": 16, "hitstun_frames": 18, "hitstop_frames": 4,
		"ground_knockback": Vector2(260.0, -90.0), "air_knockback": Vector2(240.0, -160.0),
		"camera_shake_trauma": 0.28, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 4. ground_launcher_xy: 轻重挑空斩 (X -> Y)
	m = MoveData.new()
	m.move_id = &"ground_launcher_xy"
	m.display_name = "轻重挑空斩 (X->Y)"
	m.category = MoveData.MoveCategory.LAUNCHER
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 6
	m.active_frames = 4
	m.recovery_frames = 16
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 9
	m.jump_cancel_on_hit = true
	m.auto_chase_on_hold = true
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(90.0, -110.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"launcher"
	m.hitbox_segments = [_make_segment(0, 6, 9, Vector2(68.0, -76.0), Vector2(114.0, 118.0), _make_effect({
		"damage": 16, "poise_damage": 20, "hitstun_frames": 22, "hitstop_frames": 6,
		"ground_knockback": Vector2(70.0, 0.0), "air_knockback": Vector2(70.0, -340.0),
		"is_launcher": true, "launch_velocity": Vector2(70.0, -580.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.42, "hit_flash_frames": 2, "camera_lift_bias": -48.0,
	}))]
	moves[m.move_id] = m

	# 5. ground_breaker_xxy: 破韧重劈 (X -> X -> Y)
	m = MoveData.new()
	m.move_id = &"ground_breaker_xxy"
	m.display_name = "破韧重劈 (X->X->Y)"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 9
	m.active_frames = 4
	m.recovery_frames = 18
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 12
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(180.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"heavy"
	m.hitbox_segments = [_make_segment(0, 9, 12, Vector2(82.0, -64.0), Vector2(138.0, 94.0), _make_effect({
		"damage": 28, "poise_damage": 45, "hitstun_frames": 24, "hitstop_frames": 6,
		"ground_knockback": Vector2(320.0, -120.0), "air_knockback": Vector2(300.0, -180.0),
		"camera_shake_trauma": 0.48, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 6. ground_heavy_y: 独立重斩 (Y)
	m = MoveData.new()
	m.move_id = &"ground_heavy_y"
	m.display_name = "独立重斩"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 10
	m.active_frames = 4
	m.recovery_frames = 18
	m.cancel_window_start = 12
	m.cancel_window_end = 19
	m.dash_cancel_start = 13
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(160.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"heavy"
	m.hitbox_segments = [_make_segment(0, 10, 13, Vector2(78.0, -60.0), Vector2(128.0, 86.0), _make_effect({
		"damage": 26, "poise_damage": 40, "hitstun_frames": 22, "hitstop_frames": 5,
		"ground_knockback": Vector2(220.0, -80.0), "air_knockback": Vector2(220.0, -160.0),
		"camera_shake_trauma": 0.38, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 7. dash_pierce_x: 瞬步突进刺 (Dash + X)
	m = MoveData.new()
	m.move_id = &"dash_pierce_x"
	m.display_name = "瞬步突进刺"
	m.category = MoveData.MoveCategory.DASH_ATTACK
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.startup_frames = 5
	m.active_frames = 4
	m.recovery_frames = 13
	m.cancel_window_start = 7
	m.cancel_window_end = 14
	m.dash_cancel_start = 8
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(420.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light_thrust"
	m.hitbox_segments = [_make_segment(0, 5, 8, Vector2(78.0, -52.0), Vector2(130.0, 54.0), _make_effect({
		"damage": 14, "poise_damage": 14, "hitstun_frames": 16, "hitstop_frames": 3,
		"ground_knockback": Vector2(120.0, 0.0), "air_knockback": Vector2(120.0, -210.0),
		"camera_shake_trauma": 0.22, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 8. air_x1: 空中轻一（空横斩）
	m = MoveData.new()
	m.move_id = &"air_x1"
	m.display_name = "空中轻一·空横斩"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 10
	m.cancel_window_start = 5
	m.cancel_window_end = 13
	m.dash_cancel_start = 5
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(50.0, -120.0)
	m.self_gravity_scale = 0.25
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(66.0, -52.0), Vector2(114.0, 78.0), _make_effect({
		"damage": 10, "poise_damage": 8, "hitstun_frames": 16, "hitstop_frames": 2,
		"ground_knockback": Vector2(60.0, 0.0), "air_knockback": Vector2(60.0, -240.0),
		"juggle_cost": 1, "camera_shake_trauma": 0.16, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 9. air_x2: 空中轻二（交叉斩）
	m = MoveData.new()
	m.move_id = &"air_x2"
	m.display_name = "空中轻二·交叉斩"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 11
	m.cancel_window_start = 5
	m.cancel_window_end = 14
	m.dash_cancel_start = 5
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(55.0, -105.0)
	m.self_gravity_scale = 0.25
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"light_up"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(68.0, -56.0), Vector2(118.0, 84.0), _make_effect({
		"damage": 12, "poise_damage": 10, "hitstun_frames": 17, "hitstop_frames": 3,
		"ground_knockback": Vector2(70.0, 0.0), "air_knockback": Vector2(70.0, -230.0),
		"juggle_cost": 1, "camera_shake_trauma": 0.20, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 10. air_x3: 空中轻三（回旋踢）
	m = MoveData.new()
	m.move_id = &"air_x3"
	m.display_name = "空中轻三·回旋踢"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.startup_frames = 6
	m.active_frames = 4
	m.recovery_frames = 14
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 9
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(120.0, -70.0)
	m.self_gravity_scale = 0.45
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light_thrust"
	m.hitbox_segments = [_make_segment(0, 6, 9, Vector2(76.0, -54.0), Vector2(128.0, 80.0), _make_effect({
		"damage": 18, "poise_damage": 16, "hitstun_frames": 20, "hitstop_frames": 4,
		"ground_knockback": Vector2(360.0, -120.0), "air_knockback": Vector2(380.0, -140.0),
		"juggle_cost": 2, "camera_shake_trauma": 0.34, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 11. air_slam_y: 滞空坠地重劈
	m = MoveData.new()
	m.move_id = &"air_slam_y"
	m.display_name = "滞空坠地重劈 (Air Y)"
	m.category = MoveData.MoveCategory.AIR_SLAM
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.startup_frames = 7
	m.active_frames = 5
	m.recovery_frames = 14
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 11
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(160.0, 680.0)
	m.self_gravity_scale = 1.6
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"slam"
	m.hitbox_segments = [_make_segment(0, 7, 11, Vector2(72.0, -40.0), Vector2(132.0, 118.0), _make_effect({
		"damage": 28, "poise_damage": 32, "hitstun_frames": 24, "hitstop_frames": 8,
		"ground_knockback": Vector2(140.0, 0.0), "air_knockback": Vector2(140.0, 780.0),
		"is_ground_slam": true, "slam_velocity": Vector2(140.0, 780.0), "juggle_cost": 2,
		"camera_shake_trauma": 0.65, "hit_flash_frames": 2, "camera_zoom_punch": 0.06,
	}))]
	moves[m.move_id] = m

	# 12. air_helm_y: 兜割急坠劈
	m = MoveData.new()
	m.move_id = &"air_helm_y"
	m.display_name = "兜割急坠劈"
	m.category = MoveData.MoveCategory.AIR_SLAM
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.startup_frames = 8
	m.active_frames = 20
	m.recovery_frames = 12
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 14
	m.allow_whiff_chain = false
	m.sustain_until_land = true
	m.self_impulse = Vector2(80.0, 860.0)
	m.self_gravity_scale = 1.8
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"slam"
	m.hitbox_segments = [_make_segment(0, 8, 27, Vector2(56.0, -34.0), Vector2(114.0, 110.0), _make_effect({
		"damage": 24, "poise_damage": 30, "hitstun_frames": 22, "hitstop_frames": 6,
		"ground_knockback": Vector2(120.0, 0.0), "air_knockback": Vector2(110.0, 760.0),
		"is_ground_slam": true, "slam_velocity": Vector2(110.0, 760.0), "juggle_cost": 2,
		"camera_shake_trauma": 0.55, "hit_flash_frames": 2, "camera_zoom_punch": 0.05,
	}))]
	moves[m.move_id] = m

	# 13. flash_counter: 极限一闪反击
	m = MoveData.new()
	m.move_id = &"flash_counter"
	m.display_name = "极限一闪反击"
	m.category = MoveData.MoveCategory.FLASH_COUNTER
	m.required_air_state = MoveData.AirState.ANY
	m.startup_frames = 3
	m.active_frames = 4
	m.recovery_frames = 10
	m.cancel_window_start = 6
	m.cancel_window_end = 12
	m.dash_cancel_start = 7
	m.allow_whiff_chain = true
	m.invuln_during_active = true
	m.self_impulse = Vector2(540.0, 0.0)
	m.self_gravity_scale = 0.1
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"flash_counter"
	m.hitbox_segments = [_make_segment(0, 3, 6, Vector2(90.0, -54.0), Vector2(190.0, 76.0), _make_effect({
		"damage": 34, "poise_damage": 65, "hitstun_frames": 26, "hitstop_frames": 9,
		"ground_knockback": Vector2(140.0, 0.0), "air_knockback": Vector2(140.0, -240.0),
		"camera_shake_trauma": 0.72, "hit_flash_frames": 3, "camera_zoom_punch": 0.07,
	}))]
	moves[m.move_id] = m

	return moves


static func _edge(
	from_id: StringName,
	action: StringName,
	to_id: StringName,
	air: MoveData.AirState,
	dir: ComboEdge.DirectionFilter = ComboEdge.DirectionFilter.ANY,
	hit_req: bool = false,
	dash_req: bool = false,
	prio: int = 0
) -> ComboEdge:
	var e := ComboEdge.new()
	e.from_move_id = from_id
	e.input_action = action
	e.to_move_id = to_id
	e.air_state = air
	e.direction_filter = dir
	e.require_hit_confirm = hit_req
	e.require_dash_state = dash_req
	e.priority = prio
	return e


static func build_default_combo_graph() -> ComboGraphData:
	var g := ComboGraphData.new()
	var G := MoveData.AirState.GROUND_ONLY
	var A := MoveData.AirState.AIR_ONLY
	var ANY := ComboEdge.DirectionFilter.ANY
	var DOWN := ComboEdge.DirectionFilter.DOWN

	g.edges = [
		# Ground openers
		_edge(&"NONE", &"attack_light", &"dash_pierce_x", G, ANY, false, true, 10),
		_edge(&"NONE", &"attack_light", &"ground_x1", G, ANY, false, false, 0),
		_edge(&"NONE", &"attack_heavy", &"ground_heavy_y", G, ANY, false, false, 0),

		# Ground light/heavy branching (X -> Y Launcher!)
		_edge(&"ground_x1", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ground_x1", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"ground_x2", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"ground_x2", &"attack_heavy", &"ground_breaker_xxy", G, ANY, false, false, 10),
		_edge(&"dash_pierce_x", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"dash_pierce_x", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),

		# Flash counter follow-up into launcher
		_edge(&"flash_counter", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"flash_counter", &"attack_light", &"ground_x2", G, ANY, false, false, 0),

		# Air openers & aerial mini-combo (Air X -> X -> Y Slam!)
		_edge(&"NONE", &"attack_light", &"air_x1", A, ANY, false, false, 0),
		_edge(&"NONE", &"attack_heavy", &"air_helm_y", A, DOWN, false, false, 10),
		_edge(&"NONE", &"attack_heavy", &"air_helm_y", A, ANY, false, false, 0),
		_edge(&"air_x1", &"attack_light", &"air_x2", A, ANY, false, false, 0),
		_edge(&"air_x1", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"air_x2", &"attack_light", &"air_x3", A, ANY, false, false, 0),
		_edge(&"air_x2", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
	]
	return g
