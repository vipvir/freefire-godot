class_name MatchHUD
extends CanvasLayer

signal eject_pressed()
signal open_chute_pressed()
signal switch_gun_pressed()
signal reload_pressed()
signal medkit_pressed()
signal bomb_pressed()
signal shield_pressed()
signal scope_toggled()
signal jump_pressed()
signal play_again_pressed()
signal return_lobby_pressed()
signal settings_applied_midmatch()

const BASE_CTRL_SIZES := {
	"joy": Vector2(140, 140),
	"fire": Vector2(108, 108),
	"scope": Vector2(78, 74),
	"jump": Vector2(78, 70),
	"bomb": Vector2(74, 70),
	"shield": Vector2(74, 70),
	"reload": Vector2(82, 46),
	"gun_switch": Vector2(92, 46),
	"heal": Vector2(86, 46),
}

var move_vec: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var is_firing_held: bool = false

var _alive_lbl: Label
var _kills_lbl: Label
var _hp_fill: ColorRect
var _armor_fill: ColorRect
var _phase_lbl: Label
var _feed_lbl: Label
var _feed_t: float = 0.0
var _gun_lbl: Label
var _ammo_lbl: Label

var _joy_panel: Panel
var _joy_knob: ColorRect
var _fire_btn: Button
var _scope_btn: Button
var _jump_btn: Button
var _bomb_btn: Button
var _shield_btn: Button
var _reload_btn: Button
var _switch_btn: Button
var _heal_btn: Button
var _set_btn: Button

var _eject_btn: Button
var _chute_btn: Button
var _crosshair: Control
var _combat_btns: Array[Control] = []
var _layout_widgets: Dictionary = {}

var _joy_touch_id: int = -1
var _joy_center: Vector2 = Vector2.ZERO
var _look_touch_id: int = -1
var _fire_touch_id: int = -1
var _fire_mouse_held: bool = false
var _mouse_look: bool = false

var _minimap: _MinimapView
var _end_overlay: Control
var _end_title: Label
var _end_sub: Label
var _settings_overlay: SettingsOverlay = null


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.ensure_loaded()
	_build_hud()
	_settings_overlay = SettingsOverlay.new()
	_settings_overlay.settings_changed.connect(func() -> void:
		apply_hud_layout()
		settings_applied_midmatch.emit()
	)
	add_child(_settings_overlay)
	get_viewport().size_changed.connect(apply_hud_layout)
	call_deferred("apply_hud_layout")


func _process(delta: float) -> void:
	if _feed_t > 0.0:
		_feed_t -= delta
		if _feed_t <= 0.0:
			_feed_lbl.visible = false

	# Keyboard movement fallback
	var kx: float = Input.get_axis("ui_left", "ui_right")
	var ky: float = Input.get_axis("ui_down", "ui_up")
	if Input.is_key_pressed(KEY_A): kx -= 1.0
	if Input.is_key_pressed(KEY_D): kx += 1.0
	if Input.is_key_pressed(KEY_W): ky += 1.0
	if Input.is_key_pressed(KEY_S): ky -= 1.0
	if _joy_touch_id == -1:
		move_vec = Vector2(clampf(kx, -1.0, 1.0), clampf(ky, -1.0, 1.0))


