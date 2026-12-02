class_name KeraniganjArena
extends Node3D

const HALF_SIZE := 48.0


static func build_arena(root_scene: Node) -> KeraniganjArena:
	_clear_old_level(root_scene)

	var arena := KeraniganjArena.new()
	arena.name = "KeraniganjArena"
	root_scene.add_child(arena)
	arena._build_ground_and_zones()
	arena._build_roads_and_paths()
	arena._build_pond_and_bridge()
	arena._build_town_buildings()
	arena._build_tea_stall()
	arena._build_village_homes()
	arena._build_vehicles()
	arena._build_village_details()
	arena._build_perimeter()
	return arena


static func _clear_old_level(root_scene: Node) -> void:
	for path in [
		"NavigationRegion3D",
		"Grass",
		"Bushes",
		"Boxes",
		"Foes",
		"Flowers",
		"JumpingPad",
		"JumpingPad2",
		"JumpingPad3",
	]:
		var node: Node = root_scene.get_node_or_null(path)
		if node != null:
			node.queue_free()


func _build_ground_and_zones() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "KeraniganjGround"
	ground_body.collision_layer = 3
	ground_body.collision_mask = 3
	add_child(ground_body)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(106.0, 2.0, 106.0)
	col.shape = box
	col.position = Vector3(0.0, -1.0, 0.0)
	ground_body.add_child(col)

	# Outer riverside bank / sand border
	var sand_mat := _mat(Color(0.76, 0.66, 0.44), 0.92)
	_add_flat_quad(Vector3(0.0, -0.14, 0.0), Vector3(104.0, 0.24, 104.0), sand_mat)

	# Village green lush field (base)
	var grass_mat := _mat(Color(0.24, 0.56, 0.22), 0.90)
	_add_flat_quad(Vector3(0.0, -0.06, 0.0), Vector3(96.0, 0.14, 96.0), grass_mat)

	# Town concrete plaza (North-West quadrant: x < 2, z < 2)
	var plaza_mat := _mat(Color(0.62, 0.61, 0.58), 0.88)
	_add_flat_quad(Vector3(-22.0, 0.01, -22.0), Vector3(42.0, 0.04, 42.0), plaza_mat)


func _build_roads_and_paths() -> void:
	var asphalt := _mat(Color(0.18, 0.19, 0.22), 0.84)
	var stripe := _mat(Color(0.95, 0.80, 0.20), 0.65)
	var mud_path := _mat(Color(0.58, 0.39, 0.24), 0.94)

	# Main North-South Town Road & West Town Road
	_add_flat_quad(Vector3(0.0, 0.03, -2.0), Vector3(7.5, 0.04, 92.0), asphalt)
	_add_flat_quad(Vector3(-22.0, 0.035, 0.0), Vector3(46.0, 0.04, 7.2), asphalt)

	for i in range(-42, 44, 7):
		if abs(i) > 4:
			_add_flat_quad(Vector3(0.0, 0.06, float(i)), Vector3(0.22, 0.02, 3.2), stripe)
	for i in range(-42, -3, 7):
		_add_flat_quad(Vector3(float(i), 0.065, 0.0), Vector3(3.2, 0.02, 0.22), stripe)

	# Rural muddy/brick path heading East into Keraniganj village
	_add_flat_quad(Vector3(24.0, 0.032, 0.0), Vector3(44.0, 0.04, 4.4), mud_path)
	_add_flat_quad(Vector3(28.0, 0.034, 18.0), Vector3(4.0, 0.04, 36.0), mud_path)


