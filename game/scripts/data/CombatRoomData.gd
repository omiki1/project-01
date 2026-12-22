class_name CombatRoomData
extends Resource

## Data-driven room specification for Chapter 1 《月湖残亭》 linear lock-in campaign.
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


static func build_chapter1_rooms() -> Array[CombatRoomData]:
	var rooms: Array[CombatRoomData] = []
	var fy := ArenaGridOverlay.FLOOR_Y
	var l1 := ArenaGridOverlay.PLATFORM_Y
	var l2 := fy - 264.0

	# R0: 月湖残桥 (Opening Vista - 14m, zero enemies, Shoji dash tutorial + distant landmark)
	var r0 := CombatRoomData.new()
	r0.room_id = &"r0_bridge_vista"
	r0.room_title = "序 · 月湖残桥"
	r0.room_subtitle = "轻斩或瞬步破开障子门，向右步入残亭"
	r0.room_index = 0
	r0.half_width = 448.0
	r0.ceiling_y = -340.0
	r0.player_spawn_x = -330.0
	r0.lock_trigger_x = 9999.0
	r0.exit_x = 392.0
	r0.platforms = [{"x": -20.0, "y": l1, "width": 210.0, "tier": 1}]
	r0.props = [{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 190.0, "y": fy}]
	r0.waves = []
	r0.biome_tint = Color(0.95, 0.98, 1.04)
	r0.has_torii_landmark = true
	rooms.append(r0)

	# R1: 临湖演武庭 (Ki: 24m, dual L1 + 2 lanterns, 2 waves introducing launch & pillar-break)
	var r1 := CombatRoomData.new()
	r1.room_id = &"r1_courtyard"
	r1.room_title = "壹 · 临湖演武庭"
	r1.room_subtitle = "挑空追击 · 借灯笼柱与红闪破招极速破韧"
	r1.room_index = 1
	r1.half_width = 768.0
	r1.ceiling_y = -340.0
	r1.player_spawn_x = -640.0
	r1.lock_trigger_x = -540.0
	r1.exit_x = 708.0
	r1.platforms = [
		{"x": -340.0, "y": l1, "width": 210.0, "tier": 1},
		{"x": 340.0, "y": l1, "width": 210.0, "tier": 1},
	]
	r1.props = [
		{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -495.0, "y": fy},
		{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 495.0, "y": fy},
	]
	r1.waves = [
		{
			"banner": "临湖演武庭 · 第 1/2 波",
			"sub": "双轻兵压境 · 尝试挑空连段与高台防空拦截",
			"color": Color(0.45, 0.90, 1.0),
			"enemies": [
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 140.0, "y": fy},
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 340.0, "y": l1},
			],
		},
		{
			"banner": "临湖演武庭 · 第 2/2 波",
			"sub": "重甲携轻兵进场 · 将重甲击向右侧灯笼柱可触发 +28 破韧",
			"color": Color(1.0, 0.78, 0.32),
			"enemies": [
				{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 390.0, "y": fy},
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -220.0, "y": fy},
			],
		},
	]
	r1.biome_tint = Color.WHITE
	rooms.append(r1)

	# R2: 竹影回廊院 (Sho: 28m, bamboo mid-parallax + bow archer + shoji cover + dual oil braziers)
	var r2 := CombatRoomData.new()
	r2.room_id = &"r2_bamboo_court"
	r2.room_title = "贰 · 竹影回廊院"
	r2.room_subtitle = "障子门挡箭 · 击碎火油铜盆锁死重甲韧性回充"
	r2.room_index = 2
	r2.half_width = 896.0
	r2.ceiling_y = -360.0
	r2.player_spawn_x = -760.0
	r2.lock_trigger_x = -650.0
	r2.exit_x = 836.0
	r2.platforms = [
		{"x": -460.0, "y": l1, "width": 210.0, "tier": 1},
		{"x": 480.0, "y": l1, "width": 220.0, "tier": 1},
	]
	r2.props = [
		{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": -540.0, "y": fy},
		{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": -220.0, "y": fy},
		{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 240.0, "y": fy},
		{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 580.0, "y": fy},
	]
	r2.waves = [
		{
			"banner": "竹影回廊院 · 第 1/3 波",
			"sub": "高台弓足轻锁瞄 · 借障子门挡箭或瞬步极限闪避箭矢反杀",
			"color": Color(0.55, 0.94, 0.72),
			"enemies": [
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 80.0, "y": fy},
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 290.0, "y": fy},
				{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 480.0, "y": l1},
			],
		},
		{
			"banner": "竹影回廊院 · 第 2/3 波",
			"sub": "重甲步步紧逼 · 打碎火油铜盆铺设 3.5s 灼烧带持续削韧",
			"color": Color(1.0, 0.62, 0.24),
			"enemies": [
				{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 180.0, "y": fy},
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": -340.0, "y": fy},
				{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": -460.0, "y": l1},
			],
		},
	]
	r2.waves.append({"boss": ChapterBoss.Kind.WARDEN})
	r2.biome_tint = Color(0.90, 1.02, 0.98)
	r2.has_bamboo_mid = true
	r2.has_fg_eaves = true
	rooms.append(r2)

	# C1: 断桥竹廊 (Decompression Corridor: 18m, tea shrine heal +30 + 2.5m broken bridge + distant torii)
	var c1 := CombatRoomData.new()
	c1.room_id = &"c1_broken_bridge"
	c1.room_title = "歇 · 断桥竹廊"
	c1.room_subtitle = "击碎青玉茶龛回复生命 +30 · 跃过断桥遥望绯月高阁"
	c1.room_index = 3
	c1.half_width = 576.0
	c1.ceiling_y = -360.0
	c1.player_spawn_x = -460.0
	c1.lock_trigger_x = 9999.0
	c1.exit_x = 516.0
	c1.has_bridge_gap = true
	c1.gap_start_x = -80.0
	c1.gap_end_x = 80.0
	c1.platforms = [{"x": 320.0, "y": l1, "width": 190.0, "tier": 1}]
	c1.props = [
		{"kind": BreakableProp.PropKind.TEA_SHRINE, "x": -270.0, "y": fy},
		{"kind": BreakableProp.PropKind.SHOJI_SCREEN, "x": 165.0, "y": fy},
	]
	c1.waves = []
	c1.biome_tint = Color(0.86, 0.95, 1.06)
	c1.has_bamboo_mid = true
	c1.has_torii_landmark = true
	rooms.append(c1)

	# R3: 垂檐登塔亭 (Ten: 22m x 10.5m, 3-tier verticality L0/L1/L2 + bamboo spring + SkyTengu & ShadowRonin)
	var r3 := CombatRoomData.new()
	r3.room_id = &"r3_vertical_tower"
	r3.room_title = "叁 · 垂檐登塔亭"
	r3.room_subtitle = "踩翠竹跳垫直冲 L2 吊梁 · 瞬闪拦截空战妖鸦与影武精英"
	r3.room_index = 4
	r3.half_width = 704.0
	r3.ceiling_y = -520.0
	r3.player_spawn_x = -580.0
	r3.lock_trigger_x = -490.0
	r3.exit_x = 644.0
	r3.platforms = [
		{"x": -390.0, "y": l1, "width": 200.0, "tier": 1},
		{"x": 390.0, "y": l1, "width": 200.0, "tier": 1},
		{"x": 0.0, "y": l2, "width": 260.0, "tier": 2},
	]
	r3.props = [
		{"kind": BreakableProp.PropKind.BAMBOO_SPRING, "x": 0.0, "y": fy},
		{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -545.0, "y": fy},
		{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 545.0, "y": fy},
	]
	r3.waves = [
		{
			"banner": "垂檐登塔亭 · 第 1/3 波",
			"sub": "双空战妖鸦盘旋俯冲 · 空中瞬闪追击或风路踩头瞬破韧坠落",
			"color": Color(0.84, 0.72, 1.0),
			"enemies": [
				{"kind": EnemyController.Archetype.SKY_TENGU, "x": -180.0, "y": fy - 200.0},
				{"kind": EnemyController.Archetype.SKY_TENGU, "x": 220.0, "y": fy - 210.0},
				{"kind": EnemyController.Archetype.STRIKER_GRUNT, "x": 300.0, "y": fy},
			],
		},
		{
			"banner": "垂檐登塔亭 · 第 2/3 波",
			"sub": "影武精英坐镇中路 · 借翠竹跳垫先斩 L2 弓手再破影步反击",
			"color": Color(1.0, 0.56, 0.74),
			"enemies": [
				{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 160.0, "y": fy},
				{"kind": EnemyController.Archetype.BOW_ASHIGARU, "x": 0.0, "y": l2},
				{"kind": EnemyController.Archetype.SKY_TENGU, "x": 360.0, "y": fy - 200.0},
			],
		},
	]
	r3.waves.append({"boss": ChapterBoss.Kind.KITE})
	r3.biome_tint = Color(0.92, 0.90, 1.06)
	r3.has_fg_eaves = true
	rooms.append(r3)

	# R4: 绯月剑圣殿 (Ketsu: 26m Boss Arena climax + crimson moon tint + SwordReturn finisher)
	var r4 := CombatRoomData.new()
	r4.room_id = &"r4_crimson_shrine"
	r4.room_title = "终 · 绯月剑圣殿"
	r4.room_subtitle = "月湖残亭终战 · 破韧、打康、一闪全技艺考核"
	r4.room_index = 5
	r4.half_width = 832.0
	r4.ceiling_y = -400.0
	r4.player_spawn_x = -690.0
	r4.lock_trigger_x = -580.0
	r4.exit_x = 772.0
	r4.platforms = [
		{"x": -480.0, "y": l1, "width": 200.0, "tier": 1},
		{"x": 480.0, "y": l1, "width": 200.0, "tier": 1},
	]
	r4.props = [
		{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": -610.0, "y": fy},
		{"kind": BreakableProp.PropKind.LANTERN_PILLAR, "x": 610.0, "y": fy},
		{"kind": BreakableProp.PropKind.OIL_BRAZIER, "x": 0.0, "y": fy},
	]
	r4.waves = [
		{
			"banner": "绯月剑圣殿 · 亲卫破阵",
			"sub": "影武先锋携重甲与妖鸦合围 · 巧用中央火油盆与双柱破韧",
			"color": Color(1.0, 0.64, 0.54),
			"enemies": [
				{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 220.0, "y": fy},
				{"kind": EnemyController.Archetype.ARMORED_GUARD, "x": 420.0, "y": fy},
				{"kind": EnemyController.Archetype.SKY_TENGU, "x": 120.0, "y": fy - 205.0},
			],
		},
		{
			"banner": "绯月剑圣殿 · 双影护法",
			"sub": "击败双影，迎战浪人剑圣",
			"color": Color(1.0, 0.54, 0.68),
			"enemies": [
				{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": -260.0, "y": fy},
				{"kind": EnemyController.Archetype.SHADOW_RONIN, "x": 320.0, "y": fy},
			],
		},
	]
	r4.waves.append({"boss": ChapterBoss.Kind.SWORDMASTER})
	r4.biome_tint = Color(1.08, 0.88, 0.94)
	r4.has_fg_eaves = true
	r4.has_torii_landmark = true
	r4.is_boss_room = true
	rooms.append(r4)

	return rooms
