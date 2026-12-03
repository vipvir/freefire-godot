class_name LobbyUI
extends CanvasLayer

signal character_selected(char_id: String)
signal weapon_selected(weapon_id: String)
signal vault_style_selected(style_idx: int)
signal outfit_selected(outfit_id: String)
signal headgear_selected(head_id: String)
signal backpack_selected(pack_id: String)
signal gun_skin_selected(skin_id: String)
signal gun_inspect_toggled(enabled: bool)
signal mode_selected(mode_id: String)
signal zoom_toggled()
signal start_pressed()
signal stage_dragged(dx: float)
signal settings_applied()

const CHARACTERS := [
	{"id": "jorina", "name": "JORINA", "tag": "Keraniganj Heroine", "skill": "URBAN DASH: +15% Sprint Speed & Fast Reload"},
	{"id": "ksk", "name": "COMMANDO", "tag": "Tactical KSK Recon", "skill": "IRON GRIP: -20% Rifle Recoil & Armor +15"},
	{"id": "survivor", "name": "ARIA", "tag": "Wasteland Survivor", "skill": "SCAVENGER: +25% Medkit Speed & Backpack"},
	{"id": "winter", "name": "VIKTOR", "tag": "Winter Vanguard", "skill": "COLD BLOOD: +20% AR Damage & Frost Shield"},
	{"id": "widow", "name": "NATASHA", "tag": "Shadow Operative", "skill": "SILENT STEP: +18% Crouch Speed & Scope Aim"},
]

const WEAPONS := [
	{"id": "jharu", "name": "DESI JHARU", "cls": "MELEE SIGNATURE", "dmg": 99, "rate": 78, "rng": 22},
	{"id": "knife", "name": "COMBAT KNIFE", "cls": "MELEE BLADE", "dmg": 84, "rate": 90, "rng": 18},
	{"id": "fists", "name": "BARE HANDS", "cls": "MARTIAL FISTS", "dmg": 62, "rate": 92, "rng": 14},
	{"id": "ak47", "name": "AK47", "cls": "ASSAULT RIFLE", "dmg": 78, "rate": 64, "rng": 76},
	{"id": "groza", "name": "GROZA", "cls": "ASSAULT RIFLE", "dmg": 82, "rate": 72, "rng": 80},
	{"id": "ump", "name": "UMP", "cls": "SMG", "dmg": 54, "rate": 86, "rng": 52},
	{"id": "m1887", "name": "M1887", "cls": "SHOTGUN", "dmg": 96, "rate": 38, "rng": 30},
	{"id": "kar98k", "name": "KAR98K", "cls": "SNIPER", "dmg": 98, "rate": 24, "rng": 98},
	{"id": "deagle", "name": "DESERT EAGLE", "cls": "PISTOL", "dmg": 68, "rate": 46, "rng": 48},
]

const VAULT_STYLES := [
	{"name": "Crimson Gold", "scarf": Color(0.84, 0.14, 0.28), "trim": Color(0.95, 0.78, 0.22)},
	{"name": "Royal Teal", "scarf": Color(0.08, 0.62, 0.64), "trim": Color(0.96, 0.86, 0.42)},
	{"name": "Emerald Dhaka", "scarf": Color(0.10, 0.58, 0.28), "trim": Color(0.92, 0.22, 0.22)},
	{"name": "Midnight Onyx", "scarf": Color(0.16, 0.18, 0.26), "trim": Color(0.30, 0.82, 1.0)},
]

const MODES := [
	{"id": "br_keraniganj", "title": "BR-RANKED · KERANIGANJ", "sub": "2.5D Tactical · Town + Village"},
	{"id": "cs_keraniganj", "title": "CLASH SQUAD · KERANIGANJ", "sub": "4v4 Fast Arena · Town Market"},
	{"id": "training", "title": "TRAINING GROUNDS", "sub": "Practice Weapons & Aim"},
]

var _profile_name_lbl: Label
var _avatar_lbl: Label
var _mode_title_lbl: Label
var _mode_sub_lbl: Label
var _drawer_panel: Panel
var _drawer_title: Label
var _drawer_body: VBoxContainer
var _toast_lbl: Label
var _toast_timer: float = 0.0
var _active_drawer: String = ""

var _current_char: String = "jorina"
var _current_weapon: String = "jharu"
var _current_weapon_cat: String = "AR"
var _current_vault: int = 0
var _current_vault_tab: String = "dress"
var _inspect_gun_view: bool = false
var _current_mode: String = "br_keraniganj"

var _drag_touch_id: int = -1
var _mouse_down: bool = false
var _interactive_blocks: Array[Control] = []
var _settings_overlay: SettingsOverlay = null


func _ready() -> void:
	layer = 5
	process_mode = Node.PROCESS_MODE_ALWAYS
	GameState.ensure_loaded()
	_current_char = GameState.selected_char
	_current_weapon = GameState.selected_weapon
	_build_ui()
	_profile_name_lbl.text = _find_char_name(_current_char)
	if _avatar_lbl != null:
		_avatar_lbl.text = _profile_name_lbl.text.substr(0, 1)
	_settings_overlay = SettingsOverlay.new()
	_settings_overlay.settings_changed.connect(func() -> void: settings_applied.emit())
	add_child(_settings_overlay)


