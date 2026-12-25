class_name ArrowRainController
extends Node2D

## Telegraphed arrow-rain zones authored for Chapter 1 polish and the 「临帖」 trials.
## - Point arrows (66f warning) lock the player's cast-time x and can be slash-deflected in the last 12f.
## - Lane volleys (84f warning, 18f active) are positional-only hazards and cannot be deflected.
## - A flagged BowAshigaru "arrow caller" drives campaign rain; trials may run continuous rain.
## All timing is counted in 60Hz physics frames and respects CombatDirector's pause/single-step rules.

const FLOOR_Y := 560.0
const POINT_RADIUS := 84.0
const POINT_TELEGRAPH_FRAMES := 66
const POINT_DEFLECT_WINDOW_FRAMES := 12
const POINT_DAMAGE := 12
const POINT_HITSTUN_FRAMES := 16
const POINT_HITSTOP_FRAMES := 3
const POINT_REFLECT_DAMAGE := 16
const POINT_REFLECT_POISE := 22
const LANE_WIDTH := 132.0
const LANE_TELEGRAPH_FRAMES := 84
const LANE_ACTIVE_FRAMES := 18
const LANE_DAMAGE := 14
const LANE_HITSTUN_FRAMES := 18
const LANE_HITSTOP_FRAMES := 4
const MAX_ACTIVE_ZONES := 2
const MIN_SAFE_CORRIDOR := 220.0
const CASTER_FIRST_DELAY_FRAMES := 60
const CASTER_TUTORIAL_DELAY_FRAMES := 90
const CASTER_INTERVAL_FRAMES := 240
const ZONE_POINT := 0
const ZONE_LANE := 1
const ARROW_TEX := preload("res://assets/vfx/proj_arrow.png")

var player: PlayerController = null
var enemy_container: Node = null
var projectile_container: Node = null
var slash_vfx: SlashVfx = null
var floating_text: FloatingTextLayer = null
var arena_half_width: float = 768.0

var active: bool = false
var continuous: bool = false
var cast_count: int = 0
var deflected_count: int = 0
var point_hits_landed: int = 0
var lane_hits_landed: int = 0
var max_simultaneous_zones: int = 0

var _caller: EnemyController = null
var _mode: StringName = &"point_only"
var _lanes: Array[float] = []
var _point_offsets: Array[float] = [0.0]
var _interval_frames: int = CASTER_INTERVAL_FRAMES
var _cast_timer: int = CASTER_FIRST_DELAY_FRAMES
var _next_use_lane: bool = false
var _next_lane_index: int = 0
var _zones: Array[Dictionary] = []
var _clock: int = 0
var _next_zone_id: int = 1
var _arrow_caller_lost: bool = false


func _ready() -> void:
	z_index = DepthPlane.VFX_Z_INDEX - 2
	texture_filter = TEXTURE_FILTER_NEAREST


func reset_room_stats() -> void:
	cast_count = 0
	deflected_count = 0
	point_hits_landed = 0
	lane_hits_landed = 0
	max_simultaneous_zones = 0


func begin(options: Dictionary, caller_enemy: EnemyController = null, run_continuously: bool = false) -> void:
	clear_all()
	active = true
	continuous = run_continuously
	_caller = caller_enemy
	_arrow_caller_lost = false
	_mode = StringName(options.get("mode", &"point_only"))
	_lanes.clear()
	for raw_x: Variant in options.get("lanes", []):
		_lanes.append(float(raw_x))
	_point_offsets.clear()
	for raw_off: Variant in options.get("point_offsets", [0.0]):
		_point_offsets.append(float(raw_off))
	if _point_offsets.is_empty():
		_point_offsets.append(0.0)
	_interval_frames = maxi(1, int(options.get("interval", CASTER_INTERVAL_FRAMES)))
	var delay := int(options.get("first_delay", CASTER_FIRST_DELAY_FRAMES))
	_cast_timer = maxi(0, delay)
	_next_use_lane = (_mode == &"lane_only")
	_next_lane_index = 0
	_clock = 0
	if not continuous and (caller_enemy == null or caller_enemy.state == EnemyController.State.DEAD):
		_cancel_all_zones()
		active = false


func clear_all() -> void:
	_zones.clear()
	active = false
	_caller = null
	_arrow_caller_lost = false
	if is_inside_tree():
		queue_redraw()


func _cancel_all_zones() -> void:
	_zones.clear()


func is_active() -> bool:
	return active


func get_zone_count() -> int:
	return _zones.size()


func get_zones_snapshot() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for zone: Dictionary in _zones:
		out.append(zone.duplicate(true))
	return out


