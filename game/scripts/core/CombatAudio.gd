class_name CombatAudio
extends Node

## Curated CC0 real-foley katana & combat audio system.
## Loads 38 zero-latency (<=1.3ms onset) 44.1kHz 16-bit PCM WAV samples from
## res://assets/audio/sfx/ into randomized multi-variant banks, protects the
## Master bus with a soft limiter, and applies anti-repetition + multi-hit
## voice stack ducking so high-speed combos sound sharp, weighty, and organic
## with zero synthetic UI-chime artifacts.

const SFX_DIR := "res://assets/audio/sfx/"
const SFX_BUS_NAME := "SFX"
const POOL_SIZE := 16
const STACK_WINDOW_MSEC := 42
const MAX_STACK_PER_BANK := 3

const BANK_FILES: Dictionary = {
	&"swing_light": ["swing_light_1.wav", "swing_light_2.wav", "swing_light_3.wav"],
	&"swing_heavy": ["swing_heavy_1.wav", "swing_heavy_2.wav", "swing_heavy_3.wav"],
	&"hit_light": ["hit_light_1.wav", "hit_light_2.wav", "hit_light_3.wav"],
	&"hit_heavy": ["hit_heavy_1.wav", "hit_heavy_2.wav", "hit_heavy_3.wav"],
	&"hit_launcher": ["hit_launcher.wav"],
	&"hit_slam": ["hit_slam.wav"],
	&"hit_wall_bounce": ["hit_wall_bounce.wav"],
	&"steel_clash": ["steel_clash_1.wav", "steel_clash_2.wav", "steel_clash_3.wav"],
	&"poise_break": ["poise_break.wav"],
	&"counter_break": ["counter_break.wav"],
	&"back_break": ["back_break.wav"],
	&"sword_draw": ["sword_draw.wav"],
	&"sword_sheath": ["sword_sheath.wav"],
	&"iaido_cleave": ["iaido_cleave.wav"],
	&"telegraph_glint": ["telegraph_glint.wav"],
	&"perfect_dodge": ["perfect_dodge.wav"],
	&"dash_whoosh": ["dash_whoosh_1.wav", "dash_whoosh_2.wav"],
	&"prop_lantern_break": ["prop_lantern_break.wav"],
	&"prop_shoji_tear": ["prop_shoji_tear.wav"],
	&"prop_oil_ignite": ["prop_oil_ignite.wav"],
	&"bamboo_spring": ["bamboo_spring.wav"],
	&"tea_shrine_heal": ["tea_shrine_heal.wav"],
	&"gate_lock": ["gate_lock.wav"],
	&"gate_unlock": ["gate_unlock.wav"],
	&"arrow_fire": ["arrow_fire.wav"],
	&"player_hurt": ["player_hurt.wav"],
	&"enemy_stomp": ["enemy_stomp.wav"],
}

## Backward-compatible aliases so legacy callers (e.g. play_clip(&"whoosh_light")) continue working.
const CLIP_ALIASES: Dictionary = {
	&"whoosh_light": &"swing_light",
	&"whoosh_heavy": &"swing_heavy",
	&"hit_armor": &"steel_clash",
	&"telegraph_ping": &"telegraph_glint",
}

