class_name KeraniganjMap
extends Node3D

const MAP_HALF := 380.0
const WARMUP_CENTER := Vector3(0.0, 0.0, -520.0)
const WARMUP_HALF := 30.0
const WATER_LEVEL := -0.25

const POIS := [
	{"id": "arakul",      "name": "ARAKUL",      "sub": "Hilltop Long Temple",     "pos": Vector2(-210.0, -195.0), "col": Color(1.00, 0.74, 0.28)},
	{"id": "teghoria",    "name": "TEGHORIA",    "sub": "High School",             "pos": Vector2(-20.0, -55.0),   "col": Color(0.45, 0.88, 1.00)},
	{"id": "bashundhara", "name": "BASHUNDHARA", "sub": "Modern City",             "pos": Vector2(205.0, -180.0),  "col": Color(0.36, 0.96, 0.70)},
	{"id": "ainta",       "name": "AINTA",       "sub": "Lake · Sand · Kashful",   "pos": Vector2(185.0, 175.0),   "col": Color(0.98, 0.92, 0.56)},
	{"id": "ekuria",      "name": "EKURIA",      "sub": "Old/New Town · Broken Rd","pos": Vector2(-190.0, 165.0),  "col": Color(0.98, 0.50, 0.32)},
]

# [from_v2, to_v2, width, is_broken]
const ROAD_SEGMENTS := [
	[Vector2(-210.0, -195.0), Vector2(-20.0, -55.0),   11.0, false],
	[Vector2(-20.0, -55.0),   Vector2(205.0, -180.0),  12.0, false],
	[Vector2(205.0, -180.0),  Vector2(185.0, 68.0),    12.0, false],
	[Vector2(-20.0, -55.0),   Vector2(-190.0, 165.0),  11.0, true],
	[Vector2(-190.0, 165.0),  Vector2(55.0, 185.0),    10.5, true],
	[Vector2(-210.0, -195.0), Vector2(-225.0, 130.0),  9.5,  true],
	[Vector2(-20.0, -340.0),  Vector2(-20.0, 310.0),   11.5, false],
	[Vector2(-325.0, -45.0),  Vector2(325.0, -45.0),   11.0, false],
]

const AINTA_LAKE_RECT := Rect2(105.0, 118.0, 152.0, 112.0)

var loot_items: Array[Dictionary] = []
var bonfires: Array[Dictionary] = []
var loot_spawn_points: Array[Vector3] = []
var drop_targets: Array[Vector3] = []
var vehicle_spawns: Array[Dictionary] = []

var player_focus_pos := Vector3.ZERO

var _zone_ring: MeshInstance3D = null
var _zone_wall_mat: StandardMaterial3D = null
var _river_mat: StandardMaterial3D = null
var _cache: Dictionary = {}
var _time: float = 0.0


static func river_center_z(x: float) -> float:
	return 48.0 + sin(x * 0.011) * 28.0


static func _blend_plateau(h: float, p: Vector2, center: Vector2, flat_h: float, inner_r: float, outer_r: float) -> float:
	var d: float = p.distance_to(center)
	if d <= inner_r:
		return flat_h
	if d < outer_r:
		var t: float = clampf((d - inner_r) / maxf(1.0, outer_r - inner_r), 0.0, 1.0)
		var sm: float = t * t * (3.0 - 2.0 * t)
		return lerpf(flat_h, h, sm)
	return h


static func get_terrain_height(x: float, z: float) -> float:
	if z < -445.0:
		return 0.0
	var p := Vector2(x, z)
	# Rolling hillsides + sightline-blocking ridges between POIs!
	var h: float = 2.6 + sin(x * 0.016) * cos(z * 0.015) * 4.8 + sin((x + z) * 0.025) * 2.4
	h += maxf(0.0, sin(x * 0.009 + 1.1) * cos(z * 0.012 - 0.5)) * 7.5
	# Distinct Tactical Hill Ridges breaking cross-map visibility
	h += 16.0 * exp(-p.distance_squared_to(Vector2(-115.0, -135.0)) / 3200.0)
	h += 14.5 * exp(-p.distance_squared_to(Vector2(95.0, -140.0)) / 3000.0)
	h += 17.5 * exp(-p.distance_squared_to(Vector2(-15.0, 225.0)) / 3800.0)
	h += 12.0 * exp(-p.distance_squared_to(Vector2(280.0, -20.0)) / 2800.0)
	h += 13.0 * exp(-p.distance_squared_to(Vector2(-290.0, -10.0)) / 2800.0)

	# Winding Buriganga River Channel across South-Mid Island (deep swim basin)
	var rz: float = river_center_z(x)
	var rd: float = absf(z - rz)
	if rd < 32.0:
		var rf: float = clampf(rd / 32.0, 0.0, 1.0)
		var smr: float = rf * rf * (3.0 - 2.0 * rf)
		h = lerpf(-2.15, h, smr)

	# Ainta Lake Sunken Basin (deep swim lake)
	var lake_c := AINTA_LAKE_RECT.get_center()
	var lnx: float = (x - lake_c.x) / (AINTA_LAKE_RECT.size.x * 0.55)
	var lnz: float = (z - lake_c.y) / (AINTA_LAKE_RECT.size.y * 0.55)
	var lr: float = sqrt(lnx * lnx + lnz * lnz)
	if lr < 1.35:
		var lf: float = clampf((lr - 0.65) / 0.70, 0.0, 1.0)
		var sml: float = lf * lf * (3.0 - 2.0 * lf)
		h = lerpf(-2.05, h, sml)

	# Graded Flat Plateaus at 4 Built POIs (Arakul sits atop an 8.5m hill!)
	h = _blend_plateau(h, p, Vector2(-210.0, -195.0), 8.5, 36.0, 74.0)
	h = _blend_plateau(h, p, Vector2(-20.0, -55.0),   2.4, 40.0, 78.0)
	h = _blend_plateau(h, p, Vector2(205.0, -180.0),  4.2, 58.0, 102.0)
	h = _blend_plateau(h, p, Vector2(-190.0, 165.0),  2.6, 52.0, 92.0)
	return h


func _ready() -> void:
	_build_sky_and_lighting()
	_build_warmup_island()
	_build_keraniganj_terrain()
	_build_river_bridges()
	_build_roads_network()
	_build_arakul_temple()
	_build_teghoria_school()
	_build_bashundhara_city()
	_build_ainta_lakeside_and_kashful()
	_build_ekuria_mixed_broken_town()
	_build_vegetation_and_hills_rocks()
	_build_safe_zone_wall()
	_populate_loot()
	_build_bonfires()
	_register_vehicle_spawns()


func _process(delta: float) -> void:
	_time += delta
	if _river_mat != null:
		_river_mat.uv1_offset.x = fmod(_time * 0.032, 1.0)
		_river_mat.uv1_offset.y = sin(_time * 0.45) * 0.04
	if _zone_wall_mat != null:
		_zone_wall_mat.albedo_color.a = 0.20 + 0.07 * sin(_time * 3.2)
	for item in loot_items:
		if not bool(item.get("active", false)):
			continue
		var lp: Vector3 = item["pos"] as Vector3
		if lp.distance_squared_to(player_focus_pos) > 3025.0:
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
		_zone_ring.global_position = Vector3(center.x, 26.0, center.y)
		_zone_ring.scale = Vector3(maxf(2.0, radius), 1.0, maxf(2.0, radius))