func _physics_process(_delta: float) -> void:
	if not active:
		return
	if CombatDirector.is_paused_for_step() and not CombatDirector.single_step_requested:
		return
	_clock += 1
	_tick_zones()
	_tick_caster()
	queue_redraw()


func _tick_caster() -> void:
	if not continuous:
		if _arrow_caller_lost:
			return
		if _caller == null or not is_instance_valid(_caller) or _caller.state == EnemyController.State.DEAD:
			_arrow_caller_lost = true
			_cancel_all_zones()
			active = false
			return
	if _cast_timer > 0:
		_cast_timer -= 1
	if _cast_timer > 0:
		return
	if _cast_next_volley():
		_cast_timer = _interval_frames
	else:
		# Capacity is full; retry shortly rather than silently drifting the cadence.
		_cast_timer = 6


func _cast_next_volley() -> bool:
	var use_lane := false
	if _mode == &"lane_only":
		use_lane = true
	elif _mode == &"mixed":
		use_lane = _next_use_lane
	if use_lane and _lanes.is_empty():
		use_lane = false
	if use_lane:
		var x := _select_next_lane_x()
		if _zones.size() + 1 > MAX_ACTIVE_ZONES:
			return false
		_append_zone({"kind": ZONE_LANE, "x": x, "surface_y": FLOOR_Y, "telegraph": LANE_TELEGRAPH_FRAMES})
		_next_lane_index = (_next_lane_index + 1) % maxi(1, _lanes.size())
		if _mode == &"mixed":
			_next_use_lane = false
		cast_count += 1
		return true
	# Point volley: lock every target x now; never re-read the player's x during the warning.
	if player == null or player.state == PlayerController.State.DEAD:
		return false
	var allowed := MAX_ACTIVE_ZONES - _zones.size()
	if allowed <= 0:
		return false
	var locked_x := player.global_position.x
	var locked_z := DepthPlane.get_depth_z(player)
	var locked_plane_y := DepthPlane.get_plane_y(player)
	var placed := 0
	for off: float in _point_offsets:
		if placed >= allowed:
			break
		var tx := clampf(locked_x + off, -arena_half_width + POINT_RADIUS + 4.0, arena_half_width - POINT_RADIUS - 4.0)
		_append_zone({
			"kind": ZONE_POINT,
			"x": tx,
			"surface_y": _surface_y_for(locked_x, locked_plane_y, locked_z),
			"depth_z": locked_z,
			"telegraph": POINT_TELEGRAPH_FRAMES,
		})
		placed += 1
	if placed <= 0:
		return false
	if _mode == &"mixed":
		_next_use_lane = true
	cast_count += 1
	return true


func _append_zone(base: Dictionary) -> void:
	var zone := base.duplicate(true)
	zone["age"] = 0
	zone["resolved"] = false
	zone["reflected"] = false
	zone["fade"] = 0
	zone["id"] = _next_zone_id
	_next_zone_id += 1
	zone["from_caller"] = not continuous
	_zones.append(zone)
	max_simultaneous_zones = maxi(max_simultaneous_zones, _zones.size())


func _select_next_lane_x() -> float:
	for _try in range(maxi(1, _lanes.size())):
		var candidate := _lanes[_next_lane_index % maxi(1, _lanes.size())]
		var occupied := false
		for zone: Dictionary in _zones:
			if int(zone["kind"]) == ZONE_LANE and absf(float(zone["x"]) - candidate) < 1.0 and not bool(zone["resolved"]):
				occupied = true
				break
		if not occupied:
			return candidate
		_next_lane_index = (_next_lane_index + 1) % maxi(1, _lanes.size())
	return _lanes[_next_lane_index % maxi(1, _lanes.size())]


func _surface_y_for(x: float, player_y: float, locked_z: float = 0.0) -> float:
	if player == null:
		return FLOOR_Y
	if player_y < FLOOR_Y - 24.0 and DepthPlane.is_in_platform_z(locked_z):
		for raw_plat: Variant in player.active_platforms:
			var plat: Dictionary = raw_plat
			var px := float(plat.get("x", 0.0))
			var pw := float(plat.get("width", 200.0))
			var py := float(plat.get("y", CombatArena.PLATFORM_Y))
			if x >= px - pw * 0.5 and x <= px + pw * 0.5 and absf(py - player_y) <= 36.0:
				return py
	return FLOOR_Y


