class_name VehicleActor
extends CharacterBody3D

signal destroyed(vehicle: VehicleActor, killer: FighterActor, blast_pos: Vector3)

const SPECS := {
	"car":   {"name": "SPORTS SEDAN", "glb": "res://assets/models/vehicles/sedan.glb", "hp": 320.0, "spd": 20.5, "acc": 13.0, "turn": 2.40, "len": 4.35, "size": Vector3(1.85, 1.38, 4.20), "rot_y": 0.0},
	"bike":  {"name": "SPORT BIKE",   "glb": "res://assets/models/vehicles/bike.glb",  "hp": 190.0, "spd": 24.5, "acc": 16.0, "turn": 3.10, "len": 2.25, "size": Vector3(0.86, 1.15, 2.20), "rot_y": 0.0},
	"van":   {"name": "HIACE VAN",    "glb": "res://assets/models/vehicles/van.glb",   "hp": 420.0, "spd": 17.5, "acc": 10.5, "turn": 2.05, "len": 4.20, "size": Vector3(1.95, 1.65, 4.10), "rot_y": 0.0},
	"cng":   {"name": "DESI CNG",     "glb": "res://assets/models/world/tuktuk.glb",   "hp": 240.0, "spd": 16.8, "acc": 11.8, "turn": 2.85, "len": 2.85, "size": Vector3(1.44, 1.65, 2.80), "rot_y": PI},
	"truck": {"name": "CARGO TRUCK",  "glb": "res://assets/models/vehicles/truck.glb", "hp": 580.0, "spd": 14.5, "acc": 8.0,  "turn": 1.60, "len": 6.20, "size": Vector3(2.35, 2.55, 6.00), "rot_y": 0.0},
}

static var _glb_cache: Dictionary = {}

var kind: String = "car"
var vehicle_name: String = "SPORTS SEDAN"
var max_hp: float = 320.0
var hp: float = 320.0
var max_spd: float = 20.5
var accel_rate: float = 13.0
var turn_rate: float = 2.40
var cur_speed: float = 0.0
var yaw: float = 0.0
var is_wreck: bool = false
var wreck_ttl: float = 14.0

var driver: Node3D = null
var _ram_cd: Dictionary = {}

var _body_pivot: Node3D = null
var _meshes: Array[MeshInstance3D] = []
var _smoke_orb: MeshInstance3D = null
var _smoke_mat: StandardMaterial3D = null
var _hp_lbl: Label3D = null


func setup(p_kind: String, p_pos: Vector3, p_yaw: float) -> void:
	kind = p_kind if SPECS.has(p_kind) else "car"
	var sp: Dictionary = SPECS[kind]
	vehicle_name = str(sp["name"])
	max_hp = float(sp["hp"])
	hp = max_hp
	max_spd = float(sp["spd"])
	accel_rate = float(sp["acc"])
	turn_rate = float(sp["turn"])
	yaw = p_yaw
	global_position = p_pos

	var sz: Vector3 = sp["size"] as Vector3
	var cs := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = sz
	cs.shape = bx
	cs.position = Vector3(0.0, sz.y * 0.5 + 0.06, 0.0)
	add_child(cs)

	_body_pivot = Node3D.new()
	_body_pivot.rotation.y = yaw
	add_child(_body_pivot)

	if not _load_vehicle_glb(sp):
		_build_fallback_box(sz)

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.albedo_color = Color(0.18, 0.18, 0.20, 0.65)
	_smoke_orb = MeshInstance3D.new()
	var sm := SphereMesh.new(); sm.radius = 0.58; sm.height = 1.0
	_smoke_orb.mesh = sm
	_smoke_orb.position = Vector3(0.0, sz.y * 0.85, sz.z * 0.28)
	_smoke_orb.material_override = _smoke_mat
	_smoke_orb.visible = false
	_body_pivot.add_child(_smoke_orb)

	_hp_lbl = Label3D.new()
	_hp_lbl.position = Vector3(0.0, sz.y + 0.58, 0.0)
	_hp_lbl.font_size = 24
	_hp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_lbl.modulate = Color(0.45, 0.94, 1.0)
	_hp_lbl.visibility_range_end = 34.0
	_hp_lbl.text = vehicle_name
	add_child(_hp_lbl)


