class_name InkScrollDoc
extends RefCounted

const SCHEMA_VERSION := 1
enum Grade { TRACE, SKILLED, EXQUISITE, DIVINE }
const GRADE_LABELS := ["墨痕", "能品", "妙品", "神品"]

var schema_version: int = SCHEMA_VERSION
var doc_id: String = ""
var seed: int = 0
var title: String = ""
var subtitle: String = ""
var outcome: String = ""
var victory: bool = false
var mode_id: int = 0
var gallery_key: String = ""
var score: int = 0
var grade: Grade = Grade.TRACE
var elapsed: float = 0.0
var tally: InkTally = InkTally.new()
var motifs: Array[InkMotif] = []
var gallery_rank: int = 0


func grade_label() -> String:
	return GRADE_LABELS[clampi(int(grade), 0, GRADE_LABELS.size() - 1)]


func no_damage() -> bool:
	return tally.damage_taken == 0


func to_dict() -> Dictionary:
	var motif_dicts: Array = []
	for motif in motifs:
		motif_dicts.append(motif.to_dict())
	return {
		"schema_version": schema_version,
		"doc_id": doc_id,
		"seed": seed,
		"title": title,
		"subtitle": subtitle,
		"outcome": outcome,
		"victory": victory,
		"mode_id": mode_id,
		"gallery_key": gallery_key,
		"score": score,
		"grade": int(grade),
		"elapsed": elapsed,
		"tally": tally.to_dict(),
		"motifs": motif_dicts,
		"gallery_rank": gallery_rank,
	}


static func from_dict(data: Dictionary) -> InkScrollDoc:
	var doc := InkScrollDoc.new()
	if data.is_empty():
		return doc
	if data.has("schema_version"):
		var raw_version: Variant = data["schema_version"]
		if not (raw_version is int or raw_version is float) or int(raw_version) != SCHEMA_VERSION:
			push_warning("InkScrollDoc: unsupported schema_version %s (expected %d); returning a fresh doc" % [str(raw_version), SCHEMA_VERSION])
			return doc
	doc.schema_version = int(data.get("schema_version", SCHEMA_VERSION))
	doc.doc_id = String(data.get("doc_id", ""))
	doc.seed = int(data.get("seed", 0))
	doc.title = String(data.get("title", ""))
	doc.subtitle = String(data.get("subtitle", ""))
	doc.outcome = String(data.get("outcome", ""))
	doc.victory = bool(data.get("victory", false))
	doc.mode_id = int(data.get("mode_id", 0))
	doc.gallery_key = String(data.get("gallery_key", ""))
	doc.score = clampi(int(data.get("score", 0)), 0, 100)
	doc.grade = clampi(int(data.get("grade", 0)), 0, Grade.size() - 1) as Grade
	doc.elapsed = float(data.get("elapsed", 0.0))
	var raw_tally: Variant = data.get("tally", {})
	if raw_tally is Dictionary:
		doc.tally = InkTally.from_dict(raw_tally)
	var raw_motifs: Variant = data.get("motifs", [])
	if raw_motifs is Array:
		for raw_motif: Variant in raw_motifs:
			if raw_motif is Dictionary:
				doc.motifs.append(InkMotif.from_dict(raw_motif))
	doc.gallery_rank = maxi(0, int(data.get("gallery_rank", 0)))
	return doc
