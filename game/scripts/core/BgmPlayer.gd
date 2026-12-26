class_name BgmPlayer
extends Node

## Dynamic multi-track BGM engine for Project-01 (月夜演武 / 月湖残亭).
## Features:
## - 7 curated normalized OGG Vorbis tracks mapped to menus, practice, duels, aerial fights, boss climaxes, and results
## - Dedicated BGM AudioServer bus with real-time AudioEffectLowPassFilter
## - Equal-power dual-deck crossfading (1.1s) running across pause & slow-mo (PROCESS_MODE_ALWAYS)
## - Automatic pause muffling (PAUSE/SCROLL/WORKSHOP/SETTINGS pages) + bullet-time / perfect-dodge ducking so katana SFX always cut through
## - Live player controls: F6 / [ ] cycle tracks (a manual choice locks out contextual routing until restored), F7 toggles mute

const BGM_DIR := "res://assets/audio/bgm/"
const BGM_BUS_NAME := "BGM"
const CROSSFADE_SEC := 1.80
const BASE_BGM_DB := -6.8

const TRACK_ORDER: Array[StringName] = [
	&"title_bamboo",
	&"practice_suzhou",
	&"duel_ink",
	&"sky_ribbon",
	&"boss_bloom",
	&"overdrive",
	&"result_spring",
]

const TRACK_DEFS: Dictionary = {
	&"title_bamboo": {"file": "bgm_title_bamboo.ogg", "title": "月下竹影 · Moonlit Bamboo Echo", "short": "月下竹影", "db_offset": 0.5},
	&"practice_suzhou": {"file": "bgm_practice_suzhou.ogg", "title": "姑苏月夜 · Moon Over Suzhou", "short": "姑苏月夜", "db_offset": 0.0},
	&"duel_ink": {"file": "bgm_duel_ink.ogg", "title": "墨局对决 · Ink-Board Duel", "short": "墨局对决", "db_offset": 0.0},
	&"sky_ribbon": {"file": "bgm_sky_ribbon.ogg", "title": "断绫惊鸿 · Severed Ribbon", "short": "断绫惊鸿", "db_offset": 0.0},
	&"boss_bloom": {"file": "bgm_boss_bloom.ogg", "title": "琉璃怒放 · Glasswired Bloom", "short": "琉璃怒放", "db_offset": -0.6},
	&"overdrive": {"file": "bgm_overdrive.ogg", "title": "疾电超载 · Neon Overdrive", "short": "疾电超载", "db_offset": -0.5},
	&"result_spring": {"file": "bgm_result_spring.ogg", "title": "春风独白 · Spring Wind Epilogue", "short": "春风独白", "db_offset": 0.0},
}

var current_track_id: StringName = &""
var is_muted: bool = false
var manual_override: bool = false

var _streams: Dictionary = {}
var _deck_a: AudioStreamPlayer
var _deck_b: AudioStreamPlayer
var _active_is_a: bool = true
var _fade_t: float = 1.0
var _active_base_db: float = BASE_BGM_DB
var _prev_base_db: float = BASE_BGM_DB

var _context_track_id: StringName = &""
var _muffled: bool = false
var _bullet_duck_timer: float = 0.0
var _cur_cutoff: float = 20500.0
var _cur_duck_db: float = 0.0
var _lpf: AudioEffectLowPassFilter = null
var _bgm_bus_idx: int = -1
var _headless: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	_load_all_tracks()
	_ensure_bgm_bus()
	if _headless:
		return

	_deck_a = AudioStreamPlayer.new()
	_deck_a.bus = BGM_BUS_NAME
	_deck_a.process_mode = Node.PROCESS_MODE_ALWAYS
	_deck_a.volume_db = -80.0
	add_child(_deck_a)

	_deck_b = AudioStreamPlayer.new()
	_deck_b.bus = BGM_BUS_NAME
	_deck_b.process_mode = Node.PROCESS_MODE_ALWAYS
	_deck_b.volume_db = -80.0
	add_child(_deck_b)

	CombatDirector.elite_executed.connect(_on_bullet_duck_event)
	CombatDirector.perfect_dodge_triggered.connect(func(_p: Node, _e: Node) -> void: _bullet_duck_timer = maxf(_bullet_duck_timer, 0.62))


