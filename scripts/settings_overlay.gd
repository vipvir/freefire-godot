class_name SettingsOverlay
extends CanvasLayer

signal settings_changed

const CONTROL_BASE_RADII := {
	"joy": 74.0,
	"fire": 56.0,
	"scope": 38.0,
	"jump": 37.0,
	"crouch": 35.0,
	"bomb": 36.0,
	"shield": 36.0,
	"reload": 34.0,
	"gun_switch": 38.0,
	"heal": 34.0,
	"bag": 33.0,
}

const CONTROL_COLORS := {
	"joy": Color(0.28, 0.72, 1.0),
	"fire": Color(0.98, 0.30, 0.14),
	"scope": Color(0.22, 0.66, 0.96),
	"jump": Color(0.24, 0.80, 0.44),
	"crouch": Color(0.32, 0.76, 0.86),
	"bomb": Color(1.0, 0.52, 0.14),
	"shield": Color(0.18, 0.86, 1.0),
	"reload": Color(0.95, 0.76, 0.18),
	"gun_switch": Color(0.32, 0.56, 0.92),
	"heal": Color(0.24, 0.92, 0.54),
	"bag": Color(0.94, 0.64, 0.22),
}

var _built: bool = false
var _modal_bg: ColorRect = null
var _tab_buttons: Dictionary = {}
var _tab_pages: Dictionary = {}
var _cur_tab: String = "sound"

var _hud_editor: Control = null
var _hud_pads: Dictionary = {}
var _selected_pad_id: String = "fire"
var _sel_name_lbl: Label = null
var _size_slider: HSlider = null
var _size_val_lbl: Label = null
var _alpha_slider: HSlider = null
var _alpha_val_lbl: Label = null
var _syncing_sliders: bool = false

# Direct references to widgets so Reset / Reopen stays in sync
var _slider_widgets: Dictionary = {}
var _check_widgets: Dictionary = {}
var _choice_groups: Dictionary = {}


func _ready() -> void:
	layer = 40
	visible = false
	GameState.ensure_loaded()


func open_settings(initial_tab: String = "sound") -> void:
	GameState.ensure_loaded()
	if not _built:
		_build_all()
		_built = true
	visible = true
	if _modal_bg != null:
		_modal_bg.visible = true
	if _hud_editor != null:
		_hud_editor.visible = false
	_refresh_widget_values()
	_switch_tab(initial_tab)
	GameState.play_sfx(self, "ui")


func _close_settings() -> void:
	GameState.save_settings()
	GameState.apply_graphics_and_audio(get_viewport())
	settings_changed.emit()
	visible = false
	GameState.play_sfx(self, "ui")


