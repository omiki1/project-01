class_name ProgressionManager
extends RefCounted

## Zero-Stat-Inflation Build & Progression Engine (零数值膨胀构筑系统).
## - Leveling NEVER increases max HP, base damage, or base poise damage; it ONLY grants Move Points.
## - Base moves are available from Lv.1; high-hit/high-impact techniques (e.g. J·J·J·K, Hold-K, Air Slam)
##   and 4 Tier-4 Branch Capstone Keystones are learned through a 4-branch x 4-tier Martial Skill Tree (16 nodes, 24 points total).
## - I slot = Tactical Quick Item (10 switchable items, limited charges refilled at rest shrines/bosses).
## - O slot = Replaceable Ultimate (1 starter + 3 Boss-Exclusive Ultimates unlocked by defeating Chapter Bosses).

const SAVE_PATH := "user://build_progression.json"
## On-disk format version. Loads accept 1..SAVE_VERSION (missing fields default);
## newer/unknown versions are quarantined to .corrupt and fall back to defaults.
const SAVE_VERSION := 3
const MAX_LEVEL := 20
const SaveFileHelper := preload("res://scripts/core/SaveFile.gd")
const XP_THRESHOLDS: Array[int] = [0, 80, 100, 120, 140, 160, 180, 200, 220, 240, 260, 280, 300, 320, 360, 380, 400, 420, 440, 460]

## Starter toolkit available from Lv.1 (satisfying core ACT loop before spending any points)
const BASE_MOVES: Dictionary = {
	&"ground_x1": true,
	&"ground_x2": true,
	&"ground_x3": true,
	&"ground_heavy_y": true,
	&"ground_launcher_xy": true,
	&"air_x1": true,
	&"air_x2": true,
	&"air_helm_y": true,
	&"dash_pierce_x": true,
	&"flash_counter": true,
	&"ult_ronin_flash": true,
	&"ult_boss_warden": true,
	&"ult_boss_kite": true,
	&"ult_boss_swordmaster": true,
}

const BRANCH_ORDER: Array[StringName] = [&"flurry", &"breaker", &"aerial", &"shadow"]
const BRANCH_META: Dictionary = {
	&"flurry": {"name": "壹 · 疾风连斩", "short": "壹·疾风", "color": Color("ff5c57"), "tag": "多段乱舞"},
	&"breaker": {"name": "贰 · 崩山破韧", "short": "贰·崩山", "color": Color("ffaa3b"), "tag": "重刃蓄力"},
	&"aerial": {"name": "叁 · 凌空御风", "short": "叁·凌空", "color": Color("46e8ff"), "tag": "滞空坠斩"},
	&"shadow": {"name": "肆 · 影步奇袭", "short": "肆·影步", "color": Color("c774ff"), "tag": "扫地瞬步"},
}

## 4 branches x 4 tiers = 16 Skill Tree nodes (1pt -> 1pt -> 2pt -> 2pt = 6pt/branch, 24pt full mastery)
const BRANCH_NODES: Dictionary = {
	&"flurry": [&"node_flurry_1", &"node_flurry_2", &"node_flurry_3", &"node_flurry_4"],
	&"breaker": [&"node_breaker_1", &"node_breaker_2", &"node_breaker_3", &"node_breaker_4"],
	&"aerial": [&"node_aerial_1", &"node_aerial_2", &"node_aerial_3", &"node_aerial_4"],
	&"shadow": [&"node_shadow_1", &"node_shadow_2", &"node_shadow_3", &"node_shadow_4"],
}

const KEYSTONE_NODES: Array[StringName] = [
	&"node_flurry_4",
	&"node_breaker_4",
	&"node_aerial_4",
	&"node_shadow_4",
]

const PRESET_ORDER: Array[StringName] = [
	&"preset_shadow_flurry",
	&"preset_mountain_breaker",
	&"preset_sky_tempest",
]

const BUILD_PRESETS: Dictionary = {
	&"preset_shadow_flurry": {
		"name": "疾风影闪流",
		"tag": "残影追斩 + 三段瞬步",
		"color": Color("c774ff"),
		"icon": &"branch_shadow",
		"nodes": [
			&"node_flurry_1", &"node_flurry_2", &"node_flurry_3", &"node_flurry_4",
			&"node_shadow_1", &"node_shadow_2", &"node_shadow_3", &"node_shadow_4",
		],
		"free_keystones": [&"node_flurry_4", &"node_shadow_4"],
		"preferred_item": &"item_wind_incense",
		"preferred_ult": &"ult_boss_swordmaster",
	},
	&"preset_mountain_breaker": {
		"name": "崩山破甲流",
		"tag": "破韧震爆 + 极速居合",
		"color": Color("ffaa3b"),
		"icon": &"branch_breaker",
		"nodes": [
			&"node_breaker_1", &"node_breaker_2", &"node_breaker_3", &"node_breaker_4",
			&"node_flurry_1", &"node_flurry_2", &"node_flurry_3", &"node_flurry_4",
		],
		"free_keystones": [&"node_breaker_4", &"node_flurry_4"],
		"preferred_item": &"item_whetstone_oil",
		"preferred_ult": &"ult_boss_warden",
	},
	&"preset_sky_tempest": {
		"name": "凌空绝杀流",
		"tag": "双空跳空冲 + 影闪续连",
		"color": Color("46e8ff"),
		"icon": &"branch_aerial",
		"nodes": [
			&"node_aerial_1", &"node_aerial_2", &"node_aerial_3", &"node_aerial_4",
			&"node_shadow_1", &"node_shadow_2", &"node_shadow_3", &"node_shadow_4",
		],
		"free_keystones": [&"node_aerial_4", &"node_shadow_4"],
		"preferred_item": &"item_thunder_talisman",
		"preferred_ult": &"ult_boss_kite",
	},
}

