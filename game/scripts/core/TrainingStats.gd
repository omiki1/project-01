class_name TrainingStats
extends Node

## Read-only practice statistics for the free-arena training dummy (Wave 11 / R4).
## Subscribes to the same CombatDirector event stream InkRecorder uses plus
## hit_visual_event (which carries the post-mitigation damage number), so the
## panel never opens a second damage channel and never writes progress/save data.
## Only ArenaSession activates it, and only while wave == 1 (木桩练习) is fighting.

const WINDOW_FRAMES := 600 ## 10 seconds at the fixed 60 Hz combat tick.
const MAX_RECENT_INPUTS := 8
const MAX_ROLLING_HITS := 4096

var active: bool = false
var player: PlayerController = null

var max_combo: int = 0
var total_damage: int = 0
var total_hits: int = 0
var poise_break_count: int = 0
var last_break_frames: int = -1
var best_break_frames: int = -1

var _connected: bool = false
var _move_hits: Dictionary = {} ## StringName -> int
var _move_damage: Dictionary = {} ## StringName -> int
var _rolling: Array[Dictionary] = [] ## {frame:int, damage:int, move:StringName}
var _pending_moves: Array[StringName] = []
var _break_clock_start: int = -1
var _recent_inputs: Array[String] = []
var _seen_input_keys: Dictionary = {} ## "frame:action" -> true


func setup(p_player: PlayerController) -> void:
	player = p_player
	if not _connected:
		CombatDirector.hit_resolved.connect(_on_hit_resolved)
		CombatDirector.combo_changed.connect(_on_combo_changed)
		CombatDirector.poise_broken.connect(_on_poise_broken)
		CombatDirector.hit_visual_event.connect(_on_hit_visual)
		_connected = true


func dispose() -> void:
	if _connected:
		CombatDirector.hit_resolved.disconnect(_on_hit_resolved)
		CombatDirector.combo_changed.disconnect(_on_combo_changed)
		CombatDirector.poise_broken.disconnect(_on_poise_broken)
		CombatDirector.hit_visual_event.disconnect(_on_hit_visual)
		_connected = false
	active = false


func reset() -> void:
	max_combo = 0
	total_damage = 0
	total_hits = 0
	poise_break_count = 0
	last_break_frames = -1
	best_break_frames = -1
	_move_hits.clear()
	_move_damage.clear()
	_rolling.clear()
	_pending_moves.clear()
	_break_clock_start = -1
	_recent_inputs.clear()
	_seen_input_keys.clear()


func _is_training_target(target: Node) -> bool:
	return target is EnemyController and (target as EnemyController).archetype == EnemyController.Archetype.TRAINING_DUMMY


func _on_hit_resolved(attacker: Node, target: Node, _effect: HitEffectData, move_id: StringName) -> void:
	if not active or attacker != player or not _is_training_target(target):
		return
	var frame: int = CombatDirector.physics_frame
	if _break_clock_start < 0:
		_break_clock_start = frame
	_move_hits[move_id] = int(_move_hits.get(move_id, 0)) + 1
	_pending_moves.append(move_id)


func _on_hit_visual(_world_pos: Vector2, damage: int, _facing: int, _kind: StringName) -> void:
	if not active:
		return
	var move_id: StringName = &"other"
	if not _pending_moves.is_empty():
		move_id = _pending_moves.pop_front()
	var dealt: int = maxi(0, damage)
	if dealt <= 0 and move_id == &"other":
		return
	total_damage += dealt
	total_hits += 1
	_move_damage[move_id] = int(_move_damage.get(move_id, 0)) + dealt
	_rolling.append({"frame": CombatDirector.physics_frame, "damage": dealt, "move": move_id})
	if _rolling.size() > MAX_ROLLING_HITS:
		_rolling.pop_front()


func _on_combo_changed(count: int, _label: String) -> void:
	if active and count > max_combo:
		max_combo = count