func _build_pond_and_bridge() -> void:
	# Rural Village Pond (পুকুর) in South-East village side
	var pond_pos := Vector3(17.0, 0.02, 20.0)
	var bank_mat := _mat(Color(0.50, 0.42, 0.30), 0.92)
	var water_mat := StandardMaterial3D.new()
	water_mat.albedo_color = Color(0.10, 0.48, 0.68, 0.88)
	water_mat.roughness = 0.18
	water_mat.metallic = 0.15

	_add_flat_quad(pond_pos + Vector3(0.0, 0.02, 0.0), Vector3(14.5, 0.05, 11.5), bank_mat)
	_add_flat_quad(pond_pos + Vector3(0.0, 0.055, 0.0), Vector3(12.2, 0.04, 9.2), water_mat)

	# Concrete Paka Ghat steps (পাকা ঘাট) on West edge of pond
	var ghat_mat := _mat(Color(0.68, 0.67, 0.64), 0.85)
	for step in 3:
		_add_solid_box(
			self,
			Vector3(9.6 + float(step) * 0.65, 0.22 - float(step) * 0.06, 20.0),
			Vector3(0.9, 0.16, 4.2),
			ghat_mat
		)

	# Bamboo/Wood Bridge (সাঁকো) across the pond so player & bots can cross!
	var wood_mat := _mat(Color(0.54, 0.34, 0.16), 0.88)
	var bamboo_mat := _mat(Color(0.68, 0.56, 0.26), 0.82)
	_add_solid_box(self, Vector3(17.0, 0.36, 20.0), Vector3(2.8, 0.22, 11.8), wood_mat)
	_add_solid_box(self, Vector3(15.7, 0.92, 20.0), Vector3(0.14, 0.14, 11.8), bamboo_mat)
	_add_solid_box(self, Vector3(18.3, 0.92, 20.0), Vector3(0.14, 0.14, 11.8), bamboo_mat)


func _build_town_buildings() -> void:
	# 2 Bangladeshi Concrete Buildings with balcony & roof parapet
	_add_bd_building(Vector3(-23.0, 0.0, -24.0), 11.0, 9.5, 5.2, Color(0.90, 0.84, 0.72), Color(0.76, 0.28, 0.20))
	_add_bd_building(Vector3(-25.0, 0.0, 15.0), 10.5, 9.0, 4.8, Color(0.80, 0.88, 0.94), Color(0.20, 0.44, 0.68))

	# Brick market wall / cover near central road
	var brick_mat := _mat(Color(0.72, 0.34, 0.24), 0.88)
	_add_solid_box(self, Vector3(-6.2, 0.7, 9.0), Vector3(0.55, 1.4, 4.5), brick_mat)
	_add_solid_box(self, Vector3(6.2, 0.7, -9.0), Vector3(0.55, 1.4, 4.5), brick_mat)
	_add_solid_box(self, Vector3(-11.0, 0.7, 5.2), Vector3(4.2, 1.4, 0.55), brick_mat)

	# Roadside electric poles
	var pole_mat := _mat(Color(0.32, 0.34, 0.38), 0.7)
	for z_pos in [-28.0, -10.0, 12.0, 30.0]:
		_add_solid_box(self, Vector3(-5.2, 3.2, z_pos), Vector3(0.24, 6.4, 0.24), pole_mat)
		_add_flat_quad(Vector3(-4.7, 6.1, z_pos), Vector3(1.2, 0.12, 0.14), pole_mat)


func _add_bd_building(pos: Vector3, w: float, d: float, h: float, wall_col: Color, accent_col: Color) -> void:
	var root := Node3D.new()
	root.position = pos
	add_child(root)

	var wall_m := _mat(wall_col, 0.86)
	var trim_m := _mat(accent_col, 0.74)
	var dark_m := _mat(Color(0.14, 0.18, 0.22), 0.5)
	var t: float = 0.45

	_add_solid_box(root, Vector3(0.0, h * 0.5, -d * 0.5), Vector3(w, h, t), wall_m)
	_add_solid_box(root, Vector3(-w * 0.5, h * 0.5, 0.0), Vector3(t, h, d), wall_m)
	_add_solid_box(root, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(t, h, d), wall_m)
	# Front doorway
	var side_w: float = (w - 3.0) * 0.5
	_add_solid_box(root, Vector3(-(w * 0.5 - side_w * 0.5), h * 0.5, d * 0.5), Vector3(side_w, h, t), wall_m)
	_add_solid_box(root, Vector3((w * 0.5 - side_w * 0.5), h * 0.5, d * 0.5), Vector3(side_w, h, t), wall_m)
	_add_solid_box(root, Vector3(0.0, h - 0.55, d * 0.5), Vector3(3.2, 1.1, t), wall_m)

	# Roof + parapet rim + water tank
	_add_solid_box(root, Vector3(0.0, h + 0.18, 0.0), Vector3(w + 0.8, 0.36, d + 0.8), trim_m)
	_add_solid_box(root, Vector3(0.0, h + 0.65, -d * 0.5), Vector3(w, 0.65, 0.25), wall_m)
	_add_solid_box(root, Vector3(0.0, h + 0.65, d * 0.5), Vector3(w, 0.65, 0.25), wall_m)
	_add_solid_box(root, Vector3(w * 0.25, h + 1.15, -d * 0.2), Vector3(1.4, 1.5, 1.4), dark_m)


