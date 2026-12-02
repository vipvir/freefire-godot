class_name HeroRig
extends Node3D

const SKINS := ["wonder_woman", "michelle", "rpm", "soldier", "gdbot"]
const SKIN_LABELS := {
	"wonder_woman": "Wonder Woman",
	"michelle": "Michelle",
	"rpm": "Tactical Operative",
	"soldier": "Commando",
	"gdbot": "GDbot",
}
const SKIN_PATHS := {
	"wonder_woman": "res://assets/models/characters/wonder_woman.glb",
	"michelle": "res://assets/models/characters/michelle.glb",
	"rpm": "res://assets/models/characters/rpm.glb",
	"soldier": "res://assets/models/characters/soldier.glb",
}

var current_skin: String = "wonder_woman"
var current_weapon: String = "ak47"

var _gdbot_skin: Node3D = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _gun_socket: Node3D = null
var _gun_instance: Node3D = null
var _stride_phase: float = 0.0
var _base_y: float = 0.0
var _bones: Dictionary = {}


func setup(gdbot_skin: Node3D) -> void:
	_gdbot_skin = gdbot_skin
	set_skin(current_skin)
	set_weapon(current_weapon)


func get_skin_label() -> String:
	return str(SKIN_LABELS.get(current_skin, current_skin.capitalize()))


func cycle_skin() -> String:
	var idx: int = SKINS.find(current_skin)
	var next_idx: int = (idx + 1) % SKINS.size()
	set_skin(SKINS[next_idx])
	return current_skin


func set_skin(skin_id: String) -> void:
	current_skin = skin_id
	_clear_custom_model()

	if skin_id == "gdbot" or not SKIN_PATHS.has(skin_id):
		_set_gdbot_meshes_visible(true)
		return

	var path: String = str(SKIN_PATHS[skin_id])
	if not ResourceLoader.exists(path):
		_set_gdbot_meshes_visible(true)
		return

	var packed: Resource = load(path)
	if not (packed is PackedScene):
		_set_gdbot_meshes_visible(true)
		return

	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		_set_gdbot_meshes_visible(true)
		return

	_set_gdbot_meshes_visible(false)
	_model_root = inst as Node3D
	add_child(_model_root)

	if skin_id == "soldier":
		_model_root.rotation.y = PI

	_base_y = HumanoidPoser.normalize_character_height(_model_root, 1.85)
	_skeleton = HumanoidPoser.find_skeleton(_model_root)
	_bones = HumanoidPoser.cache_bones(_skeleton)

	_gun_socket = Node3D.new()
	_gun_socket.name = "GunSocket"
	add_child(_gun_socket)
	set_weapon(current_weapon)

	if _skeleton != null:
		HumanoidPoser.pose_human_combat(_skeleton, _bones, self, _gun_socket, 0.0, 0.0, true, false, 0.0)


func set_weapon(weapon_id: String) -> void:
	current_weapon = weapon_id
	if _gun_instance != null and is_instance_valid(_gun_instance):
		_gun_instance.queue_free()
		_gun_instance = null

	if _gun_socket == null or not is_instance_valid(_gun_socket):
		return

	_gun_instance = HumanoidPoser.build_normalized_gun(weapon_id)
	_gun_socket.add_child(_gun_instance)


func update_motion(delta: float, speed_ratio: float, on_floor: bool, is_aiming: bool, recoil: float) -> void:
	if _model_root == null or not is_instance_valid(_model_root):
		return

	var clamped_speed: float = clampf(speed_ratio, 0.0, 1.15)
	if on_floor and clamped_speed > 0.06:
		_stride_phase += delta * lerpf(7.0, 11.5, minf(clamped_speed, 1.0))

	var bounce: float = absf(sin(_stride_phase)) * 0.04 * clamped_speed if on_floor else 0.0
	_model_root.position.y = _base_y + bounce

	if _skeleton != null and is_instance_valid(_skeleton):
		HumanoidPoser.pose_human_combat(
			_skeleton,
			_bones,
			self,
			_gun_socket,
			clamped_speed,
			_stride_phase,
			on_floor,
			is_aiming,
			recoil
		)


func _clear_custom_model() -> void:
	if _gun_instance != null and is_instance_valid(_gun_instance):
		_gun_instance.queue_free()
	_gun_instance = null
	if _gun_socket != null and is_instance_valid(_gun_socket):
		_gun_socket.queue_free()
	_gun_socket = null
	if _model_root != null and is_instance_valid(_model_root):
		_model_root.queue_free()
	_model_root = null
	_skeleton = null
	_bones.clear()


func _set_gdbot_meshes_visible(show_meshes: bool) -> void:
	if _gdbot_skin == null:
		return
	var stack: Array[Node] = [_gdbot_skin]
	while not stack.is_empty():
		var node: Node = stack.pop_back()
		if node is MeshInstance3D:
			(node as MeshInstance3D).visible = show_meshes
		for child in node.get_children():
			stack.append(child)
