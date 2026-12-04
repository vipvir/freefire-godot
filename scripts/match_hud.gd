class_name MatchHUD
extends CanvasLayer

signal eject_pressed()
signal open_chute_pressed()
signal switch_gun_pressed()
signal reload_pressed()
signal medkit_pressed()
signal consume_pressed(kind: String)
signal bomb_pressed()
signal bomb_cycle_pressed()
signal shield_pressed()
signal scope_toggled()
signal jump_pressed()
signal crouch_pressed()
signal drive_pressed()
signal map_marker_changed(active: bool, world_pos: Vector2)
signal play_again_pressed()
signal return_lobby_pressed()
signal settings_applied_midmatch()

const BASE_CTRL_SIZES := {
	"joy": Vector2(144, 144),
	"fire": Vector2(114, 114),
	"scope": Vector2(78, 78),
	"jump": Vector2(74, 74),
	"crouch": Vector2(70, 70),
	"bomb": Vector2(74, 74),
	"shield": Vector2(74, 74),
	"reload": Vector2(70, 70),
	"gun_switch": Vector2(80, 80),
	"heal": Vector2(72, 72),
	"bag": Vector2(68, 68),
}

var move_vec: Vector2 = Vector2.ZERO
var look_delta: Vector2 = Vector2.ZERO
var is_firing_held: bool = false

var _alive_lbl: Label
var _kills_lbl: Label
var _hp_fill: ColorRect
var _hp_val_lbl: Label
var _armor_fill: ColorRect
var _buff_lbl: Label
var _phase_lbl: Label
var _feed_lbl: Label
var _feed_t: float = 0.0
var _minimap_tick: int = 0
var _gun_lbl: Label
var _ammo_lbl: Label

var _joy_panel: Control
var _joy_knob: Control
var _fire_pad: _RoundPad
var _scope_pad: _RoundPad
var _jump_pad: _RoundPad
var _crouch_pad: _RoundPad
var _bomb_pad: _RoundPad
var _bomb_cyc_pad: _RoundPad
var _shield_pad: _RoundPad
var _reload_pad: _RoundPad
var _switch_pad: _RoundPad
var _heal_pad: _RoundPad
var _bag_pad: _RoundPad
var _drive_pad: _RoundPad
var _set_pad: _RoundPad
var _eject_pad: _RoundPad
var _chute_pad: _RoundPad
var _item_pads: Dictionary = {}

var _crosshair: _CrosshairView
var _scope_overlay: Control
var _hud_root: Control = null
var _dmg_vignette: ColorRect = null
var _dmg_vig_t: float = 0.0
var _combat_pads: Array[_RoundPad] = []
var _all_tap_pads: Array[_RoundPad] = []
var _layout_widgets: Dictionary = {}

# Pure per-finger multi-touch registry: finger_index -> {"role": String, "pad": _RoundPad}
var _touches: Dictionary = {}
var _joy_center: Vector2 = Vector2.ZERO
var _joy_home_pos: Vector2 = Vector2.ZERO
var _fire_mouse_held: bool = false
var _mouse_look: bool = false

var _minimap_box: Panel
var _minimap: _MinimapView
var _map_modal: Control
var _big_map: _BigMapCanvas
var _bag_modal: Control
var _bag_list: VBoxContainer
var _bag_hdr: Label
var _cached_player: FighterActor = null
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
	if _dmg_vignette != null and _dmg_vig_t > 0.0:
		_dmg_vig_t = maxf(0.0, _dmg_vig_t - delta * 2.4)
		_dmg_vignette.modulate.a = _dmg_vig_t
		if _dmg_vig_t <= 0.0:
			_dmg_vignette.visible = false
	if _feed_t > 0.0:
		_feed_t -= delta
		if _feed_t <= 0.0:
			_feed_lbl.visible = false

	# Keyboard fallback when joystick is idle
	if not _has_touch_role("joy"):
		var kx: float = Input.get_axis("ui_left", "ui_right")
		var ky: float = Input.get_axis("ui_down", "ui_up")
		if Input.is_key_pressed(KEY_A): kx -= 1.0
		if Input.is_key_pressed(KEY_D): kx += 1.0
		if Input.is_key_pressed(KEY_W): ky += 1.0
		if Input.is_key_pressed(KEY_S): ky -= 1.0
		move_vec = Vector2(clampf(kx, -1.0, 1.0), clampf(ky, -1.0, 1.0))


func _has_touch_role(role_name: String) -> bool:
	for k in _touches.keys():
		if str((_touches[k] as Dictionary).get("role", "")) == role_name:
			return true
	return false


func _input(event: InputEvent) -> void:
	if _end_overlay.visible or (_settings_overlay != null and _settings_overlay.visible) or (_map_modal != null and _map_modal.visible) or (_bag_modal != null and _bag_modal.visible):
		_reset_touch_states()
		return

	# Tap top-right Minimap to expand Interactive Map (Zoom / Mark Favorites / Place Details!)
	if event is InputEventScreenTouch and (event as InputEventScreenTouch).pressed:
		if _minimap_box != null and _minimap_box.get_global_rect().has_point((event as InputEventScreenTouch).position):
			_open_full_map()
			get_viewport().set_input_as_handled()
			return
	elif event is InputEventMouseButton and event.device != -1 and (event as InputEventMouseButton).pressed and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
		if _minimap_box != null and _minimap_box.get_global_rect().has_point((event as InputEventMouseButton).position):
			_open_full_map()
			get_viewport().set_input_as_handled()
			return

	if event is InputEventKey and event.pressed and not event.echo:
		var k := event as InputEventKey
		if k.keycode == KEY_SPACE:
			jump_pressed.emit()
		elif k.keycode == KEY_Z:
			crouch_pressed.emit()
		elif k.keycode == KEY_F:
			if _eject_pad.visible: eject_pressed.emit()
			elif _chute_pad.visible: open_chute_pressed.emit()
		elif k.keycode == KEY_R:
			reload_pressed.emit()
		elif k.keycode == KEY_Q:
			switch_gun_pressed.emit()
		elif k.keycode == KEY_G:
			bomb_pressed.emit()
		elif k.keycode == KEY_B:
			bomb_cycle_pressed.emit()
		elif k.keycode == KEY_C:
			shield_pressed.emit()
		elif k.keycode == KEY_H:
			medkit_pressed.emit()
		elif k.keycode == KEY_E:
			if _drive_pad != null and _drive_pad.visible: drive_pressed.emit()
		elif k.keycode == KEY_M:
			_open_full_map()
		elif k.keycode == KEY_TAB:
			_open_bag_modal()

	# Pure multi-touch finger-index routing: Dynamic Left Joystick + Right Swipe + Drag-Fire + Claw Pads!
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		var vp_sz: Vector2 = get_viewport().get_visible_rect().size
		if t.pressed:
			# 1. FIRE pad (strict hit-test, supports hold + drag-aim!)
			if _fire_pad.visible and _fire_pad.hits_point(t.position, 12.0) and not _has_touch_role("fire"):
				_touches[t.index] = {"role": "fire", "pad": _fire_pad}
				_fire_pad.set_down(true)
				is_firing_held = true
			else:
				# 2. Any circular tactical/action pad first (works even while walking & firing!)
				var hit_pad: _RoundPad = _find_hit_pad(t.position)
				if hit_pad != null:
					_touches[t.index] = {"role": "btn", "pad": hit_pad}
					hit_pad.set_down(true)
					hit_pad.trigger()
				# 3. Dynamic Floating Left Joystick across lower-left screen zone (NEVER hijacks camera look!)
				elif _joy_panel.visible and t.position.x < vp_sz.x * 0.40 and t.position.y > vp_sz.y * 0.22 and not _has_touch_role("joy"):
					_touches[t.index] = {"role": "joy", "pad": null}
					var jpos: Vector2 = t.position
					_joy_panel.position = jpos - _joy_panel.size * 0.5
					_joy_center = jpos
					_update_joystick(t.position)
				elif not _has_touch_role("look"):
					# 4. Right side / empty screen -> smooth 60 FPS Camera Swipe
					_touches[t.index] = {"role": "look", "pad": null}
		else:
			if _touches.has(t.index):
				var entry: Dictionary = _touches[t.index]
				var role: String = str(entry.get("role", ""))
				var pad: _RoundPad = entry.get("pad") as _RoundPad
				_touches.erase(t.index)
				if role == "joy":
					move_vec = Vector2.ZERO
					_joy_panel.position = _joy_home_pos
					_center_joy_knob()
				elif role == "fire":
					if pad != null:
						pad.set_down(false)
					is_firing_held = _fire_mouse_held and _fire_pad.visible
				elif role == "btn" and pad != null:
					pad.set_down(false)

	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if _touches.has(d.index):
			var role: String = str((_touches[d.index] as Dictionary).get("role", ""))
			if role == "joy":
				_update_joystick(d.position)
			elif role == "fire":
				var rel_f: Vector2 = d.relative.clamp(Vector2(-85.0, -85.0), Vector2(85.0, 85.0))
				if rel_f.length_squared() > 0.015:
					look_delta += Vector2(rel_f.x * 1.0, rel_f.y * 1.18)
			elif role == "look":
				var rel_l: Vector2 = d.relative.clamp(Vector2(-85.0, -85.0), Vector2(85.0, 85.0))
				if rel_l.length_squared() > 0.015:
					look_delta += rel_l

	# Ignore touch-emulated synthetic mouse events (device == -1) so multi-touch NEVER collides!
	elif event is InputEventMouseButton and event.device != -1:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed:
				if _fire_pad.visible and _fire_pad.hits_point(mb.position, 6.0):
					_fire_mouse_held = true
					_fire_pad.set_down(true)
					is_firing_held = true
				else:
					var hp: _RoundPad = _find_hit_pad(mb.position)
					if hp != null:
						hp.set_down(true)
						hp.trigger()
					else:
						_mouse_look = true
			else:
				_fire_mouse_held = false
				_fire_pad.set_down(false)
				_mouse_look = false
				for p in _all_tap_pads:
					p.set_down(false)
				if not _has_touch_role("fire"):
					is_firing_held = false
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			_mouse_look = mb.pressed

	elif event is InputEventMouseMotion and event.device != -1 and (_mouse_look or _fire_mouse_held):
		var mm := event as InputEventMouseMotion
		look_delta += mm.relative


