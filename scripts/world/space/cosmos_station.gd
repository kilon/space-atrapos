class_name CosmosStation
extends Node3D
## A space station (the 3D game): big - ~2.5 km across - each empire's its own
## design, from its reference sheet (_minoan, _athens, _sparta, _mycenae,
## _ionia, _cyclades, _pirates; the independents': _plain - a tower, a ring,
## solar wings) in the empire's look (EmpireKit): a ring, a hub with the
## emblem, spokes, four platforms of landing pads out from the ring (numbered,
## lit; two big ones for the largest freighters), each pad a lift down a lit
## shaft closed by sliding shutters. Docking is flown by hand: ask for a pad
## (Cosmos.request_dock), fly to it, set down on it - its lift takes the ship
## into the hangar. Other ships use the pads too (CosmosNpcShip).
## Its solid parts are boxes and cylinders, kept as data (Part: ~500 a
## station - no nodes): the camera and the ships bump into the parts
## themselves (push_out, cam_hit), and a worker bakes them, with the drawn-only
## decoration (columns, friezes, banners, roundels, rails - recorded as it's
## laid out: Dress), into one mesh (_bake).

const PAD_SMALL := 90.0        # m across: ships up to ~70 m
## The station as spline cages (station_ec.gd - track S2): its meshers recorders of quads; every contract (parts, pads, solids) the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")
const PAD_LARGE := 230.0       # the big freighters
## How its pieces are drawn: smooth curved bodies (a piece's meta "soft": station_form.gd says the forms).
const FORM := preload("res://scripts/world/looks/station_form.gd")

## Its properties (AssetProps - Morpheas's Properties tab), each at a default that is the station as the game makes
## it (the game passes none: x 1, 0, "the empire's own"): the whole station's - what its ports need of it (the
## docks: HangarLook shares these, so the port inside fits the platform outside, and the other way round) - and its
## parts' (PARTS: each kind's own - every one of its pieces, each its own part "<kind>#<n>"; AssetParts adds each
## one's shape and warp).
const PROPS := [
	["Docks", [
		["dock_headroom", 1.0, 0.7, 1.6, "The ports' halls' height under the platforms (x their own): the lifts' shafts deeper with them."],
		["dock_rooms", 1.0, 0.6, 2.0, "How far the ports' rooms reach out past the platforms (x their own): deeper rooms, the windows further out."],
		["dock_inset", 1.0, 0.0, 3.0, "How far in from the platforms' inner edges the ports' inner walls stand (x their own)."],
		["pad_small", 1.0, 0.7, 1.6, "The small landing pads' size (x their own): their platforms and the ports under them with them."],
		["pad_large", 1.0, 0.7, 1.4, "The big freighters' pads' size (x their own): their platforms with them."],
		["pad_gap", 1.0, 0.0, 4.0, "The deck between the pads side by side on a platform (x its own)."],
	]],
	["Whole station", [
		["layout", 0, 0, 9, "Another of the empire's layouts (0 the station's own): its ring's size and its irregular pieces laid out afresh."],
		["lamp_colour", 0, ["the empire's own", "red", "green", "white", "blue"], "The colour of its pads' lamps and its beacon's glow."],
		["platform_count", 4, 2, 8, "The landing platforms round the ring (half of them the big freighters')."],
		["platform_turn", 0.0, -45.0, 45.0, "The platforms turned round the ring from where the empire puts them (degrees)."],
	]],
]

## The generic shapings a kind of part can have (keys "<kind>_<suffix>" in its PARTS rows): done to its pieces after
## they're laid out (_shape_parts) - each kind lists those that suit it.
## Its parts (AssetParts): [kind, label, the Parts browser's category, its own properties, its pieces' names] - each
## piece of a kind its own part ("spokes#0", "spokes#1"...; a kind with one piece: its plain id).
const PARTS := [
	["hub", "Hub", "Station hubs", [
		["Tower", [
			["hub_girth", 1.0, 0.4, 2.0, "The hub's width (x its own): its drums and discs wider or slimmer."],
			["hub_tall", 1.0, 0.4, 2.0, "The hub's height (x its own), drums taller with it."],
			["hub_spacing", 1.0, 0.6, 1.6, "Its drums moved apart (over 1) or together (x their own spacing), each as tall as it was."],
			["hub_taper", 1.0, 0.3, 2.0, "Its top narrower (under 1) or broader (over 1) than its foot: a spire or a mushroom."],
			["hub_swell", 1.0, 0.5, 2.0, "Its middle fuller (over 1) or pinched in (under 1)."],
			["hub_flare", 1.0, 0.4, 2.0, "Each drum's top wider (over 1) or narrower (under 1) than it was."],
			["hub_point", 1.0, 0.4, 2.0, "Each drum's foot wider (over 1) or narrower (under 1) than it was."],
			["hub_sides", 0, ["their own", "six", "eight", "twelve", "twenty-four", "forty-eight"], "The sides round its drums: round, or many-sided."],
		]],
		["Place", [
			["hub_lift", 0.0, -300.0, 300.0, "The hub raised or lowered against the ring (m)."],
			["hub_shift", 0.0, -300.0, 300.0, "The hub moved off the ring's middle (m)."],
			["hub_turn", 0.0, -170.0, 170.0, "The hub turned on its axis (degrees)."],
			["hub_tilt", 0.0, -30.0, 30.0, "The hub leaning from upright (degrees)."],
			["hub_jitter", 0.0, 0.0, 30.0, "Its drums set unevenly, each a little off true (m): an old, patched tower."],
			["hub_stagger", 0.0, -40.0, 40.0, "Every other drum turned on the axis (degrees): their seams out of line."],
		]],
		["Finish", [
			["hub_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour its drums are clad in."],
			["hub_lights", 1.0, 0.0, 4.0, "Its lit bands of windows (x their height; 0 none)."],
			["hub_band_out", 1.0, 0.9, 1.3, "How far its lit bands stand out from the drums (x their own)."],
		]],
	]],
	["spire", "Spire", "Station spires", [
		["Spire", [
			["spire_girth", 1.0, 0.4, 2.5, "The spire's width (x its own)."],
			["spire_tall", 1.0, 0.3, 2.0, "The spire's height (x its own)."],
			["spire_spacing", 1.0, 0.6, 1.6, "Its stages moved apart or together (x their own spacing)."],
			["spire_taper", 1.0, 0.2, 2.0, "Its top narrower (under 1) or broader (over 1) than its foot."],
			["spire_swell", 1.0, 0.5, 2.0, "Its middle fuller (over 1) or pinched in (under 1)."],
			["spire_flare", 1.0, 0.3, 2.0, "Each stage's top wider (over 1) or narrower (under 1)."],
			["spire_point", 1.0, 0.3, 2.0, "Each stage's foot wider (over 1) or narrower (under 1)."],
			["spire_sides", 0, ["their own", "six", "eight", "twelve", "twenty-four", "forty-eight"], "The sides round its stages."],
		]],
		["Place", [
			["spire_lift", 0.0, -200.0, 400.0, "The spire raised off the hub or sunk into it (m)."],
			["spire_shift", 0.0, -150.0, 150.0, "The spire moved off the axis (m)."],
			["spire_turn", 0.0, -170.0, 170.0, "The spire turned on its axis (degrees)."],
			["spire_tilt", 0.0, -30.0, 30.0, "The spire leaning from upright (degrees)."],
			["spire_jitter", 0.0, 0.0, 20.0, "Its stages set unevenly (m)."],
			["spire_stagger", 0.0, -40.0, 40.0, "Every other stage turned on the axis (degrees)."],
		]],
		["Finish", [
			["spire_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour the spire is clad in."],
			["spire_beacon", 1.0, 0.0, 4.0, "The beacon's size at its top (x its own; 0 none)."],
		]],
	]],
	["keel", "Keel", "Station keels", [
		["Keel", [
			["keel_girth", 1.0, 0.3, 2.5, "The keel's width (x its own)."],
			["keel_tall", 1.0, 0.3, 2.5, "How far the keel hangs (x its own)."],
			["keel_spacing", 1.0, 0.6, 1.6, "Its stages moved apart or together (x their own spacing)."],
			["keel_taper", 1.0, 0.2, 2.0, "Its foot narrower or broader than where it hangs from (x its own)."],
			["keel_swell", 1.0, 0.5, 2.0, "Its middle fuller (over 1) or pinched in (under 1)."],
			["keel_flare", 1.0, 0.3, 2.0, "Each stage's upper end wider or narrower (x its own)."],
			["keel_point", 1.0, 0.0, 2.0, "Each stage's lower end wider or narrower (x its own; 0 a point)."],
			["keel_sides", 0, ["their own", "six", "eight", "twelve", "twenty-four", "forty-eight"], "The sides round its stages."],
		]],
		["Place", [
			["keel_lift", 0.0, -300.0, 300.0, "The keel raised into the hub or dropped below it (m)."],
			["keel_shift", 0.0, -150.0, 150.0, "The keel moved off the axis (m)."],
			["keel_turn", 0.0, -170.0, 170.0, "The keel turned on its axis (degrees)."],
			["keel_tilt", 0.0, -30.0, 30.0, "The keel swung from straight down (degrees)."],
			["keel_jitter", 0.0, 0.0, 20.0, "Its stages set unevenly (m)."],
			["keel_stagger", 0.0, -40.0, 40.0, "Every other stage turned on the axis (degrees)."],
			["keel_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour the keel is clad in."],
		]],
	]],
	["masts", "Masts", "Station masts", [
		["Masts", [
			["masts_girth", 1.0, 0.3, 4.0, "Each mast's thickness (x its own)."],
			["masts_tall", 1.0, 0.3, 3.0, "Each mast's height (x its own)."],
			["masts_flare", 1.0, 0.0, 3.0, "Each mast's top thicker or thinner (x its own; 0 a point)."],
			["masts_point", 1.0, 0.2, 3.0, "Each mast's foot thicker or thinner (x its own)."],
			["masts_sides", 0, ["their own", "six", "eight", "twelve", "twenty-four", "forty-eight"], "The sides round each mast."],
			["masts_taper", 1.0, 0.3, 2.0, "The higher masts thinner (under 1) or thicker (over 1) than the lower."],
			["masts_swell", 1.0, 0.5, 2.0, "The masts in the middle of their heights thicker (over 1) or thinner."],
			["masts_spacing", 1.0, 0.5, 2.0, "Each mast set higher or lower on its foot (x its own)."],
		]],
		["Place", [
			["masts_lift", 0.0, -100.0, 200.0, "The masts raised or lowered (m)."],
			["masts_shift", 0.0, -60.0, 60.0, "The masts moved sideways (m)."],
			["masts_turn", 0.0, -170.0, 170.0, "Each mast turned on its axis (degrees)."],
			["masts_tilt", 0.0, -45.0, 45.0, "Each mast leaning from upright (degrees)."],
			["masts_jitter", 0.0, 0.0, 20.0, "The masts set unevenly, each a little off true (m)."],
			["masts_stagger", 0.0, -40.0, 40.0, "Every other mast turned on its axis (degrees)."],
			["masts_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour the masts are."],
		]],
	]],
	["spokes", "Spokes", "Station spokes", [
		["Spokes", [
			["spokes_count", 0, ["the empire's own", "three", "four", "six", "eight", "twelve"], "The spokes out from the hub to the ring."],
			["spokes_length", 1.0, 0.5, 1.2, "Each spoke's length (x its own), about its middle."],
			["spokes_width", 1.0, 0.3, 3.0, "Each spoke's width (x its own)."],
			["spokes_depth", 1.0, 0.3, 3.0, "Each spoke's depth, top to bottom (x its own)."],
			["spokes_girth", 1.0, 0.5, 1.5, "Each spoke's width and length together, about where it leaves the hub (x its own)."],
			["spokes_tall", 1.0, 0.3, 3.0, "Each spoke's height and how far apart its pieces stand (x its own)."],
			["spokes_spacing", 1.0, 0.0, 3.0, "Each spoke's pieces (its beam, its lamps, its strut) set apart up and down (x their own)."],
		]],
		["Place", [
			["spokes_lift", 0.0, -150.0, 150.0, "The spokes raised or lowered (m)."],
			["spokes_shift", 0.0, -100.0, 100.0, "The spokes moved sideways (m)."],
			["spokes_turn", 0.0, -30.0, 30.0, "Each spoke swung round where it leaves the hub (degrees)."],
			["spokes_tilt", 0.0, -30.0, 30.0, "Each spoke tipped up or down (degrees)."],
			["spokes_jitter", 0.0, 0.0, 20.0, "The spokes' pieces set unevenly (m)."],
			["spokes_stagger", 0.0, -20.0, 20.0, "Every other piece of them turned (degrees)."],
		]],
		["Finish", [
			["spokes_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour the spokes are clad in."],
			["spokes_lights", 1.0, 0.0, 4.0, "The lit strips along the spokes (x their height; 0 none)."],
		]],
	]],
	["ring", "Ring", "Station rings", [
		["Ring", [
			["ring_radius", 1.0, 0.6, 1.4, "How far out the ring stands (x its own): its platforms out with it."],
			["ring_width", 1.0, 0.4, 2.0, "The ring's width, inside to outside (x its own)."],
			["ring_height", 1.0, 0.5, 2.0, "The ring's height (x its own)."],
			["ring_segments", 1.0, 0.5, 2.0, "The segments round the ring (x their number): fewer, longer ones or more, shorter ones."],
			["ring_gaps", 1.0, 0.5, 1.2, "Each segment's length along the ring (x its own): under 1 leaves gaps between them."],
			["ring_depth", 1.0, 0.4, 2.0, "Each segment's depth across the ring (x its own), its middle where it was."],
			["ring_thick", 1.0, 0.4, 2.0, "Each segment's height (x its own), its middle where it was."],
		]],
		["Place", [
			["ring_lift", 0.0, -200.0, 200.0, "The ring raised or lowered against the hub (m)."],
			["ring_girth", 1.0, 0.7, 1.3, "The ring stretched out from the axis (x its own), its segments longer with it."],
			["ring_tall", 1.0, 0.5, 2.0, "The ring's height and its pieces' heights together (x their own)."],
			["ring_turn", 0.0, -170.0, 170.0, "The ring turned round the axis (degrees)."],
			["ring_tilt", 0.0, -20.0, 20.0, "The ring tipped from level (degrees)."],
			["ring_jitter", 0.0, 0.0, 20.0, "Its segments set unevenly, each a little off true (m): an old, patched ring."],
		]],
		["Finish", [
			["ring_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour its segments are clad in."],
			["ring_lights", 1.0, 0.0, 4.0, "Its rows of lit windows (x their height; 0 none)."],
			["ring_frieze", 1.0, 0.0, 3.0, "The frieze along it (x its height; 0 none)."],
		]],
	]],
	["towers", "Ornaments", "Station ornaments", [
		["Ornaments", [
			["towers_girth", 1.0, 0.3, 3.0, "Each ornament's width (x its own): towers, temples, bastions, drums, wings."],
			["towers_tall", 1.0, 0.3, 3.0, "Each ornament's height (x its own)."],
			["towers_spacing", 1.0, 0.5, 2.0, "Each ornament's pieces set apart up and down (x their own)."],
			["towers_length", 1.0, 0.3, 3.0, "Each ornament's boxes' length (x their own)."],
			["towers_depth", 1.0, 0.3, 3.0, "Each ornament's boxes' depth (x their own)."],
			["towers_thick", 1.0, 0.3, 3.0, "Each ornament's boxes' height, their middles where they were (x their own)."],
			["towers_flare", 1.0, 0.0, 3.0, "Their masts' and drums' tops wider or narrower (x their own; 0 a point)."],
			["towers_point", 1.0, 0.2, 3.0, "Their masts' and drums' feet wider or narrower (x their own)."],
			["towers_sides", 0, ["their own", "six", "eight", "twelve", "twenty-four", "forty-eight"], "The sides round their masts and drums."],
		]],
		["Place", [
			["towers_lift", 0.0, -100.0, 200.0, "The ornaments raised off the ring or sunk into it (m)."],
			["towers_shift", 0.0, -100.0, 100.0, "The ornaments moved sideways (m)."],
			["towers_turn", 0.0, -170.0, 170.0, "Each ornament turned where it stands (degrees)."],
			["towers_tilt", 0.0, -45.0, 45.0, "Each ornament leaning (degrees)."],
			["towers_jitter", 0.0, 0.0, 20.0, "Their pieces set unevenly (m)."],
			["towers_stagger", 0.0, -40.0, 40.0, "Every other piece of them turned (degrees)."],
			["towers_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour the ornaments are clad in."],
		]],
	]],
	["emblems", "Banners and emblems", "Station emblems", [
		["Hanging", [
			["emblems_length", 1.0, 0.2, 2.5, "Each banner's length, hung from its top (x its own)."],
			["emblems_width", 1.0, 0.3, 3.0, "Each banner's width (x its own)."],
			["emblems_size", 1.0, 0.3, 3.0, "Each banner and emblem's size about where it hangs (x its own)."],
			["emblems_design", 0, ["its own", "the emblem", "the frieze", "plain colour", "the accent"], "What's painted on each: the banner's design, the empire's emblem, its frieze, or plain."],
			["emblems_out", 0.0, -1.0, 10.0, "How far each stands out from what it hangs on (m)."],
			["emblems_pair", 0, ["single", "two side by side"], "Each banner alone, or two side by side."],
		]],
		["Fittings", [
			["emblems_rod", 0.0, 0.0, 3.0, "A rod along each banner's top (its thickness, m; 0 none)."],
			["emblems_backing", 0.0, 0.0, 4.0, "A board behind each (its thickness, m; 0 none)."],
			["emblems_tail", 0.0, 0.0, 1.0, "A swallow-tail point under each banner (x its width; 0 none)."],
		]],
		["Place", [
			["emblems_lift", 0.0, -60.0, 60.0, "The banners and emblems raised or lowered (m)."],
			["emblems_shift", 0.0, -40.0, 40.0, "Each moved sideways (m)."],
			["emblems_turn", 0.0, -90.0, 90.0, "Each turned where it hangs (degrees)."],
			["emblems_tilt", 0.0, -45.0, 45.0, "Each leaning out at its foot (degrees)."],
			["emblems_tall", 1.0, 0.3, 3.0, "Each stretched down from its top (x its own)."],
			["emblems_jitter", 0.0, 0.0, 10.0, "Each hung a little off true (m)."],
		]],
	]],
	["platforms", "Platforms", "Station platforms", [
		["Deck", [
			["platforms_reach", 0.0, -60.0, 200.0, "The platforms moved out from the ring (m)."],
			["platforms_deck", 1.0, 0.3, 3.0, "The decks' thickness (x their own)."],
			["platforms_roof", 1.0, 0.3, 3.0, "The ports' roofs' thickness under the decks (x their own)."],
		]],
		["Port", [
			["platforms_windows", 1.0, 0.3, 2.5, "The band of windows along each port's outer wall (x its height)."],
			["platforms_mullions", 1.0, 0.4, 3.0, "How far apart the windows' mullions stand (x their own)."],
			["platforms_lamps", 6, 0, 16, "The lamps down each port's outer wall."],
			["platforms_wall", 1.0, 0.5, 4.0, "The ports' walls' thickness (x their own)."],
		]],
		["Place", [
			["platforms_lift", 0.0, -80.0, 80.0, "The platforms raised or lowered (m)."],
			["platforms_shift", 0.0, -60.0, 60.0, "Each platform moved along the ring (m)."],
			["platforms_turn", 0.0, -30.0, 30.0, "Each platform swung round where it leaves the ring (degrees)."],
			["platforms_tilt", 0.0, -15.0, 15.0, "Each platform tipped up or down (degrees)."],
			["platforms_jitter", 0.0, 0.0, 6.0, "Their pieces set unevenly (m)."],
			["platforms_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour the decks and ports are clad in."],
			["platforms_taper", 1.0, 0.3, 2.0, "Each platform's deck broader (over 1) or narrower than the port's roof under it."],
			["platforms_spacing", 1.0, 0.3, 3.0, "Each deck and the port's roof under it moved apart (over 1) or together."],
			["platforms_stagger", 0.0, -40.0, 40.0, "Every other slab of the decks turned (degrees): a patched, uneven deck."],
		]],
	]],
	["port", "Ports", "Station ports", [
		["Size", [
			["port_girth", 1.0, 0.5, 2.0, "Each port's width and depth under its platform (x its own)."],
			["port_tall", 1.0, 0.5, 2.0, "Each port's height (x its own), from where it hangs."],
			["port_length", 1.0, 0.5, 2.0, "Each of its wall plates' length (x its own)."],
			["port_height", 1.0, 0.5, 2.0, "Each of its wall plates' height (x its own)."],
			["port_depth", 1.0, 0.5, 3.0, "Each of its wall plates' thickness (x its own)."],
			["port_spacing", 1.0, 0.5, 2.0, "Its floor, walls and window band moved apart (over 1) or together, up and down."],
			["port_taper", 1.0, 0.5, 2.0, "Its top broader (over 1) or narrower than its floor."],
			["port_swell", 1.0, 0.5, 2.0, "Its middle fuller (over 1) or pinched in."],
		]],
		["Place", [
			["port_lift", 0.0, -40.0, 40.0, "Each port raised or lowered under its platform (m)."],
			["port_shift", 0.0, -40.0, 40.0, "Each port moved sideways under its platform (m)."],
			["port_turn", 0.0, -30.0, 30.0, "Each port turned under its platform (degrees)."],
			["port_tilt", 0.0, -15.0, 15.0, "Each port tipped (degrees)."],
			["port_jitter", 0.0, 0.0, 4.0, "Its plates set unevenly (m): a patched-up module."],
			["port_stagger", 0.0, -20.0, 20.0, "Every other plate turned (degrees)."],
			["port_look", 0, ["the empire's own", "its main colour", "its accent", "iron", "gold"], "The colour its walls are clad in."],
		]],
	]],
	["rails", "Railings", "Station railings", [
		["Railing", [
			["rails_height", 1.0, 0.0, 3.0, "The rails' height over the decks (x their own; 0 none, the lit strip left)."],
			["rails_posts", 1.0, 0.3, 3.0, "How far apart their posts stand (x their own)."],
			["rails_thick", 1.0, 0.3, 4.0, "The top rail's thickness (x its own)."],
			["rails_post_width", 1.0, 0.3, 4.0, "The posts' thickness (x their own)."],
			["rails_strip", 1.0, 0.0, 3.0, "The lit strip along the deck's edge (x its thickness; 0 none)."],
			["rails_sides", 6, 3, 16, "The sides round the rail and the strip: 4 a square bar, many a round tube."],
		]],
		["Shape", [
			["rails_girth", 1.0, 0.5, 3.0, "Each railing's bars thicker or thinner (x their own)."],
			["rails_tall", 1.0, 0.5, 3.0, "Each railing taller or lower (x its own)."],
			["rails_spacing", 1.0, 0.5, 2.0, "Its rail, posts and strip moved apart up and down (x their own)."],
			["rails_taper", 1.0, 0.5, 2.0, "Its top drawn out (over 1) or in from where it stands."],
			["rails_swell", 1.0, 0.5, 2.0, "Its middle bowed out (over 1) or in."],
		]],
		["Place", [
			["rails_lift", 0.0, -4.0, 10.0, "Each railing raised or lowered (m)."],
			["rails_shift", 0.0, -6.0, 6.0, "Each railing moved in or out from the deck's edge (m)."],
			["rails_turn", 0.0, -20.0, 20.0, "Each railing swung on its middle (degrees)."],
			["rails_tilt", 0.0, -30.0, 30.0, "Each railing leaning out or in (degrees)."],
			["rails_jitter", 0.0, 0.0, 1.0, "Its bars set unevenly (m): a bent, knocked railing."],
		]],
	]],
	["lamps", "Lamps", "Station lamps", [
		["Lamp", [
			["lamps_lights", 1.0, 0.0, 3.0, "Each lamp's lit panel (x its height; 0 none)."],
			["lamps_width", 1.0, 0.3, 4.0, "Each lamp's width along the wall (x its own)."],
			["lamps_height", 1.0, 0.3, 2.0, "Each lamp's height (x its own)."],
			["lamps_depth", 1.0, 0.3, 4.0, "How far each lamp stands out (x its own)."],
			["lamps_out", 0.0, 0.0, 4.0, "The lamps stood off the wall (m)."],
			["lamps_spread", 1.0, 0.2, 1.1, "How much of the wall's length the row of lamps covers (x its own)."],
		]],
		["Shape", [
			["lamps_girth", 1.0, 0.3, 3.0, "Each lamp broader or slimmer (x its own)."],
			["lamps_tall", 1.0, 0.3, 2.0, "Each lamp taller or shorter (x its own), from its foot."],
			["lamps_spacing", 1.0, 0.5, 2.0, "Each lamp raised from its foot (over 1) or lowered (x its own)."],
		]],
		["Place", [
			["lamps_lift", 0.0, -10.0, 10.0, "Each lamp raised or lowered (m)."],
			["lamps_shift", 0.0, -6.0, 6.0, "Each lamp moved along the wall (m)."],
			["lamps_turn", 0.0, -45.0, 45.0, "Each lamp turned (degrees)."],
			["lamps_tilt", 0.0, -45.0, 45.0, "Each lamp tipped (degrees)."],
			["lamps_jitter", 0.0, 0.0, 2.0, "The lamps set unevenly (m)."],
			["lamps_stagger", 0.0, -45.0, 45.0, "Every other lamp turned (degrees)."],
		]],
	]],
	["pads", "Pads", "Station pads", [
		["Deck", [
			["pads_deck", 1.0, 0.3, 4.0, "Each pad's deck's thickness (x its own)."],
			["pads_lift", 0.0, -1.0, 6.0, "Each pad's deck raised (m) over the platform."],
			["pads_turn", 0.0, -45.0, 45.0, "Each pad's deck turned (degrees): its markings with it."],
			["pads_look", 0, ["dark", "steel", "light", "rust"], "The colour of the pads' decks."],
		]],
		["Markings", [
			["pads_marking", 0, ["axis and chevrons", "axis only", "cross"], "What's painted on each deck to land by."],
			["pads_axis", 1.0, 0.2, 1.4, "The axis line's length (x its own)."],
			["pads_axis_width", 1.0, 0.3, 4.0, "The axis line's width (x its own)."],
			["pads_chevrons", 1.0, 0.3, 3.0, "The chevrons' size at the axis's top (x their own)."],
			["pads_chevron_angle", 45.0, 15.0, 75.0, "How sharply the chevrons point (degrees)."],
		]],
		["Rim", [
			["pads_rim_height", 1.0, 0.3, 4.0, "The lit strips round each pad (x their height)."],
			["pads_rim_width", 1.0, 0.3, 4.0, "The lit strips' width (x their own)."],
			["pads_rim_gap", 1.0, 0.3, 5.0, "How far out from the deck's edge the strips run (x their own)."],
			["pads_rim_length", 0.96, 0.3, 1.2, "The strips' length along each side (x the pad's)."],
			["pads_shutters", 1.0, 0.5, 3.0, "The shutters' slats over each shaft (x their number)."],
			["pads_axis_offset", 0.05, -0.3, 0.3, "Where the axis line lies along the pad, from its middle (x the pad's size)."],
		]],
	]],
	["turrets", "Turrets", "Station turrets", [
		["Mount", [
			["turrets_drum", 1.0, 0.5, 2.0, "Each turret's drum's width (x its own)."],
			["turrets_drum_height", 1.0, 0.4, 3.0, "Each turret's drum's height (x its own)."],
			["turrets_head_lift", 5.0, 2.0, 12.0, "How high each head sits over its drum (m)."],
			["turrets_inset", 9.0, 4.0, 40.0, "How far in from the platform's corners each turret stands (m)."],
			["turrets_rest", 0.4, -1.5, 1.5, "Where each head points at rest: out over the edge (rad, from the platform's way out)."],
			["turrets_lamp", 1.0, 0.0, 3.0, "The lit ring round each drum (x its height; 0 none)."],
		]],
		["Head", [
			["turrets_head_width", 1.0, 0.5, 2.0, "Each head's width (x its own)."],
			["turrets_head_height", 1.0, 0.5, 2.0, "Each head's height (x its own)."],
			["turrets_head_depth", 1.0, 0.5, 2.5, "Each head's depth, front to back (x its own)."],
			["turrets_sight", 1.0, 0.0, 3.0, "The sight's screen on each head (x its size; 0 none)."],
			["turrets_paint", 0, ["the empire's own", "iron", "its accent", "gold"], "The colour each head is clad in."],
		]],
		["Guns", [
			["turrets_barrels", 0, ["two", "one", "three", "four"], "The barrels on each head."],
			["turrets_barrel_length", 1.0, 0.3, 2.5, "Each barrel's length (x its own)."],
			["turrets_barrel_width", 1.0, 0.4, 3.0, "Each barrel's thickness (x its own)."],
			["turrets_muzzle", 1.0, 0.0, 3.0, "The muzzles at the barrels' ends (x their size; 0 none)."],
		]],
	]],
]