func _tick_zones() -> void:
	for i in range(_zones.size() - 1, -1, -1):
		var zone: Dictionary = _zones[i]
		zone["age"] = int(zone["age"]) + 1
		var age := int(zone["age"])
		var kind := int(zone["kind"])
		if bool(zone["resolved"]):
			zone["fade"] = int(zone["fade"]) - 1
			if int(zone["fade"]) <= 0:
				_zones.remove_at(i)
			continue
		if kind == ZONE_POINT:
			var telegraph := int(zone["telegraph"])
			if age >= telegraph - POINT_DEFLECT_WINDOW_FRAMES and age < telegraph:
				if _try_deflect_zone(zone):
					zone["reflected"] = true
					zone["resolved"] = true
					zone["fade"] = 10
					deflected_count += 1
					_fire_reflected_arrow(zone)
					continue
			if age >= telegraph:
				if _resolve_point_hit(zone):
					point_hits_landed += 1
				zone["resolved"] = true
				zone["fade"] = 4
		else:
			var telegraph_lane := int(zone["telegraph"])
			if age >= telegraph_lane and age < telegraph_lane + LANE_ACTIVE_FRAMES:
				if _resolve_lane_hit(zone):
					lane_hits_landed += 1
					zone["resolved"] = true
			if age >= telegraph_lane + LANE_ACTIVE_FRAMES:
				_zones.remove_at(i)


func _try_deflect_zone(zone: Dictionary) -> bool:
	if player == null or player.state == PlayerController.State.DEAD or player.hitbox == null or not player.hitbox.active:
		return false
	var zone_z := float(zone.get("depth_z", 0.0))
	if not DepthPlane.within_depth(player.depth_z, zone_z, DepthPlane.Z_DEFLECT_BAND):
		return false
	var hit_rect := DepthPlane.to_plane_rect(player.hitbox.get_world_rect().grow(12.0), player.depth_z)
	var x := float(zone["x"])
	var sy := float(zone["surface_y"])
	var arrow_shaft_rect := Rect2(x - 26.0, sy - 260.0, 52.0, 260.0)
	return hit_rect.intersects(arrow_shaft_rect)


func _fire_reflected_arrow(zone: Dictionary) -> void:
	if projectile_container == null or enemy_container == null:
		return
	var x := float(zone["x"])
	var sy := float(zone["surface_y"])
	var zone_z := float(zone.get("depth_z", 0.0))
	var origin_plane := Vector2(x, sy - 110.0)
	var origin := Vector2(x, sy + zone_z - 110.0)
	var target := _nearest_living_enemy(origin_plane, zone_z)
	var dir := Vector2(0.0, -1.0)
	var proj_depth_vel := 0.0
	if target != null:
		var target_plane := Vector2(target.global_position.x, target.get_plane_y() - 56.0)
		var to_target := target_plane - origin_plane
		if to_target.length_squared() >= 0.01:
			dir = to_target.normalized()
		else:
			dir = Vector2(float(player.runtime.facing) if player != null else 1.0, -0.5).normalized()
		var flight_t := clampf(to_target.length() / 820.0, 0.08, 1.0)
		proj_depth_vel = clampf((target.depth_z - zone_z) / flight_t, -420.0, 420.0)
	var proj := Projectile.new()
	proj.kind = Projectile.Kind.ARROW
	proj.velocity = dir * 820.0
	proj.depth_z = zone_z
	proj.depth_vel = proj_depth_vel
	proj.damage = POINT_REFLECT_DAMAGE
	proj.custom_reflected_damage = POINT_REFLECT_DAMAGE
	proj.custom_reflected_poise = POINT_REFLECT_POISE
	proj.reflected_by_player = true
	proj.dodged_by_player = true
	proj.source_tag = &"arrow_rain"
	proj.target_player = player
	proj.enemy_container = enemy_container
	proj.slash_vfx = slash_vfx
	proj.arena_half_width = arena_half_width
	proj.max_lifetime_frames = 110
	proj.global_position = origin
	projectile_container.add_child(proj)
	if player != null:
		player.register_arrow_rain_deflect(proj, origin)
	if floating_text != null:
		floating_text.spawn_text("弹返落矢!", origin + Vector2(0.0, -34.0), Vector2(0.0, -54.0), Color(0.86, 0.98, 1.0), 17, 0.72, true)


func _nearest_living_enemy(origin_plane: Vector2, origin_z: float) -> EnemyController:
	var best: EnemyController = null
	var best_d := 1.0e9
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var enemy := child as EnemyController
		if enemy.state == EnemyController.State.DEAD:
			continue
		var d := Vector3(enemy.global_position.x - origin_plane.x, (enemy.get_plane_y() - 56.0) - origin_plane.y, enemy.depth_z - origin_z).length_squared()
		if d < best_d:
			best_d = d
			best = enemy
	return best


