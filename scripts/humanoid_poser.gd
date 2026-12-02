class_name HumanoidPoser
extends RefCounted

const GUN_PATHS := {
	"jharu": "res://assets/models/guns/jharu.glb",
	"ak47": "res://assets/models/guns/ak47.glb",
	"ump": "res://assets/models/guns/ump.glb",
	"groza": "res://assets/models/guns/groza.glb",
	"m1887": "res://assets/models/guns/m1887.glb",
	"kar98k": "res://assets/models/guns/kar98k.glb",
	"deagle": "res://assets/models/guns/deagle.glb",
}

# Target length, stock overhang behind right hand, grip vertical offset, left-hand foregrip distance
const GUN_SPECS := {
	"jharu": {"len": 0.96, "back": 0.22, "grip_y": 0.0, "fore_dist": 0.0, "center_y": true},
	"ak47": {"len": 0.72, "back": 0.22, "grip_y": 0.02, "fore_dist": 0.26},
	"ump": {"len": 0.56, "back": 0.16, "grip_y": 0.01, "fore_dist": 0.22},
	"groza": {"len": 0.62, "back": 0.22, "grip_y": 0.01, "fore_dist": 0.22},
	"m1887": {"len": 0.72, "back": 0.18, "grip_y": 0.02, "fore_dist": 0.26},
	"kar98k": {"len": 0.86, "back": 0.24, "grip_y": 0.02, "fore_dist": 0.28},
	"deagle": {"len": 0.28, "back": 0.05, "grip_y": 0.02, "fore_dist": 0.0},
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


static func normalize_character_height(model: Node3D, target_height: float = 1.76) -> float:
	model.scale = Vector3.ONE
	model.position = Vector3.ZERO

	var skel: Skeleton3D = find_skeleton(model)
	if skel != null and skel.get_bone_count() > 0:
		skel.force_update_all_bone_transforms()
		var min_y: float = 99999.0
		var max_y: float = -99999.0
		for i in skel.get_bone_count():
			var bone_pos_skel: Vector3 = skel.get_bone_global_pose(i).origin
			# Transform through Skeleton3D and any scaled/rotated Armature parents into model space
			var cur: Node = skel
			var p: Vector3 = bone_pos_skel
			while cur != null and cur != model:
				if cur is Node3D:
					p = (cur as Node3D).transform * p
				cur = cur.get_parent()
			min_y = minf(min_y, p.y)
			max_y = maxf(max_y, p.y)

		var skel_h: float = max_y - min_y
		if skel_h > 0.2:
			# Add ~0.07m for boot sole thickness below foot bones & hair above head bone
			var full_h: float = skel_h + 0.07
			var s: float = target_height / full_h
			model.scale = Vector3.ONE * s
			var base_y: float = -(min_y - 0.05) * s
			model.position.y = base_y
			return base_y

	var res: Dictionary = compute_aabb(model, Transform3D.IDENTITY)
	if not bool(res.get("ok", false)):
		return 0.0
	var box: AABB = res["box"] as AABB
	var h: float = maxf(0.05, box.size.y)
	var s_fb: float = target_height / h
	model.scale = Vector3.ONE * s_fb
	var base_fb: float = -box.position.y * s_fb
	model.position.y = base_fb
	return base_fb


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
	# Rotate -PI/2 on Y so +X barrel points forward along +Z
	gun_root.rotation.y = -PI * 0.5
	holder.add_child(gun_root)

	var spec: Dictionary = GUN_SPECS.get(weapon_id, {"len": 0.70, "back": 0.20, "grip_y": 0.02, "fore_dist": 0.24})
	var target_len: float = float(spec["len"])
	var back_overhang: float = float(spec["back"])
	var grip_y: float = float(spec["grip_y"])

	var raw_res: Dictionary = compute_aabb(gun_root, Transform3D.IDENTITY)
	if bool(raw_res.get("ok", false)):
		var raw_box: AABB = raw_res["box"] as AABB
		var raw_len: float = maxf(0.005, maxf(raw_box.size.z, raw_box.size.x))
		var s: float = target_len / raw_len
		gun_root.scale = Vector3.ONE * s

		var scaled_res: Dictionary = compute_aabb(gun_root, Transform3D.IDENTITY)
		if bool(scaled_res.get("ok", false)):
			var sb: AABB = scaled_res["box"] as AABB
			var center_x: float = sb.position.x + sb.size.x * 0.5
			# Place handle/grip at origin (0, 0, 0) inside right palm
			var y_ratio: float = 0.50 if bool(spec.get("center_y", false)) else 0.28
			var grip_anchor_y: float = sb.position.y + sb.size.y * y_ratio
			gun_root.position = Vector3(
				-center_x,
				-grip_anchor_y + grip_y,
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
		"spine2": ["Spine2", "mixamorig:Spine2", "mixamorig_Spine2", "Spine1", "mixamorig:Spine1", "mixamorig_Spine1"],
		"r_arm": ["RightArm", "mixamorig:RightArm", "mixamorig_RightArm"],
		"r_fore": ["RightForeArm", "mixamorig:RightForeArm", "mixamorig_RightForeArm"],
		"r_hand": ["RightHand", "mixamorig:RightHand", "mixamorig_RightHand"],
		"l_arm": ["LeftArm", "mixamorig:LeftArm", "mixamorig_LeftArm"],
		"l_fore": ["LeftForeArm", "mixamorig:LeftForeArm", "mixamorig_LeftForeArm"],
		"l_hand": ["LeftHand", "mixamorig:LeftHand", "mixamorig_LeftHand"],
		"l_thigh": ["LeftUpLeg", "mixamorig:LeftUpLeg", "mixamorig_LeftUpLeg"],
		"l_shin": ["LeftLeg", "mixamorig:LeftLeg", "mixamorig_LeftLeg"],
		"l_foot": ["LeftFoot", "mixamorig:LeftFoot", "mixamorig_LeftFoot"],
		"r_thigh": ["RightUpLeg", "mixamorig:RightUpLeg", "mixamorig_RightUpLeg"],
		"r_shin": ["RightLeg", "mixamorig:RightLeg", "mixamorig_RightLeg"],
		"r_foot": ["RightFoot", "mixamorig:RightFoot", "mixamorig_RightFoot"],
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


static func pose_lobby_hero(
	skel: Skeleton3D,
	bones: Dictionary,
	rig_node: Node3D,
	gun_socket: Node3D,
	weapon_id: String,
	breath_time: float
) -> void:
	if skel == null or rig_node == null or not rig_node.is_inside_tree():
		return

	# Character faces +Z; Vector3.UP.cross(fwd) points to character's LEFT side
	var fwd: Vector3 = rig_node.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 1e-4:
		fwd = Vector3.BACK
	fwd = fwd.normalized()
	var char_left: Vector3 = Vector3.UP.cross(fwd).normalized()
	var char_right: Vector3 = -char_left

	var sway: float = sin(breath_time * 1.8) * 0.018

	# Confident balanced leg stance (feet slightly apart)
	var l_thigh: int = int(bones.get("l_thigh", -1))
	var l_shin: int = int(bones.get("l_shin", -1))
	var l_foot: int = int(bones.get("l_foot", -1))
	var r_thigh: int = int(bones.get("r_thigh", -1))
	var r_shin: int = int(bones.get("r_shin", -1))
	var r_foot: int = int(bones.get("r_foot", -1))

	if l_thigh >= 0 and l_shin >= 0:
		aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + char_left * 0.08 + fwd * 0.05).normalized())
		if l_foot >= 0:
			aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN + char_left * 0.04).normalized())

	if r_thigh >= 0 and r_shin >= 0:
		aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + char_right * 0.08 - fwd * 0.07).normalized())
		if r_foot >= 0:
			aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN + char_right * 0.04 - fwd * 0.03).normalized())

	var r_arm: int = int(bones.get("r_arm", -1))
	var r_fore: int = int(bones.get("r_fore", -1))
	var r_hand: int = int(bones.get("r_hand", -1))
	var l_arm: int = int(bones.get("l_arm", -1))
	var l_fore: int = int(bones.get("l_fore", -1))
	var l_hand: int = int(bones.get("l_hand", -1))

	var spec: Dictionary = GUN_SPECS.get(weapon_id, {"fore_dist": 0.25})
	var fore_dist: float = float(spec["fore_dist"])
	var is_jharu: bool = weapon_id == "jharu"
	var is_pistol: bool = fore_dist < 0.05 and not is_jharu

	var gun_dir: Vector3
	if is_jharu:
		# Proud Desi Heroine Melee Stance: Jharu held upright-diagonal to her right side, left hand at hip
		gun_dir = (Vector3.UP * (0.86 + sway * 0.5) + char_right * 0.42 + fwd * 0.20).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.78 + char_right * 0.30 + fwd * 0.22).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.55 + Vector3.UP * (0.68 + sway) + char_right * 0.12).normalized())
		# Confident left hand resting near saree hip/waistline
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * 0.44 - fwd * 0.08).normalized())
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.48 - char_left * 0.76 + fwd * 0.28).normalized())
	elif is_pistol:
		# One-handed confident pistol carry slightly raised out in front-right
		gun_dir = (fwd * 0.80 + char_left * 0.14 + Vector3.UP * (0.34 + sway)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.65 + fwd * 0.35 + char_right * 0.18).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.72 + Vector3.UP * (0.45 + sway) + char_left * 0.12).normalized())
		# Left arm rests confidently near left hip
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.84 + char_left * 0.22 - fwd * 0.06).normalized())
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.65 - char_left * 0.24 + fwd * 0.32).normalized())
	else:
		# Classic Free Fire two-handed across-chest rifle hold:
		# Right hand holds grip at right abdomen; barrel aims ACROSS toward char_left + forward + slightly up!
		gun_dir = (fwd * 0.56 + char_left * 0.76 + Vector3.UP * (0.20 + sway)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			var r_upper: Vector3 = (Vector3.DOWN * 0.82 + char_right * 0.18 + fwd * 0.14).normalized()
			var r_lower: Vector3 = (fwd * 0.78 + char_left * 0.42 + Vector3.UP * (0.18 + sway)).normalized()
			aim_bone_world(skel, r_arm, r_fore, r_upper)
			aim_bone_world(skel, r_fore, r_hand, r_lower)

	# Snap GunSocket right to RightHand world position and aim +Z along gun_dir
	var grip_world: Vector3 = rig_node.global_position + Vector3(0.0, 1.15, 0.0) + fwd * 0.25
	if gun_socket != null and is_instance_valid(gun_socket):
		skel.force_update_all_bone_transforms()
		if r_hand >= 0:
			grip_world = skel.to_global(skel.get_bone_global_pose(r_hand).origin)
		gun_socket.global_position = grip_world
		var up_v: Vector3 = Vector3.FORWARD if absf(gun_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		gun_socket.look_at(gun_socket.global_position - gun_dir, up_v)

	# Solve Left Arm directly toward the gun's REAL foregrip world position so hand grips barrel/handguard!
	if not is_pistol and not is_jharu and l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
		skel.force_update_all_bone_transforms()
		var foregrip_world: Vector3 = grip_world + gun_dir * fore_dist + Vector3(0.0, 0.01, 0.0)
		var l_shoulder_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_arm).origin)
		var elbow_target_w: Vector3 = l_shoulder_w.lerp(foregrip_world, 0.48) + Vector3(0.0, -0.22, 0.0) + char_left * 0.14
		aim_bone_world(skel, l_arm, l_fore, (elbow_target_w - l_shoulder_w).normalized())
		skel.force_update_all_bone_transforms()
		var l_elbow_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_fore).origin)
		aim_bone_world(skel, l_fore, l_hand, (foregrip_world - l_elbow_w).normalized())
