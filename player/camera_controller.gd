class_name CameraController extends Node3D

enum CAMERA_PIVOT { OVER_SHOULDER, THIRD_PERSON }

@export var invert_mouse_y := false
@export_range(0.0, 1.0) var mouse_sensitivity := 0.25
@export_range(0.0, 8.0) var joystick_sensitivity := 2.0
@export var tilt_upper_limit := deg_to_rad(-60.0)
@export var tilt_lower_limit := deg_to_rad(60.0)

@onready var camera: Camera3D = $PlayerCamera
@onready var _over_shoulder_pivot: Node3D = $CameraOverShoulderPivot
@onready var _camera_spring_arm: SpringArm3D = $CameraSpringArm
@onready var _third_person_pivot: Node3D = $CameraSpringArm/CameraThirdPersonPivot
@onready var _camera_raycast: RayCast3D = $PlayerCamera/CameraRayCast

var is_lobby_mode: bool = true
var is_25d_mode: bool = true
var lobby_yaw: float = 0.25

var _aim_target: Vector3
var _aim_collider: Node
var _pivot: Node3D
var _current_pivot_type: CAMERA_PIVOT
var _rotation_input: float
var _tilt_input: float
var _mouse_input := false
var _offset: Vector3
var _anchor: CharacterBody3D
var _euler_rotation: Vector3
var _touch_yaw := 0.0
var _touch_pitch := 0.0
var _target_fov := 50.0


func _unhandled_input(event: InputEvent) -> void:
	_mouse_input = event is InputEventMouseMotion and Input.get_mouse_mode() == Input.MOUSE_MODE_CAPTURED
	if _mouse_input and not is_lobby_mode:
		_rotation_input = -event.relative.x * mouse_sensitivity
		_tilt_input = -event.relative.y * mouse_sensitivity


func _process(delta: float) -> void:
	if not _anchor:
		return

	var target_position := _anchor.global_position + _offset
	target_position.y = lerp(global_position.y, _anchor._ground_height, 0.14)
	global_position = target_position

	if is_lobby_mode:
		var offset_vec := Basis(Vector3.UP, lobby_yaw) * Vector3(0.45, 1.48, 3.15)
		var cam_pos := _anchor.global_position + offset_vec
		camera.global_position = cam_pos
		camera.look_at(_anchor.global_position + Vector3(0.0, 1.05, 0.0), Vector3.UP)
		camera.fov = lerpf(camera.fov, 44.0, minf(1.0, delta * 8.0))
		return

	_rotation_input += Input.get_action_raw_strength("camera_left") - Input.get_action_raw_strength("camera_right")
	_tilt_input += Input.get_action_raw_strength("camera_up") - Input.get_action_raw_strength("camera_down")

	if invert_mouse_y:
		_tilt_input *= -1

	if _camera_raycast.is_colliding():
		_aim_target = _camera_raycast.get_collision_point()
		_aim_collider = _camera_raycast.get_collider()
	else:
		_aim_target = _camera_raycast.global_transform * _camera_raycast.target_position
		_aim_collider = null

	if is_25d_mode:
		_euler_rotation.y += _rotation_input * delta + _touch_yaw
		transform.basis = Basis(Vector3.UP, _euler_rotation.y)
		var iso_offset := Basis(Vector3.UP, _euler_rotation.y) * Vector3(0.0, 11.2, -11.2)
		var desired_pos := _anchor.global_position + iso_offset
		camera.global_position = camera.global_position.lerp(desired_pos, minf(1.0, delta * 14.0))
		camera.look_at(_anchor.global_position + Vector3(0.0, 1.0, 0.0), Vector3.UP)
		camera.fov = lerpf(camera.fov, _target_fov, minf(1.0, delta * 12.0))
	else:
		_euler_rotation.x += _tilt_input * delta + _touch_pitch
		_euler_rotation.x = clamp(_euler_rotation.x, tilt_lower_limit, tilt_upper_limit)
		_euler_rotation.y += _rotation_input * delta + _touch_yaw
		transform.basis = Basis.from_euler(_euler_rotation)
		camera.global_transform = _pivot.global_transform
		camera.rotation.z = 0
		camera.fov = lerpf(camera.fov, _target_fov, minf(1.0, delta * 12.0))

	_rotation_input = 0.0
	_tilt_input = 0.0
	_touch_yaw = 0.0
	_touch_pitch = 0.0


func setup(anchor: CharacterBody3D) -> void:
	_anchor = anchor
	global_transform = _anchor.global_transform
	_offset = global_transform.origin - anchor.global_transform.origin
	set_pivot(CAMERA_PIVOT.THIRD_PERSON)
	camera.global_transform = _pivot.global_transform
	_camera_spring_arm.add_excluded_object(_anchor.get_rid())
	_camera_raycast.add_exception_rid(_anchor.get_rid())


func set_pivot(pivot_type: CAMERA_PIVOT) -> void:
	if pivot_type == _current_pivot_type:
		return

	match (pivot_type):
		CAMERA_PIVOT.OVER_SHOULDER:
			_over_shoulder_pivot.look_at(_aim_target)
			_pivot = _over_shoulder_pivot
		CAMERA_PIVOT.THIRD_PERSON:
			_pivot = _third_person_pivot

	_current_pivot_type = pivot_type


func get_aim_target() -> Vector3:
	return _aim_target


func get_aim_collider() -> Node:
	if is_instance_valid(_aim_collider):
		return _aim_collider
	else:
		return null


func add_look_input(yaw_radians: float, pitch_radians: float) -> void:
	_touch_yaw += yaw_radians
	_touch_pitch += pitch_radians


func set_target_fov(fov_value: float) -> void:
	_target_fov = clampf(fov_value, 18.0, 80.0)
