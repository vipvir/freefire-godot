class_name KeraniganjMap
extends Node3D

const MAP_HALF := 140.0
const WARMUP_CENTER := Vector3(0.0, 0.0, -260.0)
const WARMUP_HALF := 28.0

var loot_items: Array[Dictionary] = []
var bonfires: Array[Dictionary] = []
var loot_spawn_points: Array[Vector3] = []
var drop_targets: Array[Vector3] = []

var _zone_ring: MeshInstance3D = null
var _zone_wall_mat: StandardMaterial3D = null
var _river_mat: StandardMaterial3D = null
var _cache: Dictionary = {}
var _time: float = 0.0


func _ready() -> void:
	_build_sky_and_lighting()
	_build_warmup_island()
	_build_keraniganj_terrain()
	_build_town_bazaar()
	_build_village_keraniganj()
	_build_vegetation_and_grass()
	_build_safe_zone_wall()
	_populate_loot()
	_build_bonfires()


func _process(delta: float) -> void:
	_time += delta
	if _river_mat != null:
		_river_mat.uv1_offset.x = fmod(_time * 0.035, 1.0)
		_river_mat.uv1_offset.y = sin(_time * 0.4) * 0.04
	for item in loot_items:
		if not bool(item.get("active", false)):
			continue
		var vis: Node3D = item.get("node") as Node3D
		if vis != null and is_instance_valid(vis):
			vis.rotation.y += delta * 2.1
			vis.position.y = float(item.get("base_y", 0.35)) + sin(_time * 3.0 + float(item.get("phase", 0.0))) * 0.08
	for bf in bonfires:
		if float(bf.get("cd", 0.0)) > 0.0:
			bf["cd"] = maxf(0.0, float(bf["cd"]) - delta)
		var flm := bf.get("flame") as Node3D
		if flm != null and is_instance_valid(flm):
			var p: float = 1.0 + sin(_time * 8.0 + float(bf["phase"])) * 0.14
			flm.scale = Vector3(1.0, p, 1.0)


func update_zone_visual(center: Vector2, radius: float) -> void:
	if _zone_ring != null:
		_zone_ring.global_position = Vector3(center.x, 18.0, center.y)
		_zone_ring.scale = Vector3(maxf(2.0, radius), 1.0, maxf(2.0, radius))


func spawn_cargo_plane() -> Node3D:
	var plane := Node3D.new()
	plane.name = "KeraniganjCargoPlane"
	var prop: Node3D = _load_world_glb("res://assets/models/world/plane.glb", 26.0, false)
	if prop != null:
		plane.add_child(prop)
	# Warm engine exhaust / wingtip beacon glow
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.65, 0.22)
	for wx in [-12.2, 12.2]:
		var tip := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.32
		tip.mesh = sp
		tip.position = Vector3(wx, 1.5, 0.4)
		tip.material_override = glow_mat
		plane.add_child(tip)
	add_child(plane)
	return plane


func _build_sky_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.30, 0.58)
	sky_mat.sky_horizon_color = Color(0.86, 0.56, 0.34)
	sky_mat.sky_curve = 0.12
	sky_mat.ground_bottom_color = Color(0.10, 0.14, 0.12)
	sky_mat.ground_horizon_color = Color(0.56, 0.44, 0.32)
	sky_mat.sun_angle_max = 16.0
	sky_mat.sun_curve = 0.08

	var sky := Sky.new()
	sky.sky_material = sky_mat

	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.64
	env.ambient_light_energy = 0.88
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.32
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.94
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.63, 0.50)
	env.fog_density = 0.0018

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	# Lightweight Sky ReflectionProbe for crisp metallic gun & water highlights
	var probe := ReflectionProbe.new()
	probe.size = Vector3(320.0, 80.0, 360.0)
	probe.position = Vector3(0.0, 20.0, -40.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.65
	add_child(probe)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.91, 0.78)
	sun.light_energy = 1.82
	sun.shadow_enabled = true
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sun.directional_shadow_split_1 = 0.28
	sun.directional_shadow_max_distance = 68.0
	sun.directional_shadow_blend_splits = false
	sun.shadow_bias = 0.035
	sun.shadow_normal_bias = 1.4
	sun.shadow_blur = 1.6
	sun.rotation_degrees = Vector3(-40.0, 34.0, 0.0)
	add_child(sun)


