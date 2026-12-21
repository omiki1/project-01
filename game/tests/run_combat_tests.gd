extends Node

var _failures: Array[String] = []
var _arena: CombatArena
var _player: PlayerController


func _ready() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		print("[FAIL] ", msg)
		_failures.append(msg)


func _step_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _run_all() -> void:
	var scene: PackedScene = ResourceLoader.load("res://scenes/combat_arena/CombatArena.tscn")
	_assert(scene != null, "CombatArena.tscn loads cleanly")
	if scene == null:
		get_tree().quit(1)
		return

	_arena = scene.instantiate() as CombatArena
	get_tree().root.add_child(_arena)
	await get_tree().physics_frame

	_player = _arena.player
	_player.test_mode = true

	# T1: All 13 .tres moves & combo graph routes load from disk
	var loaded_moves := MoveLibrary.load_or_build_moves()
	_assert(loaded_moves.size() == 13, "MoveLibrary loads all 13 canonical moves from .tres")
	var graph := MoveLibrary.load_or_build_combo_graph()
	_assert(graph.find_next_move(&"ground_x1", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_launcher_xy", "ComboGraph maps ground_x1 + Y -> ground_launcher_xy")
	_assert(graph.find_next_move(&"ground_x2", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_breaker_xxy", "ComboGraph maps ground_x2 + Y -> ground_breaker_xxy")
	_assert(graph.find_next_move(&"air_x2", &"attack_heavy", false, Vector2i.ZERO, 1, true, false) == &"air_slam_y", "ComboGraph maps air_x2 + Y -> air_slam_y")

	# Prepare close-range TrainingDummy for T2-T4
	_arena.spawn_wave(1)
	await _step_frames(2)
	var dummy := _arena.enemy_container.get_child(0) as EnemyController
	dummy.global_position = Vector2(_player.global_position.x + 68.0, CombatArena.FLOOR_Y)
	dummy.reset_physics_interpolation()
	await _step_frames(3)

	# T2: Single-hit deduplication across multi-frame active hitbox (AC-05)
	CombatDirector.reset_arena_state()
	var hp_before := dummy.runtime.hp
	_player.inject_test_input(&"attack_light")
	await _step_frames(12)
	_assert(CombatDirector.combo_count == 1, "AC-05: multi-frame ground_x1 registers strictly 1 hit (got %d)" % CombatDirector.combo_count)
	_assert(hp_before - dummy.runtime.hp == 10, "AC-05: dummy damage matches ground_x1 single hit (delta=%d)" % (hp_before - dummy.runtime.hp))

	# T3 & T4: Full UNASSISTED real-physics combo X -> Y -> A -> Air X1 -> Air X2 -> Air Slam Y!
	await _step_frames(16)
	dummy.global_position = Vector2(_player.global_position.x + 60.0, CombatArena.FLOOR_Y)
	dummy.reset_physics_interpolation()
	CombatDirector.reset_arena_state()

	_player.inject_test_input(&"attack_light")
	await _step_frames(5)
	_player.inject_test_input(&"attack_heavy")
	var launcher_started := false
	var hitstop_seen := false
	var jump_buffered_during_hitstop := false
	var jump_canceled := false
	var dummy_launched := false
	var peak_dummy_height_px := 0.0

	for _f in range(36):
		if _player.current_move != null and _player.current_move.move_id == &"ground_launcher_xy":
			launcher_started = true
		if launcher_started and _player.runtime.hitstop_frames >= 4 and not jump_buffered_during_hitstop:
			hitstop_seen = true
			_player.inject_test_input(&"jump")
			jump_buffered_during_hitstop = true
		await _step_frames(1)
		if dummy.state == EnemyController.State.LAUNCHED:
			dummy_launched = true
		peak_dummy_height_px = maxf(peak_dummy_height_px, CombatArena.FLOOR_Y - dummy.global_position.y)
		if jump_buffered_during_hitstop and _player.state == PlayerController.State.JUMP_RISE:
			jump_canceled = true
			break

	_assert(launcher_started, "AC-02: X -> Y enters ground_launcher_xy")
	_assert(dummy_launched, "AC-02: ground_launcher_xy launches TrainingDummy into LAUNCHED state")
	_assert(hitstop_seen and jump_canceled, "AC-04: Jump (A) buffered during launcher hitstop executes JumpCancel on unfreeze")

	# Real unassisted aerial chain right after jump cancel!
	await _step_frames(8)
	_player.inject_test_input(&"attack_light") # Air X1
	await _step_frames(7)
	var air_x1_hit := _player.current_move != null and _player.current_move.move_id == &"air_x1"
	_player.inject_test_input(&"attack_light") # Air X2
	await _step_frames(7)
	var air_x2_started := _player.current_move != null and _player.current_move.move_id == &"air_x2"
	_player.inject_test_input(&"attack_heavy") # Air Slam Y!

	var slam_started := false
	var slammed_fall_seen := false
	var bounce_seen := false
	var knockdown_seen := false
	for _f in range(95):
		await _step_frames(1)
		if _player.current_move != null and _player.current_move.move_id == &"air_slam_y":
			slam_started = true
		if dummy.state == EnemyController.State.SLAMMED_FALL:
			slammed_fall_seen = true
		if dummy.state == EnemyController.State.GROUND_BOUNCE:
			bounce_seen = true
		if dummy.state == EnemyController.State.KNOCKDOWN:
			knockdown_seen = true
		peak_dummy_height_px = maxf(peak_dummy_height_px, CombatArena.FLOOR_Y - dummy.global_position.y)

	_assert(air_x1_hit and air_x2_started and slam_started, "AC-02: Aerial chain routes Air X1 -> Air X2 -> air_slam_y")
	_assert(
		slammed_fall_seen and bounce_seen and knockdown_seen,
		"AC-02: unassisted air_slam_y triggers SLAMMED_FALL(%s) -> 1x GROUND_BOUNCE(%s) -> KNOCKDOWN(%s) (peak_h=%.1fpx / %.2fm, combo=%d)" % [
			str(slammed_fall_seen), str(bounce_seen), str(knockdown_seen),
			peak_dummy_height_px, peak_dummy_height_px / 64.0, CombatDirector.combo_count
		]
	)

	# T5: Anti-infinite juggle gravity decay table (AC-03)
	var st := CombatantRuntimeState.new()
	st.juggle_points = 5
	_assert(is_equal_approx(st.juggle_gravity_scale(), 2.20) and is_equal_approx(st.juggle_lift_scale(), 0.0), "AC-03: juggle_points>=5 enforces 2.20x gravity and 0.0 lift")

	# T6: ArmoredGuard super-armor resists X->Y until poise breaks (AC-06)
	_arena.reset_arena()
	_arena.spawn_wave(3)
	await _step_frames(2)
	var guard := _arena.enemy_container.get_child(0) as EnemyController
	guard.global_position = Vector2(_player.global_position.x + 64.0, CombatArena.FLOOR_Y)
	guard.reset_physics_interpolation()
	await _step_frames(3)
	_player.inject_test_input(&"attack_light")
	await _step_frames(5)
	_player.inject_test_input(&"attack_heavy")
	await _step_frames(22)
	_assert(guard.runtime.poise > 0 and guard.state != EnemyController.State.LAUNCHED, "AC-06: ArmoredGuard with poise=%d resists direct X->Y launch" % guard.runtime.poise)

	guard.runtime.poise = 10
	guard.global_position = Vector2(_player.global_position.x + 64.0, CombatArena.FLOOR_Y)
	guard.reset_physics_interpolation()
	await _step_frames(15)
	_player.inject_test_input(&"attack_light")
	await _step_frames(5)
	_player.inject_test_input(&"attack_heavy")
	var guard_launched_after_break := false
	for _f in range(25):
		await _step_frames(1)
		if guard.state == EnemyController.State.LAUNCHED:
			guard_launched_after_break = true
			break
	_assert(guard.runtime.poise == 0 and guard_launched_after_break, "AC-06: ArmoredGuard launches cleanly via X->Y once poise breaks to 0")

	# T7: StrikerGrunt keeps closing distance toward airborne player landing X (AC-07)
	_arena.reset_arena()
	_arena.spawn_wave(2)
	await _step_frames(2)
	var grunt := _arena.enemy_container.get_child(0) as EnemyController
	grunt.global_position = Vector2(_player.global_position.x + 280.0, CombatArena.FLOOR_Y)
	grunt.reset_physics_interpolation()
	var start_dist := absf(grunt.global_position.x - _player.global_position.x)
	_player.inject_test_input(&"jump")
	await _step_frames(20)
	var end_dist := absf(grunt.global_position.x - _player.global_position.x)
	_assert(end_dist < start_dist - 40.0, "AC-07: StrikerGrunt closes horizontal landing gap while player is airborne (%.1f -> %.1f)" % [start_dist, end_dist])

	# T8: Air-Slam AoE shockwave splash staggers nearby bystander grunt
	_arena.reset_arena()
	_arena.start_combat_gauntlet()
	await _step_frames(2)
	_assert(_arena.enemy_container.get_child_count() == 2, "Gauntlet Wave 1 spawns 2 StrikerGrunts")
	var g0 := _arena.enemy_container.get_child(0) as EnemyController
	var g1 := _arena.enemy_container.get_child(1) as EnemyController
	g0.global_position = Vector2(0.0, CombatArena.FLOOR_Y - 10.0)
	g1.global_position = Vector2(95.0, CombatArena.FLOOR_Y)
	var g1_hp_before := g1.runtime.hp
	CombatDirector.slam_impacted.emit(g0, Vector2(0.0, CombatArena.FLOOR_Y))
	_assert(g1.runtime.hp < g1_hp_before and g1.state == EnemyController.State.GROUND_HITSTUN, "Air-Slam AoE shockwave staggers and damages nearby grunt (hp %d -> %d)" % [g1_hp_before, g1.runtime.hp])

	# T9: Defeating Wave 1 advances 3-Wave Gauntlet to Wave 2 (ArmoredGuard + StrikerGrunt)
	var lethal := HitEffectData.new()
	lethal.damage = 500
	lethal.poise_damage = 100
	g0.receive_hit(lethal, 1, &"test_kill")
	g1.receive_hit(lethal, 1, &"test_kill")
	await _step_frames(62)
	var has_guard := false
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).archetype == EnemyController.Archetype.ARMORED_GUARD:
			has_guard = true
	_assert(has_guard and _arena.enemy_container.get_child_count() == 2, "Gauntlet auto-advances from Wave 1 -> Wave 2 (ArmoredGuard + StrikerGrunt)")

	print("=== SUMMARY: %d failures ===" % _failures.size())
	get_tree().quit(0 if _failures.is_empty() else 1)
