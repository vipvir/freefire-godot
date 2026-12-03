class_name VehicleActor
extends CharacterBody3D

signal destroyed(vehicle: VehicleActor, killer: FighterActor, blast_pos: Vector3)

const SPECS := {
	"car":   {"name": "SPORTS SEDAN", "hp": 320.0, "spd": 19.5, "acc": 12.5, "turn": 2.35, "size": Vector3(1.85, 1.35, 3.90), "pri": Color(0.86, 0.16, 0.18), "sec": Color(0.14, 0.16, 0.20)},
	"bike":  {"name": "SPORT BIKE",   "hp": 190.0, "spd": 23.5, "acc": 15.5, "turn": 3.05, "size": Vector3(0.86, 1.15, 2.20), "pri": Color(0.14, 0.72, 0.96), "sec": Color(0.10, 0.12, 0.16)},
	"van":   {"name": "HIACE VAN",    "hp": 420.0, "spd": 16.5, "acc": 9.8,  "turn": 1.95, "size": Vector3(2.05, 1.85, 4.45), "pri": Color(0.90, 0.92, 0.94), "sec": Color(0.16, 0.24, 0.34)},
	"cng":   {"name": "DESI CNG",     "hp": 240.0, "spd": 16.0, "acc": 11.2, "turn": 2.80, "size": Vector3(1.44, 1.65, 2.80), "pri": Color(0.10, 0.54, 0.26), "sec": Color(0.92, 0.76, 0.18)},
	"truck": {"name": "CARGO TRUCK",  "hp": 580.0, "spd": 14.0, "acc": 7.6,  "turn": 1.55, "size": Vector3(2.35, 2.45, 5.50), "pri": Color(0.14, 0.38, 0.78), "sec": Color(0.94, 0.44, 0.12)},
}

var kind: String = "car"
var vehicle_name: String = "SPORTS SEDAN"
var max_hp: float = 320.0
var hp: float = 320.0
var max_spd: float = 19.5
var accel_rate: float = 12.5
var turn_rate: float = 2.35
var cur_speed: float = 0.0
var yaw: float = 0.0
var is_wreck: bool = false
var wreck_ttl: float = 14.0

var driver: Node3D = null
var _ram_cd: Dictionary = {}

var _body_pivot: Node3D = null
var _wheels: Array[MeshInstance3D] = []
var _body_meshes: Array[MeshInstance3D] = []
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
	cs.position = Vector3(0.0, sz.y * 0.5 + 0.08, 0.0)
	add_child(cs)

	_body_pivot = Node3D.new()
	_body_pivot.rotation.y = yaw
	add_child(_body_pivot)

	_build_visual(sp)

	_hp_lbl = Label3D.new()
	_hp_lbl.position = Vector3(0.0, sz.y + 0.55, 0.0)
	_hp_lbl.font_size = 24
	_hp_lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	_hp_lbl.modulate = Color(0.45, 0.94, 1.0)
	_hp_lbl.visibility_range_end = 30.0
	_hp_lbl.text = vehicle_name
	add_child(_hp_lbl)


