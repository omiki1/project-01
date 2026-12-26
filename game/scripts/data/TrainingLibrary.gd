class_name TrainingLibrary
extends RefCounted

## Data-driven 「拆招谱」 registry (Playbook 阶段 5, U3 §2): one row per
## ChapterBoss.Move (14 moves across the three saints). Titles/prompts reuse
## ChapterBoss.WARNINGS verbatim so the on-screen telegraph banner and this
## table never disagree. telegraph_frames are the base (tempo=1) windups in
## ChapterBoss._prepare_strike; cycles_to_master is a default proposal (3).

## Generic success tags sampled by CombatArena each round:
## jump_over (player >=80px above the boss plane during the active window,
## undamaged), perfect_dodge, dash_through (dashing through the move),
## deflect (projectile_deflected), clash (blade_clashed) and back_step
## (player/boss relative-X sign flip while undamaged).
const TAG_JUMP_OVER: StringName = &"jump_over"
const TAG_PERFECT_DODGE: StringName = &"perfect_dodge"
const TAG_DASH_THROUGH: StringName = &"dash_through"
const TAG_DEFLECT: StringName = &"deflect"
const TAG_CLASH: StringName = &"clash"
const TAG_BACK_STEP: StringName = &"back_step"

const TAG_LABELS: Dictionary = {
	TAG_JUMP_OVER: "跃过",
	TAG_PERFECT_DODGE: "极限闪避",
	TAG_DASH_THROUGH: "瞬步穿身",
	TAG_DEFLECT: "弹返",
	TAG_CLASH: "拼刀",
	TAG_BACK_STEP: "穿背",
}

# Menu order: grouped by saint (Warden, Kite, Swordmaster), each saint's
# moves in their in-fight sequence order.
const TRAINING_ORDER: Array[StringName] = [
	&"train_warden_sweep", &"train_warden_hammer", &"train_warden_ember_orb",
	&"train_warden_flame_charge", &"train_warden_magma_pillars",
	&"train_kite_dive", &"train_kite_fan", &"train_kite_gale_vortex", &"train_kite_sky_barrage",
	&"train_sword_cut", &"train_sword_moon", &"train_sword_moon_wave",
	&"train_sword_judgement_cut", &"train_sword_phantom_mirage",
]

const MOVES: Dictionary = {
	&"train_warden_sweep": {
		"id": &"train_warden_sweep", "index": 0, "boss_kind": 0, "move": 0,
		"title": "焚地横扫", "prompt": "跳跃",
		"acceptable": [TAG_JUMP_OVER, TAG_PERFECT_DODGE, TAG_DASH_THROUGH],
		"telegraph_frames": 42, "cycles_to_master": 3,
	},
	&"train_warden_hammer": {
		"id": &"train_warden_hammer", "index": 1, "boss_kind": 0, "move": 1,
		"title": "碎岩重劈", "prompt": "穿背",
		"acceptable": [TAG_BACK_STEP, TAG_DASH_THROUGH, TAG_PERFECT_DODGE, TAG_CLASH],
		"telegraph_frames": 34, "cycles_to_master": 3,
	},
	&"train_warden_ember_orb": {
		"id": &"train_warden_ember_orb", "index": 2, "boss_kind": 0, "move": 6,
		"title": "焚灯火球", "prompt": "挥刀弹返",
		"acceptable": [TAG_DEFLECT, TAG_PERFECT_DODGE, TAG_DASH_THROUGH],
		"telegraph_frames": 34, "cycles_to_master": 3,
	},
	&"train_warden_flame_charge": {
		"id": &"train_warden_flame_charge", "index": 3, "boss_kind": 0, "move": 8,
		"title": "烈焰冲锋", "prompt": "跃起或瞬步",
		"acceptable": [TAG_JUMP_OVER, TAG_DASH_THROUGH, TAG_BACK_STEP, TAG_PERFECT_DODGE],
		"telegraph_frames": 34, "cycles_to_master": 3,
	},
	&"train_warden_magma_pillars": {
		"id": &"train_warden_magma_pillars", "index": 4, "boss_kind": 0, "move": 9,
		"title": "地火熔柱", "prompt": "避开光环",
		"acceptable": [TAG_DASH_THROUGH, TAG_PERFECT_DODGE, TAG_JUMP_OVER],
		"telegraph_frames": 46, "cycles_to_master": 3,
	},
	&"train_kite_dive": {
		"id": &"train_kite_dive", "index": 5, "boss_kind": 1, "move": 2,
		"title": "坠空斩", "prompt": "离开落点",
		"acceptable": [TAG_DASH_THROUGH, TAG_PERFECT_DODGE, TAG_JUMP_OVER],
		"telegraph_frames": 46, "cycles_to_master": 3,
	},
	&"train_kite_fan": {
		"id": &"train_kite_fan", "index": 6, "boss_kind": 1, "move": 5,
		"title": "三羽散射", "prompt": "挥刀弹返",
		"acceptable": [TAG_DEFLECT, TAG_PERFECT_DODGE, TAG_DASH_THROUGH],
		"telegraph_frames": 38, "cycles_to_master": 3,
	},
	&"train_kite_gale_vortex": {
		"id": &"train_kite_gale_vortex", "index": 7, "boss_kind": 1, "move": 10,
		"title": "青岚旋涡", "prompt": "瞬步脱身",
		"acceptable": [TAG_DASH_THROUGH, TAG_BACK_STEP, TAG_PERFECT_DODGE],
		"telegraph_frames": 42, "cycles_to_master": 3,
	},
	&"train_kite_sky_barrage": {
		"id": &"train_kite_sky_barrage", "index": 8, "boss_kind": 1, "move": 11,
		"title": "天羽齐落", "prompt": "挥刀弹返",
		"acceptable": [TAG_DEFLECT, TAG_PERFECT_DODGE, TAG_DASH_THROUGH],
		"telegraph_frames": 36, "cycles_to_master": 3,
	},
	&"train_sword_cut": {
		"id": &"train_sword_cut", "index": 9, "boss_kind": 2, "move": 3,
		"title": "居合连斩", "prompt": "瞬步",
		"acceptable": [TAG_DASH_THROUGH, TAG_BACK_STEP, TAG_PERFECT_DODGE],
		"telegraph_frames": 27, "cycles_to_master": 3,
	},
	&"train_sword_moon": {
		"id": &"train_sword_moon", "index": 10, "boss_kind": 2, "move": 4,
		"title": "绯月断潮", "prompt": "上高台或一闪",
		"acceptable": [TAG_JUMP_OVER, TAG_PERFECT_DODGE, TAG_DASH_THROUGH],
		"telegraph_frames": 64, "cycles_to_master": 3,
	},
	&"train_sword_moon_wave": {
		"id": &"train_sword_moon_wave", "index": 11, "boss_kind": 2, "move": 7,
		"title": "绯月剑气", "prompt": "挥刀弹返",
		"acceptable": [TAG_DEFLECT, TAG_PERFECT_DODGE, TAG_DASH_THROUGH],
		"telegraph_frames": 30, "cycles_to_master": 3,
	},
	&"train_sword_judgement_cut": {
		"id": &"train_sword_judgement_cut", "index": 12, "boss_kind": 2, "move": 12,
		"title": "次元血斩", "prompt": "离开红圈",
		"acceptable": [TAG_DASH_THROUGH, TAG_PERFECT_DODGE, TAG_JUMP_OVER],
		"telegraph_frames": 44, "cycles_to_master": 3,
	},
	&"train_sword_phantom_mirage": {
		"id": &"train_sword_phantom_mirage", "index": 13, "boss_kind": 2, "move": 13,
		"title": "绯影瞬斩", "prompt": "瞬步反击",
		"acceptable": [TAG_DASH_THROUGH, TAG_BACK_STEP, TAG_PERFECT_DODGE],
		"telegraph_frames": 34, "cycles_to_master": 3,
	},
}


