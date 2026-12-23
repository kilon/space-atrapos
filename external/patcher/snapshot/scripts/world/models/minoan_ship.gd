class_name MinoanShip
extends RefCounted
## Your ship, a Minoan armoured hauler (~58 m long, two decks inside), built with the ships' kit (ShipKit): a long smooth hull
## under raised armour plates (cream, worn, red bands), the bridge's windows wrapped over its nose, a raised
## spine with its masts and a radar, four engine nacelles at the back (two a side, stacked) on pylons, the
## triskelion on its flanks, lamps and lit windows in rows along it, running lights, cargo pods under the
## belly, the tail a doorway (the door and its ramp: CosmosShipInterior's) - and three landing legs that
## swing out of their bays (its moving parts: ShipRig poses them). Built as data (`build` - a worker's).
## Its properties (PROPS, PARTS - Morpheas's Properties tab) shape it; their defaults are the ship as the game makes
## it. Its insides (ShipInteriorLook) share them: what the rooms need of the hull (Insides) grows it, and the rooms
## follow the hull as it's shaped (fit).

## The hull's envelope: [z, half width, top, bottom, chamfer] (ship space, metres, -z the nose) - the rooms
## inside are laid out within it (CosmosShipInterior; the skin rounds its corners a little outside it).
## Two decks inside (ShipInteriorLook): the engine room and the hold on the lower, level with the tail's doorway's sill;
## the bridge, the quarters and the lounge a storey (ShipInteriorLook.DECK) over it - the hull a storey taller for them.
## Its flanks, back and belly bowed since 2026-12-23 (a rounder section, SQUARE, drawn out 7 % so the squarer old one -
## what the rooms are laid out in - still fits inside it).
const HULL := [[-28.0, 1.94, 1.29, -1.29, 0.6], [-25.5, 5.16, 4.24, -2.64, 1.4], [-21.0, 7.31, 6.75, -3.35, 1.9],
	[-12.0, 7.96, 7.48, -3.48, 1.6], [4.0, 8.17, 7.59, -3.59, 1.6], [16.0, 7.74, 7.38, -3.38, 1.6], [22.4, 6.39, 6.54, -2.94, 1.6]]
const SQUARE := 3.2               # (its section's squareness: 2 an ellipse, 4.8 as it was; the stern's a little squarer)
const SQUARE_STERN := 3.8
## The spine: a long drop on its back, fullest over the hold, drawn out to nothing fore and aft.
const SPINE := [[-15.0, 0.5, 7.7, 6.6, 0.4], [-12.0, 2.1, 8.6, 6.4, 1.0], [-6.0, 3.3, 9.4, 6.4, 1.0], [1.0, 3.5, 9.6, 6.4, 1.0], [8.0, 3.0, 9.1, 6.4, 1.0],
	[14.0, 1.9, 8.2, 6.4, 0.8], [19.0, 0.4, 7.2, 6.4, 0.4]]
## The nacelles' middles (x, y): two a side.
const NACELLES := [Vector2(-10.1, -0.4), Vector2(10.1, -0.4), Vector2(-9.7, 5.6), Vector2(9.7, 5.6)]
const NACELLE_R := 2.5
const NOZZLE_Z := 29.2
const LENGTH := 58.0                     # (nose to nozzles)
const S := 29.0                          # (its half length: the kit's measure)
const GROUND := -4.4                     # the ground under it, landed (CosmosShip.GEAR)
## Its legs: [x, z] (one under the nose, a pair aft).
const LEGS := [[0.0, -18.0], [-5.5, 13.0], [5.5, 13.0]]
static var _entry := {}
const ARMOUR := "res://scripts/world/models/ship_armour.gd"   # (the armour's pieces: shell, bay, lightbar, cowl)
const EMBLEM_Z := 1.0             # the flanks' emblems (z) - between the cargo hatch and the engines' casings, under the shoulders
const COWL_Z := 3.6               # the engines' casings' spikes (z)
## The tail's door (x half width, y from, y to) - the inside's aft room.
const DOOR := [3.4, -1.4, 2.0]
const CARGO := -7.0               # the cargo hatch's middle (z) in the starboard flank, into the hold (its sill the hold's floor)
## The lounge's windows down both flanks (ShipKit's "ports"): [z from, z to (as drawn), y from, y to over the upper deck's
## floor] - glass in the hull there, the lounge's view out (ShipInteriorLook cuts its walls to them).
const LOUNGE_PORTS := [9.8, 13.6, 0.8, 2.5]
## The masts on the spine: [z, length, radius, flash]; the cargo pods under the belly: [z, length, width].
const MASTS := [[-3.0, 4.2, 0.12, 0.2], [-1.2, 2.8, 0.1, 0.0], [0.8, 2.0, 0.09, 0.0]]
const PODS := [[-15.0, 9.0, 6.4], [-2.0, 10.0, 7.6], [11.0, 9.0, 6.8]]

## The whole ship's properties (AssetProps): what the rooms inside need of the hull (its insides - ShipInteriorLook -
## share them), its paint, its lights. Each default is the ship as the game makes it.
const PROPS := [
	["Insides", [
		["door_width", 1.0, 0.6, 1.4, "The tail's doorway's width (x its own): the door, its ramp and the boarding bay inside with it."],
		["door_height", 1.0, 0.7, 1.3, "The tail's doorway's height (x its own): the boarding bay's ceiling with it."],
		["sill_height", 0.0, -0.4, 0.8, "The deck raised (over 0) or lowered (m): the doorway's sill and every floor inside."],
		["headroom", 0.0, 0.0, 2.0, "Room over the deck (m): the hull taller to give it - the rooms inside taller with it."],
		["beam", 0.0, 0.0, 3.0, "Room across the deck (m): the hull wider to give it - the rooms inside wider with it."],
	]],
	["Whole ship", [
		["paint_scheme", 0, ["the empire's own", "plain", "banded", "dark"], "Its paint: the empire's, plain cream, banded, or dark."],
		["mirror_gap", 0.0, 0.0, 0.5, "The nacelles either side moved out from the middle (x its length)."],
	]],
	["Lights", [
		["running_lights", 0, ["the design's own", "none"], "The running lights and lamps all over it, or none."],
		["light_size", 1.0, 0.3, 3.0, "Every lamp on it: the running lights, the beacons (x their own)."],
	]],
]

