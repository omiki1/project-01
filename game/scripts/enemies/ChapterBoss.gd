class_name ChapterBoss
extends EnemyController

## Solo duel & Boss Rush chapter boss controller.
## All 3 bosses feature dedicated CC0 templates, 1:1 player-matched stature (~96-98px),
## full 2.5D depth-lane AI, melee + deflectable ranged attacks,
## and 100% sprite-sheet VFX telegraphs/auras (zero hand-drawn VFX geometry!).
signal crimson_phase_started

enum Kind { WARDEN, KITE, SWORDMASTER }
enum CrimsonBeat { NONE, GATHER, CLEAVE, EXPAND }
const CRIMSON_TRANSITION_FRAMES := 42
enum Move {
	SWEEP,
	HAMMER,
	DIVE,
	CUT,
	MOON,
	FAN,
	EMBER_ORB,
	MOON_WAVE,
	FLAME_CHARGE,
	MAGMA_PILLARS,
	GALE_VORTEX,
	SKY_BARRAGE,
	JUDGEMENT_CUT,
	PHANTOM_MIRAGE,
}
const NAMES := ["焚灯守 · 铁岳", "巡天鸦 · 归羽", "浪人剑圣 · 绯月"]
const COLORS := [Color("ffa65c"), Color("88eeff"), Color("ff617a")]
const HINTS := ["火油可削韧，跃过扫地/冲锋，弹返火球并清亲卫", "避开落点与旋涡，挥刀弹返羽箭，借妖鸦踩头空连", "重击拼刀、弹返剑气，瞬步闪开影袭与次元血斩"]
const WARNINGS := [
	"焚地横扫  ·  跳跃", "碎岩重劈  ·  穿背", "坠空斩  ·  离开落点",
	"居合连斩  ·  瞬步", "绯月断潮  ·  上高台或一闪", "三羽散射  ·  挥刀弹返",
	"焚灯火球  ·  挥刀弹返", "绯月剑气  ·  挥刀弹返",
	"烈焰冲锋  ·  跃起或瞬步", "地火熔柱  ·  避开光环",
	"青岚旋涡  ·  瞬步脱身", "天羽齐落  ·  挥刀弹返",
	"次元血斩  ·  离开红圈", "绯影瞬斩  ·  瞬步反击",
]
const FAN_ANGLES := [-0.42, 0.0, 0.42]
const ENRAGED_FAN_ANGLES := [-0.58, -0.29, 0.0, 0.29, 0.58]
const EMBER_ANGLES := [0.0]
const ENRAGED_EMBER_ANGLES := [-0.22, 0.0, 0.22]
const MOON_WAVE_ANGLES := [0.0]
const ENRAGED_MOON_WAVE_ANGLES := [-0.18, 0.0, 0.18]
const VORTEX_ANGLES := [0.0, 1.0472, 2.0944, 3.1416, -2.0944, -1.0472]
const ENRAGED_VORTEX_ANGLES := [0.0, 0.7854, 1.5708, 2.3562, 3.1416, -2.3562, -1.5708, -0.7854]
const BOSS_FIRST_SUMMON_FRAMES := 175
const BOSS_PERIODIC_SUMMON_FRAMES := 480

const MAX_HP_BY_KIND: Array[int] = [960, 1240, 1560]
const MAX_POISE_BY_KIND: Array[int] = [185, 215, 250]
const MOVE_SPEED_BY_KIND: Array[float] = [285.0, 415.0, 440.0]
const BASE_COOLDOWN_BY_KIND: Array[int] = [14, 11, 8]
const ENRAGED_COOLDOWN_BY_KIND: Array[int] = [8, 6, 4]
const BOSS_SPRITE_FOLDERS: Array[String] = [
	"res://assets/sprites/boss_warden",
	"res://assets/sprites/boss_kite",
	"res://assets/sprites/boss_swordmaster",
]
const BOSS_FOOT_OFFSETS: Array[float] = [42.0, 17.0, 20.0]
# Head-to-feet human body heights in Idle.png (excludes Warden's 42px raised staff flame).
const BOSS_IDLE_PIXEL_HEIGHTS: Array[float] = [53.0, 36.0, 45.0]
const SPRITE_SCALE_BY_KIND: Array[float] = [1.80, 2.68, 2.16]
const HURTBOX_BY_KIND: Array[Vector2] = [Vector2(44.0, 96.0), Vector2(44.0, 96.0), Vector2(46.0, 98.0)]
const RUSH_HP_MULTS: Array[float] = [1.00, 1.15, 1.30]
const RUSH_POISE_MULTS: Array[float] = [1.00, 1.15, 1.30]
const RUSH_SPEED_MULTS: Array[float] = [1.00, 1.10, 1.20]
const RUSH_TEMPO_SCALES: Array[float] = [1.00, 0.90, 0.82]

const BOSS_WARDEN_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 8, "fps": 10.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 12.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 8, "fps": 15.0, "loop": false},
	&"Attack2": {"file": "Attack2.png", "frames": 8, "fps": 15.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 7, "fps": 10.0, "loop": false},
}
const BOSS_KITE_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 10, "fps": 11.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 14.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 2, "fps": 10.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 6, "fps": 15.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 10, "fps": 11.0, "loop": false},
}
const BOSS_SWORDMASTER_ANIMS: Dictionary = {
	&"Idle": {"file": "Idle.png", "frames": 10, "fps": 12.0, "loop": true},
	&"Run": {"file": "Run.png", "frames": 8, "fps": 15.0, "loop": true},
	&"Jump": {"file": "Jump.png", "frames": 3, "fps": 12.0, "loop": false},
	&"Fall": {"file": "Fall.png", "frames": 3, "fps": 12.0, "loop": false},
	&"Attack1": {"file": "Attack1.png", "frames": 7, "fps": 17.0, "loop": false},
	&"Attack2": {"file": "Attack2.png", "frames": 7, "fps": 17.0, "loop": false},
	&"Attack3": {"file": "Attack3.png", "frames": 8, "fps": 18.0, "loop": false},
	&"TakeHit": {"file": "TakeHit.png", "frames": 3, "fps": 14.0, "loop": false},
	&"Death": {"file": "Death.png", "frames": 7, "fps": 11.0, "loop": false},
}
const FLOOR := ArenaGridOverlay.FLOOR_Y

# Real Pixel-Art VFX Sprite Sheets for Boss Auras & Forecasts (zero hand-drawn shapes!)
const VORTEX_TEX := preload("res://assets/vfx/fx_boss_vortex.png")
const FIRE_WALL_TEX := preload("res://assets/vfx/fx_fire_wall.png")
const HALO_TEX := preload("res://assets/vfx/fx_ground_halo.png")
const RING_TEX := preload("res://assets/vfx/fx_shockwave_ring.png")
const SLASH_RED_TEX := preload("res://assets/vfx/slash_crimson_arc.png")
const SLASH_GOLD_TEX := preload("res://assets/vfx/slash_gold_arc.png")
const GLINT_TEX := preload("res://assets/vfx/fx_glint_star.png")
const EMBER_TEX := preload("res://assets/vfx/proj_ember_orb.png")
const MOON_TEX := preload("res://assets/vfx/proj_moon_wave.png")
const DART_TEX := preload("res://assets/vfx/proj_feather_dart.png")
const GLOW_TEX := preload("res://assets/arena/glow.tres")

var kind: Kind
var rush_tier: int = -1
var phase := 1
var crimson_beat: CrimsonBeat = CrimsonBeat.NONE
var _crimson_transition_frame: int = 0
var _crimson_origin: Vector2 = Vector2.ZERO
var _crimson_origin_z: float = 0.0
var move := Move.SWEEP
var _sequence := 0
var _followups := 0
var _followup_move := -1
var _takeoff := Vector2.ZERO
var _landing := Vector2.ZERO
var _takeoff_z: float = 0.0
var _landing_z: float = 0.0
var _zone_depth_z: float = 0.0
var _zone_positions: Array[Vector2] = []
var _mirage_warped: bool = false
var _duel_ticks: int = 0
var _summon_cooldown_frames: int = BOSS_FIRST_SUMMON_FRAMES
var _enrage_summon_done: bool = false
# Generic moon-edict hooks (Wave 7): rule fields only, never a moon id branch.
var moon_rule: Dictionary = {}
var _moon_tempo_mult: float = 1.0
var _moon_telegraph_mult: float = 1.0
var _moon_summons_enabled: bool = true
# Generic training hooks (拆招谱): forced_move >= 0 pins every attack to that
# ChapterBoss.Move with no follow-ups; summons_enabled=false suppresses minion
# summons. Neither field branches on any mode/id inside the boss.
var forced_move: int = -1
var summons_enabled: bool = true


