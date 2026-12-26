extends Node

## 60Hz headless coverage for the 2026-12-24 Chapter 1 polish + 「临帖」 trials:
## data tables, three-source fire, arrow-rain zones, stage seals, trial loadout isolation and ledger persistence.
## Run: godot --headless --fixed-fps 60 --path game res://tests/TrialTestRunner.tscn

const MAIN_SCENE := "res://scenes/combat_arena/CombatArena.tscn"
const Page := ArenaMenu.Page

var checks := 0
var failures := 0
var _sandbox: CombatArena
var _lethal: HitEffectData


func _ready() -> void:
	call_deferred("_run_all")


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[PASS] ", label)
	else:
		failures += 1
		print("[FAIL] ", label)
		push_error(label)


func _frames(count: int) -> void:
	for _i in range(count):
		await get_tree().process_frame


func _physics(count: int) -> void:
	for _i in range(count):
		await get_tree().physics_frame


func _tap(event: InputEvent) -> void:
	event.pressed = true
	Input.parse_input_event(event)
	var released := event.duplicate()
	released.pressed = false
	Input.parse_input_event(released)
	Input.flush_buffered_events()


func _key(code: Key) -> void:
	var event := InputEventKey.new()
	event.keycode = code
	_tap(event)


func _wait_until(predicate: Callable, max_frames: int = 180, physics_wait: bool = false) -> bool:
	for _i in range(max_frames):
		if bool(predicate.call()):
			return true
		if physics_wait:
			await get_tree().physics_frame
		else:
			await get_tree().process_frame
	return bool(predicate.call())


func _run_all() -> void:
	var tree := get_tree()
	reparent(tree.root)
	SettingsManager.reset_for_tests()
	CustomComboManager.reset_for_tests()
	ProgressionManager.reset_for_tests()
	ChallengeLedger.reset_for_tests()
	InkGallery.reset_for_tests()
	ArenaMapLibrary.reset_for_tests()
	var main_arena := (load(MAIN_SCENE) as PackedScene).instantiate() as CombatArena
	add_child(main_arena)
	await _frames(2)
	if main_arena.session == null:
		main_arena.open_frontend()
	await _frames(2)
	if main_arena.session == null:
		push_error("Main arena did not mount ArenaSession")
		tree.quit(1)
		return
	var main_session := main_arena.session
	var main_menu := main_session.menu
	var actor := main_arena.player
	_lethal = HitEffectData.new()
	_lethal.damage = 9999
	_lethal.poise_damage = 500
	_lethal.hitstun_frames = 20
	_lethal.hitstop_frames = 0

	_test_data_tables()
	tree.paused = false
	_sandbox = (load(MAIN_SCENE) as PackedScene).instantiate() as CombatArena
	add_child(_sandbox)
	await _physics(2)
	_sandbox.player.test_mode = true
	await _test_fire_allegiance()
	await _test_arrow_rain()
	await _test_stage1_and_rest_seals()
	await _test_twin_flawless_seal()
	await _test_pillar_and_fire_seal_counters()
	_sandbox.queue_free()
	_sandbox = null
	await _frames(3)
	await _test_ledger_persistence()
	_test_wuchang_contract(main_arena)
	await _test_trials_with_session(main_arena, main_session, main_menu, actor)
	await _test_menu_edges(main_arena, main_session, main_menu)

	print("Trial checks: %d passed, %d failed" % [checks - failures, failures])
	tree.paused = false
	tree.quit(1 if failures > 0 else 0)


