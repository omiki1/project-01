class_name CustomComboManager
extends RefCounted

## Player Custom Combo & Action-Pack Manager (自创连段工坊核心引擎).
## Supports:
## - 4 Combat Style Presets ("官方面板" / "飞燕空战流" / "狂刃碎甲流" / "玩家自创")
## - 3 Editable 1..6-step custom chains (Ground J-Start, Ground K-Start, Air J-Start)
## - Step-indexed resolution so players can place ANY move in ANY order (even repeating moves!)
## - 2 Switchable Hero Action Packs ("狂刀浪客 · MH3 三段高帧" / "鬼面影忍 · MH2 经典")
## - Automatic JSON persistence to user://custom_combos.json (disabled in headless/test mode
##   and while ProgressionManager persistence is suspended, e.g. during 临帖 trials)

const SAVE_PATH := "user://custom_combos.json"
const SaveFileHelper := preload("res://scripts/core/SaveFile.gd")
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

## 8 Equipable I / O Active Skills (freely mix & match in Workshop or via presets!)
const SKILL_ORDER: Array[StringName] = [
	&"skill_thunder_flash",
	&"skill_dragon_ascend",
	&"skill_moon_vortex",
	&"skill_phantom_barrage",
	&"skill_crimson_cleave",
	&"skill_meteor_drop",
	&"skill_iaido_judgement",
	&"skill_blade_tempest",
]

## Chapter-progression level gates for the 8 workshop skills, grouped in SKILL_ORDER
## order: Lv.5 unlocks 2, Lv.10 unlocks 3 more, Lv.15 unlocks the final 3.
## Free Play (enforce_skill_tree off) and MAX_LEVEL trial loadouts bypass these gates
## via ProgressionManager.is_move_unlocked().
const SKILL_REQUIRED_LEVELS: Dictionary = {
	&"skill_thunder_flash": 5,
	&"skill_dragon_ascend": 5,
	&"skill_moon_vortex": 10,
	&"skill_phantom_barrage": 10,
	&"skill_crimson_cleave": 10,
	&"skill_meteor_drop": 15,
	&"skill_iaido_judgement": 15,
	&"skill_blade_tempest": 15,
}

const SKILL_META: Dictionary = {
	&"skill_thunder_flash": {
		"name": "雷切·瞬影斩", "short": "雷切瞬影", "cd": 3.5,
		"color": Color("46e8ff"), "tag": "雷电突进·破招", "desc": "无敌雷闪贯穿300px，58破韧",
	},
	&"skill_dragon_ascend": {
		"name": "烈焰·升龙破", "short": "烈焰升龙", "cd": 4.0,
		"color": Color("ff9e3d"), "tag": "霸体挑空·升空", "desc": "三段烈焰带飞敌群直切空战",
	},
	&"skill_moon_vortex": {
		"name": "寒月·旋风吸影", "short": "寒月吸影", "cd": 4.5,
		"color": Color("7ce7ff"), "tag": "260px聚怪·四连", "desc": "吸附周围敌人并四连滞空控制",
	},
	&"skill_phantom_barrage": {
		"name": "绝影·八方瞬斩", "short": "绝影八斩", "cd": 5.5,
		"color": Color("c774ff"), "tag": "五段暗影·弹墙", "desc": "高速五段紫影乱舞+弹墙终结",
	},
	&"skill_crimson_cleave": {
		"name": "血月·断岳斩", "short": "血月断岳", "cd": 6.5,
		"color": Color("ff474d"), "tag": "70韧破甲重斩", "desc": "无敌重斩70韧破甲并挑飞",
	},
	&"skill_meteor_drop": {
		"name": "天降·陨星裂地", "short": "陨星裂地", "cd": 4.5,
		"color": Color("ff7630"), "tag": "320px烈焰砸地", "desc": "跃起/空中下砸触发大范围弹地",
	},
	&"skill_iaido_judgement": {
		"name": "居合·空间裂断", "short": "空间裂断", "cd": 6.0,
		"color": Color("ffd866"), "tag": "380px瞬发居合", "desc": "免蓄力全屏双段拔刀+延迟斩",
	},
	&"skill_blade_tempest": {
		"name": "疾风·护体刀阵", "short": "护体刀阵", "cd": 5.0,
		"color": Color("54f0a8"), "tag": "360°无敌+回15血", "desc": "震飞敌群挑空并回复15血/刷空冲",
	},
}

static var _loaded: bool = false
static var _test_mode := false
static var preset_id: StringName = &"default"
static var hero_pack_id: StringName = &"ronin_mh3"
static var skill_i_id: StringName = &"skill_thunder_flash"
static var skill_o_id: StringName = &"skill_crimson_cleave"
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
	_test_mode = true
	_loaded = true
	preset_id = &"default"
	hero_pack_id = &"ronin_mh3"
	skill_i_id = &"skill_thunder_flash"
	skill_o_id = &"skill_crimson_cleave"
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
		match new_preset:
			&"sky_dancer":
				skill_i_id = &"skill_dragon_ascend"
				skill_o_id = &"skill_meteor_drop"
			&"armor_crusher":
				skill_i_id = &"skill_moon_vortex"
				skill_o_id = &"skill_crimson_cleave"
			&"default":
				skill_i_id = &"skill_thunder_flash"
				skill_o_id = &"skill_crimson_cleave"
		if persist:
			save_to_disk()


