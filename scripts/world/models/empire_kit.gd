class_name EmpireKit
extends RefCounted
## The empires' looks for ships, stations and their insides, as parts merged
## into one mesh a model (shaders/world/empire.gdshader: each face's zone -
## paint, metal, lamp, screen, leather, cloth, the roundel, the banner, the
## frieze - in its vertex colour). An empire is a material: its colours, its
## emblem (the Minoan triskelion and bull, Athens' owl, Sparta's lambda,
## Mycenae's rosette, Ionia's lyre, the Cyclades' spiral, the Sea Peoples'
## skull) and its frieze - LOOKS, from the reference sheets
## (external/images/<empire>_ships_1.png, _spacestations_1.png).
## A Mesher collects faces (armoured lofts of chamfered sections, lathed
## nacelles, boxes, discs, slabs cut to an outline, flat decals) and commits
## them once; the materials are shared (`mat`: the hull, outside / inside, a
## station's; `glass`; `zone_mat` for other builders' meshes). Builds are
## plain data: worker threads make them.

## What a SCREEN shows: a picture of assets/textures/screens.png (tools/screen_sheet.gd), by the vertex colour's green channel
## (a panel's `g`) or its blue one (a Mesher's `tone` while a disc or a box is added). 0: plain lit glass, still water.
enum SCR { NONE, MARKET, OUTFITTING, SHIPYARD, DESIGNER, REPUTATION, MISSIONS, WORKSHOP, SALVAGE, FLOWS, LOG, STAR_MAP, KEYS, BOARD, RADAR, SYSTEMS }

static func scr(what: int) -> float:
	return what / 15.0


## The displays' sheet, given to the shader itself (every material's).
static func screens_on(s: Shader) -> void:
	if s.get_default_texture_parameter("screens") == null:
		s.set_default_texture_parameter("screens", load("res://assets/textures/screens.png"))


enum { MAIN, ACCENT, IRON, STEEL, LAMP, SCREEN, ROUNDEL, BANNER, LEATHER, CLOTH, LEAVES, HAZARD, FRIEZE, GOLD, ACCENT2, WOOD }

## A lamp's colour (a Mesher's `tone` while its faces are added - the vertex colour's blue): the empire's own,
## a port light (red), a starboard one (green), white, an engine's blue; its green channel > 0: it flashes
## (a beacon - the value its place in the beat).
const LAMP_OWN := 0.0
const LAMP_RED := 0.25
const LAMP_GREEN := 0.5
const LAMP_WHITE := 0.75
const LAMP_BLUE := 1.0

const SHADER := preload("res://shaders/world/empire.gdshader")
const NATIVE := preload("res://scripts/core/native.gd")
## An empire's look: its colours (main, accent, second accent, iron, steel,
## gold, lamps), its emblem and frieze (the shader's numbers) and their
## colours (ground, ink), how worn its paint is, masonry (blocks) or veined
## marble, the seams' spacing on a ship (m).
const LOOKS := {
	"minoa": {"main": Color(0.80, 0.74, 0.62), "accent": Color(0.46, 0.08, 0.06), "accent2": Color(0.10, 0.36, 0.42), "iron": Color(0.20, 0.20, 0.21),
		"steel": Color(0.62, 0.61, 0.60), "gold": Color(0.83, 0.62, 0.22), "lamp": Color(1.0, 0.58, 0.2), "emblem": 0, "frieze": 0,
		"e_ground": Color(0.46, 0.08, 0.06), "e_ink": Color(0.80, 0.74, 0.62), "f_ground": Color(0.80, 0.74, 0.62), "f_ink": Color(0.46, 0.08, 0.06),
		"wear": 1.0, "blocks": 0.0, "marble": 0.0, "panel": 2.2},
	"athens": {"main": Color(0.86, 0.83, 0.74), "accent": Color(0.07, 0.13, 0.38), "accent2": Color(0.16, 0.30, 0.62), "iron": Color(0.16, 0.18, 0.24),
		"steel": Color(0.70, 0.70, 0.72), "gold": Color(0.86, 0.66, 0.24), "lamp": Color(0.35, 0.85, 1.0), "emblem": 1, "frieze": 1,
		"e_ground": Color(0.88, 0.84, 0.72), "e_ink": Color(0.07, 0.12, 0.32), "f_ground": Color(0.07, 0.13, 0.38), "f_ink": Color(0.9, 0.86, 0.76),
		"wear": 0.5, "blocks": 0.0, "marble": 0.5, "panel": 2.0},
	"sparta": {"main": Color(0.76, 0.66, 0.50), "accent": Color(0.50, 0.06, 0.05), "accent2": Color(0.30, 0.05, 0.04), "iron": Color(0.15, 0.15, 0.16),
		"steel": Color(0.5, 0.5, 0.5), "gold": Color(0.85, 0.62, 0.2), "lamp": Color(1.0, 0.5, 0.12), "emblem": 2, "frieze": 1,
		"e_ground": Color(0.50, 0.06, 0.05), "e_ink": Color(0.88, 0.66, 0.22), "f_ground": Color(0.50, 0.06, 0.05), "f_ink": Color(0.88, 0.66, 0.22),
		"wear": 1.1, "blocks": 0.0, "marble": 0.0, "panel": 2.4},
	"mycenae": {"main": Color(0.56, 0.50, 0.42), "accent": Color(0.50, 0.13, 0.08), "accent2": Color(0.12, 0.2, 0.45), "iron": Color(0.2, 0.18, 0.16),
		"steel": Color(0.55, 0.5, 0.42), "gold": Color(0.9, 0.68, 0.22), "lamp": Color(1.0, 0.6, 0.2), "emblem": 3, "frieze": 3,
		"e_ground": Color(0.50, 0.13, 0.08), "e_ink": Color(0.92, 0.7, 0.24), "f_ground": Color(0.12, 0.2, 0.45), "f_ink": Color(0.92, 0.7, 0.24),
		"wear": 0.8, "blocks": 1.0, "marble": 0.0, "panel": 2.8},
	"ionia": {"main": Color(0.88, 0.85, 0.76), "accent": Color(0.10, 0.20, 0.62), "accent2": Color(0.36, 0.22, 0.6), "iron": Color(0.14, 0.17, 0.26),
		"steel": Color(0.72, 0.72, 0.75), "gold": Color(0.88, 0.7, 0.28), "lamp": Color(0.3, 0.62, 1.0), "emblem": 4, "frieze": 1,
		"e_ground": Color(0.10, 0.20, 0.62), "e_ink": Color(0.9, 0.72, 0.3), "f_ground": Color(0.10, 0.20, 0.62), "f_ink": Color(0.9, 0.86, 0.76),
		"wear": 0.45, "blocks": 0.0, "marble": 0.6, "panel": 2.0},
	"cyclades": {"main": Color(0.90, 0.88, 0.84), "accent": Color(0.14, 0.36, 0.66), "accent2": Color(0.66, 0.27, 0.16), "iron": Color(0.22, 0.25, 0.28),
		"steel": Color(0.75, 0.76, 0.78), "gold": Color(0.75, 0.6, 0.4), "lamp": Color(0.2, 0.95, 0.85), "emblem": 5, "frieze": 4,
		"e_ground": Color(0.92, 0.9, 0.86), "e_ink": Color(0.66, 0.27, 0.16), "f_ground": Color(0.92, 0.9, 0.86), "f_ink": Color(0.14, 0.36, 0.66),
		"wear": 0.3, "blocks": 0.0, "marble": 1.0, "panel": 3.2},
	"pirates": {"main": Color(0.27, 0.27, 0.31), "accent": Color(0.62, 0.08, 0.06), "accent2": Color(0.80, 0.74, 0.60), "iron": Color(0.12, 0.12, 0.14),
		"steel": Color(0.45, 0.45, 0.48), "gold": Color(0.8, 0.72, 0.56), "lamp": Color(1.0, 0.45, 0.1), "emblem": 6, "frieze": 5,
		"e_ground": Color(0.62, 0.08, 0.06), "e_ink": Color(0.85, 0.8, 0.66), "f_ground": Color(0.14, 0.14, 0.16), "f_ink": Color(0.85, 0.8, 0.66),
		"wear": 1.5, "blocks": 0.0, "marble": 0.0, "panel": 1.8},
	"": {"main": Color(0.70, 0.71, 0.73), "accent": Color(0.82, 0.42, 0.12), "accent2": Color(0.2, 0.3, 0.4), "iron": Color(0.2, 0.2, 0.22),
		"steel": Color(0.6, 0.6, 0.62), "gold": Color(0.7, 0.6, 0.4), "lamp": Color(1.0, 0.85, 0.6), "emblem": 7, "frieze": 1,
		"e_ground": Color(0.82, 0.42, 0.12), "e_ink": Color(0.9, 0.9, 0.9), "f_ground": Color(0.2, 0.2, 0.22), "f_ink": Color(0.82, 0.42, 0.12),
		"wear": 1.0, "blocks": 0.0, "marble": 0.0, "panel": 2.2}}
