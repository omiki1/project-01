class_name HitEffectData
extends Resource

@export var damage: int = 10
@export var poise_damage: int = 8
@export var hitstun_frames: int = 14
@export var hitstop_frames: int = 2
@export var ground_knockback: Vector2 = Vector2(80.0, 0.0)
@export var air_knockback: Vector2 = Vector2(60.0, -220.0)
@export var is_launcher: bool = false
@export var launch_velocity: Vector2 = Vector2(70.0, -580.0)
@export var juggle_cost: int = 0
@export var is_ground_slam: bool = false
@export var slam_velocity: Vector2 = Vector2(140.0, 820.0)
@export var hits_otg: bool = false
@export var causes_wall_bounce: bool = false
@export var pull_inward: bool = false
@export var camera_shake_trauma: float = 0.15
@export var camera_punch_px: float = 0.0
@export var hit_flash_frames: int = 2
@export var camera_zoom_punch: float = 0.0
@export var camera_lift_bias: float = 0.0
