class_name InkMotif
extends RefCounted

enum Kind { BAMBOO, ROCK, WIND, MOON, PLUM, FEATHER, SEAL, STAIN }

var kind: Kind = Kind.WIND
var pos: Vector2 = Vector2(0.5, 0.5)
var scale: float = 1.0
var rotation: float = 0.0
var variant: int = 0
var value: float = 0.0
var label: String = ""


func to_dict() -> Dictionary:
	return {
		"kind": int(kind),
		"pos": [pos.x, pos.y],
		"scale": scale,
		"rotation": rotation,
		"variant": variant,
		"value": value,
		"label": label,
	}


static func from_dict(data: Dictionary) -> InkMotif:
	var motif := InkMotif.new()
	motif.kind = clampi(int(data.get("kind", 0)), 0, Kind.size() - 1) as Kind
	var raw_pos: Variant = data.get("pos", [0.5, 0.5])
	if raw_pos is Array and raw_pos.size() >= 2:
		motif.pos = Vector2(clampf(float(raw_pos[0]), 0.0, 1.0), clampf(float(raw_pos[1]), 0.0, 1.0))
	motif.scale = clampf(float(data.get("scale", 1.0)), 0.1, 3.0)
	motif.rotation = float(data.get("rotation", 0.0))
	motif.variant = int(data.get("variant", 0))
	motif.value = float(data.get("value", 0.0))
	motif.label = String(data.get("label", ""))
	return motif
