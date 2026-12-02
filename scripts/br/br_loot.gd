class_name BrLootPickup
extends Area3D

signal collected(pickup: BrLootPickup, kind: String, item_id: String, amount: int)

@export var kind: String = "medkit" # "gun", "medkit", "armor"
@export var item_id: String = "medkit"
@export var amount: int = 1

var _visual_root: Node3D = null
var _time: float = 0.0


func setup(p_kind: String, p_item_id: String, p_amount: int, gun_model_path: String = "") -> void:
	kind = p_kind
	item_id = p_item_id
	amount = p_amount
	_build_visual(gun_model_path)


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.35
	col.shape = sphere
	col.position.y = 0.65
	add_child(col)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if _visual_root != null:
		_visual_root.rotation.y += delta * 1.8
		_visual_root.position.y = 0.55 + sin(_time * 2.8) * 0.14


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		collected.emit(self, kind, item_id, amount)
		queue_free()


func _build_visual(gun_model_path: String) -> void:
	var ring_mesh := CylinderMesh.new()
	ring_mesh.top_radius = 0.72
	ring_mesh.bottom_radius = 0.80
	ring_mesh.height = 0.06
	var ring := MeshInstance3D.new()
	ring.mesh = ring_mesh
	ring.position.y = 0.04
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	match kind:
		"gun":
			mat.albedo_color = Color(1.0, 0.72, 0.15, 0.75)
		"armor":
			mat.albedo_color = Color(0.2, 0.65, 1.0, 0.75)
		_:
			mat.albedo_color = Color(0.25, 0.95, 0.45, 0.75)
	ring.material_override = mat
	add_child(ring)

	_visual_root = Node3D.new()
	_visual_root.position.y = 0.55
	add_child(_visual_root)

	if kind == "gun" and not gun_model_path.is_empty() and ResourceLoader.exists(gun_model_path):
		var packed: Resource = load(gun_model_path)
		if packed is PackedScene:
			var gun_node: Node = (packed as PackedScene).instantiate()
			if gun_node is Node3D:
				_visual_root.add_child(gun_node)
				_fit_size(gun_node as Node3D, 0.95)
				return

	var box_mesh := BoxMesh.new()
	box_mesh.size = Vector3(0.48, 0.32, 0.48)
	var crate := MeshInstance3D.new()
	crate.mesh = box_mesh
	var crate_mat := StandardMaterial3D.new()
	crate_mat.albedo_color = Color(0.2, 0.85, 0.4) if kind == "medkit" else Color(0.22, 0.62, 1.0)
	crate_mat.emission_enabled = true
	crate_mat.emission = crate_mat.albedo_color * 0.45
	crate.material_override = crate_mat
	_visual_root.add_child(crate)


func _fit_size(node: Node3D, target: float) -> void:
	var stack: Array[Node] = [node]
	var max_dim: float = 0.0
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var s: Vector3 = (cur as MeshInstance3D).mesh.get_aabb().size
			max_dim = maxf(max_dim, maxf(s.x, maxf(s.y, s.z)))
		for c in cur.get_children():
			stack.append(c)
	if max_dim > 0.01:
		node.scale = Vector3.ONE * (target / max_dim)
