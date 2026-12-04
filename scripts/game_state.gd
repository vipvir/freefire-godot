class_name GameState
extends RefCounted

const SAVE_PATH := "user://ff_settings.cfg"

static var selected_char: String = "jorina"
static var selected_weapon: String = "jharu"
static var selected_katana: String = "katana_0"
static var selected_bomb: String = "bomb_frag"
static var selected_gloowall: String = "gw_cyber"
static var selected_outfit: String = "out_default"
static var selected_headgear: String = "head_none"
static var selected_backpack: String = "pack_olive"
static var selected_gun_skin: String = "skin_default"
static var selected_mode: String = "br_keraniganj"
static var vault_style_idx: int = 0

static var loaded: bool = false
static var settings := {
	"master_vol": 0.85,
	"sfx_vol": 0.90,
	"ui_vol": 0.80,
	"muted": false,
	"quality": 0, # 0=Smooth, 1=Standard, 2=Ultra
	"msaa": 0,    # 0=Off, 1=2x, 2=4x
	"fps_cap": 60,
	"shadows": false,
	"perf_rev": 2,
	"general_sens": 1.0,
	"scope_sens": 0.75,
	"parachute_sens": 1.0,
	"auto_pickup": true,
	"weather": "auto", # auto / noon / sunset / storm / night
	"bot_difficulty": 1, # 0=Rookie, 1=Regular, 2=Elite
}

static var hud_layout: Dictionary = {}
static var _sfx_cache: Dictionary = {}
static var _amb_cache: Dictionary = {}


static func default_hud_layout() -> Dictionary:
	return {
		"joy":        {"nx": 0.09, "ny": 0.78, "scale": 1.0, "alpha": 0.85, "label": "JOYSTICK"},
		"fire":       {"nx": 0.91, "ny": 0.77, "scale": 1.0, "alpha": 0.94, "label": "FIRE"},
		"scope":      {"nx": 0.80, "ny": 0.62, "scale": 1.0, "alpha": 0.90, "label": "SCOPE"},
		"jump":       {"nx": 0.80, "ny": 0.75, "scale": 1.0, "alpha": 0.90, "label": "JUMP"},
		"crouch":     {"nx": 0.80, "ny": 0.89, "scale": 1.0, "alpha": 0.90, "label": "CROUCH"},
		"bomb":       {"nx": 0.70, "ny": 0.78, "scale": 1.0, "alpha": 0.92, "label": "BOMB"},
		"shield":     {"nx": 0.70, "ny": 0.62, "scale": 1.0, "alpha": 0.92, "label": "SHIELD"},
		"reload":     {"nx": 0.44, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "RELOAD"},
		"gun_switch": {"nx": 0.52, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "GUN SW"},
		"heal":       {"nx": 0.60, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "MEDKIT"},
		"bag":        {"nx": 0.36, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "BACKPACK"},
	}


static func ensure_loaded() -> void:
	if loaded:
		return
	loaded = true
	hud_layout = default_hud_layout()
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) == OK:
		if cfg.has_section_key("loadout", "char"): selected_char = str(cfg.get_value("loadout", "char"))
		if cfg.has_section_key("loadout", "weapon"): selected_weapon = str(cfg.get_value("loadout", "weapon"))
		if cfg.has_section_key("loadout", "katana"): selected_katana = str(cfg.get_value("loadout", "katana"))
		if cfg.has_section_key("loadout", "bomb"): selected_bomb = str(cfg.get_value("loadout", "bomb"))
		if cfg.has_section_key("loadout", "gloowall"): selected_gloowall = str(cfg.get_value("loadout", "gloowall"))
		if cfg.has_section_key("loadout", "outfit"): selected_outfit = str(cfg.get_value("loadout", "outfit"))
		if cfg.has_section_key("loadout", "headgear"): selected_headgear = str(cfg.get_value("loadout", "headgear"))
		if cfg.has_section_key("loadout", "backpack"): selected_backpack = str(cfg.get_value("loadout", "backpack"))
		if cfg.has_section_key("loadout", "gun_skin"): selected_gun_skin = str(cfg.get_value("loadout", "gun_skin"))
		for k in settings.keys():
			if cfg.has_section_key("settings", k):
				settings[k] = cfg.get_value("settings", k)
		for bid in hud_layout.keys():
			if cfg.has_section_key("hud", bid):
				var saved: Variant = cfg.get_value("hud", bid)
				if saved is Dictionary:
					var dst: Dictionary = hud_layout[bid]
					for sk in ["nx", "ny", "scale", "alpha"]:
						if (saved as Dictionary).has(sk):
							dst[sk] = (saved as Dictionary)[sk]
		# One-time mobile performance migration: older saves defaulted to
		# Standard quality + MSAA + shadows, which is too heavy for mid-range GPUs.
		if int(cfg.get_value("settings", "perf_rev", 0)) < 2:
			settings["quality"] = 0
			settings["msaa"] = 0
			settings["shadows"] = false
			settings["perf_rev"] = 2
			save_settings()


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("loadout", "char", selected_char)
	cfg.set_value("loadout", "weapon", selected_weapon)
	cfg.set_value("loadout", "katana", selected_katana)
	cfg.set_value("loadout", "bomb", selected_bomb)
	cfg.set_value("loadout", "gloowall", selected_gloowall)
	cfg.set_value("loadout", "outfit", selected_outfit)
	cfg.set_value("loadout", "headgear", selected_headgear)
	cfg.set_value("loadout", "backpack", selected_backpack)
	cfg.set_value("loadout", "gun_skin", selected_gun_skin)
	cfg.set_value("loadout", "gloowall", selected_gloowall)
	for k in settings.keys():
		cfg.set_value("settings", k, settings[k])
	for bid in hud_layout.keys():
		cfg.set_value("hud", bid, hud_layout[bid])
	cfg.save(SAVE_PATH)


