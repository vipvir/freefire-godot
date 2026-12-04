class_name ArmoryDB
extends RefCounted

const MAX_HP := 200.0

const CATEGORIES := [
	{"id": "PISTOL", "title": "PISTOLS (6)"},
	{"id": "AR", "title": "ASSAULT RIFLES (9)"},
	{"id": "SMG", "title": "SMG (7)"},
	{"id": "SHOTGUN", "title": "SHOTGUNS (5)"},
	{"id": "SNIPER", "title": "SNIPER & DMR (9)"},
	{"id": "KATANA", "title": "KATANA & MELEE (13)"},
	{"id": "BOMB", "title": "BOMBS (4)"},
	{"id": "GLOOWALL", "title": "GLOO WALLS (5)"},
]

const GUN_POOL_LOOT := [
	"deagle", "usp", "g18", "m500", "m1873", "mini_uzi",
	"ak47", "scar", "m4a1", "groza", "famas", "m14", "xm8", "an94", "aug",
	"ump", "mp40", "mp5", "p90", "vector", "bizon", "mac10",
	"m1887", "m1014", "spas12", "mag7", "trogon",
	"awm", "kar98k", "m24", "m82b", "ac80", "sks", "woodpecker", "m249", "m60",
]

const ATTACHMENTS := {
	"scope_2x":     {"name": "2X SCOPE",      "short": "2X",   "slot": "scope",  "fov": 28.0, "sens_mult": 0.85, "col": Color(0.28, 0.82, 1.0)},
	"scope_4x":     {"name": "4X SCOPE",      "short": "4X",   "slot": "scope",  "fov": 19.0, "sens_mult": 0.65, "col": Color(0.95, 0.72, 0.20)},
	"scope_8x":     {"name": "8X SNIPER",     "short": "8X",   "slot": "scope",  "fov": 11.5, "sens_mult": 0.45, "col": Color(1.00, 0.34, 0.24)},
	"acc_silencer": {"name": "SILENCER",      "short": "SIL",  "slot": "muzzle", "spread_mult": 0.86, "silent": true,  "col": Color(0.60, 0.68, 0.78)},
	"acc_muzzle":   {"name": "COMPENSATOR",   "short": "MUZ",  "slot": "muzzle", "recoil_mult": 0.72, "dmg_mult": 1.08, "col": Color(0.92, 0.62, 0.26)},
	"acc_grip":     {"name": "FOREGRIP Lv.3", "short": "GRIP", "slot": "grip",   "spread_mult": 0.78, "recoil_mult": 0.78, "col": Color(0.32, 0.88, 0.56)},
	"acc_extmag":   {"name": "EXT. MAG Lv.3", "short": "MAG+", "slot": "mag",    "mag_mult": 1.45, "col": Color(0.96, 0.84, 0.24)},
	"acc_stock":    {"name": "TACTICAL STOCK","short": "STK+", "slot": "stock",  "recoil_mult": 0.82, "col": Color(0.68, 0.46, 0.96)},
}

const KATANA_STYLES := [
	{"id": "katana_0", "name": "CYBER CYAN KATANA", "blade": Color(0.78, 0.86, 0.94), "edge": Color(0.18, 0.88, 1.00), "hilt": Color(0.08, 0.14, 0.22)},
	{"id": "katana_1", "name": "BLOODMOON ONI",     "blade": Color(0.18, 0.14, 0.16), "edge": Color(0.98, 0.16, 0.22), "hilt": Color(0.32, 0.04, 0.08)},
	{"id": "katana_2", "name": "ROYAL GOLD 24K",    "blade": Color(0.95, 0.82, 0.30), "edge": Color(1.00, 0.92, 0.45), "hilt": Color(0.12, 0.08, 0.04)},
	{"id": "katana_3", "name": "SAKURA BLOSSOM",    "blade": Color(0.92, 0.84, 0.88), "edge": Color(1.00, 0.44, 0.72), "hilt": Color(0.68, 0.20, 0.42)},
	{"id": "katana_4", "name": "BENGAL EMERALD",    "blade": Color(0.22, 0.42, 0.30), "edge": Color(0.18, 0.96, 0.46), "hilt": Color(0.10, 0.24, 0.14)},
	{"id": "katana_5", "name": "INFERNO BLAZE",     "blade": Color(0.24, 0.16, 0.12), "edge": Color(1.00, 0.48, 0.08), "hilt": Color(0.38, 0.12, 0.04)},
	{"id": "katana_6", "name": "FROSTBITE GLACIER", "blade": Color(0.76, 0.94, 1.00), "edge": Color(0.45, 0.92, 1.00), "hilt": Color(0.18, 0.46, 0.68)},
	{"id": "katana_7", "name": "PHANTOM VOID",      "blade": Color(0.18, 0.14, 0.28), "edge": Color(0.76, 0.28, 1.00), "hilt": Color(0.24, 0.08, 0.38)},
	{"id": "katana_8", "name": "TITANIUM SHADOW",   "blade": Color(0.34, 0.36, 0.40), "edge": Color(0.90, 0.24, 0.20), "hilt": Color(0.06, 0.06, 0.08)},
	{"id": "katana_9", "name": "VOLT LIGHTNING",    "blade": Color(0.26, 0.28, 0.36), "edge": Color(1.00, 0.90, 0.14), "hilt": Color(0.14, 0.16, 0.28)},
]

