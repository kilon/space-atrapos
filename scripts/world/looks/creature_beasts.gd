extends RefCounted
## The animals after their reference pictures (external/images/forest_creatures*.png, ice_creatures.png,
## volcanic_creatures.png): what each looks like (LOOK - merged over CosmosFauna.SPECIES by CosmosFauna.species: its
## build, colours, coat) and its form (a function a form, called by creature_forms.gd's rework - on the kit's pivots, of
## the kit's pieces; PAINT feathers, plates and petals in the species' own palette c1-c4).
## 2,000 to 5,000 vertices an animal. No class_name (loaded by path - live code).

const FORMS := "res://scripts/world/looks/creature_forms.gd"
const PAINT := 15
const STEP := 0.125
enum {C1, C2, C3, C4, DARK, MOSS, LIT}

const CREAM := Color(0.8, 0.69, 0.5)
const PALE := Color(0.93, 0.86, 0.7)
const INDIGO := Color(0.15, 0.15, 0.25)
const ORANGE := Color(0.86, 0.38, 0.08)
const BLUE := Color(0.2, 0.5, 0.78)

## species: what it has over its line in SPECIES.
const LOOK := {
	"goat": {"form": "ibex", "c1": CREAM, "c2": PALE, "c3": ORANGE, "c4": BLUE, "saddle": 0.0, "ornament": 0.7, "horn_len": 3.3, "horn_fat": 1.5, "horn_c": Color(0.8, 0.62, 0.42), "ears": 0.0, "mane": 0.0, "beard": 0.0,
		"tail_kind": "", "neck": 0.72, "leg_len": 1.0, "body": Vector3(0.52, 0.62, 1.3), "iris": Color(0.3, 0.7, 0.9)},
	"sheep": {"form": "moss_ram", "c1": Color(0.17, 0.16, 0.2), "c2": Color(0.42, 0.38, 0.42), "c3": Color(0.35, 0.75, 0.95), "c4": Color(0.3, 0.33, 0.12), "moss": 0.0, "horn_c": Color(0.82, 0.6, 0.42), "horns": 0, "leg_len": 0.52},
	"boar": {"form": "plume_boar", "c1": Color(0.36, 0.2, 0.2), "c2": Color(0.62, 0.36, 0.2), "c3": ORANGE, "c4": Color(0.2, 0.17, 0.32), "ornament": 0.6, "quills": 0, "ears": 0.0, "coat": "hide", "horns": 0,
		"snout": 0.0, "body": Vector3(0.95, 1.0, 1.55), "head": 0.6, "leg_len": 0.5, "leg_w": 0.2, "iris": Color(0.3, 0.75, 0.95)},
	"deer": {"form": "petal_deer", "c1": Color(0.78, 0.45, 0.2), "c2": PALE, "c3": ORANGE, "c4": INDIGO, "saddle": 1.0, "ornament": 0.8, "antlers": 0.0, "ears": 0.0, "neck": 1.05, "neck_fat": 0.85, "leg_len": 1.2, "head": 0.3,
		"body": Vector3(0.5, 0.62, 1.2), "tail": 0.2, "iris": Color(0.3, 0.7, 0.9)},
	"wolf": {"form": "dusk_wolf", "c1": CREAM, "c2": PALE, "c3": ORANGE, "c4": INDIGO, "saddle": 1.0, "ornament": 0.8, "ears": 0.0, "mane": 0.0, "snout": 0.0, "head": 0.38, "tail": 0.2, "tail_kind": "",
		"body": Vector3(0.55, 0.62, 1.35), "iris": Color(0.25, 0.8, 1.0), "own": {"eye_glow": 1.2}},
	"hare": {"form": "leaf_hare", "c1": CREAM, "c2": PALE, "c3": ORANGE, "c4": Color(0.25, 0.23, 0.38), "saddle": 1.0, "ornament": 0.7, "ears": 0.0, "snout": 0.0, "neck": 0.22, "head": 0.3, "leg_len": 0.42, "leg_w": 0.085,
		"body": Vector3(0.4, 0.44, 0.85), "iris": Color(0.3, 0.75, 0.95)},
	"tigrokeros": {"form": "tigrokeros", "c1": PALE, "c2": INDIGO, "c3": ORANGE, "c4": Color(0.62, 0.8, 0.85), "ornament": 0.5, "horns": 2, "horn_kind": "swept", "horn_len": 2.7, "horn_fat": 1.3, "horn_c": Color(0.6, 0.52, 0.46), "ears": 0.0,
		"body": Vector3(0.6, 0.66, 1.5), "leg_len": 0.8, "neck": 0.42, "tail": 0.2, "iris": Color(0.3, 0.75, 0.95)},
	"selas": {"form": "selas", "c1": Color(0.86, 0.78, 0.64), "c2": Color(0.62, 0.7, 1.0), "c3": Color(0.5, 0.42, 0.78), "c4": Color(0.36, 0.26, 0.42), "pattern": 0, "saddle": 0.0, "ornament": 0.8, "glow": 0.25, "antlers": 0.0, "ears": 0.2,
		"neck": 0.85, "leg_len": 1.05, "body": Vector3(0.52, 0.62, 1.3), "tail": 0.2},
	"tortoise": {"form": "tortoise", "c1": Color(0.45, 0.4, 0.34), "c2": CREAM, "c3": ORANGE, "c4": Color(0.24, 0.24, 0.42), "pattern": 0, "shrooms": 0, "moss": 0.0, "shell": 0.0, "body": Vector3(0.95, 0.6, 1.15), "leg_len": 0.26, "leg_w": 0.17, "head": 0.3, "neck": 0.18, "iris": Color(0.3, 0.75, 0.95)},
	"pangolin": {"form": "pangolin", "c1": Color(0.36, 0.32, 0.27), "c2": PALE, "c3": Color(0.9, 0.42, 0.26), "c4": Color(0.36, 0.52, 0.12), "pattern": 0, "moss": 0.0, "coat": "hide", "tail": 0.9, "head": 0.3, "neck": 0.2, "snout": 0.0, "ears": 0.0, "body": Vector3(0.8, 0.72, 1.3), "leg_len": 0.3},
	"hoplorhino": {"form": "hoplorhino", "c1": Color(0.47, 0.4, 0.33), "c2": CREAM, "c3": Color(0.44, 0.3, 0.48), "c4": Color(0.33, 0.26, 0.38), "pattern": 0, "coat": "hide", "shell": 0.0, "horns": 0, "ears": 0.0, "snout": 0.0, "head": 0.58, "horn_c": PALE,
		"body": Vector3(1.05, 1.05, 1.7), "leg_len": 0.52, "leg_w": 0.22, "iris": Color(1.0, 0.75, 0.3)},
	"toad": {"form": "bubble_toad", "c1": Color(0.1, 0.36, 0.33), "c2": Color(0.93, 0.74, 0.36), "c3": ORANGE, "c4": Color(0.6, 0.32, 0.12), "saddle": 1.0, "spot_size": 0.8, "iris": Color(1.0, 0.65, 0.15)},
	"capslug": {"form": "fan_slug", "c1": Color(0.24, 0.26, 0.26), "c2": Color(0.85, 0.75, 0.52), "c3": Color(0.85, 0.5, 0.2), "c4": Color(0.4, 0.24, 0.8), "pattern": 0, "saddle": 0.0, "cap": 0.0, "eye_stalks": 0.0, "wet": 0.7, "head": 0.3, "head_y": 2.1, "head_z": 0.0, "tail": 0.6, "stand": 1.45,
		"body": Vector3(0.62, 0.5, 1.35), "iris": Color(0.15, 0.1, 0.06)},
	"eagle": {"form": "eagle", "c1": Color(0.4, 0.26, 0.16), "c2": PALE, "c3": ORANGE, "c4": Color(0.16, 0.3, 0.55), "tufts": 0.0, "snout": 0.0, "wings": 2.4, "eyespots": 0.0, "head": 0.32, "leg_len": 0.34, "iris": Color(1.0, 0.7, 0.15)},
	"harpyx": {"form": "harpyx", "c1": Color(0.13, 0.27, 0.42), "c2": CREAM, "c3": ORANGE, "c4": Color(0.5, 0.2, 0.36), "tufts": 0.0, "snout": 0.0, "leg_len": 0.75, "neck": 0.6, "head": 0.32, "wings": 1.5, "body": Vector3(0.44, 0.52, 0.95), "tail": 0.5, "iris": Color(0.2, 0.3, 0.9)},
	"jelly": {"form": "sky_jelly", "c1": Color(0.42, 0.32, 0.85), "c2": Color(0.72, 0.75, 1.0), "c3": Color(0.95, 0.58, 0.3), "c4": Color(0.5, 0.35, 0.8), "pattern": 0, "glow": 0.5, "body": Vector3(1.35, 1.0, 1.35), "tentacles": 10, "tentacle_len": 0.8, "frill": 4, "spot_size": 0.6},
	"mantis": {"form": "mantis", "c1": Color(0.55, 0.36, 0.2), "c2": CREAM, "c3": Color(0.75, 0.25, 0.22), "c4": Color(0.35, 0.5, 0.75), "leaf": 0.0, "raptor": 0.0, "neck": 0.95, "head": 0.32, "antenna": 0.0, "body": Vector3(0.4, 0.4, 1.15), "leg_len": 0.75, "leg_w": 0.06, "iris": Color(0.35, 0.75, 0.9)},
	"phasma": {"form": "mantis", "c1": CREAM, "c2": PALE, "c3": ORANGE, "c4": Color(0.15, 0.55, 0.62), "neck": 0.95, "head": 0.28, "antenna": 0.0, "body": Vector3(0.34, 0.34, 1.15), "leg_len": 0.85, "leg_w": 0.055, "legs": 4, "leg_span": Vector2(-0.3, 0.02), "iris": Color(0.3, 0.75, 0.95)},
	"scarab": {"form": "scarab", "c1": Color(0.3, 0.25, 0.22), "c2": CREAM, "c3": Color(0.6, 0.3, 0.32), "c4": Color(0.13, 0.32, 0.66), "horns": 0, "shell": 0.0, "pronotum": 0.0, "antenna": 0.0, "head": 0.36, "head_y": -0.15, "body": Vector3(0.95, 0.6, 1.15), "leg_len": 0.32, "leg_w": 0.1, "iris": Color(0.95, 0.75, 0.3)},
	"rhinobeetle": {"form": "rhinobeetle", "c1": Color(0.09, 0.1, 0.17), "c2": Color(0.8, 0.62, 0.3), "c3": Color(0.16, 0.16, 0.42), "c4": Color(0.05, 0.28, 0.62), "horns": 0, "shell": 0.0, "pronotum": 0.0, "antenna": 0.0, "head": 0.36, "head_y": -0.15, "body": Vector3(0.95, 0.6, 1.15), "leg_len": 0.32, "leg_w": 0.1, "horn_c": Color(0.2, 0.2, 0.42), "iris": Color(0.2, 0.9, 0.85), "own": {"eye_glow": 1.2}},
	"pillbug": {"form": "pillbug", "c1": Color(0.33, 0.34, 0.36), "c2": CREAM, "c3": Color(0.8, 0.2, 0.12), "c4": Color(0.36, 0.42, 0.47), "pattern": 0, "shell": 0.0, "shrooms": 0, "antenna": 0.0, "head": 0.36, "head_y": -0.15, "body": Vector3(0.95, 0.75, 1.35), "leg_len": 0.3, "leg_w": 0.1, "leglets": 0, "iris": Color(0.3, 0.8, 0.95)},
	"leafbug": {"form": "leafbug", "c1": Color(0.33, 0.2, 0.12), "c2": Color(0.6, 0.42, 0.22), "c3": Color(0.62, 0.75, 0.2), "c4": Color(0.16, 0.42, 0.07), "pattern": 0, "leaf": 0.0, "antenna": 0.0, "head": 0.34, "body": Vector3(0.55, 0.45, 1.2), "leg_len": 0.4, "leg_w": 0.07, "iris": Color(0.3, 0.8, 0.95)},
	"moth": {"form": "moth", "c1": Color(0.9, 0.42, 0.1), "c2": PALE, "c3": Color(0.12, 0.38, 0.75), "c4": Color(0.12, 0.25, 0.5), "head": 0.3, "body": Vector3(0.36, 0.38, 0.85), "antenna": 0.0, "wings": 1.6, "stand": 1.1},
	"firefly": {"form": "firefly", "c1": Color(0.2, 0.18, 0.17), "c2": Color(1.0, 0.72, 0.25), "c3": Color(1.0, 0.7, 0.2), "c4": Color(0.55, 0.5, 0.8), "wings": 0.0, "head": 0.3, "body": Vector3(0.32, 0.34, 0.75), "antenna": 0.0, "lamp": 0.0},
	"spider": {"form": "spider", "c1": Color(0.34, 0.24, 0.24), "c2": CREAM, "c3": ORANGE, "c4": Color(0.25, 0.2, 0.36), "pattern": 0, "ornament": 0.0, "eyes_n": 2, "head": 0.38, "leg_len": 0.5, "leg_w": 0.075, "body": Vector3(0.75, 0.62, 1.05), "iris": Color(0.25, 0.65, 0.9)},
	"mykospider": {"form": "mykospider", "c1": Color(0.42, 0.33, 0.3), "c2": CREAM, "c3": Color(0.85, 0.2, 0.14), "c4": Color(0.22, 0.19, 0.28), "pattern": 0, "cap": 0.0, "eyes_n": 2, "head": 0.38, "leg_len": 0.62, "leg_w": 0.08, "legs": 6, "body": Vector3(0.75, 0.62, 1.05), "iris": Color(0.95, 0.75, 0.3)},
	"centipede": {"form": "centipede", "c1": Color(0.24, 0.17, 0.34), "c2": CREAM, "c3": ORANGE, "c4": Color(0.2, 0.17, 0.4), "pattern": 0, "antenna": 0.0, "cerci": 0.0, "head": 0.44, "head_y": -0.32, "head_z": -0.02, "leg_len": 0.3, "body": Vector3(0.45, 0.42, 2.2), "leglets": 9, "iris": Color(0.2, 0.9, 0.9), "own": {"eye_glow": 1.2}},
	"grub": {"form": "crystal_grub", "c1": Color(0.78, 0.66, 0.44), "c2": PALE, "c3": ORANGE, "c4": Color(0.26, 0.22, 0.38), "pattern": 0, "saddle": 2.0, "head": 0.4, "body": Vector3(0.62, 0.62, 1.5), "head_z": -0.05, "tail": 0.2},
	# The ice worlds': slate hides under blades of ice.
	"icestag": {"form": "ice_stag", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "ornament": 0.8, "antlers": 0.0, "ears": 0.0, "glow": 0.2, "neck": 0.85, "leg_len": 1.05, "body": Vector3(0.52, 0.62, 1.3), "tail": 0.2, "own": {"chest": 0.3}, "iris": Color(1.0, 0.72, 0.2)},
	"frostbeast": {"form": "frost_beast", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "ornament": 0.8, "horns": 0, "shards": 0, "coat": "hide", "glow": 0.2, "snout": 0.0, "ears": 0.0, "head": 0.6, "body": Vector3(1.15, 1.15, 1.75), "leg_len": 0.7, "leg_w": 0.27, "horn_c": Color(0.75, 0.82, 0.95), "iris": Color(1.0, 0.72, 0.2)},
	"frostwolf": {"form": "frost_wolf", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "ornament": 0.8, "ears": 0.0, "mane": 0.0, "snout": 0.0, "glow": 0.2, "head": 0.38, "tail": 0.2, "body": Vector3(0.52, 0.6, 1.4), "own": {"chest": 0.2}, "iris": Color(1.0, 0.72, 0.2)},
	"icehare": {"form": "ice_hare", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "ears": 0.0, "snout": 0.0, "neck": 0.22, "head": 0.32, "glow": 0.15, "leg_len": 0.42, "leg_w": 0.085, "body": Vector3(0.4, 0.44, 0.85), "iris": Color(1.0, 0.72, 0.2)},
	"strider": {"form": "ice_strider", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "coat": "hide", "shards": 0, "antenna": 0.0, "glow": 0.2, "head": 0.36, "neck": 0.3, "leg_len": 1.45, "leg_w": 0.09, "body": Vector3(0.62, 0.6, 1.1), "iris": Color(1.0, 0.72, 0.2)},
	"shardcrawler": {"form": "shard_crawler", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "coat": "hide", "pattern": 0, "shell": 0.0, "shards": 0, "glow": 0.0, "head": 0.38, "head_y": -0.1, "body": Vector3(0.85, 0.6, 1.2), "leg_len": 0.36, "leg_w": 0.09, "iris": Color(1.0, 0.72, 0.2)},
	"scuttler": {"form": "ice_scuttler", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "coat": "hide", "pattern": 0, "cerci": 0.0, "antenna": 0.0, "head": 0.36, "body": Vector3(0.6, 0.55, 1.6), "leg_len": 0.32, "leg_w": 0.07, "iris": Color(1.0, 0.72, 0.2)},
	"bubblespider": {"form": "bubble_spider", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "coat": "hide", "pattern": 0, "glow": 0.0, "eyes_n": 2, "head": 0.36, "legs": 6, "body": Vector3(0.7, 0.55, 1.0), "leg_len": 0.5, "leg_w": 0.08, "iris": Color(1.0, 0.72, 0.2)},
	"starcrawler": {"form": "star_crawler", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "coat": "hide", "pattern": 0, "glow": 0.2, "legs": 8, "body": Vector3(0.7, 0.4, 0.7), "leg_len": 0.4, "head": 0.26, "iris": Color(1.0, 0.72, 0.2)},
	"frostray": {"form": "frost_ray", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "glow": 0.2, "head": 0.34, "tail": 0.0, "body": Vector3(0.4, 0.36, 0.8), "wings": 1.5, "stand": 0.7, "iris": Color(1.0, 0.72, 0.2)},
	"icewyrm": {"form": "drakaina", "dragon": 1, "saddle": 2.0, "horns": 2, "horn_len": 1.35, "horn_fat": 1.3, "horn_c": Color(0.4, 0.6, 0.85), "scale_size": 1.0, "pattern": 0, "c1": Color(0.4, 0.5, 0.7), "c2": Color(0.62, 0.8, 0.98), "c3": Color(0.3, 0.68, 1.0), "c4": Color(0.2, 0.28, 0.5), "iris": Color(1.0, 0.72, 0.2)},
	"wisp": {"form": "ice_star", "c1": Color(0.4, 0.44, 0.56), "c2": Color(0.36, 0.7, 1.0), "c3": Color(0.72, 0.8, 0.95), "c4": Color(0.2, 0.27, 0.48), "coat": "hide", "glow": 0.6, "tentacles": 0, "body": Vector3(0.7, 0.7, 0.7)},
	# The fire worlds': black rock and obsidian over what burns inside.
	"magmabehemoth": {"form": "magma_behemoth", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "horns": 0, "glow": 1.2, "head": 0.62, "snout": 0.0, "ears": 0.0, "body": Vector3(1.15, 1.15, 1.8), "leg_len": 0.62, "leg_w": 0.27, "own": {}, "iris": Color(1.0, 0.72, 0.2)},
	"fumaroletitan": {"form": "fumarole_titan", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "horns": 0, "head": 0.6, "snout": 0.0, "ears": 0.0, "body": Vector3(1.25, 1.2, 1.65), "leg_len": 0.75, "leg_w": 0.31, "own": {}, "iris": Color(1.0, 0.72, 0.2)},
	"basaltgolem": {"form": "basalt_golem", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "horns": 0, "shards": 0, "head": 0.42, "snout": 0.0, "ears": 0.0, "body": Vector3(1.5, 1.2, 1.35), "leg_len": 1.0, "leg_w": 0.3, "own": {}, "iris": Color(1.0, 0.72, 0.2)},
	"cinderstalker": {"form": "cinder_stalker", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.42, 0.08, 0.26), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "glow": 0.9, "snout": 0.0, "ears": 0.0, "head": 0.38, "tail": 0.2, "tail_kind": "", "body": Vector3(0.46, 0.55, 1.35), "leg_len": 0.85, "own": {}, "iris": Color(1.0, 0.72, 0.2)},
	"pyrohound": {"form": "pyro_hound", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "snout": 0.0, "ears": 0.0, "mane": 0.0, "coat": "rock", "head": 0.38, "tail": 0.2, "tail_kind": "", "body": Vector3(0.55, 0.62, 1.3), "own": {}, "iris": Color(1.0, 0.72, 0.2)},
	"obsidianmantis": {"form": "obsidian_mantis", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.5, 0.2), "c3": Color(0.55, 0.06, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 0, "horn_c": Color(0.2, 0.17, 0.19), "raptor": 0.0, "shards": 0, "neck": 0.95, "head": 0.3, "antenna": 0.0, "glow": 0.2, "body": Vector3(0.4, 0.4, 1.15), "leg_len": 0.8, "leg_w": 0.06, "iris": Color(1.0, 0.72, 0.2)},
	"ventcrab": {"form": "vent_crab", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "coat": "rock", "shell": 0.0, "pincers": 0.0, "eye_stalks": 0.0, "vent_size": 1.0, "vents": 4, "head": 0.34, "head_y": -0.1, "legs": 6, "body": Vector3(1.1, 0.62, 1.05), "leg_len": 0.34, "leg_w": 0.1, "iris": Color(1.0, 0.72, 0.2)},
	"lavaserpent": {"form": "drakaina", "dragon": 1, "saddle": 0.0, "molten": 1.0, "horns": 2, "horn_len": 1.2, "horn_fat": 1.4, "scale_size": 1.3, "glow": 1.3, "pattern": 1, "c1": Color(0.15, 0.09, 0.09), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.35, 0.08, 0.08), "c4": Color(0.08, 0.07, 0.09), "iris": Color(1.0, 0.72, 0.2)},
	"bloater": {"form": "ash_bloater", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.8, 0.8, 0.1), "c4": Color(0.45, 0.46, 0.05), "pattern": 0, "horn_c": Color(0.2, 0.17, 0.19), "vents": 0, "tentacles": 0, "glow": 0.0, "coat": "chitin", "body": Vector3(1.1, 1.0, 1.1)},
	"ashwraith": {"form": "ash_wraith", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.3, 0.27, 0.33), "c4": Color(0.17, 0.155, 0.19), "pattern": 0, "horn_c": Color(0.2, 0.17, 0.19), "tentacles": 0, "coat": "rock", "glow": 0.8, "body": Vector3(0.7, 1.0, 0.6), "stand": 1.6},
	"emberqueen": {"form": "ember_queen", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 0, "horn_c": Color(0.2, 0.17, 0.19), "wings": 1.7, "tail": 0.0, "stinger": 0.0, "lamp": 0.0, "antenna": 0.0, "head": 0.36, "body": Vector3(0.42, 0.42, 0.9), "glow": 0.4, "stand": 1.0, "iris": Color(1.0, 0.72, 0.2)},
	"cratermaw": {"form": "crater_maw", "c1": Color(0.13, 0.115, 0.13), "c2": Color(1.0, 0.36, 0.06), "c3": Color(0.32, 0.1, 0.12), "c4": Color(0.09, 0.085, 0.115), "pattern": 1, "horn_c": Color(0.2, 0.17, 0.19), "maw": 0.0, "vents": 0, "stand": 0.75, "head": 0.5, "body": Vector3(1.25, 1.0, 1.5), "tail": 0.0},
}

