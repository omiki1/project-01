extends Node

signal hit_resolved(attacker: Node, target: Node, effect: HitEffectData, move_id: StringName)
signal combo_changed(count: int, last_move_label: String)
signal perfect_dodge_triggered(player: Node, enemy: Node)
signal debug_flags_changed()
signal camera_impulse_requested(trauma: float, zoom_punch: float, lift_bias: float, punch_vec: Vector2)

# Presentation & combat-feel event bus (one-way from simulation -> VFX/Audio/HUD)
signal swing_started(actor: Node, tag: StringName)
signal hit_visual_event(world_pos: Vector2, damage: int, facing: int, kind: StringName)
signal poise_broken(target: Node, world_pos: Vector2)
signal armor_clanged(target: Node, world_pos: Vector2, damage: int)
signal ground_bounced(target: Node, world_pos: Vector2)
signal slam_impacted(target: Node, world_pos: Vector2)
signal wall_bounced(target: Node, world_pos: Vector2, normal_x: float)
signal charge_ready(actor: Node, world_pos: Vector2)
signal counter_break_triggered(target: Node, world_pos: Vector2)
signal back_break_triggered(target: Node, world_pos: Vector2)
signal whiff_back_exposed(enemy: Node, world_pos: Vector2)
signal enemy_stepped(player: Node, target: Node, world_pos: Vector2)
signal blink_chased(player: Node, from_pos: Vector2, to_pos: Vector2)
signal telegraph_pinged(enemy: Node, world_pos: Vector2)
signal enemy_evaded(enemy: Node, from_pos: Vector2, to_pos: Vector2)
signal anti_air_triggered(target: Node, world_pos: Vector2)
signal prop_shattered(prop: Node, world_pos: Vector2, hit_dir: int)
signal brittle_wall_breached(prop: Node, world_pos: Vector2, hit_dir: int, by_enemy_slam: bool)
signal enemy_defeated(enemy: Node, world_pos: Vector2)
signal impact_flash_requested(intensity: float, color: Color, speed_lines: bool)
signal wave_status_changed(banner_text: String, sub_text: String, accent_color: Color)
signal hazard_zone_spawned(world_pos: Vector2, width: float, duration: float)
signal player_healed(amount: int, world_pos: Vector2)
signal bamboo_sprung(actor: Node, world_pos: Vector2)
signal room_gate_changed(locked: bool)
signal player_damaged(player: Node, damage: int)
signal player_burn_damaged(player: Node, damage: int, source_allegiance: int)
signal hazard_poise_broken(enemy: Node, source_allegiance: int)
signal player_projectile_hit(projectile: Node, target: Node, world_pos: Vector2)
signal seal_unlocked(seal_id: StringName, title: String)
signal skill_casted(actor: Node, slot: StringName, skill_id: StringName, is_chain_synergy: bool)
signal item_used(actor: Node, item_id: StringName, remaining_charges: int)
signal ultimate_casted(actor: Node, ult_id: StringName)
signal boss_ult_hazard_requested(world_pos: Vector2, facing: int, kind: StringName)
signal boss_summon_requested(boss: Node, specs: Array)
signal boss_hazard_pillar_requested(boss: Node, positions: Array, kind: StringName)
signal level_up_achieved(new_level: int, skill_points: int)
signal boss_ultimate_unlocked(ult_id: StringName, boss_name: String)
signal blade_clashed(player: Node, enemy: Node, world_pos: Vector2)
## Wave 5 三圣借势 (F2): borrow_kind is &"hammer_ignite" / &"feather_step" / &"moon_eclipse".
signal borrow_moment_triggered(player: Node, boss: Node, borrow_kind: StringName, world_pos: Vector2)
signal projectile_deflected(player: Node, projectile: Node, world_pos: Vector2)
signal elite_executed(enemy: Node, world_pos: Vector2, facing: int, is_elite: bool)
signal reward_mob_defeated(enemy: Node, player: Node, world_pos: Vector2)
## Wave 11 胜负手「黑白一闪」: emitted once when ArenaSession enters the duel
## finisher; ImpactOverlay answers with a white-core crimson tear.
signal duel_finisher_triggered(boss: Node, world_pos: Vector2)