func _input(event: InputEvent) -> void:
	if _end_overlay.visible or (_settings_overlay != null and _settings_overlay.visible):
		_reset_touch_states()
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_SPACE:
			jump_pressed.emit()
		elif k.keycode == KEY_F:
			if _eject_btn.visible: eject_pressed.emit()
			elif _chute_btn.visible: open_chute_pressed.emit()
		elif k.keycode == KEY_R:
			reload_pressed.emit()
		elif k.keycode == KEY_Q:
			switch_gun_pressed.emit()
		elif k.keycode == KEY_G:
			bomb_pressed.emit()
		elif k.keycode == KEY_C:
			shield_pressed.emit()
		elif k.keycode == KEY_H:
			medkit_pressed.emit()

	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			# STRICT FIRE BUTTON HIT-TEST: bullets ONLY fire when pressing inside _fire_btn!
			if _fire_btn.visible and _fire_btn.get_global_rect().grow(6.0).has_point(t.position):
				_fire_touch_id = t.index
				is_firing_held = true
			elif _joy_panel.visible and _joy_panel.get_global_rect().grow(32.0).has_point(t.position) and _joy_touch_id == -1:
				_joy_touch_id = t.index
				_joy_center = _joy_panel.get_global_rect().get_center()
				_update_joystick(t.position)
			elif not _hits_button(t.position) and _look_touch_id == -1:
				_look_touch_id = t.index
		else:
			if t.index == _joy_touch_id:
				_joy_touch_id = -1
				move_vec = Vector2.ZERO
				_center_joy_knob()
			if t.index == _look_touch_id:
				_look_touch_id = -1
			if t.index == _fire_touch_id:
				_fire_touch_id = -1
				is_firing_held = (_fire_mouse_held and _fire_btn.visible)

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _joy_touch_id:
			_update_joystick(d.position)
		elif d.index == _look_touch_id:
			look_delta += d.relative

	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _fire_btn.visible and _fire_btn.get_global_rect().has_point(mb.position):
					_fire_mouse_held = true
					is_firing_held = true
				elif mb.device != -1 and not _hits_button(mb.position):
					_mouse_look = true
			else:
				_fire_mouse_held = false
				_mouse_look = false
				if _fire_touch_id == -1:
					is_firing_held = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT and mb.device != -1:
			_mouse_look = mb.pressed

	elif event is InputEventMouseMotion and _mouse_look and event.device != -1:
		var mm := event as InputEventMouseMotion
		look_delta += mm.relative


func _reset_touch_states() -> void:
	_joy_touch_id = -1
	_look_touch_id = -1
	_fire_touch_id = -1
	_fire_mouse_held = false
	_mouse_look = false
	is_firing_held = false
	move_vec = Vector2.ZERO
	_center_joy_knob()


func consume_look_delta() -> Vector2:
	var out: Vector2 = look_delta
	look_delta = Vector2.ZERO
	return out


func apply_hud_layout() -> void:
	GameState.ensure_loaded()
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_sz: Vector2 = vp.get_visible_rect().size
	if vp_sz.x < 10.0 or vp_sz.y < 10.0:
		return
	for bid in _layout_widgets.keys():
		var ctrl := _layout_widgets[bid] as Control
		var cfg: Dictionary = GameState.hud_layout.get(bid, {})
		if ctrl == null or cfg.is_empty():
			continue
		var base_sz: Vector2 = BASE_CTRL_SIZES.get(bid, Vector2(74, 70)) as Vector2
		var sc: float = clampf(float(cfg.get("scale", 1.0)), 0.65, 1.60)
		var al: float = clampf(float(cfg.get("alpha", 0.90)), 0.35, 1.00)
		var nx: float = clampf(float(cfg.get("nx", 0.5)), 0.04, 0.96)
		var ny: float = clampf(float(cfg.get("ny", 0.5)), 0.14, 0.94)
		var sz: Vector2 = base_sz * sc
		ctrl.anchor_left = 0.0
		ctrl.anchor_right = 0.0
		ctrl.anchor_top = 0.0
		ctrl.anchor_bottom = 0.0
		ctrl.size = sz
		ctrl.position = Vector2(nx * vp_sz.x - sz.x * 0.5, ny * vp_sz.y - sz.y * 0.5)
		ctrl.modulate.a = al
	_center_joy_knob()


func _center_joy_knob() -> void:
	if _joy_panel != null and _joy_knob != null:
		var sc: float = _joy_panel.size.x / 140.0
		_joy_knob.size = Vector2(48.0, 48.0) * sc
		_joy_knob.position = (_joy_panel.size - _joy_knob.size) * 0.5


func _update_joystick(pos: Vector2) -> void:
	var delta_v: Vector2 = pos - _joy_center
	var max_r: float = maxf(24.0, _joy_panel.size.x * 0.37)
	if delta_v.length() > max_r:
		delta_v = delta_v.normalized() * max_r
	_joy_knob.position = (_joy_panel.size - _joy_knob.size) * 0.5 + delta_v
	move_vec = Vector2(delta_v.x / max_r, -delta_v.y / max_r)


