class_name KeraniganjMatch
extends Node3D

enum MatchStage { WARMUP, MATCH, ENDED }

const PLANE_START := Vector3(-120.0, 88.0, -120.0)
const PLANE_END := Vector3(120.0, 88.0, 110.0)
const PLANE_DURATION := 16.0
const WARMUP_SECONDS := 10.0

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

# 4-Stage Safe Zone State
var _zone_stage: int = 0
var _zone_timer: float = 28.0
var _zone_shrinking: bool = false
var _zone_center := Vector2.ZERO
var _zone_radius: float = 140.0
var _next_center := Vector2.ZERO
var _next_radius: float = 90.0
var _storm_tick_t: float = 0.0

var _tracers: Array[Dictionary] = []
var _tracer_mat: StandardMaterial3D = null
var _grenades: Array[Dictionary] = []
var _shields: Array[Dictionary] = []
var _blasts: Array[Dictionary] = []


func _ready() -> void:
	GameState.apply_graphics_and_audio(get_viewport())

	_tracer_mat = StandardMaterial3D.new()
	_tracer_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_tracer_mat.albedo_color = Color(1.0, 0.88, 0.36)

	_map = KeraniganjMap.new()
	add_child(_map)
	_apply_shadow_setting()

	_camera = Camera3D.new()
	_camera.current = true
	_camera.fov = 58.0
	_camera.far = 500.0
	add_child(_camera)

	_hud = MatchHUD.new()
	add_child(_hud)
	_connect_hud()

	_spawn_all_50_players()
	_next_center = Vector2(randf_range(-24.0, 24.0), randf_range(-24.0, 20.0))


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
			var wname: String = str(FighterActor.WEAPON_STATS.get(_player.weapon_id, {}).get("name", _player.weapon_id.to_upper()))
			_hud.show_kill_feed("Equipped: %s" % wname)
	)
	_hud.reload_pressed.connect(func() -> void:
		if _player != null:
			_player.start_reload()
	)
	_hud.medkit_pressed.connect(func() -> void:
		if _player != null and _player.use_medkit():
			_hud.show_kill_feed("Used Medkit (+45 HP)")
	)
	_hud.bomb_pressed.connect(_throw_player_bomb)
	_hud.shield_pressed.connect(_deploy_player_shield)
	_hud.scope_toggled.connect(func() -> void:
		_is_scoped = not _is_scoped
	)
	_hud.jump_pressed.connect(func() -> void:
		_want_jump_player = true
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
	_player.setup(0, "YOU", true, p_char, p_wp)
	_player.global_position = KeraniganjMap.WARMUP_CENTER + Vector3(0.0, 0.2, 4.0)
	_player.armor = 50.0
	_connect_actor_signals(_player)
	add_child(_player)
	_actors.append(_player)

	# 2. 49 AI Bots (Total = 50 Players on Spawn Island!)
	var bot_chars := ["survivor", "winter", "ksk", "widow"]
	var bot_weapons := ["ak47", "ump", "groza", "m1887", "deagle", "jharu"]
	for i in range(1, 50):
		var bot := FighterActor.new()
		bot.setup(i, "BOT-%02d" % i, false, bot_chars[i % bot_chars.size()], bot_weapons[i % bot_weapons.size()])
		var ang: float = float(i) * (TAU / 49.0)
		var rad: float = randf_range(5.5, 21.0)
		bot.global_position = KeraniganjMap.WARMUP_CENTER + Vector3(cos(ang) * rad, 0.2, sin(ang) * rad)
		bot.yaw = randf_range(-PI, PI)
		bot.eject_delay = randf_range(0.6, PLANE_DURATION * 0.85)
		bot.armor = 25.0
		_connect_actor_signals(bot)
		add_child(bot)
		_actors.append(bot)
		_bots.append(bot)


func _connect_actor_signals(actor: FighterActor) -> void:
	actor.shot_fired.connect(_on_shot_fired)
	actor.eliminated.connect(_on_actor_eliminated)


func _physics_process(delta: float) -> void:
	if _stage == MatchStage.ENDED:
		return

	_frame_idx += 1
	var space_state: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	_update_tracers(delta)
	_update_grenades(delta)
	_update_shields(delta)
	_update_blasts(delta)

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

	# Update Player Look & Movement (Using Configured Sensitivity!)
	if _player != null and _player.phase != FighterActor.Phase.DEAD:
		var l_delta: Vector2 = _hud.consume_look_delta()
		var sens: float = float(GameState.settings.get("general_sens", 1.0))
		if _player.phase == FighterActor.Phase.SKYDIVE or _player.phase == FighterActor.Phase.PARACHUTE:
			sens = float(GameState.settings.get("parachute_sens", 1.0))
		elif _is_scoped:
			sens = float(GameState.settings.get("scope_sens", 0.75))
		_player.yaw -= l_delta.x * 0.0055 * sens
		_player.aim_pitch = clampf(_player.aim_pitch - l_delta.y * 0.0045 * sens, -0.75, 0.65)
		var j_now: bool = _want_jump_player
		_want_jump_player = false
		_player.step_fighter(delta, _hud.move_vec, j_now, _hud.is_firing_held, space_state, _actors, _camera.global_position, _frame_idx)
		if _player.phase == FighterActor.Phase.GROUND or _player.phase == FighterActor.Phase.WARMUP:
			_check_loot_pickup(_player)

	# Step 49 Bots (Throttled AI decisions + smooth physics movement)
	for b_i in _bots.size():
		var bot: FighterActor = _bots[b_i]
		if bot.phase == FighterActor.Phase.DEAD or bot.phase == FighterActor.Phase.PLANE:
			continue
		var ai_in: Dictionary = _compute_bot_ai(bot, delta, (b_i + _frame_idx) % 4 == 0)
		bot.step_fighter(delta, ai_in["move"] as Vector2, bool(ai_in["jump"]), bool(ai_in["fire"]), space_state, _actors, _camera.global_position, _frame_idx)
		if bot.phase == FighterActor.Phase.GROUND:
			_check_loot_pickup(bot)

	# Safe Zone Shrink & Storm Tick during GROUND match
	if _stage == MatchStage.MATCH:
		_update_safe_zone(delta)

	_update_camera(delta)
	_update_hud_banner()


func _begin_plane_flight() -> void:
	_stage = MatchStage.MATCH
	_plane_node = _map.spawn_cargo_plane()
	_plane_node.global_position = PLANE_START
	_plane_elapsed = 0.0
	_plane_active = true
	for a in _actors:
		a.hp = a.max_hp
		a.prepare_drop_loadout(GameState.selected_weapon if a.is_player else "")
		a.set_phase(FighterActor.Phase.PLANE)
		a.global_position = PLANE_START
	_hud.show_kill_feed("DROP OVER KERANIGANJ · FIGHT WITH HANDS/KNIFE/JHARU OR LOOT GUNS!")


func _eject_actor(actor: FighterActor) -> void:
	var drop_origin: Vector3 = _plane_node.global_position if _plane_node != null else Vector3(0, 88, 0)
	actor.global_position = drop_origin + Vector3(randf_range(-3.0, 3.0), -3.5, randf_range(-3.0, 3.0))
	if not actor.is_player:
		if _map.drop_targets.size() > 0:
			actor.drop_target = _map.drop_targets[actor.actor_id % _map.drop_targets.size()] + Vector3(randf_range(-10.0, 10.0), 0.0, randf_range(-10.0, 10.0))
		else:
			actor.drop_target = Vector3(randf_range(-95.0, 95.0), 0.0, randf_range(-95.0, 95.0))
	actor.set_phase(FighterActor.Phase.SKYDIVE)


func _compute_bot_ai(bot: FighterActor, delta: float, refresh_target: bool) -> Dictionary:
	if bot.phase == FighterActor.Phase.SKYDIVE or bot.phase == FighterActor.Phase.PARACHUTE:
		var to_d: Vector3 = bot.drop_target - bot.global_position
		to_d.y = 0.0
		if to_d.length_squared() > 4.0:
			bot.yaw = atan2(to_d.x, to_d.z)
		return {"move": Vector2(0.0, 1.0), "jump": false, "fire": false}

	bot.bot_think_t -= delta
	bot.bot_jump_t -= delta
	var want_jump: bool = false
	if bot.bot_jump_t <= 0.0:
		bot.bot_jump_t = randf_range(2.2, 5.5)
		want_jump = (bot.phase == FighterActor.Phase.WARMUP) or (randf() < 0.22)

	# Warmup Island: lively running, jumping, and light practice shooting!
	if bot.phase == FighterActor.Phase.WARMUP:
		if bot.bot_think_t <= 0.0:
			bot.bot_think_t = randf_range(1.2, 2.6)
			bot.bot_goal = KeraniganjMap.WARMUP_CENTER + Vector3(randf_range(-20.0, 20.0), 0.0, randf_range(-20.0, 20.0))
		var g_dir: Vector3 = bot.bot_goal - bot.global_position
		g_dir.y = 0.0
		if g_dir.length_squared() > 1.0:
			bot.yaw = lerp_angle(bot.yaw, atan2(g_dir.x, g_dir.z), minf(1.0, delta * 5.0))
		return {"move": Vector2(0.0, 0.9), "jump": want_jump, "fire": (randf() < 0.008)}

	# Ground Match Combat AI
	var best_enemy: FighterActor = null
	if refresh_target:
		var best_d: float = 44.0
		for a in _actors:
			if a == bot or a.phase != FighterActor.Phase.GROUND:
				continue
			var d: float = bot.global_position.distance_to(a.global_position)
			if d < best_d:
				best_d = d
				best_enemy = a

	if best_enemy != null:
		var to_e: Vector3 = best_enemy.global_position - bot.global_position
		var dist_e: float = to_e.length()
		bot.yaw = atan2(to_e.x, to_e.z)
		bot.aim_pitch = clampf((best_enemy.global_position.y - bot.global_position.y) / maxf(4.0, dist_e), -0.3, 0.3)
		if bot.bot_think_t <= 0.0:
			bot.bot_think_t = randf_range(0.8, 1.8)
			bot.bot_strafe_dir = -bot.bot_strafe_dir
		var bot_is_melee: bool = bool(FighterActor.WEAPON_STATS.get(bot.weapon_id, {}).get("melee", false))
		var want_fire: bool = dist_e < (3.2 if bot_is_melee else 34.0)
		var move_fwd: float = 0.85 if dist_e > 12.0 else (-0.35 if dist_e < 5.0 and not bot_is_melee else 0.78)
		return {"move": Vector2(bot.bot_strafe_dir * 0.65, move_fwd), "jump": want_jump, "fire": want_fire}

	# Patrol or head inside Safe Zone
	var p2 := Vector2(bot.global_position.x, bot.global_position.z)
	if p2.distance_to(_zone_center) > _zone_radius * 0.82:
		bot.bot_goal = Vector3(_zone_center.x + randf_range(-16.0, 16.0), 0.0, _zone_center.y + randf_range(-16.0, 16.0))
	elif bot.bot_think_t <= 0.0:
		bot.bot_think_t = randf_range(2.5, 4.5)
		bot.bot_goal = bot.global_position + Vector3(randf_range(-26.0, 26.0), 0.0, randf_range(-26.0, 26.0))
		bot.bot_goal.x = clampf(bot.bot_goal.x, -KeraniganjMap.MAP_HALF + 12.0, KeraniganjMap.MAP_HALF - 12.0)
		bot.bot_goal.z = clampf(bot.bot_goal.z, -KeraniganjMap.MAP_HALF + 12.0, 108.0)

	var dir_g: Vector3 = bot.bot_goal - bot.global_position
	dir_g.y = 0.0
	if dir_g.length_squared() > 2.0:
		bot.yaw = lerp_angle(bot.yaw, atan2(dir_g.x, dir_g.z), minf(1.0, delta * 4.0))
		return {"move": Vector2(0.0, 0.85), "jump": want_jump, "fire": false}
	return {"move": Vector2.ZERO, "jump": false, "fire": false}


func _check_loot_pickup(actor: FighterActor) -> void:
	if actor.is_player and not bool(GameState.settings.get("auto_pickup", true)):
		return
	for item in _map.loot_items:
		if not bool(item.get("active", false)):
			continue
		var lp: Vector3 = item["pos"] as Vector3
		if actor.global_position.distance_squared_to(lp) < 4.4:
			var kind: String = str(item["kind"])
			var taken: bool = false
			if kind == "medkit":
				actor.medkits += 1
				if actor.is_player:
					_hud.show_kill_feed("Picked up Medkit")
				taken = true
			elif kind == "bomb":
				actor.bombs += 1
				if actor.is_player:
					_hud.show_kill_feed("Picked up Frag Grenade")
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
			elif FighterActor.WEAPON_STATS.has(kind):
				if actor.is_player or (not actor.has_any_gun() and not bool(FighterActor.WEAPON_STATS[kind]["melee"])):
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
	_zone_timer -= delta
	if _zone_timer <= 0.0:
		if not _zone_shrinking:
			_zone_shrinking = true
			_zone_timer = 18.0
		else:
			_zone_shrinking = false
			_zone_stage = mini(_zone_stage + 1, 3)
			_zone_timer = 24.0
			var next_r_table := [90.0, 52.0, 24.0, 8.0]
			_next_radius = next_r_table[_zone_stage]
			_next_center = _zone_center + Vector2(randf_range(-14.0, 14.0), randf_range(-14.0, 14.0))

	if _zone_shrinking:
		_zone_center = _zone_center.lerp(_next_center, minf(1.0, delta * 0.25))
		_zone_radius = lerpf(_zone_radius, _next_radius, minf(1.0, delta * 0.25))
		_map.update_zone_visual(_zone_center, _zone_radius)

	_storm_tick_t += delta
	if _storm_tick_t >= 1.0:
		_storm_tick_t = 0.0
		var storm_dmg: float = 3.0 + float(_zone_stage) * 2.5
		for a in _actors:
			if a.phase == FighterActor.Phase.GROUND:
				var p2 := Vector2(a.global_position.x, a.global_position.z)
				if p2.distance_to(_zone_center) > _zone_radius:
					a.take_damage(storm_dmg, null, "BLUE ZONE")


func _update_camera(delta: float) -> void:
	if _camera == null or _player == null:
		return
	var desired_fov: float = 36.0 if _is_scoped else 58.0
	_camera.fov = lerpf(_camera.fov, desired_fov, minf(1.0, delta * 10.0))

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

	# Over-right-shoulder Free Fire TPS Camera with wall collision clip protection
	var y: float = _player.yaw
	var fwd := Vector3(sin(y), 0.0, cos(y))
	var right := Vector3(-cos(y), 0.0, sin(y))
	var dist_back: float = 1.85 if _is_scoped else 3.45
	var shoulder_r: float = 0.52 if _is_scoped else 0.62
	var cam_pivot: Vector3 = _player.global_position + Vector3(0.0, 1.56, 0.0) + right * shoulder_r
	var raw_cam: Vector3 = cam_pivot - fwd * dist_back + Vector3(0.0, -sin(_player.aim_pitch) * 1.4, 0.0)

	var space_st: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var qp := PhysicsRayQueryParameters3D.create(cam_pivot, raw_cam)
	qp.exclude = [_player.get_rid()]
	var hit: Dictionary = space_st.intersect_ray(qp)
	var final_cam: Vector3 = raw_cam
	if not hit.is_empty():
		var hp: Vector3 = hit["position"] as Vector3
		final_cam = cam_pivot.lerp(hp, 0.85)

	_camera.global_position = _camera.global_position.lerp(final_cam, minf(1.0, delta * 18.0))
	var look_target: Vector3 = cam_pivot + fwd * 12.0 + Vector3(0.0, sin(_player.aim_pitch) * 12.0, 0.0)
	_camera.look_at(look_target, Vector3.UP)


func _update_hud_banner() -> void:
	var alive_cnt := 0
	for a in _actors:
		if a.phase != FighterActor.Phase.DEAD:
			alive_cnt += 1

	var banner := ""
	if _stage == MatchStage.WARMUP:
		banner = "PRE-MATCH ISLAND · %02ds  (RUN / JUMP / SHOOT!)" % ceili(maxf(0.0, _warmup_timer))
	elif _player.phase == FighterActor.Phase.PLANE:
		banner = "CARGO PLANE OVER KERANIGANJ · TAP JUMP TO DROP"
	elif _player.phase == FighterActor.Phase.SKYDIVE or _player.phase == FighterActor.Phase.PARACHUTE:
		banner = "AIRDROP · ALTITUDE %dm" % int(maxf(0.0, _player.global_position.y))
	elif _zone_shrinking:
		banner = "ZONE SHRINKING · STAGE %d/4" % (_zone_stage + 1)
	else:
		banner = "SAFE ZONE %d/4 · HOLD %02ds" % [_zone_stage + 1, ceili(maxf(0.0, _zone_timer))]

	var p_pos: Vector3 = _plane_node.global_position if _plane_node != null else Vector3.ZERO
	_hud.update_hud(_player, alive_cnt, banner, _player.phase, _zone_center, _zone_radius, _next_center, _next_radius, p_pos, _bots)

	if _stage == MatchStage.MATCH and alive_cnt <= 1 and _player.phase != FighterActor.Phase.DEAD:
		_stage = MatchStage.ENDED
		_hud.show_end_screen(true, 1, _player.kills)


func _on_shot_fired(_shooter: FighterActor, origin: Vector3, hit_pos: Vector3, _did_hit: bool) -> void:
	var seg: Vector3 = hit_pos - origin
	var len_s: float = seg.length()
	if len_s < 0.2:
		return
	var beam := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.035, 0.035, minf(len_s, 45.0))
	beam.mesh = bm
	beam.material_override = _tracer_mat
	add_child(beam)
	beam.global_position = origin.lerp(hit_pos, 0.5)
	beam.look_at(hit_pos, Vector3.UP)
	_tracers.append({"node": beam, "ttl": 0.08})


