class_name UnderwaterLook
extends RefCounted
## The sea's life's look (CosmosUnderwater scatters, schools and steers it): from a
## sea world's seed and palette, its plants - kelp, sea grass, corals (branching,
## domes, fans), sponges, urchins - its boulders, three kinds of fish, a ray, an eel
## and a jellyfish, each a mesh (vertex colours; UV.x how supple or which part, UV.y
## the height up it, UV2.x its height) swaying in underwater_flora.gdshader or moved
## in underwater_life.gdshader.
## Edited live in Morpheas (Talos): this file is the "Sea life" entry's source.

const PLANTS := preload("res://shaders/world/underwater_flora.gdshader")
const LIFE := preload("res://shaders/world/underwater_life.gdshader")
const ROCK := preload("res://shaders/world/rock.gdshader")
const CELL := 24.0              # m: a scatter cell
const RANGE := 60.0             # m: the floor's things this far round the eye (the water's murk hides the edge)

## Its properties (AssetProps): the whole sea's colours - every kind's own are its part's (PARTS). The game
## makes it without any: each at its default is the sea's life as the game has it.
const PROPS := [
	["Sea", [
		["sea_warmth", 0.0, -1.0, 1.0, "Every living thing's colours warmer - reds and golds - (over 0) or cooler - blues - (under 0)."],
		["sea_vivid", 1.0, 0.0, 2.0, "How vivid every living thing's colours are (x their own): greyed down or brighter hued."],
		["sea_light", 1.0, 0.4, 2.0, "How light every living thing and the boulders are (x their own)."],
		["sea_murk", 0.0, 0.0, 1.0, "Every colour drawn towards the murky green-grey of deep, silty water."],
	]],
]

