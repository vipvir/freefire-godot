class_name BattleRoyaleManager
extends Node

const ZONE_CENTER := Vector3(-6.0, 0.0, 8.0)
const ZONE_STAGES := [
	{"wait": 24.0, "shrink": 15.0, "radius": 52.0, "dps": 2.5},
	{"wait": 20.0, "shrink": 14.0, "radius": 34.0, "dps": 5.0},
	{"wait": 16.0, "shrink": 12.0, "radius": 20.0, "dps": 8.0},
	{"wait": 12.0, "shrink": 10.0, "radius": 9.0, "dps": 12.0},
]

const WEAPONS := {
	"ak47": {"name": "AK47", "damage": 34.0, "rate": 0.14, "mag": 30, "reserve": 120, "pellets": 1, "spread": 0.018, "range": 85.0, "ads_fov": 42.0, "scope": false},
	"ump": {"name": "UMP", "damage": 22.0, "rate": 0.095, "mag": 30, "reserve": 150, "pellets": 1, "spread": 0.025, "range": 62.0, "ads_fov": 43.0, "scope": false},
	"groza": {"name": "GROZA", "damage": 35.0, "rate": 0.115, "mag": 30, "reserve": 120, "pellets": 1, "spread": 0.014, "range": 92.0, "ads_fov": 41.0, "scope": false},
	"m1887": {"name": "M1887", "damage": 18.0, "rate": 0.55, "mag": 2, "reserve": 24, "pellets": 6, "spread": 0.075, "range": 24.0, "ads_fov": 45.0, "scope": false},
	"kar98k": {"name": "KAR98K", "damage": 96.0, "rate": 0.95, "mag": 5, "reserve": 25, "pellets": 1, "spread": 0.002, "range": 145.0, "ads_fov": 22.0, "scope": true},
	"deagle": {"name": "DEAGLE", "damage": 48.0, "rate": 0.34, "mag": 7, "reserve": 49, "pellets": 1, "spread": 0.012, "range": 55.0, "ads_fov": 44.0, "scope": false},
}
const WEAPON_ORDER := ["ak47", "ump", "groza", "m1887", "kar98k", "deagle"]

var hp: float = 100.0
var max_hp: float = 100.0
var armor: float = 50.0
var medkits: int = 2
var kills: int = 0
var match_ended: bool = false

var _player: Player = null
var _demo_page: Node = null
var _hud: MobileHud = null
var _zone_wall: MeshInstance3D = null

var _weapon_idx: int = 0
var _weapon_state: Dictionary = {}
var _fire_cd: float = 0.0
var _is_aiming: bool = false

var _zone_stage: int = 0
var _zone_timer: float = 24.0
var _zone_shrinking: bool = false
var _zone_radius: float = 52.0
var _zone_start_radius: float = 52.0
var _zone_target_radius: float = 34.0
var _zone_dps_tick: float = 0.0

var _raiders: Array[BrRaider] = []
var _total_starting_enemies: int = 0


func _ready() -> void:
	randomize()
	var root_scene: Node = get_parent()
	_player = root_scene.get_node_or_null("Player") as Player
	_demo_page = root_scene.get_node_or_null("DemoPage")

	for w_id in WEAPON_ORDER:
		var cfg: Dictionary = WEAPONS[w_id]
		_weapon_state[w_id] = {
			"mag": int(cfg["mag"]),
			"reserve": int(cfg["reserve"]),
		}

	_hud = MobileHud.new()
	add_child(_hud)
	_connect_hud()

	if _player != null:
		_player.br_manager = self
		if _player.hero_rig != null:
			_player.hero_rig.set_weapon(get_current_weapon_id())
		for legacy_path in ["PlayerUI/WeaponsUI", "PlayerUI/AimReticle", "PlayerUI/CoinsContainer"]:
			var legacy_ui := _player.get_node_or_null(legacy_path)
			if legacy_ui is Control:
				(legacy_ui as Control).visible = false

	_create_zone_wall()
	call_deferred("_populate_island")