const TIME_SCALES: Array[float] = [1.0, 0.5, 0.25, 0.0]
## Wave 11 / R4 演武工坊 practice slow-mo: an independent channel owned here so
## the F3 debug cycle (time_scale_index) and the four timed bullet-time channels
## keep their exact existing semantics. Only ArenaSession drives it, only in
## free-arena 木桩练习 (wave == 1).
const PRACTICE_SCALES: Array[float] = [1.0, 0.5, 0.25]
const REWARD_BULLET_TIME_DURATION := 1.2
const REWARD_BULLET_TIME_SCALE := 0.26
const MAX_MELEE_TOKENS := 2
const MIN_ATTACK_STAGGER_FRAMES := 8
const MAX_RANGED_TOKENS := 1
const MIN_RANGED_STAGGER_FRAMES := 20

var physics_frame: int = 0
var hit_registry: HitRegistry = HitRegistry.new()

var combo_count: int = 0
var combo_decay_frames: int = 0
var combo_decay_max_frames: int = 150
var last_move_label: String = ""
var move_chain_history: Array[String] = []

var show_hitboxes: bool = false
var show_debug_hud: bool = false
var show_combo_guide: bool = false
var show_alignment_band: bool = true
var last_input_device: StringName = &"keyboard"
var time_scale_index: int = 0
var single_step_requested: bool = false
var auto_chase_enabled: bool = true

var _perfect_dodge_slowmo_active: bool = false
var _execution_slowmo_active: bool = false
var _reward_slowmo_active: bool = false
var _cinematic_slowmo_active: bool = false
# Wave 11 胜负手: 5th channel, manually held by ArenaSession (no auto-expiry;
# the duel timeline owns begin/end so the cinematic channel stays untouched).
var _duel_slowmo_active: bool = false
var _duel_slowmo_scale: float = 0.05
var practice_slowmo_scale: float = 1.0
var _practice_slowmo_active: bool = false
var last_execution_bullet_time_sec: float = 0.0
var last_perfect_dodge_bullet_time_sec: float = 0.0
var last_reward_bullet_time_sec: float = 0.0
var _exec_slowmo_elapsed: float = 0.0
var _exec_slowmo_duration: float = 0.36
var _exec_slowmo_scale: float = 0.16
var _dodge_slowmo_elapsed: float = 0.0
var _dodge_slowmo_duration: float = 0.56
var _dodge_slowmo_scale: float = 0.18
var _reward_slowmo_elapsed: float = 0.0
var _reward_slowmo_duration: float = REWARD_BULLET_TIME_DURATION
var _reward_slowmo_scale: float = REWARD_BULLET_TIME_SCALE
var _cinematic_slowmo_elapsed: float = 0.0
var _cinematic_slowmo_duration: float = 0.16
var _cinematic_slowmo_scale: float = 0.28
var _active_attack_tokens: Dictionary = {}
var _last_token_grant_frame: int = -999
var _active_ranged_tokens: Dictionary = {}
var _last_ranged_grant_frame: int = -999


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE


func _base_time_scale() -> float:
	var ts: float = TIME_SCALES[time_scale_index]
	return 1.0 if ts == 0.0 else ts


func _channel_scale(active: bool, elapsed: float, duration: float, scale: float, hold_ratio: float, restore_ts: float) -> float:
	if not active:
		return restore_ts
	if hold_ratio >= 1.0 or duration <= 0.0:
		return scale
	var hold_end := duration * hold_ratio
	if elapsed <= hold_end:
		return scale
	var ramp_t := clampf((elapsed - hold_end) / maxf(0.01, duration - hold_end), 0.0, 1.0)
	return lerpf(scale, restore_ts, smoothstep(0.0, 1.0, ramp_t))


func _apply_effective_time_scale() -> void:
	var restore_ts := _base_time_scale()
	var target_ts := restore_ts
	if _execution_slowmo_active:
		target_ts = minf(target_ts, _channel_scale(true, _exec_slowmo_elapsed, _exec_slowmo_duration, _exec_slowmo_scale, 0.78, restore_ts))
	if _reward_slowmo_active:
		target_ts = minf(target_ts, _channel_scale(true, _reward_slowmo_elapsed, _reward_slowmo_duration, _reward_slowmo_scale, 0.80, restore_ts))
	if _perfect_dodge_slowmo_active:
		target_ts = minf(target_ts, _channel_scale(true, _dodge_slowmo_elapsed, _dodge_slowmo_duration, _dodge_slowmo_scale, 0.72, restore_ts))
	if _cinematic_slowmo_active:
		target_ts = minf(target_ts, _channel_scale(true, _cinematic_slowmo_elapsed, _cinematic_slowmo_duration, _cinematic_slowmo_scale, 1.0, restore_ts))
	if _duel_slowmo_active:
		target_ts = minf(target_ts, _duel_slowmo_scale)
	if _practice_slowmo_active:
		target_ts = minf(target_ts, practice_slowmo_scale)
	Engine.time_scale = target_ts


