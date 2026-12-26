class_name MoonLibrary
extends RefCounted

## Data-driven 「月相试炼（月令）」registry (Playbook 阶段 5, U3 §3).
## A moon edict is a modifier rule dictionary consumed by generic hooks in
## CombatArena / ChapterBoss; no boss code ever branches on a moon id.
## All magnitudes below are default proposals (U3 §3.2), tunable in this table.

const NONE_ID: StringName = &""
const DAILY_ID: StringName = &"moon_daily"

# The four drawable edicts (resolve_for_seed draws from this pool only).
const MOON_ORDER: Array[StringName] = [
	&"moon_longnight", &"moon_bloodmoon", &"moon_residual_lamp", &"moon_still_lake",
]

# Menu cycle order: none / daily-auto / the four edicts. index_of/moon_id_at
# address this list (mirrors TrialLibrary.index_of over its selectable order).
const SELECTION_ORDER: Array[StringName] = [
	NONE_ID, DAILY_ID, &"moon_longnight", &"moon_bloodmoon", &"moon_residual_lamp", &"moon_still_lake",
]

const MOONS: Dictionary = {
	NONE_ID: {
		"id": NONE_ID, "index": 0, "title": "无月令", "scroll_suffix": "",
		"banner_color": Color("fff1d1"), "bgm_track": &"",
		"tempo_mult": 1.00, "telegraph_mult": 1.00,
		"hp_mult": 1.00, "poise_mult": 1.00,
		"summons_enabled": true, "heal_between_hp": 35, "ult_gauge_start": 100.0,
		"gallery_suffix": "",
	},
	&"moon_longnight": {
		"id": &"moon_longnight", "index": 1, "title": "长夜令", "scroll_suffix": "长夜令",
		"banner_color": Color("8ea0ff"), "bgm_track": &"sky_ribbon",
		"tempo_mult": 0.90, "telegraph_mult": 1.15,
		"hp_mult": 1.00, "poise_mult": 1.00,
		"summons_enabled": false, "heal_between_hp": 50, "ult_gauge_start": 100.0,
		"gallery_suffix": "_longnight",
	},
	&"moon_bloodmoon": {
		"id": &"moon_bloodmoon", "index": 2, "title": "血月令", "scroll_suffix": "血月令",
		"banner_color": Color("ff617a"), "bgm_track": &"boss_bloom",
		"tempo_mult": 1.08, "telegraph_mult": 1.00,
		"hp_mult": 1.15, "poise_mult": 1.00,
		"summons_enabled": true, "heal_between_hp": 20, "ult_gauge_start": 100.0,
		"gallery_suffix": "_bloodmoon",
	},
	&"moon_residual_lamp": {
		"id": &"moon_residual_lamp", "index": 3, "title": "残灯令", "scroll_suffix": "残灯令",
		"banner_color": Color("ffb05c"), "bgm_track": &"duel_ink",
		"tempo_mult": 1.15, "telegraph_mult": 1.00,
		"hp_mult": 0.85, "poise_mult": 0.80,
		"summons_enabled": true, "heal_between_hp": 0, "ult_gauge_start": 100.0,
		"gallery_suffix": "_residual_lamp",
	},
	&"moon_still_lake": {
		"id": &"moon_still_lake", "index": 4, "title": "静湖令", "scroll_suffix": "静湖令",
		"banner_color": Color("7fdcff"), "bgm_track": &"duel_ink",
		"tempo_mult": 0.85, "telegraph_mult": 1.25,
		"hp_mult": 1.00, "poise_mult": 1.10,
		"summons_enabled": false, "heal_between_hp": 35, "ult_gauge_start": 100.0,
		"gallery_suffix": "_still_lake",
	},
}


static func get_moon(moon_id: StringName) -> Dictionary:
	return (MOONS.get(moon_id, {}) as Dictionary).duplicate(true)


static func baseline() -> Dictionary:
	return get_moon(NONE_ID)


static func is_selectable(selection: StringName) -> bool:
	return SELECTION_ORDER.has(selection)


static func index_of(selection: StringName) -> int:
	return SELECTION_ORDER.find(selection)


static func moon_id_at(index: int) -> StringName:
	if index < 0 or index >= SELECTION_ORDER.size():
		return NONE_ID
	return SELECTION_ORDER[index]


static func next_selection(selection: StringName) -> StringName:
	return SELECTION_ORDER[posmod(index_of(selection) + 1, SELECTION_ORDER.size())]


static func selection_label(selection: StringName) -> String:
	if selection == DAILY_ID:
		var daily := get_moon(moon_id_for(selection))
		return "%s（每日）" % String(daily.get("title", "月令"))
	if selection == NONE_ID:
		return "无月令"
	var def := get_moon(selection)
	return String(def.get("title", "无月令"))


## Pure deterministic draw: the same seed always yields the same edict.
static func resolve_for_seed(seed_value: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var pick: int = rng.randi_range(0, MOON_ORDER.size() - 1)
	return get_moon(MOON_ORDER[pick])


static func daily_seed_for_date(year: int, month: int, day: int) -> int:
	return year * 372 + month * 31 + day


static func daily_seed() -> int:
	var d: Dictionary = Time.get_date_dict_from_system()
	return daily_seed_for_date(int(d.get("year", 0)), int(d.get("month", 0)), int(d.get("day", 0)))


## Player selection wins over the daily seed: an explicit edict (or explicit
## none) is honored verbatim; only the daily sentinel defers to the seed.
static func moon_id_for(selection: StringName) -> StringName:
	if selection == DAILY_ID:
		return StringName(resolve_for_seed(daily_seed()).get("id", NONE_ID))
	if MOONS.has(selection):
		return selection
	return NONE_ID


static func resolve_for_selection(selection: StringName) -> Dictionary:
	return get_moon(moon_id_for(selection))
