class_name DepthPlane
extends RefCounted

## Single source of truth for 2.5D side-axis (depth Z) geometry, movement,
## painter's-order sorting, and Z-band combat hit resolution.
##
## Coordinate Invariant:
## - Every 2.5D actor/prop/hazard/projectile stores ONLY ONE float `depth_z`
##   clamped to [MIN_Z, MAX_Z] (0.0 = center deck = classic FLOOR_Y = 560.0).
## - Canonical elevation `plane_y` is NEVER duplicated as a stored field; it is
##   always derived on the fly as `plane_y = global_position.y - depth_z`.
## - Screen foot position is always `Vector2(x, plane_y + depth_z)`.


class ArenaBounds:
	extends RefCounted
	var half_width: float = 768.0
	var platforms: Array[Dictionary] = []
	var has_bridge_gap: bool = false
	var gap_start_x: float = -80.0
	var gap_end_x: float = 80.0
	var gates_locked: bool = false
	var left_gate_x: float = -710.0
	var right_gate_x: float = 710.0


const FLOOR_Y := 560.0
# Matches CombatArena's player bridge-gap rescue threshold (plane_y > FLOOR_Y + 92.0):
# actors that fall into the gap but move back out of it within this depth re-land on the deck.
const GAP_RESCUE_DEPTH := 92.0
const MIN_Z := -64.0
const MAX_Z := 76.0
const PLAYER_DEPTH_SPEED := 235.0
const PLAYER_AIR_DEPTH_SPEED := 175.0
const PLAYER_DASH_DEPTH_SPEED := 460.0
const Z_HIT_BAND := 40.0
const Z_AOE_BAND := 58.0
const Z_FULL_LANE_BAND := 220.0
const Z_PROJECTILE_BAND := 36.0
const Z_DEFLECT_BAND := 46.0
const Z_PROP_BAND := 42.0
const Z_HAZARD_BAND := 40.0
const PLATFORM_Z_MIN := -14.0
const PLATFORM_Z_MAX := 10.0
const BASE_Z_INDEX := 80
const PLATFORM_Z_INDEX := BASE_Z_INDEX + int(PLATFORM_Z_MIN)
const VFX_Z_INDEX := 240
const TRAIL_Z_INDEX := 220
const TEXT_Z_INDEX := 250
const FG_LAYER_Z_INDEX := 260


static func clamp_z(z: float) -> float:
	return clampf(z, MIN_Z, MAX_Z)


static func actor_z_index(z: float) -> int:
	return BASE_Z_INDEX + int(round(clamp_z(z)))


static func hazard_z_index(z: float) -> int:
	return actor_z_index(z) - 6


static func within_depth(z_a: float, z_b: float, band: float = Z_HIT_BAND) -> bool:
	return absf(z_a - z_b) <= band


static func to_plane_rect(world_rect: Rect2, z: float) -> Rect2:
	return Rect2(Vector2(world_rect.position.x, world_rect.position.y - z), world_rect.size)


static func rects_hit_25d(rect_a: Rect2, z_a: float, rect_b: Rect2, z_b: float, band: float = Z_HIT_BAND) -> bool:
	if not within_depth(z_a, z_b, band):
		return false
	return to_plane_rect(rect_a, z_a).intersects(to_plane_rect(rect_b, z_b))


static func get_depth_z(node: Node) -> float:
	if node == null:
		return 0.0
	var val: Variant = node.get(&"depth_z")
	return float(val) if val != null else 0.0


static func get_plane_y(node: Node2D) -> float:
	if node == null:
		return FLOOR_Y
	return node.global_position.y - get_depth_z(node)


static func is_in_platform_z(z: float) -> bool:
	return z >= PLATFORM_Z_MIN and z <= PLATFORM_Z_MAX


