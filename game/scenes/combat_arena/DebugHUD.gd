class_name DebugHUD
extends Control

var player: PlayerController = null
var enemy_container: Node = null

var _panel: PanelContainer
var _telemetry_label: Label
var _buffer_label: Label
var _buffer_slider: HSlider
var _auto_chase_toggle: CheckBox


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE

	var cjk_font := SystemFont.new()
	cjk_font.font_names = PackedStringArray(["Microsoft YaHei UI", "Microsoft YaHei", "SimHei", "Noto Sans CJK SC", "PingFang SC"])
	var hud_theme := Theme.new()
	hud_theme.default_font = cjk_font
	theme = hud_theme

	_panel = PanelContainer.new()
	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.0
	_panel.anchor_bottom = 0.0
	_panel.offset_left = -460.0
	_panel.offset_top = 14.0
	_panel.offset_right = -18.0
	_panel.offset_bottom = 225.0
	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.07, 0.09, 0.13, 0.84)
	style.border_color = Color(0.35, 0.56, 0.72, 0.7)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.set_content_margin_all(10)
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 5)
	_panel.add_child(vbox)

	var header := Label.new()
	header.text = "DEBUG FRAME & HITBOX PANEL (F2)"
	header.add_theme_font_size_override("font_size", 12)
	header.add_theme_color_override("font_color", Color(0.45, 0.88, 1.0))
	vbox.add_child(header)

	_telemetry_label = Label.new()
	_telemetry_label.add_theme_font_size_override("font_size", 11)
	_telemetry_label.add_theme_color_override("font_color", Color(0.88, 0.92, 0.96))
	vbox.add_child(_telemetry_label)

	var buf_row := HBoxContainer.new()
	vbox.add_child(buf_row)
	_buffer_label = Label.new()
	_buffer_label.text = "Input Buffer: %df" % SettingsManager.input_buffer_frames
	_buffer_label.add_theme_font_size_override("font_size", 11)
	buf_row.add_child(_buffer_label)

	_buffer_slider = HSlider.new()
	_buffer_slider.min_value = float(SettingsManager.INPUT_BUFFER_PRESETS.min())
	_buffer_slider.max_value = float(SettingsManager.INPUT_BUFFER_PRESETS.max())
	_buffer_slider.step = float(SettingsManager.INPUT_BUFFER_PRESETS[1] - SettingsManager.INPUT_BUFFER_PRESETS[0]) if SettingsManager.INPUT_BUFFER_PRESETS.size() > 1 else 1.0
	_buffer_slider.value = SettingsManager.input_buffer_frames
	_buffer_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_buffer_slider.value_changed.connect(_on_buffer_changed)
	buf_row.add_child(_buffer_slider)

	_auto_chase_toggle = CheckBox.new()
	_auto_chase_toggle.text = "长按 Y 挑空自动升空追击"
	_auto_chase_toggle.button_pressed = CombatDirector.auto_chase_enabled
	_auto_chase_toggle.add_theme_font_size_override("font_size", 11)
	_auto_chase_toggle.toggled.connect(func(v: bool) -> void: CombatDirector.auto_chase_enabled = v)
	vbox.add_child(_auto_chase_toggle)

	CombatDirector.debug_flags_changed.connect(_sync_visibility)
	_sync_visibility()


func _sync_visibility() -> void:
	if _panel != null:
		_panel.visible = CombatDirector.show_debug_hud
		if _panel.visible and _buffer_slider != null:
			_buffer_slider.set_value_no_signal(SettingsManager.input_buffer_frames)
			_buffer_label.text = "Input Buffer: %df" % SettingsManager.input_buffer_frames


func _on_buffer_changed(val: float) -> void:
	var frames := int(val)
	SettingsManager.set_input_buffer_frames(frames)
	_buffer_label.text = "Input Buffer: %df" % SettingsManager.input_buffer_frames
	if player != null and player.input_buffer != null:
		player.input_buffer.default_ttl_frames = SettingsManager.input_buffer_frames


func _nearest_enemy() -> EnemyController:
	if enemy_container == null or player == null:
		return null
	var best: EnemyController = null
	var best_dist_sq := INF
	for child: Node in enemy_container.get_children():
		if not (child is EnemyController):
			continue
		var e := child as EnemyController
		if e.state == EnemyController.State.DEAD:
			continue
		var d := player.global_position.distance_squared_to(e.global_position)
		if d < best_dist_sq:
			best_dist_sq = d
			best = e
	return best


func _process(_delta: float) -> void:
	if _panel == null or not _panel.visible or player == null:
		return

	var move_txt := "NONE"
	if player.current_move != null:
		move_txt = "%s (%d/%df)" % [String(player.current_move.move_id), player.move_frame, player.current_move.total_frames()]

	var target_txt := "无敌人"
	var e := _nearest_enemy()
	if e != null:
		var h_m := maxf(0.0, (DepthPlane.FLOOR_Y - DepthPlane.get_plane_y(e)) / ArenaGridOverlay.PIXELS_PER_METER)
		target_txt = "%s | %s | HP:%d Poise:%d/%d\nJuggle:%d (%.2fx g) | Height:%.2fm | Z:%.0f" % [
			e.get_archetype_label(),
			e.get_state_name(),
			e.runtime.hp,
			e.runtime.poise,
			e.runtime.max_poise,
			e.runtime.juggle_points,
			e.runtime.juggle_gravity_scale(),
			h_m,
			e.depth_z,
		]

	_telemetry_label.text = (
		"Tick: #%d | Speed: %s | Hitbox(F1): %s\n"
		+ "Player: %s | Ground:%s | Z:%.0f | AirDash:%d | Hitstop:%df\n"
		+ "Move: %s | Buffer: %s\n"
		+ "Target(nearest): %s"
	) % [
		CombatDirector.physics_frame,
		CombatDirector.current_debug_time_scale_label(),
		"ON" if CombatDirector.show_hitboxes else "OFF",
		player.get_state_name(),
		str(player.runtime.is_grounded),
		player.depth_z,
		player.runtime.air_dash_remaining,
		player.runtime.hitstop_frames,
		move_txt,
		player.input_buffer.describe_active(),
		target_txt,
	]
