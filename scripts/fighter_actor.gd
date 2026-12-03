class_name FighterActor
extends CharacterBody3D

signal eliminated(victim: FighterActor, killer: FighterActor, weapon_used: String)
signal shot_fired(shooter: FighterActor, origin: Vector3, hit_pos: Vector3, did_hit: bool, dmg_dealt: float, is_hs: bool)
signal melee_swung(attacker: FighterActor, origin: Vector3, dir: Vector3, weapon_id: String, did_hit: bool, dmg_dealt: float)

enum Phase { WARMUP, PLANE, SKYDIVE, PARACHUTE, GROUND, DEAD }

const MELEE_BASE := ["fists", "knife", "jharu"]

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

var hp: float = ArmoryDB.MAX_HP
var max_hp: float = ArmoryDB.MAX_HP
var armor: float = 0.0
var dmg_reduction_t: float = 0.0
var stun_t: float = 0.0
var smoke_hidden: bool = false

# Consumables (Steak=100%, Mojo=20%, Tiger/Speed=30%, Herbal Veggie=100% + 60s 50% DMG Guard)
var consumables: Dictionary = {"steak": 1, "mojo": 2, "tiger": 2, "herb": 1}
var active_consumable: String = "mojo"

# Throwables & Gloo Walls
var bomb_bag: Dictionary = {"bomb_frag": 2, "bomb_acid": 1, "bomb_flash": 1, "bomb_smoke": 1}
var active_bomb: String = "bomb_frag"
var shields: int = 2
var bomb_cd: float = 0.0
var shield_cd: float = 0.0
var kills: int = 0

var weapon_id: String = "fists"
var primary_gun: String = ""
var secondary_gun: String = ""
var melee_weapon_id: String = "fists"
var katana_style_id: String = "katana_0"
var backup_weapon_id: String = "fists"
var ammo_in_mag: int = 0
var reserve_ammo: int = 120
var fire_cd: float = 0.0
var reload_timer: float = 0.0
var fire_pulse: float = 0.0
var aim_pitch: float = 0.0
var yaw: float = 0.0
var aim_world_target: Vector3 = Vector3.ZERO
var has_aim_target: bool = false
var spawn_protect_t: float = 0.0

var anim_time: float = 0.0
var eject_delay: float = 2.0
var drop_target: Vector3 = Vector3.ZERO
var bot_strafe_dir: float = 1.0
var bot_think_t: float = 0.0
var bot_goal: Vector3 = Vector3.ZERO
var bot_jump_t: float = 1.5
var bot_target: FighterActor = null
var bot_react_t: float = 0.0
var bot_burst_shots: int = 0
var bot_pause_t: float = 0.0
var bot_aim_yaw: float = 0.0
var bot_miss_bias := Vector2.ZERO

var _pivot: Node3D = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _bones: Dictionary = {}
var _gun_socket: Node3D = null
var _gun_node: Node3D = null
var _parachute_node: Node3D = null
var _name_label: Label3D = null


func setup(p_id: int, p_name: String, p_is_player: bool, p_char_id: String, p_weapon: String, p_katana: String = "katana_0", p_bomb: String = "bomb_frag") -> void:
	actor_id = p_id
	actor_name = p_name
	is_player = p_is_player
	char_id = p_char_id
	katana_style_id = p_katana if ArmoryDB.weapons().has(p_katana) else "katana_0"
	active_bomb = p_bomb if p_bomb in ["bomb_frag", "bomb_acid", "bomb_flash", "bomb_smoke"] else "bomb_frag"
	max_hp = ArmoryDB.MAX_HP if is_player else 140.0
	hp = max_hp

	var st: Dictionary = ArmoryDB.get_weapon(p_weapon)
	if bool(st.get("melee", false)):
		melee_weapon_id = p_weapon
		primary_gun = ""
		secondary_gun = ""
		weapon_id = p_weapon
		backup_weapon_id = katana_style_id if p_weapon != katana_style_id else "jharu"
	else:
		primary_gun = p_weapon
		secondary_gun = "usp" if p_weapon != "usp" else "deagle"
		melee_weapon_id = katana_style_id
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
	if not _scene_cache.has(path) and ResourceLoader.exists(path):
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
	_enhance_combat_materials(_model_root)
	_skeleton = HumanoidPoser.find_skeleton(_model_root)
	_bones = HumanoidPoser.cache_bones(_skeleton)


