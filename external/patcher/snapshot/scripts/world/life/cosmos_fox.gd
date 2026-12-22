class_name CosmosFox
extends RefCounted
## The red fox (CosmosFauna "fox", kind "model": "fox") - its own model and
## motion, not the generic canine: one shared skinned mesh (one surface, one
## draw call; made on a worker like the dragonfly's) over a 26-bone rig each fox
## builds for itself (Rig):
##  - a lean body (deep chest, tucked waist), a neck with a white throat, the
##    head: a narrow skull, a long pointed muzzle (its lower half and the chin
##    white), a black nose, whiskers, amber eyes with slit pupils, big upright
##    triangular ears with black backs; slender legs in black stockings on small
##    paws; a big bushy tail with a white tip;
##  - the coat (fox.gdshader): soft wrapped light, fur strands along each part
##    (UV: round, along), a rim of light, the colours from COLOR (r white,
##    g black, b eye; a: an eye's depth to its pupil, 0.5 the glossy nose).
## Rig.step() moves it: a 4-beat walk, the trot (diagonal pairs - its main gait),
## a gallop when it flees, chosen and blended by speed; standing about it looks
## round, flicks its ears, sways its tail, sniffs the ground, sits, and now and
## then leaps in its high mousing pounce. Unit space (y up from the ground,
## forward -z); CosmosCreature scales it by the species' size.

const SHADER := preload("res://shaders/world/fox.gdshader")
## Its mesh's extra channel: CUSTOM0 - each vertex's rest place and how far it faces up (the coat's detail and shading).
const FORMAT := Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
## The ECurve cages (track D6, on since S4: creature_ec.gd).
const CEC := preload("res://scripts/world/life/creature_ec.gd")

## The bones: [name, parent, rest position (unit space, global)].
const BONES := [
	["pelvis", -1, Vector3(0, 0.76, 0.3)],
	["chest", 0, Vector3(0, 0.76, -0.3)],
	["neck", 1, Vector3(0, 0.82, -0.5)],
	["head", 2, Vector3(0, 1.0, -0.72)],
	["ear_l", 3, Vector3(-0.07, 1.1, -0.78)],
	["ear_r", 3, Vector3(0.07, 1.1, -0.78)],
	["tail0", 0, Vector3(0, 0.8, 0.62)],
	["tail1", 6, Vector3(0, 0.72, 0.84)],
	["tail2", 7, Vector3(0, 0.58, 1.04)],
	["tail3", 8, Vector3(0, 0.44, 1.18)],
	["fl_up", 1, Vector3(-0.1, 0.72, -0.4)],
	["fl_low", 10, Vector3(-0.1, 0.42, -0.36)],
	["fl_wrist", 11, Vector3(-0.1, 0.1, -0.38)],
	["fl_paw", 12, Vector3(-0.1, 0.035, -0.39)],
	["fr_up", 1, Vector3(0.1, 0.72, -0.4)],
	["fr_low", 14, Vector3(0.1, 0.42, -0.36)],
	["fr_wrist", 15, Vector3(0.1, 0.1, -0.38)],
	["fr_paw", 16, Vector3(0.1, 0.035, -0.39)],
	["hl_hip", 0, Vector3(-0.11, 0.75, 0.42)],
	["hl_stifle", 18, Vector3(-0.11, 0.44, 0.28)],
	["hl_hock", 19, Vector3(-0.11, 0.22, 0.48)],
	["hl_paw", 20, Vector3(-0.11, 0.04, 0.45)],
	["hr_hip", 0, Vector3(0.11, 0.75, 0.42)],
	["hr_stifle", 22, Vector3(0.11, 0.44, 0.28)],
	["hr_hock", 23, Vector3(0.11, 0.22, 0.48)],
	["hr_paw", 24, Vector3(0.11, 0.04, 0.45)],
]
enum { PELVIS, CHEST, NECK, HEAD, EAR_L, EAR_R, TAIL0, TAIL1, TAIL2, TAIL3,
	FL_UP, FL_LOW, FL_WRIST, FL_PAW, FR_UP, FR_LOW, FR_WRIST, FR_PAW,
	HL_HIP, HL_STIFLE, HL_HOCK, HL_PAW, HR_HIP, HR_STIFLE, HR_HOCK, HR_PAW }

## What it's like (AssetProps - Morpheas's sliders; each at its default the game's fox): its coat's colours.
const PROPS := [
	["Coat", [
		["white_amount", 1.0, 0.0, 1.6, "How much of its coat is white: the belly, the chest, the throat, the tail's tip (x its own)."],
		["black_amount", 1.0, 0.0, 1.6, "How much of its coat is black: the stockings, the ears' backs (x its own)."],
	]],
]