func _build_warmup_island() -> void:
	# 10-second Pre-Match Island where 50 players run, jump, shoot, and interact!
	var tarmac := _make_pbr_tex_pair("tarmac", 256)
	var deck_mat := StandardMaterial3D.new()
	deck_mat.albedo_texture = tarmac["albedo"]
	deck_mat.normal_enabled = true
	deck_mat.normal_texture = tarmac["normal"]
	deck_mat.normal_scale = 0.55
	deck_mat.roughness = 0.82
	deck_mat.uv1_scale = Vector3(14.0, 14.0, 1.0)
	deck_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	_make_static_box(WARMUP_CENTER + Vector3(0.0, -0.5, 0.0), Vector3(WARMUP_HALF * 2.0 + 8.0, 1.0, WARMUP_HALF * 2.0 + 8.0), deck_mat)

	# Perimeter fence / low concrete barriers so nobody falls off the island
	var rail_mat := _mat(Color(0.86, 0.58, 0.14), 0.72, 0.15)
	var wall_h := 1.8
	_make_static_box(WARMUP_CENTER + Vector3(0.0, wall_h * 0.5, -WARMUP_HALF), Vector3(WARMUP_HALF * 2.0, wall_h, 0.8), rail_mat)
	_make_static_box(WARMUP_CENTER + Vector3(0.0, wall_h * 0.5, WARMUP_HALF), Vector3(WARMUP_HALF * 2.0, wall_h, 0.8), rail_mat)
	_make_static_box(WARMUP_CENTER + Vector3(-WARMUP_HALF, wall_h * 0.5, 0.0), Vector3(0.8, wall_h, WARMUP_HALF * 2.0), rail_mat)
	_make_static_box(WARMUP_CENTER + Vector3(WARMUP_HALF, wall_h * 0.5, 0.0), Vector3(0.8, wall_h, WARMUP_HALF * 2.0), rail_mat)

	# Tactical obstacles & jump platforms on Warmup Island
	_spawn_world_prop("res://assets/models/props/container.glb", WARMUP_CENTER + Vector3(-9.0, 0.0, -7.0), 0.4, 5.2, true)
	_spawn_world_prop("res://assets/models/props/container.glb", WARMUP_CENTER + Vector3(10.0, 0.0, 6.0), -0.5, 5.2, true)
	_spawn_world_prop("res://assets/models/props/airdrop.glb", WARMUP_CENTER + Vector3(0.0, 0.0, -9.0), 0.2, 1.6, true)
	_spawn_world_prop("res://assets/models/props/sandbag.glb", WARMUP_CENTER + Vector3(-6.0, 0.0, 9.0), 0.15, 3.8, true)
	_spawn_world_prop("res://assets/models/props/crate.glb", WARMUP_CENTER + Vector3(7.0, 0.0, -7.5), -0.6, 1.8, true)

	# Jump step-crates for parkour during the 10-second warmup!
	var step_mat := _mat(Color(0.24, 0.30, 0.36), 0.70, 0.25)
	_make_static_box(WARMUP_CENTER + Vector3(3.5, 0.45, 2.0), Vector3(1.8, 0.9, 1.8), step_mat)
	_make_static_box(WARMUP_CENTER + Vector3(5.6, 0.95, 2.0), Vector3(1.8, 1.9, 1.8), step_mat)