const BOMBS := [
	{"id": "bomb_frag",  "name": "FRAG GRENADE",     "desc": "High-explosive blast up to 145 DMG",      "col": Color(0.26, 0.38, 0.20), "glow": Color(1.0, 0.44, 0.12)},
	{"id": "bomb_acid",  "name": "GLOO-MELTER BOMB", "desc": "65 DMG + melts all Gloo Walls & Armor",   "col": Color(0.16, 0.44, 0.18), "glow": Color(0.32, 1.0, 0.22)},
	{"id": "bomb_flash", "name": "FLASHBANG STUN",   "desc": "38 DMG + stuns nearby enemies for 3.5s",  "col": Color(0.78, 0.80, 0.84), "glow": Color(1.0, 1.0, 0.72)},
	{"id": "bomb_smoke", "name": "SMOKE GRENADE",    "desc": "Deploys dense 10s tactical smoke cover",  "col": Color(0.34, 0.38, 0.42), "glow": Color(0.72, 0.82, 0.90)},
]

const GLOO_WALLS := [
	{"id": "gw_cyber",   "name": "CYBER AZURE WALL",     "wall": Color(0.14, 0.66, 0.96, 0.84), "emit": Color(0.16, 0.78, 1.00), "trim": Color(0.08, 0.16, 0.26)},
	{"id": "gw_crimson", "name": "CRIMSON DRAGON WALL",  "wall": Color(0.84, 0.14, 0.22, 0.88), "emit": Color(1.00, 0.24, 0.16), "trim": Color(0.95, 0.78, 0.22)},
	{"id": "gw_gold",    "name": "ROYAL GOLD SOVEREIGN", "wall": Color(0.92, 0.72, 0.18, 0.90), "emit": Color(1.00, 0.84, 0.30), "trim": Color(0.12, 0.10, 0.08)},
	{"id": "gw_bengal",  "name": "KERANIGANJ EMERALD",   "wall": Color(0.10, 0.68, 0.34, 0.88), "emit": Color(0.20, 0.92, 0.48), "trim": Color(0.90, 0.22, 0.22)},
	{"id": "gw_phantom", "name": "PHANTOM NEON SHIELD",  "wall": Color(0.54, 0.18, 0.92, 0.86), "emit": Color(0.85, 0.30, 1.00), "trim": Color(0.20, 0.90, 1.00)},
]

const CONSUMABLES := {
	"medkit": {"name": "MEDKIT",        "short": "MED",   "heal_pct": 0.40, "dr_secs": 0.0,  "col": Color(0.95, 0.28, 0.30), "desc": "Restores 40% HP (+80 HP)"},
	"steak":  {"name": "BONFIRE STEAK", "short": "STEAK", "heal_pct": 1.00, "dr_secs": 0.0,  "col": Color(0.72, 0.32, 0.16), "desc": "Restores 100% HP (200 HP)"},
	"mojo":   {"name": "MOJO COLA",     "short": "MOJO",  "heal_pct": 0.20, "dr_secs": 0.0,  "col": Color(0.88, 0.18, 0.20), "desc": "Restores 20% HP (+40 HP)"},
	"tiger":  {"name": "TIGER / SPEED", "short": "TIGER", "heal_pct": 0.30, "dr_secs": 0.0,  "col": Color(1.00, 0.78, 0.12), "desc": "Restores 30% HP (+60 HP)"},
	"herb":   {"name": "HERBAL SABZI",  "short": "HERB",  "heal_pct": 1.00, "dr_secs": 60.0, "col": Color(0.22, 0.84, 0.34), "desc": "100% HP + 50% DMG Guard (60s)"},
}

