class_name ArenaSession
extends CanvasLayer

## Owns the interactive session. CombatDirector remains the sole owner of time scale.
const Page := ArenaMenu.Page
const WIPE_TIME := 0.46
var arena: CombatArena
var menu := ArenaMenu.new()
var wave := 1
var _scroll_origin := Page.TITLE
var _scroll_index := 0
var _page_back_stack: Array = []
var _transition := 0.0
var _destination := Page.TITLE
var _stick_held := false
var _right_click := false
var _finish_elapsed := 0.0
var _sheath_elapsed := -1.0
var _sword := SwordReturn.new()
var _victory_pending := false
var _pending_chapter_room := -1
var _checkpoint := {}
var _retry_checkpoint := false
var _boss_rush_checkpoint := {}
var _retry_boss_rush := false
var _ink: InkRecorder
var _sealed_scroll: InkScrollDoc = null
var _exporting: bool = false
var _maps_origin_page: int = Page.TITLE
var _maps_origin_index: int = 5
var _trial_active: bool = false
var _trial_id: StringName = &""
var _pending_trial_id: StringName = &""
var _trial_boot_pending: bool = false
var _trial_snapshot: Dictionary = {}
var _trial_select_last_index: int = 0
# 「拆招谱」training (parallel to trial; own snapshot/flags, never reuses
# _trial_active, so trial seals and loadouts stay untouched).
var _training_active: bool = false
var _training_id: StringName = &""
var _pending_training_id: StringName = &""
var _training_boot_pending: bool = false
var _training_snapshot: Dictionary = {}
var _training_select_last_index: int = 0
var _ink_gallery_last_bucket: int = 0
# Moon-edict selection (Wave 7): _moon_id is the menu selection (&"" = none,
# MoonLibrary.DAILY_ID = daily auto, otherwise a concrete edict id);
# _run_moon_id is the resolved edict actually carried by the current rush.
var _moon_id: StringName = &""
var _run_moon_id: StringName = &""
# Wave 11 胜负手「黑白一闪」state (sole owner): ArenaSession drives the whole
# timeline; CombatDirector only holds the 5th slow-mo channel, ChapterBoss
# only executes apply_duel_finisher() at EXECUTE_FRAME.
var _duel_active: bool = false
var _duel_used_this_run: bool = false
var _duel_finisher_done_for_scroll: bool = false
var _duel_executed: bool = false
var _duel_frame: int = 0
var _duel_accum: float = 0.0
var _duel_boss: ChapterBoss = null
var _duel_player_start_x: float = 0.0
var _duel_boss_x: float = 0.0
var _duel_cross_end_x: float = 0.0
var _duel_frozen_nodes: Array[Node] = []
var _duel_rect: ColorRect = null
# Wave 11 / R4 演武工坊 (free-arena 木桩练习 only, wave == 1): session-owned
# panel state. CombatHUD draws it; CombatDirector owns the slow-mo channel.
const WORKSHOP_ROW_COUNT := 6
var training_stats: TrainingStats = null
var workshop_panel_open: bool = false
var workshop_selected_row: int = 0
var workshop_dummy_mode: int = 0 ## EnemyController.DummyMode
var workshop_stand: int = 1 ## 0 near / 1 mid / 2 high L1 (CombatArena tiers)
var workshop_slowmo_index: int = 0 ## index into CombatDirector.PRACTICE_SCALES
var workshop_lock_facing: bool = true


func _ready() -> void:
	layer = 12
	process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(menu)
	menu.moves_ref = arena.player.moves
	menu.bgm_ref = arena.bgm_player
	SettingsManager.ensure_loaded()
	SettingsManager.apply_all(arena)
	arena.player.add_child(_sword)
	arena.encounter_won.connect(_on_victory)
	arena.wave_cleared.connect(_on_wave_cleared)
	arena.chapter_room_entered.connect(_on_chapter_room_entered)
	arena.chapter_boss_started.connect(_save_checkpoint)
	arena.boss_rush_started.connect(_on_boss_rush_started)
	arena.chapter_room_transition_requested.connect(_on_chapter_room_transition)
	CombatDirector.combo_changed.connect(_on_combo)
	CombatDirector.enemy_defeated.connect(_on_kill)
	CombatDirector.perfect_dodge_triggered.connect(_on_dodge)
	CombatDirector.hit_resolved.connect(_on_duel_hit_resolved)
	CombatDirector.blade_clashed.connect(_on_duel_blade_clashed)
	_build_duel_overlay()
	_ink = InkRecorder.new(arena.player)
	training_stats = TrainingStats.new()
	add_child(training_stats)
	training_stats.setup(arena.player)
	_open(Page.TITLE)


func _exit_tree() -> void:
	if _duel_active:
		_cancel_duel(true)
	get_tree().paused = false
	if _trial_active:
		_restore_trial_progression()
	if _training_active:
		_restore_training_progression()
	if _ink != null:
		_ink.dispose()
	if training_stats != null:
		training_stats.dispose()
	CombatDirector.reset_arena_state()


func _notification(what: int) -> void:
	if what != NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		return
	if not is_fighting() or get_tree().paused or menu.page == Page.PAUSE:
		return
	_clear_player_input_buffer()
	_open(Page.PAUSE)


func _clear_player_input_buffer() -> void:
	if arena != null and arena.player != null and arena.player.input_buffer != null:
		arena.player.input_buffer.clear()


func is_fighting() -> bool:
	return menu.page == Page.BATTLE and _transition <= 0.0


func _open(page: int, index := 0) -> void:
	_right_click = false
	_stick_held = false
	if page not in [Page.SCROLL, Page.WORKSHOP, Page.SETTINGS]:
		_page_back_stack.clear()
	if page not in [Page.BATTLE, Page.FINISH]:
		_clear_player_input_buffer()
	get_tree().paused = page not in [Page.BATTLE, Page.FINISH] or _transition > 0
	if page == Page.BATTLE:
		arena.player.ignore_menu_press = true
		arena.player.sync_keystone_resources()
	arena.get_node("HUDLayer").visible = page == Page.BATTLE
	menu.moon_selection = _moon_id
	if page == Page.TRAINING_SELECT and arena != null:
		menu.training_progress = arena.get_training_progress_snapshot()
	menu.open(page, index, wave)
	if _training_active:
		menu.training_id_view = _training_id
		if page == Page.PAUSE:
			menu.options = [["继续战斗", "resume"], ["返回选招", "training_exit"], ["返回主菜单", "title"]]
			menu.selected = clampi(index, 0, menu.options.size() - 1)
	else:
		menu.training_id_view = &""
	if _trial_active:
		if page == Page.PAUSE:
			for opt in menu.options:
				if opt is Array and opt.size() >= 2 and opt[1] == "retry":
					opt[0] = "重试此帖"
					break
		elif page == Page.RESULT:
			menu.options = [["重试此帖", "trial_retry"], ["返回选帖", "trial_select"], ["返回主菜单", "title"]]
			menu.selected = clampi(index, 0, 2)
		menu.trial_id_view = _trial_id
	else:
		menu.trial_id_view = &""
	# Wave 11 / R4 workshop lifecycle: stats/panel/slow-mo live only inside a
	# fighting wave-1 battle. Leaving BATTLE (pause/finish/title/...) closes the
	# panel and deactivates the practice channel; its tier is kept so resuming
	# the same run restores it (reset_arena_state forgets it on a fresh run).
	if training_stats != null:
		training_stats.active = page == Page.BATTLE and is_workshop_active()
	if page == Page.BATTLE and is_workshop_active() and _transition <= 0.0:
		CombatDirector.set_practice_slowmo_active(true)
	elif page != Page.BATTLE:
		workshop_panel_open = false
		CombatDirector.set_practice_slowmo_active(false)
	if arena.bgm_player != null:
		arena.bgm_player.set_muffled(page in [Page.PAUSE, Page.SCROLL, Page.WORKSHOP, Page.SETTINGS, Page.INK_GALLERY])
		# Only route Title BGM when returning to Main Menu (and never hijack a manually selected track,
		# and never cut/restart BGM on Result/Retry!).
		if page == Page.TITLE and not arena.bgm_player.manual_override:
			arena.bgm_player.play_track(&"title_bamboo")


func _change(page: int, mode := 0) -> void:
	_cancel_duel(true)
	CombatDirector.end_slowmo()
	_retry_checkpoint = page == Page.BATTLE and mode == 0 and wave == 9 and menu.outcome != "胜利" and not _checkpoint.is_empty()
	_retry_boss_rush = page == Page.BATTLE and mode == 0 and wave >= 10 and wave <= 13 and menu.outcome != "胜利" and not _boss_rush_checkpoint.is_empty()
	if mode > 0:
		wave = mode
	_destination = page
	get_tree().paused = true
	_transition = WIPE_TIME


