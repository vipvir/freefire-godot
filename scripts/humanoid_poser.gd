class_name HumanoidPoser
extends RefCounted

static func has_gun_model(weapon_id: String) -> bool:
	var sp: Dictionary = ArmoryDB.get_weapon(weapon_id)
	return str(sp.get("glb", "")) != ""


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


static func build_normalized_gun(weapon_id: String, gun_skin_id: String = "skin_default") -> Node3D:
	var holder := Node3D.new()
	holder.name = "Gun_" + weapon_id
	var spec: Dictionary = ArmoryDB.get_weapon(weapon_id)
	var path: String = str(spec.get("glb", ""))
	if path == "" or not ResourceLoader.exists(path):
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

	# Orthonormal basis mapping GLB (fwd_axis -> +Z muzzle, up_axis -> +Y top)
	var f_v: Vector3 = (spec.get("fwd_axis", Vector3(1.0, 0.0, 0.0)) as Vector3).normalized()
	var u_v: Vector3 = (spec.get("up_axis", Vector3(0.0, 1.0, 0.0)) as Vector3).normalized()
	var r_v: Vector3 = u_v.cross(f_v).normalized()
	if r_v.length_squared() < 1e-4:
		u_v = Vector3.UP
		r_v = u_v.cross(f_v).normalized()
	u_v = f_v.cross(r_v).normalized()
	var align_b := Basis(r_v, u_v, f_v).transposed().orthonormalized()
	gun_root.transform = Transform3D(align_b, Vector3.ZERO)
	holder.add_child(gun_root)

	_apply_weapon_skin(gun_root, spec, gun_skin_id)

	var target_len: float = float(spec.get("len", 0.70))
	var back_overhang: float = float(spec.get("back", 0.20))
	var grip_y: float = float(spec.get("grip_y", 0.02))

	var raw_res: Dictionary = compute_aabb(gun_root, Transform3D.IDENTITY)
	if bool(raw_res.get("ok", false)):
		var raw_box: AABB = raw_res["box"] as AABB
		var raw_len: float = maxf(0.005, maxf(raw_box.size.z, raw_box.size.x * 0.5))
		var s: float = target_len / raw_len
		gun_root.scale = Vector3.ONE * s

		var scaled_res: Dictionary = compute_aabb(gun_root, Transform3D.IDENTITY)
		if bool(scaled_res.get("ok", false)):
			var sb: AABB = scaled_res["box"] as AABB
			var center_x: float = sb.position.x + sb.size.x * 0.5
			var y_ratio: float = 0.50 if bool(spec.get("center_y", false)) else 0.28
			var grip_anchor_y: float = sb.position.y + sb.size.y * y_ratio
			gun_root.position = Vector3(
				-center_x,
				-grip_anchor_y + grip_y,
				-sb.position.z - back_overhang
			)
	return holder


static func _apply_weapon_skin(node: Node, spec: Dictionary, gun_skin_id: String = "skin_default") -> void:
	var has_katana: bool = spec.has("blade") and spec.has("edge")
	var gskin: Dictionary = ArmoryDB.get_gun_skin(gun_skin_id)
	var use_gskin: bool = (not has_katana) and (not bool(gskin.get("raw", true))) and str(spec.get("cat", "")) != "KATANA"
	var has_gun_tint: bool = spec.has("pri") and spec.has("acc")
	if not has_katana and not use_gskin and not has_gun_tint:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var dup := m.duplicate() as BaseMaterial3D
					var mname: String = m.resource_name.to_lower()
					if has_katana:
						if "edge" in mname or "guard" in mname or "tsuba" in mname or si == 1:
							var ecol: Color = spec["edge"] as Color
							dup.albedo_color = ecol
							dup.emission_enabled = true
							dup.emission = ecol
							dup.emission_energy_multiplier = 1.15
						elif "hilt" in mname or "wrap" in mname or "handle" in mname:
							dup.albedo_color = spec["hilt"] as Color
						else:
							var bcol: Color = spec["blade"] as Color
							dup.albedo_color = bcol.lerp(Color.WHITE, 0.25)
							dup.metallic = 0.72
							dup.roughness = 0.26
					elif use_gskin:
						var scol: Color = gskin["col"] as Color
						var blend_amt: float = 0.58 if (si % 2 == 0) else 0.25
						dup.albedo_color = dup.albedo_color.lerp(scol, blend_amt)
						dup.metallic = maxf(dup.metallic, float(gskin.get("metal", 0.3)))
						var em_e: float = float(gskin.get("energy", 0.0))
						if em_e > 0.05 and (si % 2 == 0):
							dup.emission_enabled = true
							dup.emission = gskin["emit"] as Color
							dup.emission_energy_multiplier = em_e * 0.45
					elif has_gun_tint:
						if "primary" in mname:
							dup.albedo_color = spec["pri"] as Color
						elif "accent" in mname:
							dup.albedo_color = spec["acc"] as Color
					mi.set_surface_override_material(si, dup)
	for child in node.get_children():
		_apply_weapon_skin(child, spec, gun_skin_id)


static func apply_outfit_to_model(model: Node, outfit_id: String) -> void:
	if model == null:
		return
	var out: Dictionary = ArmoryDB.get_outfit(outfit_id)
	var is_raw: bool = bool(out.get("raw", true))
	var pri: Color = out.get("pri", Color.WHITE) as Color
	var trim: Color = out.get("trim", Color.WHITE) as Color
	var vest: Color = out.get("vest", Color.WHITE) as Color
	_tint_outfit_recursive(model, is_raw, pri, trim, vest)


