class_name KeraniganjMatch
extends Node3D

enum MatchStage { WARMUP, MATCH, ENDED }

const PLANE_START := Vector3(-395.0, 118.0, -360.0)
const PLANE_END := Vector3(395.0, 118.0, 360.0)
const PLANE_DURATION := 28.0
const WARMUP_SECONDS := 10.0
const TOTAL_MATCH_SECONDS := 600.0
# [hold_s, shrink_s, target_radius, storm_dps] -> ~540s + drop = 10-minute BR match
const ZONE_SCHEDULE := [
	[55.0, 45.0, 240.0, 2.5],
	[50.0, 45.0, 155.0, 4.5],
	[45.0, 40.0, 92.0,  7.0],
	[40.0, 35.0, 48.0,  10.5],
	[35.0, 30.0, 18.0,  14.0],
	[30.0, 30.0, 0.0,   18.0],
]

# Rookie / Regular / Elite multipliers for bot reaction, turn speed, aim error and burst pauses.
const BOT_REACT_SCALE := [1.60, 1.0, 0.68]
const BOT_TURN_SCALE := [0.76, 1.0, 1.30]
const BOT_MISS_SCALE := [1.55, 1.0, 0.58]
const BOT_PAUSE_SCALE := [1.40, 1.0, 0.76]

var _map: KeraniganjMap = null
var _hud: MatchHUD = null
var _camera: Camera3D = null
var _plane_node: Node3D = null

var _actors: Array[FighterActor] = []
var _bots: Array[FighterActor] = []
var _player: FighterActor = null

var _stage: MatchStage = MatchStage.WARMUP
var _warmup_timer: float = WARMUP_SECONDS
var _plane_elapsed: float = 0.0
var _plane_active: bool = false
var _is_scoped: bool = false
var _frame_idx: int = 0
var _want_jump_player: bool = false
var _scope_snap_target: FighterActor = null
var _scope_snap_t: float = 0.0
var _cam_kick: float = 0.0
var _recoil_recover: float = 0.0
var _kill_streak: int = 0
var _streak_t: float = 0.0

# 6-Stage 10-Minute Safe Zone State
var _match_elapsed: float = 0.0
var _zone_stage: int = 0
var _zone_timer: float = 55.0
var _zone_phase_dur: float = 45.0
var _zone_shrinking: bool = false
var _zone_center := Vector2.ZERO
var _zone_radius: float = 380.0
var _zone_start_c := Vector2.ZERO
var _zone_start_r: float = 380.0
var _next_center := Vector2.ZERO
var _next_radius: float = 240.0
var _storm_tick_t: float = 0.0

var _vehicles: Array[VehicleActor] = []
var _marker_active: bool = false
var _marker_pos := Vector2.ZERO
var _marker_beacon: MeshInstance3D = null
var _step_cd: float = 0.0
var _was_airborne: bool = false
var _bot_skill: int = 1

# Timed supply airdrops: parachute crate + high-tier loot + beacon.
var _airdrop_times: Array[float] = [95.0, 270.0, 450.0]
var _airdrop_idx: int = 0
var _airdrops: Array[Dictionary] = []

# Dynamic resolution guard: if the GPU can't hold ~50 fps, drop internal 3D
# resolution step by step (HUD stays native), then recover when there is headroom.
var _dyn_scale: float = 0.62
var _dyn_base: float = 0.62
var _perf_accum: float = 0.0
var _perf_frames: int = 0

var _tracers: Array[Dictionary] = []
var _blood_drops: Array[Dictionary] = []
var _tracer_mat: StandardMaterial3D = null
var _flash_mat: StandardMaterial3D = null
var _blood_mat: StandardMaterial3D = null
var _blood_hs_mat: StandardMaterial3D = null
var _dmg_popups: Array[Dictionary] = []
var _grenades: Array[Dictionary] = []
var _shields: Array[Dictionary] = []
var _blasts: Array[Dictionary] = []
var _smoke_clouds: Array[Dictionary] = []


func _ready() -> void:
	GameState.apply_graphics_and_audio(get_viewport())
	_dyn_scale = get_viewport().scaling_3d_scale
	_dyn_base = _dyn_scale
	_bot_skill = clampi(int(GameState.settings.get("bot_difficulty", 1)), 0, 2)

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_tracer_mat.albedo_color = Color(1.0, 0.90, 0.58, 0.35)

	_flash_mat = StandardMaterial3D.new()
	_flash_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_flash_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_flash_mat.albedo_color = Color(1.0, 0.86, 0.45, 0.88)

	_blood_mat = StandardMaterial3D.new()
	_blood_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blood_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blood_mat.albedo_color = Color(0.74, 0.04, 0.06, 0.92)

	_blood_hs_mat = StandardMaterial3D.new()
	_blood_hs_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_blood_hs_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_blood_hs_mat.albedo_color = Color(0.96, 0.08, 0.10, 0.96)

	_map = KeraniganjMap.new()
	add_child(_map)
	_apply_shadow_setting()

	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 58.0
	_camera.far = 335.0
	add_child(_camera)

	_hud = MatchHUD.new()
	add_child(_hud)
	_connect_hud()
	if _map != null:
		_hud.show_kill_feed("CONDITION · %s" % str(_map.weather_preset).to_upper())

	_spawn_all_50_players()
	_spawn_all_vehicles()
	_build_marker_beacon()
	_next_center = Vector2(randf_range(-55.0, 55.0), randf_range(-55.0, 55.0))
	GameState.play_ambience(self, str(_map.weather_preset))
	VisualFX.attach_vignette(self, 0.26, Color(0.02, 0.03, 0.05))


func _apply_shadow_setting() -> void:
	var en: bool = bool(GameState.settings.get("shadows", true))
	for c in _map.get_children():
		if c is DirectionalLight3D:
			(c as DirectionalLight3D).shadow_enabled = en


func _connect_hud() -> void:
	_hud.eject_pressed.connect(func() -> void:
		if _player != null and _player.phase == FighterActor.Phase.PLANE:
			_eject_actor(_player)
	)
	_hud.open_chute_pressed.connect(func() -> void:
		if _player != null and _player.phase == FighterActor.Phase.SKYDIVE:
			_player.set_phase(FighterActor.Phase.PARACHUTE)
	)
	_hud.switch_gun_pressed.connect(func() -> void:
		if _player != null:
			_player.switch_weapon()
			GameState.play_sfx(self, "ui")
			var wname: String = str(ArmoryDB.get_weapon(_player.weapon_id).get("name", _player.weapon_id.to_upper()))
			_hud.show_kill_feed("Equipped: %s" % wname)
	)
	_hud.reload_pressed.connect(func() -> void:
		if _player != null:
			_player.start_reload()
	)
	_hud.medkit_pressed.connect(func() -> void:
		if _player != null:
			var msg: String = _player.consume_item(_player.active_consumable)
			if msg == "":
				for k in ["steak", "herb", "tiger", "mojo"]:
					msg = _player.consume_item(k)
					if msg != "":
						break
			if msg != "":
				GameState.play_sfx(self, "ui")
				_hud.show_kill_feed(msg)
	)
	_hud.consume_pressed.connect(func(kind: String) -> void:
		if _player != null:
			_player.active_consumable = kind
			var msg: String = _player.consume_item(kind)
			if msg != "":
				GameState.play_sfx(self, "ui")
				_hud.show_kill_feed(msg)
			else:
				_hud.show_kill_feed("No %s left! Find on map or Bonfire" % str(ArmoryDB.CONSUMABLES[kind]["name"]))
	)
	_hud.bomb_pressed.connect(_throw_player_bomb)
	_hud.bomb_cycle_pressed.connect(func() -> void:
		if _player != null:
			var bname: String = _player.cycle_bomb_type()
			GameState.play_sfx(self, "ui")
			_hud.show_kill_feed("Bomb Type: %s" % bname)
	)
	_hud.shield_pressed.connect(_deploy_player_shield)
	_hud.scope_toggled.connect(func() -> void:
		_is_scoped = not _is_scoped
		if _player != null:
			_player.is_scoped = _is_scoped
		_hud.set_scoped_visual(_is_scoped)
		if _is_scoped:
			_auto_select_scope_enemy()
		else:
			_scope_snap_target = null
			_scope_snap_t = 0.0
	)
	_hud.jump_pressed.connect(func() -> void:
		_want_jump_player = true
	)
	_hud.crouch_pressed.connect(func() -> void:
		if _player != null and (_player.phase == FighterActor.Phase.GROUND or _player.phase == FighterActor.Phase.WARMUP):
			_player.is_crouching = not _player.is_crouching
			GameState.play_sfx(self, "ui")
	)
	_hud.drive_pressed.connect(_toggle_player_vehicle)
	_hud.map_marker_changed.connect(func(active: bool, wpos: Vector2) -> void:
		_marker_active = active
		_marker_pos = wpos
		if _marker_beacon != null:
			_marker_beacon.visible = active
			var mh: float = KeraniganjMap.get_terrain_height(wpos.x, wpos.y)
			_marker_beacon.global_position = Vector3(wpos.x, mh + 45.0, wpos.y)
		if active:
			_hud.show_kill_feed("Marked Location (%dm away)" % int(Vector2(_player.global_position.x, _player.global_position.z).distance_to(wpos)))
	)
	_hud.settings_applied_midmatch.connect(func() -> void:
		GameState.apply_graphics_and_audio(get_viewport())
		_apply_shadow_setting()
	)
	_hud.play_again_pressed.connect(func() -> void:
		get_tree().reload_current_scene()
	)
	_hud.return_lobby_pressed.connect(func() -> void:
		get_tree().change_scene_to_file("res://scenes/lobby.tscn")
	)


func _spawn_all_50_players() -> void:
	# 1. Player (Fighter #0)
	var p_char: String = GameState.selected_char
	var p_wp: String = GameState.selected_weapon
	_player = FighterActor.new()
	_player.setup(0, "YOU", true, p_char, p_wp, GameState.selected_katana, GameState.selected_bomb)
	var p_sp: Vector3 = KeraniganjMap.WARMUP_CENTER + Vector3(0.0, 0.0, 4.0)
	p_sp.y = KeraniganjMap.get_terrain_height(p_sp.x, p_sp.z) + 0.25
	_player.global_position = p_sp
	_player.armor = 50.0
	_connect_actor_signals(_player)
	add_child(_player)
	_actors.append(_player)

	# 2. AI Bots: fewer actors on weaker GPUs, full 49 (50-player lobby) on Ultra.
	var _q: int = int(GameState.settings.get("quality", 0))
	var bot_total: int = 31 if _q == 0 else (39 if _q == 1 else 49)
	var bot_chars := ["survivor", "winter", "ksk", "widow"]
	var bot_weapons := ["ak47", "scar", "ump", "mp40", "ac80", "m24", "kar98k", "sks", "aug", "m1887", "deagle", "katana_1"]
	for i in range(1, bot_total + 1):
		var bot := FighterActor.new()
		bot.setup(i, "BOT-%02d" % i, false, bot_chars[i % bot_chars.size()], bot_weapons[i % bot_weapons.size()], "katana_%d" % (i % 10))
		var ang: float = float(i) * (TAU / float(bot_total))
		var rad: float = randf_range(5.5, 21.0)
		var b_sp: Vector3 = KeraniganjMap.WARMUP_CENTER + Vector3(cos(ang) * rad, 0.0, sin(ang) * rad)
		b_sp.y = KeraniganjMap.get_terrain_height(b_sp.x, b_sp.z) + 0.25
		bot.global_position = b_sp
		bot.yaw = randf_range(-PI, PI)
		bot.eject_delay = randf_range(0.6, PLANE_DURATION * 0.85)
		bot.armor = 30.0
		_connect_actor_signals(bot)
		add_child(bot)
		_actors.append(bot)
		_bots.append(bot)