static var _mats := {}

## The look board's properties (AssetProps - Morpheas's Properties tab), each at a default that is the look as the game
## has it: the empire's material as the board wears it (its colours, its marks, its wear - a material of the board's
## own: the game's shared ones untouched) and the whole board.
const PROPS := [
	["Colours", [
		["main_hue", 0.0, -0.5, 0.5, "The main paint's colour turned round the colour wheel (a whole turn is 1)."],
		["main_value", 1.0, 0.3, 1.6, "How light the main paint is (x its own)."],
		["accent_hue", 0.0, -0.5, 0.5, "The accent's colour turned round the colour wheel."],
		["accent_value", 1.0, 0.3, 1.6, "How light the accent is (x its own)."],
		["second_hue", 0.0, -0.5, 0.5, "The second accent's colour turned round the colour wheel."],
		["metal_value", 1.0, 0.3, 2.0, "How light the bare iron and the steel are (x their own)."],
		["gold_value", 1.0, 0.3, 1.6, "How light the gilding is (x its own)."],
		["lamp_hue", 0.0, -0.5, 0.5, "The lamps' own colour turned round the colour wheel."],
	]],
	["Marks", [
		["emblem_design", 0, ["the empire's own", "the triskelion and bull", "the owl", "the lambda", "the rosette", "the lyre",
			"the spiral", "the skull", "the independents' mark"], "The emblem its roundels bear: its own or another empire's."],
		["frieze_design", 0, ["the empire's own", "the running wave", "the meander", "the lambdas", "the rosettes", "the spirals",
			"the raiders' band"], "The pattern its friezes run: its own or another empire's."],
		["emblem_ink_hue", 0.0, -0.5, 0.5, "The emblem's ink turned round the colour wheel."],
		["frieze_ink_hue", 0.0, -0.5, 0.5, "The frieze's ink turned round the colour wheel."],
		["flood", 0.0, 0.0, 1.0, "Its emblems, friezes and banners floodlit: bright on their unlit sides too."],
	]],
	["Wear", [
		["wear", 1.0, 0.0, 3.0, "How worn its paint is: grime, streaks, chips to the bare metal (x its own)."],
		["stone_blocks", 0.0, 0.0, 1.0, "Masonry in its paint (added to its own): each block a tone of its own, deep joints."],
		["marble", 0.0, 0.0, 1.0, "Veined marble in its paint (added to its own)."],
		["seam_spacing", 1.0, 0.3, 3.0, "The room between its plates' seams (x its own)."],
		["sway", 0.0, 0.0, 2.0, "How far its banners sway at their foot (m, added to their own)."],
		["glow", 1.0, 0.0, 3.0, "How bright its lamps and screens glow (x their own)."],
	]],
	["Whole board", [
		["board_scale", 1.0, 0.25, 3.0, "The whole board's size: the wall, everything on it and before it (x its own)."],
		["board_turn", 0.0, -180.0, 180.0, "The whole board turned round (degrees)."],
	]],
]

## The swatches on the wall, one a zone (each its own part: "swatches#<name>").
const SWATCHES := ["main", "accent", "second", "iron", "steel", "gold", "lamp", "screen", "leather", "cloth", "wood", "hazard"]

## The board's parts (AssetParts): the wall (its frieze painted along its top), the swatches on it, the roundel, the
## banner, the armoured loft before it and the crates.
const PARTS := [
	["board", "Wall", "Look boards", [
		["Wall", [
			["board_width", 1.0, 0.3, 2.0, "The wall's width (x its own): the swatches keep their places."],
			["board_height", 1.0, 0.3, 2.0, "The wall's height (x its own), its foot on the floor."],
			["board_depth", 1.0, 0.2, 4.0, "The wall's thickness (x its own), its face where it was."],
			["board_lift", 0.0, -2.0, 4.0, "The wall raised off the floor (m), everything on it with it."],
			["board_shift", 0.0, -6.0, 6.0, "The wall moved sideways (m), everything on it with it."],
			["board_lean", 0.0, -30.0, 30.0, "The wall leaning back (degrees, about its foot), everything on it with it."],
			["board_zone", 0, ["iron", "steel", "the main paint", "wood", "the accent"], "What the wall itself is made of or painted in."],
			["board_feet", 0, 0, 6, "Stands under the wall's foot, holding it up."],
			["board_trim", 0, ["none", "gold", "steel"], "A raised border round the wall's face."],
		]],
		["Frieze", [
			["frieze_height", 1.0, 0.3, 3.0, "The frieze's height (x its own)."],
			["frieze_width", 1.0, 0.2, 1.2, "The frieze's length along the wall (x its own)."],
			["frieze_lift", 0.0, -5.0, 0.3, "The frieze moved down the wall from its top (m, under 0)."],
			["frieze_out", 0.0, 0.0, 0.3, "The frieze stood off the wall's face (m)."],
			["frieze_repeats", 40, 1, 40, "How many times its pattern repeats along it."],
			["frieze_zone", 0, ["the frieze", "the hazard band", "gold", "the accent"], "What runs along the wall's top: the empire's frieze or a plain band."],
			["frieze_foot", 0, ["none", "a second along its foot"], "A second frieze along the wall's foot."],
		]],
	]],
	["swatches", "Swatches", "Look swatches", [
		["Size", [
			["swatch_width", 1.0, 0.2, 1.1, "Each swatch's width (x its own)."],
			["swatch_height", 1.0, 0.2, 2.0, "Each swatch's height (x its own)."],
			["swatch_spacing", 1.0, 0.5, 1.5, "The room between the swatches (x its own)."],
			["swatch_count", 12, 1, 12, "How many of the zones are shown, from the first."],
			["swatch_raise", 0.0, 0.0, 0.3, "Each swatch a block standing off the wall (m deep), not flat paint."],
		]],
		["Placing", [
			["swatch_lift", 0.0, -0.6, 4.0, "The row of swatches raised up the wall (m)."],
			["swatch_out", 0.0, 0.0, 0.3, "The swatches stood off the wall's face (m)."],
			["swatch_tilt", 0.0, -45.0, 45.0, "Each swatch tilted on its middle, its top out (degrees)."],
			["swatch_turn", 0.0, -45.0, 45.0, "Each swatch turned on the wall's face (degrees)."],
			["swatch_arc", 0.0, -1.5, 1.5, "The row bowed: its ends raised (over 0) or dropped (m)."],
			["swatch_step", 0.0, -0.3, 0.3, "Each swatch higher than the last (m): a stair."],
			["swatch_order", 0, ["as listed", "reversed", "shuffled"], "The order of the zones along the row."],
		]],
		["Finish", [
			["swatch_frame", 0, ["none", "steel", "gold", "iron"], "A frame round each swatch."],
			["swatch_flash", 0.0, 0.0, 1.0, "The lamp swatch a beacon, flashing (its place in the beat; 0 steady)."],
			["swatch_tone", 0, ["the empire's own", "red", "green", "white", "blue"], "The lamp swatch's light: the empire's own or a ship's light."],
		]],
	], SWATCHES],
	["emblem", "Roundel", "Look emblems", [
		["Disc", [
			["emblem_size", 1.0, 0.3, 2.5, "The roundel's radius (x its own)."],
			["emblem_segments", 40, 6, 96, "The edges round it: fewer for a faceted shield."],
			["emblem_squash", 1.0, 0.4, 2.0, "Its height against its width (1 round)."],
			["emblem_boss", 0.0, -0.3, 0.3, "Its middle raised into a boss (over 0) or dished in (x its radius)."],
			["emblem_hole", 0.0, 0.0, 0.8, "A hole through its middle (its share of the radius): a ring."],
			["emblem_sunburst", 0, ["whole", "a sunburst"], "Whole, or every second wedge left out: rays."],
			["emblem_zone", 0, ["the emblem", "gold", "the accent", "the banner's"], "What it shows: the empire's emblem or plain paint."],
		]],
		["Placing", [
			["emblem_x", 0.0, -4.0, 8.0, "The roundel moved along the wall (m)."],
			["emblem_y", 0.0, -2.0, 2.4, "The roundel moved up or down the wall (m)."],
			["emblem_out", 0.0, 0.0, 0.5, "The roundel stood off the wall's face (m)."],
			["emblem_tilt", 0.0, -60.0, 60.0, "The roundel tilted, its top out (degrees)."],
			["emblem_turn", 0.0, -60.0, 60.0, "The roundel turned to one side (degrees)."],
			["emblem_spin", 0.0, -180.0, 180.0, "The roundel turned on its own face (degrees)."],
		]],
		["Mounting", [
			["emblem_rim", 0.0, 0.0, 0.4, "A gold rim round it (m wide; 0 none)."],
			["emblem_backing", 0, ["none", "a square plate", "a diamond plate"], "A steel plate behind it."],
		]],
	]],
	["banner", "Banner", "Look banners", [
		["Cloth", [
			["banner_width", 1.0, 0.3, 2.5, "The banner's width (x its own)."],
			["banner_length", 1.0, 0.3, 2.5, "How far it hangs from its top (x its own)."],
			["banner_taper", 1.0, 0.2, 1.8, "Its foot's width (x its top's)."],
			["banner_tail", 0, ["square", "a swallowtail", "pointed"], "The shape of its foot."],
			["banner_folds", 0, 0, 8, "Folds down it: the cloth pleated, not flat."],
			["banner_zone", 0, ["the banner", "plain cloth", "the emblem", "the accent"], "What it shows: the empire's banner, plain cloth, its emblem or paint."],
			["banner_tassels", 0, 0, 8, "Gold tassels along its foot."],
		]],
		["Hanging", [
			["banner_x", 0.0, -8.0, 4.0, "The banner moved along the wall (m)."],
			["banner_y", 0.0, -2.0, 1.4, "The banner moved up or down the wall (m)."],
			["banner_out", 0.0, 0.0, 0.5, "The banner hung off the wall's face (m)."],
			["banner_swing", 0.0, -60.0, 60.0, "Its foot swung out from the wall about its top (degrees)."],
			["banner_turn", 0.0, -60.0, 60.0, "The banner turned to one side (degrees)."],
			["banner_spin", 0.0, -30.0, 30.0, "The banner hung aslant on the wall (degrees)."],
			["banner_rod", 0, ["none", "gold", "iron", "wood"], "A rod along its top it hangs from."],
			["banner_poles", 0, ["none", "one", "two"], "Staffs standing beside it."],
		]],
	]],
	["hull", "Armoured loft", "Look hulls", [
		["Size", [
			["hull_length", 1.0, 0.3, 3.0, "The loft's length (x its own), from its back end."],
			["hull_width", 1.0, 0.3, 3.0, "The loft's width (x its own)."],
			["hull_height", 1.0, 0.3, 3.0, "The loft's height (x its own), from the floor."],
			["hull_chamfer", 1.0, 0.0, 3.0, "Its edges' bevel (x its own): boxy (0) or cut further off."],
			["hull_tail", 1.0, 0.2, 2.0, "Its back end's breadth (x its own)."],
			["hull_waist", 1.0, 0.2, 2.0, "Its middle's breadth (x its own)."],
			["hull_nose", 1.0, 0.2, 2.0, "Its front end's breadth (x its own)."],
			["hull_sections", 3, 2, 9, "Its sections, end to end: more for a smoother run between them."],
		]],
		["Placing", [
			["hull_x", 0.0, -6.0, 6.0, "The loft moved sideways (m)."],
			["hull_y", 0.0, 0.0, 3.0, "The loft raised off the floor (m)."],
			["hull_z", 0.0, -1.0, 4.0, "The loft moved out from the wall (m)."],
			["hull_turn", 0.0, -180.0, 180.0, "The loft turned round its back end (degrees)."],
		]],
		["Paint", [
			["hull_top_zone", 0, ["the accent", "the main paint", "the second accent", "gold", "iron"], "What its top is painted in."],
			["hull_side_zone", 0, ["the main paint", "steel", "iron", "the accent"], "What its sides are painted in."],
			["hull_belly_zone", 0, ["as its sides", "iron", "steel", "the hazard band"], "What its underside is painted in."],
			["hull_caps", 0, ["both ends", "its back only", "its front only", "open"], "Which of its ends are closed."],
		]],
	]],
	["crates", "Crates", "Look crates", [
		["Crate", [
			["crate_width", 1.0, 0.3, 3.0, "Each crate's width (x its own)."],
			["crate_height", 1.0, 0.3, 3.0, "Each crate's height (x its own)."],
			["crate_depth", 1.0, 0.3, 3.0, "Each crate's depth (x its own)."],
			["crate_edges", 1.0, 0.0, 4.0, "Its steel corners' thickness (x their own)."],
			["crate_marks", 1.0, 0.0, 1.5, "The emblems on its sides (x their own size)."],
			["crate_mark_segments", 20, 4, 48, "The edges round each emblem on it."],
			["crate_mark_zone", 0, ["the emblem", "gold", "the banner's"], "What the marks on its sides show."],
		]],
		["Stack", [
			["crate_count", 2, 1, 8, "How many crates stand in the row."],
			["crate_gap", 1.0, 0.8, 3.0, "The room between them (x its own)."],
			["crate_stack", 1, 1, 4, "Crates piled on each other, the row's height."],
			["crate_red", 0, ["every second", "none", "all", "every third"], "Which crates are in the accent."],
			["crate_x", 0.0, -12.0, 4.0, "The row moved sideways (m)."],
			["crate_z", 0.0, -1.0, 4.0, "The row moved out from the wall (m)."],
			["crate_turn", 0.0, -90.0, 90.0, "Each crate turned (degrees)."],
			["crate_stagger", 0.0, -40.0, 40.0, "Every second crate turned the other way (degrees): a careless pile."],
		]],
	]],
]