## Lofted forms, as creature_forms.gd's SECS (head sizes for a head; -z its front).
const SECS := {
	"wolf_head": {"axis": "z", "rings": 14, "pale": Vector3(0, -1, -0.1), "rows": [[-1.32, -0.2, 0.0, 0.0], [-1.29, -0.18, 0.13, 0.1], [-1.12, -0.13, 0.17, 0.14, 0.8, 0.35], [-0.78, -0.05, 0.2, 0.18, 0.8, 0.3], [-0.46, 0.05, 0.31, 0.27, 0.8, 0.15],
		[-0.16, 0.1, 0.43, 0.37], [0.12, 0.09, 0.47, 0.41], [0.36, 0.03, 0.4, 0.37], [0.5, 0.0, 0.0, 0.0]]},
	"wolf_jaw": {"axis": "z", "rings": 8, "pale": Vector3(0, -1, 0), "rows": [[-1.12, -0.42, 0.0, 0.0], [-1.08, -0.41, 0.1, 0.05], [-0.72, -0.33, 0.14, 0.075], [-0.3, -0.22, 0.25, 0.13], [0.08, -0.13, 0.33, 0.18], [0.24, -0.08, 0.0, 0.0]]},
	"boar_head": {"axis": "z", "rings": 13, "pale": Vector3(0, -1, -0.2), "rows": [[-1.16, -0.3, 0.0, 0.0], [-1.14, -0.3, 0.23, 0.2], [-1.05, -0.28, 0.24, 0.21], [-0.76, -0.2, 0.24, 0.26, 1.0, 0.2], [-0.4, -0.04, 0.36, 0.37], [-0.02, 0.06, 0.5, 0.48],
		[0.3, 0.06, 0.54, 0.52], [0.6, 0.02, 0.3, 0.3], [0.66, 0.0, 0.0, 0.0]]},
	"hare_head": {"axis": "z", "rings": 11, "pale": Vector3(0, -1, -0.4), "rows": [[-0.92, -0.18, 0.0, 0.0], [-0.88, -0.17, 0.13, 0.12], [-0.7, -0.12, 0.19, 0.19], [-0.4, -0.01, 0.3, 0.3], [-0.05, 0.05, 0.4, 0.4], [0.24, 0.02, 0.36, 0.37], [0.46, -0.05, 0.0, 0.0]]},
	"bird_head": {"axis": "z", "rings": 9, "pale": Vector3(0, -1, -0.3), "rows": [[-0.52, -0.02, 0.12, 0.14], [-0.38, 0.0, 0.28, 0.29], [-0.08, 0.03, 0.4, 0.4], [0.22, 0.02, 0.38, 0.38], [0.44, -0.02, 0.22, 0.24], [0.52, -0.03, 0.0, 0.0]]},
	"beak": {"axis": "y", "rings": 9, "rows": [[-0.38, -0.66, 0.0, 0.0], [-0.27, -0.64, 0.045, 0.05], [-0.1, -0.56, 0.09, 0.12], [0.02, -0.38, 0.15, 0.17], [0.03, -0.12, 0.2, 0.21], [0.0, 0.1, 0.2, 0.2], [0.0, 0.14, 0.0, 0.0]]},
	"bug_head": {"axis": "z", "rings": 11, "pale": Vector3(0, -1, -0.3), "rows": [[-1.02, -0.2, 0.0, 0.0], [-0.98, -0.18, 0.15, 0.1], [-0.74, -0.1, 0.22, 0.18, 0.8, 0.3], [-0.38, 0.02, 0.34, 0.28, 0.8, 0.2], [0.0, 0.08, 0.44, 0.36], [0.28, 0.04, 0.4, 0.34], [0.5, 0.0, 0.0, 0.0]]},
	"dome": {"axis": "z", "rings": 12, "rows": [[-0.5, 0.0, 0.0, 0.0, 0.3], [-0.485, 0.0, 0.13, 0.12, 0.3], [-0.41, 0.0, 0.29, 0.28, 0.3], [-0.25, 0.0, 0.43, 0.43, 0.3], [0.0, 0.0, 0.5, 0.5, 0.3], [0.25, 0.0, 0.43, 0.43, 0.3], [0.41, 0.0, 0.29, 0.28, 0.3], [0.485, 0.0, 0.13, 0.12, 0.3], [0.5, 0.0, 0.0, 0.0, 0.3]]},
	"column": {"axis": "y", "rings": 5, "rows": [[-0.5, 0.0, 0.5, 0.5], [0.0, 0.0, 0.5, 0.5], [0.44, 0.0, 0.5, 0.5], [0.5, 0.0, 0.45, 0.45], [0.52, 0.0, 0.2, 0.2], [0.52, 0.0, 0.0, 0.0]]},
	"scute": {"axis": "y", "rings": 6, "rows": [[-0.4, 0.0, 0.44, 0.44], [0.0, 0.0, 0.5, 0.5], [0.42, 0.0, 0.43, 0.43], [0.62, 0.0, 0.3, 0.3], [0.7, 0.0, 0.0, 0.0]]},
	"mushcap": {"axis": "y", "rings": 7, "rows": [[-0.06, 0.0, 0.1, 0.1], [-0.18, 0.0, 0.46, 0.46], [-0.12, 0.0, 0.5, 0.5], [0.08, 0.0, 0.45, 0.45], [0.3, 0.0, 0.26, 0.26], [0.38, 0.0, 0.0, 0.0]]},
	"slug_neck": {"axis": "y", "rings": 12, "pale": Vector3(0, -0.1, -1), "rows": [[-0.26, 0.1, 0.18, 0.2], [-0.2, -0.32, 0.3, 0.24], [-0.06, -0.62, 0.28, 0.24], [0.22, -0.76, 0.19, 0.18], [0.52, -0.73, 0.14, 0.14], [0.84, -0.72, 0.12, 0.12], [0.96, -0.74, 0.0, 0.0]]},
	"crescent": {"axis": "y", "rings": 8, "rows": [[-0.5, 0.0, 0.4, 0.05], [-0.42, -0.05, 0.5, 0.065], [-0.2, -0.15, 0.5, 0.065], [0.08, -0.18, 0.42, 0.055], [0.32, -0.1, 0.28, 0.035], [0.5, 0.05, 0.0, 0.0]]},
}


static func forms() -> GDScript:
	return load(FORMS) as GDScript


## Species `id`'s look (over SPECIES), {} without one.
static func look(id: String) -> Dictionary:
	return LOOK.get(id, {})


