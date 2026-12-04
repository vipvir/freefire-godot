class_name FighterActor
extends CharacterBody3D

signal eliminated(victim: FighterActor, killer: FighterActor, weapon_used: String)
signal shot_fired(shooter: FighterActor, muzzle_pos: Vector3, hit_pos: Vector3, did_hit: bool, dmg_dealt: float, is_hs: bool, show_flash: bool)
signal melee_swung(attacker: FighterActor, origin: Vector3, dir: Vector3, weapon_id: String, did_hit: bool, dmg_dealt: float)
signal hit_taken(victim: FighterActor, attacker: FighterActor, dmg_dealt: float)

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
static var _shadow_mat: StandardMaterial3D = null
static var _shadow_mesh: QuadMesh = null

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

# Consumables (Medkit=40%, Steak=100%, Mojo=20%, Tiger/Speed=30%, Herbal Veggie=100% + 60s 50% DMG Guard)
var consumables: Dictionary = {"medkit": 2, "steak": 1, "mojo": 2, "tiger": 2, "herb": 1}
var active_consumable: String = "medkit"

# Tactical Backpack & Gun Attachments
var backpack_items: Array[String] = []
var gun_attachments: Dictionary = {}  # w_id -> {"scope": "", "muzzle": "", "grip": "", "mag": "", "stock": ""}
var active_vehicle: VehicleActor = null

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
var aim_ray_origin: Vector3 = Vector3.ZERO
var aim_ray_dir: Vector3 = Vector3.FORWARD
var has_aim_target: bool = false
var is_scoped: bool = false
var is_crouching: bool = false
var is_swimming: bool = false
var gun_skin_id: String = "skin_default"
var crouch_blend: float = 0.0
var dead_anim_t: float = 0.0
var spawn_protect_t: float = 0.0
var _coyote_t: float = 0.0
var _last_move_input := Vector2.ZERO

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
var bot_poi_goal: Vector3 = Vector3.ZERO
var bot_roam_t: float = 0.0
var bot_drive_veh: VehicleActor = null

var _pivot: Node3D = null
var _model_root: Node3D = null
var _skeleton: Skeleton3D = null
var _bones: Dictionary = {}
var _gun_socket: Node3D = null
var _gun_node: Node3D = null
var _parachute_node: Node3D = null
var _name_label: Label3D = null
var _col_cs: CollisionShape3D = null
var _cap_shape: CapsuleShape3D = null
var _shadow_disc: MeshInstance3D = null


func setup(p_id: int, p_name: String, p_is_player: bool, p_char_id: String, p_weapon: String, p_katana: String = "katana_0", p_bomb: String = "bomb_frag") -> void:
	actor_id = p_id
	actor_name = p_name
	is_player = p_is_player
	char_id = p_char_id
	gun_skin_id = GameState.selected_gun_skin if is_player else "skin_default"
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
	_col_cs = CollisionShape3D.new()
	_cap_shape = CapsuleShape3D.new()
	_cap_shape.radius = 0.36
	_cap_shape.height = 1.72
	_col_cs.shape = _cap_shape
	_col_cs.position = Vector3(0.0, 0.86, 0.0)
	add_child(_col_cs)

	# Soft Grounded Contact Shadow Disc under feet (anchors fighters smoothly at all distances)
	if _shadow_mat == null:
		_shadow_mat = _build_contact_shadow_mat()
	if _shadow_mesh == null:
		_shadow_mesh = QuadMesh.new()
		_shadow_mesh.size = Vector2(1.05, 1.05)
	_shadow_disc = MeshInstance3D.new()
	_shadow_disc.mesh = _shadow_mesh
	_shadow_disc.material_override = _shadow_mat
	_shadow_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shadow_disc.visibility_range_end = 70.0
	_shadow_disc.rotation.x = -PI * 0.5
	_shadow_disc.position = Vector3(0.0, 0.025, 0.0)
	add_child(_shadow_disc)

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