func _build_tea_stall() -> void:
	# Roadside Bangladeshi Tea Stall (চায়ের দোকান)
	var stall := Node3D.new()
	stall.position = Vector3(-9.8, 0.0, -9.8)
	add_child(stall)

	var teal := _mat(Color(0.14, 0.55, 0.62), 0.78)
	var tin_red := _mat(Color(0.76, 0.20, 0.16), 0.55)
	var wood := _mat(Color(0.52, 0.32, 0.15), 0.85)
	var sign_col := _mat(Color(0.98, 0.82, 0.18), 0.45)

	_add_solid_box(stall, Vector3(0.0, 1.4, -2.0), Vector3(5.6, 2.8, 0.3), teal)
	_add_solid_box(stall, Vector3(-2.7, 1.4, 0.0), Vector3(0.3, 2.8, 4.0), teal)
	_add_solid_box(stall, Vector3(2.7, 1.4, 0.0), Vector3(0.3, 2.8, 4.0), teal)
	# Counter & benches
	_add_solid_box(stall, Vector3(0.0, 0.55, 1.3), Vector3(4.8, 1.1, 0.8), wood)
	_add_solid_box(stall, Vector3(0.0, 0.35, 3.0), Vector3(4.2, 0.22, 0.7), wood)
	# Sloped corrugated tin roof + signboard
	_add_solid_box(stall, Vector3(0.0, 3.05, 0.2), Vector3(6.4, 0.24, 5.0), tin_red)
	_add_solid_box(stall, Vector3(0.0, 2.65, 2.15), Vector3(4.2, 0.68, 0.14), sign_col)


func _build_village_homes() -> void:
	# 2 Bangladeshi Tin-Shed Village Homes (গ্রামীণ টিনের ঘর)
	_add_tin_house(Vector3(24.0, 0.0, -18.0), 8.5, 6.2, Color(0.74, 0.78, 0.84), Color(0.22, 0.46, 0.74))
	_add_tin_house(Vector3(34.0, 0.0, 10.0), 7.8, 5.8, Color(0.76, 0.72, 0.62), Color(0.74, 0.24, 0.18))


func _add_tin_house(pos: Vector3, w: float, d: float, wall_col: Color, roof_col: Color) -> void:
	var home := Node3D.new()
	home.position = pos
	add_child(home)

	var wall_m := _mat(wall_col, 0.68)
	var roof_m := _mat(roof_col, 0.45)
	var plinth_m := _mat(Color(0.56, 0.40, 0.25), 0.92)
	var h: float = 3.2

	# Raised mud/cement plinth
	_add_solid_box(home, Vector3(0.0, 0.18, 0.0), Vector3(w + 1.4, 0.36, d + 1.6), plinth_m)
	_add_solid_box(home, Vector3(0.0, h * 0.5 + 0.3, -d * 0.5), Vector3(w, h, 0.3), wall_m)
	_add_solid_box(home, Vector3(-w * 0.5, h * 0.5 + 0.3, 0.0), Vector3(0.3, h, d), wall_m)
	_add_solid_box(home, Vector3(w * 0.5, h * 0.5 + 0.3, 0.0), Vector3(0.3, h, d), wall_m)

	var side_w: float = (w - 2.6) * 0.5
	_add_solid_box(home, Vector3(-(w * 0.5 - side_w * 0.5), h * 0.5 + 0.3, d * 0.5), Vector3(side_w, h, 0.3), wall_m)
	_add_solid_box(home, Vector3((w * 0.5 - side_w * 0.5), h * 0.5 + 0.3, d * 0.5), Vector3(side_w, h, 0.3), wall_m)
	# Sloped tin roof (2 pitched panels)
	var pitch_l := _make_box_node(Vector3(w + 1.2, 0.2, d * 0.62), roof_m)
	pitch_l.position = Vector3(0.0, h + 0.72, -d * 0.24)
	pitch_l.rotation.x = -0.32
	home.add_child(pitch_l)

	var pitch_r := _make_box_node(Vector3(w + 1.2, 0.2, d * 0.62), roof_m)
	pitch_r.position = Vector3(0.0, h + 0.72, d * 0.24)
	pitch_r.rotation.x = 0.32
	home.add_child(pitch_r)


