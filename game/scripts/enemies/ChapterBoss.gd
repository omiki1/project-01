class_name ChapterBoss
extends EnemyController

## Solo duel & Boss Rush chapter boss controller.
## All 3 bosses feature dedicated CC0 templates, ~2x stature, melee + deflectable ranged attacks,
## and 100% sprite-sheet VFX telegraphs/auras (zero hand-drawn VFX geometry!).
signal crimson_phase_started

enum Kind { WARDEN, KITE, SWORDMASTER }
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
const BOSS_IDLE_PIXEL_HEIGHTS: Array[float] = [95.0, 36.0, 45.0]
const SPRITE_SCALE_BY_KIND: Array[float] = [1.96, 5.45, 4.72]
const HURTBOX_BY_KIND: Array[Vector2] = [Vector2(76.0, 140.0), Vector2(78.0, 146.0), Vector2(88.0, 162.0)]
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
var move := Move.SWEEP
var _sequence := 0
var _followups := 0
var _followup_move := -1
var _takeoff := Vector2.ZERO
var _landing := Vector2.ZERO
var _zone_positions: Array[Vector2] = []
var _mirage_warped: bool = false
var _duel_ticks: int = 0
var _summon_cooldown_frames: int = BOSS_FIRST_SUMMON_FRAMES
var _enrage_summon_done: bool = false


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
	show_overhead_health = false
	var hp: int = get_rush_hp(int(id), rush_tier)
	var poise: int = get_rush_poise(int(id), rush_tier)
	var spd_mult: float = RUSH_SPEED_MULTS[clampi(rush_tier, 0, RUSH_SPEED_MULTS.size() - 1)] if rush_tier >= 0 else 1.0
	runtime.reset(hp, poise, -1 if target_player.position.x < position.x else 1)
	phase = 1
	_sequence = 0
	_followups = 0
	_followup_move = -1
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
		b_rect.size = Vector2(h_box.x * 0.72, h_box.y * 0.90)
		_body_shape.shape = b_rect
		_body_shape.position = Vector2(0.0, -b_rect.size.y * 0.5)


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


func is_air_chase_target() -> bool:
	return kind == Kind.KITE and not runtime.is_grounded


func _minimum_hp() -> int:
	return runtime.max_hp / 2 if kind == Kind.SWORDMASTER and phase == 1 else 0


func get_break_exec_threshold() -> int:
	return 0 if _minimum_hp() > 0 else ELITE_BREAK_EXEC_HITS


func step_combat_tick(delta: float) -> void:
	if kind == Kind.SWORDMASTER and phase == 1 and runtime.hp <= _minimum_hp():
		phase = 2
		_sequence = 0
		_followups = 0
		_enter_state(State.IDLE)
		velocity = Vector2.ZERO
		_followup_move = -1
		runtime.poise = runtime.max_poise
		runtime.poise_broken_frames = 0
		runtime.invuln_frames = 30
		hurtbox.set_vulnerable(false)
		_attack_cooldown_frames = 42
		animator.trigger_aura(COLORS[kind], 0.8)
		crimson_phase_started.emit()
	if state != State.DEAD and runtime.hitstop_frames <= 0 and target_player != null and target_player.state != PlayerController.State.DEAD:
		_duel_ticks += 1
		if _summon_cooldown_frames > 0:
			_summon_cooldown_frames -= 1
		var can_summon_now := state in [State.IDLE, State.APPROACH, State.ATTACK_RECOVERY] and runtime.invuln_frames <= 0
		if can_summon_now:
			if not _enrage_summon_done and is_enraged() and _duel_ticks >= 95 and _count_alive_boss_minions() < 2:
				_enrage_summon_done = true
				trigger_boss_summon(true)
				_summon_cooldown_frames = BOSS_PERIODIC_SUMMON_FRAMES
			elif _summon_cooldown_frames <= 0:
				trigger_boss_summon(false)
				_summon_cooldown_frames = BOSS_PERIODIC_SUMMON_FRAMES
	super.step_combat_tick(delta)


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
	if state == State.DEAD:
		return
	var anchor_x := target_player.global_position.x if target_player != null else global_position.x
	var left_x := clampf(anchor_x - 270.0, -arena_half_width + 78.0, arena_half_width - 78.0)
	var right_x := clampf(anchor_x + 270.0, -arena_half_width + 78.0, arena_half_width - 78.0)
	if absf(right_x - left_x) < 160.0:
		left_x = clampf(-260.0, -arena_half_width + 78.0, arena_half_width - 78.0)
		right_x = clampf(260.0, -arena_half_width + 78.0, arena_half_width - 78.0)
	var specs: Array = []
	match kind:
		Kind.WARDEN:
			if is_enrage_wave:
				specs = [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": right_x, "y": FLOOR},
				]
			else:
				specs = [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": right_x, "y": ArenaGridOverlay.PLATFORM_Y},
				]
		Kind.KITE:
			if is_enrage_wave:
				specs = [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": left_x, "y": FLOOR - 195.0},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": right_x, "y": FLOOR - 205.0},
				]
			else:
				specs = [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": right_x, "y": FLOOR - 195.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR},
				]
		Kind.SWORDMASTER:
			if is_enrage_wave:
				specs = [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": left_x, "y": FLOOR},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": right_x, "y": FLOOR - 195.0},
				]
			else:
				specs = [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": right_x, "y": FLOOR},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": left_x, "y": FLOOR},
				]
	if animator != null:
		animator.trigger_aura(COLORS[kind], 0.52)
	CombatDirector.boss_summon_requested.emit(self, specs)


