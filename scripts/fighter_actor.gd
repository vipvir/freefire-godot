class_name FighterActor
extends CharacterBody3D

signal eliminated(victim: FighterActor, killer: FighterActor, weapon_used: String)
signal shot_fired(shooter: FighterActor, origin: Vector3, hit_pos: Vector3, did_hit: bool)

enum Phase { WARMUP, PLANE, SKYDIVE, PARACHUTE, GROUND, DEAD }

const WEAPON_STATS := {
	"fists": {"name": "BARE HANDS", "dmg": 28.0, "cd": 0.36, "rng": 2.7, "mag": 999, "spread": 0.0, "melee": true, "pellets": 1, "sfx": "fist"},
	"knife": {"name": "COMBAT KNIFE", "dmg": 44.0, "cd": 0.32, "rng": 3.1, "mag": 999, "spread": 0.0, "melee": true, "pellets": 1, "sfx": "knife"},
	"jharu": {"name": "DESI JHARU", "dmg": 52.0, "cd": 0.44, "rng": 3.5, "mag": 999, "spread": 0.02, "melee": true, "pellets": 1, "sfx": "jharu"},
	"ak47": {"name": "AK47", "dmg": 24.0, "cd": 0.14, "rng": 75.0, "spread": 0.026, "mag": 30, "melee": false, "pellets": 1, "sfx": "gun"},
	"groza": {"name": "GROZA", "dmg": 26.0, "cd": 0.12, "rng": 80.0, "spread": 0.020, "mag": 32, "melee": false, "pellets": 1, "sfx": "gun"},
	"ump": {"name": "UMP", "dmg": 17.0, "cd": 0.095, "rng": 52.0, "spread": 0.032, "mag": 28, "melee": false, "pellets": 1, "sfx": "gun"},
	"m1887": {"name": "M1887", "dmg": 20.0, "cd": 0.68, "rng": 24.0, "spread": 0.085, "mag": 2, "melee": false, "pellets": 5, "sfx": "gun"},
	"kar98k": {"name": "KAR98K", "dmg": 78.0, "cd": 1.10, "rng": 120.0, "spread": 0.005, "mag": 5, "melee": false, "pellets": 1, "sfx": "gun"},
	"deagle": {"name": "DESERT EAGLE", "dmg": 38.0, "cd": 0.34, "rng": 48.0, "spread": 0.018, "mag": 7, "melee": false, "pellets": 1, "sfx": "gun"},
}

const MELEE_CYCLE := ["fists", "knife", "jharu"]

const CHAR_PATHS := {
	"jorina": "res://assets/models/characters/jorina.glb",
	"ksk": "res://assets/models/characters/ksk.glb",
	"survivor": "res://assets/models/characters/survivor.glb",
	"winter": "res://assets/models/characters/winter.glb",
	"widow": "res://assets/models/characters/widow.glb",
}

static var _scene_cache: Dictionary = {}

var actor_id: int = 0
var actor_name: String = "BOT"
var is_player: bool = false
var char_id: String = "survivor"
var phase: Phase = Phase.WARMUP

var hp: float = 100.0
var max_hp: float = 100.0
var armor: float = 0.0
var medkits: int = 2
var bombs: int = 2
var shields: int = 2
var bomb_cd: float = 0.0
var shield_cd: float = 0.0
var kills: int = 0

var weapon_id: String = "fists"
var primary_gun: String = ""
var secondary_gun: String = ""
var melee_weapon_id: String = "fists"
var backup_weapon_id: String = "fists"
var ammo_in_mag: int = 0
var reserve_ammo: int = 120
var fire_cd: float = 0.0
var reload_timer: float = 0.0
var fire_pulse: float = 0.0
var aim_pitch: float = 0.0
var yaw: float = 0.0

var anim_time: float = 0.0
var eject_delay: float = 2.0
var drop_target: Vector3 = Vector3.ZERO
var bot_strafe_dir: float = 1.0
var bot_think_t: float = 0.0
var bot_goal: Vector3 = Vector3.ZERO
var bot_jump_t: float = 1.5

