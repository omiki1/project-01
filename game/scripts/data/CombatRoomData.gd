class_name CombatRoomData
extends Resource

## Data-driven 15-stage Chapter 1 《月湖残亭》 campaign specification (v2 polished roster).
## 3-Act x 5-Stage pacing, zero-stat growth, deterministic enemy lineups (same-screen cap <= 4).
## Metrics: 1m = 64px. L0 = floor 560, L1 = 442 (+118px), L2 = 296 (+264px).
## New polished mechanics (2026-12-24): ArrowRainController zones and three-source HazardZone allegiance.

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

# Optional cosmetic mastery seal (pure account ledger entry, never a stat reward).
@export var seal_id: StringName = &""
@export var seal_title: String = ""
@export var seal_desc: String = ""
@export var seal_kind: StringName = &""
@export var seal_target: int = 1


static func _mob(kind: int, x: float, y: float, extra: Dictionary = {}) -> Dictionary:
	var d := {"kind": kind, "x": x, "y": y}
	for k: Variant in extra.keys():
		d[k] = extra[k]
	return d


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
	var seal: Dictionary = cfg.get("seal", {})
	r.seal_id = StringName(seal.get("id", &""))
	r.seal_title = String(seal.get("title", ""))
	r.seal_desc = String(seal.get("desc", ""))
	r.seal_kind = StringName(seal.get("kind", &""))
	r.seal_target = int(seal.get("target", 1))
	return r