func _get_attack_z_band() -> float:
	return DepthPlane.Z_FULL_LANE_BAND if move == Move.MOON else DepthPlane.Z_HIT_BAND


func _tick_approach(delta: float) -> void:
	if target_player == null or target_player.state == PlayerController.State.DEAD:
		_enter_state(State.IDLE)
		return
	var gap := target_player.global_position - global_position
	runtime.facing = 1 if gap.x >= 0 else -1
	animator.set_facing(runtime.facing)
	var distance := absf(gap.x)
	var flying := kind == Kind.KITE and runtime.poise > 0
	var reach := 560.0 if flying or phase == 2 else 185.0
	if kind == Kind.WARDEN:
		var w_slot := _sequence % 5
		if _sequence == 0:
			reach = 310.0 if gap.y > -75 else 196.0
		elif w_slot in [2, 3, 4]:
			reach = 580.0
		else:
			reach = 310.0 if w_slot == 0 and gap.y > -75 else 210.0
	elif kind == Kind.SWORDMASTER and phase == 1 and (_sequence % 4) in [1, 2, 3]:
		reach = 580.0
	if flying:
		var altitude := FLOOR - 190 + 22 * sin(CombatDirector.physics_frame * 0.08)
		velocity.y = clampf((altitude - position.y) * 5, -360, 360)
	else:
		if _grounded_25d and get_plane_y() < FLOOR - 40 and gap.y > 60:
			_drop_through_frames = 12
			collision_mask = 1
			position.y += 3
		velocity.y = minf(velocity.y + GRAVITY * delta, MAX_FALL_SPEED)
	var closing := distance > (245 if flying else 94)
	var pressure_speed := move_speed * (1.10 if kind == Kind.SWORDMASTER and phase == 2 else 1.0)
	velocity.x = runtime.facing * pressure_speed if closing else 0.0
	animator.play(&"Jump" if flying else (&"Run" if closing else &"Idle"))
	if _attack_cooldown_frames > 0 or distance > reach or (not flying and not _grounded_25d):
		return
	if CombatDirector.request_attack_token(get_instance_id(), true, true):
		_start_enemy_attack()


func _start_enemy_attack() -> void:
	var gap := target_player.global_position - global_position
	_followups = 0
	_followup_move = -1
	match kind:
		Kind.WARDEN:
			var w_slot := _sequence % 5
			if w_slot == 0 and gap.y > -75:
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
				move = Move.FAN if (runtime.poise > 0 or absf(gap.x) > 220.0) else Move.DIVE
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
	if rush_tier < 0:
		return 1.0
	return RUSH_TEMPO_SCALES[clampi(rush_tier, 0, RUSH_TEMPO_SCALES.size() - 1)]


