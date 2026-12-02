class_name BattleRoyaleManager
extends Node

const ZONE_CENTER := Vector3.ZERO
const ZONE_STAGES := [
	{"wait": 24.0, "shrink": 15.0, "radius": 46.0, "dps": 2.5},
	{"wait": 20.0, "shrink": 14.0, "radius": 30.0, "dps": 5.0},
	{"wait": 16.0, "shrink": 12.0, "radius": 18.0, "dps": 8.0},
	{"wait": 12.0, "shrink": 10.0, "radius": 8.0, "dps": 12.0},
]

const WEAPONS := {
	"ak47": {"name": "AK47", "damage": 34.0, "rate": 0.14, "mag": 30, "reserve": 120, "pellets": 1, "spread": 0.015, "range": 75.0, "ads_fov": 44.0, "scope": false},
	"ump": {"name": "UMP", "damage": 22.0, "rate": 0.095, "mag": 30, "reserve": 150, "pellets": 1, "spread": 0.022, "range": 60.0, "ads_fov": 46.0, "scope": false},
	"groza": {"name": "GROZA", "damage": 35.0, "rate": 0.115, "mag": 30, "reserve": 120, "pellets": 1, "spread": 0.012, "range": 80.0, "ads_fov": 44.0, "scope": false},
	"m1887": {"name": "M1887", "damage": 18.0, "rate": 0.55, "mag": 2, "reserve": 24, "pellets": 6, "spread": 0.070, "range": 26.0, "ads_fov": 48.0, "scope": false},
	"kar98k": {"name": "KAR98K", "damage": 96.0, "rate": 0.95, "mag": 5, "reserve": 25, "pellets": 1, "spread": 0.002, "range": 110.0, "ads_fov": 24.0, "scope": true},
	"deagle": {"name": "DEAGLE", "damage": 48.0, "rate": 0.34, "mag": 7, "reserve": 49, "pellets": 1, "spread": 0.010, "range": 55.0, "ads_fov": 48.0, "scope": false},
}
const WEAPON_ORDER := ["ak47", "ump", "groza", "m1887", "kar98k", "deagle"]

var in_lobby: bool = true
var is_25d_mode: bool = true

var hp: float = 100.0
var max_hp: float = 100.0
var armor: float = 50.0
var medkits: int = 2
var kills: int = 0
var match_ended: bool = false

var _player: Player = null
var _demo_page: Node = null
var _lobby: FreeFireLobby = null
var _hud: MobileHud = null
var _zone_wall: MeshInstance3D = null
var _podium: MeshInstance3D = null

var _weapon_idx: int = 0
var _weapon_state: Dictionary = {}
var _fire_cd: float = 0.0
var _is_aiming: bool = false

var _zone_stage: int = 0
var _zone_timer: float = 24.0
var _zone_shrinking: bool = false
var _zone_radius: float = 46.0
var _zone_start_radius: float = 46.0
var _zone_target_radius: float = 30.0
var _zone_dps_tick: float = 0.0

var _raiders: Array[BrRaider] = []


func _ready() -> void:
	randomize()
	var root_scene: Node = get_parent()
	_player = root_scene.get_node_or_null("Player") as Player
	_demo_page = root_scene.get_node_or_null("DemoPage")

	_reset_weapons()

	_lobby = FreeFireLobby.new()
	add_child(_lobby)
	_connect_lobby()

	_hud = MobileHud.new()
	_hud.visible = false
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

	call_deferred("_setup_world_and_lobby")


func _unhandled_input(event: InputEvent) -> void:
	if in_lobby or match_ended:
		return
	if event is InputEventKey and event.is_pressed() and not event.is_echo():
		var key := event as InputEventKey
		if key.keycode == KEY_R:
			reload_weapon()
		elif key.keycode == KEY_H:
			use_medkit()
		elif key.keycode == KEY_V:
			toggle_view_mode()


func _process(delta: float) -> void:
	if in_lobby or match_ended:
		return

	if _fire_cd > 0.0:
		_fire_cd = maxf(0.0, _fire_cd - delta)

	_update_zone(delta)
	_sync_hud()


func get_current_weapon_id() -> String:
	return WEAPON_ORDER[_weapon_idx % WEAPON_ORDER.size()]


func toggle_view_mode() -> void:
	is_25d_mode = not is_25d_mode
	if _player != null:
		var cam_ctrl := _player.get_node_or_null("CameraController") as CameraController
		if cam_ctrl != null:
			cam_ctrl.is_25d_mode = is_25d_mode
			cam_ctrl.set_target_fov(48.0 if is_25d_mode else 62.0)
	_sync_lobby()
	if not in_lobby:
		_hud.show_toast("View: ২.৫ডি (2.5D)" if is_25d_mode else "View: ফ্রীফায়ার ৩ডি (3D)")