var _pivot: Node3D = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _bones: Dictionary = {}
var _gun_socket: Node3D = null
var _gun_node: Node3D = null
var _parachute_node: Node3D = null
var _name_label: Label3D = null
var _last_pose_time: float = 0.0


func setup(p_id: int, p_name: String, p_is_player: bool, p_char_id: String, p_weapon: String) -> void:
	actor_id = p_id
	actor_name = p_name
	is_player = p_is_player
	char_id = p_char_id
	if p_weapon in MELEE_CYCLE:
		melee_weapon_id = p_weapon
		primary_gun = ""
		secondary_gun = ""
		weapon_id = p_weapon
		backup_weapon_id = "knife" if p_weapon != "knife" else "jharu"
	else:
		primary_gun = p_weapon
		secondary_gun = "deagle" if p_weapon != "deagle" else "ump"
		melee_weapon_id = "knife"
		weapon_id = p_weapon
		backup_weapon_id = melee_weapon_id
	anim_time = float(p_id) * 0.37

	# Capsule collider for character controller
	var cs := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.36
	cap.height = 1.72
	cs.shape = cap
	cs.position = Vector3(0.0, 0.86, 0.0)
	add_child(cs)

	_pivot = Node3D.new()
	_pivot.name = "CharacterPivot"
	add_child(_pivot)

	_load_character_visual(char_id)

	_gun_socket = Node3D.new()
	_gun_socket.name = "CombatGunSocket"
	_pivot.add_child(_gun_socket)
	equip_weapon(weapon_id)

	# Build parachute visual (hidden until PARACHUTE phase)
	_build_parachute()

	if not is_player:
		_name_label = Label3D.new()
		_name_label.text = actor_name
		_name_label.position = Vector3(0.0, 2.05, 0.0)
		_name_label.font_size = 24
		_name_label.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		_name_label.modulate = Color(1.0, 0.85, 0.38)
		_name_label.no_depth_test = false
		_name_label.visibility_range_end = 36.0
		add_child(_name_label)


func _load_character_visual(c_id: String) -> void:
	var path: String = str(CHAR_PATHS.get(c_id, CHAR_PATHS["survivor"]))
	if not _scene_cache.has(path):
		if ResourceLoader.exists(path):
			_scene_cache[path] = load(path)
	var packed: Resource = _scene_cache.get(path)
	if not (packed is PackedScene):
		return
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	_model_root = inst as Node3D
	_pivot.add_child(_model_root)
	HumanoidPoser.stop_all_animations(_model_root)
	HumanoidPoser.normalize_character_height(_model_root, 1.72)
	_skeleton = HumanoidPoser.find_skeleton(_model_root)
	_bones = HumanoidPoser.cache_bones(_skeleton)


func _build_parachute() -> void:
	var p_path := "res://assets/models/world/parachute.glb"
	if not _scene_cache.has(p_path) and ResourceLoader.exists(p_path):
		_scene_cache[p_path] = load(p_path)
	var packed: Resource = _scene_cache.get(p_path)
	if packed is PackedScene:
		var inst: Node = (packed as PackedScene).instantiate()
		if inst is Node3D:
			_parachute_node = inst as Node3D
			HumanoidPoser.stop_all_animations(_parachute_node)
			var res: Dictionary = HumanoidPoser.compute_aabb(_parachute_node, Transform3D.IDENTITY)
			if bool(res.get("ok", false)):
				var box: AABB = res["box"] as AABB
				var md: float = maxf(0.1, maxf(box.size.x, box.size.y))
				var s: float = 4.2 / md
				_parachute_node.scale = Vector3.ONE * s
				_parachute_node.position = Vector3(-(box.position.x + box.size.x * 0.5) * s, 1.35 - box.position.y * s, -(box.position.z + box.size.z * 0.5) * s)
			_parachute_node.visible = false
			_pivot.add_child(_parachute_node)


