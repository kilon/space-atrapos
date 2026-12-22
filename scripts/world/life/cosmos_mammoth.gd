class_name CosmosMammoth
extends RefCounted
## The mushroom mammoth (CosmosFauna "mykelephas", kind "model": "mammoth") - a
## towering, calm grazer with a fungus growing from its back; its own model and
## motion, not the generic heavy kit: one shared skinned mesh (one surface, one
## draw call, a lower LOD for far off; made on a worker like the fox's) over a
## 31-bone rig each mammoth builds for itself (Rig):
##  - a massive body (a high domed shoulder, the back sloping to the rump, a
##    heavy hanging belly), thick pillar legs on broad round feet with toenails,
##    a big head with a domed skull, small deep-set eyes in wrinkled lids, large
##    fan ears, a long trunk (six bones) ending in a finger, curved tusks out,
##    down and up, a short tail with a tuft of coarse hair;
##  - the fungus: a stout stalk rising from the spine with a ring on it, a
##    broad domed cap with a wavy rolled rim, gills under it, warts over it (c2),
##    and small mushrooms sprouting from the shoulders and back;
##  - the skin (mammoth.gdshader): thick, cracked into plates, folded at the
##    joints and ringed along the trunk (bumped in the shader from the rest
##    position - CUSTOM0), mottled, sparse coarse hair, mud and dust low on the
##    legs, a little light through the ears; the cap moist, warted, gilled.
##    COLOR: r - 0..0.2 fungus (amount), 0.4 a toenail, 0.6 a tusk, 0.8 an eye;
##    g - a fold's strength on skin, the fungus's part (0 stalk, 0.5 gills, 1 the
##    cap), along a tusk, an eye's depth; b - thin / pink (ears, the trunk's tip,
##    the lip); a - hair.
## Rig.step() moves it: the walk a lateral-sequence four-beat gait (each hind
## foot, then the fore on its side), an amble when it hurries (no moment off the
## ground), the feet planted (each leg reaches its foot by IK; the body rises
## over the stance legs and sinks between them, swaying from side to side), the
## head nodding, the ears fanning slowly, the trunk swinging with the stride and
## the cap jiggling on its stalk; standing, it grazes (the trunk feeling over
## the ground, curling a mouthful up to its mouth, the jaw chewing), fans its
## ears, rests a hind leg, throws dust over its back, looks round, swishes its
## tail; hurt, it trumpets. Unit space (y up from the ground, forward -z);
## CosmosCreature scales it by the species' size.

const SHADER := preload("res://shaders/world/mammoth.gdshader")
## The ECurve cages (track D6, on since S4: creature_ec.gd).
const CEC := preload("res://scripts/world/life/creature_ec.gd")

## The bones: [name, parent, rest position (unit space, global)].
const BONES := [
	["pelvis", -1, Vector3(0, 1.2, 0.5)],
	["chest", 0, Vector3(0, 1.25, -0.35)],
	["neck", 1, Vector3(0, 1.36, -0.66)],
	["head", 2, Vector3(0, 1.46, -0.92)],
	["jaw", 3, Vector3(0, 1.22, -1.0)],
	["ear_l", 3, Vector3(-0.22, 1.5, -0.86)],
	["ear_l2", 5, Vector3(-0.33, 1.42, -0.64)],
	["ear_r", 3, Vector3(0.22, 1.5, -0.86)],
	["ear_r2", 7, Vector3(0.33, 1.42, -0.64)],
	["trunk0", 3, Vector3(0, 1.3, -1.19)],
	["trunk1", 9, Vector3(0, 1.1, -1.27)],
	["trunk2", 10, Vector3(0, 0.9, -1.3)],
	["trunk3", 11, Vector3(0, 0.7, -1.31)],
	["trunk4", 12, Vector3(0, 0.51, -1.3)],
	["trunk5", 13, Vector3(0, 0.34, -1.28)],
	["tail0", 0, Vector3(0, 1.2, 1.02)],
	["tail1", 15, Vector3(0, 0.95, 1.08)],
	["cap", 0, Vector3(0, 1.42, 0.08)],
	["cap_top", 17, Vector3(0, 1.84, 0.08)],
	["fl_up", 1, Vector3(-0.29, 1.18, -0.45)],
	["fl_low", 19, Vector3(-0.3, 0.7, -0.4)],
	["fl_foot", 20, Vector3(-0.3, 0.19, -0.46)],
	["fr_up", 1, Vector3(0.29, 1.18, -0.45)],
	["fr_low", 22, Vector3(0.3, 0.7, -0.4)],
	["fr_foot", 23, Vector3(0.3, 0.19, -0.46)],
	["hl_up", 0, Vector3(-0.28, 1.12, 0.6)],
	["hl_low", 25, Vector3(-0.29, 0.62, 0.52)],
	["hl_foot", 26, Vector3(-0.29, 0.19, 0.64)],
	["hr_up", 0, Vector3(0.28, 1.12, 0.6)],
	["hr_low", 28, Vector3(0.29, 0.62, 0.52)],
	["hr_foot", 29, Vector3(0.29, 0.19, 0.64)],
]
enum { PELVIS, CHEST, NECK, HEAD, JAW, EAR_L, EAR_L2, EAR_R, EAR_R2,
	TRUNK0, TRUNK1, TRUNK2, TRUNK3, TRUNK4, TRUNK5, TAIL0, TAIL1, CAP, CAP_TOP,
	FL_UP, FL_LOW, FL_FOOT, FR_UP, FR_LOW, FR_FOOT, HL_UP, HL_LOW, HL_FOOT, HR_UP, HR_LOW, HR_FOOT }
## Where the ankles stand (unit space height) - the soles flat on the ground under them.
const ANKLE_Y := 0.19
## Its bulk for the camera and shots (unit space): the body, the head - [centre, radii].
const BULK := [[Vector3(0, 1.12, 0.1), Vector3(0.5, 0.48, 0.98)], [Vector3(0, 1.45, -0.98), Vector3(0.3, 0.32, 0.32)]]

## What it's like (AssetProps - Morpheas's sliders; each at its default the game's mammoth): its skin's marks.
const PROPS := [
	["Skin", [
		["fold_depth", 1.0, 0.0, 2.5, "How deep the folds in its skin are, all over it (x their own)."],
		["hair_amount", 1.0, 0.0, 3.0, "How much coarse hair grows over its skin (x its own)."],
		["pink_amount", 1.0, 0.0, 2.5, "How pink its thin skin is: the ears, the lip, the trunk's tip (x its own)."],
		["fungus_amount", 1.0, 0.0, 1.25, "How strongly the fungus shows on the stalk, the cap and the sprouts (x its own)."],
	]],
]