func _enhance_combat_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var dup := m.duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					dup.rim_enabled = true
					dup.rim = 0.24
					dup.rim_tint = 0.45
					mi.set_surface_override_material(si, dup)
	for child in node.get_children():
		_enhance_combat_materials(child)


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
	if not ArmoryDB.weapons().has(w_id):
		return
	weapon_id = w_id
	var st: Dictionary = ArmoryDB.get_weapon(w_id)
	ammo_in_mag = int(st.get("mag", 0))
	reload_timer = 0.0
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
		_gun_node = null
	if _gun_socket != null:
		_gun_node = HumanoidPoser.build_normalized_gun(w_id)
		_gun_socket.add_child(_gun_node)


func prepare_drop_loadout(lobby_weapon: String, selected_katana: String = "katana_0") -> void:
	# Drop empty-handed of firearms like BR: fight with Hands, Knife, Jharu, or Katana until looting a gun!
	primary_gun = ""
	secondary_gun = ""
	reserve_ammo = 0
	katana_style_id = selected_katana if ArmoryDB.weapons().has(selected_katana) else "katana_0"
	var l_st: Dictionary = ArmoryDB.get_weapon(lobby_weapon)
	melee_weapon_id = lobby_weapon if bool(l_st.get("melee", false)) else "fists"
	shields = maxi(shields, 2)
	bomb_bag["bomb_frag"] = maxi(int(bomb_bag.get("bomb_frag", 0)), 2)
	equip_weapon(melee_weapon_id)
	backup_weapon_id = katana_style_id if melee_weapon_id != katana_style_id else "jharu"


func has_any_gun() -> bool:
	return primary_gun != "" or secondary_gun != ""


func _melee_cycle_list() -> Array[String]:
	return ["fists", "knife", "jharu", katana_style_id]


func switch_weapon() -> void:
	var slots: Array[String] = []
	if primary_gun != "":
		slots.append(primary_gun)
	if secondary_gun != "" and secondary_gun != primary_gun:
		slots.append(secondary_gun)
	if slots.is_empty():
		var m_list: Array[String] = _melee_cycle_list()
		var idx: int = m_list.find(weapon_id)
		var next_melee: String = m_list[(idx + 1) % m_list.size()]
		melee_weapon_id = next_melee
		backup_weapon_id = m_list[(idx + 2) % m_list.size()]
		equip_weapon(next_melee)
		return
	slots.append(melee_weapon_id)
	var cur_i: int = slots.find(weapon_id)
	var next_i: int = (cur_i + 1) % slots.size()
	var prev_w: String = weapon_id
	equip_weapon(slots[next_i])
	backup_weapon_id = prev_w


func pickup_weapon(w_id: String) -> String:
	var ws: Dictionary = ArmoryDB.weapons()
	if not ws.has(w_id):
		return ""
	var st: Dictionary = ws[w_id] as Dictionary
	if bool(st.get("melee", false)):
		melee_weapon_id = w_id
		if w_id.begins_with("katana"):
			katana_style_id = w_id
		if not has_any_gun() or bool(ArmoryDB.get_weapon(weapon_id).get("melee", false)):
			equip_weapon(w_id)
		return str(st["name"])
	if w_id == primary_gun or w_id == secondary_gun:
		reserve_ammo += 40
		return "%s +40 AMMO" % str(st["name"])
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
	return str(st["name"])


func start_reload() -> void:
	var st: Dictionary = ArmoryDB.get_weapon(weapon_id)
	var mag_sz: int = int(st.get("mag", 0))
	if bool(st.get("melee", false)) or ammo_in_mag >= mag_sz or reserve_ammo <= 0 or reload_timer > 0.0:
		return
	reload_timer = 1.45