## Its parts (AssetParts): each kind of life in the row - a plant, a coral, an animal, a boulder - its own
## properties (its form, its colours); the three fish each an instance of the fish ("fish#shoal"...). They stand apart
## on the sea floor; each one's separate objects - a fish's fins, tail and eyes, a jellyfish's tentacles and arms, a
## coral's branches and heads, a sponge's tubes, a kelp's fronds, an urchin's spines - are instances of its kind on it
## ("fish#shoal_tail", "jelly#tentacle3": Kit.part, pieces_of), joined where they sit.
const PARTS := [
	["kelp", "Kelp", "Sea plants", [
		["Form", [
			["kelp_height", 1.0, 0.4, 2.0, "How tall the kelp grows (x its own nine metres)."],
			["kelp_stipes", 0, 0, 6, "The stipes rising from its holdfast (0: its own two or three)."],
			["kelp_blade_spacing", 1.0, 0.4, 3.0, "How far apart the blades grow up each stipe (x their own): fewer or more of them."],
			["kelp_blade_length", 1.0, 0.3, 2.5, "How long its blades are (x their own)."],
			["kelp_blade_width", 1.0, 0.3, 3.0, "How broad its blades are (x their own)."],
			["kelp_droop", 1.0, 0.0, 3.0, "How much its blades hang down at their ends (x their own; 0 straight)."],
			["kelp_blade_rise", 1.0, 0.0, 2.5, "How steeply its blades reach up from the stipe (x their own; 0 straight out)."],
			["kelp_lean", 1.0, 0.0, 4.0, "How far its stipes lean out as they rise (x their own)."],
			["kelp_wave", 1.0, 0.0, 4.0, "How much its stipes wind from side to side (x their own)."],
			["kelp_girth", 1.0, 0.3, 3.0, "How thick its stipes are (x their own)."],
			["kelp_holdfast", 1.0, 0.3, 3.0, "How big the holdfast gripping the floor is (x its own)."],
		]],
		["Colour", [
			["kelp_hue", 0.0, -0.5, 0.5, "The kelp's colours turned round the colour wheel (0: its own brown-gold)."],
			["kelp_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["kelp_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["kelp_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["kelp_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["kelp_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["seagrass", "Sea grass", "Sea plants", [
		["Form", [
			["seagrass_blades", 0, 0, 40, "The blades in a tuft (0: its own thirteen to nineteen)."],
			["seagrass_height", 1.0, 0.3, 3.0, "How tall its blades grow (x their own)."],
			["seagrass_width", 1.0, 0.3, 4.0, "How broad its blades are (x their own)."],
			["seagrass_lean", 1.0, 0.0, 4.0, "How far its blades bow out as they rise (x their own)."],
			["seagrass_spread", 1.0, 0.0, 5.0, "How widely the blades' roots are spread round the tuft's middle (x their own)."],
			["seagrass_segments", 4, 2, 10, "The joints up each blade: stiff and angular, or smooth curves."],
			["seagrass_curl", 0.0, -1.0, 1.0, "Its blades curled sideways as they rise, one way or the other."],
			["seagrass_taper", 1.0, 0.2, 3.0, "How fine its blades' tips are (x their own width there): needle-fine or blunt."],
			["seagrass_variety", 1.0, 0.0, 3.0, "How much the blades' shades differ from one another (x their own)."],
		]],
		["Colour", [
			["seagrass_hue", 0.0, -0.5, 0.5, "The grass's colours turned round the colour wheel (0: its own green)."],
			["seagrass_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["seagrass_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["seagrass_tips", 0.0, -1.0, 1.0, "Its blades' tips lighter (over 0) or darker (under 0) than their roots."],
			["seagrass_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["seagrass_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["coral_branch", "Branching coral", "Corals", [
		["Form", [
			["coral_branch_stems", 3, 1, 7, "The stems rising from its base."],
			["coral_branch_depth", 2, 0, 4, "How many times its branches fork on the way up."],
			["coral_branch_forks", 2, 1, 4, "The branches each fork splits into."],
			["coral_branch_length", 1.0, 0.4, 2.5, "How long its branches are (x their own)."],
			["coral_branch_thickness", 1.0, 0.3, 3.0, "How thick its branches are (x their own)."],
			["coral_branch_spread", 1.0, 0.0, 3.0, "How far its stems lean out from the middle (x their own; 0 straight up)."],
			["coral_branch_fork_angle", 1.0, 0.3, 2.5, "How wide its forks open (x their own)."],
			["coral_branch_rise", 1.0, 0.0, 3.0, "How much its branches turn upwards after each fork (x their own)."],
			["coral_branch_base", 1.0, 0.3, 3.0, "How big the crust at its foot is (x its own)."],
		]],
		["Colour", [
			["coral_branch_hue", 0.0, -0.5, 0.5, "The coral's colours turned round the colour wheel (0: its own)."],
			["coral_branch_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["coral_branch_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["coral_branch_tips", 0.0, -1.0, 1.0, "Its upper branches lighter (over 0) or darker (under 0) than its foot."],
			["coral_branch_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["coral_branch_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
			["coral_branch_pale_tips", 1.0, 0.0, 3.0, "How pale its branches' blunt tips are (x their own)."],
		]],
	]],
	["coral_dome", "Boulder coral", "Corals", [
		["Form", [
			["coral_dome_heads", 0, 0, 8, "The smaller heads round the big one (0: its own one to three)."],
			["coral_dome_size", 1.0, 0.4, 2.5, "How broad the big head is (x its own)."],
			["coral_dome_height", 1.0, 0.3, 2.5, "How tall the big head stands (x its own)."],
			["coral_dome_head_size", 1.0, 0.4, 2.5, "How big the smaller heads are (x their own)."],
			["coral_dome_head_spread", 1.0, 0.3, 2.5, "How far the smaller heads sit from the big one (x their own)."],
			["coral_dome_grooves", 1.0, 0.0, 2.5, "How deep the grooves winding over it are (x their own; 0 smooth)."],
			["coral_dome_bumps", 1.0, 0.0, 4.0, "How lumpy its heads are (x their own)."],
			["coral_dome_segments", 11, 4, 14, "How finely its big head is made (segments round it)."],
			["coral_dome_form", 0, ["domes", "balls"], "Its heads as domes on the floor, or whole balls resting on it."],
		]],
		["Colour", [
			["coral_dome_hue", 0.0, -0.5, 0.5, "The coral's colours turned round the colour wheel (0: its own)."],
			["coral_dome_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["coral_dome_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["coral_dome_tips", 0.0, -1.0, 1.0, "Its crowns lighter (over 0) or darker (under 0) than its foot."],
			["coral_dome_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["coral_dome_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["coral_fan", "Sea fan", "Corals", [
		["Form", [
			["coral_fan_depth", 5, 2, 7, "How many times its branches fork: a few stout limbs or a fine lace."],
			["coral_fan_stem", 1.0, 0.3, 3.0, "How tall its trunk is before the first fork (x its own)."],
			["coral_fan_length", 1.0, 0.4, 2.5, "How long its branches are (x their own)."],
			["coral_fan_shrink", 1.0, 0.8, 1.2, "How much shorter each fork's branches are than the last (x their own): a tight fan or a sprawling one."],
			["coral_fan_thickness", 1.0, 0.3, 3.0, "How thick its branches are (x their own)."],
			["coral_fan_angle", 1.0, 0.3, 2.0, "How wide its forks open (x their own)."],
			["coral_fan_rise", 1.0, 0.0, 4.0, "How much its branches turn upwards (x their own)."],
			["coral_fan_curve", 0.0, -1.0, 1.0, "The fan cupped forwards or backwards instead of flat."],
			["coral_fan_sides", 3, 3, 8, "The sides round each branch: angular or round."],
		]],
		["Colour", [
			["coral_fan_hue", 0.0, -0.5, 0.5, "The fan's colours turned round the colour wheel (0: its own)."],
			["coral_fan_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["coral_fan_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["coral_fan_tips", 0.0, -1.0, 1.0, "Its outer lace lighter (over 0) or darker (under 0) than its trunk."],
			["coral_fan_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["coral_fan_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["sponge", "Sponge", "Sea plants", [
		["Form", [
			["sponge_tubes", 0, 0, 10, "The tubes in a cluster (0: its own three to five)."],
			["sponge_height", 1.0, 0.3, 2.5, "How tall its tubes stand (x their own)."],
			["sponge_width", 1.0, 0.3, 2.5, "How wide its tubes are (x their own)."],
			["sponge_bulge", 1.0, 0.0, 3.0, "How much its tubes swell in their middle (x their own; 0 straight)."],
			["sponge_waist", 1.0, 0.3, 2.0, "How wide its tubes are at their foot (x their own)."],
			["sponge_lip", 1.0, 0.0, 4.0, "How far each tube's rim flares out (x its own)."],
			["sponge_spread", 1.0, 0.0, 3.0, "How widely its tubes are spread over the floor (x their own)."],
			["sponge_tilt", 1.0, 0.0, 4.0, "How far its tubes lean away from the middle (x their own)."],
			["sponge_sides", 7, 3, 14, "The sides round each tube: angular or round."],
		]],
		["Colour", [
			["sponge_hue", 0.0, -0.5, 0.5, "The sponge's colours turned round the colour wheel (0: its own)."],
			["sponge_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["sponge_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["sponge_tips", 0.0, -1.0, 1.0, "Its rims lighter (over 0) or darker (under 0) than its foot."],
			["sponge_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["sponge_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["urchin", "Sea urchin", "Sea animals", [
		["Form", [
			["urchin_spines", 18, 4, 60, "How many spines it bristles with."],
			["urchin_spine_length", 1.0, 0.3, 3.0, "How long its spines are (x their own)."],
			["urchin_spine_girth", 1.0, 0.3, 4.0, "How thick its spines are at the root (x their own)."],
			["urchin_spine_sides", 3, 3, 8, "The sides round each spine: angular or round."],
			["urchin_cover", 1.0, 0.6, 1.5, "How far down its sides the spines reach (x their own)."],
			["urchin_whorl", 0.0, -1.0, 1.0, "Its spines set in a turning spiral rather than evenly."],
			["urchin_body", 1.0, 0.4, 2.5, "How big its shell is (x its own)."],
			["urchin_flatten", 1.0, 0.4, 2.0, "How tall its shell is (x its own): flat as a biscuit or round."],
			["urchin_lift", 1.0, 0.0, 3.0, "How high it sits off the floor (x its own)."],
		]],
		["Colour", [
			["urchin_hue", 0.0, -0.5, 0.5, "The urchin's colours turned round the colour wheel (0: its own)."],
			["urchin_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["urchin_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["urchin_tips", 0.0, -1.0, 1.0, "Its top lighter (over 0) or darker (under 0) than its underside."],
			["urchin_foot", 0.0, 0.0, 1.0, "How dark it is underneath."],
			["urchin_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["fish", "Fish", "Sea animals", [
		["Body", [
			["fish_depth", 1.0, 0.4, 2.5, "How deep their bodies are, back to belly (x their own)."],
			["fish_girth", 1.0, 0.4, 2.5, "How plump they are (x their own)."],
			["fish_length", 1.0, 0.5, 2.0, "How long their bodies are (x their own)."],
			["fish_sides", 8, 4, 16, "The sides round their bodies: angular or smooth."],
			["fish_eyes", 1.0, 0.3, 3.0, "How big their eyes are (x their own)."],
		]],
		["Fins", [
			["fish_tail", 1.0, 0.0, 3.0, "How big their forked tails are (x their own)."],
			["fish_dorsal", 1.0, 0.0, 3.0, "How tall the fin on their backs stands (x its own)."],
			["fish_belly_fin", 1.0, 0.0, 3.0, "How deep the fin under their bellies hangs (x its own)."],
			["fish_pectoral", 1.0, 0.0, 3.0, "How long the fins at their sides are (x their own)."],
			["fish_stripe", 1.0, 0.0, 3.0, "How broad the stripe along the striped ones' flanks is (x its own; 0 none)."],
		]],
		["Colour", [
			["fish_hue", 0.0, -0.5, 0.5, "The fish's colours turned round the colour wheel (0: their own)."],
			["fish_saturation", 1.0, 0.0, 2.0, "How strong their colours are (x their own)."],
			["fish_brightness", 1.0, 0.3, 2.0, "How light they are (x their own)."],
			["fish_tips", 0.0, -1.0, 1.0, "Their backs lighter (over 0) or darker (under 0) than their bellies."],
			["fish_foot", 0.0, 0.0, 1.0, "How dark their bellies are."],
			["fish_mottle", 0.0, 0.0, 1.0, "Darker blotches all over them."],
		]],
	], ["shoal", "reef_a", "reef_b"]],   # (three fish, each an instance: "fish#shoal" - the small silver one - and two reef fish)
	["ray", "Ray", "Sea animals", [
		["Body", [
			["ray_span", 1.0, 0.4, 2.5, "How wide its wings span (x their own)."],
			["ray_chord", 1.0, 0.4, 2.5, "How long its body is, nose to the root of its tail (x its own)."],
			["ray_sweep", 1.0, 0.0, 3.0, "How far back its wings sweep (x their own)."],
			["ray_thickness", 1.0, 0.0, 3.0, "How thick its body is (x its own)."],
			["ray_tip", 1.0, 0.3, 2.0, "Its wingtips rounder (under 1) or sharper (over 1)."],
			["ray_segments", 16, 6, 32, "How finely its wings are made (segments across)."],
			["ray_tail", 1.0, 0.0, 3.0, "How long its whip of a tail is (x its own)."],
			["ray_tail_girth", 1.0, 0.3, 3.0, "How thick its tail is (x its own)."],
			["ray_eyes", 1.0, 0.3, 3.0, "How big its eyes are (x their own)."],
			["ray_horns", 1.0, 0.0, 3.0, "How big the fins either side of its mouth are (x their own)."],
		]],
		["Colour", [
			["ray_spots", 0, ["its own", "plain", "spotted"], "Pale spots on its back: as the seed has it, none, or always."],
			["ray_hue", 0.0, -0.5, 0.5, "The ray's colours turned round the colour wheel (0: its own)."],
			["ray_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["ray_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["ray_tips", 0.0, -1.0, 1.0, "Its back lighter (over 0) or darker (under 0) than its belly."],
			["ray_foot", 0.0, 0.0, 1.0, "How dark its belly is."],
			["ray_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["eel", "Eel", "Sea animals", [
		["Body", [
			["eel_length", 1.0, 0.3, 3.0, "How long it grows (x its own three and a half to six metres)."],
			["eel_girth", 1.0, 0.4, 3.0, "How thick its body is (x its own)."],
			["eel_flatten", 1.0, 0.4, 2.5, "How tall its body is against its width (x its own): round or ribbon-flat."],
			["eel_swell", 1.0, 0.0, 3.0, "How much its body swells behind the head (x its own)."],
			["eel_taper", 1.0, 0.0, 1.1, "How thin its tail end grows (x its own; 0 the same girth all along)."],
			["eel_segments", 28, 8, 60, "How finely its body is made (rings along it)."],
			["eel_sides", 7, 3, 14, "The sides round its body: angular or round."],
			["eel_fin", 1.0, 0.0, 4.0, "How tall the fin along its back stands (x its own)."],
			["eel_eyes", 1.0, 0.3, 3.0, "How big its eyes are (x their own)."],
		]],
		["Colour", [
			["eel_spots", 1.0, 0.0, 3.0, "How many dark spots mottle its skin (x their own; 0 none)."],
			["eel_hue", 0.0, -0.5, 0.5, "The eel's colours turned round the colour wheel (0: its own)."],
			["eel_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["eel_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["eel_tips", 0.0, -1.0, 1.0, "Its back lighter (over 0) or darker (under 0) than its belly."],
			["eel_foot", 0.0, 0.0, 1.0, "How dark its belly is."],
			["eel_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["jelly", "Jellyfish", "Sea animals", [
		["Bell", [
			["jelly_bell_width", 1.0, 0.5, 2.0, "How wide its bell is (x its own)."],
			["jelly_bell_height", 1.0, 0.3, 2.5, "How tall its bell is (x its own): a saucer or a deep cup."],
			["jelly_frill", 0.0, 0.0, 3.0, "How scalloped its bell's rim is, in lobes round it (0: a smooth rim, its own)."],
			["jelly_flare", 1.0, 0.0, 4.0, "How far its rim turns down (x its own)."],
			["jelly_sides", 14, 6, 28, "The sides round its bell: angular or smooth."],
		]],
		["Trailing", [
			["jelly_tentacles", 10, 0, 24, "The fine tentacles trailing from its rim."],
			["jelly_tentacle_length", 1.0, 0.2, 3.0, "How long its tentacles trail (x their own)."],
			["jelly_arms", 4, 0, 8, "The frilled arms hanging from under its bell."],
			["jelly_arm_length", 1.0, 0.2, 3.0, "How long its arms hang (x their own)."],
			["jelly_arm_width", 1.0, 0.3, 3.0, "How broad its arms are (x their own)."],
		]],
		["Colour", [
			["jelly_hue", 0.0, -0.5, 0.5, "The jellyfish's colours turned round the colour wheel (0: its own)."],
			["jelly_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["jelly_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["jelly_tips", 0.0, -1.0, 1.0, "Its bell lighter (over 0) or darker (under 0) than its trailing ends."],
			["jelly_foot", 0.0, 0.0, 1.0, "How dark its trailing ends are."],
			["jelly_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["reef", "Reef outcrop", "Corals", [
		["Colour", [
			["reef_hue", 0.0, -0.5, 0.5, "The outcrop's colours turned round the colour wheel (0: its own)."],
			["reef_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["reef_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["reef_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["reef_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["reef_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["coral_table", "Table coral", "Corals", [
		["Colour", [
			["coral_table_hue", 0.0, -0.5, 0.5, "The coral's colours turned round the colour wheel (0: its own)."],
			["coral_table_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["coral_table_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["coral_table_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["coral_table_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["coral_table_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["anemone", "Anemone", "Sea animals", [
		["Colour", [
			["anemone_hue", 0.0, -0.5, 0.5, "The anemone's colours turned round the colour wheel (0: its own)."],
			["anemone_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["anemone_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["anemone_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["anemone_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["anemone_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["starfish", "Starfish", "Sea animals", [
		["Colour", [
			["starfish_hue", 0.0, -0.5, 0.5, "The starfish's colours turned round the colour wheel (0: its own)."],
			["starfish_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["starfish_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["starfish_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["starfish_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["starfish_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["weed", "Weed", "Sea plants", [
		["Colour", [
			["weed_hue", 0.0, -0.5, 0.5, "The weed's colours turned round the colour wheel (0: its own)."],
			["weed_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["weed_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["weed_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["weed_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["weed_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["tube_worms", "Tube worms", "Sea animals", [
		["Colour", [
			["tube_worms_hue", 0.0, -0.5, 0.5, "The worms' colours turned round the colour wheel (0: its own)."],
			["tube_worms_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["tube_worms_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["tube_worms_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["tube_worms_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["tube_worms_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["lantern", "Lantern pen", "Sea animals", [
		["Colour", [
			["lantern_hue", 0.0, -0.5, 0.5, "The pen's colours turned round the colour wheel (0: its own)."],
			["lantern_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["lantern_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["lantern_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["lantern_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["lantern_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["vent", "Vent", "Sea floor", [
		["Colour", [
			["vent_hue", 0.0, -0.5, 0.5, "The vent's colours turned round the colour wheel (0: its own)."],
			["vent_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["vent_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["vent_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["vent_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["vent_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["turtle", "Turtle", "Sea animals", [
		["Colour", [
			["turtle_hue", 0.0, -0.5, 0.5, "The turtle's colours turned round the colour wheel (0: its own)."],
			["turtle_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["turtle_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["turtle_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["turtle_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["turtle_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["shark", "Shark", "Sea animals", [
		["Colour", [
			["shark_hue", 0.0, -0.5, 0.5, "The shark's colours turned round the colour wheel (0: its own)."],
			["shark_saturation", 1.0, 0.0, 2.0, "How strong its colours are (x their own)."],
			["shark_brightness", 1.0, 0.3, 2.0, "How light it is (x its own)."],
			["shark_tips", 0.0, -1.0, 1.0, "Its upper parts lighter (over 0) or darker (under 0) than its foot."],
			["shark_foot", 0.0, 0.0, 1.0, "How dark it grows towards the floor."],
			["shark_mottle", 0.0, 0.0, 1.0, "Darker blotches all over it."],
		]],
	]],
	["rock", "Boulder", "Sea floor", [
		["Form", [
			["rock_segments", 20, 5, 32, "How finely it's made round its middle."],
			["rock_rings", 11, 3, 16, "How finely it's made from top to bottom."],
			["rock_lumps", 1.0, 0.0, 3.0, "How lumpy it is (x its own; 0 a smooth pebble)."],
			["rock_grain", 1.0, 0.3, 4.0, "How small its lumps are (x their own): a few big swells or many small knobs."],
			["rock_roughness", 3, 1, 6, "Layers of lumps on lumps: smooth swells or a craggy face."],
			["rock_shape", 0, 0, 20, "Which boulder: another number, another shape of lumps."],
			["rock_width", 1.0, 0.4, 2.5, "How wide it is (x its own)."],
			["rock_flatten", 1.0, 0.3, 2.5, "How tall it is (x its own): a slab or a standing stone."],
			["rock_length", 1.0, 0.4, 2.5, "How long it is, front to back (x its own)."],
			["rock_pinch", 1.0, 0.3, 2.0, "Its top narrower (under 1) or wider (over 1) than its foot."],
			["rock_sink", 0.0, 0.0, 0.8, "How deep it's sunk into the sand (m)."],
		]],
		["Colour", [
			["rock_hue", 0.0, -0.5, 0.5, "The stone's colour turned round the colour wheel (0: its own, from the sand)."],
			["rock_saturation", 1.0, 0.0, 3.0, "How strong its colour is (x its own)."],
			["rock_brightness", 1.0, 0.3, 2.0, "How light the stone is (x its own)."],
			["rock_moss", 0.0, 0.0, 1.0, "How green with weed and moss it's grown."],
		]],
	]],
]


## A sea world's life (design_of): params {shape (its PlanetShape - its look), props (its properties' values -
## AssetProps.values: Morpheas's; none - the game's)}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	return design_of(params["shape"], seed, params.get("props", {}))


## (Worker) A sea world's undersea life, from its seed and palette: the
## plants' kinds (mesh arrays, how thick, how deep, how big, how clustered),
## the fish (three kinds), a ray, an eel, a jellyfish. `P`: its properties (PROPS, PARTS; {} - each its default).
static func design_of(shape: PlanetShape, seed: int, P: Dictionary = {}) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 53 + 17
	var L := shape.look
	var leaf: Color = L.get("land_mid", Color(0.3, 0.45, 0.25))
	if L.has("flora"):
		leaf = leaf.lerp(L["flora"], float(L.get("flora_k", 0.0)) * 0.6)
	var sand: Color = L.get("land_low", Color(0.7, 0.65, 0.5))
	var noise := FastNoiseLite.new()
	noise.seed = seed + 5
	noise.frequency = 1.0 / 70.0
	noise.fractal_octaves = 2
	var kelp_c := Color(0.42, 0.34, 0.12).lerp(leaf, 0.2)
	var grass_c := Color(0.22, 0.42, 0.18).lerp(leaf, 0.4)
	var plants: Array = []
	# (each kind made by _made: with its properties moved, on a copy of the rng - the others as they were)
	# [kind, arrays, per m^2, patchy 0..1, per cluster, spread m, min depth, max depth, size, height, solid]
	plants.append(_kind("kelp", _tint(_made(rng, P, "kelp", func(r, q): return _kelp(r, kelp_c, 9.0, q)), P, "kelp"), 0.032, 0.9, 14, 4.5, 4.0, 60.0, Vector2(0.6, 1.3), 9.0, 0.0))
	plants.append(_kind("seagrass", _tint(_made(rng, P, "seagrass", func(r, q): return _seagrass(r, grass_c, q)), P, "seagrass"), 0.42, 0.85, 44, 3.5, 0.5, 11.0, Vector2(0.7, 1.4), 1.0, 0.0, 44.0))
	plants.append(_kind("coral_branch", _tint(_made(rng, P, "coral_branch", func(r, q): return _coral_branch(r, _vivid(r), q)), P, "coral_branch"), 0.045, 0.95, 7, 2.5, 1.2, 18.0, Vector2(0.6, 1.5), 1.1, 0.4, 48.0))
	plants.append(_kind("coral_dome", _tint(_made(rng, P, "coral_dome", func(r, q): return _coral_dome(r, _vivid(r), q)), P, "coral_dome"), 0.026, 0.95, 5, 3.0, 1.0, 20.0, Vector2(0.5, 1.6), 0.6, 0.7, 48.0))
	plants.append(_kind("coral_fan", _tint(_made(rng, P, "coral_fan", func(r, q): return _coral_fan(r, _vivid(r), q)), P, "coral_fan"), 0.024, 0.9, 5, 3.0, 2.5, 26.0, Vector2(0.7, 1.4), 1.3, 0.0, 48.0))
	plants.append(_kind("sponge", _tint(_made(rng, P, "sponge", func(r, q): return _sponge(r, _vivid(r).lerp(Color(0.85, 0.6, 0.2), 0.4), q)), P, "sponge"), 0.014, 0.8, 4, 3.0, 3.0, 60.0, Vector2(0.6, 1.4), 0.9, 0.25, 56.0))
	plants.append(_kind("urchin", _tint(_made(rng, P, "urchin", func(r, q): return _urchin(r, Color(0.12, 0.06, 0.12).lerp(_vivid(r), 0.25), q)), P, "urchin"), 0.02, 0.7, 8, 2.0, 0.8, 40.0, Vector2(0.7, 1.3), 0.25, 0.0, 40.0))
	var more: GDScript = load("res://scripts/world/looks/sea_reef.gd")   # (the reef, the deep's own, a turtle and a shark)
	var mr := RandomNumberGenerator.new()   # (on its own numbers: the kinds here as they were)
	mr.seed = seed * 71 + 5
	plants.append_array(more.plants(mr, P))
	for sp: Dictionary in plants:
		if str(sp["kind"]).begins_with("coral"):
			sp["grp"] = "reef"   # (corals thick where the reef is)
	var fish: Array = []
	for i in 3:
		var hue := rng.randf()
		var back := Color.from_hsv(hue, rng.randf_range(0.3, 0.7), rng.randf_range(0.25, 0.5))
		var belly := Color(0.85, 0.88, 0.9).lerp(Color.from_hsv(hue, 0.3, 0.9), 0.3)
		var stripe := Color.from_hsv(fmod(hue + rng.randf_range(0.1, 0.5), 1.0), 0.8, 0.95)
		if i == 0:   # (one silver shoal fish, small and many)
			back = Color(0.2, 0.3, 0.38)
			belly = Color(0.88, 0.9, 0.92)
		var deep := rng.randf_range(1.0, 1.4) if i == 0 else rng.randf_range(1.5, 2.6)
		var striped := i != 0
		fish.append({"arrays": _tint(_made(rng, P, "fish", func(r, q): return _fish(r, back, belly, stripe, deep, striped, q)), P, "fish"),
			"size": rng.randf_range(0.16, 0.24) if i == 0 else rng.randf_range(0.25, 0.45),
			"n": 90 if i == 0 else rng.randi_range(14, 24) + 8, "spread": 3.8 if i == 0 else 2.2})
	var ray_c := Color.from_hsv(rng.randf_range(0.05, 0.6), rng.randf_range(0.2, 0.5), rng.randf_range(0.18, 0.32))
	var eel_c := Color.from_hsv(rng.randf_range(0.1, 0.4), rng.randf_range(0.4, 0.7), rng.randf_range(0.25, 0.45))
	var jelly_c := Color.from_hsv(rng.randf_range(0.45, 0.95), rng.randf_range(0.4, 0.8), 1.0)
	var tone := sand.lerp(Color(0.32, 0.36, 0.3), 0.6).darkened(0.25)
	return {"seed": seed, "noise": noise, "plants": plants, "fish": fish,
		"rocks": 0.013, "rock_tone": _rock_tone(tone, P),
		"ray": {"arrays": _tint(_made(rng, P, "ray", func(r, q): return _ray(r, ray_c, q)), P, "ray"), "size": 1.0},
		"eel": {"arrays": _tint(_made(rng, P, "eel", func(r, q): return _eel(r, eel_c, Color(0.75, 0.7, 0.45).lerp(eel_c, 0.3), q)), P, "eel"),
			"size": rng.randf_range(3.5, 6.0) * _f(P, "eel_length", 1.0)},
		"turtle": {"arrays": _tint(more.turtle(mr), P, "turtle"), "size": 1.1},
		"shark": {"arrays": _tint(more.shark(mr), P, "shark"), "size": mr.randf_range(3.0, 4.4)},
		"jelly": {"arrays": _tint(_made(rng, P, "jelly", func(r, q): return _jelly(r, jelly_c, q)), P, "jelly"), "size": rng.randf_range(0.28, 0.42), "glow": rng.randf_range(0.8, 1.6)}}


# --- Properties -----------------------------------------------------------------------------

static func _f(P: Dictionary, k: String, d: float) -> float:
	return float(P.get(k, d))


static func _i(P: Dictionary, k: String, d: int) -> int:
	return int(P.get(k, d))


## Whether any of part `id`'s own properties is away from its default in `P`.
static func _moved(P: Dictionary, id: String) -> bool:
	if P.is_empty():
		return false
	for pt: Array in PARTS:
		if str(pt[0]) != id:
			continue
		for c: Array in pt[3]:
			for d: Array in c[1]:
				if P.has(d[0]) and P[d[0]] != d[1]:
					return true
	return false


## A kind's mesh by `make` (rng, properties): at its defaults on the shared rng, as ever; its properties moved -
## on a copy of the rng, the shared one then taken on as the defaults would (the kinds after it unchanged).
static func _made(rng: RandomNumberGenerator, P: Dictionary, id: String, make: Callable) -> Array:
	if not _moved(P, id):
		return make.call(rng, P)
	var c := RandomNumberGenerator.new()
	c.seed = rng.seed
	c.state = rng.state
	var out: Array = make.call(c, P)
	make.call(rng, {})
	return out


## A colour as the properties of kind `k` and the whole sea's have it (`t`: 0 at its foot .. 1 at its top, `p` where).
static func _recolour(c: Color, P: Dictionary, k: String, t: float, p: Vector3) -> Color:
	var a := c.a
	var hue := _f(P, k + "_hue", 0.0)
	var sat := _f(P, k + "_saturation", 1.0) * _f(P, "sea_vivid", 1.0)
	var val := _f(P, k + "_brightness", 1.0) * _f(P, "sea_light", 1.0)
	if hue != 0.0 or sat != 1.0 or val != 1.0:
		c = Color.from_hsv(fposmod(c.h + hue, 1.0), clampf(c.s * sat, 0.0, 1.0), clampf(c.v * val, 0.0, 1.0))
	var tips := _f(P, k + "_tips", 0.0)
	if tips > 0.0:
		c = c.lightened(tips * t * 0.6)
	elif tips < 0.0:
		c = c.darkened(-tips * t * 0.6)
	var foot := _f(P, k + "_foot", 0.0)
	if foot > 0.0:
		c = c.darkened(foot * (1.0 - t) * 0.7)
	var mot := _f(P, k + "_mottle", 0.0)
	if mot > 0.0:
		var n := 0.5 + 0.5 * sin(p.x * 23.0 + sin(p.z * 17.0) * 2.0 + p.y * 19.0) * sin(p.z * 21.0 + p.y * 13.0 + 1.3)
		c = c.darkened(mot * 0.6 * smoothstep(0.35, 0.85, n))
	var warm := _f(P, "sea_warmth", 0.0)
	if warm != 0.0:
		c = c.lerp(Color(1.0, 0.55, 0.25) if warm > 0.0 else Color(0.25, 0.5, 1.0), absf(warm) * 0.35)
	var murk := _f(P, "sea_murk", 0.0)
	if murk > 0.0:
		c = c.lerp(Color(0.22, 0.3, 0.26), murk * 0.7)
	c.a = a
	return c


## A kind's mesh arrays recoloured by its colour properties and the sea's (all at their defaults: as made).
static func _tint(a: Array, P: Dictionary, k: String) -> Array:
	var same := true
	for e: Array in [[k + "_hue", 0.0], [k + "_saturation", 1.0], [k + "_brightness", 1.0], [k + "_tips", 0.0], [k + "_foot", 0.0],
			[k + "_mottle", 0.0], ["sea_warmth", 0.0], ["sea_vivid", 1.0], ["sea_light", 1.0], ["sea_murk", 0.0]]:
		if _f(P, e[0], e[1]) != float(e[1]):
			same = false
	if same or not a[Mesh.ARRAY_COLOR] is PackedColorArray:
		return a
	var b := a.duplicate()
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var cs := PackedColorArray(a[Mesh.ARRAY_COLOR])
	var y0 := INF
	var y1 := -INF
	for v in vs:
		y0 = minf(y0, v.y)
		y1 = maxf(y1, v.y)
	var span := maxf(y1 - y0, 1e-4)
	for i in cs.size():
		cs[i] = _recolour(cs[i], P, k, (vs[i].y - y0) / span, vs[i])
	b[Mesh.ARRAY_COLOR] = cs
	return b


## The boulders' stone colour as the boulder's colour properties and the sea's have it.
static func _rock_tone(c: Color, P: Dictionary) -> Color:
	var moss := _f(P, "rock_moss", 0.0)
	if moss > 0.0:
		c = c.lerp(Color(0.2, 0.34, 0.12), moss * 0.7)
	return _recolour(c, P, "rock", 0.5, Vector3.ZERO)


static func _kind(kind: String, arrays: Array, dens: float, patchy: float, per: int, spread: float, mn: float, mx: float, size: Vector2, h: float, solid: float, near := RANGE + CELL) -> Dictionary:
	return {"kind": kind, "arrays": arrays, "dens": dens, "patchy": patchy, "per": per, "spread": spread, "min": mn, "max": mx, "size": size, "h": h, "solid": solid, "near": near}


static func _vivid(rng: RandomNumberGenerator) -> Color:
	var hues := [0.0, 0.03, 0.08, 0.13, 0.55, 0.8, 0.88, 0.95]   # (reefs' reds, oranges, yellows, blues, purples, pinks)
	return Color.from_hsv(fmod(hues[rng.randi() % hues.size()] + rng.randf_range(-0.02, 0.02) + 1.0, 1.0), rng.randf_range(0.5, 0.85), rng.randf_range(0.6, 0.95))


## A boulder of the sea floor: a lumpy ball, fewer faces than the land's (many, in the murk).
static var _rock: Mesh


static func rock_mesh() -> Mesh:
	if _rock == null:
		_rock = _rock_made({})
	return _rock


## The boulder's mesh arrays as the boulder's properties have it (at their defaults: rock_mesh's).
static func rock_arrays(P: Dictionary = {}) -> Array:
	if not _moved(P, "rock"):
		return rock_mesh().surface_get_arrays(0)
	return _rock_made(P).surface_get_arrays(0)


static func _rock_made(P: Dictionary) -> Mesh:
	var s := SphereMesh.new()
	s.radius = 1.0
	s.height = 2.0
	s.radial_segments = _i(P, "rock_segments", 20)
	s.rings = _i(P, "rock_rings", 11)
	var arr := s.get_mesh_arrays()
	var n := FastNoiseLite.new()
	n.seed = 31 + _i(P, "rock_shape", 0)
	n.frequency = 0.9 * _f(P, "rock_grain", 1.0)
	n.fractal_octaves = _i(P, "rock_roughness", 3)
	var lumps := 0.35 * _f(P, "rock_lumps", 1.0)
	var scale := Vector3(1.0 * _f(P, "rock_width", 1.0), 0.8 * _f(P, "rock_flatten", 1.0), 0.92 * _f(P, "rock_length", 1.0))
	var pinch := _f(P, "rock_pinch", 1.0)
	var sink := _f(P, "rock_sink", 0.0)
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	for i in verts.size():
		var v := verts[i]
		verts[i] = v * (1.0 + lumps * n.get_noise_3dv(v * 1.3)) * scale
		if pinch != 1.0:   # (its top narrower or wider than its foot)
			var k := lerpf(1.0, pinch, clampf((v.y + 1.0) * 0.5, 0.0, 1.0))
			verts[i] = Vector3(verts[i].x * k, verts[i].y, verts[i].z * k)
		if sink != 0.0:
			verts[i].y -= sink
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var st := SurfaceTool.new()
	st.create_from_arrays(arr)
	st.generate_normals()
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
	return m


static func life_material(kind: int, size: float, spread: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LIFE
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("spread", spread)
	return m


# --- Meshes ------------------------------------------------------------------------------------

## A mesh being made: vertex colours; UV.x how supple (plants) or which part
## (animals), UV.y the height up the thing (0..1 of `h`), UV2.x `h`, UV2.y what an animal's part is made of
## (underwater_life.gdshader: 0 skin, 1 a fin's membrane, 2 an eye, 3 and over patterned skin).
class Kit:
	var st := SurfaceTool.new()
	var flex := 0.0
	var made := 0.0
	var h := 1.0
	## (Morpheas's: `split` - each triangle's piece kept, its separate objects to be parts - pieces_of)
	var split := false
	var piece := 0
	var names: Array = [""]          # (its pieces: "" the thing itself, the rest on it)
	var joints: Array = [[]]         # (each piece's: [parent piece, at, dir, up] - [] the thing itself)
	var tri_piece := PackedInt32Array()
	var _nv := 0

	func _init(height := 1.0) -> void:
		h = height
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	## What's made next is piece `name` (on piece `parent`: met at `at`, out along `dir`, `up` its up) - split only.
	func part(name: String, parent := "", at := Vector3.ZERO, dir := Vector3.UP, up := Vector3.BACK) -> void:
		if not split:
			return
		var i := names.find(name)
		if i < 0:
			names.append(name)
			joints.append([parent, at, dir, up])
			i = names.size() - 1
		piece = i

	func v(p: Vector3, c: Color) -> void:
		st.set_color(c)
		st.set_uv(Vector2(flex, p.y / h))
		st.set_uv2(Vector2(h, made))
		st.add_vertex(p)
		if split:
			_nv += 1
			if _nv % 3 == 0:
				tri_piece.append(piece)

	## One triangle, its front facing `out` (Godot's: clockwise).
	func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		if (c - a).cross(b - a).dot(out) >= 0.0:
			v(a, ca); v(b, cb); v(c, cc)
		else:
			v(a, ca); v(c, cc); v(b, cb)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, ca: Color, cb: Color) -> void:
		tri(a, b, c, out, ca, cb, cb)
		tri(a, c, d, out, ca, cb, ca)

	## A fin: a fan from its root `o` round its edge `rim` (points in order), `ca` at the root, `cb` at the edge.
	func fan(o: Vector3, rim: Array, out: Vector3, ca: Color, cb: Color) -> void:
		for i in rim.size() - 1:
			tri(o, rim[i], rim[i + 1], out, ca, cb, cb)

	## An eye: a smooth ball (`seg` rows), its colour its iris's (the shader's: an iris, a pupil, a glint).
	func eye(rng: RandomNumberGenerator, c: Vector3, r: float, col: Color, seg := 4) -> void:
		rng.randf(); rng.randf(); rng.randf()   # (as many draws as the lump it was: the kinds made after it unchanged)
		var was := made
		made = 2.0
		for j in seg:
			var t0 := PI * j / seg
			var t1 := PI * (j + 1) / seg
			for i in seg * 2:
				var p0 := TAU * i / (seg * 2)
				var p1 := TAU * (i + 1) / (seg * 2)
				var a := c + Vector3(sin(t0) * cos(p0), cos(t0), sin(t0) * sin(p0)) * r
				var b := c + Vector3(sin(t0) * cos(p1), cos(t0), sin(t0) * sin(p1)) * r
				var d := c + Vector3(sin(t1) * cos(p0), cos(t1), sin(t1) * sin(p0)) * r
				var e := c + Vector3(sin(t1) * cos(p1), cos(t1), sin(t1) * sin(p1)) * r
				var out := (a + e) * 0.5 - c
				if j > 0:
					tri(a, b, e, out, col, col, col)
				if j < seg - 1:
					tri(a, e, d, out, col, col, col)
		made = was

	## A tapered tube from `a` to `b` (radii ra, rb), n sides; open ends.
	func tube(a: Vector3, b: Vector3, ra: float, rb: float, n: int, ca: Color, cb: Color) -> void:
		var ax := (b - a).normalized()
		var p := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.FORWARD).normalized()
		var q := ax.cross(p)
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var d0 := p * cos(a0) + q * sin(a0)
			var d1 := p * cos(a1) + q * sin(a1)
			var out := (d0 + d1).normalized()
			tri(a + d0 * ra, b + d0 * rb, b + d1 * rb, out, ca, cb, cb)
			tri(a + d0 * ra, b + d1 * rb, a + d1 * ra, out, ca, cb, ca)

	## A ribbon (a blade, a fin) along `pts`, `w` wide at each, across `side`.
	func ribbon(pts: Array, w: Array, side: Vector3, ca: Color, cb: Color) -> void:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var out := side.cross(b - a).normalized()
			var t0 := float(i) / (pts.size() - 1)
			var t1 := float(i + 1) / (pts.size() - 1)
			var c0 := ca.lerp(cb, t0)
			var c1 := ca.lerp(cb, t1)
			var wa: float = w[i]
			var wb: float = w[i + 1]
			tri(a - side * wa, a + side * wa, b + side * wb, out, c0, c0, c1)
			tri(a - side * wa, b + side * wb, b - side * wb, out, c0, c1, c1)

	## A lumpy ball, centre `c`, radii `r`; `shade` darkens it to its foot; `grooves` (a brain coral's); `bumpy` x its lumps.
	func lump(rng: RandomNumberGenerator, c: Vector3, r: Vector3, col: Color, seg := 6, grooves := 0.0, half := false, bumpy := 1.0) -> void:
		var bumps := [rng.randf() * TAU, rng.randf() * TAU, rng.randf_range(0.06, 0.18) * bumpy]
		var rows := seg if not half else seg / 2 + 1
		var pts: Array = []
		var cols: Array = []
		for j in rows + 1:
			var row: Array = []
			var crow: Array = []
			var th := PI * j / seg
			for i in seg * 2:
				var ph := TAU * i / (seg * 2)
				var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				var k: float = 1.0 + bumps[2] * sin(ph * 3.0 + bumps[0]) * sin(th * 2.0 + bumps[1])
				row.append(c + d * r * k)
				var shade := 0.72 + 0.32 * (1.0 - float(j) / seg)
				if grooves > 0.0:
					shade *= 1.0 - grooves * (0.5 + 0.5 * sin(th * 17.0 + sin(ph * 5.0) * 2.0) * sin(ph * 11.0 + th * 3.0))
				crow.append(col * Color(shade, shade, shade))
			pts.append(row)
			cols.append(crow)
		for j in rows:
			for i in seg * 2:
				var i2 := (i + 1) % (seg * 2)
				var out: Vector3 = (pts[j][i] + pts[j + 1][i2]) * 0.5 - c
				tri(pts[j][i], pts[j][i2], pts[j + 1][i2], out, cols[j][i], cols[j][i2], cols[j + 1][i2])
				tri(pts[j][i], pts[j + 1][i2], pts[j + 1][i], out, cols[j][i], cols[j + 1][i2], cols[j + 1][i])

	func done(smooth := false) -> Array:
		if smooth:
			st.index()
		st.generate_normals()
		var out := st.commit_to_arrays()
		if split:   # (its pieces after the arrays - pieces_of takes them off)
			out.append({"names": names, "joints": joints, "tris": tri_piece})
		return out


## (Morpheas) A kind's arrays made split (Kit.split) cut into its pieces: [[name, arrays, joint]...] - its triangles
## each to its piece, every vertex with them (nothing moved: the same points). Not split: [["", arrays, []]].
static func pieces_of(a: Array) -> Array:
	if a.size() <= Mesh.ARRAY_MAX or not a[Mesh.ARRAY_MAX] is Dictionary:
		return [["", a, []]]
	var info: Dictionary = a[Mesh.ARRAY_MAX]
	var base := a.slice(0, Mesh.ARRAY_MAX)
	var names: Array = info["names"]
	var tris: PackedInt32Array = info["tris"]
	var vs: PackedVector3Array = base[Mesh.ARRAY_VERTEX]
	var nv := vs.size()
	var idx: Variant = base[Mesh.ARRAY_INDEX]
	var has_idx: bool = idx is PackedInt32Array and not (idx as PackedInt32Array).is_empty()
	var out: Array = []
	for pi in names.size():
		var remap := {}
		var keep := PackedInt32Array()
		var nidx := PackedInt32Array()
		for t in tris.size():
			if tris[t] != pi:
				continue
			for c in 3:
				var vi: int = (idx as PackedInt32Array)[t * 3 + c] if has_idx else t * 3 + c
				if not remap.has(vi):
					remap[vi] = keep.size()
					keep.append(vi)
				nidx.append(remap[vi])
		if keep.is_empty():
			continue
		var b: Array = []
		b.resize(Mesh.ARRAY_MAX)
		for k in Mesh.ARRAY_MAX:
			var src: Variant = base[k]
			if k == Mesh.ARRAY_INDEX or src == null:
				continue
			var n: int = src.size() if typeof(src) >= TYPE_PACKED_BYTE_ARRAY else 0
			if n == 0 or n % nv != 0:
				continue
			var stride := n / nv
			var dst: Variant = src.duplicate()
			dst.resize(keep.size() * stride)
			for j in keep.size():
				for e in stride:
					dst[j * stride + e] = src[keep[j] * stride + e]
			b[k] = dst
		if has_idx:
			b[Mesh.ARRAY_INDEX] = nidx
		else:   # (unindexed: its triangles' vertices in order)
			pass
		out.append([str(names[pi]), b, (info["joints"] as Array)[pi]])
	return out


## Kelp: two or three stipes from a holdfast up to ~`tall` m, long wrinkled
## blades on short stalks all the way up, drooping - supple all through.
static func _kelp(rng: RandomNumberGenerator, col: Color, tall: float, P: Dictionary = {}) -> Array:
	tall *= _f(P, "kelp_height", 1.0)
	var k := Kit.new(tall)
	k.split = bool(P.get("_split", false))
	var hf := _f(P, "kelp_holdfast", 1.0)
	k.lump(rng, Vector3(0, 0.05 * hf, 0), Vector3(0.24, 0.14, 0.24) * hf, col.darkened(0.5), 4)
	k.flex = 1.0
	var wave := 0.12 * _f(P, "kelp_wave", 1.0)
	var girth := _f(P, "kelp_girth", 1.0)
	var stipes := rng.randi_range(2, 3)
	if _i(P, "kelp_stipes", 0) > 0:
		stipes = _i(P, "kelp_stipes", 0)
	for s in stipes:
		var hs := tall * rng.randf_range(0.7, 1.0)
		var a := rng.randf() * TAU
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.14) * _f(P, "kelp_lean", 1.0)
		var segs := 10
		var pts: Array = []
		for i in segs + 1:
			var y := hs * i / segs
			pts.append(lean * y + Vector3(sin(i * 0.54 + a) * wave, y, cos(i * 0.42 + a) * wave) + Vector3(cos(a), 0, sin(a)) * 0.1)
		var stem := col.darkened(0.4)
		k.part("frond%d" % s, "", pts[0], (pts[1] - pts[0]).normalized(), Vector3(cos(a), 0, sin(a)))   # (a stipe and its blades: on the holdfast)
		for i in segs:
			k.tube(pts[i], pts[i + 1], lerpf(0.034, 0.018, float(i) / segs) * girth, lerpf(0.034, 0.018, float(i + 1) / segs) * girth, 5, stem, stem.lightened(0.08))
		var blades := int(hs / (0.4 * _f(P, "kelp_blade_spacing", 1.0)))
		for i in blades:
			var f := (i + 0.7) / blades
			var seg := mini(int(f * segs), segs - 1)
			var base: Vector3 = (pts[seg] as Vector3).lerp(pts[seg + 1], f * segs - seg)
			var ang := a + i * 2.39996
			var out := Vector3(cos(ang), 0.0, sin(ang))
			var len := rng.randf_range(0.7, 1.15) * lerpf(0.8, 1.2, f) * _f(P, "kelp_blade_length", 1.0)
			var dir := (out * 0.8 + Vector3(0, rng.randf_range(0.25, 0.7) * _f(P, "kelp_blade_rise", 1.0), 0)).normalized()
			var side := dir.cross(Vector3.UP).normalized().rotated(dir, rng.randf_range(-0.5, 0.5))
			var bl: Array = []
			var ws: Array = []
			for j in 6:   # (a stalk, a bulb of air at its foot, then the blade: wavy, drooping)
				var g := j / 5.0
				bl.append(base + dir * len * g + Vector3(0, -0.45 * g * g * len * _f(P, "kelp_droop", 1.0), 0) + side * sin(g * 9.0 + ang) * 0.05)
				ws.append(([0.012, 0.062, 0.1, 0.095, 0.065, 0.006][j] as float) * _f(P, "kelp_blade_width", 1.0))
			var c0 := col.lerp(Color(0.62, 0.48, 0.14), rng.randf_range(0.0, 0.35))
			k.ribbon(bl, ws, side, c0.darkened(0.3), c0.lightened(0.12))
			k.tube(bl[0], (bl[0] as Vector3).lerp(bl[1], 0.7), 0.006, 0.026, 4, c0.darkened(0.2), c0)
	return k.done(true)


## Sea grass: a tuft of long supple blades.
static func _seagrass(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.0)
	k.flex = 1.0
	var n := rng.randi_range(13, 19)
	if _i(P, "seagrass_blades", 0) > 0:
		n = _i(P, "seagrass_blades", 0)
	var segs := _i(P, "seagrass_segments", 4)
	var wide := _f(P, "seagrass_width", 1.0)
	var curl := _f(P, "seagrass_curl", 0.0)
	var ws: Array = [0.022 * wide, 0.02 * wide, 0.016 * wide, 0.004 * wide * _f(P, "seagrass_taper", 1.0)]
	if segs != 4:   # (its widths along it, root to tip, at its joints)
		var w4 := ws
		ws = []
		for j in segs:
			var x := float(j) / (segs - 1) * 3.0
			var j0 := mini(int(x), 2)
			ws.append(lerpf(w4[j0], w4[j0 + 1], x - j0))
	for i in n:
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var base := dir * rng.randf_range(0.0, 0.2) * _f(P, "seagrass_spread", 1.0)
		var h := rng.randf_range(0.45, 1.0) * _f(P, "seagrass_height", 1.0)
		var lean := rng.randf_range(0.05, 0.3) * _f(P, "seagrass_lean", 1.0)
		var side := Vector3(-sin(a), 0, cos(a))
		var pts: Array = []
		for j in segs:
			var f := j / float(segs - 1)
			pts.append(base + dir * lean * f * f + Vector3(0, h * f, 0) + side * (curl * 0.4 * h * f * f))
		var c := col.lightened(rng.randf_range(-0.12, 0.1) * _f(P, "seagrass_variety", 1.0))
		k.ribbon(pts, ws, side, c.darkened(0.35), c.lightened(0.1))
	return k.done(true)


## A branching coral (staghorn): stone, a few stems forking up and out, paler tips.
static func _coral_branch(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.1)
	k.split = bool(P.get("_split", false))
	var stems := _i(P, "coral_branch_stems", 3)
	var out := 0.45 * _f(P, "coral_branch_spread", 1.0)
	for i in stems:
		var a := TAU * i / float(stems) + rng.randf() * 0.8
		var dir := (Vector3(cos(a) * out, 1.0, sin(a) * out)).normalized()
		_branch(k, rng, Vector3(cos(a), 0, sin(a)) * 0.05, dir, rng.randf_range(0.28, 0.38) * _f(P, "coral_branch_length", 1.0),
			0.06 * _f(P, "coral_branch_thickness", 1.0), _i(P, "coral_branch_depth", 2), col, P, "branch%d" % i, "")
	var bs := _f(P, "coral_branch_base", 1.0)
	k.part("")   # (the base crust: the coral itself)
	k.lump(rng, Vector3(0, 0.02 * bs, 0), Vector3(0.18, 0.08, 0.18) * bs, col.darkened(0.35), 4)
	return k.done(true)


## (`name`: its piece - each branch its own, on the one it forks from, `parent`; the stems on the base)
static func _branch(k: Kit, rng: RandomNumberGenerator, at: Vector3, dir: Vector3, len: float, r: float, depth: int, col: Color, P: Dictionary = {}, name := "", parent := "") -> void:
	k.part(name, parent, at, dir)
	var end := at + dir * len
	var tip := col.lightened(0.35 * _f(P, "coral_branch_pale_tips", 1.0)) if depth == 0 else col
	k.tube(at, end, r, r * 0.75, 4, col.darkened(0.1 * depth), tip)
	if depth == 0:
		k.tube(end, end + dir * r * 1.4, r * 0.75, 0.0, 4, tip, tip.lightened(0.15))   # (a blunt tip)
		return
	for i in _i(P, "coral_branch_forks", 2):
		var side := dir.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
		var nd := (dir.rotated(side, rng.randf_range(0.35, 0.7) * _f(P, "coral_branch_fork_angle", 1.0)) + Vector3.UP * (0.3 * _f(P, "coral_branch_rise", 1.0))).normalized()
		_branch(k, rng, end, nd, len * rng.randf_range(0.7, 0.9), r * 0.75, depth - 1, col, P, "%s_%d" % [name, i], name)


## Boulder corals: a cluster of squat lumpy heads, grooved.
static func _coral_dome(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(0.6)
	k.split = bool(P.get("_split", false))
	var sz := _f(P, "coral_dome_size", 1.0)
	var half := _i(P, "coral_dome_form", 0) == 0
	var gr := _f(P, "coral_dome_grooves", 1.0)
	var bump := _f(P, "coral_dome_bumps", 1.0)
	k.lump(rng, Vector3(0, 0.0, 0), Vector3(0.5 * sz, 0.42 * _f(P, "coral_dome_height", 1.0), 0.46 * sz), col, _i(P, "coral_dome_segments", 11), 0.4 * gr, half, bump)
	var heads := rng.randi_range(1, 3)
	if _i(P, "coral_dome_heads", 0) > 0:
		heads = _i(P, "coral_dome_heads", 0)
	for i in heads:
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.18, 0.3) * _f(P, "coral_dome_head_size", 1.0)
		var hd := Vector3(cos(a), 0, sin(a)) * (rng.randf_range(0.45, 0.6) * _f(P, "coral_dome_head_spread", 1.0))
		k.part("head%d" % i, "", hd + Vector3(0, 0.04, 0) - Vector3(cos(a), 0, sin(a)) * r, Vector3(cos(a), 0, sin(a)))   # (a smaller head: its foot towards the big one)
		k.lump(rng, hd + Vector3(0, 0.04, 0), Vector3(r, r * 0.8, r), col.lerp(Color.from_hsv(col.h + 0.08, col.s, col.v), 0.5), 8, 0.35 * gr, half, bump)
	return k.done(true)


## A sea fan (gorgonian): a flat lace of thin branches in one plane, swaying a little.
static func _coral_fan(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.3)
	k.flex = 0.3
	var depth := _i(P, "coral_fan_depth", 5)
	var len := 0.32 * _f(P, "coral_fan_length", 1.0)
	_fan(k, rng, Vector3.ZERO, Vector3.UP, len * _f(P, "coral_fan_stem", 1.0), 0.028 * _f(P, "coral_fan_thickness", 1.0), depth, col, P, len, depth)
	return k.done(true)


## (`len0`: its branches' length past the trunk - the trunk's own may differ; `top`: the trunk's depth)
static func _fan(k: Kit, rng: RandomNumberGenerator, at: Vector3, dir: Vector3, len: float, r: float, depth: int, col: Color, P: Dictionary = {}, len0 := -1.0, top := 5) -> void:
	var end := at + dir * len
	k.tube(at, end, r, r * 0.8, _i(P, "coral_fan_sides", 3), col.darkened(0.2), col.lightened(0.08 * (5 - depth)))
	if depth == 0:
		return
	if depth == top and len0 > 0.0:
		len = len0   # (its first forks as long as an untouched trunk's would make them)
	var curve := _f(P, "coral_fan_curve", 0.0)
	for s: float in [-1.0, 1.0]:
		var nd := dir.rotated(Vector3.BACK, s * rng.randf_range(0.3, 0.75) * _f(P, "coral_fan_angle", 1.0)).normalized()
		nd = (nd + Vector3.UP * (0.2 * _f(P, "coral_fan_rise", 1.0)) + Vector3.BACK * (curve * 0.15 * float(top - depth + 1))).normalized()
		_fan(k, rng, end, nd, len * (rng.randf_range(0.65, 0.85) * _f(P, "coral_fan_shrink", 1.0)), r * 0.8, depth - 1, col, P, -1.0, top)


## Barrel and tube sponges: a cluster of open tubes, bulging, a lip at the
## rim (their insides darker - the shader's back faces).
static func _sponge(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(0.9)
	k.split = bool(P.get("_split", false))
	var n := rng.randi_range(3, 5)
	if _i(P, "sponge_tubes", 0) > 0:
		n = _i(P, "sponge_tubes", 0)
	var sides := _i(P, "sponge_sides", 7)
	var swell := 1.2 if _f(P, "sponge_bulge", 1.0) == 1.0 else 1.0 + 0.2 * _f(P, "sponge_bulge", 1.0)
	var lip := 1.12 if _f(P, "sponge_lip", 1.0) == 1.0 else 1.0 + 0.12 * _f(P, "sponge_lip", 1.0)
	var spread := _f(P, "sponge_spread", 1.0)
	for i in n:
		var at := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25)) * spread
		var h := rng.randf_range(0.35, 0.85) * _f(P, "sponge_height", 1.0)
		var r := rng.randf_range(0.08, 0.15) * _f(P, "sponge_width", 1.0)
		var tilt := Vector3(at.x, 0, at.z) * (0.5 * _f(P, "sponge_tilt", 1.0))
		var c := col.lerp(Color.from_hsv(fmod(col.h + 0.06, 1.0), col.s, col.v), rng.randf()).lightened(rng.randf_range(-0.1, 0.12))
		var mid := at + (Vector3(0, h, 0) + tilt) * 0.45
		var top := at + Vector3(0, h, 0) + tilt
		if i > 0:
			k.part("tube%d" % i, "", at, (mid - at).normalized())   # (a tube: on the first one's foot, the floor)
		k.tube(at, mid, r * 0.75 * _f(P, "sponge_waist", 1.0), r * swell, sides, c.darkened(0.35), c)
		k.tube(mid, top, r * swell, r * 1.0, sides, c, c.lightened(0.1))
		k.tube(top, top + (top - mid).normalized() * 0.03, r * 1.0, r * lip, sides, c.lightened(0.1), c.lightened(0.2))
	return k.done(true)


## A sea urchin: a dark ball of spines.
static func _urchin(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(0.25)
	k.split = bool(P.get("_split", false))
	var body := _f(P, "urchin_body", 1.0)
	var flat := _f(P, "urchin_flatten", 1.0)
	var cy := 0.1 * _f(P, "urchin_lift", 1.0)
	k.lump(rng, Vector3(0, cy, 0), Vector3(0.12 * body, 0.09 * body * flat, 0.12 * body), col, 5)
	var n := _i(P, "urchin_spines", 18)
	k.part("spines", "", Vector3(0, cy + 0.09 * body * flat, 0))   # (its spines - a run of them, one part: on its shell)
	var cover := 1.3 * _f(P, "urchin_cover", 1.0)
	var turn := 2.39996 + _f(P, "urchin_whorl", 0.0) * 0.6
	for i in n:
		var y := 1.0 - (i + 0.5) / float(n) * cover
		var rr := sqrt(maxf(1.0 - y * y, 0.0))
		var a := i * turn
		var d := Vector3(cos(a) * rr, y, sin(a) * rr).normalized()
		if d.y < -0.3:
			continue
		var base := Vector3(0, cy, 0) + d * (0.09 * body) * (Vector3(1.0, flat, 1.0) if flat != 1.0 else Vector3.ONE)
		k.tube(base, base + d * (rng.randf_range(0.12, 0.2) * _f(P, "urchin_spine_length", 1.0)), 0.012 * _f(P, "urchin_spine_girth", 1.0), 0.0, _i(P, "urchin_spine_sides", 3), col, col.lightened(0.25))
	return k.done(true)


## A fish, a metre long (scaled): a lofted body, nose to -z, darker back,
## pale belly, a stripe along its flank, a forked tail, fins, eyes.
static func _fish(rng: RandomNumberGenerator, back: Color, belly: Color, stripe: Color, deep: float, striped: bool, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.0)
	k.split = bool(P.get("_split", false))
	k.flex = 1.0   # (the body: silvery)
	deep *= _f(P, "fish_depth", 1.0)
	var girth := _f(P, "fish_girth", 1.0)
	var band := 0.28 * _f(P, "fish_stripe", 1.0)
	var zs := [-0.5, -0.45, -0.36, -0.22, -0.05, 0.12, 0.25, 0.33]
	var rs := [0.0, 0.04, 0.07, 0.085, 0.082, 0.062, 0.035, 0.016]
	if girth != 1.0:
		rs = rs.map(func(x: float) -> float: return x * girth)
	var n := _i(P, "fish_sides", 8)
	var rings: Array = []
	var cols: Array = []
	for j in zs.size():
		var row: Array = []
		var crow: Array = []
		for i in n:
			var a := TAU * i / n
			var s := sin(a)
			row.append(Vector3(cos(a) * rs[j], s * rs[j] * deep, zs[j]))
			var c: Color = belly.lerp(back, smoothstep(-0.3, 0.5, s))
			if striped and absf(s) < band and j > 1 and j < 6:
				c = c.lerp(stripe, 0.75)
			crow.append(c)
		rings.append(row)
		cols.append(crow)
	for j in zs.size() - 1:
		for i in n:
			var i2 := (i + 1) % n
			var out: Vector3 = (rings[j][i] + rings[j + 1][i2]) * 0.5 - Vector3(0, 0, (zs[j] + zs[j + 1]) * 0.5)
			k.tri(rings[j][i], rings[j][i2], rings[j + 1][i2], out, cols[j][i], cols[j][i2], cols[j + 1][i2])
			k.tri(rings[j][i], rings[j + 1][i2], rings[j + 1][i], out, cols[j][i], cols[j + 1][i2], cols[j + 1][i])
	k.flex = 0.0   # (fins: membranes - each a fan round its edge)
	k.made = 1.0
	var fin := back.darkened(0.15)
	var tailc := fin.lerp(stripe, 0.4 if striped else 0.1)
	var t0 := Vector3(0, 0, 0.31)
	var tl := _f(P, "fish_tail", 1.0)
	k.part("tail", "", t0, Vector3.BACK, Vector3.UP)
	for s: float in [1.0, -1.0]:   # (its two lobes: a fork, each edge bowed)
		k.fan(t0, [_sc(t0, Vector3(0, s * 0.07 * deep, 0.4), tl), _sc(t0, Vector3(0, s * 0.125 * deep, 0.47), tl), _sc(t0, Vector3(0, s * 0.16 * deep, 0.54), tl),
			_sc(t0, Vector3(0, s * 0.1 * deep, 0.5), tl), _sc(t0, Vector3(0, s * 0.045 * deep, 0.455), tl), _sc(t0, Vector3(0, 0.0, 0.43), tl)], Vector3.RIGHT, fin, tailc)
	var ry := 0.085 * deep * (girth if girth != 1.0 else 1.0)
	var dh := 0.08 * deep * _f(P, "fish_dorsal", 1.0)
	k.part("dorsal", "", Vector3(0, ry * 0.95, -0.02), Vector3.UP)
	k.fan(Vector3(0, ry * 0.9, -0.02), [Vector3(0, ry * 0.95, -0.17), Vector3(0, ry + dh * 0.8, -0.1), Vector3(0, ry + dh, -0.02), Vector3(0, ry + dh * 0.6, 0.07), Vector3(0, ry * 0.8, 0.13)], Vector3.RIGHT, fin, tailc)
	var bh := 0.04 * deep * _f(P, "fish_belly_fin", 1.0)
	k.part("belly_fin", "", Vector3(0, -ry * 0.9, 0.1), Vector3.DOWN)
	k.fan(Vector3(0, -ry * 0.8, 0.08), [Vector3(0, -ry * 0.9, 0.02), Vector3(0, -ry - bh * 0.8, 0.07), Vector3(0, -ry - bh, 0.13), Vector3(0, -ry * 0.6, 0.19)], Vector3.RIGHT, fin, fin)
	var pf := _f(P, "fish_pectoral", 1.0)
	for s: float in [-1.0, 1.0]:
		var p0 := Vector3(s * 0.07, -0.02, -0.2)
		var lr := "l" if s < 0.0 else "r"
		k.part("fin_" + lr, "", p0, Vector3(s, 0, 0), Vector3.UP)
		k.fan(p0, [_sc(p0, Vector3(s * 0.11, -0.02, -0.14), pf), _sc(p0, Vector3(s * 0.16, -0.05, -0.085), pf), _sc(p0, Vector3(s * 0.13, -0.065, -0.07), pf), _sc(p0, Vector3(s * 0.075, -0.045, -0.1), pf)], Vector3.UP, fin, tailc)
		k.part("eye_" + lr, "", Vector3(s * 0.042, 0.022 * deep, -0.4), Vector3(s, 0, 0), Vector3.UP)
		k.eye(rng, Vector3(s * 0.04, 0.022 * deep, -0.4), 0.019 * _f(P, "fish_eyes", 1.0), Color(0.82, 0.74, 0.46))
	k.made = 0.0
	return _stretched(k.done(true), _f(P, "fish_length", 1.0))


## Point `b` moved from `a` as `k` x as far (1: just as it was).
static func _sc(a: Vector3, b: Vector3, k: float) -> Vector3:
	return b if k == 1.0 else a + (b - a) * k


## Mesh arrays stretched along z by `k` (nose to tail; 1: as they were).
static func _stretched(arr: Array, k: float) -> Array:
	if k == 1.0:
		return arr
	if arr.size() > Mesh.ARRAY_MAX and arr[Mesh.ARRAY_MAX] is Dictionary:   # (its pieces' joints stretched with it)
		for j: Array in arr[Mesh.ARRAY_MAX]["joints"]:
			if not j.is_empty():
				j[1] = Vector3(j[1].x, j[1].y, j[1].z * k)
	var vs := PackedVector3Array(arr[Mesh.ARRAY_VERTEX])
	var ns: Variant = arr[Mesh.ARRAY_NORMAL]
	for i in vs.size():
		vs[i].z *= k
	arr[Mesh.ARRAY_VERTEX] = vs
	if ns is PackedVector3Array:
		var nn := PackedVector3Array(ns)
		for i in nn.size():
			nn[i] = Vector3(nn[i].x, nn[i].y, nn[i].z / k).normalized()
		arr[Mesh.ARRAY_NORMAL] = nn
	return arr


## A ray: a broad flat diamond of wings (span x -1..1, swept back), a pale
## belly, spots on its back, a long thin tail, its eyes on top.
static func _ray(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.0)
	k.split = bool(P.get("_split", false))
	var nu := _i(P, "ray_segments", 16)
	var ns := 6
	var belly := Color(0.85, 0.84, 0.8)
	var spots := rng.randf() < 0.7
	match _i(P, "ray_spots", 0):
		1: spots = false
		2: spots = true
	var span := _f(P, "ray_span", 1.0)
	var chord_k := _f(P, "ray_chord", 1.0)
	var sweep := 0.42 * _f(P, "ray_sweep", 1.0)
	var thick := 0.1 * _f(P, "ray_thickness", 1.0)
	var tip := 0.75 * _f(P, "ray_tip", 1.0)
	for side: float in [1.0, -1.0]:   # (top, bottom)
		var grid: Array = []
		var cg: Array = []
		for i in nu + 1:
			var u := -1.0 + 2.0 * i / nu
			var au := absf(u)
			var chord := (1.15 * pow(1.0 - au, tip) + 0.04) * chord_k
			var lead := -0.5 + sweep * au
			var row: Array = []
			var crow: Array = []
			for j in ns + 1:
				var s := float(j) / ns
				var th := thick * pow(1.0 - au, 1.5) * sin(PI * s)
				var p := Vector3(u * span, side * th * (1.0 if side > 0 else 0.55), lead + chord * s)
				row.append(p)
				crow.append(col if side > 0 else belly)   # (its spots: the shader's - soft, round)
			grid.append(row)
			cg.append(crow)
		var out := Vector3.UP * side
		k.made = 3.0 if spots and side > 0 else 0.0
		for i in nu:
			for j in ns:
				k.tri(grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], out, cg[i][j], cg[i + 1][j], cg[i + 1][j + 1])
				k.tri(grid[i][j], grid[i + 1][j + 1], grid[i][j + 1], out, cg[i][j], cg[i + 1][j + 1], cg[i][j + 1])
	var tl := _f(P, "ray_tail", 1.0)
	var tg := _f(P, "ray_tail_girth", 1.0)
	var root := Vector3(0, 0, 0.6) if chord_k == 1.0 else Vector3(0, 0, -0.5 + 1.1 * chord_k)   # (the tail from the body's back edge)
	var end := Vector3(0, 0.0, 1.9) if tl == 1.0 and chord_k == 1.0 else root + Vector3(0, 0, 1.3 * tl)
	k.made = 0.0
	k.part("tail", "", root, Vector3.BACK, Vector3.UP)
	k.tube(root, end, 0.03 * tg, 0.004 * tg, 4, col, col.darkened(0.3))
	var hn := _f(P, "ray_horns", 1.0)
	for s: float in [-1.0, 1.0]:
		var side := "l" if s < 0.0 else "r"
		k.part("eye_" + side, "", Vector3(s * 0.12, 0.07, -0.32), Vector3.UP)
		k.eye(rng, Vector3(s * 0.12, 0.066, -0.32), 0.03 * _f(P, "ray_eyes", 1.0), Color(0.5, 0.4, 0.16))
		var h0 := Vector3(s * 0.08, 0.0, -0.46)
		k.part("horn_" + side, "", h0, Vector3.FORWARD, Vector3.UP)   # (the fins either side of its mouth)
		k.made = 1.0
		k.fan(h0, [_sc(h0, Vector3(s * 0.11, -0.005, -0.56), hn), _sc(h0, Vector3(s * 0.16, -0.01, -0.62), hn), _sc(h0, Vector3(s * 0.2, -0.005, -0.54), hn), _sc(h0, Vector3(s * 0.2, 0.0, -0.42), hn)], Vector3.UP, col, col.darkened(0.2))
		k.made = 0.0
	return k.done(true)


## An eel (or a sea serpent, the big ones): a long body, a metre (scaled),
## head at -z, mottled, a fin ribbon down its back.
static func _eel(rng: RandomNumberGenerator, col: Color, belly: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.0)
	k.split = bool(P.get("_split", false))
	var n := _i(P, "eel_segments", 28)
	var sides := _i(P, "eel_sides", 7)
	var girth := _f(P, "eel_girth", 1.0)
	var tall := 1.15 * _f(P, "eel_flatten", 1.0)
	var swell := 0.25 * _f(P, "eel_swell", 1.0)
	var taper := 0.9 * _f(P, "eel_taper", 1.0)
	var spot := 0.8 if _f(P, "eel_spots", 1.0) == 1.0 else 1.0 - 0.2 * _f(P, "eel_spots", 1.0)
	var rings: Array = []
	var cols: Array = []
	k.made = 3.0 + clampf(1.0 - spot, 0.0, 1.0) * 2.5 * 0.5   # (its flecks: the shader's - as thick as its spots say)
	for j in n + 1:
		var f := float(j) / n
		var z := -0.5 + f
		var r := 0.032 * girth * (0.75 + swell * sin(minf(f * 6.0, PI * 0.5))) * (1.0 - pow(f, 2.2) * taper)
		if f < 0.06:   # (its snout: rounded)
			r *= sqrt(f / 0.06) * 0.8 + 0.2
		var row: Array = []
		var crow: Array = []
		for i in sides:
			var a := TAU * i / sides
			row.append(Vector3(cos(a) * r, sin(a) * r * tall, z))
			crow.append(belly.lerp(col, smoothstep(-0.4, 0.3, sin(a))))
		rings.append(row)
		cols.append(crow)
	for j in n:
		for i in sides:
			var i2 := (i + 1) % sides
			var out: Vector3 = (rings[j][i] + rings[j + 1][i2]) * 0.5 - Vector3(0, 0, -0.5 + (j + 0.5) / n)
			k.tri(rings[j][i], rings[j][i2], rings[j + 1][i2], out, cols[j][i], cols[j][i2], cols[j + 1][i2])
			k.tri(rings[j][i], rings[j + 1][i2], rings[j + 1][i], out, cols[j][i], cols[j + 1][i2], cols[j + 1][i])
	var fin: Array = []
	var ws: Array = []
	var back := girth * _f(P, "eel_flatten", 1.0)   # (the fin rides its back: as tall as the body is)
	for j in range(4, n + 1, 3 if n == 28 else maxi(1, int(round(3.0 * n / 28.0)))):
		var f := float(j) / n
		fin.append(Vector3(0, (0.03 * (1.0 - f * 0.8) + 0.006) * back, -0.5 + f))
		ws.append(0.0)
	# (the fin: a ribbon standing up - its "width" upward)
	var hgt := 0.014 * _f(P, "eel_fin", 1.0)
	if not fin.is_empty():
		k.part("fin", "", fin[0], Vector3.UP)
	k.made = 1.0
	for j in fin.size() - 1:
		var a: Vector3 = fin[j]
		var b: Vector3 = fin[j + 1]
		k.quad(a, a + Vector3(0, hgt, 0), b + Vector3(0, hgt, 0), b, Vector3.RIGHT, col.darkened(0.2), col.lightened(0.1))
	for s: float in [-1.0, 1.0]:
		k.part("eye_" + ("l" if s < 0.0 else "r"), "", Vector3(s * 0.02 * girth, 0.016 * back, -0.475), Vector3(s, 0, 0), Vector3.UP)
		k.eye(rng, Vector3(s * 0.0185 * girth, 0.015 * back, -0.468), 0.0065 * _f(P, "eel_eyes", 1.0), Color(0.85, 0.75, 0.2))
	k.made = 0.0
	return k.done(true)


## A jellyfish (unit, scaled): a domed bell open beneath (UV.x 0), trailing
## tentacles and frilled arms (UV.x 1); its glow is the shader's.
static func _jelly(rng: RandomNumberGenerator, col: Color, P: Dictionary = {}) -> Array:
	var k := Kit.new(1.0)
	k.split = bool(P.get("_split", false))
	var sides := _i(P, "jelly_sides", 14)
	var rows := 5
	var bw := _f(P, "jelly_bell_width", 1.0)
	var bh := 0.75 * _f(P, "jelly_bell_height", 1.0)
	var frill := 0.06 * _f(P, "jelly_frill", 0.0)
	var flare := 0.1 * _f(P, "jelly_flare", 1.0)
	var pts: Array = []
	for j in rows + 1:
		var th := (PI * 0.5) * j / rows
		var row: Array = []
		for i in sides:
			var a := TAU * i / sides
			var r := sin(th) * (1.0 + 0.06 * sin(a * 7.0) * float(j) / rows + frill * cos(a * 7.0) * float(j) / rows) * bw
			row.append(Vector3(cos(a) * r, cos(th) * bh - flare * pow(float(j) / rows, 3.0), sin(a) * r))
		pts.append(row)
	for j in rows:
		for i in sides:
			var i2 := (i + 1) % sides
			var out: Vector3 = (pts[j][i] + pts[j + 1][i2]) * 0.5
			var c0 := col.lightened(0.3 * (1.0 - float(j) / rows))
			var c1 := col.lightened(0.3 * (1.0 - float(j + 1) / rows))
			k.tri(pts[j][i], pts[j][i2], pts[j + 1][i2], out, c0, c0, c1)
			k.tri(pts[j][i], pts[j + 1][i2], pts[j + 1][i], out, c0, c1, c1)
	k.flex = 1.0
	var nt := _i(P, "jelly_tentacles", 10)
	for i in nt:
		var a := TAU * (i + 0.5) / float(nt)
		var top := Vector3(cos(a) * 0.92 * bw, -0.08, sin(a) * 0.92 * bw)
		var len := rng.randf_range(1.6, 2.8) * _f(P, "jelly_tentacle_length", 1.0)
		var pts2: Array = []
		for j in 6:
			pts2.append(top + Vector3(0, -len * j / 5.0, 0) - Vector3(cos(a), 0, sin(a)) * 0.15 * j / 5.0)
		k.part("tentacle%d" % i, "", top, Vector3.DOWN, Vector3(cos(a), 0, sin(a)))
		k.ribbon(pts2, [0.025, 0.02, 0.016, 0.012, 0.008, 0.002], Vector3(-sin(a), 0, cos(a)), col, col.darkened(0.3))
	var na := _i(P, "jelly_arms", 4)
	var al := 1.1 * _f(P, "jelly_arm_length", 1.0)
	var aw := 0.09 * _f(P, "jelly_arm_width", 1.0)
	for i in na:
		var a := TAU * i / float(na) + 0.4
		var pts3: Array = []
		var ws: Array = []
		for j in 6:
			var f := j / 5.0
			pts3.append(Vector3(cos(a) * 0.12, -0.05 - al * f, sin(a) * 0.12) + Vector3(sin(f * 9.0 + a) * 0.06, 0, cos(f * 7.0 + a) * 0.06))
			ws.append(aw * (1.0 - f * 0.6))
		k.part("arm%d" % i, "", pts3[0], Vector3.DOWN, Vector3(cos(a), 0, sin(a)))
		k.ribbon(pts3, ws, Vector3(-sin(a), 0, cos(a)), col.lightened(0.25), col)
	return k.done(true)
