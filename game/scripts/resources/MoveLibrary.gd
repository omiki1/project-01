class_name MoveLibrary
extends RefCounted

## Expanded 30-move high-speed 2D ACT catalog and ComboGraphData.
## Covers 5-hit ground chains, 4-hit Moon-Rend Barrage, 3-hit heavy crushers,
## armor-pierce ascend, tempest execution, 4-hit aerial phantom cross, cyclone re-lift,
## twin dash lunge, Iaido aftershock, OTG sweep, and 2-hit Flash Counter.

const MOVES_DIR := "res://data/moves/"
const COMBO_GRAPH_PATH := "res://data/combos/player_combo_graph.tres"
const EXPECTED_MOVE_COUNT := 42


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


## Sum damage/poise over a move's hitbox segments. Loaded .tres resources
## already carry HitEffectData defaults for omitted fields, so summing the
## live effect values matches the U6 "default + override" audit口径.
static func get_move_totals(move_id: StringName, moves: Dictionary) -> Dictionary:
	var out := {"damage": 0, "poise": 0, "hits": 0}
	var mv: MoveData = moves.get(move_id, null)
	if mv == null:
		return out
	for seg: HitboxSegmentData in mv.hitbox_segments:
		out["hits"] = int(out["hits"]) + 1
		if seg.effect != null:
			out["damage"] = int(out["damage"]) + seg.effect.damage
			out["poise"] = int(out["poise"]) + seg.effect.poise_damage
	return out


static func get_move_damage(move_id: StringName, moves: Dictionary) -> int:
	return int(get_move_totals(move_id, moves)["damage"])


static func get_move_poise_damage(move_id: StringName, moves: Dictionary) -> int:
	return int(get_move_totals(move_id, moves)["poise"])


## Scroll grouping: "skill" / "ult" / "air" / "special" (dash & flash counter)
## / "ground". Slot skills and ultimates group regardless of air state.
static func classify_move(move_id: StringName, mv: MoveData) -> StringName:
	var sid := String(move_id)
	if sid.begins_with("skill_"):
		return &"skill"
	if sid.begins_with("ult_"):
		return &"ult"
	if mv == null:
		return &"ground"
	if mv.category in [MoveData.MoveCategory.DASH_ATTACK, MoveData.MoveCategory.FLASH_COUNTER]:
		return &"special"
	if mv.required_air_state == MoveData.AirState.AIR_ONLY:
		return &"air"
	return &"ground"