## The empires' look board (Morpheas's "Empire looks" entry; any thread): a wall of panels,
## one a zone - paint, accent, iron, steel, gold, lamps, a screen, leather, cloth, wood, the
## hazard band - the frieze along its top, the roundel (its emblem) and a banner on it,
## an armoured loft and crates before it. params {props (its properties' values - AssetProps.values; none: the board
## as it is), split (each part its own arrays), kind, empire (the material's: one of its own if a property moves it)}.
## {arrays (all of it), parts [[id, arrays]...] (split), joints, material (one of its own, or null: the shared one)}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var P: Dictionary = params.get("props", {})
	var ms := {}   # (part -> its Mesher)
	var joints: Array = []
	var w := 1.6 * _f(P, "swatch_spacing", 1.0)
	var zones := [MAIN, ACCENT, ACCENT2, IRON, STEEL, GOLD, LAMP, SCREEN, LEATHER, CLOTH, WOOD, HAZARD]
	var x0 := -w * (zones.size() - 1) * 0.5
	var out := Vector3(0.37, 0.61, 1.0).normalized()   # (a mounted part's frame: aslant, a flat one has depth to shape)
	# (the wall and its frieze)
	var m := _mesher(ms, "board")
	var bh := _f(P, "board_height", 1.0)
	var bd := _f(P, "board_depth", 1.0)
	var bwid := (1.6 * zones.size() + 0.6) * _f(P, "board_width", 1.0)
	m.box(Vector3(bwid, 6.4 * bh, 0.3 * bd), Transform3D(Basis.IDENTITY, Vector3(0, 3.2 * bh, -0.25 if bd == 1.0 else -0.1 - 0.15 * bd)),
		[IRON, STEEL, MAIN, WOOD, ACCENT][int(P.get("board_zone", 0))])
	var fz: int = [FRIEZE, HAZARD, GOLD, ACCENT][int(P.get("frieze_zone", 0))]
	var fg := float(int(P.get("frieze_repeats", 40))) / 40.0
	var fr := Vector3(1.6 * zones.size() * 0.5 * _f(P, "frieze_width", 1.0), 0, 0)
	var fd := Vector3(0, -0.45 * _f(P, "frieze_height", 1.0), 0)
	var fo := -0.09 + _f(P, "frieze_out", 0.0)
	m.panel(Vector3(0, 5.6 + _f(P, "frieze_lift", 0.0), fo), fr, fd, fz, Vector3(0, 0, 1), fg)
	if int(P.get("frieze_foot", 0)) == 1:
		m.panel(Vector3(0, -fd.y + 0.1, fo), fr, fd, fz, Vector3(0, 0, 1), fg)
	if int(P.get("board_trim", 0)) > 0:
		var tz: int = [GOLD, STEEL][int(P["board_trim"]) - 1]
		var top := 6.4 * bh
		for y in [0.08, top - 0.08]:
			m.box(Vector3(bwid, 0.16, 0.08), Transform3D(Basis.IDENTITY, Vector3(0, y, -0.06)), tz)
		for x in [-bwid * 0.5 + 0.08, bwid * 0.5 - 0.08]:
			m.box(Vector3(0.16, top - 0.32, 0.08), Transform3D(Basis.IDENTITY, Vector3(x, top * 0.5, -0.06)), tz)
	for i in int(P.get("board_feet", 0)):
		var t := (i + 0.5) / float(P["board_feet"])
		m.box(Vector3(0.4, 0.3, 1.4), Transform3D(Basis.IDENTITY, Vector3(lerpf(-bwid * 0.45, bwid * 0.45, t), 0.15, -0.25)), IRON)
	# (the swatches, one a zone)
	var order := range(zones.size())
	match int(P.get("swatch_order", 0)):
		1:
			order.reverse()
		2:
			var rng := RandomNumberGenerator.new()
			rng.seed = seed
			for i in range(order.size() - 1, 0, -1):
				var j := rng.randi_range(0, i)
				var t: int = order[i]
				order[i] = order[j]
				order[j] = t
	var tone := float(int(P.get("swatch_tone", 0))) * 0.25
	var flash := _f(P, "swatch_flash", 0.0)
	for i in mini(int(P.get("swatch_count", zones.size())), zones.size()):
		var k: int = order[i]
		var id := "swatches#" + str(SWATCHES[k])
		var sm := _mesher(ms, id)
		var x := x0 + i * w
		var mid := Vector3(x, 1.2 + _f(P, "swatch_lift", 0.0) + _f(P, "swatch_arc", 0.0) * pow(x / x0, 2.0) + _f(P, "swatch_step", 0.0) * i,
			-0.09 + _f(P, "swatch_out", 0.0) + _f(P, "swatch_raise", 0.0))
		var right := Vector3(1.6 * _f(P, "swatch_spacing", 1.0) * 0.45 * _f(P, "swatch_width", 1.0), 0, 0)
		var down := Vector3(0, -1.0 * _f(P, "swatch_height", 1.0), 0)
		var facing := Vector3(0, 0, 1)
		var b := Basis.IDENTITY
		if _f(P, "swatch_turn", 0.0) != 0.0:
			b = Basis(Vector3.BACK, deg_to_rad(_f(P, "swatch_turn", 0.0)))
		if _f(P, "swatch_tilt", 0.0) != 0.0:
			b = Basis(Vector3.RIGHT, -deg_to_rad(_f(P, "swatch_tilt", 0.0))) * b
		if b != Basis.IDENTITY:
			right = b * right
			down = b * down
			facing = b * facing
		var raise := _f(P, "swatch_raise", 0.0)
		if raise > 0.0:
			sm.box(Vector3(right.length() * 2.0, down.length() * 2.0, raise), Transform3D(b, mid - facing * (raise * 0.5 + 0.005)), zones[k])
		if int(P.get("swatch_frame", 0)) > 0:
			sm.panel(mid - facing * 0.004, right * 1.12 + right.normalized() * 0.04, down * 1.06 + down.normalized() * 0.04,
				[STEEL, GOLD, IRON][int(P["swatch_frame"]) - 1], facing)
		sm.tone = tone if zones[k] == LAMP else 0.0
		sm.panel(mid, right, down, zones[k], facing, flash)
		sm.tone = 0.0
		joints.append(["board", id, Vector3(mid.x, mid.y, -0.1), out, Vector3.UP])
	# (the roundel)
	m = _mesher(ms, "emblem")
	var emid := Vector3(-2.5 + _f(P, "emblem_x", 0.0), 3.6 + _f(P, "emblem_y", 0.0), -0.08 + _f(P, "emblem_out", 0.0))
	var eb := _turned(_f(P, "emblem_tilt", 0.0), _f(P, "emblem_turn", 0.0), _f(P, "emblem_spin", 0.0))
	var en := eb * Vector3(0, 0, 1)
	var eu := eb * Vector3.UP
	var er := 1.2 * _f(P, "emblem_size", 1.0)
	var eseg := int(P.get("emblem_segments", 40))
	if int(P.get("emblem_backing", 0)) > 0:
		var bb := eb if int(P["emblem_backing"]) == 1 else eb * Basis(Vector3.BACK, PI * 0.25)
		m.panel(emid - en * 0.012, bb * Vector3(er * 1.15, 0, 0), bb * Vector3(0, -er * 1.15, 0), STEEL, en)
	if _f(P, "emblem_rim", 0.0) > 0.0:
		m.disc(emid - en * 0.006, en, eu, er + _f(P, "emblem_rim", 0.0), GOLD, eseg)
	_roundel(m, emid, en, eu, er, [ROUNDEL, GOLD, ACCENT, BANNER][int(P.get("emblem_zone", 0))], eseg, P)
	joints.append(["board", "emblem", Vector3(emid.x, emid.y, -0.1), out, Vector3.UP])
	# (the banner)
	m = _mesher(ms, "banner")
	_banner(m, P)
	var btop := Vector3(2.5 + _f(P, "banner_x", 0.0), 4.9 + _f(P, "banner_y", 0.0), -0.1)
	joints.append(["board", "banner", btop, out, Vector3.UP])
	# (the armoured loft before it)
	m = _mesher(ms, "hull")
	var hx := _loft(m, P)
	var hdir := (hx.basis * Vector3(0.2, 0.3, 1.0)).normalized()
	joints.append(["board", "hull", hx * Vector3(0, 0.7, 1.0), hdir, Vector3.UP])
	# (the crates)
	var cs := Vector3(1.2 * _f(P, "crate_width", 1.0), 0.88 * _f(P, "crate_height", 1.0), 1.3 * _f(P, "crate_depth", 1.0))
	var n := 0
	for i in int(P.get("crate_count", 2)):
		var below := ""
		for h in int(P.get("crate_stack", 1)):
			var id := "crates#%d" % n
			var at := Vector3(5.5 + _f(P, "crate_x", 0.0) + i * 1.5 * _f(P, "crate_gap", 1.0), h * cs.y, 1.6 + _f(P, "crate_z", 0.0))
			var red := false
			match int(P.get("crate_red", 0)):
				0:
					red = n % 2 == 1
				2:
					red = true
				3:
					red = n % 3 == 2
			var yaw := deg_to_rad(_f(P, "crate_turn", 0.0) + (_f(P, "crate_stagger", 0.0) if n % 2 == 1 else 0.0))
			crate(_mesher(ms, id), at, cs, red, yaw, 0.08 * _f(P, "crate_edges", 1.0), 0.32 * _f(P, "crate_marks", 1.0),
				int(P.get("crate_mark_segments", 20)), [ROUNDEL, GOLD, BANNER][int(P.get("crate_mark_zone", 0))])
			joints.append([below if below != "" else "board", id, at, Vector3(0.37, 1.0, 0.61).normalized(), Vector3.BACK])
			below = id
			n += 1
	# (what's on the wall goes where the wall goes; all of it where the board goes)
	var wall := Transform3D.IDENTITY
	if _f(P, "board_lean", 0.0) != 0.0:
		var foot := Vector3(0, 0, -0.1)
		wall = Transform3D(Basis(Vector3.RIGHT, -deg_to_rad(_f(P, "board_lean", 0.0))), foot) * Transform3D(Basis.IDENTITY, -foot)
	wall = Transform3D(Basis.IDENTITY, Vector3(_f(P, "board_shift", 0.0), _f(P, "board_lift", 0.0), 0)) * wall
	var whole := Transform3D.IDENTITY
	if _f(P, "board_scale", 1.0) != 1.0 or _f(P, "board_turn", 0.0) != 0.0:
		whole = Transform3D(Basis(Vector3.UP, deg_to_rad(_f(P, "board_turn", 0.0))).scaled(Vector3.ONE * _f(P, "board_scale", 1.0)), Vector3.ZERO)
	var parts: Array = []
	for id: String in ms:
		var a: Array = (ms[id] as Mesher).arrays()
		var on_wall := id == "board" or id == "emblem" or id == "banner" or id.begins_with("swatches")
		var xf := whole * wall if on_wall else (whole * hx if id == "hull" else whole)
		if xf != Transform3D.IDENTITY:
			_moved(a, xf)
		parts.append([id, a])
	for j: Array in joints:
		var xf := whole * wall if str(j[0]) == "board" and str(j[1]) != "hull" and not str(j[1]).begins_with("crates") else whole
		if xf != Transform3D.IDENTITY:
			j[2] = xf * (j[2] as Vector3)
			j[3] = (xf.basis * (j[3] as Vector3)).normalized()
			j[4] = (xf.basis * (j[4] as Vector3)).normalized()
	var r := {"joints": joints, "material": null}
	if bool(params.get("split", false)):
		r["parts"] = parts
	else:
		r["arrays"] = _joined(parts)
	if _paint_moved(P):
		r["material"] = make_mat(str(params.get("kind", "hull")), str(params.get("empire", "minoa")), P)
	return r


