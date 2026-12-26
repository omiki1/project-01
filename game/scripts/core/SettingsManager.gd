class_name SettingsManager
extends RefCounted

## Persisted user settings for Project-01 (Audio buses, Display & Feedback, Combat Feel & Keybinds).
## Saves to user://settings.json outside headless/test-isolated runs and applies changes live.

const SAVE_PATH := "user://settings.json"
const BGM_BUS_NAME := "BGM"
const SFX_BUS_NAME := "SFX"

const DISPLAY_MODE_LABELS: Array[String] = ["窗口", "无边框全屏", "独占全屏"]
const SHAKE_PRESETS: Array[float] = [0.0, 0.5, 1.0, 1.3]
const FLASH_PRESETS: Array[float] = [0.0, 0.35, 0.70, 1.0]
const JOY_DEADZONE_PRESETS: Array[float] = [0.10, 0.20, 0.35]
const INPUT_BUFFER_PRESETS: Array[int] = [6, 10, 14]
const HITSTOP_PRESETS: Array[float] = [0.0, 0.6, 1.0]

const KEYBIND_ORDER: Array[StringName] = [
	&"move_left",
	&"move_right",
	&"jump",
	&"attack_light",
	&"attack_heavy",
	&"dash",
	&"skill_i",
	&"skill_o",
	&"cycle_item",
]

const DEFAULT_KEYBINDS: Dictionary = {
	&"move_left": KEY_A,
	&"move_right": KEY_D,
	&"jump": KEY_SPACE,
	&"attack_light": KEY_J,
	&"attack_heavy": KEY_K,
	&"dash": KEY_L,
	&"skill_i": KEY_I,
	&"skill_o": KEY_O,
	&"cycle_item": KEY_Q,
}

const KEYBIND_META: Dictionary = {
	&"move_left": {"label": "向左移动", "icon": &"move"},
	&"move_right": {"label": "向右移动", "icon": &"move"},
	&"jump": {"label": "跳跃 / 追击", "icon": &"jump"},
	&"attack_light": {"label": "轻斩", "icon": &"light"},
	&"attack_heavy": {"label": "重斩 / 挑空", "icon": &"heavy"},
	&"dash": {"label": "闪避 / 瞬闪", "icon": &"dash"},
	&"skill_i": {"label": "使用道具", "icon": &"item"},
	&"skill_o": {"label": "首领必杀技", "icon": &"ult"},
	&"cycle_item": {"label": "切换道具", "icon": &"cycle"},
	&"aim_up": {"label": "纵深上移", "icon": &"move"},
	&"aim_down": {"label": "纵深下移", "icon": &"move"},
}

## Secondary keys kept intact on movement/dash unless another tracked action claims them.
const SECONDARY_KEYS: Dictionary = {
	&"move_left": [KEY_LEFT],
	&"move_right": [KEY_RIGHT],
	&"dash": [KEY_SHIFT],
}

## Fixed depth-axis keys from project.godot (aim_up/aim_down). Not rebindable
## through KEYBIND_ORDER, but a primary bind must never silently claim them.
const AIM_KEYS: Dictionary = {
	&"aim_up": [KEY_W, KEY_UP],
	&"aim_down": [KEY_S, KEY_DOWN],
}

static var _test_isolated: bool = false
static var _loaded: bool = false

# Tab 0: 音频与声道
static var master_volume: float = 1.0
static var bgm_volume: float = 0.8
static var sfx_volume: float = 0.9
static var bgm_muted: bool = false

# Tab 1: 画面与反馈
static var display_mode: int = 0
static var vsync_enabled: bool = true
static var shake_scale: float = 1.0
static var flash_scale: float = 1.0
static var joy_deadzone: float = 0.20
static var reduce_motion: bool = false
static var show_fps: bool = false
static var show_combo_guide_default: bool = false
static var show_hitboxes_default: bool = false
# Wave 11 胜负手「黑白一闪」switch (no settings UI row this round; toggled via
# this persisted flag / setter). Off = behavior identical to before Wave 11.
static var duel_finisher_enabled: bool = true
static var show_alignment_band_default: bool = true

