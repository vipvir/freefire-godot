class_name MobileHud
extends CanvasLayer

signal fire_state_changed(held: bool)
signal aim_toggled()
signal jump_pressed()
signal reload_pressed()
signal heal_pressed()
signal swap_weapon_pressed()
signal cycle_skin_pressed()
signal toggle_view_pressed()
signal pause_pressed()
signal restart_pressed()
signal lobby_pressed()
signal move_vector_changed(vec: Vector2)
signal look_dragged(delta: Vector2)

var touch_controls_enabled: bool = true

var _alive_label: Label
var _kills_label: Label
var _skin_button: Button
var _zone_label: Label
var _zone_warn_label: Label
var _hp_bar: ProgressBar
var _hp_text: Label
var _armor_bar: ProgressBar
var _weapon_label: Label
var _ammo_label: Label
var _medkit_btn: Button
var _reload_btn: Button
var _swap_btn: Button
var _pause_btn: Button
var _view_toggle_btn: Button
var _toast_label: Label
var _hitmarker: Control
var _scope_overlay: Control
var _damage_vignette: ColorRect
var _radar: Control

var _tl_panel: Panel
var _tc_panel: Panel
var _tr_vbox: VBoxContainer
var _bc_panel: Panel

var _touch_layer: Control
var _touch_toggle_btn: Button
var _stick_base: Panel
var _stick_knob: Panel
var _fire_btn: Panel
var _aim_btn: Panel
var _jump_btn: Panel

var _end_overlay: ColorRect
var _end_title: Label
var _end_stats: Label

var _stick_touch_id: int = -1
var _look_touch_id: int = -1
var _fire_touch_id: int = -1
var _stick_center: Vector2 = Vector2.ZERO
var _stick_radius: float = 76.0
var _toast_timer: float = 0.0
var _hitmarker_timer: float = 0.0
var _damage_alpha: float = 0.0

var _radar_player_pos := Vector3.ZERO
var _radar_player_yaw: float = 0.0
var _radar_zone_center := Vector3.ZERO
var _radar_zone_radius: float = 46.0
var _radar_enemy_positions: Array[Vector3] = []


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	touch_controls_enabled = DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")
	_build_ui()
	_sync_touch_visibility()


func _process(delta: float) -> void:
	if not visible:
		return
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_label.visible = false

	if _hitmarker_timer > 0.0:
		_hitmarker_timer -= delta
		_hitmarker.visible = _hitmarker_timer > 0.0

	if _damage_alpha > 0.0:
		_damage_alpha = maxf(0.0, _damage_alpha - delta * 1.9)
		_damage_vignette.color = Color(0.85, 0.08, 0.08, _damage_alpha * 0.42)

	_radar.queue_redraw()


func _input(event: InputEvent) -> void:
	if not visible or not touch_controls_enabled or get_tree().paused or _end_overlay.visible:
		return

	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		if touch.pressed:
			_handle_touch_down(touch.index, touch.position)
		else:
			_handle_touch_up(touch.index)
	elif event is InputEventScreenDrag:
		var drag := event as InputEventScreenDrag
		_handle_touch_drag(drag.index, drag.position, drag.relative)


func _handle_touch_down(idx: int, pos: Vector2) -> void:
	if _fire_btn.get_global_rect().grow(18.0).has_point(pos):
		_fire_touch_id = idx
		fire_state_changed.emit(true)
		_fire_btn.modulate = Color(1.0, 0.82, 0.82, 1.0)
		return
	if _aim_btn.get_global_rect().grow(16.0).has_point(pos):
		aim_toggled.emit()
		return
	if _jump_btn.get_global_rect().grow(16.0).has_point(pos):
		jump_pressed.emit()
		return

	if _is_over_interactive_hud(pos):
		return

	var view_rect := get_viewport().get_visible_rect()
	var screen_w: float = view_rect.size.x
	var screen_h: float = view_rect.size.y

	if pos.x < screen_w * 0.42 and pos.y > screen_h * 0.28 and _stick_touch_id == -1:
		_stick_touch_id = idx
		var half := _stick_base.size * 0.5
		var clamped := Vector2(
			clampf(pos.x, half.x + 12.0, screen_w * 0.40 - half.x),
			clampf(pos.y, screen_h * 0.35 + half.y, screen_h - half.y - 12.0)
		)
		_stick_base.global_position = clamped - half
		_stick_center = clamped
		_update_stick(pos)
	elif pos.x >= screen_w * 0.42 and _look_touch_id == -1:
		_look_touch_id = idx