func _resolve_point_hit(zone: Dictionary) -> bool:
	if player == null or player.state == PlayerController.State.DEAD:
		return false
	var zone_z := float(zone.get("depth_z", 0.0))
	if not DepthPlane.within_depth(player.depth_z, zone_z, DepthPlane.Z_DEFLECT_BAND):
		return false
	var x := float(zone["x"])
	if absf(player.global_position.x - x) > POINT_RADIUS + 22.0:
		return false
	var eff := HitEffectData.new()
	eff.damage = POINT_DAMAGE
	eff.hitstun_frames = POINT_HITSTUN_FRAMES
	eff.hitstop_frames = POINT_HITSTOP_FRAMES
	eff.ground_knockback = Vector2(150.0, -55.0)
	eff.hit_flash_frames = 2
	var dir := 1 if player.global_position.x >= x else -1
	return player.receive_hit(eff, dir)


func _resolve_lane_hit(zone: Dictionary) -> bool:
	if player == null or player.state == PlayerController.State.DEAD:
		return false
	var x := float(zone["x"])
	if absf(player.global_position.x - x) > LANE_WIDTH * 0.5 + 22.0:
		return false
	var eff := HitEffectData.new()
	eff.damage = LANE_DAMAGE
	eff.hitstun_frames = LANE_HITSTUN_FRAMES
	eff.hitstop_frames = LANE_HITSTOP_FRAMES
	eff.ground_knockback = Vector2(210.0, -90.0)
	eff.hit_flash_frames = 3
	var dir := 1 if player.global_position.x >= x else -1
	return player.receive_hit(eff, dir)


func _draw() -> void:
	if _zones.is_empty():
		return
	for zone: Dictionary in _zones:
		var kind := int(zone["kind"])
		var age := int(zone["age"])
		var telegraph := int(zone["telegraph"])
		var x := float(zone["x"])
		var resolved := bool(zone["resolved"])
		var reflected := bool(zone["reflected"])
		if kind == ZONE_POINT:
			_draw_point_zone(zone, x, float(zone["surface_y"]) + float(zone.get("depth_z", 0.0)), age, telegraph, resolved, reflected)
		else:
			_draw_lane_zone(x, age, telegraph, resolved)


func _draw_point_zone(zone: Dictionary, x: float, sy: float, age: int, telegraph: int, resolved: bool, reflected: bool) -> void:
	if resolved:
		if reflected:
			var fade := clampf(float(int(zone["fade"])) / 10.0, 0.0, 1.0)
			draw_arc(Vector2(x, sy - 2.0), lerpf(30.0, 96.0, 1.0 - fade), PI, TAU, 24, Color(0.62, 0.98, 1.0, 0.82 * fade), 3.0)
			draw_arc(Vector2(x, sy - 2.0), lerpf(18.0, 70.0, 1.0 - fade), PI, TAU, 20, Color(1.0, 0.90, 0.52, 0.64 * fade), 2.0)
		return
	var progress := clampf(float(age) / float(maxi(1, telegraph)), 0.0, 1.0)
	var pulse := 0.72 + 0.28 * sin(float(age) * 0.34)
	var warning_alpha := 1.0
	var outer := POINT_RADIUS
	# Ground-ink ring: wide converged oval plus shrinking seal and four cardinal brush ticks.
	draw_arc(Vector2(x, sy - 2.0), outer, PI, TAU, 26, Color(1.0, 0.26, 0.30, 0.84 * pulse), 3.2)
	draw_arc(Vector2(x - 18.0, sy - 4.0), outer * 0.88, PI, TAU, 22, Color(1.0, 0.58, 0.36, 0.42), 2.0)
	draw_arc(Vector2(x + 18.0, sy - 4.0), outer * 0.88, PI, TAU, 22, Color(1.0, 0.58, 0.36, 0.42), 2.0)
	var inner := lerpf(outer * 0.92, 12.0, progress)
	draw_arc(Vector2(x, sy - 2.0), inner, PI, TAU, 22, Color(1.0, 0.88, 0.52, 0.86), 2.0)
	for tick_i in range(4):
		var a := PI + float(tick_i) * PI / 3.0
		var dir := Vector2(cos(a), sin(a))
		draw_line(Vector2(x, sy - 2.0) + dir * (outer - 10.0), Vector2(x, sy - 2.0) + dir * (outer - 1.0), Color(1.0, 0.48, 0.36, 0.9 * pulse), 2.0)
	# Descending arrow shadow (sprite-art arrow sheet, no hand-drawn arrow polygon).
	var fall_t := clampf((progress - 0.42) / 0.58, 0.0, 1.0)
	var arrow_y := lerpf(sy - 280.0, sy - 22.0, fall_t * fall_t * 0.82 + fall_t * 0.18)
	var frames := 5
	var cw := float(ARROW_TEX.get_width()) / float(frames)
	var ch := float(ARROW_TEX.get_height())
	var frame := int((age / 3) % frames)
	draw_set_transform(Vector2(x, arrow_y), PI * 0.5, Vector2(2.0, 1.9))
	draw_texture_rect_region(ARROW_TEX, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), Rect2(float(frame) * cw, 0.0, cw, ch), Color(1.0, 0.84, 0.70, warning_alpha * lerpf(0.56, 1.0, fall_t)))
	draw_set_transform(Vector2.ZERO)
	# Vertical guide only inside the warning window as a falling light thread.
	if progress > 0.38:
		draw_line(Vector2(x, sy - 330.0), Vector2(x, arrow_y - 24.0), Color(1.0, 0.44, 0.36, 0.20 + 0.26 * progress), 1.6)


