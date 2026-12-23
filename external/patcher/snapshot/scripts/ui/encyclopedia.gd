class_name Encyclopedia
extends RefCounted
## The asteroid kinds (the old game's, for the entries).
const LATE := preload("res://scripts/core/late.gd")   # (the world's classes, by name when needed: late.gd)
const ASTEROID_KINDS := {
	"iron": {"name": "Iron Asteroid", "ore": "iron_ore", "rock": Color(0.46, 0.4, 0.35),
		"vein": Color(0.85, 0.48, 0.3), "glow": false, "weight": 60},
	"titanium": {"name": "Titanium Asteroid", "ore": "titanium_ore", "rock": Color(0.38, 0.42, 0.48),
		"vein": Color(0.4, 0.88, 1.0), "glow": true, "weight": 30},
	"platinum": {"name": "Platinum Asteroid", "ore": "platinum_ore", "rock": Color(0.3, 0.28, 0.31),
		"vein": Color(1.0, 0.84, 0.4), "glow": true, "weight": 10},
	# Only in the ringed gas giants' rings (CosmosRingFields), never the open fields.
	"ice": {"name": "Ice Asteroid", "ore": "ice", "rock": Color(0.72, 0.82, 0.9),
		"vein": Color(0.6, 0.9, 1.0), "glow": true, "weight": 0},
}

## The encyclopedia (a book of the Archive): your ship, enemy and neutral ship
## classes, stations, asteroids, weapons, systems, items, celestial bodies and
## the lore of ancient Greece. Only what you've discovered is listed
## (Discovery: a ship class that came near, a station you came up to, an
## asteroid kind you got close to, a planet or nebula you flew by, gear seen
## at an outfitter or fitted, an item you've held) - an empty category says
## how to find its entries. The lore unlocks with the main quest (locked
## entries show as ? ? ?). Each entry: {id, title, kind, text, ...} - kind says
## how its picture is drawn (Preview).

const HINTS := {"ship": "None met yet: fly near ships to learn about their classes.",
	"station": "None visited yet: fly up to a station.",
	"asteroid": "None found yet: get close to the rocks in an asteroid field.",
	"gear": "None seen yet: dock at a station (its outfitter shows every weapon and system).",
	"item": "None found yet: pick things up from wrecks, planets and markets.",
	"planet": "None visited yet: fly up to a planet or into a nebula."}

const STATION_LORE := {
	"Knossos Station": "The sector's main trade hub and home port. Busy, well defended and always hiring pilots.",
	"Helios Dock": "A shipyard built in the shadow of a gas giant. Its engineers are the best in the sector.",
	"Kephala Outpost": "A remote research outpost studying the nebulae. Pays well for rare salvage.",
	"Nyx Relay": "A communications relay on the edge of charted space. Couriers come and go at all hours.",
}

