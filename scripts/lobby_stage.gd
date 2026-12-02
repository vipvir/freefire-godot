class_name LobbyStage
extends Node3D

var _turntable_ring: MeshInstance3D = null
var _beacon_mat: StandardMaterial3D = null
var _drop_beacon_mat: StandardMaterial3D = null
var _time: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_lighting()
	_build_command_deck()
	_build_turntable()
	_build_tactical_backdrop()


func _process(delta: float) -> void:
	_time += delta
	if _turntable_ring != null:
		_turntable_ring.rotation.y += delta * 0.25
	var pulse: float = 0.55 + 0.45 * sin(_time * 3.8)
	if _beacon_mat != null:
		_beacon_mat.emission_energy_multiplier = 0.6 + 2.2 * pulse
	if _drop_beacon_mat != null:
		_drop_beacon_mat.emission_energy_multiplier = 0.4 + 1.8 * (0.5 + 0.5 * cos(_time * 2.6))


func _build_environment() -> void:
	# Rich Free Fire golden-hour sunset tactical rooftop atmosphere
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.08, 0.14, 0.26)
	sky_mat.sky_horizon_color = Color(0.68, 0.42, 0.26)
	sky_mat.sky_curve = 0.11
	sky_mat.ground_bottom_color = Color(0.07, 0.09, 0.14)
	sky_mat.ground_horizon_color = Color(0.42, 0.28, 0.22)
	sky_mat.sun_angle_max = 16.0
	sky_mat.sun_curve = 0.09

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.55
	env.ambient_light_energy = 0.80
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
	env.glow_enabled = true
	env.glow_intensity = 0.42
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.42, 0.30, 0.26)
	env.fog_light_energy = 0.85
	env.fog_density = 0.015

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Reflection probe so concrete scuffs, Zari gold trim, bangles, and eyes reflect sunset tones
	var probe := ReflectionProbe.new()
	probe.size = Vector3(24.0, 10.0, 24.0)
	probe.position = Vector3(0.0, 2.2, 0.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.85
	add_child(probe)


func _build_lighting() -> void:
	# Warm golden-hour directional sun with crisp nearby hero shadow frustum
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.88, 0.72)
	key_light.light_energy = 1.85
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 16.0
	key_light.shadow_bias = 0.04
	key_light.shadow_normal_bias = 1.6
	key_light.rotation_degrees = Vector3(-28.0, 38.0, 0.0)
	add_child(key_light)

	# Cool evening sky rim light behind hero
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color(0.42, 0.72, 1.0)
	rim_light.light_energy = 0.90
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-18.0, -138.0, 0.0)
	add_child(rim_light)

	# Balanced soft studio fill on character's front & saree pleats
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.92, 0.85)
	fill.light_energy = 0.95
	fill.omni_range = 6.5
	fill.position = Vector3(-1.3, 1.85, 2.3)
	add_child(fill)

	# Warm overhead gantry floodlight wash on backdrop crates & deck
	var back_wash := OmniLight3D.new()
	back_wash.light_color = Color(1.0, 0.68, 0.36)
	back_wash.light_energy = 1.15
	back_wash.omni_range = 10.5
	back_wash.position = Vector3(0.0, 4.6, -5.8)
	add_child(back_wash)