static func get_rush_hp(id: int, tier: int) -> int:
	var base_hp: int = MAX_HP_BY_KIND[clampi(id, 0, MAX_HP_BY_KIND.size() - 1)]
	if tier < 0:
		return base_hp
	var m: float = RUSH_HP_MULTS[clampi(tier, 0, RUSH_HP_MULTS.size() - 1)]
	return int(round(float(base_hp) * m))


static func get_rush_poise(id: int, tier: int) -> int:
	var base_poise: int = MAX_POISE_BY_KIND[clampi(id, 0, MAX_POISE_BY_KIND.size() - 1)]
	if tier < 0:
		return base_poise
	var m: float = RUSH_POISE_MULTS[clampi(tier, 0, RUSH_POISE_MULTS.size() - 1)]
	return int(round(float(base_poise) * m))


func configure_duel(id: Kind, p_rush_tier: int = -1) -> void:
	kind = id
	rush_tier = p_rush_tier
	moon_rule = {}
	_moon_tempo_mult = 1.0
	_moon_telegraph_mult = 1.0
	_moon_summons_enabled = true
	forced_move = -1
	summons_enabled = true
	show_overhead_health = false
	var hp: int = get_rush_hp(int(id), rush_tier)
	var poise: int = get_rush_poise(int(id), rush_tier)
	var spd_mult: float = RUSH_SPEED_MULTS[clampi(rush_tier, 0, RUSH_SPEED_MULTS.size() - 1)] if rush_tier >= 0 else 1.0
	runtime.reset(hp, poise, -1 if target_player.position.x < position.x else 1)
	phase = 1
	crimson_beat = CrimsonBeat.NONE
	_crimson_transition_frame = 0
	_crimson_origin = Vector2.ZERO
	_crimson_origin_z = 0.0
	_sequence = 0
	_followups = 0
	_followup_move = -1
	_takeoff_z = depth_z
	_landing_z = depth_z
	_zone_depth_z = depth_z
	depth_vel = 0.0
	_zone_positions.clear()
	_mirage_warped = false
	_duel_ticks = 0
	_summon_cooldown_frames = BOSS_FIRST_SUMMON_FRAMES
	_enrage_summon_done = false
	_attack_cooldown_frames = 55
	move_speed = MOVE_SPEED_BY_KIND[id] * spd_mult
	var sprite_scale: float = SPRITE_SCALE_BY_KIND[id]
	var folder: String = BOSS_SPRITE_FOLDERS[id]
	var foot_offset: float = BOSS_FOOT_OFFSETS[id]
	sprite_folder_used = folder
	match kind:
		Kind.WARDEN:
			animator.setup_sprite_set(folder, BOSS_WARDEN_ANIMS, 1, sprite_scale, foot_offset, Color("ffd29c"))
		Kind.KITE:
			animator.setup_sprite_set(folder, BOSS_KITE_ANIMS, 1, sprite_scale, foot_offset, Color("aee8ff"))
		Kind.SWORDMASTER:
			animator.setup_sprite_set(folder, BOSS_SWORDMASTER_ANIMS, 1, sprite_scale, foot_offset, Color("ffa4b4"))
	animator.set_facing(runtime.facing)
	animator.trigger_aura(COLORS[kind], 0.85)
	if hurtbox != null:
		var h_box: Vector2 = HURTBOX_BY_KIND[id]
		hurtbox.set_box_size(h_box, Vector2(0.0, -h_box.y * 0.5))
	if _body_shape != null and _body_shape.shape is RectangleShape2D:
		var b_rect := (_body_shape.shape as RectangleShape2D).duplicate() as RectangleShape2D
		var h_box: Vector2 = HURTBOX_BY_KIND[id]
		b_rect.size = Vector2(h_box.x * 0.82, h_box.y * 0.96)
		_body_shape.shape = b_rect
		_body_shape.position = Vector2(0.0, -b_rect.size.y * 0.5)


## Apply a moon-edict rule dictionary (see MoonLibrary). Telegraph is clamped
## to >= 1.0 so an edict can only lengthen warning windows, never shorten them.
func configure_moon(rule: Dictionary) -> void:
	moon_rule = rule.duplicate(true)
	if rule.is_empty():
		_moon_tempo_mult = 1.0
		_moon_telegraph_mult = 1.0
		_moon_summons_enabled = true
		summons_enabled = true
		return
	_moon_tempo_mult = maxf(0.01, float(rule.get("tempo_mult", 1.0)))
	_moon_telegraph_mult = maxf(1.0, float(rule.get("telegraph_mult", 1.0)))
	_moon_summons_enabled = bool(rule.get("summons_enabled", true))
	summons_enabled = _moon_summons_enabled


func get_hazard_zone_depth_z() -> float:
	return _zone_depth_z


func get_archetype_label() -> String:
	return NAMES[kind]


func get_rendered_height_px() -> float:
	return BOSS_IDLE_PIXEL_HEIGHTS[kind] * SPRITE_SCALE_BY_KIND[kind]


func get_visual_scale() -> float:
	return get_rendered_height_px() / 39.0


func is_enraged() -> bool:
	if kind == Kind.SWORDMASTER:
		return phase >= 2
	return runtime.hp * 2 <= runtime.max_hp


func is_in_crimson_transition() -> bool:
	return crimson_beat != CrimsonBeat.NONE


func is_air_chase_target() -> bool:
	return kind == Kind.KITE and not runtime.is_grounded


func _minimum_hp() -> int:
	return runtime.max_hp / 2 if kind == Kind.SWORDMASTER and phase == 1 else 0


func get_break_exec_threshold() -> int:
	return 0 if _minimum_hp() > 0 else ELITE_BREAK_EXEC_HITS


## Wave 11 胜负手「黑白一闪」execution: the only path that kills a boss
## through the duel finisher. Mirrors the standard lethal-hit death route in
## EnemyController.receive_hit (DEAD state + Death anim + enemy_defeated) so
## CombatArena's existing defeat/settlement split handles everything after.
## Deliberately bypasses the poise-break burst (which never kills bosses and
## keeps unit tests for that path byte-identical when the switch is off).
func apply_duel_finisher() -> bool:
	if state == State.DEAD:
		return false
	runtime.hp = 0
	_dead_cleanup_frames = 0
	last_hit_move_id = &"duel_finisher"
	_enter_state(State.DEAD)
	if animator != null:
		animator.play(&"Death", true)
	CombatDirector.enemy_defeated.emit(self, global_position + Vector2(0.0, -48.0))
	return true


func step_combat_tick(delta: float) -> void:
	if state != State.DEAD and kind == Kind.SWORDMASTER and phase == 1 and runtime.hp <= _minimum_hp():
		phase = 2
		_sequence = 0
		_followups = 0
		_enter_state(State.IDLE)
		velocity = Vector2.ZERO
		depth_vel = 0.0
		_followup_move = -1
		runtime.hitstop_frames = 0
		runtime.poise = runtime.max_poise
		_whiff_backbreak_used = false
		runtime.poise_broken_frames = 0
		runtime.invuln_frames = CRIMSON_TRANSITION_FRAMES
		if hurtbox != null:
			hurtbox.set_vulnerable(false)
		_attack_cooldown_frames = 6
		crimson_beat = CrimsonBeat.GATHER
		_crimson_transition_frame = 0
		_crimson_origin = Vector2(global_position.x, get_plane_y())
		_crimson_origin_z = depth_z
		if animator != null:
			animator.trigger_aura(COLORS[kind], 0.9)
		crimson_phase_started.emit()
	if crimson_beat != CrimsonBeat.NONE:
		_step_crimson_transition(delta)
		return
	if state != State.DEAD and runtime.hitstop_frames <= 0 and target_player != null and target_player.state != PlayerController.State.DEAD:
		_duel_ticks += 1
		if _summon_cooldown_frames > 0:
			_summon_cooldown_frames -= 1
		var can_summon_now := summons_enabled and _moon_summons_enabled and state in [State.IDLE, State.APPROACH, State.ATTACK_RECOVERY] and runtime.invuln_frames <= 0
		if can_summon_now:
			if not _enrage_summon_done and is_enraged() and _duel_ticks >= 95 and _count_alive_boss_minions() < 2:
				_enrage_summon_done = true
				trigger_boss_summon(true)
				_summon_cooldown_frames = BOSS_PERIODIC_SUMMON_FRAMES
			elif _summon_cooldown_frames <= 0:
				trigger_boss_summon(false)
				_summon_cooldown_frames = BOSS_PERIODIC_SUMMON_FRAMES
	super.step_combat_tick(delta)