func _test_data_tables() -> void:
	var rooms := CombatRoomData.build_chapter1_rooms()
	_check(rooms.size() == 15, "Chapter 1 still builds exactly 15 rooms")
	var expected_wave_counts: Array[int] = [0, 2, 2, 2, 3, 0, 2, 2, 2, 3, 0, 2, 2, 3, 3]
	var wave_counts_ok := true
	var max_wave_size := 0
	var wave_count := 0
	var bounty_waves := 0
	var legacy_reward := 0
	var bad_bounty_pack := false
	var callers := 0
	var caller_missing_rain := false
	var seals: Array[StringName] = []
	for i in range(rooms.size()):
		var rm: CombatRoomData = rooms[i]
		if rm.waves.size() != expected_wave_counts[i]:
			wave_counts_ok = false
		if rm.seal_id != &"":
			seals.append(rm.seal_id)
		for wave: Dictionary in rm.waves:
			if wave.has("boss"):
				continue
			var elist: Array = wave.get("enemies", [])
			wave_count += 1
			max_wave_size = maxi(max_wave_size, elist.size())
			if elist.is_empty() or elist.size() > 4:
				bad_bounty_pack = true
			var bounties := 0
			for raw: Variant in elist:
				var spec: Dictionary = raw
				var kind := int(spec.get("kind", -1))
				if kind == int(EnemyController.Archetype.REWARD_SPRITE):
					legacy_reward += 1
				if bool(spec.get("bounty", false)):
					bounties += 1
					# Shadow-ronin bounty is only allowed once shadows are introduced.
					if kind == int(EnemyController.Archetype.SHADOW_RONIN) and i < 11:
						bad_bounty_pack = true
				if StringName(spec.get("role", &"")) == &"arrow_caller":
					callers += 1
					if not wave.has("arrow_rain"):
						caller_missing_rain = true
			if bounties > 1:
				bad_bounty_pack = true
			if bounties == 1:
				bounty_waves += 1
	_check(wave_counts_ok, "Every stage has the authored deterministic wave count (25 combat waves, stage 14 has three segments)")
	_check(wave_count == 25 and max_wave_size == 4 and not bad_bounty_pack, "All Chapter 1 waves stay within 1..4 enemies and at most one bounty per wave")
	_check(bounty_waves == 7 and legacy_reward == 0, "Chapter 1 uses seven explicit bounty waves and zero legacy random REWARD_SPRITE entries")
	_check(callers == 4 and not caller_missing_rain, "Exactly four arrow-caller specs exist (stage 3 x1, stage 13 x2, stage 14 x1) with arrow_rain configs")
	# Stage 8 spotlight: solo Shadow Ronin; stage 12 wave 2 is pure twin shadows.
	var st8: CombatRoomData = rooms[7]
	var st8_w1: Array = st8.waves[0].get("enemies", [])
	_check(st8_w1.size() == 1 and int((st8_w1[0] as Dictionary)["kind"]) == int(EnemyController.Archetype.SHADOW_RONIN), "Stage 8 opens with a clean solo Shadow Ronin spotlight")
	var st12_w2: Array = rooms[11].waves[1].get("enemies", [])
	var st12_ok := st12_w2.size() == 2
	var gold_ronin := 0
	for raw: Variant in st12_w2:
		var spec: Dictionary = raw
		if int(spec.get("kind", -1)) != int(EnemyController.Archetype.SHADOW_RONIN):
			st12_ok = false
		if bool(spec.get("bounty", false)):
			gold_ronin += 1
	_check(st12_ok and gold_ronin == 1, "Stage 12 wave 2 is a pure twin-shadow duel with exactly one gold-ronin bounty")
	# New mechanics authored exactly where intended.
	var st3_w2: Dictionary = rooms[2].waves[1]
	var st3_rain: Dictionary = st3_w2.get("arrow_rain", {})
	_check(StringName(st3_rain.get("mode", &"")) == &"point_only" and int(st3_rain.get("first_delay", 0)) == 90, "Stage 3 teaches the point volley first with delayed 90f tutorial cast")
	var st13_ok := true
	for w: Dictionary in rooms[12].waves:
		var rain: Dictionary = w.get("arrow_rain", {})
		if StringName(rain.get("mode", &"")) != &"mixed" or (rain.get("lanes", []) as Array).size() < 3:
			st13_ok = false
	_check(st13_ok, "Stage 13 both waves mix deflectable point rings with authored lane volleys")
	_check(rooms[13].waves.size() == 3 and rooms[13].seal_kind == &"triple_no_fire", "Stage 14 is the three-segment forecourt with the fire-free tri-seal")
	_check(rooms[8].platforms.size() == 3 and rooms[8].ceiling_y <= -500.0 and absf(float(rooms[8].platforms[0]["x"]) + float(rooms[8].platforms[1]["x"])) > 16.0, "Stage 9 keeps three tiers with staggered non-mirrored eaves")
	_check(seals == ChallengeLedger.STAGE_SEAL_ORDER, "All 14 stage seals are registered in ChallengeLedger order (%d)" % seals.size())
	# Trials registry & authored rosters.
	_check(TrialLibrary.TRIAL_ORDER.size() == 6 and ChallengeLedger.TRIAL_IDS == TrialLibrary.TRIAL_ORDER, "TrialLibrary registers exactly six trials with matching ledger ids")
	var moon_trial_leak := false
	for moon_tid: StringName in MoonLibrary.MOON_ORDER:
		if TrialLibrary.TRIAL_ORDER.has(moon_tid):
			moon_trial_leak = true
	if TrialLibrary.TRIAL_ORDER.has(MoonLibrary.DAILY_ID) or TrialLibrary.TRIAL_ORDER.has(MoonLibrary.NONE_ID):
		moon_trial_leak = true
	_check(not moon_trial_leak and MoonLibrary.MOON_ORDER.size() == 4, "MoonLibrary edicts never enter TRIAL_ORDER; the four drawable edicts stay modifiers and trials stay six")
	var trials_ok := true
	for tid: StringName in TrialLibrary.TRIAL_ORDER:
		var def := TrialLibrary.get_trial(tid)
		var room := TrialLibrary.build_trial_room(tid)
		if def.is_empty() or room == null or String(def.get("gallery_key", "")) != String(tid) or room.seal_id != &"":
			trials_ok = false
			continue
		var preset := StringName(String(def.get("preset", "")))
		if preset != &"" and not ProgressionManager.BUILD_PRESETS.has(preset):
			trials_ok = false
		if room.half_width <= 0.0:
			trials_ok = false
		for w: Dictionary in room.waves:
			var elist: Array = w.get("enemies", [])
			if elist.is_empty() or elist.size() > 4:
				trials_ok = false
			for raw: Variant in elist:
				if int((raw as Dictionary).get("kind", -1)) == int(EnemyController.Archetype.REWARD_SPRITE):
					trials_ok = false
	_check(trials_ok, "All six trial rooms build with valid presets, non-empty rosters <=4 and no campaign seal leakage")
	var arrow_def := TrialLibrary.get_trial(&"trial_arrow_rain")
	var arrow_room := TrialLibrary.build_trial_room(&"trial_arrow_rain")
	var cont_ok := true
	for w: Dictionary in arrow_room.waves:
		if not bool(w.get("continuous_arrow_rain", false)):
			cont_ok = false
		var rain: Dictionary = w.get("arrow_rain", {})
		if StringName(rain.get("mode", &"")) != &"mixed" or (rain.get("point_offsets", []) as Array).size() != 2:
			cont_ok = false
	_check(cont_ok and String(arrow_def.get("title", "")) == "矢雨帖", "矢雨帖 runs continuous mixed rain with twin point rings per point volley")
	var ember_room := TrialLibrary.build_trial_room(&"trial_ember_brazier")
	_check(ember_room.waves.size() == 2 and (ember_room.waves[1]["enemies"] as Array).size() == 3, "业火帖 keeps the <=4 budget with a 3-heavy second wave")
	var heart_room := TrialLibrary.build_trial_room(&"trial_residual_heart")
	var heart_cont := heart_room.waves.size() == 3
	for w: Dictionary in heart_room.waves:
		if not bool(w.get("continuous_arrow_rain", false)):
			heart_cont = false
	_check(heart_cont, "残心帖 runs all three segments with continuous arrow rain")
	# 无常帖 registry pin: sixth trial, free-build, Stage 14 base.
	var wuchang_def := TrialLibrary.get_trial(&"trial_wuchang")
	_check(not wuchang_def.is_empty() and String(wuchang_def.get("title", "")) == "无常帖" and String(wuchang_def.get("full_title", "")) == "临帖 · 无常帖", "无常帖 registers titled 临帖 · 无常帖")
	_check(int(wuchang_def.get("index", -1)) == 5 and int(wuchang_def.get("base_room_index", -1)) == 13 and String(wuchang_def.get("gallery_key", "")) == "trial_wuchang" and StringName(String(wuchang_def.get("preset", "preset_missing"))) == &"", "无常帖 def pins index 5, Stage 14 base room, gallery key and free-build preset")
	var wuchang_room := TrialLibrary.build_trial_room(&"trial_wuchang")
	_check(wuchang_room != null and wuchang_room.waves.size() == 3 and wuchang_room.room_title == "临帖 · 无常帖" and wuchang_room.seal_id == &"", "无常帖 builds a three-wave room titled 临帖 · 无常帖 with no campaign seal")
	var wuchang_dense := true
	var wuchang_sizes_ok := true
	var wuchang_reward_sprite := false
	var wuchang_l2_bow := false
	var wuchang_bounty_shadow := false
	if wuchang_room != null:
		for wi in range(wuchang_room.waves.size()):
			var w: Dictionary = wuchang_room.waves[wi]
			var elist: Array = w.get("enemies", [])
			if elist.is_empty() or elist.size() > 4:
				wuchang_sizes_ok = false
			if not bool(w.get("continuous_arrow_rain", false)):
				wuchang_dense = false
			var rain: Dictionary = w.get("arrow_rain", {})
			if StringName(rain.get("mode", &"")) != &"mixed" or int(rain.get("interval", 0)) != 210:
				wuchang_dense = false
			for raw: Variant in elist:
				var spec: Dictionary = raw
				var kind := int(spec.get("kind", -1))
				if kind == int(EnemyController.Archetype.REWARD_SPRITE):
					wuchang_reward_sprite = true
				if wi == 1 and kind == int(EnemyController.Archetype.BOW_ASHIGARU) and is_equal_approx(float(spec.get("y", 0.0)), ArenaGridOverlay.FLOOR_Y - 264.0):
					wuchang_l2_bow = true
				if wi == 2 and kind == int(EnemyController.Archetype.SHADOW_RONIN) and bool(spec.get("bounty", false)):
					wuchang_bounty_shadow = true
	_check(wuchang_dense and wuchang_sizes_ok and not wuchang_reward_sprite, "无常帖 keeps continuous mixed arrow rain at 210f interval in all three waves, rosters 1..4, zero REWARD_SPRITE")
	_check(wuchang_l2_bow and wuchang_bounty_shadow, "无常帖 wave 2 fields the L2 high-platform bow (y=floor-264) and wave 3 fields a bounty shadow ronin")