static func reset_hud_layout() -> void:
	hud_layout = default_hud_layout()
	save_settings()


static func apply_graphics_and_audio(vp: Viewport) -> void:
	ensure_loaded()
	Engine.max_fps = int(settings["fps_cap"])
	var muted: bool = bool(settings["muted"])
	var m_vol: float = float(settings["master_vol"])
	var bus_idx: int = AudioServer.get_bus_index("Master")
	if bus_idx >= 0:
		AudioServer.set_bus_mute(bus_idx, muted or m_vol <= 0.01)
		AudioServer.set_bus_volume_db(bus_idx, linear_to_db(maxf(0.001, m_vol)))

	if vp != null:
		var q: int = int(settings["quality"])
		vp.scaling_3d_scale = 0.62 if q == 0 else (0.78 if q == 1 else 0.90)
		var msaa_lvl: int = int(settings["msaa"])
		if msaa_lvl == 0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		elif msaa_lvl == 1:
			vp.msaa_3d = Viewport.MSAA_2X
		else:
			vp.msaa_3d = Viewport.MSAA_4X
		# Only apply FXAA when MSAA is disabled so GPU never double-processes full-screen AA
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (msaa_lvl == 0 and q >= 2) else Viewport.SCREEN_SPACE_AA_DISABLED
		var tree := vp.get_tree()
		if tree != null:
			for n in tree.get_nodes_in_group("sun_light"):
				var sun := n as DirectionalLight3D
				if sun != null:
					sun.shadow_enabled = bool(settings["shadows"])
					sun.directional_shadow_max_distance = 46.0 if q == 0 else (58.0 if q == 1 else 70.0)


static func play_sfx(host: Node, kind: String) -> void:
	ensure_loaded()
	if bool(settings["muted"]) or host == null or not host.is_inside_tree():
		return
	var vol_lin: float = float(settings["ui_vol"] if kind == "ui" else settings["sfx_vol"])
	if vol_lin <= 0.02:
		return
	var stream: AudioStreamWAV = _get_or_make_sfx(kind)
	if stream == null:
		return
	var p := AudioStreamPlayer.new()
	p.stream = stream
	var base_gain: float = 0.22 if kind in ["step", "swim", "land"] else 0.45
	p.volume_db = linear_to_db(vol_lin * base_gain)
	p.finished.connect(func() -> void: p.queue_free())
	host.add_child(p)
	p.play()


## Background soundscape: soft wind/pad by day, crickets at night, rain/wind in storms.
static func play_ambience(host: Node, kind: String) -> AudioStreamPlayer:
	if host == null or not host.is_inside_tree():
		return null
	var stream: AudioStreamWAV = _get_or_make_ambience(kind)
	if stream == null:
		return null
	var p := AudioStreamPlayer.new()
	p.name = "Ambience"
	p.stream = stream
	p.volume_db = -20.0
	host.add_child(p)
	p.play()
	return p