static func get_move(move_id: StringName) -> Dictionary:
	return (MOVES.get(move_id, {}) as Dictionary).duplicate(true)


## Alias matching the brief's lookup name.
static func by_id(move_id: StringName) -> Dictionary:
	return get_move(move_id)


static func index_of(move_id: StringName) -> int:
	return TRAINING_ORDER.find(move_id)


static func training_id_at(index: int) -> StringName:
	if index < 0 or index >= TRAINING_ORDER.size():
		return &""
	return TRAINING_ORDER[index]


## Entry for one boss/move pair (move is a ChapterBoss.Move int), or {}.
static func entry_for(boss_kind: int, move_idx: int) -> Dictionary:
	for move_id: StringName in TRAINING_ORDER:
		var def: Dictionary = MOVES[move_id] as Dictionary
		if int(def.get("boss_kind", -1)) == boss_kind and int(def.get("move", -1)) == move_idx:
			return (def as Dictionary).duplicate(true)
	return {}


## Every training row for one saint (ChapterBoss.Kind int), in fight order.
static func for_boss(boss_kind: int) -> Array:
	var out: Array = []
	for move_id: StringName in TRAINING_ORDER:
		var def: Dictionary = MOVES[move_id] as Dictionary
		if int(def.get("boss_kind", -1)) == boss_kind:
			out.append((def as Dictionary).duplicate(true))
	return out


static func all_moves() -> Array:
	var out: Array = []
	for move_id: StringName in TRAINING_ORDER:
		out.append(get_move(move_id))
	return out


static func tag_label(tag: StringName) -> String:
	return String(TAG_LABELS.get(tag, String(tag)))


## 「已击败」unlock query: the saint's boss item or ultimate is unlocked
## (ProgressionManager.unlock_boss_ultimate sets both plus defeated_bosses).
static func is_boss_unlocked(boss_kind: int) -> bool:
	ProgressionManager.ensure_loaded()
	if ProgressionManager.defeated_bosses.has(boss_kind):
		return true
	var item_id: StringName = ProgressionManager.get_boss_item_for_boss(boss_kind)
	if item_id != &"" and ProgressionManager.unlocked_boss_items.has(item_id):
		return true
	var ult_id: StringName = ProgressionManager.get_ultimate_for_boss(boss_kind)
	return ult_id != &"" and ProgressionManager.unlocked_ultimates.has(ult_id)


static func is_move_unlocked(move_id: StringName) -> bool:
	var def := get_move(move_id)
	if def.is_empty():
		return false
	return is_boss_unlocked(int(def.get("boss_kind", -1)))
