class_name VisualFX
extends RefCounted

## Shared presentation layer: sky, atmosphere, colour grade and screen effects.
## Kept renderer-agnostic (Mobile renderer) so it works on phones: no SSAO/SSR/SDFGI.
## Everything is built procedurally at runtime, so there are no extra asset files.

const SKY_SHADER_CODE := """
shader_type sky;

uniform vec3 zenith_color : source_color = vec3(0.07, 0.25, 0.58);
uniform vec3 horizon_color : source_color = vec3(0.96, 0.62, 0.34);
uniform vec3 ground_color : source_color = vec3(0.10, 0.12, 0.12);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.58);
uniform vec3 sun_dir = vec3(0.34, 0.40, 0.85);
uniform float sun_glow = 1.0;
uniform float cloud_amount = 0.35;
uniform float cloud_scale = 1.4;
uniform float star_amount = 0.0;
uniform float exposure = 1.0;

float ff_hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float ff_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = ff_hash(i);
	float b = ff_hash(i + vec2(1.0, 0.0));
	float c = ff_hash(i + vec2(0.0, 1.0));
	float d = ff_hash(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float ff_fbm(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 4; i++) {
		v += amp * ff_noise(p);
		p *= 2.07;
		amp *= 0.5;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float h = dir.y;
	float t = pow(clamp(h, 0.0, 1.0), 0.45);
	vec3 col = mix(horizon_color, zenith_color, t);
	col = mix(ground_color, col, smoothstep(-0.18, 0.0, h));

	vec3 sd = normalize(sun_dir);
	float sun_dot = max(dot(dir, sd), 0.0);
	col += sun_color * pow(sun_dot, 1400.0) * 8.0;
	col += sun_color * pow(sun_dot, 20.0) * 0.22 * sun_glow;
	col += sun_color * pow(sun_dot, 3.0) * 0.055 * sun_glow;

	vec2 cuv = dir.xz / max(0.08, abs(h) + 0.18);
	float clouds = ff_fbm(cuv * cloud_scale + vec2(TIME * 0.006, TIME * 0.004));
	clouds = smoothstep(0.54, 0.88, clouds);
	float horizon_fade = smoothstep(0.02, 0.30, h);
	vec3 cloud_col = mix(vec3(0.46, 0.48, 0.56), vec3(1.0, 0.84, 0.70), pow(sun_dot, 3.0));
	col = mix(col, cloud_col, clouds * horizon_fade * cloud_amount);

	// Sparse twinkling stars for night matches.
	vec2 star_uv = dir.xz / max(0.12, abs(h) + 0.22);
	float star_cell = ff_hash(floor(star_uv * 190.0));
	float stars = smoothstep(0.9982, 1.0, star_cell) * smoothstep(0.04, 0.32, h);
	stars *= 0.72 + 0.28 * sin(TIME * 2.4 + star_cell * 55.0);
	col += vec3(0.82, 0.90, 1.0) * stars * star_amount;

	COLOR = col * exposure;
}
"""

const VIGNETTE_SHADER_CODE := """
shader_type canvas_item;

uniform vec4 tint : source_color = vec4(0.02, 0.03, 0.06, 1.0);
uniform float strength = 0.42;
uniform float inner_radius = 0.38;
uniform float outer_radius = 0.95;
uniform float grain = 0.018;

float vf_hash(vec2 p) {
	return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5453);
}

void fragment() {
	vec2 uv = UV;
	float d = distance(uv, vec2(0.5, 0.5)) * 1.41421356;
	float shade = smoothstep(inner_radius, outer_radius, d) * strength;
	// Subtle animated film grain keeps flat 3D gradients from banding on phones.
	float n = (vf_hash(uv * vec2(1920.0, 1080.0) + fract(TIME) * 61.0) - 0.5) * grain;
	COLOR = vec4(tint.rgb, clamp(shade + max(0.0, n), 0.0, 1.0));
}
"""