## Its parts (AssetParts): the body, the head, its ruffs and eyes, the muzzle, its nose and whiskers, the ears,
## the legs and the brush - each with its own properties (and the shared shape and warp); each separate piece (an
## ear, an eye, a leg, a ruff) a part of its own.
const PARTS := [
	["body", "Body", "Animal bodies", [
		["Frame", [
			["body_length", 1.0, 0.7, 1.5, "The body's length from the rump to the chest (x its own)."],
			["body_width", 1.0, 0.6, 1.6, "The body's width (x its own)."],
			["body_depth", 1.0, 0.6, 1.6, "The body's depth from the back to the belly (x its own)."],
			["rump_end", 1.0, 0.3, 3.0, "How full the rump's end is, under the tail (x its own)."],
			["rump_size", 1.0, 0.6, 1.6, "The haunches' size (x their own)."],
			["waist", 1.0, 0.6, 1.5, "The tucked waist: slimmer (under 1) or fuller (over 1)."],
			["chest_depth", 1.0, 0.6, 1.6, "The deep chest's size (x its own)."],
			["chest_end", 1.0, 0.4, 2.0, "How full the chest is where the neck joins (x its own)."],
		]],
		["Line", [
			["back_arch", 0.0, -0.06, 0.08, "The back arched up (over 0) or sagging (under 0) (units)."],
			["chest_drop", 0.0, -0.06, 0.1, "The chest carried lower (over 0) or higher (under 0) (units)."],
			["hip_height", 0.0, -0.06, 0.08, "The hips raised (over 0) or lowered (under 0) (units)."],
			["body_sides", 26, 10, 48, "Points round each of the body's rings."],
		]],
		["Coat", [
			["belly_white", 1.0, 0.0, 1.17, "How white the belly is (x its own)."],
			["chest_white", 1.0, 0.0, 1.0, "The white bib on the chest (x its own; 0 none)."],
			["white_line", 0.0, -0.4, 0.3, "How far up the flanks the belly's white reaches (over 0 higher)."],
		]],
	]],
	["head", "Head", "Animal heads", [
		["Neck", [
			["neck_length", 1.0, 0.6, 1.8, "The neck's length (x its own): the head carried further out."],
			["neck_thickness", 1.0, 0.6, 1.6, "The neck's thickness (x its own)."],
			["throat_white", 1.0, 0.0, 1.0, "The white throat (x its own; 0 none)."],
		]],
		["Skull", [
			["skull_size", 1.0, 0.7, 1.5, "The skull's size (x its own)."],
			["skull_width", 1.0, 0.7, 1.5, "The skull's width (x its own)."],
			["skull_height", 1.0, 0.7, 1.5, "The skull's height (x its own)."],
			["skull_length", 1.0, 0.7, 1.5, "The skull's length (x its own)."],
			["head_sides", 16, 8, 32, "Points round each of the skull's rings."],
		]],
		["Shape", [
			["skull_rings", 10, 4, 24, "Rings along the skull."],
			["neck_sides", 20, 8, 40, "Points round each of the neck's rings."],
			["skull_lift", 0.0, -0.03, 0.03, "The skull set higher or lower on the neck (units)."],
			["skull_forward", 0.0, -0.03, 0.04, "The skull set further forward (units)."],
			["cheek_white", 1.0, 0.0, 1.0, "The white of the cheeks and chin (x its own)."],
			["neck_arch", 0.0, -0.04, 0.05, "The neck arched up (over 0) or down in its middle (units)."],
			["neck_tilt", 0.0, -0.05, 0.05, "The neck's middle drawn back (over 0) or forward (units)."],
		]],
	]],
	["ruffs", "Ruff", "Animal fur", [
		["Shape", [
			["ruff_size", 1.0, 0.3, 2.0, "The ruffs of fur on the cheeks (x their own)."],
			["ruff_width", 1.0, 0.5, 2.0, "The ruffs' width (x their own)."],
			["ruff_height", 1.0, 0.5, 2.0, "The ruffs' height (x their own)."],
			["ruff_length", 1.0, 0.5, 2.0, "The ruffs' length, front to back (x their own)."],
			["ruff_rings", 6, 3, 16, "Rings round each ruff."],
			["ruff_sides", 10, 4, 24, "Points round each of a ruff's rings."],
		]],
		["Set", [
			["ruff_spread", 1.0, 0.5, 1.8, "How far out the ruffs stand (x their own)."],
			["ruff_drop", 0.0, -0.03, 0.04, "The ruffs hanging lower (over 0) or higher (units)."],
			["ruff_forward", 0.0, -0.04, 0.04, "The ruffs set further forward (units)."],
			["ruff_tilt", 0.0, -0.6, 0.6, "The ruffs tipped up or down."],
			["ruff_angle", 0.0, -0.6, 0.6, "The ruffs turned out (over 0) or in."],
		]],
		["Coat", [
			["ruff_white", 1.0, 0.0, 1.0, "How white the ruffs are (x their own)."],
			["ruff_dark", 0.0, 0.0, 1.0, "Dark fur through the ruffs."],
			["ruff_line", 0.0, -0.4, 0.4, "How far up the ruffs the white reaches (under 0 higher)."],
			["ruff_soft", 1.0, 0.2, 2.5, "How softly the white fades into the red (x its own)."],
		]],
	], ["L", "R"]],
	["eyes", "Eye", "Animal eyes", [
		["Shape", [
			["eye_size", 1.0, 0.5, 2.2, "The eyes' size (x their own)."],
			["eye_width", 1.0, 0.5, 2.0, "The eyes' width (x their own)."],
			["eye_tall", 1.0, 0.5, 2.0, "The eyes' height (x their own)."],
			["eye_depth", 1.0, 0.5, 2.0, "The eyes' depth (x their own)."],
			["eye_rings", 6, 3, 16, "Rings round each eye."],
			["eye_sides", 12, 4, 24, "Points round each of an eye's rings."],
		]],
		["Set", [
			["eye_spacing", 1.0, 0.7, 1.4, "How far apart the eyes are (x their own)."],
			["eye_height", 0.0, -0.03, 0.03, "The eyes higher or lower on the head (units)."],
			["eye_forward", 0.0, -0.03, 0.03, "The eyes set further forward (units)."],
			["eye_angle", 1.0, 0.0, 2.0, "How far out to the sides the eyes look (x their own)."],
			["eye_tilt", 0.0, -0.5, 0.5, "The eyes looking up (over 0) or down."],
			["eye_slant", 0.0, -0.02, 0.02, "The eyes slanted: one side higher than the other (units)."],
			["eye_sink", 0.0, -0.01, 0.015, "The eyes sunk into the head (over 0) or standing out (units)."],
		]],
		["Colour", [
			["eye_pupil", 1.0, 0.3, 2.0, "How far the dark pupil reaches over the eye (x its own)."],
			["eye_amber", 1.0, 0.0, 1.0, "How amber the eyes are (x their own)."],
		]],
	], ["L", "R"]],
	["muzzle", "Muzzle", "Animal snouts", [
		["Shape", [
			["muzzle_length", 1.0, 0.5, 1.8, "The muzzle's length (x its own)."],
			["muzzle_width", 1.0, 0.6, 1.8, "The muzzle's width (x its own)."],
			["muzzle_depth", 1.0, 0.6, 1.8, "The muzzle's depth (x its own)."],
			["muzzle_taper", 1.0, 0.4, 2.0, "The muzzle sharper (under 1) or blunter (over 1) towards the nose."],
			["muzzle_tip", 1.0, 0.4, 2.5, "The very tip of the muzzle (x its own)."],
			["muzzle_droop", 0.0, -0.04, 0.06, "The muzzle curving down (over 0) or up (under 0) towards the nose (units)."],
			["muzzle_sides", 14, 6, 28, "Points round each of the muzzle's rings."],
		]],
		["Marks", [
			["jaw_white", 1.0, 0.0, 1.0, "The white lower jaw and chin (x their own; 0 none)."],
			["dark_tip", 1.0, 0.0, 1.6, "The dark top of the muzzle by the nose (x its own)."],
			["muzzle_white_line", 0.0, -0.3, 0.3, "How far up the muzzle's sides the white reaches (under 0 higher)."],
		]],
		["Section", [
			["muzzle_root", 1.0, 0.6, 1.5, "The muzzle's thickness at its root (x its own)."],
			["muzzle_bridge", 1.0, 0.6, 1.6, "The bridge of the muzzle (x its own)."],
			["muzzle_mid", 1.0, 0.6, 1.6, "The muzzle's thickness in its middle (x its own)."],
			["muzzle_lift", 0.0, -0.03, 0.03, "The whole muzzle set higher or lower (units)."],
			["muzzle_tip_up", 0.0, -0.03, 0.04, "The muzzle's tip turned up (over 0) or down (units)."],
		]],
	]],
	["nose", "Nose", "Animal noses", [
		["Shape", [
			["nose_size", 1.0, 0.4, 2.2, "The black nose's size (x its own)."],
			["nose_width", 1.0, 0.5, 2.0, "The nose's width (x its own)."],
			["nose_height", 1.0, 0.5, 2.0, "The nose's height (x its own)."],
			["nose_depth", 1.0, 0.5, 2.0, "The nose's depth (x its own)."],
			["nose_front", 1.0, 0.4, 1.8, "The nose's front half (x its own)."],
			["nose_back", 1.0, 0.4, 1.8, "The nose's back half (x its own)."],
			["nose_flat", 1.0, 0.4, 1.8, "The nose's front flatter (under 1) or deeper (over 1)."],
			["nose_flare", 1.0, 0.5, 2.0, "The nostrils flared wider (over 1) or pinched (under 1)."],
			["nose_rings", 5, 3, 12, "Rings round the nose."],
			["nose_sides", 10, 4, 24, "Points round each of its rings."],
		]],
		["Set", [
			["nose_lift", 0.0, -0.02, 0.02, "The nose higher or lower on the muzzle (units)."],
			["nose_forward", 0.0, -0.01, 0.02, "The nose standing further forward (units)."],
			["nose_tilt", 0.0, -0.6, 0.6, "The nose tipped up (over 0) or down."],
		]],
		["Colour", [
			["nose_black", 1.0, 0.0, 1.0, "How black the nose is (x its own)."],
			["nose_white", 0.0, 0.0, 1.0, "Pale patches on the nose."],
		]],
	]],
	["whiskers", "Whiskers", "Animal fur", [
		["Count", [
			["whiskers", 3, 1, 8, "Whiskers on each side of the muzzle."],
			["whisker_gap", 1.0, 0.0, 3.0, "How far apart the whiskers' roots are, up and down (x their own)."],
			["whisker_fan", 1.0, -1.0, 3.0, "How far apart the whiskers' roots are, front to back (x their own)."],
			["whisker_root", 0.0, -0.02, 0.03, "The whiskers' roots further back (over 0) or forward (units)."],
			["whisker_lift", 0.0, -0.02, 0.02, "The whiskers' roots higher or lower (units)."],
		]],
		["Shape", [
			["whisker_length", 1.0, 0.3, 2.5, "The whiskers' length (x their own)."],
			["whisker_spread", 1.0, -1.0, 3.0, "How far the whiskers fan apart (x their own)."],
			["whisker_out", 1.0, 0.3, 2.0, "How far out to the sides the whiskers reach (x their own)."],
			["whisker_back", 1.0, -1.0, 3.0, "How far back the whiskers sweep (x their own)."],
			["whisker_droop", 0.0, -0.05, 0.08, "The whiskers drooping (over 0) or raised (under 0) at their ends (units)."],
			["whisker_curve", 0.0, -0.02, 0.02, "The whiskers bowed up (over 0) or down in their middle (units)."],
		]],
		["Look", [
			["whisker_thickness", 1.0, 0.5, 3.0, "The whiskers' thickness (x their own)."],
			["whisker_tip", 1.0, 0.5, 4.0, "The whiskers' thickness at their tips (x their own)."],
			["whisker_sides", 4, 3, 8, "Points round each whisker."],
			["whisker_pale", 1.0, 0.0, 1.1, "How pale the whiskers are (x their own)."],
			["whisker_dark", 0.0, 0.0, 1.0, "Dark whiskers."],
		]],
	], ["L", "R"]],
	["ears", "Ear", "Animal ears", [
		["Shape", [
			["ear_height", 1.0, 0.5, 1.8, "How tall the ears stand (x their own)."],
			["ear_width", 1.0, 0.5, 1.8, "The ears' width (x their own)."],
			["ear_thickness", 1.0, 0.5, 2.5, "The ears' thickness (x their own)."],
			["ear_base", 1.0, 0.5, 1.6, "How broad the ears are at their base (x their own)."],
			["ear_point", 1.0, 0.4, 2.0, "How broad the ears are towards their tips (x their own)."],
			["ear_round", 1.0, 1.0, 15.0, "How rounded the ears' tips are (x their own; 1 pointed)."],
			["ear_cup", 0.0, -0.04, 0.04, "The ears cupped back (over 0) or forward (under 0) in the middle (units)."],
		]],
		["Set", [
			["ear_spread", 1.0, 0.0, 3.0, "How far out to the sides the ears lean (x their own)."],
			["ear_lean", 0.0, -0.08, 0.1, "The ears leaning back (over 0) or forward (under 0) (units)."],
			["ear_spacing", 1.0, 0.6, 1.5, "How far apart the ears are set (x their own)."],
			["ear_set", 0.0, -0.04, 0.03, "The ears set higher or lower on the head (units)."],
		]],
		["Marks", [
			["ear_black", 1.0, 0.0, 1.17, "How black the ears' backs are (x their own)."],
			["tip_black", 1.0, 0.0, 1.0, "The black tips of the ears (x their own; 0 none)."],
			["ear_white", 1.0, 0.0, 1.25, "The pale insides of the ears (x their own)."],
			["ear_sides", 10, 4, 24, "Points round each of the ears' rings."],
		]],
	], ["L", "R"]],
	["legs", "Leg", "Animal legs", [
		["Build", [
			["leg_thickness", 1.0, 0.6, 1.6, "All the legs' thickness (x their own)."],
			["fore_thickness", 1.0, 0.6, 1.6, "The forelegs' thickness (x their own)."],
			["hind_thickness", 1.0, 0.6, 1.6, "The hind legs' thickness (x their own)."],
			["thigh_size", 1.0, 0.6, 1.6, "The upper arms and thighs (x their own)."],
			["lower_leg", 1.0, 0.6, 1.6, "The forearms and shins (x their own)."],
			["paw_size", 1.0, 0.5, 2.0, "The paws (x their own)."],
			["paw_length", 1.0, 0.4, 2.5, "How long the paws reach forward (x their own)."],
		]],
		["Stance", [
			["stance_width", 1.0, 0.6, 1.6, "How far apart the legs stand, side to side (x their own)."],
			["leg_spacing", 0.0, -0.1, 0.12, "The fore and hind legs further apart (over 0) or closer (under 0) (units)."],
			["shoulder_top", 0.0, -0.08, 0.06, "How high up the body the legs begin (units)."],
			["knees_out", 0.0, -0.03, 0.05, "The elbows and knees turned out (over 0) or in (under 0) (units)."],
			["hock_angle", 0.0, -0.08, 0.08, "The hocks set further back (over 0) or under the body (under 0) (units)."],
		]],
		["Stockings", [
			["stocking_height", 0.0, -0.2, 0.25, "How far up the legs the black stockings reach (units)."],
			["stocking_black", 1.0, 0.0, 1.0, "How black the stockings are (x their own; 0 none)."],
			["leg_sides", 12, 5, 24, "Points round each of the legs' rings."],
		]],
	], ["FL", "FR", "HL", "HR"]],
	["tail", "Brush", "Animal tails", [
		["Shape", [
			["tail_length", 1.0, 0.4, 1.8, "The brush's length (x its own)."],
			["tail_bush", 1.0, 0.2, 2.0, "How bushy the brush is (x its own)."],
			["tail_base", 1.0, 0.4, 2.0, "Its thickness at the root (x its own)."],
			["tail_peak", 1.0, 0.3, 3.0, "Where it's bushiest: nearer the root (under 1) or the tip (over 1)."],
			["tail_tip_size", 1.0, 0.0, 3.0, "How full the very tip is (x its own)."],
			["tail_flatten", 1.0, 0.5, 1.05, "The brush rounder (1) or flatter (under 1) in section."],
			["tail_rings", 16, 6, 40, "Rings along the brush."],
			["tail_sides", 18, 6, 36, "Points round each of its rings."],
		]],
		["Carriage", [
			["tail_set", 0.0, -0.1, 0.1, "The brush set higher or lower on the rump (units)."],
			["tail_droop", 0.0, -0.3, 0.3, "The brush hanging lower (over 0) or carried higher (under 0) (units)."],
			["tail_curl", 0.0, -0.3, 0.5, "The brush's end curled up (units)."],
			["tail_swing", 0.0, -0.3, 0.3, "The brush swung to one side (units)."],
		]],
		["Marks", [
			["tip_white", 1.0, 0.05, 2.5, "How long the white tip is (x its own)."],
			["tail_white_under", 1.0, 0.0, 2.5, "The pale fur under the brush (x its own)."],
			["tail_dark_top", 1.0, 0.0, 4.0, "The dark fur along the brush's top (x its own)."],
		]],
	]],
]

