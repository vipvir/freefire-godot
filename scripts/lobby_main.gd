class_name LobbyMain
extends Node3D

const CHAR_PATHS := {
	"jorina": "res://assets/models/characters/jorina.glb",
	"ksk": "res://assets/models/characters/ksk.glb",
	"survivor": "res://assets/models/characters/survivor.glb",
	"winter": "res://assets/models/characters/winter.glb",
	"widow": "res://assets/models/characters/widow.glb",
}

var _stage: LobbyStage = null
var _ui: LobbyUI = null
var _camera: Camera3D = null

var _hero_pivot: Node3D = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _bones: Dictionary = {}
var _gun_socket: Node3D = null
var _gun_node: Node3D = null
var _saree_mat: BaseMaterial3D = null
var _blouse_mat: BaseMaterial3D = null
var _bangle_mat: BaseMaterial3D = null
var _trim_mat: BaseMaterial3D = null
var _current_vault_idx: int = 0

var _current_char: String = "jorina"
var _current_weapon: String = "jharu"
var _target_yaw: float = 0.20
var _current_yaw: float = 0.20
var _is_closeup: bool = false
var _time: float = 0.0


func _ready() -> void:
	GameState.ensure_loaded()
	GameState.apply_graphics_and_audio(get_viewport())
	_current_char = GameState.selected_char
	_current_weapon = GameState.selected_weapon

	_stage = LobbyStage.new()
	add_child(_stage)

	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 42.0
	add_child(_camera)

	_hero_pivot = Node3D.new()
	_hero_pivot.position = Vector3(0.0, 0.11, 0.0)
	_hero_pivot.rotation.y = _current_yaw
	add_child(_hero_pivot)

	_ui = LobbyUI.new()
	add_child(_ui)
	_connect_ui()

	_load_character(_current_char)
	_equip_weapon(_current_weapon)
	_update_camera(1.0)


func _process(delta: float) -> void:
	_time += delta
	_current_yaw = lerp_angle(_current_yaw, _target_yaw, minf(1.0, delta * 12.0))
	if _hero_pivot != null:
		_hero_pivot.rotation.y = _current_yaw

	if _skeleton != null and is_instance_valid(_skeleton):
		HumanoidPoser.pose_lobby_hero(_skeleton, _bones, _hero_pivot, _gun_socket, _current_weapon, _time)

	_update_camera(delta)


func _update_camera(delta: float) -> void:
	if _camera == null:
		return
	var cine := Vector3(sin(_time * 0.55) * 0.028, cos(_time * 0.72) * 0.014, 0.0)
	var desired_pos: Vector3 = (Vector3(0.0, 1.32, 2.05) if _is_closeup else Vector3(0.0, 1.15, 3.25)) + cine
	var look_at_pt: Vector3 = Vector3(0.0, 1.28, 0.0) if _is_closeup else Vector3(0.0, 0.96, 0.0)
	var desired_fov: float = 36.0 if _is_closeup else 42.0
	_camera.global_position = _camera.global_position.lerp(desired_pos, minf(1.0, delta * 8.0))
	_camera.look_at(look_at_pt, Vector3.UP)
	_camera.fov = lerpf(_camera.fov, desired_fov, minf(1.0, delta * 8.0))


func _connect_ui() -> void:
	_ui.character_selected.connect(func(char_id: String) -> void:
		_load_character(char_id)
		var hero_title: String = char_id.to_upper()
		for ch in LobbyUI.CHARACTERS:
			if str(ch["id"]) == char_id:
				hero_title = str(ch["name"])
				break
		_ui.show_toast("Selected Hero: %s" % hero_title)
	)
	_ui.weapon_selected.connect(func(weapon_id: String) -> void:
		_equip_weapon(weapon_id)
		var w_spec: Dictionary = ArmoryDB.get_weapon(weapon_id)
		_ui.show_toast("Equipped: %s" % str(w_spec.get("name", weapon_id.to_upper())))
	)
	_ui.vault_style_selected.connect(func(idx: int) -> void:
		_apply_vault_style(idx)
		_ui.show_toast("Updated Jorina Outfit Style")
	)
	_ui.mode_selected.connect(func(mode_id: String) -> void:
		_ui.show_toast("Mode Ready: %s" % mode_id.to_upper())
	)
	_ui.zoom_toggled.connect(func() -> void:
		_is_closeup = not _is_closeup
	)
	_ui.stage_dragged.connect(func(dx: float) -> void:
		_target_yaw += dx * 0.009
	)
	_ui.start_pressed.connect(func() -> void:
		GameState.selected_char = _current_char
		GameState.selected_weapon = _current_weapon
		GameState.vault_style_idx = _current_vault_idx
		get_tree().change_scene_to_file("res://scenes/keraniganj_match.tscn")
	)
	_ui.settings_applied.connect(func() -> void:
		GameState.apply_graphics_and_audio(get_viewport())
	)