func _draw_lane_zone(x: float, age: int, telegraph: int, resolved: bool) -> void:
	var half := LANE_WIDTH * 0.5
	var top := FLOOR_Y - 720.0
	var bottom := FLOOR_Y + DepthPlane.MAX_Z
	var belt_top := FLOOR_Y + DepthPlane.MIN_Z
	var belt_h := DepthPlane.MAX_Z - DepthPlane.MIN_Z
	var active_started := age >= telegraph
	var pulsing := 0.68 + 0.32 * sin(float(age) * 0.42)
	if active_started:
		if resolved:
			return
		draw_rect(Rect2(x - half, top, LANE_WIDTH, bottom - top), Color(1.0, 0.24, 0.28, 0.22), true)
		draw_rect(Rect2(x - half, belt_top, LANE_WIDTH, belt_h), Color(1.0, 0.30, 0.30, 0.30), true)
		draw_line(Vector2(x - half, top), Vector2(x - half, bottom), Color(1.0, 0.62, 0.40, 0.95), 4.0)
		draw_line(Vector2(x + half, top), Vector2(x + half, bottom), Color(1.0, 0.62, 0.40, 0.95), 4.0)
		return
	var progress := clampf(float(age) / float(maxi(1, telegraph)), 0.0, 1.0)
	# Scroll-like vertical lane: translucent vermilion wash across full Z belt, twin cinnabar borders and accelerated falling strokes.
	draw_rect(Rect2(x - half, top, LANE_WIDTH, bottom - top), Color(1.0, 0.25, 0.27, 0.055 + 0.07 * progress), true)
	draw_rect(Rect2(x - half, belt_top, LANE_WIDTH, belt_h), Color(1.0, 0.28, 0.28, 0.10 + 0.14 * progress), true)
	for edge_i in range(3):
		var off := half - 4.0 - float(edge_i) * 5.0
		var ea := (0.52 - 0.12 * float(edge_i)) * pulsing
		draw_line(Vector2(x - off, top), Vector2(x - off, bottom), Color(1.0, 0.30, 0.31, ea), 2.2 if edge_i == 0 else 1.3)
		draw_line(Vector2(x + off, top), Vector2(x + off, bottom), Color(1.0, 0.30, 0.31, ea), 2.2 if edge_i == 0 else 1.3)
	var inner_half := lerpf(half - 14.0, 14.0, progress)
	draw_line(Vector2(x - inner_half, top + 4.0), Vector2(x - inner_half, bottom - 4.0), Color(1.0, 0.86, 0.50, 0.48 + 0.30 * progress), 1.6)
	draw_line(Vector2(x + inner_half, top + 4.0), Vector2(x + inner_half, bottom - 4.0), Color(1.0, 0.86, 0.50, 0.48 + 0.30 * progress), 1.6)
	var frames := 5
	var cw := float(ARROW_TEX.get_width()) / float(frames)
	var ch := float(ARROW_TEX.get_height())
	for k in range(5):
		var col_off := (float(k) - 2.0) * (half - 22.0) / 2.0
		var speed := 22.0 + 3.5 * float(k % 2)
		var fall_y := top + fmod(float(age) * speed + float(k) * 191.0, maxf(1.0, bottom - top))
		var frame := int((age / 2 + k) % frames)
		draw_set_transform(Vector2(x + col_off, fall_y), PI * 0.5, Vector2(1.45, 1.5))
		draw_texture_rect_region(ARROW_TEX, Rect2(-cw * 0.5, -ch * 0.5, cw, ch), Rect2(float(frame) * cw, 0.0, cw, ch), Color(1.0, 0.72, 0.62, 0.64 + 0.28 * progress))
		draw_set_transform(Vector2.ZERO)