func _build_contact_shadow_mat() -> StandardMaterial3D:
	var sz := 64
	var d := PackedByteArray()
	d.resize(sz * sz * 4)
	for y in sz:
		for x in sz:
			var dx: float = (float(x) + 0.5) / float(sz) * 2.0 - 1.0
			var dy: float = (float(y) + 0.5) / float(sz) * 2.0 - 1.0
			var r2: float = dx * dx + dy * dy
			var alpha: float = clampf((1.0 - r2) * (1.0 - r2), 0.0, 1.0) * 0.44
			var idx: int = (y * sz + x) * 4
			d[idx] = 10; d[idx + 1] = 12; d[idx + 2] = 16
			d[idx + 3] = clampi(int(alpha * 255.0), 0, 255)
	var img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, d)
	var tex := ImageTexture.create_from_image(img)
	var m := StandardMaterial3D.new()
	m.albedo_texture = tex
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.no_depth_test = false
	return m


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
	if is_player:
		HumanoidPoser.apply_outfit_to_model(_model_root, GameState.selected_outfit)
	_skeleton = HumanoidPoser.find_skeleton(_model_root)
	_bones = HumanoidPoser.cache_bones(_skeleton, _model_root)
	if is_player and _skeleton != null:
		HumanoidPoser.attach_cosmetic_gear(_skeleton, _bones, _pivot, GameState.selected_headgear, GameState.selected_backpack)


func _enhance_combat_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		# Skinned character shadows are the single most expensive thing in a 50-actor
		# scene; the contact-shadow disc already grounds every fighter.
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visibility_range_end = 220.0 if is_player else 105.0
		mi.visibility_range_end_margin = 12.0
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var dup := m.duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
					dup.rim_enabled = is_player or int(GameState.settings.get("quality", 0)) >= 1
					dup.rim = 0.24 if is_player else 0.12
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


func get_weapon_atts(w_id: String = "") -> Dictionary:
	var k: String = weapon_id if w_id == "" else w_id
	if not gun_attachments.has(k):
		gun_attachments[k] = {"scope": "", "muzzle": "", "grip": "", "mag": "", "stock": ""}
	return gun_attachments[k] as Dictionary


func get_effective_mag(w_id: String = "") -> int:
	var k: String = weapon_id if w_id == "" else w_id
	var st: Dictionary = ArmoryDB.get_weapon(k)
	var base_mag: int = int(st.get("mag", 0))
	if bool(st.get("melee", false)):
		return base_mag
	var atts := get_weapon_atts(k)
	var mag_id: String = str(atts.get("mag", ""))
	if mag_id != "":
		var sp := ArmoryDB.get_attachment(mag_id)
		return int(round(float(base_mag) * float(sp.get("mag_mult", 1.0))))
	return base_mag


func get_effective_scope_fov() -> float:
	var atts := get_weapon_atts(weapon_id)
	var sc_id: String = str(atts.get("scope", ""))
	if sc_id != "":
		return float(ArmoryDB.get_attachment(sc_id).get("fov", 32.0))
	return 32.0


func get_effective_scope_sens_mult() -> float:
	var atts := get_weapon_atts(weapon_id)
	var sc_id: String = str(atts.get("scope", ""))
	if sc_id != "":
		return float(ArmoryDB.get_attachment(sc_id).get("sens_mult", 1.0))
	return 1.0


func get_effective_scope_name() -> String:
	var atts := get_weapon_atts(weapon_id)
	var sc_id: String = str(atts.get("scope", ""))
	if sc_id != "":
		return str(ArmoryDB.get_attachment(sc_id).get("short", "1X"))
	return "1X"


func get_attachment_recoil_mult() -> float:
	var atts := get_weapon_atts(weapon_id)
	var rm: float = 1.0
	for s in ["muzzle", "grip", "stock"]:
		var aid: String = str(atts.get(s, ""))
		if aid != "":
			rm *= float(ArmoryDB.get_attachment(aid).get("recoil_mult", 1.0))
	return rm


func equip_weapon(w_id: String) -> void:
	if not ArmoryDB.weapons().has(w_id):
		return
	weapon_id = w_id
	var st: Dictionary = ArmoryDB.get_weapon(w_id)
	var emag: int = get_effective_mag(w_id)
	ammo_in_mag = emag if int(st.get("mag", 0)) > 0 else 0
	reload_timer = 0.0
	if _gun_node != null and is_instance_valid(_gun_node):
		_gun_node.queue_free()
		_gun_node = null
	if _gun_socket != null:
		_gun_node = HumanoidPoser.build_normalized_gun(w_id, gun_skin_id)
		_gun_socket.add_child(_gun_node)