func _ensure_bgm_bus() -> void:
	_bgm_bus_idx = AudioServer.get_bus_index(BGM_BUS_NAME)
	if _bgm_bus_idx < 0:
		AudioServer.add_bus()
		_bgm_bus_idx = AudioServer.bus_count - 1
		AudioServer.set_bus_name(_bgm_bus_idx, BGM_BUS_NAME)
		AudioServer.set_bus_send(_bgm_bus_idx, &"Master")
	for i in range(AudioServer.get_bus_effect_count(_bgm_bus_idx)):
		var fx := AudioServer.get_bus_effect(_bgm_bus_idx, i)
		if fx is AudioEffectLowPassFilter:
			_lpf = fx as AudioEffectLowPassFilter
			break
	if _lpf == null:
		_lpf = AudioEffectLowPassFilter.new()
		_lpf.cutoff_hz = 20500.0
		_lpf.resonance = 0.5
		AudioServer.add_bus_effect(_bgm_bus_idx, _lpf)


func _load_all_tracks() -> void:
	_streams.clear()
	for tid: StringName in TRACK_ORDER:
		var cfg: Dictionary = TRACK_DEFS[tid]
		var full_path := BGM_DIR + String(cfg["file"])
		if ResourceLoader.exists(full_path):
			var res := ResourceLoader.load(full_path)
			if res is AudioStream:
				if res is AudioStreamOggVorbis:
					(res as AudioStreamOggVorbis).loop = true
				elif res is AudioStreamMP3:
					(res as AudioStreamMP3).loop = true
				_streams[tid] = res


func get_bgm_audit() -> Dictionary:
	var missing: Array[String] = []
	for tid: StringName in TRACK_ORDER:
		if not _streams.has(tid):
			missing.append(String(TRACK_DEFS[tid]["file"]))
	return {
		"expected": TRACK_ORDER.size(),
		"loaded": _streams.size(),
		"missing": missing,
	}


func get_track_label(track_id: StringName = &"") -> String:
	var tid := track_id if track_id != &"" else current_track_id
	var cfg: Dictionary = TRACK_DEFS.get(tid, {})
	return String(cfg.get("title", ""))


func get_track_short(track_id: StringName = &"") -> String:
	var tid := track_id if track_id != &"" else current_track_id
	var cfg: Dictionary = TRACK_DEFS.get(tid, {})
	return String(cfg.get("short", ""))


func play_track(track_id: StringName, is_manual: bool = false, force_restart: bool = false) -> void:
	if not TRACK_DEFS.has(track_id):
		return
	# Remember the latest contextual request even while a manual choice
	# blocks it, so restoring auto later resumes the current scene's track.
	if not is_manual:
		_context_track_id = track_id
	if not is_manual and manual_override:
		return
	if is_manual:
		manual_override = true
	if current_track_id == track_id and not force_restart:
		return

	current_track_id = track_id
	if _headless or _deck_a == null or _deck_b == null:
		return
	var stream: AudioStream = _streams.get(track_id, null)
	if stream == null:
		return

	var prev_deck := _deck_a if _active_is_a else _deck_b
	var next_deck := _deck_b if _active_is_a else _deck_a
	_active_is_a = not _active_is_a

	var cfg: Dictionary = TRACK_DEFS[track_id]
	_prev_base_db = _active_base_db
	_active_base_db = BASE_BGM_DB + float(cfg.get("db_offset", 0.0))

	next_deck.stream = stream
	next_deck.pitch_scale = 1.0
	next_deck.volume_db = -80.0
	next_deck.play()
	if not prev_deck.playing:
		_fade_t = 0.72 # Faster crisp fade-in on initial title start
	else:
		_fade_t = 0.0


func clear_manual_override() -> void:
	manual_override = false


func get_context_track_id() -> StringName:
	return _context_track_id


func restore_auto_track() -> StringName:
	clear_manual_override()
	var tid: StringName = _context_track_id if TRACK_DEFS.has(_context_track_id) else &"title_bamboo"
	play_track(tid)
	return current_track_id


func cycle_track(delta: int = 1) -> StringName:
	var idx := TRACK_ORDER.find(current_track_id)
	if idx < 0:
		idx = 0
	var next_id: StringName = TRACK_ORDER[posmod(idx + delta, TRACK_ORDER.size())]
	play_track(next_id, true, false)
	return next_id