func _step_crimson_transition(delta: float) -> void:
	_crimson_transition_frame += 1
	runtime.poise = runtime.max_poise
	runtime.poise_broken_frames = 0
	runtime.invuln_frames = maxi(0, CRIMSON_TRANSITION_FRAMES - _crimson_transition_frame)
	velocity = Vector2.ZERO
	depth_vel = 0.0

	if _crimson_transition_frame <= 16:
		crimson_beat = CrimsonBeat.GATHER
		var t := clampf(float(_crimson_transition_frame) / 16.0, 0.0, 1.0)
		var s := smoothstep(0.0, 1.0, t)
		depth_z = DepthPlane.clamp_z(lerpf(_crimson_origin_z, 0.0, s))
		var next_plane_y := lerpf(_crimson_origin.y, FLOOR, s) - sin(t * PI) * 86.0
		global_position = Vector2(lerpf(_crimson_origin.x, 0.0, s), next_plane_y + depth_z)
		z_index = DepthPlane.actor_z_index(depth_z)
		_grounded_25d = t >= 1.0
		runtime.is_grounded = _grounded_25d
		if absf(_crimson_origin.x) > 8.0:
			runtime.facing = -1 if _crimson_origin.x > 0.0 else 1
		elif target_player != null:
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
		if animator != null:
			animator.set_facing(runtime.facing)
			if _crimson_transition_frame == 1:
				animator.play(&"Jump", true)
				animator.trigger_aura(COLORS[kind], 0.9)
			elif _crimson_transition_frame % 3 == 0:
				animator.trigger_aura(COLORS[kind], 0.9)
		if _crimson_transition_frame % 3 == 0 and afterimage_pool != null and animator != null:
			afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.26)
	elif _crimson_transition_frame <= 30:
		crimson_beat = CrimsonBeat.CLEAVE
		depth_z = 0.0
		global_position = Vector2(0.0, FLOOR)
		z_index = DepthPlane.actor_z_index(0.0)
		_grounded_25d = true
		runtime.is_grounded = true
		if target_player != null:
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
		if animator != null:
			animator.set_facing(runtime.facing)
		if _crimson_transition_frame == 17:
			if animator != null:
				animator.play(&"Attack3", true)
				animator.trigger_aura(COLORS[kind], 0.95)
			if slash_vfx != null:
				slash_vfx.spawn_dust_ring(global_position, 1.45)
			CombatDirector.telegraph_pinged.emit(self, global_position + Vector2(0.0, -56.0))
	else:
		crimson_beat = CrimsonBeat.EXPAND
		depth_z = 0.0
		global_position = Vector2(0.0, FLOOR)
		z_index = DepthPlane.actor_z_index(0.0)
		_grounded_25d = true
		runtime.is_grounded = true
		if target_player != null:
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
		if animator != null:
			animator.set_facing(runtime.facing)
			if _crimson_transition_frame == 31:
				animator.play(&"Idle", true)
		if _crimson_transition_frame >= CRIMSON_TRANSITION_FRAMES:
			crimson_beat = CrimsonBeat.NONE
			runtime.invuln_frames = 0
			velocity = Vector2.ZERO
			depth_vel = 0.0
			_enter_state(State.IDLE)
			if hurtbox != null:
				hurtbox.set_vulnerable(true)

	if crimson_beat != CrimsonBeat.NONE and hurtbox != null:
		hurtbox.set_vulnerable(false)
	if animator != null:
		animator.tick_visual(delta, false)
	queue_redraw()


func _count_alive_boss_minions() -> int:
	var parent_node := get_parent()
	if parent_node == null:
		return 0
	var count := 0
	for child: Node in parent_node.get_children():
		if child is EnemyController and (child as EnemyController).is_boss_minion and (child as EnemyController).state != EnemyController.State.DEAD:
			count += 1
	return count


func trigger_boss_summon(is_enrage_wave: bool = false) -> void:
	if state == State.DEAD or not summons_enabled or not _moon_summons_enabled:
		return
	var anchor_x := target_player.global_position.x if target_player != null else global_position.x
	var left_x := clampf(anchor_x - 270.0, -arena_half_width + 78.0, arena_half_width - 78.0)
	var right_x := clampf(anchor_x + 270.0, -arena_half_width + 78.0, arena_half_width - 78.0)
	if absf(right_x - left_x) < 160.0:
		left_x = clampf(-260.0, -arena_half_width + 78.0, arena_half_width - 78.0)
		right_x = clampf(260.0, -arena_half_width + 78.0, arena_half_width - 78.0)
	var anchor_z := target_player.depth_z if target_player != null else depth_z
	var z_back := DepthPlane.clamp_z(anchor_z - 24.0)
	var z_front := DepthPlane.clamp_z(anchor_z + 24.0)
	var specs: Array = []
	match kind:
		Kind.WARDEN:
			if is_enrage_wave:
				specs = [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR, "z": z_back},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": right_x, "y": FLOOR, "z": z_front},
				]
			else:
				specs = [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR, "z": z_back},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": right_x, "y": ArenaGridOverlay.PLATFORM_Y, "z": 0.0},
				]
		Kind.KITE:
			if is_enrage_wave:
				specs = [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": left_x, "y": FLOOR - 195.0, "z": z_back},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": right_x, "y": FLOOR - 205.0, "z": z_front},
				]
			else:
				specs = [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": right_x, "y": FLOOR - 195.0, "z": z_front},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR, "z": z_back},
				]
		Kind.SWORDMASTER:
			if is_enrage_wave:
				specs = [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": left_x, "y": FLOOR, "z": z_back},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": right_x, "y": FLOOR - 195.0, "z": z_front},
				]
			else:
				specs = [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": right_x, "y": FLOOR, "z": z_front},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR, "z": z_back},
				]
	if animator != null:
		animator.trigger_aura(COLORS[kind], 0.52)
	CombatDirector.boss_summon_requested.emit(self, specs)


func _is_whiff_eligible() -> bool:
	if _whiff_backbreak_used:
		return false
	if _ranged_shot_queued:
		return false
	if telegraph_frames < 12:
		return false
	if _get_attack_z_band() > 46.0:
		return false
	return move in [Move.SWEEP, Move.HAMMER, Move.CUT, Move.PHANTOM_MIRAGE]


func _get_attack_z_band() -> float:
	if move == Move.MOON:
		return DepthPlane.Z_FULL_LANE_BAND
	if move in [Move.SWEEP, Move.HAMMER, Move.DIVE, Move.PHANTOM_MIRAGE]:
		return 46.0
	return DepthPlane.Z_HIT_BAND


func _compute_projectile_depth_vel(plane_dist: float, proj_speed: float, target_z: float) -> float:
	var flight_t := clampf(plane_dist / maxf(1.0, proj_speed), 0.12, 1.2)
	return clampf((target_z - depth_z) / flight_t, -260.0, 260.0)


func _clamp_arena_x(x: float, margin: float = 50.0) -> float:
	var min_x := -arena_half_width + margin
	var max_x := arena_half_width - margin
	if plane_bounds != null and plane_bounds.gates_locked:
		min_x = maxf(min_x, plane_bounds.left_gate_x + 18.0 + 22.0)
		max_x = minf(max_x, plane_bounds.right_gate_x - 18.0 - 22.0)
	return clampf(x, min_x, max_x)


