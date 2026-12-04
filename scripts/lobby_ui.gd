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
signal stage_mode_changed(mode: String)

const CHARACTERS := [
	{"id": "jorina", "name": "JORINA", "tag": "Keraniganj Heroine", "role": "RUSHER", "lvl": 6, "skill_name": "URBAN DASH", "skill": "Sprint speed +15% & reload agility +12% across town alleys."},
	{"id": "ksk", "name": "COMMANDO", "tag": "Tactical KSK Recon", "role": "BREACHER", "lvl": 6, "skill_name": "IRON GRIP", "skill": "Reduces AR & SMG recoil by 20% with +15 tactical vest durability."},
	{"id": "survivor", "name": "ARIA", "tag": "Wasteland Survivor", "role": "MEDIC", "lvl": 5, "skill_name": "SCAVENGER INSTINCT", "skill": "Medkit healing speed +25% & extra backpack utility slots."},
	{"id": "winter", "name": "VIKTOR", "tag": "Winter Vanguard", "role": "ASSAULT", "lvl": 6, "skill_name": "COLD BLOOD", "skill": "Boosts rifle damage +20% and grants frost damage mitigation."},
	{"id": "widow", "name": "NATASHA", "tag": "Shadow Operative", "role": "SNIPER", "lvl": 6, "skill_name": "SILENT STEP", "skill": "Crouch strafe +18% & faster scope lock-on stability."},
]

const VAULT_STYLES := [
	{"name": "Crimson Gold", "scarf": Color(0.84, 0.14, 0.28), "trim": Color(0.95, 0.78, 0.22)},
	{"name": "Royal Teal", "scarf": Color(0.08, 0.62, 0.64), "trim": Color(0.96, 0.86, 0.42)},
	{"name": "Emerald Dhaka", "scarf": Color(0.10, 0.58, 0.28), "trim": Color(0.92, 0.22, 0.22)},
	{"name": "Midnight Onyx", "scarf": Color(0.16, 0.18, 0.26), "trim": Color(0.30, 0.82, 1.0)},
]

const MODES := [
	{"id": "br_keraniganj", "title": "BR-RANKED · KERANIGANJ", "sub": "10-Min Full Map · Squads & Vehicles"},
	{"id": "cs_keraniganj", "title": "CLASH SQUAD · KERANIGANJ", "sub": "4v4 Fast Arena · Ekuria Town"},
	{"id": "training", "title": "TRAINING GROUNDS", "sub": "Practice All Weapons & Movement"},
]

const COL_GOLD := Color(1.0, 0.72, 0.08)
const COL_GOLD_BRIGHT := Color(1.0, 0.86, 0.26)
const COL_ORANGE := Color(0.98, 0.44, 0.08)
const COL_DARK_BG := Color(0.05, 0.07, 0.11, 0.90)
const COL_CARD_BG := Color(0.09, 0.12, 0.18, 0.94)
const COL_CYAN := Color(0.22, 0.86, 1.0)
const COL_GREEN_BUFF := Color(0.24, 0.96, 0.42)


class FFVectorIcon extends Control:
	var icon_kind: String = "gun_AR"
	var icon_color: Color = Color(0.95, 0.75, 0.20)
	var accent_color: Color = Color(1.0, 1.0, 1.0)
	var equipped: bool = false

	func _draw() -> void:
		var s: Vector2 = size
		if s.x < 4.0 or s.y < 4.0:
			return
		var cx: float = s.x * 0.5
		var cy: float = s.y * 0.5
		var k: String = icon_kind
		if k == "gun_SNIPER":
			draw_rect(Rect2(cx - s.x * 0.40, cy - 3.5, s.x * 0.76, 6.0), accent_color)
			draw_rect(Rect2(cx - s.x * 0.16, cy - 11.0, s.x * 0.28, 5.5), icon_color)
			draw_line(Vector2(cx + s.x * 0.18, cy), Vector2(cx + s.x * 0.44, cy), accent_color, 3.0)
			draw_rect(Rect2(cx - s.x * 0.44, cy - 2.0, s.x * 0.16, 12.0), icon_color.darkened(0.25))
		elif k == "gun_SHOTGUN":
			draw_rect(Rect2(cx - s.x * 0.34, cy - 4.5, s.x * 0.66, 7.5), accent_color)
			draw_rect(Rect2(cx - s.x * 0.02, cy + 3.0, s.x * 0.24, 5.0), icon_color)
			draw_line(Vector2(cx - s.x * 0.40, cy + 7.0), Vector2(cx - s.x * 0.22, cy - 2.0), icon_color, 7.0)
		elif k == "gun_PISTOL":
			draw_rect(Rect2(cx - s.x * 0.18, cy - 9.0, s.x * 0.44, 9.0), accent_color)
			draw_line(Vector2(cx - s.x * 0.14, cy - 1.0), Vector2(cx - s.x * 0.22, cy + 14.0), icon_color, 8.0)
		elif k == "gun_SMG":
			draw_rect(Rect2(cx - s.x * 0.28, cy - 6.0, s.x * 0.52, 9.0), accent_color)
			draw_rect(Rect2(cx + s.x * 0.02, cy + 3.0, 6.5, 16.0), icon_color)
			draw_line(Vector2(cx + s.x * 0.22, cy - 2.0), Vector2(cx + s.x * 0.38, cy - 2.0), accent_color, 3.5)
		elif k == "gun_KATANA":
			draw_line(Vector2(cx - s.x * 0.36, cy + s.y * 0.28), Vector2(cx + s.x * 0.36, cy - s.y * 0.28), accent_color, 4.5)
			draw_line(Vector2(cx - s.x * 0.20, cy + s.y * 0.06), Vector2(cx - s.x * 0.10, cy + s.y * 0.20), icon_color, 4.0)
		elif k == "gun_BOMB":
			draw_circle(Vector2(cx, cy + 3.0), minf(s.x, s.y) * 0.24, icon_color)
			draw_rect(Rect2(cx - 5.0, cy - minf(s.x, s.y) * 0.30, 10.0, 9.0), accent_color)
		elif k.begins_with("gun_"):
			draw_rect(Rect2(cx - s.x * 0.32, cy - 5.5, s.x * 0.58, 8.0), accent_color)
			draw_rect(Rect2(cx - s.x * 0.02, cy + 2.5, 7.0, 15.0), icon_color)
			draw_line(Vector2(cx + s.x * 0.24, cy - 2.0), Vector2(cx + s.x * 0.42, cy - 2.0), accent_color, 3.5)
			draw_rect(Rect2(cx - s.x * 0.40, cy - 3.5, s.x * 0.14, 10.0), icon_color.darkened(0.2))
		elif k == "headgear":
			draw_arc(Vector2(cx, cy + 4.0), s.y * 0.30, PI, TAU, 18, icon_color, 10.0)
			draw_rect(Rect2(cx - s.x * 0.22, cy - 2.0, s.x * 0.44, 8.0), accent_color)
			draw_rect(Rect2(cx - 7.0, cy - s.y * 0.30, 14.0, 6.0), Color(0.20, 0.88, 1.0))
		elif k == "backpack":
			draw_rect(Rect2(cx - s.x * 0.24, cy - s.y * 0.26, s.x * 0.48, s.y * 0.52), icon_color)
			draw_rect(Rect2(cx - s.x * 0.18, cy + 2.0, s.x * 0.36, s.y * 0.18), accent_color)
			draw_rect(Rect2(cx - s.x * 0.20, cy - s.y * 0.24, s.x * 0.40, 8.0), icon_color.darkened(0.28))
		elif k == "gloowall":
			var pts := PackedVector2Array([
				Vector2(cx, cy - s.y * 0.32),
				Vector2(cx + s.x * 0.26, cy - s.y * 0.14),
				Vector2(cx + s.x * 0.22, cy + s.y * 0.28),
				Vector2(cx, cy + s.y * 0.36),
				Vector2(cx - s.x * 0.22, cy + s.y * 0.28),
				Vector2(cx - s.x * 0.26, cy - s.y * 0.14),
			])
			draw_colored_polygon(pts, Color(icon_color.r, icon_color.g, icon_color.b, 0.72))
			draw_polyline(pts + PackedVector2Array([pts[0]]), accent_color, 2.5)
		elif k == "outfit" or k == "style":
			var body := PackedVector2Array([
				Vector2(cx - s.x * 0.18, cy - s.y * 0.28),
				Vector2(cx + s.x * 0.18, cy - s.y * 0.28),
				Vector2(cx + s.x * 0.32, cy - s.y * 0.06),
				Vector2(cx + s.x * 0.20, cy + s.y * 0.30),
				Vector2(cx - s.x * 0.20, cy + s.y * 0.30),
				Vector2(cx - s.x * 0.32, cy - s.y * 0.06),
			])
			draw_colored_polygon(body, icon_color)
			draw_rect(Rect2(cx - s.x * 0.12, cy - s.y * 0.16, s.x * 0.24, s.y * 0.32), accent_color)
		elif k == "skill_hex":
			var r: float = minf(s.x, s.y) * 0.42
			var hpts := PackedVector2Array()
			for i in 6:
				var a: float = PI / 6.0 + float(i) * TAU / 6.0
				hpts.append(Vector2(cx + cos(a) * r, cy + sin(a) * r))
			draw_colored_polygon(hpts, Color(icon_color.r, icon_color.g, icon_color.b, 0.25))
			draw_polyline(hpts + PackedVector2Array([hpts[0]]), COL_GOLD_BRIGHT, 2.5)
			draw_circle(Vector2(cx, cy), r * 0.44, icon_color)
		if equipped:
			var bx: float = s.x - 16.0
			draw_circle(Vector2(bx, 12.0), 9.0, COL_GOLD)
			draw_line(Vector2(bx - 4.0, 12.0), Vector2(bx - 1.0, 15.0), Color.BLACK, 2.2)
			draw_line(Vector2(bx - 1.0, 15.0), Vector2(bx + 5.0, 8.0), Color.BLACK, 2.2)