func _process(delta: float) -> void:
	if not (_execution_slowmo_active or _reward_slowmo_active or _perfect_dodge_slowmo_active or _cinematic_slowmo_active or _duel_slowmo_active):
		return
	var real_dt := minf(delta / maxf(Engine.time_scale, 0.05), 0.15)
	if _execution_slowmo_active:
		_exec_slowmo_elapsed += real_dt
		if _exec_slowmo_elapsed >= _exec_slowmo_duration:
			_execution_slowmo_active = false
			_exec_slowmo_elapsed = 0.0
	if _reward_slowmo_active:
		_reward_slowmo_elapsed += real_dt
		if _reward_slowmo_elapsed >= _reward_slowmo_duration:
			_reward_slowmo_active = false
			_reward_slowmo_elapsed = 0.0
	if _perfect_dodge_slowmo_active:
		_dodge_slowmo_elapsed += real_dt
		if _dodge_slowmo_elapsed >= _dodge_slowmo_duration:
			_perfect_dodge_slowmo_active = false
			_dodge_slowmo_elapsed = 0.0
	if _cinematic_slowmo_active:
		_cinematic_slowmo_elapsed += real_dt
		if _cinematic_slowmo_elapsed >= _cinematic_slowmo_duration:
			_cinematic_slowmo_active = false
			_cinematic_slowmo_elapsed = 0.0
	_apply_effective_time_scale()


func _physics_process(_delta: float) -> void:
	if is_paused_for_step():
		if not single_step_requested:
			return
	physics_frame += 1
	if combo_count > 0:
		combo_decay_frames -= 1
		if combo_decay_frames <= 0:
			reset_combo()


func is_paused_for_step() -> bool:
	return time_scale_index == TIME_SCALES.size() - 1


func consume_single_step_flag() -> bool:
	if single_step_requested:
		single_step_requested = false
		return true
	return false


func request_single_step() -> void:
	if is_paused_for_step():
		single_step_requested = true


func cycle_time_scale() -> void:
	time_scale_index = (time_scale_index + 1) % TIME_SCALES.size()
	_apply_effective_time_scale()
	debug_flags_changed.emit()


func current_debug_time_scale_label() -> String:
	var ts: float = TIME_SCALES[time_scale_index]
	if ts == 0.0:
		return "PAUSED (F4 Step)"
	return "%.2fx" % ts


## Snaps to the nearest PRACTICE_SCALES tier (1.0/0.5/0.25) and activates the
## channel when below 1.0. A scale of exactly 1.0 deactivates it.
func set_practice_slowmo(scale_value: float) -> void:
	var snapped: float = 1.0
	var best_delta: float = absf(scale_value - 1.0)
	for tier: float in PRACTICE_SCALES:
		var delta: float = absf(scale_value - tier)
		if delta < best_delta:
			best_delta = delta
			snapped = tier
	practice_slowmo_scale = snapped
	_practice_slowmo_active = snapped < 1.0
	_apply_effective_time_scale()
	debug_flags_changed.emit()


## Pause/page transitions deactivate the channel but keep the chosen tier, so
## resuming the same practice run restores it; reset_arena_state forgets it.
func set_practice_slowmo_active(enabled: bool) -> void:
	_practice_slowmo_active = enabled and practice_slowmo_scale < 1.0
	_apply_effective_time_scale()


func is_practice_slowmo_active() -> bool:
	return _practice_slowmo_active


func practice_slowmo_label() -> String:
	return "%.2fx" % practice_slowmo_scale


func toggle_hitboxes() -> void:
	show_hitboxes = not show_hitboxes
	debug_flags_changed.emit()


func toggle_debug_hud() -> void:
	show_debug_hud = not show_debug_hud
	debug_flags_changed.emit()


func toggle_combo_guide() -> void:
	show_combo_guide = not show_combo_guide
	debug_flags_changed.emit()


func set_input_device(device_kind: StringName) -> void:
	if last_input_device != device_kind:
		last_input_device = device_kind
		debug_flags_changed.emit()


func get_combo_rank() -> String:
	if combo_count >= 16:
		return "SS"
	if combo_count >= 11:
		return "S"
	if combo_count >= 7:
		return "A"
	if combo_count >= 4:
		return "B"
	if combo_count >= 2:
		return "C"
	if combo_count >= 1:
		return "D"
	return ""