func _tick_approach(delta: float) -> void:
	if target_player == null or target_player.state == PlayerController.State.DEAD:
		_enter_state(State.IDLE)
		return
	var gap_x := target_player.global_position.x - global_position.x
	var gap_y := target_player.get_plane_y() - get_plane_y()
	var gap_z := target_player.depth_z - depth_z
	runtime.facing = 1 if gap_x >= 0.0 else -1
	animator.set_facing(runtime.facing)
	var distance := absf(gap_x)
	var flying := kind == Kind.KITE and runtime.poise > 0
	var reach := 560.0 if flying or phase == 2 else 185.0
	var needs_z_align := false
	if kind == Kind.WARDEN:
		var w_slot := _sequence % 5
		if _sequence == 0:
			reach = 310.0 if gap_y > -75.0 else 196.0
		elif w_slot in [2, 3, 4]:
			reach = 580.0
		else:
			reach = 310.0 if w_slot == 0 and gap_y > -75.0 else 210.0
		needs_z_align = (w_slot == 0 and gap_y > -75.0) or w_slot == 1 or w_slot == 3
	elif kind == Kind.SWORDMASTER:
		if phase == 1:
			var p1_slot := _sequence % 4
			if p1_slot in [1, 2, 3]:
				reach = 580.0
			needs_z_align = p1_slot == 0
		else:
			var p2_slot := _sequence % 6
			if p2_slot == 2:
				reach = 195.0
			needs_z_align = p2_slot == 2
	var on_elevated := (not flying) and _grounded_25d and get_plane_y() < FLOOR - 40.0
	if flying:
		var altitude := FLOOR - 190.0 + 22.0 * sin(CombatDirector.physics_frame * 0.08)
		velocity.y = clampf((altitude - get_plane_y()) * 5.0, -360.0, 360.0)
	else:
		if on_elevated and gap_y > 60.0:
			_drop_through_frames = 12
			global_position.y += 3.0
			velocity.y = 120.0
			depth_vel = 0.0
			runtime.is_grounded = false
			_grounded_25d = false
			return
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	var closing := distance > (245.0 if flying else 94.0)
	var pressure_speed := move_speed * (1.10 if kind == Kind.SWORDMASTER and phase == 2 else 1.0)
	velocity.x = runtime.facing * pressure_speed if closing else 0.0
	var goal_z := target_player.depth_z
	if on_elevated:
		goal_z = clampf(goal_z, DepthPlane.PLATFORM_Z_MIN + 4.0, DepthPlane.PLATFORM_Z_MAX - 4.0)
	var track_dz := goal_z - depth_z
	if absf(track_dz) > 14.0:
		depth_vel = clampf(track_dz * 5.0, -pressure_speed * 0.62, pressure_speed * 0.62)
	else:
		depth_vel = move_toward(depth_vel, 0.0, 1600.0 * delta)
	animator.play(&"Jump" if flying else (&"Run" if (closing or absf(track_dz) > 18.0) else &"Idle"))
	if _attack_cooldown_frames > 0 or distance > reach or (not flying and not _grounded_25d):
		return
	if needs_z_align and absf(gap_z) > DepthPlane.Z_HIT_BAND * 0.95:
		return
	if CombatDirector.request_attack_token(get_instance_id(), true, true):
		_start_enemy_attack()


func _start_enemy_attack() -> void:
	if target_player == null:
		return
	if forced_move >= 0:
		move = forced_move as Move
		_followups = 0
		_followup_move = -1
		_sequence += 1
		_prepare_strike(false)
		return
	var gap_x := target_player.global_position.x - global_position.x
	var gap_y := target_player.get_plane_y() - get_plane_y()
	_followups = 0
	_followup_move = -1
	match kind:
		Kind.WARDEN:
			var w_slot := _sequence % 5
			if w_slot == 0 and gap_y > -75.0:
				move = Move.SWEEP
			elif w_slot == 1:
				move = Move.HAMMER
			elif w_slot == 2:
				move = Move.EMBER_ORB
			elif w_slot == 3:
				move = Move.FLAME_CHARGE
			else:
				move = Move.MAGMA_PILLARS
			if move == Move.FLAME_CHARGE:
				_followups = 1
				_followup_move = int(Move.HAMMER if is_enraged() else Move.SWEEP)
			elif is_enraged():
				_followups = 1
				if move == Move.SWEEP:
					_followup_move = int(Move.HAMMER)
				elif move == Move.HAMMER:
					_followup_move = int(Move.EMBER_ORB)
				elif move == Move.MAGMA_PILLARS:
					_followup_move = int(Move.FLAME_CHARGE)
				else:
					_followup_move = int(Move.SWEEP)
		Kind.KITE:
			var k_slot := _sequence % 4
			if k_slot == 0:
				move = Move.DIVE
				_followups = 2 if is_enraged() else 0
			elif k_slot == 1:
				move = Move.FAN if (runtime.poise > 0 or absf(gap_x) > 220.0) else Move.DIVE
			elif k_slot == 2:
				move = Move.GALE_VORTEX
			else:
				move = Move.SKY_BARRAGE
				_followups = 1
				_followup_move = int(Move.DIVE)
		Kind.SWORDMASTER:
			if phase == 2:
				var slot := _sequence % 6
				if slot == 0:
					move = Move.MOON
				elif slot == 1:
					move = Move.DIVE
					_followups = 2
				elif slot == 2:
					move = Move.CUT
					_followups = 2
				elif slot == 3:
					move = Move.MOON_WAVE
				elif slot == 4:
					move = Move.PHANTOM_MIRAGE
					_followups = 1
					_followup_move = int(Move.CUT)
				else:
					move = Move.JUDGEMENT_CUT
					_followups = 1
					_followup_move = int(Move.MOON_WAVE)
			else:
				var p1_slot := _sequence % 4
				if p1_slot == 0:
					move = Move.CUT
					_followups = 1
				elif p1_slot == 1:
					move = Move.MOON_WAVE
				elif p1_slot == 2:
					move = Move.PHANTOM_MIRAGE
					_followups = 1
					_followup_move = int(Move.CUT)
				else:
					move = Move.JUDGEMENT_CUT
	_sequence += 1
	_prepare_strike(false)


func _tempo_scale() -> float:
	var base := 1.0
	if rush_tier >= 0:
		base = RUSH_TEMPO_SCALES[clampi(rush_tier, 0, RUSH_TEMPO_SCALES.size() - 1)]
	return base * _moon_tempo_mult