func _unhandled_input(event: InputEvent) -> void:
	if match_ended:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key := event as InputEventKey
		if key.keycode == KEY_R:
			reload_weapon()
		elif key.keycode == KEY_H:
			use_medkit()


func _process(delta: float) -> void:
	if match_ended:
		return

	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)

	_update_zone(delta)
	_sync_hud()


func get_current_weapon_id() -> String:
	return WEAPON_ORDER[_weapon_idx % WEAPON_ORDER.size()]


func set_aim_state(aiming: bool) -> void:
	_is_aiming = aiming
	if _player == null:
		return
	var cam_ctrl: CameraController = _player.get_node_or_null("CameraController") as CameraController
	if cam_ctrl == null:
		return
	var w_id: String = get_current_weapon_id()
	var cfg: Dictionary = WEAPONS[w_id]
	var fov: float = float(cfg["ads_fov"]) if aiming else 62.0
	cam_ctrl.set_target_fov(fov)


func try_fire_weapon() -> bool:
	if match_ended or _player == null or _fire_cd > 0.0:
		return false

	var w_id: String = get_current_weapon_id()
	var cfg: Dictionary = WEAPONS[w_id]
	var st: Dictionary = _weapon_state[w_id]
	var mag: int = int(st["mag"])
	if mag <= 0:
		reload_weapon()
		return false

	st["mag"] = mag - 1
	_fire_cd = float(cfg["rate"])

	var cam_ctrl: CameraController = _player.get_node_or_null("CameraController") as CameraController
	if cam_ctrl == null or cam_ctrl.camera == null:
		return false

	var cam: Camera3D = cam_ctrl.camera
	var origin: Vector3 = cam.global_position + (-cam.global_transform.basis.z * 1.4)
	var forward: Vector3 = -cam.global_transform.basis.z
	var w_range: float = float(cfg["range"])
	var spread: float = float(cfg["spread"]) * (0.35 if _is_aiming else 1.0)
	var pellets: int = int(cfg["pellets"])
	var dmg: float = float(cfg["damage"])
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state

	var muzzle: Vector3 = _player.global_position + Vector3(0.0, 1.38, 0.0) + (-cam.global_transform.basis.z * 0.55)
	var any_hit: bool = false

	for i in pellets:
		var dir: Vector3 = (forward + Vector3(
			randf_range(-spread, spread),
			randf_range(-spread, spread),
			randf_range(-spread, spread)
		)).normalized()
		var end_pos: Vector3 = origin + dir * w_range
		var query := PhysicsRayQueryParameters3D.create(origin, end_pos)
		query.exclude = [_player.get_rid()]
		var result: Dictionary = space.intersect_ray(query)
		var hit_pos: Vector3 = end_pos

		if not result.is_empty():
			hit_pos = result["position"] as Vector3
			var col: Object = result["collider"]
			if col != null and (col is Node) and (col as Node).is_in_group("damageables"):
				var target := col as Node3D
				var is_head: bool = hit_pos.y > target.global_position.y + 1.38
				var final_dmg: float = dmg * (1.75 if is_head else 1.0)
				any_hit = true
				if target.has_method("take_damage"):
					target.call("take_damage", final_dmg, is_head, dir * 10.0)
				elif target.has_method("damage"):
					target.call("damage", hit_pos - target.global_position, dir * 18.0)
					if not (target in _raiders):
						kills += 1
						_hud.show_toast("Bot eliminated!")

		spawn_tracer(muzzle, hit_pos, Color(1.0, 0.88, 0.35))

	if any_hit:
		_hud.flash_hitmarker()
	return true


