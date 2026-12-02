class_name HumanoidPoser
extends RefCounted

const GUN_PATHS := {
	"deagle": "res://assets/models/guns/deagle.glb",
	"ump": "res://assets/models/guns/ump.glb",
	"ak47": "res://assets/models/guns/ak47.glb",
	"groza": "res://assets/models/guns/groza.glb",
	"m1887": "res://assets/models/guns/m1887.glb",
	"kar98k": "res://assets/models/guns/kar98k.glb",
}

const GUN_SPECS := {
	"deagle": {"len": 0.30, "back": 0.05},
	"ump": {"len": 0.56, "back": 0.14},
	"ak47": {"len": 0.72, "back": 0.18},
	"groza": {"len": 0.64, "back": 0.20},
	"m1887": {"len": 0.72, "back": 0.16},
	"kar98k": {"len": 0.86, "back": 0.22},
}


static func compute_aabb(node: Node3D, parent_xform: Transform3D = Transform3D.IDENTITY) -> Dictionary:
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
			var sub: Dictionary = compute_aabb(child as Node3D, current_xform)
			if bool(sub.get("ok", false)):
				var sub_box: AABB = sub["box"] as AABB
				if not has_box:
					combined = sub_box
					has_box = true
				else:
					combined = combined.merge(sub_box)
	return {"ok": has_box, "box": combined}


static func normalize_character_height(model: Node3D, target_height: float = 1.85) -> float:
	var res: Dictionary = compute_aabb(model, Transform3D.IDENTITY)
	if not bool(res.get("ok", false)):
		return 0.0
	var box: AABB = res["box"] as AABB
	var h: float = maxf(0.05, box.size.y)
	var s: float = target_height / h
	model.scale = Vector3.ONE * s
	var base_y: float = -box.position.y * s
	model.position.y = base_y
	return base_y


static func build_normalized_gun(weapon_id: String) -> Node3D:
	var holder := Node3D.new()
	holder.name = "Gun_" + weapon_id
	if not GUN_PATHS.has(weapon_id):
		return holder

	var path: String = str(GUN_PATHS[weapon_id])
	if not ResourceLoader.exists(path):
		return holder

	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return holder

	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return holder

	var gun_root := inst as Node3D
	# Downloaded gun GLBs point barrel along +X; rotate -PI/2 on Y so +X points along +Z.
	gun_root.rotation.y = -PI * 0.5
	holder.add_child(gun_root)

	var spec: Dictionary = GUN_SPECS.get(weapon_id, {"len": 0.70, "back": 0.18})
	var target_len: float = float(spec["len"])
	var back_overhang: float = float(spec["back"])

	var raw_res: Dictionary = compute_aabb(gun_root, Transform3D.IDENTITY)
	if bool(raw_res.get("ok", false)):
		var raw_box: AABB = raw_res["box"] as AABB
		var raw_len: float = maxf(0.005, maxf(raw_box.size.z, raw_box.size.x))
		var s: float = target_len / raw_len
		gun_root.scale = Vector3.ONE * s

		var scaled_res: Dictionary = compute_aabb(gun_root, Transform3D.IDENTITY)
		if bool(scaled_res.get("ok", false)):
			var sb: AABB = scaled_res["box"] as AABB
			var center := sb.position + sb.size * 0.5
			gun_root.position = Vector3(
				-center.x,
				-center.y + 0.04,
				-sb.position.z - back_overhang
			)
	return holder


static func find_skeleton(root: Node) -> Skeleton3D:
	if root is Skeleton3D:
		return root as Skeleton3D
	for child in root.get_children():
		var found: Skeleton3D = find_skeleton(child)
		if found != null:
			return found
	return null


