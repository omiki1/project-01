class_name CombatAudio
extends Node

## Zero-dependency procedural arcade ACT SFX synthesizer.
## Pre-bakes 9 punchy 16-bit PCM AudioStreamWAV clips once at startup (~10ms)
## and plays them through a polyphonic AudioStreamPlayer pool with slight pitch jitter.

const SAMPLE_RATE := 22050
const POOL_SIZE := 10

var _clips: Dictionary = {}
var _players: Array[AudioStreamPlayer] = []
var _next_player: int = 0
var _rng := RandomNumberGenerator.new()
var _headless: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_headless = DisplayServer.get_name() == "headless"
	if _headless:
		return

	_rng.randomize()
	for _i in range(POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.bus = &"Master"
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		add_child(p)
		_players.append(p)

	_bake_all_clips()

	CombatDirector.swing_started.connect(_on_swing_started)
	CombatDirector.hit_visual_event.connect(_on_hit_visual)
	CombatDirector.armor_clanged.connect(func(_t: Node, _p: Vector2, _d: int) -> void: play_clip(&"hit_armor", -4.0))
	CombatDirector.poise_broken.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"poise_break", -2.0))
	CombatDirector.ground_bounced.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"hit_slam", -5.0, 1.15))
	CombatDirector.slam_impacted.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"hit_slam", -1.5, 0.92))
	CombatDirector.wall_bounced.connect(func(_t: Node, _p: Vector2, _n: float) -> void: play_clip(&"hit_slam", -3.0, 1.28))
	CombatDirector.charge_ready.connect(func(_a: Node, _p: Vector2) -> void: play_clip(&"telegraph_ping", -3.5, 0.78))
	CombatDirector.counter_break_triggered.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"poise_break", -2.0, 1.24))
	CombatDirector.back_break_triggered.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"hit_launcher", -3.0, 1.22))
	CombatDirector.enemy_stepped.connect(func(_p: Node, _t: Node, _pos: Vector2) -> void: play_clip(&"hit_heavy", -3.5, 1.38))
	CombatDirector.blink_chased.connect(func(_p: Node, _a: Vector2, _b: Vector2) -> void: play_clip(&"perfect_dodge", -4.5, 1.45))
	CombatDirector.telegraph_pinged.connect(func(_e: Node, _p: Vector2) -> void: play_clip(&"telegraph_ping", -5.5))
	CombatDirector.enemy_evaded.connect(func(_e: Node, _a: Vector2, _b: Vector2) -> void: play_clip(&"whoosh_heavy", -4.5, 1.45))
	CombatDirector.anti_air_triggered.connect(func(_t: Node, _p: Vector2) -> void: play_clip(&"hit_launcher", -2.5, 1.25))
	CombatDirector.prop_shattered.connect(func(_pr: Node, _p: Vector2, _d: int) -> void: play_clip(&"hit_slam", -2.0, 1.15))
	CombatDirector.perfect_dodge_triggered.connect(func(_p: Node, _e: Node) -> void: play_clip(&"perfect_dodge", -2.0))
	CombatDirector.bamboo_sprung.connect(func(_a: Node, _p: Vector2) -> void: play_clip(&"hit_launcher", -3.0, 1.32))
	CombatDirector.player_healed.connect(func(_amt: int, _p: Vector2) -> void: play_clip(&"telegraph_ping", -4.5, 0.92))
	CombatDirector.room_gate_changed.connect(func(locked: bool) -> void: play_clip(&"hit_slam" if locked else &"poise_break", -2.5, 0.78 if locked else 1.25))


func _on_swing_started(_actor: Node, tag: StringName) -> void:
	match tag:
		&"iaido_beam":
			play_clip(&"perfect_dodge", -2.0, 1.35)
			play_clip(&"whoosh_heavy", -4.5, 1.15)
		&"launcher", &"heavy", &"slam", &"whirlwind", &"flurry", &"otg_sweep":
			play_clip(&"whoosh_heavy", -7.0)
		&"flash_counter":
			play_clip(&"perfect_dodge", -4.0, 1.25)
		_:
			play_clip(&"whoosh_light", -9.0)


func _on_hit_visual(_pos: Vector2, _dmg: int, _facing: int, kind: StringName) -> void:
	var combo_boost := 1.0 + minf(float(CombatDirector.combo_count) * 0.015, 0.18)
	match kind:
		&"iaido_beam":
			play_clip(&"poise_break", -1.5, 1.08)
			play_clip(&"hit_slam", -2.0, 0.90)
		&"flash_counter":
			play_clip(&"hit_launcher", -1.5, 1.18)
			play_clip(&"hit_heavy", -2.5, 0.85)
		&"slam":
			play_clip(&"hit_slam", -1.5)
		&"launcher":
			play_clip(&"hit_launcher", -2.0)
		&"heavy":
			play_clip(&"hit_heavy", -2.5, combo_boost)
		_:
			play_clip(&"hit_light", -4.5, combo_boost)


func play_clip(clip_name: StringName, volume_db: float = -4.0, base_pitch: float = 1.0) -> void:
	if _headless or not _clips.has(clip_name) or _players.is_empty():
		return
	var p: AudioStreamPlayer = _players[_next_player]
	_next_player = (_next_player + 1) % _players.size()
	p.stream = _clips[clip_name]
	p.volume_db = volume_db
	p.pitch_scale = base_pitch * _rng.randf_range(0.94, 1.06)
	p.play()