func _hits_button(pos: Vector2) -> bool:
	for ctrl in _combat_btns:
		if ctrl != null and ctrl.visible and ctrl.get_global_rect().has_point(pos):
			return true
	if _joy_panel != null and _joy_panel.visible and _joy_panel.get_global_rect().has_point(pos):
		return true
	if _set_btn != null and _set_btn.visible and _set_btn.get_global_rect().has_point(pos):
		return true
	if _eject_btn != null and _eject_btn.visible and _eject_btn.get_global_rect().has_point(pos):
		return true
	if _chute_btn != null and _chute_btn.visible and _chute_btn.get_global_rect().has_point(pos):
		return true
	return false


func show_kill_feed(msg: String) -> void:
	_feed_lbl.text = msg
	_feed_lbl.visible = true
	_feed_t = 3.0


func update_hud(player: FighterActor, alive_cnt: int, phase_banner: String, p_phase: FighterActor.Phase, zone_c: Vector2, zone_r: float, next_c: Vector2, next_r: float, plane_pos: Vector3, bots: Array) -> void:
	_alive_lbl.text = "%d ALIVE" % alive_cnt
	if player != null:
		_kills_lbl.text = "%d KILLS" % player.kills
		_hp_fill.size.x = 186.0 * clampf(player.hp / player.max_hp, 0.0, 1.0)
		_armor_fill.size.x = 186.0 * clampf(player.armor / 100.0, 0.0, 1.0)
		var st: Dictionary = FighterActor.WEAPON_STATS.get(player.weapon_id, {})
		_gun_lbl.text = str(st.get("name", player.weapon_id.to_upper()))
		if bool(st.get("melee", false)):
			_ammo_lbl.text = "MELEE (NO AMMO)"
		elif player.reload_timer > 0.0:
			_ammo_lbl.text = "RELOADING..."
		else:
			_ammo_lbl.text = "%d / %d" % [player.ammo_in_mag, player.reserve_ammo]
		_heal_btn.text = "HEAL [%d]" % player.medkits
		_bomb_btn.text = "BOMB\n[%d]" % player.bombs
		_shield_btn.text = "SHIELD\n[%d]" % player.shields
		_switch_btn.text = "GUN ⇄" if player.has_any_gun() else "HAND/KNIFE\nJHARU"

		_minimap.update_data(player.global_position, player.yaw, zone_c, zone_r, next_c, next_r, plane_pos, p_phase == FighterActor.Phase.PLANE, bots)

	_phase_lbl.text = phase_banner
	var in_plane: bool = (p_phase == FighterActor.Phase.PLANE)
	var in_skydive: bool = (p_phase == FighterActor.Phase.SKYDIVE)
	var can_combat: bool = (p_phase == FighterActor.Phase.WARMUP or p_phase == FighterActor.Phase.GROUND)
	if not can_combat:
		_fire_touch_id = -1
		_fire_mouse_held = false
		is_firing_held = false
	_eject_btn.visible = in_plane
	_chute_btn.visible = in_skydive
	_crosshair.visible = can_combat
	_joy_panel.visible = not in_plane
	for cb in _combat_btns:
		cb.visible = can_combat


func show_end_screen(won: bool, rank: int, kills: int) -> void:
	_reset_touch_states()
	_end_overlay.visible = true
	_end_title.text = "BOOYAH! #1 KERANIGANJ" if won else "ELIMINATED · #%d" % rank
	_end_title.add_theme_color_override("font_color", Color(1.0, 0.82, 0.22) if won else Color(1.0, 0.36, 0.36))
	_end_sub.text = "TOTAL ELIMINATIONS: %d   |   MAP: KERANIGANJ" % kills