func _swap_scene() -> void:
	if _destination == Page.RESULT:
		CombatDirector.end_slowmo()
		_seal_scroll()
	if _destination == Page.TITLE and _trial_active:
		_restore_trial_progression()
	if _destination == Page.TITLE and _training_active:
		_restore_training_progression()
	if _destination == Page.BATTLE and _trial_boot_pending:
		_trial_boot_pending = false
		_sword.hide()
		_victory_pending = false
		_sealed_scroll = null
		menu.reset_record()
		if not _trial_active:
			ProgressionManager.ensure_loaded()
			_trial_snapshot = ProgressionManager.snapshot_full_state()
			ProgressionManager.set_persistence_suspended(true)
			_trial_id = _pending_trial_id
			_trial_active = true
			ProgressionManager.apply_trial_loadout(StringName(String(TrialLibrary.get_trial(_trial_id).get("preset", ""))))
			_retry_checkpoint = false
			_retry_boss_rush = false
			_checkpoint = {}
			_boss_rush_checkpoint = {}
		_cancel_duel(true)
		_reset_duel_run_flags()
		arena.start_trial(_trial_id)
		_ink.begin_new_run()
		CombatDirector.show_combo_guide = SettingsManager.show_combo_guide_default
		CombatDirector.show_debug_hud = false
		CombatDirector.show_hitboxes = SettingsManager.show_hitboxes_default
		CombatDirector.show_alignment_band = SettingsManager.show_alignment_band_default
		if arena.player != null and arena.player.input_buffer != null:
			arena.player.input_buffer.default_ttl_frames = SettingsManager.input_buffer_frames
		arena.camera_rig.force_update_scroll()
		arena.arena_grid.sync_camera()
		_open(Page.BATTLE)
		return
	if _destination == Page.BATTLE and _training_boot_pending:
		var was_training_active: bool = _training_active
		var boot_training_id: StringName = _pending_training_id if not _pending_training_id.is_empty() else _training_id
		_training_boot_pending = false
		_sword.hide()
		_victory_pending = false
		_sealed_scroll = null
		menu.reset_record()
		if not was_training_active:
			ProgressionManager.ensure_loaded()
			_training_snapshot = ProgressionManager.snapshot_full_state()
			ProgressionManager.set_persistence_suspended(true)
			_training_active = true
			_retry_checkpoint = false
			_retry_boss_rush = false
			_checkpoint = {}
			_boss_rush_checkpoint = {}
		_training_id = boot_training_id
		_pending_training_id = boot_training_id
		_run_moon_id = &""
		var training_def: Dictionary = TrainingLibrary.by_id(_training_id)
		arena.start_training_boss(int(training_def.get("boss_kind", 0)), int(training_def.get("move", 0)), was_training_active)
		_ink.begin_new_run()
		CombatDirector.show_combo_guide = SettingsManager.show_combo_guide_default
		CombatDirector.show_debug_hud = false
		CombatDirector.show_hitboxes = SettingsManager.show_hitboxes_default
		if arena.player != null and arena.player.input_buffer != null:
			arena.player.input_buffer.default_ttl_frames = SettingsManager.input_buffer_frames
		arena.camera_rig.force_update_scroll()
		arena.arena_grid.sync_camera()
		_open(Page.BATTLE)
		return
	if _pending_chapter_room >= 0 and _destination == Page.BATTLE:
		var target_idx := _pending_chapter_room
		_pending_chapter_room = -1
		_sword.hide()
		_victory_pending = false
		arena.load_chapter_room(target_idx, true)
		arena.camera_rig.force_update_scroll()
		arena.arena_grid.sync_camera()
		_open(Page.BATTLE)
		return
	if _destination == Page.BATTLE or _destination == Page.TITLE:
		_sword.hide()
		_victory_pending = false
		menu.reset_record()
		CombatDirector.show_combo_guide = SettingsManager.show_combo_guide_default if _destination == Page.BATTLE else false
		CombatDirector.show_debug_hud = false
		CombatDirector.show_hitboxes = SettingsManager.show_hitboxes_default if _destination == Page.BATTLE else false
		CombatDirector.show_alignment_band = SettingsManager.show_alignment_band_default if _destination == Page.BATTLE else false
		if _retry_boss_rush:
			var saved_rush := _boss_rush_checkpoint
			menu.elapsed = float(saved_rush["elapsed"])
			menu.kills = int(saved_rush["kills"])
			menu.best_combo = int(saved_rush["best_combo"])
			menu.dodges = int(saved_rush["dodges"])
			menu.bosses = int(saved_rush["bosses"])
			ProgressionManager.restore_from_checkpoint(saved_rush["progression"])
			_duel_used_this_run = bool(saved_rush.get("duel_used", false))
			_duel_finisher_done_for_scroll = false
			_ink.restore(saved_rush.get("ink", {}))
			arena.retry_boss_rush(int(saved_rush["boss_index"]), int(saved_rush["hp"]), float(saved_rush.get("gauge", 100.0)))
			_checkpoint = {}
		elif _retry_checkpoint:
			var saved := _checkpoint
			menu.elapsed = saved.elapsed
			menu.kills = saved.kills
			menu.best_combo = saved.best_combo
			menu.dodges = saved.dodges
			menu.cleared = saved.cleared
			menu.bosses = saved.bosses
			if saved.has("progression"):
				ProgressionManager.restore_from_checkpoint(saved["progression"])
			_duel_used_this_run = bool(saved.get("duel_used", false))
			_duel_finisher_done_for_scroll = false
			_ink.restore(saved.get("ink", {}))
			var saved_chapter_id := StringName(String(saved.get("chapter_id", String(ChapterLibrary.DEFAULT_CHAPTER_ID))))
			menu.selected_chapter_id = saved_chapter_id
			arena.retry_chapter(saved.room, saved.boss_wave, saved.hp, saved_chapter_id)
			_checkpoint = saved
		else:
			_checkpoint = {}
			_boss_rush_checkpoint = {}
			_reset_duel_run_flags()
			_sealed_scroll = null
			if _destination == Page.BATTLE:
				_ink.begin_new_run()
			else:
				_ink.clear()
			arena.reset_arena(wave if _destination == Page.BATTLE else 1, _destination == Page.BATTLE, menu.selected_chapter_id)
		if _destination == Page.BATTLE and is_workshop_active():
			_on_workshop_battle_start()
		# The world stays paused until the wipe clears, including the lake's parallax.
		if arena.player != null and arena.player.input_buffer != null:
			arena.player.input_buffer.default_ttl_frames = SettingsManager.input_buffer_frames
		arena.camera_rig.force_update_scroll()
		arena.arena_grid.sync_camera()
	_open(_destination)


func _process(delta: float) -> void:
	var dt := delta / maxf(0.05, Engine.time_scale)
	if _transition > 0.0:
		var before := _transition
		_transition = maxf(0, _transition - dt)
		menu.wipe = 1.0 - _transition / WIPE_TIME
		if before > WIPE_TIME * 0.5 and _transition <= WIPE_TIME * 0.5:
			_swap_scene()
		if _transition == 0.0:
			menu.wipe = 0.0
			get_tree().paused = menu.page != Page.BATTLE
			if menu.page == Page.BATTLE and is_workshop_active():
				CombatDirector.set_practice_slowmo_active(true)
		return

	# Wave 11 order is fixed: duel tick -> player-death check -> victory.
	# _tick_duel is driven even off the BATTLE page so opening PAUSE (tree
	# paused) cancels the duel instead of leaving it suspended mid-freeze.
	_tick_duel(dt)
	if menu.page == Page.BATTLE:
		if _training_active or (arena != null and arena.training_active):
			# 拆招谱: player death only resets the duo (CombatArena._tick_training).
			if not CombatDirector.is_paused_for_step():
				menu.elapsed += dt
		elif arena.player.state == PlayerController.State.DEAD:
			if _duel_active:
				_cancel_duel(false)
			_finish(false)
		elif _duel_active:
			pass # victory settlement deferred until the duel completes
		elif _victory_pending:
			_finish(true)
		elif not CombatDirector.is_paused_for_step():
			menu.elapsed += dt
	elif menu.page == Page.FINISH:
		_tick_finish(dt)


func _on_combo(count: int, _label: String) -> void:
	if is_fighting():
		menu.best_combo = maxi(menu.best_combo, count)


func _on_kill(enemy: Node, _pos: Vector2) -> void:
	if _training_active or (arena != null and arena.training_active):
		return
	if is_fighting() and enemy.get_parent() == arena.enemy_container:
		menu.kills += 1
		if enemy is ChapterBoss:
			menu.bosses += 1


func _on_dodge(who: Node, _enemy: Node) -> void:
	if is_fighting() and who == arena.player:
		menu.dodges += 1


func _on_wave_cleared(stage: int) -> void:
	menu.cleared = stage
	menu.wave_time = 0.85


## --- Wave 11 / R4 演武工坊 (wave == 1 木桩练习 only) -------------------------

func is_workshop_active() -> bool:
	return wave == 1 and not _trial_active


func _on_workshop_battle_start() -> void:
	workshop_panel_open = false
	workshop_selected_row = 0
	if training_stats != null:
		training_stats.reset()
	apply_workshop_config()
	# reset_arena_state forgot the tier; restore the session choice but keep it
	# inactive until the wipe finishes (see _process transition end).
	CombatDirector.set_practice_slowmo(CombatDirector.PRACTICE_SCALES[workshop_slowmo_index])
	CombatDirector.set_practice_slowmo_active(false)


func apply_workshop_config() -> void:
	var dummy := arena.get_training_dummy()
	if dummy == null:
		return
	dummy.apply_dummy_mode(workshop_dummy_mode as EnemyController.DummyMode)
	dummy.dummy_lock_facing = workshop_lock_facing


func apply_workshop_stand() -> void:
	var dummy := arena.get_training_dummy()
	if dummy == null:
		return
	dummy.set_training_stand(arena.training_stand_position(workshop_stand), workshop_lock_facing)


func workshop_select_row(row: int) -> void:
	workshop_selected_row = posmod(row, WORKSHOP_ROW_COUNT)


func workshop_cycle(direction: int) -> void:
	match workshop_selected_row:
		0:
			workshop_dummy_mode = posmod(workshop_dummy_mode + direction, 4)
			apply_workshop_config()
		1:
			workshop_stand = posmod(workshop_stand + direction, 3)
			apply_workshop_stand()
		2:
			workshop_slowmo_index = posmod(workshop_slowmo_index + direction, CombatDirector.PRACTICE_SCALES.size())
			CombatDirector.set_practice_slowmo(CombatDirector.PRACTICE_SCALES[workshop_slowmo_index])
		3:
			workshop_lock_facing = not workshop_lock_facing
			var dummy := arena.get_training_dummy()
			if dummy != null:
				dummy.dummy_lock_facing = workshop_lock_facing
		_:
			workshop_activate_row(workshop_selected_row)