func _build_command_deck() -> void:
	var concrete_maps: Dictionary = _make_concrete_maps()
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_texture = concrete_maps["albedo"] as Texture2D
	deck_mat.normal_enabled = true
	deck_mat.normal_texture = concrete_maps["normal"] as Texture2D
	deck_mat.normal_scale = 1.1
	deck_mat.roughness_texture = concrete_maps["roughness"] as Texture2D
	deck_mat.roughness = 0.92
	deck_mat.metallic = 0.08
	deck_mat.uv1_scale = Vector3(14.0, 14.0, 1.0)

	var paint_yellow := _mat(Color(0.76, 0.56, 0.16), 0.82, 0.04)

	var deck := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(44.0, 0.4, 44.0)
	deck.mesh = plane
	deck.position = Vector3(0.0, -0.2, 0.0)
	deck.material_override = deck_mat
	add_child(deck)

	# Painted tactical helipad ring around turntable
	var pad_ring := MeshInstance3D.new()
	var r_mesh := TorusMesh.new()
	r_mesh.inner_radius = 2.28
	r_mesh.outer_radius = 2.40
	r_mesh.rings = 64
	r_mesh.ring_segments = 8
	pad_ring.mesh = r_mesh
	pad_ring.position.y = 0.004
	pad_ring.scale.y = 0.08
	pad_ring.material_override = paint_yellow
	add_child(pad_ring)

	# Radial dashed tactical perimeter ticks
	for ang_i in 16:
		var ang: float = float(ang_i) * (TAU / 16.0)
		var seg := _add_box(Vector3(sin(ang) * 2.85, 0.005, cos(ang) * 2.85), Vector3(0.32, 0.008, 0.10), paint_yellow)
		seg.rotation.y = ang

	# Concrete perimeter Jersey barriers framing rooftop helipad edge (NOT flat wall blocks!)
	var jersey_mat := StandardMaterial3D.new()
	jersey_mat.albedo_color = Color(0.55, 0.56, 0.58)
	jersey_mat.albedo_texture = concrete_maps["albedo"] as Texture2D
	jersey_mat.normal_enabled = true
	jersey_mat.normal_texture = concrete_maps["normal"] as Texture2D
	jersey_mat.roughness = 0.88
	jersey_mat.uv1_scale = Vector3(2.0, 1.0, 1.0)

	var barrier_mesh := _make_jersey_barrier_mesh(2.6)
	for bx in [-6.0, -3.1, 0.0, 3.1, 6.0]:
		var jb := MeshInstance3D.new()
		jb.mesh = barrier_mesh
		jb.position = Vector3(bx, 0.0, -7.8)
		jb.material_override = jersey_mat
		add_child(jb)
	# Caution top cap bars on select barriers
	_add_box(Vector3(-3.1, 0.72, -7.8), Vector3(1.1, 0.05, 0.24), paint_yellow)
	_add_box(Vector3(3.1, 0.72, -7.8), Vector3(1.1, 0.05, 0.24), paint_yellow)


func _build_turntable() -> void:
	var metal_maps: Dictionary = _make_brushed_steel_maps()
	var plinth_mat := StandardMaterial3D.new()
	plinth_mat.albedo_color = Color(0.18, 0.21, 0.26)
	plinth_mat.normal_enabled = true
	plinth_mat.normal_texture = metal_maps["normal"] as Texture2D
	plinth_mat.roughness = 0.42
	plinth_mat.metallic = 0.72

	var deck_pad_mat := StandardMaterial3D.new()
	deck_pad_mat.albedo_color = Color(0.24, 0.26, 0.30)
	deck_pad_mat.albedo_texture = metal_maps["albedo"] as Texture2D
	deck_pad_mat.normal_enabled = true
	deck_pad_mat.normal_texture = metal_maps["normal"] as Texture2D
	deck_pad_mat.roughness = 0.52
	deck_pad_mat.metallic = 0.48
	deck_pad_mat.uv1_scale = Vector3(4.0, 4.0, 1.0)

	var bolt_mat := _mat(Color(0.45, 0.48, 0.52), 0.30, 0.85)
	var amber_led := StandardMaterial3D.new()
	amber_led.albedo_color = Color(1.0, 0.72, 0.22)
	amber_led.emission_enabled = true
	amber_led.emission = Color(1.0, 0.65, 0.16)
	amber_led.emission_energy_multiplier = 1.45

	# Lower chamfered armor base (height 0.09)
	var base := MeshInstance3D.new()
	var c1 := CylinderMesh.new()
	c1.top_radius = 1.24
	c1.bottom_radius = 1.38
	c1.height = 0.09
	c1.radial_segments = 64
	base.mesh = c1
	base.position.y = 0.045
	base.material_override = plinth_mat
	add_child(base)

	# Upper rotating deck platform (top surface flush at y = 0.11)
	var top_pad := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 1.12
	c2.bottom_radius = 1.16
	c2.height = 0.024
	c2.radial_segments = 64
	top_pad.mesh = c2
	top_pad.position.y = 0.098
	top_pad.material_override = deck_pad_mat
	add_child(top_pad)

	# Perimeter hex clamps / steel tie-down lugs around turntable
	for i in 12:
		var ang: float = float(i) * (TAU / 12.0)
		var lug := _add_box(Vector3(sin(ang) * 1.26, 0.075, cos(ang) * 1.26), Vector3(0.09, 0.055, 0.12), bolt_mat)
		lug.rotation.y = ang

	# Subtle recessed glowing ring inset cleanly between tiers
	_turntable_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.16
	tor.outer_radius = 1.185
	tor.rings = 64
	tor.ring_segments = 12
	_turntable_ring.mesh = tor
	_turntable_ring.position.y = 0.096
	_turntable_ring.scale.y = 0.45
	_turntable_ring.material_override = amber_led
	add_child(_turntable_ring)