func _find_hit_pad(pos: Vector2) -> _RoundPad:
	for p in _all_tap_pads:
		if p != null and p.visible and p != _fire_pad and p.hits_point(pos, 6.0):
			return p
	return null


func _joy_hits_point(pos: Vector2, pad: float) -> bool:
	var r := _joy_panel.get_global_rect()
	return pos.distance_to(r.get_center()) <= (maxf(r.size.x, r.size.y) * 0.5 + pad)


func _reset_touch_states() -> void:
	_touches.clear()
	_fire_mouse_held = false
	_mouse_look = false
	is_firing_held = false
	move_vec = Vector2.ZERO
	if _fire_pad != null:
		_fire_pad.set_down(false)
	for p in _all_tap_pads:
		if p != null:
			p.set_down(false)
	_center_joy_knob()


func consume_look_delta() -> Vector2:
	var out: Vector2 = look_delta
	look_delta = Vector2.ZERO
	return out


func flash_hit_marker(is_headshot: bool) -> void:
	if _crosshair != null:
		_crosshair.trigger_hit(is_headshot)


func flash_damage_vignette() -> void:
	if _dmg_vignette != null:
		_dmg_vig_t = 0.52
		_dmg_vignette.modulate.a = 0.52
		_dmg_vignette.visible = true


func set_scoped_visual(scoped: bool) -> void:
	if _scope_overlay != null:
		_scope_overlay.visible = scoped
	if _crosshair != null:
		_crosshair.set_scoped(scoped)


func set_crosshair_bloom(b: float) -> void:
	if _crosshair != null:
		_crosshair.set_bloom(b)


func set_target_reticle(zone: int, dist: float) -> void:
	if _crosshair != null:
		_crosshair.set_target_state(zone, dist)


func set_reload_progress(frac: float) -> void:
	if _crosshair != null:
		_crosshair.set_reload_frac(frac)


func apply_hud_layout() -> void:
	GameState.ensure_loaded()
	var vp: Viewport = get_viewport()
	if vp == null:
		return
	var vp_sz: Vector2 = _hud_root.size if _hud_root != null else vp.get_visible_rect().size
	if vp_sz.x < 10.0 or vp_sz.y < 10.0:
		return
	for bid in _layout_widgets.keys():
		var ctrl := _layout_widgets[bid] as Control
		var cfg: Dictionary = GameState.hud_layout.get(bid, {})
		if ctrl == null or cfg.is_empty():
			continue
		var base_sz: Vector2 = BASE_CTRL_SIZES.get(bid, Vector2(74, 74)) as Vector2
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
	if _bomb_pad != null and _bomb_cyc_pad != null:
		_bomb_cyc_pad.position = _bomb_pad.position + Vector2(_bomb_pad.size.x * 0.5 - 23.0, -50.0)
	if _joy_panel != null:
		_joy_home_pos = _joy_panel.position
	_center_joy_knob()


func _center_joy_knob() -> void:
	if _joy_panel != null and _joy_knob != null:
		var sc: float = _joy_panel.size.x / 144.0
		_joy_knob.size = Vector2(54.0, 54.0) * sc
		_joy_knob.position = (_joy_panel.size - _joy_knob.size) * 0.5


func _update_joystick(pos: Vector2) -> void:
	var delta_v: Vector2 = pos - _joy_center
	var max_r: float = maxf(24.0, _joy_panel.size.x * 0.36)
	if delta_v.length() > max_r:
		delta_v = delta_v.normalized() * max_r
	_joy_knob.position = (_joy_panel.size - _joy_knob.size) * 0.5 + delta_v
	move_vec = Vector2(delta_v.x / max_r, -delta_v.y / max_r)


func show_kill_feed(msg: String) -> void:
	_feed_lbl.text = msg
	_feed_lbl.visible = true
	_feed_t = 3.0


