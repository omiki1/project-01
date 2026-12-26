class_name CirclingRing
extends RefCounted

## Pure deterministic spacing & flank-ring slot solver for waiting melee ground enemies.
## Splits non-token melee enemies evenly across left (-1) and right (+1) flanks,
## holds a breathing standoff band [RING_MIN_PX, RING_MAX_PX], flips off arena walls,
## and staggers same-flank enemies across 2.5D depth lanes.

const RING_MIN_PX := 115.0
const RING_MAX_PX := 179.0
const RING_IDEAL_PX := 148.0
const BREATH_AMP_PX := 16.0
const SIDE_HYSTERESIS_PX := 28.0
const WALL_FLIP_MARGIN_PX := 96.0
const WALL_CLAMP_PAD_PX := 52.0
const Z_LANE_OFFSETS: Array[float] = [28.0, 40.0, 52.0]


static func _natural_side(x: float, player_x: float, enemy_id: int) -> int:
	var dx := x - player_x
	if dx > SIDE_HYSTERESIS_PX:
		return 1
	if dx < -SIDE_HYSTERESIS_PX:
		return -1
	return -1 if (posmod(enemy_id, 2) == 0) else 1


static func _sort_right_to_left_candidates(a: Dictionary, b: Dictionary) -> bool:
	var a_com := int(a["committed"])
	var b_com := int(b["committed"])
	if a_com != b_com:
		return a_com < b_com
	var ax := float(a["x"])
	var bx := float(b["x"])
	if not is_equal_approx(ax, bx):
		return ax < bx
	return int(a["id"]) < int(b["id"])


static func _sort_left_to_right_candidates(a: Dictionary, b: Dictionary) -> bool:
	var a_com := int(a["committed"])
	var b_com := int(b["committed"])
	if a_com != b_com:
		return a_com < b_com
	var ax := float(a["x"])
	var bx := float(b["x"])
	if not is_equal_approx(ax, bx):
		return ax > bx
	return int(a["id"]) > int(b["id"])


static func _sort_by_id_asc(a: Dictionary, b: Dictionary) -> bool:
	return int(a["id"]) < int(b["id"])


static func compute_slot(
	enemy_id: int,
	enemy_pos: Vector2,
	enemy_z: float,
	player_pos: Vector2,
	player_z: float,
	siblings: Array[Dictionary],
	arena_half_width: float,
	on_elevated: bool,
	physics_frame: int,
	current_side: int = 0
) -> Dictionary:
	var safe_half_w := maxf(arena_half_width, WALL_CLAMP_PAD_PX + 1.0)
	var wall_threshold := WALL_FLIP_MARGIN_PX + RING_MIN_PX
	var left_room := player_pos.x + safe_half_w
	var right_room := safe_half_w - player_pos.x
	var forced_side := 0
	if left_room < wall_threshold and right_room >= wall_threshold:
		forced_side = 1
	elif right_room < wall_threshold and left_room >= wall_threshold:
		forced_side = -1
	elif left_room < wall_threshold and right_room < wall_threshold:
		forced_side = 1 if right_room >= left_room else -1

	var norm_current := current_side if (current_side == -1 or current_side == 1) else 0
	var participants: Array[Dictionary] = [{
		"id": enemy_id,
		"x": enemy_pos.x,
		"z": enemy_z,
		"side": norm_current,
		"committed": 1 if norm_current != 0 else 0,
	}]

	for sib: Dictionary in siblings:
		var sid := int(sib.get("id", -1))
		if sid == enemy_id:
			continue
		if bool(sib.get("has_token", false)):
			continue
		var s_side := int(sib.get("side", 0))
		if s_side != -1 and s_side != 1:
			s_side = 0
		participants.append({
			"id": sid,
			"x": float(sib.get("x", enemy_pos.x)),
			"z": float(sib.get("z", enemy_z)),
			"side": s_side,
			"committed": 1 if s_side != 0 else 0,
		})

	var left_group: Array[Dictionary] = []
	var right_group: Array[Dictionary] = []

	if forced_side != 0:
		for p: Dictionary in participants:
			if forced_side < 0:
				left_group.append(p)
			else:
				right_group.append(p)
	else:
		for p: Dictionary in participants:
			var tentative := int(p["side"])
			if tentative == 0:
				tentative = _natural_side(float(p["x"]), player_pos.x, int(p["id"]))
			if tentative < 0:
				left_group.append(p)
			else:
				right_group.append(p)

		var diff := left_group.size() - right_group.size()
		if diff >= 2:
			var move_count := int(diff / 2)
			left_group.sort_custom(_sort_left_to_right_candidates)
			for _i in range(move_count):
				var moved: Dictionary = left_group.pop_front()
				right_group.append(moved)
		elif diff <= -2:
			var move_count := int((-diff) / 2)
			right_group.sort_custom(_sort_right_to_left_candidates)
			for _i in range(move_count):
				var moved: Dictionary = right_group.pop_front()
				left_group.append(moved)

	var my_side := 1
	var my_group: Array[Dictionary] = right_group
	for p: Dictionary in left_group:
		if int(p["id"]) == enemy_id:
			my_side = -1
			my_group = left_group
			break

	my_group.sort_custom(_sort_by_id_asc)
	var my_rank := 0
	for idx in range(my_group.size()):
		if int(my_group[idx]["id"]) == enemy_id:
			my_rank = idx
			break

	var breath := sin(float(physics_frame) * 0.045 + float(posmod(enemy_id, 11))) * BREATH_AMP_PX
	var rank_radius_offset := 0.0
	if my_rank == 1:
		rank_radius_offset = 10.0
	elif my_rank >= 2:
		rank_radius_offset = -10.0
	var desired_radius := clampf(RING_IDEAL_PX + breath + rank_radius_offset, RING_MIN_PX, RING_MAX_PX)
	var min_x := -safe_half_w + WALL_CLAMP_PAD_PX
	var max_x := safe_half_w - WALL_CLAMP_PAD_PX
	var target_x := clampf(player_pos.x + float(my_side) * desired_radius, min_x, max_x)
	var actual_radius := absf(target_x - player_pos.x)

	var z_min := (DepthPlane.PLATFORM_Z_MIN + 6.0) if on_elevated else (DepthPlane.MIN_Z + 8.0)
	var z_max := (DepthPlane.PLATFORM_Z_MAX - 6.0) if on_elevated else (DepthPlane.MAX_Z - 8.0)
	var z_mid := (z_min + z_max) * 0.5
	var base_z_dir := 1.0 if my_side > 0 else -1.0
	if absf(player_z - z_mid) > 24.0:
		base_z_dir = -1.0 if player_z > z_mid else 1.0
	var z_mag := Z_LANE_OFFSETS[mini(my_rank, Z_LANE_OFFSETS.size() - 1)]
	var z_dir := base_z_dir if (my_rank % 2 == 0) else -base_z_dir
	var target_z := clampf(player_z + z_dir * z_mag, z_min, z_max)

	return {
		"target_x": target_x,
		"target_z": target_z,
		"side": my_side,
		"radius": actual_radius,
	}