func _update_tracers(delta: float) -> void:
	for i in range(_tracers.size() - 1, -1, -1):
		_tracers[i]["ttl"] = float(_tracers[i]["ttl"]) - delta
		if float(_tracers[i]["ttl"]) <= 0.0:
			var n: Node3D = _tracers[i]["node"] as Node3D
			if n != null and is_instance_valid(n):
				n.queue_free()
			_tracers.remove_at(i)


func _on_actor_eliminated(victim: FighterActor, killer: FighterActor, weapon_used: String) -> void:
	# Drop medkit & random rifle where fighter was eliminated
	_map.spawn_loot("medkit", Vector3(victim.global_position.x, 0.35, victim.global_position.z))
	var k_name: String = killer.actor_name if killer != null else "BLUE ZONE"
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
	if _player.bombs <= 0 or _player.bomb_cd > 0.0:
		return
	_player.bombs -= 1
	_player.bomb_cd = 0.75
	_player.fire_pulse = 0.9
	GameState.play_sfx(self, "fist")

	var yaw: float = _player.yaw
	var pitch: float = clampf(_player.aim_pitch + 0.14, -0.4, 0.72)
	var throw_dir := Vector3(sin(yaw) * cos(pitch), sin(pitch), cos(yaw) * cos(pitch)).normalized()
	var start_pos: Vector3 = _player.global_position + Vector3(0.0, 1.45, 0.0) + throw_dir * 0.75

	var g_node := Node3D.new()
	var body := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.14
	sm.height = 0.28
	body.mesh = sm
	var gmat := StandardMaterial3D.new()
	gmat.albedo_color = Color(0.24, 0.36, 0.18)
	gmat.roughness = 0.45
	body.material_override = gmat
	g_node.add_child(body)

	var fuse := MeshInstance3D.new()
	var fm := CylinderMesh.new()
	fm.top_radius = 0.06
	fm.bottom_radius = 0.06
	fm.height = 0.09
	fuse.mesh = fm
	fuse.position = Vector3(0.0, 0.14, 0.0)
	var fmat := StandardMaterial3D.new()
	fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fmat.albedo_color = Color(1.0, 0.45, 0.12)
	fuse.material_override = fmat
	g_node.add_child(fuse)

	add_child(g_node)
	g_node.global_position = start_pos
	var vel: Vector3 = throw_dir * 18.5 + Vector3(0.0, 5.8, 0.0)
	_grenades.append({"node": g_node, "pos": start_pos, "vel": vel, "ttl": 1.65, "age": 0.0, "owner": _player})