func reload_weapon() -> void:
	var w_id: String = get_current_weapon_id()
	var cfg: Dictionary = WEAPONS[w_id]
	var st: Dictionary = _weapon_state[w_id]
	var mag_cap: int = int(cfg["mag"])
	var cur_mag: int = int(st["mag"])
	var reserve: int = int(st["reserve"])
	var needed: int = mag_cap - cur_mag
	if needed <= 0 or reserve <= 0:
		return
	var load_amt: int = mini(needed, reserve)
	st["mag"] = cur_mag + load_amt
	st["reserve"] = reserve - load_amt
	_fire_cd = 0.65
	_hud.show_toast("Reloaded %s" % str(cfg["name"]))


func swap_weapon() -> void:
	_weapon_idx = (_weapon_idx + 1) % WEAPON_ORDER.size()
	var w_id: String = get_current_weapon_id()
	if _player != null and _player.hero_rig != null:
		_player.hero_rig.set_weapon(w_id)
	_hud.show_toast("Equipped %s" % str(WEAPONS[w_id]["name"]))


func use_medkit() -> void:
	if match_ended or medkits <= 0 or hp >= max_hp:
		return
	medkits -= 1
	hp = minf(max_hp, hp + 45.0)
	_hud.show_toast("Used Medkit (+45 HP)")


func damage_player(amount: float, _from_pos: Vector3) -> void:
	if match_ended:
		return
	var absorbed: float = minf(armor, amount * 0.5)
	armor = maxf(0.0, armor - absorbed)
	hp = maxf(0.0, hp - (amount - absorbed))
	_hud.flash_damage()
	if hp <= 0.0:
		_finish_match(false)


func spawn_tracer(from_pos: Vector3, to_pos: Vector3, col: Color) -> void:
	var dist: float = from_pos.distance_to(to_pos)
	if dist < 0.2:
		return
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.04, 0.04, dist)
	beam.mesh = box
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = col
	mat.emission_enabled = true
	mat.emission = col
	beam.material_override = mat
	get_parent().add_child(beam)
	beam.global_position = (from_pos + to_pos) * 0.5
	var dir_n: Vector3 = (to_pos - from_pos).normalized()
	var up_vec: Vector3 = Vector3.FORWARD if absf(dir_n.dot(Vector3.UP)) > 0.98 else Vector3.UP
	beam.look_at(to_pos, up_vec)
	var tw := beam.create_tween()
	tw.tween_interval(0.06)
	tw.tween_callback(beam.queue_free)


func _connect_hud() -> void:
	_hud.fire_state_changed.connect(func(held: bool) -> void:
		if _player != null:
			_player.mobile_fire_held = held
	)
	_hud.aim_toggled.connect(func() -> void:
		if _player != null:
			_player.mobile_aim_active = not _player.mobile_aim_active
	)
	_hud.jump_pressed.connect(func() -> void:
		if _player != null:
			_player.queue_mobile_jump()
	)
	_hud.move_vector_changed.connect(func(vec: Vector2) -> void:
		if _player != null:
			_player.mobile_move_vector = vec
	)
	_hud.look_dragged.connect(func(delta_px: Vector2) -> void:
		if _player != null:
			var cam_ctrl := _player.get_node_or_null("CameraController") as CameraController
			if cam_ctrl != null:
				cam_ctrl.add_look_input(-delta_px.x * 0.0045, delta_px.y * 0.0035)
	)
	_hud.reload_pressed.connect(reload_weapon)
	_hud.swap_weapon_pressed.connect(swap_weapon)
	_hud.heal_pressed.connect(use_medkit)
	_hud.cycle_skin_pressed.connect(func() -> void:
		if _player != null and _player.hero_rig != null:
			_player.hero_rig.cycle_skin()
			_hud.show_toast("Hero: %s" % _player.hero_rig.get_skin_label())
	)
	_hud.pause_pressed.connect(func() -> void:
		if _demo_page != null and _demo_page.has_method("pause_demo"):
			_demo_page.call("pause_demo")
	)
	_hud.restart_pressed.connect(func() -> void:
		get_tree().paused = false
		get_tree().reload_current_scene()
	)


