class_name ShipInteriorLook
extends RefCounted
## Your ship's insides' look (CosmosShipInterior walks them, lights them, swings the door) - two decks, a stair
## between them. The upper: the bridge in the nose - its front open to the glass over it (the panorama: walls down
## to a sill, no ceiling under the windows), the pilot's throne forward on its lit dais at the helm's glowing
## screens, the crew's seats at the consoles under the windows, the bull's banners, the star map's pedestal - through
## an arch the quarters - a corridor between the cabins (the captain's, yours: the largest - its office, its galley, a
## big bed; the crew's four: a bunk, a locker, a lamp each) - then the lounge round the stairwell's railing: windows down
## both flanks (the view out), its bar (the barman behind it, stools before it, shelves of bottles), tables and chairs,
## a sofa, armchairs. The lower, level with the tail's doorway: the hold (your cargo's
## containers in their bays by the cargo hatch - most of it - and its boxes on racks aft, a crane on its rails), the engine room (the drive's reactor glowing blue in its
## cradles, the pipes out to the nacelles, the Fabricator's and the Refinery's terminals), the boarding bay at the
## tail (an airlock: suit lockers, a bench, its controls, an inner door that slides open before you) and the tail's
## door and its ramp - in the Minoan way (EmpireKit's "inside" material). The stair climbs forward from the hold up
## into the lounge. The rooms' layout (ROOMS, STAIR...) is the walker's decks too.
## Its properties are the ship's (MinoanShip: its hull, its parts, what the rooms need of it - one set for the two)
## and its own below (PROPS): the rooms follow the hull as those shape it (layout - MinoanShip.fit), the furniture
## with them; what the rooms need of the hull (MinoanShip's Insides) grows it. Built in its pieces (Morpheas's: "split"),
## each thing in it - the throne, a seat, a plant, a banner, the bed, a helmet - is a piece of its own ("pieces").
## Edited live in Morpheas (Talos): this file is the "Your ship's insides" entry's source.

const PROPS_FROM := "res://scripts/world/models/minoan_ship.gd"
## The port's containers (preloaded - with this script, on the main thread: a load() on a worker building a hold could
## wait on the main thread while it waits on the worker, freeing the scene - a deadlock; edits still reach it live).
const CONTAINER_LOOK := preload("res://scripts/world/looks/container_look.gd")
## As ECurve quad cages (station_ec.gd - track S2, always): the shell "body", each room a layer of its own
## ("part:rooms#bridge"...); the layout - decks, stair, lift, blocks - the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")

const FLOOR := -1.4                       # the lower deck: level with the tail's doorway's sill (the ramp's top)
const DECK := 2.8                         # a storey: the lower deck's floor to the upper's
const SLAB := 0.2                         # the upper deck's floor (the lower's ceiling its underside)
const UP := FLOOR + DECK                  # the upper deck's floor (1.4)
const LOW := UP - SLAB                    # the lower deck's ceiling (1.2: 2.6 m over its floor)
const CEIL := 4.0
## The rooms: [name, x half width, z from, z to, ceiling, deck (0 the lower, 1 the upper)] (ship space: -z is the
## nose) - the upper deck's fore to aft (the bridge, the quarters, the lounge), then the lower's (the hold, the engine
## room, the boarding bay at the tail's door: last).
const ROOMS := [["bridge", 5.2, -20.0, -9.0, 5.0, 1], ["quarters", 5.0, -9.0, 2.0, 4.2, 1], ["lounge", 5.0, 2.0, 14.0, 4.4, 1],
	["hold", 5.4, -12.0, 8.0, LOW, 0], ["engine", 5.4, 8.0, 18.0, LOW, 0], ["aft", 3.4, 18.0, 22.4, 2.0, 0]]
const UPPER := [0, 1, 2]                  # (ROOMS' on each deck, fore to aft)
const LOWER := [3, 4, 5]
## The stair between the decks, against the lounge's port wall: [x from, x to, z at its top (the upper deck's floor),
## z at its foot (the lower's)] - climbing forward, out of the hold up into the lounge, through a well in the lounge's
## floor (a railing round it). Walked as a slope (stair_y).
const STAIR := [-4.9, -3.6, 3.0, 7.4]
## The lift between the decks, against the lounge's starboard wall over the hold: [x from, x to, z from, z to, side (its
## shaft's open side: -1 its low x face, towards the middle)] - its platform rides the shaft (CosmosShipInterior; lift_step):
## step onto it and it takes you to the other deck; come up to its gate and it comes to you.
const LIFT := [3.4, 4.9, 2.6, 4.2, -1.0]
const LIFT_TIME := 3.0                    # s from one deck to the other
const RAMP := [3.0, 22.4, 6.6]           # half width, its hinge's z (the tail's door), its length
const DOOR_T := 0.26                     # the door's thickness
const SEAT := Vector3(0, UP, -17.7)      # (the pilot's throne: forward, under the glass)
const DAIS := 0.95                        # (its dais's height, two steps: the pilot's eyes well over the glass's lower edge)
## The pilot's eyes, seated (ship space): CosmosCam's first person from the cockpit.
const PILOT_EYE := Vector3(0, UP + 2.62, -17.6)
const SILL := 0.6                         # (the glazed bridge's walls: this high over the deck, a sill out to the glass's lower edge - the glass over them)
## [label, what it opens - an Automaton tab (int) or a device of the ship's own ("refinery", "fabricator": DeviceMenu), position
## (y: its deck's floor over the lower's - 0 or DECK)]: the star map on the bridge, the inventory by the cargo in the hold,
## the fabricator and the refinery in the engine room.
const TERMINALS := [["Star Map", 2, Vector3(3.3, DECK, -11.2)], ["Inventory", 0, Vector3(4.7, 0, -1.0)],
	["Fabricator", "fabricator", Vector3(4.7, 0, 10.8)], ["Refinery", "refinery", Vector3(4.7, 0, 14.6)]]
const DISPLAYS := {"Star Map": EmpireKit.SCR.STAR_MAP, "Fabricator": EmpireKit.SCR.WORKSHOP, "Refinery": EmpireKit.SCR.FLOWS}   # (what each console shows)
const HOLO := Vector3(3.3, UP, -11.2)    # (the star map's globe, on its pedestal)
## The boarding bay (the aft room, an airlock): its inner door - [z, half width, height] - in a wall across the
## way from the engine room; what stands in the rooms (walked round): [x0, z0, x1, z1, deck] - the bay's lockers and
## bench, the reactor, the coolant tank, the lounge's counter, its table and benches, its couch.
const LOCK := [18.0, 1.6, 2.6]
const BLOCKS := [[-3.4, 18.7, -2.86, 21.9, 0], [2.9, 18.9, 3.4, 21.5, 0], [-5.4, 9.3, -2.6, 16.7, 0], [4.2, 12.2, 5.4, 13.4, 0],
	# (the lounge: the bar's counter, its back counter, the stools, the tables and their chairs, the sofa, the plants, the
	# benches in its window bays)
	[2.7, 4.75, 3.4, 8.45, 1], [4.45, 4.75, 5.0, 8.45, 1], [2.1, 5.2, 2.5, 5.6, 1], [2.1, 6.4, 2.5, 6.8, 1], [2.1, 7.6, 2.5, 8.0, 1],
	[0.95, 9.85, 1.85, 10.75, 1], [0.95, 11.85, 1.85, 12.75, 1], [0.4, 10.05, 0.9, 10.55, 1], [1.9, 10.05, 2.4, 10.55, 1],
	[0.4, 12.05, 0.9, 12.55, 1], [1.9, 12.05, 2.4, 12.55, 1], [-3.5, 12.85, -0.9, 14.0, 1], [-4.75, 8.25, -4.05, 8.95, 1],
	[3.25, 13.05, 3.95, 13.75, 1], [5.7, 10.3, 6.2, 13.1, 1], [-6.2, 10.3, -5.7, 13.1, 1],
	# (the captain's cabin: the desk, its chair, the shelves, the galley and its cold store, the table and its chairs, the
	# bed and its night stands, the wardrobe; the crew's: each bunk, each locker)
	[-3.85, -8.9, -1.95, -8.0, 1], [-3.2, -7.65, -2.6, -7.05, 1], [-5.0, -8.85, -4.6, -6.15, 1], [-5.0, -6.2, -4.25, -2.85, 1],
	[-3.05, -4.65, -2.15, -3.75, 1], [-2.85, -5.2, -2.35, -4.65, 1], [-2.85, -3.75, -2.35, -3.2, 1], [-3.95, -0.45, -1.85, 1.95, 1],
	[-4.6, 1.45, -4.0, 1.95, 1], [-1.75, 1.45, -1.2, 1.95, 1], [-5.0, -1.5, -4.35, -0.2, 1],
	[3.9, -9.0, 5.0, -6.7, 1], [1.2, -9.0, 1.9, -8.25, 1], [3.9, -6.25, 5.0, -3.95, 1], [1.2, -6.25, 1.9, -5.5, 1],
	[3.9, -3.5, 5.0, -1.2, 1], [1.2, -3.5, 1.9, -2.75, 1], [3.9, -0.75, 5.0, 1.55, 1], [1.2, -0.75, 1.9, 0.0, 1]]
## The quarters' corridor (its half width) and the cabins off it: [whose, x from, z from, x to, z to, its doorway in the
## corridor's wall (z from, z to)] - the captain's (yours) to port, the largest; the crew's four to starboard (the
## helmsman's, the engineer's, the sensor officer's, the barman's - ShipCrew's beds); their walls (cabin_walls: the walker's
## blocks too), CABIN_WALL thick, their doorways CABIN_DOOR_H high; each crew's bunk along the hull at CABIN_BUNK_X.
const HALL := 1.1                         # (two abreast: 2 m clear between the doorways' frames)
const CABINS := [["captain", -5.0, -9.0, -HALL, 2.0, -2.4, -1.4],
	["helm", HALL, -9.0, 5.0, -6.25, -7.3, -6.4], ["engine", HALL, -6.25, 5.0, -3.5, -4.55, -3.65],
	["sensors", HALL, -3.5, 5.0, -0.75, -1.8, -0.9], ["bar", HALL, -0.75, 5.0, 2.0, 0.95, 1.85]]
const CABIN_WALL := 0.12
const CABIN_DOOR_H := 2.25
const CABIN_BUNK_X := 4.45
const BED_TOP := 0.56                     # (a bunk's mattress over its deck: where its sleeper lies)
const BAR_STOOLS := [5.4, 6.6, 7.8]        # (the stools before the bar: z, at x 2.3)
const TABLES := [10.3, 12.3]               # (the lounge's tables: z, at x 1.4 - a chair either side)
const NOOK_H := 2.6                       # (the lounge's window bays: how high, over its deck)
const NOOK_X := 7.0                       # (and how far out: the lining under the glass)
const NOOK_BENCH := 0.95                  # (their benches: this far out from the lounge's wall)
## Your crew's stations (ShipCrew - [kind, where, facing, clip, (the way in: points walked to it from the corridor)]): the
## helm and the sensors in the crew's seats at the bridge's console, the reactor's window and the coolant tank in the
## engine room (mending: sparks), the hold's racks, the bar (its barman, behind it); off duty the lounge's chairs at its
## tables and the stools at the bar; asleep, each one's bunk in his cabin (the beds: CABINS' order from the second).
const CREW_POSTS := [["helm", Vector3(2.6, UP, -17.6), Vector3(0, 0, -1), "sit"], ["sensors", Vector3(-2.6, UP, -17.6), Vector3(0, 0, -1), "sit"],
	["engine", Vector3(-2.35, FLOOR, 13.0), Vector3(-1, 0, 0), "console"], ["repair", Vector3(3.75, FLOOR, 12.8), Vector3(1, 0, 0), "console"],
	["hold", Vector3(-4.25, FLOOR, 1.0), Vector3(-1, 0, 0), "console"],
	["bar", Vector3(3.9, UP, 6.6), Vector3(-1, 0, 0), "console", [Vector3(0, UP, 9.2), Vector3(3.9, UP, 9.2)]],
	["rest", Vector3(0.65, UP, 10.3), Vector3(1, 0, 0), "sit"], ["rest", Vector3(2.15, UP, 10.3), Vector3(-1, 0, 0), "sit", [Vector3(0, UP, 9.4), Vector3(2.15, UP, 9.4)]],
	["rest", Vector3(0.65, UP, 12.3), Vector3(1, 0, 0), "sit"], ["rest", Vector3(2.15, UP, 12.3), Vector3(-1, 0, 0), "sit", [Vector3(0, UP, 11.3), Vector3(2.15, UP, 11.3)]],
	["rest", Vector3(5.95, UP, 11.1), Vector3(1, 0, 0), "sit", [Vector3(0, UP, 9.3), Vector3(4.4, UP, 9.3), Vector3(4.4, UP, 11.1)]],
	["rest", Vector3(5.95, UP, 12.3), Vector3(1, 0, 0), "sit", [Vector3(0, UP, 9.3), Vector3(4.4, UP, 9.3), Vector3(4.4, UP, 12.3)]],
	["rest", Vector3(-5.95, UP, 11.1), Vector3(-1, 0, 0), "sit", [Vector3(0, UP, 9.3), Vector3(-4.0, UP, 9.3), Vector3(-4.4, UP, 11.1)]],
	["rest", Vector3(-5.95, UP, 12.3), Vector3(-1, 0, 0), "sit", [Vector3(0, UP, 9.3), Vector3(-4.0, UP, 9.3), Vector3(-4.4, UP, 12.3)]],
	["rest", Vector3(2.3, UP, 5.4), Vector3(1, 0, 0), "stool"], ["rest", Vector3(2.3, UP, 6.6), Vector3(1, 0, 0), "stool"],
	["rest", Vector3(2.3, UP, 7.8), Vector3(1, 0, 0), "stool"],
	["bed", Vector3(CABIN_BUNK_X, UP + BED_TOP, -7.95), Vector3(0, 0, 1), "sleep", [Vector3(0, UP, -6.85), Vector3(1.5, UP, -6.85), Vector3(3.35, UP, -7.8)]],
	["bed", Vector3(CABIN_BUNK_X, UP + BED_TOP, -5.2), Vector3(0, 0, 1), "sleep", [Vector3(0, UP, -4.1), Vector3(1.5, UP, -4.1), Vector3(3.35, UP, -5.05)]],
	["bed", Vector3(CABIN_BUNK_X, UP + BED_TOP, -2.45), Vector3(0, 0, 1), "sleep", [Vector3(0, UP, -1.35), Vector3(1.5, UP, -1.35), Vector3(3.35, UP, -2.3)]],
	["bed", Vector3(CABIN_BUNK_X, UP + BED_TOP, 0.3), Vector3(0, 0, 1), "sleep", [Vector3(0, UP, 1.4), Vector3(1.5, UP, 1.4), Vector3(3.35, UP, 0.45)]]]
## The lamps (CosmosShipInterior's, Morpheas's): [where, range, energy, colour] - the bridge, the quarters' corridor, the lounge,
## the hold, the engine room (the reactor's blue), the boarding bay, the hold's fore end, the lift's landings (below, above), its
## shaft between; the captain's cabin, the crew's cabins, over the bar; the lift's (on its platform: LIFT_LAMP over it).
const LIGHTS := [[Vector3(0, UP + 2.5, -14.5), 10.0, 0.7, Color(1.0, 0.78, 0.55)], [Vector3(0, UP + 2.4, -3.5), 6.0, 0.4, Color(1.0, 0.78, 0.55)],
	[Vector3(0, UP + 2.4, 8.0), 8.0, 0.55, Color(1.0, 0.78, 0.55)], [Vector3(0, LOW - 0.3, -2.0), 9.0, 0.55, Color(1.0, 0.8, 0.6)],
	[Vector3(-1.0, LOW - 0.4, 13.0), 7.0, 0.6, Color(0.6, 0.8, 1.0)], [Vector3(0, FLOOR + 2.9, 20.2), 5.0, 0.5, Color(1.0, 0.78, 0.55)],
	[Vector3(0, LOW - 0.3, -9.0), 7.0, 0.5, Color(1.0, 0.8, 0.6)], [Vector3(1.4, LOW - 0.3, 5.6), 9.0, 2.0, Color(1.0, 0.85, 0.65)],
	[Vector3(2.0, UP + 2.5, 3.4), 6.0, 0.7, Color(1.0, 0.85, 0.65)], [Vector3(4.15, UP - 0.6, 3.4), 3.0, 0.5, Color(1.0, 0.9, 0.75)],
	[Vector3(-3.0, UP + 2.3, -3.6), 7.5, 0.6, Color(1.0, 0.8, 0.6)], [Vector3(3.0, UP + 2.3, -3.6), 7.5, 0.5, Color(1.0, 0.8, 0.6)],
	[Vector3(3.9, UP + 2.3, 6.6), 4.5, 0.7, Color(1.0, 0.72, 0.42)]]

## The insides' own properties (AssetProps; the ship's come first - PROPS_FROM): the rooms' layout, the shell, the
## furnishing room by room. Each default is the insides as the game makes them.
const PROPS := [
	["Layout", [
		["bridge_length", 0.0, -4.0, 4.0, "The wall between the bridge and the quarters moved aft (over 0) or forward (m): a longer or shorter bridge."],
		["quarters_length", 0.0, -4.0, 5.0, "The way from the quarters into the lounge moved aft (over 0) or forward (m)."],
		["airlock_length", 0.0, -2.0, 3.0, "The boarding bay longer (over 0) or shorter (m): the wall with its inner door moved forward or back."],
		["bridge_ceiling", 0.0, -0.3, 1.2, "The bridge's ceiling higher (over 0) or lower (m)."],
		["quarters_ceiling", 0.0, -0.3, 1.2, "The quarters' ceiling higher (over 0) or lower (m)."],
		["lounge_ceiling", 0.0, -0.3, 1.0, "The lounge's ceiling higher (over 0) or lower (m)."],
		["stair_width", 1.3, 1.0, 1.8, "How wide the stair between the decks is (m)."],
		["lift_width", 1.5, 1.2, 2.2, "How wide the lift's shaft between the decks is, across the ship (m)."],
	]],
	["Shell", [
		["rib_pitch", 2.6, 1.4, 5.0, "How far apart the ribs across the rooms are (m)."],
		["rib_size", 1.0, 0.3, 2.5, "How heavy the ribs are (x their own)."],
		["wall_band", 1.0, 0.0, 3.0, "The red band along the walls (x its height; 0 none)."],
		["deck_lamps", 1.0, 0.0, 3.0, "The lit strips along the deck's edges (x their width; 0 none)."],
		["ceiling_lamps", 1.0, 0.0, 2.0, "The lamps between the ribs overhead (x their width; 0 none)."],
		["window_posts", 2.6, 1.0, 4.5, "How far either side of the middle the posts between the bridge's front windows stand (m)."],
	]],
	["Bridge", [
		["dais_size", 1.0, 0.5, 1.5, "The throne's lit dais (x its own)."],
		["throne_size", 1.15, 0.7, 1.6, "The captain's throne (its size)."],
		["crew_seats", 2, 0, 4, "The crew's seats at the consoles under the windows."],
		["console_screens", 4, 1, 8, "The screens along the consoles under the windows."],
		["holo_size", 1.0, 0.4, 2.0, "The star map's pedestal (x its own)."],
		["medallion", 0.75, 0.0, 1.5, "The emblem in the bridge's floor (its radius, m; 0 none)."],
	]],
	["Quarters and lounge", [
		["bed_size", 1.0, 0.7, 1.4, "The bed (x its own)."],
		["shelf_rows", 3, 0, 6, "The shelves on the quarters' wall."],
		["couch_length", 2.6, 1.2, 3.6, "The couch's length (m)."],
		["rug_size", 1.0, 0.0, 2.0, "The rug, and the runner from the bridge (x their own; 0 none)."],
		["arch_lintel", 0.4, 0.1, 1.0, "How deep the arch's lintel from the bridge is (m)."],
		["table_length", 2.0, 1.2, 2.6, "The lounge's table (its length, m)."],
		["railing_height", 1.0, 0.85, 1.2, "How high the railing round the stairwell stands (m)."],
	]],
	["Hold and engine room", [
		["crane", 0, ["the design's own", "none"], "The crane on its rails under the hold's ceiling."],
		["crane_position", -4.0, -11.0, 6.0, "Where along the hold the crane stands (m along the ship)."],
		["hazard_lines", 0.4, 0.0, 1.2, "How wide the hazard stripes across the hold's floor are (m; 0 none)."],
		["racks", 1, 0, 1, "The racks for the cargo's boxes by the hold's way aft (1 - there; 0 none)."],
		["container_share", 0.55, 0.3, 0.75, "How much of the hold's length, from its fore wall, is the container area by the cargo hatch (the rest, aft by the way in, the boxes')."],
		["container_rows", 0, 0, 6, "The container bays' rows along the ship (0: as many as the area holds)."],
		["reactor_size", 1.0, 0.7, 1.2, "The drive's reactor in the engine room (x its own)."],
		["pipes", 1.0, 0.0, 2.0, "The pipes along the engine room's ceiling and out to the nacelles (x their girth; 0 none)."],
	]],
	["Boarding bay", [
		["locker_pitch", 0.64, 0.5, 1.2, "How wide each suit locker in the boarding bay is (m)."],
		["helmets", 0, ["on the shelf", "none"], "The helmets on the shelf over the suit lockers."],
		["bench_size", 1.0, 0.3, 1.5, "The bench along the boarding bay's wall (x its own)."],
		["inner_door_width", 1.6, 1.0, 2.6, "The boarding bay's inner door (its half width, m)."],
		["inner_door_height", 2.6, 2.1, 3.2, "The boarding bay's inner door's height (m)."],
	]],
	["Furnishing", [
		["banner_size", 1.0, 0.0, 2.0, "The bull's banners on the walls (x their own; 0 none)."],
		["plants", 1.0, 0.0, 2.0, "The potted plants (x their own; 0 none)."],
	]],
]