func _spawn_all_vehicles() -> void:
	for vs in _map.vehicle_spawns:
		var veh := VehicleActor.new()
		veh.setup(str(vs["kind"]), vs["pos"] as Vector3, float(vs["yaw"]))
		veh.destroyed.connect(_on_vehicle_destroyed)
		add_child(veh)
		_vehicles.append(veh)


func _build_marker_beacon() -> void:
	_marker_beacon = MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.65; cm.bottom_radius = 0.95; cm.height = 90.0; cm.radial_segments = 12
	_marker_beacon.mesh = cm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.84, 0.16, 0.42)
	_marker_beacon.material_override = bmat
	_marker_beacon.visible = false
	add_child(_marker_beacon)


func _find_nearest_vehicle(max_dist: float = 4.4) -> VehicleActor:
	if _player == null or _player.active_vehicle != null:
		return null
	var best: VehicleActor = null
	var best_d: float = max_dist
	for v in _vehicles:
		if not is_instance_valid(v) or v.is_wreck or v.driver != null:
			continue
		var d: float = _player.global_position.distance_to(v.global_position)
		if d < best_d:
			best_d = d
			best = v
	return best


func _toggle_player_vehicle() -> void:
	if _player == null or _player.phase == FighterActor.Phase.DEAD:
		return
	if _player.active_vehicle != null:
		_player.exit_vehicle()
		GameState.play_sfx(self, "ui")
		return
	var v: VehicleActor = _find_nearest_vehicle(4.8)
	if v != null:
		if _is_scoped:
			_is_scoped = false
			_player.is_scoped = false
			_hud.set_scoped_visual(false)
		_player.enter_vehicle(v)
		GameState.play_sfx(self, "ui")
		_hud.show_kill_feed("Driving %s!" % v.vehicle_name)


func _on_vehicle_destroyed(veh: VehicleActor, killer: FighterActor, blast_pos: Vector3) -> void:
	GameState.play_sfx(self, "boom")
	var blast := MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 1.2; sm.height = 2.4
	blast.mesh = sm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.42, 0.10, 0.85)
	blast.material_override = bmat
	add_child(blast)
	blast.global_position = blast_pos + Vector3(0.0, 1.0, 0.0)
	_blasts.append({"node": blast, "mat": bmat, "age": 0.0, "dur": 0.65})
	_cam_kick = minf(0.75, _cam_kick + 0.40)

	for a in _actors:
		if a.phase != FighterActor.Phase.GROUND and a.phase != FighterActor.Phase.WARMUP:
			continue
		if a.active_vehicle == veh:
			a.exit_vehicle()
			a.take_damage(78.0, killer, veh.vehicle_name + " BLAST", false)
		else:
			var d: float = a.global_position.distance_to(blast_pos)
			if d <= 8.5:
				var falloff: float = clampf(1.0 - (d / 8.5) * 0.7, 0.3, 1.0)
				a.take_damage(135.0 * falloff, killer, veh.vehicle_name + " BLAST", false)
	_hud.show_kill_feed("%s DESTROYED!" % veh.vehicle_name)


func _connect_actor_signals(actor: FighterActor) -> void:
	actor.shot_fired.connect(_on_shot_fired)
	actor.melee_swung.connect(_on_melee_swung)
	actor.eliminated.connect(_on_actor_eliminated)
	actor.hit_taken.connect(_on_actor_hit_taken)


func _on_actor_hit_taken(victim: FighterActor, attacker: FighterActor, dmg: float) -> void:
	if victim == _player and dmg > 1.0:
		_hud.flash_damage_vignette()
		_cam_kick = minf(0.55, _cam_kick + 0.16)
		if attacker != null and is_instance_valid(attacker) and attacker != _player:
			var to_a: Vector2 = Vector2(attacker.global_position.x - _player.global_position.x, attacker.global_position.z - _player.global_position.z)
			var rel_ang: float = angle_difference(_player.yaw, atan2(to_a.x, to_a.y))
			var dir_lbl := "AHEAD"
			if absf(rel_ang) > PI * 0.68: dir_lbl = "BEHIND"
			elif rel_ang > 0.45: dir_lbl = "LEFT FLANK"
			elif rel_ang < -0.45: dir_lbl = "RIGHT FLANK"
			if dmg >= 10.0:
				_hud.show_kill_feed("UNDER FIRE · %s (%dm)" % [dir_lbl, int(to_a.length())])


func _process(delta: float) -> void:
	if _stage == MatchStage.ENDED:
		return
	var dt: float = minf(delta, 0.05)
	_update_dynamic_resolution(delta)
	if _streak_t > 0.0:
		_streak_t = maxf(0.0, _streak_t - dt)
		if _streak_t <= 0.0:
			_kill_streak = 0
	if _player != null and _player.phase != FighterActor.Phase.DEAD:
		var l_delta: Vector2 = _hud.consume_look_delta()
		var sens: float = float(GameState.settings.get("general_sens", 1.0))
		if _player.phase == FighterActor.Phase.SKYDIVE or _player.phase == FighterActor.Phase.PARACHUTE:
			sens = float(GameState.settings.get("parachute_sens", 1.0))
		elif _is_scoped:
			sens = float(GameState.settings.get("scope_sens", 0.75)) * _player.get_effective_scope_sens_mult()

		# Smooth acceleration curve: 1:1 precision on micro head-drag, crisp acceleration on quick 180 flicks!
		var d_mag: float = l_delta.length()
		var accel: float = 1.0 + clampf((d_mag - 10.0) / 34.0, 0.0, 0.45) if d_mag > 10.0 else 1.0
		_player.yaw -= l_delta.x * 0.0046 * sens * accel
		_player.aim_pitch = clampf(_player.aim_pitch - l_delta.y * 0.0042 * sens * accel, -0.82, 0.78)

		# Smooth 0.08s glide onto enemy chest right after Scope ON (cancels immediately on player swipe!)
		if l_delta.length_squared() > 0.35:
			_scope_snap_target = null
			_scope_snap_t = 0.0
		elif _scope_snap_target != null and _scope_snap_t > 0.0 and is_instance_valid(_scope_snap_target):
			_scope_snap_t = maxf(0.0, _scope_snap_t - dt)
			var t_chest: Vector3 = _scope_snap_target.global_position + Vector3(0.0, lerpf(1.05, 0.74, _scope_snap_target.crouch_blend), 0.0)
			var yaw0: float = atan2(t_chest.x - _player.global_position.x, t_chest.z - _player.global_position.z)
			var right0 := Vector3(-cos(yaw0), 0.0, sin(yaw0))
			var cam_eye_y: float = lerpf(1.56, 1.06, _player.crouch_blend)
			var cam_p: Vector3 = _player.global_position + Vector3(0.0, cam_eye_y, 0.0) + right0 * 0.50
			var to_c: Vector3 = t_chest - cam_p
			var tyaw: float = atan2(to_c.x, to_c.z)
			var tpitch: float = clampf(atan2(to_c.y, maxf(0.5, Vector2(to_c.x, to_c.z).length())), -0.82, 0.78)
			var blend: float = minf(1.0, dt * 26.0)
			_player.yaw = lerp_angle(_player.yaw, tyaw, blend)
			_player.aim_pitch = lerpf(_player.aim_pitch, tpitch, blend)
			if _scope_snap_t <= 0.0:
				_scope_snap_target = null

		# Free Fire Soft Horizontal Assist ONLY when holding fire steady (never pulls down or blocks headshot swipe!)
		if _hud.is_firing_held and l_delta.length_squared() < 0.85:
			_apply_soft_aim_assist(dt)

		# Gentle weapon recoil recovery when trigger released or pause between taps
		if _recoil_recover > 0.0 and not _hud.is_firing_held:
			var step_r: float = minf(_recoil_recover, dt * 0.14)
			_player.aim_pitch = clampf(_player.aim_pitch - step_r, -0.82, 0.78)
			_recoil_recover -= step_r
		_cam_kick = maxf(0.0, _cam_kick - dt * 5.2)

		if _player._pivot != null:
			_player._pivot.rotation.y = _player.yaw
		var bloom: float = clampf(_player.fire_pulse * 6.5 + Vector2(_player.velocity.x, _player.velocity.z).length() * 0.6, 0.0, 10.0)
		_hud.set_crosshair_bloom(bloom)
	_update_damage_popups(dt)
	_update_blood_drops(dt)
	_update_camera(dt)
	_update_player_crosshair_ray()


func _has_los_to_point(from_pt: Vector3, to_pt: Vector3, target: FighterActor) -> bool:
	if not is_inside_tree():
		return false
	var space_st: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var qp := PhysicsRayQueryParameters3D.create(from_pt, to_pt)
	qp.exclude = [_player.get_rid()]
	var hit: Dictionary = space_st.intersect_ray(qp)
	if hit.is_empty():
		return true
	return hit.get("collider") == target


func _auto_select_scope_enemy() -> void:
	_scope_snap_target = null
	_scope_snap_t = 0.0
	if _player == null or (_player.phase != FighterActor.Phase.GROUND and _player.phase != FighterActor.Phase.WARMUP):
		return
	var wp_rng: float = clampf(float(ArmoryDB.get_weapon(_player.weapon_id).get("rng", 65.0)), 24.0, 110.0)
	var ap: float = _player.aim_pitch
	var y: float = _player.yaw
	var cam_fwd := Vector3(sin(y) * cos(ap), sin(ap), cos(y) * cos(ap)).normalized()
	var eye_pt: Vector3 = _player.global_position + Vector3(0.0, lerpf(1.56, 1.06, _player.crouch_blend), 0.0)
	var best_score: float = -1.0
	var best_target: FighterActor = null
	for a in _actors:
		if a == _player or (a.phase != FighterActor.Phase.GROUND and a.phase != FighterActor.Phase.WARMUP):
			continue
		if a.spawn_protect_t > 0.0:
			continue
		var chest_pos: Vector3 = a.global_position + Vector3(0.0, lerpf(1.05, 0.74, a.crouch_blend), 0.0)
		var d: float = eye_pt.distance_to(chest_pos)
		if d < 1.5 or d > wp_rng:
			continue
		var dir: Vector3 = (chest_pos - eye_pt) / d
		var dp: float = cam_fwd.dot(dir)
		if dp < 0.895:  # ~26.5 degree search cone around crosshair
			continue
		if not _has_los_to_point(eye_pt, chest_pos, a):
			continue
		var score: float = dp - d * 0.0008
		if score > best_score:
			best_score = score
			best_target = a
	if best_target == null:
		return
	# Strictly select enemy CHEST/BODY center (never head on auto-scope!) over smooth 0.08s glide
	_scope_snap_target = best_target
	_scope_snap_t = 0.085