static func _tint_outfit_recursive(node: Node, is_raw: bool, pri: Color, trim: Color, vest: Color) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var m_name: String = m.resource_name.to_lower()
					if "eye" in m_name or "skin" in m_name or "face" in m_name or "head" in m_name or "hair" in m_name or "cornea" in m_name or "lash" in m_name or "mouth" in m_name or "teeth" in m_name:
						continue
					var dup := m.duplicate() as BaseMaterial3D
					if is_raw:
						dup.albedo_color = Color.WHITE
					elif "gold" in m_name or "trim" in m_name or "deco" in m_name or "strap" in m_name or "belt" in m_name:
						dup.albedo_color = dup.albedo_color.lerp(trim, 0.72)
					elif "armor" in m_name or "vest" in m_name or "boot" in m_name or "shoe" in m_name or "pant" in m_name:
						dup.albedo_color = dup.albedo_color.lerp(vest.lightened(0.25), 0.65)
					else:
						dup.albedo_color = dup.albedo_color.lerp(pri, 0.72)
					mi.set_surface_override_material(si, dup)
	for child in node.get_children():
		_tint_outfit_recursive(child, is_raw, pri, trim, vest)


static var _cosmetic_cache: Dictionary = {}


static func _tint_cosmetic_node(node: Node, col: Color, acc: Color, is_raw: bool) -> void:
	if is_raw:
		return
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var dup := m.duplicate() as BaseMaterial3D
					var tint: Color = col if (si % 2 == 0) else acc
					dup.albedo_color = dup.albedo_color.lerp(tint, 0.68)
					dup.metallic = maxf(dup.metallic, 0.35)
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_tint_cosmetic_node(c, col, acc, is_raw)


static func _spawn_cosmetic_glb(path: String, target_dim: float, col: Color, acc: Color, is_raw: bool) -> Node3D:
	if path == "" or not ResourceLoader.exists(path):
		return null
	if not _cosmetic_cache.has(path):
		_cosmetic_cache[path] = load(path)
	var packed: Resource = _cosmetic_cache.get(path)
	if not (packed is PackedScene):
		return null
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return null
	var n3 := inst as Node3D
	stop_all_animations(n3)
	_tint_cosmetic_node(n3, col, acc, is_raw)
	var res: Dictionary = compute_aabb(n3, Transform3D.IDENTITY)
	if bool(res.get("ok", false)):
		var box: AABB = res["box"] as AABB
		var md: float = maxf(0.01, maxf(box.size.x, maxf(box.size.y, box.size.z)))
		var s: float = target_dim / md
		n3.scale = Vector3.ONE * s
		n3.position = Vector3(
			-(box.position.x + box.size.x * 0.5) * s,
			-(box.position.y + box.size.y * 0.5) * s,
			-(box.position.z + box.size.z * 0.5) * s
		)
	return n3


static func attach_cosmetic_gear(skel: Skeleton3D, bones: Dictionary, rig_node: Node3D, headgear_id: String, backpack_id: String) -> void:
	if rig_node == null:
		return
	for old_name in ["FFHeadgearAttach", "FFBackpackAttach"]:
		var old := rig_node.find_child(old_name, true, false)
		if old != null:
			old.queue_free()
	if skel == null:
		return

	# Walk full parent chain from Skeleton3D up to rig_node so 0.01x/100x skeletons scale to exact real-world meters!
	var cum_s: float = 1.0
	var cur_p: Node = skel
	while cur_p != null and cur_p != rig_node:
		if cur_p is Node3D:
			cum_s *= absf((cur_p as Node3D).scale.x)
		cur_p = cur_p.get_parent()
	var inv_s: float = 1.0 / maxf(0.0001, cum_s)

	if headgear_id != "" and headgear_id != "head_none":
		var h_idx: int = int(bones.get("head", -1))
		if h_idx >= 0:
			var sp: Dictionary = ArmoryDB.get_headgear(headgear_id)
			var h_glb: String = str(sp.get("glb", ""))
			if h_glb != "":
				var ba := BoneAttachment3D.new()
				ba.name = "FFHeadgearAttach"
				ba.bone_idx = h_idx
				skel.add_child(ba)
				var holder := Node3D.new()
				holder.scale = Vector3.ONE * inv_s
				ba.add_child(holder)
				var is_cap: bool = "cap" in h_glb
				var target_h: float = 0.225 if is_cap else 0.205
				var mesh_n: Node3D = _spawn_cosmetic_glb(h_glb, target_h, sp["col"] as Color, sp["acc"] as Color, bool(sp.get("raw", true)))
				if mesh_n != null:
					var wrap := Node3D.new()
					if is_cap:
						wrap.position = Vector3(0.0, 0.105, 0.032)
					else:
						wrap.position = Vector3(0.0, 0.082, 0.010)
					wrap.add_child(mesh_n)
					holder.add_child(wrap)

	if backpack_id != "" and backpack_id != "pack_none":
		var sp_idx: int = int(bones.get("spine2", bones.get("spine", -1)))
		if sp_idx >= 0:
			var bp: Dictionary = ArmoryDB.get_backpack(backpack_id)
			var b_glb: String = str(bp.get("glb", ""))
			if b_glb != "" and int(bp.get("tier", 0)) > 0:
				var ba2 := BoneAttachment3D.new()
				ba2.name = "FFBackpackAttach"
				ba2.bone_idx = sp_idx
				skel.add_child(ba2)
				var holder2 := Node3D.new()
				holder2.scale = Vector3.ONE * inv_s
				ba2.add_child(holder2)
				var pack_n: Node3D = _spawn_cosmetic_glb(b_glb, 0.34, bp["col"] as Color, bp["acc"] as Color, bool(bp.get("raw", true)))
				if pack_n != null:
					var wrap2 := Node3D.new()
					wrap2.position = Vector3(0.0, 0.01, -0.135)
					# Both backpack GLBs are already +Y upright; mil pack straps face -Z so flip Y by PI onto hero back
					if "backpack_mil" in b_glb:
						wrap2.rotation = Vector3(0.0, PI, 0.0)
					else:
						wrap2.rotation = Vector3.ZERO
					wrap2.add_child(pack_n)
					holder2.add_child(wrap2)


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


