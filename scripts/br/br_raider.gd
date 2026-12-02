class_name BrRaider
extends CharacterBody3D

signal eliminated(raider: BrRaider)

const SKIN_PATHS := [
	"res://assets/models/characters/rpm.glb",
	"res://assets/models/characters/michelle.glb",
	"res://assets/models/characters/soldier.glb",
]
const GUN_IDS := ["ak47", "ump", "groza"]

@export var max_hp: float = 100.0
@export var move_speed: float = 4.4
@export var detect_range: float = 48.0
@export var shoot_range: float = 34.0
@export var fire_interval: float = 1.65

var hp: float = 100.0
var is_dead: bool = false
var zone_center: Vector3 = Vector3.ZERO
var zone_radius: float = 68.0

var _target: Node3D = null
var _br_manager: Node = null
var _visual_root: Node3D = null
var _skeleton: Skeleton3D = null
var _bones: Dictionary = {}
var _gun_socket: Node3D = null
var _hp_bar_fill: MeshInstance3D = null
var _hp_bar_root: Node3D = null
var _fire_timer: float = 2.6
var _wander_dir: Vector3 = Vector3.FORWARD
var _wander_timer: float = 0.0
var _stride: float = 0.0
var _base_y: float = 0.0
var _recoil: float = 0.0


func setup(br_manager: Node, target_player: Node3D, variant_idx: int) -> void:
	_br_manager = br_manager
	_target = target_player
	hp = max_hp
	add_to_group("damageables")
	_build_visual(variant_idx)


func _ready() -> void:
	collision_layer = 1
	collision_mask = 1 | 2
	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.85
	col.shape = cap
	col.position.y = 0.925
	add_child(col)
	_fire_timer = randf_range(2.2, 3.6)
	_pick_wander_dir()


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	velocity.y -= 24.0 * delta
	_recoil = maxf(0.0, _recoil - delta * 6.0)

	var move_vec := Vector3.ZERO
	var dist_to_player: float = 999.0
	if _target != null and is_instance_valid(_target):
		dist_to_player = global_position.distance_to(_target.global_position)

	var flat_zone := Vector3(zone_center.x, global_position.y, zone_center.z)
	var dist_zone: float = global_position.distance_to(flat_zone)
	var is_engaging: bool = false

	if dist_zone > maxf(6.0, zone_radius - 4.0):
		move_vec = flat_zone - global_position
		move_vec.y = 0.0
		_face_direction(move_vec, delta)
	elif dist_to_player < detect_range and _target != null:
		is_engaging = true
		var to_player: Vector3 = _target.global_position - global_position
		to_player.y = 0.0
		if dist_to_player > 16.0:
			move_vec = to_player
		else:
			var strafe: Vector3 = to_player.cross(Vector3.UP).normalized()
			if int(floor(_wander_timer)) % 2 == 0:
				strafe = -strafe
			move_vec = strafe
		_face_direction(to_player, delta)
	else:
		_wander_timer -= delta
		if _wander_timer <= 0.0:
			_pick_wander_dir()
		move_vec = _wander_dir
		_face_direction(move_vec, delta)

	if move_vec.length_squared() > 0.01:
		move_vec = move_vec.normalized()
		velocity.x = lerpf(velocity.x, move_vec.x * move_speed, minf(1.0, delta * 6.0))
		velocity.z = lerpf(velocity.z, move_vec.z * move_speed, minf(1.0, delta * 6.0))
	else:
		velocity.x = lerpf(velocity.x, 0.0, minf(1.0, delta * 8.0))
		velocity.z = lerpf(velocity.z, 0.0, minf(1.0, delta * 8.0))

	move_and_slide()

	if global_position.y < -1.5:
		global_position = Vector3(zone_center.x + randf_range(-16.0, 16.0), 1.5, zone_center.z + randf_range(-16.0, 16.0))
		velocity = Vector3.ZERO

	var horiz_speed: float = Vector2(velocity.x, velocity.z).length()
	var spd_ratio: float = clampf(horiz_speed / move_speed, 0.0, 1.0)
	if spd_ratio > 0.06:
		_stride += delta * lerpf(6.0, 10.0, spd_ratio)
	if _visual_root != null:
		_visual_root.position.y = _base_y + absf(sin(_stride)) * 0.04 * spd_ratio

	if _skeleton != null and is_instance_valid(_skeleton):
		HumanoidPoser.pose_human_combat(
			_skeleton,
			_bones,
			self,
			_gun_socket,
			spd_ratio,
			_stride,
			is_on_floor(),
			is_engaging,
			_recoil
		)

	if _hp_bar_root != null and _target != null and is_instance_valid(_target):
		var cam := get_viewport().get_camera_3d()
		if cam != null and _hp_bar_root.global_position.distance_squared_to(cam.global_position) > 0.09:
			var to_cam: Vector3 = (cam.global_position - _hp_bar_root.global_position).normalized()
			var up_vec: Vector3 = Vector3.FORWARD if absf(to_cam.dot(Vector3.UP)) > 0.98 else Vector3.UP
			_hp_bar_root.look_at(cam.global_position, up_vec)

	_fire_timer -= delta
	if _fire_timer <= 0.0 and dist_to_player <= shoot_range and _target != null and is_instance_valid(_target):
		_fire_timer = fire_interval * randf_range(0.85, 1.25)
		_try_shoot_player()