func _build_all() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(root)

	_modal_bg = ColorRect.new()
	_modal_bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_modal_bg.color = Color(0.02, 0.04, 0.08, 0.80)
	root.add_child(_modal_bg)

	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	panel.anchor_left = 0.07
	panel.anchor_right = 0.93
	panel.anchor_top = 0.08
	panel.anchor_bottom = 0.92
	var ps := StyleBoxFlat.new()
	ps.bg_color = Color(0.06, 0.09, 0.15, 0.97)
	ps.border_color = Color(1.0, 0.72, 0.16, 0.90)
	ps.set_border_width_all(2)
	ps.set_corner_radius_all(12)
	ps.set_content_margin_all(18)
	panel.add_theme_stylebox_override("panel", ps)
	_modal_bg.add_child(panel)

	var outer_v := VBoxContainer.new()
	outer_v.add_theme_constant_override("separation", 12)
	panel.add_child(outer_v)

	# Header
	var hdr := HBoxContainer.new()
	outer_v.add_child(hdr)
	var title := _make_label("BATTLEFIELD SETTINGS", 24, Color(1.0, 0.84, 0.28))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	var close_b := _make_btn("SAVE & CLOSE", Color(0.92, 0.36, 0.12), Color.WHITE, Vector2(165, 42))
	close_b.pressed.connect(_close_settings)
	hdr.add_child(close_b)

	# Body Split: Left Tabs + Right Page
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	outer_v.add_child(body)

	var tab_col := VBoxContainer.new()
	tab_col.custom_minimum_size = Vector2(210, 0)
	tab_col.add_theme_constant_override("separation", 10)
	body.add_child(tab_col)

	var tabs := [
		{"id": "sound", "label": "SOUND"},
		{"id": "graphics", "label": "GRAPHICS"},
		{"id": "sensitivity", "label": "SENSITIVITY"},
		{"id": "controls", "label": "CONTROLS & HUD"},
	]
	for t in tabs:
		var tid: String = str(t["id"])
		var b := _make_btn(str(t["label"]), Color(0.11, 0.16, 0.24), Color.WHITE, Vector2(205, 52))
		b.pressed.connect(func() -> void:
			GameState.play_sfx(self, "ui")
			_switch_tab(tid)
		)
		tab_col.add_child(b)
		_tab_buttons[tid] = b

	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_child(scroll)

	var page_holder := Control.new()
	page_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(page_holder)

	for tid in ["sound", "graphics", "sensitivity", "controls"]:
		var page := VBoxContainer.new()
		page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		page.anchor_right = 1.0
		page.add_theme_constant_override("separation", 14)
		page_holder.add_child(page)
		_tab_pages[tid] = page

	_build_sound_page(_tab_pages["sound"] as VBoxContainer)
	_build_graphics_page(_tab_pages["graphics"] as VBoxContainer)
	_build_sensitivity_page(_tab_pages["sensitivity"] as VBoxContainer)
	_build_controls_page(_tab_pages["controls"] as VBoxContainer)

	_build_hud_editor(root)


func _switch_tab(tid: String) -> void:
	_cur_tab = tid
	for k in _tab_pages.keys():
		(_tab_pages[k] as Control).visible = (k == tid)
	for k in _tab_buttons.keys():
		var b := _tab_buttons[k] as Button
		var active: bool = (k == tid)
		_style_btn(b, Color(1.0, 0.68, 0.14) if active else Color(0.11, 0.16, 0.25), Color(0.06, 0.08, 0.12) if active else Color(0.88, 0.93, 1.0))


func _build_sound_page(page: VBoxContainer) -> void:
	page.add_child(_make_section_hdr("AUDIO & COMBAT SOUND MIXER"))
	_add_toggle_row(page, "Mute All Audio", "muted")
	_add_slider_row(page, "Master Volume", "master_vol", 0.0, 1.0, 0.05, true)
	_add_slider_row(page, "Combat SFX (Guns / Bomb / Shield / Melee)", "sfx_vol", 0.0, 1.0, 0.05, true)
	_add_slider_row(page, "UI & Menu Clicks", "ui_vol", 0.0, 1.0, 0.05, true)

	var test_row := HBoxContainer.new()
	test_row.add_theme_constant_override("separation", 10)
	page.add_child(test_row)
	for s_pair in [["TEST GUN", "gun"], ["TEST BOMB", "boom"], ["TEST SHIELD", "shield"], ["TEST KNIFE", "knife"]]:
		var b := _make_btn(s_pair[0], Color(0.14, 0.22, 0.34), Color.WHITE, Vector2(140, 42))
		var sk: String = s_pair[1]
		b.pressed.connect(func() -> void: GameState.play_sfx(self, sk))
		test_row.add_child(b)


func _build_graphics_page(page: VBoxContainer) -> void:
	page.add_child(_make_section_hdr("DISPLAY & VISUAL QUALITY"))
	_add_choice_row(page, "Graphics Quality", "quality", ["SMOOTH", "STANDARD", "ULTRA"], [0, 1, 2])
	_add_choice_row(page, "Anti-Aliasing (MSAA)", "msaa", ["OFF", "2X", "4X"], [0, 1, 2])
	_add_choice_row(page, "Frame Rate Cap", "fps_cap", ["30 FPS", "60 FPS"], [30, 60])
	_add_choice_row(page, "Match Sky & Weather", "weather", ["AUTO", "NOON", "SUNSET", "STORM", "NIGHT"], ["auto", "noon", "sunset", "storm", "night"])
	_add_toggle_row(page, "Dynamic 3D Sun Shadows", "shadows")