func spawn_cargo_plane() -> Node3D:
	var plane := Node3D.new()
	plane.name = "KeraniganjCargoPlane"
	var prop: Node3D = _load_world_glb("res://assets/models/world/plane.glb", 28.0, false)
	if prop != null:
		plane.add_child(prop)
	var glow_mat := StandardMaterial3D.new()
	glow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow_mat.albedo_color = Color(1.0, 0.65, 0.22)
	for wx in [-13.2, 13.2]:
		var tip := MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.36
		tip.mesh = sp
		tip.position = Vector3(wx, 1.5, 0.4)
		tip.material_override = glow_mat
		plane.add_child(tip)
	add_child(plane)
	return plane


func _build_sky_and_lighting() -> void:
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color(0.11, 0.32, 0.62)
	sky_mat.sky_horizon_color = Color(0.86, 0.58, 0.38)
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
	env.ambient_light_sky_contribution = 0.65
	env.ambient_light_energy = 0.88
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.glow_enabled = true
	env.glow_intensity = 0.30
	env.glow_bloom = 0.08
	env.glow_hdr_threshold = 0.94
	# Realistic BR atmospheric distance haze so distant cross-map compounds fade naturally like PUBG/FreeFire!
	env.fog_enabled = true
	env.fog_light_color = Color(0.76, 0.68, 0.58)
	env.fog_sky_affect = 0.38
	env.fog_density = 0.0044

	var we := WorldEnvironment.new()
	we.environment = env
	add_child(we)

	var probe := ReflectionProbe.new()
	probe.size = Vector3(780.0, 90.0, 920.0)
	probe.position = Vector3(0.0, 26.0, -80.0)
	probe.update_mode = ReflectionProbe.UPDATE_ONCE
	probe.intensity = 0.60
	add_child(probe)

	var sun := DirectionalLight3D.new()
	sun.light_color = Color(1.0, 0.93, 0.82)
	sun.light_energy = 1.94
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

	var rail_mat := _mat(Color(0.86, 0.58, 0.14), 0.72, 0.15)
	var wall_h := 1.8
	_make_static_box(WARMUP_CENTER + Vector3(0.0, wall_h * 0.5, -WARMUP_HALF), Vector3(WARMUP_HALF * 2.0, wall_h, 0.8), rail_mat)
	_make_static_box(WARMUP_CENTER + Vector3(0.0, wall_h * 0.5, WARMUP_HALF), Vector3(WARMUP_HALF * 2.0, wall_h, 0.8), rail_mat)
	_make_static_box(WARMUP_CENTER + Vector3(-WARMUP_HALF, wall_h * 0.5, 0.0), Vector3(0.8, wall_h, WARMUP_HALF * 2.0), rail_mat)
	_make_static_box(WARMUP_CENTER + Vector3(WARMUP_HALF, wall_h * 0.5, 0.0), Vector3(0.8, wall_h, WARMUP_HALF * 2.0), rail_mat)

	_spawn_world_prop("res://assets/models/props/container.glb", WARMUP_CENTER + Vector3(-9.0, 0.0, -7.0), 0.4, 5.2, true)
	_spawn_world_prop("res://assets/models/props/container.glb", WARMUP_CENTER + Vector3(10.0, 0.0, 6.0), -0.5, 5.2, true)
	_spawn_world_prop("res://assets/models/props/airdrop.glb", WARMUP_CENTER + Vector3(0.0, 0.0, -9.0), 0.2, 1.6, true)
	_spawn_world_prop("res://assets/models/props/sandbag.glb", WARMUP_CENTER + Vector3(-6.0, 0.0, 9.0), 0.15, 3.8, true)
	_spawn_world_prop("res://assets/models/props/crate.glb", WARMUP_CENTER + Vector3(7.0, 0.0, -7.5), -0.6, 1.8, true)


func _build_keraniganj_terrain() -> void:
	# Real 3D Undulating Hill + Valley + River Basin Heightmap Mesh + ConcavePolygonShape3D Collider
	var segs := 76
	var span := MAP_HALF * 2.0 + 40.0
	var x0 := -span * 0.5
	var step := span / float(segs)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var heights := []
	heights.resize((segs + 1) * (segs + 1))
	for gz in range(segs + 1):
		for gx in range(segs + 1):
			var wx: float = x0 + float(gx) * step
			var wz: float = x0 + float(gz) * step
			heights[gz * (segs + 1) + gx] = get_terrain_height(wx, wz)

	for gz in range(segs):
		for gx in range(segs):
			var i00: int = gz * (segs + 1) + gx
			var i10: int = i00 + 1
			var i01: int = i00 + (segs + 1)
			var i11: int = i01 + 1

			var p00 := Vector3(x0 + float(gx) * step, heights[i00], x0 + float(gz) * step)
			var p10 := Vector3(x0 + float(gx + 1) * step, heights[i10], x0 + float(gz) * step)
			var p01 := Vector3(x0 + float(gx) * step, heights[i01], x0 + float(gz + 1) * step)
			var p11 := Vector3(x0 + float(gx + 1) * step, heights[i11], x0 + float(gz + 1) * step)

			var uv00 := Vector2(float(gx) * 0.65, float(gz) * 0.65)
			var uv10 := Vector2(float(gx + 1) * 0.65, float(gz) * 0.65)
			var uv01 := Vector2(float(gx) * 0.65, float(gz + 1) * 0.65)
			var uv11 := Vector2(float(gx + 1) * 0.65, float(gz + 1) * 0.65)

			var c00 := _terrain_vertex_color(p00)
			var c10 := _terrain_vertex_color(p10)
			var c01 := _terrain_vertex_color(p01)
			var c11 := _terrain_vertex_color(p11)

			st.set_color(c00); st.set_uv(uv00); st.add_vertex(p00)
			st.set_color(c10); st.set_uv(uv10); st.add_vertex(p10)
			st.set_color(c01); st.set_uv(uv01); st.add_vertex(p01)

			st.set_color(c10); st.set_uv(uv10); st.add_vertex(p10)
			st.set_color(c11); st.set_uv(uv11); st.add_vertex(p11)
			st.set_color(c01); st.set_uv(uv01); st.add_vertex(p01)

	st.generate_normals()
	var terrain_mesh: ArrayMesh = st.commit()

	var g_pair := _make_pbr_tex_pair("ground", 256)
	var ground_mat := StandardMaterial3D.new()
	ground_mat.vertex_color_use_as_albedo = true
	ground_mat.albedo_texture = g_pair["albedo"]
	ground_mat.normal_enabled = true
	ground_mat.normal_texture = g_pair["normal"]
	ground_mat.normal_scale = 0.72
	ground_mat.roughness = 0.90
	ground_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC

	var t_sb := StaticBody3D.new()
	t_sb.name = "KeraniganjTerrain"
	var t_mi := MeshInstance3D.new()
	t_mi.mesh = terrain_mesh
	t_mi.material_override = ground_mat
	t_sb.add_child(t_mi)

	var t_cs := CollisionShape3D.new()
	t_cs.shape = terrain_mesh.create_trimesh_shape()
	t_sb.add_child(t_cs)
	add_child(t_sb)

	# Continuous Water Plane across Buriganga Winding River Channel & Ainta Lake!
	_river_mat = StandardMaterial3D.new()
	_river_mat.albedo_color = Color(0.08, 0.36, 0.54, 0.88)
	_river_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_river_mat.roughness = 0.08
	_river_mat.metallic = 0.48
	_river_mat.normal_enabled = true
	_river_mat.normal_texture = _make_water_normal_tex(256)
	_river_mat.normal_scale = 0.45
	_river_mat.uv1_scale = Vector3(36.0, 36.0, 1.0)
	_river_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_make_visual_box(Vector3(0.0, WATER_LEVEL, 60.0), Vector3(MAP_HALF * 2.1, 0.06, 480.0), _river_mat)

	var b_h := 24.0
	_make_invisible_wall(Vector3(0.0, b_h * 0.5, -MAP_HALF), Vector3(MAP_HALF * 2.0, b_h, 2.5))
	_make_invisible_wall(Vector3(0.0, b_h * 0.5, MAP_HALF), Vector3(MAP_HALF * 2.0, b_h, 2.5))
	_make_invisible_wall(Vector3(-MAP_HALF, b_h * 0.5, 0.0), Vector3(2.5, b_h, MAP_HALF * 2.0))
	_make_invisible_wall(Vector3(MAP_HALF, b_h * 0.5, 0.0), Vector3(2.5, b_h, MAP_HALF * 2.0))