## Its parts (AssetParts): [kind, label, the Parts browser's category, its own properties, its entities]. Each entity is
## a part of its own ("engines#0", "fittings#leg1"...).
const PARTS := [
	["hull", "Hull", "Ship hulls", [
		["Frame", [
			["frame_width", 1.0, 0.5, 2.0, "The hull's width (x its own)."],
			["frame_height", 1.0, 0.5, 2.0, "The hull's height (x its own)."],
			["nose_length", 1.0, 0.6, 1.6, "How far forward the nose reaches (x its own): the bridge and all along it with it."],
			["tail_length", 1.0, 0.6, 1.4, "How far back the tail reaches (x its own): the hold, the door and the nacelles with it."],
			["nose_taper", 1.0, 0.3, 2.0, "The nose narrower (under 1) or blunter (over 1) towards its tip."],
			["tail_taper", 1.0, 0.3, 2.0, "The tail narrower (under 1) or fuller (over 1) towards the stern."],
			["belly_depth", 1.0, 0.5, 2.0, "How deep the belly hangs under the hull's middle line (x its own)."],
			["spine_lift", 0.0, -0.05, 0.05, "The hull's middle line raised or lowered (as much of its half length): fuller above or below."],
			["top_squareness", 1.0, 0.5, 2.0, "The upper half rounder (under 1) or squarer (over 1)."],
			["keel_squareness", 1.0, 0.5, 2.0, "The lower half rounder (under 1) or squarer (over 1)."],
		]],
		["Paint", [
			["fore_band", 1.0, 0.0, 3.0, "The red band round the hull behind the bridge (x its width; 0 none)."],
			["aft_band", 1.0, 0.0, 3.0, "The red band round the hull before the tail (x its width; 0 none)."],
			["gold_line", 1.0, 0.0, 4.0, "The gold line round the hull behind the windows (x its width; 0 none)."],
			["nose_paint", 0, ["red cheeks", "cream", "red"], "The nose under the windows: red cheeks over cream, all cream, or all red."],
			["keel_paint", 0.43, 0.25, 0.5, "How far up round the hull from its keel the iron paint of its belly reaches (lower: more iron)."],
		]],
	]],
	["plating", "Armour plates", "Ship armour", [
		["Plates", [
			["plate_columns", 1.0, 0.4, 2.5, "How many armour plates along the hull (x its own)."],
			["plate_gap", 1.0, 0.0, 4.0, "The seams between the plates (x their own)."],
			["plate_lift", 0.1, 0.0, 0.4, "How far the plates stand off the hull (m)."],
			["plate_pattern", 7, 0, 99, "Which plates are left off and which are red: another number, another pattern."],
			["bare_plates", 0.22, 0.0, 0.9, "How many plates are missing, the bare hull showing (a share of them)."],
			["red_plates", 0.18, 0.0, 1.0, "How many of the plates are red (a share of them)."],
			["plate_drop", 0.0, -0.06, 0.06, "Every row of plates moved up (under 0) or down round the hull."],
		]],
		["Rows", [
			["belt_plates", 7, 0, 16, "The plates in the lowest row along each flank (0 none)."],
			["belt_fore", -10.0, -20.0, 0.0, "Where the lowest row of plates begins, towards the nose (m along the ship)."],
			["flank_plates", 8, 0, 16, "The plates in the row along each flank, round the emblem (0 none)."],
			["flank_fore", -9.6, -20.0, 0.0, "Where the flank's row of plates begins, towards the nose (m along the ship)."],
			["shoulder_plates", 12, 0, 24, "The plates in the long row low on each side, nose to tail (0 none)."],
			["shoulder_fore", -20.0, -26.0, -6.0, "Where the long low row of plates begins, towards the nose (m along the ship)."],
			["shoulder_aft", 21.6, 10.0, 22.0, "Where the long low row of plates ends, towards the tail (m along the ship)."],
			["stern_plates", 2, 0, 6, "The plates along the stern's block on each side (0 none)."],
			["stern_rows", 2, 1, 4, "The rows of plates in the stern's block, one over the other."],
		]],
	], ["belt", "flank", "shoulder", "stern"]],
	["armour", "Outer armour", "Ship armour", [
		["Outer armour", [
			["shoulder_width", 1.0, 0.0, 1.6, "How far the armoured shoulders stand out of the flanks (x their own; 0 none)."],
			["chin_length", 1.0, 0.0, 1.3, "The armoured prongs either side of the nose (x their length; 0 none)."],
			["cowl_size", 1.0, 0.0, 1.3, "The engines' armoured casings (x their own; 0 none: the bare engines)."],
			["back_armour", 1.0, 0.0, 2.0, "How thick the armour down its back is (x its own; 0 none)."],
			["bay_lights", 2, 0, 4, "The lit bars in each machinery bay."],
		]],
	], ["shoulder", "chin", "cowl", "back", "bay", "light"]],
	["cockpit", "Bridge windows", "Ship cockpits", [
		["Glass", [
			["cockpit_type", 0, ["the design's own", "long", "wide", "bubble", "armoured"], "The bridge's glass: its shape, or none (armoured)."],
			["window_reach", 1.0, 0.5, 1.4, "How far back over the nose the windows reach (x their own): the bridge's open, glazed front with them."],
			["window_wrap", 7, 2, 12, "How far round the nose the windows wrap (steps round the hull, either side of its top): 7 - down to the flanks' middle (the upper deck's bridge: its sill); 9 - below it (the view down and out to the sides)."],
			["brow", 0.0, 0.0, 1.5, "A steel brow over the windows' back edge (m long; 0 none)."],
		]],
		["Frame", [
			["rib_count", 3, 0, 8, "The ribs across the windows."],
			["band_width", 1.0, 0.3, 3.0, "How wide the ribs across the windows are (x their own)."],
			["rib_depth", 0.07, 0.0, 0.3, "How far the ribs stand off the glass (m)."],
			["rib_zone", 0, ["steel", "gold", "iron", "red"], "The window frame's metal or paint."],
			["frame_strips", 1, 0, 7, "The ribs along the windows, nose to back, either side - from the glass's lower edge up (1: along its edge only, the view clear)."],
			["strip_width", 1.0, 0.3, 3.0, "How wide the ribs along the windows (and the rows of lamps along the hull) are (x their own)."],
			["strip_depth", 0.07, 0.0, 0.3, "How far the ribs along the windows stand off the glass (m)."],
		]],
		["Side windows", [
			["bridge_window_pitch", 2.0, 0.8, 4.0, "How far apart the bridge's lit side windows are (m)."],
			["bridge_window_length", 1.4, 0.4, 3.0, "How long each of the bridge's side windows is (m)."],
			["bridge_window_height", 0.5, 0.2, 1.2, "How tall each of the bridge's side windows is (m)."],
			["bridge_window_level", 4.6, 2.0, 6.0, "How high on the flanks the bridge's side windows are (m)."],
			["bridge_window_aft", -9.4, -14.0, -6.0, "Where the bridge's side windows end, aft (m along the ship)."],
		]],
	], ["frame", "glass", "windows"]],
	["spine", "Spine", "Ship spines", [
		["Shape", [
			["spine_width", 1.0, 0.4, 2.0, "The raised spine's width (x its own)."],
			["spine_height", 1.0, 0.4, 2.5, "How high the spine stands (x its own)."],
			["spine_length", 1.0, 0.4, 1.4, "The spine's length (x its own)."],
			["spine_shift", 0.0, -8.0, 6.0, "The spine moved forward (under 0) or back (m)."],
			["spine_fore_width", 1.0, 0.3, 3.0, "The spine's front narrower or blunter (x its own)."],
			["spine_aft_width", 1.0, 0.3, 2.0, "The spine's back narrower or fuller (x its own)."],
			["spine_squareness", 2.5, 1.5, 8.0, "Its upper half rounder (low) or squarer (high)."],
			["spine_rounding", 8.0, 2.0, 12.0, "Its lower half rounder (low) or squarer (high), where it meets the hull."],
		]],
		["Paint and lights", [
			["spine_trim", 0.4, 0.25, 0.5, "How far down its flanks the spine is cream before its iron trim (round it: 0.25 .. 0.5)."],
			["spine_band", 1.0, 0.0, 2.0, "The red band along its middle (x its length; 0 none)."],
			["spine_windows", 2.4, 1.0, 5.0, "How far apart its lit windows are (m)."],
			["spine_window_size", 1.0, 0.3, 2.0, "Its windows' size (x their own)."],
			["spine_window_level", 0.0, -1.2, 1.0, "Its windows higher or lower (m)."],
			["spine_lamps", 7, 0, 16, "The lamps in a row along each of its flanks."],
			["spine_lamp_size", 1.0, 0.3, 3.0, "Its lamps' width (x their own)."],
		]],
	], ["body", "windows", "lamps"]],
	["rigging", "Rigging", "Ship rigging", [
		["Masts", [
			["mast_count", 3, 0, 6, "The masts on the spine."],
			["mast_height", 1.0, 0.3, 2.5, "How tall the masts are (x their own)."],
			["mast_lean", 0.0, -0.8, 0.8, "The masts leaning back (over 0) or forward."],
			["mast_thickness", 1.0, 0.4, 3.0, "How thick the masts are (x their own)."],
			["mast_spacing", 1.0, 0.4, 3.0, "How far apart the masts stand (x their own)."],
			["mast_side", 0.6, -1.5, 1.5, "How far to the side of the spine's middle the masts stand (m)."],
		]],
		["Radar and dome", [
			["radar_size", 1.0, 0.0, 2.5, "The turning radar's size (x its own; 0 none)."],
			["radar_shift", 0.0, -12.0, 8.0, "The radar moved forward (under 0) or back along the spine (m)."],
			["radar_height", 1.0, 0.0, 4.0, "How high the radar's post lifts it (x its own)."],
			["dome_size", 1.0, 0.0, 3.0, "The sensor dome on its plinth (x its own; 0 none)."],
			["dome_shift", 0.0, -8.0, 14.0, "The dome moved forward (under 0) or back along the spine (m)."],
			["plinth_size", 1.0, 0.0, 2.5, "The equipment housing under the radar (x its own; 0 none)."],
			["plinth_shift", 0.0, -12.0, 8.0, "The housing moved forward (under 0) or back along the spine (m)."],
			["beacon_size", 1.0, 0.0, 4.0, "The white beacon at the spine's back (x its own; 0 none)."],
			["beacon_shift", 0.0, -20.0, 3.0, "The beacon moved forward (under 0) or back along the spine (m)."],
		]],
	], ["mast", "radar", "plinth", "dome", "beacon"]],
	["engines", "Nacelles", "Ship engines", [
		["Engine", [
			["engine_size", 1.0, 0.5, 2.0, "The nacelles' girth (x their own)."],
			["engine_length", 1.0, 0.5, 1.5, "The nacelles' length forward of their nozzles (x their own)."],
			["engine_sides", 20, 6, 32, "The sides round each nacelle: smooth, or faceted."],
			["intake_size", 1.0, 0.3, 1.4, "The intakes at their fronts (x their own)."],
			["cowl_bulge", 1.0, 0.8, 1.4, "How full the cowls are (x their own)."],
			["hoop_size", 1.0, 0.0, 3.0, "The gold hoops round them (x their own)."],
			["engine_lamps", 1.0, 0.0, 3.0, "The lit strip along each nacelle's outer side (x its length; 0 none)."],
		]],
		["Nozzle", [
			["nozzle_flare", 1.0, 0.6, 1.5, "How wide the nozzles open (x their own)."],
			["throat_size", 1.0, 0.3, 2.0, "The lit throats (x their own)."],
			["nozzle_petals", 10, 4, 20, "The plates round each nozzle's rim."],
			["petal_length", 1.0, 0.3, 2.5, "How long the nozzles' plates are (x their own)."],
			["petal_angle", 0.12, -0.3, 0.6, "How far the nozzles' plates splay out (rad)."],
		]],
		["Fins, pylons and place", [
			["extra_fins", 0, 0, 8, "Radiator fins added round each nacelle."],
			["fin_length", 1.0, 0.3, 3.0, "The radiator fins' length (x their own)."],
			["fin_height", 1.0, 0.3, 3.0, "The radiator fins' height (x their own)."],
			["pylon_chord", 1.0, 0.3, 2.0, "How long the pylons holding the nacelles are, front to back (x their own)."],
			["pylon_thickness", 1.0, 0.3, 2.5, "How thick the pylons are (x their own)."],
			["engine_spread", 0.0, -0.3, 0.8, "The nacelles moved out (over 0) or in, as much of where they are."],
			["engine_lift", 0.0, -0.1, 0.1, "The nacelles moved up or down, as much of the half length."],
			["engine_shift", 0.0, -0.2, 0.2, "The nacelles moved forward (under 0) or back, as much of the half length."],
		]],
	], ["0", "1", "2", "3", "pylon", "fin", "lamp"]],
	["emblem", "Emblems", "Ship emblems", [
		["Emblem", [
			["emblem_size", 1.0, 0.0, 2.5, "The emblems' size (x their own; 0 none)."],
			["emblem_flank_size", 1.0, 0.0, 3.0, "The emblems on its flanks (x their own; 0 none)."],
			["emblem_back", 0, ["none", "one on its back"], "An emblem on its back too, behind the spine."],
			["emblem_sides", 32, 3, 48, "The emblem's sides: a disc, or a polygon."],
			["emblem_depth", 0.06, 0.0, 0.4, "How far the emblem stands off the hull (m)."],
			["emblem_tilt", 0.0, -0.8, 0.8, "The emblems tilted forward or back (rad)."],
		]],
		["Rim", [
			["emblem_rim", 1.0, 0.0, 4.0, "How wide the rim round each emblem is (x its own)."],
			["rim_height", 1.0, 0.0, 4.0, "How far the rim stands off the hull (x its own)."],
			["rim_sides", 28, 3, 48, "The rim's sides: round, or a polygon."],
			["rim_zone", 0, ["the design's own", "gold", "steel", "iron", "accent"], "The rim's metal or paint."],
			["emblem_sink", 1.0, 0.0, 3.0, "How deep each emblem's base sinks into the hull (x its own)."],
		]],
		["Placing", [
			["emblem_shift", 0.0, -0.3, 0.3, "The emblems moved forward (under 0) or back (over 0), as much of the half length."],
			["emblem_side_position", 0.0, -0.15, 0.15, "The flanks' emblems moved up (under 0) or down round the hull."],
			["emblem_pairs", 0, 0, 3, "More emblems in a row behind each."],
			["emblem_clear", 3.4, 0.0, 8.0, "How far round each flank's emblem the armour plates are left off (m)."],
		]],
	], ["R", "L", "top"]],
	["fittings", "Fittings", "Ship fittings", [
		["Gear", [
			["leg_size", 1.0, 0.5, 2.0, "The landing legs' size (x their own)."],
			["bay_size", 1.0, 0.5, 2.0, "The legs' bays and doors (x their own)."],
			["stance", 0.0, -0.5, 1.5, "How high it stands on its legs (m more)."],
			["leg_spread", 1.0, 0.5, 1.4, "The aft legs further out to the sides (x where they are)."],
			["leg_reach", 1.0, 0.6, 1.3, "The legs further apart, nose to tail (x where they are)."],
		]],
		["Thrusters, vents and hatches", [
			["thruster_size", 1.0, 0.3, 2.5, "The manoeuvring thrusters' size (x their own)."],
			["vent_size", 1.0, 0.3, 2.5, "The vents' size (x their own)."],
			["hatch_size", 1.0, 0.3, 2.5, "The hatches' size (x their own)."],
		]],
		["Lamps and windows", [
			["lamp_spacing", 1.0, 0.4, 3.0, "How far apart the lamps along its flanks are (x their own)."],
			["lamp_height", 0.0, -0.1, 0.1, "The flanks' lamps higher (under 0) or lower (over 0) round the hull."],
			["quarter_window_pitch", 2.4, 1.0, 5.0, "How far apart the quarters' lit windows along the flanks are (m)."],
			["quarter_window_size", 1.0, 0.3, 2.0, "The quarters' windows (x their own)."],
			["nav_light_size", 1.0, 0.0, 3.0, "The red and green running lights on its flanks (x their own; 0 none)."],
			["belly_light", 1.0, 0.0, 3.0, "The red beacon under the belly (x its own; 0 none)."],
		]],
		["Doorway", [
			["door_frame", 1.0, 0.3, 3.0, "How heavy the tail's door frame is (x its own)."],
			["door_lamps", 1.0, 0.0, 3.0, "The lamps up the door frame's sides (x their own; 0 none)."],
			["tail_beacon", 1.0, 0.0, 3.0, "The red light over the tail's door (x its own; 0 none)."],
		]],
	], ["leg", "thruster", "vent", "hatch", "lamps", "windows", "navlight", "beacon", "door", "door_lamp", "tail_beacon"]],
	["pods", "Cargo pods", "Ship cargo", [
		["Pods", [
			["pod_count", 3, 0, 6, "The cargo pods under the belly."],
			["pod_length", 1.0, 0.4, 2.0, "The pods' length (x their own)."],
			["pod_width", 1.0, 0.4, 1.6, "The pods' width (x their own)."],
			["pod_height", 1.0, 0.4, 3.0, "How deep the pods are (x their own)."],
			["pod_vary", 1.0, 0.0, 3.0, "How much the pods' widths differ (x their own; 0 all alike)."],
			["pod_spacing", 1.0, 0.6, 1.5, "How far apart the pods are (x their own)."],
			["pod_shift", 0.0, -8.0, 8.0, "The pods moved forward (under 0) or back (m)."],
			["pod_drop", 0.0, 0.0, 1.5, "The pods hung lower under the belly (m)."],
			["pod_zone", 0, ["iron", "steel", "cream", "red"], "The pods' metal or paint."],
		]],
		["Details", [
			["pod_lamp", 0, ["the middle one's", "all of them", "none"], "Which pods have a lit panel underneath."],
			["pod_plate_inset", 1.0, 0.0, 2.5, "How far in from the pods' edges their bottom plates are (m)."],
			["pod_plate_depth", 0.1, 0.02, 0.4, "How thick the pods' bottom plates are (m)."],
			["rail_size", 1.0, 0.0, 3.0, "The steel rails along the pods' sides (x their own; 0 none)."],
			["rail_length", 0.6, 0.2, 1.0, "How much of each pod's length its rails run."],
			["rail_height", 1.0, 0.3, 1.6, "How tall the pods' rails are (x their own)."],
		]],
	], ["0", "1", "2"]],
]