func _apply_soft_aim_assist(dt: float) -> void:
	if _player.phase != FighterActor.Phase.GROUND and _player.phase != FighterActor.Phase.WARMUP:
		return
	var aim_fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw)).normalized()
	var best_dot: float = 0.994  # ~6 degree horizontal assist cone around body
	var best_yaw: float = _player.yaw
	for a in _actors:
		if a == _player or (a.phase != FighterActor.Phase.GROUND and a.phase != FighterActor.Phase.WARMUP):
			continue
		var d: float = _player.global_position.distance_to(a.global_position)
		if d > 52.0 or d < 1.5:
			continue
		var dir2 := Vector3(a.global_position.x - _player.global_position.x, 0.0, a.global_position.z - _player.global_position.z).normalized()
		var dp: float = aim_fwd.dot(dir2)
		if dp > best_dot:
			best_dot = dp
			best_yaw = atan2(dir2.x, dir2.z)
	if best_dot > 0.994:
		_player.yaw = lerp_angle(_player.yaw, best_yaw, minf(1.0, dt * 2.8))


func _update_player_crosshair_ray() -> void:
	if _camera == null or _player == null or not is_inside_tree():
		return
	var space_st: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var cam_pos: Vector3 = _camera.global_position
	var cam_fwd: Vector3 = (-_camera.global_transform.basis.z).normalized()
	var start_offset: float = 1.95 if _is_scoped else 3.55
	var ray_o: Vector3 = cam_pos + cam_fwd * minf(start_offset, 2.2)
	var far_pt: Vector3 = ray_o + cam_fwd * 140.0
	var qp := PhysicsRayQueryParameters3D.create(ray_o, far_pt)
	qp.exclude = [_player.get_rid()]
	var hit: Dictionary = space_st.intersect_ray(qp)
	_player.aim_ray_origin = ray_o
	_player.aim_ray_dir = cam_fwd
	_player.aim_world_target = hit["position"] as Vector3 if not hit.is_empty() else far_pt
	_player.has_aim_target = true

	# Live Target Reticle Color + Scoped Rangefinder readout (blocked cleanly by walls)
	var t_zone: int = 0
	var t_dist: float = 0.0
	var max_wall_d: float = 110.0
	if not hit.is_empty():
		var hp_hit: Vector3 = hit["position"] as Vector3
		var col: Object = hit.get("collider")
		if col is FighterActor:
			var fa := col as FighterActor
			if (fa.phase == FighterActor.Phase.GROUND or fa.phase == FighterActor.Phase.WARMUP) and fa.spawn_protect_t <= 0.0:
				var hp_y: float = hp_hit.y - fa.global_position.y
				var hs_cut: float = lerpf(1.34, 0.94, fa.crouch_blend)
				t_zone = 2 if hp_y >= hs_cut else 1
				t_dist = _player.global_position.distance_to(fa.global_position)
				max_wall_d = ray_o.distance_to(hp_hit) + 0.35
		else:
			max_wall_d = ray_o.distance_to(hp_hit) + 0.10
	if t_zone != 2:
		for a in _actors:
			if a == _player or (a.phase != FighterActor.Phase.GROUND and a.phase != FighterActor.Phase.WARMUP) or a.spawn_protect_t > 0.0:
				continue
			var hc: Vector3 = a.global_position + Vector3(0.0, lerpf(1.50, 1.04, a.crouch_blend), 0.0)
			var th: float = _player._ray_sphere_dist(ray_o, cam_fwd, hc, 0.25)
			if th > 0.4 and th < max_wall_d:
				t_zone = 2
				t_dist = _player.global_position.distance_to(a.global_position)
				break
	_hud.set_target_reticle(t_zone, t_dist)


func _physics_process(delta: float) -> void:
	if _stage == MatchStage.ENDED:
		return

	_frame_idx += 1
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_update_tracers(delta)
	_update_grenades(delta)
	_update_shields(delta)
	_update_blasts(delta)
	_update_smoke_clouds(delta)

	# Handle 10-Second Pre-Match Warmup Countdown -> Cargo Plane Transition
	if _stage == MatchStage.WARMUP:
		_warmup_timer -= delta
		if _warmup_timer <= 0.0:
			_begin_plane_flight()

	# Cargo Plane Flight & Bot Auto-Ejection
	if _plane_active and _plane_node != null:
		_plane_elapsed += delta
		var frac: float = clampf(_plane_elapsed / PLANE_DURATION, 0.0, 1.0)
		var p_pos: Vector3 = PLANE_START.lerp(PLANE_END, frac)
		_plane_node.global_position = p_pos
		var f_dir: Vector3 = (PLANE_END - PLANE_START).normalized()
		_plane_node.look_at(p_pos + f_dir, Vector3.UP)

		for b in _bots:
			if b.phase == FighterActor.Phase.PLANE and _plane_elapsed >= b.eject_delay:
				_eject_actor(b)
		if frac >= 0.94 and _player != null and _player.phase == FighterActor.Phase.PLANE:
			_eject_actor(_player)
		if frac >= 1.0:
			_plane_active = false
			_plane_node.visible = false

	# Step Player Physics & Loot
	if _player != null and _player.phase != FighterActor.Phase.DEAD:
		_map.player_focus_pos = _player.global_position
		var j_now: bool = _want_jump_player
		_want_jump_player = false
		_player.step_fighter(delta, _hud.move_vec, j_now, _hud.is_firing_held, space_state, _actors, _camera.global_position, _frame_idx)
		if _player.active_vehicle == null:
			if _player.phase == FighterActor.Phase.GROUND or _player.phase == FighterActor.Phase.WARMUP:
				_check_loot_pickup(_player)
			_update_player_footsteps(delta)
		else:
			_step_cd = 0.0

	# Step Vehicles (Player + AI Bot Driving + Wrecks)
	for vi in range(_vehicles.size() - 1, -1, -1):
		var veh: VehicleActor = _vehicles[vi]
		if not is_instance_valid(veh):
			_vehicles.remove_at(vi)
			continue
		if _player != null and veh.driver == _player:
			veh.step_vehicle(delta, _hud.move_vec.y, _hud.move_vec.x, _actors)
		elif veh.driver != null and is_instance_valid(veh.driver):
			var d_bot: FighterActor = veh.driver
			var to_dest: Vector3 = d_bot.bot_goal - veh.global_position
			to_dest.y = 0.0
			var desired_y: float = atan2(to_dest.x, to_dest.z)
			var steer_b: float = clampf(-angle_difference(veh.yaw, desired_y) * 2.2, -1.0, 1.0)
			# Avoid plunging blindly into Ainta Lake center while driving!
			var ahead_x: float = veh.global_position.x + sin(veh.yaw) * 15.0
			var ahead_z: float = veh.global_position.z + cos(veh.yaw) * 15.0
			if KeraniganjMap.AINTA_LAKE_RECT.has_point(Vector2(ahead_x, ahead_z)):
				steer_b = 1.0 if (d_bot.actor_id % 2 == 0) else -1.0
			veh.step_vehicle(delta, 0.86 if to_dest.length() > 14.0 else 0.0, steer_b, _actors)
		else:
			veh.step_vehicle(delta, 0.0, 0.0, _actors)
		if veh.is_wreck and veh.wreck_ttl <= 0.0:
			veh.queue_free()
			_vehicles.remove_at(vi)

	# Count active bots currently engaging player (Token system: max 2 attackers on player!)
	var pl_attackers: Array = [0]
	for b in _bots:
		if b.phase == FighterActor.Phase.GROUND and b.bot_target == _player:
			pl_attackers[0] = int(pl_attackers[0]) + 1

	# Step 49 Bots (Humanized BR AI with reaction time, LOS, burst pause, slow turn rate & knockdown collapse)
	for b_i in _bots.size():
		var bot: FighterActor = _bots[b_i]
		if bot.phase == FighterActor.Phase.DEAD:
			bot.step_collapse(delta)
			continue
		if bot.phase == FighterActor.Phase.PLANE:
			continue
		# Far bots only need 30 Hz simulation; halves GDScript AI + physics cost.
		if _player != null and ((_frame_idx + b_i) % 2) != 0:
			if bot.global_position.distance_squared_to(_player.global_position) > 3600.0:
				continue
		var ai_in: Dictionary = _compute_bot_ai(bot, delta, (b_i + _frame_idx) % 6 == 0, space_state, pl_attackers)
		bot.step_fighter(delta, ai_in["move"] as Vector2, bool(ai_in["jump"]), bool(ai_in["fire"]), space_state, _actors, _camera.global_position, _frame_idx)
		if bot.phase == FighterActor.Phase.GROUND:
			_check_loot_pickup(bot)

	# Match Clock + 6-Stage 10-Minute Safe Zone Shrink & Storm Tick
	if _stage == MatchStage.MATCH:
		_match_elapsed += delta
		_update_safe_zone(delta)
		_update_airdrops(delta)

	_update_hud_banner()


func _update_airdrops(delta: float) -> void:
	while _airdrop_idx < _airdrop_times.size() and _match_elapsed >= _airdrop_times[_airdrop_idx]:
		_airdrop_idx += 1
		_launch_airdrop()
	for i in range(_airdrops.size() - 1, -1, -1):
		var ad: Dictionary = _airdrops[i]
		var node: Node3D = ad.get("node") as Node3D
		if node == null:
			_airdrops.remove_at(i)
			continue
		if not bool(ad.get("landed", false)):
			ad["t"] = float(ad["t"]) + delta
			var k: float = clampf(float(ad["t"]) / float(ad["dur"]), 0.0, 1.0)
			# Accelerating descent with a gentle parachute sway.
			var y: float = lerpf(float(ad["from_y"]), float(ad["to_y"]), k * k)
			var sway: float = sin(float(ad["t"]) * 1.7) * (1.0 - k) * 1.5
			node.global_position = Vector3(float(ad["x"]) + sway, y, float(ad["z"]) + sway * 0.6)
			if k >= 1.0:
				_land_airdrop(ad)
		else:
			ad["life"] = float(ad["life"]) - delta
			if float(ad["life"]) <= 0.0:
				node.queue_free()
				_airdrops.remove_at(i)