func _build_keraniganj_terrain() -> void:
	# Lush Bangladeshi soil/grass ground across 280m x 280m with procedural PBR normal map
	var g_pair := _make_pbr_tex_pair("ground", 256)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.albedo_texture = g_pair["albedo"]
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = g_pair["normal"]
	ground_mat.normal_scale = 0.68
	ground_mat.roughness = 0.90
	ground_mat.uv1_scale = Vector3(32.0, 32.0, 1.0)
	ground_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_make_static_box(Vector3(0.0, -0.5, 0.0), Vector3(MAP_HALF * 2.0 + 16.0, 1.0, MAP_HALF * 2.0 + 16.0), ground_mat)

	# Paved Asphalt & Brick Keraniganj Crossroads (Town West <-> Village East + North <-> River South)
	var asp_pair := _make_pbr_tex_pair("tarmac", 256)
	var road_mat := StandardMaterial3D.new()
	road_mat.albedo_texture = asp_pair["albedo"]
	road_mat.albedo_color = Color(0.68, 0.70, 0.74)
	road_mat.normal_enabled = true
	road_mat.normal_texture = asp_pair["normal"]
	road_mat.normal_scale = 0.45
	road_mat.roughness = 0.76
	road_mat.uv1_scale = Vector3(4.0, 48.0, 1.0)
	road_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var road_h_mat := road_mat.duplicate() as StandardMaterial3D
	road_h_mat.uv1_scale = Vector3(48.0, 4.0, 1.0)

	var curb_mat := _mat(Color(0.56, 0.54, 0.50), 0.86, 0.0)
	var stripe_mat := _mat(Color(0.92, 0.76, 0.24), 0.65, 0.0)
	var edge_line_mat := _mat(Color(0.92, 0.92, 0.90), 0.72, 0.0)

	_make_visual_box(Vector3(0.0, 0.015, 0.0), Vector3(12.0, 0.03, MAP_HALF * 1.85), road_mat)
	_make_visual_box(Vector3(0.0, 0.018, 0.0), Vector3(MAP_HALF * 1.85, 0.03, 12.0), road_h_mat)
	# Crisp roadside concrete curbs
	for sx in [-6.35, 6.35]:
		_make_visual_box(Vector3(sx, 0.04, 0.0), Vector3(0.65, 0.08, MAP_HALF * 1.85), curb_mat)
		_make_visual_box(Vector3(0.0, 0.04, sx), Vector3(MAP_HALF * 1.85, 0.08, 0.65), curb_mat)
		_make_visual_box(Vector3(sx * 0.86, 0.034, 0.0), Vector3(0.16, 0.015, MAP_HALF * 1.82), edge_line_mat)
		_make_visual_box(Vector3(0.0, 0.034, sx * 0.86), Vector3(MAP_HALF * 1.82, 0.015, 0.16), edge_line_mat)
	for k in range(-12, 13):
		if abs(k) > 1:
			_make_visual_box(Vector3(0.0, 0.035, float(k) * 10.0), Vector3(0.32, 0.02, 4.2), stripe_mat)
			_make_visual_box(Vector3(float(k) * 10.0, 0.035, 0.0), Vector3(4.2, 0.02, 0.32), stripe_mat)

	# Buriganga River Sandbank & Shimmering Animated Water Strip on South Edge (z > 116)
	var sand_pair := _make_pbr_tex_pair("ground", 256)
	var sand_mat := StandardMaterial3D.new()
	sand_mat.albedo_texture = sand_pair["albedo"]
	sand_mat.albedo_color = Color(0.95, 0.82, 0.56)
	sand_mat.normal_enabled = true
	sand_mat.normal_texture = sand_pair["normal"]
	sand_mat.normal_scale = 0.50
	sand_mat.roughness = 0.90
	sand_mat.uv1_scale = Vector3(24.0, 4.0, 1.0)
	_make_visual_box(Vector3(0.0, 0.012, 118.0), Vector3(MAP_HALF * 2.0, 0.04, 14.0), sand_mat)

	_river_mat = StandardMaterial3D.new()
	_river_mat.albedo_color = Color(0.08, 0.34, 0.48)
	_river_mat.roughness = 0.09
	_river_mat.metallic = 0.45
	_river_mat.normal_enabled = true
	_river_mat.normal_texture = _make_water_normal_tex(256)
	_river_mat.normal_scale = 0.42
	_river_mat.uv1_scale = Vector3(22.0, 6.0, 1.0)
	_river_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_make_visual_box(Vector3(0.0, -0.05, 134.0), Vector3(MAP_HALF * 2.2, 0.1, 22.0), _river_mat)

	# Invisible boundary guard walls around 280m x 280m Keraniganj perimeter
	var b_h := 6.0
	_make_invisible_wall(Vector3(0.0, b_h * 0.5, -MAP_HALF), Vector3(MAP_HALF * 2.0, b_h, 2.0))
	_make_invisible_wall(Vector3(0.0, b_h * 0.5, 122.0), Vector3(MAP_HALF * 2.0, b_h, 2.0))
	_make_invisible_wall(Vector3(-MAP_HALF, b_h * 0.5, 0.0), Vector3(2.0, b_h, MAP_HALF * 2.0))
	_make_invisible_wall(Vector3(MAP_HALF, b_h * 0.5, 0.0), Vector3(2.0, b_h, MAP_HALF * 2.0))


