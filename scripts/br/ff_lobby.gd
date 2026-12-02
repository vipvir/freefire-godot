class_name FreeFireLobby
extends CanvasLayer

signal start_match_pressed()
signal cycle_character_pressed()
signal cycle_weapon_pressed()
signal toggle_view_mode_pressed()
signal spin_stage_dragged(delta_x: float)

var _char_label: Label
var _char_desc: Label
var _gun_label: Label
var _view_btn: Button
var _stage_drag_id: int = -1
var _mouse_dragging: bool = false


func _ready() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS
	_build_ui()


func sync_lobby(skin_label: String, weapon_name: String, is_25d: bool) -> void:
	if _char_label != null:
		_char_label.text = skin_label
	if _char_desc != null:
		if "জরিনা" in skin_label:
			_char_desc.text = "Keraniganj Heroine · দেশীয় অ্যাকশন ফাইটার"
		else:
			_char_desc.text = "Battle Royale Fighter"
	if _gun_label != null:
		_gun_label.text = "Weapon: " + weapon_name.to_upper()
	if _view_btn != null:
		_view_btn.text = "ক্যামেরা: ২.৫ডি (2.5D)" if is_25d else "ক্যামেরা: ফ্রীফায়ার ৩ডি (3D)"


func _input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed and _stage_drag_id == -1:
			var rect := get_viewport().get_visible_rect()
			if t.position.x > rect.size.x * 0.26 and t.position.x < rect.size.x * 0.74:
				_stage_drag_id = t.index
		elif not t.pressed and t.index == _stage_drag_id:
			_stage_drag_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _stage_drag_id:
			spin_stage_dragged.emit(d.relative.x)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			_mouse_dragging = mb.pressed
	elif event is InputEventMouseMotion and _mouse_dragging:
		var mm := event as InputEventMouseMotion
		spin_stage_dragged.emit(mm.relative.x)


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

	# Top Free Fire Lobby Header Bar
	var top_bar := _panel(Color(0.05, 0.08, 0.14, 0.82), Color(1.0, 0.72, 0.18, 0.45), 10)
	top_bar.anchor_right = 1.0
	top_bar.offset_left = 24
	top_bar.offset_top = 18
	top_bar.offset_right = -24
	top_bar.offset_bottom = 84
	root.add_child(top_bar)

	var top_h := HBoxContainer.new()
	top_h.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_h.add_theme_constant_override("separation", 24)
	var top_m := MarginContainer.new()
	top_m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	top_m.add_theme_constant_override("margin_left", 20)
	top_m.add_theme_constant_override("margin_right", 20)
	top_bar.add_child(top_m)
	top_m.add_child(top_h)

	var title := _lbl("FREE FIRE · কেরানীগঞ্জ EDITION", 26, Color(1.0, 0.82, 0.24))
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(title)
	top_h.add_child(_lbl("LVL 12 · জরিনা", 20, Color(0.82, 0.94, 1.0)))
	top_h.add_child(_lbl("🪙 2,450   💎 180", 20, Color(1.0, 0.90, 0.45)))

	# Left Dock: Character & Weapon Loadout
	var left_panel := _panel(Color(0.05, 0.08, 0.14, 0.82), Color(1.0, 1.0, 1.0, 0.22), 14)
	left_panel.position = Vector2(24, 108)
	left_panel.size = Vector2(360, 290)
	root.add_child(left_panel)

	var lv := VBoxContainer.new()
	lv.add_theme_constant_override("separation", 12)
	var lm := MarginContainer.new()
	lm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	lm.add_theme_constant_override("margin_left", 16)
	lm.add_theme_constant_override("margin_right", 16)
	lm.add_theme_constant_override("margin_top", 14)
	lm.add_theme_constant_override("margin_bottom", 14)
	left_panel.add_child(lm)
	lm.add_child(lv)

	lv.add_child(_lbl("CHARACTER · ক্যারেক্টার", 15, Color(0.70, 0.82, 1.0)))
	_char_label = _lbl("জরিনা (Jorina)", 26, Color(1.0, 0.86, 0.35))
	lv.add_child(_char_label)
	_char_desc = _lbl("Keraniganj Heroine · দেশীয় অ্যাকশন ফাইটার", 15, Color(0.86, 0.90, 0.96))
	lv.add_child(_char_desc)

	var char_btn := _btn("Switch Hero ↻", Color(0.18, 0.34, 0.58), 44)
	char_btn.pressed.connect(func() -> void: cycle_character_pressed.emit())
	lv.add_child(char_btn)

	_gun_label = _lbl("Weapon: AK47", 20, Color(0.95, 0.95, 1.0))
	lv.add_child(_gun_label)

	var gun_btn := _btn("Change Gun ⇄", Color(0.24, 0.30, 0.42), 44)
	gun_btn.pressed.connect(func() -> void: cycle_weapon_pressed.emit())
	lv.add_child(gun_btn)

	# Swipe hint at bottom center
	var hint := _lbl("◀ Swipe center to rotate জরিনা 360° ▶", 18, Color(1.0, 1.0, 1.0, 0.82))
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -220
	hint.offset_right = 220
	hint.offset_top = -54
	hint.offset_bottom = -20
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)

	# Right Bottom Launch Dock: Map Card + View Mode + START Button
	var right_panel := _panel(Color(0.05, 0.08, 0.14, 0.85), Color(1.0, 0.72, 0.18, 0.45), 14)
	right_panel.anchor_left = 1.0
	right_panel.anchor_right = 1.0
	right_panel.anchor_top = 1.0
	right_panel.anchor_bottom = 1.0
	right_panel.offset_left = -384
	right_panel.offset_right = -24
	right_panel.offset_top = -270
	right_panel.offset_bottom = -22
	root.add_child(right_panel)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 12)
	var rm := MarginContainer.new()
	rm.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rm.add_theme_constant_override("margin_left", 16)
	rm.add_theme_constant_override("margin_right", 16)
	rm.add_theme_constant_override("margin_top", 14)
	rm.add_theme_constant_override("margin_bottom", 14)
	right_panel.add_child(rm)
	rm.add_child(rv)

	rv.add_child(_lbl("MAP · ম্যাপ সিলেক্ট", 15, Color(0.70, 0.82, 1.0)))
	rv.add_child(_lbl("কেরানীগঞ্জ (Keraniganj)", 24, Color(0.45, 0.95, 0.58)))
	rv.add_child(_lbl("শহর + গ্রাম মিক্স · পুকুর, চায়ের দোকান, সিএনজি", 14, Color(0.88, 0.92, 0.96)))

	_view_btn = _btn("ক্যামেরা: ২.৫ডি (2.5D)", Color(0.18, 0.42, 0.62), 46)
	_view_btn.pressed.connect(func() -> void: toggle_view_mode_pressed.emit())
	rv.add_child(_view_btn)

	var start_btn := _btn("START MATCH", Color(0.92, 0.52, 0.08), 64)
	start_btn.add_theme_font_size_override("font_size", 26)
	start_btn.pressed.connect(func() -> void: start_match_pressed.emit())
	rv.add_child(start_btn)


func _panel(bg: Color, border: Color, radius: int) -> Panel:
	var p := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(radius)
	p.add_theme_stylebox_override("panel", sb)
	return p


func _btn(text: String, bg: Color, h: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(220, h)
	b.add_theme_font_size_override("font_size", 18)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(10)
	b.add_theme_stylebox_override("normal", sb)
	var sb_hover := sb.duplicate() as StyleBoxFlat
	sb_hover.bg_color = bg.lightened(0.12)
	b.add_theme_stylebox_override("hover", sb_hover)
	return b


func _lbl(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l