func _create_zone_wall() -> void:
	_zone_wall = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 42.0
	cyl.radial_segments = 48
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_zone_wall.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.18, 0.72, 1.0, 0.22)
	_zone_wall.material_override = mat
	get_parent().add_child(_zone_wall)
	_zone_wall.global_position = Vector3(ZONE_CENTER.x, 12.0, ZONE_CENTER.z)
	_zone_wall.scale = Vector3(_zone_radius, 1.0, _zone_radius)


func _update_zone(delta: float) -> void:
	var cfg: Dictionary = ZONE_STAGES[mini(_zone_stage, ZONE_STAGES.size() - 1)]
	_zone_timer -= delta
	if not _zone_shrinking:
		if _zone_timer <= 0.0:
			_zone_shrinking = true
			_zone_timer = float(cfg["shrink"])
			_zone_start_radius = _zone_radius
			_zone_target_radius = float(cfg["radius"]) * 0.65 if _zone_stage < ZONE_STAGES.size() - 1 else 6.0
			_hud.show_toast("Safe Zone is shrinking!")
	else:
		var total_shrink: float = maxf(1.0, float(cfg["shrink"]))
		var progress: float = clampf(1.0 - (_zone_timer / total_shrink), 0.0, 1.0)
		_zone_radius = lerpf(_zone_start_radius, _zone_target_radius, progress)
		if _zone_timer <= 0.0:
			_zone_shrinking = false
			if _zone_stage < ZONE_STAGES.size() - 1:
				_zone_stage += 1
				_zone_timer = float(ZONE_STAGES[_zone_stage]["wait"])
			else:
				_zone_timer = 15.0

	if _zone_wall != null:
		_zone_wall.scale = Vector3(_zone_radius, 1.0, _zone_radius)

	for r in _raiders:
		if is_instance_valid(r):
			r.zone_radius = _zone_radius
			r.zone_center = ZONE_CENTER

	var outside: bool = false
	if _player != null:
		var p_flat := Vector2(_player.global_position.x - ZONE_CENTER.x, _player.global_position.z - ZONE_CENTER.z)
		outside = p_flat.length() > _zone_radius
		if outside:
			_zone_dps_tick += delta
			if _zone_dps_tick >= 0.5:
				_zone_dps_tick = 0.0
				damage_player(float(cfg["dps"]) * 0.5, ZONE_CENTER)

	_hud.update_zone(_zone_stage + 1, ZONE_STAGES.size(), _zone_shrinking, maxf(0.0, _zone_timer), outside)