static func cache_bones(skel: Skeleton3D, model_root: Node3D = null) -> Dictionary:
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

	# Calibrate twist-free anatomical bind-pose frames so ALL 5 skeletons execute 100% identical movement & weapon grip!
	skel.reset_bone_poses()
	skel.force_update_all_bone_transforms()
	var skel_to_model := Basis.IDENTITY
	var cur: Node = skel
	while cur != null and cur != model_root:
		if cur is Node3D:
			skel_to_model = (cur as Node3D).transform.basis.orthonormalized() * skel_to_model
		cur = cur.get_parent()
	var model_to_skel: Basis = skel_to_model.inverse().orthonormalized()
	var fwd_s: Vector3 = (model_to_skel * Vector3.BACK).normalized()
	var up_s: Vector3 = (model_to_skel * Vector3.UP).normalized()

	var refs: Dictionary = {}
	var pairs := [
		["spine", "spine2", fwd_s],
		["l_thigh", "l_shin", fwd_s],
		["l_shin", "l_foot", fwd_s],
		["r_thigh", "r_shin", fwd_s],
		["r_shin", "r_foot", fwd_s],
		["l_arm", "l_fore", (fwd_s * 0.7 + up_s * 0.7).normalized()],
		["l_fore", "l_hand", fwd_s],
		["r_arm", "r_fore", (fwd_s * 0.7 + up_s * 0.7).normalized()],
		["r_fore", "r_hand", fwd_s],
	]
	for pr in pairs:
		var bi: int = int(result.get(pr[0], -1))
		var ci: int = int(result.get(pr[1], -1))
		if bi < 0 or ci < 0:
			continue
		var d_len: Vector3 = skel.get_bone_global_pose(ci).origin - skel.get_bone_global_pose(bi).origin
		if d_len.length_squared() < 1e-6:
			continue
		d_len = d_len.normalized()
		var pole: Vector3 = pr[2] as Vector3
		var d_side: Vector3 = pole.cross(d_len)
		if d_side.length_squared() < 1e-5:
			d_side = up_s.cross(d_len)
		d_side = d_side.normalized()
		var d_pole: Vector3 = d_len.cross(d_side).normalized()
		var r_rest := Basis(d_side, d_pole, d_len).orthonormalized()
		var g_rest: Basis = skel.get_bone_global_pose(bi).basis.orthonormalized()
		refs[bi] = r_rest.transposed() * g_rest
	result["_refs"] = refs

	# Calibrate finger curl axes toward palm (down_s at bind T-pose) for all 5 rigs
	var down_s: Vector3 = -up_s
	var r_fingers: Array = []
	var l_fingers: Array = []
	for bi in skel.get_bone_count():
		var bn: String = skel.get_bone_name(bi).to_lower()
		var is_finger: bool = ("index" in bn or "middle" in bn or "ring" in bn or "pinky" in bn) and ("1" in bn or "2" in bn)
		if not is_finger:
			continue
		var children: PackedInt32Array = skel.get_bone_children(bi)
		if children.is_empty():
			continue
		var ci: int = int(children[0])
		var f_dir: Vector3 = skel.get_bone_global_pose(ci).origin - skel.get_bone_global_pose(bi).origin
		if f_dir.length_squared() < 1e-6:
			continue
		var curl_s: Vector3 = f_dir.normalized().cross(down_s)
		if curl_s.length_squared() < 1e-5:
			continue
		var g_b: Basis = skel.get_bone_global_pose(bi).basis.orthonormalized()
		var local_ax: Vector3 = (g_b.inverse() * curl_s.normalized()).normalized()
		var entry := {"idx": bi, "axis": local_ax}
		if "right" in bn or ".r" in bn:
			r_fingers.append(entry)
		elif "left" in bn or ".l" in bn:
			l_fingers.append(entry)
	result["_r_fingers"] = r_fingers
	result["_l_fingers"] = l_fingers
	return result


static func _apply_finger_grip(skel: Skeleton3D, bones: Dictionary, r_curl: float, l_curl: float) -> void:
	for entry in (bones.get("_r_fingers", []) as Array):
		var idx: int = int(entry["idx"])
		var ax: Vector3 = entry["axis"] as Vector3
		var rest_q: Quaternion = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(idx, rest_q * Quaternion(ax, r_curl))
	for entry in (bones.get("_l_fingers", []) as Array):
		var idx: int = int(entry["idx"])
		var ax: Vector3 = entry["axis"] as Vector3
		var rest_q: Quaternion = skel.get_bone_rest(idx).basis.get_rotation_quaternion()
		skel.set_bone_pose_rotation(idx, rest_q * Quaternion(ax, l_curl))