const OUTFITS := [
	{"id": "out_default",  "name": "HERO ORIGINAL",    "desc": "Default Signature Combat Outfit",    "pri": Color(1.00, 1.00, 1.00), "trim": Color(0.95, 0.78, 0.22), "vest": Color(0.16, 0.18, 0.22), "raw": true},
	{"id": "out_crimson",  "name": "CRIMSON GOLD",     "desc": "Booyah Red & Sovereign Gold Trim",   "pri": Color(0.86, 0.16, 0.24), "trim": Color(0.98, 0.80, 0.20), "vest": Color(0.18, 0.08, 0.10), "raw": false},
	{"id": "out_teal",     "name": "ROYAL CYBER TEAL", "desc": "Dhaka Aqua & Platinum Trim",         "pri": Color(0.10, 0.66, 0.72), "trim": Color(0.96, 0.88, 0.44), "vest": Color(0.08, 0.18, 0.24), "raw": false},
	{"id": "out_emerald",  "name": "BENGAL EMERALD",   "desc": "Bengal Green & Scarlet Stripes",     "pri": Color(0.14, 0.60, 0.30), "trim": Color(0.92, 0.22, 0.22), "vest": Color(0.10, 0.22, 0.14), "raw": false},
	{"id": "out_midnight", "name": "MIDNIGHT SPEC-OPS","desc": "Stealth Obsidian & Electric Cyan",   "pri": Color(0.20, 0.22, 0.30), "trim": Color(0.24, 0.84, 1.00), "vest": Color(0.08, 0.09, 0.13), "raw": false},
	{"id": "out_phoenix",  "name": "SOLAR PHOENIX",    "desc": "Blazing Orange & Champion Gold",     "pri": Color(0.96, 0.46, 0.12), "trim": Color(1.00, 0.90, 0.32), "vest": Color(0.24, 0.14, 0.08), "raw": false},
]

const HEADGEAR := [
	{"id": "head_none",   "name": "NO HELMET (HAIR)",  "desc": "Show hero hair / default hood",      "glb": "",                                       "rarity": "SLATE",  "col": Color(0.50, 0.54, 0.60), "acc": Color(0.90, 0.75, 0.25), "raw": true},
	{"id": "head_lv3",    "name": "LV.3 COMBAT HELMET","desc": "High-End Sketchfab Tactical Helmet", "glb": "res://assets/models/props/helmet_tac.glb","rarity": "GOLD",   "col": Color(0.86, 0.88, 0.92), "acc": Color(0.26, 0.84, 1.00), "raw": true},
	{"id": "head_cap",    "name": "BOOYAH RED CAP",    "desc": "3D Tactical Squad Cap",              "glb": "res://assets/models/props/cap.glb",       "rarity": "BLUE",   "col": Color(0.92, 0.18, 0.24), "acc": Color(1.00, 0.82, 0.24), "raw": false},
	{"id": "head_crown",  "name": "ROYAL GOLD HELMET", "desc": "24K Gold Edition Tactical Helmet",   "glb": "res://assets/models/props/helmet_tac.glb","rarity": "GOLD",   "col": Color(1.00, 0.80, 0.22), "acc": Color(1.00, 0.42, 0.20), "raw": false},
	{"id": "head_visor",  "name": "CYBER RECON HELMET","desc": "Neon Obsidian Stealth Helmet",       "glb": "res://assets/models/props/helmet_tac.glb","rarity": "PURPLE", "col": Color(0.20, 0.86, 1.00), "acc": Color(0.70, 0.26, 1.00), "raw": false},
]

const BACKPACKS := [
	{"id": "pack_none",   "name": "NO BACKPACK",       "desc": "Clean silhouette with no pack",      "glb": "",                                         "rarity": "SLATE",  "col": Color(0.32, 0.36, 0.42), "acc": Color(0.55, 0.62, 0.72), "tier": 0, "raw": true},
	{"id": "pack_olive",  "name": "RANGER RUCKSACK",   "desc": "3.4MB Sketchfab PBR Field Rucksack", "glb": "res://assets/models/props/backpack_tac.glb","rarity": "BLUE",  "col": Color(1.00, 1.00, 1.00), "acc": Color(0.82, 0.68, 0.30), "tier": 2, "raw": true},
	{"id": "pack_dragon", "name": "DRAGON FLAME Lv.3", "desc": "10MB Military Assault Pack (Red)",   "glb": "res://assets/models/props/backpack_mil.glb","rarity": "GOLD",  "col": Color(0.92, 0.22, 0.24), "acc": Color(1.00, 0.78, 0.20), "tier": 3, "raw": false},
	{"id": "pack_cyber",  "name": "CYBER AZURE Lv.3",  "desc": "10MB Military Assault Pack (Cyber)", "glb": "res://assets/models/props/backpack_mil.glb","rarity": "PURPLE","col": Color(0.22, 0.84, 1.00), "acc": Color(0.75, 0.30, 1.00), "tier": 3, "raw": false},
	{"id": "pack_gold",   "name": "BOOYAH GOLD Lv.3",  "desc": "10MB Military Assault Pack (Gold)",  "glb": "res://assets/models/props/backpack_mil.glb","rarity": "GOLD",  "col": Color(1.00, 0.82, 0.26), "acc": Color(1.00, 0.96, 0.70), "tier": 3, "raw": false},
]