## The design (ShipKit.finish: "full" - as it flies, "core" - without its legs, "glass", "parts", "solid",
## "lay", "box") - "hull" the whole of it too. `props`: its properties' values (AssetProps.values - {} the game's:
## every default); `split`: in its parts (Morpheas's - "split": each part's arrays, "joints": where they meet).
static func build(props := {}, split := false) -> Dictionary:
	var d := ShipKit.Design.new()
	d.props = _filled(props)
	d.split = split
	d.S = S
	d.emp = Galaxy.HOME_EMPIRE
	d.big = true
	var alias := {}    # (split: the kit's own names for what it drew -> the part it's in)
	var ids := ["hull"]
	var f := _fit(d)
	var door: Array = f["door"]
	var lit := int(d.p("running_lights")) == 0
	var ls := float(d.p("light_size"))
	# The hull: the nose's upper faces glass (the bridge's windows), bands of red, a gold line.
	var n := ShipKit.RING
	var nl := float(d.p("nose_length"))
	var tl := float(d.p("tail_length"))
	var ge := glass_end(d.props)   # (where the glass ends: back over the bridge - its panorama)
	var wrap := float(d.p("window_wrap")) / n
	var fb := _span(-12.4, -10.6, float(d.p("fore_band")))
	var ab := _span(15.0, 16.8, float(d.p("aft_band")))
	var gl := _span(ge + 0.15, ge + 0.75, float(d.p("gold_line")))   # (just behind the glass)
	var np := int(d.p("nose_paint"))
	var kp := float(d.p("keel_paint"))
	var paint := func(z: float, t: float, _y: float) -> int:
		z /= nl if z < 0.0 else tl   # (where it was drawn: the paint stretched with the hull)
		var f2 := t if t <= 0.5 else 1.0 - t
		if z < ge / S and f2 < wrap:
			return -2
		if z > fb[0] / S and z < fb[1] / S and f2 < 0.44:
			return EmpireKit.ACCENT
		if z > ab[0] / S and z < ab[1] / S and f2 < 0.44:
			return EmpireKit.ACCENT
		if z > gl[0] / S and z < gl[1] / S and f2 < 0.44:
			return EmpireKit.GOLD
		if f2 > kp:
			return EmpireKit.IRON
		if z < ge / S:
			return [EmpireKit.ACCENT if f2 > 0.3 else EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.ACCENT][np]
		return EmpireKit.MAIN
	var cuts: Array = []
	for c in [ge, gl[0], gl[1], fb[0], fb[1], ab[0], ab[1]]:
		cuts.append(_z(d, c) / S)
	var hz := _z(d, CARGO)   # (the cargo hatch: a hole in the starboard flank - its leaf CargoHatch's)
	d.set_meta("hatch", [hz - ShipKit.HATCH_W * 0.5, hz + ShipKit.HATCH_W * 0.5, float(door[1]), float(door[1]) + ShipInteriorLook.hatch_height()])
	d.set_meta("ports", [lounge_ports(d.props)])
	var h := ShipKit.fuselage(d, f["base"], paint, {"door": [door[0], float(door[2]) - float(door[1]), door[1]], "step": 0.06, "cuts": cuts})
	# (the windows' frames: ribs round the nose and along it; the bridge's lit windows down its flanks)
	_cockpit(d, h, ge, wrap, ids)
	d.use("hull")
	_plates(d, h)
	# The spine and its masts; the radar turning on it.
	var hs := _spine(d, f, ids)
	_rigging(d, hs, lit, ls, ids)
	# The flanks: the roundels, the lamps in rows, the lit windows, vents, hatches; the tail's doorway.
	_emblems(d, h, alias, ids)
	_fittings(d, h, f, lit, ls, ids)
	# The belly: pods, their lamp.
	_pods(d, h, f, ids)
	# The nacelles: on pylons from the flanks - cream cowls, a red band, a gold hoop, the nozzles.
	_engines(d, h, lit, alias, ids)
	_armour(d, h, hs, ids)
	# Its legs.
	_legs(d, h, f, ids)
	var out := ShipKit.finish(d)
	out["hull"] = out["full"]
	if split:
		var sp := {}
		for k in out["split"]:
			var id := str(alias.get(k, k))
			var a: Array = out["split"][k]
			if a.is_empty() or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			sp[id] = a if not sp.has(id) else ShipKit.joined([sp[id], a])
		out["split"] = sp
		for p: Dictionary in out["parts"]:
			p["of"] = alias.get(p["of"], p["of"])
		_pieces(d, sp, ids)
	out["joints"] = (out["joints"] as Array).filter(func(j): return str(j[1]) in ids)   # (its own: not the kit's)
	return out