static func _get_or_make_ambience(kind: String) -> AudioStreamWAV:
	if _amb_cache.has(kind):
		return _amb_cache[kind] as AudioStreamWAV
	var rate := 12000
	var count: int = int(float(rate) * 6.0)
	var fade: int = int(float(rate) * 0.6)
	var total: int = count + fade
	var buf := PackedFloat32Array()
	buf.resize(total)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(kind)
	var lp_a: float = 0.0
	var lp_b: float = 0.0
	for i in total:
		var t: float = float(i) / float(rate)
		var n: float = rng.randf_range(-1.0, 1.0)
		lp_a = lerpf(lp_a, n, 0.035)
		lp_b = lerpf(lp_b, n, 0.160)
		var gust: float = 0.55 + 0.45 * sin(TAU * 0.125 * t + sin(TAU * 0.05 * t))
		var s: float = 0.0
		if kind == "storm":
			s = lp_a * 1.45 * gust + lp_b * 0.55 + n * 0.09
		elif kind == "night":
			s = lp_a * 0.80 * gust + sin(TAU * 110.0 * t) * 0.012 + sin(TAU * 164.8 * t) * 0.008
			var chirp: float = fmod(t, 1.7)
			if chirp < 0.09:
				s += sin(TAU * 4200.0 * t) * (1.0 - chirp / 0.09) * 0.045
		else:
			s = lp_a * 0.72 * gust + lp_b * 0.16 + sin(TAU * 110.0 * t) * 0.010 + sin(TAU * 164.8 * t) * 0.007
		buf[i] = s
	# Crossfade the tail into the head so the 6-second loop is seamless.
	for i in fade:
		var a: float = float(i) / float(fade)
		buf[i] = buf[i] * a + buf[count + i] * (1.0 - a)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var s16: int = clampi(int(buf[i] * 24000.0), -32767, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = count
	_amb_cache[kind] = wav
	return wav


static func _get_or_make_sfx(kind: String) -> AudioStreamWAV:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind] as AudioStreamWAV
	var rate := 22050
	var dur: float = 0.08
	if kind == "boom": dur = 0.48
	elif kind == "sniper": dur = 0.34
	elif kind == "shotgun": dur = 0.24
	elif kind in ["gun", "ar", "pistol", "jharu", "knife", "fist", "reload"]: dur = 0.16
	elif kind == "smg": dur = 0.11
	elif kind == "shield": dur = 0.28
	elif kind == "hit_head": dur = 0.14
	elif kind == "step": dur = 0.12
	elif kind == "swim": dur = 0.26
	elif kind == "land": dur = 0.22
	var count: int = int(float(rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / float(rate)
		var env: float = exp(-t * (22.0 if kind != "boom" else 7.0))
		var sample: float = 0.0
		if kind == "sniper":
			var e_sn: float = exp(-t * 10.5)
			sample = (randf_range(-1.0, 1.0) * exp(-t * 28.0) * 0.85 + sin(TAU * 92.0 * t * exp(-t * 5.0)) * 0.65 + sin(TAU * 420.0 * t) * exp(-t * 32.0) * 0.35) * e_sn
		elif kind == "shotgun":
			var e_sg: float = exp(-t * 15.0)
			sample = (randf_range(-1.0, 1.0) * 0.92 + sin(TAU * 82.0 * t * exp(-t * 7.0)) * 0.72) * e_sg
		elif kind == "smg":
			var e_sm: float = exp(-t * 34.0)
			sample = (randf_range(-1.0, 1.0) * 0.62 + sin(TAU * 220.0 * t * exp(-t * 10.0)) * 0.42) * e_sm
		elif kind == "pistol":
			var e_ps: float = exp(-t * 26.0)
			sample = (randf_range(-1.0, 1.0) * 0.68 + sin(TAU * 260.0 * t * exp(-t * 11.0)) * 0.48) * e_ps
		elif kind == "gun" or kind == "ar":
			sample = (randf_range(-1.0, 1.0) * 0.75 + sin(TAU * 145.0 * t * exp(-t * 8.0)) * 0.50) * env
		elif kind == "hit_head":
			# Crisp unmistakable metallic DING on headshot!
			var e_hd: float = exp(-t * 24.0)
			sample = (sin(TAU * 1480.0 * t) * 0.58 + sin(TAU * 2220.0 * t) * 0.35 + sin(TAU * 980.0 * t) * 0.25) * e_hd
		elif kind == "hit_body":
			var e_hb: float = exp(-t * 44.0)
			sample = (randf_range(-1.0, 1.0) * 0.45 + sin(TAU * 185.0 * t) * 0.60) * e_hb
		elif kind == "reload":
			var click_env: float = exp(-t * 48.0) + exp(-absf(t - 0.085) * 55.0)
			sample = (randf_range(-0.3, 0.3) + sin(TAU * 940.0 * t) * 0.45) * minf(1.0, click_env) * 0.65
		elif kind == "boom":
			sample = (randf_range(-1.0, 1.0) * 0.68 + sin(TAU * 58.0 * t) * 0.58) * env
		elif kind == "jharu" or kind == "knife":
			sample = (randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 360.0 * t * (1.0 - t * 2.0)) * 0.5) * env
		elif kind == "fist":
			sample = sin(TAU * 120.0 * t * exp(-t * 10.0)) * env * 0.8
		elif kind == "shield":
			sample = (sin(TAU * (380.0 + t * 500.0) * t) * 0.5 + sin(TAU * 760.0 * t) * 0.25) * env
		elif kind == "step":
			var e_st: float = exp(-t * 38.0)
			sample = (randf_range(-1.0, 1.0) * 0.50 + sin(TAU * 95.0 * t) * 0.42 + sin(TAU * 170.0 * t) * 0.18) * e_st
		elif kind == "swim":
			var e_sw: float = exp(-t * 14.0)
			sample = (randf_range(-1.0, 1.0) * 0.55 + sin(TAU * 240.0 * t) * 0.30) * e_sw
		elif kind == "land":
			var e_ld: float = exp(-t * 16.0)
			sample = (randf_range(-1.0, 1.0) * 0.35 + sin(TAU * 72.0 * t) * 0.62) * e_ld
		else:
			sample = sin(TAU * 720.0 * t) * env * 0.5
		var s16: int = clampi(int(sample * 24000.0), -32767, 32767)
		data[i * 2] = s16 & 0xFF
		data[i * 2 + 1] = (s16 >> 8) & 0xFF
	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = rate
	wav.data = data
	_sfx_cache[kind] = wav
	return wav