var _profile_name_lbl: Label
var _avatar_lbl: Label
var _mode_title_lbl: Label
var _mode_sub_lbl: Label
var _toast_lbl: Label
var _toast_timer: float = 0.0

var _active_screen: String = "lobby"
var _back_btn: Button
var _lobby_root: Control
var _character_root: Control
var _vault_root: Control
var _weapon_root: Control
var _mode_popup: Panel

var _char_list_box: VBoxContainer
var _char_name_lbl: Label
var _char_tag_lbl: Label
var _char_skill_name: Label
var _char_skill_desc: Label
var _char_skill_icon: FFVectorIcon
var _char_equip_btn: Button

var _vault_grid: GridContainer
var _vault_tab_btns: Dictionary = {}
var _vault_sel_title: Label
var _vault_sel_desc: Label
var _vault_equip_btn: Button

var _weap_cat_btns: Dictionary = {}
var _weap_skin_box: HBoxContainer
var _weap_cards_box: HBoxContainer
var _weap_title_lbl: Label
var _weap_sub_lbl: Label
var _weap_stats_box: VBoxContainer
var _weap_view_btn: Button

var _loadout_summary_lbl: Label

var _current_char: String = "jorina"
var _current_weapon: String = "ak47"
var _current_weapon_cat: String = "AR"
var _current_vault: int = 0
var _current_vault_tab: String = "headgear"
var _inspect_gun_view: bool = true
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
	if ArmoryDB.weapons().has(_current_weapon):
		_current_weapon_cat = str(ArmoryDB.get_weapon(_current_weapon).get("cat", "AR"))
	_current_vault = GameState.vault_style_idx
	_current_mode = GameState.selected_mode
	_build_ui()
	_sync_header()
	_switch_screen("lobby")
	_settings_overlay = SettingsOverlay.new()
	_settings_overlay.settings_changed.connect(func() -> void: settings_applied.emit())
	add_child(_settings_overlay)


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_lbl != null:
			_toast_lbl.visible = false


func show_toast(msg: String) -> void:
	if _toast_lbl == null:
		return
	_toast_lbl.text = "  " + msg + "  "
	_toast_lbl.visible = true
	_toast_timer = 2.4


func _find_char_info(c_id: String) -> Dictionary:
	for ch in CHARACTERS:
		if str(ch["id"]) == c_id:
			return ch
	return CHARACTERS[0]


func _sync_header() -> void:
	var ch := _find_char_info(_current_char)
	if _profile_name_lbl != null:
		_profile_name_lbl.text = str(ch["name"])
	if _avatar_lbl != null:
		_avatar_lbl.text = str(ch["name"]).substr(0, 1)
	if _loadout_summary_lbl != null:
		var w_name: String = str(ArmoryDB.get_weapon(_current_weapon).get("name", _current_weapon.to_upper()))
		var p_name: String = str(ArmoryDB.get_backpack(GameState.selected_backpack).get("name", "PACK"))
		_loadout_summary_lbl.text = "%s  |  %s" % [w_name, p_name]


func _make_style(bg: Color, border: Color = Color(0.28, 0.34, 0.44), bw: int = 1, rad: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	return sb


func _rarity_colors(rarity: String) -> Dictionary:
	match rarity:
		"GOLD":
			return {"bg": Color(0.28, 0.19, 0.05, 0.96), "border": COL_GOLD_BRIGHT, "tag": Color(1.0, 0.72, 0.10)}
		"PURPLE":
			return {"bg": Color(0.18, 0.08, 0.28, 0.96), "border": Color(0.76, 0.32, 1.0), "tag": Color(0.82, 0.42, 1.0)}
		"BLUE":
			return {"bg": Color(0.06, 0.18, 0.30, 0.96), "border": COL_CYAN, "tag": Color(0.26, 0.86, 1.0)}
		_:
			return {"bg": Color(0.10, 0.13, 0.18, 0.95), "border": Color(0.36, 0.42, 0.52), "tag": Color(0.65, 0.72, 0.82)}


func _register_block(c: Control) -> void:
	_interactive_blocks.append(c)


func _build_ui() -> void:
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)

	_build_top_bar(root)
	_build_main_lobby_screen(root)
	_build_character_screen(root)
	_build_vault_screen(root)
	_build_weapon_screen(root)
	_build_mode_popup(root)

	_toast_lbl = Label.new()
	_toast_lbl.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_toast_lbl.offset_left = -220; _toast_lbl.offset_right = 220
	_toast_lbl.offset_top = 66; _toast_lbl.offset_bottom = 98
	_toast_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_toast_lbl.add_theme_font_size_override("font_size", 14)
	_toast_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	_toast_lbl.add_theme_stylebox_override("normal", _make_style(Color(0.04, 0.06, 0.10, 0.94), COL_GOLD, 2, 14))
	_toast_lbl.visible = false
	root.add_child(_toast_lbl)