static func build_chapter1_rooms() -> Array[CombatRoomData]:
	var fy := ArenaGridOverlay.FLOOR_Y
	var l1 := ArenaGridOverlay.PLATFORM_Y
	var l2 := fy - 264.0
	var G := EnemyController.Archetype.STRIKER_GRUNT
	var H := EnemyController.Archetype.ARMORED_GUARD
	var R := EnemyController.Archetype.SHADOW_RONIN
	var T := EnemyController.Archetype.SKY_TENGU
	var B := EnemyController.Archetype.BOW_ASHIGARU
	var BOUNTY := {"bounty": true}
	var CALLER := {"role": &"arrow_caller"}
	var rooms: Array[CombatRoomData] = []

	# ==================== 第一幕：湖桥初试（第 1 - 5 关） ====================

	# 第 1 关 (idx 0): Opening vista corridor — break shoji, safe practice deck + pillar, no enemies.
	rooms.append(_make_room({
		"id": &"s01_bridge_vista", "idx": 0,
		"title": "第 1 关 · 月湖残桥",
		"sub": "轻斩破开障子门 · 试刀坪自由试跳与破柱 · 首课完成后获招式点",
		"half_width": 512.0, "ceiling_y": -400.0, "spawn_x": -450.0, "lock_x": 9999.0, "exit_x": 462.0,
		"platforms": [
			{"x": 80.0, "y": l1, "width": 210.0, "tier": 1},
			{"x": 286.0, "y": l1, "width": 150.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 20.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 372.0, "y": fy},
		],
		"waves": [],
		"tint": Color(0.95, 0.98, 1.04), "torii": true,
	}))

	# 第 2 关 (idx 1): First real fight — grunts warm-up; heavy guard anchors beside a lantern pillar.
	rooms.append(_make_room({
		"id": &"s02_courtyard", "idx": 1,
		"title": "第 2 关 · 临湖演武庭",
		"sub": "轻兵热身 · 挑空落台与重甲撞柱破韧（击退重甲撞上灯笼柱触发震荡）",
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
				"banner": "第 2 关 · 第 1/2 波", "sub": "三轻兵分散试探 · 热身挑空与落台",
				"color": Color(0.45, 0.90, 1.0),
				"enemies": [
					_mob(G, 120.0, fy), _mob(G, -260.0, fy), _mob(G, 340.0, l1),
				],
			},
			{
				"banner": "第 2 关 · 第 2/2 波", "sub": "重甲兵现身灯柱旁 · 击退撞柱触发 +28 破韧震荡",
				"color": Color(1.0, 0.78, 0.32),
				"enemies": [
					_mob(H, 390.0, fy), _mob(G, -220.0, fy), _mob(G, 150.0, fy), _mob(G, -340.0, l1),
				],
			},
		],
		"seal": {"id": &"seal_courtyard_pillar", "title": "撞柱", "desc": "借灯笼柱震荡使至少 1 名敌人破韧", "kind": &"pillar_break", "target": 1},
	}))

	# 第 3 关 (idx 2): Mist Steps — asymmetric platforms, shoji cover, first point-arrow warning in wave 2.
	rooms.append(_make_room({
		"id": &"s03_mist_steps", "idx": 2,
		"title": "第 3 关 · 雾岸石阶",
		"sub": "障子门挡箭 · 挥刀斩矢弹返 · 留意朱砂墨圈收束：点名落矢可弹返，不要站在原地",
		"half_width": 832.0,
		"platforms": [
			{"x": -430.0, "y": l1, "width": 190.0, "tier": 1},
			{"x": 430.0, "y": l1, "width": 190.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -120.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 520.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 3 关 · 第 1/2 波", "sub": "高台弓手瞄准 · 借障子门挡箭或挥刀弹返",
				"color": Color(0.55, 0.94, 0.72),
				"enemies": [
					_mob(B, 430.0, l1), _mob(G, 120.0, fy), _mob(G, -260.0, fy),
				],
			},
			{
				"banner": "第 3 关 · 第 2/2 波", "sub": "掌矢弓手首见 · 墨圈收束时离位，或于落矢前 12 帧挥刀弹返",
				"color": Color(1.0, 0.82, 0.45),
				"enemies": [
					_mob(B, -430.0, l1, CALLER), _mob(H, 300.0, fy, BOUNTY), _mob(G, -80.0, fy), _mob(G, 170.0, fy),
				],
				"arrow_rain": {"mode": &"point_only", "first_delay": 90, "interval": 240, "point_offsets": [0.0]},
			},
		],
		"tint": Color(0.92, 1.0, 0.98), "bamboo": true,
		"seal": {"id": &"seal_mist_wind", "title": "听风", "desc": "成功弹返普通箭矢或点名落矢并命中敌人至少 1 次", "kind": &"deflect_hit", "target": 1},
	}))

	# 第 4 关 (idx 3): Oil Corridor — neutral oil fire first lesson; heavies cluster around braziers.
	rooms.append(_make_room({
		"id": &"s04_oil_corridor", "idx": 3,
		"title": "第 4 关 · 焚油回廊",
		"sub": "击碎火油铜盆铺设 3.5s 火带：重甲与你都会被灼伤 · 引重甲入火锁死回韧并破韧",
		"half_width": 896.0, "ceiling_y": -360.0,
		"platforms": [
			{"x": -450.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 390.0, "y": l1, "width": 180.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -230.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 230.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 560.0, "y": fy},
			{"kind": BreakableProp.PropKind.BRITTLE_WALL, "x": -620.0, "y": fy, "reward": &"oil_cache"},
		],
		"waves": [
			{
				"banner": "第 4 关 · 第 1/2 波", "sub": "重甲兵现身 · 点盆引火，自己别站在橙色火带里",
				"color": Color(1.0, 0.68, 0.28),
				"enemies": [
					_mob(H, 270.0, fy), _mob(G, -260.0, fy), _mob(G, 100.0, fy), _mob(G, -450.0, l1),
				],
			},
			{
				"banner": "第 4 关 · 第 2/2 波", "sub": "双重甲压阵 · 借场景火油灼烧令其破韧",
				"color": Color(1.0, 0.56, 0.26),
				"enemies": [
					_mob(H, -300.0, fy), _mob(H, 250.0, fy), _mob(G, -390.0, l1), _mob(G, 100.0, fy),
				],
			},
		],
		"tint": Color(0.96, 0.94, 0.90), "bamboo": true, "eaves": true,
		"seal": {"id": &"seal_oil_avoid", "title": "避焚", "desc": "以场景火油使重甲破韧至少 1 次，且本关未被火油灼伤", "kind": &"fire_break", "target": 1},
	}))

	# 第 5 关 (idx 4): ACT I BOSS — Warden. Neutral braziers + enemy-owned hammer/charge fire.
	rooms.append(_make_room({
		"id": &"s05_boss_warden", "idx": 4,
		"title": "第 5 关 · 焚灯断廊（首领）",
		"sub": "击破首领「焚灯守·铁岳」可习得专属必杀【焚地碎岳斩】 · 橙色火油双方皆伤，朱红锤火只追你",
		"half_width": 896.0, "ceiling_y": -360.0, "spawn_x": -760.0, "lock_x": -650.0, "exit_x": 836.0,
		"platforms": [
			{"x": -470.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 475.0, "y": l1, "width": 210.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -585.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -230.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 240.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 585.0, "y": fy},
		],
		"waves": [
			{
				"banner": "焚灯断廊 · 前哨清场 1/2", "sub": "清扫高台弓手与三轻兵 · 整备机关迎战守将",
				"color": Color(0.55, 0.94, 0.72),
				"enemies": [
					_mob(B, 475.0, l1), _mob(G, -260.0, fy), _mob(G, 70.0, fy), _mob(G, 300.0, fy),
				],
			},
			{
				"banner": "焚灯断廊 · 守将亲卫 2/2", "sub": "双重甲压阵 · 善用场地火油后迎战铁岳",
				"color": Color(1.0, 0.62, 0.24),
				"enemies": [
					_mob(H, -250.0, fy), _mob(H, 330.0, fy, BOUNTY), _mob(G, -470.0, l1), _mob(G, 475.0, l1),
				],
			},
			{"boss": ChapterBoss.Kind.WARDEN},
		],
		"tint": Color(0.90, 1.02, 0.98), "bamboo": true, "eaves": true,
		"seal": {"id": &"seal_warden_fire", "title": "焚灯", "desc": "以场景火油使铁岳破韧至少 1 次", "kind": &"fire_break_boss", "target": 1},
	}))

	# ==================== 第二幕：竹影登塔（第 6 - 10 关） ====================

	# 第 6 关 (idx 5): Rest stage — break tea shrine for heal/refill OR preserve it for the 守龛 seal.
	rooms.append(_make_room({
		"id": &"s06_rest_bridge", "idx": 5,
		"title": "第 6 关 · 断桥竹廊（茶歇）",
		"sub": "击碎青玉茶龛回血 +30 并补满道具 · 或护龛完整走到出口获「守龛」印（不可兼得）",
		"half_width": 576.0, "ceiling_y": -360.0, "spawn_x": -460.0, "lock_x": 9999.0, "exit_x": 516.0,
		"has_gap": true, "gap_start": -80.0, "gap_end": 80.0,
		"platforms": [{"x": 320.0, "y": l1, "width": 190.0, "tier": 1}],
		"props": [
			{"kind": BreakableProp.PropKind.TEA_SHRINE, "x": -270.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 165.0, "y": fy},
			{"kind": BreakableProp.PropKind.BRITTLE_WALL, "x": 395.0, "y": fy, "reward": &"alcove_cache"},
		],
		"waves": [],
		"tint": Color(0.86, 0.95, 1.06), "bamboo": true, "torii": true,
		"seal": {"id": &"seal_rest_bridge", "title": "守龛", "desc": "不击碎茶龛并抵达出口", "kind": &"keep_shrine", "target": 1},
	}))

	# 第 7 关 (idx 6): Asymmetric bamboo springs + aerial first lesson.
	rooms.append(_make_room({
		"id": &"s07_bamboo_spring", "idx": 6,
		"title": "第 7 关 · 翠竹跃台",
		"sub": "两处翠竹跳垫错位接力 · 升空追击与风路踩头专克空战妖鸦，地面轻兵趁机偷袭",
		"half_width": 704.0, "ceiling_y": -520.0,
		"platforms": [
			{"x": -390.0, "y": l1, "width": 190.0, "tier": 1},
			{"x": 355.0, "y": l1, "width": 170.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 230.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 242.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -548.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 552.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 7 关 · 第 1/2 波", "sub": "双空战妖鸦现身 · 借跳垫升空，留意地面轻兵",
				"color": Color(0.76, 0.64, 1.0),
				"enemies": [
					_mob(T, 160.0, fy - 205.0), _mob(T, -210.0, fy - 200.0), _mob(G, 250.0, fy), _mob(G, -390.0, l1),
				],
			},
			{
				"banner": "第 7 关 · 第 2/2 波", "sub": "双妖鸦配金铃重甲 · 高空与地面同时取舍",
				"color": Color(0.84, 0.72, 1.0),
				"enemies": [
					_mob(T, 180.0, fy - 205.0), _mob(T, -225.0, fy - 205.0), _mob(H, 380.0, fy, BOUNTY), _mob(G, -390.0, l1),
				],
			},
		],
		"tint": Color(0.90, 0.94, 1.06), "bamboo": true,
		"seal": {"id": &"seal_bamboo_air", "title": "乘风", "desc": "在滞空状态以空中攻击终结至少 1 名敌人", "kind": &"air_finisher", "target": 1},
	}))

	# 第 8 关 (idx 7): Shadow ronin debut — wave 1 is a solo spotlight duel, no bounty contamination.
	rooms.append(_make_room({
		"id": &"s08_shadow_ambush", "idx": 7,
		"title": "第 8 关 · 影廊伏击",
		"sub": "影武精英初登场 · 第一波独场读红闪；用极限闪避反击、拼刀或穿背破韧 · 橙色火油不再只伤敌",
		"half_width": 832.0,
		"platforms": [
			{"x": -430.0, "y": l1, "width": 190.0, "tier": 1},
			{"x": 330.0, "y": l1, "width": 190.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -180.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 150.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 8 关 · 第 1/2 波", "sub": "影武独场 · 先看清红闪与影步再出招；可尝试极限闪避反打",
				"color": Color(1.0, 0.44, 0.66),
				"enemies": [
					_mob(R, 220.0, fy),
				],
			},
			{
				"banner": "第 8 关 · 第 2/2 波", "sub": "影武携手高台弓手与双轻兵 · 注意走位别踩进火带",
				"color": Color(1.0, 0.52, 0.72),
				"enemies": [
					_mob(R, 260.0, fy), _mob(B, 330.0, l1), _mob(G, -280.0, fy), _mob(G, 60.0, fy),
				],
			},
		],
		"tint": Color(0.94, 0.88, 1.02), "bamboo": true, "eaves": true,
		"seal": {"id": &"seal_shadow_counter", "title": "照影", "desc": "以极限闪避触发的反击命中影武至少 1 次", "kind": &"dodge_counter_hit", "target": 1},
	}))

	# 第 9 关 (idx 8): Three-tier tower with staggered eaves, off-center springs and neutral oil risk.
	rooms.append(_make_room({
		"id": &"s09_flying_eaves", "idx": 8,
		"title": "第 9 关 · 垂檐飞阁",
		"sub": "错位三檐与双跳垫 · 先夺高台弓手或先清地面重甲？火油盆双方都伤，登梁作战需择位",
		"half_width": 768.0, "ceiling_y": -520.0,
		"platforms": [
			{"x": -410.0, "y": l1, "width": 185.0, "tier": 1},
			{"x": 372.0, "y": l1, "width": 180.0, "tier": 1},
			{"x": 10.0, "y": l2, "width": 250.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": -40.0, "y": fy},
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 280.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -250.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 560.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 9 关 · 第 1/2 波", "sub": "重甲地面推进 · 双妖鸦环绕 · L2 吊梁弓手俯射",
				"color": Color(0.76, 0.78, 1.0),
				"enemies": [
					_mob(H, 230.0, fy), _mob(T, -180.0, fy - 205.0), _mob(T, 290.0, fy - 210.0), _mob(B, 10.0, l2),
				],
			},
			{
				"banner": "第 9 关 · 第 2/2 波", "sub": "影武坐镇下层 · 双妖鸦与轻兵夹击 · 登梁终结可得「登檐」印",
				"color": Color(0.96, 0.56, 0.80),
				"enemies": [
					_mob(R, 180.0, fy), _mob(T, -240.0, fy - 200.0), _mob(T, 300.0, fy - 210.0), _mob(G, -300.0, fy),
				],
			},
		],
		"tint": Color(0.92, 0.90, 1.06), "eaves": true,
		"seal": {"id": &"seal_eaves_l2", "title": "登檐", "desc": "在 L2 吊梁上以空中攻击终结至少 1 名敌人", "kind": &"l2_air_finisher", "target": 1},
	}))

	# 第 10 关 (idx 9): ACT II BOSS — Kite; skip neutral fire, keep aerial purity.
	rooms.append(_make_room({
		"id": &"s10_boss_kite", "idx": 9,
		"title": "第 10 关 · 巡天孤塔（首领）",
		"sub": "击破首领「巡天鸦·归羽」可习得专属必杀【苍穹羽岚阵】 · 借竹跳垫腾空追击，挥刀弹返羽矢",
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
				"banner": "巡天孤塔 · 妖鸦前卫 1/2", "sub": "双妖鸦与金铃重甲 · 借跳垫升空先夺主动",
				"color": Color(0.84, 0.72, 1.0),
				"enemies": [
					_mob(T, -180.0, fy - 200.0), _mob(T, 220.0, fy - 210.0), _mob(H, 390.0, fy, BOUNTY), _mob(G, -300.0, fy),
				],
			},
			{
				"banner": "巡天孤塔 · 塔顶护法 2/2", "sub": "影武、L2 弓手与妖鸦立体合围 · 清场后迎战归羽",
				"color": Color(1.0, 0.56, 0.74),
				"enemies": [
					_mob(R, 160.0, fy), _mob(B, 0.0, l2), _mob(T, 380.0, fy - 200.0), _mob(G, -260.0, fy),
				],
			},
			{"boss": ChapterBoss.Kind.KITE},
		],
		"tint": Color(0.92, 0.90, 1.06), "eaves": true,
		"seal": {"id": &"seal_kite_reflect", "title": "反羽", "desc": "弹返归羽的羽矢或羽刃并命中他至少 1 次", "kind": &"deflect_feather", "target": 1},
	}))

	# ==================== 第三幕：绯月残亭（第 11 - 15 关） ====================

	# 第 11 关 (idx 10): Second tea rest — same shrine tradeoff.
	rooms.append(_make_room({
		"id": &"s11_crimson_rest", "idx": 10,
		"title": "第 11 关 · 绯月茶歇（歇）",
		"sub": "击碎茶龛回血补满 · 或护龛完整离开获「守龛」印 · 按 C 装配【苍穹羽岚阵】再战终章",
		"half_width": 576.0, "ceiling_y": -380.0, "spawn_x": -460.0, "lock_x": 9999.0, "exit_x": 516.0,
		"has_gap": true, "gap_start": -76.0, "gap_end": 76.0,
		"platforms": [{"x": -220.0, "y": l1, "width": 190.0, "tier": 1}],
		"props": [
			{"kind": BreakableProp.PropKind.TEA_SHRINE, "x": -290.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 180.0, "y": fy},
		],
		"waves": [],
		"tint": Color(1.04, 0.88, 0.90), "bamboo": true, "torii": true,
		"seal": {"id": &"seal_crimson_rest", "title": "守龛", "desc": "不击碎茶龛并抵达出口", "kind": &"keep_shrine", "target": 1},
	}))

	# 第 12 关 (idx 11): Twin shadow duel — wave 2 is pure dual elite (one gold-shadow bounty), no grunts.
	rooms.append(_make_room({
		"id": &"s12_twin_shadows", "idx": 11,
		"title": "第 12 关 · 双影竹径",
		"sub": "轻兵热身之后是纯粹双影对决 · 第二段无杂兵；读红闪、极限闪避反击，无伤取胜可得「双绝」印",
		"half_width": 832.0,
		"platforms": [
			{"x": -420.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 420.0, "y": l1, "width": 200.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -560.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 560.0, "y": fy},
			{"kind": BreakableProp.PropKind.BRITTLE_WALL, "x": 670.0, "y": fy, "reward": &"alcove_cache"},
		],
		"waves": [
			{
				"banner": "第 12 关 · 第 1/2 波", "sub": "影武先锋携三轻兵热身 · 省下道具与状态迎接双影",
				"color": Color(1.0, 0.54, 0.68),
				"enemies": [
					_mob(R, 230.0, fy), _mob(G, -260.0, fy), _mob(G, 50.0, fy), _mob(G, 420.0, l1),
				],
			},
			{
				"banner": "第 12 关 · 第 2/2 波", "sub": "双影对决 · 无杂兵、无火油；不受伤获胜可得「双绝」印",
				"color": Color(1.0, 0.36, 0.56),
				"enemies": [
					_mob(R, -220.0, fy), _mob(R, 280.0, fy, BOUNTY),
				],
			},
		],
		"tint": Color(1.04, 0.86, 0.90), "bamboo": true, "eaves": true,
		"seal": {"id": &"seal_twin_flawless", "title": "双绝", "desc": "第二段双影对决中不受伤并获胜", "kind": &"twin_perfect", "target": 1},
	}))

	# 第 13 关 (idx 12): Arrow Storm Gallery — point + lane volleys, shoji covers horizontal arrows only, neutral oil.
	rooms.append(_make_room({
		"id": &"s13_arrow_gallery", "idx": 12,
		"title": "第 13 关 · 箭雨高廊",
		"sub": "两种落矢：墨圈点名可挥刀弹返 · 朱红箭道封路只能离位 · 障子门挡横向箭不挡天降落矢",
		"half_width": 896.0, "ceiling_y": -400.0,
		"platforms": [
			{"x": -480.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 478.0, "y": l1, "width": 190.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -310.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 0.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 310.0, "y": fy},
		],
		"waves": [
			{
				"banner": "第 13 关 · 第 1/2 波", "sub": "掌矢与普通弓手混编 · 先杀掌矢可停箭雨；墨圈可弹、箭道只躲",
				"color": Color(1.0, 0.68, 0.42),
				"enemies": [
					_mob(B, -480.0, l1, CALLER), _mob(B, 478.0, l1), _mob(H, 250.0, fy, BOUNTY), _mob(G, -150.0, fy),
				],
				"arrow_rain": {"mode": &"mixed", "first_delay": 60, "interval": 240, "point_offsets": [0.0], "lanes": [-250.0, 0.0, 250.0]},
			},
			{
				"banner": "第 13 关 · 第 2/2 波", "sub": "双重甲压阵 · 箭道封住侧翼，留出地火与落矢的走位空间",
				"color": Color(1.0, 0.50, 0.34),
				"enemies": [
					_mob(B, 478.0, l1, CALLER), _mob(H, -260.0, fy), _mob(H, 260.0, fy), _mob(G, 0.0, fy),
				],
				"arrow_rain": {"mode": &"mixed", "first_delay": 60, "interval": 210, "point_offsets": [0.0], "lanes": [-330.0, 0.0, 330.0]},
			},
		],
		"tint": Color(1.05, 0.84, 0.86), "eaves": true,
		"seal": {"id": &"seal_gallery_rain", "title": "听雨", "desc": "弹返点名落矢并命中敌人至少 1 次", "kind": &"deflect_fall", "target": 1},
	}))

	# 第 14 关 (idx 13): Pre-boss forecourt — three themed segments: arrow+oil, eaves, remnants.
	rooms.append(_make_room({
		"id": &"s14_shrine_forecourt", "idx": 13,
		"title": "第 14 关 · 残亭前殿",
		"sub": "终战前哨三段考核：矢火段 → 登檐段 → 残影段 · 段间机关不重置，三段全程不触火可得「三折」印",
		"half_width": 832.0, "ceiling_y": -480.0,
		"platforms": [
			{"x": -430.0, "y": l1, "width": 190.0, "tier": 1},
			{"x": 418.0, "y": l1, "width": 185.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 240.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": -20.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -290.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 590.0, "y": fy},
		],
		"waves": [
			{
				"banner": "残亭前殿 · 第一段 矢火", "sub": "掌矢弓手与重甲推进 · 落矢墨圈与中性火油同时在场，先读位置再出手",
				"color": Color(1.0, 0.62, 0.36),
				"enemies": [
					_mob(B, 418.0, l1, CALLER), _mob(H, 220.0, fy), _mob(G, -300.0, fy), _mob(G, 30.0, fy),
				],
				"arrow_rain": {"mode": &"point_only", "first_delay": 60, "interval": 240, "point_offsets": [0.0]},
			},
			{
				"banner": "残亭前殿 · 第二段 登檐", "sub": "影武地面牵制 · 双妖鸦与 L2 弓手封锁上空 · 借跳垫夺回高处",
				"color": Color(0.82, 0.68, 1.0),
				"enemies": [
					_mob(R, 180.0, fy), _mob(T, -200.0, fy - 200.0), _mob(T, 280.0, fy - 210.0), _mob(B, 0.0, l2),
				],
			},
			{
				"banner": "残亭前殿 · 第三段 残影", "sub": "普通影武 + 金铃影武 + 重甲 · 以精英混编收束前哨，留力迎战绯月",
				"color": Color(1.0, 0.48, 0.58),
				"enemies": [
					_mob(R, -240.0, fy), _mob(R, 260.0, fy, BOUNTY), _mob(H, 40.0, fy),
				],
			},
		],
		"tint": Color(1.06, 0.82, 0.84), "eaves": true, "torii": true,
		"seal": {"id": &"seal_forecourt_trial", "title": "三折", "desc": "三段全部通过且全程未受到场景火油伤害", "kind": &"triple_no_fire", "target": 1},
	}))

	# 第 15 关 (idx 14): ACT III FINAL BOSS — Swordmaster; pure center duel, phase-2 fire is enemy-owned.
	rooms.append(_make_room({
		"id": &"s15_boss_swordmaster", "idx": 14,
		"title": "第 15 关 · 绯月剑圣殿（终首领）",
		"sub": "月湖残亭终战 · 击败「浪人剑圣·绯月」习得终极必杀【残亭断潮斩】 · 血月二阶段断柱之火只追玩家",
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
				"banner": "绯月剑圣殿 · 亲卫破阵 1/2", "sub": "影武、重甲、妖鸦、轻兵各一 · 复习全兵种，省下气力",
				"color": Color(1.0, 0.64, 0.54),
				"enemies": [
					_mob(R, 220.0, fy), _mob(H, 400.0, fy), _mob(T, 100.0, fy - 205.0), _mob(G, -470.0, l1),
				],
			},
			{
				"banner": "绯月剑圣殿 · 双影护法 2/2", "sub": "双影携两轻兵护法 · 清场后迎战绯月，注意中央火油会灼伤自己",
				"color": Color(1.0, 0.54, 0.68),
				"enemies": [
					_mob(R, -240.0, fy), _mob(R, 270.0, fy), _mob(G, -480.0, l1), _mob(G, 480.0, l1),
				],
			},
			{"boss": ChapterBoss.Kind.SWORDMASTER},
		],
		"tint": Color(1.08, 0.80, 0.82), "eaves": true, "torii": true, "final_boss": true,
		"seal": {"id": &"seal_swordmaster_clash", "title": "断潮", "desc": "在绯月战中成功拼刀（刃返）至少 1 次", "kind": &"blade_clash", "target": 1},
	}))

	return rooms