func _prepare_strike(chained: bool) -> void:
	velocity = Vector2.ZERO
	_ranged_shot_queued = false
	_zone_positions.clear()
	_mirage_warped = false
	var aim := target_player.global_position
	runtime.facing = 1 if aim.x >= position.x else -1
	animator.set_facing(runtime.facing)
	var tempo := _tempo_scale()
	active_frames = 6
	recovery_frames = maxi(14, int(round(24.0 * tempo)))
	var atk_anim := &"Attack1"
	match move:
		Move.SWEEP:
			var w := maxi(24, int(round((30.0 if chained else 42.0) * tempo)))
			_set_strike(w, 20 if chained else 24, Vector2(490, 54), Vector2(226, -27))
			atk_anim = &"Attack1"
		Move.HAMMER:
			var w := maxi(22, int(round((26.0 if chained else 34.0) * tempo)))
			_set_strike(w, 26 if chained else 32, Vector2(286, 248), Vector2(132, -124))
			atk_anim = &"Attack2"
		Move.DIVE:
			_takeoff = global_position
			_landing = Vector2(clampf(aim.x, -arena_half_width + 50, arena_half_width - 50), FLOOR)
			var w := maxi(24, int(round((28.0 if chained else 46.0) * tempo)))
			_set_strike(w, 22 if chained else 28, Vector2(204, 168), Vector2(0, -84))
			recovery_frames = maxi(32, int(round(48.0 * tempo)))
			_drop_through_frames = telegraph_frames + active_frames + 2
			collision_mask = 1
			atk_anim = &"Attack2" if kind == Kind.SWORDMASTER else &"Attack1"
		Move.CUT:
			var high := aim.y < position.y - 80
			var height := 252.0 if high else 142.0
			var w := maxi(18, int(round((20.0 if chained else 27.0) * tempo)))
			_set_strike(w, 18 if chained else 24, Vector2(268, height), Vector2(114, -height / 2))
			atk_anim = &"Attack2" if chained else &"Attack1"
		Move.FAN:
			_ranged_shot_queued = true
			var fan_raw := (aim + Vector2(0.0, -54.0)) - (global_position + Vector2(float(runtime.facing) * 28.0, -86.0))
			_aim_dir = fan_raw.normalized() if fan_raw.length_squared() > 1.0 else Vector2(float(runtime.facing), 0.0)
			var w := maxi(28, int(round(38.0 * tempo)))
			_set_strike(w, 12, Vector2.ZERO, Vector2.ZERO)
			atk_anim = &"Attack1"
		Move.EMBER_ORB:
			_ranged_shot_queued = true
			var orb_raw := (aim + Vector2(0.0, -54.0)) - (global_position + Vector2(float(runtime.facing) * 28.0, -86.0))
			_aim_dir = orb_raw.normalized() if orb_raw.length_squared() > 1.0 else Vector2(float(runtime.facing), 0.0)
			var w := maxi(26, int(round(34.0 * tempo)))
			_set_strike(w, 18, Vector2.ZERO, Vector2.ZERO)
			atk_anim = &"Attack1"
		Move.MOON_WAVE:
			_ranged_shot_queued = true
			_aim_dir = Vector2(float(runtime.facing), 0.0)
			var w := maxi(22, int(round(30.0 * tempo)))
			_set_strike(w, 20, Vector2.ZERO, Vector2.ZERO)
			atk_anim = &"Attack3"
		Move.MOON:
			var w := maxi(50, int(round(64.0 * tempo)))
			_set_strike(w, 40, Vector2(arena_half_width * 2, 104), Vector2(-position.x * runtime.facing, FLOOR - position.y - 52))
			recovery_frames = maxi(40, int(round(54.0 * tempo)))
			atk_anim = &"Attack3"
		Move.FLAME_CHARGE:
			var w := maxi(26, int(round((26.0 if chained else 34.0) * tempo)))
			_set_strike(w, 26, Vector2(142, 128), Vector2(36, -64))
			active_frames = 22
			recovery_frames = maxi(24, int(round(32.0 * tempo)))
			atk_anim = &"Run"
		Move.MAGMA_PILLARS:
			var w := maxi(34, int(round(46.0 * tempo)))
			_set_strike(w, 28, Vector2.ZERO, Vector2.ZERO)
			active_frames = 10
			recovery_frames = maxi(26, int(round(34.0 * tempo)))
			var offsets: Array = [-265.0, -90.0, 90.0, 265.0] if is_enraged() else [-190.0, 0.0, 190.0]
			for ox_raw in offsets:
				var ox := float(ox_raw)
				var px := clampf(aim.x + ox, -arena_half_width + 64.0, arena_half_width - 64.0)
				_zone_positions.append(Vector2(px, FLOOR))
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
			_takeoff = global_position
			var perch_x := clampf(aim.x - float(runtime.facing) * 280.0, -arena_half_width + 72.0, arena_half_width - 72.0)
			_landing = Vector2(perch_x, FLOOR - 245.0)
			_aim_dir = Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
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
					minf(FLOOR - 48.0, aim.y + off.y)
				)
				_zone_positions.append(jp)
			atk_anim = &"Attack3"
		Move.PHANTOM_MIRAGE:
			var w := maxi(24, int(round(34.0 * tempo)))
			_set_strike(w, 24 if phase < 2 else 28, Vector2(276, 132), Vector2(106, -66))
			active_frames = 7
			recovery_frames = maxi(20, int(round(26.0 * tempo)))
			atk_anim = &"Attack2"
	super._start_enemy_attack()
	if animator != null and animator.has_animation(atk_anim):
		animator.play(atk_anim, true)


