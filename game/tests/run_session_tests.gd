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
	ProgressionManager.reset_for_tests()
	ArenaMapLibrary.reset_for_tests()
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
	# Wave 2 (C-02): number keys only switch waves on TITLE/MODES, so RESULT
	# KEY_2 must stay put; Esc back to TITLE, then KEY_2 relaunches wave 2.
	_key(KEY_2)
	await _frames(10)
	_check(menu.page == Page.RESULT and not arena.session.is_fighting(), "Result page number keys do not switch waves (C-02 regression)")
	_key(KEY_ESCAPE)
	await _frames(35)
	_check(menu.page == Page.TITLE and tree.paused, "Result Esc returns to title for wave relaunch")
	_key(KEY_2)
	await _frames(35)
	_check(arena.session.is_fighting() and arena.session.wave == 2, "Title KEY_2 relaunches wave 2 battle")
	_key(KEY_3)
	await _frames(10)
	_check(arena.session.is_fighting() and arena.session.wave == 2, "Battle page number keys do not switch waves (C-02 regression)")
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
	await _test_moon_edict(arena)
	await _test_ink_scroll(arena)
	await _test_ink_gallery(arena)
	await _test_settings_system(arena)
	await _test_skill_tree_and_presets(arena)
	await _test_wave12_session_additions(arena)
	await _test_chapter2_skeleton(arena)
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
				_check(arena.hazard_container.get_child_count() == 4 and arena.crimson_arena_expanded and boss.get_break_exec_threshold() == 15, "Phase change lights shattered pillars + expanded flanks and enables 15-hit break burst")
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
	_check(menu.page == Page.BOSS_RUSH and menu.options.size() == 7 and menu.options[0][1] == "boss_rush" and menu.options[1][1] == "boss_solo_0" and menu.options[2][1] == "boss_solo_1" and menu.options[3][1] == "boss_solo_2" and menu.options[4][1] == "moon_cycle" and menu.options[5][1] == "training_select" and menu.options[6][1] == "back", "Title opens Boss Rush rematch menu with rush, three solo bosses, moon cycle at 4, move-training at 5 and back last")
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
	await _frames(64)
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


func _test_moon_edict(arena: CombatArena) -> void:
	var actor := arena.player
	var menu := arena.session.menu
	_key(KEY_ESCAPE)
	await _frames(35)
	for _i in range(3):
		_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(2)
	_check(
		menu.page == Page.BOSS_RUSH and menu.options.size() == 7
		and menu.options[1][1] == "boss_solo_0" and menu.options[2][1] == "boss_solo_1" and menu.options[3][1] == "boss_solo_2"
		and menu.options[4][1] == "moon_cycle" and menu.options[5][1] == "training_select" and menu.options[6][1] == "back" and menu.options[6][0] == "返回",
		"Boss Rush menu keeps solo rows at 1-3, moon cycle at 4, move-training at 5 and back last"
	)
	for _i in range(4):
		_key(KEY_DOWN)
	await _frames(2)
	var moon_label_before: String = String(menu.options[4][0])
	_key(KEY_ENTER)
	await _frames(2)
	_check(
		menu.page == Page.BOSS_RUSH and not arena.session.is_fighting()
		and arena.session._moon_id == &"moon_daily"
		and String(menu.options[4][0]) != moon_label_before and String(menu.options[4][0]).contains("每日"),
		"Moon cycle row only rotates the edict label to the daily draw without entering battle"
	)
	_key(KEY_ENTER)
	await _frames(2)
	_key(KEY_ENTER)
	await _frames(2)
	_check(
		arena.session._moon_id == &"moon_bloodmoon" and String(menu.options[4][0]).contains("血月令"),
		"Moon cycle reaches the explicit Blood Moon edict"
	)
	for _i in range(4):
		_key(KEY_UP)
	_key(KEY_ENTER)
	await _frames(35)
	var moon_first := arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.session.is_fighting() and arena.boss_rush_queue.size() == 3
		and arena.active_moon_id() == &"moon_bloodmoon" and arena.session._run_moon_id == &"moon_bloodmoon"
		and moon_first != null and moon_first.runtime.max_hp == 1104,
		"Blood Moon rush injection sets active/run edict and scales Warden HP 960x1.15=1104"
	)
	actor.runtime.invuln_frames = 1000
	var moon_lethal := HitEffectData.new()
	moon_lethal.damage = 9999
	moon_lethal.poise_damage = 500
	if moon_first != null:
		moon_first.receive_hit(moon_lethal, 1, &"flash_counter")
	await _frames(110)
	var moon_second := arena.enemy_container.get_child(0) as ChapterBoss
	if moon_second != null:
		moon_second.receive_hit(moon_lethal, 1, &"flash_counter")
	await _frames(110)
	var moon_third := arena.enemy_container.get_child(0) as ChapterBoss
	if moon_third != null:
		moon_third.receive_hit(moon_lethal, 1, &"flash_counter")
		await _frames(64)
		moon_third.receive_hit(moon_lethal, 1, &"flash_counter")
	await _frames(150)
	var moon_doc := menu.ink_doc
	_check(
		menu.page == Page.RESULT and menu.outcome == "胜利" and moon_doc != null
		and moon_doc.gallery_key == "boss_rush" and moon_doc.subtitle.contains("血月令"),
		"Blood Moon rush victory seals a boss_rush scroll carrying the moon title suffix"
	)
	var moon_enc: Dictionary = {}
	if moon_doc != null:
		moon_enc = InkShareCode.encode(moon_doc, 0)
	var moon_dec: Dictionary = {}
	if bool(moon_enc.get("ok", false)):
		moon_dec = InkShareCode.decode(String(moon_enc.get("code", "")))
	_check(
		bool(moon_enc.get("ok", false)) and bool(moon_dec.get("ok", false))
		and String(moon_dec.get("bucket_key", "")) == "boss_rush",
		"Moon rush scroll share code encodes and decodes back to the boss_rush bucket"
	)
	# Pure compose pair: identical tally/context apart from moon_id.
	var moon_tally := InkTally.new()
	moon_tally.record_hit(InkTally.HitFamily.LIGHT)
	moon_tally.max_combo = 1
	var moon_ctx_base: Dictionary = {
		"title": "三圣连战 · 墨卷", "subtitle": "铁岳 / 归羽 / 绯月", "outcome": "胜利",
		"victory": true, "mode_id": 10, "gallery_key": "boss_rush", "elapsed": 84.0,
	}
	var moon_ctx_moon: Dictionary = moon_ctx_base.duplicate(true)
	moon_ctx_moon["moon_id"] = "moon_bloodmoon"
	var moon_ctx_empty: Dictionary = moon_ctx_base.duplicate(true)
	moon_ctx_empty["moon_id"] = ""
	var moon_base_doc := InkComposer.compose(moon_tally, moon_ctx_base)
	var moon_empty_doc := InkComposer.compose(moon_tally, moon_ctx_empty)
	var moon_moon_doc := InkComposer.compose(moon_tally, moon_ctx_moon)
	var moon_base_enc: Dictionary = InkShareCode.encode(moon_base_doc, 0)
	var moon_moon_enc: Dictionary = InkShareCode.encode(moon_moon_doc, 0)
	_check(
		moon_base_doc.subtitle == "铁岳 / 归羽 / 绯月" and moon_base_doc.doc_id == moon_empty_doc.doc_id
		and moon_moon_doc.subtitle.ends_with("· 血月令") and moon_moon_doc.doc_id != moon_base_doc.doc_id
		and moon_base_doc.gallery_key == "boss_rush" and moon_moon_doc.gallery_key == "boss_rush"
		and bool(moon_base_enc.get("ok", false)) and bool(moon_moon_enc.get("ok", false)),
		"No-moon scroll stays byte-identical to baseline while the moon scroll differs only by suffix, same boss_rush bucket, both share-encodable"
	)
	arena.session._moon_id = &""
	arena.session._run_moon_id = &""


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