func update_hud(player: FighterActor, alive_cnt: int, phase_banner: String, p_phase: FighterActor.Phase, zone_c: Vector2, zone_r: float, next_c: Vector2, next_r: float, plane_pos: Vector3, bots: Array, vehicles: Array = [], near_vehicle: VehicleActor = null, marker_active: bool = false, marker_pos: Vector2 = Vector2.ZERO) -> void:
	_cached_player = player
	_alive_lbl.text = "%d ALIVE" % alive_cnt
	if player != null:
		_kills_lbl.text = "%d KILLS" % player.kills
		_hp_fill.size.x = 186.0 * clampf(player.hp / player.max_hp, 0.0, 1.0)
		_hp_val_lbl.text = "%d/%d" % [ceili(player.hp), int(player.max_hp)]
		_armor_fill.size.x = 186.0 * clampf(player.armor / 100.0, 0.0, 1.0)

		if player.dmg_reduction_t > 0.0:
			_buff_lbl.visible = true
			_buff_lbl.text = "HERB SHIELD -50%% DMG · %ds" % ceili(player.dmg_reduction_t)
		else:
			_buff_lbl.visible = false

		var st: Dictionary = ArmoryDB.get_weapon(player.weapon_id)
		var sc_lbl: String = ""
		if not bool(st.get("melee", false)):
			var sname: String = player.get_effective_scope_name()
			if sname != "1X":
				sc_lbl = " [%s]" % sname
		_gun_lbl.text = str(st.get("name", player.weapon_id.to_upper())) + sc_lbl
		if player.active_vehicle != null:
			_gun_lbl.text = "%s · %d KM/H" % [player.active_vehicle.vehicle_name, int(absf(player.active_vehicle.cur_speed) * 3.6)]
			_ammo_lbl.text = "VEH HP %d / %d" % [int(player.active_vehicle.hp), int(player.active_vehicle.max_hp)]
		elif bool(st.get("melee", false)):
			var act_lbl: String = "WHACK (MELEE)" if str(st.get("strike", "")) == "whack" else "SLASH (MELEE)"
			_ammo_lbl.text = act_lbl if player.weapon_id != "fists" else "PUNCH (MELEE)"
		elif player.reload_timer > 0.0:
			_ammo_lbl.text = "RELOADING..."
		else:
			_ammo_lbl.text = "%d / %d" % [player.ammo_in_mag, player.reserve_ammo]

		var short_names := {"medkit": "MED\n40%", "steak": "STK\n100%", "mojo": "MOJO\n20%", "tiger": "TIGR\n30%", "herb": "HERB\n50%DR"}
		for ck in _item_pads.keys():
			var p := _item_pads[ck] as _RoundPad
			var cnt: int = int(player.consumables.get(ck, 0))
			p.set_text("%s\n[%d]" % [short_names[ck], cnt])

		var active_c: String = player.active_consumable
		var ac_cnt: int = int(player.consumables.get(active_c, 0))
		_heal_pad.set_text("%s\n[%d]" % [str(ArmoryDB.CONSUMABLES[active_c]["short"]), ac_cnt])

		var b_spec: Dictionary = ArmoryDB.get_bomb_spec(player.active_bomb)
		var b_short: String = str(b_spec["name"]).split(" ")[0]
		_bomb_pad.set_text("%s\n[%d]" % [b_short, int(player.bomb_bag.get(player.active_bomb, 0))])
		_bomb_cyc_pad.set_text("B ⇄\n(%d)" % player.get_total_bombs())
		_shield_pad.set_text("GLOO\n[%d]" % player.shields)
		_switch_pad.set_text("GUN\n⇄" if player.has_any_gun() else "MELEE\n⇄")
		if _bag_pad != null:
			_bag_pad.set_text("BAG\n[%d]" % player.backpack_items.size())
		if _scope_pad != null:
			_scope_pad.set_text(player.get_effective_scope_name())
		if _crouch_pad != null:
			_crouch_pad.br_col = Color(1.0, 0.82, 0.24) if player.is_crouching else Color(0.55, 0.88, 0.96)
			_crouch_pad.set_text("STAND" if player.is_crouching else "CROUCH")
		set_reload_progress(clampf(1.0 - (player.reload_timer / 1.45), 0.0, 1.0) if player.reload_timer > 0.0 else 0.0)

		# Custom-drawn minimap is expensive; 10 Hz is visually indistinguishable and
		# keeps the HUD off the render thread's back.
		_minimap_tick += 1
		if _minimap_tick % 6 == 0:
			_minimap.update_data(player.global_position, player.yaw, zone_c, zone_r, next_c, next_r, plane_pos, p_phase == FighterActor.Phase.PLANE, bots, vehicles, marker_active, marker_pos)
			if _big_map != null and _map_modal != null and _map_modal.visible:
				_big_map.update_data(player.global_position, player.yaw, zone_c, zone_r, next_c, next_r, plane_pos, p_phase == FighterActor.Phase.PLANE, bots, vehicles, marker_active, marker_pos)

	_phase_lbl.text = phase_banner
	var in_plane: bool = (p_phase == FighterActor.Phase.PLANE)
	var in_skydive: bool = (p_phase == FighterActor.Phase.SKYDIVE)
	var can_combat: bool = (p_phase == FighterActor.Phase.WARMUP or p_phase == FighterActor.Phase.GROUND)
	var driving: bool = (player != null and player.active_vehicle != null)
	if not can_combat or driving:
		_fire_mouse_held = false
		is_firing_held = false
		_fire_pad.set_down(false)
	_eject_pad.visible = in_plane
	_chute_pad.visible = in_skydive
	_crosshair.visible = can_combat and not driving
	_joy_panel.visible = not in_plane
	for cp in _combat_pads:
		if cp == _drive_pad:
			continue
		cp.visible = can_combat and (not driving)
	if _drive_pad != null:
		if driving:
			_drive_pad.visible = true
			_drive_pad.set_text("EXIT\nCAR")
			_drive_pad.bg_col = Color(0.86, 0.22, 0.18, 0.94)
		elif can_combat and near_vehicle != null:
			_drive_pad.visible = true
			_drive_pad.set_text("DRIVE\n%s" % near_vehicle.kind.to_upper())
			_drive_pad.bg_col = Color(0.14, 0.62, 0.36, 0.94)
		else:
			_drive_pad.visible = false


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
	_hud_root = root
	VisualFX.apply_safe_area(root)

	_dmg_vignette = ColorRect.new()
	_dmg_vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_dmg_vignette.color = Color(0.88, 0.08, 0.10, 0.42)
	_dmg_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_dmg_vignette.visible = false
	root.add_child(_dmg_vignette)

	# Top-Left Status Panel
	var tl := Panel.new()
	tl.position = Vector2(20, 16)
	tl.size = Vector2(264, 108)
	tl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tl.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.84), Color(1.0, 0.74, 0.18, 0.8)))
	root.add_child(tl)

	_alive_lbl = _lbl("50 ALIVE", 20, Color(1.0, 0.84, 0.28))
	_alive_lbl.position = Vector2(14, 8)
	tl.add_child(_alive_lbl)
	_kills_lbl = _lbl("0 KILLS", 18, Color(0.55, 0.92, 1.0))
	_kills_lbl.position = Vector2(142, 10)
	tl.add_child(_kills_lbl)

	tl.add_child(_at(_lbl("HP", 13, Color.WHITE), Vector2(14, 42)))
	var hp_bg := ColorRect.new(); hp_bg.color = Color(0.18, 0.22, 0.28); hp_bg.position = Vector2(56, 42); hp_bg.size = Vector2(186, 16); hp_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; tl.add_child(hp_bg)
	_hp_fill = ColorRect.new(); _hp_fill.color = Color(0.24, 0.88, 0.42); _hp_fill.size = Vector2(186, 16); _hp_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; hp_bg.add_child(_hp_fill)
	_hp_val_lbl = _lbl("200/200", 11, Color.WHITE)
	_hp_val_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hp_val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hp_bg.add_child(_hp_val_lbl)

	tl.add_child(_at(_lbl("ARM", 12, Color(0.75, 0.85, 1.0)), Vector2(14, 68)))
	var arm_bg := ColorRect.new(); arm_bg.color = Color(0.18, 0.22, 0.28); arm_bg.position = Vector2(56, 70); arm_bg.size = Vector2(186, 8); arm_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE; tl.add_child(arm_bg)
	_armor_fill = ColorRect.new(); _armor_fill.color = Color(0.30, 0.74, 1.0); _armor_fill.size = Vector2(0, 8); _armor_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE; arm_bg.add_child(_armor_fill)

	_buff_lbl = _lbl("HERB SHIELD -50% DMG · 60s", 12, Color(0.35, 1.0, 0.50))
	_buff_lbl.position = Vector2(14, 84)
	_buff_lbl.visible = false
	tl.add_child(_buff_lbl)

	# Round Settings Pad
	_set_pad = _RoundPad.new("SET", Color(0.14, 0.20, 0.30, 0.92), Color(1.0, 0.78, 0.24), 13, func() -> void:
		if _settings_overlay != null:
			_settings_overlay.open_settings("controls")
	)
	_set_pad.position = Vector2(292, 16)
	_set_pad.size = Vector2(54, 54)
	root.add_child(_set_pad)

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
	_feed_lbl.offset_left = -280; _feed_lbl.offset_right = 280; _feed_lbl.offset_top = 68; _feed_lbl.offset_bottom = 96
	_feed_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_feed_lbl.visible = false
	root.add_child(_feed_lbl)

	# Top-Right Interactive Minimap (Tap to open Full Zoomable Keraniganj Map!)
	_minimap_box = Panel.new()
	_minimap_box.anchor_left = 1.0; _minimap_box.anchor_right = 1.0
	_minimap_box.offset_left = -204; _minimap_box.offset_right = -16; _minimap_box.offset_top = 14; _minimap_box.offset_bottom = 202
	_minimap_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_box.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.90), Color(1.0, 0.74, 0.22, 0.85)))
	root.add_child(_minimap_box)
	_minimap = _MinimapView.new()
	_minimap.position = Vector2(6, 6); _minimap.size = Vector2(176, 176)
	_minimap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_minimap_box.add_child(_minimap)
	var map_hint := _lbl("MAP [TAP]", 10, Color(1.0, 0.88, 0.42))
	map_hint.position = Vector2(8, 168); map_hint.size = Vector2(172, 16)
	map_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_minimap_box.add_child(map_hint)

	# Scoped Tactical Vignette Ring (visible when SCOPE active)
	_scope_overlay = _ScopeOverlay.new()
	_scope_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_scope_overlay.visible = false
	root.add_child(_scope_overlay)

	# Center Crosshair with Hit-Marker Feedback
	_crosshair = _CrosshairView.new()
	_crosshair.anchor_left = 0.5; _crosshair.anchor_top = 0.5
	root.add_child(_crosshair)

	# Bottom-Center Weapon Readout
	var w_bar := Panel.new()
	w_bar.anchor_left = 0.5; w_bar.anchor_right = 0.5; w_bar.anchor_top = 1.0; w_bar.anchor_bottom = 1.0
	w_bar.offset_left = -148; w_bar.offset_right = 148; w_bar.offset_top = -126; w_bar.offset_bottom = -70
	w_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	w_bar.add_theme_stylebox_override("panel", _panel_style(Color(0.05, 0.08, 0.14, 0.84), Color(1.0, 0.74, 0.18, 0.8)))
	root.add_child(w_bar)
	_gun_lbl = _lbl("BARE HANDS", 16, Color(1.0, 0.82, 0.24))
	_gun_lbl.position = Vector2(10, 4); _gun_lbl.size = Vector2(276, 22)
	_gun_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_bar.add_child(_gun_lbl)
	_ammo_lbl = _lbl("PUNCH (MELEE)", 13, Color.WHITE)
	_ammo_lbl.position = Vector2(10, 28); _ammo_lbl.size = Vector2(276, 20)
	_ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	w_bar.add_child(_ammo_lbl)

	# 5 Round Desi Consumables Row (True Multi-Touch Pads incl. Medkit!)
	var cons_row := HBoxContainer.new()
	cons_row.anchor_left = 0.5; cons_row.anchor_right = 0.5; cons_row.anchor_top = 1.0; cons_row.anchor_bottom = 1.0
	cons_row.offset_left = -174; cons_row.offset_right = 174; cons_row.offset_top = -194; cons_row.offset_bottom = -134
	cons_row.alignment = BoxContainer.ALIGNMENT_CENTER
	cons_row.add_theme_constant_override("separation", 8)
	cons_row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(cons_row)
	var item_defs := [
		{"id": "medkit", "bg": Color(0.76, 0.18, 0.22, 0.92), "br": Color(1.0, 0.64, 0.64)},
		{"id": "steak",  "bg": Color(0.68, 0.24, 0.12, 0.92), "br": Color(1.0, 0.72, 0.35)},
		{"id": "mojo",   "bg": Color(0.82, 0.14, 0.18, 0.92), "br": Color(1.0, 0.55, 0.55)},
		{"id": "tiger",  "bg": Color(0.86, 0.58, 0.08, 0.92), "br": Color(1.0, 0.92, 0.42)},
		{"id": "herb",   "bg": Color(0.12, 0.62, 0.26, 0.92), "br": Color(0.45, 1.0, 0.55)},
	]
	for id_d in item_defs:
		var ck: String = str(id_d["id"])
		var ip := _RoundPad.new(ck.to_upper(), id_d["bg"] as Color, id_d["br"] as Color, 10, func() -> void: consume_pressed.emit(ck))
		ip.custom_minimum_size = Vector2(58, 58)
		cons_row.add_child(ip)
		_item_pads[ck] = ip
		_combat_pads.append(ip)

	# Circular Touch Joystick
	_joy_panel = Panel.new()
	_joy_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_panel.add_theme_stylebox_override("panel", _round_style(Color(0.08, 0.12, 0.20, 0.55), Color(1.0, 1.0, 1.0, 0.45)))
	root.add_child(_joy_panel)
	_joy_knob = Panel.new()
	_joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_joy_knob.add_theme_stylebox_override("panel", _round_style(Color(1.0, 0.78, 0.22, 0.92), Color.WHITE))
	_joy_panel.add_child(_joy_knob)

	# Circular Multi-Touch Combat Pads
	_fire_pad = _RoundPad.new("FIRE", Color(0.88, 0.16, 0.14, 0.94), Color(1.0, 0.76, 0.28), 20, Callable())
	_scope_pad = _RoundPad.new("SCOPE", Color(0.14, 0.42, 0.78, 0.90), Color(0.55, 0.86, 1.0), 12, func() -> void: scope_toggled.emit())
	_jump_pad = _RoundPad.new("JUMP", Color(0.18, 0.24, 0.34, 0.90), Color(0.75, 0.85, 1.0), 12, func() -> void: jump_pressed.emit())
	_crouch_pad = _RoundPad.new("CROUCH", Color(0.16, 0.28, 0.36, 0.90), Color(0.55, 0.88, 0.96), 11, func() -> void: crouch_pressed.emit())
	_bomb_pad = _RoundPad.new("FRAG\n[2]", Color(0.88, 0.42, 0.10, 0.92), Color(1.0, 0.84, 0.42), 11, func() -> void: bomb_pressed.emit())
	_bomb_cyc_pad = _RoundPad.new("B ⇄", Color(0.24, 0.20, 0.14, 0.92), Color(1.0, 0.76, 0.28), 10, func() -> void: bomb_cycle_pressed.emit())
	_bomb_cyc_pad.size = Vector2(46, 46)
	_shield_pad = _RoundPad.new("GLOO\n[2]", Color(0.10, 0.60, 0.86, 0.92), Color(0.65, 0.95, 1.0), 11, func() -> void: shield_pressed.emit())
	_reload_pad = _RoundPad.new("RELOAD", Color(0.16, 0.22, 0.34, 0.90), Color(0.95, 0.76, 0.22), 11, func() -> void: reload_pressed.emit())
	_switch_pad = _RoundPad.new("GUN\n⇄", Color(0.24, 0.34, 0.52, 0.92), Color(0.65, 0.85, 1.0), 12, func() -> void: switch_gun_pressed.emit())
	_heal_pad = _RoundPad.new("HEAL", Color(0.16, 0.52, 0.26, 0.92), Color(0.55, 1.0, 0.70), 11, func() -> void: medkit_pressed.emit())
	_bag_pad = _RoundPad.new("BAG\n[0]", Color(0.44, 0.28, 0.12, 0.92), Color(1.0, 0.78, 0.30), 11, func() -> void: _open_bag_modal())

	_drive_pad = _RoundPad.new("DRIVE\nCAR", Color(0.14, 0.62, 0.36, 0.94), Color.WHITE, 14, func() -> void: drive_pressed.emit())
	_drive_pad.anchor_left = 1.0; _drive_pad.anchor_right = 1.0; _drive_pad.anchor_top = 0.5; _drive_pad.anchor_bottom = 0.5
	_drive_pad.offset_left = -168; _drive_pad.offset_right = -78; _drive_pad.offset_top = -24; _drive_pad.offset_bottom = 66
	_drive_pad.visible = false

	for p in [_fire_pad, _scope_pad, _jump_pad, _crouch_pad, _bomb_pad, _bomb_cyc_pad, _shield_pad, _reload_pad, _switch_pad, _heal_pad, _bag_pad, _drive_pad]:
		root.add_child(p)

	_combat_pads.append_array([_fire_pad, _scope_pad, _jump_pad, _crouch_pad, _bomb_pad, _bomb_cyc_pad, _shield_pad, _reload_pad, _switch_pad, _heal_pad, _bag_pad, _drive_pad])
	_layout_widgets = {
		"joy": _joy_panel,
		"fire": _fire_pad,
		"scope": _scope_pad,
		"jump": _jump_pad,
		"crouch": _crouch_pad,
		"bomb": _bomb_pad,
		"shield": _shield_pad,
		"reload": _reload_pad,
		"gun_switch": _switch_pad,
		"heal": _heal_pad,
		"bag": _bag_pad,
	}

	# Plane EJECT & Skydive CHUTE Multi-Touch Pads
	_eject_pad = _RoundPad.new("EJECT", Color(1.0, 0.74, 0.08), Color.WHITE, 19, func() -> void: eject_pressed.emit())
	_eject_pad.text_color = Color(0.08, 0.08, 0.10)
	_eject_pad.anchor_left = 1.0; _eject_pad.anchor_right = 1.0; _eject_pad.anchor_top = 1.0; _eject_pad.anchor_bottom = 1.0
	_eject_pad.offset_left = -168; _eject_pad.offset_right = -44; _eject_pad.offset_top = -170; _eject_pad.offset_bottom = -46
	_eject_pad.visible = false
	root.add_child(_eject_pad)

	_chute_pad = _RoundPad.new("OPEN\nCHUTE", Color(0.14, 0.62, 0.92), Color.WHITE, 16, func() -> void: open_chute_pressed.emit())
	_chute_pad.anchor_left = 1.0; _chute_pad.anchor_right = 1.0; _chute_pad.anchor_top = 1.0; _chute_pad.anchor_bottom = 1.0
	_chute_pad.offset_left = -168; _chute_pad.offset_right = -44; _chute_pad.offset_top = -170; _chute_pad.offset_bottom = -46
	_chute_pad.visible = false
	root.add_child(_chute_pad)

	_all_tap_pads.append_array(_combat_pads)
	_all_tap_pads.append_array([_set_pad, _eject_pad, _chute_pad])

	_build_map_and_bag_modals(root)

	# End-of-Match Overlay (Uses real Godot Buttons cleanly since touches reset on end screen)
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

	var again_b := _menu_btn("PLAY AGAIN", Color(1.0, 0.74, 0.10), Color.BLACK, func() -> void: play_again_pressed.emit())
	again_b.anchor_left = 0.5; again_b.anchor_right = 0.5; again_b.anchor_top = 0.60
	again_b.offset_left = -225; again_b.offset_right = -15; again_b.offset_bottom = 58
	_end_overlay.add_child(again_b)

	var lob_b := _menu_btn("RETURN TO LOBBY", Color(0.18, 0.28, 0.44), Color.WHITE, func() -> void: return_lobby_pressed.emit())
	lob_b.anchor_left = 0.5; lob_b.anchor_right = 0.5; lob_b.anchor_top = 0.60
	lob_b.offset_left = 15; lob_b.offset_right = 225; lob_b.offset_bottom = 58
	_end_overlay.add_child(lob_b)


