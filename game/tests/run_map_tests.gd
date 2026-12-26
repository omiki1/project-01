extends Node

## Headless regression suite for the selectable dynamic battlefield atlas.
## Run: godot --headless --fixed-fps 60 --path game res://tests/MapTestRunner.tscn

const Page := ArenaMenu.Page
const MAIN_SCENE := "res://scenes/combat_arena/CombatArena.tscn"

var checks := 0
var failures := 0
var _had_cfg := false
var _original_cfg := PackedByteArray()
var _cfg_path := ""


func _ready() -> void:
	_run.call_deferred()


func _check(condition: bool, label: String) -> void:
	checks += 1
	if condition:
		print("[PASS] ", label)
	else:
		failures += 1
		push_error("[FAIL] " + label)


func _frames(count: int) -> void:
	for _i in range(count):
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
	event.physical_keycode = code
	_tap(event)


func _load_as_texture(path: String) -> Texture2D:
	if not ResourceLoader.exists(path):
		return null
	var res: Resource = load(path)
	return res as Texture2D


func _backup_config() -> void:
	_cfg_path = ProjectSettings.globalize_path(ArenaMapLibrary.CONFIG_PATH)
	_had_cfg = FileAccess.file_exists(_cfg_path)
	_original_cfg = FileAccess.get_file_as_bytes(_cfg_path) if _had_cfg else PackedByteArray()
	DirAccess.remove_absolute(_cfg_path)


func _restore_config() -> void:
	if _cfg_path.is_empty():
		return
	if _had_cfg:
		var f := FileAccess.open(_cfg_path, FileAccess.WRITE)
		if f != null:
			f.store_buffer(_original_cfg)
			f.close()
	else:
		DirAccess.remove_absolute(_cfg_path)


func _run() -> void:
	seed(20261226) # Fixed seed: storm/weather randomness stays reproducible run-to-run.
	_backup_config()
	ChallengeLedger.reset_for_tests()
	_test_registry()
	_test_persistence()
	await _test_title_and_pause_ui()
	_test_logging_and_cleanup()
	print("Map checks: %d passed, %d failed" % [checks - failures, failures])
	_restore_config()
	get_tree().quit(1 if failures else 0)


func _test_registry() -> void:
	ArenaMapLibrary.reset_for_tests()
	_check(ArenaMapLibrary.DEFAULT_MAP_ID == &"moonlake", "Registry keeps the original moonlit arena as default")
	_check(ArenaMapLibrary.MAP_ORDER.size() == 4, "Atlas exposes four selectable maps (original + three new)")
	_check(ArenaMapLibrary.MAP_ORDER == [&"moonlake", &"mistveil", &"emberfall", &"stormspire"], "Atlas order is default -> bamboo mist -> maple embers -> thunderstorm")
	var titles: Dictionary = {}
	var previews: Dictionary = {}
	var custom_count := 0
	var weather_modes: Array[int] = []
	for i in range(ArenaMapLibrary.MAP_ORDER.size()):
		var map_id: StringName = ArenaMapLibrary.MAP_ORDER[i]
		var def := ArenaMapLibrary.get_map(map_id)
		_check(StringName(def.get("id", &"")) == map_id and int(def.get("index", -1)) == i, "Map %s has consistent id and grid index" % map_id)
		_check(not String(def.get("title", "")).is_empty() and not String(def.get("subtitle", "")).is_empty(), "Map %s provides title and subtitle" % map_id)
		_check(String(def.get("desc", "")).length() >= 40 and (def.get("features", []) as Array).size() == 3, "Map %s has editorial description and three dynamic-weather highlights" % map_id)
		_check(not String(def.get("source", "")).is_empty(), "Map %s records its source line" % map_id)
		titles[String(def["title"])] = true
		previews[String(def["preview"])] = true
		var preview := _load_as_texture(String(def["preview"]))
		_check(preview != null and preview.get_width() == 632 and preview.get_height() == 316, "Map %s loads its 2:1 pixel-art selector preview" % map_id)
		var weather_mode := int(def.get("weather_mode", 0))
		weather_modes.append(weather_mode)
		if bool(def.get("is_custom", false)):
			custom_count += 1
			_check(weather_mode in [1, 2, 3], "Custom map %s selects one implemented weather shader mode" % map_id)
			for asset_name in ["sky", "deck", "pavilion", "lantern"]:
				var tex := _load_as_texture(ArenaMapLibrary.theme_asset(map_id, asset_name))
				_check(tex != null and tex.get_width() >= 800 and tex.get_height() >= 700, "Custom map %s has processed %s texture" % [map_id, asset_name])
			var sky := _load_as_texture(ArenaMapLibrary.theme_asset(map_id, "sky"))
			_check(sky != null and sky.get_width() == 1920 and sky.get_height() == 1080, "Custom map %s supplies a 1920x1080 painted backdrop" % map_id)
		else:
			_check(weather_mode == 0 and not bool(def.get("is_custom", true)), "Default map %s stays on the untouched original renderer" % map_id)
	_check(titles.size() == 4 and previews.size() == 4, "Every selectable map has distinct title and preview art")
	_check(custom_count == 3 and weather_modes == [0, 1, 2, 3], "Three new maps wire distinct weather modes while default stays zero")
	_check(ArenaMapLibrary.FAIR_NOTE.contains("判定") and ArenaMapLibrary.FAIR_NOTE.contains("数值"), "Atlas contract states that only visuals change and combat rules stay fair")
	_check(not ArenaMapLibrary.select_map(&"not_a_map") and ArenaMapLibrary.get_selected_id() == &"moonlake", "Unknown map id is rejected without disturbing selection")
	_check(ArenaMapLibrary.cycle_map(1) == &"mistveil" and ArenaMapLibrary.cycle_map(-1) == &"moonlake", "Atlas cycling wraps across registered maps")
	_check(ArenaMapLibrary.cycle_map(-1) == &"stormspire", "Atlas cycling wraps backwards")