## The sea worlds' harbours and ships (CosmosSea): open to read.
const SEA := [
	["harbours", "Harbours and jetties", "On the worlds with a sea, a coastal city builds a [b]harbour[/b] where the shore allows it: a stone quay along the water, two piers running out to deep water with their berths, bollards and steps down to the sea, cranes, warehouses, stacked amphorae and crates, benches for those waiting, a harbourmaster's office and a lighthouse whose flame is lit at night. A village by the sea has a [b]jetty[/b]: one pier, two berths. A paved way runs from the harbour gate up to the town. Harbours show on the planet map and the compass with an anchor. A world with no sea has none, and a shore of cliffs or shallows gets no harbour."],
	["ships", "Merchantmen, ferries and fishing boats", "Ships sail between the harbours of a world on [b]sea routes[/b] that keep to deep water round the land. A route has two ships: a [b]merchantman[/b] - broad and slow, one great square sail with its empire's emblem, its hold's goods stacked on deck - and a [b]ferry[/b], a galley with a bank of oars on each side and an awning over its passengers' benches. Each harbour also has its [b]fishing boats[/b], which go out to their grounds and come home. They keep a timetable by the galaxy's clock: in port for a while, loading and boarding, then the crossing. At night their lanterns are lit."],
	["trade", "Sea trade", "The merchantmen carry the goods of the towns, as the caravans do on the roads: in port, a ship loads what its town has plenty of and the other town lacks, and unloads it at the other end. Dockers carry the jars aboard and the cranes swing over the berths while she loads. Nothing is made or lost at sea: what leaves one town's stores arrives in the other's."],
	["passage", "Passage", "Talk to a [b]harbourmaster[/b] to hear which ships sail from there, where to and when, and buy a [b]passage[/b] in drachmas (a ferry costs more than a merchantman; a longer crossing costs more). Walk up the gangway while she is moored - without a passage the crew turns you back. Walk her deck during the voyage, or sit on a bench to rest and let the hours pass more quickly. Walk down the gangway at the harbour you are bound for. Fall overboard and you swim: the ship won't wait. Your own ship stays where you left it."],
]
const CELESTIAL := [
	["Dikte (gas giant)", Color(0.95, 0.7, 0.45), "[b]Not landable - dive into it.[/b] A banded world of hydrogen and ammonia storms, far larger than any rocky planet. It has no solid surface: under its cloud tops lies a clear layer of towering clouds over a cloud sea, where floating refinery bases hang - platform cities on gasbags and lifters, docked at like stations - and pods of glowing sky whales swim. Deeper, the pressure crushes any hull. Named after Mount Dikte, whose cave hid the infant Zeus from his father, the Titan Kronos - Saturn to the Romans; and like Saturn it wears bright rings.", "kronos"],
	["Amnissos (ocean world)", Color(0.25, 0.55, 0.45), "[b]Landable.[/b] Shallow seas, beaches, grassland and forest. Home to the amphibious Tritonids and a Minoan palace by the sea. Named after Amnissos, the harbour town of Knossos, where the Minoan fleets put out to sea.", "thalassa"],
	["Kamares (moon)", Color(0.6, 0.6, 0.62), "[b]Landable.[/b] Amnissos's small grey moon: regolith, rock and craters. Pale, three-eyed Selenites live around a Minoan peak palace. Named after the Kamares cave, a Minoan sanctuary high on Mount Ida.", "selene"],
	["Ida (ice world)", Color(0.85, 0.92, 1.0), "[b]Landable.[/b] Snowfields and blue ice cut by deep crevasses, with crystal spires and a Minoan palace in the ice. Named after Mount Ida, the highest peak of Crete, snow-capped half the year.", "krystallos"],
	["Akrotiri (volcanic world)", Color(0.95, 0.4, 0.1), "[b]Landable.[/b] The innermost planet, Venus-like: a scorched world of basalt and ash plains and yellow sulphur flats under a thick orange haze, crossed by rivers and lakes of glowing magma, with fumaroles, obsidian spires and the soot-blackened ruins of an older age. Named after Akrotiri, the Minoan town on Thera buried by the great eruption.", "akrotiri"],
	["Caves", Color(0.55, 0.5, 0.42), "Under the hills of every rocky world run cave systems: passages that wind, branch and rejoin over several levels, chambers, and great caverns a hundred metres across where the ceiling is lost in the dark. Water seeping through limestone leaves dripstone - stalactites hanging from the roofs, stalagmites rising under them, columns where the two meet, curtains of it under sloping roofs - a few millimetres a century. On the ice worlds the caves are ice, blue and clear; on the volcanic worlds they are lava tubes, the hollows left when a flow's crust set and the lava ran on out of it; where the rock holds crystal, it glows. The Minoans held caves sacred: Kamares, Psychro, Eileithyia's at Amnissos - places of birth, offerings and the dead."],
	["Nebulae", Color(0.6, 0.3, 0.8), "Vast clouds of glowing gas lit by distant stars. Beautiful, harmless, and far behind the battlefield."],
]

## Arachne (CosmosArachne): seen only as a shadow, in a gas giant's night.
const ARACHNE := ["Arachne", Color(1.0, 0.12, 0.06), "Never seen, only its shadow: on a gas giant's night side, or in its deep, a stroke of lightning behind a cloud bank now and then throws onto it a web hundreds of metres across, the hulls of ships caught in its threads - some wrapped in silk - and at its heart a spider larger than any ship: a bloated, spined body, eight long many-jointed legs and two more that no spider has. Between one flash and the next it moves. When the light is gone its red eyes glow on in the dark a moment longer, then close. Nobody knows what it eats when no ships come. Named after Arachne, the weaver of Lydia who wove better than Athena herself and was turned by her into the first spider, to weave for ever."]