func _build_sensitivity_page(page: VBoxContainer) -> void:
	page.add_child(_make_section_hdr("AIM & CAMERA SENSITIVITY"))
	_add_slider_row(page, "General Free-Look & Camera", "general_sens", 0.3, 2.5, 0.05, false)
	_add_slider_row(page, "Scope / ADS Precision", "scope_sens", 0.3, 2.5, 0.05, false)
	_add_slider_row(page, "Parachute / Skydive Look", "parachute_sens", 0.3, 2.5, 0.05, false)

	var rst := _make_btn("RESET SENSITIVITY TO 100%", Color(0.20, 0.28, 0.42), Color.WHITE, Vector2(260, 44))
	rst.pressed.connect(func() -> void:
		GameState.settings["general_sens"] = 1.0
		GameState.settings["scope_sens"] = 0.75
		GameState.settings["parachute_sens"] = 1.0
		_refresh_widget_values()
		GameState.save_settings()
		GameState.play_sfx(self, "ui")
	)
	page.add_child(rst)


func _build_controls_page(page: VBoxContainer) -> void:
	page.add_child(_make_section_hdr("COMBAT CONTROLS & CUSTOM HUD"))
	_add_choice_row(page, "Bot Difficulty", "bot_difficulty", ["ROOKIE", "REGULAR", "ELITE"], [0, 1, 2])
	_add_toggle_row(page, "Auto Loot Pickup on Walk-Over", "auto_pickup")

	var info := _make_label(
		"• FIRE ONLY ON FIRE BUTTON: Tapping or dragging outside FIRE only turns your camera.\n" +
		"• GUN SW: Cycles Primary Gun / Secondary Gun / Melee (Hands -> Knife -> Desi Jharu).\n" +
		"• BOMB: Throws a parabolic 3D Frag Grenade with AoE blast.\n" +
		"• SHIELD: Deploys a 3D tactical Gloo-Wall barrier in front of your fighter.",
		15,
		Color(0.80, 0.88, 0.96)
	)
	page.add_child(info)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	page.add_child(row)

	var cust := _make_btn("CUSTOMIZE HUD LAYOUT (POS & SIZE)", Color(1.0, 0.56, 0.12), Color(0.06, 0.08, 0.12), Vector2(360, 56))
	cust.pressed.connect(_open_hud_editor)
	row.add_child(cust)

	var rst := _make_btn("RESET HUD DEFAULT", Color(0.22, 0.28, 0.38), Color.WHITE, Vector2(210, 56))
	rst.pressed.connect(func() -> void:
		GameState.reset_hud_layout()
		GameState.play_sfx(self, "ui")
	)
	row.add_child(rst)