func _bake_all_clips() -> void:
	_clips[&"whoosh_light"] = _bake_noise_sweep(0.095, 1600.0, 420.0, 0.55)
	_clips[&"whoosh_heavy"] = _bake_noise_sweep(0.16, 900.0, 160.0, 0.72)
	_clips[&"hit_light"] = _bake_hit(0.085, 520.0, 140.0, 0.48, 0.85)
	_clips[&"hit_heavy"] = _bake_hit(0.16, 260.0, 58.0, 0.62, 0.95)
	_clips[&"hit_launcher"] = _bake_launcher(0.20)
	_clips[&"hit_slam"] = _bake_hit(0.24, 170.0, 36.0, 0.78, 1.0)
	_clips[&"hit_armor"] = _bake_metal_clang(0.14, 1380.0, 2120.0)
	_clips[&"poise_break"] = _bake_poise_break(0.28)
	_clips[&"telegraph_ping"] = _bake_metal_clang(0.16, 2450.0, 3680.0)
	_clips[&"perfect_dodge"] = _bake_perfect_dodge(0.24)


func _make_wav(samples: PackedFloat32Array) -> AudioStreamWAV:
	var pcm := PackedByteArray()
	pcm.resize(samples.size() * 2)
	for i in range(samples.size()):
		var s := int(clampf(samples[i], -1.0, 1.0) * 32767.0)
		pcm[i * 2] = s & 0xFF
		pcm[i * 2 + 1] = (s >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = SAMPLE_RATE
	wav.stereo = false
	wav.data = pcm
	return wav


func _bake_noise_sweep(dur: float, f0: float, f1: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var lp := 0.0
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := sin(t * PI) * pow(1.0 - t, 1.1)
		var freq := lerpf(f0, f1, t)
		var alpha := clampf(TAU * freq / float(SAMPLE_RATE), 0.02, 0.9)
		var noise := _rng.randf_range(-1.0, 1.0)
		lp = lp + alpha * (noise - lp)
		phase += TAU * (freq * 0.4) / float(SAMPLE_RATE)
		out[i] = (lp * 0.8 + sin(phase) * 0.2) * env * gain
	return _make_wav(out)


func _bake_hit(dur: float, f0: float, f1: float, noise_mix: float, gain: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var phase := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 2.2)
		var freq := lerpf(f0, f1, pow(t, 0.45))
		phase += TAU * freq / float(SAMPLE_RATE)
		var body := sin(phase) + 0.35 * sin(phase * 2.0)
		var crack := _rng.randf_range(-1.0, 1.0) * pow(1.0 - t, 5.5)
		out[i] = tanh((body * (1.0 - noise_mix) + crack * noise_mix) * 1.9) * env * gain
	return _make_wav(out)


func _bake_launcher(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p1 := 0.0
	var p2 := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 1.65)
		var f_rise := lerpf(240.0, 1180.0, pow(t, 0.7))
		var f_punch := lerpf(280.0, 75.0, pow(t, 0.35))
		p1 += TAU * f_rise / float(SAMPLE_RATE)
		p2 += TAU * f_punch / float(SAMPLE_RATE)
		var snap := _rng.randf_range(-1.0, 1.0) * pow(1.0 - t, 6.0)
		out[i] = tanh((sin(p1) * 0.55 + sin(p2) * 0.65 + snap * 0.5) * 1.5) * env * 0.9
	return _make_wav(out)


func _bake_metal_clang(dur: float, f1: float, f2: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 2.6)
		var ring := sin(TAU * f1 * sec) * 0.55 + sin(TAU * f2 * sec) * 0.45
		var click := _rng.randf_range(-1.0, 1.0) * pow(1.0 - t, 12.0)
		out[i] = (ring * 0.8 + click * 0.5) * env * 0.75
	return _make_wav(out)


func _bake_poise_break(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	for i in range(n):
		var t := float(i) / float(n)
		var sec := float(i) / float(SAMPLE_RATE)
		var env := pow(1.0 - t, 1.5)
		var chime := sin(TAU * 880.0 * sec) * 0.35 + sin(TAU * 1320.0 * sec) * 0.3 + sin(TAU * 2110.0 * sec) * 0.25
		var sub := sin(TAU * lerpf(160.0, 48.0, t) * sec) * 0.65
		var shatter := _rng.randf_range(-1.0, 1.0) * pow(1.0 - t, 3.2) * 0.45
		out[i] = tanh((chime + sub + shatter) * 1.4) * env * 0.92
	return _make_wav(out)


func _bake_perfect_dodge(dur: float) -> AudioStreamWAV:
	var n := int(dur * SAMPLE_RATE)
	var out := PackedFloat32Array()
	out.resize(n)
	var p_bass := 0.0
	var p_hi := 0.0
	for i in range(n):
		var t := float(i) / float(n)
		var env := pow(1.0 - t, 1.4)
		p_bass += TAU * lerpf(190.0, 45.0, pow(t, 0.5)) / float(SAMPLE_RATE)
		p_hi += TAU * lerpf(1200.0, 2600.0, t) / float(SAMPLE_RATE)
		out[i] = tanh((sin(p_bass) * 0.7 + sin(p_hi) * 0.35) * 1.4) * env * 0.88
	return _make_wav(out)