func _build_vehicles() -> void:
	# 2 Green Bangladeshi CNG Auto-Rickshaws
	_add_cng(Vector3(-4.2, 0.0, -16.0), 0.15)
	_add_cng(Vector3(4.6, 0.0, 12.0), PI - 0.2)

	# 1 Red-Gold Bangladeshi Rickshaw near tea stall
	_add_rickshaw(Vector3(-7.2, 0.0, -4.8), -0.6)

	# Pickup truck & Sports Car
	_spawn_glb_prop("res://assets/models/env/car_pickup.glb", Vector3(-16.0, 0.0, -3.5), 4.5, 1.55, true)
	_spawn_glb_prop("res://assets/models/env/car_sports.glb", Vector3(4.6, 0.0, -24.0), 4.1, 0.05, true)


func _add_cng(pos: Vector3, rot_y: float) -> void:
	var cng := StaticBody3D.new()
	cng.collision_layer = 3
	cng.collision_mask = 3
	cng.position = pos
	cng.rotation.y = rot_y
	add_child(cng)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.35, 1.65, 2.55)
	col.shape = box
	col.position = Vector3(0.0, 0.85, 0.0)
	cng.add_child(col)

	var green := _mat(Color(0.08, 0.56, 0.24), 0.45)
	var black := _mat(Color(0.10, 0.10, 0.12), 0.75)
	var glass := _mat(Color(0.68, 0.88, 0.98), 0.20)

	var body := _make_box_node(Vector3(1.28, 0.72, 2.45), green)
	body.position = Vector3(0.0, 0.56, 0.0)
	cng.add_child(body)

	var hood := _make_box_node(Vector3(1.24, 0.74, 1.65), black)
	hood.position = Vector3(0.0, 1.28, -0.25)
	cng.add_child(hood)

	var wind := _make_box_node(Vector3(1.06, 0.46, 0.1), glass)
	wind.position = Vector3(0.0, 1.18, 0.62)
	cng.add_child(wind)


func _add_rickshaw(pos: Vector3, rot_y: float) -> void:
	var r := StaticBody3D.new()
	r.collision_layer = 3
	r.collision_mask = 3
	r.position = pos
	r.rotation.y = rot_y
	add_child(r)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(1.2, 1.45, 2.3)
	col.shape = box
	col.position = Vector3(0.0, 0.75, 0.0)
	r.add_child(col)

	var red := _mat(Color(0.84, 0.16, 0.16), 0.5)
	var gold := _mat(Color(0.96, 0.76, 0.18), 0.4)
	var seat := _make_box_node(Vector3(1.12, 0.55, 1.0), gold)
	seat.position = Vector3(0.0, 0.55, -0.45)
	r.add_child(seat)
	var canopy := _make_box_node(Vector3(1.18, 0.85, 0.95), red)
	canopy.position = Vector3(0.0, 1.20, -0.55)
	r.add_child(canopy)


func _build_village_details() -> void:
	# Golden Haystacks (খড়ের গাদা)
	var straw := _mat(Color(0.82, 0.68, 0.28), 0.95)
	for h_pos in [Vector3(24.0, 0.0, 8.0), Vector3(32.0, 0.0, 24.0)]:
		var cyl := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.65
		cm.bottom_radius = 1.65
		cm.height = 2.2
		cyl.mesh = cm
		cyl.position = h_pos + Vector3(0.0, 1.1, 0.0)
		cyl.material_override = straw
		add_child(cyl)

	# Banana tree clusters (কলাগাছ)
	for b_pos in [
		Vector3(10.0, 0.0, 8.0),
		Vector3(14.0, 0.0, 30.0),
		Vector3(31.0, 0.0, -6.0),
		Vector3(24.0, 0.0, 31.0),
	]:
		_add_banana_tree(b_pos)

	# Palm (নারকেল গাছ), Mango (আমগাছ), Rocks & Bonfire
	_spawn_glb_prop("res://assets/models/env/palm1.glb", Vector3(8.5, 0.0, 14.0), 6.5, 0.4, false)
	_spawn_glb_prop("res://assets/models/env/palm2.glb", Vector3(26.0, 0.0, 22.0), 6.8, 1.6, false)
	_spawn_glb_prop("res://assets/models/env/palm1.glb", Vector3(-16.0, 0.0, 28.0), 6.2, 2.3, false)
	_spawn_glb_prop("res://assets/models/env/palm2.glb", Vector3(14.0, 0.0, -28.0), 6.6, 0.9, false)
	_spawn_glb_prop("res://assets/models/env/tree1.glb", Vector3(15.0, 0.0, -10.0), 6.0, 1.1, false)
	_spawn_glb_prop("res://assets/models/env/tree1.glb", Vector3(36.0, 0.0, -28.0), 6.4, 2.0, false)
	_spawn_glb_prop("res://assets/models/env/tree1.glb", Vector3(-34.0, 0.0, 30.0), 6.2, 0.6, false)
	_spawn_glb_prop("res://assets/models/env/bonfire.glb", Vector3(20.0, 0.0, -8.0), 1.4, 0.0, false)
	_spawn_glb_prop("res://assets/models/env/rock1.glb", Vector3(10.0, 0.0, -24.0), 2.8, 0.8, true)


