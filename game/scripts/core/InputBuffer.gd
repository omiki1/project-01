class_name InputBuffer
extends Node

class Entry:
	extends RefCounted
	var action: StringName
	var direction_snapshot: Vector2i
	var pressed_frame: int
	var remaining_frames: int
	var consumed: bool = false

	func _init(p_action: StringName, p_dir: Vector2i, p_frame: int, p_ttl: int) -> void:
		action = p_action
		direction_snapshot = p_dir
		pressed_frame = p_frame
		remaining_frames = p_ttl


const TRACKED_ACTIONS: Array[StringName] = [
	&"dash",
	&"skill_i",
	&"skill_o",
	&"jump",
	&"attack_heavy",
	&"attack_light",
]

const ACTION_PRIORITY: Dictionary = {
	&"dash": 40,
	&"skill_i": 36,
	&"skill_o": 35,
	&"jump": 30,
	&"attack_heavy": 20,
	&"attack_light": 10,
}

@export_range(4, 14) var default_ttl_frames: int = 10

var _entries: Array[Entry] = []


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS


func sample_live_input(current_frame: int, dir_snapshot: Vector2i) -> void:
	for action: StringName in TRACKED_ACTIONS:
		if Input.is_action_just_pressed(action):
			push_action(action, dir_snapshot, current_frame)


func push_action(action: StringName, dir_snapshot: Vector2i, current_frame: int) -> void:
	for existing: Entry in _entries:
		if not existing.consumed and existing.action == action and existing.pressed_frame == current_frame:
			existing.direction_snapshot = dir_snapshot
			existing.remaining_frames = default_ttl_frames
			return
	var entry := Entry.new(action, dir_snapshot, current_frame, default_ttl_frames)
	_entries.append(entry)


## Hitstop freeze exemption: when in_hitstop is true, entries keep their TTL so buffered
## inputs during a 6f launcher hitstop fire cleanly on the first unfrozen frame.
func tick(in_hitstop: bool) -> void:
	var kept: Array[Entry] = []
	for e: Entry in _entries:
		if e.consumed:
			continue
		if not in_hitstop:
			e.remaining_frames -= 1
		if e.remaining_frames > 0:
			kept.append(e)
	_entries = kept


func has_action(action: StringName) -> bool:
	for e: Entry in _entries:
		if not e.consumed and e.action == action and e.remaining_frames > 0:
			return true
	return false


func consume_action(action: StringName) -> Entry:
	for i in range(_entries.size() - 1, -1, -1):
		var e: Entry = _entries[i]
		if not e.consumed and e.action == action and e.remaining_frames > 0:
			e.consumed = true
			return e
	return null


func peek_highest_priority(allowed_actions: Array[StringName]) -> Entry:
	var best: Entry = null
	var best_prio: int = -1
	for e: Entry in _entries:
		if e.consumed or e.remaining_frames <= 0:
			continue
		if not allowed_actions.has(e.action):
			continue
		var prio: int = int(ACTION_PRIORITY.get(e.action, 0))
		if prio > best_prio or (prio == best_prio and best != null and e.pressed_frame > best.pressed_frame):
			best_prio = prio
			best = e
	return best


func consume_entry(entry: Entry) -> void:
	if entry != null:
		entry.consumed = true


func clear() -> void:
	_entries.clear()


func describe_active() -> String:
	if _entries.is_empty():
		return "(empty)"
	var parts: PackedStringArray = []
	for e: Entry in _entries:
		if not e.consumed and e.remaining_frames > 0:
			parts.append("%s(%df)" % [String(e.action), e.remaining_frames])
	return ", ".join(parts) if not parts.is_empty() else "(empty)"