func _build_map_and_bag_modals(root: Control) -> void:
	# 1. Expandable Interactive Keraniganj Tactical Map (Zoom In/Out, Place Names, Favorites Marker!)
	_map_modal = ColorRect.new()
	_map_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_modal.color = Color(0.02, 0.04, 0.08, 0.86)
	_map_modal.visible = false
	root.add_child(_map_modal)

	var m_card := Panel.new()
	m_card.anchor_left = 0.5; m_card.anchor_right = 0.5; m_card.anchor_top = 0.5; m_card.anchor_bottom = 0.5
	m_card.offset_left = -460; m_card.offset_right = 460; m_card.offset_top = -315; m_card.offset_bottom = 315
	m_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.14, 0.96), Color(1.0, 0.74, 0.20)))
	_map_modal.add_child(m_card)

	var m_hdr := _lbl("KERANIGANJ TACTICAL MAP (760m) · TAP TO MARK · DRAG TO PAN", 16, Color(1.0, 0.84, 0.28))
	m_hdr.position = Vector2(20, 12); m_hdr.size = Vector2(680, 26)
	m_card.add_child(m_hdr)

	var close_m := _menu_btn("CLOSE [X]", Color(0.76, 0.18, 0.18), Color.WHITE, func() -> void: _map_modal.visible = false)
	close_m.position = Vector2(780, 8); close_m.size = Vector2(124, 34)
	m_card.add_child(close_m)

	var clip := Control.new()
	clip.position = Vector2(18, 48); clip.size = Vector2(560, 560)
	clip.clip_contents = true
	m_card.add_child(clip)

	_big_map = _BigMapCanvas.new()
	_big_map.size = Vector2(560, 560)
	_big_map.marker_toggled.connect(func(active: bool, wpos: Vector2) -> void:
		map_marker_changed.emit(active, wpos)
	)
	clip.add_child(_big_map)

	# Right Controls & POI Legend Panel
	var side := VBoxContainer.new()
	side.position = Vector2(598, 52); side.size = Vector2(304, 550)
	side.add_theme_constant_override("separation", 10)
	m_card.add_child(side)

	var z_row := HBoxContainer.new()
	z_row.add_theme_constant_override("separation", 8)
	side.add_child(z_row)
	var zin := _menu_btn("ZOOM +", Color(0.16, 0.44, 0.76), Color.WHITE, func() -> void: _big_map.adjust_zoom(0.45))
	zin.custom_minimum_size = Vector2(92, 42)
	var zout := _menu_btn("ZOOM -", Color(0.16, 0.44, 0.76), Color.WHITE, func() -> void: _big_map.adjust_zoom(-0.45))
	zout.custom_minimum_size = Vector2(92, 42)
	var zrst := _menu_btn("RESET", Color(0.24, 0.28, 0.36), Color.WHITE, func() -> void: _big_map.reset_view())
	zrst.custom_minimum_size = Vector2(92, 42)
	z_row.add_child(zin); z_row.add_child(zout); z_row.add_child(zrst)

	var clr_mk := _menu_btn("CLEAR FAVORITE MARK ★", Color(0.56, 0.24, 0.14), Color(1.0, 0.88, 0.44), func() -> void:
		_big_map.clear_marker()
		map_marker_changed.emit(false, Vector2.ZERO)
	)
	clr_mk.custom_minimum_size = Vector2(290, 40)
	side.add_child(clr_mk)

	var poi_title := _lbl("KERANIGANJ LANDMARKS (TAP TO MARK)", 14, Color(0.55, 0.90, 1.0))
	side.add_child(poi_title)
	for poi in KeraniganjMap.POIS:
		var p_pos: Vector2 = poi["pos"] as Vector2
		var pb := _menu_btn("%s\n%s" % [str(poi["name"]), str(poi["sub"])], Color(0.12, 0.17, 0.25), poi["col"] as Color, func() -> void:
			_big_map.set_marker_world(p_pos)
			map_marker_changed.emit(true, p_pos)
		)
		pb.custom_minimum_size = Vector2(290, 56)
		side.add_child(pb)

	var leg := _lbl("BLUE: Safe Zone · WHITE: Next Zone · CYAN: Vehicles · ★: Waypoint", 11, Color(0.75, 0.82, 0.90))
	leg.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	side.add_child(leg)

	# 2. Tactical Backpack Drawer Modal (Bullets, Medkits, Guns, Bombs, Scopes & Gun Accessories)
	_bag_modal = ColorRect.new()
	_bag_modal.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bag_modal.color = Color(0.02, 0.04, 0.08, 0.82)
	_bag_modal.visible = false
	root.add_child(_bag_modal)

	var b_card := Panel.new()
	b_card.anchor_left = 0.5; b_card.anchor_right = 0.5; b_card.anchor_top = 0.5; b_card.anchor_bottom = 0.5
	b_card.offset_left = -430; b_card.offset_right = 430; b_card.offset_top = -290; b_card.offset_bottom = 290
	b_card.add_theme_stylebox_override("panel", _panel_style(Color(0.06, 0.09, 0.14, 0.96), Color(1.0, 0.74, 0.20)))
	_bag_modal.add_child(b_card)

	_bag_hdr = _lbl("TACTICAL BACKPACK & ATTACHMENTS", 18, Color(1.0, 0.84, 0.28))
	_bag_hdr.position = Vector2(22, 14); _bag_hdr.size = Vector2(680, 28)
	b_card.add_child(_bag_hdr)

	var close_b := _menu_btn("CLOSE [X]", Color(0.76, 0.18, 0.18), Color.WHITE, func() -> void: _bag_modal.visible = false)
	close_b.position = Vector2(720, 10); close_b.size = Vector2(124, 34)
	b_card.add_child(close_b)

	var sc := ScrollContainer.new()
	sc.position = Vector2(20, 54); sc.size = Vector2(820, 514)
	b_card.add_child(sc)
	_bag_list = VBoxContainer.new()
	_bag_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_bag_list.add_theme_constant_override("separation", 8)
	sc.add_child(_bag_list)