func _find_char_name(c_id: String) -> String:
	for ch in CHARACTERS:
		if str(ch["id"]) == c_id:
			return str(ch["name"])
	return "JORINA"


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0:
			_toast_lbl.visible = false


func _input(event: InputEvent) -> void:
	if _settings_overlay != null and _settings_overlay.visible:
		_drag_touch_id = -1
		_mouse_down = false
		return
	if event is InputEventScreenTouch:
		var t := event as InputEventScreenTouch
		if t.pressed:
			if not _is_over_ui(t.position) and _drag_touch_id == -1:
				_drag_touch_id = t.index
		elif t.index == _drag_touch_id:
			_drag_touch_id = -1
	elif event is InputEventScreenDrag:
		var d := event as InputEventScreenDrag
		if d.index == _drag_touch_id:
			stage_dragged.emit(d.relative.x)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not _is_over_ui(mb.position):
				_mouse_down = true
			elif not mb.pressed:
				_mouse_down = false
	elif event is InputEventMouseMotion and _mouse_down:
		var mm := event as InputEventMouseMotion
		stage_dragged.emit(mm.relative.x)


func show_toast(msg: String) -> void:
	_toast_lbl.text = msg
	_toast_lbl.visible = true
	_toast_timer = 2.6


func _is_over_ui(pos: Vector2) -> bool:
	for ctrl in _interactive_blocks:
		if ctrl != null and ctrl.visible and ctrl.get_global_rect().has_point(pos):
			return true
	return false


func _open_settings_modal() -> void:
	if _settings_overlay != null:
		_settings_overlay.open_settings("sound")