func workshop_activate_row(row: int) -> void:
	match row:
		4:
			arena.reset_training_dummy()
			if training_stats != null:
				training_stats.reset()
		5:
			if training_stats != null:
				training_stats.reset()


## Returns true when the key was consumed by the workshop panel. G toggles the
## panel (unless the player rebound a combat action onto G); while open, arrows
## and PgUp/PgDn navigate, Left/Right and ,/. cycle values, Enter runs actions.
## WASD/J/K/Space and every other combat key fall through untouched.
func _handle_workshop_battle_key(key: Key) -> bool:
	if key == KEY_G:
		if SettingsManager.find_action_for_key(KEY_G) != &"":
			return false
		workshop_panel_open = not workshop_panel_open
		return true
	if not workshop_panel_open:
		return false
	match key:
		KEY_UP, KEY_PAGEUP:
			workshop_select_row(workshop_selected_row - 1)
		KEY_DOWN, KEY_PAGEDOWN:
			workshop_select_row(workshop_selected_row + 1)
		KEY_LEFT, KEY_COMMA:
			workshop_cycle(-1)
		KEY_RIGHT, KEY_PERIOD:
			workshop_cycle(1)
		KEY_ENTER, KEY_KP_ENTER:
			workshop_activate_row(workshop_selected_row)
		_:
			return false
	return true


func _on_chapter_room_entered(room: CombatRoomData) -> void:
	_save_checkpoint(-1)
	menu.room_banner_title = room.room_title
	menu.room_banner_sub = room.room_subtitle
	menu.room_banner_time = 2.4


func _save_checkpoint(boss_wave: int) -> void:
	menu.retry_label = "再战首领" if boss_wave >= 0 else "重试本房"
	menu.room_banner_time = 0
	_checkpoint = {
		"chapter_id": arena.active_chapter_id,
		"room": arena.chapter_room_index, "boss_wave": boss_wave, "hp": arena.player.runtime.hp,
		"elapsed": menu.elapsed, "kills": menu.kills, "best_combo": menu.best_combo,
		"dodges": menu.dodges, "cleared": menu.cleared, "bosses": menu.bosses,
		"progression": ProgressionManager.snapshot_for_checkpoint(),
		"ink": _ink.snapshot(),
		"duel_used": _duel_used_this_run,
	}


func _on_boss_rush_started(boss_index: int, _total_bosses: int) -> void:
	_boss_rush_checkpoint = {
		"boss_index": boss_index,
		"hp": arena.player.runtime.hp,
		"gauge": arena.player.ultimate_gauge,
		"elapsed": menu.elapsed,
		"kills": menu.kills,
		"best_combo": menu.best_combo,
		"dodges": menu.dodges,
		"bosses": menu.bosses,
		"progression": ProgressionManager.snapshot_for_checkpoint(),
		"ink": _ink.snapshot(),
		"duel_used": _duel_used_this_run,
	}


func _on_chapter_room_transition(next_room_idx: int) -> void:
	_pending_chapter_room = next_room_idx
	_change(Page.BATTLE, 9)


func _on_victory(at: Vector2) -> void:
	if _training_active or (arena != null and arena.training_active):
		return
	if not is_fighting() or wave == 1:
		return
	# enemy_defeated precedes the killing hit's combo_changed. Commit the result
	# after the physics tick so that the final strike counts toward the record.
	_victory_pending = true
	arena.camera_rig.focus_finisher(at)


func _seal_scroll() -> void:
	if _ink == null:
		return
	var sealed: InkScrollDoc = _ink.seal(_scroll_context_for_result())
	_sealed_scroll = sealed
	var rank := InkGallery.collect(sealed)
	menu.trial_earned_seals.clear()
	menu.trial_new_seals.clear()
	if _trial_active and sealed.victory:
		var earned := _evaluate_trial_seals(sealed)
		menu.trial_earned_seals = earned
		var info := ChallengeLedger.record_trial_result(_trial_id, sealed, earned)
		for key: Variant in info.get("new_seals", []):
			menu.trial_new_seals.append(StringName(key))
	elif sealed.victory and wave >= 10 and wave <= 13:
		# Three-Saint rush (wave 10 seals once, after the third boss) and solo
		# refights (waves 11-13): keep the local best time/score/preset per
		# bucket. The bucket is the sealed scroll's gallery_key, which
		# _scroll_context_for_result sets to boss_rush / boss_0..2 for these
		# waves; the ledger validates it and ignores defeats.
		ChallengeLedger.record_boss_result(StringName(sealed.gallery_key), sealed, ProgressionManager.active_preset_id)
	menu.set_ink_document(sealed, rank)


func _evaluate_trial_seals(doc: InkScrollDoc) -> Array[StringName]:
	var earned: Array[StringName] = []
	if not _trial_active or doc == null or not doc.victory:
		return earned
	earned.append(&"lin")
	if TrialLibrary.check_insight(_trial_id, arena):
		earned.append(&"wu")
	if doc.grade == InkScrollDoc.Grade.DIVINE:
		earned.append(&"shen")
	return earned


func _restore_trial_progression() -> void:
	if not _trial_active:
		return
	ProgressionManager.set_persistence_suspended(false)
	if not _trial_snapshot.is_empty():
		ProgressionManager.restore_full_state(_trial_snapshot)
	_trial_snapshot = {}
	_trial_active = false
	_trial_id = &""
	_trial_boot_pending = false
	_pending_trial_id = &""
	arena.stop_trial()
	menu.trial_id_view = &""
	menu.trial_earned_seals.clear()
	menu.trial_new_seals.clear()


func _request_trial_start(index: int) -> void:
	var tid := TrialLibrary.trial_id_at(index)
	if tid == &"":
		return
	_trial_select_last_index = index
	_pending_trial_id = tid
	_trial_boot_pending = true
	wave = 0
	_change(Page.BATTLE)


func _retry_current_trial() -> void:
	if not _trial_active:
		return
	_trial_boot_pending = true
	wave = 0
	_change(Page.BATTLE)


func _leave_trial_to_select() -> void:
	if _trial_active:
		_restore_trial_progression()
		_ink.clear()
	_open(Page.TRIAL_SELECT, _trial_select_last_index)


func _restore_training_progression() -> void:
	if not _training_active:
		return
	ProgressionManager.set_persistence_suspended(false)
	if not _training_snapshot.is_empty():
		ProgressionManager.restore_full_state(_training_snapshot)
	_training_snapshot = {}
	_training_active = false
	_training_id = &""
	_training_boot_pending = false
	_pending_training_id = &""
	_run_moon_id = &""
	arena.stop_training()
	menu.training_id_view = &""


func _request_training_start(index: int) -> void:
	var tid := TrainingLibrary.training_id_at(index)
	if tid == &"":
		return
	var tdef: Dictionary = TrainingLibrary.by_id(tid)
	if not TrainingLibrary.is_boss_unlocked(int(tdef.get("boss_kind", -1))):
		return
	_training_select_last_index = index
	_pending_training_id = tid
	_training_boot_pending = true
	wave = 0
	_change(Page.BATTLE)


func _retry_current_training() -> void:
	if not _training_active:
		return
	_training_boot_pending = true
	wave = 0
	_change(Page.BATTLE)


func _leave_training_to_select() -> void:
	if _training_active:
		_restore_training_progression()
		_ink.clear()
	_open(Page.TRAINING_SELECT, _training_select_last_index)


func _scroll_context_for_result() -> Dictionary:
	if _trial_active:
		var tdef := TrialLibrary.get_trial(_trial_id)
		if not tdef.is_empty():
			return {
				"title": String(tdef.get("full_title", "临帖")),
				"subtitle": "%s · %s" % [String(tdef.get("base_label", "")), String(tdef.get("tag", ""))],
				"outcome": menu.outcome,
				"victory": menu.outcome == "胜利",
				"mode_id": 0,
				"gallery_key": String(tdef.get("gallery_key", "")),
				"elapsed": menu.elapsed,
			}
	var title: String = ArenaMenu.MODES[wave] if wave >= 0 and wave < ArenaMenu.MODES.size() else "月夜演武"
	var subtitle := "月夜演武 · 自由演武"
	var gallery_key := ""
	match wave:
		9:
			var ch_def := ChapterLibrary.get_chapter(arena.active_chapter_id)
			if arena.active_chapter_id == &"chapter2":
				title = "%s · 二章墨卷" % String(ch_def.get("short_title", "霜烬古驿"))
				subtitle = String(ch_def.get("subtitle", "五关可玩骨架 · 霜烬古驿"))
			else:
				title = "%s · 首章墨卷" % String(ch_def.get("short_title", "月湖残亭"))
				subtitle = "三幕十五关 · 月湖试炼"
			gallery_key = String(ch_def.get("gallery_key", ""))
		10:
			title = "三圣连战 · 墨卷"
			subtitle = "铁岳 / 归羽 / 绯月"
			gallery_key = "boss_rush"
		11:
			title = "焚灯守 · 铁岳"
			subtitle = "三圣再战 · 焚灯断廊"
			gallery_key = "boss_0"
		12:
			title = "巡天鸦 · 归羽"
			subtitle = "三圣再战 · 巡天孤塔"
			gallery_key = "boss_1"
		13:
			title = "浪人剑圣 · 绯月"
			subtitle = "三圣再战 · 绯月剑圣殿"
			gallery_key = "boss_2"
		_:
			subtitle = "月夜演武 · 自由演武"
	return {
		"title": title,
		"subtitle": subtitle,
		"outcome": menu.outcome,
		"victory": menu.outcome == "胜利",
		"mode_id": wave,
		"gallery_key": gallery_key,
		"elapsed": menu.elapsed,
		# Wave 7: only wave 10 carries an edict; InkComposer reads this solely
		# for moon rushes, leaving every other scroll byte-identical.
		"moon_id": String(_run_moon_id) if wave == 10 else "",
		# Wave 11: true only when the duel finisher actually executed; the
		# composer appends the 「一闪」 seal + seed marker solely for true.
		"duel_finisher": _duel_finisher_done_for_scroll,
	}