var record := {}
var reach := 1300.0            # (the HUD, clearances)
var bay := Vector3.ZERO        # (kept for old callers: the first pad)
## The pads: [{id, at (local, its top's middle), size, owner (a node or null), label}]
var pads: Array = []
var _ring: Node3D              # (kept for the solids' maths: nothing turns)
var _mats := {}
## The parts ships bump into: [in the ring?, centre, bound, inverse transform, half size, cylinder?, basis]
var _solids: Array = []
var _bound := 0.0
var _parts: Array = []         # Part: every box and cylinder of it
## Its landing platforms - each over a port (a hangar module under it: CosmosHangar):
## [{centre, yaw, pd (deep, outward), pw (wide, along its pads), big, pads: [ids]}]
var platforms: Array = []
## The port module's numbers (platform space: x out, z along its pads, y up from the platform's middle).
const PORT_FLOOR := 12.4 - 60.0        # the port's floor: a pad's top, LIFT_DEPTH down (= Cosmos.LIFT_DEPTH)
const PORT_CEIL := -14.0               # its hall's ceiling (the platform's underside: -12)
const PORT_INSET := 6.0                # m in from the platform's inner edge (where it meets the ring) the port's inner wall stands - clear of the ring
const PORT_ROOMS := 40.0               # m out past the platform: the concourse, the rooms, their windows
var _finished := false
## Morpheas: its properties' values (AssetProps.values - none in the game: the station as it's made), whether it's
## built in parts (each part a mesh of its own, tagged "asset_part"; the game: one baked mesh) and where its parts
## meet (AssetParts' joints: [parent, child, at, dir, up], the station's space).
var _props := {}
var _split := false
var joints: Array = []
var _tag := "hub"              # the part what's laid out now belongs to
var _frames := {}              # part -> [at, dir, up]: where it meets its parent (the hub: its middle)
var _n_emb := 0
var _ring_id := "ring"         # (the ring the platforms stand out from)


## A part of the station: a box, a cylinder or the beacon's ball - where it
## is, its look. Data only; placed the way a Node3D is (position, rotation, basis).
class Part:
	var kind := 0                 # 0 box, 1 cylinder, 2 ball
	var size := Vector3.ZERO      # a box's size; a cylinder's (top radius, height, bottom radius); a ball's radius in x
	var seg := 0
	var look := ""
	var position := Vector3.ZERO
	var basis := Basis.IDENTITY
	var name := ""
	var tag := ""                 # the part it belongs to (Morpheas: built in parts)
	var phase := 0.0              # a cylinder turned on its own axis (rad)
	var rotation: Vector3:
		get:
			return basis.get_euler()
		set(v):
			basis = Basis.from_euler(v)

	func rotate_object_local(axis: Vector3, angle: float) -> void:
		basis = basis * Basis(axis, angle)


## The decoration, recorded as it's laid out (EmpireKit.Mesher's calls, by
## name): the worker that bakes the station plays it back into the mesh.
class Dress:
	var ops: Array = []            # [call, args, part]
	var tag := ""

	func panel(mid: Vector3, right: Vector3, down: Vector3, zone: int, facing: Vector3, g := 0.0) -> void:
		ops.append(["panel", [mid, right, down, zone, facing, g], tag])

	func disc(mid: Vector3, normal: Vector3, up: Vector3, r: float, zone: int, seg := 32) -> void:
		ops.append(["disc", [mid, normal, up, r, zone, seg], tag])

	func cyl(a: Vector3, b: Vector3, ra: float, rb: float, zone: int, seg := 12, caps := true) -> void:
		ops.append(["cyl", [a, b, ra, rb, zone, seg, caps], tag])

	func boxat(size: Vector3, at: Vector3, zone: int, yaw := 0.0) -> void:
		ops.append(["boxat", [size, at, zone, yaw], tag])

	func slab(pts: PackedVector2Array, xf: Transform3D, t: float, zone: int, edge: int) -> void:
		ops.append(["slab", [pts, xf, t, zone, edge], tag])


## `staged`: only its parts laid out now (a loading step) - `finish` does the
## rest (its solids, the bake's start, the pads' lights) in the next.
func setup(st: Dictionary, staged := false) -> void:
	record = st
	_props = st.get("props", {})
	_split = bool(st.get("split", false))
	add_to_group("cam_solid")   # (the camera stops short of its parts)
	set_meta("cam_reach", 2200.0)
	name = str(st.get("name", "Station")).replace(" ", "_")
	set_meta("edit_key", "station/%s/%s" % [str(st.get("empire", "")), str(st.get("id", name))])   # (the Live Editor's edits: this station - its id seeds its layout)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(str(st.get("id", name)))
	if int(_props.get("layout", 0)) != 0:
		rng.seed = hash([str(st.get("id", name)), int(_props["layout"])])
	var emp := str(st.get("empire", ""))
	_mats = {"pad": _mat(PAD_LOOKS[int(_props.get("pads_look", 0))], 0.4, 0.7)}
	_empire(rng, emp if EmpireKit.LOOKS.has(emp) else "")
	if not _props.is_empty() and not has_meta("palace"):
		_shape_parts()
	rotation.y = rng.randf() * TAU
	if not staged:
		finish()


var turrets: Array = []        # its guns (CosmosLaw fires them): Node3D [base, head (turns; its barrels along -z)]
var _glass: Array = []         # [middle, basis, size (along, high)]: the ports' windows


func finish() -> void:
	if _finished:
		return
	_finished = true
	var by_part := {}   # (Morpheas, in parts: each platform's windows its own; the game: one mesh - made on the bake's worker, _bake)
	for g in (_glass if _split else []):
		var key := str(g[3]) if _split else ""
		if not by_part.has(key):
			by_part[key] = []
		by_part[key].append(g)
	for key: String in by_part:
		var ec: EmpireKit.Mesher = SEC.mesher("glass", true)   # (a pane a quad: SEC)
		for g in by_part[key]:
			var c: Vector3 = g[0]
			var bb: Basis = g[1]
			var sz: Vector2 = g[2]
			var r: Vector3 = bb.z * sz.x * 0.5
			var u: Vector3 = (Vector3.UP if bb.y.is_equal_approx(Vector3.UP) else bb.y) * sz.y * 0.5
			SEC.part(ec, str(g[3]))
			ec.panel(c, r, u, EmpireKit.MAIN, bb.x)
		var gi := MeshInstance3D.new()
		gi.name = "Windows"
		gi.mesh = ec.commit()
		if SEC.is_rec(ec):   # (the ECurve model only for Morpheas - never kept in the game, the user 2026-12-17)
			gi.set_meta("ec_model", SEC.model("Windows", [[ec, {"glass": true}]]))
		var gm := EmpireKit.glass().duplicate() as StandardMaterial3D
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED   # (seen from inside the rooms too)
		gi.material_override = gm
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.set_meta("keep", true)
		if key != "":
			gi.set_meta("asset_part", key)
		add_child(gi)
	_shutters()
	_turrets()
	bay = pads[0]["at"] if not pads.is_empty() else Vector3.ZERO
	_collect_solids()
	SolidsEdit.installed(self)   # (its solids as edited in the Live Editor, if they were)
	_bake()
	set_process(true)   # (till the bake's in: _process - it may have stopped itself a frame ago, staged)
	_merge()   # (the pads' lights, a mesh a pad)
	_palace_kit()   # (the palace's colonnades, lamps, lights - if it's one)
	palace_stairs()


# --- Its parts (Morpheas) ---------------------------------------------------------------
# What's laid out is tagged with the part it belongs to (_at, _part: a kind's pieces each a part of its own -
# "spokes#0", "emblems#3"), each part's frame recorded where it meets its parent (joints). With properties
# (Morpheas), _shape_parts does each kind's shapings (PARTS: "<kind>_<suffix>") to its pieces after they're laid
# out - parents first, each part carried along by where it meets its parent (nothing comes apart).

## The pads' decks' colours (PARTS "pads_look").
const PAD_LOOKS := [Color(0.2, 0.21, 0.23), Color(0.5, 0.52, 0.55), Color(0.75, 0.74, 0.7), Color(0.42, 0.24, 0.14)]
## "<kind>_look": the empire's own (as laid out), or every solid piece of the part one of its colours.
const LOOK_OF := ["", "hull", "paint", "dark", "trim"]
## "<kind>_sides": the sides round its round pieces (0: their own).
const SIDES_OF := [0, 6, 8, 12, 24, 48]
## The kinds whose boxes' sizes are properties: [along (x), height (y), depth (z)].
const BOX_KEYS := {"spokes": ["spokes_length", "spokes_depth", "spokes_width"], "ring": ["ring_gaps", "ring_thick", "ring_depth"],
	"towers": ["towers_length", "towers_thick", "towers_depth"], "port": ["port_length", "port_height", "port_depth"],
	"lamps": ["lamps_width", "lamps_height", "lamps_depth"]}
## "emblems_design": what's painted on a banner or an emblem (-1: its own).
const DESIGN_OF := [-1, EmpireKit.ROUNDEL, EmpireKit.FRIEZE, EmpireKit.MAIN, EmpireKit.ACCENT]


## Property `key`'s value (x 1 when it isn't given: a multiplier).
func _k(key: String) -> float:
	return float(_props.get(key, 1.0))


## Property `key`'s value (`d` when it isn't given).
func _v(key: String, d: float) -> float:
	return float(_props.get(key, d))


## The ring's segments: `n` (the empire's), as "ring_segments" has it.
func _segs(n: int) -> int:
	var k := _k("ring_segments")
	return n if k == 1.0 else maxi(3, int(round(n * k)))


## The spokes: `own` (the empire's), or as many as "spokes_count" says.
func _spokes(own: int) -> int:
	var c := int(_props.get("spokes_count", 0))
	return own if c <= 0 else [3, 4, 6, 8, 12][c - 1]


## What's laid out next belongs to part `tag`.
func _at(tag: String) -> void:
	_tag = tag
	if _dress:
		_dress.tag = tag


## Part `id` begins (what's laid out next is its): on `parent` at `at`, `dir` the way out of it, `up` its up.
func _part(id: String, parent: String, at: Vector3, dir: Vector3, up: Vector3) -> void:
	joints.append([parent, id, at, dir.normalized(), up.normalized()])
	_frames[id] = [at, dir.normalized(), up.normalized()]
	_at(id)


## A part's kind ("spokes#2" -> "spokes").
static func _kind(tag: String) -> String:
	return tag.get_slice("#", 0)


## A part's frame: at its joint, z along `dir`, y its `up` (as AssetParts makes it).
static func _frame_of(f: Array) -> Basis:
	var z: Vector3 = f[1]
	var y: Vector3 = (f[2] as Vector3) - z * (f[2] as Vector3).dot(z)
	if y.length() < 0.01:
		y = Vector3.BACK if absf(z.y) > 0.9 else Vector3.UP
		y = y - z * y.dot(z)
	y = y.normalized()
	return Basis(y.cross(z).normalized(), y, z)


## (Morpheas) Each kind's shapings done to its parts' pieces, parents first.
func _shape_parts() -> void:
	# (each kind's height range: its taper and swell go from its foot to its top)
	var span := {}
	for p: Part in _parts:
		_grow(span, _kind(p.tag), p.position.y)
		if p.kind == 1:   # (a drum's ends: its taper and swell done at each)
			_grow(span, _kind(p.tag), (p.position + p.basis.y * p.size.y * 0.5).y)
			_grow(span, _kind(p.tag), (p.position - p.basis.y * p.size.y * 0.5).y)
	for op in _dress.ops:
		_grow(span, _kind(str(op[2])), _op_point(op).y)
	# Each part's motion: its own (about where it meets its parent), carried by its parent's (turned with it, kept on it).
	var motion := {}
	var radius := {}
	var order: Array = ["hub"]
	for j in joints:
		order.append(str(j[1]))
	for id: String in order:
		var kind := _kind(id)
		var f: Array = _frames.get(id, [Vector3.ZERO, Vector3.UP, Vector3.BACK])
		var at: Vector3 = f[0]
		var fb := _frame_of(f)
		var g := _v(kind + "_girth", 1.0) * _v(kind + "_size", 1.0)
		var t := _v(kind + "_tall", 1.0) * _v(kind + "_size", 1.0)
		var own := Transform3D.IDENTITY
		if g != 1.0 or t != 1.0:
			own = Transform3D(Basis.from_scale(Vector3(g, t, g)), Vector3.ZERO)
		var tilt := _v(kind + "_tilt", 0.0)
		if tilt != 0.0:
			own = Transform3D(Basis(fb.x, deg_to_rad(tilt)), Vector3.ZERO) * own
		var turn := _v(kind + "_turn", 0.0)
		if turn != 0.0:
			own = Transform3D(Basis(Vector3.UP, deg_to_rad(turn)), Vector3.ZERO) * own
		var m := Transform3D.IDENTITY
		if own != Transform3D.IDENTITY:
			m = Transform3D(Basis.IDENTITY, at) * own * Transform3D(Basis.IDENTITY, -at)
		var off := Vector3(0, _v(kind + "_lift", 0.0), 0) + fb.x * _v(kind + "_shift", 0.0)
		if off != Vector3.ZERO:
			m = Transform3D(Basis.IDENTITY, off) * m
		var j := _joint_to(id)
		if not j.is_empty() and motion.has(str(j[0])) and motion[str(j[0])] != Transform3D.IDENTITY:
			var pm: Transform3D = motion[str(j[0])]
			var carry := Transform3D(Basis.IDENTITY, pm * at) * Transform3D(pm.basis.orthonormalized(), Vector3.ZERO) * Transform3D(Basis.IDENTITY, -at)
			m = carry * m
			j[2] = pm * at
			j[3] = (pm.basis * (j[3] as Vector3)).normalized()
			j[4] = (pm.basis * (j[4] as Vector3)).normalized()
		motion[id] = m
		radius[id] = g
	# The pieces: each kind's own shapings first (about its frame), then its motion.
	var keep: Array = []
	var nth := {}
	for p: Part in _parts:
		var kind := _kind(p.tag)
		var f: Array = _frames.get(p.tag, [Vector3.ZERO, Vector3.UP, Vector3.BACK])
		var i: int = nth.get(kind, 0)
		nth[kind] = i + 1
		if not _shape_piece(p, kind, f[0], span.get(kind, [0.0, 0.0]), i):
			continue
		var m: Transform3D = motion.get(p.tag, Transform3D.IDENTITY)
		if m != Transform3D.IDENTITY:
			p.position = m * p.position
			p.basis = m.basis * p.basis
		if p.kind == 1 and float(radius.get(p.tag, 1.0)) != 1.0:
			p.size.x *= float(radius[p.tag])
			p.size.z *= float(radius[p.tag])
		if p.kind == 1 and _v(kind + "_turn", 0.0) != 0.0:   # (a drum turned with its part: its edges round with it)
			p.phase += deg_to_rad(_v(kind + "_turn", 0.0))
		keep.append(p)
	_parts = keep
	var ops: Array = []
	for op in _dress.ops:
		var tag := str(op[2])
		var kind := _kind(tag)
		var f: Array = _frames.get(tag, [Vector3.ZERO, Vector3.UP, Vector3.BACK])
		var i: int = nth.get(kind, 0)
		nth[kind] = i + 1
		for o in _shape_op(op, kind, f[0], span.get(kind, [0.0, 0.0]), i):
			var m: Transform3D = motion.get(tag, Transform3D.IDENTITY)
			if m != Transform3D.IDENTITY or float(radius.get(tag, 1.0)) != 1.0:
				_op_map(o, m, float(radius.get(tag, 1.0)))
			ops.append(o)
	_dress.ops = ops
	# What's placed as nodes: the ports' windows, the platforms (the turrets go on them), the pads.
	for gl in _glass:
		var m: Transform3D = motion.get(str(gl[3]), Transform3D.IDENTITY)
		gl[0] = m * (gl[0] as Vector3)
		gl[1] = m.basis.orthonormalized() * (gl[1] as Basis)
	for pi in platforms.size():
		var m: Transform3D = motion.get("platforms#%d" % pi, Transform3D.IDENTITY)
		if m != Transform3D.IDENTITY:
			platforms[pi]["centre"] = m * (platforms[pi]["centre"] as Vector3)
			platforms[pi]["yaw"] = _yaw_after(m, float(platforms[pi]["yaw"]))
	for pd in pads:
		var m: Transform3D = motion.get("pads#%d" % int(pd["id"]), Transform3D.IDENTITY)
		if m == Transform3D.IDENTITY:
			continue
		var r := Transform3D(m.basis.orthonormalized(), m.origin)
		for n: Node3D in [pd["deck"], pd["label"]] + (pd["glows"] as Array):
			n.transform = r * n.transform
		pd["at"] = r * (pd["at"] as Vector3)
		pd["yaw"] = _yaw_after(r, float(pd["yaw"]))
		for e in pd["slats"]:
			e["basis"] = r.basis * (e["basis"] as Basis)