## Property `k`'s value (a float; `d` when it isn't given).
static func _f(P: Dictionary, k: String, d: float) -> float:
	return float(P.get(k, d))


## Part `id`'s Mesher (made the first time it's asked for).
static func _mesher(ms: Dictionary, id: String) -> Mesher:
	if not ms.has(id):
		ms[id] = Mesher.new()
	return ms[id]


## A turn: tilted (its top out), turned to one side, spun on its face (degrees; none: no turn).
static func _turned(tilt: float, turn: float, spin: float) -> Basis:
	var b := Basis.IDENTITY
	if spin != 0.0:
		b = Basis(Vector3.BACK, deg_to_rad(spin))
	if tilt != 0.0:
		b = Basis(Vector3.RIGHT, -deg_to_rad(tilt)) * b
	if turn != 0.0:
		b = Basis(Vector3.UP, deg_to_rad(turn)) * b
	return b


## The roundel: a disc (Mesher.disc, as it is when none of its shape's properties moved), or one squashed, bossed,
## holed or cut into rays.
static func _roundel(m: Mesher, mid: Vector3, normal: Vector3, up: Vector3, r: float, zone: int, seg: int, P: Dictionary) -> void:
	var squash := _f(P, "emblem_squash", 1.0)
	var boss := _f(P, "emblem_boss", 0.0)
	var hole := _f(P, "emblem_hole", 0.0)
	var burst := int(P.get("emblem_sunburst", 0)) == 1
	if squash == 1.0 and boss == 0.0 and hole == 0.0 and not burst:
		m.disc(mid, normal, up, r, zone, seg)
		return
	var right := up.cross(normal).normalized() * r
	var u2 := normal.cross(right).normalized() * r * squash
	var top := mid + normal * boss * r
	for i in seg:
		if burst and i % 2 == 1:
			continue
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var p0 := mid + right * cos(a0) + u2 * sin(a0)
		var p1 := mid + right * cos(a1) + u2 * sin(a1)
		var t0 := Vector2(0.5 + 0.5 * cos(a0), 0.5 - 0.5 * sin(a0))
		var t1 := Vector2(0.5 + 0.5 * cos(a1), 0.5 - 0.5 * sin(a1))
		if hole > 0.0:
			var q0 := top + (p0 - mid) * hole
			var q1 := top + (p1 - mid) * hole
			var s0 := Vector2(0.5, 0.5).lerp(t0, hole)
			var s1 := Vector2(0.5, 0.5).lerp(t1, hole)
			m.tri(q0, p0, p1, zone, mid - normal, [s0, t0, t1])
			m.tri(q0, p1, q1, zone, mid - normal, [s0, t1, s1])
		else:
			m.tri(top, p0, p1, zone, mid - normal, [Vector2(0.5, 0.5), t0, t1])


