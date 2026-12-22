class_name CombatRoomData
extends Resource

## Data-driven 15-stage Chapter 1 《月湖残亭》 campaign specification.
## 3-Act x 5-Stage Pacing:
##   Act I  (Stages 1-5):  Lake Bridge & Courtyard -> Boss 1 (焚灯守 · 铁岳, Stage 5)
##   Act II (Stages 6-10): Rest Bridge & Vertical Tower -> Boss 2 (巡天鸦 · 归羽, Stage 10)
##   Act III(Stages 11-15):Crimson Rest & Twin-Shadow Shrine -> Final Boss (浪人剑圣 · 绯月, Stage 15)
## Strictly obeys 1m = 64px metrics: L0 = 560, L1 = 442 (+118px), L2 = 296 (+264px).

@export var room_id: StringName = &"r1_courtyard"
@export var room_title: String = "临湖演武庭"
@export var room_subtitle: String = "月湖残亭 · 战区"
@export var room_index: int = 0
@export var half_width: float = 768.0
@export var ceiling_y: float = -340.0
@export var player_spawn_x: float = -620.0
@export var lock_trigger_x: float = -540.0
@export var exit_x: float = 710.0

@export var platforms: Array[Dictionary] = []
@export var props: Array[Dictionary] = []
@export var waves: Array[Dictionary] = []

@export var has_bridge_gap: bool = false
@export var gap_start_x: float = -80.0
@export var gap_end_x: float = 80.0

@export var biome_tint: Color = Color.WHITE
@export var has_bamboo_mid: bool = false
@export var has_fg_eaves: bool = false
@export var has_torii_landmark: bool = false
@export var is_boss_room: bool = false


static func _make_room(cfg: Dictionary) -> CombatRoomData:
	var r := CombatRoomData.new()
	r.room_id = cfg["id"]
	r.room_title = cfg["title"]
	r.room_subtitle = cfg["sub"]
	r.room_index = int(cfg["idx"])
	r.half_width = float(cfg.get("half_width", 768.0))
	r.ceiling_y = float(cfg.get("ceiling_y", -340.0))
	r.player_spawn_x = float(cfg.get("spawn_x", -r.half_width + 128.0))
	r.lock_trigger_x = float(cfg.get("lock_x", -r.half_width + 228.0))
	r.exit_x = float(cfg.get("exit_x", r.half_width - 60.0))
	r.platforms.assign(cfg.get("platforms", []))
	r.props.assign(cfg.get("props", []))
	r.waves.assign(cfg.get("waves", []))
	r.has_bridge_gap = bool(cfg.get("has_gap", false))
	r.gap_start_x = float(cfg.get("gap_start", -80.0))
	r.gap_end_x = float(cfg.get("gap_end", 80.0))
	r.biome_tint = cfg.get("tint", Color.WHITE)
	r.has_bamboo_mid = bool(cfg.get("bamboo", false))
	r.has_fg_eaves = bool(cfg.get("eaves", false))
	r.has_torii_landmark = bool(cfg.get("torii", false))
	r.is_boss_room = bool(cfg.get("final_boss", false))
	return r