func _build_top_bar(root: Control) -> void:
	# Top-Left: Free Fire OB46 Slanted Profile Badge + Back Button
	_back_btn = Button.new()
	_back_btn.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_back_btn.offset_left = 14; _back_btn.offset_top = 12
	_back_btn.offset_right = 112; _back_btn.offset_bottom = 52
	_back_btn.text = "<  LOBBY"
	_back_btn.add_theme_font_size_override("font_size", 13)
	_back_btn.add_theme_color_override("font_color", Color.BLACK)
	_back_btn.add_theme_stylebox_override("normal", _make_style(COL_GOLD, COL_GOLD_BRIGHT, 2, 6))
	_back_btn.add_theme_stylebox_override("hover", _make_style(COL_GOLD_BRIGHT, Color.WHITE, 2, 6))
	_back_btn.visible = false
	_back_btn.pressed.connect(func() -> void: _switch_screen("lobby"))
	root.add_child(_back_btn)
	_register_block(_back_btn)

	var prof := Panel.new()
	prof.set_anchors_preset(Control.PRESET_TOP_LEFT)
	prof.offset_left = 120; prof.offset_top = 10
	prof.offset_right = 408; prof.offset_bottom = 56
	prof.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, COL_GOLD, 2, 6))
	root.add_child(prof)
	_register_block(prof)

	var av := Panel.new()
	av.position = Vector2(5, 5); av.size = Vector2(36, 36)
	av.add_theme_stylebox_override("panel", _make_style(COL_ORANGE, COL_GOLD_BRIGHT, 2, 5))
	prof.add_child(av)
	_avatar_lbl = Label.new()
	_avatar_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_avatar_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_avatar_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_avatar_lbl.add_theme_font_size_override("font_size", 18)
	_avatar_lbl.add_theme_color_override("font_color", Color.WHITE)
	av.add_child(_avatar_lbl)

	_profile_name_lbl = Label.new()
	_profile_name_lbl.position = Vector2(50, 4); _profile_name_lbl.size = Vector2(150, 20)
	_profile_name_lbl.add_theme_font_size_override("font_size", 14)
	_profile_name_lbl.add_theme_color_override("font_color", Color.WHITE)
	prof.add_child(_profile_name_lbl)

	var rank_lbl := Label.new()
	rank_lbl.text = "LV.68 · HEROIC ★"
	rank_lbl.position = Vector2(50, 23); rank_lbl.size = Vector2(220, 18)
	rank_lbl.add_theme_font_size_override("font_size", 11)
	rank_lbl.add_theme_color_override("font_color", COL_GOLD)
	prof.add_child(rank_lbl)

	# Currencies Strip (Gold Coins + Diamonds + Settings Gear)
	var cur_bar := HBoxContainer.new()
	cur_bar.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	cur_bar.offset_left = -355; cur_bar.offset_top = 12
	cur_bar.offset_right = -14; cur_bar.offset_bottom = 52
	cur_bar.add_theme_constant_override("separation", 8)
	cur_bar.alignment = BoxContainer.ALIGNMENT_END
	root.add_child(cur_bar)
	_register_block(cur_bar)

	var coin_p := Panel.new()
	coin_p.custom_minimum_size = Vector2(105, 36)
	coin_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, Color(0.85, 0.68, 0.16), 1, 6))
	var cl := Label.new()
	cl.text = "◉ 98,540"
	cl.set_anchors_preset(Control.PRESET_FULL_RECT)
	cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cl.add_theme_font_size_override("font_size", 13)
	cl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	coin_p.add_child(cl)
	cur_bar.add_child(coin_p)

	var gem_p := Panel.new()
	gem_p.custom_minimum_size = Vector2(105, 36)
	gem_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, COL_CYAN, 1, 6))
	var gl := Label.new()
	gl.text = "◆ 2,450"
	gl.set_anchors_preset(Control.PRESET_FULL_RECT)
	gl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	gl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	gl.add_theme_font_size_override("font_size", 13)
	gl.add_theme_color_override("font_color", COL_CYAN)
	gem_p.add_child(gl)
	cur_bar.add_child(gem_p)

	var gear_btn := Button.new()
	gear_btn.text = "⚙ SETTINGS"
	gear_btn.custom_minimum_size = Vector2(108, 36)
	gear_btn.add_theme_font_size_override("font_size", 12)
	gear_btn.add_theme_color_override("font_color", Color.WHITE)
	gear_btn.add_theme_stylebox_override("normal", _make_style(COL_CARD_BG, Color(0.45, 0.54, 0.68), 1, 6))
	gear_btn.pressed.connect(func() -> void:
		if _settings_overlay != null:
			_settings_overlay.open()
	)
	cur_bar.add_child(gear_btn)


