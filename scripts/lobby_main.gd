class_name LobbyMain
extends Node3D

const CHAR_PATHS := {
	"jorina": "res://assets/models/characters/michelle.glb",
	"wonder_woman": "res://assets/models/characters/wonder_woman.glb",
	"rpm": "res://assets/models/characters/rpm.glb",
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
var _jorina_scarf: Node3D = null
var _scarf_mat: StandardMaterial3D = null
var _trim_mat: StandardMaterial3D = null

var _current_char: String = "jorina"
var _current_weapon: String = "ak47"
var _target_yaw: float = 0.22
var _current_yaw: float = 0.22
var _is_closeup: bool = false
var _time: float = 0.0


func _ready() -> void:
	_stage = LobbyStage.new()
	add_child(_stage)

	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 42.0
	add_child(_camera)

	_hero_pivot = Node3D.new()
	_hero_pivot.position = Vector3(0.0, 0.18, 0.0)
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
		HumanoidPoser.pose_lobby_hero(_skeleton, _bones, _hero_pivot, _gun_socket, _time)

	_update_camera(delta)


func _update_camera(delta: float) -> void:
	if _camera == null:
		return
	var desired_pos: Vector3 = Vector3(0.0, 1.38, 2.25) if _is_closeup else Vector3(0.0, 1.30, 3.55)
	var look_at_pt: Vector3 = Vector3(0.0, 1.32, 0.0) if _is_closeup else Vector3(0.0, 1.08, 0.0)
	var desired_fov: float = 38.0 if _is_closeup else 44.0
	_camera.global_position = _camera.global_position.lerp(desired_pos, minf(1.0, delta * 8.0))
	_camera.look_at(look_at_pt, Vector3.UP)
	_camera.fov = lerpf(_camera.fov, desired_fov, minf(1.0, delta * 8.0))


func _connect_ui() -> void:
	_ui.character_selected.connect(func(char_id: String) -> void:
		_load_character(char_id)
		_ui.show_toast("Selected Hero: %s" % char_id.to_upper())
	)
	_ui.weapon_selected.connect(func(weapon_id: String) -> void:
		_equip_weapon(weapon_id)
		_ui.show_toast("Equipped: %s" % weapon_id.to_upper())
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
		_ui.show_toast("Lobby Ready! Say OK to build Keraniganj Match next.")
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
	HumanoidPoser.normalize_character_height(_model_root, 1.78)
	_skeleton = HumanoidPoser.find_skeleton(_model_root)
	_bones = HumanoidPoser.cache_bones(_skeleton)

	if char_id == "jorina":
		_build_jorina_accessory()

	_gun_socket = Node3D.new()
	_gun_socket.name = "LobbyGunSocket"
	_hero_pivot.add_child(_gun_socket)
	_equip_weapon(_current_weapon)

	if _skeleton != null:
		HumanoidPoser.pose_lobby_hero(_skeleton, _bones, _hero_pivot, _gun_socket, _time)


func _equip_weapon(weapon_id: String) -> void:
	_current_weapon = weapon_id
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
		_gun_node = null
	if _gun_socket == null or not is_instance_valid(_gun_socket):
		return
	_gun_node = HumanoidPoser.build_normalized_gun(weapon_id)
	_gun_socket.add_child(_gun_node)


func _build_jorina_accessory() -> void:
	_jorina_scarf = Node3D.new()
	_jorina_scarf.name = "JorinaDupatta"
	_hero_pivot.add_child(_jorina_scarf)

	var st: Dictionary = LobbyUI.VAULT_STYLES[0]
	_scarf_mat = StandardMaterial3D.new()
	_scarf_mat.albedo_color = st["scarf"] as Color
	_scarf_mat.roughness = 0.60

	_trim_mat = StandardMaterial3D.new()
	_trim_mat.albedo_color = st["trim"] as Color
	_trim_mat.metallic = 0.45
	_trim_mat.roughness = 0.30

	var collar := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.11
	tor.outer_radius = 0.19
	collar.mesh = tor
	collar.position = Vector3(0.0, 1.38, 0.01)
	collar.rotation.x = 0.18
	collar.scale = Vector3(1.15, 0.65, 1.0)
	collar.material_override = _scarf_mat
	_jorina_scarf.add_child(collar)

	var drape := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.14, 0.44, 0.05)
	drape.mesh = box
	drape.position = Vector3(-0.14, 1.18, -0.14)
	drape.rotation = Vector3(-0.2, 0.0, 0.12)
	drape.material_override = _scarf_mat
	_jorina_scarf.add_child(drape)

	var band := MeshInstance3D.new()
	var band_box := BoxMesh.new()
	band_box.size = Vector3(0.15, 0.06, 0.06)
	band.mesh = band_box
	band.position = Vector3(-0.15, 0.98, -0.18)
	band.material_override = _trim_mat
	_jorina_scarf.add_child(band)


func _apply_vault_style(idx: int) -> void:
	if idx < 0 or idx >= LobbyUI.VAULT_STYLES.size():
		return
	var st: Dictionary = LobbyUI.VAULT_STYLES[idx]
	if _scarf_mat != null:
		_scarf_mat.albedo_color = st["scarf"] as Color
	if _trim_mat != null:
		_trim_mat.albedo_color = st["trim"] as Color


func _clear_character() -> void:
	if _jorina_scarf != null and is_instance_valid(_jorina_scarf):
		_jorina_scarf.queue_free()
	_jorina_scarf = null
	_scarf_mat = null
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
