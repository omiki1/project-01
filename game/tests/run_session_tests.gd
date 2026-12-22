extends Node

## Run with --headless --fixed-fps 60 res://tests/SessionTestRunner.tscn.
const Page := ArenaMenu.Page
var checks := 0
var failures := 0


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if not condition:
		failures += 1
		push_error(label)


func _frames(count: int) -> void:
	for i in range(count):
		await get_tree().process_frame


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


func _pad(button: JoyButton) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	_tap(event)


func _run() -> void:
	# Survive the scene change to exercise the real startup path, including tree pause.
	var tree := get_tree()
	reparent(tree.root)
	# Windowed runs must also start with a clean loadout and leave user:// untouched.
	CustomComboManager.reset_for_tests()
	tree.change_scene_to_file(ProjectSettings.get_setting("application/run/main_scene"))
	await tree.scene_changed
	var arena := tree.current_scene as CombatArena
	if arena == null or arena.session == null:
		push_error("Main scene did not mount the session")
		tree.quit(1)
		return
	var menu := arena.session.menu
	var actor := arena.player
	var camera := arena.camera_rig
	_check(tree.paused and menu.page == Page.TITLE, "Title pauses the simulation")
	_key(KEY_TAB)
	_check(menu.page == Page.SCROLL, "Title opens scroll")
	_key(KEY_ESCAPE)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(menu.page == Page.MODES, "Select practice opponent")
	_key(KEY_ENTER)
	await _frames(35)
	_check(arena.session.is_fighting() and not tree.paused and arena.session.wave == 1, "Start practice")
	_key(KEY_ESCAPE)
	var frame := CombatDirector.physics_frame
	var elapsed := menu.elapsed
	await _frames(10)
	_check(menu.page == Page.PAUSE and frame == CombatDirector.physics_frame and elapsed == menu.elapsed, "Pause freezes clock and combat")
	_key(KEY_TAB)
	_pad(JOY_BUTTON_B)
	_check(menu.page == Page.PAUSE and tree.paused, "Scroll restores paused menu")
	_pad(JOY_BUTTON_A)
	await _frames(5)
	_check(arena.session.is_fighting() and actor.state == PlayerController.State.IDLE, "Confirm does not jump")
	_key(KEY_ESCAPE)
	var click := InputEventMouseButton.new()
	click.position = menu._origin() + menu._option_rect(0).get_center()
	click.button_index = MOUSE_BUTTON_LEFT
	# The headless window's physical size differs from the logical viewport.
	click.pressed = true
	tree.root.push_input(click, true)
	click.pressed = false
	tree.root.push_input(click, true)
	await _frames(5)
	_check(arena.session.is_fighting() and actor.state == PlayerController.State.IDLE, "Resume click does not attack")
	_key(KEY_TAB)
	_check(menu.page == Page.SCROLL and tree.paused, "Combat scroll pauses")
	_key(KEY_TAB)
	_check(arena.session.is_fighting() and not tree.paused, "Combat scroll returns directly")
	CombatDirector.hit_resolved.emit(actor, arena.enemy_container.get_child(0), HitEffectData.new(), &"ground_x4")
	await _frames(6)
	_check(camera.zoom.x > 1.04, "Finisher hit zooms in")
	await _frames(20)
	_check(camera.zoom == Vector2.ONE, "Nonlethal zoom recovers")
	CombatDirector.camera_impulse_requested.emit(0.7, 0.03, 0.0, Vector2(-20, 0))
	CombatDirector.camera_impulse_requested.emit(0.3, 0.01, 0.0, Vector2(4, 0))
	await _frames(2)
	_check(camera.offset.x < 0 and absf(camera.rotation_degrees) <= 1.2, "Strongest impact controls shake direction")
	await _frames(32)
	_check(camera.offset.length() < 0.01 and is_zero_approx(camera.rotation), "Shake settles without drift")
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_ENTER)
	await _frames(35)
	_check(menu.page == Page.RESULT and menu.outcome == "演武录", "End practice manually")
	_key(KEY_RIGHT)
	_check(menu.selected == 1, "Navigate result horizontally")
	_key(KEY_2)
	await _frames(35)
	var enemy := arena.enemy_container.get_child(0) as EnemyController
	enemy.global_position = actor.position + Vector2(62, 0)
	enemy.runtime.hp = 1
	actor.inject_test_input(&"attack_light")
	await _frames(22)
	_check(menu.page == Page.FINISH and camera.zoom.x > 1.4 and actor.controls_locked, "Last hit close-up")
	await _frames(25)
	_check(arena.session._sword.visible, "Grounded sword return")
	await _frames(95)
	_check(menu.page == Page.RESULT and tree.paused and menu.outcome == "胜利", "Victory result")
	_check(menu.kills == 1 and menu.best_combo == 1, "Count last hit exactly once")
	_key(KEY_R)
	await _frames(35)
	_check(not actor.controls_locked and camera.zoom == Vector2.ONE and menu.kills == 0 and Engine.time_scale == 1, "Retry resets cinematic and stats")
	var hit := HitEffectData.new()
	hit.damage = 1000
	hit.poise_damage = 200
	actor.receive_hit(hit, 1)
	await _frames(95)
	_check(menu.page == Page.RESULT and menu.outcome == "败北", "Defeat result")
	_key(KEY_ESCAPE)
	await _frames(35)
	_check(menu.page == Page.TITLE and tree.paused, "Return to main menu")
	_key(KEY_ENTER)
	await _frames(35)
	for stage in range(1, 4):
		_check(arena.session.is_fighting() and menu.cleared == stage - 1, "Gauntlet stage %s" % stage)
		for opponent in arena.enemy_container.get_children():
			opponent.receive_hit(hit, 1, &"flash_counter")
		await _frames(65 if stage < 3 else 4)
	_check(menu.page == Page.FINISH and menu.cleared == 3 and menu.kills == 7, "All three waves completed")
	_key(KEY_ENTER)
	await _frames(35)
	_check(menu.page == Page.RESULT and Engine.time_scale == 1.0, "Skip restores time")
	# Chapter 1 《月湖残亭》 title launch & ink-wipe room transition check
	_key(KEY_ESCAPE)
	await _frames(35)
	_check(menu.page == Page.TITLE, "Return to title for Chapter 1 check")
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(35)
	_check(arena.session.is_fighting() and arena.chapter_active and arena.chapter_room_index == 0 and menu.room_banner_title == "第 1 关 · 月湖残桥", "Start Chapter 1 Stage 1 from Title menu")
	actor.global_position = Vector2(arena.current_room.exit_x + 16.0, CombatArena.FLOOR_Y)
	await _frames(36)
	_check(arena.session.is_fighting() and arena.chapter_room_index == 1 and menu.room_banner_title == "第 2 关 · 临湖演武庭", "Ink-wipe transitions cleanly from Stage 1 into Stage 2")
	# 3-Tab Build Scroll (Skill Tree + Item Bag + Custom Combo) & Live Q Item Belt check
	ProgressionManager.reset_for_tests()
	ProgressionManager.grant_xp(100) # Lv.2 + 1 Skill Point
	_key(KEY_C)
	_check(menu.page == Page.WORKSHOP and menu.ws_tab == 0 and tree.paused, "C key opens Martial Skill Tree and pauses combat")
	var prev_item := ProgressionManager.equipped_item_id
	_key(KEY_I)
	_check(ProgressionManager.equipped_item_id != prev_item, "I key quick-cycles equipped item in Build Scroll")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(ProgressionManager.is_node_unlocked(&"node_flurry_1") and ProgressionManager.skill_points == 0, "Workshop Skill Tree learns Tier 1 node with Move Point")
	_key(KEY_TAB)
	_check(menu.ws_tab == 1, "Tab switches to Item Bag & Boss Relics tab")
	_key(KEY_TAB)
	_check(menu.ws_tab == 2, "Tab switches to Custom Combo Builder tab")
	_key(KEY_RIGHT)
	_check(CustomComboManager.preset_id != &"default", "Custom Combo tab cycles combat preset cleanly")
	_key(KEY_C)
	_check(arena.session.is_fighting() and not tree.paused, "C key closes Build Scroll directly back into combat")
	var combat_item_before := ProgressionManager.equipped_item_id
	_key(KEY_Q)
	_check(ProgressionManager.equipped_item_id != combat_item_before, "Q key quick-cycles stocked item belt during live combat")
	# Steady BGM persistence across pause + F6/F7 safe controls (N/M no longer hijack BGM near J/K!)
	_check(arena.bgm_player != null and arena.bgm_player.process_mode == Node.PROCESS_MODE_ALWAYS, "BgmPlayer keeps PROCESS_MODE_ALWAYS after open_frontend")
	var bgm_before := arena.bgm_player.current_track_id
	_key(KEY_N)
	_check(arena.bgm_player.current_track_id == bgm_before and not arena.bgm_player.manual_override, "N key near J/K never accidentally switches BGM")
	_key(KEY_F6)
	_check(arena.bgm_player.current_track_id != bgm_before and arena.bgm_player.manual_override, "F6 key cycles & locks live BGM track cleanly")
	_key(KEY_F7)
	var bgm_muted := arena.bgm_player.is_muted
	_key(KEY_F7)
	_check(bgm_muted and not arena.bgm_player.is_muted, "F7 key toggles live BGM mute and unmute")
	arena.bgm_player.clear_manual_override()
	CustomComboManager.reset_for_tests()
	ProgressionManager.reset_for_tests()
	await _test_chapter_duels(arena)
	print("Session checks: %d passed, %d failed" % [checks - failures, failures])
	tree.quit(1 if failures else 0)