func _build_main_lobby_screen(root: Control) -> void:
	_lobby_root = Control.new()
	_lobby_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_lobby_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(_lobby_root)

	# LEFT SIDE: Squad Cards + Keraniganj Event Card + Camera Zoom
	var left_col := VBoxContainer.new()
	left_col.set_anchors_preset(Control.PRESET_TOP_LEFT)
	left_col.offset_left = 14; left_col.offset_top = 74
	left_col.offset_right = 236; left_col.offset_bottom = 390
	left_col.add_theme_constant_override("separation", 10)
	_lobby_root.add_child(left_col)
	_register_block(left_col)

	var squad_p := Panel.new()
	squad_p.custom_minimum_size = Vector2(220, 86)
	squad_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, Color(0.28, 0.36, 0.52), 1, 8))
	var sq_v := VBoxContainer.new()
	sq_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	sq_v.offset_left = 10; sq_v.offset_top = 8; sq_v.offset_right = -10; sq_v.offset_bottom = -8
	var sq_t := Label.new(); sq_t.text = "SQUAD · KERANIGANJ 4v48"
	sq_t.add_theme_font_size_override("font_size", 11); sq_t.add_theme_color_override("font_color", COL_GOLD)
	var sq_b := Label.new(); sq_b.text = "★ YOU (HOST) · READY\n+ AI TEAMMATE / SOLO FILL"
	sq_b.add_theme_font_size_override("font_size", 12); sq_b.add_theme_color_override("font_color", Color(0.88, 0.92, 0.98))
	sq_v.add_child(sq_t); sq_v.add_child(sq_b)
	squad_p.add_child(sq_v)
	left_col.add_child(squad_p)

	var ev_p := Panel.new()
	ev_p.custom_minimum_size = Vector2(220, 80)
	ev_p.add_theme_stylebox_override("panel", _make_style(Color(0.14, 0.08, 0.04, 0.92), COL_ORANGE, 2, 8))
	var ev_v := VBoxContainer.new()
	ev_v.set_anchors_preset(Control.PRESET_FULL_RECT)
	ev_v.offset_left = 10; ev_v.offset_top = 8; ev_v.offset_right = -10; ev_v.offset_bottom = -8
	var ev_t := Label.new(); ev_t.text = "BOOYAH PASS · OB46 EDITION"
	ev_t.add_theme_font_size_override("font_size", 11); ev_t.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	var ev_b := Label.new(); ev_b.text = "Arakul · Teghoria · Ainta\nVehicles & Evo Skins Unlocked"
	ev_b.add_theme_font_size_override("font_size", 11); ev_b.add_theme_color_override("font_color", Color(0.92, 0.94, 0.98))
	ev_v.add_child(ev_t); ev_v.add_child(ev_b)
	ev_p.add_child(ev_v)
	left_col.add_child(ev_p)

	var loadout_p := Panel.new()
	loadout_p.custom_minimum_size = Vector2(220, 52)
	loadout_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, Color(0.24, 0.42, 0.56), 1, 8))
	_loadout_summary_lbl = Label.new()
	_loadout_summary_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
	_loadout_summary_lbl.offset_left = 10; _loadout_summary_lbl.offset_right = -10
	_loadout_summary_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_loadout_summary_lbl.add_theme_font_size_override("font_size", 11)
	_loadout_summary_lbl.add_theme_color_override("font_color", COL_CYAN)
	loadout_p.add_child(_loadout_summary_lbl)
	left_col.add_child(loadout_p)

	var zoom_b := Button.new()
	zoom_b.text = "🔍 ZOOM / HERO VIEW"
	zoom_b.custom_minimum_size = Vector2(220, 38)
	zoom_b.add_theme_font_size_override("font_size", 12)
	zoom_b.add_theme_stylebox_override("normal", _make_style(COL_CARD_BG, COL_CYAN, 1, 6))
	zoom_b.pressed.connect(func() -> void: zoom_toggled.emit())
	left_col.add_child(zoom_b)

	# Bottom-Left drag cue
	var cue := Label.new()
	cue.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	cue.offset_left = 16; cue.offset_top = -38; cue.offset_right = 280; cue.offset_bottom = -12
	cue.text = "⟲ SWIPE CENTER TO ROTATE HERO"
	cue.add_theme_font_size_override("font_size", 11)
	cue.add_theme_color_override("font_color", Color(0.75, 0.82, 0.92, 0.85))
	_lobby_root.add_child(cue)

	# RIGHT VERTICAL FREE FIRE DOCK (Character / Vault / Weapon / Outfit Style)
	var nav_dock := VBoxContainer.new()
	nav_dock.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	nav_dock.offset_left = -222; nav_dock.offset_top = 74
	nav_dock.offset_right = -14; nav_dock.offset_bottom = 355
	nav_dock.add_theme_constant_override("separation", 9)
	_lobby_root.add_child(nav_dock)
	_register_block(nav_dock)

	var dock_items := [
		{"id": "vault", "title": "VAULT", "sub": "Bundles · Helmets · Packs", "col": COL_GOLD},
		{"id": "weapon", "title": "WEAPON ARMORY", "sub": "Guns · Evo Skins · Stats", "col": COL_ORANGE},
		{"id": "character", "title": "CHARACTER", "sub": "5 Heroes & Skills", "col": COL_CYAN},
		{"id": "style", "title": "STYLE · STORE", "sub": "Outfit Colors & Trim", "col": Color(0.78, 0.42, 1.0)},
	]
	for item in dock_items:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(204, 58)
		btn.text = ""
		var accent: Color = item["col"] as Color
		btn.add_theme_stylebox_override("normal", _make_style(COL_DARK_BG, accent, 2, 8))
		btn.add_theme_stylebox_override("hover", _make_style(Color(0.14, 0.18, 0.28, 0.96), Color.WHITE, 2, 8))
		var h := HBoxContainer.new()
		h.set_anchors_preset(Control.PRESET_FULL_RECT)
		h.offset_left = 10; h.offset_right = -10; h.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var stripe := ColorRect.new()
		stripe.custom_minimum_size = Vector2(6, 40); stripe.color = accent; stripe.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var vb := VBoxContainer.new()
		vb.alignment = BoxContainer.ALIGNMENT_CENTER; vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l1 := Label.new(); l1.text = str(item["title"])
		l1.add_theme_font_size_override("font_size", 14); l1.add_theme_color_override("font_color", accent)
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l2 := Label.new(); l2.text = str(item["sub"])
		l2.add_theme_font_size_override("font_size", 11); l2.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		vb.add_child(l1); vb.add_child(l2)
		h.add_child(stripe); h.add_child(vb)
		btn.add_child(h)
		var did: String = str(item["id"])
		btn.pressed.connect(func() -> void:
			if did == "style":
				_current_vault_tab = "outfit"
				_switch_screen("vault")
			else:
				_switch_screen(did)
		)
		nav_dock.add_child(btn)

	# BOTTOM-RIGHT: Mode Selector Card + Giant Free Fire Gold START Button
	var br_box := VBoxContainer.new()
	br_box.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	br_box.offset_left = -286; br_box.offset_top = -152
	br_box.offset_right = -14; br_box.offset_bottom = -14
	br_box.add_theme_constant_override("separation", 8)
	_lobby_root.add_child(br_box)
	_register_block(br_box)

	var mode_btn := Button.new()
	mode_btn.custom_minimum_size = Vector2(270, 56)
	mode_btn.text = ""
	mode_btn.add_theme_stylebox_override("normal", _make_style(COL_DARK_BG, Color(0.38, 0.48, 0.64), 2, 8))
	mode_btn.add_theme_stylebox_override("hover", _make_style(COL_CARD_BG, COL_GOLD, 2, 8))
	var mv := VBoxContainer.new()
	mv.set_anchors_preset(Control.PRESET_FULL_RECT); mv.offset_left = 12; mv.offset_right = -12
	mv.alignment = BoxContainer.ALIGNMENT_CENTER; mv.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_title_lbl = Label.new(); _mode_title_lbl.text = "BR-RANKED · KERANIGANJ  ▾"
	_mode_title_lbl.add_theme_font_size_override("font_size", 13); _mode_title_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	_mode_title_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_mode_sub_lbl = Label.new(); _mode_sub_lbl.text = "10-Min Full Map · Squads & Vehicles"
	_mode_sub_lbl.add_theme_font_size_override("font_size", 11); _mode_sub_lbl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.96))
	_mode_sub_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	mv.add_child(_mode_title_lbl); mv.add_child(_mode_sub_lbl)
	mode_btn.add_child(mv)
	mode_btn.pressed.connect(func() -> void: _mode_popup.visible = not _mode_popup.visible)
	br_box.add_child(mode_btn)

	var start_btn := Button.new()
	start_btn.custom_minimum_size = Vector2(270, 72)
	start_btn.text = "START MATCH"
	start_btn.add_theme_font_size_override("font_size", 24)
	start_btn.add_theme_color_override("font_color", Color(0.08, 0.05, 0.02))
	start_btn.add_theme_stylebox_override("normal", _make_style(COL_GOLD, COL_GOLD_BRIGHT, 3, 8))
	start_btn.add_theme_stylebox_override("hover", _make_style(COL_GOLD_BRIGHT, Color.WHITE, 3, 8))
	start_btn.pressed.connect(func() -> void: start_pressed.emit())
	br_box.add_child(start_btn)


