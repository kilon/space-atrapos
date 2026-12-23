extends RefCounted
## The tutorial's steps: [id, title, text, credits, tier] (CosmosTutor plays them; the loading screens show them as tips -
## a file of its own so the start doesn't compile the world for them: scripts/core/late.gd). No class name: preload it.

const STEPS := [
	["walk", "Find your feet", "Walk about ({key1:forward} {key1:left} {key1:back} {key1:right}, the mouse to look; {key1:boost} to run).", 40, 1],
	["jet", "The jet thrusters", "Jump ({key:up}), then hold it in the air: the thrusters in your boots lift you.", 40, 1],
	["map", "The maps", "Open the Automaton ({key1:computer}): its MAP tab - the planet, the solar system and the galaxy; turn and zoom them.", 40, 1],
	["scan", "The scanner", "{key1:scan} (or the scanner in hand - {key1:slot_4} - and a click): ore deposits and veins in the ground near you and the places round you are marked for a minute.", 50, 1],
	["mine", "Mine a deposit", "Walk to a deposit and fire at it ({key1:attack}): the mining beam cuts its ore. Get 5 units.", 80, 1],
	["build", "Build", "The builder ({key1:slot_5}): the terrain digger ({key1:slot_3}) cuts building stone loose as it digs. With the builder in hand, a click lays a foundation where the preview shows green; then a wall on its edge ({key1:build_menu}: the pieces).", 60, 1],
	["sell", "Sell your ore", "The city's ore buyer, by its landing field, pays for raw ore (click them).", 80, 1],
	["package", "A courier's package", "The courier's office in the logistics house by the field gives you a package to carry to another city or a station.", 60, 1],
	["drop", "Set it down, pick it up", "{key1:drop} sets the package down; {key1:drop} (or a click on it) picks it up again.", 40, 1],
	["ride", "A ride off-world", "The local pilot flies you there for a fee: their ship comes down on the field - walk up its ramp; the passenger seat is beside his, and down the ramp again when it's landed.", 60, 1],
	["deliver", "Deliver it", "Hand the package over where it's going: the logistics house there, or a station's harbour officer.", 150, 1],
	["ship", "Your first ship", "Couriering and ore pay; a station's shipyard (its services hall) sells ships - the cheapest, the Minoans' Atrapos, about 13,800 dr.", 1500, 1],
	["controls", "Take the controls", "Up your ship's ramp, forward to the cockpit, click the pilot's seat.", 100, 2],
	["undock", "Undock", "{key1:land} (or {key:up}) at the controls: up the lift and out.", 100, 2],
	["cruise", "The Hyperion drive", "{key1:hyperion}: the drive takes you across the system in moments; {key1:hyperion} again drops out.", 100, 2],
	["dock", "Dock", "Near a station, {key1:land} asks for a pad: fly over it, line up with it, set down slowly.", 150, 2],
	["recall", "Call your ship", "On foot, {key1:ship_call} sends your landed ship up to wait in orbit - and {key1:ship_call} again calls it down to you, wherever you are.", 80, 2],
	["fight", "Raiders", "Destroy two pirate raiders: aim with the mouse, fire with {key1:attack}.", 300, 2],
	["bounty", "Bounties", "Hand your bounty vouchers in to a station's harbour officer.", 200, 2],
]