func _build_tactical_backdrop() -> void:
	var metal_maps: Dictionary = _make_brushed_steel_maps()
	var corr_maps: Dictionary = _make_corrugated_maps()
	var burlap_maps: Dictionary = _make_burlap_maps()
	var drop_maps: Dictionary = _make_airdrop_maps()

	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.18, 0.21, 0.26)
	steel.normal_enabled = true
	steel.normal_texture = metal_maps["normal"] as Texture2D
	steel.roughness = 0.48
	steel.metallic = 0.68

	# 1) Corrugated Olive Tactical Container (Back-Left)
	var container_mat := StandardMaterial3D.new()
	container_mat.albedo_color = Color(0.24, 0.29, 0.21)
	container_mat.albedo_texture = corr_maps["albedo"] as Texture2D
	container_mat.normal_enabled = true
	container_mat.normal_texture = corr_maps["normal"] as Texture2D
	container_mat.normal_scale = 1.8
	container_mat.roughness = 0.65
	container_mat.metallic = 0.25
	container_mat.uv1_scale = Vector3(3.5, 1.0, 1.0)

	var c_root := Node3D.new()
	c_root.position = Vector3(-4.5, 0.0, -5.8)
	c_root.rotation.y = 0.42
	add_child(c_root)
	_add_child_box(c_root, Vector3(0.0, 0.98, 0.0), Vector3(2.4, 1.96, 1.45), container_mat)
	# Steel corner frame rails & top trim on container
	for sx in [-1.18, 1.18]:
		for sz in [-0.70, 0.70]:
			_add_child_box(c_root, Vector3(sx, 0.98, sz), Vector3(0.10, 2.00, 0.10), steel)
	_add_child_box(c_root, Vector3(0.0, 1.95, 0.0), Vector3(2.46, 0.08, 1.52), steel)
	_add_child_box(c_root, Vector3(0.0, 0.05, 0.0), Vector3(2.46, 0.10, 1.52), steel)
	# Vertical cargo door locking rods
	for rx in [-0.28, 0.28]:
		_add_child_box(c_root, Vector3(rx, 0.98, 0.75), Vector3(0.035, 1.82, 0.035), _mat(Color(0.50, 0.52, 0.55), 0.35, 0.85))

	# 2) Sculpted Sandbag Bunker Stack (Rounded woven burlap pillows, NOT cubes!)
	var sandbag_mat := StandardMaterial3D.new()
	sandbag_mat.albedo_color = Color(0.56, 0.49, 0.36)
	sandbag_mat.albedo_texture = burlap_maps["albedo"] as Texture2D
	sandbag_mat.normal_enabled = true
	sandbag_mat.normal_texture = burlap_maps["normal"] as Texture2D
	sandbag_mat.normal_scale = 1.4
	sandbag_mat.roughness = 0.92

	var bag_root := Node3D.new()
	bag_root.position = Vector3(-3.3, 0.0, -4.35)
	bag_root.rotation.y = 0.48
	add_child(bag_root)
	for row_i in 3:
		var count: int = 3 - (row_i % 2)
		var x_off: float = float(row_i % 2) * 0.28
		for col_i in count:
			var bag := MeshInstance3D.new()
			var cap := CapsuleMesh.new()
			cap.radius = 0.15
			cap.height = 0.62
			cap.radial_segments = 12
			bag.mesh = cap
			bag.rotation.z = PI * 0.5
			bag.scale = Vector3(0.68, 1.0, 1.28)
			bag.position = Vector3((float(col_i) - 1.0) * 0.56 + x_off, 0.10 + float(row_i) * 0.19, 0.0)
			bag.material_override = sandbag_mat
			bag_root.add_child(bag)

	# 3) High-Detail Free Fire AirDrop Supply Crate (Right-Rear)
	_build_airdrop_crate(Vector3(3.8, 0.0, -5.0), -0.46, drop_maps, steel)

	# 4) Steel Floodlight Lattice Gantry Arches + Floodlight Pods
	var flood_glow := StandardMaterial3D.new()
	flood_glow.albedo_color = Color(1.0, 0.90, 0.72)
	flood_glow.emission_enabled = true
	flood_glow.emission = Color(1.0, 0.82, 0.56)
	flood_glow.emission_energy_multiplier = 2.2

	for x_side in [-7.2, 7.2]:
		var tilt: float = 0.10 if x_side < 0.0 else -0.10
		var col := _add_box(Vector3(x_side, 3.0, -8.5), Vector3(0.42, 6.2, 0.42), steel)
		col.rotation.z = tilt
		# Base flange
		_add_box(Vector3(x_side * 1.04, 0.12, -8.5), Vector3(0.95, 0.24, 0.95), steel)
	_add_box(Vector3(0.0, 5.85, -8.5), Vector3(13.8, 0.38, 0.42), steel)
	# Overhead stadium floodlight pods along gantry beam
	for lx in [-3.4, 3.4]:
		var pod := _add_box(Vector3(lx, 5.58, -8.15), Vector3(0.75, 0.28, 0.34), steel)
		pod.rotation.x = 0.45
		var lens := _add_box(Vector3(lx, 5.52, -8.02), Vector3(0.64, 0.18, 0.06), flood_glow)
		lens.rotation.x = 0.45

	# 5) Radio Lattice Mast + Pulsing Aviation Beacon (Right Skyline)
	_add_box(Vector3(6.6, 2.8, -12.5), Vector3(0.24, 5.6, 0.24), steel)
	_add_box(Vector3(6.6, 4.4, -12.5), Vector3(0.85, 0.08, 0.08), steel)
	_beacon_mat = StandardMaterial3D.new()
	_beacon_mat.albedo_color = Color(1.0, 0.32, 0.15)
	_beacon_mat.emission_enabled = true
	_beacon_mat.emission = Color(1.0, 0.26, 0.10)
	_beacon_mat.emission_energy_multiplier = 2.0
	var b_bulb := MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.11
	b_bulb.mesh = sph
	b_bulb.position = Vector3(6.6, 5.7, -12.5)
	b_bulb.material_override = _beacon_mat
	add_child(b_bulb)

	# 6) Distant Urban Skyline Silhouettes + Warm Dusk Window Accents
	_build_skyline()


