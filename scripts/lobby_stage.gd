class_name LobbyStage
extends Node3D

var _turntable_ring: MeshInstance3D = null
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


func _build_environment() -> void:
	# Rich Free Fire sunset / dusk military command atmosphere (no black void!)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.18, 0.30)
	sky_mat.sky_horizon_color = Color(0.56, 0.38, 0.26)
	sky_mat.ground_bottom_color = Color(0.08, 0.10, 0.15)
	sky_mat.ground_horizon_color = Color(0.32, 0.26, 0.22)
	sky_mat.sun_angle_max = 18.0

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_energy = 0.85
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.45
	env.glow_bloom = 0.12
	env.fog_enabled = true
	env.fog_light_color = Color(0.28, 0.24, 0.26)
	env.fog_density = 0.012

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)


func _build_lighting() -> void:
	# Warm golden sunset key light with short shadow distance & bias (eliminates shadow acne!)
	var key_light := DirectionalLight3D.new()
	key_light.light_color = Color(1.0, 0.90, 0.76)
	key_light.light_energy = 1.75
	key_light.shadow_enabled = true
	key_light.directional_shadow_max_distance = 14.0
	key_light.shadow_bias = 0.05
	key_light.shadow_normal_bias = 2.0
	key_light.rotation_degrees = Vector3(-32.0, 34.0, 0.0)
	add_child(key_light)

	# Cool sky-blue rim light from behind-left
	var rim_light := DirectionalLight3D.new()
	rim_light.light_color = Color(0.45, 0.78, 1.0)
	rim_light.light_energy = 0.95
	rim_light.shadow_enabled = false
	rim_light.rotation_degrees = Vector3(-20.0, -140.0, 0.0)
	add_child(rim_light)

	# Soft warm fill light in front of hero's face & rifle
	var fill := OmniLight3D.new()
	fill.light_color = Color(1.0, 0.92, 0.84)
	fill.light_energy = 1.1
	fill.omni_range = 6.5
	fill.position = Vector3(-1.2, 1.9, 2.4)
	add_child(fill)


func _build_command_deck() -> void:
	# Clean concrete rooftop helipad deck instead of Tron black grid
	var deck_mat := _mat(Color(0.20, 0.22, 0.26), 0.78, 0.15)
	var trim_mat := _mat(Color(0.14, 0.16, 0.20), 0.70, 0.25)
	var stripe_mat := _mat(Color(0.92, 0.66, 0.14), 0.55, 0.10)

	var deck := MeshInstance3D.new()
	var plane := BoxMesh.new()
	plane.size = Vector3(36.0, 0.4, 36.0)
	deck.mesh = plane
	deck.position = Vector3(0.0, -0.2, 0.0)
	deck.material_override = deck_mat
	add_child(deck)

	# Helipad outer caution markings around platform
	for ang_i in 12:
		var ang: float = float(ang_i) * (TAU / 12.0)
		var seg := _add_box(Vector3(sin(ang) * 2.4, 0.008, cos(ang) * 2.4), Vector3(0.55, 0.015, 0.14), stripe_mat)
		seg.rotation.y = ang

	# Subtle dark border curb at rear edge of rooftop helipad
	_add_box(Vector3(0.0, 0.35, -7.8), Vector3(26.0, 0.7, 0.55), trim_mat)
	_add_box(Vector3(0.0, 0.72, -7.8), Vector3(26.0, 0.08, 0.62), stripe_mat)


