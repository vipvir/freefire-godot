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
	_build_hero_vfx()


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
	# Warm golden-hour directional sun with crisp tight 10m soft shadow frustum on hero
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.90, 0.78)
	key_light.light_energy = 1.75
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 10.0
	key_light.shadow_bias = 0.03
	key_light.shadow_normal_bias = 1.4
	key_light.shadow_blur = 2.2
	key_light.rotation_degrees = Vector3(-28.0, 38.0, 0.0)
	add_child(key_light)

	# Cool tactical cyan rim light etching hero left/hair silhouette
	var rim_left := SpotLight3D.new()
	rim_left.light_color = Color(0.32, 0.78, 1.0)
	rim_left.light_energy = 3.2
	rim_left.spot_range = 8.0
	rim_left.spot_angle = 44.0
	rim_left.spot_attenuation = 0.65
	rim_left.position = Vector3(-2.4, 2.35, -2.1)
	rim_left.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)
	add_child(rim_left)

	# Warm amber sunset rim light etching hero right/shoulder silhouette
	var rim_right := SpotLight3D.new()
	rim_right.light_color = Color(1.0, 0.60, 0.22)
	rim_right.light_energy = 3.0
	rim_right.spot_range = 8.0
	rim_right.spot_angle = 44.0
	rim_right.spot_attenuation = 0.65
	rim_right.position = Vector3(2.3, 2.25, -2.2)
	rim_right.look_at(Vector3(0.0, 1.15, 0.0), Vector3.UP)
	add_child(rim_right)

	# Soft studio key bounce illuminating hero face & eyes cleanly
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.94, 0.88)
	fill.light_energy = 0.88
	fill.omni_range = 6.5
	fill.position = Vector3(-1.1, 1.85, 2.2)
	add_child(fill)

	# Pedestal amber up-glow bounce light onto lower saree/boots
	var pad_bounce := OmniLight3D.new()
	pad_bounce.light_color = Color(1.0, 0.74, 0.32)
	pad_bounce.light_energy = 0.65
	pad_bounce.omni_range = 3.2
	pad_bounce.position = Vector3(0.0, 0.28, 0.75)
	add_child(pad_bounce)

	# Warm overhead gantry floodlight wash on backdrop crates & deck
	var back_wash := OmniLight3D.new()
	back_wash.light_color = Color(1.0, 0.68, 0.36)
	back_wash.light_energy = 1.25
	back_wash.omni_range = 11.5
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
	deck_mat.uv1_scale = Vector3(12.0, 12.0, 1.0)
	deck_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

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
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.18, 0.21, 0.26)
	steel.normal_enabled = true
	steel.normal_texture = metal_maps["normal"] as Texture2D
	steel.roughness = 0.48
	steel.metallic = 0.68

	# Real Sketchfab PBR Tactical Props (Shipping Container, Sandbags, AirDrop Crate, Weapon Chest)
	_spawn_prop_glb("res://assets/models/props/container.glb", Vector3(-4.9, 0.0, -6.2), 0.44, 5.2)
	_spawn_prop_glb("res://assets/models/props/sandbag.glb", Vector3(-2.7, 0.0, -4.3), 0.50, 3.8)
	_spawn_prop_glb("res://assets/models/props/airdrop.glb", Vector3(3.6, 0.0, -4.9), -0.45, 1.48)
	_spawn_prop_glb("res://assets/models/props/crate.glb", Vector3(2.3, 0.0, -3.9), -0.82, 1.35)

	# Steel Floodlight Lattice Gantry Arches + Floodlight Pods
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


func _spawn_prop_glb(path: String, world_pos: Vector3, yaw: float, target_max_dim: float) -> void:
	if not ResourceLoader.exists(path):
		return
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return
	var inst: Node = (packed as PackedScene).instantiate()
	if not (inst is Node3D):
		inst.queue_free()
		return
	var prop_root := inst as Node3D
	HumanoidPoser.stop_all_animations(prop_root)

	var holder := Node3D.new()
	holder.position = world_pos
	holder.rotation.y = yaw
	holder.add_child(prop_root)
	add_child(holder)

	var res: Dictionary = HumanoidPoser.compute_aabb(prop_root, Transform3D.IDENTITY)
	if bool(res.get("ok", false)):
		var box: AABB = res["box"] as AABB
		var max_d: float = maxf(0.05, maxf(box.size.x, maxf(box.size.y, box.size.z)))
		var s: float = target_max_dim / max_d
		prop_root.scale = Vector3.ONE * s
		prop_root.position = Vector3(
			-(box.position.x + box.size.x * 0.5) * s,
			-box.position.y * s,
			-(box.position.z + box.size.z * 0.5) * s
		)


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
		"albedo": _tex_from_bytes(w, h, alb),
		"normal": _tex_from_bytes(w, h, nrm),
		"roughness": _tex_from_bytes(w, h, rgh),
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
		"albedo": _tex_from_bytes(w, h, alb),
		"normal": _tex_from_bytes(w, h, nrm),
	}


func _tex_from_bytes(w: int, h: int, data: PackedByteArray) -> ImageTexture:
	var img := Image.create_from_data(w, h, false, Image.FORMAT_RGBA8, data)
	img.generate_mipmaps()
	return ImageTexture.create_from_image(img)


func _build_hero_vfx() -> void:
	# Free Fire style rising golden embers & tactical hologram summon aura
	var pmat := ParticleProcessMaterial.new()
	pmat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_RING
	pmat.emission_ring_axis = Vector3.UP
	pmat.emission_ring_height = 0.15
	pmat.emission_ring_radius = 1.65
	pmat.emission_ring_inner_radius = 0.85
	pmat.direction = Vector3(0.0, 1.0, 0.0)
	pmat.spread = 14.0
	pmat.gravity = Vector3(0.0, 0.12, 0.0)
	pmat.initial_velocity_min = 0.28
	pmat.initial_velocity_max = 0.65
	pmat.scale_min = 0.45
	pmat.scale_max = 1.25
	pmat.color = Color(1.0, 0.80, 0.34, 0.85)

	var spark_mat := StandardMaterial3D.new()
	spark_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	spark_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	spark_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	spark_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	spark_mat.albedo_color = Color(1.0, 0.86, 0.42, 0.90)

	var spark_mesh := QuadMesh.new()
	spark_mesh.size = Vector2(0.032, 0.032)
	spark_mesh.material = spark_mat

	var embers := GPUParticles3D.new()
	embers.name = "HeroEmbersVFX"
	embers.amount = 96
	embers.lifetime = 3.2
	embers.preprocess = 2.0
	embers.process_material = pmat
	embers.draw_pass_1 = spark_mesh
	embers.position = Vector3(0.0, 0.14, 0.0)
	add_child(embers)

	# Subtle translucent glowing hologram cylinder skirt around pedestal edge
	var aura_mat := StandardMaterial3D.new()
	aura_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	aura_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	aura_mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	aura_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	aura_mat.albedo_color = Color(0.28, 0.72, 1.0, 0.08)

	var aura := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.32
	cyl.bottom_radius = 1.22
	cyl.height = 0.35
	cyl.radial_segments = 64
	cyl.cap_top = false
	cyl.cap_bottom = false
	aura.mesh = cyl
	aura.position.y = 0.22
	aura.material_override = aura_mat
	add_child(aura)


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