## (Split) What was drawn as one but is several things, each a part of its own: a row either side of it (the armour
## plates' rows, the bridge's and the spine's windows, the spine's lamps) a part a side ("_R", "_L"); each nacelle's
## radiator fins (the last drawn of it) a part each. The very same triangles, in other parts; their joints.
static func _pieces(d: ShipKit.Design, sp: Dictionary, ids: Array) -> void:
	var on := {"plating": "hull", "cockpit": "hull", "spine": "spine#body"}
	for id: String in ["plating#belt", "plating#flank", "plating#shoulder", "plating#stern", "cockpit#windows", "spine#windows", "spine#lamps"]:
		if not sp.has(id):
			continue
		var by := {}
		for pc: Dictionary in _apart(sp[id]):
			var k := id + ("_R" if (pc["mid"] as Vector3).x > 0.0 else "_L")
			if not by.has(k):
				by[k] = [[], Vector3.ZERO, 0]
			(by[k][0] as Array).append(pc["arrays"])
			by[k][1] += pc["mid"] * float(pc["n"])
			by[k][2] += int(pc["n"])
		sp.erase(id)
		for k: String in by:
			var mid: Vector3 = by[k][1] / float(by[k][2])
			sp[k] = ShipKit.joined(by[k][0])
			ids.append(k)
			d.joint(on[AssetParts.kind_of(id)], k, mid, Vector3(signf(mid.x), 0, 0), Vector3.UP)
	var fins := 6 + int(d.p("extra_fins"))   # (ShipKit.nacelle's own, and the added)
	for i in (d.lay["engines"] as Array).size():
		var id := "engines#%d" % i
		if not sp.has(id):
			continue
		var e: Array = d.lay["engines"][i]
		var axis := Vector2(float(e[0]), float(e[1]))
		var pcs := _apart(sp[id])
		var keep: Array = []
		for j in pcs.size():
			var pc: Dictionary = pcs[j]
			var f := j - (pcs.size() - fins)
			if f < 0:
				keep.append(pc["arrays"])
				continue
			var mid: Vector3 = pc["mid"]
			var out := (Vector2(mid.x, mid.y) - axis).normalized()
			var fid := "engines#fin%d_%d" % [i, f]
			sp[fid] = pc["arrays"]
			ids.append(fid)
			d.joint(id, fid, Vector3(axis.x + out.x * float(e[3]), axis.y + out.y * float(e[3]), mid.z), Vector3(out.x, out.y, 0), Vector3(0, 0, -1))
		sp[id] = ShipKit.joined(keep)


## (Split) Arrays `a` (triangles) in their separate pieces - triangles sharing a corner (to a millimetre) one piece - in
## the order they were drawn: [{arrays, mid (their corners' middle), n (their corners)}].
static func _apart(a: Array) -> Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var n := vs.size() / 3
	var up: Array = range(n)
	var seen := {}
	var root := func(t: int) -> int:
		while up[t] != t:
			up[t] = up[up[t]]
			t = up[t]
		return t
	for t in n:
		for j in 3:
			var k := Vector3i((vs[t * 3 + j] * 1000.0).round())
			if not seen.has(k):
				seen[k] = t
				continue
			var ra: int = root.call(t)
			var rb: int = root.call(int(seen[k]))
			if ra != rb:
				up[maxi(ra, rb)] = mini(ra, rb)   # (the first drawn its root)
	var groups := {}
	for t in n:
		var r: int = root.call(t)
		if not groups.has(r):
			groups[r] = []
		(groups[r] as Array).append(t)
	var out: Array = []
	for r in groups:   # (in the order drawn: each group's root its first triangle)
		var tris: Array = groups[r]
		var g := []
		g.resize(Mesh.ARRAY_MAX)
		var mid := Vector3.ZERO
		for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			var src: Variant = a[ch]
			if src == null or src.size() != vs.size():
				continue
			var dst: Variant = src.duplicate()
			dst.resize(tris.size() * 3)
			var w := 0
			for t in tris:
				for j in 3:
					dst[w] = src[t * 3 + j]
					w += 1
			g[ch] = dst
		for v in g[Mesh.ARRAY_VERTEX]:
			mid += v
		out.append({"arrays": g, "mid": mid / float(tris.size() * 3), "n": tris.size() * 3})
	return out


## Every property's default, `props` over them (what the build reads: the game's - {} - every default).
static func _filled(props: Dictionary) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for r: Array in c[1]:
			out[r[0]] = r[1]
	for pt: Array in PARTS:
		for c: Array in pt[3]:
			for r: Array in c[1]:
				out[r[0]] = r[1]
	out.merge(props, true)
	return out


## How the properties shape the hull, for what's set in it or on it - the insides (ShipInteriorLook) too: {secs (its
## sections as shaped), base (as drawn: unit space), door [half width, sill, top] (m), floor (the deck's height), tail (the
## stern's z), z [the nose's stretch, the tail's], same (true: the hull as drawn)}. `props`: the values (AssetProps).
static func fit(props := {}) -> Dictionary:
	var d := ShipKit.Design.new()
	d.props = _filled(props)
	d.S = S
	return _fit(d)


static func _fit(d: ShipKit.Design) -> Dictionary:
	var base: Array = []
	for s: Array in HULL:
		base.append([float(s[0]) / S, float(s[1]) / S, float(s[2]) / S, float(s[3]) / S, (float(s[2]) + float(s[3])) * 0.5 / S, _square(s), _square(s)])
	var sh: Array = ShipKit._shaped(d, base)
	var same := sh == base
	var door: Array = DOOR.duplicate()
	var dw := float(d.p("door_width"))
	var dh := float(d.p("door_height"))
	var sl := float(d.p("sill_height"))
	if not (same and dw == 1.0 and dh == 1.0 and sl == 0.0):   # (the doorway as the transom leaves room for it)
		var last: Array = sh[sh.size() - 1]
		var y0 := maxf(float(DOOR[1]) + sl, float(last[3]) * S + 0.45)
		var y1 := minf(y0 + (float(DOOR[2]) - float(DOOR[1])) * dh, float(last[2]) * S - 0.4)
		door = [minf(float(DOOR[0]) * dw, float(last[1]) * S - 0.45), y0, maxf(y1, y0 + 1.9)]
	return {"secs": sh, "base": base, "door": door, "floor": door[1], "tail": _z(d, float(HULL[HULL.size() - 1][0])), "same": same,
		"z": [float(d.p("nose_length")), float(d.p("tail_length"))]}


static func _square(s: Array) -> float:
	return SQUARE_STERN if s == HULL[HULL.size() - 1] else SQUARE


## How much the hull has grown at `z` (m, along the ship as shaped) from its sections as drawn: (half width, top,
## bottom) - nothing at the defaults.
static func grown(f: Dictionary, z: float) -> Vector3:
	if bool(f["same"]):
		return Vector3.ZERO
	var k: float = f["z"][0] if z < 0.0 else f["z"][1]
	var out := Vector3.ZERO
	for i in 3:
		out[i] = (_lin(f["secs"], z / S, i + 1) - _lin(f["base"], z / k / S, i + 1)) * S
	return out


## Column `col` of sections `secs` at `zu` (unit space), straight between them.
static func _lin(secs: Array, zu: float, col: int) -> float:
	if zu <= float(secs[0][0]):
		return float(secs[0][col])
	for i in range(1, secs.size()):
		var a: Array = secs[i - 1]
		var b: Array = secs[i]
		if zu <= float(b[0]):
			return lerpf(float(a[col]), float(b[col]), (zu - float(a[0])) / maxf(float(b[0]) - float(a[0]), 1e-6))
	return float(secs[secs.size() - 1][col])


## `z` (m, as drawn) along the ship as its nose and tail stretch it.
## The hull's starboard flank's x at `z` (its sections' half width there - the game's shape: HULL).
static func flank_x(z: float) -> float:
	for k in HULL.size() - 1:
		if z >= float(HULL[k][0]) and z <= float(HULL[k + 1][0]):
			return lerpf(float(HULL[k][1]), float(HULL[k + 1][1]), (z - float(HULL[k][0])) / (float(HULL[k + 1][0]) - float(HULL[k][0])))
	return float(HULL[0][1]) if z < float(HULL[0][0]) else float(HULL[HULL.size() - 1][1])


static func _z(d: ShipKit.Design, z: float) -> float:
	return z * float(d.p("nose_length" if z < 0.0 else "tail_length"))


## `v` about `c` by `k` (k 1: `v` itself).
static func _scl(v: float, c: float, k: float) -> float:
	return v if k == 1.0 else c + (v - c) * k


## A stretch [z0, z1] widened about its middle by `k` (1: as it is; 0: nothing).
static func _span(z0: float, z1: float, k: float) -> Array:
	if k == 1.0:
		return [z0, z1]
	var m := (z0 + z1) * 0.5
	var hh := (z1 - z0) * 0.5 * k
	return [m - hh, m + hh]


## (Split) What `draw` makes goes to part `id`, whatever the kit calls its own parts: theirs kept apart, as `id`'s.
static func _into(d: ShipKit.Design, id: String, alias: Dictionary, draw: Callable) -> void:
	d.use(id)
	var before := d.meshers.keys()
	draw.call()
	if not d.split:
		return
	for k in d.meshers.keys():
		if not k in before and k != id and k != d.cur:
			var key := "%s~%d" % [id, alias.size()]
			d.meshers[key] = d.meshers[k]
			d.meshers.erase(k)
			alias[key] = id


## The lounge's windows as the properties shape the hull: [z from, z to, y from, y to] (m) - over the upper deck's floor
## (the doorway's sill a storey down), along the ship as its tail stretches.
static func lounge_ports(props := {}) -> Array:
	var f := fit(props)
	var up := float(f["door"][1]) + ShipInteriorLook.DECK
	var k := float(f["z"][1])
	return [float(LOUNGE_PORTS[0]) * k, float(LOUNGE_PORTS[1]) * k, up + float(LOUNGE_PORTS[2]), up + float(LOUNGE_PORTS[3])]


