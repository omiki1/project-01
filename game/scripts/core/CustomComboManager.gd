class_name CustomComboManager
extends RefCounted

## Player Custom Combo & Action-Pack Manager (自创连段工坊核心引擎).
## Supports:
## - 4 Combat Style Presets ("官方面板" / "飞燕空战流" / "狂刃碎甲流" / "玩家自创")
## - 3 Editable 1..6-step custom chains (Ground J-Start, Ground K-Start, Air J-Start)
## - Step-indexed resolution so players can place ANY move in ANY order (even repeating moves!)
## - 2 Switchable Hero Action Packs ("狂刀浪客 · MH3 三段高帧" / "鬼面影忍 · MH2 经典")
## - Automatic JSON persistence to user://custom_combos.json (disabled in headless test_mode)

const SAVE_PATH := "user://custom_combos.json"
const MAX_CHAIN_STEPS := 6

const PRESET_ORDER: Array[StringName] = [&"default", &"sky_dancer", &"armor_crusher", &"custom"]
const PRESET_LABELS: Dictionary = {
	&"default": "官方默认 · 全路线 30 招",
	&"sky_dancer": "飞燕空战流 · 滞空连闪",
	&"armor_crusher": "狂刃碎甲流 · 重刃处决",
	&"custom": "玩家自创流 · 自由编排",
}

const HERO_PACK_ORDER: Array[StringName] = [&"ronin_mh3", &"ninja_mh2"]
const HERO_PACK_LABELS: Dictionary = {
	&"ronin_mh3": "狂刀浪客（MH3 · 7/6/9帧三段刀法）",
	&"ninja_mh2": "鬼面影忍（MH2 · 经典双段忍刀）",
}

const CHAIN_ORDER: Array[StringName] = [&"ground_light", &"ground_heavy", &"air_light"]
const CHAIN_LABELS: Dictionary = {
	&"ground_light": "地面轻起手链",
	&"ground_heavy": "地面重起手链",
	&"air_light": "滞空起手链",
}

const GROUND_MOVE_POOL: Array[StringName] = [
	&"ground_x1", &"ground_x2", &"ground_x3", &"ground_x4", &"ground_x5",
	&"ground_launcher_xy", &"ground_upper_up_y", &"ground_heavy_y", &"ground_heavy_y2", &"ground_heavy_y3",
	&"ground_breaker_xxy", &"ground_breaker_y2", &"ground_flurry_xxxy", &"ground_flurry_y2",
	&"ground_x4_y", &"ground_iaido_hold_y", &"iaido_aftershock", &"ground_low_sweep",
	&"dash_pierce_x", &"dash_pierce_x2", &"dash_cyclone_y", &"flash_counter",
]

const AIR_MOVE_POOL: Array[StringName] = [
	&"air_x1", &"air_x2", &"air_x3", &"air_x4",
	&"air_whirlwind_xy", &"air_cyclone_lift", &"air_slam_y", &"air_helm_y", &"flash_counter",
]

static var _loaded: bool = false
static var preset_id: StringName = &"default"
static var hero_pack_id: StringName = &"ronin_mh3"
static var custom_chains: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	custom_chains = _default_custom_chains()
	if DisplayServer.get_name() == "headless":
		return
	load_from_disk()


static func reset_for_tests() -> void:
	_loaded = true
	preset_id = &"default"
	hero_pack_id = &"ronin_mh3"
	custom_chains = _default_custom_chains()


static func _step(move_id: StringName, input_action: StringName) -> Dictionary:
	return {"move_id": move_id, "input": input_action}


static func _default_custom_chains() -> Dictionary:
	return {
		&"ground_light": [
			_step(&"ground_x1", &"attack_light"),
			_step(&"dash_pierce_x2", &"attack_light"),
			_step(&"ground_breaker_xxy", &"attack_light"),
			_step(&"ground_flurry_xxxy", &"attack_light"),
			_step(&"ground_x4_y", &"attack_light"),
			_step(&"ground_flurry_y2", &"attack_heavy"),
		],
		&"ground_heavy": [
			_step(&"ground_heavy_y", &"attack_heavy"),
			_step(&"ground_heavy_y2", &"attack_heavy"),
			_step(&"ground_x5", &"attack_heavy"),
			_step(&"ground_heavy_y3", &"attack_heavy"),
		],
		&"air_light": [
			_step(&"air_x1", &"attack_light"),
			_step(&"air_whirlwind_xy", &"attack_light"),
			_step(&"air_cyclone_lift", &"attack_light"),
			_step(&"air_x4", &"attack_light"),
			_step(&"air_slam_y", &"attack_heavy"),
		],
	}