const TREE_NODES: Dictionary = {
	# Branch 0: Flurry / Multi-Hit Speed
	&"node_flurry_1": {
		"branch": &"flurry", "tier": 1, "cost": 1, "parent": &"",
		"name": "轻四·旋影收刀", "input": "J·J·J·J",
		"moves": [&"ground_x4"],
		"desc": "解锁地面第 4 段旋斩，命中可击飞弹墙起手",
	},
	&"node_flurry_2": {
		"branch": &"flurry", "tier": 2, "cost": 1, "parent": &"node_flurry_1",
		"name": "乱舞·疾风三连", "input": "J·J·J·K",
		"moves": [&"ground_flurry_xxxy"],
		"desc": "解锁高段数爆发派生 J·J·J·K，三段高速狂斩",
	},
	&"node_flurry_3": {
		"branch": &"flurry", "tier": 3, "cost": 2, "parent": &"node_flurry_2",
		"name": "血月终结·五连绝闪", "input": "JJJK·K / J×5",
		"moves": [&"ground_flurry_y2", &"ground_x5", &"ground_x4_y"],
		"desc": "解锁轻五绝影、断月四连绝闪与狂岚血月无敌处决",
	},

	# Branch 1: Armor Breaker & Heavy Charge
	&"node_breaker_1": {
		"branch": &"breaker", "tier": 1, "cost": 1, "parent": &"",
		"name": "破韧·裂地重劈", "input": "J·J·K",
		"moves": [&"ground_breaker_xxy"],
		"desc": "解锁 48 高削韧重劈并带弹墙效果，破重甲核心",
	},
	&"node_breaker_2": {
		"branch": &"breaker", "tier": 2, "cost": 1, "parent": &"node_breaker_1",
		"name": "崩岳·升龙追斩", "input": "K·K / JJKK",
		"moves": [&"ground_heavy_y2", &"ground_breaker_y2"],
		"desc": "解锁重斩二段与破甲升龙两段追斩，直切空战",
	},
	&"node_breaker_3": {
		"branch": &"breaker", "tier": 3, "cost": 2, "parent": &"node_breaker_2",
		"name": "碎岳·蓄力居合", "input": "K·K·K / 长按K",
		"moves": [&"ground_heavy_y3", &"ground_iaido_hold_y", &"iaido_aftershock"],
		"desc": "解锁碎岳三连重斩与连段蓄力居合拔刀→残月追闪",
	},

	# Branch 2: Aerial Mastery
	&"node_aerial_1": {
		"branch": &"aerial", "tier": 1, "cost": 1, "parent": &"",
		"name": "直挑·瞬影升龙", "input": "W + K",
		"moves": [&"ground_upper_up_y"],
		"desc": "解锁上方向直挑升龙，自带同步腾空无缝空连",
	},
	&"node_aerial_2": {
		"branch": &"aerial", "tier": 2, "cost": 1, "parent": &"node_aerial_1",
		"name": "空旋风车·回风", "input": "空 J·K·J",
		"moves": [&"air_whirlwind_xy", &"air_cyclone_lift"],
		"desc": "解锁磁吸双连风车斩与回风再挑，大幅延长滞空",
	},
	&"node_aerial_3": {
		"branch": &"aerial", "tier": 3, "cost": 2, "parent": &"node_aerial_2",
		"name": "螺旋坠地·空四十字", "input": "空连→K / 空J×4",
		"moves": [&"air_slam_y", &"air_x3", &"air_x4"],
		"desc": "解锁空三旋踢、空四绝影十字斩与烈焰螺旋坠地",
	},

	# Branch 3: Shadow Dash & OTG
	&"node_shadow_1": {
		"branch": &"shadow", "tier": 1, "cost": 1, "parent": &"",
		"name": "扫地·逆浪追击", "input": "S + K",
		"moves": [&"ground_low_sweep"],
		"desc": "解锁倒地追击扫堂剑，把倒地敌人再度挑起续连",
	},
	&"node_shadow_2": {
		"branch": &"shadow", "tier": 2, "cost": 1, "parent": &"node_shadow_1",
		"name": "瞬步·双连穿影", "input": "L → J·J",
		"moves": [&"dash_pierce_x2"],
		"desc": "解锁瞬步突刺后的二段磁吸穿影刺，极速拉近贴身",
	},
	&"node_shadow_3": {
		"branch": &"shadow", "tier": 3, "cost": 2, "parent": &"node_shadow_2",
		"name": "瞬步·旋风大斩", "input": "L → K",
		"moves": [&"dash_cyclone_y"],
		"desc": "解锁瞬步重击双段旋风弹墙大斩，穿背压制神器",
	},

	# Tier 4 Branch Capstone Keystones (2pt each, mechanical build-defining effects)
	&"node_flurry_4": {
		"branch": &"flurry", "tier": 4, "cost": 2, "parent": &"node_flurry_3", "is_keystone": true,
		"name": "宗师·残影连诀", "input": "每4连追斩",
		"moves": [],
		"desc": "每第 4 段连击自动迸发青焰残影追斩，且连段剑意获取提升 25%",
	},
	&"node_breaker_4": {
		"branch": &"breaker", "tier": 4, "cost": 2, "parent": &"node_breaker_3", "is_keystone": true,
		"name": "宗师·震岳碎甲", "input": "破韧震爆",
		"moves": [],
		"desc": "击破任一敌人韧性触发 180px 震岳金波(+25破韧)，居合蓄力缩减 35%",
	},
	&"node_aerial_4": {
		"branch": &"aerial", "tier": 4, "cost": 2, "parent": &"node_aerial_3", "is_keystone": true,
		"name": "宗师·踏云无双", "input": "双空跳·双空冲",
		"moves": [],
		"desc": "空中二段跳与空中瞬步上限增至 2 次，螺旋坠地迸发双侧烈焰震波",
	},
	&"node_shadow_4": {
		"branch": &"shadow", "tier": 4, "cost": 2, "parent": &"node_shadow_3", "is_keystone": true,
		"name": "宗师·瞬步一闪", "input": "三瞬步·影返",
		"moves": [],
		"desc": "瞬步充能上限增至 3 次，极限闪避返还 1 格瞬步并唤出影分身反斩，穿背破绽延长",
	},
}

## I Key: 10 Tactical Items across 3 categories:
## - "core" (4): Refillable at Tea Shrines / Boss victories
## - "drop" (3): One-time scene consumables looted by shattering arena props (no shrine auto-refill)
## - "boss" (3): Exclusive Boss Relics permanently unlocked by defeating Chapter Bosses (refill at shrines)
const CORE_ITEMS: Array[StringName] = [
	&"item_tea_elixir",
	&"item_thunder_talisman",
	&"item_wind_incense",
	&"item_whetstone_oil",
]

const DROP_ITEMS: Array[StringName] = [
	&"item_lantern_bomb",
	&"item_oil_gourd",
	&"item_paper_decoy",
]

const BOSS_ITEMS: Array[StringName] = [
	&"item_boss_warden_bell",
	&"item_boss_kite_plume",
	&"item_boss_crimson_seal",
]

const ITEM_ORDER: Array[StringName] = [
	&"item_tea_elixir",
	&"item_thunder_talisman",
	&"item_wind_incense",
	&"item_whetstone_oil",
	&"item_lantern_bomb",
	&"item_oil_gourd",
	&"item_paper_decoy",
	&"item_boss_warden_bell",
	&"item_boss_kite_plume",
	&"item_boss_crimson_seal",
]