func _terrain_vertex_color(p: Vector3) -> Color:
	var rz: float = river_center_z(p.x)
	var rd: float = absf(p.z - rz)
	if p.y < 0.35 or rd < 22.0 or AINTA_LAKE_RECT.grow(20.0).has_point(Vector2(p.x, p.z)):
		return Color(1.38, 1.18, 0.72)  # Warm golden sandy shore / bank tint
	if p.y > 10.5:
		return Color(0.82, 0.86, 0.74)  # Elevated rocky hillside grass
	return Color(0.95, 1.05, 0.90)      # Lush Keraniganj valley field


func _build_river_bridges() -> void:
	# 5 Road-Aligned Steel & Concrete Arch Bridges across Buriganga River + Ainta Lake Foot/Bike Bridge!
	var deck_mat := _mat(Color(0.30, 0.32, 0.36), 0.75, 0.15)
	var rail_mat := _mat(Color(0.86, 0.58, 0.16), 0.42, 0.58)
	var pillar_mat := _mat(Color(0.42, 0.42, 0.44), 0.85, 0.10)
	var wood_mat := _mat(Color(0.46, 0.30, 0.16), 0.84, 0.04)

	for bx in [-225.0, -125.0, -20.0, 85.0, 168.0]:
		var bz: float = river_center_z(bx)
		var deck_y: float = 2.05
		_make_static_box(Vector3(bx, deck_y, bz), Vector3(13.5, 0.45, 54.0), deck_mat)
		_make_static_box(Vector3(bx - 6.3, deck_y + 0.85, bz), Vector3(0.45, 1.3, 54.0), rail_mat)
		_make_static_box(Vector3(bx + 6.3, deck_y + 0.85, bz), Vector3(0.45, 1.3, 54.0), rail_mat)
		# Overhead steel arch portals & water piers visible from afar
		for pz in [-18.0, 0.0, 18.0]:
			_make_static_box(Vector3(bx - 6.0, deck_y * 0.5 - 1.2, bz + pz), Vector3(1.1, deck_y + 2.4, 1.4), pillar_mat)
			_make_static_box(Vector3(bx + 6.0, deck_y * 0.5 - 1.2, bz + pz), Vector3(1.1, deck_y + 2.4, 1.4), pillar_mat)
			_make_static_box(Vector3(bx - 6.2, deck_y + 2.4, bz + pz), Vector3(0.5, 4.4, 0.6), rail_mat)
			_make_static_box(Vector3(bx + 6.2, deck_y + 2.4, bz + pz), Vector3(0.5, 4.4, 0.6), rail_mat)
			_make_static_box(Vector3(bx, deck_y + 4.5, bz + pz), Vector3(12.8, 0.55, 0.6), rail_mat)

		# Smooth 12m long entry & exit ramps connecting deck cleanly to river banks
		var south_h: float = maxf(-0.1, get_terrain_height(bx, bz + 33.0))
		var north_h: float = maxf(-0.1, get_terrain_height(bx, bz - 33.0))
		var r_s := StaticBody3D.new()
		r_s.position = Vector3(bx, (deck_y + south_h) * 0.5, bz + 30.0)
		r_s.rotation.x = atan2(deck_y - south_h, 12.0)
		var cs_s := CollisionShape3D.new(); var bs_s := BoxShape3D.new(); bs_s.size = Vector3(13.5, 0.45, 13.0); cs_s.shape = bs_s; r_s.add_child(cs_s)
		var mi_s := MeshInstance3D.new(); var bm_s := BoxMesh.new(); bm_s.size = Vector3(13.5, 0.45, 13.0); mi_s.mesh = bm_s; mi_s.material_override = deck_mat; r_s.add_child(mi_s)
		add_child(r_s)

		var r_n := StaticBody3D.new()
		r_n.position = Vector3(bx, (deck_y + north_h) * 0.5, bz - 30.0)
		r_n.rotation.x = -atan2(deck_y - north_h, 12.0)
		var cs_n := CollisionShape3D.new(); var bs_n := BoxShape3D.new(); bs_n.size = Vector3(13.5, 0.45, 13.0); cs_n.shape = bs_n; r_n.add_child(cs_n)
		var mi_n := MeshInstance3D.new(); var bm_n := BoxMesh.new(); bm_n.size = Vector3(13.5, 0.45, 13.0); mi_n.mesh = bm_n; mi_n.material_override = deck_mat; r_n.add_child(mi_n)
		add_child(r_n)

	# Crossable Timber Foot & Bike Bridge spanning Ainta Lake (North-South at x = 180)
	var lb_y: float = 1.15
	_make_static_box(Vector3(180.0, lb_y, 174.0), Vector3(6.8, 0.34, 114.0), wood_mat)
	_make_static_box(Vector3(176.8, lb_y + 0.65, 174.0), Vector3(0.28, 1.0, 114.0), rail_mat)
	_make_static_box(Vector3(183.2, lb_y + 0.65, 174.0), Vector3(0.28, 1.0, 114.0), rail_mat)
	for lz in [-38.0, 0.0, 38.0]:
		_make_static_box(Vector3(177.2, lb_y * 0.5 - 1.0, 174.0 + lz), Vector3(0.7, lb_y + 2.2, 0.7), pillar_mat)
		_make_static_box(Vector3(182.8, lb_y * 0.5 - 1.0, 174.0 + lz), Vector3(0.7, lb_y + 2.2, 0.7), pillar_mat)
	var ls_h: float = maxf(0.1, get_terrain_height(180.0, 236.0))
	var ln_h: float = maxf(0.1, get_terrain_height(180.0, 112.0))
	var lr_s := StaticBody3D.new(); lr_s.position = Vector3(180.0, (lb_y + ls_h) * 0.5, 233.5); lr_s.rotation.x = atan2(lb_y - ls_h, 8.0)
	var lcs := CollisionShape3D.new(); var lbs := BoxShape3D.new(); lbs.size = Vector3(6.8, 0.34, 9.0); lcs.shape = lbs; lr_s.add_child(lcs)
	var lms := MeshInstance3D.new(); var lbm := BoxMesh.new(); lbm.size = Vector3(6.8, 0.34, 9.0); lms.mesh = lbm; lms.material_override = wood_mat; lr_s.add_child(lms); add_child(lr_s)
	var lr_n := StaticBody3D.new(); lr_n.position = Vector3(180.0, (lb_y + ln_h) * 0.5, 114.5); lr_n.rotation.x = -atan2(lb_y - ln_h, 8.0)
	var lcn := CollisionShape3D.new(); var lbn := BoxShape3D.new(); lbn.size = Vector3(6.8, 0.34, 9.0); lcn.shape = lbn; lr_n.add_child(lcn)
	var lmn := MeshInstance3D.new(); var lbnm := BoxMesh.new(); lbnm.size = Vector3(6.8, 0.34, 9.0); lmn.mesh = lbnm; lmn.material_override = wood_mat; lr_n.add_child(lmn); add_child(lr_n)


