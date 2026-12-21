class_name MoveData
extends Resource

enum MoveCategory {
	GROUND_LIGHT,
	GROUND_HEAVY,
	LAUNCHER,
	AIR_LIGHT,
	AIR_HEAVY,
	AIR_SLAM,
	DASH_ATTACK,
	FLASH_COUNTER,
}

enum AirState {
	GROUND_ONLY,
	AIR_ONLY,
	ANY,
}

@export var move_id: StringName = &""
@export var display_name: String = ""
@export var category: MoveCategory = MoveCategory.GROUND_LIGHT
@export var required_air_state: AirState = AirState.GROUND_ONLY

@export var startup_frames: int = 4
@export var active_frames: int = 3
@export var recovery_frames: int = 10
@export var cancel_window_start: int = 5
@export var cancel_window_end: int = 13
@export var dash_cancel_start: int = 5

@export var jump_cancel_on_hit: bool = false
@export var auto_chase_on_hold: bool = false
@export var allow_whiff_chain: bool = true
@export var invuln_during_active: bool = false
@export var sustain_until_land: bool = false

@export var self_impulse: Vector2 = Vector2.ZERO
@export var self_gravity_scale: float = 1.0
@export var hitbox_segments: Array[HitboxSegmentData] = []
@export var animation_name: StringName = &"Attack1"
@export var vfx_arc_tag: StringName = &"light"


func total_frames() -> int:
	return startup_frames + active_frames + recovery_frames