const ITEM_META: Dictionary = {
	&"item_tea_elixir": {
		"name": "青玉茶露", "short": "青玉茶露", "category": &"core", "max_charges": 3, "cd": 1.2,
		"boss_kind": -1, "source": "常备 · 茶龛补满",
		"color": Color("54f0a8"), "tag": "瞬回+38血·短无敌",
		"desc": "饮下残亭灵茶，立即回复 38 生命并获得 12 帧无敌",
	},
	&"item_thunder_talisman": {
		"name": "破甲雷火符", "short": "雷火破甲符", "category": &"core", "max_charges": 3, "cd": 1.4,
		"boss_kind": -1, "source": "常备 · 茶龛补满",
		"color": Color("ff9e3d"), "tag": "260px震爆·55破韧",
		"desc": "抛出雷火符箓造成范围 55 破韧并点燃 3.5s 火油灼烧带",
	},
	&"item_wind_incense": {
		"name": "疾风瞬影香", "short": "疾风瞬影香", "category": &"core", "max_charges": 3, "cd": 1.4,
		"boss_kind": -1, "source": "常备 · 茶龛补满",
		"color": Color("5ceeff"), "tag": "+35剑意·8秒聚意",
		"desc": "刷新二段跳与空冲，直灌 35 剑意并 8 秒内剑意获取 ×1.65",
	},
	&"item_whetstone_oil": {
		"name": "炽焰砥刀油", "short": "炽焰砥刀油", "category": &"core", "max_charges": 2, "cd": 1.5, "poise_mult": 1.35,
		"boss_kind": -1, "source": "常备 · 茶龛补满",
		"color": Color("ff6542"), "tag": "10秒全斩击×1.35破韧",
		"desc": "以炽焰火油淬刃，10 秒内所有招式削韧效率提升 35%",
	},
	# One-time Scene Drop Consumables (from shattering Lantern Pillars, Oil Braziers, Shoji Screens!)
	&"item_lantern_bomb": {
		"name": "灯火爆炎珠", "short": "爆炎珠", "category": &"drop", "max_charges": 9, "cd": 1.0,
		"boss_kind": -1, "source": "打碎【灯笼柱】掉落 · 一次性",
		"color": Color("ffbe42"), "tag": "一次性·300px70破韧挑空",
		"desc": "一次性场景奇物：投出炎珠爆裂 300px 造成 36 伤与 70 破韧并挑空敌群",
	},
	&"item_oil_gourd": {
		"name": "烈油焚天葫芦", "short": "烈油葫芦", "category": &"drop", "max_charges": 9, "cd": 1.0,
		"boss_kind": -1, "source": "打碎【火油铜盆】掉落 · 一次性",
		"color": Color("ff7828"), "tag": "一次性·双火带+8秒炎刃",
		"desc": "一次性场景奇物：泼洒双侧 3.5s 灼烧带并赋予 8 秒炽焰破韧附魔",
	},
	&"item_paper_decoy": {
		"name": "替身纸符", "short": "替身纸符", "category": &"drop", "max_charges": 9, "cd": 1.0,
		"boss_kind": -1, "source": "打碎【障子门】掉落 · 一次性",
		"color": Color("8ef4ff"), "tag": "一次性·主动子弹时间+25剑意",
		"desc": "一次性场景奇物：瞬发 0.56s 子弹时间、24 帧无敌并直充 25 剑意",
	},
	# Boss-Exclusive Relic Items (permanently unlocked by defeating Chapter Bosses!)
	&"item_boss_warden_bell": {
		"name": "铁岳·镇狱焚灯铃", "short": "镇狱焚灯铃", "category": &"boss", "max_charges": 2, "cd": 2.0,
		"boss_kind": 0, "source": "击败第 5 关「焚灯守·铁岳」解锁",
		"color": Color("ffa65c"), "tag": "首领道具·6秒霸体减伤+65破韧",
		"desc": "铁岳遗物：摇铃震出 280px 烈焰环（65 破韧）并获 6 秒霸体与 50% 减伤",
	},
	&"item_boss_kite_plume": {
		"name": "归羽·青羽风灵", "short": "青羽风灵", "category": &"boss", "max_charges": 2, "cd": 1.6,
		"boss_kind": 1, "source": "击败第 10 关「巡天鸦·归羽」解锁",
		"color": Color("7ce7ff"), "tag": "首领道具·三羽穿刺+腾空+30剑意",
		"desc": "归羽遗物：唤出三枚追踪青羽破敌、自动升空刷新空冲并充能 30 剑意",
	},
	&"item_boss_crimson_seal": {
		"name": "绯月·血月斩魂印", "short": "血月斩魂印", "category": &"boss", "max_charges": 2, "cd": 2.0,
		"boss_kind": 2, "source": "击败第 15 关「浪人剑圣·绯月」解锁",
		"color": Color("ff4d6d"), "tag": "首领道具·+65剑意·子弹时间·炎刃",
		"desc": "绯月遗物：引动残亭血月，瞬充 65 剑意、触发 0.48s 子弹时间并获 12 秒炎刃",
	},
}

## O Key: 1 Starter + 3 Boss-Exclusive Replaceable Ultimates
const ULTIMATE_ORDER: Array[StringName] = [
	&"ult_ronin_flash",
	&"ult_boss_warden",
	&"ult_boss_kite",
	&"ult_boss_swordmaster",
]

const ULTIMATE_META: Dictionary = {
	&"ult_ronin_flash": {
		"name": "浪人奥义·雷切空间断", "short": "雷切空间断",
		"boss_kind": -1, "unlock_hint": "初始自带",
		"color": Color("46e8ff"), "tag": "380px雷闪·命中返20剑意",
		"desc": "无敌高速贯穿 380px 并爆发双段空间居合与交叉延迟斩，命中返还 20 剑意",
	},
	&"ult_boss_warden": {
		"name": "铁岳专属·焚地碎岳斩", "short": "焚地碎岳斩",
		"boss_kind": 0, "unlock_hint": "击败第 5 关「焚灯守·铁岳」解锁",
		"color": Color("ffa65c"), "tag": "100破韧·双侧烈焰带",
		"desc": "承自焚灯守铁岳：横扫烈焰接重锤碎地一击破甲并燃起双火带",
	},
	&"ult_boss_kite": {
		"name": "归羽专属·苍穹羽岚阵", "short": "苍穹羽岚阵",
		"boss_kind": 1, "unlock_hint": "击败第 10 关「巡天鸦·归羽」解锁",
		"color": Color("7ce7ff"), "tag": "五羽齐射·坠空裂地",
		"desc": "承自巡天鸦归羽：腾空散射五枚穿刺青羽并螺旋坠地大范围弹地",
	},
	&"ult_boss_swordmaster": {
		"name": "绯月专属·残亭断潮斩", "short": "残亭断潮斩",
		"boss_kind": 2, "unlock_hint": "击败第 15 关「浪人剑圣·绯月」解锁",
		"color": Color("ff4d6d"), "tag": "500px血月五连·子弹时间",
		"desc": "承自浪人剑圣绯月：展开绯月血潮五段幻影绝闪与三道延迟红月斩",
	},
}

static var _loaded: bool = false
static var _test_mode: bool = false
static var enforce_skill_tree: bool = false
static var _persistence_suspended: bool = false