static var _mesh: ArrayMesh
static var _skin: Skin
static var _task := -1
static var _built: Builder
## What the last build made (the tests read it).
static var made := {}


static func start() -> void:
	if _mesh != null or _task >= 0:
		return
	_built = Builder.new()
	_task = WorkerThreadPool.add_task(_built.run, false, "fox mesh")


static func is_ready() -> bool:
	return _mesh != null or (_task >= 0 and WorkerThreadPool.is_task_completed(_task))


static func mesh() -> ArrayMesh:
	if _mesh == null:
		start()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var m := ArrayMesh.new()
		var body: Array = CEC.arrays_of(_built.body)
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, body, [], {}, FORMAT)
		LodKit.later(m, [body], FORMAT)   # (its levels of detail - LodKit)
		m.custom_aabb = AABB(Vector3(-1.2, -0.3, -1.8), Vector3(2.4, 3.2, 3.8))   # (leaping, sitting, its tail streaming)
		made = {"legs": _built.legs, "ears": _built.ears, "eyes": _built.eyes, "whiskers": _built.whiskers, "tail_rings": _built.tail_rings, "petals": 7, "build_ms": _built.ms}
		_built = null
		_mesh = m
	return _mesh


## (Morpheas: a worker) A fox built with properties `vals` (AssetProps.values - the game's has none) in its parts
## (AssetParts): {"surfaces": [[part id, arrays, surface]...], "joints"} - each part's own vertices of the one
## skinned mesh, at rest (its rig moves them as it moves the game's).
static func build_parts(vals: Dictionary) -> Dictionary:
	var b := Builder.new()
	b.pv = vals
	b.apart = true
	b.run()
	var out: Array = []
	var by: Dictionary = CEC.split_of(b.body)
	for id: String in by:
		out.append([id, by[id], 0])
	var res := {"surfaces": out, "joints": b.joints(), "format": FORMAT}
	if b.body.has_meta("ec"):
		res["ecm"] = CEC.model("fox", b.body.get_meta("ec")["objects"])
	return res


## The skin binding the mesh to a rig (shared).
static func skin() -> Skin:
	if _skin == null:
		_skin = Skin.new()
		for i in BONES.size():
			_skin.add_bind(i, Transform3D(Basis(), -(BONES[i][2] as Vector3)))
	return _skin