## A heading (`yaw` about up) as transform `m` turns it.
static func _yaw_after(m: Transform3D, yaw: float) -> float:
	var v := m.basis * Vector3(cos(yaw), 0, -sin(yaw))
	return atan2(-v.z, v.x)


## Part `id`'s joint ([parent, id, at, dir, up]; [] - a part with none: the hub).
func _joint_to(id: String) -> Array:
	for j in joints:
		if str(j[1]) == id:
			return j
	return []


## A kind's height range (`span`'s [low, high]) widened to take in `y`.
static func _grow(span: Dictionary, kind: String, y: float) -> void:
	if not span.has(kind):
		span[kind] = [y, y]
	else:
		span[kind] = [minf(span[kind][0], y), maxf(span[kind][1], y)]


## A piece's own shapings (its kind's look, lights, sides, flare, boxes' sizes, spacing, taper, swell, stagger,
## jitter) - `at` its part's frame's point, `span` its kind's height range, `i` its index in its kind. False: gone.
func _shape_piece(p: Part, kind: String, at: Vector3, span: Array, i: int) -> bool:
	var lk := int(_props.get(kind + "_look", 0))
	if lk > 0 and p.look != "lights" and p.look != "glow":
		p.look = LOOK_OF[lk]
	if p.look == "lights":
		var l := _v(kind + "_lights", 1.0)
		if l == 0.0:
			return false
		p.size.y *= l
		if p.kind == 1:
			var bo := _v(kind + "_band_out", 1.0)
			p.size.x *= bo
			p.size.z *= bo
	if p.kind == 2:
		var b := _v(kind + "_beacon", 1.0)
		if b == 0.0:
			return false
		p.size *= b
	if p.kind == 1:
		var sd := int(_props.get(kind + "_sides", 0))
		if sd > 0:
			p.seg = SIDES_OF[sd]
		p.size.x *= _v(kind + "_flare", 1.0)
		p.size.z *= _v(kind + "_point", 1.0)
	if p.kind == 0 and BOX_KEYS.has(kind):
		var bk: Array = BOX_KEYS[kind]
		p.size = p.size * Vector3(_k(bk[0]), _k(bk[1]), _k(bk[2]))
	var d := _moved(kind, at, span, i, p.position)
	var s := _girth_at(kind, span, p.position.y)
	if p.kind == 1:   # (a drum: each end as wide as its height has it)
		var st0 := _girth_at(kind, span, (p.position + p.basis.y * p.size.y * 0.5).y)
		var sb0 := _girth_at(kind, span, (p.position - p.basis.y * p.size.y * 0.5).y)
		p.size.x *= st0
		p.size.z *= sb0
	elif s != 1.0:
		p.basis = Basis.from_scale(Vector3(s, 1.0, s)) * p.basis
	if s != 1.0:
		d += Vector3(p.position.x - at.x, 0, p.position.z - at.z) * (s - 1.0)
	p.position += d
	var st := _v(kind + "_stagger", 0.0)
	if st != 0.0 and i % 2 == 1:
		if p.kind == 1:
			p.phase += deg_to_rad(st)
		else:
			p.basis = p.basis * Basis(Vector3.UP, deg_to_rad(st))
	return true


## How far a piece of `kind` at `pos` is moved by its spacing (about `at`) and its jitter.
func _moved(kind: String, at: Vector3, _span: Array, i: int, pos: Vector3) -> Vector3:
	var d := Vector3.ZERO
	var sp := _v(kind + "_spacing", 1.0)
	if sp != 1.0:
		d.y += (pos.y - at.y) * (sp - 1.0)
	var jt := _v(kind + "_jitter", 0.0)
	if jt != 0.0:
		var h := hash([kind, i])
		d += Vector3(float(h & 1023) / 511.5 - 1.0, float((h >> 10) & 1023) / 511.5 - 1.0, float((h >> 20) & 1023) / 511.5 - 1.0) * jt
	return d


## Its kind's taper and swell at height `y`: how much wider (x) a piece there is.
func _girth_at(kind: String, span: Array, y: float) -> float:
	var tp := _v(kind + "_taper", 1.0)
	var sw := _v(kind + "_swell", 1.0)
	if tp == 1.0 and sw == 1.0:
		return 1.0
	var f := clampf((y - float(span[0])) / maxf(float(span[1]) - float(span[0]), 0.001), 0.0, 1.0)
	return lerpf(1.0, tp, f) * (1.0 + (sw - 1.0) * sin(PI * f))


## A drawn piece's own shapings (as _shape_piece; and the banners' and emblems' own): the ops it makes now ([] gone).
func _shape_op(op: Array, kind: String, at: Vector3, span: Array, i: int) -> Array:
	var a: Array = op[1]
	if str(op[0]) == "panel" and int(a[3]) == EmpireKit.FRIEZE and kind == "ring":
		var fz := _v("ring_frieze", 1.0)
		if fz == 0.0:
			return []
		a[2] = (a[2] as Vector3) * fz
	var out: Array = [op]
	if kind == "emblems":
		out = _emblem_ops(op)
	var p := _op_point(op)
	var d := _moved(kind, at, span, i, p)
	var s := _girth_at(kind, span, p.y)
	if s != 1.0:
		d += Vector3(p.x - at.x, 0, p.z - at.z) * (s - 1.0)
	if d != Vector3.ZERO:
		for o in out:
			_op_map(o, Transform3D(Basis.IDENTITY, d), 1.0)
	return out


## A banner's or an emblem's shapings (PARTS "emblems"): its design, length, width, standing out, pairs, rod, board, tail.
func _emblem_ops(op: Array) -> Array:
	var a: Array = op[1]
	var out: Array = [op]
	var ds: int = DESIGN_OF[int(_props.get("emblems_design", 0))]
	var face := Vector3.ZERO
	if str(op[0]) == "panel":
		if ds >= 0:
			a[3] = ds
		var ln := _v("emblems_length", 1.0)
		if ln != 1.0:   # (hung from its top: that stays)
			var top: Vector3 = (a[0] as Vector3) - (a[2] as Vector3)
			a[2] = (a[2] as Vector3) * ln
			a[0] = top + (a[2] as Vector3)
		a[1] = (a[1] as Vector3) * _v("emblems_width", 1.0)
		face = (a[4] as Vector3).normalized()
	elif str(op[0]) == "disc":
		if ds >= 0:
			a[4] = ds
		face = (a[1] as Vector3).normalized()
	var o := _v("emblems_out", 0.0)
	if o != 0.0:
		_op_map(op, Transform3D(Basis.IDENTITY, face * o), 1.0)
	if str(op[0]) != "panel":
		return out
	var mid: Vector3 = a[0]
	var right: Vector3 = a[1]
	var down: Vector3 = a[2]
	if int(_props.get("emblems_pair", 0)) == 1:   # (two side by side)
		var b := op.duplicate(true)
		_op_map(op, Transform3D(Basis.IDENTITY, -right * 1.1), 1.0)
		_op_map(b, Transform3D(Basis.IDENTITY, right * 1.1), 1.0)
		out.append(b)
		right *= 2.2
	var rod := _v("emblems_rod", 0.0)
	if rod > 0.0:
		out.append(["cyl", [mid - down - right * 1.15, mid - down + right * 1.15, rod, rod, EmpireKit.GOLD, 8, true], op[2]])
	var bk := _v("emblems_backing", 0.0)
	if bk > 0.0 and right.length() > 0.0 and down.length() > 0.0:
		var bas := Basis(right.normalized(), -down.normalized(), face)
		out.append(["box", [Vector3(right.length() * 2.0 + 2.0, down.length() * 2.0 + 2.0, bk), Transform3D(bas, mid - face * (bk * 0.5 + 0.2)), EmpireKit.IRON], op[2]])
	var tl := _v("emblems_tail", 0.0)
	if tl > 0.0 and down.length() > 0.0:
		var foot := mid + down
		out.append(["tri", [foot - right, foot + right, foot + down.normalized() * right.length() * 2.0 * tl, int(a[3]), foot - face], op[2]])
	return out


## A drawn piece's main point (where it is).
static func _op_point(op: Array) -> Vector3:
	var a: Array = op[1]
	match str(op[0]):
		"cyl":
			return ((a[0] as Vector3) + (a[1] as Vector3)) * 0.5
		"boxat":
			return a[1]
		"box", "slab":
			return (a[1] as Transform3D).origin
	return a[0]


## A drawn piece moved by `m` (its round parts' radii x `rk`).
static func _op_map(op: Array, m: Transform3D, rk: float) -> void:
	var a: Array = op[1]
	if str(op[0]) == "boxat":   # (as a box placed by a transform: it can lean now)
		op[0] = "box"
		op[1] = [a[0], Transform3D(Basis(Vector3.UP, float(a[3])), a[1]), a[2]]
		a = op[1]
	match str(op[0]):
		"panel":
			a[0] = m * (a[0] as Vector3)
			a[1] = m.basis * (a[1] as Vector3)
			a[2] = m.basis * (a[2] as Vector3)
			a[4] = m.basis * (a[4] as Vector3)
		"disc":
			a[0] = m * (a[0] as Vector3)
			a[1] = (m.basis * (a[1] as Vector3)).normalized()
			a[2] = m.basis * (a[2] as Vector3)
			a[3] = float(a[3]) * rk
		"cyl":
			a[0] = m * (a[0] as Vector3)
			a[1] = m * (a[1] as Vector3)
			a[2] = float(a[2]) * rk
			a[3] = float(a[3]) * rk
		"box", "slab":
			a[1] = m * (a[1] as Transform3D)
		"tri":
			for k in 3:
				a[k] = m * (a[k] as Vector3)
			a[4] = m * (a[4] as Vector3)


# --- The empires' stations ------------------------------------------------------------
# Each from its reference sheet (external/images/<empire>_spacestations_1.png): a
# ring, a hub in the middle with the empire's emblem, spokes, its own ornaments -
# in the empire's look (EmpireKit: colours, emblem, frieze). Solid parts are
# boxes and cylinders (_piece: bumped into, baked into one mesh - _bake); the
# rest (columns, friezes, banners, roundels, rails) goes into `_dress`, drawn
# only. The ring holds still: the landing platforms stand out from it.

var _emp := ""
var _dress: Dress


func _empire(rng: RandomNumberGenerator, emp: String) -> void:
	_emp = emp
	var L := EmpireKit.look(emp)
	for k in [["hull", EmpireKit.MAIN], ["paint", EmpireKit.ACCENT], ["paint2", EmpireKit.ACCENT2], ["dark", EmpireKit.IRON],
			["trim", EmpireKit.GOLD], ["steel", EmpireKit.STEEL]]:
		_mats[k[0]] = EmpireKit.zone_mat(k[1], "station", emp)
	var lamp: Color = L["lamp"]
	if int(_props.get("lamp_colour", 0)) != 0:
		lamp = [lamp, Color(1.0, 0.25, 0.2), Color(0.3, 1.0, 0.45), Color(1.0, 0.97, 0.9), Color(0.35, 0.6, 1.0)][int(_props["lamp_colour"])]
	_mats["glow"] = _mat(lamp, 0.0, 0.5, lamp * 3.0)
	_mats["lights"] = _mat(lamp, 0.0, 0.5, lamp * 2.4)
	_ring = Node3D.new()
	_ring.name = "Ring"
	add_child(_ring)
	_dress = Dress.new()
	_frames["hub"] = [Vector3.ZERO, Vector3.UP, Vector3.BACK]
	_at("hub")
	var at := _layout(rng, emp)   # [the radius its platforms stand out from, their decks' height]
	if has_meta("palace"):   # (the Minoans' palace: its pads on its hall's floor, its reach its own - _palace)
		return
	_ring_platforms(at[0], at[1])
	reach = float(at[0]) + PAD_LARGE + 80.0


## Its parts laid out, the empire's own design: [the radius its platforms stand out from, their decks' height].
## (A kind of station of its own lays out its own: CosmosGasBase, a gas giant's floating base.)
func _layout(rng: RandomNumberGenerator, emp: String) -> Array:
	match emp:
		"athens": return _athens(rng)
		"sparta": return _sparta(rng)
		"mycenae": return _mycenae(rng)
		"ionia": return _ionia(rng)
		"cyclades": return _cyclades(rng)
		"pirates": return _pirates(rng)
		"minoa": return _minoan(rng)
	return _plain(rng)


static func _out(a: float) -> Vector3:
	return Vector3(cos(a), 0, sin(a))


## A box on the circle (angle `a`, radius `r`, height `y`; `off` along the
## circle): its x along the circle, its z outward.
func _arc(a: float, r: float, y: float, size: Vector3, look: String, off := 0.0) -> Part:
	var o := _out(a)
	var mi := _piece(_pb(size), look, o * r + Vector3(0, y, 0) - o.cross(Vector3.UP) * off)
	mi.rotation.y = -a + PI * 0.5
	return mi


## A box along a radius (from r0 out to r1): `w` wide, `h` high.
func _radial(a: float, r0: float, r1: float, y: float, w: float, h: float, look: String) -> Part:
	var mi := _piece(_pb(Vector3(r1 - r0, h, w)), look, _out(a) * (r0 + r1) * 0.5 + Vector3(0, y, 0))
	mi.rotation.y = -a
	return mi


## Piece `p` drawn as a curved form (station_form.gd's header: what `s` can say).
static func _soft(p: Part, s: Dictionary) -> Part:
	p.set_meta("soft", s)
	return p


## The last thing drawn (a frieze) laid on the run `id`'s flank, bent with it, in `steps`.
func _lay_on(id: String, steps := 2) -> void:
	(_dress.ops[-1] as Array).append({"on": id, "steps": steps})


## A curved body through `pts`, its half width and height `r` there (Vector2s: across, up): a run of boxes along it - what's
## solid follows its curve. `up`: its section's way up (made square to it).
func _sweep(id: String, look: Variant, pts: Array, r: Array, up := Vector3.UP, sq := 2.2, more := {}) -> void:
	for i in pts.size() - 1:
		var a: Vector3 = pts[i]
		var b: Vector3 = pts[i + 1]
		var al := (b - a).normalized()
		var side := up.cross(al).normalized()
		var hr: Vector2 = ((r[i] as Vector2) + r[i + 1]) * 0.5
		var p := _piece(_pb(Vector3(a.distance_to(b), hr.y * 2.0, hr.x * 2.0)), str(look[i]) if look is Array else str(look), (a + b) * 0.5)
		p.basis = Basis(al, al.cross(side) * -1.0 if al.cross(side).dot(up) < 0.0 else al.cross(side), side)
		var s := {"run": id, "sq": sq, "round": 0.6, "seg": 10}
		s.merge(more, true)
		_soft(p, s)


## Drums stacked on the axis: [middle's y, top radius, height, bottom radius, look, lit band?] - drawn as one turned body.
func _tiers(list: Array, seg := 32, belly := 0.05) -> void:
	var id := "%s%d" % [_tag, _parts.size()]
	for t in list:
		_soft(_piece(_pc(t[1], t[3], t[2], seg), t[4], Vector3(0, t[0], 0)), {"vase": id, "belly": belly})
		if t.size() < 6 or t[5]:
			var r := maxf(t[1], t[3]) * 1.01
			_soft(_piece(_pc(r, r, 4.0, seg), "lights", Vector3(0, float(t[0]) + float(t[2]) * 0.15, 0)), {"band": id})


## A dome of stepped drums from y0 up (`down`: hanging under it): `r` at its foot, `steps` of it, `frac` of the quarter turn.
func _dome(y0: float, r: float, steps: int, look: String, frac := 0.9, down := false, seg := 32, squash := 1.0) -> float:
	var y := y0
	var id := "%s%d" % [_tag, _parts.size()]
	set_meta("dome_id", id)   # (what's laid on it next: _soft's "band")
	for k in steps:
		var a0 := PI * 0.5 * frac * k / steps
		var a1 := PI * 0.5 * frac * (k + 1) / steps
		var h := r * (sin(a1) - sin(a0)) * squash
		var top := r * cos(a1)
		var bot := r * cos(a0)
		_soft(_piece(_pc(bot if down else top, top if down else bot, h, seg), look, Vector3(0, y + (-h if down else h) * 0.5, 0)), {"dome": id})
		y += -h if down else h
	return y


## A spike (a cone) from `at` along `dir`.
func _spike(at: Vector3, dir: Vector3, length: float, r: float, look: String, bend := 0.0, to := Vector3.UP) -> void:
	var mi := _piece(_pc(0.4, r, length, 8), look, at + dir * length * 0.5)
	var x := dir.cross(Vector3.UP if absf(dir.y) < 0.9 else Vector3.RIGHT).normalized()
	mi.basis = Basis(x, dir, x.cross(dir))
	_soft(mi, {"horn": bend, "to": to})


## The frieze on a face out from the axis (or `inward`), its middle at angle `a`, radius `r`, height `y`.
func _frieze(a: float, r: float, y: float, half_len: float, half_h: float, reps: int, inward := false) -> void:
	var o := _out(a) * (-1.0 if inward else 1.0)
	_dress.panel(_out(a) * r + Vector3(0, y, 0), o.cross(Vector3.UP) * half_len, Vector3(0, -half_h, 0), EmpireKit.FRIEZE, o, reps / 40.0)


## A banner hung with its top at `top`, facing `o` (a part of its own: "emblems#<n>", on what it hangs from).
func _banner(top: Vector3, o: Vector3, half_w: float, h: float) -> void:
	var was := _tag
	_part("emblems#%d" % _n_emb, was, top, Vector3.DOWN, o)
	_n_emb += 1
	_dress.panel(top - Vector3(0, h * 0.5, 0), o.cross(Vector3.UP).normalized() * half_w, Vector3(0, -h * 0.5, 0), EmpireKit.BANNER, o)
	_at(was)


## The emblem on a disc, flat, facing up (or down).
func _roundel(at: Vector3, r: float, down := false, dish := 0.0) -> void:
	_emblem_on(at, Vector3.DOWN if down else Vector3.UP, Vector3.FORWARD, r, 40, dish)


## The emblem on a disc facing `normal` (a part of its own: "emblems#<n>", on what it's set in).
func _emblem_on(at: Vector3, normal: Vector3, up: Vector3, r: float, seg: int, dish := 0.0) -> void:
	var was := _tag
	_part("emblems#%d" % _n_emb, was, at, normal, up)
	_n_emb += 1
	_dress.disc(at, normal, up, r, EmpireKit.ROUNDEL, seg)
	if dish != 0.0:   # (domed: a shield's face)
		(_dress.ops[-1] as Array).append({"dish": dish})
	_at(was)


## A row of columns (drawn only): `n` from `from` every `step`, `h` high.
func _columns(from: Vector3, step: Vector3, n: int, r: float, h: float, zone := EmpireKit.MAIN) -> void:
	for j in n:
		var p := from + step * j
		_dress.cyl(p, p + Vector3(0, h, 0), r * 1.12, r * 0.92, zone, 10, false)
		_dress.boxat(Vector3(r * 3.0, r * 0.7, r * 3.0), p + Vector3(0, h - r * 0.35, 0), zone)