func _build_roads_network() -> void:
	var clean_road_mat := _mat(Color(0.22, 0.24, 0.27), 0.78, 0.05)
	var broken_road_mat := _mat(Color(0.34, 0.28, 0.23), 0.94, 0.0)
	var stripe_mat := _mat(Color(0.92, 0.78, 0.26), 0.68, 0.0)

	for seg in ROAD_SEGMENTS:
		var a: Vector2 = seg[0] as Vector2
		var b: Vector2 = seg[1] as Vector2
		var w: float = float(seg[2])
		var is_broken: bool = bool(seg[3])
		var total_len: float = a.distance_to(b)
		var chunks: int = maxi(4, int(ceil(total_len / 18.0)))
		var ang: float = atan2(b.x - a.x, b.y - a.y)
		for ci in chunks:
			var f0: float = float(ci) / float(chunks)
			var f1: float = float(ci + 1) / float(chunks)
			var p0: Vector2 = a.lerp(b, f0)
			var p1: Vector2 = a.lerp(b, f1)
			var mid: Vector2 = (p0 + p1) * 0.5
			# Skip road chunk directly over deep river water (bridges handle crossings!)
			if absf(mid.y - river_center_z(mid.x)) < 27.0:
				continue
			var h0: float = get_terrain_height(p0.x, p0.y)
			var h1: float = get_terrain_height(p1.x, p1.y)
			var h_mid: float = maxf(0.15, (h0 + h1) * 0.5)
			var c_len: float = p0.distance_to(p1) + 0.6
			var slope: float = atan2(h0 - h1, maxf(1.0, p0.distance_to(p1)))

			var rn := Node3D.new()
			rn.position = Vector3(mid.x, h_mid + 0.07, mid.y)
			rn.rotation.y = ang
			rn.rotation.x = slope
			add_child(rn)

			var mi := MeshInstance3D.new()
			var bm := BoxMesh.new(); bm.size = Vector3(w, 0.06, c_len)
			mi.mesh = bm
			mi.material_override = broken_road_mat if is_broken else clean_road_mat
			rn.add_child(mi)

			if not is_broken:
				var sm := MeshInstance3D.new()
				var sb := BoxMesh.new(); sb.size = Vector3(0.28, 0.08, c_len * 0.72)
				sm.mesh = sb; sm.material_override = stripe_mat
				rn.add_child(sm)


func _build_arakul_temple() -> void:
	# POINT 1: ARAKUL - Hilltop Old Long Temple (-210, 8.5, -195)
	var gy: float = get_terrain_height(-210.0, -195.0)
	var center := Vector3(-210.0, gy, -195.0)
	var stone_mat := _mat(Color(0.56, 0.48, 0.40), 0.88, 0.05)
	var brick_mat := _mat(Color(0.62, 0.28, 0.20), 0.86, 0.04)

	# Courtyard Stone Plinth + Real Sketchfab Temple GLB
	_make_static_box(center + Vector3(0.0, 0.16, 0.0), Vector3(46.0, 0.32, 36.0), stone_mat)
	_spawn_world_prop("res://assets/models/world/temple.glb", center + Vector3(11.0, 0.32, -6.0), 0.0, 15.0, true)

	# Old Long Navigable Pillared Temple Hall (30m wide walk-through colonnade!)
	var hall_c := center + Vector3(-5.0, 0.32, -5.0)
	_make_static_box(hall_c + Vector3(0.0, 4.2, 0.0), Vector3(26.0, 0.55, 10.5), brick_mat)
	for px in [-11.0, -5.5, 0.0, 5.5, 11.0]:
		_make_static_box(hall_c + Vector3(px, 2.1, 4.4), Vector3(0.9, 4.2, 0.9), stone_mat)
		_make_static_box(hall_c + Vector3(px, 2.1, -4.4), Vector3(0.9, 4.2, 0.9), stone_mat)
	_make_static_box(center + Vector3(-5.0, 2.4, 15.5), Vector3(1.5, 4.8, 1.5), brick_mat)
	_make_static_box(center + Vector3(5.0, 2.4, 15.5), Vector3(1.5, 4.8, 1.5), brick_mat)
	_make_static_box(center + Vector3(0.0, 4.8, 15.5), Vector3(12.5, 1.2, 1.8), stone_mat)

	_spawn_world_prop("res://assets/models/props/sandbag.glb", center + Vector3(-11.0, 0.32, 8.5), 0.3, 4.2, true)
	_spawn_world_prop("res://assets/models/props/crate.glb", center + Vector3(8.0, 0.32, 9.0), -0.4, 2.0, true)
	_spawn_tree("res://assets/models/world/leafy_tree.glb", Vector3(-238.0, get_terrain_height(-238.0, -182.0), -182.0), 0.4, 11.0)
	_spawn_tree("res://assets/models/world/leafy_tree.glb", Vector3(-182.0, get_terrain_height(-182.0, -212.0), -212.0), 1.7, 10.5)

	drop_targets.append(center + Vector3(0.0, 0.0, 10.0))
	for off in [Vector3(-10.0, 0.7, -5.0), Vector3(0.0, 0.7, -5.0), Vector3(11.0, 0.7, 4.0), Vector3(-6.0, 0.7, 9.0), Vector3(8.0, 0.7, 8.0), Vector3(0.0, 0.7, 19.0)]:
		loot_spawn_points.append(center + off)