func _launch_airdrop() -> void:
	var ang: float = randf() * TAU
	var rad: float = sqrt(randf()) * maxf(46.0, _zone_radius * 0.60)
	var px: float = clampf(_zone_center.x + cos(ang) * rad, -KeraniganjMap.MAP_HALF + 45.0, KeraniganjMap.MAP_HALF - 45.0)
	var pz: float = clampf(_zone_center.y + sin(ang) * rad, -KeraniganjMap.MAP_HALF + 45.0, KeraniganjMap.MAP_HALF - 45.0)
	var gy: float = maxf(KeraniganjMap.WATER_LEVEL + 0.8, KeraniganjMap.get_terrain_height(px, pz))

	var node := Node3D.new()
	node.name = "SupplyAirdrop"

	var crate: Node3D = HumanoidPoser._spawn_cosmetic_glb(
		"res://assets/models/props/airdrop.glb", 1.9,
		Color(1.0, 0.78, 0.22), Color(1.0, 0.92, 0.55), false)
	if crate == null:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(1.3, 1.0, 1.3)
		box.mesh = bm
		var bmat := StandardMaterial3D.new()
		bmat.albedo_color = Color(0.95, 0.66, 0.16)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.55, 0.10)
		bmat.emission_energy_multiplier = 0.9
		box.material_override = bmat
		node.add_child(box)
	else:
		node.add_child(crate)

	# Orange canopy + four ropes.
	var canopy := Node3D.new()
	canopy.name = "Canopy"
	var dome := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 2.05
	sphere.height = 1.6
	sphere.is_hemisphere = true
	dome.mesh = sphere
	var dmat := StandardMaterial3D.new()
	dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dmat.albedo_color = Color(1.0, 0.52, 0.12)
	dmat.emission_enabled = true
	dmat.emission = Color(1.0, 0.42, 0.10)
	dmat.emission_energy_multiplier = 0.7
	dmat.cull_mode = BaseMaterial3D.CULL_DISABLED
	dome.material_override = dmat
	dome.position.y = 4.6
	canopy.add_child(dome)
	for s in [-1.0, 1.0]:
		for t in [-1.0, 1.0]:
			var rope := MeshInstance3D.new()
			var rope_mesh := CylinderMesh.new()
			rope_mesh.top_radius = 0.018
			rope_mesh.bottom_radius = 0.018
			rope_mesh.height = 3.6
			rope.mesh = rope_mesh
			var rmat := StandardMaterial3D.new()
			rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			rmat.albedo_color = Color(0.72, 0.68, 0.62, 0.8)
			rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			rope.material_override = rmat
			rope.position = Vector3(s * 0.95, 2.6, t * 0.95)
			rope.rotation_degrees = Vector3(t * 12.0, 0.0, -s * 12.0)
			canopy.add_child(rope)
	node.add_child(canopy)

	# Smoke trail that follows the falling crate.
	var smoke := CPUParticles3D.new()
	smoke.name = "Smoke"
	smoke.amount = 44
	smoke.lifetime = 1.8
	smoke.local_coords = false
	smoke.emission_shape = CPUParticles3D.EMISSION_SHAPE_SPHERE
	smoke.emission_sphere_radius = 0.5
	smoke.direction = Vector3(0.0, -1.0, 0.0)
	smoke.spread = 22.0
	smoke.gravity = Vector3(0.0, -1.2, 0.0)
	smoke.initial_velocity_min = 0.4
	smoke.initial_velocity_max = 1.1
	smoke.scale_amount_min = 0.7
	smoke.scale_amount_max = 1.8
	var puff := QuadMesh.new()
	puff.size = Vector2(1.1, 1.1)
	var pm := StandardMaterial3D.new()
	pm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	pm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	pm.albedo_color = Color(0.92, 0.92, 0.94, 0.35)
	pm.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	pm.disable_receive_shadows = true
	puff.material = pm
	smoke.mesh = puff
	smoke.position.y = -0.6
	node.add_child(smoke)

	node.global_position = Vector3(px, gy + 96.0, pz)
	add_child(node)
	_airdrops.append({
		"node": node, "x": px, "z": pz, "gy": gy, "t": 0.0, "dur": 13.5,
		"from_y": gy + 96.0, "to_y": gy + 0.75, "landed": false, "life": 0.0,
	})
	_hud.show_kill_feed("SUPPLY AIRDROP INBOUND · HIGH-TIER LOOT")
	GameState.play_sfx(self, "ui")


func _land_airdrop(ad: Dictionary) -> void:
	ad["landed"] = true
	ad["life"] = 55.0
	var px: float = float(ad["x"])
	var pz: float = float(ad["z"])
	var gy: float = float(ad["gy"])
	var node: Node3D = ad.get("node") as Node3D
	if node != null:
		node.global_position = Vector3(px, gy + 0.75, pz)
		var canopy: Node = node.get_node_or_null("Canopy")
		if canopy != null:
			canopy.queue_free()
		var smoke: CPUParticles3D = node.get_node_or_null("Smoke") as CPUParticles3D
		if smoke != null:
			smoke.emitting = false

		# Amber beacon so the crate reads from across the island.
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.55
		cyl.bottom_radius = 0.95
		cyl.height = 46.0
		beam.mesh = cyl
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		bmat.albedo_color = Color(1.0, 0.62, 0.12, 0.22)
		bmat.emission_enabled = true
		bmat.emission = Color(1.0, 0.55, 0.10)
		bmat.emission_energy_multiplier = 1.4
		bmat.cull_mode = BaseMaterial3D.CULL_DISABLED
		beam.material_override = bmat
		beam.position.y = 23.0
		node.add_child(beam)

		var glow := OmniLight3D.new()
		glow.light_color = Color(1.0, 0.66, 0.22)
		glow.light_energy = 2.6
		glow.omni_range = 11.0
		glow.position.y = 2.0
		node.add_child(glow)

	# Burst of high-tier loot in a ring around the crate.
	var drops: Array[String] = ["awm", "groza", "scope_8x", "armor", "medkit", "shield", "ammo_pack"]
	drops.shuffle()
	for i in mini(7, drops.size()):
		var a: float = TAU * float(i) / 7.0 + randf_range(-0.28, 0.28)
		var rr: float = randf_range(1.5, 3.0)
		var lx: float = px + cos(a) * rr
		var lz: float = pz + sin(a) * rr
		var ly: float = maxf(KeraniganjMap.WATER_LEVEL + 0.5, KeraniganjMap.get_terrain_height(lx, lz)) + 0.4
		_map.spawn_loot(drops[i], Vector3(lx, ly, lz), randf() * TAU)

	# Nearby bots contest the drop, creating a natural firefight.
	for b in _bots:
		if b.phase != FighterActor.Phase.GROUND:
			continue
		if b.global_position.distance_squared_to(Vector3(px, b.global_position.y, pz)) < 12100.0:
			b.bot_goal = Vector3(px, 0.0, pz)

	_hud.show_kill_feed("SUPPLY AIRDROP LANDED · CONTEST THE BEACON")
	GameState.play_sfx(self, "land")


func _update_dynamic_resolution(delta: float) -> void:
	_perf_accum += delta
	_perf_frames += 1
	if _perf_accum < 1.5:
		return
	var fps: float = float(_perf_frames) / maxf(0.01, _perf_accum)
	_perf_accum = 0.0
	_perf_frames = 0
	var vp := get_viewport()
	if vp == null:
		return
	var target: float = _dyn_scale
	if fps < 48.0:
		target = maxf(0.45, _dyn_scale - 0.06)
	elif fps > 57.0:
		target = minf(_dyn_base, _dyn_scale + 0.03)
	if absf(target - _dyn_scale) > 0.001:
		_dyn_scale = target
		vp.scaling_3d_scale = _dyn_scale


func _update_player_footsteps(delta: float) -> void:
	if _player == null:
		return
	var grounded: bool = _player.is_on_floor()
	if _was_airborne and grounded and not _player.is_swimming:
		GameState.play_sfx(self, "land")
	_was_airborne = not grounded
	var spd: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	if _player.is_swimming:
		if spd > 1.0:
			_step_cd -= delta
			if _step_cd <= 0.0:
				_step_cd = 0.55
				GameState.play_sfx(self, "swim")
		return
	if not grounded or spd < 1.4:
		_step_cd = 0.0
		return
	_step_cd -= delta
	if _step_cd <= 0.0:
		_step_cd = clampf(0.58 - spd * 0.035, 0.28, 0.52)
		GameState.play_sfx(self, "step")


func _begin_plane_flight() -> void:
	_stage = MatchStage.MATCH
	_match_elapsed = 0.0
	_airdrop_idx = 0
	_airdrops.clear()
	_plane_node = _map.spawn_cargo_plane()
	_plane_node.global_position = PLANE_START
	_plane_elapsed = 0.0
	_plane_active = true
	for a in _actors:
		a.hp = a.max_hp
		a.prepare_drop_loadout(GameState.selected_weapon if a.is_player else "", GameState.selected_katana if a.is_player else "katana_%d" % (a.actor_id % 10))
		a.set_phase(FighterActor.Phase.PLANE)
		a.global_position = PLANE_START
	_hud.show_kill_feed("DROP OVER KERANIGANJ · 4.5s SAFE SHIELD ON LANDING!")


func _eject_actor(actor: FighterActor) -> void:
	var drop_origin: Vector3 = _plane_node.global_position if _plane_node != null else Vector3(0, 118, 0)
	actor.global_position = drop_origin + Vector3(randf_range(-4.0, 4.0), -3.5, randf_range(-4.0, 4.0))
	if not actor.is_player:
		if _map.drop_targets.size() > 0 and (actor.actor_id % 3 != 0):
			actor.drop_target = _map.drop_targets[actor.actor_id % _map.drop_targets.size()] + Vector3(randf_range(-34.0, 34.0), 0.0, randf_range(-34.0, 34.0))
		else:
			actor.drop_target = Vector3(randf_range(-315.0, 315.0), 0.0, randf_range(-315.0, 315.0))
	actor.set_phase(FighterActor.Phase.SKYDIVE)


func _has_los(from_actor: FighterActor, to_actor: FighterActor, space_state: PhysicsDirectSpaceState3D) -> bool:
	var p0: Vector3 = from_actor.global_position + Vector3(0.0, 1.35, 0.0)
	var p1: Vector3 = to_actor.global_position + Vector3(0.0, 1.25, 0.0)
	var qp := PhysicsRayQueryParameters3D.create(p0, p1)
	qp.exclude = [from_actor.get_rid()]
	var hit: Dictionary = space_state.intersect_ray(qp)
	if hit.is_empty():
		return true
	var col: Object = hit.get("collider")
	return col == to_actor or (to_actor.active_vehicle != null and col == to_actor.active_vehicle)