func _test_persistence() -> void:
	DirAccess.remove_absolute(_cfg_path)
	ArenaMapLibrary.reset_for_tests()
	ArenaMapLibrary._loaded = false
	ArenaMapLibrary._persistence_enabled = true
	ArenaMapLibrary.ensure_loaded()
	_check(ArenaMapLibrary.get_selected_id() == ArenaMapLibrary.DEFAULT_MAP_ID, "Fresh install defaults to Moonlit Lake")
	_check(ArenaMapLibrary.select_map(&"emberfall"), "Selecting a downloaded-art theme succeeds")
	_check(FileAccess.file_exists(_cfg_path), "Selection is persisted in user://battlefield_map.cfg")
	# Simulate an application relaunch: clear RAM state then reload from config.
	ArenaMapLibrary.selected_id = ArenaMapLibrary.DEFAULT_MAP_ID
	ArenaMapLibrary._loaded = false
	ArenaMapLibrary.ensure_loaded()
	_check(ArenaMapLibrary.get_selected_id() == &"emberfall", "Persisted battlefield choice survives a simulated relaunch")
	_check(not ArenaMapLibrary.select_map(&"no_such_theme") and ArenaMapLibrary.get_selected_id() == &"emberfall", "Rejected selection preserves the persisted choice")
	# Unknown map id hand-edited into the cfg falls back to the default map on reload.
	var bad_cfg := ConfigFile.new()
	bad_cfg.set_value(ArenaMapLibrary.CONFIG_SECTION, ArenaMapLibrary.CONFIG_KEY, "no_such_theme")
	bad_cfg.save(_cfg_path)
	ArenaMapLibrary.selected_id = &"emberfall"
	ArenaMapLibrary._loaded = false
	ArenaMapLibrary.ensure_loaded()
	_check(ArenaMapLibrary.get_selected_id() == ArenaMapLibrary.DEFAULT_MAP_ID, "Unknown map id in cfg falls back to default Moonlit Lake on reload")
	# Unreadable cfg is quarantined to .corrupt instead of being silently overwritten.
	var garbage := FileAccess.open(_cfg_path, FileAccess.WRITE)
	garbage.store_string("[battlefield]\nselected_map=\"unterminated")
	garbage.close()
	ArenaMapLibrary.selected_id = &"mistveil"
	ArenaMapLibrary._loaded = false
	ArenaMapLibrary.ensure_loaded()
	_check(
		ArenaMapLibrary.get_selected_id() == ArenaMapLibrary.DEFAULT_MAP_ID
		and not FileAccess.file_exists(_cfg_path)
		and FileAccess.file_exists(_cfg_path + ".corrupt"),
		"Corrupt battlefield cfg is quarantined to .corrupt and reload falls back to Moonlit Lake"
	)
	DirAccess.remove_absolute(_cfg_path + ".corrupt")
	# Keep the rest of the suite and real user profiles free from test writes.
	ArenaMapLibrary.reset_for_tests()
	_check(ArenaMapLibrary.get_selected_id() == &"moonlake", "Test reset restores the default without touching saved profiles")


