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
	SettingsManager.reset_for_tests()
	CustomComboManager.reset_for_tests()
	InkGallery.reset_for_tests()
	ChallengeLedger.reset_for_tests()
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
	_check(menu.page == Page.FINISH and menu.cleared == 3 and menu.kills == 13, "All three waves completed (13 enemies)")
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
	await _test_boss_rush(arena)
	await _test_ink_scroll(arena)
	await _test_settings_system(arena)
	await _test_skill_tree_and_presets(arena)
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
				_check(actor.runtime.hp == 41, "Strengthened sweep hits once across active frames (65 -> 41)")
				actor.runtime.invuln_frames = 0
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
				_check(boss.runtime.poise == 250 and boss.get_break_exec_threshold() == 0, "Swordmaster resists early execution (poise=250)")
				boss.apply_burn_tick(9999, 10)
				await _frames(4)
				_check(boss.phase == 2 and boss.runtime.hp == 780 and arena.room_locked, "Burn cannot skip blood moon phase (HP=780)")
				_check(arena.hazard_container.get_child_count() == 2 and boss.get_break_exec_threshold() == 15, "Phase change lights both flanks and enables 15-hit break burst")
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
				actor.runtime.invuln_frames = 1000 # Isolate the three-dive chain from HP depletion.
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
	_check(menu.page == Page.RESULT and menu.outcome == "胜利" and menu.options[0][0] == "重闯首章" and menu.options[1][1] == "boss_rush" and ProgressionManager.chapter1_cleared, "Chapter victory records clear and offers direct Chapter 1 Boss Rush entry")
	_key(KEY_ENTER)
	await _frames(35)
	_check(arena.chapter_room_index == 0 and menu.bosses == 0 and menu.kills == 0, "New run forgets checkpoint and scores")