static func build_chapter1_rooms() -> Array[CombatRoomData]:
	var fy := ArenaGridOverlay.FLOOR_Y
	var l1 := ArenaGridOverlay.PLATFORM_Y
	var l2 := fy - 264.0
	var rooms: Array[CombatRoomData] = []

	# ==================== 第一幕：湖桥初试（第 1 - 5 关） ====================

	# 第 1 关 (idx 0): Opening Vista corridor (unlocked — breaks Shoji, teaches controls & vista)
	rooms.append(_make_room({
		"id": &"s01_bridge_vista", "idx": 0,
		"title": "第 1 关 · 月湖残桥",
		"sub": "轻斩或瞬步破开障子门向右入阵 · 升级获得招式点按 C 学习新招",
		"half_width": 448.0, "spawn_x": -330.0, "lock_x": 9999.0, "exit_x": 392.0,
		"platforms": [{"x": -20.0, "y": l1, "width": 210.0, "tier": 1}],
		"props": [{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 190.0, "y": fy}],
		"waves": [],
		"tint": Color(0.95, 0.98, 1.04), "torii": true,
	}))

	# 第 2 关 (idx 1): Dual L1 courtyard + Lantern Pillars (Grunts -> ArmoredGuard + Grunt; levels Lv.1 -> Lv.3!)
	rooms.append(_make_room({
		"id": &"s02_courtyard", "idx": 1,
		"title": "第 2 关 · 临湖演武庭",
		"sub": "挑空追击与灯笼柱破韧 · 击败敌群升级获取首批招式点",
		"half_width": 768.0, "spawn_x": -640.0, "lock_x": -540.0, "exit_x": 708.0,
		"platforms": [
			{"x": -340.0, "y": l1, "width": 210.0, "tier": 1},
			{"x": 340.0, "y": l1, "width": 210.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -495.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 495.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 2 关 · 第 1/2 波", "sub": "轻兵群与金铃赏怪进场",
				"color": Color(0.45, 0.90, 1.0),
				"enemies": [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 120.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 340.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -340.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 430.0, "y": fy},
				],
			},
			{
				"banner": "第 2 关 · 第 2/2 波", "sub": "重甲携三轻兵围攻",
				"color": Color(1.0, 0.78, 0.32),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 390.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -220.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 160.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 340.0, "y": l1},
				],
			},
		],
	}))

	# 第 3 关 (idx 2): Bamboo & Bow Ashigaru skill check (elevation & slash-deflect)
	rooms.append(_make_room({
		"id": &"s03_mist_steps", "idx": 2,
		"title": "第 3 关 · 雾岸石阶",
		"sub": "高台弓手锁瞄 · 障子门挡箭、挥刀斩矢弹返或极限闪避反打",
		"half_width": 832.0,
		"platforms": [
			{"x": -400.0, "y": l1, "width": 210.0, "tier": 1},
			{"x": 400.0, "y": l1, "width": 210.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -120.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 520.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 3 关 · 第 1/2 波", "sub": "高台弓足轻配合三轻兵与金铃赏怪",
				"color": Color(0.55, 0.94, 0.72),
				"enemies": [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 60.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 260.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -380.0, "y": l1},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 400.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 470.0, "y": fy},
				],
			},
			{
				"banner": "第 3 关 · 第 2/2 波", "sub": "双高台交叉火力配三轻兵",
				"color": Color(0.95, 0.82, 0.45),
				"enemies": [
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": -400.0, "y": l1},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 400.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 140.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -220.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 340.0, "y": fy},
				],
			},
		],
		"tint": Color(0.92, 1.0, 0.98), "bamboo": true,
	}))

	# 第 4 关 (idx 3): Oil Brazier corridor (armor & burn DoT mastery)
	rooms.append(_make_room({
		"id": &"s04_oil_corridor", "idx": 3,
		"title": "第 4 关 · 焚油回廊",
		"sub": "击碎火油铜盆铺设 3.5s 灼烧带，持续压制重甲韧性回充",
		"half_width": 896.0, "ceiling_y": -360.0,
		"platforms": [
			{"x": -440.0, "y": l1, "width": 210.0, "tier": 1},
			{"x": 440.0, "y": l1, "width": 210.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -220.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 220.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 540.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 4 关 · 第 1/2 波", "sub": "双火油盆就位 · 重甲轻兵群与金铃赏怪",
				"color": Color(1.0, 0.68, 0.28),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 200.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -240.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 340.0, "y": fy},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 440.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": -440.0, "y": l1},
				],
			},
			{
				"banner": "第 4 关 · 第 2/2 波", "sub": "双霸体重甲携三轻兵压阵",
				"color": Color(1.0, 0.56, 0.26),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": -180.0, "y": fy},
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 340.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 80.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -440.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 440.0, "y": l1},
				],
			},
		],
		"tint": Color(0.96, 0.94, 0.90), "bamboo": true, "eaves": true,
	}))

	# 第 5 关 (idx 4): ACT I BOSS — 焚灯守 · 铁岳 (Unlocks Boss Ultimate: 焚地碎岳斩!)
	rooms.append(_make_room({
		"id": &"s05_boss_warden", "idx": 4,
		"title": "第 5 关 · 焚灯断廊（首领）",
		"sub": "击破首领「焚灯守·铁岳」可习得专属必杀【焚地碎岳斩】",
		"half_width": 896.0, "ceiling_y": -360.0, "spawn_x": -760.0, "lock_x": -650.0, "exit_x": 836.0,
		"platforms": [
			{"x": -460.0, "y": l1, "width": 210.0, "tier": 1},
			{"x": 480.0, "y": l1, "width": 220.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -540.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -220.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 240.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 580.0, "y": fy},
		],
		"waves": [
			{
				"banner": "焚灯断廊 · 前哨清场 1/2", "sub": "清扫外围哨兵与金铃赏怪",
				"color": Color(0.55, 0.94, 0.72),
				"enemies": [
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 60.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 270.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -460.0, "y": l1},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 480.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 420.0, "y": fy},
				],
			},
			{
				"banner": "焚灯断廊 · 守将亲卫 2/2", "sub": "击溃重甲护卫群，迎战焚灯守·铁岳",
				"color": Color(1.0, 0.62, 0.24),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 180.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -340.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 350.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 480.0, "y": l1},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": -460.0, "y": l1},
				],
			},
			{"boss": ChapterBoss.Kind.WARDEN},
		],
		"tint": Color(0.90, 1.02, 0.98), "bamboo": true, "eaves": true,
	}))

	# ==================== 第二幕：竹影登塔（第 6 - 10 关） ====================

	# 第 6 关 (idx 5): Act II Rest Stage (Tea Shrine heals +30 & refills I items; spend points & equip Warden Ult!)
	rooms.append(_make_room({
		"id": &"s06_rest_bridge", "idx": 5,
		"title": "第 6 关 · 断桥竹廊（茶歇）",
		"sub": "击碎青玉茶龛回血并补满道具 · 按 C 开启武学树加点并装配首领必杀",
		"half_width": 576.0, "ceiling_y": -360.0, "spawn_x": -460.0, "lock_x": 9999.0, "exit_x": 516.0,
		"has_gap": true, "gap_start": -80.0, "gap_end": 80.0,
		"platforms": [{"x": 320.0, "y": l1, "width": 190.0, "tier": 1}],
		"props": [
			{"kind": BreakableProp.PropKind.TEA_SHRINE, "x": -270.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 165.0, "y": fy},
		],
		"waves": [],
		"tint": Color(0.86, 0.95, 1.06), "bamboo": true, "torii": true,
	}))

	# 第 7 关 (idx 6): Bamboo Spring & SkyTengu aerial introduction
	rooms.append(_make_room({
		"id": &"s07_bamboo_spring", "idx": 6,
		"title": "第 7 关 · 翠竹跃台",
		"sub": "踩翠竹跳垫直冲 L2 吊梁 · 空中瞬闪与风路踩头专克空战妖鸦",
		"half_width": 704.0, "ceiling_y": -520.0,
		"platforms": [
			{"x": -370.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 370.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 260.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -520.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 520.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 7 关 · 第 1/2 波", "sub": "双空战妖鸦携轻兵与金铃赏怪",
				"color": Color(0.76, 0.64, 1.0),
				"enemies": [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 180.0, "y": fy - 200.0},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": -220.0, "y": fy - 205.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 280.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -370.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 370.0, "y": l1},
				],
			},
			{
				"banner": "第 7 关 · 第 2/2 波", "sub": "双妖鸦配三轻兵立体围攻",
				"color": Color(0.84, 0.72, 1.0),
				"enemies": [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": -180.0, "y": fy - 205.0},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 220.0, "y": fy - 210.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 0.0, "y": l2},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -260.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 320.0, "y": fy},
				],
			},
		],
		"tint": Color(0.90, 0.94, 1.06), "bamboo": true,
	}))

	# 第 8 关 (idx 7): ShadowRonin elite introduction & ambush skill check
	rooms.append(_make_room({
		"id": &"s08_shadow_ambush", "idx": 7,
		"title": "第 8 关 · 影廊伏击",
		"sub": "影武精英擅长影步反击 · 勿无脑平A，用破招、瞬步子弹时间或首领必杀破局",
		"half_width": 832.0,
		"platforms": [
			{"x": -420.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 420.0, "y": l1, "width": 200.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -180.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 160.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 8 关 · 第 1/2 波", "sub": "影武先锋携三轻兵与金铃赏怪",
				"color": Color(1.0, 0.44, 0.66),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 220.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -260.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -420.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 420.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 460.0, "y": fy},
				],
			},
			{
				"banner": "第 8 关 · 第 2/2 波", "sub": "影武携弓手三轻兵伏击",
				"color": Color(1.0, 0.52, 0.72),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 260.0, "y": fy},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 420.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -300.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 80.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -420.0, "y": l1},
				],
			},
		],
		"tint": Color(0.94, 0.88, 1.02), "bamboo": true, "eaves": true,
	}))

	# 第 9 关 (idx 8): Vertical multi-tier gauntlet
	rooms.append(_make_room({
		"id": &"s09_flying_eaves", "idx": 8,
		"title": "第 9 关 · 垂檐飞阁",
		"sub": "三层立体混战 · 结合学成的空战技与破韧技清空阁楼守军",
		"half_width": 768.0, "ceiling_y": -520.0,
		"platforms": [
			{"x": -390.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 390.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 260.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -260.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 540.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 9 关 · 第 1/2 波", "sub": "三层阁楼全军与金铃赏怪",
				"color": Color(0.76, 0.78, 1.0),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 220.0, "y": fy},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": -180.0, "y": fy - 205.0},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 260.0, "y": fy - 210.0},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 0.0, "y": l2},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -390.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 390.0, "y": l1},
				],
			},
			{
				"banner": "第 9 关 · 第 2/2 波", "sub": "影武双妖鸦配轻兵夹击",
				"color": Color(0.96, 0.56, 0.80),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 180.0, "y": fy},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": -240.0, "y": fy - 200.0},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 320.0, "y": fy - 210.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -280.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 390.0, "y": l1},
				],
			},
		],
		"tint": Color(0.92, 0.90, 1.06), "eaves": true,
	}))

	# 第 10 关 (idx 9): ACT II BOSS — 巡天鸦 · 归羽 (Unlocks Boss Ultimate: 苍穹羽岚阵!)
	rooms.append(_make_room({
		"id": &"s10_boss_kite", "idx": 9,
		"title": "第 10 关 · 巡天孤塔（首领）",
		"sub": "击破首领「巡天鸦·归羽」可习得专属必杀【苍穹羽岚阵】",
		"half_width": 704.0, "ceiling_y": -520.0, "spawn_x": -580.0, "lock_x": -490.0, "exit_x": 644.0,
		"platforms": [
			{"x": -390.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 390.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 260.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -545.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 545.0, "y": fy},
		],
		"waves": [
			{
				"banner": "巡天孤塔 · 妖鸦前卫 1/2", "sub": "双空战妖鸦携轻兵与金铃赏怪",
				"color": Color(0.84, 0.72, 1.0),
				"enemies": [
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": -180.0, "y": fy - 200.0},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 220.0, "y": fy - 210.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 300.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -390.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 390.0, "y": l1},
				],
			},
			{
				"banner": "巡天孤塔 · 塔顶护法 2/2", "sub": "击溃影武弓手护卫群，迎战巡天鸦·归羽",
				"color": Color(1.0, 0.56, 0.74),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 160.0, "y": fy},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 0.0, "y": l2},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 360.0, "y": fy - 200.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -260.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 390.0, "y": l1},
				],
			},
			{"boss": ChapterBoss.Kind.KITE},
		],
		"tint": Color(0.92, 0.90, 1.06), "eaves": true,
	}))

	# ==================== 第三幕：绯月残亭（第 11 - 15 关） ====================

	# 第 11 关 (idx 10): Act III Rest Stage (Tea Shrine + full item refill + equip Kite Boss Ult!)
	rooms.append(_make_room({
		"id": &"s11_crimson_rest", "idx": 10,
		"title": "第 11 关 · 绯月茶歇（茶歇）",
		"sub": "击碎茶龛回血并补满道具 · 按 C 装配【苍穹羽岚阵】并冲击宗师招式",
		"half_width": 576.0, "ceiling_y": -380.0, "spawn_x": -460.0, "lock_x": 9999.0, "exit_x": 516.0,
		"has_gap": true, "gap_start": -76.0, "gap_end": 76.0,
		"platforms": [{"x": -220.0, "y": l1, "width": 190.0, "tier": 1}],
		"props": [
			{"kind": BreakableProp.PropKind.TEA_SHRINE, "x": -290.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 180.0, "y": fy},
		],
		"waves": [],
		"tint": Color(1.04, 0.88, 0.90), "bamboo": true, "torii": true,
	}))

	# 第 12 关 (idx 11): Twin ShadowRonin duel
	rooms.append(_make_room({
		"id": &"s12_twin_shadows", "idx": 11,
		"title": "第 12 关 · 双影竹径",
		"sub": "双影武精英交替突袭 · 善用起手闪避取消与 10 连破韧绝命",
		"half_width": 832.0,
		"platforms": [
			{"x": -420.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 420.0, "y": l1, "width": 200.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -560.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 560.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 12 关 · 第 1/2 波", "sub": "影武先锋携四轻兵与金铃赏怪",
				"color": Color(1.0, 0.54, 0.68),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 220.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -260.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 420.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -420.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 360.0, "y": fy},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 490.0, "y": fy},
				],
			},
			{
				"banner": "第 12 关 · 第 2/2 波", "sub": "双影武携三轻兵合围",
				"color": Color(1.0, 0.36, 0.56),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": -220.0, "y": fy},
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 280.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 40.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -420.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 420.0, "y": l1},
				],
			},
		],
		"tint": Color(1.04, 0.86, 0.90), "bamboo": true, "eaves": true,
	}))

	# 第 13 关 (idx 12): Arrow Storm Gallery (deflection & oil fire control)
	rooms.append(_make_room({
		"id": &"s13_arrow_gallery", "idx": 12,
		"title": "第 13 关 · 箭雨高廊",
		"sub": "双弓手高台压制配合重甲推进 · 挥刀斩矢弹返一箭反破重甲",
		"half_width": 896.0, "ceiling_y": -400.0,
		"platforms": [
			{"x": -480.0, "y": l1, "width": 210.0, "tier": 1},
			{"x": 480.0, "y": l1, "width": 210.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -310.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 310.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 13 关 · 第 1/2 波", "sub": "双弓手重甲轻兵阵与金铃赏怪",
				"color": Color(1.0, 0.68, 0.42),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 180.0, "y": fy},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": -480.0, "y": l1},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 480.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -240.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 380.0, "y": fy},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 540.0, "y": fy},
				],
			},
			{
				"banner": "第 13 关 · 第 2/2 波", "sub": "双重甲护弓轻兵阵",
				"color": Color(1.0, 0.50, 0.34),
				"enemies": [
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": -220.0, "y": fy},
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 260.0, "y": fy},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 480.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -480.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 80.0, "y": fy},
				],
			},
		],
		"tint": Color(1.05, 0.84, 0.86), "eaves": true,
	}))

	# 第 14 关 (idx 13): Pre-Boss Crucible (all enemy archetypes!)
	rooms.append(_make_room({
		"id": &"s14_shrine_forecourt", "idx": 13,
		"title": "第 14 关 · 残亭前殿",
		"sub": "绯月前殿试炼 · 全敌种联手合围，决战前最后冲刺满级构筑",
		"half_width": 832.0, "ceiling_y": -480.0,
		"platforms": [
			{"x": -430.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 430.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 240.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -280.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 580.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 14 关 · 第 1/2 波", "sub": "前殿全军合围与金铃赏怪",
				"color": Color(1.0, 0.56, 0.48),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 200.0, "y": fy},
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 420.0, "y": fy},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": -120.0, "y": fy - 205.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -280.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 430.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": -430.0, "y": l1},
				],
			},
			{
				"banner": "第 14 关 · 第 2/2 波", "sub": "双影武弓手轻兵群与金铃赏怪",
				"color": Color(1.0, 0.42, 0.54),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": -220.0, "y": fy},
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 260.0, "y": fy},
					{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 0.0, "y": l2},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -430.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 430.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 480.0, "y": fy},
				],
			},
		],
		"tint": Color(1.06, 0.82, 0.84), "eaves": true, "torii": true,
	}))

	# 第 15 关 (idx 14): ACT III FINAL BOSS — 浪人剑圣 · 绯月 (Unlocks Boss Ultimate: 残亭断潮斩!)
	rooms.append(_make_room({
		"id": &"s15_boss_swordmaster", "idx": 14,
		"title": "第 15 关 · 绯月剑圣殿（终首领）",
		"sub": "月湖残亭终战 · 击败「浪人剑圣·绯月」习得终极必杀【残亭断潮斩】",
		"half_width": 832.0, "ceiling_y": -400.0, "spawn_x": -690.0, "lock_x": -580.0, "exit_x": 772.0,
		"platforms": [
			{"x": -480.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 480.0, "y": l1, "width": 200.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -610.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 610.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 0.0, "y": fy},
		],
		"waves": [
			{
				"banner": "绯月剑圣殿 · 亲卫破阵 1/2", "sub": "影武重甲妖鸦轻兵与金铃赏怪",
				"color": Color(1.0, 0.64, 0.54),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 220.0, "y": fy},
					{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 420.0, "y": fy},
					{"kind": EnemyController.Archetype.SKY_TENGU, "x": 120.0, "y": fy - 205.0},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -480.0, "y": l1},
					{"kind": EnemyController.Archetype.REWARD_SPRITE, "x": 480.0, "y": l1},
				],
			},
			{
				"banner": "绯月剑圣殿 · 双影护法 2/2", "sub": "击败双影三轻兵，迎战浪人剑圣·绯月",
				"color": Color(1.0, 0.54, 0.68),
				"enemies": [
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": -260.0, "y": fy},
					{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 320.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 40.0, "y": fy},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -480.0, "y": l1},
					{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 480.0, "y": l1},
				],
			},
			{"boss": ChapterBoss.Kind.SWORDMASTER},
		],
		"tint": Color(1.08, 0.80, 0.82), "eaves": true, "torii": true, "final_boss": true,
	}))

	return rooms