static func get_skill_for_slot(slot: StringName) -> StringName:
	ensure_loaded()
	return skill_i_id if slot == &"i" else skill_o_id


static func set_skill_slot(slot: StringName, skill_id: StringName, persist: bool = true) -> void:
	ensure_loaded()
	if not (skill_id in SKILL_ORDER):
		return
	if slot == &"i":
		skill_i_id = skill_id
	else:
		skill_o_id = skill_id
	if persist:
		save_to_disk()


static func cycle_skill_slot(slot: StringName, delta: int = 1) -> StringName:
	ensure_loaded()
	var cur := get_skill_for_slot(slot)
	var idx := SKILL_ORDER.find(cur)
	if idx < 0:
		idx = 0
	var next_id := SKILL_ORDER[posmod(idx + delta, SKILL_ORDER.size())]
	set_skill_slot(slot, next_id)
	return next_id


static func get_skill_meta(skill_id: StringName) -> Dictionary:
	return SKILL_META.get(skill_id, SKILL_META[&"skill_thunder_flash"])


## Minimum character level for a workshop skill; unknown skills default to Lv.1 (ungated).
static func get_skill_required_level(skill_id: StringName) -> int:
	return int(SKILL_REQUIRED_LEVELS.get(skill_id, 1))


static func get_skill_synergy_label() -> String:
	ensure_loaded()
	var pair := [skill_i_id, skill_o_id]
	if &"skill_dragon_ascend" in pair and &"skill_meteor_drop" in pair:
		return "连携推荐【龙陨天坠】：I 升龙带飞 → 空连 → O 陨星裂地弹起"
	if &"skill_moon_vortex" in pair and &"skill_crimson_cleave" in pair:
		return "连携推荐【聚怪血月处决】：I 寒月聚怪 → O 70韧破甲处决"
	if &"skill_thunder_flash" in pair and &"skill_phantom_barrage" in pair:
		return "连携推荐【雷影极速乱舞】：I 雷闪突进破招 → O 五段紫影瞬上S评"
	if &"skill_iaido_judgement" in pair and &"skill_blade_tempest" in pair:
		return "连携推荐【居合攻守全能】：I 全屏裂断压制 → O 护体回血反打"
	if &"skill_moon_vortex" in pair and &"skill_iaido_judgement" in pair:
		return "连携推荐【吸影空间斩】：I 旋风聚拢敌群 → O 380px 贯穿全清"
	if skill_i_id == skill_o_id:
		return "双槽同技【双重连发】：可连续释放两轮 %s（I→O 互相取消减CD）" % String(get_skill_meta(skill_i_id)["short"])
	return "自由双技连携：任意招式命中均可接 I / O 取消，I→O 互连额外返还 0.6s 冷却"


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
			if next_step["input"] == input_action and ProgressionManager.is_move_unlocked(next_step["move_id"]):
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
			if not chain.is_empty() and ProgressionManager.is_move_unlocked(chain[0]["move_id"]):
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
	if _test_mode or ProgressionManager.is_persistence_suspended() or DisplayServer.get_name() == "headless":
		return
	var payload := {
		"preset_id": String(preset_id),
		"hero_pack_id": String(hero_pack_id),
		"skill_i_id": String(skill_i_id),
		"skill_o_id": String(skill_o_id),
		"custom_chains": {},
	}
	for cid: StringName in CHAIN_ORDER:
		var arr: Array = []
		for s: Dictionary in custom_chains.get(cid, []):
			arr.append({"move_id": String(s["move_id"]), "input": String(s["input"])})
		payload["custom_chains"][String(cid)] = arr
	var err := SaveFileHelper.write_text_atomic(SAVE_PATH, JSON.stringify(payload, "  "))
	if err != OK:
		push_warning("CustomComboManager: failed to save %s (%s)" % [SAVE_PATH, error_string(err)])


static func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed := SaveFileHelper.load_json_dict(SAVE_PATH)
	if parsed.is_empty():
		return
	var pid := StringName(parsed.get("preset_id", "default"))
	if pid in PRESET_ORDER:
		preset_id = pid
	var hpid := StringName(parsed.get("hero_pack_id", "ronin_mh3"))
	if hpid in HERO_PACK_ORDER:
		hero_pack_id = hpid
	var si := StringName(parsed.get("skill_i_id", "skill_thunder_flash"))
	if si in SKILL_ORDER:
		skill_i_id = si
	var so := StringName(parsed.get("skill_o_id", "skill_crimson_cleave"))
	if so in SKILL_ORDER:
		skill_o_id = so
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
