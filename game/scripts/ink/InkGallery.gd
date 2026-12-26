class_name InkGallery
extends RefCounted

const MAX_PER_KEY := 3
const STORAGE_ROOT := "user://ink_scrolls"
const INDEX_FILE := "index.json"
const INDEX_VERSION := 1
const SaveFileHelper := preload("res://scripts/core/SaveFile.gd")

static var _cache: Dictionary = {}
static var _loaded := false
static var _force_memory := false


static func reset_for_tests() -> void:
	_cache.clear()
	_loaded = false
	_force_memory = true


static func collect(doc: InkScrollDoc) -> int:
	if doc == null or not doc.victory or doc.gallery_key.is_empty():
		if doc != null:
			doc.gallery_rank = 0
		return 0
	_ensure_loaded()
	var key := doc.gallery_key
	var existing: Array = _cache.get(key, [])
	var candidates: Array = []
	for entry: Variant in existing:
		if entry is Dictionary and String((entry as Dictionary).get("doc_id", "")) != doc.doc_id:
			candidates.append((entry as Dictionary).duplicate(true))
	candidates.append(doc.to_dict())
	candidates.sort_custom(_sort_entries)
	if candidates.size() > MAX_PER_KEY:
		candidates.resize(MAX_PER_KEY)
	var rank := 0
	for i in range(candidates.size()):
		if String(candidates[i].get("doc_id", "")) == doc.doc_id:
			rank = i + 1
			break
	doc.gallery_rank = rank
	if rank == 0:
		return 0
	# candidates[] holds a dict snapshot taken before rank was known; refresh
	# its gallery_rank so the persisted entry matches doc.gallery_rank.
	for i in range(candidates.size()):
		if String(candidates[i].get("doc_id", "")) == doc.doc_id:
			candidates[i] = doc.to_dict()
			break
	_cache[key] = candidates
	_save_index()
	return rank


static func entries(key: String) -> Array:
	_ensure_loaded()
	var stored: Variant = _cache.get(key, [])
	if stored is Array:
		return (stored as Array).duplicate(true)
	return []


static func saved_keys() -> Array[String]:
	_ensure_loaded()
	var keys: Array[String] = []
	for key: Variant in _cache.keys():
		if _cache[key] is Array and not (_cache[key] as Array).is_empty():
			keys.append(String(key))
	keys.sort()
	return keys


static func _sort_entries(a: Dictionary, b: Dictionary) -> bool:
	var score_a := int(a.get("score", 0))
	var score_b := int(b.get("score", 0))
	if score_a != score_b:
		return score_a > score_b
	return String(a.get("doc_id", "")) < String(b.get("doc_id", ""))


static func _files_enabled() -> bool:
	return not _force_memory and DisplayServer.get_name() != "headless"


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_cache.clear()
	if not _files_enabled():
		return
	var path := STORAGE_ROOT.path_join(INDEX_FILE)
	if not FileAccess.file_exists(path):
		return
	var parsed := SaveFileHelper.load_json_dict(path)
	if parsed.is_empty():
		return
	var raw_version: Variant = parsed.get("version", INDEX_VERSION)
	if not (raw_version is int or raw_version is float) or int(raw_version) != INDEX_VERSION:
		push_warning("InkGallery: unsupported index version %s in %s (expected %d); starting fresh" % [str(raw_version), path, INDEX_VERSION])
		SaveFileHelper.isolate_corrupt(path)
		return
	var raw_keys: Variant = parsed.get("keys", {})
	if not (raw_keys is Dictionary):
		return
	for raw_key: Variant in (raw_keys as Dictionary).keys():
		var raw_list: Variant = raw_keys[raw_key]
		if not (raw_list is Array):
			continue
		var cleaned: Array = []
		for entry: Variant in raw_list:
			if not (entry is Dictionary):
				continue
			var ed := (entry as Dictionary).duplicate(true)
			if not ed.has("doc_id") or not ed.has("title"):
				continue
			if not bool(ed.get("victory", false)):
				continue
			if int(ed.get("schema_version", InkScrollDoc.SCHEMA_VERSION)) != InkScrollDoc.SCHEMA_VERSION:
				continue
			ed["score"] = clampi(int(ed.get("score", 0)), 0, 100)
			cleaned.append(ed)
		cleaned.sort_custom(_sort_entries)
		if cleaned.size() > MAX_PER_KEY:
			cleaned.resize(MAX_PER_KEY)
		if not cleaned.is_empty():
			_cache[String(raw_key)] = cleaned


static func _save_index() -> void:
	if not _files_enabled():
		return
	var root_abs := ProjectSettings.globalize_path(STORAGE_ROOT)
	if not DirAccess.dir_exists_absolute(root_abs):
		if DirAccess.make_dir_recursive_absolute(root_abs) != OK:
			return
	var final_path := STORAGE_ROOT.path_join(INDEX_FILE)
	var err := SaveFileHelper.write_text_atomic(final_path, JSON.stringify({"version": INDEX_VERSION, "keys": _cache}, "  "))
	if err != OK:
		push_warning("InkGallery: failed to save %s (%s)" % [final_path, error_string(err)])
