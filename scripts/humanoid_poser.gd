class_name HumanoidPoser
extends RefCounted

const GUN_PATHS := {
	"knife": "res://assets/models/guns/knife.glb",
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
	"fists": {"len": 0.0, "back": 0.0, "grip_y": 0.0, "fore_dist": 0.0, "melee": true},
	"knife": {"len": 0.36, "back": 0.09, "grip_y": 0.0, "fore_dist": 0.0, "center_y": true},
	"jharu": {"len": 1.06, "back": 0.34, "grip_y": 0.0, "fore_dist": 0.0, "center_y": true},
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


static func stop_all_animations(node: Node) -> void:
	if node == null:
		return
	if node is AnimationPlayer:
		var ap := node as AnimationPlayer
		ap.stop(true)
		ap.active = false
	for child in node.get_children():
		stop_all_animations(child)


static func normalize_character_height(model: Node3D, target_height: float = 1.72) -> float:
	model.scale = Vector3.ONE
	model.position = Vector3.ZERO

	var skel: Skeleton3D = find_skeleton(model)
	if skel != null and skel.get_bone_count() > 0:
		skel.force_update_all_bone_transforms()
		var min_y: float = 99999.0
		var max_y: float = -99999.0
		var has_head_top: bool = false
		for i in skel.get_bone_count():
			var bname: String = skel.get_bone_name(i).to_lower()
			if "camera" in bname or "hlp_" in bname or bname.begins_with("root") or "rootjoint" in bname:
				continue
			if "headtop" in bname:
				has_head_top = true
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
		if skel_h > 0.005:
			var full_h: float = skel_h * (1.07 if has_head_top else 1.15)
			var sole_margin: float = skel_h * 0.055
			var s: float = target_height / full_h
			model.scale = Vector3.ONE * s
			var base_y: float = -(min_y - sole_margin) * s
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
	stop_all_animations(gun_root)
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


static func _find_bone_smart(skel: Skeleton3D, exact_names: Array, sub_patterns: Array) -> int:
	for name_cand in exact_names:
		var idx: int = skel.find_bone(str(name_cand))
		if idx != -1:
			return idx

	var count: int = skel.get_bone_count()
	for pat in sub_patterns:
		var pat_l: String = str(pat).to_lower()
		var best_idx: int = -1
		var best_len: int = 9999
		for i in count:
			var bname: String = skel.get_bone_name(i).to_lower()
			if "twist" in bname or "roll" in bname or "forearm1" in bname or "forearm2" in bname or "_end" in bname or "steps" in bname or "ref_" in bname:
				continue
			if "thumb" in bname or "index" in bname or "middle" in bname or "ring" in bname or "pinky" in bname or "finger" in bname:
				continue
			if "fore" in bname and not ("fore" in pat_l):
				continue
			if "headtop" in bname or "headwear" in bname:
				continue
			if pat_l in bname and bname.length() < best_len:
				best_idx = i
				best_len = bname.length()
		if best_idx != -1:
			return best_idx
	return -1


static func cache_bones(skel: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	if skel == null:
		return result

	var specs: Dictionary = {
		"hips": {
			"exact": ["Hips", "mixamorig:Hips", "mixamorig_Hips"],
			"sub": ["hips", "pelvis", "spine_01"],
		},
		"spine": {
			"exact": ["Spine", "mixamorig:Spine", "mixamorig_Spine"],
			"sub": ["spine_0", "bip001 spine_", "spine_02"],
		},
		"spine2": {
			"exact": ["Spine2", "mixamorig:Spine2", "mixamorig_Spine2", "Spine1", "mixamorig:Spine1", "mixamorig_Spine1"],
			"sub": ["spine2", "spine_03", "spine1", "spine_02"],
		},
		"head": {
			"exact": ["Head", "mixamorig:Head", "mixamorig_Head"],
			"sub": ["head_0", "bip001 head", "head.x"],
		},
		"r_arm": {
			"exact": ["RightArm", "mixamorig:RightArm", "mixamorig_RightArm"],
			"sub": ["rightarm", "r upperarm", "arm_stretch.r", "right_arm"],
		},
		"r_fore": {
			"exact": ["RightForeArm", "mixamorig:RightForeArm", "mixamorig_RightForeArm"],
			"sub": ["rightforearm", "r forearm", "forearm_stretch.r"],
		},
		"r_hand": {
			"exact": ["RightHand", "mixamorig:RightHand", "mixamorig_RightHand"],
			"sub": ["righthand", "r hand", "hand.r"],
		},
		"l_arm": {
			"exact": ["LeftArm", "mixamorig:LeftArm", "mixamorig_LeftArm"],
			"sub": ["leftarm", "l upperarm", "arm_stretch.l", "left_arm"],
		},
		"l_fore": {
			"exact": ["LeftForeArm", "mixamorig:LeftForeArm", "mixamorig_LeftForeArm"],
			"sub": ["leftforearm", "l forearm", "forearm_stretch.l"],
		},
		"l_hand": {
			"exact": ["LeftHand", "mixamorig:LeftHand", "mixamorig_LeftHand"],
			"sub": ["lefthand", "l hand", "hand.l"],
		},
		"l_thigh": {
			"exact": ["LeftUpLeg", "mixamorig:LeftUpLeg", "mixamorig_LeftUpLeg"],
			"sub": ["leftupleg", "l thigh", "thigh_stretch.l"],
		},
		"l_shin": {
			"exact": ["LeftLeg", "mixamorig:LeftLeg", "mixamorig_LeftLeg"],
			"sub": ["leftleg", "l calf", "leg_stretch.l"],
		},
		"l_foot": {
			"exact": ["LeftFoot", "mixamorig:LeftFoot", "mixamorig_LeftFoot"],
			"sub": ["leftfoot", "l foot", "foot.l"],
		},
		"r_thigh": {
			"exact": ["RightUpLeg", "mixamorig:RightUpLeg", "mixamorig_RightUpLeg"],
			"sub": ["rightupleg", "r thigh", "thigh_stretch.r"],
		},
		"r_shin": {
			"exact": ["RightLeg", "mixamorig:RightLeg", "mixamorig_RightLeg"],
			"sub": ["rightleg", "r calf", "leg_stretch.r"],
		},
		"r_foot": {
			"exact": ["RightFoot", "mixamorig:RightFoot", "mixamorig_RightFoot"],
			"sub": ["rightfoot", "r foot", "foot.r"],
		},
	}

	for key in specs.keys():
		var cfg: Dictionary = specs[key]
		var idx: int = _find_bone_smart(skel, cfg["exact"] as Array, cfg["sub"] as Array)
		if idx != -1:
			result[key] = idx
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

	var t: float = breath_time
	var breath: float = sin(t * 2.05)
	var shift: float = sin(t * 0.92)
	var inspect: float = sin(t * 1.38 + 0.6)
	var sway: float = breath * 0.030

	# 1. Fluid upper-body breathing + weight shift on Spine & Head look
	var spine: int = int(bones.get("spine", -1))
	var spine2: int = int(bones.get("spine2", -1))
	var head: int = int(bones.get("head", -1))
	if spine >= 0 and spine2 >= 0:
		var spine_dir: Vector3 = (Vector3.UP + char_left * (shift * 0.042) + fwd * (0.02 + breath * 0.026)).normalized()
		aim_bone_world(skel, spine, spine2, spine_dir)
	if head >= 0:
		var rest_h: Quaternion = skel.get_bone_rest(head).basis.get_rotation_quaternion()
		var gaze_q := Quaternion(Vector3.UP, shift * 0.09 + inspect * 0.04) * Quaternion(Vector3.RIGHT, -0.04 + breath * 0.025)
		skel.set_bone_pose_rotation(head, rest_h * gaze_q)

	# 2. Athletic combat leg stance with subtle weight-transfer flex
	var l_thigh: int = int(bones.get("l_thigh", -1))
	var l_shin: int = int(bones.get("l_shin", -1))
	var l_foot: int = int(bones.get("l_foot", -1))
	var r_thigh: int = int(bones.get("r_thigh", -1))
	var r_shin: int = int(bones.get("r_shin", -1))
	var r_foot: int = int(bones.get("r_foot", -1))

	if l_thigh >= 0 and l_shin >= 0:
		aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + char_left * (0.10 + shift * 0.02) + fwd * 0.09).normalized())
		if l_foot >= 0:
			aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN + char_left * 0.04 - fwd * 0.04).normalized())

	if r_thigh >= 0 and r_shin >= 0:
		aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + char_right * (0.10 - shift * 0.02) - fwd * 0.09).normalized())
		if r_foot >= 0:
			aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN + char_right * 0.04 - fwd * 0.04).normalized())

	var r_arm: int = int(bones.get("r_arm", -1))
	var r_fore: int = int(bones.get("r_fore", -1))
	var r_hand: int = int(bones.get("r_hand", -1))
	var l_arm: int = int(bones.get("l_arm", -1))
	var l_fore: int = int(bones.get("l_fore", -1))
	var l_hand: int = int(bones.get("l_hand", -1))

	var spec: Dictionary = GUN_SPECS.get(weapon_id, {"fore_dist": 0.25})
	var fore_dist: float = float(spec["fore_dist"])
	var is_jharu: bool = weapon_id == "jharu"
	var is_knife: bool = weapon_id == "knife"
	var is_fists: bool = weapon_id == "fists"
	var is_pistol: bool = fore_dist < 0.05 and not is_jharu and not is_knife and not is_fists

	var gun_dir: Vector3
	if is_fists:
		# Boxing / Martial Arts Idle Stance
		gun_dir = (fwd * 0.8 + Vector3.UP * 0.4).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.68 + char_right * 0.25 + fwd * 0.32).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.55 + Vector3.UP * (0.72 + sway * 1.4) + char_left * 0.22).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.62 + char_left * 0.26 + fwd * 0.36).normalized())
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.62 + Vector3.UP * (0.68 - sway * 1.2) + char_right * 0.20).normalized())
	elif is_knife:
		# Tactical Commando Knife Stance
		gun_dir = (fwd * 0.65 + Vector3.UP * (0.62 + sway * 1.2) + char_right * 0.34).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.72 + char_right * 0.30 + fwd * 0.28).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.60 + Vector3.UP * (0.68 + sway * 1.4) + char_left * 0.14).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * (0.32 - shift * 0.03) + fwd * 0.20).normalized())
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.52 + Vector3.UP * 0.58 + char_right * 0.24).normalized())
	elif is_jharu:
		# Proud Free Fire Hero Melee Stance: Jharu held confidently with breathing heft & hip pose
		gun_dir = (Vector3.UP * (0.85 + sway * 0.8) + char_right * (0.42 + inspect * 0.05) + fwd * (0.22 + breath * 0.04)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.76 + char_right * (0.30 + shift * 0.03) + fwd * (0.24 + breath * 0.04)).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.56 + Vector3.UP * (0.68 + sway * 1.4) + char_right * (0.10 + inspect * 0.04)).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * (0.44 - shift * 0.03) - fwd * 0.08).normalized())
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.46 - char_left * 0.76 + fwd * (0.28 + breath * 0.03)).normalized())
	elif is_pistol:
		# One-handed tactical pistol idle with confident subtle aim sway
		gun_dir = (fwd * 0.80 + char_left * (0.14 + inspect * 0.06) + Vector3.UP * (0.34 + sway * 1.3)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.65 + fwd * 0.36 + char_right * 0.18).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.72 + Vector3.UP * (0.45 + sway * 1.4) + char_left * (0.12 + inspect * 0.04)).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.84 + char_left * (0.22 - shift * 0.03) - fwd * 0.06).normalized())
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.65 - char_left * 0.24 + fwd * (0.32 + breath * 0.04)).normalized())
	else:
		# Classic Free Fire two-handed across-chest rifle hold with living breathing inspection
		gun_dir = (fwd * (0.56 + inspect * 0.05) + char_left * (0.76 - inspect * 0.04) + Vector3.UP * (0.21 + sway * 1.3)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			var r_upper: Vector3 = (Vector3.DOWN * 0.82 + char_right * (0.18 + shift * 0.03) + fwd * 0.15).normalized()
			var r_lower: Vector3 = (fwd * 0.78 + char_left * 0.42 + Vector3.UP * (0.19 + sway * 1.5)).normalized()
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
	if not is_pistol and not is_jharu and not is_knife and not is_fists and l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
		skel.force_update_all_bone_transforms()
		var foregrip_world: Vector3 = grip_world + gun_dir * fore_dist + Vector3(0.0, 0.01, 0.0)
		var l_shoulder_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_arm).origin)
		var elbow_target_w: Vector3 = l_shoulder_w.lerp(foregrip_world, 0.48) + Vector3(0.0, -0.22, 0.0) + char_left * 0.14
		aim_bone_world(skel, l_arm, l_fore, (elbow_target_w - l_shoulder_w).normalized())
		skel.force_update_all_bone_transforms()
		var l_elbow_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_fore).origin)
		aim_bone_world(skel, l_fore, l_hand, (foregrip_world - l_elbow_w).normalized())


