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
	InkGallery.reset_for_tests()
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
				_check(boss.runtime.poise == 172 and boss.get_break_exec_threshold() == 0, "Swordmaster resists early execution (poise=172)")
				boss.apply_burn_tick(9999, 10)
				await _frames(4)
				_check(boss.phase == 2 and boss.runtime.hp == 520 and arena.room_locked, "Burn cannot skip blood moon phase (HP=520)")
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
		first != null and first.runtime.max_hp == 640 and first.runtime.max_poise == 128
		and first.get_visual_scale() >= 4.5 and first.get_rendered_height_px() >= 180.0
		and first.sprite_folder_used == "res://assets/sprites/boss_warden"
		and first_box.x > player_box.x + 20.0 and first_box.y > player_box.y + 30.0,
		"New giant Warden model loads dedicated sprite set with enlarged hurtbox and Tier 1 stats (640/128)"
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
		and second.runtime.max_hp == ChapterBoss.get_rush_hp(1, 1) and second.runtime.max_hp > 640
		and second.runtime.max_poise == ChapterBoss.get_rush_poise(1, 1) and second.runtime.max_poise > 128
		and second.sprite_folder_used == "res://assets/sprites/boss_kite"
		and menu.bosses == 1 and actor.runtime.hp == 75 and ProgressionManager.get_item_charges(&"item_tea_elixir") == 3
		and ProgressionManager.is_ultimate_unlocked(ProgressionManager.get_ultimate_for_boss(int(ChapterBoss.Kind.WARDEN))),
		"Rush linearly escalates to giant Kite (941/166), heals +35, refills items, and unlocks Warden's reward"
	)
	# Defeat Kite as well; Swordmaster checkpoint must snapshot 2 defeated bosses and 75 HP.
	actor.runtime.hp = 40
	if second != null:
		second.receive_hit(lethal, 1, &"flash_counter")
	await _frames(110)
	var third := arena.enemy_container.get_child(0) as ChapterBoss
	_check(
		arena.boss_rush_index == 2 and third != null and third.kind == ChapterBoss.Kind.SWORDMASTER
		and menu.bosses == 2 and actor.runtime.hp == 75 and third.runtime.max_hp == 1300 and third.runtime.max_poise == 215
		and third.sprite_folder_used == "res://assets/sprites/boss_swordmaster"
		and third.get_visual_scale() >= 5.0 and third.get_rendered_height_px() >= 205.0,
		"Rush linearly peaks at giant Swordmaster (1300/215), 2 bosses cleared, and carried HP"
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
		and solo.runtime.max_hp == 840,
		"Solo rematch launches only giant Kite (840 HP) with a one-boss queue"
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
