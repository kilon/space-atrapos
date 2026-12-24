class_name CosmosTown
extends CosmosSolids
## A town on a planet (the 3D game): the Aegean towns of the 2D game in 3D -
## a city round a palace, or a village - in the empire's looks (its palette:
## BuildingLook's themes - Minoan ochre walls and red columns, Athenian white
## and blue, Spartan bronze...). Assembled from modular pieces by its seed:
##   the palace - the city's government, one massive building round a
##     central court (town_palace.gd): the throne room (the king on his
##     throne), the assembly (its tiers of benches, the rostrum), the baths
##     (pools sunk in their floors) and their rooms, in ranges of 2-3 storeys
##     (fresco bands, cornices, windows, horns of consecration on the roofs),
##     a colonnade of Aegean columns (wider at the top, dark capitals),
##     gateways, an altar, a grand staircase up onto the roofs;
##   houses - flat-roofed blocks of 1-3 storeys on lots along lanes, doors,
##     windows, parapets, now and then horns, a roof pergola;
##   a shrine (three rooms, the middle one tallest, columns in front), a
##     storehouse with its jars (pithoi), a landing field for your ship.
## Each empire builds its own way (from its tile sheet - data/sprites/tile_<empire>_*):
##   Minoa - plaster and timber, red columns wider at the top, horns of
##     consecration, running spirals;
##   Athens - marble ashlar, white Doric columns, the meander, tiled gable
##     roofs with pediments on its temple and its great hall, acroteria;
##   Sparta - grey limestone on a crimson base, bronze shields hung on its
##     walls, lambdas, plain flat roofs;
##   Mycenae - cyclopean masonry (great many-sided blocks), a gold band, the
##     relieving triangle over its doors, red columns, a beehive tholos for a
##     shrine;
##   Ionia - marble between lapis bands, slim lapis columns under gold
##     volutes, a gold armillary on a roof here and there, a temple;
##   the Cyclades - whitewashed cubes with blue bands and blue domes, square
##     pillars, a marble figure before the chapel.
## Every piece is a box or a column in the town's frame (y up, 0 the ground):
## all drawn as one mesh - colours in its vertices as slots (building
## shader: the palette's colours are shader parameters - recolour a town by
## setting them), built on a worker. The same pieces are solid (Cosmos:
## walker_bumps, the camera) and low ones are floors: stairs, roofs.
## The ground under a town is levelled (PlanetShape.flats).

const WALL_T := BuildKit.WALL_T   # m: the buildings' walls (the kit's)
const DOOR_W := BuildKit.DOOR_W
const DOOR_H := BuildKit.DOOR_H
const CELL := 8.0              # the solids' grid
const CHUNK := 48.0            # m: a mesh a block this size
const FLOOR := 0.15             # m: a building's floor over the ground
const STOREY := FLOOR + BuildKit.WALL_H   # (a storey's top: the kit's)
const SHADER := preload("res://shaders/world/building.gdshader")
const FACADE := "res://scripts/world/life/town_facade.gd"   # (a rich town's houses' outsides: ledges, frames, porches, roofs)
const FORM := "res://scripts/world/looks/town_form.gd"   # (the other empires' curved forms)
const HouseRooms := preload("res://scripts/world/life/house_rooms.gd")   # (a house's rooms, furnished; its people's posts)
const PALACE := preload("res://scripts/world/life/town_palace.gd")   # (a city's palace: its throne room, assembly and baths; its people's posts)
## Track D3 / S3 (ECurves, quads only): a town's faces are recorded as ECurve quad cages - a layer a building - round things
## rings of the fewest points on arcs, flat faces in an object of their own at level 0 - and meshed by the shared mesher
## (town_ec.gd; the building shader draws them: their faces' colours as the builder gave them).
const TOWN_EC := "res://scripts/world/life/town_ec.gd"
## Slots (the vertices' red channel): the palette's parts.
enum { WALL, STONE, PALE, RED, BLACK, FRESCO, TRIM, DARK, HORNS, WOOD, JAR, ROOF }
## Past the palette (12 the kit's flames, 13 and 14 the lamps' - TownLamps): what the rich towns (Minoa's) are dressed
## in, made by the building shader - a picture painted on one quad (Builder.picture: its PICTURES), gilt, glowing blue
## glass, leaves, blossoms, a frieze of round beam ends, a painted wall (a dado of running waves under the house's colour).
const PIC := 15
const GILT := 16
const GLASS := 17
const LEAF := 18
const BLOOM := 19
const FRIEZE := 20
const PAINTED := 21
## The places' (TownPlaces - squares, parks, canals): still water in a basin or a canal (green over a half: ice), packed
## earth and gravel (green: dark soil .. pale sand), a lawn (green over a half: frosted gravel).
const WATER := 22
const EARTH := 23
const LAWN := 24
## The shader's pictures: wall frescoes (2 x 1: dolphins, the bull leapers, lilies, figure-of-eight shields), a banner
## (1 x 2: the double axe), a floor's medallion (1 x 1), an awning's stripes (any), a market awning's cloth in the
## empire's colours (any), a pebble floor's roundel in them (1 x 1).
enum { P_NONE, P_DOLPHINS, P_BULL, P_LILIES, P_SHIELDS, P_BANNER, P_MEDALLION, P_AWNING, P_CLOTH, P_ROUNDEL }
## The empires' looks: [wall, stone, pale, column, capital, fresco, trim, dark, horns, wood, jar, roof],
## and the columns' taper (> 1: wider at the top, the Aegean way).
const LOOKS := {
	"minoa": [[0.93, 0.83, 0.64], [0.76, 0.72, 0.64], [0.9, 0.88, 0.82], [0.62, 0.1, 0.07], [0.08, 0.07, 0.07], [0.18, 0.42, 0.75],
		[0.55, 0.14, 0.08], [0.05, 0.04, 0.035], [0.93, 0.9, 0.84], [0.36, 0.22, 0.12], [0.7, 0.38, 0.2], [0.82, 0.74, 0.6], 1.35],
	"athens": [[0.94, 0.94, 0.95], [0.82, 0.82, 0.8], [0.95, 0.95, 0.96], [0.2, 0.33, 0.7], [0.86, 0.76, 0.48], [0.18, 0.32, 0.72],
		[0.84, 0.72, 0.42], [0.05, 0.05, 0.07], [0.97, 0.97, 0.97], [0.36, 0.24, 0.14], [0.72, 0.52, 0.4], [0.88, 0.88, 0.88], 0.8],
	"sparta": [[0.62, 0.58, 0.52], [0.52, 0.5, 0.46], [0.72, 0.68, 0.62], [0.5, 0.09, 0.06], [0.6, 0.4, 0.18], [0.55, 0.1, 0.06],
		[0.7, 0.45, 0.2], [0.06, 0.04, 0.03], [0.78, 0.7, 0.6], [0.3, 0.18, 0.1], [0.6, 0.4, 0.3], [0.56, 0.52, 0.47], 0.85],
	"mycenae": [[0.64, 0.62, 0.57], [0.5, 0.48, 0.45], [0.75, 0.72, 0.66], [0.45, 0.18, 0.1], [0.95, 0.76, 0.28], [0.5, 0.2, 0.12],
		[0.9, 0.72, 0.28], [0.05, 0.045, 0.04], [0.85, 0.82, 0.75], [0.33, 0.22, 0.13], [0.62, 0.36, 0.2], [0.55, 0.53, 0.5], 1.3],
	"ionia": [[0.95, 0.93, 0.88], [0.8, 0.78, 0.72], [0.93, 0.92, 0.88], [0.16, 0.24, 0.62], [0.95, 0.78, 0.35], [0.25, 0.4, 0.95],
		[0.95, 0.78, 0.35], [0.04, 0.05, 0.08], [0.96, 0.94, 0.9], [0.35, 0.23, 0.13], [0.7, 0.4, 0.22], [0.85, 0.82, 0.76], 0.85],
	"cyclades": [[0.98, 0.98, 0.97], [0.86, 0.85, 0.82], [0.97, 0.97, 0.96], [0.12, 0.42, 0.78], [0.95, 0.95, 0.95], [0.1, 0.5, 0.85],
		[0.12, 0.42, 0.78], [0.05, 0.08, 0.12], [0.98, 0.98, 0.98], [0.3, 0.24, 0.18], [0.72, 0.44, 0.26], [0.95, 0.95, 0.94], 1.25],
	"pirates": [[0.34, 0.32, 0.36], [0.3, 0.28, 0.3], [0.4, 0.38, 0.4], [0.35, 0.05, 0.08], [0.12, 0.1, 0.1], [1.0, 0.25, 0.15],
		[0.25, 0.08, 0.08], [0.03, 0.03, 0.03], [0.6, 0.55, 0.5], [0.2, 0.15, 0.1], [0.4, 0.25, 0.18], [0.3, 0.28, 0.3], 1.0],
	# (underground: the old labyrinths' dressed stone, a cave's rock - CosmosDungeon)
	"dungeon": [[0.45, 0.42, 0.38], [0.34, 0.315, 0.285], [0.52, 0.49, 0.44], [0.5, 0.1, 0.07], [0.08, 0.07, 0.06], [0.2, 0.3, 0.45],
		[0.55, 0.42, 0.2], [0.03, 0.03, 0.03], [0.7, 0.66, 0.58], [0.3, 0.2, 0.12], [0.5, 0.3, 0.18], [0.2, 0.19, 0.18], 1.35],
	"cave": [[0.33, 0.28, 0.23], [0.25, 0.21, 0.17], [0.4, 0.35, 0.29], [0.4, 0.3, 0.22], [0.1, 0.08, 0.07], [0.3, 0.32, 0.3],
		[0.3, 0.25, 0.2], [0.03, 0.03, 0.03], [0.5, 0.45, 0.4], [0.3, 0.2, 0.12], [0.45, 0.3, 0.2], [0.18, 0.16, 0.14], 1.0],
	"": [[0.9, 0.72, 0.48], [0.78, 0.64, 0.46], [0.9, 0.8, 0.64], [0.75, 0.4, 0.2], [0.25, 0.16, 0.1], [0.2, 0.6, 0.6],
		[0.7, 0.4, 0.2], [0.05, 0.04, 0.03], [0.92, 0.85, 0.72], [0.36, 0.22, 0.12], [0.7, 0.38, 0.2], [0.8, 0.66, 0.48], 1.2]}
const ROUGH := [0.85, 0.9, 0.7, 0.55, 0.5, 0.75, 0.6, 0.9, 0.8, 0.85, 0.8, 0.9]
## The fresco band's pattern (the building shader's band_style): 0 running spirals, 1 the meander, 2 lambdas, 3 rosettes, 4 egg and dart.
const BANDS := {"athens": 1, "sparta": 2, "mycenae": 3, "ionia": 4, "cyclades": 0, "minoa": 0}
const NAMES := ["Amnisos", "Phaistos", "Zakros", "Malia", "Gournia", "Tylissos", "Archanes", "Myrtos", "Pyrgos",
	"Palaikastro", "Kommos", "Mochlos", "Vathypetro", "Galatas", "Petras", "Sklavokampos", "Pseira", "Kato Zakros"]
## The other empires' towns: their own places (the Attic demes, Sparta's villages
## and Laconia's towns, the Argolid's, Ionia's cities, the Cyclades' old settlements).
const TOWN_NAMES := {
	"athens": ["Acharnai", "Kephisia", "Kolonos", "Melite", "Alopeke", "Kydathenaion", "Paiania", "Aixone", "Halai",
		"Lamptrai", "Anaphlystos", "Kollytos", "Skambonidai", "Probalinthos"],
	"sparta": ["Pitane", "Mesoa", "Limnai", "Kynosoura", "Aigys", "Leuktron", "Pharis", "Bryseai", "Thalamai", "Pephnos",
		"Krokeai", "Glympeis"],
	"mycenae": ["Midea", "Dendra", "Prosymna", "Berbati", "Asine", "Lerna", "Nauplion", "Kleonai", "Phlious", "Hysiai",
		"Zygouries", "Mases"],
	"ionia": ["Teos", "Priene", "Myous", "Kolophon", "Erythrai", "Klazomenai", "Phokaia", "Lebedos", "Magnesia", "Didyma",
		"Notion", "Larisa"],
	"cyclades": ["Phylakopi", "Ayia Irini", "Grotta", "Skarkos", "Markiani", "Daskalio", "Koukounaries", "Mikri Vigla",
		"Panormos", "Arkesine", "Aigiale", "Zas"],
}

## Its properties (AssetProps: Morpheas's sliders; the defaults the town as the game builds it): its lamps' placing
## (TownLamps': the same keys), its layout, and each part's (PARTS: the ground, each house and garden, the shrine, the
## storehouse - its buildings the building kit's pieces, their insides and outsides one: a wall's window is a window
## through it - and its lamps, TownLamps' parts). Read through the builder (Builder.pv / pk); none - the game's.
const LAYOUT := ["Layout", [
	["garden_share", 0.14, 0.0, 1.0, "How many of the lots are gardens instead of houses (of them)."],
	["lot_size", 24.0, 9.0, 36.0, "How big the lots between the streets are (m): bigger lots, fewer and bigger houses."],
	["lot_gap", 2.0, 0.5, 6.0, "The lanes between the lots (m)."],
	["house_least", 12.0, 4.0, 24.0, "The smallest a house is across (m)."],
]]
const PROPS := [LAYOUT, TownLamps.STREETS, TownLamps.GATES, TownLamps.FIELD]
const _PAINT := BuildKit._PAINT_SLOTS   # (a "paint" type's slots: 0 the design's own)
const PARTS := [
	["ground", "Square and streets", "Town ground", [
		["Square", [
			["square_size", 1.0, 0.6, 1.6, "How big the paved square under the town is (x its own)."],
			["square_depth", 1.0, 0.2, 4.0, "How deep its paving goes (x its own)."],
			["square_raise", 0.0, -0.3, 0.6, "Its paving raised over the ground (m more than its own)."],
			["square_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What it is paved with."],
			["square_kerb", 0.0, 0.0, 0.8, "A kerb round its edge (m tall; 0 none)."],
		]],
		["Landing field", [
			["port_size", 1.0, 0.5, 1.6, "How big the landing field's paving is (x its own)."],
			["port_depth", 1.0, 0.2, 4.0, "How deep its paving goes (x its own)."],
			["port_raise", 0.0, -0.3, 0.6, "Its paving raised over the ground (m more than its own)."],
			["port_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What it is paved with."],
			["port_kerb", 0.0, 0.0, 0.8, "A kerb round its edge (m tall; 0 none)."],
		]],
		["Streets", [
			["street_width", 1.0, 0.4, 1.6, "How wide the streets are (x their own)."],
			["street_raise", 0.0, -0.06, 0.5, "Their paving raised over the square (m more than its own)."],
			["street_depth", 1.0, 0.2, 4.0, "How deep their paving goes (x its own)."],
			["street_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What they are paved with."],
			["street_kerb", 0.0, 0.0, 0.6, "Kerbs along their edges (m tall; 0 none)."],
		]],
	]],
	["houses", "Houses", "Town buildings", [
		["Shape", [
			["house_storeys", 0, ["the lot's own", "one", "two", "three"], "How many storeys the houses have: each its own, or all alike."],
			["house_width", 1.0, 0.4, 1.0, "How wide the houses are on their lots (x their own)."],
			["house_depth", 1.0, 0.4, 1.0, "How deep the houses are on their lots (x their own)."],
			["house_upper", 0, ["now and then", "never", "always"], "A smaller storey on part of the roof."],
			["house_pergola", 0, ["now and then", "never", "always"], "A pergola on the roof (where there is no upper storey)."],
		]],
		["Walls and roof", [
			["house_windows", 1.0, 0.0, 2.5, "How many windows the houses have (x their own chance)."],
			["house_window_size", 1.0, 0.5, 1.5, "How big their windows are (x their own)."],
			["house_door_size", 1.0, 0.6, 1.4, "How big their doorways are (x their own)."],
			["house_door_shift", 0.0, -1.0, 1.0, "Their doorways moved along the front wall (as much of its length)."],
			["house_parapet", 1.0, 0.0, 4.0, "How tall the parapet round their roofs is (x its own)."],
			["house_parapet_out", 1.0, 0.2, 3.0, "How far the parapet stands out from the walls (x its own)."],
			["house_cornice", 1.0, 0.0, 3.0, "How deep the cornice under the roof is (x its own)."],
			["house_base_course", 1.0, 0.0, 3.0, "How tall the stone course at the walls' foot is (x its own)."],
			["house_wall_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their walls are."],
			["house_roof_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their floors' and roofs' slabs and the parapet are."],
			["house_furnish", 0, ["furnished", "empty"], "What's inside them: furnished as the town lives in them, or bare rooms."],
		]],
	]],
	["gardens", "Gardens", "Town buildings", [
		["Walls", [
			["garden_wall_height", 1.0, 0.0, 3.0, "How tall the gardens' walls are (x their own)."],
			["garden_wall_thickness", 1.0, 0.3, 3.0, "How thick their walls are (x their own)."],
			["garden_walls", 0, ["along the front", "front and back", "all round", "none"], "Which sides of a garden are walled."],
			["garden_wall_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their walls are."],
			["garden_wall_cap", 0.0, 0.0, 0.4, "A coping along the walls' tops (m tall; 0 none)."],
		]],
		["Planting", [
			["garden_jars", 1.0, 0.0, 3.0, "How many storage jars stand in a garden (x their own)."],
			["garden_jar_size", 1.0, 0.5, 2.0, "How big the jars are (x their own)."],
			["garden_beds", 0, 0, 4, "Raised beds of earth in each garden."],
			["garden_jar_spread", 1.0, 0.2, 1.0, "How far over the garden its jars are spread (x their own): drawn together in its middle."],
			["garden_trees", 0, 0, 4, "Trees in each garden (olive and fig: a trunk, a crown)."],
			["garden_wall_length", 1.0, 0.2, 1.0, "How much of the garden's front its wall runs along (x its own), from the middle out."],
			["garden_gate", 0.0, 0.0, 3.0, "A gateway through the front wall, in its middle (m wide; 0 none)."],
			["garden_bench", 0, ["none", "a stone bench"], "A bench along the garden's back."],
			["garden_well", 0, ["none", "a well"], "A well in the garden's middle: a stone ring, a beam over it."],
			["garden_path", 0.0, 0.0, 2.5, "A paved path from the front to the back (m wide; 0 none)."],
		]],
	]],
	["shrine", "Shrine", "Town buildings", [
		["Shrine", [
			["shrine_platform", 1.0, 0.7, 1.6, "How big the platform it stands on is (x its own)."],
			["shrine_platform_height", 1.0, 0.0, 3.0, "How tall the platform is (x its own)."],
			["shrine_middle", 1.0, 1.0, 2.5, "How big its middle room is (x its own): bigger, two storeys."],
			["shrine_side_rooms", 0, ["both", "none"], "The rooms either side of its middle one."],
			["shrine_columns", 4, 0, 8, "The columns before it."],
			["shrine_column_height", 1.0, 0.6, 2.0, "How tall its columns are (x their own); the porch's beam on them."],
			["shrine_porch", 1.0, 0.4, 2.0, "How deep its porch is (x its own)."],
			["shrine_horns", 0, ["on every room", "the middle only", "none"], "Horns of consecration on its roofs."],
			["shrine_steps", 2, 0, 6, "The steps up to it."],
			["shrine_step_rise", 1.0, 0.5, 2.5, "How tall each step is (x its own)."],
		]],
		["Walls and roof", [
			["shrine_windows", 1.0, 0.0, 2.5, "How many windows its rooms have (x their own chance)."],
			["shrine_window_size", 1.0, 0.5, 1.5, "How big their windows are (x their own)."],
			["shrine_door_size", 1.0, 0.6, 1.4, "How big their doorways are (x their own)."],
			["shrine_parapet", 1.0, 0.0, 4.0, "How tall the parapet round their roofs is (x its own)."],
			["shrine_parapet_out", 1.0, 0.2, 3.0, "How far the parapet stands out from the walls (x its own)."],
			["shrine_cornice", 1.0, 0.0, 3.0, "How deep the cornice under the roof is (x its own)."],
			["shrine_base_course", 1.0, 0.0, 3.0, "How tall the stone course at the walls' foot is (x its own)."],
			["shrine_wall_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their walls are."],
			["shrine_roof_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their floors' and roofs' slabs and the parapet are."],
			["shrine_furnish", 0, ["furnished", "empty"], "What's inside them: furnished as the town lives in them, or bare rooms."],
		]],
	]],
	["storehouse", "Storehouse", "Town buildings", [
		["Building", [
			["store_length", 1.0, 0.6, 1.6, "How long the storehouse is (x its own)."],
			["store_depth", 1.0, 1.0, 2.0, "How deep it is (x its own)."],
			["store_jars", 5, 0, 10, "The storage jars in the row before it."],
			["store_jar_rows", 0, ["one, a second now and then", "one row", "two rows"], "The rows of jars before it."],
			["store_jar_size", 1.0, 0.5, 2.0, "How big its jars are (x their own)."],
		]],
		["Walls and roof", [
			["store_windows", 1.0, 0.0, 2.5, "How many windows its rooms have (x their own chance)."],
			["store_window_size", 1.0, 0.5, 1.5, "How big their windows are (x their own)."],
			["store_door_size", 1.0, 0.6, 1.4, "How big their doorways are (x their own)."],
			["store_door_shift", 0.0, -1.0, 1.0, "Their doorways moved along the front wall (as much of its length)."],
			["store_parapet", 1.0, 0.0, 4.0, "How tall the parapet round their roofs is (x its own)."],
			["store_parapet_out", 1.0, 0.2, 3.0, "How far the parapet stands out from the walls (x its own)."],
			["store_cornice", 1.0, 0.0, 3.0, "How deep the cornice under the roof is (x its own)."],
			["store_base_course", 1.0, 0.0, 3.0, "How tall the stone course at the walls' foot is (x its own)."],
			["store_wall_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their walls are."],
			["store_roof_paint", 0, ["the design's own", "stone", "white", "red", "black", "timber", "plaster"], "What their floors' and roofs' slabs and the parapet are."],
			["store_furnish", 0, ["furnished", "empty"], "What's inside them: furnished as the town lives in them, or bare rooms."],
		]],
	]],
	["posts", "Lamp posts", "Town lamps", TownLamps.POSTS],
	["braziers", "Braziers", "Town lamps", TownLamps.BRAZIERS],
	["flames", "Flames", "Town lamps", TownLamps.FLAMES],
	["sconces", "Wall lamps", "Town lamps", TownLamps.SCONCES],
	["plazas", "Squares", "Town places", TownPlaces.PLAZAS],
	["parks", "Parks", "Town places", TownPlaces.PARKS],
	["canals", "Canals", "Town places", TownPlaces.CANALS],
]

var site := {}                 # {dir, h, r, kind, seed, yaw, empire, name}
var planet: CosmosPlanet
var spots: Array = []          # open ground (town-local): where people walk
var port := Vector3.ZERO       # the landing field's middle (town-local)
var doors: Array = []          # [threshold, out, size] (town-local): its buildings' doorways (their doors: TownDoors)
var lamps: Array = []          # [flame, kind, light's place, ground] (town-local): its lamps (TownLamps)
var streets: Array = []        # its streets (TownStreets.pieces)
var haunts: Array = []         # [stand at, look at, sit 1 / 0, seat] (town-local): where its people stop (its squares, parks, canals)
var wet: Array = []            # Rect2s (town-local): its canals' water (TownCanal)
var ways: Array = []           # [[a, b]...] (town-local): the ways over its canals - bridges, the crossings at their ends
var lit := -1.0                # its lamps' light now (TownLamps.night_of: 0 day .. 1 night)
var built := false
var _task := -1
var _out := {}                 # the worker's: mesh, solids, grid, spots
var _stop := [false]            # (its build told to stop: the town leaving)
static var _mats := {}         # empire -> ShaderMaterial