static func _preset_chains(pid: StringName) -> Dictionary:
	match pid:
		&"sky_dancer":
			return {
				&"ground_light": [
					_step(&"ground_x1", &"attack_light"),
					_step(&"ground_x2", &"attack_light"),
					_step(&"ground_launcher_xy", &"attack_light"),
				],
				&"ground_heavy": [
					_step(&"ground_breaker_xxy", &"attack_heavy"),
					_step(&"ground_breaker_y2", &"attack_heavy"),
				],
				&"air_light": [
					_step(&"air_x1", &"attack_light"),
					_step(&"air_whirlwind_xy", &"attack_light"),
					_step(&"air_cyclone_lift", &"attack_light"),
					_step(&"air_x4", &"attack_light"),
					_step(&"air_slam_y", &"attack_light"),
				],
			}
		&"armor_crusher":
			return {
				&"ground_light": [
					_step(&"dash_pierce_x2", &"attack_light"),
					_step(&"ground_breaker_xxy", &"attack_light"),
					_step(&"ground_flurry_xxxy", &"attack_light"),
					_step(&"ground_x4_y", &"attack_light"),
					_step(&"ground_flurry_y2", &"attack_light"),
				],
				&"ground_heavy": [
					_step(&"ground_heavy_y", &"attack_heavy"),
					_step(&"ground_heavy_y2", &"attack_heavy"),
					_step(&"ground_heavy_y3", &"attack_heavy"),
					_step(&"iaido_aftershock", &"attack_heavy"),
				],
				&"air_light": [
					_step(&"air_whirlwind_xy", &"attack_light"),
					_step(&"air_x4", &"attack_light"),
					_step(&"air_slam_y", &"attack_light"),
				],
			}
		&"custom":
			return custom_chains
		_:
			return {}


static func get_active_chains() -> Dictionary:
	ensure_loaded()
	return _preset_chains(preset_id)


static func get_editable_chain(chain_id: StringName) -> Array:
	ensure_loaded()
	if preset_id in [&"sky_dancer", &"armor_crusher"]:
		return _preset_chains(preset_id).get(chain_id, [])
	return custom_chains.get(chain_id, [])


static func set_preset(new_preset: StringName, persist: bool = true) -> void:
	ensure_loaded()
	if new_preset in PRESET_ORDER:
		preset_id = new_preset
		if persist:
			save_to_disk()


static func cycle_preset(delta: int) -> void:
	ensure_loaded()
	var idx := PRESET_ORDER.find(preset_id)
	if idx < 0:
		idx = 0
	set_preset(PRESET_ORDER[posmod(idx + delta, PRESET_ORDER.size())])


static func set_hero_pack(pack_id: StringName, persist: bool = true) -> void:
	ensure_loaded()
	if pack_id in HERO_PACK_ORDER:
		hero_pack_id = pack_id
		if persist:
			save_to_disk()


static func cycle_hero_pack(delta: int = 1) -> StringName:
	ensure_loaded()
	var idx := HERO_PACK_ORDER.find(hero_pack_id)
	if idx < 0:
		idx = 0
	var next_id := HERO_PACK_ORDER[posmod(idx + delta, HERO_PACK_ORDER.size())]
	set_hero_pack(next_id)
	return next_id


static func _ensure_custom_editable() -> void:
	ensure_loaded()
	if preset_id != &"custom":
		if preset_id in [&"sky_dancer", &"armor_crusher"]:
			var src := _preset_chains(preset_id)
			for cid: StringName in CHAIN_ORDER:
				var cloned: Array = []
				for s: Dictionary in src.get(cid, []):
					cloned.append({"move_id": s["move_id"], "input": s["input"]})
				custom_chains[cid] = cloned
		preset_id = &"custom"


static func get_pool_for_chain(chain_id: StringName) -> Array[StringName]:
	return AIR_MOVE_POOL if chain_id == &"air_light" else GROUND_MOVE_POOL