## Where the bridge's glass ends, aft (m, as drawn): from the nose's tip back over the bridge's front - the pilot's
## seat under it, the panorama all round (ShipInteriorLook opens the bridge's ceiling to it). `props`: the values.
static func glass_end(props := {}) -> float:
	return minf(-28.0 + 12.0 * float(props.get("window_reach", 1.0)), -11.5)


## How far round from the top the glass reaches either side (a share of the ring: window_wrap's steps) - the
## insides' dash and sills follow its lower edge.
static func glass_wrap(props := {}) -> float:
	return float(props.get("window_wrap", 7)) / ShipKit.RING


## The bridge's windows' frames - thin ribs round the nose and along it - and a brow (the frame, on the glass); its lit
## windows down its flanks (a row a side), aft of the glass.
static func _cockpit(d: ShipKit.Design, h: ShipKit.Hull, ge: float, tw: float, ids: Array) -> void:
	var at := Vector3(0, h.top(_z(d, ge)), _z(d, ge))
	ids.append_array(["cockpit#glass", "cockpit#frame"])   # (the glass: the windows' own surface - Morpheas's)
	d.joint("hull", "cockpit#glass", at, Vector3.FORWARD, Vector3.UP)
	d.joint("cockpit#glass", "cockpit#frame", at, Vector3.FORWARD, Vector3.UP)
	d.use("cockpit#frame")
	var zone: int = [EmpireKit.STEEL, EmpireKit.GOLD, EmpireKit.IRON, EmpireKit.ACCENT][int(d.p("rib_zone"))]
	var ribs: Array = []
	var rc := int(d.p("rib_count"))
	for i in rc:   # (over and beside the pilot, from the glass's end forward to over the bridge's front - none ahead)
		ribs.append(lerpf(ge, maxf(-27.6, ge - 4.5), float(i) / maxi(rc - 1, 1)))
	var bw := 0.06 * float(d.p("band_width"))   # (thin: the view between them)
	for z: float in ribs:
		ShipKit.band(d, h, _z(d, z) - bw, _z(d, z) + bw, zone, float(d.p("rib_depth")), 0.0, tw + 0.004)
	var ns := int(d.p("frame_strips"))
	var ts: Array = []   # (from the glass's lower edge up, never down the middle - the view ahead clear)
	for i in ns:
		ts.append(tw * (ns - i) / ns)
	for t: float in ts:
		ShipKit.strip(d, h, t, _z(d, -27.9), _z(d, ge), 0.11 * float(d.p("strip_width")), zone, 5, 1.0, float(d.p("strip_depth")), t > 0.0)
	if float(d.p("brow")) > 0.0:
		ShipKit.band(d, h, _z(d, ge) - float(d.p("brow")), _z(d, ge), EmpireKit.STEEL, 0.1, 0.0, tw + 0.01)
	d.use("cockpit#windows")   # (a row a side: _pieces)
	ShipKit.windows(d, h, float(d.p("bridge_window_level")), _z(d, ge + 0.9), _z(d, maxf(float(d.p("bridge_window_aft")), ge + 2.5)), float(d.p("bridge_window_pitch")),
		float(d.p("bridge_window_length")), float(d.p("bridge_window_height")))


## Armour plates over the flanks and shoulders (raised, gaps between - the plating's seams), mostly cream,
## some red; none where the roundel is, the windows, the bands.
static func _plates(d: ShipKit.Design, h: ShipKit.Hull) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d.p("plate_pattern"))
	var bare := float(d.p("bare_plates"))
	var red := float(d.p("red_plates"))
	var lift := float(d.p("plate_lift"))
	var ez := EMBLEM_Z + float(d.p("emblem_shift")) * S   # (the flanks' emblems: left bare round them)
	var clear := float(d.p("emblem_clear"))
	var pick := func(i: int, r: int, z0: float, z1: float, n: int, side: bool) -> int:
		var zc := lerpf(z0, z1, (i + 0.5) / n)
		if side and absf(zc - ez) < clear and r == 0:
			return -1   # (the roundel's place)
		if side and zc > float(LOUNGE_PORTS[0]) - 0.8 and zc < float(LOUNGE_PORTS[1]) + 0.8:
			return -1   # (the lounge's windows)
		if rng.randf() < bare:
			return -1   # (the bare hull showing)
		return EmpireKit.ACCENT if rng.randf() < red else EmpireKit.MAIN
	var dt := float(d.p("plate_drop"))
	# (each row: [its part, from, to, round the hull from, to, plates along it, rows, round the emblem])
	for row: Array in [["belt", float(d.p("belt_fore")), 14.6, 0.1, 0.2, int(d.p("belt_plates")), 1, false],
			["flank", float(d.p("flank_fore")), 14.6, 0.205, 0.3, int(d.p("flank_plates")), 1, true],
			["shoulder", float(d.p("shoulder_fore")), float(d.p("shoulder_aft")), 0.385, 0.44, int(d.p("shoulder_plates")), 1, false],
			["stern", 17.2, 21.8, 0.1, 0.3, int(d.p("stern_plates")), int(d.p("stern_rows")), false]]:
		var nz: int = row[5]
		if nz <= 0:
			continue
		d.use("plating#" + str(row[0]))   # (a row a side: _pieces)
		ShipKit.plates(d, h, _z(d, row[1]), _z(d, row[2]), float(row[3]) + dt, float(row[4]) + dt, nz, row[6],
			func(i: int, r: int) -> int: return pick.call(i, r, row[1], row[2], nz, row[7]), lift)
	d.use("hull")


## Where something on the spine stands (m, as drawn): along the ship as the spine's length and shift and the hull's
## stretch put it.
static func _sz(d: ShipKit.Design, z: float) -> float:
	return _z(d, _scl(z, -0.25, float(d.p("spine_length"))) + float(d.p("spine_shift")))


## The spine: a raised fuselage on the hull's back (riding it as the hull grows), its iron trim, a red band, lit
## windows, lamps along it.
static func _spine(d: ShipKit.Design, f: Dictionary, ids: Array) -> ShipKit.Hull:
	d.use("spine#body")
	ids.append("spine#body")
	var sp: Array = []
	for i in SPINE.size():
		var s: Array = SPINE[i]
		var z := _sz(d, float(s[0]))
		var dy := grown(f, z).y
		var w := float(s[1]) * float(d.p("spine_width")) * (float(d.p("spine_fore_width")) if i == 0 else float(d.p("spine_aft_width")) if i == SPINE.size() - 1 else 1.0)
		var top := _scl(float(s[2]), float(s[3]), float(d.p("spine_height")))
		sp.append([z / S, w / S, (top + dy) / S, (float(s[3]) + dy) / S, (float(s[3]) + dy + 0.5) / S, float(d.p("spine_squareness")), float(d.p("spine_rounding"))])
	var mid := _sz(d, -0.25)
	d.joint("hull", "spine#body", Vector3(0, float(SPINE[0][3]) + grown(f, mid).y, mid), Vector3.UP, Vector3.FORWARD)
	var trim := float(d.p("spine_trim"))
	var band := _span(-4.0, 3.0, float(d.p("spine_band")))
	var b0 := _sz(d, band[0]) / S
	var b1 := _sz(d, band[1]) / S
	var g := (b1 - b0) * 0.05   # (gold lines before and after the band, red panels fore of it and aft)
	var ba := _sz(d, 9.0) / S if b1 > b0 else 9.0
	var keep := d.props   # (its own shape: not the hull's frame - its paint the ship's)
	d.props = {"paint_scheme": keep["paint_scheme"]}
	var hs := ShipKit.fuselage(d, sp, func(z: float, t: float, _y: float) -> int:
		var f2 := t if t <= 0.5 else 1.0 - t
		if f2 > trim:
			return EmpireKit.IRON
		if z > b0 and z < b1 and f2 > 0.16:
			return EmpireKit.ACCENT
		if absf(z - b0 + g) < g or absf(z - b1 - g) < g:
			return EmpireKit.GOLD
		if z < b0 - 2.0 * g and z > b0 - 9.0 * g or z > ba:
			return EmpireKit.ACCENT
		return EmpireKit.MAIN, {"step": 0.08, "cuts": [b0 - 9.0 * g, b0 - 2.0 * g, b0, b1, b1 + 2.0 * g, ba]})
	d.props = keep
	var ws := float(d.p("spine_window_size"))
	d.use("spine#windows")   # (its windows and its lamps: a row a side - _pieces)
	ShipKit.windows(d, hs, 7.8 + float(d.p("spine_window_level")) + grown(f, mid).y, _sz(d, -9.0), _sz(d, 8.0), float(d.p("spine_windows")), 1.2 * ws, 0.45 * ws)
	if int(d.p("running_lights")) == 0 and int(d.p("spine_lamps")) > 0:
		d.use("spine#lamps")
		ShipKit.strip(d, hs, 0.3, _sz(d, -10.0), _sz(d, 8.0), 0.12 * float(d.p("spine_lamp_size")), EmpireKit.LAMP, int(d.p("spine_lamps")), 0.6, 0.03)
	return hs