func _build_hud_editor(root: Control) -> void:
	_hud_editor = Control.new()
	_hud_editor.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_hud_editor.visible = false
	root.add_child(_hud_editor)

	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.05, 0.09, 0.14, 0.93)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_hud_editor.add_child(bg)

	# Top floating toolbar for Size / Alpha / Reset / Save
	var bar_p := PanelContainer.new()
	bar_p.anchor_left = 0.08
	bar_p.anchor_right = 0.92
	bar_p.offset_top = 12
	bar_p.offset_bottom = 86
	var bs := StyleBoxFlat.new()
	bs.bg_color = Color(0.08, 0.12, 0.20, 0.96)
	bs.border_color = Color(1.0, 0.72, 0.18)
	bs.set_border_width_all(2)
	bs.set_corner_radius_all(10)
	bs.set_content_margin_all(10)
	bar_p.add_theme_stylebox_override("panel", bs)
	_hud_editor.add_child(bar_p)

	var hbox := HBoxContainer.new()
	hbox.add_theme_constant_override("separation", 14)
	bar_p.add_child(hbox)

	_sel_name_lbl = _make_label("TAP & DRAG ANY BUTTON · [FIRE]", 16, Color(1.0, 0.84, 0.26))
	_sel_name_lbl.custom_minimum_size = Vector2(250, 0)
	hbox.add_child(_sel_name_lbl)

	var sz_lbl := _make_label("SIZE", 14, Color(0.85, 0.92, 1.0))
	hbox.add_child(sz_lbl)
	_size_slider = HSlider.new()
	_size_slider.min_value = 0.65
	_size_slider.max_value = 1.60
	_size_slider.step = 0.05
	_size_slider.custom_minimum_size = Vector2(140, 32)
	_size_slider.value_changed.connect(_on_pad_slider_changed)
	hbox.add_child(_size_slider)
	_size_val_lbl = _make_label("100%", 14, Color.WHITE)
	_size_val_lbl.custom_minimum_size = Vector2(48, 0)
	hbox.add_child(_size_val_lbl)

	var al_lbl := _make_label("OPACITY", 14, Color(0.85, 0.92, 1.0))
	hbox.add_child(al_lbl)
	_alpha_slider = HSlider.new()
	_alpha_slider.min_value = 0.40
	_alpha_slider.max_value = 1.00
	_alpha_slider.step = 0.05
	_alpha_slider.custom_minimum_size = Vector2(120, 32)
	_alpha_slider.value_changed.connect(_on_pad_slider_changed)
	hbox.add_child(_alpha_slider)
	_alpha_val_lbl = _make_label("90%", 14, Color.WHITE)
	_alpha_val_lbl.custom_minimum_size = Vector2(46, 0)
	hbox.add_child(_alpha_val_lbl)

	var rst_b := _make_btn("RESET", Color(0.24, 0.30, 0.40), Color.WHITE, Vector2(96, 44))
	rst_b.pressed.connect(func() -> void:
		GameState.reset_hud_layout()
		_sync_editor_pads()
		GameState.play_sfx(self, "ui")
	)
	hbox.add_child(rst_b)

	var save_b := _make_btn("SAVE", Color(0.20, 0.80, 0.42), Color(0.04, 0.08, 0.06), Vector2(110, 44))
	save_b.pressed.connect(func() -> void:
		GameState.save_settings()
		_hud_editor.visible = false
		_modal_bg.visible = true
		GameState.play_sfx(self, "ui")
	)
	hbox.add_child(save_b)

	# Create draggable button pads for every entry in GameState.hud_layout
	for bid in GameState.hud_layout.keys():
		var cfg: Dictionary = GameState.hud_layout[bid]
		var r: float = float(CONTROL_BASE_RADII.get(bid, 36.0))
		var col: Color = CONTROL_COLORS.get(bid, Color(0.4, 0.7, 1.0)) as Color
		var pad := _HudPad.new(bid, str(cfg.get("label", bid)), r, col)
		pad.pad_selected.connect(func(pid: String) -> void: _select_editor_pad(pid))
		pad.pad_moved.connect(func(pid: String, nx: float, ny: float) -> void:
			GameState.hud_layout[pid]["nx"] = nx
			GameState.hud_layout[pid]["ny"] = ny
		)
		_hud_editor.add_child(pad)
		_hud_pads[bid] = pad


func _open_hud_editor() -> void:
	_modal_bg.visible = false
	_hud_editor.visible = true
	_sync_editor_pads()
	_select_editor_pad("fire")
	GameState.play_sfx(self, "ui")


func _sync_editor_pads() -> void:
	var vp_sz: Vector2 = get_viewport().get_visible_rect().size
	for bid in _hud_pads.keys():
		var pad := _hud_pads[bid] as _HudPad
		var cfg: Dictionary = GameState.hud_layout[bid]
		pad.apply_layout(vp_sz, float(cfg["nx"]), float(cfg["ny"]), float(cfg["scale"]), float(cfg["alpha"]), bid == _selected_pad_id)