func _build_character_screen(root: Control) -> void:
	_character_root = Control.new()
	_character_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_character_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_character_root.visible = false
	root.add_child(_character_root)

	# Left Hero List (19%)
	var lp := Panel.new()
	lp.set_anchors_preset(Control.PRESET_LEFT_WIDE)
	lp.offset_left = 14; lp.offset_top = 68; lp.offset_right = 236; lp.offset_bottom = -16
	lp.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, Color(0.24, 0.34, 0.48), 2, 8))
	_character_root.add_child(lp)
	_register_block(lp)

	var sc := ScrollContainer.new()
	sc.set_anchors_preset(Control.PRESET_FULL_RECT)
	sc.offset_left = 8; sc.offset_top = 8; sc.offset_right = -8; sc.offset_bottom = -8
	lp.add_child(sc)
	_char_list_box = VBoxContainer.new()
	_char_list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_char_list_box.add_theme_constant_override("separation", 8)
	sc.add_child(_char_list_box)

	# Right Skill Showcase Card (28%)
	var rp := Panel.new()
	rp.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	rp.offset_left = -316; rp.offset_top = 68; rp.offset_right = -14; rp.offset_bottom = -16
	rp.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, COL_GOLD, 2, 10))
	_character_root.add_child(rp)
	_register_block(rp)

	var rv := VBoxContainer.new()
	rv.set_anchors_preset(Control.PRESET_FULL_RECT)
	rv.offset_left = 14; rv.offset_top = 14; rv.offset_right = -14; rv.offset_bottom = -14
	rv.add_theme_constant_override("separation", 10)
	rp.add_child(rv)

	_char_name_lbl = Label.new()
	_char_name_lbl.add_theme_font_size_override("font_size", 24)
	_char_name_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	rv.add_child(_char_name_lbl)

	_char_tag_lbl = Label.new()
	_char_tag_lbl.add_theme_font_size_override("font_size", 13)
	_char_tag_lbl.add_theme_color_override("font_color", COL_CYAN)
	rv.add_child(_char_tag_lbl)

	var sk_card := Panel.new()
	sk_card.custom_minimum_size = Vector2(0, 146)
	sk_card.add_theme_stylebox_override("panel", _make_style(COL_CARD_BG, COL_CYAN, 1, 8))
	var sh := HBoxContainer.new()
	sh.set_anchors_preset(Control.PRESET_FULL_RECT); sh.offset_left = 10; sh.offset_top = 10; sh.offset_right = -10; sh.offset_bottom = -10
	sh.add_theme_constant_override("separation", 10)
	_char_skill_icon = FFVectorIcon.new()
	_char_skill_icon.icon_kind = "skill_hex"
	_char_skill_icon.custom_minimum_size = Vector2(64, 64)
	var sv := VBoxContainer.new()
	sv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_char_skill_name = Label.new()
	_char_skill_name.add_theme_font_size_override("font_size", 14)
	_char_skill_name.add_theme_color_override("font_color", COL_GOLD)
	_char_skill_desc = Label.new()
	_char_skill_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_char_skill_desc.add_theme_font_size_override("font_size", 12)
	_char_skill_desc.add_theme_color_override("font_color", Color(0.90, 0.94, 0.98))
	sv.add_child(_char_skill_name); sv.add_child(_char_skill_desc)
	sh.add_child(_char_skill_icon); sh.add_child(sv)
	sk_card.add_child(sh)
	rv.add_child(sk_card)

	var spacer := Control.new(); spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL; rv.add_child(spacer)

	var vault_jump := Button.new()
	vault_jump.text = "CUSTOMIZE IN VAULT"
	vault_jump.custom_minimum_size = Vector2(0, 42)
	vault_jump.add_theme_font_size_override("font_size", 13)
	vault_jump.add_theme_stylebox_override("normal", _make_style(COL_CARD_BG, COL_CYAN, 1, 6))
	vault_jump.pressed.connect(func() -> void: _switch_screen("vault"))
	rv.add_child(vault_jump)

	_char_equip_btn = Button.new()
	_char_equip_btn.custom_minimum_size = Vector2(0, 52)
	_char_equip_btn.add_theme_font_size_override("font_size", 16)
	_char_equip_btn.add_theme_color_override("font_color", Color.BLACK)
	_char_equip_btn.add_theme_stylebox_override("normal", _make_style(COL_GOLD, COL_GOLD_BRIGHT, 2, 8))
	_char_equip_btn.pressed.connect(func() -> void:
		character_selected.emit(_current_char)
		_refresh_character_screen()
	)
	rv.add_child(_char_equip_btn)


func _refresh_character_screen() -> void:
	for c in _char_list_box.get_children():
		c.queue_free()
	for ch in CHARACTERS:
		var cid: String = str(ch["id"])
		var is_sel: bool = cid == _current_char
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 68)
		btn.text = ""
		btn.add_theme_stylebox_override("normal", _make_style(
			Color(0.20, 0.16, 0.06, 0.96) if is_sel else COL_CARD_BG,
			COL_GOLD_BRIGHT if is_sel else Color(0.28, 0.36, 0.48),
			2 if is_sel else 1, 8
		))
		var v := VBoxContainer.new()
		v.set_anchors_preset(Control.PRESET_FULL_RECT); v.offset_left = 10; v.offset_right = -10
		v.alignment = BoxContainer.ALIGNMENT_CENTER; v.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l1 := Label.new(); l1.text = "%s  [LV.%d]" % [str(ch["name"]), int(ch["lvl"])]
		l1.add_theme_font_size_override("font_size", 14)
		l1.add_theme_color_override("font_color", COL_GOLD_BRIGHT if is_sel else Color.WHITE)
		l1.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var l2 := Label.new(); l2.text = "%s · %s" % [str(ch["role"]), str(ch["tag"])]
		l2.add_theme_font_size_override("font_size", 11); l2.add_theme_color_override("font_color", Color(0.75, 0.84, 0.95))
		l2.mouse_filter = Control.MOUSE_FILTER_IGNORE
		v.add_child(l1); v.add_child(l2)
		btn.add_child(v)
		btn.pressed.connect(func() -> void:
			_current_char = cid
			_sync_header()
			character_selected.emit(cid)
			_refresh_character_screen()
		)
		_char_list_box.add_child(btn)

	var sel := _find_char_info(_current_char)
	_char_name_lbl.text = str(sel["name"])
	_char_tag_lbl.text = "%s  |  %s CLASS" % [str(sel["tag"]), str(sel["role"])]
	_char_skill_name.text = "ACTIVE SKILL · " + str(sel["skill_name"])
	_char_skill_desc.text = str(sel["skill"])
	_char_skill_icon.icon_color = COL_CYAN
	_char_skill_icon.queue_redraw()
	_char_equip_btn.text = "✓ EQUIPPED ON LOBBY"


func _build_vault_screen(root: Control) -> void:
	_vault_root = Control.new()
	_vault_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vault_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vault_root.visible = false
	root.add_child(_vault_root)

	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_RIGHT_WIDE)
	panel.anchor_left = 0.44; panel.anchor_right = 1.0
	panel.offset_left = 0; panel.offset_top = 66; panel.offset_right = -14; panel.offset_bottom = -14
	panel.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, COL_GOLD, 2, 10))
	_vault_root.add_child(panel)
	_register_block(panel)

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 12; vb.offset_top = 12; vb.offset_right = -12; vb.offset_bottom = -12
	vb.add_theme_constant_override("separation", 10)
	panel.add_child(vb)

	# Category Tab Strip (Free Fire Fashion Vault Tabs)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 6)
	vb.add_child(tabs)
	var tab_specs := [
		["headgear", "HEADGEAR"],
		["backpack", "BACKPACK"],
		["outfit", "BUNDLES"],
		["gloowall", "GLOO WALL"],
		["style", "COLORS"],
	]
	for ts in tab_specs:
		var tb := Button.new()
		tb.text = str(ts[1])
		tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		tb.custom_minimum_size = Vector2(0, 38)
		tb.add_theme_font_size_override("font_size", 12)
		var tid: String = str(ts[0])
		tb.pressed.connect(func() -> void:
			_current_vault_tab = tid
			_refresh_vault_screen()
		)
		tabs.add_child(tb)
		_vault_tab_btns[tid] = tb

	# Rarity Tile Grid (Scrollable 3-column grid!)
	var sc := ScrollContainer.new()
	sc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(sc)
	_vault_grid = GridContainer.new()
	_vault_grid.columns = 3
	_vault_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vault_grid.add_theme_constant_override("h_separation", 10)
	_vault_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(_vault_grid)

	# Bottom Info + Confirm Equip Bar
	var bot := HBoxContainer.new()
	bot.custom_minimum_size = Vector2(0, 56)
	bot.add_theme_constant_override("separation", 12)
	vb.add_child(bot)
	var dv := VBoxContainer.new(); dv.size_flags_horizontal = Control.SIZE_EXPAND_FILL; dv.alignment = BoxContainer.ALIGNMENT_CENTER
	_vault_sel_title = Label.new(); _vault_sel_title.add_theme_font_size_override("font_size", 15); _vault_sel_title.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	_vault_sel_desc = Label.new(); _vault_sel_desc.add_theme_font_size_override("font_size", 11); _vault_sel_desc.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
	dv.add_child(_vault_sel_title); dv.add_child(_vault_sel_desc)
	bot.add_child(dv)

	_vault_equip_btn = Button.new()
	_vault_equip_btn.text = "EQUIPPED ✓"
	_vault_equip_btn.custom_minimum_size = Vector2(150, 48)
	_vault_equip_btn.add_theme_font_size_override("font_size", 14)
	_vault_equip_btn.add_theme_color_override("font_color", Color.BLACK)
	_vault_equip_btn.add_theme_stylebox_override("normal", _make_style(COL_GOLD, COL_GOLD_BRIGHT, 2, 8))
	_vault_equip_btn.pressed.connect(func() -> void: _switch_screen("lobby"))
	bot.add_child(_vault_equip_btn)