func _build_teghoria_school() -> void:
	# POINT 2: TEGHORIA - High School (-20, 2.4, -55)
	var gy: float = get_terrain_height(-20.0, -55.0)
	var center := Vector3(-20.0, gy, -55.0)
	var cream_mat := _mat(Color(0.90, 0.84, 0.70), 0.78, 0.02)
	var red_brick := _mat(Color(0.68, 0.24, 0.18), 0.85, 0.02)
	var tin_roof := _mat(Color(0.18, 0.36, 0.24), 0.48, 0.42)
	var lawn_mat := _mat(Color(0.18, 0.46, 0.20), 0.90, 0.0)
	var chalk_mat := _mat(Color(0.95, 0.95, 0.92), 0.85, 0.0)

	# Real Sketchfab School Wing + Long Navigable Bangladeshi School Corridor Wing!
	_spawn_world_prop("res://assets/models/world/school.glb", center + Vector3(0.0, 0.0, -18.0), 0.0, 34.0, true)
	var wing := center + Vector3(-21.0, 0.0, 0.0)
	_make_static_box(wing + Vector3(0.0, 2.2, 0.0), Vector3(9.0, 4.4, 22.0), cream_mat)
	_make_static_box(wing + Vector3(0.0, 4.6, 0.0), Vector3(10.0, 0.5, 23.0), tin_roof)
	for vz in [-8.0, -2.5, 3.0, 8.5]:
		_make_static_box(wing + Vector3(5.2, 2.0, vz), Vector3(0.7, 4.0, 0.7), red_brick)

	# School Assembly Football Playground + Goalposts + Flagpole
	var field_c := center + Vector3(6.0, 0.03, 9.0)
	_make_visual_box(field_c, Vector3(32.0, 0.04, 22.0), lawn_mat)
	_make_visual_box(field_c + Vector3(0.0, 0.03, 0.0), Vector3(0.22, 0.02, 21.5), chalk_mat)
	for gx in [-14.5, 14.5]:
		_make_static_box(field_c + Vector3(gx, 1.3, -2.5), Vector3(0.25, 2.6, 0.25), chalk_mat)
		_make_static_box(field_c + Vector3(gx, 1.3, 2.5), Vector3(0.25, 2.6, 0.25), chalk_mat)
		_make_static_box(field_c + Vector3(gx, 2.6, 0.0), Vector3(0.25, 0.25, 5.2), chalk_mat)
	_make_static_box(center + Vector3(-4.0, 3.2, -3.5), Vector3(0.18, 6.4, 0.18), chalk_mat)

	_make_static_box(center + Vector3(-14.0, 1.2, 25.0), Vector3(22.0, 2.4, 0.7), red_brick)
	_make_static_box(center + Vector3(16.0, 1.2, 25.0), Vector3(18.0, 2.4, 0.7), red_brick)
	_spawn_world_prop("res://assets/models/props/sandbag.glb", center + Vector3(11.0, 0.0, -3.0), 0.2, 4.2, true)
	_spawn_world_prop("res://assets/models/props/airdrop.glb", center + Vector3(22.0, 0.0, 14.0), 0.5, 1.8, true)

	drop_targets.append(center + Vector3(4.0, 0.0, 4.0))
	for off in [Vector3(-12.0, 0.4, -8.0), Vector3(0.0, 0.4, -8.0), Vector3(12.0, 0.4, -8.0), Vector3(-13.0, 0.4, 3.0), Vector3(8.0, 0.4, 12.0), Vector3(21.0, 0.4, -4.0)]:
		loot_spawn_points.append(center + off)


func _build_bashundhara_city() -> void:
	# POINT 3: BASHUNDHARA - Modern City (205, 4.2, -180)
	var gy: float = get_terrain_height(205.0, -180.0)
	var center := Vector3(205.0, gy, -180.0)
	var plaza_mat := _mat(Color(0.24, 0.26, 0.30), 0.72, 0.12)
	_make_visual_box(center + Vector3(0.0, 0.02, 0.0), Vector3(112.0, 0.04, 112.0), plaza_mat)

	# Real Sketchfab Apartment Towers + Town Buildings!
	_spawn_world_prop("res://assets/models/world/house_modern.glb", center + Vector3(-34.0, 0.0, -32.0), 0.0, 22.0, true)
	_spawn_world_prop("res://assets/models/world/house_modern.glb", center + Vector3(34.0, 0.0, -30.0), PI, 22.0, true)
	_spawn_world_prop("res://assets/models/world/town_bldg.glb",    center + Vector3(-30.0, 0.0, 26.0), 0.0, 16.0, true)
	_spawn_world_prop("res://assets/models/world/town_corner.glb",  center + Vector3(30.0, 0.0, 28.0), -PI * 0.5, 15.0, true)
	_spawn_world_prop("res://assets/models/world/house_modern.glb", center + Vector3(0.0, 0.0, 38.0), PI * 0.5, 22.0, true)

	_spawn_world_prop("res://assets/models/props/container.glb", center + Vector3(4.0, 0.0, 16.0), 0.0, 6.2, true)
	_spawn_world_prop("res://assets/models/props/airdrop.glb", center + Vector3(0.0, 0.0, 0.0), 0.4, 2.0, true)

	drop_targets.append(center)
	for off in [Vector3(-18.0, 0.4, -12.0), Vector3(18.0, 0.4, -14.0), Vector3(-20.0, 0.4, 16.0), Vector3(20.0, 0.4, 18.0), Vector3(0.0, 0.4, 3.0), Vector3(32.0, 0.4, 0.0), Vector3(-32.0, 0.4, 2.0)]:
		loot_spawn_points.append(center + off)


func _build_ainta_lakeside_and_kashful() -> void:
	# POINT 4: AINTA - Lake Side, Sand & Open Fields with Tall White Kashful Grass (185, y, 175)
	var wood_mat := _mat(Color(0.46, 0.30, 0.16), 0.85, 0.02)
	var pier_y: float = maxf(WATER_LEVEL + 0.5, get_terrain_height(92.0, 165.0))
	_make_static_box(Vector3(106.0, pier_y, 165.0), Vector3(28.0, 0.24, 4.2), wood_mat)

	_build_kashful_field()
	drop_targets.append(Vector3(88.0, get_terrain_height(88.0, 165.0), 165.0))
	for pt in [Vector3(92.0, 0.0, 165.0), Vector3(104.0, 0.0, 212.0), Vector3(198.0, 0.0, 104.0), Vector3(145.0, 0.0, 245.0), Vector3(242.0, 0.0, 238.0)]:
		loot_spawn_points.append(Vector3(pt.x, maxf(WATER_LEVEL + 0.35, get_terrain_height(pt.x, pt.z)) + 0.35, pt.z))


func _build_kashful_field() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 987654
	var stem_mesh := CylinderMesh.new()
	stem_mesh.top_radius = 0.03; stem_mesh.bottom_radius = 0.06; stem_mesh.height = 1.85; stem_mesh.radial_segments = 5
	var plume_mesh := CylinderMesh.new()
	plume_mesh.top_radius = 0.02; plume_mesh.bottom_radius = 0.24; plume_mesh.height = 0.96; plume_mesh.radial_segments = 6

	var stem_mat := _mat(Color(0.32, 0.56, 0.24), 0.88, 0.0)
	var plume_mat := _mat(Color(0.96, 0.95, 0.92), 0.82, 0.0)

	var count := 420
	var mm_stems := MultiMesh.new(); mm_stems.transform_format = MultiMesh.TRANSFORM_3D; mm_stems.mesh = stem_mesh; mm_stems.instance_count = count
	var mm_plumes := MultiMesh.new(); mm_plumes.transform_format = MultiMesh.TRANSFORM_3D; mm_plumes.mesh = plume_mesh; mm_plumes.instance_count = count

	var placed := 0
	var tries := 0
	while placed < count and tries < 1400:
		tries += 1
		var kx: float = rng.randf_range(30.0, 350.0)
		var kz: float = rng.randf_range(65.0, 350.0)
		if AINTA_LAKE_RECT.grow(2.0).has_point(Vector2(kx, kz)):
			continue
		var ky: float = get_terrain_height(kx, kz)
		if ky < WATER_LEVEL + 0.35:
			continue
		var sc: float = rng.randf_range(0.90, 1.50)
		var tilt := Basis(Vector3.RIGHT, rng.randf_range(-0.14, 0.14)) * Basis(Vector3.FORWARD, rng.randf_range(-0.14, 0.14))
		var b_stem := tilt.scaled(Vector3(sc, sc, sc))
		mm_stems.set_instance_transform(placed, Transform3D(b_stem, Vector3(kx, ky + 0.92 * sc, kz)))
		mm_plumes.set_instance_transform(placed, Transform3D(b_stem, Vector3(kx, ky + 1.98 * sc, kz)))
		placed += 1
	mm_stems.visible_instance_count = placed
	mm_plumes.visible_instance_count = placed

	var mmi_s := MultiMeshInstance3D.new(); mmi_s.multimesh = mm_stems; mmi_s.material_override = stem_mat; add_child(mmi_s)
	var mmi_p := MultiMeshInstance3D.new(); mmi_p.multimesh = mm_plumes; mmi_p.material_override = plume_mat; add_child(mmi_p)