func _build_town_bazaar() -> void:
	# West & Center-North: Town Buildings, Shipping Yard & Desi CNG Auto-Rickshaws
	var buildings := [
		["res://assets/models/world/town_bldg.glb", Vector3(-36.0, 0.0, -34.0), 0.0, 14.0],
		["res://assets/models/world/town_corner.glb", Vector3(-22.0, 0.0, -18.0), PI * 0.5, 12.0],
		["res://assets/models/world/town_bldg.glb", Vector3(-56.0, 0.0, -18.0), 0.0, 14.0],
		["res://assets/models/world/town_corner.glb", Vector3(-34.0, 0.0, 22.0), -PI * 0.5, 12.0],
		["res://assets/models/world/town_bldg.glb", Vector3(-58.0, 0.0, 32.0), PI, 14.0],
		["res://assets/models/world/town_corner.glb", Vector3(-86.0, 0.0, -45.0), 0.0, 12.5],
		["res://assets/models/world/town_bldg.glb", Vector3(-82.0, 0.0, 16.0), PI * 0.5, 13.5],
		["res://assets/models/world/town_corner.glb", Vector3(24.0, 0.0, -32.0), PI, 12.0],
	]
	for b in buildings:
		_spawn_world_prop(b[0], b[1], b[2], b[3], true)
		drop_targets.append(b[1] + Vector3(8.0, 0.0, 8.0))
		loot_spawn_points.append(b[1] + Vector3(8.0, 0.35, 8.0))

	# Tactical Containers & Crates around Zinzira Bazaar Yard
	var yard_props := [
		["res://assets/models/props/container.glb", Vector3(-20.0, 0.0, -54.0), 0.15, 6.2],
		["res://assets/models/props/container.glb", Vector3(-32.0, 0.0, -64.0), -0.40, 6.2],
		["res://assets/models/props/container.glb", Vector3(-72.0, 0.0, -68.0), 0.85, 6.2],
		["res://assets/models/props/airdrop.glb", Vector3(-16.0, 0.0, -28.0), 0.3, 1.8],
		["res://assets/models/props/crate.glb", Vector3(-28.0, 0.0, 10.0), -0.4, 1.8],
		["res://assets/models/props/sandbag.glb", Vector3(-14.0, 0.0, 14.0), 0.0, 4.2],
		["res://assets/models/props/sandbag.glb", Vector3(14.0, 0.0, -14.0), PI * 0.5, 4.2],
	]
	for yp in yard_props:
		_spawn_world_prop(yp[0], yp[1], yp[2], yp[3], true)
		loot_spawn_points.append(yp[1] + Vector3(2.5, 0.35, 2.5))

	# Parked Bangladeshi CNG Auto-Rickshaws (Tuk-Tuks) along Keraniganj roads!
	var tuktuks := [
		[Vector3(-8.5, 0.0, -22.0), 0.15],
		[Vector3(8.5, 0.0, 26.0), PI - 0.1],
		[Vector3(-38.0, 0.0, 8.5), PI * 0.5 + 0.2],
		[Vector3(44.0, 0.0, -8.5), -PI * 0.5 - 0.1],
	]
	for tk in tuktuks:
		_spawn_world_prop("res://assets/models/world/tuktuk.glb", tk[0], tk[1], 3.1, true)


func _build_village_keraniganj() -> void:
	# East & South: Village Huts & Rural Homesteads (Char Keraniganj)
	var huts := [
		[Vector3(34.0, 0.0, 22.0), 0.2],
		[Vector3(56.0, 0.0, 38.0), -0.5],
		[Vector3(78.0, 0.0, 18.0), 1.4],
		[Vector3(48.0, 0.0, -56.0), 0.8],
		[Vector3(84.0, 0.0, -34.0), -1.1],
		[Vector3(96.0, 0.0, 62.0), 0.3],
		[Vector3(32.0, 0.0, 74.0), 2.1],
		[Vector3(-34.0, 0.0, 78.0), -0.4],
		[Vector3(-78.0, 0.0, 76.0), 0.9],
	]
	for h in huts:
		_spawn_world_prop("res://assets/models/world/village_hut.glb", h[0], h[1], 7.8, true)
		drop_targets.append(h[0] + Vector3(4.5, 0.0, 4.5))
		loot_spawn_points.append(h[0] + Vector3(4.5, 0.35, 4.5))
		loot_spawn_points.append(h[0] + Vector3(-4.0, 0.35, 3.5))

	# Riverbank Crate & Boat-Ghat Loot
	_spawn_world_prop("res://assets/models/props/airdrop.glb", Vector3(6.0, 0.0, 96.0), 0.5, 1.9, true)
	_spawn_world_prop("res://assets/models/props/crate.glb", Vector3(-14.0, 0.0, 102.0), -0.3, 1.9, true)
	loot_spawn_points.append(Vector3(6.0, 0.35, 93.0))
	loot_spawn_points.append(Vector3(-12.0, 0.35, 99.0))


