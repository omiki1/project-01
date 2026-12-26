class_name ArenaMapLibrary
extends RefCounted

## Registry and persisted selection for selectable battlefield environments.
## Maps are atmosphere/layout presentation only: combat timing, hitboxes, waves,
## rewards and progression remain untouched. Default map preserves the original
## moonlit arena and Chapter 1 art pipeline byte-for-byte.

const DEFAULT_MAP_ID: StringName = &"moonlake"
const CONFIG_PATH := "user://battlefield_map.cfg"
const CONFIG_SECTION := "battlefield"
const CONFIG_KEY := "selected_map"
const SaveFileHelper := preload("res://scripts/core/SaveFile.gd")
const FAIR_NOTE := "仅改变战场风貌与天候动态；招式判定、敌人数值、掉落与结算规则保持公平一致。"

const MAP_ORDER: Array[StringName] = [&"moonlake", &"mistveil", &"emberfall", &"stormspire"]

const MAPS: Dictionary = {
	&"moonlake": {
		"id": &"moonlake", "index": 0, "title": "月湖残亭", "subtitle": "月夜水墨 · 原版演武场",
		"tag": "默认舆图", "accent": Color("e8bf79"), "weather_mode": 0, "is_custom": false,
		"preview": "res://assets/maps/moonlake/preview.png",
		"desc": "月照寒湖、五重塔影与朱漆残亭相映，枫叶、灯焰和湖上薄雾在月色里缓缓流动。保留首章十五关、三圣连战与全部演武模式的原版意境。",
		"features": ["湖面实时水波与五层远山雾带", "飘枫、灯焰摇曳与香火微尘", "默认选用，视觉与原版战场逐帧一致"],
		"source": "项目原有月湖水墨演武场素材 · 作为初始舆图完整保留",
	},
	&"mistveil": {
		"id": &"mistveil", "index": 1, "title": "雾涧竹影", "subtitle": "青黛水墨 · 灵萤流雾",
		"tag": "新舆图 · 竹雾", "accent": Color("82ded5"), "weather_mode": 1, "is_custom": true,
		"preview": "res://assets/maps/mistveil/preview.png",
		"desc": "取明代夏昶《Bamboo-Covered Stream in Spring Rain》墨竹长卷，重调为冷青夜幕。月轮透竹而下，流雾在林间游弋，清露与灵萤沿涧飘游。",
		"features": ["月轮透竹，涧底流雾逐层起伏", "灵萤、清露与轻雾随风飘散", "青玉湿润木台与冷光雾檐"],
		"source": "网络公有领域素材：夏昶《Bamboo-Covered Stream in Spring Rain》（AIC 68041）· 调色重绘",
	},
	&"emberfall": {
		"id": &"emberfall", "index": 2, "title": "绯枫古社", "subtitle": "赤金余烬 · 暮夜枫火",
		"tag": "新舆图 · 枫火", "accent": Color("ff9757"), "weather_mode": 2, "is_custom": true,
		"preview": "res://assets/maps/emberfall/preview.png",
		"desc": "取土佐光起《Autumn Maples with Poem Slips》枫树屏风，重铸为暮夜古社。朱漆鸟居峙于烬日之下，枫叶、短册符带与升腾火星在赤金火息里明灭。",
		"features": ["烬日悬枫，余烬与灰雪自地面升腾", "热浪扭曲与炉心火光同步明灭", "绯红枫叶、符纸飘舞与古社灯火"],
		"source": "网络公有领域素材：土佐光起《Autumn Maples with Poem Slips》（AIC 127644）· 调色、重绘与场景合成",
	},
	&"stormspire": {
		"id": &"stormspire", "index": 3, "title": "雷雨塔顶", "subtitle": "苍雷骤雨 · 孤塔绝顶",
		"tag": "新舆图 · 雷雨", "accent": Color("83ceff"), "weather_mode": 3, "is_custom": true,
		"preview": "res://assets/maps/stormspire/preview.png",
		"desc": "以透纳《Valley of Aosta: Snowstorm, Avalanche, and Thunderstorm》的暴风云层为天幕，叠合 SethByrd 的日式塔楼剪影，铸成终日雷雨的高阁绝顶。",
		"features": ["分叉闪电与天幕闪白，雷暴节拍实时推进", "斜雨如幕、落地水花与积水涟漪", "翻涌雨云、塔窗暖灯与冷雾雨幕"],
		"source": "公有领域：透纳《Valley of Aosta》（AIC 109938）；CC0：SethByrd《Starry Night Background》",
	},
}