func _populate_island() -> void:
	_clear_spawn_clutter()

	# Place player cleanly in the open central clearing facing open terrain
	if _player != null:
		var spawn_x: float = -4.0
		var spawn_z: float = 2.0
		var spawn_y: float = _raycast_ground(spawn_x, spawn_z)
		_player.global_position = Vector3(spawn_x, maxf(1.2, spawn_y + 0.25), spawn_z)
		_player.velocity = Vector3.ZERO

	# Spawn 7 Free Fire Raiders grounded via terrain raycasts around the arena (away from spawn)
	var raider_spots := [
		Vector2(-24.0, 14.0),
		Vector2(14.0, 16.0),
		Vector2(12.0, -8.0),
		Vector2(-22.0, -6.0),
		Vector2(-6.0, 30.0),
		Vector2(-32.0, 4.0),
		Vector2(16.0, 28.0),
	]
	for i in raider_spots.size():
		var pt: Vector2 = raider_spots[i]
		var ground_y: float = _raycast_ground(pt.x, pt.y)
		var raider := BrRaider.new()
		raider.setup(self, _player, i)
		raider.zone_center = ZONE_CENTER
		raider.zone_radius = _zone_radius
		get_parent().add_child(raider)
		raider.global_position = Vector3(pt.x, ground_y + 0.15, pt.y)
		raider.eliminated.connect(_on_raider_eliminated)
		_raiders.append(raider)

	_total_starting_enemies = _raiders.size()

	# Spawn grounded Free Fire vehicles, palms & bonfire landmarks
	var props := [
		{"path": "res://assets/models/env/car_sports.glb", "pos": Vector2(-12.0, 6.0), "size": 4.2, "rot": 0.4},
		{"path": "res://assets/models/env/car_suv.glb", "pos": Vector2(14.0, -14.0), "size": 4.5, "rot": 1.8},
		{"path": "res://assets/models/env/bonfire.glb", "pos": Vector2(-4.0, -12.0), "size": 1.6, "rot": 0.0},
		{"path": "res://assets/models/env/palm1.glb", "pos": Vector2(-18.0, 18.0), "size": 5.5, "rot": 0.7},
		{"path": "res://assets/models/env/palm1.glb", "pos": Vector2(22.0, 16.0), "size": 5.8, "rot": 2.1},
	]
	for p in props:
		_spawn_env_prop(str(p["path"]), p["pos"] as Vector2, float(p["size"]), float(p["rot"]))

	# Spawn Ground Loot Pickups (guns, medkits, armor) near clearing
	var loot_table := [
		{"kind": "gun", "id": "groza", "amt": 30, "pos": Vector2(-8.0, 7.0)},
		{"kind": "gun", "id": "kar98k", "amt": 10, "pos": Vector2(4.0, 8.0)},
		{"kind": "gun", "id": "m1887", "amt": 8, "pos": Vector2(-12.0, -2.0)},
		{"kind": "medkit", "id": "medkit", "amt": 1, "pos": Vector2(2.0, 14.0)},
		{"kind": "armor", "id": "armor", "amt": 45, "pos": Vector2(-10.0, 16.0)},
		{"kind": "medkit", "id": "medkit", "amt": 1, "pos": Vector2(12.0, 6.0)},
		{"kind": "armor", "id": "armor", "amt": 45, "pos": Vector2(-18.0, 8.0)},
	]
	for l in loot_table:
		var pos2: Vector2 = l["pos"] as Vector2
		var gy: float = _raycast_ground(pos2.x, pos2.y)
		var pickup := BrLootPickup.new()
		var gun_path: String = str(HeroRig.GUN_PATHS.get(l["id"], ""))
		pickup.setup(str(l["kind"]), str(l["id"]), int(l["amt"]), gun_path)
		get_parent().add_child(pickup)
		pickup.global_position = Vector3(pos2.x, gy + 0.05, pos2.y)
		pickup.collected.connect(_on_loot_collected)


func _clear_spawn_clutter() -> void:
	var root_scene := get_parent()
	var terrain := root_scene.get_node_or_null("NavigationRegion3D/terrain")
	if terrain != null:
		for child in terrain.get_children():
			if "large_trunk" in child.name:
				child.queue_free()

	var foes := root_scene.get_node_or_null("Foes")
	if foes != null:
		foes.queue_free()

	var clutter_groups := [
		"NavigationRegion3D/Trees",
		"Bushes",
		"Boxes",
	]
	var center := Vector3(-4.0, 0.0, 2.0)
	for path in clutter_groups:
		var folder := root_scene.get_node_or_null(path)
		if folder == null:
			continue
		var idx: int = 0
		for item in folder.get_children():
			idx += 1
			if item is Node3D:
				var pos := (item as Node3D).global_position
				var flat_dist := Vector2(pos.x - center.x, pos.z - center.z).length()
				# Clear all obstacles within 16m of player spawn and thin out trees for open sightlines
				if flat_dist < 16.0 or (idx % 3 != 0 and path.ends_with("Trees")):
					item.queue_free()