## The landing platforms: four out from the ring's outer face at `r_out`, their
## decks at `y` - railed, lamps along their rims, floodlit, a banner under each.
func _ring_platforms(r_out: float, y: float) -> void:
	var pad_id := 1
	var count := int(_props.get("platform_count", 4))
	var small := PAD_SMALL * _k("pad_small")
	var large := PAD_LARGE * _k("pad_large")
	var gap := 20.0 * _k("pad_gap")
	var out := _v("platforms_reach", 0.0)
	var rail := 4.5 * _k("rails_height")
	var rsg := int(_props.get("rails_sides", 6))
	var ring_id := _ring_id
	for i in count:
		var a := TAU * i / float(count) + PI * 0.25 + deg_to_rad(_v("platform_turn", 0.0))
		var dir := _out(a)
		var big := i % 2 == 0
		var pw := large + 60.0 if big else small * 3.0 + 80.0 + (gap - 20.0) * 2.0
		var pd := large + 60.0 if big else small + 70.0
		var centre := dir * (r_out + pd * 0.5 - 4.0 + out) + Vector3(0, y, 0)
		var side := dir.cross(Vector3.UP)
		var pid := "platforms#%d" % i
		_part(pid, ring_id, dir * (r_out - 4.0 + out) + Vector3(0, y, 0), dir, Vector3.UP)
		var n := 1 if big else 3
		var holes: Array = []
		for j in n:
			holes.append([(j - (n - 1) * 0.5) * (small + gap), large if big else small])
		_platform(centre, -a, pd, pw, holes)
		var rec := {"centre": centre, "yaw": -a, "pd": pd, "pw": pw, "big": big, "pads": [], "holes": holes}
		for h in holes:
			_pad(pad_id, centre + side * float(h[0]) + Vector3(0, 12.4, 0), h[1], -a, (pd - float(h[1])) * 0.5)
			pads[pads.size() - 1]["platform"] = platforms.size()
			pads[pads.size() - 1]["along"] = float(h[0])
			rec["pads"].append(pad_id)
			pad_id += 1
		platforms.append(rec)
		var top := centre + Vector3(0, 12.0, 0)
		for e in [[dir * (pd * 0.5 - 2.0), side * (pw * 0.5), "out"], [side * (pw * 0.5 - 2.0), dir * (pd * 0.5), "left"], [-side * (pw * 0.5 - 2.0), dir * (pd * 0.5), "right"]]:
			var o: Vector3 = top + e[0]
			var half: Vector3 = e[1]
			var edge := (e[0] as Vector3).normalized()   # (each railing a part of its own: on its deck's edge, its frame aslant)
			_part("rails#%d%s" % [i, e[2]], pid, o, (Vector3.UP + edge * 0.37 + half.normalized() * 0.61).normalized(), edge)
			if rail > 0.0:
				_dress.cyl(o - half + Vector3(0, rail, 0), o + half + Vector3(0, rail, 0), 0.35 * _k("rails_thick"), 0.35 * _k("rails_thick"), EmpireKit.STEEL, rsg, false)
			if _k("rails_strip") > 0.0:
				_dress.cyl(o - half + Vector3(0, 0.4, 0), o + half + Vector3(0, 0.4, 0), 0.5 * _k("rails_strip"), 0.5 * _k("rails_strip"), EmpireKit.LAMP, rsg, false)
			var posts := int(half.length() * 2.0 / (12.0 * _k("rails_posts")))
			for q in posts + 1:
				var pp := o - half + half * 2.0 * q / maxf(posts, 1)
				if rail > 0.0:
					_dress.cyl(pp, pp + Vector3(0, rail, 0), 0.3 * _k("rails_post_width"), 0.3 * _k("rails_post_width"), EmpireKit.STEEL, 4, false)
		_at(pid)
		_cradle(pid, centre, dir, side, pd, pw, r_out + out)
		_banner(centre + dir * (pd * 0.5 + PORT_ROOMS * _k("dock_rooms") + 1.0) - Vector3(0, 14.0, 0), dir, 12.0, 26.0)   # (on the port's outer wall)
		var flood := OmniLight3D.new()
		flood.light_color = (EmpireKit.look(_emp)["lamp"] as Color).lerp(Color(1.0, 0.9, 0.75), 0.6)
		flood.light_energy = 3.0
		flood.omni_range = pw * 1.3
		flood.omni_attenuation = 0.6
		flood.shadow_enabled = false
		flood.position = centre + Vector3(0, 110.0, 0) - dir * pd * 0.3
		add_child(flood)


## What a platform rests in, curved: a rounded fender round its deck's outer edges, a hull swelling under its port, two
## arms sweeping out to it from under the ring.
func _cradle(pid: String, centre: Vector3, dir: Vector3, side: Vector3, pd: float, pw: float, r_in: float) -> void:
	var w := 8.0
	var hd := pd * 0.5
	var hw := pw * 0.5
	var pts: Array = [-dir * hd * 0.96 - side * hw, -side * hw]   # (its line: out along one side, round the corners, back)
	for c: Array in [[-1.0, 0.0], [1.0, 1.0]]:
		for k in 4:
			var t := PI * 0.5 * k / 3.0
			var u := Vector2(cos(t), sin(t)) if c[1] == 0.0 else Vector2(sin(t), cos(t))
			pts.append(dir * (hd - 7.0 + 7.0 * u.y) + side * float(c[0]) * (hw - 7.0 + 7.0 * u.x))
		if c[1] == 0.0:
			pts.append(dir * hd)
	pts.append_array([side * hw, -dir * hd * 0.96 + side * hw])
	var from := _parts.size()
	_sweep(pid + "fender", "trim", pts.map(func(p: Vector3) -> Vector3: return centre + p - Vector3(0, 1.0, 0)), pts.map(func(_p) -> Vector2: return Vector2(w, 9.0)), Vector3.UP, 2.4, {"seg": 8, "round": 0.3})
	for i in range(from, _parts.size()):
		_parts[i].name = "drawn"   # (its deck's edge is what's solid)
	var rooms := PORT_ROOMS * _k("dock_rooms")
	var foot := port_floor() - 3.0
	var belly := _piece(_pb(Vector3(pd + rooms - PORT_INSET, 40.0, pw * 0.98)), "hull", centre + dir * (rooms + PORT_INSET) * 0.5 + Vector3(0, foot - 20.0, 0))
	belly.basis = Basis(dir, Vector3.UP, dir.cross(Vector3.UP))
	_soft(belly, {"keel": true})
	for sd: float in [-1.0, 1.0]:
		var a := dir * (r_in - 40.0) + side * sd * hw * 0.45 + Vector3(0, minf(centre.y - 20.0, centre.y + foot - 20.0), 0)   # (under the halls' floors from the start: never through a hall)
		var b := centre + dir * hd * 0.55 + side * sd * hw * 0.62 + Vector3(0, foot - 26.0, 0)
		var arm: Array = []
		for k in 6:
			var t := k / 5.0
			arm.append(a.lerp(b, t) + Vector3(0, -46.0 * sin(PI * t) * (1.0 - t * 0.6), 0) + side * sd * 14.0 * sin(PI * t))
		_sweep("%sarm%d" % [pid, int(sd)], "dark", arm, [Vector2(16, 14), Vector2(13, 12), Vector2(11, 10), Vector2(9, 9), Vector2(7, 7), Vector2(4, 4)])


const PALACE_LOOK := "res://scripts/world/looks/minoan_palace_station_look.gd"


## The Minoans' palace (its look - minoan_palace_station_look.gd - lays it out): its solid parts (the bastions'
## pyramids drawn, solid as boxes - "drawn"; the colonnades' "ghost" boxes solid, not drawn), what's drawn, its
## lines of pads on the hall's floor - no lifts ("lift" 0: set down, you're in its port), each pad's way in by the
## mouth ("gate", "inside") and out ("gate_out", "clear") - each line's platforms over their ports (their rooms in
## the bays behind the pads: CosmosHangar), its guns on its bastions; its colonnades, lamps and lights (the meta
## "palace_plan": _palace_kit, once it's finished). The meta "palace": the look's VERSION it was built by.
func _palace(rng: RandomNumberGenerator) -> Array:
	var L := load(PALACE_LOOK) as GDScript
	var seed := rng.randi()
	var pre: Dictionary = Engine.get_meta("palace_plans", {})   # (made ahead on a worker - plans_ahead: 7 ms of its step)
	var P = pre[seed] if pre.has(seed) else L.call("plan", seed, {})
	pre.erase(seed)
	set_meta("palace", int(L.get("VERSION")))
	set_meta("palace_plan", {"columns": P.columns, "lamps": P.lamps, "guns": P.guns, "lights": P.lights})
	set_meta("ec_sections", [_parts.size(), _dress.ops.size(), P.get_meta("sections", [])])   # (the cages' layers: the look's sections - SEC)
	for p in P.parts:
		var xf: Transform3D = p[2]
		var part := _piece([p[0], p[1], p[4]], str(p[3]), xf.origin)
		part.basis = xf.basis
		part.phase = float(p[5])
		if not bool(p[6]):
			part.name = "drawn"
	for op in P.dress:
		_dress.ops.append([op[0], op[1], _tag])
	for pf: Dictionary in P.platforms:
		var rec := pf.duplicate()
		rec["pads"] = []
		platforms.append(rec)
	for pd: Dictionary in P.pads:
		_pad(int(pd["id"]), pd["at"], float(pd["size"]), float(pd["yaw"]), 30.0, false)
		var p: Dictionary = pads[pads.size() - 1]
		for k in ["platform", "along", "gate", "inside", "gate_out", "clear", "lift"]:
			p[k] = pd[k]
		(platforms[int(pd["platform"])]["pads"] as Array).append(int(pd["id"]))
	reach = P.reach
	set_meta("cam_reach", P.reach * 2.5)
	return [0.0, 0.0]


## (A system's build) The palaces' plans of station records `sts` made on a worker ahead of their setups: [the job's
## id, its results by seed] - plans_in once it's done (_palace takes them: Engine meta "palace_plans").
static func plans_ahead(sts: Array) -> Array:
	var seeds: Array = []
	for st: Dictionary in sts:
		var props: Dictionary = st.get("props", {})
		if str(st.get("empire", "")) != "minoa" or int(props.get("palace", 1)) == 0:
			continue
		var id := str(st.get("id", str(st.get("name", "Station")).replace(" ", "_")))
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(id)
		if int(props.get("layout", 0)) != 0:
			rng.seed = hash([id, int(props["layout"])])
		seeds.append(rng.randi())   # (the first draw: _palace's)
	var out := {}
	if seeds.is_empty():
		return [-1, out]
	var L := load(PALACE_LOOK) as GDScript   # (loaded here, on the main thread)
	var job := func() -> void:
		for sd: int in seeds:
			out[sd] = L.call("plan", sd, {})
	return [Jobs.add(job, false, "palace plans"), out]


## (The main thread, plans_ahead's job done) Its plans ready for the setups.
static func plans_in(ahead: Array) -> void:
	if int(ahead[0]) >= 0:
		Jobs.wait(int(ahead[0]))   # (done: collected)
	var pre: Dictionary = Engine.get_meta("palace_plans", {})
	pre.merge(ahead[1], true)
	Engine.set_meta("palace_plans", pre)


## The palace's colonnades (one column mesh, a MultiMesh), its lamps (a MultiMesh a colour) and its hall's lights -
## a node of their own ("PalaceKit"), made once it's finished.
func _palace_kit() -> void:
	var plan: Dictionary = get_meta("palace_plan", {})
	if plan.is_empty() or get_node_or_null("PalaceKit") != null:
		return
	var L := load(PALACE_LOOK) as GDScript
	var kit := Node3D.new()
	kit.name = "PalaceKit"
	add_child(kit)
	var cols: Array = plan["columns"]
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = L.call("column_mesh")
	mm.instance_count = cols.size()
	for i in cols.size():
		mm.set_instance_transform(i, cols[i])
	var mi := MultiMeshInstance3D.new()
	mi.name = "Columns"
	mi.multimesh = mm
	mi.material_override = EmpireKit.mat("station", _emp)
	kit.add_child(mi)
	var tint := {"own": EmpireKit.look(_emp)["lamp"], "green": Color(0.3, 1.0, 0.45), "red": Color(1.0, 0.22, 0.15), "white": Color(1.0, 0.95, 0.85), "blue": Color(0.25, 0.85, 1.0)}
	for key: String in plan["lamps"]:
		var list: Array = plan["lamps"][key]
		if list.is_empty():
			continue
		var lm := MultiMesh.new()
		lm.transform_format = MultiMesh.TRANSFORM_3D
		lm.mesh = L.call("lamp_mesh")
		lm.instance_count = list.size()
		for i in list.size():
			lm.set_instance_transform(i, Transform3D(Basis().scaled(Vector3.ONE * float(list[i][1])), list[i][0]))
		var li := MultiMeshInstance3D.new()
		li.name = "Lamps_" + key
		li.multimesh = lm
		var c: Color = tint[key]
		li.material_override = _mat(c, 0.0, 0.5, c * 3.5)
		li.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		kit.add_child(li)
	for l in plan["lights"]:
		var o := OmniLight3D.new()
		o.light_color = (EmpireKit.look(_emp)["lamp"] as Color).lerp(Color(1.0, 0.88, 0.62), 0.55)
		o.light_energy = float(l[2])
		o.omni_range = float(l[1])
		o.omni_attenuation = 0.7
		o.shadow_enabled = false
		o.distance_fade_enabled = true   # (a palace's hall lights: off from across the system)
		o.distance_fade_begin = HALL_PAD_RANGE + float(l[1])
		o.distance_fade_length = 1000.0
		o.position = l[0]
		kit.add_child(o)


## A palace's stairs up to its galleries (the look's stairs_mesh): made on a worker, a node of their own
## ("PalaceStairs") - for a palace built before they were too. Call it again till it's in (cw_traffic does, each second).
func palace_stairs() -> void:
	if not has_meta("palace") or get_node_or_null("PalaceStairs") != null:
		return
	var job: Dictionary = get_meta("stairs_job", {})
	if job.is_empty():
		var L := load(PALACE_LOOK) as GDScript
		job = {"mesh": []}
		job["task"] = WorkerThreadPool.add_task(func() -> void: (job["mesh"] as Array).append(L.call("stairs_mesh")))
		set_meta("stairs_job", job)
		set_process(true)   # (polled in _process till it's in)
		return
	if not WorkerThreadPool.is_task_completed(int(job["task"])):
		return
	WorkerThreadPool.wait_for_task_completion(int(job["task"]))
	remove_meta("stairs_job")
	if (job["mesh"] as Array).is_empty():
		return
	var mi := MeshInstance3D.new()
	mi.name = "PalaceStairs"
	mi.mesh = (job["mesh"] as Array)[0]
	mi.material_override = EmpireKit.mat("station", _emp)
	mi.visibility_range_end = 12000.0
	add_child(mi)


## The ways to stand in a palace's hall (the look's walks: station space) - asked once, kept in a meta.
func palace_walks() -> Array:
	var L := load(PALACE_LOOK) as GDScript
	var v := int(L.get("VERSION")) * 1000 + int(L.get("WALKS_V"))
	var w: Array = get_meta("palace_walks", [])
	if w.size() != 2 or int(w[0]) != v:
		w = [v, L.call("walks")]
		set_meta("palace_walks", w)
	return w[1]


## A palace built by an older look (its meta "palace" not the look's VERSION) - or a Minoan station of the ring's
## days: built again (rebuild).
func palace_stale() -> bool:
	if str(record.get("empire", "")) != "minoa" or has_meta("mega") or int(_props.get("palace", 1)) == 0 or get_script() != CosmosStation:
		return false
	return int(get_meta("palace", -1)) != int((load(PALACE_LOOK) as GDScript).get("VERSION"))


## Built again in place, from its record (live: a newer look - never with you docked at it or in its port; the
## ships on its pads sent off them first, to come back to its new ones).
func rebuild() -> void:
	if _bake_task >= 0:
		Jobs.wait(_bake_task)
		_bake_task = -1
	for p in pads:
		var o = p.get("owner")
		if o is CosmosNpcShip and is_instance_valid(o):
			(o as CosmosNpcShip)._leave_pad()
		p["owner"] = null
	for c in get_children():
		remove_child(c)
		c.queue_free()
	_parts = []
	_solids = []
	_bound = 0.0
	pads = []
	platforms = []
	turrets = []
	joints = []
	_frames = {}
	_glass = []
	_slat_n = 0
	_edge_n = 0
	_slats = null
	_edges = null
	_finished = false
	_n_emb = 0
	_tag = "hub"
	_dress = null
	_bake_out = []
	for k in ["palace", "palace_plan"]:
		if has_meta(k):
			remove_meta(k)
	var at := position
	setup(record)
	position = at


## Where a ship at `p` (the world) heads next for `pad`'s way in: its "gate" - or, coming from behind or beside the
## palace, round it first (out to a side, then forward of its front): never through it.
func approach(p: Vector3, pad: Dictionary) -> Vector3:
	var gate: Vector3 = to_global(pad["gate"])
	if not has_meta("palace"):
		return gate
	var L := load(PALACE_LOOK) as GDScript
	var ox: float = float(L.get("OX")) + 700.0
	var front: float = -float(L.get("OZ")) - float(L.get("APRON")) - 150.0
	var l := to_local(p)
	if l.z < front:
		return gate
	var side := signf(l.x) if absf(l.x) > 1.0 else signf((pad["gate"] as Vector3).x)
	if absf(l.x) < ox:
		return to_global(Vector3(side * (ox + 200.0), l.y, l.z))   # (out to the side first)
	return to_global(Vector3(l.x, (pad["gate"] as Vector3).y, front - 400.0))   # (then forward past its front)


## A trader's ship down in a port on its pad (its lift all the way down - or a pad with none, set down on it): the
## port's loaders and hands serve it. `frac`: how far down its lift counts.
static func ship_down(o: Object, frac := 0.95) -> bool:
	if o == null or not is_instance_valid(o) or int(o.get("_pad_phase")) != 3:
		return false
	var pd: Dictionary = o.get("pad") if o.get("pad") is Dictionary else {}
	return float(o.get("_down")) >= float(pd.get("lift", Cosmos.LIFT_DEPTH)) * frac - 0.001


## The Minoans': a great ring of chamfered segments (cream, worn, red bands,
## the wave frieze along it, windows lit in rows) on spokes and bridges round
## a tower of stacked discs - a spire above, one hanging below - the bull's
## banners hung from the ring and the hub.
func _minoan(rng: RandomNumberGenerator) -> Array:
	if int(_props.get("palace", 1)) != 0:
		return _palace(rng)
	var ring_r := rng.randf_range(820.0, 920.0) * _k("ring_radius")
	var W := 120.0 * _k("ring_width")    # (the ring's section: wide, tall)
	var H := 110.0 * _k("ring_height")
	var segs := _segs(32)
	var seg_len := ring_r * TAU / segs
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	var nt := 0
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		var out := _out(a)
		var at := out * ring_r
		var red := i % 4 == 1
		_soft(_arc(a, ring_r, 0.0, Vector3(seg_len, H, W), "paint" if red else "hull"), {"run": "ring", "sq": 2.8})
		for side in [-1.0, 1.0]:   # (windows lit in rows, inside and out)
			for row in [-24.0, -8.0]:
				_soft(_arc(a, ring_r + side * (W * 0.5 + 0.4), row, Vector3(seg_len * 0.86, 5.0, 1.5), "lights"), {"on": "ring"})
		if i % 2 == 0:
			_frieze(a, ring_r + W * 0.5 + 0.8, 18.0, seg_len * 0.48, 10.0, 6)
			_lay_on("ring")
		if i % 8 == 3:   # (towers on the ring, now and then)
			_part("towers#%d" % nt, "ring", at + Vector3(0, H * 0.5, 0), Vector3.UP, out)
			nt += 1
			_arc(a, ring_r, H * 0.5 + 23.0, Vector3(34, 46, 34), "hull")
			_piece(_pc(1.5, 2.5, 90, 6), "dark", at + Vector3(8, H * 0.5 + 90.0, 0))
			_at("ring")
		if i % 4 == 2:   # (banners under it)
			_banner(at + out * (W * 0.5 + 2.0) - Vector3(0, H * 0.5, 0), out, 16.0, 88.0)
	# The tower: discs stacked on a column, a spire up, one hanging down.
	_at("hub")
	_tiers([[-520.0, 30.0, 20.0, 160.0, "dark"], [-380.0, 120.0, 60.0, 140.0, "hull"], [-240.0, 200.0, 50.0, 130.0, "paint"],
		[-40.0, 260.0, 120.0, 260.0, "hull"], [90.0, 150.0, 150.0, 150.0, "hull"], [200.0, 230.0, 40.0, 230.0, "paint"],
		[320.0, 110.0, 200.0, 110.0, "hull"], [460.0, 160.0, 36.0, 160.0, "hull"]])
	_part("spire", "hub", Vector3(0, 478.0, 0), Vector3.UP, Vector3.BACK)
	_piece(_pc(60.0, 90.0, 200.0, 16), "hull", Vector3(0, 580.0, 0))
	_piece(_pc(18.0, 40.0, 260.0, 12), "hull", Vector3(0, 800.0, 0))
	_piece(_pc(3.0, 14.0, 220.0, 8), "dark", Vector3(0, 1040.0, 0))
	_piece(_ps(10.0), "glow", Vector3(0, 1160.0, 0)).name = "Beacon"
	for k in 6:
		var a := TAU * k / 6.0
		var mh := 120.0 + 40.0 * (k % 3)
		_part("masts#%d" % k, "spire", Vector3(cos(a) * 75.0, 680.0 + 20.0 * (k % 3) - mh * 0.5, sin(a) * 75.0), Vector3.UP + _out(a) * 0.3, _out(a))
		_piece(_pc(1.2, 3.0, mh, 6), "dark", Vector3(cos(a) * 75.0, 680.0 + 20.0 * (k % 3), sin(a) * 75.0))
	_part("keel", "hub", Vector3(0, -530.0, 0), Vector3.DOWN + Vector3.RIGHT * 0.2, Vector3.BACK)
	_piece(_pc(30.0, 120.0, 240.0, 16), "hull", Vector3(0, -720.0, 0))
	_piece(_pc(4.0, 30.0, 240.0, 12), "dark", Vector3(0, -960.0, 0))
	_at("hub")
	for k in 4:   # (the hub's banners)
		var o := _out(TAU * (k + 0.5) / 4.0)
		_banner(o * 262.0 + Vector3(0, -105.0, 0), o, 22.0, 120.0)
	# Spokes and bridges out to the ring.
	var ns := _spokes(6)
	for k in ns:
		var a := TAU * k / float(ns)
		var r1 := ring_r - W * 0.5
		_part("spokes#%d" % k, "hub", _out(a) * 140.0 + Vector3(0, -10.0 if k % 2 else 18.0, 0), _out(a), Vector3.UP)
		var sp := _soft(_radial(a, 140.0, r1, -10.0 if k % 2 else 18.0, 36.0, 30.0, "hull"), {"beam": 0.8})
		_radial(a, 140.0 + (r1 - 140.0) * 0.05, r1 - (r1 - 140.0) * 0.05, sp.position.y + 4.0, 37.0, 4.0, "lights")
		_radial(a + 0.08, 150.0, r1, 40.0, 14.0, 8.0, "dark")
	return [ring_r + W * 0.5, -H * 0.5 + 12.0]