func _build_visual(sp: Dictionary) -> void:
	var pri: Color = sp["pri"] as Color
	var sec: Color = sp["sec"] as Color
	var body_mat := _mat(pri, 0.34, 0.45)
	var trim_mat := _mat(sec, 0.55, 0.25)
	var glass_mat := _mat(Color(0.10, 0.18, 0.26, 0.85), 0.10, 0.70)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	var tire_mat := _mat(Color(0.08, 0.08, 0.10), 0.85, 0.05)
	var rim_mat := _mat(Color(0.76, 0.80, 0.86), 0.25, 0.85)
	var head_mat := StandardMaterial3D.new()
	head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	head_mat.albedo_color = Color(1.0, 0.96, 0.78)
	var tail_mat := StandardMaterial3D.new()
	tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	tail_mat.albedo_color = Color(1.0, 0.18, 0.16)

	if kind == "bike":
		_add_box(Vector3(0.0, 0.56, 0.0), Vector3(0.38, 0.42, 1.48), body_mat)
		_add_box(Vector3(0.0, 0.82, 0.34), Vector3(0.34, 0.28, 0.62), trim_mat) # Fairing
		_add_box(Vector3(0.0, 0.96, 0.38), Vector3(0.68, 0.06, 0.08), rim_mat) # Handlebar
		_add_box(Vector3(0.0, 0.72, -0.35), Vector3(0.30, 0.14, 0.65), tire_mat) # Seat
		_add_wheel(Vector3(0.0, 0.34, 0.78), 0.34, 0.14, tire_mat, rim_mat)
		_add_wheel(Vector3(0.0, 0.34, -0.78), 0.34, 0.16, tire_mat, rim_mat)
		_add_box(Vector3(0.0, 0.76, 0.72), Vector3(0.22, 0.12, 0.08), head_mat, false)
	elif kind == "cng":
		_add_box(Vector3(0.0, 0.58, -0.08), Vector3(1.36, 0.68, 2.30), body_mat) # Green lower body
		_add_box(Vector3(0.0, 1.24, -0.15), Vector3(1.32, 0.68, 1.85), trim_mat) # Yellow hood roof
		_add_box(Vector3(0.0, 1.05, 0.72), Vector3(1.10, 0.52, 0.08), glass_mat, false) # Windshield
		_add_wheel(Vector3(0.0, 0.28, 1.02), 0.28, 0.16, tire_mat, rim_mat) # Single front wheel
		_add_wheel(Vector3(-0.68, 0.28, -0.82), 0.28, 0.18, tire_mat, rim_mat)
		_add_wheel(Vector3(0.68, 0.28, -0.82), 0.28, 0.18, tire_mat, rim_mat)
		_add_box(Vector3(0.0, 0.64, 1.08), Vector3(0.24, 0.14, 0.08), head_mat, false)
	elif kind == "van":
		_add_box(Vector3(0.0, 0.96, 0.0), Vector3(1.96, 1.46, 4.30), body_mat)
		_add_box(Vector3(0.0, 1.25, 0.25), Vector3(2.00, 0.56, 3.65), glass_mat, false)
		_add_box(Vector3(0.0, 0.38, 2.15), Vector3(1.94, 0.24, 0.12), trim_mat)
		for wx in [-0.96, 0.96]:
			_add_wheel(Vector3(wx, 0.36, 1.38), 0.36, 0.24, tire_mat, rim_mat)
			_add_wheel(Vector3(wx, 0.36, -1.38), 0.36, 0.24, tire_mat, rim_mat)
		_add_box(Vector3(-0.68, 0.66, 2.16), Vector3(0.32, 0.14, 0.08), head_mat, false)
		_add_box(Vector3(0.68, 0.66, 2.16), Vector3(0.32, 0.14, 0.08), head_mat, false)
	elif kind == "truck":
		_add_box(Vector3(0.0, 1.18, 1.68), Vector3(2.22, 1.56, 1.85), body_mat) # Cab
		_add_box(Vector3(0.0, 1.46, 2.52), Vector3(1.92, 0.66, 0.12), glass_mat, false) # Windshield
		_add_box(Vector3(0.0, 1.32, -0.92), Vector3(2.28, 1.72, 3.35), trim_mat) # Cargo Container
		_add_box(Vector3(0.0, 0.44, 0.0), Vector3(1.90, 0.26, 5.10), tire_mat) # Chassis
		for wx in [-1.08, 1.08]:
			_add_wheel(Vector3(wx, 0.46, 1.78), 0.46, 0.30, tire_mat, rim_mat)
			_add_wheel(Vector3(wx, 0.46, -1.60), 0.46, 0.34, tire_mat, rim_mat)
		_add_box(Vector3(-0.78, 0.72, 2.61), Vector3(0.34, 0.16, 0.08), head_mat, false)
		_add_box(Vector3(0.78, 0.72, 2.61), Vector3(0.34, 0.16, 0.08), head_mat, false)
	else: # car
		_add_box(Vector3(0.0, 0.56, 0.0), Vector3(1.80, 0.58, 3.80), body_mat) # Lower chassis
		_add_box(Vector3(0.0, 1.04, -0.18), Vector3(1.52, 0.48, 2.05), body_mat) # Cabin
		_add_box(Vector3(0.0, 1.04, -0.16), Vector3(1.56, 0.38, 1.82), glass_mat, false) # Glass
		_add_box(Vector3(0.0, 0.92, -1.78), Vector3(1.58, 0.08, 0.24), trim_mat) # Rear Spoiler
		for wx in [-0.88, 0.88]:
			_add_wheel(Vector3(wx, 0.34, 1.18), 0.34, 0.22, tire_mat, rim_mat)
			_add_wheel(Vector3(wx, 0.34, -1.18), 0.34, 0.22, tire_mat, rim_mat)
		for hx in [-0.62, 0.62]:
			_add_box(Vector3(hx, 0.58, 1.91), Vector3(0.30, 0.12, 0.06), head_mat, false)
			_add_box(Vector3(hx, 0.58, -1.91), Vector3(0.32, 0.12, 0.06), tail_mat, false)

	_smoke_mat = StandardMaterial3D.new()
	_smoke_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_smoke_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_smoke_mat.albedo_color = Color(0.18, 0.18, 0.20, 0.65)
	_smoke_orb = MeshInstance3D.new()
	var sm := SphereMesh.new()
	sm.radius = 0.55; sm.height = 0.95
	_smoke_orb.mesh = sm
	_smoke_orb.position = Vector3(0.0, 1.35, 1.15)
	_smoke_orb.material_override = _smoke_mat
	_smoke_orb.visible = false
	_body_pivot.add_child(_smoke_orb)