func _compute_bot_ai(bot: FighterActor, delta: float, refresh_target: bool, space_state: PhysicsDirectSpaceState3D, pl_attackers: Array) -> Dictionary:
	if bot.phase == FighterActor.Phase.SKYDIVE or bot.phase == FighterActor.Phase.PARACHUTE:
		var to_d: Vector3 = bot.drop_target - bot.global_position
		to_d.y = 0.0
		if to_d.length_squared() > 4.0:
			bot.yaw = atan2(to_d.x, to_d.z)
		return {"move": Vector2(0.0, 1.0), "jump": false, "fire": false}

	bot.bot_think_t -= delta
	bot.bot_jump_t -= delta
	bot.bot_roam_t -= delta
	var skill: int = clampi(_bot_skill, 0, 2)
	var react_scale: float = float(BOT_REACT_SCALE[skill])
	var turn_scale: float = float(BOT_TURN_SCALE[skill])
	var miss_scale: float = float(BOT_MISS_SCALE[skill])
	var pause_scale: float = float(BOT_PAUSE_SCALE[skill])
	var want_jump: bool = false
	if bot.bot_jump_t <= 0.0:
		bot.bot_jump_t = randf_range(2.8, 6.2)
		want_jump = (bot.phase == FighterActor.Phase.WARMUP) or (randf() < 0.14)

	# Warmup Island: lively running, jumping, and light practice shooting!
	if bot.phase == FighterActor.Phase.WARMUP:
		if bot.bot_think_t <= 0.0:
			bot.bot_think_t = randf_range(1.4, 2.8)
			bot.bot_goal = KeraniganjMap.WARMUP_CENTER + Vector3(randf_range(-20.0, 20.0), 0.0, randf_range(-20.0, 20.0))
		var g_dir: Vector3 = bot.bot_goal - bot.global_position
		g_dir.y = 0.0
		if g_dir.length_squared() > 1.0:
			bot.yaw = lerp_angle(bot.yaw, atan2(g_dir.x, g_dir.z), minf(1.0, delta * 4.5))
		return {"move": Vector2(0.0, 0.85), "jump": want_jump, "fire": (randf() < 0.005)}

	# Bot Driving Vehicle: keep rotating toward distant POI / Safe Zone, exit on enemy or arrival!
	if bot.active_vehicle != null:
		var v: VehicleActor = bot.active_vehicle
		var exit_now: bool = v.is_wreck or v.hp < v.max_hp * 0.28 or bot.bot_roam_t <= 0.0
		if not exit_now and bot.global_position.distance_to(bot.bot_poi_goal) < 24.0:
			exit_now = true
		if not exit_now and refresh_target:
			for a in _actors:
				if a == bot or a.phase != FighterActor.Phase.GROUND or a.spawn_protect_t > 0.0:
					continue
				if bot.global_position.distance_to(a.global_position) < 40.0 and _has_los(bot, a, space_state):
					exit_now = true
					break
		if exit_now:
			bot.exit_vehicle()
		else:
			bot.bot_goal = bot.bot_poi_goal
			return {"move": Vector2.ZERO, "jump": false, "fire": false}

	# Self-heal when injured
	if bot.hp < 95.0 and (bot.bot_target == null or bot.hp < 50.0):
		for hk in ["medkit", "steak", "herb", "tiger", "mojo"]:
			if bot.consume_item(hk) != "":
				break

	# Clear invalid or shielded target
	if bot.bot_target != null:
		if not is_instance_valid(bot.bot_target) or bot.bot_target.phase != FighterActor.Phase.GROUND or bot.bot_target.spawn_protect_t > 0.0:
			bot.bot_target = null
		elif bot.global_position.distance_to(bot.bot_target.global_position) > 52.0:
			bot.bot_target = null

	# Ground Match Combat AI (Humanized Reaction + LOS + Token Cap + Turn Lag)
	if refresh_target:
		var best_enemy: FighterActor = null
		var best_d: float = 40.0 + float(_bot_skill) * 6.0
		for a in _actors:
			if a == bot or a.phase != FighterActor.Phase.GROUND or a.spawn_protect_t > 0.0:
				continue
			if a == _player and bot.bot_target != _player and int(pl_attackers[0]) >= 2:
				continue  # Token cap: max 2 bots engage player simultaneously!
			var d: float = bot.global_position.distance_to(a.global_position)
			if d < best_d and _has_los(bot, a, space_state):
				best_d = d
				best_enemy = a
		if best_enemy != bot.bot_target:
			if bot.bot_target == _player:
				pl_attackers[0] = maxi(0, int(pl_attackers[0]) - 1)
			bot.bot_target = best_enemy
			if best_enemy != null:
				if best_enemy == _player:
					pl_attackers[0] = int(pl_attackers[0]) + 1
				# Humanized reaction delay before locking/firing + aim jitter bias
				bot.bot_react_t = randf_range(0.65, 1.20) * react_scale
				bot.bot_burst_shots = 0
				bot.bot_miss_bias = Vector2(randf_range(-0.15, 0.15), randf_range(-0.08, 0.12)) * miss_scale

	if bot.bot_target != null:
		var target := bot.bot_target
		var to_e: Vector3 = target.global_position - bot.global_position
		var dist_e: float = to_e.length()
		var desired_yaw: float = atan2(to_e.x, to_e.z)
		# Rate-limited turn speed so moving sideways dodges shots naturally!
		bot.yaw = lerp_angle(bot.yaw, desired_yaw, minf(1.0, delta * 3.1 * turn_scale))
		var desired_pitch: float = clampf((target.global_position.y - bot.global_position.y) / maxf(4.0, dist_e), -0.35, 0.35)
		bot.aim_pitch = lerpf(bot.aim_pitch, desired_pitch, minf(1.0, delta * 3.5))

		if bot.bot_think_t <= 0.0:
			bot.bot_think_t = randf_range(0.9, 2.0)
			bot.bot_strafe_dir = -bot.bot_strafe_dir

		var bot_is_melee: bool = bool(ArmoryDB.get_weapon(bot.weapon_id).get("melee", false))
		var target_in_smoke: bool = _is_in_smoke(target.global_position)
		var facing_ok: bool = absf(angle_difference(bot.yaw, desired_yaw)) < 0.36
		var can_fire_now: bool = (bot.bot_react_t <= 0.0) and (bot.bot_pause_t <= 0.0) and facing_ok and (not target_in_smoke)
		var in_range: bool = dist_e < (3.0 if bot_is_melee else 38.0)
		var want_fire: bool = can_fire_now and in_range
		if want_fire and bot.fire_cd <= 0.0:
			bot.bot_burst_shots += 1
			if bot.bot_burst_shots >= (2 if bot_is_melee else 3):
				bot.bot_burst_shots = 0
				bot.bot_pause_t = randf_range(1.20, 2.05) * pause_scale
				bot.bot_miss_bias = Vector2(randf_range(-0.16, 0.16), randf_range(-0.08, 0.14)) * miss_scale

		var move_fwd: float = 0.85 if dist_e > 12.0 else (-0.30 if dist_e < 5.5 and not bot_is_melee else 0.72)
		return {"move": Vector2(bot.bot_strafe_dir * 0.60, move_fwd), "jump": want_jump, "fire": want_fire}

	# Roam across Keraniganj POIs, seek Loot, enter Vehicles for long travel & stay in Safe Zone
	var p2 := Vector2(bot.global_position.x, bot.global_position.z)
	if p2.distance_to(_zone_center) > _zone_radius * 0.84:
		var ang_z: float = randf_range(-PI, PI)
		var rad_z: float = randf_range(8.0, maxf(18.0, _zone_radius * 0.45))
		bot.bot_poi_goal = Vector3(_zone_center.x + cos(ang_z) * rad_z, 0.0, _zone_center.y + sin(ang_z) * rad_z)
		bot.bot_roam_t = randf_range(14.0, 24.0)
	elif bot.bot_roam_t <= 0.0 or bot.bot_poi_goal.length_squared() < 1.0 or bot.global_position.distance_to(bot.bot_poi_goal) < 20.0:
		var poi: Dictionary = KeraniganjMap.POIS[(bot.actor_id + _frame_idx / 90 + randi()) % KeraniganjMap.POIS.size()]
		var pp: Vector2 = poi["pos"] as Vector2
		if pp.distance_to(_zone_center) > _zone_radius * 0.90:
			pp = _zone_center + (pp - _zone_center).normalized() * maxf(12.0, _zone_radius * 0.55)
		bot.bot_poi_goal = Vector3(pp.x + randf_range(-28.0, 28.0), 0.0, pp.y + randf_range(-28.0, 28.0))
		bot.bot_poi_goal.x = clampf(bot.bot_poi_goal.x, -KeraniganjMap.MAP_HALF + 20.0, KeraniganjMap.MAP_HALF - 20.0)
		bot.bot_poi_goal.z = clampf(bot.bot_poi_goal.z, -KeraniganjMap.MAP_HALF + 20.0, KeraniganjMap.MAP_HALF - 20.0)
		bot.bot_roam_t = randf_range(18.0, 32.0)

	# Check nearby unoccupied vehicle when traveling far (> 85m)
	var dist_poi: float = bot.global_position.distance_to(bot.bot_poi_goal)
	var nav_goal: Vector3 = bot.bot_poi_goal
	if dist_poi > 85.0:
		var best_v: VehicleActor = null
		var best_vd: float = 28.0
		for v in _vehicles:
			if not is_instance_valid(v) or v.is_wreck or v.driver != null:
				continue
			var dv: float = bot.global_position.distance_to(v.global_position)
			if dv < best_vd:
				best_vd = dv
				best_v = v
		if best_v != null:
			if best_vd < 3.6:
				bot.enter_vehicle(best_v)
				bot.bot_goal = bot.bot_poi_goal
				bot.bot_roam_t = randf_range(14.0, 24.0)
				return {"move": Vector2.ZERO, "jump": false, "fire": false}
			nav_goal = best_v.global_position

	# Also gravitate toward nearby gun/medkit/armor loot if still under-equipped
	if nav_goal == bot.bot_poi_goal and (not bot.has_any_gun() or bot.armor < 50.0 or bot.hp < 100.0):
		var best_lp := Vector3.ZERO
		var best_ld: float = 22.0
		for item in _map.loot_items:
			if not bool(item.get("active", false)):
				continue
			var lp: Vector3 = item["pos"] as Vector3
			var dl: float = bot.global_position.distance_to(lp)
			if dl < best_ld:
				best_ld = dl
				best_lp = lp
		if best_lp != Vector3.ZERO:
			nav_goal = best_lp

	bot.bot_goal = nav_goal
	# Bridge-aware River Crossing Navigation for bots & bot vehicles
	var rz_here: float = KeraniganjMap.river_center_z(bot.global_position.x)
	var rz_goal: float = KeraniganjMap.river_center_z(nav_goal.x)
	var crosses_river: bool = ((bot.global_position.z - rz_here) * (nav_goal.z - rz_goal) < -18.0) and bot.global_position.distance_to(nav_goal) > 65.0
	if crosses_river and absf(bot.global_position.z - rz_here) < 62.0:
		var best_bx: float = -20.0
		var best_bd: float = 99999.0
		for bx in [-225.0, -125.0, -20.0, 85.0, 168.0]:
			var bd: float = absf(bot.global_position.x - bx)
			if bd < best_bd:
				best_bd = bd
				best_bx = bx
		if best_bd > 8.0 and best_bd < 85.0:
			var side_sign: float = 1.0 if bot.global_position.z >= rz_here else -1.0
			bot.bot_goal = Vector3(best_bx, 0.0, KeraniganjMap.river_center_z(best_bx) + side_sign * 18.0)
	var dir_g: Vector3 = bot.bot_goal - bot.global_position
	dir_g.y = 0.0
	if dir_g.length_squared() > 2.0:
		bot.yaw = lerp_angle(bot.yaw, atan2(dir_g.x, dir_g.z), minf(1.0, delta * 4.0))
		return {"move": Vector2(0.0, 0.90), "jump": want_jump, "fire": false}
	return {"move": Vector2.ZERO, "jump": false, "fire": false}


