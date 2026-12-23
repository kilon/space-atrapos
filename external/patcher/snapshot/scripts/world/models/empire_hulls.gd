class_name EmpireHulls
extends RefCounted
## The empires' ships (the 3D game's other ships: traders, patrols, raiders), each empire's from its
## reference sheet (external/images/<empire>_ships_1.png) in its look (EmpireKit: colours, emblem, frieze),
## built with the ships' kit (ShipKit) at their true size:
##   Athens - marble and navy, scythe wings curving forward, the owl; the big ones carry a temple's colonnade;
##   Sparta - an iron frame under cream and crimson plates, the lambda on an eight-sided shield, swept wings,
##     guns along its sides;
##   Minoa - cream and red, twin prow horns, the double axe's blades for wings;
##   Mycenae - blocks of stone banded in gold, boar's tusks at the bow, a gold dome with the rosette;
##   Ionia - marble and lapis, an Ionic column across the hull, volutes at the tips of its curling wings;
##   the Cyclades - one smooth piece of white marble, a curled prow, oars of ribs, the spiral;
##   the Sea Peoples - dark iron and red, scythes, bone spikes, a tattered sail, the skull;
##   and the independents' plain grey hulls.
## A design is small (fighters, patrols, raiders) or big (the traders), in two variants. Every one is a ship
## you could board: a smooth armoured hull, its engines, its lights; a doorway in its stern whose door lets
## down as a boarding ramp (a narrow boarding stair on the small ones), landing legs that swing out of their
## bays, wings that fold up for the ground - the moving parts posed by ShipRig - and room inside for its
## rooms (TraderInteriorLook fits them in its fuselage, a boarding bay at the door).
## Each is made on a worker (`warm`) once a size and shared by every ship that wears it: in flight one mesh
## (+ its glass), landed its body and its parts.

const SMALL := 13.0            # the half length (m) Morpheas shows a small design at - a big one
const BIG := 40.0
## The half length (m) under which a small design's body keeps its height (not its length or width): standing room in
## the smallest fighters' rooms (_body_of).
const STAND_S := 13.2
## How much finer a faceted small body's bow is drawn at a patrol's size (16.5 m half length and over) than a fighter's.
const FACET_BOW := 0.35
## A patrol-sized round body's height against its width (15 - 20 m half length): low enough that its rooms stay one
## deck (a second deck in a small dome leaves no way two abreast past its stair).
const SMALL_BULB_H := 0.84
const TALL_HATCH := 7.0        # m: the cargo hatch's height on the big ones (freighters, haulers: tall holds, containers three high)
const TALL_HATCH_REACH := 40.0 # m: a half length from which a ship's that big
const HATCH_LOW := 2.5         # m: the lowest a cargo hatch is made, under wings that cross a taller one (a container through, TraderInteriorLook.HATCH_PASS) - _hatch_fitted
const HATCH_AT := 0.45         # a big ship's cargo hatch: this far from its nose to its stern (its hold's - TraderInteriorLook)
const VARIANTS := 2
const BIG_KINDS := ["trader", "freighter", "hauler"]

## A design's properties (AssetProps - Morpheas's Properties tab), each at a default that is the design as the game
## makes it (x 1, 0, or "the design's own"): the whole ship's - its insides, what the rooms inside it need of it
## (TraderInteriorLook shares them: the insides fitted in the hull these make) - and its parts' (PARTS: each part's
## own; AssetParts adds each one's shape and warp).
const PROPS := [
	["Insides", [
		["door_width", 1.0, 0.6, 1.6, "The stern doorway's width (x its own): the ramp, the passage and the rooms' doors with it."],
		["door_height", 1.0, 0.85, 1.3, "The stern doorway's height (x its own)."],
		["sill_height", 0.0, -0.3, 0.6, "The deck raised (over 0) or lowered (m): the doorway's sill and the floor inside."],
		["headroom", 0.0, 0.0, 2.0, "Room over the deck (m): the hull taller to give it - the rooms inside taller with it."],
		["beam", 0.0, 0.0, 3.0, "Room across the deck (m): the hull wider to give it - the rooms inside wider with it."],
	]],
	["Whole ship", [
		["mirror_gap", 0.0, 0.0, 0.5, "The parts set either side (wings, engines) moved out from the middle (x its length)."],
		["paint_scheme", 0, ["the empire's own", "plain", "banded", "dark"], "Its paint: the empire's, plain hull colour, banded, or dark."],
	]],
	["Lights", [
		["running_lights", 0, ["the design's own", "none"], "The running lights and lamps all over it."],
	]],
]