# Tab 2: 手感与键位
static var input_buffer_frames: int = 10
static var hitstop_scale: float = 1.0
static var rumble_enabled: bool = true
static var keybinds: Dictionary = {}
static var last_save_error: Error = OK
static var save_error_notice: String = ""
static var _last_saved_json: String = ""


static func _init_default_values() -> void:
	master_volume = 1.0
	bgm_volume = 0.8
	sfx_volume = 0.9
	bgm_muted = false
	display_mode = 0
	vsync_enabled = true
	shake_scale = 1.0
	flash_scale = 1.0
	joy_deadzone = 0.20
	reduce_motion = false
	show_fps = false
	show_combo_guide_default = false
	show_hitboxes_default = false
	duel_finisher_enabled = true
	show_alignment_band_default = true
	input_buffer_frames = 10
	hitstop_scale = 1.0
	rumble_enabled = true
	keybinds = DEFAULT_KEYBINDS.duplicate()


static func reset_for_tests() -> void:
	_test_isolated = true
	_loaded = true
	last_save_error = OK
	save_error_notice = ""
	_last_saved_json = ""
	_init_default_values()
	apply_audio(null)
	apply_input_map()


static func ensure_loaded() -> void:
	if _loaded:
		if keybinds.is_empty():
			keybinds = DEFAULT_KEYBINDS.duplicate()
		return
	_loaded = true
	_init_default_values()
	if _test_isolated or DisplayServer.get_name() == "headless":
		return
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed: Variant = JSON.parse_string(f.get_as_text())
	f.close()
	if parsed is Dictionary:
		deserialize_from_dict(parsed as Dictionary)


static func save_settings() -> Error:
	if _test_isolated or DisplayServer.get_name() == "headless":
		return OK
	var json_text := JSON.stringify(serialize_to_dict(), "  ")
	# Skip rewrites when nothing changed (repeated slider steps at a limit
	# re-enter the setters); the value in memory is already live either way.
	if json_text == _last_saved_json:
		last_save_error = OK
		save_error_notice = ""
		return OK
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		last_save_error = FileAccess.get_open_error()
		if last_save_error == OK:
			last_save_error = ERR_CANT_OPEN
		save_error_notice = "设置保存失败 · %s（设置已即时生效，请检查权限后重试）" % error_string(last_save_error)
		push_warning("SettingsManager: %s" % save_error_notice)
		return last_save_error
	var stored_ok := f.store_string(json_text)
	f.close()
	if not stored_ok:
		last_save_error = ERR_FILE_CANT_WRITE
		save_error_notice = "设置保存失败 · %s（设置已即时生效，请检查权限后重试）" % error_string(last_save_error)
		push_warning("SettingsManager: %s" % save_error_notice)
		return last_save_error
	_last_saved_json = json_text
	last_save_error = OK
	save_error_notice = ""
	return OK


static func serialize_to_dict() -> Dictionary:
	ensure_loaded()
	var kb_out: Dictionary = {}
	for action: StringName in KEYBIND_ORDER:
		kb_out[String(action)] = int(get_bound_key(action))
	return {
		"master_volume": master_volume,
		"bgm_volume": bgm_volume,
		"sfx_volume": sfx_volume,
		"bgm_muted": bgm_muted,
		"display_mode": display_mode,
		"vsync_enabled": vsync_enabled,
		"shake_scale": shake_scale,
		"flash_scale": flash_scale,
		"joy_deadzone": joy_deadzone,
		"reduce_motion": reduce_motion,
		"show_fps": show_fps,
		"show_combo_guide_default": show_combo_guide_default,
		"show_hitboxes_default": show_hitboxes_default,
		"duel_finisher_enabled": duel_finisher_enabled,
		"show_alignment_band_default": show_alignment_band_default,
		"input_buffer_frames": input_buffer_frames,
		"hitstop_scale": hitstop_scale,
		"rumble_enabled": rumble_enabled,
		"keybinds": kb_out,
	}