func equip_weapon(w_id: String) -> void:
	if not WEAPON_STATS.has(w_id):
		return
	weapon_id = w_id
	var st: Dictionary = WEAPON_STATS[w_id]
	ammo_in_mag = int(st["mag"])
	reload_timer = 0.0
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
		_gun_node = null
	if _gun_socket != null:
		_gun_node = HumanoidPoser.build_normalized_gun(w_id)
		_gun_socket.add_child(_gun_node)


func prepare_drop_loadout(lobby_weapon: String) -> void:
	# Drop like real BR: unarmed/melee by default (hands/knife/jharu) + pick up guns on map!
	primary_gun = ""
	secondary_gun = ""
	reserve_ammo = 0
	melee_weapon_id = lobby_weapon if lobby_weapon in MELEE_CYCLE else "fists"
	bombs = maxi(bombs, 2)
	shields = maxi(shields, 2)
	equip_weapon(melee_weapon_id)
	backup_weapon_id = "knife" if melee_weapon_id != "knife" else "jharu"


func has_any_gun() -> bool:
	return primary_gun != "" or secondary_gun != ""


func switch_weapon() -> void:
	var slots: Array[String] = []
	if primary_gun != "":
		slots.append(primary_gun)
	if secondary_gun != "" and secondary_gun != primary_gun:
		slots.append(secondary_gun)
	if slots.is_empty():
		# No gun equipped: cycle seamlessly between Hands (fists), Knife, and Jharu!
		var idx: int = MELEE_CYCLE.find(weapon_id)
		var next_melee: String = MELEE_CYCLE[(idx + 1) % MELEE_CYCLE.size()]
		melee_weapon_id = next_melee
		backup_weapon_id = MELEE_CYCLE[(idx + 2) % MELEE_CYCLE.size()]
		equip_weapon(next_melee)
		return
	slots.append(melee_weapon_id)
	var cur_i: int = slots.find(weapon_id)
	var next_i: int = (cur_i + 1) % slots.size()
	var prev_w: String = weapon_id
	equip_weapon(slots[next_i])
	backup_weapon_id = prev_w


func pickup_weapon(w_id: String) -> String:
	if not WEAPON_STATS.has(w_id):
		return ""
	if w_id in MELEE_CYCLE:
		melee_weapon_id = w_id
		if not has_any_gun() or (weapon_id in MELEE_CYCLE):
			equip_weapon(w_id)
		return str(WEAPON_STATS[w_id]["name"])
	if w_id == primary_gun or w_id == secondary_gun:
		reserve_ammo += 40
		return "%s +40 AMMO" % str(WEAPON_STATS[w_id]["name"])
	if primary_gun == "":
		primary_gun = w_id
		equip_weapon(w_id)
	elif secondary_gun == "":
		secondary_gun = w_id
		equip_weapon(w_id)
	else:
		if weapon_id == secondary_gun:
			secondary_gun = w_id
		else:
			primary_gun = w_id
		equip_weapon(w_id)
	reserve_ammo += 60
	backup_weapon_id = melee_weapon_id if secondary_gun == "" else secondary_gun
	return str(WEAPON_STATS[w_id]["name"])


func start_reload() -> void:
	var st: Dictionary = WEAPON_STATS[weapon_id]
	var mag_sz: int = int(st["mag"])
	if bool(st["melee"]) or ammo_in_mag >= mag_sz or reserve_ammo <= 0 or reload_timer > 0.0:
		return
	reload_timer = 1.25


func use_medkit() -> bool:
	if medkits <= 0 or hp >= max_hp or phase == Phase.DEAD:
		return false
	medkits -= 1
	hp = minf(max_hp, hp + 45.0)
	return true