func _on_poise_broken(target: Node, _world_pos: Vector2) -> void:
	if not active or not _is_training_target(target):
		return
	poise_break_count += 1
	if _break_clock_start >= 0:
		var spent: int = maxi(0, CombatDirector.physics_frame - _break_clock_start)
		last_break_frames = spent
		if best_break_frames < 0 or spent < best_break_frames:
			best_break_frames = spent
	_break_clock_start = -1


## Input echo is recorded from _input events, not by polling InputBuffer:
## the player consumes+drops buffered entries within a frame or two, so a
## physics poll would race the consumption and miss most real presses.
func _input(event: InputEvent) -> void:
	if not active:
		return
	for action: StringName in InputBuffer.TRACKED_ACTIONS:
		if event.is_action_pressed(action):
			record_input(action, _held_direction())
			return


func _held_direction() -> Vector2i:
	var x: int = 0
	var y: int = 0
	if InputMap.has_action(&"move_right") and Input.is_action_pressed(&"move_right"):
		x += 1
	if InputMap.has_action(&"move_left") and Input.is_action_pressed(&"move_left"):
		x -= 1
	if InputMap.has_action(&"aim_down") and Input.is_action_pressed(&"aim_down"):
		y += 1
	if InputMap.has_action(&"aim_up") and Input.is_action_pressed(&"aim_up"):
		y -= 1
	return Vector2i(x, y)


func record_input(action: StringName, dir: Vector2i) -> void:
	var key: String = "%d:%s" % [CombatDirector.physics_frame, String(action)]
	if _seen_input_keys.has(key):
		return
	if _seen_input_keys.size() > 512:
		_seen_input_keys.clear()
	_seen_input_keys[key] = true
	_recent_inputs.append(_input_label(action, dir))
	while _recent_inputs.size() > MAX_RECENT_INPUTS:
		_recent_inputs.pop_front()


func _input_label(action: StringName, dir: Vector2i) -> String:
	var arrow: String = ""
	if dir.y < 0:
		arrow = "↑"
	elif dir.y > 0:
		arrow = "↓"
	elif dir.x < 0:
		arrow = "←"
	elif dir.x > 0:
		arrow = "→"
	var name: String = String(action)
	match action:
		&"attack_light":
			name = "轻"
		&"attack_heavy":
			name = "重"
		&"jump":
			name = "跳"
		&"dash":
			name = "闪"
		&"skill_i":
			name = "I"
		&"skill_o":
			name = "O"
	return arrow + name


func recent_dps(now_frame: int) -> int:
	var window_start: int = now_frame - WINDOW_FRAMES
	var sum: int = 0
	for hit: Dictionary in _rolling:
		if int(hit.get("frame", -1)) > window_start:
			sum += int(hit.get("damage", 0))
	return int(round(float(sum) / (float(WINDOW_FRAMES) / 60.0)))


func session_dps(elapsed_sec: float) -> int:
	if elapsed_sec <= 0.05:
		return 0
	return int(round(float(total_damage) / elapsed_sec))


func move_label(move_id: StringName) -> String:
	if player != null and player.moves != null:
		var data: Variant = player.moves.get(move_id)
		if data is MoveData:
			var display: String = (data as MoveData).display_name
			if not display.is_empty():
				return display
	return String(move_id)


## Returns up to `limit` rows of [display_label, hit_count, damage], sorted by
## hit count descending then move id ascending so equal counts stay deterministic.
func top_moves(limit: int) -> Array:
	var ids: Array[StringName] = []
	for key: Variant in _move_hits.keys():
		ids.append(key as StringName)
	ids.sort_custom(func(a: StringName, b: StringName) -> bool:
		var ca: int = int(_move_hits.get(a, 0))
		var cb: int = int(_move_hits.get(b, 0))
		if ca != cb:
			return ca > cb
		return String(a) < String(b))
	var rows: Array = []
	for i in range(mini(limit, ids.size())):
		var move_id: StringName = ids[i]
		rows.append([move_label(move_id), int(_move_hits.get(move_id, 0)), int(_move_damage.get(move_id, 0))])
	return rows


func recent_inputs_text() -> String:
	if _recent_inputs.is_empty():
		return "—"
	return " → ".join(_recent_inputs)
