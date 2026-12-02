class_name BermudaArena
extends Node3D

const ARENA_HALF := 82.0


static func build_arena(root_scene: Node) -> BermudaArena:
	_clear_cramped_canyon(root_scene)

	var arena := BermudaArena.new()
	arena.name = "BermudaArena"
	root_scene.add_child(arena)
	arena._build_ground()
	arena._build_roads()
	arena._build_compounds()
	arena._build_containers()
	arena._build_env_props()
	return arena


static func _clear_cramped_canyon(root_scene: Node) -> void:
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


func _build_ground() -> void:
	var ground_body := StaticBody3D.new()
	ground_body.name = "IslandGround"
	ground_body.collision_layer = 3
	ground_body.collision_mask = 3
	add_child(ground_body)

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(172.0, 2.0, 172.0)
	col.shape = box
	col.position = Vector3(0.0, -1.0, 0.0)
	ground_body.add_child(col)

	var sand_mesh := BoxMesh.new()
	sand_mesh.size = Vector3(172.0, 0.3, 172.0)
	var sand := MeshInstance3D.new()
	sand.mesh = sand_mesh
	sand.position = Vector3(0.0, -0.18, 0.0)
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_color = Color(0.76, 0.68, 0.46)
	sand_mat.roughness = 0.92
	sand.material_override = sand_mat
	add_child(sand)

	var grass_mesh := BoxMesh.new()
	grass_mesh.size = Vector3(154.0, 0.2, 154.0)
	var grass := MeshInstance3D.new()
	grass.mesh = grass_mesh
	grass.position = Vector3(0.0, -0.09, 0.0)
	var grass_mat := StandardMaterial3D.new()
	grass_mat.albedo_color = Color(0.28, 0.56, 0.22)
	grass_mat.roughness = 0.9
	grass.material_override = grass_mat
	add_child(grass)


func _build_roads() -> void:
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_color = Color(0.16, 0.17, 0.20)
	road_mat.roughness = 0.82

	var stripe_mat := StandardMaterial3D.new()
	stripe_mat.albedo_color = Color(0.95, 0.78, 0.22)
	stripe_mat.roughness = 0.65

	# North-South asphalt road
	_add_road_strip(Vector3(0.0, 0.02, 0.0), Vector3(8.5, 0.04, 152.0), road_mat)
	# East-West asphalt road
	_add_road_strip(Vector3(0.0, 0.025, 0.0), Vector3(152.0, 0.04, 8.5), road_mat)

	for i in range(-70, 72, 8):
		if abs(i) > 5:
			_add_road_strip(Vector3(0.0, 0.05, float(i)), Vector3(0.24, 0.02, 3.6), stripe_mat)
			_add_road_strip(Vector3(float(i), 0.05, 0.0), Vector3(3.6, 0.02, 0.24), stripe_mat)