func _prepare_strike(chained: bool) -> void:
	if target_player == null:
		return
	velocity = Vector2.ZERO
	depth_vel = 0.0
	_aim_depth_vel = 0.0
	_ranged_shot_queued = false
	_zone_positions.clear()
	_mirage_warped = false
	var aim := target_player.global_position
	var aim_plane := Vector2(aim.x, target_player.get_plane_y())
	var my_plane := Vector2(global_position.x, get_plane_y())
	runtime.facing = 1 if aim.x >= global_position.x else -1
	animator.set_facing(runtime.facing)
	var tempo := _tempo_scale()
	active_frames = 6
	recovery_frames = maxi(14, int(round(24.0 * tempo)))
	var atk_anim := &"Attack1"
	match move:
		Move.SWEEP:
			var w := maxi(24, int(round((30.0 if chained else 42.0) * tempo)))
			_set_strike(w, 20 if chained else 24, Vector2(380, 48), Vector2(174, -24))
			atk_anim = &"Attack1"
		Move.HAMMER:
			var w := maxi(22, int(round((26.0 if chained else 34.0) * tempo)))
			_set_strike(w, 26 if chained else 32, Vector2(210, 165), Vector2(98, -82))
			atk_anim = &"Attack2"
		Move.DIVE:
			_takeoff = my_plane
			_takeoff_z = depth_z
			_landing = Vector2(_clamp_arena_x(aim.x, 50.0), FLOOR)
			_landing_z = target_player.depth_z
			var w := maxi(24, int(round((28.0 if chained else 46.0) * tempo)))
			_set_strike(w, 22 if chained else 28, Vector2(168, 132), Vector2(0, -66))
			recovery_frames = maxi(32, int(round(48.0 * tempo)))
			_drop_through_frames = telegraph_frames + active_frames + 2
			atk_anim = &"Attack2" if kind == Kind.SWORDMASTER else &"Attack1"
		Move.CUT:
			var high := aim_plane.y < my_plane.y - 80.0
			var height := 196.0 if high else 118.0
			var w := maxi(18, int(round((20.0 if chained else 27.0) * tempo)))
			_set_strike(w, 18 if chained else 24, Vector2(210, height), Vector2(92, -height / 2))
			atk_anim = &"Attack2" if chained else &"Attack1"
		Move.FAN:
			_ranged_shot_queued = true
			var fan_raw := (aim_plane + Vector2(0.0, -48.0)) - (my_plane + Vector2(float(runtime.facing) * 28.0, -56.0))
			_aim_dir = fan_raw.normalized() if fan_raw.length_squared() > 1.0 else Vector2(float(runtime.facing), 0.0)
			_aim_depth_vel = _compute_projectile_depth_vel(fan_raw.length(), 540.0, target_player.depth_z)
			var w := maxi(28, int(round(38.0 * tempo)))
			_set_strike(w, 12, Vector2.ZERO, Vector2.ZERO)
			atk_anim = &"Attack1"
		Move.EMBER_ORB:
			_ranged_shot_queued = true
			var orb_raw := (aim_plane + Vector2(0.0, -58.0)) - (my_plane + Vector2(float(runtime.facing) * 28.0, -74.0))
			_aim_dir = orb_raw.normalized() if orb_raw.length_squared() > 1.0 else Vector2(float(runtime.facing), 0.0)
			_aim_depth_vel = _compute_projectile_depth_vel(orb_raw.length(), 520.0, target_player.depth_z)
			var w := maxi(26, int(round(34.0 * tempo)))
			_set_strike(w, 18, Vector2.ZERO, Vector2.ZERO)
			atk_anim = &"Attack1"
		Move.MOON_WAVE:
			_ranged_shot_queued = true
			_aim_dir = Vector2(float(runtime.facing), 0.0)
			_aim_depth_vel = _compute_projectile_depth_vel(absf(aim.x - global_position.x), 640.0, target_player.depth_z)
			var w := maxi(22, int(round(30.0 * tempo)))
			_set_strike(w, 20, Vector2.ZERO, Vector2.ZERO)
			atk_anim = &"Attack3"
		Move.MOON:
			var w := maxi(50, int(round(64.0 * tempo)))
			_set_strike(w, 40, Vector2(arena_half_width * 2, 104), Vector2(-global_position.x * runtime.facing, FLOOR - get_plane_y() - 52.0))
			recovery_frames = maxi(40, int(round(54.0 * tempo)))
			atk_anim = &"Attack3"
		Move.FLAME_CHARGE:
			var w := maxi(26, int(round((26.0 if chained else 34.0) * tempo)))
			_set_strike(w, 26, Vector2(106, 96), Vector2(26, -48))
			active_frames = 22
			recovery_frames = maxi(24, int(round(32.0 * tempo)))
			atk_anim = &"Run"
		Move.MAGMA_PILLARS:
			var w := maxi(34, int(round(46.0 * tempo)))
			_set_strike(w, 28, Vector2.ZERO, Vector2.ZERO)
			active_frames = 10
			recovery_frames = maxi(26, int(round(34.0 * tempo)))
			_zone_depth_z = target_player.depth_z
			var offsets: Array = [-265.0, -90.0, 90.0, 265.0] if is_enraged() else [-190.0, 0.0, 190.0]
			for ox_raw in offsets:
				var ox := float(ox_raw)
				var px := clampf(aim.x + ox, -arena_half_width + 64.0, arena_half_width - 64.0)
				_zone_positions.append(Vector2(px, FLOOR + _zone_depth_z))
			atk_anim = &"Attack2"
		Move.GALE_VORTEX:
			_ranged_shot_queued = true
			_aim_dir = Vector2(float(runtime.facing), 0.0)
			var w := maxi(32, int(round(42.0 * tempo)))
			_set_strike(w, 14, Vector2.ZERO, Vector2.ZERO)
			recovery_frames = maxi(24, int(round(30.0 * tempo)))
			atk_anim = &"Attack1"
		Move.SKY_BARRAGE:
			_ranged_shot_queued = true
			_takeoff = my_plane
			_takeoff_z = depth_z
			var perch_x := clampf(aim.x - float(runtime.facing) * 280.0, -arena_half_width + 72.0, arena_half_width - 72.0)
			_landing = Vector2(perch_x, FLOOR - 245.0)
			_landing_z = target_player.depth_z
			var sb_raw := (aim_plane + Vector2(0.0, -48.0)) - (_landing + Vector2(0.0, -56.0))
			_aim_dir = sb_raw.normalized() if sb_raw.length_squared() > 1.0 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
			_aim_depth_vel = _compute_projectile_depth_vel(sb_raw.length(), 540.0, target_player.depth_z)
			var w := maxi(28, int(round(36.0 * tempo)))
			_set_strike(w, 13, Vector2.ZERO, Vector2.ZERO)
			active_frames = 18
			recovery_frames = maxi(22, int(round(28.0 * tempo)))
			atk_anim = &"Attack1"
		Move.JUDGEMENT_CUT:
			var w := maxi(32, int(round(44.0 * tempo)))
			_set_strike(w, 26 if phase < 2 else 30, Vector2.ZERO, Vector2.ZERO)
			active_frames = 8
			recovery_frames = maxi(24, int(round(32.0 * tempo)))
			_zone_depth_z = target_player.depth_z
			var jc_offsets: Array[Vector2] = [
				Vector2(0.0, -64.0),
				Vector2(-168.0, -68.0),
				Vector2(168.0, -68.0),
			]
			if phase >= 2:
				jc_offsets.append(Vector2(0.0, -172.0))
			for off: Vector2 in jc_offsets:
				var jp := Vector2(
					clampf(aim.x + off.x, -arena_half_width + 64.0, arena_half_width - 64.0),
					minf(FLOOR - 48.0, aim_plane.y + off.y) + _zone_depth_z
				)
				_zone_positions.append(jp)
			atk_anim = &"Attack3"
		Move.PHANTOM_MIRAGE:
			var w := maxi(24, int(round(34.0 * tempo)))
			_set_strike(w, 24 if phase < 2 else 28, Vector2(220, 112), Vector2(90, -56))
			active_frames = 7
			recovery_frames = maxi(20, int(round(26.0 * tempo)))
			atk_anim = &"Attack2"
	super._start_enemy_attack()
	if animator != null and animator.has_animation(atk_anim):
		animator.play(atk_anim, true)


func _set_strike(windup: int, damage: int, extent: Vector2, center: Vector2) -> void:
	telegraph_frames = maxi(1, int(round(float(windup) * _moon_telegraph_mult)))
	attack_damage = damage
	attack_box_size = extent
	attack_box_offset = center


func _tick_attack_telegraph(delta: float) -> void:
	super._tick_attack_telegraph(delta)
	if move in [Move.FAN, Move.EMBER_ORB, Move.MOON_WAVE, Move.MAGMA_PILLARS, Move.JUDGEMENT_CUT]:
		velocity = Vector2.ZERO
		depth_vel = 0.0
		if move in [Move.FAN, Move.EMBER_ORB, Move.MOON_WAVE] and not _aim_locked and target_player != null:
			var launch_y := -74.0 if move == Move.EMBER_ORB else -56.0
			var target_y := -58.0 if move == Move.EMBER_ORB else -48.0
			var origin_plane := Vector2(global_position.x + float(runtime.facing) * 28.0, get_plane_y() + launch_y)
			var target_plane := Vector2(target_player.global_position.x, target_player.get_plane_y() + target_y)
			var raw_dir := target_plane - origin_plane
			var p_speed := 520.0 if move == Move.EMBER_ORB else (640.0 if move == Move.MOON_WAVE else 540.0)
			if move == Move.MOON_WAVE:
				_aim_dir = Vector2(float(runtime.facing), 0.0)
				_aim_depth_vel = _compute_projectile_depth_vel(absf(target_player.global_position.x - global_position.x), p_speed, target_player.depth_z)
			else:
				_aim_dir = raw_dir.normalized() if raw_dir.length_squared() > 1.0 else Vector2(float(runtime.facing), 0.0)
				_aim_depth_vel = _compute_projectile_depth_vel(raw_dir.length(), p_speed, target_player.depth_z)
	elif move == Move.FLAME_CHARGE:
		velocity = Vector2.ZERO
		depth_vel = 0.0
		if _state_frame % 4 == 0 and animator != null:
			animator.trigger_aura(Color("ff7a28"), 0.25)
	elif move == Move.GALE_VORTEX:
		var hover_y := FLOOR - 175.0
		velocity = Vector2(0.0, clampf((hover_y - get_plane_y()) * 5.0, -320.0, 320.0))
		depth_vel = 0.0
		if target_player != null and target_player.state != PlayerController.State.DEAD and target_player.state != PlayerController.State.DASH:
			var pull_dx := global_position.x - target_player.global_position.x
			if absf(pull_dx) > 64.0 and absf(pull_dx) < 520.0:
				var pull_step := signf(pull_dx) * (235.0 if is_enraged() else 185.0) * delta
				target_player.global_position.x = _clamp_arena_x(target_player.global_position.x + pull_step, 36.0)
			var pull_dz := depth_z - target_player.depth_z
			if absf(pull_dz) > 18.0 and absf(pull_dx) < 520.0:
				var pull_z_step := signf(pull_dz) * minf(absf(pull_dz), 125.0 * delta)
				target_player.set_depth_z(target_player.depth_z + pull_z_step)
		if _state_frame % 12 == 1 and slash_vfx != null:
			slash_vfx.spawn_gale_vortex(global_position + Vector2(0.0, -52.0))
	elif move == Move.SKY_BARRAGE:
		var t_sb := float(_state_frame) / float(maxi(1, telegraph_frames)) if state == State.ATTACK_TELEGRAPH else 1.0
		var s_sb := smoothstep(0.0, 1.0, t_sb)
		var next_sb := _takeoff.lerp(_landing, s_sb)
		var my_plane_sb := Vector2(global_position.x, get_plane_y())
		velocity = (next_sb - my_plane_sb) / maxf(delta, 0.001)
		var next_z_sb := lerpf(_takeoff_z, _landing_z, s_sb)
		depth_vel = (next_z_sb - depth_z) / maxf(delta, 0.001)
		if target_player != null:
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
			animator.set_facing(runtime.facing)
			var raw_sb := Vector2(target_player.global_position.x, target_player.get_plane_y() - 48.0) - Vector2(global_position.x, get_plane_y() - 56.0)
			_aim_dir = raw_sb.normalized() if raw_sb.length_squared() > 1.0 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
			_aim_depth_vel = _compute_projectile_depth_vel(raw_sb.length(), 540.0, target_player.depth_z)
	elif move == Move.PHANTOM_MIRAGE:
		velocity = Vector2.ZERO
		depth_vel = 0.0
		if not _mirage_warped and state == State.ATTACK_TELEGRAPH and _state_frame >= maxi(4, int(round(float(telegraph_frames) * 0.46))) and target_player != null:
			_mirage_warped = true
			var from_pos := global_position
			var behind_x := _clamp_arena_x(target_player.global_position.x - float(target_player.runtime.facing) * 102.0, 72.0)
			var player_plane_y := DepthPlane.get_plane_y(target_player)
			set_depth_z(target_player.depth_z)
			global_position = Vector2(behind_x, player_plane_y + depth_z)
			_grounded_25d = target_player.is_grounded_25d()
			runtime.is_grounded = _grounded_25d
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
			animator.set_facing(runtime.facing)
			reset_physics_interpolation()
			if afterimage_pool != null:
				afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.28)
			if slash_vfx != null:
				slash_vfx.spawn_blink_streak(from_pos, global_position, COLORS[kind])
			CombatDirector.telegraph_pinged.emit(self, global_position + Vector2(0.0, -56.0))
	elif move == Move.DIVE:
		var t := float(_state_frame) / float(maxi(1, telegraph_frames)) if state == State.ATTACK_TELEGRAPH else 1.0
		var peak := Vector2(_landing.x, FLOOR - 258.0)
		var next := _takeoff.lerp(peak, smoothstep(0.0, 0.62, t)).lerp(_landing, smoothstep(0.74, 1.0, t))
		var my_plane := Vector2(global_position.x, get_plane_y())
		velocity = (next - my_plane) / maxf(delta, 0.001)
		var next_z := lerpf(_takeoff_z, _landing_z, smoothstep(0.0, 1.0, t))
		depth_vel = (next_z - depth_z) / maxf(delta, 0.001)
		if t > 0.72 and _state_frame % 2 == 0 and afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.16)


