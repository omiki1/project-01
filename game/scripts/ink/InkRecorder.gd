class_name InkRecorder
extends RefCounted

var active: bool = false
var _player: PlayerController = null
var _tally: InkTally = InkTally.new()
var _connected := false


func _init(player: PlayerController) -> void:
	_player = player
	_connect_signals(true)


func dispose() -> void:
	_connect_signals(false)
	active = false


func begin_new_run() -> void:
	_tally = InkTally.new()
	active = true


func clear() -> void:
	active = false
	_tally = InkTally.new()


func snapshot() -> Dictionary:
	return {"tally": _tally.to_dict()}


func restore(snapshot_data: Dictionary) -> void:
	var raw_tally: Variant = snapshot_data.get("tally", {})
	_tally = InkTally.from_dict(raw_tally if raw_tally is Dictionary else {})
	active = true


func seal(context: Dictionary) -> InkScrollDoc:
	active = false
	var doc := InkComposer.compose(_tally, context)
	_tally = InkTally.new()
	return doc


func get_tally() -> InkTally:
	return _tally.duplicate_tally()


func _connect_signals(enabled: bool) -> void:
	if enabled == _connected:
		return
	_connected = enabled
	var pairs := [
		[CombatDirector.hit_resolved, _on_hit_resolved],
		[CombatDirector.combo_changed, _on_combo_changed],
		[CombatDirector.perfect_dodge_triggered, _on_perfect_dodge],
		[CombatDirector.blade_clashed, _on_blade_clashed],
		[CombatDirector.projectile_deflected, _on_projectile_deflected],
		[CombatDirector.elite_executed, _on_elite_executed],
		[CombatDirector.poise_broken, _on_poise_broken],
		[CombatDirector.counter_break_triggered, _on_counter_break],
		[CombatDirector.back_break_triggered, _on_back_break],
		[CombatDirector.player_damaged, _on_player_damaged],
		[CombatDirector.enemy_defeated, _on_enemy_defeated],
		[CombatDirector.borrow_moment_triggered, _on_borrow_moment],
	]
	for pair in pairs:
		var sig: Signal = pair[0]
		var handler: Callable = pair[1]
		if enabled and not sig.is_connected(handler):
			sig.connect(handler)
		elif not enabled and sig.is_connected(handler):
			sig.disconnect(handler)


func _on_hit_resolved(attacker: Node, _target: Node, _effect: HitEffectData, move_id: StringName) -> void:
	if not active or attacker != _player:
		return
	_tally.record_hit(_family_for_move(move_id))


func _family_for_move(move_id: StringName) -> InkTally.HitFamily:
	var data: Variant = _player.moves.get(move_id)
	if data is MoveData:
		var move := data as MoveData
		if String(move_id).begins_with("ult_"):
			return InkTally.HitFamily.ARTS
		match move.category:
			MoveData.MoveCategory.GROUND_LIGHT:
				return InkTally.HitFamily.LIGHT
			MoveData.MoveCategory.GROUND_HEAVY, MoveData.MoveCategory.CHARGED_IAIDO, MoveData.MoveCategory.OTG_SWEEP:
				return InkTally.HitFamily.HEAVY
			MoveData.MoveCategory.LAUNCHER:
				return InkTally.HitFamily.LAUNCHER
			MoveData.MoveCategory.AIR_LIGHT, MoveData.MoveCategory.AIR_HEAVY, MoveData.MoveCategory.AIR_SLAM:
				return InkTally.HitFamily.AERIAL
			MoveData.MoveCategory.DASH_ATTACK, MoveData.MoveCategory.FLASH_COUNTER:
				return InkTally.HitFamily.DASH
			MoveData.MoveCategory.ACTIVE_SKILL:
				return InkTally.HitFamily.ARTS
	var id := String(move_id)
	if id.begins_with("air_"):
		return InkTally.HitFamily.AERIAL
	if id.begins_with("ground_launcher") or id.begins_with("ground_upper"):
		return InkTally.HitFamily.LAUNCHER
	if id.begins_with("dash_") or id == "flash_counter":
		return InkTally.HitFamily.DASH
	if id.begins_with("skill_") or id.begins_with("ult_"):
		return InkTally.HitFamily.ARTS
	if id.begins_with("ground_x"):
		return InkTally.HitFamily.LIGHT
	return InkTally.HitFamily.HEAVY


func _on_combo_changed(count: int, _label: String) -> void:
	if active and count > _tally.max_combo:
		_tally.max_combo = count


func _on_perfect_dodge(player: Node, _enemy: Node) -> void:
	if active and player == _player:
		_tally.perfect_dodges += 1


func _on_blade_clashed(player: Node, _enemy: Node, _world_pos: Vector2) -> void:
	if active and player == _player:
		_tally.blade_clashes += 1


func _on_projectile_deflected(player: Node, _projectile: Node, _world_pos: Vector2) -> void:
	if active and player == _player:
		_tally.projectile_deflects += 1


func _on_elite_executed(_enemy: Node, _world_pos: Vector2, _facing: int, _is_elite: bool) -> void:
	if active:
		_tally.executions += 1


func _on_poise_broken(_target: Node, _world_pos: Vector2) -> void:
	if active:
		_tally.poise_breaks += 1


func _on_counter_break(_target: Node, _world_pos: Vector2) -> void:
	if active:
		_tally.counter_breaks += 1


func _on_back_break(_target: Node, _world_pos: Vector2) -> void:
	if active:
		_tally.back_breaks += 1


func _on_player_damaged(player: Node, damage: int) -> void:
	if active and player == _player:
		_tally.damage_taken += maxi(0, damage)
		_tally.damage_events += 1


func _on_borrow_moment(player: Node, _boss: Node, borrow_kind: StringName, _world_pos: Vector2) -> void:
	if not active or player != _player:
		return
	match borrow_kind:
		&"hammer_ignite":
			_tally.hammer_ignites += 1
		&"feather_step":
			_tally.feather_steps += 1
		&"moon_eclipse":
			_tally.moon_eclipses += 1


func _on_enemy_defeated(enemy: Node, _world_pos: Vector2) -> void:
	if not active:
		return
	_tally.kills += 1
	if enemy is ChapterBoss:
		_tally.boss_kills += 1