func _export_ink_scroll(explicit_doc: InkScrollDoc = null) -> void:
	if _exporting:
		return
	var from_gallery := menu.page == Page.INK_GALLERY
	var doc := explicit_doc
	if doc == null:
		doc = menu.gallery_doc if from_gallery else menu.ink_doc
	if doc == null:
		if from_gallery:
			menu.gallery_note = "暂无可导出的墨卷"
		else:
			menu.ink_note = "暂无可导出的墨卷"
		menu.queue_redraw()
		return
	var prefix := doc.gallery_key if not doc.gallery_key.is_empty() else "practice"
	var path := "user://ink_scrolls/exports/%s_%s.png" % [prefix, doc.doc_id]
	if from_gallery:
		menu.gallery_note = "正在晕染墨卷…"
	else:
		menu.ink_note = "正在晕染墨卷…"
	menu.queue_redraw()
	_exporting = true
	var result: Dictionary = await InkExporter.export_png(arena, doc, path)
	_exporting = false
	var current_doc := menu.gallery_doc if from_gallery else menu.ink_doc
	if current_doc != doc:
		return
	if bool(result.get("ok", false)):
		var done_note := "已导出 PNG · %s" % ProjectSettings.globalize_path(path)
		if from_gallery:
			menu.gallery_note = done_note
		else:
			menu.ink_note = done_note
	else:
		var fail_note := "导出未完成 · %s" % String(result.get("error", "unknown"))
		if from_gallery:
			menu.gallery_note = fail_note
		else:
			menu.ink_note = fail_note
	menu.queue_redraw()


# --- Wave 11 胜负手「黑白一闪」-------------------------------------------------
# State machine owned here; see DuelFinisher for the tuned constants and
# U3 §1 for the spec. Entry evidence is deliberately narrow: only a landed
# flash_counter hit on the boss or a successful blade clash counts, so a
# whiffed counter / plain perfect dodge never starts the duel.

func _build_duel_overlay() -> void:
	var duel_layer := CanvasLayer.new()
	duel_layer.name = "DuelFinisherLayer"
	# Above HUD (5) and the impact grade (1), below this session layer (12)
	# so menus and the result scroll are never tinted.
	duel_layer.layer = 8
	duel_layer.process_mode = Node.PROCESS_MODE_ALWAYS
	add_child(duel_layer)
	_duel_rect = ColorRect.new()
	_duel_rect.name = "DuelBW"
	_duel_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_duel_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var mat := ShaderMaterial.new()
	mat.shader = preload("res://assets/shaders/duel_bw.gdshader")
	mat.set_shader_parameter("red_keep", DuelFinisher.RED_KEEP)
	mat.set_shader_parameter("bw_amount", 0.0)
	_duel_rect.material = mat
	_duel_rect.visible = false
	duel_layer.add_child(_duel_rect)


func _duel_set_bw(amount: float) -> void:
	if _duel_rect == null or not is_instance_valid(_duel_rect):
		return
	var peak: float = clampf(amount, 0.0, 1.0) * clampf(SettingsManager.flash_scale, 0.2, 1.0)
	_duel_rect.visible = peak > 0.001
	var mat := _duel_rect.material as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("bw_amount", peak)


func _reset_duel_run_flags() -> void:
	_duel_used_this_run = false
	_duel_finisher_done_for_scroll = false
	_duel_executed = false


func _duel_mode_eligible() -> bool:
	if _trial_active or arena == null:
		return false
	if wave == 9:
		return arena.chapter_active
	if wave >= 11 and wave <= 13:
		return arena.boss_rush_active
	if wave == 10:
		return arena.boss_rush_active and not arena.boss_rush_queue.is_empty() \
			and arena.boss_rush_index == arena.boss_rush_queue.size() - 1
	return false


func _duel_gate(boss: ChapterBoss) -> bool:
	if not SettingsManager.duel_finisher_enabled or _duel_used_this_run or _duel_active:
		return false
	if not is_fighting() or _victory_pending or _trial_active:
		return false
	if boss == null or boss.state == EnemyController.State.DEAD:
		return false
	if arena == null or arena.enemy_container == null or boss.get_parent() != arena.enemy_container:
		return false
	if not _duel_mode_eligible():
		return false
	if not DuelFinisher.is_last_phase(boss):
		return false
	var player: PlayerController = arena.player
	if player == null or player.state == PlayerController.State.DEAD:
		return false
	return DuelFinisher.hp_ratios_ok(boss.runtime.hp, boss.runtime.max_hp, player.runtime.hp, player.runtime.max_hp)


func _on_duel_hit_resolved(attacker: Node, target: Node, _effect: HitEffectData, move_id: StringName) -> void:
	if move_id != DuelFinisher.FLASH_COUNTER_MOVE:
		return
	if arena == null or attacker != arena.player or not (target is ChapterBoss):
		return
	if _duel_gate(target as ChapterBoss):
		_start_duel(target as ChapterBoss)


func _on_duel_blade_clashed(who: Node, enemy: Node, _world_pos: Vector2) -> void:
	if arena == null or who != arena.player or not (enemy is ChapterBoss):
		return
	if _duel_gate(enemy as ChapterBoss):
		_start_duel(enemy as ChapterBoss)


func _start_duel(boss: ChapterBoss) -> void:
	var player: PlayerController = arena.player
	_duel_active = true
	_duel_used_this_run = true
	_duel_executed = false
	_duel_frame = 0
	_duel_accum = 0.0
	_duel_boss = boss
	_duel_frozen_nodes.clear()
	# Entry clears any pending victory so the duel is the only settlement path.
	_victory_pending = false
	_duel_player_start_x = player.global_position.x
	_duel_boss_x = boss.global_position.x
	var side: float = 1.0 if _duel_player_start_x <= _duel_boss_x else -1.0
	var half_w: float = player.arena_half_width
	_duel_cross_end_x = clampf(_duel_boss_x + side * 72.0, -half_w + 36.0, half_w - 36.0)
	player.controls_locked = true
	if player.input_buffer != null:
		player.input_buffer.clear()
	player.velocity = Vector2.ZERO
	player.runtime.invuln_frames = maxi(player.runtime.invuln_frames, 6)
	player.set_physics_process(false)
	boss.velocity = Vector2.ZERO
	if boss.hurtbox != null:
		boss.hurtbox.set_vulnerable(false)
	boss.set_physics_process(false)
	for child: Node in arena.enemy_container.get_children():
		if child is EnemyController and child != boss:
			child.set_physics_process(false)
			_duel_frozen_nodes.append(child)
	if arena.projectile_container != null:
		for proj: Node in arena.projectile_container.get_children():
			proj.set_physics_process(false)
			_duel_frozen_nodes.append(proj)
	if arena.hazard_container != null:
		for hz: Node in arena.hazard_container.get_children():
			hz.set_physics_process(false)
			_duel_frozen_nodes.append(hz)
	if arena.bgm_player != null:
		arena.bgm_player.set_muffled(true)
	if arena.combat_audio != null:
		arena.combat_audio.play_clip(&"sword_draw", -9.0, 0.78)
	CombatDirector.begin_duel_slowmo(DuelFinisher.DUEL_TIME_SCALE)
	CombatDirector.duel_finisher_triggered.emit(boss, boss.global_position + Vector2(0.0, -48.0))
	_duel_set_bw(0.0)


func _tick_duel(dt: float) -> void:
	if not _duel_active:
		return
	if get_tree().paused:
		_cancel_duel(true)
		return
	_duel_accum += dt
	var step: float = 1.0 / 60.0
	while _duel_accum >= step and _duel_active:
		_duel_accum -= step
		_duel_frame += 1
		_duel_step_frame(_duel_frame)


func _duel_step_frame(frame: int) -> void:
	var player: PlayerController = arena.player if arena != null and is_instance_valid(arena) else null
	var boss: ChapterBoss = _duel_boss if (_duel_boss != null and is_instance_valid(_duel_boss)) else null
	if player != null:
		player.runtime.invuln_frames = maxi(player.runtime.invuln_frames, 6)
		player.velocity = Vector2.ZERO
	_duel_set_bw(DuelFinisher.bw_amount_at(frame))
	if player != null and boss != null and frame >= DuelFinisher.CROSS_START_FRAME and frame <= DuelFinisher.CROSS_END_FRAME:
		if frame == DuelFinisher.CROSS_START_FRAME:
			player.runtime.facing = 1 if _duel_cross_end_x >= _duel_boss_x else -1
			if player.animator != null:
				player.animator.set_facing(player.runtime.facing)
		var t: float = clampf(float(frame - DuelFinisher.CROSS_START_FRAME) / float(DuelFinisher.CROSS_END_FRAME - DuelFinisher.CROSS_START_FRAME), 0.0, 1.0)
		player.global_position.x = lerpf(_duel_player_start_x, _duel_cross_end_x, t * t * (3.0 - 2.0 * t))
	if frame == DuelFinisher.CLASH_FRAME and player != null and boss != null:
		var mid: Vector2 = (player.global_position + boss.global_position) * 0.5 + Vector2(0.0, -48.0)
		if arena.slash_vfx != null:
			arena.slash_vfx.spawn_judgement_burst(mid, player.get_facing())
		if arena.combat_audio != null:
			arena.combat_audio.play_clip(&"sword_draw", -1.5, 1.14)
	if (frame == DuelFinisher.CRACK_FRAME or frame == DuelFinisher.CRACK_SECOND_FRAME) and boss != null and arena.slash_vfx != null:
		var second: bool = frame == DuelFinisher.CRACK_SECOND_FRAME
		arena.slash_vfx.schedule_delayed_cut(
			boss.global_position + Vector2(0.0, -52.0), 1.35 if not second else 1.62,
			200.0 if second else 260.0, Color(1.0, 1.0, 0.96), Color(1.0, 0.24, 0.28),
			1 if _duel_cross_end_x >= _duel_boss_x else -1, 0.16 if second else 0.08, 7)
	if frame == DuelFinisher.EXECUTE_FRAME and boss != null:
		_duel_executed = true
		_duel_finisher_done_for_scroll = true
		boss.apply_duel_finisher()
	if frame >= DuelFinisher.TOTAL_FRAMES:
		_finish_duel()


