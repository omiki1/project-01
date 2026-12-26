class_name InkComposer
extends RefCounted

const GRADE_THRESHOLDS := [55, 70, 85]


static func grade_for_score(score: int) -> InkScrollDoc.Grade:
	if score >= GRADE_THRESHOLDS[2]:
		return InkScrollDoc.Grade.DIVINE
	if score >= GRADE_THRESHOLDS[1]:
		return InkScrollDoc.Grade.EXQUISITE
	if score >= GRADE_THRESHOLDS[0]:
		return InkScrollDoc.Grade.SKILLED
	return InkScrollDoc.Grade.TRACE


static func score_tally(tally: InkTally) -> int:
	var variety := clampf(float(tally.distinct_hit_families()) / 5.0, 0.0, 1.0)
	var combo := clampf(float(tally.max_combo) / 16.0, 0.0, 1.0)
	var defense := clampf(float(tally.defense_events()) / 5.0, 0.0, 1.0)
	var finisher := clampf(float(tally.finisher_events()) / 5.0, 0.0, 1.0)
	var preservation := 1.0 - clampf(float(tally.damage_taken) / 100.0, 0.0, 1.0)
	return clampi(roundi(20.0 * variety + 20.0 * combo + 20.0 * defense + 15.0 * finisher + 25.0 * preservation), 0, 100)


static func compose(tally: InkTally, context: Dictionary) -> InkScrollDoc:
	var doc := InkScrollDoc.new()
	doc.tally = tally.duplicate_tally()
	doc.title = String(context.get("title", "月夜演武 · 墨卷"))
	doc.subtitle = String(context.get("subtitle", ""))
	# Wave 7 moon edict: append the scroll_suffix 题签 to the subtitle, which
	# already enters the seed below, so a moon rush seals a different doc_id
	# under the same gallery_key. No moon_id (or an unknown one) appends
	# nothing, keeping non-moon scrolls byte-identical.
	var moon_id := String(context.get("moon_id", ""))
	if not moon_id.is_empty():
		var moon_def := MoonLibrary.get_moon(StringName(moon_id))
		var moon_suffix := String(moon_def.get("scroll_suffix", ""))
		if not moon_suffix.is_empty():
			doc.subtitle = "%s · %s" % [doc.subtitle, moon_suffix] if not doc.subtitle.is_empty() else moon_suffix
	doc.outcome = String(context.get("outcome", ""))
	doc.victory = bool(context.get("victory", doc.outcome == "胜利"))
	doc.mode_id = int(context.get("mode_id", 0))
	doc.gallery_key = String(context.get("gallery_key", ""))
	doc.elapsed = maxf(0.0, float(context.get("elapsed", 0.0)))
	doc.score = score_tally(doc.tally)
	doc.grade = grade_for_score(doc.score)
	# Title/subtitle (and an optional caller-supplied room tag) enter the seed so
	# rooms sharing one gallery_key no longer collide on identical tallies;
	# identical performance + context still seals an identical doc_id.
	var room_tag := String(context.get("room_id", context.get("room_index", context.get("stage_id", ""))))
	var seed_text := "%s|%s|%s|%s|%d|%s|%s|%s" % [doc.tally.canonical_text(), doc.outcome, str(doc.victory), doc.gallery_key, doc.mode_id, doc.title, doc.subtitle, room_tag]
	# Wave 11 胜负手: only an executed duel finisher joins the seed, so every
	# non-duel scroll keeps its pre-Wave-11 seed/doc_id byte-identical.
	var duel_finisher := bool(context.get("duel_finisher", false))
	if duel_finisher:
		seed_text += "|duel_finisher"
	doc.seed = _stable_hash(seed_text) & 0x7fffffff
	if doc.seed == 0:
		doc.seed = 1
	var prefix := doc.gallery_key if not doc.gallery_key.is_empty() else "scroll"
	doc.doc_id = "%s-%08x" % [prefix, doc.seed]
	doc.motifs = _build_motifs(doc.tally, doc.seed, doc.outcome, doc.victory)
	if duel_finisher:
		# Extra 「一闪」 seal beside the execution 「斩」 seal; appended after
		# _build_motifs so all ordinary motif layout stays untouched.
		doc.motifs.append(_motif(InkMotif.Kind.SEAL, Vector2(0.305, 0.70), 0.72, -0.05, 2, 1.0, "一闪"))
	return doc