func _test_boss_rush(arena: CombatArena) -> void:
	var actor := arena.player
	var menu := arena.session.menu
	var tree := get_tree()
	_key(KEY_ESCAPE)
	await _frames(1)
	_key(KEY_UP) # Pause wraps to last option: 返回主菜单
	_key(KEY_ENTER)
	await _frames(35)
	_check(menu.page == Page.TITLE and tree.paused, "Boss Rush setup returns to title")
	for _i in range(3):
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(2)
	_check(menu.page == Page.BOSS_RUSH and menu.options.size() == 5 and menu.options[0][1] == "boss_rush", "Title opens Boss Rush rematch menu with rush and three solo bosses")
	_key(KEY_ENTER)
	await _frames(35)
	var first := arena.enemy_container.get_child(0) as ChapterBoss
	var first_box := Vector2.ZERO
	if first != null:
		first_box = first.hurtbox.get_world_rect().size
	var player_box := actor.hurtbox.get_world_rect().size
	_check(arena.session.is_fighting() and arena.boss_rush_active and arena.boss_rush_queue.size() == 3 and first != null and first.kind == ChapterBoss.Kind.WARDEN, "Three-Saint Rush starts an independent Warden duel")
	_check(
		first != null and first.runtime.max_hp == 960 and first.runtime.max_poise == 185
		and first.get_visual_scale() >= 2.35 and first.get_visual_scale() <= 2.65
		and first.get_rendered_height_px() >= 92.0 and first.get_rendered_height_px() <= 104.0
		and first.sprite_folder_used == "res://assets/sprites/boss_warden"
		and absf(first_box.x - player_box.x) <= 10.0 and absf(first_box.y - player_box.y) <= 10.0,
		"Warden model matches player 1:1 stature (~97px) with matched hurtbox and Tier 1 stats (960/185)"
	)
	# Defeat Warden with 40 HP and one consumed Tea Elixir: next duel heals +35 and refills core items.
	ProgressionManager.consume_item_charge(&"item_tea_elixir")
	actor.runtime.hp = 40
	var lethal := HitEffectData.new()
	lethal.damage = 9999
	lethal.poise_damage = 500
	first.receive_hit(lethal, 1, &"flash_counter")
	await _frames(110)
	var second := arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.boss_rush_index == 1 and second != null and second.kind == ChapterBoss.Kind.KITE
		and second.runtime.max_hp == ChapterBoss.get_rush_hp(1, 1) and second.runtime.max_hp > 960
		and second.runtime.max_poise == ChapterBoss.get_rush_poise(1, 1) and second.runtime.max_poise > 185
		and second.sprite_folder_used == "res://assets/sprites/boss_kite"
		and menu.bosses == 1 and actor.runtime.hp == 75 and ProgressionManager.get_item_charges(&"item_tea_elixir") == 3
		and ProgressionManager.is_ultimate_unlocked(ProgressionManager.get_ultimate_for_boss(int(ChapterBoss.Kind.WARDEN))),
		"Rush linearly escalates to 1:1 Kite (1426/247), heals +35, refills items, and unlocks Warden's reward"
	)
	# Defeat Kite as well; Swordmaster checkpoint must snapshot 2 defeated bosses and 75 HP.
	actor.runtime.hp = 40
	if second != null:
		second.receive_hit(lethal, 1, &"flash_counter")
	await _frames(110)
	var third := arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.boss_rush_index == 2 and third != null and third.kind == ChapterBoss.Kind.SWORDMASTER
		and menu.bosses == 2 and actor.runtime.hp == 75 and third.runtime.max_hp == 2028 and third.runtime.max_poise == 325
		and third.sprite_folder_used == "res://assets/sprites/boss_swordmaster"
		and third.get_visual_scale() >= 2.35 and third.get_visual_scale() <= 2.65
		and third.get_rendered_height_px() >= 92.0 and third.get_rendered_height_px() <= 104.0,
		"Rush linearly peaks at 1:1 Swordmaster (2028/325, ~97px), 2 bosses cleared, and carried HP"
	)
	# Die to Swordmaster; retry must restore the current-boss checkpoint, not restart from Warden.
	actor.runtime.invuln_frames = 0
	actor.runtime.hp = 30
	actor.receive_hit(lethal, -1)
	await _frames(95)
	_check(menu.page == Page.RESULT and menu.outcome == "败北" and menu.options[0][0] == "重试当前首领", "Rush defeat offers current-boss checkpoint retry")
	_key(KEY_ENTER)
	await _frames(35)
	third = arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.session.is_fighting() and arena.boss_rush_index == 2 and third != null and third.kind == ChapterBoss.Kind.SWORDMASTER
		and menu.bosses == 2 and menu.kills == 2 and actor.runtime.hp == 75,
		"Retry restores Swordmaster checkpoint, cumulative record, and HP without replaying earlier bosses"
	)
	# Finish Swordmaster (two phases), verify victory, then fresh-run reset.
	actor.runtime.invuln_frames = 1000
	third.receive_hit(lethal, 1, &"flash_counter")
	await _frames(40)
	var phase_two := third.phase == 2 and third.state != EnemyController.State.DEAD
	third.receive_hit(lethal, 1, &"flash_counter")
	await _frames(150)
	_check(phase_two and menu.page == Page.RESULT and menu.outcome == "胜利" and menu.options[0][0] == "重开三圣" and menu.bosses == 3, "Clearing all three boosted bosses yields Rush victory and fresh-run option")
	_check(
		menu.ink_doc != null and menu.ink_doc.victory and menu.ink_doc.tally.kills == 3
		and menu.ink_doc.tally.boss_kills == 3 and menu.ink_doc.no_damage()
		and not menu.ink_doc.motifs.is_empty(),
		"Three-Saint victory seals one archive scroll; failed-branch damage is rolled back by the boss checkpoint"
	)
	_key(KEY_ENTER)
	await _frames(35)
	first = arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.session.is_fighting() and arena.boss_rush_index == 0 and first != null and first.kind == ChapterBoss.Kind.WARDEN
		and menu.bosses == 0 and menu.kills == 0 and actor.runtime.hp == 100,
		"Replaying Three-Saint Rush resets bosses, stats, and HP"
	)
	# Solo rematch: select Kite directly and clear it without touching the other two bosses.
	arena.session._change(Page.BATTLE, 12)
	await _frames(35)
	var solo := arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.session.is_fighting() and arena.session.wave == 12 and arena.boss_rush_active
		and arena.boss_rush_queue.size() == 1 and solo != null and solo.kind == ChapterBoss.Kind.KITE
		and solo.runtime.max_hp == 1240,
		"Solo rematch launches only 1:1 Kite (1240 HP) with a one-boss queue"
	)
	actor.runtime.invuln_frames = 1000
	if solo != null:
		solo.receive_hit(lethal, 1, &"flash_counter")
	await _frames(150)
	_check(menu.page == Page.RESULT and menu.outcome == "胜利" and menu.options[0][0] == "再战此圣" and menu.bosses == 1, "Solo boss victory settles immediately with rematch-this-boss option")
	ProgressionManager.reset_for_tests()