static var level: int = 1
static var xp: int = 0
static var skill_points: int = 0
static var total_points_earned: int = 0
static var unlocked_nodes: Dictionary = {}
static var active_preset_id: StringName = &"custom"
static var free_keystones: Dictionary = {}

static var equipped_item_id: StringName = &"item_tea_elixir"
static var item_charges: Dictionary = {}
static var unlocked_boss_items: Dictionary = {}

static var equipped_ultimate_id: StringName = &"ult_ronin_flash"
static var unlocked_ultimates: Dictionary = {&"ult_ronin_flash": true}
static var defeated_bosses: Dictionary = {}
static var chapter1_cleared: bool = false
static var chapter2_cleared: bool = false

static var _move_to_node_cache: Dictionary = {}
static var _warned_unknown_moves: Dictionary = {}


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_rebuild_move_cache()
	_init_default_state()
	if DisplayServer.get_name() == "headless":
		return
	load_from_disk()


static func _rebuild_move_cache() -> void:
	_move_to_node_cache.clear()
	for nid: StringName in TREE_NODES.keys():
		var moves_arr: Array = TREE_NODES[nid].get("moves", [])
		for mid: StringName in moves_arr:
			_move_to_node_cache[mid] = nid


static func _init_default_state() -> void:
	level = 1
	xp = 0
	skill_points = 0
	total_points_earned = 0
	unlocked_nodes = {}
	active_preset_id = &"custom"
	free_keystones = {}
	equipped_item_id = &"item_tea_elixir"
	unlocked_boss_items = {}
	item_charges = {}
	refill_items(99)
	for did: StringName in DROP_ITEMS:
		item_charges[did] = 0
	equipped_ultimate_id = &"ult_ronin_flash"
	unlocked_ultimates = {&"ult_ronin_flash": true}
	defeated_bosses = {}
	chapter1_cleared = false
	chapter2_cleared = false
	_warned_unknown_moves.clear()


static func reset_for_tests() -> void:
	_test_mode = true
	_loaded = true
	_persistence_suspended = false
	enforce_skill_tree = false
	_rebuild_move_cache()
	_init_default_state()


## Starts a fresh Chapter 1 run: resets Lv.1 / XP / skill tree points for the 15-stage build arc,
## refills Quick Items, and PRESERVES permanently earned Boss Ultimates/items so players can swap
## I/O freely. defeated_bosses is cleared together with total_points_earned so replaying a boss
## in the new run re-earns its +2 bonus (19 level points + 6 boss points >= 24 full-tree cost).
static func start_new_chapter_run() -> void:
	ensure_loaded()
	level = 1
	xp = 0
	skill_points = 0
	total_points_earned = 0
	unlocked_nodes.clear()
	active_preset_id = &"custom"
	defeated_bosses.clear()
	for did: StringName in DROP_ITEMS:
		item_charges[did] = 0
	refill_items(99)
	if not is_item_usable(equipped_item_id):
		equipped_item_id = &"item_tea_elixir"
	if not is_ultimate_unlocked(equipped_ultimate_id):
		equipped_ultimate_id = &"ult_ronin_flash"
	save_to_disk()


static func xp_needed_for_next_level() -> int:
	if level >= MAX_LEVEL:
		return 0
	return XP_THRESHOLDS[clampi(level, 1, XP_THRESHOLDS.size() - 1)]


static func grant_xp(amount: int) -> Dictionary:
	ensure_loaded()
	if amount <= 0 or level >= MAX_LEVEL:
		return {"leveled_up": false, "levels_gained": 0, "new_level": level, "skill_points": skill_points}
	xp += amount
	var gained := 0
	while level < MAX_LEVEL:
		var req := xp_needed_for_next_level()
		if xp < req:
			break
		xp -= req
		level += 1
		skill_points += 1
		total_points_earned += 1
		gained += 1
	if level >= MAX_LEVEL:
		xp = 0
	if gained > 0:
		save_to_disk()
	return {
		"leveled_up": gained > 0,
		"levels_gained": gained,
		"new_level": level,
		"skill_points": skill_points,
	}


static func is_node_unlocked(node_id: StringName) -> bool:
	ensure_loaded()
	return unlocked_nodes.has(node_id)


static func is_move_unlocked(move_id: StringName) -> bool:
	ensure_loaded()
	if not enforce_skill_tree:
		return true
	if BASE_MOVES.has(move_id) or String(move_id).begins_with("ult_"):
		return true
	if String(move_id).begins_with("skill_"):
		return level >= CustomComboManager.get_skill_required_level(move_id)
	var req_node: StringName = _move_to_node_cache.get(move_id, &"")
	if req_node == &"":
		if not _warned_unknown_moves.has(move_id):
			_warned_unknown_moves[move_id] = true
			push_warning("ProgressionManager: unknown move_id %s is in neither BASE_MOVES nor the skill tree; treating as unlocked" % String(move_id))
		return true
	return unlocked_nodes.has(req_node)


## Read-only display helpers for the move scroll (unlocked logic unchanged):
## which tree node (if any) a move belongs to, and a short group label.
static func get_move_node_id(move_id: StringName) -> StringName:
	for nid: StringName in TREE_NODES.keys():
		var moves_arr: Array = TREE_NODES[nid].get("moves", [])
		if move_id in moves_arr:
			return nid
	return &""


static func get_move_node_name(move_id: StringName) -> String:
	var nid := get_move_node_id(move_id)
	if nid == &"":
		return ""
	return String(TREE_NODES[nid].get("name", ""))


## Short node label for the scroll, e.g. "崩山·叁阶" for a tier-3 breaker move,
## "基础" for Lv.1 starter moves, "技能/I·O槽" / "必杀" for slot techniques.
static func get_move_node_label(move_id: StringName) -> String:
	var nid := get_move_node_id(move_id)
	if nid != &"":
		var cfg: Dictionary = TREE_NODES[nid]
		var branch_short := String(BRANCH_META.get(cfg.get("branch", &""), {}).get("short", ""))
		# BRANCH_META short is "贰·崩山": drop the leading numeral segment.
		var dot := branch_short.find("·")
		var branch_name := branch_short.substr(dot + 1) if dot >= 0 else branch_short
		var tier_cn := ["", "壹", "贰", "叁", "肆"]
		var tier := clampi(int(cfg.get("tier", 1)), 1, 4)
		return "%s·%s阶" % [branch_name, tier_cn[tier]] if not branch_name.is_empty() else String(cfg.get("name", ""))
	var sid := String(move_id)
	if sid.begins_with("skill_"):
		return "技能"
	if sid.begins_with("ult_"):
		return "必杀"
	if BASE_MOVES.has(move_id):
		return "基础"
	return "通用"