## A temple front on the ring at angle `a` (Athens'): a stylobate, a cella
## behind its columns, the entablature with its frieze, a navy roof, the
## pediment and the emblem in it - facing out and in.
func _temple(a: float, r: float, y0: float, w: float, d: float, h: float) -> void:
	var o := _out(a)
	var tan := o.cross(Vector3.UP)
	var at := o * r
	_soft(_arc(a, r, y0 + 4.0, Vector3(w * 1.1, 8.0, d * 1.12), "hull"), {"oval": 5.0})
	_arc(a, r, y0 + 8.0 + h * 0.5, Vector3(w * 0.6, h, d * 0.62), "hull")
	for sd in [-1.0, 1.0]:
		_columns(at + o * sd * (d * 0.5 - 9.0) - tan * (w * 0.5 - 10.0) + Vector3(0, y0 + 8.0, 0), tan * ((w - 20.0) / 5.0), 6, 6.0, h)
		_columns(at + tan * sd * (w * 0.5 - 10.0) - o * (d * 0.5 - 9.0 - (d - 18.0) / 4.0) + Vector3(0, y0 + 8.0, 0), o * ((d - 18.0) / 4.0), 3, 6.0, h)
	var ey := y0 + 8.0 + h
	_arc(a, r, ey + 6.0, Vector3(w, 12.0, d), "hull")
	_arc(a, r, ey + 13.0, Vector3(w + 4.0, 3.0, d + 4.0), "trim")
	for sd in [-1.0, 1.0]:
		_frieze(a, r + sd * (d * 0.5 + 0.6), ey + 6.0, w * 0.48, 5.0, 12, sd < 0.0)
	var hw := w * 0.5 + 2.0
	var slope := 0.3
	var rise := hw * tan(slope)
	for s in [-1.0, 1.0]:   # (the roof's two slopes, the ridge along the way out)
		var rf := _arc(a, r, ey + 14.5 + rise * 0.5, Vector3(hw / cos(slope), 5.0, d + 6.0), "paint", s * hw * 0.5)
		rf.rotate_object_local(Vector3.BACK, -s * slope)
	for sd in [-1.0, 1.0]:   # (the pediments: the gable's triangle, the emblem in it)
		var org: Vector3 = at + o * sd * (d * 0.5 + 1.0) + Vector3(0, ey + 14.5, 0)
		_dress.slab(PackedVector2Array([Vector2(-hw, 0), Vector2(hw, 0), Vector2(0, rise)]), Transform3D(Basis(tan, o * sd, Vector3.UP), org), 3.0,
			EmpireKit.MAIN, EmpireKit.GOLD)
		_emblem_on(org + Vector3(0, rise * 0.36, 0) + o * sd * 2.0, o * sd, Vector3.UP, rise * 0.3, 24)


## A round temple on the ring (Athens' other two): an oval podium, a cella, columns all round it, its frieze, a navy vault.
func _round_temple(a: float, r: float, y0: float, w: float, d: float, h: float) -> void:
	var o := _out(a)
	var tan := o.cross(Vector3.UP)
	var at := o * r
	_soft(_arc(a, r, y0 + 4.0, Vector3(w * 1.08, 8.0, d * 1.08), "hull"), {"oval": 2.4})
	_soft(_arc(a, r, y0 + 8.0 + h * 0.5, Vector3(w * 0.62, h, d * 0.62), "hull"), {"oval": 2.4})
	for j in 18:
		var t := TAU * j / 18.0
		_columns(at + tan * cos(t) * (w * 0.5 - 9.0) + o * sin(t) * (d * 0.5 - 9.0) + Vector3(0, y0 + 8.0, 0), Vector3.ZERO, 1, 6.0, h)
	var ey := y0 + 8.0 + h
	_soft(_arc(a, r, ey + 6.0, Vector3(w, 12.0, d), "hull"), {"oval": 2.4})
	_soft(_arc(a, r, ey + 13.0, Vector3(w * 1.04, 4.0, d * 1.04), "trim"), {"oval": 2.4})
	_soft(_arc(a, r, ey + 15.0 + 23.0, Vector3(w * 0.98, 46.0, d * 0.98), "paint"), {"oval": 2.4, "vault": true})
	_soft(_piece(_ps(7.0), "trim", at + Vector3(0, ey + 64.0, 0)), {"ball": true})


## Athens': a marble ring under navy roofs with gold cornices and the meander
## along it, four temples on it; in the middle a tholos - a round colonnade
## under a cone of a roof, the owl on its crown - on stoas (colonnaded arms)
## out to the temples.
func _athens(rng: RandomNumberGenerator) -> Array:
	var R := rng.randf_range(830.0, 900.0) * _k("ring_radius")
	var W := 96.0 * _k("ring_width")
	var H := 72.0 * _k("ring_height")
	var segs := _segs(36)
	var sl := R * TAU / segs
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		_soft(_arc(a, R, 0.0, Vector3(sl, H, W), "hull"), {"run": "ring", "sq": 3.6})
		_soft(_arc(a, R, H * 0.5 + 1.0, Vector3(sl, 22.0, W * 0.76), "paint"), {"run": "roof", "sq": 2.3, "seg": 12})
		for side in [-1.0, 1.0]:
			_soft(_arc(a, R + side * W * 0.41, H * 0.42, Vector3(sl, 8.0, 8.0), "trim"), {"run": "cornice%d" % int(side), "sq": 2.0, "seg": 6})
			_soft(_arc(a, R + side * (W * 0.5 + 0.4), -16.0, Vector3(sl * 0.8, 6.0, 1.5), "lights"), {"on": "ring"})
		_frieze(a, R + W * 0.5 + 0.8, 12.0, sl * 0.5, 9.0, 8)
		_lay_on("ring")
	for k in 4:
		_part("towers#%d" % k, "ring", _out(TAU * k / 4.0) * R + Vector3(0, H * 0.5 + 10.0, 0), Vector3.UP, _out(TAU * k / 4.0))
		if k % 2 == 0:
			_temple(TAU * k / 4.0, R, H * 0.5 + 10.0, 170.0, 130.0, 80.0)
		else:
			_round_temple(TAU * k / 4.0, R, H * 0.5 + 10.0, 180.0, 150.0, 74.0)
	# The tholos.
	_at("hub")
	_tiers([[-470.0, 30.0, 24.0, 120.0, "dark"], [-380.0, 150.0, 70.0, 110.0, "hull"], [-270.0, 220.0, 50.0, 160.0, "paint"],
		[-170.0, 180.0, 90.0, 180.0, "hull"], [-70.0, 240.0, 110.0, 240.0, "hull"], [-9.0, 248.0, 12.0, 248.0, "trim", false]])
	_tiers([[57.0, 150.0, 120.0, 150.0, "hull"]])
	for j in 20:
		var o := _out(TAU * j / 20.0)
		_columns(o * 208.0 + Vector3(0, -3.0, 0), Vector3.ZERO, 1, 9.0, 120.0)
	_tiers([[125.0, 238.0, 16.0, 238.0, "hull", false], [136.0, 244.0, 6.0, 244.0, "trim", false]])
	var crown := _dome(139.0, 236.0, 8, "paint", 0.72, false, 40, 0.6)   # (a vault of a dome, ribbed in gold, the owl's shield its crown)
	for k in 12:
		var ro := _out(TAU * (k + 0.5) / 12.0)
		var rib: Array = []
		for q in 5:
			var t := PI * 0.5 * 0.72 * q / 4.0
			rib.append(ro * 237.0 * cos(t) + Vector3(0, 139.0 + 237.0 * 0.6 * sin(t), 0))
		_sweep("rib%d" % k, "trim", rib, range(5).map(func(q: int) -> Vector2: return Vector2(3.4 - 0.3 * q, 3.4)), Vector3.UP, 2.0, {"seg": 6})
	_tiers([[crown + 3.0, 108.0, 8.0, 108.0, "trim", false]])
	_roundel(Vector3(0, crown + 7.2, 0), 96.0, false, 9.0)
	for sd: float in [-1.0, 1.0]:   # (the owl's wings: gold feathers fanned out over the arms, from its reference sheet)
		for w in 2:
			for q in 6:
				var th := PI * 0.5 + sd * (0.32 + 0.13 * q) + PI * w
				var fo := _out(th)
				var ln := 250.0 - 22.0 * absf(q - 1.5)
				var bk := _out(th + sd * 0.5)
				var fe: Array = []
				for t: float in [0.0, 0.3, 0.6, 0.85, 1.0]:
					fe.append(fo * (232.0 + ln * t) + bk * ln * 0.22 * t * t + Vector3(0, 134.0 - 9.0 * q + 70.0 * t * t, 0))
				_sweep("feather%d_%d_%d" % [int(sd), w, q], "trim", fe, [Vector2(7, 3), Vector2(15, 3), Vector2(17, 2.6), Vector2(13, 2.2), Vector2(4, 1.6)], Vector3.UP, 2.4, {"seg": 8})
	_roundel(Vector3(0, -482.5, 0), 26.0, true)
	_part("spire", "hub", Vector3(-150.0, 130.0, 0), Vector3.UP, Vector3.BACK)
	_piece(_pc(6.0, 10.0, 240.0, 8), "trim", Vector3(-150.0, 250.0, 0))   # (a mast beside the crown, its lamp)
	_piece(_ps(9.0), "glow", Vector3(-150.0, 376.0, 0)).name = "Beacon"
	_part("keel", "hub", Vector3(0, -482.0, 0), Vector3.DOWN, Vector3.BACK)
	_piece(_pc(4.0, 30.0, 200.0, 12), "dark", Vector3(0, -582.0, 0))
	# The stoas out to the temples; struts to the platforms' sides.
	for k in _spokes(4):
		var a := TAU * k / float(_spokes(4))
		var o := _out(a)
		var tan := o.cross(Vector3.UP)
		var r1 := R - W * 0.5
		_part("spokes#%d" % k, "hub", o * 235.0 + Vector3(0, -30.0, 0), o, Vector3.UP)
		_soft(_radial(a, 235.0, r1, -30.0, 52.0, 34.0, "hull"), {"beam": 0.35, "sq": 4.0})
		_soft(_radial(a, 235.0, r1, -12.0, 60.0, 22.0, "paint"), {"beam": 0.0, "sq": 2.3})
		_radial(a, 250.0, r1 - 10.0, -32.0, 53.0, 4.0, "lights")
		var n := int((r1 - 265.0) / 30.0)
		for sd in [-1.0, 1.0]:
			_columns(o * 262.0 + tan * sd * 29.0 + Vector3(0, -47.0, 0), o * 30.0, n, 3.2, 34.0)
		_soft(_radial(a + PI * 0.25, 170.0, r1, -40.0, 16.0, 14.0, "dark"), {"beam": 1.2, "sq": 2.0, "sag": 26.0})
	return [R + W * 0.5, -H * 0.5 + 12.0]


## Sparta's: a fortress - a round wall of cream and crimson armour plates, swelling, iron in their joints, a round shield
## of a bastion at each eighth (the lambda on it, a gun turret), gold spear tips out from four of them; in the middle
## the keep, the great domed shield its roof (since 2026-12-23 curved: its shields round, as on its reference sheet).
func _sparta(rng: RandomNumberGenerator) -> Array:
	var R := rng.randf_range(820.0, 880.0) * _k("ring_radius")      # (the wall's sides this far out)
	var W := 130.0 * _k("ring_width")
	var H := 100.0 * _k("ring_height")
	var nw := _segs(8)
	var Rv := R / cos(PI / nw)
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in nw * 5:   # (its armour: plates end to end, cream and crimson in turn)
		var a := TAU * (i + 0.5) / (nw * 5)
		var pl := Rv * TAU / (nw * 5)
		_soft(_arc(a, Rv, 0.0, Vector3(pl, H, W), "paint" if i % 2 == 0 else "hull"), {"run": "ring", "sq": 3.0, "swell": 0.03, "seam": EmpireKit.IRON})
		for sd: float in [-1.0, 1.0]:
			_soft(_arc(a, Rv + sd * (W * 0.5 + 0.4), -8.0, Vector3(pl * 0.62, 5.0, 1.5), "lights"), {"on": "ring"})
		_frieze(a, Rv + W * 0.5 + 0.8, 22.0, pl * 0.42, 7.0, 6)
		_lay_on("ring")
	for i in nw:
		# (a bastion at the corner, the lambda on its roof, a turret; a spear tip from every other)
		var av := TAU * i / nw
		var o := _out(av)
		_part("towers#%d" % i, "ring", o * Rv + Vector3(0, -H * 0.5, 0), Vector3.UP, o)
		_soft(_piece(_pc(100.0, 86.0, H + 70.0, 28), "paint", o * Rv + Vector3(0, 10.0, 0)), {"vase": "bastion%d" % i, "belly": 0.14})
		_soft(_piece(_pc(122.0, 122.0, 16.0, 28), "hull", o * Rv + Vector3(0, H * 0.5 + 53.0, 0)), {"vase": "bastion%d" % i, "belly": 0.02})
		_soft(_piece(_pc(108.0, 108.0, 5.0, 28), "trim", o * Rv + Vector3(0, H * 0.5 + 62.0, 0)), {"drum": 0.0})
		_roundel(o * Rv + Vector3(0, H * 0.5 + 64.6, 0), 100.0, false, 20.0)
		_dress.boxat(Vector3(30.0, 14.0, 30.0), o * (Rv + 96.0) + Vector3(0, H * 0.5 + 30.0, 0), EmpireKit.IRON, -av)
		for q in [-8.0, 0.0, 8.0]:
			var mz: Vector3 = o * (Rv + 108.0) + o.cross(Vector3.UP) * q + Vector3(0, H * 0.5 + 30.0, 0)
			_dress.cyl(mz, mz + o * 70.0, 2.4, 2.0, EmpireKit.IRON, 6)
		if i % 2 == 0:
			_spike(o * (Rv + 116.0), o, 260.0, 26.0, "trim")
	# The keep.
	_at("hub")
	_tiers([[-420.0, 40.0, 30.0, 150.0, "dark"], [-320.0, 180.0, 80.0, 150.0, "paint"], [-200.0, 230.0, 70.0, 200.0, "dark"],
		[0.0, 236.0, 150.0, 250.0, "paint"], [81.0, 268.0, 12.0, 268.0, "hull", false], [89.5, 250.0, 5.0, 250.0, "trim", false]], 36, 0.09)
	_soft(_piece(_pc(276.0, 276.0, 20.0, 36), "hull", Vector3(0, -40.0, 0)), {"drum": 0.01})
	_roundel(Vector3(0, 92.4, 0), 232.0, false, 46.0)
	_roundel(Vector3(0, -435.5, 0), 34.0, true)
	for k in 4:
		var o := _out(TAU * (k + 0.5) / 4.0)
		_part("masts#%d" % k, "hub", o * 262.0 + Vector3(0, 45.0, 0), Vector3.UP, o)
		_soft(_piece(_pc(15.0, 24.0, 150.0, 16), "dark", o * 268.0 + Vector3(0, 110.0, 0)), {"drum": 0.1})
		_piece(_ps(9.0), "glow", o * 268.0 + Vector3(0, 192.0, 0))
	_part("keel", "hub", Vector3(0, -435.0, 0), Vector3.DOWN, Vector3.BACK)
	_piece(_pc(4.0, 34.0, 220.0, 8), "dark", Vector3(0, -545.0, 0))
	for k in _spokes(4):
		var a := TAU * k / float(_spokes(4))
		_part("spokes#%d" % k, "hub", _out(a) * 240.0, _out(a), Vector3.UP)
		_soft(_radial(a, 240.0, Rv - 90.0, 0.0, 72.0, 52.0, "dark"), {"beam": 0.5, "sq": 3.0})
		_soft(_radial(a, 250.0, Rv - 100.0, 22.0, 54.0, 20.0, "paint"), {"beam": 0.3, "sq": 2.6})
		_radial(a, 260.0, Rv - 110.0, 4.0, 73.0, 4.0, "lights")
		_soft(_radial(a + PI * 0.25, 240.0, Rv - 90.0, -20.0, 24.0, 20.0, "dark"), {"beam": 1.0, "sq": 2.0, "sag": 24.0})
	return [Rv + 124.0, -H * 0.5 + 12.0]   # (the platforms out from the bastions' faces - they stand where the platforms do)


## Mycenae's: a citadel - a wall of great uneven blocks of stone, red bands
## and gold studs on it, rosettes along it; in the middle a tholos, the
## corbelled dome of the old tombs, gold on its crown; gold shields on the
## stone arms out to the wall.
func _mycenae(rng: RandomNumberGenerator) -> Array:
	var R := rng.randf_range(830.0, 890.0) * _k("ring_radius")
	var W := 120.0 * _k("ring_width")
	var hk := _k("ring_height")
	var segs := _segs(24)
	var sl := R * TAU / segs
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		var h := rng.randf_range(84.0, 132.0) * hk
		var w := W + rng.randf_range(-8.0, 26.0)
		_soft(_arc(a, R, -5.0, Vector3(sl, 70.0 * hk, W * 0.78), "dark"), {"run": "ring", "sq": 2.6, "seg": 10})
		var stone := "stone%d" % i   # (each block its own boulder, dressed round by the sea and the years)
		_soft(_arc(a, R + (w - W) * 0.25, h * 0.5 - 50.0, Vector3(sl * 0.97, h, w), "hull"), {"run": stone, "sq": 3.4, "round": 0.34})
		var ro := R + (w - W) * 0.25 + w * 0.5
		if i % 3 == 1:
			_soft(_arc(a, ro + 0.6, 10.0, Vector3(sl * 0.7, 12.0, 2.0), "paint"), {"on": stone})
			for q in [-1.0, 0.0, 1.0]:
				_soft(_arc(a, ro + 1.0, 10.0, Vector3(9.0, 9.0, 9.0), "trim", q * sl * 0.24), {"pill": 2.0, "ends": 0.4, "seg": 8})
		elif i % 3 == 0:
			_frieze(a, ro + 0.8, 8.0, sl * 0.36, 9.0, 8)
			_lay_on(stone)
		for q in [-1.0, 1.0]:
			_soft(_arc(a, ro + 0.4, -20.0, Vector3(9.0, 12.0, 1.5), "lights", q * sl * 0.22), {"on": stone})
			_soft(_arc(a, R - W * 0.5, -18.0, Vector3(sl * 0.26, 5.0, 1.5), "lights", q * sl * 0.18), {"on": stone})
	# The tholos.
	_at("hub")
	_tiers([[-460.0, 40.0, 30.0, 140.0, "dark"], [-360.0, 170.0, 80.0, 140.0, "hull"], [-240.0, 250.0, 60.0, 180.0, "dark"],
		[-130.0, 200.0, 100.0, 200.0, "hull"], [-40.0, 300.0, 80.0, 300.0, "hull"]])
	var top := _dome(0.0, 292.0, 10, "hull", 0.93)
	var on_dome := str(get_meta("dome_id"))
	for q: Array in [[62.0, 9.0, "paint"], [120.0, 5.0, "trim"], [168.0, 9.0, "paint"], [212.0, 7.0, "trim"], [246.0, 6.0, "trim"]]:   # (its courses, banded red and gold)
		_soft(_piece(_pc(292.0, 292.0, q[1], 40), q[2], Vector3(0, q[0], 0)), {"band": on_dome}).name = "drawn"
	_part("spire", "hub", Vector3(0, top, 0), Vector3.UP, Vector3.BACK)
	_piece(_pc(8.0, 30.0, 70.0, 12), "trim", Vector3(0, top + 35.0, 0))
	_piece(_ps(9.0), "glow", Vector3(0, top + 80.0, 0)).name = "Beacon"
	_at("hub")
	_roundel(Vector3(0, -475.5, 0), 34.0, true)
	_part("keel", "hub", Vector3(0, -475.0, 0), Vector3.DOWN, Vector3.BACK)
	_piece(_pc(4.0, 34.0, 200.0, 12), "dark", Vector3(0, -575.0, 0))
	for k in _spokes(4):
		var a := TAU * k / float(_spokes(4))
		var o := _out(a)
		var r1 := R - W * 0.5
		_part("spokes#%d" % k, "hub", o * 290.0 + Vector3(0, -12.0, 0), o, Vector3.UP)
		_soft(_radial(a, 280.0, r1, -12.0, 92.0, 62.0, "hull"), {"beam": 0.45, "sq": 3.4})
		_radial(a, 300.0, r1 - 10.0, -14.0, 93.0, 4.0, "lights")
		for q in 3:   # (gold bands across it, a gold shield on it: the rosette)
			var rr := lerpf(330.0, r1 - 40.0, q / 2.0)
			_soft(_radial(a, rr - 5.0, rr + 5.0, -12.0, 98.0, 68.0, "trim"), {"beam": 0.0, "sq": 3.4})
		var mid := o * ((290.0 + r1) * 0.5)
		_soft(_piece(_pc(76.0, 72.0, 12.0, 28), "trim", mid + Vector3(0, 24.0, 0)), {"drum": 0.02})
		_roundel(mid + Vector3(0, 30.2, 0), 68.0, false, 14.0)
		_soft(_radial(a + PI * 0.25, 280.0, r1, -30.0, 30.0, 26.0, "dark"), {"beam": 0.9, "sq": 2.0, "sag": 30.0})
	for k in 8:   # (great boar's tusks round the wall, in pairs at the arms, gold at their roots - from its reference sheet)
		var sg := -1.0 if k % 2 == 0 else 1.0
		var ta := TAU * (k / 2) / 4.0 + sg * 0.13
		var to := _out(ta)
		var tt := to.cross(Vector3.UP) * -sg
		var foot := to * (R + W * 0.36) + Vector3(0, 4.0, 0)
		_part("towers#%d" % k, "ring", foot, to, Vector3.UP)
		var pts: Array = []
		for q in 9:
			var th := lerpf(0.0, 2.1, q / 8.0)
			pts.append(foot + to * 190.0 * sin(th) + tt * 150.0 * (1.0 - cos(th)) * -1.0 + Vector3(0, 60.0 * sin(th * 0.5), 0))
		_sweep("tusk%d" % k, range(8).map(func(q: int) -> String: return "trim" if q == 0 else "ivory"), pts, range(9).map(func(q: int) -> Vector2: return Vector2.ONE * lerpf(27.0, 3.0, pow(q / 8.0, 1.3))), Vector3.UP, 2.0, {"seg": 12, "round": 0.2})
	return [R + W * 0.5, -38.0]