func _load_vehicle_glb(sp: Dictionary) -> bool:
	var path: String = str(sp.get("glb", ""))
	if path == "" or not ResourceLoader.exists(path):
		return false
	if not _glb_cache.has(path):
		_glb_cache[path] = load(path)
	var packed: Resource = _glb_cache.get(path)
	if not (packed is PackedScene):
		return false
	var raw: Node = (packed as PackedScene).instantiate()
	if not (raw is Node3D):
		raw.queue_free()
		return false
	var inst := raw as Node3D
	HumanoidPoser.stop_all_animations(inst)

	var res0: Dictionary = HumanoidPoser.compute_aabb(inst, Transform3D.IDENTITY)
	if bool(res0.get("ok", false)):
		var b0: AABB = res0["box"] as AABB
		inst.rotation.y = float(sp.get("rot_y", 0.0))
		if b0.size.x > b0.size.z * 1.12:
			inst.rotation.y += PI * 0.5
		var res1: Dictionary = HumanoidPoser.compute_aabb(inst, Transform3D.IDENTITY)
		if bool(res1.get("ok", false)):
			var box: AABB = res1["box"] as AABB
			var longest: float = maxf(0.1, maxf(box.size.x, box.size.z))
			var s: float = float(sp.get("len", 4.0)) / longest
			inst.scale = Vector3.ONE * s
			inst.position = Vector3(
				-(box.position.x + box.size.x * 0.5) * s,
				-box.position.y * s,
				-(box.position.z + box.size.z * 0.5) * s
			)
	_collect_and_enhance(inst)
	_body_pivot.add_child(inst)
	return true


