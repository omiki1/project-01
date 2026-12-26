class_name ChallengeLedger
extends RefCounted

## Account-level cosmetic ledger for Chapter 1 stage seals (关印), 「临帖」 trial seals (帖印)
## and Three-Saint boss records (best time / best scroll score / preset per bucket).
## Deliberately separate from ProgressionManager checkpoints: death/retry never rolls back earned seals.
## No combat stats, items or currency live here.

const SAVE_PATH := "user://challenge_ledger.json"
const SAVE_VERSION := 2
const BOSS_RECORD_BUCKETS: Array[String] = ["boss_rush", "boss_0", "boss_1", "boss_2"]
const SaveFileHelper := preload("res://scripts/core/SaveFile.gd")
const TRIAL_SEAL_ORDER: Array[StringName] = [&"lin", &"wu", &"shen"]
const TRIAL_SEAL_LABELS := {&"lin": "临", &"wu": "悟", &"shen": "神"}
const STAGE_SEAL_ORDER: Array[StringName] = [
	&"seal_courtyard_pillar", &"seal_mist_wind", &"seal_oil_avoid", &"seal_warden_fire",
	&"seal_rest_bridge", &"seal_bamboo_air", &"seal_shadow_counter", &"seal_eaves_l2",
	&"seal_kite_reflect", &"seal_crimson_rest", &"seal_twin_flawless", &"seal_gallery_rain",
	&"seal_forecourt_trial", &"seal_swordmaster_clash",
]
const TRIAL_IDS: Array[StringName] = [
	&"trial_arrow_rain", &"trial_ember_brazier", &"trial_twin_shadow", &"trial_step_cloud", &"trial_residual_heart", &"trial_wuchang",
]

static var _data: Dictionary = {}
static var _loaded: bool = false
static var _memory_only: bool = false
static var _allow_headless_files: bool = false
static var _storage_path: String = SAVE_PATH


static func reset_for_tests() -> void:
	_data = _fresh_data()
	_loaded = true
	_memory_only = true
	_allow_headless_files = false
	_storage_path = SAVE_PATH


static func enable_file_persistence_for_tests(path: String = SAVE_PATH) -> void:
	_data = _fresh_data()
	_loaded = false
	_memory_only = false
	_allow_headless_files = true
	_storage_path = path
	_ensure_loaded()


static func _fresh_data() -> Dictionary:
	return {"version": SAVE_VERSION, "stage_seals": {}, "trials": {}, "boss_records": {}}


static func _files_enabled() -> bool:
	if _memory_only:
		return false
	return DisplayServer.get_name() != "headless" or _allow_headless_files