const GUN_SKINS := [
	{"id": "skin_default",  "name": "FACTORY FINISH", "rarity": "SLATE",  "dmg_b": "",   "rate_b": "",    "rng_b": "",  "col": Color(1.00, 1.00, 1.00), "emit": Color(0.0, 0.0, 0.0),  "energy": 0.0, "metal": 0.0,  "raw": true},
	{"id": "skin_crimson",  "name": "DRAGON AK EVO",  "rarity": "GOLD",   "dmg_b": "++", "rate_b": "+",   "rng_b": "",  "col": Color(0.92, 0.20, 0.24), "emit": Color(1.0, 0.28, 0.12), "energy": 0.55,"metal": 0.35, "raw": false},
	{"id": "skin_gold",     "name": "24K SOVEREIGN",  "rarity": "GOLD",   "dmg_b": "+",  "rate_b": "++",  "rng_b": "+", "col": Color(1.00, 0.82, 0.28), "emit": Color(1.0, 0.78, 0.18), "energy": 0.45,"metal": 0.75, "raw": false},
	{"id": "skin_cyber",    "name": "CYBER MEGALODON","rarity": "PURPLE", "dmg_b": "+",  "rate_b": "++",  "rng_b": "",  "col": Color(0.22, 0.84, 1.00), "emit": Color(0.18, 0.88, 1.0), "energy": 0.70,"metal": 0.40, "raw": false},
	{"id": "skin_bengal",   "name": "BENGAL TIGER",   "rarity": "BLUE",   "dmg_b": "+",  "rate_b": "+",   "rng_b": "+", "col": Color(0.20, 0.88, 0.46), "emit": Color(0.16, 0.92, 0.42),"energy": 0.55,"metal": 0.35, "raw": false},
	{"id": "skin_obsidian", "name": "COBRA PHANTOM",  "rarity": "PURPLE", "dmg_b": "++", "rate_b": "",    "rng_b": "++","col": Color(0.68, 0.34, 1.00), "emit": Color(0.76, 0.26, 1.0), "energy": 0.75,"metal": 0.45, "raw": false},
]