func _handle_touch_drag(idx: int, pos: Vector2, relative: Vector2) -> void:
	if idx == _stick_touch_id:
		_update_stick(pos)
	elif idx == _look_touch_id:
		look_dragged.emit(relative)


func _handle_touch_up(idx: int) -> void:
	if idx == _stick_touch_id:
		_stick_touch_id = -1
		_reset_stick()
		move_vector_changed.emit(Vector2.ZERO)
	elif idx == _look_touch_id:
		_look_touch_id = -1
	elif idx == _fire_touch_id:
		_fire_touch_id = -1
		fire_state_changed.emit(false)
		_fire_btn.modulate = Color.WHITE


func _update_stick(pos: Vector2) -> void:
	var offset: Vector2 = pos - _stick_center
	if offset.length() > _stick_radius:
		offset = offset.normalized() * _stick_radius
	var knob_center: Vector2 = (_stick_base.size * 0.5) + offset
	_stick_knob.position = knob_center - (_stick_knob.size * 0.5)
	var norm: Vector2 = offset / _stick_radius
	if norm.length() < 0.12:
		norm = Vector2.ZERO
	move_vector_changed.emit(norm)


func _reset_stick() -> void:
	_stick_base.anchor_left = 0.0
	_stick_base.anchor_right = 0.0
	_stick_base.anchor_top = 1.0
	_stick_base.anchor_bottom = 1.0
	_stick_base.offset_left = 48.0
	_stick_base.offset_right = 224.0
	_stick_base.offset_top = -236.0
	_stick_base.offset_bottom = -60.0
	_stick_knob.position = (_stick_base.size * 0.5) - (_stick_knob.size * 0.5)


func _is_over_interactive_hud(pos: Vector2) -> bool:
	var areas: Array[Control] = [
		_tl_panel,
		_tc_panel,
		_tr_vbox,
		_bc_panel,
		_skin_button,
		_medkit_btn,
		_reload_btn,
		_swap_btn,
		_touch_toggle_btn,
		_view_toggle_btn,
		_pause_btn,
	]
	for ctrl in areas:
		if ctrl != null and ctrl.visible and ctrl.get_global_rect().grow(10.0).has_point(pos):
			return true
	return false


func update_vitals(hp: float, max_hp: float, armor: float, medkits: int, alive: int, kills: int) -> void:
	_hp_bar.max_value = max_hp
	_hp_bar.value = hp
	_hp_text.text = "HP %d" % int(ceil(hp))
	_armor_bar.value = armor
	_alive_label.text = "%d ALIVE" % alive
	_kills_label.text = "%d KILLS" % kills
	_medkit_btn.text = "HEAL [%d]" % medkits


func update_weapon(w_name: String, mag: int, reserve: int, skin_label: String, scope_active: bool, is_25d: bool) -> void:
	_weapon_label.text = w_name.to_upper()
	_ammo_label.text = "%d / %d" % [mag, reserve]
	_skin_button.text = "Hero: %s ↻" % skin_label
	_scope_overlay.visible = scope_active
	_view_toggle_btn.text = "2.5D" if is_25d else "3D"


func update_zone(stage: int, max_stages: int, is_shrinking: bool, timer_sec: float, outside_zone: bool) -> void:
	var mins: int = int(timer_sec) / 60
	var secs: int = int(timer_sec) % 60
	var status: String = "SHRINKING" if is_shrinking else "HOLD"
	_zone_label.text = "কেরানীগঞ্জ · ZONE %d/%d · %s %d:%02d" % [stage, max_stages, status, mins, secs]
	_zone_warn_label.visible = outside_zone