## The banner on the wall (a panel, as it is when none of its cloth's properties moved; or pleated, tapered, tailed),
## its rod, staffs and tassels.
static func _banner(m: Mesher, P: Dictionary) -> void:
	var bl := _f(P, "banner_length", 1.0)
	var mid := Vector3(2.5 + _f(P, "banner_x", 0.0), (3.6 if bl == 1.0 else 4.9 - 1.3 * bl) + _f(P, "banner_y", 0.0), -0.09 + _f(P, "banner_out", 0.0))
	var right := Vector3(0.8 * _f(P, "banner_width", 1.0), 0, 0)
	var down := Vector3(0, -1.3 * bl, 0)
	var facing := Vector3(0, 0, 1)
	var top := mid - down
	var b := _turned(_f(P, "banner_swing", 0.0), _f(P, "banner_turn", 0.0), _f(P, "banner_spin", 0.0))
	if b != Basis.IDENTITY:
		right = b * right
		down = b * down
		facing = b * facing
		mid = top + down
	var zone: int = [BANNER, CLOTH, ROUNDEL, ACCENT][int(P.get("banner_zone", 0))]
	var taper := _f(P, "banner_taper", 1.0)
	var folds := int(P.get("banner_folds", 0))
	var tail := int(P.get("banner_tail", 0))
	if folds == 0 and tail == 0 and taper == 1.0:
		m.panel(mid, right, down, zone, facing)
	else:
		var at := func(u: float, v: float, k: int) -> Vector3:
			return top + right * u * lerpf(1.0, taper, v) + down * 2.0 * v + facing * (0.08 if k % 2 == 1 else 0.0)
		var cols := folds + 1
		for c in cols:
			var u0 := -1.0 + 2.0 * c / cols
			var u1 := -1.0 + 2.0 * (c + 1) / cols
			var a: Vector3 = at.call(u0, 0.0, c)
			var bb: Vector3 = at.call(u1, 0.0, c + 1)
			var cc: Vector3 = at.call(u1, 1.0, c + 1)
			var d: Vector3 = at.call(u0, 1.0, c)
			var inner := (a + cc) * 0.5 - facing
			var s0 := (u0 + 1.0) * 0.5
			var s1 := (u1 + 1.0) * 0.5
			m.tri(a, bb, cc, zone, inner, [Vector2(s0, 0), Vector2(s1, 0), Vector2(s1, 1)])
			m.tri(a, cc, d, zone, inner, [Vector2(s0, 0), Vector2(s1, 1), Vector2(s0, 1)])
		var lf: Vector3 = at.call(-1.0, 1.0, 0)
		var rt: Vector3 = at.call(1.0, 1.0, cols)
		var cn := (lf + rt) * 0.5
		var foot := down.normalized() * 0.35 * 1.3 * bl
		if tail == 1:
			m.tri(lf, cn, lf + foot, zone, cn - facing, [Vector2(0, 1), Vector2(0.5, 1), Vector2(0, 1.3)])
			m.tri(cn, rt, rt + foot, zone, cn - facing, [Vector2(0.5, 1), Vector2(1, 1), Vector2(1, 1.3)])
		elif tail == 2:
			m.tri(lf, rt, cn + foot, zone, cn - facing, [Vector2(0, 1), Vector2(1, 1), Vector2(0.5, 1.3)])
	var tassels := int(P.get("banner_tassels", 0))
	for i in tassels:
		var u := -1.0 + 2.0 * (i + 0.5) / tassels
		var p := top + right * u * taper + down * 2.0 + down.normalized() * 0.09
		m.box(Vector3(0.07, 0.18, 0.07), Transform3D(b, p), GOLD)
	if int(P.get("banner_rod", 0)) > 0:
		m.cyl(top - right * 1.15, top + right * 1.15, 0.045, 0.045, [GOLD, IRON, WOOD][int(P["banner_rod"]) - 1], 10)
	for s in [-1.0, 1.0].slice(0, int(P.get("banner_poles", 0))):
		var p: Vector3 = top + right * (1.3 * s)
		m.cyl(Vector3(p.x, 0.0, p.z), p + Vector3(0, 0.3, 0), 0.05, 0.05, WOOD, 10)


## The armoured loft (Mesher.loft through its three sections, as they are when none of its properties moved), placed;
## its placing (the transform its mesh is moved by after - identity: none).
static func _loft(m: Mesher, P: Dictionary) -> Transform3D:
	var secs := [[1.0, 0.5, 1.1, 0.3, 0.15], [3.0, 0.9, 1.6, 0.2, 0.25], [5.0, 0.6, 1.2, 0.3, 0.15]]
	var L := _f(P, "hull_length", 1.0)
	var W := _f(P, "hull_width", 1.0)
	var H := _f(P, "hull_height", 1.0)
	var C := _f(P, "hull_chamfer", 1.0)
	var k3 := [_f(P, "hull_tail", 1.0), _f(P, "hull_waist", 1.0), _f(P, "hull_nose", 1.0)]
	for i in secs.size():
		var s: Array = secs[i]
		if L != 1.0:
			s[0] = 1.0 + (float(s[0]) - 1.0) * L
		var k: float = k3[i]
		if k != 1.0:
			var mid := (float(s[2]) + float(s[3])) * 0.5
			s[1] = float(s[1]) * k
			s[2] = mid + (float(s[2]) - mid) * k
			s[3] = mid + (float(s[3]) - mid) * k
		s[1] = float(s[1]) * W
		s[2] = float(s[2]) * H
		s[3] = float(s[3]) * H
		s[4] = float(s[4]) * C
	var n := int(P.get("hull_sections", 3))
	if n != 3:
		var z0: float = secs[0][0]
		var z1: float = secs[2][0]
		var ss: Array = []
		for i in n:
			ss.append(section_at(secs, lerpf(z0, z1, float(i) / (n - 1))))
		secs = ss
	var tz: int = [ACCENT, MAIN, ACCENT2, GOLD, IRON][int(P.get("hull_top_zone", 0))]
	var sz: int = [MAIN, STEEL, IRON, ACCENT][int(P.get("hull_side_zone", 0))]
	var bz: int = [sz, IRON, STEEL, HAZARD][int(P.get("hull_belly_zone", 0))]
	var caps := int(P.get("hull_caps", 0))
	m.loft(secs, func(_k: int, f: int) -> int: return tz if f == TOP else (bz if f >= 3 and f <= 5 else sz), caps == 0 or caps == 1, caps == 0 or caps == 2)
	var xf := Transform3D.IDENTITY
	if _f(P, "hull_turn", 0.0) != 0.0:
		var back := Vector3(0, 0, 1.0)
		xf = Transform3D(Basis(Vector3.UP, deg_to_rad(_f(P, "hull_turn", 0.0))), back) * Transform3D(Basis.IDENTITY, -back)
	return Transform3D(Basis.IDENTITY, Vector3(_f(P, "hull_x", 0.0), _f(P, "hull_y", 0.0), _f(P, "hull_z", 0.0))) * xf


