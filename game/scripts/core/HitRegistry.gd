class_name HitRegistry
extends RefCounted

var _seen_hits: Dictionary = {}
var _seen_perfect_dodges: Dictionary = {}

# Upper bound for perfect-dodge dedup keys; oldest entries are evicted beyond this.
const MAX_SEEN_PERFECT_DODGES := 256


func register_hit(attacker_id: int, attack_instance_id: int, segment_index: int, target_id: int) -> bool:
	var key := "%d:%d:%d:%d" % [attacker_id, attack_instance_id, segment_index, target_id]
	if _seen_hits.has(key):
		return false
	_seen_hits[key] = true
	return true


func register_perfect_dodge(enemy_id: int, attack_instance_id: int) -> bool:
	var key := "pd:%d:%d" % [enemy_id, attack_instance_id]
	if _seen_perfect_dodges.has(key):
		return false
	_seen_perfect_dodges[key] = true
	while _seen_perfect_dodges.size() > MAX_SEEN_PERFECT_DODGES:
		_seen_perfect_dodges.erase(_seen_perfect_dodges.keys()[0])
	return true


func prune_attacker_old_instances(attacker_id: int, keep_instance_id: int) -> void:
	var prefix := "%d:" % attacker_id
	var keep_prefix := "%d:%d:" % [attacker_id, keep_instance_id]
	var to_remove: Array[String] = []
	for k: String in _seen_hits.keys():
		if k.begins_with(prefix) and not k.begins_with(keep_prefix):
			to_remove.append(k)
	for k: String in to_remove:
		_seen_hits.erase(k)
	var pd_prefix := "pd:%d:" % attacker_id
	var pd_keep := "pd:%d:%d" % [attacker_id, keep_instance_id]
	var pd_to_remove: Array[String] = []
	for k: String in _seen_perfect_dodges.keys():
		if k.begins_with(pd_prefix) and k != pd_keep:
			pd_to_remove.append(k)
	for k: String in pd_to_remove:
		_seen_perfect_dodges.erase(k)


func clear() -> void:
	_seen_hits.clear()
	_seen_perfect_dodges.clear()
