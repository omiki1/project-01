class_name InkShareCode
extends RefCounted

## Version-1 摘要分享码：只编码模式/卷分/卷品/用时/席次快照/种子，不含卷面。
## 字符串为 MX1- + 21 字符 Base32（RFC 4648 大写无填充），负载 13 字节大端。
const VERSION := 1
const PREFIX := "MX1-"
const PRACTICE_KEY := "__practice__"
const BUCKETS: Array[String] = [
	"boss_rush", "boss_0", "boss_1", "boss_2", "chapter1",
	"trial_arrow_rain", "trial_ember_brazier", "trial_twin_shadow", "trial_step_cloud", "trial_residual_heart",
	"__practice__", "trial_wuchang",
]
const BASE32_ALPHABET := "ABCDEFGHIJKLMNOPQRSTUVWXYZ234567"
const PAYLOAD_BYTES := 13
const CODE_CHARS := 21


static func bucket_key_at(index: int) -> String:
	if index < 0 or index >= BUCKETS.size():
		return ""
	return BUCKETS[index]


static func bucket_index_of(gallery_key: String) -> int:
	if gallery_key.is_empty():
		var practice_idx: int = BUCKETS.find(PRACTICE_KEY)
		return practice_idx if practice_idx >= 0 else BUCKETS.size() - 1
	return BUCKETS.find(gallery_key)


static func grade_for_score(score: int) -> int:
	return int(InkComposer.grade_for_score(score))


static func format_code(code: String) -> String:
	var body := code.strip_edges().to_upper()
	var clean := ""
	for ch in body:
		if ch == "-" or ch == " " or ch == "\t" or ch == "\n" or ch == "\r":
			continue
		clean += ch
	if clean.begins_with("MX1"):
		clean = clean.substr(3)
	if clean.length() != CODE_CHARS:
		return code
	var parts: Array[String] = []
	for i in range(0, CODE_CHARS, 5):
		parts.append(clean.substr(i, mini(5, CODE_CHARS - i)))
	return PREFIX + "-".join(parts)


static func encode(doc: InkScrollDoc, rank: int = 0) -> Dictionary:
	if doc == null:
		return {"ok": false, "code": "", "error": "corrupt"}
	var bucket_idx := bucket_index_of(doc.gallery_key)
	if bucket_idx < 0:
		return {"ok": false, "code": "", "error": "unknown_bucket"}
	var payload := PackedByteArray()
	payload.resize(PAYLOAD_BYTES)
	payload[0] = ((VERSION & 0xf) << 4) | (bucket_idx & 0xf)
	payload[1] = clampi(doc.mode_id, 0, 255)
	payload[2] = clampi(doc.score, 0, 100)
	payload[3] = clampi(int(doc.grade), 0, 3)
	payload[4] = clampi(rank, 0, 3)
	var seed_u := doc.seed & 0xffffffff
	payload[5] = (seed_u >> 24) & 0xff
	payload[6] = (seed_u >> 16) & 0xff
	payload[7] = (seed_u >> 8) & 0xff
	payload[8] = seed_u & 0xff
	var elapsed_sec := clampi(roundi(doc.elapsed), 0, 65535)
	payload[9] = (elapsed_sec >> 8) & 0xff
	payload[10] = elapsed_sec & 0xff
	var crc := _crc16(payload, 11)
	payload[11] = (crc >> 8) & 0xff
	payload[12] = crc & 0xff
	return {"ok": true, "code": PREFIX + _base32_encode(payload), "error": ""}


static func decode(text: String) -> Dictionary:
	if text.length() > 64:
		return _fail("too_long")
	var normalized := ""
	for ch in text:
		if ch == "-" or ch == " " or ch == "\t" or ch == "\n" or ch == "\r":
			continue
		normalized += ch.to_upper()
	if normalized.is_empty():
		return _fail("empty")
	if normalized.length() != 3 + CODE_CHARS:
		return _fail("bad_length")
	if not normalized.begins_with("MX1"):
		return _fail("bad_prefix")
	var body := normalized.substr(3)
	for ch in body:
		if BASE32_ALPHABET.find(ch) < 0:
			return _fail("bad_charset")
	var decoded := _base32_decode(body)
	var payload: PackedByteArray = decoded["bytes"]
	var version := (payload[0] >> 4) & 0xf
	if version != VERSION:
		return _fail("unsupported_version")
	var stored_crc := (payload[11] << 8) | payload[12]
	if stored_crc != _crc16(payload, 11):
		return _fail("checksum_mismatch")
	var bucket_idx := payload[0] & 0xf
	var mode_id := int(payload[1])
	var score := int(payload[2])
	var grade := int(payload[3])
	var rank := int(payload[4])
	if int(decoded["pad"]) != 0 or bucket_idx >= BUCKETS.size() or mode_id > 13 or score > 100 or grade > 3 or rank > 3 or grade != grade_for_score(score):
		return _fail("corrupt")
	var seed := (payload[5] << 24) | (payload[6] << 16) | (payload[7] << 8) | payload[8]
	return {
		"ok": true, "error": "", "bucket_key": bucket_key_at(bucket_idx),
		"mode_id": mode_id, "score": score, "grade": grade,
		"elapsed_sec": (payload[9] << 8) | payload[10], "seed": seed, "rank": rank,
	}


static func _fail(error: String) -> Dictionary:
	return {
		"ok": false, "error": error, "bucket_key": "", "mode_id": 0,
		"score": 0, "grade": 0, "elapsed_sec": 0, "seed": 0, "rank": 0,
	}


static func _crc16(data: PackedByteArray, length: int) -> int:
	var crc := 0xffff
	for i in range(length):
		crc ^= int(data[i]) << 8
		for _bit in range(8):
			if crc & 0x8000:
				crc = ((crc << 1) ^ 0x1021) & 0xffff
			else:
				crc = (crc << 1) & 0xffff
	return crc


static func _base32_encode(payload: PackedByteArray) -> String:
	var bits: Array[int] = []
	for byte_value in payload:
		for shift in [7, 6, 5, 4, 3, 2, 1, 0]:
			bits.append((int(byte_value) >> shift) & 1)
	while bits.size() % 5 != 0:
		bits.append(0)
	var out := ""
	for i in range(0, bits.size(), 5):
		var value := 0
		for j in range(5):
			value = (value << 1) | bits[i + j]
		out += BASE32_ALPHABET.substr(value, 1)
	return out


static func _base32_decode(body: String) -> Dictionary:
	var bits: Array[int] = []
	for ch in body:
		var value := BASE32_ALPHABET.find(ch)
		for shift in [4, 3, 2, 1, 0]:
			bits.append((value >> shift) & 1)
	var bytes := PackedByteArray()
	bytes.resize(PAYLOAD_BYTES)
	for byte_idx in range(PAYLOAD_BYTES):
		var value := 0
		for j in range(8):
			value = (value << 1) | bits[byte_idx * 8 + j]
		bytes[byte_idx] = value
	var pad := 0
	if bits.size() > PAYLOAD_BYTES * 8:
		pad = bits[PAYLOAD_BYTES * 8]
	return {"bytes": bytes, "pad": pad}