func _finish_duel() -> void:
	_duel_cleanup(true)


func _cancel_duel(restore: bool) -> void:
	if not _duel_active:
		CombatDirector.end_duel_slowmo()
		return
	# Cancelling before the cross (F18) refunds the once-per-run charge;
	# after it the duel is committed and stays spent.
	if _duel_frame < DuelFinisher.CROSS_START_FRAME and not _duel_executed:
		_duel_used_this_run = false
	_duel_cleanup(restore)


func _duel_cleanup(restore: bool) -> void:
	_duel_active = false
	CombatDirector.end_duel_slowmo()
	_duel_set_bw(0.0)
	if arena == null or not is_instance_valid(arena):
		_duel_boss = null
		_duel_frozen_nodes.clear()
		return
	var player: PlayerController = arena.player
	if player != null and is_instance_valid(player):
		player.set_physics_process(true)
		player.reset_physics_interpolation()
		if restore:
			player.controls_locked = false
	if _duel_boss != null and is_instance_valid(_duel_boss):
		if _duel_boss.state != EnemyController.State.DEAD:
			_duel_boss.set_physics_process(true)
			if _duel_boss.hurtbox != null and restore:
				_duel_boss.hurtbox.set_vulnerable(true)
	for node: Node in _duel_frozen_nodes:
		if is_instance_valid(node):
			node.set_physics_process(true)
	_duel_frozen_nodes.clear()
	if restore and arena.bgm_player != null and menu.page == Page.BATTLE:
		arena.bgm_player.set_muffled(false)
	_duel_boss = null


func _finish(won: bool) -> void:
	if _training_active or (arena != null and arena.training_active):
		return
	_victory_pending = false
	menu.outcome = "胜利" if won else "败北"
	if won and wave == 5:
		menu.cleared = 3
	_finish_elapsed = 0
	_sheath_elapsed = -1.0
	arena.player.controls_locked = true
	arena.player.input_buffer.clear()
	_open(Page.FINISH)


func _tick_finish(dt: float) -> void:
	_finish_elapsed += dt
	if menu.outcome == "败北":
		if _finish_elapsed >= 0.85:
			_change(Page.RESULT)
		return
	var actor := arena.player
	if _sheath_elapsed < 0:
		# Allow hitstop, the attack's recovery and any aerial landing to complete.
		if _finish_elapsed >= 0.38 and actor.runtime.is_grounded and actor.state == PlayerController.State.IDLE:
			_sheath_elapsed = 0
			CombatDirector.play_cinematic_slowmo(0.74, 0.42)
			arena.combat_audio.play_clip(&"sword_draw", -9.0, 0.78)
		elif _finish_elapsed > 2.5:
			_change(Page.RESULT)
		return
	var previous := _sheath_elapsed
	_sheath_elapsed += dt
	_sword.pose(actor, clampf(_sheath_elapsed / 0.78, 0, 1))
	if previous < 0.65 and _sheath_elapsed >= 0.65:
		var guard := actor.global_position + Vector2(10 * actor.get_facing(), -52)
		arena.slash_vfx.spawn_glint_star(guard, Color.WHITE, Color("ffcf78"), 48, 0.22)
		arena.combat_audio.play_clip(&"sword_sheath", -2.5, 1.02)
	if _sheath_elapsed >= 1.02:
		_change(Page.RESULT)


func _push_back_target() -> void:
	_page_back_stack.append([menu.page, menu.selected])
	if menu.page not in [Page.SCROLL, Page.WORKSHOP, Page.SETTINGS]:
		_scroll_origin = menu.page
		_scroll_index = menu.selected


func _scroll() -> void:
	if menu.page == Page.SCROLL:
		_back()
		return
	_push_back_target()
	_open(Page.SCROLL)


func _workshop() -> void:
	if _trial_active or _training_active:
		return
	if menu.page == Page.WORKSHOP:
		_back()
		return
	_push_back_target()
	menu.ws_tab = 0
	menu.ws_row = 0
	menu.ws_col = 0
	_open(Page.WORKSHOP)


func _settings() -> void:
	if menu.page == Page.SETTINGS:
		_back()
		return
	_push_back_target()
	menu.settings_tab = 0
	menu.settings_row = 0
	menu.settings_capturing_action = &""
	menu.settings_notice = ""
	_open(Page.SETTINGS)


func _open_map_select() -> void:
	if menu.page in [Page.TITLE, Page.PAUSE]:
		_maps_origin_page = menu.page
		_maps_origin_index = 5 if menu.page == Page.TITLE else 0
	_open(Page.MAP_SELECT, ArenaMapLibrary.map_index(ArenaMapLibrary.get_selected_id()))


func _confirm_map_selection() -> void:
	if menu.page != Page.MAP_SELECT or menu.selected < 0 or menu.selected >= menu.options.size():
		return
	var map_id := StringName(String(menu.options[menu.selected][1]))
	if ArenaMapLibrary.select_map(map_id):
		arena.apply_selected_battlefield_map()
	_open(_maps_origin_page, _maps_origin_index)


func _handle_map_select_key(key: Key) -> void:
	if key in [KEY_ESCAPE, KEY_BACKSPACE]:
		_back()
	elif key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_UP, KEY_W, KEY_DOWN, KEY_S, KEY_M]:
		menu.navigate_map(key)
		menu.queue_redraw()
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]:
		_confirm_map_selection()


func _handle_ink_gallery_key(key: Key) -> void:
	if key in [KEY_ESCAPE, KEY_BACKSPACE]:
		_back()
	elif key in [KEY_UP, KEY_W]:
		menu.gallery_step_bucket(-1)
	elif key in [KEY_DOWN, KEY_S]:
		menu.gallery_step_bucket(1)
	elif key in [KEY_LEFT, KEY_A]:
		menu.gallery_step_entry(-1)
	elif key in [KEY_RIGHT, KEY_D]:
		menu.gallery_step_entry(1)
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE, KEY_J]:
		_gallery_share_current()
	elif key == KEY_K:
		_gallery_verify_clipboard()
	elif key == KEY_P:
		_export_ink_scroll()
	menu.queue_redraw()


func _gallery_share_current() -> void:
	if menu.gallery_doc == null:
		if menu.gallery_bucket_key() == InkShareCode.PRACTICE_KEY:
			menu.gallery_note = "自由演武不入藏 · 无卷可分享"
		else:
			menu.gallery_note = "暂无藏卷可分享"
		menu.queue_redraw()
		return
	var rank := menu.gallery_index + 1
	var enc := InkShareCode.encode(menu.gallery_doc, rank)
	if not bool(enc.get("ok", false)):
		menu.gallery_note = "分享码生成失败（%s）· 摘要码不含卷面" % String(enc.get("error", "corrupt"))
	else:
		var code := String(enc.get("code", ""))
		if DisplayServer.get_name() != "headless":
			DisplayServer.clipboard_set(code)
		menu.gallery_note = "%s · 摘要码不含卷面 · 本机已收藏 第 %d 席" % [InkShareCode.format_code(code), rank]
	menu.queue_redraw()


func _gallery_verify_clipboard() -> void:
	if DisplayServer.get_name() == "headless":
		menu.gallery_note = "剪贴板不可用 · 摘要码不含卷面"
		menu.queue_redraw()
		return
	var text := DisplayServer.clipboard_get()
	if text.strip_edges().is_empty():
		menu.gallery_note = "剪贴板为空 · 无可验摘要码"
		menu.queue_redraw()
		return
	var decoded := InkShareCode.decode(text)
	if not bool(decoded.get("ok", false)):
		menu.gallery_note = "验码失败（%s）· 摘要码不含卷面" % String(decoded.get("error", "corrupt"))
		menu.queue_redraw()
		return
	var bucket_idx := InkShareCode.bucket_index_of(String(decoded.get("bucket_key", "")))
	if bucket_idx < 0:
		menu.gallery_note = "验码失败（unknown_bucket）· 摘要码不含卷面"
		menu.queue_redraw()
		return
	menu.gallery_bucket = bucket_idx
	menu.load_gallery_bucket()
	var seed := int(decoded.get("seed", 0))
	var suffix := "-%08x" % seed
	var found := -1
	for i in range(menu.gallery_docs.size()):
		var cand := menu.gallery_docs[i] as InkScrollDoc
		if cand != null and (cand.seed == seed or cand.doc_id.ends_with(suffix)):
			found = i
			break
	var grade_label := String(InkScrollDoc.GRADE_LABELS[clampi(int(decoded.get("grade", 0)), 0, 3)])
	var elapsed_sec := int(decoded.get("elapsed_sec", 0))
	var summary := "摘要码 · %s · 卷分 %d %s · 用时 %02d:%02d" % [menu.gallery_bucket_label(), int(decoded.get("score", 0)), grade_label, elapsed_sec / 60, elapsed_sec % 60]
	if found >= 0:
		menu.gallery_index = found
		menu._apply_gallery_current()
		menu.gallery_note = "%s · 本机已收藏 第 %d 席" % [summary, found + 1]
	else:
		menu.gallery_note = "%s · 本机未收藏此卷" % summary
	menu.queue_redraw()