static func deserialize_from_dict(d: Dictionary) -> void:
	_loaded = true
	_init_default_values()
	master_volume = clampf(float(d.get("master_volume", 1.0)), 0.0, 1.0)
	bgm_volume = clampf(float(d.get("bgm_volume", 0.8)), 0.0, 1.0)
	sfx_volume = clampf(float(d.get("sfx_volume", 0.9)), 0.0, 1.0)
	bgm_muted = bool(d.get("bgm_muted", false))
	display_mode = clampi(int(d.get("display_mode", 0)), 0, 2)
	vsync_enabled = bool(d.get("vsync_enabled", true))
	shake_scale = _nearest_preset_float(float(d.get("shake_scale", 1.0)), SHAKE_PRESETS)
	flash_scale = _nearest_preset_float(float(d.get("flash_scale", 1.0)), FLASH_PRESETS)
	joy_deadzone = _nearest_preset_float(float(d.get("joy_deadzone", 0.20)), JOY_DEADZONE_PRESETS)
	reduce_motion = bool(d.get("reduce_motion", false))
	show_fps = bool(d.get("show_fps", false))
	show_combo_guide_default = bool(d.get("show_combo_guide_default", false))
	show_hitboxes_default = bool(d.get("show_hitboxes_default", false))
	duel_finisher_enabled = bool(d.get("duel_finisher_enabled", true))
	show_alignment_band_default = bool(d.get("show_alignment_band_default", true))
	input_buffer_frames = _nearest_preset_int(int(d.get("input_buffer_frames", 10)), INPUT_BUFFER_PRESETS)
	hitstop_scale = _nearest_preset_float(float(d.get("hitstop_scale", 1.0)), HITSTOP_PRESETS)
	rumble_enabled = bool(d.get("rumble_enabled", true))

	var raw_kb: Variant = d.get("keybinds", null)
	if raw_kb is Dictionary:
		var kb_dict := raw_kb as Dictionary
		var parsed_kb: Dictionary = {}
		var used_keys: Dictionary = {}
		for action: StringName in KEYBIND_ORDER:
			var raw_val: Variant = kb_dict.get(String(action), kb_dict.get(action, null))
			if raw_val != null:
				var k: Key = int(raw_val) as Key
				if _is_valid_bind_key(k) and not used_keys.has(k) and find_secondary_action_for_key(k, action) == &"":
					parsed_kb[action] = k
					used_keys[k] = true
		keybinds.clear()
		for action: StringName in KEYBIND_ORDER:
			if parsed_kb.has(action):
				keybinds[action] = parsed_kb[action]
			else:
				var def_k: Key = int(DEFAULT_KEYBINDS[action]) as Key
				if not used_keys.has(def_k):
					keybinds[action] = def_k
					used_keys[def_k] = true
				else:
					for fallback_action: StringName in KEYBIND_ORDER:
						var fk: Key = int(DEFAULT_KEYBINDS[fallback_action]) as Key
						if not used_keys.has(fk):
							keybinds[action] = fk
							used_keys[fk] = true
							break


static func scale_hitstop(raw_frames: int) -> int:
	if raw_frames <= 0 or hitstop_scale <= 0.01:
		return 0
	return maxi(1, int(round(float(raw_frames) * hitstop_scale)))


static func ensure_audio_buses() -> void:
	if AudioServer.get_bus_index(BGM_BUS_NAME) < 0:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, BGM_BUS_NAME)
		AudioServer.set_bus_send(idx, &"Master")
	if AudioServer.get_bus_index(SFX_BUS_NAME) < 0:
		AudioServer.add_bus()
		var idx := AudioServer.bus_count - 1
		AudioServer.set_bus_name(idx, SFX_BUS_NAME)
		AudioServer.set_bus_send(idx, &"Master")