## One-line unlock explanation for locked moves; "" when already unlocked.
static func get_move_unlock_hint(move_id: StringName) -> String:
	if is_move_unlocked(move_id):
		return ""
	var nid := get_move_node_id(move_id)
	if nid != &"":
		return "未学 · %s（%s）" % [get_move_node_label(move_id), get_move_node_name(move_id)]
	return "未学 · %s" % get_move_node_label(move_id)


static func can_unlock_node(node_id: StringName) -> bool:
	ensure_loaded()
	if not TREE_NODES.has(node_id) or unlocked_nodes.has(node_id):
		return false
	var cfg: Dictionary = TREE_NODES[node_id]
	var parent_id: StringName = cfg.get("parent", &"")
	if parent_id != &"" and not unlocked_nodes.has(parent_id):
		return false
	return skill_points >= int(cfg.get("cost", 1))


static func unlock_node(node_id: StringName, persist: bool = true) -> bool:
	if not can_unlock_node(node_id):
		return false
	var cost := int(TREE_NODES[node_id].get("cost", 1))
	skill_points -= cost
	unlocked_nodes[node_id] = true
	active_preset_id = &"custom"
	if persist:
		save_to_disk()
	return true


static func respec_tree(persist: bool = true) -> int:
	ensure_loaded()
	var refunded := 0
	for nid: StringName in unlocked_nodes.keys():
		if TREE_NODES.has(nid):
			refunded += int(TREE_NODES[nid].get("cost", 1))
	unlocked_nodes.clear()
	skill_points += refunded
	var cleared_free := false
	if not enforce_skill_tree and not free_keystones.is_empty():
		free_keystones.clear()
		cleared_free = true
	var reset_preset := active_preset_id != &"custom"
	active_preset_id = &"custom"
	if persist and (refunded > 0 or cleared_free or reset_preset):
		save_to_disk()
	return refunded


static func get_unlocked_node_count() -> int:
	ensure_loaded()
	return unlocked_nodes.size()


static func is_keystone_node(node_id: StringName) -> bool:
	return node_id in KEYSTONE_NODES


static func has_keystone(node_id: StringName) -> bool:
	ensure_loaded()
	if not (node_id in KEYSTONE_NODES):
		return false
	return unlocked_nodes.has(node_id) if enforce_skill_tree else free_keystones.has(node_id)


static func get_active_keystones() -> Array[StringName]:
	ensure_loaded()
	var active: Array[StringName] = []
	for k: StringName in KEYSTONE_NODES:
		if has_keystone(k):
			active.append(k)
	return active


static func toggle_free_keystone(node_id: StringName) -> bool:
	ensure_loaded()
	if not (node_id in KEYSTONE_NODES):
		return false
	var now_active := false
	if free_keystones.has(node_id):
		free_keystones.erase(node_id)
		now_active = false
	else:
		free_keystones[node_id] = true
		now_active = true
	active_preset_id = &"custom"
	save_to_disk()
	return now_active


static func activate_tree_node(node_id: StringName) -> bool:
	ensure_loaded()
	if is_keystone_node(node_id) and not enforce_skill_tree:
		return toggle_free_keystone(node_id)
	return unlock_node(node_id)


static func apply_build_preset(preset_id: StringName) -> Dictionary:
	ensure_loaded()
	if not BUILD_PRESETS.has(preset_id):
		return {
			"preset_id": &"",
			"unlocked_count": unlocked_nodes.size(),
			"active_keystones": get_active_keystones(),
		}
	var preset: Dictionary = BUILD_PRESETS[preset_id]
	var fully_applied := true
	if enforce_skill_tree:
		respec_tree(false)
		var preset_nodes: Array = preset.get("nodes", [])
		for nid: StringName in preset_nodes:
			if not unlock_node(nid, false):
				fully_applied = false
				break
	else:
		free_keystones.clear()
		var fk_arr: Array = preset.get("free_keystones", [])
		for kid: StringName in fk_arr:
			if kid in KEYSTONE_NODES:
				free_keystones[kid] = true
	var pref_item: StringName = preset.get("preferred_item", &"")
	if pref_item != &"" and is_item_usable(pref_item):
		equipped_item_id = pref_item
	var pref_ult: StringName = preset.get("preferred_ult", &"")
	if pref_ult != &"" and is_ultimate_unlocked(pref_ult):
		equipped_ultimate_id = pref_ult
	# Only claim the preset when every node was actually bought (enforce mode);
	# a points-short partial application stays on the &"custom" preset from respec.
	if fully_applied:
		active_preset_id = preset_id
	save_to_disk()
	return {
		"preset_id": active_preset_id,
		"requested_preset_id": preset_id,
		"fully_applied": fully_applied,
		"unlocked_count": unlocked_nodes.size(),
		"active_keystones": get_active_keystones(),
	}


## Isolated 「临帖」 trial loadout: grants a fixed preset (or every node for free-build trials)
## with all ultimates/items available, without granting permanent progress. Caller snapshots
## ProgressionManager.serialize_to_dict() first and restores it on leaving the trial.
static func apply_trial_loadout(preset_id: StringName = &"") -> void:
	ensure_loaded()
	unlocked_nodes.clear()
	free_keystones.clear()
	if BUILD_PRESETS.has(preset_id):
		for nid: StringName in BUILD_PRESETS[preset_id].get("nodes", []):
			if TREE_NODES.has(nid):
				unlocked_nodes[nid] = true
	else:
		preset_id = &"custom"
		for nid: StringName in TREE_NODES.keys():
			unlocked_nodes[nid] = true
	level = MAX_LEVEL
	skill_points = 0
	total_points_earned = 24
	active_preset_id = preset_id
	unlocked_ultimates.clear()
	for uid: StringName in ULTIMATE_ORDER:
		unlocked_ultimates[uid] = true
	unlocked_boss_items.clear()
	for biid: StringName in BOSS_ITEMS:
		unlocked_boss_items[biid] = true
	item_charges.clear()
	for iid: StringName in ITEM_ORDER:
		item_charges[iid] = int(ITEM_META[iid].get("max_charges", 3))
	equipped_item_id = &"item_tea_elixir"
	equipped_ultimate_id = &"ult_ronin_flash"
	if BUILD_PRESETS.has(preset_id):
		var pref_item: StringName = BUILD_PRESETS[preset_id].get("preferred_item", &"item_tea_elixir")
		if ITEM_META.has(pref_item):
			equipped_item_id = pref_item
		var pref_ult: StringName = BUILD_PRESETS[preset_id].get("preferred_ult", &"ult_ronin_flash")
		if ULTIMATE_META.has(pref_ult):
			equipped_ultimate_id = pref_ult


static func set_persistence_suspended(suspended: bool) -> void:
	_persistence_suspended = suspended


static func is_persistence_suspended() -> bool:
	return _persistence_suspended


## Quick Item (I slot) API
static func get_item_meta(item_id: StringName = &"") -> Dictionary:
	ensure_loaded()
	var iid := item_id if item_id != &"" else equipped_item_id
	return ITEM_META.get(iid, ITEM_META[&"item_tea_elixir"])