## A planet's town sites: a city (with its palace) and a village or two, on
## dry ground level enough, apart. Ocean and ice worlds only (the inhabited
## kinds); none on a pirates' world.
## All within CosmosPlanet.LIVED_LAT of its equator (its local Y its axis: there
## a day and a night each at most 12 min - CosmosPlanet's day).
## `day` (tests): a direction (planet-local) the towns are kept towards - the city
## near it, the villages anywhere on that side.
static func sites(shape: PlanetShape, rec: Dictionary, empire: String, day := Vector3.ZERO) -> Array:
	var out: Array = []
	var type := str(rec.get("type", ""))
	if shape.kind != "rocky" or empire == "pirates" or type in ["moon", "volcanic", "akrotiri", "selene"]:
		return out
	if not (shape.sea in [1, 2] or type in ["ocean", "ice", "thalassa", "krystallos"]):
		return out
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 31 + 7
	var want := rng.randi_range(3, 5)
	var tries := 0
	while out.size() < want and tries < 400:   # (rugged worlds: few level spots - looked for longer)
		tries += 1
		var kind := "city" if out.is_empty() else "village"
		var r := 175.0 if kind == "city" else 130.0     # (the town, its landing field)
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if absf(d.y) > sin(CosmosPlanet.LIVED_LAT):   # (off its polar lands: within LIVED_LAT of the equator its days and nights each at most 12 min - CosmosPlanet's day)
			continue
		if day != Vector3.ZERO and d.dot(day) < (0.55 if kind == "city" else 0.15) - tries * 0.004:
			continue
		var far := true
		for o in out:
			if (o["dir"] as Vector3).dot(d) > cos(2500.0 / shape.radius):
				far = false
		if not far:
			continue
		var h0 := shape.raw_height(d)
		if h0 < 4.0 or h0 > shape.amp * 1.5:   # (lowlands and level highlands - the flatness below keeps them off the ranges)
			continue
		var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var t2 := d.cross(t1)
		var nine := _nine(shape, d, t1, r, h0)
		var lo := nine[0]
		var hi := nine[1]
		var sum := nine[2]
		if hi - lo > 22.0 or lo < 2.5:   # (its ground levelled - PlanetShape.flats - blended back over 60 m)
			continue
		var h := sum / 9.0
		var names: Array = TOWN_NAMES.get(empire, NAMES)
		var name: String = names[(int(rec.get("seed", 1)) + out.size() * 7) % names.size()]
		out.append({"dir": d, "h": h, "r": r, "kind": kind, "seed": rng.randi(), "yaw": rng.randf() * TAU,
			"empire": empire, "name": name, "t1": t1, "t2": t2})
	_more_sites(shape, rec, empire, day, out)   # (roads: more cities and villages - CosmosRoads)
	_second_city(shape, rec, empire, out)   # (at least two cities a world, joined by a main road)
	return out


## The ground (raw_height) at `d` - `h0` there - and at eight places round it, out to `r` m: [the lowest, the highest, all nine summed].
static func _nine(shape: PlanetShape, d: Vector3, t1: Vector3, r: float, h0: float) -> PackedFloat64Array:
	if shape._nat != null and PlanetWater._reads:   # (native/src/ground.cpp's nine: the same)
		return shape._nat.nine(d, t1, r)
	var out := PackedFloat64Array([h0, h0, h0])
	for k in 8:
		var o := t1.rotated(d, k * TAU / 8.0) * r * (0.6 if k % 2 else 1.0)
		var hh := shape.raw_height((d * shape.radius + o).normalized())
		out[0] = minf(out[0], hh)
		out[1] = maxf(out[1], hh)
		out[2] += hh
	return out


# --- Roads (CosmosRoads): a world's further cities and villages -----------------------
## Up to two more cities and two more villages, appended after the first sites
## (those stay where they were: saves, the maps), from a seed of their own, on the
## same kind of ground - nearer each other (MORE_APART m): the road network's
## stops. A city's on the day side, a village anywhere it's light.
const MORE_APART := 1700.0


static func _more_sites(shape: PlanetShape, rec: Dictionary, empire: String, day: Vector3, out: Array) -> void:
	if out.is_empty():
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 53 + 19
	var cities := rng.randi_range(0, 2)
	var villages := rng.randi_range(1, 2)
	var used: Array = out.map(func(o): return str(o["name"]))
	var names: Array = TOWN_NAMES.get(empire, NAMES)
	var tries := 0
	while (cities > 0 or villages > 0) and tries < 300:
		tries += 1
		var kind := "city" if cities > 0 else "village"
		var r := 175.0 if kind == "city" else 130.0
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		if absf(d.y) > sin(CosmosPlanet.LIVED_LAT):   # (off its polar lands, as the first)
			continue
		if day != Vector3.ZERO and d.dot(day) < (0.3 if kind == "city" else 0.05) - tries * 0.003:
			continue
		if out.any(func(o): return (o["dir"] as Vector3).dot(d) > cos(MORE_APART / shape.radius)):
			continue
		var h0 := shape.raw_height(d)
		if h0 < 4.0 or h0 > shape.amp * 1.5:
			continue
		var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var nine := _nine(shape, d, t1, r, h0)
		var lo := nine[0]
		var hi := nine[1]
		var sum := nine[2]
		if hi - lo > 22.0 or lo < 2.5:
			if tries > 200 and kind == "city":
				cities -= 1   # (no room for another city: villages then)
			continue
		var name := ""
		for k in names.size():
			var nm: String = names[(int(rec.get("seed", 1)) * 3 + out.size() * 11 + k) % names.size()]
			if not nm in used:
				name = nm
				break
		if name == "":
			name = "%s %s" % [names[rng.randi() % names.size()], ["Kato", "Ano", "Nea"][out.size() % 3]]
		used.append(name)
		out.append({"dir": d, "h": sum / 9.0, "r": r, "kind": kind, "seed": rng.randi(), "yaw": rng.randf() * TAU,
			"empire": empire, "name": name, "t1": t1, "t2": d.cross(t1)})
		if kind == "city":
			cities -= 1
		else:
			villages -= 1


## A world with only one city gets a second (appended - the others stay where they
## were: saves, the maps), from a seed of its own: on the same kind of ground, apart
## from the others, and on the same land as the first - dry ground all the way
## between them (a main road joins them: CosmosRoads), or failing that, across a
## strait narrow enough for a causeway (CAUSEWAY m of water), then a long one
## (LONG_CAUSEWAY - the islands of an ocean world), then nearer, rougher ground.
const CAUSEWAY := 420.0
const LONG_CAUSEWAY := 1600.0


static func _second_city(shape: PlanetShape, rec: Dictionary, empire: String, out: Array) -> void:
	if out.is_empty():
		return
	var cities: Array = out.filter(func(o): return o["kind"] == "city")
	for a in cities:   # (two cities a main road can join already: none needed)
		for b in cities:
			if a != b and _joinable(shape, a["dir"], b["dir"]):
				return
	var rng := RandomNumberGenerator.new()
	rng.seed = int(rec.get("seed", 1)) * 89 + 41
	var used: Array = out.map(func(o): return str(o["name"]))
	var names: Array = TOWN_NAMES.get(empire, NAMES)
	# (each pass: [water allowed, the ground's unevenness allowed, nearest, furthest] - dry land first;
	# by the first city, else by another - an island with no room for a second)
	for anchor in cities:
		var A: Vector3 = anchor["dir"]
		for ps in [[0.0, 22.0, MORE_APART, 6500.0], [CAUSEWAY, 22.0, MORE_APART, 6500.0], [LONG_CAUSEWAY, 30.0, 1200.0, 9000.0], [LONG_CAUSEWAY, 34.0, 800.0, 9000.0]]:
			var ax := A.cross(Vector3.UP if absf(A.y) < 0.9 else Vector3.RIGHT).normalized()
			for tries in 1000:   # (round the anchor, between the nearest and the furthest: few wasted)
				var d := A.rotated(ax.rotated(A, rng.randf() * TAU), rng.randf_range(float(ps[2]), float(ps[3])) / shape.radius).normalized()
				if absf(d.y) > sin(CosmosPlanet.LIVED_LAT):
					continue
				var dist := acos(clampf(A.dot(d), -1.0, 1.0)) * shape.radius
				if dist < float(ps[2]) or dist > float(ps[3]):
					continue
				var h0 := shape.raw_height(d)   # (the quickest to tell first)
				if h0 < 4.0 or h0 > shape.amp * 1.5:
					continue
				if out.any(func(o): return (o["dir"] as Vector3).dot(d) > cos(float(ps[2]) / shape.radius)):
					continue
				var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
				var nine := _nine(shape, d, t1, 175.0, h0)
				var lo := nine[0]
				var hi := nine[1]
				var sum := nine[2]
				if hi - lo > float(ps[1]) or lo < 2.5:
					continue
				if water_between(shape, A, d, float(ps[0])) > float(ps[0]):
					continue
				var name := ""
				for k in names.size():
					var nm: String = names[(int(rec.get("seed", 1)) * 5 + 3 + k) % names.size()]
					if not nm in used:
						name = nm
						break
				if name == "":
					name = "%s Nea" % names[rng.randi() % names.size()]
				out.append({"dir": d, "h": sum / 9.0, "r": 175.0, "kind": "city", "seed": rng.randi(), "yaw": rng.randf() * TAU,
					"empire": empire, "name": name, "t1": t1, "t2": d.cross(t1), "second": true})
				return


## Can a main road join cities at a and b (unit dirs)? Near enough, a causeway's water at most between.
static func _joinable(shape: PlanetShape, a: Vector3, b: Vector3) -> bool:
	return acos(clampf(a.dot(b), -1.0, 1.0)) * shape.radius < 9000.0 and water_between(shape, a, b, LONG_CAUSEWAY) <= LONG_CAUSEWAY


## Metres of sea (or a frozen sea's ice) along the great circle a..b (unit dirs), looked at every 40 m.
static func water_between(shape: PlanetShape, a: Vector3, b: Vector3, stop := INF) -> float:
	var L := acos(clampf(a.dot(b), -1.0, 1.0)) * shape.radius
	if shape.sea == 0:
		return 0.0
	var n := maxi(2, ceili(L / 40.0))
	if shape._nat != null and PlanetWater._reads:
		return shape._nat.wet_along(a, b, L, n, stop)
	var wet := 0.0
	for i in n + 1:
		if shape.raw_height(a.slerp(b, float(i) / n).normalized()) < 1.2:
			wet += L / n
			if wet > stop:
				return wet   # (more than asked about: no need to count on)
	return wet


## Its levelled ground: PlanetShape.flats entries.
static func flats_of(towns: Array, radius: float) -> Array:
	var out: Array = []
	for s in towns:
		var r: float = s["r"]
		out.append([s["dir"], cos(r / radius), cos((r + 60.0) / radius), float(s["h"]), cos((r + 12.0) / radius), TownPlaces.ground(s, radius)])   # (and its canals' dug ground)
	return out


## The town's frame on its planet (planet-local).
static func frame(s: Dictionary, radius: float) -> Transform3D:
	var u: Vector3 = s["dir"]
	var x: Vector3 = (s["t1"] as Vector3).rotated(u, float(s["yaw"]))
	return Transform3D(Basis(x, u, x.cross(u)), u * (radius + float(s["h"])))


func setup(pl: CosmosPlanet, s: Dictionary) -> void:
	planet = pl
	site = s
	name = str(s["name"]).replace(" ", "_")
	add_to_group("cam_solid")
	set_meta("cam_reach", float(s["r"]) + 60.0)
	set_meta("edit_key", "town/%s/%s/%d" % [str(s.get("empire", "")), str(s["kind"]), int(s["seed"])])   # (the Live Editor's edits: this town - its seed lays it out)



## (On its worker) The town's build: read back from the cache if it was built before with this code (town_cache.gd -
## a fraction of the time), else made and kept there.
static func _made(kind: String, seed: int, empire: String, stop: Array, cold: bool, hot: bool, river: bool) -> Dictionary:
	var TC: GDScript = load("res://scripts/world/life/town_cache.gd")
	var path: String = TC.path_of(kind, seed, empire, cold, hot, river)
	var got: Dictionary = TC.read(path)
	if not got.is_empty():
		return got
	# (the game's town: plain meshes straight from the builder - ECurve objects only in Morpheas, the user 2026-12-17;
	# the game applies no ECurve edits to towns, and the cages were 14 s of a first city's 19 s build)
	var r := _make(kind, seed, empire, stop, cold, hot, river, true, false)
	if not stop[0] and not r.is_empty():
		TC.write(path, r)
	return r


## A town builder: town_ec.gd's Rec (its faces' parts kept - the cages' objects and layers).
static func new_builder() -> Builder:
	return (load(TOWN_EC) as GDScript).get_script_constant_map()["Rec"].new()


## Its buildings wanted (near) or not (far): built on a worker, or let go.
func want(on: bool) -> void:
	if on and not built and _task < 0:
		var seed: int = site["seed"]
		var kind: String = site["kind"]
		var empire: String = site["empire"]
		var cold := planet != null and planet.shape != null and planet.shape.sea == 2   # (an ice world's: frozen water, frosted lawns, conifers)
		var hot := planet != null and planet.shape != null and planet.shape.sea == 3    # (a lava world's: no plant lives there - no trees, flowers or lawns)
		var river := planet != null and planet.shape != null and planet.shape.sea == 1 and planet.shape.kind == "rocky"   # (a world with rivers: a Minoan city's canals open out to them - TownCanal)
		_stop = [false]
		var stop := _stop
		var out := {}   # (the worker's: into this, not into the town - it may be gone first: _exit_tree lets the job go)
		_out = out
		# (under a loading screen: high priority - a thread at once, not queued behind the world's other builds on the few
		# low-priority threads: a first new game's city waited ~20 s for one, building in 4; optimise 2026-12-17)
		var urgent := is_inside_tree() and get_tree().root.has_node("LoadVeil")
		var nm := str(name)
		var asked := Time.get_ticks_msec()
		_task = Jobs.add(func():
			var t0 := Time.get_ticks_msec()
			if not stop[0]:
				out.merge(_made(kind, seed, empire, stop, cold, hot, river))
			if OS.has_environment("ATRAPOS_WARM_LOG"):   # (how long it waited for a thread, how long it took)
				print("town %s (%s): waited %d ms for a thread, built in %d ms" % [nm, kind, t0 - asked, Time.get_ticks_msec() - t0]), urgent, "town")
	elif not on and built:
		if has_meta("remake"):   # (a making again let go with it)
			if (get_meta("remake") as Dictionary).has("task"):
				Jobs.drop(int(get_meta("remake")["task"]))
			remove_meta("remake")
		for ch in get_children():
			if not ch is OmniLight3D:
				ch.queue_free()
		_solids = []
		_grid = {}
		lamps = []
		lit = -1.0
		built = false


## Made again in place (its canals changed - TownCanal.FLOOR_V): built anew on a worker while the old town stands -
## its floors, walls and meshes kept till the new ones are in (`_remake_step`): nobody on it let fall.
func remake() -> void:
	if not built or has_meta("remake"):   # (built: no build of its own under way - `want` starts one only when not)
		return
	var seed: int = site["seed"]
	var kind: String = site["kind"]
	var empire: String = site["empire"]
	var cold := planet != null and planet.shape != null and planet.shape.sea == 2
	var hot := planet != null and planet.shape != null and planet.shape.sea == 3
	var river := planet != null and planet.shape != null and planet.shape.sea == 1 and planet.shape.kind == "rocky"
	var stop := _stop
	var out := {}
	set_meta("remake", {"out": out, "task": Jobs.add(func():
		if not stop[0]:
			out.merge(_make(kind, seed, empire, stop, cold, hot, river, true, false)), false, "town again")})   # (plain: as _made)


## Is its world's ground under it dug as deep as its canals now want (TownPlaces.DIG - PlanetShape's flats: a world
## made before has them set again by river_boats.gd's heals)? Its canals made again only then: no ground over their bed.
func _dug_ready() -> bool:
	if planet == null or planet.shape == null:
		return true
	var i := planet.towns.find(site)
	var fd: Array = planet.shape._fdug
	if i < 0 or i >= fd.size() or fd[i] == null:
		return true
	return float(fd[i][3]) >= TownPlaces.DIG - 0.01


## (poll, while made again) The new town in once its worker's done - its solids and plan at once, its meshes a block a
## frame beside the old ones, the old ones let go after the last.
func _remake_step() -> void:
	var R: Dictionary = get_meta("remake")
	if R.has("task"):
		if not Jobs.done(int(R["task"])):
			return
		Jobs.wait(int(R["task"]))
		R.erase("task")
		var out: Dictionary = R["out"]
		if not out.has("solids"):
			remove_meta("remake")
			set_meta("canal_v", TownCanal.FLOOR_V)   # (stopped: not tried again)
			return
		R["old"] = get_children().filter(func(c): return c is MeshInstance3D)
		_solids = out["solids"]
		_grid = out["grid"]
		SolidsEdit.installed(self)
		spots = out["spots"]
		port = out["port"]
		doors = out["doors"]
		lamps = out.get("lamps", [])
		streets = out.get("streets", [])
		haunts = out.get("haunts", [])
		wet = out.get("wet", [])
		ways = out.get("ways", [])
		_pools = out.get("pools", [])
		set_meta("civic_v", int(out.get("civic_v", 0)))
		set_meta("canal_v", int(out.get("canal_v", 0)))
		set_meta("canal_bed", float(out.get("canal_bed", -3.5)))
		set_meta("homes", out.get("homes", []))   # (its houses' rooms and posts as now made)
		remove_meta("canal_mended")
		remove_meta("canal_floors")
		_blocks = (out["meshes"] as Array).duplicate()
		lit = -1.0
		return
	if not _blocks.is_empty():
		_add_block()
		return
	for c in R.get("old", []):
		if is_instance_valid(c):
			c.queue_free()
	remove_meta("remake")


## Its name on the HUD: the palace's for a city.
func title() -> String:
	return ("Palace of %s" if str(site["kind"]) == "city" else "%s") % str(site["name"])


## Its meshes and solids in, once the worker's done (Cosmos checks).
func poll() -> bool:
	if built:
		if has_meta("remake"):
			_remake_step()
		elif not wet.is_empty() and int(get_meta("canal_v", 0)) != TownCanal.FLOOR_V and _dug_ready():
			remake()   # (built with older canals - TownCanal.FLOOR_V: made again, in place - once its world's ground is dug for them)
		return true
	if not _blocks.is_empty():
		_add_block()   # (its blocks put in one a frame: each a GPU upload - all at once, a long frame in a browser)
		if not _blocks.is_empty():
			return false
		built = true
		return true
	if _task < 0 or not Jobs.done(_task):
		return false
	Jobs.wait(_task)
	_task = -1
	_blocks = (_out["meshes"] as Array).duplicate()   # (a block of the town a mesh: off-screen ones and far shadows not drawn)
	_solids = _out["solids"]
	_grid = _out["grid"]
	SolidsEdit.installed(self)   # (its solids as edited in the Live Editor, if they were)
	spots = _out["spots"]
	port = _out["port"]
	doors = _out["doors"]
	lamps = _out.get("lamps", [])
	streets = _out.get("streets", [])
	haunts = _out.get("haunts", [])
	wet = _out.get("wet", [])
	ways = _out.get("ways", [])
	_pools = _out.get("pools", [])
	set_meta("civic_v", int(_out.get("civic_v", 0)))   # (built with its civic buildings - town_civic.gd: Cosmos rebuilds a town built before them)
	set_meta("canal_v", int(_out.get("canal_v", 0)))   # (its canals as built - TownCanal.FLOOR_V: an older town's made again in place, `remake`)
	set_meta("canal_bed", float(_out.get("canal_bed", -3.5)))
	set_meta("homes", _out.get("homes", []))   # (its houses' rooms and their people's posts - town_homes.gd)
	remove_meta("canal_mended")
	_out = {}
	if not _blocks.is_empty():
		_add_block()
	if _blocks.is_empty():
		built = true
	return built


var _blocks: Array = []   # (the town's meshes still to put in - poll, one a frame)
var _block_n := 0
var _pools: Array = []    # (its lamps' glows on the ground: mesh arrays, made into a mesh here - with the last block)


func _add_block() -> void:
	var m: ArrayMesh = _blocks.pop_front()
	var mi := MeshInstance3D.new()
	mi.name = "Buildings%d" % _block_n
	mi.mesh = m
	mi.material_override = material(str(site["empire"]))
	mi.visibility_range_end = 6000.0
	if lit < 0.0:
		lit = TownLamps.night_of(self)
	mi.set_instance_shader_parameter("lamp_lit", lit)   # (its lamps' flames: lit by night)
	add_child(mi)
	LodDriver.bind(mi)   # (its levels' slide measured from its box)
	_block_n += 1
	if _blocks.is_empty() and not _pools.is_empty():
		var pm := ArrayMesh.new()
		pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, _pools)
		_pools = []
		var gi := MeshInstance3D.new()
		gi.name = "LampPools"
		gi.mesh = pm
		gi.material_override = TownLamps.pool_material()
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.visibility_range_end = 3000.0
		gi.set_instance_shader_parameter("lamp_lit", lit)
		gi.visible = lit > 0.005
		add_child(gi)


## Its lamps' light (TownLamps): 0 by day .. 1 by night - on its meshes' flames and its glows on the ground.
func set_lit(v: float) -> void:
	if absf(v - lit) < 0.004 and not (v == 0.0 and lit != 0.0) and not (v == 1.0 and lit != 1.0):
		return
	lit = v
	for ch in get_children():
		if ch is MeshInstance3D:
			(ch as MeshInstance3D).set_instance_shader_parameter("lamp_lit", v)
			if ch.name == "LampPools":
				ch.visible = v > 0.005


func _exit_tree() -> void:
	_stop[0] = true   # (leaving: its build stops where it is - let go, not waited for: a wait on a job still queued
	if _task >= 0:    # behind the pool's others held a gate jump's frame 360 ms; Jobs collects it once done)
		Jobs.drop(_task)
		_task = -1
	if has_meta("remake") and (get_meta("remake") as Dictionary).has("task"):   # (and a making again's)
		Jobs.drop(int(get_meta("remake")["task"]))
		remove_meta("remake")


## The building shader with an empire's palette (shared by its towns).
## `kit`: the building kit's own (BuildKit.material) - its trim and its black
## always metal (bronze), its paints and its flames' glow.
static func material(empire: String, kit := false) -> ShaderMaterial:
	var mk := empire + ("|kit" if kit else "")
	if _mats.has(mk):
		return _mats[mk]
	var L: Array = LOOKS.get(empire, LOOKS[""])
	var cols := PackedColorArray()
	var looks := PackedVector4Array()
	for i in 12:
		var c: Array = L[i]
		cols.append(Color(c[0], c[1], c[2]).srgb_to_linear())
		var metal := (i == BLACK and empire in ["sparta", "mycenae", "ionia"]) or (i == TRIM and empire in ["sparta", "mycenae", "ionia", "athens"])
		if kit and i in [TRIM, BLACK]:
			looks.append(Vector4(0.34 if i == TRIM else 0.45, 0.92 if i == TRIM else 0.8, 0.0, 0.0))
			continue
		looks.append(Vector4(0.4 if metal else ROUGH[i], 0.85 if metal else 0.0, 0.0, 0.0))
	var lm: Array = TownLamps.METAL.get(empire, TownLamps.METAL[""])   # (12: the flames - lit, no colour of their own; 13: the lamps' metal)
	cols.append(Color(0.02, 0.02, 0.02))
	looks.append(Vector4(1.0, 0.0, 0.0, 0.0))
	cols.append(Color(lm[0][0], lm[0][1], lm[0][2]).srgb_to_linear())
	looks.append(Vector4(float(lm[1]), 0.92, 0.0, 0.0))
	var m := ShaderMaterial.new()
	load("res://scripts/world/looks/surface_tex.gd").ensure()
	m.shader = SHADER
	m.set_shader_parameter("slot_color", cols)
	m.set_shader_parameter("slot_look", looks)
	var nz := Cosmos.noise_ready()
	if nz:
		m.set_shader_parameter("noise_tex", nz)
	# (cut stone: 1 the stone, 2 the walls too, 0 none - rough rock; Mycenae's: cyclopean)
	m.set_shader_parameter("ashlar", 0.0 if empire == "cave" else (2.0 if empire in ["dungeon", "athens", "ionia", "sparta", "mycenae"] else 1.0))
	m.set_shader_parameter("cyclopean", 1.0 if empire == "mycenae" else 0.0)
	m.set_shader_parameter("band_style", int(BANDS.get(empire, 0)))
	m.set_shader_parameter("rich", 1.0 if empire == "minoa" and not kit else 0.0)   # (its paving in flagstones, its jars painted)
	var ink: Array = L[TRIM] if empire in ["sparta", "mycenae"] else [0.93, 0.88, 0.74]
	m.set_shader_parameter("band_ink", Color(ink[0], ink[1], ink[2]).srgb_to_linear())
	if kit:
		var pc := PackedColorArray()
		for c in BuildKit.PAINTS:
			pc.append(Color(c.r, c.g, c.b).srgb_to_linear())
		m.set_shader_parameter("paint_color", pc)
		m.set_shader_parameter("glow_color", Color(1.0, 0.55, 0.18))
	_mats[mk] = m
	return m


# (Walking, the ship's and the camera's obstacles: CosmosSolids - floor_top, push, indoors, push_ball, cam_hit.)

## The highest floor under local `p` (CosmosSolids') - over a canal's water (its stretches' and under the crossings'
## vaults: `in_canal`) what's down in it (its bed, its steps, a bridge or a vault's deck over it): no ground at the
## paving's height there; under its bed (fallen through a gap once) its bed - stood back on it.
func floor_top(p: Vector3) -> float:
	if wet.is_empty():
		return super(p)
	if built and not has_meta("canal_mended"):
		_canal_mend()
	if in_canal(p):
		var bed := float(get_meta("canal_bed", -3.5))   # (its bed as built: TownPlaces.BED_Y - an older town's -3.5)
		var g := ground
		ground = minf(bed, TownPlaces.BED_Y) - 0.5
		var t := super(Vector3(p.x, maxf(p.y, bed), p.z))
		ground = g
		return t
	return super(p)