var _banks: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _last_variant_idx: Dictionary = {}
var _last_play_msec: Dictionary = {}
var _stack_count: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _headless: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	_rng.randomize()
	_load_all_banks()
	_ensure_sfx_bus()

	if _headless:
		return

	_ensure_master_limiter()
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = SFX_BUS_NAME
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)

	CombatDirector.swing_started.connect(_on_swing_started)
	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(_on_armor_clanged)
	CombatDirector.poise_broken.connect(_on_poise_broken)
	CombatDirector.ground_bounced.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"hit_slam", -4.5, 1.12))
	CombatDirector.slam_impacted.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"hit_slam", -0.8, 0.92))
	CombatDirector.wall_bounced.connect(func(_t: Node, _p: Vector2, _n: float) -> void: play_clip(&"hit_wall_bounce", -2.0, 1.0))
	CombatDirector.charge_ready.connect(func(_a: Node, _p: Vector2) -> void: play_clip(&"sword_sheath", -2.5, 1.08))
	CombatDirector.counter_break_triggered.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"counter_break", -0.8, 1.02))
	CombatDirector.back_break_triggered.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"back_break", -1.2, 1.0))
	CombatDirector.whiff_back_exposed.connect(func(_e: Node, _p: Vector2) -> void: play_clip(&"dash_whoosh", -9.0, 1.10))
	CombatDirector.enemy_stepped.connect(func(_p: Node, _t: Node, _pos: Vector2) -> void: play_clip(&"enemy_stomp", -2.5, 1.04))
	CombatDirector.blink_chased.connect(_on_blink_chased)
	CombatDirector.telegraph_pinged.connect(func(_e: Node, _p: Vector2) -> void: play_clip(&"telegraph_glint", -4.0, 1.0))
	CombatDirector.enemy_evaded.connect(func(_e: Node, _a: Vector2, _b: Vector2) -> void: play_clip(&"dash_whoosh", -5.0, 1.18))
	CombatDirector.anti_air_triggered.connect(_on_anti_air)
	CombatDirector.prop_shattered.connect(_on_prop_shattered)
	CombatDirector.perfect_dodge_triggered.connect(func(_p: Node, _e: Node) -> void: play_clip(&"perfect_dodge", -1.2, 1.0))
	CombatDirector.bamboo_sprung.connect(func(_a: Node, _p: Vector2) -> void: play_clip(&"bamboo_spring", -2.0, 1.04))
	CombatDirector.player_healed.connect(_on_player_healed)
	CombatDirector.room_gate_changed.connect(func(locked: bool) -> void: play_clip(&"gate_lock" if locked else &"gate_unlock", -1.5 if locked else -2.5, 1.0))
	CombatDirector.player_damaged.connect(func(_p: Node, _dmg: int) -> void: play_clip(&"player_hurt", -1.8, 1.0))
	CombatDirector.enemy_defeated.connect(_on_enemy_defeated)
	CombatDirector.skill_casted.connect(_on_skill_casted)
	CombatDirector.item_used.connect(func(_a: Node, item_id: StringName, _r: int) -> void: play_clip(&"prop_oil_ignite" if item_id in [&"item_thunder_talisman", &"item_whetstone_oil"] else &"tea_shrine_heal", -1.5, 1.05))
	CombatDirector.ultimate_casted.connect(func(_a: Node, _u: StringName) -> void: play_clip(&"iaido_cut", 0.0, 0.92); play_clip(&"counter_break", -1.5, 0.96))
	CombatDirector.level_up_achieved.connect(func(_lv: int, _pts: int) -> void: play_clip(&"gate_unlock", -1.2, 1.18))
	CombatDirector.boss_ultimate_unlocked.connect(func(_uid: StringName, _bn: String) -> void: play_clip(&"gate_unlock", 0.0, 1.02); play_clip(&"sword_sheath", -1.5, 1.08))
	CombatDirector.blade_clashed.connect(_on_blade_clashed)
	CombatDirector.projectile_deflected.connect(_on_projectile_deflected)
	CombatDirector.elite_executed.connect(_on_elite_executed)
	CombatDirector.reward_mob_defeated.connect(func(_e: Node, _p: Node, _pos: Vector2) -> void:
		play_clip(&"perfect_dodge", -0.8, 1.12)
		play_clip(&"tea_shrine_heal", -1.5, 1.14)
		play_clip(&"sword_sheath", -2.2, 1.20)
	)


func _ensure_sfx_bus() -> void:
	if AudioServer.get_bus_index(SFX_BUS_NAME) < 0:
		AudioServer.add_bus()
		var sfx_bus_idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(sfx_bus_idx, SFX_BUS_NAME)
		AudioServer.set_bus_send(sfx_bus_idx, &"Master")


func _ensure_master_limiter() -> void:
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx < 0:
		return
	for i in range(AudioServer.get_bus_effect_count(master_idx)):
		if AudioServer.get_bus_effect(master_idx, i) is AudioEffectLimiter:
			return
	var limiter := AudioEffectLimiter.new()
	limiter.ceiling_db = -1.0
	limiter.threshold_db = -4.0
	limiter.soft_clip_db = 2.0
	AudioServer.add_bus_effect(master_idx, limiter)


func _load_all_banks() -> void:
	_banks.clear()
	for bank_name: StringName in BANK_FILES.keys():
		var streams: Array[AudioStream] = []
		var file_list: Array = BANK_FILES[bank_name]
		for rel_file: String in file_list:
			var full_path := SFX_DIR + rel_file
			if ResourceLoader.exists(full_path):
				var res := ResourceLoader.load(full_path)
				if res is AudioStream:
					streams.append(res as AudioStream)
		if not streams.is_empty():
			_banks[bank_name] = streams