## Its parts (AssetParts): the body, the head, its eyes, the trunk, the tusks, the ears, the legs and their
## toenails, the tail and its tuft, the fungus on its back, its cap and the sprouts - each with its own properties
## (and the shared shape and warp); each separate piece (an eye, a toenail, a sprout) a part of its own.
const PARTS := [
	["body", "Body", "Animal bodies", [
		["Frame", [
			["body_length", 1.0, 0.6, 1.6, "The body's length from the chest to the rump (x its own)."],
			["body_width", 1.0, 0.6, 1.6, "The body's width (x its own)."],
			["body_depth", 1.0, 0.6, 1.5, "The body's depth from the back to the belly (x its own)."],
			["chest_width", 1.0, 0.6, 1.6, "The chest's width, fading towards the rump (x its own)."],
			["rump_width", 1.0, 0.6, 1.6, "The rump's width, fading towards the chest (x its own)."],
			["flank_bulge", 0.0, -0.3, 0.4, "The flanks fuller (over 0) or leaner (under 0) in the middle."],
			["body_square", 1.0, 0.6, 2.0, "The body's sections rounder (under 1) or squarer (over 1)."],
		]],
		["Back and belly", [
			["shoulder_height", 0.0, -0.2, 0.25, "The shoulders' dome raised or lowered (units)."],
			["rump_height", 0.0, -0.2, 0.25, "The rump raised or lowered (units)."],
			["back_sag", 0.0, -0.15, 0.2, "The back sagging in the middle (over 0) or arched (under 0)."],
			["belly_hang", 0.0, -0.15, 0.25, "The belly hanging lower (over 0) or drawn up (under 0)."],
		]],
		["Skin", [
			["belly_folds", 1.0, 0.0, 2.5, "The folds where the belly hangs (x their own)."],
			["hump_hair", 1.0, 0.0, 1.6, "The coarse hair over the shoulders' dome (x its own)."],
		]],
		["Detail", [
			["body_rings", 20, 8, 40, "Rings along the body."],
			["body_sides", 22, 10, 40, "Points round each of the body's rings."],
		]],
	]],
	["head", "Head", "Animal heads", [
		["Skull", [
			["skull_size", 1.0, 0.7, 1.4, "The skull's size (x its own)."],
			["skull_dome", 1.0, 0.6, 1.6, "How high the skull is domed (x its own)."],
			["skull_width", 1.0, 0.6, 1.5, "The skull's width at the cheeks (x its own)."],
			["jaw_depth", 1.0, 0.6, 1.5, "How deep the jaw and cheeks hang (x their own)."],
			["head_length", 1.0, 0.6, 1.6, "The head's length from the neck to the brow (x its own)."],
			["head_square", 1.0, 0.6, 2.0, "The skull rounder (under 1) or squarer (over 1)."],
			["temple_folds", 1.0, 0.0, 2.0, "The wrinkles over the temples (x their own)."],
			["head_sides", 22, 10, 40, "Points round each of the skull's rings."],
		]],
		["Neck", [
			["neck_thickness", 1.0, 0.7, 1.4, "The neck's thickness (x its own)."],
			["neck_folds", 1.0, 0.0, 1.4, "The folds round the neck (x their own)."],
		]],
		["Face", [
			["lip_size", 1.0, 0.4, 2.0, "The lower lip's size (x its own)."],
			["lip_width", 1.0, 0.5, 2.0, "The lower lip's width (x its own)."],
			["lip_pink", 1.0, 0.0, 2.5, "How pink the lower lip is (x its own)."],
			["crown_hair", 1.0, 0.0, 1.25, "The coarse hair on the crown of the head (x its own)."],
			["head_rings", 9, 4, 24, "Rings along the skull."],
		]],
	]],
	["eyes", "Eye", "Animal eyes", [
		["Eye", [
			["eye_size", 1.0, 0.5, 2.5, "The eyes' size (x their own)."],
			["eye_spacing", 1.0, 0.8, 1.25, "How far apart the eyes are (x their own)."],
			["eye_height", 0.0, -0.08, 0.06, "The eyes higher or lower on the head (units)."],
			["eye_forward", 0.0, -0.05, 0.05, "The eyes set further forward (over 0) or back (units)."],
			["eye_angle", 1.0, 0.3, 2.5, "How far out to the sides the eyes look (x their own)."],
			["eye_tilt", 0.0, -0.5, 0.5, "The eyes looking up (over 0) or down (under 0)."],
			["eye_depth", 1.0, -1.0, 2.0, "How far out of the lids the eyes sit (x their own)."],
			["eye_rings", 4, 3, 12, "Rings round each eye."],
			["eye_sides", 8, 4, 20, "Points round each of an eye's rings."],
		]],
		["Lids", [
			["lid_size", 1.0, 0.5, 1.8, "The wrinkled lids round the eyes (x their own)."],
			["lid_width", 1.0, 0.5, 1.8, "The lids' width (x their own)."],
			["lid_height", 1.0, 0.5, 1.8, "The lids' height (x their own)."],
			["lid_folds", 1.0, 0.0, 1.0, "How deeply the lids are wrinkled (x their own)."],
			["lid_rings", 6, 3, 12, "Rings round each lid."],
			["lid_sides", 14, 4, 24, "Points round each of a lid's rings."],
		]],
	], ["L", "R"]],
	["trunk", "Trunk", "Animal snouts", [
		["Shape", [
			["trunk_length", 1.0, 0.5, 1.6, "The trunk's length (x its own)."],
			["trunk_reach", 0.0, -0.3, 0.5, "The trunk held out forward (over 0) or drawn back (under 0) towards its tip (units)."],
			["trunk_sway", 0.0, -0.4, 0.4, "The trunk's tip swung to one side (units)."],
			["trunk_curl", 0.0, -0.4, 0.6, "The trunk's tip curled up and forward (units)."],
		]],
		["Thickness", [
			["trunk_thickness", 1.0, 0.5, 1.8, "The trunk's thickness all along (x its own)."],
			["trunk_root", 1.0, 0.6, 1.6, "Its thickness at the root, under the brow (x its own)."],
			["trunk_tip", 1.0, 0.4, 2.5, "Its thickness at the tip (x its own)."],
			["trunk_flatten", 1.0, 0.6, 1.3, "The trunk rounder (over 1) or flatter (under 1) in section."],
		]],
		["Tip", [
			["finger_size", 1.0, 0.0, 2.5, "The finger at the trunk's tip (x its own; 0 none)."],
			["finger_length", 1.0, 0.4, 2.5, "How long the finger is (x its own)."],
			["tip_pink", 1.0, 0.0, 1.25, "How pink the trunk's tip is (x its own)."],
		]],
		["Skin", [
			["trunk_folds", 1.0, 0.0, 1.4, "The rings and folds along the trunk (x their own)."],
			["trunk_hair", 1.0, 0.0, 3.0, "The coarse hair on the trunk's back (x its own)."],
			["trunk_rings", 20, 8, 40, "Rings along the trunk."],
			["trunk_sides", 20, 6, 24, "Points round each of the trunk's rings."],
		]],
	]],
	["tusks", "Tusk", "Animal horns", [
		["Shape", [
			["tusk_type", 0, ["its own", "straight", "curled", "short"], "The tusks' shape: its own curve, straight out, curled round and up, or short stubs."],
			["tusk_length", 1.0, 0.4, 1.8, "The tusks' length (x their own)."],
			["tusk_spread", 1.0, 0.3, 2.0, "How far out to the sides the tusks curve (x their own)."],
			["tusk_root", 0.0, -0.05, 0.08, "The tusks' roots further apart (over 0) or closer (under 0) (units)."],
			["tusk_droop", 0.0, -0.2, 0.25, "The tusks sagging down in the middle (units)."],
			["tusk_curve", 0.0, -0.3, 0.4, "The tusks' tips turned up (over 0) or down (under 0) (units)."],
			["tusk_forward", 0.0, -0.2, 0.4, "The tusks reaching further forward (units)."],
			["tusk_spiral", 0.0, 0.0, 0.12, "The tusks twisting round in a spiral (units)."],
		]],
		["Ivory", [
			["tusk_thickness", 1.0, 0.5, 2.0, "The tusks' thickness at the root (x their own)."],
			["tusk_taper", 1.0, 0.4, 2.5, "How soon the tusks taper (under 1 sooner, over 1 later)."],
			["tusk_age", 1.0, 0.3, 3.0, "How far the dark old ivory reaches along them (under 1 further)."],
			["tusk_rings", 12, 6, 30, "Rings along each tusk."],
			["tusk_sides", 10, 5, 20, "Points round each of the tusks' rings."],
		]],
		["Sheath", [
			["sheath_size", 1.0, 0.5, 1.8, "The skin sheathing the tusks' roots (x its own)."],
			["sheath_length", 1.0, 0.5, 2.0, "How far down the tusks the sheath reaches (x its own)."],
		]],
	], ["L", "R"]],
	["ears", "Ear", "Animal ears", [
		["Shape", [
			["ear_size", 1.0, 0.5, 1.6, "The ears' size (x their own)."],
			["ear_height", 1.0, 0.6, 1.6, "How far down the ears hang (x their own)."],
			["ear_width", 1.0, 0.5, 1.8, "How wide the ears fan back (x their own)."],
			["ear_top", 1.0, 0.4, 1.8, "Their upper half's width (x its own)."],
			["ear_lobe", 1.0, 0.4, 2.0, "Their lower lobe's width (x its own)."],
			["ear_flare", 1.0, 0.0, 2.5, "How far out from the head they fan (x their own)."],
			["ear_cup", 1.0, -1.0, 3.0, "How much the ears are cupped (x their own; under 0 turned out)."],
		]],
		["Place", [
			["ear_drop", 0.0, -0.15, 0.12, "The ears set higher (over 0) or lower (under 0) on the head (units)."],
			["ear_set_back", 0.0, -0.1, 0.15, "The ears set further back on the head (units)."],
		]],
		["Skin", [
			["ear_ragged", 1.0, 0.0, 4.0, "How ragged the ears' edges are (x their own)."],
			["ear_thickness", 1.0, 0.3, 3.0, "The ears' thickness (x their own)."],
			["ear_pink", 1.0, 0.0, 1.6, "How pink the ears are (x their own)."],
			["ear_veins", 1.0, 0.0, 1.0, "The veined, thin skin inside the ears (x its own)."],
			["ear_rings", 10, 4, 24, "Rings down each ear."],
			["ear_sides", 12, 6, 24, "Points round each of the ears' rings."],
		]],
	], ["L", "R"]],
	["legs", "Leg", "Animal legs", [
		["Build", [
			["leg_thickness", 1.0, 0.6, 1.5, "All the legs' thickness (x their own)."],
			["fore_thickness", 1.0, 0.6, 1.5, "The forelegs' thickness (x their own)."],
			["hind_thickness", 1.0, 0.6, 1.5, "The hind legs' thickness (x their own)."],
			["stance_width", 1.0, 0.7, 1.5, "How far apart the legs stand, side to side (x their own)."],
			["leg_spacing", 0.0, -0.15, 0.2, "The fore and hind legs further apart (over 0) or closer (under 0) (units)."],
		]],
		["Joints", [
			["thigh_size", 1.0, 0.6, 1.6, "The upper arms and thighs (x their own)."],
			["knee_size", 1.0, 0.6, 1.6, "The elbows and knees (x their own)."],
			["ankle_size", 1.0, 0.6, 1.6, "The forearms, shins and ankles (x their own)."],
			["foot_size", 1.0, 0.6, 1.8, "The broad round feet (x their own)."],
		]],
		["Stance", [
			["leg_lean", 0.0, -0.08, 0.08, "The legs leaning out (over 0) or in (under 0) towards the feet."],
			["leg_rake", 0.0, -0.08, 0.08, "The legs raked back (over 0) or forward (under 0) towards the feet."],
			["sole_size", 1.0, 0.6, 1.6, "The soles' size (x their own)."],
		]],
		["Skin", [
			["leg_folds", 1.0, 0.0, 1.0, "The folds at the knees and ankles (x their own)."],
			["leg_hair", 1.0, 0.0, 6.0, "The coarse hair on the legs (x its own)."],
			["leg_sides", 22, 6, 28, "Points round each of the legs' rings."],
		]],
	], ["FL", "FR", "HL", "HR"]],
	["nails", "Toenail", "Animal claws", [
		["Count", [
			["nails_fore", 4, 1, 6, "Toenails round each forefoot."],
			["nails_hind", 3, 1, 6, "Toenails round each hind foot."],
			["nail_spread", 1.0, 0.4, 1.6, "How far round the foot the toenails spread (x their own)."],
			["nail_turn", 0.0, -0.6, 0.6, "The toenails turned round the foot to one side (radians)."],
			["nail_stagger", 0.0, -0.15, 0.15, "Every other toenail set further out (over 0) or in (units of the foot)."],
		]],
		["Size", [
			["nail_size", 1.0, 0.4, 2.0, "The toenails' size (x their own)."],
			["nail_fore_size", 1.0, 0.5, 1.8, "The forefeet's toenails (x their own)."],
			["nail_hind_size", 1.0, 0.5, 1.8, "The hind feet's toenails (x their own)."],
			["nail_width", 1.0, 0.5, 1.8, "The toenails' width (x their own)."],
			["nail_height", 1.0, 0.5, 2.0, "The toenails' height (x their own)."],
		]],
		["Place", [
			["nail_reach", 1.0, 0.7, 1.3, "How far out round the foot the toenails sit (x their own)."],
			["nail_lift", 0.0, -0.03, 0.05, "The toenails higher or lower on the foot (units)."],
			["nail_tilt", 0.0, -0.6, 0.6, "The toenails tipped up (over 0) or down (under 0)."],
			["nail_rings", 6, 2, 8, "Rings round each toenail."],
			["nail_sides", 10, 3, 12, "Points round each of a toenail's rings."],
		]],
	], ["FL1", "FL2", "FL3", "FL4", "FR1", "FR2", "FR3", "FR4", "HL1", "HL2", "HL3", "HR1", "HR2", "HR3"]],
	["tail", "Tail", "Animal tails", [
		["Tail", [
			["tail_length", 1.0, 0.4, 2.2, "The tail's length (x its own)."],
			["tail_thickness", 1.0, 0.5, 2.0, "The tail's thickness (x its own)."],
			["tail_taper", 1.0, 0.3, 1.8, "The tail thinner (under 1) or fuller (over 1) towards its tip."],
			["tail_curve", 0.0, -0.2, 0.3, "The tail curving out behind (units)."],
			["tail_swing", 0.0, -0.2, 0.2, "The tail swung to one side (units)."],
			["tail_height", 0.0, -0.15, 0.1, "The tail set higher or lower on the rump (units)."],
			["tail_folds", 1.0, 0.0, 1.6, "The folds along the tail (x their own)."],
			["tail_hair", 1.0, 0.0, 1.0, "The hair along the tail towards its tip (x its own)."],
			["tail_sides", 8, 4, 16, "Points round each of the tail's rings."],
		]],
		["Section", [
			["tail_root", 1.0, 0.5, 2.0, "Its thickness at the root (x its own)."],
			["tail_mid", 1.0, 0.5, 2.0, "Its thickness in the middle (x its own)."],
			["tail_tip", 1.0, 0.5, 2.5, "Its thickness at the tip (x its own)."],
			["tail_flatten", 1.0, 0.4, 1.6, "The tail flatter (under 1) or deeper (over 1) in section."],
			["tail_kink", 0.0, -0.06, 0.08, "A kink back (over 0) or forward in its middle (units)."],
			["tail_pink", 0.0, 0.0, 1.0, "How pink the tail's skin is."],
		]],
	]],
	["tuft", "Tuft", "Animal tufts", [
		["Strands", [
			["tuft_strands", 7, 1, 16, "Strands of coarse hair in the tuft."],
			["tuft_length", 1.0, 0.3, 2.5, "The tuft's length (x its own)."],
			["tuft_thickness", 1.0, 0.4, 2.5, "The strands' thickness (x their own)."],
			["tuft_mid", 1.0, 0.4, 2.0, "The strands' thickness in their middle (x their own)."],
			["tuft_taper", 1.0, 0.0, 4.0, "The strands' thickness at their ends (x their own)."],
			["tuft_ragged", 1.0, 0.0, 4.0, "How ragged the tuft's ends are (x their own)."],
			["strand_sides", 4, 3, 8, "Points round each strand."],
		]],
		["Spread", [
			["tuft_spread", 1.0, 0.0, 3.0, "How far the strands splay out (x their own)."],
			["tuft_ring", 1.0, 0.3, 2.5, "How wide the ring the strands grow from is (x its own)."],
			["tuft_curl", 1.0, -2.0, 4.0, "How much the strands bow out in their middle (x their own)."],
			["tuft_twist", 0.0, -1.5, 1.5, "The strands twisted round the tail (radians)."],
			["tuft_sway", 0.0, -0.1, 0.1, "The tuft swung to one side (units)."],
			["tuft_drop", 0.0, -0.05, 0.08, "The tuft hanging lower (over 0) or higher (units)."],
		]],
		["Hair", [
			["tuft_hair", 1.0, 0.0, 1.0, "How coarse and dark the hair is (x its own)."],
			["tuft_folds", 0.0, 0.0, 1.0, "Folds of skin where the strands grow."],
		]],
	]],
	["fungus", "Fungus", "Animal growths", [
		["Stalk", [
			["stalk_z", 0.0, -0.4, 0.4, "Where along the back the stalk rises (units; forward under 0)."],
			["stalk_height", 1.0, 0.5, 2.0, "How tall the stalk stands (x its own)."],
			["stalk_thickness", 1.0, 0.5, 1.8, "The stalk's thickness (x its own)."],
			["stalk_flare", 1.0, 0.6, 1.6, "How broad its foot spreads over the back (x its own)."],
			["ring_size", 1.0, 0.0, 2.0, "The ring round the stalk (x its own)."],
			["ring_height", 0.0, -0.08, 0.04, "The ring higher or lower on the stalk (units)."],
		]],
		["Look", [
			["cap_shift", 0.0, -0.3, 0.3, "The cap leaning out to one side on its stalk (units)."],
			["stalk_sides", 16, 6, 32, "Points round the stalk and its ring."],
			["stalk_mid", 1.0, 0.5, 1.8, "The stalk's thickness above its foot (x its own)."],
			["stalk_top", 1.0, 0.5, 2.0, "The stalk's thickness under the cap (x its own)."],
			["stalk_sink", 1.0, -1.0, 4.0, "How deep the stalk's foot sinks into the back (x its own)."],
			["stalk_tint", 1.0, 0.0, 1.25, "How strongly the fungus shows on the stalk (x its own)."],
			["ring_flare", 1.0, 0.5, 2.0, "How far the ring's lower edge flares (x its own)."],
			["ring_length", 1.0, 0.3, 3.0, "How far down the stalk the ring hangs (x its own)."],
			["ring_shade", 1.0, 0.0, 6.0, "The ring's shade (x its own)."],
		]],
	]],
	["cap", "Cap", "Animal growths", [
		["Shape", [
			["cap_size", 1.0, 0.5, 1.8, "The cap's width (x its own)."],
			["cap_height", 1.0, 0.3, 2.0, "How high the cap is domed (x its own)."],
			["cap_crown", 0.0, -0.06, 0.1, "The cap's crown raised (over 0) or flattened (units)."],
			["cap_shoulder", 1.0, 0.7, 1.3, "How full the cap's shoulders are (x their own)."],
			["cap_rim_width", 1.0, 0.8, 1.3, "How far out the rim reaches (x its own)."],
			["cap_lift", 0.0, -0.05, 0.1, "The cap set higher or lower on its stalk (units)."],
			["cap_sides", 26, 10, 48, "Points round the cap."],
		]],
		["Rim", [
			["rim_roll", 0.0, -0.03, 0.05, "The cap's rim rolled further under (over 0) or opened out (under 0) (units)."],
			["cap_wave", 1.0, 0.0, 3.0, "How wavy the cap's rim is (x its own)."],
			["cap_lobes", 3, 2, 8, "The broad lobes round the rim."],
			["cap_ripple", 1.0, 0.0, 5.0, "The fine ripples round the rim (x their own)."],
			["cap_tilt", 1.0, -2.0, 4.0, "How far the cap tips to one side (x its own)."],
		]],
		["Underside", [
			["gill_depth", 0.0, -0.05, 0.08, "How far up under the cap the gills reach (units)."],
			["gill_shade", 1.0, 0.0, 2.0, "The gills' shade (x their own)."],
			["cap_shade", 1.0, 0.0, 1.0, "The cap's top shade (x its own)."],
		]],
	]],
	["sprouts", "Sprout", "Animal growths", [
		["Place", [
			["sprouts", 4, 0, 4, "How many small mushrooms sprout from the shoulders and back."],
			["sprout_spread", 1.0, 0.4, 1.5, "How far apart the sprouts grow over the back (x their own)."],
			["sprout_shift", 0.0, -0.3, 0.3, "The sprouts moved forward (under 0) or back (over 0) along the back (units)."],
			["sprout_sink", 1.0, -2.0, 4.0, "How deep the sprouts' feet sink into the skin (x their own)."],
			["sprout_lean", 1.0, -2.0, 4.0, "How far the sprouts lean out (x their own)."],
		]],
		["Stalk", [
			["sprout_height", 1.0, 0.3, 2.5, "How tall the sprouts stand (x their own)."],
			["sprout_stalk", 1.0, 0.4, 2.0, "The sprouts' stalks' thickness (x their own)."],
			["sprout_stalk_sides", 6, 3, 12, "Points round each sprout's stalk."],
		]],
		["Cap", [
			["sprout_size", 1.0, 0.4, 2.5, "The sprouts' caps' width (x their own)."],
			["sprout_dome", 1.0, 0.0, 3.0, "How high the sprouts' caps are domed (x their own)."],
			["sprout_flare", 1.0, 0.5, 1.6, "How full the caps' shoulders are (x their own)."],
			["sprout_rim", 1.0, -1.0, 3.0, "How far the caps' rims curl down (x their own)."],
			["sprout_gills", 1.0, 0.2, 3.0, "How wide the gills under the caps reach in (x their own)."],
			["sprout_bloom", 1.0, 0.0, 1.25, "How strongly the fungus shows on the sprouts (x its own)."],
			["sprout_sides", 10, 5, 24, "Points round each sprout's cap."],
		]],
	], ["1", "2", "3", "4"]],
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
	_task = WorkerThreadPool.add_task(_built.run, false, "mammoth mesh")


static func is_ready() -> bool:
	return _mesh != null or (_task >= 0 and WorkerThreadPool.is_task_completed(_task))


static func mesh() -> ArrayMesh:
	if _mesh == null:
		start()
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		var b := _built
		var m := ArrayMesh.new()
		var fmt := Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, b.arrays, [], b.lods, fmt)
		m.custom_aabb = AABB(Vector3(-1.6, -0.3, -2.4), Vector3(3.2, 2.9, 3.9))   # (the trunk raised, the ears spread)
		made = {"legs": b.legs, "toenails": b.nails, "tusks": b.tusks, "ears": b.ears, "eyes": b.eyes, "trunk_rings": b.trunk_rings,
			"cap_sides": b.cap_sides, "growths": b.growths, "tuft": b.tuft, "tris": b.body.idx.size() / 3, "verts": b.body.v.size(),
			"lods": b.lods.size(), "lod_tris": b.lod_tris, "build_ms": b.ms}
		_built = null
		_mesh = m
	return _mesh