func _test_ink_scroll(arena: CombatArena) -> void:
	var actor := arena.player
	var menu := arena.session.menu
	arena.session._change(Page.BATTLE, 1)
	await _frames(35)
	var dummy := arena.enemy_container.get_child(0) as EnemyController
	dummy.global_position = actor.global_position + Vector2(62.0, 0.0)
	dummy.reset_physics_interpolation()
	await _frames(3)
	actor.inject_test_input(&"attack_light")
	await _frames(20)
	var live_tally := arena.session._ink.get_tally()
	_check(arena.session.is_fighting() and live_tally.total_hits() >= 1, "Live player hit feeds the ink recorder")
	CombatDirector.perfect_dodge_triggered.emit(actor, dummy)
	CombatDirector.blade_clashed.emit(actor, dummy, actor.global_position)
	CombatDirector.projectile_deflected.emit(actor, dummy, actor.global_position)
	CombatDirector.poise_broken.emit(dummy, dummy.global_position)
	CombatDirector.player_damaged.emit(actor, 12)
	await _frames(2)
	_key(KEY_ESCAPE)
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_ENTER)
	await _frames(35)
	var practice_doc := menu.ink_doc
	_check(
		menu.page == Page.RESULT and menu.outcome == "演武录" and practice_doc != null
		and practice_doc.outcome == "演武录" and not practice_doc.victory and practice_doc.gallery_key.is_empty()
		and practice_doc.tally.perfect_dodges == 1 and practice_doc.tally.blade_clashes == 1
		and practice_doc.tally.projectile_deflects == 1 and practice_doc.tally.damage_taken == 12
		and practice_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.STAIN),
		"Ending practice seals one non-archived ink scroll with moon, plum, feather and a damage stain"
	)
	_check(menu.scroll_preview.visible and menu.scroll_preview.model == practice_doc and practice_doc.gallery_rank == 0, "Result mounts the sealed scroll preview without archiving a practice roll")
	_key(KEY_P)
	await _frames(4)
	_check(menu.ink_note.contains("导出未完成") and menu.ink_note.contains("headless"), "Headless export refuses cleanly with a visible reason")

	arena.session._change(Page.BATTLE, 11)
	await _frames(35)
	var boss := arena.enemy_container.get_child(0) as ChapterBoss
	var sample_hit := HitEffectData.new()
	for move_id: StringName in [&"ground_x1", &"ground_heavy_y", &"ground_launcher_xy", &"air_x2", &"flash_counter", &"ult_ronin_flash"]:
		CombatDirector.hit_resolved.emit(actor, boss, sample_hit, move_id)
	CombatDirector.combo_changed.emit(16, "test")
	CombatDirector.perfect_dodge_triggered.emit(actor, boss)
	CombatDirector.perfect_dodge_triggered.emit(actor, boss)
	CombatDirector.blade_clashed.emit(actor, boss, actor.global_position)
	CombatDirector.poise_broken.emit(boss, boss.global_position)
	CombatDirector.elite_executed.emit(boss, boss.global_position, 1, true)
	await _frames(2)
	actor.runtime.invuln_frames = 1000
	var lethal := HitEffectData.new()
	lethal.damage = 9999
	lethal.poise_damage = 500
	boss.receive_hit(lethal, 1, &"flash_counter")
	await _frames(155)
	var victory_doc := menu.ink_doc
	_check(
		menu.page == Page.RESULT and menu.outcome == "胜利" and victory_doc != null and victory_doc.victory
		and victory_doc.gallery_key == "boss_0" and victory_doc.score >= 70 and victory_doc.gallery_rank == 1
		and victory_doc.tally.distinct_hit_families() == 6 and victory_doc.tally.max_combo == 16
		and victory_doc.tally.executions == 1 and victory_doc.tally.damage_taken == 0
		and victory_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.PLUM)
		and victory_doc.motifs.any(func(m: InkMotif) -> bool: return m.kind == InkMotif.Kind.SEAL and m.label == "无伤"),
		"Varied no-damage Warden win seals a high-grade scroll, archives it first, and stamps 无伤"
	)
	_check(InkGallery.entries("boss_0").size() == 1 and String(InkGallery.entries("boss_0")[0].get("doc_id", "")) == victory_doc.doc_id, "Winning boss scroll is archived in the boss_0 bucket")
	InkGallery.reset_for_tests()


func _click_pos(pos: Vector2) -> void:
	var click := InputEventMouseButton.new()
	click.position = pos
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	get_tree().root.push_input(click, true)
	click.pressed = false
	get_tree().root.push_input(click, true)


func _action_has_key(action: StringName, code: Key) -> bool:
	if not InputMap.has_action(action):
		return false
	for ev: InputEvent in InputMap.action_get_events(action):
		if ev is InputEventKey:
			var kev := ev as InputEventKey
			if kev.keycode == code or kev.physical_keycode == code:
				return true
	return false