func _build_hud() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# Top-Left Status Panel
	var tl := Panel.new()
	tl.position = Vector2(20, 16)
	tl.size = Vector2(260, 102)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.82), Color(1.0, 0.74, 0.18, 0.8)))
	root.add_child(tl)

	_alive_lbl = _lbl("50 ALIVE", 20, Color(1.0, 0.84, 0.28))
	_alive_lbl.position = Vector2(14, 8)
	tl.add_child(_alive_lbl)
	_kills_lbl = _lbl("0 KILLS", 18, Color(0.55, 0.92, 1.0))
	_kills_lbl.position = Vector2(142, 10)
	tl.add_child(_kills_lbl)

	tl.add_child(_at(_lbl("HP", 13, Color.WHITE), Vector2(14, 42)))
	var hp_bg := ColorRect.new(); hp_bg.color = Color(0.18, 0.22, 0.28); hp_bg.position = Vector2(56, 44); hp_bg.size = Vector2(186, 12); tl.add_child(hp_bg)
	_hp_fill = ColorRect.new(); _hp_fill.color = Color(0.24, 0.88, 0.42); _hp_fill.size = Vector2(186, 12); hp_bg.add_child(_hp_fill)

	tl.add_child(_at(_lbl("ARM", 12, Color(0.75, 0.85, 1.0)), Vector2(14, 68)))
	var arm_bg := ColorRect.new(); arm_bg.color = Color(0.18, 0.22, 0.28); arm_bg.position = Vector2(56, 70); arm_bg.size = Vector2(186, 8); tl.add_child(arm_bg)
	_armor_fill = ColorRect.new(); _armor_fill.color = Color(0.30, 0.74, 1.0); _armor_fill.size = Vector2(0, 8); arm_bg.add_child(_armor_fill)

	# In-match Settings Quick Button beside status card
	_set_btn = _hud_btn("SET", Vector2(288, 16), Vector2(62, 42), Color(0.14, 0.20, 0.30, 0.92), func() -> void:
		if _settings_overlay != null:
			_settings_overlay.open_settings("controls")
	)
	_set_btn.focus_mode = Control.FOCUS_NONE
	root.add_child(_set_btn)

	# Top-Center Phase Banner & Kill Feed
	var tc := Panel.new()
	tc.anchor_left = 0.5; tc.anchor_right = 0.5
	tc.offset_left = -220; tc.offset_right = 220; tc.offset_top = 16; tc.offset_bottom = 60
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tc.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.84), Color(0.32, 0.78, 1.0, 0.75)))
	root.add_child(tc)
	_phase_lbl = _lbl("WARMUP ISLAND · 10s", 17, Color.WHITE)
	_phase_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_phase_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_phase_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tc.add_child(_phase_lbl)

	_feed_lbl = _lbl("", 16, Color(1.0, 0.82, 0.34))
	_feed_lbl.anchor_left = 0.5; _feed_lbl.anchor_right = 0.5
	_feed_lbl.offset_left = -260; _feed_lbl.offset_right = 260; _feed_lbl.offset_top = 68; _feed_lbl.offset_bottom = 96
	_feed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feed_lbl.visible = false
	root.add_child(_feed_lbl)

	# Top-Right Minimap
	var map_box := Panel.new()
	map_box.anchor_left = 1.0; map_box.anchor_right = 1.0
	map_box.offset_left = -194; map_box.offset_right = -18; map_box.offset_top = 16; map_box.offset_bottom = 192
	map_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	map_box.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.88), Color(1.0, 0.74, 0.22, 0.8)))
	root.add_child(map_box)
	_minimap = _MinimapView.new()
	_minimap.position = Vector2(6, 6); _minimap.size = Vector2(164, 164)
	map_box.add_child(_minimap)

	# Center Crosshair
	_crosshair = Control.new()
	_crosshair.anchor_left = 0.5; _crosshair.anchor_top = 0.5
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_crosshair)
	for pt in [Vector2(-12, -1), Vector2(4, -1), Vector2(-1, -12), Vector2(-1, 4)]:
		var line := ColorRect.new()
		line.color = Color(1.0, 1.0, 1.0, 0.90)
		line.position = pt
		line.size = Vector2(8, 2) if absf(pt.y) < 3 else Vector2(2, 8)
		_crosshair.add_child(line)

	# Bottom-Center Compact Weapon Status Readout
	var w_bar := Panel.new()
	w_bar.anchor_left = 0.5; w_bar.anchor_right = 0.5; w_bar.anchor_top = 1.0; w_bar.anchor_bottom = 1.0
	w_bar.offset_left = -140; w_bar.offset_right = 140; w_bar.offset_top = -74; w_bar.offset_bottom = -14
	w_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.84), Color(1.0, 0.74, 0.18, 0.8)))
	root.add_child(w_bar)
	_gun_lbl = _lbl("BARE HANDS", 17, Color(1.0, 0.82, 0.24))
	_gun_lbl.position = Vector2(12, 6); _gun_lbl.size = Vector2(256, 24)
	_gun_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_bar.add_child(_gun_lbl)
	_ammo_lbl = _lbl("MELEE", 14, Color.WHITE)
	_ammo_lbl.position = Vector2(12, 32); _ammo_lbl.size = Vector2(256, 20)
	_ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_bar.add_child(_ammo_lbl)

	# Floating Movable & Scalable Action Controls (Driven by GameState.hud_layout)
	_joy_panel = Panel.new()
	_joy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var j_sb := StyleBoxFlat.new()
	j_sb.bg_color = Color(0.10, 0.14, 0.22, 0.52)
	j_sb.border_color = Color(1.0, 1.0, 1.0, 0.35)
	j_sb.set_border_width_all(2)
	j_sb.set_corner_radius_all(80)
	_joy_panel.add_theme_stylebox_override("panel", j_sb)
	root.add_child(_joy_panel)
	_joy_knob = ColorRect.new()
	_joy_knob.color = Color(1.0, 0.80, 0.24, 0.85)
	_joy_knob.size = Vector2(48, 48)
	_joy_panel.add_child(_joy_knob)

	# Dedicated FIRE button: MOUSE_FILTER_IGNORE so touch hits are handled strictly in _input(ScreenTouch/Mouse)!
	_fire_btn = Button.new()
	_fire_btn.text = "FIRE"
	_fire_btn.focus_mode = Control.FOCUS_NONE
	_fire_btn.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fire_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.86, 0.16, 0.16, 0.94), Color(1.0, 0.72, 0.30)))
	_fire_btn.add_theme_font_size_override("font_size", 21)
	root.add_child(_fire_btn)

	_scope_btn = _action_btn("SCOPE", Color(0.14, 0.42, 0.78, 0.90), Color(0.55, 0.86, 1.0), func() -> void: scope_toggled.emit())
	_jump_btn = _action_btn("JUMP", Color(0.18, 0.24, 0.34, 0.90), Color(0.75, 0.85, 1.0), func() -> void: jump_pressed.emit())
	_bomb_btn = _action_btn("BOMB\n[2]", Color(0.88, 0.42, 0.10, 0.92), Color(1.0, 0.84, 0.42), func() -> void: bomb_pressed.emit())
	_shield_btn = _action_btn("SHIELD\n[2]", Color(0.10, 0.60, 0.86, 0.92), Color(0.65, 0.95, 1.0), func() -> void: shield_pressed.emit())
	_reload_btn = _action_btn("RELOAD", Color(0.16, 0.22, 0.34, 0.90), Color(0.95, 0.76, 0.22), func() -> void: reload_pressed.emit())
	_switch_btn = _action_btn("GUN ⇄", Color(0.24, 0.34, 0.52, 0.92), Color(0.65, 0.85, 1.0), func() -> void: switch_gun_pressed.emit())
	_heal_btn = _action_btn("HEAL [2]", Color(0.16, 0.52, 0.26, 0.92), Color(0.55, 1.0, 0.70), func() -> void: medkit_pressed.emit())

	for btn in [_scope_btn, _jump_btn, _bomb_btn, _shield_btn, _reload_btn, _switch_btn, _heal_btn]:
		root.add_child(btn)

	_combat_btns.append_array([_fire_btn, _scope_btn, _jump_btn, _bomb_btn, _shield_btn, _reload_btn, _switch_btn, _heal_btn])
	_layout_widgets = {
		"joy": _joy_panel,
		"fire": _fire_btn,
		"scope": _scope_btn,
		"jump": _jump_btn,
		"bomb": _bomb_btn,
		"shield": _shield_btn,
		"reload": _reload_btn,
		"gun_switch": _switch_btn,
		"heal": _heal_btn,
	}

	# Contextual Plane EJECT & Skydive OPEN PARACHUTE Buttons
	_eject_btn = Button.new()
	_eject_btn.text = "JUMP / EJECT"
	_eject_btn.focus_mode = Control.FOCUS_NONE
	_eject_btn.anchor_left = 1.0; _eject_btn.anchor_right = 1.0; _eject_btn.anchor_top = 1.0; _eject_btn.anchor_bottom = 1.0
	_eject_btn.offset_left = -246; _eject_btn.offset_right = -28; _eject_btn.offset_top = -150; _eject_btn.offset_bottom = -64
	_eject_btn.add_theme_stylebox_override("normal", _panel_style(Color(1.0, 0.74, 0.08), Color.WHITE))
	_eject_btn.add_theme_color_override("font_color", Color(0.08, 0.08, 0.10))
	_eject_btn.add_theme_font_size_override("font_size", 24)
	_eject_btn.pressed.connect(func() -> void: eject_pressed.emit())
	_eject_btn.visible = false
	root.add_child(_eject_btn)

	_chute_btn = Button.new()
	_chute_btn.text = "OPEN PARACHUTE"
	_chute_btn.focus_mode = Control.FOCUS_NONE
	_chute_btn.anchor_left = 1.0; _chute_btn.anchor_right = 1.0; _chute_btn.anchor_top = 1.0; _chute_btn.anchor_bottom = 1.0
	_chute_btn.offset_left = -256; _chute_btn.offset_right = -28; _chute_btn.offset_top = -150; _chute_btn.offset_bottom = -64
	_chute_btn.add_theme_stylebox_override("normal", _panel_style(Color(0.14, 0.62, 0.92), Color.WHITE))
	_chute_btn.add_theme_font_size_override("font_size", 20)
	_chute_btn.pressed.connect(func() -> void: open_chute_pressed.emit())
	_chute_btn.visible = false
	root.add_child(_chute_btn)

	# End-of-Match Overlay
	_end_overlay = Panel.new()
	_end_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_end_overlay.add_theme_stylebox_override("panel", _panel_style(Color(0.03, 0.05, 0.10, 0.86), Color(1.0, 0.76, 0.18)))
	_end_overlay.visible = false
	root.add_child(_end_overlay)

	_end_title = _lbl("BOOYAH!", 46, Color(1.0, 0.82, 0.22))
	_end_title.anchor_left = 0.5; _end_title.anchor_right = 0.5; _end_title.anchor_top = 0.32
	_end_title.offset_left = -360; _end_title.offset_right = 360; _end_title.offset_bottom = 64
	_end_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_overlay.add_child(_end_title)

	_end_sub = _lbl("KILLS: 0", 22, Color.WHITE)
	_end_sub.anchor_left = 0.5; _end_sub.anchor_right = 0.5; _end_sub.anchor_top = 0.45
	_end_sub.offset_left = -360; _end_sub.offset_right = 360; _end_sub.offset_bottom = 40
	_end_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_end_overlay.add_child(_end_sub)

	var again_b := _hud_btn("PLAY AGAIN", Vector2.ZERO, Vector2(210, 58), Color(1.0, 0.74, 0.10), func() -> void: play_again_pressed.emit())
	again_b.add_theme_color_override("font_color", Color.BLACK)
	again_b.anchor_left = 0.5; again_b.anchor_right = 0.5; again_b.anchor_top = 0.60
	again_b.offset_left = -225; again_b.offset_right = -15; again_b.offset_bottom = 58
	_end_overlay.add_child(again_b)

	var lob_b := _hud_btn("RETURN TO LOBBY", Vector2.ZERO, Vector2(210, 58), Color(0.18, 0.28, 0.44), func() -> void: return_lobby_pressed.emit())
	lob_b.anchor_left = 0.5; lob_b.anchor_right = 0.5; lob_b.anchor_top = 0.60
	lob_b.offset_left = 15; lob_b.offset_right = 225; lob_b.offset_bottom = 58
	_end_overlay.add_child(lob_b)