func _build_vegetation_and_grass() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261203

	# Tropical Palm & Leafy Village Trees outside main crossroads
	var tree_paths := [
		"res://assets/models/world/palm_tree.glb",
		"res://assets/models/world/leafy_tree.glb",
	]
	var tree_count := 0
	for _attempt in range(140):
		if tree_count >= 38:
			break
		var tx: float = rng.randf_range(-124.0, 124.0)
		var tz: float = rng.randf_range(-124.0, 108.0)
		# Keep roads clear
		if absf(tx) < 10.5 or absf(tz) < 10.5:
			continue
		var t_path: String = tree_paths[tree_count % 2]
		var target_h: float = rng.randf_range(7.0, 10.5) if (tree_count % 2 == 0) else rng.randf_range(6.5, 9.5)
		_spawn_tree(t_path, Vector3(tx, 0.0, tz), rng.randf_range(0.0, TAU), target_h)
		tree_count += 1

	# Scatter 220 crisp 3D Grass Clumps via ONE MultiMeshInstance3D (ultra-fast GPU batching!)
	var grass_mesh: Mesh = _extract_first_mesh("res://assets/models/world/grass_tuft.glb")
	if grass_mesh != null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grass_mesh
		mm.instance_count = 220
		for i in 220:
			var gx: float = rng.randf_range(-125.0, 125.0)
			var gz: float = rng.randf_range(-125.0, 110.0)
			if absf(gx) < 7.0 or absf(gz) < 7.0:
				gx += 14.0
			var sc: float = rng.randf_range(0.85, 1.75)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
			mm.set_instance_transform(i, Transform3D(basis, Vector3(gx, 0.0, gz)))
		var mmi := MultiMeshInstance3D.new()
		mmi.name = "KeraniganjGrassBatch"
		mmi.multimesh = mm
		add_child(mmi)


func _build_safe_zone_wall() -> void:
	_zone_wall_mat = StandardMaterial3D.new()
	_zone_wall_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_zone_wall_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_zone_wall_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_zone_wall_mat.albedo_color = Color(0.16, 0.56, 1.0, 0.24)

	_zone_ring = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 1.0
	cyl.bottom_radius = 1.0
	cyl.height = 42.0
	cyl.radial_segments = 64
	cyl.cap_top = false
	cyl.cap_bottom = false
	_zone_ring.mesh = cyl
	_zone_ring.material_override = _zone_wall_mat
	add_child(_zone_ring)
	update_zone_visual(Vector2.ZERO, 145.0)


func _populate_loot() -> void:
	var pool: Array[String] = []
	for g in ArmoryDB.GUN_POOL_LOOT:
		pool.append(str(g))
	# Sprinkle Katana styles, Melee, 4 Bombs, Shields, Armor, and Desi Consumables!
	var extras := [
		"katana_0", "katana_1", "katana_2", "knife", "jharu",
		"bomb_frag", "bomb_acid", "bomb_flash", "bomb_smoke",
		"shield", "armor", "mojo", "mojo", "tiger", "tiger", "steak", "herb"
	]
	for ex in extras:
		pool.append(ex)

	for i in loot_spawn_points.size():
		var kind: String = pool[i % pool.size()]
		spawn_loot(kind, loot_spawn_points[i], float(i) * 0.7)

	# Extra ring of diverse loot right around town center & village crossroads so guns + drinks + katanas are easy to grab!
	var ring_extras := ["deagle", "m500", "ak47", "scar", "mp40", "m1887", "awm", "katana_1", "jharu", "mojo", "tiger", "herb", "bomb_acid", "bomb_flash", "shield"]
	for j in ring_extras.size():
		var a: float = float(j) * (TAU / float(ring_extras.size()))
		var r: float = 14.0 + float(j % 3) * 14.0
		spawn_loot(ring_extras[j], Vector3(cos(a) * r, 0.35, sin(a) * r), float(j) * 0.5)

	# Also sprinkle 10 warmup items on Spawn Island!
	var warmup_pool := ["deagle", "ak47", "mp40", "m1887", "katana_0", "knife", "jharu", "bomb_frag", "shield", "herb"]
	for w_i in warmup_pool.size():
		var ang: float = float(w_i) * (TAU / float(warmup_pool.size()))
		var pos: Vector3 = WARMUP_CENTER + Vector3(cos(ang) * 7.8, 0.35, sin(ang) * 7.8)
		spawn_loot(warmup_pool[w_i], pos, float(w_i))