func _refresh_vault_screen() -> void:
	for tid in _vault_tab_btns.keys():
		var tb := _vault_tab_btns[tid] as Button
		var active: bool = str(tid) == _current_vault_tab
		tb.add_theme_color_override("font_color", Color.BLACK if active else Color.WHITE)
		tb.add_theme_stylebox_override("normal", _make_style(COL_GOLD if active else COL_CARD_BG, COL_GOLD_BRIGHT if active else Color(0.32, 0.38, 0.48), 2 if active else 1, 6))

	for c in _vault_grid.get_children():
		c.queue_free()

	if _current_vault_tab == "headgear":
		for h in ArmoryDB.HEADGEAR:
			var hid: String = str(h["id"])
			var eq: bool = GameState.selected_headgear == hid
			var r_col: Dictionary = _rarity_colors(str(h.get("rarity", "BLUE")))
			if eq:
				_vault_sel_title.text = str(h["name"])
				_vault_sel_desc.text = str(h["desc"])
			_add_vault_tile(str(h["name"]), "headgear", h["col"] as Color, h["acc"] as Color, r_col, eq, func() -> void:
				headgear_selected.emit(hid); _refresh_vault_screen()
			)
	elif _current_vault_tab == "backpack":
		for p in ArmoryDB.BACKPACKS:
			var pid: String = str(p["id"])
			var eq: bool = GameState.selected_backpack == pid
			var r_col: Dictionary = _rarity_colors(str(p.get("rarity", "BLUE")))
			if eq:
				_vault_sel_title.text = str(p["name"])
				_vault_sel_desc.text = str(p["desc"])
			_add_vault_tile(str(p["name"]), "backpack", p["col"] as Color, p["acc"] as Color, r_col, eq, func() -> void:
				backpack_selected.emit(pid); _sync_header(); _refresh_vault_screen()
			)
	elif _current_vault_tab == "outfit":
		for o in ArmoryDB.OUTFITS:
			var oid: String = str(o["id"])
			var eq: bool = GameState.selected_outfit == oid
			var r_col: Dictionary = _rarity_colors("GOLD" if not bool(o.get("raw", true)) else "SLATE")
			if eq:
				_vault_sel_title.text = str(o["name"])
				_vault_sel_desc.text = str(o["desc"])
			_add_vault_tile(str(o["name"]), "outfit", o["pri"] as Color, o["trim"] as Color, r_col, eq, func() -> void:
				outfit_selected.emit(oid); _refresh_vault_screen()
			)
	elif _current_vault_tab == "gloowall":
		for g in ArmoryDB.GLOO_WALLS:
			var gid: String = str(g["id"])
			var eq: bool = GameState.selected_gloowall == gid
			var r_col: Dictionary = _rarity_colors("PURPLE")
			if eq:
				_vault_sel_title.text = str(g["name"])
				_vault_sel_desc.text = "Deployable Tactical Gloo Shield"
			_add_vault_tile(str(g["name"]), "gloowall", g["wall"] as Color, g["emit"] as Color, r_col, eq, func() -> void:
				GameState.selected_gloowall = gid
				GameState.save_settings()
				show_toast("Gloo Wall: %s" % str(g["name"]))
				_refresh_vault_screen()
			)
	else:
		for i in range(VAULT_STYLES.size()):
			var vs: Dictionary = VAULT_STYLES[i]
			var eq: bool = _current_vault == i
			var r_col: Dictionary = _rarity_colors("GOLD")
			if eq:
				_vault_sel_title.text = str(vs["name"])
				_vault_sel_desc.text = "Hero Primary Armor & Accent Dye"
			var idx: int = i
			_add_vault_tile(str(vs["name"]), "style", vs["scarf"] as Color, vs["trim"] as Color, r_col, eq, func() -> void:
				_current_vault = idx
				vault_style_selected.emit(idx)
				_refresh_vault_screen()
			)


func _add_vault_tile(title: String, icon_kind: String, col: Color, acc: Color, r_col: Dictionary, eq: bool, on_press: Callable) -> void:
	var tile := Button.new()
	tile.custom_minimum_size = Vector2(0, 124)
	tile.text = ""
	tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var border_col: Color = COL_GOLD_BRIGHT if eq else (r_col["border"] as Color)
	tile.add_theme_stylebox_override("normal", _make_style(r_col["bg"] as Color, border_col, 3 if eq else 1, 8))
	tile.add_theme_stylebox_override("hover", _make_style((r_col["bg"] as Color).lightened(0.08), Color.WHITE, 2, 8))

	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT)
	vb.offset_left = 6; vb.offset_top = 6; vb.offset_right = -6; vb.offset_bottom = -6
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	tile.add_child(vb)

	var ic := FFVectorIcon.new()
	ic.icon_kind = icon_kind
	ic.icon_color = col
	ic.accent_color = acc
	ic.equipped = eq
	ic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ic)

	var lbl := Label.new()
	lbl.text = title
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.clip_text = true
	lbl.add_theme_font_size_override("font_size", 11)
	lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT if eq else Color.WHITE)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(lbl)

	tile.pressed.connect(on_press)
	_vault_grid.add_child(tile)