## Diagnostic helper for automated tests: confirms every declared WAV bank loaded cleanly.
func get_bank_audit() -> Dictionary:
	var expected_files := 0
	var loaded_files := 0
	var missing: Array[String] = []
	for bank_name: StringName in BANK_FILES.keys():
		var file_list: Array = BANK_FILES[bank_name]
		expected_files += file_list.size()
		var loaded_list: Array = _banks.get(bank_name, [])
		loaded_files += loaded_list.size()
		if loaded_list.size() < file_list.size():
			for rel_file: String in file_list:
				if not ResourceLoader.exists(SFX_DIR + rel_file):
					missing.append(rel_file)
	return {
		"bank_count": _banks.size(),
		"expected_banks": BANK_FILES.size(),
		"expected_files": expected_files,
		"loaded_files": loaded_files,
		"missing": missing,
	}


func _on_swing_started(_actor: Node, tag: StringName) -> void:
	match tag:
		&"iaido_beam":
			play_clip(&"sword_draw", -1.5, 1.04)
			play_clip(&"swing_heavy", -3.5, 1.12)
		&"flash_counter", &"phantom":
			play_clip(&"sword_draw", -2.0, 1.14)
			play_clip(&"swing_light", -4.5, 1.16)
		&"crimson_exec":
			play_clip(&"sword_draw", -2.0, 0.96)
			play_clip(&"swing_heavy", -3.0, 0.94)
		&"launcher", &"heavy", &"slam", &"whirlwind", &"flurry", &"otg_sweep":
			play_clip(&"swing_heavy", -5.5, 1.0)
		&"arrow":
			play_clip(&"arrow_fire", -3.5, 1.0)
		&"feather_dart":
			play_clip(&"arrow_fire", -4.5, 1.22)
			play_clip(&"swing_light", -8.0, 1.26)
		&"dash":
			play_clip(&"dash_whoosh", -4.5, 1.04)
		_:
			play_clip(&"swing_light", -4.8, 1.0)


func _on_skill_casted(_actor: Node, _slot: StringName, skill_id: StringName, is_synergy: bool) -> void:
	if is_synergy:
		play_clip(&"sword_sheath", -2.0, 1.14)
	match skill_id:
		&"skill_iaido_judgement", &"skill_thunder_flash":
			play_clip(&"sword_draw", -1.5, 1.08)
		&"skill_blade_tempest":
			play_clip(&"dash_whoosh", -2.5, 0.92)
		_:
			play_clip(&"swing_heavy", -2.5, 1.06)


func _on_blade_clashed(_player: Node, _enemy: Node, _world_pos: Vector2) -> void:
	play_clip(&"steel_clash", -0.4, 1.12)
	play_clip(&"sword_sheath", -3.0, 1.18)


func _on_projectile_deflected(_player: Node, _proj: Node, _world_pos: Vector2) -> void:
	play_clip(&"steel_clash", -1.2, 1.32)


func _on_elite_executed(_enemy: Node, _world_pos: Vector2, _facing: int, is_elite: bool = true) -> void:
	if is_elite:
		play_clip(&"iaido_cleave", 0.5, 0.84)
		play_clip(&"poise_break", -1.0, 0.92)
		play_clip(&"sword_sheath", -2.2, 1.06)
	else:
		play_clip(&"iaido_cleave", -1.0, 1.04)
		play_clip(&"sword_sheath", -3.2, 1.16)


func _on_hit_visual(_pos: Vector2, _dmg: int, _facing: int, kind: StringName) -> void:
	# Subtle grounded pitch lift across rapid combos (capped at +8% to stay realistic, never chipmunk).
	var combo_lift := 1.0 + minf(float(CombatDirector.combo_count) * 0.008, 0.08)
	match kind:
		&"iaido_beam":
			play_clip(&"iaido_cleave", -0.5, 1.0)
		&"flash_counter":
			play_clip(&"iaido_cleave", -1.0, 1.08)
		&"phantom":
			play_clip(&"iaido_cleave", -1.5, 1.12)
		&"crimson_exec":
			play_clip(&"iaido_cleave", -0.6, 0.94)
		&"flurry":
			play_clip(&"hit_heavy", -2.0, 1.04 * combo_lift)
		&"whirlwind":
			play_clip(&"hit_light", -2.5, 1.03 * combo_lift)
			play_clip(&"swing_light", -9.0, 1.10)
		&"slam":
			play_clip(&"hit_slam", -0.8, 0.98)
		&"launcher":
			play_clip(&"hit_launcher", -1.2, 1.0)
		&"heavy":
			play_clip(&"hit_heavy", -0.8, combo_lift)
		_:
			play_clip(&"hit_light", -1.4, combo_lift)