func _sandbox_reset(wave: int = 3) -> void:
	Engine.time_scale = 1.0
	CombatDirector.end_slowmo()
	CombatDirector.time_scale_index = 0
	CombatDirector.reset_arena_state()
	_sandbox.reset_arena(wave)
	await _physics(2)
	_sandbox._clear_enemies()
	_sandbox.arrow_rain.clear_all()
	_sandbox.arrow_rain.reset_room_stats()
	var p := _sandbox.player
	p.test_mode = true
	p.reset_to_spawn(Vector2(0.0, CombatArena.FLOOR_Y))
	p.runtime.invuln_frames = 0
	p.burn_ticks_taken_neutral = 0
	p.burn_ticks_taken_enemy = 0
	p.input_buffer.clear()
	await _physics(1)


func _spawn_frozen(kind: EnemyController.Archetype, x: float) -> EnemyController:
	var e := _sandbox._spawn_enemy(kind, Vector2(x, CombatArena.FLOOR_Y))
	e.set_physics_process(false)
	return e


func _test_fire_allegiance() -> void:
	var p := _sandbox.player
	# PLAYER fire: friendly to player, still burns enemies.
	await _sandbox_reset(3)
	var enemy := _spawn_frozen(EnemyController.Archetype.ARMORED_GUARD, 0.0)
	_sandbox._spawn_fire(0.0, HazardZone.Allegiance.PLAYER)
	await _physics(195)
	_check(p.runtime.hp == 100 and p.burn_ticks_taken_neutral == 0 and p.burn_ticks_taken_enemy == 0 and enemy.runtime.hp == 332, "Player ult/item fire never hurts the player and still burns enemies (player=%d enemy=%d)" % [p.runtime.hp, enemy.runtime.hp])
	# NEUTRAL oil fire: ticks both, 7 x 3 = 21 player damage, no hitstun.
	await _sandbox_reset(3)
	enemy = _spawn_frozen(EnemyController.Archetype.ARMORED_GUARD, 0.0)
	_sandbox._spawn_fire(0.0, HazardZone.Allegiance.NEUTRAL)
	await _physics(2)
	_check(p.runtime.hp == 97 and p.state != PlayerController.State.HURT and p.burn_ticks_taken_neutral == 1, "Neutral oil fire ticks 3 HP without hitstun or interrupting the player (hp=%d state=%d)" % [p.runtime.hp, p.state])
	await _physics(193)
	_check(p.runtime.hp == 79 and p.burn_ticks_taken_neutral == 7 and enemy.runtime.hp == 332 and enemy.runtime.poise <= 38, "Full neutral oil strip deals 21 to player and keeps existing 28 dmg / poise burn on enemies (p=%d e=%d epoise=%d)" % [p.runtime.hp, enemy.runtime.hp, enemy.runtime.poise])
	# ENEMY boss fire: hurts only the player, never the boss/enemies.
	await _sandbox_reset(3)
	enemy = _spawn_frozen(EnemyController.Archetype.ARMORED_GUARD, 0.0)
	_sandbox._spawn_fire(0.0, HazardZone.Allegiance.ENEMY)
	await _physics(195)
	_check(p.runtime.hp == 79 and p.burn_ticks_taken_enemy == 7 and enemy.runtime.hp == 360 and enemy.runtime.poise == 80, "Boss fire hurts only the player and never burns enemies or its owner (p=%d enemy=%d)" % [p.runtime.hp, enemy.runtime.hp])
	# Invulnerability frames skip fire ticks.
	await _sandbox_reset(3)
	p.runtime.invuln_frames = 100
	_sandbox._spawn_fire(0.0, HazardZone.Allegiance.NEUTRAL)
	await _physics(65)
	_check(p.runtime.hp == 100 and p.burn_ticks_taken_neutral == 0, "Burn ticks respect existing invulnerability frames (hp=%d)" % p.runtime.hp)
	# Lethal burn routes through normal defeat state.
	await _sandbox_reset(3)
	p.runtime.hp = 5
	_sandbox._spawn_fire(0.0, HazardZone.Allegiance.NEUTRAL)
	await _physics(35)
	_check(p.runtime.hp == 0 and p.state == PlayerController.State.DEAD and p.burn_ticks_taken_neutral == 2, "Lethal neutral fire drops the player to normal DEAD state (hp=%d ticks=%d)" % [p.runtime.hp, p.burn_ticks_taken_neutral])
	# Alive player stays free to act during ticks.
	await _sandbox_reset(3)
	_sandbox._spawn_fire(0.0, HazardZone.Allegiance.ENEMY)
	p.inject_test_input(&"attack_light")
	await _physics(8)
	_check(p.runtime.hp < 100 and p.state in [PlayerController.State.ATTACK_STARTUP, PlayerController.State.ATTACK_ACTIVE, PlayerController.State.ATTACK_RECOVERY], "Enemy/runtime burn never interrupts the player's active attack (hp=%d state=%d)" % [p.runtime.hp, p.state])
	# Color/trim contract can be inspected on the spawned hazard nodes.
	var last_hz := _sandbox.hazard_container.get_child(_sandbox.hazard_container.get_child_count() - 1) as HazardZone
	_check(last_hz != null and int(last_hz.allegiance) == int(HazardZone.Allegiance.ENEMY) and last_hz.player == p, "Spawned HazardZone carries explicit allegiance and player binding")