static func _stable_hash(text: String) -> int:
	var value := 2166136261
	for i in range(text.length()):
		value = value ^ text.unicode_at(i)
		value = (value * 16777619) & 0xffffffff
	return value


static func _motif(kind: InkMotif.Kind, pos: Vector2, scale_value: float, rotation_value: float, variant_value: int, value: float, label: String = "") -> InkMotif:
	var motif := InkMotif.new()
	motif.kind = kind
	motif.pos = Vector2(clampf(pos.x, 0.08, 0.92), clampf(pos.y, 0.15, 0.91))
	motif.scale = scale_value
	motif.rotation = rotation_value
	motif.variant = variant_value
	motif.value = value
	motif.label = label
	return motif


static func _build_motifs(tally: InkTally, seed_value: int, outcome: String, victory: bool) -> Array[InkMotif]:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var result: Array[InkMotif] = []
	var light := tally.hits[InkTally.HitFamily.LIGHT]
	var heavy := tally.hits[InkTally.HitFamily.HEAVY]
	var launcher := tally.hits[InkTally.HitFamily.LAUNCHER]
	var aerial := tally.hits[InkTally.HitFamily.AERIAL]
	var air_count := launcher + aerial
	if air_count > 0:
		var wind_count := clampi(1 + int(air_count >= 7) + int(air_count >= 18), 1, 3)
		for i in range(wind_count):
			result.append(_motif(
				InkMotif.Kind.WIND,
				Vector2(0.30 + 0.17 * float(i) + rng.randf_range(-0.035, 0.035), 0.30 + 0.06 * float(i) + rng.randf_range(-0.035, 0.035)),
				clampf(0.82 + 0.022 * float(air_count) + rng.randf_range(-0.05, 0.08), 0.78, 1.30),
				rng.randf_range(-0.09, 0.09), i % 3, float(air_count)
			))
	if tally.perfect_dodges > 0:
		result.append(_motif(
			InkMotif.Kind.MOON, Vector2(0.79 + rng.randf_range(-0.025, 0.025), 0.285 + rng.randf_range(-0.025, 0.025)),
			clampf(0.66 + 0.10 * float(tally.perfect_dodges), 0.70, 1.16), rng.randf_range(-0.06, 0.06),
			clampi(tally.perfect_dodges - 1, 0, 3), float(tally.perfect_dodges)
		))
	if heavy > 0:
		var rock_count := clampi(1 + int(heavy >= 8) + int(heavy >= 20), 1, 3)
		for i in range(rock_count):
			result.append(_motif(
				InkMotif.Kind.ROCK,
				Vector2(0.34 + 0.19 * float(i) + rng.randf_range(-0.035, 0.035), 0.885 + rng.randf_range(-0.016, 0.016)),
				clampf(0.82 + 0.018 * float(heavy) + rng.randf_range(-0.06, 0.08), 0.78, 1.30),
				rng.randf_range(-0.04, 0.04), (i + seed_value) % 3, float(heavy)
			))
	if tally.hammer_ignites > 0:
		# Borrow moment: Iron Warden hammer-ignited oil — an extra chiselled ROCK.
		result.append(_motif(
			InkMotif.Kind.ROCK,
			Vector2(0.62 + rng.randf_range(-0.03, 0.03), 0.905 + rng.randf_range(-0.012, 0.012)),
			clampf(0.95 + 0.03 * float(tally.hammer_ignites) + rng.randf_range(-0.04, 0.06), 0.85, 1.30),
			rng.randf_range(-0.05, 0.05), 2, float(tally.hammer_ignites)
		))
	if light > 0:
		var bamboo_count := clampi(1 + int(light >= 8) + int(light >= 20), 1, 3)
		for i in range(bamboo_count):
			result.append(_motif(
				InkMotif.Kind.BAMBOO,
				Vector2(0.13 + 0.105 * float(i) + rng.randf_range(-0.028, 0.028), 0.80 + rng.randf_range(-0.035, 0.055)),
				clampf(0.84 + 0.022 * float(light) + rng.randf_range(-0.05, 0.06), 0.82, 1.34),
				rng.randf_range(-0.08, 0.08), (i + int(light / 3)) % 4, float(clampi(6 + int(light / 2), 6, 22))
			))
	if tally.blade_clashes > 0:
		result.append(_motif(
			InkMotif.Kind.PLUM, Vector2(0.855 + rng.randf_range(-0.02, 0.02), 0.57 + rng.randf_range(-0.03, 0.03)),
			clampf(0.92 + 0.04 * float(tally.blade_clashes), 0.92, 1.26), 0.0, rng.randi_range(0, 2),
			float(clampi(tally.blade_clashes * 2, 2, 10))
		))
	if tally.projectile_deflects > 0:
		var feather_count := mini(4, tally.projectile_deflects)
		for i in range(feather_count):
			result.append(_motif(
				InkMotif.Kind.FEATHER,
				Vector2(0.44 + 0.095 * float(i) + rng.randf_range(-0.035, 0.035), 0.23 + 0.055 * float(i) + rng.randf_range(-0.03, 0.035)),
				rng.randf_range(0.70, 0.98), rng.randf_range(-0.82, 0.82), i % 3, float(tally.projectile_deflects)
			))
	if tally.feather_steps > 0:
		# Borrow moment: Kite feather-step rebound — an extra FEATHER held mid-air.
		result.append(_motif(
			InkMotif.Kind.FEATHER,
			Vector2(0.70 + rng.randf_range(-0.03, 0.03), 0.315 + rng.randf_range(-0.025, 0.025)),
			clampf(1.02 + 0.04 * float(tally.feather_steps), 1.02, 1.30),
			rng.randf_range(-0.5, 0.5), 2, float(tally.feather_steps)
		))
	if tally.moon_eclipses > 0:
		# Borrow moment: Crimson Swordmaster moon eclipse — enlarged full MOON (variant 3).
		var eclipse_x := 0.73 if tally.perfect_dodges > 0 else 0.79
		result.append(_motif(
			InkMotif.Kind.MOON,
			Vector2(eclipse_x + rng.randf_range(-0.02, 0.02), 0.270 + rng.randf_range(-0.02, 0.02)),
			clampf(1.08 + 0.07 * float(tally.moon_eclipses), 1.08, 1.36), rng.randf_range(-0.04, 0.04),
			3, float(tally.moon_eclipses)
		))
	if tally.damage_taken > 0:
		var extra_damage := int((tally.damage_taken - 1) / 20)
		var extra_events := 0 if tally.damage_events <= 1 else int((tally.damage_events - 1) / 3)
		var stain_count := clampi(1 + extra_damage + extra_events, 1, 5)
		for i in range(stain_count):
			result.append(_motif(
				InkMotif.Kind.STAIN,
				Vector2(rng.randf_range(0.16, 0.70), rng.randf_range(0.25, 0.72)),
				clampf(0.72 + float(tally.damage_taken) / 160.0 + rng.randf_range(-0.10, 0.12), 0.65, 1.46),
				rng.randf_range(-0.4, 0.4), i % 3, float(tally.damage_taken)
			))
	if tally.executions > 0:
		result.append(_motif(
			InkMotif.Kind.SEAL, Vector2(0.185 + rng.randf_range(-0.015, 0.015), 0.755 + rng.randf_range(-0.015, 0.015)),
			0.60, rng.randf_range(-0.06, 0.06), 1, float(tally.executions), "斩"
		))
	var seal_label := "未竟"
	if victory:
		seal_label = "无伤" if tally.damage_taken == 0 else "胜"
	elif outcome == "演武录":
		seal_label = "演武"
	result.append(_motif(
		InkMotif.Kind.SEAL, Vector2(0.875 + rng.randf_range(-0.012, 0.012), 0.825 + rng.randf_range(-0.012, 0.012)),
		1.0, rng.randf_range(-0.04, 0.04), 0 if victory else 1, float(score_tally(tally)), seal_label
	))
	return result