func get_upcoming_attack_depth_z() -> float:
	if move == Move.DIVE:
		return _landing_z
	if move in [Move.MAGMA_PILLARS, Move.JUDGEMENT_CUT]:
		return _zone_depth_z
	return depth_z


func get_upcoming_attack_z_band() -> float:
	if move == Move.MOON:
		return DepthPlane.Z_FULL_LANE_BAND
	if move in [Move.MAGMA_PILLARS, Move.JUDGEMENT_CUT]:
		return DepthPlane.Z_AOE_BAND
	return maxf(_get_attack_z_band(), DepthPlane.Z_DEFLECT_BAND)


func get_upcoming_attack_rect() -> Rect2:
	if move == Move.DIVE:
		return Rect2(Vector2(_landing.x, FLOOR + _landing_z + attack_box_offset.y) - attack_box_size * 0.5, attack_box_size)
	if move in [Move.MAGMA_PILLARS, Move.JUDGEMENT_CUT] and not _zone_positions.is_empty():
		var best := _zone_positions[0]
		if target_player != null:
			var probe := target_player.global_position + Vector2(0.0, -55.0)
			var best_d := probe.distance_squared_to(best)
			for zp: Vector2 in _zone_positions:
				var d := probe.distance_squared_to(zp)
				if d < best_d:
					best_d = d
					best = zp
		if move == Move.MAGMA_PILLARS:
			return Rect2(best.x - 58.0, FLOOR + _zone_depth_z - 220.0, 116.0, 220.0)
		return Rect2(best.x - 72.0, best.y - 72.0, 144.0, 144.0)
	return super.get_upcoming_attack_rect()


func _tick_attack_active(delta: float) -> void:
	if move == Move.MAGMA_PILLARS or move == Move.JUDGEMENT_CUT:
		velocity = Vector2.ZERO
		depth_vel = 0.0
		animator.set_normalized_frame(0.78)
		if _state_frame == 1:
			CombatDirector.boss_hazard_pillar_requested.emit(self, _zone_positions.duplicate(), &"magma" if move == Move.MAGMA_PILLARS else &"judgement")
		if _state_frame >= active_frames:
			animator.reset_transform_scale(runtime.facing)
			_enter_state(State.ATTACK_RECOVERY)
		return
	if move == Move.SKY_BARRAGE:
		velocity = Vector2(float(runtime.facing) * 400.0, 0.0)
		depth_vel = 0.0
		animator.set_normalized_frame(0.78)
		if _state_frame == 1:
			_fire_projectile()
		elif _state_frame in [5, 10, 15] and target_player != null:
			var aim_vec := Vector2(target_player.global_position.x, target_player.get_plane_y() - 48.0) - Vector2(global_position.x, get_plane_y() - 56.0)
			var dir := aim_vec.normalized() if aim_vec.length_squared() > 1.0 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
			_aim_depth_vel = _compute_projectile_depth_vel(aim_vec.length(), 540.0, target_player.depth_z)
			_launch_projectile(Projectile.Kind.FEATHER_DART, dir, _aim_depth_vel)
		if _state_frame % 3 == 0 and afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.16)
		if _state_frame >= active_frames:
			_ranged_shot_queued = false
			_aim_locked = false
			animator.reset_transform_scale(runtime.facing)
			_enter_state(State.ATTACK_RECOVERY)
		return
	if move == Move.DIVE:
		velocity = Vector2.ZERO
		depth_vel = 0.0
		if _state_frame == 1 and slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 1.05)
	elif move == Move.HAMMER and _state_frame == 1:
		var impact_pt := Vector2(clampf(global_position.x + float(runtime.facing) * 98.0, -arena_half_width + 64.0, arena_half_width - 64.0), FLOOR + depth_z)
		CombatDirector.boss_hazard_pillar_requested.emit(self, [impact_pt], &"hammer_scorch")
	elif move == Move.FLAME_CHARGE:
		if _state_frame % 3 == 0 and afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, Color("ff7828"), 0.22)
		if _state_frame == 1 and slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 1.1)
		if _state_frame == 12:
			CombatDirector.boss_hazard_pillar_requested.emit(self, [Vector2(global_position.x, FLOOR + depth_z)], &"charge_trail")
	super._tick_attack_active(delta)
	if state == State.ATTACK_ACTIVE and move == Move.FLAME_CHARGE:
		velocity = Vector2(float(runtime.facing) * (700.0 if is_enraged() else 620.0), 0.0)
		depth_vel = 0.0
	elif move in [Move.FAN, Move.EMBER_ORB, Move.MOON_WAVE, Move.GALE_VORTEX]:
		velocity = Vector2.ZERO
		depth_vel = 0.0


func _fire_projectile() -> void:
	match move:
		Move.EMBER_ORB:
			var angles: Array = ENRAGED_EMBER_ANGLES if is_enraged() else EMBER_ANGLES
			for angle: float in angles:
				_launch_projectile(Projectile.Kind.EMBER_ORB, _aim_dir.rotated(angle), _aim_depth_vel)
		Move.MOON_WAVE:
			var angles: Array = ENRAGED_MOON_WAVE_ANGLES if phase >= 2 else MOON_WAVE_ANGLES
			var horiz := Vector2(float(runtime.facing), 0.0)
			for angle: float in angles:
				_launch_projectile(Projectile.Kind.MOON_WAVE, horiz.rotated(angle), _aim_depth_vel)
		Move.GALE_VORTEX:
			if slash_vfx != null:
				slash_vfx.spawn_gale_vortex(global_position + Vector2(0.0, -52.0))
			var v_angles: Array = ENRAGED_VORTEX_ANGLES if is_enraged() else VORTEX_ANGLES
			for angle: float in v_angles:
				_launch_projectile(Projectile.Kind.FEATHER_DART, Vector2.RIGHT.rotated(angle), 0.0)
		Move.SKY_BARRAGE:
			var dir := _aim_dir if _aim_dir.length_squared() > 0.1 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
			_launch_projectile(Projectile.Kind.FEATHER_DART, dir, _aim_depth_vel)
		_:
			var angles: Array = ENRAGED_FAN_ANGLES if is_enraged() else FAN_ANGLES
			for angle: float in angles:
				_launch_projectile(Projectile.Kind.FEATHER_DART, _aim_dir.rotated(angle), _aim_depth_vel)


