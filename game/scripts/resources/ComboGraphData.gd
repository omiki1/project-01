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


## Distinct successors of a move in graph order (display only; unlike
## find_next_move this does not filter by input/air-state/unlock, since the
## scroll must show locked follow-ups too). Bounded by `limit`.
func get_successors(from_move_id: StringName, limit: int = 2) -> Array[StringName]:
	var out: Array[StringName] = []
	for edge: ComboEdge in edges:
		if edge.from_move_id != from_move_id:
			continue
		if edge.to_move_id == &"" or edge.to_move_id == from_move_id:
			continue
		if not (edge.to_move_id in out):
			out.append(edge.to_move_id)
			if out.size() >= limit:
				break
	return out


func get_first_successor(from_move_id: StringName) -> StringName:
	var succ := get_successors(from_move_id, 1)
	return succ[0] if not succ.is_empty() else &""


## Distinct moves that can chain INTO this move (predecessors in graph order).
func get_predecessors(to_move_id: StringName, limit: int = 3) -> Array[StringName]:
	var out: Array[StringName] = []
	for edge: ComboEdge in edges:
		if edge.to_move_id != to_move_id:
			continue
		if edge.from_move_id == &"" or edge.from_move_id == to_move_id:
			continue
		if not (edge.from_move_id in out):
			out.append(edge.from_move_id)
			if out.size() >= limit:
				break
	return out


## Input action of the best neutral-state opener edge (from NONE), or "".
func get_entry_input_action(to_move_id: StringName) -> StringName:
	var best_priority := -99999
	var best: StringName = &""
	for edge: ComboEdge in edges:
		if edge.from_move_id != &"NONE" or edge.to_move_id != to_move_id:
			continue
		if edge.priority > best_priority:
			best_priority = edge.priority
			best = edge.input_action
	return best


## First input action leading from `from_move_id` to some successor (graph
## order), for "(J)/(K)" successor hints on the scroll. "" when none.
func get_successor_input_action(from_move_id: StringName) -> StringName:
	for edge: ComboEdge in edges:
		if edge.from_move_id == from_move_id and edge.to_move_id != &"":
			return edge.input_action
	return &""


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