## The rooms' mesh arrays, the door's and the ramp's meshes, the layout (any thread). params: "props" - the values
## (AssetProps; none: the game's); "split" (true): the rooms in their pieces too ("pieces": {name: arrays} - "shell" the
## floors, walls and ribs; the rest each a thing in them: the very same triangles).
static func build(_seed := 0, params := {}) -> Dictionary:
	var lay := layout(params.get("props", {}))
	if bool(params.get("split", false)):
		lay["marks"] = [["shell", 0]]
	var aft: Array = (lay["rooms"] as Array).back()
	var ec := {}
	var rooms := dress(lay, ec)
	var out := {"rooms": rooms, "door": _door_mesh(float(aft[1]), float(aft[4]) - float(lay["floor"])), "plank": _plank_mesh(float(lay["ramp"][0]) - 0.2, _ext_len(lay)),
		"leaf": _leaf_mesh(float(lay["lock"][1]), float(lay["lock"][2])), "layout": lay}
	if lay.has("marks"):
		out["pieces"] = _pieces(rooms, lay["marks"])
		lay.erase("marks")
	if ec.has("ecm"):
		out["ecm"] = ec["ecm"]
	return out


# --- The decks and the stair: what the walker reads (CosmosShipInterior; the traders' insides too) ---------------

## The stair `st` ([x from, x to, z at the top, z at the foot, y at the foot, y at the top]) - its walked slope's height at `z`.
static func stair_y(st: Array, z: float) -> float:
	var k := clampf((float(st[3]) - z) / maxf(float(st[3]) - float(st[2]), 0.01), 0.0, 1.0)
	return lerpf(float(st[4]), float(st[5]), k)


## On stair `st` at `l` (within `pad` of its sides, along it, its slope's height near `l.y`)?
static func on_stair(st: Array, l: Vector3, pad := 0.0) -> bool:
	if st.is_empty() or l.x < float(st[0]) - pad or l.x > float(st[1]) + pad or l.z < float(st[2]) or l.z > float(st[3]):
		return false
	return absf(l.y - stair_y(st, l.z)) < 0.65


## Over the stair's footprint (its well in the upper floor, the space under it in the lower)?
static func over_stair(st: Array, l: Vector3) -> bool:
	return not st.is_empty() and l.x > float(st[0]) and l.x < float(st[1]) and l.z > float(st[2]) and l.z < float(st[3])


## `l` (on stair `st`) kept on its treads: between its sides, `m` in from them (no more than leaves it walkable).
static func keep_on_stair(st: Array, l: Vector3, m: float) -> Vector3:
	var mm := minf(m, (float(st[1]) - float(st[0])) * 0.5 - 0.05)
	return Vector3(clampf(l.x, float(st[0]) + mm, float(st[1]) - mm), l.y, l.z)


## `p` pushed out of box [x0, z0, x1, z1] (grown by `m`) the shortest way, if it's in it.
static func push_out_of(b: Array, p: Vector3, m: float) -> Vector3:
	var x0: float = float(b[0]) - m
	var z0: float = float(b[1]) - m
	var x1: float = float(b[2]) + m
	var z1: float = float(b[3]) + m
	if p.x <= x0 or p.x >= x1 or p.z <= z0 or p.z >= z1:
		return p
	var opts := [[p.x - x0, Vector3(x0, p.y, p.z)], [x1 - p.x, Vector3(x1, p.y, p.z)], [p.z - z0, Vector3(p.x, p.y, z0)], [z1 - p.z, Vector3(p.x, p.y, z1)]]
	opts.sort_custom(func(a, c): return a[0] < c[0])
	return opts[0][1]


## The stair as the layout has it (the walker's form: [x from, x to, z top, z foot, y foot, y top]).
static func stair_of(lay: Dictionary) -> Array:
	var st: Array = lay["stair"]
	return [st[0], st[1], st[2], st[3], float(lay["floor"]), float(lay["up"])]


## (A mesh) A stair `st` (the walker's form): steel treads from its foot up to its top, `n` of them, a stringer each
## side, a handrail along its open side (`open`: -1 its low x side, 1 its high), the space under it closed by a panel
## along its open side and a wall across at its top.
static func stairs(m: EmpireKit.Mesher, st: Array, n: int, open := 1.0) -> void:
	var x0: float = st[0]
	var x1: float = st[1]
	var zt: float = st[2]
	var zf: float = st[3]
	var y0: float = st[4]
	var y1: float = st[5]
	var run := (zf - zt) / n
	var rise := (y1 - y0) / n
	var w := x1 - x0
	var xm := (x0 + x1) * 0.5
	for i in n:
		var y := y0 + (i + 1) * rise
		var z := zf - (i + 0.5) * run
		m.boxat(Vector3(w - 0.14, 0.06, run + 0.03), Vector3(xm, y - 0.03, z), EmpireKit.STEEL)
		m.boxat(Vector3(w - 0.3, 0.015, 0.05), Vector3(xm, y + 0.005, z + run * 0.5 - 0.05), EmpireKit.HAZARD)   # (a hazard edge on each)
		m.boxat(Vector3(w - 0.14, rise, 0.03), Vector3(xm, y - rise * 0.5, z + run * 0.5), EmpireKit.IRON)   # (its riser)
	var ang := atan2(y1 - y0, zf - zt)
	var len := sqrt(pow(zf - zt, 2.0) + pow(y1 - y0, 2.0))
	var tilt := Basis(Vector3.RIGHT, ang)
	for sx: float in [x0 + 0.035, x1 - 0.035]:   # (the stringers)
		m.box(Vector3(0.07, 0.32, len + 0.1), Transform3D(tilt, Vector3(sx, (y0 + y1) * 0.5 + 0.02, (zt + zf) * 0.5)), EmpireKit.STEEL)
	var hx := x1 - 0.04 if open > 0.0 else x0 + 0.04
	var wx := x0 + 0.05 if open > 0.0 else x1 - 0.05
	for hx2: float in [hx, wx]:   # (handrails: the open side's on posts, the wall's on brackets)
		m.cyl(Vector3(hx2, y0 + 0.95, zf), Vector3(hx2, y1 + 0.95, zt), 0.03, 0.03, EmpireKit.STEEL, 6)
	for k in 4:
		var z := lerpf(zf - 0.15, zt + 0.15, k / 3.0)
		var y := stair_y(st, z)
		m.cyl(Vector3(hx, y, z), Vector3(hx, y + 0.95, z), 0.025, 0.025, EmpireKit.STEEL, 6)
	m.box(Vector3(0.04, 0.04, len * 0.92), Transform3D(tilt, Vector3(wx + signf(xm - wx) * 0.02, (y0 + y1) * 0.5 + 0.05, (zt + zf) * 0.5)), EmpireKit.LAMP)   # (a lit strip along the wall's stringer)
	# (the space under it: a panel along the open side, from the deck up to the stringer; a wall across under its top)
	var px := x1 + 0.01 if open > 0.0 else x0 - 0.01
	var a := Vector3(px, y0, zf - 0.05)
	var b := Vector3(px, y1 - 0.3, zt)
	var c := Vector3(px, y0, zt)
	m.tri(a, b, c, EmpireKit.MAIN, Vector3(xm, y0 + 0.3, (zt * 2.0 + zf) / 3.0))
	m.tri(a, c, b, EmpireKit.MAIN, Vector3(px + signf(px - xm) * 1.0, y0 + 0.3, (zt * 2.0 + zf) / 3.0))
	m.boxat(Vector3(w, y1 - y0 - 0.3, 0.1), Vector3(xm, (y0 + y1 - 0.3) * 0.5, zt + 0.05), EmpireKit.MAIN)


## (A mesh) A railing along a line at deck height `y` from `a` to `b` (x, z): posts every metre or so, a top rail
## `h` high, a mid rail, a kick plate, a lit strip under its top rail.
static func railing(m: EmpireKit.Mesher, a: Vector2, b: Vector2, y: float, h := 1.0) -> void:
	var len := a.distance_to(b)
	var n := maxi(1, int(ceil(len / 1.1)))
	for k in n + 1:
		var p := a.lerp(b, float(k) / n)
		m.cyl(Vector3(p.x, y, p.y), Vector3(p.x, y + h, p.y), 0.035, 0.035, EmpireKit.STEEL, 8)
	var mid := (a + b) * 0.5
	var yaw := atan2(b.x - a.x, b.y - a.y)
	m.cyl(Vector3(a.x, y + h, a.y), Vector3(b.x, y + h, b.y), 0.04, 0.04, EmpireKit.STEEL, 8)
	m.cyl(Vector3(a.x, y + h * 0.5, a.y), Vector3(b.x, y + h * 0.5, b.y), 0.022, 0.022, EmpireKit.STEEL, 6)
	m.boxat(Vector3(0.03, 0.12, len), Vector3(mid.x, y + 0.06, mid.y), EmpireKit.ACCENT, yaw)
	m.boxat(Vector3(0.025, 0.025, len - 0.1), Vector3(mid.x, y + h - 0.06, mid.y), EmpireKit.LAMP, yaw)


## (A mesh) A slab of deck `hw` half wide from `z0` to `z1`, `t` thick, its top at `y` - but for the holes `holes`
## ([[x from, x to, z from, z to]...]) through it (a stairwell, a lift's shaft).
static func slab(m: EmpireKit.Mesher, hw: float, z0: float, z1: float, y: float, t: float, zone: int, holes := []) -> void:
	var cy := y - t * 0.5
	var cuts: Array = [z0, z1]
	var hs: Array = []
	for h: Array in holes:
		if float(h[3]) <= z0 or float(h[2]) >= z1 or float(h[1]) <= -hw or float(h[0]) >= hw:
			continue
		hs.append(h)
		cuts.append_array([clampf(float(h[2]), z0, z1), clampf(float(h[3]), z0, z1)])
	cuts.sort()
	for i in cuts.size() - 1:
		var za: float = cuts[i]
		var zb: float = cuts[i + 1]
		if zb - za < 0.001:
			continue
		var zm := (za + zb) * 0.5
		var spans: Array = []   # (the holes across this stretch: x from, x to)
		for h: Array in hs:
			if float(h[2]) < zm and float(h[3]) > zm:
				spans.append([maxf(float(h[0]), -hw), minf(float(h[1]), hw)])
		spans.sort_custom(func(p, q): return p[0] < q[0])
		var x := -hw
		for sp: Array in spans:
			if float(sp[0]) > x + 0.001:
				m.boxat(Vector3(float(sp[0]) - x, t, zb - za), Vector3((x + float(sp[0])) * 0.5, cy, zm), zone)
			x = maxf(x, float(sp[1]))
		if hw > x + 0.001:
			m.boxat(Vector3(hw - x, t, zb - za), Vector3((x + hw) * 0.5, cy, zm), zone)


## (A mesh) A box running along z (`size`, centred at `at`) but for the stretch `za` .. `zb` (nothing drawn there).
static func _gap_z(m: EmpireKit.Mesher, size: Vector3, at: Vector3, zone: int, za: float, zb: float) -> void:
	var z0 := at.z - size.z * 0.5
	var z1 := at.z + size.z * 0.5
	if zb <= z0 or za >= z1:
		m.boxat(size, at, zone)
		return
	if za > z0 + 0.05:
		m.boxat(Vector3(size.x, size.y, za - z0), Vector3(at.x, at.y, (z0 + za) * 0.5), zone)
	if zb < z1 - 0.05:
		m.boxat(Vector3(size.x, size.y, z1 - zb), Vector3(at.x, at.y, (zb + z1) * 0.5), zone)


# --- The cargo hatch: its doorway through the hold's starboard wall, out through the hull ------------------

const RECESS := 0.02    # m: the hatch passage's lining set in from the wall's face and into its opening (out of their planes)

## The cabins' walls (CABINS) as the walker's blocks: [x0, z0, x1, z1, deck] - the corridor's either side but for the
## doorways, the walls across at each cabin's ends; the sides of the lounge's window bays (CosmosShipInterior.confine:
## you - and the camera, read through it - on your side of them).
static func cabin_walls() -> Array:
	var out: Array = []
	var h := CABIN_WALL * 0.5
	for c: Array in CABINS:
		var hx: float = c[3] if float(c[1]) < 0.0 else c[1]
		var ox: float = c[1] if float(c[1]) < 0.0 else c[3]
		for seg: Array in [[c[2], c[5]], [c[6], c[4]]]:
			if float(seg[1]) - float(seg[0]) > 0.01:
				out.append([hx - h, float(seg[0]), hx + h, float(seg[1]), 1])
		for z: float in [c[2], c[4]]:
			out.append([minf(hx, ox), z - h, maxf(hx, ox), z + h, 1])
	for n: Array in nooks():   # (the lounge's window bays: their sides)
		var x0: float = minf(absf(float(n[0])), absf(float(n[2]))) + 0.6
		var sx := signf(float(n[0]) + float(n[2]))
		for z: float in [float(n[1]) - 0.06, float(n[3]) + 0.06]:
			out.append([minf(sx * x0, sx * (NOOK_X + 0.3)), z - 0.06, maxf(sx * x0, sx * (NOOK_X + 0.3)), z + 0.06, 1])
	return out


## The cargo hatch as the layout has it: [z from, z to, y from (the hold's floor), y to, x of the hold's wall, x of the
## hull's flank] - its hole in the hull MinoanShip's (CARGO), its leaf CargoHatch's.
## The cargo hatch's height over the hold's floor: ShipKit's, no higher than the hold's ceiling less 0.1 m (2.5 m here).
static func hatch_height() -> float:
	return minf(ShipKit.HATCH_H, LOW - FLOOR - 0.1)


static func hatch_cut(lay: Dictionary) -> Array:
	var r: Array = lay["rooms"][LOWER[0]]
	var zc := place(lay, Vector3(0, FLOOR, MinoanShip.CARGO)).z
	var fl := float(lay["floor"])
	return [zc - ShipKit.HATCH_W * 0.5, zc + ShipKit.HATCH_W * 0.5, fl, fl + hatch_height(), float(r[1]) + 0.2, MinoanShip.flank_x(zc)]


## (A mesh) A box (`size`, centred at `at`) but for the doorway `cut` ([z from, z to, y from, y to...] - none: whole)
## through it: the pieces fore and aft of it, the piece over it.
static func _cut_box(m: EmpireKit.Mesher, size: Vector3, at: Vector3, zone: int, cut: Array) -> void:
	var z0 := at.z - size.z * 0.5
	var z1 := at.z + size.z * 0.5
	var y0 := at.y - size.y * 0.5
	var y1 := at.y + size.y * 0.5
	if cut.is_empty() or z1 <= float(cut[0]) or z0 >= float(cut[1]) or y1 <= float(cut[2]) or y0 >= float(cut[3]):
		m.boxat(size, at, zone)
		return
	if float(cut[0]) > z0 + 0.01:
		m.boxat(Vector3(size.x, size.y, float(cut[0]) - z0), Vector3(at.x, at.y, (z0 + float(cut[0])) * 0.5), zone)
	if float(cut[1]) < z1 - 0.01:
		m.boxat(Vector3(size.x, size.y, z1 - float(cut[1])), Vector3(at.x, at.y, (float(cut[1]) + z1) * 0.5), zone)
	var za := maxf(z0, float(cut[0]))
	var zb := minf(z1, float(cut[1]))
	if y1 > float(cut[3]) + 0.01:
		m.boxat(Vector3(size.x, y1 - float(cut[3]), zb - za), Vector3(at.x, (float(cut[3]) + y1) * 0.5, (za + zb) * 0.5), zone)
	if y0 < float(cut[2]) - 0.01:
		m.boxat(Vector3(size.x, float(cut[2]) - y0, zb - za), Vector3(at.x, (y0 + float(cut[2])) * 0.5, (za + zb) * 0.5), zone)


## (A mesh) The hatch's passage `cut` (hatch_cut's form, or TraderInteriorLook's) from the room's wall out through the
## hull: its floor (a hazard edge at each end), its ceiling with a lamp, its two jambs; a light and a panel beside it.
static func hatch_passage(m: EmpireKit.Mesher, cut: Array) -> void:
	var z0: float = float(cut[0]) + RECESS   # (its jambs and lintel stand a little into the opening: over the wall's cut
	var z1: float = float(cut[1]) - RECESS   # edges, never in their planes - no z-fighting)
	var y0: float = cut[2]
	var y1: float = float(cut[3]) - RECESS
	var xi: float = float(cut[4]) - 0.2
	var xo: float = float(cut[5]) + 0.05
	var xr := xi + RECESS   # (its lining starts a little in from the wall's face: never in the face's plane - no z-fighting)
	var d := xo - xr
	var xm := (xr + xo) * 0.5
	var zm := (z0 + z1) * 0.5
	m.boxat(Vector3(d, 0.2, z1 - z0 + 0.3), Vector3(xm, y0 - 0.1, zm), EmpireKit.STEEL)
	m.boxat(Vector3(d, 0.2, z1 - z0 + 0.3), Vector3(xm, y1 + 0.1, zm), EmpireKit.STEEL)
	for e: float in [z0 - 0.1, z1 + 0.1]:
		m.boxat(Vector3(d, y1 - y0 + 0.4, 0.2), Vector3(xm, (y0 + y1) * 0.5, e), EmpireKit.IRON)
	for x: float in [xi + 0.15, xo - 0.15]:
		m.boxat(Vector3(0.2, 0.02, z1 - z0 - 0.1), Vector3(x, y0 + 0.01, zm), EmpireKit.HAZARD)
	m.boxat(Vector3(d - 0.3, 0.04, 0.3), Vector3(xm, y1 - 0.02, zm), EmpireKit.LAMP)
	m.boxat(Vector3(0.06, 0.4, 0.26), Vector3(xi - 0.03, y0 + 1.3, z0 - 0.45), EmpireKit.IRON)   # (its controls, in the hold beside it - out from the wall)
	m.panel(Vector3(xi - 0.075, y0 + 1.34, z0 - 0.45), Vector3(0, 0, 0.09), Vector3(0, -0.12, 0), EmpireKit.SCREEN, Vector3(-1, 0, 0), EmpireKit.scr(EmpireKit.SCR.RADAR))
	m.tone = EmpireKit.LAMP_RED
	m.boxat(Vector3(0.04, 0.08, 0.5), Vector3(xi - 0.02, y1 + 0.12, zm), EmpireKit.LAMP)   # (a warning light over it)
	m.tone = 0.0


## (A mesh) A box running along x (`size`, centred at `at`) but for where the holes `holes` ([[x from, x to, z from,
## z to]...]) cross it.
static func _gap_x(m: EmpireKit.Mesher, size: Vector3, at: Vector3, zone: int, holes: Array) -> void:
	var x := at.x - size.x * 0.5
	var x1 := at.x + size.x * 0.5
	var spans: Array = []
	for h: Array in holes:
		if at.z + size.z * 0.5 > float(h[2]) - 0.05 and at.z - size.z * 0.5 < float(h[3]) + 0.05:
			spans.append([float(h[0]) - 0.05, float(h[1]) + 0.05])
	spans.sort_custom(func(p, q): return p[0] < q[0])
	for sp: Array in spans:
		if float(sp[0]) > x + 0.05:
			m.boxat(Vector3(minf(float(sp[0]), x1) - x, size.y, size.z), Vector3((x + minf(float(sp[0]), x1)) * 0.5, at.y, at.z), zone)
		x = maxf(x, float(sp[1]))
	if x1 > x + 0.05:
		m.boxat(Vector3(x1 - x, size.y, size.z), Vector3((x + x1) * 0.5, at.y, at.z), zone)


# --- The lift: its platform rides its shaft between the decks ---------------------------------------------

## The lift as the layout has it (the walker's form: [x from, x to, z from, z to, y of the lower deck, y of the upper, side]).
static func lift_of(lay: Dictionary) -> Array:
	var lf: Array = lay["lift"]
	return [lf[0], lf[1], lf[2], lf[3], float(lay["floor"]), float(lay["up"]), lf[4]]


## Within lift `lf`'s shaft (its footprint, `pad` more all round) at `l`?
static func in_shaft(lf: Array, l: Vector3, pad := 0.0) -> bool:
	return not lf.is_empty() and l.x > float(lf[0]) - pad and l.x < float(lf[1]) + pad and l.z > float(lf[2]) - pad and l.z < float(lf[3]) + pad


## On its platform (at `py`) at `l`: in its shaft, at its height.
static func on_lift(lf: Array, l: Vector3, py: float) -> bool:
	return in_shaft(lf, l) and absf(l.y - py) < 0.7


## Its platform standing at the deck at `y` (its gate there open)?
static func lift_at(py: float, y: float) -> bool:
	return absf(py - y) < 0.03


## The decks lift `lf` serves (their floors' y, lowest first): its 8th entry's, else its lowest and highest.
static func lift_levels(lf: Array) -> Array:
	return lf[7] if lf.size() > 7 else [lf[4], lf[5]]


## Its platform standing at one of its decks?
static func lift_at_deck(lf: Array, py: float) -> bool:
	for y: float in lift_levels(lf):
		if lift_at(py, y):
			return true
	return false


## The deck of its `levels` nearest `y` (its index).
static func lift_nearest(levels: Array, y: float) -> int:
	var best := 0
	for i in levels.size():
		if absf(float(levels[i]) - y) < absf(float(levels[best]) - y):
			best = i
	return best