func _test_title_and_pause_ui() -> void:
	var tree := get_tree()
	CustomComboManager.reset_for_tests()
	ProgressionManager.reset_for_tests()
	InkGallery.reset_for_tests()
	ArenaMapLibrary.reset_for_tests()
	# Mount the real arena scene as a child (same startup surface as the game).
	var arena := (load(MAIN_SCENE) as PackedScene).instantiate() as CombatArena
	add_child(arena)
	if arena.session == null:
		arena.open_frontend()
	await _frames(2)
	if arena == null or arena.session == null:
		_check(false, "Main scene mounts CombatArena and ArenaSession for atlas tests")
		return
	var menu := arena.session.menu
	var actor := arena.player
	var grid := arena.arena_grid
	var backdrop := grid.map_backdrop

	_check(tree.paused and menu.page == Page.TITLE, "Title opens paused with original menu flow")
	_check(menu.options.size() == 11 and menu.options[4][1] == "trial_select" and menu.options[5][1] == "map_select", "Title menu adds 临帖 at index 4 and keeps 战场舆图 at index 5")
	_check(menu.options[0][1] == "challenge" and menu.options[2][1] == "chapter" and menu.options[3][1] == "boss_select" and menu.options[6][1] == "scroll" and menu.options[7][1] == "workshop" and menu.options[8][1] == "settings" and menu.options[9][1] == "ink_gallery" and menu.options[10][1] == "quit", "Existing title actions and latest Settings/Ink Gallery/Quit actions keep their relative order after 临帖 insertion")

	# Open the atlas by keyboard exactly as a player would.
	for _i in range(5):
		_key(KEY_DOWN)
	_check(menu.selected == 5, "Title navigation reaches the 战场舆图 entry")
	_key(KEY_ENTER)
	_check(menu.page == Page.MAP_SELECT and menu.options.size() == 4 and menu.selected == 0, "Enter opens the four-map atlas focused on the current map")
	_check(tree.paused and not menu._map_previews.is_empty(), "Atlas is paused and caches all preview textures before drawing")
	_key(KEY_DOWN)
	_check(menu.selected == 2, "Atlas grid navigation DOWN moves to the row below")
	_key(KEY_RIGHT)
	_check(menu.selected == 3, "Atlas grid navigation RIGHT moves across columns")
	_key(KEY_UP)
	_check(menu.selected == 1, "Atlas grid navigation UP preserves the column")
	_key(KEY_LEFT)
	_check(menu.selected == 0, "Atlas grid navigation LEFT wraps within the row")
	_key(KEY_DOWN)
	_key(KEY_LEFT)
	_check(menu.selected == 3, "Atlas grid navigation wraps horizontally without leaving the grid")
	# Pointer hover resolves card 2 directly (emberfall is index 2).
	var pointer := menu._origin() + menu._map_card_rect(2).get_center()
	_check(menu.hover(pointer) and menu.selected == 2, "Pointer hover selects the hovered atlas card")
	_key(KEY_ENTER)
	_check(menu.page == Page.TITLE and menu.selected == 5 and tree.paused, "Confirming a map returns to the title with atlas entry still focused")
	_check(ArenaMapLibrary.get_selected_id() == &"emberfall", "Confirming the hovered atlas card equips 绯枫古社")
	_check(backdrop.visible and backdrop.theme_id == &"emberfall" and grid._sky_layer.visible and not grid._lake.visible, "Equipped custom map hides the original lake and enables dynamic backdrop + sky")
	_check(int(grid._sky_material.get_shader_parameter("weather_mode")) == 2, "Emberfall theme binds its ember weather shader mode")

	# Start the original free-practice flow with the chosen map active.
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_UP)
	_key(KEY_UP)
	_check(menu.selected == 1, "Title focus returns to 自由演武")
	_key(KEY_ENTER)
	_check(menu.page == Page.MODES and menu.options[0][1] == "1", "自由演武 still opens on wooden-dummy practice")
	_key(KEY_ENTER)
	await _frames(36)
	_check(arena.session.is_fighting() and not tree.paused and arena.session.wave == 1, "Practice starts normally with a custom battlefield selected")
	_check(backdrop.visible and backdrop.theme_id == &"emberfall" and backdrop._deck_tex != null and backdrop._pavilion_tex != null and backdrop._lantern_tex != null, "Live arena draws themed deck, pillars and lanterns with ember palette")
	_check(arena.enemy_container.get_child_count() == 1 and actor.runtime.hp == 100, "Custom theme leaves practice wave composition and player stats untouched")
	var clock_before := backdrop._time
	var ember_x_before := float(backdrop._embers[0]["x"])
	var firefly_count := backdrop._embers.size()
	await _frames(32)
	_check(backdrop._time > clock_before + 0.3, "Ember weather clock advances in live practice")
	_check(not is_equal_approx(float(backdrop._embers[0]["x"]), ember_x_before) and firefly_count == 68, "Rising embers drift between frames under live combat")
	var shader_clock := float(grid._sky_material.get_shader_parameter("anim_time"))
	_check(shader_clock > 0.3 and absf(shader_clock - backdrop._time) < 0.25, "Sky shader receives the paused-aware weather clock")

	# Pause -> M -> map select -> storm map -> confirm -> pause -> resume. Fight must be preserved.
	var enemy_before: Node = arena.enemy_container.get_child(0)
	var hp_before := actor.runtime.hp
	var wave_before := arena.session.wave
	var kills_before := menu.kills
	_key(KEY_ESCAPE)
	await _frames(1)
	_check(menu.page == Page.PAUSE and tree.paused, "Esc pauses practice as before")
	_check(menu.options.size() == 7 and menu.options[0][1] == "resume" and menu.options[4][1] == "settings" and menu.options[5][1] == "record" and menu.options[6][1] == "title", "Pause keeps its latest seven practice actions; map switching stays a dedicated M shortcut")
	_key(KEY_M)
	_check(menu.page == Page.MAP_SELECT and menu.selected == 2, "M opens battlefield atlas from pause focused on the equipped ember map")
	_key(KEY_M)
	_check(menu.selected == 3, "M cycles atlas selection while the map page is open")
	_key(KEY_ENTER)
	_check(menu.page == Page.PAUSE and menu.selected == 0 and ArenaMapLibrary.get_selected_id() == &"stormspire", "Confirming from pause equips 雷雨塔顶 and returns to 继续战斗")
	_check(backdrop.theme_id == &"stormspire" and int(grid._sky_material.get_shader_parameter("weather_mode")) == 3, "Mid-run map swap retargets backdrop and storm sky shader without reloading the room")
	_check(actor.runtime.hp == hp_before and arena.enemy_container.get_child(0) == enemy_before and arena.session.wave == wave_before and menu.kills == kills_before, "Map swap keeps the same live enemy, wave, HP and score")
	_key(KEY_ENTER)
	await _frames(2)
	_check(arena.session.is_fighting() and not tree.paused, "Enter on 继续战斗 rejoins the same fight")
	await _frames(4)
	_check(arena.enemy_container.get_child(0) == enemy_before and actor.runtime.hp == hp_before, "Resuming after a live theme swap keeps combat state intact")
	var storm_frames := 0
	for _i in range(160):
		if backdrop._strike_count >= 1 and backdrop._flash > 0.35:
			break
		storm_frames += 1
		await _frames(1)
	_check(backdrop._strike_count >= 1 and backdrop._flash > 0.0, "Stormspire triggers live branching lightning during combat")
	_check(backdrop._bolts.size() >= 1 and backdrop._rain.size() == 126, "Stormspire spawns lightning channels and all near/far rain layers")
	var shader_flash := float(grid._sky_material.get_shader_parameter("lightning_flash"))
	_check(shader_flash > 0.01, "Live lightning flash reaches the sky shader uniform")

	# Direct theme sweep verifies each presentation and the clean default fallback.
	_key(KEY_ESCAPE)
	await _frames(1)
	var live_enemy_after := arena.enemy_container.get_child(0)
	var live_hp_after := actor.runtime.hp
	for map_id: StringName in ArenaMapLibrary.MAP_ORDER:
		_check(ArenaMapLibrary.select_map(map_id), "Atlas can equip %s in memory" % map_id)
		arena.apply_selected_battlefield_map()
		var def := ArenaMapLibrary.get_map(map_id)
		if bool(def.get("is_custom", false)):
			_check(backdrop.visible and backdrop.theme_id == map_id and grid._sky_layer.visible and not grid._lake.visible, "%s applies sky, themed deck and backdrop while original lake is hidden" % map_id)
			_check(int(grid._sky_material.get_shader_parameter("weather_mode")) == int(def["weather_mode"]), "%s shader mode matches registry" % map_id)
			_check(backdrop._deck_tex != null and backdrop._pavilion_tex != null and backdrop._lantern_tex != null, "%s loads all themed prop textures" % map_id)
		else:
			_check(not backdrop.visible and not grid._sky_layer.visible and grid._lake.visible, "Default map restores untouched original lake/grid renderer")
			_check(int(grid._sky_material.get_shader_parameter("weather_mode")) == 0 and grid._biome_crimson_mood == 0.0, "Default map neutralizes custom weather and crimson grading")
		_check(arena.enemy_container.get_child(0) == live_enemy_after and actor.runtime.hp == live_hp_after and arena.session.wave == wave_before, "%s theme sweep leaves combatants and HP untouched" % map_id)
	_check(backdrop._fireflies.is_empty() or backdrop.theme_id == &"stormspire", "Weather particles reinitialize only for the active scene theme")
	_check(backdrop._rain.size() == 126 and backdrop._fireflies.is_empty() and backdrop._embers.is_empty(), "Theme switch replaces mist/ember particle sets with storm rain")
	# R9 photosensitivity gate: flash_scale 0 zeroes the storm sky uniform.
	var flash_before := SettingsManager.flash_scale
	SettingsManager.set_flash_scale(0.0)
	arena.apply_selected_battlefield_map()
	_check(is_equal_approx(float(grid._sky_material.get_shader_parameter("flash_scale")), 0.0) and is_equal_approx(backdrop._flash_gate(), 0.0), "flash_scale 0 gates the storm sky shader uniform and backdrop flash to zero")
	SettingsManager.set_flash_scale(flash_before)
	arena.apply_selected_battlefield_map()

	# Re-select the bamboo mist and verify chapter rooms inherit the selected environment.
	_check(ArenaMapLibrary.select_map(&"mistveil"), "Atlas can re-equip 雾涧竹影 after the sweep")
	arena.apply_selected_battlefield_map()
	arena.load_chapter_room(0, false)
	arena.session._open(Page.BATTLE)
	_check(arena.chapter_active and arena.chapter_room_index == 0 and backdrop.visible and backdrop.theme_id == &"mistveil" and int(grid._sky_material.get_shader_parameter("weather_mode")) == 1, "Chapter 1 rooms also inherit the selected 雾涧竹影 sky and deck")
	_check(backdrop._fireflies.size() == 30 and backdrop._drizzle.size() == 32, "Mistveil initializes drifting fog fireflies and dew drizzle")
	_check(arena.current_room.room_title.contains("月湖残桥") and arena.enemy_container.get_child_count() == 0, "Mistveil chapter room keeps authored geometry and zero-enemy opening")
	var firefly_x := float(backdrop._fireflies[0]["x"])
	await _frames(30)
	_check(backdrop._time > 0.3 and not is_equal_approx(float(backdrop._fireflies[0]["x"]), firefly_x), "Mistveil spirit motes move while exploring chapter room")

	# Finish cleanly even if a sub-check failed.
	ArenaMapLibrary.reset_for_tests()
	arena.apply_selected_battlefield_map()
	tree.paused = false
	arena.queue_free()
	await _frames(1)


func _test_logging_and_cleanup() -> void:
	# This suite never writes selector configuration after the persistence test.
	_check(not ArenaMapLibrary._persistence_enabled, "Atlas persistence remains suppressed after tests")
	ArenaMapLibrary.reset_for_tests()