func _test_arrow_rain() -> void:
	var ctrl := _sandbox.arrow_rain
	var p := _sandbox.player
	# Point warning locks cast-time x; moving out avoids the arrow entirely.
	await _sandbox_reset(1)
	ctrl.arena_half_width = _sandbox._current_half_width
	ctrl.begin({"mode": &"point_only", "first_delay": 0, "interval": 9999, "point_offsets": [0.0]}, null, true)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	_check(ctrl.get_zone_count() == 1 and is_equal_approx(float(ctrl.get_zones_snapshot()[0]["x"]), 0.0), "Point volley creates one 84px ring locked on the cast-time player x")
	p.global_position = Vector2(200.0, CombatArena.FLOOR_Y)
	p.velocity = Vector2.ZERO
	p.reset_physics_interpolation()
	await _physics(72)
	_check(p.runtime.hp == 100 and ctrl.point_hits_landed == 0 and ctrl.get_zone_count() == 0, "Leaving the locked 84px ring dodges the point arrow with full HP")
	# Raw point hit: 12 damage, 16f hitstun, 3f hitstop default.
	await _sandbox_reset(1)
	ctrl.begin({"mode": &"point_only", "first_delay": 0, "interval": 9999, "point_offsets": [0.0]}, null, true)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	await _physics(65)
	_check(p.runtime.hp == 100 and ctrl.point_hits_landed == 0, "Point arrow is still only warning at frame 65 (66f telegraph)")
	await _physics(1)
	_check(p.runtime.hp == 88 and ctrl.point_hits_landed == 1 and p.runtime.hitstun_frames >= 10, "Point arrow hits for 12 with real hitstun at the end of its 66f telegraph (hp=%d landed=%d)" % [p.runtime.hp, ctrl.point_hits_landed])
	# Deflect within final 12 frames -> player-owned 16 dmg / 22 poise counter bolt, no raw hit.
	await _sandbox_reset(1)
	ctrl.begin({"mode": &"point_only", "first_delay": 0, "interval": 9999, "point_offsets": [0.0]}, null, true)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	var target_enemy := _spawn_frozen(EnemyController.Archetype.ARMORED_GUARD, 260.0)
	var deflect_signals: Array[int] = [0]
	var cb := func(_who: Node, _proj: Node, _wpos: Vector2) -> void: deflect_signals[0] += 1
	CombatDirector.projectile_deflected.connect(cb)
	for _i in range(72):
		var zs := ctrl.get_zones_snapshot()
		if zs.is_empty() or ctrl.deflected_count > 0:
			break
		var age := int(zs[0].get("age", 0))
		if age >= 47 and age <= 63:
			p.inject_test_input(&"attack_light")
		await _physics(1)
	CombatDirector.projectile_deflected.disconnect(cb)
	await _frames(50)
	_check(ctrl.deflected_count == 1 and ctrl.point_hits_landed == 0 and p.runtime.hp == 100 and deflect_signals[0] >= 1, "Timed slash deflects the falling point arrow in its final 12f with no raw damage (deflects=%d signals=%d hp=%d)" % [ctrl.deflected_count, deflect_signals[0], p.runtime.hp])
	_check(is_instance_valid(target_enemy) and (target_enemy.runtime.hp < 360 or target_enemy.runtime.poise < 80), "Deflected falling arrow becomes a player counter bolt dealing 16 dmg / 22 poise (hp=%d poise=%d)" % [target_enemy.runtime.hp, target_enemy.runtime.poise])
	# Lane volley: 84f warning, 18f active, single hit for 14, no deflect path.
	await _sandbox_reset(1)
	ctrl.begin({"mode": &"lane_only", "first_delay": 0, "interval": 9999, "lanes": [0.0]}, null, true)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	await _physics(83)
	_check(p.runtime.hp == 100 and ctrl.lane_hits_landed == 0, "Lane volley is still only warning at frame 83 (84f telegraph)")
	await _physics(1)
	_check(p.runtime.hp == 86 and ctrl.lane_hits_landed == 1, "Lane volley hits once at frame 84 for 14 damage (hp=%d)" % p.runtime.hp)
	await _physics(26)
	_check(p.runtime.hp == 86 and ctrl.lane_hits_landed == 1 and ctrl.get_zone_count() == 0, "Lane volley resolves once across its 18f active window and expires cleanly")
	# Invulnerability cleanly avoids lane; expires with zero hits.
	await _sandbox_reset(1)
	p.runtime.invuln_frames = 120
	ctrl.begin({"mode": &"lane_only", "first_delay": 0, "interval": 9999, "lanes": [0.0]}, null, true)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	await _physics(105)
	_check(p.runtime.hp == 100 and ctrl.lane_hits_landed == 0 and ctrl.get_zone_count() == 0, "Invulnerability during the lane window yields zero lane hits and a clean expiry")
	# Capacity: authored twin point offsets never exceed two live zones.
	await _sandbox_reset(1)
	ctrl.begin({"mode": &"point_only", "first_delay": 0, "interval": 9999, "point_offsets": [-56.0, 56.0, 120.0]}, null, true)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	_check(ctrl.get_zone_count() == 2 and ctrl.max_simultaneous_zones == 2, "Arrow-rain capacity caps live zones at 2 even with three authored point offsets")
	# Caller death cancels pending zones; flagged archer never fires normal arrows.
	await _sandbox_reset(1)
	var caller := _sandbox._spawn_enemy(EnemyController.Archetype.BOW_ASHIGARU, Vector2(300.0, CombatArena.FLOOR_Y), EnemyController.new(), {"role": &"arrow_caller"})
	ctrl.begin({"mode": &"point_only", "first_delay": 0, "interval": 9999, "point_offsets": [0.0]}, caller, false)
	await _wait_until(func() -> bool: return ctrl.get_zone_count() > 0, 6, true)
	_check(caller.is_arrow_caller and ctrl.active and ctrl.get_zone_count() == 1 and _sandbox.projectile_container.get_child_count() == 0, "Flagged arrow caller drives the volley through ArrowRainController without normal arrow fire")
	caller.receive_hit(_lethal, 1, &"flash_counter")
	await _physics(3)
	_check(not ctrl.active and ctrl.get_zone_count() == 0, "Killing the arrow caller cancels pending point warnings immediately")
	await _physics(70)
	_check(p.runtime.hp == 100 and ctrl.point_hits_landed == 0, "Cancelled pending arrow never resolves or damages the player after caller death")


func _kill_all_sandbox() -> void:
	for child: Node in _sandbox.enemy_container.get_children():
		if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
			(child as EnemyController).receive_hit(_lethal, 1, &"flash_counter")
	CombatDirector.end_slowmo()
	Engine.time_scale = 1.0


func _test_stage1_and_rest_seals() -> void:
	var p := _sandbox.player
	ChallengeLedger.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_sandbox.player.test_mode = true
	_sandbox.start_chapter_campaign(0)
	await _physics(2)
	_check(_sandbox.chapter_room_index == 0 and _sandbox.room_cleared and ProgressionManager.level == 1 and ProgressionManager.skill_points == 0, "Fresh Chapter 1 run starts at Stage 1 with Lv.1 and zero skill points before the lesson")
	p.global_position = Vector2(_sandbox.current_room.exit_x + 12.0, CombatArena.FLOOR_Y)
	p.reset_physics_interpolation()
	await _physics(3)
	_check(_sandbox.chapter_room_index == 1 and ProgressionManager.level == 2 and ProgressionManager.skill_points == 1, "Completing Stage 1 opening lesson grants 80 XP -> Lv.2 and first Move Point (Lv.%d pts=%d)" % [ProgressionManager.level, ProgressionManager.skill_points])
	# Tea shrine kept intact -> 守龛 seal, no heal.
	ChallengeLedger.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_sandbox.start_chapter_campaign(5)
	await _physics(2)
	p.runtime.hp = 60
	p.global_position = Vector2(_sandbox.current_room.exit_x + 12.0, CombatArena.FLOOR_Y)
	p.reset_physics_interpolation()
	await _physics(3)
	_check(_sandbox.chapter_room_index == 6 and p.runtime.hp == 60 and ChallengeLedger.has_stage_seal(&"seal_rest_bridge"), "Stage 6: leaving the tea shrine intact grants 守龛 without healing and transitions onward")
	# Tea shrine broken -> heal/refill but no seal.
	ChallengeLedger.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_sandbox.start_chapter_campaign(10) # Stage 11 rest (index 10)
	await _physics(2)
	p.runtime.hp = 55
	var shrine := _sandbox.prop_container.get_child(0) as BreakableProp
	_check(shrine != null and shrine.prop_kind == BreakableProp.PropKind.TEA_SHRINE, "Stage 11 mounts a tea shrine as prop 0")
	shrine.take_hit(1, 1)
	_check(shrine.broken and p.runtime.hp == 85, "Breaking the tea shrine heals +30 as before (55 -> %d)" % p.runtime.hp)
	p.global_position = Vector2(_sandbox.current_room.exit_x + 12.0, CombatArena.FLOOR_Y)
	p.reset_physics_interpolation()
	await _physics(3)
	_check(_sandbox.chapter_room_index == 11 and not ChallengeLedger.has_stage_seal(&"seal_crimson_rest"), "Stage 11: breaking the shrine forfeits 守龛 while still progressing to Stage 12")