func _test_chapter_duels(arena: CombatArena) -> void:
	var actor := arena.player
	var menu := arena.session.menu
	var lethal := HitEffectData.new()
	lethal.damage = 9999
	lethal.poise_damage = 500
	for room in [4, 9, 14]:
		arena.load_chapter_room(room, false)
		actor.position.x = -190
		actor.runtime.hp = 38
		await _frames(3)
		for wave in range(2):
			for enemy in arena.enemy_container.get_children():
				enemy.receive_hit(lethal, 1, &"flash_counter")
			await _frames(49 if wave == 0 else 96)
		var boss := arena.enemy_container.get_child(0) as ChapterBoss
		_check(boss != null and arena.room_locked and not arena.room_cleared, "Stage %d locks until its solo duel is won" % (room + 1))
		if boss == null:
			return
		_check(actor.runtime.hp == 65 and arena.combat_hud.boss == boss, "Duel restores low HP and binds boss HUD")
		match room:
			4:
				var kills := menu.kills
				await _frames(70)
				_check(boss.move == ChapterBoss.Move.SWEEP and boss.get_upcoming_attack_rect().size.y < 60, "Warden opens with jumpable sweep")
				_key(KEY_ESCAPE)
				var windup := boss._state_frame
				await _frames(12)
				_check(boss._state_frame == windup and menu.options[3][0] == "再战首领", "Pause freezes the warning and offers duel restart")
				_key(KEY_ESCAPE)
				await _frames(40)
				_check(actor.runtime.hp == 48, "Sweep hits once across active frames")
				actor.receive_hit(lethal, 1)
				await _frames(95)
				_check(menu.page == Page.RESULT and menu.options[0][0] == "再战首领", "Duel defeat offers checkpoint")
				_key(KEY_ENTER)
				await _frames(35)
				boss = arena.enemy_container.get_child(0) as ChapterBoss
				_check(boss != null and arena.room_locked and menu.kills == kills and actor.runtime.hp == 65, "Retry skips escorts, restores record and HP")
				await _frames(74)
				actor.inject_test_input(&"jump")
				await _frames(32)
				_check(actor.runtime.hp == 65, "Jump clears sweep")
			9:
				await _frames(65)
				var marked := boss.get_upcoming_attack_rect()
				_check(boss.is_air_chase_target() and marked.has_point(actor.position - Vector2(0, 40)), "Kite locks the landing and allows aerial chase")
				actor.position.x += 270
				await _frames(34)
				_check(boss.hitbox.active and boss.hitbox.get_world_rect().get_center().distance_to(marked.get_center()) < 2 and actor.runtime.hp == 65, "Dive lands on the warning after player escapes")
				for i in range(165):
					if arena.projectile_container.get_child_count() > 0:
						break
					await _frames(1)
				_check(arena.projectile_container.get_child_count() == 3, "Kite follows dive with three feather darts")
				if arena.projectile_container.get_child_count() == 3:
					var dart := arena.projectile_container.get_child(1) as Projectile
					_check(dart.kind == Projectile.Kind.FEATHER_DART and dart.deflect_by_player(actor), "Feather fan can be reflected")
			14:
				_check(boss.runtime.poise == 140 and boss.get_break_exec_threshold() == 0, "Swordmaster resists early execution")
				boss.apply_burn_tick(9999, 10)
				await _frames(4)
				_check(boss.phase == 2 and boss.runtime.hp == 380 and arena.room_locked, "Burn cannot skip blood moon phase")
				_check(arena.hazard_container.get_child_count() == 2 and boss.get_break_exec_threshold() == 10, "Phase change lights both flanks and enables execution")
				await _frames(66)
				_check(boss.move == ChapterBoss.Move.MOON and not boss.get_upcoming_attack_rect().has_point(Vector2(480, CombatArena.PLATFORM_Y)), "Blood moon spares the platforms")
				for i in range(50):
					if boss._state_frame >= boss.telegraph_frames - 4:
						break
					await _frames(1)
				actor.inject_test_input(&"dash", Vector2i.RIGHT)
				await _frames(3)
				_check(actor.state == PlayerController.State.PERFECT_DODGE_WINDOW, "Blood moon allows perfect dodge")
				_key(KEY_R)
				await _frames(35)
				boss = arena.enemy_container.get_child(0) as ChapterBoss
				_check(boss.phase == 1 and arena.hazard_container.get_child_count() == 0 and menu.bosses == 2, "Restart clears fire and phase state")
				boss.receive_hit(lethal, 1, &"flash_counter")
				await _frames(54)
				_check(boss.phase == 2 and boss.state != EnemyController.State.DEAD, "Direct overkill cannot skip phase two")
				var dives := 0
				var previous_id := -1
				for i in range(320):
					if boss.move == ChapterBoss.Move.DIVE and boss.hitbox.active and boss.hitbox.attack_instance_id != previous_id:
						previous_id = boss.hitbox.attack_instance_id
						dives += 1
						if dives == 3:
							break
					await _frames(1)
				_check(dives == 3, "Blood moon chains three distinct aerial attacks")
		boss.receive_hit(lethal, 1, &"flash_counter")
		await _frames(5)
		_check(arena.room_cleared and not arena.room_locked, "Stage %d unlocks on boss defeat" % (room + 1))
		var expected_ult := ProgressionManager.get_ultimate_for_boss(int(boss.kind))
		var expected_bitem := ProgressionManager.get_boss_item_for_boss(int(boss.kind))
		_check(ProgressionManager.is_ultimate_unlocked(expected_ult) and ProgressionManager.is_item_unlocked(expected_bitem), "Defeating %s unlocks both Boss Ultimate (%s) & Boss Relic (%s)" % [boss.get_archetype_label(), expected_ult, expected_bitem])
		if room != 14:
			_check(arena.session.is_fighting(), "Midboss never triggers chapter result")
			_check(arena.projectile_container.get_child_count() == 0, "No stray projectiles after unlocking")
	_check(menu.page == Page.FINISH and menu.bosses == 3, "Only swordmaster victory triggers final cinematic")
	_key(KEY_ENTER)
	await _frames(35)
	_check(menu.page == Page.RESULT and menu.outcome == "胜利" and menu.options[0][0] == "重闯首章", "Chapter victory offers a fresh run")
	_key(KEY_ENTER)
	await _frames(35)
	_check(arena.chapter_room_index == 0 and menu.bosses == 0 and menu.kills == 0, "New run forgets checkpoint and scores")