## Its parts (AssetParts): [id, label, the Parts browser's category, its own properties].
const PARTS := [
	["hull", "Hull", "Ship hulls", [
		["Frame", [
			["frame_width", 1.0, 0.5, 2.0, "The main frame's width (x the design's own)."],
			["frame_height", 1.0, 0.5, 2.0, "The main frame's height (x the design's own)."],
			["nose_length", 1.0, 0.6, 1.6, "How far forward the nose reaches (x its own)."],
			["tail_length", 1.0, 0.6, 1.4, "How far back the tail reaches (x its own)."],
			["nose_taper", 1.0, 0.3, 2.0, "The nose narrower (under 1) or blunter (over 1) towards its tip."],
			["tail_taper", 1.0, 0.3, 2.0, "The tail narrower (under 1) or fuller (over 1) towards the stern."],
			["belly_depth", 1.0, 0.5, 2.0, "How deep the belly hangs under the frame's middle."],
			["spine_lift", 0.0, -0.05, 0.05, "The frame's middle line raised or lowered (a hump or a sag)."],
			["top_squareness", 1.0, 0.5, 2.0, "The upper half rounder (under 1) or squarer (over 1)."],
			["keel_squareness", 1.0, 0.5, 2.0, "The lower half rounder (under 1) or squarer (over 1)."],
		]],
		["Plating", [
			["plate_columns", 1.0, 0.4, 2.5, "How many armour plates along the hull (x its own)."],
			["plate_gap", 1.0, 0.0, 4.0, "The gaps between the plates (x their own)."],
			["band_width", 1.0, 0.3, 3.0, "How wide the bands round the hull are (x their own)."],
			["strip_width", 1.0, 0.3, 3.0, "How wide the strips along the hull are (x their own)."],
			["lamp_spacing", 1.0, 0.4, 3.0, "How far apart the lamps along its flanks are (x their own)."],
			["lamp_height", 0.0, -0.1, 0.1, "The flanks' lamps higher (under 0) or lower (over 0) round the hull."],
		]],
	]],
	["cockpit", "Cockpit", "Ship cockpits", [
		["Canopy", [
			["cockpit_type", 0, ["the design's own", "long", "wide", "bubble", "armoured"], "The cockpit's glass: its shape, or none (armoured)."],
			["canopy_ribs", 3, 2, 8, "The ribs across the canopy's glass."],
			["canopy_frame", 1.0, 0.3, 3.0, "How heavy the canopy's frame is (x its own: thin - the view between)."],
			["rib_depth", 0.04, 0.0, 0.2, "How far the canopy's ribs stand off the glass (m)."],
			["spine_rib", 1.0, 0.0, 3.0, "The rib along the canopy's middle (x its own; 0 none)."],
			["side_rails", 1.0, 0.0, 3.0, "The rails along the canopy's sides (x their own; 0 none)."],
		]],
		["Seats", [
			["seats", 0, ["the design's own", "one", "two"], "The seats in the bridge's cockpit under the glass: the pilot's - and a passenger's beside it where there's room (else in the bridge behind)."],
			["seat_size", 1.0, 0.6, 1.6, "The cockpit's seats' size (x their own)."],
			["seat_recline", 0.0, -0.3, 0.6, "The seats' backs leaning further back (rad)."],
			["seat_height", 0.0, -0.2, 0.3, "The seats' dais raised or lowered (m) - the pilot's eyes with it."],
			["headrest_size", 1.0, 0.0, 2.0, "The headrests (x their own; 0 none)."],
			["seat_position", 0.52, 0.3, 0.9, "Where the pilot sits under the canopy (its front 0 .. its back 1): forward, the glass all round - as far back as the way in from the bridge leaves room for."],
		]],
		["Console", [
			["console_size", 1.0, 0.4, 1.6, "The console before the seats (x its own)."],
			["console_tilt", -0.5, -1.2, 0.2, "How far the console leans back (rad)."],
			["console_position", 0.2, 0.05, 0.5, "How far before the seats the console stands (more: further forward)."],
			["cockpit_lamp", 1.0, 0.0, 4.0, "The lamp over the console (x its own; 0 none)."],
		]],
	]],
	["wings", "Wings", "Ship wings", [
		["Planform", [
			["wing_type", 0, ["the design's own", "delta", "swept", "straight", "forward swept", "none"], "The wings' type."],
			["wing_span", 1.0, 0.4, 2.0, "How far the wings reach out (x their own)."],
			["wing_sweep", 0.0, -0.5, 0.5, "Their tips swept back (over 0) or forward (under 0), as much of the span."],
			["wing_dihedral", 0.0, -0.4, 0.4, "Their tips raised (over 0) or lowered (under 0), as much of the span."],
			["wing_chord", 1.0, 0.4, 2.0, "How wide the wings are front to back (x their own)."],
			["root_chord", 1.0, 0.4, 2.0, "How wide they are at the root (x their own)."],
			["tip_chord", 1.0, 0.2, 3.0, "How wide they are at the tips (x their own)."],
			["wing_tiers", 1, 1, 3, "Wings stacked one over another each side."],
		]],
		["Profile", [
			["wing_thickness", 1.0, 0.4, 2.5, "How thick the wings are (x their own)."],
			["tip_thickness", 1.0, 0.2, 3.0, "How thick they are at the tips (x their own)."],
			["edge_flatness", 0.55, 0.1, 1.0, "How flat the wings' edges are (a blade's edge .. a slab's)."],
			["tip_droop", 0.0, -0.3, 0.3, "The tips curving down (over 0) or up, more the further out."],
			["wing_curl", 0.0, -0.4, 0.4, "The tips curving back (over 0) or forward, more the further out."],
			["inlay", 1.0, 0.0, 3.0, "The inlaid stripe along the wings (x its own; 0 none)."],
			["tip_light", 1.0, 0.0, 4.0, "The running lights at the tips (x their own; 0 none)."],
		]],
		["Mounting", [
			["wing_position", 0.0, -0.3, 0.3, "The wings moved forward (under 0) or back (over 0), as much of the length."],
			["wing_height", 0.0, -0.1, 0.1, "The wings moved down (under 0) or up (over 0), as much of the length."],
		]],
	], ["L", "R", "canard"]],
	["engines", "Engines", "Ship engines", [
		["Engine", [
			["engine_size", 1.0, 0.5, 2.0, "The engines' girth (x their own)."],
			["engine_length", 1.0, 0.5, 1.5, "The engines' length forward of their nozzles (x their own)."],
			["engine_sides", 20, 6, 32, "The sides round each engine: smooth, or faceted."],
			["intake_size", 1.0, 0.3, 1.4, "The intakes at their fronts (x their own)."],
			["cowl_bulge", 1.0, 0.8, 1.4, "How full the cowls are (x their own)."],
			["hoop_size", 1.0, 0.0, 3.0, "The gold hoops round them (x their own)."],
		]],
		["Nozzle", [
			["nozzle_flare", 1.0, 0.6, 1.5, "How wide the nozzles open (x their own)."],
			["throat_size", 1.0, 0.3, 2.0, "The lit throats (x their own)."],
			["nozzle_petals", 10, 4, 20, "The plates round each nozzle's rim."],
			["petal_length", 1.0, 0.3, 2.5, "How long the nozzles' plates are (x their own)."],
			["petal_angle", 0.12, -0.3, 0.6, "How far the nozzles' plates splay out (rad)."],
		]],
		["Fins and place", [
			["extra_fins", 0, 0, 8, "Radiator fins added round each engine."],
			["fin_length", 1.0, 0.3, 3.0, "The radiator fins' length (x their own)."],
			["fin_height", 1.0, 0.3, 3.0, "The radiator fins' height (x their own)."],
			["engine_spread", 0.0, -0.5, 1.0, "The engines either side moved out (over 0) or in, as much of where they are."],
			["engine_lift", 0.0, -0.1, 0.1, "The engines moved up or down, as much of the length."],
			["engine_shift", 0.0, -0.2, 0.2, "The engines moved forward (under 0) or back, as much of the length."],
		]],
	], ["0", "1", "2", "pylon"]],
	["emblem", "Emblems", "Ship emblems", [
		["Emblem", [
			["emblem_size", 1.0, 0.0, 2.5, "The emblems' size (x their own; 0 none)."],
			["emblem_top_size", 1.0, 0.0, 3.0, "The emblem on its back (x its own; 0 none)."],
			["emblem_flank_size", 1.0, 0.0, 3.0, "The emblems on its flanks (x their own; 0 none)."],
			["emblem_sides", 32, 3, 48, "The emblem's sides: a disc, or a polygon."],
			["emblem_depth", 0.06, 0.0, 0.4, "How far the emblem stands off the hull (m)."],
			["emblem_tilt", 0.0, -0.8, 0.8, "The emblems tilted forward or back (rad)."],
		]],
		["Rim", [
			["emblem_rim", 1.0, 0.0, 4.0, "How wide the rim round the emblem is (x its own)."],
			["rim_height", 1.0, 0.0, 4.0, "How far the rim stands off the hull (x its own)."],
			["rim_sides", 28, 3, 48, "The rim's sides: round, or a polygon."],
			["rim_zone", 0, ["the design's own", "gold", "steel", "iron", "accent"], "The rim's metal or paint."],
			["emblem_sink", 1.0, 0.0, 3.0, "How deep the emblem's base sinks into the hull (x its own)."],
		]],
		["Placing", [
			["emblem_shift", 0.0, -0.3, 0.3, "The emblems moved forward (under 0) or back (over 0), as much of the length."],
			["emblem_side_position", 0.0, -0.15, 0.15, "The flanks' emblems moved up (under 0) or down round the hull."],
			["emblem_pairs", 0, 0, 3, "More emblems in a row behind each."],
			["emblem_top_shift", 0.0, -0.3, 0.3, "The emblem on its back moved forward or back alone, as much of the length."],
		]],
	], ["0", "1", "2", "shield"]],
	["fittings", "Fittings", "Ship fittings", [
		["Gear", [
			["leg_size", 1.0, 0.5, 2.0, "The landing legs' size (x their own)."],
			["stance", 0.0, -0.5, 1.5, "How high it stands on its legs (m more)."],
			["bay_size", 1.0, 0.5, 2.0, "The legs' bays and doors (x their own)."],
			["leg_spread", 1.0, 0.5, 1.5, "The legs either side further out (x where they are)."],
		]],
		["Thrusters and vents", [
			["thruster_size", 1.0, 0.3, 2.5, "The manoeuvring thrusters' size (x their own)."],
			["thruster_shift", 0.0, -0.2, 0.2, "The thrusters moved forward or back, as much of the length."],
			["vent_size", 1.0, 0.3, 2.5, "The vents' size (x their own)."],
			["vent_position", 0.42, 0.0, 0.7, "Where the vents are along the hull (the middle 0 .. the stern 1)."],
			["conduit", 0, ["the design's own", "along the shoulders", "none"], "The conduits along its shoulders."],
			["conduit_width", 1.0, 0.3, 3.0, "The conduits' width (x their own)."],
			["hatch", 0, ["the design's own", "a hatch on its back", "none"], "A hatch on its back."],
		]],
		["Lights and sensors", [
			["light_size", 1.0, 0.3, 3.0, "The running lights' size (x their own)."],
			["nav_light_position", 0.2, -0.6, 0.6, "Where the red and green lights are along it (the nose -1 .. the stern 1)."],
			["strobe_size", 1.0, 0.0, 3.0, "The white strobe on its back (x its own; 0 none)."],
			["beacon_size", 1.0, 0.0, 3.0, "The red beacon under it (x its own; 0 none)."],
			["light_flash", 0.3, 0.0, 1.0, "How brightly the strobe flashes."],
			["chin_sensor", 1.0, 0.0, 2.5, "The sensor blister under the chin (x its own; 0 none)."],
			["chin_light", 1.0, 0.0, 4.0, "The sensor's light (x its own; 0 none)."],
			["aerial_length", 1.0, 0.0, 3.0, "The aerial's length (x its own; 0 none)."],
			["aerial_tilt", 0.25, -1.0, 1.0, "How far the aerial leans back (under 0: forward)."],
		]],
	], ["leg", "thruster", "vent", "hatch", "conduit", "sensor", "light", "aerial", "windows", "radar", "door", "lamps", "cargo", "gun",
		"deck", "dome", "hall", "keep", "temple", "column", "roof", "volute", "mast", "sail"]],
	["horns", "Horns", "Ship horns", [
		["Reach", [
			["horn_length", 1.0, 0.3, 2.5, "How far the horns reach from their roots (x their own): the prow's horns, tusks, rams and spikes."],
			["horn_spread", 0.0, -0.5, 0.5, "Their tips spread outward (over 0) or drawn in (under 0), as much of their length."],
			["horn_rise", 0.0, -0.6, 0.6, "Their tips curving up (over 0) or down (under 0), more the further out."],
			["horn_sweep", 0.0, -0.5, 0.5, "Their tips swept back (over 0) or thrust forward (under 0), as much of their length."],
			["horn_spiral", 0.0, 0.0, 0.3, "A twist round their line, like a ram's horn (as much of their length)."],
			["horn_position", 0.0, -0.2, 0.2, "The horns moved forward (under 0) or back (over 0), as much of the ship's length."],
			["horn_height", 0.0, -0.1, 0.1, "The horns moved down (under 0) or up (over 0), as much of the ship's length."],
		]],
		["Girth", [
			["horn_thickness", 1.0, 0.3, 3.0, "How thick the horns are (x their own)."],
			["horn_tip_width", 1.0, 0.2, 4.0, "How thick their tips are (x their own): sharp, or blunt."],
			["horn_sides", 0, ["the design's own", "six", "ten", "sixteen", "twenty-four"], "The sides round each horn: faceted, or smooth."],
			["horn_pairs", 0, 0, 2, "More horns beside each one, smaller, set above it."],
		]],
		["Finish", [
			["horn_colour", 0, ["the design's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The horns' colour."],
			["horn_tip_colour", 0, ["the design's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The colour of their tips."],
			["horn_tip_share", 1.0, 0.0, 3.0, "How much of each horn is its tip's colour (x its own)."],
			["horn_collar", 1.0, 0.0, 3.0, "The collar round each horn's root (x its own; 0 none)."],
			["horn_collar_length", 1.0, 0.2, 4.0, "How long the collars are (x their own)."],
			["horn_bands", 0, 0, 6, "Gold rings round each horn."],
			["horn_knob", 0.0, 0.0, 3.0, "A ball on each horn's tip (x its root's girth; 0 none)."],
		]],
	], ["L", "R", "prow", "ram", "spine", "spike"]],
	["fins", "Fins", "Ship fins", [
		["Planform", [
			["fin_span", 1.0, 0.3, 2.5, "How far the fins reach from their roots (x their own): the small wings over the engines, the tail fins."],
			["fin_chord", 1.0, 0.3, 2.5, "How wide the fins are front to back (x their own)."],
			["fin_tip_chord", 1.0, 0.0, 3.0, "How wide they are at their tips (x their own): pointed, or square."],
			["fin_rake", 0.0, -0.6, 0.6, "Their tips raked back (over 0) or forward (under 0), as much of their span."],
			["fin_cant", 0.0, -0.8, 0.8, "The fins leaning outward (over 0) or inward (under 0), in radians."],
			["fin_curve", 0.0, -0.5, 0.5, "The fins curving back (over 0) or forward along their span, more towards the tips."],
			["fin_count", 1, 1, 3, "Fins one before another on each root."],
		]],
		["Profile", [
			["fin_thickness", 1.0, 0.3, 3.0, "How thick the fins are (x their own)."],
			["fin_tip_thickness", 1.0, 0.2, 4.0, "How thick they are at their tips (x their own)."],
			["fin_flatness", 0.55, 0.1, 1.0, "How flat their edges are (a blade's edge .. a slab's)."],
			["fin_colour", 0, ["the design's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The fins' colour."],
			["fin_edge_colour", 0, ["the design's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The colour of their edges."],
			["fin_tip_lamp", 0.0, 0.0, 3.0, "A white lamp on each fin's tip (x its own size; 0 none)."],
		]],
		["Mounting", [
			["fin_shift", 0.0, -0.2, 0.2, "The fins moved forward (under 0) or back (over 0), as much of the ship's length."],
			["fin_lift", 0.0, -0.1, 0.1, "The fins moved down (under 0) or up (over 0), as much of the ship's length."],
			["fin_inset", 0.0, -0.1, 0.1, "The fins moved out (over 0) or in (under 0), as much of the ship's length."],
		]],
	], ["L", "R"]],
	["plating", "Plating", "Ship plating", [
		["Run", [
			["plating_from", 0.0, -0.3, 0.3, "Where each run of plates starts, moved forward (under 0) or back, as much of the length."],
			["plating_to", 0.0, -0.3, 0.3, "Where each run of plates ends, moved forward (under 0) or back, as much of the length."],
			["plating_top", 0.0, -0.1, 0.1, "Each run's upper edge moved up (under 0) or down round the hull."],
			["plating_bottom", 0.0, -0.1, 0.1, "Each run's lower edge moved up (under 0) or down round the hull."],
			["plating_shift", 0.0, -0.1, 0.1, "Each run moved up (under 0) or down round the hull, whole."],
			["plating_rows", 0, 0, 3, "More rows of plates round the hull in each run."],
			["plating_taper", 0.0, 0.0, 0.8, "The plates narrower round the hull towards the run's ends."],
		]],
		["Plates", [
			["plating_lift", 1.0, 0.0, 4.0, "How far the plates stand off the hull (x their own)."],
			["plating_bevel", 0.0, 0.0, 0.45, "The plates' edges bevelled: their faces drawn in from their rims."],
			["plating_stagger", 0.0, 0.0, 0.5, "Every other plate moved round the hull, as much of a plate: laid like bricks."],
			["plating_wave", 0.0, 0.0, 1.0, "The plates standing off unevenly, some higher than others."],
			["plating_rivets", 0.0, 0.0, 3.0, "Rivets at the plates' corners (x their own size; 0 none)."],
		]],
		["Pattern", [
			["plating_pattern", 0, ["the design's own", "every plate", "every other one", "one in three"], "Which plates are there."],
			["plating_missing", 0.0, 0.0, 0.8, "Plates knocked off here and there (as much of them)."],
			["plating_colour", 0, ["the design's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The plates' colour."],
			["plating_trim", 0, ["the plates' own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The colour of the plates' edges."],
		]],
	], ["0", "1", "band", "line"]],
	["armour", "Armour", "Ship armour", [
		["Hull", [
			["armour_height", 1.0, 0.0, 2.5, "How far all the armour stands off the hull (x its own; 0 none)."],
			["shoulder_armour", 1.0, 0.0, 2.0, "The striped armour down its flanks (x its own height; 0 none)."],
			["back_armour", 1.0, 0.0, 2.0, "The blocks along its back (x their own height; 0 none)."],
			["chin_armour", 1.0, 0.0, 1.0, "The prongs either side of its bow (as much of their length; 0 none)."],
			["bay_lights", 2, 0, 4, "Lit bars in each machinery bay."],
			["hull_frieze", 1.0, 0.0, 1.6, "The frieze along its flanks (x its own width; 0 none)."],
			["armour_colour", 0, ["the empire's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The armour's colour."],
			["armour_second", 0, ["the empire's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The colour of the armour's end plates."],
			["armour_stripe", 0, ["the empire's own", "the hull's colour", "its accent", "gold", "iron", "its second accent", "steel"], "The colour of the armour's slanted stripes."],
			["stripe_slant", 1.0, -2.0, 3.0, "How far the shoulders' stripes slant (x their own; below 0 the other way)."],
			["armour_gaps", 1.0, 0.0, 3.0, "The dark gaps between the armour's plates (x their own)."],
		]],
		["Engines and wings", [
			["cowl_size", 1.0, 0.0, 1.4, "The engines' armoured casings (x their own size; 0 none)."],
			["wing_armour", 1.0, 0.0, 3.0, "The plates on the wings' edges, with their frieze and emblem (x their own height; 0 none)."],
			["wing_plates", 8, 3, 14, "The plates along each edge of a wing."],
			["wing_emblem", 1.0, 0.0, 1.3, "The emblem on each wing (x its own size; 0 none)."],
		]],
	], ["shoulder", "back", "chin", "bay", "light", "cowl", "frieze"]],
]


const DRESS := preload("res://scripts/world/models/ship_dress.gd")   # (the armour over the skin)

static var _cache := {}        # key -> {task, out: [the design - ShipKit.finish's], meshes...}


static func _key(emp: String, big: bool, v: int, reach := -1.0, vid := 0) -> String:
	if reach < 0.0:
		reach = BIG if big else SMALL
	# (plain in the game, cages in Morpheas or for a variant - never one served for the other: ec_edited.gd)
	var mode := "cage" if vid != 0 or bool(load("res://scripts/world/ecurve/ec_edited.gd").cages()) else "plain"
	return "%s|%d|%d|%d|%s%s" % [emp, int(big), v, roundi(reach * 10.0), mode, "" if vid == 0 else "|v%d" % vid]


## The kind Morpheas names a ship by (its "ship" entry's kind: empire, size, design) - its variants'
## (scripts/world/assets/variants.gd): the size its class (`cls`: CosmosHull's - a pirate's fighter a fighter), else the
## class whose true size is `reach`, else small / big.
static func kind_of(emp: String, big: bool, v: int, reach: float, cls := "") -> Dictionary:
	const SIZES := ["fighter", "patrol", "shuttle", "trader", "freighter", "hauler"]
	var size := "fighter" if cls == "pirate" else cls
	if not size in SIZES:
		size = ""
		for c in SIZES:
			if roundi(CosmosHull.size_of(c, emp) * 110.0) == roundi(reach * 10.0) and (c in ["shuttle", "trader", "freighter", "hauler"]) == big:
				size = c
				break
	if size == "":
		size = "big" if big else "small"
	return {"emp": emp, "size": size, "design": str(v + 1)}


## Which of the design's variants a ship with `seed` is ({id, recipe, params} - id 0: the Original).
static func variant_of(emp: String, big: bool, v: int, reach: float, seed: int, cls := "") -> Dictionary:
	var k := kind_of(emp, big, v, reach, cls)
	return load("res://scripts/world/assets/variants.gd").pick("empire_hulls", k, seed, ["emp", "size", "design"])   # ("cage": a running game's older, triangle-mesh entries are passed over)


## The designs made again from here (yours too: its cached hull dropped, made again when next asked) - after a change
## to the cages' code. Ships already flying keep theirs.
static func remake() -> void:
	MinoanShip._entry = {}
	if CosmosShip._arrays_task < 0:
		CosmosShip._arrays = {}


static func _emp(empire: String) -> String:
	return empire if EmpireKit.LOOKS.has(empire) else ""


## Starts the builds of an empire's ships (and the raiders', the independents') on workers: the designs
## that fly most - its warships (its patrols; the raiders'), its traders' (ShipDesigns.hull_of: each design
## its own size and variant) - the others when one's about to launch (`ready`).
static func warm(empires: Array) -> void:
	for e in empires:
		var emp := _emp(str(e))
		var keys := ["fighter", "interceptor", "gunship"] if str(e) == "pirates" else ["fighter", "interceptor", "gunship", "frigate", "trader"]
		var seen := {}
		for id in ShipDesigns.ids():
			var t: Dictionary = ShipDesigns.types()[id]
			if t.get("capital", false) or not (str(t.get("class", "")) in keys or str(t.get("role", "")) in keys):
				continue
			if ShipDesigns.owner_of(id) != str(e) and not (emp == "" and ShipDesigns.owner_of(id) == "independent"):
				continue
			var h := ShipDesigns.hull_of(id)
			if h["minoan"]:
				continue   # (MinoanShip's hull: made once, for you and for them - CosmosShip.start_hull)
			var big: bool = CosmosHull.DESIGN.get(h["kind"], h["kind"]) in BIG_KINDS
			var k := _key(_emp(str(h["emp"])), big, int(h["variant"]), float(h["reach"]))
			if seen.has(k):
				continue
			seen[k] = true
			if OS.has_feature("web"):
				_later.append([_emp(str(h["emp"])), big, int(h["variant"]), float(h["reach"])])   # (a browser: one at a time once the game's in - pump; a dozen at once held its main thread back)
			else:
				_start(_emp(str(h["emp"])), big, int(h["variant"]), float(h["reach"]))


static var _later: Array = []
static var _pumped := -1


## (A browser; Cosmos, a few times a second once it's built) The next queued design
## started when the last is done - unless something has asked for it already.
static func pump() -> void:
	if _pumped >= 0 and not Jobs.done(_pumped):
		return
	_pumped = -1
	while not _later.is_empty():
		var q: Array = _later.pop_front()
		if _cache.has(_key(q[0], q[1], q[2], q[3])):
			continue
		_pumped = int(_start(q[0], q[1], q[2], q[3])["task"])
		return


static func _start(emp: String, big: bool, v: int, reach: float, vr := {}) -> Dictionary:
	var vid := int(vr.get("id", 0))
	var k := _key(emp, big, v, reach, vid)
	if _cache.has(k) and int(_cache[k].get("rsig", 0)) == hash(vr.get("recipe", {})):
		return _cache[k]
	var entry := {"task": -1, "out": [], "full": null, "rsig": hash(vr.get("recipe", {}))}   # (its recipe saved again: made again)
	_cache[k] = entry
	var out: Array = entry["out"]
	var props := {}
	if vid > 0:
		props = (vr.get("params", {}) as Dictionary).duplicate()
		props["recipe"] = vr.get("recipe", {})
	entry["task"] = Jobs.add(func(): out.append(design(emp, big, v, reach, props)), false, "ship design")
	return entry


## A design's meshes (waited for if it isn't made): its cache entry - "full" (the ship as it flies), "core"
## (its body without what moves), "glass", "parts" ([{name, mesh, at, parent, moves}]), "lay", "box".
static func _meshes(emp: String, big: bool, v: int, reach: float, vr := {}) -> Dictionary:
	var e := _start(emp, big, v, reach, vr)
	if int(e["task"]) >= 0:
		Jobs.wait(int(e["task"]))
		e["task"] = -1
	if e["full"] == null:
		var dz: Dictionary = e["out"][0]
		var solid_id := "ship:" + _key(emp, big, v, reach, int(vr.get("id", 0)))   # (a variant: its own shape)
		for key in ["full", "core"]:
			var m := ArrayMesh.new()
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dz[key])
			m.set_meta("verts", dz["solid"])       # (its shape as it stands landed: CosmosHullGrid's solid)
			m.set_meta("shell", dz["shell"])       # (its fuselage's skin: the rooms inside it - CosmosNpcInterior)
			m.set_meta("solid_id", solid_id)       # (one solid for both: the grid's made once)
			e[key] = m
		LodKit.later(e["full"], [dz["full"]], 0, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		LodKit.later(e["core"], [dz["core"]], 0, true)   # (landed too: a port's ships, a field's, seen from far)
		e["glass"] = null
		if not (dz["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			var g := ArrayMesh.new()
			g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, dz["glass"])
			g.set_meta("hull_verts", dz["glass"][Mesh.ARRAY_VERTEX])   # (its canopy solid too: CosmosHullGrid)
			e["glass"] = g
		var parts: Array = []
		for p: Dictionary in dz["parts"]:
			var pm: ArrayMesh = null
			if not (p["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				pm = ArrayMesh.new()
				pm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, p["arrays"])
			parts.append({"name": p["name"], "mesh": pm, "at": p["at"], "parent": p["parent"], "moves": p["moves"]})
		e["parts"] = parts
		e["cid"] = (load("res://scripts/world/life/control_rig.gd") as GDScript).call("ship_id", emp, big, v)   # (its clips: ControlClips)
		e["cockpit"] = null
		var ca: Array = dz.get("cockpit", [])
		if not ca.is_empty() and not (ca[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			var cm := ArrayMesh.new()   # (the bridge's cockpit under the glass: its seats, dais, console - _bridge)
			cm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, ca)
			e["cockpit"] = cm
		e["lay"] = dz["lay"]
		e["box"] = dz["box"]
		e["S"] = dz["S"]
	return e


## True once every design a ship of `empire` and `kind` could wear is made
## (else their builds are started): a ship is launched when its hull is ready,
## not waited for. `variant` (0 or more): only that one (a design id's - ShipDesigns.hull_of).
static func ready(empire: String, kind: String, reach := -1.0, variant := -1) -> bool:
	var emp := _emp(empire)
	var big := kind in BIG_KINDS
	if reach < 0.0:
		reach = CosmosHull.size_of(kind, empire) * 11.0
	var ok := true
	for v in VARIANTS:
		if variant >= 0 and v != variant % VARIANTS:
			continue
		var e := _start(emp, big, v, reach)
		if int(e["task"]) >= 0 and not Jobs.done(int(e["task"])):
			ok = false
		# (its In-game variants too - place() may pick one: unwarmed, the main thread waited 3-6 s for its meshes)
		var k := kind_of(emp, big, v, reach)
		for vr: Dictionary in load("res://scripts/world/assets/variants.gd").in_game("empire_hulls", k, ["emp", "size", "design"]):
			var ev := _start(emp, big, v, reach, vr)
			if int(ev["task"]) >= 0 and not Jobs.done(int(ev["task"])):
				ok = false
	return ok


## Every build done (tests, leaving the game: no task left running).
static func finish() -> void:
	for k in _cache:
		if int(_cache[k]["task"]) >= 0:
			Jobs.wait(int(_cache[k]["task"]))
			_cache[k]["task"] = -1


## A ship of `empire` ("pirates": a raider's) into `root`, `reach` its half length (m): the nozzles'
## places, for their glows. Its holder ("Hull") carries its rig (ShipRig: its legs, ramp and wings posed).
## `cls`: its class (CosmosHull's kind: fighter, hauler...), `copy_seed` its own seed (-1: `seed`) - which of the
## design's variants it is.
static func place(root: Node3D, empire: String, kind: String, reach: float, seed: int, cls := "", copy_seed := -1) -> Array:
	var emp := _emp(empire)
	var big := kind in BIG_KINDS
	var v := absi(seed) % VARIANTS
	var vr := variant_of(emp, big, v, reach, seed if copy_seed < 0 else copy_seed, cls)   # (the design's variants In game, by weight - the same ship always the same one)
	var e := _meshes(emp, big, v, reach, vr)
	var holder := Node3D.new()
	holder.name = "Hull"
	root.add_child(holder)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = e["full"]
	body.material_override = EmpireKit.mat("hull", emp)
	holder.add_child(body)
	LodDriver.bind(body)   # (its levels' slide measured from its box)
	if e["glass"] != null:
		var gl := MeshInstance3D.new()
		gl.name = "Glass"
		gl.mesh = e["glass"]
		gl.material_override = EmpireKit.canopy()
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(gl)
	cockpit(holder, e.get("cockpit"), emp)
	ShipRig.attach(holder, body, e)
	var out: Array = []
	for en: Array in e["lay"]["engines"]:
		out.append(Vector3(en[0], en[1], en[2]))
	return out


## The bridge's cockpit furniture (its seats on their dais, the console - TraderInteriorLook.cockpit_arrays: one set, the
## same flying and aboard) on a placed ship's holder: a child "Cockpit" in the insides' material, seen through the glass
## from near (its pilot sits in it - CosmosSea._pilots, CosmosNpc); none (`mesh` null): none.
static func cockpit(holder: Node3D, mesh: Variant, emp: String) -> void:
	var old := holder.get_node_or_null("Cockpit")
	if old:
		holder.remove_child(old)
		old.queue_free()
	if not mesh is Mesh:
		return
	var ci := MeshInstance3D.new()
	ci.name = "Cockpit"
	ci.mesh = mesh
	ci.material_override = EmpireKit.mat("inside", emp)
	ci.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	ci.visibility_range_end = 260.0
	ci.set_meta("gear", true)   # (not the hull's solid, not its box: CosmosHullGrid, CosmosNpcShip)
	holder.add_child(ci)


## The engines of a ship placed by `place` under `root`: [[x, y, z, radius]...] (its space, m).
static func engines_of(root: Node3D) -> Array:
	var holder := root.get_node_or_null("Hull")
	var rig: Dictionary = holder.get_meta("rig", {}) if holder else {}
	return rig.get("lay", {}).get("engines", [])


# --- The builds ----------------------------------------------------------------------

## [hull arrays, glass arrays] of a design at its nominal size (as it flies: one mesh).


static func build(emp: String, big: bool, v: int) -> Array:
	var dz := design(emp, big, v, BIG if big else SMALL)
	return [dz["full"], dz["glass"]]


## A design, `reach` its half length (m): ShipKit.finish's - its meshes' arrays as it flies and landed, its
## moving parts, its layout.
static func design(emp: String, big: bool, v: int, reach: float, props := {}, split := false) -> Dictionary:
	var E: GDScript = load("res://scripts/world/ecurve/ec_edited.gd")
	if props.has("recipe") and not E.call("cages"):   # (an In-game variant's recipe is laid on the code's cages - the one thing the game makes them for; the rest plain)
		return E.call("with_cages", func(): return design(emp, big, v, reach, props, split))
	var out := _design(emp, big, v, reach, props, split)
	_bridge(out)
	return out


## (design) The design's hull, its parts, its layout - its bridge not yet planned.
static func _design(emp: String, big: bool, v: int, reach: float, props := {}, split := false) -> Dictionary:
	if big and not props.has("hatch_fit") and not props.has("fit_try") and load("res://scripts/world/ecurve/ec_edited.gd").call("cages"):   # (plain meshers: the one build fits its hatch itself)
		return _ec_fitted(emp, v, reach, props, split)
	var d := ShipKit.Design.new()
	d.props = props
	if props.has("fit_try") and d.has_meta("ec"):   # (its hatch fitted with the plain meshers first - _ec_fitted)
		d.core = EmpireKit.Mesher.new()
		d.glass = EmpireKit.Mesher.new()
		d.remove_meta("ec")
	d.split = split   # (in parts: Morpheas's - the game's, one piece)
	d.S = reach
	d.emp = emp
	d.big = big
	d.v = v
	if big:
		d.set_meta("hatch_at", HATCH_AT)   # (a cargo hatch in its starboard flank, into its hold - ShipKit.fuselage, CargoHatch)
		if props.has("hatch_at"):
			d.set_meta("hatch_at", float(props["hatch_at"]))   # (moved clear of its wings - _hatch_fitted)
		if props.has("hatch_h"):
			d.set_meta("hatch_h", float(props["hatch_h"]))   # (lowered under its wings - _hatch_fitted)
		elif reach >= TALL_HATCH_REACH:
			d.set_meta("hatch_h", TALL_HATCH)   # (a freighter's, a hauler's: into a tall hold - its containers stacked)
		d.set_meta("ports_at", true)   # (windows down its flanks where its lounge is - ShipKit.fuselage, TraderInteriorLook)
	match emp:
		"athens": _athens(d)
		"sparta": _sparta(d)
		"minoa": _minoa(d)
		"mycenae": _mycenae(d)
		"ionia": _ionia(d)
		"cyclades": _cyclades(d)
		"pirates": _pirates(d)
		_: _plain(d)
	var out := ShipKit.finish(d)
	if props.has("hatch_fit"):
		out["fit_props"] = props   # (how its hatch was fitted - _ec_fitted builds the cage with them)
	if big and not props.has("hatch_fit") and not ShipKit.hatch_part_clashes(out).is_empty():
		return _hatch_fitted(emp, v, reach, props, split, out)
	return out


## (design) A big design's hatch fitted with the plain triangle meshers (fast: the tries are thrown away), then
## the cage built once with the fit found.
static func _ec_fitted(emp: String, v: int, reach: float, props: Dictionary, split: bool) -> Dictionary:
	var p0 := props.duplicate()
	p0["fit_try"] = true
	var fit := _design(emp, true, v, reach, p0, split)
	var p1: Dictionary = (fit.get("fit_props", {}) as Dictionary).duplicate()
	if p1.is_empty():
		p1 = props.duplicate()
	p1.erase("fit_try")
	p1["hatch_fit"] = true
	return _design(emp, true, v, reach, p1, split)


## (design) A big design whose cargo hatch the wings' roots or other moving parts cross - flying, or folded landed:
## the design again with its hatch fitted clear - first its top lowered under the lowest of them (by its frame and a
## hand's breadth; never under HATCH_LOW), else the hatch moved along the flank (fore, then aft) and lowered there if
## it must. None clear: `out` as it was (tests/test_ships.gd names it).
static func _hatch_fitted(emp: String, v: int, reach: float, props: Dictionary, split: bool, out: Dictionary) -> Dictionary:
	var cands: Array = []
	for at: float in [HATCH_AT, 0.38, 0.52, 0.32, 0.58, 0.26, 0.64, 0.2, 0.7]:
		var p2 := props.duplicate()
		p2["hatch_fit"] = true
		p2["hatch_at"] = at
		var o2 := out if at == HATCH_AT else _design(emp, true, v, reach, p2, split)
		var cl := ShipKit.hatch_part_clashes(o2)
		if cl.is_empty():
			return o2
		var low := INF
		for c: Array in cl:
			low = minf(low, (c[0] as AABB).position.y)
		var hc: Dictionary = o2["lay"]["hatch"]
		var hh := low - ShipKit.HATCH_FRAME_W - 0.06 - 0.1 - float(hc["y0"])
		if hh < HATCH_LOW or hh >= float(hc["y1"]) - float(hc["y0"]):
			continue
		p2["hatch_h"] = hh
		o2 = _design(emp, true, v, reach, p2, split)
		if ShipKit.hatch_part_clashes(o2).is_empty():
			return o2
	for how in [1, 2]:   # (a row of ribs down the flank, no gap a hatch fits: the ones over it raised over its frame, else left off that side)
		var p3 := props.duplicate()
		p3["hatch_fit"] = true
		p3["hatch_ribs"] = how
		var o3 := _design(emp, true, v, reach, p3, split)
		if ShipKit.hatch_part_clashes(o3).is_empty():
			return o3
	return out


# --- What every design shares -----------------------------------------------------------------------

## `t` round a section folded onto one flank: 0 the top .. 0.5 the keel.
static func _tf(t: float) -> float:
	return t if t <= 0.5 else 1.0 - t


## A small ship's sections (unit space): `w`, `hh` scale its width and height, `et` / `eb` how square its
## upper and lower halves are, `nose` how far its cabin starts behind its tip.
static func _small(w := 1.0, hh := 1.0, et := 3.2, eb := 3.0) -> Array:
	return [[-1.0, 0.012 * w, 0.0, -0.022 * hh, -0.01, 2.2, 2.2], [-0.9, 0.042 * w, 0.03 * hh, -0.05 * hh, -0.01, 2.4, 2.4],
		[-0.7, 0.088 * w, 0.088 * hh, -0.092 * hh, 0.0, et, eb], [-0.42, 0.126 * w, 0.134 * hh, -0.114 * hh, 0.01, et, eb],
		[0.1, 0.142 * w, 0.138 * hh, -0.118 * hh, 0.01, et, eb], [0.55, 0.13 * w, 0.132 * hh, -0.114 * hh, 0.01, et, eb],
		[0.8, 0.1 * w, 0.12 * hh, -0.108 * hh, 0.01, et, eb]]


## A big ship's.
static func _big(w := 1.0, hh := 1.0, et := 3.2, eb := 3.0) -> Array:
	return [[-1.0, 0.02 * w, 0.01 * hh, -0.03 * hh, -0.01, 2.2, 2.2], [-0.9, 0.08 * w, 0.062 * hh, -0.072 * hh, -0.01, 2.6, 2.6],
		[-0.72, 0.15 * w, 0.116 * hh, -0.106 * hh, 0.0, et, eb], [-0.4, 0.2 * w, 0.15 * hh, -0.126 * hh, 0.01, et, eb],
		[0.3, 0.22 * w, 0.156 * hh, -0.13 * hh, 0.01, et, eb], [0.62, 0.2 * w, 0.142 * hh, -0.126 * hh, 0.01, et, eb],
		[0.8, 0.16 * w, 0.128 * hh, -0.116 * hh, 0.01, et, eb]]


## The stern's doorway for sections `secs`: [half width, height, sill] (m) - a narrow one on a small ship
## (its boarding stair), a loading door on a big one; never more than its transom can hold.
static func _door(d: ShipKit.Design, secs: Array) -> Array:
	var t: Array = ShipKit._shaped(d, secs)[secs.size() - 1]   # (as the frame's properties shape it)
	var hw: float = float(t[1]) * d.S
	var top: float = float(t[2]) * d.S
	var bot: float = float(t[3]) * d.S
	var dw := clampf((0.62 if not d.big else clampf(d.S * 0.045, 1.3, 2.3)) * float(d.p("door_width")), 0.4, maxf(hw - 0.45, 0.5))
	var sill := bot + 0.32 + float(d.p("sill_height", 0.0))
	var dh := clampf((2.15 if not d.big else 2.7) * float(d.p("door_height")), 1.9, maxf(top - sill - 0.42, 1.9))
	return [dw, dh, sill]


## A paint scheme: the zone of the skin at (z, t) - `top`, `upper`, `side`, `lower`, `keel` by how far round
## from the top; `bands`: [[z from, z to, zone, t to (how far down it goes; 0.5: all round)]...] over them;
## `canopy`: [z from, z to, ring steps half wide] glass.
static func _paint(n: int, top: int, upper: int, side: int, lower: int, keel: int, bands := [], canopy := []) -> Callable:
	return func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if not canopy.is_empty() and z > float(canopy[0]) and z < float(canopy[1]) and f < float(canopy[2]) / n:
			return -2
		for b: Array in bands:
			if z >= float(b[0]) and z < float(b[1]) and f < (float(b[3]) if b.size() > 3 else 0.42):
				return b[2]
		if f < 0.075:
			return top
		if f < 0.2:
			return upper
		if f < 0.32:
			return side
		if f < 0.43:
			return lower
		return keel


## A canopy [z from, z to (unit space), ring steps half wide] made panoramic: on over the nose nearly to its tip,
## wrapped down the flanks to their middle (a quarter of the way round from the top each side, a little more) -
## the glass all round the pilot, the view ahead and down past the nose.
static func _pano(can: Array, n: int) -> Array:
	var z0 := float(can[0])
	var z1 := float(can[1])
	var l := z1 - z0
	return [maxf(z0 - l * 0.6, -0.985), z1 + l * 0.08, maxi(int(can[2]), roundi(n * 0.27))]


## The canopy's frame (glass by the paint scheme: z0..z1 in unit space, `k` ring steps half wide): thin ribs round it
## and along it, the rails along its lower edges. The cockpit under its glass - its floor, the pilots' seats, the
## console - is the bridge's (TraderInteriorLook._nose: one bridge, walked to and flown from, fitted to the decks): what
## it needs of the hull is noted in the layout's "canopy" (the glass's reach, its lower edge along it, the "Seats" and
## "Console" properties' values; `seats` the design's own number), and the bridge's plan - its seats' places, the
## pilot's eyes ("pilot", ship space) - is added once the hull is made (_bridge).
static func _canopy(d: ShipKit.Design, h: ShipKit.Hull, z0: float, z1: float, k: int, seats := 1) -> void:
	var was := d.use("cockpit")
	d.joint("hull", "cockpit", Vector3(0, h.top((z0 + z1) * 0.5 * d.S), (z0 + z1) * 0.5 * d.S), Vector3.UP, Vector3.FORWARD)
	var a := z0 * d.S
	var b := z1 * d.S
	var tw := float(k) / h.n
	var w := clampf(d.S * 0.0035, 0.045, 0.1) * float(d.p("canopy_frame"))
	var ribs := int(d.p("canopy_ribs", 3))
	if int(d.p("seats", 0)) > 0:
		seats = int(d.p("seats", 0))
	var rd := float(d.p("rib_depth", 0.04))
	# (the frame out of the view ahead: the first rib at the glass's front edge, the rest - and the spine - over and
	# behind the pilot's head; the rails along the glass's lower edges)
	var sz := lerpf(a, b, float(d.p("seat_position", 0.52)))
	var ra := lerpf(sz, b, 0.25)
	for i in ribs:
		var z := a if i == 0 else lerpf(ra, b, float(i - 1) / maxi(ribs - 2, 1))
		ShipKit.band(d, h, z - w * 0.5, z + w * 0.5, EmpireKit.STEEL, rd, 0.0, tw + 0.004)
	if float(d.p("side_rails")) > 0.0:
		ShipKit.strip(d, h, tw, a, b, w * float(d.p("side_rails")), EmpireKit.STEEL, 3, 1.0, rd)
	if float(d.p("spine_rib")) > 0.0:
		ShipKit.strip(d, h, 0.0, ra, b, w * 0.8 * float(d.p("spine_rib")), EmpireKit.STEEL, 3, 1.0, rd, false)
	# (what the bridge under it needs: the glass's lower edge along it, every half metre)
	var edge: Array = []
	var n := maxi(2, int(ceil((b - a) / 0.5)))
	for i in n + 1:
		var z := lerpf(a, b, float(i) / n)
		edge.append(Vector2(z, h.pt(z, tw).y))
	var ck := {"a": a, "b": b, "edge": edge, "seats": seats}
	for p: String in ["seat_size", "seat_recline", "seat_height", "headrest_size", "seat_position", "console_size", "console_tilt", "console_position", "cockpit_lamp"]:
		ck[p] = float(d.p(p, {"seat_recline": 0.0, "seat_height": 0.0, "seat_position": 0.52, "console_tilt": -0.5, "console_position": 0.2}.get(p, 1.0)))
	d.lay["canopy"] = ck
	d.use(was)


## (A finished design `out`) The bridge under its canopy (TraderInteriorLook's plan of the rooms its hull holds - the
## same as its insides are made by, so they meet): the cockpit's place and its furniture's ("cockpit": the seats, the
## dais under them, the console - drawn once, a mesh of its own: "cockpit" arrays, EmpireHulls.place's "Cockpit", seen
## through the glass flying and walked round aboard), the pilot's eyes ("pilot").
static func _bridge(out: Dictionary) -> void:
	var lay: Dictionary = out["lay"]
	var door: Dictionary = lay.get("door", {})
	if not lay.has("canopy") or door.is_empty():
		return
	var ck: Dictionary = lay["canopy"]
	if out.get("glass") is Array and not (out["glass"] as Array).is_empty() and not ck.has("top"):   # (the glass's top along it, the lower of its middle's and 0.7 m out: _nose's headroom)
		var gv: PackedVector3Array = out["glass"][Mesh.ARRAY_VERTEX]   # (its faces from its arrays - no ArrayMesh: this runs on workers)
		var gi = out["glass"][Mesh.ARRAY_INDEX]
		var faces := gv
		if gi is PackedInt32Array and not (gi as PackedInt32Array).is_empty():
			faces = PackedVector3Array()
			for j: int in gi:
				faces.append(gv[j])
		var tm := TriangleMesh.new()
		tm.create_from_faces(faces)
		var top: Array = []
		var y0 := float((out["box"] as AABB).position.y) - 1.0
		var z := float(ck["a"])
		while z <= float(ck["b"]) + 0.01:
			var t := INF
			for x in [0.0, 0.7]:
				var hit: Dictionary = tm.intersect_ray(Vector3(x, y0, z), Vector3.UP)
				if not hit.is_empty():
					t = minf(t, (hit["position"] as Vector3).y)
			if t < INF:
				top.append(Vector2(z, t))
			z += 0.5
		ck["top"] = top
	var plan: Dictionary = TraderInteriorLook.make([out["shell"], Transform3D.IDENTITY, out["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]),
		lay.get("hatch", {}), lay.get("ports", []), lay["canopy"]], {}, false, true)
	var nose: Dictionary = plan.get("nose", {})
	if nose.is_empty():
		return
	lay["cockpit"] = nose
	lay["pilot"] = nose["eye"]
	out["cockpit"] = TraderInteriorLook.cockpit_arrays(nose)


## What makes it a working ship: the doorway's ramp, its landing legs, manoeuvring thrusters, running
## lights (red to port, green to starboard, a white strobe on its back, a red beacon under it), an aerial -
## on a big one rows of lit windows, a radar. `door`: the doorway the fuselage was made with (_door).
static func _fit(d: ShipKit.Design, h: ShipKit.Hull, door: Array, opts := {}) -> void:
	var S := d.S
	var m := d.core
	d.lay["ground"] = h.keel() - (1.25 if not d.big else clampf(S * 0.045, 1.7, 3.2)) - float(d.p("stance", 0.0))
	var was := d.cur
	# (the doorway's frame, its door and ramp: a part of their own - the door's moving parts with it)
	_part(d, "fittings#door", Vector3(0, door[2], h.z1()), Vector3.BACK, Vector3.UP)
	ShipKit.ramp(d, h.z1(), door[2], door[0], door[1], not d.big)
	# (each fitting a part of its own - a leg, a thruster, a vent, a light: _on - joined where it sits on the hull)
	# Its legs: one under the nose, a pair aft (a big ship: two pairs).
	var r := clampf(S * 0.0085, 0.11, 0.55)
	var legs: Array = opts.get("legs", [[0.0, -0.56], [0.62, 0.42]] if not d.big else [[0.0, -0.6], [0.6, -0.12], [0.6, 0.5]])
	var n_leg := 0
	for l: Array in legs:
		var z: float = float(l[1]) * S
		for x: float in ([0.0] if float(l[0]) == 0.0 else [-1.0, 1.0].map(func(sx: float) -> float: return sx * h.hw(z) * float(l[0]) * 0.72 * float(d.p("leg_spread")))):
			_part(d, "fittings#leg%d" % n_leg, Vector3(x, h.bot(z), z), Vector3.DOWN, Vector3.FORWARD)
			n_leg += 1
			ShipKit.leg(d, h, x, z, r, -1.0)
	# Manoeuvring thrusters at the bow (aft of the canopy's glass) and the stern, on its four quarters - each firing up or
	# down and out to its side (ShipKit.rcs: lifting, sinking, sliding, turning it); vents; a hatch on its back.
	var q := clampf(S * 0.02, 0.26, 0.9)
	var n_rcs := 0
	var zb := -0.6
	if d.lay.has("canopy"):
		zb = maxf(zb, float(d.lay["canopy"]["b"]) / S + 0.06)
	for z in [(zb + float(d.p("thruster_shift", 0.0))) * S, (0.62 + float(d.p("thruster_shift", 0.0))) * S]:
		for t: float in [0.17, 0.83, 0.37, 0.63]:
			_on(d, h, "fittings#thruster%d" % n_rcs, z, t)
			n_rcs += 1
			ShipKit.rcs(d, h, z, t, q, false)
	for t: float in [0.3, 0.7]:
		_on(d, h, "fittings#vent%d" % (0 if t < 0.5 else 1), float(d.p("vent_position", 0.42)) * S, t)
		ShipKit.vent(d, h, float(d.p("vent_position", 0.42)) * S, t, clampf(S * 0.07, 0.8, 3.0), clampf(S * 0.03, 0.4, 1.4), false)
	if [bool(opts.get("hatch", true)), true, false][int(d.p("hatch", 0))]:
		_on(d, h, "fittings#hatch", -0.18 * S, 0.0)
		ShipKit.hatch(d, h, -0.18 * S, 0.0, clampf(S * 0.05, 0.7, 1.6), clampf(S * 0.045, 0.6, 1.4), EmpireKit.STEEL, false)
	# A conduit along each shoulder (its housings, a pipe over them); a sensor's blister under the chin, its light.
	if [bool(opts.get("conduit", false)), true, false][int(d.p("conduit", 0))]:
		var cw := clampf(S * 0.012, 0.12, 0.5) * float(d.p("conduit_width"))
		var cn := clampi(int(S * 0.7 / 2.2), 4, 26)
		for t: float in [0.135, 0.865]:
			_on(d, h, "fittings#conduit%d" % (0 if t < 0.5 else 1), 0.08 * S, t)
			ShipKit.strip(d, h, t, -0.34 * S, 0.5 * S, cw, EmpireKit.STEEL, cn, 0.86, cw * 0.4, false)
			ShipKit.strip(d, h, t, -0.34 * S, 0.5 * S, cw * 0.4, EmpireKit.IRON, 1, 1.0, cw * 0.62, false)
	var chin := h.pt(-0.74 * S, 0.5)
	var cr := clampf(S * 0.016, 0.18, 0.7) * float(d.p("chin_sensor"))
	if cr > 0.0:
		_part(d, "fittings#sensor", chin, Vector3.DOWN, Vector3.FORWARD)
		ShipKit.dome(d.core, chin + Vector3(0, 0.02, 0), cr, EmpireKit.IRON, Vector3.DOWN, 0.7, 10)
		if float(d.p("chin_light")) > 0.0:
			ShipKit.lamp(d.core, chin - Vector3(0, cr * 0.75, 0), clampf(S * 0.004, 0.04, 0.14) * float(d.p("chin_sensor")) * float(d.p("chin_light")), EmpireKit.LAMP_WHITE)
	# Lights.
	var lz := float(d.p("nav_light_position", 0.2)) * S
	var ls := clampf(S * 0.006, 0.07, 0.22) * float(d.p("light_size"))
	if int(d.p("running_lights", 0)) == 0:
		_on(d, h, "fittings#light0", lz, 0.75)
		ShipKit.lamp(d.core, h.pt(lz, 0.75) + Vector3(-ls, 0, 0), ls, EmpireKit.LAMP_RED)
		_on(d, h, "fittings#light1", lz, 0.25)
		ShipKit.lamp(d.core, h.pt(lz, 0.25) + Vector3(ls, 0, 0), ls, EmpireKit.LAMP_GREEN)
		if float(d.p("strobe_size")) > 0.0:
			_on(d, h, "fittings#light2", 0.5 * S, 0.0)
			ShipKit.lamp(d.core, h.pt(0.5 * S, 0.0) + Vector3(0, ls, 0), ls * float(d.p("strobe_size")), EmpireKit.LAMP_WHITE, float(d.p("light_flash", 0.3)))
		if float(d.p("beacon_size")) > 0.0:
			_on(d, h, "fittings#light3", -0.1 * S, 0.5)
			ShipKit.lamp(d.core, h.pt(-0.1 * S, 0.5) - Vector3(0, ls, 0), ls * float(d.p("beacon_size")), EmpireKit.LAMP_RED, 0.8)
	m = d.core
	if float(d.p("aerial_length")) > 0.0:
		_on(d, h, "fittings#aerial", -0.3 * S, 0.04)
		m = d.core
		ShipKit.mast(m, h.pt(-0.3 * S, 0.04), Vector3(0.1, 1, float(d.p("aerial_tilt", 0.25))), clampf(S * 0.09, 0.9, 4.0) * float(d.p("aerial_length")), clampf(S * 0.004, 0.035, 0.12), EmpireKit.LAMP_RED, 0.55)
	if d.big:
		# (decks of lit windows along its flanks - as many as it's tall; a radar on its back)
		var zmid := 0.0
		var decks := clampi(int((h.top(zmid) - h.bot(zmid) - 2.0) / 3.2), 1, 7)
		for k in decks:
			var y := h.bot(zmid) + 2.4 + k * 3.2
			if bool(opts.get("windows", true)):   # (each flank's row a part of its own)
				var ids := _sided(d, h, "fittings#windows%d" % k, -0.18 * S, h.t_at(-0.18 * S, y))
				ShipKit.windows(d, h, y, -0.66 * S, float(opts.get("windows_to", 0.3)) * S, 3.0, 1.3, 0.55, EmpireKit.LAMP, ids)
		_on(d, h, "fittings#radar", float(opts.get("radar", 0.34)) * S, 0.0)
		ShipKit.radar(d, h.pt(float(opts.get("radar", 0.34)) * S, 0.0), clampf(S * 0.03, 0.7, 2.2))
	d.use(was)


## What's drawn from here is part `id` (an entity of its own), joined to `parent` at `at` (`dir` out of it into the part).
static func _part(d: ShipKit.Design, id: String, at: Vector3, dir: Vector3, up: Vector3, parent := "hull") -> void:
	d.use(id)
	d.joint(parent, id, at, dir, up)


## What's drawn from here is part `id`, sitting on the hull's skin at (z, t): joined there, out along the skin's normal.
static func _on(d: ShipKit.Design, h: ShipKit.Hull, id: String, z: float, t: float) -> void:
	var f := ShipKit.frame(h, z, t)
	_part(d, id, f.origin, f.basis.y, f.basis.z)


## The ids of a pair of pieces on the hull's flanks at (z, t) and (z, 1 - t) - `id` + "R" and + "L" - each joined to the
## hull there (t under 0.5: the right flank's).
static func _sided(d: ShipKit.Design, h: ShipKit.Hull, id: String, z: float, t: float) -> Array:
	var ids := [id + "R", id + "L"]
	for k in 2:
		var f := ShipKit.frame(h, z, t if k == 0 else 1.0 - t)
		d.joint("hull", ids[k], f.origin, f.basis.y, f.basis.z)
	return ids


## Whether every one of part kind `kind`'s own properties (PARTS) is at its default: the kind drawn as the design has it.
static func _plain_kind(d: ShipKit.Design, kind: String) -> bool:
	if d.props.is_empty():
		return true
	for p: Array in PARTS:
		if str(p[0]) == kind:
			for c: Array in p[3]:
				for r: Array in c[1]:
					if d.p(str(r[0]), r[1]) != r[1]:
						return false
	return true


## A run of armour plates (ShipKit.plates), each flank's plates a part of its own - "plating#<name>R" and "...L" -
## joined to the hull in the run's middle.
static func _plating(d: ShipKit.Design, h: ShipKit.Hull, name: String, z0: float, z1: float, t0: float, t1: float, cols: int, rows: int, zone: Variant, lift := 0.05, mirror := true, gap := 0.06) -> void:
	var ids := _sided(d, h, "plating#" + name, (z0 + z1) * 0.5, (t0 + t1) * 0.5)
	ShipKit.plates(d, h, z0, z1, t0, t1, cols, rows, zone, lift, mirror, gap, ids if mirror else [ids[0]])


## A pylon (ShipKit.pylon) from `a` on the hull to `b` (an engine): part `id` of its own ("engines#pylon<n>").
static func _pylon(d: ShipKit.Design, id: String, a: Vector3, b: Vector3, chord: float, t: float, zone: int, edge: int) -> void:
	var was := d.cur
	_part(d, id, a, (b - a).normalized() if b != a else Vector3.UP, Vector3.FORWARD)
	ShipKit.pylon(d.core, a, b, chord, t, zone, edge)
	d.use(was)


## A gun (ShipKit.gun) at `at`: part `id` of its own, joined to the hull beside it.
static func _gun(d: ShipKit.Design, id: String, at: Vector3, len: float, r: float) -> void:
	var was := d.cur
	_part(d, id, at, Vector3(signf(at.x) if at.x != 0.0 else 1.0, 0, 0), Vector3.UP)
	ShipKit.gun(d.core, at, len, r)
	d.use(was)


## Cargo racked along a flank (ShipKit.containers): part `id` of its own, joined to the hull at the rack's inner side.
static func _cargo(d: ShipKit.Design, id: String, at: Vector3, sx: float, n: int, rows: int, size: Vector3, zones: Array) -> void:
	var was := d.cur
	_part(d, id, at, Vector3(sx, 0, 0), Vector3.UP)
	ShipKit.containers(d.core, at, sx, n, rows, size, zones)
	d.use(was)


## A horn (the horns' kind: the prow's horns, tusks, a ram, spikes, a curled prow) - part `id` of its own, joined to
## the hull at its root: a tube through `pts` (its root first), `rs` its radius at each point, `zs` each length's zone,
## `seg` its sides, `caps` its ends closed; `collar`: [from, to (off its root), radius, zone] - a ring round its root
## ([] none); `knob`: [radius, zone, seg] - a dome on its tip ([] none). The horns' properties reshape it (at their
## defaults: as given).
static func _horn(d: ShipKit.Design, id: String, pts: Array, rs: Array, zs: Array, seg: int, caps := false, collar := [], knob := []) -> void:
	var was := d.cur
	var root: Vector3 = pts[0]
	var tip: Vector3 = pts[pts.size() - 1]
	_part(d, id, root, (tip - root).normalized(), Vector3.UP)
	var n := pts.size() - 1
	if _plain_kind(d, "horns"):
		_tube(d.core, pts, rs, zs, seg, caps)
		if not collar.is_empty():
			d.core.cyl(root + collar[0], root + collar[1], collar[2], collar[2], collar[3], seg)
		if not knob.is_empty():
			ShipKit.dome(d.core, tip, knob[0], knob[1], Vector3(0, 0, 1), 1.0, knob[2])
		d.use(was)
		return
	# (reshaped: along its line - s, how far along it each point is)
	var s := [0.0]
	for i in n:
		s.append(float(s[i]) + (pts[i + 1] as Vector3).distance_to(pts[i]))
	var L := maxf(float(s[n]), 1e-3)
	var side := signf(root.x) if absf(root.x) > 1e-3 else 0.0
	var ln := float(d.p("horn_length"))
	var spread := float(d.p("horn_spread", 0.0))
	var rise := float(d.p("horn_rise", 0.0))
	var sweep := float(d.p("horn_sweep", 0.0))
	var spiral := float(d.p("horn_spiral", 0.0))
	var thick := float(d.p("horn_thickness"))
	var tw := float(d.p("horn_tip_width"))
	var move := Vector3(0, float(d.p("horn_height", 0.0)), float(d.p("horn_position", 0.0))) * d.S
	var sides: int = [seg, 6, 10, 16, 24][int(d.p("horn_sides", 0))]
	var ax := (tip - root).normalized() if tip != root else Vector3.FORWARD
	var u := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
	var v := ax.cross(u)
	var np: Array = []
	var nr: Array = []
	for i in n + 1:
		var f := float(s[i]) / L
		var q: Vector3 = root + ((pts[i] as Vector3) - root) * ln
		q += Vector3(side * spread * f * L * ln, rise * f * f * L * ln, sweep * f * L * ln)
		if spiral > 0.0:
			var a := f * TAU * 1.5
			q += (u * (cos(a) - 1.0) + v * sin(a)) * spiral * L * ln * f
		np.append(q + move)
		nr.append(float(rs[i]) * thick * lerpf(1.0, tw, f))
	# (its colours: the tip's lengths - as many as it had, times the share - in the tip's colour)
	var nt := 0
	while nt < n and zs[n - 1 - nt] != zs[0]:
		nt += 1
	var tip_zone: int = zs[n - 1]
	nt = clampi(roundi(nt * float(d.p("horn_tip_share"))), 0, n)
	var body: int = zs[0] if int(d.p("horn_colour", 0)) == 0 else ShipKit.zone_pick(int(d.p("horn_colour", 0)))
	if int(d.p("horn_tip_colour", 0)) > 0:
		tip_zone = ShipKit.zone_pick(int(d.p("horn_tip_colour", 0)))
	var ck := float(d.p("horn_collar"))
	var cl := float(d.p("horn_collar_length"))
	for c in int(d.p("horn_pairs", 0)) + 1:   # (each one more: smaller, set above the last)
		var k := pow(0.7, c)
		var lift := Vector3(0, float(nr[0]) * 2.6 * c, 0)
		var pp: Array = np.map(func(q: Vector3) -> Vector3: return (np[0] as Vector3) + (q - (np[0] as Vector3)) * k + lift)
		_tube(d.core, pp, nr.map(func(q: float) -> float: return q * k), range(n).map(func(i: int) -> int: return tip_zone if i >= n - nt else body), sides, caps)
		if not collar.is_empty() and ck > 0.0:
			d.core.cyl(pp[0] + (collar[0] as Vector3) * cl, pp[0] + (collar[1] as Vector3) * cl, float(collar[2]) * ck * k, float(collar[2]) * ck * k, collar[3], sides)
		if not knob.is_empty():
			ShipKit.dome(d.core, pp[n], float(knob[0]) * k * thick, knob[1], Vector3(0, 0, 1), 1.0, knob[2])
		var bands := int(d.p("horn_bands", 0))
		for b in bands:   # (gold rings along it)
			var f := (b + 1.0) / (bands + 1.0)
			var at := clampi(int(f * n), 0, n - 1)
			var c0: Vector3 = (pp[at] as Vector3).lerp(pp[at + 1], f * n - at)
			var dir := ((pp[at + 1] as Vector3) - (pp[at] as Vector3)).normalized()
			var br := lerpf(float(nr[at]), float(nr[at + 1]), f * n - at) * k * 1.25
			d.core.cyl(c0 - dir * br * 0.4, c0 + dir * br * 0.4, br, br, EmpireKit.GOLD, sides)
		if float(d.p("horn_knob", 0.0)) > 0.0:
			var kr := float(rs[0]) * thick * 0.5 * float(d.p("horn_knob", 0.0)) * k
			ShipKit.dome(d.core, pp[n], kr, tip_zone, ((pp[n] as Vector3) - (pp[n - 1] as Vector3)).normalized(), 1.0, 10)
			ShipKit.dome(d.core, pp[n], kr, tip_zone, -((pp[n] as Vector3) - (pp[n - 1] as Vector3)).normalized(), 1.0, 10)
	d.use(was)


## A tube through `pts`, `rs` its radius at each, `zs` each length's zone: one smooth body (ShipKit.loft), bent as they go.
static func _tube(m: EmpireKit.Mesher, pts: Array, rs: Array, zs: Array, seg: int, root := true) -> void:
	var keys: Array = []
	var last := pts.size() - 1
	var u := Vector3.ZERO
	for i in last + 1:
		var al: Vector3 = ((pts[mini(i + 1, last)] as Vector3) - (pts[maxi(i - 1, 0)] as Vector3)).normalized()
		if i == 0:
			u = al.cross(Vector3.UP if absf(al.y) < 0.9 else Vector3.RIGHT)
		u = (u - al * u.dot(al)).normalized()
		keys.append([pts[i], u * float(rs[i]), al.cross(u) * float(rs[i]), 2.0])
	ShipKit.loft(m, keys, zs[0] if zs.all(func(z: int) -> bool: return z == zs[0]) else zs, [root, true], seg)


## A thorn's line from `a` to its tip `b`, bent `by` to one side on its way (bone, claw: never a straight cone).
static func _thorn(a: Vector3, b: Vector3, by: Vector3) -> Array:
	return range(5).map(func(i: int) -> Vector3: return a.lerp(b, i / 4.0) + by * sin(PI * i / 4.0))


static func _thorn_r(r: float) -> Array:
	return [r, r * 0.86, r * 0.64, r * 0.36, r * 0.06]


## A fin (the fins' kind: the small wings over the engines, the tail fins) - part `id` of its own, joined to `parent`
## at its root: a blade (ShipKit.blade) from its root's leading and trailing ends to its tip's (ShipKit.wing), `t0`..`t1`
## thick, `n` stations, `zone` its faces, `edge` its bevels. The fins' properties reshape it (at their defaults: as given).
static func _fin(d: ShipKit.Design, id: String, parent: String, rle: Vector3, rte: Vector3, tle: Vector3, tte: Vector3, t0: float, t1: float, n: int, zone: int, edge: int) -> void:
	var was := d.cur
	var rm := (rle + rte) * 0.5
	var tm := (tle + tte) * 0.5
	var sx := signf(rm.x) if absf(rm.x) > 1e-4 else 1.0
	_part(d, id, rm, (tm - rm).normalized(), Vector3(sx, 0, 0), parent)
	if _plain_kind(d, "fins"):
		ShipKit.blade(d.core, ShipKit.bowed(ShipKit.wing(rle, rte, tle, tte, t0, t1, n), 0.3, 0.09), zone, edge)
		d.use(was)
		return
	var chord := float(d.p("fin_chord"))
	var rh := (rte - rle) * 0.5 * chord
	var th := (tte - tle) * 0.5 * chord * float(d.p("fin_tip_chord"))
	var reach := (tm - rm) * float(d.p("fin_span"))
	var rl := reach.length()
	reach.z += float(d.p("fin_rake", 0.0)) * rl
	reach = reach.rotated(Vector3(0, 0, 1), -float(d.p("fin_cant", 0.0)) * sx)
	var r0 := rm + Vector3(sx * float(d.p("fin_inset", 0.0)), float(d.p("fin_lift", 0.0)), float(d.p("fin_shift", 0.0))) * d.S
	var t2 := r0 + reach
	var thick := float(d.p("fin_thickness"))
	var path := ShipKit.bowed(ShipKit.wing(r0 - rh, r0 + rh, t2 - th, t2 + th, t0 * thick, t1 * thick * float(d.p("fin_tip_thickness")), n), 0.3, 0.09)
	var curve := float(d.p("fin_curve", 0.0))
	for k in path.size():
		var f := float(k) / maxf(path.size() - 1, 1)
		path[k][0] = (path[k][0] as Vector3) + Vector3(0, 0, curve * f * f * rl)
	if int(d.p("fin_colour", 0)) > 0:
		zone = ShipKit.zone_pick(int(d.p("fin_colour", 0)))
	if int(d.p("fin_edge_colour", 0)) > 0:
		edge = ShipKit.zone_pick(int(d.p("fin_edge_colour", 0)))
	var step := maxf(rh.length() * 2.1, 0.05)
	for c in int(d.p("fin_count", 1)):   # (each one more: before the last)
		var pc := ShipKit.moved(path, Transform3D(Basis.IDENTITY, Vector3(0, 0, -step * c)))
		ShipKit.blade(d.core, pc, zone, edge, [], float(d.p("fin_flatness", 0.55)))
		if float(d.p("fin_tip_lamp", 0.0)) > 0.0:
			ShipKit.lamp(d.core, pc[pc.size() - 1][0], clampf(d.S * 0.004, 0.05, 0.16) * float(d.p("fin_tip_lamp", 0.0)), EmpireKit.LAMP_WHITE)
	d.use(was)


## The lamps along its flanks: a dashed line in the empire's colour - each flank's a part of its own ("fittings#lampsR", "...L").
static func _lamps(d: ShipKit.Design, h: ShipKit.Hull, z0: float, z1: float, y_t := 0.27) -> void:
	if int(d.p("running_lights", 0)) == 1:
		return
	var n := clampi(int((z1 - z0) * d.S / (2.6 * float(d.p("lamp_spacing")))), 2, 24 if float(d.p("lamp_spacing")) >= 1.0 else 60)
	y_t += float(d.p("lamp_height", 0.0))
	var ids := _sided(d, h, "fittings#lamps", (z0 + z1) * 0.5 * d.S, y_t)
	ShipKit.strip(d, h, y_t, z0 * d.S, z1 * d.S, clampf(d.S * 0.006, 0.08, 0.2), EmpireKit.LAMP, n, 0.55, 0.03, true, 0.0, 0.0, ids)


## Wings: `paths` - [[path (the right wing's, the ship's space), zone, edge, inlay?]...] - on both sides, each blade
## a part of its own ("wings#<name>R", "wings#<name>R1"...). `fold` > 0: they fold up that far (rad) about `hinge` (a
## point on the right wing's root) as the legs go down - moving parts of their own; else part of the body.
static func _wings(d: ShipKit.Design, paths: Array, fold := 0.0, hinge := Vector3.ZERO, name := "") -> void:
	if int(d.p("wing_type", 0)) == 5:   # (none)
		return
	paths = _wings_shaped(d, paths)
	var was := d.cur
	hinge += Vector3(0, float(d.p("wing_height", 0.0)), float(d.p("wing_position", 0.0))) * d.S
	for side in [1.0, -1.0]:
		# (each wing a part of its own: joined at its root)
		var wid := "wings#" + name + ("R" if side > 0.0 else "L")
		d.use(wid)
		var r0: Vector3 = paths[0][0][0][0]
		d.joint("hull", wid, Vector3(r0.x * side, r0.y, r0.z), Vector3.RIGHT * side, Vector3.UP)
		var m := d.core
		var back := Transform3D.IDENTITY
		var at := Vector3(hinge.x * side, hinge.y, hinge.z)
		var moves := [["gear", 0.0, 0.55, "rot", Vector3(0, 0, fold * side)]]
		if fold > 0.0:
			var p := d.part("Wing" + ("R" if side > 0.0 else "L"), Transform3D(Basis.IDENTITY, at), moves)
			m = p["skin"]
			back = Transform3D(Basis.IDENTITY, -at)
		var m0 := m
		var gone := _over_hatch(d, paths) if side > 0.0 else []
		for wi in paths.size():
			var w: Array = paths[wi]
			var lift_by := 0.0
			if wi in gone:   # (a rib over the cargo hatch, fitted no other way - _hatch_fitted: up over its frame, else left off)
				if int(d.props.get("hatch_ribs", 0)) != 1:
					continue
				lift_by = _rib_lift(d, w[0])
			if wi > 0:   # (another blade: a part of its own, folding with the first - in parts, a moving part of its own too)
				var id2 := wid + str(wi)
				var r1: Vector3 = w[0][0][0]
				d.use(id2)
				d.joint("hull", id2, Vector3(r1.x * side, r1.y, r1.z), Vector3.RIGHT * side, Vector3.UP)
				if fold <= 0.0:
					m = d.core
				elif d.split:
					m = d.part("Wing" + ("R" if side > 0.0 else "L"), Transform3D(Basis.IDENTITY, at), moves)["skin"]
			var path: Array = w[0] if side > 0.0 else ShipKit.mirrored(w[0])
			if lift_by > 0.0:
				path = ShipKit.moved(path, Transform3D(Basis.IDENTITY, Vector3(0, lift_by, 0)))
			var inl: Array = (w[3] as Array).duplicate() if w.size() > 3 else []
			if inl.size() > 3 and float(d.p("inlay")) != 1.0:
				inl = [] if float(d.p("inlay")) <= 0.0 else inl
				if not inl.is_empty():
					inl[3] = float(inl[3]) * float(d.p("inlay"))
			for tier in int(d.p("wing_tiers", 1)):
				var lift := Transform3D(Basis.IDENTITY, Vector3(0, tier * 0.07 * d.S, tier * 0.04 * d.S))
				var dress := w.size() > 3 and float(d.p("wing_armour")) > 0.0   # (a wing with an inlay: armoured - its inlay without)
				ShipKit.blade(m, ShipKit.moved(path, back * lift), w[1], w[2], [] if dress else inl, float(d.p("edge_flatness", 0.55)))
				if dress:
					DRESS.wing(d, m, ShipKit.moved(path, back * lift), w[1], float(d.p("edge_flatness", 0.55)), back.affine_inverse())
		# (a running light at the first one's tip: red to port, green to starboard)
		var tip: Array = (paths[0][0] as Array)[-1]
		var tp: Vector3 = tip[0]
		d.use(wid)
		if float(d.p("tip_light")) > 0.0 and int(d.p("running_lights", 0)) == 0 and not (0 in gone):
			ShipKit.lamp(m0, back * Vector3(tp.x * side, tp.y, tp.z), clampf(d.S * 0.005, 0.06, 0.2) * float(d.p("tip_light")), EmpireKit.LAMP_GREEN if side > 0.0 else EmpireKit.LAMP_RED)
	d.use(was)


## (_wings) Which of the right wing's blades `paths` cross its cargo hatch's way - only when the design was asked to
## (props "hatch_ribs": a row of ribs down the flank no hatch fits between - _hatch_fitted): along it, over its frame
## and a hand's breadth, at its height.
static func _rib_lift(d: ShipKit.Design, path: Array) -> float:
	var hc: Dictionary = d.lay["hatch"]
	var lo := INF
	for q: Array in path:
		lo = minf(lo, minf((q[0] as Vector3).y - absf((q[1] as Vector3).y), (q[0] as Vector3).y - float(q[2])))
	return maxf(float(hc["y1"]) + ShipKit.HATCH_FRAME_W + 0.06 + 0.12 - lo, 0.0)


static func _over_hatch(d: ShipKit.Design, paths: Array) -> Array:
	var out: Array = []
	if not d.props.has("hatch_ribs") or not d.lay.has("hatch"):
		return out
	var hc: Dictionary = d.lay["hatch"]
	var m := ShipKit.HATCH_FRAME_W + 0.5
	for wi in paths.size():
		var lo := INF
		var z0 := INF
		var z1 := -INF
		for q: Array in paths[wi][0]:
			var p: Vector3 = q[0]
			var c: Vector3 = q[1]
			lo = minf(lo, minf(p.y - absf(c.y), p.y - float(q[2])))
			z0 = minf(z0, p.z - absf(c.z))
			z1 = maxf(z1, p.z + absf(c.z))
		if z1 > float(hc["z0"]) - m and z0 < float(hc["z1"]) + m and lo < float(hc["y1"]) + m:
			out.append(wi)
	return out


## The right wing's `paths` as the wings' properties have them: another type in its place (from the first
## one's root: its chord, its reach), then stretched, swept, raised, widened, thickened, moved.
static func _wings_shaped(d: ShipKit.Design, paths: Array) -> Array:
	var kind := int(d.p("wing_type", 0))
	var span := float(d.p("wing_span"))
	var sweep := float(d.p("wing_sweep", 0.0))
	var dih := float(d.p("wing_dihedral", 0.0))
	var chord := float(d.p("wing_chord"))
	var thick := float(d.p("wing_thickness"))
	var off := Vector3(float(d.p("mirror_gap", 0.0)), float(d.p("wing_height", 0.0)), float(d.p("wing_position", 0.0))) * d.S
	var rc := float(d.p("root_chord"))
	var tc := float(d.p("tip_chord"))
	var tt := float(d.p("tip_thickness"))
	var droop := float(d.p("tip_droop", 0.0))
	var curl := float(d.p("wing_curl", 0.0))
	if kind == 0 and span == 1.0 and sweep == 0.0 and dih == 0.0 and chord == 1.0 and thick == 1.0 and off == Vector3.ZERO \
			and rc == 1.0 and tc == 1.0 and tt == 1.0 and droop == 0.0 and curl == 0.0:
		return paths
	if kind != 0:
		var p0: Array = paths[0][0]
		var r: Vector3 = p0[0][0]
		var hc: float = maxf((p0[0][1] as Vector3).length(), 0.02 * d.S)
		var reach := 0.0
		for q: Array in p0:
			reach = maxf(reach, (q[0] as Vector3).x - r.x)
		reach = maxf(reach, 0.25 * d.S)
		var t0: float = float(p0[0][2])
		var le := r - Vector3(0, 0, hc)
		var te := r + Vector3(0, 0, hc)
		var tip := r + Vector3(reach, 0, 0)
		var path: Array = []
		match kind:
			1: path = ShipKit.wing(le, te + Vector3(0, 0, hc), tip + Vector3(0, 0, hc * 1.6), tip + Vector3(0, 0, hc * 2.0), t0, t0 * 0.3, 6)
			2: path = ShipKit.wing(le, te, tip + Vector3(0, 0, hc * 1.4), tip + Vector3(0, 0, hc * 2.2), t0, t0 * 0.35, 6)
			3: path = ShipKit.wing(le, te, tip - Vector3(0, 0, hc * 0.8), tip + Vector3(0, 0, hc * 0.8), t0, t0 * 0.5, 6)
			4: path = ShipKit.wing(le, te, tip - Vector3(0, 0, hc * 1.6), tip - Vector3(0, 0, hc * 0.4), t0, t0 * 0.35, 6)
		paths = [[path, paths[0][1], paths[0][2], paths[0][3] if (paths[0] as Array).size() > 3 else []]]
	var out: Array = []
	for w: Array in paths:
		var path: Array = w[0]
		var x0: float = (path[0][0] as Vector3).x
		var reach := 0.0
		for q: Array in path:
			reach = maxf(reach, absf((q[0] as Vector3).x - x0) * span)
		reach = maxf(reach, 1e-3)
		var np: Array = []
		for q: Array in path:
			var c: Vector3 = q[0]
			var dx := (c.x - x0) * span
			var f := clampf(absf(dx) / reach, 0.0, 1.0)
			np.append([Vector3(x0 + dx, c.y + dx * dih - droop * f * f * reach, c.z + dx * sweep + curl * f * f * reach) + off,
				(q[1] as Vector3) * chord * lerpf(rc, tc, f), float(q[2]) * thick * lerpf(1.0, tt, f)])
		var e := w.duplicate()
		e[0] = np
		out.append(e)
	return out


# --- Shapes and drives the designs share -----------------------------------------------------------------

## A design's body: ShipKit.body's sections of kind `kind` (a hand-drawn outline over them when Morpheas gives one),
## its kind noted in its layout ("profile").
static func _body_of(d: ShipKit.Design, kind: String, w := 1.0, hh := 1.0, nose := 1.0) -> Array:
	d.lay["profile"] = kind
	if kind == "facet" and not d.big:   # (a longer, finer bow as it grows: its rooms aft of the glass, a cockpit under it)
		nose *= 1.0 + clampf((d.S - 14.85) / 2.75, 0.0, 1.0) * FACET_BOW
	if kind == "bulb" and not d.big and d.S > 15.0 and d.S < 20.0:
		hh *= lerpf(1.0, SMALL_BULB_H, clampf((d.S - 15.0) / 2.6, 0.0, 1.0))
	var secs := ShipKit.body(kind, d.big, w, hh, nose)
	if not d.big and d.S < STAND_S:   # (the smallest no lower than at STAND_S aft of its bow: a man stands in its rooms, a cockpit before them)
		for sec: Array in secs:
			if float(sec[0]) > -0.6:
				sec[2] = float(sec[2]) * STAND_S / d.S
				sec[3] = float(sec[3]) * STAND_S / d.S
	return secs


## The fuselage of a body of kind `kind` (ShipKit.fuselage, its options as the kind has them: faceted, or smooth) - a flat
## kind's rim round it (ShipKit.rim: `opts` "rim" - how far out, x its own; "rim_zone", "rim_edge" its paint), over a cargo
## hatch's lintel where there's one, left off along its way.
static func _hull(d: ShipKit.Design, kind: String, secs: Array, paint: Callable, opts: Dictionary) -> ShipKit.Hull:
	var h := ShipKit.fuselage(d, secs, paint, ShipKit.body_opts(kind, opts))
	if ShipKit.RIMS.has(kind) and float(opts.get("rim", 1.0)) > 0.0:
		var y := INF
		var skip: Array = []
		if d.lay.has("hatch"):
			var hc: Dictionary = d.lay["hatch"]
			y = float(hc["y1"]) + ShipKit.HATCH_FRAME_W + 0.5
			skip = [[float(hc["z0"]) - 3.0, float(hc["z1"]) + 3.0]]
		var was := d.use("plating#rimR")
		var ids := _sided(d, h, "plating#rim", 0.0, 0.25)
		ShipKit.rim(d, h, kind, float(opts.get("rim", 1.0)), clampf(d.S * 0.022, 0.18, 1.6), int(opts.get("rim_zone", EmpireKit.MAIN)), int(opts.get("rim_edge", EmpireKit.ACCENT)), y, skip, ids)
		d.use(was)
	return h


## The next number of a kind of part (`key`: "pylons"...) - each its own id.
static func _count(d: ShipKit.Design, key: String) -> int:
	var n := int(d.get_meta(key, 0))
	d.set_meta(key, n + 1)
	return n


## Is the circle `r` round (x, y) into the skin at z (any of its rim, or its middle, inside the section)?
static func _in_skin(h: ShipKit.Hull, z: float, x: float, y: float, r: float) -> bool:
	var s := h.sec(z)
	var top := float(s["top"])
	var bot := float(s["bot"])
	if y - r > top or y + r < bot:
		return false
	for k in 13:
		var px := absf(x)
		var py := y
		if k < 12:
			px = absf(x + cos(TAU * k / 12.0) * r)
			py = y + sin(TAU * k / 12.0) * r
		if py < top and py > bot and px < h.hw_at(z, py):
			return true
	return false


## How far forward along the ship an engine `r` round (x, y) can start, its cowl outside the hull's skin from there aft.
static func _clear_from(h: ShipKit.Hull, x: float, y: float, r: float) -> float:
	var step := maxf((h.z1() - h.z0()) / 200.0, 0.08)
	var z := h.z1()
	while z > h.z0():
		if _in_skin(h, z, x, y, r):
			return z + step
		z -= step
	return h.z0()


## Main engines at `pts` ([Vector2 (x, y)...], unit space), radius `r` (unit), their nozzles' rims at z1 (unit): each
## from z0 (unit) aft - or from where it clears the hull's skin if that's further aft (an engine never into the rooms:
## a hand's depth into the skin at most; at the least a stub on the transom) - held off the hull on a pylon (`pyl`:
## [zone, edge]; [] none) where it stands clear of it.
static func _mains(d: ShipKit.Design, h: ShipKit.Hull, pts: Array, z0: float, z1: float, r: float, zone: int, band: int, opts := {}, pyl := []) -> void:
	var S := d.S
	for p: Vector2 in pts:
		var x := p.x * S
		var y := p.y * S
		var rr := r * S
		var b := z1 * S
		var a := minf(maxf(z0 * S, _clear_from(h, x, y, rr * 1.12) - 0.2), b - 0.12 * S)
		var cased := float(d.p("cowl_size")) > 0.0
		var eo := opts.duplicate()
		eo["cased"] = cased
		ShipKit.nacelle(d, x, y, a, b, rr, zone, band, eo)
		if cased:
			var en := (d.lay["engines"] as Array).size() - 1
			var e: Array = d.lay["engines"][en]
			var el := (b - a) * float(d.p("engine_length"))
			var ze := float(e[2]) + el * 0.1
			DRESS.casing(d, en, e[0], e[1], ze - el, ze - el * 0.27, e[3], d.emp in ["minoa", "pirates"])
		if pyl.is_empty():
			continue
		var zc := clampf(lerpf(a, b, 0.4), h.z0() + 0.5, h.z1() - 0.4)
		var e := Vector3(x, y, zc)
		var on := ShipKit._nearest(h, e)
		if on.distance_to(e) > rr * 1.3:
			_pylon(d, "engines#pylon%d" % _count(d, "pylons"), on, e, minf(0.16 * S, (b - a) * 0.5), rr * 0.4, pyl[0], pyl[1])


## Outrigger engine pods (ShipKit.pod) at (x, y) and (-x, y) - one if x is 0 - from z0 to z1 (unit space), radius r,
## each held off the hull on a pylon at each of `along` (how far along the pod) from the skin nearest it (`pyl`: [zone,
## edge]; [] none - on a ring, a column, that holds them).
static func _outriggers(d: ShipKit.Design, h: ShipKit.Hull, x: float, y: float, z0: float, z1: float, r: float, zone: int, band: int, pyl := [], along := [0.32, 0.72], tone := EmpireKit.LAMP_BLUE) -> void:
	var S := d.S
	for sx in ([1.0] if x == 0.0 else [1.0, -1.0]):
		var px: float = sx * x * S
		ShipKit.pod(d, px, y * S, z0 * S, z1 * S, r * S, zone, band, tone)
		var en := (d.lay["engines"] as Array).size() - 1
		var pd: Array = (d.lay["pods"] as Array)[-1]
		var p0: Vector3 = pd[0]
		var pl := (z1 - z0) * S
		DRESS.casing(d, en, p0.x, p0.y, p0.z + pl * 0.08, p0.z + pl * 0.5, pd[2])
		if pyl.is_empty():
			continue
		for f: float in along:
			var z := clampf(lerpf(z0, z1, f) * S, h.z0() + 0.2 * S, h.z1() - 0.06 * S)
			var e := Vector3(px, y * S, z)
			var on := ShipKit._nearest(h, e)
			_pylon(d, "engines#pylon%d" % _count(d, "pylons"), on, e, minf(0.13 * S, (z1 - z0) * S * 0.22), r * S * 0.42, pyl[0], pyl[1])


## A hoop round the ship in its own plane (the ring of an Athenian, an Ionian, a raider's spiked wheel): two arcs of
## radius r round (0, y, zc) (unit space), `w` wide (in the plane), `t` thick, from its front to its back - each a wing
## of its own ("wings#ring" R / L), not folding; both ends on the hull's flanks (a0: how far round from its nose).
static func _hoop(d: ShipKit.Design, y: float, zc: float, r: float, w: float, t: float, zone: int, edge: int, a0 := 1.15) -> void:
	var S := d.S
	_wings(d, [[ShipKit.arc(Vector3(0, y * S, zc * S), r * S, -a0, a0, w * S, t * S, 22, 0.0, true), zone, edge, [EmpireKit.MAIN, 0.0, 1.0, 0.4, 0.02]]], 0.0, Vector3.ZERO, "ring")


## The containers' size on a big ship's racks.
static func _box_of(S: float) -> Vector3:
	return Vector3(clampf(S * 0.07, 2.4, 3.2), clampf(S * 0.07, 2.4, 3.0), clampf(S * 0.16, 5.0, 7.0))


# --- Athens -----------------------------------------------------------------------------------------
# Marble and navy, gold trim, the owl: an arrowhead's flat wedge with crescents off its stern and four engines across
# its transom (the fighters); a lens ringed by a hoop, an outrigger pod on each side of it (their second kind); the
# temple carrier - a squared hull, a colonnade on its back, five engines (the traders); a broad wedge liner, pods
# under its wings (their second kind).

static func _athens(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	if d.big and d.v == 0:
		var kind := "box"
		var secs := _body_of(d, kind, 1.0, 1.0)
		var door := _door(d, secs)
		var can := _pano([-0.9, -0.76, 4], ShipKit.RING)
		var h := _hull(d, kind, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON,
			[[-0.74, -0.7, EmpireKit.GOLD], [0.56, 0.6, EmpireKit.GOLD], [-0.9, -0.74, EmpireKit.ACCENT, 0.2]], can), {"door": door, "cuts": [can[0], can[1], -0.74, -0.7, 0.56, 0.6]})
		_canopy(d, h, can[0], can[1], can[2], 2)
		_plating(d, h, "0", -0.66 * S, 0.5 * S, 0.21, 0.31, clampi(int(S / 3.4), 5, 16), 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i % 3 != 1 else -1, 0.08)
		_plating(d, h, "1", -0.66 * S, 0.5 * S, 0.34, 0.44, clampi(int(S / 4.2), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT if i % 4 == 0 else EmpireKit.MAIN, 0.07)
		# A temple amidships: its colonnade down both sides, the entablature and its frieze, a navy roof.
		var top := h.top(0.0)
		var hw := 0.2 * S
		var tl := 0.74 * S
		var th := clampf(S * 0.11, 2.6, 9.0)
		var cols := clampi(int(tl / maxf(th * 0.5, 1.6)), 6, 14)
		_part(d, "fittings#temple", Vector3(0, top, 0.0), Vector3.UP, Vector3.FORWARD)
		# (its plan rounded at the ends, as an apsidal temple's; its foot follows the back's curve down)
		_storey(d.core, 0.0, hw + 0.45, tl * 0.5 + 0.45, [[top - 0.055 * S, 1.0], [top + 0.3, 1.0]], EmpireKit.MAIN)
		_storey(d.core, 0.0, hw + 0.15, tl * 0.5 + 0.15, [[top + 0.25, 1.0], [top + 0.6, 1.0]], EmpireKit.MAIN)
		_storey(d.core, 0.0, hw * 0.65, tl * 0.42, [[top + 0.6, 1.0], [top + 0.6 + th, 1.0]], EmpireKit.MAIN)
		var wids := _sided(d, h, "fittings#templewindows", 0.0, h.t_at(0.0, top - 1.4))
		for sx in [-1.0, 1.0]:
			for i in 10:   # (the frieze round its flank)
				var q := range(4).map(func(k: int) -> Vector3:
					var a := lerpf(-0.36, 0.36, (i + (1 if k in [1, 2] else 0)) / 10.0) * PI
					var p := ShipKit.round_at(a, 4.0)
					return Vector3(sx * (hw + 0.09) * p.x, top + 0.6 + th * (1.04 if k < 2 else 1.22), (tl * 0.5 + 0.09) * p.y))
				d.core.quad(q[0], q[1], q[2], q[3], EmpireKit.FRIEZE, Vector3(0, (q[0] as Vector3).y, ((q[0] as Vector3).z + (q[1] as Vector3).z) * 0.5), maxf(roundf((q[0] as Vector3).distance_to(q[1]) / (th * 0.3)), 1.0) / 40.0)
			ShipKit.windows(d, h, top - 1.4, -0.3 * S, 0.3 * S, 3.2, 1.4, 0.6, EmpireKit.LAMP, wids)
		_storey(d.core, 0.0, hw, tl * 0.5, [[top + 0.6 + th, 1.0], [top + 0.6 + th * 1.26, 1.0]], EmpireKit.MAIN)
		_storey(d.core, 0.0, hw + 0.25, tl * 0.5 + 0.25, [[top + 0.6 + th * 1.25, 0.99], [top + 0.6 + th * 1.28, 1.0], [top + 0.6 + th * 1.32, 1.0], [top + 0.6 + th * 1.34, 0.99]], EmpireKit.GOLD)
		var cr := th * 0.075   # (its colonnade all the way round: evenly along the plan's curve)
		var spots := _round(hw - cr * 1.4, tl * 0.5 - cr * 1.4, cols * 2 + 4)
		var nc := {"R": 0, "L": 0}
		for p: Vector2 in spots:
			var sd := "R" if p.x > 0.0 else "L"
			var at := Vector3(p.x, top + 0.6, p.y)
			_part(d, "fittings#column%s%d" % [sd, nc[sd]], at, Vector3.UP, Vector3.FORWARD, "fittings#temple")
			nc[sd] += 1
			_column(d.core, at, th, cr)
		d.use("fittings#temple")
		var ry := top + 0.6 + th * 1.33
		var rise := hw * 0.5
		_part(d, "fittings#roof", Vector3(0, ry, 0.0), Vector3.UP, Vector3.FORWARD, "fittings#temple")
		m = d.core
		_storey(m, 0.0, hw, tl * 0.5, [[ry, 1.0], [ry + rise * 0.3, 0.95], [ry + rise * 0.6, 0.81], [ry + rise * 0.85, 0.58], [ry + rise * 0.97, 0.32], [ry + rise, 0.12]], EmpireKit.ACCENT, 3.4)
		for sz in [-1.0, 1.0]:   # (the owl's shield over each end)
			var c := Vector3(0, ry + rise * 0.42, sz * (tl * 0.5 - 0.1))
			m.cyl(c - Vector3(0, 0, sz * rise * 0.5), c, rise * 0.46, rise * 0.46, EmpireKit.GOLD, 20)
			m.disc(c + Vector3(0, 0, sz * 0.02), Vector3(0, 0, sz), Vector3.UP, rise * 0.4, EmpireKit.ROUNDEL, 20)
		d.use("hull")
		# Scythes aft, curving forward; five engines - a pair low on each quarter on pylons, one high over the doorway.
		var y := -0.02 * S
		_wings(d, [[DRESS.shape(S, -0.04, [[0.16, 0.0, 0.16, 0.66], [0.34, 0.14, 0.32, 0.62], [0.5, 0.38, 0.48, 0.7], [0.58, 0.7, 0.575, 0.84]], 0.04, 0.012, 10, true, 0.06), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]], 0.5, Vector3(0.2 * S, y, 0.5 * S))
		_mains(d, h, [Vector2(0.31, 0.02), Vector2(-0.31, 0.02), Vector2(0.31, 0.15), Vector2(-0.31, 0.15)], 0.42, 1.0, 0.062, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.GOLD])
		_mains(d, h, [Vector2(0.0, 0.21)], 0.44, 1.0, 0.07, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.GOLD])
		ShipKit.roundel(d, h, -0.56 * S, 0.0, 0.07 * S, EmpireKit.GOLD, false)
		ShipKit.roundel(d, h, -0.52 * S, 0.27, 0.055 * S)
		_lamps(d, h, -0.6, 0.5, 0.36)
		DRESS.armour(d, h, {"back": false, "t": [0.13, 0.19]})
		DRESS.frieze(d, h, -0.5, 0.5, 0.2, 0.225)
		_fit(d, h, door, {"hatch": false, "radar": -0.66, "windows_to": 0.5})
	elif d.big:
		# The liner: a broad wedge, the owl's roundel across its back, gold edges; pods slung under its quarters.
		var kind := "wedge"
		var secs := _body_of(d, kind, 0.72, 1.06)
		var door := _door(d, secs)
		var can := _pano([-0.78, -0.6, 3], 16)
		var h := _hull(d, kind, secs, _paint(16, EmpireKit.ACCENT, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON,
			[[-0.5, -0.46, EmpireKit.GOLD], [0.6, 0.64, EmpireKit.GOLD]], can), {"door": door, "rim": 0.5, "cuts": [can[0], can[1], -0.5, -0.46, 0.6, 0.64]})
		_canopy(d, h, can[0], can[1], can[2], 2)
		DRESS.armour(d, h, {"emblem": [-0.2, 0.11]})
		_wings(d, [[DRESS.shape(S, 0.05, [[0.14, -0.1, 0.14, 0.64], [0.32, 0.12, 0.3, 0.62], [0.48, 0.38, 0.46, 0.66], [0.6, 0.68, 0.59, 0.78]], 0.04, 0.012, 10, true, 0.06), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]])
		_plating(d, h, "1", -0.3 * S, 0.6 * S, 0.3, 0.42, clampi(int(S / 4.0), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT if i % 3 == 0 else EmpireKit.MAIN, 0.06)
		# (gold-edged fins rising off its quarters, canted out)
		for sx in [-1.0, 1.0]:
			var x0: float = h.hw(0.5 * S) * 0.7
			_fin(d, "fins#" + ("R" if sx > 0.0 else "L"), "hull", Vector3(sx * x0, h.top(0.5 * S) * 0.6, 0.36 * S), Vector3(sx * x0, h.top(0.5 * S) * 0.6, 0.74 * S),
				Vector3(sx * (x0 + 0.08 * S), 0.26 * S, 0.62 * S), Vector3(sx * (x0 + 0.08 * S), 0.26 * S, 0.8 * S), 0.025 * S, 0.01 * S, 3, EmpireKit.ACCENT, EmpireKit.GOLD)
		# Its drives: three across the transom's upper half, a pod under each quarter on two pylons.
		_mains(d, h, [Vector2(0.0, 0.16), Vector2(0.17, 0.12), Vector2(-0.17, 0.12)], 0.8, 1.02, 0.055, EmpireKit.MAIN, EmpireKit.ACCENT, {"fins": 4}, [EmpireKit.MAIN, EmpireKit.GOLD])
		_outriggers(d, h, 0.34, -0.1, 0.0, 0.88, 0.05, EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.ACCENT, EmpireKit.GOLD], [0.35, 0.8])
		ShipKit.roundel(d, h, -0.2 * S, 0.0, 0.11 * S, EmpireKit.GOLD, false)
		ShipKit.roundel(d, h, 0.2 * S, 0.27, 0.05 * S)
		_lamps(d, h, -0.5, 0.5, 0.3)
		_fit(d, h, door, {"hatch": false, "radar": 0.3, "windows_to": 0.4})
	elif d.v == 0:
		# The arrowhead: a flat wedge, crescents off its stern quarters sweeping forward, four engines across its transom.
		var kind := "wedge"
		var secs := _body_of(d, kind, 1.0, 1.0)
		var door := _door(d, secs)
		var can := _pano([-0.66, -0.4, 3], 16)
		var h := _hull(d, kind, secs, _paint(16, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON,
			[[-0.32, -0.28, EmpireKit.GOLD], [0.56, 0.6, EmpireKit.GOLD]], can), {"door": door, "cuts": [can[0], can[1], -0.32, -0.28, 0.56, 0.6], "rim": 0.8, "rim_edge": EmpireKit.GOLD})
		_canopy(d, h, can[0], can[1], can[2])
		DRESS.armour(d, h, {"emblem": [0.14, 0.085], "chin": false})
		_wings(d, [[DRESS.shape(S, 0.07, [[0.1, -0.12, 0.1, 0.66], [0.3, 0.02, 0.29, 0.62], [0.46, 0.24, 0.43, 0.66], [0.55, 0.5, 0.53, 0.75], [0.58, 0.84, 0.575, 0.88]], 0.035, 0.01, 10, true, 0.06), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]], 0.55, Vector3(0.3 * S, 0.07 * S, 0.6 * S))
		for sx in [-1.0, 1.0]:
			_fin(d, "fins#" + ("R" if sx > 0.0 else "L"), "hull", Vector3(sx * 0.12 * S, 0.1 * S, 0.38 * S), Vector3(sx * 0.12 * S, 0.1 * S, 0.74 * S), Vector3(sx * 0.2 * S, 0.27 * S, 0.66 * S), Vector3(sx * 0.2 * S, 0.27 * S, 0.8 * S), 0.022 * S, 0.008 * S, 3, EmpireKit.ACCENT, EmpireKit.GOLD)
		_mains(d, h, [Vector2(0.13, -0.005), Vector2(-0.13, -0.005), Vector2(0.255, 0.0), Vector2(-0.255, 0.0)], 0.8, 1.04, 0.052, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.roundel(d, h, 0.14 * S, 0.0, 0.085 * S, EmpireKit.GOLD, false)
		_lamps(d, h, -0.5, 0.45, 0.24)
		_fit(d, h, door, {"hatch": false})
	else:
		# The ring: a lens of marble inside a navy hoop, an outrigger pod on each side of the hoop, two engines aft.
		var kind := "lens"
		var secs := _body_of(d, kind, 0.78, 1.0)
		var door := _door(d, secs)
		var can := _pano([-0.72, -0.44, 3], ShipKit.RING)
		var h := _hull(d, kind, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON,
			[[-0.36, -0.32, EmpireKit.GOLD], [0.5, 0.54, EmpireKit.GOLD]], can), {"door": door, "cuts": [can[0], can[1], -0.36, -0.32, 0.5, 0.54], "rim": 0.6, "rim_edge": EmpireKit.GOLD})
		_canopy(d, h, can[0], can[1], can[2])
		_plating(d, h, "0", -0.3 * S, 0.48 * S, 0.2, 0.31, 5, 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i != 2 else -1, 0.05)
		_hoop(d, 0.045, 0.04, 0.56, 0.15, 0.03, EmpireKit.ACCENT, EmpireKit.GOLD, 1.2)
		DRESS.armour(d, h, {"emblem": [0.12, 0.085], "chin": false})
		for sx in [-1.0, 1.0]:   # (its spokes: a pair of columns out to the hoop on each side)
			for z in [-0.06, 0.14]:
				_pylon(d, "engines#pylon%d" % _count(d, "pylons"), Vector3(sx * h.hw_at(z * S, 0.045 * S) * 0.95, 0.045 * S, z * S), Vector3(sx * 0.54 * S, 0.045 * S, z * S), 0.05 * S, 0.035 * S, EmpireKit.MAIN, EmpireKit.GOLD)
		_outriggers(d, h, 0.6, 0.045, -0.3, 0.42, 0.045, EmpireKit.MAIN, EmpireKit.ACCENT)
		_mains(d, h, [Vector2(0.15, 0.0), Vector2(-0.15, 0.0)], 0.5, 1.0, 0.062, EmpireKit.MAIN, EmpireKit.ACCENT)
		ShipKit.roundel(d, h, 0.12 * S, 0.0, 0.085 * S, EmpireKit.GOLD, false)
		ShipKit.roundel(d, h, 0.14 * S, 0.27, 0.05 * S)
		_lamps(d, h, -0.5, 0.45)
		_fit(d, h, door, {"hatch": false})


## A storey of a building on a ship's back, its plan `hx` x `hz` (half, m) round (0, `z`), `sq` square: `lv` - [[height, how
## much of the plan]...] from its foot to its top.
static func _storey(m: EmpireKit.Mesher, z: float, hx: float, hz: float, lv: Array, zone: int, sq := 4.0) -> void:
	ShipKit.loft(m, lv.map(func(q: Array) -> Array: return [Vector3(0, q[0], z), Vector3(hx * float(q[1]), 0, 0), Vector3(0, 0, hz * float(q[1])), sq]), zone, [true, true], 24)


## `n` places evenly along that plan's edge, the same on either side of its long middle: [Vector2 (x, z)...].
static func _round(hx: float, hz: float, n: int, sq := 4.0) -> Array:
	var ps: Array = []
	var s: Array = [0.0]
	for i in 129:
		var q := ShipKit.round_at(TAU * i / 128.0 + PI * 0.5, sq)
		ps.append(Vector2(q.x * hx, q.y * hz))
		if i > 0:
			s.append(float(s[-1]) + (ps[i] as Vector2).distance_to(ps[i - 1]))
	var out: Array = []
	var j := 0
	for k in n:
		var w := float(s[-1]) * (k + 0.5) / n
		while float(s[j + 1]) < w:
			j += 1
		out.append((ps[j] as Vector2).lerp(ps[j + 1], (w - float(s[j])) / maxf(float(s[j + 1]) - float(s[j]), 1e-5)))
	return out


## A column: a base, a fluted shaft tapering up, its capital.
static func _column(m: EmpireKit.Mesher, at: Vector3, ht: float, r: float) -> void:
	m.cyl(at, at + Vector3(0, ht * 0.05, 0), r * 1.35, r * 1.2, EmpireKit.MAIN, 10)
	m.cyl(at + Vector3(0, ht * 0.05, 0), at + Vector3(0, ht * 0.92, 0), r, r * 0.84, EmpireKit.MAIN, 10, false)
	m.cyl(at + Vector3(0, ht * 0.92, 0), at + Vector3(0, ht * 0.96, 0), r * 0.9, r * 1.3, EmpireKit.GOLD, 10)
	m.boxat(Vector3(r * 2.8, ht * 0.04, r * 2.8), at + Vector3(0, ht * 0.98, 0), EmpireKit.MAIN)


# --- Sparta -----------------------------------------------------------------------------------------
# An iron frame under cream and crimson plates, everything cut flat: a ridged, faceted dart with three engines in a
# triangle (the fighters); a wide octagonal shield of a hull, four engines in a block (their second kind); the carrier -
# a squared hull under a flight deck, six engines in two stacks (the traders); a squared freighter of crimson modules,
# a pod over each shoulder (their second kind). The lambda on an eight-sided shield, guns down its sides.

static func _sparta(d: ShipKit.Design) -> void:
	var S := d.S
	var kind: String = ["facet", "lens"][d.v] if not d.big else ["box", "facet"][d.v]
	var secs: Array
	if d.big:
		secs = _body_of(d, kind, 1.0 if d.v == 0 else 1.12, 0.98 if d.v == 0 else 0.74)
	elif d.v == 0:
		secs = _body_of(d, kind, 0.95, 1.0)
	else:
		secs = _body_of(d, kind, 1.0, 1.02)
	var door := _door(d, secs)
	var ring := 16 if kind != "lens" else 12
	var fwd := clampf((S - 14.85) / 2.75, 0.0, 1.0) * 0.1   # (the glass further forward as it grows: its bridge's room reaching on)
	var can := _pano([-0.9, -0.76, 2] if d.big else ([-0.76 - fwd, -0.48 - fwd, 3] if kind != "lens" else [-0.78, -0.5, 2]), ring)
	# Armour in alternate plates of cream and crimson over an iron frame; faceted.
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if z > float(can[0]) and z < float(can[1]) and f < float(can[2]) / float(ring):
			return -2
		if f > 0.4 or f > 0.2 and f < 0.25:   # (iron underneath, and the works showing between its armour's two rows)
			return EmpireKit.IRON
		var cream := z > -0.2 and z < -0.12 or z > 0.46 and z < 0.6 or z < -0.88
		return EmpireKit.MAIN if cream else EmpireKit.ACCENT
	var h := _hull(d, kind, secs, paint, {"door": door, "ring": ring, "cuts": [can[0], can[1]], "rim": 0.75, "rim_zone": EmpireKit.ACCENT, "rim_edge": EmpireKit.IRON})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	_plating(d, h, "0", -0.62 * S, 0.56 * S, 0.2, 0.3, clampi(int(S / 2.4), 5, 18), 1, func(i: int, _r: int) -> int: return [EmpireKit.ACCENT, EmpireKit.ACCENT, EmpireKit.MAIN][i % 3] if i % 5 != 3 else -1, clampf(S * 0.006, 0.07, 0.2))
	_plating(d, h, "1", -0.5 * S, 0.5 * S, 0.33, 0.42, clampi(int(S / 3.0), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT if i % 4 != 0 else EmpireKit.MAIN, clampf(S * 0.005, 0.06, 0.16))
	# The shield on its back: eight-sided, the lambda on it (an emblem of its own) - the second kind's covering its back.
	var sz := 0.15 if not (d.v == 1 and not d.big) else 0.05
	var top := h.top(sz * S)
	var sr := (0.2 if d.big else (0.15 if d.v == 0 else 0.22)) * S
	var oct := PackedVector2Array()
	for k in 8:
		oct.append(Vector2(cos(TAU * (k + 0.5) / 8.0), sin(TAU * (k + 0.5) / 8.0)) * sr + Vector2(0, sz * S))
	_part(d, "emblem#shield", Vector3(0, top, sz * S), Vector3.UP, Vector3.FORWARD)
	d.core.slab(oct, Transform3D(Basis.IDENTITY, Vector3(0, top + 0.012 * S, 0)), 0.03 * S, EmpireKit.ACCENT, EmpireKit.GOLD)
	d.core.disc(Vector3(0, top + 0.028 * S, sz * S), Vector3.UP, Vector3.FORWARD, sr * 0.8, EmpireKit.ROUNDEL, 32)
	d.use("hull")
	if d.big and d.v == 0:
		# The carrier: a flight deck over its back, overhanging both flanks - hazard lines, its strip lit; magazines under.
		var dt := h.top(-0.3 * S)
		_part(d, "fittings#deck", Vector3(0, dt, -0.3 * S), Vector3.UP, Vector3.FORWARD)
		var t := 0.006 * S + 0.15
		var edge := [[-0.69, 0.09], [-0.675, 0.16], [-0.64, 0.215], [-0.56, 0.265], [-0.42, 0.3], [-0.22, 0.318], [-0.02, 0.312], [0.08, 0.28], [0.13, 0.22], [0.145, 0.15]]
		ShipKit.loft(d.core, edge.map(func(q: Array) -> Array: return [Vector3(0, dt + 0.12, float(q[0]) * S), Vector3(float(q[1]) * S, 0, 0), Vector3(0, t, 0), 6.0]), EmpireKit.IRON, [true, true], 24)
		ShipKit.loft(d.core, ShipKit.spline([[-0.64, 0.1, 0.01], [-0.5, 0.19, 0.026], [-0.22, 0.235, 0.03], [0.02, 0.21, 0.026], [0.12, 0.12, 0.012]].map(func(q: Array) -> Array:   # (its cradle, swelling under it)
			return [Vector3(0, dt + 0.1 - float(q[2]) * S, float(q[0]) * S), Vector3(float(q[1]) * S * 1.12, 0, 0), Vector3(0, float(q[2]) * S, 0), 2.6]), 2), EmpireKit.ACCENT)
		d.core.boxat(Vector3(0.34 * S, 0.06, 0.03 * S), Vector3(0, dt + 0.3 + 0.006 * S, -0.62 * S), EmpireKit.HAZARD)
		d.core.boxat(Vector3(0.02 * S, 0.06, 0.62 * S), Vector3(0, dt + 0.3 + 0.006 * S, -0.27 * S), EmpireKit.GOLD)
		for sx in [-1.0, 1.0]:   # (lit along its edge)
			ShipKit.loft(d.core, edge.slice(2, 9).map(func(q: Array) -> Array: return [Vector3(sx * float(q[1]) * 0.93 * S, dt + 0.12 + t * 0.86, float(q[0]) * S), Vector3(0.006 * S, 0, 0), Vector3(0, 0.05 + 0.001 * S, 0), 2.0]), EmpireKit.LAMP, [true, true], 6)
		d.use("hull")
		_wings(d, [[DRESS.shape(S, 0.0, [[0.18, 0.28, 0.18, 0.76], [0.42, 0.46, 0.41, 0.8], [0.58, 0.64, 0.57, 0.92]], 0.045, 0.02, 10, true, -0.05),
			EmpireKit.ACCENT, EmpireKit.MAIN, [EmpireKit.MAIN, 0.1, 0.8, 0.4, 0.03]]])
		_mains(d, h, ShipKit.cluster("stack", 3, Vector2(0.33, 0.06), 0.055) + ShipKit.cluster("stack", 3, Vector2(-0.33, 0.06), 0.055), 0.46, 1.0, 0.055,
			EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.STEEL}, [EmpireKit.IRON, EmpireKit.STEEL])
	elif d.big:
		# The freighter: crimson cargo modules banded in iron down its flanks; a pod over each shoulder; four engines.
		var cs := _box_of(S)
		var n := maxi(int(0.8 * S / (cs.z * 1.06)), 2)
		for sx in [-1.0, 1.0]:
			_cargo(d, "fittings#cargo" + ("R" if sx > 0.0 else "L"), Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 0.5, -0.44 * S), sx, n, 2, cs, [EmpireKit.ACCENT, EmpireKit.IRON, EmpireKit.MAIN])
		for k in 5:
			var z := (-0.6 + k * 0.28) * S
			_part(d, "plating#hoop%d" % k, h.pt(z, 0.0), Vector3.UP, Vector3.FORWARD)
			ShipKit.band(d, h, z - 0.012 * S, z + 0.012 * S, EmpireKit.IRON, clampf(S * 0.008, 0.1, 0.5))
			d.use("hull")
		_wings(d, [[DRESS.shape(S, 0.0, [[0.18, 0.34, 0.18, 0.78], [0.4, 0.5, 0.39, 0.82], [0.54, 0.66, 0.53, 0.94]], 0.045, 0.02, 10, true, -0.05),
			EmpireKit.ACCENT, EmpireKit.MAIN, [EmpireKit.MAIN, 0.1, 0.8, 0.4, 0.03]]])
		_mains(d, h, ShipKit.cluster("stack", 2, Vector2(0.3, 0.06), 0.05) + ShipKit.cluster("stack", 2, Vector2(-0.3, 0.06), 0.05),
			0.5, 1.0, 0.05, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.STEEL}, [EmpireKit.IRON, EmpireKit.STEEL])
		_outriggers(d, h, 0.2, 0.25, -0.1, 0.92, 0.045, EmpireKit.IRON, EmpireKit.ACCENT, [EmpireKit.IRON, EmpireKit.STEEL], [0.4, 0.8], EmpireKit.LAMP_OWN)
	elif d.v == 0:
		_wings(d, [[DRESS.shape(S, 0.0, [[0.1, -0.16, 0.1, 0.62], [0.36, 0.22, 0.34, 0.7], [0.54, 0.56, 0.53, 0.88]], 0.05, 0.02, 10, true, -0.05),
			EmpireKit.ACCENT, EmpireKit.MAIN, [EmpireKit.MAIN, 0.12, 0.85, 0.42, 0.02]]], 0.7, Vector3(0.16 * S, 0, 0.3 * S))
		_mains(d, h, [Vector2(0.2, 0.0), Vector2(-0.2, 0.0), Vector2(0.0, 0.19)], 0.36, 1.0, 0.062, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.STEEL}, [EmpireKit.IRON, EmpireKit.STEEL])
	else:
		# The shield: a wide, flat, eight-sided hull; canards forward, short wings aft; four engines in a block.
		_wings(d, [[ShipKit.bowed(ShipKit.wing(Vector3(0.07 * S, 0.07 * S, -0.62 * S), Vector3(0.07 * S, 0.07 * S, -0.4 * S), Vector3(0.3 * S, 0.07 * S, -0.44 * S), Vector3(0.3 * S, 0.07 * S, -0.34 * S), 0.022 * S, 0.01 * S, 3), 0.3, 0.1),
			EmpireKit.MAIN, EmpireKit.ACCENT]], 0.0, Vector3.ZERO, "canard")
		_wings(d, [[DRESS.shape(S, 0.02, [[0.2, 0.2, 0.2, 0.68], [0.38, 0.4, 0.37, 0.74], [0.5, 0.6, 0.49, 0.86]], 0.045, 0.02, 10, true, -0.05), EmpireKit.ACCENT, EmpireKit.MAIN, [EmpireKit.MAIN, 0.1, 0.8, 0.4, 0.03]]])
		for sx in [-1.0, 1.0]:
			_fin(d, "fins#" + ("R" if sx > 0.0 else "L"), "hull", Vector3(sx * 0.12 * S, 0.1 * S, 0.44 * S), Vector3(sx * 0.12 * S, 0.1 * S, 0.76 * S), Vector3(sx * 0.16 * S, 0.3 * S, 0.68 * S), Vector3(sx * 0.16 * S, 0.3 * S, 0.8 * S), 0.02 * S, 0.01 * S, 3, EmpireKit.ACCENT, EmpireKit.IRON)
		_mains(d, h, ShipKit.cluster("grid", 4, Vector2(0.0, 0.035), 0.05).map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x) * 0.13, 0.0)), 0.8, 1.04, 0.05,
			EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.STEEL})
	DRESS.armour(d, h, {"emblem": [sz, sr / S], "back": not (d.big and d.v == 0), "shoulders": not (d.big and d.v == 0), "chin": kind != "lens"})
	# The guns: housings on the flanks, barrels forward - each a part of its own.
	var gr := clampf(S * 0.011, 0.1, 0.4)
	var gy := 0.04 if kind != "lens" else 0.085   # (over its rim)
	for sx in [-1.0, 1.0]:
		for k in (2 if not d.big else 3):
			var z := (0.1 + k * 0.14) * S if not d.big else (-0.56 + k * 0.1) * S
			var x: float = sx * (h.hw_at(z, gy * S) + gr * 2.2)
			_gun(d, "fittings#gun%s%d" % ["R" if sx > 0.0 else "L", k], Vector3(x, gy * S, z), clampf(S * 0.32, 2.5, 9.0), gr)
	_lamps(d, h, -0.5, 0.4, 0.3)
	_fit(d, h, door)


# --- Minoa ------------------------------------------------------------------------------------------
# Cream and red, teal, gold; twin prow horns: the manta - a wide flat lens, two engines low at its stern (the fighters);
# the nautilus - a near-spherical shell, three engines (their second kind); the hauler - a squared hull, the double
# axe's crescents fore and aft of its hold, four engines in a row (the traders); the dolphin liner - a round-bellied
# hull, pods on pylons beside it, three engines (their second kind).

static func _minoa(d: ShipKit.Design) -> void:
	var S := d.S
	var kind: String = (["lens", "bulb"] if not d.big else ["wedge", "bulb"])[d.v]
	var secs: Array
	match [d.big, d.v]:
		[false, 0]: secs = _body_of(d, kind, 0.9, 1.02)
		[false, 1]: secs = _body_of(d, kind, 1.0, 1.0)
		[true, 0]: secs = _body_of(d, kind, 1.04, 1.0)
		_: secs = _body_of(d, kind, 0.66, 0.92)
	var door := _door(d, secs)
	var can := _pano([-0.9, -0.76, 4] if d.big else ([-0.72, -0.42, 3] if kind != "bulb" else [-0.86, -0.6, 3]), ShipKit.RING)
	var h := _hull(d, kind, secs, _paint(ShipKit.RING, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.ACCENT2, EmpireKit.IRON,
		[[0.46, 0.52, EmpireKit.ACCENT], [-0.38, -0.34, EmpireKit.GOLD]], can), {"door": door, "cuts": [can[0], can[1], 0.46, 0.52, -0.38, -0.34], "rim": 1.25, "rim_zone": EmpireKit.ACCENT2, "rim_edge": EmpireKit.ACCENT})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	_plating(d, h, "0", -0.3 * S, 0.44 * S, 0.2, 0.31, clampi(int(S / 2.6), 5, 16), 1, func(i: int, _r: int) -> int: return (EmpireKit.MAIN if i % 4 != 2 else EmpireKit.ACCENT) if i % 5 != 4 else -1, clampf(S * 0.004, 0.05, 0.14))
	_plating(d, h, "1", -0.6 * S, 0.5 * S, 0.34, 0.44, clampi(int(S / 3.2), 4, 14), 1, func(i: int, _r: int) -> int: return EmpireKit.ACCENT2 if i % 3 == 1 else EmpireKit.MAIN, clampf(S * 0.004, 0.045, 0.12))
	# The prow's horns: two prongs forward of the bow, tipped in red - each a part of its own.
	var hz := -0.44 if kind != "bulb" else -0.62
	for sx in [-1.0, 1.0]:
		var hx: float = minf(0.105 * S, h.hw(hz * S) * 0.8) / S
		var pts: Array = []
		for i in 7:
			var f := i / 6.0
			pts.append(Vector3(sx * lerpf(hx, hx * 0.5, f * f) * S, lerpf(0.0, 0.05, f * f) * S, lerpf(hz, -1.08, f) * S))
		_horn(d, "horns#" + ("R" if sx > 0.0 else "L"), pts, range(7).map(func(i: int) -> float: return lerpf(0.032, 0.004, i / 6.0) * S),
			range(6).map(func(i: int) -> int: return EmpireKit.MAIN if i < 4 else EmpireKit.ACCENT), 10, false, [Vector3(0, 0, 0.01 * S), -Vector3(0, 0, 0.02 * S), 0.038 * S, EmpireKit.GOLD])
	var y := 0.0
	if d.big and d.v == 0:
		# The hauler: the double axe fore and aft of its hold - a crescent each side - its holds racked under them.
		var c := Vector3(-0.04 * S, y, 0.16 * S)
		_wings(d, [[ShipKit.arc(c, 0.5 * S, 1.05, -1.05, 0.3 * S, 0.04 * S, 16, 0.7, true), EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.ACCENT2, 0.2, 0.8, 0.4, 0.03]]], 0.45, Vector3(0.24 * S, y, 0.16 * S))
		_mains(d, h, ShipKit.cluster("row", 2, Vector2(0.3, 0.02), 0.06) + ShipKit.cluster("row", 2, Vector2(-0.3, 0.02), 0.06), 0.44, 1.0, 0.06, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		ShipKit.roundel(d, h, -0.1 * S, 0.0, 0.1 * S, EmpireKit.GOLD, false)
	elif d.big:
		# The dolphin liner: a round-bellied hull, flippers and two pods on long pylons beside it, three engines in a triangle astern.
		_wings(d, [[DRESS.shape(S, 0.05, [[0.14, 0.12, 0.14, 0.62], [0.34, 0.24, 0.33, 0.66], [0.5, 0.5, 0.49, 0.8], [0.57, 0.8, 0.565, 0.92]], 0.035, 0.012, 10, true, 0.06), EmpireKit.ACCENT2, EmpireKit.ACCENT, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]])
		_outriggers(d, h, 0.42, 0.04, 0.0, 0.92, 0.055, EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.MAIN, EmpireKit.ACCENT], [0.3, 0.78], EmpireKit.LAMP_OWN)
		_mains(d, h, [Vector2(0.0, 0.2), Vector2(0.15, 0.1), Vector2(-0.15, 0.1)], 0.5, 1.0, 0.06, EmpireKit.MAIN, EmpireKit.ACCENT2, {}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		for sx in [-1.0, 1.0]:
			_fin(d, "fins#" + ("R" if sx > 0.0 else "L"), "hull", Vector3(sx * 0.1 * S, h.top(0.4 * S) - 0.02 * S, 0.3 * S), Vector3(sx * 0.1 * S, h.top(0.4 * S) - 0.02 * S, 0.6 * S),
				Vector3(sx * 0.2 * S, h.top(0.4 * S) + 0.14 * S, 0.56 * S), Vector3(sx * 0.2 * S, h.top(0.4 * S) + 0.14 * S, 0.68 * S), 0.022 * S, 0.008 * S, 4, EmpireKit.ACCENT, EmpireKit.GOLD)
		ShipKit.roundel(d, h, -0.2 * S, 0.0, 0.1 * S, EmpireKit.GOLD, false)
	elif d.v == 0:
		# The manta: the ray's wings over its rim, curling forward, red-edged; two engines low at its stern, a fin over each.
		_wings(d, [[DRESS.shape(S, 0.05, [[0.1, -0.1, 0.1, 0.62], [0.28, -0.08, 0.3, 0.6], [0.45, -0.04, 0.5, 0.42], [0.53, -0.12, 0.6, 0.14], [0.53, -0.34, 0.545, -0.28]], 0.035, 0.01, 12, true, 0.05), EmpireKit.ACCENT2, EmpireKit.ACCENT, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]], 0.55, Vector3(0.2 * S, 0.05 * S, 0.3 * S))
		_mains(d, h, [Vector2(0.17, -0.01), Vector2(-0.17, -0.01)], 0.5, 1.0, 0.064, EmpireKit.MAIN, EmpireKit.ACCENT)
		for sx in [-1.0, 1.0]:
			_fin(d, "fins#" + ("R" if sx > 0.0 else "L"), "hull", Vector3(sx * 0.17 * S, 0.06 * S, 0.62 * S), Vector3(sx * 0.17 * S, 0.06 * S, 0.88 * S), Vector3(sx * 0.22 * S, 0.24 * S, 0.86 * S), Vector3(sx * 0.22 * S, 0.24 * S, 0.94 * S), 0.022 * S, 0.008 * S, 4, EmpireKit.ACCENT, EmpireKit.GOLD)
		ShipKit.roundel(d, h, 0.1 * S, 0.0, 0.11 * S, EmpireKit.GOLD, false)
	else:
		# The nautilus: a shell coiled round itself - bands spiralling back over its crown; sails either side; three engines.
		_wings(d, [[DRESS.shape(S, 0.0, [[0.1, 0.02, 0.1, 0.6], [0.28, 0.1, 0.27, 0.62], [0.42, 0.3, 0.4, 0.7], [0.5, 0.62, 0.49, 0.82]], 0.035, 0.01, 10, true, 0.06), EmpireKit.ACCENT2, EmpireKit.MAIN, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]], 0.55, Vector3(0.14 * S, 0.0, 0.3 * S))
		for k in 4:
			var z := (-0.42 + k * 0.22) * S
			_part(d, "plating#coil%d" % k, h.pt(z, 0.0), Vector3.UP, Vector3.FORWARD)
			ShipKit.band(d, h, z - 0.015 * S, z + 0.015 * S, [EmpireKit.ACCENT, EmpireKit.ACCENT2][k % 2], clampf(S * 0.006, 0.06, 0.2), 0.0, 0.36 - k * 0.04)
			d.use("hull")
		_mains(d, h, [Vector2(0.0, 0.2), Vector2(0.17, -0.02), Vector2(-0.17, -0.02)], 0.5, 1.0, 0.056, EmpireKit.MAIN, EmpireKit.ACCENT2, {}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		ShipKit.roundel(d, h, -0.15 * S, 0.0, 0.11 * S, EmpireKit.GOLD, false)
	ShipKit.roundel(d, h, 0.14 * S, 0.27, (0.06 if d.big else 0.055) * S)
	_lamps(d, h, -0.5, 0.4)
	DRESS.armour(d, h, {"emblem": [[0.1, 0.11], [-0.15, 0.11], [-0.1, 0.1], [-0.2, 0.1]][int(d.big) * 2 + d.v], "chin": d.big, "back": d.big or d.v == 0})
	if d.big:
		DRESS.frieze(d, h, -0.5, 0.5, 0.205, 0.23)
	_fit(d, h, door, {"hatch": d.big})


# --- Mycenae ----------------------------------------------------------------------------------------
# Blocks of stone banded in gold, boar's tusks at the bow, a gold dome with the rosette: the keep - a squared block,
# stepped stone wings, two engines (the fighters); the tholos - a beehive's round dome of a hull, four engines in a block
# (their second kind); the citadel - a broad squared hull, its hall on its back, six engines in two stacks (the traders);
# the beehive freighter - a round hull ringed in gold, stone pods under it, one engine high (their second kind).

static func _mycenae(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var kind: String = ["box", "bulb"][d.v]
	var secs := _body_of(d, kind, (1.15 if not d.big else 1.12) if d.v == 0 else (0.95 if not d.big else 0.66), 1.06 if d.v == 0 else 0.96)
	var door := _door(d, secs)
	var ring := 16 if kind == "box" and d.big else ShipKit.RING
	var can := _pano([-0.9, -0.78, 2] if d.big else ([-0.72, -0.44, 3] if kind != "bulb" else [-0.86, -0.6, 3]), ring)
	var bands: Array = []
	for z in ([-0.56, -0.12, 0.4] if not d.big else [-0.64, -0.3, 0.06, 0.42]):
		bands.append([z - 0.02, z + 0.02, EmpireKit.GOLD, 0.5])
	var h := _hull(d, kind, secs, _paint(ring, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON, bands, can),
		{"door": door, "ring": ring, "cuts": [can[0], can[1]] + bands.map(func(b): return b[0]) + bands.map(func(b): return b[1])})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	for bi in bands.size():   # (the gold bands stand proud of the stone - each a part of its own)
		var b: Array = bands[bi]
		_part(d, "plating#band%d" % bi, h.pt(float(b[0]) * S, 0.0), Vector3.UP, Vector3.FORWARD)
		ShipKit.band(d, h, float(b[0]) * S, float(b[1]) * S, EmpireKit.GOLD, clampf(S * 0.006, 0.06, 0.25))
		d.use("hull")
	_plating(d, h, "0", -0.5 * S, 0.38 * S, 0.2, 0.31, clampi(int(S / 3.0), 4, 14), 2, func(i: int, r: int) -> int: return EmpireKit.MAIN if (i + r) % 3 != 0 else -1, clampf(S * 0.007, 0.08, 0.3))
	var w := h.hw(0.1 * S)
	var top := h.top(0.1 * S)
	# The boar's tusks at the bow (each a horn of its own).
	for sx in [-1.0, 1.0]:
		var wz := h.hw(-0.3 * S)
		var pts: Array = []
		for i in 9:
			var a := lerpf(0.3, 2.0, i / 8.0)
			pts.append(Vector3(sx * (wz + (0.02 + 0.2 * sin(a)) * S), 0.01 * S, (-0.3 - 0.45 * (1.0 - cos(a))) * S))
		_horn(d, "horns#" + ("R" if sx > 0.0 else "L"), pts, range(9).map(func(i: int) -> float: return lerpf(0.04, 0.006, i / 8.0) * S),
			range(8).map(func(_i: int) -> int: return EmpireKit.LEATHER), 10, false, [-Vector3(0, 0, 0.01 * S), Vector3(0, 0, 0.03 * S), 0.047 * S, EmpireKit.GOLD])
	if d.v == 0:
		# Stepped terraces of stone for wings, rounded and swelling, each capped in gold or red (each flank's its wing).
		for sx in [-1.0, 1.0]:
			_part(d, "wings#" + ("R" if sx > 0.0 else "L"), Vector3(sx * w, 0.0, 0.3 * S), Vector3.RIGHT * sx, Vector3.UP)
			for k in 3:
				var x: float = sx * (w + (0.05 + k * 0.105) * S)
				var zl := (0.4 - k * 0.07) * S
				var zz := (0.3 + k * 0.05) * S
				var up := k * 0.006 * S
				ShipKit.pillow(d.core, Vector3(0.135 * S, (0.115 - k * 0.024) * S, zl), Vector3(x, up, zz), EmpireKit.MAIN, 3.0, 0.1, 0.24, 14)
				ShipKit.pillow(d.core, Vector3(0.142 * S, 0.018 * S, zl + 0.02 * S), Vector3(x, up + (0.045 - k * 0.01) * S, zz), EmpireKit.GOLD, 3.0, 0.1, 0.24, 14)
				ShipKit.pillow(d.core, Vector3(0.112 * S, 0.026 * S, zl * 0.9), Vector3(x, up + (0.05 - k * 0.01) * S, zz), EmpireKit.MAIN if k % 2 == 0 else EmpireKit.ACCENT, 3.4, 0.08, 0.24, 14)
				# (carved along its top, a course of iron at its foot, a bay in its fore end)
				d.core.panel(Vector3(x, up + (0.0635 - k * 0.01) * S, zz), Vector3(0, 0, zl * 0.24), Vector3(sx * 0.024 * S, 0, 0), EmpireKit.FRIEZE, Vector3.UP, float(4 - k) / 40.0)
				ShipKit.pillow(d.core, Vector3(0.14 * S, 0.02 * S, zl * 0.96), Vector3(x, up + (-0.03 + k * 0.007) * S, zz), EmpireKit.IRON, 3.0, 0.1, 0.24, 12)
				d.core.boxat(Vector3(0.06 * S, 0.01 * S, 0.02 * S), Vector3(x, up + 0.008 * S, zz - zl * 0.5 + 0.004 * S), EmpireKit.LAMP)
		d.use("hull")
	# The gold dome amidships, the rosette on its crown (a part of its own); the rosette on its flanks.
	var dr := (0.15 if d.big else 0.105) * S * (1.0 if d.v == 0 else 0.8)
	var dz := 0.12 * S
	_part(d, "fittings#dome", Vector3(0, top, dz), Vector3.UP, Vector3.FORWARD)
	m = d.core
	m.cyl(Vector3(0, top - 0.02 * S, dz), Vector3(0, top + 0.012 * S, dz), dr * 1.12, dr * 1.12, EmpireKit.MAIN, 24)
	ShipKit.dome(m, Vector3(0, top + 0.01 * S, dz), dr, EmpireKit.GOLD, Vector3.UP, 0.72, 20)
	m.disc(Vector3(0, top + 0.01 * S + dr * 0.722, dz), Vector3.UP, Vector3.FORWARD, dr * 0.36, EmpireKit.ROUNDEL, 24)
	d.use("hull")
	ShipKit.roundel(d, h, -0.3 * S, 0.27, (0.05 if not d.big else 0.07) * S)
	if d.big and d.v == 0:
		# A citadel's hall on its back, aft of the dome: a tholos - rounded, its roof stepped; six engines in two stacks.
		var hl := 0.26 * S
		var hz := 0.44 * S
		var ht := clampf(S * 0.09, 2.6, 8.0)
		var ty := h.top(hz)
		_part(d, "fittings#hall", Vector3(0, ty, hz), Vector3.UP, Vector3.FORWARD)
		m = d.core
		ShipKit.pillow(m, Vector3(0.28 * S, ht * 1.5, hl * 1.1), Vector3(0, ty + ht * 0.2, hz), EmpireKit.MAIN, 3.2, 0.06, 0.22, 20)
		ShipKit.pillow(m, Vector3(0.262 * S, ht * 0.1, hl * 1.04), Vector3(0, ty + ht * 0.78, hz), EmpireKit.GOLD, 3.2, 0.06, 0.22, 20)
		ShipKit.pillow(m, Vector3(0.21 * S, ht * 0.5, hl * 0.84), Vector3(0, ty + ht * 0.96, hz), EmpireKit.MAIN, 3.0, 0.06, 0.24, 20)
		ShipKit.pillow(m, Vector3(0.14 * S, ht * 0.3, hl * 0.6), Vector3(0, ty + ht * 1.18, hz), EmpireKit.ACCENT, 2.6, 0.06, 0.26, 16)
		for sx in [-1.0, 1.0]:
			m.panel(Vector3(sx * (0.1385 * S + 0.03), ty + ht * 0.5, hz), Vector3(0, 0, hl * 0.24), Vector3(0, -ht * 0.1, 0), EmpireKit.FRIEZE, Vector3(sx, 0, 0), 5.0 / 40.0)
		d.use("hull")
		_mains(d, h, ShipKit.cluster("stack", 3, Vector2(0.34, 0.05), 0.058) + ShipKit.cluster("stack", 3, Vector2(-0.34, 0.05), 0.058), 0.46, 1.0, 0.058,
			EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4}, [EmpireKit.MAIN, EmpireKit.GOLD])
	elif d.big:
		# The beehive freighter: stone pods under its flanks on gold-capped pylons; one great engine high astern.
		_outriggers(d, h, 0.34, -0.06, 0.0, 0.92, 0.06, EmpireKit.MAIN, EmpireKit.GOLD, [EmpireKit.MAIN, EmpireKit.GOLD], [0.3, 0.78], EmpireKit.LAMP_OWN)
		_mains(d, h, [Vector2(0.0, 0.22)], 0.5, 1.02, 0.085, EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4}, [EmpireKit.MAIN, EmpireKit.GOLD])
	elif d.v == 0:
		_mains(d, h, [Vector2(0.21, 0.0), Vector2(-0.21, 0.0)], 0.38, 1.0, 0.08, EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4})
	else:
		_mains(d, h, ShipKit.cluster("grid", 4, Vector2(0.0, 0.03), 0.055).map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x) * 0.13, 0.0)), 0.4, 1.0, 0.055,
			EmpireKit.MAIN, EmpireKit.GOLD, {"hoop": EmpireKit.ACCENT, "fins": 4}, [EmpireKit.MAIN, EmpireKit.GOLD])
	_lamps(d, h, -0.5, 0.5, 0.33)
	DRESS.armour(d, h, {"emblem": [0.12, dr * 1.12 / S], "back": not (d.big and d.v == 0)})
	DRESS.frieze(d, h, -0.28, 0.38, 0.205, 0.235)
	_fit(d, h, door, {"hatch": false, "radar": -0.5})