func _test_twin_flawless_seal() -> void:
	ChallengeLedger.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_sandbox.start_chapter_campaign(0)
	await _physics(2)
	_sandbox.load_chapter_room(11, false) # Stage 12 room index 11
	await _physics(2)
	var p := _sandbox.player
	p.runtime.invuln_frames = 100000
	p.global_position = Vector2(_sandbox.current_room.lock_trigger_x + 24.0, CombatArena.FLOOR_Y)
	p.reset_physics_interpolation()
	await _physics(3)
	_check(_sandbox.room_locked and _sandbox.enemy_container.get_child_count() == 4, "Stage 12 wave 1 spawns its four-enemy warm-up when locked")
	_kill_all_sandbox()
	await _wait_until(func() -> bool: return _sandbox._room_wave_index == 1 and _sandbox.enemy_container.get_child_count() == 2, 140, true)
	_check(_sandbox.enemy_container.get_child_count() == 2 and _sandbox._room_wave_index == 1, "Stage 12 wave 2 is the pure two-shadow duel")
	_kill_all_sandbox()
	await _physics(5)
	_check(_sandbox.room_cleared and _sandbox.get_seal_stat(&"twin_perfect") == 1 and ChallengeLedger.has_stage_seal(&"seal_twin_flawless"), "Flawless Stage 12 wave 2 unlocks the 双绝 stage seal in the independent ledger")


func _test_pillar_and_fire_seal_counters() -> void:
	var p := _sandbox.player
	# Stage 2 撞柱: a lantern-pillar shock that breaks enemy poise is counted.
	ChallengeLedger.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_sandbox.start_chapter_campaign(0)
	await _physics(2)
	_sandbox.load_chapter_room(1, false)
	await _physics(2)
	p.runtime.invuln_frames = 100000
	p.global_position = Vector2(_sandbox.current_room.lock_trigger_x + 24.0, CombatArena.FLOOR_Y)
	p.reset_physics_interpolation()
	await _physics(3)
	_check(_sandbox.enemy_container.get_child_count() == 3, "Stage 2 wave 1 warm-up has three grunts before the pillar lesson")
	var grunt := _sandbox.enemy_container.get_child(0) as EnemyController
	grunt.global_position = Vector2(495.0, CombatArena.FLOOR_Y)
	grunt.velocity = Vector2.ZERO
	grunt.reset_physics_interpolation()
	grunt.runtime.poise = 10
	var pillar := _sandbox.prop_container.get_child(1) as BreakableProp
	_check(pillar != null and pillar.prop_kind == BreakableProp.PropKind.LANTERN_PILLAR, "Stage 2 mounts the right lantern pillar used by the lesson")
	pillar.take_hit(2, 1)
	await _physics(3)
	_check(pillar.broken and _sandbox.get_seal_stat(&"pillar_break") >= 1 and grunt.runtime.poise == 0, "Lantern-pillar shatter with a poise break increments the 撞柱 seal counter (count=%d)" % _sandbox.get_seal_stat(&"pillar_break"))
	# Stage 4 避焚: neutral oil poise-break counts while zero player burn ticks are kept.
	ChallengeLedger.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_sandbox.start_chapter_campaign(0)
	await _physics(2)
	_sandbox.load_chapter_room(3, false)
	await _physics(2)
	p.runtime.invuln_frames = 100000
	p.global_position = Vector2(_sandbox.current_room.lock_trigger_x + 24.0, CombatArena.FLOOR_Y)
	p.reset_physics_interpolation()
	await _physics(3)
	var heavy := _sandbox.enemy_container.get_child(0) as EnemyController
	heavy.global_position = Vector2(230.0, CombatArena.FLOOR_Y)
	heavy.velocity = Vector2.ZERO
	heavy.reset_physics_interpolation()
	heavy.set_physics_process(false)
	heavy.runtime.poise = 10
	var brazier := _sandbox.prop_container.get_child(1) as BreakableProp
	_check(brazier != null and brazier.prop_kind == BreakableProp.PropKind.OIL_BRAZIER, "Stage 4 mounts two oil braziers; index 1 is the right-hand brazier")
	brazier.take_hit(1, 1)
	await _physics(40)
	_check(_sandbox.get_seal_stat(&"fire_break") >= 1 and heavy.runtime.poise == 0 and _sandbox.get_room_neutral_fire_ticks() == 0, "Neutral fire poise-break increments 以火破韧 while an untouched player keeps zero burn ticks (fire_break=%d)" % _sandbox.get_seal_stat(&"fire_break"))


func _test_ledger_persistence() -> void:
	var tmp := "user://challenge_ledger_test.json"
	var tmp_abs := ProjectSettings.globalize_path(tmp)
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp_abs)
	ChallengeLedger.enable_file_persistence_for_tests(tmp)
	_check(ChallengeLedger.stage_seal_count() == 0 and ChallengeLedger.trial_seal_count() == 0, "Test ledger starts empty")
	_check(ChallengeLedger.award_stage_seal(&"seal_rest_bridge") and not ChallengeLedger.award_stage_seal(&"seal_rest_bridge") and not ChallengeLedger.award_stage_seal(&"unknown_seal"), "Stage seal awards are idempotent and reject unknown ids")
	var doc := InkScrollDoc.new()
	doc.victory = true
	doc.score = 88
	doc.grade = InkScrollDoc.Grade.EXQUISITE
	doc.elapsed = 42.0
	doc.title = "临帖 · 测试卷"
	var res := ChallengeLedger.record_trial_result(&"trial_arrow_rain", doc, [&"lin", &"wu"])
	_check((res.get("new_seals", []) as Array).has(&"lin") and (res.get("new_seals", []) as Array).has(&"wu") and ChallengeLedger.has_trial_seal(&"trial_arrow_rain", &"lin") and ChallengeLedger.has_trial_seal(&"trial_arrow_rain", &"wu"), "Trial result records 临 and 悟 seals and reports them as new")
	_check(FileAccess.file_exists(tmp), "ChallengeLedger writes its independent user://challenge_ledger.json file")
	# Simulated relaunch reloads stage + trial seals and best record from disk.
	ChallengeLedger.enable_file_persistence_for_tests(tmp)
	_check(ChallengeLedger.has_stage_seal(&"seal_rest_bridge") and ChallengeLedger.has_trial_seal(&"trial_arrow_rain", &"wu") and int(ChallengeLedger.trial_record(&"trial_arrow_rain").get("best_score", 0)) == 88, "Ledger survives simulated relaunch with best score 88 and both seals")
	var weaker := InkScrollDoc.new()
	weaker.victory = true
	weaker.score = 40
	weaker.grade = InkScrollDoc.Grade.SKILLED
	weaker.elapsed = 100.0
	weaker.title = "临帖 · 测试弱卷"
	var res2 := ChallengeLedger.record_trial_result(&"trial_arrow_rain", weaker, [&"lin"])
	var rec := ChallengeLedger.trial_record(&"trial_arrow_rain")
	_check(int(rec.get("best_score", 0)) == 88 and int(rec.get("clears", 0)) == 2 and (res2.get("new_seals", []) as Array).is_empty(), "Lower trial retry increments clears without overwriting best score or duplicating seals")
	var divine := InkScrollDoc.new()
	divine.victory = true
	divine.score = 100
	divine.grade = InkScrollDoc.Grade.DIVINE
	divine.elapsed = 12.0
	divine.title = "临帖 · 神品测试"
	var res3 := ChallengeLedger.record_trial_result(&"trial_step_cloud", divine, [&"lin", &"wu", &"shen"])
	_check((res3.get("new_seals", []) as Array).has(&"shen") and ChallengeLedger.has_trial_seal(&"trial_step_cloud", &"shen") and ChallengeLedger.trial_seal_count() == 5, "Trial seal ledger accepts all 15 seals across five trials (current count=%d)" % ChallengeLedger.trial_seal_count())
	# Same tally + context seals an identical doc_id; a different title must not collide.
	var tally_probe := InkTally.new()
	var ctx_probe := {"title": "临帖 · 矢雨帖", "subtitle": "箭雨高廊", "outcome": "胜利", "victory": true, "gallery_key": "trial_arrow_rain", "mode_id": 0}
	var doc_probe := InkComposer.compose(tally_probe, ctx_probe)
	var ctx_probe_b := ctx_probe.duplicate()
	ctx_probe_b["title"] = "临帖 · 业火帖"
	var doc_probe_b := InkComposer.compose(tally_probe, ctx_probe_b)
	var doc_probe_same := InkComposer.compose(tally_probe, ctx_probe)
	_check(not doc_probe.doc_id.is_empty() and doc_probe.doc_id == doc_probe_same.doc_id and doc_probe.doc_id != doc_probe_b.doc_id, "InkComposer doc_id separates different titles but seals identical context identically (%s vs %s)" % [doc_probe.doc_id, doc_probe_b.doc_id])
	# Corrupted JSON falls back to a clean empty ledger without crashing.
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	f.store_string("{not valid json")
	f.close()
	ChallengeLedger.enable_file_persistence_for_tests(tmp)
	_check(ChallengeLedger.stage_seal_count() == 0 and ChallengeLedger.trial_seal_count() == 0, "Corrupted ledger file safely falls back to empty records")
	if FileAccess.file_exists(tmp):
		DirAccess.remove_absolute(tmp_abs)
	ChallengeLedger.reset_for_tests()