## `l` on its platform (at `py`) kept on it, `m` in from its shaft's walls - out through its open side only while it
## stands at a deck.
static func keep_on_lift(lf: Array, l: Vector3, m: float, py: float) -> Vector3:
	var mx := minf(m, (float(lf[1]) - float(lf[0])) * 0.5 - 0.05)
	var mz := minf(m, (float(lf[3]) - float(lf[2])) * 0.5 - 0.05)
	var lo := float(lf[0]) + mx
	var hi := float(lf[1]) - mx
	if lift_at_deck(lf, py):
		if float(lf[6]) < 0.0:
			lo = -INF
		else:
			hi = INF
	return Vector3(clampf(l.x, lo, hi), l.y, clampf(l.z, float(lf[2]) + mz, float(lf[3]) - mz))


## The middle of its opening on a deck (x, z): where you come up to its gate.
static func lift_door(lf: Array) -> Vector2:
	return Vector2(float(lf[0]) if float(lf[6]) < 0.0 else float(lf[1]), (float(lf[2]) + float(lf[3])) * 0.5)


## (Each frame) The lift of `node` (its state in its metas: "lift_y" its platform's height, "lift_to" where it's going,
## "lift_from", "lift_t"; "lift_wait" / "lift_rode" - you on it; "lift_dir" the way it last went; "lift_call" a deck
## asked for - the interact key, a crewman) moved along: you on its platform, still a moment - it takes you a deck on
## the way it last went (two decks: to the other; once: off it and on again for another ride); you come up to its gate
## on a deck where it isn't - it comes to you. `wl`: you, in the deck's space (Vector3.INF: not aboard). Its
## platform's height.
static func lift_step(node: Object, lf: Array, wl: Vector3, delta: float) -> float:
	var lv := lift_levels(lf)
	var lo: float = lv[0]
	var py := float(node.get_meta("lift_y", lo))
	var to := float(node.get_meta("lift_to", py))
	if is_equal_approx(py, to):
		var on := wl != Vector3.INF and on_lift(lf, wl, py)
		if node.has_meta("lift_call"):   # (a deck asked for)
			to = float(node.get_meta("lift_call"))
			node.remove_meta("lift_call")
			node.set_meta("lift_rode", true)
		elif on:
			var t := float(node.get_meta("lift_wait", 0.0)) + delta
			node.set_meta("lift_wait", t)
			if t > 0.8 and not bool(node.get_meta("lift_rode", false)):
				var i := lift_nearest(lv, py)
				var dir := int(node.get_meta("lift_dir", 1 if i == 0 else -1))
				if i + dir < 0 or i + dir >= lv.size():
					dir = -dir
				to = lv[clampi(i + dir, 0, lv.size() - 1)]
				node.set_meta("lift_rode", true)
		else:
			node.set_meta("lift_wait", 0.0)
			node.set_meta("lift_rode", false)
			if wl != Vector3.INF:
				var dp := lift_door(lf)
				for y: float in lv:
					if not lift_at(py, y) and absf(wl.y - y) < 0.7 and Vector2(wl.x, wl.z).distance_to(dp) < 2.0:
						to = y   # (called to your deck)
		if not is_equal_approx(py, to):
			node.set_meta("lift_from", py)
			node.set_meta("lift_t", 0.0)
			node.set_meta("lift_to", to)
			node.set_meta("lift_dir", 1 if to > py else -1)
		return py
	var from := float(node.get_meta("lift_from", py))
	var tt := float(node.get_meta("lift_t", 0.0)) + delta
	var k := clampf(tt / (LIFT_TIME * maxf(absf(to - from) / DECK, 0.3)), 0.0, 1.0)
	py = to if k >= 1.0 else lerpf(from, to, smoothstep(0.0, 1.0, k))
	node.set_meta("lift_t", tt)
	node.set_meta("lift_y", py)
	return py


## Its platform's mesh (its top at 0, the shaft's footprint `w` across x by `d` along z): a steel deck, hazard edges,
## a lit rim, a rail round its three closed sides (`side`: its open one, -1 the low x).
static func lift_platform(w: float, d: float, side: float) -> ArrayMesh:
	return SEC.cached("sil_lift_platform|%s" % [[w, d, side]], func() -> Mesh: return lift_platform_made(w, d, side)) as ArrayMesh


static func lift_platform_made(w: float, d: float, side: float) -> ArrayMesh:
	var m := SEC.mesher("lift")
	m.boxat(Vector3(w - 0.06, 0.16, d - 0.06), Vector3(0, -0.08, 0), EmpireKit.STEEL)
	m.boxat(Vector3(w - 0.3, 0.012, d - 0.3), Vector3(0, 0.006, 0), EmpireKit.IRON)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(w - 0.1, 0.015, 0.12), Vector3(0, 0.008, sz * (d * 0.5 - 0.1)), EmpireKit.HAZARD)
	m.boxat(Vector3(0.12, 0.015, d - 0.1), Vector3(side * (w * 0.5 - 0.1), 0.008, 0), EmpireKit.HAZARD)
	m.boxat(Vector3(w - 0.06, 0.04, 0.04), Vector3(0, -0.14, d * 0.5 - 0.04), EmpireKit.LAMP)
	m.boxat(Vector3(w - 0.06, 0.04, 0.04), Vector3(0, -0.14, -d * 0.5 + 0.04), EmpireKit.LAMP)
	var back := -side * (w * 0.5 - 0.06)
	for p: Array in [[Vector3(back, 0, -d * 0.5 + 0.06), Vector3(back, 0, d * 0.5 - 0.06)],
			[Vector3(back, 0, -d * 0.5 + 0.06), Vector3(side * (w * 0.5 - 0.1), 0, -d * 0.5 + 0.06)],
			[Vector3(back, 0, d * 0.5 - 0.06), Vector3(side * (w * 0.5 - 0.1), 0, d * 0.5 - 0.06)]]:
		var a: Vector3 = p[0]
		var b: Vector3 = p[1]
		for y in [0.55, 1.05]:
			m.cyl(a + Vector3(0, y, 0), b + Vector3(0, y, 0), 0.03, 0.03, EmpireKit.STEEL, 6)
		m.cyl(a, a + Vector3(0, 1.05, 0), 0.035, 0.035, EmpireKit.STEEL, 6)
		m.cyl(b, b + Vector3(0, 1.05, 0), 0.035, 0.035, EmpireKit.STEEL, 6)
	m.panel(Vector3(back + side * 0.04, 1.0, 0), Vector3(0, 0, 0.12), Vector3(0, -0.1, 0), EmpireKit.SCREEN, Vector3(side, 0, 0), EmpireKit.scr(EmpireKit.SCR.RADAR))
	return m.commit()


## A gate across its open side on a deck (`d` along z, `h` high; its middle at 0, its foot at 0): steel bars in a frame,
## a hazard band, lit at its top - it sinks into its slot in the deck while the platform's there.
static func lift_gate(d: float, h: float) -> ArrayMesh:
	return SEC.cached("sil_lift_gate|%s" % [[d, h]], func() -> Mesh: return lift_gate_made(d, h)) as ArrayMesh


static func lift_gate_made(d: float, h: float) -> ArrayMesh:
	var m := SEC.mesher("gate")
	m.boxat(Vector3(0.05, 0.08, d), Vector3(0, h - 0.04, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.05, 0.08, d), Vector3(0, 0.08, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.06, 0.12, d), Vector3(0, h * 0.5, 0), EmpireKit.HAZARD)
	for k in int(d / 0.16) + 1:
		var z := -d * 0.5 + 0.04 + k * (d - 0.08) / int(d / 0.16)
		m.cyl(Vector3(0, 0.1, z), Vector3(0, h - 0.06, z), 0.015, 0.015, EmpireKit.STEEL, 5)
	m.boxat(Vector3(0.07, 0.03, d - 0.1), Vector3(0, h + 0.015, 0), EmpireKit.LAMP)
	return m.commit()


## (A mesh, the rooms') The lift's shaft `lf` (the walker's form) from the lower deck's floor up to `top`: its cage -
## posts at its corners, mesh walls on its closed sides, a header over its opening on each deck (a light), its call
## panel beside each opening (a screen, a lamp), the gate's track; the deck's floor and ceiling are cut round it (slab).
static func lift_shaft(m: EmpireKit.Mesher, lf: Array, top: float) -> void:
	var x0: float = lf[0]
	var x1: float = lf[1]
	var z0: float = lf[2]
	var z1: float = lf[3]
	var lo: float = lf[4]
	var side: float = lf[6]
	var ox := x0 if side < 0.0 else x1   # (its open face)
	var bx := x1 if side < 0.0 else x0   # (its back)
	for c: Vector2 in [Vector2(x0, z0), Vector2(x1, z0), Vector2(x0, z1), Vector2(x1, z1)]:
		m.boxat(Vector3(0.12, top - lo, 0.12), Vector3(c.x, (lo + top) * 0.5, c.y), EmpireKit.STEEL)
	# (its closed sides: a frame of bars over a dark mesh - the platform seen through it)
	for wall: Array in [[Vector2(bx, z0), Vector2(bx, z1)], [Vector2(x0, z0), Vector2(x1, z0)], [Vector2(x0, z1), Vector2(x1, z1)]]:
		var a: Vector2 = wall[0]
		var b: Vector2 = wall[1]
		var mid := (a + b) * 0.5
		var len := a.distance_to(b)
		var along_z := absf(b.y - a.y) > absf(b.x - a.x)
		var sz := Vector3(0.03, top - lo, len) if along_z else Vector3(len, top - lo, 0.03)
		m.boxat(sz, Vector3(mid.x, (lo + top) * 0.5, mid.y), EmpireKit.IRON)
		var bars: Array = []
		for ly: float in lift_levels(lf):
			bars.append(ly + 1.2)
			if ly > lo + 0.1:
				bars.append(ly - 0.15)
		for y: float in bars:
			var bar := Vector3(0.06, 0.06, len) if along_z else Vector3(len, 0.06, 0.06)
			m.boxat(bar, Vector3(mid.x, y, mid.y), EmpireKit.STEEL)
	# (each deck's opening: a header over it with its lamp, a hazard sill, the call panel beside it, the gate's rail)
	for y: float in lift_levels(lf):
		var head := minf(y + 2.3, top - 0.05)
		m.boxat(Vector3(0.16, 0.14, z1 - z0 + 0.12), Vector3(ox, head + 0.07, (z0 + z1) * 0.5), EmpireKit.STEEL)
		m.boxat(Vector3(0.04, 0.04, z1 - z0 - 0.2), Vector3(ox + side * 0.09, head + 0.04, (z0 + z1) * 0.5), EmpireKit.LAMP)
		m.boxat(Vector3(0.2, 0.02, z1 - z0), Vector3(ox + side * 0.12, y + 0.011, (z0 + z1) * 0.5), EmpireKit.HAZARD)
		var pz := z0 - 0.18
		m.boxat(Vector3(0.06, 0.4, 0.26), Vector3(ox + side * 0.04, y + 1.3, pz), EmpireKit.IRON)
		m.panel(Vector3(ox + side * 0.085, y + 1.34, pz), Vector3(0, 0, 0.09), Vector3(0, -0.12, 0), EmpireKit.SCREEN, Vector3(side, 0, 0), EmpireKit.scr(EmpireKit.SCR.RADAR))
		m.tone = EmpireKit.LAMP_GREEN
		m.boxat(Vector3(0.03, 0.05, 0.05), Vector3(ox + side * 0.075, y + 1.16, pz), EmpireKit.LAMP)
		m.tone = 0.0
		m.boxat(Vector3(0.1, 0.06, z1 - z0), Vector3(ox, y + 0.03, (z0 + z1) * 0.5), EmpireKit.IRON)   # (the gate's slot)


## (Split) What's drawn from here on is the piece `name` (the layout's "marks": [[name, the triangle it starts at]...]) -
## the game's builds have none: nothing.
static func _mark(m: EmpireKit.Mesher, lay: Dictionary, name: String) -> void:
	if lay.has("marks"):
		(lay["marks"] as Array).append([name, m.n])


## (Split) The rooms' arrays `a` cut where `marks` say: {name: arrays} (a name marked more than once: its stretches joined).
static func _pieces(a: Array, marks: Array) -> Dictionary:
	var by := {}
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	for i in marks.size():
		var t0 := int(marks[i][1]) * 3
		var t1 := int(marks[i + 1][1]) * 3 if i + 1 < marks.size() else vs.size()
		if t1 <= t0:
			continue
		var g := []
		g.resize(Mesh.ARRAY_MAX)
		for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			if a[ch] != null and a[ch].size() == vs.size():
				g[ch] = a[ch].slice(t0, t1)
		var k := str(marks[i][0])
		if not by.has(k):
			by[k] = []
		(by[k] as Array).append(g)
	var out := {}
	for k in by:
		out[k] = ShipKit.joined(by[k])
	return out


# --- The layout: the rooms in the hull as it's shaped ------------------------------------------------

## The rooms as the ship's properties and their own lay them out (`v` the values - {} the game's): {floor (the lower
## deck's), up (the upper's), rooms [[name, half width, z from, z to, ceiling, deck]...], lock [z, half width, height],
## ramp [half width, hinge z, length], stair [x from, x to, z top, z foot], lift [x from, x to, z from, z to, side], walls_up / walls_lo (where each deck's
## rooms' walls are now), from_up / from_lo (where ROOMS has them), stretch [the nose's, the tail's], same (true: as
## the constants have them), v (every value)}.
static func layout(v := {}) -> Dictionary:
	var vals := {}
	for c: Array in PROPS:
		for r: Array in c[1]:
			vals[r[0]] = r[1]
	vals.merge(v, true)
	var f: Dictionary = MinoanShip.fit(v)
	var door: Array = f["door"]
	var fl: float = door[1]   # (the lower deck: level with the doorway's sill)
	var up := fl + DECK
	var k: Array = f["z"]
	var zf := func(z: float) -> float: return z * (float(k[0]) if z < 0.0 else float(k[1]))
	var wu: Array = [zf.call(ROOMS[0][2]), zf.call(ROOMS[1][2]) + float(vals["bridge_length"]), zf.call(ROOMS[2][2]) + float(vals["quarters_length"]), zf.call(ROOMS[2][3])]
	wu[1] = maxf(float(wu[1]), float(wu[0]) + 4.0)
	wu[2] = maxf(float(wu[2]), float(wu[1]) + 4.0)
	wu[3] = maxf(float(wu[3]), float(wu[2]) + 7.0)
	var wl: Array = [zf.call(ROOMS[3][2]), zf.call(ROOMS[4][2]), zf.call(ROOMS[5][2]) - float(vals["airlock_length"]), f["tail"]]
	wl[1] = maxf(float(wl[1]), float(wl[0]) + 6.0)
	wl[2] = minf(maxf(float(wl[2]), float(wl[1]) + 4.0), float(wl[3]) - 2.4)
	var lift := [vals["bridge_ceiling"], vals["quarters_ceiling"], vals["lounge_ceiling"]]
	var rooms: Array = []
	for i in 3:   # (the upper deck: grown with the hull round it)
		var r: Array = ROOMS[i]
		var g := MinoanShip.grown(f, (float(wu[i]) + float(wu[i + 1])) * 0.5)
		rooms.append([r[0], float(r[1]) + g.x, wu[i], wu[i + 1], maxf(float(r[4]) + (fl - FLOOR) + g.y + float(lift[i]), up + 2.1), 1])
	for i in 2:   # (the lower: under the upper's floor)
		var r: Array = ROOMS[3 + i]
		var g := MinoanShip.grown(f, (float(wl[i]) + float(wl[i + 1])) * 0.5)
		rooms.append([r[0], float(r[1]) + g.x, wl[i], wl[i + 1], up - SLAB, 0])
	rooms.append([ROOMS[5][0], door[0], wl[2], wl[3], door[2], 0])   # (the boarding bay: the doorway's width and height)
	var from_up: Array = [ROOMS[0][2], ROOMS[1][2], ROOMS[2][2], ROOMS[2][3]]
	var from_lo: Array = [ROOMS[3][2], ROOMS[4][2], ROOMS[5][2], ROOMS[5][3]]
	var same: bool = rooms == ROOMS and fl == FLOOR and wu == from_up and wl == from_lo and float(vals["stair_width"]) == STAIR[1] - STAIR[0]
	var lock := [wl[2], minf(float(vals["inner_door_width"]), float(door[0]) - 0.6), minf(float(vals["inner_door_height"]), float(door[2]) - fl - 0.1)]
	var stair: Array = STAIR.duplicate()
	if not same:   # (against the lounge's port wall, its top a metre into the lounge, its foot in the hold)
		var x0: float = -float(rooms[2][1]) + 0.1
		var foot := minf(float(wu[2]) + 1.0 + (STAIR[3] - STAIR[2]), float(wl[1]) - 0.6)
		stair = [x0, x0 + float(vals["stair_width"]), foot - (STAIR[3] - STAIR[2]), foot]
	var shaft: Array = LIFT.duplicate()
	same = same and float(vals["lift_width"]) == LIFT[1] - LIFT[0]
	if not same:   # (against the lounge's starboard wall, a little into it)
		var x1: float = float(rooms[2][1]) - 0.1
		shaft = [x1 - float(vals["lift_width"]), x1, float(wu[2]) + 0.6, float(wu[2]) + 0.6 + (LIFT[3] - LIFT[2]), -1.0]
	var gz := MinoanShip.glass_end(vals) * float(k[0])   # (where the hull's glass ends over the bridge)
	return {"floor": fl, "up": up, "rooms": rooms, "lock": lock, "ramp": RAMP.duplicate() if same else [float(door[0]) - 0.4, wl[3], RAMP[2]],
		"stair": stair, "lift": shaft, "walls_up": wu, "walls_lo": wl, "from_up": from_up, "from_lo": from_lo, "stretch": k, "same": same, "v": vals,
		"glass_z": gz, "hull": f["secs"], "wrap": MinoanShip.glass_wrap(vals)}


## Point `p` of the rooms as the constants have them where it is in `lay`: along the ship as its deck's walls moved
## (its deck by its height: the upper's at or over the upper's slab), out to the side as its room widened, up as the
## decks rose (`up`: as its room's ceiling did - hung from it).
static func place(lay: Dictionary, p: Vector3, up := false) -> Vector3:
	if bool(lay["same"]):
		return p
	var upper := p.y >= (LOW + UP) * 0.5
	var a: Array = lay["from_up"] if upper else lay["from_lo"]
	var b: Array = lay["walls_up"] if upper else lay["walls_lo"]
	var base := 0 if upper else 3
	var i := 0
	while i < 2 and p.z >= float(a[i + 1]):
		i += 1
	var z := p.z
	if p.z < float(a[0]):
		z = float(b[0]) + (p.z - float(a[0])) * float(lay["stretch"][0])
	elif p.z > float(a[3]):
		z = float(b[3]) + (p.z - float(a[3])) * float(lay["stretch"][1])
	else:
		z = lerpf(float(b[i]), float(b[i + 1]), (p.z - float(a[i])) / (float(a[i + 1]) - float(a[i])))
	var r0: Array = ROOMS[base + i]
	var r1: Array = lay["rooms"][base + i]
	var x := p.x + signf(p.x) * (float(r1[1]) - float(r0[1])) * clampf(absf(p.x) / float(r0[1]), 0.0, 1.0)
	var y := p.y + ((float(r1[4]) - float(r0[4])) if up else (float(lay["floor"]) - FLOOR))
	return Vector3(x, y, z)


## How much wider (each side) room `i` is than ROOMS has it.
static func _wider(lay: Dictionary, i: int) -> float:
	return 0.0 if bool(lay["same"]) else float(lay["rooms"][i][1]) - float(ROOMS[i][1])


## How much longer room `i` is than ROOMS has it (x its own).
static func _longer(lay: Dictionary, i: int) -> float:
	if bool(lay["same"]):
		return 1.0
	return (float(lay["rooms"][i][3]) - float(lay["rooms"][i][2])) / (float(ROOMS[i][3]) - float(ROOMS[i][2]))


## The deck's floor of room `r` ([.. deck]) in `lay`.
static func _floor_of(lay: Dictionary, r: Array) -> float:
	return float(lay["up"]) if int(r[5]) == 1 else float(lay["floor"])


# --- The rooms' mesh ---------------------------------------------------------------

## The rooms' mesh arrays (`lay`: layout's - none: the game's).
static func dress(lay := {}, ec := {}) -> Array:
	if lay.is_empty():
		lay = layout()
	var m := SEC.mesher("body", false, false if lay.has("marks") else null)   # (split: the old Mesher - its pieces cut by triangle)
	_shell(m, lay)
	SEC.part(m, "rooms#bridge")
	_bridge(m, lay)
	SEC.part(m, "rooms#quarters")
	_quarters(m, lay)
	SEC.part(m, "rooms#lounge")
	_lounge(m, lay)
	SEC.part(m, "rooms#hold")
	_hold(m, lay)
	SEC.part(m, "rooms#engine")
	_engine(m, lay)
	SEC.part(m, "rooms#lock")
	_lock(m, lay)
	var a := m.arrays()
	if SEC.is_rec(m):
		ec["ecm"] = SEC.model("Your ship's insides", [[m, {"names": {"body": "Shell", "rooms#bridge": "Bridge", "rooms#quarters": "Quarters",
			"rooms#lounge": "Lounge", "rooms#hold": "Hold", "rooms#engine": "Engine room", "rooms#lock": "Boarding bay"}}]])
	return a