static func _ensure_loaded() -> void:
	if _loaded:
		return
	_loaded = true
	_data = _fresh_data()
	if not _files_enabled():
		return
	if not FileAccess.file_exists(_storage_path):
		return
	var raw := SaveFileHelper.load_json_dict(_storage_path)
	if raw.is_empty():
		return
	# Missing version is treated as v1 so pre-versioned files migrate below.
	var raw_version: Variant = raw.get("version", 1)
	if not (raw_version is int or raw_version is float) or int(raw_version) < 1 or int(raw_version) > SAVE_VERSION:
		push_warning("ChallengeLedger: unsupported ledger version %s in %s (expected 1..%d); starting fresh" % [str(raw_version), _storage_path, SAVE_VERSION])
		SaveFileHelper.isolate_corrupt(_storage_path)
		return
	var is_v1 := int(raw_version) == 1
	var seals: Variant = raw.get("stage_seals", {})
	if seals is Dictionary:
		for raw_id: Variant in (seals as Dictionary).keys():
			var sid := StringName(String(raw_id))
			if bool((seals as Dictionary)[raw_id]) and sid in STAGE_SEAL_ORDER:
				_data["stage_seals"][String(sid)] = true
	var trials: Variant = raw.get("trials", {})
	if trials is Dictionary:
		for raw_tid: Variant in (trials as Dictionary).keys():
			var tid := StringName(String(raw_tid))
			var entry: Variant = (trials as Dictionary)[raw_tid]
			if not (tid in TRIAL_IDS) or not (entry is Dictionary):
				continue
			var ed := entry as Dictionary
			var clean := {"best_score": maxi(0, int(ed.get("best_score", 0))), "best_grade": clampi(int(ed.get("best_grade", 0)), 0, 3), "best_time": maxf(0.0, float(ed.get("best_time", 0.0))), "clears": maxi(0, int(ed.get("clears", 0))), "seals": {}}
			var raw_seals: Variant = ed.get("seals", {})
			if raw_seals is Dictionary:
				for key: StringName in TRIAL_SEAL_ORDER:
					if bool((raw_seals as Dictionary).get(String(key), false)):
						clean["seals"][String(key)] = true
			_data["trials"][String(tid)] = clean
	# Boss records exist only from v2; v1 files load with an empty segment.
	var boss_records: Variant = raw.get("boss_records", {})
	if boss_records is Dictionary:
		for raw_bid: Variant in (boss_records as Dictionary).keys():
			var bid := String(raw_bid)
			var bentry: Variant = (boss_records as Dictionary)[raw_bid]
			if not (bid in BOSS_RECORD_BUCKETS) or not (bentry is Dictionary):
				continue
			var bd := bentry as Dictionary
			var preset_id := String(bd.get("best_preset_id", "custom"))
			if preset_id.is_empty():
				preset_id = "custom"
			_data["boss_records"][bid] = {
				"best_time_sec": maxf(0.0, float(bd.get("best_time_sec", 0.0))),
				"best_score": maxi(0, int(bd.get("best_score", 0))),
				"best_grade": clampi(int(bd.get("best_grade", 0)), 0, 3),
				"best_preset_id": preset_id,
			}
	if is_v1:
		# v1 -> v2 migration: seals/trials above are preserved verbatim and the
		# upgraded ledger (with the new empty boss_records segment) is written back.
		_save()


static func _save() -> void:
	if not _files_enabled():
		return
	var err := SaveFileHelper.write_text_atomic(_storage_path, JSON.stringify(_data, "  "))
	if err != OK:
		push_warning("ChallengeLedger: failed to save %s (%s)" % [_storage_path, error_string(err)])


static func has_stage_seal(seal_id: StringName) -> bool:
	_ensure_loaded()
	return bool(_data["stage_seals"].get(String(seal_id), false))


static func award_stage_seal(seal_id: StringName) -> bool:
	_ensure_loaded()
	if not (seal_id in STAGE_SEAL_ORDER):
		return false
	if has_stage_seal(seal_id):
		return false
	_data["stage_seals"][String(seal_id)] = true
	_save()
	return true


static func stage_seal_count() -> int:
	_ensure_loaded()
	var count := 0
	for sid: StringName in STAGE_SEAL_ORDER:
		if has_stage_seal(sid):
			count += 1
	return count


static func trial_record(trial_id: StringName) -> Dictionary:
	_ensure_loaded()
	var stored: Variant = _data["trials"].get(String(trial_id), {})
	if stored is Dictionary and not (stored as Dictionary).is_empty():
		return (stored as Dictionary).duplicate(true)
	return {"best_score": 0, "best_grade": -1, "best_time": 0.0, "clears": 0, "seals": {}}


static func has_trial_seal(trial_id: StringName, seal_key: StringName) -> bool:
	var rec := trial_record(trial_id)
	return bool((rec.get("seals", {}) as Dictionary).get(String(seal_key), false))