## Per-match sky/weather mood. "auto" is resolved by the match before calling this.
static func match_mood(preset: String) -> Dictionary:
	match preset:
		"noon":
			return {
				"zenith": Color(0.10, 0.40, 0.84), "horizon": Color(0.80, 0.88, 0.94),
				"ground": Color(0.20, 0.25, 0.22), "sun_color": Color(1.0, 0.98, 0.92),
				"sun_dir": Vector3(0.30, 0.86, 0.42), "sun_glow": 0.75,
				"clouds": 0.34, "cloud_scale": 2.1, "stars": 0.0, "exposure": 1.00,
				"fog_color": Color(0.78, 0.84, 0.90), "fog_density": 0.0024,
				"ambient": 1.00, "tonemap": 1.06, "glow": 0.34, "saturation": 1.08,
				"sun_light": Color(1.0, 0.97, 0.90), "sun_energy": 2.10,
				"sun_rot": Vector3(-62.0, 24.0, 0.0),
			}
		"storm":
			return {
				"zenith": Color(0.24, 0.28, 0.34), "horizon": Color(0.60, 0.61, 0.61),
				"ground": Color(0.16, 0.17, 0.16), "sun_color": Color(0.90, 0.92, 0.96),
				"sun_dir": Vector3(0.32, 0.52, 0.78), "sun_glow": 0.30,
				"clouds": 0.82, "cloud_scale": 2.6, "stars": 0.0, "exposure": 0.98,
				"fog_color": Color(0.60, 0.63, 0.66), "fog_density": 0.0060,
				"ambient": 0.72, "tonemap": 1.02, "glow": 0.22, "saturation": 0.88,
				"sun_light": Color(0.82, 0.86, 0.94), "sun_energy": 0.95,
				"sun_rot": Vector3(-52.0, 18.0, 0.0),
			}
		"night":
			return {
				"zenith": Color(0.010, 0.020, 0.055), "horizon": Color(0.055, 0.085, 0.160),
				"ground": Color(0.010, 0.014, 0.022), "sun_color": Color(0.52, 0.66, 1.0),
				"sun_dir": Vector3(-0.38, 0.42, 0.82), "sun_glow": 0.42,
				"clouds": 0.14, "cloud_scale": 1.6, "stars": 1.15, "exposure": 1.55,
				"fog_color": Color(0.045, 0.070, 0.130), "fog_density": 0.0044,
				"ambient": 0.52, "tonemap": 1.22, "glow": 0.86, "saturation": 1.04,
				"sun_light": Color(0.55, 0.68, 1.0), "sun_energy": 0.55,
				"sun_rot": Vector3(-48.0, 142.0, 0.0),
			}
		_:
			return {
				"zenith": Color(0.16, 0.42, 0.74), "horizon": Color(0.88, 0.74, 0.58),
				"ground": Color(0.22, 0.24, 0.20), "sun_color": Color(1.0, 0.92, 0.72),
				"sun_dir": Vector3(0.42, 0.55, 0.72), "sun_glow": 0.85,
				"clouds": 0.30, "cloud_scale": 1.9, "stars": 0.0, "exposure": 1.02,
				"fog_color": Color(0.74, 0.68, 0.58), "fog_density": 0.0032,
				"ambient": 0.88, "tonemap": 1.06, "glow": 0.42, "saturation": 1.10,
				"sun_light": Color(1.0, 0.86, 0.70), "sun_energy": 1.85,
				"sun_rot": Vector3(-26.0, 32.0, 0.0),
			}


## Builds a sky whose colours, sun and drifting clouds match the requested mood.
## kind: "lobby" (golden hangar dusk) or "match" (weather preset).
static func make_sky(kind: String, preset: String = "") -> Sky:
	var shader := Shader.new()
	shader.code = SKY_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader

	if kind == "match":
		var mood := match_mood(preset)
		mat.set_shader_parameter("zenith_color", mood["zenith"])
		mat.set_shader_parameter("horizon_color", mood["horizon"])
		mat.set_shader_parameter("ground_color", mood["ground"])
		mat.set_shader_parameter("sun_color", mood["sun_color"])
		mat.set_shader_parameter("sun_dir", mood["sun_dir"])
		mat.set_shader_parameter("sun_glow", mood["sun_glow"])
		mat.set_shader_parameter("cloud_amount", mood["clouds"])
		mat.set_shader_parameter("cloud_scale", mood["cloud_scale"])
		mat.set_shader_parameter("star_amount", mood["stars"])
		mat.set_shader_parameter("exposure", mood["exposure"])
	else:
		mat.set_shader_parameter("zenith_color", Color(0.06, 0.20, 0.52))
		mat.set_shader_parameter("horizon_color", Color(1.0, 0.60, 0.30))
		mat.set_shader_parameter("ground_color", Color(0.12, 0.10, 0.12))
		mat.set_shader_parameter("sun_color", Color(1.0, 0.84, 0.52))
		mat.set_shader_parameter("sun_dir", Vector3(0.36, 0.32, 0.88))
		mat.set_shader_parameter("sun_glow", 1.15)
		mat.set_shader_parameter("cloud_amount", 0.22)
		mat.set_shader_parameter("cloud_scale", 1.3)
		mat.set_shader_parameter("star_amount", 0.0)
		mat.set_shader_parameter("exposure", 1.05)

	var sky := Sky.new()
	sky.sky_material = mat
	sky.radiance_size = Sky.RADIANCE_SIZE_128
	sky.process_mode = Sky.PROCESS_MODE_AUTOMATIC
	return sky