## Floors, ceilings, walls (open where the rooms on a deck join; the bridge's front open above its consoles - the
## windows in the nose - and under the hull's glass no ceiling, the walls a sill), ribs, lamps, trims; the well through
## the lounge's floor (the hold's ceiling) for the stair, the stair, the railing round its well.
static func _shell(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var rooms: Array = lay["rooms"]
	var rs := float(v["rib_size"])
	var wb := float(v["wall_band"])
	var dl := float(v["deck_lamps"])
	var cl := float(v["ceiling_lamps"])
	var st: Array = lay["stair"]
	var lf: Array = lay["lift"]
	var hole := [float(st[0]), float(st[1]), float(st[2]), float(st[3])]
	var holes := [hole, [float(lf[0]), float(lf[1]), float(lf[2]), float(lf[3])]]
	for deck: Array in [UPPER, LOWER]:
		for j in deck.size():
			var i: int = deck[j]
			var r: Array = rooms[i]
			var fl := _floor_of(lay, r)
			var upper := int(r[5]) == 1
			var hw: float = r[1]
			var z0: float = r[2]
			var z1: float = r[3]
			var ceil: float = r[4]
			var h := ceil - fl
			var mid := (z0 + z1) * 0.5
			var len := z1 - z0
			# (the bridge under the hull's glass, z0 .. gz: open overhead, its walls a sill - the panorama)
			var gz: float = clampf(float(lay.get("glass_z", z0)), z0, z1) if i == 0 else z0
			var roof := (z1 - gz) if gz > z0 + 0.3 else len
			var rmid := z1 - roof * 0.5
			# (its floor - the upper deck's: the top of the slab between the decks, its well cut through; the lower's ceiling
			# the slab's underside, the well too)
			slab(m, hw, z0, z1, fl, SLAB * 0.5 if upper else 0.2, EmpireKit.IRON, holes if upper else [])
			slab(m, hw, z1 - roof, z1, ceil + (0.2 if upper or i == rooms.size() - 1 else SLAB * 0.5), 0.2 if upper or i == rooms.size() - 1 else SLAB * 0.5, EmpireKit.IRON, [] if upper else holes)
			var cut: Array = hatch_cut(lay) if i == LOWER[0] else []   # (the hold's starboard wall: the cargo hatch's doorway through it)
			var cuts := {-1.0: [], 1.0: cut}
			if i == UPPER[2]:   # (the lounge's walls: its windows through both)
				cuts = {-1.0: window_cut(lay), 1.0: window_cut(lay)}
			var walled := {-1.0: [], 1.0: []}   # (the stair's well, the lift's shaft against a wall: nothing along the deck's edge, no rib, there)
			for wh: Array in holes:
				if float(wh[3]) > z0 and float(wh[2]) < z1:
					if float(wh[0]) < -hw + 0.6:
						walled[-1.0].append(wh)
					if float(wh[1]) > hw - 0.6:
						walled[1.0].append(wh)
			for side in [-1.0, 1.0]:
				_cut_box(m, Vector3(0.2, h, roof), Vector3(side * (hw + 0.1), fl + h * 0.5, rmid), EmpireKit.MAIN, cuts[side])
				if roof < len:
					var gl := len - roof
					m.boxat(Vector3(0.2, SILL, gl), Vector3(side * (hw - 0.1), fl + SILL * 0.5, z0 + gl * 0.5), EmpireKit.MAIN)   # (inside the sill: never through the glass)
					m.boxat(Vector3(0.12, 0.05, gl - 0.2), Vector3(side * (hw - 0.02), fl + SILL + 0.02, z0 + gl * 0.5), EmpireKit.STEEL)   # (its cap)
					m.boxat(Vector3(0.05, 0.03, gl - 0.3), Vector3(side * (hw - 0.09), fl + SILL + 0.01, z0 + gl * 0.5), EmpireKit.LAMP)   # (its lit edge)
					_sill(m, lay, side, hw, fl + SILL, z0, z0 + gl, ceil)
				if wb > 0.0:
					_cut_box(m, Vector3(0.05, 0.14 * wb, len), Vector3(side * hw, fl + (1.05 if roof >= len else SILL * 0.5), mid), EmpireKit.ACCENT, cuts[side])     # (a red band)
				if dl > 0.0:
					var strip := Vector3(0.12 * dl, 0.04, len - 0.4)
					var at := Vector3(side * (hw - 0.06 * dl), fl + 0.02, mid)
					if upper and not (walled[side] as Array).is_empty():
						var wh: Array = walled[side][0]
						_gap_z(m, strip, at, EmpireKit.LAMP, float(wh[2]) - 0.1, float(wh[3]) + 0.1)
					else:
						_cut_box(m, strip, at, EmpireKit.LAMP, cuts[side])   # (the deck's edge lit)
			# Ribs across, lamps between them (under the glass: the walls' only, up to the sill).
			var n := maxi(2, int(len / float(v["rib_pitch"])))
			for k in n + 1:
				var z := z0 + 0.2 + (len - 0.4) * k / n
				if z < gz:
					for side in [-1.0, 1.0]:
						m.boxat(Vector3(0.3 * rs, SILL, 0.35 * rs), Vector3(side * (hw - 0.15 * rs), fl + SILL * 0.5, z), EmpireKit.STEEL)
					continue
				for side in [-1.0, 1.0]:
					var skip := false
					for wh: Array in walled[side]:
						skip = skip or (upper and z > float(wh[2]) - 0.3 and z < float(wh[3]) + 0.3)
					if not skip:   # (no rib standing in a well)
						_cut_box(m, Vector3(0.3 * rs, h, 0.35 * rs), Vector3(side * (hw - 0.15 * rs), fl + h * 0.5, z), EmpireKit.STEEL, cuts[side])
				if upper:
					m.boxat(Vector3(hw * 2.0, 0.28 * rs, 0.35 * rs), Vector3(0, ceil - 0.14 * rs, z), EmpireKit.STEEL)
				else:
					_gap_x(m, Vector3(hw * 2.0, 0.28 * rs, 0.35 * rs), Vector3(0, ceil - 0.14 * rs, z), EmpireKit.STEEL, holes)
				if k < n and cl > 0.0 and z + (len - 0.4) / n * 0.5 > gz + 0.5:
					for side in [-1.0, 1.0]:
						m.boxat(Vector3(0.5 * cl, 0.06, len / n - 0.9), Vector3(side * hw * 0.45, ceil - 0.03, z + (len - 0.4) / n * 0.5), EmpireKit.LAMP)
			# Conduits along each wall's head, through the ribs: a pipe, a thinner one in the accent, a cable tray, clamps.
			for side: float in [-1.0, 1.0]:
				if roof < 1.0 or i == rooms.size() - 1 or not (walled[side] as Array).is_empty() or (i == LOWER[0] and side > 0.0):
					continue
				var pa := z1 - roof + 0.05
				var px := side * (hw - 0.3 * rs - 0.1)
				m.cyl(Vector3(px, ceil - 0.1, pa), Vector3(px, ceil - 0.1, z1 - 0.05), 0.055, 0.055, EmpireKit.STEEL, 10, false)
				m.cyl(Vector3(px - side * 0.14, ceil - 0.075, pa), Vector3(px - side * 0.14, ceil - 0.075, z1 - 0.05), 0.03, 0.03, EmpireKit.ACCENT, 8, false)
				m.boxat(Vector3(0.16, 0.05, z1 - 0.1 - pa), Vector3(px - side * 0.3, ceil - 0.045, (pa + z1 - 0.05) * 0.5), EmpireKit.IRON)
				var nc := maxi(1, int(roof / 1.6))
				for c in nc:
					m.boxat(Vector3(0.36, 0.16, 0.06), Vector3(px - side * 0.07, ceil - 0.08, pa + (c + 0.5) * roof / nc), EmpireKit.IRON)
			# End walls, open where the next room on the deck joins (the tail: its door; the bridge's front: the windows;
			# the lounge's aft end and the hold's fore end: closed).
			for e in [[z0, j - 1], [z1, j + 1]]:
				if e[1] >= deck.size():
					if i != rooms.size() - 1:
						m.boxat(Vector3(hw * 2.0 + 0.4, h, 0.2), Vector3(0, fl + h * 0.5, e[0] + 0.1), EmpireKit.MAIN)
					continue
				if e[1] < 0:
					if not upper:
						m.boxat(Vector3(hw * 2.0 + 0.4, h, 0.2), Vector3(0, fl + h * 0.5, e[0] - 0.1), EmpireKit.MAIN)
						continue
					if gz > z0 + 0.3:
						# (under the hull's glass: a low instrument wall - the dash over the nose beyond it, nothing over
						# them: the view - small displays sunk into its top, tilted to the seats, each in its bezel)
						m.boxat(Vector3(hw * 2.0, SILL, 0.2), Vector3(0, fl + SILL * 0.5, e[0]), EmpireKit.IRON)
						m.boxat(Vector3(hw * 2.0, 0.05, 0.5), Vector3(0, fl + SILL + 0.025, e[0] + 0.15), EmpireKit.STEEL)
						m.boxat(Vector3(hw * 2.0 - 0.4, 0.03, 0.03), Vector3(0, fl + SILL - 0.05, e[0] + 0.41), EmpireKit.LAMP)
						var nd := 9
						for kd in nd:
							var sx := (kd - (nd - 1) * 0.5) * (hw * 1.7 / nd)
							var at := Vector3(sx, fl + SILL + 0.055, e[0] + 0.17)
							m.panel(at, Vector3(0.11, 0, 0), Vector3(0, -0.03, 0.08), EmpireKit.SCREEN, Vector3(0, 0.94, 0.35), EmpireKit.scr(EmpireKit.SCR.SYSTEMS))
							for bx in [-1.0, 1.0]:   # (its bezel: the display sunk between)
								m.boxat(Vector3(0.03, 0.08, 0.22), at + Vector3(bx * 0.135, 0.0, 0.0), EmpireKit.IRON)
							m.box(Vector3(0.3, 0.08, 0.03), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.02, -0.11)), EmpireKit.IRON)
						continue
					m.boxat(Vector3(hw * 2.0, 1.0, 0.2), Vector3(0, fl + 0.5, e[0]), EmpireKit.MAIN)
					var wp := float(v["window_posts"])
					for sx in [-wp, wp]:   # (the windows' posts)
						m.boxat(Vector3(0.22, h - 1.0, 0.22), Vector3(sx, fl + 1.0 + (h - 1.0) * 0.5, e[0]), EmpireKit.STEEL)
					continue
				var o: Array = rooms[deck[e[1]]]
				var other_hw := minf(float(o[1]), hw)
				var other_ceil := minf(float(o[4]), ceil)
				if other_hw < hw:
					for side in [-1.0, 1.0]:
						m.boxat(Vector3(hw - other_hw, h, 0.2), Vector3(side * (hw + other_hw) * 0.5, fl + h * 0.5, e[0]), EmpireKit.MAIN)
				if other_ceil < ceil:
					m.boxat(Vector3(other_hw * 2.0, ceil - other_ceil, 0.2), Vector3(0, (ceil + other_ceil) * 0.5, e[0]), EmpireKit.MAIN)
	# The nose under the windows (not walked): over it the dash - dark, across the nose from the bridge's front to its
	# tip along the glass's lower edge (nothing hollow seen through the glass, in or out), a lit line down its middle.
	var up: float = lay["up"]
	var w0 := _wider(lay, 0)
	if not lay.has("hull"):
		m.boxat(Vector3(9.0 + w0 * 2.0, 0.2, 2.6), place(lay, Vector3(0, UP - 0.1, -21.3)), EmpireKit.IRON)
		m.boxat(Vector3(6.0 + w0 * 2.0, 0.2, 2.6), place(lay, Vector3(0, UP - 0.1, -23.9)), EmpireKit.IRON)
	else:
		_mark(m, lay, "dash")
		var hh := ShipKit.Hull.new()
		hh.st = ShipKit.stations(lay["hull"], MinoanShip.S, 0.07, [])
		var za := float(rooms[0][2])
		var zt: float = float(hh.st[0]["z"]) + 0.3
		var n := maxi(4, int((za - zt) / 0.5))
		var wrap := float(lay.get("wrap", 0.25))
		var dy := func(z: float) -> float: return minf(hh.pt(z, wrap).y - 0.04, up + SILL - 0.05)
		for k in n:
			var z0: float = lerpf(za, zt, float(k) / n)
			var z1: float = lerpf(za, zt, float(k + 1) / n)
			var y0: float = maxf(dy.call(z0), hh.bot(z0) + 0.1)
			var y1: float = maxf(dy.call(z1), hh.bot(z1) + 0.1)
			var x0 := hh.hw_at(z0, y0) - 0.05
			var x1 := hh.hw_at(z1, y1) - 0.05
			m.quad(Vector3(-x0, y0, z0), Vector3(x0, y0, z0), Vector3(x1, y1, z1), Vector3(-x1, y1, z1), EmpireKit.IRON, Vector3(0, minf(y0, y1) - 1.0, (z0 + z1) * 0.5))
		var zc := (za + zt) * 0.5
		m.boxat(Vector3(0.05, 0.03, za - zt - 0.4), Vector3(0, maxf(dy.call(zc), hh.bot(zc) + 0.1) + 0.02, zc), EmpireKit.LAMP)
	# The stair, the railing round its well.
	_mark(m, lay, "stair")
	var sw := stair_of(lay)
	stairs(m, sw, 14, 1.0)
	_mark(m, lay, "railing")
	var rh := float(v["railing_height"])
	railing(m, Vector2(float(st[1]) + 0.04, float(st[2])), Vector2(float(st[1]) + 0.04, float(st[3]) + 0.04), up, rh)
	railing(m, Vector2(float(st[1]) + 0.04, float(st[3]) + 0.04), Vector2(float(st[0]) - 0.05, float(st[3]) + 0.04), up, rh)
	_mark(m, lay, "lift_shaft")
	lift_shaft(m, lift_of(lay), float(rooms[2][4]))
	_mark(m, lay, "windows")   # (the lounge's windows: its bays out to the hull's glass)
	for side in [-1.0, 1.0]:
		window_nook(m, window_cut(lay), side)
	_mark(m, lay, "shell")
	# The tail's door frame, lamps up its sides.
	var fl0: float = lay["floor"]
	var aft: Array = rooms[rooms.size() - 1]
	var dz: float = aft[3]
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.1, float(aft[4]) - fl0 - 0.3, 0.12), Vector3(sx * (float(aft[1]) - 0.1), (float(aft[4]) + fl0) * 0.5, dz - 0.2), EmpireKit.LAMP)
	m.boxat(Vector3(float(aft[1]) * 2.0, 0.04, 0.6), Vector3(0, fl0 + 0.01, dz - 0.4), EmpireKit.HAZARD)


## The glazed bridge's sill, one side (`side` -1 / 1): from its wall's top (x `hw`, height `y`) out and down to the
## hull's glass's lower edge, z0 .. z1 (nothing hollow seen through the glass, in or out); at z1, where the glass
## ends, a bulkhead from the sill up the hull to its top, round the room's opening (its ceiling `ceil`).
static func _sill(m: EmpireKit.Mesher, lay: Dictionary, side: float, hw: float, y: float, z0: float, z1: float, ceil: float) -> void:
	if not lay.has("hull"):
		return
	var hh := ShipKit.Hull.new()
	hh.st = ShipKit.stations(lay["hull"], MinoanShip.S, 0.07, [])
	var wrap := float(lay.get("wrap", 0.25))
	var t := wrap if side > 0.0 else 1.0 - wrap
	var edge := func(z: float) -> Vector3:
		var p := hh.pt(z, t)
		return Vector3(p.x - side * 0.05, minf(p.y - 0.03, y), z)
	var n := maxi(2, int((z1 - z0) / 0.6))
	for k in n:
		var za := lerpf(z0, z1, float(k) / n)
		var zb := lerpf(z0, z1, float(k + 1) / n)
		var ea: Vector3 = edge.call(za)
		var eb: Vector3 = edge.call(zb)
		m.quad(Vector3(side * hw, y, za), ea, eb, Vector3(side * hw, y, zb), EmpireKit.STEEL, Vector3(side * (hw + 0.5), y - 1.0, (za + zb) * 0.5))
	# (the bulkhead where the glass ends: the sill's end, the hull's section up to its top, down to the ceiling)
	var c := Vector3(side * hw, ceil, z1)
	var ring: Array = [Vector3(side * hw, y, z1), edge.call(z1)]
	for i in 13:
		var tt := lerpf(t, 0.0 if side > 0.0 else 1.0, float(i + 1) / 13.0)
		var p := hh.pt(z1, tt)
		ring.append(Vector3(p.x * 0.98, p.y - 0.03, z1))
	ring.append(Vector3(0, ceil, z1))
	for i in ring.size() - 1:
		m.tri(c, ring[i], ring[i + 1], EmpireKit.IRON, c + Vector3(0, 0, 1.0))


## A Minoan seat: a steel base on a pedestal, cream leather, red bolsters, its armrests' screens; facing -z.
static func _chair(m: EmpireKit.Mesher, at: Vector3, k: float, crest := false) -> void:
	var s := func(size: Vector3, p: Vector3, zone: int, tilt := 0.0, r := 0.05) -> void:
		soft(m, size * k, Transform3D(Basis(Vector3.RIGHT, tilt), at + p * k), zone, r * k)
	# (its foot: a flange, a ram, a collar)
	m.cyl(at, at + Vector3(0, 0.05 * k, 0), 0.46 * k, 0.43 * k, EmpireKit.IRON, 16)
	m.cyl(at + Vector3(0, 0.05 * k, 0), at + Vector3(0, 0.16 * k, 0), 0.34 * k, 0.17 * k, EmpireKit.STEEL, 16)
	m.cyl(at + Vector3(0, 0.16 * k, 0), at + Vector3(0, 0.4 * k, 0), 0.13 * k, 0.13 * k, EmpireKit.STEEL, 12)
	s.call(Vector3(0.96, 0.2, 0.92), Vector3(0, 0.49, 0), EmpireKit.STEEL, 0.0, 0.07)       # (the pan)
	s.call(Vector3(0.6, 0.16, 0.46), Vector3(0, 0.67, 0.14), EmpireKit.LEATHER)              # (the seat: two pads, the front one's lip rolled down)
	s.call(Vector3(0.6, 0.17, 0.4), Vector3(0, 0.68, -0.28), EmpireKit.LEATHER, -0.08, 0.07)
	for sx: float in [-1.0, 1.0]:
		s.call(Vector3(0.12, 0.24, 0.84), Vector3(sx * 0.35, 0.72, -0.02), EmpireKit.CLOTH, 0.0, 0.045)
		s.call(Vector3(0.2, 0.42, 0.8), Vector3(sx * 0.56, 0.76, 0.0), EmpireKit.STEEL, 0.0, 0.06)
		s.call(Vector3(0.24, 0.09, 0.9), Vector3(sx * 0.56, 1.02, -0.05), EmpireKit.LEATHER, 0.0, 0.035)
		m.boxat(Vector3(0.012, 0.03, 0.6) * k, at + Vector3(sx * 0.665, 0.84, 0.0) * k, EmpireKit.LAMP)   # (a lit line down each arm)
		m.panel(at + Vector3(sx * 0.56, 1.075, -0.3) * k, Vector3(0.065 * k, 0, 0), Vector3(0, -0.015, 0.085) * k, EmpireKit.SCREEN, Vector3(0, 1, 0.18), EmpireKit.scr(EmpireKit.SCR.RADAR))   # (small, tilted to the seat)
		s.call(Vector3(0.16, 0.94, 0.24), Vector3(sx * 0.39, 1.28, 0.42), EmpireKit.CLOTH, 0.12, 0.06)    # (the back's bolsters)
	for q in 3:   # (the back: three pads)
		var y := 0.97 + q * 0.3
		s.call(Vector3(0.62, 0.285, 0.2), Vector3(0, y, 0.4 + (y - 1.3) * 0.12), EmpireKit.LEATHER, 0.12, 0.05)
	s.call(Vector3(0.94, 1.14, 0.14), Vector3(0, 1.3, 0.59), EmpireKit.STEEL, 0.12, 0.06)               # (its shell, a spine down it)
	s.call(Vector3(0.18, 0.96, 0.08), Vector3(0, 1.28, 0.68), EmpireKit.IRON, 0.12, 0.03)
	for sx: float in [-1.0, 1.0]:
		s.call(Vector3(0.05, 0.2, 0.05), Vector3(sx * 0.17, 1.83, 0.56), EmpireKit.STEEL, 0.12, 0.012)
	s.call(Vector3(0.62, 0.28, 0.2), Vector3(0, 1.97, 0.53), EmpireKit.CLOTH, 0.12, 0.07)
	if crest:
		m.disc(at + Vector3(0, 1.97, 0.415) * k, Vector3(0, 0.12, -1).normalized(), Vector3.UP, 0.11 * k, EmpireKit.ROUNDEL, 16)


## A soft box (a cushion, a moulded shell): `size` full, placed by `xf`, its edges and corners cut back by `r` - an
## eight-sided outline, narrower at its two faces. All quads.
static func soft(m: EmpireKit.Mesher, size: Vector3, xf: Transform3D, zone: int, r: float) -> void:
	# (its two broad faces across its thinnest side)
	var ax := size.min_axis_index()
	var u := (ax + 1) % 3
	var w := (ax + 2) % 3
	var h := size * 0.5
	r = minf(r, minf(h[u], h[w]) * 0.7)
	var rt := minf(r, h[ax] * 0.8)
	var rings: Array = []
	for l: Array in [[-1.0, 1.0], [-1.0, 0.0], [1.0, 0.0], [1.0, 1.0]]:
		var inset := r * 0.7 * float(l[1])
		var d := float(l[0]) * (h[ax] - rt * float(1.0 - l[1]))
		var a := h[u] - inset
		var b := h[w] - inset
		var ring: Array = []
		for q: Array in [[a - r, -b], [a, -b + r], [a, b - r], [a - r, b], [-a + r, b], [-a, b - r], [-a, -b + r], [-a + r, -b]]:
			var v := Vector3.ZERO
			v[ax] = d
			v[u] = q[0]
			v[w] = q[1]
			ring.append(xf * v)
		rings.append(ring)
	for i in 3:
		for k in 8:
			var n := (k + 1) % 8
			m.quad(rings[i][k], rings[i][n], rings[i + 1][n], rings[i + 1][k], zone, xf.origin)
	for e: Array in [rings[0], rings[3]]:
		for q: Array in [[0, 1, 2, 3], [0, 3, 4, 7], [7, 4, 5, 6]]:
			m.quad(e[q[0]], e[q[1]], e[q[2]], e[q[3]], zone, xf.origin)


