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
	_check(arena.session.is_fighting() and arena.chapter_active and arena.chapter_room_index == 0 and menu.room_banner_title == "序 · 月湖残桥", "Start Chapter 1 R0 from Title menu")
	actor.global_position = Vector2(arena.current_room.exit_x + 16.0, CombatArena.FLOOR_Y)
	await _frames(36)
	_check(arena.session.is_fighting() and arena.chapter_room_index == 1 and menu.room_banner_title == "壹 · 临湖演武庭", "Ink-wipe transitions cleanly from R0 into R1")
	# Custom Combo Workshop & I/O Skill Loadout open/cycle/close check
	_key(KEY_C)
	_check(menu.page == Page.WORKSHOP and tree.paused, "C key opens Custom Combo Workshop and pauses combat")
	_key(KEY_RIGHT)
	_check(CustomComboManager.preset_id != &"default", "Workshop cycles combat preset cleanly")
	_key(KEY_DOWN)
	_key(KEY_DOWN)
	var prev_i := CustomComboManager.skill_i_id
	var prev_o := CustomComboManager.skill_o_id
	_key(KEY_ENTER)
	_check(menu.ws_row == 2 and CustomComboManager.skill_i_id != prev_i, "Workshop Row 2 cycles I active skill slot")
	_key(KEY_RIGHT)
	_key(KEY_ENTER)
	_check(menu.ws_col == 1 and CustomComboManager.skill_o_id != prev_o, "Workshop Row 2 switches to O slot and cycles O active skill")
	var prev_i2 := CustomComboManager.skill_i_id
	_key(KEY_I)
	_check(CustomComboManager.skill_i_id != prev_i2, "I key quick-cycles I skill inside Workshop")
	_key(KEY_C)
	_check(arena.session.is_fighting() and not tree.paused, "C key closes Workshop directly back into combat")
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
	print("Session checks: %d passed, %d failed" % [checks - failures, failures])
	tree.quit(1 if failures else 0)