static func is_item_unlocked(item_id: StringName) -> bool:
	ensure_loaded()
	if not ITEM_META.has(item_id):
		return false
	var cat: StringName = ITEM_META[item_id].get("category", &"core")
	if cat == &"core":
		return true
	if cat == &"boss":
		return unlocked_boss_items.has(item_id)
	return get_item_charges(item_id) > 0


static func is_item_usable(item_id: StringName) -> bool:
	return is_item_unlocked(item_id) and get_item_charges(item_id) > 0


static func get_item_charges(item_id: StringName = &"") -> int:
	ensure_loaded()
	var iid := item_id if item_id != &"" else equipped_item_id
	var meta := get_item_meta(iid)
	var cat: StringName = meta.get("category", &"core")
	var max_c := int(meta.get("max_charges", 3))
	if cat == &"drop":
		return clampi(int(item_charges.get(iid, 0)), 0, max_c)
	if cat == &"boss" and not unlocked_boss_items.has(iid):
		return 0
	return clampi(int(item_charges.get(iid, max_c)), 0, max_c)


static func grant_drop_item(item_id: StringName, count: int = 1) -> Dictionary:
	ensure_loaded()
	if not ITEM_META.has(item_id) or count <= 0:
		return {"granted": false, "charges": 0}
	var max_c := int(ITEM_META[item_id].get("max_charges", 9))
	var cur := get_item_charges(item_id)
	var next_c := mini(max_c, cur + count)
	item_charges[item_id] = next_c
	# Auto-slot freshly looted one-time item if current equipped slot is depleted!
	if get_item_charges(equipped_item_id) <= 0:
		equipped_item_id = item_id
	return {"granted": next_c > cur, "charges": next_c, "item_id": item_id}


static func get_belt_items() -> Array[StringName]:
	ensure_loaded()
	var belt: Array[StringName] = []
	for iid: StringName in ITEM_ORDER:
		if is_item_unlocked(iid):
			if ITEM_META[iid]["category"] != &"drop" or get_item_charges(iid) > 0:
				belt.append(iid)
	return belt


static func consume_item_charge(item_id: StringName = &"") -> bool:
	ensure_loaded()
	var iid := item_id if item_id != &"" else equipped_item_id
	var cur := get_item_charges(iid)
	if cur <= 0:
		return false
	item_charges[iid] = cur - 1
	# If a one-time scene consumable just ran out, auto-fallback to next stocked belt item!
	if item_charges[iid] == 0 and ITEM_META[iid]["category"] == &"drop" and equipped_item_id == iid:
		for fallback_id: StringName in get_belt_items():
			if fallback_id != iid and get_item_charges(fallback_id) > 0:
				equipped_item_id = fallback_id
				break
	return true


static func refill_items(amount: int = 99) -> void:
	for iid: StringName in ITEM_ORDER:
		var cat: StringName = ITEM_META[iid].get("category", &"core")
		if cat == &"drop":
			continue # One-time scene consumables never auto-refill at shrines!
		if cat == &"boss" and not unlocked_boss_items.has(iid):
			item_charges[iid] = 0
			continue
		var max_c := int(ITEM_META[iid]["max_charges"])
		var cur := int(item_charges.get(iid, 0))
		item_charges[iid] = mini(max_c, cur + amount)


static func set_equipped_item(item_id: StringName) -> bool:
	ensure_loaded()
	if not (item_id in ITEM_ORDER) or not is_item_unlocked(item_id):
		return false
	equipped_item_id = item_id
	save_to_disk()
	return true


static func cycle_item(delta: int = 1, only_stocked: bool = false) -> StringName:
	ensure_loaded()
	var pool: Array[StringName] = []
	for iid: StringName in get_belt_items():
		if not only_stocked or get_item_charges(iid) > 0:
			pool.append(iid)
	if pool.is_empty():
		return equipped_item_id
	var idx := pool.find(equipped_item_id)
	if idx < 0:
		idx = 0
	equipped_item_id = pool[posmod(idx + delta, pool.size())]
	save_to_disk()
	return equipped_item_id


static func get_boss_item_for_boss(boss_kind: int) -> StringName:
	for iid: StringName in BOSS_ITEMS:
		if int(ITEM_META[iid].get("boss_kind", -1)) == boss_kind:
			return iid
	return &""


## Boss Exclusive Ultimate (O slot) API
static func get_ultimate_meta(ult_id: StringName = &"") -> Dictionary:
	ensure_loaded()
	var uid := ult_id if ult_id != &"" else equipped_ultimate_id
	return ULTIMATE_META.get(uid, ULTIMATE_META[&"ult_ronin_flash"])


static func is_ultimate_unlocked(ult_id: StringName) -> bool:
	ensure_loaded()
	return unlocked_ultimates.has(ult_id)


static func get_unlocked_ultimates_list() -> Array[StringName]:
	ensure_loaded()
	var out: Array[StringName] = []
	for uid: StringName in ULTIMATE_ORDER:
		if unlocked_ultimates.has(uid):
			out.append(uid)
	return out


static func set_equipped_ultimate(ult_id: StringName) -> bool:
	ensure_loaded()
	if not (ult_id in ULTIMATE_ORDER) or not is_ultimate_unlocked(ult_id):
		return false
	equipped_ultimate_id = ult_id
	save_to_disk()
	return true


static func cycle_ultimate(delta: int = 1) -> StringName:
	ensure_loaded()
	var avail := get_unlocked_ultimates_list()
	if avail.is_empty():
		return equipped_ultimate_id
	var idx := avail.find(equipped_ultimate_id)
	if idx < 0:
		idx = 0
	equipped_ultimate_id = avail[posmod(idx + delta, avail.size())]
	save_to_disk()
	return equipped_ultimate_id


static func get_ultimate_for_boss(boss_kind: int) -> StringName:
	for uid: StringName in ULTIMATE_ORDER:
		if int(ULTIMATE_META[uid].get("boss_kind", -1)) == boss_kind:
			return uid
	return &""


static func unlock_boss_ultimate(boss_kind: int) -> Dictionary:
	ensure_loaded()
	var uid := get_ultimate_for_boss(boss_kind)
	var newly := false
	if uid != &"" and not unlocked_ultimates.has(uid):
		unlocked_ultimates[uid] = true
		newly = true
	var boss_item_id := get_boss_item_for_boss(boss_kind)
	var item_newly := false
	if boss_item_id != &"":
		if not unlocked_boss_items.has(boss_item_id):
			unlocked_boss_items[boss_item_id] = true
			item_newly = true
		item_charges[boss_item_id] = int(ITEM_META[boss_item_id]["max_charges"])
	var bonus_pt := false
	if not defeated_bosses.has(boss_kind):
		defeated_bosses[boss_kind] = true
		skill_points += 2
		total_points_earned += 2
		bonus_pt = true
	refill_items(1)
	save_to_disk()
	return {
		"ult_id": uid,
		"newly_unlocked": newly,
		"boss_item_id": boss_item_id,
		"boss_item_newly": item_newly,
		"bonus_point": bonus_pt,
		"skill_points": skill_points,
	}