static func apply_audio(bgm_player: Node = null) -> void:
	ensure_audio_buses()
	var master_idx := AudioServer.get_bus_index("Master")
	if master_idx >= 0:
		AudioServer.set_bus_volume_db(master_idx, linear_to_db(clampf(master_volume, 0.0001, 1.0)))
		AudioServer.set_bus_mute(master_idx, master_volume <= 0.001)
	var bgm_idx := AudioServer.get_bus_index(BGM_BUS_NAME)
	if bgm_idx >= 0:
		AudioServer.set_bus_volume_db(bgm_idx, linear_to_db(clampf(bgm_volume, 0.0001, 1.0)))
		AudioServer.set_bus_mute(bgm_idx, bgm_muted or bgm_volume <= 0.001)
	var sfx_idx := AudioServer.get_bus_index(SFX_BUS_NAME)
	if sfx_idx >= 0:
		AudioServer.set_bus_volume_db(sfx_idx, linear_to_db(clampf(sfx_volume, 0.0001, 1.0)))
		AudioServer.set_bus_mute(sfx_idx, sfx_volume <= 0.001)
	if bgm_player != null and "is_muted" in bgm_player:
		bgm_player.set("is_muted", bgm_muted)


static func apply_display() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var target_mode := DisplayServer.WINDOW_MODE_WINDOWED
	if display_mode == 1:
		target_mode = DisplayServer.WINDOW_MODE_FULLSCREEN
	elif display_mode == 2:
		target_mode = DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN
	if DisplayServer.window_get_mode() != target_mode:
		DisplayServer.window_set_mode(target_mode)
	var vsync_mode := DisplayServer.VSYNC_ENABLED if vsync_enabled else DisplayServer.VSYNC_DISABLED
	if DisplayServer.window_get_vsync_mode() != vsync_mode:
		DisplayServer.window_set_vsync_mode(vsync_mode)


static func apply_input_map() -> void:
	ensure_loaded()
	var bound_set: Dictionary = {}
	for action: StringName in KEYBIND_ORDER:
		bound_set[get_bound_key(action)] = action

	for action: StringName in KEYBIND_ORDER:
		if not InputMap.has_action(action):
			continue
		var existing: Array[InputEvent] = InputMap.action_get_events(action)
		for ev: InputEvent in existing:
			if ev is InputEventKey:
				InputMap.action_erase_event(action, ev)
		var bound_key: Key = get_bound_key(action)
		var primary_ev := InputEventKey.new()
		primary_ev.physical_keycode = bound_key
		primary_ev.keycode = bound_key
		InputMap.action_add_event(action, primary_ev)

		var secondary_list: Array = SECONDARY_KEYS.get(action, [])
		for raw_sec: Variant in secondary_list:
			var sec_key: Key = int(raw_sec) as Key
			if sec_key == bound_key:
				continue
			if bound_set.has(sec_key):
				continue
			var sec_ev := InputEventKey.new()
			sec_ev.physical_keycode = sec_key
			sec_ev.keycode = sec_key
			InputMap.action_add_event(action, sec_ev)
	_apply_joy_deadzone()


## Pushes joy_deadzone onto every InputMap action that carries a joypad
## event (motion or button); keyboard-only actions keep their deadzone.
static func _apply_joy_deadzone() -> void:
	for action: StringName in InputMap.get_actions():
		for ev: InputEvent in InputMap.action_get_events(action):
			if ev is InputEventJoypadMotion or ev is InputEventJoypadButton:
				InputMap.action_set_deadzone(action, joy_deadzone)
				break