func pickup_attachment(att_id: String) -> String:
	var sp := ArmoryDB.get_attachment(att_id)
	if sp.is_empty():
		return ""
	var slot: String = str(sp.get("slot", ""))
	var rank_tbl := {"scope_2x": 2, "scope_4x": 4, "scope_8x": 8}
	var target_guns: Array[String] = []
	for g in [weapon_id, primary_gun, secondary_gun]:
		if g != "" and not bool(ArmoryDB.get_weapon(g).get("melee", false)) and g not in target_guns:
			target_guns.append(g)
	for g in target_guns:
		var atts := get_weapon_atts(g)
		var cur: String = str(atts.get(slot, ""))
		if cur == "":
			atts[slot] = att_id
			if slot == "mag" and g == weapon_id:
				ammo_in_mag = mini(get_effective_mag(g), ammo_in_mag + 6)
			return "Equipped %s on %s" % [str(sp["name"]), str(ArmoryDB.get_weapon(g)["name"])]
		elif slot == "scope" and int(rank_tbl.get(att_id, 0)) > int(rank_tbl.get(cur, 0)):
			atts[slot] = att_id
			if backpack_items.size() < 24:
				backpack_items.append(cur)
			return "Upgraded %s to %s" % [str(ArmoryDB.get_weapon(g)["name"]), str(sp["name"])]
	if backpack_items.size() < 24:
		backpack_items.append(att_id)
		return "Bagged %s" % str(sp["name"])
	return ""


func equip_bag_attachment(idx: int) -> String:
	if idx < 0 or idx >= backpack_items.size():
		return ""
	var att_id: String = backpack_items[idx]
	var sp := ArmoryDB.get_attachment(att_id)
	if sp.is_empty():
		return ""
	var target_gun: String = weapon_id
	if target_gun == "" or bool(ArmoryDB.get_weapon(target_gun).get("melee", false)):
		target_gun = primary_gun if primary_gun != "" else secondary_gun
	if target_gun == "":
		return "Equip a gun first!"
	var slot: String = str(sp.get("slot", ""))
	var atts := get_weapon_atts(target_gun)
	var old_id: String = str(atts.get(slot, ""))
	atts[slot] = att_id
	backpack_items.remove_at(idx)
	if old_id != "":
		backpack_items.append(old_id)
	if slot == "mag" and target_gun == weapon_id:
		ammo_in_mag = mini(ammo_in_mag, get_effective_mag(target_gun))
	return "Equipped %s on %s" % [str(sp["name"]), str(ArmoryDB.get_weapon(target_gun)["name"])]


func enter_vehicle(v: VehicleActor) -> void:
	if v == null or v.is_wreck or v.driver != null:
		return
	active_vehicle = v
	v.driver = self
	is_crouching = false
	collision_layer = 0
	if _shadow_disc != null:
		_shadow_disc.visible = false
	if _pivot != null:
		_pivot.visible = (v.kind == "bike" or v.kind == "cng")


func exit_vehicle() -> void:
	if active_vehicle == null:
		return
	var v: VehicleActor = active_vehicle
	var out_pos: Vector3 = v.get_exit_position()
	v.driver = null
	active_vehicle = null
	global_position = out_pos
	velocity = Vector3.ZERO
	collision_layer = 1
	if _pivot != null:
		_pivot.visible = true
	if _shadow_disc != null:
		_shadow_disc.visible = true