func _build_ekuria_mixed_broken_town() -> void:
	# POINT 5: EKURIA - Old + New Mix Town & Broken Outdated Area (-190, 2.6, 165)
	var gy: float = get_terrain_height(-190.0, 165.0)
	var center := Vector3(-190.0, gy, 165.0)
	var old_brick := _mat(Color(0.50, 0.28, 0.22), 0.92, 0.02)
	var new_conc := _mat(Color(0.76, 0.78, 0.80), 0.65, 0.10)
	var broken_slab := _mat(Color(0.28, 0.26, 0.25), 0.94, 0.04)

	_make_visual_box(center + Vector3(0.0, 0.02, 0.0), Vector3(105.0, 0.04, 100.0), broken_slab)

	for hp in [
		[center + Vector3(-28.0, 0.0, -24.0), 0.2],
		[center + Vector3(-34.0, 0.0, 18.0), -0.4],
		[center + Vector3(26.0, 0.0, 28.0), 1.2],
	]:
		_spawn_world_prop("res://assets/models/world/village_hut.glb", hp[0], hp[1], 8.2, true)

	# New residential apartment block right next to old tin shops & outdated roads!
	_spawn_world_prop("res://assets/models/world/house_modern.glb", center + Vector3(28.0, 0.0, -24.0), PI * 0.5, 20.0, true)
	_spawn_world_prop("res://assets/models/world/town_corner.glb", center + Vector3(-6.0, 0.0, 34.0), 0.0, 13.0, true)
	_spawn_world_prop("res://assets/models/world/town_bldg.glb", center + Vector3(-26.0, 0.0, -4.0), PI * 0.5, 14.0, true)

	_make_static_box(center + Vector3(-14.0, 0.9, 4.0), Vector3(6.5, 1.8, 0.8), old_brick)
	_make_static_box(center + Vector3(10.0, 0.8, 8.0), Vector3(0.8, 1.6, 6.0), new_conc)
	_spawn_world_prop("res://assets/models/props/sandbag.glb", center + Vector3(2.0, 0.0, -4.0), 0.5, 4.4, true)
	_spawn_world_prop("res://assets/models/props/container.glb", center + Vector3(-20.0, 0.0, 36.0), -0.35, 6.2, true)
	_spawn_world_prop("res://assets/models/props/crate.glb", center + Vector3(18.0, 0.0, 4.0), 0.7, 2.1, true)

	drop_targets.append(center)
	for off in [Vector3(-14.0, 0.4, -14.0), Vector3(12.0, 0.4, -12.0), Vector3(-18.0, 0.4, 22.0), Vector3(16.0, 0.4, 20.0), Vector3(0.0, 0.4, 2.0), Vector3(-34.0, 0.4, -2.0)]:
		loot_spawn_points.append(center + off)


func _build_vegetation_and_hills_rocks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261204

	# Dense Realistic Forest Groves & Roadside Trees + Hillside Boulders breaking long-range visibility!
	var tree_paths := [
		"res://assets/models/world/palm_tree.glb",
		"res://assets/models/world/leafy_tree.glb",
	]
	var tree_count := 0
	for _attempt in range(700):
		if tree_count >= 175:
			break
		var tx: float = rng.randf_range(-355.0, 355.0)
		var tz: float = rng.randf_range(-355.0, 355.0)
		var ty: float = get_terrain_height(tx, tz)
		if ty < WATER_LEVEL + 0.55 or absf(tz - river_center_z(tx)) < 34.0:
			continue
		if absf(tx + 20.0) < 13.0 or absf(tz + 45.0) < 13.0:
			continue
		var too_close_poi := false
		for poi in POIS:
			if Vector2(tx, tz).distance_to(poi["pos"] as Vector2) < 38.0:
				too_close_poi = true
				break
		if too_close_poi:
			continue
		var t_path: String = tree_paths[tree_count % 2]
		var target_h: float = rng.randf_range(8.5, 13.5)
		_spawn_tree(t_path, Vector3(tx, ty, tz), rng.randf_range(0.0, TAU), target_h)
		tree_count += 1

	# Real Sketchfab Hillside Rock Clusters
	var rock_spots := [
		Vector2(-115.0, -130.0), Vector2(-95.0, -148.0), Vector2(98.0, -135.0),
		Vector2(115.0, -120.0),  Vector2(-15.0, 225.0),  Vector2(280.0, -15.0),
		Vector2(-290.0, -12.0),  Vector2(92.0, 128.0),   Vector2(252.0, 232.0),
	]
	for rs in rock_spots:
		var ry: float = get_terrain_height(rs.x, rs.y)
		_spawn_world_prop("res://assets/models/world/rock_pack.glb", Vector3(rs.x, ry - 0.25, rs.y), rng.randf_range(0.0, TAU), rng.randf_range(7.0, 12.0), true)

	var grass_mesh: Mesh = _extract_first_mesh("res://assets/models/world/grass_tuft.glb")
	if grass_mesh != null:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = grass_mesh
		mm.instance_count = 440
		var g_placed := 0
		for _i in 600:
			if g_placed >= 440:
				break
			var gx: float = rng.randf_range(-355.0, 355.0)
			var gz: float = rng.randf_range(-355.0, 355.0)
			var gy: float = get_terrain_height(gx, gz)
			if gy < WATER_LEVEL + 0.35:
				continue
			var sc: float = rng.randf_range(0.95, 2.0)
			var basis := Basis(Vector3.UP, rng.randf_range(0.0, TAU)).scaled(Vector3.ONE * sc)
			mm.set_instance_transform(g_placed, Transform3D(basis, Vector3(gx, gy, gz)))
			g_placed += 1
		mm.visible_instance_count = g_placed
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
	cyl.height = 56.0
	cyl.radial_segments = 64
	cyl.cap_top = false
	cyl.cap_bottom = false
	_zone_ring.mesh = cyl
	_zone_ring.material_override = _zone_wall_mat
	add_child(_zone_ring)
	update_zone_visual(Vector2.ZERO, 380.0)


