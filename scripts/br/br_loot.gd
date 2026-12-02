class_name BrLootPickup
extends Area3D

signal collected(pickup: BrLootPickup, kind: String, item_id: String, amount: int)

@export var kind: String = "medkit"
@export var item_id: String = "medkit"
@export var amount: int = 1

var _visual_root: Node3D = null
var _time: float = 0.0


func setup(p_kind: String, p_item_id: String, p_amount: int, _unused_path: String = "") -> void:
	kind = p_kind
	item_id = p_item_id
	amount = p_amount
	_build_visual()


func _ready() -> void:
	collision_layer = 4
	collision_mask = 1 | 8
	var col := CollisionShape3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = 1.45
	col.shape = sphere
	col.position.y = 0.65
	add_child(col)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_time += delta
	if _visual_root != null:
		_visual_root.rotation.y += delta * 1.6
		_visual_root.position.y = 0.55 + sin(_time * 2.8) * 0.12


func _on_body_entered(body: Node3D) -> void:
	if body is Player:
		collected.emit(self, kind, item_id, amount)
		queue_free()


func _build_visual() -> void:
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

	if kind == "gun":
		var gun_node: Node3D = HumanoidPoser.build_normalized_gun(item_id)
		_visual_root.add_child(gun_node)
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