func prepare_drop_loadout(lobby_weapon: String, selected_katana: String = "katana_0") -> void:
	# Drop empty-handed of firearms like BR: fight with Hands, Knife, Jharu, or Katana until looting a gun!
	primary_gun = ""
	secondary_gun = ""
	reserve_ammo = 0
	gun_attachments.clear()
	backpack_items.clear()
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
	var mag_sz: int = get_effective_mag(weapon_id)
	if bool(st.get("melee", false)) or ammo_in_mag >= mag_sz or reserve_ammo <= 0 or reload_timer > 0.0:
		return
	reload_timer = 1.45
	if is_player:
		GameState.play_sfx(self, "reload")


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
	is_crouching = false
	if active_vehicle != null and new_phase == Phase.DEAD:
		exit_vehicle()
	if new_phase == Phase.DEAD:
		collision_layer = 0
		dead_anim_t = 0.65
		if _name_label != null:
			_name_label.visible = false
		if _shadow_disc != null:
			_shadow_disc.visible = false
		set_physics_process(false)
		return
	visible = (new_phase != Phase.PLANE)
	collision_layer = 1 if visible else 0
	if _shadow_disc != null:
		_shadow_disc.visible = visible
	if _pivot != null:
		_pivot.rotation.x = 0.0
		_pivot.position.y = 0.0
	if new_phase == Phase.GROUND:
		spawn_protect_t = 4.5 if is_player else 1.2
		bot_pause_t = randf_range(1.0, 2.5) if not is_player else 0.0
		bot_target = null
	if _parachute_node != null:
		_parachute_node.visible = (new_phase == Phase.PARACHUTE)


