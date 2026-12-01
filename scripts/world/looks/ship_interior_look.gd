class_name ShipInteriorLook
extends RefCounted
## Your ship's insides (CosmosShipInterior walks them, lights them, swings the door): their
## layout - the rooms the walker's deck is made of, the captain's seat, the terminals, the
## tail's door and its ramp - and their models (ECurve objects, edited in Morpheas; baked once
## from the old build code - on 2026-12-01): art/models/interiors/ship.glb - the
## bridge in the nose (the captain's throne on its lit dais, the crew's seats at the consoles
## under the windows, the bull's banners, the star map's pedestal), through an arch the quarters
## (a bed, a couch, shelves, a rug), the loading bay (a crane, lamps along the deck), in the
## Minoan way (EmpireKit's "inside" material); ship_door.glb - the tail's door (its outside
## the hull's paint, its inside the ramp's first part) and ship_ramp.glb - the ramp's second
## part, sliding out of it (the hull's material).

const FLOOR := -1.4
const CEIL := 2.0
## The rooms: [name, x half width, z from, z to, ceiling] (ship space: -z is the nose).
const ROOMS := [["bridge", 5.2, -20.0, -9.0, 2.4], ["quarters", 3.8, -9.0, 2.0, 2.0],
	["hold", 5.4, 2.0, 18.0, 2.8], ["aft", 3.4, 18.0, 22.4, 2.0]]
const RAMP := [3.0, 22.4, 6.6]           # half width, its hinge's z (the tail's door), its length
const DOOR_T := 0.26                     # the door's thickness
const SEAT := Vector3(0, FLOOR, -14.0)
## [label, what it opens - an Automaton tab (int) or a device of the ship's own ("refinery", "fabricator": DeviceMenu), position]
const TERMINALS := [["Fabricator", "fabricator", Vector3(4.5, 0, -17.2)], ["Star Map", 2, Vector3(3.3, 0, -11.2)],
	["Inventory", 0, Vector3(-4.7, 0, 6.0)], ["Refinery", "refinery", Vector3(4.7, 0, 6.0)]]
const HOLO := Vector3(3.3, FLOOR, -11.2)   # (the star map's globe, on its pedestal)

## The models: the rooms, the door (along +z from its hinge), the ramp's second part (along +z from its back end).
const MODEL := InteriorModels.DIR + "ship.glb"
const DOOR_MODEL := InteriorModels.DIR + "ship_door.glb"
const RAMP_MODEL := InteriorModels.DIR + "ship_ramp.glb"
const MODELS := [MODEL, DOOR_MODEL, RAMP_MODEL]


## How long the ramp's second part is (with the door, the ramp's whole length; a little overlap).
static func ext_len() -> float:
	var aft: Array = ROOMS[ROOMS.size() - 1]
	return RAMP[2] - (float(aft[4]) - FLOOR) + 0.3