func update_radar(player_pos: Vector3, player_yaw: float, z_center: Vector3, z_radius: float, enemies: Array[Vector3]) -> void:
	_radar_player_pos = player_pos
	_radar_player_yaw = player_yaw
	_radar_zone_center = z_center
	_radar_zone_radius = z_radius
	_radar_enemy_positions = enemies


func show_toast(msg: String) -> void:
	_toast_label.text = msg
	_toast_label.visible = true
	_toast_timer = 2.4


func flash_hitmarker() -> void:
	_hitmarker_timer = 0.16
	_hitmarker.visible = true


func flash_damage() -> void:
	_damage_alpha = 1.0


func show_match_result(victory: bool, rank: int, kills: int) -> void:
	_end_overlay.visible = true
	if victory:
		_end_title.text = "BOOYAH! #1"
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.84, 0.25))
	else:
		_end_title.text = "ELIMINATED · #%d" % rank
		_end_title.add_theme_color_override("font_color", Color(1.0, 0.34, 0.30))
	_end_stats.text = "Keraniganj · Eliminations: %d" % kills


func hide_match_result() -> void:
	_end_overlay.visible = false


func _toggle_touch() -> void:
	touch_controls_enabled = not touch_controls_enabled
	_sync_touch_visibility()


func _sync_touch_visibility() -> void:
	_touch_layer.visible = touch_controls_enabled
	_touch_toggle_btn.text = "Touch: ON" if touch_controls_enabled else "Touch: OFF"