## Flow-State style rank bonus: higher ranks accelerate I / O active skill cooldown recovery!
func get_flow_cooldown_scale() -> float:
	if combo_count >= 16:
		return 1.30
	if combo_count >= 11:
		return 1.20
	if combo_count >= 7:
		return 1.10
	return 1.00


func record_player_hit(
	attacker: Node,
	target: Node,
	effect: HitEffectData,
	move_id: StringName,
	move_label: String,
	hit_pos: Vector2,
	facing: int,
	outcome: Dictionary
) -> void:
	combo_count += 1
	combo_decay_frames = combo_decay_max_frames
	last_move_label = move_label
	var short_name := move_label.split(" ")[0]
	if move_chain_history.is_empty() or move_chain_history[move_chain_history.size() - 1] != short_name:
		move_chain_history.append(short_name)
		if move_chain_history.size() > 5:
			move_chain_history.pop_front()

	combo_changed.emit(combo_count, last_move_label)
	hit_resolved.emit(attacker, target, effect, move_id)
	var punch_vec := Vector2(float(facing) * effect.camera_punch_px, -effect.camera_punch_px * 0.45 if effect.is_launcher else (effect.camera_punch_px * 0.65 if effect.is_ground_slam else 0.0))
	camera_impulse_requested.emit(effect.camera_shake_trauma, effect.camera_zoom_punch, effect.camera_lift_bias, punch_vec)

	var armor_held := bool(outcome.get("armor_held", false))
	var broke_poise := bool(outcome.get("poise_broken", false))
	var launched := bool(outcome.get("launched", false))
	var is_counter := bool(outcome.get("counter_break", false))
	var is_back_break := bool(outcome.get("back_break", false))
	var actual_dmg := int(outcome.get("actual_damage", effect.damage))

	if is_counter:
		counter_break_triggered.emit(target, hit_pos)
		impact_flash_requested.emit(0.42, Color(1.0, 0.36, 0.30), true)
	elif is_back_break:
		back_break_triggered.emit(target, hit_pos)
		impact_flash_requested.emit(0.32, Color(1.0, 0.84, 0.32), true)

	if armor_held:
		armor_clanged.emit(target, hit_pos, actual_dmg)
		return

	if broke_poise:
		poise_broken.emit(target, hit_pos)
		impact_flash_requested.emit(0.54, Color(1.0, 0.84, 0.28), true)

	var kind: StringName = &"light"
	if move_id in [&"ground_iaido_hold_y", &"iaido_aftershock", &"skill_iaido_judgement", &"ult_ronin_flash"]:
		kind = &"iaido_beam"
		impact_flash_requested.emit(0.62, Color(1.0, 0.86, 0.36), true)
	elif move_id in [&"flash_counter", &"skill_thunder_flash"]:
		kind = &"flash_counter"
		impact_flash_requested.emit(0.60, Color(0.75, 0.98, 1.0), true)
	elif move_id in [&"ground_x5", &"air_x4", &"skill_phantom_barrage"]:
		kind = &"phantom"
		impact_flash_requested.emit(0.48, Color(0.78, 0.42, 1.0), true)
	elif move_id in [&"ground_flurry_y2", &"ground_heavy_y3", &"ground_x4_y", &"skill_crimson_cleave", &"ult_boss_warden", &"ult_boss_swordmaster"]:
		kind = &"crimson_exec"
		impact_flash_requested.emit(0.56 if effect.hitstop_frames >= 6 else 0.28, Color(1.0, 0.30, 0.28), effect.hitstop_frames >= 6)
	elif move_id == &"ground_flurry_xxxy":
		kind = &"flurry"
		impact_flash_requested.emit(0.46 if effect.hitstop_frames >= 5 else 0.24, Color(1.0, 0.50, 0.26), effect.hitstop_frames >= 5)
	elif move_id in [&"ground_x4", &"dash_cyclone_y", &"air_whirlwind_xy", &"air_x3", &"skill_moon_vortex", &"skill_blade_tempest"]:
		kind = &"whirlwind"
		impact_flash_requested.emit(0.28, Color(0.45, 0.94, 1.0), effect.hitstop_frames >= 4)
	elif effect.is_ground_slam or move_id in [&"skill_meteor_drop", &"ult_boss_kite"]:
		kind = &"slam"
		impact_flash_requested.emit(0.48, Color(1.0, 0.65, 0.28), true)
	elif launched or effect.is_launcher or move_id in [&"ground_breaker_y2", &"air_cyclone_lift", &"skill_dragon_ascend"]:
		kind = &"launcher"
		impact_flash_requested.emit(0.30, Color(1.0, 0.80, 0.38), true)
	elif effect.hitstop_frames >= 5:
		kind = &"heavy"
		impact_flash_requested.emit(0.24, Color(1.0, 0.72, 0.35), false)

	hit_visual_event.emit(hit_pos, actual_dmg, facing, kind)