func _open_full_map() -> void:
	_reset_touch_states()
	if _map_modal != null:
		_map_modal.visible = true


func _open_bag_modal() -> void:
	_reset_touch_states()
	if _bag_modal == null or _cached_player == null:
		return
	_refresh_bag_contents()
	_bag_modal.visible = true


func _refresh_bag_contents() -> void:
	if _bag_list == null or _cached_player == null:
		return
	for ch in _bag_list.get_children():
		ch.queue_free()
	var pl := _cached_player
	_bag_hdr.text = "BACKPACK · AMMO: %d · ARMOR: %d · ITEMS: %d/24" % [pl.reserve_ammo, int(pl.armor), pl.backpack_items.size()]

	# Equipped Guns & Active Scope/Accessories
	_bag_list.add_child(_lbl("EQUIPPED WEAPONS & ACCESSORIES", 14, Color(0.45, 0.90, 1.0)))
	for gid in [pl.primary_gun, pl.secondary_gun, pl.melee_weapon_id]:
		if gid == "":
			continue
		var st: Dictionary = ArmoryDB.get_weapon(gid)
		var is_m: bool = bool(st.get("melee", false))
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		var b_eq := _menu_btn(str(st.get("name", gid.to_upper())) + (" [ACTIVE]" if gid == pl.weapon_id else ""), Color(0.18, 0.34, 0.56) if gid == pl.weapon_id else Color(0.14, 0.20, 0.28), Color.WHITE, func() -> void:
			pl.equip_weapon(gid)
			_refresh_bag_contents()
		)
		b_eq.custom_minimum_size = Vector2(240, 42)
		row.add_child(b_eq)
		if not is_m:
			var atts: Dictionary = pl.get_weapon_atts(gid)
			for slot in ["scope", "muzzle", "grip", "mag", "stock"]:
				var aid: String = str(atts.get(slot, ""))
				var slot_lbl: String = str(ArmoryDB.get_attachment(aid).get("short", slot.to_upper())) if aid != "" else slot.to_upper()
				var ab := _menu_btn(slot_lbl, Color(0.20, 0.44, 0.28) if aid != "" else Color(0.12, 0.14, 0.18), Color.WHITE if aid != "" else Color(0.55, 0.60, 0.68), func() -> void:
					if aid != "" and pl.backpack_items.size() < 24:
						atts[slot] = ""
						pl.backpack_items.append(aid)
						_refresh_bag_contents()
				)
				ab.custom_minimum_size = Vector2(106, 42)
				row.add_child(ab)
		_bag_list.add_child(row)

	# Spare Scopes & Gun Accessories in Backpack (Tap to Equip onto active gun!)
	_bag_list.add_child(_lbl("SPARE SCOPES & GUN ACCESSORIES IN BAG (TAP TO EQUIP)", 14, Color(1.0, 0.82, 0.32)))
	if pl.backpack_items.is_empty():
		_bag_list.add_child(_lbl("  Bag empty — loot Scopes (2X/4X/8X), Silencers, Grips, Ext.Mags on Keraniganj!", 13, Color(0.65, 0.72, 0.80)))
	else:
		for i in pl.backpack_items.size():
			var aid: String = pl.backpack_items[i]
			var sp: Dictionary = ArmoryDB.get_attachment(aid)
			var row := HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			var eb := _menu_btn("EQUIP %s (%s)" % [str(sp.get("name", aid)), str(sp.get("slot", "")).to_upper()], Color(0.16, 0.46, 0.66), Color.WHITE, func() -> void:
				var msg: String = pl.equip_bag_attachment(i)
				if msg != "":
					show_kill_feed(msg)
				_refresh_bag_contents()
			)
			eb.custom_minimum_size = Vector2(420, 38)
			var db := _menu_btn("DROP", Color(0.58, 0.18, 0.18), Color.WHITE, func() -> void:
				pl.backpack_items.remove_at(i)
				_refresh_bag_contents()
			)
			db.custom_minimum_size = Vector2(110, 38)
			row.add_child(eb); row.add_child(db)
			_bag_list.add_child(row)

	# Consumables & Medkits
	_bag_list.add_child(_lbl("MEDKITS, DRINKS & DESI SUPPLIES (TAP TO USE)", 14, Color(0.40, 0.96, 0.56)))
	var c_row := HBoxContainer.new()
	c_row.add_theme_constant_override("separation", 8)
	for ck in ["medkit", "steak", "mojo", "tiger", "herb"]:
		var cnt: int = int(pl.consumables.get(ck, 0))
		var cb := _menu_btn("%s [%d]" % [str(ArmoryDB.CONSUMABLES[ck]["short"]), cnt], Color(0.18, 0.42, 0.24) if cnt > 0 else Color(0.14, 0.16, 0.20), Color.WHITE, func() -> void:
			consume_pressed.emit(ck)
			_refresh_bag_contents()
		)
		cb.custom_minimum_size = Vector2(148, 42)
		c_row.add_child(cb)
	_bag_list.add_child(c_row)

	# Bombs & Gloo Walls
	_bag_list.add_child(_lbl("BOMBS & GLOO WALLS (TAP TO SELECT)", 14, Color(1.0, 0.58, 0.24)))
	var b_row := HBoxContainer.new()
	b_row.add_theme_constant_override("separation", 8)
	for bspec in ArmoryDB.BOMBS:
		var bid: String = str(bspec["id"])
		var bcnt: int = int(pl.bomb_bag.get(bid, 0))
		var bb := _menu_btn("%s [%d]" % [str(bspec["name"]).split(" ")[0], bcnt], Color(0.56, 0.30, 0.12) if pl.active_bomb == bid else Color(0.16, 0.20, 0.28), Color.WHITE, func() -> void:
			pl.active_bomb = bid
			_refresh_bag_contents()
		)
		bb.custom_minimum_size = Vector2(148, 40)
		b_row.add_child(bb)
	var gb := _menu_btn("GLOO WALL [%d]" % pl.shields, Color(0.12, 0.48, 0.72), Color.WHITE, func() -> void:
		_bag_modal.visible = false
		shield_pressed.emit()
	)
	gb.custom_minimum_size = Vector2(156, 40)
	b_row.add_child(gb)
	_bag_list.add_child(b_row)