## What a walker stands on at town-local feet `p` (Cosmos.town_floor): what's built under them (a step, a roof, the
## quays; down in a canal its bed, its steps) - or -INF: the world's own ground (the town's levelled paving).
func walk_floor(p: Vector3) -> float:
	var bed := minf(float(get_meta("canal_bed", -3.5)), TownPlaces.BED_Y)
	if p.y > 40.0 or p.y < bed - TownPlaces.DIG:
		return -INF
	var top := floor_top(p)
	if top > 0.01 or (top > bed - 0.3 and not wet.is_empty() and in_canal(p)):
		return top
	return -INF


## Is town-local `p` over its canals' water - a stretch's or under a crossing's vault (TownCanal.floors' pits)?
func in_canal(p: Vector3) -> bool:
	if wet.is_empty():
		return false
	for w: Rect2 in canal_floors()["pits"]:
		if w.has_point(Vector2(p.x, p.z)):
			return true
	return false


## Its canals' pits and vaults' decks (TownCanal.floors - its plan as built), made once (a meta).
func canal_floors() -> Dictionary:
	if has_meta("canal_floors"):
		return get_meta("canal_floors")
	if not site.has("kind"):   # (a town made bare - its water only)
		return {"pits": wet, "decks": []}
	var river := planet != null and planet.shape != null and planet.shape.sea == 1 and planet.shape.kind == "rocky"   # (as `want` builds it)
	var f := TownCanal.floors(TownCanal.plan(str(site["kind"]), str(site.get("empire", "")), int(site["seed"]), river))
	set_meta("canal_floors", f)
	return f


## A town built before its vaults' decks were solid: them put in its solids now, in place (till it's made again -
## `remake`): nothing under your feet let go meanwhile.
func _canal_mend() -> void:
	set_meta("canal_mended", true)
	for r: Rect2 in canal_floors()["decks"]:
		var box := TownCanal.deck_solid(r)
		var c := box.get_center()   # (only the solids filed in its middle's cell looked at - not all a city's thousands: 16 ms)
		var dup := false
		for j in (_grid.get(Vector2i(floori(c.x / GRID), floori(c.z / GRID)), PackedInt32Array()) as PackedInt32Array):
			var s = _solids[j]
			if s is AABB and (s as AABB).is_equal_approx(box):
				dup = true
				break
		if dup:
			continue
		_solids.append(box)
		var i := _solids.size() - 1
		for x in range(floori((box.position.x - 1.0) / GRID), floori((box.end.x + 1.0) / GRID) + 1):
			for z in range(floori((box.position.z - 1.0) / GRID), floori((box.end.z + 1.0) / GRID) + 1):
				var k := Vector2i(x, z)
				var a: PackedInt32Array = _grid.get(k, PackedInt32Array())
				a.append(i)
				_grid[k] = a


## Is town-local `p` over its canals' water?
func is_wet(p: Vector3) -> bool:
	for w: Rect2 in wet:
		if w.has_point(Vector2(p.x, p.z)):
			return true
	return false


## The way from `a` to `b` (town-local) over its canals: [] (straight there) or the two ends of the best way over
## the first canal in the way (a bridge, the crossing at its end) - in the order to walk them.
func route(a: Vector3, b: Vector3) -> Array:
	return TownPlaces.route(wet, ways, a, b)

func is_built() -> bool:
	return built


# --- The layout and its mesh (on a worker) --------------------------------------------

## Everything built: {mesh, solids, grid, spots, port}.
static func _make(kind: String, seed: int, empire: String, stop: Array = [false], cold := false, hot := false, river := false, mesh := true, rec := true) -> Dictionary:
	var b: Builder = new_builder() if rec else Builder.new()   # (rec false: the plain builder - the tests' reference)
	b.hot = hot
	b.rng.seed = seed
	b.taper = float((LOOKS.get(empire, LOOKS[""]) as Array)[12])
	b.emp = empire
	b.places_plan(kind, seed, cold, river)   # (its squares', parks' and canals' lots and channels)
	var lay := layout(kind)
	var half: float = lay["half"]
	# (begin / begin_as / use: each building's faces under a part of its own - only the recorder keeps them (split);
	# the plain builder ignores them)
	b.use("ground")
	if kind == "city":
		b.begin_as("houses#palace", Vector3.ZERO)
		b.palace(Vector3.ZERO)
	if stop[0]:
		return {}
	b.begin("shrine", lay["shrine"])
	b.shrine(lay["shrine"])
	b.begin("storehouse", lay["store"])
	b.storehouse(lay["store"])
	b.use("ground")
	if lay.has("logistics"):
		b.begin_as("storehouse#logistics", lay["logistics"])
		b.logistics(lay["logistics"])
		for o: Array in CosmosSandbox.OFFICES:   # (the ore buyer's and the local pilot's houses, on the field's corners)
			b.taken.append(Rect2(o[1], (o[2] as Vector2) - (o[1] as Vector2)).grow(1.0))
			b.begin("offices", Vector3(((o[1] as Vector2) + (o[2] as Vector2)).x * 0.5, 0, ((o[1] as Vector2) + (o[2] as Vector2)).y * 0.5))
			b.block(o[1], o[2], 1, 0.0, 1, false, false, "office_%s" % o[0], float(o[3]))   # (the ore buyer's furnished: his desk - _furnish)
		b.use("ground")
	b.streets(kind)
	b.use("ground")
	if stop[0]:
		return {}
	b.blocks(kind)
	b.use("ground")
	if stop[0]:
		return {}
	b.places(kind)   # (its squares, parks and canals)
	b.use("ground")
	if stop[0]:
		return {}
	# The paved square and the landing field beyond the houses.
	var port: Vector3 = lay["port"]
	for q: Rect2 in TownPlaces.cut(Rect2(-half, -half, half * 2.0, half * 2.0), b.holes):   # (round its canals)
		b.box(Vector3(q.position.x, -0.6, q.position.y), Vector3(q.end.x, 0.04, q.end.y), PALE, false)
	b.box(port - Vector3(34, 0.6, 34), port + Vector3(34, 0.05, 34), STONE, false)
	for k in 4:   # (its corner lights: dark posts with red tops - solid: you walk round them, not through)
		var c := port + Vector3(32.0 * (1 if k % 2 else -1), 0, 32.0 * (1 if k < 2 else -1))
		b.box(c - Vector3(0.3, 0, 0.3), c + Vector3(0.3, 2.2, 0.3), BLACK)
		b.box(c + Vector3(-0.4, 2.2, -0.4), c + Vector3(0.4, 2.6, 0.4), RED)
	b.spots.append(port + Vector3(-36, 0, 0))
	var n0 := b.solids.size()
	if stop[0]:
		return {}
	var lmp := TownLamps.place(b, kind, empire)   # (round what's built: its lamps)
	if stop[0]:
		return {}
	var plan := CosmosSolids.merge_boxes(b.solids.slice(0, n0))   # (the kit's walls, piece by piece, made long blocks: fewer to look through)
	b.solids = plan + b.solids.slice(n0)   # (and the lamps' posts, each its own)
	var meshes: Array = []
	var ecm := {}
	var ec_stats := {}
	if mesh and not rec:
		meshes = b.meshes_by(CHUNK)
	elif mesh:   # (its faces as ECurve cages - a layer a building - meshed by the shared mesher: town_ec.gd; the map's plan: no meshes)
		var TE: GDScript = load(TOWN_EC)
		var r: Dictionary = TE.of_builder(b, {"name": "%s %s" % [empire, kind]})
		if stop[0]:
			return {}
		meshes = TE.meshes_by(r["stream"], CHUNK)
		ecm = r["ecm"]
		ec_stats = r["stats"]
	return {"meshes": meshes, "ecm": ecm, "ec_stats": ec_stats, "solids": b.solids, "grid": b.grid(), "spots": b.spots, "port": port, "doors": b.doors, "homes": b.homes,
		"lamps": lmp["lamps"], "pools": lmp["pools"], "windows_lit": lmp.get("windows_lit", 0), "streets": TownStreets.pieces(kind, empire), "plan": plan,
		"haunts": b.plan.get("haunts", []), "wet": b.plan.get("water", []), "ways": b.canal_ways(), "places": b.plan,
		"civic_v": TownPlaces.CIVIC.VERSION, "canal_v": TownCanal.FLOOR_V, "canal_bed": TownPlaces.BED_Y}



## Where a town's parts stand (town-local, y up): its square's half-size,
## the landing field's middle, the shrine, the storehouse and a city's logistics
## house - its warehouse of parcels, by the field (_make builds them there; the
## planet map's town plans label them).
static func layout(kind: String) -> Dictionary:
	var half := 85.0 if kind == "city" else 45.0
	if kind == "city":   # (on blocks of their own between the streets - TownStreets)
		return {"half": half, "port": Vector3(half + 38.0, 0, 0), "shrine": Vector3(-21, 0, 52), "store": Vector3(21, 0, -50), "logistics": LOGISTICS}
	return {"half": half, "port": Vector3(half + 38.0, 0, 0), "shrine": Vector3(-15.5, 0, -19), "store": Vector3(15.5, 0, -20)}


## A town's points of interest for its map: [id, name, town-local position] -
## the palace (a city's), the shrine, the storehouse, the landing field and,
## by a city's field, its logistics house (named at its clerk: the courier's
## office), its ore buyer and local pilot (CosmosSandbox.spots).
static func places(kind: String) -> Array:
	var lay := layout(kind)
	var out: Array = []
	if kind == "city":
		out.append(["palace", "Palace", Vector3.ZERO])
	out.append(["shrine", "Shrine", lay["shrine"]])
	out.append(["store", "Storehouse", lay["store"]])
	out.append(["field", "Landing field", lay["port"]])
	if kind == "city":   # (its temple - town_temple.gd)
		out.append(["temple", "Temple", TownPlaces.CIVIC.TEMPLE.middle()])
	if kind == "city":   # (the logistics house named where its clerk stands: the courier's office)
		var names := {"vendor": "Ore buyer", "courier": "Logistics - courier's office", "pilot": "Local pilot"}
		for sp in CosmosSandbox.spots():
			out.append([str(sp[0]), str(names.get(sp[0], sp[0])), (lay["port"] as Vector3) + (sp[1] as Vector3)])
	return out


## A city's logistics house (town-local): its middle; where the couriers set their
## parcels down (on its pallet, inside its loading arch); the step outside that arch.
const LOGISTICS := Vector3(75, 0, 19)
const PALLET := Vector3(80.1, 0, 25.1)     # (the pallet's middle: the parcels stacked on it - CosmosLandingField)
const DROP := Vector3(82.0, 0, 25.0)       # (where a courier stands to set one down on it)
## The ore buyer's chair behind his desk (Builder._ore_desk): its seat's middle, x from his house's door wall.
const ORE_SEAT_X := -5.2


## Where a courier sets a parcel down in town `kind` (town-local): a city's logistics
## house's pallet, a village's storehouse door.
static func drop_of(kind: String) -> Vector3:
	var lay := layout(kind)
	return DROP if lay.has("logistics") else (lay["store"] as Vector3) + Vector3(0, 0, 9)


## A town's plan (for its map - on a worker): its buildings' solids (AABBs,
## town-local), as _make lays them out for its seed.
static func plan_of(kind: String, seed: int, empire: String) -> Array:
	return _make(kind, seed, empire, [false], false, false, false, false, false)["plan"]