static func material(c1: Color, c2: Color, _vals := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("c1", c1)
	m.set_shader_parameter("c2", c2)
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	return m


## A fox's skeleton (its bones at rest).
static func skeleton() -> Skeleton3D:
	var sk := Skeleton3D.new()
	for i in BONES.size():
		var b: Array = BONES[i]
		sk.add_bone(b[0])
		var p: int = b[1]
		var at: Vector3 = b[2]
		if p >= 0:
			sk.set_bone_parent(i, p)
			at -= BONES[p][2] as Vector3
		sk.set_bone_rest(i, Transform3D(Basis(), at))
	sk.reset_bone_poses()
	return sk


## A fox's Rig on its skeleton (CosmosCreature makes one through this - as it does a mammoth's).
static func rig(sk: Skeleton3D, seed: int) -> Rig:
	return Rig.new(sk, seed)


## The mesh's vertices with their bones and weights.
class FoxPart extends CosmosDragonfly.Part:
	var bones := PackedInt32Array()
	var weights := PackedFloat32Array()
	var rest := PackedFloat32Array()   # (CUSTOM0: each vertex's rest place - the coat's detail rides with the bones; the fox's: and how far it faces up)
	var melt := PackedFloat32Array()   # ([vertex, a normal x y z, how much of it]...: where one part grows out of another its normals turn to the other's - no crease in the fur)

	func arrays() -> Array:
		var arr := super()
		arr[Mesh.ARRAY_BONES] = bones
		arr[Mesh.ARRAY_WEIGHTS] = weights
		if not rest.is_empty():
			arr[Mesh.ARRAY_CUSTOM0] = rest
		if not melt.is_empty():   # (a limb growing out of the body: lit as one with it)
			var n: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			for k in range(0, melt.size(), 5):
				var i := int(melt[k])
				n[i] = n[i].lerp(Vector3(melt[k + 1], melt[k + 2], melt[k + 3]), melt[k + 4]).normalized()
			arr[Mesh.ARRAY_NORMAL] = n
		return arr


class Builder:
	const PETAL := 0.3       # (... of its tail's petals: glassy)
	const EAR := 0.75        # (COLOR.a of an ear: thin - light through it)
	var body := FoxPart.new()
	var legs := 0
	var ears := 0
	var eyes := 0
	var whiskers := 0
	var tail_rings := 0
	var ms := 0.0
	var pv := {}            # (the build's properties - AssetProps.values; {} the game's: each one its default)
	var jl := []            # (where its parts meet: joints())
	var hoff := Vector3.ZERO   # (how far the head sits from its own place: the neck's length)
	var skull_c := Vector3(0, 1.04, -0.8)       # (the skull's middle and radii: what grows out of it is lit with it - _melt)
	var skull_r := Vector3(0.1, 0.088, 0.105)

	var apart := false   # (to be cut into its parts: no points added at its joins)

	func run() -> void:
		var t0 := Time.get_ticks_usec()
		_torso()
		_neck_head()
		_legs()
		_tail()
		_plumes()
		# (as ECurve cages: one smooth object a loft, weights per point)
		preload("res://scripts/world/life/creature_ec.gd").cage_part(body, {"bones": preload("res://scripts/world/life/creature_ec.gd").bone_names(CosmosFox.BONES), "melt": true, "mat": "creature.fox", "name": "fox"})
		var arr: Array = (body.get_meta("ec") as Dictionary)["arrays"]
		if apart:
			var bl: Array = preload("res://scripts/world/looks/skin_blend.gd").mesh(arr[Mesh.ARRAY_VERTEX], arr[Mesh.ARRAY_NORMAL], arr[Mesh.ARRAY_INDEX], 0.5, 60, INF, arr[Mesh.ARRAY_COLOR])
			for k in 3:
				arr[[Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR][k]] = bl[k]
		else:
			preload("res://scripts/world/looks/skin_blend.gd").grown(arr, 0.5, 60, INF, true, PackedByteArray(), 1)   # (its legs, neck and brush grown out of its body)
		var c0: PackedFloat32Array = arr[Mesh.ARRAY_CUSTOM0]   # (its rest places with it)
		var bv: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		var bn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
		var bcol: PackedColorArray = arr[Mesh.ARRAY_COLOR]
		var way: PackedVector3Array = preload("res://scripts/world/looks/skin_blend.gd").facing([{"v": bv, "n": bn}], 0.07)[0]   # (smoothed over the whole of it: no edge in its colours at a join)
		for i in bv.size():
			c0[i * 4] = bv[i].x
			c0[i * 4 + 1] = bv[i].y
			c0[i * 4 + 2] = bv[i].z
			if bcol[i].a > 0.99:   # (its coat's back and flanks by the way the grown skin faces: a leg's run into the body's)
				c0[i * 4 + 3] = lerpf(c0[i * 4 + 3], way[i].y, 0.85)
		var u2 := PackedVector2Array()
		u2.resize(bv.size())
		for i in bv.size():
			u2[i] = Vector2(way[i].x, way[i].z)
		arr[Mesh.ARRAY_TEX_UV2] = u2
		arr[Mesh.ARRAY_CUSTOM0] = c0
		ms = (Time.get_ticks_usec() - t0) / 1000.0

	## Property `k` of the build (`d` its default - the game's fox).
	func pf(k: String, d := 1.0) -> float:
		return float(pv.get(k, d))

	func pn(k: String, d: int) -> int:
		return int(pv.get(k, d))

	## Where its parts meet (AssetParts: [parent, child, at, the way out, up]).
	func joints() -> Array:
		return jl

	## What's made from here on is part `id`'s, on `parent` at `at` (the way out `dir`, its up `up`).
	func _part(id: String, parent: String, at: Vector3, dir: Vector3, up: Vector3) -> void:
		body.use(id)
		if parent != "":
			jl.append([parent, id, at, dir.normalized(), up])

	## `keys` (Vector3s) moved `k` times as far from `o` (themselves at 1).
	static func about(keys: Array, o: Vector3, k: float) -> Array:
		if k == 1.0:
			return keys
		return keys.map(func(q): return o + (q - o) * k)

	## `rad` (Vector2s) each times `k` (lerped from `k0` at the first to `k1` at the last: a taper).
	static func scaled(rad: Array, k0: float, k1 := INF) -> Array:
		if k1 == INF:
			k1 = k0
		if k0 == 1.0 and k1 == 1.0:
			return rad
		var out := []
		for i in rad.size():
			out.append((rad[i] as Vector2) * lerpf(k0, k1, float(i) / maxf(rad.size() - 1, 1)))
		return out

	## A coat colour as the asset's properties have it (its white, its black) - the eyes and the nose as they are.
	func _coat(c: Color) -> Color:
		if c.b != 0.0 or (c.a != 1.0 and c.a != EAR):
			return c
		var w := pf("white_amount")
		var k := pf("black_amount")
		if w != 1.0:
			c.r = minf(c.r * w, 1.0)
		if k != 1.0:
			c.g = minf(c.g * k, 1.0)
		return c

	## A vertex at `q`: its colour, its UV, its bones (a, b, the weight of b); `up`: how far it faces up at rest
	## (-1 the belly .. 1 the back - CUSTOM0.w beside its rest place: the coat's shading).
	func _vert(q: Vector3, c: Color, uv: Vector2, sk: Vector3, up := 0.0) -> int:
		var i := body.add(q, c, uv, Vector2.ZERO)
		var w := clampf(sk.z, 0.0, 1.0)
		if int(sk.x) == int(sk.y):
			w = 0.0
		body.bones.append_array([int(sk.x), int(sk.y), 0, 0])
		body.weights.append_array([1.0 - w, w, 0.0, 0.0])
		body.rest.append_array([q.x, q.y, q.z, up])
		return i

	## The vertices made since `from` lit as the round part they grow out of (its middle `c`, its radii `r` - a
	## long one: a huge radius along it): each one's normal turned towards that part's there, by `wf`(its place) 0..1.
	func _melt(from: int, c: Vector3, r: Vector3, wf: Callable) -> void:
		for i in range(from, body.v.size()):
			var q := body.v[i]
			var w: float = wf.call(q)
			if w <= 0.0:
				continue
			var d := ((q - c) / (r * r)).normalized()
			body.melt.append_array([i, d.x, d.y, d.z, minf(w, 1.0)])

	## A tube through `pts` (ellipse radii `rad`: x across, y up), its rings
	## bound to bones `sk` (Vector3(bone a, bone b, weight of b)), each vertex's
	## colour from `col` (ring, outward direction, position, along 0..1).
	func loft(pts: Array, rad: Array, sk: Array, col: Callable, sides: int, close_start := true, close_end := true) -> void:
		var n := pts.size()
		var base := body.v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(body, base, n, sides + 1)
		var t0: Vector3 = (pts[1] - pts[0]).normalized()
		var up := Vector3.UP if absf(t0.y) < 0.9 else Vector3.BACK
		up = (up - t0 * up.dot(t0)).normalized()
		var total := 0.0
		for i in range(1, n):
			total += (pts[i] - pts[i - 1]).length()
		var along := 0.0
		for i in n:
			var t: Vector3
			if i == 0:
				t = t0
			elif i == n - 1:
				t = (pts[i] - pts[i - 1]).normalized()
			else:
				t = (pts[i + 1] - pts[i - 1]).normalized()
			up = (up - t * up.dot(t)).normalized()
			var side := up.cross(t).normalized()
			if i > 0:
				along += (pts[i] - pts[i - 1]).length()
			var r: Vector2 = rad[i]
			for j in sides + 1:
				var a := TAU * j / sides
				var dir := side * cos(a) + up * sin(a)
				var q: Vector3 = pts[i] + side * cos(a) * r.x + up * sin(a) * r.y
				_vert(q, _coat(col.call(i, dir, q, along / maxf(total, 1e-5))), Vector2(float(j) / sides, along), sk[i], dir.y)
		for i in n - 1:
			for j in sides:
				var a := base + i * (sides + 1) + j
				var b := a + sides + 1
				body.tri(a, a + 1, b)
				body.tri(a + 1, b + 1, b)
		for e in [0, n - 1]:
			if (e == 0 and not close_start) or (e == n - 1 and not close_end):
				continue
			var r2: Vector2 = rad[e]
			if r2.length() < 1e-5:
				continue
			var ring: int = base + e * (sides + 1)
			var out: Vector3 = (pts[0] - pts[1]) if e == 0 else (pts[n - 1] - pts[n - 2])
			var c := _vert(pts[e], body.col[ring], Vector2(0.5, along if e > 0 else 0.0), sk[e], out.normalized().y)
			for j in sides:
				if e == 0:
					body.tri(c, ring + j + 1, ring + j)
				else:
					body.tri(c, ring + j, ring + j + 1)

	## An ellipsoid round `at` along `axis`, bound to one bone.
	## `taper` (optional): its back and front halves' radii scaled, [back (x, y), front (x, y)].
	func blob(at: Vector3, r: Vector3, axis: Vector3, bone: int, col: Callable, rings: int, sides: int, taper := []) -> void:
		axis = axis.normalized()
		var pts := []
		var rad := []
		var sk := []
		var ra := axis.abs().dot(r)   # (its reach along the axis - the same either side)
		var other := Vector2(r.x, r.y) if absf(axis.z) > 0.5 else (Vector2(r.z, r.y) if absf(axis.x) > 0.5 else Vector2(r.x, r.z))
		for i in rings + 1:
			var th := PI * i / rings
			pts.append(at - axis * cos(th) * ra)
			rad.append(other * maxf(sin(th), 0.0))
			sk.append(Vector3(bone, bone, 0))
		if not taper.is_empty():
			for i in rad.size():
				rad[i] = (rad[i] as Vector2) * (taper[0] as Vector2).lerp(taper[1], float(i) / rings)
		loft(pts, rad, sk, col, sides)

	static func coat(white := 0.0, black := 0.0) -> Color:
		return Color(white, black, 0.0, 1.0)

	func _torso() -> void:
		_part("body", "", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		# From the rump to the chest: deep chest, tucked waist; the belly and chest white.
		var zs := [0.7, 0.62, 0.48, 0.3, 0.1, -0.1, -0.3, -0.45, -0.56, -0.62]
		var ys := [0.76, 0.76, 0.76, 0.75, 0.75, 0.75, 0.72, 0.72, 0.75, 0.78]
		var rs := [Vector2(0.03, 0.03), Vector2(0.11, 0.11), Vector2(0.15, 0.15), Vector2(0.15, 0.16), Vector2(0.125, 0.13),
			Vector2(0.135, 0.17), Vector2(0.15, 0.21), Vector2(0.14, 0.2), Vector2(0.11, 0.15), Vector2(0.05, 0.07)]
		var L := pf("body_length")
		var arch := pf("back_arch", 0.0)
		var drop := pf("chest_drop", 0.0)
		var hip := pf("hip_height", 0.0)
		var kw := pf("body_width")
		var kd := pf("body_depth")
		var ks := [pf("rump_end"), pf("rump_size"), pf("rump_size"), pf("waist"), pf("waist"), pf("chest_depth"), pf("chest_depth"), pf("chest_depth"), pf("chest_depth"), pf("chest_end")]
		var pts := []
		var sk := []
		for i in zs.size():
			var f := i / 9.0
			var z: float = zs[i] * L
			var y: float = ys[i]
			if arch != 0.0 or drop != 0.0 or hip != 0.0:
				y += arch * sin(PI * f) - drop * smoothstep(0.5, 0.8, f) + hip * (1.0 - smoothstep(0.1, 0.4, f))
			pts.append(Vector3(0, y, z))
			var r: Vector2 = rs[i]
			if kw != 1.0 or kd != 1.0 or float(ks[i]) != 1.0:
				r = Vector2(r.x * kw * float(ks[i]), r.y * kd * float(ks[i]))
			rs[i] = r
			sk.append(Vector3(PELVIS, CHEST, smoothstep(0.35, -0.35, z)))
		var bw := 0.85 * pf("belly_white")
		var cw := pf("chest_white")
		var wl := pf("white_line", 0.0)
		var col := func(_i: int, dir: Vector3, q: Vector3, _f: float) -> Color:
			var belly := smoothstep(-0.35 + wl, -0.75 + wl, dir.y)
			var chest := smoothstep(-0.35, -0.6, q.z) * smoothstep(0.0, -0.5, dir.y) * cw
			return coat(maxf(belly * bw, chest))
		loft(pts, rs, sk, col, pn("body_sides", 26))

	func _neck_head() -> void:
		_part("head", "body", Vector3(0, 0.79, -0.5), Vector3(0, 0.6, -1), Vector3.UP)
		# The neck: chest to head, its throat white.
		var npts := [Vector3(0, 0.79, -0.5), Vector3(0, 0.86, -0.6), Vector3(0, 0.94, -0.68), Vector3(0, 1.0, -0.75)]
		var end0: Vector3 = npts[3]
		npts = about(npts, npts[0], pf("neck_length"))
		hoff = (npts[3] as Vector3) - end0
		var arch := pf("neck_arch", 0.0)
		var ntilt := pf("neck_tilt", 0.0)
		if arch != 0.0 or ntilt != 0.0:
			for i in [1, 2]:
				npts[i] = (npts[i] as Vector3) + Vector3(0, arch, ntilt)
		var nr := scaled([Vector2(0.11, 0.14), Vector2(0.1, 0.125), Vector2(0.09, 0.105), Vector2(0.08, 0.085)], pf("neck_thickness"))
		var nsk := [Vector3(CHEST, NECK, 0.3), Vector3(CHEST, NECK, 0.9), Vector3(NECK, HEAD, 0.4), Vector3(NECK, HEAD, 1.0)]
		var tw := pf("throat_white")
		var throat := func(_i: int, dir: Vector3, _q: Vector3, _f: float) -> Color:
			return coat(smoothstep(-0.1, -0.5, dir.y) * tw)
		var nfrom := body.v.size()
		loft(npts, nr, nsk, throat, pn("neck_sides", 20))
		_melt(nfrom, Vector3(0, 0.74, -0.4), Vector3(0.15, 0.2, 0.26), func(q: Vector3) -> float: return smoothstep(-0.64, -0.5, q.z) * 0.85)   # (out of the chest)
		var cw := pf("cheek_white")
		var head := func(_i: int, dir: Vector3, q: Vector3, _f: float) -> Color:   # (the cheeks and chin white)
			return coat(smoothstep(0.0, -0.5, dir.y) * smoothstep(-0.8, -0.86, q.z - hoff.z) * cw)
		# The skull, and cheek ruffs either side (each a part of its own).
		var hs := pf("skull_size")
		var hsides := pn("head_sides", 16)
		var sat := Vector3(0, 1.04 + pf("skull_lift", 0.0), -0.8 - pf("skull_forward", 0.0)) + hoff
		skull_c = sat
		skull_r = Vector3(0.1 * pf("skull_width"), 0.088 * pf("skull_height"), 0.105 * pf("skull_length")) * hs
		_melt(nfrom, skull_c, skull_r, func(q: Vector3) -> float: return smoothstep(-0.66, -0.75, q.z - hoff.z) * 0.7)   # (the neck into the head)
		blob(sat, skull_r, Vector3.BACK, HEAD, head, pn("skull_rings", 10), hsides)
		var rf := pf("ruff_size")
		var rsp := pf("ruff_spread")
		var rw := pf("ruff_white")
		var rr := Vector3(0.06 * pf("ruff_width"), 0.055 * pf("ruff_height"), 0.07 * pf("ruff_length")) * rf
		var rdrop := pf("ruff_drop", 0.0)
		var rfwd := pf("ruff_forward", 0.0)
		var rtilt := pf("ruff_tilt", 0.0)
		var rang := pf("ruff_angle", 0.0)
		var rdark := pf("ruff_dark", 0.0)
		var rline := pf("ruff_line", 0.0)
		var rsoft := pf("ruff_soft")
		var redge := -0.4 if rsoft == 1.0 else 0.1 - 0.5 * rsoft
		for side in [-1.0, 1.0]:
			var at := Vector3(side * 0.07 * rsp, 0.99 - rdrop, -0.79 - rfwd) + hoff
			var axis := Vector3.BACK if rtilt == 0.0 and rang == 0.0 else Vector3(side * rang, rtilt, 1.0)
			_part("ruffs#" + ("L" if side < 0.0 else "R"), "head", at, Vector3(side, 0, 0), Vector3.UP)
			var ruff := func(_i: int, dir: Vector3, _q: Vector3, _f: float) -> Color:
				return coat(smoothstep(0.1 + rline, redge + rline, dir.y) * rw, rdark)
			var rfrom := body.v.size()
			blob(at, rr, axis, HEAD, ruff, pn("ruff_rings", 6), pn("ruff_sides", 10))
			_melt(rfrom, skull_c + Vector3(0, -0.02, 0.02), skull_r * 1.25, func(_q: Vector3) -> float: return 0.6)   # (fur of the head's: no lump)
		_muzzle()
		_ears()

	## The muzzle: long, narrow, pointed; the lower jaw white; then the black nose, the eyes and the whiskers
	## (each a part of its own, made in the game's order).
	func _muzzle() -> void:
		_part("muzzle", "head", Vector3(0, 1.025, -0.85) + hoff, Vector3.FORWARD, Vector3.UP)
		var mpts := [Vector3(0, 1.025, -0.85), Vector3(0, 1.008, -0.92), Vector3(0, 0.995, -0.98), Vector3(0, 0.985, -1.03), Vector3(0, 0.98, -1.065)]
		var tip0: Vector3 = mpts[4]
		mpts = about(mpts, mpts[0], pf("muzzle_length"))
		var droop := pf("muzzle_droop", 0.0)
		var mlift := pf("muzzle_lift", 0.0)
		var tipup := pf("muzzle_tip_up", 0.0)
		for i in mpts.size():
			mpts[i] = (mpts[i] as Vector3) + hoff
			if droop != 0.0:
				mpts[i] = (mpts[i] as Vector3) + Vector3(0, -droop * pow(i / 4.0, 2.0), 0)
			if mlift != 0.0 or (tipup != 0.0 and i == 4):
				mpts[i] = (mpts[i] as Vector3) + Vector3(0, mlift + (tipup if i == 4 else 0.0), 0)
		var toff: Vector3 = (mpts[4] as Vector3) - tip0
		var mr := [Vector2(0.07, 0.066), Vector2(0.054, 0.05), Vector2(0.04, 0.038), Vector2(0.028, 0.028), Vector2(0.017, 0.019)]
		var mw := pf("muzzle_width")
		var md := pf("muzzle_depth")
		if mw != 1.0 or md != 1.0:
			mr = mr.map(func(r): return Vector2(r.x * mw, r.y * md))
		mr = scaled(mr, 1.0, pf("muzzle_taper"))
		var ks := [pf("muzzle_root"), pf("muzzle_bridge"), pf("muzzle_mid"), 1.0, pf("muzzle_tip")]
		for i in 5:
			if float(ks[i]) != 1.0:
				mr[i] = (mr[i] as Vector2) * float(ks[i])
		var msk := [Vector3(HEAD, HEAD, 0), Vector3(HEAD, HEAD, 0), Vector3(HEAD, HEAD, 0), Vector3(HEAD, HEAD, 0), Vector3(HEAD, HEAD, 0)]
		var jw := pf("jaw_white")
		var wl0 := pf("muzzle_white_line", 0.0)
		var dt := 0.6 * pf("dark_tip")
		var muzzle := func(_i: int, dir: Vector3, _q: Vector3, f: float) -> Color:
			return coat(smoothstep(0.05 + wl0, -0.35 + wl0, dir.y) * jw, smoothstep(0.85, 1.0, f) * smoothstep(-0.2, 0.3, dir.y) * dt)
		var mfrom := body.v.size()
		loft(mpts, mr, msk, muzzle, pn("muzzle_sides", 14))
		var mz0: float = (mpts[0] as Vector3).z
		_melt(mfrom, skull_c, skull_r, func(q: Vector3) -> float: return smoothstep(mz0 - 0.09, mz0 - 0.01, q.z) * 0.8)   # (out of the skull)
		# The black nose, glossy.
		var nat := Vector3(0, 0.985 + pf("nose_lift", 0.0), -1.07 - pf("nose_forward", 0.0)) + toff
		_part("nose", "muzzle", nat, Vector3.FORWARD, Vector3.UP)
		var nb := pf("nose_black")
		var nw := pf("nose_white", 0.0)
		var nose := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return Color(nw, nb, 0, 0.5)
		var ntilt := pf("nose_tilt", 0.0)
		var fr := pf("nose_front")
		var bk := pf("nose_back")
		var flat := pf("nose_flat")
		var flare := pf("nose_flare")
		var taper := [] if fr == 1.0 and bk == 1.0 and flat == 1.0 and flare == 1.0 else [Vector2(bk, bk), Vector2(fr * flare, fr * flat)]
		blob(nat, Vector3(0.021 * pf("nose_width"), 0.017 * pf("nose_height"), 0.016 * pf("nose_depth")) * pf("nose_size"), Vector3.BACK if ntilt == 0.0 else Vector3(0, -ntilt, 1.0),
			HEAD, nose, pn("nose_rings", 5), pn("nose_sides", 10), taper)
		# Amber eyes looking forward and out (COLOR.a: how far toward the pupil) - each a part of its own.
		var es := pf("eye_size")
		var er := Vector3(0.02 * pf("eye_width"), 0.0175 * pf("eye_tall"), 0.0095 * pf("eye_depth")) * es   # (the eye and its dark rim - the lids)
		var ex := 0.047 * pf("eye_spacing")
		var eh := pf("eye_height", 0.0)
		var ea := 0.5 * pf("eye_angle")
		var et := 0.05 + pf("eye_tilt", 0.0)
		var ef := pf("eye_forward", 0.0)
		var slant := pf("eye_slant", 0.0)
		var sink := pf("eye_sink", 0.0)
		var pupil := pf("eye_pupil")
		var amber := pf("eye_amber")
		for side in [-1.0, 1.0]:
			var axis := Vector3(side * ea, et, -1.0)
			var at := Vector3(side * ex, 1.062 + eh + side * slant, -0.875 - ef) + hoff
			if sink != 0.0:
				at -= axis.normalized() * sink
			_part("eyes#" + ("L" if side < 0.0 else "R"), "head", at, axis, Vector3.UP)
			var eye := func(i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
				return Color(0, 0, amber, minf(float(i) / 6.0 * pupil, 1.0))
			blob(at, er, axis, HEAD, eye, pn("eye_rings", 6), pn("eye_sides", 12))
			eyes += 1
		# Whiskers: three a side, fine and pale (each side's a part of its own).
		var wpale := 0.9 * pf("whisker_pale")
		var wdark := pf("whisker_dark", 0.0)
		var pale := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return coat(minf(wpale, 1.0), wdark)
		var wl := pf("whisker_length")
		var wsp := pf("whisker_spread")
		var wt := pf("whisker_thickness")
		var wd := pf("whisker_droop", 0.0)
		var wroot := pf("whisker_root", 0.0)
		var wlift := pf("whisker_lift", 0.0)
		var wgap := 0.008 * pf("whisker_gap")
		var wfan := 0.01 * pf("whisker_fan")
		var wout := 0.1 * pf("whisker_out")
		var wback := 0.05 * pf("whisker_back")
		var wcurve := pf("whisker_curve", 0.0)
		var wtip := pf("whisker_tip")
		var wsides := pn("whisker_sides", 4)
		for side in [-1.0, 1.0]:
			_part("whiskers#" + ("L" if side < 0.0 else "R"), "muzzle", Vector3(side * 0.03, 0.99, -0.99) + toff, Vector3(side, 0, 0.5), Vector3.UP)
			for w in pn("whiskers", 3):
				var a := Vector3(side * 0.03, 0.99 - w * wgap + wlift, -0.99 + w * wfan + wroot) + toff
				var d := Vector3(side * wout, 0.01 - w * 0.02 * wsp - wd, wback)
				var b := a + d * wl
				loft([a, a.lerp(b, 0.5) + Vector3(0, wcurve, 0), b], [Vector2(0.0022, 0.0022) * wt, Vector2(0.0015, 0.0015) * wt, Vector2(0.0004, 0.0004) * wt * wtip],
					[Vector3(HEAD, HEAD, 0), Vector3(HEAD, HEAD, 0), Vector3(HEAD, HEAD, 0)], pale, wsides)
				whiskers += 1

	## Big upright ears: thin triangles, black backs and tips, pale insides.
	func _ears() -> void:
		var hgt := pf("ear_height")
		var spread := pf("ear_spread")
		var lean := pf("ear_lean", 0.0)
		var cup := pf("ear_cup", 0.0)
		var gap := pf("ear_spacing")
		var set_y := pf("ear_set", 0.0)
		var kw := pf("ear_width")
		var kt := pf("ear_thickness")
		var eb := 0.85 * pf("ear_black")
		var tb := pf("tip_black")
		var ew := 0.8 * pf("ear_white")
		for side in [-1.0, 1.0]:
			var bone := EAR_L if side < 0 else EAR_R
			var b0 := Vector3(side * 0.07 * gap, 1.08 + set_y, -0.78) + hoff
			var tip := Vector3(side * 0.15, 1.37, -0.73) + hoff   # (tall, as its picture's)
			if gap != 1.0 or set_y != 0.0 or hgt != 1.0 or spread != 1.0 or lean != 0.0:
				var d := Vector3(side * 0.08 * spread, 0.29 * hgt, 0.05 + lean)
				tip = b0 + d
			_part("ears#" + ("L" if side < 0.0 else "R"), "head", b0, tip - b0, Vector3.BACK)
			var pts := [b0, b0.lerp(tip, 0.35), b0.lerp(tip, 0.7), tip]
			if cup != 0.0:
				pts[1] = (pts[1] as Vector3) + Vector3(0, 0, cup * 0.7)
				pts[2] = (pts[2] as Vector3) + Vector3(0, 0, cup)
			var rad := [Vector2(0.05, 0.02), Vector2(0.064, 0.016), Vector2(0.044, 0.01), Vector2(0.002, 0.002)]
			if kw != 1.0 or kt != 1.0:
				rad = rad.map(func(r): return Vector2(r.x * kw, r.y * kt))
			var ks := [pf("ear_base"), 1.0, pf("ear_point"), pf("ear_round")]
			for i in 4:
				if float(ks[i]) != 1.0:
					rad[i] = (rad[i] as Vector2) * float(ks[i])
			var ear := func(_i: int, dir: Vector3, _q: Vector3, f: float) -> Color:
				var back := smoothstep(-0.1, 0.3, dir.z)
				var c := coat(smoothstep(0.0, -0.4, dir.z) * ew * (1.0 - f * 0.6), maxf(back * eb, smoothstep(0.7, 0.85, f) * tb))
				c.a = EAR   # (thin: light through it, its inside bare - the shader's)
				return c
			var efrom := body.v.size()
			loft(pts, rad, [Vector3(bone, bone, 0), Vector3(bone, bone, 0), Vector3(bone, bone, 0), Vector3(bone, bone, 0)], ear, pn("ear_sides", 10))
			var ey0 := b0.y
			_melt(efrom, skull_c, skull_r, func(q: Vector3) -> float: return (1.0 - smoothstep(ey0, ey0 + 0.05, q.y)) * 0.6)   # (its root in the head's fur)
			ears += 1

	## (After its picture - external/images/forest_creatures.png) A fan of long petals from the root of its brush, glassy, a
	## pale vein down each (COLOR a PETAL, r how far along it, g its tint: the shader's), the cheeks' fur swept back in
	## points, a pointed bib on its chest.
	func _plumes() -> void:
		var root: Vector3 = (BONES[TAIL0][2] as Vector3) + Vector3(0, 0.02 + pf("tail_set", 0.0), -0.02)
		for i in 7:
			var t := i / 6.0
			var a := lerpf(1.5, -0.42, t)                          # (its rise: the first upright, the last drooping)
			var out := (0.34 if i % 2 else -0.34) * (0.6 + 0.4 * sin(PI * t))   # (to either side in turn)
			var ln := (0.62 + 0.3 * sin(PI * (0.15 + 0.75 * t))) * pf("tail_length")
			var d := Vector3(sin(out), sin(a) * cos(out), cos(a) * cos(out)).normalized()
			var bow := Vector3(0, -0.2, 0.16) if a > 0.4 else Vector3(0, -0.22, 0.0)   # (curling over at its tip)
			var pts := []
			var rad := []
			var sk := []
			for j in 9:
				var f := j / 8.0
				pts.append(root + d * (ln * f) + bow * (f * f * f) - Vector3(0, -0.06 * sin(PI * f), 0))
				var w := (0.016 + 0.105 * pow(sin(PI * pow(f, 0.85)), 0.9)) * pf("tail_bush")
				rad.append(Vector2(0.012 * (1.0 - f) + 0.004, w) if j < 8 else Vector2.ZERO)
				sk.append(Vector3(TAIL0, TAIL1, smoothstep(0.1, 0.6, f)) if f < 0.6 else Vector3(TAIL1, TAIL2, smoothstep(0.6, 1.4, f)))
			loft(pts, rad, sk, func(_i: int, _dir: Vector3, _q: Vector3, f: float) -> Color: return Color(f, t, 0.0, PETAL), 8)
		for sd: float in [-1.0, 1.0]:
			for i in 4:
				var at := Vector3(sd * (0.075 + 0.008 * i), 1.05 - 0.036 * i, -0.72) + hoff
				_tuft(at, Vector3(sd * (0.5 - 0.04 * i), 0.5 - 0.34 * i, 1.0), 0.2 - 0.018 * i, 0.034, HEAD, 0.95 if i > 0 else 0.0)
		for i in 5:
			var u := (i - 2) * 0.042
			_tuft(Vector3(u, 0.7 - 0.02 * absi(i - 2), -0.535 + 0.012 * absi(i - 2)), Vector3(u * 1.5, -1.0, -0.12), 0.17 - 0.022 * absi(i - 2), 0.036, CHEST, 1.0)

	## A tuft of fur: a flat point from `at` along `dir`.
	func _tuft(at: Vector3, dir: Vector3, ln: float, w: float, bone: int, white: float) -> void:
		var d := dir.normalized()
		var pts := [at, at + d * ln * 0.35, at + d * ln * 0.7, at + d * ln]
		var sk := []
		for k in 4:
			sk.append(Vector3(bone, bone, 0))
		loft(pts, [Vector2(w * 0.7, w * 0.6), Vector2(w, w * 0.7), Vector2(w * 0.6, w * 0.4), Vector2.ZERO], sk,
			func(_i: int, _dir: Vector3, _q: Vector3, f: float) -> Color: return coat(white * (1.0 - 0.8 * smoothstep(0.75, 1.0, f)), 0.0), 6)

	## Slender legs: the fronts with upper arm, forearm, wrist and paw; the hinds
	## with a muscled thigh, shin, hock and paw - black stockings below.
	func _legs() -> void:
		var sh := pf("stocking_height", 0.0)
		var sb := pf("stocking_black")
		var stock := func(_i: int, dir: Vector3, q: Vector3, _f: float) -> Color:
			return coat(0.0, smoothstep(0.4 + sh, 0.28 + sh, q.y) * sb)
		var stw := pf("stance_width")
		var sp := pf("leg_spacing", 0.0)
		var top_y := pf("shoulder_top", 0.0)
		var hock := pf("hock_angle", 0.0)
		var knees := pf("knees_out", 0.0)
		var pl := pf("paw_length")
		var lt := pf("leg_thickness")
		var gk := [pf("thigh_size"), pf("thigh_size"), pf("thigh_size"), pf("lower_leg"), pf("lower_leg"), pf("lower_leg"), pf("paw_size"), pf("paw_size")]
		var sides := pn("leg_sides", 12)
		for side in [-1.0, 1.0]:
			var o := 0 if side < 0 else 4
			for front in [true, false]:
				var first := (FL_UP if front else HL_HIP) + o
				var b: Array = []
				for k in 4:
					b.append(BONES[first + k][2])
				var top := Vector3(side * 0.065, 0.8, -0.43) if front else Vector3(side * 0.05, 0.82, 0.44)
				var toe := Vector3(side * 0.1, 0.018, -0.47) if front else Vector3(side * 0.11, 0.018, 0.38)
				if top_y != 0.0:
					top.y += top_y
				if knees != 0.0:
					b[1] = (b[1] as Vector3) + Vector3(side * knees, 0, 0)
				if not front and hock != 0.0:
					b[2] = (b[2] as Vector3) + Vector3(0, 0, hock)
				if pl != 1.0:
					toe = (b[3] as Vector3) + (toe - (b[3] as Vector3)) * pl
				var pts := [top, b[0], b[0].lerp(b[1], 0.5), b[1], b[1].lerp(b[2], 0.5), b[2], b[3], toe]
				var dz := -sp if front else sp
				if stw != 1.0 or sp != 0.0:
					pts = pts.map(func(q): return Vector3(q.x * stw, q.y, q.z + dz))
				_part("legs#%s%s" % ["F" if front else "H", "L" if side < 0.0 else "R"], "body", pts[0], Vector3.DOWN, Vector3.FORWARD)
				var rad: Array
				if front:
					rad = [Vector2(0.055, 0.075), Vector2(0.058, 0.07), Vector2(0.045, 0.05), Vector2(0.036, 0.04), Vector2(0.028, 0.03), Vector2(0.022, 0.024), Vector2(0.026, 0.02), Vector2(0.018, 0.012)]
				else:
					rad = [Vector2(0.07, 0.09), Vector2(0.08, 0.105), Vector2(0.06, 0.08), Vector2(0.04, 0.045), Vector2(0.03, 0.035), Vector2(0.024, 0.026), Vector2(0.024, 0.02), Vector2(0.018, 0.012)]
				var k := lt * pf("fore_thickness" if front else "hind_thickness")
				for i in rad.size():
					var g: float = k * float(gk[i])
					if g != 1.0:
						rad[i] = (rad[i] as Vector2) * g
				var u := first
				var sk := [Vector3(CHEST if front else PELVIS, u, 0.6), Vector3(u, u, 0), Vector3(u, u, 0), Vector3(u, u + 1, 0.5),
					Vector3(u + 1, u + 1, 0), Vector3(u + 1, u + 2, 0.5), Vector3(u + 2, u + 3, 0.6), Vector3(u + 3, u + 3, 0)]
				var lfrom := body.v.size()
				loft(pts, rad, sk, stock, sides)
				# (the shoulder and the haunch: muscle under the body's fur - lit as the body is, no crease)
				if front:
					_melt(lfrom, Vector3(0, 0.73, 0), Vector3(0.15, 0.2, 1e3), func(q: Vector3) -> float: return smoothstep(0.5, 0.72, q.y) * 0.9)
				else:
					_melt(lfrom, Vector3(0, 0.76, 0), Vector3(0.15, 0.16, 1e3), func(q: Vector3) -> float: return smoothstep(0.5, 0.76, q.y) * 0.85)
				legs += 1

	## The brush: big and bushy, held low at rest, a white tip.
	func _tail() -> void:
		var chain := [BONES[TAIL0][2], BONES[TAIL1][2], BONES[TAIL2][2], BONES[TAIL3][2], Vector3(0, 0.34, 1.3)]
		var set_y := pf("tail_set", 0.0)
		_part("tail", "body", (chain[0] as Vector3) + Vector3(0, set_y, 0), Vector3.BACK, Vector3.UP)
		chain = about(chain, chain[0], pf("tail_length"))
		var droop := pf("tail_droop", 0.0)
		var curl := pf("tail_curl", 0.0)
		var swing := pf("tail_swing", 0.0)
		var base := 0.045 * pf("tail_base")
		var bush := 0.1 * pf("tail_bush")
		var peak := 0.6 * pf("tail_peak")
		var tipk := pf("tail_tip_size")
		var flat := 0.95 * pf("tail_flatten")
		var pts := []
		var rad := []
		var sk := []
		var n := pn("tail_rings", 16)
		for i in n + 1:
			var f := float(i) / n
			var seg := mini(int(f * 4.0), 3)
			var k := f * 4.0 - seg
			var p: Vector3 = (chain[seg] as Vector3).lerp(chain[seg + 1], k)
			if set_y != 0.0 or droop != 0.0 or curl != 0.0 or swing != 0.0:
				p += Vector3(swing * f * f, set_y - droop * f * f + curl * pow(f, 3.0), -curl * 0.5 * pow(f, 4.0))
			pts.append(p)
			var r := base + bush * sin(PI * pow(f, peak)) + 0.02 * f
			if f > 0.92:
				r *= ((1.0 - f) / 0.08 * 0.8 + 0.2) * tipk if tipk != 1.0 else (1.0 - f) / 0.08 * 0.8 + 0.2
			rad.append(Vector2(r, r * flat))
			var b0 := TAIL0 + seg
			var b1 := mini(b0 + 1, TAIL3)
			sk.append(Vector3(b0, b1, smoothstep(0.5, 1.0, k)))
			tail_rings += 1
		var tw := pf("tip_white")
		var wu := 0.4 * pf("tail_white_under")
		var dk := 0.25 * pf("tail_dark_top")
		var col := func(_i: int, dir: Vector3, _q: Vector3, f: float) -> Color:
			return coat(maxf(smoothstep(1.0 - 0.2 * tw, 1.0 - 0.14 * tw, f) if tw != 1.0 else smoothstep(0.8, 0.86, f), smoothstep(-0.4, -0.9, dir.y) * wu * (1.0 - f)), smoothstep(0.2, 0.6, dir.y) * dk * (1.0 - f))
		var tfrom := body.v.size()
		loft(pts, rad, sk, col, pn("tail_sides", 18))
		var tz0: float = (pts[0] as Vector3).z
		_melt(tfrom, Vector3(0, 0.76, 0.48), Vector3(0.15, 0.15, 0.22), func(q: Vector3) -> float: return (1.0 - smoothstep(tz0, tz0 + 0.16, q.z)) * 0.7)   # (out of the rump)


## One fox's rig and its motion.
class Rig:
	var sk: Skeleton3D
	var phase := 0.0
	var t := 0.0
	var act := "stand"            # (standing about: stand, look, sniff, sit, pounce)
	var act_t := 0.0
	var look := 0.0
	var look_to := 0.0
	var ear_t := 1.0
	var ear_flick := Vector2.ZERO
	var crouch := 0.0
	var pounce := -1.0           # (its leap's time, -1 when not leaping)
	var gait := Vector3(1, 0, 0) # (walk, trot, gallop weights)
	var rng := RandomNumberGenerator.new()
	var sit := 0.0
	var sniff := 0.0
	var tail_up := 0.0

	func _init(s: Skeleton3D, seed: int) -> void:
		sk = s
		rng.seed = seed
		act_t = rng.randf_range(1.0, 3.0)
		phase = rng.randf()

	## How fast it moves while leaping (m/s; -1: not leaping).
	func leap_speed() -> float:
		return 2.2 if pounce >= 0.35 and pounce < 1.15 else (0.0 if pounce >= 0.0 else -1.0)

	## The leap's height (unit space) - its body raised by CosmosCreature.
	func leap_height() -> float:
		if pounce < 0.35 or pounce > 1.15:
			return 0.0
		var f := (pounce - 0.35) / 0.8
		return sin(PI * f) * 0.85

	## One frame: `v` its speed (m/s), `size` its scale (m a unit), `idle` standing about, `alarm` fleeing.
	func step(delta: float, v: float, size: float, idle: bool, alarm: bool) -> void:
		t += delta
		# The gait by speed: walk under ~1 m/s, trot to ~3.5, gallop above.
		var vu := v / maxf(size, 0.05)   # (in units a second)
		var want := Vector3(1.0 - smoothstep(1.2, 1.9, vu), 0.0, smoothstep(4.0, 5.5, vu))
		want.y = maxf(0.0, 1.0 - want.x - want.z)
		gait = gait.lerp(want, 1.0 - exp(-delta * 4.0))
		var stride := gait.x * 0.55 + gait.y * 0.95 + gait.z * 1.7
		phase = fmod(phase + delta * maxf(vu / stride, 0.0), 1.0)
		var moving := clampf(vu / 0.5, 0.0, 1.0)
		# Standing about: its acts.
		if idle and v < 0.2 and pounce < 0.0:
			act_t -= delta
			if act_t <= 0.0:
				var r := rng.randf()
				act = "look" if r < 0.35 else ("sniff" if r < 0.6 else ("sit" if r < 0.8 else ("pounce" if r < 0.93 else "stand")))
				act_t = rng.randf_range(2.0, 5.0)
				look_to = rng.randf_range(-0.8, 0.8)
				if act == "pounce":
					pounce = 0.0
		elif not idle:
			act = "stand"
		if pounce >= 0.0:
			pounce += delta
			if pounce > 1.7:
				pounce = -1.0
				act = "sniff"
				act_t = 1.5
		if act == "look" and rng.randf() < delta * 0.8:
			look_to = rng.randf_range(-0.8, 0.8)
		var k := 1.0 - exp(-delta * 4.0)
		look = lerpf(look, look_to if act == "look" else 0.0, 1.0 - exp(-delta * 3.0))
		sit = lerpf(sit, 1.0 if act == "sit" and idle else 0.0, 1.0 - exp(-delta * 3.0))
		sniff = lerpf(sniff, 1.0 if act == "sniff" or (vu < 1.3 and v > 0.1 and not alarm) else 0.0, k)
		tail_up = lerpf(tail_up, gait.z * moving, k)
		# Ear flicks.
		ear_t -= delta
		if ear_t <= 0.0:
			ear_t = rng.randf_range(1.5, 5.0)
			ear_flick = Vector2(rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * 0.5
		ear_flick = ear_flick.lerp(Vector2.ZERO, 1.0 - exp(-delta * 8.0))
		_pose(moving, alarm)

	func _rot(b: int, x: float, y := 0.0, z := 0.0) -> void:
		sk.set_bone_pose_rotation(b, Quaternion.from_euler(Vector3(x, y, z)))

	## A leg's swing at its cycle point `p` (0..1): [upper, lower, wrist, paw] angles.
	func _leg(p: float, front: bool) -> Array:
		var duty := gait.x * 0.62 + gait.y * 0.5 + gait.z * 0.38
		var amp := gait.x * 0.32 + gait.y * 0.45 + gait.z * 0.75
		var lift := gait.x * 0.7 + gait.y * 1.0 + gait.z * 1.3
		var a: float
		var flex := 0.0
		if p < duty:
			a = lerpf(amp, -amp, p / duty)
		else:
			var q := (p - duty) / (1.0 - duty)
			a = lerpf(-amp, amp, smoothstep(0.0, 1.0, q))
			flex = sin(PI * q) * lift
		if front:
			return [a, -flex * 0.9, -flex * 0.5, -flex * 0.6 + (0.25 * amp if p > duty * 0.8 and p < duty else 0.0)]
		return [a * 0.9, flex * 0.7, -flex * 0.9, flex * 0.5]

	func _pose(moving: float, alarm: bool) -> void:
		# Leg phases: walk (lateral sequence), trot (diagonal pairs), gallop (rotary).
		var offs := {
			"fl": gait.x * 0.25 + gait.y * 0.0 + gait.z * 0.45,
			"fr": gait.x * 0.75 + gait.y * 0.5 + gait.z * 0.55,
			"hl": gait.x * 0.0 + gait.y * 0.5 + gait.z * 0.0,
			"hr": gait.x * 0.5 + gait.y * 0.0 + gait.z * 0.1}
		var legs := [["fl", FL_UP, true], ["fr", FR_UP, true], ["hl", HL_HIP, false], ["hr", HR_HIP, false]]
		var pitch := 0.0
		var lift := 0.0
		var spine := 0.0
		var cyc := phase * TAU
		# The body: a trot's light bounce, a gallop's rocking and spine flexing.
		lift += absf(sin(cyc * 2.0)) * 0.025 * gait.y * moving
		lift += sin(cyc) * 0.05 * gait.z * moving
		pitch += sin(cyc + 0.6) * 0.12 * gait.z * moving
		spine = sin(cyc + 1.2) * 0.22 * gait.z * moving
		# Sitting: the rump down, the front up, the hind legs folded under.
		lift -= sit * 0.33
		pitch += sit * 0.55
		# The pounce: crouch, the leap (nose up, then diving), the landing.
		var pf := pounce
		var leap_pose := 0.0
		if pf >= 0.0:
			if pf < 0.35:
				lift -= sin(pf / 0.35 * PI * 0.5) * 0.15
				pitch += -0.08
			elif pf < 1.15:
				var f := (pf - 0.35) / 0.8
				pitch += lerpf(0.55, -0.9, smoothstep(0.1, 0.9, f))
				leap_pose = 1.0
			else:
				var f2 := (pf - 1.15) / 0.55
				pitch += lerpf(-0.5, 0.0, f2)
				lift -= (1.0 - f2) * 0.1
		sk.set_bone_pose_position(PELVIS, (BONES[PELVIS][2] as Vector3) + Vector3(0, lift, 0))
		_rot(PELVIS, pitch)
		_rot(CHEST, spine - sit * 0.25)
		# Legs.
		for l in legs:
			var b: int = l[1]
			var front: bool = l[2]
			var p := fmod(phase + float(offs[l[0]]), 1.0)
			var ang: Array = _leg(p, front)
			for j in 4:
				ang[j] = float(ang[j]) * moving
			if front:
				ang[0] = float(ang[0]) - pitch * (1.0 - leap_pose) - sit * 0.05
				if leap_pose > 0.0:
					ang = [0.9, -0.4, -0.3, -0.3]   # (reaching forward into the dive)
				_rot(b, ang[0])
				_rot(b + 1, ang[1])
				_rot(b + 2, ang[2])
				_rot(b + 3, ang[3])
			else:
				var a0 := float(ang[0]) - pitch * (1.0 - leap_pose)
				var a1 := float(ang[1]) + sit * 1.6
				var a2 := float(ang[2]) - sit * 1.9
				var a3 := float(ang[3]) + sit * 0.3
				if leap_pose > 0.0:
					a0 = -0.9
					a1 = 0.2
					a2 = 0.3
					a3 = 0.3
				_rot(b, a0 + sit * 0.35)
				_rot(b + 1, a1)
				_rot(b + 2, a2)
				_rot(b + 3, a3)
		# Neck and head: level against the body's pitch, looking round, sniffing low.
		var bob := sin(cyc * 2.0) * 0.05 * gait.y * moving
		var level := 1.0 - leap_pose * 0.8   # (in the dive its head goes down with it)
		_rot(NECK, -sniff * 1.35 - pitch * 0.5 * level + sit * 0.1 + bob + gait.z * moving * -0.15, look * 0.6)
		_rot(HEAD, sniff * 0.45 - pitch * 0.4 * level, look * 0.5)
		# Ears: pricked, flicking; laid back when it flees.
		var back := -0.6 if alarm else 0.0
		_rot(EAR_L, back + ear_flick.x, 0.0, ear_flick.y * 0.6)
		_rot(EAR_R, back - ear_flick.y * 0.6, 0.0, -ear_flick.x * 0.6)
		# The tail: hanging low and swaying at rest, streaming out behind when running.
		var sway := sin(t * 1.3) * 0.12 * (1.0 - moving * 0.6) + sin(cyc) * 0.1 * moving
		var up := -0.35 * tail_up - 0.15 * gait.y * moving - sit * -0.2
		_rot(TAIL0, up - 0.1 + pitch * -0.3, sway)
		_rot(TAIL1, up * 0.8 + sin(t * 1.3 - 0.6) * 0.03, sway * 1.2)
		_rot(TAIL2, up * 0.6, sway * 1.3 + sin(t * 1.3 - 1.2) * 0.05)
		_rot(TAIL3, up * 0.4 + sit * 0.2, sway * 1.4)