## Ionia's: an armillary - a slim marble ring inlaid with lapis, a second
## ring within, a lapis dome in the middle with gold rings turned round it,
## arms out to the great ring ending in Ionic volutes, lapis panels between.
func _ionia(rng: RandomNumberGenerator) -> Array:
	var R := rng.randf_range(840.0, 900.0) * _k("ring_radius")
	var W := 74.0 * _k("ring_width")
	var H := 52.0 * _k("ring_height")
	var segs := _segs(40)
	var sl := R * TAU / segs
	_part("ring#outer", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		_soft(_arc(a, R, 0.0, Vector3(sl, H, W), "hull"), {"run": "ring", "sq": 2.6})
		_soft(_arc(a, R, H * 0.5 - 4.0, Vector3(sl, 14.0, W * 0.5), "paint"), {"run": "inlay", "sq": 2.4, "seg": 10})
		for side in [-1.0, 1.0]:
			_soft(_arc(a, R + side * W * 0.27, H * 0.5 - 2.5, Vector3(sl, 5.0, 5.0), "trim"), {"run": "edge%d" % int(side), "sq": 2.0, "seg": 6})
			_soft(_arc(a, R + side * (W * 0.5 + 0.4), -8.0, Vector3(sl * 0.84, 4.0, 1.5), "lights"), {"on": "ring"})
		if i % 2 == 0:
			_frieze(a, R + W * 0.5 + 0.8, 7.0, sl * 0.5, 7.0, 8)
			_lay_on("ring")
	var r2 := R * 0.6
	var segs2 := _segs(32)
	var sl2 := r2 * TAU / segs2
	_part("ring#inner", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in segs2:
		var a := TAU * (i + 0.5) / segs2
		_soft(_arc(a, r2, 0.0, Vector3(sl2, 24.0, 30.0), "hull"), {"run": "inner", "sq": 2.4, "seg": 12})
		_soft(_arc(a, r2, 9.0, Vector3(sl2, 9.0, 16.0), "paint"), {"run": "inner_inlay", "sq": 2.2, "seg": 8})
		_soft(_arc(a, r2 + 15.4, 0.0, Vector3(sl2 * 0.8, 3.0, 1.2), "lights"), {"on": "inner"})
	# The dome.
	_at("hub")
	_tiers([[-330.0, 30.0, 30.0, 110.0, "dark"], [-250.0, 130.0, 70.0, 110.0, "hull"], [0.0, 172.0, 92.0, 172.0, "hull"],
		[49.0, 180.0, 8.0, 180.0, "trim", false]])
	_dome(-46.0, 168.0, 7, "hull", 0.85, true)
	var top := _dome(53.0, 164.0, 9, "paint", 0.94)
	_part("spire", "hub", Vector3(0, top, 0), Vector3.UP, Vector3.BACK)
	_piece(_pc(4.0, 22.0, 110.0, 12), "trim", Vector3(0, top + 55.0, 0))
	_piece(_ps(9.0), "glow", Vector3(0, top + 118.0, 0)).name = "Beacon"
	_at("hub")
	_roundel(Vector3(0, -345.5, 0), 26.0, true)
	_part("keel", "hub", Vector3(0, -345.0, 0), Vector3.DOWN, Vector3.BACK)
	_piece(_pc(3.0, 26.0, 180.0, 12), "trim", Vector3(0, -435.0, 0))
	_at("hub")
	for k in 3:   # (the armillary's rings, gold, each turned its own way)
		var bs := Basis(Vector3(1, 0, 0.3 * k).normalized(), 0.5 + 0.55 * k) * Basis(Vector3.UP, k * 1.1)
		var hoop := _parts.size()
		_sweep("hoop%d" % k, "trim", range(33).map(func(j: int) -> Vector3: return bs * (_out(TAU * j / 32.0) * (300.0 + 26.0 * k))),
			range(33).map(func(_j: int) -> Vector2: return Vector2(6.5, 5.0)), bs.y, 2.6, {"seg": 8})
		for q in range(hoop, _parts.size()):
			_parts[q].name = "drawn"
	# The arms, their volutes over the ring; lapis panels between them.
	var na := _spokes(4)
	for k in na:
		var a := TAU * k / float(na)
		var o := _out(a)
		var tan := o.cross(Vector3.UP)
		_part("spokes#%d" % k, "hub", o * 172.0, o, Vector3.UP)
		_soft(_radial(a, 160.0, R + W * 0.5 + 30.0, 0.0, 54.0, 38.0, "hull"), {"beam": 0.6, "sq": 3.0})
		_soft(_radial(a, 180.0, R + W * 0.5 + 20.0, 16.0, 30.0, 11.0, "paint"), {"beam": 0.0, "sq": 2.4})
		_radial(a, 190.0, R - W * 0.5, 4.0, 55.0, 3.0, "lights")
		var cap := R + W * 0.5 + 66.0
		_soft(_arc(a, cap, 26.0, Vector3(300.0, 22.0, 76.0), "hull"), {"beam": 0.35, "sq": 3.0, "sag": 13.0})   # (the capital sags between its volutes)
		_soft(_arc(a, cap, 38.5, Vector3(304.0, 6.0, 82.0), "trim"), {"beam": 0.0, "sq": 2.6, "sag": 11.0})
		for sd in [-1.0, 1.0]:
			var vc: Vector3 = o * cap + tan * sd * 138.0 + Vector3(0, -14.0, 0)
			var v := _soft(_piece(_pc(50.0, 50.0, 78.0, 28), "hull", vc), {"drum": -0.12})
			v.basis = Basis(tan, o, tan.cross(o))
			for fs in [-1.0, 1.0]:
				_dress.disc(vc + o * fs * 39.6, o * fs, Vector3.UP, 46.0, EmpireKit.GOLD, 24)
				_dress.disc(vc + o * fs * 40.2, o * fs, Vector3.UP, 34.0, EmpireKit.MAIN, 24)
				_dress.disc(vc + o * fs * 40.8, o * fs, Vector3.UP, 20.0, EmpireKit.GOLD, 20)
				_dress.disc(vc + o * fs * 41.4, o * fs, Vector3.UP, 9.0, EmpireKit.ACCENT, 16)
	for k in 8:
		var a := TAU * (k + 0.5) / 8.0
		_part("spokes#%d" % (na + k), "hub", _out(a) * 172.0, _out(a), Vector3.UP)
		_soft(_radial(a, 160.0, R - W * 0.5, 0.0, 12.0, 12.0, "dark"), {"beam": 1.6, "sq": 2.0, "sag": 18.0})
	for k in 4:   # (four crescent blades of lapis swept from the inner ring to the great one, edged in gold - its reference sheet's)
		_part("spokes#%d" % (na + 8 + k), "hub", _out(TAU * (k + 0.16) / 4.0) * r2, _out(TAU * (k + 0.16) / 4.0), Vector3.UP)
		var pts: Array = []
		var rs: Array = []
		for q in 10:
			var t := q / 9.0
			pts.append(_out(TAU * (k + 0.12 + 0.17 * t) / 4.0 + 0.42 * t * t) * lerpf(r2 + 8.0, R - W * 0.5 + 8.0, pow(t, 0.8)) + Vector3(0, 8.0 + 34.0 * sin(PI * t), 0))
			rs.append(Vector2(6.0 + 52.0 * pow(sin(PI * clampf(t * 0.92 + 0.08, 0.0, 1.0)), 0.8), 5.0))
		_sweep("blade%d" % k, "paint", pts, rs, Vector3.UP, 2.2, {"seg": 12})
		for sd: float in [-1.0, 1.0]:
			var rim: Array = []
			for q in 10:
				var al: Vector3 = ((pts[mini(q + 1, 9)] as Vector3) - pts[maxi(q - 1, 0)]).normalized()
				rim.append((pts[q] as Vector3) + Vector3.UP.cross(al).normalized() * sd * (rs[q] as Vector2).x)
			_sweep("bladerim%d_%d" % [k, int(sd)], "trim", rim, range(10).map(func(_q: int) -> Vector2: return Vector2(3.4, 4.2)), Vector3.UP, 2.0, {"seg": 6})
	_ring_id = "ring#outer"
	return [R + W * 0.5, -H * 0.5 + 12.0]


## The Cyclades': a spiral - two arms of white marble winding out from a
## smooth dome to a slim ring, a lamp's line along them; on the dome an idol,
## tall and plain, its arms folded; spirals in terracotta on drums on the ring.
func _cyclades(rng: RandomNumberGenerator) -> Array:
	var R := rng.randf_range(830.0, 890.0) * _k("ring_radius")
	var W := 80.0 * _k("ring_width")
	var H := 52.0 * _k("ring_height")
	var segs := _segs(36)
	var sl := R * TAU / segs
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		_soft(_arc(a, R, 0.0, Vector3(sl, H, W), "hull"), {"run": "ring", "sq": 2.3})
		_soft(_arc(a, R + W * 0.5 + 0.5, 12.0, Vector3(sl * 1.0, 4.0, 1.5), "paint2"), {"on": "ring"})
		for side in [-1.0, 1.0]:
			_soft(_arc(a, R + side * (W * 0.5 + 0.4), -9.0, Vector3(sl * 0.6, 4.0, 1.5), "lights"), {"on": "ring"})
		if i % 6 == 0:
			_soft(_arc(a, R, H * 0.5 - 4.0, Vector3(sl * 0.9, 12.0, W * 0.5), "paint"), {"pill": 2.4, "seg": 10})
		if i % 3 == 1:
			_frieze(a, R + W * 0.5 + 0.8, 1.0, sl * 0.48, 8.0, 6)
			_lay_on("ring")
	for k in 4:
		var o := _out(TAU * k / 4.0)
		_part("towers#%d" % k, "ring", o * R + Vector3(0, H * 0.5, 0), Vector3.UP, o)
		_soft(_piece(_pc(76.0, 58.0, 30.0, 28), "hull", o * R + Vector3(0, H * 0.5 + 2.0, 0)), {"drum": 0.12})
		_roundel(o * R + Vector3(0, H * 0.5 + 17.2, 0), 68.0, false, 12.0)
	for arm in 2:   # (the spiral's two arms)
		_part("spokes#arm%d" % arm, "hub", _out(arm * PI) * 215.0, _out(arm * PI + 0.2), Vector3.UP)
		var n := 40
		for j in n:
			var t := (j + 0.5) / n
			var ang := arm * PI + t * TAU * 1.15
			var r := lerpf(215.0, R - W * 0.5 - 6.0, t)
			var ds := Vector2(r * TAU * 1.15 / n, (R - W * 0.5 - 221.0) / n)
			var bx := _arc(ang, r, 0.0, Vector3(ds.length() * 1.2, lerpf(60.0, 36.0, t), lerpf(84.0, 46.0, t)), "hull")
			_soft(bx, {"run": "arm%d" % arm, "sq": 2.2, "round": 0.7, "seg": 12})
			bx.rotation.y += atan2(ds.y, ds.x)
			var lp := _arc(ang, r, lerpf(60.0, 36.0, t) * 0.5 - 0.6, Vector3(ds.length() * 1.2, 4.0, 8.0), "lights")
			_soft(lp, {"run": "lamp%d" % arm, "sq": 2.0, "seg": 6})
			lp.rotation.y += atan2(ds.y, ds.x)
	# The dome, the idol on it; a bowl under it.
	_at("hub")
	_tiers([[-14.0, 222.0, 60.0, 222.0, "hull"]])
	var top := _dome(16.0, 214.0, 10, "hull", 0.8)
	var on_dome := str(get_meta("dome_id"))
	_part("keel", "hub", Vector3(0, -44.0, 0), Vector3.DOWN, Vector3.BACK)
	_dome(-44.0, 214.0, 8, "hull", 0.9, true)
	_part("spire", "hub", Vector3(0, top, 0), Vector3.UP, Vector3.BACK)
	for q: float in [-1.0, 1.0]:   # (the idol: its legs, its body broad at the shoulders, its arms folded, its long face tipped back)
		_sweep("leg%d" % int(q), "hull", [Vector3(q * 12.0, top - 16.0, 0), Vector3(q * 13.0, top + 30.0, 3.0), Vector3(q * 13.0, top + 76.0, 0)], [Vector2(10, 9), Vector2(12, 11), Vector2(15, 13)], Vector3.BACK, 2.0)
	_sweep("body", "hull", [Vector3(0, top + 58.0, 0), Vector3(0, top + 84.0, 0), Vector3(0, top + 116.0, 1.0), Vector3(0, top + 150.0, 1.0), Vector3(0, top + 180.0, 0), Vector3(0, top + 198.0, 0), Vector3(0, top + 212.0, 1.0), Vector3(0, top + 226.0, 2.0)],
		[Vector2(22, 13), Vector2(29, 16), Vector2(25, 14), Vector2(38, 16), Vector2(46, 15), Vector2(24, 13), Vector2(12, 11), Vector2(11, 10)], Vector3.BACK, 2.4, {"seg": 14, "round": 0.2})
	for q: float in [-1.0, 1.0]:
		_sweep("fold%d" % int(q), "hull", [Vector3(q * 45.0, top + 182.0, 0), Vector3(q * 49.0, top + 160.0, 4.0), Vector3(q * 40.0, top + 143.0 + q * 5.0, 12.0), Vector3(q * 12.0, top + 142.0 + q * 6.0, 17.0), Vector3(-q * 20.0, top + 144.0 + q * 6.0, 16.0)],
			[Vector2(9, 8), Vector2(9, 8), Vector2(8, 7), Vector2(7, 6), Vector2(5, 5)], Vector3.BACK, 2.0)
	_sweep("face", "hull", [Vector3(0, top + 216.0, 8.0), Vector3(0, top + 230.0, 5.0), Vector3(0, top + 254.0, 0.0), Vector3(0, top + 278.0, -6.0), Vector3(0, top + 290.0, -10.0)],
		[Vector2(12, 8), Vector2(22, 12), Vector2(28, 14), Vector2(27, 12), Vector2(16, 6)], Vector3.BACK, 2.3, {"seg": 14, "round": 0.4})
	_soft(_piece(_pc(1.5, 6.0, 34.0, 8), "hull", Vector3(0, top + 256.0, 14.0)), {"horn": 0.0})
	_soft(_piece(_pc(214.0, 214.0, 5.0, 32), "paint2", Vector3(0, 52.0, 0)), {"band": on_dome}).name = "drawn"
	_piece(_ps(8.0), "glow", Vector3(0, top + 296.0, 12.0)).name = "Beacon"
	var ns := _spokes(4)
	for k in ns:
		var a := TAU * (k + 0.5) / float(ns)
		_part("spokes#%d" % k, "hub", _out(a) * 214.0 + Vector3(0, -14.0, 0), _out(a), Vector3.UP)
		_soft(_radial(a, 200.0, R - W * 0.5, -14.0, 18.0, 14.0, "dark"), {"beam": 1.4, "sq": 2.0, "sag": 40.0})
	return [R + W * 0.5, -H * 0.5 + 12.0]


## The Sea Peoples': a den - a broken ring of dark iron, bone spikes out of it
## and up, red plates, the skull's banners hung under it, teeth along it; in
## the middle a crooked stack, the skull on its roof, masts and red flags.
func _pirates(rng: RandomNumberGenerator) -> Array:
	var R := rng.randf_range(820.0, 880.0) * _k("ring_radius")
	var W := 110.0 * _k("ring_width")
	var hk := _k("ring_height")
	var segs := _segs(28)
	var sl := R * TAU / segs
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	var nt := 0
	for i in segs:
		_at("ring")
		var a := TAU * (i + 0.5) / segs
		var near_pad := absf(fposmod(a - PI * 0.25, PI * 0.5) - 0.0) < 0.3 or absf(fposmod(a - PI * 0.25, PI * 0.5) - PI * 0.5) < 0.3
		if not near_pad and rng.randf() < 0.14:
			continue   # (a gap: the ring's broken)
		var h := rng.randf_range(66.0, 112.0) * hk
		var off := 0.0 if near_pad else rng.randf_range(-14.0, 14.0)
		var o := _out(a)
		_arc(a, R + off, 0.0, Vector3(sl * rng.randf_range(0.96, 1.04), h, W + (0.0 if near_pad else rng.randf_range(-12.0, 16.0))), "hull").set_meta("soft", {"run": "ring", "sq": 2.7, "swell": 0.05, "seam": EmpireKit.IRON, "round": 0.55})   # (its plates, uneven, warped into one another)
		var ro := R + off + W * 0.5
		if i % 3 == 0:
			_soft(_arc(a, ro + 2.0, 4.0, Vector3(sl * 0.7, h * 0.6, 5.0), "paint"), {"on": "ring", "lift": 2.5})
		if i % 2 == 0 and not near_pad:
			_part("towers#%d" % nt, "ring", o * (ro + 4.0), o, Vector3.UP)
			nt += 1
			_spike(o * (ro + 4.0), (o + Vector3(0, rng.randf_range(-0.2, 0.3), 0)).normalized(), rng.randf_range(110.0, 230.0), 17.0, "paint2", 0.42 if i % 4 == 0 else 0.3, Vector3.UP if i % 4 == 0 else o.cross(Vector3.UP))
			_at("ring")
		if i % 3 == 1:
			_part("towers#%d" % nt, "ring", o * (R + off) + Vector3(0, h * 0.5, 0), Vector3.UP, o)
			nt += 1
			_spike(o * (R + off) + Vector3(0, h * 0.5, 0), (Vector3.UP + o * rng.randf_range(-0.3, 0.3)).normalized(), rng.randf_range(60.0, 130.0), 12.0, "paint2", 0.4, o)
			_at("ring")
		if i % 2 == 1:
			_frieze(a, ro + 0.9, -h * 0.5 + 24.0, sl * 0.4, 9.0, 12)
			_lay_on("ring")
		if i % 4 == 2 and not near_pad:
			_banner(o * (ro + 3.0) - Vector3(0, h * 0.5, 0), o, 15.0, 80.0)
		_soft(_arc(a, ro + 0.4, 18.0, Vector3(sl * 0.3, 5.0, 1.5), "lights", sl * 0.15), {"on": "ring", "lift": 3.0})
		_soft(_arc(a, R + off - W * 0.5 - 0.4, 0.0, Vector3(sl * 0.4, 5.0, 1.5), "lights"), {"on": "ring"})
	# The stack in the middle.
	_at("hub")
	_tiers([[-420.0, 30.0, 40.0, 130.0, "dark"], [-320.0, 190.0, 90.0, 120.0, "hull"], [-210.0, 150.0, 70.0, 230.0, "dark"],
		[-70.0, 250.0, 160.0, 210.0, "hull"], [30.0, 215.0, 40.0, 262.0, "paint"], [70.0, 200.0, 36.0, 200.0, "dark", false]], 28, 0.12)
	_roundel(Vector3(0, 88.6, 0), 184.0, false, 30.0)
	for k in 9:   # (ribs of bone round the stack, closing over it like a jaw)
		var o := _out(TAU * k / 9.0 + 0.2)
		var pts: Array = []
		for q in 8:
			var th := lerpf(-1.15, 1.0, q / 7.0)
			pts.append(o * (92.0 + 200.0 * cos(th)) + Vector3(0, -80.0 + 235.0 * sin(th), 0))
		_sweep("rib%d" % k, "paint2", pts, range(8).map(func(q: int) -> Vector2: return Vector2(1.0, 1.15) * lerpf(13.0, 4.0, absf(q - 3.0) / 4.0)), o, 2.0)
	for k in 7:   # (spikes hanging under it)
		var o := _out(TAU * k / 7.0 + 0.4)
		_part("keel#%d" % k, "hub", o * 120.0 + Vector3(0, -440.0, 0), (Vector3.DOWN + o * 0.35).normalized(), o)
		_spike(o * 120.0 + Vector3(0, -440.0, 0), (Vector3.DOWN + o * 0.35).normalized(), rng.randf_range(140.0, 260.0), 22.0, "paint2", -0.3, o)
	for k in 3:   # (masts, crooked, a red flag on each)
		var o := _out(TAU * k / 3.0 + 0.9)
		var foot := o * 215.0 + Vector3(0, 80.0, 0)
		var up := (Vector3.UP + o * 0.18).normalized()
		_part("masts#%d" % k, "hub", foot, up, o)
		_spike(foot, up, 330.0, 7.0, "dark")
		_banner(foot + up * 300.0, o.cross(Vector3.UP), 26.0, 110.0)
		_piece(_ps(6.0), "glow", foot + up * 334.0)
	var n4 := _spokes(4)
	for k in n4:
		var a := TAU * (k + 0.5) / float(n4) + rng.randf_range(-0.03, 0.03)
		var y := rng.randf_range(-24.0, 6.0)
		_part("spokes#%d" % k, "hub", _out(a) * 205.0 + Vector3(0, y, 0), _out(a), Vector3.UP)
		_soft(_radial(a, 190.0, R - W * 0.45, y, 30.0, 26.0, "dark"), {"beam": 1.0, "sq": 2.2, "sag": 34.0})
	for k in 3:
		var a := TAU * k / 3.0 + rng.randf_range(0.0, 0.5)
		var y := rng.randf_range(-10.0, 20.0)
		_part("spokes#%d" % (n4 + k), "hub", _out(a) * 205.0 + Vector3(0, y, 0), _out(a), Vector3.UP)
		_soft(_radial(a, 190.0, R - W * 0.45, y, 14.0, 12.0, "dark"), {"beam": 1.2, "sq": 2.0, "sag": -30.0})
	return [R + W * 0.5, -30.0]


## The independents': a plain tower of stacked drums with a mast and a beacon,
## a ring of segments on spokes, solar wings off the tower.
func _plain(rng: RandomNumberGenerator) -> Array:
	var core_r := rng.randf_range(120.0, 170.0)
	var y := -560.0
	var k := 0
	while y < 600.0:
		var h := rng.randf_range(90.0, 220.0)
		var r := core_r * (1.0 if k % 2 == 0 else rng.randf_range(0.7, 1.25))
		_soft(_piece(_pc(r, r, h - 14.0, 28), "hull" if k % 3 else "paint", Vector3(0, y + h * 0.5, 0)), {"vase": "core", "belly": 0.12})
		_soft(_piece(_pc(r * 1.04, r * 1.04, 6.0, 28), "lights", Vector3(0, y + h * 0.5, 0)), {"band": "core"})   # (a band of windows)
		y += h
		k += 1
	_part("spire", "hub", Vector3(0, y, 0), Vector3.UP, Vector3.BACK)
	_soft(_piece(_pc(core_r * 0.3, core_r * 0.6, 140.0, 16), "dark", Vector3(0, y + 63.0, 0)), {"drum": -0.15})
	_piece(_pc(4.0, 4.0, 260.0, 6), "dark", Vector3(0, y + 270.0, 0))
	_piece(_ps(12.0), "glow", Vector3(0, y + 405.0, 0)).name = "Beacon"
	_at("hub")
	_roundel(Vector3(0, y + 0.6, 0), core_r * 0.5)
	var ring_r := rng.randf_range(800.0, 900.0) * _k("ring_radius")
	var segs := _segs(36)
	var sl := ring_r * TAU / segs
	var wk := _k("ring_width")
	var hk := _k("ring_height")
	_part("ring", "hub", Vector3.ZERO, Vector3.UP, Vector3.BACK)
	for i in segs:
		var a := TAU * (i + 0.5) / segs
		var painted := i % 4 == 0   # (a touch bigger than its plain neighbours: their faces never meet in one plane)
		var fat := 1.18 if painted else 1.0   # (modules, round and swelling, the painted ones fuller; iron collars between)
		_soft(_arc(a, ring_r, 0.0, Vector3(sl, 74.0 * hk * fat, 90.0 * wk * fat), "paint" if painted else "hull"), {"run": "ring", "sq": 2.4, "swell": 0.07, "seam": EmpireKit.IRON})
		_soft(_arc(a, ring_r + 46.0 * wk, 0.4, Vector3(sl * 0.66, 8.0, 2.0), "lights"), {"on": "ring"})
		if i % 6 == 3:
			_frieze(a, ring_r + 46.2 * wk, 18.0, sl * 0.4, 6.0, 6)
			_lay_on("ring")
	var ns := _spokes(4)
	for i in ns:
		_part("spokes#%d" % i, "hub", _out(TAU * i / float(ns)) * core_r * 0.7, _out(TAU * i / float(ns)), Vector3.UP)
		_soft(_radial(TAU * i / float(ns), core_r * 0.7, ring_r - 40.0 * wk, 0.0, 30.0, 26.0, "dark"), {"beam": 1.1, "sq": 2.2})
	for sd in [-1.0, 1.0]:   # (solar wings)
		_part("towers#%d" % (0 if sd < 0.0 else 1), "hub", Vector3(0, 420.0, sd * core_r), Vector3(0, 0, sd), Vector3.UP)
		var wing := _soft(_piece(_pb(Vector3(30, 30, 520)), "dark", Vector3(0, 420.0, sd * (core_r + 240.0))), {"pill": 2.0, "belly": 0.1})
		for q in 3:
			var p := _piece(_pb(Vector3(220, 4, 150)), "paint2", wing.position + Vector3(0, 0, sd * (-150.0 + q * 160.0)))
			p.rotation = Vector3(0, 0, 0.4)
			_soft(p, {"beam": 0.0, "sq": 5.0, "sag": 16.0})   # (a sail of cells, bowed)
	return [ring_r + 45.0 * wk, -35.0 + 12.0]


## An empire's station's parts (boxes, cylinders) as one mesh in its
## look, made on a worker (EmpireKit's faces, each part's zone by its
## material) - one draw for it all; the solids are already taken. Until it's
## done (a frame or two) there's nothing to see.
var _bake_task := -1
var _bake_out: Array = []


func _bake() -> void:
	var zone := {"hull": EmpireKit.MAIN, "paint": EmpireKit.ACCENT, "dark": EmpireKit.IRON, "lights": EmpireKit.LAMP, "glow": EmpireKit.LAMP,
		"trim": EmpireKit.GOLD, "paint2": EmpireKit.ACCENT2, "steel": EmpireKit.STEEL, "ivory": EmpireKit.LEATHER}
	var data: Array = []
	var es: Array = get_meta("ec_sections", [])   # (a palace's cages: a layer a section of its look)
	var sec_of := func(i: int, k: int, tag: String) -> String:
		if es.is_empty() or i < int(es[k]):
			return tag
		for s: Array in es[2]:
			if i - int(es[k]) < int(s[1 + k]):
				return "hub" if s == es[2][0] else "palace#" + str(s[0])
		return tag
	for pi in _parts.size():   # (plain numbers for the worker)
		var p: Part = _parts[pi]
		if p.look == "ghost":
			continue   # (solid, not drawn: a colonnade's, a pyramid's box - the palace's)
		data.append([p.kind, p.size, Transform3D(p.basis, p.position), int(zone.get(p.look, EmpireKit.MAIN)), p.seg, sec_of.call(pi, 0, p.tag), p.phase, p.get_meta("soft", {})])
	var ops: Array = (_dress.ops if _dress else []).duplicate()
	if not es.is_empty():
		for oi in ops.size():
			ops[oi] = [ops[oi][0], ops[oi][1], sec_of.call(oi, 1, str(ops[oi][2]) if (ops[oi] as Array).size() > 2 else "hub")]
	_dress = null
	if _split:   # (Morpheas: each part its own mesh, now - tagged, to pick, shape and snap)
		var by := {}
		FORM.draw(func(id: String) -> EmpireKit.Mesher: return _mesher(by, id), _bake_piece, data, ops)
		for id: String in by:
			var mi := MeshInstance3D.new()
			mi.name = "Body " + id
			mi.mesh = (by[id] as EmpireKit.Mesher).commit()
			mi.material_override = EmpireKit.mat("station", _emp)
			mi.set_meta("asset_part", id)
			mi.set_meta("keep", true)
			add_child(mi)
		if (load("res://scripts/world/ecurve/ec_edited.gd") as GDScript).call("cages"):   # (the ECurve model only for Morpheas - never kept in the game, the user 2026-12-17)
			set_meta("ec_model", SEC.model(name, by.values()))
		return
	var hold := {}   # (EC: the cage's model, for the node's meta "ec_model" - SEC)
	set_meta("ec_hold", hold)
	var sname := name
	var glass_in: Array = _glass.duplicate()
	_bake_task = Jobs.add(func():
		if not glass_in.is_empty():   # (the ports' windows: one mesh - panes a quad - meshed here, not in the loading step's frame)
			var ec: EmpireKit.Mesher = SEC.mesher("glass", true)
			for g in glass_in:
				var c: Vector3 = g[0]
				var bb: Basis = g[1]
				var sz: Vector2 = g[2]
				var r: Vector3 = bb.z * sz.x * 0.5
				var u: Vector3 = (Vector3.UP if bb.y.is_equal_approx(Vector3.UP) else bb.y) * sz.y * 0.5
				SEC.part(ec, str(g[3]))
				ec.panel(c, r, u, EmpireKit.MAIN, bb.x)
			hold["glass"] = ec.arrays()
			hold["glass_ecm"] = SEC.model("Windows", [[ec, {"glass": true}]])
		var m := SEC.mesher("hub")
		var t0 := Time.get_ticks_usec()
		FORM.draw(func(id: String) -> EmpireKit.Mesher:
			SEC.part(m, id)
			return m, _bake_piece, data, ops)
		if m.st != null:   # (none: recorded as cages)
			m.st.index()   # (corners the same in every way joined: a third of them left, the triangles as they were)
		var arr := m.arrays()
		hold["arrays"] = arr
		var bm := ArrayMesh.new()   # (made here too: its corners packed for the graphics card on the worker)
		bm.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		hold["mesh"] = bm
		hold["us"] = Time.get_ticks_usec() - t0
		if SEC.is_rec(m):
			hold["ecm"] = SEC.model(sname, [m])
			hold["stats"] = SEC.stats([m]), false, "station")


## A part's piece into mesher `m`: [kind, size, transform, zone, segments, part, phase].
static func _bake_piece(m: EmpireKit.Mesher, d: Array) -> void:
	var xf: Transform3D = d[2]
	var sz: Vector3 = d[1]
	match int(d[0]):
		0: m.box(sz, xf, d[3])
		1: m.cyl(xf * Vector3(0, -sz.y * 0.5, 0), xf * Vector3(0, sz.y * 0.5, 0), sz.z, sz.x, d[3], d[4], true, d[6] if d.size() > 6 else 0.0)
		_: FORM.ball(m, d)


## Part `id`'s Mesher in `by` (made the first time it's asked for; no part: the hub's).
static func _mesher(by: Dictionary, id: String) -> EmpireKit.Mesher:
	if id == "":
		id = "hub"
	if not by.has(id):
		by[id] = SEC.mesher(id)
	return by[id]


func _bake_poll() -> void:
	if _bake_task < 0 or not Jobs.done(_bake_task):
		return
	Jobs.wait(_bake_task)
	_bake_task = -1
	var hold: Dictionary = get_meta("ec_hold", {})
	if hold.has("ecm"):
		set_meta("ec_model", hold["ecm"])
		set_meta("ec_stats", hold.get("stats", {}))
	set_meta("bake_us", int(hold.get("us", 0)))
	remove_meta("ec_hold")
	if hold.has("glass"):
		var ga := ArrayMesh.new()
		if not (hold["glass"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			ga.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, hold["glass"])
		var gi := MeshInstance3D.new()
		gi.name = "Windows"
		gi.mesh = ga
		gi.set_meta("ec_model", hold["glass_ecm"])
		var gm := EmpireKit.glass().duplicate() as StandardMaterial3D
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED   # (seen from inside the rooms too)
		gi.material_override = gm
		gi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		gi.set_meta("keep", true)
		add_child(gi)
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = hold["mesh"]
	LodKit.later(mi.mesh, [hold["arrays"]], 0, true, mi)   # (its levels of detail, morphing: a far station a fraction of its triangles - LodKit, LodMorph)
	mi.material_override = EmpireKit.mat("station", _emp)
	add_child(mi)
	LodDriver.bind(mi)   # (its levels' slide measured from its box)


func _exit_tree() -> void:
	if _bake_task >= 0:
		Jobs.drop(_bake_task)   # (it writes only into its holder: not waited for)
		_bake_task = -1


## The parts merged into one mesh per material (and per parent: the ring
## turns) - a station of ~250 parts drawn in a dozen draw calls. Kept apart:
## the pads' decks (their lifts move) and each pad's lights (lit for you).
func _merge() -> void:
	var groups := {}
	for parent: Node3D in [self, _ring]:
		for ch in parent.get_children():
			var mi := ch as MeshInstance3D
			if mi == null or mi.has_meta("keep"):
				continue
			var key := "%s|%s|%s" % [parent.get_instance_id(), mi.material_override.get_instance_id(), str(mi.get_meta("group", ""))]
			if not groups.has(key):
				groups[key] = [parent, mi.material_override, SurfaceTool.new(), mi.get_meta("group", "")]
				(groups[key][2] as SurfaceTool).begin(Mesh.PRIMITIVE_TRIANGLES)
			(groups[key][2] as SurfaceTool).append_from(mi.mesh, 0, mi.transform)
			parent.remove_child(mi)
			mi.free()
	for key in groups:
		var g: Array = groups[key]
		var mi := MeshInstance3D.new()
		mi.mesh = (g[2] as SurfaceTool).commit()
		mi.material_override = g[1]
		if _split and str(g[3]).begins_with("pad"):
			mi.set_meta("asset_part", "pads#" + str(g[3]).substr(3))
		(g[0] as Node3D).add_child(mi)
		if str(g[3]) != "":
			for p in pads:
				if "pad%d" % int(p["id"]) == str(g[3]):
					p["glows"] = [mi]
					if (p["deck"] as GeometryInstance3D).visibility_range_end > 0.0:   # (a hall pad's rim: drawn as near as its deck)
						mi.visibility_range_end = (p["deck"] as GeometryInstance3D).visibility_range_end


## The camera's line from `o` along `dir`: where it first meets a part (or INF).
func cam_hit(o: Vector3, dir: Vector3, limit: float) -> float:
	var lo := to_local(o)
	var ld := global_basis.inverse() * dir
	if lo.length() > _bound + limit:
		return INF
	var ring_inv := _ring.transform.affine_inverse()
	var best := INF
	for s in _solids:
		var q: Vector3 = ring_inv * lo if s[0] else lo
		var qd: Vector3 = ring_inv.basis * ld if s[0] else ld
		var c: Vector3 = s[1]
		var r: float = s[2]
		# (a quick sphere test first)
		var tc := (c - q).dot(qd)
		if (q + qd * clampf(tc, 0.0, limit)).distance_squared_to(c) > r * r:
			continue
		var inv: Transform3D = s[3]
		var a := inv * q
		var d: Vector3 = inv.basis * qd
		var h: Vector3 = s[4]
		var t0 := 0.0
		var t1 := minf(limit, best)
		var hit := true
		for k in 3:
			if absf(d[k]) < 1e-8:
				if absf(a[k]) > h[k]:
					hit = false
					break
				continue
			var ta := (-h[k] - a[k]) / d[k]
			var tb := (h[k] - a[k]) / d[k]
			if ta > tb:
				var x := ta
				ta = tb
				tb = x
			t0 = maxf(t0, ta)
			t1 = minf(t1, tb)
			if t0 > t1:
				hit = false
				break
		if hit and t0 > 0.0:
			best = t0
	return best


func _collect_solids() -> void:
	for p: Part in _parts:
		if p.look == "glow" or p.look == "lights" or p.kind == 2 or p.name == "drawn":
			continue
		var r := maxf(p.size.x, p.size.z)
		var half := p.size * 0.5 if p.kind == 0 else Vector3(r, p.size.y * 0.5, r)
		var xf := Transform3D(p.basis, p.position)
		var inv := xf.affine_inverse()
		if p.kind == 0 and str((p.get_meta("soft", {}) as Dictionary).get("run", "")) == "ring" and minf(half.y, half.z) > 30.0:
			var ch := minf(half.y, half.z) * 0.46   # (a big ring's section is drawn rounded: two crossed boxes, its corners as open as they look)
			for h2: Vector3 in [half - Vector3(0, ch, 0), half - Vector3(0, 0, ch)]:
				_solids.append([false, xf.origin, h2.length(), inv, h2, false, xf.basis])
		else:
			_solids.append([false, xf.origin, half.length(), inv, half, p.kind == 1, xf.basis])
		_bound = maxf(_bound, xf.origin.length() + half.length())
	for pd in pads:   # (the pads' decks)
		var deck := pd["deck"] as MeshInstance3D
		var half := deck.mesh.get_aabb().size * 0.5   # (a BoxMesh or a box cage: SEC)
		var xf := deck.transform
		_solids.append([false, xf.origin, half.length(), xf.affine_inverse(), half, false, xf.basis])
		_bound = maxf(_bound, xf.origin.length() + half.length())


## How far to move a ball (at `p`, radius `r`, in the world) to get it out of
## the station's parts: the sum of the pushes (zero when clear).
func push_out(p: Vector3, r: float) -> Vector3:
	var lp := to_local(p)
	if lp.length() > _bound + r:
		return Vector3.ZERO
	var rp := _ring.transform.affine_inverse() * lp
	var total := Vector3.ZERO
	for s in _solids:
		var q: Vector3 = rp if s[0] else lp
		var lim: float = float(s[2]) + r
		if q.distance_squared_to(s[1]) > lim * lim:
			continue
		var l: Vector3 = s[3] * q
		var h: Vector3 = s[4]
		var push := Vector3.ZERO
		if s[5]:
			var rad := Vector2(l.x, l.z)
			var rl := rad.length()
			if absf(l.y) > h.y + r or rl > h.x + r:
				continue
			var side := h.x + r - rl
			var cap := h.y + r - absf(l.y)
			if side < cap:
				push = Vector3(rad.x, 0, rad.y) / maxf(rl, 0.001) * side
			else:
				push = Vector3(0, signf(l.y) if l.y != 0.0 else 1.0, 0) * cap
		else:
			var c := l.clamp(-h, h)
			var d := l - c
			var dl := d.length()
			if dl >= r:
				continue
			if dl > 0.0001:
				push = d / dl * (r - dl)
			else:
				var best := INF
				for a in 3:
					var depth := h[a] - absf(l[a]) + r
					if depth < best:
						best = depth
						push = Vector3.ZERO
						push[a] = depth * (signf(l[a]) if l[a] != 0.0 else 1.0)
		var b: Basis = s[6]
		if s[0]:
			b = _ring.basis * b
		total += global_basis * (b * push)
	return total


## A landing platform (`pd` deep, `pw` wide, turned `yaw`) round the pads'
## shafts (`holes`: [offset across it, pad size]): its deck a frame of parts
## with a square hole for each pad, under each a shaft (lit walls, a floor) the
## pad's lift goes down - the way into the hangar.
func _platform(centre: Vector3, yaw: float, pd: float, pw: float, holes: Array) -> void:
	var b := Basis(Vector3.UP, yaw)
	var put := func(size: Vector3, local: Vector3, look: String) -> void:
		_piece(_pb(size), look, centre + b * local).rotation.y = yaw
	var hs := holes.duplicate()
	hs.sort_custom(func(x, y): return float(x[0]) < float(y[0]))
	var rooms := PORT_ROOMS * _k("dock_rooms")
	var deck := 24.0 * _k("platforms_deck")
	var roof := (-12.0 - PORT_CEIL) * _k("platforms_roof")
	# The deck, and under it the port's roof - both round the pads' holes.
	for layer in [[0.0, deck, "hull", pd, 0.0], [(PORT_CEIL - 12.0) * 0.5 if roof == -12.0 - PORT_CEIL else -12.0 - roof * 0.5, roof, "dark", pd + rooms, rooms * 0.5]]:
		var y: float = layer[0]
		var th: float = layer[1]
		var depth: float = layer[3]
		var xo: float = layer[4]
		var z := -pw * 0.5
		for h in hs:
			var s := float(h[1]) + 1.0
			var z0 := float(h[0]) - s * 0.5
			var z1 := float(h[0]) + s * 0.5
			if z0 > z + 0.01:
				put.call(Vector3(depth, th, z0 - z), Vector3(xo, y, (z + z0) * 0.5), layer[2])
			put.call(Vector3((pd - s) * 0.5, th, s), Vector3(-(s * 0.5 + (pd - s) * 0.25), y, float(h[0])), layer[2])
			var outer := (pd - s) * 0.5 + (depth - pd)
			put.call(Vector3(outer, th, s), Vector3(s * 0.5 + outer * 0.5, y, float(h[0])), layer[2])
			z = z1
		if pw * 0.5 > z + 0.01:
			put.call(Vector3(depth, th, pw * 0.5 - z), Vector3(xo, y, (z + pw * 0.5) * 0.5), layer[2])
	# The port: a module hung under the platform - its floor (the lifts come down
	# onto it), walls, the rooms' strip past the platform's edge with a band of
	# windows along its outer wall. Inside: CosmosHangar.
	var x0 := -pd * 0.5 + PORT_INSET * _k("dock_inset")
	var x1 := pd * 0.5 + rooms
	var yf := port_floor() - 0.1         # (the lifts' decks a little proud of the floor)
	var h := PORT_CEIL - yf
	var mid := (x0 + x1) * 0.5
	var plat := _tag
	var port := "port#" + plat.get_slice("#", 1)   # (a part of its own: hung under its platform, its frame aslant)
	_part(port, plat, centre + Vector3(0, PORT_CEIL, 0), b * Vector3(0.37, -1.0, 0.61).normalized(), b.x)
	var t := 2.0 * _k("platforms_wall")   # (the walls' thickness)
	put.call(Vector3(x1 - x0 + 4.0, 3.0, pw + 4.0), Vector3(mid, yf - 1.5, 0), "dark")
	put.call(Vector3(t, h, pw + 4.0), Vector3(x0 - t * 0.5, yf + h * 0.5, 0), "hull")
	for sz in [-1.0, 1.0]:
		put.call(Vector3(x1 - x0 + 4.0, h, t), Vector3(mid, yf + h * 0.5, sz * (pw * 0.5 + t * 0.5)), "hull")
	var w0 := 1.3                     # (the windows: from 1.3 m over the floor to 4.7 m)
	var w1 := 4.7 if _k("platforms_windows") == 1.0 else w0 + 3.4 * _k("platforms_windows")
	put.call(Vector3(t, w0, pw + 4.0), Vector3(x1 + t * 0.5, yf + w0 * 0.5, 0), "hull")
	put.call(Vector3(t, h - w1, pw + 4.0), Vector3(x1 + t * 0.5, yf + w1 + (h - w1) * 0.5, 0), "hull")
	put.call(Vector3(t + 0.4, 0.5, pw + 4.4), Vector3(x1 + t * 0.5, yf + w1 + 0.25, 0), "trim")
	var n := maxi(int(pw / (14.0 * _k("platforms_mullions"))), 1)
	for k in n + 1:   # (mullions)
		put.call(Vector3(t + 0.2, w1 - w0, 0.6), Vector3(x1 + t * 0.5, yf + (w0 + w1) * 0.5, -pw * 0.5 + pw * k / n), "steel")
	var gl := [centre + b * Vector3(x1 + t * 0.5, yf + (w0 + w1) * 0.5, 0), b, Vector2(pw, w1 - w0), _tag]
	var nl := int(_props.get("platforms_lamps", 6))
	var sp := _k("lamps_spread")
	for k in nl:       # (its lamps down the outer wall - each a part of its own, on the port)
		var lh := h - w1 - 6.0
		var at := Vector3(x1 + (2.2 if t == 2.0 else t + 0.2) + _v("lamps_out", 0.0), yf + w1 + 3.0 + lh * 0.5, -pw * 0.45 * sp + pw * 0.9 * sp * k / maxf(nl - 1, 1))
		_part("lamps#%s_%d" % [plat.get_slice("#", 1), k], port, centre + b * (at - Vector3(0, lh * 0.5, 0)), b * Vector3(1.0, 0.37, 0.61).normalized(), Vector3.UP)
		put.call(Vector3(0.6, lh, 1.2), at, "lights")
	_glass.append(gl)
	_at(plat)


## A hall pad's four rim strips as one mesh in the pad's own frame - made once a size (palace pads come in three),
## kept for the run (the Engine's meta "station_hall_rims": no state on the script, live code).
static func _hall_rim(size: float, rh: float, rw: float, length: float, gap: float) -> Mesh:
	var cache: Dictionary = Engine.get_meta("station_hall_rims", {})
	var key := "%.2f|%.2f|%.2f|%.3f|%.2f" % [size, rh, rw, length, gap]
	if cache.has(key):
		return cache[key]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var box := _box(Vector3(size * length, rh, rw))
	for e in 4:
		var a := e * PI * 0.5
		var d := Vector3(cos(a), 0, -sin(a))
		st.append_from(box, 0, Transform3D(Basis(Vector3.UP, a), d.cross(Vector3.UP) * (size * 0.5 + gap) + Vector3(0, rh * 0.5, 0)))
	var m := st.commit()
	cache[key] = m
	Engine.set_meta("station_hall_rims", cache)
	return m


const HALL_PAD_RANGE := 4000.0    # m - a palace hall's pads drawn within (the hall 2.7 km deep, seen from its mouth)
const HALL_LABEL_RANGE := 2500.0  # m - their numbers


## A landing pad: its deck (the lift), its rim lights, its number, and the
## shutters that close its shaft: slats stacked on the platform each side
## (`margin` deep), sliding out over the hole, one under another, to meet in
## the middle (set_hatch).
func _pad(id: int, at: Vector3, size: float, yaw: float, margin := 30.0, shut := true) -> void:
	var pid := "pads#%d" % id
	_part(pid, _tag, at, Vector3.UP, Vector3(cos(yaw), 0, -sin(yaw)))
	var th := 2.0 * _k("pads_deck")
	var deck := _node(_box(Vector3(size, th, size)), _mats["pad"], at - Vector3(0, th * 0.5 - _v("pads_lift", 0.0), 0))
	deck.name = "Pad%d" % id
	deck.set_meta("keep", true)
	deck.rotation.y = yaw + deg_to_rad(_v("pads_turn", 0.0))
	# (its axis painted on it, a chevron at its top end - toward the station: where a ship's nose goes)
	var mk := int(_props.get("pads_marking", 0))
	var aw := 1.4 * _k("pads_axis_width")
	var axis := MeshInstance3D.new()
	axis.mesh = _box(Vector3(size * 0.7 * _k("pads_axis"), MARK_T, aw))
	axis.material_override = _mats["glow"]
	var lay := th * 0.5 + MARK_T * 0.5   # (the markings painted on the deck: a skin over it, feet on them)
	axis.position = Vector3(size * _v("pads_axis_offset", 0.05), lay, 0)
	deck.add_child(axis)
	if mk == 2:   # (a cross: a second line across the first)
		var across := MeshInstance3D.new()
		across.mesh = _box(Vector3(aw, MARK_T, size * 0.7 * _k("pads_axis")))
		across.material_override = _mats["glow"]
		across.position = Vector3(size * _v("pads_axis_offset", 0.05), lay, 0)
		deck.add_child(across)
	var ck := _k("pads_chevrons")
	var ca := deg_to_rad(_v("pads_chevron_angle", 45.0))
	for sz in ([-1.0, 1.0] if mk == 0 else []):
		var chev := MeshInstance3D.new()
		chev.mesh = _box(Vector3(size * 0.16 * ck, MARK_T, aw))
		chev.material_override = _mats["glow"]
		chev.position = Vector3(-size * 0.34 + size * 0.055 * ck, lay, sz * size * 0.055 * ck)
		chev.rotation.y = sz * PI * 0.25 if _v("pads_chevron_angle", 45.0) == 45.0 else sz * ca
		deck.add_child(chev)
	for c in deck.get_children():
		c.set_meta("asset_part", pid)
	deck.set_meta("asset_part", pid)
	var glows: Array = []
	var rh := 0.6 * _k("pads_rim_height")
	var rw := 2.0 * _k("pads_rim_width")
	if not shut and not _split:   # (a palace hall's pad: its four rim strips one mesh, shared by every pad its size - nothing to merge)
		var rim := MeshInstance3D.new()
		rim.mesh = _hall_rim(size, rh, rw, _v("pads_rim_length", 0.96), 1.6 * _k("pads_rim_gap"))
		rim.material_override = _mats["glow"]
		rim.position = at
		rim.rotation.y = yaw
		rim.set_meta("keep", true)
		add_child(rim)
		glows.append(rim)
	for e in (4 if glows.is_empty() else 0):
		var a := yaw + e * PI * 0.5
		var d := Vector3(cos(a), 0, -sin(a))
		var strip := _node(_box(Vector3(size * _v("pads_rim_length", 0.96), rh, rw)), _mats["glow"], at + d.cross(Vector3.UP) * (size * 0.5 + 1.6 * _k("pads_rim_gap")) + Vector3(0, rh * 0.5, 0))
		strip.rotation.y = a
		strip.set_meta("group", "pad%d" % id)
		if _split:   # (Morpheas: each strip a lamp of its own, on its pad)
			var lid := "lamps#pad%d_%d" % [id, e]
			strip.set_meta("keep", true)
			strip.set_meta("asset_part", lid)
			joints.append([pid, lid, strip.position - Vector3(0, rh * 0.5, 0), (d.cross(Vector3.UP) + Vector3(0, 0.37, 0) + d * 0.61).normalized(), Vector3.UP])
		glows.append(strip)
	var l := Label3D.new()
	l.text = str(id)
	l.font_size = 128             # (not 512: sixteen times the glyphs' pixels to make - a 15 ms frame at the first station)
	l.pixel_size = size / 350.0
	l.position = at + Vector3(0, LABEL_UP + _v("pads_lift", 0.0), 0)   # (on the deck's top, with its markings - not floating over it)
	l.rotation = Vector3(-PI * 0.5, yaw + PI * 0.5, 0)   # (read coming in from outside)
	l.modulate = Color(1, 1, 1, 0.8)
	add_child(l)
	# The shutters: n slats a side, telescoping (stacked when open, side by side shut) -
	# instances of one mesh for the whole station (_shutters), placed by set_hatch.
	var slats: Array = []
	var half := size * 0.5 + 0.5
	var n := maxi(1, ceili(half / maxf(margin - 5.0, 8.0))) if shut else 0   # (none: a pad on a floor - no shaft to close)
	if shut and _k("pads_shutters") != 1.0:
		n = maxi(1, int(round(n * _k("pads_shutters"))))
	var sl := half / maxi(n, 1) + 1.5
	var b := Basis(Vector3.UP, yaw)
	for sx in [-1.0, 1.0]:
		for j in n:
			# {open (x, y), shut (x, y) - pad space: x across the platform's depth, y over its top; size; lit edge}
			slats.append({"i": _slat_n, "open": Vector2(sx * (half + 1.0 + sl * 0.5), 0.8 + j * 1.25),
				"shut": Vector2(sx * (half - (j + 0.5) * (half / n)), 0.6 + (j % 2) * 0.3), "basis": b,
				"size": Vector3(sl, 1.0, size + 3.0), "edge": _edge_n if j == n - 1 else -1, "side": sx, "j": j, "n": n})
			_slat_n += 1
			if j == n - 1:
				_edge_n += 1
	var p := {"id": id, "at": at, "size": size, "owner": null, "glows": glows, "yaw": yaw, "deck": deck, "label": l, "slats": slats}
	pads.append(p)
	if not shut:   # (a palace hall's floor pads - 48 of them a palace: drawn only near, never from across the system)
		for g: GeometryInstance3D in [deck] + deck.get_children().filter(func(c): return c is GeometryInstance3D) + glows:
			g.visibility_range_end = HALL_PAD_RANGE
		l.visibility_range_end = HALL_LABEL_RANGE


## Its guns: a heavy turret at each platform's outer corners - a drum on the
## deck, a head that turns (armoured, twin long barrels) - in the empire's look.
static var _gun_meshes: Array = []

## The turrets' properties (PARTS "turrets") and their defaults: the game's guns.
const GUN_KEYS := {"turrets_drum": 1.0, "turrets_drum_height": 1.0, "turrets_lamp": 1.0, "turrets_head_width": 1.0, "turrets_head_height": 1.0,
	"turrets_head_depth": 1.0, "turrets_sight": 1.0, "turrets_paint": 0, "turrets_barrels": 0, "turrets_barrel_length": 1.0,
	"turrets_barrel_width": 1.0, "turrets_muzzle": 1.0}


## A gun's meshes [base, head]: the game's (made once, shared), or as properties `P` shape them (Morpheas: made afresh);
## `split`: [base, head, barrels] - the barrels a mesh of their own (Morpheas, in parts).
static func gun_meshes(P: Dictionary = {}, split := false) -> Array:
	var own := true
	for k in GUN_KEYS:
		if P.has(k) and P[k] != GUN_KEYS[k]:
			own = false
	if own and not split and (Engine.get_meta("station_ec_meshes", {}) as Dictionary).has("guns"):
		return Engine.get_meta("station_ec_meshes")["guns"]
	var g := func(k: String) -> float: return float(P.get(k, GUN_KEYS[k]))
	var dr: float = g.call("turrets_drum")
	var dh: float = g.call("turrets_drum_height")
	var lk: float = g.call("turrets_lamp")
	var m := SEC.mesher("turrets")
	m.cyl(Vector3.ZERO, Vector3(0, 2.6 * dh, 0), 5.2 * dr, 4.6 * dr, EmpireKit.IRON, 16)
	m.cyl(Vector3(0, 2.6 * dh, 0), Vector3(0, 3.1 if dh == 1.0 else 2.6 * dh + 0.5, 0), 4.7 * dr, 4.7 * dr, EmpireKit.ACCENT, 16)
	if lk > 0.0:
		m.cyl(Vector3(0, 0.6, 0), Vector3(0, 0.9 if lk == 1.0 else 0.6 + 0.3 * lk, 0), 5.3 * dr, 5.3 * dr, EmpireKit.LAMP, 16, false)
	var base := m.commit()
	var hw: float = g.call("turrets_head_width")
	var hh: float = g.call("turrets_head_height")
	var hd: float = g.call("turrets_head_depth")
	var paint: int = [EmpireKit.MAIN, EmpireKit.IRON, EmpireKit.ACCENT, EmpireKit.GOLD][int(P.get("turrets_paint", 0))]
	var h := SEC.mesher("turrets")
	h.boxat(Vector3(6.4 * hw, 3.4 * hh, 7.0 * hd), Vector3(0, 0, 0.6 * hd), paint)
	h.boxat(Vector3(5.6 * hw, 1.0, 6.0 * hd), Vector3(0, 2.1 if hh == 1.0 else 1.7 * hh + 0.4, 0.8 * hd), EmpireKit.ACCENT)
	h.boxat(Vector3(6.6 * hw, 0.3, 0.3), Vector3(0, 1.0 * hh, -2.95 * hd), EmpireKit.GOLD)
	var bl: float = g.call("turrets_barrel_length")
	var bw: float = g.call("turrets_barrel_width")
	var mz: float = g.call("turrets_muzzle")
	var front := -2.6 * hd
	var tip := -16.0 if bl == 1.0 and hd == 1.0 else front - 13.4 * bl
	var end := -17.2 if tip == -16.0 and mz == 1.0 else tip - 1.2 * mz
	var bm := SEC.mesher("turrets") if split else h
	for sx in [[-1.2, 1.2], [0.0], [-1.8, 0.0, 1.8], [-2.1, -0.7, 0.7, 2.1]][int(P.get("turrets_barrels", 0))]:
		var x: float = sx * hw
		bm.cyl(Vector3(x, 0.2, front), Vector3(x, 0.2, tip), 0.55 * bw, 0.42 * bw, EmpireKit.STEEL, 10)
		if mz > 0.0:
			bm.cyl(Vector3(x, 0.2, tip), Vector3(x, 0.2, end), 0.62 * bw * mz, 0.62 * bw * mz, EmpireKit.IRON, 10)
			bm.disc(Vector3(x, 0.2, -17.25 if end == -17.2 else end - 0.05), Vector3(0, 0, -1), Vector3.UP, 0.4 * bw * mz, EmpireKit.LAMP, 10)
	var sg: float = g.call("turrets_sight")
	if sg > 0.0:
		h.boxat(Vector3(1.4, 0.8, 1.6) * sg, Vector3(2.4 * hw, 1.9 * hh, 2.4 * hd), EmpireKit.SCREEN)
	var out := [base, h.commit()]
	if split:
		out.append(bm.commit())
	if own and not split:
		var cache: Dictionary = Engine.get_meta("station_ec_meshes", {})
		cache["guns"] = out
		Engine.set_meta("station_ec_meshes", cache)
	return out


func _turrets() -> void:
	var ms := gun_meshes(_props, _split)
	var mat := EmpireKit.mat("station", _emp)
	var inset := _v("turrets_inset", 9.0)
	for g in (get_meta("palace_plan", {}) as Dictionary).get("guns", []):   # (the palace's: on its bastions' crowns)
		var t := Node3D.new()
		t.name = "Gun%d" % turrets.size()
		t.position = g[0]
		add_child(t)
		for k in 2:
			var mi := MeshInstance3D.new()
			mi.mesh = ms[k]
			mi.material_override = mat
			mi.visibility_range_end = 9000.0
			if k == 1:
				mi.position = Vector3(0, _v("turrets_head_lift", 5.0), 0)
				mi.rotation.y = float(g[1])
			t.add_child(mi)
		turrets.append(t)
	for pi in (platforms.size() if not has_meta("palace") else 0):
		var pf: Dictionary = platforms[pi]
		var b := Basis(Vector3.UP, float(pf["yaw"]))
		for sz in [-1.0, 1.0]:
			var at: Vector3 = (pf["centre"] as Vector3) + b * Vector3(float(pf["pd"]) * 0.5 - inset, 12.0, sz * (float(pf["pw"]) * 0.5 - inset))
			var t := Node3D.new()
			t.name = "Gun%d" % turrets.size()
			t.position = at
			add_child(t)
			var tid := "turrets#%d" % turrets.size()
			joints.append(["platforms#%d" % pi, tid, at, Vector3.UP, b.x])
			var base := MeshInstance3D.new()
			base.mesh = ms[0]
			base.material_override = mat
			base.visibility_range_end = 9000.0
			t.add_child(base)
			var head := MeshInstance3D.new()
			head.mesh = ms[1]
			head.material_override = mat
			head.position = Vector3(0, _v("turrets_head_lift", 5.0), 0)
			head.rotation.y = float(pf["yaw"]) - PI * 0.5 + sz * _v("turrets_rest", 0.4)   # (resting: out over the platform's edge)
			head.visibility_range_end = 9000.0
			t.add_child(head)
			if _split:   # (Morpheas: its base, its head on it, the barrels in the head - each a part of its own)
				base.set_meta("asset_part", tid)
				head.set_meta("asset_part", tid + "head")
				var bar := MeshInstance3D.new()
				bar.mesh = ms[2]
				bar.material_override = mat
				bar.set_meta("asset_part", tid + "barrels")
				head.add_child(bar)
				var hx := t.transform * head.transform
				joints.append([tid, tid + "head", hx.origin, (Vector3.UP + b.x * 0.37 + b.z * 0.61).normalized(), b.x])
				joints.append([tid + "head", tid + "barrels", hx * Vector3(0, 0.2, -2.6 * _k("turrets_head_depth")), (hx.basis * Vector3(0, 0, -1)).normalized(), Vector3.UP])
			turrets.append(t)


## Every pad's shutter slats: one MultiMesh (and one of their lit edges), all open.
var _slat_n := 0
var _edge_n := 0
var _slats: MultiMesh
var _edges: MultiMesh


func _shutters() -> void:
	_slats = MultiMesh.new()
	_slats.transform_format = MultiMesh.TRANSFORM_3D
	_slats.mesh = _box(Vector3.ONE)
	_slats.instance_count = _slat_n
	_edges = MultiMesh.new()
	_edges.transform_format = MultiMesh.TRANSFORM_3D
	_edges.mesh = _box(Vector3.ONE)
	_edges.instance_count = _edge_n
	for mm in [[_slats, _mats["dark"], "Shutters"], [_edges, _mats["glow"], "ShutterEdges"]]:
		var mi := MultiMeshInstance3D.new()
		mi.name = mm[2]
		mi.multimesh = mm[0]
		mi.material_override = mm[1]
		add_child(mi)
	for p in pads:
		set_hatch(p, 0.0)


## The pad's shutters: open (0) - stacked beside it - to shut (1), sliding over
## its shaft, the far ones first out of the stack.
func set_hatch(p: Dictionary, k: float) -> void:
	if _slats == null:
		return
	for e in p["slats"]:
		var n: int = e["n"]
		var j: int = e["j"]
		var kj := smoothstep(0.0, 1.0, clampf(k * 1.4 - (n - 1 - j) * 0.4 / n, 0.0, 1.0))
		var o: Vector2 = e["open"]
		var c: Vector2 = e["shut"]
		var y := lerpf(o.y, c.y, smoothstep(0.6, 1.0, kj))   # (along at its stack's height, down into place at the end)
		var b: Basis = e["basis"]
		var at: Vector3 = (p["at"] as Vector3) + b * Vector3(lerpf(o.x, c.x, kj), y, 0)
		var sz: Vector3 = e["size"]
		_slats.set_instance_transform(int(e["i"]), Transform3D(b.scaled_local(sz), at))
		if int(e["edge"]) >= 0:
			var ea := at + b * Vector3(-float(e["side"]) * sz.x * 0.5, 0.3, 0)
			_edges.set_instance_transform(int(e["edge"]), Transform3D(b.scaled_local(Vector3(0.8, 0.5, sz.z)), ea))


## The pad's lift: its deck (and the ship on it) `depth` metres down.
const LABEL_UP := 0.02   # m a pad's number over its deck's top: just over its markings (MARK_T) - flat under your feet
const MARK_T := 0.012   # m the pads' painted markings (axis, chevrons) stand over the deck


func lower_pad(p: Dictionary, depth: float) -> void:
	(p["deck"] as Node3D).position = (p["at"] as Vector3) - Vector3(0, 1.0 + depth, 0)
	(p["label"] as Node3D).position = (p["at"] as Vector3) + Vector3(0, LABEL_UP - depth, 0)   # (painted on the deck: just over it, as its markings)


## A pad free for a ship `length` long (the smallest that takes it), or {}.
func free_pad(length: float, near := Vector3.ZERO) -> Dictionary:
	var best := {}
	for p in pads:
		if p.get("owner") != null and is_instance_valid(p.get("owner")):
			continue
		if float(p["size"]) < length * 1.15:
			continue
		if best.is_empty() or float(p["size"]) < float(best["size"]) or (float(p["size"]) == float(best["size"]) and to_global(p["at"]).distance_to(near) < to_global(best["at"]).distance_to(near)):
			best = p
	return best


## A platform's port in the station's space: its floor's middle under the
## platform, x out, z along its pads (CosmosHangar's frame).
func port_transform(i: int) -> Transform3D:
	var pf: Dictionary = platforms[i]
	return Transform3D(Basis(Vector3.UP, float(pf["yaw"])), (pf["centre"] as Vector3) + Vector3(0, port_floor(), 0))


## The ports' floor (platform space): PORT_FLOOR, or deeper / higher as the docks' headroom has it (Morpheas).
func port_floor() -> float:
	if has_meta("palace"):
		return 12.4   # (the palace's: its ports' floors the hall's - the pads' tops)
	var k := _k("dock_headroom")
	return PORT_FLOOR if k == 1.0 else PORT_CEIL - (PORT_CEIL - PORT_FLOOR) * k


## The pad's top, as a transform in the world (its up: the station's).
func pad_transform(p: Dictionary) -> Transform3D:
	var b := global_basis * Basis(Vector3.UP, float(p["yaw"]))
	return Transform3D(b, to_global(p["at"]))


## Lights a pad (assigned to you) or dims it.
func light_pad(p: Dictionary, on: bool) -> void:
	for g: MeshInstance3D in p.get("glows", []):
		if is_instance_valid(g):
			g.material_override = _mats["lights"] if on else _mats["glow"]


func _process(_delta: float) -> void:
	if _bake_task >= 0:
		_bake_poll()
	if has_meta("stairs_job"):
		palace_stairs()
		return
	if _finished and _bake_task < 0:
		set_process(false)   # (baked: nothing more to do)


## A solid part (a box, a cylinder: _pb / _pc; the beacon: _ps), its look
## ("hull", "paint", "paint2", "dark", "trim", "steel"; "lights", "glow": lit, not solid).
func _piece(shape: Array, look: String, at: Vector3) -> Part:
	var p := Part.new()
	p.kind = shape[0]
	p.size = shape[1]
	p.seg = shape[2]
	p.look = look
	p.position = at
	p.tag = _tag
	_parts.append(p)
	return p


static func _pb(size: Vector3) -> Array:
	return [0, size, 0]


static func _pc(top: float, bottom: float, h: float, seg: int) -> Array:
	return [1, Vector3(top, h, bottom), seg]


static func _ps(r: float) -> Array:
	return [2, Vector3(r, r, r), 0]


## A part that's a node of its own (a pad's deck - its lift moves; its lights - lit for you).
func _node(mesh: Mesh, mat: Material, at: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = at
	add_child(mi)
	return mi


## A plain material (lit, or glowing). The first of each kind is kept for the
## run: the engine makes a standard material's shader for its set of features
## and drops it with the last material that has them - made again (a 10+ ms
## frame, and its pipelines with it) at the next scene's first one.
static var _kept := {}


static func _mat(c: Color, metal: float, rough: float, glow := Color.BLACK) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.metallic = metal
	m.roughness = rough
	if glow != Color.BLACK:
		m.emission_enabled = true
		m.emission = glow
	if not _kept.has(glow != Color.BLACK):
		_kept[glow != Color.BLACK] = m
	return m


static func _box(s: Vector3) -> Mesh:
	return SEC.box_mesh(s)   # (a quad cage: station_ec.gd - one a size, kept)


static func _cyl(top: float, bottom: float, h: float, seg: int) -> Mesh:
	return SEC.cyl_mesh(top, bottom, h, seg)


static func _sphere(r: float) -> SphereMesh:
	var s := SphereMesh.new()
	s.radius = r
	s.height = r * 2.0
	s.radial_segments = 12
	s.rings = 6
	return s