func _select_editor_pad(bid: String) -> void:
	_selected_pad_id = bid
	var cfg: Dictionary = GameState.hud_layout[bid]
	_sel_name_lbl.text = "SELECTED: %s (DRAG TO MOVE)" % str(cfg.get("label", bid))
	_syncing_sliders = true
	_size_slider.value = float(cfg["scale"])
	_alpha_slider.value = float(cfg["alpha"])
	_size_val_lbl.text = "%d%%" % int(round(float(cfg["scale"]) * 100.0))
	_alpha_val_lbl.text = "%d%%" % int(round(float(cfg["alpha"]) * 100.0))
	_syncing_sliders = false
	_sync_editor_pads()


func _on_pad_slider_changed(_v: float) -> void:
	if _syncing_sliders:
		return
	var sc: float = _size_slider.value
	var al: float = _alpha_slider.value
	GameState.hud_layout[_selected_pad_id]["scale"] = sc
	GameState.hud_layout[_selected_pad_id]["alpha"] = al
	_size_val_lbl.text = "%d%%" % int(round(sc * 100.0))
	_alpha_val_lbl.text = "%d%%" % int(round(al * 100.0))
	_sync_editor_pads()


# --- Settings Row Builders ---
func _add_slider_row(parent: VBoxContainer, label_txt: String, key: String, min_v: float, max_v: float, step_v: float, as_pct: bool) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := _make_label(label_txt, 16, Color(0.92, 0.96, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.custom_minimum_size = Vector2(220, 34)
	row.add_child(sl)

	var val_lbl := _make_label("", 16, Color(1.0, 0.82, 0.24))
	val_lbl.custom_minimum_size = Vector2(72, 0)
	val_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(val_lbl)

	sl.value_changed.connect(func(v: float) -> void:
		GameState.settings[key] = v
		val_lbl.text = ("%d%%" % int(round(v * 100.0))) if as_pct else ("%.2fx" % v)
		GameState.apply_graphics_and_audio(get_viewport())
		settings_changed.emit()
	)
	_slider_widgets[key] = {"sl": sl, "lbl": val_lbl, "pct": as_pct}


func _add_toggle_row(parent: VBoxContainer, label_txt: String, key: String) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	parent.add_child(row)

	var lbl := _make_label(label_txt, 16, Color(0.92, 0.96, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var cb := CheckButton.new()
	cb.custom_minimum_size = Vector2(110, 38)
	cb.toggled.connect(func(on: bool) -> void:
		GameState.settings[key] = on
		cb.text = "ON" if on else "OFF"
		GameState.apply_graphics_and_audio(get_viewport())
		settings_changed.emit()
		GameState.play_sfx(self, "ui")
	)
	row.add_child(cb)
	_check_widgets[key] = cb


func _add_choice_row(parent: VBoxContainer, label_txt: String, key: String, labels: Array, values: Array) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl := _make_label(label_txt, 16, Color(0.92, 0.96, 1.0))
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(lbl)

	var btns: Array = []
	for i in labels.size():
		var val: Variant = values[i]
		var b := _make_btn(str(labels[i]), Color(0.14, 0.20, 0.30), Color.WHITE, Vector2(108, 42))
		b.pressed.connect(func() -> void:
			GameState.settings[key] = val
			_refresh_widget_values()
			GameState.apply_graphics_and_audio(get_viewport())
			settings_changed.emit()
			GameState.play_sfx(self, "ui")
		)
		row.add_child(b)
		btns.append({"btn": b, "val": val})
	_choice_groups[key] = btns


func _refresh_widget_values() -> void:
	for k in _slider_widgets.keys():
		var d: Dictionary = _slider_widgets[k]
		var sl := d["sl"] as HSlider
		var val_lbl := d["lbl"] as Label
		var v: float = float(GameState.settings[k])
		sl.set_block_signals(true)
		sl.value = v
		sl.set_block_signals(false)
		val_lbl.text = ("%d%%" % int(round(v * 100.0))) if bool(d["pct"]) else ("%.2fx" % v)

	for k in _check_widgets.keys():
		var cb := _check_widgets[k] as CheckButton
		var on: bool = bool(GameState.settings[k])
		cb.set_block_signals(true)
		cb.button_pressed = on
		cb.text = "ON" if on else "OFF"
		cb.set_block_signals(false)

	for k in _choice_groups.keys():
		var cur_v: Variant = GameState.settings[k]
		for entry in _choice_groups[k]:
			var b := entry["btn"] as Button
			var active: bool = (entry["val"] == cur_v)
			_style_btn(b, Color(1.0, 0.68, 0.14) if active else Color(0.14, 0.20, 0.30), Color(0.06, 0.08, 0.12) if active else Color.WHITE)


func _make_section_hdr(txt: String) -> Label:
	return _make_label(txt, 18, Color(1.0, 0.78, 0.22))


func _make_label(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _make_btn(txt: String, bg: Color, fg: Color, min_sz: Vector2) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", 15)
	_style_btn(b, bg, fg)
	return b


func _style_btn(b: Button, bg: Color, fg: Color) -> void:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = Color(1.0, 1.0, 1.0, 0.28)
	st.set_border_width_all(1)
	st.set_corner_radius_all(6)
	b.add_theme_stylebox_override("normal", st)
	b.add_theme_stylebox_override("hover", st)
	b.add_theme_stylebox_override("pressed", st)
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)


class _HudPad:
	extends Control

	signal pad_selected(pad_id: String)
	signal pad_moved(pad_id: String, nx: float, ny: float)

	var pad_id: String = ""
	var label_txt: String = ""
	var base_radius: float = 36.0
	var pad_color: Color = Color.CYAN
	var is_selected: bool = false
	var _dragging: bool = false
	var _drag_offset := Vector2.ZERO

	func _init(p_id: String, p_lbl: String, p_r: float, p_col: Color) -> void:
		pad_id = p_id
		label_txt = p_lbl
		base_radius = p_r
		pad_color = p_col
		mouse_filter = Control.MOUSE_FILTER_STOP

	func apply_layout(vp_sz: Vector2, nx: float, ny: float, sc: float, al: float, sel: bool) -> void:
		is_selected = sel
		var r: float = base_radius * sc
		size = Vector2(r * 2.0, r * 2.0)
		position = Vector2(nx * vp_sz.x - r, ny * vp_sz.y - r)
		modulate.a = al
		queue_redraw()

	func _gui_input(event: InputEvent) -> void:
		if event is InputEventMouseButton:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				if mb.pressed:
					_dragging = true
					_drag_offset = get_global_mouse_position() - (position + size * 0.5)
					pad_selected.emit(pad_id)
				else:
					_dragging = false
				accept_event()
		elif event is InputEventMouseMotion and _dragging:
			var vp_sz: Vector2 = get_viewport().get_visible_rect().size
			var center: Vector2 = get_global_mouse_position() - _drag_offset
			var nx: float = clampf(center.x / maxf(1.0, vp_sz.x), 0.05, 0.95)
			var ny: float = clampf(center.y / maxf(1.0, vp_sz.y), 0.17, 0.93)
			position = Vector2(nx * vp_sz.x - size.x * 0.5, ny * vp_sz.y - size.y * 0.5)
			pad_moved.emit(pad_id, nx, ny)
			accept_event()

	func _draw() -> void:
		var r: float = size.x * 0.5
		var c := size * 0.5
		draw_circle(c, r, Color(pad_color.r, pad_color.g, pad_color.b, 0.42))
		var b_col := Color(1.0, 0.88, 0.22) if is_selected else Color.WHITE
		draw_arc(c, r, 0.0, TAU, 36, b_col, 4.0 if is_selected else 2.2)
		var f: Font = ThemeDB.fallback_font
		var tw: float = f.get_string_size(label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
		draw_string(f, Vector2(c.x - tw * 0.5, c.y + 5.0), label_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