static func record_trial_result(trial_id: StringName, doc: InkScrollDoc, earned_seals: Array[StringName]) -> Dictionary:
	_ensure_loaded()
	if not (trial_id in TRIAL_IDS) or doc == null or not doc.victory:
		return {"new_seals": [], "best_score": false, "best_grade": false, "best_time": false, "record": trial_record(trial_id)}
	var rec := trial_record(trial_id)
	var new_seals: Array[StringName] = []
	var old_best_score := int(rec.get("best_score", 0))
	var old_best_grade := int(rec.get("best_grade", -1))
	var old_best_time := float(rec.get("best_time", 0.0))
	var best_score_now := old_best_score == 0 or doc.score > old_best_score
	var best_grade_now := int(doc.grade) > old_best_grade
	var best_time_now := old_best_time <= 0.0 or doc.elapsed < old_best_time
	if best_score_now:
		rec["best_score"] = doc.score
	if best_grade_now:
		rec["best_grade"] = int(doc.grade)
	if best_time_now:
		rec["best_time"] = doc.elapsed
	rec["clears"] = int(rec.get("clears", 0)) + 1
	var seals_dict: Dictionary = rec.get("seals", {})
	for key: StringName in earned_seals:
		if key in TRIAL_SEAL_ORDER and not bool(seals_dict.get(String(key), false)):
			seals_dict[String(key)] = true
			new_seals.append(key)
	rec["seals"] = seals_dict
	_data["trials"][String(trial_id)] = rec
	_save()
	return {"new_seals": new_seals, "best_score": best_score_now, "best_grade": best_grade_now, "best_time": best_time_now, "record": rec.duplicate(true)}


static func trial_seal_count() -> int:
	_ensure_loaded()
	var total := 0
	for tid: StringName in TRIAL_IDS:
		for key: StringName in TRIAL_SEAL_ORDER:
			if has_trial_seal(tid, key):
				total += 1
	return total


## Stored Three-Saint record for one bucket ("boss_rush" / "boss_0" .. "boss_2"),
## or {} when the bucket has never been cleared. Keys: best_time_sec (float,
## smaller is better, 0.0 = none recorded), best_score, best_grade, best_preset_id.
static func boss_record(bucket_id: StringName) -> Dictionary:
	_ensure_loaded()
	var records: Variant = _data.get("boss_records", {})
	if not (records is Dictionary):
		return {}
	var stored: Variant = (records as Dictionary).get(String(bucket_id), {})
	if stored is Dictionary and not (stored as Dictionary).is_empty():
		return (stored as Dictionary).duplicate(true)
	return {}


static func has_boss_record(bucket_id: StringName) -> bool:
	return not boss_record(bucket_id).is_empty()


## Records a victorious boss scroll. Best time and best score are tracked
## independently (min time / max score); best_grade and best_preset_id follow
## the run that set the best score. Defeats and unknown buckets change nothing.
static func record_boss_result(bucket_id: StringName, doc: InkScrollDoc, preset_id: StringName = &"custom") -> Dictionary:
	_ensure_loaded()
	if not (String(bucket_id) in BOSS_RECORD_BUCKETS) or doc == null or not doc.victory:
		return {"best_time": false, "best_score": false, "record": boss_record(bucket_id)}
	var rec := boss_record(bucket_id)
	var has_old := not rec.is_empty()
	var old_best_time := float(rec.get("best_time_sec", 0.0)) if has_old else 0.0
	var old_best_score := int(rec.get("best_score", 0)) if has_old else 0
	var best_score_now := not has_old or doc.score > old_best_score
	var best_time_now := doc.elapsed > 0.0 and (not has_old or old_best_time <= 0.0 or doc.elapsed < old_best_time)
	if not best_score_now and not best_time_now:
		return {"best_time": false, "best_score": false, "record": rec}
	var pid := String(preset_id)
	if pid.is_empty():
		pid = "custom"
	if best_score_now:
		rec["best_score"] = doc.score
		rec["best_grade"] = int(doc.grade)
		rec["best_preset_id"] = pid
	if best_time_now:
		rec["best_time_sec"] = doc.elapsed
	elif not has_old:
		rec["best_time_sec"] = maxf(0.0, doc.elapsed)
	if not (_data.get("boss_records", {}) is Dictionary):
		_data["boss_records"] = {}
	_data["boss_records"][String(bucket_id)] = rec
	_save()
	return {"best_time": best_time_now, "best_score": best_score_now, "record": rec.duplicate(true)}