func _build_airdrop_crate(pos: Vector3, yaw: float, drop_maps: Dictionary, steel: StandardMaterial3D) -> void:
	var root := Node3D.new()
	root.position = pos
	root.rotation.y = yaw
	add_child(root)

	var body_mat := StandardMaterial3D.new()
	body_mat.albedo_color = Color(0.20, 0.38, 0.62)
	body_mat.albedo_texture = drop_maps["albedo"] as Texture2D
	body_mat.normal_enabled = true
	body_mat.normal_texture = drop_maps["normal"] as Texture2D
	body_mat.roughness = 0.56
	body_mat.metallic = 0.30

	var lid_mat := StandardMaterial3D.new()
	lid_mat.albedo_color = Color(0.68, 0.18, 0.18)
	lid_mat.normal_enabled = true
	lid_mat.normal_texture = drop_maps["normal"] as Texture2D
	lid_mat.roughness = 0.58
	lid_mat.metallic = 0.18

	var strap_mat := _mat(Color(0.88, 0.66, 0.18), 0.45, 0.35)

	# Main steel body + stepped top rim
	_add_child_box(root, Vector3(0.0, 0.58, 0.0), Vector3(1.18, 1.14, 1.18), body_mat)
	_add_child_box(root, Vector3(0.0, 1.22, 0.0), Vector3(1.26, 0.18, 1.26), lid_mat)
	# Heavy steel corner armor brackets
	for sx in [-0.57, 0.57]:
		for sz in [-0.57, 0.57]:
			_add_child_box(root, Vector3(sx, 0.58, sz), Vector3(0.11, 1.18, 0.11), steel)
	# Cargo tension straps & central latch clasp
	_add_child_box(root, Vector3(0.0, 0.62, 0.0), Vector3(1.22, 0.12, 1.22), strap_mat)
	_add_child_box(root, Vector3(0.0, 0.66, 0.0), Vector3(0.14, 1.24, 1.24), strap_mat)
	_add_child_box(root, Vector3(0.0, 0.66, 0.0), Vector3(1.24, 1.24, 0.14), strap_mat)
	_add_child_box(root, Vector3(0.0, 0.62, 0.63), Vector3(0.22, 0.24, 0.06), steel)

	# Blinking top AirDrop transponder beacon
	_drop_beacon_mat = StandardMaterial3D.new()
	_drop_beacon_mat.albedo_color = Color(1.0, 0.68, 0.18)
	_drop_beacon_mat.emission_enabled = true
	_drop_beacon_mat.emission = Color(1.0, 0.52, 0.12)
	_drop_beacon_mat.emission_energy_multiplier = 1.6
	_add_child_box(root, Vector3(0.0, 1.34, 0.0), Vector3(0.20, 0.07, 0.20), steel)
	_add_child_box(root, Vector3(0.0, 1.40, 0.0), Vector3(0.10, 0.07, 0.10), _drop_beacon_mat)