## Species `k`'s pieces made its form's; whether there is such a form here.
static func rework(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> bool:
	match str(k["form"]):
		"ibex": _ibex(kit, body, parts, k)
		"moss_ram": _moss_ram(kit, body, parts, k)
		"plume_boar": _plume_boar(kit, body, parts, k)
		"petal_deer": _petal_deer(kit, body, parts, k)
		"dusk_wolf": _dusk_wolf(kit, body, parts, k)
		"leaf_hare": _leaf_hare(kit, body, parts, k)
		"tigrokeros": _tigrokeros(kit, body, parts, k)
		"selas": _selas(kit, body, parts, k)
		"tortoise": _tortoise(kit, body, parts, k)
		"pangolin": _pangolin(kit, body, parts, k)
		"hoplorhino": _hoplorhino(kit, body, parts, k)
		"bubble_toad": _bubble_toad(kit, body, parts, k)
		"fan_slug": _fan_slug(kit, body, parts, k)
		"eagle": _eagle(kit, body, parts, k)
		"harpyx": _harpyx(kit, body, parts, k)
		"sky_jelly": _sky_jelly(kit, body, parts, k)
		"mantis": _mantis(kit, body, parts, k)
		"scarab": _scarab(kit, body, parts, k)
		"rhinobeetle": _rhinobeetle(kit, body, parts, k)
		"pillbug": _pillbug(kit, body, parts, k)
		"leafbug": _leafbug(kit, body, parts, k)
		"moth": _moth(kit, body, parts, k)
		"firefly": _firefly(kit, body, parts, k)
		"spider": _spider(kit, body, parts, k)
		"mykospider": _mykospider(kit, body, parts, k)
		"centipede": _centipede(kit, body, parts, k)
		"crystal_grub": _crystal_grub(kit, body, parts, k)
		"ice_stag": _ice_stag(kit, body, parts, k)
		"frost_beast": _frost_beast(kit, body, parts, k)
		"frost_wolf": _frost_wolf(kit, body, parts, k)
		"ice_hare": _ice_hare(kit, body, parts, k)
		"ice_strider": _ice_strider(kit, body, parts, k)
		"shard_crawler": _shard_crawler(kit, body, parts, k)
		"ice_scuttler": _ice_scuttler(kit, body, parts, k)
		"bubble_spider": _bubble_spider(kit, body, parts, k)
		"star_crawler": _star_crawler(kit, body, parts, k)
		"frost_ray": _frost_ray(kit, body, parts, k)
		"ice_star": _ice_star(kit, body, parts, k)
		"magma_behemoth": _magma_behemoth(kit, body, parts, k)
		"fumarole_titan": _fumarole_titan(kit, body, parts, k)
		"basalt_golem": _basalt_golem(kit, body, parts, k)
		"cinder_stalker": _cinder_stalker(kit, body, parts, k)
		"pyro_hound": _pyro_hound(kit, body, parts, k)
		"obsidian_mantis": _obsidian_mantis(kit, body, parts, k)
		"vent_crab": _vent_crab(kit, body, parts, k)
		"ash_bloater": _ash_bloater(kit, body, parts, k)
		"ash_wraith": _ash_wraith(kit, body, parts, k)
		"ember_queen": _ember_queen(kit, body, parts, k)
		"crater_maw": _crater_maw(kit, body, parts, k)
		_: return false
	return true


# ------------------------------------------------------------------ what they share

static func _drop(kit, ids: Array) -> void:
	forms().call("_drop", kit, ids)


## A feather, a leaf, a fin's blade from `at` along `dir` (creature_forms.gd's), its flat side facing `face`.
static func _f(kit, on: Node3D, at: Vector3, dir: Vector3, face: Vector3, ln: float, w: float, part: String, base: int, tip: int, thick := 0.14) -> void:
	var d := dir.normalized()
	var p = CreatureLook._part(kit, "blade:4", on, at + d * ln * 0.46, Vector3(w, ln, w * thick), part, PAINT)
	p.rotation = CreatureLook._aim(d, face)
	p.tone = base * STEP
	p.mask = tip * STEP


static func _paint(kit, key: String, on: Node3D, at: Vector3, size: Vector3, part: String, base: int, tip := -1) -> Variant:
	var p = CreatureLook._part(kit, key, on, at, size, part, PAINT)
	p.tone = base * STEP
	p.mask = (base if tip < 0 else tip) * STEP
	return p


## Where the back's surface is, `t` along it (0 the shoulders, 1 the rump), `a` round from its top (radians), and the
## way out of it there: for a torso of size `b`.
static func _back(b: Vector3, t: float, a: float) -> Array:
	var z := lerpf(-0.42, 0.44, t)
	var r := sqrt(maxf(0.05, 1.0 - pow(z / 0.56, 2.0)))
	var n := Vector3(sin(a), cos(a), 0.0)
	return [Vector3(n.x * b.x * 0.47 * r, b.y * (0.02 + 0.42 * n.y * r), z * b.z), Vector3(n.x, n.y, z * 0.6).normalized()]


## Rows of plates or leaves lapping down the back from its rump forward: `rows` along it, `per` across (as far down each
## side as `amax`), `ln` long, `w` wide, lifted by `lift` (0 flat to it).
static func _lap(kit, on: Node3D, b: Vector3, rows: int, per: int, amax: float, ln: float, w: float, lift: float, part: String, cols: Array, thick := 0.14, t0 := 0.0, t1 := 1.0) -> void:
	for r in rows:
		var t := lerpf(t0, t1, (r + 0.3) / rows)
		var n := per + r % 2
		for i in n:
			var a := lerpf(-amax, amax, (i + 0.5) / n)
			var q := _back(b, t, a)
			var nn: Vector3 = q[1]
			var c: Array = cols[(i + r) % cols.size()]
			_f(kit, on, (q[0] as Vector3) - nn * ln * 0.04, Vector3(nn.x * lift, nn.y * lift, 1.0), nn, ln * (1.0 - 0.18 * absf(a) / amax), w, part, c[0], c[1], thick)


## A grazer's long fine head (the pack goat's), nostrils, mouth.
static func _fine_head(kit, head: Node3D, hs: float) -> void:
	CreatureLook._part(kit, "form:goat_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	for sd: float in [-1.0, 1.0]:
		var no = _paint(kit, "limb:5:1", head, Vector3(sd * 0.135, -0.36, -1.1) * hs, Vector3(0.05, 0.05, 0.03) * hs, "head", DARK)
		no.rotation = Vector3(0.5, 0, sd * 0.6)
		forms().call("_strap", kit, head, Vector3(sd * 0.185, -0.5, -1.02) * hs, Vector3(sd * 0.25, -0.34, -0.55) * hs, Vector3(sd, 0, 0), hs * 0.035, "head")


## A hunter's head: skull and snout in one, its jaw a little open, fangs, a dark nose, brows over lit eyes.
static func _hunter_head(kit, head: Node3D, hs: float, brow: int, brow_tip: int) -> void:
	var L := CreatureLook
	_drop(kit, ["head", "head#eye*"])
	L._part(kit, "form:wolf_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	L._part(kit, "form:wolf_jaw:10", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	L._part(kit, "ball:8", head, Vector3(0, -0.12, -1.28) * hs, Vector3(0.17, 0.13, 0.12) * hs, "head", L.SKIN)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var f := Vector3(sd * 0.72, 0.3, -0.62).normalized()
		var eye = L._part(kit, "eye:8", head, Vector3(sd * 0.29, 0.19, -0.42) * hs, Vector3.ONE * hs * 0.19, "head#eye" + s, L.EYE)
		eye.rotation = L._aim(f, Vector3.UP)
		_f(kit, head, Vector3(sd * 0.13, 0.17, -0.72) * hs, Vector3(sd * 0.42, 0.3, 1.0), Vector3(sd * 0.4, 1, 0), hs * 0.95, hs * 0.2, "head#brow" + s, brow, brow_tip, 0.45)
		for i in 3:   # (its teeth: a fang and two behind it, above; one below)
			var z := -1.14 + 0.17 * i
			var tooth = L._part(kit, "cone:4", head, Vector3(sd * (0.12 + 0.02 * i), -0.27 + 0.03 * i, z) * hs, Vector3(0.055, 0.17 if i == 0 else 0.09, 0.055) * hs, "head", L.HORN)
			tooth.rotation.x = PI
			tooth.mask = 1.0
		var low = L._part(kit, "cone:4", head, Vector3(sd * 0.085, -0.33, -1.03) * hs, Vector3(0.05, 0.13, 0.05) * hs, "head", L.HORN)
		low.mask = 1.0


## A tuft at each elbow, hock or both (`fore`, `hind`: [base, tip] or []).
static func _tufts(kit, legs: Array, ln: float, w: float, fore: Array, hind: Array) -> void:
	for l: Array in legs:
		var hip: Node3D = l[0]
		var front := hip.position.z < 0.0
		var c := fore if front else hind
		if c.is_empty():
			continue
		var id := "legs#%s%s" % ["F" if front else "H", "L" if hip.position.x < 0.0 else "R"]
		for i in 2:
			_f(kit, hip, Vector3(0, -ln * (0.5 + 0.32 * i), ln * 0.36), Vector3(0, -0.8, 0.62), Vector3.RIGHT, ln, w, id, c[0], c[1], 0.3)


## A tail of long feathers fanned from its root: `n` of them, `droop` how far down they hang (1 straight down).
static func _plume_tail(kit, tail: Node3D, n: int, ln: float, w: float, droop: float, spread: float, cols: Array) -> void:
	if tail == null:
		return
	for i in n:
		var u := (i - (n - 1) * 0.5) / maxf((n - 1) * 0.5, 1.0)
		var c: Array = cols[i % cols.size()]
		_f(kit, tail, Vector3(u * 0.03, -0.01 * absf(u), -0.05), Vector3(u * spread, 0.35 - droop - 0.12 * absf(u), 1.0 - droop * 0.55), Vector3(u * 0.7, 1, 0.3), ln * (1.0 - 0.22 * absf(u)), w, "tail", c[0], c[1], 0.16)


## A tail in one long curve: down and out, then up at its end (a hunter's whip), ringed in two colours.
static func _curl_tail(kit, tail: Node3D, ln: float, w: float, a: int, b: int, n := 9) -> Vector3:
	if tail == null:
		return Vector3.ZERO
	var p := Vector3(0, 0, -0.06)
	var step := ln / n
	for i in n:
		var t := (i + 0.5) / n
		var ang := lerpf(0.15, -0.9, minf(t * 2.4, 1.0)) if t < 0.42 else lerpf(-0.9, 1.75, (t - 0.42) / 0.58)
		var d := Vector3(0, sin(ang), cos(ang))
		var r := w * (1.0 - 0.45 * t)
		var q = _paint(kit, "limb:6:1", tail, p + d * step * 0.5, Vector3(r, step * 0.72, r), "tail", a if i % 2 else b)
		q.rotation = CreatureLook._aim(d, Vector3.RIGHT)
		p += d * step
	return p


## A point on the ellipsoid `c`, `r`: `t` along it (0 front, 1 rear), `a` round from its top; and the way out there.
static func _ell(c: Vector3, r: Vector3, t: float, a: float) -> Array:
	var z := lerpf(-0.94, 0.94, t)
	var q := sqrt(maxf(0.0, 1.0 - z * z))
	var u := Vector3(sin(a) * q, cos(a) * q, z)
	return [c + u * r, (u / r).normalized()]


## Plates set edge to edge over the ellipsoid `c`, `r`: rows along it, about `per` across at its middle; each [edge, middle].
static func _plates(kit, on: Node3D, c: Vector3, r: Vector3, rows: int, per: int, amax: float, th: float, part: String, cols: Array, sides := 6, grow := 1.12, kind := PAINT) -> void:
	for i in rows:
		var t := (i + 0.5) / rows
		var q := sqrt(maxf(0.05, 1.0 - pow(lerpf(-0.94, 0.94, t), 2.0)))
		var n := maxi(1, int(round(per * lerpf(0.5, 1.0, q)))) 
		for j in n:
			var a := lerpf(-amax, amax, (j + 0.5) / n)
			var s := _ell(c, r, t, a)
			var w := 2.0 * amax / n * q * lerpf(r.x, r.y, absf(sin(a))) * grow
			var ln := 1.88 / rows * r.z * grow * 1.05
			var p = CreatureLook._part(kit, "form:scute:%d" % sides, on, s[0], Vector3(w, th, ln), part, kind)
			p.rotation = CreatureLook._aim(s[1], Vector3.BACK)
			var cc: Array = cols[(i * 2 + j) % cols.size()]
			p.tone = cc[0] * STEP
			p.mask = cc[1] * STEP


## A mushroom from `at` along `dir`: `h` tall, its cap `w` wide; its stalk's colour, its cap's rim and top.
static func _shroom(kit, on: Node3D, at: Vector3, dir: Vector3, h: float, w: float, stalk: int, rim: int, top: int, part: String) -> void:
	var d := dir.normalized()
	var st = _paint(kit, "limb:5:1", on, at + d * h * 0.45, Vector3(w * 0.2, h * 0.5, w * 0.2), part, stalk)
	st.rotation = CreatureLook._aim(d, Vector3.BACK)
	var cp = _paint(kit, "form:mushcap:9", on, at + d * h * 0.94, Vector3(w, w * 0.8, w), part, rim, top)
	cp.rotation = CreatureLook._aim(d, Vector3.BACK)


static func _eyes(kit, head: Node3D, hs: float, at: Vector3, size: float, dir: Vector3) -> void:
	for sd: float in [-1.0, 1.0]:
		var e = CreatureLook._part(kit, "eye:10", head, Vector3(at.x * sd, at.y, at.z) * hs, Vector3.ONE * hs * size, "head#eye" + ("L" if sd < 0 else "R"), CreatureLook.EYE)
		e.rotation = CreatureLook._aim(Vector3(dir.x * sd, dir.y, dir.z).normalized(), Vector3.UP)


## A curved horn, a tusk, a scythe's blade: from `at` along `dir`, bowed toward `bow`.
static func _crescent(kit, on: Node3D, at: Vector3, dir: Vector3, bow: Vector3, ln: float, w: float, part: String, base := -1, tip := -1, curve := 1.0) -> void:
	var d := dir.normalized()
	var p = CreatureLook._part(kit, "form:crescent:7", on, at + d * ln * 0.46, Vector3(w, ln, ln * curve), part, CreatureLook.HORN if base < 0 else PAINT)
	p.rotation = CreatureLook._aim(d, -bow)
	p.mask = 0.6
	if base >= 0:
		p.tone = base * STEP
		p.mask = tip * STEP


## An insect's head: a wedge of a face, plated, lit eyes under brow plates, two jaws.
static func _bug_face(kit, head: Node3D, hs: float, brow: int, jaw: int, jaw_len := 0.5, eye := 0.22) -> void:
	_drop(kit, ["head", "head#eye*", "head#jaw*", "head#antenna*"])
	CreatureLook._part(kit, "form:bug_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	_eyes(kit, head, hs, Vector3(0.31, 0.16, -0.34), eye, Vector3(0.8, 0.3, -0.55))
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		_f(kit, head, Vector3(sd * 0.1, 0.1, -0.68) * hs, Vector3(sd * 0.42, 0.34, 1.0), Vector3(sd * 0.4, 1, 0), hs * 1.05, hs * 0.26, "head#brow" + s, brow, brow, 0.4)
		_f(kit, head, Vector3(sd * 0.3, -0.05, -0.1) * hs, Vector3(sd * 0.6, 0.0, 1.0), Vector3(sd, 0.4, 0), hs * 0.72, hs * 0.3, "head#cheek" + s, C2, brow, 0.35)
		_crescent(kit, head, Vector3(sd * 0.13, -0.24, -0.82) * hs, Vector3(sd * 0.35, -0.35, -1.0), Vector3(sd, 0, 0), hs * jaw_len, hs * 0.14, "head#jaw" + s, jaw, DARK)


## Two long feelers, a bulb at each one's end when `bulb` (a palette step) is given.
static func _feelers(kit, head: Node3D, hs: float, ln: float, col: int, dir := Vector3(0.3, 1.0, 0.1), bulb := -1) -> void:
	for sd: float in [-1.0, 1.0]:
		var d := Vector3(dir.x * sd, dir.y, dir.z).normalized()
		var at := Vector3(sd * 0.13, 0.32, -0.25) * hs
		_crescent(kit, head, at, d, Vector3(0, 0.2, -1), hs * ln, hs * 0.1, "head#antenna" + ("L" if sd < 0 else "R"), col, col, 0.9)
		if bulb >= 0:
			_paint(kit, "ball:7", head, at + d * hs * ln * 0.94, Vector3.ONE * hs * 0.24, "head#antenna" + ("L" if sd < 0 else "R"), bulb)


## Feathered wings on the kit's pivots (out along x, their trailing edge +z), as the owl's: flight feathers, two rows of
## coverts over them. cols: [flight a, flight b, tips, coverts, coverts' tips, top row].
static func _wings(kit, parts: Dictionary, span: float, chord: float, at: Vector3, cols: Array) -> void:
	for w: Array in parts["wings"]:
		var piv: Node3D = w[0]
		var sd := float(w[1])
		var id := "legs#wing" + ("L" if sd < 0 else "R")
		piv.position = Vector3(sd * at.x, at.y, at.z)
		var arm = _paint(kit, "limb:6:2", piv, Vector3(sd * span * 0.3, 0.0, 0.0), Vector3(0.09, span * 0.34, 0.07), id, cols[3])
		arm.rotation = CreatureLook._aim(Vector3(sd, 0, 0), Vector3.UP)
		for i in 11:
			var t := i / 10.0
			var a := lerpf(1.5, 0.1, pow(t, 1.35))
			_f(kit, piv, Vector3(sd * lerpf(0.04, span * 0.6, t), -0.012 + 0.003 * i, 0.02), Vector3(sd * cos(a), 0.0, sin(a)), Vector3.UP, chord * lerpf(0.85, 1.45, sin(t * 2.2)), chord * 0.27, id, cols[0] if i % 2 else cols[1], cols[2], 0.08)
		for i in 9:
			var t := i / 8.0
			var a := lerpf(1.5, 0.4, t)
			_f(kit, piv, Vector3(sd * lerpf(0.02, span * 0.6, t), 0.022, 0.0), Vector3(sd * cos(a), 0, sin(a)), Vector3.UP, chord * 0.62, chord * 0.27, id, cols[3], cols[4], 0.12)
		for i in 7:
			var t := i / 6.0
			var a := lerpf(1.5, 0.7, t)
			_f(kit, piv, Vector3(sd * lerpf(0.0, span * 0.54, t), 0.043, -0.03), Vector3(sd * cos(a), 0, sin(a)), Vector3.UP, chord * 0.36, chord * 0.24, id, cols[5], cols[3], 0.16)


## A bird's head and hooked beak, its eyes under brows.
static func _raptor_head(kit, head: Node3D, hs: float, beak := 1.0, brow := C3) -> void:
	var L := CreatureLook
	_drop(kit, ["head", "head#eye*", "head#tuft*"])
	L._part(kit, "form:bird_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	var bk = L._part(kit, "form:beak:8", head, Vector3(0, -0.02, -0.32) * hs, Vector3(1.0, 1.0, 1.0) * hs * beak, "head", L.CLAW)
	bk.mask = 1.0
	_eyes(kit, head, hs, Vector3(0.29, 0.1, -0.26), 0.2, Vector3(0.8, 0.15, -0.6))
	for sd: float in [-1.0, 1.0]:
		_f(kit, head, Vector3(sd * 0.14, 0.18, -0.46) * hs, Vector3(sd * 0.4, 0.25, 1.0), Vector3(sd * 0.6, 1, 0), hs * 0.75, hs * 0.18, "head#brow", brow, C2, 0.5)


# ------------------------------------------------------------------ the forest's grazers

## Cream, great ringed horns swept back over it, two pairs of gossamer fins behind them, a tail of long blue feathers.
static func _ibex(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#ear*", "tail*", "neck#mane*", "head#beard*"])
	_fine_head(kit, head, hs)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var face := Vector3(sd, 0.1, -0.1)
		_f(kit, head, Vector3(sd * 0.3, 0.2, 0.12) * hs, Vector3(sd * 0.75, 0.2, 1.0), face, hs * 1.0, hs * 0.34, "head#ear" + s, C2, C3, 0.2)
		# (the fins: from its withers, up and back)
		_f(kit, body, Vector3(sd * 0.06, b.y * 0.42, -b.z * 0.34), Vector3(sd * 0.42, 0.85, 0.75), face, 0.75, 0.27, "body#fin" + s, C4, LIT, 0.05)
		_f(kit, body, Vector3(sd * 0.08, b.y * 0.4, -b.z * 0.25), Vector3(sd * 0.5, 0.55, 1.0), face, 0.66, 0.22, "body#fin" + s, C4, C2, 0.05)
		_f(kit, body, Vector3(sd * 0.07, b.y * 0.42, -b.z * 0.14), Vector3(sd * 0.36, 0.42, 1.0), face, 0.6, 0.2, "body#fin" + s, C3, C2, 0.05)
	for i in 5:   # (its beard)
		_f(kit, head, Vector3((i % 3 - 1) * 0.07, -0.5, -0.75 + 0.1 * i) * hs, Vector3(0, -1, 0.25), Vector3.RIGHT, hs * 0.42, hs * 0.12, "head#beard", C2, C4, 0.3)
	_plume_tail(kit, parts["tail"], 9, 1.15, 0.15, 0.62, 0.24, [[C4, DARK], [C4, LIT], [C3, C2]])
	_tufts(kit, parts["legs"], 0.26, 0.09, [C3, C2], [C3, C2])


## Black wool under a mantle of moss hanging in shags, glowing mushrooms standing on it, great curled horns.
static func _moss_ram(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var bb := b * Vector3(1.22, 1.2, 1.12)
	_drop(kit, ["body#shroom*"])
	var hs: float = k["head"]
	for sd: float in [-1.0, 1.0]:   # (its horns: one great curl each, out and round beside its face)
		var p := Vector3(sd * 0.22, 0.38, 0.02) * hs
		for i in 13:
			var t := i / 12.0
			var a := lerpf(0.5, -5.6, t)
			var d := Vector3(sd * (0.42 - 0.12 * t), sin(a), cos(a)).normalized()
			var w := hs * lerpf(0.42, 0.09, t)
			var ln := hs * lerpf(0.34, 0.16, t)
			var h = CreatureLook._part(kit, "limb:7:1", parts["head"], p + d * ln * 0.5, Vector3(w, ln * 0.85, w), "horns#" + ("L" if sd < 0 else "R"), CreatureLook.HORN)
			h.rotation = CreatureLook._aim(d, Vector3(sd, 0, 0))
			h.mask = 0.35 + 0.4 * t
			p += d * ln
	_paint(kit, "ball:12", body, Vector3(0, b.y * 0.08, b.z * 0.04), Vector3(b.x * 1.1, b.y * 1.0, b.z * 1.04), "body#mantle", MOSS)
	_lap(kit, body, bb, 7, 8, 1.75, 0.42, 0.2, 0.2, "body#mantle", [[MOSS, MOSS], [C4, MOSS], [MOSS, C4]], 0.35, -0.12, 0.95)
	for i in 11:   # (its mushrooms: tall and thin, lit, in clumps)
		var q := _back(bb, fposmod(i * 0.37 + 0.12, 1.0) * 0.9, sin(i * 2.4) * 0.8)
		var h := 0.2 + 0.16 * fposmod(i * 0.62, 1.0)
		_shroom(kit, body, (q[0] as Vector3) - (q[1] as Vector3) * 0.04, (q[1] as Vector3) + Vector3(0, 0.7, 0), h, h * 0.5, C2, LIT, LIT, "body#shroom")
	for i in 14:   # (the shags hanging at its hem)
		var t := (i / 2 + 0.5) / 7.0
		var sd := -1.0 if i % 2 else 1.0
		var q := _back(bb, t, sd * 1.7)
		_f(kit, body, q[0], Vector3(sd * 0.12, -1.0, 0.25), Vector3(sd, 0, 0), 0.4, 0.17, "body#mantle", MOSS if i % 3 else C4, C1, 0.35)
	for i in 5:   # (its ruff)
		_f(kit, body, Vector3((i - 2) * 0.13, -b.y * 0.02, -b.z * 0.46), Vector3((i - 2) * 0.12, -1.0, -0.22), Vector3.FORWARD, 0.46, 0.17, "body#mantle", C2, C1, 0.35)


## A massive front under a mane of long orange plumes, dark plates on its shoulders, tusks curving up past its brow.
static func _plume_boar(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#eye*", "tail*"])
	L._part(kit, "form:boar_head:14", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	var disc = L._part(kit, "limb:8:1", head, Vector3(0, -0.3, -1.14) * hs, Vector3(0.44, 0.04, 0.38) * hs, "head", L.SKIN)
	disc.rotation.x = PI * 0.5
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var eye = L._part(kit, "eye:8", head, Vector3(sd * 0.36, 0.17, -0.32) * hs, Vector3.ONE * hs * 0.15, "head#eye" + s, L.EYE)
		eye.rotation = L._aim(Vector3(sd * 0.8, 0.25, -0.55).normalized(), Vector3.UP)
		_f(kit, head, Vector3(sd * 0.2, 0.2, -0.56) * hs, Vector3(sd * 0.45, 0.42, 1.0), Vector3(sd * 0.5, 1, 0), hs * 0.7, hs * 0.22, "head#brow" + s, C4, C3, 0.45)
		_f(kit, head, Vector3(sd * 0.36, 0.42, 0.12) * hs, Vector3(sd * 0.75, 0.7, 0.6), Vector3(sd * 0.8, 0.2, -0.6), hs * 0.62, hs * 0.34, "head#ear" + s, C1, C3, 0.2)
		# (its tusks: a great one curving out and up, a small one before it)
		for j in 2:
			var ln := hs * (1.25 if j == 0 else 0.6)
			var at := Vector3(sd * (0.27 - 0.04 * j), -0.36, -0.62 - 0.3 * j) * hs
			var d := Vector3(sd * 0.55, 0.62, -0.72).normalized()
			var tk = L._part(kit, "form:crescent:8", head, at + d * ln * 0.45, Vector3(ln * 0.17, ln, ln * 1.5), "horns#" + s, L.HORN)
			tk.rotation = L._aim(d, Vector3(-sd * 0.5, 0.5, 0.55))
			tk.mask = 1.0
		for i in 3:   # (cheek tufts)
			_f(kit, head, Vector3(sd * 0.42, -0.08 - 0.13 * i, 0.12) * hs, Vector3(sd * 0.55, -0.3 - 0.2 * i, 0.9), Vector3(sd, 0.2, -0.3), hs * 0.62, hs * 0.22, "head#cheek" + s, C1, C3, 0.3)
	# Its mane: plumes in three rows over its shoulders, long in the middle, shorter down its sides and to its rump.
	for r in 7:
		var t := r / 6.0
		for i in 5:
			var a := (i - 2) * 0.36
			var q := _back(b, t * 0.8, a)
			var ln := (1.15 - 0.5 * t) * (1.0 - 0.15 * absf(i - 2))
			_f(kit, body, (q[0] as Vector3) - Vector3(0, 0.05, 0), Vector3(sin(a) * 0.95, 1.0 - 0.35 * t, 1.0), Vector3(1.0 if i > 1 else -1.0, 0.35, -0.3), ln, 0.24, "body#mane", C3 if (i + r) % 3 else C4, C2 if (i + r) % 2 else C3, 0.2)
	_lap(kit, body, b * Vector3(1.08, 1.0, 1.0), 3, 2, 1.55, 0.6, 0.42, 0.06, "body#plate", [[C4, C3], [C4, C2]], 0.16, 0.05, 0.75)
	_plume_tail(kit, parts["tail"], 6, 0.85, 0.17, 0.5, 0.35, [[C4, LIT], [C3, C2]])
	_tufts(kit, parts["legs"], 0.32, 0.14, [C1, C3], [C1, C3])


## A slim neck held high, two small horns, and for antlers two sprays of petals swept back - long, spotted, orange.
static func _petal_deer(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "tail*"])
	_fine_head(kit, head, hs)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var face := Vector3(sd * 0.75, 0.7, -0.2)
		for q: Array in [[0.5, 1.0, 3.3, 0.72, C3, C2], [0.85, 0.72, 2.7, 0.6, C2, C3], [1.15, 0.42, 2.2, 0.5, C3, C4], [0.3, 1.35, 2.2, 0.42, C4, C2]]:
			_f(kit, head, Vector3(sd * 0.2, 0.32, 0.08) * hs, Vector3(sd * float(q[0]), float(q[1]) * 0.62, 1.15), face, hs * float(q[2]), hs * float(q[3]), "horns#petal" + s, q[4], q[5], 0.07)
		var hn = L._part(kit, "form:crescent:6", head, Vector3(sd * 0.17, 0.82, -0.02) * hs, Vector3(0.13, 1.05, 1.0) * hs, "horns#" + s, L.HORN)
		hn.rotation = L._aim(Vector3(sd * 0.22, 1.0, 0.25).normalized(), Vector3(0, 0, 1))
		hn.mask = 0.5
	_plume_tail(kit, parts["tail"], 7, 0.75, 0.13, 0.66, 0.25, [[C4, C3], [C3, C2]])
	_tufts(kit, parts["legs"], 0.22, 0.08, [C2, C3], [C2, C3])


## The glowing stag: antlers of light, many-tined, a pale coat with violet markings.
static func _selas(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "tail*"])
	_fine_head(kit, head, hs)
	for sd: float in [-1.0, 1.0]:
		var p := Vector3(sd * 0.2, 0.36, 0.05) * hs
		var d := Vector3(sd * 0.55, 0.8, 0.35).normalized()
		var side := "horns#antler" + ("L" if sd < 0 else "R")
		for i in 6:   # (the beam: out, back, then up and in at its end; a tine from each joint)
			var ln := hs * (0.62 - 0.03 * i)
			var r := hs * (0.15 - 0.018 * i)
			var bm = _paint(kit, "limb:6:1", head, p + d * ln * 0.5, Vector3(r, ln * 0.6, r), side, LIT)
			bm.rotation = CreatureLook._aim(d, Vector3.BACK)
			p += d * ln
			var td := (Vector3(sd * 0.15, 1.0, -0.75 + 0.22 * i)).normalized() if i % 2 == 0 else Vector3(sd * 0.95, 0.75, 0.15).normalized()
			_f(kit, head, p - td * hs * 0.04, td, Vector3(sd, 0, 0.4), hs * (0.95 - 0.08 * i), hs * 0.14, side, LIT, LIT, 0.8)
			d = (d + Vector3(sd * 0.1, 0.02 + 0.07 * i, 0.28 - 0.1 * i)).normalized()
	_plume_tail(kit, parts["tail"], 7, 0.75, 0.13, 0.7, 0.22, [[C4, C4], [C4, C3]])
	_tufts(kit, parts["legs"], 0.22, 0.08, [C2, C3], [C2, C3])


## A cat's body, striped, with a grazer's horns laid far back, a gossamer blade behind each, a whip of a ringed tail.
static func _tigrokeros(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "tail*"])
	_fine_head(kit, head, hs)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		_f(kit, head, Vector3(sd * 0.24, 0.32, 0.18) * hs, Vector3(sd * 0.45, 0.62, 1.0), Vector3(sd, 0.3, -0.2), hs * 2.5, hs * 0.55, "head#ear" + s, C4, C1, 0.07)
		_f(kit, head, Vector3(sd * 0.3, 0.2, 0.2) * hs, Vector3(sd * 0.7, 0.2, 1.0), Vector3(sd, 0.3, -0.2), hs * 1.3, hs * 0.4, "head#ear" + s, C3, C1, 0.12)
		for i in 4:   # (its cheeks' ruff)
			_f(kit, head, Vector3(sd * 0.33, -0.1 - 0.12 * i, 0.0) * hs, Vector3(sd * 0.55, -0.35 - 0.12 * i, 0.75), Vector3(sd, 0.2, -0.4), hs * 0.72, hs * 0.22, "head#cheek" + s, C1, C4, 0.3)
	for i in 7:
		_f(kit, body, _back(b, i / 7.0 * 0.6 - 0.12, 0.0)[0], Vector3(0, 0.55, 1.0), Vector3.RIGHT, 0.26 - 0.02 * i, 0.1, "body#mane", C2, C3, 0.3)
	var end := _curl_tail(kit, parts["tail"], 1.35, 0.11, C2, C1, 11)
	if parts["tail"] != null:
		_f(kit, parts["tail"], end, Vector3(0, 1, -0.7), Vector3.RIGHT, 0.3, 0.13, "tail", C2, C3, 0.5)
	_tufts(kit, parts["legs"], 0.24, 0.09, [C1, C3], [C1, C3])


# ------------------------------------------------------------------ the forest's hunters and small ones

## Low and long: a wedge of a head with lit eyes under a crown of blades laid back, a mane of indigo and blue plumes, a
## ringed tail curling up at its end.
static func _dusk_wolf(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["tail*"])
	_hunter_head(kit, head, hs, C4, C4)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var face := Vector3(sd, 0.5, -0.2)
		for q: Array in [[0.3, 0.75, 1.75, 0.34, C2, C3], [0.62, 0.48, 1.45, 0.32, C4, C2], [0.85, 0.12, 1.15, 0.3, C2, C4], [0.8, -0.3, 0.95, 0.28, C2, C3]]:
			_f(kit, head, Vector3(sd * 0.27, 0.16 + 0.12 * float(q[1]), 0.12) * hs, Vector3(sd * float(q[0]), float(q[1]), 1.0), face, hs * float(q[2]), hs * float(q[3]), "head#ear" + s, q[4], q[5], 0.22)
	for r in 9:
		var t := r / 8.0
		for i in 3:
			var a := (i - 1) * 0.42
			var q := _back(b, t * 0.78 - 0.1, a)
			var ln := lerpf(0.85, 0.38, t) * (1.0 if i == 1 else 0.8)
			_f(kit, body, (q[0] as Vector3) - Vector3(0, 0.04, 0), Vector3(sin(a) * 0.9, 0.95 - 0.35 * t, 1.0), Vector3(-1.0 if i == 0 else 1.0, 0.4, -0.2), ln, 0.14, "body#mane", C4, [LIT, C3, C4][(r + i) % 3] if i == 1 else C4, 0.2)
	var tail: Node3D = parts["tail"]
	_curl_tail(kit, tail, 1.5, 0.13, C4, C1, 11)
	if tail != null:
		for i in 3:
			_f(kit, tail, Vector3((i - 1) * 0.05, 0.03, 0), Vector3((i - 1) * 0.35, 0.12, 1.0), Vector3(0, 1, 0), 0.5, 0.12, "tail", C3, C2, 0.2)
	_tufts(kit, parts["legs"], 0.26, 0.1, [C2, C3], [C4, C3])


## Lean, long in the leg; ears like two great leaves - one side orange, spotted, the other blue-grey.
static func _leaf_hare(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#ear*", "tail*"])
	L._part(kit, "form:hare_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	L._part(kit, "ball:6", head, Vector3(0, -0.13, -0.9) * hs, Vector3(0.12, 0.08, 0.08) * hs, "head", L.SKIN)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var face := Vector3(sd * 0.7, 0.2, -0.75)
		_f(kit, head, Vector3(sd * 0.16, 0.3, 0.05) * hs, Vector3(sd * 0.36, 1.0, 0.62), face, hs * 2.5, hs * 0.6, "head#ear" + s, C3, C2, 0.09)
		_f(kit, head, Vector3(sd * 0.16, 0.3, 0.1) * hs, Vector3(sd * 0.36, 1.0, 0.66), face, hs * 2.62, hs * 0.74, "head#ear" + s, C4, C4, 0.06)
		for i in 2:
			_f(kit, head, Vector3(sd * 0.3, -0.06 - 0.14 * i, 0.05) * hs, Vector3(sd * 0.45, -0.3, 0.9), Vector3(sd, 0.2, 0), hs * 0.55, hs * 0.2, "head#cheek" + s, C2, C3, 0.3)
	if parts["tail"] != null:
		for i in 9:
			var a := TAU * i / 9.0
			_f(kit, parts["tail"], Vector3(0, 0.0, -0.05), Vector3(cos(a) * 0.55, 0.75 + sin(a) * 0.5, 0.8), Vector3(sin(a), 0, cos(a)), 0.24, 0.12, "tail", C2, C2 if i % 2 else C3, 0.5)
	for i in 5:
		_f(kit, body, _back(b, i / 5.0 * 0.5 - 0.1, 0.0)[0], Vector3(0, 0.4, 1.0), Vector3.RIGHT, 0.2, 0.08, "body#mane", C4, C3, 0.35)
	_tufts(kit, parts["legs"], 0.15, 0.06, [], [C2, C3])


# ------------------------------------------------------------------ the forest's armoured ones

## A high shell of indigo plates, each edged in cream, a cream rim, moss and mushrooms on its crown.
static func _tortoise(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var c := Vector3(0, b.y * 0.02, b.z * 0.03)
	var r := Vector3(b.x * 0.62, b.y * 0.86, b.z * 0.6)
	_paint(kit, "form:dome:18", body, c, r * 1.96, "body#shell", C2)
	_plates(kit, body, c, r, 5, 5, 1.42, 0.1, "body#shell", [[C2, C4]], 6, 1.2)
	for i in 18:   # (its rim: a ring of cream plates leaning out)
		var a := TAU * (i + 0.5) / 18.0
		var o := Vector3(sin(a), 0, cos(a))
		var p = _paint(kit, "form:scute:4", body, c + Vector3(o.x * r.x * 1.03, -b.y * 0.06, o.z * r.z * 1.03), Vector3(b.x * 0.26, 0.07, b.y * 0.36), "body#shell", C2, C3 if i % 2 else C2)
		p.rotation = CreatureLook._aim((o + Vector3(0, 0.45, 0)).normalized(), Vector3.UP)
	_paint(kit, "ball:9", body, c + Vector3(0, r.y * 0.86, 0), Vector3(r.x * 0.95, r.y * 0.36, r.z * 0.95), "body#moss", MOSS)
	for i in 7:
		var s := _ell(c, r, 0.36 + 0.055 * i, sin(i * 2.2) * 0.42)
		var h: float = [0.36, 0.2, 0.27, 0.17, 0.31, 0.2, 0.24][i]
		_shroom(kit, body, (s[0] as Vector3) - (s[1] as Vector3) * 0.02, (s[1] as Vector3) + Vector3(0, 1.2, 0), h, h * 1.05, C2, C2, C3 if i % 3 else C2, "body#shroom")
	_drop(kit, ["head", "head#eye*"])
	CreatureLook._part(kit, "form:bug_head:12", parts["head"], Vector3.ZERO, Vector3.ONE * hs, "head")
	_eyes(kit, parts["head"], hs, Vector3(0.3, 0.14, -0.4), 0.2, Vector3(0.85, 0.25, -0.5))
	for sd: float in [-1.0, 1.0]:
		_f(kit, parts["head"], Vector3(sd * 0.1, 0.12, -0.7) * hs, Vector3(sd * 0.4, 0.28, 1.0), Vector3(sd * 0.4, 1, 0), hs, hs * 0.26, "head#brow", C4, C2, 0.4)
	for l: Array in parts["legs"]:   # (plates down its legs)
		var hip: Node3D = l[0]
		var id := "legs#%s%s" % ["F" if hip.position.z < 0.0 else "H", "L" if hip.position.x < 0.0 else "R"]
		var sd := signf(hip.position.x)
		for i in 3:
			_f(kit, hip, Vector3(sd * 0.07, -0.04 - 0.1 * i, -0.04), Vector3(sd * 0.18, -1, -0.05), Vector3(sd, 0, -0.4), 0.17, 0.17, id, C4, C3 if i == 1 else C2, 0.3)


## Great leaf-shaped scales, green to coral at their tips, lapped from its brow to its tail's end; a pale bare face.
static func _pangolin(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#eye*"])
	CreatureLook._part(kit, "form:goat_head:12", head, Vector3(0, 0.02, 0) * hs, Vector3(0.95, 0.85, 1.05) * hs, "head").tone = 0.9
	_eyes(kit, head, hs, Vector3(0.33, 0.06, -0.32), 0.15, Vector3(0.88, 0.2, -0.4))
	_lap(kit, body, b * Vector3(1.1, 1.12, 1.05), 7, 6, 1.62, 0.52, 0.32, 0.2, "body#scale", [[C4, C4], [C4, C3], [C4, C2]], 0.16, -0.16, 0.94)
	for i in 5:
		var u := (i - 2) / 2.0
		_f(kit, head, Vector3(u * 0.3, 0.32 - 0.12 * absf(u), -0.05) * hs, Vector3(u * 0.4, 0.45, 1.0), Vector3(u * 0.6, 1, -0.2), hs * 1.2, hs * 0.5, "head#scale", C4, C3 if i % 2 else C4, 0.16)
	for r in 3:
		for i in 5:
			var a := (i - 2) * 0.55
			_f(kit, body, head.position.lerp(Vector3(0, b.y * 0.14, -b.z * 0.4), r / 2.0) + Vector3(sin(a), cos(a), 0) * lerpf(0.15, 0.3, r / 2.0), Vector3(sin(a) * 0.4, 0.1, 1.0), Vector3(sin(a), cos(a), -0.3), 0.42, 0.26, "neck#scale", C4, C3 if (i + r) % 2 else C4, 0.16)
	var tail: Node3D = parts["tail"]
	if tail != null:
		var tl := float(k["tail"])
		for r in 6:
			var t := r / 6.0
			for i in 5:
				var a := (i - 2) * 0.62
				var w := b.x * lerpf(0.34, 0.08, t)
				_f(kit, tail, Vector3(sin(a) * w, cos(a) * w * 0.7 - 0.12 * t, tl * 0.88 * t - 0.12), Vector3(sin(a) * 0.12, -0.12 + cos(a) * 0.12, 1.0), Vector3(sin(a), cos(a), 0), lerpf(0.42, 0.24, t), lerpf(0.28, 0.13, t), "tail", C4, C3 if (i + r) % 2 else C4, 0.16)


## Walls of stone-coloured plates, a row of spines down its back, blue orbs set in rings in its flanks, a horn like a
## tusk on its nose.
static func _hoplorhino(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	var c := Vector3(0, b.y * 0.04, b.z * 0.02)
	var r := Vector3(b.x * 0.54, b.y * 0.56, b.z * 0.56)
	_drop(kit, ["head", "head#eye*", "tail*"])
	_plates(kit, body, c, r, 5, 5, 1.7, 0.16, "body#plate", [[C4, C1], [C1, C3], [C4, C2]], 6, 1.06)
	for i in 6:   # (its spines: a great one at its middle)
		var t := (i + 0.5) / 6.0
		for sd: float in ([0.0] if i % 2 == 0 else [-0.42, 0.42]):
			var s := _ell(c, r, t * 0.92 + 0.02, sd)
			var h := 0.3 + 0.3 * sin(PI * (0.2 + 0.7 * t))
			var n: Vector3 = s[1]
			var cn = L._part(kit, "form:crescent:6", body, (s[0] as Vector3) + (n + Vector3(0, 0, 0.45)).normalized() * h * 0.42, Vector3(h * 0.42, h * 1.15, h * 1.6), "body#spine", L.HORN)
			cn.rotation = L._aim((n + Vector3(0, 0, 0.45)).normalized(), Vector3.BACK)
			cn.mask = 0.4
	for sd: float in [-1.0, 1.0]:
		for q: Array in [[0.7, 1.25, 0.36], [0.24, 1.5, 0.26]]:
			var s := _ell(c, r, q[0], sd * float(q[1]))
			var n: Vector3 = s[1]
			var ring = _paint(kit, "form:scute:12", body, (s[0] as Vector3) + n * 0.05, Vector3(q[2] * 1.4, 0.16, q[2] * 1.4), "body#orb", C2, C4)
			ring.rotation = L._aim(n, Vector3.BACK)
			_paint(kit, "ball:12", body, (s[0] as Vector3) + n * 0.12, Vector3.ONE * float(q[2]), "body#orb", LIT)
	L._part(kit, "form:boar_head:14", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	_eyes(kit, head, hs, Vector3(0.36, 0.14, -0.36), 0.14, Vector3(0.8, 0.25, -0.55))
	_crescent(kit, head, Vector3(0, -0.08, -0.98) * hs, Vector3(0, 0.95, -0.5), Vector3(0, 0, -1), hs * 1.5, hs * 0.34, "horns#nose")
	_crescent(kit, head, Vector3(0, 0.12, -0.62) * hs, Vector3(0, 1.0, -0.2), Vector3(0, 0, -1), hs * 0.6, hs * 0.22, "horns#nose")
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		for q: Array in [[0.2, 0.22, -0.5, 0.35, 0.45, 0.8, 0.42], [0.42, 0.2, -0.05, 0.6, 0.6, 1.0, 0.42], [0.48, -0.1, -0.1, 0.8, 0.0, 0.9, 0.38]]:
			_f(kit, head, Vector3(sd * float(q[0]), q[1], q[2]) * hs, Vector3(sd * float(q[3]), q[4], 1.0), Vector3(sd * 0.7, 0.8, -0.1), hs * float(q[5]), hs * float(q[6]), "head#plate" + s, C3, C4, 0.3)
	_plume_tail(kit, parts["tail"], 3, 0.5, 0.2, 0.5, 0.2, [[C4, C2]])
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var sd := signf(hip.position.x)
		var id := "legs#%s%s" % ["F" if hip.position.z < 0.0 else "H", "L" if hip.position.x < 0.0 else "R"]
		for i in 2:
			_f(kit, hip, Vector3(sd * 0.13, 0.05 - 0.26 * i, 0.0), Vector3(sd * 0.1, -1, 0), Vector3(sd, 0, -0.35), 0.38, 0.34, id, C1 if i else C4, C2, 0.3)


## Teal under a rust-coloured warty back; stalks on it, each holding up a bubble.
static func _bubble_toad(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_drop(kit, ["head#bubble", "head#antenna*", "head#ear*"])
	_paint(kit, "ball:12", parts["head"], Vector3(0, -0.36, -0.22) * hs, Vector3(0.82, 0.56, 0.74) * hs, "head#bubble", C2, LIT)
	for i in 8:
		var s := _back(b, 0.2 + 0.1 * i, sin(i * 2.4) * 0.75)
		var d := ((s[1] as Vector3) + Vector3(0, 0.6, 0.35)).normalized()
		var h := 0.1 + 0.1 * fposmod(i * 0.62, 1.0)
		_crescent(kit, body, (s[0] as Vector3) - d * 0.03, d, Vector3(0, 0, -1), h + 0.08, 0.07, "body#stalk", C4, C3, 0.6)
		var r := 0.13 + 0.13 * fposmod(i * 0.38 + 0.3, 1.0)
		_paint(kit, "ball:12", body, (s[0] as Vector3) + d * (h + r * 0.45), Vector3.ONE * r, "body#bubble", LIT, C2 if i % 3 == 0 else LIT)
	for i in 12:
		var s := _back(b, fposmod(i * 0.29, 1.0), sin(i * 1.7) * 1.1)
		_paint(kit, "ball:6", body, s[0], Vector3(0.09, 0.07, 0.09), "body#wart", C3, C4)


## A long neck and an otter's face on a slug's body with a rippling skirt; from its back a great fan, violet to light.
static func _fan_slug(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#eye*"])
	CreatureLook._part(kit, "form:slug_neck:12", body, Vector3(0, 0, 0.02), Vector3(1, 1, 1), "body")
	CreatureLook._part(kit, "form:hare_head:12", head, Vector3.ZERO, Vector3(0.95, 0.85, 1.15) * hs, "head")
	CreatureLook._part(kit, "ball:6", head, Vector3(0, -0.1, -1.04) * hs, Vector3(0.16, 0.1, 0.08) * hs, "head", CreatureLook.SKIN)
	_eyes(kit, head, hs, Vector3(0.31, 0.12, -0.38), 0.17, Vector3(0.85, 0.2, -0.5))
	for sd: float in [-1.0, 1.0]:
		_f(kit, head, Vector3(sd * 0.28, 0.18, 0.05) * hs, Vector3(sd * 0.7, 0.35, 0.8), Vector3(sd * 0.3, 1, 0), hs * 0.45, hs * 0.22, "head#ear", C3, C2, 0.3)
		for i in 9:   # (its skirt)
			var t := i / 8.0
			_f(kit, body, Vector3(sd * b.x * 0.3, -b.y * 0.34, lerpf(-0.42, 0.46, t) * b.z), Vector3(sd, -0.18, 0.5), Vector3(0, 1, 0), 0.3 + 0.12 * sin(PI * t), 0.3, "body#skirt", C1, C3 if i % 2 else C2, 0.2)
	var foot := Vector3(0, -b.y * 0.12, b.z * 0.08)
	for i in 6:   # (the fan's stem: a sheaf opening upward)
		var a := (i - 2.5) * 0.2
		_f(kit, body, foot, Vector3(sin(a), 1.0, 0.1), Vector3(0, 0.1, -1), 0.72, 0.2, "body#fan", C2, C3, 0.3)
	for ring in 2:
		var n := 11 - ring * 2
		for i in n:
			var u := (i - (n - 1) * 0.5) / ((n - 1) * 0.5)
			var a := u * 1.35
			_f(kit, body, foot + Vector3(sin(a) * 0.12, 0.42 + 0.05 * cos(a), 0.05 * ring), Vector3(sin(a) * 1.1, cos(a) * 0.95 + 0.12, 0.3 - 0.75 * ring), Vector3(0, 0.3, -1), 0.95 - 0.12 * ring, 0.36, "body#fan", C4, LIT if (i + ring) % 2 else C4, 0.08)


## Cream-headed, a crest of gold plumes laid back, indigo and blue in its wings, feathered thighs over great talons.
static func _eagle(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["legs#wing*", "tail*"])
	_raptor_head(kit, head, hs)
	for r in 3:
		for i in 5:
			var u := (i - 2) / 2.0
			_f(kit, head, Vector3(u * 0.3, 0.32 - 0.1 * absf(u) - 0.05 * r, -0.12 + 0.2 * r) * hs, Vector3(u * 0.5, 0.42 - 0.2 * r, 1.0), Vector3(u * 0.7, 1, -0.2), hs * (1.05 - 0.12 * absf(u)), hs * 0.25, "head#crest", C2 if (i + r) % 2 else C3, C3 if (i + r) % 2 else C2, 0.2)
	for i in 14:   # (its hackles, round its neck; its breast)
		var a := TAU * i / 14.0
		var o := Vector3(sin(a), 0, -cos(a))
		_f(kit, body, Vector3(o.x * b.x * 0.3, b.y * 0.22 + 0.06 * o.z, -b.z * 0.34 + o.z * 0.08), Vector3(o.x * 0.5, -0.75, 0.55 - 0.3 * o.z), Vector3(o.x, 0.3, o.z), 0.32, 0.14, "body#hackle", C2, C3, 0.2)
	_lap(kit, body, b * Vector3(1.04, 1.04, 1.0), 5, 5, 1.5, 0.3, 0.17, 0.05, "body#mantle", [[C1, C2], [C1, C3]], 0.16)
	_wings(kit, parts, float(k["wings"]) * 0.66, 0.52, Vector3(b.x * 0.34, b.y * 0.24, -b.z * 0.16), [C4, C4, DARK, C1, C2, C3])
	if parts["tail"] != null:
		for i in 7:
			var u := (i - 3) / 3.0
			_f(kit, parts["tail"], Vector3(u * 0.06, 0.004 * i, -0.1), Vector3(u * 0.42, -0.12, 1.0), Vector3(0, 1, 0.1), 0.72 - 0.08 * absf(u), 0.15, "tail", C4 if i % 2 else C1, DARK if i % 2 else C2, 0.08)
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var id := "legs#HL" if hip.position.x < 0.0 else "legs#HR"
		for i in 7:
			var a := TAU * i / 7.0
			var o := Vector3(sin(a), 0, cos(a))
			_f(kit, hip, Vector3(0, -0.02, 0) + o * 0.06, Vector3(o.x * 0.12, -1, o.z * 0.12), o, 0.3, 0.13, id, C1 if i % 2 else C3, C2, 0.2)


## A running hunter on two legs: a bird's hooked face under a crown of blades, a long neck, small clawed arms, its wings
## laid back over it in gold and blue plumes with its tail's.
static func _harpyx(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["legs#wing*", "tail*"])
	_raptor_head(kit, head, hs, 1.25, C4)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		for q: Array in [[0.12, 0.75, 1.9, 0.34, C1, C4], [0.36, 0.5, 1.6, 0.34, C4, C3], [0.55, 0.22, 1.25, 0.3, C1, C2], [0.6, -0.1, 0.95, 0.26, C3, C2]]:
			_f(kit, head, Vector3(sd * 0.22, 0.1 + 0.22 * float(q[1]), 0.05) * hs, Vector3(sd * float(q[0]), float(q[1]), 1.0), Vector3(sd, 0.4, 0), hs * float(q[2]), hs * float(q[3]), "head#crest" + s, q[4], q[5], 0.2)
		var at := Vector3(sd * b.x * 0.3, -b.y * 0.12, -b.z * 0.36)   # (its arm: down and forward, three claws)
		var el := at + Vector3(sd * 0.06, -0.24, 0.05)
		var hand := el + Vector3(0, -0.06, -0.22)
		for q: Array in [[at, el, 0.085], [el, hand, 0.06]]:
			var p = _paint(kit, "limb:6:1", body, ((q[0] as Vector3) + (q[1] as Vector3)) * 0.5, Vector3(q[2], (q[0] as Vector3).distance_to(q[1]) * 0.62, q[2]), "legs#arm" + s, C1)
			p.rotation = CreatureLook._aim(((q[1] as Vector3) - (q[0] as Vector3)).normalized(), Vector3.RIGHT)
		for i in 3:
			_crescent(kit, body, hand, Vector3((i - 1) * 0.35, -0.55, -1.0), Vector3(0, 1, 0), 0.14, 0.035, "legs#arm" + s, DARK, DARK)
	for i in 8:
		var t := i / 7.0
		_f(kit, body, head.position.lerp(Vector3(0, b.y * 0.42, -b.z * 0.3), t) + Vector3(0, hs * 0.25 * (1.0 - t), hs * 0.42 * (1.0 - t)), Vector3(0, 0.7, 1.0), Vector3.RIGHT, 0.3, 0.12, "neck#mane", C4, C3 if i % 2 else C1, 0.25)
	_lap(kit, body, b * Vector3(1.04, 1.04, 1.0), 5, 5, 1.4, 0.34, 0.17, 0.12, "body#mantle", [[C1, C1], [C1, C4]], 0.16)
	_wings(kit, parts, float(k["wings"]) * 0.6, 0.55, Vector3(b.x * 0.36, b.y * 0.26, -b.z * 0.18), [C3, C2, C4, C1, C3, C4])
	if parts["tail"] != null:
		for r in 2:
			for i in 7:
				var u := (i - 3) / 3.0
				_f(kit, parts["tail"], Vector3(u * 0.06, 0.03 * r, -0.12), Vector3(u * 0.5, 0.12 + 0.28 * r, 1.0), Vector3(0, 1, -0.1), (1.0 - 0.12 * absf(u)) * (1.0 - 0.3 * r), 0.17, "tail", [C3, C1, C2][(i + r) % 3], [C2, C3, C4][(i + r) % 3], 0.08)
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var id := "legs#HL" if hip.position.x < 0.0 else "legs#HR"
		for i in 7:
			var a := TAU * i / 7.0
			var o := Vector3(sin(a), 0, cos(a))
			_f(kit, hip, o * 0.07, Vector3(o.x * 0.1, -1, o.z * 0.1), o, 0.4, 0.15, id, C1, C3 if i % 2 else C1, 0.2)


## A bell of violet glass, an orange frill hanging in folds under its rim, a lit heart in it.
static func _sky_jelly(kit, body: Node3D, _parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	for r in 2:
		var n := 16 - r * 4
		for i in n:
			var a := TAU * (i + 0.5 * r) / n
			var o := Vector3(cos(a), 0, sin(a))
			_f(kit, body, Vector3(o.x * b.x, 0, o.z * b.z) * (0.44 - 0.15 * r) + Vector3(0, -b.y * 0.14, 0), Vector3(o.x * (0.5 - 0.3 * r), -1.0, o.z * (0.5 - 0.3 * r)), o, 0.3 + 0.2 * r, 0.3, "body#skirt", C3, C2 if i % 2 else C4, 0.1)
	_paint(kit, "ball:9", body, Vector3(0, -b.y * 0.3, 0), Vector3(0.36, 0.5, 0.36), "body#heart", C3, LIT)


# ------------------------------------------------------------------ the forest's insects

## Held upright on four legs, a broad face with great eyes, two folded scythes before it, veils of wings laid back.
static func _mantis(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_bug_face(kit, head, hs, C1, C3, 0.34, 0.42)
	_feelers(kit, head, hs, 2.2, C1, Vector3(0.28, 1.0, 0.15))
	var y0 := b.y * 0.2 + float(k["neck"]) * 0.42
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		var at := Vector3(sd * b.x * 0.2, y0, -b.z * 0.52)
		var el := at + Vector3(sd * 0.12, -0.06, -0.34)
		var wr := el + Vector3(sd * 0.03, 0.3, -0.16)
		for q: Array in [[at, el, 0.11], [el, wr, 0.095]]:
			var p = _paint(kit, "limb:6:1", body, ((q[0] as Vector3) + (q[1] as Vector3)) * 0.5, Vector3(q[2], (q[0] as Vector3).distance_to(q[1]) * 0.6, q[2]), "legs#arm" + s, C1, C2)
			p.rotation = CreatureLook._aim(((q[1] as Vector3) - (q[0] as Vector3)).normalized(), Vector3.RIGHT)
		_crescent(kit, body, wr, Vector3(-sd * 0.05, -1.0, -0.28), Vector3(0, 0, -1), 0.95, 0.12, "legs#arm" + s, C2, C3, 1.1)
		for i in 4:   # (its barbs)
			_f(kit, body, el.lerp(wr, i / 4.0), Vector3(sd * 0.1, -0.3, -1.0), Vector3(sd, 0, 0), 0.1, 0.04, "legs#arm" + s, C2, DARK, 0.6)
		for q: Array in [[0.2, 0.75, 1.15, 0.34, C4, LIT], [0.42, 0.4, 1.2, 0.36, LIT, C4], [0.5, 0.12, 1.15, 0.34, C3, C2], [0.3, 0.02, 1.0, 0.3, C2, C3]]:
			_f(kit, body, Vector3(sd * b.x * 0.16, b.y * 0.36, -b.z * 0.2), Vector3(sd * float(q[0]), float(q[1]), 1.0), Vector3(sd * 0.5, 1, -0.3), float(q[2]), float(q[3]), "body#veil" + s, q[4], q[5], 0.03)
	for i in 6:   # (plates down its breast)
		var t := i / 5.0
		_f(kit, body, Vector3(0, lerpf(y0 + 0.3, -b.y * 0.1, t), lerpf(-b.z * 0.62, -b.z * 0.48, t)), Vector3(0, -1, -0.12), Vector3.FORWARD, 0.24, 0.2, "body#breast", C2, C1, 0.3)


## A beetle's dome in two wing cases: plates over it, a seam between them.
static func _wing_cases(kit, body: Node3D, b: Vector3, cols: Array, base: int, rows: int, per: int, grow := 1.1) -> Array:
	var c := Vector3(0, b.y * 0.06, b.z * 0.1)
	var r := Vector3(b.x * 0.56, b.y * 0.72, b.z * 0.52)
	_paint(kit, "form:dome:16", body, c, r * 1.97, "body#shell", base)
	_plates(kit, body, c, r, rows, per, 1.5, 0.05, "body#shell", cols, 6, grow)
	return [c, r]


## A collar of plates over its shoulders.
static func _collar(kit, body: Node3D, b: Vector3, cols: Array) -> void:
	for r in 2:
		for i in 5:
			var a := (i - 2) * 0.55
			_f(kit, body, Vector3(sin(a) * b.x * 0.36, b.y * 0.02 + cos(a) * b.y * 0.36, -b.z * (0.54 - 0.12 * r)), Vector3(sin(a) * 0.6, 0.35 + 0.2 * cos(a), 1.0), Vector3(sin(a), cos(a), -0.2), b.z * 0.36, b.x * 0.38, "body#collar", cols[(i + r) % cols.size()][0], cols[(i + r) % cols.size()][1], 0.25)


## Each leg jointed in cream: a plate on its thigh, a spur at its knee.
static func _leg_plates(kit, legs: Array, k: Dictionary, base: int, tip: int) -> void:
	var th := (float(k["leg_len"]) + (k["body"] as Vector3).y * 0.35) * 0.55
	for l: Array in legs:
		var hip: Node3D = l[0]
		var sd := float(l[3])
		if sd == 0.0:
			sd = signf(hip.position.x)
		_f(kit, hip, Vector3(sd * 0.02, 0.02, 0), Vector3(0, -1, 0), Vector3(sd, 0, 0), th * 1.1, float(k["leg_w"]) * 2.4, "legs#plate", base, tip, 0.6)
		_f(kit, hip, Vector3(sd * 0.02, -th * 0.86, 0), Vector3(sd * 0.9, 0.5, 0), Vector3(0, 0, 1), th * 0.62, float(k["leg_w"]) * 0.9, "legs#plate", tip, DARK, 0.9)


## Cream wing cases painted in blue, two great curved horns from its brow.
static func _scarab(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_wing_cases(kit, body, b, [[C2, C4], [C2, C2], [C2, C4], [C1, C2]], C2, 5, 6)
	_collar(kit, body, b, [[C3, C2], [C1, C3]])
	_bug_face(kit, parts["head"], hs, C3, C2)
	for sd: float in [-1.0, 1.0]:
		_crescent(kit, parts["head"], Vector3(sd * 0.24, 0.24, -0.4) * hs, Vector3(sd * 0.3, 1.0, -0.25), Vector3(sd * 0.3, 0, -1), hs * 2.5, hs * 0.42, "horns#" + ("L" if sd < 0 else "R"), C3, C2, 1.25)
	_leg_plates(kit, parts["legs"], k, C2, C1)


## Blue lacquer, a tall forked horn from its brow and a longer one from its nose sweeping up to meet it.
static func _rhinobeetle(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_wing_cases(kit, body, b, [[C3, C4], [C4, C4], [C3, C4]], C1, 4, 4, 1.2)
	_collar(kit, body, b, [[C3, C4], [C2, C3]])
	_bug_face(kit, head, hs, C3, C1)
	_crescent(kit, head, Vector3(0, -0.02, -0.82) * hs, Vector3(0, 0.62, -1.0), Vector3(0, -0.6, -1), hs * 2.3, hs * 0.4, "horns#nose", C1, C3, 1.6)
	_crescent(kit, head, Vector3(0, 0.3, -0.1) * hs, Vector3(0, 1.0, 0.1), Vector3(0, 0, 1), hs * 1.9, hs * 0.44, "horns#brow", C3, C4, 1.5)
	for sd: float in [-1.0, 1.0]:
		_crescent(kit, head, Vector3(sd * 0.26, 0.22, 0.0) * hs, Vector3(sd * 0.7, 0.8, 0.5), Vector3(sd, 0, 0), hs * 1.0, hs * 0.26, "horns#" + ("L" if sd < 0 else "R"), C3, C4)
	_leg_plates(kit, parts["legs"], k, C3, C2)


## Bands of cracked stone armour, moss along its top, red mushrooms on it, short curved horns.
static func _pillbug(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var c := Vector3(0, b.y * 0.0, b.z * 0.04)
	var r := Vector3(b.x * 0.56, b.y * 0.68, b.z * 0.56)
	_paint(kit, "form:dome:14", body, c, r * 1.9, "body#shell", DARK)
	_plates(kit, body, c, r, 7, 5, 1.62, 0.1, "body#shell", [[C1, C4], [C4, C1], [C1, C1], [C4, C4]], 5, 1.08)
	for i in 5:
		var s := _ell(c, r, 0.24 + 0.13 * i, sin(i * 2.0) * 0.25)
		_paint(kit, "ball:7", body, s[0], Vector3(b.x * 0.42, 0.16, b.z * 0.2), "body#moss", MOSS)
	for i in 8:
		var s := _ell(c, r, 0.2 + 0.085 * i, sin(i * 2.4) * 0.6)
		var h := 0.17 + 0.17 * fposmod(i * 0.62, 1.0)
		_shroom(kit, body, (s[0] as Vector3), (s[1] as Vector3) + Vector3(0, 1.3, 0), h, h * 1.15, C2, C2, C3, "body#shroom")
	_bug_face(kit, parts["head"], hs, C4, C2)
	for sd: float in [-1.0, 1.0]:
		_crescent(kit, parts["head"], Vector3(sd * 0.26, 0.24, -0.25) * hs, Vector3(sd * 0.5, 1.0, -0.2), Vector3(sd * 0.5, 0, 1), hs * 1.2, hs * 0.28, "horns#" + ("L" if sd < 0 else "R"), C1, LIT)
	_collar(kit, body, b, [[C4, C1], [C1, C4]])
	_leg_plates(kit, parts["legs"], k, C2, C1)


## Bark-brown, its back a heap of great green leaves, twigs for antlers.
static func _leafbug(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_bug_face(kit, head, hs, C1, C2)
	for r in 5:
		var t := r / 4.0
		for i in 4 + r % 2:
			var n := 4 + r % 2
			var a := lerpf(-1.25, 1.25, (i + 0.5) / n)
			var q := _back(b, t * 0.8 - 0.08, a)
			_f(kit, body, (q[0] as Vector3) - (q[1] as Vector3) * 0.03, Vector3(sin(a) * 0.55, 0.62 * cos(a) - 0.1, 1.0), Vector3(sin(a), cos(a), -0.4), 0.85 - 0.18 * t, 0.36, "body#leaf", C4, C3 if (i + r) % 2 else C4, 0.05)
	for sd: float in [-1.0, 1.0]:
		var p := Vector3(sd * 0.18, 0.28, -0.25) * hs
		var d := Vector3(sd * 0.35, 1.0, -0.1).normalized()
		for i in 3:
			_crescent(kit, head, p, d, Vector3(sd, 0, 0), hs * 0.75, hs * 0.16, "head#antenna", C1, C2)
			p += d * hs * 0.62
			_f(kit, head, p, Vector3(sd * (0.9 - 0.5 * (i % 2) * 2.0), 0.7, 0.3), Vector3(0, 0, 1), hs * 0.42, hs * 0.1, "head#antenna", C2, C3 if i == 2 else C2, 0.7)
			d = (d + Vector3(-sd * 0.25, 0, 0.1)).normalized()
	_leg_plates(kit, parts["legs"], k, C1, C2)


## Six legs drawn up under a flying one.
static func _dangling(kit, body: Node3D, b: Vector3, w: float, base: int, tip: int) -> void:
	for sd: float in [-1.0, 1.0]:
		for i in 3:
			var at := Vector3(sd * b.x * 0.26, -b.y * 0.3, b.z * (-0.3 + 0.15 * i))
			var kn := at + Vector3(sd * 0.12, -0.12, -0.08 + 0.05 * i)
			_crescent(kit, body, at, kn - at, Vector3(sd, 0.4, 0), at.distance_to(kn) * 1.2, w, "legs#dangle", base, base)
			_crescent(kit, body, kn, Vector3(-sd * 0.15, -1.0, 0.25), Vector3(sd, 0, 0), 0.24, w * 0.8, "legs#dangle", base, tip)


## Furred, a pale face, and wings painted like a peacock's: orange, cream, a ring of blue.
static func _moth(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_drop(kit, ["tail*", "legs#wing*"])
	_bug_face(kit, parts["head"], hs, C4, C2, 0.25, 0.28)
	_feelers(kit, parts["head"], hs, 1.3, C4, Vector3(0.5, 1.0, -0.3))
	for i in 22:
		var a := TAU * i * 0.382
		var o := Vector3(sin(a), cos(a), 0)
		_f(kit, body, Vector3(o.x * b.x * 0.34, o.y * b.y * 0.34, -b.z * (0.44 - 0.022 * i)), o * 0.55 + Vector3(0, -0.15, 1.0), o, 0.26, 0.12, "body#fur", C2, C2 if i % 3 else C1, 0.35)
	for i in 4:
		_f(kit, body, Vector3(0, -b.y * 0.02 * i, b.z * (0.0 + 0.12 * i)), Vector3((i % 2 - 0.5) * 0.3, -0.3, 1.0), Vector3.UP, 0.5, 0.2, "body#fur", C4, C3, 0.3)
	_dangling(kit, body, b, 0.04, C4, DARK)
	var span := float(k["wings"])
	for w: Array in parts["wings"]:
		var piv: Node3D = w[0]
		var sd := float(w[1])
		var id := "legs#wing" + ("L" if sd < 0 else "R")
		for q: Array in [[0.55, 1.0, 0.6, C4, C4, -0.012], [0.45, 0.92, 0.5, C1, C1, 0.0], [0.02, 0.95, 0.5, C4, C4, -0.02], [0.0, 0.84, 0.42, C1, C2, 0.006], [-0.55, 0.68, 0.42, C4, C4, -0.03], [-0.55, 0.58, 0.34, C1, C2, -0.012]]:
			var a := float(q[0])
			_f(kit, piv, Vector3(sd * 0.04, float(q[5]), 0.0), Vector3(sd * cos(a * 0.9), 0, -sin(a) * 0.85), Vector3.UP, span * float(q[1]) * 0.72, span * float(q[2]) * 0.62, id, q[3], q[4], 0.02)
		for q: Array in [[0.3, 0.58, 0.26], [-0.45, 0.42, 0.2]]:   # (their eyes)
			var at := Vector3(sd * cos(float(q[0]) * 0.9), 0, -sin(float(q[0])) * 0.85) * span * float(q[1])
			for j in 3:
				var disc = _paint(kit, "limb:10:1", piv, at + Vector3(0, 0.004, 0), Vector3(1.0 - 0.3 * j, 0.0, 1.0 - 0.3 * j) * span * float(q[2]) + Vector3(0, 0.016 + 0.005 * j, 0), id, [C2, C3, DARK][j])
				disc.tone = [C2, C3, DARK][j] * STEP


## A lantern for a tail, lit amber; long clear wings, feelers with lit bulbs.
static func _firefly(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_drop(kit, ["tail*"])
	_bug_face(kit, parts["head"], hs, C1, C2, 0.25, 0.3)
	_feelers(kit, parts["head"], hs, 1.7, C2, Vector3(0.55, 1.0, -0.35), C2)
	_feelers(kit, parts["head"], hs, 1.2, C2, Vector3(0.9, 0.55, -0.4), C2)
	var lamp = L._part(kit, "ball:12", body, Vector3(0, -b.y * 0.24, b.z * 0.5), Vector3(b.x * 1.15, b.y * 1.05, b.z * 0.72), "body#lamp", L.GLOWCAP)
	lamp.mask = 1.0
	lamp.rotation.x = 0.35
	for i in 5:
		_f(kit, body, Vector3((i - 2) * 0.07, b.y * 0.3 - 0.02 * absi(i - 2), b.z * 0.05), Vector3((i - 2) * 0.22, -0.12, 1.0), Vector3((i - 2) * 0.3, 1, 0), 0.4, 0.14, "body#case", C1, C4 if i % 2 else C2, 0.2)
	_dangling(kit, body, b, 0.035, C2, C1)
	for sd: float in [-1.0, 1.0]:
		for q: Array in [[0.65, 0.95, 1.1, 0.3, C4], [0.9, 0.55, 0.95, 0.28, LIT], [0.75, 0.15, 0.8, 0.24, C2]]:
			_f(kit, body, Vector3(sd * b.x * 0.2, b.y * 0.34, -b.z * 0.12), Vector3(sd * float(q[0]), float(q[1]), 0.75), Vector3(sd * 0.3, 0.6, -1), float(q[2]), float(q[3]), "legs#wing" + ("L" if sd < 0 else "R"), LIT, q[4], 0.025)


## Two great eyes, a painted abdomen, banded legs, furred.
static func _spider(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_bug_face(kit, parts["head"], hs, C3, C3, 0.6, 0.42)
	_feelers(kit, parts["head"], hs, 1.0, C4, Vector3(0.55, 1.0, 0.1))
	var c := Vector3(0, b.y * 0.13, b.z * 0.29)
	var r := Vector3(b.x * 0.54, b.y * 0.58, b.z * 0.33)
	_plates(kit, body, c, r, 4, 6, 1.75, 0.06, "body#plate", [[C2, C4], [C2, C2], [C4, C2], [C2, C4], [C3, C2]], 6, 1.12)
	for i in 14:
		var s := _ell(c, r, 0.35 + 0.045 * i, sin(i * 2.4) * 1.1)
		_f(kit, body, s[0], (s[1] as Vector3) * 0.5 + Vector3(0, 0, 1), s[1], 0.26, 0.08, "body#fur", C3, C4, 0.4)
	_collar(kit, body, b * Vector3(0.7, 0.8, 0.8), [[C4, C2], [C2, C3]])
	_leg_plates(kit, parts["legs"], k, C2, C3)


## Bone-pale plates like a crab's, three red funnels of mushrooms growing through them, long hooked legs.
static func _mykospider(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_bug_face(kit, parts["head"], hs, C4, C2, 0.75)
	var c := Vector3(0, b.y * 0.08, b.z * 0.16)
	var r := Vector3(b.x * 0.6, b.y * 0.5, b.z * 0.5)
	_paint(kit, "form:dome:12", body, c, r * 1.85, "body#shell", C4)
	_plates(kit, body, c, r, 4, 5, 1.5, 0.12, "body#shell", [[C4, C2], [C2, C2], [C1, C2]], 6, 1.0)
	for q: Array in [[0.4, 0.05, 0.55, 0.62], [0.68, -0.6, 0.36, 0.4], [0.7, 0.65, 0.4, 0.44], [0.22, 0.5, 0.2, 0.2], [0.25, -0.5, 0.17, 0.18]]:
		var s := _ell(c, r, q[0], q[1])
		_shroom(kit, body, s[0], (s[1] as Vector3) + Vector3(0, 1.2, 0), q[2], q[3], C2, C3, C3, "body#shroom")
	_leg_plates(kit, parts["legs"], k, C2, C3)


## Rings of indigo armour down a long arched body, a pair of orange spines on each, hooked jaws.
static func _centipede(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_bug_face(kit, parts["head"], hs, C4, C2, 0.95)
	for r in 12:
		var t := r / 11.0
		var z := lerpf(-0.46, 0.46, t) * b.z
		var g := sin(PI * (0.14 + 0.78 * t))
		for i in 3:
			var a := (i - 1) * 0.85
			_f(kit, body, Vector3(sin(a) * b.x * 0.42 * g, b.y * (cos(a) * 0.46 * g - 0.44), z - 0.12), Vector3(sin(a) * 0.12, 0.1, 1.0), Vector3(sin(a), cos(a), 0), 0.34, b.x * 0.62, "body#ring", C4, C2 if i != 1 else C1, 0.25)
		for sd: float in [-1.0, 1.0]:
			_crescent(kit, body, Vector3(sd * b.x * 0.2, b.y * (0.42 * g - 0.46), z), Vector3(sd * 0.45, 1.0, 0.65), Vector3(0, 0, -1), 0.16 + 0.26 * g * (1.0 - 0.5 * t), 0.07, "body#spine", C3, C2)


## A fat ringed grub in cream and dusk, ice-blue crystals standing down its back.
static func _crystal_grub(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_bug_face(kit, parts["head"], hs, C4, C2, 0.3)
	for i in 16:
		var t := (i / 2 + 0.5) / 8.0
		var sd := (-1.0 if i % 2 else 1.0) * (0.3 if (i / 2) % 2 else 0.5)
		var z := lerpf(-0.44, 0.46, t) * b.z
		var g := sin(PI * (0.12 + 0.76 * t))
		var h := 0.18 + 0.14 * g
		var d := Vector3(sin(sd), cos(sd), 0.25).normalized()
		var p = _paint(kit, "shard:5", body, Vector3(sin(sd) * b.x * 0.4 * g, b.y * (0.44 * g - 0.44), z) + d * h * 0.36, Vector3(h * 0.4, h, h * 0.4), "body#crystal", LIT)
		p.rotation = L._aim(d, Vector3.BACK)
	for sd: float in [-1.0, 1.0]:
		for i in 5:
			_crescent(kit, body, Vector3(sd * b.x * 0.34, -b.y * 0.42, lerpf(-0.36, 0.3, i / 4.0) * b.z), Vector3(sd * 0.5, -1.0, -0.1), Vector3(sd, 0, 0), 0.26, 0.09, "legs#stub", C2, C3)


# ------------------------------------------------------------------ the ice worlds'

## A blade of ice - or, a fire world's, of obsidian, embers in its tip - from `at` along `dir`, its flat side facing `face`.
static func _shard(kit, on: Node3D, at: Vector3, dir: Vector3, face: Vector3, ln: float, w: float, part: String, thick := 0.3) -> void:
	var d := dir.normalized()
	var p = CreatureLook._part(kit, "blade:4", on, at + d * ln * 0.45, Vector3(w, ln, w * thick), part, CreatureLook.CRYSTAL)
	p.rotation = CreatureLook._aim(d, face)


## Blades lapping down its back, from its rump forward, standing higher along its spine.
static func _shard_back(kit, body: Node3D, b: Vector3, rows: int, per: int, amax: float, ln: float, w: float, rise: float, t0 := -0.05, t1 := 0.95, thick := 0.22) -> void:
	for r in rows:
		var t := lerpf(t0, t1, r / maxf(rows - 1.0, 1.0))
		var n := per + r % 2
		for i in n:
			var a := lerpf(-amax, amax, (i + 0.5) / n)
			var q := _back(b, t, a)
			var mid := 1.0 - absf(a) / amax
			_shard(kit, body, (q[0] as Vector3) - (q[1] as Vector3) * ln * 0.06, Vector3(sin(a) * 0.7, cos(a) * rise * (0.35 + 0.65 * mid), 1.0), Vector3(sin(a), cos(a), -0.3) if mid < 0.6 else Vector3(signf(a + 0.01), 0.35, 0), ln * (0.62 + 0.5 * mid) * (1.0 - 0.3 * absf(t - 0.35)), w, "body#shard", thick)


## A crest of blades laid back from its brow, each side.
static func _shard_crest(kit, head: Node3D, hs: float, ln: float, part := "head#crest") -> void:
	for sd: float in [-1.0, 1.0]:
		for q: Array in [[0.14, 0.7, 1.0], [0.36, 0.45, 0.9], [0.6, 0.18, 0.7], [0.62, -0.15, 0.5]]:
			_shard(kit, head, Vector3(sd * 0.26, 0.14 + 0.2 * float(q[1]), 0.02) * hs, Vector3(sd * float(q[0]), q[1], 1.0), Vector3(sd, 0.45, 0), hs * ln * float(q[2]), hs * 0.34, part + ("L" if sd < 0 else "R"), 0.3)


static func _shard_tail(kit, tail: Node3D, n: int, ln: float, w: float, up: float) -> void:
	if tail == null:
		return
	for i in n:
		var u := (i - (n - 1) * 0.5) / maxf((n - 1) * 0.5, 1.0)
		_shard(kit, tail, Vector3(u * 0.05, 0.02 * (i % 2), -0.08), Vector3(u * 0.35, up + 0.2 * (i % 2), 1.0), Vector3(u * 0.8, 1, 0), ln * (1.0 - 0.25 * absf(u)), w, "tail", 0.3)


## A blade at each joint of its legs.
static func _shard_legs(kit, legs: Array, k: Dictionary, sz := 1.0) -> void:
	var th := (float(k["leg_len"]) + (k["body"] as Vector3).y * 0.35) * 0.5
	for l: Array in legs:
		var hip: Node3D = l[0]
		var sd := float(l[3]) if float(l[3]) != 0.0 else signf(hip.position.x)
		var w := float(k["leg_w"]) * 2.3 * sz
		_shard(kit, hip, Vector3(sd * float(k["leg_w"]) * 0.55, th * 0.12, 0), Vector3(sd * 0.12, -1, 0.06), Vector3(sd, 0, -0.2), th * 0.95 * sz, w, "legs#shard", 0.35)
		var on: Node3D = l[2] if l[2] != null else hip
		var y := 0.02 if l[2] != null else -th * 1.0
		_shard(kit, on, Vector3(sd * float(k["leg_w"]) * 0.3, y, -float(k["leg_w"]) * 0.3), Vector3(sd * 0.1, -1, -0.05), Vector3(sd * 0.4, 0, -1), th * 0.8 * sz, w * 0.72, "legs#shard", 0.4)


## A stag, its antlers two sprays of long ice blades, a blade for a tail.
static func _ice_stag(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "tail*"])
	_fine_head(kit, head, hs)
	for sd: float in [-1.0, 1.0]:
		var s := "horns#antler" + ("L" if sd < 0 else "R")
		var p := Vector3(sd * 0.2, 0.3, 0.05) * hs
		var d := Vector3(sd * 0.3, 1.0, 0.25).normalized()
		for i in 5:
			var ln := hs * (1.15 - 0.1 * i)
			_shard(kit, head, p, d, Vector3(sd, 0, -0.3), ln, hs * (0.42 - 0.05 * i), s, 0.4)
			p += d * ln * 0.62
			_shard(kit, head, p, Vector3(sd * 0.35, 0.9, -0.9 if i % 2 else 1.1), Vector3(sd, 0, 0), hs * (1.15 - 0.12 * i), hs * 0.27, s, 0.35)
			d = (d + Vector3(sd * 0.06, -0.05, 0.3 - 0.16 * i)).normalized()
		_shard(kit, head, Vector3(sd * 0.32, 0.18, 0.12) * hs, Vector3(sd * 0.8, 0.25, 1.0), Vector3(0, 1, 0), hs * 0.9, hs * 0.3, "head#ear", 0.3)
	_shard_back(kit, body, b, 4, 1, 0.3, 0.32, 0.12, 0.5, -0.15, 0.4)
	_shard_tail(kit, parts["tail"], 5, 0.55, 0.13, -0.15)
	_shard_legs(kit, parts["legs"], k, 0.55)


## A hulk under a roof of ice slabs, horns curved forward, a jaw of teeth, forelegs like pillars.
static func _frost_beast(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_drop(kit, ["tail*"])
	_brute_head(kit, parts["head"], hs)
	_shard_crest(kit, parts["head"], hs, 1.35)
	_shard_back(kit, body, b, 7, 6, 1.6, 0.85, 0.42, 0.85)
	_shard_tail(kit, parts["tail"], 5, 0.8, 0.28, -0.1)
	_shard_legs(kit, parts["legs"], k, 1.0)


## A great beast's head: broad, its jaw dropped, tusks, two horns curving out and forward.
static func _brute_head(kit, head: Node3D, hs: float, horns := true) -> void:
	var L := CreatureLook
	_drop(kit, ["head", "head#eye*"])
	L._part(kit, "form:boar_head:14", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	L._part(kit, "form:wolf_jaw:10", head, Vector3(0, -0.12, 0.06) * hs, Vector3(1.45, 1.3, 0.98) * hs, "head")
	_eyes(kit, head, hs, Vector3(0.34, 0.15, -0.38), 0.15, Vector3(0.75, 0.25, -0.6))
	for sd: float in [-1.0, 1.0]:
		for i in 3:
			_crescent(kit, head, Vector3(sd * (0.16 + 0.03 * i), -0.6 + 0.05 * i, -0.98 + 0.2 * i) * hs, Vector3(sd * 0.1, 1, -0.05), Vector3(0, 0, 1), hs * (0.36 - 0.08 * i), hs * 0.09, "head#tooth")
			_crescent(kit, head, Vector3(sd * (0.19 + 0.03 * i), -0.4 + 0.05 * i, -1.04 + 0.2 * i) * hs, Vector3(sd * 0.05, -1, -0.05), Vector3(0, 0, 1), hs * (0.3 - 0.06 * i), hs * 0.08, "head#tooth")
		if horns:
			_crescent(kit, head, Vector3(sd * 0.42, 0.2, 0.0) * hs, Vector3(sd * 0.75, 0.35, -0.85), Vector3(sd, -0.4, 0.2), hs * 1.35, hs * 0.36, "horns#" + ("L" if sd < 0 else "R"), -1, -1, 1.7)


static func _frost_wolf(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var hs: float = k["head"]
	_drop(kit, ["tail*"])
	_hunter_head(kit, parts["head"], hs, C3, C1)
	_shard_crest(kit, parts["head"], hs, 2.1)
	_shard_back(kit, body, k["body"], 8, 2, 0.6, 0.72, 0.17, 0.8, -0.2, 0.9)
	_shard_tail(kit, parts["tail"], 7, 0.95, 0.15, 0.05)
	_shard_legs(kit, parts["legs"], k, 0.6)


## A hare with two fans of ice for ears, as big as itself.
static func _ice_hare(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["head", "head#ear*", "tail*"])
	L._part(kit, "form:hare_head:12", head, Vector3.ZERO, Vector3.ONE * hs, "head")
	L._part(kit, "ball:6", head, Vector3(0, -0.13, -0.9) * hs, Vector3(0.12, 0.08, 0.08) * hs, "head", L.SKIN)
	for sd: float in [-1.0, 1.0]:
		for q: Array in [[0.25, 1.0, 0.45, 2.7, 0.62], [0.42, 0.8, 0.85, 2.7, 0.66], [0.52, 0.5, 1.1, 2.3, 0.56], [0.5, 0.2, 1.1, 1.6, 0.42]]:
			_shard(kit, head, Vector3(sd * 0.17, 0.28, 0.08) * hs, Vector3(sd * float(q[0]), q[1], q[2]), Vector3(sd, 0.2, -0.3), hs * float(q[3]), hs * float(q[4]), "head#ear" + ("L" if sd < 0 else "R"), 0.09)
	_shard_back(kit, body, k["body"], 4, 1, 0.3, 0.26, 0.1, 0.4, 0.1, 0.8)
	_shard_tail(kit, parts["tail"], 5, 0.32, 0.11, 0.4)
	_shard_legs(kit, parts["legs"], k, 0.55)


## Four stilts of legs, bladed at each joint, a body hung between them under a ridge of ice.
static func _ice_strider(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var hs: float = k["head"]
	_drop(kit, ["tail*"])
	_hunter_head(kit, parts["head"], hs, C3, C1)
	_drop(kit, ["head#jaw*"])
	_shard_crest(kit, parts["head"], hs, 1.7)
	_shard_back(kit, body, k["body"], 6, 4, 1.35, 0.7, 0.24, 0.95)
	_shard_tail(kit, parts["tail"], 3, 0.5, 0.16, 0.1)
	_shard_legs(kit, parts["legs"], k, 1.15)


## The amber lights in an ice crawler's flanks.
static func _embers(kit, body: Node3D, b: Vector3, n: int) -> void:
	for sd: float in [-1.0, 1.0]:
		for i in n:
			var z := lerpf(-0.36, 0.38, i / (n - 1.0)) * b.z
			_paint(kit, "ball:7", body, Vector3(sd * b.x * 0.41 * sqrt(1.0 - pow(z / b.z / 0.56, 2.0)), -b.y * 0.06, z), Vector3(0.1, 0.13, 0.15), "body#ember", LIT)


## Low, broad, all of it under long blades of ice.
static func _shard_crawler(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	_bug_face(kit, parts["head"], k["head"], C3, C3, 0.4)
	_shard_crest(kit, parts["head"], k["head"], 1.7)
	_shard_back(kit, body, k["body"], 6, 5, 1.5, 0.78, 0.3, 1.1)
	_embers(kit, body, k["body"], 4)
	_shard_legs(kit, parts["legs"], k, 0.8)


## Longer, its blades short and lapped like a pine cone's to its tail.
static func _ice_scuttler(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	_drop(kit, ["tail*"])
	_bug_face(kit, parts["head"], k["head"], C3, C3, 0.4)
	_shard_crest(kit, parts["head"], k["head"], 1.2)
	_shard_back(kit, body, k["body"], 9, 4, 1.5, 0.46, 0.27, 0.6, -0.1, 1.0)
	_embers(kit, body, k["body"], 6)
	_shard_tail(kit, parts["tail"], 5, 0.5, 0.17, 0.0)
	_shard_legs(kit, parts["legs"], k, 0.8)


## Its back a cluster of great clear bubbles, light held in them.
static func _bubble_spider(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_bug_face(kit, parts["head"], k["head"], C3, C3, 0.5)
	_shard_crest(kit, parts["head"], k["head"], 1.1)
	for q: Array in [[0.0, 0.62, 0.22, 0.72], [-0.34, 0.42, 0.1, 0.42], [0.36, 0.44, 0.2, 0.46], [0.12, 0.42, 0.5, 0.4], [-0.2, 0.4, 0.46, 0.34], [0.05, 0.5, -0.12, 0.3]]:
		_paint(kit, "ball:14", body, Vector3(float(q[0]) * b.x, float(q[1]) * b.y, float(q[2]) * b.z), Vector3.ONE * float(q[3]), "body#bubble", LIT, C3)
	for i in 9:
		var a := TAU * i / 9.0
		_shard(kit, body, Vector3(sin(a) * b.x * 0.34, b.y * 0.12, b.z * 0.2 + cos(a) * b.z * 0.24), Vector3(sin(a), 0.75, cos(a)), Vector3(sin(a), -0.4, cos(a)), 0.42, 0.22, "body#shard", 0.2)
	_shard_legs(kit, parts["legs"], k, 0.9)


## A flower of ice standing on spider's legs, a light at its heart.
static func _star_crawler(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_bug_face(kit, parts["head"], k["head"], C3, C3, 0.4)
	_paint(kit, "ball:12", body, Vector3(0, b.y * 0.6, 0), Vector3.ONE * 0.34, "body#heart", LIT)
	for ring in 3:
		var n := [8, 7, 5][ring] as int
		var up: float = [0.35, 0.95, 2.4][ring]
		for i in n:
			var a := TAU * (i + 0.5 * ring) / n
			var o := Vector3(sin(a), 0, cos(a))
			_shard(kit, body, Vector3(0, b.y * 0.42, 0) + o * 0.1, o + Vector3(0, up, 0), Vector3(-o.x * up, 1, -o.z * up), 0.95 - 0.06 * ring, 0.25, "body#petal", 0.2)
	_shard_legs(kit, parts["legs"], k, 0.8)


## A hooked bill and a frill of ice, thin wings lit through, ribbons trailing under it.
static func _frost_ray(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	_drop(kit, ["legs#wing*", "head#jaw*", "head#antenna*"])
	_raptor_head(kit, parts["head"], hs, 1.25, C3)
	_shard_crest(kit, parts["head"], hs, 1.0)
	var span := float(k["wings"])
	for w: Array in parts["wings"]:
		var piv: Node3D = w[0]
		var sd := float(w[1])
		for i in 6:
			var a := lerpf(0.75, -1.2, i / 5.0)
			_f(kit, piv, Vector3(0, -0.006 * i, 0.03 * i), Vector3(sd * cos(a), 0, -sin(a)), Vector3.UP, span * lerpf(1.0, 0.6, i / 5.0), span * 0.36, "legs#wing" + ("L" if sd < 0 else "R"), C2, C3 if i % 2 else LIT, 0.025)
	for i in 12:
		var a := i * 2.4
		var ln := 0.55 + 0.35 * fposmod(i * 0.62, 1.0)
		var p = _paint(kit, "ribbon:5", body, Vector3(sin(a) * b.x * 0.26, -b.y * 0.25, lerpf(-0.2, 0.42, i / 11.0) * b.z), Vector3(0.11, ln, 0.1), "body#ribbon", LIT if i % 2 else C3)
		p.rotation = CreatureLook._aim(Vector3(0, 0.75, -0.75 + 0.03 * i).normalized(), Vector3(cos(a), 0, 0.2))
		p.position += Basis.from_euler(p.rotation) * Vector3(0, -ln, 0)


## A core of light in a shell of plates, blades standing out of it all round.
static func _ice_star(kit, body: Node3D, _parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_drop(kit, ["body"])
	_paint(kit, "ball:12", body, Vector3.ZERO, b * 0.74, "body", LIT)
	_plates(kit, body, Vector3.ZERO, b * 0.38, 5, 7, PI, 0.05, "body#plate", [[C1, C3], [C1, C2]], 6, 0.86)
	for i in 18:
		var y := 1.0 - 2.0 * (i + 0.5) / 18.0
		var a := i * 2.39996
		var o := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		_shard(kit, body, o * b.x * 0.34, o, Vector3(-o.z, 0.2, o.x), b.x * (1.0 if i % 3 == 0 else 0.62), b.x * 0.24, "body#shard%d" % (i % 4), 0.4)


# ------------------------------------------------------------------ the fire worlds'

## Slabs of rock over its flanks, blades of obsidian standing on its back, fire between them.
static func _slabs(kit, body: Node3D, b: Vector3, rows: int, per: int, th := 0.2) -> void:
	_plates(kit, body, Vector3(0, b.y * 0.02, 0), Vector3(b.x * 0.5, b.y * 0.48, b.z * 0.54), rows, per, 1.75, th * 0.5, "body#slab", [[C1, C4], [C4, C1], [C4, C3]], 5, 1.12)


static func _slab_legs(kit, legs: Array, k: Dictionary) -> void:
	var th := (float(k["leg_len"]) + (k["body"] as Vector3).y * 0.35) * 0.5
	var w := float(k["leg_w"])
	for l: Array in legs:
		var hip: Node3D = l[0]
		var on: Node3D = l[2] if l[2] != null else hip
		var sd := signf(hip.position.x)
		for q: Array in [[hip, -th * 0.2, 1.75], [hip, -th * 0.72, 1.5], [on, -th * 0.42, 1.35]]:
			for a: float in [0.0, 1.7, -1.4]:
				var n := Vector3(sd * cos(a), 0, -sin(a))
				var p = _paint(kit, "form:scute:5", q[0], Vector3(0, q[1], 0) + n * w * 0.62 * float(q[2]) * 0.62, Vector3(w * float(q[2]) * 1.05, w * 0.28, th * 0.56), "legs#slab", C4 if a == 0.0 else C1, C1 if a == 0.0 else C4)
				p.rotation = CreatureLook._aim(n, Vector3.UP)


static func _magma_behemoth(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_drop(kit, ["tail*"])
	_brute_head(kit, parts["head"], k["head"], false)
	_shard_crest(kit, parts["head"], k["head"], 1.15)
	_maw_fire(kit, parts["head"], k["head"])
	_slabs(kit, body, b, 5, 6)
	_shard_back(kit, body, b, 5, 3, 0.85, 1.05, 0.42, 1.1, -0.05, 0.9, 0.35)
	_shard_tail(kit, parts["tail"], 5, 0.8, 0.26, -0.05)
	_slab_legs(kit, parts["legs"], k)


## Fire in an open mouth.
static func _maw_fire(kit, head: Node3D, hs: float) -> void:
	_paint(kit, "ball:8", head, Vector3(0, -0.42, -0.6) * hs, Vector3(0.36, 0.2, 0.7) * hs, "head#fire", LIT)


## Chimneys on its shoulders (the kit's vents), horns, an ape's forward weight.
static func _fumarole_titan(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	_drop(kit, ["tail*"])
	_brute_head(kit, parts["head"], k["head"])
	_maw_fire(kit, parts["head"], k["head"])
	_slabs(kit, body, k["body"], 5, 7, 0.24)
	_shard_back(kit, body, k["body"], 4, 2, 0.9, 0.5, 0.3, 0.8, 0.0, 0.9, 0.5)
	_slab_legs(kit, parts["legs"], k)


## Columns of basalt stacked into a giant: a crown of them, shoulders and forearms of them, a fire in its chest.
static func _basalt_golem(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	var hs: float = k["head"]
	var head: Node3D = parts["head"]
	_drop(kit, ["tail*", "head", "head#eye*"])
	var col := func(on: Node3D, at: Vector3, d: Vector3, ln: float, w: float, part: String, i: int) -> void:
		var p = _paint(kit, "form:column:6", on, at + d.normalized() * ln * 0.5, Vector3(w, ln, w), part, C1 if i % 2 else C4, C4 if i % 3 else C1)
		p.rotation = CreatureLook._aim(d.normalized(), Vector3.BACK)
	for i in 9:   # (its head: a bundle of them, tallest at its middle)
		var x := (i % 3 - 1) * 0.34
		var z := (i / 3 - 1) * 0.34 - 0.2
		col.call(head, Vector3(x, -0.7, z) * hs, Vector3(x * 0.1, 1, 0), hs * (1.75 - 0.75 * absf(x) - 0.3 * absf(z + 0.2) + 0.2 * (i % 2)), hs * 0.4, "head", i)
	for sd: float in [-1.0, 1.0]:
		_paint(kit, "limb:6:1", head, Vector3(sd * 0.19, 0.02, -0.76) * hs, Vector3(0.2, 0.05, 0.12) * hs, "head#eye" + ("L" if sd < 0 else "R"), LIT)
	for r in 5:
		for i in 6:
			var a := lerpf(-1.25, 1.25, (i + 0.5 * (r % 2)) / 5.5)
			var q := _back(b, r / 4.0 * 0.9, a)
			var ln := 0.36 + 0.42 * fposmod(i * 0.62 + r * 0.37, 1.0) * cos(a)
			col.call(body, (q[0] as Vector3) - (q[1] as Vector3) * 0.24, Vector3(sin(a) * 0.95, 1.0, 0.12), ln * 0.8 + 0.12, 0.33, "body#column", i + r)
	_paint(kit, "form:scute:6", body, Vector3(0, -b.y * 0.02, -b.z * 0.5), Vector3(0.5, 0.2, 0.7), "body#fire", C1, LIT).rotation.x = -PI * 0.5
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var fore := hip.position.z < 0.0
		var on: Node3D = l[2] if l[2] != null else hip
		for i in 6:
			var a := TAU * i / 6.0
			var o := Vector3(sin(a), 0, cos(a)) * float(k["leg_w"]) * 0.7
			col.call(hip, o + Vector3(0, 0.12, 0), Vector3(0, -1, 0), 0.4 + 0.08 * (i % 3), 0.2, "legs#column", i)
			col.call(on, o * (1.15 if fore else 0.95) + Vector3(0, -0.12 + 0.08 * (i % 3), 0), Vector3(0, -1, 0), 0.5, 0.23 if fore else 0.19, "legs#column", i + 1)


## Its forelegs scythes it walks on, a lash of a tail with an ember at its end, a crest of black blades.
static func _cinder_stalker(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_hunter_head(kit, parts["head"], k["head"], C3, C4)
	_shard_crest(kit, parts["head"], k["head"], 1.6)
	_shard_back(kit, body, b, 7, 2, 0.7, 0.5, 0.16, 0.8, -0.2, 0.9, 0.35)
	var tail: Node3D = parts["tail"]
	_drop(kit, ["tail*"])
	var end := _curl_tail(kit, tail, 2.1, 0.09, C4, C3, 13)
	if tail != null:
		_paint(kit, "limb:6:1", tail, end, Vector3(0.09, 0.2, 0.09), "tail", LIT)
	var th := (float(k["leg_len"]) + b.y * 0.35) * 0.5
	for l: Array in parts["legs"]:
		var hip: Node3D = l[0]
		var sd := signf(hip.position.x)
		var on: Node3D = l[2] if l[2] != null else hip
		if hip.position.z < 0.0:
			_f(kit, hip, Vector3(sd * 0.05, 0.12, 0), Vector3(sd * 0.25, -1, -0.1), Vector3(sd, 0, 0), th * 1.2, 0.26, "legs#blade", C3, C4, 0.4)
			_crescent(kit, on, Vector3(sd * 0.03, 0.16, 0.06), Vector3(0, -1.0, -0.12), Vector3(0, 0, 1), th * 1.3, 0.13, "legs#blade", C4, C2, 1.5)
		else:
			_shard(kit, on, Vector3(0, 0.05, 0.04), Vector3(0, 0.75, 0.8), Vector3(sd, 0, 0), 0.36, 0.13, "legs#blade", 0.4)
			_f(kit, hip, Vector3(sd * 0.06, 0.1, 0), Vector3(0, -1, 0), Vector3(sd, 0, 0), th, 0.24, "legs#blade", C4, C3, 0.4)


## A mane of standing fire, black slabs under it.
static func _pyro_hound(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_drop(kit, ["tail*"])
	_hunter_head(kit, parts["head"], k["head"], C4, C1)
	_shard_crest(kit, parts["head"], k["head"], 1.25)
	_plates(kit, body, Vector3(0, b.y * 0.02, 0), Vector3(b.x * 0.47, b.y * 0.46, b.z * 0.52), 6, 5, 1.7, 0.07, "body#slab", [[C1, C4], [C4, C3]], 5, 1.08)
	for r in 8:
		var t := r / 7.0
		for i in 4:
			var a := (i - 1.5) * 0.34
			var q := _back(b, t * 0.85 - 0.2, a)
			_f(kit, body, (q[0] as Vector3) - Vector3(0, 0.06, 0), Vector3(sin(a) * 0.8 + 0.2 * sin(r * 2.4 + i), 1.15 - 0.3 * t, 0.85), Vector3(1.0 if i > 1 else -1.0, 0.3, 0), (0.85 - 0.4 * t) * (0.6 + 0.6 * fposmod(r * 0.62 + i * 0.4, 1.0)), 0.13, "body#fire", C2 if (r + i) % 3 else C3, LIT, 0.2)
	_shard_back(kit, body, b, 5, 2, 0.8, 0.42, 0.15, 0.7, 0.35, 0.98, 0.4)
	_shard_tail(kit, parts["tail"], 7, 0.7, 0.14, 0.2)
	_shard_legs(kit, parts["legs"], k, 0.6)


static func _obsidian_mantis(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	_mantis(kit, body, parts, k)
	_drop(kit, ["body#veil*", "head#antenna*"])
	_shard_crest(kit, parts["head"], k["head"], 2.2)
	_shard_back(kit, body, k["body"], 6, 4, 1.2, 0.85, 0.15, 0.75, 0.0, 0.8, 0.3)
	_shard_legs(kit, parts["legs"], k, 0.7)


## A smoking heap of slabs on black hooked legs, two of them great claws.
static func _vent_crab(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_bug_face(kit, parts["head"], k["head"], C4, C4, 0.5)
	_slabs(kit, body, b, 5, 6, 0.22)
	_shard_back(kit, body, b, 4, 4, 1.3, 0.36, 0.26, 0.9, 0.05, 0.9, 0.5)
	for sd: float in [-1.0, 1.0]:
		var at := Vector3(sd * b.x * 0.42, 0.0, -b.z * 0.34)
		var el := at + Vector3(sd * 0.32, 0.16, -0.2)
		var id := "legs#claw" + ("L" if sd < 0 else "R")
		var p = _paint(kit, "limb:7:1", body, (at + el) * 0.5, Vector3(0.17, at.distance_to(el) * 0.62, 0.17), id, C1)
		p.rotation = CreatureLook._aim((el - at).normalized(), Vector3.UP)
		_paint(kit, "ball:8", body, el, Vector3(0.24, 0.24, 0.24), id, C4, C3)
		_crescent(kit, body, el, Vector3(sd * 0.1, -0.85, -0.6), Vector3(sd, 0.3, -0.3), 0.72, 0.26, id, C4, C1, 2.6)
		_crescent(kit, body, el + Vector3(-sd * 0.07, -0.02, 0), Vector3(-sd * 0.25, -0.8, -0.5), Vector3(-sd, 0, 0), 0.5, 0.14, id, C4, C2, 1.8)
	_shard_legs(kit, parts["legs"], k, 1.0)


## A mass of swollen sacs, sulphur-yellow, a small black many-legged thing under it.
static func _ash_bloater(kit, body: Node3D, _parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	for i in 30:
		var y := 1.0 - 1.55 * (i + 0.5) / 30.0
		var a := i * 2.39996
		var q := sqrt(1.0 - y * y)
		var r := 0.3 + 0.16 * fposmod(i * 0.62, 1.0)
		_paint(kit, "ball:8", body, Vector3(cos(a) * q * b.x, y * b.y * 0.95 + 0.12, sin(a) * q * b.z) * 0.42, Vector3.ONE * r, "body#sac", C4, C3)
	_paint(kit, "ball:10", body, Vector3(0, -b.y * 0.36, -b.z * 0.2), Vector3(0.52, 0.36, 0.56), "body#under", DARK)
	_eyes(kit, body, 1.0, Vector3(0.14, -b.y * 0.34, -b.z * 0.4), 0.13, Vector3(0.4, 0.1, -1.0))
	for sd: float in [-1.0, 1.0]:
		_crescent(kit, body, Vector3(sd * 0.07, -b.y * 0.44, -b.z * 0.44), Vector3(sd * 0.2, -0.6, -0.6), Vector3(sd, 0, 0), 0.2, 0.05, "body#jaw", DARK, C2)
		for i in 4:
			var kn := Vector3(sd * (0.5 + 0.06 * (i % 2)), -b.y * 0.3, lerpf(-0.4, 0.42, i / 3.0))
			_crescent(kit, body, Vector3(sd * 0.16, -b.y * 0.4, kn.z * 0.4), kn - Vector3(sd * 0.16, -b.y * 0.4, kn.z * 0.4), Vector3(0, 1, 0), (kn - Vector3(sd * 0.16, -b.y * 0.4, kn.z * 0.4)).length() * 1.12, 0.08, "body#leg%d" % i, DARK, DARK, 0.7)
			_crescent(kit, body, kn, Vector3(-sd * 0.05, -1, 0), Vector3(sd, 0, 0), 0.6, 0.065, "body#leg%d" % i, DARK, C1, 0.7)


## Smoke with a burning heart: a horned face in it, two long arms ending in claws, thinning away to nothing below.
static func _ash_wraith(kit, body: Node3D, _parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_drop(kit, ["body"])
	for i in 40:   # (its smoke: thick at its shoulders, a wisp at its end)
		var t := i / 39.0
		var y := lerpf(0.62, -1.15, t)
		var a := i * 2.4
		var w := 0.36 * sin(PI * clampf(0.25 + 0.75 * t, 0.0, 1.0)) + 0.04
		var r := lerpf(0.44, 0.17, t) * (0.8 + 0.4 * fposmod(i * 0.62, 1.0))
		_paint(kit, "ball:7", body, Vector3(cos(a) * w * 0.55, y, sin(a) * w * 0.4 + 0.16 * t), Vector3(r, r * 1.35, r), "body#smoke", C4, C3)
	_f(kit, body, Vector3(0, 0.42, -0.2), Vector3(0, -1, -0.02), Vector3.FORWARD, 0.75, 0.42, "body#fire", LIT, LIT, 0.45)
	for i in 6:   # (its ribs over the fire)
		var sd := -1.0 if i % 2 else 1.0
		_crescent(kit, body, Vector3(sd * 0.26, 0.3 - 0.13 * (i / 2), -0.12), Vector3(-sd * 0.9, -0.35, -0.5), Vector3(0, 0, -1), 0.3, 0.07, "body#rib", C1, C4, 1.4)
	_paint(kit, "form:bug_head:10", body, Vector3(0, 0.68, -0.12), Vector3(0.36, 0.42, 0.34), "body#face", C1, C4)
	for sd: float in [-1.0, 1.0]:
		var s := "L" if sd < 0 else "R"
		_paint(kit, "limb:6:1", body, Vector3(sd * 0.09, 0.73, -0.32), Vector3(0.09, 0.035, 0.08), "body#eye" + s, LIT)
		_crescent(kit, body, Vector3(sd * 0.1, 0.8, -0.1), Vector3(sd * 0.55, 1.0, 0.35), Vector3(sd, 0, 0), 0.42, 0.1, "body#horn" + s, C4, C1, 1.3)
		var sh := Vector3(sd * 0.32, 0.45, 0.0)
		var el := Vector3(sd * 0.68, 0.12, 0.06)
		var hd := Vector3(sd * 0.72, -0.3, -0.24)
		for q: Array in [[sh, el, 0.15], [el, hd, 0.11]]:
			var p = _paint(kit, "limb:7:2", body, ((q[0] as Vector3) + (q[1] as Vector3)) * 0.5, Vector3(q[2], (q[0] as Vector3).distance_to(q[1]) * 0.58, q[2]), "legs#arm" + s, C1, LIT if q[2] < 0.12 else C1)
			p.rotation = CreatureLook._aim(((q[1] as Vector3) - (q[0] as Vector3)).normalized(), Vector3.BACK)
		for i in 4:
			_crescent(kit, body, hd, Vector3(sd * (i - 1.5) * 0.3, -1.0, -0.35), Vector3(0, 0, 1), 0.46 - 0.05 * absf(i - 1.5), 0.055, "legs#arm" + s, C4, C2, 1.3)


## A wasp made of embers: a hunter's face under a crown of spikes, four burning wings, a ringed tail to a molten sting.
static func _ember_queen(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var b: Vector3 = k["body"]
	_drop(kit, ["legs#wing*", "head#jaw*", "head#antenna*"])
	_hunter_head(kit, parts["head"], k["head"], C3, C4)
	_shard_crest(kit, parts["head"], k["head"], 1.9)
	_shard_back(kit, body, b, 4, 3, 1.0, 0.45, 0.15, 0.9, 0.0, 0.8, 0.35)
	var p := Vector3(0, -b.y * 0.05, b.z * 0.4)
	for i in 8:
		var d := Vector3(0, -0.25 - 0.09 * i, 1.0).normalized()
		var r := 0.3 - 0.026 * i
		var g = _paint(kit, "limb:9:1", body, p + d * 0.09, Vector3(r, 0.13, r), "body#tail", C4 if i % 2 else LIT, C3 if i % 2 else LIT)
		g.rotation = CreatureLook._aim(d, Vector3.UP)
		if i % 2:
			_shard(kit, body, p + Vector3(0, r * 0.35, 0), d + Vector3(0, 0.7, 0), Vector3.RIGHT, 0.26, 0.1, "body#tail", 0.4)
		p += d * 0.16
	_crescent(kit, body, p, Vector3(0, -0.9, 0.7), Vector3(0, 0, -1), 0.5, 0.12, "body#sting", C4, LIT)
	_dangling(kit, body, b * 1.2, 0.05, C4, C2)
	var span := float(k["wings"])
	for w: Array in parts["wings"]:
		var piv: Node3D = w[0]
		var sd := float(w[1])
		for q: Array in [[0.5, 1.0, C3, LIT, 0.0], [0.28, 0.95, C2, LIT, -0.008], [0.05, 0.82, C3, C2, -0.016], [-0.4, 0.66, C2, LIT, -0.024], [-0.65, 0.52, C3, C2, -0.032]]:
			_f(kit, piv, Vector3(0, q[4], 0.02), Vector3(sd * cos(float(q[0])), 0, -sin(float(q[0]))), Vector3.UP, span * float(q[1]), span * 0.27, "legs#wing" + ("L" if sd < 0 else "R"), q[2], q[3], 0.03)


## All mouth: a ring of long teeth round a burning throat, slabs lapping back over the rest of it, a tongue of fire.
static func _crater_maw(kit, body: Node3D, parts: Dictionary, k: Dictionary) -> void:
	var L := CreatureLook
	var b: Vector3 = k["body"]
	_drop(kit, ["head", "head#eye*", "body"])
	var lift := Vector3(0, -b.y * 0.3, 0)
	_paint(kit, "form:dome:16", body, lift, Vector3(b.x * 0.98, b.y * 1.1, b.z * 0.98), "body#hide", C4)
	_plates(kit, body, lift, Vector3(b.x * 0.51, b.y * 0.57, b.z * 0.52), 6, 7, 1.62, 0.12, "body#slab", [[C1, C4], [C4, C1], [C4, C3]], 5, 1.1)
	for i in 13:
		var a := lerpf(-1.4, 1.4, i / 12.0)
		var o := Vector3(sin(a), cos(a), 0)
		_shard(kit, body, lift + Vector3(o.x * b.x * 0.42, o.y * b.y * 0.5, -b.z * 0.36), o * 0.7 + Vector3(0, 0.1, 1.0), o, 0.55, 0.26, "body#shard", 0.35)
	var mc := lift + Vector3(0, b.y * 0.12, -b.z * 0.42)
	_paint(kit, "ball:12", body, mc, Vector3(b.x * 0.9, b.y * 0.78, 0.4), "body#throat", C3, LIT)
	_paint(kit, "ball:10", body, mc + Vector3(0, 0, -0.1), Vector3(b.x * 0.72, b.y * 0.58, 0.32), "body#throat", DARK)
	for i in 18:
		var a := TAU * i / 18.0
		var o := Vector3(sin(a) * b.x * 0.43, cos(a) * b.y * 0.35, 0)
		_crescent(kit, body, mc + o + Vector3(0, 0, -0.08), -o.normalized() * 0.55 + Vector3(0, 0, -1.0), o.normalized(), 0.32 if i % 2 else 0.22, 0.09, "body#tooth", C2, C2, 1.2)
	var p := mc + Vector3(0, -b.y * 0.1, -0.2)
	for i in 5:
		var d := Vector3(0.25 * sin(i * 1.3), -0.5 + 0.18 * i, -1.0).normalized()
		var tg = _paint(kit, "limb:7:1", body, p + d * 0.09, Vector3(0.2 - 0.03 * i, 0.15, 0.1 - 0.012 * i), "body#tongue", LIT)
		tg.rotation = L._aim(d, Vector3.UP)
		p += d * 0.17
	for sd: float in [-1.0, 1.0]:
		for i in 3:
			_crescent(kit, body, lift + Vector3(sd * b.x * 0.4, 0.02, lerpf(-0.26, 0.32, i / 2.0) * b.z), Vector3(sd * 0.75, -0.7, -0.1), Vector3(sd, 0.4, 0), 0.5, 0.24, "legs#stub", C1, C4, 2.0)