func _set_strike(windup: int, damage: int, extent: Vector2, center: Vector2) -> void:
	telegraph_frames = windup
	attack_damage = damage
	attack_box_size = extent
	attack_box_offset = center


func _tick_attack_telegraph(delta: float) -> void:
	super._tick_attack_telegraph(delta)
	if move in [Move.FAN, Move.EMBER_ORB, Move.MOON_WAVE, Move.MAGMA_PILLARS, Move.JUDGEMENT_CUT]:
		velocity = Vector2.ZERO
	elif move == Move.FLAME_CHARGE:
		velocity = Vector2.ZERO
		if _state_frame % 4 == 0 and animator != null:
			animator.trigger_aura(Color("ff7a28"), 0.25)
	elif move == Move.GALE_VORTEX:
		var hover_y := FLOOR - 175.0
		velocity = Vector2(0.0, clampf((hover_y - global_position.y) * 5.0, -320.0, 320.0))
		if target_player != null and target_player.state != PlayerController.State.DEAD and target_player.state != PlayerController.State.DASH:
			var pull_dx := global_position.x - target_player.global_position.x
			if absf(pull_dx) > 64.0 and absf(pull_dx) < 520.0:
				var pull_step := signf(pull_dx) * (235.0 if is_enraged() else 185.0) * delta
				target_player.global_position.x = clampf(target_player.global_position.x + pull_step, -arena_half_width + 36.0, arena_half_width - 36.0)
		if _state_frame % 12 == 1 and slash_vfx != null:
			slash_vfx.spawn_gale_vortex(global_position + Vector2(0.0, -74.0))
	elif move == Move.SKY_BARRAGE:
		var t_sb := float(_state_frame) / float(maxi(1, telegraph_frames)) if state == State.ATTACK_TELEGRAPH else 1.0
		var next_sb := _takeoff.lerp(_landing, smoothstep(0.0, 1.0, t_sb))
		velocity = (next_sb - global_position) / maxf(delta, 0.001)
		if target_player != null:
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
			animator.set_facing(runtime.facing)
			var raw_sb := (target_player.global_position + Vector2(0.0, -48.0)) - (global_position + Vector2(0.0, -56.0))
			_aim_dir = raw_sb.normalized() if raw_sb.length_squared() > 1.0 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
	elif move == Move.PHANTOM_MIRAGE:
		velocity = Vector2.ZERO
		if not _mirage_warped and state == State.ATTACK_TELEGRAPH and _state_frame >= maxi(4, int(round(float(telegraph_frames) * 0.46))) and target_player != null:
			_mirage_warped = true
			var from_pos := global_position
			var behind_x := clampf(
				target_player.global_position.x - float(target_player.runtime.facing) * 102.0,
				-arena_half_width + 72.0,
				arena_half_width - 72.0
			)
			global_position = Vector2(behind_x, FLOOR)
			runtime.facing = 1 if target_player.global_position.x >= global_position.x else -1
			animator.set_facing(runtime.facing)
			reset_physics_interpolation()
			if afterimage_pool != null:
				afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.28)
			if slash_vfx != null:
				slash_vfx.spawn_blink_streak(from_pos, global_position, COLORS[kind])
			CombatDirector.telegraph_pinged.emit(self, global_position + Vector2(0.0, -90.0))
	elif move == Move.DIVE:
		var t := float(_state_frame) / telegraph_frames if state == State.ATTACK_TELEGRAPH else 1.0
		var peak := Vector2(_landing.x, FLOOR - 258)
		var next := _takeoff.lerp(peak, smoothstep(0.0, 0.62, t)).lerp(_landing, smoothstep(0.74, 1.0, t))
		velocity = (next - global_position) / delta
		if t > 0.72 and _state_frame % 2 == 0 and afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, COLORS[kind], 0.16)