func _build_weapon_screen(root: Control) -> void:
	_weapon_root = Control.new()
	_weapon_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_weapon_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_weapon_root.visible = false
	root.add_child(_weapon_root)

	# Left Category Sidebar (14%)
	var cat_p := Panel.new()
	cat_p.set_anchors_preset(Control.PRESET_TOP_LEFT)
	cat_p.offset_left = 14; cat_p.offset_top = 66; cat_p.offset_right = 152; cat_p.offset_bottom = 415
	cat_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, Color(0.30, 0.38, 0.52), 1, 8))
	_weapon_root.add_child(cat_p)
	_register_block(cat_p)
	var cv := VBoxContainer.new()
	cv.set_anchors_preset(Control.PRESET_FULL_RECT); cv.offset_left = 6; cv.offset_top = 6; cv.offset_right = -6; cv.offset_bottom = -6
	cv.add_theme_constant_override("separation", 6)
	cat_p.add_child(cv)
	for cat_id in ["AR", "SNIPER", "SMG", "SHOTGUN", "PISTOL", "KATANA", "BOMB"]:
		var cb := Button.new()
		cb.text = cat_id
		cb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cb.add_theme_font_size_override("font_size", 12)
		var cid: String = cat_id
		cb.pressed.connect(func() -> void:
			_current_weapon_cat = cid
			_refresh_weapon_screen()
		)
		cv.add_child(cb)
		_weap_cat_btns[cid] = cb

	# Top-Center Controls (3D Gun View Toggle + Skin Selector)
	var top_c := VBoxContainer.new()
	top_c.set_anchors_preset(Control.PRESET_TOP_WIDE)
	top_c.offset_left = 166; top_c.offset_top = 66; top_c.offset_right = -346; top_c.offset_bottom = 146
	top_c.add_theme_constant_override("separation", 6)
	_weapon_root.add_child(top_c)
	_register_block(top_c)

	var vh := HBoxContainer.new()
	vh.add_theme_constant_override("separation", 8)
	_weap_view_btn = Button.new()
	_weap_view_btn.custom_minimum_size = Vector2(210, 34)
	_weap_view_btn.add_theme_font_size_override("font_size", 12)
	_weap_view_btn.pressed.connect(func() -> void:
		_inspect_gun_view = not _inspect_gun_view
		gun_inspect_toggled.emit(_inspect_gun_view)
		_refresh_weapon_screen()
	)
	vh.add_child(_weap_view_btn)
	var rot_hint := Label.new()
	rot_hint.text = "⟳ DRAG CENTER TO ROTATE 360°"
	rot_hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	rot_hint.add_theme_font_size_override("font_size", 11)
	rot_hint.add_theme_color_override("font_color", Color(0.82, 0.88, 0.96, 0.85))
	vh.add_child(rot_hint)
	top_c.add_child(vh)

	var skin_sc := ScrollContainer.new()
	skin_sc.custom_minimum_size = Vector2(0, 36)
	skin_sc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	top_c.add_child(skin_sc)
	_weap_skin_box = HBoxContainer.new()
	_weap_skin_box.add_theme_constant_override("separation", 6)
	skin_sc.add_child(_weap_skin_box)

	# Right 8-Attribute Weapon Panel (Free Fire Gun Screen Signature!)
	var attr_p := Panel.new()
	attr_p.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	attr_p.offset_left = -332; attr_p.offset_top = 66; attr_p.offset_right = -14; attr_p.offset_bottom = 415
	attr_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, COL_ORANGE, 2, 10))
	_weapon_root.add_child(attr_p)
	_register_block(attr_p)

	var av := VBoxContainer.new()
	av.set_anchors_preset(Control.PRESET_FULL_RECT)
	av.offset_left = 12; av.offset_top = 10; av.offset_right = -12; av.offset_bottom = -10
	av.add_theme_constant_override("separation", 6)
	attr_p.add_child(av)

	_weap_title_lbl = Label.new()
	_weap_title_lbl.add_theme_font_size_override("font_size", 18)
	_weap_title_lbl.add_theme_color_override("font_color", COL_GOLD_BRIGHT)
	_weap_sub_lbl = Label.new()
	_weap_sub_lbl.add_theme_font_size_override("font_size", 11)
	_weap_sub_lbl.add_theme_color_override("font_color", COL_CYAN)
	av.add_child(_weap_title_lbl); av.add_child(_weap_sub_lbl)

	_weap_stats_box = VBoxContainer.new()
	_weap_stats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_weap_stats_box.add_theme_constant_override("separation", 6)
	av.add_child(_weap_stats_box)

	# Bottom Horizontal Weapon Cards Carousel
	var bot_p := Panel.new()
	bot_p.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	bot_p.offset_left = 14; bot_p.offset_top = -132; bot_p.offset_right = -14; bot_p.offset_bottom = -12
	bot_p.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, Color(0.28, 0.36, 0.48), 2, 8))
	_weapon_root.add_child(bot_p)
	_register_block(bot_p)

	var bsc := ScrollContainer.new()
	bsc.set_anchors_preset(Control.PRESET_FULL_RECT)
	bsc.offset_left = 8; bsc.offset_top = 8; bsc.offset_right = -8; bsc.offset_bottom = -8
	bsc.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	bot_p.add_child(bsc)
	_weap_cards_box = HBoxContainer.new()
	_weap_cards_box.add_theme_constant_override("separation", 10)
	bsc.add_child(_weap_cards_box)


func _refresh_weapon_screen() -> void:
	for cid in _weap_cat_btns.keys():
		var cb := _weap_cat_btns[cid] as Button
		var active: bool = str(cid) == _current_weapon_cat
		cb.add_theme_color_override("font_color", Color.BLACK if active else Color.WHITE)
		cb.add_theme_stylebox_override("normal", _make_style(COL_ORANGE if active else COL_CARD_BG, COL_GOLD if active else Color(0.28, 0.36, 0.48), 2 if active else 1, 6))

	_weap_view_btn.text = "VIEW: 3D GUN SPIN ✓" if _inspect_gun_view else "VIEW: WITH HERO (TAP FOR 3D GUN)"
	_weap_view_btn.add_theme_color_override("font_color", Color.BLACK if _inspect_gun_view else COL_GOLD_BRIGHT)
	_weap_view_btn.add_theme_stylebox_override("normal", _make_style(COL_GOLD if _inspect_gun_view else COL_CARD_BG, COL_GOLD_BRIGHT, 2, 6))

	# Skins row
	for c in _weap_skin_box.get_children():
		c.queue_free()
	for sk in ArmoryDB.GUN_SKINS:
		var sid: String = str(sk["id"])
		var eq: bool = GameState.selected_gun_skin == sid
		var sb := Button.new()
		sb.text = ("✓ " if eq else "") + str(sk["name"])
		sb.custom_minimum_size = Vector2(128, 32)
		sb.add_theme_font_size_override("font_size", 11)
		sb.add_theme_color_override("font_color", Color.WHITE)
		var border_c: Color = COL_GOLD_BRIGHT if eq else (sk["col"] as Color)
		sb.add_theme_stylebox_override("normal", _make_style(Color(0.14, 0.17, 0.24, 0.94), border_c, 2 if eq else 1, 6))
		sb.pressed.connect(func() -> void:
			gun_skin_selected.emit(sid)
			_refresh_weapon_screen()
		)
		_weap_skin_box.add_child(sb)

	# 8 Attribute Bars (Free Fire Gun Screen Spec)
	for c in _weap_stats_box.get_children():
		c.queue_free()
	var ws := ArmoryDB.get_weapon(_current_weapon)
	var act_skin := ArmoryDB.get_gun_skin(GameState.selected_gun_skin)
	var is_bomb: bool = _current_weapon_cat == "BOMB"
	if is_bomb:
		var bs := ArmoryDB.get_bomb_spec(GameState.selected_bomb)
		_weap_title_lbl.text = str(bs["name"])
		_weap_sub_lbl.text = "THROWABLE ORDNANCE · " + str(bs["desc"])
	else:
		_weap_title_lbl.text = str(ws.get("name", _current_weapon.to_upper()))
		_weap_sub_lbl.text = "%s · SKIN: %s" % [str(ws.get("cat", "AR")), str(act_skin.get("name", "FACTORY"))]

	var dmg_v: float = clampf(float(ws.get("dmg", 35.0)) * float(ws.get("pellets", 1)) / 150.0 * 100.0, 18.0, 100.0)
	var rof_v: float = clampf((1.25 - float(ws.get("cd", 0.25))) / 1.2 * 100.0, 18.0, 98.0)
	var rng_v: float = clampf(float(ws.get("rng", 60.0)) / 175.0 * 100.0, 12.0, 100.0)
	var mag_v: float = clampf(float(ws.get("mag", 30)) / 65.0 * 100.0, 14.0, 100.0)
	var acc_v: float = clampf((0.075 - float(ws.get("spread", 0.015))) / 0.075 * 100.0, 22.0, 98.0)
	var ap_v: float = clampf(float(ws.get("head", 2.0)) / 3.5 * 100.0, 25.0, 98.0)
	var stats := [
		["DAMAGE", dmg_v, str(act_skin.get("dmg_b", ""))],
		["RATE OF FIRE", rof_v, str(act_skin.get("rate_b", ""))],
		["RANGE", rng_v, str(act_skin.get("rng_b", ""))],
		["RELOAD SPEED", 68.0 if float(ws.get("mag", 30)) <= 32 else 44.0, ""],
		["MAGAZINE", mag_v, ""],
		["ACCURACY", acc_v, ""],
		["ARMOR PEN.", ap_v, ""],
		["MOVEMENT SPD", 84.0 if float(ws.get("fore_dist", 0.2)) < 0.05 else 68.0, ""],
	]
	for st in stats:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		var nl := Label.new(); nl.text = str(st[0]); nl.custom_minimum_size = Vector2(96, 18)
		nl.add_theme_font_size_override("font_size", 10); nl.add_theme_color_override("font_color", Color(0.84, 0.88, 0.94))
		var bar := ProgressBar.new()
		bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		bar.custom_minimum_size = Vector2(0, 12)
		bar.show_percentage = false; bar.max_value = 100.0; bar.value = float(st[1])
		bar.add_theme_stylebox_override("background", _make_style(Color(0.08, 0.11, 0.16), Color(0.20, 0.26, 0.34), 1, 3))
		bar.add_theme_stylebox_override("fill", _make_style(COL_GOLD if str(st[2]) != "" else COL_ORANGE, Color.TRANSPARENT, 0, 3))
		var bl := Label.new(); bl.text = str(st[2]); bl.custom_minimum_size = Vector2(24, 18)
		bl.add_theme_font_size_override("font_size", 11); bl.add_theme_color_override("font_color", COL_GREEN_BUFF)
		row.add_child(nl); row.add_child(bar); row.add_child(bl)
		_weap_stats_box.add_child(row)

	# Bottom Cards Carousel
	for c in _weap_cards_box.get_children():
		c.queue_free()

	if is_bomb:
		for bm in ArmoryDB.BOMBS:
			var bid: String = str(bm["id"])
			var eq: bool = GameState.selected_bomb == bid
			_add_weapon_card(str(bm["name"]), "BOMB", bm["col"] as Color, eq, func() -> void:
				GameState.selected_bomb = bid
				GameState.save_settings()
				show_toast("Bomb Ready: %s" % str(bm["name"]))
				_refresh_weapon_screen()
			)
	else:
		var list := ArmoryDB.list_weapons_in_cat(_current_weapon_cat)
		for w_entry in list:
			var wid: String = str(w_entry["id"])
			var eq: bool = wid == _current_weapon
			var col_accent: Color = (w_entry["edge"] as Color) if w_entry.has("edge") else (COL_GOLD_BRIGHT if eq else COL_ORANGE)
			_add_weapon_card(str(w_entry["name"]), _current_weapon_cat, col_accent, eq, func() -> void:
				_current_weapon = wid
				weapon_selected.emit(wid)
				_sync_header()
				_refresh_weapon_screen()
			)