func _back() -> void:
	match menu.page:
		Page.SCROLL, Page.WORKSHOP, Page.SETTINGS:
			if _page_back_stack.is_empty():
				_open(_scroll_origin, _scroll_index)
			else:
				var back_target = _page_back_stack.pop_back()
				_open(int(back_target[0]), int(back_target[1]))
		Page.PAUSE:
			_open(Page.BATTLE)
		Page.MODES:
			_open(Page.TITLE, 1)
		Page.BOSS_RUSH:
			_open(Page.TITLE, 3)
		Page.TRAINING_SELECT:
			_open(Page.BOSS_RUSH, 5)
		Page.TRIAL_SELECT:
			_open(Page.TITLE, 4)
		Page.INK_GALLERY:
			_ink_gallery_last_bucket = menu.gallery_bucket
			_open(Page.TITLE, 9)
		Page.RESULT:
			_change(Page.TITLE)
		Page.QUIT:
			_open(Page.TITLE, 10)
		Page.MAP_SELECT:
			_open(_maps_origin_page, _maps_origin_index)


func _accept() -> void:
	if menu.page == Page.SCROLL:
		_back()
		return
	if menu.page == Page.TRIAL_SELECT:
		_request_trial_start(menu.selected)
		return
	if menu.page == Page.TRAINING_SELECT:
		_request_training_start(menu.selected)
		return
	if menu.options.is_empty():
		return
	var action: String = menu.options[menu.selected][1]
	match action:
		"resume", "back":
			_back()
		"challenge":
			_change(Page.BATTLE, 5)
		"chapter":
			_change(Page.BATTLE, 9)
		"chapter1":
			menu.selected_chapter_id = &"chapter1"
			_change(Page.BATTLE, 9)
		"chapter2":
			menu.selected_chapter_id = &"chapter2"
			_change(Page.BATTLE, 9)
		"boss_select":
			_open(Page.BOSS_RUSH)
		"training_select":
			_open(Page.TRAINING_SELECT, _training_select_last_index)
		"training_exit":
			_leave_training_to_select()
		"training_locked":
			pass
		"map_select":
			_open_map_select()
		"trial_select":
			if _trial_active:
				_leave_trial_to_select()
			else:
				_open(Page.TRIAL_SELECT, _trial_select_last_index)
		"trial_retry":
			_retry_current_trial()
		"moon_cycle":
			_moon_id = MoonLibrary.next_selection(_moon_id)
			menu.moon_selection = _moon_id
			if menu.selected >= 0 and menu.selected < menu.options.size():
				menu.options[menu.selected][0] = "月令 · %s" % MoonLibrary.selection_label(_moon_id)
			menu.queue_redraw()
		"boss_rush":
			_run_moon_id = MoonLibrary.moon_id_for(_moon_id)
			arena.moon_rule = MoonLibrary.resolve_for_selection(_moon_id)
			_change(Page.BATTLE, 10)
		"boss_solo_0":
			_run_moon_id = &""
			_change(Page.BATTLE, 11)
		"boss_solo_1":
			_run_moon_id = &""
			_change(Page.BATTLE, 12)
		"boss_solo_2":
			_run_moon_id = &""
			_change(Page.BATTLE, 13)
		"modes":
			_open(Page.MODES)
		"scroll":
			_scroll()
		"workshop":
			_workshop()
		"settings":
			_settings()
		"ink_gallery":
			menu.gallery_bucket = _ink_gallery_last_bucket
			_open(Page.INK_GALLERY)
		"retry":
			if _training_active:
				_retry_current_training()
			elif _trial_active:
				_retry_current_trial()
			else:
				_change(Page.BATTLE)
		"record":
			menu.outcome = "演武录"
			_change(Page.RESULT)
		"title":
			_change(Page.TITLE)
		"quit":
			_open(Page.QUIT)
		"exit":
			get_tree().quit()
		_:
			if action.is_valid_int():
				_change(Page.BATTLE, action.to_int())