## (Morpheas: a worker) A mammoth built with properties `vals` (AssetProps.values - the game's has none) in its
## parts (AssetParts): {"surfaces": [[part id, arrays, surface]...], "joints", "format"} - each part's own
## vertices of the one skinned mesh, at rest (its rig moves them as it moves the game's).
static func build_parts(vals: Dictionary) -> Dictionary:
	var b := Builder.new()
	b.pv = vals
	b.lod = false
	b.run()
	var out: Array = []
	var by: Dictionary = CEC.split_of(b.body)
	for id: String in by:
		out.append([id, by[id], 0])
	var res := {"surfaces": out, "joints": b.joints(), "format": Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT}
	if b.body.has_meta("ec"):
		res["ecm"] = CEC.model("mammoth", b.body.get_meta("ec")["objects"])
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


## A mammoth's skeleton (its bones at rest).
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


static func rig(sk: Skeleton3D, seed: int) -> Rig:
	return Rig.new(sk, seed)


## A point `at` (local to the creature, metres) against its bulk: how far along
## the ray o + dir * s (s up to `limit`) it enters the body or the head, or INF.
## `size`: metres a unit.
static func ray_hit(o: Vector3, dir: Vector3, limit: float, size: float) -> float:
	var best := INF
	for e: Array in BULK:
		var c: Vector3 = (e[0] as Vector3) * size
		var r: Vector3 = (e[1] as Vector3) * size
		var lo := (o - c) / r
		var ld := dir / r
		var a := ld.dot(ld)
		var bq := lo.dot(ld)
		var cq := lo.dot(lo) - 1.0
		var disc := bq * bq - a * cq
		if disc < 0.0:
			continue
		var s := (-bq - sqrt(disc)) / a
		if cq < 0.0:
			s = 0.0   # (starting inside)
		if s >= 0.0 and s < limit:
			best = minf(best, s)
	return best


## The mesh's vertices with their bones and weights, and each one's rest place (CUSTOM0: the skin's detail).
class MamPart extends CosmosFox.FoxPart:
	var seams := PackedInt32Array()   # (pairs: a ring's first and last vertex - one normal)

	func arrays() -> Array:
		var n := PackedVector3Array()
		n.resize(v.size())
		for i in range(0, idx.size(), 3):
			var a := idx[i]
			var b := idx[i + 1]
			var c := idx[i + 2]
			var f := (v[c] - v[a]).cross(v[b] - v[a])
			n[a] += f
			n[b] += f
			n[c] += f
		for k in range(0, seams.size(), 2):
			var s := n[seams[k]] + n[seams[k + 1]]
			n[seams[k]] = s
			n[seams[k + 1]] = s
		for i in n.size():
			n[i] = n[i].normalized() if n[i].length_squared() > 1e-20 else Vector3.UP
		flat_n = n
		var arr := super()
		arr[Mesh.ARRAY_CUSTOM0] = rest
		return arr