func set_phase(new_phase: Phase) -> void:
	phase = new_phase
	visible = (new_phase != Phase.PLANE and new_phase != Phase.DEAD)
	collision_layer = 1 if visible else 0
	if _parachute_node != null:
		_parachute_node.visible = (new_phase == Phase.PARACHUTE)
	if new_phase == Phase.DEAD:
		set_physics_process(false)


func step_fighter(delta: float, move_input: Vector2, want_jump: bool, want_fire: bool, space_state: PhysicsDirectSpaceState3D, all_actors: Array, cam_pos: Vector3, frame_idx: int) -> void:
	if phase == Phase.DEAD or phase == Phase.PLANE:
		return

	anim_time += delta
	if fire_cd > 0.0:
		fire_cd = maxf(0.0, fire_cd - delta)
	if bomb_cd > 0.0:
		bomb_cd = maxf(0.0, bomb_cd - delta)
	if shield_cd > 0.0:
		shield_cd = maxf(0.0, shield_cd - delta)
	if fire_pulse > 0.0:
		fire_pulse = maxf(0.0, fire_pulse - delta * 4.5)
	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			var mag_sz: int = int(WEAPON_STATS[weapon_id]["mag"])
			var need: int = mini(mag_sz - ammo_in_mag, reserve_ammo)
			ammo_in_mag += need
			reserve_ammo -= need

	_pivot.rotation.y = yaw

	if phase == Phase.SKYDIVE or phase == Phase.PARACHUTE:
		var fwd_dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var right_dir := Vector3(-cos(yaw), 0.0, sin(yaw))
		var steer: Vector3 = fwd_dir * clampf(move_input.y, -1.0, 1.0) + right_dir * clampf(move_input.x, -1.0, 1.0)
		var h_speed: float = 16.0 if phase == Phase.SKYDIVE else 13.5
		var v_fall: float = -24.0 if phase == Phase.SKYDIVE else -9.5
		velocity = Vector3(steer.x * h_speed + fwd_dir.x * 4.0, v_fall, steer.z * h_speed + fwd_dir.z * 4.0)
		move_and_slide()
		# Auto-open parachute below y = 24m during SKYDIVE, and land cleanly onto GROUND at y <= 0.15!
		if phase == Phase.SKYDIVE and global_position.y <= 24.0:
			set_phase(Phase.PARACHUTE)
		elif is_on_floor() or global_position.y <= 0.15:
			global_position.y = maxf(0.0, global_position.y)
			velocity = Vector3.ZERO
			set_phase(Phase.GROUND)
		_update_pose_lod(delta, cam_pos, frame_idx, 0.0, false)
		return

	# WARMUP or GROUND Movement + Gravity + Jump
	if not is_on_floor():
		velocity.y -= 24.0 * delta
	elif want_jump:
		velocity.y = 8.4

	var fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = Vector3(-cos(yaw), 0.0, sin(yaw))
	var move_world: Vector3 = fwd * move_input.y + right * move_input.x
	if move_world.length_squared() > 1.0:
		move_world = move_world.normalized()
	var sprint_spd: float = 7.4 if is_player else 5.8
	if char_id == "jorina" and is_player:
		sprint_spd = 8.2  # Urban Dash skill!
	velocity.x = move_world.x * sprint_spd
	velocity.z = move_world.z * sprint_spd
	move_and_slide()

	if want_fire and fire_cd <= 0.0 and reload_timer <= 0.0:
		_perform_fire(space_state, all_actors)

	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	_update_pose_lod(delta, cam_pos, frame_idx, h_spd, is_on_floor())


func _update_pose_lod(_delta: float, cam_pos: Vector3, frame_idx: int, h_spd: float, grounded: bool) -> void:
	if _skeleton == null:
		return
	var dist: float = global_position.distance_to(cam_pos)
	if not is_player:
		if dist > 85.0:
			return
		elif dist > 38.0 and ((frame_idx + actor_id) % 4) != 0:
			return
		elif dist > 18.0 and ((frame_idx + actor_id) % 2) != 0:
			return

	var is_sky: bool = (phase == Phase.SKYDIVE or phase == Phase.PARACHUTE)
	HumanoidPoser.pose_combat_character(
		_skeleton,
		_bones,
		_pivot,
		_gun_socket,
		weapon_id,
		anim_time,
		h_spd,
		grounded,
		aim_pitch,
		fire_pulse,
		is_sky,
		phase == Phase.PARACHUTE
	)