static func cycle_slot_move(chain_id: StringName, slot_idx: int, delta: int = 1) -> void:
	_ensure_custom_editable()
	var chain: Array = custom_chains.get(chain_id, [])
	if slot_idx < 0 or slot_idx >= chain.size():
		return
	var pool := get_pool_for_chain(chain_id)
	var cur_id: StringName = chain[slot_idx]["move_id"]
	var p_idx := pool.find(cur_id)
	if p_idx < 0:
		p_idx = 0
	chain[slot_idx]["move_id"] = pool[posmod(p_idx + delta, pool.size())]
	save_to_disk()


static func toggle_slot_input(chain_id: StringName, slot_idx: int) -> void:
	_ensure_custom_editable()
	var chain: Array = custom_chains.get(chain_id, [])
	if slot_idx <= 0 or slot_idx >= chain.size():
		return
	var cur_in: StringName = chain[slot_idx]["input"]
	chain[slot_idx]["input"] = &"attack_heavy" if cur_in == &"attack_light" else &"attack_light"
	save_to_disk()


static func add_slot(chain_id: StringName) -> bool:
	_ensure_custom_editable()
	var chain: Array = custom_chains.get(chain_id, [])
	if chain.size() >= MAX_CHAIN_STEPS:
		return false
	var pool := get_pool_for_chain(chain_id)
	var default_input: StringName = &"attack_heavy" if chain_id == &"ground_heavy" else &"attack_light"
	var pick_move: StringName = pool[mini(chain.size(), pool.size() - 1)]
	chain.append(_step(pick_move, default_input))
	save_to_disk()
	return true


static func remove_slot(chain_id: StringName, slot_idx: int = -1) -> bool:
	_ensure_custom_editable()
	var chain: Array = custom_chains.get(chain_id, [])
	if chain.size() <= 1:
		return false
	var target := slot_idx if (slot_idx >= 0 and slot_idx < chain.size()) else (chain.size() - 1)
	chain.remove_at(target)
	# Step 0 keeps the opener key for its chain
	chain[0]["input"] = &"attack_heavy" if chain_id == &"ground_heavy" else &"attack_light"
	save_to_disk()
	return true


static func reset_chain(chain_id: StringName) -> void:
	_ensure_custom_editable()
	var def := _default_custom_chains()
	custom_chains[chain_id] = def[chain_id]
	save_to_disk()


static func set_custom_chain(chain_id: StringName, steps: Array, persist: bool = true) -> void:
	ensure_loaded()
	if not (chain_id in CHAIN_ORDER) or steps.is_empty():
		return
	var cleaned: Array = []
	var pool := get_pool_for_chain(chain_id)
	for i in range(mini(steps.size(), MAX_CHAIN_STEPS)):
		var s: Dictionary = steps[i]
		var mid := StringName(s.get("move_id", pool[0]))
		if not (mid in pool):
			mid = pool[0]
		var inp := StringName(s.get("input", &"attack_light"))
		if i == 0:
			inp = &"attack_heavy" if chain_id == &"ground_heavy" else &"attack_light"
		elif inp != &"attack_light" and inp != &"attack_heavy":
			inp = &"attack_light"
		cleaned.append(_step(mid, inp))
	custom_chains[chain_id] = cleaned
	preset_id = &"custom"
	if persist:
		save_to_disk()


## Resolves the next move inside an active custom/preset sequence.
## Returns {"move_id": StringName, "chain_id": StringName, "step_idx": int} or {} to fall back to ComboGraphData.
static func resolve_next_step(
	active_chain_id: StringName,
	active_step_idx: int,
	from_move_id: StringName,
	input_action: StringName,
	is_grounded: bool,
	dir_snapshot: Vector2i,
	in_dash: bool
) -> Dictionary:
	ensure_loaded()
	if preset_id == &"default" or in_dash:
		return {}
	# Preserve explicit directional specials (W+K launcher, S+K OTG sweep)
	if from_move_id == &"NONE" and input_action == &"attack_heavy" and dir_snapshot.y != 0:
		return {}
	var chains := get_active_chains()
	if chains.is_empty():
		return {}

	# 1. Continue currently active custom chain if next step matches input & air state
	if active_chain_id != &"" and from_move_id != &"NONE":
		var chain: Array = chains.get(active_chain_id, [])
		var next_idx := active_step_idx + 1
		var chain_is_air := active_chain_id == &"air_light"
		if next_idx < chain.size() and chain_is_air == (not is_grounded):
			var next_step: Dictionary = chain[next_idx]
			if next_step["input"] == input_action:
				return {
					"move_id": next_step["move_id"],
					"chain_id": active_chain_id,
					"step_idx": next_idx,
				}

	# 2. Start a custom chain from neutral idle/run/air
	if from_move_id == &"NONE":
		var start_chain_id: StringName = &""
		if not is_grounded and input_action == &"attack_light":
			start_chain_id = &"air_light"
		elif is_grounded and input_action == &"attack_light":
			start_chain_id = &"ground_light"
		elif is_grounded and input_action == &"attack_heavy":
			start_chain_id = &"ground_heavy"
		if start_chain_id != &"":
			var chain: Array = chains.get(start_chain_id, [])
			if not chain.is_empty():
				return {
					"move_id": chain[0]["move_id"],
					"chain_id": start_chain_id,
					"step_idx": 0,
				}

	return {}