func _check_loot_pickup(actor: FighterActor) -> void:
	# Check Bonfire Steak Stations for player (100% HP roast steak!)
	if actor.is_player:
		for bf in _map.bonfires:
			if float(bf.get("cd", 0.0)) > 0.0:
				continue
			var bp: Vector3 = bf["pos"] as Vector3
			if actor.global_position.distance_squared_to(bp) < 7.8:
				bf["cd"] = 14.0
				if actor.hp < actor.max_hp:
					actor.hp = actor.max_hp
					GameState.play_sfx(self, "ui")
					_hud.show_kill_feed("ATE BONFIRE BEEF STEAK! 100% HP RESTORED!")
				else:
					actor.consumables["steak"] = int(actor.consumables.get("steak", 0)) + 1
					GameState.play_sfx(self, "ui")
					_hud.show_kill_feed("Packed Bonfire Beef Steak (+1)")
				break

	if actor.is_player and not bool(GameState.settings.get("auto_pickup", true)):
		return
	# Bots only need to test loot a few times per second; 49 actors x every loot item
	# every physics frame is the single biggest avoidable CPU cost on phones.
	if not actor.is_player and ((actor.actor_id + _frame_idx) % 6) != 0:
		return
	for item in _map.loot_items:
		if not bool(item.get("active", false)):
			continue
		var lp: Vector3 = item["pos"] as Vector3
		if actor.global_position.distance_squared_to(lp) < 4.4:
			var kind: String = str(item["kind"])
			var taken: bool = false
			if ArmoryDB.CONSUMABLES.has(kind):
				actor.consumables[kind] = int(actor.consumables.get(kind, 0)) + 1
				if actor.is_player:
					_hud.show_kill_feed("Picked up %s" % str(ArmoryDB.CONSUMABLES[kind]["name"]))
				taken = true
			elif kind == "ammo_pack":
				actor.reserve_ammo += 45
				if actor.is_player:
					_hud.show_kill_feed("Picked up +45 Bullets")
				taken = true
			elif kind.begins_with("scope") or kind.begins_with("acc_"):
				if actor.is_player:
					var amsg: String = actor.pickup_attachment(kind)
					if amsg != "":
						_hud.show_kill_feed(amsg)
						taken = true
				else:
					taken = true
			elif kind.begins_with("bomb"):
				actor.bomb_bag[kind] = int(actor.bomb_bag.get(kind, 0)) + 1
				if actor.is_player:
					_hud.show_kill_feed("Picked up %s" % str(ArmoryDB.get_bomb_spec(kind)["name"]))
				taken = true
			elif kind == "shield":
				actor.shields += 1
				if actor.is_player:
					_hud.show_kill_feed("Picked up Gloo-Wall Shield")
				taken = true
			elif kind == "armor":
				if actor.armor < 100.0:
					actor.armor = 100.0
					if actor.is_player:
						_hud.show_kill_feed("Picked up Tactical Vest")
					taken = true
			elif ArmoryDB.weapons().has(kind):
				var w_spec: Dictionary = ArmoryDB.get_weapon(kind)
				var bot_needs_gun: bool = (not actor.is_player) and (not bool(w_spec.get("melee", false))) and (not actor.has_any_gun() or actor.weapon_slots[1] == "")
				if actor.is_player or bot_needs_gun:
					var picked_lbl: String = actor.pickup_weapon(kind)
					if actor.is_player and picked_lbl != "":
						_hud.show_kill_feed("Picked up %s" % picked_lbl)
					taken = (picked_lbl != "")
			if taken:
				item["active"] = false
				var vis: Node3D = item.get("node") as Node3D
				if vis != null:
					vis.visible = false
				break


func _update_safe_zone(delta: float) -> void:
	var sched: Array = ZONE_SCHEDULE[_zone_stage]
	_zone_timer -= delta
	if _zone_timer <= 0.0:
		if not _zone_shrinking:
			_zone_shrinking = true
			_zone_start_c = _zone_center
			_zone_start_r = _zone_radius
			_zone_phase_dur = float(sched[1])
			_zone_timer = _zone_phase_dur
			if _player != null and _player.phase == FighterActor.Phase.GROUND:
				_hud.show_kill_feed("SAFE ZONE %d/6 SHRINKING NOW!" % (_zone_stage + 1))
		else:
			_zone_center = _next_center
			_zone_radius = _next_radius
			_map.update_zone_visual(_zone_center, _zone_radius)
			_zone_shrinking = false
			_zone_stage = mini(_zone_stage + 1, ZONE_SCHEDULE.size() - 1)
			var next_sched: Array = ZONE_SCHEDULE[_zone_stage]
			_zone_timer = float(next_sched[0])
			_next_radius = float(next_sched[2])
			var drift: float = clampf(_zone_radius * 0.25, 4.0, 52.0)
			_next_center = (_zone_center + Vector2(randf_range(-drift, drift), randf_range(-drift, drift))).clamp(Vector2(-240.0, -240.0), Vector2(240.0, 240.0))

	if _zone_shrinking:
		var frac: float = clampf(1.0 - _zone_timer / maxf(0.5, _zone_phase_dur), 0.0, 1.0)
		_zone_center = _zone_start_c.lerp(_next_center, frac)
		_zone_radius = lerpf(_zone_start_r, _next_radius, frac)
		_map.update_zone_visual(_zone_center, _zone_radius)

	_storm_tick_t += delta
	if _storm_tick_t >= 1.0:
		_storm_tick_t = 0.0
		var storm_dmg: float = float(ZONE_SCHEDULE[_zone_stage][3])
		for a in _actors:
			if a.phase == FighterActor.Phase.GROUND:
				var p2 := Vector2(a.global_position.x, a.global_position.z)
				if p2.distance_to(_zone_center) > _zone_radius:
					a.take_damage(storm_dmg, null, "BLUE ZONE")


func _update_camera(delta: float) -> void:
	if _camera == null or _player == null:
		return
	var in_air: bool = _player.phase == FighterActor.Phase.PLANE or _player.phase == FighterActor.Phase.SKYDIVE or _player.phase == FighterActor.Phase.PARACHUTE
	_camera.far = 540.0 if in_air else 335.0
	var h_spd: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var sc_fov: float = _player.get_effective_scope_fov() if _is_scoped else 58.0
	var run_fov: float = 64.5 if h_spd > 6.2 else (61.5 if h_spd > 3.6 else 58.0)
	var desired_fov: float = sc_fov if _is_scoped else (69.0 if _player.active_vehicle != null else run_fov)
	_camera.fov = lerpf(_camera.fov, desired_fov, minf(1.0, delta * 10.0))

	if _player.active_vehicle != null:
		var veh: VehicleActor = _player.active_vehicle
		var y_v: float = _player.yaw
		var back_v := Vector3(-sin(y_v), 0.0, -cos(y_v))
		var look_v: Vector3 = veh.global_position + Vector3(0.0, 1.35, 0.0)
		var cam_v: Vector3 = look_v + back_v * 6.8 + Vector3(0.0, 2.55, 0.0)
		cam_v.y = maxf(cam_v.y, KeraniganjMap.get_terrain_height(cam_v.x, cam_v.z) + 1.10)
		_camera.global_position = _camera.global_position.lerp(cam_v, minf(1.0, delta * 12.0))
		_camera.look_at(look_v, Vector3.UP)
		return

	if _player.phase == FighterActor.Phase.PLANE and _plane_node != null:
		var p_pos: Vector3 = _plane_node.global_position
		var cam_t: Vector3 = p_pos + Vector3(-18.0, 12.0, -24.0)
		_camera.global_position = _camera.global_position.lerp(cam_t, minf(1.0, delta * 6.0))
		_camera.look_at(p_pos, Vector3.UP)
		return

	if _player.phase == FighterActor.Phase.SKYDIVE or _player.phase == FighterActor.Phase.PARACHUTE:
		var yaw: float = _player.yaw
		var back := Vector3(-sin(yaw), 0.0, -cos(yaw))
		var target_pos: Vector3 = _player.global_position + back * 7.5 + Vector3(0.0, 5.2, 0.0)
		_camera.global_position = _camera.global_position.lerp(target_pos, minf(1.0, delta * 8.0))
		_camera.look_at(_player.global_position + Vector3(0.0, 1.2, 0.0), Vector3.UP)
		return

	# Over-right-shoulder Free Fire TPS Camera with crouch eye drop, kick spring, wall collision & spherical aim orbit
	var y: float = _player.yaw
	var ap: float = _player.aim_pitch
	var aim_fwd := Vector3(sin(y) * cos(ap), sin(ap), cos(y) * cos(ap)).normalized()
	var right := Vector3(-cos(y), 0.0, sin(y))
	var dist_back: float = 1.90 if _is_scoped else 3.55
	var shoulder_r: float = 0.48 if _is_scoped else 0.62
	var eye_h: float = lerpf(1.56, 1.06, _player.crouch_blend)
	var cam_pivot: Vector3 = _player.global_position + Vector3(0.0, eye_h, 0.0) + right * shoulder_r
	var shake_off := Vector3(0.0, _cam_kick * 0.06, 0.0) - aim_fwd * (_cam_kick * 0.14)
	var raw_cam: Vector3 = cam_pivot - aim_fwd * dist_back + Vector3(0.0, 0.14, 0.0) + shake_off
	raw_cam.y = maxf(KeraniganjMap.get_terrain_height(raw_cam.x, raw_cam.z) + 0.45, raw_cam.y)

	var space_st: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var qp := PhysicsRayQueryParameters3D.create(cam_pivot, raw_cam)
	qp.exclude = [_player.get_rid()]
	var hit: Dictionary = space_st.intersect_ray(qp)
	var final_cam: Vector3 = raw_cam
	if not hit.is_empty():
		var hp: Vector3 = hit["position"] as Vector3
		final_cam = cam_pivot.lerp(hp, 0.85)

	_camera.global_position = _camera.global_position.lerp(final_cam, minf(1.0, delta * (36.0 if _is_scoped else 26.0)))
	var look_target: Vector3 = cam_pivot + aim_fwd * 95.0
	_camera.look_at(look_target, Vector3.UP)


func _update_hud_banner() -> void:
	var alive_cnt := 0
	for a in _actors:
		if a.phase != FighterActor.Phase.DEAD:
			alive_cnt += 1

	var el_i: int = mini(int(_match_elapsed), int(TOTAL_MATCH_SECONDS))
	var mm_s: String = "%02d:%02d / 10:00" % [el_i / 60, el_i % 60]
	var banner := ""
	if _stage == MatchStage.WARMUP:
		banner = "PRE-MATCH ISLAND · %02ds  (RUN / JUMP / SHOOT!)" % ceili(maxf(0.0, _warmup_timer))
	elif _player.phase == FighterActor.Phase.PLANE:
		banner = "CARGO PLANE OVER KERANIGANJ · TAP JUMP TO DROP"
	elif _player.phase == FighterActor.Phase.SKYDIVE or _player.phase == FighterActor.Phase.PARACHUTE:
		var gh: float = KeraniganjMap.get_terrain_height(_player.global_position.x, _player.global_position.z)
		banner = "AIRDROP · ALTITUDE %dm" % int(maxf(0.0, _player.global_position.y - gh))
	elif _player.spawn_protect_t > 0.0:
		banner = "%s · SHIELD %.1fs" % [mm_s, _player.spawn_protect_t]
	elif _player.is_swimming:
		banner = "%s · SWIMMING IN BURIGANGA / LAKE" % mm_s
	elif _zone_shrinking:
		banner = "%s · SHRINK %d/6 · %02ds" % [mm_s, _zone_stage + 1, ceili(maxf(0.0, _zone_timer))]
	else:
		banner = "%s · ZONE %d/6 · %02ds" % [mm_s, _zone_stage + 1, ceili(maxf(0.0, _zone_timer))]

	var p_pos: Vector3 = _plane_node.global_position if _plane_node != null else Vector3.ZERO
	_hud.update_hud(_player, alive_cnt, banner, _player.phase, _zone_center, _zone_radius, _next_center, _next_radius, p_pos, _bots, _vehicles, _find_nearest_vehicle(4.8), _marker_active, _marker_pos)

	if _stage == MatchStage.MATCH and alive_cnt <= 1 and _player.phase != FighterActor.Phase.DEAD:
		_stage = MatchStage.ENDED
		_hud.show_end_screen(true, 1, _player.kills)