func reset_combo() -> void:
	combo_count = 0
	combo_decay_frames = 0
	last_move_label = ""
	move_chain_history.clear()
	combo_changed.emit(0, "")


func is_reward_bullet_time_active() -> bool:
	return _reward_slowmo_active


func get_reward_bullet_time_remaining() -> float:
	if not _reward_slowmo_active:
		return 0.0
	return maxf(0.0, _reward_slowmo_duration - _reward_slowmo_elapsed)


func trigger_reward_bullet_time(player: Node, enemy: Node, world_pos: Vector2, duration_sec: float = REWARD_BULLET_TIME_DURATION, scale_factor: float = REWARD_BULLET_TIME_SCALE) -> void:
	_reward_slowmo_active = true
	_reward_slowmo_elapsed = 0.0
	_reward_slowmo_duration = duration_sec
	_reward_slowmo_scale = scale_factor
	last_reward_bullet_time_sec = duration_sec
	_apply_effective_time_scale()
	reward_mob_defeated.emit(enemy, player, world_pos)
	camera_impulse_requested.emit(0.42, 0.06, 0.0, Vector2.ZERO)
	impact_flash_requested.emit(0.46, Color(1.0, 0.88, 0.36), true)
	trigger_joy_rumble(0.50, 0.45, 0.14)


func trigger_perfect_dodge_slowmo(player: Node, enemy: Node, duration_sec: float = 0.56, scale_factor: float = 0.18) -> void:
	_perfect_dodge_slowmo_active = true
	_dodge_slowmo_elapsed = 0.0
	_dodge_slowmo_duration = duration_sec
	_dodge_slowmo_scale = scale_factor
	last_perfect_dodge_bullet_time_sec = duration_sec
	_apply_effective_time_scale()
	perfect_dodge_triggered.emit(player, enemy)
	camera_impulse_requested.emit(0.24, 0.035, 0.0, Vector2.ZERO)
	impact_flash_requested.emit(0.24, Color(0.24, 0.92, 1.0), false)


func end_perfect_dodge_slowmo() -> void:
	if not _perfect_dodge_slowmo_active:
		return
	_perfect_dodge_slowmo_active = false
	_dodge_slowmo_elapsed = 0.0
	_apply_effective_time_scale()


func request_attack_token(enemy_id: int, is_elite: bool = false, is_boss: bool = false) -> bool:
	if _active_attack_tokens.has(enemy_id):
		return true
	if is_boss:
		_active_attack_tokens[enemy_id] = true
		return true
	var stagger_ok := (physics_frame - _last_token_grant_frame) >= MIN_ATTACK_STAGGER_FRAMES
	if not stagger_ok and not (is_elite and _active_attack_tokens.is_empty()):
		return false
	var cap := MAX_MELEE_TOKENS + (1 if is_elite else 0)
	if _active_attack_tokens.size() >= cap:
		return false
	_active_attack_tokens[enemy_id] = true
	_last_token_grant_frame = physics_frame
	return true


func release_attack_token(enemy_id: int) -> void:
	_active_attack_tokens.erase(enemy_id)


func get_active_token_count() -> int:
	return _active_attack_tokens.size()


func has_attack_token(enemy_id: int) -> bool:
	return _active_attack_tokens.has(enemy_id)


func request_ranged_token(enemy_id: int) -> bool:
	if _active_ranged_tokens.has(enemy_id):
		return true
	if (physics_frame - _last_ranged_grant_frame) < MIN_RANGED_STAGGER_FRAMES:
		return false
	if _active_ranged_tokens.size() >= MAX_RANGED_TOKENS:
		return false
	_active_ranged_tokens[enemy_id] = true
	_last_ranged_grant_frame = physics_frame
	return true


func release_ranged_token(enemy_id: int) -> void:
	_active_ranged_tokens.erase(enemy_id)


func get_active_ranged_token_count() -> int:
	return _active_ranged_tokens.size()