static func mark_chapter1_cleared() -> void:
	ensure_loaded()
	chapter1_cleared = true
	save_to_disk()


static func mark_chapter2_cleared() -> void:
	ensure_loaded()
	chapter2_cleared = true
	save_to_disk()


static func snapshot_for_checkpoint() -> Dictionary:
	ensure_loaded()
	return {
		"level": level,
		"xp": xp,
		"skill_points": skill_points,
		"total_points_earned": total_points_earned,
		"unlocked_nodes": unlocked_nodes.duplicate(true),
		"active_preset_id": String(active_preset_id),
		"free_keystones": free_keystones.duplicate(true),
		"equipped_item_id": String(equipped_item_id),
		"item_charges": item_charges.duplicate(true),
		"unlocked_boss_items": unlocked_boss_items.duplicate(true),
		"equipped_ultimate_id": String(equipped_ultimate_id),
		"unlocked_ultimates": unlocked_ultimates.duplicate(true),
		"defeated_bosses": defeated_bosses.duplicate(true),
		"chapter1_cleared": chapter1_cleared,
		"chapter2_cleared": chapter2_cleared,
	}


## Full account-state snapshot used only for temporary 「临帖」 trial loadouts.
## Unlike serialize_to_dict this also preserves consumable charges and defeated-boss rewards exactly.
static func snapshot_full_state() -> Dictionary:
	ensure_loaded()
	return {
		"level": level,
		"xp": xp,
		"skill_points": skill_points,
		"total_points_earned": total_points_earned,
		"unlocked_nodes": unlocked_nodes.duplicate(true),
		"active_preset_id": active_preset_id,
		"free_keystones": free_keystones.duplicate(true),
		"equipped_item_id": equipped_item_id,
		"item_charges": item_charges.duplicate(true),
		"unlocked_boss_items": unlocked_boss_items.duplicate(true),
		"equipped_ultimate_id": equipped_ultimate_id,
		"unlocked_ultimates": unlocked_ultimates.duplicate(true),
		"defeated_bosses": defeated_bosses.duplicate(true),
		"chapter1_cleared": chapter1_cleared,
		"chapter2_cleared": chapter2_cleared,
		"enforce_skill_tree": enforce_skill_tree,
	}


static func restore_full_state(snap: Dictionary) -> void:
	ensure_loaded()
	if snap.is_empty():
		return
	level = clampi(int(snap.get("level", 1)), 1, MAX_LEVEL)
	xp = maxi(0, int(snap.get("xp", 0)))
	skill_points = maxi(0, int(snap.get("skill_points", 0)))
	total_points_earned = maxi(0, int(snap.get("total_points_earned", 0)))
	unlocked_nodes.clear()
	var raw_nodes: Variant = snap.get("unlocked_nodes", {})
	if raw_nodes is Dictionary:
		for raw_nid: Variant in (raw_nodes as Dictionary).keys():
			var nid := StringName(String(raw_nid))
			if TREE_NODES.has(nid):
				unlocked_nodes[nid] = true
	active_preset_id = StringName(String(snap.get("active_preset_id", "custom")))
	free_keystones.clear()
	var raw_fk: Variant = snap.get("free_keystones", {})
	if raw_fk is Dictionary:
		for raw_fkid: Variant in (raw_fk as Dictionary).keys():
			var fkid := StringName(String(raw_fkid))
			if fkid in KEYSTONE_NODES:
				free_keystones[fkid] = true
	item_charges = (snap.get("item_charges", {}) as Dictionary).duplicate(true)
	unlocked_boss_items.clear()
	var raw_bitems: Variant = snap.get("unlocked_boss_items", {})
	if raw_bitems is Dictionary:
		for raw_bid: Variant in (raw_bitems as Dictionary).keys():
			var bid := StringName(String(raw_bid))
			if bid in BOSS_ITEMS:
				unlocked_boss_items[bid] = true
	unlocked_ultimates.clear()
	unlocked_ultimates[&"ult_ronin_flash"] = true
	var raw_ults: Variant = snap.get("unlocked_ultimates", {})
	if raw_ults is Dictionary:
		for raw_uid: Variant in (raw_ults as Dictionary).keys():
			var uid := StringName(String(raw_uid))
			if uid in ULTIMATE_ORDER:
				unlocked_ultimates[uid] = true
	defeated_bosses = (snap.get("defeated_bosses", {}) as Dictionary).duplicate(true)
	chapter1_cleared = bool(snap.get("chapter1_cleared", false))
	chapter2_cleared = bool(snap.get("chapter2_cleared", false))
	if snap.has("enforce_skill_tree"):
		enforce_skill_tree = bool(snap["enforce_skill_tree"])
	var wanted_item := StringName(String(snap.get("equipped_item_id", "item_tea_elixir")))
	if wanted_item in ITEM_ORDER and is_item_unlocked(wanted_item):
		equipped_item_id = wanted_item
	elif not (equipped_item_id in ITEM_ORDER and is_item_unlocked(equipped_item_id)):
		equipped_item_id = &"item_tea_elixir"
	var wanted_ult := StringName(String(snap.get("equipped_ultimate_id", "ult_ronin_flash")))
	if wanted_ult in ULTIMATE_ORDER and unlocked_ultimates.has(wanted_ult):
		equipped_ultimate_id = wanted_ult
	elif not (equipped_ultimate_id in ULTIMATE_ORDER and unlocked_ultimates.has(equipped_ultimate_id)):
		equipped_ultimate_id = &"ult_ronin_flash"