func _action_btn(txt: String, bg: Color, border_col: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _panel_style(bg, border_col))
	b.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.12), border_col))
	b.add_theme_stylebox_override("pressed", _panel_style(bg.darkened(0.15), Color.WHITE))
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	return b


func _hud_btn(txt: String, pos: Vector2, sz: Vector2, bg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt; b.position = pos; b.size = sz
	b.focus_mode = Control.FOCUS_NONE
	b.add_theme_stylebox_override("normal", _panel_style(bg, Color(1.0, 1.0, 1.0, 0.35)))
	b.add_theme_font_size_override("font_size", 14)
	b.pressed.connect(cb)
	return b


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _at(ctrl: Control, pos: Vector2) -> Control:
	ctrl.position = pos
	return ctrl


func _panel_style(bg: Color, br: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = br
	sb.set_border_width_all(2); sb.set_corner_radius_all(8)
	return sb


class _MinimapView extends Control:
	var p_pos := Vector3.ZERO
	var p_yaw: float = 0.0
	var z_c := Vector2.ZERO
	var z_r: float = 140.0
	var n_c := Vector2.ZERO
	var n_r: float = 90.0
	var pl_pos := Vector3.ZERO
	var in_plane: bool = false
	var enemies: Array[Vector2] = []

	func update_data(pp: Vector3, py: float, zc: Vector2, zr: float, nc: Vector2, nr: float, plane_p: Vector3, ip: bool, bots: Array) -> void:
		p_pos = pp; p_yaw = py; z_c = zc; z_r = zr; n_c = nc; n_r = nr; pl_pos = plane_p; in_plane = ip
		enemies.clear()
		for b in bots:
			if b is FighterActor and (b as FighterActor).phase == FighterActor.Phase.GROUND:
				var bp: Vector3 = (b as FighterActor).global_position
				if pp.distance_to(bp) < 55.0:
					enemies.append(Vector2(bp.x, bp.z))
		queue_redraw()

	func _to_map(wx: float, wz: float) -> Vector2:
		var half: float = KeraniganjMap.MAP_HALF
		return Vector2((wx + half) / (half * 2.0) * size.x, (wz + half) / (half * 2.0) * size.y)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.24, 0.16, 0.95))
		# River band at South
		var r_y: float = _to_map(0.0, 118.0).y
		draw_rect(Rect2(Vector2(0, r_y), Vector2(size.x, size.y - r_y)), Color(0.12, 0.36, 0.56))
		# Crossroads
		var mid: Vector2 = size * 0.5
		draw_line(Vector2(mid.x, 0), Vector2(mid.x, size.y), Color(0.28, 0.30, 0.34), 4.0)
		draw_line(Vector2(0, mid.y), Vector2(size.x, mid.y), Color(0.28, 0.30, 0.34), 4.0)

		var sc: float = size.x / (KeraniganjMap.MAP_HALF * 2.0)
		draw_arc(_to_map(z_c.x, z_c.y), z_r * sc, 0.0, TAU, 40, Color(0.24, 0.65, 1.0, 0.9), 2.0)
		draw_arc(_to_map(n_c.x, n_c.y), n_r * sc, 0.0, TAU, 36, Color(1.0, 1.0, 1.0, 0.75), 1.5)

		for e in enemies:
			draw_circle(_to_map(e.x, e.y), 2.5, Color(1.0, 0.25, 0.25))

		if in_plane:
			draw_line(_to_map(-120.0, -120.0), _to_map(120.0, 110.0), Color(1.0, 0.85, 0.25, 0.65), 1.5)
			draw_circle(_to_map(pl_pos.x, pl_pos.z), 5.0, Color(1.0, 0.85, 0.15))
		else:
			var pm: Vector2 = _to_map(p_pos.x, p_pos.z).clamp(Vector2(4, 4), size - Vector2(4, 4))
			draw_circle(pm, 4.5, Color(0.2, 1.0, 0.4))
			var dir_v := Vector2(sin(p_yaw), cos(p_yaw)) * 8.0
			draw_line(pm, pm + dir_v, Color.WHITE, 2.0)