func _build_ui() -> void:
	var sys_font := SystemFont.new()
	sys_font.font_names = PackedStringArray(["Noto Sans Bengali", "Roboto", "sans-serif"])
	var theme_obj := Theme.new()
	theme_obj.default_font = sys_font

	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = theme_obj
	add_child(root)

	_damage_vignette = ColorRect.new()
	_damage_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_damage_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_damage_vignette.color = Color(0.85, 0.08, 0.08, 0.0)
	root.add_child(_damage_vignette)

	_scope_overlay = ColorRect.new()
	_scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_scope_overlay.color = Color(0.0, 0.0, 0.0, 0.35)
	_scope_overlay.visible = false
	root.add_child(_scope_overlay)

	var crosshair := Control.new()
	crosshair.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)
	for pos_offset in [Vector2(-14, -1), Vector2(6, -1), Vector2(-1, -14), Vector2(-1, 6)]:
		var tick := ColorRect.new()
		tick.color = Color(1, 1, 1, 0.92)
		tick.position = pos_offset
		tick.size = Vector2(8, 2) if absf(pos_offset.x) > 4.0 else Vector2(2, 8)
		tick.mouse_filter = Control.MOUSE_FILTER_IGNORE
		crosshair.add_child(tick)

	_hitmarker = Control.new()
	_hitmarker.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_hitmarker.visible = false
	_hitmarker.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_hitmarker)
	for hm_pos in [Vector2(-10, -10), Vector2(4, -10), Vector2(-10, 4), Vector2(4, 4)]:
		var mark := ColorRect.new()
		mark.color = Color(1.0, 0.3, 0.25, 0.95)
		mark.position = hm_pos
		mark.size = Vector2(6, 6)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_hitmarker.add_child(mark)

	_tl_panel = _make_panel(Vector2(24, 20), Vector2(360, 174))
	root.add_child(_tl_panel)
	var tl_vbox := VBoxContainer.new()
	tl_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	tl_vbox.add_theme_constant_override("separation", 6)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	_tl_panel.add_child(margin)
	margin.add_child(tl_vbox)

	var top_row := HBoxContainer.new()
	top_row.add_theme_constant_override("separation", 14)
	tl_vbox.add_child(top_row)
	_alive_label = _make_label("7 ALIVE", 22, Color(1.0, 0.56, 0.18))
	_kills_label = _make_label("0 KILLS", 20, Color(0.92, 0.95, 1.0))
	top_row.add_child(_alive_label)
	top_row.add_child(_kills_label)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	tl_vbox.add_child(hp_row)
	_hp_text = _make_label("HP 100", 18, Color(0.85, 1.0, 0.88))
	hp_row.add_child(_hp_text)
	_hp_bar = ProgressBar.new()
	_hp_bar.max_value = 100
	_hp_bar.value = 100
	_hp_bar.show_percentage = false
	_hp_bar.custom_minimum_size = Vector2(215, 18)
	_hp_bar.modulate = Color(0.25, 0.92, 0.42)
	hp_row.add_child(_hp_bar)

	var ar_row := HBoxContainer.new()
	ar_row.add_theme_constant_override("separation", 10)
	tl_vbox.add_child(ar_row)
	ar_row.add_child(_make_label("ARMOR", 15, Color(0.62, 0.84, 1.0)))
	_armor_bar = ProgressBar.new()
	_armor_bar.max_value = 100
	_armor_bar.value = 50
	_armor_bar.show_percentage = false
	_armor_bar.custom_minimum_size = Vector2(215, 13)
	_armor_bar.modulate = Color(0.28, 0.68, 1.0)
	ar_row.add_child(_armor_bar)

	_skin_button = Button.new()
	_skin_button.text = "Hero: জরিনা (Jorina) ↻"
	_skin_button.custom_minimum_size = Vector2(260, 36)
	_skin_button.add_theme_font_size_override("font_size", 16)
	_skin_button.pressed.connect(func() -> void: cycle_skin_pressed.emit())
	tl_vbox.add_child(_skin_button)

	_tc_panel = _make_panel(Vector2(0, 20), Vector2(490, 52))
	_tc_panel.anchor_left = 0.5
	_tc_panel.anchor_right = 0.5
	_tc_panel.offset_left = -245
	_tc_panel.offset_right = 245
	root.add_child(_tc_panel)
	_zone_label = _make_label("কেরানীগঞ্জ · ZONE 1/4 · HOLD 0:24", 20, Color(0.74, 0.9, 1.0))
	_zone_label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_zone_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_tc_panel.add_child(_zone_label)

	_zone_warn_label = _make_label("OUTSIDE SAFE ZONE — MOVE IN!", 22, Color(1.0, 0.3, 0.25))
	_zone_warn_label.anchor_left = 0.5
	_zone_warn_label.anchor_right = 0.5
	_zone_warn_label.offset_left = -240
	_zone_warn_label.offset_right = 240
	_zone_warn_label.offset_top = 82
	_zone_warn_label.offset_bottom = 114
	_zone_warn_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zone_warn_label.visible = false
	root.add_child(_zone_warn_label)

	_toast_label = _make_label("", 22, Color(1.0, 0.88, 0.42))
	_toast_label.anchor_left = 0.5
	_toast_label.anchor_right = 0.5
	_toast_label.offset_left = -280
	_toast_label.offset_right = 280
	_toast_label.offset_top = 122
	_toast_label.offset_bottom = 158
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.visible = false
	root.add_child(_toast_label)

	_tr_vbox = VBoxContainer.new()
	_tr_vbox.anchor_left = 1.0
	_tr_vbox.anchor_right = 1.0
	_tr_vbox.offset_left = -210
	_tr_vbox.offset_right = -24
	_tr_vbox.offset_top = 20
	_tr_vbox.offset_bottom = 270
	_tr_vbox.add_theme_constant_override("separation", 8)
	root.add_child(_tr_vbox)

	var radar_panel := _make_panel(Vector2.ZERO, Vector2(180, 180))
	radar_panel.custom_minimum_size = Vector2(180, 180)
	_tr_vbox.add_child(radar_panel)
	_radar = _RadarView.new(self)
	_radar.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	radar_panel.add_child(_radar)

	var tr_btns := HBoxContainer.new()
	tr_btns.add_theme_constant_override("separation", 6)
	_tr_vbox.add_child(tr_btns)

	_view_toggle_btn = Button.new()
	_view_toggle_btn.text = "2.5D"
	_view_toggle_btn.custom_minimum_size = Vector2(54, 38)
	_view_toggle_btn.pressed.connect(func() -> void: toggle_view_pressed.emit())
	tr_btns.add_child(_view_toggle_btn)

	_touch_toggle_btn = Button.new()
	_touch_toggle_btn.text = "Touch"
	_touch_toggle_btn.custom_minimum_size = Vector2(72, 38)
	_touch_toggle_btn.pressed.connect(_toggle_touch)
	tr_btns.add_child(_touch_toggle_btn)

	_pause_btn = Button.new()
	_pause_btn.text = "II"
	_pause_btn.custom_minimum_size = Vector2(44, 38)
	_pause_btn.pressed.connect(func() -> void: pause_pressed.emit())
	tr_btns.add_child(_pause_btn)

	_bc_panel = _make_panel(Vector2.ZERO, Vector2(460, 96))
	_bc_panel.anchor_left = 0.5
	_bc_panel.anchor_right = 0.5
	_bc_panel.anchor_top = 1.0
	_bc_panel.anchor_bottom = 1.0
	_bc_panel.offset_left = -230
	_bc_panel.offset_right = 230
	_bc_panel.offset_top = -114
	_bc_panel.offset_bottom = -18
	root.add_child(_bc_panel)

	var bc_hbox := HBoxContainer.new()
	bc_hbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bc_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	bc_hbox.add_theme_constant_override("separation", 14)
	_bc_panel.add_child(bc_hbox)

	var gun_info := VBoxContainer.new()
	gun_info.alignment = BoxContainer.ALIGNMENT_CENTER
	bc_hbox.add_child(gun_info)
	_weapon_label = _make_label("AK47", 24, Color(1.0, 0.85, 0.35))
	_ammo_label = _make_label("30 / 120", 20, Color.WHITE)
	gun_info.add_child(_weapon_label)
	gun_info.add_child(_ammo_label)

	_reload_btn = Button.new()
	_reload_btn.text = "RELOAD"
	_reload_btn.custom_minimum_size = Vector2(92, 52)
	_reload_btn.pressed.connect(func() -> void: reload_pressed.emit())
	bc_hbox.add_child(_reload_btn)

	_swap_btn = Button.new()
	_swap_btn.text = "GUN ⇄"
	_swap_btn.custom_minimum_size = Vector2(92, 52)
	_swap_btn.pressed.connect(func() -> void: swap_weapon_pressed.emit())
	bc_hbox.add_child(_swap_btn)

	_medkit_btn = Button.new()
	_medkit_btn.text = "HEAL [2]"
	_medkit_btn.custom_minimum_size = Vector2(96, 52)
	_medkit_btn.pressed.connect(func() -> void: heal_pressed.emit())
	bc_hbox.add_child(_medkit_btn)

	_touch_layer = Control.new()
	_touch_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_touch_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_touch_layer)

	_stick_base = _make_circle(Vector2(176, 176), Color(0.08, 0.12, 0.18, 0.48), Color(1, 1, 1, 0.35))
	_touch_layer.add_child(_stick_base)

	_stick_knob = _make_circle(Vector2(76, 76), Color(1, 1, 1, 0.45), Color(1, 1, 1, 0.7))
	_stick_base.add_child(_stick_knob)
	_reset_stick()

	_fire_btn = _make_touch_btn(Vector2(130, 130), Vector2(-162, -172), "FIRE", Color(0.82, 0.14, 0.14, 0.78))
	_aim_btn = _make_touch_btn(Vector2(86, 86), Vector2(-286, -248), "SCOPE", Color(0.14, 0.42, 0.78, 0.75))
	_jump_btn = _make_touch_btn(Vector2(86, 86), Vector2(-286, -134), "JUMP", Color(0.14, 0.18, 0.28, 0.75))
	_touch_layer.add_child(_fire_btn)
	_touch_layer.add_child(_aim_btn)
	_touch_layer.add_child(_jump_btn)

	_end_overlay = ColorRect.new()
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.color = Color(0.03, 0.05, 0.08, 0.78)
	_end_overlay.visible = false
	root.add_child(_end_overlay)

	var end_vbox := VBoxContainer.new()
	end_vbox.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	end_vbox.offset_left = -240
	end_vbox.offset_right = 240
	end_vbox.offset_top = -140
	end_vbox.offset_bottom = 140
	end_vbox.alignment = BoxContainer.ALIGNMENT_CENTER
	end_vbox.add_theme_constant_override("separation", 16)
	_end_overlay.add_child(end_vbox)

	_end_title = _make_label("BOOYAH!", 52, Color(1.0, 0.85, 0.25))
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_vbox.add_child(_end_title)

	_end_stats = _make_label("Keraniganj · Eliminations: 0", 24, Color.WHITE)
	_end_stats.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end_vbox.add_child(_end_stats)

	var end_btns := HBoxContainer.new()
	end_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	end_btns.add_theme_constant_override("separation", 18)
	end_vbox.add_child(end_btns)

	var lobby_btn := Button.new()
	lobby_btn.text = "LOBBY"
	lobby_btn.custom_minimum_size = Vector2(180, 60)
	lobby_btn.add_theme_font_size_override("font_size", 22)
	lobby_btn.pressed.connect(func() -> void: lobby_pressed.emit())
	end_btns.add_child(lobby_btn)

	var replay_btn := Button.new()
	replay_btn.text = "PLAY AGAIN"
	replay_btn.custom_minimum_size = Vector2(200, 60)
	replay_btn.add_theme_font_size_override("font_size", 22)
	replay_btn.pressed.connect(func() -> void: restart_pressed.emit())
	end_btns.add_child(replay_btn)