static func cache_bones(skel: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	if skel == null:
		return result

	var candidates: Dictionary = {
		"r_arm": ["ORG_upper_arm_R_085", "mixamorig:RightArm", "RightArm"],
		"r_fore": ["ORG_forearm_R_088", "mixamorig:RightForeArm", "RightForeArm"],
		"r_hand": ["R_Hand_089", "mixamorig:RightHand", "RightHand"],
		"l_arm": ["ORG_upper_arm_L_054", "mixamorig:LeftArm", "LeftArm"],
		"l_fore": ["ORG_forearm_L_057", "mixamorig:LeftForeArm", "LeftForeArm"],
		"l_hand": ["L_Hand_060", "mixamorig:LeftHand", "LeftHand"],
		"l_thigh": ["L_ORG_thigh_0207", "mixamorig:LeftUpLeg", "LeftUpLeg"],
		"l_shin": ["L_ORG_shin_0210", "mixamorig:LeftLeg", "LeftLeg"],
		"l_foot": ["L_Foot_0212", "mixamorig:LeftFoot", "LeftFoot"],
		"r_thigh": ["R_ORG_thigh_0225", "mixamorig:RightUpLeg", "RightUpLeg"],
		"r_shin": ["R_ORG_shin_0228", "mixamorig:RightLeg", "RightLeg"],
		"r_foot": ["R_Foot_0230", "mixamorig:RightFoot", "RightFoot"],
	}

	for key in candidates.keys():
		var names: Array = candidates[key]
		for name_cand in names:
			var idx: int = skel.find_bone(str(name_cand))
			if idx != -1:
				result[key] = idx
				break
	return result


static func aim_bone_world(skel: Skeleton3D, bone_idx: int, child_idx: int, desired_world_dir: Vector3) -> void:
	if skel == null or bone_idx < 0 or child_idx < 0:
		return
	if desired_world_dir.length_squared() < 1e-6:
		return

	skel.force_update_all_bone_transforms()
	var p_from: Vector3 = skel.get_bone_global_pose(bone_idx).origin
	var p_to: Vector3 = skel.get_bone_global_pose(child_idx).origin
	var cur_vec: Vector3 = p_to - p_from
	if cur_vec.length_squared() < 1e-6:
		return
	var cur_dir: Vector3 = cur_vec.normalized()

	var skel_inv_basis: Basis = skel.global_transform.basis.orthonormalized().inverse()
	var target_dir: Vector3 = (skel_inv_basis * desired_world_dir).normalized()
	var dot_val: float = cur_dir.dot(target_dir)
	if dot_val > 0.9995:
		return

	var delta_q: Quaternion
	if dot_val < -0.9995:
		var ortho: Vector3 = cur_dir.cross(Vector3.RIGHT)
		if ortho.length_squared() < 1e-4:
			ortho = cur_dir.cross(Vector3.FORWARD)
		delta_q = Quaternion(ortho.normalized(), PI)
	else:
		delta_q = Quaternion(cur_dir, target_dir)

	var cur_g_basis: Basis = skel.get_bone_global_pose(bone_idx).basis.orthonormalized()
	var new_g_basis: Basis = (Basis(delta_q) * cur_g_basis).orthonormalized()
	var parent_idx: int = skel.get_bone_parent(bone_idx)
	var local_basis: Basis
	if parent_idx != -1:
		var parent_g_basis: Basis = skel.get_bone_global_pose(parent_idx).basis.orthonormalized()
		local_basis = parent_g_basis.inverse() * new_g_basis
	else:
		local_basis = new_g_basis

	skel.set_bone_pose_rotation(bone_idx, local_basis.orthonormalized().get_rotation_quaternion())


static func pose_human_combat(
	skel: Skeleton3D,
	bones: Dictionary,
	rig_node: Node3D,
	gun_socket: Node3D,
	speed_ratio: float,
	stride_phase: float,
	on_floor: bool,
	is_aiming: bool,
	recoil: float
) -> void:
	if skel == null or rig_node == null or not rig_node.is_inside_tree():
		return

	var fwd: Vector3 = rig_node.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 1e-4:
		fwd = Vector3.BACK
	fwd = fwd.normalized()
	var right: Vector3 = Vector3.UP.cross(fwd).normalized()

	# Legs
	var amp: float = clampf(speed_ratio, 0.0, 1.0)
	var swing: float = sin(stride_phase) * 0.52 * amp if on_floor else 0.18
	var l_knee: float = maxf(0.0, -sin(stride_phase)) * 0.65 * amp if on_floor else 0.35
	var r_knee: float = maxf(0.0, sin(stride_phase)) * 0.65 * amp if on_floor else 0.20

	var l_thigh: int = int(bones.get("l_thigh", -1))
	var l_shin: int = int(bones.get("l_shin", -1))
	var l_foot: int = int(bones.get("l_foot", -1))
	var r_thigh: int = int(bones.get("r_thigh", -1))
	var r_shin: int = int(bones.get("r_shin", -1))
	var r_foot: int = int(bones.get("r_foot", -1))

	if l_thigh >= 0 and l_shin >= 0:
		var l_t_dir: Vector3 = (Vector3.DOWN + fwd * swing).normalized()
		aim_bone_world(skel, l_thigh, l_shin, l_t_dir)
		if l_foot >= 0:
			var l_s_dir: Vector3 = (Vector3.DOWN + fwd * (swing - l_knee)).normalized()
			aim_bone_world(skel, l_shin, l_foot, l_s_dir)

	if r_thigh >= 0 and r_shin >= 0:
		var r_t_dir: Vector3 = (Vector3.DOWN - fwd * swing).normalized()
		aim_bone_world(skel, r_thigh, r_shin, r_t_dir)
		if r_foot >= 0:
			var r_s_dir: Vector3 = (Vector3.DOWN + fwd * (-swing - r_knee)).normalized()
			aim_bone_world(skel, r_shin, r_foot, r_s_dir)

	# Gun direction: forward & slightly angled down at low-ready, level forward when aiming
	var gun_dir: Vector3 = (fwd + Vector3(0.0, 0.03 + recoil * 0.08, 0.0)).normalized() if is_aiming else (fwd * 0.88 + Vector3.DOWN * 0.28 + right * 0.08).normalized()

	var r_arm: int = int(bones.get("r_arm", -1))
	var r_fore: int = int(bones.get("r_fore", -1))
	var r_hand: int = int(bones.get("r_hand", -1))
	var l_arm: int = int(bones.get("l_arm", -1))
	var l_fore: int = int(bones.get("l_fore", -1))
	var l_hand: int = int(bones.get("l_hand", -1))

	if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
		var r_upper_dir: Vector3 = (gun_dir + Vector3.DOWN * 0.45 + right * 0.18).normalized()
		aim_bone_world(skel, r_arm, r_fore, r_upper_dir)
		aim_bone_world(skel, r_fore, r_hand, gun_dir)

	# Left arm reaches across chest to support foregrip
	if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
		var l_upper_dir: Vector3 = (fwd * 0.72 + Vector3.DOWN * 0.48 + right * 0.45).normalized()
		var l_fore_dir: Vector3 = (fwd * 0.85 + Vector3.UP * 0.08 + right * 0.48).normalized()
		aim_bone_world(skel, l_arm, l_fore, l_upper_dir)
		aim_bone_world(skel, l_fore, l_hand, l_fore_dir)

	# Place gun cleanly in right hand pointing straight along gun_dir (+Z forward)
	if gun_socket != null and is_instance_valid(gun_socket):
		skel.force_update_all_bone_transforms()
		if r_hand >= 0:
			var hand_world: Vector3 = skel.to_global(skel.get_bone_global_pose(r_hand).origin)
			gun_socket.global_position = hand_world + gun_dir * (0.04 - recoil * 0.05) + Vector3(0.0, 0.02, 0.0)
		else:
			gun_socket.global_position = rig_node.global_position + Vector3(0.0, 1.24, 0.0) + fwd * 0.34 - right * 0.20
		var up_v: Vector3 = Vector3.FORWARD if absf(gun_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		gun_socket.look_at(gun_socket.global_position - gun_dir, up_v)