func step_collapse(dt: float) -> void:
	if phase != Phase.DEAD or dead_anim_t <= 0.0:
		return
	dead_anim_t = maxf(0.0, dead_anim_t - dt)
	var frac: float = clampf(1.0 - (dead_anim_t / 0.65), 0.0, 1.0)
	var fall: float = minf(1.0, frac * 1.9)
	if _pivot != null:
		_pivot.rotation.x = lerpf(0.0, -1.42, fall * fall)
		_pivot.position.y = lerpf(0.0, 0.22, fall)
	if dead_anim_t <= 0.0:
		visible = false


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
			var mag_sz: int = get_effective_mag(weapon_id)
			var need: int = mini(mag_sz - ammo_in_mag, reserve_ammo)
			ammo_in_mag += need
			reserve_ammo -= need

	_pivot.rotation.y = yaw

	if active_vehicle != null:
		if not is_instance_valid(active_vehicle) or active_vehicle.is_wreck:
			exit_vehicle()
		else:
			global_position = active_vehicle.get_seat_position()
			_pivot.rotation.y = active_vehicle.yaw
			_update_pose_lod(delta, cam_pos, frame_idx, 0.0, true, true)
			return

	if phase == Phase.SKYDIVE or phase == Phase.PARACHUTE:
		var fwd_dir := Vector3(sin(yaw), 0.0, cos(yaw))
		var right_dir := Vector3(-cos(yaw), 0.0, sin(yaw))
		var steer: Vector3 = fwd_dir * clampf(move_input.y, -1.0, 1.0) + right_dir * clampf(move_input.x, -1.0, 1.0)
		var h_speed: float = 11.5 if phase == Phase.SKYDIVE else 9.6
		var v_fall: float = -16.5 if phase == Phase.SKYDIVE else -7.2
		velocity = Vector3(steer.x * h_speed + fwd_dir.x * 2.8, v_fall, steer.z * h_speed + fwd_dir.z * 2.8)
		move_and_slide()
		if _shadow_disc != null:
			_shadow_disc.visible = false
		var g_h: float = KeraniganjMap.get_terrain_height(global_position.x, global_position.z)
		if phase == Phase.SKYDIVE and global_position.y <= g_h + 26.0:
			set_phase(Phase.PARACHUTE)
		elif is_on_floor() or global_position.y <= g_h + 0.20:
			global_position.y = maxf(g_h, global_position.y)
			velocity = Vector3.ZERO
			set_phase(Phase.GROUND)
		_update_pose_lod(delta, cam_pos, frame_idx, 0.0, false)
		return

	# River & Lake Swimming Check + Grounded Gravity / Coyote Jump
	var th_pre: float = KeraniganjMap.get_terrain_height(global_position.x, global_position.z)
	var on_bridge: bool = is_on_floor() and global_position.y > KeraniganjMap.WATER_LEVEL + 0.15
	is_swimming = (phase == Phase.GROUND) and (th_pre < KeraniganjMap.WATER_LEVEL - 0.85) and (global_position.y <= KeraniganjMap.WATER_LEVEL + 0.05) and (not on_bridge)
	if is_on_floor():
		_coyote_t = 0.13
	elif _coyote_t > 0.0:
		_coyote_t = maxf(0.0, _coyote_t - delta)

	if is_swimming:
		is_crouching = false
		velocity.y = 0.0
	elif not is_on_floor():
		velocity.y -= 18.5 * delta
		is_crouching = false
	if (is_on_floor() or _coyote_t > 0.0) and want_jump and not is_swimming and stun_t <= 0.0:
		is_crouching = false
		_coyote_t = 0.0
		velocity.y = 7.4

	crouch_blend = lerpf(crouch_blend, 1.0 if is_crouching else 0.0, minf(1.0, delta * 14.0))
	if _cap_shape != null and _col_cs != null:
		var h_col: float = lerpf(1.72, 1.18, crouch_blend)
		_cap_shape.height = h_col
		_col_cs.position.y = h_col * 0.5

	var eff_in: Vector2 = Vector2.ZERO if stun_t > 0.0 else move_input
	_last_move_input = eff_in
	var fwd: Vector3 = Vector3(sin(yaw), 0.0, cos(yaw))
	var right: Vector3 = Vector3(-cos(yaw), 0.0, sin(yaw))
	var move_world: Vector3 = fwd * eff_in.y + right * eff_in.x
	var in_mag: float = minf(1.0, eff_in.length())
	if move_world.length_squared() > 1.0:
		move_world = move_world.normalized()
	var is_melee_spd: bool = bool(ArmoryDB.get_weapon(weapon_id).get("melee", false))
	var base_spd: float = (6.3 if char_id == "jorina" else 5.8) if is_player else 4.1
	if is_melee_spd and not is_crouching and not is_scoped:
		base_spd *= 1.12  # Free Fire tactical sprint bonus with Fists / Katana / Jharu!
	if is_swimming:
		base_spd = 4.0 if is_player else 3.3
	elif is_crouching:
		base_spd *= 0.56
	elif is_scoped and is_player:
		base_spd *= 0.68
	var target_spd: float = base_spd * (0.45 + 0.55 * in_mag) if in_mag > 0.02 else 0.0
	var acc: float = minf(1.0, delta * (10.0 if is_swimming else (18.0 if in_mag > 0.05 else 14.0)))
	velocity.x = lerpf(velocity.x, move_world.x * target_spd, acc)
	velocity.z = lerpf(velocity.z, move_world.z * target_spd, acc)
	move_and_slide()

	var th_g: float = KeraniganjMap.get_terrain_height(global_position.x, global_position.z)
	if is_swimming:
		var swim_y: float = KeraniganjMap.WATER_LEVEL - 1.12
		global_position.y = lerpf(global_position.y, swim_y, minf(1.0, delta * 9.0))
	elif global_position.y < th_g:
		global_position.y = th_g
		if velocity.y < 0.0:
			velocity.y = 0.0

	if _gun_socket != null:
		_gun_socket.visible = not is_swimming
	if _shadow_disc != null:
		_shadow_disc.visible = not is_swimming
		if not is_swimming:
			var h_off: float = maxf(0.0, global_position.y - th_g)
			var sc_s: float = clampf(1.0 - h_off * 0.14, 0.35, 1.0)
			_shadow_disc.scale = Vector3.ONE * sc_s
			_shadow_disc.position.y = 0.03 - minf(h_off, 0.6)

	if _model_root != null:
		var bank: float = clampf(-eff_in.x * 0.045, -0.05, 0.05) * (1.0 - crouch_blend * 0.5)
		_model_root.rotation.z = lerpf(_model_root.rotation.z, bank, minf(1.0, delta * 10.0))

	if want_fire and not is_swimming and stun_t <= 0.0 and fire_cd <= 0.0 and reload_timer <= 0.0:
		_perform_fire(space_state, all_actors)

	var h_spd: float = Vector2(velocity.x, velocity.z).length()
	_update_pose_lod(delta, cam_pos, frame_idx, h_spd, is_on_floor())


func _update_pose_lod(_delta: float, cam_pos: Vector3, frame_idx: int, h_spd: float, grounded: bool, driving: bool = false) -> void:
	if _skeleton == null:
		return
	var dist: float = global_position.distance_to(cam_pos)
	if not is_player:
		if dist > 38.0:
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
		phase == Phase.PARACHUTE,
		crouch_blend,
		reload_timer,
		is_swimming,
		driving,
		_last_move_input,
		is_scoped
	)