func _tick_attack_recovery(delta: float) -> void:
	if _followups > 0 and _state_frame >= 6 and target_player != null and target_player.state != PlayerController.State.DEAD:
		if CombatDirector.request_attack_token(get_instance_id(), true, true):
			_followups -= 1
			if _followup_move >= 0:
				move = _followup_move as Move
				_followup_move = -1
			_prepare_strike(true)
			return
	super._tick_attack_recovery(delta)
	if state == State.IDLE:
		var tempo := _tempo_scale()
		var base_cd: int = ENRAGED_COOLDOWN_BY_KIND[kind] if is_enraged() else BASE_COOLDOWN_BY_KIND[kind]
		_attack_cooldown_frames = maxi(4, int(round(float(base_cd) * tempo)))


func _draw_sheet_frame(tex: Texture2D, frames: int, f_idx: int, pos: Vector2, scale_vec: Vector2, rot: float, tint: Color) -> void:
	var cw := float(tex.get_width()) / float(frames)
	var ch := float(tex.get_height())
	var src := Rect2(float(clampi(f_idx, 0, frames - 1)) * cw, 0.0, cw, ch)
	draw_set_transform(pos, rot, scale_vec)
	draw_texture_rect_region(tex, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), src, tint)
	draw_set_transform(Vector2.ZERO)


func _draw() -> void:
	if state == State.DEAD:
		return
	var accent: Color = COLORS[kind]
	var center := Vector2(0, -52)
	var f_frame := CombatDirector.physics_frame

	# Textured ground shadow + Boss animated pixel vortex aura (zero hand-drawn geometry!)
	if _grounded_25d or absf(get_plane_y() - FLOOR) < 42.0:
		draw_texture_rect(GLOW_TEX, Rect2(-42.0, -9.0, 84.0, 18.0), false, Color(0.03, 0.04, 0.08, 0.62))
	var aura_f := (f_frame / 6) % 4
	var aura_scale := Vector2(3.0, 3.0) if is_enraged() else Vector2(2.5, 2.5)
	_draw_sheet_frame(VORTEX_TEX, 4, aura_f, center, aura_scale, float(f_frame) * 0.015, Color(accent.r, accent.g, accent.b, 0.36 if is_enraged() else 0.22))
	if kind == Kind.WARDEN:
		for i in range(4):
			var oa := float(f_frame) * 0.035 + TAU * float(i) / 4.0
			var op := center + Vector2(cos(oa) * 52.0, sin(oa) * 26.0)
			_draw_sheet_frame(EMBER_TEX, 4, (f_frame / 5 + i) % 4, op, Vector2(1.0, 1.0), oa + PI * 0.5, Color(1.0, 0.88, 0.55, 0.78))
	elif kind == Kind.SWORDMASTER and phase >= 2:
		_draw_sheet_frame(RING_TEX, 4, (f_frame / 5) % 4, center, Vector2(3.4, 3.4), 0.0, Color(accent.r, accent.g, accent.b, 0.42))

	if crimson_beat != CrimsonBeat.NONE:
		var t_all := clampf(float(_crimson_transition_frame) / float(CRIMSON_TRANSITION_FRAMES), 0.0, 1.0)
		var beat_f := (f_frame / 3) % 4
		if crimson_beat == CrimsonBeat.GATHER:
			var g_t := clampf(float(_crimson_transition_frame) / 16.0, 0.0, 1.0)
			var gather_scale := lerpf(4.6, 2.2, smoothstep(0.0, 1.0, g_t))
			_draw_sheet_frame(VORTEX_TEX, 4, beat_f, center, Vector2(gather_scale, gather_scale), float(f_frame) * 0.16, Color(accent.r, accent.g, accent.b, 0.34 + 0.42 * g_t))
			_draw_sheet_frame(RING_TEX, 4, beat_f, center, Vector2(lerpf(1.8, 3.2, g_t), lerpf(1.8, 3.2, g_t)), 0.0, Color(1.0, 0.36, 0.48, 0.32 + 0.48 * g_t))
		else:
			var burst_t := clampf(float(_crimson_transition_frame - 16) / float(CRIMSON_TRANSITION_FRAMES - 16), 0.0, 1.0)
			var ring_s := lerpf(2.4, 9.2, smoothstep(0.0, 1.0, burst_t))
			var vortex_s := lerpf(3.0, 5.4, burst_t)
			var alpha := clampf(0.86 * (1.0 - burst_t * 0.72), 0.18, 0.86)
			_draw_sheet_frame(VORTEX_TEX, 4, beat_f, center, Vector2(vortex_s, vortex_s), float(f_frame) * 0.12, Color(accent.r, accent.g, accent.b, alpha * 0.72))
			_draw_sheet_frame(RING_TEX, 4, clampi(int(floor(burst_t * 4.0)), 0, 3), center, Vector2(ring_s, ring_s), 0.0, Color(1.0, 0.28, 0.42, alpha))
			_draw_sheet_frame(RING_TEX, 4, (beat_f + 2) % 4, center, Vector2(ring_s * 0.68, ring_s * 0.68), float(f_frame) * 0.05, Color(1.0, 0.62, 0.68, alpha * 0.70 * (1.0 - t_all * 0.3)))

	if state in [State.ATTACK_TELEGRAPH, State.ATTACK_ACTIVE]:
		_draw_warning()
	super._draw()