func get_total_bombs() -> int:
	var tot: int = 0
	for k in bomb_bag.keys():
		tot += int(bomb_bag[k])
	return tot


func cycle_bomb_type() -> String:
	var keys := ["bomb_frag", "bomb_acid", "bomb_flash", "bomb_smoke"]
	var i: int = keys.find(active_bomb)
	for step in range(1, keys.size() + 1):
		var cand: String = keys[(i + step) % keys.size()]
		if int(bomb_bag.get(cand, 0)) > 0:
			active_bomb = cand
			return str(ArmoryDB.get_bomb_spec(cand)["name"])
	active_bomb = keys[(i + 1) % keys.size()]
	return str(ArmoryDB.get_bomb_spec(active_bomb)["name"])


func consume_bomb(kind: String = "") -> String:
	var k: String = active_bomb if kind == "" else kind
	if int(bomb_bag.get(k, 0)) <= 0:
		# Fallback to any available bomb in bag
		var found := ""
		for bk in bomb_bag.keys():
			if int(bomb_bag[bk]) > 0:
				found = str(bk)
				break
		if found == "":
			return ""
		k = found
		active_bomb = found
	bomb_bag[k] = int(bomb_bag[k]) - 1
	return k


func consume_item(kind: String) -> String:
	if phase == Phase.DEAD or not ArmoryDB.CONSUMABLES.has(kind):
		return ""
	var cnt: int = int(consumables.get(kind, 0))
	if cnt <= 0:
		return ""
	var spec: Dictionary = ArmoryDB.CONSUMABLES[kind]
	var dr_secs: float = float(spec.get("dr_secs", 0.0))
	if hp >= max_hp and dr_secs <= 0.0:
		return "HP ALREADY FULL!"
	consumables[kind] = cnt - 1
	hp = minf(max_hp, hp + max_hp * float(spec.get("heal_pct", 0.2)))
	if dr_secs > 0.0:
		dmg_reduction_t = maxf(dmg_reduction_t, dr_secs)
		return "%s · FULL HP + 50%% DMG GUARD (60s)" % str(spec["name"])
	return "ATE/DRANK %s (HP %d/%d)" % [str(spec["name"]), int(hp), int(max_hp)]


func use_medkit() -> bool:
	var msg: String = consume_item(active_consumable)
	return msg != "" and not msg.begins_with("HP ALREADY")