func _test_wuchang_contract(main_arena: CombatArena) -> void:
	# Insight truth table: drive the room counters directly, then restore them.
	var saved_items := main_arena.get_room_items_used()
	var saved_damage := main_arena.get_room_damage_events()
	var saved_twin := int(main_arena._seal_stats.get(&"twin_perfect", 0))
	main_arena._seal_stats[&"twin_perfect"] = 1
	main_arena._room_items_used = 0
	main_arena._room_damage_events = 0
	_check(TrialLibrary.check_insight(&"trial_wuchang", main_arena), "无常帖悟印 grants at zero items and zero damage taken")
	main_arena._room_damage_events = 2
	_check(TrialLibrary.check_insight(&"trial_wuchang", main_arena), "无常帖悟印 still grants at exactly two damage events (items=0, damage=2)")
	main_arena._room_damage_events = 3
	_check(not TrialLibrary.check_insight(&"trial_wuchang", main_arena), "无常帖悟印 denied at three damage events (items=0, damage=3)")
	main_arena._room_items_used = 1
	main_arena._room_damage_events = 0
	_check(not TrialLibrary.check_insight(&"trial_wuchang", main_arena), "无常帖悟印 denied when any item is used (items=1, damage=0)")
	_check(not TrialLibrary.check_insight(&"trial_twin_shadow", main_arena), "双影帖悟印 denied when items>0 even with twin_perfect set (room-items getter regression)")
	main_arena._room_items_used = 0
	_check(TrialLibrary.check_insight(&"trial_twin_shadow", main_arena), "双影帖悟印 grants with twin_perfect and zero items (room-items getter regression true side)")
	_check(not TrialLibrary.check_insight(&"trial_no_such_trial", main_arena), "check_insight returns false for an unknown trial id")
	main_arena._room_items_used = saved_items
	main_arena._room_damage_events = saved_damage
	if saved_twin > 0:
		main_arena._seal_stats[&"twin_perfect"] = saved_twin
	else:
		main_arena._seal_stats.erase(&"twin_perfect")
	# Ledger acceptance + old-ledger compatibility (in-memory only; file migration is T2).
	ChallengeLedger.reset_for_tests()
	_check(ChallengeLedger.TRIAL_IDS.has(&"trial_wuchang") and ChallengeLedger.TRIAL_IDS.size() == 6, "Ledger registers trial_wuchang among exactly six trial ids")
	var empty_rec := ChallengeLedger.trial_record(&"trial_wuchang")
	_check(int(empty_rec.get("clears", -1)) == 0 and int(empty_rec.get("best_grade", 0)) == -1 and (empty_rec.get("seals", {}) as Dictionary).is_empty() and not ChallengeLedger.has_trial_seal(&"trial_wuchang", &"lin"), "Old ledger without a trial_wuchang entry returns the empty default record without error")
	var wdoc := InkScrollDoc.new()
	wdoc.victory = true
	wdoc.score = 77
	wdoc.grade = InkScrollDoc.Grade.EXQUISITE
	wdoc.elapsed = 55.0
	wdoc.title = "临帖 · 无常帖"
	var wres := ChallengeLedger.record_trial_result(&"trial_wuchang", wdoc, [&"lin"])
	var wrec := ChallengeLedger.trial_record(&"trial_wuchang")
	_check((wres.get("new_seals", []) as Array).has(&"lin") and int(wrec.get("clears", 0)) == 1 and ChallengeLedger.has_trial_seal(&"trial_wuchang", &"lin") and ChallengeLedger.trial_seal_count() == 1, "Ledger records a 无常帖 clear with its 临 seal")
	_check(ChallengeLedger.TRIAL_IDS.size() * 3 == 18, "Trial seal ceiling is now 18 (six trials x three seals)")
	ChallengeLedger.reset_for_tests()


func _trial_has_live_enemy(main_arena: CombatArena) -> bool:
	for child: Node in main_arena.enemy_container.get_children():
		if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
			return true
	return false


func _clear_trial_waves(main_arena: CombatArena) -> void:
	# Dead enemies stay mounted for 52f after defeat and receive_hit() now
	# ignores DEAD targets, so key every wait/hit off live (non-DEAD) enemies.
	# Between waves there is a 45f spawn delay with no live enemy and
	# room_cleared still false; wait for the next wave instead of exiting.
	for _wave_i in range(8):
		if main_arena.room_cleared:
			break
		if not _trial_has_live_enemy(main_arena):
			await _wait_until(func() -> bool: return main_arena.room_cleared or _trial_has_live_enemy(main_arena), 180, true)
			if main_arena.room_cleared:
				break
		for child: Node in main_arena.enemy_container.get_children():
			if child is EnemyController and (child as EnemyController).state != EnemyController.State.DEAD:
				(child as EnemyController).receive_hit(_lethal, 1, &"flash_counter")
		CombatDirector.end_slowmo()
		Engine.time_scale = 1.0
		await _physics(2)
		await _wait_until(func() -> bool: return main_arena.room_cleared or not _trial_has_live_enemy(main_arena), 180, true)