## A potted plant (a few broad leaves).
static func _plant(m: EmpireKit.Mesher, at: Vector3, s := 1.0) -> void:
	if s <= 0.0:
		return
	m.cyl(at, at + Vector3(0, 0.55 * s, 0), 0.26 * s, 0.34 * s, EmpireKit.MAIN, 10)
	for i in 9:
		var a := TAU * i / 9.0 + 0.3
		var lean := 0.5 + 0.35 * float(i % 3) / 2.0
		var b := Basis(Vector3.UP, a) * Basis(Vector3.RIGHT, lean)
		m.box(Vector3(0.28, 0.9, 0.05) * s, Transform3D(b, at + Vector3(0, 0.55 * s, 0) + b * Vector3(0, 0.45 * s, 0)), EmpireKit.LEAVES)


## A console against a wall (`side`: which wall), its screen tilted to you.
static func _console(m: EmpireKit.Mesher, at: Vector3, side: float, what := EmpireKit.SCR.SYSTEMS) -> void:
	m.boxat(Vector3(0.7, 1.05, 1.5), at + Vector3(side * 0.1, 0.525, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.72, 0.06, 1.52), at + Vector3(side * 0.1, 1.06, 0), EmpireKit.IRON)
	m.boxat(Vector3(0.06, 0.06, 1.3), at + Vector3(side * -0.26, 0.2, 0), EmpireKit.LAMP)
	var n := Vector3(-side, 0.22, 0).normalized()   # (its display and the casing behind lean back together)
	var u := Vector3(side * 0.22, 1.0, 0).normalized()
	var scr := at + Vector3(side * -0.02, 1.52, 0)
	m.box(Vector3(0.1, 0.92, 1.4), Transform3D(Basis(n, u, n.cross(u)), scr - n * 0.055), EmpireKit.IRON)
	m.panel(scr + n * 0.004, Vector3(0, 0, 0.65), u * -0.42, EmpireKit.SCREEN, n, EmpireKit.scr(what))


static func _banner(m: EmpireKit.Mesher, at: Vector3, facing: Vector3, w := 0.75, h := 1.3) -> void:
	if w <= 0.0:
		return
	var right := facing.cross(Vector3.UP).normalized() * w
	m.panel(at, right, Vector3(0, -h, 0), EmpireKit.BANNER, facing)
	m.cyl(at + Vector3(0, h + 0.06, 0) - right * 1.15, at + Vector3(0, h + 0.06, 0) + right * 1.15, 0.035, 0.035, EmpireKit.STEEL, 6)