## One-line定位备注 shown under a move on the scroll ("" = none).
static func get_move_note(move_id: StringName) -> String:
	match String(move_id):
		"ground_x5":
			# U6 audit: 28 damage but only 12 poise (less than 轻四's 22), and
			# ground lights suffer a 0.45 poise multiplier vs heavy armor.
			return "轻五·绝影裂空斩为纯伤害收尾：削韧低，对重甲削韧有限"
		_:
			return ""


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

	# 1. ground_x1: 地面轻一·疾风横斩
	var m := MoveData.new()
	m.move_id = &"ground_x1"
	m.display_name = "轻一·疾风横斩"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_FORWARD
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 10
	m.cancel_window_start = 5
	m.cancel_window_end = 14
	m.dash_cancel_start = 4
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(145.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(66.0, -52.0), Vector2(108.0, 58.0), _make_effect({
		"damage": 10, "poise_damage": 8, "hitstun_frames": 15, "hitstop_frames": 2,
		"ground_knockback": Vector2(78.0, 0.0), "air_knockback": Vector2(60.0, -210.0),
		"camera_shake_trauma": 0.14, "camera_punch_px": 5.0, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 2. ground_x2: 地面轻二·反手斜挑
	m = MoveData.new()
	m.move_id = &"ground_x2"
	m.display_name = "轻二·反手斜挑"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 11
	m.cancel_window_start = 5
	m.cancel_window_end = 15
	m.dash_cancel_start = 4
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(165.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"light_up"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(70.0, -60.0), Vector2(114.0, 76.0), _make_effect({
		"damage": 12, "poise_damage": 10, "hitstun_frames": 16, "hitstop_frames": 2,
		"ground_knockback": Vector2(88.0, 0.0), "air_knockback": Vector2(65.0, -220.0),
		"camera_shake_trauma": 0.16, "camera_punch_px": 6.0, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 3. ground_x3: 地面轻三·疾风二连刺 (2-hit multi-segment!)
	m = MoveData.new()
	m.move_id = &"ground_x3"
	m.display_name = "轻三·疾风二连刺"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.THRUST
	m.startup_frames = 5
	m.active_frames = 8
	m.recovery_frames = 12
	m.cancel_window_start = 10
	m.cancel_window_end = 19
	m.dash_cancel_start = 6
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(240.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light_thrust"
	m.hitbox_segments = [
		_make_segment(0, 5, 7, Vector2(78.0, -52.0), Vector2(126.0, 56.0), _make_effect({
			"damage": 9, "poise_damage": 8, "hitstun_frames": 16, "hitstop_frames": 2,
			"ground_knockback": Vector2(85.0, 0.0), "air_knockback": Vector2(75.0, -190.0),
			"camera_shake_trauma": 0.16, "camera_punch_px": 6.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 9, 12, Vector2(86.0, -54.0), Vector2(138.0, 62.0), _make_effect({
			"damage": 12, "poise_damage": 12, "hitstun_frames": 18, "hitstop_frames": 3,
			"ground_knockback": Vector2(160.0, -40.0), "air_knockback": Vector2(180.0, -170.0),
			"camera_shake_trauma": 0.24, "camera_punch_px": 9.0, "hit_flash_frames": 2,
		})),
	]
	moves[m.move_id] = m

	# 4. ground_x4: 地面轻四·旋影收刀斩 (Wall-bounce finisher!)
	m = MoveData.new()
	m.move_id = &"ground_x4"
	m.display_name = "轻四·旋影收刀斩"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 6
	m.active_frames = 4
	m.recovery_frames = 14
	m.cancel_window_start = 8
	m.cancel_window_end = 18
	m.dash_cancel_start = 8
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(280.0, 0.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"whirlwind"
	m.hitbox_segments = [_make_segment(0, 6, 9, Vector2(72.0, -56.0), Vector2(154.0, 74.0), _make_effect({
		"damage": 22, "poise_damage": 22, "hitstun_frames": 22, "hitstop_frames": 5,
		"ground_knockback": Vector2(440.0, -135.0), "air_knockback": Vector2(460.0, -160.0),
		"causes_wall_bounce": true, "camera_shake_trauma": 0.42, "camera_punch_px": 14.0,
		"hit_flash_frames": 2, "camera_zoom_punch": 0.04,
	}))]
	moves[m.move_id] = m

	# 5. ground_launcher_xy: 轻重挑空斩 (X -> Y)
	m = MoveData.new()
	m.move_id = &"ground_launcher_xy"
	m.display_name = "轻重挑空·升龙斩"
	m.category = MoveData.MoveCategory.LAUNCHER
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 6
	m.active_frames = 4
	m.recovery_frames = 15
	m.cancel_window_start = 10
	m.cancel_window_end = 21
	m.dash_cancel_start = 8
	m.jump_cancel_on_hit = true
	m.auto_chase_on_hold = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(105.0, -110.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"launcher"
	m.hitbox_segments = [_make_segment(0, 6, 9, Vector2(68.0, -78.0), Vector2(118.0, 122.0), _make_effect({
		"damage": 16, "poise_damage": 20, "hitstun_frames": 22, "hitstop_frames": 6,
		"ground_knockback": Vector2(70.0, 0.0), "air_knockback": Vector2(70.0, -340.0),
		"is_launcher": true, "launch_velocity": Vector2(70.0, -585.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.44, "camera_punch_px": 10.0, "hit_flash_frames": 2,
		"camera_zoom_punch": 0.03, "camera_lift_bias": -48.0,
	}))]
	moves[m.move_id] = m

	# 6. ground_upper_up_y: 直挑·瞬影升龙 (W + K / Up + Y — ICEY 激发 style auto-rise!)
	m = MoveData.new()
	m.move_id = &"ground_upper_up_y"
	m.display_name = "直挑·瞬影升龙"
	m.category = MoveData.MoveCategory.LAUNCHER
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 7
	m.active_frames = 5
	m.recovery_frames = 12
	m.cancel_window_start = 10
	m.cancel_window_end = 18
	m.dash_cancel_start = 9
	m.jump_cancel_on_hit = true
	m.auto_rise_with_launch = true
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(120.0, -605.0)
	m.self_gravity_scale = 0.72
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"launcher"
	m.hitbox_segments = [_make_segment(0, 7, 11, Vector2(58.0, -80.0), Vector2(116.0, 132.0), _make_effect({
		"damage": 18, "poise_damage": 22, "hitstun_frames": 22, "hitstop_frames": 6,
		"ground_knockback": Vector2(65.0, 0.0), "air_knockback": Vector2(65.0, -350.0),
		"is_launcher": true, "launch_velocity": Vector2(68.0, -595.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.46, "camera_punch_px": 12.0, "hit_flash_frames": 2,
		"camera_zoom_punch": 0.04, "camera_lift_bias": -54.0,
	}))]
	moves[m.move_id] = m

	# 7. ground_breaker_xxy: 破韧重劈 (X -> X -> Y)
	m = MoveData.new()
	m.move_id = &"ground_breaker_xxy"
	m.display_name = "破韧·裂地重劈"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_FORWARD
	m.startup_frames = 9
	m.active_frames = 4
	m.recovery_frames = 16
	m.cancel_window_start = 11
	m.cancel_window_end = 22
	m.dash_cancel_start = 11
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(210.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"heavy"
	m.hitbox_segments = [_make_segment(0, 9, 12, Vector2(84.0, -64.0), Vector2(142.0, 98.0), _make_effect({
		"damage": 30, "poise_damage": 48, "hitstun_frames": 24, "hitstop_frames": 7,
		"ground_knockback": Vector2(360.0, -125.0), "air_knockback": Vector2(340.0, -180.0),
		"causes_wall_bounce": true, "camera_shake_trauma": 0.54, "camera_punch_px": 16.0,
		"hit_flash_frames": 2, "camera_zoom_punch": 0.05,
	}))]
	moves[m.move_id] = m

	# 8. ground_flurry_xxxy: 乱舞·疾风三连居合 (X -> X -> X -> Y — 3-hit blazing flurry!)
	m = MoveData.new()
	m.move_id = &"ground_flurry_xxxy"
	m.display_name = "乱舞·三连居合"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 6
	m.active_frames = 12
	m.recovery_frames = 15
	m.cancel_window_start = 15
	m.cancel_window_end = 26
	m.dash_cancel_start = 16
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(340.0, 0.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"flurry"
	m.hitbox_segments = [
		_make_segment(0, 6, 8, Vector2(86.0, -58.0), Vector2(148.0, 80.0), _make_effect({
			"damage": 11, "poise_damage": 14, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(60.0, 0.0), "air_knockback": Vector2(50.0, -180.0),
			"pull_inward": true, "camera_shake_trauma": 0.18, "camera_punch_px": 6.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 10, 12, Vector2(90.0, -60.0), Vector2(154.0, 84.0), _make_effect({
			"damage": 12, "poise_damage": 14, "hitstun_frames": 18, "hitstop_frames": 3,
			"ground_knockback": Vector2(70.0, 0.0), "air_knockback": Vector2(55.0, -190.0),
			"pull_inward": true, "camera_shake_trauma": 0.24, "camera_punch_px": 8.0, "hit_flash_frames": 1,
		})),
		_make_segment(2, 14, 17, Vector2(98.0, -62.0), Vector2(168.0, 92.0), _make_effect({
			"damage": 22, "poise_damage": 26, "hitstun_frames": 24, "hitstop_frames": 7,
			"ground_knockback": Vector2(460.0, -150.0), "air_knockback": Vector2(480.0, -180.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.58, "camera_punch_px": 18.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.06,
		})),
	]
	moves[m.move_id] = m

	# 9. ground_heavy_y: 独立重斩·霸刀横扫
	m = MoveData.new()
	m.move_id = &"ground_heavy_y"
	m.display_name = "重斩·霸刀横扫"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_FORWARD
	m.startup_frames = 9
	m.active_frames = 4
	m.recovery_frames = 16
	m.cancel_window_start = 11
	m.cancel_window_end = 18
	m.dash_cancel_start = 11
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(180.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"heavy"
	m.hitbox_segments = [_make_segment(0, 9, 12, Vector2(80.0, -60.0), Vector2(134.0, 88.0), _make_effect({
		"damage": 26, "poise_damage": 40, "hitstun_frames": 22, "hitstop_frames": 5,
		"ground_knockback": Vector2(240.0, -85.0), "air_knockback": Vector2(240.0, -165.0),
		"camera_shake_trauma": 0.40, "camera_punch_px": 12.0, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 10. ground_iaido_hold_y: 蓄力·瞬狱居合拔刀斩 (Hold K / Y >= 18f & release!)
	m = MoveData.new()
	m.move_id = &"ground_iaido_hold_y"
	m.display_name = "蓄力·瞬狱拔刀斩"
	m.category = MoveData.MoveCategory.CHARGED_IAIDO
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 4
	m.active_frames = 6
	m.recovery_frames = 14
	m.cancel_window_start = 9
	m.cancel_window_end = 22
	m.dash_cancel_start = 9
	m.invuln_during_active = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(620.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"iaido_beam"
	m.hitbox_segments = [
		_make_segment(0, 4, 7, Vector2(150.0, -56.0), Vector2(340.0, 82.0), _make_effect({
			"damage": 38, "poise_damage": 65, "hitstun_frames": 28, "hitstop_frames": 9,
			"ground_knockback": Vector2(380.0, -150.0), "air_knockback": Vector2(380.0, -210.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.78, "camera_punch_px": 22.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.08,
		})),
	]
	moves[m.move_id] = m

	# 11. ground_low_sweep: 扫地·逆浪低斩 (S + K / Down + Y — OTG pickup!)
	m = MoveData.new()
	m.move_id = &"ground_low_sweep"
	m.display_name = "扫地·逆浪低斩"
	m.category = MoveData.MoveCategory.OTG_SWEEP
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.LOW_SLIDE
	m.startup_frames = 6
	m.active_frames = 4
	m.recovery_frames = 13
	m.cancel_window_start = 9
	m.cancel_window_end = 16
	m.dash_cancel_start = 8
	m.jump_cancel_on_hit = true
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(290.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"otg_sweep"
	m.hitbox_segments = [_make_segment(0, 6, 9, Vector2(76.0, -26.0), Vector2(138.0, 52.0), _make_effect({
		"damage": 16, "poise_damage": 18, "hitstun_frames": 20, "hitstop_frames": 5,
		"ground_knockback": Vector2(95.0, -340.0), "air_knockback": Vector2(85.0, -300.0),
		"is_launcher": true, "launch_velocity": Vector2(80.0, -440.0), "juggle_cost": 1,
		"hits_otg": true, "camera_shake_trauma": 0.34, "camera_punch_px": 10.0, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 12. dash_pierce_x: 瞬步·穿云突刺 (Dash + X)
	m = MoveData.new()
	m.move_id = &"dash_pierce_x"
	m.display_name = "瞬步·穿云突刺"
	m.category = MoveData.MoveCategory.DASH_ATTACK
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.THRUST
	m.startup_frames = 4
	m.active_frames = 4
	m.recovery_frames = 12
	m.cancel_window_start = 6
	m.cancel_window_end = 15
	m.dash_cancel_start = 7
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(460.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light_thrust"
	m.hitbox_segments = [_make_segment(0, 4, 7, Vector2(80.0, -52.0), Vector2(136.0, 56.0), _make_effect({
		"damage": 14, "poise_damage": 14, "hitstun_frames": 17, "hitstop_frames": 3,
		"ground_knockback": Vector2(115.0, 0.0), "air_knockback": Vector2(115.0, -210.0),
		"camera_shake_trauma": 0.24, "camera_punch_px": 9.0, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 13. dash_cyclone_y: 瞬步·回旋破阵斩 (Dash + Y — 2-hit crowd spin!)
	m = MoveData.new()
	m.move_id = &"dash_cyclone_y"
	m.display_name = "瞬步·回旋破阵"
	m.category = MoveData.MoveCategory.DASH_ATTACK
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 5
	m.active_frames = 8
	m.recovery_frames = 14
	m.cancel_window_start = 11
	m.cancel_window_end = 19
	m.dash_cancel_start = 10
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(420.0, 0.0)
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"whirlwind"
	m.hitbox_segments = [
		_make_segment(0, 5, 8, Vector2(52.0, -56.0), Vector2(146.0, 82.0), _make_effect({
			"damage": 14, "poise_damage": 20, "hitstun_frames": 18, "hitstop_frames": 3,
			"ground_knockback": Vector2(110.0, 0.0), "air_knockback": Vector2(110.0, -210.0),
			"camera_shake_trauma": 0.28, "camera_punch_px": 10.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 9, 12, Vector2(68.0, -58.0), Vector2(158.0, 86.0), _make_effect({
			"damage": 18, "poise_damage": 26, "hitstun_frames": 22, "hitstop_frames": 5,
			"ground_knockback": Vector2(310.0, -110.0), "air_knockback": Vector2(310.0, -170.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.44, "camera_punch_px": 14.0,
			"hit_flash_frames": 2, "camera_zoom_punch": 0.04,
		})),
	]
	moves[m.move_id] = m

	# 14. air_x1: 空一·浮光横斩
	m = MoveData.new()
	m.move_id = &"air_x1"
	m.display_name = "空一·浮光横斩"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_FORWARD
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 10
	m.cancel_window_start = 5
	m.cancel_window_end = 14
	m.dash_cancel_start = 4
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(58.0, -135.0)
	m.self_gravity_scale = 0.20
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"light"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(68.0, -52.0), Vector2(120.0, 84.0), _make_effect({
		"damage": 10, "poise_damage": 8, "hitstun_frames": 16, "hitstop_frames": 2,
		"ground_knockback": Vector2(60.0, 0.0), "air_knockback": Vector2(58.0, -245.0),
		"juggle_cost": 1, "camera_shake_trauma": 0.16, "camera_punch_px": 5.0, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 15. air_x2: 空二·交叉逆斩
	m = MoveData.new()
	m.move_id = &"air_x2"
	m.display_name = "空二·交叉逆斩"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 4
	m.active_frames = 3
	m.recovery_frames = 11
	m.cancel_window_start = 5
	m.cancel_window_end = 15
	m.dash_cancel_start = 4
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(62.0, -115.0)
	m.self_gravity_scale = 0.20
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"light_up"
	m.hitbox_segments = [_make_segment(0, 4, 6, Vector2(70.0, -56.0), Vector2(124.0, 88.0), _make_effect({
		"damage": 12, "poise_damage": 10, "hitstun_frames": 17, "hitstop_frames": 3,
		"ground_knockback": Vector2(68.0, 0.0), "air_knockback": Vector2(65.0, -235.0),
		"juggle_cost": 1, "camera_shake_trauma": 0.20, "camera_punch_px": 7.0, "hit_flash_frames": 1,
	}))]
	moves[m.move_id] = m

	# 16. air_x3: 空三·疾风旋踢 (Wall-bounce aerial blowback!)
	m = MoveData.new()
	m.move_id = &"air_x3"
	m.display_name = "空三·疾风旋踢"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 5
	m.active_frames = 4
	m.recovery_frames = 13
	m.cancel_window_start = 7
	m.cancel_window_end = 16
	m.dash_cancel_start = 8
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(125.0, -75.0)
	m.self_gravity_scale = 0.40
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"whirlwind"
	m.hitbox_segments = [_make_segment(0, 5, 8, Vector2(76.0, -54.0), Vector2(134.0, 84.0), _make_effect({
		"damage": 18, "poise_damage": 16, "hitstun_frames": 20, "hitstop_frames": 4,
		"ground_knockback": Vector2(420.0, -120.0), "air_knockback": Vector2(460.0, -145.0),
		"causes_wall_bounce": true, "juggle_cost": 2, "camera_shake_trauma": 0.38,
		"camera_punch_px": 13.0, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 17. air_whirlwind_xy: 空旋·双连风车斩 (Air X -> Y — 2-hit 360° vortex chaining into Air Slam!)
	m = MoveData.new()
	m.move_id = &"air_whirlwind_xy"
	m.display_name = "空旋·双连风车斩"
	m.category = MoveData.MoveCategory.AIR_HEAVY
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 4
	m.active_frames = 8
	m.recovery_frames = 10
	m.cancel_window_start = 9
	m.cancel_window_end = 17
	m.dash_cancel_start = 7
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(65.0, -125.0)
	m.self_gravity_scale = 0.18
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"whirlwind"
	m.hitbox_segments = [
		_make_segment(0, 4, 7, Vector2(46.0, -56.0), Vector2(142.0, 96.0), _make_effect({
			"damage": 11, "poise_damage": 12, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(45.0, -230.0),
			"pull_inward": true, "juggle_cost": 1, "camera_shake_trauma": 0.22, "camera_punch_px": 7.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 8, 11, Vector2(52.0, -58.0), Vector2(148.0, 102.0), _make_effect({
			"damage": 13, "poise_damage": 14, "hitstun_frames": 19, "hitstop_frames": 3,
			"ground_knockback": Vector2(60.0, 0.0), "air_knockback": Vector2(55.0, -215.0),
			"pull_inward": true, "juggle_cost": 1, "camera_shake_trauma": 0.28, "camera_punch_px": 9.0, "hit_flash_frames": 2,
		})),
	]
	moves[m.move_id] = m

	# 18. air_slam_y: 空终·螺旋坠地重劈 (Air X -> X -> Y or air_whirlwind_xy -> Y)
	m = MoveData.new()
	m.move_id = &"air_slam_y"
	m.display_name = "空终·螺旋坠地斩"
	m.category = MoveData.MoveCategory.AIR_SLAM
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.CORKSCREW_PLUNGE
	m.startup_frames = 7
	m.active_frames = 6
	m.recovery_frames = 14
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 11
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(170.0, 740.0)
	m.self_gravity_scale = 1.75
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"slam"
	m.hitbox_segments = [_make_segment(0, 7, 12, Vector2(72.0, -40.0), Vector2(142.0, 128.0), _make_effect({
		"damage": 32, "poise_damage": 36, "hitstun_frames": 26, "hitstop_frames": 8,
		"ground_knockback": Vector2(150.0, 0.0), "air_knockback": Vector2(145.0, 820.0),
		"is_ground_slam": true, "slam_velocity": Vector2(145.0, 820.0), "juggle_cost": 2,
		"camera_shake_trauma": 0.72, "camera_punch_px": 18.0, "hit_flash_frames": 3, "camera_zoom_punch": 0.07,
	}))]
	moves[m.move_id] = m

	# 19. air_helm_y: 兜割·垂直急坠斩
	m = MoveData.new()
	m.move_id = &"air_helm_y"
	m.display_name = "兜割·垂直急坠斩"
	m.category = MoveData.MoveCategory.AIR_SLAM
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.CORKSCREW_PLUNGE
	m.startup_frames = 7
	m.active_frames = 22
	m.recovery_frames = 12
	m.cancel_window_start = 99
	m.cancel_window_end = 99
	m.dash_cancel_start = 13
	m.allow_whiff_chain = false
	m.sustain_until_land = true
	m.self_impulse = Vector2(85.0, 880.0)
	m.self_gravity_scale = 1.85
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"slam"
	m.hitbox_segments = [_make_segment(0, 7, 28, Vector2(56.0, -34.0), Vector2(120.0, 114.0), _make_effect({
		"damage": 26, "poise_damage": 32, "hitstun_frames": 22, "hitstop_frames": 6,
		"ground_knockback": Vector2(125.0, 0.0), "air_knockback": Vector2(115.0, 780.0),
		"is_ground_slam": true, "slam_velocity": Vector2(115.0, 780.0), "juggle_cost": 2,
		"camera_shake_trauma": 0.60, "camera_punch_px": 15.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.05,
	}))]
	moves[m.move_id] = m

	# 20. flash_counter: 极限一闪·残月贯穿斩 (2-hit invincible cross-slice!)
	m = MoveData.new()
	m.move_id = &"flash_counter"
	m.display_name = "极限一闪·残月斩"
	m.category = MoveData.MoveCategory.FLASH_COUNTER
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 3
	m.active_frames = 7
	m.recovery_frames = 10
	m.cancel_window_start = 8
	m.cancel_window_end = 15
	m.dash_cancel_start = 8
	m.allow_whiff_chain = true
	m.invuln_during_active = true
	m.self_impulse = Vector2(580.0, 0.0)
	m.self_gravity_scale = 0.1
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"flash_counter"
	m.hitbox_segments = [
		_make_segment(0, 3, 5, Vector2(96.0, -54.0), Vector2(210.0, 82.0), _make_effect({
			"damage": 20, "poise_damage": 45, "hitstun_frames": 24, "hitstop_frames": 4,
			"ground_knockback": Vector2(80.0, 0.0), "air_knockback": Vector2(80.0, -210.0),
			"camera_shake_trauma": 0.45, "camera_punch_px": 14.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.04,
		})),
		_make_segment(1, 6, 9, Vector2(105.0, -56.0), Vector2(220.0, 86.0), _make_effect({
			"damage": 22, "poise_damage": 35, "hitstun_frames": 26, "hitstop_frames": 9,
			"ground_knockback": Vector2(160.0, -80.0), "air_knockback": Vector2(160.0, -260.0),
			"camera_shake_trauma": 0.78, "camera_punch_px": 20.0, "hit_flash_frames": 3, "camera_zoom_punch": 0.08,
		})),
	]
	moves[m.move_id] = m

	# --- EXTENDED FEROCIOUS COMBO MOVES (21..30) ---

	# 21. ground_x5: 绝影·裂空五段斩 (J·J·J·J·J — 2-hit shadow-violet phantom cross-sever!)
	m = MoveData.new()
	m.move_id = &"ground_x5"
	m.display_name = "轻五·绝影裂空斩"
	m.category = MoveData.MoveCategory.GROUND_LIGHT
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 5
	m.active_frames = 8
	m.recovery_frames = 14
	m.cancel_window_start = 10
	m.cancel_window_end = 20
	m.dash_cancel_start = 9
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(420.0, 0.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"phantom"
	m.hitbox_segments = [
		_make_segment(0, 5, 7, Vector2(92.0, -56.0), Vector2(168.0, 84.0), _make_effect({
			"damage": 11, "poise_damage": 5, "hitstun_frames": 20, "hitstop_frames": 3,
			"ground_knockback": Vector2(85.0, 0.0), "air_knockback": Vector2(85.0, -210.0),
			"pull_inward": true, "camera_shake_trauma": 0.30, "camera_punch_px": 10.0, "hit_flash_frames": 2,
		})),
		_make_segment(1, 9, 12, Vector2(106.0, -58.0), Vector2(196.0, 92.0), _make_effect({
			"damage": 17, "poise_damage": 7, "hitstun_frames": 25, "hitstop_frames": 6,
			"ground_knockback": Vector2(480.0, -165.0), "air_knockback": Vector2(490.0, -195.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.56, "camera_punch_px": 18.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.06,
		})),
	]
	moves[m.move_id] = m

	# 22. ground_x4_y: 断月·四连绝闪 (J·J·J·J·K — 4-hit blazing omnislash barrage that launches!)
	m = MoveData.new()
	m.move_id = &"ground_x4_y"
	m.display_name = "断月·四连绝闪"
	m.category = MoveData.MoveCategory.LAUNCHER
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 5
	m.active_frames = 14
	m.recovery_frames = 14
	m.cancel_window_start = 17
	m.cancel_window_end = 26
	m.dash_cancel_start = 15
	m.jump_cancel_on_hit = true
	m.auto_chase_on_hold = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(310.0, -70.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"crimson_exec"
	m.hitbox_segments = [
		_make_segment(0, 5, 7, Vector2(82.0, -56.0), Vector2(156.0, 88.0), _make_effect({
			"damage": 10, "poise_damage": 10, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(45.0, 0.0), "air_knockback": Vector2(45.0, -180.0),
			"pull_inward": true, "camera_shake_trauma": 0.20, "camera_punch_px": 6.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 8, 10, Vector2(86.0, -60.0), Vector2(162.0, 92.0), _make_effect({
			"damage": 10, "poise_damage": 10, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(45.0, 0.0), "air_knockback": Vector2(45.0, -195.0),
			"pull_inward": true, "camera_shake_trauma": 0.24, "camera_punch_px": 7.0, "hit_flash_frames": 1,
		})),
		_make_segment(2, 11, 13, Vector2(90.0, -64.0), Vector2(168.0, 98.0), _make_effect({
			"damage": 12, "poise_damage": 12, "hitstun_frames": 20, "hitstop_frames": 3,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(55.0, -210.0),
			"pull_inward": true, "camera_shake_trauma": 0.30, "camera_punch_px": 9.0, "hit_flash_frames": 2,
		})),
		_make_segment(3, 15, 18, Vector2(80.0, -82.0), Vector2(156.0, 134.0), _make_effect({
			"damage": 24, "poise_damage": 20, "hitstun_frames": 26, "hitstop_frames": 7,
			"ground_knockback": Vector2(90.0, 0.0), "air_knockback": Vector2(90.0, -390.0),
			"is_launcher": true, "launch_velocity": Vector2(85.0, -610.0), "juggle_cost": 1,
			"camera_shake_trauma": 0.62, "camera_punch_px": 18.0, "hit_flash_frames": 3,
			"camera_zoom_punch": 0.06, "camera_lift_bias": -56.0,
		})),
	]
	moves[m.move_id] = m

	# 23. ground_heavy_y2: 重二·裂地双斩 (K -> K — heavy sweeping second strike!)
	m = MoveData.new()
	m.move_id = &"ground_heavy_y2"
	m.display_name = "重二·裂地双斩"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 8
	m.active_frames = 5
	m.recovery_frames = 15
	m.cancel_window_start = 10
	m.cancel_window_end = 21
	m.dash_cancel_start = 10
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(225.0, 0.0)
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"heavy"
	m.hitbox_segments = [_make_segment(0, 8, 12, Vector2(86.0, -64.0), Vector2(148.0, 96.0), _make_effect({
		"damage": 26, "poise_damage": 38, "hitstun_frames": 23, "hitstop_frames": 6,
		"ground_knockback": Vector2(220.0, -90.0), "air_knockback": Vector2(210.0, -210.0),
		"camera_shake_trauma": 0.48, "camera_punch_px": 14.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.04,
	}))]
	moves[m.move_id] = m

	# 24. ground_heavy_y3: 重三·崩山碎岳斩 (K -> K -> K — thunderous overhead armor-crusher!)
	m = MoveData.new()
	m.move_id = &"ground_heavy_y3"
	m.display_name = "重三·崩山碎岳"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.CORKSCREW_PLUNGE
	m.startup_frames = 10
	m.active_frames = 6
	m.recovery_frames = 18
	m.cancel_window_start = 15
	m.cancel_window_end = 24
	m.dash_cancel_start = 14
	m.jump_cancel_on_hit = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(290.0, -140.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"crimson_exec"
	m.hitbox_segments = [_make_segment(0, 10, 15, Vector2(92.0, -56.0), Vector2(174.0, 118.0), _make_effect({
		"damage": 36, "poise_damage": 54, "hitstun_frames": 28, "hitstop_frames": 8,
		"ground_knockback": Vector2(140.0, 0.0), "air_knockback": Vector2(140.0, -340.0),
		"is_launcher": true, "launch_velocity": Vector2(120.0, -560.0), "juggle_cost": 1,
		"causes_wall_bounce": true, "camera_shake_trauma": 0.72, "camera_punch_px": 20.0,
		"hit_flash_frames": 3, "camera_zoom_punch": 0.07,
	}))]
	moves[m.move_id] = m

	# 25. ground_breaker_y2: 破甲·升龙追斩 (J·J·K·K — 2-hit auto-rising follow-up off Armor Breaker!)
	m = MoveData.new()
	m.move_id = &"ground_breaker_y2"
	m.display_name = "破甲·升龙追斩"
	m.category = MoveData.MoveCategory.LAUNCHER
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 6
	m.active_frames = 8
	m.recovery_frames = 12
	m.cancel_window_start = 11
	m.cancel_window_end = 20
	m.dash_cancel_start = 10
	m.jump_cancel_on_hit = true
	m.auto_rise_with_launch = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(170.0, -610.0)
	m.self_gravity_scale = 0.70
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"launcher"
	m.hitbox_segments = [
		_make_segment(0, 6, 9, Vector2(66.0, -70.0), Vector2(132.0, 118.0), _make_effect({
			"damage": 14, "poise_damage": 18, "hitstun_frames": 20, "hitstop_frames": 3,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(55.0, -290.0),
			"pull_inward": true, "camera_shake_trauma": 0.30, "camera_punch_px": 9.0, "hit_flash_frames": 2,
		})),
		_make_segment(1, 10, 13, Vector2(72.0, -84.0), Vector2(138.0, 134.0), _make_effect({
			"damage": 20, "poise_damage": 22, "hitstun_frames": 24, "hitstop_frames": 6,
			"ground_knockback": Vector2(70.0, 0.0), "air_knockback": Vector2(70.0, -370.0),
			"is_launcher": true, "launch_velocity": Vector2(75.0, -605.0), "juggle_cost": 1,
			"camera_shake_trauma": 0.52, "camera_punch_px": 14.0, "hit_flash_frames": 2,
			"camera_zoom_punch": 0.05, "camera_lift_bias": -54.0,
		})),
	]
	moves[m.move_id] = m

	# 26. ground_flurry_y2: 狂岚·血月终结斩 (J·J·J·K·K — explosive execution cross-cut after 3-hit flurry!)
	m = MoveData.new()
	m.move_id = &"ground_flurry_y2"
	m.display_name = "狂岚·血月终结"
	m.category = MoveData.MoveCategory.GROUND_HEAVY
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 6
	m.active_frames = 6
	m.recovery_frames = 15
	m.cancel_window_start = 12
	m.cancel_window_end = 21
	m.dash_cancel_start = 11
	m.invuln_during_active = true
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(480.0, 0.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"crimson_exec"
	m.hitbox_segments = [_make_segment(0, 6, 11, Vector2(118.0, -58.0), Vector2(246.0, 96.0), _make_effect({
		"damage": 34, "poise_damage": 44, "hitstun_frames": 28, "hitstop_frames": 9,
		"ground_knockback": Vector2(520.0, -175.0), "air_knockback": Vector2(540.0, -210.0),
		"causes_wall_bounce": true, "camera_shake_trauma": 0.78, "camera_punch_px": 22.0,
		"hit_flash_frames": 3, "camera_zoom_punch": 0.08,
	}))]
	moves[m.move_id] = m

	# 27. air_x4: 空四·绝影十字斩 (Air J·J·J·J — 2-hit violet phantom aerial cross-slash!)
	m = MoveData.new()
	m.move_id = &"air_x4"
	m.display_name = "空四·绝影十字斩"
	m.category = MoveData.MoveCategory.AIR_LIGHT
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 4
	m.active_frames = 7
	m.recovery_frames = 11
	m.cancel_window_start = 8
	m.cancel_window_end = 17
	m.dash_cancel_start = 8
	m.allow_whiff_chain = false
	m.self_impulse = Vector2(180.0, -110.0)
	m.self_gravity_scale = 0.20
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"phantom"
	m.hitbox_segments = [
		_make_segment(0, 4, 6, Vector2(72.0, -56.0), Vector2(148.0, 92.0), _make_effect({
			"damage": 12, "poise_damage": 12, "hitstun_frames": 19, "hitstop_frames": 2,
			"ground_knockback": Vector2(60.0, 0.0), "air_knockback": Vector2(60.0, -215.0),
			"pull_inward": true, "juggle_cost": 1, "camera_shake_trauma": 0.24, "camera_punch_px": 8.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 7, 10, Vector2(82.0, -58.0), Vector2(162.0, 96.0), _make_effect({
			"damage": 18, "poise_damage": 18, "hitstun_frames": 22, "hitstop_frames": 5,
			"ground_knockback": Vector2(360.0, -135.0), "air_knockback": Vector2(380.0, -175.0),
			"causes_wall_bounce": true, "juggle_cost": 1, "camera_shake_trauma": 0.48, "camera_punch_px": 15.0,
			"hit_flash_frames": 2, "camera_zoom_punch": 0.05,
		})),
	]
	moves[m.move_id] = m

	# 28. air_cyclone_lift: 空旋·回风再挑 (Air J·K·J — rising cyclone re-lift chaining into air_x4 or slam!)
	m = MoveData.new()
	m.move_id = &"air_cyclone_lift"
	m.display_name = "空旋·回风再挑"
	m.category = MoveData.MoveCategory.AIR_HEAVY
	m.required_air_state = MoveData.AirState.AIR_ONLY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 4
	m.active_frames = 6
	m.recovery_frames = 10
	m.cancel_window_start = 7
	m.cancel_window_end = 16
	m.dash_cancel_start = 7
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(70.0, -185.0)
	m.self_gravity_scale = 0.22
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"launcher"
	m.hitbox_segments = [_make_segment(0, 4, 9, Vector2(56.0, -68.0), Vector2(138.0, 114.0), _make_effect({
		"damage": 16, "poise_damage": 16, "hitstun_frames": 21, "hitstop_frames": 4,
		"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(50.0, -295.0),
		"pull_inward": true, "juggle_cost": 1, "camera_shake_trauma": 0.34, "camera_punch_px": 11.0, "hit_flash_frames": 2,
	}))]
	moves[m.move_id] = m

	# 29. dash_pierce_x2: 瞬步·双连穿影刺 (Dash J·J — double flash thrust into ground chain!)
	m = MoveData.new()
	m.move_id = &"dash_pierce_x2"
	m.display_name = "瞬步·双连穿影"
	m.category = MoveData.MoveCategory.DASH_ATTACK
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.THRUST
	m.startup_frames = 4
	m.active_frames = 6
	m.recovery_frames = 11
	m.cancel_window_start = 7
	m.cancel_window_end = 16
	m.dash_cancel_start = 7
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(390.0, 0.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"light_thrust"
	m.hitbox_segments = [
		_make_segment(0, 4, 6, Vector2(90.0, -54.0), Vector2(158.0, 62.0), _make_effect({
			"damage": 11, "poise_damage": 12, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(65.0, 0.0), "air_knockback": Vector2(65.0, -170.0),
			"pull_inward": true, "camera_shake_trauma": 0.22, "camera_punch_px": 7.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 7, 9, Vector2(104.0, -56.0), Vector2(174.0, 66.0), _make_effect({
			"damage": 14, "poise_damage": 16, "hitstun_frames": 21, "hitstop_frames": 4,
			"ground_knockback": Vector2(150.0, 0.0), "air_knockback": Vector2(140.0, -210.0),
			"camera_shake_trauma": 0.34, "camera_punch_px": 11.0, "hit_flash_frames": 2,
		})),
	]
	moves[m.move_id] = m

	# 30. iaido_aftershock: 居合·残月追闪 (Hold-K release -> K — thunderous follow-up cross-cleave!)
	m = MoveData.new()
	m.move_id = &"iaido_aftershock"
	m.display_name = "居合·残月追闪"
	m.category = MoveData.MoveCategory.CHARGED_IAIDO
	m.required_air_state = MoveData.AirState.GROUND_ONLY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 5
	m.active_frames = 6
	m.recovery_frames = 14
	m.cancel_window_start = 11
	m.cancel_window_end = 22
	m.dash_cancel_start = 9
	m.invuln_during_active = true
	m.jump_cancel_on_hit = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(360.0, -80.0)
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"iaido_beam"
	m.hitbox_segments = [_make_segment(0, 5, 10, Vector2(118.0, -64.0), Vector2(260.0, 118.0), _make_effect({
		"damage": 32, "poise_damage": 48, "hitstun_frames": 28, "hitstop_frames": 8,
		"ground_knockback": Vector2(160.0, 0.0), "air_knockback": Vector2(160.0, -350.0),
		"is_launcher": true, "launch_velocity": Vector2(110.0, -590.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.72, "camera_punch_px": 20.0, "hit_flash_frames": 3,
		"camera_zoom_punch": 0.07, "camera_lift_bias": -50.0,
	}))]
	moves[m.move_id] = m

	# --- EQUIPABLE ACTIVE SKILLS FOR I / O SLOTS (31..38) ---

	# 31. skill_thunder_flash: 雷切·瞬影斩 (300px invincible lightning dash-pierce!)
	m = MoveData.new()
	m.move_id = &"skill_thunder_flash"
	m.display_name = "雷切·瞬影斩"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 3
	m.active_frames = 7
	m.recovery_frames = 11
	m.cancel_window_start = 8
	m.cancel_window_end = 18
	m.dash_cancel_start = 7
	m.invuln_during_active = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(620.0, -40.0)
	m.self_gravity_scale = 0.12
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"flash_counter"
	m.hitbox_segments = [
		_make_segment(0, 3, 5, Vector2(120.0, -54.0), Vector2(260.0, 84.0), _make_effect({
			"damage": 14, "poise_damage": 30, "hitstun_frames": 24, "hitstop_frames": 3,
			"ground_knockback": Vector2(75.0, 0.0), "air_knockback": Vector2(75.0, -210.0),
			"camera_shake_trauma": 0.42, "camera_punch_px": 14.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.04,
		})),
		_make_segment(1, 6, 9, Vector2(138.0, -56.0), Vector2(280.0, 90.0), _make_effect({
			"damage": 18, "poise_damage": 28, "hitstun_frames": 26, "hitstop_frames": 7,
			"ground_knockback": Vector2(190.0, -90.0), "air_knockback": Vector2(180.0, -260.0),
			"camera_shake_trauma": 0.68, "camera_punch_px": 18.0, "hit_flash_frames": 3, "camera_zoom_punch": 0.06,
		})),
	]
	moves[m.move_id] = m

	# 32. skill_dragon_ascend: 烈焰·升龙破 (3-hit blazing auto-rising launcher!)
	m = MoveData.new()
	m.move_id = &"skill_dragon_ascend"
	m.display_name = "烈焰·升龙破"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.SLASH_UPWARD
	m.startup_frames = 4
	m.active_frames = 10
	m.recovery_frames = 11
	m.cancel_window_start = 11
	m.cancel_window_end = 22
	m.dash_cancel_start = 10
	m.invuln_during_active = true
	m.jump_cancel_on_hit = true
	m.auto_rise_with_launch = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(165.0, -640.0)
	m.self_gravity_scale = 0.68
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"launcher"
	m.hitbox_segments = [
		_make_segment(0, 4, 6, Vector2(60.0, -64.0), Vector2(138.0, 118.0), _make_effect({
			"damage": 12, "poise_damage": 16, "hitstun_frames": 20, "hitstop_frames": 2,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(50.0, -320.0),
			"pull_inward": true, "camera_shake_trauma": 0.26, "camera_punch_px": 8.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 7, 9, Vector2(64.0, -78.0), Vector2(142.0, 130.0), _make_effect({
			"damage": 14, "poise_damage": 16, "hitstun_frames": 22, "hitstop_frames": 3,
			"ground_knockback": Vector2(60.0, 0.0), "air_knockback": Vector2(55.0, -360.0),
			"pull_inward": true, "camera_shake_trauma": 0.34, "camera_punch_px": 10.0, "hit_flash_frames": 2,
		})),
		_make_segment(2, 10, 13, Vector2(68.0, -90.0), Vector2(150.0, 144.0), _make_effect({
			"damage": 18, "poise_damage": 18, "hitstun_frames": 25, "hitstop_frames": 6,
			"ground_knockback": Vector2(75.0, 0.0), "air_knockback": Vector2(70.0, -400.0),
			"is_launcher": true, "launch_velocity": Vector2(75.0, -635.0), "juggle_cost": 1,
			"camera_shake_trauma": 0.56, "camera_punch_px": 15.0, "hit_flash_frames": 3,
			"camera_zoom_punch": 0.05, "camera_lift_bias": -60.0,
		})),
	]
	moves[m.move_id] = m

	# 33. skill_moon_vortex: 寒月·旋风吸影 (4-hit vacuum cyclone pulling enemies in!)
	m = MoveData.new()
	m.move_id = &"skill_moon_vortex"
	m.display_name = "寒月·旋风吸影"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 4
	m.active_frames = 14
	m.recovery_frames = 10
	m.cancel_window_start = 13
	m.cancel_window_end = 24
	m.dash_cancel_start = 10
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(95.0, -95.0)
	m.self_gravity_scale = 0.16
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"whirlwind"
	m.hitbox_segments = [
		_make_segment(0, 4, 6, Vector2(36.0, -56.0), Vector2(210.0, 114.0), _make_effect({
			"damage": 8, "poise_damage": 9, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(35.0, 0.0), "air_knockback": Vector2(30.0, -210.0),
			"pull_inward": true, "camera_shake_trauma": 0.20, "camera_punch_px": 6.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 7, 9, Vector2(36.0, -58.0), Vector2(218.0, 118.0), _make_effect({
			"damage": 8, "poise_damage": 9, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(35.0, 0.0), "air_knockback": Vector2(30.0, -215.0),
			"pull_inward": true, "camera_shake_trauma": 0.24, "camera_punch_px": 7.0, "hit_flash_frames": 1,
		})),
		_make_segment(2, 10, 12, Vector2(36.0, -60.0), Vector2(224.0, 122.0), _make_effect({
			"damage": 10, "poise_damage": 9, "hitstun_frames": 20, "hitstop_frames": 2,
			"ground_knockback": Vector2(35.0, 0.0), "air_knockback": Vector2(30.0, -225.0),
			"pull_inward": true, "camera_shake_trauma": 0.28, "camera_punch_px": 8.0, "hit_flash_frames": 2,
		})),
		_make_segment(3, 14, 17, Vector2(44.0, -62.0), Vector2(236.0, 128.0), _make_effect({
			"damage": 14, "poise_damage": 12, "hitstun_frames": 24, "hitstop_frames": 5,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(45.0, -260.0),
			"pull_inward": true, "juggle_cost": 1, "camera_shake_trauma": 0.44, "camera_punch_px": 12.0,
			"hit_flash_frames": 2, "camera_zoom_punch": 0.04,
		})),
	]
	moves[m.move_id] = m

	# 34. skill_phantom_barrage: 绝影·八方瞬斩 (5-hit shadow-violet omnislash!)
	m = MoveData.new()
	m.move_id = &"skill_phantom_barrage"
	m.display_name = "绝影·八方瞬斩"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 4
	m.active_frames = 16
	m.recovery_frames = 12
	m.cancel_window_start = 17
	m.cancel_window_end = 27
	m.dash_cancel_start = 14
	m.invuln_during_active = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(340.0, -50.0)
	m.self_gravity_scale = 0.14
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"phantom"
	m.hitbox_segments = [
		_make_segment(0, 4, 6, Vector2(82.0, -56.0), Vector2(180.0, 96.0), _make_effect({
			"damage": 8, "poise_damage": 8, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(45.0, 0.0), "air_knockback": Vector2(40.0, -190.0),
			"pull_inward": true, "camera_shake_trauma": 0.20, "camera_punch_px": 6.0, "hit_flash_frames": 1,
		})),
		_make_segment(1, 7, 9, Vector2(86.0, -58.0), Vector2(188.0, 100.0), _make_effect({
			"damage": 8, "poise_damage": 8, "hitstun_frames": 18, "hitstop_frames": 2,
			"ground_knockback": Vector2(45.0, 0.0), "air_knockback": Vector2(40.0, -195.0),
			"pull_inward": true, "camera_shake_trauma": 0.22, "camera_punch_px": 7.0, "hit_flash_frames": 1,
		})),
		_make_segment(2, 10, 12, Vector2(90.0, -60.0), Vector2(196.0, 104.0), _make_effect({
			"damage": 10, "poise_damage": 8, "hitstun_frames": 19, "hitstop_frames": 2,
			"ground_knockback": Vector2(50.0, 0.0), "air_knockback": Vector2(45.0, -200.0),
			"pull_inward": true, "camera_shake_trauma": 0.26, "camera_punch_px": 8.0, "hit_flash_frames": 1,
		})),
		_make_segment(3, 13, 15, Vector2(94.0, -60.0), Vector2(204.0, 108.0), _make_effect({
			"damage": 10, "poise_damage": 9, "hitstun_frames": 20, "hitstop_frames": 3,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(50.0, -210.0),
			"pull_inward": true, "camera_shake_trauma": 0.30, "camera_punch_px": 9.0, "hit_flash_frames": 2,
		})),
		_make_segment(4, 16, 19, Vector2(104.0, -62.0), Vector2(224.0, 114.0), _make_effect({
			"damage": 20, "poise_damage": 15, "hitstun_frames": 26, "hitstop_frames": 7,
			"ground_knockback": Vector2(480.0, -165.0), "air_knockback": Vector2(490.0, -195.0),
			"causes_wall_bounce": true, "juggle_cost": 1, "camera_shake_trauma": 0.64, "camera_punch_px": 18.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.06,
		})),
	]
	moves[m.move_id] = m

	# 35. skill_crimson_cleave: 血月·断岳斩 (85-poise one-shot armor breaker & crimson execution!)
	m = MoveData.new()
	m.move_id = &"skill_crimson_cleave"
	m.display_name = "血月·断岳斩"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.SLASH_FORWARD
	m.startup_frames = 7
	m.active_frames = 6
	m.recovery_frames = 14
	m.cancel_window_start = 12
	m.cancel_window_end = 23
	m.dash_cancel_start = 11
	m.invuln_during_active = true
	m.jump_cancel_on_hit = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(310.0, 0.0)
	m.self_gravity_scale = 0.28
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"crimson_exec"
	m.hitbox_segments = [_make_segment(0, 7, 12, Vector2(112.0, -62.0), Vector2(236.0, 124.0), _make_effect({
		"damage": 48, "poise_damage": 85, "hitstun_frames": 30, "hitstop_frames": 9,
		"ground_knockback": Vector2(260.0, -150.0), "air_knockback": Vector2(260.0, -290.0),
		"is_launcher": true, "launch_velocity": Vector2(140.0, -560.0), "juggle_cost": 1,
		"causes_wall_bounce": true, "camera_shake_trauma": 0.82, "camera_punch_px": 24.0,
		"hit_flash_frames": 3, "camera_zoom_punch": 0.08,
	}))]
	moves[m.move_id] = m

	# 36. skill_meteor_drop: 天降·陨星裂地 (Leaps/plunges into a massive 320px AoE ground-bounce slam!)
	m = MoveData.new()
	m.move_id = &"skill_meteor_drop"
	m.display_name = "天降·陨星裂地"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.CORKSCREW_PLUNGE
	m.startup_frames = 7
	m.active_frames = 14
	m.recovery_frames = 12
	m.cancel_window_start = 14
	m.cancel_window_end = 26
	m.dash_cancel_start = 12
	m.invuln_during_active = true
	m.sustain_until_land = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(150.0, 960.0)
	m.self_gravity_scale = 2.0
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"slam"
	m.hitbox_segments = [_make_segment(0, 7, 26, Vector2(46.0, -34.0), Vector2(192.0, 126.0), _make_effect({
		"damage": 42, "poise_damage": 60, "hitstun_frames": 26, "hitstop_frames": 8,
		"ground_knockback": Vector2(180.0, 0.0), "air_knockback": Vector2(160.0, 860.0),
		"is_ground_slam": true, "slam_velocity": Vector2(160.0, 860.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.80, "camera_punch_px": 20.0, "hit_flash_frames": 3, "camera_zoom_punch": 0.07,
	}))]
	moves[m.move_id] = m

	# 37. skill_iaido_judgement: 居合·空间裂断 (Instant 380px full-screen Judgement Cut beam!)
	m = MoveData.new()
	m.move_id = &"skill_iaido_judgement"
	m.display_name = "居合·空间裂断"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 4
	m.active_frames = 8
	m.recovery_frames = 13
	m.cancel_window_start = 10
	m.cancel_window_end = 21
	m.dash_cancel_start = 9
	m.invuln_during_active = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(540.0, 0.0)
	m.self_gravity_scale = 0.10
	m.animation_name = &"Attack1"
	m.vfx_arc_tag = &"iaido_beam"
	m.hitbox_segments = [
		_make_segment(0, 4, 7, Vector2(168.0, -56.0), Vector2(380.0, 92.0), _make_effect({
			"damage": 24, "poise_damage": 35, "hitstun_frames": 26, "hitstop_frames": 4,
			"ground_knockback": Vector2(120.0, -80.0), "air_knockback": Vector2(120.0, -210.0),
			"camera_shake_trauma": 0.56, "camera_punch_px": 16.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.05,
		})),
		_make_segment(1, 8, 11, Vector2(174.0, -58.0), Vector2(380.0, 98.0), _make_effect({
			"damage": 28, "poise_damage": 30, "hitstun_frames": 28, "hitstop_frames": 9,
			"ground_knockback": Vector2(420.0, -165.0), "air_knockback": Vector2(420.0, -220.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.84, "camera_punch_px": 24.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.08,
		})),
	]
	moves[m.move_id] = m

	# 38. skill_blade_tempest: 疾风·护体刀阵 (Invincible 360° gale repel + heal +15 HP + refresh air!)
	m = MoveData.new()
	m.move_id = &"skill_blade_tempest"
	m.display_name = "疾风·护体刀阵"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.SPIN_360
	m.startup_frames = 3
	m.active_frames = 9
	m.recovery_frames = 10
	m.cancel_window_start = 9
	m.cancel_window_end = 19
	m.dash_cancel_start = 8
	m.invuln_during_active = true
	m.jump_cancel_on_hit = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(40.0, -180.0)
	m.self_gravity_scale = 0.24
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"whirlwind"
	m.hitbox_segments = [_make_segment(0, 3, 11, Vector2(0.0, -58.0), Vector2(250.0, 134.0), _make_effect({
		"damage": 26, "poise_damage": 42, "hitstun_frames": 24, "hitstop_frames": 5,
		"ground_knockback": Vector2(220.0, -160.0), "air_knockback": Vector2(200.0, -340.0),
		"is_launcher": true, "launch_velocity": Vector2(120.0, -560.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.50, "camera_punch_px": 14.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.05,
	}))]
	moves[m.move_id] = m

	# --- REPLACEABLE O-KEY ULTIMATES (39..42: 1 Starter + 3 Boss-Exclusive Drops!) ---

	# 39. ult_ronin_flash: 浪人奥义·雷切空间断 (Starter Ultimate — 380px invincible lightning judgement cut!)
	m = MoveData.new()
	m.move_id = &"ult_ronin_flash"
	m.display_name = "浪人奥义·雷切空间断"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 4
	m.active_frames = 10
	m.recovery_frames = 12
	m.cancel_window_start = 12
	m.cancel_window_end = 22
	m.dash_cancel_start = 11
	m.invuln_during_active = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(580.0, 0.0)
	m.self_gravity_scale = 0.08
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"iaido_beam"
	m.hitbox_segments = [
		_make_segment(0, 4, 7, Vector2(168.0, -56.0), Vector2(380.0, 96.0), _make_effect({
			"damage": 30, "poise_damage": 42, "hitstun_frames": 28, "hitstop_frames": 4,
			"ground_knockback": Vector2(110.0, -80.0), "air_knockback": Vector2(110.0, -220.0),
			"camera_shake_trauma": 0.62, "camera_punch_px": 18.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.06,
		})),
		_make_segment(1, 9, 13, Vector2(182.0, -58.0), Vector2(400.0, 108.0), _make_effect({
			"damage": 36, "poise_damage": 40, "hitstun_frames": 30, "hitstop_frames": 9,
			"ground_knockback": Vector2(440.0, -170.0), "air_knockback": Vector2(440.0, -230.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.88, "camera_punch_px": 24.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.09,
		})),
	]
	moves[m.move_id] = m

	# 40. ult_boss_warden: 铁岳专属·焚地碎岳斩 (Stage 5 Boss Reward — sweeping fire + 100-poise rock shatter!)
	m = MoveData.new()
	m.move_id = &"ult_boss_warden"
	m.display_name = "铁岳专属·焚地碎岳斩"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.SLASH_FORWARD
	m.startup_frames = 6
	m.active_frames = 12
	m.recovery_frames = 14
	m.cancel_window_start = 15
	m.cancel_window_end = 26
	m.dash_cancel_start = 14
	m.invuln_during_active = true
	m.jump_cancel_on_hit = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(260.0, 0.0)
	m.self_gravity_scale = 0.25
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"crimson_exec"
	m.hitbox_segments = [
		_make_segment(0, 6, 10, Vector2(140.0, -34.0), Vector2(360.0, 82.0), _make_effect({
			"damage": 24, "poise_damage": 38, "hitstun_frames": 26, "hitstop_frames": 5,
			"ground_knockback": Vector2(90.0, -120.0), "air_knockback": Vector2(90.0, -240.0),
			"camera_shake_trauma": 0.64, "camera_punch_px": 18.0, "hit_flash_frames": 2, "camera_zoom_punch": 0.05,
		})),
		_make_segment(1, 12, 17, Vector2(118.0, -70.0), Vector2(280.0, 156.0), _make_effect({
			"damage": 48, "poise_damage": 64, "hitstun_frames": 32, "hitstop_frames": 10,
			"ground_knockback": Vector2(280.0, -180.0), "air_knockback": Vector2(280.0, -340.0),
			"is_launcher": true, "launch_velocity": Vector2(130.0, -580.0), "juggle_cost": 1,
			"causes_wall_bounce": true, "camera_shake_trauma": 0.92, "camera_punch_px": 26.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.10,
		})),
	]
	moves[m.move_id] = m

	# 41. ult_boss_kite: 归羽专属·苍穹羽岚阵 (Stage 10 Boss Reward — soaring 5-feather volley + meteor dive!)
	m = MoveData.new()
	m.move_id = &"ult_boss_kite"
	m.display_name = "归羽专属·苍穹羽岚阵"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.CORKSCREW_PLUNGE
	m.startup_frames = 7
	m.active_frames = 16
	m.recovery_frames = 12
	m.cancel_window_start = 16
	m.cancel_window_end = 28
	m.dash_cancel_start = 13
	m.invuln_during_active = true
	m.sustain_until_land = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(180.0, 960.0)
	m.self_gravity_scale = 2.0
	m.animation_name = &"Attack2"
	m.vfx_arc_tag = &"slam"
	m.hitbox_segments = [_make_segment(0, 7, 26, Vector2(40.0, -38.0), Vector2(228.0, 136.0), _make_effect({
		"damage": 46, "poise_damage": 70, "hitstun_frames": 28, "hitstop_frames": 9,
		"ground_knockback": Vector2(190.0, 0.0), "air_knockback": Vector2(180.0, 880.0),
		"is_ground_slam": true, "slam_velocity": Vector2(180.0, 880.0), "juggle_cost": 1,
		"camera_shake_trauma": 0.86, "camera_punch_px": 22.0, "hit_flash_frames": 3, "camera_zoom_punch": 0.08,
	}))]
	moves[m.move_id] = m

	# 42. ult_boss_swordmaster: 绯月专属·残亭断潮斩 (Stage 15 Boss Reward — 500px Blood Moon 4-hit phantom tide!)
	m = MoveData.new()
	m.move_id = &"ult_boss_swordmaster"
	m.display_name = "绯月专属·残亭断潮斩"
	m.category = MoveData.MoveCategory.ACTIVE_SKILL
	m.required_air_state = MoveData.AirState.ANY
	m.motion_style = MoveData.MotionStyle.IAIDO_DASH
	m.startup_frames = 5
	m.active_frames = 17
	m.recovery_frames = 14
	m.cancel_window_start = 19
	m.cancel_window_end = 30
	m.dash_cancel_start = 16
	m.invuln_during_active = true
	m.allow_whiff_chain = true
	m.self_impulse = Vector2(460.0, 0.0)
	m.self_gravity_scale = 0.10
	m.animation_name = &"Attack3"
	m.vfx_arc_tag = &"crimson_exec"
	m.hitbox_segments = [
		_make_segment(0, 5, 7, Vector2(150.0, -56.0), Vector2(360.0, 108.0), _make_effect({
			"damage": 16, "poise_damage": 24, "hitstun_frames": 24, "hitstop_frames": 2,
			"ground_knockback": Vector2(40.0, 0.0), "air_knockback": Vector2(40.0, -190.0),
			"pull_inward": true, "camera_shake_trauma": 0.34, "camera_punch_px": 10.0, "hit_flash_frames": 2,
		})),
		_make_segment(1, 9, 11, Vector2(170.0, -58.0), Vector2(420.0, 114.0), _make_effect({
			"damage": 18, "poise_damage": 24, "hitstun_frames": 24, "hitstop_frames": 2,
			"ground_knockback": Vector2(40.0, 0.0), "air_knockback": Vector2(40.0, -200.0),
			"pull_inward": true, "camera_shake_trauma": 0.42, "camera_punch_px": 12.0, "hit_flash_frames": 2,
		})),
		_make_segment(2, 13, 15, Vector2(190.0, -60.0), Vector2(460.0, 118.0), _make_effect({
			"damage": 20, "poise_damage": 26, "hitstun_frames": 26, "hitstop_frames": 3,
			"ground_knockback": Vector2(55.0, 0.0), "air_knockback": Vector2(50.0, -210.0),
			"pull_inward": true, "camera_shake_trauma": 0.54, "camera_punch_px": 16.0, "hit_flash_frames": 2,
		})),
		_make_segment(3, 17, 21, Vector2(210.0, -62.0), Vector2(500.0, 128.0), _make_effect({
			"damage": 42, "poise_damage": 40, "hitstun_frames": 34, "hitstop_frames": 10,
			"ground_knockback": Vector2(520.0, -185.0), "air_knockback": Vector2(520.0, -230.0),
			"causes_wall_bounce": true, "camera_shake_trauma": 0.96, "camera_punch_px": 28.0,
			"hit_flash_frames": 3, "camera_zoom_punch": 0.11,
		})),
	]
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
	var UP := ComboEdge.DirectionFilter.UP

	g.edges = [
		# Ground openers & directional specials
		_edge(&"NONE", &"attack_light", &"dash_pierce_x", G, ANY, false, true, 15),
		_edge(&"NONE", &"attack_heavy", &"dash_cyclone_y", G, ANY, false, true, 15),
		_edge(&"NONE", &"attack_heavy", &"ground_upper_up_y", G, UP, false, false, 12),
		_edge(&"NONE", &"attack_heavy", &"ground_low_sweep", G, DOWN, false, false, 12),
		_edge(&"NONE", &"attack_light", &"ground_x1", G, ANY, false, false, 0),
		_edge(&"NONE", &"attack_heavy", &"ground_heavy_y", G, ANY, false, false, 0),

		# Ground 5-light, 3-heavy, and freestyle alternating J/K weave branching (JKJK, JJKKJ, JJKJK, KJKJ, JKK, etc.)
		_edge(&"ground_x1", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ground_x1", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"ground_launcher_xy", &"attack_light", &"ground_x3", G, ANY, false, false, 5),
		_edge(&"ground_launcher_xy", &"attack_heavy", &"ground_heavy_y2", G, ANY, false, false, 10),
		_edge(&"ground_launcher_xy", &"attack_light", &"air_x1", A, ANY, false, false, 5),
		_edge(&"ground_launcher_xy", &"attack_heavy", &"air_whirlwind_xy", A, ANY, false, false, 10),
		_edge(&"ground_x2", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"ground_x2", &"attack_heavy", &"ground_breaker_xxy", G, ANY, false, false, 10),
		_edge(&"ground_x3", &"attack_light", &"ground_x4", G, ANY, false, false, 0),
		_edge(&"ground_x3", &"attack_heavy", &"ground_flurry_xxxy", G, ANY, false, false, 10),
		_edge(&"ground_x4", &"attack_light", &"ground_x5", G, ANY, false, false, 0),
		_edge(&"ground_x4", &"attack_heavy", &"ground_x4_y", G, ANY, false, false, 10),
		_edge(&"ground_x4_y", &"attack_light", &"ground_x5", G, ANY, false, false, 5),
		_edge(&"ground_x4_y", &"attack_heavy", &"ground_flurry_y2", G, ANY, false, false, 10),
		_edge(&"ground_x4_y", &"attack_light", &"air_x1", A, ANY, false, false, 5),
		_edge(&"ground_x4_y", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"ground_x5", &"attack_heavy", &"ground_x4_y", G, ANY, false, false, 10),
		_edge(&"ground_heavy_y", &"attack_heavy", &"ground_heavy_y2", G, ANY, false, false, 0),
		_edge(&"ground_heavy_y", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ground_heavy_y2", &"attack_heavy", &"ground_heavy_y3", G, ANY, false, false, 0),
		_edge(&"ground_heavy_y2", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"ground_heavy_y3", &"attack_light", &"ground_x5", G, ANY, false, false, 5),
		_edge(&"ground_heavy_y3", &"attack_light", &"air_x1", A, ANY, false, false, 5),
		_edge(&"ground_breaker_xxy", &"attack_heavy", &"ground_breaker_y2", G, ANY, false, false, 10),
		_edge(&"ground_breaker_xxy", &"attack_light", &"ground_x4", G, ANY, false, false, 0),
		_edge(&"ground_breaker_y2", &"attack_light", &"ground_x4", G, ANY, false, false, 5),
		_edge(&"ground_breaker_y2", &"attack_heavy", &"ground_heavy_y3", G, ANY, false, false, 10),
		_edge(&"ground_flurry_xxxy", &"attack_heavy", &"ground_flurry_y2", G, ANY, false, false, 10),
		_edge(&"ground_flurry_xxxy", &"attack_light", &"ground_x5", G, ANY, false, false, 5),
		_edge(&"ground_flurry_y2", &"attack_light", &"ground_x5", G, ANY, false, false, 5),

		# Dash & OTG & Iaido / Flash follow-ups
		_edge(&"dash_pierce_x", &"attack_light", &"dash_pierce_x2", G, ANY, false, false, 5),
		_edge(&"dash_pierce_x", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"dash_pierce_x2", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"dash_pierce_x2", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"dash_cyclone_y", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"dash_cyclone_y", &"attack_heavy", &"ground_heavy_y2", G, ANY, false, false, 10),
		_edge(&"ground_low_sweep", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"ground_low_sweep", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ground_iaido_hold_y", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ground_iaido_hold_y", &"attack_heavy", &"iaido_aftershock", G, ANY, false, false, 10),
		_edge(&"iaido_aftershock", &"attack_heavy", &"ground_flurry_y2", G, ANY, false, false, 10),
		_edge(&"iaido_aftershock", &"attack_light", &"ground_x5", G, ANY, false, false, 5),
		_edge(&"iaido_aftershock", &"attack_light", &"air_x1", A, ANY, false, false, 5),
		_edge(&"flash_counter", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"flash_counter", &"attack_light", &"ground_x2", G, ANY, false, false, 0),

		# Direct W+Y & Breaker-Ascend launchers seamlessly chain into aerial combo!
		_edge(&"ground_upper_up_y", &"attack_light", &"air_x1", A, ANY, false, false, 10),
		_edge(&"ground_upper_up_y", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"ground_breaker_y2", &"attack_light", &"air_x1", A, ANY, false, false, 10),
		_edge(&"ground_breaker_y2", &"attack_heavy", &"air_whirlwind_xy", A, ANY, false, false, 10),

		# Extended Air combos: 4-hit phantom cross & cyclone re-lift -> slam chains
		_edge(&"NONE", &"attack_light", &"air_x1", A, ANY, false, false, 0),
		_edge(&"NONE", &"attack_heavy", &"air_helm_y", A, DOWN, false, false, 10),
		_edge(&"NONE", &"attack_heavy", &"air_helm_y", A, ANY, false, false, 0),
		_edge(&"air_x1", &"attack_light", &"air_x2", A, ANY, false, false, 0),
		_edge(&"air_x1", &"attack_heavy", &"air_whirlwind_xy", A, ANY, false, false, 10),
		_edge(&"air_x2", &"attack_light", &"air_x3", A, ANY, false, false, 0),
		_edge(&"air_x2", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"air_x3", &"attack_light", &"air_x4", A, ANY, false, false, 0),
		_edge(&"air_x3", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"air_x4", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"air_whirlwind_xy", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"air_whirlwind_xy", &"attack_light", &"air_cyclone_lift", A, ANY, false, false, 5),
		_edge(&"air_cyclone_lift", &"attack_light", &"air_x4", A, ANY, false, false, 0),
		_edge(&"air_cyclone_lift", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),

		# Seamless skill -> normal combo follow-ups (ground & air!)
		_edge(&"skill_thunder_flash", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"skill_thunder_flash", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"skill_thunder_flash", &"attack_light", &"air_x1", A, ANY, false, false, 0),
		_edge(&"skill_thunder_flash", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"skill_dragon_ascend", &"attack_light", &"air_x1", A, ANY, false, false, 10),
		_edge(&"skill_dragon_ascend", &"attack_heavy", &"air_whirlwind_xy", A, ANY, false, false, 10),
		_edge(&"skill_moon_vortex", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"skill_moon_vortex", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"skill_moon_vortex", &"attack_light", &"air_x2", A, ANY, false, false, 0),
		_edge(&"skill_moon_vortex", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"skill_phantom_barrage", &"attack_light", &"ground_x4", G, ANY, false, false, 0),
		_edge(&"skill_phantom_barrage", &"attack_heavy", &"ground_x4_y", G, ANY, false, false, 10),
		_edge(&"skill_phantom_barrage", &"attack_light", &"air_x3", A, ANY, false, false, 0),
		_edge(&"skill_phantom_barrage", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"skill_crimson_cleave", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"skill_crimson_cleave", &"attack_heavy", &"ground_heavy_y3", G, ANY, false, false, 10),
		_edge(&"skill_crimson_cleave", &"attack_light", &"air_x1", A, ANY, false, false, 0),
		_edge(&"skill_meteor_drop", &"attack_heavy", &"ground_low_sweep", G, ANY, false, false, 10),
		_edge(&"skill_meteor_drop", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"skill_iaido_judgement", &"attack_light", &"ground_x3", G, ANY, false, false, 0),
		_edge(&"skill_iaido_judgement", &"attack_heavy", &"iaido_aftershock", G, ANY, false, false, 10),
		_edge(&"skill_iaido_judgement", &"attack_light", &"air_x1", A, ANY, false, false, 0),
		_edge(&"skill_blade_tempest", &"attack_light", &"air_x1", A, ANY, false, false, 10),
		_edge(&"skill_blade_tempest", &"attack_heavy", &"air_slam_y", A, ANY, false, false, 10),
		_edge(&"skill_blade_tempest", &"attack_light", &"ground_x2", G, ANY, false, false, 0),

		# Seamless Ultimate -> normal combo follow-ups
		_edge(&"ult_ronin_flash", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ult_ronin_flash", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
		_edge(&"ult_boss_warden", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ult_boss_warden", &"attack_light", &"air_x1", A, ANY, false, false, 10),
		_edge(&"ult_boss_kite", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ult_boss_kite", &"attack_heavy", &"ground_low_sweep", G, ANY, false, false, 10),
		_edge(&"ult_boss_swordmaster", &"attack_light", &"ground_x2", G, ANY, false, false, 0),
		_edge(&"ult_boss_swordmaster", &"attack_heavy", &"ground_launcher_xy", G, ANY, false, false, 10),
	]
	return g
