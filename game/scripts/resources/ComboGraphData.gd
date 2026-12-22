class_name ComboGraphData
extends Resource

@export var edges: Array[ComboEdge] = []


func find_next_move(
	from_move_id: StringName,
	input_action: StringName,
	is_grounded: bool,
	dir_snapshot: Vector2i,
	facing: int,
	hit_confirmed: bool,
	in_dash: bool
) -> StringName:
	var best_move: StringName = &""
	var best_priority: int = -99999

	for edge: ComboEdge in edges:
		if edge.from_move_id != from_move_id:
			continue
		if edge.input_action != input_action:
			continue
		if edge.air_state == MoveData.AirState.GROUND_ONLY and not is_grounded:
			continue
		if edge.air_state == MoveData.AirState.AIR_ONLY and is_grounded:
			continue
		if edge.require_hit_confirm and not hit_confirmed:
			continue
		if edge.require_dash_state and not in_dash:
			continue
		if not edge.require_dash_state and in_dash and from_move_id == &"NONE":
			continue
		if not _matches_direction(edge.direction_filter, dir_snapshot, facing):
			continue
		if not ProgressionManager.is_move_unlocked(edge.to_move_id):
			continue
		if edge.priority > best_priority:
			best_priority = edge.priority
			best_move = edge.to_move_id

	return best_move


func _matches_direction(filter: ComboEdge.DirectionFilter, dir: Vector2i, facing: int) -> bool:
	match filter:
		ComboEdge.DirectionFilter.ANY:
			return true
		ComboEdge.DirectionFilter.NEUTRAL:
			return dir == Vector2i.ZERO
		ComboEdge.DirectionFilter.FORWARD:
			return dir.x == facing
		ComboEdge.DirectionFilter.DOWN:
			return dir.y > 0
		ComboEdge.DirectionFilter.UP:
			return dir.y < 0
	return false