## Surface arrays (`a`, in place) moved by `xf`: their points and their normals.
static func _moved(a: Array, xf: Transform3D) -> void:
	var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in v.size():
		v[i] = xf * v[i]
	a[Mesh.ARRAY_VERTEX] = v
	if a[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		var nb := xf.basis.inverse().transposed()
		var nr: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		for i in nr.size():
			nr[i] = (nb * nr[i]).normalized()
		a[Mesh.ARRAY_NORMAL] = nr


## Parts' arrays ([[id, arrays]...]) as one surface's.
static func _joined(parts: Array) -> Array:
	var out: Array = (parts[0][1] as Array).duplicate()
	for p in parts.slice(1):
		var a: Array = p[1]
		for i in out.size():
			if out[i] != null and a[i] != null:
				var x: Variant = out[i]
				x.append_array(a[i])
				out[i] = x
	return out


static func look(empire: String) -> Dictionary:
	return LOOKS.get(empire, LOOKS[""])


## An empire's material: "hull" (worn, outside), "inside" (cleaner, no mirror
## metal) or "station" (a station's: plates the size of its scale).
## `base` (a hull's material) able to have a doorway cut in it (the instance's
## cut_lo / cut_hi: a box of its mesh's space not drawn) - only the ships you can
## walk into wear it (the discard costs the others nothing).
static var _cut_shader: Shader
static var _cut_mats := {}


static func cut_mat(base: ShaderMaterial) -> ShaderMaterial:
	if _cut_mats.has(base):
		return _cut_mats[base]
	if _cut_shader == null:
		_cut_shader = Shader.new()
		_cut_shader.code = SHADER.code.replace("shader_type spatial;", "shader_type spatial;\n#define CUTAWAY")
		screens_on(_cut_shader)
	var m := base.duplicate() as ShaderMaterial
	m.shader = _cut_shader
	_cut_mats[base] = m
	return m


static func mat(kind := "hull", empire := "minoa") -> ShaderMaterial:
	var key := kind + "|" + empire
	if _mats.has(key):
		return _mats[key]
	var m := make_mat(kind, empire)
	_mats[key] = m
	return m


## A material of its own (not shared): the empire's `kind` (as `mat`) with the look board's paint properties `P`
## (PROPS: its colours, marks and wear - none moved: the same as `mat`'s).
static func make_mat(kind := "hull", empire := "minoa", P := {}) -> ShaderMaterial:
	var L := look(empire)
	var m := ShaderMaterial.new()
	screens_on(SHADER)
	m.shader = SHADER
	m.set_shader_parameter("noise_tex", Cosmos.noise_ready())
	for k in [["cream", "main"], ["red", "accent"], ["accent2", "accent2"], ["iron", "iron"], ["steel", "steel"], ["gold", "gold"],
			["amber", "lamp"], ["emblem_ground", "e_ground"], ["emblem_ink", "e_ink"], ["frieze_ground", "f_ground"], ["frieze_ink", "f_ink"]]:
		m.set_shader_parameter(k[0], L[k[1]])
	m.set_shader_parameter("emblem", int(L["emblem"]))
	m.set_shader_parameter("frieze", int(L["frieze"]))
	m.set_shader_parameter("wear", float(L["wear"]))
	m.set_shader_parameter("blocks", float(L["blocks"]))
	m.set_shader_parameter("marble", float(L["marble"]))
	m.set_shader_parameter("panel", float(L["panel"]))
	if kind == "hull":
		m.set_shader_parameter("plated", 1.0)
	if kind == "wreck":   # (a hull lying on the sea floor)
		m.set_shader_parameter("sunk", 1.0)
		m.set_shader_parameter("wear", 1.6)
	if kind == "inside":
		m.set_shader_parameter("wear", float(L["wear"]) * 0.35)
		m.set_shader_parameter("inside", 1.0)
		m.set_shader_parameter("sway", 0.18)   # (the air stirring the banners)
	elif kind == "station":
		m.set_shader_parameter("panel", float(L["panel"]) * 4.0)
		m.set_shader_parameter("flood", 0.45)
		m.set_shader_parameter("sway", 1.4)
		if empire == "minoa":   # (the palace: great stone courses and windows, its stone kept clean)
			m.set_shader_parameter("courses", 21.0)
			m.set_shader_parameter("wear", float(L["wear"]) * 0.3)
	if _paint_moved(P):
		for c in [["cream", "main_hue", "main_value"], ["red", "accent_hue", "accent_value"], ["accent2", "second_hue", ""],
				["iron", "", "metal_value"], ["steel", "", "metal_value"], ["gold", "", "gold_value"], ["amber", "lamp_hue", ""],
				["emblem_ink", "emblem_ink_hue", ""], ["frieze_ink", "frieze_ink_hue", ""]]:
			var h := float(P.get(c[1], 0.0)) if c[1] != "" else 0.0
			var v := float(P.get(c[2], 1.0)) if c[2] != "" else 1.0
			if h != 0.0 or v != 1.0:
				var col: Color = m.get_shader_parameter(c[0])
				m.set_shader_parameter(c[0], Color.from_hsv(fposmod(col.h + h, 1.0), col.s, col.v * v))
		if int(P.get("emblem_design", 0)) > 0:
			m.set_shader_parameter("emblem", int(P["emblem_design"]) - 1)
		if int(P.get("frieze_design", 0)) > 0:
			m.set_shader_parameter("frieze", int(P["frieze_design"]) - 1)
		for c in [["wear", "wear", 1.0, true], ["blocks", "stone_blocks", 0.0, false], ["marble", "marble", 0.0, false],
				["panel", "seam_spacing", 1.0, true], ["sway", "sway", 0.0, false], ["flood", "flood", 0.0, false], ["glow", "glow", 1.0, true]]:
			var x := float(P.get(c[1], c[2]))
			if x != float(c[2]):
				var own: Variant = m.get_shader_parameter(c[0])
				var o := float(own) if own != null else (1.0 if c[0] == "glow" else 0.0)
				m.set_shader_parameter(c[0], o * x if c[3] else clampf(o + x, 0.0, 4.0))
	return m


## Whether any of the look board's paint properties (PROPS but the whole board's) is moved from its default.
static func _paint_moved(P: Dictionary) -> bool:
	if P.is_empty():
		return false
	for c: Array in PROPS:
		if str(c[0]) == "Whole board":
			continue
		for d: Array in c[1]:
			if P.has(d[0]) and P[d[0]] != d[1]:
				return true
	return false


## A material that's one zone all over (for meshes without the zone colours).
static func zone_mat(zone: int, kind := "hull", empire := "minoa") -> ShaderMaterial:
	var key := "%s|%s:%d" % [kind, empire, zone]
	if _mats.has(key):
		return _mats[key]
	var m := mat(kind, empire).duplicate() as ShaderMaterial
	m.set_shader_parameter("zone_override", float(zone))
	_mats[key] = m
	return m


## The windows: tinted, glossy, see-through (their outside only: from within you look out).
static func glass() -> StandardMaterial3D:
	if _mats.has("glass"):
		return _mats["glass"]
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.25, 0.32, 0.36, 0.28)
	m.metallic = 0.6
	m.roughness = 0.05
	m.cull_mode = BaseMaterial3D.CULL_BACK
	_mats["glass"] = m
	return m


## The ships' canopies and bridges' glass (shaders/world/canopy.gdshader): tinted, a fresnel rim glowing faintly at
## grazing angles and a sheen on its top - it reads as glass against black space from outside; seen from inside (its
## back faces) nothing at all - the view clear.
static func canopy() -> ShaderMaterial:
	if _mats.has("canopy"):
		return _mats["canopy"]
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world/canopy.gdshader")
	_mats["canopy"] = m
	return m


## A soft additive glow (a hologram).
static func holo() -> StandardMaterial3D:
	if _mats.has("holo"):
		return _mats["holo"]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.albedo_color = Color(0.25, 0.6, 1.0, 0.35)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mats["holo"] = m
	return m


