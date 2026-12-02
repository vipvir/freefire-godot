class_name Player
extends CharacterBody3D

signal weapon_switched(weapon_name: String)

const BULLET_SCENE := preload("bullet.tscn")
const COIN_SCENE := preload("coin/coin.tscn")

enum WEAPON_TYPE {
	DEFAULT,
	GRENADE,
}

## Character maximum run speed on the ground.
@export var move_speed := 8.0
## Speed of shot bullets.
@export var bullet_speed := 14.0
## Forward impulse after a melee attack.
@export var attack_impulse := 10.0
## Movement acceleration (how fast character achieve maximum speed)
@export var acceleration := 6.0
## Jump impulse
@export var jump_initial_impulse := 12.0
## Jump impulse when player keeps pressing jump
@export var jump_additional_force := 4.5
## Player model rotation speed
@export var rotation_speed := 12.0
## Minimum horizontal speed on the ground. This controls when the character's animation tree changes
## between the idle and running states.
@export var stopping_speed := 1.0
## Max throwback force after player takes a hit
@export var max_throwback_force := 15.0
## Projectile cooldown
@export var shoot_cooldown := 0.5
## Grenade cooldown
@export var grenade_cooldown := 0.5

var _equipped_weapon: WEAPON_TYPE = WEAPON_TYPE.DEFAULT
var _move_direction := Vector3.ZERO
var _last_strong_direction := Vector3.FORWARD
var _gravity: float = -30.0
var _ground_height: float = 0.0
var _coins := 0
var _is_on_floor_buffer := false

var _shoot_cooldown_tick := shoot_cooldown
var _grenade_cooldown_tick := grenade_cooldown

var hero_rig: HeroRig = null
var br_manager: Node = null
var mobile_move_vector: Vector2 = Vector2.ZERO
var mobile_aim_active: bool = false
var mobile_fire_held: bool = false
var _mobile_jump_queued: bool = false
var _recoil_anim: float = 0.0
var _fire_face_timer: float = 0.0

@onready var _camera_controller: CameraController = $CameraController
@onready var _ground_shapecast: ShapeCast3D = $GroundShapeCast
@onready var _grenade_aim_controller: GrenadeLauncher = $GrenadeLauncher
@onready var _character_skin: CharacterSkin = $CharacterSkin
@onready var _character_animation_tree: AnimationTree = $CharacterSkin/AnimationTree
@onready var _character_melee_area: Area3D = $CharacterSkin/MeleeAttackArea
@onready var _ui_aim_reticle: ColorRect = %AimReticle
@onready var _ui_coins_container: HBoxContainer = %CoinsContainer
@onready var _weapons_ui: PanelContainer = %WeaponsUI
@onready var _step_sound: AudioStreamPlayer3D = $StepSound
@onready var _landing_sound: AudioStreamPlayer3D = $LandingSound

@onready var _start_position := global_transform.origin


func _ready() -> void:
	_character_skin.stepped.connect(play_foot_step_sound)
	weapon_switched.connect(_weapons_ui.switch_to)

	hero_rig = HeroRig.new()
	hero_rig.name = "HeroRig"
	_character_skin.add_child(hero_rig)
	hero_rig.setup(_character_skin)

	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_camera_controller.setup(self)
	_grenade_aim_controller.visible = false
	weapon_switched.emit(WEAPON_TYPE.keys()[0])

	# When copying this character to a new project, the project may lack required input actions.
	# In that case, we register input actions for the user at runtime.
	if not InputMap.has_action("move_left"):
		_register_input_actions()