func set_phase(new_phase: Phase) -> void:
	phase = new_phase
	visible = (new_phase != Phase.PLANE and new_phase != Phase.DEAD)
	collision_layer = 1 if visible else 0
	if new_phase == Phase.GROUND:
		spawn_protect_t = 4.5 if is_player else 1.2
		bot_pause_t = randf_range(1.0, 2.5) if not is_player else 0.0
		bot_target = null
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
	if spawn_protect_t > 0.0:
		spawn_protect_t = maxf(0.0, spawn_protect_t - delta)
	if bot_react_t > 0.0:
		bot_react_t = maxf(0.0, bot_react_t - delta)
	if bot_pause_t > 0.0:
		bot_pause_t = maxf(0.0, bot_pause_t - delta)
	if dmg_reduction_t > 0.0:
		dmg_reduction_t = maxf(0.0, dmg_reduction_t - delta)
	if stun_t > 0.0:
		stun_t = maxf(0.0, stun_t - delta)
	if fire_pulse > 0.0:
		fire_pulse = maxf(0.0, fire_pulse - delta * 3.4)

	if reload_timer > 0.0:
		reload_timer -= delta
		if reload_timer <= 0.0:
			var mag_sz: int = int(ArmoryDB.get_weapon(weapon_id).get("mag", 0))
			var need: int = mini(mag_sz - ammo_in_mag, reserve_ammo)
			ammo_in_mag += need
			reserve_ammo -= need

	_pivot.rotation.y = yaw

	if phase == Phase.SKYDIVE or phase == Phase.PARACHUTE:
		var fwd_dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var right_dir := Vector3(-cos(yaw), 0.0, sin(yaw))
		var steer: Vector3 = fwd_dir * clampf(move_input.y, -1.0, 1.0) + right_dir * clampf(move_input.x, -1.0, 1.0)
		var h_speed: float = 11.5 if phase == Phase.SKYDIVE else 9.6
		var v_fall: float = -16.5 if phase == Phase.SKYDIVE else -7.2
		velocity = Vector3(steer.x * h_speed + fwd_dir.x * 2.8, v_fall, steer.z * h_speed + fwd_dir.z * 2.8)
		move_and_slide()
		if phase == Phase.SKYDIVE and global_position.y <= 24.0:
			set_phase(Phase.PARACHUTE)
		elif is_on_floor() or global_position.y <= 0.15:
			global_position.y = maxf(0.0, global_position.y)
			velocity = Vector3.ZERO
			set_phase(Phase.GROUND)
		_update_pose_lod(delta, cam_pos, frame_idx, 0.0, false)
		return

	# Normal Grounded Free Fire Physics Speed
	if not is_on_floor():
		velocity.y -= 18.5 * delta
	elif want_jump and stun_t <= 0.0:
		velocity.y = 7.2

	var eff_in: Vector2 = Vector2.ZERO if stun_t > 0.0 else move_input
	var fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = Vector3(-cos(yaw), 0.0, sin(yaw))
	var move_world: Vector3 = fwd * eff_in.y + right * eff_in.x
	if move_world.length_squared() > 1.0:
		move_world = move_world.normalized()
	var sprint_spd: float = 5.4 if is_player else 4.1
	if char_id == "jorina" and is_player:
		sprint_spd = 6.0
	var acc: float = minf(1.0, delta * 15.0)
	velocity.x = lerpf(velocity.x, move_world.x * sprint_spd, acc)
	velocity.z = lerpf(velocity.z, move_world.z * sprint_spd, acc)
	move_and_slide()

	if want_fire and stun_t <= 0.0 and fire_cd <= 0.0 and reload_timer <= 0.0:
		_perform_fire(space_state, all_actors)

	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	_update_pose_lod(delta, cam_pos, frame_idx, h_spd, is_on_floor())