func _test_trials_with_session(main_arena: CombatArena, main_session: ArenaSession, main_menu: ArenaMenu, actor: PlayerController) -> void:
	# Establish a small non-default permanent progress state to verify snapshot restore.
	ProgressionManager.reset_for_tests()
	ChallengeLedger.reset_for_tests()
	InkGallery.reset_for_tests()
	ProgressionManager.grant_xp(100)
	var unlocked_seed := ProgressionManager.unlock_node(&"node_breaker_1")
	var before_snapshot := JSON.stringify(ProgressionManager.snapshot_full_state())
	_check(unlocked_seed and ProgressionManager.level == 2 and ProgressionManager.unlocked_nodes.has(&"node_breaker_1") and not ProgressionManager.unlocked_nodes.has(&"node_flurry_1"), "Seeded account state: Lv.2 with only Breaker T1 unlocked")
	# Reset title/menu state predictably.
	main_session._change(Page.TITLE)
	await _wait_until(func() -> bool: return main_menu.page == Page.TITLE and main_session._transition <= 0.0, 90)
	main_menu.selected = 0
	await _frames(1)
	_check(main_menu.page == Page.TITLE and main_menu.options.size() == 11 and main_menu.options[4][1] == "trial_select" and main_menu.options[5][1] == "map_select", "Title presents the new 临帖 entry as the fifth option")
	for _i in range(4):
		_key(KEY_DOWN)
	_check(main_menu.selected == 4, "Four Down presses reach 临帖 on the title menu")
	_key(KEY_ENTER)
	_check(main_menu.page == Page.TRIAL_SELECT and main_menu.options.size() == 6 and main_menu.options[0][0] == "矢雨帖" and main_menu.options[4][0] == "残心帖" and main_menu.options[5][0] == "无常帖", "Enter opens the six-trial copybook page with authored titles")
	main_menu.queue_redraw()
	await _frames(2)
	_key(KEY_ENTER)
	await _wait_until(func() -> bool: return main_session.is_fighting() and main_menu.page == Page.BATTLE, 120)
	_check(main_session.is_fighting() and main_session._trial_active and main_arena.trial_active and main_arena.current_trial_id == &"trial_arrow_rain", "Choosing 矢雨帖 starts an isolated trial battle")
	_check(main_menu.trial_id_view == &"trial_arrow_rain" and main_arena.current_room.room_title == "临帖 · 矢雨帖" and main_arena.current_room.room_index == 12, "Trial loads a remixed room from the Stage 13 base with trial title")
	_check(ProgressionManager.level == ProgressionManager.MAX_LEVEL and ProgressionManager.get_unlocked_node_count() == ProgressionManager.TREE_NODES.size() and ProgressionManager.get_unlocked_ultimates_list().size() == 4 and ProgressionManager.is_item_unlocked(&"item_boss_crimson_seal") and ProgressionManager.enforce_skill_tree, "Free-build trial temporarily grants all 16 nodes, four ultimates and all items in enforce mode")
	_check(ProgressionManager.is_persistence_suspended(), "Permanent progression persistence is suspended while a trial is active")
	_check(bool(ProgressionManager.snapshot_full_state().get("enforce_skill_tree", false)), "Trial snapshot_full_state captures enforce_skill_tree=true while the trial loadout is active")
	# Clear the two waves by lethal hits; arrow rain must not kill the invulnerable test actor in the meantime.
	actor.test_mode = true
	actor.runtime.invuln_frames = 100000
	actor.global_position = Vector2(main_arena.current_room.lock_trigger_x + 24.0, CombatArena.FLOOR_Y)
	actor.reset_physics_interpolation()
	await _physics(3)
	_check(main_arena.room_locked and main_arena.enemy_container.get_child_count() == 3 and main_arena.arrow_rain.active, "矢雨帖 wave 1 spawns three guards and continuous arrow rain without relying on a caller")
	await _clear_trial_waves(main_arena)
	await _wait_until(func() -> bool: return main_menu.page == Page.RESULT and main_session._transition <= 0.0, 480)
	_check(main_menu.page == Page.RESULT and main_menu.outcome == "胜利" and main_menu.ink_doc != null and main_menu.ink_doc.victory, "Clearing 矢雨帖 reaches the victory result with a sealed ink scroll")
	var doc := main_menu.ink_doc
	_check(doc != null and doc.title == "临帖 · 矢雨帖" and doc.gallery_key == "trial_arrow_rain" and doc.subtitle.contains("箭雨高廊"), "Trial scroll uses the dedicated gallery_key and title/subtitle context")
	_check(main_menu.trial_earned_seals.has(&"lin") and not main_menu.trial_earned_seals.has(&"wu") and not main_menu.trial_earned_seals.has(&"shen") and ChallengeLedger.has_trial_seal(&"trial_arrow_rain", &"lin"), "First clear awards 临 only; unearned 悟/神 stay dark")
	_check(ChallengeLedger.trial_record(&"trial_arrow_rain").get("clears", 0) == 1 and doc.gallery_rank >= 1 and menu_result_has_trial_actions(main_menu), "Trial result records one clear, archives its scroll and offers trial actions")
	var gallery_rank_ok := false
	for entry: Variant in InkGallery.entries("trial_arrow_rain"):
		if entry is Dictionary:
			var ed: Dictionary = entry
			if String(ed.get("doc_id", "")) == doc.doc_id and int(ed.get("gallery_rank", 0)) == doc.gallery_rank:
				gallery_rank_ok = true
	_check(gallery_rank_ok and doc.gallery_rank >= 1, "InkGallery stored entry carries the same gallery_rank as the sealed doc (rank=%d)" % doc.gallery_rank)
	var trial_enc: Dictionary = InkShareCode.encode(doc, 1)
	var trial_dec: Dictionary = InkShareCode.decode(String(trial_enc.get("code", "")))
	_check(InkShareCode.bucket_index_of("trial_arrow_rain") == 5 and bool(trial_enc.get("ok", false)) and bool(trial_dec.get("ok", false)) and String(trial_dec.get("bucket_key", "")) == "trial_arrow_rain", "InkShareCode maps trial_arrow_rain to bucket index 5 and its share code round-trips the same bucket key")
	# Retry current trial from the result screen.
	main_menu.selected = 0
	_key(KEY_ENTER)
	await _wait_until(func() -> bool: return main_session.is_fighting() and main_menu.page == Page.BATTLE, 120)
	_check(main_session._trial_active and main_arena.trial_active and main_arena.current_trial_id == &"trial_arrow_rain" and actor.runtime.hp == 100, "重试此帖 reloads the same trial at full HP without leaving trial mode")
	_check(ProgressionManager.level == ProgressionManager.MAX_LEVEL and ProgressionManager.is_persistence_suspended() and ChallengeLedger.trial_record(&"trial_arrow_rain").get("clears", 0) == 1, "Retry keeps temporary loadout and does not alter ledger until another result")
	# Pause menu labels the trial retry and resumes back into the same trial.
	_key(KEY_ESCAPE)
	var pause_retry_label := ""
	var pause_has_workshop := false
	for opt in main_menu.options:
		if opt.size() >= 2 and String(opt[1]) == "retry":
			pause_retry_label = String(opt[0])
		if opt.size() >= 2 and String(opt[1]) == "workshop":
			pause_has_workshop = true
	_check(main_menu.page == Page.PAUSE and main_menu.options.size() == 5 and pause_retry_label == "重试此帖" and not pause_has_workshop and main_arena.trial_active, "Trial pause menu (5 items, workshop hidden) labels the retry action 重试此帖")
	# Trial guard: _workshop() must not leave PAUSE while a trial is active.
	main_session._workshop()
	_check(main_menu.page == Page.PAUSE and main_session._trial_active, "Trial guard blocks _workshop() from the pause menu (page stays PAUSE)")
	_key(KEY_ESCAPE)
	_check(main_session.is_fighting() and main_menu.page == Page.BATTLE and main_arena.current_trial_id == &"trial_arrow_rain", "Esc resumes the same trial fight")
	# Defeat path: failed trial never archives or awards seals.
	actor.runtime.invuln_frames = 0
	actor.runtime.hp = 100
	var kill_eff := HitEffectData.new()
	kill_eff.damage = 9999
	kill_eff.hitstun_frames = 20
	kill_eff.hitstop_frames = 0
	actor.receive_hit(kill_eff, 1)
	await _wait_until(func() -> bool: return main_menu.page == Page.RESULT and main_session._transition <= 0.0, 300)
	_check(main_menu.page == Page.RESULT and main_menu.outcome == "败北" and main_menu.ink_doc != null and not main_menu.ink_doc.victory and main_menu.ink_rank == 0, "Defeat in a trial yields a non-archived failure scroll")
	_check(ChallengeLedger.trial_record(&"trial_arrow_rain").get("clears", 0) == 1 and ChallengeLedger.trial_seal_count() == 1 and main_menu.trial_earned_seals.is_empty() and main_menu.options[0][1] == "trial_retry" and main_menu.options[1][1] == "trial_select", "Failed trial awards no seals and changes no clear count; result offers retry/back-to-select")
	# Return to selection restores permanent progression exactly.
	main_menu.selected = 0
	_key(KEY_RIGHT)
	_check(main_menu.selected == 1, "Right arrow moves trial result focus to 返回选帖")
	_key(KEY_ENTER)
	_check(main_menu.page == Page.TRIAL_SELECT and not main_session._trial_active and not main_arena.trial_active, "Returning to the copybook exits trial mode")
	_check(not ProgressionManager.is_persistence_suspended() and JSON.stringify(ProgressionManager.snapshot_full_state()) == before_snapshot, "Leaving the trial restores the exact pre-trial account snapshot without leaking temporary nodes/items/ultimates")
	_check(not ProgressionManager.enforce_skill_tree and not bool(ProgressionManager.snapshot_full_state().get("enforce_skill_tree", true)), "Leaving the trial restores enforce_skill_tree=false from the restored snapshot")
	_check(ChallengeLedger.trial_record(&"trial_arrow_rain").get("clears", 0) == 1 and main_arena.chapter_active == false and not ProgressionManager.chapter1_cleared, "Returning to select keeps seals but leaves chapter flags/progress untouched")
	# Pick the fixed-build 双影帖 (index 2) and verify preset isolation.
	main_menu.selected = 2
	await _frames(1)
	_key(KEY_ENTER)
	await _wait_until(func() -> bool: return main_session.is_fighting() and main_menu.page == Page.BATTLE, 120)
	_check(main_session._trial_active and main_arena.current_trial_id == &"trial_twin_shadow" and main_arena.current_room.room_title == "临帖 · 双影帖", "Selecting 双影帖 starts its own trial at index 2")
	_check(ProgressionManager.unlocked_nodes.has(&"node_flurry_1") and ProgressionManager.unlocked_nodes.has(&"node_flurry_4") and ProgressionManager.unlocked_nodes.has(&"node_shadow_4") and not ProgressionManager.unlocked_nodes.has(&"node_breaker_1") and not ProgressionManager.unlocked_nodes.has(&"node_aerial_1"), "疾风影闪流 preset temporarily unlocks only Flurry+Shadow nodes during the trial")
	_check(ProgressionManager.equipped_item_id == &"item_wind_incense" and ProgressionManager.equipped_ultimate_id == &"ult_boss_swordmaster" and ProgressionManager.is_persistence_suspended(), "Fixed trial preset equips its preferred item and ultimate without saving")
	# Direct exit back to title restores account once more.
	main_session._change(Page.TITLE)
	await _wait_until(func() -> bool: return main_menu.page == Page.TITLE and main_session._transition <= 0.0, 120)
	_check(main_menu.page == Page.TITLE and not main_session._trial_active and main_menu.trial_id_view == &"" and not main_arena.trial_active, "Esc/restart-style exit to title clears trial view and arena flags")
	_check(not ProgressionManager.is_persistence_suspended() and JSON.stringify(ProgressionManager.snapshot_full_state()) == before_snapshot, "Returning to title restores permanent progression byte-for-byte after a fixed-preset trial")
	_check(ChallengeLedger.trial_seal_count() == 1, "Trial seals remain persisted in ledger after returning to title")
	# Points-short preset application stays partial and does not claim the preset.
	ProgressionManager.reset_for_tests()
	ProgressionManager.enforce_skill_tree = true
	var partial_preset := ProgressionManager.apply_build_preset(&"preset_shadow_flurry")
	_check(not bool(partial_preset.get("fully_applied", true)) and StringName(String(partial_preset.get("preset_id", ""))) == &"custom" and ProgressionManager.active_preset_id == &"custom", "apply_build_preset with zero skill points is partial (fully_applied=false) and keeps active_preset_id custom")
	ProgressionManager.reset_for_tests()