# --- Ionia ------------------------------------------------------------------------------------------
# Marble and lapis, an Ionic column across the hull, volutes at its ends, curling wings: the column-runner - a flat
# lens, its column holding a pod at each end (the fighters); the crescent dart - a wedge, curling crescents, three
# engines in a row (their second kind); the colonnade liner - a squared hull, a column across it bearing two pods, three
# engines (the traders); the lapis ark - a broad lens, four engines fanned (their second kind).

static func _ionia(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var kind: String = (["lens", "wedge"] if not d.big else ["box", "lens"])[d.v]
	var secs := _body_of(d, kind, [[0.92, 0.82], [0.96, 0.66]][int(d.big)][d.v], 1.0)
	var door := _door(d, secs)
	var ring := 16 if kind == "wedge" else ShipKit.RING
	var can := _pano([-0.9, -0.76, 4] if d.big else ([-0.74, -0.42, 3] if kind != "lens" else [-0.8, -0.5, 3]), ring)
	var h := _hull(d, kind, secs, _paint(ring, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.MAIN, EmpireKit.ACCENT, EmpireKit.IRON,
		[[-0.38, -0.34, EmpireKit.GOLD], [0.54, 0.58, EmpireKit.GOLD]], can), {"door": door, "cuts": [can[0], can[1], -0.38, -0.34, 0.54, 0.58], "rim": 0.6, "rim_zone": EmpireKit.ACCENT, "rim_edge": EmpireKit.GOLD})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	_plating(d, h, "0", -0.3 * S, 0.5 * S, 0.2, 0.31, clampi(int(S / 2.8), 5, 16), 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i % 4 != 3 else -1, clampf(S * 0.004, 0.045, 0.14))
	var column := d.v == 0   # (the column across the hull: its pods at its ends)
	var cz := 0.3 * S
	var half := (0.5 if not d.big else 0.54) * S
	var cr := 0.05 * S
	if column:
		var cy := h.top(cz) * 0.35
		_part(d, "fittings#column", Vector3(0, cy, cz), Vector3.RIGHT, Vector3.UP)
		m = d.core
		m.cyl(Vector3(-half, cy, cz), Vector3(half, cy, cz), cr, cr, EmpireKit.MAIN, 16)
		for k in 8:   # (its flutes: ribs along it)
			var a := TAU * k / 8.0
			m.cyl(Vector3(-half * 0.92, cy + sin(a) * cr, cz + cos(a) * cr), Vector3(half * 0.92, cy + sin(a) * cr, cz + cos(a) * cr), cr * 0.12, cr * 0.12, EmpireKit.STEEL, 4, false)
		for sx in [-1.0, 1.0]:
			d.use("fittings#column")
			m = d.core
			for k in 3:
				m.cyl(Vector3(sx * (half - (0.06 + k * 0.03) * S), cy, cz), Vector3(sx * (half - (0.07 + k * 0.03) * S), cy, cz), cr * 1.16, cr * 1.16, EmpireKit.GOLD, 16)
			_part(d, "fittings#volute" + ("R" if sx > 0.0 else "L"), Vector3(sx * half, cy, cz), Vector3.RIGHT * sx, Vector3.UP, "fittings#column")
			m = d.core
			for sy in [-1.0, 1.0]:
				for q: Array in [[0.078, EmpireKit.GOLD, 0.031], [0.058, EmpireKit.MAIN, 0.0325], [0.036, EmpireKit.GOLD, 0.034], [0.016, EmpireKit.ACCENT, 0.0355]]:
					m.disc(Vector3(sx * (half - 0.03 * S), cy + sy * (float(q[2]) + 0.03) * S, cz), Vector3(0, sy, 0), Vector3.FORWARD, float(q[0]) * S, q[1], 24)
			m.cyl(Vector3(sx * (half - 0.03 * S), cy - 0.06 * S, cz), Vector3(sx * (half - 0.03 * S), cy + 0.06 * S, cz), 0.085 * S, 0.085 * S, EmpireKit.MAIN, 28)
		d.use("hull")
		# (a pod through each volute: its column holds it)
		_outriggers(d, h, (half / S) - 0.03, cy / S, -0.3 if not d.big else -0.2, 0.86 if not d.big else 0.92, 0.042 if not d.big else 0.05, EmpireKit.MAIN, EmpireKit.ACCENT)
	# Curling wings: lapis crescents, forward from the column (the second kind, the traders: and back).
	var c := Vector3(0.06 * S, 0.004 * S, -0.1 * S)
	var ws: Array = [[ShipKit.arc(c, 0.4 * S, 1.55, -0.85, 0.22 * S, 0.03 * S, 16, 0.75), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.55, 0.42, 0.02]]]
	if d.v == 1:
		ws = [[ShipKit.arc(Vector3(0.08 * S, 0.004 * S, 0.0), 0.46 * S, 1.3, -1.0, 0.3 * S, 0.03 * S, 16, 0.75), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.55, 0.42, 0.02]],
			[ShipKit.arc(Vector3(0.12 * S, -0.004 * S, 0.45 * S), 0.36 * S, -1.4, 0.7, 0.17 * S, 0.026 * S, 12, 0.75), EmpireKit.ACCENT, EmpireKit.GOLD]]
	if not column:   # (the column's: its scythes sweep aft from under it, clear of its pods)
		_wings(d, ws)
	else:
		_wings(d, [[DRESS.shape(S, -0.02, [[0.12, -0.24, 0.12, 0.3], [0.3, -0.1, 0.3, 0.28], [0.41, 0.12, 0.4, 0.42], [0.44, 0.42, 0.435, 0.6], [0.4, 0.74, 0.4, 0.76]], 0.035, 0.01, 12, true, 0.05), EmpireKit.ACCENT, EmpireKit.GOLD, [EmpireKit.MAIN, 0.05, 0.55, 0.42, 0.02]]])
	DRESS.armour(d, h, {"emblem": [-0.04, 0.12 if d.big else 0.085], "chin": kind == "box"})
	DRESS.frieze(d, h, -0.34, 0.5, 0.205, 0.235)
	if d.big and d.v == 0:
		var cs := _box_of(S)
		for sx in [-1.0, 1.0]:
			_cargo(d, "fittings#cargo" + ("R" if sx > 0.0 else "L"), Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 0.5, -0.56 * S), sx, maxi(int(0.3 * S / (cs.z * 1.06)), 1), 1, cs, [EmpireKit.MAIN, EmpireKit.ACCENT])
		_mains(d, h, [Vector2(0.0, 0.22), Vector2(0.26, 0.0), Vector2(-0.26, 0.0)], 0.46, 1.0, 0.07, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.GOLD])
	elif d.big:
		_mains(d, h, ShipKit.cluster("fan", 4, Vector2(0.0, 0.13), 0.06).map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x) * 0.06, 0.0)), 0.6, 1.02, 0.06, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.GOLD])
	elif d.v == 0:
		_mains(d, h, [Vector2(0.0, 0.17)], 0.46, 1.0, 0.055, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.GOLD])
	else:
		_mains(d, h, [Vector2(0.0, 0.0), Vector2(0.16, 0.0), Vector2(-0.16, 0.0)].map(func(p: Vector2) -> Vector2: return p + Vector2(0, 0.0 if p.x != 0.0 else 0.15)), 0.6, 1.02, 0.05, EmpireKit.MAIN, EmpireKit.ACCENT, {}, [EmpireKit.MAIN, EmpireKit.GOLD])
	ShipKit.roundel(d, h, -0.04 * S, 0.0, (0.085 if not d.big else 0.12) * S, EmpireKit.GOLD, false)
	ShipKit.roundel(d, h, -0.04 * S, 0.27, 0.05 * S)
	_lamps(d, h, -0.5, 0.2)
	_fit(d, h, door, {"hatch": false, "radar": 0.56})


