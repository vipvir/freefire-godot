class_name LobbyStage
extends Node3D

var _holo_ring: MeshInstance3D = null
var _time: float = 0.0


func _ready() -> void:
	_build_environment()
	_build_lighting()
	_build_hangar_floor()
	_build_podium()
	_build_hangar_backdrop()


func _process(delta: float) -> void:
	_time += delta
	if _holo_ring != null:
		_holo_ring.rotation.y += delta * 0.45
		_holo_ring.position.y = 0.22 + sin(_time * 2.2) * 0.015


func _build_environment() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.04, 0.07, 0.14)
	sky_mat.sky_horizon_color = Color(0.11, 0.19, 0.32)
	sky_mat.ground_bottom_color = Color(0.03, 0.04, 0.08)
	sky_mat.ground_horizon_color = Color(0.08, 0.12, 0.22)
	sky_mat.sun_angle_max = 12.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.38, 0.46, 0.62)
	env.ambient_light_energy = 0.72
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.glow_enabled = true
	env.glow_intensity = 0.65
	env.glow_bloom = 0.22
	env.fog_enabled = true
	env.fog_light_color = Color(0.09, 0.14, 0.24)
	env.fog_density = 0.016

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lighting() -> void:
	# Warm golden key light from front-right (Free Fire hero face highlight)
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.92, 0.80)
	key_light.light_energy = 1.65
	key_light.shadow_enabled = true
	key_light.rotation_degrees = Vector3(-34.0, 32.0, 0.0)
	add_child(key_light)

	# Cool cyan rim light from rear-left for sharp hero silhouette
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color(0.28, 0.78, 1.0)
	rim_light.light_energy = 1.15
	rim_light.rotation_degrees = Vector3(-18.0, -142.0, 0.0)
	add_child(rim_light)

	# Subtle warm amber spotlight illuminating podium & hero
	var spot := OmniLight3D.new()
	spot.light_color = Color(1.0, 0.76, 0.35)
	spot.light_energy = 1.4
	spot.omni_range = 7.5
	spot.position = Vector3(1.6, 2.3, 2.2)
	add_child(spot)


func _build_hangar_floor() -> void:
	var floor_mat := StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.07, 0.09, 0.14)
	floor_mat.metallic = 0.55
	floor_mat.roughness = 0.28

	var floor_mesh := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(54.0, 54.0)
	floor_mesh.mesh = plane
	floor_mesh.material_override = floor_mat
	add_child(floor_mesh)

	# Tactical floor grid accent lines
	var line_mat := StandardMaterial3D.new()
	line_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	line_mat.albedo_color = Color(0.18, 0.45, 0.72, 0.35)
	line_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	for i in range(-12, 13, 3):
		_add_box(Vector3(float(i), 0.006, 0.0), Vector3(0.03, 0.005, 28.0), line_mat)
		_add_box(Vector3(0.0, 0.006, float(i)), Vector3(28.0, 0.005, 0.03), line_mat)


func _build_podium() -> void:
	var base_mat := StandardMaterial3D.new()
	base_mat.albedo_color = Color(0.11, 0.15, 0.22)
	base_mat.metallic = 0.75
	base_mat.roughness = 0.25

	var gold_glow := StandardMaterial3D.new()
	gold_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	gold_glow.albedo_color = Color(1.0, 0.74, 0.14)

	var cyan_glow := StandardMaterial3D.new()
	cyan_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_glow.albedo_color = Color(0.24, 0.84, 1.0, 0.75)
	cyan_glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Lower platform
	var tier1 := MeshInstance3D.new()
	var c1 := CylinderMesh.new()
	c1.top_radius = 1.62
	c1.bottom_radius = 1.84
	c1.height = 0.10
	c1.radial_segments = 8
	tier1.mesh = c1
	tier1.position.y = 0.05
	tier1.material_override = base_mat
	add_child(tier1)

	# Glowing amber trim ring
	var trim := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 1.48
	c2.bottom_radius = 1.54
	c2.height = 0.03
	c2.radial_segments = 8
	trim.mesh = c2
	trim.position.y = 0.115
	trim.material_override = gold_glow
	add_child(trim)

	# Upper stage surface (height 0.18m where hero stands)
	var tier2 := MeshInstance3D.new()
	var c3 := CylinderMesh.new()
	c3.top_radius = 1.38
	c3.bottom_radius = 1.46
	c3.height = 0.08
	c3.radial_segments = 8
	tier2.mesh = c3
	tier2.position.y = 0.14
	tier2.material_override = base_mat
	add_child(tier2)

	# Rotating holographic cyan outer ring
	_holo_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.86
	tor.outer_radius = 1.94
	tor.rings = 6
	tor.ring_segments = 6
	_holo_ring.mesh = tor
	_holo_ring.position.y = 0.22
	_holo_ring.scale.y = 0.25
	_holo_ring.material_override = cyan_glow
	add_child(_holo_ring)


func _build_hangar_backdrop() -> void:
	var steel := StandardMaterial3D.new()
	steel.albedo_color = Color(0.11, 0.14, 0.20)
	steel.metallic = 0.65
	steel.roughness = 0.45

	var amber_strip := StandardMaterial3D.new()
	amber_strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_strip.albedo_color = Color(1.0, 0.66, 0.12)

	var cyan_strip := StandardMaterial3D.new()
	cyan_strip.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cyan_strip.albedo_color = Color(0.22, 0.80, 1.0)

	# Angled hangar pillars left & right
	for x_side in [-5.8, 5.8]:
		for z_back in [-4.5, -8.5, -12.5]:
			var p := _add_box(Vector3(x_side, 3.2, z_back), Vector3(0.7, 7.0, 0.9), steel)
			p.rotation.z = 0.16 if x_side < 0.0 else -0.16
			var s := _add_box(Vector3(x_side * 0.94, 3.2, z_back + 0.48), Vector3(0.09, 5.4, 0.08), amber_strip if x_side < 0.0 else cyan_strip)
			s.rotation.z = p.rotation.z

	# Overhead gantry beams + light bars
	for z_b in [-4.5, -8.5, -12.5]:
		_add_box(Vector3(0.0, 6.4, z_b), Vector3(11.0, 0.55, 0.7), steel)
		_add_box(Vector3(0.0, 6.08, z_b), Vector3(7.5, 0.08, 0.16), amber_strip)

	# Background Tactical Emblem Wall & Crate Silhouettes
	_add_box(Vector3(0.0, 2.6, -11.5), Vector3(8.5, 5.2, 0.6), steel)
	_add_box(Vector3(0.0, 2.8, -11.15), Vector3(5.8, 0.10, 0.08), amber_strip)
	_add_box(Vector3(0.0, 1.2, -11.15), Vector3(5.8, 0.08, 0.08), cyan_strip)

	# Tactical crates left & right background
	_add_box(Vector3(-3.6, 0.55, -5.8), Vector3(1.5, 1.1, 1.2), steel).rotation.y = 0.35
	_add_box(Vector3(3.8, 0.45, -6.2), Vector3(1.4, 0.9, 1.1), steel).rotation.y = -0.45


func _add_box(pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.position = pos
	m.material_override = mat
	add_child(m)
	return m
