class_name TrialLibrary
extends RefCounted

## Data-driven 「临帖」 trial registry: six curated single-room remixes built from polished
## Chapter 1 rooms. Trials are cosmetic/score challenges; no permanent stat rewards exist.

const TRIAL_ORDER: Array[StringName] = [
	&"trial_arrow_rain", &"trial_ember_brazier", &"trial_twin_shadow", &"trial_step_cloud", &"trial_residual_heart", &"trial_wuchang",
]

const TRIALS: Dictionary = {
	&"trial_arrow_rain": {
		"id": &"trial_arrow_rain", "index": 0, "title": "矢雨帖", "full_title": "临帖 · 矢雨帖",
		"base_label": "第 13 关 · 箭雨高廊", "base_room_index": 12,
		"accent": Color("ffb05c"), "tag": "落矢反打",
		"summary": "掌矢虽陨，箭雨不息。墨圈点名可弹返反打，朱红箭道只能离位。",
		"rules": [
			"落矢阵常驻：每 4 秒一轮，交替降下两枚点名落矢（各可弹返）与一条封路箭道。",
			"两波守军：普通弓手 + 金铃重甲 + 轻兵；双重甲 + 普通弓手。",
			"钉死掌矢不再中断场地箭雨；中立火油盆双方皆伤。",
		],
		"build_label": "自由构筑 · 全招式与四必杀开放", "preset": &"",
		"gallery_key": "trial_arrow_rain",
		"insight_desc": "弹返点名落矢并命中敌人至少 3 次",
	},
	&"trial_ember_brazier": {
		"id": &"trial_ember_brazier", "index": 1, "title": "业火帖", "full_title": "临帖 · 业火帖",
		"base_label": "第 4 关 · 焚油回廊", "base_room_index": 3,
		"accent": Color("ff8b4a"), "tag": "引火破韧",
		"summary": "只余两座火油盆，烧得到重甲，也烧得到你。以崩山破甲流引火控场，零自伤通关。",
		"rules": [
			"火油为中立伤害：敌我每 0.5 秒同时结算；火盆打碎后本局不再恢复。",
			"两波重甲阵：重甲×2 + 轻兵×2；重甲×2 + 金铃重甲×1。",
			"固定流派「崩山破甲流」：J·J·K 裂地重劈与蓄力居合是削韧主力。",
		],
		"build_label": "崩山破甲流 · 预设招式/炽焰砥刀油/铁岳必杀", "preset": &"preset_mountain_breaker",
		"gallery_key": "trial_ember_brazier",
		"insight_desc": "以场景火油令重甲破韧 ≥2 次，且全程未受火油伤害",
	},
	&"trial_twin_shadow": {
		"id": &"trial_twin_shadow", "index": 2, "title": "双影帖", "full_title": "临帖 · 双影帖",
		"base_label": "第 12 关 · 双影竹径", "base_room_index": 11,
		"accent": Color("ff7ca8"), "tag": "精英读招",
		"summary": "清除轻兵与杂火，只余双影。以疾风影闪流贴身读红闪，不用道具回复、第二段无伤。",
		"rules": [
			"第一段单影武独场；第二段普通影武 + 金铃影武，皆为纯精英对决。",
			"两盏灯笼柱仍在两侧，可借撞柱震荡缩短压迫。",
			"固定流派「疾风影闪流」：四段轻击、乱舞与瞬步穿影连携。",
		],
		"build_label": "疾风影闪流 · 预设招式/疾风香/绯月必杀", "preset": &"preset_shadow_flurry",
		"gallery_key": "trial_twin_shadow",
		"insight_desc": "全程不使用道具，且第二段对决不受伤并通关",
	},
	&"trial_step_cloud": {
		"id": &"trial_step_cloud", "index": 3, "title": "踏云帖", "full_title": "临帖 · 踏云帖",
		"base_label": "第 9 关 · 垂檐飞阁", "base_room_index": 8,
		"accent": Color("7fdcff"), "tag": "滞空终结",
		"summary": "三层错檐与双竹跳垫，以凌空绝杀流踏云不落。先夺高台弓手，再让妖鸦与影武一同入风。",
		"rules": [
			"第一段：妖鸦×2 + L2 高台弓手 + 轻兵×1；第二段：妖鸦×2 + 影武×1。",
			"保留错位三层、双翠竹跳垫；中央火油盆为中立伤害，别在它上面贪刀。",
			"固定流派「凌空绝杀流」：直挑升龙、空旋风车与空中十字斩。",
		],
		"build_label": "凌空绝杀流 · 预设招式/破甲雷火符/归羽必杀", "preset": &"preset_sky_tempest",
		"gallery_key": "trial_step_cloud",
		"insight_desc": "以空中攻击终结敌人至少 4 次",
	},
	&"trial_residual_heart": {
		"id": &"trial_residual_heart", "index": 4, "title": "残心帖", "full_title": "临帖 · 残心帖",
		"base_label": "第 14 关 · 残亭前殿", "base_room_index": 13,
		"accent": Color("ffe07e"), "tag": "综合终试",
		"summary": "矢火、登檐、残影三段轮压，同时落矢阵常驻轮换。自由构筑，唯留心不乱。",
		"rules": [
			"三段守军依次为：掌矢 + 重甲 + 双轻兵；影武 + 双妖鸦 + L2 弓手；影武 + 金铃影武 + 重甲。",
			"全程常驻箭雨阵：点名落矢与封路箭道交替，段间不解除。",
			"中立火油与跳垫均保留；自由构筑全招式与四必杀开放。",
		],
		"build_label": "自由构筑 · 全招式与四必杀开放", "preset": &"",
		"gallery_key": "trial_residual_heart",
		"insight_desc": "通关且全程受击不超过 1 次",
	},
	&"trial_wuchang": {
		"id": &"trial_wuchang", "index": 5, "title": "无常帖", "full_title": "临帖 · 无常帖",
		"base_label": "第 14 关 · 残亭前殿", "base_room_index": 13,
		"accent": Color("c9b8ff"), "tag": "无常轮压",
		"summary": "矢火、登檐、双影三段轮压，箭雨终夜不休。全程禁用道具回复，受击不超过两次，方得悟印。",
		"rules": [
			"三段守军依次为：掌矢坐镇 + 重甲 + 轻兵；双妖鸦 + L2 高台弓手；双影武 + 重甲。箭雨阵三段常驻、间隔更密。",
			"悟印条件：全程不使用道具，且受击不超过 2 次；用道具回复只断悟印，不硬性封禁。",
			"中立火油与跳垫均保留；自由构筑全招式与四必杀开放。",
		],
		"build_label": "自由构筑 · 全招式与四必杀开放", "preset": &"",
		"gallery_key": "trial_wuchang",
		"insight_desc": "全程不使用道具，且受击不超过 2 次",
	},
}


