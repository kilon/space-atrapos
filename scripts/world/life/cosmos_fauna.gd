class_name CosmosFauna
extends RefCounted
## A planet's animals in the 3D game (stage 3): species designed from the
## planet's seed and type - a body plan (two, four or six legs, or none: a
## crawler), a neck and head, a tail, horns or crests, colours and a pattern
## (stripes, spots, plain) from the planet's palette, a temper (grazers that
## flee, skittish runners, predators that hunt you - the biggest of them the
## planet's monster) - and their names, made up from syllables. CosmosCreature
## builds and drives one.
##   var kinds := CosmosFauna.design(shape, seed, type)

const COUNT_BY_TYPE := {"ocean": 4, "ice": 3, "volcanic": 3, "moon": 1, "rocky": 2}

## What an animal is like (AssetProps: Morpheas's sliders; the defaults are the species as the game makes it): its
## body plan and size, its coat's and markings' colours, its glow and eyes. Its parts are the kit's (CreatureLook's
## PARTS - the body, the neck, the head, each horn, each leg, the tail - with their own properties): shaped() puts
## both into a species.
const PROPS := [
	["Species", [
		["plan", 0, ["the species' own", "hoofed", "small", "canine", "heavy", "serpent", "shelled", "insect", "bird", "flyer", "drifter", "grub"], "The body plan it's built on (its species' own features kept)."],
		["species_size", 1.0, 0.25, 4.0, "Its size (x the species' own)."],
	]],
	["Colours", [
		["coat_hue", 0.0, -0.5, 0.5, "Its coat's colour turned round the colour wheel."],
		["coat_saturation", 1.0, 0.0, 2.0, "How rich its coat's colour is (x its own)."],
		["coat_value", 1.0, 0.3, 2.0, "How light its coat is (x its own)."],
		["marking_hue", 0.0, -0.5, 0.5, "Its markings' colour turned round the colour wheel."],
		["marking_saturation", 1.0, 0.0, 2.0, "How rich its markings' colour is (x its own)."],
		["marking_value", 1.0, 0.3, 2.0, "How light its markings are (x their own)."],
		["markings", 0, ["the species' own", "plain", "stripes", "spots"], "The pattern its markings make."],
	]],
	["Glow", [
		["glow", 0.0, 0.0, 3.0, "A glow in its skin, on top of the species' own."],
		["eye_colour", 0.0, -0.5, 0.5, "Its eyes' colour turned round the colour wheel."],
		["eye_brightness", 1.0, 0.2, 4.0, "How bright its eyes are (x their own)."],
	]],
]
const PARTS := CreatureLook.PARTS
const SYL := ["ka", "ro", "the", "mi", "so", "ny", "xa", "dra", "phi", "lo", "ki", "ta", "ser", "on", "ix", "py", "gro", "la", "ze", "mo"]
const TAILS := ["don", "ros", "ax", "ops", "ion", "yx", "eus", "as"]


