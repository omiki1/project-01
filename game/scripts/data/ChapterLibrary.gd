class_name ChapterLibrary
extends RefCounted

## Central registry for playable campaign chapters (Chapter 1 complete + Chapter 2 skeleton).

const DEFAULT_CHAPTER_ID: StringName = &"chapter1"
const CHAPTER_ORDER: Array[StringName] = [&"chapter1", &"chapter2"]
const CHAPTERS: Dictionary = {
	&"chapter1": {
		"id": &"chapter1",
		"title": "首章 · 月湖残亭",
		"short_title": "月湖残亭",
		"subtitle": "三幕十五关 · 焚灯/归羽/绯月",
		"stage_count": 15,
		"gallery_key": "chapter1",
		"status": &"complete",
	},
	&"chapter2": {
		"id": &"chapter2",
		"title": "二章 · 霜烬古驿（骨架）",
		"short_title": "霜烬古驿",
		"subtitle": "五关可玩骨架 · 霜门/残垣/霜桥/烽台/驿守试锋",
		"stage_count": 5,
		"gallery_key": "",
		"status": &"skeleton",
	},
}


static func is_valid_chapter(id: StringName) -> bool:
	return CHAPTERS.has(id)


static func get_chapter(id: StringName) -> Dictionary:
	var key := id if CHAPTERS.has(id) else DEFAULT_CHAPTER_ID
	return (CHAPTERS[key] as Dictionary).duplicate(true)


static func cycle_chapter(id: StringName, delta: int = 1) -> StringName:
	var idx := CHAPTER_ORDER.find(id)
	if idx < 0:
		idx = 0
	return CHAPTER_ORDER[posmod(idx + delta, CHAPTER_ORDER.size())]


static func build_rooms(id: StringName) -> Array[CombatRoomData]:
	if id == &"chapter2":
		return CombatRoomData.build_chapter2_rooms()
	return CombatRoomData.build_chapter1_rooms()