static func _is_valid_bind_key(k: Key) -> bool:
	if k == KEY_NONE or k == KEY_UNKNOWN:
		return false
	# Keys the session layer intercepts ahead of (or alongside) combat binds:
	# Esc/Tab/Enter/Bksp navigation, PgUp/PgDn settings tabs, C/T workshop,
	# R retry+reset, H combo guide, M map, P result export, V hero pack,
	# [ ] BGM cycle, F1-F12 debug/BGM, 1-9 wave + workshop presets.
	# Space/J and WASD/arrows stay bindable on purpose: they are shipped
	# defaults (jump/attack_light/move/aim) and ArenaSession gives live
	# combat binds priority while fighting (combat_bound early-return).
	if k in [KEY_ESCAPE, KEY_TAB, KEY_ENTER, KEY_KP_ENTER, KEY_BACKSPACE, KEY_PAGEUP, KEY_PAGEDOWN, KEY_C, KEY_T, KEY_R, KEY_H, KEY_M, KEY_P, KEY_V, KEY_BRACKETLEFT, KEY_BRACKETRIGHT]:
		return false
	if k >= KEY_F1 and k <= KEY_F12:
		return false
	if k >= KEY_1 and k <= KEY_9:
		return false
	if k >= KEY_KP_1 and k <= KEY_KP_9:
		return false
	return true


static func find_secondary_action_for_key(k: Key, exclude_action: StringName = &"") -> StringName:
	for action: StringName in SECONDARY_KEYS.keys():
		if action != exclude_action and k in (SECONDARY_KEYS[action] as Array):
			return action
	for action: StringName in AIM_KEYS.keys():
		if action != exclude_action and k in (AIM_KEYS[action] as Array):
			return action
	return &""


static func find_action_for_key(k: Key, exclude_action: StringName = &"") -> StringName:
	ensure_loaded()
	for action: StringName in KEYBIND_ORDER:
		if action != exclude_action and get_bound_key(action) == k:
			return action
	return find_secondary_action_for_key(k, exclude_action)


static func rebind_action(action: StringName, new_key: Key) -> bool:
	ensure_loaded()
	if not (action in KEYBIND_ORDER):
		return false
	if not _is_valid_bind_key(new_key):
		return false
	var old_key: Key = get_bound_key(action)
	if old_key == new_key:
		return true
	# Secondary/aim keys cannot be swapped (they are not primary binds);
	# reject instead of silently double-triggering the other action.
	if find_secondary_action_for_key(new_key, action) != &"":
		return false
	var conflict: StringName = find_action_for_key(new_key, action)
	if conflict != &"":
		keybinds[conflict] = old_key
	keybinds[action] = new_key
	apply_input_map()
	save_settings()
	return true


static func get_bound_key(action: StringName) -> Key:
	if keybinds.is_empty():
		keybinds = DEFAULT_KEYBINDS.duplicate()
	var val: Variant = keybinds.get(action, DEFAULT_KEYBINDS.get(action, KEY_NONE))
	return int(val) as Key


static func get_action_label(action: StringName) -> String:
	var meta: Dictionary = KEYBIND_META.get(action, {})
	return String(meta.get("label", String(action)))


static func get_action_icon(action: StringName) -> StringName:
	var meta: Dictionary = KEYBIND_META.get(action, {})
	return meta.get("icon", &"light") as StringName


static func get_action_key_label(action: StringName) -> String:
	if AIM_KEYS.has(action):
		return get_aim_key_label(action)
	return _label_for_key(get_bound_key(action))


static func get_aim_key_label(action: StringName) -> String:
	var keys_list: Array = AIM_KEYS.get(action, [])
	if keys_list.is_empty():
		return "?"
	return _label_for_key(int(keys_list[0]) as Key)


