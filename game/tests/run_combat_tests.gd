extends Node

var _failures: Array[String] = []
var _pass_count: int = 0
var _arena: CombatArena
var _player: PlayerController


func _ready() -> void:
	call_deferred("_run_all")


func _assert(cond: bool, msg: String) -> void:
	if cond:
		_pass_count += 1
		print("[PASS] ", msg)
	else:
		print("[FAIL] ", msg)
		_failures.append(msg)


func _step_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


## Wave 5 (W5-T58..T61) helpers: share-code corruption crafting & live-state probes.
func _w5_err(decoded: Dictionary) -> String:
	return String(decoded.get("error", "<none>"))


func _w5_replace_char(text: String, pos: int, ch: String) -> String:
	return text.substr(0, pos) + ch + text.substr(pos + 1)


func _w5_craft_code(p_seed: int, p_grade: int, p_rank: int) -> String:
	var payload := PackedByteArray()
	payload.resize(InkShareCode.PAYLOAD_BYTES)
	payload[0] = ((InkShareCode.VERSION & 0xf) << 4) | 0
	payload[1] = 10
	payload[2] = 97
	payload[3] = p_grade
	payload[4] = p_rank
	var seed_u: int = p_seed & 0xffffffff
	payload[5] = (seed_u >> 24) & 0xff
	payload[6] = (seed_u >> 16) & 0xff
	payload[7] = (seed_u >> 8) & 0xff
	payload[8] = seed_u & 0xff
	payload[9] = 0
	payload[10] = 84
	var crc_val: int = InkShareCode._crc16(payload, 11)
	payload[11] = (crc_val >> 8) & 0xff
	payload[12] = crc_val & 0xff
	return InkShareCode.PREFIX + InkShareCode._base32_encode(payload)


func _w5_zone_count(allegiance: int, width: float) -> int:
	var total: int = 0
	if _arena == null or _arena.hazard_container == null:
		return 0
	for child: Node in _arena.hazard_container.get_children():
		if child is HazardZone:
			var zone := child as HazardZone
			if int(zone.allegiance) == allegiance and is_equal_approx(zone.zone_width, width):
				total += 1
	return total


func _w5_feather_alive_count() -> int:
	var total: int = 0
	if _arena == null or _arena.feather_step_container == null:
		return 0
	for child: Node in _arena.feather_step_container.get_children():
		if child is FeatherStep:
			var step := child as FeatherStep
			if not step.consumed and not step.is_queued_for_deletion():
				total += 1
	return total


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

	# T1: All 42 .tres moves & expanded combo graph routes load from disk
	SettingsManager.reset_for_tests()
	CustomComboManager.reset_for_tests()
	ProgressionManager.reset_for_tests()
	ChallengeLedger.reset_for_tests()
	var loaded_moves := MoveLibrary.load_or_build_moves()
	_assert(loaded_moves.size() == MoveLibrary.EXPECTED_MOVE_COUNT, "MoveLibrary loads all %d canonical moves from .tres (got %d)" % [MoveLibrary.EXPECTED_MOVE_COUNT, loaded_moves.size()])
	var graph := MoveLibrary.load_or_build_combo_graph()
	_assert(graph.find_next_move(&"ground_x1", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_launcher_xy", "ComboGraph maps ground_x1 + Y -> ground_launcher_xy")
	_assert(graph.find_next_move(&"ground_x2", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_breaker_xxy", "ComboGraph maps ground_x2 + Y -> ground_breaker_xxy")
	_assert(graph.find_next_move(&"ground_x3", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_flurry_xxxy", "ComboGraph maps ground_x3 + Y -> ground_flurry_xxxy (3-hit flurry)")
	_assert(graph.find_next_move(&"NONE", &"attack_heavy", true, Vector2i(0, -1), 1, false, false) == &"ground_upper_up_y", "ComboGraph maps W + K -> ground_upper_up_y")
	_assert(graph.find_next_move(&"NONE", &"attack_heavy", true, Vector2i(0, 1), 1, false, false) == &"ground_low_sweep", "ComboGraph maps S + K -> ground_low_sweep (OTG)")
	_assert(graph.find_next_move(&"air_x1", &"attack_heavy", false, Vector2i.ZERO, 1, true, false) == &"air_whirlwind_xy", "ComboGraph maps air_x1 + Y -> air_whirlwind_xy")
	_assert(graph.find_next_move(&"air_whirlwind_xy", &"attack_heavy", false, Vector2i.ZERO, 1, true, false) == &"air_slam_y", "ComboGraph maps air_whirlwind_xy + Y -> air_slam_y")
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
	_assert(_arena.enemy_container.get_child_count() == 4, "Gauntlet Wave 1 spawns 4 enemies (3 StrikerGrunts + 1 RewardSprite)")
	var g0 := _arena.enemy_container.get_child(0) as EnemyController
	var g1 := _arena.enemy_container.get_child(1) as EnemyController
	g0.global_position = Vector2(0.0, CombatArena.FLOOR_Y - 10.0)
	g1.global_position = Vector2(95.0, CombatArena.FLOOR_Y)
	var g1_hp_before := g1.runtime.hp
	CombatDirector.slam_impacted.emit(g0, Vector2(0.0, CombatArena.FLOOR_Y))
	_assert(g1.runtime.hp < g1_hp_before and g1.state == EnemyController.State.GROUND_HITSTUN, "Air-Slam AoE shockwave staggers and damages nearby grunt (hp %d -> %d)" % [g1_hp_before, g1.runtime.hp])

	# T9: Defeating Wave 1 advances 3-Wave Gauntlet to Wave 2 (ArmoredGuard + 3 StrikerGrunts)
	var lethal := HitEffectData.new()
	lethal.damage = 500
	lethal.poise_damage = 100
	for w1_enemy: Node in _arena.enemy_container.get_children():
		if w1_enemy is EnemyController:
			(w1_enemy as EnemyController).receive_hit(lethal, 1, &"test_kill")
	CombatDirector.end_slowmo()
	await _step_frames(62)
	var has_guard := false
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).archetype == EnemyController.Archetype.ARMORED_GUARD:
			has_guard = true
	_assert(has_guard and _arena.enemy_container.get_child_count() == 4, "Gauntlet auto-advances from Wave 1 -> Wave 2 (ArmoredGuard + 3 StrikerGrunts)")

	# T10: Hold-K Charged Iaido release unleashes ground_iaido_hold_y piercing cut
	_arena.reset_arena()
	_arena.spawn_wave(1)
	await _step_frames(2)
	var d_iaido := _arena.enemy_container.get_child(0) as EnemyController
	d_iaido.global_position = Vector2(_player.global_position.x + 180.0, CombatArena.FLOOR_Y)
	d_iaido.reset_physics_interpolation()
	CombatDirector.reset_arena_state()
	_player.set_test_axes(0.0, Vector2i.ZERO, true)
	await _step_frames(20) # reach >= 18f full Iaido charge
	_player.set_test_axes(0.0, Vector2i.ZERO, false) # release K/Y!
	var iaido_started := false
	for _f in range(20):
		await _step_frames(1)
		if _player.current_move != null and _player.current_move.move_id == &"ground_iaido_hold_y":
			iaido_started = true
	_assert(iaido_started and CombatDirector.combo_count >= 1, "Hold-K release triggers ground_iaido_hold_y and pierces distant target (combo=%d)" % CombatDirector.combo_count)

	# T11: W+K direct rise launcher (ground_upper_up_y) launches target AND lifts player automatically
	_arena.reset_arena()
	_arena.spawn_wave(1)
	await _step_frames(2)
	var d_up := _arena.enemy_container.get_child(0) as EnemyController
	d_up.global_position = Vector2(_player.global_position.x + 62.0, CombatArena.FLOOR_Y)
	d_up.reset_physics_interpolation()
	_player.inject_test_input(&"attack_heavy", Vector2i(0, -1))
	await _step_frames(14)
	_assert(not _player.runtime.is_grounded and d_up.state == EnemyController.State.LAUNCHED, "W+K ground_upper_up_y auto-rises player alongside launched dummy")

	# T12: S+K OTG sweep picks up knocked-down enemy back into LAUNCHED state
	_arena.reset_arena()
	_arena.spawn_wave(1)
	await _step_frames(2)
	var d_otg := _arena.enemy_container.get_child(0) as EnemyController
	d_otg.global_position = Vector2(_player.global_position.x + 66.0, CombatArena.FLOOR_Y)
	d_otg.state = EnemyController.State.KNOCKDOWN
	d_otg._state_frame = 2
	_player.inject_test_input(&"attack_heavy", Vector2i(0, 1))
	await _step_frames(14)
	_assert(d_otg.state == EnemyController.State.LAUNCHED, "S+K ground_low_sweep hits KNOCKDOWN enemy OTG and pops them back up")

	# T13: Path 1 Rapid Poise-Break — Counter-Break (2.2x poise) shatters ArmoredGuard full 80 poise in ONE heavy hit!
	_arena.reset_arena()
	_arena.spawn_wave(3)
	await _step_frames(2)
	var g_cb := _arena.enemy_container.get_child(0) as EnemyController
	g_cb.global_position = Vector2(_player.global_position.x + 68.0, CombatArena.FLOOR_Y)
	g_cb.reset_physics_interpolation()
	g_cb.state = EnemyController.State.ATTACK_TELEGRAPH
	g_cb._state_frame = 8
	var heavy_eff := (loaded_moves[&"ground_breaker_xxy"] as MoveData).hitbox_segments[0].effect
	var cb_out := g_cb.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", _player.global_position)
	_assert(bool(cb_out.get("counter_break", false)) and g_cb.runtime.poise == 0 and g_cb.state == EnemyController.State.LAUNCHED, "Path 1 Counter-Break (2.2x) shatters ArmoredGuard 80 poise in one heavy counter and launches")

	# T14: Path 3 Rapid Poise-Break — Dash-Through exposes back (45f) -> Back-Break (2.0x poise) breaks poise!
	_arena.reset_arena()
	_arena.spawn_wave(3)
	await _step_frames(2)
	var g_bb := _arena.enemy_container.get_child(0) as EnemyController
	g_bb.global_position = Vector2(_player.global_position.x + 65.0, CombatArena.FLOOR_Y)
	g_bb.reset_physics_interpolation()
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(13)
	_assert(g_bb.runtime.exposed_back_frames > 0, "Path 3 Dash-Through marks enemy back exposed (frames=%d)" % g_bb.runtime.exposed_back_frames)
	var bb_out := g_bb.receive_hit(heavy_eff, -1, &"ground_breaker_xxy", _player.global_position)
	_assert(bool(bb_out.get("back_break", false)) and g_bb.runtime.poise == 0, "Path 3 Back-Break (2.0x) shatters exposed ArmoredGuard 80 poise cleanly")

	# T15: Path 4 Rapid Poise-Break — Enemy Step Air Stomp deals 35 poise, bounces player up & refreshes air quota!
	_arena.reset_arena()
	_arena.spawn_wave(3)
	await _step_frames(2)
	var g_stomp := _arena.enemy_container.get_child(0) as EnemyController
	g_stomp.global_position = Vector2(_player.global_position.x + 12.0, CombatArena.FLOOR_Y)
	_player.global_position = Vector2(_player.global_position.x, CombatArena.FLOOR_Y - 82.0)
	_player.runtime.is_grounded = false
	_player.runtime.air_dash_remaining = 0
	_player.runtime.air_combo_used = true
	_player.state = PlayerController.State.AIR_FALL
	_player.inject_test_input(&"jump")
	await _step_frames(3)
	_assert(g_stomp.runtime.poise == 45 and _player.runtime.air_dash_remaining == 1 and not _player.runtime.air_combo_used, "Path 4 Enemy Step stomp deals 35 poise (80->%d) and refreshes air dash & air combo" % g_stomp.runtime.poise)

	# T16: High-Speed Air Blink Chase warps mid-air player directly beside distant launched enemy!
	_arena.reset_arena()
	_arena.spawn_wave(1)
	await _step_frames(2)
	var d_blink := _arena.enemy_container.get_child(0) as EnemyController
	d_blink.global_position = Vector2(_player.global_position.x + 270.0, CombatArena.FLOOR_Y - 120.0)
	d_blink.state = EnemyController.State.LAUNCHED
	d_blink.velocity = Vector2(0.0, -80.0)
	_player.global_position = Vector2(_player.global_position.x, CombatArena.FLOOR_Y - 90.0)
	_player.runtime.is_grounded = false
	_player.runtime.air_dash_remaining = 1
	_player.state = PlayerController.State.AIR_FALL
	_player.inject_test_input(&"dash")
	await _step_frames(2)
	var dist_after_blink := absf(_player.global_position.x - d_blink.global_position.x)
	_assert(dist_after_blink <= 74.0 and _player.runtime.air_dash_remaining == 0, "Air Blink Chase warps mid-air player directly to sweet-spot beside launched target (dist=%.1fpx)" % dist_after_blink)

	# T17: Poise-Broken 1.35x damage amplification
	var g_amp := _arena.enemy_container.get_child(0) as EnemyController
	g_amp.configure_archetype(EnemyController.Archetype.ARMORED_GUARD, Vector2(0.0, CombatArena.FLOOR_Y))
	g_amp.runtime.poise = 0
	g_amp.runtime.poise_broken_frames = 120
	var hp_pre := g_amp.runtime.hp
	var light_eff := (loaded_moves[&"ground_x1"] as MoveData).hitbox_segments[0].effect
	g_amp.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	_assert(hp_pre - g_amp.runtime.hp == 14, "Poise-broken ArmoredGuard takes 1.35x damage (10 -> %d)" % (hp_pre - g_amp.runtime.hp))

	# T18: Wave 2 VFX subsystems (12-slot silhouette AfterimagePool, 60Hz WeaponBladeTrail, delayed anime cuts)
	_assert(_arena.afterimage_pool.get_pool_capacity() == 12, "AfterimagePool upgraded to 12 silhouette ghost slots (got %d)" % _arena.afterimage_pool.get_pool_capacity())
	_arena.reset_arena()
	_arena.spawn_wave(1)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_arena.weapon_trail.clear_all()
	_player.inject_test_input(&"attack_light")
	await _step_frames(11)
	_assert(_arena.weapon_trail.get_sample_count() >= 4, "WeaponBladeTrail emits live katana-tip samples during swing (got %d)" % _arena.weapon_trail.get_sample_count())
	_arena.slash_vfx.clear_all()
	CombatDirector.hit_visual_event.emit(Vector2(60.0, CombatArena.FLOOR_Y - 52.0), 38, 1, &"iaido_beam")
	_assert(_arena.slash_vfx.get_pending_delayed_count() == 2, "Iaido hit schedules 2 delayed secondary cross-cuts (got %d)" % _arena.slash_vfx.get_pending_delayed_count())
	await _step_frames(14)
	_assert(_arena.slash_vfx.get_pending_delayed_count() == 0, "Delayed anime cross-cuts fire and drain cleanly")

	# T19: Elevated One-Way Wooden Platform landing & S+Space drop-through
	_arena.reset_arena()
	_arena.spawn_wave(1)
	_player.global_position = Vector2(340.0, CombatArena.PLATFORM_Y - 12.0)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	await _step_frames(10)
	var landed_on_plat := _player.runtime.is_grounded and absf(_player.global_position.y - CombatArena.PLATFORM_Y) <= 6.0
	_assert(landed_on_plat, "Player lands cleanly on elevated one-way dojo platform (y=%.1f)" % _player.global_position.y)
	_player.inject_test_input(&"jump", Vector2i(0, 1))
	await _step_frames(22)
	_assert(_player.global_position.y >= CombatArena.FLOOR_Y - 6.0, "S+Space drops player cleanly through one-way platform back to main floor (y=%.1f)" % _player.global_position.y)

	# T20: Interactive Destructible Dojo Lantern Pillar shatters & deals +28 poise shock to nearby guard
	_arena.reset_arena()
	_arena.spawn_wave(3)
	await _step_frames(2)
	var g_prop := _arena.enemy_container.get_child(0) as EnemyController
	var right_prop := _arena.prop_container.get_child(1) as BreakableProp
	g_prop.global_position = Vector2(right_prop.global_position.x - 62.0, CombatArena.FLOOR_Y)
	g_prop.reset_physics_interpolation()
	var poise_pre := g_prop.runtime.poise
	right_prop.take_hit(2, 1)
	_assert(right_prop.broken and g_prop.runtime.poise == poise_pre - 28, "Shattering lantern pillar deals +28 bonus poise damage to nearby ArmoredGuard (%d -> %d)" % [poise_pre, g_prop.runtime.poise])

	# T21: StrikerGrunt vertical leap AI pursues player on elevated platform & triggers Anti-Air on intercept
	_arena.reset_arena()
	_arena.spawn_wave(2)
	await _step_frames(2)
	var g_leap := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(340.0, CombatArena.PLATFORM_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	g_leap.global_position = Vector2(230.0, CombatArena.FLOOR_Y)
	g_leap.reset_physics_interpolation()
	var saw_leap := false
	for _f in range(22):
		await _step_frames(1)
		if g_leap.state == EnemyController.State.LEAPING and g_leap.global_position.y < CombatArena.FLOOR_Y - 24.0:
			saw_leap = true
			break
	_assert(saw_leap, "StrikerGrunt leaps vertically toward player on elevated platform (y=%.1f)" % g_leap.global_position.y)
	var aa_out := g_leap.receive_hit(light_eff, 1, &"air_x1", _player.global_position)
	_assert(bool(aa_out.get("launched", false)) and g_leap.state == EnemyController.State.LAUNCHED, "Intercepting leaping StrikerGrunt mid-air triggers Anti-Air instant launch")

	# T22: ShadowRonin elite backstep-dodges repeated grounded spam and chains into counter-slash telegraph
	_arena.reset_arena()
	_arena.spawn_wave(6)
	await _step_frames(2)
	var ronin := _arena.enemy_container.get_child(0) as EnemyController
	ronin.global_position = Vector2(60.0, CombatArena.FLOOR_Y)
	ronin.reset_physics_interpolation()
	ronin.receive_hit(light_eff, 1, &"ground_x1", Vector2(0.0, CombatArena.FLOOR_Y))
	var evade_out := ronin.receive_hit(light_eff, 1, &"ground_x2", Vector2(0.0, CombatArena.FLOOR_Y))
	var evaded_now := bool(evade_out.get("evaded", false)) and ronin.state == EnemyController.State.EVADE_BACKSTEP
	await _step_frames(14)
	_assert(evaded_now and ronin.global_position.x > 120.0 and ronin.state == EnemyController.State.ATTACK_TELEGRAPH, "ShadowRonin elite backstep-dodges away (x=%.1f) and chains into red-flash counter telegraph" % ronin.global_position.x)

	# T23: Attack Token Director enforces stagger & max melee cap cleanly
	CombatDirector.reset_arena_state()
	var tok1 := CombatDirector.request_attack_token(9001, false)
	var tok2_too_soon := CombatDirector.request_attack_token(9002, false)
	CombatDirector.physics_frame += CombatDirector.MIN_ATTACK_STAGGER_FRAMES
	var tok2_ok := CombatDirector.request_attack_token(9002, false)
	CombatDirector.physics_frame += CombatDirector.MIN_ATTACK_STAGGER_FRAMES
	var tok3_capped := CombatDirector.request_attack_token(9003, false)
	CombatDirector.release_attack_token(9001)
	CombatDirector.release_attack_token(9002)
	_assert(tok1 and (not tok2_too_soon) and tok2_ok and (not tok3_capped) and CombatDirector.get_active_token_count() == 0, "Attack Token Director enforces stagger gap, 2-grunt cap, and clean release")

	# T24: Tanagra/Launchpad Reachability Proof — player jumps from main FLOOR_Y and lands natively on elevated platform!
	_arena.reset_arena()
	_arena.spawn_wave(1)
	_player.global_position = Vector2(340.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	await _step_frames(2)
	_player.inject_test_input(&"jump")
	var reached_from_floor := false
	for _f in range(48):
		await _step_frames(1)
		if _player.runtime.is_grounded and absf(_player.global_position.y - CombatArena.PLATFORM_Y) <= 6.0:
			reached_from_floor = true
			break
	_assert(reached_from_floor, "Tanagra reachability: single ground jump lands cleanly on elevated balcony (y=%.1f)" % _player.global_position.y)

	# T25 (M1): Itay Keren Platform Locking keeps camera Y steady (< 4px drift) on a normal ground hop!
	_arena.reset_arena(1)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	_arena.camera_rig.snap_to_target()
	await _step_frames(4)
	var cam_y_base := _arena.camera_rig.global_position.y
	_player.inject_test_input(&"jump")
	var max_cam_drift := 0.0
	for _f in range(36):
		await _step_frames(1)
		max_cam_drift = maxf(max_cam_drift, absf(_arena.camera_rig.global_position.y - cam_y_base))
	_assert(max_cam_drift < 4.0, "M1 Platform Locking: normal single jump keeps camera Y drift < 4px (got %.2fpx)" % max_cam_drift)

	# T26 (M1): Thorson Ledge Corner Correction snaps player grazing 8px below L1 balcony outer edge!
	_arena.reset_arena(1)
	_player.global_position = Vector2(232.0, CombatArena.PLATFORM_Y + 8.0)
	_player.velocity = Vector2(120.0, -35.0)
	_player.runtime.is_grounded = false
	_player.state = PlayerController.State.JUMP_RISE
	_player.reset_physics_interpolation()
	await _step_frames(2)
	_assert(_player.runtime.is_grounded and absf(_player.global_position.y - CombatArena.PLATFORM_Y) <= 2.0, "M1 Corner Correction: grazing 8px below L1 edge snaps cleanly onto balcony (y=%.1f)" % _player.global_position.y)

	# T27 (M1): Asymmetric Hitstop freezes target +2f longer than attacker on heavy strikes (>= 5f)!
	_arena.reset_arena(1)
	await _step_frames(2)
	var d_asym := _arena.enemy_container.get_child(0) as EnemyController
	var asym_eff := HitEffectData.new()
	asym_eff.damage = 18
	asym_eff.poise_damage = 28
	asym_eff.hitstop_frames = 6
	asym_eff.hitstun_frames = 18
	var asym_out := d_asym.receive_hit(asym_eff, 1, &"ground_breaker_xxy", _player.global_position)
	_assert(d_asym.runtime.hitstop_frames == int(asym_out.get("attacker_hitstop", 0)) + 2, "M1 Asymmetric Hitstop: heavy strike freezes target +2f longer (target=%d, attacker=%d)" % [d_asym.runtime.hitstop_frames, int(asym_out.get("attacker_hitstop", 0))])

	# T28 (M2): SkyTengu hovers mid-air, is lockable by Air Blink Chase, and Enemy Step shatters its 20 poise!
	_arena.reset_arena(7)
	await _step_frames(4)
	var tengu := _arena.enemy_container.get_child(0) as EnemyController
	var tengu_hover_y := tengu.global_position.y
	_player.global_position = Vector2(-40.0, CombatArena.FLOOR_Y - 120.0)
	_player.velocity = Vector2(0.0, -100.0)
	_player.runtime.is_grounded = false
	_player.runtime.air_dash_remaining = 1
	_player.reset_physics_interpolation()
	_player.inject_test_input(&"dash")
	await _step_frames(3)
	var dist_to_tengu := _player.global_position.distance_to(tengu.global_position)
	_assert(tengu_hover_y < CombatArena.FLOOR_Y - 140.0 and dist_to_tengu < 95.0, "M2 SkyTengu hovers (y=%.1f) and Air Blink Chase locks directly beside it (dist=%.1f)" % [tengu_hover_y, dist_to_tengu])
	_player.global_position = tengu.global_position + Vector2(0.0, -70.0)
	_player.runtime.is_grounded = false
	_player.inject_test_input(&"jump")
	await _step_frames(2)
	_assert(tengu.runtime.poise == 0 and tengu.runtime.poise_broken_frames > 0, "M2 SkyTengu: Enemy Step stomp instantaneously shatters 35 poise (poise=%d)" % tengu.runtime.poise)

	# T29 (M2): Ranged Soft Token (cap=1, 36f stagger), Shoji Arrow Block, and Projectile Perfect Dodge!
	CombatDirector.reset_arena_state()
	var rtok1 := CombatDirector.request_ranged_token(8001)
	var rtok2_soon := CombatDirector.request_ranged_token(8002)
	CombatDirector.physics_frame += CombatDirector.MIN_RANGED_STAGGER_FRAMES
	var rtok2_capped := CombatDirector.request_ranged_token(8002)
	CombatDirector.release_ranged_token(8001)
	var rtok2_ok := CombatDirector.request_ranged_token(8002)
	CombatDirector.release_ranged_token(8002)
	_assert(rtok1 and (not rtok2_soon) and (not rtok2_capped) and rtok2_ok and CombatDirector.get_active_ranged_token_count() == 0, "M2 Ranged Soft Token enforces MAX_RANGED_TOKENS=1 and 36f stagger")

	_arena.reset_arena(8)
	await _step_frames(2)
	var shoji := _arena.prop_container.get_child(0) as BreakableProp
	var arrow_cover := Projectile.new()
	arrow_cover.kind = Projectile.Kind.ARROW
	arrow_cover.velocity = Vector2(-600.0, 0.0)
	arrow_cover.target_player = _player
	arrow_cover.prop_container = _arena.prop_container
	arrow_cover.slash_vfx = _arena.slash_vfx
	arrow_cover.global_position = Vector2(shoji.global_position.x + 36.0, CombatArena.FLOOR_Y - 56.0)
	_arena.projectile_container.add_child(arrow_cover)
	await _step_frames(8)
	_assert(shoji.broken and not is_instance_valid(arrow_cover), "M2+M3 Shoji Screen blocks enemy sniper arrow and shatters cleanly")

	# Projectile Perfect Dodge test
	_player.global_position = Vector2(-120.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	await _step_frames(2)
	var arrow_dodge := Projectile.new()
	arrow_dodge.kind = Projectile.Kind.ARROW
	arrow_dodge.velocity = Vector2(-600.0, 0.0)
	arrow_dodge.target_player = _player
	arrow_dodge.prop_container = _arena.prop_container
	arrow_dodge.slash_vfx = _arena.slash_vfx
	arrow_dodge.global_position = Vector2(-80.0, CombatArena.FLOOR_Y - 54.0)
	_arena.projectile_container.add_child(arrow_dodge)
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(3)
	_assert(_player.state == PlayerController.State.PERFECT_DODGE_WINDOW and arrow_dodge.dodged_by_player, "M2 Projectile Perfect Dodge triggers slow-mo counter window on sniper arrow")

	# T30 (M3): Oil Brazier shatters into burning HazardZone that drains guard poise & locks recovery!
	_arena.reset_arena(8)
	await _step_frames(2)
	var oil_prop := _arena.prop_container.get_child(1) as BreakableProp
	var oil_guard := _arena.enemy_container.get_child(1) as EnemyController
	oil_guard.global_position = Vector2(oil_prop.global_position.x, CombatArena.FLOOR_Y)
	oil_guard.reset_physics_interpolation()
	var g_poise_start := oil_guard.runtime.poise
	oil_prop.take_hit(1, 1)
	await _step_frames(64)
	_assert(_arena.hazard_container.get_child_count() >= 1 and oil_guard.runtime.poise <= g_poise_start - 12 and oil_guard.runtime.poise_recover_delay_frames > 0, "M3 Oil Brazier spawns HazardZone draining poise (%d -> %d) and locking regen" % [g_poise_start, oil_guard.runtime.poise])

	# T31 (M3): Dash-Through Shoji Screen auto-shatters with zero slowdown!
	_arena.reset_arena(8)
	await _step_frames(2)
	var shoji_dash := _arena.prop_container.get_child(0) as BreakableProp
	_player.global_position = Vector2(shoji_dash.global_position.x - 44.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(10)
	_assert(shoji_dash.broken and _player.global_position.x > shoji_dash.global_position.x + 30.0, "M3 Dash-Through auto-shatters Shoji Screen without slowing player (x=%.1f)" % _player.global_position.x)

	# T32 (M3): Bamboo Spring launches player past L2 (y <= 310) & Tea Shrine heals +30 HP!
	_arena.reset_arena(7)
	await _step_frames(2)
	var spring_prop := _arena.prop_container.get_child(0) as BreakableProp
	_player.global_position = Vector2(spring_prop.global_position.x, CombatArena.FLOOR_Y - 12.0)
	_player.velocity = Vector2(0.0, 20.0)
	_player.reset_physics_interpolation()
	var spring_peak_y := CombatArena.FLOOR_Y
	for _f in range(34):
		await _step_frames(1)
		spring_peak_y = minf(spring_peak_y, _player.global_position.y)
	_assert(spring_peak_y <= 310.0, "M3 Bamboo Spring launches player cleanly up to L2 height (peak_y=%.1f)" % spring_peak_y)

	_arena.start_chapter_campaign(5) # Stage 6 Rest Bridge with Tea Shrine
	await _step_frames(2)
	var shrine := _arena.prop_container.get_child(0) as BreakableProp
	_player.runtime.hp = 60
	ProgressionManager.consume_item_charge(&"item_tea_elixir")
	var tea_before_shrine := ProgressionManager.get_item_charges(&"item_tea_elixir")
	shrine.take_hit(1, 1)
	_assert(
		shrine.broken and _player.runtime.hp == 90
		and ProgressionManager.get_item_charges(&"item_tea_elixir") == 3 and tea_before_shrine == 2,
		"M3 Tea Shrine heals player +30 HP (60 -> %d) and refills core items (2 -> %d)" % [_player.runtime.hp, ProgressionManager.get_item_charges(&"item_tea_elixir")]
	)

	# T33 (M5): Chapter 1 《月湖残亭》 15-stage campaign lock-in, waves, zero-stat XP level-up, gate unlock, and HP carryover!
	ProgressionManager.reset_for_tests()
	_arena.start_chapter_campaign(0)
	await _step_frames(2)
	_assert(
		_arena.chapter_active and _arena.chapter_rooms.size() == 15 and _arena.chapter_room_index == 0 and _arena.room_cleared,
		"M5 Chapter 1 builds 15 stages and Stage 1 starts unlocked as Opening Vista corridor (stages=%d)" % _arena.chapter_rooms.size()
	)
	_player.global_position = Vector2(_arena.current_room.exit_x + 12.0, CombatArena.FLOOR_Y)
	await _step_frames(2)
	_assert(_arena.chapter_room_index == 1 and not _arena.room_locked, "M5 Passing Stage 1 exit loads Stage 2 临湖演武庭")
	_player.global_position = Vector2(_arena.current_room.lock_trigger_x + 24.0, CombatArena.FLOOR_Y)
	await _step_frames(2)
	_assert(_arena.room_locked and _arena.left_gate.locked and _arena.right_gate.locked and _arena.enemy_container.get_child_count() == 3, "M5 Crossing Stage 2 threshold locks RoomGates and spawns Wave 1 (3 warm-up grunts)")
	var ch1_lethal := HitEffectData.new()
	ch1_lethal.damage = 9999
	ch1_lethal.poise_damage = 500
	var hp_cap_lv1 := _player.runtime.max_hp
	for _w in range(2):
		for e_node in _arena.enemy_container.get_children():
			if e_node is EnemyController:
				(e_node as EnemyController).receive_hit(ch1_lethal, 1, &"flash_counter")
		CombatDirector.end_slowmo()
		await _step_frames(50)
	_assert(
		_arena.room_cleared and not _arena.right_gate.locked and ProgressionManager.level >= 2
		and ProgressionManager.skill_points >= 1 and _player.runtime.max_hp == hp_cap_lv1,
		"M5 Clearing Stage 2 unlocks gates & grants zero-stat level-up (Lv.%d, pts=%d, max_hp=%d)" % [ProgressionManager.level, ProgressionManager.skill_points, _player.runtime.max_hp]
	)
	_player.runtime.hp = 72
	_player.global_position = Vector2(_arena.current_room.exit_x + 14.0, CombatArena.FLOOR_Y)
	await _step_frames(2)
	_assert(_arena.chapter_room_index == 2 and _player.runtime.hp == 72 and _arena.current_room.has_bamboo_mid, "M5 Entering Stage 3 雾岸石阶 carries over HP (72) and activates bamboo midground")
	_arena.load_chapter_room(8, true) # Stage 9 垂檐飞阁 (3-tier vertical tower)
	await _step_frames(2)
	_assert(_arena.current_room.platforms.size() == 3 and _arena.current_room.ceiling_y <= -500.0, "M5 Stage 9 垂檐飞阁 configures 3-tier L0/L1/L2 vertical tower layout")
	ProgressionManager.enforce_skill_tree = false

	# T34-T36 (M4): Procedural PersonaBots automated combat balance proof (LightSpam / AirJuggle / Counter)!
	# 1. LightSpamBot vs ShadowRonin: proves mindless mashing triggers ShadowRonin backstep counter!
	_arena.reset_arena(6)
	await _step_frames(2)
	var b_ronin := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(100.0, CombatArena.FLOOR_Y)
	b_ronin.global_position = Vector2(165.0, CombatArena.FLOOR_Y)
	var spam_evades: Array[int] = [0]
	var spam_evade_cb := func(_e: Node, _a: Vector2, _b: Vector2) -> void: spam_evades[0] += 1
	CombatDirector.enemy_evaded.connect(spam_evade_cb)
	var ronin_hp0 := b_ronin.runtime.hp
	for f_i in range(180):
		PersonaBots.step_light_spam_bot(_player, b_ronin, f_i)
		await _step_frames(1)
	CombatDirector.enemy_evaded.disconnect(spam_evade_cb)
	var spam_ronin_dmg := ronin_hp0 - b_ronin.runtime.hp
	_assert(spam_evades[0] >= 1, "M4 LightSpamBot triggers ShadowRonin evasive counter (evades=%d, dmg=%d)" % [spam_evades[0], spam_ronin_dmg])

	# 2. AirJuggleBot vs TrainingDummy: proves anti-infinite gravity cap prevents runaway air juggles!
	_arena.reset_arena(1)
	await _step_frames(2)
	var b_dummy := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(24.0, CombatArena.FLOOR_Y)
	b_dummy.global_position = Vector2(88.0, CombatArena.FLOOR_Y)
	var peak_juggle_pts := 0
	var saw_forced_knockdown := false
	for f_i in range(210):
		PersonaBots.step_air_juggle_bot(_player, b_dummy, f_i)
		await _step_frames(1)
		peak_juggle_pts = maxi(peak_juggle_pts, b_dummy.runtime.juggle_points)
		if b_dummy.state == EnemyController.State.KNOCKDOWN:
			saw_forced_knockdown = true
			break
	_assert(saw_forced_knockdown and peak_juggle_pts <= 7, "M4 AirJuggleBot hits anti-infinite cap and forces knockdown (peak_juggle=%d)" % peak_juggle_pts)

	# 3. CounterBot vs LightSpamBot benchmark on ArmoredGuard: proves high-skill poise break outperforms mashing >= 35%!
	_arena.reset_arena(3)
	await _step_frames(2)
	var g_spam := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(100.0, CombatArena.FLOOR_Y)
	g_spam.global_position = Vector2(165.0, CombatArena.FLOOR_Y)
	var g_hp0 := g_spam.runtime.hp
	var spam_frames := 210
	for f_i in range(210):
		if not is_instance_valid(g_spam) or g_spam.state == EnemyController.State.DEAD:
			spam_frames = maxi(1, f_i)
			break
		PersonaBots.step_light_spam_bot(_player, g_spam, f_i)
		await _step_frames(1)
	var light_guard_dmg := g_hp0 if not is_instance_valid(g_spam) else (g_hp0 - g_spam.runtime.hp)
	var light_dps := float(light_guard_dmg) / (float(spam_frames) / 60.0)

	_arena.reset_arena(3)
	await _step_frames(2)
	var g_counter := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(100.0, CombatArena.FLOOR_Y)
	g_counter.global_position = Vector2(165.0, CombatArena.FLOOR_Y)
	var g_hp1 := g_counter.runtime.hp
	var counter_frames := 210
	for f_i in range(210):
		if not is_instance_valid(g_counter) or g_counter.state == EnemyController.State.DEAD:
			counter_frames = maxi(1, f_i)
			break
		PersonaBots.step_counter_bot(_player, g_counter, f_i)
		await _step_frames(1)
	var counter_guard_dmg := g_hp1 if not is_instance_valid(g_counter) else (g_hp1 - g_counter.runtime.hp)
	var counter_dps := float(counter_guard_dmg) / (float(counter_frames) / 60.0)
	_assert(
		counter_dps >= maxf(1.0, light_dps) * 1.35,
		"M4 CounterBot significantly outperforms LightSpamBot on ArmoredGuard (%.1f vs %.1f DPS; %d dmg/%df vs %d dmg/%df)" % [
			counter_dps, light_dps, counter_guard_dmg, counter_frames, light_guard_dmg, spam_frames
		]
	)

	# T37 (Audio): Verify all 27 CombatAudio banks & 38 real CC0 WAV clips load cleanly with zero missing assets!
	var audio_audit := _arena.combat_audio.get_bank_audit()
	_assert(
		audio_audit["bank_count"] == audio_audit["expected_banks"]
		and audio_audit["loaded_files"] == audio_audit["expected_files"]
		and audio_audit["loaded_files"] == 38
		and (audio_audit["missing"] as Array).is_empty(),
		"Audio Bank loads all %d/%d CC0 WAV foley clips across %d banks (missing=%s)" % [
			audio_audit["loaded_files"], audio_audit["expected_files"], audio_audit["bank_count"], str(audio_audit["missing"])
		]
	)

	# T38 (VFX Pack): Verify all 32 animated pixel-art VFX & projectile sprite strips load cleanly!
	var vfx_audit := _arena.slash_vfx.get_vfx_audit()
	_assert(
		vfx_audit["loaded"] == vfx_audit["expected"] and vfx_audit["loaded"] == 32 and (vfx_audit["missing"] as Array).is_empty(),
		"VFX Pack loads all %d/%d animated pixel sprite strips (missing=%s)" % [vfx_audit["loaded"], vfx_audit["expected"], str(vfx_audit["missing"])]
	)

	# T39 (Action Pack): Verify Martial Hero 3 9-frame Attack3 loads and swaps cleanly with Martial Hero 2!
	_player.apply_hero_pack(&"ronin_mh3", false)
	var has_atk3 := _player.animator.has_animation(&"Attack3") and _player.animator.get_frame_count(&"Attack3") == 9
	_player.apply_hero_pack(&"ninja_mh2", false)
	var swapped_mh2 := _player.active_hero_pack == &"ninja_mh2" and not _player.animator.has_animation(&"Attack3")
	_player.apply_hero_pack(&"ronin_mh3", false)
	_assert(has_atk3 and swapped_mh2 and _player.active_hero_pack == &"ronin_mh3", "Action Pack loads MH3 9f Attack3 and swaps cleanly with MH2")

	# T40 (Extended Combos): Verify new ferocious combo routes & execute live J->J->J->J->K Moon-Rend Barrage!
	_assert(graph.find_next_move(&"ground_x4", &"attack_light", true, Vector2i.ZERO, 1, true, false) == &"ground_x5", "Extended ComboGraph maps ground_x4 + J -> ground_x5 (Phantom Sever)")
	_assert(graph.find_next_move(&"ground_x4", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_x4_y", "Extended ComboGraph maps ground_x4 + K -> ground_x4_y (Moon-Rend Barrage)")
	_assert(graph.find_next_move(&"ground_heavy_y2", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_heavy_y3", "Extended ComboGraph maps K->K->K -> ground_heavy_y3 (Mountain Crusher)")
	_assert(graph.find_next_move(&"ground_flurry_xxxy", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_flurry_y2", "Extended ComboGraph maps flurry + K -> ground_flurry_y2 (Tempest Execution)")
	_assert(graph.find_next_move(&"air_x3", &"attack_light", false, Vector2i.ZERO, 1, true, false) == &"air_x4", "Extended ComboGraph maps air_x3 + J -> air_x4 (Sky Phantom Cross)")
	_assert(graph.find_next_move(&"ground_iaido_hold_y", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"iaido_aftershock", "Extended ComboGraph maps Iaido + K -> iaido_aftershock")

	_arena.reset_arena(1)
	await _step_frames(2)
	var d_ext := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(20.0, CombatArena.FLOOR_Y)
	d_ext.global_position = Vector2(92.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	d_ext.reset_physics_interpolation()
	var saw_barrage := false
	for step_i in range(5):
		_player.inject_test_input(&"attack_heavy" if step_i == 4 else &"attack_light", Vector2i(1, 0))
		for _sub in range(11):
			await _step_frames(1)
			if _player.current_move != null and _player.current_move.move_id == &"ground_x4_y":
				saw_barrage = true
		d_ext.global_position.x = _player.global_position.x + 68.0
	await _step_frames(18)
	_assert(saw_barrage and CombatDirector.combo_count >= 7, "Live J->J->J->J->K executes 4-hit Moon-Rend Barrage (saw=%s, combo=%d)" % [saw_barrage, CombatDirector.combo_count])

	# T41 (Custom Combo Builder): Player invents a 4-step cycle-safe custom chain (repeating ground_heavy_y twice!) & executes it live!
	CustomComboManager.set_custom_chain(&"ground_light", [
		{"move_id": &"ground_heavy_y", "input": &"attack_light"},
		{"move_id": &"ground_x5", "input": &"attack_light"},
		{"move_id": &"ground_heavy_y", "input": &"attack_light"},
		{"move_id": &"ground_flurry_y2", "input": &"attack_heavy"},
	], false)
	var c_stats := CustomComboManager.compute_chain_stats(CustomComboManager.get_editable_chain(&"ground_light"), _player.moves)
	_arena.reset_arena(1)
	await _step_frames(2)
	var d_cus := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(20.0, CombatArena.FLOOR_Y)
	d_cus.global_position = Vector2(90.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	d_cus.reset_physics_interpolation()
	var observed_custom: Array[StringName] = []
	for step_i in range(4):
		_player.inject_test_input(&"attack_heavy" if step_i == 3 else &"attack_light", Vector2i(1, 0))
		for _sub in range(18):
			await _step_frames(1)
			if _player.current_move != null:
				var mid := _player.current_move.move_id
				if observed_custom.is_empty() or observed_custom[observed_custom.size() - 1] != mid:
					observed_custom.append(mid)
		d_cus.global_position.x = _player.global_position.x + 70.0
	CustomComboManager.reset_for_tests()
	_assert(
		observed_custom == [&"ground_heavy_y", &"ground_x5", &"ground_heavy_y", &"ground_flurry_y2"]
		and c_stats["breaks_guard"] == true,
		"Custom Combo Builder executes 4-step custom sequence with repeated move cleanly (%s, poise=%d)" % [str(observed_custom), c_stats["poise"]]
	)

	# T42 (I Tactical Items & O Replaceable Boss Ultimates):
	# Test I (Tea Elixir heal + Thunder Talisman AoE 55 poise + fire zone) & O (Warden Boss Ultimate 100 poise + twin fires)!
	CustomComboManager.reset_for_tests()
	ProgressionManager.reset_for_tests()
	_arena.reset_arena(3)
	await _step_frames(2)
	var g_sk := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	g_sk.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	g_sk.reset_physics_interpolation()
	_player.runtime.hp = 52
	ProgressionManager.set_equipped_item(&"item_tea_elixir")
	_player.inject_test_input(&"skill_i", Vector2i(1, 0))
	await _step_frames(3)
	var tea_healed := _player.runtime.hp == 90 and ProgressionManager.get_item_charges(&"item_tea_elixir") == 2
	_player.skill_i_cd = 0.0
	ProgressionManager.set_equipped_item(&"item_thunder_talisman")
	var guard_poise_pre := g_sk.runtime.poise
	_player.inject_test_input(&"skill_i", Vector2i(1, 0))
	await _step_frames(3)
	var tal_ok := g_sk.runtime.poise <= guard_poise_pre - 55 and _arena.hazard_container.get_child_count() >= 1
	# Unlock Warden Boss Ultimate & equip on O; verify twin fire zones & 80-poise ArmoredGuard break!
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.WARDEN)
	var equipped_warden := ProgressionManager.set_equipped_ultimate(&"ult_boss_warden")
	_arena.reset_arena(3)
	await _step_frames(2)
	var g_ult := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	g_ult.global_position = Vector2(120.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	g_ult.reset_physics_interpolation()
	_player.ultimate_gauge = 100.0
	_player.inject_test_input(&"skill_o", Vector2i(1, 0))
	await _step_frames(20)
	_assert(
		tea_healed and tal_ok and equipped_warden and _player.ultimate_gauge < 50.0
		and g_ult.runtime.poise == 0 and _arena.hazard_container.get_child_count() >= 2,
		"I/O Build: Tea heals +38 (%s), Talisman breaks poise+fire (%s), Warden Boss Ult shatters 80 poise + twin fires (hazards=%d)" % [
			tea_healed, tal_ok, _arena.hazard_container.get_child_count()
		]
	)

	# T43 (Kite Boss Ultimate 5-Feather Volley + Meteor Slam & Empty-Gauge Non-Blocking O):
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.KITE)
	ProgressionManager.set_equipped_ultimate(&"ult_boss_kite")
	_arena.reset_arena(1)
	await _step_frames(2)
	var d_met := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	d_met.global_position = Vector2(130.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	d_met.reset_physics_interpolation()
	var met_hp0 := d_met.runtime.hp
	var met_slam_seen: Array[bool] = [false]
	var met_cb := func(_t: Node, _p: Vector2) -> void: met_slam_seen[0] = true
	CombatDirector.slam_impacted.connect(met_cb)
	_player.ultimate_gauge = 100.0
	_player.inject_test_input(&"skill_o", Vector2i(1, 0))
	await _step_frames(3)
	var leaped_air := not _player.runtime.is_grounded and _arena.projectile_container.get_child_count() >= 3
	await _step_frames(46)
	CombatDirector.slam_impacted.disconnect(met_cb)
	var met_dmg := met_hp0 - d_met.runtime.hp
	# Now O gauge is empty: pressing O + J must never block normal light attack!
	_player.ultimate_gauge = 0.0
	await _step_frames(20)
	_player.inject_test_input(&"skill_o", Vector2i(1, 0))
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(2)
	var non_blocking_ok := _player.current_move != null and _player.current_move.move_id == &"ground_x1"
	ProgressionManager.reset_for_tests()
	_assert(
		leaped_air and met_slam_seen[0] and met_dmg > 0 and non_blocking_ok,
		"Boss Kite Ult launches 5-feather volley & meteor slam (air=%s, slam=%s, dmg=%d) and empty-gauge O never blocks light attack (%s)" % [
			leaped_air, met_slam_seen[0], met_dmg, non_blocking_ok
		]
	)

	# T44 (Blade Clash / 拼刀弹反): Swinging heavy into ArmoredGuard active blade cancels attack, shatters 45 poise, protects player, and refunds -0.8s CD!
	_arena.reset_arena(3)
	await _step_frames(2)
	var g_clash := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	g_clash.global_position = Vector2(96.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	g_clash.reset_physics_interpolation()
	_player.skill_i_cd = 2.0
	var p_hp_pre := _player.runtime.hp
	var g_poise_pre := g_clash.runtime.poise
	var clash_seen: Array[bool] = [false]
	var clash_cb := func(_p: Node, _e: Node, _pos: Vector2) -> void: clash_seen[0] = true
	CombatDirector.blade_clashed.connect(clash_cb)
	# Player initiates heavy swing; activate guard's melee blade right as player enters active clash swing!
	_player.inject_test_input(&"attack_heavy", Vector2i(1, 0))
	await _step_frames(8)
	var c_seg := HitboxSegmentData.new()
	c_seg.box_offset = g_clash.attack_box_offset
	c_seg.box_size = g_clash.attack_box_size
	var c_eff := HitEffectData.new()
	c_eff.damage = 22
	c_seg.effect = c_eff
	g_clash.state = EnemyController.State.ATTACK_ACTIVE
	g_clash._state_frame = 1
	g_clash.hitbox.activate(g_clash, 991, c_seg, &"enemy_attack", "Guard Slash", -1)
	await _step_frames(6)
	CombatDirector.blade_clashed.disconnect(clash_cb)
	_assert(
		clash_seen[0] and _player.runtime.hp == p_hp_pre and g_clash.runtime.poise == g_poise_pre - 45 and _player.skill_i_cd <= 1.22,
		"Blade Clash cancels guard swing, deals 45 poise (%d -> %d), takes 0 dmg, and refunds -0.8s CD (cd=%.2f)" % [
			g_poise_pre, g_clash.runtime.poise, _player.skill_i_cd
		]
	)

	# T45 (Projectile Slash-Deflect / 斩矢弹返): Slashing an incoming arrow reflects it back to strike BowAshigaru!
	_arena.reset_arena(8)
	await _step_frames(2)
	var bow_e := _arena.enemy_container.get_child(0) as EnemyController
	# Open lane west of the Wave 8 Shoji Screen (x=40) so arrow flies cleanly onto the player's katana!
	_player.global_position = Vector2(-260.0, CombatArena.FLOOR_Y)
	bow_e.global_position = Vector2(-40.0, CombatArena.FLOOR_Y)
	for other_e: Node in _arena.enemy_container.get_children():
		if other_e != bow_e and other_e is EnemyController:
			(other_e as EnemyController).global_position = Vector2(460.0, CombatArena.FLOOR_Y)
			(other_e as EnemyController).reset_physics_interpolation()
	_player.reset_physics_interpolation()
	bow_e.reset_physics_interpolation()
	var bow_hp0 := bow_e.runtime.hp
	var defl_seen: Array[bool] = [false]
	var defl_cb := func(_p: Node, _pr: Node, _pos: Vector2) -> void: defl_seen[0] = true
	CombatDirector.projectile_deflected.connect(defl_cb)
	var arr := Projectile.new()
	arr.kind = Projectile.Kind.ARROW
	arr.velocity = Vector2(-560.0, 0.0)
	arr.damage = 14
	arr.owner_enemy = bow_e
	arr.target_player = _player
	arr.enemy_container = _arena.enemy_container
	arr.prop_container = _arena.prop_container
	arr.slash_vfx = _arena.slash_vfx
	arr.global_position = Vector2(-160.0, CombatArena.FLOOR_Y - 52.0)
	_arena.projectile_container.add_child(arr)
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(28)
	CombatDirector.projectile_deflected.disconnect(defl_cb)
	_assert(
		defl_seen[0] and bow_e.runtime.hp < bow_hp0,
		"Projectile Slash-Deflect reflects arrow back to damage BowAshigaru (deflected=%s, hp %d -> %d)" % [
			defl_seen[0], bow_hp0, bow_e.runtime.hp
		]
	)

	# T46 (Double Jump / 二段跳): Pressing Jump mid-air consumes air_jumps_remaining and boosts upward cleanly!
	_arena.reset_arena(1)
	await _step_frames(2)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	_player.inject_test_input(&"jump")
	await _step_frames(14)
	var mid_y := _player.global_position.y
	_player.inject_test_input(&"jump")
	await _step_frames(14)
	var peak_dj_y := _player.global_position.y
	_assert(
		_player.runtime.air_jumps_remaining == 0 and peak_dj_y < mid_y - 60.0 and peak_dj_y < 365.0,
		"Double Jump consumes air jump and vaults higher cleanly (mid_y=%.1f -> peak_y=%.1f)" % [mid_y, peak_dj_y]
	)

	# T47 (Flow-State Cooldown Acceleration / 连击势能): SS Rank accelerates I/O cooldown recovery by 1.30x!
	_arena.reset_arena(1)
	await _step_frames(2)
	CombatDirector.combo_count = 16
	CombatDirector.combo_decay_frames = 150
	_player.skill_i_cd = 3.0
	await _step_frames(60)
	var flow_cd_after := _player.skill_i_cd
	CombatDirector.reset_combo()
	_assert(
		CombatDirector.get_flow_cooldown_scale() == 1.0 and flow_cd_after <= 1.76,
		"Flow-State SS Rank accelerates I/O skill cooldown recovery by 1.30x (3.00s -> %.2fs in 1s)" % flow_cd_after
	)

	# T48 (Elite 15-Hit Poise-Break Execution KO & Bullet-Time):
	# After poise breaks on ArmoredGuard (360 HP), 14 light hits leave it alive (14/15 seals),
	# and the 15th combo hit directly KOs it with 0.36s bullet-time + 3 delayed cross-cuts!
	_arena.reset_arena(3)
	await _step_frames(2)
	var g_exec := _arena.enemy_container.get_child(0) as EnemyController
	g_exec.runtime.poise = 0
	g_exec.runtime.poise_broken_frames = 300
	g_exec.break_exec_hits = 0
	CombatDirector.combo_count = 1
	CombatDirector.combo_decay_frames = 150
	CombatDirector.last_execution_bullet_time_sec = 0.0
	_arena.slash_vfx.clear_all()
	var exec_seen: Array[bool] = [false]
	var exec_cb := func(_e: Node, _p: Vector2, _f: int, _is_el: bool) -> void: exec_seen[0] = true
	CombatDirector.elite_executed.connect(exec_cb)
	for hit_i in range(14):
		g_exec.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	var alive_after_14 := g_exec.state != EnemyController.State.DEAD and g_exec.runtime.hp > 100 and g_exec.break_exec_hits == 14 and not exec_seen[0]
	var out15 := g_exec.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	CombatDirector.elite_executed.disconnect(exec_cb)
	var exec_cuts := _arena.slash_vfx.get_pending_delayed_count()
	_assert(
		alive_after_14 and bool(out15.get("elite_executed", false)) and g_exec.state == EnemyController.State.DEAD
		and g_exec.runtime.hp == 0 and exec_seen[0] and CombatDirector.last_execution_bullet_time_sec >= 0.30 and exec_cuts >= 3,
		"Elite 15-Hit Poise-Break Execution KO triggers on 15th hit from >100 HP with bullet-time (bt=%.2fs, cuts=%d)" % [
			CombatDirector.last_execution_bullet_time_sec, exec_cuts
		]
	)

	# T49 (Mob Higher Poise & 7-Hit Poise-Break Execution KO):
	# StrikerGrunt carries 50 posture poise (1 breaker hit does NOT break it alone); once broken, 6 light hits leave it alive (6/7 seals),
	# and the 7th combo hit directly KOs it with crisp 0.22s mini bullet-time!
	_arena.reset_arena(2)
	await _step_frames(2)
	var m_exec := _arena.enemy_container.get_child(0) as EnemyController
	var mob_has_poise := m_exec.runtime.max_poise == 50 and m_exec.runtime.poise == 50
	CombatDirector.combo_count = 1
	CombatDirector.combo_decay_frames = 150
	CombatDirector.last_execution_bullet_time_sec = 0.0
	var mob_exec_seen: Array[bool] = [false]
	var mob_cb := func(_e: Node, _p: Vector2, _f: int, is_el: bool) -> void:
		if not is_el:
			mob_exec_seen[0] = true
	CombatDirector.elite_executed.connect(mob_cb)
	# First breaker hit (48 poise) leaves 2 poise intact; second hit shatters 50 poise!
	m_exec.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", Vector2(-60.0, CombatArena.FLOOR_Y))
	var poise_after_1 := m_exec.runtime.poise
	var mob_survived_one_heavy := poise_after_1 == 2 and m_exec.runtime.poise_broken_frames == 0
	m_exec.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	var mob_broken := m_exec.runtime.poise == 0 and m_exec.runtime.poise_broken_frames > 0 and m_exec.break_exec_hits == 0
	for _mh in range(6):
		m_exec.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	var mob_alive_6 := m_exec.state != EnemyController.State.DEAD and m_exec.break_exec_hits == 6 and not mob_exec_seen[0]
	var mob_out7 := m_exec.receive_hit(light_eff, 1, &"ground_x3", Vector2(-60.0, CombatArena.FLOOR_Y))
	CombatDirector.elite_executed.disconnect(mob_cb)
	_assert(
		mob_has_poise and mob_survived_one_heavy and mob_broken and mob_alive_6 and bool(mob_out7.get("elite_executed", false))
		and m_exec.state == EnemyController.State.DEAD and m_exec.runtime.hp == 0 and mob_exec_seen[0]
		and CombatDirector.last_execution_bullet_time_sec >= 0.20,
		"Mob StrikerGrunt has 50 poise (48-poise breaker leaves %d) & triggers 7-Hit Poise-Break Execution KO on 7th hit (bt=%.2fs)" % [poise_after_1, CombatDirector.last_execution_bullet_time_sec]
	)

	# T50 (Freestyle Alternating Weave Routes: JKJK, JJKKJ, JJKJK, KJKJ):
	var jk_step2 := graph.find_next_move(&"ground_x1", &"attack_heavy", true, Vector2i.ZERO, 1, true, false)
	var jk_step3 := graph.find_next_move(jk_step2, &"attack_light", true, Vector2i.ZERO, 1, true, false)
	var jk_step4 := graph.find_next_move(jk_step3, &"attack_heavy", true, Vector2i.ZERO, 1, true, false)
	var jjkk_step4 := graph.find_next_move(&"ground_breaker_xxy", &"attack_heavy", true, Vector2i.ZERO, 1, true, false)
	var jjkkj_air := graph.find_next_move(jjkk_step4, &"attack_light", false, Vector2i.ZERO, 1, true, false)
	var jjkkj_gnd := graph.find_next_move(jjkk_step4, &"attack_light", true, Vector2i.ZERO, 1, true, false)
	var kjkj_4 := graph.find_next_move(graph.find_next_move(graph.find_next_move(&"ground_heavy_y", &"attack_light", true, Vector2i.ZERO, 1, true, false), &"attack_heavy", true, Vector2i.ZERO, 1, true, false), &"attack_light", true, Vector2i.ZERO, 1, true, false)
	_assert(
		jk_step2 == &"ground_launcher_xy" and jk_step3 == &"ground_x3" and jk_step4 == &"ground_flurry_xxxy"
		and jjkk_step4 == &"ground_breaker_y2" and jjkkj_air == &"air_x1" and jjkkj_gnd == &"ground_x4"
		and kjkj_4 == &"ground_x4",
		"Freestyle alternating weave combos route cleanly: JKJK (%s->%s->%s), JJKKJ (%s->%s/%s), KJKJ (->%s)" % [
			jk_step2, jk_step3, jk_step4, jjkk_step4, jjkkj_air, jjkkj_gnd, kjkj_4
		]
	)

	# T51 (Mid-Combo Hold-K Charge Chains: JJ + Hold K -> Tap K & JJJ + Hold K):
	_arena.reset_arena(1)
	await _step_frames(2)
	var d_chg := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	d_chg.global_position = Vector2(85.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	d_chg.reset_physics_interpolation()
	# Execute J -> J -> Hold K (14f mid-combo accelerated charge!) -> Release K -> Tap K!
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(6)
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(6)
	_player.inject_test_input(&"attack_heavy", Vector2i(1, 0), 0.0, true)
	await _step_frames(14)
	_player.set_test_axes(0.0, Vector2i(1, 0), false)
	var saw_mid_iaido := false
	var saw_aftershock := false
	for cf in range(28):
		await _step_frames(1)
		if _player.current_move != null and _player.current_move.move_id == &"ground_iaido_hold_y":
			saw_mid_iaido = true
			if _player.move_frame == 10:
				_player.inject_test_input(&"attack_heavy", Vector2i(1, 0))
		if _player.current_move != null and _player.current_move.move_id == &"iaido_aftershock":
			saw_aftershock = true
	_assert(
		saw_mid_iaido and saw_aftershock,
		"Mid-combo JJ + Hold K -> Tap K smoothly chains Charged Iaido -> Aftershock (iaido=%s, aftershock=%s)" % [
			saw_mid_iaido, saw_aftershock
		]
	)

	# Also verify J -> J -> J -> Hold K -> Release triggers Charged Iaido mid-flurry!
	_arena.reset_arena(1)
	await _step_frames(2)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(6)
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(6)
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	await _step_frames(6)
	_player.inject_test_input(&"attack_heavy", Vector2i(1, 0), 0.0, true)
	await _step_frames(14)
	_player.set_test_axes(0.0, Vector2i(1, 0), false)
	var saw_jjj_iaido := false
	for _cf in range(12):
		await _step_frames(1)
		if _player.current_move != null and _player.current_move.move_id == &"ground_iaido_hold_y":
			saw_jjj_iaido = true
			break
	_assert(saw_jjj_iaido, "Mid-combo JJJ + Hold K -> Release unleashes Charged Iaido cleanly")

	# T52 (Dynamic 7-Track BGM System: Load Audit, Wave/Room Routing, Manual Cycle & Mute):
	var bgm: BgmPlayer = _arena.bgm_player
	var bgm_audit: Dictionary = bgm.get_bgm_audit() if bgm != null else {}
	var bgm_loaded_ok: bool = bgm != null and bgm.process_mode == Node.PROCESS_MODE_ALWAYS \
		and int(bgm_audit.get("loaded", 0)) == 7 and int(bgm_audit.get("expected", 0)) == 7 \
		and (bgm_audit.get("missing", []) as Array).is_empty()
	bgm.clear_manual_override()
	bgm.play_for_wave(1)
	var bgm_w1 := bgm.current_track_id
	bgm.play_for_wave(5, 1)
	var bgm_g1 := bgm.current_track_id
	bgm.play_for_wave(5, 2)
	var bgm_g2 := bgm.current_track_id
	bgm.play_for_wave(5, 3)
	var bgm_g3 := bgm.current_track_id
	bgm.play_for_wave(6)
	var bgm_w6 := bgm.current_track_id
	bgm.play_for_chapter_room(0)
	var bgm_r0 := bgm.current_track_id
	bgm.play_for_chapter_room(2)
	var bgm_r2 := bgm.current_track_id
	bgm.play_for_chapter_room(14)
	var bgm_r5 := bgm.current_track_id
	var cycled_id := bgm.cycle_track(1)
	var locked_by_manual := bgm.manual_override and cycled_id != bgm_r5
	bgm.play_for_wave(1)
	var respected_override := bgm.current_track_id == cycled_id
	bgm.clear_manual_override()
	var muted_on := bgm.toggle_mute()
	var muted_off := not bgm.toggle_mute()
	_assert(
		bgm_loaded_ok and bgm_w1 == &"practice_suzhou"
		and bgm_g1 == &"duel_ink" and bgm_g2 == &"duel_ink" and bgm_g3 == &"duel_ink"
		and bgm_w6 == &"sky_ribbon"
		and bgm_r0 == &"practice_suzhou" and bgm_r2 == &"practice_suzhou" and bgm_r5 == &"boss_bloom"
		and locked_by_manual and respected_override and muted_on and muted_off,
		"7-track steady BGM loads 7/7 OGGs, keeps gauntlet/chapter rooms uninterrupted, and locks manual choice (loaded=%s/%s)" % [
			bgm_audit.get("loaded", 0), bgm_audit.get("expected", 0)
		]
	)

	# T53 (Game Feel: Late-Telegraph Perfect Dodge -> 0.56s Bullet-Time without Banner Text + Instant Counter Release + Startup Feint Dash-Cancel):
	_arena.reset_arena(2)
	await _step_frames(2)
	var g_pd := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	g_pd.global_position = Vector2(68.0, CombatArena.FLOOR_Y)
	g_pd.runtime.facing = -1
	_player.reset_physics_interpolation()
	g_pd.reset_physics_interpolation()
	_arena.floating_text.clear_all()
	g_pd._start_enemy_attack()
	g_pd._state_frame = g_pd.telegraph_frames - 2
	CombatDirector.last_perfect_dodge_bullet_time_sec = 0.0
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(2)
	var pd_entered := _player.state == PlayerController.State.PERFECT_DODGE_WINDOW \
		and CombatDirector.last_perfect_dodge_bullet_time_sec >= 0.50 \
		and Engine.time_scale <= 0.20 \
		and _arena.floating_text._items.is_empty()
	_player.inject_test_input(&"attack_light")
	await _step_frames(2)
	var pd_counter_snapped := _player.current_move != null and _player.current_move.move_id == &"flash_counter" and is_equal_approx(Engine.time_scale, 1.0)
	# Also verify Startup Feint Dash-Cancel: pressing Dash on frame 2 of heavy startup cancels cleanly into DASH!
	_arena.reset_arena(1)
	await _step_frames(2)
	_player.inject_test_input(&"attack_heavy", Vector2i(1, 0))
	await _step_frames(2)
	var in_heavy_startup := _player.state == PlayerController.State.ATTACK_STARTUP
	_player.inject_test_input(&"dash", Vector2i(-1, 0))
	await _step_frames(2)
	var feint_dashed := in_heavy_startup and _player.state == PlayerController.State.DASH
	_assert(
		pd_entered and pd_counter_snapped and feint_dashed,
		"Perfect Dodge triggers 0.56s bullet-time with zero text banner, counter snaps time back, and early startup feint-dash works (pd=%s, snap=%s, feint=%s)" % [
			pd_entered, pd_counter_snapped, feint_dashed
		]
	)

	# T54 (Zero-Stat Skill Tree Gating, Prop One-Time Consumable Drops & Boss Relic Item):
	ProgressionManager.reset_for_tests()
	ProgressionManager.enforce_skill_tree = true
	var jjjk_locked_lv1 := graph.find_next_move(&"ground_x3", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &""
	var base_jk_open := graph.find_next_move(&"ground_x1", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_launcher_xy"
	var cant_skip_tier := not ProgressionManager.unlock_node(&"node_flurry_2")
	var xp_res := ProgressionManager.grant_xp(200) # 80 + 100 => Lv.3, 2 Move Points!
	var learned_t1 := ProgressionManager.unlock_node(&"node_flurry_1")
	var learned_t2 := ProgressionManager.unlock_node(&"node_flurry_2")
	var jjjk_unlocked := graph.find_next_move(&"ground_x3", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &"ground_flurry_xxxy"
	var respec_pts := ProgressionManager.respec_tree()
	var jjjk_relocked := graph.find_next_move(&"ground_x3", &"attack_heavy", true, Vector2i.ZERO, 1, true, false) == &""
	ProgressionManager.enforce_skill_tree = false
	_assert(
		jjjk_locked_lv1 and base_jk_open and cant_skip_tier and bool(xp_res["leveled_up"])
		and learned_t1 and learned_t2 and jjjk_unlocked and respec_pts == 2 and jjjk_relocked,
		"Zero-stat Skill Tree gates J·J·J·K until Tier1->Tier2 learned and supports free respec (pts=%d)" % respec_pts
	)

	# T55 (Scene Prop One-Time Drops + Auto-Fallback + Boss Relic Warden Bell Super-Armor):
	ProgressionManager.reset_for_tests()
	_arena.reset_arena(1)
	await _step_frames(2)
	var lp_prop := _arena.prop_container.get_child(0) as BreakableProp
	lp_prop.take_hit(2, 1)
	var dropped_bomb := ProgressionManager.get_item_charges(&"item_lantern_bomb") == 1
	ProgressionManager.set_equipped_item(&"item_lantern_bomb")
	_player.inject_test_input(&"skill_i", Vector2i(1, 0))
	await _step_frames(3)
	var consumed_and_fallback := ProgressionManager.get_item_charges(&"item_lantern_bomb") == 0 and ProgressionManager.equipped_item_id == &"item_tea_elixir"
	# Boss Relic: Warden Bell grants 6s Super-Armor + 50% DR!
	var boss_drop := ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.WARDEN)
	var has_bell := StringName(boss_drop.get("boss_item_id", &"")) == &"item_boss_warden_bell" and ProgressionManager.is_item_unlocked(&"item_boss_warden_bell")
	ProgressionManager.set_equipped_item(&"item_boss_warden_bell")
	_player.skill_i_cd = 0.0
	_player.runtime.hp = 100
	_player.inject_test_input(&"skill_i", Vector2i(1, 0))
	await _step_frames(3)
	var bell_hit := HitEffectData.new()
	bell_hit.damage = 20
	bell_hit.hitstun_frames = 14
	_player.runtime.invuln_frames = 0
	_player.receive_hit(bell_hit, -1)
	var super_armor_ok := _player.runtime.hp == 90 and _player.state != PlayerController.State.HURT
	ProgressionManager.reset_for_tests()
	_assert(
		dropped_bomb and consumed_and_fallback and has_bell and super_armor_ok,
		"Prop shatters drop one-time Ember Bomb with auto-fallback (%s/%s) & Boss Warden drops Iron Bell granting 50%% DR Super-Armor (%s/%s)" % [
			dropped_bomb, consumed_and_fallback, has_bell, super_armor_ok
		]
	)

	# T56 (Three-Saint Boss Rush): dedicated CC0 Boss templates resized 1:1 to player stature, linear difficulty escalation & enraged combo branches!
	ProgressionManager.reset_for_tests()
	_arena.reset_arena(10)
	await _step_frames(2)
	var rush_warden := _arena.enemy_container.get_child(0) as ChapterBoss
	var rush_ok := _arena.boss_rush_active and _arena.boss_rush_queue == [
		ChapterBoss.Kind.WARDEN, ChapterBoss.Kind.KITE, ChapterBoss.Kind.SWORDMASTER
	]
	var warden_h := rush_warden.get_rendered_height_px() if rush_warden != null else 0.0
	var kite_h := 0.0
	var sword_h := 0.0
	var warden_profile_ok := rush_warden != null and rush_warden.runtime.max_hp == 960 and rush_warden.runtime.max_poise == 185 \
		and rush_warden.sprite_folder_used == "res://assets/sprites/boss_warden" and warden_h >= 92.0 and warden_h <= 104.0 \
		and rush_warden.animator.sprite.texture != null
	var warden_combo_ok := false
	var kite_fan_ok := false
	var kite_dive_ok := false
	var kite_template_ok := false
	var sword_combo_ok := false
	var sword_template_ok := false
	var player_matched_hurtboxes_ok := false
	if rush_warden != null:
		var p_size := _player.hurtbox.get_world_rect().size
		var w_size := rush_warden.hurtbox.get_world_rect().size
		player_matched_hurtboxes_ok = absf(w_size.x - p_size.x) <= 10.0 and absf(w_size.y - p_size.y) <= 10.0
		rush_warden.runtime.hp = rush_warden.runtime.max_hp / 2
		rush_warden._sequence = 0
		_player.global_position = Vector2(rush_warden.global_position.x - 150.0, CombatArena.FLOOR_Y)
		rush_warden._start_enemy_attack()
		warden_combo_ok = rush_warden.is_enraged() and rush_warden.move == ChapterBoss.Move.SWEEP \
			and rush_warden._followups == 1 and rush_warden._followup_move == int(ChapterBoss.Move.HAMMER)
	_arena.reset_arena(12)
	await _step_frames(2)
	var rush_kite := _arena.enemy_container.get_child(0) as ChapterBoss
	if rush_kite != null:
		kite_h = rush_kite.get_rendered_height_px()
		kite_template_ok = rush_kite.sprite_folder_used == "res://assets/sprites/boss_kite" \
			and kite_h >= 92.0 and kite_h <= 104.0 \
			and rush_kite.runtime.max_hp == 1240 and rush_kite.runtime.max_poise == 215 \
			and rush_kite.animator.sprite.texture != null
		rush_kite.runtime.hp = rush_kite.runtime.max_hp / 2
		rush_kite._sequence = 1
		rush_kite._start_enemy_attack()
		rush_kite._fire_projectile()
		await _step_frames(1)
		kite_fan_ok = rush_kite.is_enraged() and rush_kite.move == ChapterBoss.Move.FAN \
			and _arena.projectile_container.get_child_count() == 5
	_arena.reset_arena(12)
	await _step_frames(2)
	rush_kite = _arena.enemy_container.get_child(0) as ChapterBoss
	if rush_kite != null:
		rush_kite.runtime.hp = rush_kite.runtime.max_hp / 2
		rush_kite._sequence = 0
		rush_kite._start_enemy_attack()
		kite_dive_ok = rush_kite.is_enraged() and rush_kite.move == ChapterBoss.Move.DIVE and rush_kite._followups == 2
	_arena.reset_arena(13)
	await _step_frames(2)
	var rush_sword := _arena.enemy_container.get_child(0) as ChapterBoss
	if rush_sword != null:
		sword_h = rush_sword.get_rendered_height_px()
		sword_template_ok = rush_sword.sprite_folder_used == "res://assets/sprites/boss_swordmaster" \
			and sword_h >= 92.0 and sword_h <= 104.0 \
			and rush_sword.runtime.max_hp == 1560 and rush_sword.runtime.max_poise == 250 \
			and rush_sword.animator.sprite.texture != null
		rush_sword.phase = 2
		rush_sword._sequence = 2
		_player.global_position = Vector2(rush_sword.global_position.x - 110.0, CombatArena.FLOOR_Y)
		rush_sword._start_enemy_attack()
		# get_visual_scale() is rendered_height/39 (45px * 2.16 / 39 = 2.49), so this
		# re-checks sword_h above through the same definition rather than a new measurement.
		sword_combo_ok = rush_sword.is_enraged() and rush_sword.move == ChapterBoss.Move.CUT \
			and rush_sword._followups == 2 and rush_sword.get_visual_scale() >= 2.35 and rush_sword.get_visual_scale() <= 2.65
	var linear_escalation_ok := ChapterBoss.get_rush_hp(0, 0) < ChapterBoss.get_rush_hp(1, 1) \
		and ChapterBoss.get_rush_hp(1, 1) < ChapterBoss.get_rush_hp(2, 2) \
		and ChapterBoss.get_rush_poise(0, 0) < ChapterBoss.get_rush_poise(1, 1) \
		and ChapterBoss.get_rush_poise(1, 1) < ChapterBoss.get_rush_poise(2, 2) \
		and ChapterBoss.BASE_COOLDOWN_BY_KIND[0] > ChapterBoss.BASE_COOLDOWN_BY_KIND[1] \
		and ChapterBoss.BASE_COOLDOWN_BY_KIND[1] > ChapterBoss.BASE_COOLDOWN_BY_KIND[2]
	_assert(
		rush_ok and warden_profile_ok and kite_template_ok and sword_template_ok and linear_escalation_ok
		and player_matched_hurtboxes_ok and warden_combo_ok and kite_fan_ok and kite_dive_ok and sword_combo_ok,
		"Boss Rush 1:1 Player-Sized CC0 Templates & Linear Scaling: Warden(960/185)->Kite(1240/215)->Swordmaster(1560/250) Rush(%d->%d->%d), models=%.1f/%.1f/%.1fpx" % [
			ChapterBoss.get_rush_hp(0, 0), ChapterBoss.get_rush_hp(1, 1), ChapterBoss.get_rush_hp(2, 2),
			warden_h, kite_h, sword_h
		]
	)
	ProgressionManager.reset_for_tests()

	# T57 (Ink Scroll domain): score behavior, deterministic sealing, recorder ownership and top-three archive.
	InkGallery.reset_for_tests()
	var sparse_tally := InkTally.new()
	sparse_tally.record_hit(InkTally.HitFamily.LIGHT)
	sparse_tally.max_combo = 1
	var rich_tally := InkTally.new()
	for family in [InkTally.HitFamily.LIGHT, InkTally.HitFamily.HEAVY, InkTally.HitFamily.LAUNCHER, InkTally.HitFamily.AERIAL, InkTally.HitFamily.DASH, InkTally.HitFamily.ARTS]:
		rich_tally.record_hit(family)
	rich_tally.max_combo = 16
	rich_tally.perfect_dodges = 2
	rich_tally.blade_clashes = 2
	rich_tally.projectile_deflects = 1
	rich_tally.executions = 1
	rich_tally.poise_breaks = 2
	var wounded_tally := rich_tally.duplicate_tally()
	wounded_tally.damage_taken = 60
	wounded_tally.damage_events = 3
	var rich_context := {
		"title": "三圣连战 · 墨卷", "subtitle": "铁岳 / 归羽 / 绯月", "outcome": "胜利",
		"victory": true, "mode_id": 10, "gallery_key": "boss_rush", "elapsed": 84.0,
	}
	var rich_doc := InkComposer.compose(rich_tally, rich_context)
	var repeat_doc := InkComposer.compose(rich_tally, rich_context)
	var wounded_doc := InkComposer.compose(wounded_tally, rich_context)
	var parsed_doc: Variant = JSON.parse_string(JSON.stringify(rich_doc.to_dict()))
	var restored_doc := InkScrollDoc.from_dict(parsed_doc as Dictionary)
	var motif_kinds: Array[int] = []
	for motif in rich_doc.motifs:
		motif_kinds.append(int(motif.kind))
	_assert(
		InkComposer.score_tally(sparse_tally) == 30 and InkComposer.grade_for_score(30) == InkScrollDoc.Grade.TRACE
		and InkComposer.score_tally(rich_tally) == 97 and rich_doc.grade_label() == "神品"
		and InkComposer.score_tally(wounded_tally) == 82 and wounded_doc.grade_label() == "妙品"
		and wounded_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.STAIN)
		and not motif_kinds.has(int(InkMotif.Kind.STAIN))
		and motif_kinds.has(int(InkMotif.Kind.BAMBOO)) and motif_kinds.has(int(InkMotif.Kind.MOON))
		and motif_kinds.has(int(InkMotif.Kind.PLUM)) and motif_kinds.has(int(InkMotif.Kind.FEATHER))
		and motif_kinds.has(int(InkMotif.Kind.ROCK)) and motif_kinds.has(int(InkMotif.Kind.WIND)),
		"Ink appraisal rewards varied offense, defense and clean play; wounds add stains and lower 墨保 (sparse=30, rich=97 神品, wounded=82 妙品)"
	)
	_assert(
		rich_doc.seed == repeat_doc.seed and rich_doc.doc_id == repeat_doc.doc_id
		and JSON.stringify(rich_doc.to_dict()) == JSON.stringify(repeat_doc.to_dict())
		and restored_doc.tally.total_hits() == 6 and restored_doc.motifs.size() == rich_doc.motifs.size()
		and restored_doc.grade_label() == "神品" and restored_doc.score == 97 and restored_doc.motifs[0].kind == rich_doc.motifs[0].kind,
		"Identical performance seals identical seed, id and motifs; JSON round-trip preserves the scroll"
	)
	var recorder := InkRecorder.new(_player)
	recorder.begin_new_run()
	var record_target := _arena.enemy_container.get_child(0) as EnemyController
	var sample_effect := HitEffectData.new()
	for move_id: StringName in [&"ground_x1", &"ground_heavy_y", &"ground_launcher_xy", &"air_x2", &"flash_counter", &"ult_ronin_flash"]:
		CombatDirector.hit_resolved.emit(_player, record_target, sample_effect, move_id)
	CombatDirector.hit_resolved.emit(record_target, _player, sample_effect, &"ground_x1")
	CombatDirector.combo_changed.emit(12, "test")
	CombatDirector.perfect_dodge_triggered.emit(_player, record_target)
	CombatDirector.blade_clashed.emit(_player, record_target, Vector2.ZERO)
	CombatDirector.projectile_deflected.emit(_player, record_target, Vector2.ZERO)
	CombatDirector.elite_executed.emit(record_target, Vector2.ZERO, 1, true)
	CombatDirector.poise_broken.emit(record_target, Vector2.ZERO)
	CombatDirector.counter_break_triggered.emit(record_target, Vector2.ZERO)
	CombatDirector.back_break_triggered.emit(record_target, Vector2.ZERO)
	CombatDirector.player_damaged.emit(_player, 17)
	CombatDirector.player_damaged.emit(record_target, 40)
	CombatDirector.enemy_defeated.emit(record_target, Vector2.ZERO)
	var recorded := recorder.get_tally()
	var record_ok := recorded.total_hits() == 6 and recorded.distinct_hit_families() == 6 and recorded.max_combo == 12 \
		and recorded.perfect_dodges == 1 and recorded.blade_clashes == 1 and recorded.projectile_deflects == 1 \
		and recorded.executions == 1 and recorded.poise_breaks == 1 and recorded.counter_breaks == 1 and recorded.back_breaks == 1 \
		and recorded.damage_taken == 17 and recorded.damage_events == 1 and recorded.kills == 1 and recorded.boss_kills == 1
	var sealed_from_recorder := recorder.seal(rich_context)
	CombatDirector.hit_resolved.emit(_player, record_target, sample_effect, &"ground_x1")
	var inert_after_seal := recorder.get_tally().total_hits() == 0
	recorder.begin_new_run()
	CombatDirector.hit_resolved.emit(_player, record_target, sample_effect, &"ground_x1")
	var checkpoint_copy := recorder.snapshot()
	CombatDirector.hit_resolved.emit(_player, record_target, sample_effect, &"ground_heavy_y")
	CombatDirector.player_damaged.emit(_player, 30)
	recorder.restore(checkpoint_copy)
	var restored_tally := recorder.get_tally()
	recorder.dispose()
	_assert(
		record_ok and sealed_from_recorder.tally.total_hits() == 6 and inert_after_seal
		and restored_tally.total_hits() == 1 and restored_tally.damage_taken == 0,
		"InkRecorder owns player-only capture, ignores enemies, stops after seal, and checkpoint restore discards the failed branch (%s, sealed=%d, inert=%s, restored=%d/%d)" % [
			str(recorded.to_dict()), sealed_from_recorder.tally.total_hits(), inert_after_seal, restored_tally.total_hits(), restored_tally.damage_taken
		]
	)
	var archive_ranks: Array[int] = []
	for i in range(4):
		var candidate_tally := rich_tally.duplicate_tally()
		candidate_tally.max_combo = 16 - i * 3
		var candidate_context := rich_context.duplicate(true)
		candidate_context["gallery_key"] = "boss_0"
		candidate_context["mode_id"] = 11
		var candidate_doc := InkComposer.compose(candidate_tally, candidate_context)
		archive_ranks.append(InkGallery.collect(candidate_doc))
	var archived := InkGallery.entries("boss_0")
	InkGallery.reset_for_tests()
	_assert(
		archive_ranks == [1, 2, 3, 0] and archived.size() == 3
		and int(archived[0]["score"]) >= int(archived[1]["score"]) and int(archived[1]["score"]) >= int(archived[2]["score"])
		and not archived.any(func(entry: Dictionary) -> bool: return int(entry["score"]) < 86),
		"InkGallery keeps the top three victory scrolls per key and rejects lower-ranked rolls"
	)

	# Wave 5 share codes (F1): round-trip on the T57 rich doc + rejection matrix + bucket/grade mapping.
	var w5_borrow_recorder := InkRecorder.new(_player)
	w5_borrow_recorder.begin_new_run()
	var w5_enc: Dictionary = InkShareCode.encode(rich_doc, 2)
	var w5_code: String = String(w5_enc.get("code", ""))
	var w5_dec: Dictionary = InkShareCode.decode(w5_code)
	var w5_dec_seed: int = int(w5_dec.get("seed", -1))
	var w5_dec_elapsed: int = int(w5_dec.get("elapsed_sec", -1))
	_assert(
		bool(w5_enc.get("ok", false)) and w5_code.begins_with("MX1-") and w5_code.length() == 25
		and bool(w5_dec.get("ok", false)) and String(w5_dec.get("bucket_key", "")) == "boss_rush"
		and int(w5_dec.get("mode_id", -1)) == rich_doc.mode_id and int(w5_dec.get("score", -1)) == 97
		and int(w5_dec.get("grade", -1)) == int(InkScrollDoc.Grade.DIVINE) and w5_dec_seed == rich_doc.seed
		and w5_dec_elapsed == 84 and int(w5_dec.get("rank", -1)) == 2,
		"W5 share round-trip: code=%s dec(bucket=%s mode=%d score=%d grade=%d seed=%d elapsed=%d rank=%d) vs doc(seed=%d)" % [
			w5_code, String(w5_dec.get("bucket_key", "")), int(w5_dec.get("mode_id", -1)),
			int(w5_dec.get("score", -1)), int(w5_dec.get("grade", -1)), w5_dec_seed, w5_dec_elapsed,
			int(w5_dec.get("rank", -1)), rich_doc.seed
		]
	)
	var w5_grouped: String = InkShareCode.format_code(w5_code)
	var w5_dec_grouped: Dictionary = InkShareCode.decode(w5_grouped)
	var w5_dec_messy: Dictionary = InkShareCode.decode("  " + w5_code.to_lower() + "\t\n")
	_assert(
		bool(w5_dec_grouped.get("ok", false)) and int(w5_dec_grouped.get("seed", -1)) == rich_doc.seed
		and String(w5_dec_grouped.get("bucket_key", "")) == "boss_rush"
		and bool(w5_dec_messy.get("ok", false)) and int(w5_dec_messy.get("seed", -1)) == rich_doc.seed
		and int(w5_dec_messy.get("elapsed_sec", -1)) == 84,
		"W5 share decode accepts grouped/lowercase/whitespace: grouped=%s ok=%s seed=%d messyOk=%s seed=%d" % [
			w5_grouped, str(w5_dec_grouped.get("ok", false)), int(w5_dec_grouped.get("seed", -1)),
			str(w5_dec_messy.get("ok", false)), int(w5_dec_messy.get("seed", -1))
		]
	)
	var w5_err_empty: String = _w5_err(InkShareCode.decode(""))
	var w5_err_long: String = _w5_err(InkShareCode.decode(w5_code + w5_code + w5_code))
	var w5_err_trunc: String = _w5_err(InkShareCode.decode(w5_code.substr(0, w5_code.length() - 1)))
	var w5_err_prefix: String = _w5_err(InkShareCode.decode(_w5_replace_char(w5_code, 0, "Z")))
	_assert(
		w5_err_empty == "empty" and w5_err_long == "too_long" and w5_err_trunc == "bad_length" and w5_err_prefix == "bad_prefix",
		"W5 share rejects empty/too_long/bad_length/bad_prefix: got %s/%s/%s/%s (codes len empty=0 long=%d trunc=%d)" % [
			w5_err_empty, w5_err_long, w5_err_trunc, w5_err_prefix,
			(w5_code + w5_code + w5_code).length(), w5_code.length() - 1
		]
	)

	var w5_err_charset: String = _w5_err(InkShareCode.decode(_w5_replace_char(w5_code, 4, "0")))
	var w5_mid_ch: String = w5_code.substr(14, 1)
	var w5_mid_repl: String = "B" if w5_mid_ch == "A" else "A"
	var w5_err_checksum: String = _w5_err(InkShareCode.decode(_w5_replace_char(w5_code, 14, w5_mid_repl)))
	var w5_last_idx: int = InkShareCode.BASE32_ALPHABET.find(w5_code.substr(w5_code.length() - 1, 1))
	var w5_pad_code: String = _w5_replace_char(w5_code, w5_code.length() - 1, InkShareCode.BASE32_ALPHABET.substr(w5_last_idx ^ 1, 1))
	var w5_err_pad: String = _w5_err(InkShareCode.decode(w5_pad_code))
	var w5_err_grade: String = _w5_err(InkShareCode.decode(_w5_craft_code(rich_doc.seed, 1, 1)))
	var w5_err_rank: String = _w5_err(InkShareCode.decode(_w5_craft_code(rich_doc.seed, 3, 4)))
	var w5_bad_ctx: Dictionary = rich_context.duplicate(true)
	w5_bad_ctx["gallery_key"] = "no_such_bucket_xyz"
	var w5_bad_doc := InkComposer.compose(rich_tally, w5_bad_ctx)
	var w5_bad_enc: Dictionary = InkShareCode.encode(w5_bad_doc, 0)
	var w5_err_bucket: String = String(w5_bad_enc.get("error", "<none>"))
	_assert(
		w5_err_charset == "bad_charset" and w5_err_checksum == "checksum_mismatch"
		and w5_err_pad == "corrupt" and w5_err_grade == "corrupt" and w5_err_rank == "corrupt"
		and w5_err_bucket == "unknown_bucket" and not bool(w5_bad_enc.get("ok", true)),
		"W5 share rejects charset/checksum/pad/grade/rank/bucket: %s/%s/%s/%s/%s/%s (padCode=%s)" % [
			w5_err_charset, w5_err_checksum, w5_err_pad, w5_err_grade, w5_err_rank, w5_err_bucket, w5_pad_code
		]
	)
	var w5_pseudo_ctx: Dictionary = rich_context.duplicate(true)
	w5_pseudo_ctx["gallery_key"] = ""
	w5_pseudo_ctx["title"] = "伪桶练习 · 墨卷"
	var w5_pseudo_doc := InkComposer.compose(rich_tally, w5_pseudo_ctx)
	var w5_pseudo_enc: Dictionary = InkShareCode.encode(w5_pseudo_doc, 0)
	var w5_pseudo_dec: Dictionary = InkShareCode.decode(String(w5_pseudo_enc.get("code", "")))
	_assert(
		InkShareCode.bucket_index_of("") == 10 and InkShareCode.bucket_index_of("boss_rush") == 0
		and InkShareCode.bucket_index_of("trial_arrow_rain") == 5
		and InkShareCode.bucket_key_at(0) == "boss_rush" and InkShareCode.bucket_key_at(5) == "trial_arrow_rain"
		and InkShareCode.bucket_key_at(10) == "__practice__" and InkShareCode.bucket_key_at(11) == "trial_wuchang" and InkShareCode.bucket_key_at(12) == "" and InkShareCode.bucket_key_at(-1) == ""
		and InkShareCode.grade_for_score(54) == int(InkScrollDoc.Grade.TRACE)
		and InkShareCode.grade_for_score(55) == int(InkScrollDoc.Grade.SKILLED)
		and InkShareCode.grade_for_score(69) == int(InkScrollDoc.Grade.SKILLED)
		and InkShareCode.grade_for_score(70) == int(InkScrollDoc.Grade.EXQUISITE)
		and InkShareCode.grade_for_score(84) == int(InkScrollDoc.Grade.EXQUISITE)
		and InkShareCode.grade_for_score(85) == int(InkScrollDoc.Grade.DIVINE)
		and bool(w5_pseudo_dec.get("ok", false)) and String(w5_pseudo_dec.get("bucket_key", "")) == "__practice__",
		"W5 share buckets/grades: idx(empty)=%d key0=%s key5=%s key10=%s grades54/55/69/70/84/85=%d/%d/%d/%d/%d/%d pseudo=%s" % [
			InkShareCode.bucket_index_of(""), InkShareCode.bucket_key_at(0), InkShareCode.bucket_key_at(5),
			InkShareCode.bucket_key_at(10), InkShareCode.grade_for_score(54), InkShareCode.grade_for_score(55),
			InkShareCode.grade_for_score(69), InkShareCode.grade_for_score(70), InkShareCode.grade_for_score(84),
			InkShareCode.grade_for_score(85), String(w5_pseudo_dec.get("bucket_key", ""))
		]
	)
	InkGallery.reset_for_tests()
	var w5_same_ctx_a: Dictionary = rich_context.duplicate(true)
	w5_same_ctx_a["gallery_key"] = "boss_1"
	w5_same_ctx_a["title"] = "同分甲 · 墨卷"
	var w5_same_ctx_b: Dictionary = rich_context.duplicate(true)
	w5_same_ctx_b["gallery_key"] = "boss_1"
	w5_same_ctx_b["title"] = "同分乙 · 墨卷"
	var w5_same_doc_a := InkComposer.compose(rich_tally, w5_same_ctx_a)
	var w5_same_doc_b := InkComposer.compose(rich_tally, w5_same_ctx_b)
	var w5_rank_a: int = InkGallery.collect(w5_same_doc_a)
	var w5_rank_b: int = InkGallery.collect(w5_same_doc_b)
	var w5_same_entries: Array = InkGallery.entries("boss_1")
	var w5_same_id0: String = String((w5_same_entries[0] as Dictionary).get("doc_id", "")) if w5_same_entries.size() > 0 else ""
	var w5_same_id1: String = String((w5_same_entries[1] as Dictionary).get("doc_id", "")) if w5_same_entries.size() > 1 else ""
	var w5_same_sc0: int = int((w5_same_entries[0] as Dictionary).get("score", -1)) if w5_same_entries.size() > 0 else -1
	var w5_same_sc1: int = int((w5_same_entries[1] as Dictionary).get("score", -1)) if w5_same_entries.size() > 1 else -1
	_assert(
		w5_same_doc_a.score == w5_same_doc_b.score and w5_same_doc_a.doc_id != w5_same_doc_b.doc_id
		and w5_rank_a >= 1 and w5_rank_b >= 1 and w5_same_entries.size() == 2 and w5_same_sc0 == w5_same_sc1
		and w5_same_id0 < w5_same_id1
		and ((w5_same_id0 == w5_same_doc_a.doc_id and w5_same_id1 == w5_same_doc_b.doc_id)
			or (w5_same_id0 == w5_same_doc_b.doc_id and w5_same_id1 == w5_same_doc_a.doc_id)),
		"W5 share same-score stable key: scores=%d/%d ids=%s/%s entries=%s/%s (doc_id asc)" % [
			w5_same_doc_a.score, w5_same_doc_b.score, w5_same_doc_a.doc_id, w5_same_doc_b.doc_id, w5_same_id0, w5_same_id1
		]
	)
	InkGallery.reset_for_tests()

	# W5-T58 引锤 (F2): real Warden HAMMER (sequence slot 1) smashing the +250 oil brazier via _start_enemy_attack.
	_arena.reset_arena(11)
	await _step_frames(2)
	w5_borrow_recorder.begin_new_run()
	var w5_hammer_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var w5_brazier: BreakableProp = null
	for w5_child: Node in _arena.prop_container.get_children():
		if w5_child is BreakableProp:
			var w5_prop := w5_child as BreakableProp
			if w5_prop.prop_kind == BreakableProp.PropKind.OIL_BRAZIER and w5_prop.global_position.x > 0.0:
				w5_brazier = w5_prop
				break
	var w5_hammer_poise0: int = w5_hammer_boss.runtime.poise
	w5_hammer_boss.set_depth_z(0.0)
	w5_hammer_boss.global_position = Vector2(w5_brazier.global_position.x - 120.0, CombatArena.FLOOR_Y)
	w5_hammer_boss.velocity = Vector2.ZERO
	w5_hammer_boss.runtime.invuln_frames = 0
	w5_hammer_boss.reset_physics_interpolation()
	_player.global_position = Vector2(w5_hammer_boss.global_position.x + 80.0, CombatArena.FLOOR_Y)
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_hammer_boss._sequence = 1
	w5_hammer_boss._start_enemy_attack()
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	await _step_frames(w5_hammer_boss.telegraph_frames + 4)
	var w5_hammer_drop: int = w5_hammer_poise0 - w5_hammer_boss.runtime.poise
	var w5_hammer_tally: int = w5_borrow_recorder.get_tally().hammer_ignites
	_assert(
		w5_hammer_boss.move == ChapterBoss.Move.HAMMER and w5_brazier.broken
		and _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0) == 1
		and _w5_zone_count(int(HazardZone.Allegiance.ENEMY), 156.0) == 0
		and w5_hammer_drop >= 28 and w5_hammer_tally == 1,
		"W5-T58 hammer ignite: move=%d broken=%s neutral220=%d enemy156=%d poise %d->%d (drop=%d, expect >=28) hammer_ignites=%d" % [
			int(w5_hammer_boss.move), str(w5_brazier.broken),
			_w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0), _w5_zone_count(int(HazardZone.Allegiance.ENEMY), 156.0),
			w5_hammer_poise0, w5_hammer_boss.runtime.poise, w5_hammer_drop, w5_hammer_tally
		]
	)
	var w5_neutral_before2: int = _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0)
	w5_hammer_boss.runtime.invuln_frames = 0
	w5_hammer_boss.global_position = Vector2(w5_brazier.global_position.x - 120.0, CombatArena.FLOOR_Y)
	w5_hammer_boss.velocity = Vector2.ZERO
	w5_hammer_boss.reset_physics_interpolation()
	_player.global_position = Vector2(w5_hammer_boss.global_position.x + 80.0, CombatArena.FLOOR_Y)
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_hammer_boss._sequence = 1
	w5_hammer_boss._start_enemy_attack()
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	await _step_frames(w5_hammer_boss.telegraph_frames + 4)
	_assert(
		w5_brazier.broken and w5_borrow_recorder.get_tally().hammer_ignites == 1
		and _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0) == 1
		and _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0) == w5_neutral_before2,
		"W5-T58 same brazier re-hammer: broken=%s hammer_ignites=%d neutral220=%d (before=%d, no double count)" % [
			str(w5_brazier.broken), w5_borrow_recorder.get_tally().hammer_ignites,
			_w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0), w5_neutral_before2
		]
	)

	# W5-T58 empty hammer negative: same HAMMER swing with no prop in reach keeps enemy scorch only.
	_arena.reset_arena(11)
	await _step_frames(2)
	w5_borrow_recorder.begin_new_run()
	var w5_empty_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	w5_empty_boss.set_depth_z(0.0)
	w5_empty_boss.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	w5_empty_boss.velocity = Vector2.ZERO
	w5_empty_boss.runtime.invuln_frames = 0
	w5_empty_boss.reset_physics_interpolation()
	_player.global_position = Vector2(80.0, CombatArena.FLOOR_Y)
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_empty_boss._sequence = 1
	w5_empty_boss._start_enemy_attack()
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	await _step_frames(w5_empty_boss.telegraph_frames + 4)
	_assert(
		w5_empty_boss.move == ChapterBoss.Move.HAMMER
		and _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0) == 0
		and _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 156.0) == 0
		and _w5_zone_count(int(HazardZone.Allegiance.ENEMY), 156.0) == 1
		and w5_borrow_recorder.get_tally().hammer_ignites == 0,
		"W5-T58 empty hammer: neutral220=%d neutral156=%d enemy156=%d hammer_ignites=%d (scorch kept, no borrow)" % [
			_w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0), _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 156.0),
			_w5_zone_count(int(HazardZone.Allegiance.ENEMY), 156.0), w5_borrow_recorder.get_tally().hammer_ignites
		]
	)
	# W5-T58 lantern branch: +28 shatter burst preserved plus the extra -12 borrow chip.
	# The burst's receive_hit passes attacker_pos=ZERO, which EnemyController treats as
	# struck-from-behind when hit_dir matches boss facing, so the burst lands at 2.0x (56).
	_arena.reset_arena(11)
	await _step_frames(2)
	w5_borrow_recorder.begin_new_run()
	var w5_lantern_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var w5_lantern := BreakableProp.new()
	w5_lantern.prop_kind = BreakableProp.PropKind.LANTERN_PILLAR
	w5_lantern.depth_z = 0.0
	_arena.prop_container.add_child(w5_lantern)
	w5_lantern.global_position = Vector2(120.0, CombatArena.FLOOR_Y)
	w5_lantern.reset_physics_interpolation()
	var w5_lantern_poise0: int = w5_lantern_boss.runtime.poise
	w5_lantern_boss.set_depth_z(0.0)
	w5_lantern_boss.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	w5_lantern_boss.velocity = Vector2.ZERO
	w5_lantern_boss.runtime.invuln_frames = 0
	w5_lantern_boss.reset_physics_interpolation()
	_player.global_position = Vector2(80.0, CombatArena.FLOOR_Y)
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_lantern_boss._sequence = 1
	w5_lantern_boss._start_enemy_attack()
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	await _step_frames(w5_lantern_boss.telegraph_frames + 4)
	var w5_lantern_drop: int = w5_lantern_poise0 - w5_lantern_boss.runtime.poise
	_assert(
		w5_lantern.broken and w5_lantern_drop == 68 and w5_borrow_recorder.get_tally().hammer_ignites == 1,
		"W5-T58 hammer lantern: broken=%s poise %d->%d (drop=%d, expect 28 burst x2.0 back-break + 12 borrow) hammer_ignites=%d" % [
			str(w5_lantern.broken), w5_lantern_poise0, w5_lantern_boss.runtime.poise, w5_lantern_drop,
			w5_borrow_recorder.get_tally().hammer_ignites
		]
	)

	# W5-T58 invulnerable-period shatter: borrow fire and tally still land, the immediate -18 chip is guard-swallowed.
	_arena.reset_arena(11)
	await _step_frames(2)
	w5_borrow_recorder.begin_new_run()
	var w5_inv_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var w5_inv_brazier: BreakableProp = null
	for w5_inv_child: Node in _arena.prop_container.get_children():
		if w5_inv_child is BreakableProp:
			var w5_inv_prop := w5_inv_child as BreakableProp
			if w5_inv_prop.prop_kind == BreakableProp.PropKind.OIL_BRAZIER and w5_inv_prop.global_position.x > 0.0:
				w5_inv_brazier = w5_inv_prop
				break
	var w5_inv_poise0: int = w5_inv_boss.runtime.poise
	w5_inv_boss.set_depth_z(0.0)
	w5_inv_boss.global_position = Vector2(w5_inv_brazier.global_position.x - 120.0, CombatArena.FLOOR_Y)
	w5_inv_boss.velocity = Vector2.ZERO
	w5_inv_boss.runtime.invuln_frames = 600
	w5_inv_boss.reset_physics_interpolation()
	_player.global_position = Vector2(w5_inv_boss.global_position.x + 80.0, CombatArena.FLOOR_Y)
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_inv_boss._sequence = 1
	w5_inv_boss._start_enemy_attack()
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.reset_physics_interpolation()
	await _step_frames(w5_inv_boss.telegraph_frames + 4)
	_assert(
		w5_inv_brazier.broken and _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0) == 1
		and w5_inv_boss.runtime.poise == w5_inv_poise0 and w5_inv_boss.runtime.invuln_frames > 0
		and w5_borrow_recorder.get_tally().hammer_ignites == 1,
		"W5-T58 invuln shatter: broken=%s neutral220=%d poise %d->%d (chip swallowed) invuln=%d hammer_ignites=%d" % [
			str(w5_inv_brazier.broken), _w5_zone_count(int(HazardZone.Allegiance.NEUTRAL), 220.0),
			w5_inv_poise0, w5_inv_boss.runtime.poise, w5_inv_boss.runtime.invuln_frames,
			w5_borrow_recorder.get_tally().hammer_ignites
		]
	)

	# W5-T59 踏羽 (F2): a deflected Kite feather dart striking the Kite leaves a FeatherStep perch.
	_arena.reset_arena(12)
	await _step_frames(2)
	w5_borrow_recorder.begin_new_run()
	var w5_kite := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_kite.set_depth_z(0.0)
	w5_kite.runtime.invuln_frames = 0
	var w5_dart := Projectile.new()
	w5_dart.kind = Projectile.Kind.FEATHER_DART
	w5_dart.velocity = Vector2(-600.0, 0.0)
	w5_dart.damage = 12
	w5_dart.owner_enemy = w5_kite
	w5_dart.target_player = _player
	w5_dart.enemy_container = _arena.enemy_container
	w5_dart.prop_container = _arena.prop_container
	w5_dart.slash_vfx = _arena.slash_vfx
	w5_dart.depth_z = 0.0
	w5_dart.global_position = w5_kite.global_position + Vector2(-60.0, -20.0)
	_arena.projectile_container.add_child(w5_dart)
	var w5_deflected_spawn: bool = w5_dart.deflect_by_player(_player)
	for _w5_wait in range(24):
		await _step_frames(1)
		if _w5_feather_alive_count() > 0 or not is_instance_valid(w5_dart):
			break
	var w5_step: FeatherStep = null
	if _arena.feather_step_container.get_child_count() > 0:
		w5_step = _arena.feather_step_container.get_child(0) as FeatherStep
	var w5_step_pos: Vector2 = w5_step.global_position if w5_step != null else Vector2.ZERO
	var w5_step_owner_ok: bool = w5_step != null and w5_step.source_boss == w5_kite
	_assert(
		w5_deflected_spawn and _w5_feather_alive_count() == 1 and w5_step != null
		and w5_step_owner_ok and not w5_step.consumed,
		"W5-T59 feather generation: deflected=%s alive=%d stepPos=%s ownerIsKite=%s consumed=%s (kite=%s)" % [
			str(w5_deflected_spawn), _w5_feather_alive_count(), str(w5_step_pos), str(w5_step_owner_ok),
			str(w5_step.consumed if w5_step != null else true), str(w5_kite.global_position)
		]
	)
	# W5-T59 consume: falling onto the perch with spent air quotas rebounds, refreshes quotas, clears air combo.
	var w5_consumed_ok: bool = false
	var w5_after_vy: float = 999.0
	var w5_after_dash: int = -1
	var w5_after_jumps: int = -1
	var w5_after_combo: bool = true
	var w5_after_invuln: int = 0
	var w5_feather_tally: int = 0
	if w5_step != null:
		w5_borrow_recorder.begin_new_run()
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(w5_step_pos.x, w5_step_pos.y - 10.0)
		_player.velocity = Vector2(0.0, 200.0)
		_player.runtime.is_grounded = false
		_player._grounded_25d = false
		_player.runtime.air_combo_used = true
		_player.runtime.air_dash_remaining = 0
		_player.runtime.air_jumps_remaining = 0
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.AIR_FALL
		_player.reset_physics_interpolation()
		await _step_frames(3)
		var w5_max_air: int = _player.get_max_air_actions()
		w5_after_vy = _player.velocity.y
		w5_after_dash = _player.runtime.air_dash_remaining
		w5_after_jumps = _player.runtime.air_jumps_remaining
		w5_after_combo = _player.runtime.air_combo_used
		w5_after_invuln = _player.runtime.invuln_frames
		w5_feather_tally = w5_borrow_recorder.get_tally().feather_steps
		w5_consumed_ok = (not is_instance_valid(w5_step) or w5_step.consumed) and _player.velocity.y < 0.0 and w5_after_dash == w5_max_air \
			and w5_after_jumps == w5_max_air and not w5_after_combo and w5_after_invuln > 0 and w5_feather_tally == 1
	_assert(
		w5_consumed_ok,
		"W5-T59 feather consume: vy=%.1f (expect <0) dash=%d jumps=%d (max=%d) air_combo_used=%s invuln=%d feather_steps=%d" % [
			w5_after_vy, w5_after_dash, w5_after_jumps, _player.get_max_air_actions(), str(w5_after_combo), w5_after_invuln, w5_feather_tally
		]
	)

	# W5-T59 generation negatives: reflected ARROW (wrong kind) and reflected feather owned by a non-Kite leave nothing.
	_arena.reset_arena(12)
	await _step_frames(2)
	var w5_neg_kite := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.runtime.invuln_frames = 600
	_player.reset_physics_interpolation()
	w5_neg_kite.set_depth_z(0.0)
	w5_neg_kite.runtime.invuln_frames = 0
	var w5_arrow := Projectile.new()
	w5_arrow.kind = Projectile.Kind.ARROW
	w5_arrow.velocity = Vector2(-600.0, 0.0)
	w5_arrow.damage = 12
	w5_arrow.owner_enemy = w5_neg_kite
	w5_arrow.target_player = _player
	w5_arrow.enemy_container = _arena.enemy_container
	w5_arrow.prop_container = _arena.prop_container
	w5_arrow.slash_vfx = _arena.slash_vfx
	w5_arrow.depth_z = 0.0
	w5_arrow.global_position = w5_neg_kite.global_position + Vector2(-60.0, -20.0)
	_arena.projectile_container.add_child(w5_arrow)
	var w5_arrow_deflected: bool = w5_arrow.deflect_by_player(_player)
	for _w5_aw in range(24):
		await _step_frames(1)
		if not is_instance_valid(w5_arrow):
			break
	var w5_steps_after_arrow: int = _w5_feather_alive_count()
	var w5_dummy := _arena._spawn_enemy(EnemyController.Archetype.TRAINING_DUMMY, Vector2(-120.0, CombatArena.FLOOR_Y))
	w5_dummy.set_depth_z(0.0)
	w5_dummy.velocity = Vector2.ZERO
	w5_dummy.runtime.invuln_frames = 0
	w5_dummy.reset_physics_interpolation()
	await _step_frames(1)
	var w5_dart2 := Projectile.new()
	w5_dart2.kind = Projectile.Kind.FEATHER_DART
	w5_dart2.velocity = Vector2(-600.0, 0.0)
	w5_dart2.damage = 12
	w5_dart2.owner_enemy = w5_dummy
	w5_dart2.target_player = _player
	w5_dart2.enemy_container = _arena.enemy_container
	w5_dart2.prop_container = _arena.prop_container
	w5_dart2.slash_vfx = _arena.slash_vfx
	w5_dart2.depth_z = 0.0
	w5_dart2.global_position = w5_dummy.global_position + Vector2(-60.0, -40.0)
	_arena.projectile_container.add_child(w5_dart2)
	var w5_dart2_deflected: bool = w5_dart2.deflect_by_player(_player)
	for _w5_dw in range(24):
		await _step_frames(1)
		if not is_instance_valid(w5_dart2):
			break
	_assert(
		w5_arrow_deflected and w5_dart2_deflected and w5_steps_after_arrow == 0
		and _w5_feather_alive_count() == 0,
		"W5-T59 wrong-kind/owner negatives: arrowDeflected=%s stepsAfterArrow=%d featherDeflected=%s stepsAfterFeather=%d" % [
			str(w5_arrow_deflected), w5_steps_after_arrow, str(w5_dart2_deflected), _w5_feather_alive_count()
		]
	)

	# W5-T59 consume negatives: rising pass-through and grounded walk-over never consume a perch.
	_arena._spawn_feather_step_at(Vector2(-200.0, CombatArena.FLOOR_Y - 160.0), 0.0, w5_neg_kite)
	await _step_frames(1)
	var w5_rise_step := _arena.feather_step_container.get_child(_arena.feather_step_container.get_child_count() - 1) as FeatherStep
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(-200.0, w5_rise_step.global_position.y + 8.0)
	_player.velocity = Vector2(0.0, -655.0)
	_player.runtime.is_grounded = false
	_player._grounded_25d = false
	_player.runtime.invuln_frames = 600
	_player.state = PlayerController.State.JUMP_RISE
	_player.reset_physics_interpolation()
	await _step_frames(3)
	var w5_rise_vy: float = _player.velocity.y
	var w5_rise_consumed: bool = w5_rise_step.consumed
	_arena._spawn_feather_step_at(Vector2(0.0, CombatArena.FLOOR_Y - 8.0), 0.0, w5_neg_kite)
	await _step_frames(1)
	var w5_ground_step := _arena.feather_step_container.get_child(_arena.feather_step_container.get_child_count() - 1) as FeatherStep
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.runtime.is_grounded = true
	_player._grounded_25d = true
	_player.reset_physics_interpolation()
	await _step_frames(3)
	_assert(
		not w5_rise_consumed and not w5_ground_step.consumed,
		"W5-T59 rising/grounded negatives: riseConsumed=%s (vy %.1f->%.1f) groundConsumed=%s grounded=%s" % [
			str(w5_rise_consumed), -655.0, w5_rise_vy, str(w5_ground_step.consumed), str(_player.runtime.is_grounded)
		]
	)
	# W5-T59 depth negative: falling through the perch rect on the wrong depth lane (dz=60 > 42) never consumes.
	_arena._spawn_feather_step_at(Vector2(200.0, CombatArena.FLOOR_Y - 160.0), 0.0, w5_neg_kite)
	await _step_frames(1)
	var w5_depth_step := _arena.feather_step_container.get_child(_arena.feather_step_container.get_child_count() - 1) as FeatherStep
	_player.set_depth_z(60.0)
	_player.global_position = Vector2(200.0, w5_depth_step.global_position.y - 6.0)
	_player.velocity = Vector2(0.0, 200.0)
	_player.runtime.is_grounded = false
	_player._grounded_25d = false
	_player.state = PlayerController.State.AIR_FALL
	_player.reset_physics_interpolation()
	await _step_frames(3)
	_assert(
		not w5_depth_step.consumed,
		"W5-T59 depth negative: consumed=%s playerZ=%.1f stepZ=%.1f (dz60 > band42)" % [
			str(w5_depth_step.consumed), _player.depth_z, w5_depth_step.depth_z
		]
	)
	# W5-T59 expiry + concurrency cap (240f lifetime; FIFO eviction above 6 living perches).
	_arena._spawn_feather_step_at(Vector2(-300.0, CombatArena.FLOOR_Y - 160.0), 0.0, w5_neg_kite)
	await _step_frames(1)
	var w5_old_step := _arena.feather_step_container.get_child(_arena.feather_step_container.get_child_count() - 1) as FeatherStep
	w5_old_step._age_frames = FeatherStep.LIFETIME_FRAMES - 1
	await _step_frames(3)
	var w5_expired_ok: bool = not is_instance_valid(w5_old_step)
	_arena.reset_arena(12)
	await _step_frames(2)
	var w5_cap_kite := _arena.enemy_container.get_child(0) as ChapterBoss
	var w5_first_step: FeatherStep = null
	for w5_i in range(7):
		_arena._spawn_feather_step_at(Vector2(-300.0 + float(w5_i) * 100.0, CombatArena.FLOOR_Y - 160.0), 0.0, w5_cap_kite)
		if w5_i == 0 and _arena.feather_step_container.get_child_count() > 0:
			w5_first_step = _arena.feather_step_container.get_child(0) as FeatherStep
	var w5_alive_after7: int = _w5_feather_alive_count()
	_assert(
		w5_expired_ok and w5_alive_after7 <= 6 and w5_first_step != null and w5_first_step.consumed,
		"W5-T59 expiry+cap: expiredAt240f=%s aliveAfter7=%d (cap6) oldestEvicted=%s containerChildren=%d" % [
			str(w5_expired_ok), w5_alive_after7, str(w5_first_step.consumed if w5_first_step != null else false),
			_arena.feather_step_container.get_child_count()
		]
	)

	# W5-T60 描月 (F2): three real heavy blade clashes vs Swordmaster (T44 setup) arm the eclipse on the third.
	# The duel is fought at x=300/396, clear of the center oil brazier, so swings cannot ignite it.
	var w5_haz_count: Array[int] = [0]
	var w5_haz_cb := func(_e: Node, _a: int) -> void: w5_haz_count[0] += 1
	CombatDirector.hazard_poise_broken.connect(w5_haz_cb)
	_arena.reset_arena(13)
	await _step_frames(2)
	w5_borrow_recorder.begin_new_run()
	var w5_sword := _arena.enemy_container.get_child(0) as ChapterBoss
	w5_sword.set_depth_z(0.0)
	w5_sword.runtime.invuln_frames = 0
	w5_sword._attack_cooldown_frames = 600
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(300.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.reset_physics_interpolation()
	w5_sword.global_position = Vector2(396.0, CombatArena.FLOOR_Y)
	w5_sword.velocity = Vector2.ZERO
	w5_sword.runtime.facing = -1
	w5_sword.reset_physics_interpolation()
	await _step_frames(2)
	w5_sword._attack_cooldown_frames = 600
	_player.inject_test_input(&"attack_light", Vector2i(1, 0))
	for _w5_pw in range(12):
		await _step_frames(1)
		if _player.hitbox.active:
			break
	var w5_pseudo_move: String = String(_player.current_move.move_id) if _player.current_move != null else "<none>"
	var w5_pseudo_result: bool = _player.try_clash_enemy_attack(w5_sword, w5_sword.get_upcoming_attack_rect())
	_assert(
		not w5_pseudo_result and _arena._moon_clash_count == 0,
		"W5-T60 pseudo-clash negative: light try_clash=%s move=%s moon_clash_count=%d (expect false/0)" % [
			str(w5_pseudo_result), w5_pseudo_move, _arena._moon_clash_count
		]
	)
	await _step_frames(20)
	w5_sword.runtime.hp = w5_sword.runtime.max_hp
	w5_sword.runtime.poise = w5_sword.runtime.max_poise
	w5_sword.runtime.invuln_frames = 0
	for w5_round in range(3):
		w5_sword.runtime.invuln_frames = 0
		w5_sword._attack_cooldown_frames = 600
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(300.0, CombatArena.FLOOR_Y)
		_player.velocity = Vector2.ZERO
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.reset_physics_interpolation()
		w5_sword.set_depth_z(0.0)
		w5_sword.global_position = Vector2(396.0, CombatArena.FLOOR_Y)
		w5_sword.velocity = Vector2.ZERO
		w5_sword.runtime.facing = -1
		w5_sword.reset_physics_interpolation()
		await _step_frames(2)
		var w5_poise_before: int = w5_sword.runtime.poise
		_player.inject_test_input(&"attack_heavy", Vector2i(1, 0))
		await _step_frames(8)
		var w5_seg := HitboxSegmentData.new()
		w5_seg.box_offset = w5_sword.attack_box_offset
		w5_seg.box_size = w5_sword.attack_box_size
		var w5_eff := HitEffectData.new()
		w5_eff.damage = 22
		w5_seg.effect = w5_eff
		w5_sword.state = EnemyController.State.ATTACK_ACTIVE
		w5_sword._state_frame = 1
		w5_sword.hitbox.activate(w5_sword, 991 + w5_round, w5_seg, &"enemy_attack", "Sword Slash", -1)
		await _step_frames(6)
		await _step_frames(2)
		var w5_round_ok: bool = false
		if w5_round < 2:
			w5_round_ok = _arena._moon_clash_count == w5_round + 1 and w5_sword.runtime.poise == w5_poise_before - 45 \
				and not _arena._moon_eclipse_pending and w5_borrow_recorder.get_tally().moon_eclipses == 0 and w5_haz_count[0] == 0
		else:
			w5_round_ok = _arena._moon_clash_count == 3 and w5_sword.runtime.poise == 0 \
				and w5_sword.runtime.poise_broken_frames > 0 and not _arena._moon_eclipse_pending \
				and w5_borrow_recorder.get_tally().moon_eclipses == 1 and w5_haz_count[0] == 0
		_assert(
			w5_round_ok,
			"W5-T60 P1 clash round=%d: moon_clash_count=%d poise %d->%d pending=%s brokenFrames=%d moon_eclipses=%d hazardBroken=%d" % [
				w5_round + 1, _arena._moon_clash_count, w5_poise_before, w5_sword.runtime.poise,
				str(_arena._moon_eclipse_pending), w5_sword.runtime.poise_broken_frames,
				w5_borrow_recorder.get_tally().moon_eclipses, w5_haz_count[0]
			]
		)
		await _step_frames(24)

	# W5-T60 phase reset: half-HP tick latches Swordmaster P2 and the arena clears moon counting/arming.
	var w5_phase1_moon_total: int = w5_borrow_recorder.get_tally().moon_eclipses
	w5_sword.runtime.hp = w5_sword.runtime.max_hp / 2
	w5_sword.runtime.invuln_frames = 0
	w5_sword.step_combat_tick(1.0 / 60.0)
	await _step_frames(2)
	var w5_phase2_count: int = _arena._moon_clash_count
	var w5_phase2_done: bool = _arena._moon_eclipse_done
	var w5_phase2_pending: bool = _arena._moon_eclipse_pending
	w5_borrow_recorder.begin_new_run()
	w5_sword.hurtbox.set_vulnerable(true)
	_assert(
		w5_phase1_moon_total == 1 and w5_sword.phase == 2 and w5_phase2_count == 0 and not w5_phase2_done and not w5_phase2_pending,
		"W5-T60 P2 reset: phase1Moon=%d phase=%d moon_clash_count=%d eclipseDone=%s pending=%s poise=%d" % [
			w5_phase1_moon_total, w5_sword.phase, w5_phase2_count, str(w5_phase2_done), str(w5_phase2_pending), w5_sword.runtime.poise
		]
	)
	# Let the W13-3 Crimson Moon transition finish and clear cinematic slowmo before testing P2 blade clashes.
	for _w5_t in range(ChapterBoss.CRIMSON_TRANSITION_FRAMES + 4):
		if not w5_sword.is_in_crimson_transition():
			break
		w5_sword.step_combat_tick(1.0 / 60.0)
	CombatDirector.end_slowmo()
	for w5_round2 in range(3):
		w5_sword.runtime.invuln_frames = 0
		w5_sword._attack_cooldown_frames = 600
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(300.0, CombatArena.FLOOR_Y)
		_player.velocity = Vector2.ZERO
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.reset_physics_interpolation()
		w5_sword.set_depth_z(0.0)
		w5_sword.global_position = Vector2(396.0, CombatArena.FLOOR_Y)
		w5_sword.velocity = Vector2.ZERO
		w5_sword.runtime.facing = -1
		w5_sword.reset_physics_interpolation()
		await _step_frames(2)
		var w5_poise_before2: int = w5_sword.runtime.poise
		_player.inject_test_input(&"attack_heavy", Vector2i(1, 0))
		await _step_frames(8)
		var w5_seg2 := HitboxSegmentData.new()
		w5_seg2.box_offset = w5_sword.attack_box_offset
		w5_seg2.box_size = w5_sword.attack_box_size
		var w5_eff2 := HitEffectData.new()
		w5_eff2.damage = 22
		w5_seg2.effect = w5_eff2
		w5_sword.state = EnemyController.State.ATTACK_ACTIVE
		w5_sword._state_frame = 1
		w5_sword.hitbox.activate(w5_sword, 995 + w5_round2, w5_seg2, &"enemy_attack", "Sword Slash", -1)
		await _step_frames(6)
		await _step_frames(2)
		var w5_round2_ok: bool = false
		if w5_round2 < 2:
			w5_round2_ok = _arena._moon_clash_count == w5_round2 + 1 and w5_sword.runtime.poise == w5_poise_before2 - 45 \
				and not _arena._moon_eclipse_pending and w5_borrow_recorder.get_tally().moon_eclipses == 0 and w5_haz_count[0] == 0
		else:
			w5_round2_ok = _arena._moon_clash_count == 3 and w5_sword.runtime.poise == 0 \
				and w5_sword.runtime.poise_broken_frames > 0 and not _arena._moon_eclipse_pending \
				and w5_borrow_recorder.get_tally().moon_eclipses == 1 and w5_haz_count[0] == 0
		_assert(
			w5_round2_ok,
			"W5-T60 P2 clash round=%d: moon_clash_count=%d poise %d->%d pending=%s brokenFrames=%d moon_eclipses=%d hazardBroken=%d" % [
				w5_round2 + 1, _arena._moon_clash_count, w5_poise_before2, w5_sword.runtime.poise,
				str(_arena._moon_eclipse_pending), w5_sword.runtime.poise_broken_frames,
				w5_borrow_recorder.get_tally().moon_eclipses, w5_haz_count[0]
			]
		)
		await _step_frames(24)
	CombatDirector.hazard_poise_broken.disconnect(w5_haz_cb)

	# W5-T61 墨卷往返 (F2): nonzero borrow fields survive dict round-trip, enter canonical text, and stamp motifs.
	var w5_borrow_tally := rich_tally.duplicate_tally()
	w5_borrow_tally.hammer_ignites = 2
	w5_borrow_tally.feather_steps = 3
	w5_borrow_tally.moon_eclipses = 1
	var w5_borrow_restored := InkTally.from_dict(w5_borrow_tally.to_dict())
	var w5_borrow_canonical: String = w5_borrow_tally.canonical_text()
	var w5_expected_defense: int = rich_tally.defense_events() + 6
	_assert(
		w5_borrow_restored.hammer_ignites == 2 and w5_borrow_restored.feather_steps == 3 and w5_borrow_restored.moon_eclipses == 1
		and w5_borrow_restored.canonical_text() == w5_borrow_canonical
		and w5_borrow_canonical.ends_with("|hm:2|fs:3|me:1")
		and w5_borrow_tally.defense_events() == w5_expected_defense and w5_borrow_restored.defense_events() == w5_expected_defense,
		"W5-T61 borrow tally round-trip: restored hm/fs/me=%d/%d/%d defense=%d (expect %d) canonical=%s" % [
			w5_borrow_restored.hammer_ignites, w5_borrow_restored.feather_steps, w5_borrow_restored.moon_eclipses,
			w5_borrow_restored.defense_events(), w5_expected_defense, w5_borrow_canonical
		]
	)
	var w5_borrow_ctx: Dictionary = rich_context.duplicate(true)
	w5_borrow_ctx["title"] = "借势三圣 · 墨卷"
	var w5_borrow_doc := InkComposer.compose(w5_borrow_tally, w5_borrow_ctx)
	var w5_has_borrow_rock: bool = w5_borrow_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.ROCK and m.variant == 2 and int(m.value) == 2)
	var w5_has_borrow_feather: bool = w5_borrow_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.FEATHER and m.variant == 2 and int(m.value) == 3)
	var w5_has_borrow_moon: bool = w5_borrow_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.MOON and m.variant == 3 and int(m.value) == 1)
	_assert(
		w5_has_borrow_rock and w5_has_borrow_feather and w5_has_borrow_moon,
		"W5-T61 borrow motifs: ROCK(v2,val2)=%s FEATHER(v2,val3)=%s MOON(v3,val1)=%s docScore=%d motifs=%d" % [
			str(w5_has_borrow_rock), str(w5_has_borrow_feather), str(w5_has_borrow_moon), w5_borrow_doc.score, w5_borrow_doc.motifs.size()
		]
	)
	var w5_legacy_canonical: String = "h:1,1,1,1,1,1|d:2|c:2|r:1|e:1|p:2|cx:0|bx:0|k:0|bk:0|dt:0|de:0|mc:16"
	_assert(
		rich_tally.canonical_text() == w5_legacy_canonical and not rich_tally.canonical_text().contains("|hm:")
		and rich_doc.score == 97 and InkComposer.score_tally(rich_tally) == 97 and rich_doc.doc_id == repeat_doc.doc_id,
		"W5-T61 zero-borrow legacy lock: canonical=%s score=%d doc_id=%s (expect 97, no borrow suffix)" % [
			rich_tally.canonical_text(), rich_doc.score, rich_doc.doc_id
		]
	)
	w5_borrow_recorder.dispose()

	# T58 (Dodge Charge Limit & Cooldown Recovery): 2 charges, blocks 3rd dash while empty, recharges cleanly over 1.6s!
	_arena.reset_arena(1)
	await _step_frames(2)
	var starts_full := _player.dodge_charges == PlayerController.MAX_DODGE_CHARGES and _player.dodge_charges == 2
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(15)
	var after_dash_1 := _player.dodge_charges == 1 and _player.dodge_recharge_timer > 0.0
	_player.inject_test_input(&"dash", Vector2i(-1, 0))
	await _step_frames(15)
	var after_dash_2 := _player.dodge_charges == 0
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(3)
	var blocked_when_empty := _player.state != PlayerController.State.DASH and _player.dodge_charges == 0
	await _step_frames(98) # > 1.6s recharge
	var recharged_one := _player.dodge_charges >= 1
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(2)
	var dashed_after_recharge := _player.state == PlayerController.State.DASH
	_assert(
		starts_full and after_dash_1 and after_dash_2 and blocked_when_empty and recharged_one and dashed_after_recharge,
		"Dodge enforces 2-charge limit & 1.6s cooldown recharge (full=%s, d1=%s, d2=%s, blocked=%s, recharged=%s, ok=%s)" % [
			starts_full, after_dash_1, after_dash_2, blocked_when_empty, recharged_one, dashed_after_recharge
		]
	)

	# T59 (Reward Bounty Elite Kill Boon): Randomized Elite (Guard/Ronin) + Close-Up Zoom + O Ultimate Refresh + 2.0s speed + 1.2s bullet-time + dodge refresh + +25 HP!
	_arena.reset_arena(4)
	await _step_frames(2)
	var reward_enemy: EnemyController = null
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).is_reward_bounty:
			reward_enemy = ch as EnemyController
			break
	var found_reward := reward_enemy != null and reward_enemy.is_elite() and reward_enemy.archetype in [EnemyController.Archetype.ARMORED_GUARD, EnemyController.Archetype.SHADOW_RONIN]
	_player.dodge_charges = 0
	_player.dodge_recharge_timer = 1.4
	_player.ultimate_gauge = 12.0
	_player.skill_o_cd = 2.0
	_player.runtime.hp = 55
	_player.speed_boost_timer = 0.0
	CombatDirector.last_reward_bullet_time_sec = 0.0
	var rew_lethal := HitEffectData.new()
	rew_lethal.damage = 999
	rew_lethal.poise_damage = 200
	if reward_enemy != null:
		reward_enemy.receive_hit(rew_lethal, 1, &"flash_counter")
	await _step_frames(3)
	var speed_ok := _player.speed_boost_timer >= 1.80 and _player.get_effective_run_speed() > PlayerController.RUN_SPEED * 1.4
	var bt_ok := CombatDirector.is_reward_bullet_time_active() and CombatDirector.last_reward_bullet_time_sec >= 1.15 and Engine.time_scale <= 0.30
	var dodge_refreshed := _player.dodge_charges == PlayerController.MAX_DODGE_CHARGES and is_zero_approx(_player.dodge_recharge_timer)
	var ult_refreshed := is_equal_approx(_player.ultimate_gauge, 100.0) and is_zero_approx(_player.skill_o_cd) and _player.ult_refresh_flash_timer > 0.4
	var closeup_ok := _arena.camera_rig.is_reward_closeup_active() and _arena.camera_rig.zoom.x > 1.12
	var healed_ok := _player.runtime.hp == 80
	CombatDirector.end_slowmo()
	var time_restored := is_equal_approx(Engine.time_scale, 1.0)
	_assert(
		found_reward and speed_ok and bt_ok and dodge_refreshed and ult_refreshed and closeup_ok and healed_ok and time_restored,
		"Reward Bounty Elite kill grants close-up zoom (z=%.2f), O Ult refresh (%s), 2.0s speed (%s), 1.2s bullet-time (%s), dodge refresh (%s) & +25 HP (%d)" % [
			_arena.camera_rig.zoom.x, ult_refreshed, speed_ok, bt_ok, dodge_refreshed, _player.runtime.hp
		]
	)

	# T60 (Deterministic Chapter 1 lineups, <=4 same-screen budget, explicit bounty flags; free arena waves untouched):
	var c1_rooms := CombatRoomData.build_chapter1_rooms()
	var combat_waves_checked := 0
	var min_wave_mobs := 99
	var max_wave_mobs := 0
	var bounty_waves := 0
	var legacy_reward_sprites := 0
	for rm: CombatRoomData in c1_rooms:
		for w_dict: Dictionary in rm.waves:
			if w_dict.has("boss"):
				continue
			var elist: Array = w_dict.get("enemies", [])
			combat_waves_checked += 1
			min_wave_mobs = mini(min_wave_mobs, elist.size())
			max_wave_mobs = maxi(max_wave_mobs, elist.size())
			var bounties_here := 0
			for spec_raw in elist:
				var spec: Dictionary = spec_raw
				if int(spec.get("kind", -1)) == int(EnemyController.Archetype.REWARD_SPRITE):
					legacy_reward_sprites += 1
				if bool(spec.get("bounty", false)):
					bounties_here += 1
			if bounties_here > 1:
				bounty_waves = 99
			elif bounties_here == 1:
				bounty_waves += 1
	_arena.reset_arena(8)
	await _step_frames(2)
	var w8_count := _arena.enemy_container.get_child_count()
	_assert(
		combat_waves_checked == 25 and min_wave_mobs >= 1 and max_wave_mobs <= 4 and bounty_waves == 7 and legacy_reward_sprites == 0 and w8_count >= 5,
		"Deterministic Chapter 1 lineups verified (waves=%d, mobs=%d..%d, bounty_waves=%d, legacy_reward=%d, free_wave8=%d)" % [
			combat_waves_checked, min_wave_mobs, max_wave_mobs, bounty_waves, legacy_reward_sprites, w8_count
		]
	)

	# T61 (Boss 15-Hit Non-Lethal Poise-Break Extra Damage):
	# Reaching 15 poise-broken combo hits on a ChapterBoss NEVER kills it; deals heavy bonus HP deduction (>= 1 HP floor) & resets seals!
	_arena.reset_arena(11)
	await _step_frames(2)
	var b_nonlethal := _arena.enemy_container.get_child(0) as ChapterBoss
	b_nonlethal.runtime.poise = 0
	b_nonlethal.runtime.poise_broken_frames = 300
	b_nonlethal.break_exec_hits = 0
	for _bh in range(14):
		b_nonlethal.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	var hp_pre_15 := b_nonlethal.runtime.hp
	var b_out15 := b_nonlethal.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	var burst_dmg := hp_pre_15 - b_nonlethal.runtime.hp
	var healthy_burst_ok := bool(b_out15.get("boss_break_burst", false)) and not bool(b_out15.get("elite_executed", false)) \
		and b_nonlethal.state != EnemyController.State.DEAD and b_nonlethal.break_exec_hits == 0 and burst_dmg >= 100
	# Even at low HP (24 HP), the 15th poise-break finisher still refuses to execute-kill the Boss (leaves >= 1 HP)!
	b_nonlethal.runtime.hp = 24
	b_nonlethal.runtime.poise = 0
	b_nonlethal.runtime.poise_broken_frames = 300
	b_nonlethal.break_exec_hits = 14
	var low_out15 := b_nonlethal.receive_hit(light_eff, 1, &"ground_x1", Vector2(-60.0, CombatArena.FLOOR_Y))
	var low_hp_nonlethal_ok := bool(low_out15.get("boss_break_burst", false)) and b_nonlethal.state != EnemyController.State.DEAD and b_nonlethal.runtime.hp >= 1
	CombatDirector.end_slowmo()
	_assert(
		healthy_burst_ok and low_hp_nonlethal_ok,
		"Boss 15-hit poise-break combo deals extra HP burst (-%d HP) and NEVER kills Boss even at low HP (rem=%d)" % [burst_dmg, b_nonlethal.runtime.hp]
	)

	# T62 (All 3 Bosses Ranged Attacks & Deflectable Boss Projectiles):
	# Warden -> Ember Orb (1 normal, 3 enraged); Kite -> Feather Fan (3/5); Swordmaster -> Moon Wave (1 P1, 3 P2)!
	_arena.reset_arena(11)
	await _step_frames(2)
	var b_w := _arena.enemy_container.get_child(0) as ChapterBoss
	b_w._sequence = 2
	b_w._start_enemy_attack()
	b_w._fire_projectile()
	await _step_frames(1)
	var warden_orb_1 := b_w.move == ChapterBoss.Move.EMBER_ORB and _arena.projectile_container.get_child_count() == 1 \
		and (_arena.projectile_container.get_child(0) as Projectile).kind == Projectile.Kind.EMBER_ORB \
		and (_arena.projectile_container.get_child(0) as Projectile).deflect_by_player(_player)
	_arena.reset_arena(11)
	await _step_frames(2)
	b_w = _arena.enemy_container.get_child(0) as ChapterBoss
	b_w.runtime.hp = b_w.runtime.max_hp / 2
	b_w._sequence = 2
	b_w._start_enemy_attack()
	b_w._fire_projectile()
	await _step_frames(1)
	var warden_orb_3 := b_w.move == ChapterBoss.Move.EMBER_ORB and _arena.projectile_container.get_child_count() == 3

	_arena.reset_arena(13)
	await _step_frames(2)
	var b_s := _arena.enemy_container.get_child(0) as ChapterBoss
	b_s._sequence = 1
	b_s._start_enemy_attack()
	b_s._fire_projectile()
	await _step_frames(1)
	var sword_wave_1 := b_s.move == ChapterBoss.Move.MOON_WAVE and _arena.projectile_container.get_child_count() == 1 \
		and (_arena.projectile_container.get_child(0) as Projectile).kind == Projectile.Kind.MOON_WAVE \
		and (_arena.projectile_container.get_child(0) as Projectile).deflect_by_player(_player)
	_arena.reset_arena(13)
	await _step_frames(2)
	b_s = _arena.enemy_container.get_child(0) as ChapterBoss
	b_s.phase = 2
	b_s._sequence = 3
	b_s._start_enemy_attack()
	b_s._fire_projectile()
	await _step_frames(1)
	var sword_wave_3 := b_s.move == ChapterBoss.Move.MOON_WAVE and _arena.projectile_container.get_child_count() == 3
	_assert(
		warden_orb_1 and warden_orb_3 and sword_wave_1 and sword_wave_3,
		"All Bosses wield deflectable ranged attacks: Warden EmberOrb (1/3=%s/%s) & Swordmaster MoonWave (1/3=%s/%s)" % [
			warden_orb_1, warden_orb_3, sword_wave_1, sword_wave_3
		]
	)

	# T63 (UiAssets Full Pixel UI & Icon Audit): verify 100% of icons (HUD + 12 Skill Tree + 10 Items + 4 Ultimates) & UI frames load!
	var ui_audit := UiAssets.get_asset_audit()
	_assert(
		int(ui_audit["icons_loaded"]) == int(ui_audit["icons_expected"]) and int(ui_audit["icons_loaded"]) >= 64
		and int(ui_audit["frames_loaded"]) == int(ui_audit["frames_expected"]) and int(ui_audit["frames_loaded"]) >= 29
		and (ui_audit["missing"] as Array).is_empty(),
		"UiAssets loads all %d/%d pixel icons and %d/%d pixel UI frames cleanly (missing=%s)" % [
			ui_audit["icons_loaded"], ui_audit["icons_expected"], ui_audit["frames_loaded"], ui_audit["frames_expected"], str(ui_audit["missing"])
		]
	)

	# T64 (Dedicated Chapter 1 CC0 Enemy Sprites): verify all 5 enemy archetypes load distinct dedicated packs!
	var sprite_folders := {}
	var expected_archetypes := [
		[EnemyController.Archetype.STRIKER_GRUNT, "res://assets/sprites/enemy_samurai"],
		[EnemyController.Archetype.ARMORED_GUARD, "res://assets/sprites/enemy_guard"],
		[EnemyController.Archetype.BOW_ASHIGARU, "res://assets/sprites/enemy_bow"],
		[EnemyController.Archetype.SKY_TENGU, "res://assets/sprites/enemy_tengu"],
		[EnemyController.Archetype.SHADOW_RONIN, "res://assets/sprites/player_ronin"],
	]
	var enemy_sprites_ok := true
	for pair: Array in expected_archetypes:
		var probe := EnemyController.new()
		probe.archetype = int(pair[0]) as EnemyController.Archetype
		probe.test_mode = true
		_arena.enemy_container.add_child(probe)
		var folder := probe.sprite_folder_used
		sprite_folders[folder] = true
		if folder != String(pair[1]) or probe.animator == null or probe.animator.sprite.texture == null:
			enemy_sprites_ok = false
		probe.queue_free()
	await _step_frames(1)
	_assert(
		enemy_sprites_ok and sprite_folders.size() == 5,
		"Chapter 1 enemy archetypes load 5 distinct CC0 sprite sets (unique=%d)" % sprite_folders.size()
	)

	# T65 (High-Grade Chapter 1 Arena Props): verify all 5 upgraded arena PNGs load at full HD dimensions (>=160px)
	var upgraded_props := [
		"res://assets/arena/oil_brazier.png",
		"res://assets/arena/shoji_screen.png",
		"res://assets/arena/seal_gate.png",
		"res://assets/arena/torii_landmark.png",
		"res://assets/arena/eaves_fg.png",
	]
	var hd_props_ok := true
	for p_path: String in upgraded_props:
		var tex := ResourceLoader.load(p_path) as Texture2D
		if tex == null or tex.get_width() < 160 or tex.get_height() < 160:
			hd_props_ok = false
	_assert(hd_props_ok, "All 5 upgraded Chapter 1 arena prop/scenery PNGs load cleanly at >=160px resolution")

	# T66 (Live Combo Turnaround & Aerial Hit-Confirm Buoyancy Hang):
	_arena.reset_arena(1)
	await _step_frames(2)
	_player.runtime.facing = 1
	_player.animator.set_facing(1)
	_player.inject_test_input(&"attack_light", Vector2i.ZERO, -1.0)
	await _step_frames(2)
	var turned_left := _player.runtime.facing == -1 and _player.current_move != null
	_player.set_test_axes(0.0)
	await _step_frames(18)

	# Put player airborne & falling right beside an airborne dummy -> air_x1 hit confirm catches velocity.y <= -50!
	_arena.reset_arena(1)
	await _step_frames(2)
	var hang_dummy := _arena.enemy_container.get_child(0) as EnemyController
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y - 140.0)
	_player.runtime.is_grounded = false
	_player.runtime.facing = 1
	_player.animator.set_facing(1)
	_player.velocity = Vector2(0.0, 260.0)
	hang_dummy.global_position = Vector2(56.0, CombatArena.FLOOR_Y - 140.0)
	hang_dummy.runtime.is_grounded = false
	hang_dummy.state = EnemyController.State.AIR_JUGGLED
	hang_dummy.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	hang_dummy.reset_physics_interpolation()
	_player.inject_test_input(&"attack_light")
	var min_vy_on_air_hit := 999.0
	for _f in range(10):
		await _step_frames(1)
		if _player._move_hit_confirmed:
			min_vy_on_air_hit = minf(min_vy_on_air_hit, _player.velocity.y)
			break
	_assert(
		turned_left and min_vy_on_air_hit <= -40.0,
		"Combat Feel: live combo turnaround works (%s) & air hit-confirm catches fall velocity (vy=%.1f)" % [str(turned_left), min_vy_on_air_hit]
	)

	# T67 (Settings-Driven Hitstop, Shake Suppression, & Dedicated SFX/BGM Buses):
	_arena.reset_arena(1)
	await _step_frames(2)
	var hs_dummy := _arena.enemy_container.get_child(0) as EnemyController
	hs_dummy.global_position = _player.global_position + Vector2(60.0, 0.0)
	hs_dummy.reset_physics_interpolation()
	SettingsManager.set_hitstop_scale(0.0)
	SettingsManager.set_shake_scale(0.0)
	var zero_eff := HitEffectData.new()
	zero_eff.damage = 10
	zero_eff.hitstop_frames = 6
	zero_eff.camera_shake_trauma = 0.8
	zero_eff.camera_punch_px = 18.0
	hs_dummy.receive_hit(zero_eff, 1, &"ground_heavy_y", _player.global_position)
	var zero_hs_ok := hs_dummy.runtime.hitstop_frames == 0
	CombatDirector.camera_impulse_requested.emit(0.9, 0.05, 0.0, Vector2(20.0, 0.0))
	await _step_frames(2)
	var zero_shake_ok := _arena.camera_rig.offset == Vector2.ZERO and is_zero_approx(_arena.camera_rig.rotation)
	SettingsManager.set_hitstop_scale(1.0)
	SettingsManager.set_shake_scale(1.0)
	var buses_ok := AudioServer.get_bus_index("Master") >= 0 and AudioServer.get_bus_index("BGM") >= 0 and AudioServer.get_bus_index("SFX") >= 0
	_assert(
		zero_hs_ok and zero_shake_ok and buses_ok,
		"Settings combat hooks: 0%% hitstop=%s, 0%% camera shake=%s, Master/BGM/SFX buses=%s" % [zero_hs_ok, zero_shake_ok, buses_ok]
	)
	SettingsManager.reset_for_tests()

	# T68 (Unit A Feel: Universal Attack-to-Dodge Cancel, Post-Hurt Invuln Grace & Perfect Dodge Counter Auto-Snap):
	_arena.reset_arena(1)
	await _step_frames(2)
	_player.inject_test_input(&"attack_heavy")
	await _step_frames(5)
	var mid_swing := _player.current_move != null and _player.move_frame >= 4 and not _player._move_hit_confirmed
	_player.inject_test_input(&"dash", Vector2i.RIGHT)
	await _step_frames(2)
	var dodge_canceled := mid_swing and _player.state == PlayerController.State.DASH and _player.runtime.invuln_frames >= 10
	await _step_frames(20)
	_player.runtime.invuln_frames = 0
	var dmg_eff := HitEffectData.new()
	dmg_eff.damage = 12
	dmg_eff.hitstun_frames = 10
	dmg_eff.hitstop_frames = 2
	var hit1 := _player.receive_hit(dmg_eff, -1)
	var grace_frames := _player.runtime.invuln_frames
	var hit2 := _player.receive_hit(dmg_eff, -1)
	var hurt_grace_ok := hit1 and grace_frames >= 20 and not hit2
	# Perfect Dodge counter auto-gap-close blink snap (210px -> <=76px)
	_arena.reset_arena(1)
	await _step_frames(2)
	var snap_dummy := _arena.enemy_container.get_child(0) as EnemyController
	snap_dummy.global_position = _player.global_position + Vector2(210.0, 0.0)
	snap_dummy.reset_physics_interpolation()
	_player.state = PlayerController.State.PERFECT_DODGE_WINDOW
	_player._perfect_counter_frames = 15
	_player._perfect_dodge_target = snap_dummy
	_player.inject_test_input(&"attack_light")
	await _step_frames(2)
	var snap_dist := absf(snap_dummy.global_position.x - _player.global_position.x)
	_assert(
		dodge_canceled and hurt_grace_ok and _player.state == PlayerController.State.FLASH_COUNTER and snap_dist <= 80.0,
		"Unit A Feel: universal dodge cancel (%s), 22f post-hurt grace (%s, f=%d), & counter blink-snap (dist=%.1fpx)" % [
			dodge_canceled, hurt_grace_ok, grace_frames, snap_dist
		]
	)

	# T69 (Unit C Boss Overhaul: All 6 New Boss Abilities across Warden, Kite & Swordmaster):
	_arena.reset_arena(11)
	await _step_frames(2)
	var bw_new := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.runtime.invuln_frames = 600
	bw_new._sequence = 3
	bw_new._start_enemy_attack()
	var warden_charge_move := bw_new.move == ChapterBoss.Move.FLAME_CHARGE
	var start_x_w := bw_new.global_position.x
	await _step_frames(bw_new.telegraph_frames + 14)
	var warden_charged := warden_charge_move and absf(bw_new.global_position.x - start_x_w) > 60.0 and _arena.hazard_container.get_child_count() >= 1
	bw_new._sequence = 4
	bw_new._start_enemy_attack()
	var warden_pillars_move := bw_new.move == ChapterBoss.Move.MAGMA_PILLARS and bw_new._zone_positions.size() >= 3
	var hz_before_magma := _arena.hazard_container.get_child_count()
	await _step_frames(bw_new.telegraph_frames + 3)
	var warden_magma_ok := warden_pillars_move and _arena.hazard_container.get_child_count() > hz_before_magma

	_arena.reset_arena(12)
	await _step_frames(2)
	var bk_new := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.runtime.invuln_frames = 600
	bk_new._sequence = 2
	bk_new._start_enemy_attack()
	var kite_vortex_move := bk_new.move == ChapterBoss.Move.GALE_VORTEX
	await _step_frames(bk_new.telegraph_frames + 3)
	var kite_vortex_ok := kite_vortex_move and _arena.projectile_container.get_child_count() >= 6
	_arena._clear_container(_arena.projectile_container)
	bk_new._sequence = 3
	bk_new._start_enemy_attack()
	var kite_barrage_move := bk_new.move == ChapterBoss.Move.SKY_BARRAGE
	await _step_frames(bk_new.telegraph_frames + 17)
	var kite_barrage_ok := kite_barrage_move and _arena.projectile_container.get_child_count() >= 3

	_arena.reset_arena(13)
	await _step_frames(2)
	var bs_new := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.runtime.invuln_frames = 600
	bs_new.global_position = Vector2(_player.global_position.x + 260.0, CombatArena.FLOOR_Y)
	_player.runtime.facing = 1
	bs_new._sequence = 2
	bs_new._start_enemy_attack()
	var sm_mirage_move := bs_new.move == ChapterBoss.Move.PHANTOM_MIRAGE
	await _step_frames(bs_new.telegraph_frames)
	var sm_mirage_ok := sm_mirage_move and bs_new._mirage_warped and bs_new.global_position.x < _player.global_position.x
	bs_new._sequence = 3
	bs_new._start_enemy_attack()
	var sm_judge_ok := bs_new.move == ChapterBoss.Move.JUDGEMENT_CUT and bs_new._zone_positions.size() >= 3
	_assert(
		warden_charged and warden_magma_ok and kite_vortex_ok and kite_barrage_ok and sm_mirage_ok and sm_judge_ok,
		"All 6 new Boss abilities verified: FlameCharge=%s Magma=%s GaleVortex=%s SkyBarrage=%s PhantomMirage=%s JudgementCut=%s" % [
			warden_charged, warden_magma_ok, kite_vortex_ok, kite_barrage_ok, sm_mirage_ok, sm_judge_ok
		]
	)

	# T70 (Unit C Boss Arena Minions: Dynamic Summon, 2-Add Cap & Clean Shatter on Boss Defeat):
	_arena.reset_arena(11)
	await _step_frames(2)
	var b_min := _arena.enemy_container.get_child(0) as ChapterBoss
	b_min.trigger_boss_summon(false)
	b_min.trigger_boss_summon(true) # Should respect 2-minion cap!
	await _step_frames(2)
	var minion_alive_before := 0
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).is_boss_minion and (ch as EnemyController).state != EnemyController.State.DEAD:
			minion_alive_before += 1
	var boss_still_child0 := _arena.enemy_container.get_child(0) == b_min
	var kill_boss := HitEffectData.new()
	kill_boss.damage = 9999
	kill_boss.poise_damage = 500
	b_min.receive_hit(kill_boss, 1, &"flash_counter")
	await _step_frames(3)
	var minion_alive_after := 0
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).is_boss_minion and (ch as EnemyController).state != EnemyController.State.DEAD:
			minion_alive_after += 1
	_assert(
		boss_still_child0 and minion_alive_before == 2 and minion_alive_after == 0,
		"Boss arena minions summon cleanly (cap=%d), keep Boss as child 0 (%s), and shatter on Boss death (rem=%d)" % [
			minion_alive_before, boss_still_child0, minion_alive_after
		]
	)

	# T71 (Unit D All 4 Tier-4 Skill Tree Capstone Keystones wired mechanically into live combat):
	ProgressionManager.reset_for_tests()
	# 1. Flurry Capstone (node_flurry_4): +25% Resolve gain & 4th-hit Phantom Echo Slash preserving launcher state!
	ProgressionManager.toggle_free_keystone(&"node_flurry_4")
	_arena.reset_arena(1)
	await _step_frames(2)
	_player.ultimate_gauge = 0.0
	_player.add_ultimate_gauge(20.0)
	var flurry_resolve_ok := is_equal_approx(_player.ultimate_gauge, 25.0)
	var fk_dummy := _arena.enemy_container.get_child(0) as EnemyController
	fk_dummy.global_position = _player.global_position + Vector2(60.0, 0.0)
	fk_dummy.reset_physics_interpolation()
	CombatDirector.combo_count = 3
	CombatDirector.combo_decay_frames = 120
	var hp_before_echo := fk_dummy.runtime.hp
	_player.inject_test_input(&"attack_heavy", Vector2i(0, -1)) # W+K launcher on 4th hit!
	await _step_frames(12)
	var flurry_echo_ok := (hp_before_echo - fk_dummy.runtime.hp) >= 24 and fk_dummy.state == EnemyController.State.LAUNCHED

	# 2. Breaker Capstone (node_breaker_4): 35% faster Iaido charge (12f) & 180px AoE Poise-Break Shockwave (+25 poise)
	ProgressionManager.reset_for_tests()
	ProgressionManager.toggle_free_keystone(&"node_breaker_4")
	var breaker_charge_ok := _player.get_iaido_charge_threshold(false) == 12 and _player.get_iaido_charge_threshold(true) == 8
	_arena.reset_arena(3)
	await _step_frames(2)
	var g_main := _arena.enemy_container.get_child(0) as EnemyController
	var g_side := _arena._spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(_player.global_position.x - 110.0, CombatArena.FLOOR_Y))
	g_main.global_position = _player.global_position + Vector2(62.0, 0.0)
	g_side.global_position = g_main.global_position + Vector2(-150.0, 0.0) # behind player: unreachable by forward slash, only by 185px AoE shockwave!
	g_main.runtime.poise = 10
	g_side.runtime.poise = 80
	g_main.reset_physics_interpolation()
	g_side.reset_physics_interpolation()
	_player.inject_test_input(&"attack_heavy")
	await _step_frames(14)
	var breaker_shock_ok := g_main.runtime.poise == 0 and g_side.runtime.poise == 55

	# 3. Aerial Capstone (node_aerial_4): 2 air jumps + 2 air dashes & REAL airborne air_slam_y landing twin flame shockwaves!
	ProgressionManager.reset_for_tests()
	ProgressionManager.toggle_free_keystone(&"node_aerial_4")
	_arena.reset_arena(1)
	await _step_frames(2)
	var air_quota_ok := _player.get_max_air_actions() == 2 and _player.runtime.air_jumps_remaining == 2 and _player.runtime.air_dash_remaining == 2
	var af_dummy := _arena.enemy_container.get_child(0) as EnemyController
	af_dummy.global_position = Vector2(_player.global_position.x - 160.0, CombatArena.FLOOR_Y) # behind player: only landing twin flames can hit!
	af_dummy.reset_physics_interpolation()
	var af_hp_before := af_dummy.runtime.hp
	_player.global_position = Vector2(_player.global_position.x, CombatArena.FLOOR_Y - 120.0)
	_player.runtime.is_grounded = false
	_player.velocity = Vector2(0.0, 260.0)
	_player._start_move(&"air_slam_y")
	_player.reset_physics_interpolation()
	await _step_frames(26)
	var aerial_flames_ok := _player.runtime.is_grounded and af_dummy.runtime.hp == af_hp_before - 18

	# 4. Shadow Capstone (node_shadow_4): 3 Dodge Charges, 75f Dash-Through Back Exposure & Perfect Dodge refund + Shadow Clone slash
	ProgressionManager.reset_for_tests()
	ProgressionManager.toggle_free_keystone(&"node_shadow_4")
	_arena.reset_arena(3)
	await _step_frames(2)
	var shadow_charges_ok := _player.get_max_dodge_charges() == 3 and _player.dodge_charges == 3
	var sh_guard := _arena.enemy_container.get_child(0) as EnemyController
	sh_guard.global_position = _player.global_position + Vector2(64.0, 0.0)
	sh_guard.reset_physics_interpolation()
	_player.inject_test_input(&"dash", Vector2i.RIGHT)
	await _step_frames(13)
	var shadow_expose_ok := sh_guard.runtime.exposed_back_frames >= 60
	_player.dodge_charges = 1
	var sh_hp_before := sh_guard.runtime.hp
	var sh_poise_before := sh_guard.runtime.poise
	_player._apply_shadow_keystone_dodge_bonus(sh_guard)
	var shadow_pd_ok := _player.dodge_charges == 2 and sh_guard.runtime.hp < sh_hp_before and sh_guard.runtime.poise < sh_poise_before
	ProgressionManager.reset_for_tests()
	_assert(
		flurry_resolve_ok and flurry_echo_ok and breaker_charge_ok and breaker_shock_ok
		and air_quota_ok and aerial_flames_ok and shadow_charges_ok and shadow_expose_ok and shadow_pd_ok,
		"All 4 Tier-4 Capstones wired live: Flurry(%s/%s) Breaker(%s/%s) Aerial(%s/%s) Shadow(%s/%s/%s)" % [
			flurry_resolve_ok, flurry_echo_ok, breaker_charge_ok, breaker_shock_ok,
			air_quota_ok, aerial_flames_ok, shadow_charges_ok, shadow_expose_ok, shadow_pd_ok
		]
	)

	# T72 (2.5D Side-Axis Locomotion, Painter's Sorting, Side-Dash, Z-Band Hit Isolation & Enemy Z Pursuit)
	_arena.reset_arena(1)
	await _step_frames(2)
	var d25 := _arena.enemy_container.get_child(0) as EnemyController
	d25.set_depth_z(0.0)
	d25.global_position = Vector2(_player.global_position.x + 64.0, CombatArena.FLOOR_Y)
	_player.set_test_axes(0.0, Vector2i.ZERO, false, -1.0)
	await _step_frames(30)
	var back_z := _player.depth_z
	var back_z_idx := _player.z_index
	var back_clamp_ok := is_equal_approx(back_z, DepthPlane.MIN_Z) and back_z_idx < d25.z_index
	# S+Space on back-lane main floor must jump cleanly (NOT false platform drop-through)
	_player.set_test_axes(0.0, Vector2i(0, 1), false, 0.0)
	_player.inject_test_input(&"jump", Vector2i(0, 1))
	await _step_frames(8)
	var back_jump_ok := not _player.runtime.is_grounded and _player.get_plane_y() < CombatArena.FLOOR_Y - 35.0
	await _step_frames(46)
	# Walk down to foreground edge and jump; painter's z_index must remain > center dummy even at peak altitude!
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 1.0)
	await _step_frames(55)
	var front_z := _player.depth_z
	var front_z_idx := _player.z_index
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.inject_test_input(&"jump")
	await _step_frames(12)
	var front_sort_air_ok := is_equal_approx(front_z, DepthPlane.MAX_Z) and front_z_idx > d25.z_index and _player.z_index > d25.z_index
	await _step_frames(42)
	# Z-band melee isolation: player at z=+76 vs dummy at z=0 (|dz|=76 > 40) whiffs; aligned at z=0 hits!
	_player.global_position = Vector2(d25.global_position.x - 62.0, CombatArena.FLOOR_Y + _player.depth_z)
	var hp_before_far := d25.runtime.hp
	_player.inject_test_input(&"attack_light")
	await _step_frames(14)
	var far_z_miss_ok := d25.runtime.hp == hp_before_far
	_player.set_depth_z(0.0)
	_player.inject_test_input(&"attack_light")
	await _step_frames(14)
	var aligned_z_hit_ok := d25.runtime.hp < hp_before_far
	# Side-axis dash (W + L with no horizontal input) shifts cleanly along -Z
	var z_pre_dash := _player.depth_z
	_player.inject_test_input(&"dash", Vector2i(0, -1), 0.0, false, -1.0)
	await _step_frames(12)
	var side_dash_ok := _player.depth_z < z_pre_dash - 35.0
	# StrikerGrunt pursues player across depth lanes
	_arena.reset_arena(2)
	await _step_frames(2)
	var zg := _arena.enemy_container.get_child(0) as EnemyController
	zg.set_depth_z(-44.0)
	_player.set_depth_z(54.0)
	var z_gap_before := absf(_player.depth_z - zg.depth_z)
	await _step_frames(32)
	var grunt_z_chase_ok := absf(_player.depth_z - zg.depth_z) < z_gap_before - 24.0
	# Literal expectations (independent of production constants): BASE_Z_INDEX=80,
	# so platform front edge z=-14 -> z_index 66 and back edge z=10 -> z_index 90.
	var plat_sort_ok := DepthPlane.actor_z_index(-35.0) == 45 \
		and DepthPlane.actor_z_index(-35.0) < 66 \
		and DepthPlane.actor_z_index(-14.0) == 66 \
		and DepthPlane.actor_z_index(10.0) == 90 \
		and DepthPlane.actor_z_index(10.0) > 66 \
		and _arena.arena_grid._platform_layer.z_index == 66
	_assert(
		back_clamp_ok and back_jump_ok and front_sort_air_ok and far_z_miss_ok and aligned_z_hit_ok and side_dash_ok and grunt_z_chase_ok and plat_sort_ok,
		"2.5D DepthPlane: clamp(%.0f..%.0f)=%s backJump=%s airSort=%s zMiss=%s zHit=%s sideDash=%s mobChase=%s platSort=%s" % [
			back_z, front_z, back_clamp_ok, back_jump_ok, front_sort_air_ok, far_z_miss_ok, aligned_z_hit_ok, side_dash_ok, grunt_z_chase_ok, plat_sort_ok
		]
	)

	# T73 (1:1 Boss Stature & 2.5D Boss Abilities: Magma Z-lock/sidestep, Phantom Mirage Z-warp, Staggered Minions)
	_arena.reset_arena(11)
	await _step_frames(2)
	var b25_w := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.set_depth_z(-48.0)
	b25_w.set_depth_z(24.0)
	b25_w.move = ChapterBoss.Move.MAGMA_PILLARS
	b25_w._prepare_strike(false)
	var magma_z_lock_ok := is_equal_approx(b25_w.get_hazard_zone_depth_z(), -48.0)
	# Sidestep out of Magma Pillars depth band (z: -48 -> +52, |dz|=100 > Z_AOE_BAND=58) -> zero damage!
	_player.set_depth_z(52.0)
	var hp_pre_magma := _player.runtime.hp
	await _step_frames(b25_w.telegraph_frames + 4)
	var magma_z_dodge_ok := _player.runtime.hp == hp_pre_magma
	# Staggered 2.5D Boss minion summons
	b25_w.trigger_boss_summon(true)
	await _step_frames(2)
	var minion_zs: Array[float] = []
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).is_boss_minion:
			minion_zs.append((ch as EnemyController).depth_z)
	var minion_stagger_ok := minion_zs.size() == 2 and absf(minion_zs[0] - minion_zs[1]) >= 20.0
	# Swordmaster Phantom Mirage warps directly onto player's shifted depth_z
	_arena.reset_arena(13)
	await _step_frames(2)
	var b25_s := _arena.enemy_container.get_child(0) as ChapterBoss
	_player.set_depth_z(56.0)
	b25_s.set_depth_z(-40.0)
	b25_s.move = ChapterBoss.Move.PHANTOM_MIRAGE
	b25_s._prepare_strike(false)
	await _step_frames(b25_s.telegraph_frames)
	var mirage_z_warp_ok := absf(b25_s.depth_z - _player.depth_z) <= 2.0
	_assert(
		magma_z_lock_ok and magma_z_dodge_ok and minion_stagger_ok and mirage_z_warp_ok,
		"2.5D Boss Mechanics: MagmaLock=%s MagmaZDodge=%s MinionZStagger=%s MirageZWarp=%s" % [
			magma_z_lock_ok, magma_z_dodge_ok, minion_stagger_ok, mirage_z_warp_ok
		]
	)

	# T75 (Depth-Band Boundaries: closed <= bands exercised through real attack paths)
	# Melee Z_HIT_BAND=40: ground_x1 hits at dz=39/40 and whiffs at dz=41.
	ProgressionManager.reset_for_tests()
	var t75_melee_deltas: Array[int] = []
	for t75_dz in [39.0, 40.0, 41.0]:
		_arena.reset_arena(1)
		await _step_frames(2)
		var t75_m_dummy := _arena.enemy_container.get_child(0) as EnemyController
		var t75_m_x := t75_m_dummy.global_position.x
		t75_m_dummy.set_depth_z(0.0)
		t75_m_dummy.global_position = Vector2(t75_m_x, CombatArena.FLOOR_Y)
		t75_m_dummy.velocity = Vector2.ZERO
		t75_m_dummy.depth_vel = 0.0
		t75_m_dummy.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(float(t75_dz))
		_player.global_position = Vector2(t75_m_x - 62.0, CombatArena.FLOOR_Y + float(t75_dz))
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.reset_physics_interpolation()
		var t75_m_hp0 := t75_m_dummy.runtime.hp
		_player.inject_test_input(&"attack_light")
		await _step_frames(14)
		t75_melee_deltas.append(t75_m_hp0 - t75_m_dummy.runtime.hp)
	_assert(
		t75_melee_deltas.size() == 3 and t75_melee_deltas[0] == 10 and t75_melee_deltas[1] == 10 and t75_melee_deltas[2] == 0,
		"T75 melee Z_HIT_BAND=40 closed interval: dz39 dmg=%d dz40 dmg=%d dz41 dmg=%d (expected 10/10/0)" % [
			t75_melee_deltas[0] if t75_melee_deltas.size() > 0 else -1,
			t75_melee_deltas[1] if t75_melee_deltas.size() > 1 else -1,
			t75_melee_deltas[2] if t75_melee_deltas.size() > 2 else -1
		]
	)
	# AOE Z_AOE_BAND=58: air_slam_y (AIR_SLAM category) hits at dz=57/58 and misses at dz=59.
	var t75_aoe_deltas: Array[int] = []
	for t75_dz in [57.0, 58.0, 59.0]:
		_arena.reset_arena(1)
		await _step_frames(2)
		var t75_a_dummy := _arena.enemy_container.get_child(0) as EnemyController
		var t75_a_x := t75_a_dummy.global_position.x
		t75_a_dummy.set_depth_z(float(t75_dz))
		t75_a_dummy.global_position = Vector2(t75_a_x, CombatArena.FLOOR_Y + float(t75_dz))
		t75_a_dummy.velocity = Vector2.ZERO
		t75_a_dummy.depth_vel = 0.0
		t75_a_dummy.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(t75_a_x - 70.0, CombatArena.FLOOR_Y - 140.0)
		_player.runtime.is_grounded = false
		_player._grounded_25d = false
		_player.velocity = Vector2(0.0, 260.0)
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.reset_physics_interpolation()
		var t75_a_hp0 := t75_a_dummy.runtime.hp
		_player._start_move(&"air_slam_y")
		await _step_frames(30)
		t75_aoe_deltas.append(t75_a_hp0 - t75_a_dummy.runtime.hp)
	_assert(
		t75_aoe_deltas.size() == 3 and t75_aoe_deltas[0] == 32 and t75_aoe_deltas[1] == 32 and t75_aoe_deltas[2] == 0,
		"T75 AOE Z_AOE_BAND=58 closed interval (air_slam_y): dz57 dmg=%d dz58 dmg=%d dz59 dmg=%d (expected 32/32/0)" % [
			t75_aoe_deltas[0] if t75_aoe_deltas.size() > 0 else -1,
			t75_aoe_deltas[1] if t75_aoe_deltas.size() > 1 else -1,
			t75_aoe_deltas[2] if t75_aoe_deltas.size() > 2 else -1
		]
	)
	# Projectile Z_PROJECTILE_BAND=36: a real arrow (no swing active, so no deflect) hurts at dz=35/36 and passes through at dz=37.
	var t75_proj_deltas: Array[int] = []
	for t75_dz in [35.0, 36.0, 37.0]:
		_arena.reset_arena(1)
		await _step_frames(2)
		var t75_p_dummy := _arena.enemy_container.get_child(0) as EnemyController
		t75_p_dummy.global_position = Vector2(-500.0, CombatArena.FLOOR_Y)
		t75_p_dummy.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.invuln_frames = 0
		_player.reset_physics_interpolation()
		var t75_arrow := Projectile.new()
		t75_arrow.kind = Projectile.Kind.ARROW
		t75_arrow.velocity = Vector2(-600.0, 0.0)
		t75_arrow.depth_vel = 0.0
		t75_arrow.damage = 9
		t75_arrow.depth_z = float(t75_dz)
		t75_arrow.target_player = _player
		t75_arrow.enemy_container = _arena.enemy_container
		t75_arrow.prop_container = _arena.prop_container
		t75_arrow.slash_vfx = _arena.slash_vfx
		t75_arrow.global_position = Vector2(140.0, CombatArena.FLOOR_Y - 52.0 + float(t75_dz))
		_arena.projectile_container.add_child(t75_arrow)
		var t75_p_hp0 := _player.runtime.hp
		await _step_frames(20)
		t75_proj_deltas.append(t75_p_hp0 - _player.runtime.hp)
	_assert(
		t75_proj_deltas.size() == 3 and t75_proj_deltas[0] > 0 and t75_proj_deltas[1] > 0 and t75_proj_deltas[2] == 0,
		"T75 projectile Z_PROJECTILE_BAND=36 closed interval (arrow dmg=9): dz35 dmg=%d dz36 dmg=%d dz37 dmg=%d (expected >0/>0/0)" % [
			t75_proj_deltas[0] if t75_proj_deltas.size() > 0 else -1,
			t75_proj_deltas[1] if t75_proj_deltas.size() > 1 else -1,
			t75_proj_deltas[2] if t75_proj_deltas.size() > 2 else -1
		]
	)

	# Deflect Z_DEFLECT_BAND=46: a real swinging katana reflects an arrow at dz=45/46 and fails at dz=47.
	var t75_defl_counts: Array[int] = [0]
	var t75_defl_cb := func(_p: Node, _pr: Node, _pos: Vector2) -> void: t75_defl_counts[0] += 1
	CombatDirector.projectile_deflected.connect(t75_defl_cb)
	var t75_defl_ok: Array[bool] = []
	var t75_defl_dmg: Array[int] = []
	for t75_dz in [45.0, 46.0, 47.0]:
		_arena.reset_arena(1)
		await _step_frames(2)
		var t75_d_dummy := _arena.enemy_container.get_child(0) as EnemyController
		t75_d_dummy.global_position = Vector2(-500.0, CombatArena.FLOOR_Y)
		t75_d_dummy.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.reset_physics_interpolation()
		var t75_d_arrow := Projectile.new()
		t75_d_arrow.kind = Projectile.Kind.ARROW
		t75_d_arrow.velocity = Vector2(-560.0, 0.0)
		t75_d_arrow.depth_vel = 0.0
		t75_d_arrow.damage = 9
		t75_d_arrow.depth_z = float(t75_dz)
		t75_d_arrow.target_player = _player
		t75_d_arrow.enemy_container = _arena.enemy_container
		t75_d_arrow.prop_container = _arena.prop_container
		t75_d_arrow.slash_vfx = _arena.slash_vfx
		t75_d_arrow.global_position = Vector2(90.0, CombatArena.FLOOR_Y - 52.0 + float(t75_dz))
		_arena.projectile_container.add_child(t75_d_arrow)
		var t75_d_hp0 := _player.runtime.hp
		var t75_d_seen0 := t75_defl_counts[0]
		_player.inject_test_input(&"attack_light", Vector2i(1, 0))
		await _step_frames(16)
		var t75_d_reflected := is_instance_valid(t75_d_arrow) and t75_d_arrow.reflected_by_player
		t75_defl_ok.append(t75_defl_counts[0] > t75_d_seen0 and t75_d_reflected)
		t75_defl_dmg.append(t75_d_hp0 - _player.runtime.hp)
	CombatDirector.projectile_deflected.disconnect(t75_defl_cb)
	_assert(
		t75_defl_ok.size() == 3 and t75_defl_ok[0] and t75_defl_ok[1] and not t75_defl_ok[2]
		and t75_defl_dmg[0] == 0 and t75_defl_dmg[1] == 0 and t75_defl_dmg[2] == 0,
		"T75 deflect Z_DEFLECT_BAND=46 closed interval: dz45 deflected=%s dz46 deflected=%s dz47 deflected=%s, player dmg=%d/%d/%d (expected T/T/F, 0/0/0)" % [
			t75_defl_ok[0] if t75_defl_ok.size() > 0 else false,
			t75_defl_ok[1] if t75_defl_ok.size() > 1 else false,
			t75_defl_ok[2] if t75_defl_ok.size() > 2 else false,
			t75_defl_dmg[0] if t75_defl_dmg.size() > 0 else -1,
			t75_defl_dmg[1] if t75_defl_dmg.size() > 1 else -1,
			t75_defl_dmg[2] if t75_defl_dmg.size() > 2 else -1
		]
	)
	# Hazard Z_HAZARD_BAND=40: real HazardZone fire (via CombatArena._spawn_fire) burns at dz=39/40 and spares at dz=41.
	var t75_haz_deltas: Array[int] = []
	for t75_dz in [39.0, 40.0, 41.0]:
		_arena.reset_arena(1)
		await _step_frames(2)
		var t75_h_dummy := _arena.enemy_container.get_child(0) as EnemyController
		t75_h_dummy.global_position = Vector2(-500.0, CombatArena.FLOOR_Y)
		t75_h_dummy.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(0.0)
		_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.invuln_frames = 0
		_player.reset_physics_interpolation()
		var t75_h_hp0 := _player.runtime.hp
		_arena._spawn_fire(0.0, HazardZone.Allegiance.NEUTRAL, float(t75_dz))
		await _step_frames(4)
		t75_haz_deltas.append(t75_h_hp0 - _player.runtime.hp)
	_assert(
		t75_haz_deltas.size() == 3 and t75_haz_deltas[0] == 3 and t75_haz_deltas[1] == 3 and t75_haz_deltas[2] == 0,
		"T75 hazard Z_HAZARD_BAND=40 closed interval (PLAYER_BURN_DAMAGE=3): dz39 dmg=%d dz40 dmg=%d dz41 dmg=%d (expected 3/3/0)" % [
			t75_haz_deltas[0] if t75_haz_deltas.size() > 0 else -1,
			t75_haz_deltas[1] if t75_haz_deltas.size() > 1 else -1,
			t75_haz_deltas[2] if t75_haz_deltas.size() > 2 else -1
		]
	)

	# T79 (Wave 9-A W1-4: moving depth-evade band + whiff back-exposure + alignment-band pure functions)
	# API under test: PlayerController.is_depth_evading()/incoming_z_band(), EnemyController freeze-frame
	# _judge_whiff_now() after _step_body_25d, CombatDirector.whiff_back_exposed, DepthPlane alignment helpers.
	# Swing driving paradigm: real _start_enemy_attack()/_prepare_strike(), then fast-forward telegraph by
	# _state_frame = telegraph_frames - 1 so exactly one telegraph tick runs; moving cases re-pin player z
	# after every physics frame (drift direction chosen so the boundary side cannot flip).
	ProgressionManager.reset_for_tests()
	CombatDirector.reset_arena_state()
	SettingsManager.reset_for_tests()
	_arena.moon_rule = {}
	# A1 pure band arithmetic: standing keeps the band; RUN + W/S held narrows x0.6 up to 58, 220 exempt.
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.state = PlayerController.State.IDLE
	await _step_frames(1)
	var t79_a1_stand_ok := is_equal_approx(_player.incoming_z_band(40.0), 40.0) \
		and is_equal_approx(_player.incoming_z_band(46.0), 46.0) \
		and is_equal_approx(_player.incoming_z_band(220.0), 220.0) \
		and not _player.is_depth_evading()
	_assert(t79_a1_stand_ok, "T79-A1 standing incoming_z_band unchanged (40/46/220, evading=%s)" % _player.is_depth_evading())
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 1.0)
	await _step_frames(2)
	var t79_a1_move_ok := _player.is_depth_evading() \
		and absf(_player.incoming_z_band(40.0) - 24.0) <= 0.01 \
		and absf(_player.incoming_z_band(46.0) - 27.6) <= 0.01 \
		and absf(_player.incoming_z_band(58.0) - 34.8) <= 0.01 \
		and absf(_player.incoming_z_band(220.0) - 220.0) <= 0.01
	_assert(
		t79_a1_move_ok,
		"T79-A1 moving(RUN+S) incoming_z_band x0.6: 40->%.2f 46->%.2f 58->%.2f 220->%.2f evading=%s" % [
			_player.incoming_z_band(40.0), _player.incoming_z_band(46.0),
			_player.incoming_z_band(58.0), _player.incoming_z_band(220.0), _player.is_depth_evading()
		]
	)
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	await _step_frames(1)
	# A5 state matrix (pure predicate): air/attack/dash/hurt/perfect-window and A/D-only never narrow; W+A does.
	var t79_a5_ok := true
	for t79_st in [PlayerController.State.JUMP_RISE, PlayerController.State.AIR_FALL, PlayerController.State.ATTACK_ACTIVE, PlayerController.State.DASH, PlayerController.State.HURT, PlayerController.State.PERFECT_DODGE_WINDOW]:
		_player.state = t79_st
		_player._live_move_z = 1.0
		_player._grounded_25d = not (t79_st in [PlayerController.State.JUMP_RISE, PlayerController.State.AIR_FALL])
		_player.runtime.is_grounded = _player._grounded_25d
		if _player.is_depth_evading():
			t79_a5_ok = false
	_player.state = PlayerController.State.RUN
	_player._grounded_25d = true
	_player.runtime.is_grounded = true
	_player._live_move_z = 0.0
	if _player.is_depth_evading():
		t79_a5_ok = false # A/D-only: horizontal input alone must not narrow
	_player._live_move_z = -1.0
	if not _player.is_depth_evading():
		t79_a5_ok = false # W+A diagonal (move_z held) must narrow
	_player._live_move_z = 0.0
	_player.state = PlayerController.State.IDLE
	_assert(t79_a5_ok, "T79-A5 depth-evade state matrix: JUMP_RISE/AIR_FALL/ATTACK_ACTIVE/DASH/HURT/PERFECT_DODGE_WINDOW + A/D-only no-narrow, W+A diagonal narrows")
	# A2 standing regression (ArmoredGuard real swing, 40 band): dz39/40 hit, dz41 miss.
	var t79_a2_dmg: Array[int] = []
	for t79_dz in [39.0, 40.0, 41.0]:
		_arena.reset_arena(3)
		await _step_frames(2)
		var t79_a2_g := _arena.enemy_container.get_child(0) as EnemyController
		t79_a2_g.set_depth_z(0.0)
		t79_a2_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_a2_g.velocity = Vector2.ZERO
		t79_a2_g.depth_vel = 0.0
		t79_a2_g.runtime.facing = 1
		t79_a2_g.runtime.exposed_back_frames = 0
		t79_a2_g.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(float(t79_dz))
		_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + float(t79_dz))
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_a2_g._start_enemy_attack()
		t79_a2_g._state_frame = t79_a2_g.telegraph_frames - 1
		var t79_a2_hp0 := _player.runtime.hp
		for t79_i in range(30):
			await _step_frames(1)
			if t79_a2_g.state == EnemyController.State.ATTACK_RECOVERY:
				break
		t79_a2_dmg.append(t79_a2_hp0 - _player.runtime.hp)
	_assert(
		t79_a2_dmg.size() == 3 and t79_a2_dmg[0] > 0 and t79_a2_dmg[1] > 0 and t79_a2_dmg[2] == 0,
		"T79-A2 standing guard 40-band closed interval: dz39 dmg=%d dz40 dmg=%d dz41 dmg=%d (expected >0/>0/0)" % [
			t79_a2_dmg[0] if t79_a2_dmg.size() > 0 else -1,
			t79_a2_dmg[1] if t79_a2_dmg.size() > 1 else -1,
			t79_a2_dmg[2] if t79_a2_dmg.size() > 2 else -1
		]
	)
	# A3+A4 moving guard band (40 -> 24): dz24 hits; dz25/32/40 miss; dz-32 with W held (away) misses symmetrically.
	var t79_a3_ok := true
	var t79_a3_log := ""
	for t79_case in [[24.0, -1.0, true], [25.0, 1.0, false], [32.0, 1.0, false], [40.0, 1.0, false], [-32.0, -1.0, false]]:
		var t79_a3_dz: float = float(t79_case[0])
		var t79_a3_mz: float = float(t79_case[1])
		var t79_a3_expect: bool = bool(t79_case[2])
		_arena.reset_arena(3)
		await _step_frames(2)
		var t79_a3_g := _arena.enemy_container.get_child(0) as EnemyController
		t79_a3_g.set_depth_z(0.0)
		t79_a3_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_a3_g.velocity = Vector2.ZERO
		t79_a3_g.depth_vel = 0.0
		t79_a3_g.runtime.facing = 1
		t79_a3_g.runtime.exposed_back_frames = 0
		t79_a3_g.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, t79_a3_mz)
		_player.set_depth_z(t79_a3_dz)
		_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + t79_a3_dz)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_a3_g._start_enemy_attack()
		t79_a3_g._state_frame = t79_a3_g.telegraph_frames - 1
		var t79_a3_hp0 := _player.runtime.hp
		for t79_i in range(30):
			await _step_frames(1)
			_player.set_depth_z(t79_a3_dz)
			_player.depth_vel = 0.0
			if t79_a3_g.state == EnemyController.State.ATTACK_RECOVERY:
				break
		var t79_a3_hit := _player.runtime.hp < t79_a3_hp0
		if t79_a3_hit != t79_a3_expect:
			t79_a3_ok = false
		t79_a3_log += "dz=%.0f mz=%.0f hit=%s;" % [t79_a3_dz, t79_a3_mz, t79_a3_hit]
	_assert(t79_a3_ok, "T79-A3/A4 moving guard narrowed band 24: %s (expected hit only at dz24mz-1)" % t79_a3_log)
	# A3 stop recovery: same dz32 misses while holding S, hits again once move_z returns to 0.
	var t79_a3s_hits: Array[bool] = []
	for t79_a3s_moving in [true, false]:
		_arena.reset_arena(3)
		await _step_frames(2)
		var t79_a3s_g := _arena.enemy_container.get_child(0) as EnemyController
		t79_a3s_g.set_depth_z(0.0)
		t79_a3s_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_a3s_g.velocity = Vector2.ZERO
		t79_a3s_g.depth_vel = 0.0
		t79_a3s_g.runtime.facing = 1
		t79_a3s_g.runtime.exposed_back_frames = 0
		t79_a3s_g.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 1.0 if t79_a3s_moving else 0.0)
		_player.set_depth_z(32.0)
		_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 32.0)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_a3s_g._start_enemy_attack()
		t79_a3s_g._state_frame = t79_a3s_g.telegraph_frames - 1
		var t79_a3s_hp0 := _player.runtime.hp
		for t79_i in range(30):
			await _step_frames(1)
			_player.set_depth_z(32.0)
			_player.depth_vel = 0.0
			if t79_a3s_g.state == EnemyController.State.ATTACK_RECOVERY:
				break
		t79_a3s_hits.append(_player.runtime.hp < t79_a3s_hp0)
	_assert(
		t79_a3s_hits.size() == 2 and not t79_a3s_hits[0] and t79_a3s_hits[1],
		"T79-A3 stop recovery at dz32: moving hit=%s standing hit=%s (expected false/true)" % [
			t79_a3s_hits[0] if t79_a3s_hits.size() > 0 else "?", t79_a3s_hits[1] if t79_a3s_hits.size() > 1 else "?"
		]
	)
	# A6 Boss 46 band (WARDEN SWEEP): moving dz27 (W toward boss) hits 27.6 band; dz28 (S away) misses and whiff-grants.
	var t79_a6_ok := true
	var t79_a6_log := ""
	for t79_case in [[27.0, -1.0, true, 0], [28.0, 1.0, false, 45]]:
		var t79_a6_dz: float = float(t79_case[0])
		var t79_a6_mz: float = float(t79_case[1])
		var t79_a6_expect_hit: bool = bool(t79_case[2])
		var t79_a6_expect_exp: int = int(t79_case[3])
		_arena.reset_arena(11)
		await _step_frames(2)
		var t79_a6_b := _arena.enemy_container.get_child(0) as ChapterBoss
		t79_a6_b.set_depth_z(0.0)
		t79_a6_b.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_a6_b.velocity = Vector2.ZERO
		t79_a6_b.depth_vel = 0.0
		t79_a6_b.runtime.facing = 1
		t79_a6_b.runtime.exposed_back_frames = 0
		t79_a6_b.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, t79_a6_mz)
		_player.set_depth_z(t79_a6_dz)
		_player.global_position = Vector2(260.0, CombatArena.FLOOR_Y + t79_a6_dz)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_a6_b.move = ChapterBoss.Move.SWEEP
		t79_a6_b._prepare_strike(false)
		t79_a6_b._state_frame = t79_a6_b.telegraph_frames - 1
		var t79_a6_hp0 := _player.runtime.hp
		for t79_i in range(30):
			await _step_frames(1)
			_player.set_depth_z(t79_a6_dz)
			_player.depth_vel = 0.0
			if t79_a6_b.state == EnemyController.State.ATTACK_RECOVERY:
				break
		var t79_a6_hit := _player.runtime.hp < t79_a6_hp0
		if t79_a6_hit != t79_a6_expect_hit or t79_a6_b.runtime.exposed_back_frames != t79_a6_expect_exp:
			t79_a6_ok = false
		t79_a6_log += "dz=%.0f hit=%s exp=%d;" % [t79_a6_dz, t79_a6_hit, t79_a6_b.runtime.exposed_back_frames]
	_assert(t79_a6_ok, "T79-A6 boss SWEEP 46 band moving: %s (expected dz27 hit/exp0, dz28 miss/exp45)" % t79_a6_log)
	# A7+B14 MOON full-lane exemption: dz140 while holding S still hits and never whiff-grants.
	_arena.reset_arena(11)
	await _step_frames(2)
	var t79_a7_b := _arena.enemy_container.get_child(0) as ChapterBoss
	t79_a7_b.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_a7_b.set_depth_z(-64.0)
	t79_a7_b.velocity = Vector2.ZERO
	t79_a7_b.depth_vel = 0.0
	t79_a7_b.runtime.facing = 1
	t79_a7_b.runtime.exposed_back_frames = 0
	t79_a7_b.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 1.0)
	_player.set_depth_z(76.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 76.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_a7_b.move = ChapterBoss.Move.MOON
	t79_a7_b._prepare_strike(false)
	t79_a7_b._state_frame = t79_a7_b.telegraph_frames - 1
	var t79_a7_hp0 := _player.runtime.hp
	for t79_i in range(30):
		await _step_frames(1)
		_player.set_depth_z(76.0)
		_player.depth_vel = 0.0
		if t79_a7_b.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_a7_moon_ok := _player.runtime.hp < t79_a7_hp0 and t79_a7_b.runtime.exposed_back_frames == 0
	_assert(t79_a7_moon_ok, "T79-A7/B14 MOON 220-band exempt at dz140 moving: hit=%s exposed=%d (expected true/0)" % [_player.runtime.hp < t79_a7_hp0, t79_a7_b.runtime.exposed_back_frames])
	# A8a clash-band regression (T44 paradigm, player holding S at dz40): 46 clash band must not narrow.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_cl_g := _arena.enemy_container.get_child(0) as EnemyController
	_player.set_depth_z(40.0)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y + 40.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_cl_g.set_depth_z(0.0)
	t79_cl_g.global_position = Vector2(96.0, CombatArena.FLOOR_Y)
	t79_cl_g.velocity = Vector2.ZERO
	t79_cl_g.depth_vel = 0.0
	t79_cl_g.runtime.exposed_back_frames = 0
	t79_cl_g.reset_physics_interpolation()
	_player.skill_i_cd = 2.0
	var t79_cl_hp0 := _player.runtime.hp
	var t79_cl_poise0 := t79_cl_g.runtime.poise
	var t79_cl_seen: Array[bool] = [false]
	var t79_cl_cb := func(_p: Node, _e: Node, _pos: Vector2) -> void: t79_cl_seen[0] = true
	CombatDirector.blade_clashed.connect(t79_cl_cb)
	_player.inject_test_input(&"attack_heavy", Vector2i(1, 0), 0.0, false, 1.0)
	for t79_i in range(8):
		await _step_frames(1)
		_player.set_depth_z(40.0)
		_player.depth_vel = 0.0
	var t79_c_seg := HitboxSegmentData.new()
	t79_c_seg.box_offset = t79_cl_g.attack_box_offset
	t79_c_seg.box_size = t79_cl_g.attack_box_size
	var t79_c_eff := HitEffectData.new()
	t79_c_eff.damage = 22
	t79_c_seg.effect = t79_c_eff
	t79_cl_g.state = EnemyController.State.ATTACK_ACTIVE
	t79_cl_g._state_frame = 1
	t79_cl_g.hitbox.activate(t79_cl_g, 991, t79_c_seg, &"enemy_attack", "Guard Slash", -1)
	for t79_i in range(6):
		await _step_frames(1)
		_player.set_depth_z(40.0)
		_player.depth_vel = 0.0
	CombatDirector.blade_clashed.disconnect(t79_cl_cb)
	_assert(
		t79_cl_seen[0] and _player.runtime.hp == t79_cl_hp0 and t79_cl_g.runtime.poise == t79_cl_poise0 - 45 \
			and _player.skill_i_cd <= 1.22 and t79_cl_g.runtime.exposed_back_frames == 0,
		"T79-A8/B20 clash band not narrowed while holding S (dz40 clash=%s hpOK=%s poise %d->%d cd=%.2f exposed=%d): clashed swing grants no whiff exposure" % [
			t79_cl_seen[0], _player.runtime.hp == t79_cl_hp0, t79_cl_poise0, t79_cl_g.runtime.poise,
			_player.skill_i_cd, t79_cl_g.runtime.exposed_back_frames
		]
	)
	# A8b perfect-dodge sensor regression: dz44 (>27.6 narrowed, <=46 sensor band) while moving still triggers.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_se_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_se_g.set_depth_z(0.0)
	t79_se_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_se_g.velocity = Vector2.ZERO
	t79_se_g.depth_vel = 0.0
	t79_se_g.runtime.facing = 1
	t79_se_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 1.0)
	_player.set_depth_z(44.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 44.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_se_g._start_enemy_attack()
	t79_se_g._state_frame = t79_se_g.telegraph_frames - 2
	_player.runtime.perfect_dodge_window_frames = 10
	for t79_i in range(5):
		await _step_frames(1)
		_player.set_depth_z(44.0)
		_player.depth_vel = 0.0
		if _player.state == PlayerController.State.PERFECT_DODGE_WINDOW:
			break
	var t79_sensor_ok := _player.state == PlayerController.State.PERFECT_DODGE_WINDOW
	CombatDirector.end_slowmo()
	_assert(t79_sensor_ok, "T79-A8 perfect-dodge sensor unaffected by move narrowing (dz44 moving, state=%s)" % _player.state)
	# B9+B10 main whiff path: guard swing at dz41 grants exactly 45 at the freeze frame (0 during active), frontal heavy cashes in.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b9_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b9_g.set_depth_z(0.0)
	t79_b9_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b9_g.velocity = Vector2.ZERO
	t79_b9_g.depth_vel = 0.0
	t79_b9_g.runtime.facing = 1
	t79_b9_g.runtime.exposed_back_frames = 0
	t79_b9_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b9_g._start_enemy_attack()
	t79_b9_g._state_frame = t79_b9_g.telegraph_frames - 1
	var t79_b9_active_zero := false
	var t79_b9_done := false
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b9_g.state == EnemyController.State.ATTACK_ACTIVE:
			t79_b9_active_zero = t79_b9_g.runtime.exposed_back_frames == 0
		if t79_b9_g.state == EnemyController.State.ATTACK_RECOVERY:
			t79_b9_done = true
			break
	var t79_b9_exposed := t79_b9_g.runtime.exposed_back_frames
	_assert(
		t79_b9_done and t79_b9_active_zero and t79_b9_exposed == 45,
		"T79-B9 whiff grant at freeze frame: swingDone=%s activeExposed0=%s exposed=%d (expected true/true/45)" % [
			t79_b9_done, t79_b9_active_zero, t79_b9_exposed
		]
	)
	var t79_b10_poise0 := t79_b9_g.runtime.poise
	var t79_b10_out := t79_b9_g.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b9_g.global_position + Vector2(60.0, 0.0))
	var t79_b10_expect_poise := maxi(0, t79_b10_poise0 - int(round(float(heavy_eff.poise_damage) * 2.0)))
	_assert(
		bool(t79_b10_out.get("back_break", false)) and t79_b9_g.runtime.exposed_back_frames == 0 \
			and t79_b9_g.runtime.poise == t79_b10_expect_poise,
		"T79-B10 whiff cash-in frontal heavy: back_break=%s poise %d->%d (expected %d) exposed=%d" % [
			bool(t79_b10_out.get("back_break", false)), t79_b10_poise0, t79_b9_g.runtime.poise,
			t79_b10_expect_poise, t79_b9_g.runtime.exposed_back_frames
		]
	)
	# B11 expiry safe band (never assert the exact 44/45 boundary): <=43f after grant still cashes in, >=46f expired.
	var t79_b11_results: Array[bool] = []
	for t79_b11_wait in [43, 46]:
		_arena.reset_arena(3)
		await _step_frames(2)
		var t79_b11_g := _arena.enemy_container.get_child(0) as EnemyController
		t79_b11_g.set_depth_z(0.0)
		t79_b11_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_b11_g.velocity = Vector2.ZERO
		t79_b11_g.depth_vel = 0.0
		t79_b11_g.runtime.facing = 1
		t79_b11_g.runtime.exposed_back_frames = 0
		t79_b11_g.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(41.0)
		_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_b11_g._start_enemy_attack()
		t79_b11_g._state_frame = t79_b11_g.telegraph_frames - 1
		for t79_i in range(30):
			await _step_frames(1)
			if t79_b11_g.state == EnemyController.State.ATTACK_RECOVERY:
				break
		for t79_w in range(int(t79_b11_wait)):
			await _step_frames(1)
			t79_b11_g.set_depth_z(0.0)
			t79_b11_g.depth_vel = 0.0
			t79_b11_g.velocity = Vector2.ZERO
		var t79_b11_out := t79_b11_g.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b11_g.global_position + Vector2(60.0, 0.0))
		t79_b11_results.append(bool(t79_b11_out.get("back_break", false)))
	_assert(
		t79_b11_results.size() == 2 and t79_b11_results[0] and not t79_b11_results[1],
		"T79-B11 whiff expiry safe band: back_break at +43f=%s at +46f=%s (expected true/false)" % [
			t79_b11_results[0] if t79_b11_results.size() > 0 else "?", t79_b11_results[1] if t79_b11_results.size() > 1 else "?"
		]
	)
	# B12 far away never grants: player entirely outside the hitbox X rect for the whole swing.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b12_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b12_g.set_depth_z(0.0)
	t79_b12_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b12_g.velocity = Vector2.ZERO
	t79_b12_g.depth_vel = 0.0
	t79_b12_g.runtime.facing = 1
	t79_b12_g.runtime.exposed_back_frames = 0
	t79_b12_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(-80.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b12_g._start_enemy_attack()
	t79_b12_g._state_frame = t79_b12_g.telegraph_frames - 1
	var t79_b12_done := false
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b12_g.state == EnemyController.State.ATTACK_RECOVERY:
			t79_b12_done = true
			break
	_assert(
		t79_b12_done and t79_b12_g.runtime.exposed_back_frames == 0,
		"T79-B12 out-of-rect whiff never grants: swingDone=%s exposed=%d (expected true/0)" % [
			t79_b12_done, t79_b12_g.runtime.exposed_back_frames
		]
	)
	# B13 clean hit never grants: dz0 swing damages the player and leaves exposed at 0.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b13_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b13_g.set_depth_z(0.0)
	t79_b13_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b13_g.velocity = Vector2.ZERO
	t79_b13_g.depth_vel = 0.0
	t79_b13_g.runtime.facing = 1
	t79_b13_g.runtime.exposed_back_frames = 0
	t79_b13_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b13_g._start_enemy_attack()
	t79_b13_g._state_frame = t79_b13_g.telegraph_frames - 1
	var t79_b13_hp0 := _player.runtime.hp
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b13_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	_assert(
		_player.runtime.hp < t79_b13_hp0 and t79_b13_g.runtime.exposed_back_frames == 0,
		"T79-B13 clean hit grants nothing: playerHit=%s exposed=%d (expected true/0)" % [
			_player.runtime.hp < t79_b13_hp0, t79_b13_g.runtime.exposed_back_frames
		]
	)
	# B15 linkage: boss SWEEP (46 band), player holding S at dz37 (outside 27.6 narrowed, inside raw 46) whiffs, then cashes in.
	_arena.reset_arena(11)
	await _step_frames(2)
	var t79_b15_b := _arena.enemy_container.get_child(0) as ChapterBoss
	t79_b15_b.set_depth_z(0.0)
	t79_b15_b.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b15_b.velocity = Vector2.ZERO
	t79_b15_b.depth_vel = 0.0
	t79_b15_b.runtime.facing = 1
	t79_b15_b.runtime.exposed_back_frames = 0
	t79_b15_b.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 1.0)
	_player.set_depth_z(37.0)
	_player.global_position = Vector2(260.0, CombatArena.FLOOR_Y + 37.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b15_b.move = ChapterBoss.Move.SWEEP
	t79_b15_b._prepare_strike(false)
	t79_b15_b._state_frame = t79_b15_b.telegraph_frames - 1
	var t79_b15_hp0 := _player.runtime.hp
	for t79_i in range(30):
		await _step_frames(1)
		_player.set_depth_z(37.0)
		_player.depth_vel = 0.0
		if t79_b15_b.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b15_poise0 := t79_b15_b.runtime.poise
	var t79_b15_out := t79_b15_b.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b15_b.global_position + Vector2(60.0, 0.0))
	var t79_b15_expect_poise := maxi(0, t79_b15_poise0 - int(round(float(heavy_eff.poise_damage) * 2.0)))
	_assert(
		_player.runtime.hp == t79_b15_hp0 and t79_b15_b.runtime.exposed_back_frames == 0 \
			and bool(t79_b15_out.get("back_break", false)) and t79_b15_b.runtime.poise == t79_b15_expect_poise,
		"T79-B15 move-narrow linkage (SWEEP dz37 moving): unhit=%s back_break=%s poise %d->%d exposedAfter=%d" % [
			_player.runtime.hp == t79_b15_hp0, bool(t79_b15_out.get("back_break", false)),
			t79_b15_poise0, t79_b15_b.runtime.poise, t79_b15_b.runtime.exposed_back_frames
		]
	)
	# B16 no-stacking (maxi semantics): dash-through residual R, then a fresh whiff grant yields max(R_at_judge, 45) = 45.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b16_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b16_g.set_depth_z(0.0)
	t79_b16_g.global_position = Vector2(_player.global_position.x + 64.0, CombatArena.FLOOR_Y)
	t79_b16_g.reset_physics_interpolation()
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(13)
	var t79_b16_resid := t79_b16_g.runtime.exposed_back_frames
	t79_b16_g.set_depth_z(0.0)
	t79_b16_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b16_g.velocity = Vector2.ZERO
	t79_b16_g.depth_vel = 0.0
	t79_b16_g.runtime.facing = 1
	t79_b16_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b16_g._start_enemy_attack()
	t79_b16_g._state_frame = t79_b16_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b16_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b16_after := t79_b16_g.runtime.exposed_back_frames
	_assert(
		t79_b16_resid > 0 and t79_b16_resid < 45 and t79_b16_after == maxi(t79_b16_resid, 45),
		"T79-B16 whiff grant max-semantics over dash-through residual: R=%d after=%d (expected max(R,45)=45)" % [
			t79_b16_resid, t79_b16_after
		]
	)
	# B17 shadow 75f window is not washed down by a whiff grant (maxi keeps the larger residual).
	ProgressionManager.reset_for_tests()
	ProgressionManager.toggle_free_keystone(&"node_shadow_4")
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b17_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b17_g.set_depth_z(0.0)
	t79_b17_g.global_position = Vector2(_player.global_position.x + 64.0, CombatArena.FLOOR_Y)
	t79_b17_g.reset_physics_interpolation()
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(13)
	var t79_b17_resid := t79_b17_g.runtime.exposed_back_frames
	t79_b17_g.set_depth_z(0.0)
	t79_b17_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b17_g.velocity = Vector2.ZERO
	t79_b17_g.depth_vel = 0.0
	t79_b17_g.runtime.facing = 1
	t79_b17_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b17_g._start_enemy_attack()
	t79_b17_g._state_frame = t79_b17_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b17_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b17_after := t79_b17_g.runtime.exposed_back_frames
	ProgressionManager.reset_for_tests()
	_assert(
		t79_b17_resid >= 60 and t79_b17_after > 45 and t79_b17_after >= t79_b17_resid - 12,
		"T79-B17 shadow 75f window survives whiff grant: resid75=%d after=%d (expected still >45, not washed to 45)" % [
			t79_b17_resid, t79_b17_after
		]
	)
	# B18 non-melee / area swings never grant: bow ranged shot and boss MAGMA_PILLARS both stay at exposed 0.
	_arena.reset_arena(8)
	await _step_frames(2)
	var t79_b18_bow: EnemyController = null
	for t79_ch in _arena.enemy_container.get_children():
		if t79_ch is EnemyController and (t79_ch as EnemyController).archetype == EnemyController.Archetype.BOW_ASHIGARU:
			t79_b18_bow = t79_ch as EnemyController
			break
	for t79_ch in _arena.enemy_container.get_children():
		if t79_ch is EnemyController and t79_ch != t79_b18_bow:
			(t79_ch as EnemyController).global_position = Vector2(-620.0, CombatArena.FLOOR_Y)
			(t79_ch as EnemyController).reset_physics_interpolation()
	t79_b18_bow.set_depth_z(0.0)
	t79_b18_bow.global_position = Vector2(340.0, CombatArena.FLOOR_Y)
	t79_b18_bow.velocity = Vector2.ZERO
	t79_b18_bow.depth_vel = 0.0
	t79_b18_bow.runtime.facing = -1
	t79_b18_bow.runtime.exposed_back_frames = 0
	t79_b18_bow.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(140.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = -1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b18_bow._ranged_shot_queued = true
	t79_b18_bow._start_enemy_attack()
	t79_b18_bow._state_frame = t79_b18_bow.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b18_bow.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b18_bow_exposed := t79_b18_bow.runtime.exposed_back_frames
	var t79_b18_bow_ok := t79_b18_bow_exposed == 0
	_arena.reset_arena(11)
	await _step_frames(2)
	var t79_b18_b := _arena.enemy_container.get_child(0) as ChapterBoss
	t79_b18_b.set_depth_z(0.0)
	t79_b18_b.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b18_b.velocity = Vector2.ZERO
	t79_b18_b.depth_vel = 0.0
	t79_b18_b.runtime.facing = 1
	t79_b18_b.runtime.exposed_back_frames = 0
	t79_b18_b.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(47.0)
	_player.global_position = Vector2(260.0, CombatArena.FLOOR_Y + 47.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b18_b.move = ChapterBoss.Move.MAGMA_PILLARS
	t79_b18_b._prepare_strike(false)
	t79_b18_b._state_frame = t79_b18_b.telegraph_frames - 1
	for t79_i in range(40):
		await _step_frames(1)
		if t79_b18_b.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b18_magma_exposed := t79_b18_b.runtime.exposed_back_frames
	var t79_b18_magma_ok := t79_b18_magma_exposed == 0
	_assert(
		t79_b18_bow_ok and t79_b18_magma_ok,
		"T79-B18 non-melee/area swings grant nothing: bowRanged exposed=%d magma exposed=%d (expected 0/0)" % [
			t79_b18_bow_exposed, t79_b18_magma_exposed
		]
	)
	# B19 invulnerability gate: player invuln for the whole swing -> out-of-band overlap still grants nothing.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b19_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b19_g.set_depth_z(0.0)
	t79_b19_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b19_g.velocity = Vector2.ZERO
	t79_b19_g.depth_vel = 0.0
	t79_b19_g.runtime.facing = 1
	t79_b19_g.runtime.exposed_back_frames = 0
	t79_b19_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 30
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b19_g._start_enemy_attack()
	t79_b19_g._state_frame = t79_b19_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b19_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	_assert(
		t79_b19_g.runtime.exposed_back_frames == 0,
		"T79-B19 invuln gate: exposed=%d while player invuln through whole swing (expected 0)" % t79_b19_g.runtime.exposed_back_frames
	)
	# B20 counter-interrupt gate: heavy counter-break during telegraph cancels the swing; nothing is granted even frames later.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b20_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b20_g.set_depth_z(0.0)
	t79_b20_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b20_g.velocity = Vector2.ZERO
	t79_b20_g.depth_vel = 0.0
	t79_b20_g.runtime.facing = 1
	t79_b20_g.runtime.exposed_back_frames = 0
	t79_b20_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b20_g._start_enemy_attack()
	t79_b20_g._state_frame = 8
	var t79_b20_out := t79_b20_g.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b20_g.global_position + Vector2(60.0, 0.0))
	var t79_b20_counter := bool(t79_b20_out.get("counter_break", false))
	await _step_frames(8)
	_assert(
		t79_b20_counter and t79_b20_g.runtime.exposed_back_frames == 0,
		"T79-B20 counter-interrupted swing grants nothing: counter_break=%s exposed=%d after 8f (expected true/0)" % [
			t79_b20_counter, t79_b20_g.runtime.exposed_back_frames
		]
	)
	# B21 hit latch revokes the grant: out-of-band on early active frames, step into band at active frame 2 and get hit.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b21_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b21_g.set_depth_z(0.0)
	t79_b21_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b21_g.velocity = Vector2.ZERO
	t79_b21_g.depth_vel = 0.0
	t79_b21_g.runtime.facing = 1
	t79_b21_g.runtime.exposed_back_frames = 0
	t79_b21_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b21_g._start_enemy_attack()
	t79_b21_g._state_frame = t79_b21_g.telegraph_frames - 1
	var t79_b21_hp0 := _player.runtime.hp
	var t79_b21_moved_in := false
	var t79_b21_done := false
	for t79_i in range(30):
		await _step_frames(1)
		if not t79_b21_moved_in and t79_b21_g.state == EnemyController.State.ATTACK_ACTIVE:
			await _step_frames(1)
			_player.set_depth_z(0.0)
			_player.velocity = Vector2.ZERO
			_player.depth_vel = 0.0
			t79_b21_moved_in = true
		if t79_b21_g.state == EnemyController.State.ATTACK_RECOVERY:
			t79_b21_done = true
			break
	_assert(
		t79_b21_moved_in and t79_b21_done and _player.runtime.hp < t79_b21_hp0 and t79_b21_g.runtime.exposed_back_frames == 0,
		"T79-B21 late step-in latch revokes grant: hit=%s exposed=%d (expected true/0)" % [
			_player.runtime.hp < t79_b21_hp0, t79_b21_g.runtime.exposed_back_frames
		]
	)
	# B22 z-band both-side boundaries: 40-band dz40 hits/no-grant; 46-band dz46 hits/no-grant, dz47 misses/grants.
	var t79_b22_ok := true
	var t79_b22_log := ""
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b22_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b22_g.set_depth_z(0.0)
	t79_b22_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b22_g.velocity = Vector2.ZERO
	t79_b22_g.depth_vel = 0.0
	t79_b22_g.runtime.facing = 1
	t79_b22_g.runtime.exposed_back_frames = 0
	t79_b22_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(40.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 40.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b22_g._start_enemy_attack()
	t79_b22_g._state_frame = t79_b22_g.telegraph_frames - 1
	var t79_b22_hp0 := _player.runtime.hp
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b22_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	if not (_player.runtime.hp < t79_b22_hp0 and t79_b22_g.runtime.exposed_back_frames == 0):
		t79_b22_ok = false
	t79_b22_log += "guard40 hit=%s exp=%d;" % [_player.runtime.hp < t79_b22_hp0, t79_b22_g.runtime.exposed_back_frames]
	for t79_b22_case in [[46.0, true, 0], [47.0, false, 45]]:
		var t79_b22_dz: float = float(t79_b22_case[0])
		var t79_b22_expect_hit: bool = bool(t79_b22_case[1])
		var t79_b22_expect_exp: int = int(t79_b22_case[2])
		_arena.reset_arena(11)
		await _step_frames(2)
		var t79_b22_b := _arena.enemy_container.get_child(0) as ChapterBoss
		t79_b22_b.set_depth_z(0.0)
		t79_b22_b.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_b22_b.velocity = Vector2.ZERO
		t79_b22_b.depth_vel = 0.0
		t79_b22_b.runtime.facing = 1
		t79_b22_b.runtime.exposed_back_frames = 0
		t79_b22_b.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(t79_b22_dz)
		_player.global_position = Vector2(260.0, CombatArena.FLOOR_Y + t79_b22_dz)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_b22_b.move = ChapterBoss.Move.SWEEP
		t79_b22_b._prepare_strike(false)
		t79_b22_b._state_frame = t79_b22_b.telegraph_frames - 1
		var t79_b22_bhp0 := _player.runtime.hp
		for t79_i in range(30):
			await _step_frames(1)
			if t79_b22_b.state == EnemyController.State.ATTACK_RECOVERY:
				break
		var t79_b22_bhit := _player.runtime.hp < t79_b22_bhp0
		if t79_b22_bhit != t79_b22_expect_hit or t79_b22_b.runtime.exposed_back_frames != t79_b22_expect_exp:
			t79_b22_ok = false
		t79_b22_log += "sweep%.0f hit=%s exp=%d;" % [t79_b22_dz, t79_b22_bhit, t79_b22_b.runtime.exposed_back_frames]
	_assert(t79_b22_ok, "T79-B22 z-boundary pairs: %s (expected guard40 hit/0, sweep46 hit/0, sweep47 miss/45)" % t79_b22_log)
	# B23 whitelist positives: boss SWEEP/HAMMER/CUT/PHANTOM_MIRAGE at dz47 each grant 45; ordinary Striker/Ronin/Guard at dz41 grant 45.
	var t79_b23_ok := true
	var t79_b23_log := ""
	for t79_mv in [ChapterBoss.Move.SWEEP, ChapterBoss.Move.HAMMER, ChapterBoss.Move.CUT, ChapterBoss.Move.PHANTOM_MIRAGE]:
		var t79_b23_wave: int = 13 if t79_mv in [ChapterBoss.Move.CUT, ChapterBoss.Move.PHANTOM_MIRAGE] else 11
		_arena.reset_arena(t79_b23_wave)
		await _step_frames(2)
		var t79_b23_b := _arena.enemy_container.get_child(0) as ChapterBoss
		t79_b23_b.set_depth_z(0.0)
		t79_b23_b.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_b23_b.velocity = Vector2.ZERO
		t79_b23_b.depth_vel = 0.0
		t79_b23_b.runtime.facing = 1
		t79_b23_b.runtime.exposed_back_frames = 0
		t79_b23_b.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(47.0)
		_player.global_position = Vector2(260.0, CombatArena.FLOOR_Y + 47.0)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		match t79_mv:
			ChapterBoss.Move.SWEEP:
				t79_b23_b.move = ChapterBoss.Move.SWEEP
			ChapterBoss.Move.HAMMER:
				t79_b23_b.move = ChapterBoss.Move.HAMMER
			ChapterBoss.Move.CUT:
				t79_b23_b.move = ChapterBoss.Move.CUT
			ChapterBoss.Move.PHANTOM_MIRAGE:
				t79_b23_b.move = ChapterBoss.Move.PHANTOM_MIRAGE
		t79_b23_b._prepare_strike(false)
		t79_b23_b._state_frame = t79_b23_b.telegraph_frames - 1
		for t79_i in range(30):
			await _step_frames(1)
			if t79_b23_b.state == EnemyController.State.ATTACK_RECOVERY:
				break
		if t79_b23_b.runtime.exposed_back_frames != 45:
			t79_b23_ok = false
		t79_b23_log += "bossMove%d exp=%d;" % [int(t79_mv), t79_b23_b.runtime.exposed_back_frames]
	for t79_b23_w in [2, 6, 3]:
		_arena.reset_arena(int(t79_b23_w))
		await _step_frames(2)
		var t79_b23_e := _arena.enemy_container.get_child(0) as EnemyController
		t79_b23_e.set_depth_z(0.0)
		t79_b23_e.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_b23_e.velocity = Vector2.ZERO
		t79_b23_e.depth_vel = 0.0
		t79_b23_e.runtime.facing = 1
		t79_b23_e.runtime.exposed_back_frames = 0
		t79_b23_e.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(41.0)
		_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_b23_e._start_enemy_attack()
		t79_b23_e._state_frame = t79_b23_e.telegraph_frames - 1
		for t79_i in range(30):
			await _step_frames(1)
			if t79_b23_e.state == EnemyController.State.ATTACK_RECOVERY:
				break
		if t79_b23_e.runtime.exposed_back_frames != 45:
			t79_b23_ok = false
		t79_b23_log += "wave%d exp=%d;" % [int(t79_b23_w), t79_b23_e.runtime.exposed_back_frames]
	# B23 whitelist negatives: DIVE / FLAME_CHARGE full swings and SkyTengu dive gate all stay at exposed 0
	# (ranged bow, MAGMA area and MOON already asserted in T79-B18 / T79-A7 and folded into this checklist).
	for t79_b23_neg in [ChapterBoss.Move.DIVE, ChapterBoss.Move.FLAME_CHARGE]:
		_arena.reset_arena(11)
		await _step_frames(2)
		var t79_b23_nb := _arena.enemy_container.get_child(0) as ChapterBoss
		t79_b23_nb.set_depth_z(0.0)
		t79_b23_nb.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_b23_nb.velocity = Vector2.ZERO
		t79_b23_nb.depth_vel = 0.0
		t79_b23_nb.runtime.facing = 1
		t79_b23_nb.runtime.exposed_back_frames = 0
		t79_b23_nb.reset_physics_interpolation()
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(50.0)
		_player.global_position = Vector2(260.0, CombatArena.FLOOR_Y + 50.0)
		_player.velocity = Vector2.ZERO
		_player.depth_vel = 0.0
		_player.runtime.facing = 1
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		match t79_b23_neg:
			ChapterBoss.Move.DIVE:
				t79_b23_nb.move = ChapterBoss.Move.DIVE
			ChapterBoss.Move.FLAME_CHARGE:
				t79_b23_nb.move = ChapterBoss.Move.FLAME_CHARGE
		t79_b23_nb._prepare_strike(false)
		t79_b23_nb._state_frame = t79_b23_nb.telegraph_frames - 1
		for t79_i in range(45):
			await _step_frames(1)
			if t79_b23_nb.state == EnemyController.State.ATTACK_RECOVERY:
				break
		if t79_b23_nb.runtime.exposed_back_frames != 0:
			t79_b23_ok = false
		t79_b23_log += "negMove%d exp=%d;" % [int(t79_b23_neg), t79_b23_nb.runtime.exposed_back_frames]
	_arena.reset_arena(7)
	await _step_frames(2)
	var t79_b23_tengu: EnemyController = null
	for t79_ch in _arena.enemy_container.get_children():
		if t79_ch is EnemyController and (t79_ch as EnemyController).archetype == EnemyController.Archetype.SKY_TENGU:
			t79_b23_tengu = t79_ch as EnemyController
			break
	var t79_b23_tengu_ok := false
	if t79_b23_tengu != null:
		t79_b23_tengu.set_depth_z(0.0)
		t79_b23_tengu.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
		t79_b23_tengu.runtime.exposed_back_frames = 0
		t79_b23_tengu._swing_eligible = false
		_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
		_player.set_depth_z(47.0)
		_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 47.0)
		_player.runtime.invuln_frames = 0
		_player.state = PlayerController.State.IDLE
		_player.reset_physics_interpolation()
		t79_b23_tengu._judge_whiff_now()
		t79_b23_tengu_ok = not t79_b23_tengu._is_whiff_eligible() and t79_b23_tengu.runtime.exposed_back_frames == 0
	if not t79_b23_tengu_ok:
		t79_b23_ok = false
	t79_b23_log += "tenguEligibleGate=%s;" % t79_b23_tengu_ok
	_assert(
		t79_b23_ok and t79_b18_bow_ok and t79_b18_magma_ok and t79_a7_moon_ok,
		"T79-B23 whitelist: %s (boss SWEEP/HAMMER/CUT/MIRAGE + striker/ronin/guard grant 45; DIVE/FLAME_CHARGE/tengu/bow/magma/MOON grant 0)" % t79_b23_log
	)
	# B24 counter-break clears a whiff grant: grant first, then frontal heavy during the next telegraph frame 8.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b24_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b24_g.set_depth_z(0.0)
	t79_b24_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b24_g.velocity = Vector2.ZERO
	t79_b24_g.depth_vel = 0.0
	t79_b24_g.runtime.facing = 1
	t79_b24_g.runtime.exposed_back_frames = 0
	t79_b24_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b24_g._start_enemy_attack()
	t79_b24_g._state_frame = t79_b24_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b24_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b24_grant := t79_b24_g.runtime.exposed_back_frames
	t79_b24_g.state = EnemyController.State.ATTACK_TELEGRAPH
	t79_b24_g._state_frame = 8
	var t79_b24_out := t79_b24_g.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b24_g.global_position + Vector2(60.0, 0.0))
	_assert(
		t79_b24_grant == 45 and bool(t79_b24_out.get("counter_break", false)) and t79_b24_g.runtime.exposed_back_frames == 0,
		"T79-B24 counter-break clears whiff exposure: grant=%d counter=%s exposed=%d (expected 45/true/0)" % [
			t79_b24_grant, bool(t79_b24_out.get("counter_break", false)), t79_b24_g.runtime.exposed_back_frames
		]
	)
	# B25 anti-farm: one whiff back-break per poise bar; same-bar re-whiff grants nothing, refill re-arms the grant.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b25_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b25_g.set_depth_z(0.0)
	t79_b25_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25_g.velocity = Vector2.ZERO
	t79_b25_g.depth_vel = 0.0
	t79_b25_g.runtime.facing = 1
	t79_b25_g.runtime.exposed_back_frames = 0
	t79_b25_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b25_g._start_enemy_attack()
	t79_b25_g._state_frame = t79_b25_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b25_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b25_out1 := t79_b25_g.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b25_g.global_position + Vector2(60.0, 0.0))
	var t79_b25_back1 := bool(t79_b25_out1.get("back_break", false))
	var t79_b25_used1 := t79_b25_g._whiff_backbreak_used
	t79_b25_g.set_depth_z(0.0)
	t79_b25_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25_g.velocity = Vector2.ZERO
	t79_b25_g.depth_vel = 0.0
	t79_b25_g.runtime.facing = 1
	t79_b25_g.reset_physics_interpolation()
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b25_g._start_enemy_attack()
	t79_b25_g._state_frame = t79_b25_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b25_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b25_after2 := t79_b25_g.runtime.exposed_back_frames
	t79_b25_g.state = EnemyController.State.IDLE
	t79_b25_g.runtime.poise_broken_frames = 1
	t79_b25_g.velocity = Vector2.ZERO
	t79_b25_g.depth_vel = 0.0
	await _step_frames(3)
	var t79_b25_used_after := t79_b25_g._whiff_backbreak_used
	var t79_b25_poise_full := t79_b25_g.runtime.poise == t79_b25_g.runtime.max_poise
	t79_b25_g.set_depth_z(0.0)
	t79_b25_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25_g.velocity = Vector2.ZERO
	t79_b25_g.depth_vel = 0.0
	t79_b25_g.runtime.facing = 1
	t79_b25_g.reset_physics_interpolation()
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b25_g._start_enemy_attack()
	t79_b25_g._state_frame = t79_b25_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b25_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b25_after3 := t79_b25_g.runtime.exposed_back_frames
	_assert(
		t79_b25_back1 and t79_b25_used1 and t79_b25_after2 == 0 and not t79_b25_used_after and t79_b25_poise_full \
			and t79_b25_after3 == 45,
		"T79-B25 anti-farm per poise bar: back1=%s used=%s rewhiffExp=%d usedAfterRefill=%s poiseFull=%s rewhiffExp3=%d" % [
			t79_b25_back1, t79_b25_used1, t79_b25_after2, t79_b25_used_after, t79_b25_poise_full, t79_b25_after3
		]
	)
	# B25b anti-farm gradual refill: partial poise recovery keeps the whiff grant spent; only gradual +2 refill to full (no break/wakeup/phase reset) re-arms it.
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b25b_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b25b_g.set_depth_z(0.0)
	t79_b25b_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25b_g.velocity = Vector2.ZERO
	t79_b25b_g.depth_vel = 0.0
	t79_b25b_g.runtime.facing = 1
	t79_b25b_g.runtime.exposed_back_frames = 0
	t79_b25b_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b25b_g._start_enemy_attack()
	t79_b25b_g._state_frame = t79_b25b_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b25b_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b25b_out1 := t79_b25b_g.receive_hit(heavy_eff, 1, &"ground_breaker_xxy", t79_b25b_g.global_position + Vector2(60.0, 0.0))
	var t79_b25b_back1 := bool(t79_b25b_out1.get("back_break", false))
	var t79_b25b_used1 := t79_b25b_g._whiff_backbreak_used
	t79_b25b_g.state = EnemyController.State.IDLE
	t79_b25b_g.runtime.poise_broken_frames = 0
	t79_b25b_g.runtime.poise_recover_delay_frames = 0
	t79_b25b_g.runtime.poise = t79_b25b_g.runtime.max_poise - 8
	t79_b25b_g.runtime.exposed_back_frames = 0
	t79_b25b_g.set_depth_z(0.0)
	t79_b25b_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25b_g.velocity = Vector2.ZERO
	t79_b25b_g.depth_vel = 0.0
	t79_b25b_g.runtime.facing = 1
	t79_b25b_g.reset_physics_interpolation()
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(340.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 600
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	for t79_i in range(60):
		await _step_frames(1)
		if t79_b25b_g.runtime.poise >= t79_b25b_g.runtime.max_poise - 4:
			break
	var t79_b25b_partial_poise := t79_b25b_g.runtime.poise
	var t79_b25b_used_partial := t79_b25b_g._whiff_backbreak_used
	t79_b25b_g.set_depth_z(0.0)
	t79_b25b_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25b_g.velocity = Vector2.ZERO
	t79_b25b_g.depth_vel = 0.0
	t79_b25b_g.runtime.facing = 1
	t79_b25b_g.reset_physics_interpolation()
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b25b_g._start_enemy_attack()
	t79_b25b_g._state_frame = t79_b25b_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b25b_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b25b_after_neg := t79_b25b_g.runtime.exposed_back_frames
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(340.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 600
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	for t79_i in range(300):
		await _step_frames(1)
		if t79_b25b_g.runtime.poise >= t79_b25b_g.runtime.max_poise:
			break
	var t79_b25b_used_after := t79_b25b_g._whiff_backbreak_used
	var t79_b25b_poise_full := t79_b25b_g.runtime.poise == t79_b25b_g.runtime.max_poise
	var t79_b25b_broken_after := t79_b25b_g.runtime.poise_broken_frames
	t79_b25b_g.set_depth_z(0.0)
	t79_b25b_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b25b_g.velocity = Vector2.ZERO
	t79_b25b_g.depth_vel = 0.0
	t79_b25b_g.runtime.facing = 1
	t79_b25b_g.reset_physics_interpolation()
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b25b_g._start_enemy_attack()
	t79_b25b_g._state_frame = t79_b25b_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b25b_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b25b_after_pos := t79_b25b_g.runtime.exposed_back_frames
	_assert(
		t79_b25b_back1 and t79_b25b_used1 and t79_b25b_partial_poise < t79_b25b_g.runtime.max_poise and t79_b25b_used_partial \
			and t79_b25b_after_neg == 0 and t79_b25b_broken_after == 0 and not t79_b25b_used_after and t79_b25b_poise_full \
			and t79_b25b_after_pos == 45,
		"T79-B25b gradual refill re-arms whiff grant: back1=%s used=%s partialPoise=%d usedPartial=%s negExp=%d broken=%d usedAfterRefill=%s poiseFull=%s posExp=%d" % [
			t79_b25b_back1, t79_b25b_used1, t79_b25b_partial_poise, t79_b25b_used_partial, t79_b25b_after_neg,
			t79_b25b_broken_after, t79_b25b_used_after, t79_b25b_poise_full, t79_b25b_after_pos
		]
	)
	# B26 multi-enemy isolation: two strikers volley the same player from both sides; each grants independently, bystander stays 0.
	_arena.reset_arena(4)
	await _step_frames(2)
	var t79_b26_a := _arena.enemy_container.get_child(0) as EnemyController
	var t79_b26_b := _arena.enemy_container.get_child(1) as EnemyController
	var t79_b26_by := _arena.enemy_container.get_child(4) as EnemyController
	t79_b26_a.set_depth_z(0.0)
	t79_b26_a.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b26_a.velocity = Vector2.ZERO
	t79_b26_a.depth_vel = 0.0
	t79_b26_a.runtime.facing = 1
	t79_b26_a.runtime.exposed_back_frames = 0
	t79_b26_a.reset_physics_interpolation()
	t79_b26_b.set_depth_z(0.0)
	t79_b26_b.global_position = Vector2(340.0, CombatArena.FLOOR_Y)
	t79_b26_b.velocity = Vector2.ZERO
	t79_b26_b.depth_vel = 0.0
	t79_b26_b.runtime.facing = -1
	t79_b26_b.runtime.exposed_back_frames = 0
	t79_b26_b.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(240.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b26_a._start_enemy_attack()
	t79_b26_a._state_frame = t79_b26_a.telegraph_frames - 1
	t79_b26_b._start_enemy_attack()
	t79_b26_b._state_frame = t79_b26_b.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b26_a.state == EnemyController.State.ATTACK_RECOVERY and t79_b26_b.state == EnemyController.State.ATTACK_RECOVERY:
			break
	_assert(
		t79_b26_a.runtime.exposed_back_frames >= 44 and t79_b26_b.runtime.exposed_back_frames >= 44 \
			and t79_b26_by.runtime.exposed_back_frames == 0,
		"T79-B26 multi-enemy isolation: A exp=%d B exp=%d bystander exp=%d (expected >=44/>=44/0)" % [
			t79_b26_a.runtime.exposed_back_frames, t79_b26_b.runtime.exposed_back_frames,
			t79_b26_by.runtime.exposed_back_frames
		]
	)
	# B27 whiff signal: exactly one whiff_back_exposed per attack instance at the freeze frame; dash-through source never emits it.
	var t79_sig_events: Array[Dictionary] = []
	var t79_sig_cb := func(e: Node, _pos: Vector2) -> void:
		var en := e as EnemyController
		t79_sig_events.append({"enemy": e.get_instance_id(), "attack": en.runtime.active_attack_instance_id if en != null else -1})
	CombatDirector.whiff_back_exposed.connect(t79_sig_cb)
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b27_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b27_g.set_depth_z(0.0)
	t79_b27_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b27_g.velocity = Vector2.ZERO
	t79_b27_g.depth_vel = 0.0
	t79_b27_g.runtime.facing = 1
	t79_b27_g.runtime.exposed_back_frames = 0
	t79_b27_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b27_g._start_enemy_attack()
	t79_b27_g._state_frame = t79_b27_g.telegraph_frames - 1
	var t79_b27_attack_id := t79_b27_g.runtime.active_attack_instance_id
	var t79_b27_during := -1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b27_during < 0 and t79_b27_g.state == EnemyController.State.ATTACK_ACTIVE:
			t79_b27_during = t79_sig_events.size()
		if t79_b27_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b27_sig_ok := t79_b27_during == 0 and t79_sig_events.size() == 1 \
		and int(t79_sig_events[0].get("enemy", -1)) == t79_b27_g.get_instance_id() \
		and int(t79_sig_events[0].get("attack", -2)) == t79_b27_attack_id
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b27_dg := _arena.enemy_container.get_child(0) as EnemyController
	t79_b27_dg.set_depth_z(0.0)
	t79_b27_dg.global_position = Vector2(_player.global_position.x + 64.0, CombatArena.FLOOR_Y)
	t79_b27_dg.reset_physics_interpolation()
	_player.inject_test_input(&"dash", Vector2i(1, 0))
	await _step_frames(13)
	var t79_b27_dash_exposed := t79_b27_dg.runtime.exposed_back_frames
	CombatDirector.whiff_back_exposed.disconnect(t79_sig_cb)
	_assert(
		t79_b27_sig_ok and t79_b27_dash_exposed > 0 and t79_sig_events.size() == 1,
		"T79-B27 whiff_back_exposed exactly-once per attack (duringActive=%d events=%d dashThroughExp=%d)" % [
			t79_b27_during, t79_sig_events.size(), t79_b27_dash_exposed
		]
	)
	# B28 poise-break smoke through the real player heavy path (direct receive_hit bypasses the poise_broken emit).
	var t79_b28_count: Array[int] = [0]
	var t79_b28_cb := func(_t: Node, _pos: Vector2) -> void: t79_b28_count[0] += 1
	CombatDirector.poise_broken.connect(t79_b28_cb)
	_arena.reset_arena(3)
	await _step_frames(2)
	var t79_b28_g := _arena.enemy_container.get_child(0) as EnemyController
	t79_b28_g.set_depth_z(0.0)
	t79_b28_g.global_position = Vector2(140.0, CombatArena.FLOOR_Y)
	t79_b28_g.velocity = Vector2.ZERO
	t79_b28_g.depth_vel = 0.0
	t79_b28_g.runtime.facing = 1
	t79_b28_g.runtime.exposed_back_frames = 0
	t79_b28_g.reset_physics_interpolation()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(41.0)
	_player.global_position = Vector2(200.0, CombatArena.FLOOR_Y + 41.0)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	t79_b28_g._start_enemy_attack()
	t79_b28_g._state_frame = t79_b28_g.telegraph_frames - 1
	for t79_i in range(30):
		await _step_frames(1)
		if t79_b28_g.state == EnemyController.State.ATTACK_RECOVERY:
			break
	var t79_b28_grant := t79_b28_g.runtime.exposed_back_frames
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(78.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.depth_vel = 0.0
	_player.runtime.facing = 1
	_player.runtime.invuln_frames = 0
	_player.state = PlayerController.State.IDLE
	_player.reset_physics_interpolation()
	_player.inject_test_input(&"attack_heavy")
	await _step_frames(22)
	CombatDirector.poise_broken.disconnect(t79_b28_cb)
	_assert(
		t79_b28_grant == 45 and t79_b28_g.runtime.poise == 0 and t79_b28_g.runtime.poise_broken_frames > 0 and t79_b28_count[0] == 1,
		"T79-B28 whiff->real heavy x2.0 poise-break smoke: grant=%d poise=%d brokenFrames=%d poise_brokenSignals=%d" % [
			t79_b28_grant, t79_b28_g.runtime.poise, t79_b28_g.runtime.poise_broken_frames, t79_b28_count[0]
		]
	)
	# C29-C32 DepthPlane alignment pure functions (gold band clamps disp_band to 40; range 150/80; score dx+0.5dy; sticky winner).
	var t79_c29_ok := not DepthPlane.is_alignment_in_band(44.0, 0.0, 46.0) \
		and DepthPlane.is_alignment_in_band(40.0, 0.0, 46.0) \
		and not DepthPlane.is_alignment_in_band(45.0, 0.0, 220.0) \
		and DepthPlane.is_alignment_in_band(39.0, 0.0, 220.0) \
		and not DepthPlane.is_alignment_in_band(50.0, 0.0, 58.0)
	_assert(t79_c29_ok, "T79-C29 is_alignment_in_band clamps disp to 40: dz44/band46=false dz40=true band220 dz45=false dz39=true band58 dz50=false")
	var t79_c30_ok := DepthPlane.is_alignment_in_range(150.0, 80.0) \
		and not DepthPlane.is_alignment_in_range(150.5, 80.0) \
		and not DepthPlane.is_alignment_in_range(150.0, 80.5)
	_assert(t79_c30_ok, "T79-C30 is_alignment_in_range dual gate: 150/80=true 150.5/80=false 150/80.5=false")
	var t79_c31_ok := is_equal_approx(DepthPlane.alignment_score(50.0, 20.0), 60.0) \
		and DepthPlane.alignment_score(100.0, 20.0) > DepthPlane.alignment_score(50.0, 20.0) \
		and is_equal_approx(DepthPlane.alignment_score(50.0, 40.0) - DepthPlane.alignment_score(50.0, 20.0), 10.0)
	_assert(t79_c31_ok, "T79-C31 alignment_score=dx+0.5*dy monotonic: score(50,20)=%.1f score(100,20)=%.1f dyWeightOK=%s" % [
		DepthPlane.alignment_score(50.0, 20.0), DepthPlane.alignment_score(100.0, 20.0),
		is_equal_approx(DepthPlane.alignment_score(50.0, 40.0) - DepthPlane.alignment_score(50.0, 20.0), 10.0)
	])
	var t79_c32_empty: Array[Dictionary] = []
	var t79_c32_single: Array[Dictionary] = [{"id": 9, "score": 42.0, "dz_abs": 5.0}]
	var t79_c32_nearest: Array[Dictionary] = [{"id": 5, "score": 80.0, "dz_abs": 10.0}, {"id": 7, "score": 60.0, "dz_abs": 30.0}]
	var t79_c32_tie_dz: Array[Dictionary] = [{"id": 5, "score": 60.0, "dz_abs": 30.0}, {"id": 7, "score": 60.0, "dz_abs": 10.0}]
	var t79_c32_tie_id: Array[Dictionary] = [{"id": 7, "score": 60.0, "dz_abs": 10.0}, {"id": 5, "score": 60.0, "dz_abs": 10.0}]
	var t79_c32_sticky: Array[Dictionary] = [{"id": 5, "score": 72.0, "dz_abs": 40.0}, {"id": 7, "score": 60.0, "dz_abs": 10.0}]
	var t79_c32_sticky_over: Array[Dictionary] = [{"id": 5, "score": 73.0, "dz_abs": 40.0}, {"id": 7, "score": 60.0, "dz_abs": 10.0}]
	var t79_c32_ok := DepthPlane.pick_alignment_winner(t79_c32_empty, -1) == -1 \
		and DepthPlane.pick_alignment_winner(t79_c32_single, -1) == 9 \
		and DepthPlane.pick_alignment_winner(t79_c32_nearest, -1) == 7 \
		and DepthPlane.pick_alignment_winner(t79_c32_tie_dz, -1) == 7 \
		and DepthPlane.pick_alignment_winner(t79_c32_tie_id, -1) == 5 \
		and DepthPlane.pick_alignment_winner(t79_c32_sticky, 5) == 5 \
		and DepthPlane.pick_alignment_winner(t79_c32_sticky_over, 5) == 7 \
		and DepthPlane.pick_alignment_winner(t79_c32_nearest, 99) == 7
	_assert(t79_c32_ok, "T79-C32 pick_alignment_winner: empty=-1 single=9 nearest=7 tieDz=7 tieId=5 sticky(+12)=5 stickyOver=7 prevAbsent=7")
	# T79 cleanup: leave no progression, slow-mo, axes, settings or moon state behind for the following sections.
	ProgressionManager.reset_for_tests()
	SettingsManager.reset_for_tests()
	CombatDirector.reset_arena_state()
	CombatDirector.end_slowmo()
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player._live_move_z = 0.0
	_player.state = PlayerController.State.IDLE
	_arena.moon_rule = {}
	_arena.reset_arena(1)
	await _step_frames(2)

	# T74 (Regression: Poise-Break Execution KO on Reward Bounty Elite & Perfect Dodge during Execution must NEVER deadlock Engine.time_scale!)
	_arena.reset_arena(4)
	await _step_frames(2)
	var rew_exec: EnemyController = null
	for ch: Node in _arena.enemy_container.get_children():
		if ch is EnemyController and (ch as EnemyController).is_reward_bounty:
			rew_exec = ch as EnemyController
			break
	var exec_reward_ok := false
	var handoff_ok := false
	var natural_restore_ok := false
	if rew_exec != null:
		rew_exec.runtime.poise = 0
		rew_exec.runtime.poise_broken_frames = 240
		rew_exec.break_exec_hits = rew_exec.get_break_exec_threshold() - 1
		var tap_hit := HitEffectData.new()
		tap_hit.damage = 1
		tap_hit.poise_damage = 0
		var exec_out := rew_exec.receive_hit(tap_hit, 1, &"ground_x1")
		exec_reward_ok = bool(exec_out.get("elite_executed", false)) \
			and CombatDirector._execution_slowmo_active \
			and CombatDirector.is_reward_bullet_time_active() \
			and Engine.time_scale <= 0.20
		# Advance 0.42s real time: execution slow-mo must expire while reward bullet-time continues at ~0.26x
		for _t in range(26):
			CombatDirector._process(Engine.time_scale / 60.0)
		handoff_ok = (not CombatDirector._execution_slowmo_active) \
			and CombatDirector.is_reward_bullet_time_active() \
			and Engine.time_scale >= 0.24 and Engine.time_scale <= 0.30
		# Advance remaining 0.92s real time (total ~1.34s > 1.20s): MUST restore naturally to 1.0x without end_slowmo()!
		for _t in range(56):
			CombatDirector._process(Engine.time_scale / 60.0)
		natural_restore_ok = (not CombatDirector._execution_slowmo_active) \
			and (not CombatDirector.is_reward_bullet_time_active()) \
			and is_equal_approx(Engine.time_scale, 1.0)
	# Also verify overlapping Execution + Perfect Dodge expires cleanly back to 1.0x
	CombatDirector.trigger_elite_execution_slowmo(_player, _player.global_position, 1, true, 0.36, 0.16)
	CombatDirector.trigger_perfect_dodge_slowmo(_player, _player, 0.56, 0.18)
	for _t in range(40):
		CombatDirector._process(Engine.time_scale / 60.0)
	var exec_dodge_restore_ok := (not CombatDirector._execution_slowmo_active) \
		and (not CombatDirector._perfect_dodge_slowmo_active) \
		and is_equal_approx(Engine.time_scale, 1.0)
	_assert(
		exec_reward_ok and handoff_ok and natural_restore_ok and exec_dodge_restore_ok,
		"Slow-mo overlap deadlock fixed: execReward=%s handoff0.26=%s naturalRestore1.0=%s(ts=%.2f) execDodgeRestore=%s" % [
			exec_reward_ok, handoff_ok, natural_restore_ok, Engine.time_scale, exec_dodge_restore_ok
		]
	)

	# T76 (Bridge-Gap Rescue: player mercy teleport, sub-threshold ground catch, enemy/boss mirror rescue)
	# Chapter room idx 5 (s06_rest_bridge) has gap_start=-80, gap_end=80 and no waves.
	_arena.load_chapter_room(5, true)
	await _step_frames(2)
	var t76_gap_room_ok := _arena.current_room != null and _arena.current_room.has_bridge_gap \
		and is_equal_approx(_arena.current_room.gap_start_x, -80.0) and is_equal_approx(_arena.current_room.gap_end_x, 80.0)
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)
	_player.runtime.hp = 35
	_player.set_depth_z(24.0)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y + 102.0 + 24.0)
	_player.velocity = Vector2(0.0, 120.0)
	_player.depth_vel = 0.0
	_player.reset_physics_interpolation()
	await _step_frames(10)
	var t76_rescue1_ok := _player.runtime.hp == 25 and _player.state != PlayerController.State.DEAD \
		and is_equal_approx(_player.depth_z, 0.0) and absf(_player.global_position.x - (-116.0)) <= 8.0 \
		and absf(_player.get_plane_y() - CombatArena.FLOOR_Y) <= 10.0
	var t76_rescue1_hp := _player.runtime.hp
	var t76_rescue1_x := _player.global_position.x
	# Same rescue from the right half at hp=5: -10 HP must clamp to 1, never DEAD.
	_player.runtime.hp = 5
	_player.set_depth_z(-10.0)
	_player.global_position = Vector2(40.0, CombatArena.FLOOR_Y + 110.0 - 10.0)
	_player.velocity = Vector2(0.0, 150.0)
	_player.depth_vel = 0.0
	_player.reset_physics_interpolation()
	await _step_frames(10)
	var t76_rescue2_ok := _player.runtime.hp == 1 and _player.state != PlayerController.State.DEAD \
		and is_equal_approx(_player.depth_z, 0.0) and absf(_player.global_position.x - 116.0) <= 8.0 \
		and absf(_player.get_plane_y() - CombatArena.FLOOR_Y) <= 10.0
	_assert(
		t76_gap_room_ok and t76_rescue1_ok and t76_rescue2_ok,
		"T76 player bridge-gap rescue (room gap=%s): hp35->25 at left lip x=%.1f (got hp=%d), hp5->1 at right lip x=%.1f (got hp=%d, depth=%.1f planeY=%.1f)" % [
			t76_gap_room_ok, t76_rescue1_x, t76_rescue1_hp, _player.global_position.x, _player.runtime.hp, _player.depth_z, _player.get_plane_y()
		]
	)
	# Sub-threshold catch (DepthPlane GAP_RESCUE_DEPTH=92): falling inside the gap at planeY=FLOOR+30
	# (below the 92px rescue depth) and walking out over the deck must snap to FLOOR with NO -10 penalty.
	_player.runtime.hp = 80
	_player.set_test_axes(1.0, Vector2i.RIGHT, false, 0.0)
	_player.set_depth_z(12.0)
	_player.global_position = Vector2(60.0, CombatArena.FLOOR_Y + 30.0 + 12.0)
	_player.velocity = Vector2(260.0, 60.0)
	_player.depth_vel = 0.0
	_player.runtime.is_grounded = false
	_player._grounded_25d = false
	_player.reset_physics_interpolation()
	await _step_frames(24)
	var t76_catch_ok := _player.runtime.hp == 80 and _player.state != PlayerController.State.DEAD \
		and _player.is_grounded_25d() and _player.global_position.x > 80.0 \
		and absf(_player.get_plane_y() - CombatArena.FLOOR_Y) <= 10.0
	_assert(
		t76_catch_ok,
		"T76 sub-threshold gap fall caught by widened ground catch: hp=%d (expected 80, no penalty) x=%.1f planeY=%.1f grounded25d=%s" % [
			_player.runtime.hp, _player.global_position.x, _player.get_plane_y(), _player.is_grounded_25d()
		]
	)
	_player.set_test_axes(0.0, Vector2i.ZERO, false, 0.0)

	# Enemy mirror rescue (EnemyController._rescue_from_bridge_gap_if_needed): a grunt dropped
	# past FLOOR+92 inside the gap must reappear at the nearest lip, grounded at FLOOR.
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(-460.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	var t76_grunt := _arena._spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(-40.0, CombatArena.FLOOR_Y + 110.0), EnemyController.new(), {"z": 18.0})
	t76_grunt.velocity = Vector2.ZERO
	t76_grunt.depth_vel = 0.0
	t76_grunt.reset_physics_interpolation()
	await _step_frames(5)
	var t76_grunt_ok := t76_grunt.state != EnemyController.State.DEAD and t76_grunt.is_grounded_25d() \
		and absf(t76_grunt.global_position.x - (-116.0)) <= 48.0 \
		and absf(t76_grunt.get_plane_y() - CombatArena.FLOOR_Y) <= 14.0
	var t76_grunt_x := t76_grunt.global_position.x
	var t76_grunt_py := t76_grunt.get_plane_y()
	var t76_grunt_grounded := t76_grunt.is_grounded_25d()
	# Boss mirror rescue: same drop on the right half of the gap, for a ChapterBoss Warden.
	_arena._clear_enemies()
	_player.global_position = Vector2(460.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	var t76_boss := _arena._spawn_enemy(EnemyController.Archetype.ARMORED_GUARD, Vector2(40.0, CombatArena.FLOOR_Y + 110.0), ChapterBoss.new(), {"z": -20.0}) as ChapterBoss
	t76_boss.configure_duel(ChapterBoss.Kind.WARDEN, -1)
	t76_boss.set_depth_z(-20.0)
	t76_boss.global_position = Vector2(40.0, CombatArena.FLOOR_Y + 110.0 - 20.0)
	t76_boss.velocity = Vector2.ZERO
	t76_boss.depth_vel = 0.0
	t76_boss.reset_physics_interpolation()
	await _step_frames(5)
	var t76_boss_ok := t76_boss.state != EnemyController.State.DEAD and t76_boss.is_grounded_25d() \
		and absf(t76_boss.global_position.x - 116.0) <= 48.0 \
		and absf(t76_boss.get_plane_y() - CombatArena.FLOOR_Y) <= 14.0
	_assert(
		t76_grunt_ok and t76_boss_ok,
		"T76 enemy/boss bridge-gap rescue: grunt lip x=%.1f planeY=%.1f grounded=%s, boss lip x=%.1f planeY=%.1f grounded=%s (expected near -116/+116 at FLOOR=560)" % [
			t76_grunt_x, t76_grunt_py, t76_grunt_grounded, t76_boss.global_position.x, t76_boss.get_plane_y(), t76_boss.is_grounded_25d()
		]
	)

	# T77 (Unified Slow-Mo Remaining Channels: real-frame expiry, execution suppression,
	# F3 base-cycle restore, triple-channel stacking, room-switch clear). All waits use
	# real process frames so CombatDirector._process advances elapsed time itself.
	# 1) Real lethal kill -> CombatArena._on_enemy_defeated -> trigger_kill_slowmo (cinematic 0.16s @ 0.28x).
	_arena.reset_arena(3)
	await _step_frames(2)
	var t77_victim := _arena.enemy_container.get_child(0) as EnemyController
	var t77_lethal := HitEffectData.new()
	t77_lethal.damage = 9999
	t77_lethal.poise_damage = 0
	t77_lethal.hitstun_frames = 1
	t77_lethal.hitstop_frames = 2
	t77_victim.receive_hit(t77_lethal, 1, &"ground_x1")
	var t77_kill_started := t77_victim.state == EnemyController.State.DEAD and CombatDirector._cinematic_slowmo_active \
		and is_equal_approx(Engine.time_scale, 0.28)
	var t77_kill_positive := Engine.time_scale > 0.0
	var t77_kill_frames := 0
	while t77_kill_frames < 90 and CombatDirector._cinematic_slowmo_active:
		t77_kill_frames += 1
		await get_tree().process_frame
		if Engine.time_scale <= 0.0:
			t77_kill_positive = false
	var t77_kill_ok := t77_kill_started and t77_kill_positive and t77_kill_frames < 90 \
		and not CombatDirector._cinematic_slowmo_active and is_equal_approx(Engine.time_scale, 1.0)
	# 2) Execution slow-mo suppresses play_cinematic_slowmo (kill/cinematic path) and keeps its own target.
	CombatDirector.reset_arena_state()
	CombatDirector._cinematic_slowmo_duration = 0.33
	CombatDirector.trigger_elite_execution_slowmo(_player, _player.global_position, 1, true, 0.36, 0.16)
	CombatDirector.play_cinematic_slowmo(0.99, 0.11)
	var t77_suppress_ok := CombatDirector._execution_slowmo_active and not CombatDirector._cinematic_slowmo_active \
		and is_equal_approx(CombatDirector._cinematic_slowmo_duration, 0.33) and is_equal_approx(Engine.time_scale, 0.16)
	var t77_suppress_frames := 0
	while t77_suppress_frames < 120 and CombatDirector._execution_slowmo_active:
		t77_suppress_frames += 1
		await get_tree().process_frame
	var t77_suppress_restore_ok := t77_suppress_ok and t77_suppress_frames < 120 \
		and not CombatDirector._execution_slowmo_active and not CombatDirector._cinematic_slowmo_active \
		and is_equal_approx(Engine.time_scale, 1.0)
	_assert(
		t77_kill_ok and t77_suppress_restore_ok,
		"T77 kill slow-mo real kill+expiry=%s (started=%s frames=%d ts=%.2f) execSuppressesCinematic=%s (frames=%d ts=%.2f)" % [
			t77_kill_ok, t77_kill_started, t77_kill_frames, Engine.time_scale, t77_suppress_restore_ok, t77_suppress_frames, Engine.time_scale
		]
	)

	# 3) F3 base-cycle during reward slow-mo: cycle_time_scale() to base 0.5x mid-channel;
	# channel scale (0.26x) still wins via min(), and expiry must restore to the NEW base 0.5, not 1.0.
	CombatDirector.reset_arena_state()
	CombatDirector.trigger_reward_bullet_time(_player, _player, _player.global_position, 1.2, 0.26)
	var t77_rew_started := CombatDirector._reward_slowmo_active and is_equal_approx(Engine.time_scale, 0.26)
	CombatDirector.cycle_time_scale()
	var t77_rew_cycled := CombatDirector.time_scale_index == 1 and CombatDirector._reward_slowmo_active \
		and is_equal_approx(Engine.time_scale, 0.26)
	var t77_rew_positive := Engine.time_scale > 0.0
	var t77_rew_frames := 0
	while t77_rew_frames < 240 and CombatDirector._reward_slowmo_active:
		t77_rew_frames += 1
		await get_tree().process_frame
		if Engine.time_scale <= 0.0:
			t77_rew_positive = false
	var t77_rew_restore_ok := t77_rew_started and t77_rew_cycled and t77_rew_positive and t77_rew_frames < 240 \
		and not CombatDirector._reward_slowmo_active and is_equal_approx(Engine.time_scale, 0.5)
	var t77_rew_final_ts := Engine.time_scale
	# Cycle back through 0.25 / paused-base back to index 0 (1.0x) for the remaining tests.
	CombatDirector.cycle_time_scale()
	CombatDirector.cycle_time_scale()
	CombatDirector.cycle_time_scale()
	var t77_base_back_ok := CombatDirector.time_scale_index == 0 and is_equal_approx(Engine.time_scale, 1.0)
	_assert(
		t77_rew_restore_ok and t77_base_back_ok,
		"T77 reward slow-mo F3 cycle restores to new base: started=%s cycledIdx1=%s frames=%d ts=%.2f (expected 0.50 at expiry) baseBackTo1.0=%s" % [
			t77_rew_started, t77_rew_cycled, t77_rew_frames, t77_rew_final_ts, t77_base_back_ok
		]
	)
	# 4) Triple stack (kill/cinematic + execution + reward) staggered expiry: positive throughout, ends at 1.0.
	CombatDirector.reset_arena_state()
	CombatDirector.trigger_kill_slowmo(_player.global_position, 0.16, 0.28)
	CombatDirector.trigger_elite_execution_slowmo(_player, _player.global_position, 1, true, 0.36, 0.16)
	CombatDirector.trigger_reward_bullet_time(_player, _player, _player.global_position, 1.2, 0.26)
	var t77_stack_overlap_ok := CombatDirector._cinematic_slowmo_active and CombatDirector._execution_slowmo_active \
		and CombatDirector._reward_slowmo_active and Engine.time_scale > 0.0 and Engine.time_scale <= 0.17
	var t77_stack_positive := true
	var t77_stack_min_ts := Engine.time_scale
	var t77_stack_frames := 0
	while t77_stack_frames < 300 and (CombatDirector._cinematic_slowmo_active or CombatDirector._execution_slowmo_active or CombatDirector._reward_slowmo_active):
		t77_stack_frames += 1
		await get_tree().process_frame
		t77_stack_min_ts = minf(t77_stack_min_ts, Engine.time_scale)
		if Engine.time_scale <= 0.0:
			t77_stack_positive = false
	var t77_stack_ok := t77_stack_overlap_ok and t77_stack_positive and t77_stack_frames < 300 \
		and not CombatDirector._cinematic_slowmo_active and not CombatDirector._execution_slowmo_active \
		and not CombatDirector._reward_slowmo_active and is_equal_approx(Engine.time_scale, 1.0)
	# 5) Room switch entry clears slow-mo (CombatArena.load_chapter_room calls end_slowmo()).
	CombatDirector.trigger_elite_execution_slowmo(_player, _player.global_position, 1, true, 0.36, 0.16)
	var t77_pre_room_ts := Engine.time_scale
	_arena.load_chapter_room(5, true)
	var t77_room_clear_ok := t77_pre_room_ts < 1.0 and is_equal_approx(Engine.time_scale, 1.0) \
		and not CombatDirector._execution_slowmo_active and not CombatDirector._reward_slowmo_active \
		and not CombatDirector._perfect_dodge_slowmo_active and not CombatDirector._cinematic_slowmo_active
	_assert(
		t77_stack_ok and t77_room_clear_ok,
		"T77 triple-channel stack+room clear: overlap=%s frames=%d minTs=%.2f finalTs=%.2f stackOk=%s roomClear=%s (preRoomTs=%.2f)" % [
			t77_stack_overlap_ok, t77_stack_frames, t77_stack_min_ts, Engine.time_scale, t77_stack_ok, t77_room_clear_ok, t77_pre_room_ts
		]
	)

	# T78 (Boss Phase Boundaries: Warden enrage flip at max_hp/2, Swordmaster latched P2 side effects)
	# Warden (max_hp=960): hp=481 not enraged; one real 1-damage hit to 480 flips is_enraged().
	_arena.reset_arena(11)
	await _step_frames(2)
	var t78_warden := _arena.enemy_container.get_child(0) as ChapterBoss
	t78_warden.runtime.hp = t78_warden.runtime.max_hp / 2 + 1
	t78_warden.runtime.invuln_frames = 0
	var t78_w_pre_enraged := t78_warden.is_enraged()
	var t78_w_pre_ok := t78_warden.runtime.hp == 481 and not t78_w_pre_enraged
	var t78_w_hit := HitEffectData.new()
	t78_w_hit.damage = 1
	t78_w_hit.poise_damage = 0
	t78_w_hit.hitstun_frames = 1
	t78_w_hit.hitstop_frames = 0
	t78_warden.receive_hit(t78_w_hit, 1, &"ground_x1")
	var t78_w_post_ok := t78_warden.runtime.hp == 480 and t78_warden.is_enraged()
	_assert(
		t78_w_pre_ok and t78_w_post_ok,
		"T78 Warden enrage boundary hp*2<=max_hp: hp=481 enraged=%s, after 1 real dmg hp=%d enraged=%s (expected 480/true)" % [
			t78_w_pre_enraged, t78_warden.runtime.hp, t78_warden.is_enraged()
		]
	)
	# Swordmaster (max_hp=1560): P1 floor is max_hp/2=780. Crossing to 780 + one step_combat_tick()
	# latches phase=2 into CrimsonBeat.GATHER; transition sets poise=max_poise, broken=0,
	# invuln=CRIMSON_TRANSITION_FRAMES, cooldown=6, then the same tick steps frame 1 so observable
	# values are invuln=CRIMSON_TRANSITION_FRAMES-1 (41), cooldown=6, and hurtbox closed.
	_arena.reset_arena(13)
	await _step_frames(2)
	var t78_sword := _arena.enemy_container.get_child(0) as ChapterBoss
	t78_sword.runtime.hp = t78_sword.runtime.max_hp / 2 + 1
	t78_sword.runtime.poise = 37
	t78_sword.runtime.poise_broken_frames = 0
	t78_sword.runtime.invuln_frames = 0
	var t78_s_hit := HitEffectData.new()
	t78_s_hit.damage = 1
	t78_s_hit.poise_damage = 0
	t78_s_hit.hitstun_frames = 1
	t78_s_hit.hitstop_frames = 0
	t78_sword.receive_hit(t78_s_hit, 1, &"ground_x1")
	var t78_s_at_floor := t78_sword.runtime.hp == 780 and t78_sword.phase == 1
	t78_sword.step_combat_tick(1.0 / 60.0)
	var t78_s_p2_ok := t78_s_at_floor and t78_sword.phase == 2 and t78_sword.is_enraged() \
		and t78_sword.is_in_crimson_transition() and t78_sword.crimson_beat == ChapterBoss.CrimsonBeat.GATHER \
		and t78_sword.runtime.poise == t78_sword.runtime.max_poise and t78_sword.runtime.max_poise == 250 \
		and t78_sword.runtime.poise_broken_frames == 0 \
		and t78_sword.runtime.invuln_frames == ChapterBoss.CRIMSON_TRANSITION_FRAMES - 1 \
		and t78_sword._attack_cooldown_frames == 6 and not t78_sword.hurtbox.monitorable
	var t78_s_p2_poised := t78_sword.runtime.poise
	var t78_s_p2_invuln := t78_sword.runtime.invuln_frames
	var t78_s_p2_cooldown := t78_sword._attack_cooldown_frames
	# Asymmetric latch: healing back above half must NOT revert Swordmaster to P1 (Warden/Kite are formula-based).
	t78_sword.runtime.hp = t78_sword.runtime.max_hp
	t78_sword.step_combat_tick(1.0 / 60.0)
	var t78_s_latch_ok := t78_sword.phase == 2 and t78_sword.is_enraged() and t78_sword.runtime.hp == 1560
	CombatDirector.end_slowmo()
	_assert(
		t78_s_p2_ok and t78_s_latch_ok,
		"T78 Swordmaster P2 latch: atFloor=%s p2Poise=%d/%d invuln=%d cooldown=%d beat=%d; healed full phase=%d enraged=%s (expected poise 250, invuln %d, cooldown 6 after one tick)" % [
			t78_s_at_floor, t78_s_p2_poised, t78_sword.runtime.max_poise,
			t78_s_p2_invuln, t78_s_p2_cooldown, int(t78_sword.crimson_beat),
			t78_sword.phase, t78_sword.is_enraged(), ChapterBoss.CRIMSON_TRANSITION_FRAMES - 1
		]
	)

	# T79 (Wave 8 moon edicts): MoonLibrary pure data (U3 §3, Wave 7 table).
	var moon_seed_ok := true
	var moon_keys: Array[String] = ["id", "title", "scroll_suffix", "bgm_track", "tempo_mult", "telegraph_mult", "hp_mult", "poise_mult", "summons_enabled", "heal_between_hp", "ult_gauge_start", "gallery_suffix"]
	for moon_seed: int in [0, 1, 42, 20261226]:
		var moon_draw_a: Dictionary = MoonLibrary.resolve_for_seed(moon_seed)
		var moon_draw_b: Dictionary = MoonLibrary.resolve_for_seed(moon_seed)
		if moon_draw_a.size() != moon_draw_b.size() or not MoonLibrary.MOON_ORDER.has(StringName(moon_draw_a.get("id", &""))):
			moon_seed_ok = false
		for moon_key: String in moon_keys:
			if moon_draw_a.get(moon_key) != moon_draw_b.get(moon_key):
				moon_seed_ok = false
	_assert(moon_seed_ok, "MoonLibrary resolve_for_seed is deterministic per seed (field-equal twice) and always draws one of the four edicts")
	var moon_now: Dictionary = Time.get_date_dict_from_system()
	var moon_daily_ok: bool = MoonLibrary.daily_seed_for_date(2026, 12, 26) == 2026 * 372 + 12 * 31 + 26 \
		and MoonLibrary.daily_seed() == MoonLibrary.daily_seed_for_date(int(moon_now.get("year", 0)), int(moon_now.get("month", 0)), int(moon_now.get("day", 0)))
	_assert(moon_daily_ok, "MoonLibrary daily seed uses year*372+month*31+day (2026-12-26 formula and live daily_seed wiring)")
	var moon_tele_ok := true
	for moon_tid2: StringName in MoonLibrary.MOON_ORDER:
		if float(MoonLibrary.get_moon(moon_tid2).get("telegraph_mult", 0.0)) < 1.0:
			moon_tele_ok = false
	_assert(moon_tele_ok and MoonLibrary.MOON_ORDER.size() == 4, "All four moon edicts keep telegraph_mult >= 1.0 (warnings only lengthen)")
	var moon_id_ok: bool = MoonLibrary.moon_id_for(&"moon_bloodmoon") == &"moon_bloodmoon" \
		and MoonLibrary.moon_id_for(&"moon_longnight") == &"moon_longnight" \
		and MoonLibrary.MOON_ORDER.has(MoonLibrary.moon_id_for(&"moon_daily")) \
		and MoonLibrary.moon_id_for(&"") == &"" and MoonLibrary.moon_id_for(&"moon_unknown") == &""
	_assert(moon_id_ok, "moon_id_for: explicit edict passes through, moon_daily defers to the seed draw, empty/unknown mean no edict")
	var moon_blood_rule: Dictionary = MoonLibrary.resolve_for_selection(&"moon_bloodmoon")
	var moon_base_rule: Dictionary = MoonLibrary.resolve_for_selection(&"")
	_assert(
		StringName(moon_blood_rule.get("id", &"")) == &"moon_bloodmoon" and is_equal_approx(float(moon_blood_rule.get("hp_mult", 0.0)), 1.15)
		and StringName(moon_base_rule.get("id", &"x")) == &"" and is_equal_approx(float(moon_base_rule.get("hp_mult", 0.0)), 1.0)
		and int(moon_base_rule.get("heal_between_hp", -1)) == 35,
		"resolve_for_selection honors explicit Blood Moon and maps empty selection to the no-edict baseline (heal 35)"
	)
	var moon_summon_counts: Array[int] = [0]
	var moon_summon_cb := func(_b: Node, _s: Array) -> void: moon_summon_counts[0] += 1
	CombatDirector.boss_summon_requested.connect(moon_summon_cb)
	# No-edict baseline through the real rush path must match pre-Wave-7 values.
	_arena.moon_rule = {}
	_arena.reset_arena(10)
	await _step_frames(2)
	var moon_base_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var moon_base_ok: bool = moon_base_boss != null and _arena.active_moon_id() == &"" \
		and moon_base_boss.runtime.max_hp == 960 and moon_base_boss.runtime.max_poise == 185 \
		and is_equal_approx(moon_base_boss._tempo_scale(), 1.0)
	if moon_base_boss != null:
		moon_base_boss._set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		moon_base_ok = moon_base_ok and moon_base_boss.telegraph_frames == 40
	_assert(moon_base_ok, "No-edict rush baseline: Warden 960/185, tempo 1.0, telegraph x1.0, active moon empty")
	_player.runtime.hp = 40
	_arena._begin_boss_rush_duel(1, true)
	var moon_base_kite := _arena.enemy_container.get_child(0) as ChapterBoss
	_assert(
		_player.runtime.hp == 75 and moon_base_kite != null and moon_base_kite.runtime.max_hp == 1426 and moon_base_kite.runtime.max_poise == 247,
		"No-edict rush between-duel heal is +35 (40 -> 75) into rush-tier Kite 1426/247"
	)
	var moon_base_summon0: int = moon_summon_counts[0]
	if moon_base_kite != null:
		moon_base_kite.trigger_boss_summon(false)
	_assert(moon_base_kite != null and moon_summon_counts[0] == moon_base_summon0 + 1, "No-edict rush summons stay enabled (direct trigger emits boss_summon_requested)")

	# Blood Moon through the wave-10 rush path: HP x1.15, tempo x1.08, heal 20.
	_arena.moon_rule = MoonLibrary.resolve_for_selection(&"moon_bloodmoon")
	_arena.reset_arena(10)
	await _step_frames(2)
	var moon_blood_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var moon_blood_ok: bool = moon_blood_boss != null and _arena.active_moon_id() == &"moon_bloodmoon" \
		and moon_blood_boss.runtime.max_hp == 1104 and moon_blood_boss.runtime.max_poise == 185 \
		and is_equal_approx(moon_blood_boss._tempo_scale(), 1.08)
	if moon_blood_boss != null:
		moon_blood_boss._set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		moon_blood_ok = moon_blood_ok and moon_blood_boss.telegraph_frames == 40
	_assert(moon_blood_ok, "Blood Moon rush Warden: HP 960x1.15=1104, poise 185, tempo x1.08, telegraph x1.00")
	_player.runtime.hp = 70
	_arena._begin_boss_rush_duel(1, true)
	_assert(_player.runtime.hp == 90, "Blood Moon between-duel heal is +20 (70 -> 90)")
	# Residual Lamp on tier-2 Swordmaster: HP x0.85, poise x0.80, tempo 0.82x1.15, heal 0.
	_arena.moon_rule = MoonLibrary.resolve_for_selection(&"moon_residual_lamp")
	_arena.reset_arena(10)
	await _step_frames(2)
	_arena._begin_boss_rush_duel(2, false)
	await _step_frames(2)
	var moon_resid_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var moon_resid_ok: bool = moon_resid_boss != null and _arena.active_moon_id() == &"moon_residual_lamp" \
		and moon_resid_boss.runtime.max_hp == 1724 and moon_resid_boss.runtime.max_poise == 260 \
		and is_equal_approx(moon_resid_boss._tempo_scale(), 0.82 * 1.15)
	if moon_resid_boss != null:
		moon_resid_boss._set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		moon_resid_ok = moon_resid_ok and moon_resid_boss.telegraph_frames == 40
	_assert(moon_resid_ok, "Residual Lamp rush Swordmaster tier2: HP 2028x0.85=1724, poise 325x0.80=260, tempo 0.82x1.15, telegraph x1.00")
	_player.runtime.hp = 70
	_arena._begin_boss_rush_duel(1, true)
	_assert(_player.runtime.hp == 70, "Residual Lamp between-duel heal is +0 (70 -> 70)")
	# Still Lake on tier-1 Kite: poise x1.10, tempo 0.90x0.85, telegraph x1.25, summons off.
	_arena.moon_rule = MoonLibrary.resolve_for_selection(&"moon_still_lake")
	_arena.reset_arena(10)
	await _step_frames(2)
	_arena._begin_boss_rush_duel(1, false)
	await _step_frames(2)
	var moon_still_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var moon_still_ok: bool = moon_still_boss != null and _arena.active_moon_id() == &"moon_still_lake" \
		and moon_still_boss.runtime.max_hp == 1426 and moon_still_boss.runtime.max_poise == 272 \
		and is_equal_approx(moon_still_boss._tempo_scale(), 0.90 * 0.85)
	if moon_still_boss != null:
		moon_still_boss._set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		moon_still_ok = moon_still_ok and moon_still_boss.telegraph_frames == 50
	_assert(moon_still_ok, "Still Lake rush Kite tier1: HP 1426, poise 247x1.10=272, tempo 0.90x0.85, telegraph x1.25 (40 -> 50)")
	var moon_still_call0: int = moon_summon_counts[0]
	if moon_still_boss != null:
		moon_still_boss.trigger_boss_summon(false)
		moon_still_boss.trigger_boss_summon(true)
		moon_still_boss._summon_cooldown_frames = 0
		moon_still_boss.step_combat_tick(1.0 / 60.0)
	_assert(moon_still_boss != null and moon_summon_counts[0] == moon_still_call0, "Still Lake blocks direct and cooldown boss summons (no boss_summon_requested)")
	# Longnight on tier-0 Warden: tempo x0.90, telegraph x1.15, summons off, pools unscaled.
	_arena.moon_rule = MoonLibrary.resolve_for_selection(&"moon_longnight")
	_arena.reset_arena(10)
	await _step_frames(2)
	var moon_long_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var moon_long_ok: bool = moon_long_boss != null and _arena.active_moon_id() == &"moon_longnight" \
		and moon_long_boss.runtime.max_hp == 960 and moon_long_boss.runtime.max_poise == 185 \
		and is_equal_approx(moon_long_boss._tempo_scale(), 0.90)
	var moon_long_call0: int = moon_summon_counts[0]
	if moon_long_boss != null:
		moon_long_boss._set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		moon_long_ok = moon_long_ok and moon_long_boss.telegraph_frames == 46
		moon_long_boss.trigger_boss_summon(false)
		moon_long_boss._summon_cooldown_frames = 0
		moon_long_boss.step_combat_tick(1.0 / 60.0)
	_assert(moon_long_ok and moon_summon_counts[0] == moon_long_call0, "Longnight rush: tempo x0.90, telegraph x1.15 (40 -> 46), pools 960/185, direct+cooldown summons blocked")
	# Manual BGM override must survive a moon-track request inside _start_duel.
	var moon_bgm: BgmPlayer = _arena.bgm_player
	moon_bgm.clear_manual_override()
	moon_bgm.play_track(&"title_bamboo", true)
	_arena.moon_rule = MoonLibrary.resolve_for_selection(&"moon_bloodmoon")
	_arena.reset_arena(10)
	await _step_frames(2)
	_assert(
		moon_bgm.manual_override and moon_bgm.current_track_id == &"title_bamboo" and moon_bgm.get_context_track_id() == &"boss_bloom",
		"Manual BGM override is not replaced by the moon track (context remembers boss_bloom)"
	)
	moon_bgm.clear_manual_override()
	# Solo duel (wave 12) under a pending moon rule: baseline stats, summons on, no active edict.
	_arena.moon_rule = MoonLibrary.resolve_for_selection(&"moon_bloodmoon")
	_arena.reset_arena(12)
	await _step_frames(2)
	var moon_solo_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var moon_solo_ok: bool = moon_solo_boss != null and _arena.active_moon_id() == &"" \
		and moon_solo_boss.runtime.max_hp == 1240 and moon_solo_boss.runtime.max_poise == 215 \
		and is_equal_approx(moon_solo_boss._tempo_scale(), 1.0)
	if moon_solo_boss != null:
		moon_solo_boss._set_strike(40, 10, Vector2.ZERO, Vector2.ZERO)
		moon_solo_ok = moon_solo_ok and moon_solo_boss.telegraph_frames == 40
	_assert(moon_solo_ok, "Solo wave12 ignores a pending moon rule: Kite 1240/215 baseline, tempo/telegraph x1.0, no active edict")
	var moon_solo_call0: int = moon_summon_counts[0]
	if moon_solo_boss != null:
		moon_solo_boss.trigger_boss_summon(false)
	_assert(moon_solo_boss != null and moon_summon_counts[0] == moon_solo_call0 + 1, "Solo duel summons stay enabled under a pending moon rule")
	CombatDirector.boss_summon_requested.disconnect(moon_summon_cb)
	_arena.moon_rule = {}
	_arena._clear_moon_state()
	_arena.reset_arena(1)
	await _step_frames(2)

	# ===== Wave 12 / T1: data-surface & pure-logic pins for Wave 11 features (R1-R9) =====
	# [W12-1] R2 skill level gates: enforce_skill_tree on -> Lv1 all 8 locked, Lv5 opens
	# thunder/dragon, Lv10 opens moon/phantom/crimson, Lv15 opens the final three; off -> all open.
	var w12_saved_level: int = ProgressionManager.level
	var w12_saved_enforce: bool = ProgressionManager.enforce_skill_tree
	ProgressionManager.enforce_skill_tree = true
	ProgressionManager.level = 1
	var w12_lv1_locked: int = 0
	for w12_sid1: StringName in CustomComboManager.SKILL_ORDER:
		if not ProgressionManager.is_move_unlocked(w12_sid1):
			w12_lv1_locked += 1
	_assert(w12_lv1_locked == 8, "W12 R2 gates Lv1 enforced: all 8 skills locked (locked=%d/8)" % w12_lv1_locked)
	ProgressionManager.level = 5
	var w12_lv5_ok: bool = ProgressionManager.is_move_unlocked(&"skill_thunder_flash") and ProgressionManager.is_move_unlocked(&"skill_dragon_ascend")
	for w12_sid5: StringName in CustomComboManager.SKILL_ORDER:
		if w12_sid5 not in [&"skill_thunder_flash", &"skill_dragon_ascend"] and ProgressionManager.is_move_unlocked(w12_sid5):
			w12_lv5_ok = false
	_assert(w12_lv5_ok, "W12 R2 gates Lv5 enforced: thunder_flash+dragon_ascend open, other 6 locked")
	ProgressionManager.level = 10
	var w12_lv10_open: Array[StringName] = [&"skill_thunder_flash", &"skill_dragon_ascend", &"skill_moon_vortex", &"skill_phantom_barrage", &"skill_crimson_cleave"]
	var w12_lv10_ok: bool = true
	for w12_sid10: StringName in w12_lv10_open:
		if not ProgressionManager.is_move_unlocked(w12_sid10):
			w12_lv10_ok = false
	for w12_sid10b: StringName in CustomComboManager.SKILL_ORDER:
		if w12_sid10b not in w12_lv10_open and ProgressionManager.is_move_unlocked(w12_sid10b):
			w12_lv10_ok = false
	_assert(w12_lv10_ok, "W12 R2 gates Lv10 enforced: moon_vortex+phantom_barrage+crimson_cleave open, final 3 locked")
	ProgressionManager.level = 15
	var w12_lv15_unlocked: int = 0
	for w12_sid15: StringName in CustomComboManager.SKILL_ORDER:
		if ProgressionManager.is_move_unlocked(w12_sid15):
			w12_lv15_unlocked += 1
	_assert(w12_lv15_unlocked == 8, "W12 R2 gates Lv15 enforced: all 8 skills unlocked (open=%d/8)" % w12_lv15_unlocked)
	ProgressionManager.enforce_skill_tree = false
	ProgressionManager.level = 1
	var w12_free_unlocked: int = 0
	for w12_sidfree: StringName in CustomComboManager.SKILL_ORDER:
		if ProgressionManager.is_move_unlocked(w12_sidfree):
			w12_free_unlocked += 1
	_assert(w12_free_unlocked == 8, "W12 R2 gates unenforced Lv1: all 8 skills open (open=%d/8)" % w12_free_unlocked)
	ProgressionManager.level = w12_saved_level
	ProgressionManager.enforce_skill_tree = w12_saved_enforce
	_assert(
		CustomComboManager.get_skill_required_level(&"skill_thunder_flash") == 5
		and CustomComboManager.get_skill_required_level(&"skill_moon_vortex") == 10
		and CustomComboManager.get_skill_required_level(&"skill_meteor_drop") == 15
		and CustomComboManager.get_skill_required_level(&"skill_nope_unknown") == 1
		and CustomComboManager.get_skill_required_level(&"ground_x1") == 1,
		"W12 R2 required levels: thunder=5 moon=10 meteor=15 unknown/base=1 (got %d/%d/%d/%d/%d)" % [
			CustomComboManager.get_skill_required_level(&"skill_thunder_flash"),
			CustomComboManager.get_skill_required_level(&"skill_moon_vortex"),
			CustomComboManager.get_skill_required_level(&"skill_meteor_drop"),
			CustomComboManager.get_skill_required_level(&"skill_nope_unknown"),
			CustomComboManager.get_skill_required_level(&"ground_x1"),
		]
	)

	# [W12-2] R2 numeric pins: crimson_cleave poise 70 / CD 6.5, ground_x5 poise 8+12=20 & damage 28,
	# .tres vs built-default dual source, whetstone oil poise_mult 1.35.
	var w12_gx5: MoveData = loaded_moves[&"ground_x5"] as MoveData
	var w12_gx5_p0: int = w12_gx5.hitbox_segments[0].effect.poise_damage
	var w12_gx5_p1: int = w12_gx5.hitbox_segments[1].effect.poise_damage
	_assert(
		MoveLibrary.get_move_poise_damage(&"skill_crimson_cleave", loaded_moves) == 70
		and is_equal_approx(float(CustomComboManager.get_skill_meta(&"skill_crimson_cleave").get("cd", 0.0)), 6.5),
		"W12 R2 numeric crimson_cleave: poise total=%d (expect 70), meta CD=%.2f (expect 6.5)" % [
			MoveLibrary.get_move_poise_damage(&"skill_crimson_cleave", loaded_moves),
			float(CustomComboManager.get_skill_meta(&"skill_crimson_cleave").get("cd", 0.0)),
		]
	)
	_assert(
		MoveLibrary.get_move_poise_damage(&"ground_x5", loaded_moves) == 20 and w12_gx5_p0 == 8 and w12_gx5_p1 == 12
		and MoveLibrary.get_move_damage(&"ground_x5", loaded_moves) == 28,
		"W12 R2 numeric ground_x5: poise split=%d/%d total=20, damage total=%d (expect 28)" % [
			w12_gx5_p0, w12_gx5_p1, MoveLibrary.get_move_damage(&"ground_x5", loaded_moves),
		]
	)
	var w12_built_moves: Dictionary = MoveLibrary.build_default_moves()
	var w12_dual_ok: bool = true
	for w12_dmid: StringName in [&"skill_crimson_cleave", &"ground_x5"]:
		var w12_tres: MoveData = ResourceLoader.load("res://data/moves/%s.tres" % String(w12_dmid)) as MoveData
		if w12_tres == null:
			w12_dual_ok = false
			continue
		var w12_wrap: Dictionary = {w12_dmid: w12_tres}
		if MoveLibrary.get_move_totals(w12_dmid, w12_wrap) != MoveLibrary.get_move_totals(w12_dmid, w12_built_moves):
			w12_dual_ok = false
		if MoveLibrary.get_move_totals(w12_dmid, w12_wrap) != MoveLibrary.get_move_totals(w12_dmid, loaded_moves):
			w12_dual_ok = false
	_assert(w12_dual_ok, "W12 R2 numeric dual source: .tres totals == build_default_moves() == load_or_build_moves() for crimson_cleave+ground_x5")

	var w12_oil_meta: Dictionary = ProgressionManager.ITEM_META[&"item_whetstone_oil"] as Dictionary
	_assert(
		is_equal_approx(float(w12_oil_meta.get("poise_mult", 0.0)), 1.35),
		"W12 R2 numeric whetstone oil: ITEM_META poise_mult=%.3f (expect 1.35)" % float(w12_oil_meta.get("poise_mult", 0.0))
	)

	# [W12-3] R7 move-data helpers: classify counts 18/4/8/8/4=42, ground_x5 note, successors sane.
	var w12_class_counts: Dictionary = {}
	for w12_cmid: StringName in loaded_moves.keys():
		var w12_cmv: MoveData = loaded_moves[w12_cmid] as MoveData
		var w12_cls: String = String(MoveLibrary.classify_move(w12_cmid, w12_cmv))
		w12_class_counts[w12_cls] = int(w12_class_counts.get(w12_cls, 0)) + 1
	var w12_class_total: int = int(w12_class_counts.get("ground", 0)) + int(w12_class_counts.get("special", 0)) \
		+ int(w12_class_counts.get("air", 0)) + int(w12_class_counts.get("skill", 0)) + int(w12_class_counts.get("ult", 0))
	_assert(
		int(w12_class_counts.get("ground", 0)) == 18 and int(w12_class_counts.get("special", 0)) == 4
		and int(w12_class_counts.get("air", 0)) == 8 and int(w12_class_counts.get("skill", 0)) == 8
		and int(w12_class_counts.get("ult", 0)) == 4 and w12_class_total == 42,
		"W12 R7 classify counts: ground=%d special=%d air=%d skill=%d ult=%d total=%d (expect 18/4/8/8/4=42)" % [
			int(w12_class_counts.get("ground", 0)), int(w12_class_counts.get("special", 0)),
			int(w12_class_counts.get("air", 0)), int(w12_class_counts.get("skill", 0)),
			int(w12_class_counts.get("ult", 0)), w12_class_total,
		]
	)
	_assert(not MoveLibrary.get_move_note(&"ground_x5").is_empty(), "W12 R7 move note: ground_x5 note non-empty (%s)" % MoveLibrary.get_move_note(&"ground_x5"))
	_assert(not graph.get_successors(&"ground_x1", 2).is_empty(), "W12 R7 successors: ground_x1(limit2)=%s non-empty" % str(graph.get_successors(&"ground_x1", 2)))
	var w12_succ_ok: bool = true
	for w12_smid: StringName in loaded_moves.keys():
		var w12_succ: Array[StringName] = graph.get_successors(w12_smid, 99)
		var w12_seen: Dictionary = {}
		for w12_s: StringName in w12_succ:
			if w12_s == w12_smid or w12_seen.has(w12_s):
				w12_succ_ok = false
			w12_seen[w12_s] = true
	_assert(w12_succ_ok, "W12 R7 successors all-moves: no duplicates and no self-loops across all 42 moves")
	# [W12-4] R3 DuelFinisher pure logic: constants, hp-ratio boundaries, bw ramp segments.
	_assert(
		is_equal_approx(float(DuelFinisher.BOSS_HP_RATIO), 0.20) and is_equal_approx(float(DuelFinisher.PLAYER_HP_RATIO), 0.30)
		and int(DuelFinisher.TOTAL_FRAMES) == 90 and int(DuelFinisher.BW_IN_FRAMES) == 6 and int(DuelFinisher.EXECUTE_FRAME) == 66,
		"W12 R3 DuelFinisher constants: bossRatio=%.2f playerRatio=%.2f total=%d bwIn=%d exec=%d (expect 0.20/0.30/90/6/66)" % [
			float(DuelFinisher.BOSS_HP_RATIO), float(DuelFinisher.PLAYER_HP_RATIO),
			int(DuelFinisher.TOTAL_FRAMES), int(DuelFinisher.BW_IN_FRAMES), int(DuelFinisher.EXECUTE_FRAME),
		]
	)
	_assert(not DuelFinisher.is_last_phase(null), "W12 R3 DuelFinisher is_last_phase(null)=false")
	_assert(
		DuelFinisher.hp_ratios_ok(20, 100, 30, 100) and not DuelFinisher.hp_ratios_ok(21, 100, 30, 100)
		and not DuelFinisher.hp_ratios_ok(20, 100, 31, 100) and not DuelFinisher.hp_ratios_ok(20, 0, 30, 100)
		and not DuelFinisher.hp_ratios_ok(20, 100, 30, 0) and not DuelFinisher.hp_ratios_ok(0, 100, 30, 100)
		and not DuelFinisher.hp_ratios_ok(20, 100, 0, 100),
		"W12 R3 hp_ratios_ok boundaries: at-threshold true, one-over/max<=0/hp<=0 all false"
	)
	_assert(
		is_equal_approx(DuelFinisher.bw_amount_at(0), 0.0) and is_equal_approx(DuelFinisher.bw_amount_at(3), 0.5)
		and is_equal_approx(DuelFinisher.bw_amount_at(int(DuelFinisher.BW_IN_FRAMES)), 1.0)
		and is_equal_approx(DuelFinisher.bw_amount_at(int(DuelFinisher.EXECUTE_FRAME)), 1.0)
		and is_equal_approx(DuelFinisher.bw_amount_at(int(DuelFinisher.TOTAL_FRAMES)), 0.0)
		and is_equal_approx(DuelFinisher.bw_amount_at(int(DuelFinisher.TOTAL_FRAMES) + 30), 0.0)
		and is_equal_approx(DuelFinisher.bw_amount_at(-5), 0.0),
		"W12 R3 bw_amount_at segments: 0->0 midIn->0.5 bwIn->1.0 exec->1.0 total->0 beyond->0 negative->0"
	)

	# [W12-5] R3 InkComposer duel_finisher seed fork: true changes seed/doc_id + adds 「一闪」 seal;
	# false / missing key keep the pre-Wave-11 seed & doc_id byte-identical to rich_doc.
	var w12_duel_ctx: Dictionary = rich_context.duplicate(true)
	w12_duel_ctx["duel_finisher"] = true
	var w12_duel_doc: InkScrollDoc = InkComposer.compose(rich_tally, w12_duel_ctx)
	var w12_has_yishan: bool = w12_duel_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.SEAL and m.label == "一闪")
	var w12_false_ctx: Dictionary = rich_context.duplicate(true)
	w12_false_ctx["duel_finisher"] = false
	var w12_false_doc: InkScrollDoc = InkComposer.compose(rich_tally, w12_false_ctx)
	var w12_false_has_yishan: bool = w12_false_doc.motifs.any(func(m: InkMotif) -> bool: return m.label == "一闪")
	_assert(
		w12_duel_doc.seed != rich_doc.seed and w12_duel_doc.doc_id != rich_doc.doc_id and w12_has_yishan,
		"W12 R3 duel compose: duel=true forks seed (%d->%d) & doc_id (%s->%s) and stamps 一闪 seal (%s)" % [
			rich_doc.seed, w12_duel_doc.seed, rich_doc.doc_id, w12_duel_doc.doc_id, str(w12_has_yishan),
		]
	)
	_assert(
		w12_false_doc.seed == rich_doc.seed and w12_false_doc.doc_id == rich_doc.doc_id and not w12_false_has_yishan,
		"W12 R3 duel compose: duel=false keeps seed/doc_id identical to no-key rich_doc (%d/%s), no 一闪 seal" % [
			w12_false_doc.seed, w12_false_doc.doc_id,
		]
	)

	# [W12-6] R6 trial_wuchang share bucket: 12 buckets, idx mapping, round-trip, idx=12 craft rejected.
	var w12_wuchang_ctx: Dictionary = rich_context.duplicate(true)
	w12_wuchang_ctx["gallery_key"] = "trial_wuchang"
	w12_wuchang_ctx["title"] = "无常帖 · 墨卷"
	var w12_wuchang_doc: InkScrollDoc = InkComposer.compose(rich_tally, w12_wuchang_ctx)
	var w12_wuchang_enc: Dictionary = InkShareCode.encode(w12_wuchang_doc, 0)
	var w12_wuchang_dec: Dictionary = InkShareCode.decode(String(w12_wuchang_enc.get("code", "")))
	_assert(
		InkShareCode.BUCKETS.size() == 12 and InkShareCode.bucket_index_of("trial_wuchang") == 11
		and InkShareCode.bucket_index_of("") == 10 and InkShareCode.bucket_key_at(11) == "trial_wuchang",
		"W12 R6 buckets: size=%d idx(wuchang)=%d idx(empty)=%d key11=%s" % [
			InkShareCode.BUCKETS.size(), InkShareCode.bucket_index_of("trial_wuchang"),
			InkShareCode.bucket_index_of(""), InkShareCode.bucket_key_at(11),
		]
	)
	_assert(
		bool(w12_wuchang_enc.get("ok", false)) and bool(w12_wuchang_dec.get("ok", false))
		and String(w12_wuchang_dec.get("bucket_key", "")) == "trial_wuchang"
		and int(w12_wuchang_dec.get("seed", -1)) == w12_wuchang_doc.seed,
		"W12 R6 wuchang round-trip: enc/dec ok, bucket_key=%s seed match=%s" % [
			String(w12_wuchang_dec.get("bucket_key", "")),
			str(int(w12_wuchang_dec.get("seed", -1)) == w12_wuchang_doc.seed),
		]
	)
	var w12_craft: PackedByteArray = PackedByteArray()
	w12_craft.resize(InkShareCode.PAYLOAD_BYTES)
	w12_craft[0] = ((InkShareCode.VERSION & 0xf) << 4) | 12
	w12_craft[1] = 10
	w12_craft[2] = 97
	w12_craft[3] = 3
	w12_craft[4] = 1
	var w12_craft_seed: int = rich_doc.seed & 0xffffffff
	w12_craft[5] = (w12_craft_seed >> 24) & 0xff
	w12_craft[6] = (w12_craft_seed >> 16) & 0xff
	w12_craft[7] = (w12_craft_seed >> 8) & 0xff
	w12_craft[8] = w12_craft_seed & 0xff
	w12_craft[9] = 0
	w12_craft[10] = 84
	var w12_craft_crc: int = InkShareCode._crc16(w12_craft, 11)
	w12_craft[11] = (w12_craft_crc >> 8) & 0xff
	w12_craft[12] = w12_craft_crc & 0xff
	var w12_craft_code: String = InkShareCode.PREFIX + InkShareCode._base32_encode(w12_craft)
	var w12_craft_err: String = _w5_err(InkShareCode.decode(w12_craft_code))
	_assert(
		w12_craft_err == "corrupt",
		"W12 R6 idx=12 crafted code rejected as corrupt: error=%s code=%s" % [w12_craft_err, w12_craft_code]
	)
	# [W12-7] R1 TrainingLibrary table: 14 rows, per-boss 5/4/5, required fields, index round-trips.
	_assert(
		TrainingLibrary.TRAINING_ORDER.size() == 14
		and TrainingLibrary.for_boss(int(ChapterBoss.Kind.WARDEN)).size() == 5
		and TrainingLibrary.for_boss(int(ChapterBoss.Kind.KITE)).size() == 4
		and TrainingLibrary.for_boss(int(ChapterBoss.Kind.SWORDMASTER)).size() == 5,
		"W12 R1 training order: total=%d warden=%d kite=%d sword=%d (expect 14, 5/4/5)" % [
			TrainingLibrary.TRAINING_ORDER.size(),
			TrainingLibrary.for_boss(int(ChapterBoss.Kind.WARDEN)).size(),
			TrainingLibrary.for_boss(int(ChapterBoss.Kind.KITE)).size(),
			TrainingLibrary.for_boss(int(ChapterBoss.Kind.SWORDMASTER)).size(),
		]
	)
	var w12_train_required: Array[String] = ["id", "index", "boss_kind", "move", "title", "prompt", "acceptable", "telegraph_frames", "cycles_to_master"]
	var w12_train_fields_ok: bool = true
	for w12_entry: Dictionary in TrainingLibrary.all_moves():
		for w12_tkey: String in w12_train_required:
			if not w12_entry.has(w12_tkey):
				w12_train_fields_ok = false
		if int(w12_entry.get("telegraph_frames", 0)) <= 0 or int(w12_entry.get("cycles_to_master", 0)) != 3:
			w12_train_fields_ok = false
		if (w12_entry.get("acceptable", []) as Array).is_empty():
			w12_train_fields_ok = false
		if String(w12_entry.get("title", "")).is_empty() or String(w12_entry.get("prompt", "")).is_empty():
			w12_train_fields_ok = false
	_assert(w12_train_fields_ok, "W12 R1 training fields: every entry has id/index/boss_kind/move/title/prompt/acceptable/telegraph>0/cycles==3")
	var w12_train_rt_ok: bool = true
	for w12_ti: int in range(TrainingLibrary.TRAINING_ORDER.size()):
		var w12_tid: StringName = TrainingLibrary.training_id_at(w12_ti)
		if w12_tid != TrainingLibrary.TRAINING_ORDER[w12_ti] or TrainingLibrary.index_of(w12_tid) != w12_ti:
			w12_train_rt_ok = false
		var w12_tdef: Dictionary = TrainingLibrary.get_move(w12_tid)
		if int(w12_tdef.get("index", -1)) != w12_ti:
			w12_train_rt_ok = false
		var w12_tfound: Dictionary = TrainingLibrary.entry_for(int(w12_tdef.get("boss_kind", -1)), int(w12_tdef.get("move", -1)))
		if StringName(w12_tfound.get("id", &"")) != w12_tid:
			w12_train_rt_ok = false
	if TrainingLibrary.training_id_at(-1) != &"" or TrainingLibrary.training_id_at(14) != &"" or not TrainingLibrary.entry_for(99, 99).is_empty():
		w12_train_rt_ok = false
	_assert(w12_train_rt_ok, "W12 R1 training round-trip: training_id_at/index_of/entry_for agree on all 14; out-of-range empty")

	# [W12-8] R4 practice surface: DummyMode enum (4 modes), CombatDirector.PRACTICE_SCALES, TrainingStats window.
	_assert(
		EnemyController.DummyMode.size() == 4
		and EnemyController.DummyMode.has(&"IMMORTAL") and EnemyController.DummyMode.has(&"INFINITE_POISE")
		and EnemyController.DummyMode.has(&"FIXED_POISE") and EnemyController.DummyMode.has(&"RECOVER_POISE"),
		"W12 R4 DummyMode enum: size=%d keys IMMORTAL/INFINITE_POISE/FIXED_POISE/RECOVER_POISE present" % EnemyController.DummyMode.size()
	)
	_assert(
		CombatDirector.PRACTICE_SCALES.size() == 3 and is_equal_approx(CombatDirector.PRACTICE_SCALES[0], 1.0)
		and is_equal_approx(CombatDirector.PRACTICE_SCALES[1], 0.5) and is_equal_approx(CombatDirector.PRACTICE_SCALES[2], 0.25),
		"W12 R4 PRACTICE_SCALES == [1.0, 0.5, 0.25] (got %s)" % str(CombatDirector.PRACTICE_SCALES)
	)
	_assert(int(TrainingStats.WINDOW_FRAMES) == 600, "W12 R4 TrainingStats.WINDOW_FRAMES=600 (got %d)" % int(TrainingStats.WINDOW_FRAMES))

	# [W12-9] R9 accessibility settings (+ R3 duel_finisher_enabled persistence). Ends with reset_for_tests().
	SettingsManager.reset_for_tests()
	_assert(
		SettingsManager.FLASH_PRESETS.size() == 4 and is_equal_approx(SettingsManager.FLASH_PRESETS[0], 0.0)
		and is_equal_approx(SettingsManager.FLASH_PRESETS[1], 0.35) and is_equal_approx(SettingsManager.FLASH_PRESETS[2], 0.70)
		and is_equal_approx(SettingsManager.FLASH_PRESETS[3], 1.0),
		"W12 R9 FLASH_PRESETS == [0.0, 0.35, 0.70, 1.0] (got %s)" % str(SettingsManager.FLASH_PRESETS)
	)
	SettingsManager.set_flash_scale(0.0)
	SettingsManager.step_flash_scale(-1)
	var w12_flash_wrapped: float = SettingsManager.flash_scale
	SettingsManager.step_flash_scale(1)
	_assert(
		is_equal_approx(w12_flash_wrapped, 1.0) and is_equal_approx(SettingsManager.flash_scale, 0.0),
		"W12 R9 flash step wrap: 0.0 step-1 -> %.2f (expect 1.0 wrap), step+1 -> %.2f (expect back to 0.0)" % [
			w12_flash_wrapped, SettingsManager.flash_scale,
		]
	)
	var w12_ser_flash: Dictionary = SettingsManager.serialize_to_dict()
	SettingsManager.deserialize_from_dict(w12_ser_flash)
	_assert(
		is_equal_approx(SettingsManager.flash_scale, 0.0),
		"W12 R9 flash 0.0 serialize round-trip stays 0.0 (got %.2f)" % SettingsManager.flash_scale
	)
	SettingsManager.flash_scale = 0.0
	var w12_eff0: float = SettingsManager.effective_flash_scale()
	SettingsManager.flash_scale = 0.35
	var w12_eff35: float = SettingsManager.effective_flash_scale()
	SettingsManager.flash_scale = 0.1
	var w12_eff10: float = SettingsManager.effective_flash_scale()
	_assert(
		is_equal_approx(w12_eff0, 0.0) and is_equal_approx(w12_eff35, 0.35) and is_equal_approx(w12_eff10, 0.2),
		"W12 R9 effective_flash_scale: 0.0->%.2f 0.35->%.2f 0.1->%.2f (expect 0.0/0.35/0.2 floor bypass)" % [w12_eff0, w12_eff35, w12_eff10]
	)
	SettingsManager.reset_for_tests()
	_assert(
		SettingsManager.JOY_DEADZONE_PRESETS.size() == 3 and is_equal_approx(SettingsManager.JOY_DEADZONE_PRESETS[0], 0.10)
		and is_equal_approx(SettingsManager.JOY_DEADZONE_PRESETS[1], 0.20) and is_equal_approx(SettingsManager.JOY_DEADZONE_PRESETS[2], 0.35)
		and is_equal_approx(SettingsManager.joy_deadzone, 0.20),
		"W12 R9 JOY_DEADZONE_PRESETS == [0.10, 0.20, 0.35] and default joy_deadzone=%.2f (expect 0.20)" % SettingsManager.joy_deadzone
	)
	var w12_cycle_dz_before: float = InputMap.action_get_deadzone(&"cycle_item")
	SettingsManager.set_joy_deadzone(0.35)
	_assert(
		is_equal_approx(SettingsManager.joy_deadzone, 0.35)
		and is_equal_approx(InputMap.action_get_deadzone(&"move_left"), 0.35)
		and is_equal_approx(InputMap.action_get_deadzone(&"cycle_item"), w12_cycle_dz_before),
		"W12 R9 set_joy_deadzone(0.35): var=%.2f move_leftDZ=%.2f cycle_itemDZ=%.2f (unchanged from %.2f)" % [
			SettingsManager.joy_deadzone, InputMap.action_get_deadzone(&"move_left"),
			InputMap.action_get_deadzone(&"cycle_item"), w12_cycle_dz_before,
		]
	)
	_assert(SettingsManager.duel_finisher_enabled, "W12 R3/R9 setting duel_finisher_enabled default true")
	SettingsManager.set_duel_finisher_enabled(false)
	var w12_ser_duel: Dictionary = SettingsManager.serialize_to_dict()
	SettingsManager.deserialize_from_dict(w12_ser_duel)
	_assert(not SettingsManager.duel_finisher_enabled, "W12 R3/R9 setting duel_finisher_enabled=false survives serialize round-trip")
	SettingsManager.deserialize_from_dict({})
	_assert(
		SettingsManager.duel_finisher_enabled and is_equal_approx(SettingsManager.joy_deadzone, 0.20) and not SettingsManager.reduce_motion,
		"W12 R9/R3 missing keys in deserialize: duel back to true, joy_deadzone=%.2f (expect 0.20), reduce_motion=false" % SettingsManager.joy_deadzone
	)
	SettingsManager.set_reduce_motion(true)
	var w12_ser_motion: Dictionary = SettingsManager.serialize_to_dict()
	SettingsManager.deserialize_from_dict(w12_ser_motion)
	_assert(
		SettingsManager.reduce_motion and is_equal_approx(SettingsManager.motion_scale(), 0.25),
		"W12 R9 reduce_motion=true survives round-trip (motion_scale=%.2f, expect 0.25)" % SettingsManager.motion_scale()
	)
	SettingsManager.reset_for_tests()
	_assert(
		SettingsManager.duel_finisher_enabled and not SettingsManager.reduce_motion
		and is_equal_approx(SettingsManager.joy_deadzone, 0.20) and is_equal_approx(SettingsManager.flash_scale, 1.0),
		"W12 R9 settings restored by reset_for_tests: duel=true reduce=false joy=0.20 flash=%.2f (expect 1.0)" % SettingsManager.flash_scale
	)
	# [W12-10] R8 ChallengeLedger v2 in-memory semantics: independent best-time / best-score merge.
	_assert(
		int(ChallengeLedger.SAVE_VERSION) == 2 and ChallengeLedger.BOSS_RECORD_BUCKETS.size() == 4
		and ChallengeLedger.BOSS_RECORD_BUCKETS[0] == "boss_rush" and ChallengeLedger.BOSS_RECORD_BUCKETS[1] == "boss_0"
		and ChallengeLedger.BOSS_RECORD_BUCKETS[2] == "boss_1" and ChallengeLedger.BOSS_RECORD_BUCKETS[3] == "boss_2",
		"W12 R8 ledger v2: SAVE_VERSION=%d buckets=%s (expect 2, boss_rush/boss_0/boss_1/boss_2)" % [
			int(ChallengeLedger.SAVE_VERSION), str(ChallengeLedger.BOSS_RECORD_BUCKETS),
		]
	)
	ChallengeLedger.reset_for_tests()
	_assert(ChallengeLedger.boss_record(&"boss_0").is_empty(), "W12 R8 ledger after reset: boss_0 record empty")
	var w12_led_ctx_a: Dictionary = rich_context.duplicate(true)
	w12_led_ctx_a["gallery_key"] = "boss_0"
	w12_led_ctx_a["elapsed"] = 120.0
	w12_led_ctx_a["title"] = "账本甲 · 墨卷"
	var w12_led_doc_a: InkScrollDoc = InkComposer.compose(wounded_tally, w12_led_ctx_a)
	var w12_led_res_a: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", w12_led_doc_a, &"preset_a")
	var w12_led_rec_a: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_assert(
		bool(w12_led_res_a.get("best_score", false)) and bool(w12_led_res_a.get("best_time", false))
		and is_equal_approx(float(w12_led_rec_a.get("best_time_sec", -1.0)), 120.0) and int(w12_led_rec_a.get("best_score", -1)) == 82
		and int(w12_led_rec_a.get("best_grade", -1)) == int(InkScrollDoc.Grade.EXQUISITE)
		and String(w12_led_rec_a.get("best_preset_id", "")) == "preset_a",
		"W12 R8 ledger first win creates record: time=%.1f score=%d grade=%d preset=%s (expect 120/82/EXQUISITE/preset_a)" % [
			float(w12_led_rec_a.get("best_time_sec", -1.0)), int(w12_led_rec_a.get("best_score", -1)),
			int(w12_led_rec_a.get("best_grade", -1)), String(w12_led_rec_a.get("best_preset_id", "")),
		]
	)
	var w12_led_ctx_b: Dictionary = rich_context.duplicate(true)
	w12_led_ctx_b["gallery_key"] = "boss_0"
	w12_led_ctx_b["elapsed"] = 60.0
	w12_led_ctx_b["title"] = "账本乙 · 墨卷"
	var w12_led_doc_b: InkScrollDoc = InkComposer.compose(sparse_tally, w12_led_ctx_b)
	var w12_led_res_b: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", w12_led_doc_b, &"preset_b")
	var w12_led_rec_b: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_assert(
		bool(w12_led_res_b.get("best_time", false)) and not bool(w12_led_res_b.get("best_score", false))
		and is_equal_approx(float(w12_led_rec_b.get("best_time_sec", -1.0)), 60.0) and int(w12_led_rec_b.get("best_score", -1)) == 82
		and int(w12_led_rec_b.get("best_grade", -1)) == int(InkScrollDoc.Grade.EXQUISITE)
		and String(w12_led_rec_b.get("best_preset_id", "")) == "preset_a",
		"W12 R8 ledger faster-weaker win updates only best_time: time=%.1f score=%d preset=%s (expect 60/82/preset_a)" % [
			float(w12_led_rec_b.get("best_time_sec", -1.0)), int(w12_led_rec_b.get("best_score", -1)),
			String(w12_led_rec_b.get("best_preset_id", "")),
		]
	)
	var w12_led_ctx_c: Dictionary = rich_context.duplicate(true)
	w12_led_ctx_c["gallery_key"] = "boss_0"
	w12_led_ctx_c["elapsed"] = 180.0
	w12_led_ctx_c["title"] = "账本丙 · 墨卷"
	var w12_led_doc_c: InkScrollDoc = InkComposer.compose(rich_tally, w12_led_ctx_c)
	var w12_led_res_c: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", w12_led_doc_c, &"preset_c")
	var w12_led_rec_c: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_assert(
		bool(w12_led_res_c.get("best_score", false)) and not bool(w12_led_res_c.get("best_time", false))
		and is_equal_approx(float(w12_led_rec_c.get("best_time_sec", -1.0)), 60.0) and int(w12_led_rec_c.get("best_score", -1)) == 97
		and int(w12_led_rec_c.get("best_grade", -1)) == int(InkScrollDoc.Grade.DIVINE)
		and String(w12_led_rec_c.get("best_preset_id", "")) == "preset_c",
		"W12 R8 ledger higher-score win updates score/grade/preset only: time=%.1f score=%d grade=%d preset=%s (expect 60/97/DIVINE/preset_c)" % [
			float(w12_led_rec_c.get("best_time_sec", -1.0)), int(w12_led_rec_c.get("best_score", -1)),
			int(w12_led_rec_c.get("best_grade", -1)), String(w12_led_rec_c.get("best_preset_id", "")),
		]
	)
	var w12_led_ctx_d: Dictionary = rich_context.duplicate(true)
	w12_led_ctx_d["gallery_key"] = "boss_0"
	w12_led_ctx_d["victory"] = false
	w12_led_ctx_d["elapsed"] = 10.0
	w12_led_ctx_d["title"] = "账本败卷 · 墨卷"
	var w12_led_doc_d: InkScrollDoc = InkComposer.compose(rich_tally, w12_led_ctx_d)
	var w12_led_res_d: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", w12_led_doc_d, &"preset_z")
	var w12_led_rec_d: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_assert(
		not bool(w12_led_res_d.get("best_score", true)) and not bool(w12_led_res_d.get("best_time", true))
		and is_equal_approx(float(w12_led_rec_d.get("best_time_sec", -1.0)), 60.0) and int(w12_led_rec_d.get("best_score", -1)) == 97
		and String(w12_led_rec_d.get("best_preset_id", "")) == "preset_c",
		"W12 R8 ledger defeat doc writes nothing: time=%.1f score=%d preset=%s (expect unchanged 60/97/preset_c)" % [
			float(w12_led_rec_d.get("best_time_sec", -1.0)), int(w12_led_rec_d.get("best_score", -1)),
			String(w12_led_rec_d.get("best_preset_id", "")),
		]
	)
	var w12_led_res_unknown: Dictionary = ChallengeLedger.record_boss_result(&"boss_9", w12_led_doc_c, &"preset_c")
	_assert(
		not bool(w12_led_res_unknown.get("best_score", true)) and not bool(w12_led_res_unknown.get("best_time", true))
		and ChallengeLedger.boss_record(&"boss_9").is_empty(),
		"W12 R8 ledger unknown bucket boss_9 rejected and stores nothing"
	)
	var w12_led_res_empty: Dictionary = ChallengeLedger.record_boss_result(&"boss_1", w12_led_doc_a, &"")
	var w12_led_rec_empty: Dictionary = ChallengeLedger.boss_record(&"boss_1")
	_assert(
		bool(w12_led_res_empty.get("best_score", false))
		and String(w12_led_rec_empty.get("best_preset_id", "")) == "custom" and int(w12_led_rec_empty.get("best_score", -1)) == 82,
		"W12 R8 ledger empty preset normalizes to custom: preset=%s score=%d (expect custom/82)" % [
			String(w12_led_rec_empty.get("best_preset_id", "")), int(w12_led_rec_empty.get("best_score", -1)),
		]
	)
	ChallengeLedger.reset_for_tests()
	_assert(ChallengeLedger.boss_record(&"boss_0").is_empty(), "W12 R8 ledger restored empty by reset_for_tests")

	# [W13-1] Circling Spacing & Flanking Ring: CombatDirector.has_attack_token,
	# pure CirclingRing.compute_slot geometry, and live EnemyController pack behavior.
	CombatDirector.reset_arena_state()
	_assert(not CombatDirector.has_attack_token(81301), "W13-1 has_attack_token false before request")
	var w13_tok_ok := CombatDirector.request_attack_token(81301, false)
	_assert(
		w13_tok_ok and CombatDirector.has_attack_token(81301) and not CombatDirector.has_attack_token(81302),
		"W13-1 has_attack_token true for holder (81301) and false for non-holder (81302)"
	)
	CombatDirector.release_attack_token(81301)
	_assert(not CombatDirector.has_attack_token(81301), "W13-1 has_attack_token false after release")

	# Pure CirclingRing: 2 siblings starting on the same side split into opposite flanks (-1 / +1)
	var w13_ppos := Vector2(0.0, CombatArena.FLOOR_Y)
	var w13_sib_a: Array[Dictionary] = [{"id": 202, "x": 160.0, "z": 0.0, "side": 0, "has_token": false}]
	var w13_sib_b: Array[Dictionary] = [{"id": 101, "x": 150.0, "z": 0.0, "side": 0, "has_token": false}]
	var w13_slot_a := CirclingRing.compute_slot(101, Vector2(150.0, CombatArena.FLOOR_Y), 0.0, w13_ppos, 0.0, w13_sib_a, 768.0, false, 10, 0)
	var w13_slot_b := CirclingRing.compute_slot(202, Vector2(160.0, CombatArena.FLOOR_Y), 0.0, w13_ppos, 0.0, w13_sib_b, 768.0, false, 10, 0)
	_assert(
		int(w13_slot_a["side"]) != int(w13_slot_b["side"])
		and (int(w13_slot_a["side"]) == -1 or int(w13_slot_a["side"]) == 1)
		and (int(w13_slot_b["side"]) == -1 or int(w13_slot_b["side"]) == 1),
		"W13-1 CirclingRing flank balance splits 2 siblings onto opposite sides: a=%d b=%d" % [
			int(w13_slot_a["side"]), int(w13_slot_b["side"]),
		]
	)
	# Distance band [RING_MIN_PX, RING_MAX_PX] across breathing frames
	var w13_band_ok := true
	for w13_f in [0, 17, 35, 70, 115]:
		var w13_s := CirclingRing.compute_slot(101, Vector2(150.0, CombatArena.FLOOR_Y), 0.0, w13_ppos, 0.0, w13_sib_a, 768.0, false, w13_f, int(w13_slot_a["side"]))
		var w13_dist := absf(float(w13_s["target_x"]) - w13_ppos.x)
		if w13_dist < CirclingRing.RING_MIN_PX - 0.01 or w13_dist > CirclingRing.RING_MAX_PX + 0.01:
			w13_band_ok = false
	_assert(w13_band_ok, "W13-1 CirclingRing target_x stays within [115, 179] px band across breathing frames")

	# Wall-proximity flank flip: player near left wall forces +1, near right wall forces -1
	var w13_left_wall_slot := CirclingRing.compute_slot(
		101, Vector2(-650.0, CombatArena.FLOOR_Y), 0.0, Vector2(-620.0, CombatArena.FLOOR_Y), 0.0,
		[], 768.0, false, 20, -1
	)
	var w13_right_wall_slot := CirclingRing.compute_slot(
		101, Vector2(650.0, CombatArena.FLOOR_Y), 0.0, Vector2(620.0, CombatArena.FLOOR_Y), 0.0,
		[], 768.0, false, 20, 1
	)
	_assert(
		int(w13_left_wall_slot["side"]) == 1 and int(w13_right_wall_slot["side"]) == -1
		and float(w13_left_wall_slot["target_x"]) >= -768.0 + 52.0 and float(w13_left_wall_slot["target_x"]) <= 768.0 - 52.0
		and float(w13_right_wall_slot["target_x"]) >= -768.0 + 52.0 and float(w13_right_wall_slot["target_x"]) <= 768.0 - 52.0,
		"W13-1 CirclingRing wall-proximity flank flip: leftWall side=%d x=%.1f, rightWall side=%d x=%.1f" % [
			int(w13_left_wall_slot["side"]), float(w13_left_wall_slot["target_x"]),
			int(w13_right_wall_slot["side"]), float(w13_right_wall_slot["target_x"]),
		]
	)

	# Elevated platform Z clamping vs ground depth lane staggering
	var w13_elev_slot := CirclingRing.compute_slot(
		101, Vector2(150.0, CombatArena.PLATFORM_Y), 0.0, Vector2(0.0, CombatArena.PLATFORM_Y), 0.0,
		[], 768.0, true, 12, 1
	)
	var w13_same_flank_sibs_1: Array[Dictionary] = [
		{"id": 102, "x": 160.0, "z": 0.0, "side": 1, "has_token": false},
		{"id": 103, "x": -150.0, "z": 0.0, "side": -1, "has_token": false},
	]
	var w13_same_flank_sibs_2: Array[Dictionary] = [
		{"id": 101, "x": 150.0, "z": 0.0, "side": 1, "has_token": false},
		{"id": 103, "x": -150.0, "z": 0.0, "side": -1, "has_token": false},
	]
	var w13_z_r0 := CirclingRing.compute_slot(101, Vector2(150.0, CombatArena.FLOOR_Y), 0.0, w13_ppos, 0.0, w13_same_flank_sibs_1, 768.0, false, 12, 1)
	var w13_z_r1 := CirclingRing.compute_slot(102, Vector2(160.0, CombatArena.FLOOR_Y), 0.0, w13_ppos, 0.0, w13_same_flank_sibs_2, 768.0, false, 12, 1)
	_assert(
		float(w13_elev_slot["target_z"]) >= DepthPlane.PLATFORM_Z_MIN + 6.0 - 0.01
		and float(w13_elev_slot["target_z"]) <= DepthPlane.PLATFORM_Z_MAX - 6.0 + 0.01
		and absf(float(w13_z_r0["target_z"]) - float(w13_z_r1["target_z"])) >= 40.0,
		"W13-1 CirclingRing elevated Z=%.1f clamped to [%.1f, %.1f], ground same-flank Z stagger r0=%.1f r1=%.1f" % [
			float(w13_elev_slot["target_z"]), DepthPlane.PLATFORM_Z_MIN + 6.0, DepthPlane.PLATFORM_Z_MAX - 6.0,
			float(w13_z_r0["target_z"]), float(w13_z_r1["target_z"]),
		]
	)

	# Live EnemyController integration: 3 grunts with max tokens occupied enter circling, hold flank separation,
	# and step into attack once tokens release; solo grunt with free tokens does NOT passively circle.
	_arena.reset_arena()
	_arena._clear_enemies()
	CombatDirector.reset_arena_state()
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	CombatDirector.request_attack_token(81391, false)
	CombatDirector.physics_frame += CombatDirector.MIN_ATTACK_STAGGER_FRAMES
	CombatDirector.request_attack_token(81392, false)
	var w13_g1 := _arena._spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(130.0, CombatArena.FLOOR_Y), EnemyController.new(), {"z": 0.0})
	var w13_g2 := _arena._spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(155.0, CombatArena.FLOOR_Y), EnemyController.new(), {"z": 0.0})
	var w13_g3 := _arena._spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(180.0, CombatArena.FLOOR_Y), EnemyController.new(), {"z": 0.0})
	var w13_grunts: Array[EnemyController] = [w13_g1, w13_g2, w13_g3]
	for g: EnemyController in w13_grunts:
		g._attack_cooldown_frames = 0
	await _step_frames(95)
	var w13_all_circling := true
	var w13_left_flank := 0
	var w13_right_flank := 0
	var w13_min_dist := INF
	for g: EnemyController in w13_grunts:
		if not g.is_circling:
			w13_all_circling = false
		if g.global_position.x < _player.global_position.x - 40.0:
			w13_left_flank += 1
		elif g.global_position.x > _player.global_position.x + 40.0:
			w13_right_flank += 1
		w13_min_dist = minf(w13_min_dist, absf(g.global_position.x - _player.global_position.x))
	_assert(
		w13_all_circling and w13_left_flank >= 1 and w13_right_flank >= 1 and w13_min_dist >= 95.0,
		"W13-1 3 grunts with occupied tokens circle on both flanks: all_circling=%s L=%d R=%d min_dx=%.1f" % [
			str(w13_all_circling), w13_left_flank, w13_right_flank, w13_min_dist,
		]
	)
	CombatDirector.release_attack_token(81391)
	CombatDirector.release_attack_token(81392)
	CombatDirector.physics_frame += CombatDirector.MIN_ATTACK_STAGGER_FRAMES
	var w13_acquired_attack := false
	for _f in range(70):
		await _step_frames(1)
		for g: EnemyController in w13_grunts:
			if g.state in [EnemyController.State.ATTACK_TELEGRAPH, EnemyController.State.ATTACK_ACTIVE] and CombatDirector.has_attack_token(g.get_instance_id()) and not g.is_circling:
				w13_acquired_attack = true
				break
		if w13_acquired_attack:
			break
	_assert(w13_acquired_attack, "W13-1 releasing tokens lets a waiting circling grunt acquire token and attack")

	# Solo grunt with free tokens rushes straight in without passively circling
	_arena.reset_arena()
	_arena._clear_enemies()
	CombatDirector.reset_arena_state()
	_player.set_depth_z(0.0)
	_player.global_position = Vector2(0.0, CombatArena.FLOOR_Y)
	_player.velocity = Vector2.ZERO
	_player.reset_physics_interpolation()
	var w13_solo := _arena._spawn_enemy(EnemyController.Archetype.STRIKER_GRUNT, Vector2(180.0, CombatArena.FLOOR_Y), EnemyController.new(), {"z": 0.0})
	w13_solo._attack_cooldown_frames = 0
	var w13_solo_ever_circled := false
	var w13_solo_attacked := false
	for _f in range(60):
		await _step_frames(1)
		if w13_solo.is_circling:
			w13_solo_ever_circled = true
		if w13_solo.state in [EnemyController.State.ATTACK_TELEGRAPH, EnemyController.State.ATTACK_ACTIVE]:
			w13_solo_attacked = true
			break
	_assert(
		(not w13_solo_ever_circled) and w13_solo_attacked,
		"W13-1 solo grunt with free tokens does not passively circle and attacks directly (circled=%s attacked=%s)" % [
			str(w13_solo_ever_circled), str(w13_solo_attacked),
		]
	)
	CombatDirector.reset_arena_state()

	# [W13-2] Breakable Brittle Wall & Hidden Alcove Cache:
	# 1) max_hp == 3, blocks projectiles without taking projectile damage, light chips, heavy breaks.
	ProgressionManager.reset_for_tests()
	_arena.reset_arena()
	_arena.spawn_wave(2) # StrikerGrunt (no super-armor dmg reduction; verifies exact -34 poise & -20 dmg)
	await _step_frames(2)
	var w13_2_wall := BreakableProp.new()
	w13_2_wall.prop_kind = BreakableProp.PropKind.BRITTLE_WALL
	w13_2_wall.secret_reward = &""
	w13_2_wall.depth_z = 0.0
	w13_2_wall.position = Vector2(260.0, CombatArena.FLOOR_Y)
	_arena.prop_container.add_child(w13_2_wall)
	_assert(
		w13_2_wall.max_hp == 3 and w13_2_wall.hp == 3 and w13_2_wall.blocks_projectiles() and not w13_2_wall.takes_projectile_damage(),
		"W13-2 BrittleWall init: max_hp=%d hp=%d blocks_proj=%s takes_proj_dmg=%s" % [
			w13_2_wall.max_hp, w13_2_wall.hp, str(w13_2_wall.blocks_projectiles()), str(w13_2_wall.takes_projectile_damage()),
		]
	)
	var w13_2_arrow := Projectile.new()
	w13_2_arrow.kind = Projectile.Kind.ARROW
	w13_2_arrow.velocity = Vector2(-600.0, 0.0)
	w13_2_arrow.target_player = _player
	w13_2_arrow.prop_container = _arena.prop_container
	w13_2_arrow.slash_vfx = _arena.slash_vfx
	w13_2_arrow.global_position = Vector2(w13_2_wall.global_position.x + 36.0, CombatArena.FLOOR_Y - 72.0)
	_arena.projectile_container.add_child(w13_2_arrow)
	await _step_frames(8)
	_assert(
		not is_instance_valid(w13_2_arrow) and not w13_2_wall.broken and w13_2_wall.hp == 3,
		"W13-2 BrittleWall absorbs projectile without taking damage (hp=%d broken=%s)" % [w13_2_wall.hp, str(w13_2_wall.broken)]
	)
	var w13_2_light_broke := w13_2_wall.take_hit(1, 1)
	_assert(
		not w13_2_light_broke and not w13_2_wall.broken and w13_2_wall.hp == 2,
		"W13-2 BrittleWall light hit (weight=1) chips hp 3->%d without breaking" % w13_2_wall.hp
	)
	var w13_2_heavy_broke := w13_2_wall.take_hit(2, 1)
	_assert(
		w13_2_heavy_broke and w13_2_wall.broken and w13_2_wall.hp == 0 and not w13_2_wall.breached_by_enemy_slam,
		"W13-2 BrittleWall heavy hit (weight=2) breaks wall cleanly (hp=%d by_slam=%s)" % [w13_2_wall.hp, str(w13_2_wall.breached_by_enemy_slam)]
	)

	# 2) Knocked-back enemy slamming into BrittleWall 1-shots it, emits brittle_wall_breached,
	#    deals +34 poise / 20 dmg shock burst, and rebounds slamming enemy into AIR_JUGGLED.
	w13_2_wall.reset_prop()
	var w13_2_breach_events: Array[Dictionary] = []
	var w13_2_on_breach := func(p: Node, pos: Vector2, dir: int, by_slam: bool) -> void:
		w13_2_breach_events.append({"prop": p, "pos": pos, "dir": dir, "by_slam": by_slam})
	CombatDirector.brittle_wall_breached.connect(w13_2_on_breach)
	var w13_2_guard := _arena.enemy_container.get_child(0) as EnemyController
	w13_2_guard.global_position = Vector2(w13_2_wall.global_position.x - 42.0, CombatArena.FLOOR_Y)
	w13_2_guard.depth_z = 0.0
	w13_2_guard.runtime.hp = 120
	w13_2_guard.runtime.max_poise = 80
	w13_2_guard.runtime.poise = 80
	w13_2_guard.runtime.poise_broken_frames = 0
	w13_2_guard.reset_physics_interpolation()
	w13_2_guard.velocity = Vector2(340.0, -30.0)
	w13_2_guard.runtime.is_grounded = false
	w13_2_guard.state = EnemyController.State.LAUNCHED
	var w13_2_hp_pre := w13_2_guard.runtime.hp
	var w13_2_poise_pre := w13_2_guard.runtime.poise
	for _w13_f in range(10):
		await _step_frames(1)
		if w13_2_wall.broken:
			break
	CombatDirector.brittle_wall_breached.disconnect(w13_2_on_breach)
	_assert(
		w13_2_wall.broken and w13_2_wall.breached_by_enemy_slam
		and w13_2_breach_events.size() == 1 and bool(w13_2_breach_events[0].get("by_slam", false)),
		"W13-2 Enemy wall-slam 1-shots BrittleWall and emits brittle_wall_breached(by_enemy_slam=true) (events=%d)" % w13_2_breach_events.size()
	)
	_assert(
		w13_2_guard.runtime.poise <= w13_2_poise_pre - 34 and w13_2_guard.runtime.hp <= w13_2_hp_pre - 20
		and w13_2_guard.state == EnemyController.State.AIR_JUGGLED and w13_2_guard.velocity.x < 0.0 and w13_2_guard.velocity.y < 0.0,
		"W13-2 Wall-slam breach deals +34 poise (%d->%d) / 20 dmg (%d->%d) and rebounds into AIR_JUGGLED (state=%d vel=%s)" % [
			w13_2_poise_pre, w13_2_guard.runtime.poise, w13_2_hp_pre, w13_2_guard.runtime.hp, int(w13_2_guard.state), str(w13_2_guard.velocity),
		]
	)

	# 3) Alcove cache reward heals injured player, boosts ultimate_gauge, grants drop;
	#    Stage 6 / Stage 4 / Stage 12 mount BRITTLE_WALL at the end without shifting existing prop indices.
	ProgressionManager.reset_for_tests()
	_arena.start_chapter_campaign(5) # Stage 6 s06_rest_bridge
	await _step_frames(2)
	var w13_2_s6_p0 := _arena.prop_container.get_child(0) as BreakableProp
	var w13_2_s6_p1 := _arena.prop_container.get_child(1) as BreakableProp
	var w13_2_s6_wall := _arena.prop_container.get_child(2) as BreakableProp
	_assert(
		w13_2_s6_p0.prop_kind == BreakableProp.PropKind.TEA_SHRINE
		and w13_2_s6_p1.prop_kind == BreakableProp.PropKind.SHOJI_SCREEN
		and w13_2_s6_wall.prop_kind == BreakableProp.PropKind.BRITTLE_WALL
		and w13_2_s6_wall.secret_reward == &"alcove_cache",
		"W13-2 Stage 6 mounts BRITTLE_WALL(alcove_cache) at index 2 preserving TEA_SHRINE(0) & SHOJI_SCREEN(1)"
	)
	_player.runtime.hp = 60
	_player.ultimate_gauge = 40.0
	ProgressionManager.consume_item_charge(&"item_whetstone_oil")
	var w13_2_oil_before := ProgressionManager.get_item_charges(&"item_whetstone_oil")
	var w13_2_healed_amts: Array[int] = []
	var w13_2_on_heal := func(amt: int, _pos: Vector2) -> void:
		w13_2_healed_amts.append(amt)
	CombatDirector.player_healed.connect(w13_2_on_heal)
	w13_2_s6_wall.take_hit(3, 1)
	CombatDirector.player_healed.disconnect(w13_2_on_heal)
	_assert(
		_player.runtime.hp == 80 and w13_2_healed_amts == [20]
		and is_equal_approx(_player.ultimate_gauge, 75.0)
		and ProgressionManager.get_item_charges(&"item_whetstone_oil") == w13_2_oil_before + 1,
		"W13-2 Alcove cache heals +20 HP (60->%d), +35 ult (40->%.1f), grants whetstone oil (%d->%d)" % [
			_player.runtime.hp, _player.ultimate_gauge, w13_2_oil_before, ProgressionManager.get_item_charges(&"item_whetstone_oil"),
		]
	)

	_arena.start_chapter_campaign(3) # Stage 4 s04_oil_corridor
	await _step_frames(2)
	var w13_2_s4_p1 := _arena.prop_container.get_child(1) as BreakableProp
	var w13_2_s4_wall := _arena.prop_container.get_child(3) as BreakableProp
	_assert(
		w13_2_s4_p1.prop_kind == BreakableProp.PropKind.OIL_BRAZIER
		and w13_2_s4_wall.prop_kind == BreakableProp.PropKind.BRITTLE_WALL
		and w13_2_s4_wall.secret_reward == &"oil_cache",
		"W13-2 Stage 4 mounts BRITTLE_WALL(oil_cache) at index 3 preserving OIL_BRAZIER(1)"
	)
	_player.ultimate_gauge = 50.0
	var w13_2_gourd_before := ProgressionManager.get_item_charges(&"item_oil_gourd")
	w13_2_s4_wall.take_hit(3, -1)
	_assert(
		is_equal_approx(_player.ultimate_gauge, 75.0)
		and ProgressionManager.get_item_charges(&"item_oil_gourd") == w13_2_gourd_before + 1,
		"W13-2 Oil cache boosts +25 ult (50->%.1f) and grants oil gourd (%d->%d)" % [
			_player.ultimate_gauge, w13_2_gourd_before, ProgressionManager.get_item_charges(&"item_oil_gourd"),
		]
	)

	_arena.start_chapter_campaign(11) # Stage 12 s12_twin_shadows
	await _step_frames(2)
	var w13_2_s12_p0 := _arena.prop_container.get_child(0) as BreakableProp
	var w13_2_s12_p1 := _arena.prop_container.get_child(1) as BreakableProp
	var w13_2_s12_wall := _arena.prop_container.get_child(2) as BreakableProp
	_assert(
		w13_2_s12_p0.prop_kind == BreakableProp.PropKind.LANTERN_PILLAR
		and w13_2_s12_p1.prop_kind == BreakableProp.PropKind.LANTERN_PILLAR
		and w13_2_s12_wall.prop_kind == BreakableProp.PropKind.BRITTLE_WALL
		and w13_2_s12_wall.secret_reward == &"alcove_cache",
		"W13-2 Stage 12 mounts BRITTLE_WALL(alcove_cache) at index 2 preserving LANTERN_PILLAR(0,1)"
	)

	# W13-4: ChapterLibrary registry, Chapter 2 Frost-Ash Post 5-stage skeleton, and chapter2_cleared progression round-trip
	_assert(
		ChapterLibrary.DEFAULT_CHAPTER_ID == &"chapter1"
		and ChapterLibrary.CHAPTER_ORDER == [&"chapter1", &"chapter2"]
		and ChapterLibrary.is_valid_chapter(&"chapter1")
		and ChapterLibrary.is_valid_chapter(&"chapter2")
		and not ChapterLibrary.is_valid_chapter(&"chapter99"),
		"W13-4 ChapterLibrary registers chapter1 & chapter2 and rejects unknown IDs"
	)
	_assert(
		ChapterLibrary.cycle_chapter(&"chapter1", 1) == &"chapter2"
		and ChapterLibrary.cycle_chapter(&"chapter2", 1) == &"chapter1"
		and ChapterLibrary.cycle_chapter(&"chapter1", -1) == &"chapter2",
		"W13-4 ChapterLibrary.cycle_chapter wraps cleanly in both directions"
	)
	var c1_meta := ChapterLibrary.get_chapter(&"chapter1")
	var c2_meta := ChapterLibrary.get_chapter(&"chapter2")
	_assert(
		int(c1_meta.get("stage_count", 0)) == 15 and String(c1_meta.get("gallery_key", "")) == "chapter1"
		and c1_meta.get("status", &"") == &"complete"
		and int(c2_meta.get("stage_count", 0)) == 5 and String(c2_meta.get("gallery_key", "")) == ""
		and c2_meta.get("status", &"") == &"skeleton"
		and ChapterLibrary.build_rooms(&"chapter1").size() == 15
		and ChapterLibrary.build_rooms(&"chapter2").size() == 5,
		"W13-4 ChapterLibrary metadata and build_rooms match Chapter 1 (15) and Chapter 2 skeleton (5)"
	)
	var c1_for_disjoint := CombatRoomData.build_chapter1_rooms()
	var c2_rooms := CombatRoomData.build_chapter2_rooms()
	var c1_rids: Dictionary = {}
	var c1_sids: Dictionary = {}
	for r1: CombatRoomData in c1_for_disjoint:
		c1_rids[r1.room_id] = true
		if r1.seal_id != &"":
			c1_sids[r1.seal_id] = true
	var c2_rids: Dictionary = {}
	var c2_sids: Dictionary = {}
	var c2_ids_ok := c2_rooms.size() == 5
	var c2_max_mobs := 0
	var c2_combat_waves := 0
	for idx_c2 in range(c2_rooms.size()):
		var r2: CombatRoomData = c2_rooms[idx_c2]
		if r2.room_index != idx_c2 or not String(r2.room_id).begins_with("c2_") or c1_rids.has(r2.room_id) or c2_rids.has(r2.room_id):
			c2_ids_ok = false
		c2_rids[r2.room_id] = true
		if r2.seal_id != &"":
			if not String(r2.seal_id).begins_with("c2_") or c1_sids.has(r2.seal_id) or c2_sids.has(r2.seal_id):
				c2_ids_ok = false
			c2_sids[r2.seal_id] = true
		for w2: Dictionary in r2.waves:
			if w2.has("boss"):
				continue
			var el2: Array = w2.get("enemies", [])
			c2_combat_waves += 1
			c2_max_mobs = maxi(c2_max_mobs, el2.size())
			if el2.is_empty():
				c2_ids_ok = false
	var c2_s4_has_l2 := false
	for p2: Dictionary in c2_rooms[3].platforms:
		if int(p2.get("tier", 1)) == 2:
			c2_s4_has_l2 = true
	_assert(
		c2_ids_ok and c2_rids.size() == 5 and c2_sids.size() == 4 and c2_combat_waves == 5 and c2_max_mobs <= 4,
		"W13-4 Chapter 2 5-stage IDs/seals are unique & disjoint from Chapter 1 with <=4 same-screen cap (waves=%d max=%d)" % [c2_combat_waves, c2_max_mobs]
	)
	_assert(
		c2_rooms[0].room_id == &"c2_s01_frost_post" and c2_rooms[0].waves.is_empty() and c2_rooms[0].has_torii_landmark
		and c2_rooms[1].room_id == &"c2_s02_charred_stable" and c2_rooms[1].seal_id == &"c2_seal_stable_fire" and c2_rooms[1].seal_kind == &"fire_break"
		and c2_rooms[2].room_id == &"c2_s03_broken_causeway" and c2_rooms[2].waves.is_empty() and c2_rooms[2].has_bridge_gap
		and is_equal_approx(c2_rooms[2].gap_start_x, -84.0) and is_equal_approx(c2_rooms[2].gap_end_x, 84.0)
		and c2_rooms[2].seal_id == &"c2_seal_causeway_shrine" and c2_rooms[2].seal_kind == &"keep_shrine"
		and c2_rooms[3].room_id == &"c2_s04_watchtower_steps" and c2_s4_has_l2 and c2_rooms[3].seal_id == &"c2_seal_tower_air"
		and c2_rooms[3].waves[0].get("arrow_rain", {}).get("mode", &"") == &"point_only"
		and c2_rooms[4].room_id == &"c2_s05_post_citadel" and c2_rooms[4].is_boss_room
		and int(c2_rooms[4].waves[1].get("boss", -1)) == int(ChapterBoss.Kind.WARDEN)
		and c2_rooms[4].seal_id == &"c2_seal_citadel_fire" and c2_rooms[4].seal_kind == &"fire_break_boss",
		"W13-4 Chapter 2 stages 1-5 match vista, stable, bridge gap (-84..84), L2 watchtower arrow rain, and Warden final boss skeleton"
	)

	ProgressionManager.reset_for_tests()
	var c2_init_clean := not ProgressionManager.chapter1_cleared and not ProgressionManager.chapter2_cleared
	ProgressionManager.mark_chapter2_cleared()
	var c2_marked_isolated := ProgressionManager.chapter2_cleared and not ProgressionManager.chapter1_cleared
	var c2_cp := ProgressionManager.snapshot_for_checkpoint()
	var c2_full := ProgressionManager.snapshot_full_state()
	var c2_dict := ProgressionManager.serialize_to_dict()
	ProgressionManager.reset_for_tests()
	ProgressionManager.restore_from_checkpoint(c2_cp)
	var c2_cp_ok := ProgressionManager.chapter2_cleared and not ProgressionManager.chapter1_cleared
	ProgressionManager.reset_for_tests()
	ProgressionManager.restore_full_state(c2_full)
	var c2_full_ok := ProgressionManager.chapter2_cleared and not ProgressionManager.chapter1_cleared
	ProgressionManager.reset_for_tests()
	ProgressionManager.deserialize_from_dict(c2_dict)
	var c2_dict_ok := ProgressionManager.chapter2_cleared and not ProgressionManager.chapter1_cleared
	ProgressionManager.deserialize_from_dict({"version": ProgressionManager.SAVE_VERSION, "chapter1_cleared": true})
	var c2_legacy_ok := ProgressionManager.chapter1_cleared and not ProgressionManager.chapter2_cleared
	ProgressionManager.reset_for_tests()
	_assert(
		c2_init_clean and c2_marked_isolated and c2_cp_ok and c2_full_ok and c2_dict_ok and c2_legacy_ok
		and not ProgressionManager.chapter1_cleared and not ProgressionManager.chapter2_cleared,
		"W13-4 ProgressionManager.chapter2_cleared round-trips across checkpoint/full/dict without polluting chapter1_cleared"
	)

	_assert(
		not _arena.select_chapter(&"invalid_chapter"),
		"W13-4 CombatArena.select_chapter rejects invalid chapter IDs"
	)
	_arena.start_chapter_campaign(0, &"chapter2")
	var c2_arena_ok := _arena.active_chapter_id == &"chapter2" and _arena.chapter_rooms.size() == 5 and _arena.current_room.room_id == &"c2_s01_frost_post"
	_arena.start_chapter_campaign(0)
	var c1_default_ok := _arena.active_chapter_id == &"chapter1" and _arena.chapter_rooms.size() == 15 and _arena.current_room.room_id == &"s01_bridge_vista"
	_assert(
		c2_arena_ok and c1_default_ok,
		"W13-4 CombatArena.start_chapter_campaign loads Chapter 2 (5 rooms) explicitly and preserves Chapter 1 (15 rooms) default"
	)

	# =========================================================================
	# W13-3: Crimson Moon Phase-2 Pillar-Shatter & Arena Expansion Transition
	# =========================================================================
	_arena.reset_arena(13)
	await _step_frames(2)
	CombatDirector.end_slowmo()
	var w13_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	var w13_pre_hw: float = _arena._current_half_width
	var w13_pre_pillars: int = 0
	for w13_p_node: Node in _arena.prop_container.get_children():
		if w13_p_node is BreakableProp and (w13_p_node as BreakableProp).prop_kind == BreakableProp.PropKind.LANTERN_PILLAR and not (w13_p_node as BreakableProp).broken:
			w13_pre_pillars += 1
	w13_boss.set_depth_z(24.0)
	w13_boss.global_position = Vector2(360.0, CombatArena.FLOOR_Y + 24.0)
	w13_boss.runtime.hp = w13_boss.runtime.max_hp / 2
	w13_boss.runtime.invuln_frames = 0
	w13_boss.step_combat_tick(1.0 / 60.0)
	var w13_entered_gather := w13_boss.phase == 2 and w13_boss.crimson_beat == ChapterBoss.CrimsonBeat.GATHER \
		and w13_boss.is_in_crimson_transition() and w13_boss.runtime.invuln_frames > 0 and not w13_boss.hurtbox.monitorable
	var w13_probe_hit := HitEffectData.new()
	w13_probe_hit.damage = 50
	w13_probe_hit.poise_damage = 30
	w13_probe_hit.hitstop_frames = 0
	var w13_mid_hp := w13_boss.runtime.hp
	var w13_mid_out: Dictionary = w13_boss.receive_hit(w13_probe_hit, 1, &"ground_x1")
	var w13_invuln_blocked := bool(w13_mid_out.get("ignored", false)) and w13_boss.runtime.hp == w13_mid_hp
	var w13_saw_cleave := false
	var w13_saw_expand := false
	var w13_stayed_invuln := not w13_boss.hurtbox.monitorable
	for w13_step in range(2, ChapterBoss.CRIMSON_TRANSITION_FRAMES + 1):
		w13_boss.step_combat_tick(1.0 / 60.0)
		if w13_boss.crimson_beat == ChapterBoss.CrimsonBeat.CLEAVE:
			w13_saw_cleave = true
		elif w13_boss.crimson_beat == ChapterBoss.CrimsonBeat.EXPAND:
			w13_saw_expand = true
		if w13_step < ChapterBoss.CRIMSON_TRANSITION_FRAMES and w13_boss.hurtbox.monitorable:
			w13_stayed_invuln = false
	_assert(
		w13_entered_gather and w13_invuln_blocked and w13_saw_cleave and w13_saw_expand and w13_stayed_invuln
		and w13_boss.crimson_beat == ChapterBoss.CrimsonBeat.NONE and not w13_boss.is_in_crimson_transition()
		and absf(w13_boss.global_position.x) < 20.0 and absf(w13_boss.depth_z) < 2.0
		and w13_boss.runtime.invuln_frames == 0 and w13_boss.hurtbox.monitorable,
		"W13-3 Swordmaster Crimson transition GATHER->CLEAVE->EXPAND->NONE in %d frames: gather=%s blocked=%s cleave=%s expand=%s invuln=%s beat=%d pos=(%.1f,z=%.1f) vuln=%s" % [
			ChapterBoss.CRIMSON_TRANSITION_FRAMES, str(w13_entered_gather), str(w13_invuln_blocked),
			str(w13_saw_cleave), str(w13_saw_expand), str(w13_stayed_invuln), int(w13_boss.crimson_beat),
			w13_boss.global_position.x, w13_boss.depth_z, str(w13_boss.hurtbox.monitorable)
		]
	)
	var w13_intact_after: int = 0
	for w13_p_node2: Node in _arena.prop_container.get_children():
		if w13_p_node2 is BreakableProp and (w13_p_node2 as BreakableProp).prop_kind == BreakableProp.PropKind.LANTERN_PILLAR and not (w13_p_node2 as BreakableProp).broken:
			w13_intact_after += 1
	var w13_expected_hw: float = minf(CombatArena.CRIMSON_ARENA_MAX_HALF_WIDTH, w13_pre_hw + CombatArena.CRIMSON_ARENA_EXPAND_PX)
	var w13_flank_x: float = w13_expected_hw - 120.0
	var w13_enemy_fires: int = 0
	var w13_has_left_wall := false
	var w13_has_right_wall := false
	for w13_h_node: Node in _arena.hazard_container.get_children():
		if w13_h_node is HazardZone:
			var w13_hz := w13_h_node as HazardZone
			if w13_hz.allegiance == HazardZone.Allegiance.ENEMY:
				w13_enemy_fires += 1
				if absf(w13_hz.position.x + w13_flank_x) < 2.0 and is_equal_approx(w13_hz.zone_width, 168.0) and w13_hz.duration_frames == 360:
					w13_has_left_wall = true
				if absf(w13_hz.position.x - w13_flank_x) < 2.0 and is_equal_approx(w13_hz.zone_width, 168.0) and w13_hz.duration_frames == 360:
					w13_has_right_wall = true
	var w13_haz_before_idem: int = _arena.hazard_container.get_child_count()
	_arena._expand_crimson_arena()
	var w13_idem_ok := is_equal_approx(_arena._current_half_width, w13_expected_hw) and _arena.hazard_container.get_child_count() == w13_haz_before_idem
	_assert(
		w13_pre_pillars >= 2 and w13_intact_after == 0 and _arena.crimson_arena_expanded
		and is_equal_approx(_arena._current_half_width, w13_expected_hw)
		and is_equal_approx(_player.arena_half_width, w13_expected_hw)
		and is_equal_approx(w13_boss.arena_half_width, w13_expected_hw)
		and is_equal_approx(_arena.arena_grid.current_half_width, w13_expected_hw)
		and w13_enemy_fires == w13_pre_pillars + 2 and w13_has_left_wall and w13_has_right_wall and w13_idem_ok,
		"W13-3 Crimson arena expansion: pillars %d->%d expanded=%s hw=%.1f/%.1f player=%.1f boss=%.1f grid=%.1f enemyFires=%d walls=%s/%s idem=%s" % [
			w13_pre_pillars, w13_intact_after, str(_arena.crimson_arena_expanded),
			_arena._current_half_width, w13_expected_hw, _player.arena_half_width,
			w13_boss.arena_half_width, _arena.arena_grid.current_half_width,
			w13_enemy_fires, str(w13_has_left_wall), str(w13_has_right_wall), str(w13_idem_ok)
		]
	)
	# Reloading chapter room and restarting duel both reset crimson_arena_expanded back to false.
	CombatDirector.end_slowmo()
	_arena.load_chapter_room(14, false)
	var w13_room_reset_ok := not _arena.crimson_arena_expanded and is_equal_approx(_arena._current_half_width, _arena.current_room.half_width)
	_arena._start_duel(ChapterBoss.Kind.SWORDMASTER)
	var w13_r15_boss := _arena.enemy_container.get_child(0) as ChapterBoss
	w13_r15_boss.runtime.hp = w13_r15_boss.runtime.max_hp / 2
	w13_r15_boss.step_combat_tick(1.0 / 60.0)
	var w13_r15_hw: float = minf(CombatArena.CRIMSON_ARENA_MAX_HALF_WIDTH, _arena.current_room.half_width + CombatArena.CRIMSON_ARENA_EXPAND_PX)
	var w13_gates_synced := _arena.crimson_arena_expanded and _arena.left_gate != null and _arena.right_gate != null \
		and is_equal_approx(_arena.left_gate.position.x, -w13_r15_hw + 58.0) \
		and is_equal_approx(_arena.right_gate.position.x, w13_r15_hw - 58.0)
	_arena._start_duel(ChapterBoss.Kind.SWORDMASTER)
	var w13_duel_reset_ok := not _arena.crimson_arena_expanded and is_equal_approx(_arena._current_half_width, _arena.current_room.half_width)
	CombatDirector.end_slowmo()
	_assert(
		w13_room_reset_ok and w13_gates_synced and w13_duel_reset_ok,
		"W13-3 room/duel reload resets expansion and syncs room gates: roomReset=%s gatesSynced=%s duelReset=%s hw=%.1f" % [
			str(w13_room_reset_ok), str(w13_gates_synced), str(w13_duel_reset_ok), _arena._current_half_width
		]
	)
	# Training mode (training_active == true) must NOT expand arena or shatter pillars on phase 2.
	var w13_tr_started: bool = _arena.start_training_boss(int(ChapterBoss.Kind.SWORDMASTER), int(ChapterBoss.Move.CUT))
	var w13_tr_hw: float = _arena._current_half_width
	var w13_tr_boss: ChapterBoss = _arena._training_boss
	var w13_tr_pillars_before: int = 0
	for w13_tp: Node in _arena.prop_container.get_children():
		if w13_tp is BreakableProp and (w13_tp as BreakableProp).prop_kind == BreakableProp.PropKind.LANTERN_PILLAR and not (w13_tp as BreakableProp).broken:
			w13_tr_pillars_before += 1
	if w13_tr_boss != null:
		w13_tr_boss.runtime.hp = w13_tr_boss.runtime.max_hp / 2
		w13_tr_boss.step_combat_tick(1.0 / 60.0)
	var w13_tr_pillars_after: int = 0
	for w13_tp2: Node in _arena.prop_container.get_children():
		if w13_tp2 is BreakableProp and (w13_tp2 as BreakableProp).prop_kind == BreakableProp.PropKind.LANTERN_PILLAR and not (w13_tp2 as BreakableProp).broken:
			w13_tr_pillars_after += 1
	_assert(
		w13_tr_started and _arena.training_active and w13_tr_boss != null and w13_tr_boss.phase == 2
		and not _arena.crimson_arena_expanded and is_equal_approx(_arena._current_half_width, w13_tr_hw)
		and w13_tr_pillars_before >= 2 and w13_tr_pillars_after == w13_tr_pillars_before
		and _arena.hazard_container.get_child_count() == 0,
		"W13-3 training mode suppresses arena expansion and pillar shatter on P2: started=%s expanded=%s hw=%.1f/%.1f pillars=%d->%d hazards=%d" % [
			str(w13_tr_started), str(_arena.crimson_arena_expanded), _arena._current_half_width, w13_tr_hw,
			w13_tr_pillars_before, w13_tr_pillars_after, _arena.hazard_container.get_child_count()
		]
	)
	_arena.stop_training()
	CombatDirector.end_slowmo()

	print("=== SUMMARY: %d passed, %d failures ===" % [_pass_count, _failures.size()])
	get_tree().quit(0 if _failures.is_empty() else 1)
