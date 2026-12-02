class_name HeroRig
extends Node3D

const SKINS := ["wonder_woman", "michelle", "rpm", "gdbot"]
const SKIN_LABELS := {
	"wonder_woman": "Wonder Woman",
	"michelle": "Michelle",
	"rpm": "Tactical Operative",
	"gdbot": "GDbot",
}
const SKIN_PATHS := {
	"wonder_woman": "res://assets/models/characters/wonder_woman.glb",
	"michelle": "res://assets/models/characters/michelle.glb",
	"rpm": "res://assets/models/characters/rpm.glb",
}
const GUN_PATHS := {
	"deagle": "res://assets/models/guns/deagle.glb",
	"ump": "res://assets/models/guns/ump.glb",
	"ak47": "res://assets/models/guns/ak47.glb",
	"groza": "res://assets/models/guns/groza.glb",
	"m1887": "res://assets/models/guns/m1887.glb",
	"kar98k": "res://assets/models/guns/kar98k.glb",
}
const GUN_LENGTHS := {
	"deagle": 0.34,
	"ump": 0.58,
	"ak47": 0.84,
	"groza": 0.72,
	"m1887": 0.80,
	"kar98k": 1.02,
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

var _bone_ids: Dictionary = {}
var _bone_rest: Dictionary = {}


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
	_normalize_character_scale(_model_root, 1.85)
	_base_y = _model_root.position.y

	_skeleton = _find_skeleton(_model_root)
	_cache_bones()
	_attach_gun_socket()
	set_weapon(current_weapon)


func set_weapon(weapon_id: String) -> void:
	current_weapon = weapon_id
	if _gun_instance != null and is_instance_valid(_gun_instance):
		_gun_instance.queue_free()
		_gun_instance = null

	if _gun_socket == null or not is_instance_valid(_gun_socket):
		return
	if not GUN_PATHS.has(weapon_id):
		return

	var path: String = str(GUN_PATHS[weapon_id])
	if not ResourceLoader.exists(path):
		return

	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return

	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return

	_gun_instance = inst as Node3D
	_gun_socket.add_child(_gun_instance)
	var target_len: float = float(GUN_LENGTHS.get(weapon_id, 0.78))
	_normalize_gun_scale(_gun_instance, target_len)


func update_motion(delta: float, speed_ratio: float, on_floor: bool, is_aiming: bool, recoil: float) -> void:
	if _model_root == null or not is_instance_valid(_model_root):
		return

	var clamped_speed: float = clampf(speed_ratio, 0.0, 1.2)
	if on_floor and clamped_speed > 0.08:
		_stride_phase += delta * lerpf(6.5, 11.5, minf(clamped_speed, 1.0))
	else:
		_stride_phase += delta * 2.1

	var bounce: float = absf(sin(_stride_phase)) * 0.045 * clamped_speed if on_floor else 0.0
	_model_root.position.y = _base_y + bounce
	_model_root.rotation.x = lerpf(_model_root.rotation.x, 0.11 * clamped_speed if on_floor else -0.08, minf(1.0, delta * 10.0))

	if _gun_socket != null and is_instance_valid(_gun_socket):
		var aim_pitch: float = -0.06 if is_aiming else 0.05
		_gun_socket.rotation.x = aim_pitch - recoil * 0.35

	if _skeleton == null or not is_instance_valid(_skeleton):
		return

	var swing: float = sin(_stride_phase) * 0.48 * clamped_speed if on_floor else 0.22
	var knee_l: float = maxf(0.0, -sin(_stride_phase)) * 0.62 * clamped_speed if on_floor else 0.45
	var knee_r: float = maxf(0.0, sin(_stride_phase)) * 0.62 * clamped_speed if on_floor else 0.25

	_apply_bone_angle("l_thigh", swing)
	_apply_bone_angle("r_thigh", -swing)
	_apply_bone_angle("l_shin", knee_l)
	_apply_bone_angle("r_shin", knee_r)

	var aim_arm: float = -0.82 if is_aiming else -0.45
	_apply_bone_angle("l_upper_arm", -swing * 0.65 if not is_aiming else -0.55)
	_apply_bone_angle("r_upper_arm", aim_arm - recoil * 0.25)
	_apply_bone_angle("l_forearm", -0.35 if not is_aiming else -0.65)
	_apply_bone_angle("r_forearm", -0.55 if not is_aiming else -0.25)


func _apply_bone_angle(key: String, radians: float) -> void:
	if not _bone_ids.has(key) or not _bone_rest.has(key):
		return
	var idx: int = int(_bone_ids[key])
	var rest_q: Quaternion = _bone_rest[key] as Quaternion
	var rot_q: Quaternion = rest_q * Quaternion(Vector3.RIGHT, radians)
	_skeleton.set_bone_pose_rotation(idx, rot_q)


func _cache_bones() -> void:
	_bone_ids.clear()
	_bone_rest.clear()
	if _skeleton == null:
		return

	var candidates: Dictionary = {
		"l_thigh": ["L_ORG_thigh_0207", "L_ThighBend_0208", "mixamorig:LeftUpLeg", "LeftUpLeg"],
		"r_thigh": ["R_ORG_thigh_0225", "R_ThighBend_0226", "mixamorig:RightUpLeg", "RightUpLeg"],
		"l_shin": ["L_ORG_shin_0210", "L_Shin_0211", "mixamorig:LeftLeg", "LeftLeg"],
		"r_shin": ["R_ORG_shin_0228", "R_Shin_0229", "mixamorig:RightLeg", "RightLeg"],
		"l_upper_arm": ["ORG_upper_arm_L_054", "mixamorig:LeftArm", "LeftArm"],
		"r_upper_arm": ["ORG_upper_arm_R_085", "mixamorig:RightArm", "RightArm"],
		"l_forearm": ["ORG_forearm_L_057", "mixamorig:LeftForeArm", "LeftForeArm"],
		"r_forearm": ["ORG_forearm_R_088", "mixamorig:RightForeArm", "RightForeArm"],
		"r_hand": ["R_Hand_089", "mixamorig:RightHand", "RightHand"],
	}

	for key in candidates.keys():
		var names: Array = candidates[key]
		for bone_name in names:
			var idx: int = _skeleton.find_bone(str(bone_name))
			if idx != -1:
				_bone_ids[key] = idx
				_bone_rest[key] = _skeleton.get_bone_rest(idx).basis.get_rotation_quaternion()
				break


func _attach_gun_socket() -> void:
	if _gun_socket != null and is_instance_valid(_gun_socket):
		_gun_socket.queue_free()
	_gun_socket = null

	if _skeleton != null and _bone_ids.has("r_hand"):
		var r_idx: int = int(_bone_ids["r_hand"])
		var attach := BoneAttachment3D.new()
		attach.name = "RightHandAttachment"
		attach.bone_name = _skeleton.get_bone_name(r_idx)
		_skeleton.add_child(attach)
		var socket := Node3D.new()
		socket.name = "GunSocket"
		socket.position = Vector3(0.0, 0.04, 0.02)
		attach.add_child(socket)
		_gun_socket = socket
	else:
		var socket := Node3D.new()
		socket.name = "FallbackGunSocket"
		socket.position = Vector3(-0.22, 1.18, 0.34)
		add_child(socket)
		_gun_socket = socket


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
	_bone_ids.clear()
	_bone_rest.clear()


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


func _find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found: Skeleton3D = _find_skeleton(child)
		if found != null:
			return found
	return null


func _compute_aabb(node: Node3D, parent_xform: Transform3D) -> Dictionary:
	var has_box: bool = false
	var combined := AABB()
	var current_xform: Transform3D = parent_xform * node.transform
	if node is MeshInstance3D:
		var mesh_node := node as MeshInstance3D
		if mesh_node.mesh != null:
			var local_box: AABB = current_xform * mesh_node.mesh.get_aabb()
			combined = local_box
			has_box = true
	for child in node.get_children():
		if child is Node3D:
			var sub: Dictionary = _compute_aabb(child as Node3D, current_xform)
			if bool(sub.get("ok", false)):
				var sub_box: AABB = sub["box"] as AABB
				if not has_box:
					combined = sub_box
					has_box = true
				else:
					combined = combined.merge(sub_box)
	return {"ok": has_box, "box": combined}


func _normalize_character_scale(model: Node3D, target_height: float) -> void:
	var res: Dictionary = _compute_aabb(model, Transform3D.IDENTITY)
	if not bool(res.get("ok", false)):
		return
	var box: AABB = res["box"] as AABB
	var h: float = maxf(0.05, box.size.y)
	var s: float = target_height / h
	model.scale = Vector3.ONE * s
	model.position.y = -box.position.y * s


func _normalize_gun_scale(gun: Node3D, target_len: float) -> void:
	var res: Dictionary = _compute_aabb(gun, Transform3D.IDENTITY)
	if not bool(res.get("ok", false)):
		return
	var box: AABB = res["box"] as AABB
	var longest: float = maxf(0.05, maxf(box.size.x, maxf(box.size.y, box.size.z)))
	var s: float = target_len / longest
	gun.scale = Vector3.ONE * s
	if box.size.x > box.size.z * 1.4:
		gun.rotation.y = -PI * 0.5