func _on_melee_swung(attacker: FighterActor, origin: Vector3, dir: Vector3, w_id: String, did_hit: bool, dmg_dealt: float) -> void:
	if did_hit:
		_spawn_blood_effect(origin + dir * 1.45, -dir, false)
	if attacker == _player and did_hit:
		_hud.flash_hit_marker(false)
		GameState.play_sfx(self, "hit_body")
		_cam_kick = minf(0.45, _cam_kick + 0.14)
		_spawn_dmg_popup(origin + dir * 1.65 + Vector3(0.0, 0.35, 0.0), dmg_dealt, false)
	# Pure melee arc/whack visual — NO bullets!
	var arc := MeshInstance3D.new()
	var sp := ArmoryDB.get_weapon(w_id)
	var is_whack: bool = str(sp.get("strike", "")) == "whack"
	if is_whack:
		var cm := CylinderMesh.new()
		cm.top_radius = 0.75 if did_hit else 0.45
		cm.bottom_radius = cm.top_radius
		cm.height = 0.08
		arc.mesh = cm
	else:
		var bm := BoxMesh.new()
		bm.size = Vector3(1.55, 0.06, 0.28)
		arc.mesh = bm
	var amat := StandardMaterial3D.new()
	amat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if sp.has("edge"):
		amat.albedo_color = sp["edge"] as Color
		amat.albedo_color.a = 0.72
	elif is_whack:
		amat.albedo_color = Color(0.95, 0.72, 0.34, 0.55)
	else:
		amat.albedo_color = Color(0.86, 0.94, 1.0, 0.65)
	arc.material_override = amat
	add_child(arc)
	arc.global_position = origin + dir * 1.15
	arc.look_at(origin + dir * 3.0, Vector3.UP)
	if not is_whack:
		arc.rotate_z(0.52)
	_tracers.append({"node": arc, "ttl": 0.14})


func _on_shot_fired(shooter: FighterActor, muzzle_pos: Vector3, hit_pos: Vector3, did_hit: bool, dmg_dealt: float, is_hs: bool, show_flash: bool) -> void:
	var seg: Vector3 = hit_pos - muzzle_pos
	var len_s: float = seg.length()
	var dir: Vector3 = seg / maxf(0.01, len_s)
	if did_hit:
		_spawn_blood_effect(hit_pos, -dir, is_hs)
	elif shooter == _player and len_s < 85.0:
		var spk := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.045; sm.height = 0.09
		spk.mesh = sm; spk.material_override = _flash_mat
		add_child(spk); spk.global_position = hit_pos
		_tracers.append({"node": spk, "ttl": 0.06})
	if shooter == _player:
		if show_flash:
			var kick_amt: float = (0.012 if not _is_scoped else 0.008) * _player.get_attachment_recoil_mult()
			var st: Dictionary = ArmoryDB.get_weapon(_player.weapon_id)
			if str(st.get("cat", "")) in ["SNIPER", "SHOTGUN"]:
				kick_amt *= 1.8
				_cam_kick = minf(0.55, _cam_kick + 0.24)
			else:
				_cam_kick = minf(0.35, _cam_kick + 0.08)
			_player.aim_pitch = clampf(_player.aim_pitch + kick_amt, -0.82, 0.78)
			_recoil_recover = minf(0.06, _recoil_recover + kick_amt)
		if did_hit:
			_hud.flash_hit_marker(is_hs)
			GameState.play_sfx(self, "hit_head" if is_hs else "hit_body")
			_spawn_dmg_popup(hit_pos + Vector3(0.0, 0.28, 0.0), dmg_dealt, is_hs)
	if len_s < 0.15:
		return
	# Small subtle flash ONLY right at gun barrel tip (never spamming orbs everywhere)
	if show_flash and (shooter == _player or (_camera != null and muzzle_pos.distance_to(_camera.global_position) < 38.0)):
		var flash := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.042; fm.height = 0.084
		flash.mesh = fm
		flash.material_override = _flash_mat
		add_child(flash)
		flash.global_position = muzzle_pos
		_tracers.append({"node": flash, "ttl": 0.032})

	if show_flash:
		var beam := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.012, 0.012, minf(len_s, 36.0))
		beam.mesh = bm
		beam.material_override = _tracer_mat
		add_child(beam)
		beam.global_position = muzzle_pos.lerp(hit_pos, 0.5)
		beam.look_at(hit_pos, Vector3.UP)
		_tracers.append({"node": beam, "ttl": 0.045})


func _spawn_blood_effect(pos: Vector3, out_dir: Vector3, is_hs: bool) -> void:
	var count: int = 7 if is_hs else 5
	var bmat: StandardMaterial3D = _blood_hs_mat if is_hs else _blood_mat
	for _i in count:
		var drop := MeshInstance3D.new()
		var sm := SphereMesh.new()
		var rad: float = randf_range(0.030, 0.058) if is_hs else randf_range(0.022, 0.044)
		sm.radius = rad; sm.height = rad * 2.0
		drop.mesh = sm
		drop.material_override = bmat
		add_child(drop)
		drop.global_position = pos + Vector3(randf_range(-0.08, 0.08), randf_range(-0.08, 0.08), randf_range(-0.08, 0.08))
		var vel: Vector3 = (out_dir * randf_range(1.2, 2.8) + Vector3(randf_range(-1.8, 1.8), randf_range(0.6, 2.6), randf_range(-1.8, 1.8)))
		_blood_drops.append({"node": drop, "vel": vel, "ttl": randf_range(0.24, 0.36)})


func _update_blood_drops(delta: float) -> void:
	for i in range(_blood_drops.size() - 1, -1, -1):
		var bd: Dictionary = _blood_drops[i]
		var ttl: float = float(bd["ttl"]) - delta
		bd["ttl"] = ttl
		var vel: Vector3 = bd["vel"] as Vector3
		vel.y -= 13.5 * delta
		bd["vel"] = vel
		var dn := bd["node"] as Node3D
		if dn != null and is_instance_valid(dn):
			dn.global_position += vel * delta
		if ttl <= 0.0:
			if dn != null and is_instance_valid(dn):
				dn.queue_free()
			_blood_drops.remove_at(i)


func _spawn_dmg_popup(pos: Vector3, dmg: float, is_hs: bool) -> void:
	if dmg <= 0.5:
		return
	var lbl := Label3D.new()
	var dmg_i: int = maxi(1, int(round(dmg)))
	lbl.text = "%d!" % dmg_i if is_hs else "%d" % dmg_i
	lbl.font_size = 58 if is_hs else 42
	lbl.outline_size = 10 if is_hs else 7
	lbl.outline_modulate = Color(0.05, 0.05, 0.05, 0.96)
	lbl.modulate = Color(1.0, 0.14, 0.14) if is_hs else Color(1.0, 0.94, 0.44)
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	lbl.no_depth_test = true
	add_child(lbl)
	lbl.global_position = pos + Vector3(randf_range(-0.18, 0.18), 0.16, randf_range(-0.18, 0.18))
	_dmg_popups.append({"node": lbl, "ttl": 0.65})


func _update_damage_popups(delta: float) -> void:
	for i in range(_dmg_popups.size() - 1, -1, -1):
		var d: Dictionary = _dmg_popups[i]
		var ttl: float = float(d["ttl"]) - delta
		d["ttl"] = ttl
		var ln := d["node"] as Label3D
		if ln != null and is_instance_valid(ln):
			ln.global_position.y += delta * 1.4
			ln.modulate.a = clampf(ttl * 2.2, 0.0, 1.0)
		if ttl <= 0.0:
			if ln != null and is_instance_valid(ln):
				ln.queue_free()
			_dmg_popups.remove_at(i)