class Builder:
	var body := MamPart.new()
	var arrays: Array
	var lods := {}
	var lod_tris := 0
	var legs := 0
	var nails := 0
	var tusks := 0
	var ears := 0
	var eyes := 0
	var trunk_rings := 0
	var cap_sides := 0
	var growths := 0
	var tuft := 0
	var ms := 0.0
	var pv := {}       # (the build's properties - AssetProps.values; {} the game's: each one its default)
	var lod := true    # (its levels of detail made: the game's; Morpheas's parts need none)
	var jl := []       # (where its parts meet: joints())

	func run() -> void:
		var t0 := Time.get_ticks_usec()
		_torso()
		_head()
		_trunk()
		_tusks()
		_ears()
		_legs()
		_tail()
		_fungus()
		arrays = body.arrays()
		# (as ECurve cages: one smooth object a sweep, weights per point)
		arrays = preload("res://scripts/world/life/creature_ec.gd").cage_part(body, {"bones": preload("res://scripts/world/life/creature_ec.gd").bone_names(CosmosMammoth.BONES), "mat": "creature.mammoth", "name": "mammoth"}, arrays)["arrays"]
		var bl: Array = preload("res://scripts/world/looks/skin_blend.gd").mesh(arrays[Mesh.ARRAY_VERTEX], arrays[Mesh.ARRAY_NORMAL], arrays[Mesh.ARRAY_INDEX], 0.6, 100, 0.11)   # (the legs, the head, the trunk and the stalk grown out of one another)
		arrays[Mesh.ARRAY_VERTEX] = bl[0]
		arrays[Mesh.ARRAY_NORMAL] = bl[1]
		if lod:
			_lod()
		ms = (Time.get_ticks_usec() - t0) / 1000.0

	## Property `k` of the build (`d` its default - the game's mammoth).
	func pf(k: String, d := 1.0) -> float:
		return float(pv.get(k, d))

	func pn(k: String, d: int) -> int:
		return int(pv.get(k, d))

	## Where its parts meet (AssetParts: [parent, child, at, the way out, up, a mirrored pair]).
	func joints() -> Array:
		return jl

	## What's made from here on is part `id`'s, on `parent` at `at` (the way out `dir`, its up `up`).
	func _part(id: String, parent: String, at: Vector3, dir: Vector3, up: Vector3) -> void:
		body.use(id)
		if parent != "":
			jl.append([parent, id, at, dir.normalized(), up])

	## A simpler mesh for far off - the shared chain (LodKit: meshoptimizer, the
	## seams and the weights kept), its levels keyed by their error, as Godot picks them.
	func _lod() -> void:
		lods = LodKit.lods(arrays, Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT)
		lod_tris = LodKit.coarsest(lods, body.idx.size() / 3)

	func _vert(q: Vector3, c: Color, uv: Vector2, sk: Vector3) -> int:
		var i := body.add(q, c, uv, Vector2.ZERO)
		var w := clampf(sk.z, 0.0, 1.0)
		if int(sk.x) == int(sk.y):
			w = 0.0
		body.bones.append_array([int(sk.x), int(sk.y), 0, 0])
		body.weights.append_array([1.0 - w, w, 0.0, 0.0])
		body.rest.append_array([q.x, q.y, q.z])
		return i

	## A colour as the asset's skin properties have it (the folds, the pink, the hair; the fungus's amount) - its
	## nails, tusks and eyes as they are.
	func _skinned(c: Color) -> Color:
		if c.r >= 0.3:
			return c
		if c.r > 0.0:
			var fa := pf("fungus_amount")
			if fa != 1.0:
				c.r = minf(c.r * fa, 0.25)
			return c
		var fd := pf("fold_depth")
		var pk := pf("pink_amount")
		var hr := pf("hair_amount")
		if fd != 1.0:
			c.g = minf(c.g * fd, 1.0)
		if pk != 1.0:
			c.b = minf(c.b * pk, 1.0)
		if hr != 1.0:
			c.a = minf(c.a * hr, 1.0)
		return c

	## Rings of `sides` vertices: ring i = [centre, ex, ey up, ey down, superellipse
	## exponent, bones Vector3(a, b, weight of b)] - a vertex at angle t:
	## centre + ex f(cos t) + ey f(sin t), the frame (ex, ey, the way on) right-handed;
	## `col` its colour (ring, outward, place, along 0..1); `skf` (optional) a bone
	## pair per vertex (ring, place) in place of the ring's; `warp` (optional) moves it (ring, place, angle).
	func sweep(rings: Array, col: Callable, sides: int, close_a := true, close_b := true, skf := Callable(), warp := Callable()) -> void:
		var n := rings.size()
		var base := body.v.size()
		preload("res://scripts/world/life/creature_ec.gd").note_grid(body, base, n, sides + 1)
		var total := 0.0
		for i in range(1, n):
			total += ((rings[i][0] as Vector3) - (rings[i - 1][0] as Vector3)).length()
		var along := 0.0
		for i in n:
			var r: Array = rings[i]
			var c: Vector3 = r[0]
			if i > 0:
				along += (c - (rings[i - 1][0] as Vector3)).length()
			var ex: Vector3 = r[1]
			var eyu: Vector3 = r[2]
			var eyd: Vector3 = r[3]
			var e := 2.0 / float(r[4])
			for j in sides + 1:
				var a := TAU * j / sides
				var ca := cos(a)
				var sa := sin(a)
				var q: Vector3 = c + ex * signf(ca) * pow(absf(ca), e) + (eyu if sa >= 0.0 else eyd) * signf(sa) * pow(absf(sa), e)
				if warp.is_valid():
					q = warp.call(i, q, a)
				var dir := (q - c).normalized()
				var sk: Vector3 = skf.call(i, q) if skf.is_valid() else r[5]
				_vert(q, _skinned(col.call(i, dir, q, along / maxf(total, 1e-5))), Vector2(float(j) / sides, along), sk)
			body.seams.append_array([base + i * (sides + 1), base + i * (sides + 1) + sides])
		for i in n - 1:
			for j in sides:
				var a := base + i * (sides + 1) + j
				var b := a + sides + 1
				body.tri(a, a + 1, b)
				body.tri(a + 1, b + 1, b)
		for e in [0, n - 1]:
			if (e == 0 and not close_a) or (e == n - 1 and not close_b):
				continue
			var ring: int = base + e * (sides + 1)
			var c := _vert(rings[e][0], body.col[ring], Vector2(0.5, along if e > 0 else 0.0), skf.call(e, rings[e][0]) if skf.is_valid() else rings[e][5])
			for j in sides:
				if e == 0:
					body.tri(c, ring + j + 1, ring + j)
				else:
					body.tri(c, ring + j, ring + j + 1)

	## A tube through `pts` (radii `rad`: x across, y the other way), its rings
	## bound to `sk` - the frames carried along it.
	func tube(pts: Array, rad: Array, sk: Array, col: Callable, sides: int, close_a := true, close_b := true, skf := Callable()) -> void:
		var n := pts.size()
		var t0: Vector3 = ((pts[1] as Vector3) - (pts[0] as Vector3)).normalized()
		var up := Vector3.UP if absf(t0.y) < 0.9 else Vector3.BACK
		var rings := []
		for i in n:
			var t: Vector3
			if i == 0:
				t = t0
			elif i == n - 1:
				t = ((pts[i] as Vector3) - (pts[i - 1] as Vector3)).normalized()
			else:
				t = ((pts[i + 1] as Vector3) - (pts[i - 1] as Vector3)).normalized()
			up = (up - t * up.dot(t)).normalized()
			var side := up.cross(t).normalized()
			var r: Vector2 = rad[i]
			rings.append([pts[i], side * r.x, up * r.y, up * r.y, 2.0, sk[i]])
		sweep(rings, col, sides, close_a, close_b, skf)

	## An ellipsoid round `at` along `axis`, bound to one bone.
	func blob(at: Vector3, r: Vector3, axis: Vector3, bone: int, col: Callable, rings: int, sides: int) -> void:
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
		tube(pts, rad, sk, col, sides)

	## Catmull-Rom through `keys` (floats or Vector3s) at f (0..1).
	static func spline(keys: Array, f: float) -> Variant:
		var n := keys.size() - 1
		var x := clampf(f, 0.0, 1.0) * n
		var i := mini(int(x), n - 1)
		var t := x - i
		var p0: Variant = keys[maxi(i - 1, 0)]
		var p1: Variant = keys[i]
		var p2: Variant = keys[i + 1]
		var p3: Variant = keys[mini(i + 2, n)]
		var t2 := t * t
		var t3 := t2 * t
		return 0.5 * ((2.0 * p1) + (-p0 + p2) * t + (2.0 * p0 - 5.0 * p1 + 4.0 * p2 - p3) * t2 + (-p0 + 3.0 * p1 - 3.0 * p2 + p3) * t3)

	static func skin(fold := 0.0, pink := 0.0, hair := 0.0) -> Color:
		return Color(0.0, fold, pink, hair)

	## `keys` (floats or Vector3s) moved `k` times as far from `o` (themselves at 1).
	static func about(keys: Array, o: Variant, k: float) -> Array:
		if k == 1.0:
			return keys
		return keys.map(func(q): return o + (q - o) * k)

	# The body: chest to rump - the dome over the shoulders, the back sloping to
	# a rounded rump, the belly hanging low between the legs.
	const TZ := [-0.82, -0.72, -0.6, -0.45, -0.25, 0.0, 0.25, 0.5, 0.68, 0.8, 0.9, 0.98, 1.05, 1.1]
	const TTOP := [1.36, 1.48, 1.55, 1.58, 1.56, 1.5, 1.46, 1.44, 1.42, 1.39, 1.34, 1.27, 1.18, 1.09]
	const TBOT := [1.06, 0.96, 0.86, 0.79, 0.73, 0.69, 0.7, 0.74, 0.78, 0.8, 0.84, 0.9, 0.96, 1.02]
	const TW := [0.16, 0.3, 0.38, 0.43, 0.46, 0.47, 0.46, 0.44, 0.41, 0.38, 0.33, 0.26, 0.17, 0.06]

	## The body's top surface at (x, z) (unit space) - where things grow from it.
	static func torso_top(x: float, z: float) -> float:
		var f := inverse_lerp(-0.82, 1.1, z)
		var top: float = spline(TTOP, f)
		var bot: float = spline(TBOT, f)
		var w: float = spline(TW, f)
		var cy := (top + bot) * 0.5
		var h := (top - bot) * 0.5
		var c := clampf(absf(x) / w, 0.0, 1.0)
		return cy + h * pow(maxf(1.0 - pow(c, 2.25), 0.0), 1.0 / 2.25)

	## The body's section at f (0 the chest .. 1 the rump) as its properties shape it: [z, centre height, half
	## height, half width].
	func _tf(f: float) -> Array:
		var z: float = spline(TZ, f) * pf("body_length")
		var top: float = spline(TTOP, f)
		var bot: float = spline(TBOT, f)
		var w: float = spline(TW, f) * pf("body_width")
		var cw := pf("chest_width")
		var rw := pf("rump_width")
		if cw != 1.0 or rw != 1.0:
			w *= lerpf(cw, rw, f)
		var fb := pf("flank_bulge", 0.0)
		if fb != 0.0:
			w *= 1.0 + fb * sin(PI * f)
		top += pf("shoulder_height", 0.0) * (1.0 - f) + pf("rump_height", 0.0) * f - pf("back_sag", 0.0) * sin(PI * f)
		bot -= pf("belly_hang", 0.0) * sin(PI * f)
		return [z, (top + bot) * 0.5, (top - bot) * 0.5 * pf("body_depth"), w]

	## The body's top at (x, z) as its properties shape it (torso_top: the game's).
	func _top(x: float, z: float) -> float:
		var L := pf("body_length")
		var t := _tf(inverse_lerp(-0.82 * L, 1.1 * L, z))
		var e := 2.25 * pf("body_square")
		var c := clampf(absf(x) / float(t[3]), 0.0, 1.0)
		return float(t[1]) + float(t[2]) * pow(maxf(1.0 - pow(c, e), 0.0), 1.0 / e)

	func _torso() -> void:
		_part("body", "", Vector3.ZERO, Vector3.ZERO, Vector3.ZERO)
		var rings := []
		var n := pn("body_rings", 20)
		var sq := 2.25 * pf("body_square")
		for i in n + 1:
			var f := float(i) / n
			var t := _tf(f)
			var z: float = t[0]
			var cy: float = t[1]
			var h: float = t[2]
			var w: float = t[3]
			# (the frame: across, up - along +z, right-handed)
			rings.append([Vector3(0, cy, z), Vector3(w, 0, 0), Vector3(0, h, 0), Vector3(0, h * 1.02, 0), sq,
				Vector3(PELVIS, CHEST, smoothstep(0.35, -0.35, z))])
		var bf := 0.35 * pf("belly_folds")
		var hh := 0.6 * pf("hump_hair")
		var col := func(_i: int, dir: Vector3, q: Vector3, _f: float) -> Color:
			var belly := smoothstep(-0.3, -0.8, dir.y)   # (folds where the belly hangs, round the legs' tops)
			var hump := smoothstep(0.4, 0.9, dir.y) * smoothstep(0.2, -0.5, q.z)
			return skin(0.15 + belly * bf, 0.0, 0.25 + hump * hh)
		sweep(rings, col, pn("body_sides", 22))

	func _head() -> void:
		_part("head", "body", Vector3(0, 1.25, -0.6), Vector3(0, 0.35, -1), Vector3.UP)
		# The neck: short and thick, folded.
		var nf := pf("neck_folds")
		var neck := func(_i: int, dir: Vector3, _q: Vector3, _f: float) -> Color:
			return skin((0.7 + smoothstep(0.0, -0.6, dir.y) * 0.3) * nf, 0.0, smoothstep(0.3, 0.9, dir.y) * 0.5)
		var nk := pf("neck_thickness")
		tube([Vector3(0, 1.22, -0.55), Vector3(0, 1.3, -0.66), Vector3(0, 1.37, -0.77), Vector3(0, 1.43, -0.87)],
			[Vector2(0.36, 0.36) * nk, Vector2(0.33, 0.34) * nk, Vector2(0.29, 0.31) * nk, Vector2(0.25, 0.27) * nk],
			[Vector3(CHEST, NECK, 0.3), Vector3(CHEST, NECK, 0.8), Vector3(NECK, HEAD, 0.3), Vector3(NECK, HEAD, 0.8)], neck, 20, false, false)
		# The skull: domed high, the brow over the trunk's root, heavy cheeks.
		var hs := pf("skull_size")
		var hz := about([-0.74, -0.82, -0.92, -1.02, -1.1, -1.16, -1.21], -0.74, pf("head_length"))
		var hcy := [1.45, 1.48, 1.49, 1.47, 1.42, 1.36, 1.31]
		var htop := [0.22, 0.27, 0.285, 0.26, 0.21, 0.155, 0.11]
		var hbot := [0.24, 0.29, 0.31, 0.3, 0.26, 0.19, 0.13]
		var hw := [0.23, 0.28, 0.295, 0.28, 0.24, 0.185, 0.13]
		var kt := hs * pf("skull_dome")
		var kb := hs * pf("jaw_depth")
		var kw := hs * pf("skull_width")
		var rings := []
		var n := pn("head_rings", 9)
		for i in n + 1:
			var f := float(i) / n
			# (along -z: across -x, right-handed)
			rings.append([Vector3(0, float(spline(hcy, f)), float(spline(hz, f))), Vector3(-float(spline(hw, f)) * kw, 0, 0), Vector3(0, float(spline(htop, f)) * kt, 0),
				Vector3(0, float(spline(hbot, f)) * kb, 0), 2.2 * pf("head_square"), Vector3(HEAD, HEAD, 0)])
		var tf := 0.5 * pf("temple_folds")
		var crown := 0.8 * pf("crown_hair")
		var col := func(_i: int, dir: Vector3, q: Vector3, _f: float) -> Color:
			var temple := smoothstep(0.75, 0.95, absf(dir.x)) * smoothstep(-1.12, -0.98, q.z)
			return skin(0.35 + temple * tf, 0.0, smoothstep(0.5, 0.95, dir.y) * crown)
		sweep(rings, col, pn("head_sides", 22))
		# The lower lip, pink and moist, on the jaw.
		var lp := 0.4 * pf("lip_pink")
		var lip := func(_i: int, dir: Vector3, _q: Vector3, _f: float) -> Color:
			return skin(0.5, smoothstep(0.2, -0.4, dir.y) * lp + 0.25)
		blob(Vector3(0, 1.15, -1.1), Vector3(0.1 * pf("lip_width"), 0.065, 0.09) * pf("lip_size"), Vector3.BACK, JAW, lip, 5, 10)
		# Small eyes, deep in wrinkled lids, looking out and forward.
		var es := pf("eye_size")
		var ls := pf("lid_size")
		var lw := pf("lid_width")
		var lh := pf("lid_height")
		var lf := pf("lid_folds")
		var ang := pf("eye_angle")
		var tilt := pf("eye_tilt", 0.0)
		var deep := 0.03 * pf("eye_depth")
		var fwd := pf("eye_forward", 0.0)
		for s in [-1.0, 1.0]:
			var axis := Vector3(s * ang, 0.05 + tilt, -0.55).normalized()
			var at := Vector3(s * 0.212 * pf("eye_spacing"), 1.46 + pf("eye_height", 0.0), -1.07 - fwd)
			_part("eyes#" + ("L" if s < 0.0 else "R"), "head", at, axis, Vector3.UP)
			var lid := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
				return skin(lf)
			blob(at, Vector3(0.056 * lw, 0.046 * lh, 0.034 * lw) * ls, axis, HEAD, lid, pn("lid_rings", 6), pn("lid_sides", 14))
			var eye := func(i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
				return Color(0.8, float(i) / 4.0, 0, 0)
			blob(at + axis * deep, Vector3(0.024, 0.02, 0.024) * es, axis, HEAD, eye, pn("eye_rings", 4), pn("eye_sides", 8))
			eyes += 1

	## The trunk: from the brow to the ground, tapering, ringed, a finger at its tip.
	func _trunk() -> void:
		_part("trunk", "head", Vector3(0, 1.36, -1.15), Vector3.DOWN, Vector3.FORWARD)
		var chain: Array = [Vector3(0, 1.46, -1.08)]   # (rooted inside the brow)
		for b in range(TRUNK0, TRUNK5 + 1):
			chain.append(BONES[b][2])
		chain.append(Vector3(0, 0.17, -1.26))
		var end0: Vector3 = spline(chain, 1.0)
		chain = about(chain, chain[0], pf("trunk_length"))
		var reach := pf("trunk_reach", 0.0)
		var sway := pf("trunk_sway", 0.0)
		var curl := pf("trunk_curl", 0.0)
		var r0 := 0.16 * pf("trunk_root")
		var r1 := 0.05 * pf("trunk_tip")
		var th := pf("trunk_thickness")
		var fl := 0.88 * pf("trunk_flatten")
		var pts := []
		var rad := []
		var sk := []
		var n := pn("trunk_rings", 20)
		for i in n + 1:
			var f := float(i) / n
			var p: Vector3 = spline(chain, f)
			if reach != 0.0 or sway != 0.0 or curl != 0.0:
				p += Vector3(sway * f * f, curl * pow(f, 4.0) * 0.5, -reach * f - curl * f * f * f)
			pts.append(p)
			var r := (lerpf(r0, r1, pow(f, 0.8)) + 0.012 * smoothstep(0.85, 1.0, f)) * th * lerpf(0.45, 1.0, smoothstep(0.0, 0.13, f))
			rad.append(Vector2(r, r * fl))
			var x := f * (chain.size() - 1) - 1.0   # (along the bones: 0 at trunk0 .. 6 the tip)
			var b0 := clampi(int(floor(x)), 0, 5)
			var k := clampf(x - b0, 0.0, 1.0)
			if x < 0.0:
				sk.append(Vector3(HEAD, TRUNK0, smoothstep(-1.0, 0.0, x)))
			else:
				sk.append(Vector3(TRUNK0 + b0, TRUNK0 + mini(b0 + 1, 5), smoothstep(0.3, 1.0, k) if b0 < 5 else 0.0))
			trunk_rings += 1
		var tf := pf("trunk_folds")
		var tp := pf("tip_pink")
		var th2 := 0.3 * pf("trunk_hair")
		var col := func(_i: int, dir: Vector3, _q: Vector3, f: float) -> Color:
			return skin((0.9 - f * 0.2) * tf, smoothstep(0.9, 1.0, f) * 0.8 * tp, smoothstep(0.2, 0.8, dir.z) * th2 * (1.0 - f))
		tube(pts, rad, sk, col, pn("trunk_sides", 20))
		var tip := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return skin(0.6, 0.7 * tp)
		var fs := pf("finger_size")
		blob(Vector3(0, 0.15, -1.3) + ((pts[n] as Vector3) - end0), Vector3(0.03, 0.05 * pf("finger_length"), 0.03) * fs, Vector3(0, -0.6, -0.8), TRUNK5, tip, 4, 8)

	## Curved tusks: out, down and forward, then up and in; ivory, sheathed at the root.
	func _tusks() -> void:
		var kind := pn("tusk_type", 0)
		var root := pf("tusk_root", 0.0)
		var spread := pf("tusk_spread")
		var droop := pf("tusk_droop", 0.0)
		var curve := pf("tusk_curve", 0.0)
		var fwd := pf("tusk_forward", 0.0)
		var spiral := pf("tusk_spiral", 0.0)
		var thick := pf("tusk_thickness")
		var taper := 1.3 * pf("tusk_taper")
		var age := pf("tusk_age")
		for s in [-1.0, 1.0]:
			var keys := [Vector3(s * 0.12, 1.25, -1.1), Vector3(s * 0.16, 1.1, -1.22), Vector3(s * 0.2, 0.99, -1.35), Vector3(s * 0.23, 0.94, -1.5),
				Vector3(s * 0.215, 0.98, -1.64), Vector3(s * 0.15, 1.07, -1.74), Vector3(s * 0.08, 1.17, -1.78)]
			if kind == 1:   # (straight: out, down and forward)
				var to := Vector3(s * 0.26, 0.9, -1.75)
				keys = [0.0, 0.2, 0.4, 0.6, 0.8, 1.0].map(func(t): return (keys[0] as Vector3).lerp(to, t))
			elif kind == 2:   # (curled: on round and up past the trunk)
				keys.append_array([Vector3(s * 0.06, 1.3, -1.72), Vector3(s * 0.09, 1.38, -1.6)])
			elif kind == 3:   # (short: stubs to the lowest point)
				keys = keys.slice(0, 4)
			_part("tusks#" + ("L" if s < 0.0 else "R"), "head", Vector3(s * (0.135 + root), 1.2, -1.14), Vector3(s * 0.3, -0.6, -0.7), Vector3.UP)
			if root != 0.0:
				keys = keys.map(func(q): return q + Vector3(s * root, 0, 0))
			if spread != 1.0:
				keys = keys.map(func(q): return Vector3(keys[0].x + (q.x - keys[0].x) * spread, q.y, q.z))
			keys = about(keys, keys[0], pf("tusk_length"))
			var pts := []
			var rad := []
			var sk := []
			var n := pn("tusk_rings", 12)
			for i in n + 1:
				var f := float(i) / n
				var p: Vector3 = spline(keys, f)
				if droop != 0.0 or curve != 0.0 or fwd != 0.0 or spiral != 0.0:
					p += Vector3(s * spiral * f * cos(f * TAU * 1.5), -droop * sin(PI * f) + curve * f * f + spiral * f * sin(f * TAU * 1.5), -fwd * f)
				pts.append(p)
				var r := lerpf(0.058 * thick, 0.004, pow(f, taper))
				rad.append(Vector2(r, r))
				sk.append(Vector3(HEAD, HEAD, 0))
			var ivory := func(_i: int, _d: Vector3, _q: Vector3, f: float) -> Color:
				return Color(0.6, pow(f, age), 0, 0)
			tube(pts, rad, sk, ivory, pn("tusk_sides", 10))
			var sheath := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
				return skin(0.9)
			blob(Vector3(s * (0.135 + root), 1.2, -1.14), Vector3(0.088, 0.082 * pf("sheath_length"), 0.1) * pf("sheath_size"), Vector3(s * 0.3, -0.6, -0.7), HEAD, sheath, 8, 16)
			tusks += 1

	## Big fan ears lying back along the neck: thin, veined, light through them.
	func _ears() -> void:
		var sz := pf("ear_size")
		var ey := about([1.72, 1.66, 1.56, 1.44, 1.32, 1.2, 1.1, 1.02, 0.98], 1.72, pf("ear_height") * sz)
		var ew := [0.05, 0.25, 0.39, 0.45, 0.46, 0.41, 0.31, 0.17, 0.04]
		var kw := pf("ear_width") * sz
		var top := pf("ear_top")
		var lobe := pf("ear_lobe")
		for i in ew.size():
			ew[i] = float(ew[i]) * kw
			if top != 1.0 or lobe != 1.0:
				ew[i] = float(ew[i]) * lerpf(top, lobe, float(i) / (ew.size() - 1))
		var flare := 0.62 * pf("ear_flare")
		var drop := pf("ear_drop", 0.0)
		var set_back := pf("ear_set_back", 0.0)
		var thick := 0.02 * pf("ear_thickness")
		var ragged := 0.012 * pf("ear_ragged")
		var cup := 0.25 * pf("ear_cup")
		var pink := 0.6 * pf("ear_pink")
		var veins := 0.4 * pf("ear_veins")
		for s in [-1.0, 1.0]:
			var e1 := EAR_L if s < 0 else EAR_R
			var e2 := EAR_L2 if s < 0 else EAR_R2
			var back := Vector3(s * flare, 0, 1).normalized()
			_part("ears#" + ("L" if s < 0.0 else "R"), "head", Vector3(s * 0.215, 1.66 + drop, -0.88 + set_back), Vector3(s * 0.3, -1, 0.3), back)
			var out := Vector3(s, 0, -0.62).normalized()
			var rings := []
			var n := pn("ear_rings", 10)
			for i in n + 1:
				var f := float(i) / n
				var y: float = spline(ey, f)
				var w: float = maxf(float(spline(ew, f)), 0.01)
				var root := Vector3(s * (0.215 + (1.66 - y) * 0.05), y + drop, -0.88 + maxf(1.3 - y, 0.0) * 0.25 + set_back)
				# (down the ear: across = back, the other way = out; right-handed with -y)
				var ex := back * (w * 0.5)
				var eyv: Vector3 = out * thick * s * -1.0
				rings.append([root + back * (w * 0.5), ex, eyv, eyv, 2.0, Vector3(e1, e1, 0)])
			var skf := func(_i: int, q: Vector3) -> Vector3:
				var d := (q - Vector3(s * 0.22, q.y, -0.88)).dot(back)
				if d < 0.1:
					return Vector3(HEAD, e1, smoothstep(0.0, 0.1, d))
				return Vector3(e1, e2, smoothstep(0.1, 0.42, d))
			var warp := func(i: int, q: Vector3, _a: float) -> Vector3:
				var d := (q - Vector3(s * 0.22, q.y, -0.88)).dot(back)
				return q + back * (sin(i * 1.9 + d * 7.0) * ragged * d) + out * (d * d * cup)   # (a ragged edge, the ear cupped)
			var col := func(_i: int, dir: Vector3, _q: Vector3, _f: float) -> Color:
				var inner := smoothstep(0.2, -0.5, dir.dot(out))
				return skin(0.55, pink + inner * veins)
			sweep(rings, col, pn("ear_sides", 12), true, true, skf, warp)
			ears += 1

	## Pillar legs: the arm and forearm, the thigh and shin, round feet with nails.
	func _legs() -> void:
		var stw := pf("stance_width")
		var sp := pf("leg_spacing", 0.0)
		var lt := pf("leg_thickness")
		var ks := [pf("thigh_size"), pf("knee_size"), pf("ankle_size"), pf("foot_size")]
		var lf := 0.6 * pf("leg_folds")
		var lh := 0.1 * pf("leg_hair")
		var ns := pf("nail_size")
		var nsp := 0.95 * pf("nail_spread")
		var lean := pf("leg_lean", 0.0)
		var rake := pf("leg_rake", 0.0)
		var sole := pf("sole_size")
		var nw := pf("nail_width")
		var nh := pf("nail_height")
		var reach := 0.9 * pf("nail_reach")
		var lift := pf("nail_lift", 0.0)
		var turn := pf("nail_turn", 0.0)
		var ntilt := pf("nail_tilt", 0.0)
		var stagger := pf("nail_stagger", 0.0)
		for s in [-1.0, 1.0]:
			for front in [true, false]:
				var up: int = (FL_UP if s < 0 else FR_UP) if front else (HL_UP if s < 0 else HR_UP)
				var low := up + 1
				var foot := up + 2
				var par := CHEST if front else PELVIS
				var j0: Vector3 = BONES[up][2]
				var j1: Vector3 = BONES[low][2]
				var j2: Vector3 = BONES[foot][2]
				var fz := j2.z - 0.005
				var pts := [Vector3(s * 0.2, 1.34, j0.z), j0 + Vector3(-s * 0.02, 0.06, 0), j0.lerp(j1, 0.5), j1, j1.lerp(j2, 0.45), j1.lerp(j2, 0.85), j2,
					Vector3(j2.x, 0.1, fz), Vector3(j2.x, 0.035, fz), Vector3(j2.x, 0.0, fz)]
				var dz := -sp if front else sp
				var fx := j2.x
				if stw != 1.0 or sp != 0.0:
					pts = pts.map(func(q): return Vector3(q.x * stw, q.y, q.z + dz))
					fx *= stw
					fz += dz
				if lean != 0.0 or rake != 0.0:
					pts = pts.map(func(q): return q + Vector3(s * lean, 0, rake) * (1.34 - q.y))
					fx += s * lean * 1.34
					fz += rake * 1.34
				_part("legs#%s%s" % ["F" if front else "H", "L" if s < 0.0 else "R"], "body", pts[0], Vector3.DOWN, Vector3.FORWARD)
				var k := (1.0 if front else 1.06) * pf("fore_thickness" if front else "hind_thickness") * lt
				var rad := [Vector2(0.15, 0.24) * k, Vector2(0.19, 0.235) * k, Vector2(0.18, 0.19) * k, Vector2(0.155, 0.16) * k, Vector2(0.138, 0.14) * k,
					Vector2(0.13, 0.132) * k, Vector2(0.136, 0.14) * k, Vector2(0.155, 0.165) * k, Vector2(0.168, 0.18) * k, Vector2(0.163, 0.175) * k]
				if not front:
					for i in rad.size():
						rad[i] = Vector2(rad[i].x * 0.94, rad[i].y * (1.0 if i < 6 else 1.06))
				for i in rad.size():
					var g: float = ks[0 if i < 3 else (1 if i == 3 else (2 if i < 7 else 3))]
					if g != 1.0:
						rad[i] = (rad[i] as Vector2) * g
				if sole != 1.0:
					rad[9] = (rad[9] as Vector2) * sole
				var sk := [Vector3(par, up, 0.6), Vector3(up, up, 0), Vector3(up, up, 0), Vector3(up, low, 0.5), Vector3(low, low, 0), Vector3(low, low, 0),
					Vector3(low, foot, 0.5), Vector3(foot, foot, 0), Vector3(foot, foot, 0), Vector3(foot, foot, 0)]
				var col := func(i: int, _d: Vector3, q: Vector3, _f: float) -> Color:
					var joint := 1.0 - smoothstep(0.0, 0.14, minf(absf(q.y - j1.y), absf(q.y - j2.y) + 0.03))
					return skin(0.4 + joint * lf if i < 8 else 0.9, 0.0, lh)
				tube(pts, rad, sk, col, pn("leg_sides", 22), false, true)
				legs += 1
				# Toenails round the front of the foot.
				var count := pn("nails_fore", 4) if front else pn("nails_hind", 3)
				var fr: float = (rad[8] as Vector2).x
				var leg_id := "%s%s" % ["F" if front else "H", "L" if s < 0.0 else "R"]
				var nk := ns * pf("nail_fore_size" if front else "nail_hind_size")
				for nn in count:
					var a := lerpf(-nsp, nsp, float(nn) / (count - 1)) if count > 1 else 0.0
					a += turn
					var dir := Vector3(sin(a), ntilt, -cos(a))
					if ntilt != 0.0:
						dir = dir.normalized()
					var out := reach + (stagger * (1.0 if nn % 2 == 0 else -1.0) if stagger != 0.0 else 0.0)
					var at := Vector3(fx, 0.04 + lift, fz) + Vector3(sin(a), 0, -cos(a)) * (fr * out)
					_part("nails#%s%d" % [leg_id, nn + 1], "legs#" + leg_id, at, dir, Vector3.UP)
					var nail := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
						return Color(0.4, 0, 0, 0)
					blob(at, Vector3(0.042 * nw, 0.036 * nh, 0.042 * nw) * nk, dir, foot, nail, pn("nail_rings", 6), pn("nail_sides", 10))
					nails += 1

	## A short tail on the rump with a tuft of coarse dark hair.
	func _tail() -> void:
		_part("tail", "body", Vector3(0, 1.22 + pf("tail_height", 0.0), 1.0), Vector3.BACK, Vector3.UP)
		var pts := [Vector3(0, 1.22, 1.0), Vector3(0, 1.1, 1.06), Vector3(0, 0.97, 1.09), Vector3(0, 0.84, 1.1), Vector3(0, 0.72, 1.105)]
		var end0: Vector3 = pts[4]
		var rad := [Vector2(0.05, 0.05), Vector2(0.04, 0.04), Vector2(0.032, 0.032), Vector2(0.026, 0.026), Vector2(0.02, 0.02)]
		var hy := pf("tail_height", 0.0)
		var curve := pf("tail_curve", 0.0)
		var swing := pf("tail_swing", 0.0)
		pts = about(pts, pts[0], pf("tail_length"))
		if hy != 0.0 or curve != 0.0 or swing != 0.0:
			for i in pts.size():
				var f := i / 4.0
				pts[i] = (pts[i] as Vector3) + Vector3(swing * f * f, hy, curve * f * f)
		var kink := pf("tail_kink", 0.0)
		if kink != 0.0:
			pts[2] = (pts[2] as Vector3) + Vector3(0, 0, kink)
		var th := pf("tail_thickness")
		var tp := pf("tail_taper")
		var kr := [pf("tail_root"), 1.0, pf("tail_mid"), 1.0, pf("tail_tip")]
		var fl := pf("tail_flatten")
		for i in rad.size():
			rad[i] = (rad[i] as Vector2) * th
			if tp != 1.0:
				rad[i] = (rad[i] as Vector2) * lerpf(1.0, tp, i / 4.0)
			if float(kr[i]) != 1.0:
				rad[i] = (rad[i] as Vector2) * float(kr[i])
			if fl != 1.0:
				rad[i] = Vector2(rad[i].x, rad[i].y * fl)
		var sk := [Vector3(PELVIS, TAIL0, 0.6), Vector3(TAIL0, TAIL0, 0), Vector3(TAIL0, TAIL1, 0.6), Vector3(TAIL1, TAIL1, 0), Vector3(TAIL1, TAIL1, 0)]
		var tf := 0.6 * pf("tail_folds")
		var thr := pf("tail_hair")
		var tpk := pf("tail_pink", 0.0)
		var col := func(_i: int, _d: Vector3, _q: Vector3, f: float) -> Color:
			return skin(tf, tpk, f * thr)
		tube(pts, rad, sk, col, pn("tail_sides", 8))
		var off: Vector3 = (pts[4] as Vector3) - end0
		off += Vector3(0, -pf("tuft_drop", 0.0), 0)
		_part("tuft", "tail", (pts[4] as Vector3), Vector3.DOWN, Vector3.BACK)
		var thair := pf("tuft_hair")
		var tfold := pf("tuft_folds", 0.0)
		var hair := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return skin(tfold, 0.0, thair)
		var curl := 0.5 * pf("tuft_curl")
		var rag := 0.02 * pf("tuft_ragged")
		var twist := pf("tuft_twist", 0.0)
		var sway := pf("tuft_sway", 0.0)
		var tmid := pf("tuft_mid")
		var ttip := pf("tuft_taper")
		var n := pn("tuft_strands", 7)
		var ring := 0.016 * pf("tuft_ring")
		var spread := 0.035 * pf("tuft_spread")
		var tl := pf("tuft_length")
		var tt := pf("tuft_thickness")
		for i in n:
			var a := TAU * i / float(n)
			var o := Vector3(cos(a), 0, sin(a)) * ring
			var b := Vector3(0, 0.74, 1.105) + off + o
			var ea := a + twist
			var e := b + Vector3(cos(ea) * spread + sway, (-0.17 - (i % 3) * rag) * tl, sin(ea) * spread)
			tube([b, b.lerp(e, 0.5) + o * curl, e], [Vector2(0.012, 0.012) * tt, Vector2(0.009, 0.009) * tt * tmid, Vector2(0.002, 0.002) * tt * ttip],
				[Vector3(TAIL1, TAIL1, 0), Vector3(TAIL1, TAIL1, 0), Vector3(TAIL1, TAIL1, 0)], hair, pn("strand_sides", 4))
			tuft += 1

	## The fungus on its back: the stalk from the spine, its ring, the broad
	## warted cap with a rolled rim and gills; small mushrooms on the shoulders.
	func _fungus() -> void:
		var stint := 0.2 * pf("stalk_tint")
		var stalk := func(i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return Color(minf(stint * clampf(float(i) / 1.5, 0.0, 1.0), 0.25), 0.0, 0.0, 0.0)
		var sz := 0.08 + pf("stalk_z", 0.0)
		var sy := _top(0.0, sz)
		_part("fungus", "body", Vector3(0, sy, sz), Vector3.UP, Vector3.FORWARD)
		var sh := pf("stalk_height")
		var shift := pf("cap_shift", 0.0)
		# (a height on the stalk as its properties have it, and the stalk's middle there)
		var ys := func(y: float) -> float:
			return y if sh == 1.0 else sy + (y - sy) * sh
		var reach: float = maxf(float(ys.call(1.8)) - sy, 0.01)
		var at := func(y: float) -> Vector3:
			return Vector3(0.0 if shift == 0.0 else shift * clampf((y - sy) / reach, 0.0, 1.0), y, sz)
		var st := pf("stalk_thickness")
		var sf := pf("stalk_flare")
		var ss := pn("stalk_sides", 16)
		var sm := pf("stalk_mid")
		var stp := pf("stalk_top")
		tube([at.call(sy - 0.06 * pf("stalk_sink")), at.call(sy + 0.02), at.call(ys.call(sy + 0.12)), at.call(ys.call(1.62)), at.call(ys.call(1.72)), at.call(ys.call(1.8))],
			[Vector2(0.24, 0.26) * st * sf, Vector2(0.19, 0.2) * st * sf, Vector2(0.155, 0.16) * st * sm, Vector2(0.135, 0.135) * st * sm, Vector2(0.13, 0.13) * st * sm, Vector2(0.15, 0.15) * st * stp],
			[Vector3(PELVIS, CHEST, 0.33), Vector3(PELVIS, CAP, 0.5), Vector3(CAP, CAP, 0), Vector3(CAP, CAP, 0), Vector3(CAP, CAP_TOP, 0.5), Vector3(CAP, CAP_TOP, 0.9)],
			stalk, ss, false, false)
		var rshade := 0.1 * pf("ring_shade")
		var skirt := func(_i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return Color(0.2, rshade, 0.0, 0.0)
		var rs := pf("ring_size")
		var rh := pf("ring_height", 0.0)
		var rl := pf("ring_length")
		var ry := [1.7, 1.68, 1.63] if rl == 1.0 else [1.7, 1.7 - 0.02 * rl, 1.7 - 0.07 * rl]
		tube([at.call(ys.call(ry[0] + rh)), at.call(ys.call(ry[1] + rh)), at.call(ys.call(ry[2] + rh))], [Vector2(0.133, 0.133) * rs, Vector2(0.165, 0.165) * rs, Vector2(0.175, 0.175) * rs * pf("ring_flare")],
			[Vector3(CAP, CAP, 0), Vector3(CAP, CAP, 0), Vector3(CAP, CAP, 0)], skirt, ss, false, false)
		# The cap (a part of its own): from its crown over the rim and in under it to the stalk.
		_part("cap", "fungus", at.call(ys.call(1.8)), Vector3.UP, Vector3.FORWARD)
		var prof := [Vector2(0.06, 2.098), Vector2(0.17, 2.085), Vector2(0.33, 2.04), Vector2(0.47, 1.96), Vector2(0.57, 1.87), Vector2(0.63, 1.79),
			Vector2(0.65, 1.745), Vector2(0.63, 1.715), Vector2(0.56, 1.715), Vector2(0.42, 1.74), Vector2(0.27, 1.77), Vector2(0.14, 1.79)]
		var cs := pf("cap_size")
		var ch := pf("cap_height")
		var gd := pf("gill_depth", 0.0)
		var roll := pf("rim_roll", 0.0)
		var crown := pf("cap_crown", 0.0)
		var rimw := pf("cap_rim_width")
		var shoulder := pf("cap_shoulder")
		var clift := pf("cap_lift", 0.0)
		var cx: float = (at.call(ys.call(1.8)) as Vector3).x
		var rings := []
		for i in prof.size():
			var p: Vector2 = prof[i]
			if cs != 1.0 or ch != 1.0 or gd != 0.0 or roll != 0.0 or crown != 0.0 or rimw != 1.0 or shoulder != 1.0 or clift != 0.0:
				var kx := rimw if i == 6 else (shoulder if i == 3 or i == 4 else 1.0)
				p = Vector2(p.x * cs * kx, 1.745 + (p.y - 1.745) * ch + (gd if i >= 9 else 0.0) - (roll if i == 7 or i == 8 else 0.0) + (crown if i <= 1 else 0.0) + clift)
			var y: float = ys.call(p.y)
			# (round the stalk: ex x, ey z - (x, z, the way on) right-handed down the outside)
			rings.append([Vector3(cx, y, sz), Vector3(p.x, 0, 0), Vector3(0, 0, p.x), Vector3(0, 0, p.x), 2.0, Vector3(CAP_TOP, CAP_TOP, 0)])
		var cw := pf("cap_wave")
		var tilt := 0.03 * pf("cap_tilt")
		var ripple := 0.012 * (pf("cap_ripple") - 1.0)   # (fine ripples on top of its own)
		var lobes := float(pn("cap_lobes", 3))
		var warp := func(i: int, q: Vector3, a: float) -> Vector3:
			var r := Vector2(q.x - cx, q.z - sz)
			var k := r.length() / (0.65 * cs)
			var wav := 1.0 + (0.045 * sin(lobes * a + 1.0) + 0.025 * sin(7.0 * a + 2.0) + 0.012 * sin(13.0 * a) + ripple * sin(11.0 * a)) * k * k * cw
			return Vector3(cx + r.x * wav, q.y + tilt * cos(a + 0.4) * k - (0.02 * cw * sin(5.0 * a) * k * k if i >= 5 else 0.0), sz + r.y * wav)
		var cshade := pf("cap_shade")
		var gshade := 0.5 * pf("gill_shade")
		var cap := func(i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return Color(0.2, cshade if i <= 6 else gshade, 0.0, 0.0)
		cap_sides = pn("cap_sides", 26)
		sweep(rings, cap, cap_sides, true, false, Callable(), warp)
		# Small mushrooms sprouting from the shoulders and the back (each a part of its own).
		var spots := [Vector2(-0.24, -0.48), Vector2(0.27, -0.36), Vector2(-0.18, 0.52), Vector2(0.3, 0.3)]
		var gs := pf("sprout_size")
		var gh := pf("sprout_height")
		var gl := 0.25 * pf("sprout_lean")
		var spread := pf("sprout_spread")
		var gz := pf("sprout_shift", 0.0)
		var sink := 0.01 * pf("sprout_sink")
		var gst := pf("sprout_stalk")
		var dome := 0.045 * pf("sprout_dome")
		var flare := 0.6 * pf("sprout_flare")
		var rim := -0.012 * pf("sprout_rim")
		var gill := 0.02 * pf("sprout_gills")
		var bloom := pf("sprout_bloom")
		var sstalk := func(i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
			return Color(minf(0.2 * clampf(float(i) / 1.5, 0.0, 1.0) * bloom, 0.25), 0.0, 0.0, 0.0)
		for gi in mini(pn("sprouts", 4), spots.size()):
			var g: Vector2 = spots[gi]
			if spread != 1.0 or gz != 0.0:
				g = Vector2(g.x * spread, g.y * spread + gz)
			var gy := _top(g.x, g.y) - sink
			var bone := CHEST if g.y < 0.0 else PELVIS
			var hgt := (0.08 + 0.03 * (gi % 2)) * gh
			var lean := Vector3(g.x * gl, 1.0, 0).normalized()
			var b := Vector3(g.x, gy, g.y)
			var top := b + lean * hgt
			_part("sprouts#%d" % (gi + 1), "body", b, lean, Vector3.FORWARD)
			tube([b, b.lerp(top, 0.5), top], [Vector2(0.028, 0.028) * gst, Vector2(0.02, 0.02) * gst, Vector2(0.018, 0.018) * gst],
				[Vector3(bone, bone, 0), Vector3(bone, bone, 0), Vector3(bone, bone, 0)], sstalk, pn("sprout_stalk_sides", 6), false, false)
			var cr := (0.055 + 0.015 * (gi % 3)) * gs
			var gp := [Vector2(0.0, dome), Vector2(cr * flare, 0.035), Vector2(cr, 0.0), Vector2(cr * 0.8, rim), Vector2(gill, -0.004)]
			var grings := []
			for p: Vector2 in gp:
				grings.append([top + Vector3(0, p.y, 0), Vector3(p.x, 0, 0), Vector3(0, 0, p.x), Vector3(0, 0, p.x), 2.0, Vector3(bone, bone, 0)])
			var gcol := func(i: int, _d: Vector3, _q: Vector3, _f: float) -> Color:
				return Color(minf(0.2 * bloom, 0.25), 1.0 if i <= 2 else 0.5, 0.0, 0.8 if i <= 2 else 0.0)   # (a: a small cap - its warts fine)
			sweep(grings, gcol, pn("sprout_sides", 10), false, false)
			growths += 1


## One mammoth's rig and its motion.
class Rig:
	var sk: Skeleton3D
	var phase := 0.0
	var t := 0.0
	var gait := Vector3(1, 0, 0)   # (walk, amble)
	var moving := 0.0
	var stride := 0.6
	var rng := RandomNumberGenerator.new()
	var act := "stand"             # (standing about: stand, graze, look, fan, rest, dust)
	var act_t := 0.0
	var look := 0.0
	var look_to := 0.0
	var graze := 0.0
	var graze_t := 0.0
	var fan := 0.1
	var ear_ph := 0.0
	var rest_w := 0.0
	var rest_side := 1.0
	var dust := 0.0
	var dust_t := 0.0
	var trumpet := -1.0            # (its call's time, -1 when not calling)
	var alarm_w := 0.0
	var tail_t := 0.0
	var tail_flick := 0.0
	var cap_a := Vector2.ZERO
	var cap_v := Vector2.ZERO
	var jig := 0.0
	var jig_v := 0.0
	var lift_h := 0.0
	var lift_f := 0.0
	var last_lift := 0.0
	var feet := {}                 # (each foot's ankle now, unit space - the tests read them)
	var _owed := 0.0               # (time not yet posed: a giant's slow motion posed at most 60 times a second)
	const POSE_DT := 1.0 / 60.0

	func _init(s: Skeleton3D, seed: int) -> void:
		sk = s
		rng.seed = seed
		act_t = rng.randf_range(1.0, 4.0)
		phase = rng.randf()
		graze_t = rng.randf() * 5.0
		ear_ph = rng.randf() * TAU

	## (it never leaps)
	func leap_speed() -> float:
		return -1.0

	func leap_height() -> float:
		return 0.0

	## Its call when hurt: the trunk up, the ears spread, the head raised.
	func call_out() -> void:
		trumpet = 0.0

	## One frame: `v` its speed (m/s), `size` its scale (m a unit), `idle` standing about, `alarm` upset (fleeing, charging).
	func step(delta: float, v: float, size: float, idle: bool, alarm: bool) -> void:
		_owed += delta
		if _owed < POSE_DT and not feet.is_empty():
			return
		delta = minf(_owed, 0.2)
		_owed = 0.0
		t += delta
		var vu := v / maxf(size, 0.05)
		var k := 1.0 - exp(-delta * 3.0)
		var amb := smoothstep(0.4, 0.55, vu)
		gait = gait.lerp(Vector3(1.0 - amb, amb, 0.0), k)
		moving = lerpf(moving, clampf(vu / 0.08, 0.0, 1.0), 1.0 - exp(-delta * 2.0))
		stride = lerpf(stride, clampf(0.4 + vu * 1.0, 0.45, 1.2), k)
		phase = fmod(phase + delta * vu / stride, 1.0)
		# Standing about: its acts.
		if idle and vu < 0.04:
			act_t -= delta
			if act_t <= 0.0:
				var r := rng.randf()
				act = "graze" if r < 0.45 else ("look" if r < 0.58 else ("fan" if r < 0.73 else ("rest" if r < 0.86 else ("dust" if r < 0.95 else "stand"))))
				act_t = rng.randf_range(7.0, 14.0) if act == "graze" else rng.randf_range(3.5, 7.0)
				look_to = rng.randf_range(-0.7, 0.7)
				rest_side = -1.0 if rng.randf() < 0.5 else 1.0
				if act == "dust":
					dust_t = 0.0
					act_t = 3.2
		elif not idle:
			act = "walk"
		if act == "look" and rng.randf() < delta * 0.5:
			look_to = rng.randf_range(-0.7, 0.7)
		alarm_w = lerpf(alarm_w, 1.0 if alarm else 0.0, k)
		var slow_walk := (1.0 - smoothstep(0.1, 0.2, vu)) * smoothstep(0.02, 0.06, vu)   # (ambling along, feeling the ground)
		graze = lerpf(graze, (1.0 if act == "graze" else slow_walk * 0.6) * (1.0 - alarm_w), 1.0 - exp(-delta * 1.5))
		graze_t += delta
		look = lerpf(look, look_to if act == "look" else 0.0, 1.0 - exp(-delta * 1.5))
		rest_w = lerpf(rest_w, 1.0 if act == "rest" else 0.0, 1.0 - exp(-delta * 1.8))
		dust_t += delta
		dust = lerpf(dust, 1.0 if act == "dust" and dust_t < 2.4 else 0.0, 1.0 - exp(-delta * (2.0 if act == "dust" and dust_t < 2.4 else 6.0)))
		if trumpet >= 0.0:
			trumpet += delta
			if trumpet > 3.0:
				trumpet = -1.0
		# The ears: fanning slowly (more when it's fanning itself), spread when upset.
		var fan_to := 1.0 if act == "fan" else (0.35 if idle else 0.2)
		fan = lerpf(fan, fan_to, 1.0 - exp(-delta * 1.0))
		ear_ph += delta * TAU * (0.55 if act == "fan" else 0.3)
		# The tail: swishing, now and then a flick.
		tail_t -= delta
		if tail_t <= 0.0:
			tail_t = rng.randf_range(2.0, 6.0)
			tail_flick = rng.randf_range(-1.0, 1.0)
		tail_flick = lerpf(tail_flick, 0.0, 1.0 - exp(-delta * 2.5))
		_pose(delta)

	func _q(x: float, y := 0.0, z := 0.0) -> Quaternion:
		return Quaternion.from_euler(Vector3(x, y, z))

	func _rot(b: int, x: float, y := 0.0, z := 0.0) -> void:
		sk.set_bone_pose_rotation(b, _q(x, y, z))

	## A leg's foot at its cycle point `p`: [ankle offset (y lift, z), the foot's pitch, in stance].
	func _foot(p: float, front: bool) -> Array:
		var duty := lerpf(0.68, 0.52, gait.y)
		var half := stride * duty * 0.5 * moving
		if p < duty:
			return [Vector2(0.0, lerpf(-half, half, p / duty)), 0.0, true]
		var q := (p - duty) / (1.0 - duty)
		var lift := sin(PI * q) * lerpf(0.09, 0.13, gait.y) * moving
		var z := lerpf(half, -half, q * q * (3.0 - 2.0 * q))
		var pitch: float
		if front:   # (the wrist folding back: the sole turned to the rear, then flat again to land)
			pitch = -sin(PI * minf(q * 1.5, 1.0)) * 0.9 * moving
		else:
			pitch = (-sin(PI * minf(q * 1.8, 1.0)) * 0.45 + smoothstep(0.6, 0.9, q) * (1.0 - smoothstep(0.9, 1.0, q)) * 0.15) * moving
		return [Vector2(lift, z), pitch, false]

	## Two-bone IK: the leg from bone `up` reaching its ankle to `target` (skeleton
	## space), the knee or elbow bent toward `pole`, the foot turned to `pitch`.
	func _ik(up: int, parent_g: Transform3D, target: Vector3, pole: Vector3, pitch: float) -> void:
		var a_rest: Vector3 = BONES[up][2]
		var b_rest: Vector3 = BONES[up + 1][2]
		var c_rest: Vector3 = BONES[up + 2][2]
		var par_rest: Vector3 = BONES[BONES[up][1]][2]
		var a := parent_g * (a_rest - par_rest)
		var l1 := (b_rest - a_rest).length()
		var l2 := (c_rest - b_rest).length()
		var to := target - a
		var d := clampf(to.length(), absf(l1 - l2) + 0.001, (l1 + l2) * 0.9995)
		var u := to.normalized()
		var w := (pole - u * pole.dot(u)).normalized()
		var ca := clampf((l1 * l1 + d * d - l2 * l2) / (2.0 * l1 * d), -1.0, 1.0)
		var b := a + (u * ca + w * sqrt(1.0 - ca * ca)) * l1
		var c := a + u * d
		var r1 := Quaternion((b_rest - a_rest).normalized(), (b - a).normalized())
		var r2 := Quaternion((c_rest - b_rest).normalized(), (c - b).normalized())
		var pq := parent_g.basis.get_rotation_quaternion()
		sk.set_bone_pose_rotation(up, pq.inverse() * r1)
		sk.set_bone_pose_rotation(up + 1, r1.inverse() * r2)
		sk.set_bone_pose_rotation(up + 2, r2.inverse() * _q(pitch))
		feet[up] = c

	## How high a hip can stand over a foot `dz` before or behind it (unit space; 0 at rest).
	func _reach(up: int, dz: float, lift: float) -> float:
		var a: Vector3 = BONES[up][2]
		var l := (((BONES[up + 1][2] as Vector3) - a).length() + ((BONES[up + 2][2] as Vector3) - (BONES[up + 1][2] as Vector3)).length()) * 0.985
		var rest_h := a.y - ANKLE_Y
		var dzr := dz + ((BONES[up + 2][2] as Vector3).z - a.z)
		return sqrt(maxf(l * l - dzr * dzr, 0.0)) - rest_h + lift

	func _pose(delta: float) -> void:
		var cyc := phase * TAU
		var lat := lerpf(0.25, 0.2, gait.y)   # (each fore foot this far behind its hind in the cycle)
		var offs := [[FL_UP, 1.0 - lat, true], [FR_UP, 0.5 - lat, true], [HL_UP, 0.0, false], [HR_UP, 0.5, false]]
		var fl := {}
		var hmin := 0.05
		var fmin := 0.05
		for l in offs:
			var up: int = l[0]
			var f: Array = _foot(fmod(phase + float(l[1]) + 1.0, 1.0), l[2])
			if up == (HL_UP if rest_side < 0.0 else HR_UP):   # (a hind leg rested: the foot drawn back onto its toe)
				f[0] = (f[0] as Vector2) + Vector2(0.05, 0.12) * rest_w
				f[1] = float(f[1]) - 0.45 * rest_w
			fl[up] = f
			var off: Vector2 = f[0]
			if f[2] or off.x < 0.02:
				var r := _reach(up, off.y, off.x)
				if l[2]:
					fmin = minf(fmin, r)
				else:
					hmin = minf(hmin, r)
		# The body: riding over its stance legs (rising and sinking), swaying side to side.
		var bob_h := minf(hmin, 0.0)
		var bob_f := minf(fmin, 0.0)
		var kk := 1.0 - exp(-delta * 10.0)
		# (eased - but never higher than its stance legs reach: down at once)
		lift_h = minf(lerpf(lift_h, bob_h - rest_w * 0.02 - graze * 0.015, kk), bob_h)
		lift_f = minf(lerpf(lift_f, bob_f - graze * 0.04, kk), bob_f)
		var breathe := sin(t * 1.1) * 0.004
		var roll := sin(cyc + 0.4) * 0.03 * moving + rest_w * rest_side * 0.025
		var shift := sin(cyc + 0.4) * 0.025 * moving + rest_w * rest_side * -0.02
		var yaw := sin(cyc) * 0.025 * moving
		var span := 0.95   # (pelvis to the shoulders)
		var pitch := asin(clampf((lift_f - lift_h) / span, -0.5, 0.5))
		var ppos: Vector3 = (BONES[PELVIS][2] as Vector3) + Vector3(shift, lift_h + breathe * 0.5, 0)
		var prot := _q(pitch, yaw, roll)
		sk.set_bone_pose_position(PELVIS, ppos)
		sk.set_bone_pose_rotation(PELVIS, prot)
		var crot := _q(breathe - pitch * 0.1, -yaw * 1.4, -roll * 0.5)
		sk.set_bone_pose_rotation(CHEST, crot)
		var pg := Transform3D(Basis(prot), ppos)
		var cg := pg * Transform3D(Basis(crot), (BONES[CHEST][2] as Vector3) - (BONES[PELVIS][2] as Vector3))
		# The legs: each foot planted, the knee or elbow bent its way.
		for l in offs:
			var up: int = l[0]
			var f: Array = fl[up]
			var off: Vector2 = f[0]
			var rest: Vector3 = BONES[up + 2][2]
			var target := Vector3(rest.x, ANKLE_Y + off.x, rest.z + off.y)
			_ik(up, cg if l[2] else pg, target, Vector3(0, 0, 1) if l[2] else Vector3(0, 0, -1), f[1])
		# Neck and head: nodding with the fore feet, lowered to graze, raised when upset.
		var tr := 0.0
		if trumpet >= 0.0:
			tr = smoothstep(0.0, 0.4, trumpet) * (1.0 - smoothstep(2.2, 3.0, trumpet))
		var nod := sin(cyc * 2.0 - 0.8) * 0.035 * moving
		var neck_x := nod - graze * 0.24 + alarm_w * 0.1 + tr * 0.22 + dust * 0.08 - pitch * 0.7
		_rot(NECK, neck_x, look * 0.35 + sin(cyc) * 0.03 * moving, -roll * 0.4)
		_rot(HEAD, -graze * 0.08 + tr * 0.12, look * 0.25)
		# Chewing after each mouthful.
		var gc := fmod(graze_t / 5.0, 1.0)
		var chew := graze * (smoothstep(0.72, 0.78, gc) + (1.0 - smoothstep(0.12, 0.2, gc))) * clampf(1.0 - (smoothstep(0.2, 0.25, gc) - smoothstep(0.7, 0.72, gc)), 0.0, 1.0)
		_rot(JAW, maxf(sin(t * 7.0), 0.0) * 0.12 * chew + tr * -0.2)
		# The ears: a slow fan (a wave rolling out to the edge), spread wide when upset.
		var spread := maxf(alarm_w, tr)
		var fanning := fan * (0.5 - 0.5 * cos(ear_ph)) * (1.0 - spread)
		var flap := sin(cyc * 2.0) * 0.05 * moving
		for s in [-1.0, 1.0]:
			var e1 := EAR_L if s < 0 else EAR_R
			var o := 0.06 + fanning * 0.85 + spread * 1.0 + flap
			var o2 := fanning * 0.35 + sin(ear_ph - 1.3) * 0.12 * fan * (1.0 - spread) + spread * 0.2
			_rot(e1, -spread * 0.15, s * o, s * spread * -0.1)
			_rot(e1 + 1, 0.0, s * o2, 0.0)
		# The trunk: swinging with its stride; grazing, feeling over the ground and
		# curling a mouthful up to its mouth; thrown up over its back for dust; raised to call.
		var reach_w := graze * smoothstep(0.0, 0.12, gc) * (1.0 - smoothstep(0.5, 0.6, gc))
		var mouth_w := graze * smoothstep(0.55, 0.65, gc) * (1.0 - smoothstep(0.78, 0.92, gc))
		var sweep_s := sin(graze_t * 1.1) * 0.6
		var reach_x := [0.06, 0.08, 0.12, 0.22, 0.42, 0.7]
		var mouth_x := [-0.12, -0.4, -0.62, -0.7, -0.6, -0.45]
		var dust_x := [0.45, 0.62, 0.72, 0.72, 0.62, 0.5]
		var call_x := [0.4, 0.5, 0.5, 0.4, 0.3, 0.2]
		var up_x := [0.12, 0.15, 0.15, 0.12, 0.1, 0.08]
		for i in 6:
			var x := sin(cyc * 2.0 - 0.6 - i * 0.5) * 0.05 * moving + sin(t * 0.5 - i * 0.4) * 0.03
			x += reach_x[i] * reach_w + mouth_x[i] * mouth_w + dust_x[i] * dust + call_x[i] * tr + up_x[i] * alarm_w * (1.0 - tr)
			x -= neck_x * (0.35 if i == 0 else 0.0)   # (hanging, not swung by the head)
			var z := sin(cyc - 0.5 - i * 0.45) * 0.07 * moving + sin(t * 0.37 - i * 0.5) * 0.04 * (1.0 - moving)
			z += sweep_s * 0.06 * reach_w * (1.0 if i > 2 else 0.4)
			var curl := sin(t * 1.7 + i) * 0.04 * reach_w
			_rot(TRUNK0 + i, x + curl, z * 0.3, z)
		# The tail: swishing at the flies, swinging with the stride; up when upset.
		var sw := sin(t * 1.4) * 0.22 * (1.0 - moving * 0.5) + sin(cyc) * 0.12 * moving + tail_flick * 0.5
		_rot(TAIL0, -alarm_w * 0.9 - pitch * 0.5, 0.0, sw)
		_rot(TAIL1, -alarm_w * 0.3, 0.0, sin(t * 1.4 - 0.8) * 0.18 + tail_flick * 0.4)
		# The cap: on its stalk, lagging the body's sway and bounce - a heavy, soft jiggle.
		var dl := (lift_h - last_lift) / maxf(delta, 1e-4)
		last_lift = lift_h
		var cap_to := Vector2(-pitch * 0.8 - clampf(dl, -1.0, 1.0) * 0.06, -roll * 1.6)
		var dt := minf(delta, 0.05)
		for _n in ceili(delta / maxf(dt, 1e-4)):
			cap_v += ((cap_to - cap_a) * 45.0 - cap_v * 4.0) * dt
			cap_a += cap_v * dt
			jig_v += ((-clampf(dl, -1.0, 1.0) * 0.08 - jig) * 70.0 - jig_v * 5.0) * dt
			jig += jig_v * dt
		cap_a = cap_a.clamp(Vector2(-0.25, -0.25), Vector2(0.25, 0.25))
		jig = clampf(jig, -0.06, 0.06)
		_rot(CAP, cap_a.x * 0.6, 0.0, cap_a.y * 0.6)
		_rot(CAP_TOP, cap_a.x * 0.4 + sin(t * 0.7) * 0.01, 0.0, cap_a.y * 0.4)
		sk.set_bone_pose_scale(CAP_TOP, Vector3(1.0 + jig * 0.5, 1.0 - jig, 1.0 + jig * 0.5))
