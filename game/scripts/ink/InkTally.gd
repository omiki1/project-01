class_name InkTally
extends RefCounted

enum HitFamily { LIGHT, HEAVY, LAUNCHER, AERIAL, DASH, ARTS }

var hits: Array[int] = [0, 0, 0, 0, 0, 0]
var perfect_dodges: int = 0
var blade_clashes: int = 0
var projectile_deflects: int = 0
var executions: int = 0
var poise_breaks: int = 0
var counter_breaks: int = 0
var back_breaks: int = 0
var kills: int = 0
var boss_kills: int = 0
var damage_taken: int = 0
var damage_events: int = 0
var max_combo: int = 0


func record_hit(family: HitFamily) -> void:
	hits[int(family)] += 1


func total_hits() -> int:
	var total := 0
	for value in hits:
		total += value
	return total


func distinct_hit_families() -> int:
	var count := 0
	for value in hits:
		if value > 0:
			count += 1
	return count


func defense_events() -> int:
	return perfect_dodges + projectile_deflects + blade_clashes


func finisher_events() -> int:
	return executions * 2 + poise_breaks + counter_breaks + back_breaks


func duplicate_tally() -> InkTally:
	var copy := InkTally.new()
	copy.hits.assign(hits)
	copy.perfect_dodges = perfect_dodges
	copy.blade_clashes = blade_clashes
	copy.projectile_deflects = projectile_deflects
	copy.executions = executions
	copy.poise_breaks = poise_breaks
	copy.counter_breaks = counter_breaks
	copy.back_breaks = back_breaks
	copy.kills = kills
	copy.boss_kills = boss_kills
	copy.damage_taken = damage_taken
	copy.damage_events = damage_events
	copy.max_combo = max_combo
	return copy


func canonical_text() -> String:
	var hit_parts: Array[String] = []
	for value in hits:
		hit_parts.append(str(value))
	return "h:%s|d:%d|c:%d|r:%d|e:%d|p:%d|cx:%d|bx:%d|k:%d|bk:%d|dt:%d|de:%d|mc:%d" % [
		",".join(hit_parts), perfect_dodges, blade_clashes, projectile_deflects, executions,
		poise_breaks, counter_breaks, back_breaks, kills, boss_kills, damage_taken, damage_events, max_combo,
	]


func to_dict() -> Dictionary:
	return {
		"hits": hits.duplicate(),
		"perfect_dodges": perfect_dodges,
		"blade_clashes": blade_clashes,
		"projectile_deflects": projectile_deflects,
		"executions": executions,
		"poise_breaks": poise_breaks,
		"counter_breaks": counter_breaks,
		"back_breaks": back_breaks,
		"kills": kills,
		"boss_kills": boss_kills,
		"damage_taken": damage_taken,
		"damage_events": damage_events,
		"max_combo": max_combo,
	}


static func from_dict(data: Dictionary) -> InkTally:
	var tally := InkTally.new()
	var raw_hits: Variant = data.get("hits", [])
	if raw_hits is Array:
		var source: Array = raw_hits
		for i in range(mini(6, source.size())):
			tally.hits[i] = maxi(0, int(source[i]))
	tally.perfect_dodges = maxi(0, int(data.get("perfect_dodges", 0)))
	tally.blade_clashes = maxi(0, int(data.get("blade_clashes", 0)))
	tally.projectile_deflects = maxi(0, int(data.get("projectile_deflects", 0)))
	tally.executions = maxi(0, int(data.get("executions", 0)))
	tally.poise_breaks = maxi(0, int(data.get("poise_breaks", 0)))
	tally.counter_breaks = maxi(0, int(data.get("counter_breaks", 0)))
	tally.back_breaks = maxi(0, int(data.get("back_breaks", 0)))
	tally.kills = maxi(0, int(data.get("kills", 0)))
	tally.boss_kills = maxi(0, int(data.get("boss_kills", 0)))
	tally.damage_taken = maxi(0, int(data.get("damage_taken", 0)))
	tally.damage_events = maxi(0, int(data.get("damage_events", 0)))
	tally.max_combo = maxi(0, int(data.get("max_combo", 0)))
	return tally