func _make_panel(pos: Vector2, p_size: Vector2) -> Panel:
	var panel := Panel.new()
	panel.position = pos
	panel.size = p_size
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.08, 0.13, 0.72)
	sb.border_color = Color(1, 1, 1, 0.18)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(12)
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _make_circle(p_size: Vector2, fill: Color, border: Color) -> Panel:
	var panel := Panel.new()
	panel.size = p_size
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(int(p_size.x * 0.5))
	panel.add_theme_stylebox_override("panel", sb)
	return panel


func _make_touch_btn(p_size: Vector2, bottom_right_offset: Vector2, text: String, fill: Color) -> Panel:
	var panel := _make_circle(p_size, fill, Color(1, 1, 1, 0.45))
	panel.anchor_left = 1.0
	panel.anchor_right = 1.0
	panel.anchor_top = 1.0
	panel.anchor_bottom = 1.0
	panel.offset_left = bottom_right_offset.x
	panel.offset_top = bottom_right_offset.y
	panel.offset_right = bottom_right_offset.x + p_size.x
	panel.offset_bottom = bottom_right_offset.y + p_size.y
	var lbl := _make_label(text, 20, Color.WHITE)
	lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	panel.add_child(lbl)
	return panel


func _make_label(text: String, font_size: int, col: Color) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", col)
	return lbl


class _RadarView extends Control:
	var _hud: MobileHud

	func _init(hud: MobileHud) -> void:
		_hud = hud
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var center: Vector2 = size * 0.5
		var map_scale: float = (minf(size.x, size.y) * 0.45) / 52.0
		var z_offset := Vector2(
			_hud._radar_zone_center.x - _hud._radar_player_pos.x,
			_hud._radar_zone_center.z - _hud._radar_player_pos.z
		) * map_scale
		draw_arc(center + z_offset, maxf(4.0, _hud._radar_zone_radius * map_scale), 0.0, TAU, 36, Color(0.28, 0.78, 1.0, 0.9), 2.5)
		for ep in _hud._radar_enemy_positions:
			var rel := Vector2(ep.x - _hud._radar_player_pos.x, ep.z - _hud._radar_player_pos.z) * map_scale
			if rel.length() < minf(size.x, size.y) * 0.46:
				draw_circle(center + rel, 3.5, Color(1.0, 0.32, 0.26, 0.95))
		draw_circle(center, 4.5, Color(0.3, 1.0, 0.5))