func _draw_warning() -> void:
	var active := state == State.ATTACK_ACTIVE
	var t := 1.0 if active else clampf(float(_state_frame) / float(maxi(1, telegraph_frames)), 0.0, 1.0)
	var accent: Color = COLORS[kind]
	var f_frame := CombatDirector.physics_frame
	match move:
		Move.FAN:
			_draw_ranged_forecast(DART_TEX, 5, ENRAGED_FAN_ANGLES if is_enraged() else FAN_ANGLES, _aim_dir, accent, t, active, Vector2(2.0, 1.8))
		Move.EMBER_ORB:
			_draw_ranged_forecast(EMBER_TEX, 4, ENRAGED_EMBER_ANGLES if is_enraged() else EMBER_ANGLES, _aim_dir, Color("ffb347"), t, active, Vector2(2.2, 2.2))
		Move.MOON_WAVE:
			_draw_ranged_forecast(MOON_TEX, 4, ENRAGED_MOON_WAVE_ANGLES if phase >= 2 else MOON_WAVE_ANGLES, Vector2(float(runtime.facing), 0.0), Color("ff4d6d"), t, active, Vector2(2.8, 3.6))
		Move.SWEEP:
			var rect := _local_attack_rect()
			var tiles := 6
			for i in range(tiles):
				var u := (float(i) + 0.5) / float(tiles)
				var wx := lerpf(rect.position.x + 20.0, rect.end.x - 20.0, u)
				var wf := (f_frame / 4 + i) % 4
				_draw_sheet_frame(FIRE_WALL_TEX, 4, wf, Vector2(wx, rect.end.y - 18.0), Vector2(1.9, 1.35 + 0.35 * t), 0.0, Color(accent.r, accent.g, accent.b, 0.34 + 0.46 * t))
		Move.HAMMER:
			var rect := _local_attack_rect()
			var hc := Vector2(rect.get_center().x, rect.end.y - 8.0)
			var hf := clampi(int(floor(t * 4.0)), 0, 3)
			_draw_sheet_frame(HALO_TEX, 4, hf, hc, Vector2(5.4 * (0.75 + 0.25 * t), 2.0), 0.0, Color(accent.r, accent.g, accent.b, 0.42 + 0.46 * t))
			_draw_sheet_frame(GLINT_TEX, 4, (f_frame / 4) % 4, hc + Vector2(0.0, -24.0), Vector2(2.0, 2.0), 0.0, Color(1.0, 0.90, 0.56, 0.40 + 0.52 * t))
		Move.DIVE:
			var dc := to_local(Vector2(_landing.x, FLOOR + _landing_z - 8.0))
			var df := (f_frame / 4) % 4
			_draw_sheet_frame(HALO_TEX, 4, df, dc, Vector2(4.2 * (0.76 + 0.24 * t), 1.8), 0.0, Color(accent.r, accent.g, accent.b, 0.44 + 0.46 * t))
			_draw_sheet_frame(RING_TEX, 4, (f_frame / 5) % 4, dc + Vector2(0.0, -32.0 * (1.0 - t)), Vector2(1.9, 1.9), 0.0, Color(1.0, 0.94, 0.72, 0.35 + 0.55 * t))
		Move.CUT:
			var rect := _local_attack_rect()
			var cf := clampi(int(floor(t * 6.0)), 0, 5)
			var slash_tex := SLASH_RED_TEX if kind == Kind.SWORDMASTER else SLASH_GOLD_TEX
			_draw_sheet_frame(slash_tex, 6, cf, rect.get_center(), Vector2(float(runtime.facing) * 1.65, 1.5), 0.0, Color(accent.r, accent.g, accent.b, 0.32 + 0.58 * t))
		Move.MOON:
			var xa := to_local(Vector2(-arena_half_width - 40.0, FLOOR + DepthPlane.MIN_Z))
			var xb := to_local(Vector2(arena_half_width + 40.0, FLOOR + DepthPlane.MAX_Z))
			var belt_rect := Rect2(xa.x, xa.y, xb.x - xa.x, xb.y - xa.y)
			draw_rect(belt_rect, Color(accent.r, accent.g, accent.b, 0.14 + 0.24 * t), true)
			draw_rect(belt_rect, Color(accent.r, accent.g, accent.b, 0.45 + 0.42 * t), false, 2.0)
			var mid_y := (xa.y + xb.y) * 0.5
			var segs := 14
			for i in range(segs):
				var u := (float(i) + 0.5) / float(segs)
				var mx := lerpf(xa.x, xb.x, u)
				var mf := (f_frame / 4 + i) % 4
				_draw_sheet_frame(FIRE_WALL_TEX, 4, mf, Vector2(mx, mid_y - 36.0), Vector2(3.6, 3.2 * (0.72 + 0.34 * t)), 0.0, Color(accent.r, accent.g, accent.b, 0.32 + 0.52 * t))
		Move.FLAME_CHARGE:
			var f3 := floori(float(f_frame) / 3.0)
			var lane_segs := 6
			for i in range(lane_segs):
				var lx := float(runtime.facing) * (46.0 + float(i) * 52.0)
				var lf := (f3 + i) % 4
				_draw_sheet_frame(FIRE_WALL_TEX, 4, lf, Vector2(lx, -28.0), Vector2(1.75, 1.6 + 0.42 * t), 0.0, Color(1.0, 0.56, 0.22, 0.32 + 0.48 * t))
			_draw_sheet_frame(GLINT_TEX, 4, f3 % 4, Vector2(float(runtime.facing) * 32.0, -52.0), Vector2(2.1 + t * 0.9, 2.1 + t * 0.9), 0.0, Color(1.0, 0.88, 0.44, 0.55 + 0.42 * t))
		Move.MAGMA_PILLARS:
			var f3_m := floori(float(f_frame) / 3.0)
			var f4_m := f_frame >> 2
			for pi in range(_zone_positions.size()):
				var lc := to_local(_zone_positions[pi])
				var hf := (f4_m + pi) % 4
				_draw_sheet_frame(HALO_TEX, 4, hf, lc + Vector2(0.0, -8.0), Vector2(4.4 * (0.76 + 0.28 * t), 2.1), 0.0, Color(1.0, 0.52, 0.18, 0.42 + 0.52 * t))
				_draw_sheet_frame(FIRE_WALL_TEX, 4, hf, lc + Vector2(0.0, -28.0), Vector2(2.4, 1.4 + 2.6 * t), 0.0, Color(1.0, 0.72, 0.28, 0.30 + 0.58 * t))
				_draw_sheet_frame(GLINT_TEX, 4, (f3_m + pi) % 4, lc + Vector2(0.0, -56.0), Vector2(2.0 + t * 1.4, 2.0 + t * 1.4), 0.0, Color(1.0, 0.92, 0.56, 0.45 + 0.50 * t))
		Move.GALE_VORTEX:
			var f3_g := floori(float(f_frame) / 3.0)
			_draw_sheet_frame(VORTEX_TEX, 4, f3_g % 4, Vector2(0.0, -52.0), Vector2(2.6 + t * 0.8, 2.6 + t * 0.8), float(f_frame) * 0.14, Color(0.32, 0.88, 1.0, 0.22 + 0.26 * t))
			_draw_sheet_frame(RING_TEX, 4, (f_frame >> 2) % 4, Vector2(0.0, -52.0), Vector2(4.6 * (1.22 - 0.52 * t), 4.6 * (1.22 - 0.52 * t)), 0.0, Color(0.58, 0.96, 1.0, 0.28 + 0.36 * t))
		Move.SKY_BARRAGE:
			_draw_ranged_forecast(DART_TEX, 5, [-0.18, 0.0, 0.18], _aim_dir, accent, t, active, Vector2(2.1, 1.9))
		Move.JUDGEMENT_CUT:
			var f3_j := floori(float(f_frame) / 3.0)
			for ji in range(_zone_positions.size()):
				var jc := to_local(_zone_positions[ji])
				_draw_sheet_frame(RING_TEX, 4, (f3_j + ji) % 4, jc, Vector2(4.2 * (0.78 + 0.26 * t), 4.2 * (0.78 + 0.26 * t)), float(f_frame) * 0.08, Color(1.0, 0.28, 0.42, 0.45 + 0.50 * t))
				_draw_sheet_frame(SLASH_RED_TEX, 6, clampi(int(floor(t * 6.0)), 0, 5), jc, Vector2(1.45, 1.45), float(ji) * 0.95, Color(1.0, 0.42, 0.54, 0.32 + 0.55 * t))
				_draw_sheet_frame(GLINT_TEX, 4, (f3_j + ji) % 4, jc, Vector2(2.2 + t * 1.3, 2.2 + t * 1.3), 0.0, Color(1.0, 0.92, 0.86, 0.45 + 0.50 * t))
		Move.PHANTOM_MIRAGE:
			var rect_pm := _local_attack_rect()
			var pf := clampi(int(floor(t * 6.0)), 0, 5)
			_draw_sheet_frame(SLASH_RED_TEX, 6, pf, rect_pm.get_center(), Vector2(float(runtime.facing) * 1.75, 1.4), 0.0, Color(1.0, 0.28, 0.44, 0.35 + 0.60 * t))
			_draw_sheet_frame(GLINT_TEX, 4, floori(float(f_frame) / 3.0) % 4, Vector2(float(runtime.facing) * 34.0, -52.0), Vector2(2.0, 2.0), 0.0, Color(1.0, 0.88, 0.72, 0.50 + 0.45 * t))


func _draw_ranged_forecast(tex: Texture2D, frames: int, angles: Array, base_dir: Vector2, col: Color, t: float, active: bool, s_vec: Vector2) -> void:
	var launch_y := -74.0 if move == Move.EMBER_ORB else -56.0
	var origin := Vector2(float(runtime.facing) * 22.0, launch_y)
	var f_frame := CombatDirector.physics_frame
	_draw_sheet_frame(GLINT_TEX, 4, (f_frame / 3) % 4, origin, Vector2(1.7 + t * 0.9, 1.7 + t * 0.9), 0.0, Color(col.r, col.g, col.b, 0.52 + 0.45 * t))
	for j in range(angles.size()):
		var dir := base_dir.rotated(float(angles[j]))
		if dir.length_squared() < 0.001:
			dir = Vector2(float(runtime.facing), 0.0)
		dir = dir.normalized()
		var ang := dir.angle()
		for k in range(3):
			var dist := 68.0 + float(k) * 118.0 + fmod(float(f_frame) * 6.0, 118.0)
			var pos := origin + dir * dist
			var alpha := (0.30 + 0.48 * t + (0.18 if active else 0.0)) * (1.0 - float(k) * 0.24)
			_draw_sheet_frame(tex, frames, (f_frame / 4 + k) % frames, pos, s_vec * 0.85, ang, Color(col.r, col.g, col.b, clampf(alpha, 0.0, 0.90)))


func _local_attack_rect() -> Rect2:
	var rect := get_upcoming_attack_rect()
	rect.position -= global_position
	return rect