func start_match() -> void:
	in_lobby = false
	match_ended = false
	hp = max_hp
	armor = 50.0
	medkits = 2
	kills = 0
	_zone_stage = 0
	_zone_shrinking = false
	_zone_radius = 46.0
	_zone_timer = float(ZONE_STAGES[0]["wait"])
	_reset_weapons()

	if _podium != null and is_instance_valid(_podium):
		_podium.visible = false
	if _zone_wall != null and is_instance_valid(_zone_wall):
		_zone_wall.visible = true
		_zone_wall.scale = Vector3(_zone_radius, 1.0, _zone_radius)

	_lobby.visible = false
	_hud.hide_match_result()
	_hud.visible = true

	if _player != null:
		_player.global_position = Vector3(0.0, 0.25, -18.0)
		_player.velocity = Vector3.ZERO
		if _player.hero_rig != null:
			_player.hero_rig.set_weapon(get_current_weapon_id())
		var cam_ctrl := _player.get_node_or_null("CameraController") as CameraController
		if cam_ctrl != null:
			cam_ctrl.is_lobby_mode = false
			cam_ctrl.is_25d_mode = is_25d_mode
			cam_ctrl.set_target_fov(48.0 if is_25d_mode else 62.0)

	if not (DisplayServer.is_touchscreen_available() or OS.has_feature("mobile")):
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

	_spawn_match_entities()
	_hud.show_toast("কেরানীগঞ্জ · Match Started!")


func return_to_lobby() -> void:
	in_lobby = true
	match_ended = false
	_clear_match_entities()
	if _zone_wall != null and is_instance_valid(_zone_wall):
		_zone_wall.visible = false
	if _podium != null and is_instance_valid(_podium):
		_podium.visible = true

	_hud.hide_match_result()
	_hud.visible = false
	_lobby.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

	if _player != null:
		_player.global_position = Vector3(0.0, 0.35, -3.5)
		_player.velocity = Vector3.ZERO
		var cam_ctrl := _player.get_node_or_null("CameraController") as CameraController
		if cam_ctrl != null:
			cam_ctrl.is_lobby_mode = true
	_sync_lobby()


func get_25d_aim_dir(fallback: Vector3) -> Vector3:
	var target: BrRaider = _find_nearest_enemy(32.0)
	if target != null and _player != null:
		var delta := target.global_position - _player.global_position
		delta.y = 0.0
		if delta.length_squared() > 0.01:
			return delta.normalized()
	return fallback


func set_aim_state(aiming: bool) -> void:
	_is_aiming = aiming
	if _player == null or in_lobby:
		return
	var cam_ctrl: CameraController = _player.get_node_or_null("CameraController") as CameraController
	if cam_ctrl == null:
		return
	var w_id: String = get_current_weapon_id()
	var cfg: Dictionary = WEAPONS[w_id]
	var base_fov: float = 48.0 if is_25d_mode else 62.0
	var fov: float = float(cfg["ads_fov"]) if aiming else base_fov
	cam_ctrl.set_target_fov(fov)