## Faces gathered for one mesh. (Gathered by the native code - AtrFaces, native/src/faces.cpp, the same to the last bit -
## where it's there; a class made of this one draws through these, as it overrides them.)
class Mesher:
	var st: RefCounted = null   # (a SurfaceTool, or AtrFaces - used the same way)
	var fa: RefCounted = null   # (AtrFaces, or null)
	var n := 0

	func _init() -> void:
		if (get_script() as Script).get_base_script() == null:
			fa = NATIVE.make(&"AtrFaces")
		st = fa
		if fa == null:
			st = SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var tone := 0.0   # (the blue channel of what's added next: a lamp's colour - EmpireKit.LAMP_*)

	func _c(zone: int, g := 0.0) -> Color:
		return Color(zone / 16.0, g, tone, 1.0)

	## A triangle facing away from `inner` (a point inside the part).
	func tri(a: Vector3, b: Vector3, c: Vector3, zone: int, inner: Vector3, uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g := 0.0) -> void:
		if fa:
			n += fa.tri(a, b, c, zone, inner, uv[0], uv[1], uv[2], g, tone)
			return
		var nrm := (b - a).cross(c - a)
		if nrm.length_squared() < 1e-12:
			return
		nrm = nrm.normalized()
		var pts := [a, b, c]
		var uvs: Array = uv
		if nrm.dot((a + b + c) / 3.0 - inner) < 0.0:
			nrm = -nrm
			pts = [a, c, b]
			uvs = [uv[0], uv[2], uv[1]]
		# (Godot's front faces wind clockwise seen from the front)
		var col := _c(zone, g)
		for k in [0, 2, 1]:
			st.set_color(col)
			st.set_normal(nrm)
			st.set_uv(uvs[k])
			st.add_vertex(pts[k])
		n += 1

	## A triangle with its own normals at its corners (a smooth skin): facing the way they point.
	func tri_n(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, zone: int, uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g := 0.0) -> void:
		if fa:
			n += fa.tri_n(a, b, c, na, nb, nc, zone, uv[0], uv[1], uv[2], g, tone)
			return
		var nrm := (b - a).cross(c - a)
		if nrm.length_squared() < 1e-12:
			return
		var pts := [a, b, c]
		var ns := [na, nb, nc]
		var uvs: Array = uv
		if nrm.dot(na + nb + nc) < 0.0:
			pts = [a, c, b]
			ns = [na, nc, nb]
			uvs = [uv[0], uv[2], uv[1]]
		var col := _c(zone, g)
		for k in [0, 2, 1]:
			st.set_color(col)
			st.set_normal(ns[k])
			st.set_uv(uvs[k])
			st.add_vertex(pts[k])
		n += 1

	func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, zone: int, g := 0.0) -> void:
		if fa:
			n += fa.quad_n(a, b, c, d, na, nb, nc, nd, zone, g, tone)
			return
		var u := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		tri_n(a, b, c, na, nb, nc, zone, [u[0], u[1], u[2]], g)
		tri_n(a, c, d, na, nc, nd, zone, [u[0], u[2], u[3]], g)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, zone: int, inner: Vector3, g := 0.0) -> void:
		if fa:
			n += fa.quad(a, b, c, d, zone, inner, g, tone)
			return
		var u := [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 1)]
		tri(a, b, c, zone, inner, [u[0], u[1], u[2]], g)
		tri(a, c, d, zone, inner, [u[0], u[2], u[3]], g)

	## A raised plate on a face: the quad a b c d (on the face), lifted `h` off it, its edges closed.
	func plate(a: Vector3, b: Vector3, c: Vector3, d: Vector3, h: float, zone: int, inner: Vector3) -> void:
		if fa:
			n += fa.plate(a, b, c, d, h, zone, inner, tone)
			return
		var nrm := (b - a).cross(d - a).normalized()
		if nrm.dot((a + c) * 0.5 - inner) < 0.0:
			nrm = -nrm
		var up := nrm * h
		var mid := (a + b + c + d) * 0.25
		quad(a + up, b + up, c + up, d + up, zone, mid - nrm)
		var lo := [a, b, c, d]
		for i in 4:
			var j := (i + 1) % 4
			quad(lo[i], lo[j], lo[j] + up, lo[i] + up, zone, mid + up * 0.5)

	## Many calls in one ([call, args]...): a big plan's, handed to the worker whole (a palace station's ten thousand).
	func run(ops: Array) -> void:
		for op: Array in ops:
			callv(op[0], op[1])

	## A smooth curved body through `keys` (ShipKit.loft's), as an op.
	func turned(keys: Array, zone: Variant, caps := [true, true], seg := 24, g := 0.0) -> void:
		(ShipKit as GDScript).call("loft", self, keys, zone, caps, seg, g)   # (by name: Morpheas compiles this file on the side, its Mesher another class to ShipKit's typed one)

	## A box (`size` full) placed by `xf`.
	func box(size: Vector3, xf: Transform3D, zone: int) -> void:
		if fa:
			n += fa.box(size, xf, zone, tone)
			return
		var h := size * 0.5
		var p := []
		for i in 8:
			p.append(xf * Vector3(h.x if i & 1 else -h.x, h.y if i & 2 else -h.y, h.z if i & 4 else -h.z))
		var o := xf.origin
		for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			quad(p[f[0]], p[f[1]], p[f[2]], p[f[3]], zone, o)

	func boxat(size: Vector3, at: Vector3, zone: int, yaw := 0.0) -> void:
		box(size, Transform3D(Basis(Vector3.UP, yaw), at), zone)

	## A flat panel (a decal, a screen, a banner): its middle, half extents along `right` and `down`.
	func panel(mid: Vector3, right: Vector3, down: Vector3, zone: int, facing: Vector3, g := 0.0) -> void:
		if fa:
			n += fa.panel(mid, right, down, zone, facing, g, tone)
			return
		var a := mid - right - down
		var b := mid + right - down
		var c := mid + right + down
		var d := mid - right + down
		var inner := mid - facing
		tri(a, b, c, zone, inner, [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1)], g)
		tri(a, c, d, zone, inner, [Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)], g)

	## A disc (a roundel): UV across it 0..1.
	func disc(mid: Vector3, normal: Vector3, up: Vector3, r: float, zone: int, seg := 32) -> void:
		if fa:
			n += fa.disc(mid, normal, up, r, zone, seg, tone)
			return
		var right := up.cross(normal).normalized() * r
		var u2 := normal.cross(right).normalized() * r
		for i in seg:
			var a0 := TAU * i / seg
			var a1 := TAU * (i + 1) / seg
			var p0 := mid + right * cos(a0) + u2 * sin(a0)
			var p1 := mid + right * cos(a1) + u2 * sin(a1)
			tri(mid, p0, p1, zone, mid - normal, [Vector2(0.5, 0.5), Vector2(0.5 + 0.5 * cos(a0), 0.5 - 0.5 * sin(a0)), Vector2(0.5 + 0.5 * cos(a1), 0.5 - 0.5 * sin(a1))])

	## A cylinder between `a` and `b` (radii ra, rb), `caps` closed; `phase` turns it on its axis (rad: where its
	## edges fall).
	func cyl(a: Vector3, b: Vector3, ra: float, rb: float, zone: int, seg := 12, caps := true, phase := 0.0) -> void:
		if fa:
			n += fa.cyl(a, b, ra, rb, zone, seg, caps, phase, tone)
			return
		if a.distance_squared_to(b) < 1e-8:
			return
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		for i in seg:
			var a0 := TAU * i / seg + phase
			var a1 := TAU * (i + 1) / seg + phase
			var d0 := side * cos(a0) + up * sin(a0)
			var d1 := side * cos(a1) + up * sin(a1)
			quad(a + d0 * ra, a + d1 * ra, b + d1 * rb, b + d0 * rb, zone, (a + b) * 0.5)
			if caps:
				tri(a, a + d0 * ra, a + d1 * ra, zone, a + ax)
				tri(b, b + d1 * rb, b + d0 * rb, zone, b - ax)

	## A lathe round the z axis through (x, y): profile [[z, r, zone], ...] - its
	## faces outward on the profile's right (going on in z, away from the axis;
	## a step in at one z faces back, out faces forward).
	func lathe(x: float, y: float, prof: Array, seg := 16) -> void:
		for k in prof.size() - 1:
			var p0: Array = prof[k]
			var p1: Array = prof[k + 1]
			var dz := float(p1[0]) - float(p0[0])
			var dr := float(p1[1]) - float(p0[1])
			var nz := -dr
			var nr := dz
			var c0 := Vector3(x, y, p0[0])
			var c1 := Vector3(x, y, p1[0])
			for i in seg:
				var a0 := TAU * (i + 0.5) / seg
				var a1 := TAU * (i + 1.5) / seg
				var d0 := Vector3(cos(a0), sin(a0), 0)
				var d1 := Vector3(cos(a1), sin(a1), 0)
				var q := [c0 + d0 * p0[1], c0 + d1 * p0[1], c1 + d1 * p1[1], c1 + d0 * p1[1]]
				var mid: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
				var dm := Vector3(cos(TAU * (i + 1.0) / seg), sin(TAU * (i + 1.0) / seg), 0)
				var out := (dm * nr + Vector3(0, 0, nz)).normalized()
				quad(q[0], q[1], q[2], q[3], int(p1[2]), mid - out * 0.1)

	## An armoured loft through chamfered sections [z, half width, top, bottom, chamfer]:
	## eight faces round (top, chamfers, sides, bottom), `zone_of.call(segment, face)`
	## the zone of each (-1: left out - glass goes in another mesh). `cap_front` closes the first.
	func loft(sections: Array, zone_of: Callable, cap_front := true, cap_back := true) -> void:
		var rings: Array = []
		for s in sections:
			rings.append(ring(s))
		for k in sections.size() - 1:
			var inner := Vector3(0, (float(sections[k][2]) + float(sections[k][3])) * 0.5, (float(sections[k][0]) + float(sections[k + 1][0])) * 0.5)
			for f in 8:
				var z: int = zone_of.call(k, f)
				if z < 0:
					continue
				var j: int = (f + 1) % 8
				quad(rings[k][f], rings[k][j], rings[k + 1][j], rings[k + 1][f], z, inner)
		for e in ([0] if cap_front else []) + ([sections.size() - 1] if cap_back else []):
			var s: Array = sections[e]
			var mid := Vector3(0, (float(s[2]) + float(s[3])) * 0.5, float(s[0]))
			var out := Vector3(0, 0, -1.0 if e == 0 else 1.0)
			for f in 8:
				tri(mid, rings[e][f], rings[e][(f + 1) % 8], IRON if e > 0 else maxi(int(zone_of.call(0, 2)), 0), mid - out)

	## The eight corners of a section (round from the top's left).
	static func ring(s: Array) -> Array:
		var z: float = s[0]
		var w: float = s[1]
		var t: float = s[2]
		var b: float = s[3]
		var c: float = minf(s[4], minf(w, (t - b) * 0.5) * 0.95)
		return [Vector3(-w + c, t, z), Vector3(w - c, t, z), Vector3(w, t - c, z), Vector3(w, b + c, z),
			Vector3(w - c, b, z), Vector3(-w + c, b, z), Vector3(-w, b + c, z), Vector3(-w, t - c, z)]

	## A smooth loft through oval sections [z, half width, half height, y]: `seg` round, capped.
	func round_loft(sections: Array, seg: int, zone_of: Callable) -> void:
		var rings: Array = []
		for s in sections:
			var ring: Array = []
			for i in seg:
				var a := TAU * i / seg
				ring.append(Vector3(cos(a) * float(s[1]), sin(a) * float(s[2]) + float(s[3]), float(s[0])))
			rings.append(ring)
		for k in sections.size() - 1:
			var inner := Vector3(0, (float(sections[k][3]) + float(sections[k + 1][3])) * 0.5, (float(sections[k][0]) + float(sections[k + 1][0])) * 0.5)
			for i in seg:
				var j: int = (i + 1) % seg
				quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], int(zone_of.call(k, i)), inner)
		for e in [0, sections.size() - 1]:
			var mid := Vector3(0, float(sections[e][3]), float(sections[e][0]))
			for i in seg:
				tri(mid, rings[e][i], rings[e][(i + 1) % seg], int(zone_of.call(mini(e, sections.size() - 2), 0)), mid + Vector3(0, 0, 1.0 if e == 0 else -1.0))

	## A slab cut to an outline (a wing, a fin, a sail): `pts` its outline in
	## the plane (2D), placed by `xf` (the plane's x, y -> xf's x, z; its
	## thickness along xf's y, `t` in all), the faces `zone`, the rim `edge`.
	func slab(pts: PackedVector2Array, xf: Transform3D, t: float, zone: int, edge: int) -> void:
		var idx := Geometry2D.triangulate_polygon(pts)
		var up := xf.basis.y.normalized() * t * 0.5
		var p3: Array = []
		var mid := Vector3.ZERO
		for q in pts:
			var v := xf * Vector3(q.x, 0, q.y)
			p3.append(v)
			mid += v
		mid /= maxf(1.0, pts.size())
		for i in range(0, idx.size(), 3):
			var a: Vector3 = p3[idx[i]]
			var b: Vector3 = p3[idx[i + 1]]
			var c: Vector3 = p3[idx[i + 2]]
			var m3 := (a + b + c) / 3.0
			tri(a + up, b + up, c + up, zone, m3 - up)
			tri(a - up, b - up, c - up, zone, m3 + up)
		for i in pts.size():
			var a: Vector3 = p3[i]
			var b: Vector3 = p3[(i + 1) % pts.size()]
			quad(a - up, b - up, b + up, a + up, edge, mid)

	## A mesh's arrays (triangles, not indexed) placed by `xf` with the rest: their normals turned by `turn` (made one long: `unit`).
	func copy(vs: PackedVector3Array, ns: PackedVector3Array, cs: PackedColorArray, us: PackedVector2Array, xf: Transform3D, turn: Basis, unit := false) -> void:
		if fa:
			n += fa.copy(vs, ns, cs, us, xf, Transform3D(turn, Vector3.ZERO), unit)
			return
		for i in vs.size():
			st.set_color(cs[i])
			st.set_normal((turn * ns[i]).normalized() if unit else turn * ns[i])
			st.set_uv(us[i] if i < us.size() else Vector2.ZERO)
			st.add_vertex(xf * vs[i])
		n += vs.size() / 3

	func commit() -> ArrayMesh:
		if fa == null:
			return st.commit()
		var m := ArrayMesh.new()
		var a := arrays()
		if a[Mesh.ARRAY_VERTEX] != null:
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m

	func arrays() -> Array:
		return st.commit_to_arrays()