static var selected_id: StringName = DEFAULT_MAP_ID
static var _loaded: bool = false
static var _persistence_enabled: bool = true
static var _test_isolated: bool = false


## Mirrors the headless guards in ProgressionManager/SettingsManager: plain
## headless runs never read or write the real user://battlefield_map.cfg. A
## test that called reset_for_tests() and then explicitly re-enables
## _persistence_enabled opts back in (same pattern as ChallengeLedger).
static func _files_enabled() -> bool:
	if not _persistence_enabled:
		return false
	if DisplayServer.get_name() == "headless" and not _test_isolated:
		return false
	return true


static func ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	selected_id = DEFAULT_MAP_ID
	if not _files_enabled():
		return
	var cfg := ConfigFile.new()
	if cfg.load(CONFIG_PATH) != OK:
		if FileAccess.file_exists(CONFIG_PATH):
			push_warning("ArenaMapLibrary: unreadable config %s; starting with default map" % CONFIG_PATH)
			SaveFileHelper.isolate_corrupt(CONFIG_PATH)
		return
	var saved := StringName(String(cfg.get_value(CONFIG_SECTION, CONFIG_KEY, String(DEFAULT_MAP_ID))))
	if MAPS.has(saved):
		selected_id = saved


static func get_map(map_id: StringName) -> Dictionary:
	return MAPS.get(map_id, MAPS[DEFAULT_MAP_ID]) as Dictionary


static func get_selected_id() -> StringName:
	ensure_loaded()
	return selected_id


static func get_selected_map() -> Dictionary:
	return get_map(get_selected_id())


static func is_valid_map(map_id: StringName) -> bool:
	return MAPS.has(map_id)


static func uses_custom_backdrop(map_id: StringName = &"") -> bool:
	ensure_loaded()
	var resolved := selected_id if map_id == &"" else map_id
	return bool((MAPS.get(resolved, MAPS[DEFAULT_MAP_ID]) as Dictionary).get("is_custom", false))


static func map_index(map_id: StringName) -> int:
	var def := get_map(map_id)
	return int(def.get("index", 0))


static func select_map(map_id: StringName) -> bool:
	ensure_loaded()
	if not MAPS.has(map_id):
		return false
	if selected_id == map_id:
		return true
	selected_id = map_id
	_save_selection()
	return true


static func _save_selection() -> void:
	if not _files_enabled():
		return
	var cfg := ConfigFile.new()
	cfg.set_value(CONFIG_SECTION, CONFIG_KEY, String(selected_id))
	var tmp_path := CONFIG_PATH + ".tmp"
	var save_err := cfg.save(tmp_path)
	if save_err != OK:
		push_warning("ArenaMapLibrary: failed to write %s (%s)" % [tmp_path, error_string(save_err)])
		return
	var err := SaveFileHelper.replace_file(tmp_path, CONFIG_PATH)
	if err != OK:
		push_warning("ArenaMapLibrary: failed to save %s (%s)" % [CONFIG_PATH, error_string(err)])


static func cycle_map(delta: int) -> StringName:
	ensure_loaded()
	var idx := MAP_ORDER.find(selected_id)
	if idx < 0:
		idx = 0
	var next_id: StringName = MAP_ORDER[posmod(idx + delta, MAP_ORDER.size())]
	select_map(next_id)
	return selected_id


static func theme_asset(theme: StringName, file_name: String) -> String:
	return "res://assets/maps/%s/%s.png" % [String(theme), file_name]


static func reset_for_tests(restore_default: bool = true) -> void:
	_test_isolated = true
	_persistence_enabled = false
	_loaded = true
	if restore_default:
		selected_id = DEFAULT_MAP_ID