## The sky whales (GasGiants.SPECIES, in order): [name, colour, text].
const SKY_WHALES := [
	["Cloud leviathan", Color(0.25, 0.95, 1.0), "The greatest of the sky whales, 240 to 400 m long: a long dark body with long swept wings, a row of fins along its back and eight tentacles trailing from its belly. Rows of cyan lights run along its flanks, and pulses of light run down its tentacles - brighter in the dark of the deep or the giant's night. Its pods are small, two or three, led by a bull. Peaceful; fired on, the pod scatters and dives, but the bull turns and rams."],
	["Lantern whale", Color(1.0, 0.72, 0.25), "A stout sky whale, 140 to 240 m long, with a tall sail on its back and five tentacles, each ending in a glowing lantern that swings as it swims. Big amber lamps glow along its flanks. It swims in pods of up to five, singing to one another through the clouds."],
	["Veil drifter", Color(0.8, 0.35, 1.0), "The smallest sky whale, 100 to 170 m: flat and wide as a ray, its broad wings rippling, a veil of a dozen thin tentacles trailing behind it. Violet and teal stripes of light ripple along its body. Shy - it flees at the first shot."],
]


## The categories: [{title, hint, entries: [entry...]}].
static func categories(tree: SceneTree) -> Array:
	var cats := []
	var cg := LATE.loaded("CosmosGame")
	var mine := Shipyard.design_id(str(cg.data.ship_class) if cg != null and is_instance_valid(cg.data) else "")   # (the ship you fly; none yet: the Atrapos)
	var ms := Shipyard.stats(mine)
	cats.append({"title": "Your Ship", "hint": "", "entries": [{"id": "own", "title": str(ms["name"]), "kind": "ship",
		"ship": mine,
		"text": "Your ship: %s\n\n" % str(EnemyTypes.get_type(mine).get("desc", "")) +
			"[b]Hull[/b] %d   [b]Shields[/b] %d   [b]Speed[/b] %d\n\n" % [ms["hull"], ms["shields"], ms["speed"]] +
			"Its hardpoints take weapons their size or smaller; its utility mounts an Afterburner and a Shield Booster. " +
			"Upgrade every part of it at a station's workshop."}]})
	var hostiles := []
	for id in EnemyTypes.ids():
		_add(hostiles, _gated(tree, "ship:" + id, _ship_entry(id, "Hostile. Attacks you and neutral ships on sight.")))
	cats.append({"title": "Enemy Ships", "hint": HINTS["ship"], "entries": hostiles})
	var civilians := []
	for id in EnemyTypes.neutral_ids():
		_add(civilians, _gated(tree, "ship:" + id, _ship_entry(id, "Neutral. Ignores you unless you attack it, and fights back against pirates. Green shields, a green marker, yellow lock-on.")))
	cats.append({"title": "Neutral Ships", "hint": HINTS["ship"], "entries": civilians})
	var stations := []
	for st in tree.get_nodes_in_group("stations"):
		_add(stations, _gated(tree, "station:" + str(st.station_name), {"title": st.station_name, "kind": "station", "color": st.accent,
			"text": "%s\n\n[b]Facilities[/b]: workshop (upgrades, fuel), outfitter, cargo market, missions board.\n[b]Safe zone[/b]: enemies won't attack within the dashed ring.\n\nClick the station or press E nearby to dock." % STATION_LORE.get(st.station_name, "")}))
	cats.append({"title": "Stations", "hint": HINTS["station"], "entries": stations})
	var rocks := []
	for k in ASTEROID_KINDS:
		var a: Dictionary = ASTEROID_KINDS[k]
		var ore: Dictionary = Items.ITEMS[a["ore"]]
		var rarity: String = {"iron": "Common", "titanium": "Uncommon", "platinum": "Rare", "ice": "Ring"}[k]
		_add(rocks, _gated(tree, "asteroid:" + str(k), {"title": a["name"], "kind": "asteroid", "id": k, "color": a["rock"], "vein": a["vein"],
			"text": (("%s asteroid: only in the rings of the ringed gas giants - fly into a ring and its ice is all round you (now and then a darker rock of other minerals in it)." if k == "ice" else "%s asteroid found in the sector's asteroid fields.") + "\n\n[b]Yields[/b] %s (%d drachmas each)\n[b]Ore per rock[/b] grows with its size%s\n\nClick it to lock on: your mining beam cuts ore off it, pulled to your ship. The rock shrinks as it's mined and shatters when depleted - gone for good (mining barges work the fields too).") % [
				rarity, ore["name"], ore["value"], " (platinum rocks hold less)" if k == "platinum" else ""]}))
	cats.append({"title": "Asteroids", "hint": HINTS["asteroid"], "entries": rocks})
	var weapons := []
	for id in Items.WEAPONS:
		var w: Dictionary = Items.WEAPONS[id]
		var eq: Dictionary = Items.EQUIPMENT[id]
		var cost := "Standard equipment" if eq["price"] == 0 else "%d drachmas at any station" % eq["price"]
		var ammo := "  ·  uses missiles" if w["ammo"] != "" else ""
		_add(weapons, _gated(tree, "gear:" + id, {"title": w["name"], "kind": "icon", "icon": id,
			"text": "%s\n\n[b]Damage[/b] %d   [b]Fire rate[/b] every %.2f s\n[b]Range[/b] %d%s\n\n[b]Cost[/b] %s" % [
				eq["desc"], w["damage"], w["interval"], w["range"], ammo, cost]}))
	cats.append({"title": "Weapons", "hint": HINTS["gear"], "entries": weapons})
	var systems := []
	for id in ["afterburner", "shield_booster"]:
		var eq: Dictionary = Items.EQUIPMENT[id]
		_add(systems, _gated(tree, "gear:" + id, {"title": eq["name"], "kind": "icon", "icon": id,
			"text": "%s\n\n[b]Cost[/b] %d drachmas at any station." % [eq["desc"], eq["price"]]}))
	cats.append({"title": "Systems", "hint": HINTS["gear"], "entries": systems})
	var items := []
	for id in Items.ITEMS:
		var it: Dictionary = Items.ITEMS[id]
		var price := "\n[b]Buy price[/b] %d drachmas" % it["price"] if it.has("price") else ""
		_add(items, _gated(tree, "item:" + id, {"title": it["name"], "kind": "icon", "icon": id,
			"text": "%s\n\n[b]Type[/b] %s\n[b]Sells for[/b] %d drachmas%s" % [it["desc"], it["kind"], it["value"], price]}))
	cats.append({"title": "Items", "hint": HINTS["item"], "entries": items})
	var lore := []
	var quest := tree.get_first_node_in_group("quest")
	for id in QuestData.LORE:
		var unlocked := true   # (no main quest to unlock it: a sandbox - the lore open to read)
		var l: Dictionary = QuestData.LORE[id]
		if unlocked:
			lore.append({"id": "lore:" + str(id), "title": l["title"], "kind": "lore", "unlocked": true, "text": l["text"]})
		else:
			lore.append({"id": "lore:" + str(id), "title": "? ? ?", "kind": "lore", "unlocked": false,
				"text": "[i]Locked.[/i] Continue the main quest, [b]The Thread of Ariadne[/b], to unlock this entry about ancient Greece."})
	cats.append({"title": "Lore: Ancient Greece", "hint": "", "entries": lore})
	var sea := []
	for e: Array in SEA:
		sea.append({"id": "sea:" + str(e[0]), "title": e[1], "kind": "lore", "unlocked": true, "text": e[2]})
	cats.append({"title": "The Sea", "hint": "", "entries": sea})
	cats.append(load("res://scripts/sim/fish.gd").encyclopedia(tree))   # (the fishing log: what you've caught, the biggest of each)
	var space := []
	for c in CELESTIAL:
		var key := ("planet:" + str(c[3])) if c.size() > 3 else "nebula"
		_add(space, _gated(tree, key, {"title": c[0], "kind": "planet", "color": c[1], "text": c[2], "planet": c[3] if c.size() > 3 else ""}))
	cats.append({"title": "Celestial Bodies", "hint": HINTS["planet"], "entries": space})
	var storms := []
	for w in WEATHER:
		_add(storms, _gated(tree, "weather:" + str(w[0]), {"title": w[1], "kind": "weather", "state": w[2], "text": w[3]}))
	cats.append({"title": "Great Storms", "hint": "None met yet: they come to the worlds now and then - a twister under a storm, a cyclone over a sea, a solar storm on a world without air.", "entries": storms})
	var whales := []
	for i in SKY_WHALES.size():
		var w: Array = SKY_WHALES[i]
		_add(whales, _gated(tree, "creature:sky_whale:%d" % i, {"title": w[0], "kind": "lore", "color": w[1], "text": w[2]}))
	_add(whales, _gated(tree, "creature:arachne", {"title": ARACHNE[0], "kind": "lore", "color": ARACHNE[1], "text": ARACHNE[2]}))
	cats.append({"title": "Life of the Gas Giants", "hint": "None met yet: dive into a gas giant's clouds and find a pod.", "entries": whales})
	return cats