static func _label_for_key(k: Key) -> String:
	match k:
		KEY_SPACE:
			return "Spc"
		KEY_SHIFT:
			return "Shf"
		KEY_CTRL:
			return "Ctrl"
		KEY_ALT:
			return "Alt"
		KEY_LEFT:
			return "←"
		KEY_RIGHT:
			return "→"
		KEY_UP:
			return "↑"
		KEY_DOWN:
			return "↓"
		KEY_BACKSPACE:
			return "Bksp"
		KEY_COMMA:
			return ","
		KEY_PERIOD:
			return "."
		KEY_SLASH:
			return "/"
		KEY_SEMICOLON:
			return ";"
		KEY_APOSTROPHE:
			return "'"
		KEY_BRACKETLEFT:
			return "["
		KEY_BRACKETRIGHT:
			return "]"
		KEY_MINUS:
			return "-"
		KEY_EQUAL:
			return "="
		_:
			var text := OS.get_keycode_string(k)
			return text if not text.is_empty() else "?"


static func set_master_volume(v: float, bgm_player: Node = null) -> void:
	master_volume = snappedf(clampf(v, 0.0, 1.0), 0.1)
	apply_audio(bgm_player)
	save_settings()


static func set_bgm_volume(v: float, bgm_player: Node = null) -> void:
	bgm_volume = snappedf(clampf(v, 0.0, 1.0), 0.1)
	apply_audio(bgm_player)
	save_settings()


static func set_sfx_volume(v: float, bgm_player: Node = null) -> void:
	sfx_volume = snappedf(clampf(v, 0.0, 1.0), 0.1)
	apply_audio(bgm_player)
	save_settings()


static func set_bgm_muted(muted: bool, bgm_player: Node = null) -> void:
	bgm_muted = muted
	apply_audio(bgm_player)
	save_settings()


static func set_display_mode(mode: int) -> void:
	display_mode = clampi(mode, 0, 2)
	apply_display()
	save_settings()


static func step_display_mode(delta: int) -> void:
	set_display_mode(posmod(display_mode + delta, DISPLAY_MODE_LABELS.size()))


static func set_vsync_enabled(enabled: bool) -> void:
	vsync_enabled = enabled
	apply_display()
	save_settings()


static func set_shake_scale(v: float) -> void:
	shake_scale = _nearest_preset_float(v, SHAKE_PRESETS)
	save_settings()


static func step_shake_scale(delta: int) -> void:
	var idx := _preset_index_float(shake_scale, SHAKE_PRESETS)
	shake_scale = SHAKE_PRESETS[posmod(idx + delta, SHAKE_PRESETS.size())]
	save_settings()


static func set_flash_scale(v: float) -> void:
	flash_scale = _nearest_preset_float(v, FLASH_PRESETS)
	save_settings()


static func step_flash_scale(delta: int) -> void:
	var idx := _preset_index_float(flash_scale, FLASH_PRESETS)
	flash_scale = FLASH_PRESETS[posmod(idx + delta, FLASH_PRESETS.size())]
	save_settings()


## Flash scale for consumers that clamp a floor (ImpactOverlay/SlashVfx use
## clampf(fs, 0.2, 1.0)): the 0% preset must mean fully off, so it bypasses
## the floor instead of rendering at the floor value.
static func effective_flash_scale() -> float:
	if flash_scale <= 0.001:
		return 0.0
	return clampf(flash_scale, 0.2, 1.0)


static func set_joy_deadzone(v: float) -> void:
	joy_deadzone = _nearest_preset_float(v, JOY_DEADZONE_PRESETS)
	_apply_joy_deadzone()
	save_settings()


static func step_joy_deadzone(delta: int) -> void:
	var idx := _preset_index_float(joy_deadzone, JOY_DEADZONE_PRESETS)
	joy_deadzone = JOY_DEADZONE_PRESETS[posmod(idx + delta, JOY_DEADZONE_PRESETS.size())]
	_apply_joy_deadzone()
	save_settings()


static func set_reduce_motion(enabled: bool) -> void:
	reduce_motion = enabled
	save_settings()


## 1.0 normally; 0.25 while reduce_motion is on (weather sway/pulse phases
## in ArenaMapBackdrop). Camera punch-in consumers are a follow-up.
static func motion_scale() -> float:
	return 0.25 if reduce_motion else 1.0


static func set_show_fps(enabled: bool) -> void:
	show_fps = enabled
	save_settings()