func get_upcoming_attack_rect() -> Rect2:
	if move == Move.DIVE:
		return Rect2(_landing + Vector2(0.0, attack_box_offset.y) - attack_box_size * 0.5, attack_box_size)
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
			return Rect2(best.x - 58.0, FLOOR - 220.0, 116.0, 220.0)
		return Rect2(best.x - 72.0, best.y - 72.0, 144.0, 144.0)
	return super.get_upcoming_attack_rect()


func _tick_attack_active(delta: float) -> void:
	if move == Move.MAGMA_PILLARS or move == Move.JUDGEMENT_CUT:
		velocity = Vector2.ZERO
		animator.set_normalized_frame(0.78)
		if _state_frame == 1:
			CombatDirector.boss_hazard_pillar_requested.emit(self, _zone_positions.duplicate(), &"magma" if move == Move.MAGMA_PILLARS else &"judgement")
		if _state_frame >= active_frames:
			animator.reset_transform_scale(runtime.facing)
			_enter_state(State.ATTACK_RECOVERY)
		return
	if move == Move.SKY_BARRAGE:
		velocity = Vector2(float(runtime.facing) * 400.0, 0.0)
		animator.set_normalized_frame(0.78)
		if _state_frame == 1:
			_fire_projectile()
		elif _state_frame in [5, 10, 15] and target_player != null:
			var aim_vec := (target_player.global_position + Vector2(0.0, -48.0)) - (global_position + Vector2(0.0, -52.0))
			var dir := aim_vec.normalized() if aim_vec.length_squared() > 1.0 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
			_launch_projectile(Projectile.Kind.FEATHER_DART, dir)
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
		if _state_frame == 1 and slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 1.25)
	elif move == Move.HAMMER and _state_frame == 1:
		var impact_pt := Vector2(clampf(global_position.x + float(runtime.facing) * 132.0, -arena_half_width + 64.0, arena_half_width - 64.0), FLOOR)
		CombatDirector.boss_hazard_pillar_requested.emit(self, [impact_pt], &"hammer_scorch")
	elif move == Move.FLAME_CHARGE:
		if _state_frame % 3 == 0 and afterimage_pool != null:
			afterimage_pool.spawn_ghost(animator.sprite, Color("ff7828"), 0.22)
		if _state_frame == 1 and slash_vfx != null:
			slash_vfx.spawn_dust_ring(global_position, 1.35)
		if _state_frame == 12:
			CombatDirector.boss_hazard_pillar_requested.emit(self, [Vector2(global_position.x, FLOOR)], &"charge_trail")
	super._tick_attack_active(delta)
	if state == State.ATTACK_ACTIVE and move == Move.FLAME_CHARGE:
		velocity = Vector2(float(runtime.facing) * (700.0 if is_enraged() else 620.0), 0.0)
	elif move in [Move.FAN, Move.EMBER_ORB, Move.MOON_WAVE, Move.GALE_VORTEX]:
		velocity = Vector2.ZERO


