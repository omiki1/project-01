class_name ComboEdge
extends Resource

enum DirectionFilter {
	ANY,
	NEUTRAL,
	FORWARD,
	DOWN,
	UP,
}

@export var from_move_id: StringName = &"NONE"
@export var input_action: StringName = &"attack_light"
@export var direction_filter: DirectionFilter = DirectionFilter.ANY
@export var air_state: MoveData.AirState = MoveData.AirState.GROUND_ONLY
@export var require_hit_confirm: bool = false
@export var require_dash_state: bool = false
@export var to_move_id: StringName = &""
@export var priority: int = 0