func _build_bonfires() -> void:
	var spots := [
		WARMUP_CENTER + Vector3(-11.0, 0.0, -6.0),
		Vector3(-18.0, 0.0, 14.0),
		Vector3(24.0, 0.0, -18.0),
		Vector3(-56.0, 0.0, -48.0),
		Vector3(58.0, 0.0, 44.0),
		Vector3(-64.0, 0.0, 66.0),
		Vector3(64.0, 0.0, -68.0),
	]
	for idx in spots.size():
		var bp: Vector3 = spots[idx]
		var holder := Node3D.new()
		holder.position = bp
		add_child(holder)

		# Campfire logs base
		for r_i in 3:
			var log_m := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.11; cm.bottom_radius = 0.13; cm.height = 1.4
			log_m.mesh = cm
			log_m.rotation = Vector3(PI * 0.44, float(r_i) * (PI / 3.0), 0.0)
			log_m.position.y = 0.12
			log_m.material_override = _mat(Color(0.24, 0.13, 0.07), 0.9, 0.0)
			holder.add_child(log_m)

		# Glowing bonfire flame cone
		var flame := MeshInstance3D.new()
		var fm := CylinderMesh.new()
		fm.top_radius = 0.05; fm.bottom_radius = 0.34; fm.height = 0.85
		flame.mesh = fm
		flame.position.y = 0.48
		var flmat := StandardMaterial3D.new()
		flmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		flmat.albedo_color = Color(1.0, 0.56, 0.12)
		flame.material_override = flmat
		holder.add_child(flame)

		# Sizzling Beef Steak Grill above flame
		var steak_m := MeshInstance3D.new()
		var sm := BoxMesh.new()
		sm.size = Vector3(0.46, 0.12, 0.32)
		steak_m.mesh = sm
		steak_m.position.y = 0.96
		steak_m.material_override = _mat(Color(0.58, 0.22, 0.12), 0.55, 0.1)
		holder.add_child(steak_m)

		var lbl := Label3D.new()
		lbl.text = "BONFIRE STEAK (100% HP)"
		lbl.position = Vector3(0.0, 1.55, 0.0)
		lbl.font_size = 24
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(1.0, 0.78, 0.32)
		lbl.visibility_range_end = 26.0
		holder.add_child(lbl)

		bonfires.append({"pos": bp, "flame": flame, "cd": 0.0, "phase": float(idx) * 1.1})


func spawn_loot(kind: String, pos: Vector3, phase: float = 0.0) -> void:
	var node := Node3D.new()
	node.position = pos
	var col := Color(1.0, 0.78, 0.20)
	if kind == "herb":
		col = Color(0.20, 0.94, 0.38)
	elif kind == "mojo":
		col = Color(0.95, 0.18, 0.22)
	elif kind == "tiger":
		col = Color(1.0, 0.82, 0.14)
	elif kind == "steak":
		col = Color(0.76, 0.34, 0.16)
	elif kind == "armor":
		col = Color(0.28, 0.74, 1.0)
	elif kind == "jharu":
		col = Color(0.95, 0.44, 0.22)
	elif kind == "knife" or kind.begins_with("katana"):
		col = Color(0.78, 0.92, 1.0)
	elif kind.begins_with("bomb"):
		col = Color(1.0, 0.42, 0.14)
	elif kind == "shield":
		col = Color(0.18, 0.88, 1.0)

	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new()
	tor.inner_radius = 0.36
	tor.outer_radius = 0.44
	ring.mesh = tor
	ring.scale.y = 0.2
	ring.position.y = -0.25
	var rmat := StandardMaterial3D.new()
	rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rmat.albedo_color = col
	ring.material_override = rmat
	node.add_child(ring)

	if HumanoidPoser.has_gun_model(kind):
		var g_vis: Node3D = HumanoidPoser.build_normalized_gun(kind)
		g_vis.scale = Vector3.ONE * 1.15
		node.add_child(g_vis)
	elif kind.begins_with("bomb"):
		var b_spec: Dictionary = ArmoryDB.get_bomb_spec(kind)
		var orb := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.19; sm.height = 0.36
		orb.mesh = sm
		orb.material_override = _mat(b_spec["col"] as Color, 0.35, 0.25)
		node.add_child(orb)
	elif kind == "mojo" or kind == "tiger":
		var bot := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.08 if kind == "mojo" else 0.11
		cm.bottom_radius = 0.11
		cm.height = 0.38 if kind == "mojo" else 0.28
		bot.mesh = cm
		bot.material_override = _mat(col, 0.25, 0.25)
		node.add_child(bot)
	elif kind == "herb":
		var bowl := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.20; sm.height = 0.22
		bowl.mesh = sm
		bowl.material_override = _mat(Color(0.16, 0.78, 0.28), 0.55, 0.05)
		node.add_child(bowl)
	elif kind == "steak":
		var slab := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.38, 0.12, 0.26)
		slab.mesh = bm
		slab.material_override = _mat(Color(0.62, 0.24, 0.14), 0.55, 0.1)
		node.add_child(slab)
	elif kind == "shield":
		var wall := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.34, 0.10)
		wall.mesh = bm
		var smat := _mat(Color(0.22, 0.86, 1.0), 0.2, 0.15)
		smat.emission_enabled = true
		smat.emission = Color(0.12, 0.68, 0.95)
		smat.emission_energy_multiplier = 0.8
		wall.material_override = smat
		node.add_child(wall)
	else:
		var box := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.42, 0.28, 0.34)
		box.mesh = bm
		box.material_override = _mat(col, 0.42, 0.2)
		node.add_child(box)

	add_child(node)
	loot_items.append({"kind": kind, "pos": pos, "node": node, "active": true, "base_y": pos.y, "phase": phase})