func _perform_fire(space_state: PhysicsDirectSpaceState3D, all_actors: Array) -> void:
	var st: Dictionary = WEAPON_STATS[weapon_id]
	var is_melee: bool = bool(st["melee"])
	if not is_melee:
		if ammo_in_mag <= 0:
			if reserve_ammo > 0:
				start_reload()
				return
			# Out of gun ammo -> automatically fight with hands / knife / jharu!
			equip_weapon(melee_weapon_id)
			st = WEAPON_STATS[weapon_id]
			is_melee = true
		else:
			ammo_in_mag -= 1
			if ammo_in_mag <= 0 and reserve_ammo > 0:
				start_reload()

	fire_cd = float(st["cd"])
	fire_pulse = 1.0
	if is_player:
		GameState.play_sfx(self, str(st.get("sfx", "gun")))

	var muzzle: Vector3 = global_position + Vector3(0.0, 1.38, 0.0)
	var aim_dir: Vector3 = Vector3(sin(yaw) * cos(aim_pitch), sin(aim_pitch), cos(yaw) * cos(aim_pitch)).normalized()

	if is_melee:
		# Jharu close-range melee sweep!
		var best_victim: FighterActor = null
		var best_d: float = float(st["rng"])
		for a in all_actors:
			if a == self or not (a is FighterActor):
				continue
			var fa := a as FighterActor
			if fa.phase != Phase.GROUND and fa.phase != Phase.WARMUP:
				continue
			var diff: Vector3 = fa.global_position - global_position
			var d: float = diff.length()
			if d < best_d and diff.normalized().dot(aim_dir) > 0.25:
				best_d = d
				best_victim = fa
		shot_fired.emit(self, muzzle, muzzle + aim_dir * 2.2, best_victim != null)
		if best_victim != null:
			best_victim.take_damage(float(st["dmg"]), self, str(st["name"]))
		return

	var rng_len: float = float(st["rng"])
	var spread: float = float(st["spread"])
	var pellets: int = int(st["pellets"])
	for _p in pellets:
		var dir: Vector3 = (aim_dir + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		var end_pt: Vector3 = muzzle + dir * rng_len
		var qp := PhysicsRayQueryParameters3D.create(muzzle, end_pt)
		qp.exclude = [get_rid()]
		var hit: Dictionary = space_state.intersect_ray(qp)
		var hit_pt: Vector3 = end_pt
		var hit_enemy: bool = false
		if not hit.is_empty():
			hit_pt = hit["position"] as Vector3
			var col: Object = hit.get("collider")
			if col is FighterActor:
				var target := col as FighterActor
				if target.phase == Phase.GROUND or target.phase == Phase.WARMUP:
					hit_enemy = true
					target.take_damage(float(st["dmg"]), self, str(st["name"]))
		shot_fired.emit(self, muzzle, hit_pt, hit_enemy)


func take_damage(amount: float, attacker: FighterActor, weapon_used: String) -> void:
	if phase == Phase.DEAD:
		return
	if phase == Phase.WARMUP:
		# Practice hit reaction without elimination during the 10-second Warmup Island!
		fire_pulse = 0.4
		return
	var dmg: float = amount
	if armor > 0.0:
		var absorbed: float = minf(armor, dmg * 0.45)
		armor -= absorbed
		dmg -= absorbed
	hp -= dmg
	if hp <= 0.0:
		hp = 0.0
		set_phase(Phase.DEAD)
		if attacker != null and attacker != self:
			attacker.kills += 1
		eliminated.emit(self, attacker, weapon_used)