func _add_weapon_card(title: String, cat: String, accent: Color, eq: bool, on_press: Callable) -> void:
	var card := Button.new()
	card.custom_minimum_size = Vector2(158, 96)
	card.text = ""
	card.add_theme_stylebox_override("normal", _make_style(
		Color(0.22, 0.16, 0.05, 0.96) if eq else COL_CARD_BG,
		COL_GOLD_BRIGHT if eq else Color(0.30, 0.36, 0.46),
		3 if eq else 1, 8
	))
	card.add_theme_stylebox_override("hover", _make_style(Color(0.18, 0.22, 0.32, 0.98), Color.WHITE, 2, 8))
	var vb := VBoxContainer.new()
	vb.set_anchors_preset(Control.PRESET_FULL_RECT); vb.offset_left = 8; vb.offset_top = 6; vb.offset_right = -8; vb.offset_bottom = -6
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	card.add_child(vb)

	var ic := FFVectorIcon.new()
	ic.icon_kind = "gun_" + cat
	ic.icon_color = accent
	ic.accent_color = Color(0.90, 0.94, 0.98)
	ic.equipped = eq
	ic.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(ic)

	var nl := Label.new()
	nl.text = title
	nl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nl.clip_text = true
	nl.add_theme_font_size_override("font_size", 11)
	nl.add_theme_color_override("font_color", COL_GOLD_BRIGHT if eq else Color.WHITE)
	nl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(nl)

	card.pressed.connect(on_press)
	_weap_cards_box.add_child(card)


func _build_mode_popup(root: Control) -> void:
	_mode_popup = Panel.new()
	_mode_popup.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_mode_popup.offset_left = -312; _mode_popup.offset_top = -360
	_mode_popup.offset_right = -14; _mode_popup.offset_bottom = -160
	_mode_popup.add_theme_stylebox_override("panel", _make_style(COL_DARK_BG, COL_GOLD, 2, 10))
	_mode_popup.visible = false
	root.add_child(_mode_popup)
	_register_block(_mode_popup)

	var mv := VBoxContainer.new()
	mv.set_anchors_preset(Control.PRESET_FULL_RECT)
	mv.offset_left = 10; mv.offset_top = 10; mv.offset_right = -10; mv.offset_bottom = -10
	mv.add_theme_constant_override("separation", 8)
	_mode_popup.add_child(mv)

	for md in MODES:
		var mb := Button.new()
		mb.size_flags_vertical = Control.SIZE_EXPAND_FILL
		mb.text = "%s\n%s" % [str(md["title"]), str(md["sub"])]
		mb.add_theme_font_size_override("font_size", 12)
		mb.add_theme_stylebox_override("normal", _make_style(COL_CARD_BG, COL_GOLD, 1, 6))
		var mid: String = str(md["id"])
		var mt: String = str(md["title"])
		var ms: String = str(md["sub"])
		mb.pressed.connect(func() -> void:
			_current_mode = mid
			GameState.selected_mode = mid
			GameState.save_settings()
			_mode_title_lbl.text = mt + "  ▾"
			_mode_sub_lbl.text = ms
			_mode_popup.visible = false
			mode_selected.emit(mid)
		)
		mv.add_child(mb)


func _switch_screen(scr: String) -> void:
	_active_screen = scr
	_mode_popup.visible = false
	_lobby_root.visible = (scr == "lobby")
	_character_root.visible = (scr == "character")
	_vault_root.visible = (scr == "vault")
	_weapon_root.visible = (scr == "weapon")
	_back_btn.visible = (scr != "lobby")

	if scr == "weapon":
		gun_inspect_toggled.emit(_inspect_gun_view)
		_refresh_weapon_screen()
	else:
		gun_inspect_toggled.emit(false)
		if scr == "character":
			_refresh_character_screen()
		elif scr == "vault":
			_refresh_vault_screen()

	stage_mode_changed.emit(scr)


func _point_blocked(pos: Vector2) -> bool:
	if _settings_overlay != null and _settings_overlay.visible:
		return true
	for blk in _interactive_blocks:
		if blk != null and blk.is_visible_in_tree():
			if blk.get_global_rect().has_point(pos):
				return true
	return false


func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		var st := event as InputEventScreenTouch
		if st.pressed and _drag_touch_id == -1 and not _point_blocked(st.position):
			_drag_touch_id = st.index
		elif not st.pressed and st.index == _drag_touch_id:
			_drag_touch_id = -1
	elif event is InputEventScreenDrag:
		var sd := event as InputEventScreenDrag
		if sd.index == _drag_touch_id:
			stage_dragged.emit(sd.relative.x)
	elif event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and not _point_blocked(mb.position):
				_mouse_down = true
			elif not mb.pressed:
				_mouse_down = false
	elif event is InputEventMouseMotion and _mouse_down:
		stage_dragged.emit((event as InputEventMouseMotion).relative.x)
