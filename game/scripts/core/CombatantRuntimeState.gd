class_name CombatantRuntimeState
extends RefCounted

var max_hp: int = 100
var hp: int = 100
var max_poise: int = 0
var poise: int = 0
var poise_recover_delay_frames: int = 0
var poise_broken_frames: int = 0
var exposed_back_frames: int = 0

var facing: int = 1
var is_grounded: bool = true
var invuln_frames: int = 0
var perfect_dodge_window_frames: int = 0
var hitstop_frames: int = 0
var hitstun_frames: int = 0

var juggle_points: int = 0
var ground_bounce_used: bool = false
var air_dash_remaining: int = 1
var air_jumps_remaining: int = 1
var air_combo_used: bool = false
var active_attack_instance_id: int = 0


func reset(p_max_hp: int, p_max_poise: int, p_facing: int = 1) -> void:
	max_hp = p_max_hp
	hp = p_max_hp
	max_poise = p_max_poise
	poise = p_max_poise
	poise_recover_delay_frames = 0
	poise_broken_frames = 0
	exposed_back_frames = 0
	facing = 1 if p_facing >= 0 else -1
	is_grounded = true
	invuln_frames = 0
	perfect_dodge_window_frames = 0
	hitstop_frames = 0
	hitstun_frames = 0
	juggle_points = 0
	ground_bounce_used = false
	air_dash_remaining = 1
	air_jumps_remaining = 1
	air_combo_used = false


func on_landed() -> void:
	is_grounded = true
	air_dash_remaining = 1
	air_jumps_remaining = 1
	air_combo_used = false


func clear_juggle_state() -> void:
	juggle_points = 0
	ground_bounce_used = false


func next_attack_instance_id() -> int:
	active_attack_instance_id += 1
	return active_attack_instance_id


## Juggle gravity decay table (project-docs/domain/2026-12-21-高速滞空连段战斗规则.md §3.1)
func juggle_gravity_scale() -> float:
	if juggle_points <= 0:
		return 1.0
	match juggle_points:
		1:
			return 0.65
		2:
			return 0.35
		3:
			return 0.45
		4:
			return 1.10
		_:
			return 2.20


func juggle_lift_scale() -> float:
	if juggle_points <= 1:
		return 1.00
	match juggle_points:
		2:
			return 0.90
		3:
			return 0.80
		4:
			return 0.45
		_:
			return 0.00


func juggle_push_scale() -> float:
	if juggle_points <= 2:
		return 1.00
	match juggle_points:
		3:
			return 1.05
		4:
			return 1.35
		_:
			return 1.80