func _build_skyline() -> void:
	var bld_mat := _mat(Color(0.10, 0.12, 0.16), 0.90, 0.05)
	var win_mat := StandardMaterial3D.new()
	win_mat.albedo_color = Color(1.0, 0.78, 0.44)
	win_mat.emission_enabled = true
	win_mat.emission = Color(1.0, 0.72, 0.36)
	win_mat.emission_energy_multiplier = 1.35

	var towers := [
		[-16.0, -24.0, 3.2, 8.5],
		[-11.5, -27.0, 3.8, 12.0],
		[-6.8, -25.0, 2.8, 7.2],
		[-2.2, -29.0, 4.2, 14.5],
		[3.5, -26.0, 3.4, 10.5],
		[8.8, -28.0, 4.0, 13.0],
		[14.2, -24.5, 3.0, 9.0],
	]
	for t in towers:
		var bx: float = t[0]
		var bz: float = t[1]
		var bw: float = t[2]
		var bh: float = t[3]
		_add_box(Vector3(bx, bh * 0.5 - 1.5, bz), Vector3(bw, bh, bw * 0.8), bld_mat)
		# Tiny distant warm lit office window strips
		_add_box(Vector3(bx, bh * 0.65 - 1.5, bz + bw * 0.41), Vector3(bw * 0.55, 0.18, 0.05), win_mat)
		_add_box(Vector3(bx, bh * 0.42 - 1.5, bz + bw * 0.41), Vector3(bw * 0.40, 0.16, 0.05), win_mat)