## The 2D game's animals (its SurfaceCreature.SPECIES) in 3D: each species a
## body plan (PLANS) with its own build - proportions, horns or antlers, a
## shell, wings, a mushroom cap, glow - its colours and pattern, and its 2D
## numbers (height px / 55 = metres, speeds px/s / 30 = m/s, health, bite).
## [plan, 2D name, height px, walk, run, temper, hp, bite, c1, c2, pattern, extras]
const BEASTS := preload("res://scripts/world/looks/creature_beasts.gd")
const PLANS := {
	"hoof": {"legs": 4, "body": Vector3(0.6, 0.7, 1.4), "leg_len": 0.9, "leg_w": 0.12, "neck": 0.6, "head": 0.34, "snout": 0.35, "tail": 0.3},
	"small": {"legs": 4, "body": Vector3(0.5, 0.5, 0.8), "leg_len": 0.35, "leg_w": 0.1, "neck": 0.1, "head": 0.34, "snout": 0.15, "tail": 0.2},
	"canine": {"legs": 4, "body": Vector3(0.5, 0.55, 1.3), "leg_len": 0.7, "leg_w": 0.11, "neck": 0.3, "head": 0.34, "snout": 0.45, "tail": 0.9},
	"heavy": {"legs": 4, "body": Vector3(1.0, 0.9, 1.6), "leg_len": 0.55, "leg_w": 0.22, "neck": 0.0, "head": 0.5, "snout": 0.3, "tail": 0.25},
	"serpent": {"legs": 0, "body": Vector3(0.35, 0.3, 3.0), "leg_len": 0.0, "leg_w": 0.1, "neck": 0.0, "head": 0.3, "snout": 0.2, "tail": 1.4},
	"shell": {"legs": 4, "body": Vector3(0.8, 0.45, 1.0), "leg_len": 0.2, "leg_w": 0.12, "neck": 0.2, "head": 0.25, "snout": 0.05, "tail": 0.1, "shell": 1.0},
	"insect": {"legs": 6, "body": Vector3(0.45, 0.35, 1.2), "leg_len": 0.55, "leg_w": 0.05, "neck": 0.1, "head": 0.25, "snout": 0.0, "tail": 0.5, "splay": true},
	"bird": {"legs": 2, "body": Vector3(0.45, 0.5, 0.7), "leg_len": 0.3, "leg_w": 0.05, "neck": 0.1, "head": 0.3, "snout": 0.1, "tail": 0.4, "wings": 1.6},
	"flyer": {"legs": 0, "body": Vector3(0.25, 0.25, 0.8), "leg_len": 0.0, "leg_w": 0.05, "neck": 0.0, "head": 0.2, "snout": 0.0, "tail": 0.6, "wings": 1.4, "alt": 2.5},
	"drift": {"legs": 0, "body": Vector3(0.9, 0.7, 0.9), "leg_len": 0.0, "leg_w": 0.05, "neck": 0.0, "head": 0.0, "snout": 0.0, "tail": 0.0, "tentacles": 6, "alt": 2.0},
	"grub": {"legs": 0, "body": Vector3(0.55, 0.5, 1.6), "leg_len": 0.0, "leg_w": 0.1, "neck": 0.0, "head": 0.35, "snout": 0.0, "tail": 0.2},
}
const SPECIES := {
	# Forest worlds (the 2D "fo" set: ocean worlds).
	"goat": ["hoof", "Cretan wild goat", 74, 40, 150, "grazer", 30, 6, Color(0.55, 0.42, 0.3), Color(0.85, 0.78, 0.65), 0, {"horns": 2, "herd": true, "horn_kind": "swept", "horn_len": 2.3, "horn_fat": 1.25, "beard": 0.7, "mane": 1.0, "ears": 0.2, "tail_kind": "plume", "c3": Color(0.16, 0.5, 0.55), "ornament": 0.45}],
	"sheep": ["hoof", "mossy ram", 62, 28, 90, "grazer", 30, 0, Color(0.2, 0.19, 0.2), Color(0.55, 0.5, 0.42), 0, {"body": Vector3(0.8, 0.8, 1.3), "neck": 0.3, "snout": 0.24, "leg_len": 0.6, "leg_w": 0.15, "ears": 0.18, "herd": true, "coat": "wool", "horns": 2, "horn_kind": "spiral", "horn_len": 3.2, "horn_fat": 1.7, "moss": 0.85, "shrooms": 6, "shroom_glow": 1.0, "c3": Color(0.3, 0.7, 1.0)}],
	"deer": ["hoof", "red deer", 118, 45, 170, "grazer", 40, 8, Color(0.55, 0.3, 0.16), Color(0.85, 0.7, 0.5), 0, {"antlers": 1.0, "leg_len": 1.1, "neck": 0.75, "ears": 0.24, "ornament": 0.35, "c3": Color(0.95, 0.8, 0.55)}],
	"donkey": ["hoof", "donkey", 96, 30, 80, "grazer", 50, 7, Color(0.78, 0.62, 0.44), Color(0.93, 0.84, 0.68), 0, {"form": "pack_goat", "saddle": 1.0, "ornament": 0.8, "ears": 0.45, "ear_kind": "long", "tail": 0.5, "neck_fat": 1.2, "iris": Color(0.2, 0.65, 0.85), "c3": Color(0.85, 0.4, 0.1), "c4": Color(0.17, 0.17, 0.29)}],
	"hare": ["small", "brown hare", 34, 50, 210, "skittish", 10, 0, Color(0.55, 0.42, 0.28), Color(0.9, 0.85, 0.75), 0, {"ears": 0.7, "ear_kind": "long", "c3": Color(0.85, 0.5, 0.3)}],
	"fox": ["canine", "red fox", 46, 55, 180, "skittish", 20, 0, Color(0.85, 0.42, 0.15), Color(0.95, 0.92, 0.88), 0, {"ears": 0.25, "tail": 1.0, "model": "fox"}],
	"tortoise": ["shell", "Greek tortoise", 24, 9, 9, "slow", 40, 0, Color(0.42, 0.4, 0.22), Color(0.7, 0.6, 0.35), 2, {"shrooms": 4, "moss": 0.5, "c3": Color(0.9, 0.5, 0.2)}],
	"owl": ["bird", "little owl", 30, 0, 170, "bird", 10, 0, Color(0.3, 0.2, 0.15), Color(0.9, 0.79, 0.6), 0, {"form": "owl", "upright": 1.0, "wings": 1.2, "snout": 0.11, "head": 0.4, "head_y": 0.7, "head_z": 0.4, "eye_size": 1.1, "eyes_front": true, "eyespots": 1.0, "iris": Color(0.15, 0.75, 0.95), "c3": Color(0.85, 0.4, 0.12), "c4": Color(0.1, 0.27, 0.5), "own": {"eye_glow": 1.35}}],
	"eagle": ["bird", "golden eagle", 56, 0, 120, "soar", 30, 0, Color(0.35, 0.24, 0.14), Color(0.85, 0.65, 0.3), 0, {"wings": 2.4, "alt": 9.0, "snout": 0.26, "tufts": 0.2, "eyespots": 0.6, "c3": Color(0.2, 0.5, 0.7)}],
	"wolf": ["canine", "grey wolf", 66, 45, 165, "predator", 45, 9, Color(0.45, 0.45, 0.45), Color(0.82, 0.8, 0.75), 0, {"ears": 0.22, "herd": true, "mane": 0.55, "neck_fat": 1.3, "c3": Color(0.2, 0.24, 0.32), "own": {"chest": 0.3}}],
	"boar": ["heavy", "wild boar", 62, 35, 205, "predator", 60, 11, Color(0.28, 0.2, 0.15), Color(0.5, 0.4, 0.32), 0, {"horns": 2, "horn_kind": "tusk", "horn_len": 0.6, "horn_fat": 1.2, "snout": 0.55, "head": 0.56, "muzzle": "hoof", "coat": "fur", "quills": 8, "ears": 0.2, "c3": Color(0.85, 0.42, 0.12)}],
	"snake": ["serpent", "Aesculapian snake", 26, 22, 30, "predator", 15, 7, Color(0.8, 0.52, 0.26), Color(0.93, 0.82, 0.62), 0, {"form": "hooded_snake", "saddle": 2.0, "head_y": 1.42, "head_z": 0.0, "scale_size": 1.4, "iris": Color(0.2, 0.75, 1.0), "c3": Color(0.88, 0.38, 0.1), "c4": Color(0.13, 0.18, 0.33), "own": {"eye_glow": 1.4}}],
	"tigrokeros": ["hoof", "striped tigrokeros", 76, 42, 160, "grazer", 35, 7, Color(0.9, 0.55, 0.2), Color(0.12, 0.1, 0.08), 1, {"horns": 2, "horn_kind": "prong", "horn_len": 1.6, "ears": 0.2, "herd": true}],
	"mykelephas": ["heavy", "mushroom mammoth", 780, 60, 150, "calm", 600, 35, Color(0.45, 0.4, 0.38), Color(0.75, 0.2, 0.15), 2, {"cap": 1.0, "snout": 0.9, "horns": 2, "leg_len": 0.9, "herd": true, "model": "mammoth"}],   # (towering - 14 m; calm: it lets you walk among them)
	"triceratops": ["heavy", "triceratops", 80, 48, 190, "calm", 650, 40, Color(0.37, 0.285, 0.19), Color(0.70, 0.37, 0.12), 2, {"metres": 1.0, "apart": 14.0, "body": Vector3(2.5, 2.5, 6.0), "leg_len": 1.2, "herd": true, "shun": true, "model": "triceratops"}],   # (real size: 8 m long - its model's own metres; calm: it lets you walk among them - and levels its horns when hurt)
	"trex": ["heavy", "tyrannosaur", 80, 66, 225, "predator", 1600, 70, Color(0.53, 0.405, 0.225), Color(0.13, 0.10, 0.065), 2, {"metres": 1.0, "apart": 60.0, "body": Vector3(2.6, 3.0, 9.0), "leg_len": 2.0, "shun": true, "monster": true, "rampage": true, "model": "trex"}],   # (real size: 12 m long, 5 m tall - its model's own metres; a rampage: it goes for everything alive near it - you, the animals, the people - with its bite, its feet and its tail)
	"selas": ["hoof", "glowing selas stag", 116, 44, 175, "grazer", 40, 9, Color(0.88, 0.92, 0.95), Color(0.4, 0.9, 1.0), 2, {"antlers": 1.2, "ears": 0.22, "glow": 1.5, "spot_size": 0.8}],
	"capslug": ["grub", "capped slug", 66, 12, 12, "grazer", 50, 0, Color(0.5, 0.35, 0.55), Color(0.9, 0.6, 0.3), 2, {"cap": 0.85, "eye_stalks": 1.1, "wet": 1.0, "spot_size": 1.3}],
	"toad": ["small", "bubble toad", 40, 40, 170, "skittish", 12, 0, Color(0.35, 0.55, 0.25), Color(0.9, 0.85, 0.4), 2, {"neck": 0.0, "leg_len": 0.25, "tail": 0.0, "torso": "toad", "body": Vector3(0.66, 0.46, 0.76), "head": 0.42, "head_shape": Vector3(1.3, 0.78, 0.95), "head_y": -0.12, "snout": 0.12, "muzzle": "serpent", "eye_size": 1.1, "eye_up": 0.24, "bubble": 1.0, "wet": 1.0, "coat": "hide", "spot_size": 0.7, "iris": Color(0.85, 0.6, 0.15), "pupil": 1}],
	"pangolin": ["shell", "moss pangolin", 40, 20, 20, "slow", 50, 0, Color(0.3, 0.45, 0.22), Color(0.55, 0.7, 0.35), 2, {"tail": 1.0, "shell": 0.0, "scale_size": 2.6, "body": Vector3(0.7, 0.6, 1.25), "neck": 0.22, "snout": 0.34, "muzzle": "canine", "ears": 0.07, "moss": 0.25, "neck_fat": 1.5, "leg_w": 0.15, "own": {"tail_thickness": 2.3, "tail_angle": 20.0}}],
	"aeromanta": ["flyer", "aeromanta", 50, 0, 140, "soar", 30, 0, Color(0.24, 0.25, 0.43), Color(0.94, 0.8, 0.58), 0, {"wings": 2.6, "alt": 6.0, "model": "aeromanta"}],
	"jelly": ["drift", "sky jelly", 70, 14, 14, "drift", 20, 0, Color(0.9, 0.5, 0.75), Color(0.6, 0.85, 1.0), 2, {"glow": 1.2, "tentacles": 8, "tentacle_kind": "ribbon", "tentacle_len": 1.4, "frill": 4, "spot_size": 0.75}],
	"harpyx": ["bird", "harpyx raptor", 82, 50, 175, "predator", 50, 10, Color(0.4, 0.38, 0.4), Color(0.8, 0.25, 0.15), 0, {"leg_len": 0.8, "neck": 0.5, "snout": 0.3, "wings": 1.6, "herd": true, "tufts": 0.15, "c3": Color(0.8, 0.25, 0.15)}],
	"hoplorhino": ["heavy", "hoplorhino", 88, 28, 190, "predator", 130, 14, Color(0.55, 0.45, 0.3), Color(0.8, 0.65, 0.3), 1, {"horns": 1, "horn_len": 1.3, "shell": 0.6, "shell_kind": "bands", "ears": 0.16, "own": {"brow": 0.4}}],
	"mantis": ["insect", "giant mantis", 80, 30, 120, "predator", 40, 10, Color(0.4, 0.65, 0.25), Color(0.75, 0.85, 0.35), 0, {"neck": 0.6, "legs": 4, "raptor": 1.0, "leaf": 0.8, "head_shape": Vector3(1.3, 0.8, 0.75), "body": Vector3(0.36, 0.32, 1.3), "leg_span": Vector2(-0.3, 0.02), "leg_fan": 0.35, "antenna": 1.3}],
	"drakaina": ["serpent", "drakaina serpent", 62, 26, 60, "predator", 45, 10, Color(0.88, 0.66, 0.38), Color(0.97, 0.86, 0.62), 0, {"form": "drakaina", "saddle": 2.0, "crest": true, "dragon": 1, "iris": Color(0.3, 0.7, 1.0), "horn_c": Color(0.13, 0.19, 0.26), "horn_len": 1.35, "horn_fat": 1.3, "c3": Color(0.95, 0.45, 0.08), "c4": Color(0.17, 0.29, 0.47), "own": {"eye_glow": 1.3}}],   # (dragon: its look's version - a dragon's head, its scales, its slither; a living one rebuilt when it changes - CosmosCreature)
	"scarab": ["shell", "horned scarab", 54, 22, 60, "grazer", 40, 6, Color(0.15, 0.4, 0.35), Color(0.4, 0.8, 0.6), 0, {"legs": 6, "horns": 1, "horn_len": 0.8, "splay": true, "coat": "chitin", "neck": 0.0, "head": 0.24, "head_y": -0.3, "head_z": -0.07, "head_shape": Vector3(1.5, 0.7, 1.0), "pronotum": 1.0, "antenna": 0.6, "leg_fan": 0.4, "own": {"horn_rake": -40.0}}],
	"rhinobeetle": ["shell", "rhinoceros beetle", 58, 24, 60, "grazer", 45, 9, Color(0.12, 0.1, 0.1), Color(0.35, 0.25, 0.15), 0, {"legs": 6, "horns": 1, "horn_kind": "tusk", "horn_len": 2.6, "horn_fat": 1.5, "splay": true, "coat": "chitin", "neck": 0.0, "head": 0.24, "head_y": -0.3, "head_z": -0.07, "pronotum": 1.0, "antenna": 0.6, "leg_fan": 0.4, "horn_c": Color(0.16, 0.12, 0.1)}],
	"pillbug": ["shell", "mushroom pillbug", 48, 16, 16, "slow", 50, 0, Color(0.45, 0.45, 0.48), Color(0.85, 0.3, 0.2), 2, {"legs": 6, "shell_kind": "bands", "shrooms": 5, "c3": Color(0.85, 0.3, 0.2), "neck": 0.0, "head": 0.22, "head_y": -0.3, "head_z": -0.07, "antenna": 0.9, "leglets": 4, "splay": true}],
	"leafbug": ["insect", "leaf bug", 46, 20, 20, "slow", 30, 0, Color(0.35, 0.6, 0.2), Color(0.6, 0.8, 0.3), 1, {"leaf": 1.0, "body": Vector3(0.55, 0.24, 1.2), "leg_fan": 0.4, "antenna": 1.2}],
	"moth": ["flyer", "peacock moth", 52, 30, 30, "drift", 8, 0, Color(0.5, 0.35, 0.25), Color(0.3, 0.5, 0.9), 2, {"wings": 1.8, "alt": 1.6}],
	"firefly": ["flyer", "firefly", 20, 30, 30, "drift", 4, 0, Color(0.2, 0.2, 0.15), Color(1.0, 0.95, 0.4), 0, {"wings": 0.8, "alt": 1.4, "glow": 2.0, "herd": true, "lamp": 1.0, "c3": Color(0.8, 1.0, 0.3), "wing_chord": 0.7}],
	"dragonfly": ["flyer", "dragonfly", 40, 60, 60, "drift", 6, 0, Color(0.03, 0.4, 0.5), Color(0.4, 0.9, 0.85), 0, {"wings": 1.5, "alt": 1.2, "model": "dragonfly"}],
	"spider": ["insect", "giant spider", 50, 30, 140, "predator", 30, 8, Color(0.12, 0.1, 0.1), Color(0.6, 0.15, 0.1), 2, {"legs": 8, "tail": 0.0, "body": Vector3(0.6, 0.45, 0.9), "torso": "spider", "antenna": 0.0, "head": 0.2, "head_y": -0.22, "head_z": 0.03, "eyes_n": 8, "leg_span": Vector2(-0.34, -0.1), "leg_fan": 0.8, "iris": Color(0.05, 0.04, 0.04), "spot_size": 1.2}],
	"centipede": ["grub", "giant centipede", 40, 30, 120, "predator", 35, 8, Color(0.55, 0.15, 0.08), Color(0.85, 0.55, 0.2), 1, {"legs": 6, "leg_len": 0.2, "splay": true, "body": Vector3(0.35, 0.25, 2.4), "leglets": 12, "antenna": 1.8, "cerci": 1.0}],
	"phasma": ["insect", "stick phasma", 70, 15, 40, "grazer", 25, 0, Color(0.45, 0.35, 0.2), Color(0.55, 0.45, 0.25), 0, {"body": Vector3(0.15, 0.15, 1.8), "leg_len": 0.9, "leg_fan": 0.3, "antenna": 1.6}],
	"mykospider": ["insect", "myko spider", 60, 25, 130, "predator", 40, 9, Color(0.9, 0.88, 0.82), Color(0.8, 0.3, 0.2), 2, {"legs": 8, "cap": 0.6, "cap_z": 0.2, "tail": 0.0, "torso": "spider", "antenna": 0.0, "head": 0.2, "head_y": -0.22, "head_z": 0.03, "eyes_n": 6, "leg_span": Vector2(-0.34, -0.1), "leg_fan": 0.8, "iris": Color(0.05, 0.04, 0.04)}],
	"grub": ["grub", "grub", 36, 12, 12, "grazer", 25, 0, Color(0.9, 0.85, 0.7), Color(0.75, 0.6, 0.45), 1, {}],
	# Ice worlds ("ic").
	"icestag": ["hoof", "ice stag", 120, 44, 175, "grazer", 45, 9, Color(0.78, 0.85, 0.92), Color(0.5, 0.75, 1.0), 0, {"antlers": 1.3, "antler_kind": "crystal", "ears": 0.22, "glow": 0.5, "herd": true, "neck_fat": 1.25, "own": {"chest": 0.45, "tail_tuft": 0.6}}],
	"shardcrawler": ["shell", "shard crawler", 40, 20, 60, "grazer", 40, 0, Color(0.6, 0.75, 0.9), Color(0.85, 0.95, 1.0), 2, {"legs": 6, "splay": true, "shards": 9, "shard_size": 1.3, "glow": 0.4, "neck": 0.0, "head": 0.24, "head_y": -0.3, "head_z": -0.07, "leg_fan": 0.4}],
	"icehare": ["small", "ice hare", 34, 50, 210, "skittish", 10, 0, Color(0.95, 0.96, 0.98), Color(0.75, 0.82, 0.9), 0, {"ears": 0.55, "ear_kind": "long", "c3": Color(0.9, 0.75, 0.75)}],
	"starcrawler": ["insect", "star crawler", 36, 25, 60, "grazer", 30, 0, Color(0.2, 0.3, 0.55), Color(0.6, 0.85, 1.0), 2, {"glow": 1.0, "legs": 10, "torso": "disc", "body": Vector3(0.85, 0.26, 0.85), "tail": 0.0, "antenna": 0.0, "leg_span": Vector2(-0.2, 0.2), "leg_fan": 1.25, "leg_len": 0.4, "head": 0.18, "head_y": -0.15, "head_z": -0.04, "spot_size": 0.6}],
	"frostray": ["flyer", "frost ray", 48, 0, 120, "soar", 25, 0, Color(0.7, 0.82, 0.95), Color(0.95, 0.98, 1.0), 0, {"wings": 2.4, "alt": 4.0, "wing_kind": "ray", "body": Vector3(0.5, 0.2, 0.9), "tail": 1.3, "antenna": 0.0, "own": {"tail_thickness": 0.45}}],
	"wisp": ["drift", "ice wisp", 40, 14, 30, "drift", 10, 0, Color(0.7, 0.95, 1.0), Color(0.9, 1.0, 1.0), 0, {"glow": 2.0, "herd": true, "body": Vector3(0.6, 0.6, 0.6), "tentacles": 5, "tentacle_kind": "ribbon", "tentacle_len": 1.3}],
	"frostbeast": ["heavy", "frost beast", 140, 22, 140, "predator", 220, 20, Color(0.9, 0.92, 0.95), Color(0.55, 0.65, 0.75), 0, {"horns": 2, "horn_kind": "swept", "horn_len": 1.9, "horn_fat": 1.7, "horn_c": Color(0.62, 0.68, 0.74), "coat": "wool", "leg_len": 0.9, "monster": true, "muzzle": "hoof", "snout": 0.4, "ears": 0.14, "shards": 5, "shard_size": 0.8, "own": {"hump": 0.85, "chest": 0.5, "brow": 0.5, "tail_tuft": 0.6}}],
	"frostwolf": ["canine", "frost wolf", 70, 45, 170, "predator", 50, 10, Color(0.88, 0.92, 0.96), Color(0.6, 0.7, 0.85), 0, {"ears": 0.22, "herd": true, "mane": 0.45, "neck_fat": 1.35, "c3": Color(0.75, 0.85, 0.95), "own": {"chest": 0.35}}],
	"strider": ["insect", "ice strider", 110, 35, 90, "grazer", 40, 0, Color(0.6, 0.7, 0.8), Color(0.3, 0.4, 0.55), 0, {"legs": 4, "leg_len": 1.6, "splay": false, "body": Vector3(0.4, 0.3, 0.95), "shards": 3, "shard_size": 0.9, "antenna": 1.4}],
	"scuttler": ["insect", "scuttler", 36, 30, 150, "skittish", 15, 0, Color(0.4, 0.5, 0.6), Color(0.8, 0.85, 0.9), 2, {"legs": 6, "leg_fan": 0.5, "body": Vector3(0.52, 0.28, 0.95), "cerci": 1.0, "spot_size": 0.7}],
	"bubblespider": ["insect", "bubble spider", 50, 25, 120, "predator", 35, 8, Color(0.55, 0.75, 0.9), Color(0.9, 0.95, 1.0), 2, {"legs": 8, "glow": 0.5, "tail": 0.0, "torso": "spider", "coat": "jelly", "antenna": 0.0, "eyes_n": 8, "leg_span": Vector2(-0.34, -0.1), "leg_fan": 0.8, "iris": Color(0.1, 0.2, 0.35), "spot_size": 0.9}],
	"icewyrm": ["serpent", "ice wyrm", 80, 26, 80, "predator", 90, 14, Color(0.75, 0.85, 0.95), Color(0.4, 0.55, 0.8), 1, {"crest": true, "horns": 2, "horn_kind": "swept", "horn_len": 1.3, "horn_c": Color(0.7, 0.8, 0.9)}],
	# Volcanic worlds ("vo"): fierce.
	"magmabehemoth": ["heavy", "magma behemoth", 180, 20, 110, "predator", 400, 28, Color(0.15, 0.12, 0.12), Color(1.0, 0.4, 0.1), 1, {"glow": 1.5, "horns": 2, "horn_kind": "swept", "horn_len": 1.6, "horn_fat": 1.7, "coat": "rock", "monster": true, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12), "own": {"hump": 0.7, "back_plates": 5, "jaw": 0.5, "brow": 0.6}}],
	"cinderstalker": ["canine", "cinder stalker", 80, 45, 180, "predator", 90, 14, Color(0.2, 0.15, 0.13), Color(1.0, 0.5, 0.15), 1, {"glow": 0.9, "tail_kind": "whip", "coat": "hide", "neck_fat": 1.2, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12), "own": {"back_spines": 7, "tail_spikes": 4}}],
	"obsidianmantis": ["insect", "obsidian mantis", 90, 30, 130, "predator", 80, 16, Color(0.08, 0.08, 0.1), Color(0.9, 0.3, 0.1), 0, {"neck": 0.6, "legs": 4, "glow": 0.6, "raptor": 1.15, "shards": 4, "shard_size": 0.7, "head_shape": Vector3(1.3, 0.8, 0.75), "body": Vector3(0.36, 0.32, 1.3), "leg_span": Vector2(-0.3, 0.02), "leg_fan": 0.35, "antenna": 1.3, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"bloater": ["drift", "ash bloater", 70, 10, 20, "drift", 40, 0, Color(0.35, 0.3, 0.28), Color(1.0, 0.55, 0.2), 2, {"glow": 0.8, "body": Vector3(1.1, 1.0, 1.1), "tentacles": 9, "tentacle_len": 0.34, "vents": 4, "vent_size": 0.6, "spot_size": 1.2, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"lavaserpent": ["serpent", "lava serpent", 70, 26, 70, "predator", 100, 16, Color(0.15, 0.1, 0.08), Color(1.0, 0.45, 0.1), 1, {"glow": 1.5, "crest": true, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"ventcrab": ["shell", "vent crab", 50, 22, 80, "grazer", 70, 10, Color(0.45, 0.2, 0.12), Color(0.9, 0.5, 0.2), 0, {"legs": 8, "splay": true, "glow": 0.7, "pincers": 1.0, "eye_stalks": 1.3, "vents": 3, "vent_size": 0.7, "body": Vector3(1.0, 0.42, 0.8), "neck": 0.0, "head": 0.2, "head_y": -0.25, "head_z": -0.06, "leg_fan": 0.5, "leg_span": Vector2(-0.2, 0.3), "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"pyrohound": ["canine", "pyrohound", 70, 50, 190, "predator", 80, 13, Color(0.2, 0.12, 0.1), Color(1.0, 0.35, 0.1), 1, {"glow": 1.0, "herd": true, "ears": 0.22, "mane": 0.8, "neck_fat": 1.25, "c3": Color(1.0, 0.5, 0.12), "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"ashwraith": ["drift", "ash wraith", 110, 20, 60, "predator", 70, 12, Color(0.2, 0.2, 0.22), Color(0.9, 0.5, 0.3), 2, {"glow": 0.7, "body": Vector3(0.7, 1.25, 0.7), "tentacles": 7, "tentacle_kind": "ribbon", "tentacle_len": 1.7, "spot_size": 0.8, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"basaltgolem": ["heavy", "basalt golem", 210, 20, 120, "predator", 480, 32, Color(0.18, 0.17, 0.18), Color(1.0, 0.45, 0.15), 1, {"glow": 1.0, "coat": "rock", "monster": true, "leg_len": 0.9, "head": 0.42, "shards": 7, "shard_size": 1.1, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12), "own": {"hump": 1.0, "chest": 0.6, "brow": 0.7, "thighs": 0.4}}],
	"emberqueen": ["flyer", "ember swarm queen", 160, 44, 210, "predator", 200, 12, Color(0.25, 0.12, 0.08), Color(1.0, 0.6, 0.2), 0, {"wings": 3.0, "alt": 3.0, "glow": 1.5, "monster": true, "wing_chord": 0.55, "stinger": 1.2, "lamp": 0.9, "antenna": 1.5, "body": Vector3(0.28, 0.28, 1.0), "c3": Color(1.0, 0.55, 0.15), "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"cratermaw": ["grub", "crater maw", 140, 22, 110, "predator", 160, 18, Color(0.3, 0.22, 0.18), Color(1.0, 0.4, 0.15), 1, {"glow": 0.8, "coat": "rock", "monster": true, "maw": 1.0, "head": 0.44, "vents": 3, "vent_size": 0.5, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12)}],
	"fumaroletitan": ["heavy", "fumarole titan", 220, 22, 165, "predator", 560, 36, Color(0.22, 0.2, 0.2), Color(1.0, 0.55, 0.2), 1, {"glow": 1.2, "horns": 2, "horn_len": 1.2, "horn_fat": 1.5, "coat": "rock", "monster": true, "vents": 5, "vent_size": 1.0, "molten": 1.0, "horn_c": Color(0.14, 0.12, 0.12), "own": {"chest": 0.5, "thighs": 0.45, "back_spines": 4}}],
}
const SETS := {
	"fo": ["goat", "sheep", "deer", "donkey", "hare", "fox", "tortoise", "owl", "eagle", "wolf", "boar", "snake", "tigrokeros", "triceratops",
		"selas", "capslug", "toad", "pangolin", "aeromanta", "jelly", "harpyx", "hoplorhino", "mantis", "drakaina", "scarab", "rhinobeetle",
		"pillbug", "leafbug", "moth", "firefly", "dragonfly", "spider", "centipede", "phasma", "mykospider", "grub"],
	"ic": ["icestag", "shardcrawler", "icehare", "starcrawler", "frostray", "wisp", "frostbeast", "frostwolf", "strider", "scuttler", "bubblespider", "icewyrm"],
	"vo": ["magmabehemoth", "cinderstalker", "obsidianmantis", "bloater", "lavaserpent", "ventcrab", "pyrohound", "ashwraith", "basaltgolem", "emberqueen", "cratermaw", "fumaroletitan"]}
## A set's great beast: [species, the share of its worlds that have one] - on a roll of its own after the world's
## species are picked, so the worlds keep the animals they had (the forest worlds' tyrannosaur).
## Each kind of animal is its own kind of world's: the "fo" set the earth-like ones' (green land, seas - "ocean"),
## "ic" the ice worlds', "vo" the volcanic ones' - the dinosaurs only on the earth-like.
const APEX := {"fo": ["trex", 0.3]}
## A great beast's prey, on its world with it.
const APEX_PREY := {"trex": "triceratops"}
## The plant eaters a set's worlds never lack: [these, how many of them at least] - seen in the open, in herds.
const KINDS_V := 2   # (raised when design() picks otherwise: a running game asks it again)
const GRAZERS := {"fo": [["goat", "sheep", "deer", "donkey", "hare", "tortoise", "pangolin"], 5], "ic": [["icestag", "icehare", "scuttler", "wisp"], 3],
	"vo": [["ventcrab", "bloater"], 2]}
## The 2D game's tempers -> the 3D creature's (how it behaves).
const TEMPERS := {"calm": "calm", "grazer": "grazer", "skittish": "skittish", "predator": "predator", "slow": "grazer", "bird": "skittish", "soar": "skittish", "drift": "grazer"}


## One of the 2D game's species, built for CosmosCreature (`plan`: on another body plan - Morpheas's).
## What species `id` looks like now: its row's shape and colours, with its look (creature_beasts.gd) over them.
static func looks(id: String) -> Dictionary:
	var sp: Array = SPECIES[id]
	var out: Dictionary = (sp[11] as Dictionary).duplicate()
	out["c1"] = sp[8]
	out["c2"] = sp[9]
	out["pattern"] = sp[10]
	if not out.has("model"):
		out.merge(BEASTS.look(id), true)
	return out


static func species(id: String, rng: RandomNumberGenerator, plan := "") -> Dictionary:
	var sp: Array = SPECIES[id]
	var k: Dictionary = (PLANS[plan if PLANS.has(plan) else sp[0]] as Dictionary).duplicate()
	k["plan"] = plan if PLANS.has(plan) else sp[0]   # (CreatureLook: its torso, its coat, its feet)
	k.merge(sp[11], true)
	var lk: Dictionary = {} if k.has("model") else BEASTS.look(id)   # (what it looks like: creature_beasts.gd)
	k.merge(lk, true)
	var b: Vector3 = k["body"]
	var height_m := float(sp[2]) / 55.0
	var size := height_m / float(k.get("stand", maxf(float(k["leg_len"]) + b.y, 0.3)))   # ("stand": how tall it stands, its units - when that is not its legs and body)
	if k.has("metres"):   # (a model made in metres - a dinosaur: its true size)
		size = float(k["metres"])
	var mon := bool(k.get("monster", false))
	k.merge({"name": sp[1], "id": id, "temper": TEMPERS.get(sp[5], "grazer"), "temper2d": sp[5], "size": size, "monster": mon,
		"horns": int(k.get("horns", 0)), "crest": bool(k.get("crest", false)),
		"c1": lk.get("c1", sp[8]), "c2": lk.get("c2", sp[9]), "pattern": lk.get("pattern", sp[10]),
		"eyes": (lk.get("c2", sp[9]) as Color) if float(k.get("glow", 0.0)) > 0.0 and not lk.has("iris") else Color(0.1, 0.08, 0.05),
		"walk": maxf(float(sp[3]) / 30.0, 0.3), "run": maxf(float(sp[4]) / 30.0, 0.4), "hp": float(sp[6]), "bite": float(sp[7]),
		"scale": 1.0, "herd": bool(k.get("herd", false)) or (sp[5] == "grazer" and rng.randf() < 0.4)}, true)
	return k


## (Morpheas) Species `id` as its properties `vals` (AssetProps.values) make it: on its plan, its size, colours, glow
## and eyes as they say, then its parts' own (CreatureLook.prepared). Each only when moved: the species as it is.
static func shaped(id: String, rng: RandomNumberGenerator, vals: Dictionary) -> Dictionary:
	var pi := int(vals.get("plan", 0))
	var k := species(id, rng, str(PLANS.keys()[pi - 1]) if pi > 0 else "")
	var f := func(key: String, def: float) -> float: return float(vals.get(key, def))
	if f.call("species_size", 1.0) != 1.0:
		k["size"] = float(k["size"]) * f.call("species_size", 1.0)
	for e in [["c1", "coat"], ["c2", "marking"]]:
		var h: float = f.call(e[1] + "_hue", 0.0)
		var sat: float = f.call(e[1] + "_saturation", 1.0)
		var val: float = f.call(e[1] + "_value", 1.0)
		if h != 0.0 or sat != 1.0 or val != 1.0:
			var c: Color = k[e[0]]
			k[e[0]] = Color.from_hsv(fposmod(c.h + h, 1.0), clampf(c.s * sat, 0.0, 1.0), clampf(c.v * val, 0.0, 1.0))
	if int(vals.get("markings", 0)) != 0:
		k["pattern"] = int(vals["markings"]) - 1
	if f.call("glow", 0.0) != 0.0:
		k["glow"] = float(k.get("glow", 0.0)) + f.call("glow", 0.0)
	if f.call("eye_colour", 0.0) != 0.0 or f.call("eye_brightness", 1.0) != 1.0:
		var ec: Color = k["eyes"]
		if f.call("eye_colour", 0.0) != 0.0:
			ec = Color.from_hsv(fposmod(ec.h + f.call("eye_colour", 0.0), 1.0), maxf(ec.s, 0.5), maxf(ec.v, 0.1))
		var eb: float = f.call("eye_brightness", 1.0)
		k["eyes"] = Color(ec.r * eb, ec.g * eb, ec.b * eb, ec.a)
	return CreatureLook.prepared(k, vals)


## Which of the 2D game's sets live on a planet of this type.
static func set_of(type: String, shape: PlanetShape) -> String:
	match type:
		"ocean", "thalassa":
			return "fo"
		"ice", "krystallos":
			return "ic"
		"volcanic", "akrotiri":
			return "vo"
	if shape.sea == 1:
		return "fo"
	if shape.sea == 2:
		return "ic"
	if shape.sea == 3:
		return "vo"
	return ""


static func design(shape: PlanetShape, seed: int, type: String) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 97 + 11
	# The 2D game's animals where it had them: a few species of the planet's
	# set, at least one hunter among them.
	var set := set_of(type, shape)
	if set != "":
		var pool: Array = (SETS[set] as Array).duplicate()
		var pick: Array = []
		var want := 7 if set == "fo" else 5
		while pick.size() < want and not pool.is_empty():
			pick.append(pool.pop_at(rng.randi() % pool.size()))
		if not pick.any(func(i): return str(SPECIES[i][5]) == "predator"):
			for i in pool:
				if str(SPECIES[i][5]) == "predator":
					pick[pick.size() - 1] = i
					break
		var out: Array = []
		for i in pick:
			out.append(species(i, rng))
		if APEX.has(set):
			var arng := RandomNumberGenerator.new()
			arng.seed = seed * 131 + 71
			if arng.randf() < float(APEX[set][1]):
				out.append(species(str(APEX[set][0]), arng))
				var prey: String = APEX_PREY.get(str(APEX[set][0]), "")   # (its prey with it: a tyrannosaur's world has its triceratops)
				if prey != "" and not out.any(func(k): return str(k.get("id", "")) == prey):
					out.append(species(prey, arng))
		if GRAZERS.has(set):   # (on a roll of its own, after the rest: the worlds keep the animals they had)
			var grng := RandomNumberGenerator.new()
			grng.seed = seed * 173 + 29
			var ids := out.map(func(k): return str(k.get("id", "")))
			var more: Array = (GRAZERS[set][0] as Array).filter(func(i): return not ids.has(i))
			var lack: int = int(GRAZERS[set][1]) - ((GRAZERS[set][0] as Array).size() - more.size())
			while lack > 0 and not more.is_empty():
				lack -= 1
				out.append(species(more.pop_at(grng.randi() % more.size()), grng))
		return out
	var n: int = COUNT_BY_TYPE.get(type, 2)
	var L := shape.look
	var base: Color = L.get("land_mid", Color(0.5, 0.45, 0.35))
	var out: Array = []
	for i in n:
		var temper := "grazer"
		if i == n - 1 and n > 1:
			temper = "predator"
		elif i == 1:
			temper = "skittish"
		elif n == 1:
			temper = "predator" if rng.randf() < 0.5 else "grazer"
		var legs: int = [4, 4, 2, 6, 0][rng.randi() % 5] if temper != "skittish" else [2, 4][rng.randi() % 2]
		var size := rng.randf_range(0.6, 1.4)
		if temper == "predator":
			size = rng.randf_range(1.2, 2.0)
		var monster := temper == "predator" and rng.randf() < 0.55
		var c1 := Color.from_hsv(fmod(base.h + rng.randf_range(-0.15, 0.15) + (0.5 if rng.randf() < 0.3 else 0.0), 1.0),
			clampf(base.s + rng.randf_range(-0.2, 0.3), 0.15, 0.85), rng.randf_range(0.35, 0.8))
		var c2 := Color.from_hsv(fmod(c1.h + rng.randf_range(0.05, 0.5), 1.0), rng.randf_range(0.2, 0.9), rng.randf_range(0.2, 0.95))
		if temper == "predator":
			c1 = c1.darkened(0.25)
		var name := ""
		for k in rng.randi_range(2, 3):
			name += SYL[rng.randi() % SYL.size()]
		name = (name + TAILS[rng.randi() % TAILS.size()]).capitalize()
		out.append({
			"name": name, "temper": temper, "legs": legs, "size": size, "monster": monster,
			"body": Vector3(rng.randf_range(0.5, 0.9), rng.randf_range(0.45, 0.8), rng.randf_range(1.0, 1.8)),
			"leg_len": rng.randf_range(0.5, 1.1) if legs > 0 else 0.0,
			"leg_w": rng.randf_range(0.1, 0.2),
			"neck": rng.randf_range(0.0, 1.0) if legs != 2 else rng.randf_range(0.2, 0.6),
			"head": rng.randf_range(0.28, 0.5),
			"snout": rng.randf_range(0.0, 0.6),
			"tail": rng.randf_range(0.0, 1.4),
			"horns": rng.randi_range(0, 2) if rng.randf() < 0.5 else 0,
			"crest": rng.randf() < 0.3,
			"c1": c1, "c2": c2, "pattern": rng.randi() % 3, "eyes": Color.from_hsv(rng.randf(), 0.8, 1.0),
			"walk": rng.randf_range(1.4, 2.6) * size, "run": rng.randf_range(5.0, 8.5) * (1.0 if temper != "predator" else 0.85) * sqrt(size),
			"hp": (40.0 if temper != "predator" else 90.0) * size * (2.5 if monster else 1.0),
			"bite": 9.0 * size * (1.8 if monster else 1.0),
			"scale": rng.randf_range(2.6, 3.6) if monster else 1.0,
			"herd": temper == "grazer" and rng.randf() < 0.7,
		})
	return out


static func label(kind: Dictionary) -> String:
	if kind.has("id"):
		return str(kind["name"]).capitalize()
	var t: String = {"grazer": "grazer", "skittish": "skittish", "predator": "predator"}[kind["temper"]]
	return "%s (%s)" % [kind["name"], "monster" if kind["monster"] else t]