func _add_box(pos: Vector3, sz: Vector3, mat: Material, record_body: bool = true) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	_body_pivot.add_child(mi)
	if record_body:
		_body_meshes.append(mi)


func _add_wheel(pos: Vector3, rad: float, width: float, t_mat: Material, r_mat: Material) -> void:
	var w := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = rad; cyl.bottom_radius = rad; cyl.height = width
	w.mesh = cyl
	w.rotation.z = PI * 0.5
	w.position = pos
	w.material_override = t_mat
	var rim := MeshInstance3D.new()
	var rcyl := CylinderMesh.new()
	rcyl.top_radius = rad * 0.58; rcyl.bottom_radius = rad * 0.58; rcyl.height = width + 0.02
	rim.mesh = rcyl
	rim.material_override = r_mat
	w.add_child(rim)
	_body_pivot.add_child(w)
	_wheels.append(w)


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m


func get_seat_position() -> Vector3:
	return global_position + Vector3(0.0, 0.95 if kind == "bike" else 1.15, 0.0)


func get_exit_position() -> Vector3:
	var left_dir := Vector3(cos(yaw), 0.0, -sin(yaw))
	return global_position + left_dir * 2.25 + Vector3(0.0, 0.15, 0.0)


func step_vehicle(delta: float, throttle: float, steer: float, all_actors: Array) -> void:
	if is_wreck:
		wreck_ttl -= delta
		return

	# Decay per-victim ram cooldown
	for key in _ram_cd.keys():
		_ram_cd[key] = float(_ram_cd[key]) - delta
		if float(_ram_cd[key]) <= 0.0:
			_ram_cd.erase(key)

	if not is_on_floor():
		velocity.y -= 20.0 * delta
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

		var spd_frac: float = clampf(absf(cur_speed) / 4.5, 0.0, 1.0)
		var dir_sign: float = 1.0 if cur_speed >= 0.0 else -1.0
		yaw -= steer * turn_rate * spd_frac * dir_sign * delta

	var fwd := Vector3(sin(yaw), 0.0, cos(yaw))
	velocity.x = fwd.x * cur_speed
	velocity.z = fwd.z * cur_speed
	move_and_slide()
	if is_on_wall():
		cur_speed *= 0.45

	# Clamp inside playable Keraniganj bounds
	var bound: float = KeraniganjMap.MAP_HALF - 4.0
	global_position.x = clampf(global_position.x, -bound, bound)
	global_position.z = clampf(global_position.z, -bound, bound)

	if _body_pivot != null:
		_body_pivot.rotation.y = yaw
		var lean: float = clampf(steer * (cur_speed / maxf(4.0, max_spd)) * (0.22 if kind == "bike" else 0.06), -0.24, 0.24)
		_body_pivot.rotation.z = lerpf(_body_pivot.rotation.z, lean, minf(1.0, delta * 8.0))

	for w in _wheels:
		w.rotate_x(cur_speed * delta * 2.6)

	if _smoke_orb != null and _smoke_orb.visible:
		var pulse: float = 0.85 + 0.25 * sin(Time.get_ticks_msec() * 0.012)
		_smoke_orb.scale = Vector3.ONE * pulse
		_smoke_orb.position.y = 1.35 + pulse * 0.18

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
		var char_mat := _mat(Color(0.10, 0.10, 0.12), 0.96, 0.10)
		for bm in _body_meshes:
			bm.material_override = char_mat
		destroyed.emit(self, attacker, global_position)
	return dmg