## On the spine: its masts, the equipment housing and the radar turning on it, the sensor dome on its plinth, a
## beacon - each a part of its own.
static func _rigging(d: ShipKit.Design, hs: ShipKit.Hull, lit: bool, ls: float, ids: Array) -> void:
	var on := func(id: String, at: Vector3) -> void:
		d.use(id)
		ids.append(id)
		d.joint("spine#body", id, at, Vector3.UP, Vector3.FORWARD)
	var masts: Array = MASTS
	var mc := int(d.p("mast_count"))
	if mc != MASTS.size():
		masts = []
		for i in mc:
			masts.append([-3.0 + i * 1.9, maxf(4.2 - i * 1.1, 1.2), maxf(0.12 - i * 0.015, 0.06), 0.2 if i == 0 else 0.0])
	var lean := float(d.p("mast_lean"))
	for i in masts.size():
		var mast: Array = masts[i]
		var z := _sz(d, _scl(float(mast[0]), -3.0, float(d.p("mast_spacing"))))
		var at := Vector3(float(d.p("mast_side")), hs.top(z) - 0.1, z)
		on.call("rigging#mast%d" % i, at)
		ShipKit.mast(d.core, at, Vector3(0, 1, lean) if lean != 0.0 else Vector3.UP, float(mast[1]) * float(d.p("mast_height")), float(mast[2]) * float(d.p("mast_thickness")), EmpireKit.LAMP_RED, mast[3])
	var ps := float(d.p("plinth_size"))
	if ps > 0.0:
		var z := _sz(d, 4.0 + float(d.p("plinth_shift")))
		on.call("rigging#plinth", Vector3(0, hs.top(z), z))
		d.core.boxat(Vector3(2.2, 0.5, 4.0) * ps, Vector3(0, hs.top(z) + 0.1, z), EmpireKit.IRON)
	var ds := float(d.p("dome_size"))
	if ds > 0.0:
		var z := _sz(d, -6.0 + float(d.p("dome_shift")))
		on.call("rigging#dome", Vector3(-1.0, hs.top(z), z))
		d.core.boxat(Vector3(1.4, 0.4, 2.0) * ds, Vector3(-1.0, hs.top(z) + 0.05, z), EmpireKit.IRON)
		ShipKit.dome(d.core, Vector3(-1.0, hs.top(z) + 0.2 * ds, z), 0.55 * ds, EmpireKit.STEEL)
	var rs := 1.1 * float(d.p("radar_size"))
	if rs > 0.0:
		var z := _sz(d, 4.6 + float(d.p("radar_shift")))
		var at := Vector3(0, hs.top(_sz(d, 4.0 + float(d.p("radar_shift")))) + 0.3 * float(d.p("radar_height")), z)
		on.call("rigging#radar", at)
		ShipKit.radar(d, at, rs)
	if lit and float(d.p("beacon_size")) > 0.0:
		var z := _sz(d, 10.0 + float(d.p("beacon_shift")))
		on.call("rigging#beacon", Vector3(0, hs.top(z), z))
		ShipKit.lamp(d.core, Vector3(0, hs.top(z) + 0.15, z), 0.12 * float(d.p("beacon_size")) * ls, EmpireKit.LAMP_WHITE, 0.3)


## The triskelion's roundels on its flanks (one a side), and on its back if it has one there.
static func _emblems(d: ShipKit.Design, h: ShipKit.Hull, alias: Dictionary, ids: Array) -> void:
	var z := _z(d, EMBLEM_Z)
	var sp := float(d.p("emblem_side_position"))
	var ez := z + float(d.p("emblem_shift")) * S
	for side in [["R", 0.25, 0.25 + sp], ["L", 1.0 - 0.25 - 2.0 * sp, 0.75 - sp]]:
		var id := "emblem#" + str(side[0])
		ids.append(id)
		d.joint("hull", id, h.pt(ez, side[2]), h.nrm(ez, side[2]), Vector3.UP)
		_into(d, id, alias, func() -> void: ShipKit.roundel(d, h, z, side[1], 1.65, EmpireKit.GOLD, false))
	if int(d.p("emblem_back")) == 1:
		ids.append("emblem#top")
		d.joint("hull", "emblem#top", h.pt(_z(d, 18.5) + float(d.p("emblem_shift")) * S, 0.0), Vector3.UP, Vector3.FORWARD)
		_into(d, "emblem#top", alias, func() -> void: ShipKit.roundel(d, h, _z(d, 18.5), 0.0, 1.4))


## What's set on its skin, each a part of its own: the lamps along its flanks, the quarters' lit windows, vents,
## hatches, the manoeuvring thrusters, the running lights, the belly's beacon; the tail's door frame.
static func _fittings(d: ShipKit.Design, h: ShipKit.Hull, f: Dictionary, lit: bool, ls: float, ids: Array) -> void:
	var on := func(id: String, z: float, t: float) -> void:
		d.use(id)
		ids.append(id)
		d.joint("hull", id, h.pt(z, t), h.nrm(z, t), Vector3.UP)
	if lit:
		var lt := 0.37 + float(d.p("lamp_height"))
		var ln := 14 if float(d.p("lamp_spacing")) == 1.0 else clampi(int(round(14 / float(d.p("lamp_spacing")))), 2, 40)
		for side in [["R", lt], ["L", 1.0 - lt]]:
			on.call("fittings#lamps_" + str(side[0]), _z(d, -1.0), side[1])
			ShipKit.strip(d, h, side[1], _z(d, -22.0), _z(d, 20.0), 0.14, EmpireKit.LAMP, ln, 0.55, 0.05, false)
	var qs := float(d.p("quarter_window_size"))
	for side in [["R", 0], ["L", 1]]:
		on.call("fittings#windows_" + str(side[0]), _z(d, -3.2), h.t_at(_z(d, -3.2), 3.3) if side[1] == 0 else 1.0 - h.t_at(_z(d, -3.2), 3.3))
		_windows(d, h, 3.3, _z(d, -15.0), _z(d, -1.5), float(d.p("quarter_window_pitch")), 1.1 * qs, 0.45 * qs, side[1])
	var k := 0
	for v in [[-9.0, 0.31, 2.4, 1.0], [12.0, 0.2, 2.6, 0.9]]:
		for t: float in [v[1], 1.0 - v[1]]:
			on.call("fittings#vent%d" % k, _z(d, v[0]), t)
			ShipKit.vent(d, h, _z(d, v[0]), t, v[2], v[3], false)
			k += 1
	var hk := float(d.p("hatch_size"))
	k = 0
	for v in [[4.6, 0.24, 1.3, 2.0, EmpireKit.IRON, true], [-16.0, 0.0, 1.4, 1.4, EmpireKit.STEEL, false]]:
		for t: float in ([v[1], 1.0 - v[1]] if v[5] else [v[1]]):
			on.call("fittings#hatch%d" % k, _z(d, v[0]), t)
			ShipKit.hatch(d, h, _z(d, v[0]), t, float(v[2]) * hk, float(v[3]) * hk, v[4], false)
			k += 1
	k = 0
	for z in [-22.5, 19.5]:
		for t: float in [0.18, 1.0 - 0.18, 0.36, 1.0 - 0.36]:
			on.call("fittings#thruster%d" % k, _z(d, z), t)
			ShipKit.rcs(d, h, _z(d, z), t, 0.7, false)
			k += 1
	if lit and float(d.p("nav_light_size")) > 0.0:
		var ns := 0.16 * float(d.p("nav_light_size")) * ls
		on.call("fittings#navlight_L", _z(d, 3.4), 0.75)
		ShipKit.lamp(d.core, h.pt(_z(d, 3.4), 0.75) + Vector3(-0.15, 0, 0), ns, EmpireKit.LAMP_RED)
		on.call("fittings#navlight_R", _z(d, 3.4), 0.25)
		ShipKit.lamp(d.core, h.pt(_z(d, 3.4), 0.25) + Vector3(0.15, 0, 0), ns, EmpireKit.LAMP_GREEN)
	if lit and float(d.p("belly_light")) > 0.0:
		on.call("fittings#beacon", _z(d, -8.0), 0.5)
		ShipKit.lamp(d.core, Vector3(0, h.bot(_z(d, -8.0)) - 0.12, _z(d, -8.0)), 0.14 * float(d.p("belly_light")) * ls, EmpireKit.LAMP_RED, 0.8)
	d.use("fittings#door")
	ids.append("fittings#door")
	d.joint("hull", "fittings#door", Vector3(0, float(f["door"][1]), float(f["tail"])), Vector3.BACK, Vector3.UP)
	_tail(d, f, lit, ls, ids)


## A row of lit windows down one flank (`side` 0 the right, 1 the left) at height `y`: ShipKit.windows' - one side.
static func _windows(d: ShipKit.Design, h: ShipKit.Hull, y: float, z0: float, z1: float, pitch: float, w: float, ht: float, side: int) -> void:
	var n := maxi(int((z1 - z0) / pitch), 1)
	for i in n:
		var z := z0 + (i + 0.5) * (z1 - z0) / n
		var s := h.sec(z)
		if y > float(s["top"]) - ht or y < float(s["bot"]) + ht:
			continue
		var t := h.t_at(z, y)
		var fr := ShipKit.frame(h, z, t if side == 0 else 1.0 - t, 0.0)
		d.core.box(Vector3(ht, 0.05, w), fr, EmpireKit.LAMP)
		d.core.box(Vector3(ht + 0.14, 0.03, w + 0.14), fr, EmpireKit.IRON)