func _populate_loot() -> void:
	var pool: Array[String] = []
	for g in ArmoryDB.GUN_POOL_LOOT:
		pool.append(str(g))
	var extras := [
		"ac80", "m24", "kar98k", "sks", "aug", "mac10", "trogon",
		"scope_2x", "scope_4x", "scope_8x",
		"acc_silencer", "acc_muzzle", "acc_grip", "acc_extmag", "acc_stock",
		"ammo_pack", "ammo_pack", "ammo_pack",
		"medkit", "medkit", "steak", "mojo", "tiger", "herb",
		"katana_0", "katana_1", "katana_2", "knife", "jharu",
		"bomb_frag", "bomb_acid", "bomb_flash", "bomb_smoke",
		"shield", "armor", "armor",
	]
	for ex in extras:
		pool.append(ex)

	var road_spots := [
		Vector2(-90.0, -110.0), Vector2(85.0, -115.0),
		Vector2(-95.0, 75.0),   Vector2(65.0, 85.0),
		Vector2(-16.0, -145.0), Vector2(-16.0, 95.0),
		Vector2(-125.0, -40.0), Vector2(115.0, -40.0),
		Vector2(0.0, 160.0),    Vector2(-115.0, 165.0),
		Vector2(280.0, -55.0),  Vector2(-280.0, -45.0),
	]
	for rs in road_spots:
		loot_spawn_points.append(Vector3(rs.x, maxf(WATER_LEVEL + 0.4, get_terrain_height(rs.x, rs.y)) + 0.35, rs.y))

	for i in loot_spawn_points.size():
		var kind: String = pool[i % pool.size()]
		spawn_loot(kind, loot_spawn_points[i], float(i) * 0.65)

	var warmup_pool := ["ac80", "m24", "kar98k", "ak47", "mp40", "m1887", "scope_4x", "acc_extmag", "katana_1", "medkit", "bomb_frag", "shield"]
	for w_i in warmup_pool.size():
		var ang: float = float(w_i) * (TAU / float(warmup_pool.size()))
		var pos: Vector3 = WARMUP_CENTER + Vector3(cos(ang) * 8.4, 0.35, sin(ang) * 8.4)
		spawn_loot(warmup_pool[w_i], pos, float(w_i))


func _register_vehicle_spawns() -> void:
	var pts := [
		["car",   Vector2(-12.0, -32.0),  0.0],
		["bike",  Vector2(-28.0, -72.0),  0.8],
		["cng",   Vector2(-156.0, 142.0), 1.1],
		["truck", Vector2(-212.0, 128.0),-0.3],
		["van",   Vector2(172.0, -145.0), 2.4],
		["car",   Vector2(235.0, -162.0),-1.5],
		["bike",  Vector2(-175.0, -172.0),0.4],
		["cng",   Vector2(-242.0, -185.0),1.8],
		["van",   Vector2(88.0, 148.0),   0.2],
		["bike",  Vector2(115.0, 96.0),   2.6],
		["truck", Vector2(-24.0, 130.0),  0.0],
		["cng",   Vector2(-12.0, -185.0), 3.1],
		["car",   Vector2(110.0, -48.0),  1.57],
		["van",   Vector2(-120.0, -48.0),-1.57],
		["truck", Vector2(55.0, 192.0),  -1.2],
		["car",   Vector2(-132.0, 18.0),  0.0],
		["bike",  Vector2(168.0, 12.0),   0.0],
	]
	vehicle_spawns.clear()
	for it in pts:
		var p2: Vector2 = it[1] as Vector2
		var vy: float = maxf(WATER_LEVEL + 0.5, get_terrain_height(p2.x, p2.y)) + 0.15
		vehicle_spawns.append({"kind": it[0], "pos": Vector3(p2.x, vy, p2.y), "yaw": it[2]})


func _build_bonfires() -> void:
	var spots := [
		WARMUP_CENTER + Vector3(-12.0, 0.0, -6.0),
		Vector3(-208.0, 0.0, -175.0),
		Vector3(-8.0, 0.0, -35.0),
		Vector3(195.0, 0.0, -162.0),
		Vector3(96.0, 0.0, 178.0),
		Vector3(-176.0, 0.0, 178.0),
	]
	for idx in spots.size():
		var bp: Vector3 = spots[idx]
		if bp.z > -440.0:
			bp.y = get_terrain_height(bp.x, bp.z)
		var holder := Node3D.new()
		holder.position = bp
		add_child(holder)

		for r_i in 3:
			var log_m := MeshInstance3D.new()
			var cm := CylinderMesh.new()
			cm.top_radius = 0.11; cm.bottom_radius = 0.13; cm.height = 1.4
			log_m.mesh = cm
			log_m.rotation.z = PI * 0.5
			log_m.rotation.y = float(r_i) * (PI / 3.0)
			log_m.position.y = 0.12
			log_m.material_override = _mat(Color(0.28, 0.16, 0.08), 0.9, 0.0)
			holder.add_child(log_m)

		var flm := MeshInstance3D.new()
		var fm := SphereMesh.new()
		fm.radius = 0.34; fm.height = 0.72
		flm.mesh = fm
		flm.position.y = 0.42
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(1.0, 0.56, 0.12)
		flm.material_override = fmat
		holder.add_child(flm)

		var lbl := Label3D.new()
		lbl.text = "BONFIRE STEAK (100% HP)"
		lbl.position = Vector3(0.0, 1.45, 0.0)
		lbl.font_size = 24
		lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
		lbl.modulate = Color(1.0, 0.78, 0.28)
		lbl.visibility_range_end = 26.0
		holder.add_child(lbl)

		bonfires.append({"pos": bp, "flame": flm, "cd": 0.0, "phase": float(idx) * 1.1})