func _on_loot_collected(_pickup: BrLootPickup, kind: String, item_id: String, amount: int) -> void:
	match kind:
		"medkit":
			medkits += amount
			_hud.show_toast("+%d Medkit" % amount)
		"armor":
			armor = minf(100.0, armor + float(amount))
			_hud.show_toast("Armor +%d" % amount)
		"gun":
			var idx: int = WEAPON_ORDER.find(item_id)
			if idx != -1:
				_weapon_idx = idx
				var st: Dictionary = _weapon_state[item_id]
				st["reserve"] = int(st["reserve"]) + amount
				if _player != null and _player.hero_rig != null:
					_player.hero_rig.set_weapon(item_id)
				_hud.show_toast("Picked up %s" % str(WEAPONS[item_id]["name"]))


func _on_raider_eliminated(raider: BrRaider) -> void:
	kills += 1
	_hud.show_toast("Eliminated Raider! (%d kills)" % kills)

	# Drop a medkit crate where raider fell
	var drop := BrLootPickup.new()
	drop.setup("medkit", "medkit", 1)
	get_parent().add_child(drop)
	drop.global_position = raider.global_position + Vector3(0.0, 0.1, 0.0)
	drop.collected.connect(_on_loot_collected)

	var alive_enemies: int = _count_alive_raiders()
	if alive_enemies == 0:
		_finish_match(true)


func _count_alive_raiders() -> int:
	var count: int = 0
	for r in _raiders:
		if is_instance_valid(r) and not r.is_dead:
			count += 1
	return count


func _finish_match(victory: bool) -> void:
	if match_ended:
		return
	match_ended = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var rank: int = 1 if victory else (1 + _count_alive_raiders())
	_hud.show_match_result(victory, rank, kills)


func _sync_hud() -> void:
	var alive: int = (1 if hp > 0.0 else 0) + _count_alive_raiders()
	_hud.update_vitals(hp, max_hp, armor, medkits, alive, kills)

	var w_id: String = get_current_weapon_id()
	var cfg: Dictionary = WEAPONS[w_id]
	var st: Dictionary = _weapon_state[w_id]
	var skin_lbl: String = _player.hero_rig.get_skin_label() if (_player != null and _player.hero_rig != null) else "Wonder Woman"
	var scope_on: bool = _is_aiming and bool(cfg["scope"])
	_hud.update_weapon(str(cfg["name"]), int(st["mag"]), int(st["reserve"]), skin_lbl, scope_on)

	if _player != null:
		var enemy_pts: Array[Vector3] = []
		for r in _raiders:
			if is_instance_valid(r) and not r.is_dead:
				enemy_pts.append(r.global_position)
		_hud.update_radar(_player.global_position, _player.rotation.y, ZONE_CENTER, _zone_radius, enemy_pts)


func _raycast_ground(x: float, z: float) -> float:
	if _player == null:
		return 1.0
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(Vector3(x, 45.0, z), Vector3(x, -10.0, z))
	query.collision_mask = 2 # Level layer
	var res: Dictionary = space.intersect_ray(query)
	if not res.is_empty():
		var hit_p: Vector3 = res["position"] as Vector3
		return hit_p.y
	return 0.6


func _spawn_env_prop(path: String, pos: Vector2, target_dim: float, rot_y: float) -> void:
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
	get_parent().add_child(node)
	var gy: float = _raycast_ground(pos.x, pos.y)

	var stack: Array[Node] = [node]
	var min_y: float = 9999.0
	var max_dim: float = 0.0
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D and (cur as MeshInstance3D).mesh != null:
			var b: AABB = (cur as MeshInstance3D).mesh.get_aabb()
			min_y = minf(min_y, b.position.y)
			max_dim = maxf(max_dim, maxf(b.size.x, maxf(b.size.y, b.size.z)))
		for c in cur.get_children():
			stack.append(c)

	var s: float = target_dim / maxf(0.1, max_dim)
	node.scale = Vector3.ONE * s
	node.rotation.y = rot_y
	var y_off: float = (-min_y * s) if min_y < 9000.0 else 0.0
	node.global_position = Vector3(pos.x, gy + y_off, pos.y)