func _physics_process(delta: float) -> void:
	# Calculate ground height for camera controller
	if _ground_shapecast.get_collision_count() > 0:
		for collision_result in _ground_shapecast.collision_result:
			_ground_height = max(_ground_height, collision_result.point.y)
	else:
		_ground_height = global_position.y + _ground_shapecast.target_position.y
	if global_position.y < _ground_height:
		_ground_height = global_position.y

	if _camera_controller != null and _camera_controller.is_lobby_mode:
		velocity.x = 0.0
		velocity.z = 0.0
		velocity.y += _gravity * delta
		_last_strong_direction = Vector3.BACK
		_orient_character_to_direction(_last_strong_direction, delta)
		if hero_rig != null:
			hero_rig.update_motion(delta, 0.0, is_on_floor(), false, 0.0)
		move_and_slide()
		return

	# Swap weapons
	if Input.is_action_just_pressed("swap_weapons"):
		if br_manager != null and br_manager.has_method("swap_weapon"):
			br_manager.call("swap_weapon")
		else:
			_equipped_weapon = WEAPON_TYPE.DEFAULT if _equipped_weapon == WEAPON_TYPE.GRENADE else WEAPON_TYPE.GRENADE
			_grenade_aim_controller.visible = _equipped_weapon == WEAPON_TYPE.GRENADE
			weapon_switched.emit(WEAPON_TYPE.keys()[_equipped_weapon])

	# Get input and movement state
	var fire_input: bool = Input.is_action_pressed("attack") or mobile_fire_held
	var is_attacking: bool = (
		fire_input and not _character_melee_area.is_active()
	)
	var is_just_attacking := Input.is_action_just_pressed("attack")
	var is_just_jumping := (Input.is_action_just_pressed("jump") or _mobile_jump_queued) and is_on_floor()
	_mobile_jump_queued = false
	var is_aiming := (Input.is_action_pressed("aim") or mobile_aim_active) and is_on_floor()
	var is_air_boosting := (
		Input.is_action_pressed("jump") and not is_on_floor() and velocity.y > 0.0
	)
	var is_just_on_floor := is_on_floor() and not _is_on_floor_buffer

	_is_on_floor_buffer = is_on_floor()
	_move_direction = _get_camera_oriented_input()
	_fire_face_timer = maxf(0.0, _fire_face_timer - delta)
	if fire_input:
		_fire_face_timer = 0.65

	# To not orient quickly to the last input, we save a last strong direction,
	# flattened onto XZ so tilted camera never bends or spins the character basis.
	if _move_direction.length() > 0.2:
		_last_strong_direction = _move_direction.normalized()
	if is_aiming or _fire_face_timer > 0.0:
		if _camera_controller.is_25d_mode and br_manager != null and br_manager.has_method("get_25d_aim_dir"):
			var lock_dir: Vector3 = br_manager.call("get_25d_aim_dir", _last_strong_direction) as Vector3
			lock_dir.y = 0.0
			if lock_dir.length_squared() > 0.001:
				_last_strong_direction = lock_dir.normalized()
		else:
			var cam_fwd := _camera_controller.global_transform.basis * Vector3.MODEL_FRONT
			cam_fwd.y = 0.0
			if cam_fwd.length_squared() > 0.001:
				_last_strong_direction = cam_fwd.normalized()

	_orient_character_to_direction(_last_strong_direction, delta)

	# We separate out the y velocity to not interpolate on the gravity
	var y_velocity := velocity.y
	velocity.y = 0.0
	velocity = velocity.lerp(_move_direction * move_speed, acceleration * delta)
	if _move_direction.length() == 0 and velocity.length() < stopping_speed:
		velocity = Vector3.ZERO
	velocity.y = y_velocity

	# Set aiming camera and UI
	if is_aiming:
		_camera_controller.set_pivot(_camera_controller.CAMERA_PIVOT.OVER_SHOULDER)
		_grenade_aim_controller.throw_direction = _camera_controller.camera.quaternion * Vector3.FORWARD
		_grenade_aim_controller.from_look_position = _camera_controller.camera.global_position
		_ui_aim_reticle.visible = (br_manager == null)
	else:
		_camera_controller.set_pivot(_camera_controller.CAMERA_PIVOT.THIRD_PERSON)
		_grenade_aim_controller.throw_direction = _last_strong_direction
		_grenade_aim_controller.from_look_position = global_position
		_ui_aim_reticle.visible = false

	# Update attack state and position
	_shoot_cooldown_tick += delta
	_grenade_cooldown_tick += delta
	_recoil_anim = maxf(0.0, _recoil_anim - delta * 6.0)

	if br_manager != null and br_manager.has_method("set_aim_state"):
		br_manager.call("set_aim_state", is_aiming)

	if is_attacking:
		if br_manager != null and br_manager.has_method("try_fire_weapon"):
			if bool(br_manager.call("try_fire_weapon")):
				_recoil_anim = 1.0
		else:
			match _equipped_weapon:
				WEAPON_TYPE.DEFAULT:
					if is_aiming and is_on_floor():
						if _shoot_cooldown_tick > shoot_cooldown:
							_shoot_cooldown_tick = 0.0
							shoot()
					elif is_just_attacking:
						attack()
				WEAPON_TYPE.GRENADE:
					if _grenade_cooldown_tick > grenade_cooldown:
						_grenade_cooldown_tick = 0.0
						_grenade_aim_controller.throw_grenade()

	velocity.y += _gravity * delta

	if is_just_jumping:
		velocity.y += jump_initial_impulse
	elif is_air_boosting:
		velocity.y += jump_additional_force * delta

	# Set character animation
	if is_just_jumping:
		_character_skin.jump()
	elif not is_on_floor() and velocity.y < 0:
		_character_skin.fall()
	elif is_on_floor():
		var xz_velocity := Vector3(velocity.x, 0, velocity.z)
		if xz_velocity.length() > stopping_speed:
			_character_skin.walk_run_blending = xz_velocity.length() / move_speed
			_character_skin.move()
		else:
			_character_skin.idle()

	if is_just_on_floor:
		_landing_sound.play()

	if hero_rig != null:
		var spd_ratio := Vector2(velocity.x, velocity.z).length() / move_speed
		hero_rig.update_motion(delta, spd_ratio, is_on_floor(), is_aiming or _fire_face_timer > 0.0, _recoil_anim)

	move_and_slide()