func try_fire_weapon() -> bool:
	if in_lobby or match_ended or _player == null or _fire_cd > 0.0:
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

	var w_range: float = float(cfg["range"])
	var spread: float = float(cfg["spread"]) * (0.35 if _is_aiming else 1.0)
	var pellets: int = int(cfg["pellets"])
	var dmg: float = float(cfg["damage"])
	var space: PhysicsDirectSpaceState3D = _player.get_world_3d().direct_space_state

	var origin: Vector3
	var forward: Vector3
	var muzzle: Vector3

	if is_25d_mode:
		var aim_dir: Vector3 = get_25d_aim_dir(_player._last_strong_direction)
		aim_dir.y = 0.0
		if aim_dir.length_squared() < 0.001:
			aim_dir = Vector3.BACK
		aim_dir = aim_dir.normalized()
		origin = _player.global_position + Vector3(0.0, 1.25, 0.0)
		forward = aim_dir
		muzzle = origin + aim_dir * 0.65
	else:
		var cam_ctrl: CameraController = _player.get_node_or_null("CameraController") as CameraController
		if cam_ctrl == null or cam_ctrl.camera == null:
			return false
		var cam: Camera3D = cam_ctrl.camera
		origin = cam.global_position + (-cam.global_transform.basis.z * 1.4)
		forward = -cam.global_transform.basis.z
		var flat_fwd := Vector3(forward.x, 0.0, forward.z).normalized()
		muzzle = _player.global_position + Vector3(0.0, 1.28, 0.0) + flat_fwd * 0.65

	var any_hit: bool = false
	for i in pellets:
		var dir: Vector3 = (forward + Vector3(
			randf_range(-spread, spread),
			randf_range(-spread * 0.4, spread * 0.4) if is_25d_mode else randf_range(-spread, spread),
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
				var is_head: bool = hit_pos.y > target.global_position.y + 1.35
				var final_dmg: float = dmg * (1.75 if is_head else 1.0)
				any_hit = true
				if target.has_method("take_damage"):
					target.call("take_damage", final_dmg, is_head, dir * 8.0)
				elif target.has_method("damage"):
					target.call("damage", hit_pos - target.global_position, dir * 16.0)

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
	if not in_lobby:
		_hud.show_toast("Reloaded %s" % str(cfg["name"]))


func swap_weapon() -> void:
	_weapon_idx = (_weapon_idx + 1) % WEAPON_ORDER.size()
	var w_id: String = get_current_weapon_id()
	if _player != null and _player.hero_rig != null:
		_player.hero_rig.set_weapon(w_id)
	_sync_lobby()
	if not in_lobby:
		_hud.show_toast("Equipped %s" % str(WEAPONS[w_id]["name"]))


func use_medkit() -> void:
	if in_lobby or match_ended or medkits <= 0 or hp >= max_hp:
		return
	medkits -= 1
	hp = minf(max_hp, hp + 45.0)
	_hud.show_toast("Used Medkit (+45 HP)")


func damage_player(amount: float, _from_pos: Vector3) -> void:
	if in_lobby or match_ended:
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
	box.size = Vector3(0.045, 0.045, dist)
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


func _reset_weapons() -> void:
	for w_id in WEAPON_ORDER:
		var cfg: Dictionary = WEAPONS[w_id]
		_weapon_state[w_id] = {
			"mag": int(cfg["mag"]),
			"reserve": int(cfg["reserve"]),
		}


func _find_nearest_enemy(max_dist: float) -> BrRaider:
	if _player == null:
		return null
	var best: BrRaider = null
	var best_d2: float = max_dist * max_dist
	for r in _raiders:
		if is_instance_valid(r) and not r.is_dead:
			var d2: float = _player.global_position.distance_squared_to(r.global_position)
			if d2 < best_d2:
				best_d2 = d2
				best = r
	return best


func _connect_lobby() -> void:
	_lobby.start_match_pressed.connect(start_match)
	_lobby.cycle_character_pressed.connect(func() -> void:
		if _player != null and _player.hero_rig != null:
			_player.hero_rig.cycle_skin()
			_sync_lobby()
	)
	_lobby.cycle_weapon_pressed.connect(swap_weapon)
	_lobby.toggle_view_mode_pressed.connect(toggle_view_mode)
	_lobby.spin_stage_dragged.connect(func(dx: float) -> void:
		if _player != null:
			var cam_ctrl := _player.get_node_or_null("CameraController") as CameraController
			if cam_ctrl != null:
				cam_ctrl.lobby_yaw -= dx * 0.008
	)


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
				cam_ctrl.add_look_input(-delta_px.x * 0.0022, delta_px.y * 0.0018)
	)
	_hud.reload_pressed.connect(reload_weapon)
	_hud.swap_weapon_pressed.connect(swap_weapon)
	_hud.heal_pressed.connect(use_medkit)
	_hud.cycle_skin_pressed.connect(func() -> void:
		if _player != null and _player.hero_rig != null:
			_player.hero_rig.cycle_skin()
			_hud.show_toast("Hero: %s" % _player.hero_rig.get_skin_label())
	)
	_hud.toggle_view_pressed.connect(toggle_view_mode)
	_hud.pause_pressed.connect(func() -> void:
		if _demo_page != null and _demo_page.has_method("pause_demo"):
			_demo_page.call("pause_demo")
	)
	_hud.restart_pressed.connect(start_match)
	_hud.lobby_pressed.connect(return_to_lobby)


func _setup_world_and_lobby() -> void:
	KeraniganjArena.build_arena(get_parent())
	_create_zone_wall()
	_zone_wall.visible = false

	# Glowing Lobby Podium stand on Keraniganj crossroads
	_podium = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 1.25
	cm.bottom_radius = 1.45
	cm.height = 0.06
	_podium.mesh = cm
	var p_mat := StandardMaterial3D.new()
	p_mat.albedo_color = Color(0.14, 0.22, 0.34)
	p_mat.emission_enabled = true
	p_mat.emission = Color(0.2, 0.65, 1.0) * 0.25
	_podium.material_override = p_mat
	get_parent().add_child(_podium)
	_podium.global_position = Vector3(0.0, 0.05, -3.5)

	return_to_lobby()


func _create_zone_wall() -> void:
	_zone_wall = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 36.0
	cyl.radial_segments = 48
	cyl.rings = 1
	cyl.cap_top = false
	cyl.cap_bottom = false
	_zone_wall.mesh = cyl

	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.albedo_color = Color(0.18, 0.72, 1.0, 0.20)
	_zone_wall.material_override = mat
	get_parent().add_child(_zone_wall)
	_zone_wall.global_position = Vector3(ZONE_CENTER.x, 12.0, ZONE_CENTER.z)
	_zone_wall.scale = Vector3(_zone_radius, 1.0, _zone_radius)


func _clear_match_entities() -> void:
	for r in _raiders:
		if is_instance_valid(r):
			r.queue_free()
	_raiders.clear()
	for child in get_parent().get_children():
		if child is BrLootPickup:
			child.queue_free()


func _spawn_match_entities() -> void:
	_clear_match_entities()

	# Spawn 6 Raiders across Keraniganj town & village
	var raider_spots := [
		Vector2(-14.0, -8.0),
		Vector2(14.0, -8.0),
		Vector2(-18.0, 12.0),
		Vector2(16.0, 8.0),
		Vector2(0.0, 22.0),
		Vector2(26.0, -14.0),
	]
	for i in raider_spots.size():
		var pt: Vector2 = raider_spots[i]
		var raider := BrRaider.new()
		raider.setup(self, _player, i)
		raider.zone_center = ZONE_CENTER
		raider.zone_radius = _zone_radius
		get_parent().add_child(raider)
		raider.global_position = Vector3(pt.x, 0.2, pt.y)
		raider.eliminated.connect(_on_raider_eliminated)
		_raiders.append(raider)

	var loot_table := [
		{"kind": "gun", "id": "groza", "amt": 30, "pos": Vector2(-5.5, -12.0)},
		{"kind": "gun", "id": "kar98k", "amt": 10, "pos": Vector2(5.5, -10.0)},
		{"kind": "gun", "id": "m1887", "amt": 8, "pos": Vector2(-8.0, 2.0)},
		{"kind": "medkit", "id": "medkit", "amt": 1, "pos": Vector2(8.0, 2.0)},
		{"kind": "armor", "id": "armor", "amt": 45, "pos": Vector2(12.0, 14.0)},
		{"kind": "medkit", "id": "medkit", "amt": 1, "pos": Vector2(-12.0, 18.0)},
	]
	for l in loot_table:
		var pos2: Vector2 = l["pos"] as Vector2
		var pickup := BrLootPickup.new()
		pickup.setup(str(l["kind"]), str(l["id"]), int(l["amt"]))
		get_parent().add_child(pickup)
		pickup.global_position = Vector3(pos2.x, 0.05, pos2.y)
		pickup.collected.connect(_on_loot_collected)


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

	var drop := BrLootPickup.new()
	drop.setup("medkit", "medkit", 1)
	get_parent().add_child(drop)
	drop.global_position = raider.global_position + Vector3(0.0, 0.05, 0.0)
	drop.collected.connect(_on_loot_collected)

	if _count_alive_raiders() == 0:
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


func _sync_lobby() -> void:
	if _lobby == null:
		return
	var skin_lbl: String = _player.hero_rig.get_skin_label() if (_player != null and _player.hero_rig != null) else "জরিনা (Jorina)"
	var w_name: String = str(WEAPONS[get_current_weapon_id()]["name"])
	_lobby.sync_lobby(skin_lbl, w_name, is_25d_mode)


func _sync_hud() -> void:
	var alive: int = (1 if hp > 0.0 else 0) + _count_alive_raiders()
	_hud.update_vitals(hp, max_hp, armor, medkits, alive, kills)

	var w_id: String = get_current_weapon_id()
	var cfg: Dictionary = WEAPONS[w_id]
	var st: Dictionary = _weapon_state[w_id]
	var skin_lbl: String = _player.hero_rig.get_skin_label() if (_player != null and _player.hero_rig != null) else "জরিনা (Jorina)"
	var scope_on: bool = _is_aiming and bool(cfg["scope"]) and not is_25d_mode
	_hud.update_weapon(str(cfg["name"]), int(st["mag"]), int(st["reserve"]), skin_lbl, scope_on, is_25d_mode)

	if _player != null:
		var enemy_pts: Array[Vector3] = []
		for r in _raiders:
			if is_instance_valid(r) and not r.is_dead:
				enemy_pts.append(r.global_position)
		_hud.update_radar(_player.global_position, _player.rotation.y, ZONE_CENTER, _zone_radius, enemy_pts)