func _add_banana_tree(pos: Vector3) -> void:
	var tree := Node3D.new()
	tree.position = pos
	add_child(tree)
	var trunk_m := _mat(Color(0.32, 0.54, 0.20), 0.88)
	var leaf_m := _mat(Color(0.22, 0.68, 0.22), 0.80)

	var trunk := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.14
	cm.bottom_radius = 0.22
	cm.height = 3.2
	trunk.mesh = cm
	trunk.position.y = 1.6
	trunk.material_override = trunk_m
	tree.add_child(trunk)

	for i in 5:
		var leaf := _make_box_node(Vector3(0.48, 0.06, 1.9), leaf_m)
		var ang: float = float(i) * (TAU / 5.0)
		leaf.position = Vector3(sin(ang) * 0.85, 3.05, cos(ang) * 0.85)
		leaf.rotation = Vector3(0.45, ang, 0.0)
		tree.add_child(leaf)


func _build_perimeter() -> void:
	var wall_m := _mat(Color(0.55, 0.40, 0.24), 0.90)
	var h: float = 1.6
	_add_solid_box(self, Vector3(0.0, h * 0.5, -HALF_SIZE), Vector3(HALF_SIZE * 2.0, h, 0.6), wall_m)
	_add_solid_box(self, Vector3(0.0, h * 0.5, HALF_SIZE), Vector3(HALF_SIZE * 2.0, h, 0.6), wall_m)
	_add_solid_box(self, Vector3(-HALF_SIZE, h * 0.5, 0.0), Vector3(0.6, h, HALF_SIZE * 2.0), wall_m)
	_add_solid_box(self, Vector3(HALF_SIZE, h * 0.5, 0.0), Vector3(0.6, h, HALF_SIZE * 2.0), wall_m)


func _add_flat_quad(pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var m := _make_box_node(sz, mat)
	m.position = pos
	add_child(m)


func _add_solid_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 3
	body.position = pos
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mesh := _make_box_node(sz, mat)
	body.add_child(mesh)


func _make_box_node(sz: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.material_override = mat
	return m


func _mat(col: Color, rough: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	return m


func _spawn_glb_prop(path: String, pos: Vector3, target_dim: float, rot_y: float, add_collider: bool) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	var node := inst as Node3D
	add_child(node)
	node.rotation.y = rot_y

	var raw_res: Dictionary = HumanoidPoser.compute_aabb(node, Transform3D.IDENTITY)
	if bool(raw_res.get("ok", false)):
		var rb: AABB = raw_res["box"] as AABB
		var longest: float = maxf(0.05, maxf(rb.size.x, maxf(rb.size.y, rb.size.z)))
		var s: float = target_dim / longest
		node.scale = Vector3.ONE * s
		node.position = Vector3(pos.x, -rb.position.y * s, pos.z)

		if add_collider:
			var s_res: Dictionary = HumanoidPoser.compute_aabb(node, Transform3D.IDENTITY)
			if bool(s_res.get("ok", false)):
				var sb: AABB = s_res["box"] as AABB
				var body := StaticBody3D.new()
				body.collision_layer = 3
				body.collision_mask = 3
				body.position = sb.position + sb.size * 0.5
				add_child(body)
				var col := CollisionShape3D.new()
				var box := BoxShape3D.new()
				box.size = sb.size.max(Vector3(0.8, 0.8, 0.8))
				col.shape = box
				body.add_child(col)
	else:
		node.position = pos