## The pieces, as they're laid out: vertex arrays and solids.
class Builder:
	var rng := RandomNumberGenerator.new()
	var nat: RefCounted = PlanetShape.NATIVE.make(&"AtrTown")   # (its faces, native: town.cpp - added to the very arrays below; null: the scripts')
	var taper := 1.3
	var emp := ""                # (whose town: its own columns, roofs, ornaments)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var cols := PackedColorArray()
	var idx := PackedInt32Array()
	var solids: Array = []
	var spots: Array = []
	var homes: Array = []        # (its houses' rooms and posts - HouseRooms.furnish's, each with its middle, rect, number)
	var taken: Array = []        # Rect2s (ground taken)
	var doors: Array = []        # [threshold (town-local), out, size] - each building's way in (size: its door's, x its own)
	var morph := false           # (a town's blocks: levels of detail that morph - LodMorph)
	var props := {}              # (Morpheas: the asset's properties' values - AssetProps.values; {} the game's: every default)
	var split := false           # (Morpheas: its faces kept apart by part - use, parts)
	var part := ""               # (the part being built)
	var _marks: Array = []       # [part, first vertex, first index]: where each run of a part's faces starts
	var joints: Array = []       # (split: where its parts meet - AssetParts' [parent, child, at, dir, up])
	var _count := {}             # (split: each kind's instances so far)
	var _bid := ""               # (split: the building being built's part - its pieces' parts on it)
	var _bid_free := false       # (split: its first block is the building itself)
	var _blk := ""               # (split: the block being built's part)
	var root := ""               # (split: a kit piece's own part - its pieces' parts on it: BuildKit._sub)
	var _bp := ""                # (the building being built's properties' prefix: "house_", "shrine_", "store_"; "" none)
	var _jar_k := 1.0            # (its jars' size)
	var plan := {}               # (its places: TownPlaces.plan - the lots they take, its squares, parks, canals)
	var holes: Array = []        # Rect2s: its canals' channels (the paving cut round them)
	var place_lamps: Array = []  # (the places' own lamps: TownLamps.place takes them in)
	var cold := false            # (an ice world's town)
	var hot := false             # (a lava world's town: no plants - leaves and flowers left out, lawns bare earth: quad / quad_n)
	var _dice: RandomNumberGenerator = null   # (dress: the layout's dice, kept while the ornaments throw their own)
	var _odice := RandomNumberGenerator.new()

	## (Split) A new instance of part kind `kind`: "<kind>#<n>".
	func next(kind: String) -> String:
		_count[kind] = int(_count.get(kind, 0)) + 1
		return "%s#%d" % [kind, int(_count[kind])]

	## Property `key`'s value (`d`, its default, when it isn't set: the game's).
	func pv(key: String, d: Variant) -> Variant:
		return d if props.is_empty() else props.get(key, d)

	## The building being built's property `key` (its prefix's: "house_" + key...; `d` - none).
	func pk(key: String, d: Variant) -> Variant:
		return d if _bp == "" or props.is_empty() else props.get(_bp + key, d)

	## A palette slot from a "paint" property `key` (pv: 0 - `own`).
	func paint(key: String, own: int) -> int:
		var to: int = _PAINT[clampi(int(pv(key, 0)), 0, _PAINT.size() - 1)]
		return own if to < 0 else to

	## (Split) What's built from here on: a new part, joined to the ground at `foot` (its id; "" - not split).
	func begin(kind: String, foot: Vector3) -> String:
		if not split:
			return ""
		var id := kind if kind in ["shrine", "storehouse"] else next(kind)
		joints.append(["ground", id, foot, Vector3.UP, Vector3(1, 0, 0)])
		use(id)
		_bid = id
		_bid_free = true
		return id

	## (Split) What's built from here on: building `id` (a city's palace - "houses#palace" -, its logistics house -
	## "storehouse#logistics": instances of the kinds that fit), joined to the ground at `foot`.
	func begin_as(id: String, foot: Vector3) -> void:
		if not split:
			return
		joints.append(["ground", id, foot, Vector3.UP, Vector3(1, 0, 0)])
		use(id)
		_bid = id
		_bid_free = true

	## (Split) What's built from here on: `parent`'s piece `name` - a part of its own ("houses#3-window2", "shrine#column1"),
	## joined to it at `at` (out along `dir`; once). Its id ("" - not split).
	func sub(parent: String, name: String, at: Vector3, dir := Vector3.UP) -> String:
		if not split or parent == "":
			return ""
		var id := "%s%s%s" % [parent, "-" if parent.contains("#") else "#", name]
		if not _count.has(id):
			_count[id] = 0
			joints.append([parent, id, at, dir, Vector3(1, 0, 0) if absf(dir.y) > 0.9 else Vector3.UP])
		use(id)
		return id

	## What's built from here on is part `id` (AssetParts; kept apart only when split). The part it was.
	func use(id: String) -> String:
		var was := part
		part = id
		if split:
			_marks.append([id, verts.size(), idx.size()])
		return was

	## Its faces by part: {id: mesh arrays} ("" - what was built before any part).
	func parts() -> Dictionary:
		var runs: Array = [["", 0, 0]] + _marks + [["", verts.size(), idx.size()]]
		var acc := {}
		for k in runs.size() - 1:
			var id := str(runs[k][0])
			var v0: int = runs[k][1]
			var v1: int = runs[k + 1][1]
			var i0: int = runs[k][2]
			var i1: int = runs[k + 1][2]
			if v1 <= v0:
				continue
			if not acc.has(id):
				acc[id] = [PackedVector3Array(), PackedVector3Array(), PackedColorArray(), PackedInt32Array()]
			var a: Array = acc[id]
			var base: int = (a[0] as PackedVector3Array).size()
			a[0].append_array(verts.slice(v0, v1))
			a[1].append_array(norms.slice(v0, v1))
			a[2].append_array(cols.slice(v0, v1))
			var ii := idx.slice(i0, i1)
			for j in ii.size():
				ii[j] += base - v0
			a[3].append_array(ii)
		var out := {}
		for id in acc:
			var arr := []
			arr.resize(Mesh.ARRAY_MAX)
			arr[Mesh.ARRAY_VERTEX] = acc[id][0]
			arr[Mesh.ARRAY_NORMAL] = acc[id][1]
			arr[Mesh.ARRAY_COLOR] = acc[id][2]
			arr[Mesh.ARRAY_INDEX] = acc[id][3]
			out[id] = arr
		return out

	func mesh() -> ArrayMesh:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = norms
		arr[Mesh.ARRAY_COLOR] = cols
		arr[Mesh.ARRAY_INDEX] = idx
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		LodKit.later(m, [arr], 0, morph)   # (its levels of detail - LodKit; a town's blocks morphing - LodMorph)
		return m

	## Its faces in blocks `size` m square (by where each quad stands): a mesh a block.
	func meshes_by(size: float) -> Array:
		var bins := {}
		for q in verts.size() / 4:
			var v0 := verts[q * 4]
			var key := Vector2i(floori(v0.x / size), floori(v0.z / size))
			if not bins.has(key):
				bins[key] = Builder.new()
				(bins[key] as Builder).morph = true
			var o: Builder = bins[key]
			var base := o.verts.size()
			for j in 4:
				o.verts.append(verts[q * 4 + j])
				o.norms.append(norms[q * 4 + j])
				o.cols.append(cols[q * 4 + j])
			for j in 6:
				o.idx.append(idx[q * 6 + j] - q * 4 + base)
		var out := []
		for key in bins:
			out.append((bins[key] as Builder).mesh())
		return out

	func grid() -> Dictionary:
		return CosmosSolids.grid_of(solids)

	## (A lava world's town) false for a leaf's or a flower's colour slot: nothing grows there.
	func _plant_ok(col: Color) -> bool:
		var s := roundi(col.r * 255.0)
		return s != LEAF and s != BLOOM

	## A quad a, b, c, d (in order round it) facing `n`.
	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color) -> void:
		if hot and not _plant_ok(col):
			return
		if hot and roundi(col.r * 255.0) == LAWN:
			col.r = EARTH / 255.0
		if nat != null:
			nat.quad(verts, norms, cols, idx, a, b, c, d, n, col)
			return
		var base := verts.size()
		verts.append_array([a, b, c, d])
		for k in 4:
			norms.append(n)
			cols.append(col)
		if (b - a).cross(c - a).dot(n) > 0.0:   # (Godot's front faces wind clockwise)
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	## A picture (the building shader's - PICTURES: `id`) painted on one quad: a its lower left, b its lower right, c, d
	## above them, facing `n` (its corners carry the picture's own coordinates in their colours' green and blue).
	func picture(id: int, a: Vector3, b: Vector3, c: Vector3, d: Vector3, n: Vector3) -> void:
		var base := verts.size()
		verts.append_array([a, b, c, d])
		var al := 1.0 - id / 64.0
		var r := PIC / 255.0
		cols.append_array([Color(r, 0, 0, al), Color(r, 1, 0, al), Color(r, 1, 1, al), Color(r, 0, 1, al)])
		for k in 4:
			norms.append(n)
		if (b - a).cross(c - a).dot(n) > 0.0:
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	## A picture hung flat on a wall: its middle at `at`, `w` x `h`, facing out along `n` (level).
	func hang(id: int, at: Vector3, w: float, h: float, n: Vector3) -> void:
		var rt := Vector3.UP.cross(n).normalized() * (w * 0.5)
		var up := Vector3(0, h * 0.5, 0)
		picture(id, at - rt - up, at + rt - up, at + rt + up, at - rt + up, n)

	## Ornaments from here on (a rich town's dress - `at`: where, their own dice's seed): the layout's dice put by, so
	## the town stays laid out as it was whatever is hung on it. `dressed` when done.
	func dress(at: Vector3) -> void:
		if _dice == null:
			_dice = rng
			rng = _odice
		rng.seed = hash([roundi(at.x * 10.0), roundi(at.y * 10.0), roundi(at.z * 10.0)])

	func dressed() -> void:
		if _dice != null:
			rng = _dice
			_dice = null

	## A quad with a normal at each corner (smooth shading: lathes, tubes).
	func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, col: Color) -> void:
		if hot and not _plant_ok(col):
			return
		if hot and roundi(col.r * 255.0) == LAWN:
			col.r = EARTH / 255.0
		if nat != null:
			nat.quad_n(verts, norms, cols, idx, PackedVector3Array([a, b, c, d, na, nb, nc, nd]), col)
			return
		var base := verts.size()
		verts.append_array([a, b, c, d])
		norms.append_array([na, nb, nc, nd])
		for k in 4:
			cols.append(col)
		if (b - a).cross(c - a).dot(na + nb + nc + nd) > 0.0:
			idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2])
		else:
			idx.append_array([base, base + 1, base + 2, base, base + 2, base + 3])

	## An open vessel (a jar, an amphora, a cup, a bucket): the lathe's outside, and its inside - the rim's thickness, the
	## inner wall down into it, its bottom - `deep`: how far up its height the bottom shows (a jar's: down in the dark).
	## The dice untouched by the inside: a town stays laid out as it was.
	func pot(at: Vector3, profile: Array, segs: int, slots, deep := 0.0) -> void:
		lathe(at, profile, segs, slots, false)
		var keep := rng.state
		var sl: int = slots if slots is int else slots[0]
		var ins := inside_of(profile, deep)
		var off := Vector3(0, 4, 0)   # (its foot told 4 m lower: none of the painted bands of the outside - building.gdshader - within)
		var dark := deep > 0.0
		var n := ins.size() - 1
		lathe(at - off, ins.map(func(q: Vector2) -> Vector2: return q + Vector2(0, 4)), segs,
			range(n).map(func(i: int) -> int: return DARK if dark and i >= n - 2 else sl), false)
		rng.state = keep

	## An open vessel's inside: its outside's `profile` from the lip back down, a wall's thickness in, to its bottom's middle.
	static func inside_of(profile: Array, deep: float) -> Array:
		var foot: Vector2 = profile[0]
		var lip: Vector2 = profile[profile.size() - 1]
		var t := clampf(lip.x * 0.14, 0.006, 0.05)
		var y0 := foot.y + maxf(t, (lip.y - foot.y) * deep)
		var out: Array = [lip, Vector2(lip.x - t, lip.y)]
		for i in range(profile.size() - 2, -1, -1):
			var p: Vector2 = profile[i]
			if p.y > y0:
				out.append(Vector2(maxf(p.x - t, 0.004), p.y))
				continue
			var q: Vector2 = profile[i + 1]
			out.append(Vector2(maxf(lerpf(p.x, q.x, inverse_lerp(p.y, q.y, y0)) - t, 0.004), y0))
			break
		out.append(Vector2(0.0, y0))
		return out

	## A shape turned on a lathe round the vertical through `at`: `profile` is
	## [Vector2(radius, height)...] from the bottom up, `segs` round; each
	## stretch's slot (one for all, or one per stretch). Smooth normals.
	func lathe(at: Vector3, profile: Array, segs: int, slots, cap := true) -> void:
		var nrm2: Array = []   # (each profile point's 2D normal: averaged from its stretches)
		for i in profile.size():
			var a: Vector2 = profile[maxi(i - 1, 0)]
			var b: Vector2 = profile[mini(i + 1, profile.size() - 1)]
			var t := (b - a).normalized()
			nrm2.append(Vector2(t.y, -t.x))
		for i in profile.size() - 1:
			var p0: Vector2 = profile[i]
			var p1: Vector2 = profile[i + 1]
			if p0.distance_to(p1) < 0.0001:
				continue
			var sl: int = slots if slots is int else slots[mini(i, slots.size() - 1)]
			var col := Color(sl / 255.0, rng.randf(), fposmod(at.y, 8.0) / 8.0 if sl == JAR else 0.0)   # (b: a jar's foot, for its painted bands)
			var n0: Vector2 = nrm2[i]
			var n1: Vector2 = nrm2[i + 1]
			if absf(p1.x - p0.x) > 2.0 * absf(p1.y - p0.y):   # (a flat ledge: its own normal, crisp)
				var t := (p1 - p0).normalized()
				n0 = Vector2(t.y, -t.x)
				n1 = n0
			if nat != null and not hot:
				nat.ring(verts, norms, cols, idx, at, p0, p1, n0, n1, segs, col)
				continue
			for k in segs:
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				quad_n(at + d0 * p0.x + Vector3(0, p0.y, 0), at + d1 * p0.x + Vector3(0, p0.y, 0),
					at + d1 * p1.x + Vector3(0, p1.y, 0), at + d0 * p1.x + Vector3(0, p1.y, 0),
					(d0 * n0.x + Vector3(0, n0.y, 0)).normalized(), (d1 * n0.x + Vector3(0, n0.y, 0)).normalized(),
					(d1 * n1.x + Vector3(0, n1.y, 0)).normalized(), (d0 * n1.x + Vector3(0, n1.y, 0)).normalized(), col)
		var last: Vector2 = profile[profile.size() - 1]
		if cap and last.x > 0.001:   # (its top, flat)
			var sl: int = slots if slots is int else slots[slots.size() - 1]
			var col := Color(sl / 255.0, rng.randf(), 0.0)
			var c := at + Vector3(0, last.y, 0)
			for k in segs:
				var a0 := TAU * k / segs
				var a1 := TAU * (k + 1) / segs
				var e0 := c + Vector3(cos(a0), 0, sin(a0)) * last.x
				var e1 := c + Vector3(cos(a1), 0, sin(a1)) * last.x
				quad(c, e0, e1, c, Vector3.UP, col)

	## A tube along `pts` (radius `radii[i]` at each), `segs` round (horns).
	func tube(pts: Array, radii: Array, segs: int, slot: int) -> void:
		var col := Color(slot / 255.0, rng.randf(), 0.0)
		var rings: Array = []
		for i in pts.size():
			var t: Vector3 = ((pts[mini(i + 1, pts.size() - 1)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
			var u := t.cross(Vector3.FORWARD if absf(t.z) < 0.9 else Vector3.RIGHT).normalized()
			var v := t.cross(u)
			var ring: Array = []
			for k in segs:
				var a := TAU * k / segs
				ring.append(u * cos(a) + v * sin(a))
			rings.append(ring)
		for i in pts.size() - 1:
			for k in segs:
				var k1 := (k + 1) % segs
				var n00: Vector3 = rings[i][k]
				var n01: Vector3 = rings[i][k1]
				var n11: Vector3 = rings[i + 1][k1]
				var n10: Vector3 = rings[i + 1][k]
				quad_n(pts[i] + n00 * radii[i], pts[i] + n01 * radii[i], pts[i + 1] + n11 * radii[i + 1], pts[i + 1] + n10 * radii[i + 1],
					n00, n01, n11, n10, col)

	## A round end standing out of a wall at `at` along `n` (a beam's end, a rosette).
	func disc(at: Vector3, n: Vector3, r: float, depth: float, slot: int, segs := 8) -> void:
		var col := Color(slot / 255.0, rng.randf(), 0.0)
		var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized()
		var v := n.cross(u)
		var f := at + n * depth
		for k in segs:
			var a0 := TAU * k / segs
			var a1 := TAU * (k + 1) / segs
			var e0 := u * cos(a0) + v * sin(a0)
			var e1 := u * cos(a1) + v * sin(a1)
			quad_n(at + e0 * r, at + e1 * r, f + e1 * r, f + e0 * r, e0, e1, e1, e0, col)
			quad(f, f + e0 * r, f + e1 * r, f, n, col)

	## A box a..b in palette slot `slot`; `skip`: faces never seen, left out
	## (1 top, 2 foot, 4 -z, 8 +z, 16 +x, 32 -x).
	func box(a: Vector3, b: Vector3, slot: int, solid := true, skip := 0) -> void:
		var mn := a.min(b)   # (its corners in any order)
		var mx := a.max(b)
		var col := Color(slot / 255.0, rng.randf(), fposmod(mn.y, 8.0) / 8.0)   # (b: its base's height, for the frescoes' bands)
		if nat != null and not hot:
			nat.box(verts, norms, cols, idx, mn, mx, col, skip)
			if solid:
				solids.append(AABB(mn, mx - mn))
			return
		var p := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z),
			Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
		if not skip & 1:
			quad(p[4], p[5], p[6], p[7], Vector3.UP, col)
		if mn.y > -0.5 and not skip & 2:
			quad(p[0], p[3], p[2], p[1], Vector3.DOWN, col)
		if not skip & 4:
			quad(p[0], p[1], p[5], p[4], Vector3.FORWARD, col)
		if not skip & 8:
			quad(p[2], p[3], p[7], p[6], Vector3.BACK, col)
		if not skip & 16:
			quad(p[1], p[2], p[6], p[5], Vector3.RIGHT, col)
		if not skip & 32:
			quad(p[3], p[0], p[4], p[7], Vector3.LEFT, col)
		if solid:
			solids.append(AABB(mn, mx - mn))

	## An Aegean column on `at` (a lathe): a dark stone base, the red shaft
	## (wider at the top when taper > 1), the round cushion capital and its
	## square block - dark, the Minoan way.
	func column(at: Vector3, h: float, r := 0.32, rich := false) -> void:
		match emp:
			"athens", "sparta":
				# Doric: no base, a white shaft narrowing upward with a little swell, the echinus, a square abacus.
				var top := r * 0.8
				lathe(at, [Vector2(r, 0.0), Vector2(r * 0.99, h * 0.3), Vector2(r * 0.93, h * 0.6), Vector2(top, h - 0.5)], 14, PALE, false)
				lathe(at, [Vector2(top, h - 0.5), Vector2(top * 1.05, h - 0.44), Vector2(top * 1.5, h - 0.28), Vector2(top * 1.55, h - 0.24)], 14,
					TRIM if emp == "sparta" else PALE)
				box(at + Vector3(-top * 1.7, h - 0.24, -top * 1.7), at + Vector3(top * 1.7, h, top * 1.7), PALE, false)
				solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, h, r * 2.0)))
				return
			"ionia":
				# Ionic: a moulded base, a slim lapis shaft, gold volutes either side under the abacus.
				var rs := r * 0.78
				lathe(at, [Vector2(rs * 1.5, 0.0), Vector2(rs * 1.5, 0.1), Vector2(rs * 1.25, 0.16), Vector2(rs * 1.4, 0.24), Vector2(rs * 1.1, 0.32)], 14, PALE)
				lathe(at, [Vector2(rs, 0.32), Vector2(rs * 0.88, h - 0.5)], 14, RED, false)
				box(at + Vector3(-rs * 1.5, h - 0.5, -rs * 1.2), at + Vector3(rs * 1.5, h - 0.2, rs * 1.2), BLACK, false)
				for sx in [-1.0, 1.0]:
					for sz in [-1.0, 1.0]:
						disc(at + Vector3(sx * rs * 1.55, h - 0.4, sz * rs * 1.05), Vector3(0, 0, sz), rs * 0.62, 0.12, BLACK, 10)
				box(at + Vector3(-rs * 1.7, h - 0.2, -rs * 1.4), at + Vector3(rs * 1.7, h, rs * 1.4), PALE, false)
				solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, h, r * 2.0)))
				return
			"cyclades":
				# A round pillar of marble swelling to its foot and head, a blue band low on it.
				var was := rng.state
				lathe(at, [Vector2(r * 1.25, 0.0), Vector2(r * 1.02, 0.3), Vector2(r * 0.92, h * 0.4), Vector2(r * 0.86, h - 0.7), Vector2(r * 1.0, h - 0.4), Vector2(r * 1.4, h - 0.16)], 12, PALE, false)
				lathe(at, [Vector2(r * 1.02, 0.5), Vector2(r * 1.08, 0.61), Vector2(r * 1.02, 0.72)], 12, RED, false)
				box(at + Vector3(-r * 1.45, h - 0.16, -r * 1.45), at + Vector3(r * 1.45, h, r * 1.45), PALE, false)
				solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, h, r * 2.0)))
				rng.state = was
				for k in 3:
					rng.randf()
				return
		var r1 := r * taper
		var shaft := h - 0.75
		var gilt := GILT if rich else BLACK   # (a rich town's - Minoa's palace and shrine: the base's moulding and the cushion gilt)
		lathe(at, [Vector2(r * 1.45, 0.0), Vector2(r * 1.45, 0.14), Vector2(r * 1.15, 0.2)], 12, [BLACK, gilt, gilt])
		lathe(at, [Vector2(r, 0.2), Vector2(lerpf(r, r1, 0.5), 0.2 + shaft * 0.5), Vector2(r1, 0.2 + shaft)], 12, RED, false)
		var cy := 0.2 + shaft
		var cap: Array = [Vector2(r1, cy), Vector2(r1 * 1.25, cy + 0.04)]
		for k in 5:   # (the cushion: a round roll)
			var a := PI * (0.25 + 0.5 * k / 4.0)
			cap.append(Vector2(r1 * 1.05 + r1 * 0.35 * sin(a), cy + 0.12 - 0.12 * cos(a) + 0.04))
		cap.append(Vector2(r1 * 1.1, cy + 0.3))
		lathe(at, cap, 12, [gilt, gilt, gilt, gilt, gilt, BLACK, BLACK])
		box(at + Vector3(-r1 * 1.55, cy + 0.3, -r1 * 1.55), at + Vector3(r1 * 1.55, h, r1 * 1.55), BLACK, false)
		solids.append(AABB(at - Vector3(r1, 0, r1), Vector3(r1 * 2.0, h, r1 * 2.0)))

	## A tiled gable roof over mn..mx from `y`: two slopes (their eaves a
	## little out), the pediments at its ends - the ridge along its longer side.
	func gable(mn: Vector2, mx: Vector2, y: float, rise: float) -> void:
		var FM: GDScript = load(FORM)
		if FM.call("on", emp):   # (its slopes curved, the empire's way: town_form.gd)
			FM.call("gable", self, mn, mx, y, rise, (FM.get_script_constant_map()["SLOPE"] as Dictionary)[emp], JAR, PALE, BLACK if emp == "ionia" else TRIM)
			for k in 7:   # (the dice as a straight one threw them)
				rng.randf()
			solids.append(AABB(Vector3(mn.x, y, mn.y), Vector3(mx.x - mn.x, rise * 0.6, mx.y - mn.y)))
			return
		var along_x := (mx.x - mn.x) >= (mx.y - mn.y)
		var o := 0.5
		var col := Color(JAR / 255.0, rng.randf(), 0.0)   # (terracotta tiles: the jars' clay)
		var ped := Color(PALE / 255.0, rng.randf(), 0.0)
		var trim := Color(TRIM / 255.0, rng.randf(), 0.0)
		if along_x:
			var zm := (mn.y + mx.y) * 0.5
			for sd in [-1.0, 1.0]:
				var ze := mn.y - o if sd < 0.0 else mx.y + o
				var n := Vector3(0, absf(ze - zm), sd * rise).normalized()
				quad(Vector3(mn.x - o, y, ze), Vector3(mx.x + o, y, ze), Vector3(mx.x + o, y + rise, zm), Vector3(mn.x - o, y + rise, zm), n, col)
			for x in [mn.x - o * 0.5, mx.x + o * 0.5]:
				var nx := Vector3(-1 if x < mn.x else 1, 0, 0)
				quad(Vector3(x, y, mn.y), Vector3(x, y, mx.y), Vector3(x, y + rise * 0.92, zm), Vector3(x, y + rise * 0.92, zm), nx, ped)
				disc(Vector3(x, y + rise * 0.36, zm), nx, rise * 0.24, 0.08, TRIM, 12)
				box(Vector3(x - 0.15, y + rise, zm - 0.3), Vector3(x + 0.15, y + rise + 0.7, zm + 0.3), TRIM, false)   # (the acroterion)
			quad(Vector3(mn.x - o, y + rise, zm - 0.12), Vector3(mx.x + o, y + rise, zm - 0.12), Vector3(mx.x + o, y + rise, zm + 0.12), Vector3(mn.x - o, y + rise, zm + 0.12), Vector3.UP, trim)
		else:
			var xm := (mn.x + mx.x) * 0.5
			for sd in [-1.0, 1.0]:
				var xe := mn.x - o if sd < 0.0 else mx.x + o
				var n := Vector3(sd * rise, absf(xe - xm), 0).normalized()
				quad(Vector3(xe, y, mn.y - o), Vector3(xe, y, mx.y + o), Vector3(xm, y + rise, mx.y + o), Vector3(xm, y + rise, mn.y - o), n, col)
			for z in [mn.y - o * 0.5, mx.y + o * 0.5]:
				var nz := Vector3(0, 0, -1 if z < mn.y else 1)
				quad(Vector3(mn.x, y, z), Vector3(mx.x, y, z), Vector3(xm, y + rise * 0.92, z), Vector3(xm, y + rise * 0.92, z), nz, ped)
				disc(Vector3(xm, y + rise * 0.36, z), nz, rise * 0.24, 0.08, TRIM, 12)
				box(Vector3(xm - 0.3, y + rise, z - 0.15), Vector3(xm + 0.3, y + rise + 0.7, z + 0.15), TRIM, false)
			quad(Vector3(xm - 0.12, y + rise, mn.y - o), Vector3(xm + 0.12, y + rise, mn.y - o), Vector3(xm + 0.12, y + rise, mx.y + o), Vector3(xm - 0.12, y + rise, mx.y + o), Vector3.UP, trim)
		solids.append(AABB(Vector3(mn.x, y, mn.y), Vector3(mx.x - mn.x, rise * 0.6, mx.y - mn.y)))

	## A dome on `at` (its foot's middle): a low drum, the dome on it (`slot`), a finial.
	func dome(at: Vector3, r: float, slot: int, tall := 1.0) -> void:
		var prof: Array = [Vector2(r * 1.04, 0.0), Vector2(r * 1.04, r * 0.18)]
		for k in 8:
			var a := PI * 0.5 * k / 7.0
			prof.append(Vector2(r * cos(a), r * 0.18 + r * tall * sin(a)))
		var slots: Array = [PALE]
		for k in 8:
			slots.append(slot)
		lathe(at, prof, 16, slots, false)
		var fin := rng.state   # (a finial: a bud on a stem)
		lathe(at + Vector3(0, r * 0.18 + r * tall - 0.05, 0), [Vector2(r * 0.12, 0.0), Vector2(r * 0.03, r * 0.07), Vector2(r * 0.07, r * 0.16), Vector2(0.0, r * 0.32)], 8, TRIM, false)
		rng.state = fin
		rng.randf()
		solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, r * (0.18 + tall), r * 2.0)))

	## A shield hung on a wall at `at`, facing `n`: bronze, a boss on it.
	func shield(at: Vector3, n: Vector3, r := 0.62) -> void:
		disc(at, n, r, 0.1, TRIM, 14)
		disc(at + n * 0.1, n, r * 0.72, 0.04, RED, 12)
		disc(at + n * 0.14, n, r * 0.2, 0.06, TRIM, 8)

	## What crowns a roof (`mn`..`mx` at `top`) or hangs on the walls, the empire's way.
	func _crown(mn: Vector2, mx: Vector2, y0: float, top: float, kind: String) -> void:
		var along := (mx.x - mn.x) > (mx.y - mn.y)
		var c := Vector3((mn.x + mx.x) * 0.5, top, (mn.y + mx.y) * 0.5)
		match emp:
			"minoa", "", "dungeon", "cave", "pirates":
				if rng.randf() < 0.5:
					if along:
						horns(Vector3(c.x, top, mn.y + 0.6), true)
					else:
						horns(Vector3(mn.x + 0.6, top, c.z), false)
			"athens":
				if kind == "throne":
					gable(mn, mx, top + 0.5, minf(mx.x - mn.x, mx.y - mn.y) * 0.2)
				else:   # (acroteria at the corners)
					for p in [Vector3(mn.x, top + 0.5, mn.y), Vector3(mx.x, top + 0.5, mn.y), Vector3(mx.x, top + 0.5, mx.y), Vector3(mn.x, top + 0.5, mx.y)]:
						solids.append(AABB(p - Vector3(0.22, 0, 0.22), Vector3(0.44, 0.6, 0.44)))   # (the corner towers' urns: town_form.gd)
					rng.randf()
			"sparta":
				# (shields along its longer walls)
				var n := 2 + int(maxf(mx.x - mn.x, mx.y - mn.y) / 7.0)
				for i in n:
					var t := (i + 0.5) / n
					if along:
						shield(Vector3(lerpf(mn.x, mx.x, t), y0 + 2.2, mx.y), Vector3(0, 0, 1))
						shield(Vector3(lerpf(mn.x, mx.x, t), y0 + 2.2, mn.y), Vector3(0, 0, -1))
					else:
						shield(Vector3(mx.x, y0 + 2.2, lerpf(mn.y, mx.y, t)), Vector3(1, 0, 0))
						shield(Vector3(mn.x, y0 + 2.2, lerpf(mn.y, mx.y, t)), Vector3(-1, 0, 0))
			"mycenae":
				ring(mn, mx, y0 + 1.1, y0 + 1.3, 0.05, TRIM)   # (the gold band)
			"ionia":
				if rng.randf() < 0.4:   # (an armillary: gold rings on a post)
					box(c - Vector3(0.1, 0, 0.1), c + Vector3(0.1, 1.2, 0.1), BLACK)
					for k in 3:
						var pts: Array = []
						var radii: Array = []
						var bs := Basis(Vector3(1, 0, 0.4 * k).normalized(), 0.6 + 0.6 * k)
						for j in 13:
							pts.append(c + Vector3(0, 2.0, 0) + bs * (Vector3(cos(TAU * j / 12.0), 0, sin(TAU * j / 12.0)) * 0.8))
							radii.append(0.035)
						tube(pts, radii, 5, BLACK)
			"cyclades":
				if kind in ["house", "none"] and rng.randf() < 0.45:
					dome(c, minf(mx.x - mn.x, mx.y - mn.y) * 0.3, RED)
					set_meta("domed", true)

	## Horns of consecration at `at` (facing along x or z): a base, two horns
	## curving up and out from it (tubes).
	func horns(at: Vector3, along_x: bool, slot := HORNS, segs := 8) -> void:
		var w := Vector3(1, 0, 0) if along_x else Vector3(0, 0, 1)
		var t := Vector3(0, 0, 0.2) if along_x else Vector3(0.2, 0, 0)
		box(at - w * 0.85 - t, at + w * 0.85 + t + Vector3(0, 0.28, 0), HORNS, false, 2)
		solids.append(AABB(at - w * 0.85 - t, w * 1.7 + t * 2.0 + Vector3(0, 1.1, 0)))   # (its base and horns: walked round on a roof, not through)
		for s in [-1.0, 1.0]:
			var pts: Array = []
			var radii: Array = []
			for k in 6:
				var q := k / 5.0
				pts.append(at + w * s * (0.45 + 0.22 * q * q) + Vector3(0, 0.24 + 0.85 * q, 0))
				radii.append(lerpf(0.17, 0.05, q))
			tube(pts, radii, segs, slot)

	## A building of `storeys` from y0 put together from the building kit's
	## pieces (BuildKit - the same pieces you build with) in the town's style -
	## walk in: its footprint whole 4 m cells within mn..mx (held to its door's
	## side), a floor, walls round each storey with a doorway on side `door` (0
	## -x, 1 +x, 2 -z, 3 +z; -1 none) at `door_at` along it and windows, `rooms`:
	## partitions across its length with doorways, upper floors with stairs up to
	## them in a corner cell, a flat roof; a low parapet, the empire's crown on it
	## (horns, shields, a gold band...), its furniture (`kind`). Its roof's height.
	func block(mn: Vector2, mx: Vector2, storeys: int, y0 := 0.0, door := -1, roof_horns := true, rooms := false, kind := "house", door_at := 0.5, arches: Array = []) -> float:
		var C := BuildKit.CELL
		var nx := maxi(1, floori((mx.x - mn.x + 1.0) / C))
		var nz := maxi(1, floori((mx.y - mn.y + 1.0) / C))
		var ox := mn.x if door == 0 else (mx.x - nx * C if door == 1 else (mn.x + mx.x - nx * C) * 0.5)
		var oz := mn.y if door == 2 else (mx.y - nz * C if door == 3 else (mn.y + mx.y - nz * C) * 0.5)
		mn = Vector2(ox, oz)
		mx = mn + Vector2(nx * C, nz * C)
		if nx == 1 and nz == 1:
			storeys = 1   # (no room for stairs)
		var base := y0 + FLOOR
		var top := base + storeys * BuildKit.WALL_H
		var at := func(i: float, j: float, y: float) -> Vector3:
			return Vector3(mn.x + i * C, y, mn.y + j * C)
		var stair_r := 0 if nz >= 2 else 3   # (up along +z - or +x in a one-cell-deep block)
		var ds := float(pk("door_shift", 0.0))
		if ds != 0.0:
			door_at = clampf(door_at + ds, 0.0, 1.0)
		var wk := float(pk("windows", 1.0))
		var rp := ROOF
		if _bp != "":
			rp = paint(_bp + "roof_paint", ROOF)
		var dlen := nz if door < 2 else nx
		var dcell := clampi(roundi(door_at * (dlen - 1)), 0, dlen - 1)
		if storeys > 1 and dcell == 0 and dlen > 1 and (door in [0, 2] or (door == 1 and nx == 1) or (door == 3 and nz == 1)):
			dcell = 1   # (never into the stairwell's cell - whichever wall the door's in: room to walk in past the stairs)
		var bid := ""   # (split: the block's part - the building's own, or a room of it - its pieces parts on it)
		if split and _bid != "":
			if _bid_free:
				bid = _bid
				_bid_free = false
				use(bid)
			else:
				_count[_bid + "/rooms"] = int(_count.get(_bid + "/rooms", 0)) + 1
				bid = sub(_bid, "room%d" % int(_count[_bid + "/rooms"]), Vector3((mn.x + mx.x) * 0.5, y0, (mn.y + mx.y) * 0.5))
		var was_blk := _blk
		_blk = bid
		var pcs := []
		var names := []   # (split: each piece's part - [name, at, out])
		var pc := func(t: String, p: Vector3, r: int, nm: String, out: Vector3) -> void:
			pcs.append({"t": t, "p": [p.x, p.y, p.z], "r": r, "m": 1, "s": emp, "c": 0})
			names.append([nm, p, out])
		var hp := {}   # (a house: its rooms - a hall, a living room, a kitchen, bathrooms, bedrooms, a study: HouseRooms)
		if kind == "house" and nx * nz >= 4:
			hp = HouseRooms.plan(nx, nz, storeys, door, dcell, rng)
		var o3 := BuildKit.WALL_T * 0.5   # (the slabs out to the walls' outer faces: no slit round it between its storeys)
		for st in storeys + 1:   # (its floors and its roof: the kit's slabs, one a storey - the stairwell's cell left open)
			var y := base + st * BuildKit.WALL_H
			var sl: int = rp if st == storeys else (PALE if rp == ROOF else rp)
			var a0: Vector3 = at.call(0, 0, y) - Vector3(o3, 0, o3)
			var a1: Vector3 = at.call(nx, nz, y) + Vector3(o3, 0, o3)
			if bid != "" and st > 0:   # (its upper floors, its roof: parts of their own)
				sub(bid, "roof" if st == storeys else "floor%d" % st, Vector3((a0.x + a1.x) * 0.5, y - BuildKit.SLAB, (a0.z + a1.z) * 0.5))
			if st == 0 and y0 > 1.0:
				a1.y += 0.01   # (a room on a roof: its floor over the roof's face - level with it, the two flickered)
			if st == 0 or st == storeys:
				box(Vector3(a0.x, y - BuildKit.SLAB, a0.z), a1, sl, true, 2 if st == 0 else 0)
			elif stair_r == 0:
				box(Vector3(a0.x + o3 + C, y - BuildKit.SLAB, a0.z), a1, sl)
				box(Vector3(a0.x, y - BuildKit.SLAB, a0.z + o3 + C), Vector3(a0.x + o3 + C, y, a1.z), sl)
			else:
				box(Vector3(a0.x, y - BuildKit.SLAB, a0.z + o3 + C), a1, sl)
				box(Vector3(a0.x + o3 + C, y - BuildKit.SLAB, a0.z), Vector3(a1.x, y, a0.z + o3 + C), sl)
			if st > 0 and st < storeys:   # (the stairwell's cell open, but not under its outer walls: their floor line closed)
				box(Vector3(a0.x, y - BuildKit.SLAB, a0.z), Vector3(a0.x + o3 * 2.0, y, a0.z + o3 + C), sl)
				box(Vector3(a0.x, y - BuildKit.SLAB, a0.z), Vector3(a0.x + o3 + C, y, a0.z + o3 * 2.0), sl)
		for st in storeys:
			var y := base + st * BuildKit.WALL_H
			if st < storeys - 1:
				pc.call("stairs_spiral", at.call(0.5, 0.5, y), 0, "stairs%d" % (st + 1), Vector3.UP)   # (a spiral staircase in its corner cell: its foot and head on cell 1,0's side - HouseRooms)
				_stair_corners(at.call(0.5, 0.5, y), y)   # (its well round: the cell's corners filled - nowhere to fall off a tread into)
			if not hp.is_empty():
				HouseRooms.walls(hp, st, at, y, pc)   # (its rooms' partitions, their doorways)
			for side in 4:
				var n := nz if side < 2 else nx
				for k in n:
					var e: Vector3
					var r: int
					match side:
						0: e = at.call(0, k + 0.5, y); r = 9
						1: e = at.call(nx, k + 0.5, y); r = 3
						2: e = at.call(k + 0.5, 0, y); r = 6
						_: e = at.call(k + 0.5, nz, y); r = 0
					var t := "wall"
					if st == 0 and side == door and k == dcell:
						t = "doorway"
					elif st == 0 and side == door and k in arches:
						t = "arch"   # (a warehouse's loading arches)
					elif rng.randf() < (0.4 if st > 0 else 0.25) * wk and not (st < storeys - 1 and k == 0 and side in [0, 2]):
						t = "window"
					var outd: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][side]
					# (each window, door, arch its own part; a side's plain walls one a storey)
					pc.call(t, e, r, ("wall%d_%d" % [side, st]) if t == "wall" else ("%s%d_%d_%d" % [t, side, st, k] if t != "doorway" else "door%d" % side), outd)
			if rooms:   # (partitions every two cells along its length, a doorway in each)
				var along_x := nx >= nz
				var L := nx if along_x else nz
				var W := nz if along_x else nx
				for cut in range(2, L, 2):
					for k in W:
						var e2: Vector3 = at.call(cut, k + 0.5, y) if along_x else at.call(k + 0.5, cut, y)
						pc.call("doorway" if k == W / 2 else "wall", e2, 3 if along_x else 0, "partition%d_%d" % [cut, st], Vector3.UP)
		var own := props
		var door_k := float(pk("door_size", 1.0)) if _bp != "" and not props.is_empty() else 1.0   # (its doorway's size: its door's - TownDoors)
		if _bp != "" and not props.is_empty():   # (the building's pieces as its properties shape them: the kit's keys)
			var ws := float(pk("window_size", 1.0))
			var dz := float(pk("door_size", 1.0))
			props = {"window_width": ws, "window_height": ws, "door_width": dz, "door_height": dz,
				"cornice_height": float(pk("cornice", 1.0)), "base_course": float(pk("base_course", 1.0)), "wall_paint": int(pk("wall_paint", 0))}
		var rich := emp == "minoa"
		var hue := _wall_hue(mn, kind) if rich else 0
		for qi in pcs.size():
			var q: Dictionary = pcs[qi]
			if bid != "":
				sub(bid, names[qi][0], names[qi][1], names[qi][2])
			var v0 := verts.size()
			var res := BuildKit.emit(self, q, false, false)
			for so in res["solids"]:
				solids.append(so)
			if str(q["t"]) == "window":
				TownLamps.window(self, names[qi][1], names[qi][2], float(props.get("window_width", 1.0)), base)   # (lamplight behind some by night)
			if rich and str(q["t"]) != "stairs":
				_repaint(v0, float(q["p"][1]), hue, str(q["t"]) != "wall")
				_dress_piece(str(q["t"]), names[qi][1], names[qi][2], base, kind)
		props = own
		if bid != "":
			sub(bid, "corners", Vector3((mn.x + mx.x) * 0.5, base, (mn.y + mx.y) * 0.5))   # (the posts where its walls meet)
		for pt in BuildPlan.new(pcs, false).posts():
			var lb := Builder.new()
			lb.rng.seed = rng.randi()
			BuildKit.post(lb, Vector3(0, (pt[0] as Vector3).y, 0), float(pt[1]), int(pt[2]), emp)
			BuildKit.merge(self, lb, int(pt[4]), pt[0])   # (no block of its own: the walls either side, merged, cover it)
		if door >= 0:
			var dp: Vector3 = [at.call(0, dcell + 0.5, base), at.call(nx, dcell + 0.5, base), at.call(dcell + 0.5, 0, base), at.call(dcell + 0.5, nz, base)][door]
			doors.append([dp, [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][door], door_k])
		# Outside the walls (their faces half a wall out from the cells' edges): the parapet, the beams' ends, the crown.
		var o := Vector2(BuildKit.WALL_T * 0.5, BuildKit.WALL_T * 0.5)
		if bid != "":
			sub(bid, "roof", Vector3((mn.x + mx.x) * 0.5, top - BuildKit.SLAB, (mn.y + mx.y) * 0.5))
		if rich and rp == ROOF:   # (the parapet - low: stepped over; Minoa's: a frieze of beam ends under a pale coping, stepped out)
			ring(mn - o, mx + o, top, top + 0.3 * float(pk("parapet", 1.0)), 0.2 * float(pk("parapet_out", 1.0)), FRIEZE, true)   # (solid: what you see on a roof's edge is what you stand on)
			dress(Vector3(mn.x, top, mx.y))   # (the dice as they were: one band's throws)
			ring(mn - o, mx + o, top + 0.3 * float(pk("parapet", 1.0)), top + 0.5 * float(pk("parapet", 1.0)), 0.3 * float(pk("parapet_out", 1.0)), PALE, true)
			dressed()
		else:
			ring(mn - o, mx + o, top, top + 0.5 * float(pk("parapet", 1.0)), 0.25 * float(pk("parapet_out", 1.0)), rp, true)
		if kind in ["wing", "throne"]:
			_beam_ends(mn - o, mx + o, top - BuildKit.SLAB - 0.62)
		var n0 := [verts.size(), idx.size(), solids.size(), _marks.size(), joints.size()]
		if hp.is_empty():
			_furnish(mn, mx, base, storeys, kind)
		else:   # (its rooms furnished - and where its people sleep, eat, rest, wash and work: town_homes.gd)
			var hr: Dictionary = HouseRooms.furnish(self, hp, mn, base)
			hr["mid"] = Vector3((mn.x + mx.x) * 0.5, base, (mn.y + mx.y) * 0.5)
			hr["rect"] = Rect2(mn, mx - mn)
			hr["n"] = homes.size()
			homes.append(hr)
		if int(pk("furnish", 0)) == 1:   # (empty: what it put in taken out again - the dice thrown the same)
			verts.resize(n0[0]); norms.resize(n0[0]); cols.resize(n0[0]); idx.resize(n0[1])
			solids.resize(n0[2]); _marks.resize(n0[3]); joints.resize(n0[4])
		if roof_horns or emp in ["sparta", "mycenae"]:
			if bid != "":
				sub(bid, "crown", Vector3((mn.x + mx.x) * 0.5, top, (mn.y + mx.y) * 0.5))
			_crown(mn - o, mx + o, base, top, kind)
		if not rich:
			var faces := []
			for qi in pcs.size():
				if absf((names[qi][2] as Vector3).y) < 0.5:
					faces.append([str(pcs[qi]["t"]), names[qi][1], names[qi][2]])
			(load(FORM) as GDScript).call("walls", self, mn, mx, y0, base, top, faces)
			set_meta("block_rect", [mn, mx, top])
		if rich and kind in ["house", "none", "wing", "shrine"]:   # (its outside's own geometry - ledges, frames, a porch: town_facade.gd)
			var outer := []
			for qi in pcs.size():
				if absf((names[qi][2] as Vector3).y) < 0.5:
					outer.append([str(pcs[qi]["t"]), names[qi][1], names[qi][2]])
			(load(FACADE) as GDScript).call("walls", self, mn, mx, y0, storeys, door, dcell, outer, kind in ["house", "none"])
			set_meta("block_rect", [mn, mx, top])
		if rich:
			_dress_block(mn, mx, y0, top, kind, door, dcell, roof_horns)
		if bid != "":
			use(bid)
		_blk = was_blk
		return top


	## A spiral staircase's well made round (block): the four corners of its square cell, between the treads' round edge
	## (BuildKit's stairs_spiral, radius 1.8) and the cell's sides, filled with masonry from this storey's floor up to the
	## next one's - drawn and solid alike. Without them, a body that strayed off a tread's outer edge near a corner dropped
	## into a pocket between the walls and the treads overhead and was held there (2026-12-10 playtest); upstairs those
	## corners were open holes down the well. Each corner CORNER_SPAN degrees either side of the diagonal, in slices
	## (convex prisms): its open sides - the foot's and the head's, on cell 1,0's side - stay clear.
	const CORNER_SPAN := 22.0
	func _stair_corners(c: Vector3, y: float) -> void:
		var R := 1.8 * float(pv("spiral_radius", 1.0)) - 0.02   # (a touch under the treads: no slit between)
		var h := BuildKit.CELL * 0.5
		var slot: int = BuildKit.slots(1, emp)["body"]
		var top := y + BuildKit.WALL_H - 0.005   # (just under the next floor's edge strips: no flicker)
		var dice := rng.state   # (the town's dice as they were after: its layout the same as before these)
		var me: Variant = self   # (untyped: the live reload's side compile takes its own Builder for another)
		for k in 4:
			var mid := 45.0 + 90.0 * k
			var cuts := [mid - CORNER_SPAN, mid - CORNER_SPAN * 0.5, mid, mid + CORNER_SPAN * 0.5, mid + CORNER_SPAN]
			for i in 4:
				var a := deg_to_rad(cuts[i])
				var b := deg_to_rad(cuts[i + 1])
				var ua := Vector2(cos(a), sin(a))
				var ub := Vector2(cos(b), sin(b))
				# (round edge to the cell's side along each cut - the diagonal's cut meets its very corner)
				var poly := PackedVector2Array([ua * R, ua * (h / maxf(absf(ua.x), absf(ua.y))), ub * (h / maxf(absf(ub.x), absf(ub.y))), ub * R])
				var wp := PackedVector2Array()
				for q in poly:
					wp.append(q + Vector2(c.x, c.z))
				BuildKit.prism(me, wp, y, top, slot)
				solids.append(CosmosSolids.Prism.new(wp, y, top))
		rng.state = dice


	## (Rich towns) A building's wall colour (the painted walls' field - the shader's): 0 ochre plaster, 1 red ochre,
	## 3 lime white, 4 a blue wash - by where it stands; the palace's throne room red.
	func _wall_hue(mn: Vector2, kind: String) -> int:
		if kind == "throne":
			return 1
		var k := hash([roundi(mn.x * 10.0), roundi(mn.y * 10.0), 77]) % 100
		if kind in ["wing", "shrine"]:
			return 1 if k < 45 else (3 if k < 60 else 0)
		return 0 if k < 46 else (1 if k < 72 else (3 if k < 90 else 4))

	## (Rich towns) A kit piece's faces (from vertex `v0` on) dressed: its plaster a painted wall (the storey's foot `y`
	## and the house's colour `hue` in its colours - the shader paints it by them), an opening's timber frame gilt.
	func _repaint(v0: int, y: float, hue: int, opening: bool) -> void:
		var wall := WALL / 255.0
		var wood := WOOD / 255.0
		var foot := fposmod(y, 8.0) / 8.0
		if nat != null:
			nat.repaint(cols, v0, foot, hue, opening, WALL, PAINTED, WOOD, GILT)
			return
		for k in range(v0, verts.size()):
			var c := cols[k]
			if absf(c.r - wall) < 0.001:
				cols[k] = Color(PAINTED / 255.0, (hue * 32 + int(c.g * 31.0)) / 255.0, foot, c.a)
			elif opening and absf(c.r - wood) < 0.001:
				cols[k] = Color(GILT / 255.0, c.g, c.b, c.a)

	## (Rich towns, split) What's drawn next: the block's (or the building's) ornament `name`, a part of its own
	## ("houses#3-planter1"), joined at `at`.
	func dsub(name: String, at: Vector3, dir := Vector3.UP) -> void:
		var par := _blk if _blk != "" else _bid
		if not split or par == "":
			return
		var key := par + "/" + name
		_count[key] = int(_count.get(key, 0)) + 1
		sub(par, "%s%d" % [name, int(_count[key])], at, dir)

	## (Rich towns) A kit piece just put (`t`, at `p`, its outside along `out`) dressed: a window barred (the ground
	## floor's) or glazed in a gilt cross (upstairs, the palace's - blue glass, lit from within by night); a plain
	## outer wall now and then a fresco - more on the palace and the shrine, fewer upstairs.
	func _dress_piece(t: String, p: Vector3, out: Vector3, base: float, kind: String) -> void:
		if absf(out.y) > 0.5:
			return   # (a partition)
		var grand := kind in ["wing", "throne", "shrine"]
		var k := hash([roundi(p.x * 10.0), roundi(p.y * 10.0), roundi(p.z * 10.0), 5]) % 1000
		var up := p.y > base + 0.5
		dress(p)
		if t == "window":
			var ws := float(pk("window_size", 1.0))
			var rt := Vector3.UP.cross(out).normalized().abs()
			var th := out.abs() * 0.03
			var c := p + Vector3(0, 1.0 + 0.5 * ws, 0)
			var hw := 0.7 * ws - 0.06
			var hh := 0.5 * ws - 0.01
			var ends := (16 | 32) if rt.x > 0.5 else (4 | 8)
			if grand or (up and k < 620):
				box(c - rt * 0.03 - th - Vector3(0, hh, 0), c + rt * 0.03 + th + Vector3(0, hh, 0), GILT, false, 1 | 2)
				box(c - rt * hw - th - Vector3(0, 0.03, 0), c + rt * hw + th + Vector3(0, 0.03, 0), GILT, false, ends)
				var a := c - rt * hw - Vector3(0, hh, 0)
				var b := c + rt * hw - Vector3(0, hh, 0)
				var col := Color(GLASS / 255.0, rng.randf(), 0.0)
				quad(a + out * 0.01, b + out * 0.01, b + out * 0.01 + Vector3(0, hh * 2.0, 0), a + out * 0.01 + Vector3(0, hh * 2.0, 0), out, col)
				quad(a - out * 0.01, b - out * 0.01, b - out * 0.01 + Vector3(0, hh * 2.0, 0), a - out * 0.01 + Vector3(0, hh * 2.0, 0), -out, col)
			else:
				for sx: float in [-0.34, 0.0, 0.34]:
					var cb := c + rt * (sx * ws)
					box(cb - rt * 0.022 - th * 0.7 - Vector3(0, hh, 0), cb + rt * 0.022 + th * 0.7 + Vector3(0, hh, 0), DARK, false, 1 | 2)
				box(c - rt * hw - th * 0.7 - Vector3(0, 0.022, 0), c + rt * hw + th * 0.7 + Vector3(0, 0.022, 0), DARK, false, ends)
		elif t == "wall" and k < 1000.0 * (0.5 if grand else 0.26) * (0.5 if up else 1.0):
			var at := p + Vector3(0, 1.62, 0) + out * (BuildKit.WALL_T * 0.5 + 0.008)
			dsub("painting", at, out)
			hang([P_DOLPHINS, P_BULL, P_LILIES, P_SHIELDS][(k / 7) % 4], at, 2.0, 1.0, out)
		dressed()

	## (Rich towns) A block dressed once it stands: what's by its door (planters - a cypress, a flowering bush -, a jar,
	## a brazier, a bench; an awning over it now and then), on a house's roof (a skylight of blue glass, a roof garden,
	## an awning over a bench), along a palace wing's (rows of horns).
	func _dress_block(mn: Vector2, mx: Vector2, y0: float, top: float, kind: String, door: int, dcell: int, crowned: bool) -> void:
		var C := BuildKit.CELL
		var grand := kind in ["wing", "throne", "shrine"]
		dress(Vector3(mn.x, top, mn.y))
		if door >= 0 and kind != "logistics":
			var out: Vector3 = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK][door]
			var dp: Vector3 = [Vector3(mn.x, y0, mn.y + (dcell + 0.5) * C), Vector3(mx.x, y0, mn.y + (dcell + 0.5) * C),
				Vector3(mn.x + (dcell + 0.5) * C, y0, mn.y), Vector3(mn.x + (dcell + 0.5) * C, y0, mx.y)][door]
			var rt := Vector3.UP.cross(out).normalized()
			for sd: float in [-1.0, 1.0]:
				var at: Vector3 = dp + out * 0.78 + rt * (sd * 1.45)
				var roll := rng.randi() % 10
				if grand and roll >= 6:
					roll = 5   # (the palace's, the shrine's: fire by their doors)
				match roll:
					0, 1:
						dsub("planter", at)
						planter(at, 0)
					2, 3:
						dsub("planter", at)
						planter(at, 1)
					4:
						dsub("door_jar", at)
						_jar(at)
					5:
						dsub("brazier", at)
						brazier(at)
					6:
						var bt: Vector3 = dp + out * 0.52 + rt * (sd * 2.0)
						dsub("bench", bt)
						bench(bt, absf(rt.x) > 0.5, 1.5)
			if kind == "house" and rng.randf() < 0.34 and (load(FACADE) as GDScript).call("front_of", mn, (mx.y - mn.y) if door < 2 else (mx.x - mn.x)) == 2:   # (none under a porch)
				var top_at := dp + Vector3(0, FLOOR + DOOR_H + 0.42, 0) + out * (BuildKit.WALL_T * 0.5 + 0.02)
				dsub("awning", top_at, out)
				awning(top_at, out, 2.5, 1.4)
		if kind == "house" and mx.x - mn.x >= 7.9 and mx.y - mn.y >= 7.9:
			# (on its roof - the corner an upper storey and a pergola leave free)
			var rc := Vector3(mx.x - 2.1, top, mn.y + 2.1)
			var roll := rng.randf()
			if roll < 0.24:
				dsub("skylight", rc)
				skylight(rc, 0.8)
			elif roll < 0.5:
				dsub("roof_garden", rc)
				planter(rc + Vector3(1.2, 0, -1.2), 1)
				planter(rc + Vector3(-0.1, 0, -1.2), 0, 0.75)
				planter(rc + Vector3(1.2, 0, 0.1), 1)
			elif roll < 0.7:
				dsub("roof_awning", rc)
				for qx: float in [-1.2, 1.2]:
					for qz: float in [-1.2, 1.2]:
						var pp: Vector3 = rc + Vector3(qx, 0, qz)
						box(pp - Vector3(0.05, 0, 0.05), pp + Vector3(0.05, 2.15 if qz < 0.0 else 1.85, 0.05), WOOD, true, 1 | 2)
				var a := rc + Vector3(-1.35, 1.87, 1.35)
				var b := rc + Vector3(1.35, 1.87, 1.35)
				var c := rc + Vector3(1.35, 2.17, -1.35)
				var d := rc + Vector3(-1.35, 2.17, -1.35)
				picture(P_AWNING, a, b, c, d, Vector3(0, 1, 0.11).normalized())
				picture(P_AWNING, a, b, c, d, Vector3(0, -1, -0.11).normalized())
				bench(rc + Vector3(0, 0, -0.7), true, 1.6)
		if kind in ["wing", "throne"] and crowned:
			# (horns in rows along its roof's longer edges - not its middle: the crown's; light wells down its middle)
			var along := (mx.x - mn.x) > (mx.y - mn.y)
			var L := (mx.x - mn.x) if along else (mx.y - mn.y)
			var nw := int(L / 9.0)
			for i in nw:
				var u := (i + 0.5) / nw
				var wc := Vector3(lerpf(mn.x, mx.x, u) if along else (mn.x + mx.x) * 0.5, top, (mn.y + mx.y) * 0.5 if along else lerpf(mn.y, mx.y, u))
				dsub("light_well", wc)
				skylight(wc, 1.1)
			var n := int(L / 8.0)
			var rows := 0
			for i in n:
				var u := (i + 0.5) / n
				if absf(u - 0.5) * L < 2.2:
					continue
				for e in 2:
					rows += 1
					var at: Vector3 = Vector3(lerpf(mn.x, mx.x, u), top, mn.y + 0.5 if e == 0 else mx.y - 0.5) if along else Vector3(mn.x + 0.5 if e == 0 else mx.x - 0.5, top, lerpf(mn.y, mx.y, u))
					if rows == 1:
						dsub("horn_rows", at)
					horns(at, along, GILT if kind == "throne" else HORNS, 5)
		dressed()

	## A skylight on a roof at `at` (a light well's top): a low lantern of blue glass, `r` half across, a gilt cross
	## over it, a pale kerb round its foot - lit from within by night.
	func skylight(at: Vector3, r := 0.8) -> void:
		box(at + Vector3(-r, 0, -r), at + Vector3(r, 0.42, r), GLASS, true, 2)
		box(at + Vector3(-r - 0.1, 0, -r - 0.1), at + Vector3(r + 0.1, 0.1, r + 0.1), PALE, false, 1 | 2)
		box(at + Vector3(-r - 0.06, 0.42, -0.05), at + Vector3(r + 0.06, 0.47, 0.05), GILT, false, 2)
		box(at + Vector3(-0.05, 0.42, -r - 0.06), at + Vector3(0.05, 0.47, r + 0.06), GILT, false, 2)

	## A planter at `at`: a stone trough banded with spirals, a cypress in it (`what` 0) or a flowering bush (1);
	## `k` its size.
	func planter(at: Vector3, what: int, k := 1.0) -> void:
		var r := 0.42 * k
		box(at + Vector3(-r, 0, -r), at + Vector3(r, 0.5, r), FRESCO, false, 1 | 2)   # (half a metre: the band's spirals whole)
		box(at + Vector3(-r - 0.04, 0.5, -r - 0.04), at + Vector3(r + 0.04, 0.58, r + 0.04), PALE, false)
		var soil := at + Vector3(0, 0.58, 0)
		if what == 0:
			lathe(soil, [Vector2(0.14 * k, 0.0), Vector2(0.3 * k, 0.45 * k), Vector2(0.28 * k, 1.3 * k), Vector2(0.14 * k, 2.4 * k), Vector2(0.0, 3.0 * k)], 7, LEAF, false)
			solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, 2.6 * k, r * 2.0)))
		else:
			lathe(soil, [Vector2(0.24 * k, 0.0), Vector2(0.46 * k, 0.26 * k), Vector2(0.38 * k, 0.52 * k), Vector2(0.0, 0.7 * k)], 7, [LEAF, BLOOM, BLOOM], false)
			solids.append(AABB(at - Vector3(r, 0, r), Vector3(r * 2.0, 1.1, r * 2.0)))

	## A cypress standing in the ground at `at`, `h` tall.
	func cypress(at: Vector3, h := 4.2) -> void:
		if hot:
			return   # (a lava world's town: no trees)
		box(at + Vector3(-0.07, 0, -0.07), at + Vector3(0.07, h * 0.14, 0.07), WOOD, false, 1 | 2)
		lathe(at + Vector3(0, h * 0.1, 0), [Vector2(0.12, 0.0), Vector2(h * 0.105, h * 0.14), Vector2(h * 0.095, h * 0.45), Vector2(h * 0.05, h * 0.75), Vector2(0.0, h * 0.9)], 7, LEAF, false)
		solids.append(AABB(at - Vector3(0.3, 0, 0.3), Vector3(0.6, h * 0.8, 0.6)))

	## A tripod brazier at `at`, burning: three gilt legs, its bowl, the flame.
	func brazier(at: Vector3, k := 1.0) -> void:
		for j in 3:
			var a := TAU * j / 3.0 + 0.5
			var d := Vector3(cos(a), 0, sin(a))
			tube([at + d * (0.36 * k), at + d * (0.1 * k) + Vector3(0, 0.8 * k, 0)], [0.035 * k, 0.03 * k], 4, GILT)
		lathe(at + Vector3(0, 0.72 * k, 0), [Vector2(0.08 * k, 0.0), Vector2(0.3 * k, 0.16 * k), Vector2(0.37 * k, 0.3 * k), Vector2(0.3 * k, 0.3 * k)], 8, GILT, false)
		lathe(at + Vector3(0, 1.0 * k, 0), [Vector2(0.3 * k, 0.0), Vector2(0.0, 0.03 * k)], 8, DARK, false)   # (its coals)
		lathe(at + Vector3(0.03 * k, 1.0 * k, 0), [Vector2(0.2 * k, 0.0), Vector2(0.21 * k, 0.1 * k), Vector2(0.1 * k, 0.3 * k), Vector2(0.035 * k, 0.48 * k), Vector2(0.0, 0.62 * k)], 6, BuildKit.FLAME, false)
		lathe(at + Vector3(-0.1 * k, 1.0 * k, 0.06 * k), [Vector2(0.11 * k, 0.0), Vector2(0.09 * k, 0.14 * k), Vector2(0.0, 0.36 * k)], 5, BuildKit.FLAME, false)
		solids.append(AABB(at - Vector3(0.36, 0, 0.36) * k, Vector3(0.72 * k, 1.1 * k, 0.72 * k)))

	## A stone bench at `at` (its middle, on the ground), along x or z, `L` long.
	func bench(at: Vector3, along_x: bool, L := 1.8) -> void:
		var a := Vector3(L * 0.5, 0, 0.23) if along_x else Vector3(0.23, 0, L * 0.5)
		box(at - a + Vector3(0, 0.36, 0), at + a + Vector3(0, 0.47, 0), PALE, false)
		for sd: float in [-1.0, 1.0]:
			var c := at + (Vector3(sd * (L * 0.5 - 0.25), 0, 0) if along_x else Vector3(0, 0, sd * (L * 0.5 - 0.25)))
			var q := Vector3(0.11, 0, 0.19) if along_x else Vector3(0.19, 0, 0.11)
			box(c - q, c + q + Vector3(0, 0.36, 0), STONE, false, 1 | 2)
		solids.append(AABB(at - a, a * 2.0 + Vector3(0, 0.47, 0)))

	## A banner on a gilt pole at `at`: the double axe on red cloth, facing `n` (level) and the other way.
	func banner(at: Vector3, n: Vector3, h := 4.4) -> void:
		var rt := Vector3.UP.cross(n).normalized().abs()
		box(at + Vector3(-0.15, 0, -0.15), at + Vector3(0.15, 0.22, 0.15), STONE, false, 2)
		box(at + Vector3(-0.04, 0.22, -0.04), at + Vector3(0.04, h, 0.04), GILT, false, 1 | 2)
		var top := at + Vector3(0, h - 0.3, 0)
		box(top - rt * 0.52 - n.abs() * 0.03 - Vector3(0, 0.03, 0), top + rt * 0.52 + n.abs() * 0.03 + Vector3(0, 0.03, 0), GILT, false)
		lathe(at + Vector3(0, h, 0), [Vector2(0.04, 0.0), Vector2(0.11, 0.1), Vector2(0.0, 0.26)], 6, GILT, false)
		var mid := top - Vector3(0, 0.03 + 0.95, 0)
		hang(P_BANNER, mid + n * 0.05, 0.95, 1.9, n)
		hang(P_BANNER, mid - n * 0.05, 0.95, 1.9, -n)
		solids.append(AABB(at - Vector3(0.15, 0, 0.15), Vector3(0.3, h, 0.3)))

	## An awning out from a wall: striped cloth from `at` (the wall's face, the cloth's top edge's middle) out along
	## `n` and down a little, `w` wide, `d` out - on two struts.
	func awning(at: Vector3, n: Vector3, w := 2.6, d := 1.5) -> void:
		var rt := Vector3.UP.cross(n).normalized() * (w * 0.5)
		var drop := Vector3(0, -0.42, 0)
		var a := at - rt
		var b := at + rt
		var c := b + n * d + drop
		var e := a + n * d + drop
		var nn := (Vector3.UP * d + n * 0.42).normalized()
		picture(P_AWNING, e, c, b, a, nn)
		picture(P_AWNING, e, c, b, a, -nn)
		for q in [[a, e], [b, c]]:
			tube([(q[0] as Vector3) - Vector3(0, 0.95, 0), (q[1] as Vector3)], [0.03, 0.025], 4, WOOD)

	## The palace's frieze: the round ends of its roof beams in a row round
	## the top of its walls, under the cornice.
	func _beam_ends(mn: Vector2, mx: Vector2, y: float) -> void:
		var o := 0.06
		var sides := [[Vector3(mn.x, y, mn.y - o), Vector3(1, 0, 0), mx.x - mn.x, Vector3(0, 0, -1)],
			[Vector3(mn.x, y, mx.y + o), Vector3(1, 0, 0), mx.x - mn.x, Vector3(0, 0, 1)],
			[Vector3(mn.x - o, y, mn.y), Vector3(0, 0, 1), mx.y - mn.y, Vector3(-1, 0, 0)],
			[Vector3(mx.x + o, y, mn.y), Vector3(0, 0, 1), mx.y - mn.y, Vector3(1, 0, 0)]]
		for sd in sides:
			var n := int((sd[2] - 0.6) / 0.62)
			for i in n:
				disc(sd[0] + sd[1] * (0.3 + (sd[2] - 0.6) * (i + 0.5) / n), sd[3], 0.13, 0.12, WOOD, 7)

	## A band round the outside of the walls (out `o`), y0..y1: four boxes, none inside. Solid (a roof's parapet): open
	## where a stair comes up onto the roof (the meta "parapet_gap", a Rect2 - the palace's grand staircase), and a slit
	## narrower than a body between it and a taller neighbour's wall (the palace's blocks, 0.6 m apart) bridged - a
	## coping across, stood on: never a ledge over a crack to drop into, squeezed between two walls and out through one.
	func ring(mn: Vector2, mx: Vector2, y0: float, y1: float, o: float, slot: int, solid := false) -> void:
		var sides := [[Vector3(mn.x - o, y0, mn.y - o), Vector3(mx.x + o, y1, mn.y), Vector3.FORWARD],
			[Vector3(mn.x - o, y0, mx.y), Vector3(mx.x + o, y1, mx.y + o), Vector3.BACK],
			[Vector3(mn.x - o, y0, mn.y), Vector3(mn.x, y1, mx.y), Vector3.LEFT],
			[Vector3(mx.x, y0, mn.y), Vector3(mx.x + o, y1, mx.y), Vector3.RIGHT]]
		var gap: Rect2 = get_meta("parapet_gap", Rect2()) if solid and has_meta("parapet_gap") else Rect2()
		var dice := rng.state   # (the town's dice as with four boxes: its layout the same, gap or bridge or not)
		var rolled: bool = o >= 0.2 and y1 - y0 > 0.15 and slot != FRIEZE and not emp in ["", "dungeon", "cave", "pirates"]   # (a parapet: a rounded roll, its corners turned - town_form.gd)
		if rolled:
			(load(FORM) as GDScript).call("parapet", self, mn, mx, y0, y1, o, slot, gap)
		for sd in sides:
			var a: Vector3 = sd[0]
			var b: Vector3 = sd[1]
			var n: Vector3 = sd[2]
			var pieces := [[a, b]]
			if gap.has_area() and Rect2(a.x, a.z, b.x - a.x, b.z - a.z).intersects(gap):
				pieces = []   # (cut along its length: either side of the stair's head)
				var ax := Vector3(1, 0, 0) if n.x == 0.0 else Vector3(0, 0, 1)
				var g0 := gap.position.x if ax.x > 0.0 else gap.position.y
				var g1 := gap.end.x if ax.x > 0.0 else gap.end.y
				if g0 > a.dot(ax) + 0.05:
					pieces.append([a, b - ax * (b.dot(ax) - g0)])
				if g1 < b.dot(ax) - 0.05:
					pieces.append([a + ax * (g1 - a.dot(ax)), b])
			for pc in pieces:
				if rolled:
					if solid:
						solids.append(AABB(pc[0], pc[1] - pc[0]))
				else:
					box(pc[0], pc[1], slot, solid)
				if solid:
					_slit_bridge(pc[0], pc[1], n, slot)
		rng.state = dice
		for k in 4:
			rng.randf()

	## (ring) A solid parapet's side a..b (outward `n`): a taller wall just past it (a slit under a body's width - 1 m)
	## bridged with the same coping, its face to that wall's, along the stretch they share.
	func _slit_bridge(a: Vector3, b: Vector3, n: Vector3, slot: int) -> void:
		var ax := 0 if n.x != 0.0 else 2   # (out along x or z)
		var al := 2 - ax                    # (along it)
		var face := b[ax] if n[ax] > 0.0 else a[ax]
		for i in (nat.slits(solids, a, b, n) if nat != null else range(solids.size())):
			if not (solids[i] is AABB):
				continue
			var w: AABB = solids[i]
			if w.size.y < 1.0 or w.position.y > a.y + 0.05 or w.end.y < b.y - 0.05:
				continue   # (not a wall rising past it)
			var near := w.position[ax] - face if n[ax] > 0.0 else face - w.end[ax]
			var lo := maxf(a[al], w.position[al])
			var hi := minf(b[al], w.end[al])
			if near <= 0.01 or near >= 1.0 or hi - lo < 0.05:
				continue
			var p0 := a
			var p1 := b
			p0[al] = lo
			p1[al] = hi
			if n[ax] > 0.0:
				p0[ax] = face
				p1[ax] = w.position[ax]
			else:
				p0[ax] = w.end[ax]
				p1[ax] = face
			box(p0, p1, slot)

	## What's in it: a house's hearth, bench, jars and beds upstairs; a palace
	## wing's benches and jars - the throne room's throne; a shrine's altar.
	func _furnish(mn: Vector2, mx: Vector2, y0: float, storeys: int, kind: String) -> void:
		var T := WALL_T + 0.05
		var c := (mn + mx) * 0.5
		match kind:
			"house":
				sub(_blk, "hearth", Vector3(c.x, y0, mx.y - T - 0.5))
				box(Vector3(c.x - 0.6, y0, mx.y - T - 1.0), Vector3(c.x + 0.6, y0 + 0.5, mx.y - T), STONE)          # (the hearth)
				box(Vector3(c.x - 0.25, y0 + 0.5, mx.y - T - 0.6), Vector3(c.x + 0.25, y0 + 0.55, mx.y - T - 0.4), RED, false)
				sub(_blk, "bench", Vector3(mx.x - T - 0.25, y0, (mn.y + mx.y) * 0.5))
				box(Vector3(mx.x - T - 0.5, y0, mn.y + T + 1.0), Vector3(mx.x - T, y0 + 0.45, mx.y - T - 1.5), WOOD)  # (a bench)
				sub(_blk, "jar", Vector3(mx.x - T - 0.6, y0, mx.y - T - 0.6))
				_jar(Vector3(mx.x - T - 0.6, y0, mx.y - T - 0.6))
				if storeys > 1:
					var ys := y0 + BuildKit.WALL_H
					sub(_blk, "bed", Vector3(mx.x - T - 0.5, ys, mx.y - T - 1.1))
					box(Vector3(mx.x - T - 1.0, ys, mx.y - T - 2.2), Vector3(mx.x - T, ys + 0.45, mx.y - T), WOOD)     # (a bed)
					box(Vector3(mx.x - T - 0.95, ys + 0.45, mx.y - T - 2.15), Vector3(mx.x - T - 0.05, ys + 0.55, mx.y - T - 0.05), PALE, false)
			"wing":
				sub(_blk, "bench", Vector3(mn.x + T + 0.25, y0, (mn.y + mx.y) * 0.5))
				box(Vector3(mn.x + T, y0, mn.y + T + (BuildKit.CELL if storeys > 1 else 1.0)), Vector3(mn.x + T + 0.5, y0 + 0.45, mx.y - T - 1.0), STONE)
				for k in 3:
					sub(_blk, "jar%d" % (k + 1), Vector3(mx.x - T - 0.6, y0, mn.y + T + 1.0 + k * 1.3))
					_jar(Vector3(mx.x - T - 0.6, y0, mn.y + T + 1.0 + k * 1.3))
			"throne":
				# The throne against the back wall, gypsum, benches either side, griffins painted behind it.
				var b := Vector3(mn.x + T, y0, c.y)
				sub(_blk, "throne", b)
				box(b + Vector3(0, 0, -0.5), b + Vector3(0.7, 0.5, 0.5), PALE)
				box(b + Vector3(0, 0.5, -0.5), b + Vector3(0.15, 1.6, 0.5), PALE)
				for sd in [-1.0, 1.0]:
					sub(_blk, "bench%d" % (1 if sd < 0.0 else 2), b + Vector3(0.25, 0, 2.2 * sd))
					box(b + Vector3(0, 0, 0.9 * sd), b + Vector3(0.5, 0.45, 3.5 * sd), STONE)
					sub(_blk, "fresco%d" % (1 if sd < 0.0 else 2), Vector3(mn.x + BuildKit.WALL_T * 0.5, y0 + 1.0, c.y + 1.85 * sd), Vector3.RIGHT)
					box(Vector3(mn.x + BuildKit.WALL_T * 0.5, y0 + 1.0, c.y + 0.7 * sd), Vector3(mn.x + BuildKit.WALL_T * 0.5 + 0.03, y0 + 2.4, c.y + 3.0 * sd), FRESCO, false)
			"shrine":
				sub(_blk, "altar", Vector3(c.x, y0, c.y))
				box(Vector3(c.x - 0.8, y0, c.y - 0.5), Vector3(c.x + 0.8, y0 + 1.0, c.y + 0.5), HORNS)
				sub(_blk, "offering", Vector3(c.x, y0 + 1.0, c.y))
				_sacred(Vector3(c.x, y0 + 1.0, c.y))
			"logistics":
				_warehouse(mn, mx, y0)
			"office_vendor":
				_ore_desk(mn, mx, y0)

	## Steps from `at` along `dir` (unit x or z), `n` of them, rising `rise`
	## each, `w` wide - each a block you walk up onto.
	func stairs(at: Vector3, dir: Vector3, n: int, w: float, rise := 0.4, run := 0.55) -> void:
		var side := Vector3(dir.z, 0, dir.x).abs() * w * 0.5
		for i in n:
			var p := at + dir * (i * run)
			var q := p + dir * run
			var mn := Vector3(minf(p.x, q.x), at.y, minf(p.z, q.z)) - side
			var mx := Vector3(maxf(p.x, q.x), at.y + (i + 1) * rise, maxf(p.z, q.z)) + side
			box(mn, mx, STONE)

	## The palace: one massive building round a court 36 x 24 - its throne room, assembly and baths (town_palace.gd) -,
	## a colonnade, gateways, stairs.
	func palace(c: Vector3) -> void:
		var cx := 18.0
		var cz := 12.0
		taken.append(Rect2(c.x - cx - 18, c.z - cz - 18, (cx + 18) * 2, (cz + 18) * 2))
		box(Vector3(c.x - cx, -0.3, c.z - cz), Vector3(c.x + cx, 0.08, c.z + cz), PALE, false)   # (the court's gypsum)
		_bid_free = false   # (split: the court the palace itself, its wings rooms on it)
		# The palace's halls (town_palace.gd): west the throne room, east the assembly, north the baths - and their rooms.
		# (blocks that would touch stand 0.6 m apart: their cornices meet, never overlap)
		var pb := _bid
		PALACE.build(self, c)
		# The colonnade before the west range (the throne room's door).
		for i in 6:
			sub(pb, "column%d" % (i + 1), Vector3(c.x - cx + 2.6, 0.08, c.z - cz + 2.0 + i * 4.0))
			column(Vector3(c.x - cx + 2.6, 0.08, c.z - cz + 2.0 + i * 4.0), STOREY, 0.32, emp == "minoa")
		sub(pb, "colonnade", Vector3(c.x - cx + 1.8, STOREY, c.z))
		box(Vector3(c.x - cx, STOREY, c.z - cz), Vector3(c.x - cx + 3.6, STOREY + 0.45, c.z + cz), TRIM, false)
		# The south wings, a gap for the way in.
		set_meta("parapet_gap", Rect2(c.x - 8.0, c.z + cz - 1.0, 3.0, 2.0))   # (its parapet open over the grand staircase's head - below)
		var s_top := block(Vector2(c.x - cx + 0.6, c.z + cz), Vector2(c.x - 5, c.z + cz + 14), 1, 0.0, 2, true, false, "wing", 0.2)
		remove_meta("parapet_gap")
		block(Vector2(c.x + 5, c.z + cz), Vector2(c.x + cx - 0.6, c.z + cz + 14), 1, 0.0, 2, true, false, "wing")
		# The gateways (north and south): columns and a lintel.
		var gn := 0
		for z in [c.z + cz + 7.0, c.z - cz - 7.0]:
			for x in [c.x - 2.0, c.x + 2.0]:
				gn += 1
				sub(pb, "gate_column%d" % gn, Vector3(x, 0, z))
				column(Vector3(x, 0, z), STOREY, 0.32, emp == "minoa")
		sub(pb, "gate_lintel", Vector3(c.x, STOREY, c.z + cz + 7.0))
		box(Vector3(c.x - 5, STOREY, c.z + cz), Vector3(c.x + 5, STOREY + 0.6, c.z + cz + 14), TRIM, false)
		if (load(FORM) as GDScript).call("on", emp):   # (vaulted over)
			(load(FORM) as GDScript).call("gable", self, Vector2(c.x - 4.8, c.z + cz + 0.5), Vector2(c.x + 4.8, c.z + cz + 13.5), STOREY + 0.65, 2.0, "barrel", RED if emp in ["cyclades", "ionia"] else ROOF, PALE, TRIM, 0.2, 1, true)
		# The grand staircase: from the court up onto the south wing's roof.
		sub(pb, "staircase", Vector3(c.x - 6.5, 0.08, c.z + cz - 5.6), Vector3.BACK)
		stairs(Vector3(c.x - 6.5, 0.08, c.z + cz - 5.6), Vector3(0, 0, 1), 10, 3.0, (s_top - 0.08) / 10.0, 0.56)
		# The altar in the court, with horns.
		sub(pb, "altar", Vector3(c.x, 0, c.z))
		box(Vector3(c.x - 1.2, 0, c.z - 1.2), Vector3(c.x + 1.2, 1.0, c.z + 1.2), HORNS)
		sub(pb, "altar_horns", Vector3(c.x, 1.0, c.z))
		_sacred(Vector3(c.x, 1.0, c.z))
		if emp == "minoa":
			_dress_palace(c, cx, cz, pb, s_top)
		for p in [Vector3(c.x + 8, 0, c.z + 6), Vector3(c.x - 8, 0, c.z - 6), Vector3(c.x + 10, 0, c.z - 8), Vector3(c.x - 10, 0, c.z + 8)]:
			spots.append(p)
		spots.append(Vector3(c.x, 0, c.z + cz + 20))
		spots.append(Vector3(c.x, 0, c.z - cz - 20))

	## (Rich towns) The palace's court and gates dressed: a medallion in the paving under the altar, braziers by it,
	## cypresses in great planters at the court's corners, benches and a row of jars along its walls, the double axe's
	## banners by the gateways and gilt horns over them, a gilt rail up the grand staircase.
	func _dress_palace(c: Vector3, cx: float, cz: float, pb: String, s_top: float) -> void:
		var was := _blk
		_blk = pb
		dress(c)
		var y := 0.08
		dsub("medallion", c + Vector3(0, y, 0))
		picture(P_MEDALLION, c + Vector3(-5.5, y + 0.012, 5.5), c + Vector3(5.5, y + 0.012, 5.5), c + Vector3(5.5, y + 0.012, -5.5), c + Vector3(-5.5, y + 0.012, -5.5), Vector3.UP)
		for sd: float in [-1.0, 1.0]:
			dsub("brazier", c + Vector3(0, y, sd * 3.4))
			brazier(c + Vector3(0, y, sd * 3.4), 1.25)
			for sx: float in [-1.0, 1.0]:
				var pc := Vector3(c.x + (cx - 2.2 if sx > 0.0 else -cx + 5.6), y, c.z + sd * (cz - 2.2))
				dsub("cypress", pc)
				planter(pc, 0, 1.5)
			dsub("bench", Vector3(c.x + cx - 0.75, y, c.z + sd * 8.0))
			bench(Vector3(c.x + cx - 0.75, y, c.z + sd * 8.0), false, 2.4)
			# (the gateways: banners outside them, horns over their lintels)
			var gz := c.z + sd * (cz + 14.9)
			for sx: float in [-1.0, 1.0]:
				dsub("banner", Vector3(c.x + sx * 6.2, 0, gz))
				banner(Vector3(c.x + sx * 6.2, 0, gz), Vector3(0, 0, sd), 5.0)
			if sd > 0.0:   # (the way in: a painted panel over its lintel - town_facade.gd)
				(load(FACADE) as GDScript).call("gate", self, c.x, c.z + cz + 14.0, STOREY + 0.6, 1.0)
				dress(c + Vector3(3, 0, 0))
		# (the gateway's and the colonnade's roofs: plastered like the wings' inside their red edges)
		dsub("porch_roofs", Vector3(c.x, STOREY + 0.6, c.z + cz + 7.0))
		box(Vector3(c.x - 4.7, STOREY + 0.6, c.z + cz + 0.3), Vector3(c.x + 4.7, STOREY + 0.63, c.z + cz + 13.7), ROOF, false, 2)
		box(Vector3(c.x - cx + 0.25, STOREY + 0.45, c.z - cz + 0.25), Vector3(c.x - cx + 3.35, STOREY + 0.48, c.z + cz - 0.25), ROOF, false, 2)
		for k in 5:
			var jp := Vector3(c.x + 5.5 + k * 2.3, y, c.z - cz + 1.1)
			dsub("court_jar", jp)
			_jar(jp)
		# (the staircase's rail: gilt, on pale posts - either side)
		var s0 := Vector3(c.x - 6.5, y, c.z + cz - 5.6)
		dsub("stair_rail", s0)
		for sx: float in [-1.0, 1.0]:
			var a := s0 + Vector3(sx * 1.62, 0, 0)
			var b := Vector3(a.x, s_top, a.z + 5.6)
			tube([a + Vector3(0, 1.0, -0.2), b + Vector3(0, 0.95, 0)], [0.05, 0.05], 5, GILT)
			for i in 4:
				var q := a.lerp(b, i / 3.0)
				box(q + Vector3(-0.09, 0, -0.09), q + Vector3(0.09, 1.0 if i == 0 else 0.93, 0.09), PALE, false, 2)
		dressed()
		_blk = was

	## Its places (TownPlaces.plan) for this town: the lots they take (blocks leaves its houses off them), its canals'
	## channels (the paving cut round them). Before streets / blocks.
	func places_plan(kind: String, seed: int, is_cold := false, river := false) -> void:
		plan = TownPlaces.plan(kind, emp, seed, river)
		cold = is_cold
		holes = []
		for c: Dictionary in plan["canals"]:
			holes.append(c["outer"])
		for v: Dictionary in plan.get("vaults", []):   # (a crossing over the water: its deck the street there - TownCanal.build_vault)
			holes.append(v["r"])

	## Its squares, parks and canals built (after its houses: the dice the layout threw kept).
	func places(kind: String) -> void:
		if plan.is_empty():
			return
		var keep := rng.state
		for sq: Dictionary in plan["squares"]:
			place_lamps.append_array(TownSquare.build(self, sq, kind, emp, cold))
		for pk: Dictionary in plan["parks"]:
			TownPark.build(self, pk, kind, emp, cold)
		for c: Dictionary in plan["canals"]:
			place_lamps.append_array(TownCanal.build(self, c, kind, emp, cold))
		for v: Dictionary in plan.get("vaults", []):
			TownCanal.build_vault(self, v, emp, cold)
		for cv: Dictionary in plan.get("civic", []):   # (its mayor's hall, guardhouse and market hall - town_civic.gd)
			TownPlaces.CIVIC.build(self, cv, kind, emp)
		for tp: Dictionary in plan.get("temple", []):   # (a city's temple, its god's statue - town_temple.gd)
			TownPlaces.CIVIC.TEMPLE.build(self, tp, kind, emp)
		# (no one sent to stand in a canal: its streets' spots onto the quays)
		for i in spots.size():
			var p: Vector3 = spots[i]
			for c: Dictionary in plan["canals"]:
				if (c["outer"] as Rect2).grow(0.3).has_point(Vector2(p.x, p.z)):
					var sd := 1.0 if i % 2 == 0 else -1.0
					var off: float = float(c["hw"]) + TownCanal.WALL + 1.0
					spots[i] = Vector3(p.x, p.y, float(c["c"]) + sd * off) if int(c["ax"]) == 0 else Vector3(float(c["c"]) + sd * off, p.y, p.z)
		rng.state = keep

	## The ways over its canals (TownCanal's: bridges, the crossings at their ends).
	func canal_ways() -> Array:
		var out: Array = []
		for c: Dictionary in plan.get("canals", []):
			out.append_array(c["ways"])
		return out

	## Its streets (TownStreets): paved, a little over the square - the people's spots along them.
	func streets(kind: String) -> void:
		var sw := float(pv("street_width", 1.0))
		var kerb := float(pv("street_kerb", 0.0))
		var sn := 0
		for st in TownStreets.pieces(kind, emp):
			var r: Rect2 = st["r"]
			var ax: int = st["along"]
			sn += 1
			sub("ground", "street%d" % sn, Vector3(r.get_center().x, 0, r.get_center().y))   # (split: each street its own)
			var rs := r
			if sw != 1.0:   # (wider or narrower across)
				var g := r.size[1 - ax] * (sw - 1.0) * 0.5
				rs = r.grow_individual(g if ax == 1 else 0.0, g if ax == 0 else 0.0, g if ax == 1 else 0.0, g if ax == 0 else 0.0)
			var H: float = CosmosTown.layout(kind)["half"]
			for i in 2:   # (at the town's edge a little inside the square's own: the two sides in one plane flickered)
				rs.end[i] = minf(rs.end[i], H - 0.04)
				var lo := maxf(rs.position[i], 0.04 - H)
				rs.size[i] -= lo - rs.position[i]
				rs.position[i] = lo
			for q: Rect2 in TownPlaces.cut(rs, holes):   # (round a canal down its middle)
				box(Vector3(q.position.x, -0.3 * float(pv("street_depth", 1.0)), q.position.y), Vector3(q.end.x, 0.075 + float(pv("street_raise", 0.0)), q.end.y), paint("street_paint", STONE), false, 2)
			if kerb > 0.0:   # (its kerbs: the dice kept for what comes after)
				var keep := rng.state
				var y := 0.075 + float(pv("street_raise", 0.0))
				if ax == 0:   # (along x: its edges at its two z's)
					box(Vector3(rs.position.x, y, rs.position.y), Vector3(rs.end.x, y + kerb, rs.position.y + 0.25), STONE, false)
					box(Vector3(rs.position.x, y, rs.end.y - 0.25), Vector3(rs.end.x, y + kerb, rs.end.y), STONE, false)
				else:
					box(Vector3(rs.position.x, y, rs.position.y), Vector3(rs.position.x + 0.25, y + kerb, rs.end.y), STONE, false)
					box(Vector3(rs.end.x - 0.25, y, rs.position.y), Vector3(rs.end.x, y + kerb, rs.end.y), STONE, false)
				rng.state = keep
			var n := maxi(1, int(r.size[ax] / 14.0))
			for k in n:
				var t := (k + 0.5) / n
				var p := Vector2(r.position.x + r.size.x * t, r.get_center().y) if ax == 0 else Vector2(r.get_center().x, r.position.y + r.size.y * t)
				spots.append(Vector3(p.x, 0, p.y))

	## Houses on the lots of each block between the streets (TownStreets.cells),
	## round what's taken (the palace, the shrine, the storehouse) - their doors
	## onto a street where the lot has one.
	func blocks(kind: String) -> void:
		for cell in TownStreets.cells(kind, emp):
			var r: Rect2 = cell["r"]
			var sides: Array = cell["sides"]
			var ls := float(pv("lot_size", 24.0))   # (since 2026-12-09 big lots: big houses - TownPlaces.LOT the same)
			var lg := float(pv("lot_gap", 2.0))
			var nx := mini(maxi(1, ceili((r.size.x + lg) / ls)), floori((r.size.x + lg) / 8.5))
			var nz := mini(maxi(1, ceili((r.size.y + lg) / ls)), floori((r.size.y + lg) / 8.5))
			if nx < 1 or nz < 1:
				continue
			var lw := (r.size.x - (nx - 1) * lg) / nx
			var ld := (r.size.y - (nz - 1) * lg) / nz
			for i in nx:
				for j in nz:
					var lot := Rect2(r.position.x + i * (lw + lg), r.position.y + j * (ld + lg), lw, ld)
					if taken.any(func(t: Rect2): return t.intersects(lot.grow(1.5))):
						continue
					var ways: Array = []
					if i == 0 and sides[0]:
						ways.append(0)
					if i == nx - 1 and sides[1]:
						ways.append(1)
					if j == 0 and sides[2]:
						ways.append(2)
					if j == nz - 1 and sides[3]:
						ways.append(3)
					var door: int = ways[rng.randi() % ways.size()] if not ways.is_empty() else rng.randi() % 4
					var was := _bp
					# (a lot given over to a square, a park: its house laid out as before - the dice thrown the same,
					# the rest of the town as it was - into a builder thrown away)
					var to: Builder = self
					if (plan.get("taken", []) as Array).any(func(t: Rect2): return t.grow(-0.5).intersects(lot)):
						to = Builder.new()
						to.rng = rng
						to.emp = emp
						to.props = props
						to.taper = taper
					if rng.randf() < 1.0 - float(pv("garden_share", 0.14)) and minf(lot.size.x, lot.size.y) >= 11.5 and maxf(lot.size.x, lot.size.y) >= 15.0:   # (a lot too small for a house's spacious rooms - 3 x 4 cells at the least: a garden)
						to.begin("houses", Vector3(lot.get_center().x, 0, lot.get_center().y))
						to._bp = "house_"
						to._house(lot, door)
					else:
						to.begin("gardens", Vector3(lot.get_center().x, 0, lot.get_center().y))
						to._garden(lot)
					_bp = was

	func _house(r: Rect2, door := -1) -> void:
		if door < 0:
			door = rng.randi() % 4
		var least := float(pv("house_least", 12.0))   # (a house fills most of its lot: three cells across and more - spacious rooms inside)
		var w := minf(r.size.x, rng.randf_range(maxf(least, r.size.x * 0.75), r.size.x) * float(pk("width", 1.0)))
		var d := minf(r.size.y, rng.randf_range(maxf(least, r.size.y * 0.75), r.size.y) * float(pk("depth", 1.0)))
		var mn := r.position + Vector2(rng.randf() * (r.size.x - w), rng.randf() * (r.size.y - d))
		match door:   # (its front on the lot's street side)
			0: mn.x = r.position.x
			1: mn.x = r.end.x - w
			2: mn.y = r.position.y
			3: mn.y = r.end.y - d
		var mx := mn + Vector2(w, d)
		var st := 1 if (rng.randf() < 0.3 and floori((w + 1.0) / BuildKit.CELL) * floori((d + 1.0) / BuildKit.CELL) >= 16) else 2   # (two storeys - the bedrooms upstairs; one only for a big house: room for them all on one floor)
		if int(pk("storeys", 0)) > 0:
			st = int(pk("storeys", 0))
		set_meta("domed", false)
		var top := block(mn, mx, st, 0.0, door)
		var rect: Array = get_meta("block_rect", [])
		# A smaller storey on part of it, now and then; or a pergola on the roof.
		var up := st < 3 and rng.randf() < 0.35
		match int(pk("upper", 0)):
			1: up = false
			2: up = st < 3
		var pg := false
		if not up:
			pg = rng.randf() < 0.3
			match int(pk("pergola", 0)):
				1: pg = false
				2: pg = true
		if up:
			block(mn + Vector2(0.5, 0.5), mn + Vector2(w * 0.5, d * 0.6), 1, top, -1, false, false, "none")
			if emp == "minoa":
				var ur: Array = get_meta("block_rect")
				(load(FACADE) as GDScript).call("roof", self, ur[0], ur[1], ur[2], false, true)
		elif pg:
			sub(_bid, "pergola", Vector3(mx.x - 2.0, top, mx.y - 2.0))
			for k in 4:
				var p := Vector3(mx.x - 0.6 - (k % 2) * minf(3.0, w - 1.5), top, mx.y - 0.6 - (k / 2) * minf(3.0, d - 1.5))
				box(p - Vector3(0.12, 0, 0.12), p + Vector3(0.12, 2.4, 0.12), WOOD)
			box(Vector3(mx.x - 0.8 - minf(3.0, w - 1.5), top + 2.4, mx.y - 0.8 - minf(3.0, d - 1.5)), Vector3(mx.x - 0.4, top + 2.55, mx.y - 0.4), WOOD, false)
			if emp == "minoa":   # (Minoa's: a vine in flower over it, a bench under it)
				dress(Vector3(mx.x, top, mx.y))
				box(Vector3(mx.x - 0.95 - minf(3.0, w - 1.5), top + 2.55, mx.y - 0.95 - minf(3.0, d - 1.5)), Vector3(mx.x - 0.25, top + 2.7, mx.y - 0.25), BLOOM, false)
				for k in 2:
					var vp := Vector3(mx.x - 0.6 - k * minf(3.0, w - 1.5), top, mx.y - 0.6)
					lathe(vp, [Vector2(0.16, 0.0), Vector2(0.2, 1.2), Vector2(0.28, 2.4)], 5, LEAF, false)
				dressed()
		if emp == "minoa" and not rect.is_empty():
			(load(FACADE) as GDScript).call("roof", self, rect[0], rect[1], rect[2], up)
		elif not rect.is_empty():
			(load(FORM) as GDScript).call("house_roof", self, rect[0], rect[1], rect[2], door, up or pg or bool(get_meta("domed", false)))

	## A garden: storage jars and a low wall.
	func _garden(r: Rect2) -> void:
		var wh := 0.9 * float(pv("garden_wall_height", 1.0))
		var wt := 0.4 * float(pv("garden_wall_thickness", 1.0))
		var sides := int(pv("garden_walls", 0))
		var ws := paint("garden_wall_paint", STONE)
		var wl := float(pv("garden_wall_length", 1.0))
		var gate := float(pv("garden_gate", 0.0))
		var fx0 := r.position.x
		var fx1 := r.end.x
		if wl != 1.0:   # (shorter: from the middle out)
			fx0 = r.get_center().x - r.size.x * 0.5 * wl
			fx1 = r.get_center().x + r.size.x * 0.5 * wl
		if sides != 3 and gate > 0.0:   # (two lengths, the gateway between)
			box(Vector3(fx0, 0, r.position.y), Vector3(minf(fx1, r.get_center().x - gate * 0.5), wh, r.position.y + wt), ws)
			box(Vector3(maxf(fx0, r.get_center().x + gate * 0.5), 0, r.position.y), Vector3(fx1, wh, r.position.y + wt), ws)
		elif sides != 3:
			box(Vector3(fx0, 0, r.position.y), Vector3(fx1, wh, r.position.y + wt), ws)
		_jar_k = float(pv("garden_jar_size", 1.0))
		var jk := float(pv("garden_jars", 1.0))
		var js := float(pv("garden_jar_spread", 1.0))
		var n := rng.randi_range(2, 5)
		for k in n:
			var at := Vector3(r.position.x + rng.randf_range(1.0, r.size.x - 1.0), 0, r.position.y + rng.randf_range(1.5, r.size.y - 1.0))
			if js != 1.0:   # (drawn in towards its middle)
				at = Vector3(r.get_center().x + (at.x - r.get_center().x) * js, 0, r.get_center().y + (at.z - r.get_center().y) * js)
			if jk == 1.0 or k < roundi(n * jk):
				sub(_bid, "jar%d" % (k + 1), at)
				_jar(at)
		if jk > 1.0:   # (more of them: the dice kept for what comes after)
			var keep2 := rng.state
			for k in roundi(n * jk) - n:
				sub(_bid, "jar%d" % (n + k + 1), Vector3(r.get_center().x, 0, r.get_center().y))
				_jar(Vector3(r.position.x + rng.randf_range(1.0, r.size.x - 1.0), 0, r.position.y + rng.randf_range(1.5, r.size.y - 1.0)))
			rng.state = keep2
		_jar_k = 1.0
		if emp == "minoa":   # (Minoa's: cypresses at its back, a bed of flowers inside its wall, a bench)
			dress(Vector3(r.position.x, 0, r.position.y))
			var was_blk := _blk
			_blk = ""
			for sd: float in [0.0, 1.0]:
				var tp := Vector3(lerpf(r.position.x + 0.5, r.end.x - 0.5, sd), 0, r.end.y - 0.45)
				dsub("cypress", tp)
				cypress(tp, rng.randf_range(3.6, 5.0))
			var bz := r.position.y + wt + 0.12
			dsub("flowers", Vector3(r.get_center().x, 0, bz + 0.3))
			box(Vector3(r.position.x + 0.6, 0, bz), Vector3(r.end.x - 0.6, 0.24, bz + 0.62), STONE, false, 2)
			box(Vector3(r.position.x + 0.68, 0.24, bz + 0.08), Vector3(r.end.x - 0.68, 0.36, bz + 0.54), BLOOM, false, 2)
			dsub("bench", Vector3(r.position.x + 0.5, 0, r.get_center().y))
			bench(Vector3(r.position.x + 0.5, 0, r.get_center().y), false, 1.8)
			_blk = was_blk
			dressed()
		var keep := rng.state   # (what's more: the dice as they were after it)
		var walls: Array = []   # (its other walls)
		if sides == 1 or sides == 2:
			walls.append([Vector3(r.position.x, 0, r.end.y - wt), Vector3(r.end.x, wh, r.end.y)])
		if sides == 2:
			walls.append([Vector3(r.position.x, 0, r.position.y + wt), Vector3(r.position.x + wt, wh, r.end.y - wt)])
			walls.append([Vector3(r.end.x - wt, 0, r.position.y + wt), Vector3(r.end.x, wh, r.end.y - wt)])
		var wn := 0
		for w in walls:
			wn += 1
			sub(_bid, "wall%d" % wn, Vector3(((w[0] as Vector3) + (w[1] as Vector3)).x * 0.5, 0, ((w[0] as Vector3) + (w[1] as Vector3)).z * 0.5))
			box(w[0], w[1], ws)
		var cap := float(pv("garden_wall_cap", 0.0))
		if cap > 0.0 and sides != 3:
			sub(_bid, "coping", Vector3(r.get_center().x, wh, r.position.y))
			walls.append([Vector3(fx0, 0, r.position.y), Vector3(fx1, wh, r.position.y + wt)])
			for w in walls:
				box(Vector3(w[0].x - 0.06, wh, w[0].z - 0.06), Vector3(w[1].x + 0.06, wh + cap, w[1].z + 0.06), PALE, false)
		var c := r.get_center()
		var pw := float(pv("garden_path", 0.0))
		if pw > 0.0:
			sub(_bid, "path", Vector3(r.get_center().x, 0, r.get_center().y))
			box(Vector3(c.x - pw * 0.5, 0, r.position.y + wt), Vector3(c.x + pw * 0.5, 0.06, r.end.y), PALE, false)
		var nb := int(pv("garden_beds", 0))
		for k in nb:   # (raised beds of earth, side by side across it)
			var x0 := r.position.x + 0.8 + (r.size.x - 1.6) * k / nb
			var x1 := r.position.x + 0.8 + (r.size.x - 1.6) * (k + 1) / nb - 0.5
			var bh := 0.3
			sub(_bid, "bed%d" % (k + 1), Vector3((x0 + x1) * 0.5, 0, r.position.y + 1.9))
			box(Vector3(x0, 0, r.position.y + 1.2), Vector3(x1, bh, r.position.y + 2.6), STONE)
			box(Vector3(x0 + 0.1, bh, r.position.y + 1.3), Vector3(x1 - 0.1, bh + 0.04, r.position.y + 2.5), DARK, false)
		var nt := int(pv("garden_trees", 0))
		var th := 3.5
		var cr := 1.4
		for k in nt:   # (trees along its back)
			var at := Vector3(r.position.x + r.size.x * (k + 0.5) / nt, 0, r.end.y - 1.8)
			sub(_bid, "tree%d" % (k + 1), at)
			lathe(at, [Vector2(0.16, 0.0), Vector2(0.12, th * 0.6), Vector2(0.08, th * 0.7)], 6, WOOD)
			lathe(at + Vector3(0, th * 0.5, 0), [Vector2(0.1, 0.0), Vector2(cr, th * 0.18), Vector2(cr * 0.9, th * 0.38), Vector2(0.0, th * 0.5)], 9, [DARK, DARK, DARK], false)
		if int(pv("garden_bench", 0)) == 1:
			sub(_bid, "bench", Vector3(c.x, 0, r.end.y - 0.65))
			box(Vector3(c.x - 1.2, 0, r.end.y - 0.9), Vector3(c.x + 1.2, 0.45, r.end.y - 0.4), PALE)
		if int(pv("garden_well", 0)) == 1:
			sub(_bid, "well", Vector3(c.x, 0, c.y))
			lathe(Vector3(c.x, 0, c.y), [Vector2(0.9, 0.0), Vector2(0.9, 0.8), Vector2(0.7, 0.8), Vector2(0.7, 0.1)], 12, STONE)
			box(Vector3(c.x - 0.05, 0.1, c.y - 0.05), Vector3(c.x + 0.05, 0.12, c.y + 0.05), DARK, false)
			for sx: float in [-1.0, 1.0]:
				box(Vector3(c.x + sx * 0.95 - 0.08, 0, c.y - 0.08), Vector3(c.x + sx * 0.95 + 0.08, 1.9, c.y + 0.08), WOOD, false)
			box(Vector3(c.x - 1.1, 1.9, c.y - 0.08), Vector3(c.x + 1.1, 2.04, c.y + 0.08), WOOD, false)
		rng.state = keep

	## A pithos: a storage jar on the lathe, its rope bands (the trim).
	func _jar(at: Vector3) -> void:
		var h := rng.randf_range(1.1, 1.6) * _jar_k
		var R := h * 0.34
		var pr: Array = [Vector2(R * 0.45, 0.0), Vector2(R * 0.8, h * 0.18), Vector2(R, h * 0.42), Vector2(R * 0.96, h * 0.58),
			Vector2(R * 0.75, h * 0.8), Vector2(R * 0.5, h * 0.9), Vector2(R * 0.52, h * 0.95), Vector2(R * 0.62, h)]
		pot(at, pr, 10, [JAR, JAR, TRIM, JAR, JAR, JAR, TRIM], 0.45)
		solids.append(AABB(at - Vector3(R, 0, R), Vector3(R * 2.0, h, R * 2.0)))

	## What stands on an altar: the Minoans' horns; Athens' and Ionia's gold
	## tripod bowl; Sparta's shield on a post; Mycenae's gold mask; the
	## Cyclades' marble figure.
	func _sacred(at: Vector3) -> void:
		match emp:
			"athens", "ionia":
				lathe(at, [Vector2(0.12, 0.0), Vector2(0.08, 0.5), Vector2(0.4, 0.7), Vector2(0.44, 0.85)], 10, TRIM if emp == "athens" else BLACK)
			"sparta":
				box(at - Vector3(0.08, 0, 0.08), at + Vector3(0.08, 1.4, 0.08), WOOD, false)
				shield(at + Vector3(0, 1.1, 0.1), Vector3(0, 0, 1), 0.5)
				shield(at + Vector3(0, 1.1, -0.1), Vector3(0, 0, -1), 0.5)
			"mycenae":
				box(at - Vector3(0.06, 0, 0.06), at + Vector3(0.06, 0.9, 0.06), WOOD, false)
				lathe(at + Vector3(0, 0.9, 0), [Vector2(0.0, 0.0), Vector2(0.22, 0.12), Vector2(0.3, 0.4), Vector2(0.24, 0.66), Vector2(0.0, 0.74)], 10, BLACK)
			"cyclades":
				_figure(at, 1.0)
			_:
				horns(at, true)

	## A Cycladic figure: marble, tall and flat - legs, a body with folded arms, a long tilted head.
	func _figure(at: Vector3, k: float) -> void:
		box(at + Vector3(-0.16, 0, -0.08) * k, at + Vector3(0.16, 0.7, 0.08) * k, PALE, false)
		box(at + Vector3(-0.24, 0.7, -0.09) * k, at + Vector3(0.24, 1.3, 0.09) * k, PALE, false)
		box(at + Vector3(-0.25, 0.92, -0.1) * k, at + Vector3(0.25, 1.0, 0.1) * k, STONE, false)
		box(at + Vector3(-0.07, 1.3, -0.06) * k, at + Vector3(0.07, 1.45, 0.06) * k, PALE, false)
		lathe(at + Vector3(0, 1.45, 0) * k, [Vector2(0.09 * k, 0.0), Vector2(0.15 * k, 0.14 * k), Vector2(0.15 * k, 0.36 * k), Vector2(0.1 * k, 0.46 * k)], 8, PALE)

	## A shrine, the empire's way: the Minoans' three rooms (the middle tallest,
	## columns before it, horns); Athens' and Ionia's temple - a cella in a
	## ring of columns under a tiled gable; Mycenae's tholos - a beehive dome,
	## a passage in to its door; the Cyclades' domed chapel, a marble figure
	## before it; Sparta's plain hall hung with shields.
	func shrine(c: Vector3) -> void:
		taken.append(TownStreets.shrine_rect(c))
		var was := _bp
		_bp = "shrine_"
		match emp:
			"athens", "ionia":
				for k in 3:   # (the stepped platform)
					box(Vector3(c.x - 11 + k * 0.5, k * 0.3, c.z - 7 + k * 0.5), Vector3(c.x + 11 - k * 0.5, (k + 1) * 0.3, c.z + 8 - k * 0.5), STONE)
				_bid_free = false
				var y := 0.9
				block(Vector2(c.x - 6.5, c.z - 4), Vector2(c.x + 6.5, c.z + 4.5), 1, y, 3, false, false, "shrine")
				var h := STOREY + 0.5
				var cn := 0
				for i in 7:   # (the peristyle: columns down both long sides, across both ends)
					var x := c.x - 9.0 + i * 3.0
					cn += 1
					sub(_bid, "column%d" % cn, Vector3(x, y, c.z - 5.6))
					column(Vector3(x, y, c.z - 5.6), h, 0.36)
					cn += 1
					sub(_bid, "column%d" % cn, Vector3(x, y, c.z + 6.4))
					column(Vector3(x, y, c.z + 6.4), h, 0.36)
				for z in [c.z - 2.6, c.z + 0.4, c.z + 3.4]:
					cn += 1
					sub(_bid, "column%d" % cn, Vector3(c.x - 9.0, y, z))
					column(Vector3(c.x - 9.0, y, z), h, 0.36)
					cn += 1
					sub(_bid, "column%d" % cn, Vector3(c.x + 9.0, y, z))
					column(Vector3(c.x + 9.0, y, z), h, 0.36)
				sub(_bid, "entablature", Vector3(c.x, y + h, c.z + 0.4))
				box(Vector3(c.x - 9.8, y + h, c.z - 6.4), Vector3(c.x + 9.8, y + h + 0.5, c.z + 7.2), PALE, false)      # (the architrave)
				ring(Vector2(c.x - 9.8, c.z - 6.4), Vector2(c.x + 9.8, c.z + 7.2), y + h + 0.5, y + h + 1.0, 0.02, FRESCO)  # (the frieze)
				box(Vector3(c.x - 10.1, y + h + 1.0, c.z - 6.7), Vector3(c.x + 10.1, y + h + 1.2, c.z + 7.5), TRIM, false)
				sub(_bid, "roof", Vector3(c.x, y + h + 1.2, c.z + 0.4))
				gable(Vector2(c.x - 10.1, c.z - 6.7), Vector2(c.x + 10.1, c.z + 7.5), y + h + 1.2, 2.6)
			"mycenae":
				# The tholos: a beehive of stone on a round wall, the passage to its door.
				var at := Vector3(c.x, 0, c.z - 1.0)
				var R := 6.0
				var prof: Array = [Vector2(R, 0.0), Vector2(R, 2.0)]
				for k in 9:
					var a := PI * 0.5 * (k + 1) / 9.0
					prof.append(Vector2(R * cos(a), 2.0 + 7.5 * sin(a)))
				lathe(at, prof, 20, STONE, false)
				sub(_bid, "cap", at + Vector3(0, 9.5, 0))
				lathe(at, [Vector2(0.9, 9.5), Vector2(0.5, 10.1), Vector2(0.0, 10.3)], 10, BLACK, false)
				solids.append(AABB(at - Vector3(R * 0.8, 0, R * 0.8), Vector3(R * 1.6, 8.0, R * 1.6)))
				for sx in [-1.0, 1.0]:   # (the passage's walls, stepping down outward)
					sub(_bid, "passage%d" % (1 if sx < 0.0 else 2), Vector3(c.x + sx * 2.1, 0, c.z + 4.6), Vector3.BACK)
					box(Vector3(c.x + sx * 1.6, 0, c.z + 4.6), Vector3(c.x + sx * 2.6, 3.6, c.z + 8.0), STONE)
					box(Vector3(c.x + sx * 1.6, 0, c.z + 8.0), Vector3(c.x + sx * 2.6, 2.2, c.z + 10.0), STONE)
				sub(_bid, "door", Vector3(c.x, 0, c.z + 4.2), Vector3.BACK)
				box(Vector3(c.x - 1.5, 0, c.z + 4.2), Vector3(c.x + 1.5, 3.2, c.z + 4.7), DARK)                          # (the doorway, dark)
				sub(_bid, "lintel", Vector3(c.x, 3.2, c.z + 4.3), Vector3.BACK)
				box(Vector3(c.x - 2.2, 3.2, c.z + 4.3), Vector3(c.x + 2.2, 3.8, c.z + 4.9), STONE, false)                 # (its great lintel)
				sub(_bid, "triangle", Vector3(c.x, 3.8, c.z + 4.92), Vector3.BACK)
				quad(Vector3(c.x - 1.6, 3.8, c.z + 4.92), Vector3(c.x + 1.6, 3.8, c.z + 4.92), Vector3(c.x, 5.6, c.z + 4.92), Vector3(c.x, 5.6, c.z + 4.92),
					Vector3(0, 0, 1), Color(RED / 255.0, rng.randf(), 0.0))
				sub(_bid, "band", at + Vector3(0, 2.0, R), Vector3.BACK)
				lathe(at + Vector3(0, 2.0, 0), [Vector2(R + 0.06, 0.0), Vector2(R + 0.06, 0.22)], 20, TRIM, false)        # (a gold band round it)
			"cyclades":
				box(Vector3(c.x - 8, 0, c.z - 6), Vector3(c.x + 8, 0.4, c.z + 7), STONE)
				_bid_free = false
				var t2 := block(Vector2(c.x - 5, c.z - 5), Vector2(c.x + 5, c.z + 2), 1, 0.4, 3, false, false, "shrine")
				sub(_bid, "dome", Vector3(c.x, t2 + 0.5, c.z - 1.5))
				dome(Vector3(c.x, t2 + 0.5, c.z - 1.5), 3.4, RED)
				sub(_bid, "figure1", Vector3(c.x - 3.6, 0.4, c.z + 4.6))
				_figure(Vector3(c.x - 3.6, 0.4, c.z + 4.6), 2.2)
				sub(_bid, "figure2", Vector3(c.x + 3.6, 0.4, c.z + 4.6))
				_figure(Vector3(c.x + 3.6, 0.4, c.z + 4.6), 2.2)
				for x in [-6.5, 6.5]:
					sub(_bid, "column%d" % (1 if x < 0.0 else 2), Vector3(c.x + x, 0.4, c.z + 4.0))
					column(Vector3(c.x + x, 0.4, c.z + 4.0), STOREY)
			"sparta":
				box(Vector3(c.x - 11, 0, c.z - 6), Vector3(c.x + 11, 0.6, c.z + 8), STONE)
				_bid_free = false
				block(Vector2(c.x - 8, c.z - 5), Vector2(c.x + 8, c.z + 1), 1, 0.6, 3, false, false, "shrine")
				var sn := 0
				for x in [-6.0, -2.0, 2.0, 6.0]:
					sn += 1
					sub(_bid, "column%d" % sn, Vector3(c.x + x, 0.6, c.z + 4))
					column(Vector3(c.x + x, 0.6, c.z + 4), STOREY)
				sub(_bid, "porch", Vector3(c.x, 0.6 + STOREY, c.z + 3))
				box(Vector3(c.x - 8.4, 0.6 + STOREY, c.z + 1), Vector3(c.x + 8.4, 0.6 + STOREY + 0.5, c.z + 5), PALE, false)
				sub(_bid, "roof", Vector3(c.x, 0.6 + STOREY + 0.5, c.z))
				gable(Vector2(c.x - 8.4, c.z - 5.2), Vector2(c.x + 8.4, c.z + 5.0), 0.6 + STOREY + 0.5, 1.8)
			_:
				var pf := float(pv("shrine_platform", 1.0))
				var ph := 0.6 * float(pv("shrine_platform_height", 1.0))
				var mk := float(pv("shrine_middle", 1.0))
				var sides := int(pv("shrine_side_rooms", 0)) == 0
				var hr := int(pv("shrine_horns", 0))
				var ch := STOREY * float(pv("shrine_column_height", 1.0))
				var pd := float(pv("shrine_porch", 1.0))
				box(Vector3(c.x - 11 * pf, 0, c.z - 6 * pf), Vector3(c.x + 11 * pf, ph, c.z + 8 * pf), STONE)
				_bid_free = false   # (the platform the shrine itself: its rooms parts on it)
				if sides:
					block(Vector2(c.x - 9, c.z - 5), Vector2(c.x - 3.6, c.z + 1), 1, ph, -1, false, false, "none")
				var t := block(Vector2(c.x - 3 * mk, c.z - 5 - 6 * (mk - 1)), Vector2(c.x + 3 * mk, c.z + 1), 2, ph, 3, false, false, "shrine")
				if sides:
					block(Vector2(c.x + 3.6, c.z - 5), Vector2(c.x + 9, c.z + 1), 1, ph, -1, false, false, "none")
				if hr < 2:
					sub(_bid, "horns2", Vector3(c.x, t, c.z - 2))
					horns(Vector3(c.x, t, c.z - 2), true)
				if hr == 0 and sides:
					sub(_bid, "horns1", Vector3(c.x - 6, ph + STOREY, c.z - 2))
					horns(Vector3(c.x - 6, ph + STOREY, c.z - 2), true)
					sub(_bid, "horns3", Vector3(c.x + 6, ph + STOREY, c.z - 2))
					horns(Vector3(c.x + 6, ph + STOREY, c.z - 2), true)
				var nc := int(pv("shrine_columns", 4))
				var xs: Array = [-7.0, -2.0, 2.0, 7.0] if nc == 4 else range(nc).map(func(i): return -7.0 + 14.0 * i / maxf(nc - 1, 1))
				var cn := 0
				for x in xs:
					cn += 1
					sub(_bid, "column%d" % cn, Vector3(c.x + x, ph, c.z + 4 + 3 * (pd - 1)))
					column(Vector3(c.x + x, ph, c.z + 4 + 3 * (pd - 1)), ch, 0.32, emp == "minoa")
				sub(_bid, "porch", Vector3(c.x, ph + ch, c.z + 3))
				box(Vector3(c.x - 9, ph + ch, c.z + 1), Vector3(c.x + 9, ph + ch + 0.4, c.z + 5 + 4 * (pd - 1)), TRIM, false)
				if emp == "minoa":
					_dress_shrine(c, ph, ph + ch + 0.4, pf)
		var sr := 0.3 * float(pv("shrine_step_rise", 1.0))
		sub(_bid, "steps", Vector3(c.x, 0, c.z + 9.6), Vector3.BACK)
		stairs(Vector3(c.x - 3, 0, c.z + 9.6), Vector3(0, 0, -1), int(pv("shrine_steps", 2)), 6.0, sr, 0.8)
		_bp = was
		spots.append(Vector3(c.x, 0, c.z + 12))

	## (Rich towns) The shrine dressed: a medallion in its porch's floor, braziers and the double axe's banners at
	## its platform's front, gilt horns in a row on its porch, cypresses either side of its steps.
	func _dress_shrine(c: Vector3, ph: float, porch_top: float, pf: float) -> void:
		var was := _blk
		_blk = ""
		dress(c)
		dsub("medallion", Vector3(c.x, ph, c.z + 2.9))
		picture(P_MEDALLION, Vector3(c.x - 1.5, ph + 0.012, c.z + 4.4), Vector3(c.x + 1.5, ph + 0.012, c.z + 4.4), Vector3(c.x + 1.5, ph + 0.012, c.z + 1.4),
			Vector3(c.x - 1.5, ph + 0.012, c.z + 1.4), Vector3.UP)
		for sd: float in [-1.0, 1.0]:
			dsub("brazier", Vector3(c.x + sd * 4.4, ph, c.z + 6.6))
			brazier(Vector3(c.x + sd * 4.4, ph, c.z + 6.6), 1.2)
			dsub("banner", Vector3(c.x + sd * 10.0 * pf, ph, c.z + 7.0 * pf))
			banner(Vector3(c.x + sd * 10.0 * pf, ph, c.z + 7.0 * pf), Vector3.BACK)
			dsub("cypress", Vector3(c.x + sd * 8.2, 0, c.z + 8.0 * pf + 0.9))
			planter(Vector3(c.x + sd * 8.2, 0, c.z + 8.0 * pf + 0.9), 0, 1.3)
			dsub("porch_horns", Vector3(c.x + sd * 4.5, porch_top, c.z + 4.4))
			horns(Vector3(c.x + sd * 4.5, porch_top, c.z + 4.4), true, GILT, 6)
		dsub("porch_horns", Vector3(c.x, porch_top, c.z + 4.4))
		horns(Vector3(c.x, porch_top, c.z + 4.4), true, GILT, 6)
		box(Vector3(c.x - 8.7, porch_top, c.z + 1.3), Vector3(c.x + 8.7, porch_top + 0.03, c.z + 3.9), ROOF, false, 2)   # (its porch's roof: plastered inside its red edge)
		dressed()
		_blk = was

	## A city's logistics house (CosmosTown.LOGISTICS): a warehouse 16 x 24 m by the
	## landing field - its doorway and two loading arches on the field's side (+x),
	## the empire's sign board over the door, the couriers' parcels stored in it
	## as a station's port stores its cargo.
	func logistics(c: Vector3) -> void:
		taken.append(TownStreets.logistics_rect(c))
		var mn := Vector2(c.x - 8.0, c.z - 12.0)
		var mx := Vector2(c.x + 8.0, c.z + 12.0)
		var top := block(mn, mx, 1, 0.0, 1, false, false, "logistics", 0.4, [4, 5])
		var y := FLOOR + BuildKit.WALL_H
		var lb := _bid
		sub(lb, "sign", Vector3(mx.x + 0.15, y - 0.5, c.z - 2.0), Vector3.RIGHT)
		box(Vector3(mx.x + 0.15, y - 0.75, c.z - 3.4), Vector3(mx.x + 0.32, y - 0.2, c.z - 0.6), TRIM, false)    # (the sign board over the door)
		box(Vector3(mx.x + 0.3, y - 0.66, c.z - 3.2), Vector3(mx.x + 0.36, y - 0.29, c.z - 0.8), RED, false)
		disc(Vector3(mx.x + 0.37, y - 0.475, c.z - 2.0), Vector3.RIGHT, 0.15, 0.03, TRIM, 10)
		# Its lantern: a long raised roof along its middle, louvred (dark slits) - a warehouse's, seen from across the town.
		var lx := 3.2
		sub(lb, "lantern", Vector3(c.x, top, c.z))
		box(Vector3(c.x - lx, top, mn.y + 1.5), Vector3(c.x + lx, top + 1.5, mx.y - 1.5), WALL)
		for sd in [-1.0, 1.0]:
			var z := mn.y + 2.4
			while z < mx.y - 2.6:
				box(Vector3(c.x + sd * lx - 0.03, top + 0.45, z), Vector3(c.x + sd * lx + 0.03, top + 1.15, z + 1.3), DARK, false)
				z += 1.9
		sub(lb, "lantern_roof", Vector3(c.x, top + 1.5, c.z))
		if (load(FORM) as GDScript).call("on", emp):   # (a barrel vault)
			(load(FORM) as GDScript).call("gable", self, Vector2(c.x - lx, mn.y + 1.5), Vector2(c.x + lx, mx.y - 1.5), top + 1.6, 1.5, "barrel", RED if emp in ["cyclades", "ionia"] else (JAR if emp == "athens" else ROOF), WALL, TRIM, 0.3, 1, false)
			solids.append(AABB(Vector3(c.x - lx - 0.3, top + 1.5, mn.y + 1.2), Vector3(lx * 2.0 + 0.6, 1.2, mx.y - mn.y - 2.4)))
			rng.randf()
		else:
			box(Vector3(c.x - lx - 0.3, top + 1.5, mn.y + 1.2), Vector3(c.x + lx + 0.3, top + 1.75, mx.y - 1.2), ROOF)
		sub(lb, "lantern", Vector3(c.x, top, c.z))
		ring(Vector2(c.x - lx, mn.y + 1.5), Vector2(c.x + lx, mx.y - 1.5), top + 1.3, top + 1.5, 0.04, FRESCO)
		# The awning over its loading arches, on brackets out from the wall.
		var a0 := c.z + 2.3
		var a1 := mx.y - 0.4
		sub(lb, "awning", Vector3(mx.x + 0.15, y, (a0 + a1) * 0.5), Vector3.RIGHT)
		box(Vector3(mx.x + 0.15, y - 0.05, a0), Vector3(mx.x + 2.2, y + 0.12, a1), WOOD, false)
		box(Vector3(mx.x + 2.05, y - 0.35, a0), Vector3(mx.x + 2.25, y + 0.12, a1), RED, false)
		if emp == "minoa":   # (striped cloth over its boards)
			picture(P_AWNING, Vector3(mx.x + 0.15, y + 0.128, a0), Vector3(mx.x + 0.15, y + 0.128, a1), Vector3(mx.x + 2.25, y + 0.128, a1), Vector3(mx.x + 2.25, y + 0.128, a0), Vector3.UP)
		var bz := a0 + 0.2
		var kn := 0
		while bz < a1:
			kn += 1
			sub(lb, "bracket%d" % kn, Vector3(mx.x + 0.15, y - 0.5, bz), Vector3.RIGHT)
			box(Vector3(mx.x + 0.15, y - 0.9, bz - 0.08), Vector3(mx.x + 0.35, y - 0.05, bz + 0.08), WOOD, false)
			box(Vector3(mx.x + 0.35, y - 0.25, bz - 0.06), Vector3(mx.x + 2.05, y - 0.05, bz + 0.06), WOOD, false)
			bz += 2.15
		for z in [c.z + 4.0, c.z + 10.0]:   # (a stone step before each loading arch, worn by the carts)
			sub(lb, "step%d" % (1 if z < c.z + 5.0 else 2), Vector3(mx.x + 0.6, 0, z), Vector3.RIGHT)
			box(Vector3(mx.x + 0.15, 0.0, z - 1.6), Vector3(mx.x + 1.1, FLOOR, z + 1.6), STONE)
		spots.append(Vector3(mx.x + 1.6, 0, c.z - 2.0))   # (before its door, its first arch: the couriers' way in)
		spots.append(Vector3(mx.x + 1.6, 0, c.z + 6.0))

	## Its inside: the clerk's counter by the door (a ledger and its bronze scales on it),
	## racks of crates and amphorae in rows, jars along the back wall, the pallet inside
	## the loading arch where the parcels come in (CosmosLandingField stacks them), crates stacked by it.
	func _warehouse(mn: Vector2, mx: Vector2, y0: float) -> void:
		sub(_blk, "counter", Vector3(mn.x + 11.25, y0, mn.y + 6.0))
		box(Vector3(mn.x + 10.9, y0, mn.y + 3.6), Vector3(mn.x + 11.6, y0 + 1.02, mn.y + 8.4), STONE)            # (the counter)
		box(Vector3(mn.x + 10.8, y0 + 1.02, mn.y + 3.5), Vector3(mn.x + 11.7, y0 + 1.1, mn.y + 8.5), WOOD, false)
		sub(_blk, "ledger", Vector3(mn.x + 11.2, y0 + 1.1, mn.y + 5.55))
		box(Vector3(mn.x + 11.0, y0 + 1.1, mn.y + 5.2), Vector3(mn.x + 11.45, y0 + 1.16, mn.y + 5.9), PALE, false)   # (the ledger)
		sub(_blk, "scales", Vector3(mn.x + 11.2, y0 + 1.1, mn.y + 6.97))
		box(Vector3(mn.x + 11.15, y0 + 1.1, mn.y + 6.9), Vector3(mn.x + 11.3, y0 + 1.5, mn.y + 7.05), TRIM, false)  # (the scales' post, its beam, its pans)
		box(Vector3(mn.x + 11.1, y0 + 1.5, mn.y + 6.55), Vector3(mn.x + 11.35, y0 + 1.54, mn.y + 7.4), TRIM, false)
		for dz in [6.6, 7.35]:
			box(Vector3(mn.x + 11.05, y0 + 1.3, mn.y + dz - 0.14), Vector3(mn.x + 11.4, y0 + 1.33, mn.y + dz + 0.14), TRIM, false)
		for k in 3:   # (the racks: rows along it)
			sub(_blk, "rack%d" % (k + 1), Vector3(mn.x + 4.75, y0, mn.y + 12.5 + k * 4.5))
			_rack(mn.x + 1.0, mn.x + 8.5, mn.y + 12.5 + k * 4.5, y0)
		var x := mn.x + 2.0
		var jn := 0
		while x < mn.x + 9.0:   # (big jars along the back wall, behind the counter)
			jn += 1
			sub(_blk, "jar%d" % jn, Vector3(x, y0, mn.y + 0.9))
			_jar(Vector3(x, y0, mn.y + 0.9))
			x += 1.45
		sub(_blk, "pallet", Vector3(mx.x - 2.9, y0, mn.y + 18.1))
		box(Vector3(mx.x - 4.0, y0, mn.y + 17.0), Vector3(mx.x - 1.8, y0 + 0.14, mn.y + 19.2), WOOD)   # (the pallet: PALLET)
		for i in 2:   # (crates waiting by the far arch)
			for j in 2:
				var a := Vector3(mx.x - 2.5 + j * 0.85, y0 + i * 0.7, mn.y + 21.6 + (i % 2) * 0.1)
				sub(_blk, "crate%d" % (i * 2 + j + 1), a)
				_crate(a, Vector3(0.75, 0.68, 0.8), false)
		sub(_blk, "crate5", Vector3(mx.x - 2.1, y0, mn.y + 23.2))
		_crate(Vector3(mx.x - 2.1, y0, mn.y + 23.2), Vector3(0.8, 0.7, 0.75), true)

	## The ore buyer's house (CosmosSandbox.OFFICES - its door on +x, in its +z cell): his desk across the room before the
	## door (a ledger, bronze scales and a few lumps of ore on it, panelled on the side you stand), his chair behind it -
	## he sits there facing the door (CosmosSandbox.spots: ORE_SEAT, the seat's middle; the sit clip as on a bench).
	func _ore_desk(mn: Vector2, mx: Vector2, y0: float) -> void:
		var dz := mx.y - BuildKit.CELL * 0.5   # (the door's cell's middle)
		var x0 := mx.x - 4.2
		var x1 := mx.x - 3.4
		sub(_blk, "desk", Vector3((x0 + x1) * 0.5, y0, dz))
		for sd: float in [-1.0, 1.0]:   # (its two ends - stone)
			box(Vector3(x0, y0, dz + sd * 1.1 - 0.08), Vector3(x1, y0 + 0.72, dz + sd * 1.1 + 0.08), STONE, false)
		box(Vector3(x1 - 0.06, y0 + 0.12, dz - 1.02), Vector3(x1, y0 + 0.72, dz + 1.02), WOOD, false)   # (its front panel, your side)
		box(Vector3(x0 - 0.05, y0 + 0.72, dz - 1.25), Vector3(x1 + 0.05, y0 + 0.8, dz + 1.25), WOOD, false)   # (its top)
		solids.append(AABB(Vector3(x0, y0, dz - 1.25), Vector3(x1 - x0, 0.8, 2.5)))
		var t := y0 + 0.8
		sub(_blk, "ledger", Vector3(x0 + 0.4, t, dz + 0.55))
		box(Vector3(x0 + 0.2, t, dz + 0.3), Vector3(x0 + 0.6, t + 0.05, dz + 0.8), PALE, false)   # (the ledger)
		sub(_blk, "scales", Vector3(x0 + 0.4, t, dz - 0.6))
		box(Vector3(x0 + 0.33, t, dz - 0.67), Vector3(x0 + 0.47, t + 0.4, dz - 0.53), TRIM, false)   # (the scales' post, beam, pans)
		box(Vector3(x0 + 0.3, t + 0.4, dz - 1.0), Vector3(x0 + 0.5, t + 0.44, dz - 0.2), TRIM, false)
		for pz in [-0.95, -0.25]:
			box(Vector3(x0 + 0.27, t + 0.2, dz + pz - 0.13), Vector3(x0 + 0.53, t + 0.23, dz + pz + 0.13), TRIM, false)
		for k in 3:   # (ore samples by the scales - dark rock)
			var a := Vector3(x0 + 0.55 + (k % 2) * 0.14, t, dz - 0.05 + k * 0.13)
			box(a - Vector3(0.06, 0, 0.05), a + Vector3(0.06, 0.09 + k * 0.02, 0.05), BLACK, false)
		var c := Vector3(mx.x + ORE_SEAT_X, y0, dz)   # (the chair: its seat's middle)
		sub(_blk, "chair", c)
		box(c + Vector3(-0.23, 0.0, -0.23), c + Vector3(0.23, 0.47, 0.23), WOOD, false)   # (its seat, as high as a bench's)
		box(c + Vector3(-0.3, 0.47, -0.25), c + Vector3(-0.22, 1.1, 0.25), WOOD, false)   # (its back)

	## A crate: its boards (wood), a dark band round its middle, its lid. Foot's middle at `at`.
	func _crate(at: Vector3, sz: Vector3, solid: bool) -> void:
		var h := sz * 0.5
		var raw := rng.randf() < 0.6   # (new boards, pale - or old, dark)
		box(at - Vector3(h.x, 0, h.z), at + Vector3(h.x, sz.y, h.z), STONE if raw else WOOD, solid)
		box(at + Vector3(-h.x - 0.02, sz.y * 0.42, -h.z - 0.02), at + Vector3(h.x + 0.02, sz.y * 0.56, h.z + 0.02), WOOD if raw else BLACK, false, 3)
		box(at + Vector3(-h.x + 0.05, sz.y, -h.z + 0.05), at + Vector3(h.x - 0.05, sz.y + 0.03, h.z - 0.05), TRIM, false, 2)

	## An amphora: its foot, its belly, its neck and lip (the lathe) - on a shelf.
	func _amphora(at: Vector3, h: float) -> void:
		var R := h * 0.24
		pot(at, [Vector2(R * 0.25, 0.0), Vector2(R * 0.75, h * 0.2), Vector2(R, h * 0.45), Vector2(R * 0.8, h * 0.66), Vector2(R * 0.32, h * 0.8),
			Vector2(R * 0.3, h * 0.94), Vector2(R * 0.42, h)], 8, [JAR, JAR, JAR, TRIM, JAR, JAR], 0.7)

	## A rack of shelves from x0 to x1 along z = zc (0.9 m deep, 2.6 high): posts, three
	## shelves, crates and amphorae on them - one solid for the lot.
	func _rack(x0: float, x1: float, zc: float, y0: float) -> void:
		var d := 0.45
		var xm := (x0 + x1) * 0.5
		for px in [x0, xm, x1]:
			for pz in [zc - d, zc + d]:
				box(Vector3(px - 0.05, y0, pz - 0.05), Vector3(px + 0.05, y0 + 2.6, pz + 0.05), WOOD, false)
		for sh in 3:
			var y: float = y0 + 0.12 + sh * 0.86
			box(Vector3(x0 - 0.05, y, zc - d), Vector3(x1 + 0.05, y + 0.05, zc + d), WOOD, false, 2 if sh == 0 else 0)
			var x := x0 + 0.45
			while x < x1 - 0.35:
				var k := rng.randf()
				if k < 0.62:
					var sz := Vector3(rng.randf_range(0.5, 0.68), rng.randf_range(0.42, 0.62), rng.randf_range(0.55, 0.78))
					_crate(Vector3(x, y + 0.05, zc + rng.randf_range(-0.04, 0.04)), sz, false)
				elif k < 0.85:
					_amphora(Vector3(x, y + 0.05, zc), rng.randf_range(0.55, 0.72))
				x += rng.randf_range(0.72, 0.86)
		solids.append(AABB(Vector3(x0 - 0.1, y0, zc - d - 0.1), Vector3(x1 - x0 + 0.2, 2.65, d * 2.0 + 0.2)))

	## A storehouse: a long block, a loading porch, jars in rows.
	func storehouse(c: Vector3) -> void:
		taken.append(TownStreets.store_rect(c))
		var was := _bp
		_bp = "store_"
		var L := float(pv("store_length", 1.0))
		block(Vector2(c.x - 10 * L, c.z - 7 - 8 * (float(pv("store_depth", 1.0)) - 1.0)), Vector2(c.x + 10 * L, c.z + 1), 1, 0.0, 3, false, true, "wing")
		var nj := int(pv("store_jars", 5))
		var rows := int(pv("store_jar_rows", 0))
		_jar_k = float(pv("store_jar_size", 1.0))
		var jn := 0
		for x in ([-8.0, -4.0, 0.0, 4.0, 8.0] if nj == 5 else range(nj).map(func(i): return -8.0 * L + 16.0 * L * i / maxf(nj - 1, 1))):
			jn += 1
			sub(_bid, "jar%d" % jn, Vector3(c.x + x, 0, c.z + 4.0))
			_jar(Vector3(c.x + x, 0, c.z + 4.0))
			var second := rng.randf() < 0.6
			if (second and rows == 0) or rows == 2:
				sub(_bid, "jar%d_back" % jn, Vector3(c.x + x + 1.6, 0, c.z + 6.0))
				_jar(Vector3(c.x + x + 1.6, 0, c.z + 6.0))
		_jar_k = 1.0
		_bp = was
		spots.append(Vector3(c.x, 0, c.z + 9))