func trigger_joy_rumble(weak: float, strong: float, duration: float) -> void:
	if not SettingsManager.rumble_enabled or DisplayServer.get_name() == "headless" or last_input_device != &"gamepad":
		return
	var pads := Input.get_connected_joypads()
	for pad_id: int in pads:
		Input.start_joy_vibration(pad_id, weak, strong, duration)


func trigger_kill_slowmo(_world_pos: Vector2, duration_sec: float = 0.16, scale_factor: float = 0.28) -> void:
	if _execution_slowmo_active:
		return
	camera_impulse_requested.emit(0.52, 0.07, 0.0, Vector2.ZERO)
	impact_flash_requested.emit(0.56, Color(1.0, 0.42, 0.34), true)
	play_cinematic_slowmo(duration_sec, scale_factor)


## Poise-Break Execution Bullet-Time (破韧斩杀 · 子弹时间):
## Elites (6 hits): 0.36s @ 0.16x cinematic bullet-time; Mobs (3 hits): crisp 0.22s @ 0.24x mini bullet-time!
func trigger_elite_execution_slowmo(
	enemy: Node,
	world_pos: Vector2,
	facing: int,
	is_elite: bool = true,
	duration_sec: float = -1.0,
	scale_factor: float = -1.0
) -> void:
	var eff_dur := duration_sec if duration_sec > 0.0 else (0.36 if is_elite else 0.22)
	var eff_scale := scale_factor if scale_factor > 0.0 else (0.16 if is_elite else 0.24)
	last_execution_bullet_time_sec = eff_dur
	elite_executed.emit(enemy, world_pos, facing, is_elite)
	camera_impulse_requested.emit(0.84 if is_elite else 0.62, 0.14 if is_elite else 0.09, 0.0, Vector2(float(facing) * (20.0 if is_elite else 14.0), -8.0))
	impact_flash_requested.emit(0.76 if is_elite else 0.54, Color(1.0, 0.26, 0.28) if is_elite else Color(1.0, 0.72, 0.26), true)
	trigger_joy_rumble(0.85 if is_elite else 0.55, 1.0 if is_elite else 0.72, 0.22 if is_elite else 0.12)
	_execution_slowmo_active = true
	_exec_slowmo_elapsed = 0.0
	_exec_slowmo_duration = eff_dur
	_exec_slowmo_scale = eff_scale
	_apply_effective_time_scale()


## Wave 11 胜负手 channel: held at a fixed scale until ArenaSession ends it.
## Deliberately separate from cinematic, which other channels suppress.
func begin_duel_slowmo(scale_factor: float = 0.05) -> void:
	_duel_slowmo_active = true
	_duel_slowmo_scale = clampf(scale_factor, 0.01, 1.0)
	_apply_effective_time_scale()


func end_duel_slowmo() -> void:
	if not _duel_slowmo_active:
		return
	_duel_slowmo_active = false
	_apply_effective_time_scale()


func is_duel_slowmo_active() -> bool:
	return _duel_slowmo_active


func play_cinematic_slowmo(duration_sec: float, scale_factor: float) -> void:
	if _perfect_dodge_slowmo_active or _execution_slowmo_active or _reward_slowmo_active or _duel_slowmo_active:
		return
	_cinematic_slowmo_active = true
	_cinematic_slowmo_elapsed = 0.0
	_cinematic_slowmo_duration = duration_sec
	_cinematic_slowmo_scale = scale_factor
	_apply_effective_time_scale()


func end_slowmo() -> void:
	_perfect_dodge_slowmo_active = false
	_execution_slowmo_active = false
	_reward_slowmo_active = false
	_cinematic_slowmo_active = false
	_duel_slowmo_active = false
	# Practice channel: deactivate only — the chosen tier survives page changes
	# (see set_practice_slowmo_active) but never survives reset_arena_state.
	_practice_slowmo_active = false
	_exec_slowmo_elapsed = 0.0
	_dodge_slowmo_elapsed = 0.0
	_reward_slowmo_elapsed = 0.0
	_cinematic_slowmo_elapsed = 0.0
	_apply_effective_time_scale()


func reset_arena_state() -> void:
	end_slowmo()
	_active_attack_tokens.clear()
	_last_token_grant_frame = -999
	_active_ranged_tokens.clear()
	_last_ranged_grant_frame = -999
	time_scale_index = 0
	practice_slowmo_scale = 1.0
	_practice_slowmo_active = false
	single_step_requested = false
	Engine.time_scale = 1.0
	hit_registry.clear()
	reset_combo()
	debug_flags_changed.emit()