static func aim_bone_world(skel: Skeleton3D, bone_idx: int, child_idx: int, desired_world_dir: Vector3, do_sync: bool = false, blend: float = 1.0, desired_pole_world: Vector3 = Vector3.ZERO, refs: Dictionary = {}) -> void:
	if skel == null or bone_idx < 0 or child_idx < 0:
		return
	if desired_world_dir.length_squared() < 1e-6:
		return

	if do_sync:
		skel.force_update_all_bone_transforms()
	var skel_inv_basis: Basis = skel.global_transform.basis.orthonormalized().inverse()
	var target_dir: Vector3 = (skel_inv_basis * desired_world_dir).normalized()

	var new_g_basis: Basis
	if desired_pole_world.length_squared() > 1e-5 and refs.has(bone_idx):
		var d_pole_in: Vector3 = (skel_inv_basis * desired_pole_world).normalized()
		var d_side: Vector3 = d_pole_in.cross(target_dir)
		if d_side.length_squared() < 1e-5:
			d_side = Vector3.UP.cross(target_dir)
			if d_side.length_squared() < 1e-5:
				d_side = Vector3.RIGHT.cross(target_dir)
		d_side = d_side.normalized()
		var d_pole: Vector3 = target_dir.cross(d_side).normalized()
		var r_targ := Basis(d_side, d_pole, target_dir).orthonormalized()
		new_g_basis = (r_targ * (refs[bone_idx] as Basis)).orthonormalized()
	else:
		var p_from: Vector3 = skel.get_bone_global_pose(bone_idx).origin
		var p_to: Vector3 = skel.get_bone_global_pose(child_idx).origin
		var cur_vec: Vector3 = p_to - p_from
		if cur_vec.length_squared() < 1e-6:
			return
		var cur_dir: Vector3 = cur_vec.normalized()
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
		new_g_basis = (Basis(delta_q) * cur_g_basis).orthonormalized()

	var parent_idx: int = skel.get_bone_parent(bone_idx)
	var local_basis: Basis
	if parent_idx != -1:
		var parent_g_basis: Basis = skel.get_bone_global_pose(parent_idx).basis.orthonormalized()
		local_basis = parent_g_basis.inverse() * new_g_basis
	else:
		local_basis = new_g_basis

	var target_q: Quaternion = local_basis.orthonormalized().get_rotation_quaternion()
	if blend < 0.999:
		var cur_q: Quaternion = skel.get_bone_pose_rotation(bone_idx).normalized()
		target_q = cur_q.slerp(target_q, clampf(blend, 0.05, 1.0))
	skel.set_bone_pose_rotation(bone_idx, target_q)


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

	var refs: Dictionary = bones.get("_refs", {})
	var p_r_arm: Vector3 = (fwd * 0.72 + char_right * 0.65).normalized()
	var p_l_arm: Vector3 = (fwd * 0.72 + char_left * 0.65).normalized()
	var p_r_fore: Vector3 = (char_left * 0.85 + Vector3.UP * 0.45 + fwd * 0.25).normalized()
	var p_l_fore: Vector3 = (char_right * 0.85 + Vector3.UP * 0.45 + fwd * 0.25).normalized()

	# Batched bone transforms: sync only between dependent tiers (3 syncs total instead of 12+!)
	var spine: int = int(bones.get("spine", -1))
	var spine2: int = int(bones.get("spine2", -1))
	var head: int = int(bones.get("head", -1))
	if spine >= 0 and spine2 >= 0:
		var spine_dir: Vector3 = (Vector3.UP + char_left * (shift * 0.042) + fwd * (0.02 + breath * 0.026)).normalized()
		aim_bone_world(skel, spine, spine2, spine_dir, false, 1.0, fwd, refs)
	if head >= 0:
		var rest_h: Quaternion = skel.get_bone_rest(head).basis.get_rotation_quaternion()
		var gaze_q := Quaternion(Vector3.UP, shift * 0.09 + inspect * 0.04) * Quaternion(Vector3.RIGHT, -0.04 + breath * 0.025)
		skel.set_bone_pose_rotation(head, rest_h * gaze_q)

	var l_thigh: int = int(bones.get("l_thigh", -1))
	var l_shin: int = int(bones.get("l_shin", -1))
	var l_foot: int = int(bones.get("l_foot", -1))
	var r_thigh: int = int(bones.get("r_thigh", -1))
	var r_shin: int = int(bones.get("r_shin", -1))
	var r_foot: int = int(bones.get("r_foot", -1))

	if l_thigh >= 0 and l_shin >= 0:
		aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + char_left * (0.10 + shift * 0.02) + fwd * 0.09).normalized(), false, 1.0, fwd, refs)
	if r_thigh >= 0 and r_shin >= 0:
		aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + char_right * (0.10 - shift * 0.02) - fwd * 0.09).normalized(), false, 1.0, fwd, refs)

	skel.force_update_all_bone_transforms()

	if l_shin >= 0 and l_foot >= 0:
		aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN + char_left * 0.04 - fwd * 0.04).normalized(), false, 1.0, fwd, refs)
	if r_shin >= 0 and r_foot >= 0:
		aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN + char_right * 0.04 - fwd * 0.04).normalized(), false, 1.0, fwd, refs)

	var r_arm: int = int(bones.get("r_arm", -1))
	var r_fore: int = int(bones.get("r_fore", -1))
	var r_hand: int = int(bones.get("r_hand", -1))
	var l_arm: int = int(bones.get("l_arm", -1))
	var l_fore: int = int(bones.get("l_fore", -1))
	var l_hand: int = int(bones.get("l_hand", -1))

	var spec: Dictionary = ArmoryDB.get_weapon(weapon_id)
	var fore_dist: float = float(spec.get("fore_dist", 0.25))
	var is_jharu: bool = weapon_id == "jharu"
	var is_katana: bool = weapon_id.begins_with("katana")
	var is_knife: bool = weapon_id == "knife"
	var is_fists: bool = weapon_id == "fists"
	var is_pistol: bool = fore_dist < 0.05 and not is_jharu and not is_knife and not is_fists and not is_katana

	var gun_dir: Vector3
	if is_fists:
		gun_dir = (fwd * 0.8 + Vector3.UP * 0.4).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.68 + char_right * 0.25 + fwd * 0.32).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.62 + char_left * 0.26 + fwd * 0.36).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.55 + Vector3.UP * (0.72 + sway * 1.4) + char_left * 0.22).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.62 + Vector3.UP * (0.68 - sway * 1.2) + char_right * 0.20).normalized(), false, 1.0, p_l_fore, refs)
	elif is_katana:
		gun_dir = (fwd * (0.48 + inspect * 0.06) + Vector3.UP * (0.74 + sway * 1.0) + char_right * 0.42).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.72 + char_right * 0.34 + fwd * 0.24).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.78 + char_left * (0.36 - shift * 0.03) + fwd * 0.14).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.52 + Vector3.UP * (0.70 + sway * 1.4) + char_left * 0.10).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.35 + fwd * 0.42 + char_right * 0.18).normalized(), false, 1.0, fwd, refs)
	elif is_knife:
		gun_dir = (fwd * 0.65 + Vector3.UP * (0.62 + sway * 1.2) + char_right * 0.34).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.72 + char_right * 0.30 + fwd * 0.28).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * (0.32 - shift * 0.03) + fwd * 0.20).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.60 + Vector3.UP * (0.68 + sway * 1.4) + char_left * 0.14).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.52 + Vector3.UP * 0.58 + char_right * 0.24).normalized(), false, 1.0, p_l_fore, refs)
	elif is_jharu:
		gun_dir = (Vector3.UP * (0.85 + sway * 0.8) + char_right * (0.42 + inspect * 0.05) + fwd * (0.22 + breath * 0.04)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.76 + char_right * (0.30 + shift * 0.03) + fwd * (0.24 + breath * 0.04)).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * (0.44 - shift * 0.03) - fwd * 0.08).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.56 + Vector3.UP * (0.68 + sway * 1.4) + char_right * (0.10 + inspect * 0.04)).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.46 - char_left * 0.76 + fwd * (0.28 + breath * 0.03)).normalized(), false, 1.0, fwd, refs)
	elif is_pistol:
		gun_dir = (fwd * 0.80 + char_left * (0.14 + inspect * 0.06) + Vector3.UP * (0.34 + sway * 1.3)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.65 + fwd * 0.36 + char_right * 0.18).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.84 + char_left * (0.22 - shift * 0.03) - fwd * 0.06).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.72 + Vector3.UP * (0.45 + sway * 1.4) + char_left * (0.12 + inspect * 0.04)).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.65 - char_left * 0.24 + fwd * (0.32 + breath * 0.04)).normalized(), false, 1.0, fwd, refs)
	else:
		gun_dir = (fwd * (0.56 + inspect * 0.05) + char_left * (0.76 - inspect * 0.04) + Vector3.UP * (0.21 + sway * 1.3)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * 0.82 + char_right * (0.18 + shift * 0.03) + fwd * 0.15).normalized(), false, 1.0, p_r_arm, refs)
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.78 + char_left * 0.42 + Vector3.UP * (0.19 + sway * 1.5)).normalized(), true, 1.0, p_r_fore, refs)

	# Snap GunSocket right into RightHand PALM center (+2.2cm forward, +0.6cm up from wrist) and aim +Z along gun_dir
	var grip_world: Vector3 = rig_node.global_position + Vector3(0.0, 1.15, 0.0) + fwd * 0.25
	if gun_socket != null and is_instance_valid(gun_socket):
		skel.force_update_all_bone_transforms()
		if r_hand >= 0:
			grip_world = skel.to_global(skel.get_bone_global_pose(r_hand).origin) + gun_dir * 0.022 + Vector3(0.0, 0.006, 0.0)
		gun_socket.global_position = grip_world
		var up_v: Vector3 = Vector3.FORWARD if absf(gun_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		gun_socket.look_at(gun_socket.global_position - gun_dir, up_v)

	# Solve Left Arm directly onto the gun's barrel/foregrip & wrap fingers tight!
	if not is_pistol and not is_jharu and not is_knife and not is_fists and not is_katana and l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
		var foregrip_world: Vector3 = grip_world + gun_dir * (fore_dist * 0.86) + Vector3(0.0, -0.022, 0.0)
		var l_shoulder_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_arm).origin)
		var elbow_target_w: Vector3 = l_shoulder_w.lerp(foregrip_world, 0.48) + Vector3(0.0, -0.22, 0.0) + char_left * 0.14
		aim_bone_world(skel, l_arm, l_fore, (elbow_target_w - l_shoulder_w).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		var l_elbow_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_fore).origin)
		aim_bone_world(skel, l_fore, l_hand, (foregrip_world - l_elbow_w).normalized(), false, 1.0, p_l_fore, refs)
	_apply_finger_grip(skel, bones, 0.78 if not is_fists else 0.92, 0.68 if (not is_pistol and not is_jharu and not is_knife and not is_katana) else (0.92 if is_fists else 0.22))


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
	has_parachute: bool,
	crouch_blend: float = 0.0,
	reload_t: float = 0.0,
	is_swimming: bool = false,
	is_driving: bool = false,
	move_local: Vector2 = Vector2.ZERO,
	is_scoped: bool = false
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

	var refs: Dictionary = bones.get("_refs", {})
	var p_r_arm: Vector3 = (fwd * 0.72 + char_right * 0.65).normalized()
	var p_l_arm: Vector3 = (fwd * 0.72 + char_left * 0.65).normalized()
	var p_r_fore: Vector3 = (char_left * 0.85 + Vector3.UP * 0.45 + fwd * 0.25).normalized()
	var p_l_fore: Vector3 = (char_right * 0.85 + Vector3.UP * 0.45 + fwd * 0.25).normalized()

	if is_skydiving:
		if spine >= 0 and spine2 >= 0:
			var lean: Vector3 = (Vector3.UP * (0.94 if has_parachute else 0.55) + fwd * (0.12 if has_parachute else 0.82)).normalized()
			aim_bone_world(skel, spine, spine2, lean, false, 1.0, fwd if has_parachute else Vector3.DOWN, refs)
		if has_parachute:
			# Hanging under canopy holding parachute risers overhead
			if l_thigh >= 0 and l_shin >= 0:
				aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + fwd * 0.25 + char_left * 0.10).normalized(), false, 1.0, fwd, refs)
				if l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN - fwd * 0.22).normalized(), false, 1.0, fwd, refs)
			if r_thigh >= 0 and r_shin >= 0:
				aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + fwd * 0.14 + char_right * 0.10).normalized(), false, 1.0, fwd, refs)
				if r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN - fwd * 0.30).normalized(), false, 1.0, fwd, refs)
			if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
				aim_bone_world(skel, r_arm, r_fore, (Vector3.UP * 0.65 + char_right * 0.68 + fwd * 0.22).normalized(), false, 1.0, fwd, refs)
				aim_bone_world(skel, r_fore, r_hand, (Vector3.UP * 0.92 - char_right * 0.25 + fwd * 0.18).normalized(), false, 1.0, fwd, refs)
			if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
				aim_bone_world(skel, l_arm, l_fore, (Vector3.UP * 0.65 + char_left * 0.68 + fwd * 0.22).normalized(), false, 1.0, fwd, refs)
				aim_bone_world(skel, l_fore, l_hand, (Vector3.UP * 0.92 - char_left * 0.25 + fwd * 0.18).normalized(), false, 1.0, fwd, refs)
		else:
			# Freefall spread-eagle pose
			var flt: float = sin(phase_time * 9.0) * 0.08
			if l_thigh >= 0 and l_shin >= 0:
				aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN * 0.72 - fwd * 0.60 + char_left * 0.26).normalized(), false, 1.0, Vector3.DOWN, refs)
				if l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.UP * 0.30 - fwd * 0.88).normalized(), false, 1.0, Vector3.DOWN, refs)
			if r_thigh >= 0 and r_shin >= 0:
				aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN * 0.72 - fwd * 0.60 + char_right * 0.26).normalized(), false, 1.0, Vector3.DOWN, refs)
				if r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.UP * 0.30 - fwd * 0.88).normalized(), false, 1.0, Vector3.DOWN, refs)
			if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
				aim_bone_world(skel, r_arm, r_fore, (char_right * 0.88 + Vector3.UP * (0.28 + flt) - fwd * 0.25).normalized(), false, 1.0, Vector3.DOWN, refs)
				aim_bone_world(skel, r_fore, r_hand, (char_right * 0.55 + fwd * 0.65 + Vector3.UP * 0.40).normalized(), false, 1.0, Vector3.DOWN, refs)
			if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
				aim_bone_world(skel, l_arm, l_fore, (char_left * 0.88 + Vector3.UP * (0.28 - flt) - fwd * 0.25).normalized(), false, 1.0, Vector3.DOWN, refs)
				aim_bone_world(skel, l_fore, l_hand, (char_left * 0.55 + fwd * 0.65 + Vector3.UP * 0.40).normalized(), false, 1.0, Vector3.DOWN, refs)
		return

	if is_swimming:
		var sw_spd: float = 4.2 + clampf(move_speed / 3.8, 0.0, 1.0) * 3.8
		var stroke: float = sin(phase_time * sw_spd)
		var stroke_c: float = cos(phase_time * sw_spd)
		rig_node.position.y = sin(phase_time * 3.2) * 0.05
		if spine >= 0 and spine2 >= 0:
			aim_bone_world(skel, spine, spine2, (fwd * 0.88 + Vector3.UP * 0.42 + char_left * (stroke * 0.14)).normalized(), false, 0.45, Vector3.DOWN, refs)
		if head >= 0:
			var rest_h_sw: Quaternion = skel.get_bone_rest(head).basis.get_rotation_quaternion()
			skel.set_bone_pose_rotation(head, rest_h_sw * Quaternion(Vector3.RIGHT, -0.52))
		# Prone kicking legs behind body
		if l_thigh >= 0 and l_shin >= 0:
			aim_bone_world(skel, l_thigh, l_shin, (-fwd * 0.90 + Vector3.UP * (stroke * 0.22 - 0.18)).normalized(), false, 0.45, Vector3.DOWN, refs)
		if r_thigh >= 0 and r_shin >= 0:
			aim_bone_world(skel, r_thigh, r_shin, (-fwd * 0.90 + Vector3.UP * (-stroke * 0.22 - 0.18)).normalized(), false, 0.45, Vector3.DOWN, refs)
		skel.force_update_all_bone_transforms()
		if l_shin >= 0 and l_foot >= 0:
			aim_bone_world(skel, l_shin, l_foot, (-fwd * 0.86 + Vector3.UP * (stroke * 0.35 - 0.22)).normalized(), false, 0.45, Vector3.DOWN, refs)
		if r_shin >= 0 and r_foot >= 0:
			aim_bone_world(skel, r_shin, r_foot, (-fwd * 0.86 + Vector3.UP * (-stroke * 0.35 - 0.22)).normalized(), false, 0.45, Vector3.DOWN, refs)
		# Alternating crawl/breaststroke arm pulls
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (fwd * (0.45 + stroke * 0.48) + char_right * (0.65 - stroke_c * 0.20) + Vector3.DOWN * (0.28 - stroke_c * 0.25)).normalized(), false, 0.5, Vector3.DOWN, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (fwd * (0.45 - stroke * 0.48) + char_left * (0.65 + stroke_c * 0.20) + Vector3.DOWN * (0.28 + stroke_c * 0.25)).normalized(), false, 0.5, Vector3.DOWN, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.72 + Vector3.DOWN * (0.22 + stroke * 0.30)).normalized(), false, 0.5, Vector3.DOWN, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.72 + Vector3.DOWN * (0.22 - stroke * 0.30)).normalized(), false, 0.5, Vector3.DOWN, refs)
		return

	if is_driving:
		# Seated Rider Pose for Bike / CNG (hips lowered on saddle, knees forward, hands on handlebars)
		rig_node.position.y = -0.44
		if spine >= 0 and spine2 >= 0:
			aim_bone_world(skel, spine, spine2, (Vector3.UP * 0.88 + fwd * 0.36).normalized(), false, 0.5, fwd, refs)
		if head >= 0:
			var rest_hd: Quaternion = skel.get_bone_rest(head).basis.get_rotation_quaternion()
			skel.set_bone_pose_rotation(head, rest_hd * Quaternion(Vector3.RIGHT, -0.18))
		if l_thigh >= 0 and l_shin >= 0:
			aim_bone_world(skel, l_thigh, l_shin, (fwd * 0.84 + Vector3.DOWN * 0.36 + char_left * 0.32).normalized(), false, 0.5, Vector3.UP, refs)
		if r_thigh >= 0 and r_shin >= 0:
			aim_bone_world(skel, r_thigh, r_shin, (fwd * 0.84 + Vector3.DOWN * 0.36 + char_right * 0.32).normalized(), false, 0.5, Vector3.UP, refs)
		skel.force_update_all_bone_transforms()
		if l_shin >= 0 and l_foot >= 0:
			aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN * 0.92 - fwd * 0.28).normalized(), false, 0.5, fwd, refs)
		if r_shin >= 0 and r_foot >= 0:
			aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN * 0.92 - fwd * 0.28).normalized(), false, 0.5, fwd, refs)
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (fwd * 0.58 + Vector3.DOWN * 0.42 + char_right * 0.34).normalized(), false, 0.5, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (fwd * 0.58 + Vector3.DOWN * 0.42 + char_left * 0.34).normalized(), false, 0.5, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.88 + Vector3.UP * 0.14 - char_right * 0.12).normalized(), false, 0.5, Vector3.DOWN, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.88 + Vector3.UP * 0.14 - char_left * 0.12).normalized(), false, 0.5, Vector3.DOWN, refs)
		return

	# Grounded / Jumping / Crouching Combat Animation (Directional Stride + Sprint Lean + ADS Brace + Slerp Blending)
	var cb: float = clampf(crouch_blend, 0.0, 1.0)
	var run_blend: float = clampf(move_speed / 4.8, 0.0, 1.0)
	var fwd_sign: float = -1.0 if move_local.y < -0.15 else 1.0
	var strafe_x: float = clampf(move_local.x, -1.0, 1.0)
	var stride_freq: float = lerpf(9.4, 6.4, cb)
	var stride: float = sin(phase_time * stride_freq) * run_blend * lerpf(1.0, 0.56, cb) * fwd_sign
	var bounce: float = absf(sin(phase_time * stride_freq)) * 0.052 * run_blend * (1.0 - cb * 0.5)
	var breath: float = sin(phase_time * 2.3) * 0.024 * (1.0 - run_blend)
	rig_node.position.y = lerpf(0.0, -0.34, cb) + bounce

	var is_sprint_melee: bool = bool(ArmoryDB.get_weapon(weapon_id).get("melee", false)) and run_blend > 0.65
	if spine >= 0 and spine2 >= 0:
		var lean_f: float = (0.04 if is_scoped else 0.06) + (0.28 if is_sprint_melee else 0.18) * run_blend * fwd_sign + 0.28 * cb + breath * 0.6
		var side_lean: float = stride * 0.10 - strafe_x * 0.12 * run_blend
		aim_bone_world(skel, spine, spine2, (Vector3.UP + fwd * lean_f + char_left * side_lean).normalized(), false, 0.58, fwd, refs)
	if head >= 0:
		var rest_h: Quaternion = skel.get_bone_rest(head).basis.get_rotation_quaternion()
		var cur_hq: Quaternion = skel.get_bone_pose_rotation(head).normalized()
		var targ_hq: Quaternion = rest_h * Quaternion(Vector3.RIGHT, clampf(-aim_pitch * 0.58, -0.50, 0.50))
		skel.set_bone_pose_rotation(head, cur_hq.slerp(targ_hq, 0.6))

	if not is_grounded:
		if l_thigh >= 0 and l_shin >= 0:
			aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN * 0.55 + fwd * 0.72 + char_left * 0.10).normalized(), false, 0.45, fwd, refs)
		if r_thigh >= 0 and r_shin >= 0:
			aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN * 0.75 + fwd * 0.45 + char_right * 0.10).normalized(), false, 0.45, fwd, refs)
	else:
		var crouch_fwd: float = 0.86 * cb
		var lat_step: float = stride * absf(strafe_x) * 0.42
		var l_fwd_amt: float = lerpf(0.06, crouch_fwd + 0.12, cb) + stride * 0.80
		var r_fwd_amt: float = lerpf(-0.04, crouch_fwd - 0.18, cb) - stride * 0.80
		if l_thigh >= 0 and l_shin >= 0:
			aim_bone_world(skel, l_thigh, l_shin, (Vector3.DOWN + fwd * l_fwd_amt + char_left * (0.09 + 0.08 * cb + lat_step)).normalized(), false, 0.58, fwd, refs)
		if r_thigh >= 0 and r_shin >= 0:
			aim_bone_world(skel, r_thigh, r_shin, (Vector3.DOWN + fwd * r_fwd_amt + char_right * (0.09 + 0.08 * cb + lat_step)).normalized(), false, 0.58, fwd, refs)

	skel.force_update_all_bone_transforms()

	if not is_grounded:
		if l_shin >= 0 and l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN * 0.85 - fwd * 0.42).normalized(), false, 0.45, fwd, refs)
		if r_shin >= 0 and r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN * 0.75 - fwd * 0.52).normalized(), false, 0.45, fwd, refs)
	else:
		# Athletic sprint knee tuck + crouched deep knee bend
		var base_bend: float = lerpf(-0.10, -0.92, cb)
		var l_knee_back: float = base_bend - maxf(0.0, -stride) * 0.84 - maxf(0.0, stride) * 0.18
		var r_knee_back: float = base_bend - maxf(0.0, stride) * 0.84 - maxf(0.0, -stride) * 0.18
		if l_shin >= 0 and l_foot >= 0: aim_bone_world(skel, l_shin, l_foot, (Vector3.DOWN + fwd * l_knee_back + char_left * 0.03).normalized(), false, 0.55, fwd, refs)
		if r_shin >= 0 and r_foot >= 0: aim_bone_world(skel, r_shin, r_foot, (Vector3.DOWN + fwd * r_knee_back + char_right * 0.03).normalized(), false, 0.55, fwd, refs)

	var spec: Dictionary = ArmoryDB.get_weapon(weapon_id)
	var fore_dist: float = float(spec.get("fore_dist", 0.25))
	var is_jharu: bool = weapon_id == "jharu"
	var is_katana: bool = weapon_id.begins_with("katana")
	var is_knife: bool = weapon_id == "knife"
	var is_fists: bool = weapon_id == "fists"
	var is_pistol: bool = fore_dist < 0.05 and not is_jharu and not is_knife and not is_fists and not is_katana
	var kick: float = fire_pulse * 0.16

	var gun_dir: Vector3
	if is_fists:
		var punch: float = sin(fire_pulse * PI) * 1.25
		gun_dir = (fwd * (0.85 + punch * 0.35) + Vector3.UP * 0.25).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * (0.55 - punch * 0.55) + char_right * 0.20 + fwd * (0.35 + punch * 0.90)).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.58 + char_left * 0.24 + fwd * (0.38 - stride * 0.25)).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * (0.62 + punch * 0.70) + Vector3.UP * (0.65 - punch * 0.45) + char_left * 0.16).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.64 + Vector3.UP * 0.62 + char_right * 0.18).normalized(), false, 1.0, p_l_fore, refs)
	elif is_knife or is_katana:
		var slash: float = sin(fire_pulse * PI)
		var sweep: float = (fire_pulse - 0.5) * 2.0 if fire_pulse > 0.01 else 0.0
		gun_dir = (fwd * (0.60 + slash * 0.75) + Vector3.UP * (0.65 - (1.0 - fire_pulse) * 0.85 * float(fire_pulse > 0.01)) + char_right * (0.42 - (1.0 - fire_pulse) * 1.15 * float(fire_pulse > 0.01))).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * (0.50 - slash * 0.35) + char_right * (0.32 - (1.0 - fire_pulse) * 0.75 * float(fire_pulse > 0.01)) + fwd * (0.45 + slash * 0.75)).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.72 + char_left * 0.30 + fwd * (0.18 - stride * 0.35)).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * (0.72 + slash * 0.55) + Vector3.UP * (0.55 - sweep * 0.25) + char_left * (0.18 + slash * 0.45)).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (fwd * 0.48 + Vector3.UP * 0.50 + char_right * 0.22).normalized(), false, 1.0, p_l_fore, refs)
	elif is_jharu:
		var swing: float = sin(fire_pulse * PI) * 1.38
		gun_dir = (Vector3.UP * (0.78 - swing * 1.05) + fwd * (0.42 + swing * 0.85) + char_right * (0.28 - swing * 0.35)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * (0.62 - swing * 0.45) + char_right * 0.24 + fwd * (0.38 + swing * 0.72)).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.74 + char_left * 0.28 - fwd * (stride * 0.45)).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * (0.58 + swing * 0.55) + Vector3.UP * (0.65 - swing * 0.90) + char_right * 0.08).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.42 + char_left * 0.16 + fwd * (0.35 - stride * 0.35)).normalized(), false, 1.0, fwd, refs)
	elif is_pistol:
		gun_dir = (fwd * 0.92 + Vector3.UP * (clampf(aim_pitch, -0.45, 0.45) + kick + bounce)).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (fwd * 0.78 + Vector3.DOWN * 0.22 + char_right * 0.15).normalized(), false, 1.0, p_r_arm, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_arm, l_fore, (Vector3.DOWN * 0.80 + char_left * 0.24 - fwd * (stride * 0.45)).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.90 + Vector3.UP * (0.18 + aim_pitch * 0.6 + kick)).normalized(), false, 1.0, p_r_fore, refs)
		if l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
			aim_bone_world(skel, l_fore, l_hand, (Vector3.DOWN * 0.45 + fwd * (0.32 - stride * 0.3)).normalized(), false, 1.0, fwd, refs)
	else:
		var rel_dip: float = sin(clampf(reload_t / 1.45, 0.0, 1.0) * PI) if reload_t > 0.0 else 0.0
		var aim_y: float = clampf(aim_pitch * 0.84, -0.52, 0.52) + kick * 0.45 + bounce * 0.35 + breath * 0.6 - rel_dip * 0.32
		var across: float = 0.10 if (is_scoped or fire_pulse > 0.05) else (0.18 if (run_blend < 0.35 and rel_dip <= 0.01) else (0.38 + rel_dip * 0.25))
		var sh_lift: float = 0.30 if is_scoped else 0.22
		gun_dir = (fwd * 0.94 + char_left * across + Vector3.UP * aim_y).normalized()
		if r_arm >= 0 and r_fore >= 0 and r_hand >= 0:
			aim_bone_world(skel, r_arm, r_fore, (Vector3.DOWN * (0.48 if is_scoped else 0.62) + fwd * 0.64 + char_right * 0.16).normalized(), false, 1.0, p_r_arm, refs)
			aim_bone_world(skel, r_fore, r_hand, (fwd * 0.86 + char_left * (across + rel_dip * 0.22) + Vector3.UP * (sh_lift + aim_y)).normalized(), true, 1.0, p_r_fore, refs)

	var grip_world: Vector3 = rig_node.global_position + Vector3(0.0, 1.15, 0.0) + fwd * 0.25
	if gun_socket != null and is_instance_valid(gun_socket):
		skel.force_update_all_bone_transforms()
		if r_hand >= 0:
			grip_world = skel.to_global(skel.get_bone_global_pose(r_hand).origin) + gun_dir * 0.022 + Vector3(0.0, 0.006, 0.0)
		gun_socket.global_position = grip_world
		var up_v: Vector3 = Vector3.FORWARD if absf(gun_dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
		gun_socket.look_at(gun_socket.global_position - gun_dir, up_v)

	if not is_pistol and not is_jharu and not is_knife and not is_fists and not is_katana and l_arm >= 0 and l_fore >= 0 and l_hand >= 0:
		var rel_drop: float = sin(clampf(reload_t / 1.45, 0.0, 1.0) * TAU) * 0.24 if reload_t > 0.0 else 0.0
		var foregrip_world: Vector3 = grip_world + gun_dir * (fore_dist * 0.86) + Vector3(0.0, rel_drop - (0.18 if reload_t > 0.0 else 0.022), 0.0)
		var l_shoulder_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_arm).origin)
		var elbow_target_w: Vector3 = l_shoulder_w.lerp(foregrip_world, 0.48) + Vector3(0.0, -0.22, 0.0) + char_left * 0.14
		aim_bone_world(skel, l_arm, l_fore, (elbow_target_w - l_shoulder_w).normalized(), false, 1.0, p_l_arm, refs)
		skel.force_update_all_bone_transforms()
		var l_elbow_w: Vector3 = skel.to_global(skel.get_bone_global_pose(l_fore).origin)
		aim_bone_world(skel, l_fore, l_hand, (foregrip_world - l_elbow_w).normalized(), false, 1.0, p_l_fore, refs)
	_apply_finger_grip(skel, bones, 0.78 if not is_fists else 0.92, 0.68 if (not is_pistol and not is_jharu and not is_knife and not is_katana) else (0.92 if is_fists else 0.22))