# --- The Cyclades -----------------------------------------------------------------------------------
# One smooth piece of white marble, blue and terracotta lines, the spiral: the amphora - a round-bellied pot, a handle
# on each shoulder carrying an engine (the fighters); the obsidian arrow - a flat white wedge, black blades, three
# engines (their second kind); the spiral disc - a wide flat lens, four engines on pylons (the traders); the longboat - a
# squared boat's hull, rib oars, a curled prow, pods on its back (their second kind).

static func _cyclades(d: ShipKit.Design) -> void:
	var S := d.S
	var kind: String = (["bulb", "wedge"] if not d.big else ["lens", "box"])[d.v]
	var secs := _body_of(d, kind, [[1.0, 0.9], [0.76, 0.86]][int(d.big)][d.v], [[1.0, 1.0], [1.0, 1.0]][int(d.big)][d.v])
	if kind == "box":   # (a boat's hull: rounded above, its keel flat)
		for sec: Array in secs:
			sec[5] = minf(float(sec[5]), 3.0)
	var door := _door(d, secs)
	var ring := 16 if kind == "wedge" else 32
	var can := _pano(([-0.74, -0.46, 3] if kind != "bulb" else [-0.86, -0.6, 3]) if not d.big else [-0.86, -0.7, 3], ring)
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if z > float(can[0]) and z < float(can[1]) and f < float(can[2]) / float(ring):
			return -2
		if f > 0.4 and z > -0.3 and z < 0.4:
			return EmpireKit.ACCENT   # (the belly)
		return EmpireKit.MAIN
	var h := _hull(d, kind, secs, paint, {"door": door, "ring": ring, "cuts": [can[0], can[1]], "rim": 1.1 if kind == "wedge" else 1.0,
		"rim_zone": EmpireKit.IRON if kind == "wedge" else EmpireKit.MAIN, "rim_edge": EmpireKit.ACCENT})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	# A blue line along each flank, a terracotta one over it (each flank's line a part of its own).
	ShipKit.strip(d, h, 0.255, -0.72 * S, 0.66 * S, clampf(S * 0.012, 0.12, 0.5), EmpireKit.ACCENT, 14, 1.0, 0.025, true, 0.0, 0.0, _sided(d, h, "plating#line0", -0.03 * S, 0.255))
	ShipKit.strip(d, h, 0.215, -0.7 * S, 0.64 * S, clampf(S * 0.007, 0.08, 0.3), EmpireKit.ACCENT2, 14, 1.0, 0.025, true, 0.0, 0.0, _sided(d, h, "plating#line1", -0.03 * S, 0.215))
	if not d.big and d.v == 0:
		# The amphora: a handle on each shoulder - a loop of marble - an engine slung under each.
		for sx in [-1.0, 1.0]:
			var pts: Array = []
			for i in 11:
				var a := lerpf(0.0, PI, i / 10.0)
				pts.append(Vector3(sx * (h.hw(-0.2 * S) * 0.75 + 0.2 * S * sin(a)), h.top(-0.2 * S) * 0.6 + 0.07 * S * sin(a), (-0.42 + 0.5 * (1.0 - cos(a)) * 0.5) * S))
			_horn(d, "horns#handle" + ("R" if sx > 0.0 else "L"), pts, range(11).map(func(_i: int) -> float: return 0.026 * S), range(10).map(func(_i: int) -> int: return EmpireKit.MAIN), 10)
		_mains(d, h, [Vector2(0.27, 0.06), Vector2(-0.27, 0.06), Vector2(0.0, 0.2)], 0.3, 1.0, 0.05, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.ACCENT2, "fins": 0}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		ShipKit.roundel(d, h, -0.1 * S, 0.27, 0.07 * S, EmpireKit.MAIN)
	elif not d.big:
		# The obsidian arrow: black blades swept to a delta's points aft; three engines across its transom.
		_wings(d, [[DRESS.shape(S, 0.03, [[0.06, -0.5, 0.06, 0.6], [0.24, -0.04, 0.24, 0.62], [0.42, 0.42, 0.41, 0.74], [0.54, 0.84, 0.535, 0.92]], 0.03, 0.01, 10, true, 0.05), EmpireKit.IRON, EmpireKit.MAIN, [EmpireKit.MAIN, 0.05, 0.6, 0.45, 0.03]]], 0.55, Vector3(0.12 * S, 0.03 * S, 0.2 * S))
		_mains(d, h, [Vector2(0.0, 0.135), Vector2(0.15, 0.0), Vector2(-0.15, 0.0)], 0.8, 1.03, 0.048, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.ACCENT2, "fins": 0})
	elif d.v == 0:
		# The spiral disc: the spiral across its whole back; four engines on pylons astern.
		_mains(d, h, ShipKit.cluster("row", 4, Vector2(0.0, 0.06), 0.06).map(func(p: Vector2) -> Vector2: return p * Vector2(1.6, 1.0)), 0.6, 1.0, 0.06, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.ACCENT2, "fins": 0}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		ShipKit.roundel(d, h, 0.0, 0.0, 0.22 * S, EmpireKit.MAIN, false)
	else:
		# The longboat: a curled prow, rib oars out of its flanks folding up for the ground, pods along its back.
		var pts: Array = []
		for i in 13:
			var a := lerpf(-0.4, 3.6, i / 12.0)
			pts.append(Vector3(0, (0.05 + 0.08 * (1.0 - cos(a)) * (1.0 - i * 0.024)) * S, (-0.93 + 0.08 * sin(a) * (1.0 - i * 0.034)) * S))
		_horn(d, "horns#prow", pts, range(13).map(func(i: int) -> float: return lerpf(0.026, 0.008, i / 12.0) * S),
			range(12).map(func(_i: int) -> int: return EmpireKit.MAIN), 10, false, [], [0.012 * S, EmpireKit.ACCENT2, 8])
		var ws: Array = []
		for r in 6:
			var z := (-0.42 + r * 0.18) * S
			var len := (0.3 + 0.1 * sin(PI * (r + 0.5) / 6)) * 1.15
			ws.append([ShipKit.arc(Vector3(h.hw(z) * 0.86, 0.1 * S, z + 0.34 * S), 0.34 * S, -1.5, -1.5 + len * 2.4, 0.075 * S, 0.016 * S, 9, 0.8), EmpireKit.MAIN, EmpireKit.ACCENT if r % 2 == 0 else EmpireKit.ACCENT2])
		_wings(d, ws, 0.75, Vector3(h.hw(0.0) * 0.9, 0.1 * S, 0.0))   # (high on its flanks: over the cargo hatch's frame)
		_outriggers(d, h, 0.11, 0.24, -0.2, 0.92, 0.045, EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.MAIN, EmpireKit.ACCENT], [0.3, 0.78])
		_mains(d, h, [Vector2(0.17, 0.0), Vector2(-0.17, 0.0)], 0.6, 1.0, 0.055, EmpireKit.MAIN, EmpireKit.ACCENT2, {"hoop": EmpireKit.ACCENT, "fins": 0}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		ShipKit.roundel(d, h, 0.12 * S, 0.0, 0.1 * S, EmpireKit.MAIN, false)
	# (smooth marble: only its engines' shoulders armoured; the running wave round its flanks)
	DRESS.armour(d, h, {"back": false, "chin": false, "shoulders": kind == "wedge"})
	DRESS.frieze(d, h, -0.3, 0.5, 0.15, 0.2)
	_fit(d, h, door, {"hatch": false, "radar": -0.2, "windows_to": 0.5})


# --- The Sea Peoples --------------------------------------------------------------------------------
# Dark iron and red, bone: the shark - an angular faceted wedge, teeth in its jaw, four engines in a block (their raiders);
# the ribcage - a squared hull under bone ribs, five engines (their second kind); the galleon - a squared hull, its sail,
# six engines (their haulers); the iron wheel - a round hull in a spiked hoop, two pods on it (their second kind).

static func _pirates(d: ShipKit.Design) -> void:
	var S := d.S
	var m := d.core
	var kind: String = (["facet", "box"] if not d.big else ["facet", "bulb"])[d.v]
	var secs := _body_of(d, kind, [[1.0, 1.0], [1.0, 0.7]][int(d.big)][d.v], [[1.0, 1.0], [0.96, 0.94]][int(d.big)][d.v])
	var door := _door(d, secs)
	var ring := 14 if kind != "bulb" and (d.big or kind != "box") else ShipKit.RING
	var fwd := clampf((S - 13.2) / 3.3, 0.0, 1.0) * 0.14   # (the shark's glass further forward as it grows: its bridge's room reaching on)
	var can := _pano([-0.9, -0.78, 2] if d.big else ([-0.72 - fwd, -0.48 - fwd, 3] if kind != "box" else [-0.72, -0.44, 3]), ring)
	var paint := func(z: float, t: float, _y: float) -> int:
		var f := _tf(t)
		if z > float(can[0]) and z < float(can[1]) and f < float(can[2]) / float(ring):
			return -2
		var seg := int(floor((z + 1.0) * 4.0))
		if f > 0.43:
			return EmpireKit.IRON
		if f < 0.2:
			return EmpireKit.ACCENT if seg in [2, 5] else EmpireKit.MAIN
		return EmpireKit.MAIN if (seg + int(f * 14.0)) % 3 else EmpireKit.IRON
	var h := _hull(d, kind, secs, paint, {"door": door, "ring": ring, "cuts": [can[0], can[1]]})
	_canopy(d, h, can[0], can[1], can[2], 1)
	# Patched armour: plates bolted on anyhow, some missing.
	var rng := RandomNumberGenerator.new()
	rng.seed = 11 + d.v
	_plating(d, h, "0", -0.6 * S, 0.56 * S, 0.14, 0.42, clampi(int(S / 2.2), 6, 20), 3, func(_i: int, _r: int) -> int:
		var q := rng.randf()
		return -1 if q < 0.42 else (EmpireKit.IRON if q < 0.7 else (EmpireKit.MAIN if q < 0.9 else EmpireKit.ACCENT)), clampf(S * 0.006, 0.07, 0.22), true, 0.1)
	var top := h.top(0.1 * S)
	# Scythes forward, bone at their edges (not on the wheel: its hoop).
	if not (d.big and d.v == 1):
		var ws: Array = [[ShipKit.arc(Vector3(0.0, 0.0, -0.1 * S), 0.5 * S, 1.5, -1.05, (0.26 if d.big else 0.34) * S, 0.034 * S, 16, 0.7), EmpireKit.ACCENT, EmpireKit.ACCENT2, [EmpireKit.IRON, 0.04, 0.6, 0.4, 0.02]]]
		if d.v == 1 or d.big:
			ws.append([ShipKit.arc(Vector3(0.05 * S, -0.004 * S, 0.5 * S), 0.38 * S, -1.5, 0.9, 0.19 * S, 0.028 * S, 12, 0.7), EmpireKit.ACCENT, EmpireKit.ACCENT2])
		_wings(d, ws, 0.5 if not d.big else 0.0, Vector3(0.14 * S, 0, 0.36 * S))
	# Bone: a ram at the bow, spikes down the spine and off the flanks - each a horn of its own.
	_horn(d, "horns#ram", [Vector3(0, -0.01 * S, -0.86 * S), Vector3(0, -0.03 * S, -1.16 * S)], [0.034 * S, 0.002 * S], [EmpireKit.ACCENT2], 8, true)
	if not d.big and d.v == 0:   # (the shark's teeth: a row along each side of its jaw)
		for sx in [-1.0, 1.0]:
			for i in 6:
				var z := (-0.86 + i * 0.07) * S
				var s := h.sec(z)
				var x: float = sx * float(s["hw"]) * 0.92
				var yj := float(s["mid"]) - 0.01 * S
				_horn(d, "horns#tooth%s%d" % ["R" if sx > 0.0 else "L", i], _thorn(Vector3(x, yj, z), Vector3(x + sx * 0.01 * S, yj - 0.042 * S, z + 0.016 * S), Vector3(sx * 0.005, 0, -0.005) * S), _thorn_r(0.01 * S), [0, 0, 0, 0].map(func(_i: int) -> int: return EmpireKit.ACCENT2), 5, true)
	for i in 5:
		var z := (-0.5 + i * 0.24) * S
		var s := h.sec(z)
		_horn(d, "horns#spine%d" % i, _thorn(Vector3(0, float(s["top"]) - 0.01 * S, z), Vector3(0, float(s["top"]) + (0.09 + 0.02 * (i % 2)) * S, z + 0.08 * S), Vector3(0, 0.008, -0.018) * S), _thorn_r(0.022 * S), [0, 0, 0, 0].map(func(_i: int) -> int: return EmpireKit.ACCENT2), 6, true)
		for sx in [-1.0, 1.0]:
			if sx > 0.0 and d.lay.has("hatch") and z + 0.11 * S > float(d.lay["hatch"]["z0"]) - 1.0 and z - 0.02 * S < float(d.lay["hatch"]["z1"]) + 1.0:
				continue   # (none in the cargo hatch's way)
			_horn(d, "horns#spike%s%d" % ["R" if sx > 0.0 else "L", i], _thorn(Vector3(sx * (float(s["hw"]) - 0.01 * S), -0.02 * S, z), Vector3(sx * (float(s["hw"]) + 0.1 * S), -0.05 * S, z + 0.09 * S), Vector3(sx * 0.012, 0.0, -0.016) * S), _thorn_r(0.018 * S), [0, 0, 0, 0].map(func(_i: int) -> int: return EmpireKit.ACCENT2), 6, true)
	if not d.big and d.v == 1:   # (the ribcage: bone ribs arched over its back, flank to flank)
		for i in 6:
			var z := (-0.4 + i * 0.16) * S
			var s := h.sec(z)
			var pts: Array = []
			for k in 9:
				var a := lerpf(-1.25, 1.25, k / 8.0)
				pts.append(Vector3(sin(a) * (float(s["hw"]) + 0.03 * S), float(s["mid"]) + cos(a) * (float(s["top"]) - float(s["mid"]) + 0.03 * S), z + 0.03 * S * absf(sin(a))))
			_horn(d, "horns#rib%d" % i, pts, range(9).map(func(_k: int) -> float: return 0.012 * S), range(8).map(func(_k: int) -> int: return EmpireKit.ACCENT2), 6)
	# A tattered red sail on a mast aft, the skull on it (the mast a part, the sail one on it); the skull on the hull.
	if d.big and d.v == 0 or not d.big and d.v == 0:
		var mast_z := 0.42 * S
		_part(d, "fittings#mast", Vector3(0, top, mast_z), Vector3.UP, Vector3.FORWARD)
		m = d.core
		m.cyl(Vector3(0, top - 0.01 * S, mast_z), Vector3(0, top + 0.42 * S, mast_z + 0.05 * S), 0.012 * S, 0.008 * S, EmpireKit.IRON, 8)
		# (the sail filled by the wind of its own thrust: bellied out to starboard, its foot torn; its yard bent with it)
		var foot := [[0.0, 0.14], [0.07, 0.07], [0.13, 0.15], [0.19, 0.05], [0.24, 0.17], [0.3, 0.08], [0.34, 0.2], [0.4, 0.17]]
		var belly := func(z: float) -> float: return 0.036 * S * sin(PI * z / 0.44)
		_tube(m, foot.map(func(q: Array) -> Vector3: return Vector3(belly.call(q[0]), top + (0.402 - 0.05 * float(q[0])) * S, mast_z + (0.03 + float(q[0])) * S)), range(8).map(func(i: int) -> float: return lerpf(0.007, 0.004, i / 7.0) * S), range(7).map(func(_i: int) -> int: return EmpireKit.IRON), 6)
		_part(d, "fittings#sail", Vector3(0, top + 0.4 * S, mast_z + 0.04 * S), Vector3.BACK, Vector3.UP, "fittings#mast")
		m = d.core
		ShipKit.blade(m, foot.map(func(q: Array) -> Array:
			var y1 := 0.4 - 0.05 * float(q[0])
			return [Vector3(belly.call(q[0]), top + (y1 + float(q[1])) * 0.5 * S, mast_z + (0.03 + float(q[0])) * S), Vector3(0, (y1 - float(q[1])) * 0.5 * S, 0), 0.008 * S]), EmpireKit.ACCENT, EmpireKit.ACCENT)
		for sx in [-1.0, 1.0]:
			m.disc(Vector3((0.0355 + (0.0055 if sx > 0.0 else -0.0125)) * S, top + 0.28 * S, mast_z + 0.25 * S), Vector3(sx, 0, 0), Vector3.UP, 0.085 * S, EmpireKit.ROUNDEL, 24)
		d.use("hull")
	ShipKit.roundel(d, h, -0.05 * S, 0.0, (0.085 if not d.big else 0.12) * S, EmpireKit.IRON, false)
	DRESS.armour(d, h, {"emblem": [-0.05, 0.12 if d.big else 0.085], "back": d.big or d.v == 0})
	ShipKit.roundel(d, h, -0.05 * S, 0.27, 0.05 * S, EmpireKit.IRON)
	if d.big and d.v == 0:
		var cs := _box_of(S)
		for sx in [-1.0, 1.0]:
			_cargo(d, "fittings#cargo" + ("R" if sx > 0.0 else "L"), Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 0.5, -0.5 * S), sx, maxi(int(0.4 * S / (cs.z * 1.06)), 1), 1, cs, [EmpireKit.IRON, EmpireKit.ACCENT, EmpireKit.MAIN])
		_mains(d, h, ShipKit.cluster("grid", 6, Vector2(0.0, 0.07), 0.055).map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x) * 0.2, 0.0) if p.x != 0.0 else p + Vector2(0, 0.17)), 0.46, 1.0, 0.055,
			EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2}, [EmpireKit.IRON, EmpireKit.ACCENT2])
	elif d.big:
		# The iron wheel: a spiked hoop round it, a pod riding each side of the hoop; two engines.
		_hoop(d, 0.0, 0.0, 0.5, 0.13, 0.035, EmpireKit.IRON, EmpireKit.ACCENT, 1.25)
		for i in 8:
			var a := lerpf(-1.1, 1.1, i / 7.0)
			for sx in [-1.0, 1.0]:
				var p := Vector3(sx * cos(a) * 0.5 * S, 0.0, sin(a) * 0.5 * S)
				_horn(d, "horns#wheel%s%d" % ["R" if sx > 0.0 else "L", i], _thorn(p, p + Vector3(sx * cos(a), 0.0, sin(a) + 0.35) * 0.09 * S, Vector3(sx * 0.006, 0, -0.012) * S), _thorn_r(0.018 * S), [0, 0, 0, 0].map(func(_i: int) -> int: return EmpireKit.ACCENT2), 6, true)
		_outriggers(d, h, 0.5, 0.0, -0.32, 0.4, 0.045, EmpireKit.IRON, EmpireKit.ACCENT, [], [], EmpireKit.LAMP_RED)
		_mains(d, h, [Vector2(0.15, 0.04), Vector2(-0.15, 0.04)], 0.5, 1.0, 0.065, EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2}, [EmpireKit.IRON, EmpireKit.ACCENT2])
	elif d.v == 0:
		_mains(d, h, ShipKit.cluster("grid", 4, Vector2(0.0, 0.04), 0.055).map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x) * 0.15, 0.0)), 0.4, 1.0, 0.055,
			EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2}, [EmpireKit.IRON, EmpireKit.ACCENT2])
		for sx in [-1.0, 1.0]:   # (a gun under each scythe's root)
			_gun(d, "fittings#gun" + ("R" if sx > 0.0 else "L"), Vector3(sx * (h.hw_at(-0.1 * S, -0.03 * S) + 0.4), -0.03 * S, -0.1 * S), clampf(S * 0.3, 2.5, 6.0), clampf(S * 0.011, 0.1, 0.3))
	else:
		_mains(d, h, [Vector2(0.21, 0.0), Vector2(-0.21, 0.0), Vector2(0.21, 0.13), Vector2(-0.21, 0.13), Vector2(0.0, 0.22)], 0.4, 1.0, 0.052,
			EmpireKit.IRON, EmpireKit.ACCENT, {"pipes": true, "hoop": EmpireKit.ACCENT2}, [EmpireKit.IRON, EmpireKit.ACCENT2])
	_lamps(d, h, -0.5, 0.4, 0.31)
	_fit(d, h, door, {"hatch": false, "radar": -0.3})