static func restore_from_checkpoint(snap: Dictionary) -> void:
	ensure_loaded()
	if snap.is_empty():
		return
	level = int(snap.get("level", level))
	xp = int(snap.get("xp", xp))
	skill_points = int(snap.get("skill_points", skill_points))
	total_points_earned = int(snap.get("total_points_earned", total_points_earned))
	unlocked_nodes = (snap.get("unlocked_nodes", {}) as Dictionary).duplicate(true)
	var ap := StringName(String(snap.get("active_preset_id", String(active_preset_id))))
	active_preset_id = ap if (ap == &"custom" or BUILD_PRESETS.has(ap)) else &"custom"
	if snap.has("free_keystones") and snap["free_keystones"] is Dictionary:
		free_keystones = (snap["free_keystones"] as Dictionary).duplicate(true)
	item_charges = (snap.get("item_charges", {}) as Dictionary).duplicate(true)
	defeated_bosses = (snap.get("defeated_bosses", {}) as Dictionary).duplicate(true)
	if snap.has("unlocked_boss_items") and snap["unlocked_boss_items"] is Dictionary:
		unlocked_boss_items = (snap["unlocked_boss_items"] as Dictionary).duplicate(true)
		for raw_bid: Variant in unlocked_boss_items.keys():
			if not (StringName(String(raw_bid)) in BOSS_ITEMS):
				unlocked_boss_items.erase(raw_bid)
	if snap.has("equipped_item_id"):
		var wanted_item := StringName(String(snap["equipped_item_id"]))
		if wanted_item in ITEM_ORDER and is_item_unlocked(wanted_item):
			equipped_item_id = wanted_item
		elif not (equipped_item_id in ITEM_ORDER and is_item_unlocked(equipped_item_id)):
			equipped_item_id = &"item_tea_elixir"
	if snap.has("unlocked_ultimates") and snap["unlocked_ultimates"] is Dictionary:
		unlocked_ultimates = (snap["unlocked_ultimates"] as Dictionary).duplicate(true)
		for raw_uid: Variant in unlocked_ultimates.keys():
			if not (StringName(String(raw_uid)) in ULTIMATE_ORDER):
				unlocked_ultimates.erase(raw_uid)
	if not unlocked_ultimates.has(&"ult_ronin_flash"):
		unlocked_ultimates[&"ult_ronin_flash"] = true
	if snap.has("equipped_ultimate_id"):
		var wanted_ult := StringName(String(snap["equipped_ultimate_id"]))
		if wanted_ult in ULTIMATE_ORDER and unlocked_ultimates.has(wanted_ult):
			equipped_ultimate_id = wanted_ult
		elif not (equipped_ultimate_id in ULTIMATE_ORDER and unlocked_ultimates.has(equipped_ultimate_id)):
			equipped_ultimate_id = &"ult_ronin_flash"
	if snap.has("chapter1_cleared"):
		chapter1_cleared = bool(snap["chapter1_cleared"])
	if snap.has("chapter2_cleared"):
		chapter2_cleared = bool(snap["chapter2_cleared"])
	# Keep disk in sync with the rolled-back memory state (save_to_disk still
	# respects test mode, trial suspension, and headless runs).
	save_to_disk()


static func serialize_to_dict() -> Dictionary:
	ensure_loaded()
	var nodes_list: Array[String] = []
	for k: StringName in unlocked_nodes.keys():
		nodes_list.append(String(k))
	var fk_list: Array[String] = []
	for k: StringName in free_keystones.keys():
		if k in KEYSTONE_NODES:
			fk_list.append(String(k))
	var ults_list: Array[String] = []
	for k: StringName in unlocked_ultimates.keys():
		ults_list.append(String(k))
	var bitems_list: Array[String] = []
	for k: StringName in unlocked_boss_items.keys():
		bitems_list.append(String(k))
	return {
		"version": SAVE_VERSION,
		"level": level,
		"xp": xp,
		"skill_points": skill_points,
		"total_points_earned": total_points_earned,
		"unlocked_nodes": nodes_list,
		"active_preset_id": String(active_preset_id),
		"free_keystones": fk_list,
		"equipped_item_id": String(equipped_item_id),
		"unlocked_boss_items": bitems_list,
		"equipped_ultimate_id": String(equipped_ultimate_id),
		"unlocked_ultimates": ults_list,
		"chapter1_cleared": chapter1_cleared,
		"chapter2_cleared": chapter2_cleared,
	}


static func deserialize_from_dict(d: Dictionary) -> void:
	ensure_loaded()
	level = clampi(int(d.get("level", 1)), 1, MAX_LEVEL)
	xp = maxi(0, int(d.get("xp", 0)))
	skill_points = maxi(0, int(d.get("skill_points", 0)))
	total_points_earned = maxi(0, int(d.get("total_points_earned", 0)))
	unlocked_nodes.clear()
	for raw_n in d.get("unlocked_nodes", []):
		var nid := StringName(String(raw_n))
		if TREE_NODES.has(nid):
			unlocked_nodes[nid] = true
	free_keystones.clear()
	for raw_fk in d.get("free_keystones", []):
		var fkid := StringName(String(raw_fk))
		if fkid in KEYSTONE_NODES:
			free_keystones[fkid] = true
	var ap := StringName(String(d.get("active_preset_id", "custom")))
	active_preset_id = ap if (ap == &"custom" or BUILD_PRESETS.has(ap)) else &"custom"
	unlocked_boss_items.clear()
	for raw_bi in d.get("unlocked_boss_items", []):
		var bid := StringName(String(raw_bi))
		if bid in BOSS_ITEMS:
			unlocked_boss_items[bid] = true
			item_charges[bid] = int(ITEM_META[bid]["max_charges"])
	var ei := StringName(String(d.get("equipped_item_id", "item_tea_elixir")))
	if ei in ITEM_ORDER and is_item_unlocked(ei):
		equipped_item_id = ei
	unlocked_ultimates = {&"ult_ronin_flash": true}
	for raw_u in d.get("unlocked_ultimates", []):
		var uid := StringName(String(raw_u))
		if uid in ULTIMATE_ORDER:
			unlocked_ultimates[uid] = true
	var eu := StringName(String(d.get("equipped_ultimate_id", "ult_ronin_flash")))
	if eu in ULTIMATE_ORDER and unlocked_ultimates.has(eu):
		equipped_ultimate_id = eu
	chapter1_cleared = bool(d.get("chapter1_cleared", false))
	chapter2_cleared = bool(d.get("chapter2_cleared", false))


static func save_to_disk() -> void:
	if _test_mode or _persistence_suspended or DisplayServer.get_name() == "headless":
		return
	var err := SaveFileHelper.write_text_atomic(SAVE_PATH, JSON.stringify(serialize_to_dict(), "  "))
	if err != OK:
		push_warning("ProgressionManager: failed to save %s (%s)" % [SAVE_PATH, error_string(err)])


static func load_from_disk() -> void:
	if not FileAccess.file_exists(SAVE_PATH):
		return
	var parsed := SaveFileHelper.load_json_dict(SAVE_PATH)
	if parsed.is_empty():
		# Corrupt content was already quarantined by load_json_dict; a literal {}
		# has no version and is unsupported, so quarantine it explicitly.
		if FileAccess.file_exists(SAVE_PATH):
			push_warning("ProgressionManager: %s has no save version; starting fresh" % SAVE_PATH)
			SaveFileHelper.isolate_corrupt(SAVE_PATH)
		return
	var raw_version: Variant = parsed.get("version", null)
	if not (raw_version is int or raw_version is float) or int(raw_version) < 1 or int(raw_version) > SAVE_VERSION:
		push_warning("ProgressionManager: unsupported save version %s in %s (expected 1..%d); starting fresh" % [str(raw_version), SAVE_PATH, SAVE_VERSION])
		SaveFileHelper.isolate_corrupt(SAVE_PATH)
		return
	deserialize_from_dict(parsed)