func _add_road_strip(pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.position = pos
	m.material_override = mat
	add_child(m)


func _build_compounds() -> void:
	var houses := [
		{"pos": Vector3(-22.0, 0.0, -18.0), "w": 11.0, "d": 9.0, "h": 4.4, "rot": 0.0, "wall": Color(0.86, 0.80, 0.70), "roof": Color(0.75, 0.26, 0.18)},
		{"pos": Vector3(24.0, 0.0, -20.0), "w": 12.0, "d": 10.0, "h": 4.6, "rot": PI * 0.5, "wall": Color(0.78, 0.82, 0.86), "roof": Color(0.24, 0.36, 0.56)},
		{"pos": Vector3(-26.0, 0.0, 22.0), "w": 10.0, "d": 10.0, "h": 4.4, "rot": PI, "wall": Color(0.88, 0.78, 0.62), "roof": Color(0.68, 0.32, 0.16)},
		{"pos": Vector3(22.0, 0.0, 20.0), "w": 11.5, "d": 9.5, "h": 4.5, "rot": -PI * 0.5, "wall": Color(0.82, 0.84, 0.80), "roof": Color(0.22, 0.45, 0.34)},
	]
	for h_cfg in houses:
		_add_house(
			h_cfg["pos"] as Vector3,
			float(h_cfg["w"]),
			float(h_cfg["d"]),
			float(h_cfg["h"]),
			float(h_cfg["rot"]),
			h_cfg["wall"] as Color,
			h_cfg["roof"] as Color
		)


func _add_house(pos: Vector3, w: float, d: float, h: float, rot_y: float, wall_col: Color, roof_col: Color) -> void:
	var house := Node3D.new()
	house.position = pos
	house.rotation.y = rot_y
	add_child(house)

	var wall_mat := StandardMaterial3D.new()
	wall_mat.albedo_color = wall_col
	wall_mat.roughness = 0.85

	var roof_mat := StandardMaterial3D.new()
	roof_mat.albedo_color = roof_col
	roof_mat.roughness = 0.72

	var t: float = 0.45
	# Back & Side walls
	_add_solid_box(house, Vector3(0.0, h * 0.5, -d * 0.5), Vector3(w, h, t), wall_mat)
	_add_solid_box(house, Vector3(-w * 0.5, h * 0.5, 0.0), Vector3(t, h, d), wall_mat)
	_add_solid_box(house, Vector3(w * 0.5, h * 0.5, 0.0), Vector3(t, h, d), wall_mat)
	# Front walls split for wide open doorway
	var side_w: float = (w - 3.2) * 0.5
	_add_solid_box(house, Vector3(-(w * 0.5 - side_w * 0.5), h * 0.5, d * 0.5), Vector3(side_w, h, t), wall_mat)
	_add_solid_box(house, Vector3((w * 0.5 - side_w * 0.5), h * 0.5, d * 0.5), Vector3(side_w, h, t), wall_mat)
	_add_solid_box(house, Vector3(0.0, h - 0.5, d * 0.5), Vector3(3.4, 1.0, t), wall_mat)
	# Roof slab
	_add_solid_box(house, Vector3(0.0, h + 0.25, 0.0), Vector3(w + 1.0, 0.5, d + 1.0), roof_mat)


func _build_containers() -> void:
	var c_mat_red := StandardMaterial3D.new()
	c_mat_red.albedo_color = Color(0.72, 0.20, 0.16)
	c_mat_red.roughness = 0.55
	var c_mat_blue := StandardMaterial3D.new()
	c_mat_blue.albedo_color = Color(0.16, 0.38, 0.68)
	c_mat_blue.roughness = 0.55
	var c_mat_stone := StandardMaterial3D.new()
	c_mat_stone.albedo_color = Color(0.62, 0.62, 0.60)
	c_mat_stone.roughness = 0.88

	# Shipping containers & tactical low cover blocks
	_add_solid_box(self, Vector3(-11.0, 1.4, -10.0), Vector3(2.8, 2.8, 6.8), c_mat_red, 0.12)
	_add_solid_box(self, Vector3(12.0, 1.4, 9.0), Vector3(2.8, 2.8, 6.8), c_mat_blue, -0.18)
	_add_solid_box(self, Vector3(11.0, 1.4, -26.0), Vector3(6.8, 2.8, 2.8), c_mat_red, 0.05)
	_add_solid_box(self, Vector3(-15.0, 1.4, 28.0), Vector3(6.8, 2.8, 2.8), c_mat_blue, -0.1)

	# Waist-high concrete cover barriers near crossroads
	for wall_pos in [
		Vector3(-6.5, 0.65, 8.0),
		Vector3(6.5, 0.65, -8.0),
		Vector3(-9.0, 0.65, -2.5),
		Vector3(9.0, 0.65, 2.5),
	]:
		_add_solid_box(self, wall_pos, Vector3(3.4, 1.3, 0.6), c_mat_stone)


func _add_solid_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: StandardMaterial3D, rot_y: float = 0.0) -> void:
	var body := StaticBody3D.new()
	body.collision_layer = 3
	body.collision_mask = 3
	body.position = pos
	body.rotation.y = rot_y
	parent.add_child(body)

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = sz
	col.shape = shape
	body.add_child(col)

	var mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = sz
	mesh.mesh = box
	mesh.material_override = mat
	body.add_child(mesh)


func _build_env_props() -> void:
	var env_props := [
		{"path": "res://assets/models/env/car_sports.glb", "pos": Vector3(-5.8, 0.0, 14.0), "len": 4.3, "rot": 0.25, "col": true},
		{"path": "res://assets/models/env/car_suv.glb", "pos": Vector3(6.2, 0.0, -14.0), "len": 4.6, "rot": -2.7, "col": true},
		{"path": "res://assets/models/env/car_police.glb", "pos": Vector3(17.0, 0.0, 3.2), "len": 4.4, "rot": 1.6, "col": true},
		{"path": "res://assets/models/env/car_pickup.glb", "pos": Vector3(-18.0, 0.0, -3.5), "len": 4.7, "rot": -1.4, "col": true},
		{"path": "res://assets/models/env/bonfire.glb", "pos": Vector3(0.0, 0.0, -24.0), "len": 1.4, "rot": 0.0, "col": false},
		{"path": "res://assets/models/env/palm1.glb", "pos": Vector3(-12.0, 0.0, 14.0), "len": 6.5, "rot": 0.5, "col": false},
		{"path": "res://assets/models/env/palm2.glb", "pos": Vector3(13.0, 0.0, -11.0), "len": 6.8, "rot": 1.8, "col": false},
		{"path": "res://assets/models/env/palm1.glb", "pos": Vector3(-34.0, 0.0, -8.0), "len": 7.0, "rot": 2.4, "col": false},
		{"path": "res://assets/models/env/palm2.glb", "pos": Vector3(34.0, 0.0, 12.0), "len": 6.6, "rot": 0.9, "col": false},
		{"path": "res://assets/models/env/tree1.glb", "pos": Vector3(-38.0, 0.0, 16.0), "len": 6.4, "rot": 1.1, "col": false},
		{"path": "res://assets/models/env/tree1.glb", "pos": Vector3(38.0, 0.0, -18.0), "len": 6.6, "rot": 2.2, "col": false},
		{"path": "res://assets/models/env/rock1.glb", "pos": Vector3(-16.0, 0.0, -32.0), "len": 3.4, "rot": 0.8, "col": true},
		{"path": "res://assets/models/env/rock1.glb", "pos": Vector3(28.0, 0.0, 32.0), "len": 3.8, "rot": 2.1, "col": true},
	]
	for p in env_props:
		_spawn_prop(str(p["path"]), p["pos"] as Vector3, float(p["len"]), float(p["rot"]), bool(p["col"]))


func _spawn_prop(path: String, pos: Vector3, target_dim: float, rot_y: float, add_collider: bool) -> void:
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