func _test_settings_system(arena: CombatArena) -> void:
	var tree := get_tree()
	var menu := arena.session.menu
	SettingsManager.reset_for_tests()
	SettingsManager.apply_all(arena)

	# 1. Dedicated Master / BGM / SFX buses + live volume dB & mute sync
	var master_idx := AudioServer.get_bus_index("Master")
	var bgm_idx := AudioServer.get_bus_index("BGM")
	var sfx_idx := AudioServer.get_bus_index("SFX")
	_check(master_idx >= 0 and bgm_idx >= 0 and sfx_idx >= 0, "AudioServer registers Master, BGM, and SFX buses in headless and runtime")
	SettingsManager.set_master_volume(0.5, arena.bgm_player)
	SettingsManager.set_bgm_volume(0.4, arena.bgm_player)
	SettingsManager.set_sfx_volume(0.3, arena.bgm_player)
	_check(
		absf(AudioServer.get_bus_volume_db(master_idx) - linear_to_db(0.5)) < 0.15
		and absf(AudioServer.get_bus_volume_db(bgm_idx) - linear_to_db(0.4)) < 0.15
		and absf(AudioServer.get_bus_volume_db(sfx_idx) - linear_to_db(0.3)) < 0.15,
		"Master, BGM, and SFX volume changes update AudioServer bus dB accurately"
	)
	SettingsManager.set_bgm_muted(true, arena.bgm_player)
	_check(AudioServer.is_bus_mute(bgm_idx) and arena.bgm_player.is_muted, "BGM mute updates BGM bus mute flag and syncs BgmPlayer")
	SettingsManager.set_sfx_volume(0.0, arena.bgm_player)
	_check(AudioServer.is_bus_mute(sfx_idx), "Setting SFX volume to 0 mutes the SFX bus")
	SettingsManager.set_bgm_muted(false, arena.bgm_player)
	_check(not AudioServer.is_bus_mute(bgm_idx) and not arena.bgm_player.is_muted, "Unmuting BGM restores BGM bus and BgmPlayer")
	SettingsManager.reset_defaults(arena)

	# 2. Title (index 8, after 临帖 at 4, Atlas at 5) and Pause (index 4) entry, 3 tabs, keyboard & mouse controls, clean return
	arena.session._change(Page.TITLE)
	await _frames(35)
	_check(menu.page == Page.TITLE and menu.options.size() == 10 and menu.options[4][1] == "trial_select" and menu.options[5][1] == "map_select" and menu.options[7][1] == "workshop" and menu.options[8][1] == "settings" and menu.options[9][1] == "quit", "Title places 临帖 at index 4, Atlas at index 5, Workshop at 7, Settings at 8 and Quit at 9")
	for _i in range(8):
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(2)
	_check(menu.page == Page.SETTINGS and menu.settings_tab == 0, "Title index 8 opens Page.SETTINGS on Audio tab")
	_key(KEY_LEFT)
	_check(is_equal_approx(SettingsManager.master_volume, 0.9) and absf(AudioServer.get_bus_volume_db(master_idx) - linear_to_db(0.9)) < 0.15, "Keyboard Left adjusts Master volume and AudioServer bus live")
	var sfx_minus: Rect2 = menu._settings_slider_rects(2)["minus"]
	_click_pos(menu._origin() + sfx_minus.get_center())
	await _frames(1)
	_check(is_equal_approx(SettingsManager.sfx_volume, 0.8), "Mouse click on SFX slider minus adjusts SFX volume")
	_key(KEY_TAB)
	_check(menu.settings_tab == 1, "Tab switches Settings to Display & Feedback tab")
	for _i in range(4):
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(SettingsManager.show_fps, "Display tab toggles FPS indicator")
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	_check(SettingsManager.show_combo_guide_default, "Display tab toggles default combo guide flag")
	_click_pos(menu._origin() + menu._settings_tab_rect(2).get_center())
	await _frames(1)
	_check(menu.settings_tab == 2, "Mouse click switches Settings to Combat Feel & Keybinds tab")
	_key(KEY_RIGHT)
	_check(SettingsManager.input_buffer_frames == 14 and arena.player.input_buffer.default_ttl_frames == 14, "Input buffer row updates player.input_buffer.default_ttl_frames live")
	_key(KEY_ESCAPE)
	_check(menu.page == Page.TITLE and menu.selected == 8, "Esc returns from Settings to Title at index 8")

	# Start practice to verify default battle flags and Pause (index 4) entry
	arena.session._change(Page.BATTLE, 1)
	await _frames(35)
	_check(arena.session.is_fighting() and CombatDirector.show_combo_guide and arena.player.input_buffer.default_ttl_frames == 14, "Entering battle applies default combo guide and configured input buffer")
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(
		menu.page == Page.PAUSE and menu.options[3][1] == "retry"
		and menu.options[4][1] == "settings" and menu.options[5][1] == "record" and menu.options[6][1] == "title",
		"Pause places Settings at index 4 without disturbing retry, record, or title navigation"
	)
	for _i in range(4):
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(2)
	_check(menu.page == Page.SETTINGS and tree.paused, "Pause index 4 opens Settings while keeping simulation paused")

	# 3. Live key rebinding, forbidden key rejection, conflict-swap, live cycle_item key, and R reset
	_key(KEY_TAB)
	_key(KEY_TAB)
	_check(menu.settings_tab == 2, "Tab cycles to Combat Feel & Keybinds from Pause Settings")
	for _i in range(6):
		_key(KEY_DOWN) # Row 6 = attack_light (3 feel rows + index 3)
	_key(KEY_ENTER)
	_check(menu.settings_capturing_action == &"attack_light", "Enter on keybind row enters live key capture mode")
	_key(KEY_U)
	var light_events := InputMap.action_get_events(&"attack_light")
	var kept_mouse := light_events.any(func(ev: InputEvent) -> bool: return ev is InputEventMouseButton)
	var kept_joy := light_events.any(func(ev: InputEvent) -> bool: return ev is InputEventJoypadButton)
	_check(
		menu.settings_capturing_action == &""
		and SettingsManager.get_bound_key(&"attack_light") == KEY_U
		and SettingsManager.get_action_key_label(&"attack_light") == "U"
		and _action_has_key(&"attack_light", KEY_U) and not _action_has_key(&"attack_light", KEY_J)
		and kept_mouse and kept_joy and _action_has_key(&"dash", KEY_SHIFT),
		"Rebinding attack_light to KEY_U updates SettingsManager, keycap label, and InputMap while preserving mouse/joypad and dash Shift"
	)
	_key(KEY_DOWN) # Row 7 = attack_heavy
	_key(KEY_ENTER)
	_key(KEY_F1) # Forbidden system key must be rejected
	_check(menu.settings_capturing_action == &"attack_heavy" and SettingsManager.get_bound_key(&"attack_heavy") == KEY_K, "Forbidden key F1 is rejected during keybind capture")
	_key(KEY_U) # Conflict-swap with attack_light!
	_check(
		menu.settings_capturing_action == &""
		and SettingsManager.get_bound_key(&"attack_heavy") == KEY_U
		and SettingsManager.get_bound_key(&"attack_light") == KEY_K
		and SettingsManager.get_action_key_label(&"attack_heavy") == "U"
		and SettingsManager.get_action_key_label(&"attack_light") == "K"
		and _action_has_key(&"attack_heavy", KEY_U) and _action_has_key(&"attack_light", KEY_K),
		"Conflict-swap rebinding attack_heavy to KEY_U swaps attack_light back to KEY_K in SettingsManager and InputMap"
	)
	for _i in range(4):
		_key(KEY_DOWN) # Row 11 = cycle_item
	_key(KEY_ENTER)
	_key(KEY_E)
	_check(SettingsManager.get_bound_key(&"cycle_item") == KEY_E and SettingsManager.get_action_key_label(&"cycle_item") == "E", "Rebinding cycle_item to KEY_E updates keycap and binding")
	_key(KEY_ESCAPE)
	_check(menu.page == Page.PAUSE and menu.selected == 4, "Esc returns from Settings to Pause at index 4")
	_key(KEY_ESCAPE)
	await _frames(2)
	var before_cycle := ProgressionManager.equipped_item_id
	_key(KEY_E)
	_check(arena.session.is_fighting() and ProgressionManager.equipped_item_id != before_cycle, "Rebound cycle_item key (E) cycles stocked items in live combat")
	_key(KEY_ESCAPE)
	for _i in range(4):
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	_key(KEY_R)
	_check(
		is_equal_approx(SettingsManager.master_volume, 1.0)
		and not SettingsManager.show_fps and not SettingsManager.show_combo_guide_default
		and SettingsManager.input_buffer_frames == 10 and is_equal_approx(SettingsManager.hitstop_scale, 1.0)
		and SettingsManager.get_action_key_label(&"attack_light") == "J"
		and SettingsManager.get_action_key_label(&"attack_heavy") == "K"
		and SettingsManager.get_action_key_label(&"dash") == "L"
		and SettingsManager.get_action_key_label(&"cycle_item") == "Q"
		and SettingsManager.get_action_key_label(&"skill_i") == "I"
		and SettingsManager.get_action_key_label(&"skill_o") == "O"
		and _action_has_key(&"attack_light", KEY_J) and _action_has_key(&"attack_heavy", KEY_K),
		"R reset in Settings restores all default audio, display, combat feel, and keybind settings"
	)

	# 4. JSON serialize_to_dict / deserialize_from_dict round-trip fidelity
	SettingsManager.set_master_volume(0.7, arena.bgm_player)
	SettingsManager.set_bgm_volume(0.5, arena.bgm_player)
	SettingsManager.set_sfx_volume(0.6, arena.bgm_player)
	SettingsManager.set_bgm_muted(true, arena.bgm_player)
	SettingsManager.set_display_mode(2)
	SettingsManager.set_vsync_enabled(false)
	SettingsManager.set_shake_scale(0.5)
	SettingsManager.set_flash_scale(0.35)
	SettingsManager.set_show_fps(true)
	SettingsManager.set_show_combo_guide_default(true)
	SettingsManager.set_show_hitboxes_default(true)
	SettingsManager.set_input_buffer_frames(6, arena)
	SettingsManager.set_hitstop_scale(0.6)
	SettingsManager.set_rumble_enabled(false)
	SettingsManager.rebind_action(&"attack_light", KEY_U)
	SettingsManager.rebind_action(&"attack_heavy", KEY_Y)
	SettingsManager.rebind_action(&"cycle_item", KEY_E)
	var json_str := JSON.stringify(SettingsManager.serialize_to_dict())
	SettingsManager.reset_for_tests()
	var parsed_var: Variant = JSON.parse_string(json_str)
	_check(parsed_var is Dictionary, "Settings JSON stringifies and parses back into a Dictionary")
	if parsed_var is Dictionary:
		SettingsManager.deserialize_from_dict(parsed_var as Dictionary)
	_check(
		is_equal_approx(SettingsManager.master_volume, 0.7)
		and is_equal_approx(SettingsManager.bgm_volume, 0.5)
		and is_equal_approx(SettingsManager.sfx_volume, 0.6)
		and SettingsManager.bgm_muted
		and SettingsManager.display_mode == 2
		and not SettingsManager.vsync_enabled
		and is_equal_approx(SettingsManager.shake_scale, 0.5)
		and is_equal_approx(SettingsManager.flash_scale, 0.35)
		and SettingsManager.show_fps
		and SettingsManager.show_combo_guide_default
		and SettingsManager.show_hitboxes_default
		and SettingsManager.input_buffer_frames == 6
		and is_equal_approx(SettingsManager.hitstop_scale, 0.6)
		and not SettingsManager.rumble_enabled
		and SettingsManager.get_bound_key(&"attack_light") == KEY_U
		and SettingsManager.get_bound_key(&"attack_heavy") == KEY_Y
		and SettingsManager.get_bound_key(&"cycle_item") == KEY_E,
		"JSON serialize/deserialize round-trip preserves all settings and custom keybinds accurately"
	)

	# 5. Hitstop scaling and live input_buffer.default_ttl_frames transitions (6 / 10 / 14)
	SettingsManager.set_hitstop_scale(0.0)
	var hs_0 := SettingsManager.scale_hitstop(6)
	SettingsManager.set_hitstop_scale(0.6)
	var hs_60 := SettingsManager.scale_hitstop(6)
	SettingsManager.set_hitstop_scale(1.0)
	var hs_100 := SettingsManager.scale_hitstop(6)
	_check(hs_0 == 0 and hs_60 == 4 and hs_100 == 6, "SettingsManager.scale_hitstop scales 6f to 0 (0%), 4 (60%), and 6 (100%)")
	SettingsManager.set_input_buffer_frames(6, arena)
	var ttl_6 := arena.player.input_buffer.default_ttl_frames
	SettingsManager.set_input_buffer_frames(10, arena)
	var ttl_10 := arena.player.input_buffer.default_ttl_frames
	SettingsManager.set_input_buffer_frames(14, arena)
	var ttl_14 := arena.player.input_buffer.default_ttl_frames
	_check(ttl_6 == 6 and ttl_10 == 10 and ttl_14 == 14, "Input buffer presets update player.input_buffer.default_ttl_frames live across 6, 10, and 14")

	SettingsManager.reset_for_tests()
	SettingsManager.apply_all(arena)