func _make_gallery_doc(doc_id_value: String, gallery_key_value: String, score_value: int, seed_value: int, elapsed_value: float, mode_value: int) -> InkScrollDoc:
	var doc: InkScrollDoc = InkScrollDoc.new()
	doc.doc_id = doc_id_value
	doc.seed = seed_value
	doc.title = "回廊测试卷"
	doc.subtitle = "回廊测试"
	doc.outcome = "胜利"
	doc.victory = true
	doc.mode_id = mode_value
	doc.gallery_key = gallery_key_value
	doc.score = score_value
	doc.grade = InkComposer.grade_for_score(score_value)
	doc.elapsed = elapsed_value
	return doc


func _test_ink_gallery(arena: CombatArena) -> void:
	var menu := arena.session.menu
	InkGallery.reset_for_tests()
	var gallery_high: InkScrollDoc = _make_gallery_doc("test-gallery-high", "boss_rush", 97, 305419896, 84.0, 10)
	var gallery_low: InkScrollDoc = _make_gallery_doc("test-gallery-low", "boss_rush", 80, 591911177, 61.0, 10)
	var chapter_gallery_doc: InkScrollDoc = _make_gallery_doc("test-gallery-chapter", "chapter1", 75, 123456789, 42.0, 9)
	InkGallery.collect(gallery_high)
	InkGallery.collect(gallery_low)
	InkGallery.collect(chapter_gallery_doc)
	arena.session._change(Page.TITLE)
	await _frames(35)
	menu.selected = 0
	for _i in range(9):
		_key(KEY_DOWN)
	_check(menu.page == Page.TITLE and menu.selected == 9, "Title focus reaches Ink Gallery at index 9")
	_key(KEY_ENTER)
	await _frames(2)
	_check(
		menu.page == Page.INK_GALLERY and menu.gallery_bucket == 0 and menu.gallery_bucket_key() == "boss_rush"
		and menu.gallery_docs.size() == 2 and menu.gallery_skipped == 0 and menu.gallery_index == 0
		and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-high",
		"Enter at title index 9 opens Ink Gallery on the default boss_rush bucket with both seeded scrolls"
	)
	_key(KEY_RIGHT)
	_check(menu.gallery_index == 1 and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-low", "Right arrow steps to the next gallery scroll")
	_key(KEY_RIGHT)
	_check(menu.gallery_index == 0 and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-high", "Right arrow wraps gallery scrolls back to the first entry")
	_key(KEY_LEFT)
	_check(menu.gallery_index == 1 and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-low", "Left arrow wraps gallery scrolls to the last entry")
	_key(KEY_D)
	_check(menu.gallery_index == 0 and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-high", "D key steps gallery scrolls forward")
	_key(KEY_A)
	_check(menu.gallery_index == 1 and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-low", "A key steps gallery scrolls backward")
	_key(KEY_LEFT)
	_key(KEY_DOWN)
	_check(
		menu.page == Page.INK_GALLERY and menu.gallery_bucket == 1 and menu.gallery_bucket_key() == "boss_0"
		and menu.gallery_docs.is_empty() and menu.gallery_doc == null
		and not String(ArenaMenu.GALLERY_EMPTY_GUIDES[menu.gallery_bucket]).is_empty(),
		"Down arrow switches to the empty boss_0 bucket with a non-empty empty-guide"
	)
	_key(KEY_RIGHT)
	_check(menu.gallery_note == "此桶暂无藏卷", "Stepping entries in an empty bucket shows the no-scroll prompt")
	_key(KEY_S)
	_check(menu.gallery_bucket == 2 and menu.gallery_bucket_key() == "boss_1", "S key switches gallery buckets downward")
	_key(KEY_W)
	_check(menu.gallery_bucket == 1 and menu.gallery_bucket_key() == "boss_0", "W key switches gallery buckets upward")
	_key(KEY_UP)
	_check(menu.gallery_bucket == 0 and menu.gallery_docs.size() == 2, "Up arrow returns to the boss_rush bucket")
	_key(KEY_UP)
	_check(
		menu.gallery_bucket == InkShareCode.BUCKETS.size() - 1 and menu.gallery_bucket_key() == "trial_wuchang"
		and menu.gallery_docs.is_empty() and menu.gallery_doc == null,
		"Up arrow wraps to the last bucket (trial_wuchang) with no archived scrolls"
	)
	_key(KEY_UP)
	_check(
		menu.gallery_bucket == 10 and menu.gallery_bucket_key() == InkShareCode.PRACTICE_KEY
		and menu.gallery_docs.is_empty() and menu.gallery_doc == null,
		"Up arrow wraps to the practice pseudo-bucket with no archived scrolls"
	)
	_key(KEY_RIGHT)
	_check(menu.gallery_note == "此桶暂无藏卷", "Practice pseudo-bucket entry stepping shows the no-scroll prompt")
	_key(KEY_ENTER)
	_check(menu.gallery_note.contains("自由演武不入藏"), "Sharing from the practice pseudo-bucket refuses with the practice note")
	_key(KEY_DOWN)
	_check(menu.gallery_bucket == 11 and menu.gallery_bucket_key() == "trial_wuchang", "Down arrow steps from the practice pseudo-bucket to the wuchang trial bucket")
	_key(KEY_DOWN)
	_check(menu.gallery_bucket == 0 and menu.gallery_docs.size() == 2 and menu.gallery_index == 0, "Down arrow wraps from the last bucket back to boss_rush")
	var gallery_cache: Dictionary = InkGallery._cache
	var raw_stored: Variant = gallery_cache.get("boss_rush", [])
	var raw_entries: Array = []
	if raw_stored is Array:
		raw_entries = (raw_stored as Array).duplicate(true)
	var bad_empty: Dictionary = {"doc_id": "", "title": "坏卷", "victory": true, "gallery_key": "boss_rush", "score": 10, "grade": 0, "mode_id": 10, "seed": 7, "elapsed": 1.0, "schema_version": 1}
	raw_entries.append(bad_empty)
	raw_entries.append("broken-entry")
	gallery_cache["boss_rush"] = raw_entries
	menu.load_gallery_bucket()
	_check(menu.page == Page.INK_GALLERY and menu.gallery_docs.size() == 2 and menu.gallery_skipped >= 2, "Ink Gallery still opens after injecting an empty-doc_id entry and a non-dictionary entry, counting both as skipped")
	_key(KEY_ENTER)
	await _frames(1)
	var share_doc: InkScrollDoc = menu.gallery_doc
	var code_text: String = String(menu.gallery_note.split(" ")[0])
	var decoded_share: Dictionary = InkShareCode.decode(code_text)
	_check(
		share_doc != null and menu.gallery_note.begins_with("MX1-")
		and bool(decoded_share.get("ok", false)) and String(decoded_share.get("bucket_key", "")) == "boss_rush"
		and int(decoded_share.get("seed", -1)) == share_doc.seed and int(decoded_share.get("rank", -1)) == menu.gallery_index + 1
		and int(decoded_share.get("score", -1)) == share_doc.score,
		"Gallery share note starts with MX1- and decodes to the current scroll seed, rank and score"
	)
	_click_pos(menu._origin() + menu._gallery_next_rect().get_center())
	await _frames(1)
	_check(menu.gallery_index == 1 and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-low", "Clicking the gallery next button steps to the next scroll")
	_key(KEY_LEFT)
	_key(KEY_P)
	await _frames(4)
	_check(menu.page == Page.INK_GALLERY and menu.gallery_note.contains("导出未完成"), "Headless P export in the gallery fails cleanly without leaving the page")
	_key(KEY_K)
	_check(menu.gallery_note.contains("剪贴板不可用"), "Headless K verify reports the clipboard as unavailable")
	for _i in range(4):
		_key(KEY_DOWN)
	_check(
		menu.gallery_bucket == 4 and menu.gallery_bucket_key() == "chapter1" and menu.gallery_docs.size() == 1
		and menu.gallery_doc != null and menu.gallery_doc.doc_id == "test-gallery-chapter",
		"Down arrow switches to the chapter1 bucket with its seeded scroll"
	)
	_key(KEY_ESCAPE)
	_check(menu.page == Page.TITLE and menu.selected == 9, "Esc returns from Ink Gallery to Title at index 9")
	_key(KEY_ENTER)
	await _frames(2)
	_check(menu.page == Page.INK_GALLERY and menu.gallery_bucket == 4 and menu.gallery_docs.size() == 1, "Reopening Ink Gallery restores the last bucket")
	_key(KEY_ESCAPE)
	_check(menu.page == Page.TITLE and menu.selected == 9, "Esc returns to Title at index 9 after the restored-bucket check")
	_key(KEY_DOWN)
	_check(menu.selected == 10, "Title focus reaches Quit at index 10")
	_key(KEY_ENTER)
	_check(menu.page == Page.QUIT, "Enter at title index 10 opens the Quit page")
	_key(KEY_ESCAPE)
	_check(menu.page == Page.TITLE and menu.selected == 10, "Esc from Quit returns to Title still focused at index 10")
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
	_check(menu.page == Page.TITLE and menu.options.size() == 11 and menu.options[4][1] == "trial_select" and menu.options[5][1] == "map_select" and menu.options[7][1] == "workshop" and menu.options[8][1] == "settings" and menu.options[9][1] == "ink_gallery" and menu.options[10][1] == "quit", "Title places 临帖 at index 4, Atlas at index 5, Workshop at 7, Settings at 8, Ink Gallery at 9 and Quit at 10")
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

	# 6. Wave 2 boundaries: keybind blacklist/secondary keys, BGM auto row,
	# pause clears the input buffer, and save clamp/version-gate behavior.
	SettingsManager.reset_for_tests()
	var bind_before := SettingsManager.get_bound_key(&"attack_light")
	var blacklist_ok := true
	for bad_key in [KEY_C, KEY_R, KEY_H, KEY_M, KEY_P, KEY_V, KEY_1, KEY_9, KEY_F1, KEY_BRACKETLEFT]:
		if SettingsManager.rebind_action(&"attack_light", bad_key):
			blacklist_ok = false
	blacklist_ok = blacklist_ok and SettingsManager.get_bound_key(&"attack_light") == bind_before
	_check(blacklist_ok, "Keybind blacklist rejects C/R/H/M/P/V, 1-9, F-keys and brackets without changing the bound key")
	var secondary_ok := (
		not SettingsManager.rebind_action(&"move_left", KEY_W)
		and SettingsManager.find_secondary_action_for_key(KEY_W, &"move_left") == &"aim_up"
		and SettingsManager.find_secondary_action_for_key(KEY_SHIFT, &"attack_light") == &"dash"
		and SettingsManager.rebind_action(&"dash", KEY_SHIFT)
		and SettingsManager.get_bound_key(&"dash") == KEY_SHIFT
	)
	_check(secondary_ok, "Secondary/aim keys reject primary claims (move_left <- W) while dash may bind Shift")
	arena.bgm_player.clear_manual_override()
	arena.bgm_player.play_track(&"title_bamboo")
	for _i in range(3): # Cycle Settings tabs until Audio tab 0 is focused (row resets to 0).
		if menu.settings_tab == 0:
			break
		_key(KEY_TAB)
	for _i in range(4):
		_key(KEY_DOWN) # Row 4 = 配乐自动编排 (audio tab now has 5 rows)
	_key(KEY_ENTER)
	_check(
		menu.settings_tab == 0 and menu.settings_row == 4 and menu.settings_row_count() == 5
		and arena.bgm_player.manual_override,
		"Settings audio row 4 exists (5 rows) and Enter locks the current BGM track manually"
	)
	_key(KEY_ENTER)
	_check(
		not arena.bgm_player.manual_override
		and arena.bgm_player.current_track_id == &"title_bamboo"
		and arena.bgm_player.get_context_track_id() == &"title_bamboo",
		"Settings audio row 4 Enter again restores automatic BGM orchestration to the context track"
	)
	_key(KEY_ESCAPE) # Settings -> Pause
	_key(KEY_ESCAPE) # Pause -> Battle
	await _frames(3)
	_check(arena.session.is_fighting(), "Resume battle for pause-buffer boundary check")
	arena.player.input_buffer.push_action(&"attack_light", Vector2i.RIGHT, CombatDirector.physics_frame)
	var buffered_ok := arena.player.input_buffer.has_action(&"attack_light")
	_key(KEY_ESCAPE)
	await _frames(2)
	var pause_cleared_ok := menu.page == Page.PAUSE and not arena.player.input_buffer.has_action(&"attack_light")
	_key(KEY_ESCAPE)
	await _frames(10)
	_check(
		buffered_ok and pause_cleared_ok and arena.session.is_fighting()
		and arena.player.state == PlayerController.State.IDLE
		and not arena.player.input_buffer.has_action(&"attack_light"),
		"Opening pause clears the buffered attack so resuming never auto-attacks"
	)
	SettingsManager.deserialize_from_dict({
		"master_volume": 1.5, "bgm_volume": -1.0, "sfx_volume": 2.0,
		"display_mode": 99, "shake_scale": 99.0, "flash_scale": -5.0,
		"input_buffer_frames": 999, "hitstop_scale": 5.0,
	})
	_check(
		is_equal_approx(SettingsManager.master_volume, 1.0)
		and is_equal_approx(SettingsManager.bgm_volume, 0.0)
		and is_equal_approx(SettingsManager.sfx_volume, 1.0)
		and SettingsManager.display_mode == 2
		and is_equal_approx(SettingsManager.shake_scale, 1.3)
		and is_equal_approx(SettingsManager.flash_scale, 0.0)
		and SettingsManager.input_buffer_frames == 14
		and is_equal_approx(SettingsManager.hitstop_scale, 1.0),
		"Settings deserialize clamps volumes to 0..1 and snaps presets to their nearest bounds"
	)
	SettingsManager.deserialize_from_dict({})
	_check(
		is_equal_approx(SettingsManager.master_volume, 1.0)
		and is_equal_approx(SettingsManager.bgm_volume, 0.8)
		and is_equal_approx(SettingsManager.sfx_volume, 0.9)
		and SettingsManager.display_mode == 0
		and is_equal_approx(SettingsManager.shake_scale, 1.0)
		and is_equal_approx(SettingsManager.flash_scale, 1.0)
		and SettingsManager.input_buffer_frames == 10
		and is_equal_approx(SettingsManager.hitstop_scale, 1.0)
		and SettingsManager.get_bound_key(&"attack_light") == KEY_J,
		"Settings deserialize of an empty dict falls back to every shipped default"
	)
	ProgressionManager.reset_for_tests()
	ProgressionManager.deserialize_from_dict({
		"level": 999, "xp": -50, "skill_points": -3, "total_points_earned": -1,
		"unlocked_nodes": ["node_flurry_1", "bogus_node"],
		"free_keystones": ["node_flurry_4", "bogus_ks"],
		"active_preset_id": "bogus_preset",
		"equipped_item_id": "bogus_item", "equipped_ultimate_id": "bogus_ult",
		"unlocked_ultimates": ["bogus_ult"],
	})
	_check(
		ProgressionManager.level == ProgressionManager.MAX_LEVEL
		and ProgressionManager.xp == 0 and ProgressionManager.skill_points == 0
		and ProgressionManager.total_points_earned == 0
		and ProgressionManager.unlocked_nodes.size() == 1 and ProgressionManager.is_node_unlocked(&"node_flurry_1")
		and ProgressionManager.free_keystones.size() == 1 and ProgressionManager.has_keystone(&"node_flurry_4")
		and ProgressionManager.active_preset_id == &"custom"
		and ProgressionManager.equipped_item_id == &"item_tea_elixir"
		and ProgressionManager.equipped_ultimate_id == &"ult_ronin_flash",
		"Progression deserialize clamps level/XP/points and drops unknown nodes, keystones, preset, item and ultimate ids"
	)
	ProgressionManager.reset_for_tests()
	var ledger_path := "user://test_ledger_wave2.json"
	var ledger_file := FileAccess.open(ledger_path, FileAccess.WRITE)
	ledger_file.store_string(JSON.stringify({"version": 99, "stage_seals": {"seal_rest_bridge": true}}))
	ledger_file.close()
	ChallengeLedger.enable_file_persistence_for_tests(ledger_path)
	var ledger_gate_ok := ChallengeLedger.stage_seal_count() == 0 and not FileAccess.file_exists(ledger_path) and FileAccess.file_exists(ledger_path + ".corrupt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ledger_path + ".corrupt"))
	ChallengeLedger.reset_for_tests()
	_check(ledger_gate_ok, "ChallengeLedger unsupported save version is quarantined to .corrupt and starts fresh")
	var ledger_bad := FileAccess.open(ledger_path, FileAccess.WRITE)
	ledger_bad.store_string("{not json")
	ledger_bad.close()
	ChallengeLedger.enable_file_persistence_for_tests(ledger_path)
	var ledger_corrupt_ok := ChallengeLedger.stage_seal_count() == 0 and not FileAccess.file_exists(ledger_path) and FileAccess.file_exists(ledger_path + ".corrupt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(ledger_path + ".corrupt"))
	ChallengeLedger.reset_for_tests()
	_check(ledger_corrupt_ok, "ChallengeLedger unparseable save is quarantined to .corrupt and starts fresh")
	var prog_save_path := ProgressionManager.SAVE_PATH
	var had_prog_save := FileAccess.file_exists(prog_save_path)
	var prog_save_bytes := FileAccess.get_file_as_bytes(prog_save_path) if had_prog_save else PackedByteArray()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prog_save_path + ".corrupt"))
	var prog_file := FileAccess.open(prog_save_path, FileAccess.WRITE)
	prog_file.store_string(JSON.stringify({"version": 99, "level": 20}))
	prog_file.close()
	ProgressionManager.reset_for_tests()
	ProgressionManager.load_from_disk()
	var prog_gate_ok := ProgressionManager.level == 1 and not FileAccess.file_exists(prog_save_path) and FileAccess.file_exists(prog_save_path + ".corrupt")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(prog_save_path + ".corrupt"))
	if had_prog_save:
		var prog_restore := FileAccess.open(prog_save_path, FileAccess.WRITE)
		if prog_restore != null:
			prog_restore.store_buffer(prog_save_bytes)
			prog_restore.close()
	ProgressionManager.reset_for_tests()
	_check(prog_gate_ok, "Progression unsupported save version is quarantined to .corrupt and defaults are kept")

	# 7. Wave 9-B alignment band default: setter, serialize round-trip, missing-key fallback, reset, battle seeding
	SettingsManager.reset_for_tests()
	SettingsManager.ensure_loaded()
	_check(SettingsManager.show_alignment_band_default == true, "Alignment band default is true after reset_for_tests/ensure_loaded")
	SettingsManager.set_show_alignment_band_default(false)
	_check(not SettingsManager.show_alignment_band_default, "set_show_alignment_band_default(false) clears show_alignment_band_default")
	var align_dict := SettingsManager.serialize_to_dict()
	_check(bool(align_dict.get("show_alignment_band_default", true)) == false, "serialize_to_dict carries show_alignment_band_default=false")
	SettingsManager.deserialize_from_dict(align_dict)
	_check(not SettingsManager.show_alignment_band_default, "serialize/deserialize round-trip preserves show_alignment_band_default=false")
	SettingsManager.set_show_alignment_band_default(true)
	_check(SettingsManager.show_alignment_band_default, "set_show_alignment_band_default(true) restores show_alignment_band_default")
	SettingsManager.set_show_alignment_band_default(false)
	SettingsManager.deserialize_from_dict({"master_volume": 1.0})
	_check(SettingsManager.show_alignment_band_default == true, "deserialize_from_dict without show_alignment_band_default falls back to true")
	SettingsManager.set_show_alignment_band_default(false)
	SettingsManager.reset_for_tests()
	_check(SettingsManager.show_alignment_band_default == true, "reset_for_tests restores show_alignment_band_default to true")
	SettingsManager.set_show_alignment_band_default(false)
	arena.session._change(Page.BATTLE, 1)
	await _frames(35)
	_check(arena.session.is_fighting() and CombatDirector.show_alignment_band == false, "Entering battle seeds CombatDirector.show_alignment_band from SettingsManager.show_alignment_band_default (false)")
	SettingsManager.set_show_alignment_band_default(true)
	arena.session._change(Page.BATTLE, 1)
	await _frames(35)
	_check(arena.session.is_fighting() and CombatDirector.show_alignment_band == true, "Entering battle seeds CombatDirector.show_alignment_band from SettingsManager.show_alignment_band_default (true)")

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
	var partial_res := ProgressionManager.apply_build_preset(&"preset_mountain_breaker")
	var partial_ok := (
		ProgressionManager.get_unlocked_node_count() == 4
		and ProgressionManager.skill_points == 0
		and ProgressionManager.has_keystone(&"node_breaker_4")
		and not ProgressionManager.has_keystone(&"node_flurry_4")
		and not bool(partial_res.get("fully_applied", true))
		and StringName(partial_res.get("preset_id", &"")) == &"custom"
		and StringName(partial_res.get("requested_preset_id", &"")) == &"preset_mountain_breaker"
		and int(partial_res.get("unlocked_count", -1)) == 4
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


## Wave 12 / T2 additions: ledger v1->v2 migration + boss-record retention,
## BOSS_RUSH record display, 拆招谱 select/pause flow, settings rows 7-8,
## R4 workshop G panel lifecycle, and the scroll page via Title index 6.
## Runs last; every section restores the managers it touches.
func _test_wave12_session_additions(arena: CombatArena) -> void:
	var menu := arena.session.menu
	var session := arena.session

	# --- R8: ChallengeLedger v1 -> v2 file migration -------------------------
	var v2_path := "user://test_ledger_v2.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(v2_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(v2_path + ".corrupt"))
	var v1_file := FileAccess.open(v2_path, FileAccess.WRITE)
	v1_file.store_string(JSON.stringify({
		"version": 1,
		"stage_seals": {"seal_rest_bridge": true, "seal_bogus": true},
		"trials": {"trial_arrow_rain": {"best_score": 500, "best_grade": 2, "best_time": 42.5, "clears": 1, "seals": {"lin": true}}},
	}))
	v1_file.close()
	ChallengeLedger.enable_file_persistence_for_tests(v2_path)
	var v1_trial: Dictionary = ChallengeLedger.trial_record(&"trial_arrow_rain")
	var v1_rewritten: Dictionary = {}
	var v1_read := FileAccess.open(v2_path, FileAccess.READ)
	if v1_read != null:
		var v1_parsed: Variant = JSON.parse_string(v1_read.get_as_text())
		v1_read.close()
		if v1_parsed is Dictionary:
			v1_rewritten = v1_parsed as Dictionary
	var v1_boss_seg: Variant = v1_rewritten.get("boss_records", null)
	_check(
		ChallengeLedger.SAVE_VERSION == 2
		and ChallengeLedger.has_stage_seal(&"seal_rest_bridge")
		and not ChallengeLedger.has_stage_seal(&"seal_bogus")
		and int(v1_trial.get("best_score", 0)) == 500
		and int(v1_trial.get("best_grade", -1)) == 2
		and ChallengeLedger.has_trial_seal(&"trial_arrow_rain", &"lin")
		and ChallengeLedger.boss_record(&"boss_0").is_empty()
		and ChallengeLedger.boss_record(&"boss_rush").is_empty()
		and int(v1_rewritten.get("version", 0)) == 2
		and v1_boss_seg is Dictionary and (v1_boss_seg as Dictionary).is_empty(),
		"Wave12 R8: hand-written v1 ledger keeps stage/trial seals, loads empty boss_records, and is rewritten to version 2 on disk"
	)

	# --- R8: record_boss_result three-way retention --------------------------
	var doc_first: InkScrollDoc = _make_gallery_doc("wt12-b0-first", "boss_0", 80, 111, 125.0, 11)
	var res_first: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", doc_first, &"preset_shadow_flurry")
	var rec_first: Dictionary = res_first.get("record", {}) as Dictionary
	_check(
		bool(res_first.get("best_time", false)) and bool(res_first.get("best_score", false))
		and absf(float(rec_first.get("best_time_sec", 0.0)) - 125.0) < 0.001
		and int(rec_first.get("best_score", 0)) == 80
		and int(rec_first.get("best_grade", -1)) == int(doc_first.grade)
		and String(rec_first.get("best_preset_id", "")) == "preset_shadow_flurry",
		"Wave12 R8: first boss win creates the record with time, score, grade and preset"
	)
	var doc_faster: InkScrollDoc = _make_gallery_doc("wt12-b0-faster", "boss_0", 70, 222, 100.0, 11)
	var res_faster: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", doc_faster, &"preset_mountain_breaker")
	var rec_faster: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_check(
		bool(res_faster.get("best_time", false)) and not bool(res_faster.get("best_score", false))
		and absf(float(rec_faster.get("best_time_sec", 0.0)) - 100.0) < 0.001
		and int(rec_faster.get("best_score", 0)) == 80
		and int(rec_faster.get("best_grade", -1)) == int(doc_first.grade)
		and String(rec_faster.get("best_preset_id", "")) == "preset_shadow_flurry",
		"Wave12 R8: faster weaker win updates only best_time_sec, keeping score, grade and preset"
	)
	var doc_higher: InkScrollDoc = _make_gallery_doc("wt12-b0-higher", "boss_0", 90, 333, 200.0, 11)
	var res_higher: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", doc_higher, &"preset_sky_tempest")
	var rec_higher: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_check(
		not bool(res_higher.get("best_time", false)) and bool(res_higher.get("best_score", false))
		and absf(float(rec_higher.get("best_time_sec", 0.0)) - 100.0) < 0.001
		and int(rec_higher.get("best_score", 0)) == 90
		and int(rec_higher.get("best_grade", -1)) == int(doc_higher.grade)
		and String(rec_higher.get("best_preset_id", "")) == "preset_sky_tempest",
		"Wave12 R8: higher-score slower win updates only score, grade and preset, keeping best time"
	)
	var doc_defeat: InkScrollDoc = _make_gallery_doc("wt12-b0-defeat", "boss_0", 99, 444, 10.0, 11)
	doc_defeat.victory = false
	var res_defeat: Dictionary = ChallengeLedger.record_boss_result(&"boss_0", doc_defeat, &"preset_sky_tempest")
	var doc_bogus_bucket: InkScrollDoc = _make_gallery_doc("wt12-bogus", "boss_9", 99, 555, 10.0, 11)
	var res_bogus: Dictionary = ChallengeLedger.record_boss_result(&"boss_9", doc_bogus_bucket, &"preset_sky_tempest")
	var rec_after_reject: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_check(
		not bool(res_defeat.get("best_time", false)) and not bool(res_defeat.get("best_score", false))
		and not bool(res_bogus.get("best_time", false)) and not bool(res_bogus.get("best_score", false))
		and ChallengeLedger.boss_record(&"boss_9").is_empty()
		and absf(float(rec_after_reject.get("best_time_sec", 0.0)) - 100.0) < 0.001
		and int(rec_after_reject.get("best_score", 0)) == 90
		and String(rec_after_reject.get("best_preset_id", "")) == "preset_sky_tempest",
		"Wave12 R8: defeat and unknown-bucket results write nothing into boss_records"
	)
	var doc_custom: InkScrollDoc = _make_gallery_doc("wt12-b1-custom", "boss_1", 85, 666, 125.0, 12)
	var res_custom: Dictionary = ChallengeLedger.record_boss_result(&"boss_1", doc_custom, &"")
	var rec_custom: Dictionary = ChallengeLedger.boss_record(&"boss_1")
	_check(
		bool(res_custom.get("best_score", false))
		and String(rec_custom.get("best_preset_id", "")) == "custom",
		"Wave12 R8: empty preset id normalizes to custom on the boss_1 record"
	)
	# Simulated restart: fresh load from the same file must keep all fields.
	ChallengeLedger.enable_file_persistence_for_tests(v2_path)
	var rec_reloaded: Dictionary = ChallengeLedger.boss_record(&"boss_0")
	_check(
		absf(float(rec_reloaded.get("best_time_sec", 0.0)) - 100.0) < 0.001
		and int(rec_reloaded.get("best_score", 0)) == 90
		and int(rec_reloaded.get("best_grade", -1)) == int(doc_higher.grade)
		and String(rec_reloaded.get("best_preset_id", "")) == "preset_sky_tempest"
		and ChallengeLedger.has_stage_seal(&"seal_rest_bridge")
		and ChallengeLedger.has_trial_seal(&"trial_arrow_rain", &"lin"),
		"Wave12 R8: boss_0 record and migrated seals survive a persistence reload with all four fields intact"
	)

	# --- R8: BOSS_RUSH record display text -----------------------------------
	var text_b0: String = menu._boss_record_text(&"boss_0")
	var text_b1: String = menu._boss_record_text(&"boss_1")
	var text_b2_empty: String = menu._boss_record_text(&"boss_2")
	var high_grade_label: String = String(InkScrollDoc.GRADE_LABELS[clampi(int(doc_higher.grade), 0, InkScrollDoc.GRADE_LABELS.size() - 1)])
	_check(
		text_b0.contains("01:40") and text_b0.contains("90") and text_b0.contains(high_grade_label)
		and text_b0.contains("凌空绝杀流"),
		"Wave12 R8: boss_0 record text shows mm:ss time, score, grade label and preset display name"
	)
	_check(
		text_b1.contains("02:05") and text_b1.contains("85") and text_b1.contains("自定义构建")
		and text_b2_empty.contains("尚无记录")
		and menu._preset_display_label(&"custom") == "自定义构建"
		and menu._preset_display_label(&"preset_shadow_flurry") == "疾风影闪流",
		"Wave12 R8: 125s renders 02:05, custom preset renders 自定义构建, empty bucket renders 尚无记录"
	)
	session._open(Page.BOSS_RUSH)
	await _frames(2)
	var rush_records_ok := true
	for bucket_id: StringName in [&"boss_rush", &"boss_0", &"boss_1", &"boss_2"]:
		if menu._boss_record_text(bucket_id).is_empty():
			rush_records_ok = false
	_check(
		menu.page == Page.BOSS_RUSH and menu.options.size() == 7 and rush_records_ok
		and String(menu.options[4][1]) == "moon_cycle"
		and String(menu.options[5][1]) == "training_select"
		and String(menu.options[6][1]) == "back",
		"Wave12 R8: BOSS_RUSH stays 7 rows with record text reachable for rows 0-3 buckets; rows 4/5/6 are moon, training and back without boss records"
	)
	session._change(Page.TITLE)
	await _frames(35)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(v2_path))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(v2_path + ".corrupt"))
	ChallengeLedger.reset_for_tests()

	# --- R9: settings Display tab rows 7-8 -----------------------------------
	SettingsManager.reset_for_tests()
	SettingsManager.apply_input_map()
	menu.settings_tab = 0
	menu.settings_row = 0
	session._open(Page.SETTINGS)
	await _frames(2)
	_key(KEY_TAB)
	_check(
		menu.settings_tab == 1 and menu.settings_row_count() == 10 and menu.settings_row_count(1) == 10
		and SettingsManager.FLASH_PRESETS.size() == 4 and SettingsManager.JOY_DEADZONE_PRESETS.size() == 3,
		"Wave12 R9: Display tab reports 10 rows (Wave 9 alignment band at row 9), flash presets segment into 4, deadzone presets into 3"
	)
	for _step_down in range(7):
		_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_check(
		menu.settings_row == 7
		and is_equal_approx(SettingsManager.joy_deadzone, 0.35)
		and is_equal_approx(InputMap.action_get_deadzone(&"move_left"), 0.35),
		"Wave12 R9: Display row 7 Right steps joy_deadzone to 0.35 and InputMap move_left follows"
	)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	var reduce_on: bool = SettingsManager.reduce_motion
	var motion_reduced: float = SettingsManager.motion_scale()
	_key(KEY_ENTER)
	_check(
		menu.settings_row == 8 and reduce_on and is_equal_approx(motion_reduced, 0.25)
		and not SettingsManager.reduce_motion and is_equal_approx(SettingsManager.motion_scale(), 1.0),
		"Wave12 R9: Display row 8 Enter toggles reduce_motion with motion_scale 0.25 then back to 1.0"
	)
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(menu.page == Page.TITLE, "Wave12 R9: Esc leaves Settings back to Title")
	SettingsManager.reset_for_tests()
	SettingsManager.apply_input_map()
	_check(
		is_equal_approx(SettingsManager.joy_deadzone, 0.20)
		and is_equal_approx(InputMap.action_get_deadzone(&"move_left"), 0.20)
		and not SettingsManager.reduce_motion,
		"Wave12 R9: reset_for_tests restores deadzone 0.20 in manager and InputMap and clears reduce_motion"
	)
	SettingsManager.apply_all(arena)

	# --- R1: 拆招谱 select page + locked rows + back focus -------------------
	ProgressionManager.reset_for_tests()
	var prog_snap: Dictionary = ProgressionManager.snapshot_full_state()
	var locked_before: bool = TrainingLibrary.is_boss_unlocked(0)
	ProgressionManager.unlock_boss_ultimate(ChapterBoss.Kind.WARDEN)
	session._open(Page.BOSS_RUSH, 5)
	await _frames(2)
	_key(KEY_ENTER)
	await _frames(2)
	_check(
		TrainingLibrary.TRAINING_ORDER.size() == 14
		and not locked_before and TrainingLibrary.is_boss_unlocked(0)
		and menu.page == Page.TRAINING_SELECT and menu.options.size() == 15
		and String(menu.options[14][1]) == "back"
		and String(menu.options[0][1]) == "training:train_warden_sweep",
		"Wave12 R1: TRAINING_ORDER has 14 moves; select page shows 15 rows ending in back with Warden sweep first after unlock"
	)
	for _nav_down in range(4):
		_key(KEY_DOWN)
	var landed_warden_last: bool = menu.selected == 4
	_key(KEY_DOWN)
	_check(
		landed_warden_last and menu.selected == 14
		and String(menu.options[5][1]) == "training_locked"
		and String(menu.options[9][1]) == "training_locked"
		and menu._training_option_locked(5) and menu._training_option_locked(13)
		and not menu._training_option_locked(0) and not menu._training_option_locked(14),
		"Wave12 R1: navigation walks Warden rows 0-4 then skips locked Kite/Swordmaster rows straight to back at 14"
	)
	_key(KEY_ESCAPE)
	_check(
		menu.page == Page.BOSS_RUSH and menu.selected == 5,
		"Wave12 R1: Esc from TRAINING_SELECT returns to BOSS_RUSH focused on the training row at 5"
	)

	# --- R1: real training entry + pause trio + exit -------------------------
	_key(KEY_ENTER)
	await _frames(2)
	menu.selected = 0
	_key(KEY_ENTER)
	await _frames(40)
	_check(
		session._training_active and session.is_fighting()
		and arena.training_active,
		"Wave12 R1: selecting an unlocked move enters a fighting training session"
	)
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(
		menu.page == Page.PAUSE and menu.options.size() == 3
		and String(menu.options[0][1]) == "resume"
		and String(menu.options[1][0]) == "返回选招" and String(menu.options[1][1]) == "training_exit"
		and String(menu.options[2][1]) == "title",
		"Wave12 R1: training pause shows exactly resume / training_exit / title"
	)
	_key(KEY_DOWN)
	_key(KEY_ENTER)
	await _frames(2)
	_check(
		not session._training_active and not arena.training_active
		and menu.page == Page.TRAINING_SELECT,
		"Wave12 R1: training_exit restores progression flags and returns to TRAINING_SELECT"
	)
	_key(KEY_ESCAPE)
	ProgressionManager.restore_full_state(prog_snap)
	session._change(Page.TITLE)
	await _frames(35)
	_check(
		menu.page == Page.BOSS_RUSH or menu.page == Page.TITLE,
		"Wave12 R1: leaving training flow settles on a menu page before workshop checks"
	)
	ProgressionManager.reset_for_tests()

	# --- R4: workshop G panel lifecycle in wave-1 practice -------------------
	session._change(Page.BATTLE, 1)
	await _frames(40)
	_check(
		session.is_fighting() and session.wave == 1 and session.is_workshop_active()
		and not session.workshop_panel_open and session.training_stats.active,
		"Wave12 R4: wave-1 practice battle is workshop-active with panel closed and training stats on"
	)
	_key(KEY_G)
	var panel_opened: bool = session.workshop_panel_open
	_key(KEY_G)
	var panel_closed: bool = not session.workshop_panel_open
	_key(KEY_G)
	_check(
		panel_opened and panel_closed and session.workshop_panel_open,
		"Wave12 R4: G toggles workshop_panel_open on, off, and on again in wave-1 battle"
	)
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	_key(KEY_RIGHT)
	_check(
		session.workshop_selected_row == 2 and session.workshop_slowmo_index == 1
		and is_equal_approx(CombatDirector.practice_slowmo_scale, 0.5)
		and CombatDirector.is_practice_slowmo_active(),
		"Wave12 R4: panel row 2 Right sets practice slow-mo to 0.5x and activates the channel"
	)
	_key(KEY_ESCAPE)
	await _frames(2)
	var pause_collapsed: bool = (menu.page == Page.PAUSE and not session.workshop_panel_open
		and not CombatDirector.is_practice_slowmo_active()
		and is_equal_approx(CombatDirector.practice_slowmo_scale, 0.5))
	_key(KEY_ESCAPE)
	await _frames(3)
	_check(
		pause_collapsed and session.is_fighting() and not session.workshop_panel_open
		and CombatDirector.is_practice_slowmo_active() and session.training_stats.active,
		"Wave12 R4: opening pause collapses the panel and deactivates slow-mo; resuming restores the kept tier without reopening the panel"
	)
	_key(KEY_G)
	var panel_reopened: bool = session.workshop_panel_open
	_key(KEY_G)
	session._change(Page.BATTLE, 2)
	await _frames(40)
	_key(KEY_G)
	await _frames(2)
	_check(
		panel_reopened and not session.workshop_panel_open
		and session.wave == 2 and session.is_fighting()
		and not session.is_workshop_active() and not session.training_stats.active
		and not session.workshop_panel_open,
		"Wave12 R4: in wave 2 the workshop is inactive, stats stay off, and G no longer opens the panel"
	)
	session._change(Page.TITLE)
	await _frames(40)
	_check(
		menu.page == Page.TITLE and is_equal_approx(Engine.time_scale, 1.0)
		and is_equal_approx(CombatDirector.practice_slowmo_scale, 1.0)
		and not CombatDirector.is_practice_slowmo_active()
		and not session.workshop_panel_open,
		"Wave12 R4: leaving battle forgets the slow-mo tier and restores Engine.time_scale 1.0"
	)

	# --- R7: scroll page via Title index 6 -----------------------------------
	menu.selected = 6
	_key(KEY_ENTER)
	await _frames(3)
	var scroll_page_ok: bool = menu.page == Page.SCROLL
	await _frames(3)
	_key(KEY_ESCAPE)
	await _frames(2)
	_check(
		scroll_page_ok and menu.page == Page.TITLE and menu.selected == 6,
		"Wave12 R7: Title index 6 opens Page.SCROLL for several frames without error and Esc returns focus to 6"
	)

	# Final hygiene: nothing above may leak into a following run.
	ChallengeLedger.reset_for_tests()
	SettingsManager.reset_for_tests()
	SettingsManager.apply_all(arena)
	ProgressionManager.reset_for_tests()
	session.wave = 1


func _test_chapter2_skeleton(arena: CombatArena) -> void:
	var session := arena.session
	var menu := session.menu
	var actor := arena.player
	ProgressionManager.reset_for_tests()
	InkGallery.reset_for_tests()
	if menu.page != Page.TITLE:
		session._change(Page.TITLE)
		await _frames(35)
	_check(
		ArenaMenu.MAIN.size() == 11 and ArenaMenu.MAIN[2][0] == "月湖残亭" and ArenaMenu.MAIN[2][1] == "chapter"
		and InkShareCode.BUCKETS.size() == 12,
		"W13-4 compatibility invariants: ArenaMenu.MAIN (11 items, idx 2 chapter) and InkShareCode.BUCKETS (12) intact"
	)
	menu.selected = 2
	menu.queue_redraw()
	_key(KEY_RIGHT)
	_check(
		menu.selected_chapter_id == &"chapter2" and menu.options[2][0] == "霜烬古驿 · 二章"
		and ArenaMenu.MAIN[2][0] == "月湖残亭",
		"W13-4 Title Right on index 2 selects chapter2 without mutating ArenaMenu.MAIN"
	)
	_key(KEY_ENTER)
	await _frames(35)
	_check(
		session.is_fighting() and arena.chapter_active and arena.active_chapter_id == &"chapter2"
		and arena.chapter_rooms.size() == 5 and arena.chapter_room_index == 0
		and menu.room_banner_title == "第 1 关 · 霜烬驿门",
		"W13-4 Title Enter launches Chapter 2 Stage 1 (霜烬驿门, 5 rooms)"
	)
	actor.global_position = Vector2(arena.current_room.exit_x + 16.0, CombatArena.FLOOR_Y)
	await _frames(36)
	_check(
		session.is_fighting() and arena.active_chapter_id == &"chapter2"
		and arena.chapter_room_index == 1 and menu.room_banner_title == "第 2 关 · 残垣马厩",
		"W13-4 Ink-wipe transitions cleanly from Chapter 2 Stage 1 into Stage 2 (残垣马厩)"
	)
	# Jump to Chapter 2 Stage 5 final boss skeleton, clear vanguard + Warden boss
	var lethal := HitEffectData.new()
	lethal.damage = 9999
	lethal.poise_damage = 500
	arena.load_chapter_room(4, false)
	actor.position.x = -190.0
	await _frames(3)
	for enemy in arena.enemy_container.get_children():
		enemy.receive_hit(lethal, 1, &"flash_counter")
	await _frames(96)
	var boss := arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		boss != null and boss.kind == ChapterBoss.Kind.WARDEN and arena.room_locked and not arena.room_cleared,
		"W13-4 Chapter 2 Stage 5 spawns Warden skeleton boss after vanguard wave"
	)
	if boss != null:
		boss.receive_hit(lethal, 1, &"flash_counter")
		await _frames(5)
	_check(
		arena.room_cleared and ProgressionManager.chapter2_cleared and not ProgressionManager.chapter1_cleared
		and menu.page == Page.FINISH,
		"W13-4 Clearing Chapter 2 Stage 5 marks chapter2_cleared without setting chapter1_cleared"
	)
	_key(KEY_ENTER)
	await _frames(35)
	_check(
		menu.page == Page.RESULT and menu.outcome == "胜利"
		and menu.options[0][0] == "重闯二章" and menu.options[1][1] == "chapter1"
		and menu.ink_doc != null and menu.ink_doc.gallery_key == "" and menu.ink_doc.title.contains("霜烬古驿"),
		"W13-4 Chapter 2 victory result offers 重闯二章 & chapter1 switch with unbucketed Frost-Ash scroll"
	)
	_key(KEY_ESCAPE)
	await _frames(35)
	menu.selected = 2
	_key(KEY_LEFT)
	_check(
		menu.page == Page.TITLE and menu.selected_chapter_id == &"chapter1" and menu.options[2][0] == "月湖残亭",
		"W13-4 Title Left on index 2 toggles selected_chapter_id cleanly back to chapter1"
	)
	ProgressionManager.reset_for_tests()
	InkGallery.reset_for_tests()