func _update_grenades(delta: float) -> void:
	for i in range(_grenades.size() - 1, -1, -1):
		var g: Dictionary = _grenades[i]
		var ttl: float = float(g["ttl"]) - delta
		var age: float = float(g["age"]) + delta
		var pos: Vector3 = g["pos"] as Vector3
		var vel: Vector3 = g["vel"] as Vector3
		vel.y -= 18.5 * delta
		pos += vel * delta
		if pos.y <= 0.16:
			pos.y = 0.16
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
			gn.rotate_x(delta * 9.0)
			gn.rotate_z(delta * 6.0)

		var hit_enemy := false
		if age > 0.25:
			for a in _actors:
				if a != g["owner"] and (a.phase == FighterActor.Phase.GROUND or a.phase == FighterActor.Phase.WARMUP):
					if a.global_position.distance_to(pos) < 1.35:
						hit_enemy = true
						break

		if ttl <= 0.0 or hit_enemy:
			_explode_grenade(pos, g["owner"] as FighterActor)
			if gn != null and is_instance_valid(gn):
				gn.queue_free()
			_grenades.remove_at(i)


func _explode_grenade(pos: Vector3, owner: FighterActor) -> void:
	GameState.play_sfx(self, "boom")
	var blast := MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	blast.mesh = sm
	var bmat := StandardMaterial3D.new()
	bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	bmat.albedo_color = Color(1.0, 0.52, 0.12, 0.75)
	blast.material_override = bmat
	add_child(blast)
	blast.global_position = pos + Vector3(0.0, 0.6, 0.0)
	_blasts.append({"node": blast, "mat": bmat, "age": 0.0, "dur": 0.42})

	for a in _actors:
		if a.phase != FighterActor.Phase.GROUND and a.phase != FighterActor.Phase.WARMUP:
			continue
		var d: float = a.global_position.distance_to(pos)
		if d <= 6.8:
			var falloff: float = clampf(1.0 - (d / 6.8) * 0.72, 0.28, 1.0)
			var dmg: float = 95.0 * falloff
			if a == owner:
				dmg *= 0.35
			a.take_damage(dmg, owner, "FRAG GRENADE")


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
			bn.scale = Vector3.ONE * lerpf(0.8, 6.2, frac)
		if bm != null:
			bm.albedo_color.a = 0.75 * (1.0 - frac)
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

	var fwd := Vector3(sin(_player.yaw), 0.0, cos(_player.yaw))
	var spawn_pos: Vector3 = _player.global_position + fwd * 2.35
	spawn_pos.y = maxf(0.0, _player.global_position.y)

	var shield_sb := StaticBody3D.new()
	shield_sb.collision_layer = 1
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
	wmat.albedo_color = Color(0.14, 0.62, 0.92, 0.84)
	wmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wmat.emission_enabled = true
	wmat.emission = Color(0.16, 0.78, 1.0)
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
	fmat.albedo_color = Color(0.10, 0.16, 0.24)
	fmat.metallic = 0.75
	frame_m.material_override = fmat
	shield_sb.add_child(frame_m)

	add_child(shield_sb)
	shield_sb.global_position = spawn_pos
	shield_sb.rotation.y = _player.yaw
	_shields.append({"node": shield_sb, "ttl": 18.0})
	_hud.show_kill_feed("Deployed Gloo-Wall Shield!")


func _update_shields(delta: float) -> void:
	for i in range(_shields.size() - 1, -1, -1):
		_shields[i]["ttl"] = float(_shields[i]["ttl"]) - delta
		if float(_shields[i]["ttl"]) <= 0.0:
			var sn := _shields[i]["node"] as Node3D
			if sn != null and is_instance_valid(sn):
				sn.queue_free()
			_shields.remove_at(i)