func _on_armor_clanged(_t: Node, _p: Vector2, _d: int) -> void:
	play_clip(&"steel_clash", -2.5, 1.0)


func _on_poise_broken(_t: Node, _p: Vector2) -> void:
	play_clip(&"poise_break", -0.5, 1.0)


func _on_blink_chased(_p: Node, _a: Vector2, _b: Vector2) -> void:
	play_clip(&"dash_whoosh", -3.5, 1.22)
	play_clip(&"sword_draw", -9.5, 1.15)


func _on_anti_air(_t: Node, _p: Vector2) -> void:
	play_clip(&"hit_launcher", -1.5, 1.08)
	play_clip(&"steel_clash", -6.5, 1.14)


func _on_prop_shattered(prop: Node, _pos: Vector2, _dir: int) -> void:
	if prop is BreakableProp:
		match (prop as BreakableProp).prop_kind:
			BreakableProp.PropKind.SHOJI_SCREEN:
				play_clip(&"prop_shoji_tear", -2.0, 1.0)
				return
			BreakableProp.PropKind.OIL_BRAZIER:
				play_clip(&"prop_oil_ignite", -1.2, 1.0)
				return
			BreakableProp.PropKind.TEA_SHRINE:
				play_clip(&"tea_shrine_heal", -2.5, 1.0)
				return
			BreakableProp.PropKind.BRITTLE_WALL:
				play_clip(&"hit_wall_bounce", -1.0, 0.82)
				play_clip(&"prop_lantern_break", -2.2, 0.78)
				return
	play_clip(&"prop_lantern_break", -1.8, 1.0)


func _on_player_healed(_amt: int, _pos: Vector2) -> void:
	var now := Time.get_ticks_msec()
	var last_tea := int(_last_play_msec.get(&"tea_shrine_heal", -9999))
	if now - last_tea < 140:
		return
	play_clip(&"tea_shrine_heal", -3.5, 1.04)


func _on_enemy_defeated(_enemy: Node, _pos: Vector2) -> void:
	play_clip(&"hit_heavy", -5.5, 0.86)
	play_clip(&"dash_whoosh", -9.0, 0.78)


func play_clip(clip_name: StringName, volume_db: float = -3.0, base_pitch: float = 1.0) -> void:
	if _headless or _players.is_empty():
		return
	var resolved: StringName = CLIP_ALIASES.get(clip_name, clip_name)
	if not _banks.has(resolved):
		return
	var variants: Array = _banks[resolved]
	if variants.is_empty():
		return

	# Multi-hit voice stack ducking: prevents 3+ simultaneous hits on one frame from clipping harshly.
	var now := Time.get_ticks_msec()
	var prev_ms := int(_last_play_msec.get(resolved, -9999))
	var stack := 0
	if now - prev_ms <= STACK_WINDOW_MSEC:
		stack = int(_stack_count.get(resolved, 0)) + 1
		if stack >= MAX_STACK_PER_BANK:
			return
	_last_play_msec[resolved] = now
	_stack_count[resolved] = stack

	var duck_db := -4.0 * float(stack)
	var stack_pitch_offset := 1.0 + (0.035 if stack == 1 else (-0.035 if stack == 2 else 0.0))

	# Anti-repetition variant pick (never repeats the exact same recording twice in a row).
	var idx := 0
	if variants.size() > 1:
		var last_idx := int(_last_variant_idx.get(resolved, -1))
		idx = _rng.randi_range(0, variants.size() - 1)
		if idx == last_idx:
			idx = (idx + 1 + _rng.randi_range(0, variants.size() - 2)) % variants.size()
		_last_variant_idx[resolved] = idx

	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = variants[idx]
	p.volume_db = volume_db + duck_db + _rng.randf_range(-0.6, 0.5)
	p.pitch_scale = clampf(base_pitch * stack_pitch_offset * _rng.randf_range(0.96, 1.04), 0.55, 1.65)
	p.play()