## Faces of an armoured loft (`f`): 0 top, 1 upper right, 2 right, 3 lower right,
## 4 bottom, 5 lower left, 6 left, 7 upper left.
const TOP := 0
const SIDES := [2, 6]
const UPPER := [1, 7]
const LOWER := [3, 5]


## A section's numbers at `z` (between the two round it).
static func section_at(sections: Array, z: float) -> Array:
	for k in sections.size() - 1:
		var a: Array = sections[k]
		var b: Array = sections[k + 1]
		if z >= float(a[0]) and z <= float(b[0]):
			var t := (z - float(a[0])) / maxf(float(b[0]) - float(a[0]), 0.001)
			return [z, lerpf(a[1], b[1], t), lerpf(a[2], b[2], t), lerpf(a[3], b[3], t), lerpf(a[4], b[4], t)]
	return sections[0] if z < float(sections[0][0]) else sections[sections.size() - 1]


## A crate's own mesh (1.2 x 0.88 x 1.3 m, its foot at the origin), plain or
## in the accent: made once - a hold's cargo is instances of the two.
static var _crate_meshes := {}


static func crate_mesh(red: bool) -> ArrayMesh:
	var pec: GDScript = load("res://scripts/world/models/props_ec.gd")   # (ECurve cages when props_ec is on - kept apart)
	if pec.call("use_ec") and OS.get_thread_caller_id() == OS.get_main_thread_id():
		# (the cage made on a worker - props_ec.soon - the old crate drawn till then)
		var v: Variant = pec.call("soon", "crate|ec%s" % red, func(): return pec.call("crate", red))
		if v is ArrayMesh:
			return v
		return pec.call("old", func(): return crate_mesh(red))
	var key: Variant = red if not pec.call("use_ec") else ("ec_red" if red else "ec")
	if not _crate_meshes.has(key):
		var m: Mesher = pec.call("mesher")
		crate(m, Vector3.ZERO, Vector3(1.2, 0.88, 1.3), red)
		_crate_meshes[key] = pec.call("commit", m)
	return _crate_meshes[key]


## A crate of an empire's stores: steel-cornered (`edge` thick), in its main colour or its accent, its emblem on the
## sides (`mark` of its height across, `seg` round, in `mark_zone`).
static func crate(m: Mesher, at: Vector3, size: Vector3, red := false, yaw := 0.0, edge := 0.08, mark := 0.32, seg := 20, mark_zone := ROUNDEL) -> void:
	var b := Basis(Vector3.UP, yaw)
	var xf := Transform3D(b, at + Vector3(0, size.y * 0.5, 0))
	m.box(size, xf, ACCENT if red else MAIN)
	# (steel edges - none at edge 0: a plain crate, the fewest faces)
	for sx in ([-1.0, 1.0] if edge > 0.0 else []):
		for sz in [-1.0, 1.0]:
			m.box(Vector3(edge, size.y + 0.02, edge), Transform3D(b, xf * Vector3(sx * size.x * 0.5, 0, sz * size.z * 0.5)), STEEL)
	if edge > 0.0:   # (2026-12-22: a steel foot and a lid, the accent under it, a latch on each end)
		var h := size.y * 0.5
		var o := edge * 0.5
		m.box(Vector3(size.x + o, size.y * 0.1, size.z + o), Transform3D(b, xf * Vector3(0, -h * 0.9 + 0.001, 0)), IRON)
		m.box(Vector3(size.x + o, size.y * 0.09, size.z + o), Transform3D(b, xf * Vector3(0, h * 0.91, 0)), STEEL)
		m.box(Vector3(size.x + o * 0.4, size.y * 0.05, size.z + o * 0.4), Transform3D(b, xf * Vector3(0, h * 0.75, 0)), MAIN if red else ACCENT)
		for sz in [-1.0, 1.0]:
			m.box(Vector3(size.x * 0.22, size.y * 0.24, o * 1.4), Transform3D(b, xf * Vector3(0, h * 0.66, sz * size.z * 0.5)), IRON)
	var r := minf(size.y, size.z) * mark
	for sx in [-1.0, 1.0]:
		var nrm := b * Vector3(sx, 0, 0)
		m.disc(xf * Vector3(sx * (size.x * 0.5 + 0.012), 0, 0), nrm, Vector3.UP, r, mark_zone, seg)