static func get_trial(trial_id: StringName) -> Dictionary:
	return TRIALS.get(trial_id, {}) as Dictionary


static func index_of(trial_id: StringName) -> int:
	return TRIAL_ORDER.find(trial_id)


static func trial_id_at(index: int) -> StringName:
	if index < 0 or index >= TRIAL_ORDER.size():
		return &""
	return TRIAL_ORDER[index]


static func seal_label(seal_key: StringName) -> String:
	return String(ChallengeLedger.TRIAL_SEAL_LABELS.get(seal_key, "印"))


static func _mob(kind: int, x: float, y: float, extra: Dictionary = {}) -> Dictionary:
	var d := {"kind": kind, "x": x, "y": y}
	for k: Variant in extra.keys():
		d[k] = extra[k]
	return d


static func build_trial_room(trial_id: StringName) -> CombatRoomData:
	var def := get_trial(trial_id)
	if def.is_empty():
		return null
	var base_rooms := CombatRoomData.build_chapter1_rooms()
	var r: CombatRoomData = base_rooms[int(def.get("base_room_index", 0))]
	var fy := ArenaGridOverlay.FLOOR_Y
	var l1 := ArenaGridOverlay.PLATFORM_Y
	var l2 := fy - 264.0
	var G := EnemyController.Archetype.STRIKER_GRUNT
	var H := EnemyController.Archetype.ARMORED_GUARD
	var R := EnemyController.Archetype.SHADOW_RONIN
	var T := EnemyController.Archetype.SKY_TENGU
	var B := EnemyController.Archetype.BOW_ASHIGARU
	var BOUNTY := {"bounty": true}
	var waves: Array = []
	match trial_id:
		&"trial_arrow_rain":
			waves = [
				{
					"banner": "矢雨帖 · 第 1/2 波", "sub": "箭雨不因掌矢陨落而停 · 墨圈可弹、朱红箭道只躲",
					"color": Color(1.0, 0.68, 0.42),
					"enemies": [_mob(B, 478.0, l1), _mob(H, 250.0, fy, BOUNTY), _mob(G, -150.0, fy)],
					"continuous_arrow_rain": true,
					"arrow_rain": {"mode": &"mixed", "first_delay": 60, "interval": 240, "point_offsets": [-56.0, 56.0], "lanes": [-310.0, 0.0, 310.0]},
				},
				{
					"banner": "矢雨帖 · 第 2/2 波", "sub": "双重甲推进 · 弹返落矢反砸可快速破韧",
					"color": Color(1.0, 0.52, 0.34),
					"enemies": [_mob(B, 478.0, l1), _mob(H, -260.0, fy), _mob(H, 260.0, fy)],
					"continuous_arrow_rain": true,
					"arrow_rain": {"mode": &"mixed", "first_delay": 60, "interval": 210, "point_offsets": [-56.0, 56.0], "lanes": [-320.0, 0.0, 320.0]},
				},
			]
		&"trial_ember_brazier":
			waves = [
				{
					"banner": "业火帖 · 第 1/2 波", "sub": "击盆铺火引重甲入局 · 自己别踏进橙色火带",
					"color": Color(1.0, 0.62, 0.30),
					"enemies": [_mob(H, -300.0, fy), _mob(H, 270.0, fy), _mob(G, -80.0, fy), _mob(G, 110.0, fy)],
				},
				{
					"banner": "业火帖 · 第 2/2 波", "sub": "三重甲压阵 · 两座火盆不复原，每一次引火都要算准",
					"color": Color(1.0, 0.48, 0.22),
					"enemies": [_mob(H, -310.0, fy), _mob(H, 300.0, fy), _mob(H, 420.0, fy, BOUNTY)],
				},
			]
		&"trial_twin_shadow":
			waves = [
				{
					"banner": "双影帖 · 第 1/2 波", "sub": "单影独场 · 读清红闪，把道具留到后面",
					"color": Color(1.0, 0.54, 0.68),
					"enemies": [_mob(R, 230.0, fy)],
				},
				{
					"banner": "双影帖 · 第 2/2 波", "sub": "双影夹击 · 不用道具回复，且本段无伤方得「悟」印",
					"color": Color(1.0, 0.34, 0.54),
					"enemies": [_mob(R, -220.0, fy), _mob(R, 280.0, fy, BOUNTY)],
				},
			]
		&"trial_step_cloud":
			waves = [
				{
					"banner": "踏云帖 · 第 1/2 波", "sub": "先夺 L2 高台弓手 · 双妖鸦环绕，借双跳垫升空",
					"color": Color(0.70, 0.80, 1.0),
					"enemies": [_mob(T, -180.0, fy - 205.0), _mob(T, 290.0, fy - 210.0), _mob(B, 10.0, l2), _mob(G, -300.0, fy)],
				},
				{
					"banner": "踏云帖 · 第 2/2 波", "sub": "双妖鸦配影武 · 用空中攻击终结，叠满踏云之印",
					"color": Color(0.80, 0.68, 1.0),
					"enemies": [_mob(T, -240.0, fy - 205.0), _mob(T, 300.0, fy - 210.0), _mob(R, 180.0, fy)],
				},
			]
		&"trial_residual_heart":
			var rain_mixed := {"mode": &"mixed", "first_delay": 90, "interval": 240, "point_offsets": [-56.0, 56.0], "lanes": [-310.0, 0.0, 310.0]}
			waves = [
				{
					"banner": "残心帖 · 第一段 矢火", "sub": "箭雨阵常驻 · 中立火油与落矢同时在场，先读位置再出手",
					"color": Color(1.0, 0.62, 0.36),
					"enemies": [_mob(B, 418.0, l1, {"role": &"arrow_caller"}), _mob(H, 220.0, fy), _mob(G, -300.0, fy), _mob(G, 30.0, fy)],
					"continuous_arrow_rain": true,
					"arrow_rain": rain_mixed.duplicate(true),
				},
				{
					"banner": "残心帖 · 第二段 登檐", "sub": "影武牵制 · 双妖鸦与 L2 弓手封锁上空 · 落矢阵照旧运转",
					"color": Color(0.82, 0.68, 1.0),
					"enemies": [_mob(R, 180.0, fy), _mob(T, -200.0, fy - 200.0), _mob(T, 280.0, fy - 210.0), _mob(B, 0.0, l2)],
					"continuous_arrow_rain": true,
					"arrow_rain": {"mode": &"mixed", "first_delay": 60, "interval": 240, "point_offsets": [-56.0, 56.0], "lanes": [-320.0, 0.0, 320.0]},
				},
				{
					"banner": "残心帖 · 第三段 残影", "sub": "双影武夹重甲 · 矢雨仍不休；受击不超过一次方得「悟」印",
					"color": Color(1.0, 0.48, 0.58),
					"enemies": [_mob(R, -240.0, fy), _mob(R, 260.0, fy, BOUNTY), _mob(H, 40.0, fy)],
					"continuous_arrow_rain": true,
					"arrow_rain": {"mode": &"mixed", "first_delay": 60, "interval": 240, "point_offsets": [-56.0, 56.0], "lanes": [-320.0, 0.0, 320.0]},
				},
			]
		&"trial_wuchang":
			var rain_dense := {"mode": &"mixed", "first_delay": 60, "interval": 210, "point_offsets": [-56.0, 56.0], "lanes": [-320.0, 0.0, 320.0]}
			waves = [
				{
					"banner": "无常帖 · 第一段 矢火", "sub": "箭雨常驻不休 · 墨圈可弹返，朱红箭道只能离位",
					"color": Color(0.82, 0.72, 1.0),
					"enemies": [_mob(B, 418.0, l1, {"role": &"arrow_caller"}), _mob(H, 220.0, fy), _mob(G, -300.0, fy)],
					"continuous_arrow_rain": true,
					"arrow_rain": rain_dense.duplicate(true),
				},
				{
					"banner": "无常帖 · 第二段 登檐", "sub": "双妖鸦环空 · L2 弓手封檐，落矢阵照旧运转",
					"color": Color(0.68, 0.78, 1.0),
					"enemies": [_mob(T, -200.0, fy - 200.0), _mob(T, 280.0, fy - 210.0), _mob(B, 0.0, l2)],
					"continuous_arrow_rain": true,
					"arrow_rain": rain_dense.duplicate(true),
				},
				{
					"banner": "无常帖 · 第三段 双影", "sub": "双影合重甲 · 未用道具且受击不超过 2 次方得「悟」印",
					"color": Color(0.88, 0.62, 0.96),
					"enemies": [_mob(R, -240.0, fy), _mob(R, 260.0, fy, BOUNTY), _mob(H, 40.0, fy)],
					"continuous_arrow_rain": true,
					"arrow_rain": rain_dense.duplicate(true),
				},
			]
	r.waves.assign(waves)
	r.room_title = String(def.get("full_title", ""))
	r.room_subtitle = String(def.get("summary", ""))
	r.seal_id = &""
	r.seal_title = ""
	r.seal_desc = ""
	r.seal_kind = &""
	r.seal_target = 1
	r.is_boss_room = false
	return r


static func check_insight(trial_id: StringName, arena: CombatArena) -> bool:
	if arena == null:
		return false
	match trial_id:
		&"trial_arrow_rain":
			return arena.get_seal_stat(&"deflect_fall") >= 3
		&"trial_ember_brazier":
			return arena.get_seal_stat(&"fire_break") >= 2 and arena.get_room_neutral_fire_ticks() == 0
		&"trial_twin_shadow":
			return arena.get_room_items_used() == 0 and arena.get_seal_stat(&"twin_perfect") >= 1
		&"trial_step_cloud":
			return arena.get_seal_stat(&"air_finisher") >= 4
		&"trial_residual_heart":
			return arena.get_room_damage_events() <= 1
		&"trial_wuchang":
			return arena.get_room_items_used() == 0 and arena.get_room_damage_events() <= 2
	return false