func _menu_btn(txt: String, bg: Color, fg: Color, cb: Callable) -> Button:
	var b := Button.new()
	b.text = txt
	b.add_theme_stylebox_override("normal", _round_style(bg, Color.WHITE))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_font_size_override("font_size", 16)
	b.pressed.connect(cb)
	return b


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new(); l.text = txt
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _at(ctrl: Control, pos: Vector2) -> Control:
	ctrl.position = pos
	return ctrl


func _round_style(bg: Color, br: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = br
	sb.set_border_width_all(3)
	sb.set_corner_radius_all(999)
	return sb


func _panel_style(bg: Color, br: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg; sb.border_color = br
	sb.set_border_width_all(2); sb.set_corner_radius_all(12)
	return sb


class _RoundPad extends Control:
	var label_txt: String = ""
	var bg_col: Color = Color.GRAY
	var br_col: Color = Color.WHITE
	var text_color: Color = Color.WHITE
	var font_sz: int = 12
	var is_down: bool = false
	var _cb: Callable

	func _init(p_txt: String, p_bg: Color, p_br: Color, p_fs: int, p_cb: Callable) -> void:
		label_txt = p_txt
		bg_col = p_bg
		br_col = p_br
		font_sz = p_fs
		_cb = p_cb
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_text(t: String) -> void:
		if label_txt != t:
			label_txt = t
			queue_redraw()

	func set_down(v: bool) -> void:
		if is_down != v:
			is_down = v
			queue_redraw()

	func trigger() -> void:
		if _cb.is_valid():
			_cb.call()

	func hits_point(pos: Vector2, extra: float = 0.0) -> bool:
		var r := get_global_rect()
		return pos.distance_to(r.get_center()) <= (maxf(r.size.x, r.size.y) * 0.5 + extra)

	func _draw() -> void:
		var r: float = minf(size.x, size.y) * 0.5
		if r <= 1.0:
			return
		var c := size * 0.5
		var fill_c: Color = bg_col.lightened(0.28) if is_down else bg_col
		var edge_c: Color = Color.WHITE if is_down else br_col
		draw_circle(c, r, fill_c)
		draw_arc(c, r - 1.5, 0.0, TAU, 36, edge_c, 3.2 if is_down else 2.5)
		var f: Font = ThemeDB.fallback_font
		var lines := label_txt.split("\n")
		var line_h: float = float(font_sz) * 1.18
		var y0: float = c.y - (float(lines.size() - 1) * line_h * 0.5) + float(font_sz) * 0.36
		for i in lines.size():
			var ln: String = lines[i]
			var tw: float = f.get_string_size(ln, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz).x
			draw_string(f, Vector2(c.x - tw * 0.5, y0 + float(i) * line_h), ln, HORIZONTAL_ALIGNMENT_LEFT, -1, font_sz, text_color)


class _ScopeOverlay extends Control:
	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c := size * 0.5
		var rad: float = minf(size.x, size.y) * 0.42
		draw_arc(c, rad, 0.0, TAU, 72, Color(0.04, 0.07, 0.11, 0.88), 28.0)
		draw_arc(c, rad - 13.0, 0.0, TAU, 72, Color(0.32, 0.84, 1.0, 0.72), 2.0)
		draw_line(Vector2(c.x - rad, c.y), Vector2(c.x - 16.0, c.y), Color(0.15, 0.25, 0.35, 0.72), 1.5)
		draw_line(Vector2(c.x + 16.0, c.y), Vector2(c.x + rad, c.y), Color(0.15, 0.25, 0.35, 0.72), 1.5)
		draw_line(Vector2(c.x, c.y - rad), Vector2(c.x, c.y - 16.0), Color(0.15, 0.25, 0.35, 0.72), 1.5)
		draw_line(Vector2(c.x, c.y + 16.0), Vector2(c.x, c.y + rad), Color(0.15, 0.25, 0.35, 0.72), 1.5)
		# Crisp tactical mil-dots along crosshair lines
		for step in [34.0, 68.0, 102.0]:
			if step < rad - 20.0:
				draw_line(Vector2(c.x + step, c.y - 4.0), Vector2(c.x + step, c.y + 4.0), Color(0.32, 0.84, 1.0, 0.55), 1.2)
				draw_line(Vector2(c.x - step, c.y - 4.0), Vector2(c.x - step, c.y + 4.0), Color(0.32, 0.84, 1.0, 0.55), 1.2)
				draw_line(Vector2(c.x - 4.0, c.y + step), Vector2(c.x + 4.0, c.y + step), Color(0.32, 0.84, 1.0, 0.55), 1.2)
				draw_line(Vector2(c.x - 4.0, c.y - step), Vector2(c.x + 4.0, c.y - step), Color(0.32, 0.84, 1.0, 0.55), 1.2)


class _CrosshairView extends Control:
	var hit_t: float = 0.0
	var hit_hs: bool = false
	var bloom: float = 0.0
	var scoped: bool = false
	var target_zone: int = 0  # 0=none, 1=body, 2=head
	var target_dist: float = 0.0
	var reload_frac: float = 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func trigger_hit(is_hs: bool) -> void:
		hit_t = 0.24
		hit_hs = is_hs
		queue_redraw()

	func set_bloom(b: float) -> void:
		if absf(bloom - b) > 0.2:
			bloom = b
			queue_redraw()

	func set_scoped(s: bool) -> void:
		scoped = s
		queue_redraw()

	func set_target_state(zone: int, dist: float) -> void:
		if target_zone != zone or absf(target_dist - dist) > 0.8:
			target_zone = zone
			target_dist = dist
			queue_redraw()

	func set_reload_frac(f: float) -> void:
		if absf(reload_frac - f) > 0.02 or (f == 0.0 and reload_frac > 0.0):
			reload_frac = f
			queue_redraw()

	func _process(delta: float) -> void:
		if hit_t > 0.0:
			hit_t = maxf(0.0, hit_t - delta)
			queue_redraw()

	func _draw() -> void:
		var gap: float = (3.5 if scoped else 5.5) + bloom
		var tick: float = 8.5
		var col := Color(1.0, 1.0, 1.0, 0.94)
		var dot_col := Color(1.0, 0.22, 0.18, 0.96)
		if target_zone == 2:
			col = Color(1.0, 0.18, 0.18, 0.98)
			dot_col = Color(1.0, 0.10, 0.10, 1.0)
		elif target_zone == 1:
			col = Color(1.0, 0.72, 0.20, 0.98)
			dot_col = Color(1.0, 0.52, 0.12, 1.0)
		elif scoped:
			col = Color(1.0, 0.34, 0.28, 0.96)
		draw_circle(Vector2.ZERO, 2.5 if target_zone == 2 else (2.3 if scoped else 1.7), dot_col)
		draw_rect(Rect2(-gap - tick, -1.0, tick, 2.0), col)
		draw_rect(Rect2(gap, -1.0, tick, 2.0), col)
		draw_rect(Rect2(-1.0, -gap - tick, 2.0, tick), col)
		draw_rect(Rect2(-1.0, gap, 2.0, tick), col)
		if scoped and target_zone > 0 and target_dist > 0.5:
			var f: Font = ThemeDB.fallback_font
			var dtxt: String = "%dm" % int(round(target_dist))
			var tw: float = f.get_string_size(dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
			draw_string(f, Vector2(-tw * 0.5, 28.0), dtxt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, col)
		if reload_frac > 0.01:
			draw_arc(Vector2.ZERO, 17.0, -PI * 0.5, -PI * 0.5 + reload_frac * TAU, 32, Color(1.0, 0.80, 0.22, 0.92), 2.8)
		if hit_t > 0.0:
			var a: float = clampf(hit_t * 4.5, 0.0, 1.0)
			var h_col := Color(1.0, 0.14, 0.14, a) if hit_hs else Color(1.0, 0.88, 0.34, a)
			var w: float = 2.6 if hit_hs else 1.8
			var r0: float = 6.0
			var r1: float = 15.0 if hit_hs else 12.0
			for sx in [-1.0, 1.0]:
				for sy in [-1.0, 1.0]:
					draw_line(Vector2(sx * r0, sy * r0), Vector2(sx * r1, sy * r1), h_col, w)


class _MinimapView extends Control:
	var p_pos := Vector3.ZERO
	var p_yaw: float = 0.0
	var z_c := Vector2.ZERO
	var z_r: float = 380.0
	var n_c := Vector2.ZERO
	var n_r: float = 220.0
	var pl_pos := Vector3.ZERO
	var in_plane: bool = false
	var enemies: Array[Vector2] = []
	var veh_pts: Array[Vector2] = []
	var has_mark: bool = false
	var mark_pos := Vector2.ZERO

	func update_data(pp: Vector3, py: float, zc: Vector2, zr: float, nc: Vector2, nr: float, plane_p: Vector3, ip: bool, bots: Array, vehicles: Array = [], m_act: bool = false, m_pos: Vector2 = Vector2.ZERO) -> void:
		p_pos = pp; p_yaw = py; z_c = zc; z_r = zr; n_c = nc; n_r = nr; pl_pos = plane_p; in_plane = ip
		has_mark = m_act; mark_pos = m_pos
		enemies.clear()
		for b in bots:
			if b is FighterActor and (b as FighterActor).phase == FighterActor.Phase.GROUND:
				var bp: Vector3 = (b as FighterActor).global_position
				if pp.distance_to(bp) < 85.0:
					enemies.append(Vector2(bp.x, bp.z))
		veh_pts.clear()
		for v in vehicles:
			if v is VehicleActor and not (v as VehicleActor).is_wreck:
				veh_pts.append(Vector2((v as VehicleActor).global_position.x, (v as VehicleActor).global_position.z))
		queue_redraw()

	func _to_map(wx: float, wz: float) -> Vector2:
		var half: float = KeraniganjMap.MAP_HALF
		return Vector2((wx + half) / (half * 2.0) * size.x, (wz + half) / (half * 2.0) * size.y)

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.13, 0.24, 0.16, 0.96))
		# Ainta Lake & Sandbank
		var l_tl: Vector2 = _to_map(KeraniganjMap.AINTA_LAKE_RECT.position.x, KeraniganjMap.AINTA_LAKE_RECT.position.y)
		var l_br: Vector2 = _to_map(KeraniganjMap.AINTA_LAKE_RECT.end.x, KeraniganjMap.AINTA_LAKE_RECT.end.y)
		draw_rect(Rect2(l_tl - Vector2(6, 6), (l_br - l_tl) + Vector2(12, 12)), Color(0.68, 0.58, 0.36, 0.7))
		draw_rect(Rect2(l_tl, l_br - l_tl), Color(0.10, 0.38, 0.62, 0.95))

		# Connected Keraniganj Road Network
		for seg in KeraniganjMap.ROAD_SEGMENTS:
			var a: Vector2 = _to_map((seg[0] as Vector2).x, (seg[0] as Vector2).y)
			var b: Vector2 = _to_map((seg[1] as Vector2).x, (seg[1] as Vector2).y)
			draw_line(a, b, Color(0.48, 0.36, 0.28) if bool(seg[3]) else Color(0.32, 0.35, 0.40), 2.5)

		# 5 Keraniganj POI Labels
		var f: Font = ThemeDB.fallback_font
		for poi in KeraniganjMap.POIS:
			var pp: Vector2 = _to_map((poi["pos"] as Vector2).x, (poi["pos"] as Vector2).y)
			draw_circle(pp, 3.0, poi["col"] as Color)
			draw_string(f, pp + Vector2(-16, -5), str(poi["name"]).substr(0, 5), HORIZONTAL_ALIGNMENT_LEFT, -1, 9, Color(0.95, 0.95, 0.95, 0.85))

		var sc: float = size.x / (KeraniganjMap.MAP_HALF * 2.0)
		draw_arc(_to_map(z_c.x, z_c.y), z_r * sc, 0.0, TAU, 44, Color(0.24, 0.65, 1.0, 0.92), 1.8)
		draw_arc(_to_map(n_c.x, n_c.y), n_r * sc, 0.0, TAU, 38, Color(1.0, 1.0, 1.0, 0.78), 1.3)

		for vp in veh_pts:
			draw_rect(Rect2(_to_map(vp.x, vp.y) - Vector2(2, 2), Vector2(4, 4)), Color(0.24, 0.88, 1.0, 0.85))
		for e in enemies:
			draw_circle(_to_map(e.x, e.y), 2.4, Color(1.0, 0.25, 0.25))

		if has_mark:
			var mp: Vector2 = _to_map(mark_pos.x, mark_pos.y)
			draw_circle(mp, 4.5, Color(1.0, 0.84, 0.16))
			draw_line(_to_map(p_pos.x, p_pos.z).clamp(Vector2(4, 4), size - Vector2(4, 4)), mp, Color(1.0, 0.86, 0.22, 0.6), 1.2)

		if in_plane:
			draw_line(_to_map(-395.0, -360.0), _to_map(395.0, 360.0), Color(1.0, 0.85, 0.25, 0.72), 1.6)
			draw_circle(_to_map(pl_pos.x, pl_pos.z), 4.8, Color(1.0, 0.85, 0.15))
		else:
			var pm: Vector2 = _to_map(p_pos.x, p_pos.z).clamp(Vector2(4, 4), size - Vector2(4, 4))
			draw_circle(pm, 4.2, Color(0.2, 1.0, 0.4))
			var dir_v := Vector2(sin(p_yaw), cos(p_yaw)) * 7.5
			draw_line(pm, pm + dir_v, Color.WHITE, 2.0)


class _BigMapCanvas extends Control:
	signal marker_toggled(active: bool, world_pos: Vector2)

	var zoom: float = 1.0
	var pan := Vector2.ZERO
	var _dragging: bool = false
	var _moved: float = 0.0

	var p_pos := Vector3.ZERO
	var p_yaw: float = 0.0
	var z_c := Vector2.ZERO
	var z_r: float = 380.0
	var n_c := Vector2.ZERO
	var n_r: float = 220.0
	var pl_pos := Vector3.ZERO
	var in_plane: bool = false
	var enemies: Array[Vector2] = []
	var vehs: Array[Dictionary] = []
	var has_mark: bool = false
	var mark_pos := Vector2.ZERO

	func adjust_zoom(dz: float) -> void:
		zoom = clampf(zoom + dz, 1.0, 3.2)
		if zoom <= 1.01:
			pan = Vector2.ZERO
		queue_redraw()

	func reset_view() -> void:
		zoom = 1.0
		pan = Vector2.ZERO
		queue_redraw()

	func set_marker_world(wp: Vector2) -> void:
		has_mark = true
		mark_pos = wp
		queue_redraw()

	func clear_marker() -> void:
		has_mark = false
		queue_redraw()

	func update_data(pp: Vector3, py: float, zc: Vector2, zr: float, nc: Vector2, nr: float, plane_p: Vector3, ip: bool, bots: Array, vehicles: Array, m_act: bool, m_pos: Vector2) -> void:
		p_pos = pp; p_yaw = py; z_c = zc; z_r = zr; n_c = nc; n_r = nr; pl_pos = plane_p; in_plane = ip
		has_mark = m_act; mark_pos = m_pos
		enemies.clear()
		for b in bots:
			if b is FighterActor and (b as FighterActor).phase == FighterActor.Phase.GROUND:
				var bp: Vector3 = (b as FighterActor).global_position
				if pp.distance_to(bp) < 110.0:
					enemies.append(Vector2(bp.x, bp.z))
		vehs.clear()
		for v in vehicles:
			if v is VehicleActor and not (v as VehicleActor).is_wreck:
				var va := v as VehicleActor
				vehs.append({"pos": Vector2(va.global_position.x, va.global_position.z), "kind": va.kind.to_upper()})
		queue_redraw()

	func _world_to_canvas(wx: float, wz: float) -> Vector2:
		var half: float = KeraniganjMap.MAP_HALF
		var base := Vector2((wx + half) / (half * 2.0), (wz + half) / (half * 2.0)) * size
		return (base - size * 0.5) * zoom + size * 0.5 + pan

	func _canvas_to_world(cp: Vector2) -> Vector2:
		var half: float = KeraniganjMap.MAP_HALF
		var base: Vector2 = (cp - size * 0.5 - pan) / zoom + size * 0.5
		return Vector2((base.x / size.x) * (half * 2.0) - half, (base.y / size.y) * (half * 2.0) - half)

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
				adjust_zoom(0.25)
			elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
				adjust_zoom(-0.25)
			elif mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true; _moved = 0.0
				else:
					if _dragging and _moved < 10.0:
						var wp: Vector2 = _canvas_to_world(mb.position).clamp(Vector2(-KeraniganjMap.MAP_HALF, -KeraniganjMap.MAP_HALF), Vector2(KeraniganjMap.MAP_HALF, KeraniganjMap.MAP_HALF))
						has_mark = true; mark_pos = wp
						marker_toggled.emit(true, wp)
						queue_redraw()
					_dragging = false
		elif event is InputEventMouseMotion and _dragging:
			var mm := event as InputEventMouseMotion
			_moved += mm.relative.length()
			if zoom > 1.02:
				pan += mm.relative
				var max_p: float = size.x * (zoom - 1.0) * 0.55
				pan = pan.clamp(Vector2(-max_p, -max_p), Vector2(max_p, max_p))
				queue_redraw()
		elif event is InputEventScreenTouch:
			var st := event as InputEventScreenTouch
			if st.pressed:
				_dragging = true; _moved = 0.0
			else:
				if _dragging and _moved < 12.0:
					var wp: Vector2 = _canvas_to_world(st.position).clamp(Vector2(-KeraniganjMap.MAP_HALF, -KeraniganjMap.MAP_HALF), Vector2(KeraniganjMap.MAP_HALF, KeraniganjMap.MAP_HALF))
					has_mark = true; mark_pos = wp
					marker_toggled.emit(true, wp)
					queue_redraw()
				_dragging = false
		elif event is InputEventScreenDrag and _dragging:
			var sd := event as InputEventScreenDrag
			_moved += sd.relative.length()
			if zoom > 1.02:
				pan += sd.relative
				var max_p: float = size.x * (zoom - 1.0) * 0.55
				pan = pan.clamp(Vector2(-max_p, -max_p), Vector2(max_p, max_p))
				queue_redraw()

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.11, 0.22, 0.14))
		# Grid lines
		var step: float = size.x * 0.125 * zoom
		if step > 12.0:
			for gx in range(-8, 12):
				var lx: float = fmod(float(gx) * step + pan.x, size.x)
				draw_line(Vector2(lx, 0), Vector2(lx, size.y), Color(1, 1, 1, 0.05), 1.0)
				draw_line(Vector2(0, lx), Vector2(size.x, lx), Color(1, 1, 1, 0.05), 1.0)

		# Ainta Lake & Sand
		var l_tl: Vector2 = _world_to_canvas(KeraniganjMap.AINTA_LAKE_RECT.position.x, KeraniganjMap.AINTA_LAKE_RECT.position.y)
		var l_br: Vector2 = _world_to_canvas(KeraniganjMap.AINTA_LAKE_RECT.end.x, KeraniganjMap.AINTA_LAKE_RECT.end.y)
		draw_rect(Rect2(l_tl - Vector2(14, 14) * zoom, (l_br - l_tl) + Vector2(28, 28) * zoom), Color(0.76, 0.66, 0.42, 0.78))
		draw_rect(Rect2(l_tl, l_br - l_tl), Color(0.10, 0.42, 0.68, 0.96))

		# Roads
		for seg in KeraniganjMap.ROAD_SEGMENTS:
			var a: Vector2 = _world_to_canvas((seg[0] as Vector2).x, (seg[0] as Vector2).y)
			var b: Vector2 = _world_to_canvas((seg[1] as Vector2).x, (seg[1] as Vector2).y)
			draw_line(a, b, Color(0.56, 0.40, 0.30) if bool(seg[3]) else Color(0.36, 0.40, 0.46), 4.0 * zoom)

		# Safe zones
		var sc: float = (size.x / (KeraniganjMap.MAP_HALF * 2.0)) * zoom
		draw_arc(_world_to_canvas(z_c.x, z_c.y), z_r * sc, 0.0, TAU, 64, Color(0.24, 0.68, 1.0, 0.94), 2.5)
		draw_arc(_world_to_canvas(n_c.x, n_c.y), n_r * sc, 0.0, TAU, 56, Color(1.0, 1.0, 1.0, 0.82), 1.8)

		# Live Vehicles
		var f: Font = ThemeDB.fallback_font
		for v in vehs:
			var vp: Vector2 = _world_to_canvas((v["pos"] as Vector2).x, (v["pos"] as Vector2).y)
			draw_rect(Rect2(vp - Vector2(4, 4), Vector2(8, 8)), Color(0.24, 0.92, 1.0))
			if zoom >= 1.4:
				draw_string(f, vp + Vector2(6, 4), str(v["kind"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.65, 0.95, 1.0))

		# 5 Keraniganj Landmark Names & Details
		for poi in KeraniganjMap.POIS:
			var pp: Vector2 = _world_to_canvas((poi["pos"] as Vector2).x, (poi["pos"] as Vector2).y)
			var col: Color = poi["col"] as Color
			draw_circle(pp, 6.0, col)
			var title: String = str(poi["name"])
			var sub: String = str(poi["sub"])
			draw_string(f, pp + Vector2(-42, -10), title, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
			draw_string(f, pp + Vector2(-42, 18), sub, HORIZONTAL_ALIGNMENT_LEFT, -1, 10, col)

		for e in enemies:
			draw_circle(_world_to_canvas(e.x, e.y), 4.0, Color(1.0, 0.25, 0.25))

		if in_plane:
			draw_line(_world_to_canvas(-395.0, -360.0), _world_to_canvas(395.0, 360.0), Color(1.0, 0.85, 0.22, 0.85), 2.2)
			draw_circle(_world_to_canvas(pl_pos.x, pl_pos.z), 7.5, Color(1.0, 0.86, 0.16))
		else:
			var pm: Vector2 = _world_to_canvas(p_pos.x, p_pos.z)
			draw_circle(pm, 6.5, Color(0.22, 1.0, 0.42))
			draw_line(pm, pm + Vector2(sin(p_yaw), cos(p_yaw)) * 13.0, Color.WHITE, 2.5)

		if has_mark:
			var mp: Vector2 = _world_to_canvas(mark_pos.x, mark_pos.y)
			draw_circle(mp, 8.0, Color(1.0, 0.82, 0.14))
			draw_arc(mp, 12.0, 0.0, TAU, 24, Color(1.0, 0.35, 0.20), 2.2)
			var d_m: int = int(Vector2(p_pos.x, p_pos.z).distance_to(mark_pos))
			draw_string(f, mp + Vector2(12, 4), "★ %dm" % d_m, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color(1.0, 0.90, 0.32))