static func has_next_custom_step(active_chain_id: StringName, active_step_idx: int) -> bool:
	ensure_loaded()
	if preset_id == &"default" or active_chain_id == &"":
		return false
	var chain: Array = get_active_chains().get(active_chain_id, [])
	return active_step_idx >= 0 and active_step_idx + 1 < chain.size()


static func compute_chain_stats(chain: Array, moves: Dictionary) -> Dictionary:
	var total_hits := 0
	var total_dmg := 0
	var total_poise := 0
	var has_launcher := false
	var has_wall_bounce := false
	var has_slam := false
	for s: Dictionary in chain:
		var m: MoveData = moves.get(s["move_id"], null)
		if m == null:
			continue
		for seg: HitboxSegmentData in m.hitbox_segments:
			total_hits += 1
			if seg.effect != null:
				total_dmg += seg.effect.damage
				total_poise += seg.effect.poise_damage
				if seg.effect.is_launcher:
					has_launcher = true
				if seg.effect.causes_wall_bounce:
					has_wall_bounce = true
				if seg.effect.is_ground_slam:
					has_slam = true
	return {
		"steps": chain.size(),
		"hits": total_hits,
		"damage": total_dmg,
		"poise": total_poise,
		"launcher": has_launcher,
		"wall_bounce": has_wall_bounce,
		"slam": has_slam,
		"breaks_guard": total_poise >= 80,
	}


static func save_to_disk() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var payload := {
		"preset_id": String(preset_id),
		"hero_pack_id": String(hero_pack_id),
		"custom_chains": {},
	}
	for cid: StringName in CHAIN_ORDER:
		var arr: Array = []
		for s: Dictionary in custom_chains.get(cid, []):
			arr.append({"move_id": String(s["move_id"]), "input": String(s["input"])})
		payload["custom_chains"][String(cid)] = arr
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(payload, "  "))
		f.close()


static func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var f := FileAccess.open(SAVE_PATH, FileAccess.READ)
	if f == null:
		return
	var parsed = JSON.parse_string(f.get_as_text())
	f.close()
	if not (parsed is Dictionary):
		return
	var pid := StringName(parsed.get("preset_id", "default"))
	if pid in PRESET_ORDER:
		preset_id = pid
	var hpid := StringName(parsed.get("hero_pack_id", "ronin_mh3"))
	if hpid in HERO_PACK_ORDER:
		hero_pack_id = hpid
	var saved_chains = parsed.get("custom_chains", {})
	if saved_chains is Dictionary:
		for cid: StringName in CHAIN_ORDER:
			var raw = saved_chains.get(String(cid), [])
			if raw is Array and not raw.is_empty():
				var pool := get_pool_for_chain(cid)
				var rebuilt: Array = []
				for i in range(mini(raw.size(), MAX_CHAIN_STEPS)):
					var item = raw[i]
					if not (item is Dictionary):
						continue
					var mid := StringName(item.get("move_id", String(pool[0])))
					if not (mid in pool):
						mid = pool[0]
					var inp := StringName(item.get("input", "attack_light"))
					if i == 0:
						inp = &"attack_heavy" if cid == &"ground_heavy" else &"attack_light"
					rebuilt.append(_step(mid, inp))
				if not rebuilt.is_empty():
					custom_chains[cid] = rebuilt