func _update_tracers(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["ttl"] = float(_tracers[i]["ttl"]) - delta
		if float(_tracers[i]["ttl"]) <= 0.0:
			var n: Node3D = _tracers[i]["node"] as Node3D
			if n != null and is_instance_valid(n):
				n.queue_free()
			_tracers.remove_at(i)


func _on_actor_eliminated(victim: FighterActor, killer: FighterActor, weapon_used: String) -> void:
	# Drop Loot Death Crate grounded accurately on hills/valleys
	var vx: float = victim.global_position.x
	var vz: float = victim.global_position.z
	var vy: float = maxf(KeraniganjMap.WATER_LEVEL + 0.35, KeraniganjMap.get_terrain_height(vx, vz)) + 0.40
	var drop_gun: String = victim.primary_gun if victim.primary_gun != "" else "medkit"
	_map.spawn_loot(drop_gun, Vector3(vx - 0.6, vy, vz))
	_map.spawn_loot("ammo_pack", Vector3(vx + 0.7, vy, vz + 0.4))
	_map.spawn_loot("herb" if (victim.actor_id % 3 == 0) else "medkit", Vector3(vx, vy, vz - 0.7))

	var k_name: String = killer.actor_name if killer != null else "BLUE ZONE"
	if killer == _player:
		_kill_streak += 1
		_streak_t = 12.0
		var st_tag := ""
		if _kill_streak == 2: st_tag = " · DOUBLE KILL!"
		elif _kill_streak == 3: st_tag = " · TRIPLE KILL!"
		elif _kill_streak >= 4: st_tag = " · RAMPAGE x%d!" % _kill_streak
		_hud.show_kill_feed("ELIMINATED %s (%s)%s" % [victim.actor_name, weapon_used, st_tag])
	else:
		_hud.show_kill_feed("%s eliminated %s (%s)" % [k_name, victim.actor_name, weapon_used])

	if victim == _player:
		var alive_cnt := 1
		for a in _actors:
			if a.phase != FighterActor.Phase.DEAD:
				alive_cnt += 1
		_stage = MatchStage.ENDED
		_hud.show_end_screen(false, alive_cnt, _player.kills)


func _throw_player_bomb() -> void:
	if _player == null or (_player.phase != FighterActor.Phase.GROUND and _player.phase != FighterActor.Phase.WARMUP):
		return
	if _player.bomb_cd > 0.0:
		return
	var b_id: String = _player.consume_bomb()
	if b_id == "":
		_hud.show_kill_feed("No Bombs left!")
		return
	var b_spec: Dictionary = ArmoryDB.get_bomb_spec(b_id)
	_player.bomb_cd = 0.75
	_player.fire_pulse = 0.9
	GameState.play_sfx(self, "fist")

	var yaw: float = _player.yaw
	var pitch: float = clampf(_player.aim_pitch + 0.14, -0.4, 0.72)
	var throw_dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)).normalized()
	var start_pos: Vector3 = _player.global_position + Vector3(0.0, 1.45, 0.0) + throw_dir * 0.75

	var g_node := Node3D.new()
	var g_glb: Node3D = HumanoidPoser._spawn_cosmetic_glb(
		"res://assets/models/props/grenade.glb", 0.30,
		b_spec["col"] as Color, b_spec["glow"] as Color, b_id == "bomb_frag"
	)
	if g_glb != null:
		g_node.add_child(g_glb)
	else:
		var body := MeshInstance3D.new()
		var sm := SphereMesh.new(); sm.radius = 0.14; sm.height = 0.28
		body.mesh = sm
		var gmat := StandardMaterial3D.new(); gmat.albedo_color = b_spec["col"] as Color; body.material_override = gmat
		g_node.add_child(body)
	var beacon := MeshInstance3D.new()
	var bm := SphereMesh.new(); bm.radius = 0.045; bm.height = 0.09
	beacon.mesh = bm
	beacon.position = Vector3(0.0, 0.16, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = b_spec["glow"] as Color
	beacon.material_override = fmat
	g_node.add_child(beacon)

	add_child(g_node)
	g_node.global_position = start_pos
	var vel: Vector3 = throw_dir * 16.5 + Vector3(0.0, 5.4, 0.0)
	_grenades.append({"node": g_node, "pos": start_pos, "vel": vel, "ttl": 1.65, "age": 0.0, "owner": _player, "kind": b_id})


func _update_grenades(delta: float) -> void:
	for i in range(_grenades.size() - 1, -1, -1):
		var g: Dictionary = _grenades[i]
		var ttl: float = float(g["ttl"]) - delta
		var age: float = float(g["age"]) + delta
		var pos: Vector3 = g["pos"] as Vector3
		var vel: Vector3 = g["vel"] as Vector3
		vel.y -= 17.5 * delta
		pos += vel * delta
		var ground_y: float = KeraniganjMap.get_terrain_height(pos.x, pos.z) + 0.16
		if pos.y <= ground_y:
			pos.y = ground_y
			vel.y = absf(vel.y) * 0.32
			vel.x *= 0.65
			vel.z *= 0.65
		g["pos"] = pos
		g["vel"] = vel
		g["ttl"] = ttl
		g["age"] = age
		var gn := g["node"] as Node3D
		if gn != null and is_instance_valid(gn):
			gn.global_position = pos
			gn.rotate_x(delta * 8.0)
			gn.rotate_z(delta * 5.0)

		var hit_enemy := false
		if age > 0.25:
			for a in _actors:
				if a != g["owner"] and (a.phase == FighterActor.Phase.GROUND or a.phase == FighterActor.Phase.WARMUP):
					if a.global_position.distance_to(pos) < 1.35:
						hit_enemy = true
						break

		if ttl <= 0.0 or hit_enemy:
			_explode_grenade(pos, g["owner"] as FighterActor, str(g.get("kind", "bomb_frag")))
			if gn != null and is_instance_valid(gn):
				gn.queue_free()
			_grenades.remove_at(i)


func _explode_grenade(pos: Vector3, owner: FighterActor, kind: String) -> void:
	GameState.play_sfx(self, "boom" if kind != "bomb_smoke" else "shield")
	var b_spec: Dictionary = ArmoryDB.get_bomb_spec(kind)

	if kind == "bomb_smoke":
		for k in 4:
			var sm_n := MeshInstance3D.new()
			var smm := SphereMesh.new()
			smm.radius = 2.8; smm.height = 4.6
			sm_n.mesh = smm
			var smat := StandardMaterial3D.new()
			smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			smat.albedo_color = Color(0.76, 0.80, 0.84, 0.64)
			sm_n.material_override = smat
			add_child(sm_n)
			sm_n.global_position = pos + Vector3(randf_range(-1.4, 1.4), 1.4, randf_range(-1.4, 1.4))
			_smoke_clouds.append({"node": sm_n, "mat": smat, "pos": pos, "ttl": 10.0})
		_hud.show_kill_feed("Deployed Smoke Cover!")
		return

	var blast := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.1; sm.height = 2.2
	blast.mesh = sm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = b_spec["glow"] as Color
	bmat.albedo_color.a = 0.82
	blast.material_override = bmat
	add_child(blast)
	blast.global_position = pos + Vector3(0.0, 0.6, 0.0)
	_blasts.append({"node": blast, "mat": bmat, "age": 0.0, "dur": 0.52})

	# Ground Shockwave Ring
	var ring := MeshInstance3D.new()
	var tm := TorusMesh.new(); tm.inner_radius = 0.7; tm.outer_radius = 1.05
	ring.mesh = tm; ring.scale.y = 0.18
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rmat.albedo_color = Color(1.0, 0.78, 0.34, 0.65)
	ring.material_override = rmat
	add_child(ring)
	ring.global_position = pos + Vector3(0.0, 0.25, 0.0)
	_blasts.append({"node": ring, "mat": rmat, "age": 0.0, "dur": 0.45})

	if kind == "bomb_acid":
		for s_i in range(_shields.size() - 1, -1, -1):
			var sn := _shields[s_i]["node"] as Node3D
			if sn != null and is_instance_valid(sn) and sn.global_position.distance_to(pos) <= 8.0:
				sn.queue_free()
				_shields.remove_at(s_i)

	var max_r: float = 8.5 if kind == "bomb_flash" else 7.0
	var max_dmg: float = 38.0 if kind == "bomb_flash" else (68.0 if kind == "bomb_acid" else 145.0)
	for a in _actors:
		if a.phase != FighterActor.Phase.GROUND and a.phase != FighterActor.Phase.WARMUP:
			continue
		var d: float = a.global_position.distance_to(pos)
		if d <= max_r:
			var falloff: float = clampf(1.0 - (d / max_r) * 0.72, 0.28, 1.0)
			var dmg: float = max_dmg * falloff
			if a == owner:
				dmg *= 0.35
			if kind == "bomb_acid":
				a.armor = maxf(0.0, a.armor - 55.0)
			elif kind == "bomb_flash" and a != owner:
				a.stun_t = maxf(a.stun_t, 3.5)
			a.take_damage(dmg, owner, str(b_spec["name"]))
	for v in _vehicles:
		if not is_instance_valid(v) or v.is_wreck:
			continue
		var dv: float = v.global_position.distance_to(pos)
		if dv <= max_r + 1.8:
			var vf: float = clampf(1.0 - (dv / (max_r + 1.8)) * 0.65, 0.35, 1.0)
			v.take_vehicle_damage(max_dmg * 1.45 * vf, owner)


func _update_smoke_clouds(delta: float) -> void:
	for i in range(_smoke_clouds.size() - 1, -1, -1):
		var sc: Dictionary = _smoke_clouds[i]
		sc["ttl"] = float(sc["ttl"]) - delta
		var ttl: float = float(sc["ttl"])
		var sm := sc["mat"] as StandardMaterial3D
		if sm != null and ttl < 2.0:
			sm.albedo_color.a = clampf(ttl * 0.32, 0.0, 0.64)
		if ttl <= 0.0:
			var sn := sc["node"] as Node3D
			if sn != null and is_instance_valid(sn):
				sn.queue_free()
			_smoke_clouds.remove_at(i)


func _is_in_smoke(pos: Vector3) -> bool:
	for sc in _smoke_clouds:
		if pos.distance_to(sc["pos"] as Vector3) < 4.5:
			return true
	return false


func _update_blasts(delta: float) -> void:
	for i in range(_blasts.size() - 1, -1, -1):
		var b: Dictionary = _blasts[i]
		var age: float = float(b["age"]) + delta
		var dur: float = float(b["dur"])
		b["age"] = age
		var frac: float = clampf(age / dur, 0.0, 1.0)
		var bn := b["node"] as Node3D
		var bm := b["mat"] as StandardMaterial3D
		if bn != null and is_instance_valid(bn):
			bn.scale = Vector3.ONE * lerpf(0.8, 6.4, frac)
		if bm != null:
			bm.albedo_color.a = 0.78 * (1.0 - frac)
		if age >= dur:
			if bn != null and is_instance_valid(bn):
				bn.queue_free()
			_blasts.remove_at(i)


func _deploy_player_shield() -> void:
	if _player == null or (_player.phase != FighterActor.Phase.GROUND and _player.phase != FighterActor.Phase.WARMUP):
		return
	if _player.shields <= 0 or _player.shield_cd > 0.0:
		return
	_player.shields -= 1
	_player.shield_cd = 0.9
	GameState.play_sfx(self, "shield")

	var gw_spec: Dictionary = ArmoryDB.get_gloowall_spec(GameState.selected_gloowall)
	var fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw))
	var spawn_pos: Vector3 = _player.global_position + fwd * 2.35
	spawn_pos.y = maxf(0.0, _player.global_position.y)

	var shield_sb := StaticBody3D.new()
	shield_sb.collision_layer = 1
	shield_sb.set_meta("gloo_shield", true)
	shield_sb.set_meta("dmg_pending", 0.0)
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(3.1, 2.25, 0.32)
	cs.shape = bx
	cs.position = Vector3(0.0, 1.12, 0.0)
	shield_sb.add_child(cs)

	var wall_m := MeshInstance3D.new()
	var wm := BoxMesh.new()
	wm.size = Vector3(3.0, 2.15, 0.24)
	wall_m.mesh = wm
	wall_m.position = Vector3(0.0, 1.08, 0.0)
	var wmat := StandardMaterial3D.new()
	wmat.albedo_color = gw_spec["wall"] as Color
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.emission_enabled = true
	wmat.emission = gw_spec["emit"] as Color
	wmat.emission_energy_multiplier = 0.55
	wmat.roughness = 0.22
	wall_m.material_override = wmat
	shield_sb.add_child(wall_m)

	var frame_m := MeshInstance3D.new()
	var frm := BoxMesh.new()
	frm.size = Vector3(3.14, 0.14, 0.30)
	frame_m.mesh = frm
	frame_m.position = Vector3(0.0, 2.18, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = gw_spec["trim"] as Color
	fmat.metallic = 0.75
	frame_m.material_override = fmat
	shield_sb.add_child(frame_m)

	add_child(shield_sb)
	shield_sb.global_position = spawn_pos
	shield_sb.rotation.y = _player.yaw
	_shields.append({"node": shield_sb, "wall_mat": wmat, "hp": 260.0, "ttl": 18.0})
	_hud.show_kill_feed("Deployed %s!" % str(gw_spec["name"]))


func _update_shields(delta: float) -> void:
	for i in range(_shields.size() - 1, -1, -1):
		var sh: Dictionary = _shields[i]
		sh["ttl"] = float(sh["ttl"]) - delta
		var sn := sh["node"] as Node3D
		if sn != null and is_instance_valid(sn) and sn.has_meta("dmg_pending"):
			var pending: float = float(sn.get_meta("dmg_pending", 0.0))
			if pending > 0.0:
				sn.set_meta("dmg_pending", 0.0)
				sh["hp"] = float(sh.get("hp", 260.0)) - pending
				var wm := sh.get("wall_mat") as StandardMaterial3D
				if wm != null:
					var hp_frac: float = clampf(float(sh["hp"]) / 260.0, 0.15, 1.0)
					wm.albedo_color.a = lerpf(0.35, 0.88, hp_frac)
		if float(sh["ttl"]) <= 0.0 or float(sh.get("hp", 260.0)) <= 0.0:
			if sn != null and is_instance_valid(sn):
				sn.queue_free()
			_shields.remove_at(i)