func _load_character(char_id: String) -> void:
	_current_char = char_id
	_clear_character()

	var path: String = str(CHAR_PATHS.get(char_id, CHAR_PATHS["jorina"]))
	if not ResourceLoader.exists(path):
		return
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return

	_model_root = inst as Node3D
	_hero_pivot.add_child(_model_root)
	HumanoidPoser.stop_all_animations(_model_root)
	HumanoidPoser.normalize_character_height(_model_root, 1.72)
	_skeleton = HumanoidPoser.find_skeleton(_model_root)
	_bones = HumanoidPoser.cache_bones(_skeleton)

	_enhance_hero_materials(_model_root, char_id == "jorina")
	if char_id == "jorina" and _current_vault_idx > 0:
		_apply_vault_style(_current_vault_idx)

	_gun_socket = Node3D.new()
	_gun_socket.name = "LobbyGunSocket"
	_hero_pivot.add_child(_gun_socket)
	_equip_weapon(_current_weapon)

	if _skeleton != null:
		HumanoidPoser.pose_lobby_hero(_skeleton, _bones, _hero_pivot, _gun_socket, _current_weapon, _time)


func _equip_weapon(weapon_id: String) -> void:
	_current_weapon = weapon_id
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
		_gun_node = null
	if _gun_socket == null or not is_instance_valid(_gun_socket):
		return
	_gun_node = HumanoidPoser.build_normalized_gun(weapon_id)
	_enhance_hero_materials(_gun_node, false)
	_gun_socket.add_child(_gun_node)


func _enhance_hero_materials(node: Node, bind_jorina: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for s_i in range(mi.mesh.get_surface_count()):
				var mat: Material = mi.get_active_material(s_i)
				if mat == null:
					mat = mi.mesh.surface_get_material(s_i)
				if mat is BaseMaterial3D:
					var dup := mat.duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					var m_name: String = mat.resource_name.to_lower()
					if not ("eye" in m_name or "skin" in m_name or "face" in m_name or "head" in m_name or "hair" in m_name):
						dup.rim_enabled = true
						dup.rim = 0.22
						dup.rim_tint = 0.45
					mi.set_surface_override_material(s_i, dup)
					if bind_jorina:
						if "saree" in m_name or "cloth" in m_name:
							_saree_mat = dup
						elif "blouse" in m_name:
							_blouse_mat = dup
						elif "gold" in m_name or "trim" in m_name:
							_trim_mat = dup
	for child in node.get_children():
		_enhance_hero_materials(child, bind_jorina)


func _apply_vault_style(idx: int) -> void:
	if idx < 0 or idx >= LobbyUI.VAULT_STYLES.size():
		return
	_current_vault_idx = idx
	if idx == 0:
		if _saree_mat != null:
			_saree_mat.albedo_color = Color.WHITE
		if _blouse_mat != null:
			_blouse_mat.albedo_color = Color.WHITE
		return
	var st: Dictionary = LobbyUI.VAULT_STYLES[idx]
	var primary: Color = st["scarf"] as Color
	var trim: Color = st["trim"] as Color
	if _saree_mat != null:
		_saree_mat.albedo_color = primary.lightened(0.28)
	if _blouse_mat != null:
		_blouse_mat.albedo_color = primary
	if _bangle_mat != null:
		_bangle_mat.albedo_color = primary.lightened(0.08)
	if _trim_mat != null:
		_trim_mat.albedo_color = trim


func _clear_character() -> void:
	_saree_mat = null
	_blouse_mat = null
	_bangle_mat = null
	_trim_mat = null
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
	_gun_node = null
	if _gun_socket != null and is_instance_valid(_gun_socket):
		_gun_socket.queue_free()
	_gun_socket = null
	if _model_root != null and is_instance_valid(_model_root):
		_model_root.queue_free()
	_model_root = null
	_skeleton = null
	_bones.clear()