func _input(event: InputEvent) -> void:
	if event is InputEventJoypadButton or (event is InputEventJoypadMotion and absf(event.axis_value) > 0.4):
		CombatDirector.set_input_device(&"gamepad")
	elif event is InputEventKey or event is InputEventMouseButton:
		CombatDirector.set_input_device(&"keyboard")
	if not is_fighting():
		get_viewport().set_input_as_handled()
	if _transition > 0 or _victory_pending:
		return
	if menu.page == Page.SETTINGS and menu.settings_capturing_action != &"":
		if event is InputEventKey and event.pressed and not event.echo:
			var raw_key: Key = event.keycode if event.keycode != KEY_NONE else event.physical_keycode
			var target_action: StringName = menu.settings_capturing_action
			if raw_key == KEY_ESCAPE:
				menu.settings_capturing_action = &""
				menu.settings_notice = "已取消改键"
			else:
				var old_label := SettingsManager.get_action_key_label(target_action)
				var conflict_action := SettingsManager.find_action_for_key(raw_key, target_action)
				if SettingsManager.rebind_action(target_action, raw_key):
					menu.settings_capturing_action = &""
					var new_label := SettingsManager.get_action_key_label(target_action)
					if conflict_action != &"":
						menu.settings_notice = "已绑定为 %s（与【%s】互换为 %s）" % [new_label, SettingsManager.get_action_label(conflict_action), old_label]
					else:
						menu.settings_notice = "已将【%s】绑定为 %s" % [SettingsManager.get_action_label(target_action), new_label]
					if arena.combat_hud != null:
						arena.combat_hud.queue_redraw()
				else:
					menu.settings_notice = "系统保留键不可绑定，请按其他按键或 Esc 取消"
			menu.queue_redraw()
			return
		elif event is InputEventJoypadButton and event.pressed and event.button_index in [JOY_BUTTON_B, JOY_BUTTON_START]:
			menu.settings_capturing_action = &""
			menu.settings_notice = "已取消改键"
			menu.queue_redraw()
			return
		elif event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
			menu.settings_capturing_action = &""
			menu.settings_notice = "已取消改键"
			menu.queue_redraw()
			return
		return
	var key := KEY_NONE
	if event is InputEventKey and event.pressed and not event.echo:
		key = event.keycode
	elif event is InputEventJoypadButton and event.pressed:
		match event.button_index:
			JOY_BUTTON_START: key = KEY_ESCAPE
			JOY_BUTTON_BACK: key = KEY_TAB
			JOY_BUTTON_B: key = KEY_BACKSPACE
			JOY_BUTTON_A: key = KEY_ENTER
			JOY_BUTTON_DPAD_UP: key = KEY_UP
			JOY_BUTTON_DPAD_DOWN: key = KEY_DOWN
			JOY_BUTTON_DPAD_LEFT: key = KEY_LEFT
			JOY_BUTTON_DPAD_RIGHT: key = KEY_RIGHT
			JOY_BUTTON_LEFT_SHOULDER: key = KEY_PAGEUP
			JOY_BUTTON_RIGHT_SHOULDER: key = KEY_PAGEDOWN
			JOY_BUTTON_Y: key = KEY_G # Wave 11 workshop toggle (wave-1 battle only; elsewhere a no-op)
	elif event is InputEventJoypadMotion and event.axis == (JOY_AXIS_LEFT_X if menu.page == Page.RESULT else JOY_AXIS_LEFT_Y):
		if absf(event.axis_value) < 0.35:
			_stick_held = false
		elif not _stick_held and absf(event.axis_value) > 0.65:
			_stick_held = true
			key = KEY_UP if event.axis_value < 0 else KEY_DOWN
	elif event is InputEventMouseMotion and not is_fighting():
		menu.hover(event.position)
		return
	elif event is InputEventMouseButton and is_fighting() and workshop_panel_open and is_workshop_active() \
			and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		if arena.combat_hud != null:
			arena.combat_hud.workshop_click(event.position, false)
		get_viewport().set_input_as_handled()
		return
	elif event is InputEventMouseButton and is_fighting() and workshop_panel_open and is_workshop_active() \
			and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
		if arena.combat_hud != null:
			arena.combat_hud.workshop_click(event.position, true)
		get_viewport().set_input_as_handled()
		return
	elif event is InputEventMouseButton and not is_fighting():
		if menu.page == Page.WORKSHOP:
			if event.pressed and event.button_index in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT]:
				var res := menu.workshop_click(event.position, event.button_index == MOUSE_BUTTON_RIGHT)
				if res == &"close":
					_back()
				elif res == &"hero_pack":
					arena.player.apply_hero_pack(CustomComboManager.hero_pack_id, false)
			get_viewport().set_input_as_handled()
			return
		if menu.page == Page.SETTINGS:
			if event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
				var sres := menu.settings_click(event.position, arena)
				if sres == &"close":
					_back()
				elif sres != &"" and arena.combat_hud != null:
					arena.combat_hud.queue_redraw()
			elif event.pressed and event.button_index == MOUSE_BUTTON_RIGHT:
				_back()
			return
		if menu.page == Page.INK_GALLERY:
			if event.button_index == MOUSE_BUTTON_RIGHT:
				if _right_click and not event.pressed:
					_right_click = false
					_handle_ink_gallery_key(KEY_BACKSPACE)
				else:
					_right_click = event.pressed
			elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
				if menu.gallery_click(event.position) == &"share":
					_gallery_share_current()
			return
		if event.button_index == MOUSE_BUTTON_RIGHT:
			# Wait for release so holding Back never charges a heavy attack on resume.
			if _right_click and not event.pressed:
				key = KEY_BACKSPACE
			_right_click = event.pressed
		elif event.button_index == MOUSE_BUTTON_LEFT and event.pressed:
			if menu.page == Page.FINISH or menu.hover(event.position):
				key = KEY_ENTER
	if key == KEY_NONE:
		return
	if menu.page == Page.FINISH:
		if key in [KEY_ENTER, KEY_ESCAPE, KEY_SPACE]:
			_change(Page.RESULT)
		elif key in [KEY_R, KEY_F5]:
			if _trial_active:
				_retry_current_trial()
			else:
				_change(Page.BATTLE)
		return
	if menu.page == Page.WORKSHOP:
		_handle_workshop_key(key)
		get_viewport().set_input_as_handled()
		return
	if menu.page == Page.SETTINGS:
		_handle_settings_key(key)
		get_viewport().set_input_as_handled()
		return
	if menu.page == Page.MAP_SELECT:
		_handle_map_select_key(key)
		get_viewport().set_input_as_handled()
		return
	if menu.page == Page.INK_GALLERY:
		_handle_ink_gallery_key(key)
		get_viewport().set_input_as_handled()
		return
	if key == KEY_P and menu.page in [Page.RESULT, Page.INK_GALLERY]:
		_export_ink_scroll()
		return
	# Wave 11 workshop: ahead of the combat-bound early return so Up/Down (aim
	# keys) can navigate while the panel is open; G/arrows are only consumed in
	# a fighting wave-1 battle, everything else falls through to combat input.
	if is_workshop_active() and is_fighting() and _handle_workshop_battle_key(key):
		get_viewport().set_input_as_handled()
		return
	var combat_bound := is_fighting() and SettingsManager.find_action_for_key(key) != &""
	if key == KEY_M and menu.page in [Page.TITLE, Page.PAUSE]:
		_open_map_select()
	elif key in [KEY_C, KEY_T] and not _trial_active and menu.page in [Page.TITLE, Page.PAUSE, Page.BATTLE, Page.SCROLL]:
		_workshop()
	elif key == SettingsManager.get_bound_key(&"cycle_item") and is_fighting():
		var next_item := ProgressionManager.cycle_item(1, true)
		var imeta := ProgressionManager.get_item_meta(next_item)
		var cat_lbl := "一次性场景奇物" if imeta.get("category", &"core") == &"drop" else ("首领专属道具" if imeta.get("category", &"core") == &"boss" else "常备道具")
		CombatDirector.wave_status_changed.emit(
			"切换道具 · %s (×%d)" % [String(imeta.get("name", "")), ProgressionManager.get_item_charges(next_item)],
			"%s · %s" % [cat_lbl, String(imeta.get("tag", ""))],
			imeta.get("color", Color("54f0a8"))
		)
	elif combat_bound:
		return
	elif key in [KEY_C, KEY_T] and not _trial_active and menu.page in [Page.TITLE, Page.PAUSE, Page.BATTLE, Page.SCROLL]:
		_workshop()
	elif key == KEY_V and is_fighting():
		var next_pack := CustomComboManager.cycle_hero_pack(1)
		arena.player.apply_hero_pack(next_pack, true)
		CombatDirector.wave_status_changed.emit(
			"动作包切换",
			String(CustomComboManager.HERO_PACK_LABELS.get(next_pack, "")),
			Color(0.36, 0.94, 1.0)
		)
	elif key in [KEY_F6, KEY_BRACKETRIGHT, KEY_BRACKETLEFT] and menu.page in [Page.TITLE, Page.MODES, Page.PAUSE, Page.BATTLE, Page.RESULT] and arena.bgm_player != null:
		var delta_dir := -1 if key == KEY_BRACKETLEFT else 1
		var next_bgm := arena.bgm_player.cycle_track(delta_dir)
		menu.queue_redraw()
		if is_fighting():
			CombatDirector.wave_status_changed.emit(
				"♪ 切换配乐（已锁定）",
				arena.bgm_player.get_track_label(next_bgm),
				Color(0.95, 0.84, 0.50)
			)
	elif key == KEY_F7 and menu.page in [Page.TITLE, Page.MODES, Page.PAUSE, Page.BATTLE, Page.RESULT] and arena.bgm_player != null:
		var muted := not arena.bgm_player.is_muted
		SettingsManager.set_bgm_muted(muted, arena.bgm_player)
		menu.queue_redraw()
		if is_fighting():
			CombatDirector.wave_status_changed.emit(
				"♪ 配乐已静音" if muted else "♪ 配乐已恢复",
				"按 F7 随时开关 · 按 F6 / [ ] 切换 7 首配乐",
				Color(0.75, 0.84, 0.94) if muted else Color(0.95, 0.84, 0.50)
			)
	elif key >= KEY_1 and key <= KEY_9 and not _trial_active and menu.page in [Page.TITLE, Page.MODES]:
		_change(Page.BATTLE, key - KEY_1 + 1)
	elif key in [KEY_R, KEY_F5] and menu.page in [Page.PAUSE, Page.BATTLE, Page.RESULT]:
		if _training_active:
			_retry_current_training()
		elif _trial_active:
			_retry_current_trial()
		else:
			_change(Page.BATTLE)
	elif key == KEY_TAB and menu.page in [Page.TITLE, Page.PAUSE, Page.BATTLE, Page.SCROLL]:
		_scroll()
	elif is_fighting():
		if key != KEY_ESCAPE:
			return
		_open(Page.PAUSE)
	elif key in [KEY_ESCAPE, KEY_BACKSPACE]:
		_back()
	elif menu.page == Page.RESULT and key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		menu.navigate(-1 if key in [KEY_LEFT, KEY_A] else 1)
	elif menu.page == Page.TITLE and menu.selected < menu.options.size() and String(menu.options[menu.selected][1]) == "chapter" and key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D]:
		menu.selected_chapter_id = ChapterLibrary.cycle_chapter(menu.selected_chapter_id, -1 if key in [KEY_LEFT, KEY_A] else 1)
		menu.sync_title_chapter_option()
		menu.queue_redraw()
	elif key in [KEY_UP, KEY_W, KEY_DOWN, KEY_S]:
		menu.navigate(-1 if key in [KEY_UP, KEY_W] else 1)
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		_accept()
	get_viewport().set_input_as_handled()