## The great storms (Discovery "weather:<id>" - CosmosStorms marks them): [id, title, icon (StormIcons' state), text].
const WEATHER := [
	["twister", "Twisters", "twister", "A funnel of wind reaching down from the base of a storm cloud to the ground, turning fast, carrying dust and debris round its foot. Born under the strongest storm cells, each lives a few minutes, wandering along its path, then ropes out and dies. On a sea world over water it's a waterspout; on the volcanic worlds a fire whirl, on the ice worlds a snow devil, on the dry worlds a dust devil.\n\n[b]Danger[/b]: near it the wind pulls you in and round; inside it lifts you, spins you, hurts you and throws you out. Ships flying low are dragged and battered too. Its rain-free base and its roar give it away - keep clear."],
	["cyclone", "Cyclones", "cyclone", "A great storm a third of a world across: rain bands spiralling in to a wall of cloud round a calm, clear eye, plain to see from orbit. It forms in the low latitudes, drifts west and towards the pole as it turns, deepens and dies over an hour or so.\n\n[b]On the ground[/b]: the wind rises towards the eyewall (up to about 140 km/h), the rain driven flat and torrential, lightning in the bands; then the eerie calm of the eye - and the far wall after it. The wind pushes you on foot and buffets a ship flying low."],
	["solar", "Solar storms", "solar storm", "Now and then a star flares and a storm of charged particles sweeps its system: a warning first (the flare seen, about a minute before it arrives), the storm for a couple of minutes, then its fading. Air stops it; on a world without air it reaches the ground on the sunlit side - the horizon glows, the stream of particles streaks past, the radioactivity climbs hundreds of times.\n\n[b]Danger[/b]: in the open it burns you over time, your shield first. Shelter aboard your ship, indoors, in a cave or under the ground, or go round to the night side. Radiation shielding (a Lead Lining) burns you less. Flying in it, or in open space near the star, your ship's shields take it, slowly."],
]