## The tail: the door's frame (the door itself the inside's), the lamps up its sides and the beacon over it each a part
## of its own.
static func _tail(d: ShipKit.Design, f: Dictionary, lit: bool, ls: float, ids: Array) -> void:
	var m := d.core
	var z: float = f["tail"]
	var x: float = f["door"][0]
	var y0: float = f["door"][1]
	var y1: float = f["door"][2]
	var k := float(d.p("door_frame"))
	m.boxat(Vector3(x * 2.0 + 0.6 * k, 0.3 * k, 0.3 * k), Vector3(0, y1 + 0.15 * k, z + 0.1), EmpireKit.STEEL)
	m.boxat(Vector3(x * 2.0 + 0.6 * k, 0.12 * k, 0.3 * k), Vector3(0, y0 - 0.06 * k, z + 0.1), EmpireKit.HAZARD)
	var dl := float(d.p("door_lamps"))
	for sx in [-1.0, 1.0]:
		m.boxat(Vector3(0.3 * k, y1 - y0, 0.3 * k), Vector3(sx * (x + 0.15 * k), (y0 + y1) * 0.5, z + 0.1), EmpireKit.STEEL)
		if dl > 0.0:
			var at := Vector3(sx * (x + 0.36 + 0.15 * (k - 1.0)), (y0 + y1) * 0.5, z + 0.12)
			var id := "fittings#door_lamp_" + ("R" if sx > 0.0 else "L")
			ids.append(id)
			d.joint("fittings#door", id, at, Vector3.BACK, Vector3.UP)
			var was := d.use(id)
			d.core.boxat(Vector3(0.08 * dl, y1 - y0 - 0.4, 0.1), at, EmpireKit.LAMP)
			d.use(was)
	if lit and float(d.p("tail_beacon")) > 0.0:
		var at := Vector3(0, y1 + 0.42 * k, z + 0.2)
		ids.append("fittings#tail_beacon")
		d.joint("fittings#door", "fittings#tail_beacon", at, Vector3.UP, Vector3.BACK)
		d.use("fittings#tail_beacon")
		ShipKit.lamp(d.core, at, 0.11 * float(d.p("tail_beacon")) * ls, EmpireKit.LAMP_RED, 0.5)


## The cargo pods under the belly (their tops on it as it's shaped), each a part of its own: rails along their
## sides, a bottom plate (lit on the middle one).
static func _pods(d: ShipKit.Design, h: ShipKit.Hull, f: Dictionary, ids: Array) -> void:
	var pods: Array = PODS
	var pc := int(d.p("pod_count"))
	if pc != PODS.size():
		pods = []
		for i in pc:
			pods.append([-2.0 + (i - (pc - 1) * 0.5) * 13.0, 9.4, 7.0])
	var zone: int = [EmpireKit.IRON, EmpireKit.STEEL, EmpireKit.MAIN, EmpireKit.ACCENT][int(d.p("pod_zone"))]
	var ph := float(d.p("pod_height"))
	var rs := float(d.p("rail_size"))
	var inset := float(d.p("pod_plate_inset"))
	var pd := float(d.p("pod_plate_depth"))
	var lamp := int(d.p("pod_lamp"))
	var A: GDScript = load(ARMOUR)
	for i in pods.size():
		var pod: Array = pods[i]
		var z := _z(d, _scl(float(pod[0]), -2.0, float(d.p("pod_spacing"))) + float(d.p("pod_shift")))
		var l := float(pod[1]) * float(d.p("pod_length"))
		var w := _scl(float(pod[2]), 6.93, float(d.p("pod_vary"))) * float(d.p("pod_width"))
		var dy := grown(f, z).z - float(d.p("pod_drop"))   # (its top on the belly)
		var yc := -3.5 + dy - (0.4 * ph - 0.4)
		var yb := -3.92 + dy - (0.8 * ph - 0.8) - (pd - 0.1) * 0.5
		var id := "pods#%d" % i
		d.use(id)
		ids.append(id)
		d.joint("hull", id, Vector3(0, h.bot(z), z), Vector3.DOWN, Vector3.FORWARD)
		var rings: Array = []   # (a long blister: narrow at its ends, its corners round)
		for k: Array in [[-0.5, 0.5, 0.5], [-0.42, 0.82, 0.86], [-0.3, 1.0, 1.0], [0.3, 1.0, 1.0], [0.42, 0.82, 0.86], [0.5, 0.5, 0.5]]:
			var hh := (0.4 * ph + 0.1) * float(k[2])
			rings.append(A.call("octagon", 0.0, yc + 0.4 * ph + 0.1 - hh, z + l * float(k[0]), w * 0.5 * float(k[1]), hh, 0.4))
		A.call("shell", d.core, rings, [EmpireKit.STEEL, zone, zone, zone, EmpireKit.STEEL], [], [true, true], EmpireKit.IRON)
		var lit := lamp == 1 or (lamp == 0 and i == int(pods.size() * 0.5))
		d.core.boxat(Vector3((w - inset) * 0.55, pd, (l - inset) * 0.5), Vector3(0, yb - 0.04, z), EmpireKit.LAMP if lit else zone)
		if rs > 0.0:
			for sx in [-1.0, 1.0]:
				d.core.boxat(Vector3(0.12 * rs, 0.5 * float(d.p("rail_height")), l * float(d.p("rail_length"))), Vector3(sx * (w * 0.5 + 0.04 * rs), yc, z), EmpireKit.STEEL)


## The four nacelles on their pylons from the hull's flanks, each a part of its own - its pylon, the lit strip along it, its
## radiator fins (_pieces) too.
static func _engines(d: ShipKit.Design, h: ShipKit.Hull, lit: bool, alias: Dictionary, ids: Array) -> void:
	var sz := float(d.p("engine_size"))
	var el := float(d.p("engine_lamps"))
	for i in NACELLES.size():
		var nc: Vector2 = NACELLES[i]
		var sx := signf(nc.x)
		var r := NACELLE_R
		# (where the kit puts it, as its properties move it: its pylon goes there)
		var ex := nc.x * (1.0 + float(d.p("engine_spread"))) + sx * float(d.p("mirror_gap")) * S
		var ey := nc.y + float(d.p("engine_lift")) * S
		var ez := _z(d, 18.5) + float(d.p("engine_shift")) * S
		var er := r * sz
		var fy := clampf(ey, -2.0, 6.0)
		var from := Vector3(sx * (h.hw_at(ez, fy) - 0.4), fy, ez)
		var id := "engines#%d" % i
		var pid := "engines#pylon%d" % i
		var tip := Vector3(ex - sx * er * 0.7, ey, ez)
		ids.append_array([pid, id])
		d.joint("hull", pid, from, Vector3(sx, 0, 0), Vector3.UP)
		d.joint(pid, id, tip, Vector3(sx, 0, 0), Vector3.UP)
		_into(d, id, alias, func() -> void: ShipKit.nacelle(d, nc.x, nc.y, _z(d, 9.5 if float(d.p("cowl_size")) <= 0.0 else 15.0), _z(d, NOZZLE_Z), r, EmpireKit.MAIN, EmpireKit.ACCENT))
		d.use(pid)
		ShipKit.pylon(d.core, from, tip, 9.0 * float(d.p("pylon_chord")), 1.3 * float(d.p("pylon_thickness")), EmpireKit.MAIN, EmpireKit.ACCENT)
		if lit and el > 0.0:
			var lid := "engines#lamp%d" % i
			var at := Vector3(ex + sx * er * 1.06, ey, _z(d, 21.0) + float(d.p("engine_shift")) * S)
			ids.append(lid)
			d.joint(id, lid, at, Vector3(sx, 0, 0), Vector3.UP)
			d.use(lid)
			d.core.boxat(Vector3(0.1, 0.14, 5.0 * el), at, EmpireKit.LAMP)