static func _bridge(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var bs := float(v["banner_size"])
	var ps := float(v["plants"])
	# The pilot's dais forward under the glass, its lit rim, the throne.
	var seat := place(lay, SEAT)
	var ds := float(v["dais_size"])
	_mark(m, lay, "dais")
	var st := DAIS * 0.47   # (two steps up: a wide one, the throne's drum on it)
	m.cyl(seat, seat + Vector3(0, st - 0.06, 0), 1.55 * ds, 1.6 * ds, EmpireKit.STEEL, 40)
	m.cyl(seat + Vector3(0, st - 0.06, 0), seat + Vector3(0, st - 0.02, 0), 1.58 * ds, 1.58 * ds, EmpireKit.LAMP, 40, false)
	m.cyl(seat + Vector3(0, st - 0.02, 0), seat + Vector3(0, DAIS - 0.1, 0), 1.08 * ds, 1.12 * ds, EmpireKit.STEEL, 36)
	m.cyl(seat + Vector3(0, DAIS - 0.1, 0), seat + Vector3(0, DAIS - 0.07, 0), 1.1 * ds, 1.1 * ds, EmpireKit.LAMP, 36, false)
	m.cyl(seat + Vector3(0, DAIS - 0.07, 0), seat + Vector3(0, DAIS, 0), 0.95 * ds, 1.0 * ds, EmpireKit.IRON, 32)
	for k in 4:   # (lamps round its foot)
		var a := TAU * (k + 0.5) / 4.0
		m.boxat(Vector3(0.4, 0.12, 0.16), seat + Vector3(cos(a) * 1.66 * ds, 0.06, sin(a) * 1.66 * ds), EmpireKit.LAMP, -a)
	_mark(m, lay, "throne")
	_chair(m, seat + Vector3(0, DAIS, 0), float(v["throne_size"]), true)
	# The helm under the windows: a low console across the bridge's front before its instrument wall (under the
	# pilot's sightline - the view over them), its screens lying back towards the seats, glowing; the crew's seats at it.
	var w0 := _wider(lay, 0)
	_mark(m, lay, "bridge_console")
	m.boxat(Vector3(9.8 + w0 * 2.0, 0.8, 0.9), place(lay, Vector3(0, UP + 0.4, -19.35)), EmpireKit.STEEL)
	m.box(Vector3(9.8 + w0 * 2.0, 0.06, 1.0), Transform3D(Basis(Vector3.RIGHT, 0.22), place(lay, Vector3(0, UP + 0.84, -19.3))), EmpireKit.IRON)
	m.boxat(Vector3(9.6 + w0 * 2.0, 0.05, 0.05), place(lay, Vector3(0, UP + 0.2, -18.88)), EmpireKit.LAMP)
	m.boxat(Vector3(9.6 + w0 * 2.0, 0.03, 0.04), place(lay, Vector3(0, UP + 0.79, -18.8)), EmpireKit.LAMP)   # (its lit lip)
	var xs: Array = [-3.6, -1.2, 1.2, 3.6]
	var nsc := int(v["console_screens"])
	if nsc != 4:
		xs = []
		for i in nsc:
			xs.append(lerpf(-3.6, 3.6, (i + 0.5) / nsc) if nsc == 1 else lerpf(-3.6, 3.6, float(i) / (nsc - 1)))
	for x: float in xs:
		var what: int = [EmpireKit.SCR.SYSTEMS, EmpireKit.SCR.STAR_MAP, EmpireKit.SCR.FLOWS][xs.find(x) % 3]
		m.panel(place(lay, Vector3(x, UP + 0.89, -19.3)), Vector3(minf(0.42, 1.7 / nsc), 0, 0), Vector3(0, -0.05, 0.24), EmpireKit.SCREEN, Vector3(0, 0.95, 0.3), EmpireKit.scr(what))
	var seats: Array = [-2.6, 2.6]
	var cs := int(v["crew_seats"])
	if cs != 2:
		seats = []
		for i in cs:
			seats.append((i - (cs - 1) * 0.5) * 2.4)
	for i in seats.size():
		_mark(m, lay, "crew_seat%d" % i)
		_chair(m, place(lay, Vector3(float(seats[i]), UP, -17.6)), 0.85)
	# The banners, the plants, the hologram's pedestal.
	for sx in [-1.0, 1.0]:
		var sd := "R" if sx > 0.0 else "L"
		_mark(m, lay, "bridge_banner_" + sd)
		_banner(m, place(lay, Vector3(sx * 5.15, UP + 2.15, -14.2)), Vector3(-sx, 0, 0), 0.75 * bs, 1.3 * bs)
		_mark(m, lay, "bridge_plant_" + sd)
		_plant(m, place(lay, Vector3(sx * 4.5, UP, -9.8)), ps)
	_mark(m, lay, "star_map")
	var holo := place(lay, HOLO)
	var hs := float(v["holo_size"])
	m.cyl(holo, holo + Vector3(0, 0.9 * hs, 0), 0.7 * hs, 0.5 * hs, EmpireKit.STEEL, 20)
	m.cyl(holo + Vector3(0, 0.9 * hs, 0), holo + Vector3(0, 0.98 * hs, 0), 0.62 * hs, 0.62 * hs, EmpireKit.LAMP, 20)
	m.tone = EmpireKit.scr(EmpireKit.SCR.RADAR)
	m.disc(holo + Vector3(0, 0.985 * hs, 0), Vector3.UP, Vector3.FORWARD, 0.55 * hs, EmpireKit.SCREEN, 24)
	m.tone = EmpireKit.LAMP_OWN
	# The other terminals.
	for t in TERMINALS:
		if t[0] == "Star Map" or float(t[2].y) < DECK * 0.5 or float(t[2].z) > -9.0:
			continue
		_mark(m, lay, str(t[0]).to_snake_case())
		_console(m, place(lay, t[2] + Vector3(0, FLOOR, 0)), signf(t[2].x), DISPLAYS.get(t[0], EmpireKit.SCR.SYSTEMS))
	# The floor's medallion; the runner into the quarters.
	if float(v["medallion"]) > 0.0:
		_mark(m, lay, "medallion")
		m.disc(place(lay, Vector3(0, UP + 0.012, -10.4)), Vector3.UP, Vector3.FORWARD, float(v["medallion"]), EmpireKit.ROUNDEL, 32)
	var rug := float(v["rug_size"])
	if rug > 0.0:
		_mark(m, lay, "runner")
		m.panel(place(lay, Vector3(0, UP + 0.01, -5.0)), Vector3(0.7 * rug, 0, 0), Vector3(0, 0, 4.2 * _longer(lay, 1)), EmpireKit.CLOTH, Vector3.UP, 1.0)


## The quarters (the upper deck between the bridge and the lounge): a corridor down its middle (the runner from the bridge
## along it, kept clear), the cabins off it (CABINS) - their walls, each doorway's steel frame and its lit plate; to port
## the captain's (yours): its office forward (a desk, its chair, the shelves), its galley (the counter, the stove, the
## cupboards over it, a small table and two chairs), the big bed aft between its night stands, a wardrobe; to starboard
## the crew's four: a bunk along the hull, its lamp and shelf, a locker by the door.
static func _quarters(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var ps := float(v["plants"])
	var r: Array = lay["rooms"][1]
	var up: float = lay["up"]
	var top: float = float(r[4]) + 0.02   # (the walls up into the ceiling's slab, down into the floor's: no face on theirs)
	var bot := up - 0.02
	var h := top - bot
	var t := CABIN_WALL
	_mark(m, lay, "cabin_walls")
	var across := {}
	for c: Array in CABINS:
		var port := float(c[1]) < 0.0
		var sx := -1.0 if port else 1.0
		var hx: float = c[3] if port else c[1]
		var ox: float = c[1] if port else c[3]
		var a := place(lay, Vector3(hx, UP, c[2]))
		var b := place(lay, Vector3(hx, UP, c[4]))
		var d0 := place(lay, Vector3(hx, UP, c[5])).z
		var d1 := place(lay, Vector3(hx, UP, c[6])).z
		var ow := place(lay, Vector3(ox, UP, c[2])).x + sx * 0.06   # (into the room's side wall)
		# (the corridor's wall, its doorway; the lintel over it, the doorway's frame, a lit plate beside it)
		_gap_z(m, Vector3(t, h, b.z - a.z), Vector3(a.x, (bot + top) * 0.5, (a.z + b.z) * 0.5), EmpireKit.MAIN, d0, d1)
		var dt := up + CABIN_DOOR_H
		m.boxat(Vector3(t, top - dt, d1 - d0), Vector3(a.x, (dt + top) * 0.5, (d0 + d1) * 0.5), EmpireKit.MAIN)
		for e: float in [d0, d1]:
			m.boxat(Vector3(0.18, CABIN_DOOR_H + 0.02, 0.08), Vector3(a.x, bot + (CABIN_DOOR_H + 0.02) * 0.5, e), EmpireKit.STEEL)
		m.boxat(Vector3(0.18, 0.08, d1 - d0 + 0.12), Vector3(a.x, dt, (d0 + d1) * 0.5), EmpireKit.STEEL)
		m.boxat(Vector3(0.05, 0.16, 0.22), Vector3(a.x - sx * 0.06, up + 1.45, d1 + 0.3), EmpireKit.LAMP)   # (sunk half into the wall)
		# (the walls across: at its ends - once each)
		for z: float in [a.z, b.z]:
			var key := "%d:%.2f" % [int(sx), z]
			if across.has(key):
				continue
			across[key] = true
			m.boxat(Vector3(absf(ow - a.x), h, t), Vector3((ow + a.x) * 0.5, (bot + top) * 0.5, z), EmpireKit.MAIN)
	# (the corridor's ends: steel posts where it opens to the bridge and the lounge)
	for c in [-HALL, HALL]:
		for z in [-9.0, 2.0]:
			m.boxat(Vector3(0.18, h, 0.18), place(lay, Vector3(c, UP, z)) + Vector3(0, (bot + top) * 0.5 - up, 0), EmpireKit.STEEL)
	var al := float(v["arch_lintel"])   # (the arch from the bridge: a lintel over the corridor)
	_mark(m, lay, "arch")
	var az := place(lay, Vector3(0, UP, -9.0)).z
	m.boxat(Vector3(HALL * 2.0 + 0.1, al + 0.02, 0.3), Vector3(0, top - (al + 0.02) * 0.5, az), EmpireKit.STEEL)
	m.panel(Vector3(0, top - 0.06, az - 0.17), Vector3(HALL - 0.1, 0, 0), Vector3(0, -0.14, 0), EmpireKit.CLOTH, Vector3(0, 0, -1), 1.0)
	_captain(m, lay)
	for i in range(1, CABINS.size()):
		_mark(m, lay, "cabin_" + str(CABINS[i][0]))
		_crew_cabin(m, lay, CABINS[i])
	_mark(m, lay, "quarters_plant")
	_plant(m, place(lay, Vector3(-4.5, UP, -1.0)), 0.7 * ps)


## The captain's cabin (CABINS[0] - yours): the office forward, the galley, the bed aft.
static func _captain(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var bs := float(v["banner_size"])
	# The office: a desk against the fore wall, its screen and lamp; a chair; shelves along the hull.
	_mark(m, lay, "captain_desk")
	var dk := place(lay, Vector3(-2.9, UP, -8.45))
	m.boxat(Vector3(1.8, 0.06, 0.8), dk + Vector3(0, 0.75, 0), EmpireKit.STEEL)
	m.boxat(Vector3(1.82, 0.02, 0.82), dk + Vector3(0, 0.79, 0), EmpireKit.LEATHER)
	for sx in [-1.0, 1.0]:   # (its drawers either side)
		m.boxat(Vector3(0.45, 0.72, 0.72), dk + Vector3(sx * 0.65, 0.36, 0), EmpireKit.IRON)
		for k in 3:
			m.boxat(Vector3(0.4, 0.02, 0.2), dk + Vector3(sx * 0.65, 0.18 + k * 0.22, 0.37), EmpireKit.GOLD)
	m.boxat(Vector3(0.9, 0.55, 0.05), dk + Vector3(0, 1.15, -0.25), EmpireKit.IRON)
	m.panel(dk + Vector3(0, 1.15, -0.215), Vector3(0.4, 0, 0), Vector3(0, -0.23, 0), EmpireKit.SCREEN, Vector3(0, 0, 1), EmpireKit.scr(EmpireKit.SCR.LOG))
	m.cyl(dk + Vector3(0.7, 0.8, -0.2), dk + Vector3(0.7, 1.2, -0.2), 0.02, 0.02, EmpireKit.STEEL, 6)
	m.boxat(Vector3(0.18, 0.1, 0.18), dk + Vector3(0.7, 1.24, -0.12), EmpireKit.LAMP)
	_mark(m, lay, "captain_chair")
	var ch := place(lay, Vector3(-2.9, UP, -7.35))
	m.cyl(ch, ch + Vector3(0, 0.42, 0), 0.26, 0.06, EmpireKit.STEEL, 10)
	m.boxat(Vector3(0.56, 0.1, 0.54), ch + Vector3(0, 0.46, 0), EmpireKit.LEATHER)
	m.boxat(Vector3(0.56, 0.7, 0.1), ch + Vector3(0, 0.86, 0.26), EmpireKit.LEATHER)
	m.boxat(Vector3(0.6, 0.06, 0.12), ch + Vector3(0, 1.22, 0.26), EmpireKit.ACCENT)
	_mark(m, lay, "captain_shelves")
	for k in int(v["shelf_rows"]):
		var y := UP + 0.5 + k * 0.5
		m.boxat(Vector3(0.36, 0.05, 2.6), place(lay, Vector3(-4.8, y, -7.5)), EmpireKit.STEEL)
		for j in 6:
			m.boxat(Vector3(0.22, 0.2 + 0.08 * ((j + k) % 3), 0.18), place(lay, Vector3(-4.75, y + 0.13, -8.5 + j * 0.42 + k * 0.08)), [EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.LEATHER, EmpireKit.IRON][(j + k) % 4])
	m.boxat(Vector3(0.36, 0.05, 2.6), place(lay, Vector3(-4.8, UP + 0.02, -7.5)), EmpireKit.IRON)
	# The galley along the hull: the counter and its cupboards, the stove, a basin, the cupboards over it, a cold store.
	_mark(m, lay, "captain_galley")
	var g0 := place(lay, Vector3(-4.62, UP, -5.6))
	var g1 := place(lay, Vector3(-4.62, UP, -2.9))
	var gz := (g0.z + g1.z) * 0.5
	var gl := g1.z - g0.z
	var gx := g0.x
	m.boxat(Vector3(0.65, 0.88, gl), Vector3(gx, UP + 0.44, gz), EmpireKit.STEEL)
	m.boxat(Vector3(0.7, 0.05, gl + 0.04), Vector3(gx + 0.02, UP + 0.905, gz), EmpireKit.IRON)
	for k in int(gl / 0.6):   # (its cupboard doors, their handles)
		m.boxat(Vector3(0.02, 0.7, 0.56), Vector3(gx + 0.33, UP + 0.42, g0.z + 0.3 + k * 0.6), EmpireKit.MAIN)
		m.boxat(Vector3(0.03, 0.03, 0.2), Vector3(gx + 0.35, UP + 0.72, g0.z + 0.3 + k * 0.6), EmpireKit.GOLD)
	m.boxat(Vector3(0.5, 0.02, 0.62), Vector3(gx, UP + 0.94, g0.z + 0.55), EmpireKit.IRON)   # (the stove: its rings glowing)
	m.tone = EmpireKit.LAMP_RED
	for k in 2:
		for j in 2:
			m.cyl(Vector3(gx - 0.1 + j * 0.2, UP + 0.945, g0.z + 0.4 + k * 0.3), Vector3(gx - 0.1 + j * 0.2, UP + 0.955, g0.z + 0.4 + k * 0.3), 0.08, 0.08, EmpireKit.LAMP, 12, false)
	m.tone = 0.0
	m.boxat(Vector3(0.45, 0.06, 0.5), Vector3(gx, UP + 0.9, g1.z - 0.6), EmpireKit.IRON)   # (the basin, sunk in it; its tap)
	m.cyl(Vector3(gx - 0.2, UP + 0.93, g1.z - 0.6), Vector3(gx - 0.2, UP + 1.2, g1.z - 0.6), 0.02, 0.02, EmpireKit.STEEL, 6)
	m.boxat(Vector3(0.38, 0.6, gl), Vector3(gx - 0.1, UP + 1.85, gz), EmpireKit.STEEL)   # (the cupboards over it)
	m.boxat(Vector3(0.02, 0.5, gl - 0.1), Vector3(gx + 0.1, UP + 1.85, gz), EmpireKit.MAIN)
	m.boxat(Vector3(0.025, 0.06, gl), Vector3(gx + 0.1, UP + 1.62, gz), EmpireKit.ACCENT)
	m.boxat(Vector3(0.04, 0.03, gl - 0.3), Vector3(gx + 0.08, UP + 1.53, gz), EmpireKit.LAMP)   # (a lit strip under them)
	var cs := place(lay, Vector3(-4.62, UP, -5.9))
	m.boxat(Vector3(0.65, 2.0, 0.55), cs + Vector3(0, 1.0, 0), EmpireKit.STEEL)   # (the cold store)
	m.boxat(Vector3(0.02, 1.9, 0.5), cs + Vector3(0.33, 1.0, 0), EmpireKit.MAIN)
	m.boxat(Vector3(0.03, 0.4, 0.03), cs + Vector3(0.35, 1.2, 0.2), EmpireKit.GOLD)
	# Its table and two chairs.
	_mark(m, lay, "captain_table")
	var tb := place(lay, Vector3(-2.6, UP, -4.2))
	_round_table(m, tb, 0.45)
	for sz in [-1.0, 1.0]:
		_side_chair(m, tb + Vector3(0, 0, sz * 0.72), Vector3(0, 0, -sz))
	# The bed aft, its head to the aft wall: its frame, the mattress, the cover, pillows, a headboard; the night stands,
	# their lamps; a wardrobe beside it; a rug before it; the bull's banner over it.
	_mark(m, lay, "bed")
	var bz := float(v["bed_size"])
	var bd := place(lay, Vector3(-2.9, UP, 0.75))
	m.boxat(Vector3(2.1, 0.36, 2.35) * Vector3(bz, 1, 1), bd + Vector3(0, 0.18, 0), EmpireKit.STEEL)
	m.boxat(Vector3(2.0 * bz, 0.22, 2.25), bd + Vector3(0, 0.47, 0), EmpireKit.LEATHER)
	m.boxat(Vector3(2.04 * bz, 0.06, 1.4), bd + Vector3(0, 0.6, -0.4), EmpireKit.CLOTH)
	for sx in [-0.5, 0.5]:
		m.boxat(Vector3(0.75, 0.14, 0.42), bd + Vector3(sx * bz, 0.64, 0.85), EmpireKit.LEATHER)
	m.boxat(Vector3(2.2 * bz, 1.1, 0.14), bd + Vector3(0, 0.65, 1.2), EmpireKit.CLOTH)
	m.boxat(Vector3(2.24 * bz, 0.08, 0.18), bd + Vector3(0, 1.22, 1.2), EmpireKit.GOLD)
	_mark(m, lay, "bedside_lamps")
	for sx in [-1.0, 1.0]:
		var ns := bd + Vector3(sx * (1.05 * bz + 0.36), 0, 0.95)
		m.boxat(Vector3(0.5, 0.55, 0.5), ns + Vector3(0, 0.275, 0), EmpireKit.STEEL)
		m.boxat(Vector3(0.02, 0.16, 0.4), ns + Vector3(0.26 * -sx, 0.36, 0), EmpireKit.MAIN)
		m.cyl(ns + Vector3(0, 0.55, 0), ns + Vector3(0, 0.85, 0), 0.03, 0.03, EmpireKit.STEEL, 6)
		m.boxat(Vector3(0.24, 0.2, 0.24), ns + Vector3(0, 0.93, 0), EmpireKit.LAMP)
	_mark(m, lay, "wardrobe")
	var wd := place(lay, Vector3(-4.68, UP, -0.85))
	m.boxat(Vector3(0.6, 2.3, 1.3), wd + Vector3(0, 1.15, 0), EmpireKit.STEEL)
	for sz in [-0.32, 0.32]:
		m.boxat(Vector3(0.02, 2.1, 0.6), wd + Vector3(0.31, 1.15, sz), EmpireKit.MAIN)
		m.boxat(Vector3(0.03, 0.3, 0.03), wd + Vector3(0.33, 1.2, sz * 0.15), EmpireKit.GOLD)
	m.boxat(Vector3(0.025, 0.1, 1.3), wd + Vector3(0.315, 1.8, 0), EmpireKit.ACCENT)
	var rug := float(v["rug_size"])
	if rug > 0.0:
		_mark(m, lay, "rug")
		m.panel(bd + Vector3(0, 0.012, -1.75), Vector3(1.1 * rug, 0, 0), Vector3(0, 0, 0.6 * rug), EmpireKit.CLOTH, Vector3.UP, 1.0)
	_mark(m, lay, "captain_banner")
	_banner(m, place(lay, Vector3(-4.97, UP + 2.55, 0.75)), Vector3(1, 0, 0), 0.5 * bs, 0.8 * bs)


## A crew's cabin `c` (CABINS'): the bunk along the hull (its head forward: a headboard, a pillow, the blanket), a
## reading lamp and a shelf over it, a locker by the corridor's wall, a small mat.
static func _crew_cabin(m: EmpireKit.Mesher, lay: Dictionary, c: Array) -> void:
	var z0: float = c[2]
	var bk := place(lay, Vector3(CABIN_BUNK_X, UP, z0 + 0.12 + 1.05))
	m.boxat(Vector3(1.0, 0.4, 2.1), bk + Vector3(0, 0.2, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.9, 0.16, 2.0), bk + Vector3(0, 0.48, 0), EmpireKit.LEATHER)
	m.boxat(Vector3(0.94, 0.05, 1.2), bk + Vector3(0, 0.575, 0.35), EmpireKit.CLOTH)
	m.boxat(Vector3(0.55, 0.12, 0.36), bk + Vector3(0, 0.62, -0.75), EmpireKit.CLOTH)
	m.boxat(Vector3(1.0, 0.8, 0.1), bk + Vector3(0, 0.6, -1.0), EmpireKit.STEEL)
	m.boxat(Vector3(1.02, 0.06, 0.12), bk + Vector3(0, 0.98, -1.0), EmpireKit.ACCENT)
	m.boxat(Vector3(0.3, 0.05, 1.4), bk + Vector3(0.38, 1.55, 0.1), EmpireKit.STEEL)   # (the shelf on the hull's wall)
	for j in 3:
		m.boxat(Vector3(0.18, 0.18 + 0.05 * (j % 2), 0.14), bk + Vector3(0.4, 1.67, -0.3 + j * 0.3), [EmpireKit.ACCENT, EmpireKit.LEATHER, EmpireKit.MAIN][j])
	m.cyl(bk + Vector3(0.48, 1.25, -0.75), bk + Vector3(0.25, 1.35, -0.75), 0.02, 0.02, EmpireKit.STEEL, 6)   # (the reading lamp)
	m.boxat(Vector3(0.16, 0.08, 0.16), bk + Vector3(0.22, 1.33, -0.75), EmpireKit.LAMP)
	var lk := place(lay, Vector3(HALL + 0.4, UP, z0 + 0.42))
	m.boxat(Vector3(0.62, 2.0, 0.6), lk + Vector3(0.04, 1.0, 0), EmpireKit.STEEL)
	m.boxat(Vector3(0.58, 1.8, 0.02), lk + Vector3(0.04, 1.0, 0.31), EmpireKit.MAIN)
	m.boxat(Vector3(0.58, 0.08, 0.025), lk + Vector3(0.04, 1.55, 0.315), EmpireKit.ACCENT)
	m.boxat(Vector3(0.03, 0.16, 0.03), lk + Vector3(0.25, 1.05, 0.33), EmpireKit.GOLD)
	m.panel(place(lay, Vector3(2.6, UP + 0.012, z0 + 1.2)), Vector3(0.5, 0, 0), Vector3(0, 0, 0.7), EmpireKit.CLOTH, Vector3.UP, 1.0)


## A round table (`r` its top's radius) on one leg, standing at `at`.
static func _round_table(m: EmpireKit.Mesher, at: Vector3, r: float) -> void:
	m.cyl(at, at + Vector3(0, 0.04, 0), r * 0.7, r * 0.7, EmpireKit.IRON, 16)
	m.cyl(at + Vector3(0, 0.04, 0), at + Vector3(0, 0.7, 0), 0.06, 0.06, EmpireKit.STEEL, 8)
	m.cyl(at + Vector3(0, 0.7, 0), at + Vector3(0, 0.75, 0), r, r, EmpireKit.STEEL, 20)
	m.cyl(at + Vector3(0, 0.75, 0), at + Vector3(0, 0.765, 0), r * 0.92, r * 0.92, EmpireKit.LEATHER, 20, false)


## A plain chair (its seat 0.46 m up - the "sit" clip's) at `at`, facing `f`.
static func _side_chair(m: EmpireKit.Mesher, at: Vector3, f: Vector3) -> void:
	var b := Basis.looking_at(f, Vector3.UP)
	var box := func(size: Vector3, p: Vector3, zone: int) -> void:
		m.box(size, Transform3D(b, at + b * p), zone)
	var pad := func(size: Vector3, p: Vector3, zone: int, tilt := 0.0, r := 0.02) -> void:
		soft(m, size, Transform3D(b * Basis(Vector3.RIGHT, tilt), at + b * p), zone, r)
	for lx: float in [-0.19, 0.19]:   # (splayed legs, the back ones up into the back's posts)
		m.cyl(at + b * Vector3(lx * 1.12, 0, -0.21), at + b * Vector3(lx, 0.42, -0.17), 0.017, 0.022, EmpireKit.STEEL, 8)
		m.cyl(at + b * Vector3(lx * 1.12, 0, 0.23), at + b * Vector3(lx, 0.42, 0.18), 0.017, 0.022, EmpireKit.STEEL, 8)
		m.cyl(at + b * Vector3(lx, 0.42, 0.18), at + b * Vector3(lx * 0.95, 0.93, 0.25), 0.022, 0.016, EmpireKit.STEEL, 8)
	pad.call(Vector3(0.46, 0.045, 0.46), Vector3(0, 0.42, 0), EmpireKit.STEEL, 0.0, 0.05)
	pad.call(Vector3(0.43, 0.05, 0.43), Vector3(0, 0.455, 0), EmpireKit.LEATHER, 0.0, 0.05)
	pad.call(Vector3(0.4, 0.27, 0.05), Vector3(0, 0.76, 0.215), EmpireKit.LEATHER, 0.13, 0.04)
	pad.call(Vector3(0.42, 0.06, 0.06), Vector3(0, 0.92, 0.245), EmpireKit.ACCENT, 0.13, 0.018)


## A bar stool (its seat 0.8 m up - the "stool" clip's) at `at`.
static func _stool(m: EmpireKit.Mesher, at: Vector3) -> void:
	m.cyl(at, at + Vector3(0, 0.03, 0), 0.22, 0.22, EmpireKit.IRON, 12)
	m.cyl(at + Vector3(0, 0.03, 0), at + Vector3(0, 0.74, 0), 0.04, 0.04, EmpireKit.STEEL, 8)
	m.cyl(at + Vector3(0, 0.28, 0), at + Vector3(0, 0.3, 0), 0.16, 0.16, EmpireKit.STEEL, 12)   # (its foot ring)
	m.cyl(at + Vector3(0, 0.74, 0), at + Vector3(0, 0.8, 0), 0.2, 0.2, EmpireKit.LEATHER, 14)


## A sofa (`l` long, along z; its seat 0.46 m up) at `at`, facing `sx` (-1: -x, 1: +x).
static func _sofa(m: EmpireKit.Mesher, at: Vector3, l: float, sx: float) -> void:
	soft(m, Vector3(0.9, 0.36, l), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.18, 0)), EmpireKit.STEEL, 0.05)
	soft(m, Vector3(0.82, 0.1, l - 0.3), Transform3D(Basis.IDENTITY, at + Vector3(sx * 0.02, 0.41, 0)), EmpireKit.LEATHER, 0.05)
	soft(m, Vector3(0.22, 0.62, l), Transform3D(Basis.IDENTITY, at + Vector3(-sx * 0.36, 0.67, 0)), EmpireKit.CLOTH, 0.05)
	for sz in [-1.0, 1.0]:
		soft(m, Vector3(0.9, 0.62, 0.16), Transform3D(Basis.IDENTITY, at + Vector3(0, 0.45, sz * (l * 0.5 - 0.08))), EmpireKit.CLOTH, 0.05)
	for k in int(l / 0.9):   # (its cushions against its back)
		soft(m, Vector3(0.16, 0.4, 0.7), Transform3D(Basis.IDENTITY, at + Vector3(-sx * 0.2, 0.68, -l * 0.5 + 0.5 + k * 0.9)), EmpireKit.ACCENT if k % 2 == 0 else EmpireKit.MAIN, 0.05)


## The lounge (the upper deck aft, over the engine room): a bay off each side out to the windows in the hull's flanks
## (MinoanShip.LOUNGE_PORTS: the view out - window_nook, from _shell), a bench in each facing the glass; tables with
## their chairs down its middle, a sofa along the aft wall; the bar along the starboard wall forward - its counter (a lit
## rail, stools before it), the barman's place behind, the shelves of bottles on the wall behind him; plants, the
## bull's banner over the sofa.
static func _lounge(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var ps := float(v["plants"])
	var bl := float(v["table_length"]) * 1.8   # (the bar's counter: its length)
	_mark(m, lay, "bar")
	var b0 := place(lay, Vector3(3.05, UP, 4.8))
	var b1 := place(lay, Vector3(3.05, UP, 4.8 + bl))
	var bz := (b0.z + b1.z) * 0.5
	var bx := b0.x
	m.boxat(Vector3(0.6, 1.02, bl), Vector3(bx, UP + 0.51, bz), EmpireKit.STEEL)
	m.boxat(Vector3(0.02, 0.8, bl - 0.1), Vector3(bx - 0.31, UP + 0.5, bz), EmpireKit.MAIN)   # (its front: a panel, a red band)
	m.boxat(Vector3(0.025, 0.1, bl - 0.1), Vector3(bx - 0.315, UP + 0.78, bz), EmpireKit.ACCENT)
	m.boxat(Vector3(0.05, 0.04, bl - 0.2), Vector3(bx - 0.32, UP + 0.08, bz), EmpireKit.LAMP)   # (lit at its foot)
	m.boxat(Vector3(0.78, 0.06, bl + 0.1), Vector3(bx - 0.06, UP + 1.05, bz), EmpireKit.IRON)   # (its top, over the front)
	m.boxat(Vector3(0.1, 0.05, bl + 0.1), Vector3(bx - 0.4, UP + 1.06, bz), EmpireKit.LEATHER)   # (its rail)
	for k in 4:   # (glasses and a jug on it)
		var at := Vector3(bx - 0.15 + 0.12 * (k % 2), UP + 1.08, b0.z + 0.5 + k * bl / 4.5)
		m.cyl(at, at + Vector3(0, 0.12 + 0.1 * float(k == 2), 0), 0.04 + 0.03 * float(k == 2), 0.035, EmpireKit.GOLD if k == 2 else EmpireKit.STEEL, 8)
	_mark(m, lay, "back_bar")
	var kx := place(lay, Vector3(4.72, UP, 4.8)).x
	m.boxat(Vector3(0.5, 0.95, bl), Vector3(kx, UP + 0.475, bz), EmpireKit.STEEL)   # (the back counter, its tap)
	m.boxat(Vector3(0.54, 0.05, bl + 0.04), Vector3(kx - 0.02, UP + 0.97, bz), EmpireKit.IRON)
	m.boxat(Vector3(0.02, 0.75, bl - 0.1), Vector3(kx - 0.26, UP + 0.45, bz), EmpireKit.MAIN)
	m.cyl(Vector3(kx - 0.1, UP + 0.99, bz), Vector3(kx - 0.1, UP + 1.3, bz), 0.035, 0.035, EmpireKit.GOLD, 8)
	m.boxat(Vector3(0.14, 0.04, 0.04), Vector3(kx - 0.16, UP + 1.29, bz), EmpireKit.GOLD)
	for k in 3:   # (the shelves of bottles on the wall over it, lit under each)
		var y := UP + 1.4 + k * 0.42
		m.boxat(Vector3(0.3, 0.04, bl), Vector3(kx + 0.12, y, bz), EmpireKit.STEEL)
		m.boxat(Vector3(0.03, 0.02, bl - 0.2), Vector3(kx + 0.0, y - 0.03, bz), EmpireKit.LAMP)
		var nb := int((bl - 0.3) / 0.22)
		for j in nb:
			var at := Vector3(kx + 0.14, y + 0.02, b0.z + 0.25 + j * 0.22)
			var tall := 0.22 + 0.08 * float((j + k) % 3)
			var z: int = [EmpireKit.ACCENT, EmpireKit.GOLD, EmpireKit.LEAVES, EmpireKit.IRON][(j * 3 + k) % 4]
			var fat := [0.05, 0.038, 0.058][(j * 2 + k) % 3] as float   # (a bottle: its body, shoulder, neck, stopper)
			var body := tall * (0.72 if fat > 0.045 else 0.9)
			m.cyl(at, at + Vector3(0, body, 0), fat, fat * 0.94, z, 8, false)
			m.cyl(at + Vector3(0, body, 0), at + Vector3(0, body + 0.045, 0), fat * 0.94, 0.016, z, 8, false)
			m.cyl(at + Vector3(0, body + 0.045, 0), at + Vector3(0, tall + 0.07, 0), 0.016, 0.014, z, 6, false)
			m.cyl(at + Vector3(0, tall + 0.06, 0), at + Vector3(0, tall + 0.085, 0), 0.019, 0.019, EmpireKit.STEEL if z == EmpireKit.GOLD else EmpireKit.GOLD, 6)
	m.boxat(Vector3(0.04, 1.4, bl + 0.2), Vector3(kx + 0.27, UP + 1.85, bz), EmpireKit.IRON)   # (their backing, on the wall)
	_mark(m, lay, "bar_stools")
	for z: float in BAR_STOOLS:
		_stool(m, place(lay, Vector3(2.3, UP, z)))
	# The tables down the middle, two chairs each; a sofa along the aft wall; plants.
	for i in TABLES.size():
		_mark(m, lay, "table_%d" % i)
		var tb := place(lay, Vector3(1.4, UP, TABLES[i]))
		_round_table(m, tb, 0.45)
		for sx in [-1.0, 1.0]:
			_side_chair(m, tb + Vector3(sx * 0.75, 0, 0), Vector3(-sx, 0, 0))
	_mark(m, lay, "sofa")
	var sf := place(lay, Vector3(-2.2, UP, 13.35))
	var sl := float(v["couch_length"])
	soft(m, Vector3(sl, 0.36, 0.9), Transform3D(Basis.IDENTITY, sf + Vector3(0, 0.18, 0)), EmpireKit.STEEL, 0.05)
	soft(m, Vector3(sl - 0.3, 0.1, 0.82), Transform3D(Basis.IDENTITY, sf + Vector3(0, 0.41, -0.02)), EmpireKit.LEATHER, 0.05)
	soft(m, Vector3(sl, 0.62, 0.22), Transform3D(Basis.IDENTITY, sf + Vector3(0, 0.67, 0.34)), EmpireKit.CLOTH, 0.05)
	for sx in [-1.0, 1.0]:
		soft(m, Vector3(0.16, 0.62, 0.9), Transform3D(Basis.IDENTITY, sf + Vector3(sx * (sl * 0.5 - 0.08), 0.45, 0)), EmpireKit.CLOTH, 0.05)
	for k in int(sl / 0.9):   # (its cushions against its back)
		soft(m, Vector3(0.7, 0.4, 0.16), Transform3D(Basis.IDENTITY, sf + Vector3(-sl * 0.5 + 0.5 + k * 0.9, 0.68, 0.2)), EmpireKit.ACCENT if k % 2 == 0 else EmpireKit.MAIN, 0.05)
	_mark(m, lay, "lounge_plant_L")
	_plant(m, place(lay, Vector3(-4.4, UP, 8.6)), ps)
	_mark(m, lay, "lounge_plant_aft")
	_plant(m, place(lay, Vector3(3.6, UP, 13.4)), 0.8 * ps)
	var bs := float(v["banner_size"])
	_mark(m, lay, "lounge_banner")
	_banner(m, place(lay, Vector3(-2.2, UP + 2.4, 13.85)), Vector3(0, 0, -1), 0.6 * bs, 0.9 * bs)
	var rug := float(v["rug_size"])
	if rug > 0.0:
		_mark(m, lay, "lounge_rug")
		m.panel(place(lay, Vector3(1.4, UP + 0.012, 11.3)), Vector3(1.4 * rug, 0, 0), Vector3(0, 0, 1.9 * rug), EmpireKit.CLOTH, Vector3.UP, 1.0)


# --- Windows in a hull's flank: their bays through the room's wall ----------------------------------------------------

## The lounge's window bays as the layout has them: [z from, z to, y from, y to, x of the lounge's wall (its inner face),
## x of the hull's skin there, the glass's y from, y to] (x as on the starboard side: positive) - the opening through the
## wall from the deck up (NOOK_H), the bay out to the glass (MinoanShip.lounge_ports: the hull's glass there).
static func window_cut(lay: Dictionary) -> Array:
	var p: Array = MinoanShip.lounge_ports(lay.get("v", {}))
	var r: Array = lay["rooms"][UPPER[2]]
	var up: float = lay["up"]
	var zm := (float(p[0]) + float(p[1])) * 0.5
	var ym := (float(p[2]) + float(p[3])) * 0.5
	var xo := minf(MinoanShip.flank_x(float(p[0])), MinoanShip.flank_x(float(p[1])))
	if lay.has("hull"):   # (the skin's narrowest over the bay - it tapers aft: the bay all inside it)
		var hh := ShipKit.Hull.new()
		hh.st = ShipKit.stations(lay["hull"], MinoanShip.S, 0.06, [])   # (as the hull's own: its stations' step)
		xo = INF
		for z: float in [float(p[0]), zm, float(p[1])]:
			for y: float in [up, ym, up + NOOK_H]:
				xo = minf(xo, ShipKit._flank_at(hh, z, y))
	return [float(p[0]), float(p[1]), up - 0.05, up + NOOK_H, float(r[1]), xo, float(p[2]), float(p[3])]


## The window bays as the walker's floor: [x0, z0, x1, z1] each (the lounge's deck) - from a little inside the lounge
## (its wall's margin) out to the lining under the glass (NOOK_X).
static func nooks() -> Array:
	var r: Array = ROOMS[UPPER[2]]
	var hw: float = r[1]
	var z0: float = MinoanShip.LOUNGE_PORTS[0]
	var z1: float = MinoanShip.LOUNGE_PORTS[1]
	return [[hw - 0.6, z0, NOOK_X, z1], [-NOOK_X, z0, -(hw - 0.6), z1]]


## (A mesh) A window bay `cut` (window_cut's) off the lounge, one side (`side` -1 port, 1 starboard): its floor out from
## the lounge's, its sides and its head (set a little into the wall's opening: RECESS - no face in the wall's planes;
## their edges standing a little proud into the lounge), the lining round the glass (under it, over it), a lit strip
## overhead, a bench facing the glass.
static func window_nook(m: EmpireKit.Mesher, cut: Array, side: float) -> void:
	var z0: float = float(cut[0]) + RECESS
	var z1: float = float(cut[1]) - RECESS
	var fy: float = float(cut[2]) + 0.05   # (the deck)
	var hy: float = float(cut[3]) - RECESS
	var xi: float = float(cut[4]) - 0.03
	var xo: float = float(cut[5]) - 0.03   # (all a hair inside the hull's skin)
	var gy0: float = cut[6]
	var gy1: float = cut[7]
	var zm := (z0 + z1) * 0.5
	var xm := (xi + xo) * 0.5
	var d := xo - xi
	var lz := z1 - z0
	m.boxat(Vector3(xo - float(cut[4]), 0.1, lz + 0.24), Vector3(side * (float(cut[4]) + xo) * 0.5, fy - 0.05, zm), EmpireKit.IRON)   # (its floor)
	m.boxat(Vector3(d, 0.12, lz + 0.24), Vector3(side * xm, hy + 0.06, zm), EmpireKit.IRON)   # (its head)
	for e: float in [z0 - 0.06, z1 + 0.06]:   # (its sides)
		m.boxat(Vector3(d, hy - fy + 0.12, 0.12), Vector3(side * xm, (fy + hy) * 0.5 + 0.06, e), EmpireKit.MAIN)
		m.boxat(Vector3(0.08, hy - fy, 0.16), Vector3(side * (xi + 0.02), (fy + hy) * 0.5, e), EmpireKit.STEEL)   # (their steel edges)
	var lx := xo - 0.1   # (the lining round the glass: under it to the deck, over it to the head)
	m.boxat(Vector3(0.2, gy0 - fy, lz), Vector3(side * lx, (fy + gy0) * 0.5, zm), EmpireKit.MAIN)
	m.boxat(Vector3(0.2, hy - gy1, lz), Vector3(side * lx, (gy1 + hy) * 0.5, zm), EmpireKit.MAIN)
	m.boxat(Vector3(0.3, 0.05, lz), Vector3(side * (xo - 0.15), gy0 - 0.025, zm), EmpireKit.STEEL)   # (the sill's cap)
	m.boxat(Vector3(0.08, 0.04, lz - 0.1), Vector3(side * (xo - 0.27), gy0 - 0.02, zm), EmpireKit.LAMP)   # (its lit edge)
	m.boxat(Vector3(d - 0.4, 0.04, 0.3), Vector3(side * xm, hy - 0.01, zm), EmpireKit.LAMP)   # (a lit strip overhead)
	var bx := float(cut[4]) + NOOK_BENCH   # (the bench facing the glass: its seat 0.46 m up)
	m.boxat(Vector3(0.5, 0.36, lz - 1.0), Vector3(side * bx, fy + 0.18, zm), EmpireKit.STEEL)
	m.boxat(Vector3(0.46, 0.1, lz - 1.1), Vector3(side * bx, fy + 0.41, zm), EmpireKit.LEATHER)
	m.boxat(Vector3(0.48, 0.03, lz - 1.04), Vector3(side * bx, fy + 0.37, zm), EmpireKit.ACCENT)


## (A mesh) A window's bay `cut` (window_cut's form) through a room's side wall (`side` -1 port, 1 starboard) out to the
## hull's glass: a steel sill (a ledge into the room), its head with a lit strip under it, its jambs - the lining set a
## little into the wall's opening and in from its face (RECESS: none of its faces in the wall's planes); out past the
## glass a hair (its frame round it, seen from outside).
static func window_bay(m: EmpireKit.Mesher, cut: Array, side: float) -> void:
	var z0: float = float(cut[0]) + RECESS
	var z1: float = float(cut[1]) - RECESS
	var y0: float = float(cut[2]) + RECESS
	var y1: float = float(cut[3]) - RECESS
	var xi: float = cut[4]
	var xo: float = float(cut[5]) + 0.03
	var zm := (z0 + z1) * 0.5
	var d := xo - (xi + RECESS)
	var xm := (xi + RECESS + xo) * 0.5
	m.boxat(Vector3(xo - xi + 0.08, 0.1, z1 - z0 + 0.2), Vector3(side * (xi - 0.08 + xo) * 0.5, y0 - 0.05, zm), EmpireKit.STEEL)   # (the sill: out into the room)
	m.boxat(Vector3(d, 0.12, z1 - z0 + 0.2), Vector3(side * xm, y1 + 0.06, zm), EmpireKit.IRON)
	for e: float in [z0 - 0.06, z1 + 0.06]:
		m.boxat(Vector3(d, y1 - y0 + 0.2, 0.12), Vector3(side * xm, (y0 + y1) * 0.5, e), EmpireKit.IRON)
	m.boxat(Vector3(d - 0.2, 0.04, 0.1), Vector3(side * xm, y1 - 0.01, zm), EmpireKit.LAMP)


# --- The hold's two areas: containers by the cargo hatch, boxes by the way aft -----------------------------

## A cargo container (container_look.gd's SIZE): x across it, y up, z its length - its origin its bottom's middle. In
## a hold it stands with its length across the ship, the way the ship's arm brings it in through the hatch.
const CONTAINER := Vector3(2.2, 1.9, 3.0)
const BAY_GAP := 0.3                      # m between two containers' bays along the ship
const BAY_WALL := 0.25                    # m in from the walls
const BOX_UNITS := 2                      # a box's cargo units (container_look.gd's BOX_UNITS - else this)
const CONTAINER_UNITS := 24               # a container's (container_look.gd's UNITS - else this)
const BOX_SCALE := Vector3(0.33, 0.36, 0.25)  # a box carried by hand: a store's crate this much of its size (0.4 x 0.32 x 0.33 m - the port's carriers' own)
const SHELF_Y := [0.18, 0.9, 1.62]        # the box racks' shelves' tops over the deck
const SHELF_PITCH := 0.5                  # m a box's place on a shelf
const RACK_D := 0.62                      # how deep a box rack is (out from its wall)


## Cargo units as [containers, boxes] (the port's split - hover_loader.gd's rule: containers of container_look.gd's
## UNITS, half a container's worth or more one more, a smaller rest in boxes of its BOX_UNITS). Loads nothing: worker-safe.
static func split(units: int) -> Array:
	units = maxi(units, 0)
	var cu: int = maxi(int(CONTAINER_LOOK.UNITS), 1)
	var bu: int = maxi(int(CONTAINER_LOOK.BOX_UNITS), 1)
	var c := units / cu
	var rest := units % cu
	if rest * 2 >= cu:   # (half a container's worth or more: one more container)
		return [c + 1, 0]
	return [c, int(ceil(rest / float(bu)))]


## The hold's plan (the constants' frame - `place` moves it with the layout; `v` the properties, none the game's):
## {bays - each container's place [its bottom's middle, a Vector3] from the hatch outward, fore to aft; lane - the
## way in from the cargo hatch kept clear [x0, z0, x1, z1] (a container's width along the ship, its length in from the
## wall, its headroom up to the ceiling); drop - where the ship's arm sets a container down, just in from the hatch;
## area - the container area [z from, z to]; racks - the box racks [x0, z0, x1, z1, side]; shelves - each box's place
## on them (its foot), the lowest shelves first}.
static func hold_plan(v := {}) -> Dictionary:
	var vals := {}
	for c: Array in PROPS:
		for r: Array in c[1]:
			vals[r[0]] = r[1]
	vals.merge(v, true)
	var hw: float = ROOMS[3][1]
	var z0: float = ROOMS[3][2]
	var z1: float = ROOMS[3][3]
	var hz := MinoanShip.CARGO
	var hl := ShipKit.HATCH_W * 0.5
	var lane := [hw - BAY_WALL - CONTAINER.z - 0.4, hz - hl, hw, hz + hl]
	var cx := hw - BAY_WALL - CONTAINER.z * 0.5
	var zb := z0 + (z1 - z0) * float(vals["container_share"])
	var pitch := CONTAINER.x + BAY_GAP
	var fit := int((zb - z0 - BAY_WALL + BAY_GAP) / pitch)
	var rows := fit if int(vals["container_rows"]) <= 0 else mini(int(vals["container_rows"]), fit)
	var keep_out := [[STAIR[0] - 0.6, STAIR[2] - 0.6, STAIR[1] + 0.6, STAIR[3] + 0.6], [LIFT[0] - 0.6, LIFT[2] - 0.6, LIFT[1] + 0.6, LIFT[3] + 0.6]]
	for t in TERMINALS:   # (the hold's terminal: room before it)
		if float(t[2].y) < DECK * 0.5 and float(t[2].z) < z1:
			keep_out.append([float(t[2].x) - 1.3, float(t[2].z) - 0.9, float(t[2].x) + 1.3, float(t[2].z) + 0.9])
	var bays: Array = []
	for i in rows:
		var zc := z0 + BAY_WALL + CONTAINER.x * 0.5 + i * pitch
		for sx: float in [1.0, -1.0]:   # (starboard first: nearest the hatch)
			var r := [sx * cx - CONTAINER.z * 0.5, zc - CONTAINER.x * 0.5, sx * cx + CONTAINER.z * 0.5, zc + CONTAINER.x * 0.5]
			if r[1] < float(lane[3]) + 0.3 and r[3] > float(lane[1]) - 0.3 and r[2] > float(lane[0]):
				continue   # (the way in from the hatch: kept clear)
			if keep_out.any(func(k): return r[0] < k[2] and r[2] > k[0] and r[1] < k[3] and r[3] > k[1]):
				continue
			bays.append(Vector3(sx * cx, FLOOR, zc))
	bays.sort_custom(func(a, b): return absf(a.z - hz) + absf(a.x - cx) * 0.5 < absf(b.z - hz) + absf(b.x - cx) * 0.5)   # (filled from the hatch outward)
	# The box racks: along the port wall between the container area and the stair's foot, along the starboard wall aft
	# of the lift (the way in from the rest of the ship at the hold's aft end).
	var racks: Array = []
	var x := hw - 0.02 - RACK_D * 0.5
	for e: Array in [[-1.0, zb + 0.6, minf(STAIR[2] - 0.6, zb + 3.4)], [1.0, LIFT[3] + 0.6, z1 - 0.6]]:
		if float(e[2]) - float(e[1]) >= SHELF_PITCH * 2.0:
			racks.append([float(e[0]) * x - RACK_D * 0.5, e[1], float(e[0]) * x + RACK_D * 0.5, e[2], e[0]])
	var shelves: Array = []
	for sh: float in SHELF_Y:
		for rk: Array in racks:
			var n := int((float(rk[3]) - float(rk[1]) - 0.1) / SHELF_PITCH)
			for j in n:
				shelves.append(Vector3(float(rk[4]) * x, FLOOR + sh, float(rk[1]) + 0.05 + (j + 0.5) * (float(rk[3]) - float(rk[1]) - 0.1) / n))
	# The cargo arm's contract (cargo_arm.gd): its aisle down the middle between the columns, clear floor to ceiling.
	var zs := [hz]
	for b: Vector3 in bays:
		zs.append(b.z)
	var aisle := {"x": 0.0, "x0": -(cx - CONTAINER.z * 0.5), "x1": cx - CONTAINER.z * 0.5, "z0": zs.min(), "z1": zs.max(),
		"floor": FLOOR, "ceiling": LOW, "hatch_z": hz, "hatch_h": hatch_height(), "wall0": -hw, "wall1": hw}
	return {"bays": bays, "lane": lane, "drop": Vector3(cx, FLOOR, hz), "area": [z0, zb], "racks": racks, "shelves": shelves,
		"aisle": aisle}


## What the walker walks round in the hold (BLOCKS' form, deck 0): the box racks, and the containers standing -
## `n` of them (CosmosShipInterior.stack_cargo: the bays filled in order).
static func hold_blocks(n: int, plan := {}) -> Array:
	if plan.is_empty():
		plan = hold_plan()
	var out: Array = []
	for rk: Array in plan["racks"]:
		out.append([rk[0], rk[1], rk[2], rk[3], 0])
	var bays: Array = plan["bays"]
	for i in mini(n, bays.size()):
		var b: Vector3 = bays[i]
		out.append([b.x - CONTAINER.z * 0.5 - 0.05, b.z - CONTAINER.x * 0.5 - 0.05, b.x + CONTAINER.z * 0.5 + 0.05, b.z + CONTAINER.x * 0.5 + 0.05, 0])
	return out


## (A mesh) A cargo container standing at `at` (its bottom's middle), its length turned `yaw` from along the ship:
## the port's own (container_look.gd's mesh, when it's there and made the way these are) - else drawn here: ribbed
## sides in the empire's colour, its doors at one end (their bars and locks), steel corner posts and castings.
static func container(m: EmpireKit.Mesher, at: Vector3, yaw := 0.0, red := false) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	if _container_copy(m, xf, 1 if red else 0):
		return
	var s := CONTAINER
	var b := xf.basis
	var body := EmpireKit.ACCENT if red else EmpireKit.MAIN
	m.box(Vector3(s.x - 0.08, s.y - 0.1, s.z - 0.08), Transform3D(b, xf * Vector3(0, s.y * 0.5, 0)), body)
	var nr := int(s.z / 0.3)
	for k in nr:   # (the ribs along its sides)
		var z := -s.z * 0.5 + 0.2 + k * (s.z - 0.4) / maxf(nr - 1, 1)
		for sx: float in [-1.0, 1.0]:
			m.box(Vector3(0.04, s.y - 0.3, 0.1), Transform3D(b, xf * Vector3(sx * (s.x * 0.5 - 0.03), s.y * 0.5, z)), body)
	for sx: float in [-1.0, 1.0]:   # (its corner posts, its rails top and bottom, its castings)
		for sz: float in [-1.0, 1.0]:
			m.box(Vector3(0.12, s.y, 0.12), Transform3D(b, xf * Vector3(sx * (s.x * 0.5 - 0.06), s.y * 0.5, sz * (s.z * 0.5 - 0.06))), EmpireKit.STEEL)
			for y: float in [0.07, s.y - 0.07]:
				m.box(Vector3(0.16, 0.14, 0.16), Transform3D(b, xf * Vector3(sx * (s.x * 0.5 - 0.07), y, sz * (s.z * 0.5 - 0.07))), EmpireKit.IRON)
		for y: float in [0.06, s.y - 0.06]:
			m.box(Vector3(0.1, 0.12, s.z - 0.2), Transform3D(b, xf * Vector3(sx * (s.x * 0.5 - 0.05), y, 0)), EmpireKit.STEEL)
	for y: float in [0.06, s.y - 0.06]:
		for sz: float in [-1.0, 1.0]:
			m.box(Vector3(s.x - 0.2, 0.12, 0.1), Transform3D(b, xf * Vector3(0, y, sz * (s.z * 0.5 - 0.05))), EmpireKit.STEEL)
	for dx: float in [-0.5, 0.5]:   # (its doors' bars and handles at its far end)
		m.box(Vector3(0.05, s.y - 0.3, 0.05), Transform3D(b, xf * Vector3(dx * s.x * 0.5, s.y * 0.5, s.z * 0.5 + 0.01)), EmpireKit.IRON)
		m.box(Vector3(0.18, 0.06, 0.06), Transform3D(b, xf * Vector3(dx * s.x * 0.5 + 0.08, s.y * 0.45, s.z * 0.5 + 0.04)), EmpireKit.HAZARD)
	m.disc(xf * Vector3(s.x * 0.5 + 0.012, s.y * 0.55, 0), b * Vector3(1, 0, 0), Vector3.UP, 0.36, EmpireKit.ROUNDEL, 20)
	m.disc(xf * Vector3(-s.x * 0.5 - 0.012, s.y * 0.55, 0), b * Vector3(-1, 0, 0), Vector3.UP, 0.36, EmpireKit.ROUNDEL, 20)


## (A mesh, on a worker too) The port's own container (container_look.gd's arrays - its paint `seed`'s: built from
## its code, never read back from a mesh, which on a worker waits on the main thread) copied into `m` placed by `xf`;
## false when they're not drawn the way the holds are (zones in its vertices' colours, unindexed triangles).
static func _container_copy(m: EmpireKit.Mesher, xf: Transform3D, seed := 0) -> bool:
	if SEC.is_rec(m):   # (a cage records quads, not a mesh's triangles: drawn here - until container_look gives its own cage)
		return false
	var sc: GDScript = CONTAINER_LOOK
	if not sc.get_script_method_list().any(func(f): return str(f["name"]) == "arrays_of"):
		return false
	var a: Array = sc.call("arrays_of", seed)
	if a.size() < Mesh.ARRAY_MAX or a[Mesh.ARRAY_VERTEX] == null or a[Mesh.ARRAY_COLOR] == null or a[Mesh.ARRAY_NORMAL] == null \
			or a[Mesh.ARRAY_TEX_UV] == null or a[Mesh.ARRAY_INDEX] != null:
		return false
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var us: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	m.copy(vs, ns, cs, us, xf, xf.basis)
	return true


## The port's own container mesh (container_look.gd - its paint `seed`'s; on the main thread: the multimeshes' -
## its arrays read back), when it's there and drawn the way the holds are (zones in its
## vertices' colours: EmpireKit's) - else null.
static func _container_own(seed := 0) -> Variant:
	var sc: GDScript = CONTAINER_LOOK
	var mesh: Variant = sc.call("mesh_of", seed)   # (never waited for: its cage made on a worker - the stand-in meanwhile, swapped later)
	if not (mesh is Mesh) or (mesh as Mesh).get_surface_count() != 1:
		return null
	var a := (mesh as Mesh).surface_get_arrays(0)
	if a[Mesh.ARRAY_COLOR] == null or a[Mesh.ARRAY_NORMAL] == null or a[Mesh.ARRAY_TEX_UV] == null or a[Mesh.ARRAY_INDEX] != null:
		return null
	return mesh


## (A mesh) A container's bay on the deck at `at` (its middle, the container's length along x): hazard lines round it,
## its guide rails along its sides (low steel, flared at the ends), a twist-lock fitting at each corner.
static func _bay(m: EmpireKit.Mesher, at: Vector3) -> void:
	var lx := CONTAINER.z + 0.2
	var lz := CONTAINER.x + 0.2
	for sz: float in [-1.0, 1.0]:
		m.boxat(Vector3(lx, 0.012, 0.08), at + Vector3(0, 0.006, sz * lz * 0.5), EmpireKit.HAZARD)
		m.boxat(Vector3(lx - 0.5, 0.07, 0.06), at + Vector3(0, 0.035, sz * (CONTAINER.x * 0.5 + 0.06)), EmpireKit.STEEL)
		for sx: float in [-1.0, 1.0]:
			m.boxat(Vector3(0.24, 0.05, 0.08), at + Vector3(sx * (lx * 0.5 - 0.1), 0.025, sz * (CONTAINER.x * 0.5 + 0.12)), EmpireKit.STEEL, sx * sz * 0.35)
			m.boxat(Vector3(0.14, 0.03, 0.14), at + Vector3(sx * (CONTAINER.z * 0.5 - 0.07), 0.015, sz * (CONTAINER.x * 0.5 - 0.07)), EmpireKit.IRON)
			m.boxat(Vector3(0.05, 0.06, 0.09), at + Vector3(sx * (CONTAINER.z * 0.5 - 0.07), 0.045, sz * (CONTAINER.x * 0.5 - 0.07)), EmpireKit.HAZARD)
	for sx: float in [-1.0, 1.0]:
		m.boxat(Vector3(0.08, 0.012, lz), at + Vector3(sx * lx * 0.5, 0.006, 0), EmpireKit.HAZARD)


## (A mesh) A rack for boxes `rk` ([x0, z0, x1, z1, side]) on the deck at `fl`: steel uprights, three shelves, a lip
## along each; the boxes on it are the cargo's (CosmosShipInterior.stack_cargo).
static func _box_rack(m: EmpireKit.Mesher, rk: Array, fl: float) -> void:
	var x := (float(rk[0]) + float(rk[2])) * 0.5
	var za: float = rk[1]
	var zb: float = rk[3]
	var n := maxi(1, int(round((zb - za) / 1.4)))
	for k in n + 1:
		var z := lerpf(za + 0.03, zb - 0.03, float(k) / n)
		m.boxat(Vector3(RACK_D, 2.25, 0.06), Vector3(x, fl + 1.125, z), EmpireKit.STEEL)
	for sh: float in SHELF_Y:
		m.boxat(Vector3(RACK_D, 0.05, zb - za), Vector3(x, fl + sh - 0.025, (za + zb) * 0.5), EmpireKit.IRON)
		m.boxat(Vector3(0.03, 0.06, zb - za), Vector3(x - float(rk[4]) * (RACK_D * 0.5 - 0.015), fl + sh + 0.03, (za + zb) * 0.5), EmpireKit.ACCENT)
	m.boxat(Vector3(RACK_D, 0.05, zb - za), Vector3(x, fl + 2.25, (za + zb) * 0.5), EmpireKit.IRON)


## The hold (the lower deck forward): the container area by the cargo hatch - most of it (hold_plan: each container's
## bay painted out, the way in from the hatch kept clear) - and the boxes' racks aft by the way in; the crane's rails
## under its ceiling (its trolley and hook), hazard stripes across its floor, the bull's banners on its fore wall, the
## Inventory's terminal; your cargo (CosmosShipInterior.stack_cargo) in the bays and on the racks.
static func _hold(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var fl: float = lay["floor"]
	var r: Array = lay["rooms"][3]
	var hw: float = r[1]
	var z0: float = r[2]
	var z1: float = r[3]
	var ceil: float = r[4]
	var st: Array = lay["stair"]
	for t in TERMINALS:
		if float(t[2].y) < DECK * 0.5 and float(t[2].z) < float(ROOMS[3][3]):
			_mark(m, lay, str(t[0]).to_snake_case())
			_console(m, place(lay, t[2] + Vector3(0, FLOOR, 0)), signf(t[2].x), DISPLAYS.get(t[0], EmpireKit.SCR.SYSTEMS))
	# The container area (fore, by the cargo hatch): each container's bay painted out, its rails and twist-locks; the way
	# in from the hatch kept clear - hazard chevrons in to the spot where the ship's arm sets a container down. The
	# containers in it are the cargo's (CosmosShipInterior.stack_cargo).
	var hp := hold_plan(v)
	_mark(m, lay, "container_bays")
	for bp: Vector3 in hp["bays"]:
		_bay(m, place(lay, bp))
	var dp := place(lay, hp["drop"])
	_bay(m, dp)
	var ln: Array = hp["lane"]
	for k in 4:   # (chevrons in from the hatch)
		var x := lerpf(float(ln[2]) - 0.5, float(ln[0]) + 0.4, (k + 0.5) / 4.0)
		for sz: float in [-1.0, 1.0]:
			m.boxat(Vector3(0.7, 0.014, 0.16), Vector3(x + 0.12, fl + 0.007, dp.z + sz * 0.3), EmpireKit.HAZARD, sz * 0.55)
	m.boxat(Vector3(0.1, 0.014, float(ln[3]) - float(ln[1])), Vector3(float(ln[0]), fl + 0.007, dp.z), EmpireKit.HAZARD)
	# The boxes' racks (aft, by the way in from the rest of the ship: people carry the boxes in and out by hand).
	if int(v["racks"]) == 1:
		for rk: Array in hp["racks"]:
			_mark(m, lay, "box_rack_" + ("R" if float(rk[4]) > 0.0 else "L"))
			var pa := place(lay, Vector3(rk[0], FLOOR, rk[1]))
			var pb := place(lay, Vector3(rk[2], FLOOR, rk[3]))
			_box_rack(m, [pa.x, pa.z, pb.x, pb.z, rk[4]], fl)
		var za: float = place(lay, Vector3(0, FLOOR, float(hp["area"][1]))).z
		m.boxat(Vector3(hw * 2.0 - 0.6, 0.02, 0.12), Vector3(0, fl + 0.01, za + 0.2), EmpireKit.HAZARD)   # (the line between the two areas)
	# The cargo hatch's passage out through the hull (its doorway cut through the wall: _shell).
	_mark(m, lay, "cargo_hatch")
	hatch_passage(m, hatch_cut(lay))
	# The crane: rails under the ceiling, its bridge across them, the trolley and its hook.
	if int(v["crane"]) == 0:
		var cz := place(lay, Vector3(0, FLOOR, float(v["crane_position"]))).z
		_mark(m, lay, "crane")
		for sx in [-2.2, 2.2]:
			m.boxat(Vector3(0.22, 0.18, z1 - z0 - 1.0), Vector3(sx, ceil - 0.09, (z0 + z1) * 0.5), EmpireKit.STEEL)
		m.boxat(Vector3(4.9, 0.22, 0.4), Vector3(0, ceil - 0.29, cz), EmpireKit.ACCENT)
		m.boxat(Vector3(0.5, 0.3, 0.5), Vector3(0.6, ceil - 0.55, cz), EmpireKit.IRON)
		m.cyl(Vector3(0.6, ceil - 0.7, cz), Vector3(0.6, ceil - 1.0, cz), 0.02, 0.02, EmpireKit.IRON, 4, false)
		m.boxat(Vector3(0.18, 0.12, 0.06), Vector3(0.6, ceil - 1.06, cz), EmpireKit.HAZARD)
	# Hazard stripes across its floor at its ends; its banners on the fore wall.
	var hz := float(v["hazard_lines"])
	_mark(m, lay, "shell")
	if hz > 0.0:
		m.boxat(Vector3(hw * 2.0 - 0.6, 0.02, hz), Vector3(0, fl + 0.01, z0 + 0.4), EmpireKit.HAZARD)
		m.boxat(Vector3(hw * 2.0 - 0.6 - 1.5, 0.02, hz), Vector3(0.75, fl + 0.01, z1 - 0.4), EmpireKit.HAZARD)
	var bs := float(v["banner_size"])
	for sx in [-1.0, 1.0]:
		_mark(m, lay, "hold_banner_" + ("R" if sx > 0.0 else "L"))
		_banner(m, Vector3(sx * 1.6, ceil - 1.0, z0 + 0.15), Vector3(0, 0, 1), 0.55 * bs, 0.7 * bs)


## The engine room (the lower deck aft, under the lounge): the drive's reactor along its port side - a drum in its
## cradles, its rings and its core's window glowing blue, pipes up from it into the ceiling and out through the hull to
## the nacelles; the coolant's tank and the Fabricator's and the Refinery's terminals along its starboard side; the
## pipes along its ceiling, hazard lines round the reactor.
static func _engine(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var fl: float = lay["floor"]
	var r: Array = lay["rooms"][4]
	var hw: float = r[1]
	var z0: float = r[2]
	var z1: float = r[3]
	var ceil: float = r[4]
	var rk := float(v["reactor_size"])
	var pk := float(v["pipes"])
	for t in TERMINALS:
		if float(t[2].y) < DECK * 0.5 and float(t[2].z) >= float(ROOMS[4][2]):
			_mark(m, lay, str(t[0]).to_snake_case())
			_console(m, place(lay, t[2] + Vector3(0, FLOOR, 0)), signf(t[2].x), DISPLAYS.get(t[0], EmpireKit.SCR.SYSTEMS))
	# The reactor: a drum along the ship in its cradles, rings round it, its core seen through a window along it.
	var a := place(lay, Vector3(-4.0, FLOOR, 9.6))
	var b := place(lay, Vector3(-4.0, FLOOR, 16.4))
	var rr := 1.0 * rk
	var cy := fl + 0.15 + rr + 0.08
	_mark(m, lay, "reactor")
	m.cyl(Vector3(a.x, cy, a.z), Vector3(b.x, cy, b.z), rr, rr, EmpireKit.STEEL, 24)
	for e: Vector3 in [a, b]:   # (its end caps: domed, bolted rims)
		var dir := 1.0 if e == b else -1.0
		ShipKit.dome(m, Vector3(e.x, cy, e.z), rr * 0.92, EmpireKit.IRON, Vector3(0, 0, dir), 0.45, 16)
		m.cyl(Vector3(e.x, cy, e.z - dir * 0.1), Vector3(e.x, cy, e.z + dir * 0.05), rr * 1.08, rr * 1.08, EmpireKit.ACCENT, 24)
	var nr := maxi(2, int((b.z - a.z) / 1.3))
	m.tone = EmpireKit.LAMP_BLUE
	for k in nr + 1:   # (rings round it, glowing)
		var z := lerpf(a.z + 0.4, b.z - 0.4, float(k) / nr)
		m.cyl(Vector3(a.x, cy, z - 0.06), Vector3(a.x, cy, z + 0.06), rr * 1.04, rr * 1.04, EmpireKit.LAMP, 24, false)
	m.boxat(Vector3(0.08, rr * 0.5, b.z - a.z - 1.0), Vector3(a.x + rr * 0.97, cy, (a.z + b.z) * 0.5), EmpireKit.LAMP)   # (its core's window, facing the walkway)
	m.tone = 0.0
	for k in 2:   # (its cradles)
		var z := lerpf(a.z + 1.0, b.z - 1.0, float(k))
		m.boxat(Vector3(rr * 2.2, 0.6, 0.4), Vector3(a.x, fl + 0.3, z), EmpireKit.IRON)
		m.boxat(Vector3(rr * 2.3, 0.08, 0.5), Vector3(a.x, fl + 0.04, z), EmpireKit.STEEL)
	if pk > 0.0:
		_mark(m, lay, "reactor_pipes")
		for k in 3:   # (up from it into the ceiling - to the lounge's deck and the upper nacelles)
			var z := lerpf(a.z + 1.2, b.z - 1.2, k / 2.0)
			m.cyl(Vector3(a.x + 0.3, cy + rr * 0.9, z), Vector3(a.x + 0.3, ceil, z), 0.14 * pk, 0.14 * pk, EmpireKit.STEEL, 10)
			m.cyl(Vector3(a.x + 0.3, cy + rr * 0.95, z), Vector3(a.x + 0.3, cy + rr * 1.1, z), 0.2 * pk, 0.2 * pk, EmpireKit.ACCENT, 10)
		for k in 2:   # (out through the hull to the nacelles, from its aft end)
			var y := cy + (k - 0.5) * rr
			m.cyl(Vector3(b.x, y, b.z + 0.3), Vector3(-hw + 0.05, y, b.z + 0.9), 0.17 * pk, 0.17 * pk, EmpireKit.STEEL, 10)
			m.cyl(Vector3(-hw + 0.2, y, b.z + 0.9), Vector3(-hw - 0.05, y, b.z + 0.9), 0.24 * pk, 0.24 * pk, EmpireKit.IRON, 10)
		# (along the ceiling, both sides of the way through)
		for sx in [-1.6, 1.6]:
			m.cyl(Vector3(sx, ceil - 0.2, z0 + 0.3), Vector3(sx, ceil - 0.2, z1 - 0.3), 0.1 * pk, 0.1 * pk, EmpireKit.STEEL, 8)
			m.cyl(Vector3(sx + 0.3, ceil - 0.16, z0 + 0.3), Vector3(sx + 0.3, ceil - 0.16, z1 - 0.3), 0.07 * pk, 0.07 * pk, EmpireKit.ACCENT, 8)
			for k in int((z1 - z0) / 1.8):
				m.boxat(Vector3(0.6, 0.06, 0.08), Vector3(sx + 0.15, ceil - 0.05, z0 + 0.9 + k * 1.8), EmpireKit.IRON)
	# The coolant's tank between the terminals; gauges on it.
	var tk := place(lay, Vector3(4.8, FLOOR, 12.8))
	_mark(m, lay, "coolant_tank")
	m.cyl(tk, tk + Vector3(0, ceil - fl - 0.05, 0), 0.55, 0.55, EmpireKit.STEEL, 16)
	m.tone = EmpireKit.LAMP_BLUE
	m.cyl(tk + Vector3(0, 0.8, 0), tk + Vector3(0, 1.7, 0), 0.57, 0.57, EmpireKit.LAMP, 16, false)
	m.tone = 0.0
	for k in 3:
		m.cyl(tk + Vector3(0, 0.3 + k * 0.7, 0), tk + Vector3(0, 0.36 + k * 0.7, 0), 0.6, 0.6, EmpireKit.ACCENT, 16, false)
	# Hazard lines round the reactor; a grating down the way through.
	_mark(m, lay, "shell")
	m.boxat(Vector3(0.14, 0.02, b.z - a.z + 0.6), Vector3(a.x + rr + 0.5, fl + 0.01, (a.z + b.z) * 0.5), EmpireKit.HAZARD)
	for k in int((z1 - z0) / 0.5):
		m.boxat(Vector3(1.6, 0.015, 0.05), Vector3(0.6, fl + 0.008, z0 + 0.25 + k * 0.5), EmpireKit.IRON)


## The boarding bay: the wall across from the engine room with its doorway (the inner door's leaves:
## CosmosShipInterior slides them), its frame and hazard sill, a warning light over each door, the
## controls beside the inner one; suit lockers along one wall (helmets over them), a bench and packs
## along the other, handrails.
static func _lock(m: EmpireKit.Mesher, lay: Dictionary) -> void:
	var v: Dictionary = lay["v"]
	var fl: float = lay["floor"]
	var aft: Array = (lay["rooms"] as Array).back()
	var z: float = lay["lock"][0]
	var dw: float = lay["lock"][1]
	var hw: float = aft[1]
	var ceil: float = aft[4]
	var top: float = fl + float(lay["lock"][2])
	_mark(m, lay, "bulkhead")
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(hw - dw, ceil - fl, 0.2), Vector3(sx * (hw + dw) * 0.5, (ceil + fl) * 0.5, z), EmpireKit.MAIN)
		m.boxat(Vector3(0.16, top - fl, 0.34), Vector3(sx * (dw + 0.08), (top + fl) * 0.5, z), EmpireKit.STEEL)
		m.boxat(Vector3(0.05, top - fl - 0.3, 0.05), Vector3(sx * (dw + 0.08), (top + fl) * 0.5, z + 0.19), EmpireKit.LAMP)
	m.boxat(Vector3(dw * 2.0, ceil - top, 0.2), Vector3(0, (ceil + top) * 0.5, z), EmpireKit.MAIN)
	m.boxat(Vector3(dw * 2.0 + 0.32, 0.16, 0.34), Vector3(0, top + 0.08, z), EmpireKit.STEEL)
	m.boxat(Vector3(dw * 2.0, 0.02, 0.5), Vector3(0, fl + 0.011, z), EmpireKit.HAZARD)
	m.tone = EmpireKit.LAMP_RED
	for lz in [z + 0.24, float(aft[3]) - 0.5]:
		_mark(m, lay, "warning_light_inner" if lz < z + 1.0 else "warning_light_outer")
		ShipKit._box_col(m, Vector3(0.7, 0.12, 0.12), Transform3D(Basis.IDENTITY, Vector3(0, top + 0.26 if lz < z + 1.0 else ceil - 0.08, lz)), m._c(EmpireKit.LAMP, 0.5))
	m.tone = 0.0
	# (the inner door's controls)
	_mark(m, lay, "door_controls")
	m.boxat(Vector3(0.36, 0.5, 0.08), Vector3(dw + 0.62, fl + 1.35, z + 0.14), EmpireKit.IRON)
	m.panel(Vector3(dw + 0.62, fl + 1.4, z + 0.185), Vector3(-0.14, 0, 0), Vector3(0, -0.15, 0), EmpireKit.SCREEN, Vector3(0, 0, 1), EmpireKit.scr(EmpireKit.SCR.RADAR))
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.07, 0.07, 0.03), Vector3(dw + 0.62, fl + 1.16, z + 0.19), EmpireKit.LAMP)
	m.tone = 0.0
	# Suit lockers along the left wall, helmets on the shelf over them.
	var b0: Array = BLOCKS[0] if bool(lay["same"]) else [-hw, z + 0.7, -hw + 0.54, float(aft[3]) - 0.5]
	var lp := float(v["locker_pitch"])
	var n := int((float(b0[3]) - float(b0[1])) / lp)
	var lw := 0.6 + (lp - 0.64)
	for i in n:
		var lz := float(b0[1]) + (i + 0.5) * lp
		var x := -(hw - 0.27)
		_mark(m, lay, "lockers")
		m.boxat(Vector3(0.5, 2.0, lw), Vector3(x, fl + 1.0, lz), EmpireKit.STEEL)
		m.boxat(Vector3(0.02, 1.8, 0.52 + (lp - 0.64)), Vector3(x + 0.255, fl + 1.0, lz), EmpireKit.MAIN)
		m.boxat(Vector3(0.025, 0.12, 0.52 + (lp - 0.64)), Vector3(x + 0.26, fl + 1.5, lz), EmpireKit.ACCENT)
		m.boxat(Vector3(0.03, 0.22, 0.04), Vector3(x + 0.27, fl + 1.05, lz + 0.19), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_GREEN if i % 3 != 1 else EmpireKit.LAMP_RED
		m.boxat(Vector3(0.02, 0.04, 0.04), Vector3(x + 0.27, fl + 1.78, lz - 0.19), EmpireKit.LAMP)
		m.tone = 0.0
		if int(v["helmets"]) == 0:
			_mark(m, lay, "helmet%d" % i)
			ShipKit.dome(m, Vector3(x, fl + 2.02, lz), 0.18, EmpireKit.LEATHER if i % 2 == 0 else EmpireKit.STEEL, Vector3.UP, 1.0, 8)
	# A bench along the right wall, packs under it; a rail over it.
	var b1: Array = BLOCKS[1] if bool(lay["same"]) else [hw - 0.5, z + 0.9, hw, float(aft[3]) - 0.9]
	var bk := float(v["bench_size"])
	var bl := (float(b1[3]) - float(b1[1])) * bk
	var bz := (float(b1[1]) + float(b1[3])) * 0.5
	var bx := hw - 0.27
	_mark(m, lay, "bench")
	m.boxat(Vector3(0.46, 0.08, bl), Vector3(bx, fl + 0.44, bz), EmpireKit.STEEL)
	m.boxat(Vector3(0.42, 0.08, bl - 0.06), Vector3(bx, fl + 0.51, bz), EmpireKit.LEATHER)
	for e in [-1.0, 1.0]:
		m.boxat(Vector3(0.42, 0.42, 0.06), Vector3(bx, fl + 0.21, bz + e * (bl * 0.5 - 0.08)), EmpireKit.STEEL)
	_mark(m, lay, "pack0")
	m.boxat(Vector3(0.3, 0.26, 0.42), Vector3(bx, fl + 0.13, bz - bl * 0.2), EmpireKit.CLOTH)
	_mark(m, lay, "pack1")
	m.boxat(Vector3(0.3, 0.22, 0.36), Vector3(bx, fl + 0.11, bz + bl * 0.22), EmpireKit.LEATHER)
	_mark(m, lay, "handrail")
	m.cyl(Vector3(hw - 0.08, fl + 1.3, float(b1[1])), Vector3(hw - 0.08, fl + 1.3, float(b1[3])), 0.025, 0.025, EmpireKit.STEEL, 6)


## One leaf of the boarding bay's inner door (its inner edge at x 0, along +x): steel, a band of the accent,
## a window, a handle, a hazard edge. `w`: the doorway's half width, `ht` its height.
static func _leaf_mesh(w: float = LOCK[1], ht: float = LOCK[2]) -> ArrayMesh:
	return SEC.cached("sil_leaf|%s" % [[w, ht]], func() -> Mesh: return _leaf_mesh_made(w, ht)) as ArrayMesh


static func _leaf_mesh_made(w: float = LOCK[1], ht: float = LOCK[2]) -> ArrayMesh:
	var m := SEC.mesher("leaf")
	m.boxat(Vector3(w, ht, 0.08), Vector3(w * 0.5, ht * 0.5, 0), EmpireKit.STEEL)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(w - 0.14, ht * 0.14, 0.012), Vector3(w * 0.5, ht * 0.3, sz * 0.045), EmpireKit.ACCENT)
		m.boxat(Vector3(w * 0.5, ht * 0.16, 0.012), Vector3(w * 0.45, ht * 0.66, sz * 0.045), EmpireKit.LAMP)
		m.boxat(Vector3(0.06, 0.34, 0.06), Vector3(0.14, ht * 0.48, sz * 0.055), EmpireKit.IRON)
	m.boxat(Vector3(0.04, ht, 0.1), Vector3(0.02, ht * 0.5, 0), EmpireKit.HAZARD)
	return m.commit()


## The door's first part (its length the opening's height): `hw` half wide, `l` long, along +z from its hinge.
static func _door_mesh(hw: float, l: float) -> ArrayMesh:
	return SEC.cached("sil_door|%s" % [[hw, l]], func() -> Mesh: return _door_mesh_made(hw, l)) as ArrayMesh


static func _door_mesh_made(hw: float, l: float) -> ArrayMesh:
	var m := SEC.mesher("door")
	var t := DOOR_T
	m.box(Vector3(hw * 2.0, t, l), Transform3D(Basis.IDENTITY, Vector3(0, -t * 0.5, l * 0.5)), EmpireKit.STEEL)
	# (its outside - the hull's when shut: cream, a red band, the frame's ribs)
	m.panel(Vector3(0, -t - 0.01, l * 0.5), Vector3(hw - 0.05, 0, 0), Vector3(0, 0, l * 0.5 - 0.05), EmpireKit.MAIN, Vector3.DOWN)
	m.panel(Vector3(0, -t - 0.02, l * 0.62), Vector3(hw - 0.05, 0, 0), Vector3(0, 0, 0.32), EmpireKit.ACCENT, Vector3.DOWN)
	for z in [0.35, l - 0.35]:
		m.box(Vector3(hw * 2.0 - 0.2, 0.08, 0.16), Transform3D(Basis.IDENTITY, Vector3(0, -t - 0.04, z)), EmpireKit.IRON)
	# (its inside - the deck down: hazard edges, treads, lamps along it)
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.35, 0.03, l - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.2), 0.015, l * 0.5)), EmpireKit.HAZARD)
		m.box(Vector3(0.08, 0.06, l - 0.4), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.42), 0.03, l * 0.5)), EmpireKit.LAMP)
	for k in int(l / 0.45):
		m.box(Vector3(hw * 2.0 - 1.0, 0.03, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0.3 + k * 0.45)), EmpireKit.IRON)
	return m.commit()