func _build_turntable() -> void:
	# Sleek smooth 48-segment tactical gunmetal pedestal (height = 0.10m)
	var metal := _mat(Color(0.16, 0.19, 0.25), 0.38, 0.65)
	var inner := _mat(Color(0.24, 0.28, 0.34), 0.50, 0.40)

	var amber_rim := StandardMaterial3D.new()
	amber_rim.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	amber_rim.albedo_color = Color(1.0, 0.74, 0.18)

	var base := MeshInstance3D.new()
	var c1 := CylinderMesh.new()
	c1.top_radius = 1.26
	c1.bottom_radius = 1.40
	c1.height = 0.10
	c1.radial_segments = 48
	base.mesh = c1
	base.position.y = 0.05
	base.material_override = metal
	add_child(base)

	var top_pad := MeshInstance3D.new()
	var c2 := CylinderMesh.new()
	c2.top_radius = 1.12
	c2.bottom_radius = 1.18
	c2.height = 0.02
	c2.radial_segments = 48
	top_pad.mesh = c2
	top_pad.position.y = 0.10
	top_pad.material_override = inner
	add_child(top_pad)

	_turntable_ring = MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 1.24
	tor.outer_radius = 1.28
	tor.rings = 48
	tor.ring_segments = 12
	_turntable_ring.mesh = tor
	_turntable_ring.position.y = 0.105
	_turntable_ring.scale.y = 0.35
	_turntable_ring.material_override = amber_rim
	add_child(_turntable_ring)


func _build_tactical_backdrop() -> void:
	# Military crates, airdrop supply box, sandbags, & hangar frame (NO ugly back wall shadow stripes!)
	var steel := _mat(Color(0.18, 0.21, 0.26), 0.60, 0.45)
	var olive := _mat(Color(0.24, 0.30, 0.20), 0.78, 0.10)
	var crate_blue := _mat(Color(0.16, 0.36, 0.62), 0.55, 0.20)
	var crate_red := _mat(Color(0.72, 0.20, 0.18), 0.55, 0.20)
	var gold := _mat(Color(0.95, 0.72, 0.16), 0.40, 0.50)
	var sandbag := _mat(Color(0.58, 0.50, 0.36), 0.90, 0.0)

	# Left military supply crates & sandbag stack
	_add_box(Vector3(-3.6, 0.55, -5.2), Vector3(1.3, 1.1, 1.1), olive).rotation.y = 0.35
	_add_box(Vector3(-4.4, 0.38, -4.1), Vector3(1.1, 0.76, 0.75), sandbag).rotation.y = 0.55
	_add_box(Vector3(-4.1, 1.18, -5.3), Vector3(0.75, 0.65, 0.75), steel).rotation.y = -0.2

	# Right iconic Free Fire AirDrop Supply Crate (Blue-Red-Gold!)
	var drop_pos := Vector3(4.0, 0.0, -5.4)
	_add_box(drop_pos + Vector3(0.0, 0.62, 0.0), Vector3(1.25, 1.24, 1.25), crate_blue).rotation.y = -0.45
	_add_box(drop_pos + Vector3(0.0, 1.28, 0.0), Vector3(1.32, 0.16, 1.32), crate_red).rotation.y = -0.45
	_add_box(drop_pos + Vector3(0.0, 0.62, 0.0), Vector3(1.28, 0.14, 1.28), gold).rotation.y = -0.45

	# Distant hangar frame arches (open sky shows through between pillars!)
	for x_side in [-7.2, 7.2]:
		var col := _add_box(Vector3(x_side, 3.0, -8.5), Vector3(0.65, 6.0, 0.65), steel)
		col.rotation.z = 0.12 if x_side < 0.0 else -0.12
	_add_box(Vector3(0.0, 5.8, -8.5), Vector3(14.0, 0.48, 0.65), steel)

	# Clean radio beacon tower on far right edge
	var beacon_glow := StandardMaterial3D.new()
	beacon_glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	beacon_glow.albedo_color = Color(1.0, 0.42, 0.15)
	_add_box(Vector3(6.2, 2.4, -11.5), Vector3(0.28, 4.8, 0.28), steel)
	_add_box(Vector3(6.2, 4.95, -11.5), Vector3(0.36, 0.28, 0.36), beacon_glow)


func _add_box(pos: Vector3, sz: Vector3, mat: StandardMaterial3D) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	m.mesh = b
	m.position = pos
	m.material_override = mat
	add_child(m)
	return m


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