func spawn_loot(kind: String, pos: Vector3, phase: float = 0.0) -> void:
	var node := Node3D.new()
	node.position = pos
	var col := Color(1.0, 0.82, 0.22)
	if kind == "medkit": col = Color(0.95, 0.28, 0.30)
	elif kind == "ammo_pack": col = Color(0.98, 0.78, 0.18)
	elif kind.begins_with("scope") or kind.begins_with("acc_"):
		col = ArmoryDB.get_attachment(kind).get("col", Color(0.32, 0.88, 1.0)) as Color
	elif kind == "mojo": col = Color(0.95, 0.24, 0.24)
	elif kind == "tiger": col = Color(1.0, 0.76, 0.14)
	elif kind == "herb": col = Color(0.24, 0.96, 0.42)
	elif kind == "steak": col = Color(0.92, 0.48, 0.22)
	elif kind == "armor": col = Color(0.35, 0.75, 1.0)
	elif kind == "jharu": col = Color(0.95, 0.44, 0.22)
	elif kind == "knife" or kind.begins_with("katana"): col = Color(0.78, 0.92, 1.0)
	elif kind.begins_with("bomb"): col = Color(1.0, 0.42, 0.14)
	elif kind == "shield": col = Color(0.18, 0.88, 1.0)

	var ring := MeshInstance3D.new()
	var tor := TorusMesh.new(); tor.inner_radius = 0.36; tor.outer_radius = 0.44
	ring.mesh = tor; ring.scale.y = 0.2; ring.position.y = -0.25
	var rmat := StandardMaterial3D.new(); rmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED; rmat.albedo_color = col
	ring.material_override = rmat; node.add_child(ring)

	if HumanoidPoser.has_gun_model(kind):
		var g_vis: Node3D = HumanoidPoser.build_normalized_gun(kind)
		g_vis.scale = Vector3.ONE * 1.15
		node.add_child(g_vis)
	elif kind == "ammo_pack":
		var bx := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.40, 0.24, 0.28); bx.mesh = bm
		bx.material_override = _mat(Color(0.26, 0.36, 0.18), 0.55, 0.25); node.add_child(bx)
		var band := MeshInstance3D.new(); var b2 := BoxMesh.new(); b2.size = Vector3(0.42, 0.08, 0.30); band.mesh = b2
		band.material_override = _mat(col, 0.35, 0.4); node.add_child(band)
	elif kind == "medkit":
		var mbox := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.38, 0.18, 0.30); mbox.mesh = bm
		mbox.material_override = _mat(Color(0.95, 0.95, 0.95), 0.35, 0.1); node.add_child(mbox)
		var cross := MeshInstance3D.new(); var cm := BoxMesh.new(); cm.size = Vector3(0.22, 0.20, 0.10); cross.mesh = cm
		cross.material_override = _mat(col, 0.3, 0.1); node.add_child(cross)
	elif kind.begins_with("scope") or kind.begins_with("acc_"):
		var att_m := MeshInstance3D.new()
		var cyl := CylinderMesh.new(); cyl.top_radius = 0.12; cyl.bottom_radius = 0.12; cyl.height = 0.34
		att_m.mesh = cyl; att_m.rotation.z = PI * 0.5
		att_m.material_override = _mat(col, 0.25, 0.65); node.add_child(att_m)
	elif kind.begins_with("bomb"):
		var b_spec: Dictionary = ArmoryDB.get_bomb_spec(kind)
		var orb := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.19; sm.height = 0.36; orb.mesh = sm
		orb.material_override = _mat(b_spec["col"] as Color, 0.35, 0.25); node.add_child(orb)
	elif kind == "mojo" or kind == "tiger":
		var bot := MeshInstance3D.new(); var cm := CylinderMesh.new(); cm.top_radius = 0.08 if kind == "mojo" else 0.11; cm.bottom_radius = 0.11; cm.height = 0.38 if kind == "mojo" else 0.28
		bot.mesh = cm; bot.material_override = _mat(col, 0.25, 0.25); node.add_child(bot)
	elif kind == "herb":
		var bowl := MeshInstance3D.new(); var sm := SphereMesh.new(); sm.radius = 0.20; sm.height = 0.22; bowl.mesh = sm
		bowl.material_override = _mat(Color(0.16, 0.78, 0.28), 0.55, 0.05); node.add_child(bowl)
	elif kind == "steak":
		var slab := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.38, 0.12, 0.26); slab.mesh = bm
		slab.material_override = _mat(Color(0.62, 0.24, 0.14), 0.55, 0.1); node.add_child(slab)
	elif kind == "shield":
		var wall := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.42, 0.34, 0.10); wall.mesh = bm
		var smat := _mat(Color(0.22, 0.86, 1.0), 0.2, 0.15); smat.emission_enabled = true; smat.emission = Color(0.12, 0.68, 0.95); smat.emission_energy_multiplier = 0.8
		wall.material_override = smat; node.add_child(wall)
	else:
		var box := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = Vector3(0.42, 0.28, 0.34); box.mesh = bm
		box.material_override = _mat(col, 0.42, 0.2); node.add_child(box)

	add_child(node)
	loot_items.append({"kind": kind, "pos": pos, "node": node, "active": true, "base_y": pos.y, "phase": phase})


func _spawn_tree(path: String, pos: Vector3, yaw: float, target_h: float) -> void:
	# Sample neighboring slope points so flared root claws sit completely buried underground on ALL hills!
	var min_slope_y: float = pos.y
	for off in [Vector2(2.2, 0.0), Vector2(-2.2, 0.0), Vector2(0.0, 2.2), Vector2(0.0, -2.2)]:
		min_slope_y = minf(min_slope_y, get_terrain_height(pos.x + off.x, pos.z + off.y))
	var root_embed: float = target_h * (0.145 if "leafy" in path else 0.125)
	var grounded_pos := Vector3(pos.x, min_slope_y - root_embed, pos.z)
	var holder := _spawn_world_glb_holder(path, grounded_pos, yaw, target_h)
	if holder == null:
		return
	var sb := StaticBody3D.new()
	var cs := CollisionShape3D.new()
	var cyl := CylinderShape3D.new(); cyl.radius = 0.40; cyl.height = 3.8
	cs.shape = cyl; cs.position = Vector3(0.0, root_embed + 1.9, 0.0)
	sb.add_child(cs); holder.add_child(sb)


func _spawn_world_prop(path: String, pos: Vector3, yaw: float, target_max_dim: float, add_collider: bool) -> void:
	var inst: Node3D = _load_world_glb(path, target_max_dim, false)
	if inst == null:
		return
	var holder := Node3D.new()
	holder.position = pos; holder.rotation.y = yaw
	holder.add_child(inst); add_child(holder)
	if add_collider:
		var res: Dictionary = HumanoidPoser.compute_aabb(inst, Transform3D.IDENTITY)
		if bool(res.get("ok", false)):
			var box: AABB = res["box"] as AABB
			var sb := StaticBody3D.new()
			var cs := CollisionShape3D.new()
			var bshape := BoxShape3D.new()
			bshape.size = Vector3(maxf(0.5, box.size.x * 0.92), maxf(0.5, box.size.y), maxf(0.5, box.size.z * 0.92))
			cs.shape = bshape; cs.position = box.position + box.size * 0.5
			sb.add_child(cs); holder.add_child(sb)


func _spawn_world_glb_holder(path: String, pos: Vector3, yaw: float, target_max_dim: float) -> Node3D:
	var inst: Node3D = _load_world_glb(path, target_max_dim, false)
	if inst == null:
		return null
	var holder := Node3D.new()
	holder.position = pos; holder.rotation.y = yaw
	holder.add_child(inst); add_child(holder)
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
	var sb := StaticBody3D.new(); sb.position = pos
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = sz; cs.shape = b; sb.add_child(cs)
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; mi.mesh = bm; mi.material_override = mat; sb.add_child(mi)
	add_child(sb)


func _make_visual_box(pos: Vector3, sz: Vector3, mat: Material) -> void:
	var mi := MeshInstance3D.new(); var bm := BoxMesh.new(); bm.size = sz; mi.mesh = bm; mi.position = pos; mi.material_override = mat; add_child(mi)


func _make_invisible_wall(pos: Vector3, sz: Vector3) -> void:
	var sb := StaticBody3D.new(); sb.position = pos
	var cs := CollisionShape3D.new(); var b := BoxShape3D.new(); b.size = sz; cs.shape = b; sb.add_child(cs); add_child(sb)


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
	var hmap := PackedFloat32Array(); hmap.resize(sz * sz)
	var d := PackedByteArray(); d.resize(sz * sz * 4)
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
	var nd := PackedByteArray(); nd.resize(sz * sz * 4)
	var strength: float = 2.4
	for y in sz:
		var ym: int = (y - 1 + sz) % sz; var yp: int = (y + 1) % sz
		for x in sz:
			var xm: int = (x - 1 + sz) % sz; var xp: int = (x + 1) % sz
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
	return {"albedo": ImageTexture.create_from_image(alb_img), "normal": ImageTexture.create_from_image(norm_img)}


func _make_water_normal_tex(sz: int = 256) -> ImageTexture:
	var nd := PackedByteArray(); nd.resize(sz * sz * 4)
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
	var m := StandardMaterial3D.new(); m.albedo_color = col; m.roughness = rough; m.metallic = metal; return m
