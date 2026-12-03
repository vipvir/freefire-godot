class_name GameState
extends RefCounted

const SAVE_PATH := "user://ff_settings.cfg"

static var selected_char: String = "jorina"
static var selected_weapon: String = "jharu"
static var selected_katana: String = "katana_0"
static var selected_bomb: String = "bomb_frag"
static var selected_gloowall: String = "gw_cyber"
static var selected_mode: String = "br_keraniganj"
static var vault_style_idx: int = 0

static var loaded: bool = false
static var settings := {
	"master_vol": 0.85,
	"sfx_vol": 0.90,
	"ui_vol": 0.80,
	"muted": false,
	"quality": 1, # 0=Smooth, 1=Standard, 2=Ultra
	"msaa": 1,    # 0=Off, 1=2x, 2=4x
	"fps_cap": 60,
	"shadows": true,
	"general_sens": 1.0,
	"scope_sens": 0.75,
	"parachute_sens": 1.0,
	"auto_pickup": true,
}

static var hud_layout: Dictionary = {}
static var _sfx_cache: Dictionary = {}


static func default_hud_layout() -> Dictionary:
	return {
		"joy":        {"nx": 0.09, "ny": 0.78, "scale": 1.0, "alpha": 0.85, "label": "JOYSTICK"},
		"fire":       {"nx": 0.91, "ny": 0.78, "scale": 1.0, "alpha": 0.94, "label": "FIRE"},
		"scope":      {"nx": 0.81, "ny": 0.64, "scale": 1.0, "alpha": 0.90, "label": "SCOPE"},
		"jump":       {"nx": 0.81, "ny": 0.83, "scale": 1.0, "alpha": 0.90, "label": "JUMP"},
		"bomb":       {"nx": 0.71, "ny": 0.79, "scale": 1.0, "alpha": 0.92, "label": "BOMB"},
		"shield":     {"nx": 0.71, "ny": 0.62, "scale": 1.0, "alpha": 0.92, "label": "SHIELD"},
		"reload":     {"nx": 0.44, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "RELOAD"},
		"gun_switch": {"nx": 0.52, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "GUN SW"},
		"heal":       {"nx": 0.60, "ny": 0.88, "scale": 1.0, "alpha": 0.90, "label": "MEDKIT"},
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


static func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("loadout", "char", selected_char)
	cfg.set_value("loadout", "weapon", selected_weapon)
	cfg.set_value("loadout", "katana", selected_katana)
	cfg.set_value("loadout", "bomb", selected_bomb)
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
		vp.scaling_3d_scale = 0.72 if q == 0 else (0.85 if q == 1 else 0.96)
		var msaa_lvl: int = int(settings["msaa"])
		if msaa_lvl == 0:
			vp.msaa_3d = Viewport.MSAA_DISABLED
		elif msaa_lvl == 1:
			vp.msaa_3d = Viewport.MSAA_2X
		else:
			vp.msaa_3d = Viewport.MSAA_4X
		# Only apply FXAA when MSAA is disabled so GPU never double-processes full-screen AA
		vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA if (msaa_lvl == 0 and q >= 1) else Viewport.SCREEN_SPACE_AA_DISABLED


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
	p.volume_db = linear_to_db(vol_lin * 0.45)
	p.finished.connect(func() -> void: p.queue_free())
	host.add_child(p)
	p.play()


static func _get_or_make_sfx(kind: String) -> AudioStreamWAV:
	if _sfx_cache.has(kind):
		return _sfx_cache[kind] as AudioStreamWAV
	var rate := 22050
	var dur: float = 0.16 if kind in ["gun", "jharu", "knife", "fist"] else (0.45 if kind == "boom" else (0.28 if kind == "shield" else 0.06))
	var count: int = int(float(rate) * dur)
	var data := PackedByteArray()
	data.resize(count * 2)
	for i in count:
		var t: float = float(i) / float(rate)
		var env: float = exp(-t * (22.0 if kind != "boom" else 7.5))
		var sample: float = 0.0
		if kind == "gun":
			sample = (randf_range(-1.0, 1.0) * 0.75 + sin(TAU * 135.0 * t * exp(-t * 8.0)) * 0.45) * env
		elif kind == "boom":
			sample = (randf_range(-1.0, 1.0) * 0.65 + sin(TAU * 62.0 * t) * 0.55) * env
		elif kind == "jharu" or kind == "knife":
			sample = (randf_range(-1.0, 1.0) * 0.4 + sin(TAU * 360.0 * t * (1.0 - t * 2.0)) * 0.5) * env
		elif kind == "fist":
			sample = sin(TAU * 120.0 * t * exp(-t * 10.0)) * env * 0.8
		elif kind == "shield":
			sample = (sin(TAU * (380.0 + t * 500.0) * t) * 0.5 + sin(TAU * 760.0 * t) * 0.25) * env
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