static func pose_combat_character(
	skel: Skeleton3D,
	bones: Dictionary,
	rig_node: Node3D,
	gun_socket: Node3D,
	weapon_id: String,
	phase_time: float,
	move_speed: float,
	is_grounded: bool,
	aim_pitch: float,
	fire_pulse: float,
	is_skydiving: bool,
	has_parachute: bool
) -> void:
	if skel == null or rig_node == null or not rig_node.is_inside_tree():
		return

	var fwd: Vector3 = rig_node.global_transform.basis.z
	fwd.y = 0.0
	if fwd.length_squared() < 1e-4:
		fwd = Vector3.BACK
	fwd = fwd.normalized()
	var char_left: Vector3 = Vector3.UP.cross(fwd).normalized()
	var char_right: Vector3 = -char_left

	var spine: int = int(bones.get("spine", -1))
	var spine2: int = int(bones.get("spine2", -1))
	var head: int = int(bones.get("head", -1))
	var l_thigh: int = int(bones.get("l_thigh", -1))
	var l_shin: int = int(bones.get("l_shin", -1))
	var l_foot: int = int(bones.get("l_foot", -1))
	var r_thigh: int = int(bones.get("r_thigh", -1))
	var r_shin: int = int(bones.get("r_shin", -1))
	var r_foot: int = int(bones.get("r_foot", -1))
	var r_arm: int = int(bones.get("r_arm", -1))
	var r_fore: int = int(bones.get("r_fore", -1))
	var r_hand: int = int(bones.get("r_hand", -1))
	var l_arm: int = int(bones.get("l_arm", -1))
	var l_fore: int = int(bones.get("l_fore", -1))
	var l_hand: int = int(bones.get("l_hand", -1))

	if is_skydiving:
		if spine >= 0 and spine2 >= 0:
			var lean: Vector3 = (Vector3.UP * (0.94 if has_parachute else 0.55) + fwd * (0.12 if has_parachute else 0.82)).normalized()
			aim_bone_world(skel, spine, spine2, lean)
		if has_parachute:
			# Hanging under canopy holding parachute risers overhead
			if l_thigh >= 0 and l_shin >= 0:
				aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + fwd * 0.25 + char_left * 0.10).normalized())
				if l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN - fwd * 0.22).normalized())
			if r_thigh >= 0 and r_shin >= 0:
				aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + fwd * 0.14 + char_right * 0.10).normalized())
				if r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN - fwd * 0.30).normalized())
			if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
				aim_bone_world(skel, r_arm, r_fore, (Vector3.UP * 0.65 + char_right * 0.68 + fwd * 0.22).normalized())
				aim_bone_world(skel, r_fore, r_hand, (Vector3.UP * 0.92 - char_right * 0.25 + fwd * 0.18).normalized())
			if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
				aim_bone_world(skel, l_arm, l_fore, (Vector3.UP * 0.65 + char_left * 0.68 + fwd * 0.22).normalized())
				aim_bone_world(skel, l_fore, l_hand, (Vector3.UP * 0.92 - char_left * 0.25 + fwd * 0.18).normalized())
		else:
			# Freefall spread-eagle pose
			var flt: float = sin(phase_time * 9.0) * 0.08
			if l_thigh >= 0 and l_shin >= 0:
				aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN * 0.72 - fwd * 0.60 + char_left * 0.26).normalized())
				if l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.UP * 0.30 - fwd * 0.88).normalized())
			if r_thigh >= 0 and r_shin >= 0:
				aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN * 0.72 - fwd * 0.60 + char_right * 0.26).normalized())
				if r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.UP * 0.30 - fwd * 0.88).normalized())
			if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
				aim_bone_world(skel, r_arm, r_fore, (char_right * 0.88 + Vector3.UP * (0.28 + flt) - fwd * 0.25).normalized())
				aim_bone_world(skel, r_fore, r_hand, (char_right * 0.55 + fwd * 0.65 + Vector3.UP * 0.40).normalized())
			if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
				aim_bone_world(skel, l_arm, l_fore, (char_left * 0.88 + Vector3.UP * (0.28 - flt) - fwd * 0.25).normalized())
				aim_bone_world(skel, l_fore, l_hand, (char_left * 0.55 + fwd * 0.65 + Vector3.UP * 0.40).normalized())
		return

	# Grounded / Jumping Combat Animation
	var run_blend: float = clampf(move_speed / 5.5, 0.0, 1.0)
	var stride: float = sin(phase_time * 11.5) * run_blend
	var bounce: float = absf(sin(phase_time * 11.5)) * 0.05 * run_blend

	if spine >= 0 and spine2 >= 0:
		var lean_f: float = 0.04 + 0.16 * run_blend
		aim_bone_world(skel, spine, spine2, (Vector3.UP + fwd * lean_f + char_left * (stride * 0.05)).normalized())
	if head >= 0:
		var rest_h: Quaternion = skel.get_bone_rest(head).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(head, rest_h * Quaternion(Vector3.RIGHT, clampf(-aim_pitch * 0.45, -0.35, 0.35)))

	if not is_grounded:
		# Jump tuck pose
		if l_thigh >= 0 and l_shin >= 0:
			aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN * 0.55 + fwd * 0.72 + char_left * 0.10).normalized())
			if l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN * 0.85 - fwd * 0.42).normalized())
		if r_thigh >= 0 and r_shin >= 0:
			aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN * 0.75 + fwd * 0.45 + char_right * 0.10).normalized())
			if r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN * 0.75 - fwd * 0.52).normalized())
	else:
		# Running / Combat Stance Legs
		var l_fwd_amt: float = 0.08 + stride * 0.62
		var r_fwd_amt: float = -0.06 - stride * 0.62
		var l_knee_back: float = -maxf(0.0, -stride) * 0.55 - 0.08
		var r_knee_back: float = -maxf(0.0, stride) * 0.55 - 0.08
		if l_thigh >= 0 and l_shin >= 0:
			aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + fwd * l_fwd_amt + char_left * 0.09).normalized())
			if l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN + fwd * l_knee_back + char_left * 0.03).normalized())
		if r_thigh >= 0 and r_shin >= 0:
			aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + fwd * r_fwd_amt + char_right * 0.09).normalized())
			if r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN + fwd * r_knee_back + char_right * 0.03).normalized())

	var spec: Dictionary = GUN_SPECS.get(weapon_id, {"fore_dist": 0.25})
	var fore_dist: float = float(spec["fore_dist"])
	var is_jharu: bool = weapon_id == "jharu"
	var is_knife: bool = weapon_id == "knife"
	var is_fists: bool = weapon_id == "fists"
	var is_pistol: bool = fore_dist < 0.05 and not is_jharu and not is_knife and not is_fists
	var kick: float = fire_pulse * 0.18

	var gun_dir: Vector3
	if is_fists:
		# Boxing guard + explosive punch jab when fire_pulse > 0
		var punch: float = sin(fire_pulse * PI) * 1.2
		gun_dir = (fwd * (0.85 + punch * 0.3) + Vector3.UP * 0.25).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * (0.55 - punch * 0.5) + char_right * 0.22 + fwd * (0.35 + punch * 0.85)).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * (0.62 + punch * 0.65) + Vector3.UP * (0.65 - punch * 0.45) + char_left * 0.16).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.58 + char_left * 0.24 + fwd * (0.38 - stride * 0.25)).normalized())
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.64 + Vector3.UP * 0.62 + char_right * 0.18).normalized())
	elif is_knife:
		# Tactical rapid forward slash
		var slash: float = sin(fire_pulse * PI) * 1.25
		gun_dir = (fwd * (0.68 + slash * 0.65) + Vector3.UP * (0.55 - slash * 0.55) + char_right * (0.28 - slash * 0.65)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.58 + char_right * (0.25 - slash * 0.38) + fwd * (0.42 + slash * 0.52)).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * (0.72 + slash * 0.4) + Vector3.UP * (0.48 - slash * 0.38) + char_left * (0.1 + slash * 0.2)).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * 0.30 + fwd * (0.18 - stride * 0.35)).normalized())
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.48 + Vector3.UP * 0.50 + char_right * 0.22).normalized())
	elif is_jharu:
		var swing: float = sin(fire_pulse * PI) * 1.15
		gun_dir = (Vector3.UP * (0.72 - swing * 0.65) + fwd * (0.45 + swing * 0.65) + char_right * (0.38 - swing * 0.55)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.68 + char_right * (0.28 - swing * 0.3) + fwd * (0.35 + swing * 0.4)).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * (0.65 + swing * 0.3) + Vector3.UP * (0.55 - swing * 0.4) + char_right * 0.12).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.78 + char_left * 0.30 - fwd * (stride * 0.45)).normalized())
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.45 + char_left * 0.15 + fwd * (0.35 - stride * 0.35)).normalized())
	elif is_pistol:
		gun_dir = (fwd * 0.92 + Vector3.UP * (clampf(aim_pitch, -0.45, 0.45) + kick + bounce)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (fwd * 0.78 + Vector3.DOWN * 0.22 + char_right * 0.15).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.90 + Vector3.UP * (0.18 + aim_pitch * 0.6 + kick)).normalized())
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.80 + char_left * 0.24 - fwd * (stride * 0.45)).normalized())
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.45 + fwd * (0.32 - stride * 0.3)).normalized())
	else:
		# Aim rifle cleanly forward toward crosshair direction while running/firing!
		var aim_y: float = clampf(aim_pitch * 0.75, -0.45, 0.45) + kick * 0.45 + bounce * 0.4
		var across: float = 0.18 if run_blend < 0.35 else 0.42
		gun_dir = (fwd * 0.94 + char_left * across + Vector3.UP * aim_y).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.62 + fwd * 0.58 + char_right * 0.18).normalized())
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.84 + char_left * 0.30 + Vector3.UP * (0.22 + aim_y)).normalized())

	var grip_world: Vector3 = rig_node.global_position + Vector3(0.0, 1.15, 0.0) + fwd * 0.25
	if gun_socket != null and is_instance_valid(gun_socket):
		skel.force_update_all_bone_transforms()
		if r_hand >= 0:
			grip_world = skel.to_global(skel.get_bone_global_pose(r_hand).origin)
		gun_socket.global_position = grip_world
		var up_v: Vector3 = Vector3.FORWARD if absf(gun_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		gun_socket.look_at(gun_socket.global_position - gun_dir, up_v)

	if not is_pistol and not is_jharu and not is_knife and not is_fists and l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
		skel.force_update_all_bone_transforms()
		var foregrip_world: Vector3 = grip_world + gun_dir * fore_dist
		var l_shoulder_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_arm).origin)
		var elbow_target_w: Vector3 = l_shoulder_w.lerp(foregrip_world, 0.48) + Vector3(0.0, -0.22, 0.0) + char_left * 0.14
		aim_bone_world(skel, l_arm, l_fore, (elbow_target_w - l_shoulder_w).normalized())
		skel.force_update_all_bone_transforms()
		var l_elbow_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_fore).origin)
		aim_bone_world(skel, l_fore, l_hand, (foregrip_world - l_elbow_w).normalized())