func _spawn_tree(path: String, pos: Vector3, yaw: float, target_h: float) -> void:
	var holder := _spawn_world_glb_holder(path, pos, yaw, target_h)
	if holder == null:
		return
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new()
	cyl.radius = 0.38
	cyl.height = 3.5
	cs.shape = cyl
	cs.position = Vector3(0.0, 1.75, 0.0)
	sb.add_child(cs)
	holder.add_child(sb)


func _spawn_world_prop(path: String, pos: Vector3, yaw: float, target_max_dim: float, add_collider: bool) -> void:
	var inst: Node3D = _load_world_glb(path, target_max_dim, false)
	if inst == null:
		return
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	holder.add_child(inst)
	add_child(holder)
	if add_collider:
		var res: Dictionary = HumanoidPoser.compute_aabb(inst, Transform3D.IDENTITY)
		if bool(res.get("ok", false)):
			var box: AABB = res["box"] as AABB
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = Vector3(maxf(0.5, box.size.x * 0.92), maxf(0.5, box.size.y), maxf(0.5, box.size.z * 0.92))
			cs.shape = bshape
			cs.position = box.position + box.size * 0.5
			sb.add_child(cs)
			holder.add_child(sb)


func _spawn_world_glb_holder(path: String, pos: Vector3, yaw: float, target_max_dim: float) -> Node3D:
	var inst: Node3D = _load_world_glb(path, target_max_dim, false)
	if inst == null:
		return null
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation.y = yaw
	holder.add_child(inst)
	add_child(holder)
	return holder


func _load_world_glb(path: String, target_max_dim: float, keep_anims: bool) -> Node3D:
	if not _cache.has(path):
		if not ResourceLoader.exists(path):
			return null
		_cache[path] = load(path)
	var packed: Resource = _cache[path]
	if not (packed is PackedScene):
		return null
	var node: Node = (packed as PackedScene).instantiate()
	if not (node is Node3D):
		node.queue_free()
		return null
	var root := node as Node3D
	if not keep_anims:
		HumanoidPoser.stop_all_animations(root)
	_enhance_world_materials(root)
	var res: Dictionary = HumanoidPoser.compute_aabb(root, Transform3D.IDENTITY)
	if bool(res.get("ok", false)):
		var box: AABB = res["box"] as AABB
		var md: float = maxf(0.05, maxf(box.size.x, maxf(box.size.y, box.size.z)))
		var s: float = target_max_dim / md
		root.scale = Vector3.ONE * s
		root.position = Vector3(-(box.position.x + box.size.x * 0.5) * s, -box.position.y * s, -(box.position.z + box.size.z * 0.5) * s)
	return root


func _extract_first_mesh(path: String) -> Mesh:
	if not ResourceLoader.exists(path):
		return null
	var packed: Resource = load(path)
	if not (packed is PackedScene):
		return null
	var root: Node = (packed as PackedScene).instantiate()
	var found: Mesh = _find_mesh_recursive(root)
	root.queue_free()
	return found


func _find_mesh_recursive(n: Node) -> Mesh:
	if n is MeshInstance3D and (n as MeshInstance3D).mesh != null:
		return (n as MeshInstance3D).mesh
	for c in n.get_children():
		var m: Mesh = _find_mesh_recursive(c)
		if m != null:
			return m
	return null


func _make_static_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = sz
	cs.shape = b
	sb.add_child(cs)
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.material_override = mat
	sb.add_child(mi)
	add_child(sb)


func _make_visual_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = sz
	mi.mesh = bm
	mi.position = pos
	mi.material_override = mat
	add_child(mi)