static func resolve_step_25d(
	pos_x: float,
	plane_y: float,
	depth_z: float,
	vel_x: float,
	vel_y: float,
	vel_z: float,
	delta: float,
	half_body_w: float,
	bounds: ArenaBounds,
	allow_platforms: bool,
	was_grounded: bool,
	allow_gate_clamp: bool = true
) -> Dictionary:
	var b := bounds if bounds != null else ArenaBounds.new()

	var next_x := pos_x + vel_x * delta
	var next_vx := vel_x
	var on_wall := false
	var min_x := -b.half_width + half_body_w
	var max_x := b.half_width - half_body_w
	if allow_gate_clamp and b.gates_locked:
		min_x = maxf(min_x, b.left_gate_x + 18.0 + half_body_w)
		max_x = minf(max_x, b.right_gate_x - 18.0 - half_body_w)
	if next_x <= min_x:
		if next_x < min_x or vel_x < 0.0:
			on_wall = true
		next_x = min_x
		if next_vx < 0.0:
			next_vx = 0.0
	elif next_x >= max_x:
		if next_x > max_x or vel_x > 0.0:
			on_wall = true
		next_x = max_x
		if next_vx > 0.0:
			next_vx = 0.0

	var next_z := clamp_z(depth_z + vel_z * delta)
	var next_plane_y := plane_y + vel_y * delta
	var next_vy := vel_y
	var grounded := false

	if allow_platforms and vel_y >= 0.0 and is_in_platform_z(next_z):
		var best_py := INF
		var found_plat := false
		for raw_plat: Variant in b.platforms:
			var plat: Dictionary = raw_plat
			var px := float(plat.get("x", 0.0))
			var py := float(plat.get("y", 442.0))
			var pw := float(plat.get("width", 210.0))
			if absf(next_x - px) <= pw * 0.5 + half_body_w * 0.65:
				if plane_y <= py + 8.0 and (next_plane_y >= py - 0.5 or (was_grounded and absf(plane_y - py) <= 4.0)):
					if py < best_py:
						best_py = py
						found_plat = true
		if found_plat:
			next_plane_y = best_py
			next_vy = 0.0
			grounded = true

	var over_gap := b.has_bridge_gap and next_x > b.gap_start_x + half_body_w * 0.35 and next_x < b.gap_end_x - half_body_w * 0.35
	if not grounded and not over_gap and vel_y >= 0.0 and plane_y <= FLOOR_Y + GAP_RESCUE_DEPTH:
		if next_plane_y >= FLOOR_Y - 0.5 or (was_grounded and absf(plane_y - FLOOR_Y) <= 8.0):
			next_plane_y = FLOOR_Y
			next_vy = 0.0
			grounded = true

	return {
		"x": next_x,
		"plane_y": next_plane_y,
		"depth_z": next_z,
		"vx": next_vx,
		"vy": next_vy,
		"grounded": grounded,
		"on_wall": on_wall,
	}


const ALIGN_HIT_BAND_CAP := 40.0
const ALIGN_RANGE_X := 150.0
const ALIGN_RANGE_Y := 80.0
const ALIGN_STICKY := 12.0


static func is_alignment_in_band(player_z: float, center_z: float, disp_band: float) -> bool:
	return absf(player_z - center_z) <= minf(disp_band, ALIGN_HIT_BAND_CAP)


static func is_alignment_in_range(dx_abs: float, plane_dy_abs: float) -> bool:
	return dx_abs <= ALIGN_RANGE_X and plane_dy_abs <= ALIGN_RANGE_Y


static func alignment_score(dx_abs: float, plane_dy_abs: float) -> float:
	return dx_abs + 0.5 * plane_dy_abs


static func pick_alignment_winner(candidates: Array[Dictionary], prev_id: int) -> int:
	if candidates.is_empty():
		return -1
	var has_best: bool = false
	var best_id: int = -1
	var best_score: float = INF
	var best_dz_abs: float = INF
	var prev_found: bool = false
	var prev_score: float = INF
	for cand: Dictionary in candidates:
		var cid: int = int(cand.get("id", -1))
		var cscore: float = float(cand.get("score", INF))
		var cdz: float = float(cand.get("dz_abs", INF))
		if cid == prev_id:
			prev_found = true
			prev_score = cscore
		var is_better: bool = false
		if not has_best:
			is_better = true
		elif cscore < best_score:
			is_better = true
		elif cscore == best_score and cdz < best_dz_abs:
			is_better = true
		elif cscore == best_score and cdz == best_dz_abs and cid < best_id:
			is_better = true
		if is_better:
			has_best = true
			best_id = cid
			best_score = cscore
			best_dz_abs = cdz
	if prev_found and prev_score <= best_score + ALIGN_STICKY:
		return prev_id
	return best_id