func toggle_mute() -> bool:
	is_muted = not is_muted
	if _bgm_bus_idx < 0:
		_bgm_bus_idx = AudioServer.get_bus_index(BGM_BUS_NAME)
	if _bgm_bus_idx >= 0:
		AudioServer.set_bus_mute(_bgm_bus_idx, is_muted)
	return is_muted


func set_muffled(muffled: bool) -> void:
	_muffled = muffled


func play_for_wave(wave_id: int, _gauntlet_stage: int = 1) -> void:
	match wave_id:
		1, 2:
			play_track(&"practice_suzhou")
		3, 4, 5, 8:
			# Three-Wave Gauntlet (wave 5) keeps ONE steady battle theme across all 3 waves with zero jarring cutoffs!
			play_track(&"duel_ink")
		6, 7:
			play_track(&"sky_ribbon")


func play_for_chapter_room(room_idx: int) -> void:
	# Steady 3-Act 15-stage BGM cadence (only shifts on major act milestones, never per-room thrashing!):
	# Stages 1-4 (0..3): 姑苏月夜 | Stage 5 Boss (4): 墨局对决 | Stages 6-10 (5..9): 断绫惊鸿 | Stages 11-14 (10..13): 墨局对决 | Stage 15 Final Boss (14): 琉璃怒放
	if room_idx >= 14:
		play_track(&"boss_bloom")
	elif room_idx >= 10:
		play_track(&"duel_ink")
	elif room_idx >= 5:
		play_track(&"sky_ribbon")
	elif room_idx >= 4:
		play_track(&"duel_ink")
	else:
		play_track(&"practice_suzhou")


func play_for_boss_rush(boss_index: int) -> void:
	# 三圣试炼：按首位、次位、终位逐级推进配乐，不回退也不在单场内重置。
	match boss_index:
		0:
			play_track(&"duel_ink")
		1:
			play_track(&"sky_ribbon")
		_:
			play_track(&"boss_bloom")


func _on_bullet_duck_event(_e: Node, _p: Vector2, _f: int, is_elite: bool = true) -> void:
	_bullet_duck_timer = maxf(_bullet_duck_timer, 0.42 if is_elite else 0.22)


func _process(delta: float) -> void:
	if _headless or _deck_a == null or _deck_b == null:
		return
	var real_delta := delta / maxf(Engine.time_scale, 0.05)

	if _bullet_duck_timer > 0.0:
		_bullet_duck_timer = maxf(0.0, _bullet_duck_timer - real_delta)

	var in_bullet := _bullet_duck_timer > 0.0 or Engine.time_scale < 0.55
	# Keep combat BGM crystal clear (no underwater filter or detuned pitch bend during dodges/executions!);
	# apply warm low-pass only in pause/workshop menus and a subtle volume duck during bullet-time.
	var target_cutoff := 2800.0 if _muffled else 20500.0
	var target_duck := -3.5 if _muffled else (-2.2 if in_bullet else 0.0)
	var rate := 8.0
	_cur_cutoff = lerpf(_cur_cutoff, target_cutoff, minf(1.0, real_delta * rate))
	_cur_duck_db = lerpf(_cur_duck_db, target_duck, minf(1.0, real_delta * rate))
	if _lpf != null:
		_lpf.cutoff_hz = _cur_cutoff

	var active_deck := _deck_a if _active_is_a else _deck_b
	var prev_deck := _deck_b if _active_is_a else _deck_a

	if _fade_t < 1.0:
		_fade_t = minf(1.0, _fade_t + real_delta / CROSSFADE_SEC)
		var in_gain := sin(_fade_t * PI * 0.5)
		var out_gain := cos(_fade_t * PI * 0.5)
		active_deck.volume_db = _active_base_db + _cur_duck_db + linear_to_db(maxf(0.001, in_gain))
		if prev_deck.playing:
			prev_deck.volume_db = _prev_base_db + _cur_duck_db + linear_to_db(maxf(0.001, out_gain))
			if _fade_t >= 1.0:
				prev_deck.stop()
	elif active_deck.playing:
		active_deck.volume_db = _active_base_db + _cur_duck_db
	if active_deck.playing:
		active_deck.pitch_scale = 1.0