func _make_invisible_wall(pos: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new()
	sb.position = pos
	var cs := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = sz
	cs.shape = b
	sb.add_child(cs)
	add_child(sb)


func _enhance_world_materials(node: Node) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if mi.mesh != null:
			for si in mi.mesh.get_surface_count():
				var m: Material = mi.get_active_material(si)
				if m == null:
					m = mi.mesh.surface_get_material(si)
				if m is BaseMaterial3D:
					var dup := m.duplicate() as BaseMaterial3D
					dup.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
					mi.set_surface_override_material(si, dup)
	for child in node.get_children():
		_enhance_world_materials(child)


func _make_pbr_tex_pair(kind: String, sz: int = 256) -> Dictionary:
	var hmap := PackedFloat32Array()
	hmap.resize(sz * sz)
	var d := PackedByteArray()
	d.resize(sz * sz * 4)
	for y in sz:
		for x in sz:
			var n: float = float((((x * 73856093) ^ (y * 19349663) ^ (x * y * 83492791)) & 0xFF)) / 255.0
			var n2: float = float((((x >> 2) * 374761393 + (y >> 2) * 668265263) & 0xFF)) / 255.0
			var hv: float
			var i: int = (y * sz + x) * 4
			if kind == "tarmac":
				var seam: float = -0.35 if (x < 4 or y < 4) else 0.0
				hv = n * 0.5 + n2 * 0.5 + seam
				var c: int = clampi(int(58 + n * 20 + n2 * 12) + (-18 if (x < 4 or y < 4) else 0), 22, 128)
				d[i] = c; d[i + 1] = c + 3; d[i + 2] = c + 7; d[i + 3] = 255
			else:
				var patch: float = 0.5 + 0.5 * sin(float(x) * 0.075) * cos(float(y) * 0.075)
				var micro: float = 0.5 + 0.5 * sin(float(x + y) * 0.22)
				hv = patch * 0.45 + n * 0.35 + micro * 0.20
				d[i] = clampi(int(62 + patch * 34 + n * 18), 32, 145)
				d[i + 1] = clampi(int(108 + (1.0 - patch) * 28 + n * 20), 62, 178)
				d[i + 2] = clampi(int(44 + patch * 14 + n * 10), 24, 96)
				d[i + 3] = 255
			hmap[y * sz + x] = hv

	var alb_img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, d)
	alb_img.generate_mipmaps()

	var nd := PackedByteArray()
	nd.resize(sz * sz * 4)
	var strength: float = 2.4
	for y in sz:
		var ym: int = (y - 1 + sz) % sz
		var yp: int = (y + 1) % sz
		for x in sz:
			var xm: int = (x - 1 + sz) % sz
			var xp: int = (x + 1) % sz
			var dx: float = (hmap[y * sz + xp] - hmap[y * sz + xm]) * strength
			var dy: float = (hmap[yp * sz + x] - hmap[ym * sz + x]) * strength
			var nv := Vector3(-dx, -dy, 1.0).normalized()
			var i: int = (y * sz + x) * 4
			nd[i] = clampi(int((nv.x * 0.5 + 0.5) * 255.0), 0, 255)
			nd[i + 1] = clampi(int((nv.y * 0.5 + 0.5) * 255.0), 0, 255)
			nd[i + 2] = clampi(int((nv.z * 0.5 + 0.5) * 255.0), 0, 255)
			nd[i + 3] = 255
	var norm_img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, nd)
	norm_img.generate_mipmaps()
	return {
		"albedo": ImageTexture.create_from_image(alb_img),
		"normal": ImageTexture.create_from_image(norm_img),
	}


func _make_water_normal_tex(sz: int = 256) -> ImageTexture:
	var nd := PackedByteArray()
	nd.resize(sz * sz * 4)
	for y in sz:
		for x in sz:
			var fx: float = float(x) / float(sz) * TAU
			var fy: float = float(y) / float(sz) * TAU
			var dx: float = cos(fx * 4.0 + sin(fy * 3.0)) * 0.35 + cos(fx * 9.0 - fy * 5.0) * 0.18
			var dy: float = sin(fy * 5.0 + cos(fx * 2.0)) * 0.35 + sin(fx * 7.0 + fy * 8.0) * 0.18
			var nv := Vector3(-dx, -dy, 1.0).normalized()
			var i: int = (y * sz + x) * 4
			nd[i] = clampi(int((nv.x * 0.5 + 0.5) * 255.0), 0, 255)
			nd[i + 1] = clampi(int((nv.y * 0.5 + 0.5) * 255.0), 0, 255)
			nd[i + 2] = clampi(int((nv.z * 0.5 + 0.5) * 255.0), 0, 255)
			nd[i + 3] = 255
	var norm_img := Image.create_from_data(sz, sz, false, Image.FORMAT_RGBA8, nd)
	norm_img.generate_mipmaps()
	return ImageTexture.create_from_image(norm_img)


func _mat(col: Color, rough: float, metal: float) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = col
	m.roughness = rough
	m.metallic = metal
	return m