func _update_pose_lod(_delta: float, cam_pos: Vector3, frame_idx: int, h_spd: float, grounded: bool) -> void:
	if _skeleton == null:
		return
	var dist: float = global_position.distance_to(cam_pos)
	if not is_player:
		if dist > 36.0:
			return
		elif dist > 18.0 and ((frame_idx + actor_id) % 4) != 0:
			return
		elif ((frame_idx + actor_id) % 2) != 0:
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
	var st: Dictionary = ArmoryDB.get_weapon(weapon_id)
	var is_melee: bool = bool(st.get("melee", false))
	if not is_melee:
		if ammo_in_mag <= 0:
			if reserve_ammo > 0:
				start_reload()
				return
			equip_weapon(melee_weapon_id)
			st = ArmoryDB.get_weapon(weapon_id)
			is_melee = true
		else:
			ammo_in_mag -= 1
			if ammo_in_mag <= 0 and reserve_ammo > 0:
				start_reload()

	fire_cd = float(st.get("cd", 0.14)) if is_player else maxf(float(st.get("cd", 0.14)) * 1.95, 0.24)
	fire_pulse = 1.0
	if is_player:
		GameState.play_sfx(self, str(st.get("sfx", "gun")))

	var muzzle: Vector3 = global_position + Vector3(0.0, 1.38, 0.0)
	var aim_dir: Vector3 = Vector3(sin(yaw) * cos(aim_pitch), sin(aim_pitch), cos(yaw) * cos(aim_pitch)).normalized()
	if is_player and has_aim_target and muzzle.distance_to(aim_world_target) > 1.2:
		aim_dir = (aim_world_target - muzzle).normalized()

	if is_melee:
		# Strictly melee swing / stick whack / katana slash — ZERO bullets!
		var best_victim: FighterActor = null
		var best_d: float = float(st.get("rng", 3.2))
		for a in all_actors:
			if a == self or not (a is FighterActor):
				continue
			var fa := a as FighterActor
			if (fa.phase != Phase.GROUND and fa.phase != Phase.WARMUP) or fa.spawn_protect_t > 0.0:
				continue
			var diff: Vector3 = fa.global_position - global_position
			var d: float = diff.length()
			if d < best_d and diff.normalized().dot(aim_dir) > 0.12:
				best_d = d
				best_victim = fa
		var m_dmg_dealt: float = 0.0
		if best_victim != null:
			m_dmg_dealt = float(st.get("dmg", 45.0))
			if not is_player:
				m_dmg_dealt *= 0.28 if best_victim.is_player else 0.55
			best_victim.take_damage(m_dmg_dealt, self, str(st["name"]))
		melee_swung.emit(self, muzzle, aim_dir, weapon_id, best_victim != null, m_dmg_dealt)
		return

	var rng_len: float = float(st.get("rng", 60.0))
	var spread: float = float(st.get("spread", 0.02))
	var bot_bias := Vector3.ZERO
	if not is_player:
		# Fair Battle Royale AI: realistic spray scatter + lag behind moving player
		spread += 0.115
		bot_bias = Vector3(bot_miss_bias.x, bot_miss_bias.y, -bot_miss_bias.x * 0.5)
	var pellets: int = int(st.get("pellets", 1))
	var base_dmg: float = float(st.get("dmg", 25.0))
	var head_mult: float = float(st.get("head", 1.8)) if is_player else 1.0
	for _p in pellets:
		var dir: Vector3 = (aim_dir + bot_bias + Vector3(randf_range(-spread, spread), randf_range(-spread, spread), randf_range(-spread, spread))).normalized()
		var end_pt: Vector3 = muzzle + dir * rng_len
		var qp := PhysicsRayQueryParameters3D.create(muzzle, end_pt)
		qp.exclude = [get_rid()]
		var hit: Dictionary = space_state.intersect_ray(qp)
		var hit_pt: Vector3 = end_pt
		var hit_enemy: bool = false
		var final_dmg: float = 0.0
		var is_hs: bool = false
		if not hit.is_empty():
			hit_pt = hit["position"] as Vector3
			var col: Object = hit.get("collider")
			if col is FighterActor:
				var target := col as FighterActor
				if (target.phase == Phase.GROUND or target.phase == Phase.WARMUP) and target.spawn_protect_t <= 0.0:
					hit_enemy = true
					is_hs = is_player and (hit_pt.y >= target.global_position.y + 1.40)
					var power_scale: float = 1.0 if is_player else (0.22 if target.is_player else 0.55)
					final_dmg = base_dmg * power_scale * (head_mult if is_hs else 1.0)
					target.take_damage(final_dmg, self, str(st["name"]) + (" [HEADSHOT]" if is_hs else ""))
		shot_fired.emit(self, muzzle, hit_pt, hit_enemy, final_dmg, is_hs)


func take_damage(amount: float, attacker: FighterActor, weapon_used: String) -> void:
	if phase == Phase.DEAD or spawn_protect_t > 0.0:
		return
	if phase == Phase.WARMUP:
		fire_pulse = 0.4
		return
	var dmg: float = amount
	# Herbal Gaja Sabzi buff: 50% Damage Reduction from ANY damage source for 60s!
	if dmg_reduction_t > 0.0:
		dmg *= 0.50
	if armor > 0.0:
		var absorbed: float = minf(armor, dmg * 0.38)
		armor -= absorbed
		dmg -= absorbed
	hp -= dmg
	if hp <= 0.0:
		hp = 0.0
		set_phase(Phase.DEAD)
		if attacker != null and attacker != self:
			attacker.kills += 1
		eliminated.emit(self, attacker, weapon_used)