func _handle_workshop_key(key: Key) -> void:
	if key in [KEY_ESCAPE, KEY_C, KEY_T]:
		_back()
		return
	if key == KEY_TAB:
		menu.ws_tab = posmod(menu.ws_tab + 1, 3)
		menu.ws_row = 0
		menu.ws_col = 0
		menu.clear_workshop_hover()
		menu.queue_redraw()
		return
	# Quick-cycle I (Tactical Item) / O (Unlocked Boss Ultimate) from anywhere in Workshop!
	if key == SettingsManager.get_bound_key(&"skill_i"):
		menu.ws_tab = 0
		menu.ws_row = 0
		menu.ws_col = 0
		menu.clear_workshop_hover()
		ProgressionManager.cycle_item(1)
		menu.queue_redraw()
		return
	if key == SettingsManager.get_bound_key(&"skill_o"):
		menu.ws_tab = 0
		menu.ws_row = 0
		menu.ws_col = 1
		menu.clear_workshop_hover()
		ProgressionManager.cycle_ultimate(1)
		menu.queue_redraw()
		return

	if menu.ws_tab == 1:
		# Tab 1: 3-Row Item Bag & Boss Relics (Row 0: 4 Core, Row 1: 3 Scene Drops, Row 2: 3 Boss Relics)
		var row_sizes := [ProgressionManager.CORE_ITEMS.size(), ProgressionManager.DROP_ITEMS.size(), ProgressionManager.BOSS_ITEMS.size()]
		if key in [KEY_UP, KEY_W]:
			menu.ws_row = posmod(menu.ws_row - 1, 3)
			menu.ws_col = clampi(menu.ws_col, 0, row_sizes[menu.ws_row] - 1)
			menu.queue_redraw()
			return
		if key in [KEY_DOWN, KEY_S]:
			menu.ws_row = posmod(menu.ws_row + 1, 3)
			menu.ws_col = clampi(menu.ws_col, 0, row_sizes[menu.ws_row] - 1)
			menu.queue_redraw()
			return
		var row_list: Array[StringName] = ProgressionManager.CORE_ITEMS if menu.ws_row == 0 else (ProgressionManager.DROP_ITEMS if menu.ws_row == 1 else ProgressionManager.BOSS_ITEMS)
		match key:
			KEY_LEFT, KEY_A:
				menu.ws_col = posmod(menu.ws_col - 1, row_list.size())
			KEY_RIGHT, KEY_D:
				menu.ws_col = posmod(menu.ws_col + 1, row_list.size())
			KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_SPACE:
				ProgressionManager.set_equipped_item(row_list[clampi(menu.ws_col, 0, row_list.size() - 1)])
		menu.queue_redraw()
		return

	if menu.ws_tab == 0:
		if key in [KEY_UP, KEY_W]:
			menu.ws_row = posmod(menu.ws_row - 1, 5)
			menu.ws_col = clampi(menu.ws_col, 0, 1 if menu.ws_row == 0 else 3)
			menu.clear_workshop_hover()
			menu.queue_redraw()
			return
		if key in [KEY_DOWN, KEY_S]:
			menu.ws_row = posmod(menu.ws_row + 1, 5)
			menu.ws_col = clampi(menu.ws_col, 0, 1 if menu.ws_row == 0 else 3)
			menu.clear_workshop_hover()
			menu.queue_redraw()
			return
		var preset_idx := -1
		match key:
			KEY_1, KEY_KP_1:
				preset_idx = 0
			KEY_2, KEY_KP_2:
				preset_idx = 1
			KEY_3, KEY_KP_3:
				preset_idx = 2
		if preset_idx >= 0:
			menu.clear_workshop_hover()
			ProgressionManager.apply_build_preset(ProgressionManager.PRESET_ORDER[preset_idx])
			menu.queue_redraw()
			return
		if key == KEY_R:
			menu.clear_workshop_hover()
			ProgressionManager.respec_tree()
			menu.queue_redraw()
			return
		if menu.ws_row == 0:
			menu.clear_workshop_hover()
			match key:
				KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D:
					menu.ws_col = 1 - clampi(menu.ws_col, 0, 1)
				KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_SPACE:
					if menu.ws_col == 0:
						ProgressionManager.cycle_item(1)
					else:
						ProgressionManager.cycle_ultimate(1)
				KEY_K, KEY_BACKSPACE:
					if menu.ws_col == 0:
						ProgressionManager.cycle_item(-1)
					else:
						ProgressionManager.cycle_ultimate(-1)
			menu.queue_redraw()
			return
		# Rows 1..4: 4 branches x 4 tiers Martial Skill Tree (including Tier 4 Keystones)
		var bi := clampi(menu.ws_row - 1, 0, 3)
		var branch_id: StringName = ProgressionManager.BRANCH_ORDER[bi]
		var nodes: Array = ProgressionManager.BRANCH_NODES[branch_id]
		menu.clear_workshop_hover()
		match key:
			KEY_LEFT, KEY_A:
				menu.ws_col = posmod(menu.ws_col - 1, 4)
			KEY_RIGHT, KEY_D:
				menu.ws_col = posmod(menu.ws_col + 1, 4)
			KEY_ENTER, KEY_KP_ENTER, KEY_J, KEY_SPACE:
				var nid: StringName = nodes[clampi(menu.ws_col, 0, nodes.size() - 1)]
				ProgressionManager.activate_tree_node(nid)
		menu.queue_redraw()
		return

	# Tab 1: Custom Combo Builder & Hero Action Pack
	if key in [KEY_UP, KEY_W]:
		menu.ws_row = posmod(menu.ws_row - 1, 5)
		menu.ws_col = 0
		menu.queue_redraw()
		return
	if key in [KEY_DOWN, KEY_S]:
		menu.ws_row = posmod(menu.ws_row + 1, 5)
		menu.ws_col = 0
		menu.queue_redraw()
		return
	if menu.ws_row == 0:
		if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_ENTER, KEY_KP_ENTER, KEY_J]:
			CustomComboManager.cycle_preset(-1 if key in [KEY_LEFT, KEY_A] else 1)
			menu.queue_redraw()
		return
	if menu.ws_row == 1:
		if key in [KEY_LEFT, KEY_A, KEY_RIGHT, KEY_D, KEY_ENTER, KEY_KP_ENTER, KEY_J]:
			CustomComboManager.cycle_hero_pack(-1 if key in [KEY_LEFT, KEY_A] else 1)
			arena.player.apply_hero_pack(CustomComboManager.hero_pack_id, false)
			menu.queue_redraw()
		return

	var ci := clampi(menu.ws_row - 2, 0, 2)
	var cid: StringName = CustomComboManager.CHAIN_ORDER[ci]
	var chain := CustomComboManager.get_editable_chain(cid)
	var max_col := mini(chain.size(), CustomComboManager.MAX_CHAIN_STEPS - 1)
	if chain.size() < CustomComboManager.MAX_CHAIN_STEPS:
		max_col = chain.size()

	match key:
		KEY_LEFT, KEY_A:
			menu.ws_col = posmod(menu.ws_col - 1, max_col + 1)
		KEY_RIGHT, KEY_D:
			menu.ws_col = posmod(menu.ws_col + 1, max_col + 1)
		KEY_ENTER, KEY_KP_ENTER, KEY_J:
			if menu.ws_col >= chain.size():
				CustomComboManager.add_slot(cid)
				menu.ws_col = CustomComboManager.get_editable_chain(cid).size() - 1
			else:
				CustomComboManager.cycle_slot_move(cid, menu.ws_col, 1)
		KEY_K, KEY_SPACE:
			if menu.ws_col < chain.size():
				CustomComboManager.toggle_slot_input(cid, menu.ws_col)
		KEY_EQUAL, KEY_KP_ADD:
			if CustomComboManager.add_slot(cid):
				menu.ws_col = CustomComboManager.get_editable_chain(cid).size() - 1
		KEY_DELETE, KEY_BACKSPACE, KEY_MINUS, KEY_KP_SUBTRACT:
			if CustomComboManager.remove_slot(cid, menu.ws_col):
				menu.ws_col = mini(menu.ws_col, CustomComboManager.get_editable_chain(cid).size() - 1)
		KEY_R:
			CustomComboManager.reset_chain(cid)
			menu.ws_col = 0
	menu.queue_redraw()


func _handle_settings_key(key: Key) -> void:
	if key in [KEY_ESCAPE, KEY_BACKSPACE]:
		_back()
		return
	if key in [KEY_TAB, KEY_PAGEDOWN]:
		menu.settings_tab = posmod(menu.settings_tab + 1, 3)
		menu.settings_row = 0
		menu.settings_notice = ""
		menu.queue_redraw()
		return
	if key == KEY_PAGEUP:
		menu.settings_tab = posmod(menu.settings_tab - 1, 3)
		menu.settings_row = 0
		menu.settings_notice = ""
		menu.queue_redraw()
		return
	if key == KEY_R:
		SettingsManager.reset_defaults(arena)
		menu.settings_notice = "已恢复全部默认设置"
		if arena.combat_hud != null:
			arena.combat_hud.queue_redraw()
		menu.queue_redraw()
		return
	if key in [KEY_F6, KEY_BRACKETLEFT, KEY_BRACKETRIGHT] and arena.bgm_player != null:
		arena.bgm_player.cycle_track(-1 if key == KEY_BRACKETLEFT else 1)
		menu.queue_redraw()
		return
	if key == KEY_F7 and arena.bgm_player != null:
		SettingsManager.set_bgm_muted(not SettingsManager.bgm_muted, arena.bgm_player)
		menu.queue_redraw()
		return

	var row_count := menu.settings_row_count()
	if key in [KEY_UP, KEY_W]:
		menu.settings_row = posmod(menu.settings_row - 1, row_count)
		menu.queue_redraw()
		return
	if key in [KEY_DOWN, KEY_S]:
		menu.settings_row = posmod(menu.settings_row + 1, row_count)
		menu.queue_redraw()
		return

	var step := 0
	var activate := false
	if key in [KEY_LEFT, KEY_A]:
		step = -1
	elif key in [KEY_RIGHT, KEY_D]:
		step = 1
	elif key in [KEY_ENTER, KEY_KP_ENTER, KEY_SPACE]:
		activate = true
	else:
		return

	menu.settings_notice = ""
	if menu.settings_tab == 0:
		match menu.settings_row:
			0:
				if step != 0:
					SettingsManager.set_master_volume(SettingsManager.master_volume + float(step) * 0.1, arena.bgm_player)
			1:
				if step != 0:
					SettingsManager.set_bgm_volume(SettingsManager.bgm_volume + float(step) * 0.1, arena.bgm_player)
			2:
				if step != 0:
					SettingsManager.set_sfx_volume(SettingsManager.sfx_volume + float(step) * 0.1, arena.bgm_player)
			3:
				if step != 0 or activate:
					SettingsManager.set_bgm_muted(not SettingsManager.bgm_muted, arena.bgm_player)
			4:
				if step != 0 or activate:
					menu.toggle_bgm_auto()
	elif menu.settings_tab == 1:
		var dir := step if step != 0 else 1
		match menu.settings_row:
			0:
				SettingsManager.step_display_mode(dir)
			1:
				SettingsManager.set_vsync_enabled(not SettingsManager.vsync_enabled)
			2:
				SettingsManager.step_shake_scale(dir)
			3:
				SettingsManager.step_flash_scale(dir)
			4:
				SettingsManager.set_show_fps(not SettingsManager.show_fps)
			5:
				SettingsManager.set_show_combo_guide_default(not SettingsManager.show_combo_guide_default)
			6:
				SettingsManager.set_show_hitboxes_default(not SettingsManager.show_hitboxes_default)
			7:
				SettingsManager.step_joy_deadzone(dir)
			8:
				SettingsManager.set_reduce_motion(not SettingsManager.reduce_motion)
			9:
				SettingsManager.set_show_alignment_band_default(not SettingsManager.show_alignment_band_default)
	else:
		if menu.settings_row < 3:
			var dir := step if step != 0 else 1
			match menu.settings_row:
				0:
					SettingsManager.step_input_buffer_frames(dir, arena)
				1:
					SettingsManager.step_hitstop_scale(dir)
				2:
					SettingsManager.set_rumble_enabled(not SettingsManager.rumble_enabled)
		else:
			var idx := menu.settings_row - 3
			if step != 0:
				var sibling := idx ^ 1
				if sibling >= 0 and sibling < SettingsManager.KEYBIND_ORDER.size():
					menu.settings_row = 3 + sibling
			elif activate and idx >= 0 and idx < SettingsManager.KEYBIND_ORDER.size():
				menu.settings_capturing_action = SettingsManager.KEYBIND_ORDER[idx]

	if arena.combat_hud != null:
		arena.combat_hud.queue_redraw()
	menu.queue_redraw()