static func _build_weapons() -> Dictionary:
	var w := {}
	# 6 PISTOLS (High-End Sketchfab 3D GLBs with verified full-matrix fwd_axis + up_axis!)
	w["deagle"]   = {"name": "DESERT EAGLE", "cat": "PISTOL", "glb": "res://assets/models/guns/deagle.glb",          "len": 0.32, "back": 0.08, "grip_y": 0.02, "fore_dist": 0.0, "fwd_axis": Vector3(0,0,1),  "up_axis": Vector3(0,1,0), "dmg": 58.0, "head": 3.2, "cd": 0.32, "rng": 56.0, "mag": 7,  "spread": 0.010, "pellets": 1, "melee": false, "sfx": "gun"}
	w["usp"]      = {"name": "USP TACTICAL", "cat": "PISTOL", "glb": "res://assets/models/guns/pistol_usp.glb",      "len": 0.30, "back": 0.07, "grip_y": 0.02, "fore_dist": 0.0, "fwd_axis": Vector3(0,0,1),  "up_axis": Vector3(0,1,0), "dmg": 32.0, "head": 2.8, "cd": 0.21, "rng": 48.0, "mag": 12, "spread": 0.010, "pellets": 1, "melee": false, "sfx": "gun"}
	w["g18"]      = {"name": "G18 VIPER",    "cat": "PISTOL", "glb": "res://assets/models/guns/pistol_g18.glb",      "len": 0.31, "back": 0.08, "grip_y": 0.02, "fore_dist": 0.0, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 22.0, "head": 2.6, "cd": 0.095,"rng": 40.0, "mag": 18, "spread": 0.024, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m500"]     = {"name": "M500 SCOPED",  "cat": "PISTOL", "glb": "res://assets/models/guns/pistol_m500.glb",     "len": 0.36, "back": 0.08, "grip_y": 0.02, "fore_dist": 0.0, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 64.0, "head": 3.1, "cd": 0.46, "rng": 78.0, "mag": 5,  "spread": 0.005, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m1873"]    = {"name": "M1873 CLASSIC","cat": "PISTOL", "glb": "res://assets/models/guns/pistol_revolver.glb", "len": 0.35, "back": 0.08, "grip_y": 0.02, "fore_dist": 0.0, "fwd_axis": Vector3(0,0,-1), "up_axis": Vector3(0,1,0), "dmg": 56.0, "head": 2.6, "cd": 0.36, "rng": 46.0, "mag": 6,  "spread": 0.014, "pellets": 1, "melee": false, "sfx": "gun"}
	w["mini_uzi"] = {"name": "MINI UZI",     "cat": "PISTOL", "glb": "res://assets/models/guns/pistol_uzi.glb",      "len": 0.38, "back": 0.14, "grip_y": 0.02, "fore_dist": 0.0, "fwd_axis": Vector3(0,0,1),  "up_axis": Vector3(0,1,0), "dmg": 19.0, "head": 2.5, "cd": 0.072,"rng": 36.0, "mag": 22, "spread": 0.032, "pellets": 1, "melee": false, "sfx": "gun"}

	# 9 ASSAULT RIFLES (AR)
	w["ak47"]  = {"name": "AK47",         "cat": "AR", "glb": "res://assets/models/guns/ak47.glb",       "len": 0.76, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.25, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 36.0, "head": 3.4, "cd": 0.135,"rng": 84.0, "mag": 30, "spread": 0.018, "pellets": 1, "melee": false, "sfx": "gun"}
	w["scar"]  = {"name": "SCAR",         "cat": "AR", "glb": "res://assets/models/guns/ar_scar.glb",    "len": 0.74, "back": 0.24, "grip_y": 0.02, "fore_dist": 0.24, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 30.0, "head": 3.3, "cd": 0.115,"rng": 85.0, "mag": 30, "spread": 0.012, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m4a1"]  = {"name": "M4A1",         "cat": "AR", "glb": "res://assets/models/guns/ar_m4a1.glb",    "len": 0.75, "back": 0.24, "grip_y": 0.02, "fore_dist": 0.25, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 29.0, "head": 3.3, "cd": 0.110,"rng": 88.0, "mag": 30, "spread": 0.009, "pellets": 1, "melee": false, "sfx": "gun"}
	w["groza"] = {"name": "GROZA",        "cat": "AR", "glb": "res://assets/models/guns/groza.glb",      "len": 0.64, "back": 0.22, "grip_y": 0.02, "fore_dist": 0.21, "fwd_axis": Vector3(0,0,1),  "up_axis": Vector3(0,1,0), "dmg": 37.0, "head": 3.4, "cd": 0.110,"rng": 92.0, "mag": 32, "spread": 0.011, "pellets": 1, "melee": false, "sfx": "gun"}
	w["famas"] = {"name": "FAMAS",        "cat": "AR", "glb": "res://assets/models/guns/ar_bullpup.glb", "len": 0.66, "back": 0.22, "grip_y": 0.02, "fore_dist": 0.22, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 28.0, "head": 3.2, "cd": 0.092,"rng": 78.0, "mag": 30, "spread": 0.015, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m14"]   = {"name": "M14",          "cat": "AR", "glb": "res://assets/models/guns/ar_m4a1.glb",    "len": 0.80, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.27, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 48.0, "head": 3.2, "cd": 0.23, "rng": 98.0, "mag": 18, "spread": 0.007, "pellets": 1, "melee": false, "sfx": "gun"}
	w["xm8"]   = {"name": "XM8",          "cat": "AR", "glb": "res://assets/models/guns/ar_scar.glb",    "len": 0.70, "back": 0.23, "grip_y": 0.02, "fore_dist": 0.23, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 31.0, "head": 3.3, "cd": 0.115,"rng": 86.0, "mag": 30, "spread": 0.010, "pellets": 1, "melee": false, "sfx": "gun"}
	w["an94"]  = {"name": "AN94",         "cat": "AR", "glb": "res://assets/models/guns/ak47.glb",       "len": 0.74, "back": 0.24, "grip_y": 0.02, "fore_dist": 0.24, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 34.0, "head": 3.3, "cd": 0.125,"rng": 84.0, "mag": 30, "spread": 0.013, "pellets": 1, "melee": false, "sfx": "gun"}
	w["aug"]   = {"name": "AUG TACTICAL", "cat": "AR", "glb": "res://assets/models/guns/ar_bullpup.glb", "len": 0.68, "back": 0.23, "grip_y": 0.02, "fore_dist": 0.23, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 31.0, "head": 3.3, "cd": 0.105,"rng": 92.0, "mag": 35, "spread": 0.009, "pellets": 1, "melee": false, "sfx": "gun"}

	# 7 SMGs
	w["ump"]    = {"name": "UMP",            "cat": "SMG", "glb": "res://assets/models/guns/ump.glb",        "len": 0.58, "back": 0.19, "grip_y": 0.02, "fore_dist": 0.20, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 24.0, "head": 2.9, "cd": 0.098, "rng": 56.0, "mag": 30, "spread": 0.018, "pellets": 1, "melee": false, "sfx": "gun"}
	w["mp40"]   = {"name": "MP40",           "cat": "SMG", "glb": "res://assets/models/guns/smg_mp40.glb",   "len": 0.58, "back": 0.18, "grip_y": 0.02, "fore_dist": 0.20, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 21.0, "head": 2.8, "cd": 0.072, "rng": 42.0, "mag": 24, "spread": 0.026, "pellets": 1, "melee": false, "sfx": "gun"}
	w["mp5"]    = {"name": "MP5",            "cat": "SMG", "glb": "res://assets/models/guns/ump.glb",        "len": 0.58, "back": 0.19, "grip_y": 0.02, "fore_dist": 0.20, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 22.0, "head": 2.9, "cd": 0.092, "rng": 52.0, "mag": 32, "spread": 0.014, "pellets": 1, "melee": false, "sfx": "gun"}
	w["p90"]    = {"name": "P90",            "cat": "SMG", "glb": "res://assets/models/guns/smg_p90.glb",    "len": 0.52, "back": 0.19, "grip_y": 0.02, "fore_dist": 0.18, "fwd_axis": Vector3(0.84, 0.0, -0.54).normalized(), "up_axis": Vector3(0,1,0), "dmg": 20.0, "head": 2.8, "cd": 0.082, "rng": 50.0, "mag": 50, "spread": 0.020, "pellets": 1, "melee": false, "sfx": "gun"}
	w["vector"] = {"name": "VECTOR",         "cat": "SMG", "glb": "res://assets/models/guns/pistol_uzi.glb", "len": 0.48, "back": 0.16, "grip_y": 0.02, "fore_dist": 0.16, "fwd_axis": Vector3(0,0,1),  "up_axis": Vector3(0,1,0), "dmg": 20.0, "head": 2.7, "cd": 0.070, "rng": 40.0, "mag": 25, "spread": 0.024, "pellets": 1, "melee": false, "sfx": "gun"}
	w["bizon"]  = {"name": "BIZON",          "cat": "SMG", "glb": "res://assets/models/guns/smg_mp40.glb",   "len": 0.62, "back": 0.20, "grip_y": 0.02, "fore_dist": 0.21, "fwd_axis": Vector3(1,0,0),  "up_axis": Vector3(0,1,0), "dmg": 21.0, "head": 2.8, "cd": 0.090, "rng": 48.0, "mag": 64, "spread": 0.022, "pellets": 1, "melee": false, "sfx": "gun"}
	w["mac10"]  = {"name": "MAC-10 SILENCED","cat": "SMG", "glb": "res://assets/models/guns/pistol_uzi.glb", "len": 0.44, "back": 0.14, "grip_y": 0.02, "fore_dist": 0.14, "fwd_axis": Vector3(0,0,1),  "up_axis": Vector3(0,1,0), "dmg": 20.0, "head": 2.7, "cd": 0.068, "rng": 38.0, "mag": 28, "spread": 0.022, "pellets": 1, "melee": false, "sfx": "gun"}

	# 5 SHOTGUNS
	w["m1887"]  = {"name": "M1887",         "cat": "SHOTGUN", "glb": "res://assets/models/guns/m1887.glb",        "len": 0.72, "back": 0.20, "grip_y": 0.02, "fore_dist": 0.24, "fwd_axis": Vector3(0,1,0), "up_axis": Vector3(0,0,1), "dmg": 25.0, "head": 2.2, "cd": 0.64, "rng": 26.0, "mag": 2, "spread": 0.058, "pellets": 6, "melee": false, "sfx": "gun"}
	w["m1014"]  = {"name": "M1014",         "cat": "SHOTGUN", "glb": "res://assets/models/guns/shotgun_spas.glb", "len": 0.78, "back": 0.22, "grip_y": 0.02, "fore_dist": 0.26, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 20.0, "head": 2.1, "cd": 0.42, "rng": 24.0, "mag": 6, "spread": 0.068, "pellets": 6, "melee": false, "sfx": "gun"}
	w["spas12"] = {"name": "SPAS12",        "cat": "SHOTGUN", "glb": "res://assets/models/guns/shotgun_spas.glb", "len": 0.76, "back": 0.22, "grip_y": 0.02, "fore_dist": 0.26, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 22.0, "head": 2.1, "cd": 0.46, "rng": 26.0, "mag": 5, "spread": 0.062, "pellets": 6, "melee": false, "sfx": "gun"}
	w["mag7"]   = {"name": "MAG-7",         "cat": "SHOTGUN", "glb": "res://assets/models/guns/m1887.glb",        "len": 0.66, "back": 0.19, "grip_y": 0.02, "fore_dist": 0.22, "fwd_axis": Vector3(0,1,0), "up_axis": Vector3(0,0,1), "dmg": 18.0, "head": 2.0, "cd": 0.34, "rng": 22.0, "mag": 8, "spread": 0.072, "pellets": 6, "melee": false, "sfx": "gun"}
	w["trogon"] = {"name": "TROGON 3-SHOT", "cat": "SHOTGUN", "glb": "res://assets/models/guns/shotgun_spas.glb", "len": 0.74, "back": 0.22, "grip_y": 0.02, "fore_dist": 0.25, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 22.0, "head": 2.2, "cd": 0.38, "rng": 25.0, "mag": 4, "spread": 0.056, "pellets": 6, "melee": false, "sfx": "gun"}

	# 9 SNIPERS, MARKSMAN & LMGs
	w["awm"]        = {"name": "AWM",          "cat": "SNIPER", "glb": "res://assets/models/guns/sniper_awm.glb", "len": 0.94, "back": 0.27, "grip_y": 0.02, "fore_dist": 0.29, "fwd_axis": Vector3(1,0,0), "up_axis": Vector3(0,1,0), "dmg": 150.0,"head": 2.4, "cd": 1.10, "rng": 175.0, "mag": 5,   "spread": 0.001, "pellets": 1, "melee": false, "sfx": "gun"}
	w["kar98k"]     = {"name": "KAR98K",       "cat": "SNIPER", "glb": "res://assets/models/guns/kar98k.glb",     "len": 0.88, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.28, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 132.0,"head": 2.3, "cd": 0.98, "rng": 155.0, "mag": 5,   "spread": 0.002, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m24"]        = {"name": "M24 SNIPER",   "cat": "SNIPER", "glb": "res://assets/models/guns/sniper_m24.glb", "len": 0.92, "back": 0.26, "grip_y": 0.02, "fore_dist": 0.28, "fwd_axis": Vector3(0,1,0), "up_axis": Vector3(0,0,1), "dmg": 140.0,"head": 2.5, "cd": 0.90, "rng": 165.0, "mag": 5,   "spread": 0.001, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m82b"]       = {"name": "M82B BARRETT", "cat": "SNIPER", "glb": "res://assets/models/guns/sniper_awm.glb", "len": 0.96, "back": 0.27, "grip_y": 0.02, "fore_dist": 0.30, "fwd_axis": Vector3(1,0,0), "up_axis": Vector3(0,1,0), "dmg": 145.0,"head": 2.3, "cd": 1.20, "rng": 175.0, "mag": 8,   "spread": 0.002, "pellets": 1, "melee": false, "sfx": "gun"}
	w["ac80"]       = {"name": "AC80 MARKSMAN","cat": "SNIPER", "glb": "res://assets/models/guns/dmr_ac80.glb",   "len": 0.84, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.27, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 66.0, "head": 3.1, "cd": 0.28, "rng": 122.0, "mag": 10,  "spread": 0.003, "pellets": 1, "melee": false, "sfx": "gun"}
	w["sks"]        = {"name": "SKS PRECISION","cat": "SNIPER", "glb": "res://assets/models/guns/kar98k.glb",     "len": 0.84, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.27, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 58.0, "head": 2.9, "cd": 0.24, "rng": 112.0, "mag": 10,  "spread": 0.005, "pellets": 1, "melee": false, "sfx": "gun"}
	w["woodpecker"] = {"name": "WOODPECKER",   "cat": "SNIPER", "glb": "res://assets/models/guns/dmr_ac80.glb",   "len": 0.82, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.26, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 70.0, "head": 2.9, "cd": 0.30, "rng": 115.0, "mag": 12,  "spread": 0.004, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m249"]       = {"name": "M249 SAW",     "cat": "SNIPER", "glb": "res://assets/models/guns/lmg_m249.glb",   "len": 0.82, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.27, "fwd_axis": Vector3(1,0,0), "up_axis": Vector3(0,1,0), "dmg": 29.0, "head": 3.0, "cd": 0.100,"rng": 92.0,  "mag": 100, "spread": 0.020, "pellets": 1, "melee": false, "sfx": "gun"}
	w["m60"]        = {"name": "M60 HEAVY",    "cat": "SNIPER", "glb": "res://assets/models/guns/lmg_m249.glb",   "len": 0.84, "back": 0.25, "grip_y": 0.02, "fore_dist": 0.28, "fwd_axis": Vector3(1,0,0), "up_axis": Vector3(0,1,0), "dmg": 32.0, "head": 3.1, "cd": 0.120,"rng": 95.0,  "mag": 60,  "spread": 0.018, "pellets": 1, "melee": false, "sfx": "gun"}

	# MELEE: Fists, Combat Knife, Desi Jharu (handle in hand -> bristles forward!) + 10 High-End Katana Styles
	w["fists"] = {"name": "BARE HANDS",   "cat": "KATANA", "glb": "", "len": 0.0, "back": 0.0, "grip_y": 0.0, "fore_dist": 0.0, "dmg": 34.0, "head": 1.3, "cd": 0.42, "rng": 2.7, "mag": 999, "spread": 0.0, "pellets": 1, "melee": true, "strike": "punch", "sfx": "fist"}
	w["knife"] = {"name": "COMBAT KNIFE", "cat": "KATANA", "glb": "res://assets/models/guns/knife.glb", "len": 0.34, "back": 0.10, "grip_y": 0.0, "fore_dist": 0.0, "center_y": true, "fwd_axis": Vector3(0,0,1), "up_axis": Vector3(0,1,0), "dmg": 58.0, "head": 1.4, "cd": 0.36, "rng": 3.1, "mag": 999, "spread": 0.0, "pellets": 1, "melee": true, "strike": "slash", "sfx": "knife"}
	w["jharu"] = {"name": "DESI JHARU",   "cat": "KATANA", "glb": "res://assets/models/guns/jharu.glb", "len": 1.06, "back": 0.18, "grip_y": 0.0, "fore_dist": 0.0, "center_y": true, "fwd_axis": Vector3(1,0,0), "up_axis": Vector3(0,0,1), "dmg": 68.0, "head": 1.4, "cd": 0.50, "rng": 3.6, "mag": 999, "spread": 0.0, "pellets": 1, "melee": true, "strike": "whack", "sfx": "jharu"}

	for ks in KATANA_STYLES:
		var kid: String = str(ks["id"])
		w[kid] = {
			"name": str(ks["name"]), "cat": "KATANA",
			"glb": "res://assets/models/guns/katana.glb",
			"len": 0.98, "back": 0.16, "grip_y": 0.0, "fore_dist": 0.0, "center_y": true,
			"fwd_axis": Vector3(1,0,0), "up_axis": Vector3(0,1,0),
			"dmg": 84.0, "head": 1.5, "cd": 0.44, "rng": 3.85, "mag": 999, "spread": 0.0, "pellets": 1,
			"melee": true, "strike": "slash", "sfx": "knife",
			"blade": ks["blade"], "edge": ks["edge"], "hilt": ks["hilt"],
		}
	return w


static var _weapons_cache: Dictionary = {}


static func weapons() -> Dictionary:
	if _weapons_cache.is_empty():
		_weapons_cache = _build_weapons()
	return _weapons_cache


static func get_weapon(w_id: String) -> Dictionary:
	var ws := weapons()
	if ws.has(w_id):
		return ws[w_id] as Dictionary
	return ws["fists"] as Dictionary


static func list_weapons_in_cat(cat_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var ws := weapons()
	for k in ws.keys():
		var d: Dictionary = ws[k]
		if str(d.get("cat", "")) == cat_id:
			var entry := d.duplicate()
			entry["id"] = k
			out.append(entry)
	return out


static func get_bomb_spec(bomb_id: String) -> Dictionary:
	for b in BOMBS:
		if str(b["id"]) == bomb_id:
			return b
	return BOMBS[0]


static func get_gloowall_spec(gw_id: String) -> Dictionary:
	for g in GLOO_WALLS:
		if str(g["id"]) == gw_id:
			return g
	return GLOO_WALLS[0]


static func get_attachment(att_id: String) -> Dictionary:
	if ATTACHMENTS.has(att_id):
		return ATTACHMENTS[att_id] as Dictionary
	return {}


static func get_outfit(out_id: String) -> Dictionary:
	for o in OUTFITS:
		if str(o["id"]) == out_id:
			return o
	return OUTFITS[0]


static func get_headgear(head_id: String) -> Dictionary:
	for h in HEADGEAR:
		if str(h["id"]) == head_id:
			return h
	return HEADGEAR[0]


static func get_backpack(pack_id: String) -> Dictionary:
	for p in BACKPACKS:
		if str(p["id"]) == pack_id:
			return p
	return BACKPACKS[0]


static func get_gun_skin(skin_id: String) -> Dictionary:
	for s in GUN_SKINS:
		if str(s["id"]) == skin_id:
			return s
	return GUN_SKINS[0]