func _test_skill_tree_and_presets(arena: CombatArena) -> void:
	var menu := arena.session.menu
	ProgressionManager.reset_for_tests()

	# 1. 4x4 16-node tree metadata, total point budget (25 >= 24), and clean defaults
	var total_cost := 0
	var branch_counts_ok := true
	for bid: StringName in ProgressionManager.BRANCH_ORDER:
		var nodes: Array = ProgressionManager.BRANCH_NODES[bid]
		if nodes.size() != 4:
			branch_counts_ok = false
		for nid: StringName in nodes:
			total_cost += int(ProgressionManager.TREE_NODES[nid].get("cost", 0))
	_check(
		ProgressionManager.TREE_NODES.size() == 16
		and ProgressionManager.KEYSTONE_NODES.size() == 4
		and branch_counts_ok and total_cost == 24
		and ProgressionManager.MAX_LEVEL == 20
		and ProgressionManager.XP_THRESHOLDS[1] == 80 and ProgressionManager.XP_THRESHOLDS[2] == 100
		and ProgressionManager.free_keystones.is_empty()
		and ProgressionManager.get_active_keystones().is_empty()
		and ProgressionManager.active_preset_id == &"custom",
		"4x4 Skill Tree defines 16 nodes (4 keystones, 24 total pts), MAX_LEVEL=20, and clean empty keystone defaults"
	)

	# Full level cap (19 pts) + 3 first-kill boss bonuses (+6 pts) = 25 pts >= 24 tree cost
	ProgressionManager.grant_xp(100000)
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.WARDEN)
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.KITE)
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.SWORDMASTER)
	var pts_after_bosses := ProgressionManager.skill_points
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.WARDEN) # Repeat kill grants no extra points
	_check(
		ProgressionManager.level == 20 and pts_after_bosses == 25 and ProgressionManager.skill_points == 25,
		"Lv.20 (19 pts) + 3 unique bosses (+2 pts each) yields 25 skill points (>= 24 full-tree cost)"
	)

	# 2. Tier 4 prerequisite gating, 2pt cost, Chapter 1 vs Free Play keystone visibility, and respec
	ProgressionManager.reset_for_tests()
	ProgressionManager.enforce_skill_tree = true
	ProgressionManager.grant_xp(600) # 80+100+120+140+160 => Lv.6, 5 pts
	var blocked_t4_no_parent := not ProgressionManager.unlock_node(&"node_flurry_4")
	var learned_t123 := (
		ProgressionManager.unlock_node(&"node_flurry_1")
		and ProgressionManager.unlock_node(&"node_flurry_2")
		and ProgressionManager.unlock_node(&"node_flurry_3")
	)
	var blocked_t4_cost := not ProgressionManager.unlock_node(&"node_flurry_4") # 1 pt left, needs 2
	ProgressionManager.grant_xp(180) # Lv.7 => 2 pts available
	var learned_t4 := ProgressionManager.unlock_node(&"node_flurry_4")
	var chapter_ks_on := ProgressionManager.has_keystone(&"node_flurry_4") and ProgressionManager.get_active_keystones() == [&"node_flurry_4"]
	var refunded := ProgressionManager.respec_tree()
	_check(
		blocked_t4_no_parent and learned_t123 and blocked_t4_cost and learned_t4
		and ProgressionManager.skill_points == 6 and chapter_ks_on and refunded == 6
		and not ProgressionManager.has_keystone(&"node_flurry_4")
		and ProgressionManager.get_unlocked_node_count() == 0,
		"Tier 4 keystone requires Tier 3 parent and 2 points in Chapter 1, activates has_keystone, and refunds cleanly on respec"
	)

	# Free Play toggle_free_keystone isolated from Chapter 1 enforce_skill_tree
	ProgressionManager.reset_for_tests()
	var bad_toggle := ProgressionManager.toggle_free_keystone(&"node_flurry_1")
	var free_on := ProgressionManager.toggle_free_keystone(&"node_shadow_4")
	var free_visible := ProgressionManager.has_keystone(&"node_shadow_4")
	ProgressionManager.enforce_skill_tree = true
	var hidden_in_chapter := not ProgressionManager.has_keystone(&"node_shadow_4")
	ProgressionManager.enforce_skill_tree = false
	var free_off := not ProgressionManager.toggle_free_keystone(&"node_shadow_4")
	_check(
		not bad_toggle and free_on and free_visible and hidden_in_chapter and free_off and ProgressionManager.get_active_keystones().is_empty(),
		"Free Play keystone toggles validate keystone IDs and stay isolated when enforce_skill_tree is enabled"
	)

	# 3. All 3 Quick Build Presets apply cleanly in both Free Play and Chapter 1 modes
	ProgressionManager.reset_for_tests()
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.WARDEN)
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.KITE)
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.SWORDMASTER)
	var free_presets_ok := true
	for pid: StringName in ProgressionManager.PRESET_ORDER:
		var pmeta: Dictionary = ProgressionManager.BUILD_PRESETS[pid]
		var res := ProgressionManager.apply_build_preset(pid)
		var expected_ks: Array = pmeta["free_keystones"]
		var active_ks := ProgressionManager.get_active_keystones()
		if StringName(res.get("preset_id", &"")) != pid or ProgressionManager.active_preset_id != pid:
			free_presets_ok = false
		if active_ks.size() != expected_ks.size():
			free_presets_ok = false
		for ek: StringName in expected_ks:
			if not ProgressionManager.has_keystone(ek):
				free_presets_ok = false
		if ProgressionManager.equipped_item_id != pmeta["preferred_item"] or ProgressionManager.equipped_ultimate_id != pmeta["preferred_ult"]:
			free_presets_ok = false
	_check(free_presets_ok, "All 3 Build Presets apply dual free keystones, preferred item, and unlocked preferred ultimate in Free Play")

	ProgressionManager.reset_for_tests()
	ProgressionManager.enforce_skill_tree = true
	ProgressionManager.grant_xp(100000) # 19 pts (>= 12 required for any 2-branch preset)
	var chapter_presets_ok := true
	for pid: StringName in ProgressionManager.PRESET_ORDER:
		var pmeta: Dictionary = ProgressionManager.BUILD_PRESETS[pid]
		var res := ProgressionManager.apply_build_preset(pid)
		var expected_nodes: Array = pmeta["nodes"]
		if StringName(res.get("preset_id", &"")) != pid or int(res.get("unlocked_count", 0)) != expected_nodes.size():
			chapter_presets_ok = false
		if ProgressionManager.skill_points != 7: # 19 - 12 = 7
			chapter_presets_ok = false
		for ek: StringName in pmeta["free_keystones"]:
			if not ProgressionManager.has_keystone(ek):
				chapter_presets_ok = false
	# Partial points (6 pts): completes primary branch Tier 1..4
	ProgressionManager.reset_for_tests()
	ProgressionManager.enforce_skill_tree = true
	ProgressionManager.grant_xp(780) # 80+100+120+140+160+180 => Lv.7, 6 pts
	ProgressionManager.apply_build_preset(&"preset_mountain_breaker")
	var partial_ok := (
		ProgressionManager.get_unlocked_node_count() == 4
		and ProgressionManager.skill_points == 0
		and ProgressionManager.has_keystone(&"node_breaker_4")
		and not ProgressionManager.has_keystone(&"node_flurry_4")
	)
	_check(chapter_presets_ok and partial_ok, "All 3 Build Presets respec and unlock ordered branch nodes in Chapter 1 (full 12pt and partial 6pt)")

	# 4. Checkpoint snapshot/restore and JSON serialize/deserialize persistence round-trip
	ProgressionManager.reset_for_tests()
	ProgressionManager.apply_build_preset(&"preset_sky_tempest")
	var snap := ProgressionManager.snapshot_for_checkpoint()
	var json_blob := JSON.stringify(ProgressionManager.serialize_to_dict())
	ProgressionManager.reset_for_tests()
	ProgressionManager.restore_from_checkpoint(snap)
	var snap_ok := ProgressionManager.active_preset_id == &"preset_sky_tempest" and ProgressionManager.has_keystone(&"node_aerial_4") and ProgressionManager.has_keystone(&"node_shadow_4")
	ProgressionManager.reset_for_tests()
	var parsed_var: Variant = JSON.parse_string(json_blob)
	if parsed_var is Dictionary:
		ProgressionManager.deserialize_from_dict(parsed_var as Dictionary)
	var json_ok := ProgressionManager.active_preset_id == &"preset_sky_tempest" and ProgressionManager.has_keystone(&"node_aerial_4") and ProgressionManager.has_keystone(&"node_shadow_4")
	_check(snap_ok and json_ok, "Checkpoint snapshot and JSON persistence round-trip preserve active_preset_id and free_keystones")

	# 5. Live Workshop Tab 0 UI: 4-col keyboard navigation, 1/2/3 preset hotkeys, and mouse clicks
	ProgressionManager.reset_for_tests()
	arena.session._change(Page.TITLE)
	await _frames(35)
	_key(KEY_C)
	await _frames(2)
	_check(menu.page == Page.WORKSHOP and menu.ws_tab == 0, "C key from Title opens Workshop Tab 0 for 4x4 Skill Tree UI check")
	_key(KEY_DOWN) # Row 1 (Flurry), Col 0
	_key(KEY_RIGHT)
	_key(KEY_RIGHT)
	_key(KEY_RIGHT) # Col 3 (Tier 4 Keystone)
	var nav_t4_ok := menu.ws_row == 1 and menu.ws_col == 3
	_key(KEY_ENTER) # Free Play toggle ON
	var key_t4_on := ProgressionManager.has_keystone(&"node_flurry_4")
	_key(KEY_RIGHT) # Wraps 3 -> 0
	var nav_wrap_ok := menu.ws_col == 0
	_key(KEY_2) # Apply Preset 2 via keyboard
	var key_p2_ok := ProgressionManager.active_preset_id == &"preset_mountain_breaker" and ProgressionManager.has_keystone(&"node_breaker_4") and ProgressionManager.has_keystone(&"node_flurry_4")
	_key(KEY_3) # Apply Preset 3 via keyboard
	var key_p3_ok := ProgressionManager.active_preset_id == &"preset_sky_tempest" and ProgressionManager.has_keystone(&"node_aerial_4") and ProgressionManager.has_keystone(&"node_shadow_4")
	_check(nav_t4_ok and key_t4_on and nav_wrap_ok and key_p2_ok and key_p3_ok, "Workshop Tab 0 keyboard navigates 4 tiers with wrap, toggles Free-Play Tier 4 keystone, and switches presets via 1/2/3")

	# Mouse click Preset 1 pill, Respec button, and Free-Play Shadow Tier 4 toggle
	_click_pos(menu._origin() + menu._ws_preset_rect(0).get_center())
	var click_p1_ok := ProgressionManager.active_preset_id == &"preset_shadow_flurry" and ProgressionManager.has_keystone(&"node_shadow_4")
	_click_pos(menu._origin() + menu._ws_respec_rect().get_center())
	var click_respec_ok := ProgressionManager.active_preset_id == &"custom" and ProgressionManager.get_active_keystones().is_empty()
	_click_pos(menu._origin() + menu._ws_tree_node_rect(3, 3).get_center())
	var click_t4_on := menu.ws_row == 4 and menu.ws_col == 3 and ProgressionManager.has_keystone(&"node_shadow_4")
	_click_pos(menu._origin() + menu._ws_tree_node_rect(3, 3).get_center())
	var click_t4_off := not ProgressionManager.has_keystone(&"node_shadow_4")
	_check(click_p1_ok and click_respec_ok and click_t4_on and click_t4_off, "Workshop Tab 0 mouse clicks apply Preset pill, Respec button, and toggle Tier 4 keystone card cleanly")

	# Chapter 1 mouse clicks learn Breaker Tier 1..4 sequentially and R refunds
	ProgressionManager.enforce_skill_tree = true
	ProgressionManager.grant_xp(780) # 6 pts
	for ti in range(4):
		_click_pos(menu._origin() + menu._ws_tree_node_rect(1, ti).get_center())
	var click_ch_t4 := ProgressionManager.is_node_unlocked(&"node_breaker_4") and ProgressionManager.has_keystone(&"node_breaker_4") and ProgressionManager.skill_points == 0
	_key(KEY_R)
	var key_r_refund := ProgressionManager.get_unlocked_node_count() == 0 and ProgressionManager.skill_points == 6
	_check(click_ch_t4 and key_r_refund, "Workshop Tab 0 clicks unlock Breaker Tier 1-4 in Chapter 1 and R key refunds all 6 points")

	_key(KEY_C)
	ProgressionManager.reset_for_tests()