func take_damage(amount: float, _is_headshot: bool = false, force: Vector3 = Vector3.ZERO) -> void:
	if is_dead:
		return
	hp = maxf(0.0, hp - amount)
	velocity += force.limit_length(5.0)
	_update_hp_bar()
	if hp <= 0.0:
		_die()


func damage(_impact_point: Vector3, force: Vector3) -> void:
	take_damage(34.0, false, force)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	eliminated.emit(self)
	if _visual_root != null:
		var tween := create_tween()
		tween.tween_property(self, "rotation:x", PI * 0.48, 0.25)
		tween.tween_interval(0.45)
		tween.tween_callback(queue_free)
	else:
		queue_free()


func _try_shoot_player() -> void:
	var origin: Vector3 = global_position + Vector3(0.0, 1.35, 0.0)
	var target_pos: Vector3 = _target.global_position + Vector3(0.0, 1.15, 0.0)
	var spread := Vector3(randf_range(-1.5, 1.5), randf_range(-0.6, 0.8), randf_range(-1.5, 1.5))
	var aim_pos: Vector3 = target_pos + spread
	var dir: Vector3 = (aim_pos - origin).normalized()
	var end_pos: Vector3 = origin + dir * shoot_range

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(origin, end_pos)
	query.exclude = [get_rid()]
	var hit: Dictionary = space.intersect_ray(query)
	var hit_point: Vector3 = end_pos
	if not hit.is_empty():
		hit_point = hit["position"] as Vector3
		var collider: Object = hit["collider"]
		if collider == _target and _br_manager != null and _br_manager.has_method("damage_player"):
			_br_manager.call("damage_player", randf_range(6.0, 11.0), global_position)

	_recoil = 1.0
	if _br_manager != null and _br_manager.has_method("spawn_tracer"):
		_br_manager.call("spawn_tracer", origin, hit_point, Color(1.0, 0.35, 0.15))


func _face_direction(dir: Vector3, delta: float) -> void:
	var flat := Vector3(dir.x, 0.0, dir.z)
	if flat.length_squared() < 0.001:
		return
	var target_yaw: float = atan2(flat.x, flat.z)
	rotation.y = lerp_angle(rotation.y, target_yaw, minf(1.0, delta * 8.0))


func _pick_wander_dir() -> void:
	var angle: float = randf() * TAU
	_wander_dir = Vector3(cos(angle), 0.0, sin(angle))
	_wander_timer = randf_range(2.2, 4.5)


func _update_hp_bar() -> void:
	if _hp_bar_fill == null:
		return
	var ratio: float = clampf(hp / max_hp, 0.0, 1.0)
	_hp_bar_fill.scale.x = maxf(0.02, ratio)
	_hp_bar_fill.position.x = -0.45 * (1.0 - ratio)


func _build_visual(variant_idx: int) -> void:
	var skin_path: String = SKIN_PATHS[variant_idx % SKIN_PATHS.size()]
	if ResourceLoader.exists(skin_path):
		var packed: Resource = load(skin_path)
		if packed is PackedScene:
			var model: Node = (packed as PackedScene).instantiate()
			if model is Node3D:
				_visual_root = model as Node3D
				add_child(_visual_root)
				if "soldier" in skin_path:
					_visual_root.rotation.y = PI
				_base_y = HumanoidPoser.normalize_character_height(_visual_root, 1.85)
				_skeleton = HumanoidPoser.find_skeleton(_visual_root)
				_bones = HumanoidPoser.cache_bones(_skeleton)

	_gun_socket = Node3D.new()
	_gun_socket.name = "RaiderGunSocket"
	add_child(_gun_socket)
	var gun_id: String = GUN_IDS[variant_idx % GUN_IDS.size()]
	var gun_node: Node3D = HumanoidPoser.build_normalized_gun(gun_id)
	_gun_socket.add_child(gun_node)

	if _skeleton != null:
		HumanoidPoser.pose_human_combat(_skeleton, _bones, self, _gun_socket, 0.0, 0.0, true, false, 0.0)

	_hp_bar_root = Node3D.new()
	_hp_bar_root.position = Vector3(0.0, 2.15, 0.0)
	add_child(_hp_bar_root)

	var bg_mesh := BoxMesh.new()
	bg_mesh.size = Vector3(0.94, 0.11, 0.03)
	var bg := MeshInstance3D.new()
	bg.mesh = bg_mesh
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.albedo_color = Color(0.08, 0.08, 0.1, 0.85)
	bg.material_override = bg_mat
	_hp_bar_root.add_child(bg)

	var fill_mesh := BoxMesh.new()
	fill_mesh.size = Vector3(0.90, 0.08, 0.04)
	_hp_bar_fill = MeshInstance3D.new()
	_hp_bar_fill.mesh = fill_mesh
	_hp_bar_fill.position.z = 0.01
	var fill_mat := StandardMaterial3D.new()
	fill_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fill_mat.albedo_color = Color(0.95, 0.22, 0.2)
	_hp_bar_fill.material_override = fill_mat
	_hp_bar_root.add_child(_hp_bar_fill)