## One call produces the whole atmosphere stack for a scene.
static func build_environment(kind: String, quality: int = 1, preset: String = "") -> Environment:
	var mood: Dictionary = match_mood(preset) if kind == "match" else {}
	var env := Environment.new()
	env.background_mode = Environment.BG_SKY
	env.sky = make_sky(kind, preset)
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_sky_contribution = 0.72
	env.ambient_light_energy = 0.95 if kind == "lobby" else float(mood.get("ambient", 0.88))
	if kind == "match" and preset == "night":
		# A dark sky alone would make the island unplayable; add soft moonlight fill.
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Color(0.19, 0.25, 0.40)
		env.ambient_light_energy = 0.90
	env.reflected_light_source = Environment.REFLECTION_SOURCE_SKY
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.14 if kind == "lobby" else float(mood.get("tonemap", 1.06))
	env.tonemap_white = 6.0

	# Glow / bloom is the biggest free "console" upgrade on the Mobile renderer.
	env.glow_enabled = quality >= 1
	env.glow_intensity = 0.55 if kind == "lobby" else float(mood.get("glow", 0.42))
	env.glow_strength = 1.05
	env.glow_bloom = 0.06
	env.glow_hdr_threshold = 1.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN

	# Aerial haze: lobby is enclosed and hazy, the island map fades to the skyline.
	env.fog_enabled = true
	env.fog_light_color = Color(0.78, 0.62, 0.46) if kind == "lobby" else mood.get("fog_color", Color(0.74, 0.72, 0.66))
	env.fog_light_energy = 0.85
	env.fog_density = 0.007 if kind == "lobby" else float(mood.get("fog_density", 0.0032))
	env.fog_sky_affect = 0.35
	env.fog_aerial_perspective = 0.55 if kind == "lobby" else 0.85

	# Colour grade: slightly warm, punchy but not cartoonish.
	env.adjustment_enabled = true
	env.adjustment_brightness = 1.01
	env.adjustment_contrast = 1.07
	env.adjustment_saturation = 1.16 if kind == "lobby" else float(mood.get("saturation", 1.10))

	return env


## Sun/moon light values that pair with a match weather preset.
static func match_sun_config(preset: String) -> Dictionary:
	var mood := match_mood(preset)
	return {
		"color": mood["sun_light"] as Color,
		"energy": float(mood["sun_energy"]),
		"rotation": mood["sun_rot"] as Vector3,
	}


## Full-screen vignette + faint grain. Cheap enough for mobile (alpha overlay only,
## no screen-texture copy). Added on a low layer so HUD stays crisp above it.
static func attach_vignette(parent: Node, strength: float = 0.42, tint: Color = Color(0.02, 0.03, 0.06)) -> CanvasLayer:
	if parent == null:
		return null
	var layer := CanvasLayer.new()
	layer.name = "FxVignetteLayer"
	layer.layer = 0
	var rect := ColorRect.new()
	rect.name = "Vignette"
	rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.color = Color.WHITE
	var shader := Shader.new()
	shader.code = VIGNETTE_SHADER_CODE
	var mat := ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("strength", strength)
	mat.set_shader_parameter("tint", tint)
	rect.material = mat
	layer.add_child(rect)
	parent.add_child(layer)
	return layer


## Modern phones are 19.5:9 with punch-hole/notch cut-outs. Shrink the UI root to
## the safe rect (converted from physical pixels to canvas units) so HUD buttons
## and the lobby dashboard never sit under a notch or rounded corner.
static func apply_safe_area(root: Control, min_pad: float = 4.0) -> void:
	if root == null or not root.is_inside_tree():
		return
	var vp_size: Vector2 = root.get_viewport_rect().size
	if vp_size.x < 10.0 or vp_size.y < 10.0:
		return
	var win: Vector2i = DisplayServer.window_get_size()
	var safe: Rect2i = DisplayServer.get_display_safe_area()
	if win.x <= 0 or win.y <= 0 or safe.size.x <= 0 or safe.size.y <= 0:
		return
	var kx: float = vp_size.x / float(win.x)
	var ky: float = vp_size.y / float(win.y)
	var l: float = float(safe.position.x) * kx
	var t: float = float(safe.position.y) * ky
	var r: float = float(win.x - (safe.position.x + safe.size.x)) * kx
	var b: float = float(win.y - (safe.position.y + safe.size.y)) * ky
	# Safety cap: never let a bad safe-area reading eat the UI.
	var max_x: float = vp_size.x * 0.075
	var max_y: float = vp_size.y * 0.075
	l = clampf(l, 0.0, max_x)
	r = clampf(r, 0.0, max_x)
	t = clampf(t, 0.0, max_y)
	b = clampf(b, 0.0, max_y)
	root.offset_left = l + min_pad
	root.offset_top = t + min_pad
	root.offset_right = -(r + min_pad)
	root.offset_bottom = -(b + min_pad)


## Soft radial texture used for cheap contact shadows / ground halos.
static func make_radial_texture(size: int = 64, inner: Color = Color(0, 0, 0, 0.55), outer: Color = Color(0, 0, 0, 0.0)) -> ImageTexture:
	var img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var c: float = float(size - 1) * 0.5
	for y in size:
		for x in size:
			var dx: float = (float(x) - c) / c
			var dy: float = (float(y) - c) / c
			var d: float = clampf(sqrt(dx * dx + dy * dy), 0.0, 1.0)
			var a: float = lerpf(inner.a, outer.a, smoothstep(0.35, 1.0, d))
			img.set_pixel(x, y, Color(inner.r, inner.g, inner.b, a))
	return ImageTexture.create_from_image(img)