func _fire_projectile() -> void:
	match move:
		Move.EMBER_ORB:
			var angles: Array = ENRAGED_EMBER_ANGLES if is_enraged() else EMBER_ANGLES
			for angle: float in angles:
				_launch_projectile(Projectile.Kind.EMBER_ORB, _aim_dir.rotated(angle))
		Move.MOON_WAVE:
			var angles: Array = ENRAGED_MOON_WAVE_ANGLES if phase >= 2 else MOON_WAVE_ANGLES
			var horiz := Vector2(float(runtime.facing), 0.0)
			for angle: float in angles:
				_launch_projectile(Projectile.Kind.MOON_WAVE, horiz.rotated(angle))
		Move.GALE_VORTEX:
			if slash_vfx != null:
				slash_vfx.spawn_gale_vortex(global_position + Vector2(0.0, -74.0))
			var v_angles: Array = ENRAGED_VORTEX_ANGLES if is_enraged() else VORTEX_ANGLES
			for angle: float in v_angles:
				_launch_projectile(Projectile.Kind.FEATHER_DART, Vector2.RIGHT.rotated(angle))
		Move.SKY_BARRAGE:
			var dir := _aim_dir if _aim_dir.length_squared() > 0.1 else Vector2(float(runtime.facing) * 0.45, 0.89).normalized()
			_launch_projectile(Projectile.Kind.FEATHER_DART, dir)
		_:
			var angles: Array = ENRAGED_FAN_ANGLES if is_enraged() else FAN_ANGLES
			for angle: float in angles:
				_launch_projectile(Projectile.Kind.FEATHER_DART, _aim_dir.rotated(angle))