static func set_show_combo_guide_default(enabled: bool) -> void:
	show_combo_guide_default = enabled
	save_settings()


static func set_show_hitboxes_default(enabled: bool) -> void:
	show_hitboxes_default = enabled
	save_settings()


static func set_duel_finisher_enabled(enabled: bool) -> void:
	duel_finisher_enabled = enabled
	save_settings()


static func set_show_alignment_band_default(enabled: bool) -> void:
	show_alignment_band_default = enabled
	save_settings()


static func set_input_buffer_frames(frames: int, arena: Node = null) -> void:
	input_buffer_frames = _nearest_preset_int(frames, INPUT_BUFFER_PRESETS)
	_apply_arena_runtime(arena)
	save_settings()


static func step_input_buffer_frames(delta: int, arena: Node = null) -> void:
	var idx := _preset_index_int(input_buffer_frames, INPUT_BUFFER_PRESETS)
	input_buffer_frames = INPUT_BUFFER_PRESETS[posmod(idx + delta, INPUT_BUFFER_PRESETS.size())]
	_apply_arena_runtime(arena)
	save_settings()


static func set_hitstop_scale(v: float) -> void:
	hitstop_scale = _nearest_preset_float(v, HITSTOP_PRESETS)
	save_settings()


static func step_hitstop_scale(delta: int) -> void:
	var idx := _preset_index_float(hitstop_scale, HITSTOP_PRESETS)
	hitstop_scale = HITSTOP_PRESETS[posmod(idx + delta, HITSTOP_PRESETS.size())]
	save_settings()


static func set_rumble_enabled(enabled: bool) -> void:
	rumble_enabled = enabled
	save_settings()


static func reset_defaults(arena: Node = null) -> void:
	_loaded = true
	_init_default_values()
	apply_all(arena)
	save_settings()


static func apply_all(arena: Node = null) -> void:
	ensure_loaded()
	var bgm_player: Node = arena.get("bgm_player") as Node if (arena != null and "bgm_player" in arena) else null
	apply_audio(bgm_player)
	apply_display()
	apply_input_map()
	_apply_arena_runtime(arena)


static func _apply_arena_runtime(arena: Node) -> void:
	if arena != null and "player" in arena:
		var p: Object = arena.get("player")
		if p != null and "input_buffer" in p:
			var buf: Object = p.get("input_buffer")
			if buf != null:
				buf.set("default_ttl_frames", input_buffer_frames)


static func get_shake_preset_index() -> int:
	return _preset_index_float(shake_scale, SHAKE_PRESETS)


static func get_flash_preset_index() -> int:
	return _preset_index_float(flash_scale, FLASH_PRESETS)


static func get_joy_deadzone_preset_index() -> int:
	return _preset_index_float(joy_deadzone, JOY_DEADZONE_PRESETS)


static func get_input_buffer_preset_index() -> int:
	return _preset_index_int(input_buffer_frames, INPUT_BUFFER_PRESETS)


static func get_hitstop_preset_index() -> int:
	return _preset_index_float(hitstop_scale, HITSTOP_PRESETS)


static func _preset_index_float(value: float, presets: Array[float]) -> int:
	var best_idx := 0
	var best_diff := INF
	for i in range(presets.size()):
		var diff := absf(presets[i] - value)
		if diff < best_diff:
			best_diff = diff
			best_idx = i
	return best_idx


static func _nearest_preset_float(value: float, presets: Array[float]) -> float:
	return presets[_preset_index_float(value, presets)]


static func _preset_index_int(value: int, presets: Array[int]) -> int:
	var best_idx := 0
	var best_diff := 999999
	for i in range(presets.size()):
		var diff := absi(presets[i] - value)
		if diff < best_diff:
			best_diff = diff
			best_idx = i
	return best_idx


static func _nearest_preset_int(value: int, presets: Array[int]) -> int:
	return presets[_preset_index_int(value, presets)]