# --- The independents -------------------------------------------------------------------------------
# Plain grey, orange marks: the tug - a squared block, four engines in a block (the fighters' kind); the courier - a
# flat lens, a pod on a pylon over each shoulder, one engine (its second); the container spine - a squared hull racked
# with containers, six engines in two stacks (the traders); the tanker - a round tank of a hull, pods below its flanks,
# two engines (its second).

static func _plain(d: ShipKit.Design) -> void:
	var S := d.S
	var kind: String = ["box", "lens"][d.v] if not d.big else ["box", "bulb"][d.v]
	var secs := _body_of(d, kind, [[1.12, 0.88], [0.96, 0.64]][int(d.big)][d.v], [[1.0, 1.02], [1.0, 0.94]][int(d.big)][d.v])
	var door := _door(d, secs)
	var ring := ShipKit.RING
	var can := _pano([-0.9, -0.76, 4] if d.big else [-0.72, -0.44, 3], ring)
	var h := _hull(d, kind, secs, _paint(ring, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.MAIN, EmpireKit.IRON, EmpireKit.IRON,
		[[-0.34, -0.26, EmpireKit.ACCENT, 0.5], [0.5, 0.54, EmpireKit.ACCENT]], can), {"door": door, "cuts": [can[0], can[1], -0.34, -0.26, 0.5, 0.54]})
	_canopy(d, h, can[0], can[1], can[2], 2 if d.big else 1)
	_plating(d, h, "0", -0.2 * S, 0.46 * S, 0.2, 0.31, clampi(int(S / 2.8), 5, 16), 1, func(i: int, _r: int) -> int: return EmpireKit.MAIN if i % 3 != 2 else -1, clampf(S * 0.004, 0.045, 0.14))
	if d.big and d.v == 0:
		var cs := _box_of(S)
		var n := maxi(int(0.86 * S / (cs.z * 1.06)), 2)
		for sx in [-1.0, 1.0]:
			_cargo(d, "fittings#cargo" + ("R" if sx > 0.0 else "L"), Vector3(sx * (h.hw(-0.3 * S) + 0.1), -cs.y * 1.0, -0.46 * S), sx, n, 2, cs, [EmpireKit.MAIN, EmpireKit.IRON, EmpireKit.ACCENT, EmpireKit.ACCENT2])
		_wings(d, [[ShipKit.bowed(ShipKit.wing(Vector3(0.2 * S, 0, 0.5 * S), Vector3(0.2 * S, 0, 0.78 * S), Vector3(0.46 * S, 0, 0.66 * S), Vector3(0.46 * S, 0, 0.82 * S), 0.04 * S, 0.02 * S, 4), 0.3, 0.1), EmpireKit.MAIN, EmpireKit.ACCENT]])
		_mains(d, h, ShipKit.cluster("stack", 3, Vector2(0.32, 0.06), 0.052) + ShipKit.cluster("stack", 3, Vector2(-0.32, 0.06), 0.052), 0.46, 1.0, 0.052,
			EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL}, [EmpireKit.MAIN, EmpireKit.ACCENT])
	elif d.big:
		# The tanker: a round tank, gold-free hoops round it, pods below its flanks.
		for k in 4:
			var z := (-0.5 + k * 0.3) * S
			_part(d, "plating#hoop%d" % k, h.pt(z, 0.0), Vector3.UP, Vector3.FORWARD)
			ShipKit.band(d, h, z - 0.01 * S, z + 0.01 * S, EmpireKit.ACCENT, clampf(S * 0.006, 0.08, 0.4))
			d.use("hull")
		_outriggers(d, h, 0.36, -0.08, 0.0, 0.92, 0.05, EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.MAIN, EmpireKit.ACCENT], [0.3, 0.78])
		_mains(d, h, [Vector2(0.16, 0.1), Vector2(-0.16, 0.1)], 0.5, 1.0, 0.065, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL}, [EmpireKit.MAIN, EmpireKit.ACCENT])
	elif d.v == 0:
		# The tug: squared and stubby, push-plates at its bow, four engines in a block.
		_part(d, "fittings#bumper", Vector3(0, 0, -0.86 * S), Vector3.FORWARD, Vector3.UP)
		ShipKit.pillow(d.core, Vector3(0.05 * S, 0.12 * S, 0.2 * S), Vector3(0, -0.02 * S, -0.84 * S), EmpireKit.IRON, 3.0, 0.1, 0.2, 12, Basis(Vector3.UP, PI * 0.5))
		ShipKit.pillow(d.core, Vector3(0.056 * S, 0.02 * S, 0.21 * S), Vector3(0, 0.0 * S, -0.84 * S), EmpireKit.HAZARD, 3.0, 0.1, 0.2, 12, Basis(Vector3.UP, PI * 0.5))
		d.use("hull")
		_mains(d, h, ShipKit.cluster("grid", 4, Vector2(0.0, 0.04), 0.058).map(func(p: Vector2) -> Vector2: return p + Vector2(signf(p.x) * 0.15, 0.0)), 0.4, 1.0, 0.058,
			EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL}, [EmpireKit.MAIN, EmpireKit.ACCENT])
		for sx in [-1.0, 1.0]:
			_fin(d, "fins#" + ("R" if sx > 0.0 else "L"), "hull", Vector3(sx * 0.1 * S, 0.14 * S, 0.4 * S), Vector3(sx * 0.1 * S, 0.14 * S, 0.74 * S), Vector3(sx * 0.13 * S, 0.3 * S, 0.66 * S), Vector3(sx * 0.13 * S, 0.3 * S, 0.8 * S), 0.022 * S, 0.01 * S, 3, EmpireKit.ACCENT, EmpireKit.MAIN)
	else:
		# The courier: a flat lens, a pod on a pylon over each shoulder, one engine on its back.
		_outriggers(d, h, 0.3, 0.13, -0.42, 0.9, 0.042, EmpireKit.MAIN, EmpireKit.ACCENT, [EmpireKit.MAIN, EmpireKit.ACCENT], [0.5, 0.82])
		_mains(d, h, [Vector2(0.0, 0.15)], 0.5, 1.0, 0.055, EmpireKit.MAIN, EmpireKit.ACCENT, {"hoop": EmpireKit.STEEL}, [EmpireKit.MAIN, EmpireKit.ACCENT])
	ShipKit.roundel(d, h, 0.1 * S, 0.0, 0.07 * S, EmpireKit.STEEL, false)
	ShipKit.roundel(d, h, 0.1 * S, 0.27, 0.045 * S, EmpireKit.STEEL)
	_lamps(d, h, -0.5, 0.5)
	DRESS.armour(d, h, {"emblem": [0.1, 0.07], "chin": kind != "lens"})
	_fit(d, h, door)