func _tick_attack_recovery(delta: float) -> void:
	if _followups > 0 and _state_frame >= 6 and target_player.state != PlayerController.State.DEAD:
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
	var center := Vector2(0, -96)
	var f_frame := CombatDirector.physics_frame

	# Textured ground shadow + Boss animated pixel vortex aura (zero hand-drawn geometry!)
	if _grounded_25d or absf(get_plane_y() - FLOOR) < 42.0:
		draw_texture_rect(GLOW_TEX, Rect2(-74.0, -14.0, 148.0, 28.0), false, Color(0.03, 0.04, 0.08, 0.62))
	var aura_f := (f_frame / 6) % 4
	var aura_scale := Vector2(5.4, 5.4) if is_enraged() else Vector2(4.4, 4.4)
	_draw_sheet_frame(VORTEX_TEX, 4, aura_f, center, aura_scale, float(f_frame) * 0.015, Color(accent.r, accent.g, accent.b, 0.36 if is_enraged() else 0.22))
	if kind == Kind.WARDEN:
		for i in range(4):
			var oa := float(f_frame) * 0.035 + TAU * float(i) / 4.0
			var op := center + Vector2(cos(oa) * 96.0, sin(oa) * 48.0)
			_draw_sheet_frame(EMBER_TEX, 4, (f_frame / 5 + i) % 4, op, Vector2(1.4, 1.4), oa + PI * 0.5, Color(1.0, 0.88, 0.55, 0.78))
	elif kind == Kind.SWORDMASTER and phase >= 2:
		_draw_sheet_frame(RING_TEX, 4, (f_frame / 5) % 4, center, Vector2(6.2, 6.2), 0.0, Color(accent.r, accent.g, accent.b, 0.42))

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
			var tiles := 7
			for i in range(tiles):
				var u := (float(i) + 0.5) / float(tiles)
				var wx := lerpf(rect.position.x + 24.0, rect.end.x - 24.0, u)
				var wf := (f_frame / 4 + i) % 4
				_draw_sheet_frame(FIRE_WALL_TEX, 4, wf, Vector2(wx, rect.end.y - 24.0), Vector2(2.6, 1.9 + 0.5 * t), 0.0, Color(accent.r, accent.g, accent.b, 0.34 + 0.46 * t))
		Move.HAMMER:
			var rect := _local_attack_rect()
			var hc := Vector2(rect.get_center().x, rect.end.y - 10.0)
			var hf := clampi(int(floor(t * 4.0)), 0, 3)
			_draw_sheet_frame(HALO_TEX, 4, hf, hc, Vector2(7.6 * (0.75 + 0.25 * t), 2.8), 0.0, Color(accent.r, accent.g, accent.b, 0.42 + 0.46 * t))
			_draw_sheet_frame(GLINT_TEX, 4, (f_frame / 4) % 4, hc + Vector2(0.0, -32.0), Vector2(2.8, 2.8), 0.0, Color(1.0, 0.90, 0.56, 0.40 + 0.52 * t))
		Move.DIVE:
			var dc := to_local(_landing + Vector2(0.0, -8.0))
			var df := (f_frame / 4) % 4
			_draw_sheet_frame(HALO_TEX, 4, df, dc, Vector2(5.8 * (0.76 + 0.24 * t), 2.4), 0.0, Color(accent.r, accent.g, accent.b, 0.44 + 0.46 * t))
			_draw_sheet_frame(RING_TEX, 4, (f_frame / 5) % 4, dc + Vector2(0.0, -40.0 * (1.0 - t)), Vector2(2.6, 2.6), 0.0, Color(1.0, 0.94, 0.72, 0.35 + 0.55 * t))
		Move.CUT:
			var rect := _local_attack_rect()
			var cf := clampi(int(floor(t * 6.0)), 0, 5)
			var slash_tex := SLASH_RED_TEX if kind == Kind.SWORDMASTER else SLASH_GOLD_TEX
			_draw_sheet_frame(slash_tex, 6, cf, rect.get_center(), Vector2(float(runtime.facing) * 2.2, 2.0), 0.0, Color(accent.r, accent.g, accent.b, 0.32 + 0.58 * t))
		Move.MOON:
			var xa := to_local(Vector2(-arena_half_width - 40.0, FLOOR))
			var xb := to_local(Vector2(arena_half_width + 40.0, FLOOR))
			var segs := 14
			for i in range(segs):
				var u := (float(i) + 0.5) / float(segs)
				var mx := lerpf(xa.x, xb.x, u)
				var mf := (f_frame / 4 + i) % 4
				_draw_sheet_frame(FIRE_WALL_TEX, 4, mf, Vector2(mx, xa.y - 42.0), Vector2(3.6, 3.2 * (0.72 + 0.34 * t)), 0.0, Color(accent.r, accent.g, accent.b, 0.32 + 0.52 * t))
		Move.FLAME_CHARGE:
			var f3 := floori(float(f_frame) / 3.0)
			var lane_segs := 6
			for i in range(lane_segs):
				var lx := float(runtime.facing) * (62.0 + float(i) * 64.0)
				var lf := (f3 + i) % 4
				_draw_sheet_frame(FIRE_WALL_TEX, 4, lf, Vector2(lx, -38.0), Vector2(2.4, 2.2 + 0.6 * t), 0.0, Color(1.0, 0.56, 0.22, 0.32 + 0.48 * t))
			_draw_sheet_frame(GLINT_TEX, 4, f3 % 4, Vector2(float(runtime.facing) * 44.0, -76.0), Vector2(3.0 + t * 1.4, 3.0 + t * 1.4), 0.0, Color(1.0, 0.88, 0.44, 0.55 + 0.42 * t))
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
			_draw_sheet_frame(VORTEX_TEX, 4, f3_g % 4, Vector2(0.0, -84.0), Vector2(3.8 + t * 1.1, 3.8 + t * 1.1), float(f_frame) * 0.14, Color(0.32, 0.88, 1.0, 0.22 + 0.26 * t))
			_draw_sheet_frame(RING_TEX, 4, (f_frame >> 2) % 4, Vector2(0.0, -84.0), Vector2(6.8 * (1.22 - 0.52 * t), 6.8 * (1.22 - 0.52 * t)), 0.0, Color(0.58, 0.96, 1.0, 0.28 + 0.36 * t))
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
			_draw_sheet_frame(SLASH_RED_TEX, 6, pf, rect_pm.get_center(), Vector2(float(runtime.facing) * 2.4, 1.9), 0.0, Color(1.0, 0.28, 0.44, 0.35 + 0.60 * t))
			_draw_sheet_frame(GLINT_TEX, 4, floori(float(f_frame) / 3.0) % 4, Vector2(float(runtime.facing) * 48.0, -76.0), Vector2(2.8, 2.8), 0.0, Color(1.0, 0.88, 0.72, 0.50 + 0.45 * t))


func _draw_ranged_forecast(tex: Texture2D, frames: int, angles: Array, base_dir: Vector2, col: Color, t: float, active: bool, s_vec: Vector2) -> void:
	var origin := Vector2(float(runtime.facing) * 28.0, -86.0)
	var f_frame := CombatDirector.physics_frame
	_draw_sheet_frame(GLINT_TEX, 4, (f_frame / 3) % 4, origin, Vector2(2.4 + t * 1.4, 2.4 + t * 1.4), 0.0, Color(col.r, col.g, col.b, 0.52 + 0.45 * t))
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