func _make_jersey_barrier_mesh(length: float) -> ArrayMesh:
	var hl: float = length * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Cross-section profile points (y, z) around Z
	var pts := [
		Vector2(-0.26, 0.0),
		Vector2(0.26, 0.0),
		Vector2(0.26, 0.14),
		Vector2(0.11, 0.36),
		Vector2(0.08, 0.70),
		Vector2(-0.08, 0.70),
		Vector2(-0.11, 0.36),
		Vector2(-0.26, 0.14),
	]
	for i in range(pts.size()):
		var p0: Vector2 = pts[i]
		var p1: Vector2 = pts[(i + 1) % pts.size()]
		var v00 := Vector3(-hl, p0.y, p0.x)
		var v01 := Vector3(hl, p0.y, p0.x)
		var v10 := Vector3(-hl, p1.y, p1.x)
		var v11 := Vector3(hl, p1.y, p1.x)
		var u0: float = float(i) / float(pts.size())
		var u1: float = float(i + 1) / float(pts.size())
		st.set_uv(Vector2(0.0, u0)); st.add_vertex(v00)
		st.set_uv(Vector2(0.0, u1)); st.add_vertex(v10)
		st.set_uv(Vector2(1.0, u1)); st.add_vertex(v11)
		st.set_uv(Vector2(0.0, u0)); st.add_vertex(v00)
		st.set_uv(Vector2(1.0, u1)); st.add_vertex(v11)
		st.set_uv(Vector2(1.0, u0)); st.add_vertex(v01)
	st.generate_normals()
	return st.commit()


# ---------------------------------------------------------------------------
# Fast Runtime Procedural PBR Texture Generators (PackedByteArray)
# ---------------------------------------------------------------------------
func _make_concrete_maps() -> Dictionary:
	var w := 256
	var h := 256
	var alb := PackedByteArray()
	var nrm := PackedByteArray()
	var rgh := PackedByteArray()
	alb.resize(w * h * 4)
	nrm.resize(w * h * 4)
	rgh.resize(w * h * 4)

	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in h:
		for x in w:
			var n1: float = _hash(x, y)
			var n2: float = _hash(x >> 2, y >> 2)
			var seam: float = 0.0
			if x < 3 or y < 3:
				seam = -0.45
			heights[y * w + x] = n1 * 0.25 + n2 * 0.35 + seam
			var base: int = clampi(int(48.0 + n1 * 18.0 + n2 * 22.0 + seam * 25.0), 16, 120)
			var idx: int = (y * w + x) * 4
			alb[idx] = base
			alb[idx + 1] = clampi(base + 4, 0, 255)
			alb[idx + 2] = clampi(base + 10, 0, 255)
			alb[idx + 3] = 255
			var rv: int = clampi(int(180.0 + n2 * 60.0 - seam * 30.0), 120, 245)
			rgh[idx] = rv
			rgh[idx + 1] = rv
			rgh[idx + 2] = rv
			rgh[idx + 3] = 255

	_fill_normal_bytes(w, h, heights, 1.8, nrm)
	return {
		"albedo": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, alb)),
		"normal": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, nrm)),
		"roughness": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, rgh)),
	}


func _make_brushed_steel_maps() -> Dictionary:
	var w := 128
	var h := 128
	var alb := PackedByteArray()
	var nrm := PackedByteArray()
	alb.resize(w * h * 4)
	nrm.resize(w * h * 4)
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in h:
		var streak: float = _hash(17, y)
		for x in w:
			var grain: float = streak * 0.7 + _hash(x, y) * 0.3
			heights[y * w + x] = grain * 0.3
			var v: int = clampi(int(180.0 + grain * 45.0), 120, 240)
			var idx: int = (y * w + x) * 4
			alb[idx] = v; alb[idx + 1] = v; alb[idx + 2] = clampi(v + 8, 0, 255); alb[idx + 3] = 255
	_fill_normal_bytes(w, h, heights, 1.4, nrm)
	return {
		"albedo": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, alb)),
		"normal": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, nrm)),
	}