## The second part: a steel plank, treads, lamps; along +z from its back end.
static func _plank_mesh(hw: float, l: float) -> ArrayMesh:
	return SEC.cached("sil_plank|%s" % [[hw, l]], func() -> Mesh: return _plank_mesh_made(hw, l)) as ArrayMesh


static func _plank_mesh_made(hw: float, l: float) -> ArrayMesh:
	var m := SEC.mesher("door")
	m.box(Vector3(hw * 2.0, 0.16, l), Transform3D(Basis.IDENTITY, Vector3(0, -0.08, l * 0.5)), EmpireKit.STEEL)
	for sx in [-1.0, 1.0]:
		m.box(Vector3(0.3, 0.03, l - 0.1), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.18), 0.015, l * 0.5)), EmpireKit.HAZARD)
		m.box(Vector3(0.07, 0.05, 0.5), Transform3D(Basis.IDENTITY, Vector3(sx * (hw - 0.4), 0.025, l - 0.35)), EmpireKit.LAMP)
	for k in int(l / 0.45):
		m.box(Vector3(hw * 2.0 - 0.9, 0.03, 0.06), Transform3D(Basis.IDENTITY, Vector3(0, 0.015, 0.25 + k * 0.45)), EmpireKit.IRON)
	return m.commit()


## How long the second part is (with the door, the ramp's whole length; a little overlap). `lay`: layout's
## (none: the game's).
static func _ext_len(lay := {}) -> float:
	if lay.is_empty():
		var aft: Array = ROOMS[ROOMS.size() - 1]
		return RAMP[2] - (float(aft[4]) - FLOOR) + 0.3
	return float(lay["ramp"][2]) - (float((lay["rooms"] as Array).back()[4]) - float(lay["floor"])) + 0.3