func _collect_and_enhance(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		_meshes.append(mi)
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var dup := m.duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mi.set_surface_override_material(si, dup)
	for c in node.get_children():
		_collect_and_enhance(c)


func _build_fallback_box(sz: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new(); bm.size = sz * Vector3(0.95, 0.72, 0.95)
	mi.mesh = bm; mi.position = Vector3(0.0, sz.y * 0.45, 0.0)
	_body_pivot.add_child(mi)
	_meshes.append(mi)


func get_seat_position() -> Vector3:
	return global_position + Vector3(0.0, 0.95 if kind == "bike" else 1.15, 0.0)


func get_exit_position() -> Vector3:
	var left_dir := Vector3(cos(yaw), 0.0, -sin(yaw))
	var out := global_position + left_dir * 2.35
	out.y = KeraniganjMap.get_terrain_height(out.x, out.z) + 0.15
	return out


func step_vehicle(delta: float, throttle: float, steer: float, all_actors: Array) -> void:
	if is_wreck:
		wreck_ttl -= delta
		return

	for key in _ram_cd.keys():
		_ram_cd[key] = float(_ram_cd[key]) - delta
		if float(_ram_cd[key]) <= 0.0:
			_ram_cd.erase(key)

	if not is_on_floor():
		velocity.y -= 22.0 * delta
	else:
		velocity.y = 0.0

	if driver == null:
		cur_speed = lerpf(cur_speed, 0.0, minf(1.0, delta * 3.5))
	else:
		if absf(throttle) > 0.06:
			var targ: float = throttle * (max_spd if throttle > 0.0 else max_spd * 0.45)
			cur_speed = lerpf(cur_speed, targ, minf(1.0, delta * accel_rate * 0.25))
		else:
			cur_speed = lerpf(cur_speed, 0.0, minf(1.0, delta * 2.6))

		var spd_frac: float = clampf(absf(cur_speed) / 4.2, 0.0, 1.0)
		var dir_sign: float = 1.0 if cur_speed >= 0.0 else -1.0
		yaw -= steer * turn_rate * spd_frac * dir_sign * delta

	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	velocity.x = fwd.x * cur_speed
	velocity.z = fwd.z * cur_speed
	move_and_slide()
	if is_on_wall():
		cur_speed *= 0.45

	var bound: float = KeraniganjMap.MAP_HALF - 4.0
	global_position.x = clampf(global_position.x, -bound, bound)
	global_position.z = clampf(global_position.z, -bound, bound)

	# Keep grounded smoothly over hills & tilt vehicle pitch/roll to slope!
	var th: float = KeraniganjMap.get_terrain_height(global_position.x, global_position.z)
	if global_position.y < th:
		global_position.y = th
		velocity.y = 0.0

	if _body_pivot != null:
		_body_pivot.rotation.y = yaw
		var p_ahead: Vector3 = global_position + fwd * 1.4
		var p_back: Vector3 = global_position - fwd * 1.4
		var slope_pitch: float = clampf(atan2(KeraniganjMap.get_terrain_height(p_back.x, p_back.z) - KeraniganjMap.get_terrain_height(p_ahead.x, p_ahead.z), 2.8), -0.45, 0.45)
		_body_pivot.rotation.x = lerpf(_body_pivot.rotation.x, slope_pitch, minf(1.0, delta * 10.0))
		var lean: float = clampf(steer * (cur_speed / maxf(4.0, max_spd)) * (0.24 if kind == "bike" else 0.06), -0.24, 0.24)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, lean, minf(1.0, delta * 8.0))

	if _smoke_orb != null and _smoke_orb.visible:
		var pulse: float = 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
		_smoke_orb.scale = Vector3.ONE * pulse

	# Roadkill impact check when driving fast
	if driver != null and absf(cur_speed) > 6.5:
		var ram_r: float = 2.6 if kind == "truck" else 1.85
		for a in all_actors:
			if a == driver or not (a is FighterActor):
				continue
			var fa := a as FighterActor
			if (fa.phase != FighterActor.Phase.GROUND and fa.phase != FighterActor.Phase.WARMUP) or fa.spawn_protect_t > 0.0:
				continue
			var aid: int = fa.get_instance_id()
			if _ram_cd.has(aid):
				continue
			if global_position.distance_to(fa.global_position) < ram_r:
				_ram_cd[aid] = 0.75
				var ram_dmg: float = clampf(absf(cur_speed) * 6.5, 42.0, 155.0)
				fa.take_damage(ram_dmg, driver as FighterActor, vehicle_name + " RAM", false)
				fa.velocity += fwd * absf(cur_speed) * 0.6 + Vector3(0.0, 4.5, 0.0)


func take_vehicle_damage(amount: float, attacker: FighterActor) -> float:
	if is_wreck or hp <= 0.0:
		return 0.0
	var dmg: float = maxf(0.0, amount)
	hp = maxf(0.0, hp - dmg)
	if _hp_lbl != null:
		_hp_lbl.text = "%s (%d%%)" % [vehicle_name, int(ceil(hp / max_hp * 100.0))]
		_hp_lbl.modulate = Color(1.0, 0.30, 0.22) if hp < max_hp * 0.4 else Color(1.0, 0.86, 0.32)
	if _smoke_orb != null and hp < max_hp * 0.45:
		_smoke_orb.visible = true
		if _smoke_mat != null and hp < max_hp * 0.22:
			_smoke_mat.albedo_color = Color(1.0, 0.36, 0.08, 0.85)
	if hp <= 0.0:
		is_wreck = true
		cur_speed = 0.0
		driver = null
		wreck_ttl = 14.0
		if _hp_lbl != null:
			_hp_lbl.visible = false
		var char_mat := StandardMaterial3D.new()
		char_mat.albedo_color = Color(0.10, 0.10, 0.12)
		char_mat.roughness = 0.96
		for bm in _meshes:
			if is_instance_valid(bm):
				bm.material_override = char_mat
		destroyed.emit(self, attacker, global_position)
	return dmg