## The outer armour (ship_armour.gd): shoulders out over the flanks behind the bridge, slanted back to machinery bays;
## prongs either side of the nose under the glass; armour down its back either side of the spine; a faceted casing over
## each engine; lit bars - each a part of its own. Clear of the bridge's glass, the cargo hatch's way and the lounge's
## windows.
static func _armour(d: ShipKit.Design, h: ShipKit.Hull, hs: ShipKit.Hull, ids: Array) -> void:
	var A: GDScript = load(ARMOUR)
	var M := EmpireKit.MAIN
	var R := EmpireKit.ACCENT
	var G := EmpireKit.GOLD
	var I := EmpireKit.IRON
	var on := func(id: String, at: Vector3, dir: Vector3, parent := "hull") -> void:
		d.use(id)
		ids.append(id)
		d.joint(parent, id, at, dir, Vector3.UP if absf(dir.y) < 0.9 else Vector3.FORWARD)
	var bl := int(d.p("bay_lights"))
	for sx: float in [1.0, -1.0]:
		var side := "R" if sx > 0.0 else "L"
		# The shoulder: [z at the hull, z at its outer edge, how far out] - from the glass's end, widest over the hold.
		var sw := float(d.p("shoulder_width"))
		if sw > 0.0:
			var rings: Array = []
			for k: Array in [[-15.2, -15.6, 0.35], [-11.6, -13.0, 1.5], [-7.4, -9.6, 2.6], [-5.6, -7.8, 3.1], [0.2, -4.4, 3.9], [4.6, -2.6, 3.7]]:
				var zi := _z(d, k[0])
				var zo := _z(d, k[1])
				var o := float(k[2]) * sw
				var top := h.top(zi)
				var xi := h.hw_at(zi, top - 1.0)
				var xf := h.hw_at(zi, 3.7)
				rings.append([Vector3(sx * (xi - 1.4), top - 0.15, zi), Vector3(sx * (xf + o * 0.45), top - 0.35, lerpf(zi, zo, 0.45)), Vector3(sx * (xf + o), top - 1.7, zo),
					Vector3(sx * (xf + o * 0.92), top - 2.5, zo), Vector3(sx * (xf - 0.3), 3.7, zi)])
			var id := "armour#shoulder_" + side
			on.call(id, Vector3(sx * h.hw_at(_z(d, -5.0), 5.0), 5.0, _z(d, -5.0)), Vector3(sx, 0, 0))
			A.call("shell", d.core, rings, [[M, M, I, I, I], [R, R, M, I, I], [R, M, M, I, I], [G, G, G, I, I], [M, R, R, I, I]], [4], [true, true], I)
			var last: Array = rings[5]
			var fore: Array = rings[4]
			# (the slanted end: a bay across it; another in its top)
			var c := (rings[4][0] as Vector3).lerp(rings[4][3], 0.5)
			var ef: Transform3D = A.call("on", last[0], last[4], last[3], last[2], c)
			on.call("armour#bay_end_" + side, ef.origin, ef.basis.y, id)
			A.call("bay", d.core, ef, 1.5, 4.0 * sw, 6, bl, I)
			var tf: Transform3D = A.call("on", fore[0], fore[1], last[1], last[0], c)
			on.call("armour#bay_top_" + side, tf.origin, tf.basis.y, id)
			A.call("bay", d.core, tf, 2.1, 2.8, 5, bl, I)
			var a: Array = rings[1]
			var b: Array = rings[2]
			var lf: Transform3D = A.call("on", a[1], a[2], b[2], b[1], c)
			on.call("armour#light_shoulder_" + side, lf.origin, lf.basis.y, id)
			A.call("lightbar", d.core, lf, 0.22, 2.2)
		# The prong: under the glass, out past the nose's tip.
		var cl := float(d.p("chin_length"))
		if cl > 0.0:
			var rings: Array = []
			for k: Array in [[-29.6, 0.5, 0.35], [-27.4, 1.0, 0.75], [-23.4, 1.1, 1.0], [-22.0, 1.15, 1.0], [-17.4, 1.0, 1.0], [-14.4, 0.25, 0.8]]:
				var z := _z(d, lerpf(-14.4, float(k[0]), cl))
				var s := h.sec(z)
				var y1 := float(s["mid"]) - 0.35
				var y0 := maxf(float(s["bot"]) + 0.35, y1 - 2.7)
				var ym := (y0 + y1) * 0.5
				var hh := (y1 - y0) * 0.5 * float(k[2])
				var x := maxf(h.hw_at(z, ym), 1.7)
				var o := float(k[1])
				rings.append([Vector3(sx * (x - 0.7), ym + hh, z), Vector3(sx * (x + o * 0.6), ym + hh * 0.75, z), Vector3(sx * (x + o), ym, z - 0.5), Vector3(sx * (x + o * 0.5), ym - hh, z), Vector3(sx * (x - 0.9), ym - hh, z)])
			var id := "armour#chin_" + side
			on.call(id, (rings[3] as Array)[0], Vector3(sx, 0, 0))
			A.call("shell", d.core, rings, [[R, R, R, I, I], [R, R, M, I, I], [G, G, G, I, I], [M, R, M, I, I], [M, M, I, I, I]], [], [true, true], I)
			var a: Array = rings[1]
			var b: Array = rings[2]
			var f: Transform3D = A.call("on", a[1], a[2], b[2], b[1], (a[4] as Vector3).lerp(b[4], 0.5))
			on.call("armour#light_chin_" + side, f.origin, f.basis.y, id)
			A.call("lightbar", d.core, f, 0.2, 1.8)
			var tip: Array = rings[0]
			d.core.boxat(Vector3(0.5, 0.42, 0.16), ((tip[0] as Vector3) + (tip[3] as Vector3)) * 0.5 + Vector3(0, 0, -0.06), EmpireKit.LAMP)
		# Its back: plates either side of the spine, a gold stripe slanted across them, a bay aft.
		var bk := float(d.p("back_armour"))
		if bk > 0.0:
			var rings: Array = []
			for k: Array in [[5.4, 0.0], [9.6, 0.8], [11.2, 0.8], [15.0, 0.0], [20.8, 0.0]]:
				var ring: Array = []
				for q: Array in [[0.045, 0.1], [0.07, 0.55], [0.125, 0.6], [0.16, 0.45], [0.185, 0.05]]:
					var z := _z(d, float(k[0]) - float(k[1]) * (float(q[0]) - 0.1) * 14.0)
					var t := float(q[0]) if sx > 0.0 else 1.0 - float(q[0])
					ring.append(h.pt(z, t) + h.nrm(z, t) * float(q[1]) * bk)
				rings.append(ring)
			var id := "armour#back_" + side
			on.call(id, h.pt(_z(d, 12.0), 0.11 if sx > 0.0 else 0.89), Vector3.UP)
			A.call("shell", d.core, rings, [[I, R, R, M, I], [G, G, G, G, I], [I, R, R, M, I], [I, M, M, R, I]], [4], [true, true], I)
			var a: Array = rings[3]
			var b: Array = rings[4]
			var f: Transform3D = A.call("on", a[1], a[2], b[2], b[1], (a[4] as Vector3).lerp(b[0], 0.5) - Vector3(0, 3, 0))
			on.call("armour#bay_back_" + side, f.origin, f.basis.y, id)
			A.call("bay", d.core, f.translated_local(Vector3(0, 0.2, 0)), 1.7, 3.6, 6, bl, I)   # (proud of the back's curve)
	# The engines' casings.
	var ck := float(d.p("cowl_size"))
	if ck > 0.0:
		var engs: Array = d.lay["engines"]
		for i in engs.size():
			var e: Array = engs[i]
			var sx := signf(float(e[0]))
			var id := "armour#cowl%d" % i
			var r := float(e[3]) * 1.13 * ck
			var z0 := _z(d, COWL_Z if i < 2 else COWL_Z + 2.4) + float(d.p("engine_shift")) * S
			on.call(id, Vector3(float(e[0]), float(e[1]), z0 + 6.0), Vector3(sx, 0, 0), "engines#%d" % i)
			A.call("cowl", d.core, float(e[0]), float(e[1]), z0, _z(d, 25.4) + float(d.p("engine_shift")) * S, r, sx, M, R, G)
	d.use("hull")


## Its three landing legs, each a part of its own (folded into its bay in flight; ShipRig swings them out).
static func _legs(d: ShipKit.Design, h: ShipKit.Hull, f: Dictionary, ids: Array) -> void:
	var keel := 0.0   # (the ground as far under the keel as it was)
	if not bool(f["same"]):
		var lo := INF
		var lo0 := INF
		for i in (f["secs"] as Array).size():
			lo = minf(lo, float(f["secs"][i][3]))
			lo0 = minf(lo0, float(f["base"][i][3]))
		keel = (lo - lo0) * S
	d.lay["ground"] = GROUND + keel - float(d.p("stance"))
	for i in LEGS.size():
		var l: Array = LEGS[i]
		var x := float(l[0]) * float(d.p("leg_spread"))
		var z := _z(d, _scl(float(l[1]), -2.5, float(d.p("leg_reach"))))
		var id := "fittings#leg%d" % i
		d.use(id)
		ids.append(id)
		d.joint("hull", id, Vector3(x, h.bot(z), z), Vector3.DOWN, Vector3.FORWARD)
		ShipKit.leg(d, h, x, z, 0.42, -1.0)


## The hull as meshes (made once a run, shared): its rig's entry - "full" (as it flies), "core" (without its
## legs), "glass", "parts", "lay", "box".
static func meshes() -> Dictionary:
	if _entry.is_empty():
		var a: Dictionary = CosmosShip.hull_arrays()
		var e := {}
		for key in ["full", "core"]:
			var mesh := ArrayMesh.new()
			mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a[key])
			mesh.set_meta("verts", a["solid"])        # (its shape, landed: CosmosHullGrid's solid)
			mesh.set_meta("solid_id", "ship:yours:decks")   # (the two-deck hull: its own solid - not one made from the old one)
			mesh.set_meta("seal", seal())             # (the tail's doorway closed - open only while its ramp's down)
			e[key] = mesh
		LodKit.later(e["full"], [a["full"]], 0, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		var glass := ArrayMesh.new()
		glass.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a["glass"])
		glass.set_meta("hull_verts", a["glass"][Mesh.ARRAY_VERTEX])   # (its windows solid too: CosmosHullGrid)
		e["glass"] = glass
		var parts: Array = []
		for p: Dictionary in a["parts"]:
			var pm := ArrayMesh.new()
			pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p["arrays"])
			parts.append({"name": p["name"], "mesh": pm, "at": p["at"], "parent": p["parent"], "moves": p["moves"]})
		e["parts"] = parts
		e["cid"] = "ship_yours"   # (its clips: ControlClips)
		e["lay"] = a["lay"]
		e["box"] = a["box"]
		_entry = e
	return _entry


## The tail's doorway as two triangles (ship space): what closes it for the hull's
## solid (CosmosHullGrid) - the door itself is the inside's.
static func seal() -> PackedVector3Array:
	var z: float = HULL[HULL.size() - 1][0]
	var x: float = DOOR[0]
	var a := Vector3(-x, DOOR[1], z)
	var b := Vector3(x, DOOR[1], z)
	var c := Vector3(x, DOOR[2], z)
	var d := Vector3(-x, DOOR[2], z)
	return PackedVector3Array([a, b, c, a, c, d])


# --- Flown by others: a Minoan's own Atrapos (CosmosNpcShip - ShipDesigns.hull_of's `minoan`) ----------------------

## Is the hull made (its build on a worker - CosmosShip.start_hull - started if not)? An NPC's is launched once it is.
static func npc_ready() -> bool:
	CosmosShip.start_hull()
	return CosmosShip.hull_ready()


## The hull into `root` as another's ship flies it: its holder ("Hull" - what banks, what ShipRig poses) with the body
## and the windows, its legs rigged - the same meshes as yours (shared). Outside only: no rooms fitted (its mesh has no
## "shell" - CosmosNpcInterior leaves it shut). Returns the engine nozzles' positions.
static func place_npc(root: Node3D) -> Array:
	var ms := meshes()
	var holder := Node3D.new()
	holder.name = "Hull"
	root.add_child(holder)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = ms["full"]
	body.material_override = EmpireKit.mat("hull")
	holder.add_child(body)
	LodDriver.bind(body)
	var gl := MeshInstance3D.new()
	gl.name = "Glass"
	gl.mesh = ms["glass"]
	gl.material_override = EmpireKit.canopy()
	gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	holder.add_child(gl)
	ShipRig.attach(holder, body, ms)
	var out: Array = []
	for en: Array in ms["lay"]["engines"]:
		out.append(Vector3(en[0], en[1], en[2]))
	return out