func _get_muzzle_tip(aim_dir: Vector3, st: Dictionary) -> Vector3:
	var right := Vector3(-cos(yaw), 0.0, sin(yaw))
	var gun_len: float = clampf(float(st.get("len", 0.45)), 0.30, 0.90)
	return global_position + Vector3(0.0, lerpf(1.35, 0.96, crouch_blend), 0.0) + right * 0.22 + aim_dir * (gun_len * 0.85)


func _ray_sphere_dist(ro: Vector3, rd: Vector3, center: Vector3, radius: float) -> float:
	var oc: Vector3 = ro - center
	var b: float = oc.dot(rd)
	var c: float = oc.dot(oc) - radius * radius
	var disc: float = b * b - c
	if disc < 0.0:
		return -1.0
	var t: float = -b - sqrt(disc)
	return t if t > 0.0 else (-b + sqrt(disc) if (-b + sqrt(disc)) > 0.0 else -1.0)


func _trace_player_bullet(ray_o: Vector3, dir: Vector3, rng_len: float, muzzle: Vector3, space_state: PhysicsDirectSpaceState3D, all_actors: Array) -> Dictionary:
	# 1. Check wall/cover distance along camera crosshair ray first
	var end_pt: Vector3 = ray_o + dir * rng_len
	var qp := PhysicsRayQueryParameters3D.create(ray_o, end_pt)
	qp.exclude = [get_rid()]
	var hit: Dictionary = space_state.intersect_ray(qp)
	var hit_pt: Vector3 = end_pt
	var best_t: float = rng_len
	var best_target: FighterActor = null
	var best_is_hs: bool = false
	var best_zone_mult: float = 1.0

	if not hit.is_empty():
		var col: Object = hit.get("collider")
		var hp_pos: Vector3 = hit["position"] as Vector3
		var ray_t: float = ray_o.distance_to(hp_pos)
		if col is FighterActor:
			var t_actor := col as FighterActor
			if (t_actor.phase == Phase.GROUND or t_actor.phase == Phase.WARMUP) and t_actor.spawn_protect_t <= 0.0:
				best_t = ray_t
				best_target = t_actor
				hit_pt = hp_pos
				var ly: float = hp_pos.y - t_actor.global_position.y
				var hs_y: float = lerpf(1.34, 0.94, t_actor.crouch_blend)
				var leg_y: float = lerpf(0.76, 0.48, t_actor.crouch_blend)
				if ly >= hs_y:
					best_is_hs = true
				elif ly < leg_y:
					best_zone_mult = 0.78
		else:
			best_t = ray_t
			hit_pt = hp_pos
			if col is StaticBody3D and (col as Node).has_meta("gloo_shield"):
				return {"target": null, "hit_pt": hp_pos, "is_hs": false, "zone_mult": 1.0, "dist": ray_t, "gloo": col}
			if col is VehicleActor:
				return {"target": null, "hit_pt": hp_pos, "is_hs": false, "zone_mult": 1.0, "dist": ray_t, "vehicle": col}

	# 2. Precise Head-Sphere + Upper-Torso refinement so edges of head don't clip off capsule curve
	var wall_limit: float = best_t if best_target == null else best_t + 0.35
	for a in all_actors:
		if a == self or not (a is FighterActor):
			continue
		var fa := a as FighterActor
		if (fa.phase != Phase.GROUND and fa.phase != Phase.WARMUP) or fa.spawn_protect_t > 0.0:
			continue
		var head_c: Vector3 = fa.global_position + Vector3(0.0, lerpf(1.50, 1.04, fa.crouch_blend), 0.0)
		var th: float = _ray_sphere_dist(ray_o, dir, head_c, 0.25)
		if th > 0.4 and th <= wall_limit:
			var cand_pt: Vector3 = ray_o + dir * th
			var los_q := PhysicsRayQueryParameters3D.create(muzzle, cand_pt)
			los_q.exclude = [get_rid()]
			var los_h: Dictionary = space_state.intersect_ray(los_q)
			if los_h.is_empty() or los_h.get("collider") == fa:
				wall_limit = th
				best_t = th
				best_target = fa
				best_is_hs = true
				best_zone_mult = 1.0
				hit_pt = cand_pt

	# 3. Verify muzzle-to-target wall LOS when hitting via camera ray
	if best_target != null and not best_is_hs:
		var m_q := PhysicsRayQueryParameters3D.create(muzzle, hit_pt)
		m_q.exclude = [get_rid()]
		var m_h: Dictionary = space_state.intersect_ray(m_q)
		if not m_h.is_empty() and m_h.get("collider") != best_target:
			hit_pt = m_h["position"] as Vector3
			best_target = null

	return {"target": best_target, "hit_pt": hit_pt, "is_hs": best_is_hs, "zone_mult": best_zone_mult, "dist": best_t}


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
		var cat: String = str(st.get("cat", ""))
		var sfx_k: String = str(st.get("sfx", "gun"))
		if sfx_k == "gun":
			if cat == "SNIPER" and float(st.get("dmg", 0.0)) >= 65.0: sfx_k = "sniper"
			elif cat == "SHOTGUN": sfx_k = "shotgun"
			elif cat == "SMG": sfx_k = "smg"
			elif cat == "PISTOL": sfx_k = "pistol"
			else: sfx_k = "ar"
		GameState.play_sfx(self, sfx_k)

	var aim_dir: Vector3 = Vector3(sin(yaw) * cos(aim_pitch), sin(aim_pitch), cos(yaw) * cos(aim_pitch)).normalized()
	if is_player and has_aim_target:
		aim_dir = aim_ray_dir.normalized()
	var muzzle: Vector3 = _get_muzzle_tip(aim_dir, st)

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
			var raw_m: float = float(st.get("dmg", 45.0))
			if not is_player:
				raw_m *= 0.28 if best_victim.is_player else 0.55
			m_dmg_dealt = best_victim.take_damage(raw_m, self, str(st["name"]), false)
		melee_swung.emit(self, muzzle, aim_dir, weapon_id, best_victim != null, m_dmg_dealt)
		return

	var rng_len: float = float(st.get("rng", 60.0))
	var spread: float = float(st.get("spread", 0.02))
	var att_dmg_mult: float = 1.0
	if is_player:
		var atts := get_weapon_atts(weapon_id)
		for s_k in ["muzzle", "grip"]:
			var aid: String = str(atts.get(s_k, ""))
			if aid != "":
				var asp := ArmoryDB.get_attachment(aid)
				spread *= float(asp.get("spread_mult", 1.0))
				att_dmg_mult *= float(asp.get("dmg_mult", 1.0))
		if is_scoped:
			spread *= 0.30
		if is_crouching:
			spread *= 0.58
	var bot_bias := Vector3.ZERO
	if not is_player:
		# Fair Battle Royale AI: realistic spray scatter + lag behind moving player
		spread += 0.115
		bot_bias = Vector3(bot_miss_bias.x, bot_miss_bias.y, -bot_miss_bias.x * 0.5)
	var pellets: int = int(st.get("pellets", 1))
	var base_dmg: float = float(st.get("dmg", 25.0)) * att_dmg_mult
	var head_mult: float = float(st.get("head", 2.0)) if is_player else 1.0

	# Aggregate hits per target so multi-pellet shotguns emit one clean damage popup & one muzzle flash!
	var victim_dmg_sum := {}
	for p_i in pellets:
		var sp_x: float = randf_range(-spread, spread)
		var sp_y: float = randf_range(-spread, spread)
		var sp_z: float = randf_range(-spread, spread)
		var hit_pt: Vector3
		var hit_target: FighterActor = null
		var is_hs: bool = false
		var zone_mult: float = 1.0
		var hit_dist: float = rng_len

		if is_player and has_aim_target:
			var cam_dir: Vector3 = (aim_ray_dir + Vector3(sp_x, sp_y, sp_z)).normalized()
			var res: Dictionary = _trace_player_bullet(aim_ray_origin, cam_dir, rng_len, muzzle, space_state, all_actors)
			hit_target = res["target"] as FighterActor
			hit_pt = res["hit_pt"] as Vector3
			is_hs = bool(res["is_hs"])
			zone_mult = float(res["zone_mult"])
			hit_dist = float(res["dist"])
			var gloo_sb: Object = res.get("gloo")
			if gloo_sb is Node:
				(gloo_sb as Node).set_meta("dmg_pending", float((gloo_sb as Node).get_meta("dmg_pending", 0.0)) + base_dmg)
			var veh_obj: Object = res.get("vehicle")
			if veh_obj is VehicleActor:
				var v_dmg: float = (veh_obj as VehicleActor).take_vehicle_damage(base_dmg, self)
				if p_i == 0 or pellets == 1:
					shot_fired.emit(self, muzzle, hit_pt, v_dmg > 0.0, v_dmg, false, p_i == 0)
				continue
		else:
			var dir: Vector3 = (aim_dir + bot_bias + Vector3(sp_x, sp_y, sp_z)).normalized()
			var end_pt: Vector3 = muzzle + dir * rng_len
			var qp := PhysicsRayQueryParameters3D.create(muzzle, end_pt)
			qp.exclude = [get_rid()]
			var hit: Dictionary = space_state.intersect_ray(qp)
			hit_pt = end_pt
			if not hit.is_empty():
				hit_pt = hit["position"] as Vector3
				hit_dist = muzzle.distance_to(hit_pt)
				var col: Object = hit.get("collider")
				if col is FighterActor:
					var target := col as FighterActor
					if (target.phase == Phase.GROUND or target.phase == Phase.WARMUP) and target.spawn_protect_t <= 0.0:
						hit_target = target
				elif col is VehicleActor:
					var v_bot_dmg: float = base_dmg * 0.42
					(col as VehicleActor).take_vehicle_damage(v_bot_dmg, self)

		if hit_target != null:
			var power_scale: float = 1.0 if is_player else (0.22 if hit_target.is_player else 0.55)
			var dist_falloff: float = 1.0
			if hit_dist > rng_len * 0.55:
				dist_falloff = clampf(1.0 - ((hit_dist - rng_len * 0.55) / maxf(1.0, rng_len * 0.45)) * 0.35, 0.65, 1.0)
			var raw_dmg: float = base_dmg * power_scale * dist_falloff * (head_mult if is_hs else zone_mult)
			var actual_dmg: float = hit_target.take_damage(raw_dmg, self, str(st["name"]) + (" [HEADSHOT]" if is_hs else ""), is_hs)
			var tid: int = hit_target.get_instance_id()
			if not victim_dmg_sum.has(tid):
				victim_dmg_sum[tid] = {"dmg": 0.0, "hs": false, "pos": hit_pt}
			victim_dmg_sum[tid]["dmg"] = float(victim_dmg_sum[tid]["dmg"]) + actual_dmg
			if is_hs:
				victim_dmg_sum[tid]["hs"] = true
				victim_dmg_sum[tid]["pos"] = hit_pt
			if pellets == 1:
				shot_fired.emit(self, muzzle, hit_pt, true, actual_dmg, is_hs, p_i == 0)
		else:
			if pellets == 1 or p_i == 0:
				shot_fired.emit(self, muzzle, hit_pt, false, 0.0, false, p_i == 0)

	if pellets > 1:
		var emitted_flash: bool = false
		for tid in victim_dmg_sum.keys():
			var rec: Dictionary = victim_dmg_sum[tid]
			shot_fired.emit(self, muzzle, rec["pos"] as Vector3, true, float(rec["dmg"]), bool(rec["hs"]), not emitted_flash)
			emitted_flash = true


func take_damage(amount: float, attacker: FighterActor, weapon_used: String, is_hs: bool = false) -> float:
	if phase == Phase.DEAD or spawn_protect_t > 0.0:
		return 0.0
	if phase == Phase.WARMUP:
		fire_pulse = 0.4
		return amount
	var dmg: float = amount
	# Herbal Gaja Sabzi buff: 50% Damage Reduction from ANY damage source for 60s!
	if dmg_reduction_t > 0.0:
		dmg *= 0.50
	if armor > 0.0 and not is_hs:
		var absorbed: float = minf(armor, dmg * 0.36)
		armor -= absorbed
		dmg -= absorbed
	hp -= dmg
	if dmg > 0.5:
		hit_taken.emit(self, attacker, dmg)
	if hp <= 0.0:
		hp = 0.0
		set_phase(Phase.DEAD)
		if attacker != null and attacker != self:
			attacker.kills += 1
		eliminated.emit(self, attacker, weapon_used)
	return dmg