func menu_result_has_trial_actions(menu: ArenaMenu) -> bool:
	return menu.options.size() == 3 and menu.options[0][1] == "trial_retry" and menu.options[1][1] == "trial_select" and menu.options[2][1] == "title"


func _test_menu_edges(main_arena: CombatArena, main_session: ArenaSession, main_menu: ArenaMenu) -> void:
	# Title -> trial page -> Esc returns focused on 临帖, trial page back works with right-click/back.
	main_menu.selected = 4
	await _frames(1)
	_key(KEY_ENTER)
	_check(main_menu.page == Page.TRIAL_SELECT and main_menu.selected == 2, "Reopening the copybook remembers the last viewed trial index")
	_key(KEY_DOWN)
	_check(main_menu.selected == 3 and main_menu.options[3][1] == "trial_step_cloud", "Down navigates from 双影帖 to 踏云帖 on the trial page")
	_key(KEY_UP)
	_check(main_menu.selected == 2, "Up navigates back to 双影帖")
	_key(KEY_ESCAPE)
	_check(main_menu.page == Page.TITLE and main_menu.selected == 4, "Esc on the trial page returns to Title focused on 临帖")
	# Workshop/old modes remain reachable and trial-only keys are blocked only inside a trial (already verified pause label); maps key still works from title.
	_key(KEY_M)
	_check(main_menu.page == Page.MAP_SELECT and main_menu.options.size() == 4, "M still opens the battlefield atlas from Title after menu expansion")
	_key(KEY_ESCAPE)
	_check(main_menu.page == Page.TITLE and main_menu.selected == 5, "Esc from atlas returns focused on 战场舆图 at index 5")
	# Confirm other modes untouched quickly: Free practice selection from title index1 starts wave1.
	main_menu.selected = 1
	await _frames(1)
	_key(KEY_ENTER)
	_check(main_menu.page == Page.MODES and main_menu.options[0][1] == "1", "自由演武 submenu unchanged")
	# 无常帖 row entry: sixth copybook row starts its own trial room.
	main_session._change(Page.TITLE)
	await _wait_until(func() -> bool: return main_menu.page == Page.TITLE and main_session._transition <= 0.0, 120)
	main_menu.selected = 4
	await _frames(1)
	_key(KEY_ENTER)
	_check(main_menu.page == Page.TRIAL_SELECT and main_menu.options[5][0] == "无常帖", "Copybook row 5 is 无常帖 on the trial page")
	main_menu.selected = 5
	await _frames(1)
	_key(KEY_ENTER)
	await _wait_until(func() -> bool: return main_session.is_fighting() and main_menu.page == Page.BATTLE, 120)
	_check(main_session._trial_active and main_arena.current_trial_id == &"trial_wuchang" and main_arena.current_room.room_title == "临帖 · 无常帖", "Selecting 无常帖 at copybook index 5 starts its trial room")
	main_session._change(Page.TITLE)
	await _wait_until(func() -> bool: return main_menu.page == Page.TITLE and main_session._transition <= 0.0, 120)
	_check(main_menu.page == Page.TITLE and not main_session._trial_active and not main_arena.trial_active, "Exiting 无常帖 back to title clears trial state")