func _open_drawer(kind: String) -> void:
	if _active_drawer == kind and _drawer_panel.visible:
		_drawer_panel.visible = false
		_active_drawer = ""
		if _inspect_gun_view:
			_inspect_gun_view = false
			gun_inspect_toggled.emit(false)
		return

	_active_drawer = kind
	_drawer_panel.visible = not kind.is_empty()
	if not _drawer_panel.visible:
		if _inspect_gun_view:
			_inspect_gun_view = false
			gun_inspect_toggled.emit(false)
		return

	for c in _drawer_body.get_children():
		c.queue_free()

	match kind:
		"character":
			_drawer_title.text = "CHARACTER INVENTORY · SELECT HERO"
			for ch in CHARACTERS:
				var c_id: String = str(ch["id"])
				var is_sel: bool = c_id == _current_char
				var card := _make_item_btn(
					("[%s]  %s  ★ EQUIPPED" if is_sel else "[%s]  %s") % [str(ch["name"]).substr(0, 1), str(ch["name"])],
					"%s  |  %s" % [str(ch["tag"]), str(ch["skill"])],
					Color(0.95, 0.65, 0.10, 0.28) if is_sel else Color(0.08, 0.13, 0.22, 0.90),
					Color(1.0, 0.78, 0.18) if is_sel else Color(0.28, 0.42, 0.60),
					96
				)
				card.pressed.connect(func() -> void:
					_current_char = c_id
					_profile_name_lbl.text = str(ch["name"])
					if _avatar_lbl != null:
						_avatar_lbl.text = str(ch["name"]).substr(0, 1)
					GameState.selected_char = c_id
					GameState.save_settings()
					character_selected.emit(c_id)
					_open_drawer("")
					_open_drawer("character")
				)
				_drawer_body.add_child(card)
		"weapon":
			_drawer_title.text = "GUN SCREEN · ARMORY & SKINS"
			_build_armory_section()
		"vault":
			_drawer_title.text = "VAULT · DRESS, HELMET & BACKPACK"
			_build_vault_section()
		"mode":
			_drawer_title.text = "SELECT MAP / MODE"
			for md in MODES:
				var m_id: String = str(md["id"])
				var is_sel: bool = m_id == _current_mode
				var card := _make_item_btn(
					("%s  [ACTIVE]" if is_sel else "%s") % str(md["title"]),
					str(md["sub"]),
					Color(0.95, 0.65, 0.10, 0.25) if is_sel else Color(0.10, 0.16, 0.26, 0.88),
					Color(1.0, 0.78, 0.18) if is_sel else Color(0.32, 0.44, 0.62),
					80
				)
				card.pressed.connect(func() -> void:
					_current_mode = m_id
					_mode_title_lbl.text = str(md["title"])
					_mode_sub_lbl.text = str(md["sub"])
					mode_selected.emit(m_id)
					_open_drawer("")
				)
				_drawer_body.add_child(card)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	# 1. Top-Left Free Fire Player Profile Banner
	var prof := _SlantedPanel.new(Color(0.05, 0.08, 0.14, 0.88), Color(1.0, 0.72, 0.16, 0.90), 14.0)
	prof.position = Vector2(24, 18)
	prof.size = Vector2(406, 84)
	root.add_child(prof)
	_interactive_blocks.append(prof)

	var avatar := _SlantedPanel.new(Color(0.84, 0.16, 0.28, 1.0), Color(1.0, 0.84, 0.30, 1.0), 8.0)
	avatar.position = Vector2(14, 11)
	avatar.size = Vector2(62, 62)
	prof.add_child(avatar)
	_avatar_lbl = _lbl("J", 32, Color.WHITE)
	_avatar_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	avatar.add_child(_avatar_lbl)

	_profile_name_lbl = _lbl("JORINA", 24, Color.WHITE)
	_profile_name_lbl.position = Vector2(90, 10)
	prof.add_child(_profile_name_lbl)

	var rank_lbl := _lbl("LV. 12  ·  BR-RANKED HEROIC", 14, Color(1.0, 0.82, 0.30))
	rank_lbl.position = Vector2(90, 41)
	prof.add_child(rank_lbl)

	var exp_bg := ColorRect.new()
	exp_bg.color = Color(0.16, 0.22, 0.32)
	exp_bg.position = Vector2(90, 65)
	exp_bg.size = Vector2(276, 6)
	prof.add_child(exp_bg)
	var exp_fill := ColorRect.new()
	exp_fill.color = Color(1.0, 0.72, 0.14)
	exp_fill.size = Vector2(198, 6)
	exp_bg.add_child(exp_fill)

	# 2. Top-Right Currency & System Strip
	var tr_bar := HBoxContainer.new()
	tr_bar.anchor_left = 1.0
	tr_bar.anchor_right = 1.0
	tr_bar.offset_left = -660
	tr_bar.offset_right = -24
	tr_bar.offset_top = 18
	tr_bar.offset_bottom = 68
	tr_bar.alignment = BoxContainer.ALIGNMENT_END
	tr_bar.add_theme_constant_override("separation", 10)
	root.add_child(tr_bar)
	_interactive_blocks.append(tr_bar)

	tr_bar.add_child(_make_currency_pill("12,450", Color(1.0, 0.78, 0.20), false))
	tr_bar.add_child(_make_currency_pill("350", Color(0.32, 0.86, 1.0), true))

	for icon_lbl in ["MAIL", "FRIENDS", "SETTINGS"]:
		var is_set: bool = icon_lbl == "SETTINGS"
		var b := _SlantedButton.new(
			icon_lbl,
			Color(0.92, 0.56, 0.12, 0.96) if is_set else Color(0.06, 0.10, 0.17, 0.90),
			Color(1.0, 0.88, 0.42) if is_set else Color(0.42, 0.56, 0.76, 0.75),
			Color(0.06, 0.08, 0.12) if is_set else Color.WHITE,
			14,
			8.0
		)
		b.custom_minimum_size = Vector2(106 if is_set else 84, 46)
		b.pressed.connect(func() -> void:
			if is_set:
				_open_settings_modal()
			else:
				show_toast("%s opened" % icon_lbl)
		)
		tr_bar.add_child(b)

	# 3. Left Free Fire Navigation Rail with Icon Badges
	var left_rail := VBoxContainer.new()
	left_rail.position = Vector2(24, 126)
	left_rail.size = Vector2(236, 430)
	left_rail.add_theme_constant_override("separation", 10)
	root.add_child(left_rail)
	_interactive_blocks.append(left_rail)

	var nav_items := [
		{"id": "store", "label": "STORE", "code": "ST", "accent": Color(1.0, 0.65, 0.14)},
		{"id": "luck", "label": "LUCK ROYALE", "code": "LR", "accent": Color(0.95, 0.32, 0.58)},
		{"id": "vault", "label": "VAULT", "code": "VT", "accent": Color(0.28, 0.82, 1.0)},
		{"id": "weapon", "label": "WEAPON", "code": "WP", "accent": Color(1.0, 0.78, 0.22)},
		{"id": "character", "label": "CHARACTER", "code": "CH", "accent": Color(0.32, 0.92, 0.54)},
		{"id": "pet", "label": "PET", "code": "PT", "accent": Color(0.70, 0.52, 1.0)},
	]
	for item in nav_items:
		var nav_id: String = str(item["id"])
		var nav_lbl: String = str(item["label"])
		var nav_col: Color = item["accent"] as Color
		var btn := _SlantedButton.new(
			"      " + nav_lbl,
			Color(0.05, 0.09, 0.16, 0.90),
			nav_col,
			Color(0.96, 0.98, 1.0),
			17,
			10.0
		)
		btn.custom_minimum_size = Vector2(226, 54)
		var badge := _SlantedPanel.new(nav_col, Color.WHITE, 4.0)
		badge.position = Vector2(14, 11)
		badge.size = Vector2(32, 32)
		badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var b_lbl := _lbl(str(item["code"]), 13, Color(0.06, 0.08, 0.12))
		b_lbl.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		b_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		b_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		badge.add_child(b_lbl)
		btn.add_child(badge)

		btn.pressed.connect(func() -> void:
			if nav_id in ["character", "weapon", "vault"]:
				_open_drawer(nav_id)
			else:
				show_toast("%s — Coming in next update!" % nav_lbl)
		)
		left_rail.add_child(btn)

	# 4. Slide-Out Free Fire Inventory Drawer (Wide 540px obsidian+gold)
	_drawer_panel = Panel.new()
	_drawer_panel.position = Vector2(268, 118)
	_drawer_panel.size = Vector2(540, 574)
	_drawer_panel.visible = false
	var d_sb := StyleBoxFlat.new()
	d_sb.bg_color = Color(0.05, 0.08, 0.14, 0.94)
	d_sb.border_color = Color(1.0, 0.74, 0.18, 0.85)
	d_sb.set_border_width_all(2)
	d_sb.set_corner_radius_all(10)
	_drawer_panel.add_theme_stylebox_override("panel", d_sb)
	root.add_child(_drawer_panel)
	_interactive_blocks.append(_drawer_panel)

	var d_vbox := VBoxContainer.new()
	d_vbox.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d_vbox.add_theme_constant_override("separation", 10)
	var d_margin := MarginContainer.new()
	d_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	d_margin.add_theme_constant_override("margin_left", 16)
	d_margin.add_theme_constant_override("margin_right", 16)
	d_margin.add_theme_constant_override("margin_top", 14)
	d_margin.add_theme_constant_override("margin_bottom", 14)
	_drawer_panel.add_child(d_margin)
	d_margin.add_child(d_vbox)

	var d_header := HBoxContainer.new()
	d_vbox.add_child(d_header)
	_drawer_title = _lbl("CHARACTER ROSTER", 20, Color(1.0, 0.80, 0.24))
	_drawer_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	d_header.add_child(_drawer_title)
	var close_btn := Button.new()
	close_btn.text = "X"
	close_btn.custom_minimum_size = Vector2(40, 34)
	close_btn.pressed.connect(func() -> void: _open_drawer(""))
	d_header.add_child(close_btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	d_vbox.add_child(scroll)
	_drawer_body = VBoxContainer.new()
	_drawer_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_drawer_body.add_theme_constant_override("separation", 10)
	scroll.add_child(_drawer_body)

	# 5. Right Side Squad & Camera Zoom Bar
	var squad_panel := _SlantedPanel.new(Color(0.05, 0.08, 0.14, 0.88), Color(0.32, 0.78, 1.0, 0.75), 10.0)
	squad_panel.anchor_left = 1.0
	squad_panel.anchor_right = 1.0
	squad_panel.offset_left = -226
	squad_panel.offset_right = -24
	squad_panel.offset_top = 126
	squad_panel.offset_bottom = 356
	root.add_child(squad_panel)
	_interactive_blocks.append(squad_panel)

	var sq_v := VBoxContainer.new()
	sq_v.position = Vector2(22, 14)
	sq_v.size = Vector2(158, 206)
	sq_v.add_theme_constant_override("separation", 10)
	squad_panel.add_child(sq_v)
	sq_v.add_child(_lbl("SQUAD  1 / 4", 16, Color(0.55, 0.86, 1.0)))

	for slot_i in 2:
		var invite := _SlantedButton.new("+ INVITE", Color(0.11, 0.18, 0.28, 0.9), Color(0.38, 0.52, 0.72), Color(0.86, 0.92, 1.0), 15, 6.0)
		invite.custom_minimum_size = Vector2(150, 40)
		invite.pressed.connect(func() -> void: show_toast("Squad Invite Ready"))
		sq_v.add_child(invite)

	var zoom_btn := _SlantedButton.new("ZOOM VIEW", Color(0.14, 0.24, 0.38, 0.95), Color(1.0, 0.74, 0.18), Color.WHITE, 15, 6.0)
	zoom_btn.custom_minimum_size = Vector2(150, 44)
	zoom_btn.pressed.connect(func() -> void: zoom_toggled.emit())
	sq_v.add_child(zoom_btn)

	# 6. Bottom-Left Featured Event Card
	var event_card := _SlantedPanel.new(Color(0.05, 0.08, 0.14, 0.88), Color(1.0, 0.72, 0.16, 0.80), 12.0)
	event_card.anchor_top = 1.0
	event_card.anchor_bottom = 1.0
	event_card.offset_left = 24
	event_card.offset_right = 380
	event_card.offset_top = -108
	event_card.offset_bottom = -22
	root.add_child(event_card)
	_interactive_blocks.append(event_card)

	var ev_t1 := _lbl("FEATURED HERO · JORINA", 17, Color(1.0, 0.82, 0.24))
	ev_t1.position = Vector2(24, 14)
	event_card.add_child(ev_t1)
	var ev_t2 := _lbl("NEW MAP: KERANIGANJ (TOWN + VILLAGE)", 14, Color(0.86, 0.92, 1.0))
	ev_t2.position = Vector2(24, 44)
	event_card.add_child(ev_t2)

	# 7. Swipe Hint
	var hint := _lbl("◀  SWIPE CENTER TO ROTATE 360°  ▶", 16, Color(0.90, 0.94, 1.0, 0.78))
	hint.anchor_left = 0.5
	hint.anchor_right = 0.5
	hint.anchor_top = 1.0
	hint.anchor_bottom = 1.0
	hint.offset_left = -200
	hint.offset_right = 200
	hint.offset_top = -46
	hint.offset_bottom = -18
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	root.add_child(hint)

	# 8. Bottom-Right Launch Cluster: Mode Card + Iconic Golden START Button
	var br_box := VBoxContainer.new()
	br_box.anchor_left = 1.0
	br_box.anchor_right = 1.0
	br_box.anchor_top = 1.0
	br_box.anchor_bottom = 1.0
	br_box.offset_left = -396
	br_box.offset_right = -24
	br_box.offset_top = -220
	br_box.offset_bottom = -22
	br_box.add_theme_constant_override("separation", 12)
	root.add_child(br_box)
	_interactive_blocks.append(br_box)

	var mode_btn := _SlantedButton.new("", Color(0.05, 0.10, 0.18, 0.94), Color(0.32, 0.80, 1.0, 0.95), Color.WHITE, 16, 14.0)
	mode_btn.custom_minimum_size = Vector2(360, 82)
	mode_btn.pressed.connect(func() -> void: _open_drawer("mode"))
	br_box.add_child(mode_btn)

	_mode_title_lbl = _lbl("BR-RANKED · KERANIGANJ", 20, Color(0.45, 0.94, 1.0))
	_mode_title_lbl.position = Vector2(26, 14)
	mode_btn.add_child(_mode_title_lbl)

	_mode_sub_lbl = _lbl("2.5D Tactical · Town + Village  [TAP TO CHANGE]", 13, Color(0.86, 0.92, 1.0))
	_mode_sub_lbl.position = Vector2(26, 46)
	mode_btn.add_child(_mode_sub_lbl)

	var start_btn := _SlantedButton.new(
		"START",
		Color(1.0, 0.72, 0.04, 1.0),
		Color(1.0, 0.92, 0.45, 1.0),
		Color(0.07, 0.08, 0.10, 1.0),
		34,
		18.0
	)
	start_btn.custom_minimum_size = Vector2(360, 92)
	start_btn.pressed.connect(func() -> void: start_pressed.emit())
	br_box.add_child(start_btn)

	_toast_lbl = _lbl("", 22, Color(1.0, 0.86, 0.30))
	_toast_lbl.anchor_left = 0.5
	_toast_lbl.anchor_right = 0.5
	_toast_lbl.offset_left = -320
	_toast_lbl.offset_right = 320
	_toast_lbl.offset_top = 34
	_toast_lbl.offset_bottom = 72
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.visible = false
	root.add_child(_toast_lbl)


func _build_vault_section() -> void:
	var sub_tabs := HBoxContainer.new()
	sub_tabs.add_theme_constant_override("separation", 8)
	_drawer_body.add_child(sub_tabs)
	for tb in [["dress", "DRESS / OUTFITS"], ["head", "HELMET / HAT"], ["pack", "BACKPACKS"]]:
		var tid: String = tb[0]
		var active: bool = (_current_vault_tab == tid)
		var b := Button.new()
		b.text = tb[1]
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(0, 38)
		b.add_theme_font_size_override("font_size", 12)
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color(0.98, 0.70, 0.14) if active else Color(0.11, 0.17, 0.27)
		sb.set_corner_radius_all(6)
		b.add_theme_stylebox_override("normal", sb)
		b.add_theme_stylebox_override("hover", sb)
		b.add_theme_color_override("font_color", Color(0.06, 0.08, 0.12) if active else Color.WHITE)
		b.pressed.connect(func() -> void:
			_current_vault_tab = tid
			_open_drawer("")
			_open_drawer("vault")
		)
		sub_tabs.add_child(b)

	if _current_vault_tab == "dress":
		for o_spec in ArmoryDB.OUTFITS:
			var oid: String = str(o_spec["id"])
			var is_sel: bool = (GameState.selected_outfit == oid)
			var pcol: Color = o_spec["pri"] as Color
			var card := _make_item_btn(
				("%s  [EQUIPPED]" if is_sel else "%s") % str(o_spec["name"]),
				str(o_spec["desc"]),
				Color(pcol.r * 0.42, pcol.g * 0.42, pcol.b * 0.42, 0.85) if is_sel else Color(0.09, 0.14, 0.22, 0.90),
				Color(1.0, 0.78, 0.20) if is_sel else pcol.lightened(0.25),
				80
			)
			card.pressed.connect(func() -> void:
				outfit_selected.emit(oid)
				_open_drawer("")
				_open_drawer("vault")
			)
			_drawer_body.add_child(card)
	elif _current_vault_tab == "head":
		for h_spec in ArmoryDB.HEADGEAR:
			var hid: String = str(h_spec["id"])
			var is_sel: bool = (GameState.selected_headgear == hid)
			var card := _make_item_btn(
				("%s  [EQUIPPED]" if is_sel else "%s") % str(h_spec["name"]),
				str(h_spec["desc"]),
				Color(0.95, 0.65, 0.12, 0.26) if is_sel else Color(0.09, 0.14, 0.22, 0.90),
				Color(1.0, 0.78, 0.20) if is_sel else Color(0.32, 0.44, 0.62),
				78
			)
			card.pressed.connect(func() -> void:
				headgear_selected.emit(hid)
				_open_drawer("")
				_open_drawer("vault")
			)
			_drawer_body.add_child(card)
	else:
		for p_spec in ArmoryDB.BACKPACKS:
			var pid: String = str(p_spec["id"])
			var is_sel: bool = (GameState.selected_backpack == pid)
			var card := _make_item_btn(
				("%s  [EQUIPPED]" if is_sel else "%s") % str(p_spec["name"]),
				str(p_spec["desc"]),
				Color(0.20, 0.62, 0.88, 0.28) if is_sel else Color(0.09, 0.14, 0.22, 0.90),
				Color(0.32, 0.88, 1.0) if is_sel else Color(0.32, 0.44, 0.62),
				78
			)
			card.pressed.connect(func() -> void:
				backpack_selected.emit(pid)
				_open_drawer("")
				_open_drawer("vault")
			)
			_drawer_body.add_child(card)


func _build_armory_section() -> void:
	# Free Fire Gun Screen Showcase Controls + Gun Skins Bar
	var top_bar := HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	_drawer_body.add_child(top_bar)

	var insp_btn := Button.new()
	insp_btn.text = "GUN 3D VIEW: ON" if _inspect_gun_view else "INSPECT GUN IN 3D"
	insp_btn.custom_minimum_size = Vector2(170, 34)
	insp_btn.add_theme_font_size_override("font_size", 11)
	var isb := StyleBoxFlat.new()
	isb.bg_color = Color(0.22, 0.78, 0.98) if _inspect_gun_view else Color(0.14, 0.22, 0.34)
	isb.set_corner_radius_all(6)
	insp_btn.add_theme_stylebox_override("normal", isb)
	insp_btn.add_theme_stylebox_override("hover", isb)
	insp_btn.add_theme_color_override("font_color", Color(0.05, 0.08, 0.12) if _inspect_gun_view else Color.WHITE)
	insp_btn.pressed.connect(func() -> void:
		_inspect_gun_view = not _inspect_gun_view
		gun_inspect_toggled.emit(_inspect_gun_view)
		_open_drawer("")
		_open_drawer("weapon")
	)
	top_bar.add_child(insp_btn)
	var sk_lbl := _lbl("SKINS:", 12, Color(1.0, 0.82, 0.28))
	sk_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	top_bar.add_child(sk_lbl)

	var skin_grid := GridContainer.new()
	skin_grid.columns = 3
	skin_grid.add_theme_constant_override("h_separation", 6)
	skin_grid.add_theme_constant_override("v_separation", 6)
	_drawer_body.add_child(skin_grid)
	for gsk in ArmoryDB.GUN_SKINS:
		var sid: String = str(gsk["id"])
		var s_act: bool = (GameState.selected_gun_skin == sid)
		var sb_s := Button.new()
		sb_s.text = str(gsk["name"])
		sb_s.custom_minimum_size = Vector2(158, 30)
		sb_s.add_theme_font_size_override("font_size", 11)
		var sbox := StyleBoxFlat.new()
		var sc: Color = gsk["col"] as Color
		sbox.bg_color = sc.darkened(0.35) if s_act else Color(0.10, 0.15, 0.24)
		sbox.border_color = Color(1.0, 0.82, 0.24) if s_act else sc
		sbox.set_border_width_all(2 if s_act else 1)
		sbox.set_corner_radius_all(5)
		sb_s.add_theme_stylebox_override("normal", sbox)
		sb_s.add_theme_stylebox_override("hover", sbox)
		sb_s.add_theme_color_override("font_color", Color.WHITE)
		sb_s.pressed.connect(func() -> void:
			gun_skin_selected.emit(sid)
			_open_drawer("")
			_open_drawer("weapon")
		)
		skin_grid.add_child(sb_s)

	var cat_grid := GridContainer.new()
	cat_grid.columns = 4
	cat_grid.add_theme_constant_override("h_separation", 6)
	cat_grid.add_theme_constant_override("v_separation", 6)
	_drawer_body.add_child(cat_grid)

	var short_tabs := [
		["PISTOL", "PISTOLS"], ["AR", "AR RIFLES"], ["SMG", "SMG"], ["SHOTGUN", "SHOTGUN"],
		["SNIPER", "SNIPER/LMG"], ["KATANA", "KATANA/MELEE"], ["BOMB", "BOMBS"], ["GLOOWALL", "GLOO WALL"],
	]
	for tb in short_tabs:
		var cid: String = tb[0]
		var clbl: String = tb[1]
		var active: bool = (_current_weapon_cat == cid)
		var cb := Button.new()
		cb.text = clbl
		cb.custom_minimum_size = Vector2(118, 34)
		cb.add_theme_font_size_override("font_size", 11)
		var csb := StyleBoxFlat.new()
		csb.bg_color = Color(1.0, 0.68, 0.14) if active else Color(0.11, 0.17, 0.27)
		csb.set_corner_radius_all(6)
		cb.add_theme_stylebox_override("normal", csb)
		cb.add_theme_stylebox_override("hover", csb)
		cb.add_theme_color_override("font_color", Color(0.06, 0.08, 0.12) if active else Color.WHITE)
		cb.pressed.connect(func() -> void:
			_current_weapon_cat = cid
			_open_drawer("")
			_open_drawer("weapon")
		)
		cat_grid.add_child(cb)

	if _current_weapon_cat == "BOMB":
		for b_spec in ArmoryDB.BOMBS:
			var bid: String = str(b_spec["id"])
			var is_sel: bool = (GameState.selected_bomb == bid)
			var card := _make_item_btn(
				("%s  [EQUIPPED]" if is_sel else "%s") % str(b_spec["name"]),
				str(b_spec["desc"]),
				Color(0.95, 0.48, 0.12, 0.30) if is_sel else Color(0.10, 0.16, 0.26, 0.88),
				Color(1.0, 0.68, 0.18) if is_sel else Color(0.32, 0.44, 0.62),
				78
			)
			card.pressed.connect(func() -> void:
				GameState.selected_bomb = bid
				GameState.save_settings()
				show_toast("Bomb Ready: %s" % str(b_spec["name"]))
				_open_drawer("")
				_open_drawer("weapon")
			)
			_drawer_body.add_child(card)
		return

	if _current_weapon_cat == "GLOOWALL":
		for g_spec in ArmoryDB.GLOO_WALLS:
			var gid: String = str(g_spec["id"])
			var is_sel: bool = (GameState.selected_gloowall == gid)
			var gcol: Color = g_spec["wall"] as Color
			var card := _make_item_btn(
				("%s  [EQUIPPED]" if is_sel else "%s") % str(g_spec["name"]),
				"Deployable Tactical Cover Wall · Style Skin",
				Color(gcol.r * 0.45, gcol.g * 0.45, gcol.b * 0.45, 0.65) if is_sel else Color(gcol.r * 0.25, gcol.g * 0.25, gcol.b * 0.25, 0.45),
				Color(gcol.r, gcol.g, gcol.b, 1.0),
				78
			)
			card.pressed.connect(func() -> void:
				GameState.selected_gloowall = gid
				GameState.save_settings()
				show_toast("Gloo Wall Skin: %s" % str(g_spec["name"]))
				_open_drawer("")
				_open_drawer("weapon")
			)
			_drawer_body.add_child(card)
		return

	var list: Array[Dictionary] = ArmoryDB.list_weapons_in_cat(_current_weapon_cat)
	for wp in list:
		var w_id: String = str(wp["id"])
		var is_sel: bool = (w_id == _current_weapon)
		var dmg_val: int = clampi(int(round(float(wp["dmg"]) / 1.5)), 15, 100)
		var rate_val: int = clampi(int(round(12.0 / maxf(0.07, float(wp["cd"])))), 12, 100)
		var rng_val: int = clampi(int(round(float(wp["rng"]) / 1.5)), 10, 100)
		var card_d := {
			"id": w_id,
			"name": str(wp["name"]),
			"cls": "%s · DMG %d (HS x%.1f) · MAG %d" % [str(wp["cat"]), int(wp["dmg"]), float(wp.get("head", 1.5)), int(wp["mag"])],
			"dmg": dmg_val,
			"rate": rate_val,
			"rng": rng_val,
		}
		var card := _make_weapon_card(card_d, is_sel)
		card.pressed.connect(func() -> void:
			_current_weapon = w_id
			if w_id.begins_with("katana"):
				GameState.selected_katana = w_id
			GameState.selected_weapon = w_id
			GameState.save_settings()
			weapon_selected.emit(w_id)
			_open_drawer("")
			_open_drawer("weapon")
		)
		_drawer_body.add_child(card)


func _make_currency_pill(amount_text: String, col: Color, is_diamond: bool) -> Control:
	var p := _SlantedPanel.new(Color(0.05, 0.08, 0.15, 0.90), col, 10.0)
	p.custom_minimum_size = Vector2(156, 46)
	var icon := _CurrencyIcon.new(col, is_diamond)
	icon.position = Vector2(18, 11)
	icon.size = Vector2(24, 24)
	p.add_child(icon)
	var l := _lbl(amount_text, 17, Color.WHITE)
	l.position = Vector2(48, 0)
	l.size = Vector2(96, 46)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _make_weapon_card(wp: Dictionary, is_sel: bool) -> Button:
	var bg: Color = Color(0.14, 0.52, 0.78, 0.30) if is_sel else Color(0.10, 0.16, 0.26, 0.88)
	var border: Color = Color(0.32, 0.84, 1.0) if is_sel else Color(0.32, 0.44, 0.62)
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 92)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.14)
	b.add_theme_stylebox_override("hover", sb_h)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_theme_constant_override("separation", 6)
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 10)
	b.add_child(m)
	m.add_child(v)

	var top_str: String = ("%s  [EQUIPPED]" if is_sel else "%s") % str(wp["name"])
	v.add_child(_lbl(top_str, 18, Color.WHITE))
	v.add_child(_lbl(str(wp["cls"]), 12, Color(0.66, 0.82, 0.96)))

	var bars := HBoxContainer.new()
	bars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bars.add_theme_constant_override("separation", 12)
	v.add_child(bars)
	bars.add_child(_stat_bar("DMG", int(wp["dmg"]), Color(1.0, 0.45, 0.25)))
	bars.add_child(_stat_bar("RATE", int(wp["rate"]), Color(0.30, 0.88, 0.50)))
	bars.add_child(_stat_bar("RNG", int(wp["rng"]), Color(0.35, 0.78, 1.0)))
	return b