func _get_camera_oriented_input() -> Vector3:
	if _character_melee_area.is_active():
		return Vector3.ZERO

	var raw_input := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if mobile_move_vector.length() > 0.05:
		raw_input = mobile_move_vector

	var input := Vector3.ZERO
	# This is to ensure that diagonal input isn't stronger than axis aligned input
	input.x = -raw_input.x * sqrt(1.0 - raw_input.y * raw_input.y / 2.0)
	input.z = -raw_input.y * sqrt(1.0 - raw_input.x * raw_input.x / 2.0)

	var mag: float = input.length()
	input = _camera_controller.global_transform.basis * input
	input.y = 0.0
	if input.length_squared() > 0.0001 and mag > 0.0:
		input = input.normalized() * minf(1.0, mag)
	return input


func _orient_character_to_direction(direction: Vector3, delta: float) -> void:
	var flat_dir := Vector3(direction.x, 0.0, direction.z)
	if flat_dir.length_squared() < 0.0001:
		return
	flat_dir = flat_dir.normalized()
	var left_axis := Vector3.UP.cross(flat_dir).normalized()
	var rotation_basis := Basis(left_axis, Vector3.UP, flat_dir).orthonormalized().get_rotation_quaternion()
	var model_scale := _character_skin.transform.basis.get_scale()
	_character_skin.transform.basis = Basis(
		_character_skin.transform.basis.get_rotation_quaternion().slerp(
			rotation_basis,
			delta * rotation_speed,
		)
	).scaled(model_scale)


## Used to register required input actions when copying this character to a different project.
func _register_input_actions() -> void:
	const INPUT_ACTIONS := {
		"move_left": KEY_A,
		"move_right": KEY_D,
		"move_up": KEY_W,
		"move_down": KEY_S,
		"jump": KEY_SPACE,
		"attack": MOUSE_BUTTON_LEFT,
		"aim": MOUSE_BUTTON_RIGHT,
		"swap_weapons": KEY_TAB,
		"pause": KEY_ESCAPE,
		"camera_left": KEY_Q,
		"camera_right": KEY_E,
		"camera_up": KEY_R,
		"camera_down": KEY_F,
	}
	for action in INPUT_ACTIONS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		var input_key = InputEventKey.new()
		input_key.keycode = INPUT_ACTIONS[action]
		InputMap.action_add_event(action, input_key)


func attack() -> void:
	velocity = _character_skin.transform.basis * Vector3.MODEL_FRONT * attack_impulse

	_character_skin.attack()
	_character_melee_area.activate()
	await _character_animation_tree.animation_finished
	_character_melee_area.deactivate()


func shoot() -> void:
	var bullet := BULLET_SCENE.instantiate()
	bullet.shooter = self
	var origin := global_position + Vector3.UP
	var aim_target := _camera_controller.get_aim_target()
	var aim_direction := (aim_target - origin).normalized()
	bullet.velocity = aim_direction * bullet_speed
	bullet.distance_limit = 14.0
	get_parent().add_child(bullet)
	bullet.global_position = origin


func reset_position() -> void:
	transform.origin = _start_position


func collect_coin() -> void:
	_coins += 1
	_ui_coins_container.update_coins_amount(_coins)


func lose_coins() -> void:
	var lost_coins: int = min(_coins, 5)
	_coins -= lost_coins
	for i in lost_coins:
		var coin := COIN_SCENE.instantiate()
		get_parent().add_child(coin)
		coin.global_position = global_position
		coin.spawn(1.5)
	_ui_coins_container.update_coins_amount(_coins)


func play_foot_step_sound() -> void:
	_step_sound.pitch_scale = randfn(1.2, 0.2)
	_step_sound.play()


func queue_mobile_jump() -> void:
	_mobile_jump_queued = true


func damage(impact_point: Vector3, force: Vector3) -> void:
	if br_manager != null and br_manager.has_method("damage_player"):
		br_manager.call("damage_player", 14.0, global_position + impact_point)
		return
	# Always throws character up
	force.y = abs(force.y)
	velocity = force.limit_length(max_throwback_force)
	lose_coins()