static func build_chapter2_rooms() -> Array[CombatRoomData]:
	var fy := ArenaGridOverlay.FLOOR_Y
	var l1 := ArenaGridOverlay.PLATFORM_Y
	var l2 := fy - 264.0
	var G := EnemyController.Archetype.STRIKER_GRUNT
	var H := EnemyController.Archetype.ARMORED_GUARD
	var R := EnemyController.Archetype.SHADOW_RONIN
	var T := EnemyController.Archetype.SKY_TENGU
	var B := EnemyController.Archetype.BOW_ASHIGARU
	var BOUNTY := {"bounty": true}
	var CALLER := {"role": &"arrow_caller"}
	var rooms: Array[CombatRoomData] = []

	# ==================== 二章骨架：霜烬古驿（第 1 - 5 关） ====================

	# 第 1 关 (idx 0): 霜烬驿门 — Opening vista corridor, 0 waves.
	rooms.append(_make_room({
		"id": &"c2_s01_frost_post", "idx": 0,
		"title": "第 1 关 · 霜烬驿门",
		"sub": "霜烬古驿入口 · 轻斩破开驿门障子 · 试锋台熟悉寒驿格局",
		"half_width": 576.0, "ceiling_y": -400.0, "spawn_x": -460.0, "lock_x": 9999.0, "exit_x": 516.0,
		"platforms": [
			{"x": 96.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 310.0, "y": l1, "width": 160.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 24.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 412.0, "y": fy},
		],
		"waves": [],
		"tint": Color(0.84, 0.92, 1.06), "torii": true,
	}))

	# 第 2 关 (idx 1): 残垣马厩 — 2 waves with Oil Braziers + L1 platforms.
	rooms.append(_make_room({
		"id": &"c2_s02_charred_stable", "idx": 1,
		"title": "第 2 关 · 残垣马厩",
		"sub": "残垣火油伏兵 · 引重甲入火锁死回韧 · 避火破甲可得「余烬」印",
		"half_width": 832.0, "ceiling_y": -360.0, "spawn_x": -690.0, "lock_x": -580.0, "exit_x": 772.0,
		"platforms": [
			{"x": -410.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 410.0, "y": l1, "width": 200.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -220.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 220.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 540.0, "y": fy},
		],
		"waves": [
			{
				"banner": "霜烬古驿 · 第 2 关 1/2 波", "sub": "马厩伏兵 · 高台弓手与三轻兵夹击",
				"color": Color(0.62, 0.88, 1.0),
				"enemies": [
					_mob(B, 410.0, l1), _mob(G, -240.0, fy), _mob(G, 140.0, fy), _mob(G, -410.0, l1),
				],
			},
			{
				"banner": "霜烬古驿 · 第 2 关 2/2 波", "sub": "重甲守厩现身 · 破盆引火破韧且勿自焚",
				"color": Color(1.0, 0.68, 0.34),
				"enemies": [
					_mob(H, 260.0, fy, BOUNTY), _mob(B, -410.0, l1), _mob(G, -180.0, fy), _mob(G, 100.0, fy),
				],
			},
		],
		"tint": Color(0.86, 0.90, 1.02), "eaves": true,
		"seal": {"id": &"c2_seal_stable_fire", "title": "余烬", "desc": "以场景火油使重甲破韧至少 1 次，且本关未被火油灼伤", "kind": &"fire_break", "target": 1},
	}))

	# 第 3 关 (idx 2): 霜桥栈道（茶歇） — Bridge gap (-84..84), Tea Shrine + Shoji Screen, 0 waves.
	rooms.append(_make_room({
		"id": &"c2_s03_broken_causeway", "idx": 2,
		"title": "第 3 关 · 霜桥栈道（茶歇）",
		"sub": "霜桥断口休整 · 破龛回春 +30 血并补满道具 · 或护龛抵达出口得「守驿」印",
		"half_width": 576.0, "ceiling_y": -360.0, "spawn_x": -460.0, "lock_x": 9999.0, "exit_x": 516.0,
		"has_gap": true, "gap_start": -84.0, "gap_end": 84.0,
		"platforms": [
			{"x": 310.0, "y": l1, "width": 190.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.TEA_SHRINE, "x": -270.0, "y": fy},
			{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 175.0, "y": fy},
		],
		"waves": [],
		"tint": Color(0.82, 0.92, 1.08), "bamboo": true, "torii": true,
		"seal": {"id": &"c2_seal_causeway_shrine", "title": "守驿", "desc": "不击碎茶龛并抵达霜桥出口", "kind": &"keep_shrine", "target": 1},
	}))

	# 第 4 关 (idx 3): 烽火高台 — 3-tier tower (L1 + L2, twin Bamboo Springs), 2 waves with point_only arrow rain.
	rooms.append(_make_room({
		"id": &"c2_s04_watchtower_steps", "idx": 3,
		"title": "第 4 关 · 烽火高台",
		"sub": "三层烽台与双翠竹跳垫 · 掌矢弓手点名落矢 · 滞空终结可得「踏霜」印",
		"half_width": 768.0, "ceiling_y": -520.0, "spawn_x": -640.0, "lock_x": -540.0, "exit_x": 708.0,
		"platforms": [
			{"x": -400.0, "y": l1, "width": 190.0, "tier": 1},
			{"x": 400.0, "y": l1, "width": 190.0, "tier": 1},
			{"x": 0.0, "y": l2, "width": 240.0, "tier": 2},
		],
		"props": [
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": -80.0, "y": fy},
			{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 240.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -560.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 560.0, "y": fy},
		],
		"waves": [
			{
				"banner": "霜烬古驿 · 第 4 关 1/2 波", "sub": "烽台空袭 · 双妖鸦与 L2 掌矢弓手点名落矢",
				"color": Color(0.74, 0.84, 1.0),
				"enemies": [
					_mob(T, -190.0, fy - 205.0), _mob(T, 220.0, fy - 205.0), _mob(B, 0.0, l2, CALLER), _mob(G, 180.0, fy),
				],
				"arrow_rain": {"mode": &"point_only", "first_delay": 75, "interval": 240, "point_offsets": [0.0]},
			},
			{
				"banner": "霜烬古驿 · 第 4 关 2/2 波", "sub": "影武携妖鸦与掌矢压阵 · 借跳垫滞空终结破局",
				"color": Color(0.88, 0.66, 1.0),
				"enemies": [
					_mob(R, 200.0, fy, BOUNTY), _mob(T, -210.0, fy - 205.0), _mob(B, 400.0, l1, CALLER), _mob(G, -260.0, fy),
				],
				"arrow_rain": {"mode": &"point_only", "first_delay": 60, "interval": 225, "point_offsets": [0.0]},
			},
		],
		"tint": Color(0.84, 0.88, 1.06), "eaves": true,
		"seal": {"id": &"c2_seal_tower_air", "title": "踏霜", "desc": "在滞空状态以空中攻击终结至少 1 名敌人", "kind": &"air_finisher", "target": 1},
	}))

	# 第 5 关 (idx 4): 霜烬驿守殿（终战骨架） — 2 waves (vanguard elites + skeleton boss Warden).
	rooms.append(_make_room({
		"id": &"c2_s05_post_citadel", "idx": 4,
		"title": "第 5 关 · 霜烬驿守殿（终战骨架）",
		"sub": "霜烬古驿试锋终战 · 击败前锋亲卫与驿守试锋首领 · 引首领入火破韧可得「焚驿」印",
		"half_width": 896.0, "ceiling_y": -380.0, "spawn_x": -760.0, "lock_x": -650.0, "exit_x": 836.0,
		"platforms": [
			{"x": -470.0, "y": l1, "width": 200.0, "tier": 1},
			{"x": 470.0, "y": l1, "width": 200.0, "tier": 1},
		],
		"props": [
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -230.0, "y": fy},
			{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 230.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -590.0, "y": fy},
			{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 590.0, "y": fy},
		],
		"waves": [
			{
				"banner": "霜烬驿守殿 · 前锋亲卫 1/2", "sub": "影武、重甲与高台弓手守门 · 整备火油迎战驿守试锋",
				"color": Color(0.76, 0.86, 1.0),
				"enemies": [
					_mob(H, -240.0, fy), _mob(R, 280.0, fy, BOUNTY), _mob(B, 470.0, l1), _mob(G, -470.0, l1),
				],
			},
			{"boss": ChapterBoss.Kind.WARDEN},
		],
		"tint": Color(0.80, 0.88, 1.04), "eaves": true, "torii": true, "final_boss": true,
		"seal": {"id": &"c2_seal_citadel_fire", "title": "焚驿", "desc": "以场景火油使驿守试锋首领破韧至少 1 次", "kind": &"fire_break_boss", "target": 1},
	}))

	return rooms