## Known: the entry (with its discovery key as its id); else {} (it isn't listed).
static func _gated(tree: SceneTree, key: String, entry: Dictionary) -> Dictionary:
	if Discovery.known(tree, key):
		entry["id"] = key
		return entry
	return {}


static func _add(list: Array, entry: Dictionary) -> void:
	if not entry.is_empty():
		list.append(entry)


static func _ship_entry(id: String, allegiance: String) -> Dictionary:
	var t := EnemyTypes.get_type(id)
	var shots := "single shots" if t["shots"] == 1 else "%d-shot spreads" % t["shots"]
	return {"title": t["name"], "kind": "ship", "ship": id,
		"text": "%s\n\n[i]%s[/i]\n\n[b]Hull[/b] %d   [b]Shields[/b] %d   [b]Speed[/b] %d\n[b]Damage[/b] %d per shot, %s every %.1f s\n[b]Engagement range[/b] %d   [b]Fights at[/b] ~%d" % [
			t["desc"], allegiance, t["hull"], t["shields"], t["speed"], t["damage"], shots, t["fire_interval"], t["aggro"], t["distance"]]}


## Picture for the selected entry.
class Preview extends Control:
	var entry := {}
	var _tex: Texture2D

	func show_entry(e: Dictionary) -> void:
		entry = e
		_tex = (e["texture"] if e["texture"] is Texture2D else load(e["texture"])) if e["kind"] == "texture" else null
		# Procedural planets / rocks are child nodes with their own shaders.
		for ch in get_children():
			ch.queue_free()
		if e["kind"] == "planet" and e.get("planet", "") != "":
			var pl := Planets.make_planet(Planets.spec(e["planet"]), 210.0, 0.86 / (2.3 if e["planet"] == "kronos" else 1.0))
			pl.position = Vector2(15, 15)
			add_child(pl)
		elif e["kind"] == "asteroid":
			pass   # (the old 2D rock picture: the 3D game's rocks come with the encyclopedia's rework)
		elif e["kind"] == "ship":
			# (the ship in 3D, turning: its hull as the game builds it - AssetView)
			var v: SubViewportContainer = load("res://scripts/ui/asset_view.gd").new()
			v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)
			add_child(v)
			v.show_ship(str(e.get("ship", "")))
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		draw_rect(r, NeonTheme.BG)
		draw_rect(r, Color(NeonTheme.CYAN, 0.5), false, 1.5)
		var c := size / 2.0
		match entry.get("kind", ""):
			"texture":
				var ts := _tex.get_size()
				var s := minf((size.x - 30) / ts.x, (size.y - 30) / ts.y)
				draw_texture_rect(_tex, Rect2(c - ts * s / 2.0, ts * s), false)
			"icon":
				Items.draw_icon(self, entry["icon"], r.grow(-50))
			"station":
				var col: Color = entry["color"]
				var rad := size.x * 0.32
				for side in [-1, 1]:
					draw_rect(Rect2(c + Vector2(side * rad * 0.35 if side > 0 else -rad * 1.45, -rad * 0.2), Vector2(rad * 1.1, rad * 0.4)), Color(0.12, 0.22, 0.45))
				for i in 4:
					var d := Vector2.from_angle(i * TAU / 4.0 + 0.4)
					draw_line(d * rad * 0.3 + c, d * rad * 0.9 + c, NeonTheme.TEXT_DIM, 6.0)
				draw_arc(c, rad, 0, TAU, 64, Color(0.3, 0.32, 0.37), 16.0, true)
				draw_arc(c, rad, 0, TAU, 64, NeonTheme.TEXT_DIM, 10.0, true)
				draw_circle(c, rad * 0.3, NeonTheme.TEXT_DIM)
				draw_arc(c, rad * 0.22, 0, TAU, 32, col, 3.0, true)
				draw_circle(c, rad * 0.08, col)
			"weather":
				LATE.of("StormIcons").draw(self, c, size.x * 0.6, str(entry.get("state", "")))
			"lore":
				var gold := Color(1.0, 0.82, 0.38)
				draw_arc(c, size.x * 0.4, 0, TAU, 64, Color(gold, 0.35), 2.0, true)
				Encyclopedia.draw_labrys(self, c, size.x * 0.24, gold if entry.get("unlocked", false) else Color(0.4, 0.4, 0.45))
			"planet":
				if entry.get("planet", "") != "":
					return  # drawn by the procedural planet child
				var col: Color = entry["color"]
				var rad := size.x * 0.36
				draw_circle(c, rad * 1.08, Color(col, 0.15))
				draw_circle(c, rad, col.darkened(0.55))
				draw_circle(c + Vector2(-rad, -rad) * 0.12, rad * 0.88, col.darkened(0.2))
				draw_circle(c + Vector2(-rad, -rad) * 0.25, rad * 0.6, col)


## Minoan double axe. Static so the HUD/encyclopedia can draw it too.
static func draw_labrys(ci: CanvasItem, c: Vector2, size: float, col: Color, t := 0.0) -> void:
	var s := size
	ci.draw_line(c + Vector2(0, -s * 0.9), c + Vector2(0, s * 1.1), col.darkened(0.3), s * 0.09, true)
	for side in [-1.0, 1.0]:
		var blade := PackedVector2Array([
			c + Vector2(side * s * 0.08, -s * 0.35),
			c + Vector2(side * s * 0.75, -s * 0.75),
			c + Vector2(side * s * 0.62, 0.0),
			c + Vector2(side * s * 0.75, s * 0.75),
			c + Vector2(side * s * 0.08, s * 0.35)])
		ci.draw_colored_polygon(blade, col)
		var outline := blade.duplicate()
		outline.append(blade[0])
		ci.draw_polyline(outline, col.lightened(0.4), 1.5, true)
	ci.draw_circle(c, s * 0.12, col.lightened(0.3))
	if t > 0.0:
		ci.draw_circle(c, s * (1.1 + 0.08 * sin(t * 3.0)), Color(col, 0.08))