func _stat_bar(lbl_txt: String, val: int, col: Color) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_theme_constant_override("separation", 4)
	h.add_child(_lbl(lbl_txt, 11, Color(0.84, 0.90, 0.98)))
	var pb := ProgressBar.new()
	pb.max_value = 100
	pb.value = val
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(70, 10)
	pb.modulate = col
	pb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	h.add_child(pb)
	return h


func _make_item_btn(title: String, sub: String, bg: Color, border: Color, min_h: int) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, min_h)
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	b.add_theme_stylebox_override("normal", sb)
	var sb_h := sb.duplicate() as StyleBoxFlat
	sb_h.bg_color = bg.lightened(0.15)
	b.add_theme_stylebox_override("hover", sb_h)

	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var m := MarginContainer.new()
	m.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 10)
	b.add_child(m)
	m.add_child(v)

	v.add_child(_lbl(title, 18, Color.WHITE))
	var sub_lbl := _lbl(sub, 13, Color(0.82, 0.88, 0.96))
	sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(sub_lbl)
	return b


func _lbl(text: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


class _CurrencyIcon extends Control:
	var col: Color
	var is_diamond: bool

	func _init(p_col: Color, p_diamond: bool) -> void:
		col = p_col
		is_diamond = p_diamond
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var c: Vector2 = size * 0.5
		if is_diamond:
			var pts := PackedVector2Array([
				Vector2(c.x, 1.0),
				Vector2(size.x - 1.0, c.y),
				Vector2(c.x, size.y - 1.0),
				Vector2(1.0, c.y),
			])
			draw_colored_polygon(pts, col)
		else:
			draw_circle(c, minf(size.x, size.y) * 0.44, col)


class _SlantedPanel extends Control:
	var fill_col: Color
	var border_col: Color
	var skew: float

	func _init(p_fill: Color, p_border: Color, p_skew: float = 12.0) -> void:
		fill_col = p_fill
		border_col = p_border
		skew = p_skew
		mouse_filter = Control.MOUSE_FILTER_STOP

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= skew * 2.0 or h <= 4.0:
			return
		var pts := PackedVector2Array([
			Vector2(skew, 0.0),
			Vector2(w, 0.0),
			Vector2(w - skew, h),
			Vector2(0.0, h),
		])
		draw_colored_polygon(pts, fill_col)
		var ring := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(ring, border_col, 2.5, true)


class _SlantedButton extends Button:
	var fill_col: Color
	var border_col: Color
	var text_col: Color
	var font_sz: int
	var skew: float
	var _lbl_node: Label

	func _init(p_text: String, p_fill: Color, p_border: Color, p_text_col: Color, p_font_sz: int = 18, p_skew: float = 12.0) -> void:
		fill_col = p_fill
		border_col = p_border
		text_col = p_text_col
		font_sz = p_font_sz
		skew = p_skew
		flat = true
		text = ""
		var empty := StyleBoxEmpty.new()
		add_theme_stylebox_override("normal", empty)
		add_theme_stylebox_override("hover", empty)
		add_theme_stylebox_override("pressed", empty)
		add_theme_stylebox_override("focus", empty)

		if not p_text.is_empty():
			_lbl_node = Label.new()
			_lbl_node.text = p_text
			_lbl_node.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_lbl_node.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
			_lbl_node.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			_lbl_node.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			_lbl_node.add_theme_font_size_override("font_size", font_sz)
			_lbl_node.add_theme_color_override("font_color", text_col)
			add_child(_lbl_node)

	func _draw() -> void:
		var w: float = size.x
		var h: float = size.y
		if w <= skew * 2.0 or h <= 4.0:
			return
		var pts := PackedVector2Array([
			Vector2(skew, 0.0),
			Vector2(w, 0.0),
			Vector2(w - skew, h),
			Vector2(0.0, h),
		])
		var col: Color = fill_col
		if is_pressed():
			col = fill_col.darkened(0.14)
		elif is_hovered():
			col = fill_col.lightened(0.12)
		draw_colored_polygon(pts, col)
		var ring := PackedVector2Array([pts[0], pts[1], pts[2], pts[3], pts[0]])
		draw_polyline(ring, border_col, 2.5, true)
