class_name PersonaBots
extends RefCounted

## M4 Procedural Persona Playtesters (Holmgard IEEE ToG 2019 paradigm).
## Runs deterministic 60Hz virtual player strategies in headless arenas to enforce
## quantitative combat balance redlines on every regression run.


static func step_light_spam_bot(player: PlayerController, target: EnemyController, frame_idx: int) -> void:
	if target == null or target.state == EnemyController.State.DEAD:
		player.set_test_axes(0.0)
		return
	var dx := target.global_position.x - player.global_position.x
	var dir := 1 if dx >= 0.0 else -1
	if absf(dx) > 74.0:
		player.set_test_axes(float(dir), Vector2i(dir, 0))
	else:
		player.set_test_axes(0.0, Vector2i(dir, 0))
		if frame_idx % 9 == 0:
			player.inject_test_input(&"attack_light", Vector2i(dir, 0))


static func step_air_juggle_bot(player: PlayerController, target: EnemyController, frame_idx: int) -> void:
	if target == null or target.state == EnemyController.State.DEAD:
		player.set_test_axes(0.0)
		return
	var dx := target.global_position.x - player.global_position.x
	var dir := 1 if dx >= 0.0 else -1
	if player.runtime.is_grounded:
		if absf(dx) > 70.0:
			player.set_test_axes(float(dir), Vector2i(dir, 0))
		else:
			player.set_test_axes(0.0, Vector2i(dir, 0))
			if player.current_move == null:
				player.inject_test_input(&"attack_light", Vector2i(dir, 0))
			elif player.current_move.move_id == &"ground_x1":
				player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
			elif player.current_move.move_id == &"ground_launcher_xy":
				player.inject_test_input(&"jump", Vector2i(dir, 0))
	else:
		player.set_test_axes(float(dir) * 0.4, Vector2i(dir, 0))
		if frame_idx % 7 == 0:
			player.inject_test_input(&"attack_light", Vector2i(dir, 0))


static func step_counter_bot(player: PlayerController, target: EnemyController, frame_idx: int) -> void:
	if target == null or target.state == EnemyController.State.DEAD:
		player.set_test_axes(0.0)
		return
	var dx := target.global_position.x - player.global_position.x
	var dir := 1 if dx >= 0.0 else -1
	var adx := absf(dx)

	# Airborne target or player: execute full aerial combo -> air_slam_y!
	if not player.runtime.is_grounded:
		player.set_test_axes(float(dir) * 0.6, Vector2i(dir, 0))
		if adx > 110.0 and player.runtime.air_dash_remaining > 0:
			player.inject_test_input(&"dash", Vector2i(dir, 0))
		elif player.current_move == null:
			player.inject_test_input(&"attack_light", Vector2i(dir, 0))
		elif player.current_move.move_id == &"air_x1":
			player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
		elif player.current_move.move_id == &"air_whirlwind_xy":
			player.inject_test_input(&"attack_light", Vector2i(dir, 0))
		elif player.current_move.move_id in [&"air_cyclone_lift", &"air_x2"]:
			player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
		return

	# Enemy flashing telegraph -> immediate heavy counter-break (2.2x poise)!
	if target.state == EnemyController.State.ATTACK_TELEGRAPH and adx <= 120.0:
		player.set_test_axes(0.0, Vector2i(dir, 0))
		player.inject_test_input(&"attack_heavy", Vector2i(dir, -1))
		return

	# Poise broken -> chain Mountain Crusher heavy finisher or launch with W+K direct aerial uppercut!
	if target.runtime.poise == 0 and adx <= 104.0:
		player.set_test_axes(0.0, Vector2i(dir, -1))
		if player.current_move == null:
			player.inject_test_input(&"attack_heavy", Vector2i(dir, -1))
		elif player.current_move.move_id in [&"ground_heavy_y", &"ground_heavy_y2"]:
			player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
		elif player.current_move.move_id == &"ground_x1":
			player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
		elif player.current_move.move_id in [&"ground_launcher_xy", &"ground_heavy_y3"]:
			player.inject_test_input(&"jump", Vector2i(dir, 0))
		return

	# Armored target holding poise: dash-through back-exposure -> immediate heavy Back-Break (2.0x poise)!
	if target.runtime.max_poise > 0 and target.runtime.poise > 0:
		if target.runtime.exposed_back_frames > 0:
			if adx > 96.0:
				player.set_test_axes(float(dir), Vector2i(dir, 0))
			else:
				player.set_test_axes(0.0, Vector2i(dir, 0))
				if player.current_move == null:
					player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
				elif player.current_move.move_id == &"ground_x1":
					player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
			return
		if adx <= 125.0 and player.state in [PlayerController.State.IDLE, PlayerController.State.RUN] and frame_idx % 8 == 0:
			player.inject_test_input(&"dash", Vector2i(dir, 0))
			return

	if adx > 84.0:
		player.set_test_axes(float(dir), Vector2i(dir, 0))
	else:
		player.set_test_axes(0.0, Vector2i(dir, 0))
		if frame_idx % 10 == 0:
			if player.current_move == null:
				player.inject_test_input(&"attack_light", Vector2i(dir, 0))
			elif player.current_move.move_id == &"ground_x1":
				player.inject_test_input(&"attack_light", Vector2i(dir, 0))
			elif player.current_move.move_id == &"ground_x2":
				player.inject_test_input(&"attack_heavy", Vector2i(dir, 0))