func _make_corrugated_maps() -> Dictionary:
	var w := 128
	var h := 128
	var alb := PackedByteArray()
	var nrm := PackedByteArray()
	alb.resize(w * h * 4)
	nrm.resize(w * h * 4)
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in h:
		for x in w:
			var rib: float = sin(float(x) / float(w) * TAU * 6.0)
			var grit: float = _hash(x, y) * 0.15
			heights[y * w + x] = rib * 0.65 + grit
			var shade: int = clampi(int(205.0 + rib * 34.0 + grit * 25.0), 120, 255)
			var idx: int = (y * w + x) * 4
			alb[idx] = shade; alb[idx + 1] = shade; alb[idx + 2] = shade; alb[idx + 3] = 255
	_fill_normal_bytes(w, h, heights, 2.2, nrm)
	return {
		"albedo": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, alb)),
		"normal": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, nrm)),
	}


func _make_burlap_maps() -> Dictionary:
	var w := 128
	var h := 128
	var alb := PackedByteArray()
	var nrm := PackedByteArray()
	alb.resize(w * h * 4)
	nrm.resize(w * h * 4)
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in h:
		for x in w:
			var weave: float = sin(float(x) * 0.9) * sin(float(y) * 0.9)
			heights[y * w + x] = weave * 0.4 + _hash(x, y) * 0.2
			var c: int = clampi(int(215.0 + weave * 28.0), 140, 250)
			var idx: int = (y * w + x) * 4
			alb[idx] = c; alb[idx + 1] = clampi(c - 8, 0, 255); alb[idx + 2] = clampi(c - 18, 0, 255); alb[idx + 3] = 255
	_fill_normal_bytes(w, h, heights, 1.8, nrm)
	return {
		"albedo": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, alb)),
		"normal": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, nrm)),
	}


func _make_airdrop_maps() -> Dictionary:
	var w := 128
	var h := 128
	var alb := PackedByteArray()
	var nrm := PackedByteArray()
	alb.resize(w * h * 4)
	nrm.resize(w * h * 4)
	var heights := PackedFloat32Array()
	heights.resize(w * h)
	for y in h:
		for x in w:
			var panel_seam: float = -0.5 if (x % 64 < 3 or y % 64 < 3) else 0.0
			var wear: float = _hash(x, y) * 0.22
			heights[y * w + x] = panel_seam + wear
			var c: int = clampi(int(215.0 + panel_seam * 60.0 + wear * 28.0), 100, 255)
			var idx: int = (y * w + x) * 4
			alb[idx] = c; alb[idx + 1] = c; alb[idx + 2] = c; alb[idx + 3] = 255
	_fill_normal_bytes(w, h, heights, 2.0, nrm)
	return {
		"albedo": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, alb)),
		"normal": ImageTexture.create_from_image(Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, nrm)),
	}


func _fill_normal_bytes(w: int, h: int, heights: PackedFloat32Array, strength: float, out: PackedByteArray) -> void:
	for y in h:
		var ym: int = (y - 1 + h) % h
		var yp: int = (y + 1) % h
		for x in w:
			var xm: int = (x - 1 + w) % w
			var xp: int = (x + 1) % w
			var dx: float = (heights[y * w + xp] - heights[y * w + xm]) * strength
			var dy: float = (heights[yp * w + x] - heights[ym * w + x]) * strength
			var v := Vector3(-dx, -dy, 1.0).normalized()
			var idx: int = (y * w + x) * 4
			out[idx] = clampi(int((v.x * 0.5 + 0.5) * 255.0), 0, 255)
			out[idx + 1] = clampi(int((v.y * 0.5 + 0.5) * 255.0), 0, 255)
			out[idx + 2] = clampi(int((v.z * 0.5 + 0.5) * 255.0), 0, 255)
			out[idx + 3] = 255


func _hash(x: int, y: int) -> float:
	var n: int = ((x * 374761393) + (y * 668265263)) & 0x7FFFFFFF
	n = ((n ^ (n >> 13)) * 1274126177) & 0x7FFFFFFF
	return float((n ^ (n >> 16)) & 0xFFFF) / 65535.0


func _add_box(pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	return _add_child_box(self, pos, sz, mat)


func _add_child_box(parent: Node3D, pos: Vector3, sz: Vector3, mat: Material) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.position = pos
	m.material_override = mat
	parent.add_child(m)
	return m


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
