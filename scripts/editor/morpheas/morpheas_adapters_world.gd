class_name MorpheasAdaptersWorld
extends RefCounted
## Morpheas's adapters for the rest of the game's looks (MorpheasAdapters.all appends
## list()): the walk-in interiors, the planets (their ground, seas, clouds, air, rings,
## lakes and rivers, dug ground), the underwater life, the roads and landing fields,
## the deposits and veins, the weather, the star, the loot, the building
## kit, the empires' look board, the creatures' kit. The same contract as
## MorpheasAdapters' (its header): build(script, ctx) on a worker with the compiled copy
## of `source`, returning {surfaces, node, size, note}.
## Most sources are a look of their own (scripts/world/looks/<name>_look.gd, class
## <Name>Look: its tunables as consts at the top, one static entry point the game calls
## too); a surface may carry `xform` (where its part sits) and `instance` (instance
## uniforms) - harvest() turns a node the look builds into such surfaces.

const MMC := preload("res://scripts/world/models/mm_compat.gd")   # (MultiMeshes with custom data in the web's renderer: white colours too)
const PLANET_TYPES := ["ocean", "ice", "volcanic", "moon", "gas_giant"]
const SEA_LIFE := ["kelp", "seagrass", "coral_branch", "coral_dome", "coral_fan", "sponge", "urchin", "fish", "ray", "eel", "jelly", "reef", "coral_table", "anemone", "starfish", "weed", "tube_worms", "lantern", "vent", "turtle", "shark", "rock", "all"]
const DIGS := ["pit", "trench", "tunnel"]


static func list() -> Array:
	return _list() + _armour_entries() + _arm_entries()


## The armour on foot (EquipmentLook): an entry a piece - each helmet, each pair of arm guards, each energy shield.
const ARMOUR := {"bronze_helmet": "Bronze helmet", "crested_helmet": "Crested helmet", "visor_helmet": "Visor helmet",
	"bronze_vambraces": "Bronze vambraces", "plated_vambraces": "Plated vambraces", "buckler_field": "Buckler field", "aegis_field": "Aegis field"}
const WEARERS := ["player", "minoan", "guard", "spartan", "athenian", "mycenaean", "ionian", "cycladic", "pirate"]
## The arms on foot (WeaponLook): an entry a weapon.
const ARMS := {"bolt_pistol": "Bolt pistol", "plasma_pistol": "Plasma pistol", "marksman_rifle": "Marksman rifle", "labrys": "Labrys",
	"storm_labrys": "Storm labrys", "dory_spear": "Dory spear", "lightning_spear": "Lightning spear"}


static func _armour_entries() -> Array:
	var out: Array = []
	for item: String in ARMOUR:
		out.append({"id": "armour_" + item, "label": str(ARMOUR[item]), "category": "Items", "source": "res://scripts/world/looks/equipment_look.gd",
			"about": "A piece of armour (EquipmentLook): made on the bone it's worn on, sized to its wearer, laid out where the automaton wears it.",
			"empires": [], "params": [["wearer", "player", WEARERS]], "build": _equipment.bind(item)})
	return out


static func _arm_entries() -> Array:
	var out: Array = []
	for item: String in ARMS:
		out.append({"id": "arm_" + item, "label": str(ARMS[item]), "category": "Weapons", "source": "res://scripts/world/looks/weapon_look.gd",
			"about": "A weapon of its own (WeaponLook): on its own skeleton - its root \"grip\" where it's held, a bone for each moving piece - with its own clips. The game puts it in its wearer's hand at run time, on the \"gun\" bone (EquipRig).",
			"empires": [], "params": [], "build": _arm.bind(item)})
	return out


static func _list() -> Array:
	var emps := MorpheasAdapters.EMPIRES
	return [
		# --- Interiors ---
		{"id": "hangar", "label": "Station ports", "category": "Interiors", "source": "res://scripts/world/looks/hangar_look.gd",
			"about": "A station's port under its landing platform (HangarLook): the hall, the concourse, the rooms - services, bar, lounge, offices, stores - furnished, in the empire's look.",
			"empires": emps, "params": [["pd", 160.0, 100.0, 260.0], ["pw", 350.0, 200.0, 520.0], ["cutaway", true]], "build": _hangar},
		{"id": "ship_interior", "label": "Your ship's insides", "category": "Interiors", "source": "res://scripts/world/looks/ship_interior_look.gd",
			"about": "Your ship's rooms (ShipInteriorLook): the bridge, the quarters, the loading bay, the tail's door and its ramp.",
			"empires": [], "params": [["cutaway", true]], "build": _ship_interior},
		{"id": "trader_interior", "label": "Ships' insides", "category": "Interiors", "source": "res://scripts/world/looks/trader_interior_look.gd",
			"about": "Any ship's rooms fitted to its hull (TraderInteriorLook): the boarding bay at its stern door (an airlock: lockers, a bench, an inner door), the hold, the quarters, the bridge - a small ship: its cockpit and its bay - its hull a ghost round them.",
			"empires": emps.filter(func(e): return e != "pirates"), "params": [["hull", "trader", ["fighter", "patrol", "shuttle", "trader", "freighter", "hauler"]], ["cutaway", true]], "build": _trader_interior},
		{"id": "dungeon", "label": "Dungeons and caves", "category": "Interiors", "source": "res://scripts/world/looks/dungeon_look.gd",
			"about": "A dungeon or a cave under the ground (DungeonLook) by its seed: its rooms, corridors, torches, the stairs, the chest.",
			"empires": [], "params": [["style", "dungeon", ["dungeon", "cave"]], ["cutaway", true]], "build": _dungeon},
		# --- Planets ---
		{"id": "planet", "label": "Planets", "category": "Planets", "source": "res://scripts/world/looks/planet_look.gd",
			"about": "A world from afar (PlanetLook): its ground's material on its globe, its sea (ice, lava), clouds, air; a gas giant's bands and rings.",
			"empires": [], "params": [["type", "ocean", PLANET_TYPES], ["size", 700.0, 150.0, 1400.0], ["detail", 48.0, 16.0, 128.0]], "build": _planet},
		{"id": "planet_ground", "label": "Planet ground", "category": "Planets", "source": "res://scripts/world/space/planet_shape.gd",
			"about": "A world's height field (PlanetShape.height): continents, mountain chains, valleys, canyons, craters - the globe, or a patch of ground close up.",
			"empires": [], "params": [["type", "ocean", PLANET_TYPES.filter(func(t): return t != "gas_giant")], ["view", "globe", ["globe", "ground"]], ["size", 700.0, 150.0, 1400.0],
				["patch", 1500.0, 200.0, 6000.0]], "build": _ground},
		{"id": "waters", "label": "Lakes and rivers", "category": "Planets", "source": "res://scripts/world/looks/waters_look.gd",
			"about": "A sea world's lakes' and rivers' surfaces (WatersLook) over its PlanetWater, on its ground.",
			"empires": [], "params": [["size", 500.0, 200.0, 900.0]], "build": _waters},
		{"id": "voxels", "label": "Dug ground", "category": "Planets", "source": "res://scripts/world/looks/voxels_look.gd",
			"about": "Carved ground as voxels (VoxelsLook: surface nets) - a pit, a trench, a tunnel - on a stand-in flat world.",
			"empires": [], "params": [["dig", "pit", DIGS], ["r", 3.0, 1.0, 6.0]], "build": _voxels},
		{"id": "caves", "label": "Caves", "category": "Planets", "source": "res://scripts/world/looks/cave_look.gd",
			"about": "A cave's rock and dripstone by its kind (CaveLook): stalactites from straws to spears, stalagmites, columns, draperies, crystals - grown between a floor and a roof as the game grows them in its caverns.",
			"empires": [], "params": [], "build": _caves},
		# --- Underwater ---
		{"id": "sea_life", "label": "Sea life", "category": "Underwater", "source": "res://scripts/world/looks/underwater_look.gd",
			"about": "A sea world's life (UnderwaterLook.design_of): kelp, sea grass, corals, reef outcrops, anemones, sponges, urchins, the deep's glowing pens and vents, boulders, fish, a ray, an eel, a jellyfish, a turtle, a shark - or all of them.",
			"empires": [], "params": [["kind", "all", SEA_LIFE]], "build": _sea_life},
		# --- Roads, towns ---
		{"id": "road", "label": "Roads", "category": "Roads", "source": "res://scripts/world/looks/road_look.gd",
			"about": "A stretch of road draped on the ground (RoadLook.piece_mesh): earth with ruts, paved out of a city - on stand-in hills.",
			"empires": [], "params": [["paved", 120.0, -1.0, 400.0], ["width", 4.4, 2.0, 8.0], ["hills", 6.0, 0.0, 30.0]], "build": _road},
		{"id": "landing_field", "label": "Landing fields", "category": "Towns", "source": "res://scripts/world/looks/landing_field_look.gd",
			"about": "A town's landing pads and control tower (LandingFieldLook): the empire's paint, hazard bands, roundels, lamps.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != "" and EmpireKit.LOOKS.has(str(k))), "params": [["kind", "city", ["city", "village"]]], "build": _landing},
		{"id": "town_lamps", "label": "Town lamps", "category": "Towns", "source": "res://scripts/world/life/town_lamps.gd",
			"about": "A town's street lamps (TownLamps.place) - each empire's lamp posts, lit by night.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != ""), "params": [["kind", "city", ["city", "village"]]], "build": _lamps},
		{"id": "temple_statue", "label": "Temple statues", "category": "Towns", "source": "res://scripts/world/looks/temple_statue_look.gd",
			"about": "The god in a city's temple (TempleStatueLook - no class name; town_temple.gd keeps the temple): each empire's own - the Great Goddess, Athena, Apollo of Amyklai, Hera enthroned, Artemis of Ephesos, Apollo of Delos - on its base.",
			"empires": ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades"], "params": [["height", 7.0, 6.0, 12.0]], "build": _temple_statue},
		{"id": "harbour", "label": "Harbours", "category": "Towns", "source": "res://scripts/world/looks/harbour_look.gd",
			"about": "A coastal town's harbour (HarbourLook): the quay, the piers out to deep water, bollards, steps, warehouses, the harbourmaster's office, cargo stacks, the lighthouse, the cranes - or a village's jetty.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != ""), "params": [["kind", "harbour", ["harbour", "jetty"]], ["run", 20.0, 0.0, 84.0]], "build": _harbour},
		{"id": "sea_ships", "label": "Sea ships", "category": "Ships", "source": "res://scripts/world/looks/sea_ship_look.gd",
			"about": "The sea worlds' ships (SeaShipLook): a merchantman, a ferry (a galley with its oars) and a fishing boat - lofted hulls, decks, the sail with the empire's emblem, lanterns.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != "" and EmpireKit.LOOKS.has(str(k))), "params": [["kind", "merchant", ["merchant", "ferry", "fisher"]], ["sail", "set", ["set", "furled"]]], "build": _sea_ship},
		{"id": "river_barges", "label": "River barges", "category": "Ships", "source": "res://scripts/world/looks/hover_barge_look.gd",
			"about": "The river barges (hover_barge_look.gd - no class name): a hover barge riding over the water on its glowing pads, two thruster pods astern, its deck's rails with a gate each side, benches, the cargo bay, the helm console, the lamp mast - or a stop's sign on its landing.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != "" and EmpireKit.LOOKS.has(str(k))), "params": [["part", "barge", ["barge", "stop"]], ["glow", true]], "build": _river_barge},
		{"id": "hover_ships", "label": "Hover ships", "category": "Ships", "source": "res://scripts/world/looks/hover_ship_look.gd",
			"about": "The sea's hover vessels (hover_ship_look.gd - no class name): a hover skiff (the fishing boats), a hover freighter (its containers, the bridge tower aft) and a hover ferry (its saloon, the upper deck on its roof, the bridge) - riding over the waves on their glowing pads, thruster pods astern, rails with the gangway's gap and boarding steps, the helm console.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != "" and EmpireKit.LOOKS.has(str(k))), "params": [["kind", "merchant", ["fisher", "merchant", "ferry"]], ["glow", true]], "build": _hover_ship},
		{"id": "farm_vehicles", "label": "Farm vehicles", "category": "Ships", "source": "res://scripts/world/looks/farm_hover_look.gd",
			"about": "The farms' hover vehicles (farm_hover_look.gd - no class name): working machines of the land - a wedge-nosed armoured chassis on ducted lift fans, jets over its stern, a glass cab round the helm: a tiller (its tines astern), a harvester (its header and reel, the grain tank), a sprayer (its drum, the booms high over the rows) and a loader (a flatbed for the farms' freight: a container's clamps on its bed, a headboard) - riding on the light of their fans.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != "" and EmpireKit.LOOKS.has(str(k))), "params": [["kind", "tiller", ["tiller", "harvester", "sprayer", "loader"]], ["glow", true]], "build": _farm_vehicle},
		{"id": "farmland", "label": "Farmland", "category": "Towns", "source": "res://scripts/world/looks/farmland_look.gd",
			"about": "A city's farmland (farmland_look.gd - no class name): a field of each crop between its dry-stone walls (wheat, barley, vines, olives, greens, fallow, stubble), a farmhouse, the farm market, an olive tree.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != ""), "params": [["part", "field", ["field", "farmhouse", "market", "olive"]], ["crop", "wheat", ["wheat", "barley", "vines", "olives", "greens", "fallow", "stubble"]]], "build": _farmland},
		{"id": "farm_warehouses", "label": "Farm warehouses", "category": "Towns", "source": "res://scripts/world/looks/farm_warehouse_look.gd",
			"about": "The farms' warehouses (farm_warehouse_look.gd - no class name): a farm warehouse out among the fields and the city's warehouse at its edge - barns of the city's building kit on their terraces, a louvred lantern along the roof, the loading bay's door and arches under an awning onto a container yard, the harvest stacked there in the spaceport's containers; the hover loaders stop off the yard's edge.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != ""), "params": [["kind", "warehouse", ["warehouse", "depot"]]], "build": _farm_warehouse},
		# --- Building ---
		{"id": "build_kit", "label": "Building pieces", "category": "Building", "source": "res://scripts/world/build/build_kit.gd",
			"about": "The building kit's pieces (BuildKit.emit) - foundations, floors, walls, doors, windows, roofs, stairs - in a style and a tier; or all of them.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != ""), "params": [["piece", "all", ["all"] + BuildKit.PIECES.keys()], ["tier", 1.0, 0.0, 3.0]], "build": _build_kit},
		# --- Space ---
		{"id": "star", "label": "Stars", "category": "Space", "source": "res://scripts/world/looks/star_look.gd",
			"about": "A system's star (StarLook): its boiling sphere and glows, in its kind's colours.",
			"empires": [], "params": [["star", "yellow", Galaxy.STARS.keys()]], "build": _star},
		{"id": "gas_sky", "label": "Gas giant's air", "category": "Planets", "source": "res://scripts/world/looks/gas_sky_look.gd",
			"about": "A gas giant's air as you see it inside (GasSkyLook): the haze over the tops, the broken deck, the clear layer and its towers of cloud, the cloud sea, the deep - a small giant's ball of it, in its bands' colours.",
			"empires": [], "params": [["radius", 600.0, 200.0, 2000.0]], "build": _gas_sky},
		{"id": "loader", "label": "Cargo loader", "category": "Stations", "source": "res://scripts/world/looks/loader_look.gd",
			"about": "A station port's hover loader (LoaderLook - its file has no class name): the sled that carries the port's containers between its warehouse and your ship's cargo arm - its hull on its hover pads (their plumes of light), its clamps (open or shut), a container on its deck.",
			"empires": emps, "params": [["lift", 0.0, -0.3, 6.6], ["clamps", 1.0, 0.0, 1.0], ["container", true]], "build": _loader},
		{"id": "container", "label": "Cargo container", "category": "Stations", "source": "res://scripts/world/looks/container_look.gd",
			"about": "A cargo container (ContainerLook - no class name): what the hover loaders carry and the ships' cargo arms lift - ribbed flanks, corner castings, doors at its rear, lifting eyes, its markings; three paints (its seed).",
			"empires": emps, "params": [], "build": _container},
		{"id": "warehouse", "label": "Cargo warehouse", "category": "Stations", "source": "res://scripts/world/looks/warehouse_look.gd",
			"about": "A station port's warehouse (WarehouseLook - no class name): its walls and roof, its sliding doors (open or shut), its rack of containers (full as you like), the loaders' parking places.",
			"empires": emps, "params": [["doors", 0.0, 0.0, 1.0], ["stock", 0.6, 0.0, 1.0]], "build": _warehouse},
		{"id": "palace_station", "label": "Minoan palace station", "category": "Stations", "source": "res://scripts/world/looks/minoan_palace_station_look.gd",
			"about": "The Minoans' station (its look's file has no class name): a palace and a castle kilometres long - the bastions at its front's ends, the huge mouth between colossal red columns, the lintel's frieze and roundel, the terraces of buildings on its roof, the stepped hull under it; inside, the hall's floor of landing pads (small, medium, large) in bays between galleries of columns. The game draws the columns and lamps as instances; here they're all in one mesh.",
			"empires": [], "params": [], "build": _palace_station},
		{"id": "gas_base", "label": "Floating bases", "category": "Stations", "source": "res://scripts/world/space/cosmos_gas_base.gd",
			"about": "A gas giant's floating base (CosmosGasBase): the city deck and its refinery, the keel and intake scoops, the landing platforms, the lifter pods (gasbags or ducted lifters) on their bridges - in each empire's look.",
			"empires": emps, "params": [], "build": MorpheasAdapters._station},
		{"id": "megaship", "label": "Megaships", "category": "Ships", "source": "res://scripts/world/space/megaship.gd",
			"about": "An empire's megaship (a CosmosStation that sails): the spindle hull (one skin), its letterbox bays on both flanks with the flight decks inside, the towers and their arch, the emblems, fins and engines - 5 km long, in each empire's look.",
			"empires": emps.slice(0, 6), "params": [], "build": _megaship},
		{"id": "gas_lightning", "label": "Gas giant lightning", "category": "Planets", "source": "res://scripts/world/looks/gas_lightning_look.gd",
			"about": "A stroke of lightning in a gas giant's air (GasLightningLook): a jagged channel with forking branches - a stroke down through the layers, a crawler running sideways under the deck, a short one striking a ship.",
			"empires": [], "params": [["kind", "vertical", ["vertical", "crawler", "strike"]], ["length", 800.0, 100.0, 4000.0]], "build": _gas_lightning},
		{"id": "arachne", "label": "Arachne", "category": "Planets", "source": "res://scripts/world/looks/arachne_look.gd",
			"about": "Arachne, the spider of the gas giants' night (ArachneLook): its shadow against the clouds a stroke of lightning lights behind it - the web, the ships caught in it, the spider in one of its poses - and its red eyes.",
			"empires": [], "params": [["frame", "0", ["0", "1", "2", "3"]], ["spider size", 450.0, 100.0, 1500.0], ["light", 1.0, 0.0, 2.0], ["eyes", 1.0, 0.0, 1.0]], "build": _arachne},
		{"id": "ring_ice", "label": "Ring ice", "category": "Rocks", "source": "res://scripts/world/looks/ring_ice_look.gd",
			"about": "A patch of a ringed gas giant's rings up close (RingIceLook): small ice asteroids, thin across the ring's plane, now and then a darker rock of another kind (other minerals) - as the game streams them round you (CosmosRingFields).",
			"empires": [], "params": [["patch", 400.0, 100.0, 2000.0], ["odd_share", RingIceLook.ODD_SHARE, 0.0, 0.5]], "build": _ring_ice},
		{"id": "sky_whale", "label": "Sky whales", "category": "Fauna", "source": "res://scripts/world/looks/sky_whale_look.gd",
			"about": "A sky whale of the gas giants (SkyWhaleLook): the body, its wings and flukes, the dorsal fins or sail, the glowing tentacles - one mesh swaying and lit in its shader.",
			"empires": [], "params": [["species", "Cloud leviathan", ["Cloud leviathan", "Lantern whale", "Veil drifter"]], ["length", 240.0, 100.0, 400.0]], "build": _sky_whale},
		{"id": "triceratops", "label": "Triceratops", "category": "Fauna", "source": "res://scripts/world/looks/triceratops_look.gd",
			"about": "A triceratops sculpted as ECurve objects: one skin from the neck to the tail's tip, the skull and its hooked beak, the lower jaw, the thick frill with its ribs and knobbed rim, three horns, sunk eyes, four legs with toes and nails - scaled hide in rust, charcoal and tan.",
			"empires": [], "params": [], "build": MorpheasAdapters._ec_look},
		{"id": "trex", "label": "Tyrannosaur", "category": "Fauna", "source": "res://scripts/world/looks/trex_look.gd",
			"about": "The tyrannosaur at rest, 12 m long at its real size: one seamless skin traced from its reference sheet (tools/make_trex.py) - the deep boxed skull with its rust brow ridges and deep-set golden eyes, the mouth a little open on its teeth, scutes down the neck and back, folds at the joints, thick legs on three clawed toes - in the sheet's own olive and bronze, dark bands and a sandy belly.",
			"empires": [], "params": [], "build": _trex},
		{"id": "fish", "label": "Fish, sharks and shellfish", "category": "Fauna", "source": "res://scripts/world/looks/fish_look.gd",
			"about": "What bites on a fishing line (FishLook, Fish's species): the fish, sharks, morays, octopuses, squid, crabs and lobsters of the Greek waters - each true to the real animal, at its real size - as the catch's reveal shows it.",
			"empires": [], "params": [["species", "tsipoura", load("res://scripts/sim/fish.gd").SPECIES.keys()], ["size", 0.5, 0.0, 1.0]], "build": _fish},
		{"id": "kraken", "label": "Giant squid", "category": "Fauna", "source": "res://scripts/world/looks/kraken_look.gd",
			"about": "The giant squid that rises under the sea worlds' ships (KrakenLook, sea_kraken.gd): its mantle and fins, the head and its great eyes, eight arms and two tentacles bent in kraken.gdshader - curl them round a hull.",
			"empires": [], "params": [["curl", 0.6, 0.0, 3.2], ["writhe", 1.0, 0.0, 2.0]], "build": _kraken},
		{"id": "wreck", "label": "Shipwreck", "category": "Ships", "source": "res://scripts/world/looks/wreck_look.gd",
			"about": "A sea ship broken on the sea floor (WreckLook, sea_wrecks.gd): its bow and stern halves, the fallen mast, the loot strewn round it - amphorae, crates, copper ingots, coins - and its treasure chests.",
			"empires": CosmosTown.LOOKS.keys().filter(func(k): return str(k) != "" and EmpireKit.LOOKS.has(str(k))), "params": [["kind", "merchant", ["merchant", "ferry", "fisher"]], ["rich", false], ["age", 0.5, 0.0, 1.0]], "build": _wreck},
		{"id": "empire_kit", "label": "Empire looks", "category": "Ships", "source": "res://scripts/world/models/empire_kit.gd",
			"about": "An empire's look (EmpireKit, empire.gdshader): every zone's panel - paint, metals, lamps, screen, leather, cloth - its frieze, roundel, banner, a loft and crates.",
			"empires": emps, "params": [["kind", "hull", ["hull", "station", "inside"]]], "build": _empire_kit},
		# --- Fauna ---
		{"id": "creature", "label": "Animals' kit", "category": "Fauna", "source": "res://scripts/world/looks/creature_look.gd",
			"about": "The animals' kit (CreatureLook): a species built of shared parts - body, legs, head, horns, wings, tail - in its patterned skin.",
			"empires": [], "params": [["species", "goat", CosmosFauna.SPECIES.keys().filter(func(k): return not (CosmosFauna.SPECIES[k][11] as Dictionary).has("model"))]], "build": _creature},
		# --- Effects ---
		{"id": "fx", "label": "Particle effects", "category": "Effects", "source": "res://scripts/world/fx/fx.gd",
			"about": "A particle effect (Fx: data/effects.json's emitters - CPU particles) playing: a looping one on and on, a one-shot once a build (Reroll: again). Its numbers: Talos > Effects.",
			"empires": [], "params": [["effect", "mining_sparks", Fx.names()]], "build": _fx},
		{"id": "weather", "label": "Weather", "category": "Effects", "source": "res://scripts/world/looks/weather_look.gd",
			"about": "What falls round you (WeatherLook): rain, snow, ash, the rain's splashes - GPU particles - and a storm's lightning bolt.",
			"empires": [], "params": [["kind", "rain", ["rain", "snow", "ash", "splash", "hail", "hop", "lightning"]]], "build": _weather},
		{"id": "twister", "label": "Twister", "category": "Effects", "source": "res://scripts/world/looks/twister_look.gd",
			"about": "A twister (TwisterLook): the funnel from the cloud base to the ground - bent, boiling, streaked the way it spins - the dust at its foot and the debris it carries; a waterspout, a fire whirl, a snow devil, a dust devil.",
			"empires": [], "params": [["kind", "twister", TwisterLook.KINDS.keys()]], "build": _twister},
		{"id": "solar_storm", "label": "Solar storm", "category": "Effects", "source": "res://scripts/world/looks/solar_storm_look.gd",
			"about": "A solar storm on a world without air (SolarStormLook): the horizon's glow and curtains, the stream's streaks round you, glints on the ground, the static on your eyes.",
			"empires": [], "params": [], "build": _solar_storm},
		# --- Items ---
		{"id": "loot", "label": "Loot", "category": "Items", "source": "res://scripts/world/looks/loot_items_look.gd",
			"about": "What the dead drop, each thing as itself (loot_items_look.gd): coins, a haunch of meat, a rolled hide, bones, ore, crystals, jars, amphorae, vials, canisters, coils, boards, bales, a basket of grain, ingots, a blade, a figurine, a shield, scrolls, herbs, a tablet, a scale, a lyre, a fish, an orb, a crate, energy cells, a pistol, a helmet, an armour plate, scrap, rubble - each item in its own two colours in the game (here the palette's). Pick the thing with shape.",
			"empires": [], "params": [["shape", "coins", load("res://scripts/world/looks/loot_items_look.gd").SHAPES]], "build": MorpheasAdapters._ec_look},
		{"id": "devices", "label": "Devices", "category": "Items", "source": "res://scripts/world/looks/device_look.gd",
			"about": "The fitted devices, tools and made goods (device_look.gd): your ship's guns and systems, its modules, the automaton's weapon mods, cores, armours and passives, the tools in the toolbar, machine parts, wares, and what each spell throws - their icons are pictures of these models, and dropped goods lie on the ground as them. Pick the thing with shape.",
			"empires": [], "params": [["shape", "core", load("res://scripts/world/looks/device_look.gd").SHAPES]], "build": MorpheasAdapters._ec_look},
		# --- Minerals ---
		{"id": "deposits", "label": "Mineral deposits", "category": "Minerals", "source": "res://scripts/world/looks/deposits_look.gd",
			"about": "The outcrops on a world's ground (DepositsLook): a crystal cluster or an ore boulder, in its mineral's tint, metal and glow.",
			"empires": [], "params": [["mineral", "iron_ore", CosmosDeposits.LOOK.keys()], ["size", 2.0, 0.5, 6.0]], "build": _deposit},
		{"id": "veins", "label": "Mineral veins", "category": "Minerals", "source": "res://scripts/world/looks/veins_look.gd",
			"about": "A vein's body under the ground (VeinsLook.body) as the scanner's hologram: a glass tube along each chain under a wire cage.",
			"empires": [], "params": [["mineral", "copper_ore", CosmosDeposits.LOOK.keys()]], "build": _veins},
	]


# --- Helpers (workers) -------------------------------------------------------------------

## The parts of a node a look built (off the tree) as surfaces: every visible MeshInstance3D's
## meshes - each surface its own, placed (`xform`, relative to `root`), with its material.
static func harvest(root: Node3D, out: Array = []) -> Array:
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not _shown(mi, root):
			continue
		var xf := _rel(mi, root)
		var m: Mesh = mi.mesh
		for i in m.get_surface_count():
			var mat: Variant = mi.material_override
			if mat == null:
				mat = mi.get_surface_override_material(i)
			if mat == null:
				mat = m.surface_get_material(i)
			if mat == null:
				mat = "plain"
			var sf := {"material": mat, "xform": xf, "name": str(mi.name) + ("" if m.get_surface_count() == 1 else " %d" % i)}
			if m.get_surface_count() == 1 and (m is PrimitiveMesh or m.surface_get_primitive_type(0) == Mesh.PRIMITIVE_TRIANGLES):
				sf["mesh"] = m
			else:
				if m.surface_get_primitive_type(i) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				sf["arrays"] = m.surface_get_arrays(i)
				sf["format"] = (m as ArrayMesh).surface_get_format(i) & _KEEP if m is ArrayMesh else 0
			out.append(sf)
	return out


## (The custom channels' formats, 8 weights: what add_surface_from_arrays needs again.)
static var _KEEP: int = _keep()


static func _keep() -> int:
	var k := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	for c in 4:
		k |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	return k


static func _shown(n: Node, root: Node) -> bool:
	var at: Node = n
	while at != null and at != root:
		if at is Node3D and not (at as Node3D).visible:
			return false
		at = at.get_parent()
	return true


static func _rel(n: Node3D, root: Node3D) -> Transform3D:
	var xf := Transform3D()
	var at: Node = n
	while at != null and at != root:
		xf = (at as Node3D).transform * xf
		at = at.get_parent()
	return xf


## A node made on the worker and not handed on: freed there (off the tree).
static func _drop(n: Object) -> void:
	if n is Node:
		(n as Node).free()


## Mesh arrays of plain parts: [verts, normals, colours, indices] as an ARRAY_MAX array.
static func _arrays(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray = PackedColorArray(), ix: PackedInt32Array = PackedInt32Array()) -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = n
	if not c.is_empty():
		a[Mesh.ARRAY_COLOR] = c
	if not ix.is_empty():
		a[Mesh.ARRAY_INDEX] = ix
	return a


## A cutaway: `arrays` without the triangles wholly above `y` (the ceilings, the roofs - the rooms seen from above).
static func cutaway(arrays: Array, y: float) -> Array:
	var vs: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var ix: Variant = arrays[Mesh.ARRAY_INDEX]
	var tri := PackedInt32Array()
	if ix is PackedInt32Array and not (ix as PackedInt32Array).is_empty():
		tri = ix
	else:
		tri.resize(vs.size() - vs.size() % 3)
		for i in tri.size():
			tri[i] = i
	var keep := PackedInt32Array()
	for t in range(0, tri.size() - 2, 3):
		if minf(vs[tri[t]].y, minf(vs[tri[t + 1]].y, vs[tri[t + 2]].y)) < y:
			keep.append_array([tri[t], tri[t + 1], tri[t + 2]])
	var out := arrays.duplicate()
	out[Mesh.ARRAY_INDEX] = keep
	if keep.is_empty():
		out[Mesh.ARRAY_VERTEX] = PackedVector3Array()   # (all of it above the cut: nothing to draw, not a surface with no triangles)
	return out


## A Mesh's first surface as arrays, cut away above `y` (no cut: `y` <= -1000).
static func _cut_mesh(m: Mesh, y: float) -> Array:
	var a := m.surface_get_arrays(0)
	return cutaway(a, y) if y > -1000.0 else a


## Towards the preview's key light (MorpheasView: from (-4, 6, 5)) - the planets' shaders' `sun_dir`.
const SUN := Vector3(-0.4767, 0.7151, 0.5959)


## The surfaces' shaders lit from the preview's sun (their `sun_dir`: else the planets' night side faces the camera).
static func sunlit(sf: Array) -> Array:
	for e: Dictionary in sf:
		var m: Variant = e.get("material")
		if m is ShaderMaterial:
			(m as ShaderMaterial).set_shader_parameter("sun_dir", SUN)
		elif m is Callable:
			var f: Callable = m
			e["material"] = func() -> Variant:
				var r: Variant = f.call()
				if r is ShaderMaterial:
					(r as ShaderMaterial).set_shader_parameter("sun_dir", SUN)
				return r
	return sf


static func _emp(c: Dictionary) -> String:
	var e := str(c.get("emp", ""))
	return e if EmpireKit.LOOKS.has(e) else ""


# --- Interiors ---------------------------------------------------------------------------

static func _hangar(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := _emp(c)
	# (the station it's in, built with the same values - the port under its first small platform, made to fit it: the
	# platform's size, its pads, the lifts' depth; the station round it as a ghost, in its parts - what's changed
	# outside is changed in here, and back)
	var stn := MorpheasAdapters.station_node(load("res://scripts/world/space/cosmos_station.gd"), c)
	var pf: Dictionary = (stn.get("platforms") as Array)[1]
	var vals := AssetProps.values(s, c["params"])
	var pd := float(c["params"].get("pd", 160.0)) * (float(pf["pd"]) / (CosmosStation.PAD_SMALL + 70.0))
	var pw := float(c["params"].get("pw", 350.0)) * (float(pf["pw"]) / (CosmosStation.PAD_SMALL * 3.0 + 80.0))
	var holes := [[0.0, CosmosStation.PAD_SMALL * float(vals.get("pad_small", 1.0))]]
	if MorpheasAdapters.cage_wanted():   # (its spline cages: the port built whole - its generator records the rooms, walls and terminals as quads)
		var whole: Object = s.call("build", int(c["seed"]), {"emp": emp, "pd": pd, "pw": pw, "holes": holes, "props": vals})
		var hm := _ecm_result(whole.get_meta("ec_model") if whole != null and whole.has_meta("ec_model") else null, float(whole.get("W")) if whole != null and whole.get("W") != null else 120.0, "a station's port")
		_drop(whole)
		if not hm.is_empty():
			_drop(stn)
			return hm
	var port: Object = s.call("build", int(c["seed"]), {"emp": emp, "pd": pd, "pw": pw, "holes": holes, "props": vals, "split": true, "base": "port#1"})
	var cut := float(port.get("room_h")) - 0.1 if bool(c["params"].get("cutaway", true)) else -INF
	var sf: Array = []   # (every object of it a part of its own: its walls, pillars, lamps, crates, furniture...)
	var inside := "inside:" + (emp if emp != "" else "minoa")
	var pparts: Dictionary = port.get("parts")
	for id: String in pparts:
		var a: Array = cutaway(pparts[id], cut) if cut > -1000.0 else pparts[id]
		if a.is_empty() or a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		sf.append({"arrays": a, "material": inside, "name": "Port: " + id, "part": id})
	# (its windows: the panes CosmosHangar puts in, as one surface)
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	for g: Array in port.get("_glass"):
		var mid: Vector3 = g[0]
		var sz: Vector2 = g[1]
		var ax := Vector3(0, 0, sz.x * 0.5) if int(g[2]) == 0 else Vector3(sz.x * 0.5, 0, 0)
		var up := Vector3(0, sz.y * 0.5, 0)
		var nr := Vector3.RIGHT if int(g[2]) == 0 else Vector3.BACK
		for p in [mid - ax - up, mid + ax - up, mid + ax + up, mid - ax - up, mid + ax + up, mid - ax + up]:
			v.append(p)
			n.append(nr)
	if not v.is_empty():
		sf.append({"arrays": _arrays(v, n), "material": func(): return CosmosHangar._glass_mat(), "name": "Windows", "part": "port#1"})
	var W := float(port.get("W"))
	var H := float(port.get("H"))
	var xi := float(port.get("xi"))
	var hall_h := float(port.get("hall_h"))
	# (the hall's deck and roof - the station's own in the game, round its port: here, so it's stood on and closed over)
	var hall := EmpireKit.Mesher.new()
	hall.boxat(Vector3(H * 2.0 + 4.0, 1.0, W * 2.0), Vector3(2.0, -0.5, 0.0), EmpireKit.STEEL)
	if not bool(c["params"].get("cutaway", true)):
		hall.boxat(Vector3(H * 2.0 + 4.0, 1.0, W * 2.0), Vector3(2.0, hall_h + 0.5, 0.0), EmpireKit.IRON)
	sf.append({"arrays": hall.arrays(), "material": "inside:" + (emp if emp != "" else "minoa"), "name": "Hall deck", "part": "port#deck"})
	# (the station round it, a ghost in its parts - in the port's space)
	var inv: Transform3D = (stn.call("port_transform", 1) as Transform3D).affine_inverse()
	var tints := {}   # (a ghost a plain material: tinted with its colour - the pads' decks, the lamps)
	for mi: MeshInstance3D in stn.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh and mi.has_meta("asset_part"):
			sf.append({"mesh": mi.mesh, "material": _ghost_of(mi.material_override, tints), "xform": inv * _rel(mi, stn),
				"name": "Station: %s" % str(mi.get_meta("asset_part")), "part": str(mi.get_meta("asset_part")), "locked": true, "see_through": true})
	for pad: Dictionary in stn.get("pads"):   # (the shafts' shutters, open: the station draws them as instances)
		if (pad.get("slats", []) as Array).is_empty():
			continue   # (a pad with no shaft - a Minoan palace's, on its hall's floor)
		var sm := EmpireKit.Mesher.new()
		for e: Dictionary in pad["slats"]:
			var o: Vector2 = e["open"]
			sm.box(e["size"], Transform3D(e["basis"], (pad["at"] as Vector3) + (e["basis"] as Basis) * Vector3(o.x, o.y, 0)), EmpireKit.IRON)
		sf.append({"arrays": sm.arrays(), "material": _ghost, "xform": inv, "name": "Station: shutters %d" % int(pad["id"]), "part": "pads#%d" % int(pad["id"]),
			"locked": true, "see_through": true})
	var joints: Array = [["port#1", "port#deck", Vector3(2.0, 0.0, 0.0), Vector3(0.37, 1.0, 0.61).normalized(), Vector3.BACK]]
	joints.append_array(port.get("joints"))
	for jj: Array in stn.get("joints"):
		joints.append([jj[0], jj[1], inv * (jj[2] as Vector3), inv.basis * (jj[3] as Vector3), inv.basis * (jj[4] as Vector3)])
	_drop(stn)
	# (its lamps as the game lights it - each room's (CosmosHangar); the hall's, overhead)
	var lights: Array = []
	for l: Array in port.get("_lamps"):
		lights.append([l[0], 20.0, 1.4, {"bar": Color(1.0, 0.72, 0.45), "offices": Color(0.85, 0.92, 1.0), "lounge": Color(1.0, 0.86, 0.7)}.get(str(l[1]), Color(1.0, 0.95, 0.88))])
	for x in [-H * 0.6, 0.0, H * 0.6]:   # (the hall: lit from overhead - in the game the station's own light; here its lamps)
		for z in [-W * 0.75, -W * 0.375, 0.0, W * 0.375, W * 0.75]:
			lights.append([Vector3(x, hall_h - 4.0, z), 80.0, 2.6, Color(0.95, 0.97, 1.0)])
	return {"surfaces": sf, "size": W * 0.8, "eye": [Vector3(xi + 6.0, 1.7, 0.0), Vector3(1, -0.05, 0)], "lights": lights, "joints": joints,
		"note": "%d rooms, %d terminals, %d seats" % [(port.get("rooms") as Array).size(), (port.get("terminals") as Array).size(), (port.get("seats") as Array).size()]}


# --- Effects -----------------------------------------------------------------------------

static func _weather(s: GDScript, c: Dictionary) -> Dictionary:
	var kind := str(c["params"].get("kind", "rain"))
	var p := AssetProps.values(s, c["params"])   # (its properties: what falls, moved)
	p["kind"] = kind
	var root: Node3D = s.call("build", int(c["seed"]), p)
	if kind == "lightning":
		var sf := harvest(root)
		_drop(root)
		return {"surfaces": sf, "size": 40.0, "note": "a bolt with its branches"}
	return {"node": root, "size": 4.0, "note": "%s falling round the camera (a box %d m across)" % [kind, int(float(s.get_script_constant_map().get("BOX", 26.0)) * 2.0)]}


static func _twister(s: GDScript, c: Dictionary) -> Dictionary:
	var kind := str(c["params"].get("kind", "twister"))
	var root: Node3D = s.call("build", int(c["seed"]), {"kind": kind, "noise": Cosmos.noise_ready(), "height": 340.0, "r0": 16.0, "props": AssetProps.values(s, c["params"])})
	return {"node": root, "size": 420.0, "note": "a %s: 340 m to the cloud, 16 m across at the ground" % kind}


static func _solar_storm(s: GDScript, c: Dictionary) -> Dictionary:
	var root: Node3D = s.call("build", int(c["seed"]), {"noise": Cosmos.noise_ready(), "screen": false, "props": AssetProps.values(s, c["params"])})
	return {"node": root, "size": 30.0, "note": "the sky's glow, the stream, the glints, the static (a panel here; in the game over the whole view)"}


static func _equipment(s: GDScript, c: Dictionary, item: String) -> Dictionary:
	var pv: Dictionary = AssetProps.values(s, c["params"])
	pv["item"] = item
	var d: Dictionary = s.call("build", int(c["seed"]), pv)
	if d.get("model") is Dictionary:   # (its parts are cages now - the recorders hold no arrays: the model is the asset, always)
		return {"model": d["model"], "size": 1.6}
	var rest: Dictionary = s.get("REST")
	var rig: GDScript = load("res://scripts/world/models/equip_rig.gd")
	var sf: Array = []
	var i := 0
	for p: Dictionary in d["parts"]:
		var field := bool(p.get("field", false))
		var mat := (func(): return rig.call("field_material")) if field else (func(): return rig.call("material"))
		sf.append({"arrays": p["arrays"], "material": mat, "format": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT,
			"name": ("Field" if field else str(p["bone"]).capitalize()) + " %d" % i, "part": "p%d" % i,
			"xform": rest.get(str(p["bone"]), Transform3D()), "instance": {"charge": 1.0, "flash": 0.0} if field else {}})
		i += 1
	return {"surfaces": sf, "size": 1.6}


## A weapon (WeaponLook, as edited: `s`) on its own skeleton: its pieces skinned to their bones (in its own space, the
## grip at the origin), drawn as the game draws it (EquipRig's material), its clips played (MorpheasAnim).
static func _arm(s: GDScript, c: Dictionary, item: String) -> Dictionary:
	var d: Dictionary = s.call("build", int(c["seed"]), {"item": item})
	var em := _ecm_result(d.get("model"), maxf(0.5, float(d["span"][1]) - float(d["span"][0])) * 0.8,
		"quad cages: the root the body, each moving piece its layer - in the hand on its wearer's \"gun\" bone")
	if not em.is_empty():
		return em
	var B = load("res://scripts/world/models/android/build.gd")
	var root_name := str(s.get("ROOT"))
	var bones: Dictionary = d.get("bones", {})
	var order: PackedStringArray = B.gear_order(root_name, bones)
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var c0 := PackedFloat32Array()
	var c1 := PackedFloat32Array()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var ix := PackedInt32Array()
	for p: Dictionary in d["parts"]:
		var a: Array = p["arrays"]
		var bi := maxi(order.find(str(p.get("piece", root_name))), 0)
		var base := vs.size()
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		vs.append_array(pv)
		ns.append_array(a[Mesh.ARRAY_NORMAL])
		cs.append_array(a[Mesh.ARRAY_COLOR])
		c0.append_array(a[Mesh.ARRAY_CUSTOM0])
		for v in pv:
			c1.append_array([v.x, v.y, v.z])
			bs.append_array([bi, 0, 0, 0])
			ws.append_array([1.0, 0.0, 0.0, 0.0])
		for k: int in a[Mesh.ARRAY_INDEX]:
			ix.append(base + k)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_CUSTOM0] = c0
	arr[Mesh.ARRAY_CUSTOM1] = c1
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	arr[Mesh.ARRAY_INDEX] = ix
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], {},
		Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_CUSTOM_RGB_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var model := Node3D.new()
	model.name = item.capitalize()
	var rig := Node3D.new()
	rig.name = "Rig"
	model.add_child(rig)
	var sk: Skeleton3D = B.gear_skeleton(order, bones)
	rig.add_child(sk)
	var mi := MeshInstance3D.new()
	mi.name = item.capitalize().replace(" ", "")
	mi.mesh = mesh
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	mi.skin = B.gear_skin(order, bones)
	mi.material_override = load("res://scripts/world/models/equip_rig.gd").call("material")
	mi.extra_cull_margin = 1.0
	MorpheasAdapters.lay_down(rig)
	var clips: Dictionary = (s.get("CLIPS") as Dictionary).get(item, {})
	var out := {"node": model, "size": maxf(0.5, float(d["span"][1]) - float(d["span"][0])) * 0.8,
		"note": "%d bones (%s), %d clips, %d triangles - in the hand on its wearer's \"gun\" bone" % [order.size(), ", ".join(order), clips.size(), ix.size() / 3]}
	if not clips.is_empty():
		var ap: AnimationPlayer = B.gear_player(order, bones, clips, func(cl: String, t: float) -> Dictionary: return s.call("pose", item, cl, t))
		model.add_child(ap)
		MorpheasAdapters.add_rest_clip(ap, sk)
		out["anim"] = {"kind": "clips", "first": "rest"}
	return out


# --- Minerals ----------------------------------------------------------------------------

static func _deposit(s: GDScript, c: Dictionary) -> Dictionary:
	var mineral := str(c["params"].get("mineral", "iron_ore"))
	var look: Array = CosmosDeposits.LOOK.get(mineral, CosmosDeposits.LOOK["iron_ore"])
	var d: Dictionary = s.call("build", int(c["seed"]), AssetProps.values(s, c["params"]), true)
	var size := float(c["params"].get("size", 2.0))
	var shader: Shader = s.get_script_constant_map().get("SHADER")
	var mat := func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = shader
		return m
	var inst := {"tint": look[0], "metal": look[1], "glow": look[2]}
	var dm: Variant = d.get("crystal_model" if look[3] else "ore_model")
	if dm is Dictionary and MorpheasAdapters.cage_wanted():
		var mm := _nature_model(dm, func(o: Dictionary, _p: String) -> String: return str(o["id"]).get_slice("/", 0), size)
		return {"model": mm, "size": size * 1.4, "note": "%s: %s" % [mineral, "a crystal cluster" if look[3] else "an ore boulder"]}
	# (in its parts - AssetParts: the boulder and its side lump, or the cluster's stub and each crystal)
	var sf: Array = []
	var joints: Array = []
	if look[3]:
		var cp: Array = d["crystal_parts"]
		sf.append({"arrays": cp[0], "material": mat, "scale": size, "instance": inst, "name": "Stub", "part": "base"})
		for k in (cp[1] as Array).size():
			sf.append({"arrays": cp[1][k], "material": mat, "scale": size, "instance": inst, "name": "Crystal %d" % (k + 1), "part": "growth#%d" % (k + 1)})
		joints = d["crystal_joints"]
	else:
		var op: Array = d["ore_parts"]
		sf.append({"arrays": op[0], "material": mat, "scale": size, "instance": inst, "name": "Boulder", "part": "base"})
		sf.append({"arrays": op[1], "material": mat, "scale": size, "instance": inst, "name": "Side lump", "part": "growth"})
		joints = d["ore_joints"]
	for j: Array in joints:   # (the asset's space: as the surfaces are scaled)
		j[2] = (j[2] as Vector3) * size
	return {"surfaces": sf, "size": size * 1.4, "joints": joints,
		"note": "%s: %s" % [mineral, "a crystal cluster" if look[3] else "an ore boulder"]}


## A flat ground of its own for the veins (the planet's radius `radius`, no relief).
class FlatShape extends PlanetShape:
	func height(_d: Vector3, _cliff := true) -> float:
		return 0.0

	func water_level(_d: Vector3) -> float:
		return -INF


static func _veins(s: GDScript, c: Dictionary) -> Dictionary:
	var sh := FlatShape.new()
	sh.radius = 3000.0
	var mineral := str(c["params"].get("mineral", "copper_ore"))
	var col: Color = CosmosDeposits.LOOK.get(mineral, CosmosDeposits.LOOK["iron_ore"])[0]
	col.a = 1.0
	var d: Dictionary = s.call("build", int(c["seed"]), {"shape": sh, "start": Vector3(0, sh.radius - 6.0, 0), "color": col, "props": AssetProps.values(s, c["params"])})
	var m: ArrayMesh = d["mesh"]
	if m.get_surface_count() == 0:
		return {"error": "the vein came out empty"}
	var cm := MorpheasAdapters.model_result(d, 8.0, "%d chains, %.0f m of ore" % [(d["chains"] as Array).size(), float(d["length"])])
	if not cm.is_empty():
		return cm
	var skin := m.surface_get_arrays(0)
	var box := AABB()
	var first := true
	for v: Vector3 in skin[Mesh.ARRAY_VERTEX]:
		box = AABB(v, Vector3.ZERO) if first else box.expand(v)
		first = false
	var xf := Transform3D(Basis.IDENTITY, -box.get_center())   # (centred)
	var mats := func(i: int) -> Material:
		var hm: ShaderMaterial = (s.call("holo_mats") as Array)[i].duplicate()
		hm.set_shader_parameter("k", 1.0)   # (fully shown: the scan's moment)
		return hm
	# (in its parts - AssetParts: the lode, and each tendril its own, joined where it leaves the lode or its tendril)
	var chains: Array = d["chains"]
	var parents: Array = d.get("parents", [])
	var from: PackedInt32Array = m.get_meta("chain_from", PackedInt32Array())
	var ids: Array = []
	for i in chains.size():
		ids.append("lode" if i == 0 else "tendrils#%d" % i)
	var own := PackedInt32Array()
	own.resize((skin[Mesh.ARRAY_VERTEX] as PackedVector3Array).size())
	for i in from.size():
		var end := from[i + 1] if i + 1 < from.size() else own.size()
		for v in range(from[i], end):
			own[v] = i
	var cut := MorpheasAdapters.split_by_vertex(skin, own, chains.size())
	var sf: Array = []
	var joints: Array = []
	for i in chains.size():
		if (cut[i] as Array).is_empty():
			continue
		sf.append({"arrays": cut[i], "material": mats.bind(0), "xform": xf, "name": "Lode" if i == 0 else "Tendril %d" % i, "part": ids[i]})
		if i > 0 and i < parents.size() and int(parents[i]) >= 0 and (chains[i] as Array).size() >= 2:
			var q0: Vector4 = chains[i][0]
			var q1: Vector4 = chains[i][1]
			var a := Vector3(q0.x, q0.y, q0.z)
			joints.append([ids[int(parents[i])], ids[i], xf * a, (Vector3(q1.x, q1.y, q1.z) - a).normalized(), a.normalized()])
	for q: Dictionary in sf:   # (the skin in its own format: its custom channels)
		q["format"] = m.surface_get_format(0) & (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT | Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT | Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT | Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT)
	return {"surfaces": sf, "size": maxf(box.size.length() * 0.5, 4.0), "joints": joints, "note": "%d chains, %.0f m of ore" % [chains.size(), float(d["length"])]}


# --- More helpers (workers) -------------------------------------------------------------

## A mesh's arrays copied once per transform of a MultiMesh buffer (12 floats each, row-major:
## TRANSFORM_3D; `stride` floats an instance) - many instances as one surface.
static func bake(m: Mesh, buf: PackedFloat32Array, stride := 12) -> Array:
	var src := m.surface_get_arrays(0)
	var sv: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var sn: Variant = src[Mesh.ARRAY_NORMAL]
	var six: Variant = src[Mesh.ARRAY_INDEX]
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var ix := PackedInt32Array()
	for k in range(0, buf.size() - stride + 1, stride):
		var xf := Transform3D(Basis(Vector3(buf[k], buf[k + 4], buf[k + 8]), Vector3(buf[k + 1], buf[k + 5], buf[k + 9]), Vector3(buf[k + 2], buf[k + 6], buf[k + 10])),
			Vector3(buf[k + 3], buf[k + 7], buf[k + 11]))
		var base := v.size()
		v.append_array(xf * sv)
		if sn is PackedVector3Array and (sn as PackedVector3Array).size() == sv.size():
			var nb := xf.basis.inverse().transposed()
			for q: Vector3 in sn:
				n.append((nb * q).normalized())
		if six is PackedInt32Array and not (six as PackedInt32Array).is_empty():
			for i: int in six:
				ix.append(base + i)
	return _arrays(v, n if n.size() == v.size() else PackedVector3Array(), PackedColorArray(), ix)


## A planet record for the previews: a world of `type` (its type's first look), `size` (its 2D size: radius / 4 m).
static func _rec(type: String, size: float, seed: int) -> Dictionary:
	var tpls: Array = Planets.TYPES.get(type, Planets.TYPES["moon"])["templates"]
	return {"id": "morpheas", "system": Galaxy.HOME, "type": type, "template": tpls[absi(seed) % tpls.size()], "variant": absi(seed) % 97, "size": size, "seed": seed}


## A world's ground as a cube-sphere globe (`res` quads a face side) from `height` (a unit direction -> m):
## the terrain patches' vertex format (UV.x the height, CUSTOM0 no morph, CUSTOM1 the normal and level 0).
static func globe(height: Callable, radius: float, res: int) -> Array:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	var V := res + 1
	for f in 6:
		var ax := PlanetShape.face_axes(f)
		var base := v.size()
		var pts := PackedVector3Array()
		var hs := PackedFloat32Array()
		for j in V:
			for i in V:
				var d := PlanetShape.face_dir(ax[0], ax[1], ax[2], -1.0 + 2.0 * i / res, -1.0 + 2.0 * j / res)
				var h: float = height.call(d)
				pts.append(d * (radius + h))
				hs.append(h)
		for j in V:
			for i in V:
				var k := j * V + i
				var du := pts[mini(i + 1, res) + j * V] - pts[maxi(i - 1, 0) + j * V]
				var dv := pts[i + mini(j + 1, res) * V] - pts[i + maxi(j - 1, 0) * V]
				var nr := du.cross(dv).normalized()
				if nr.dot(pts[k]) < 0.0:
					nr = -nr
				v.append(pts[k])
				n.append(nr)
				uv.append(Vector2(hs[k], 0.0))
		for j in res:
			for i in res:
				var a := base + j * V + i
				ix.append_array([a, a + V + 1, a + 1, a, a + V, a + V + 1])
	return _ground_arrays(v, n, uv, ix)


## A square patch of ground `size` m across round unit direction `dir`, `res` quads a side:
## [arrays (relative to its middle), its middle (planet-local)].
static func patch(height: Callable, radius: float, dir: Vector3, size: float, res: int) -> Array:
	var up := dir.normalized()
	var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := up.cross(t1)
	var V := res + 1
	var pts := PackedVector3Array()
	var hs := PackedFloat32Array()
	for j in V:
		for i in V:
			var d := (up * radius + t1 * (-0.5 + float(i) / res) * size + t2 * (-0.5 + float(j) / res) * size).normalized()
			var h: float = height.call(d)
			pts.append(d * (radius + h))
			hs.append(h)
	var centre := up * (radius + float(height.call(up)))
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var ix := PackedInt32Array()
	for j in V:
		for i in V:
			var k := j * V + i
			var du := pts[mini(i + 1, res) + j * V] - pts[maxi(i - 1, 0) + j * V]
			var dv := pts[i + mini(j + 1, res) * V] - pts[i + maxi(j - 1, 0) * V]
			var nr := du.cross(dv).normalized()
			if nr.dot(pts[k]) < 0.0:
				nr = -nr
			v.append(pts[k] - centre)
			n.append(nr)
			uv.append(Vector2(hs[k], 0.0))
	for j in res:
		for i in res:
			var a := j * V + i
			ix.append_array([a, a + V + 1, a + 1, a, a + V, a + V + 1])
	return [_ground_arrays(v, n, uv, ix), centre]


static func _ground_arrays(v: PackedVector3Array, n: PackedVector3Array, uv: PackedVector2Array, ix: PackedInt32Array) -> Array:
	var c0 := PackedFloat32Array()
	c0.resize(v.size() * 4)
	var c1 := PackedFloat32Array()
	c1.resize(v.size() * 4)
	for k in v.size():
		c1[k * 4] = n[k].x
		c1[k * 4 + 1] = n[k].y
		c1[k * 4 + 2] = n[k].z
	var a := _arrays(v, n, PackedColorArray(), ix)
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_CUSTOM0] = c0
	a[Mesh.ARRAY_CUSTOM1] = c1
	return a


## A frame that stands planet-local point `p` up at the origin (its up along y).
static func _stand(p: Vector3) -> Transform3D:
	var up := p.normalized()
	var x := up.cross(Vector3.FORWARD if absf(up.z) < 0.9 else Vector3.RIGHT).normalized()
	var b := Basis(x, up, x.cross(up))
	return Transform3D(b, Vector3.ZERO).affine_inverse() * Transform3D(Basis.IDENTITY, -p)


## The surfaces of a planet's looks round its ground (PlanetLook.build's): spheres at their radii.
static func _round_ground(looks: Dictionary, r: float) -> Array:
	var sf: Array = []
	if looks.has("gas"):
		sf.append({"mesh": CosmosPlanet.unit_sphere(128, 64), "scale": r, "material": looks["gas"], "name": "Bands"})
	if looks.has("sea"):
		sf.append({"mesh": CosmosPlanet.unit_sphere(64, 32), "scale": r, "material": looks["sea"], "name": "Sea"})
	for c: Array in looks.get("clouds", []):
		sf.append({"mesh": CosmosPlanet.unit_sphere(128, 64), "scale": float(c[1]), "material": c[0], "name": "Clouds"})
	if looks.has("atmosphere"):
		sf.append({"mesh": CosmosPlanet.unit_sphere(64, 32), "scale": float(looks["atmosphere"][1]), "material": looks["atmosphere"][0], "name": "Atmosphere"})
	if not (looks.get("rings", []) as Array).is_empty():
		sf.append({"mesh": looks["rings"][0], "material": looks["rings"][1], "name": "Rings"})
	return sf


# --- Interiors (more) ---------------------------------------------------------------------

## An insides' hull round its rooms: see-through, its inner faces only (the rooms seen through it).
static func _ghost() -> Material:
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.albedo_color = Color(0.6, 0.75, 0.9, 0.12)
	m.cull_mode = BaseMaterial3D.CULL_FRONT
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	return m


static func _ship_interior(s: GDScript, c: Dictionary) -> Dictionary:
	# (the rooms laid out in the hull as the ship's properties and their own shape it - ShipInteriorLook.layout, MinoanShip.fit:
	# one set for the two - and the hull round them made from the same values)
	var vals := AssetProps.values(s, c["params"])
	if MorpheasAdapters.cage_wanted():   # (its spline cages: built whole - the split build's pieces are cut by triangle)
		var dw: Dictionary = s.call("build", int(c["seed"]), {"props": vals})
		var im := _ecm_result(dw.get("ecm"), 24.0, "%d rooms" % (dw["rooms"] as Array).size())
		if not im.is_empty():
			return im
	var d: Dictionary = s.call("build", int(c["seed"]), {"props": vals, "split": true})
	var lay: Dictionary = d["layout"]
	var floor_y := float(lay["floor"])
	var ramp: Array = lay["ramp"]
	var aft: Array = (lay["rooms"] as Array).back()
	var hinge := Transform3D(Basis.IDENTITY, Vector3(0, floor_y, float(ramp[1])))
	var down := Transform3D(Basis(Vector3.RIGHT, 0.32), Vector3.ZERO)   # (the door let down, the ramp out on it)
	var cut := -INF
	if bool(c["params"].get("cutaway", true)):   # (under the upper deck's lowest ceiling: both decks seen into - the lower through its stairwell and the lift's shaft)
		var low := INF
		for i: int in ShipInteriorLook.UPPER:
			low = minf(low, float(lay["rooms"][i][4]))
		cut = low - 0.1
	# (the rooms - their floors, walls and ribs - the door and its ramp go with the hull they're in: its shape and warp shape
	# them too; each thing in them a part of its own, set on them - fittings#throne, fittings#bed...)
	var parts := AssetParts.of(s)
	var sf: Array = []
	var joints: Array = []
	for k: String in d["pieces"]:
		var a: Array = d["pieces"][k]
		var kept: Array = cutaway(a, cut) if cut > -INF else a
		if kept[Mesh.ARRAY_INDEX] is PackedInt32Array and (kept[Mesh.ARRAY_INDEX] as PackedInt32Array).is_empty():
			continue   # (all of it over the cut)
		var id := "hull" if k == "shell" else "fittings#" + k
		sf.append({"arrays": kept, "material": "inside:minoa", "name": "Rooms" if id == "hull" else AssetParts.label_of(parts, id), "part": id})
		if id != "hull":
			joints.append(_set_in(id, a[Mesh.ARRAY_VERTEX], floor_y))
	sf.append_array([{"mesh": d["door"], "material": "hull:minoa", "xform": hinge * down, "name": "Door", "part": "hull"},
		{"mesh": d["plank"], "material": "hull:minoa", "xform": hinge * down * Transform3D(Basis.IDENTITY, Vector3(0, 0, float(aft[4]) - floor_y - 0.3)), "name": "Ramp", "part": "hull"}])
	var hull: Dictionary = MinoanShip.build(vals, true)   # (its hull round its rooms, in its parts, see-through - not picked by a click: you're working on the insides)
	for g: Dictionary in MorpheasAdapters.design_parts(s, hull, "hull:minoa", false):
		g.merge({"material": _ghost, "name": str(g["name"]) + " (ghost)", "locked": true, "see_through": true, "in_game": "hull:minoa"}, true)
		sf.append(g)
	var lights: Array = []   # (its lamps - CosmosShipInterior's: each deck's rooms, the reactor's blue, the boarding bay's)
	for l: Array in ShipInteriorLook.LIGHTS:
		lights.append([s.call("place", lay, l[0], true), l[1], l[2], l[3]])
	return {"surfaces": sf, "size": 24.0, "lights": lights, "eye": [Vector3(0, floor_y + 1.65, float(ramp[1]) - 1.0), Vector3(0, -0.05, -1)],   # (in the boarding bay, looking forward into the hold)
		"joints": (hull["joints"] as Array) + joints, "note": "%d rooms" % (lay["rooms"] as Array).size()}


## A thing's joint to the rooms it's in (`vs` its corners; `floor_y` the deck's height): stood on the deck (its foot), hung
## from the ceiling (its top), else on a wall (its back - the side wall nearer, or the wall ahead of it in the middle).
static func _set_in(id: String, vs: PackedVector3Array, floor_y: float) -> Array:
	var box := AABB(vs[0], Vector3.ZERO)
	for v in vs:
		box = box.expand(v)
	var c := box.get_center()
	if box.position.y <= floor_y + 0.08:
		return ["hull", id, Vector3(c.x, box.position.y, c.z), Vector3.UP, Vector3.FORWARD]
	if box.position.y > floor_y + 0.6 and box.end.y > floor_y + 3.2:
		return ["hull", id, Vector3(c.x, box.end.y, c.z), Vector3.DOWN, Vector3.FORWARD]
	if absf(c.x) < 0.5:
		return ["hull", id, Vector3(c.x, c.y, box.end.z), Vector3.FORWARD, Vector3.UP]
	var sx := signf(c.x)
	return ["hull", id, Vector3(box.end.x if sx > 0.0 else box.position.x, c.y, c.z), Vector3(-sx, 0, 0), Vector3.UP]


static func _trader_interior(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else Galaxy.HOME_EMPIRE
	var hk := str(c["params"].get("hull", "trader"))
	# (the hull the game gives such a ship - CosmosNpcShip.setup, CosmosHull.build, EmpireHulls.place - made from its
	# design with the ship's properties: the same set as the ship's, so its insides fit the hull as it's shaped)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	rng.randf()
	var v := absi(rng.randi()) % EmpireHulls.VARIANTS
	var reach := CosmosHull.size_of(hk, emp) * 11.0
	var big: bool = str(CosmosHull.DESIGN.get(hk, hk)) in EmpireHulls.BIG_KINDS
	var vals := AssetProps.values(s, c["params"])
	var dz := EmpireHulls.design(EmpireHulls._emp(emp), big, v, reach, vals, true)   # (in its parts: the ship's own)
	var door: Dictionary = (dz["lay"] as Dictionary).get("door", {})
	if door.is_empty():
		return {"error": "no hull to fit rooms in"}
	var args := [dz["shell"], Transform3D.IDENTITY, dz["box"], float(door["sill"]), float(door["z"]), float(door["hw"]), float(door["h"]), (dz["lay"] as Dictionary).get("hatch", {}), (dz["lay"] as Dictionary).get("ports", []), (dz["lay"] as Dictionary).get("canopy", {})]
	var out: Dictionary = s.call("build", int(c["seed"]), {"args": args, "props": vals})
	if out.is_empty():
		return {"error": "this hull's too slight for any room"}
	if out.get("mesh") is Mesh:
		var tm := _ecm_result((out["mesh"] as Mesh).get_meta("ec_model") if (out["mesh"] as Mesh).has_meta("ec_model") else null, reach * 0.9, "%d decks, %d rooms" % [(out.get("decks", []) as Array).size() + 1, (out["rooms"] as Array).size()])
		if not tm.is_empty():
			return tm
	var ds: Array = out.get("decks", [])   # (its decks over the lower one: cut over the top one - the ones under seen through its stairwells)
	var cut := (float(ds.back()["y"]) if not ds.is_empty() else float(args[3])) + 2.3 if bool(c["params"].get("cutaway", true)) else -INF
	# (the rooms go with the hull they're in - its shape and warp shape them too; the hull round them in its parts,
	# see-through, as it flies - not picked by a click: you're working on the insides)
	var sf: Array = [{"arrays": _cut_mesh(out["mesh"], cut), "material": "inside:" + emp, "name": "Rooms", "part": "hull"}]
	for g: Dictionary in MorpheasAdapters.design_parts(s, dz, "hull:" + emp, true):
		g.merge({"material": _ghost, "name": str(g["name"]) + " (ghost)", "locked": true, "see_through": true, "in_game": "hull:" + emp}, true)
		sf.append(g)
	var lit: Array = (out["rooms"] as Array).map(func(r): return [r, float(args[3])])   # (a lamp a room, deck by deck, as CosmosNpcInterior lights them)
	for d: Dictionary in ds:
		lit.append_array((d["rooms"] as Array).map(func(r): return [r, float(d["y"])]))
	return {"surfaces": sf, "joints": dz["joints"],
		"size": reach * 0.9, "eye": [Vector3(0, float(args[3]) + 1.65, float(args[4]) - 0.8), Vector3(0, -0.05, -1)],   # (in its boarding bay, looking forward)
		"lights": lit.map(func(e): return [Vector3(0, float(e[1]) + 2.0, (float(e[0][1]) + float(e[0][2])) * 0.5), maxf(float(e[0][2]) - float(e[0][1]), 6.0), 1.3,
			Color(1.0, 0.86, 0.68) if e[0][0] != "Bridge" else Color(0.85, 0.92, 1.0)]),
		"note": "%d decks, %d rooms: %s" % [ds.size() + 1, lit.size(), ", ".join(lit.map(func(e): return str(e[0][0])))]}


static func _dungeon(s: GDScript, c: Dictionary) -> Dictionary:
	var style := str(c["params"].get("style", "dungeon"))
	var vals := AssetProps.values(s, c["params"])
	# (in its parts - AssetParts: each entity a part of its own - the floor, the roof, each wall, each pillar's base,
	# shaft and capital, each torch's bracket and flame, the chest's dais, box, lid and horns, a cave's stones)
	var d: Dictionary = s.call("build", absi(int(c["seed"])) + 1, {"style": style, "props": vals, "split": true})
	var cut := float(vals.get("ceiling", CosmosDungeon.H)) - 0.3 if bool(c["params"].get("cutaway", true)) else -INF
	var parts: Dictionary = d.get("parts", {"halls": d["mesh"]})
	var sf: Array = []
	var stone := func(): return CosmosTown.material(style)
	for id: String in parts:
		var arr := _cut_mesh(parts[id], cut)
		var e := {"arrays": arr, "material": stone, "name": AssetParts.label_of(s.get_script_constant_map().get("PARTS", []), id), "part": id}
		if (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() < 3:   # (the roof, cut away whole: a ghost over the halls, seen through)
			e.merge({"arrays": _cut_mesh(parts[id], -INF), "material": _ghost, "name": str(e["name"]) + " (ghost)", "see_through": true}, true)
		sf.append(e)
	var flame := s.call("flame_material", vals) as Material
	var fparts: Dictionary = d.get("flame_parts", {"torches": d.get("flames")})
	for id: String in fparts:
		var fl: Variant = fparts[id]
		if fl is Mesh and (fl as Mesh).get_surface_count() > 0:
			sf.append({"mesh": fl, "material": flame, "name": AssetParts.label_of(s.get_script_constant_map().get("PARTS", []), id), "part": id})
	var rocks: PackedFloat32Array = d.get("rocks", PackedFloat32Array())
	var rock_mat := func(): return CosmosStation._mat(Color(0.3, 0.26, 0.22), 0.0, 0.92)
	for e: Array in d.get("rock_rooms", []):   # (a cave's boulders: a room's a part)
		if int(e[2]) - int(e[1]) >= 12:
			sf.append({"arrays": bake(CosmosPlanet.rock_mesh(), rocks.slice(int(e[1]), int(e[2]))), "material": rock_mat, "name": AssetParts.label_of(s.get_script_constant_map().get("PARTS", []), str(e[0])), "part": str(e[0])})
	if MorpheasAdapters.cage_wanted():
		var dm := _cages_of(sf, "dungeon", Callable(), 40)
		if not dm.is_empty():
			return {"model": dm, "size": CosmosDungeon.CELL * 3.0, "note": "%d rooms, %d torches" % [(d["rooms"] as Array).size(), (d["lights"] as Array).size()]}
	var first: Rect2 = (d["rooms"] as Array)[0][0] if not (d["rooms"] as Array).is_empty() else Rect2()
	var lights: Array = []
	for lp: Vector3 in d.get("lights", []):   # (its torches' light - CosmosDungeon's: all of them here)
		lights.append([lp, 12.0, 4.0, Color(1.0, 0.62, 0.3)])
	return {"surfaces": sf, "size": CosmosDungeon.CELL * 3.0, "lights": lights, "joints": d.get("joints", []), "eye": [Vector3(first.get_center().x, 1.7, first.get_center().y), Vector3(1, -0.05, 0)],
		"note": "%d rooms, %d torches" % [(d["rooms"] as Array).size(), (d["lights"] as Array).size()]}


# --- Planets ----------------------------------------------------------------------------

static func _planet(s: GDScript, c: Dictionary) -> Dictionary:
	var type := str(c["params"].get("type", "ocean"))
	var rec := _rec(type, float(c["params"].get("size", 700.0)), int(c["seed"]))
	var shape := PlanetShape.of(rec, false)
	var vals := AssetProps.values(s, c["params"])   # (its properties: PlanetLook.build tints and shapes its looks by them)
	var looks: Dictionary = s.call("build", int(c["seed"]), {"shape": shape, "type": type, "noise": Cosmos.noise_ready(), "props": vals})
	var L: Dictionary = looks.get("look", shape.look)
	var sf: Array = []
	var r := shape.radius
	if looks.has("terrain"):
		var res := clampi(int(c["params"].get("detail", 48.0)), 8, 160)
		var m: ShaderMaterial = looks["terrain"]
		m.set_shader_parameter("planet_inv", Projection.IDENTITY)
		sf.append({"arrays": globe(shape.height, r, res), "material": m, "format": CosmosPlanet.MORPH_FMT, "name": "Ground", "part": "ground"})
		if shape.sea == 1:
			var wm := CosmosWaters.sea_material(L, r)
			s.call("water_tuned", wm, vals, L)
			var sr := float(looks.get("sea_radius", r))
			var e := {"mesh": CosmosPlanet.unit_sphere(int(looks.get("sea_detail", 64)), int(looks.get("sea_detail", 64)) / 2), "scale": sr, "material": wm, "name": "Sea", "part": "sea"}
			if looks.has("sea_oblate"):
				e["xform"] = Transform3D(Basis.from_scale(Vector3(1.0, 1.0 - float(looks["sea_oblate"]), 1.0)), Vector3.ZERO)
			sf.append(e)
	sf.append_array(_round_ground(looks, r))
	# (its parts - shells round the ground's middle, each shaped about it: the sea, each cloud layer, the air)
	var joints: Array = []
	var layer := ["low", "mid", "high"]
	var ci := 0
	for e: Dictionary in sf:
		match str(e["name"]):
			"Bands":
				e["part"] = "ground"
			"Sea":
				e["part"] = "sea"
			"Clouds":
				e["part"] = "clouds#" + layer[mini(ci, 2)]
				ci += 1
				if looks.has("cloud_detail"):
					e["mesh"] = CosmosPlanet.unit_sphere(int(looks["cloud_detail"]), int(looks["cloud_detail"]) / 2)
			"Atmosphere":
				e["part"] = "atmosphere"
				if looks.has("atmo_detail"):
					e["mesh"] = CosmosPlanet.unit_sphere(int(looks["atmo_detail"]), int(looks["atmo_detail"]) / 2)
		if e.has("part") and str(e["part"]) != "ground":
			joints.append(["ground", str(e["part"]), Vector3.ZERO, Vector3.UP, Vector3.BACK])
	var far := r * (float(shape.look.get("ring_outer", 2.2)) if not (looks.get("rings", []) as Array).is_empty() else 1.15)
	return {"surfaces": sunlit(sf), "size": far, "joints": joints, "note": "%s: %s, radius %d m" % [type, str(rec["template"]), int(r)]}


static func _ground(s: GDScript, c: Dictionary) -> Dictionary:
	var type := str(c["params"].get("type", "ocean"))
	var rec := _rec(type, float(c["params"].get("size", 700.0)), int(c["seed"]))
	var sh: Object = s.new()
	sh.call("setup", rec, false)
	var vals := AssetProps.values(s, c["params"])   # (its properties: the ground's noises and relief, its sea - PlanetShape.shaped)
	sh.call("shaped", rec, vals)
	var r := float(sh.get("radius"))
	var height := func(d: Vector3) -> float: return float(sh.call("height", d))
	var game := PlanetShape.of(rec, false)   # (its material's look: the record's, its sea's colours as the properties tint them)
	var L: Dictionary = s.call("look_shaped", game.look, vals)
	var m := PlanetLook.terrain_material(L, type, game, Cosmos.noise_ready())
	m.set_shader_parameter("amp", float(sh.get("amp")))
	m.set_shader_parameter("radius", r)
	m.set_shader_parameter("sea", int(sh.get("sea")))
	m.set_shader_parameter("planet_inv", Projection.IDENTITY)
	var sea := int(sh.get("sea"))
	if str(c["params"].get("view", "globe")) == "globe":
		var sf: Array = [{"arrays": globe(height, r, 64), "material": m, "format": CosmosPlanet.MORPH_FMT, "name": "Ground", "part": "ground"}]
		var joints: Array = []
		if sea > 0:
			var sm: Material = CosmosWaters.sea_material(L, r) if sea == 1 else PlanetLook.sea_material(L, sea, r, null)
			s.call("sea_tuned", sm, vals)
			sf.append({"mesh": CosmosPlanet.unit_sphere(64, 32), "scale": r, "material": sm, "name": "Sea", "part": "sea"})
			joints.append(["ground", "sea", Vector3.ZERO, Vector3.UP, Vector3.BACK])   # (a shell round the ground's middle: shaped about it)
		return {"surfaces": sunlit(sf), "size": r * 1.1, "joints": joints, "note": "%s: radius %d m, relief %d m" % [type, int(r), int(float(sh.get("amp")))]}
	# Close up: a patch on its highest ground near the seed's spot.
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var best := Vector3.UP
	var best_h := -INF
	for i in 24:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h: float = height.call(d)
		if h > best_h:
			best_h = h
			best = d
	var size := float(c["params"].get("patch", 1500.0))
	var pc := patch(height, r, best, size, 128)
	var centre: Vector3 = pc[1]
	var xf := _stand(centre)
	var sf2: Array = [{"arrays": pc[0], "material": m, "format": CosmosPlanet.MORPH_FMT, "name": "Ground", "xform": Transform3D(xf.basis, Vector3.ZERO),
		"instance": {"patch_info": Vector4(centre.x, centre.y, centre.z, 0.0)}, "part": "ground"}]
	var joints2: Array = []
	if sea > 0:
		var water := PackedVector3Array()
		var wn := PackedVector3Array()
		var up := centre.normalized()
		var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized() * size * 0.5
		var t2 := up.cross(t1.normalized()) * size * 0.5
		var o := up * r - centre
		for p in [o - t1 - t2, o + t1 - t2, o + t1 + t2, o - t1 - t2, o + t1 + t2, o - t1 + t2]:
			water.append(p)
			wn.append(up)
		var wm := func() -> Material:
			var mm := StandardMaterial3D.new()
			mm.albedo_color = (L.get("water_shallow", Color(0.1, 0.4, 0.5)) as Color) * Color(1, 1, 1, 0.7)
			mm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mm.roughness = 0.1
			mm.cull_mode = BaseMaterial3D.CULL_DISABLED
			return mm
		sf2.append({"arrays": _arrays(water, wn), "material": wm, "xform": Transform3D(xf.basis, Vector3.ZERO), "name": "Water level", "part": "sea"})
		joints2.append(["ground", "sea", xf.basis * o, Vector3.UP, Vector3.BACK])   # (the water's level over the patch's middle)
	return {"surfaces": sunlit(sf2), "size": size * 0.5, "joints": joints2, "note": "%d m of ground round its highest point found (%d m up)" % [int(size), int(best_h)]}


static func _waters(s: GDScript, c: Dictionary) -> Dictionary:
	var rec := _rec("ocean", float(c["params"].get("size", 500.0)), int(c["seed"]))
	var shape := PlanetShape.of(rec, false)
	shape.water = PlanetWater.make(shape)
	var vals := AssetProps.values(s, c["params"])   # (its properties: WatersLook.make shapes the bodies by them, material tints them)
	var bodies: Array = s.call("build", int(c["seed"]), {"shape": shape, "props": vals})
	var r := shape.radius
	var gm := PlanetLook.terrain_material(shape.look, "ocean", shape, Cosmos.noise_ready())
	gm.set_shader_parameter("planet_inv", Projection.IDENTITY)
	var sf: Array = [{"arrays": globe(shape.height, r, 96), "material": gm, "format": CosmosPlanet.MORPH_FMT, "name": "Ground"}]
	var L := shape.look
	var w := shape.water
	var mats := [s.call("material", L, 2, vals), s.call("material", L, 3, vals)]
	var joints: Array = []
	var outflow := {}   # (a lake's id -> [its river's id, where it leaves the lake, the way downstream])
	var rivers := 0
	var lakes := 0
	for b: Array in bodies:
		var arr: Array = b[1]
		if arr.is_empty() or arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var body := 3 if str(b[0]) == "river" else 2
		# (each river's stretch and each lake a part of its own; their vertices already on the world - no placing)
		var id := ("rivers#%d" % rivers) if body == 3 else ("lakes#%d" % int(b[3]))
		sf.append({"arrays": arr, "material": mats[body - 2], "name": "River" if body == 3 else "Lake", "part": id})
		if body == 3:
			rivers += 1
			# (where it meets what it runs into: a lake below it, else the sea - its mouth, upstream into it)
			var i0 := int(b[3][0])
			var i1 := int(b[3][1])
			var at := w.pts[i1].normalized() * (w.radius + w.lvl[i1] + 0.03)
			var up := w.pts[i1].normalized()
			var dn := w.pts[i1] - w.pts[maxi(i1 - 1, i0)]
			var into := -1
			if i1 + 1 < w.pts.size():
				into = w.lake_at(w.pts[i1 + 1] / w.radius)
			joints.append(["lakes#%d" % into if into >= 0 else "sea", id, at, (-dn - up * (-dn).dot(up)).normalized(), up])
			if i0 > 0:
				var from := w.lake_at(w.pts[i0 - 1] / w.radius)
				if from >= 0 and not outflow.has(from):
					outflow[from] = [id, w.pts[i0].normalized() * (w.radius + w.lvl[i0] + 0.03), w.pts[i0].normalized()]
		else:
			lakes += 1
	if rivers + lakes == 0:
		return {"error": "this world has no lakes or rivers (another seed)"}
	for li: int in outflow:   # (a lake on the river that leaves it: at its outflow)
		var o: Array = outflow[li]
		var lc := (w.lakes[li]["dir"] as Vector3) * (w.radius + float(w.lakes[li]["level"]))
		var way := lc - (o[1] as Vector3)
		joints.append([o[0], "lakes#%d" % li, o[1], (way - (o[2] as Vector3) * way.dot(o[2])).normalized(), o[2]])
	var made := {"sea": true}
	for e: Dictionary in sf:
		made[str(e.get("part", ""))] = true
	joints = joints.filter(func(j): return made.has(str(j[0])) and made.has(str(j[1])))
	var sm: Material = s.call("sea_material", L, r, vals)
	var sd := int(vals.get("sea_detail", 64))
	var se := {"mesh": CosmosPlanet.unit_sphere(sd, sd / 2), "scale": r + float(vals.get("sea_rise", 0.0)), "material": sm, "name": "Sea", "part": "sea"}
	if float(vals.get("sea_oblate", 0.0)) != 0.0:
		se["xform"] = Transform3D(Basis.from_scale(Vector3(1.0, 1.0 - float(vals["sea_oblate"]), 1.0)), Vector3.ZERO)
	sf.append(se)
	return {"surfaces": sunlit(sf), "size": r * 1.05, "joints": joints, "note": "%d rivers, %d lakes" % [rivers, lakes]}


static func _voxels(s: GDScript, c: Dictionary) -> Dictionary:
	var sh := FlatShape.new()
	sh.radius = 3000.0
	var r := float(c["params"].get("r", 3.0))
	var kind := str(c["params"].get("dig", "pit"))
	var up := Vector3.UP
	var vals := AssetProps.values(s, c["params"])   # (its properties: VoxelsLook.plan's carves, the mesher's voxels and rim)
	var dig: Dictionary = s.call("plan", kind, r, sh.radius, vals, up, Vector3.RIGHT)
	var carves: Array = (dig["mouth"] as Array) + (dig["shaft"] as Array)
	for e: Array in carves:
		sh.add_dig(e[0], e[1], e[2])
	var C: float = s.get_script_constant_map().get("CHUNK", 8.0)
	var keys := {}
	for e: Array in carves:
		var p: Vector3 = (e[0] as Vector3) * (sh.radius + float(e[2]))
		var lo := ((p - Vector3.ONE * (float(e[1]) + 2.0)) / C).floor()
		var hi := ((p + Vector3.ONE * (float(e[1]) + 2.0)) / C).floor()
		for x in range(int(lo.x), int(hi.x) + 1):
			for y in range(int(lo.y), int(hi.y) + 1):
				for z in range(int(lo.z), int(hi.z) + 1):
					keys[Vector3i(x, y, z)] = true
	var top := up * sh.radius
	var mat := func() -> Material:
		var m := PlanetLook.terrain_material(FLORA_LOOK, "rocky", sh, null)
		m.set_shader_parameter("planet_inv", Projection.IDENTITY)
		return m
	var vox := float(vals.get("voxel_size", 0.5))
	var blocky := float(vals.get("blocky", 0.0))
	var sf: Array = []
	var ground_cy := floori(sh.radius / C) - 1   # (the chunks the ground's face runs through and above: the mouth's; below them the shaft's)
	for k: Vector3i in keys:
		var o := Vector3(k) * C
		var arr: Array = s.call("mesh_chunk", sh, o, sh.digs_near(o + Vector3.ONE * C * 0.5, C + 1.0), vox, blocky)
		if arr.is_empty():
			continue
		sf.append({"arrays": arr, "material": mat, "xform": Transform3D(Basis.IDENTITY, o - top), "instance": {"patch_info": Vector4(o.x, o.y, o.z, 0.0)},
			"name": "Chunk %d,%d,%d" % [k.x, k.y, k.z], "part": "mouth" if k.y >= ground_cy else "shaft"})
	if sf.is_empty():
		return {"error": "the carves cut nothing"}
	# (the shaft hangs under the mouth: where the first carve below the mouth's chunks meets them, straight down)
	var joints: Array = []
	if sf.any(func(e): return e["part"] == "shaft") and sf.any(func(e): return e["part"] == "mouth"):
		var e0: Array = (dig["shaft"] as Array)[0] if not (dig["shaft"] as Array).is_empty() else carves[carves.size() - 1]
		var axis := (e0[0] as Vector3) * (sh.radius + float(e0[2])) - top
		joints.append(["mouth", "shaft", Vector3(axis.x, ground_cy * C - sh.radius, axis.z), Vector3.DOWN, Vector3.RIGHT])
	return {"surfaces": sunlit(sf), "size": r * 4.0 + (r * 6.0 if kind != "pit" else 0.0), "joints": joints, "note": "a %s: %d chunks" % [kind, sf.size()]}


static func _caves(s: GDScript, c: Dictionary) -> Dictionary:
	var vals := AssetProps.values(s, c["params"])
	var got: Dictionary = s.call("build", int(c["seed"]), {"props": vals})
	var kind: String = got["kind"]
	var noise := Cosmos.noise_ready()
	var ms: Dictionary = s.call("meshes")
	var sf: Array = []
	var lit := func(m: ShaderMaterial) -> ShaderMaterial:
		m.set_shader_parameter("sky_k", 1.0)   # (the preview's sun on it, as on a cave's mouth)
		m.set_shader_parameter("planet_inv", Projection(Transform3D(Basis.IDENTITY, Vector3(0, 3000.0, 0))))   # (on a world 3 km round: its up, its beds)
		return m
	for name in ["cone", "column", "curtain", "gem"]:
		var buf: PackedFloat32Array = got["instances"][name]
		if buf.is_empty():
			continue
		var src: Array = (ms[name] as Mesh).surface_get_arrays(0)
		var vs := PackedVector3Array()
		var ns := PackedVector3Array()
		for i in range(0, buf.size(), 12):
			var t := Transform3D(Basis(Vector3(buf[i], buf[i + 4], buf[i + 8]), Vector3(buf[i + 1], buf[i + 5], buf[i + 9]), Vector3(buf[i + 2], buf[i + 6], buf[i + 10])), Vector3(buf[i + 3], buf[i + 7], buf[i + 11]))
			for v: Vector3 in src[Mesh.ARRAY_VERTEX]:
				vs.append(t * v)
			for n: Vector3 in src[Mesh.ARRAY_NORMAL]:
				ns.append((t.basis.inverse().transposed() * n).normalized())
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = vs
		arr[Mesh.ARRAY_NORMAL] = ns
		var gem: bool = name == "gem"
		sf.append({"arrays": arr, "name": name.capitalize(), "material": func() -> Material:
			var m: ShaderMaterial = s.call("gem_material", 3000.0, noise) if gem else s.call("drip_material", kind, 3000.0, noise)
			return lit.call(m)})
	for y in [-3.2, 3.6]:   # (its floor and its roof)
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		var q := PackedVector3Array([Vector3(-5.5, y, -5.5), Vector3(5.5, y, -5.5), Vector3(5.5, y, 5.5), Vector3(-5.5, y, -5.5), Vector3(5.5, y, 5.5), Vector3(-5.5, y, 5.5)])
		if y > 0.0:
			q = PackedVector3Array([q[0], q[2], q[1], q[3], q[5], q[4]])
		arr[Mesh.ARRAY_VERTEX] = q
		var nn := PackedVector3Array()
		nn.resize(6)
		nn.fill(Vector3.UP if y < 0.0 else Vector3.DOWN)
		arr[Mesh.ARRAY_NORMAL] = nn
		sf.append({"arrays": arr, "name": "Floor" if y < 0.0 else "Roof", "material": func() -> Material: return lit.call(s.call("rock_material", kind, 3000.0, noise))})
	var n_all := 0
	for name in ["cone", "column", "curtain", "gem"]:
		n_all += (got["instances"][name] as PackedFloat32Array).size() / 12
	return {"surfaces": sf, "size": 9.0, "note": "%s: %d dripstones" % [kind, n_all]}


## A stand-in world's look (land colours) for the previews that need one.
const FLORA_LOOK := {"land_low": Color(0.42, 0.36, 0.27), "land_mid": Color(0.36, 0.42, 0.24), "land_high": Color(0.4, 0.38, 0.35), "land_peak": Color(0.8, 0.8, 0.78)}


# --- Underwater -------------------------------------------------------------------------

static func _sea_life(s: GDScript, c: Dictionary) -> Dictionary:
	var sh := PlanetShape.new()
	sh.look = {"land_mid": Color(0.3, 0.45, 0.25), "land_low": Color(0.7, 0.65, 0.5)}
	var vals := AssetProps.values(s, c["params"])   # (its properties - each kind a part, AssetParts)
	vals["_split"] = true   # (its meshes made with their pieces: each separate object a part of its own)
	var dz: Dictionary = s.call("build", int(c["seed"]), {"shape": sh, "props": vals})
	var want := str(c["params"].get("kind", "all"))
	var k: Dictionary = s.get_script_constant_map()
	var plants_sh: Shader = k.get("PLANTS")
	var plant_mat := func() -> Material:
		var m := ShaderMaterial.new()
		m.shader = plants_sh
		m.set_shader_parameter("current", Vector3(0.3, 0, 0))
		return m
	var items: Array = []   # [name, arrays, material, size, custom, part]
	for p: Dictionary in dz["plants"]:
		items.append([str(p["kind"]), p["arrays"], plant_mat, float(p["h"]), Color(0.5, 0.5, 0.5, 0.5), str(p["kind"])])
	var i := 0
	for f: Dictionary in dz["fish"]:
		var sz := float(f["size"])
		items.append(["fish" if i == 0 else "fish %d" % i, f["arrays"], func(): return s.call("life_material", 0, sz, 0.0), sz, Color(0.5, 0.5, 0.5, 0.3), "fish#" + ["shoal", "reef_a", "reef_b"][mini(i, 2)]])   # (each fish its own instance of the kind)
		i += 1
	items.append(["ray", dz["ray"]["arrays"], func(): return s.call("life_material", 1, 1.0, 0.0), 2.0, null, "ray"])
	var eel_s := float(dz["eel"]["size"])
	items.append(["eel", dz["eel"]["arrays"], func(): return s.call("life_material", 2, 1.0, 0.0), eel_s, null, "eel"])
	var jl := float(dz["jelly"]["size"])
	items.append(["jelly", dz["jelly"]["arrays"], func(): return s.call("life_material", 3, jl, 0.0), jl * 2.0, Color(0.5, 0.5, 0.5, 0.3), "jelly"])
	items.append(["turtle", dz["turtle"]["arrays"], func(): return s.call("life_material", 4, 1.0, 0.0), 1.9, null, "turtle"])
	items.append(["shark", dz["shark"]["arrays"], func(): return s.call("life_material", 5, 1.0, 0.0), 1.0, null, "shark"])
	var rock_m := ShaderMaterial.new()   # (made here, not later: its tone is the boulder's colour properties')
	rock_m.shader = k.get("ROCK")
	rock_m.set_shader_parameter("tone", dz["rock_tone"])
	items.append(["rock", s.call("rock_arrays", vals), rock_m, 1.4, Color(0.5, 0.5, 0.5, 0.5), "rock"])
	var sf: Array = []
	var x := 0.0
	for it: Array in items:
		var nm := str(it[0])
		if want != "all" and not nm.begins_with(want):
			continue
		var sz := float(it[3])
		var xf := Transform3D.IDENTITY
		if want == "all":
			xf = Transform3D(Basis.IDENTITY, Vector3(x + sz * 0.5, 0, 0))
			x += maxf(sz, 1.0) + 0.8
		# (each thing its parts: the thing itself - its kind's part, or an instance of it ("fish#shoal") - and every
		# separate object on it an instance of its kind ("fish#shoal_tail", "kelp#frond0"), joined where it sits)
		var root := str(it[5])
		var kind := root.get_slice("#", 0)
		var inst := root.get_slice("#", 1) + "_" if "#" in root else ""
		for pc: Array in s.call("pieces_of", it[1]):
			var pid := root if str(pc[0]) == "" else "%s#%s%s" % [kind, inst, str(pc[0])]
			var e := {"arrays": pc[1], "material": it[2], "name": nm if str(pc[0]) == "" else "%s %s" % [nm, str(pc[0]).replace("_", " ")], "part": pid}
			if want == "all":
				e["xform"] = xf
			if it[4] != null:
				e["custom"] = it[4]
			var j: Array = pc[2]
			if not j.is_empty():
				var par := root if str(j[0]) == "" else "%s#%s%s" % [kind, inst, str(j[0])]
				e["_joint"] = [par, pid, j[1], j[2], j[3]]
			sf.append(e)
	if sf.is_empty():
		return {"error": "no %s in this sea" % want}
	if MorpheasAdapters.cage_wanted():   # (a layer each kind, an object each piece)
		var cs: Array = []
		for e: Dictionary in sf:
			var g := e.duplicate()
			g["layer"] = str(e["part"]).get_slice("#", 0)
			cs.append(g)
		var sm := _cages_of(cs, "sea_life", Callable(), 24)
		if not sm.is_empty():
			return {"model": sm, "size": (maxf(x * 0.3, 3.0) if want == "all" else 3.0), "note": "%d pieces as cages" % cs.size()}
	if want == "all":   # (the row centred)
		for e: Dictionary in sf:
			e["xform"] = (e["xform"] as Transform3D).translated(Vector3(-x * 0.5, 0, 0))
	var joints: Array = []   # (in the asset's space: where each piece sits on its thing)
	for e: Dictionary in sf:
		if e.has("_joint"):
			var j: Array = e["_joint"]
			e.erase("_joint")
			var t: Transform3D = e.get("xform", Transform3D.IDENTITY)
			joints.append([j[0], j[1], t * (j[2] as Vector3), t.basis * (j[3] as Vector3), t.basis * (j[4] as Vector3)])
	return {"surfaces": sf, "joints": joints, "size": (maxf(x * 0.3, 3.0) if want == "all" else maxf(float(items.filter(func(it): return str(it[0]).begins_with(want))[0][3]), 0.5)),
		"note": "%d kinds of plants, 3 of fish, a ray, an eel, a jellyfish" % (dz["plants"] as Array).size()}


# --- Roads, towns -----------------------------------------------------------------------

## A ground of its own for the roads: gentle hills `hills` m high.
class HillShape extends PlanetShape:
	var hills := 6.0

	func height(d: Vector3, _cliff := true) -> float:
		return hills * (0.5 + 0.5 * sin(d.x * radius / 90.0) * cos(d.z * radius / 140.0))

	func surface(d: Vector3) -> float:
		return height(d)

	func water_level(_d: Vector3) -> float:
		return -INF


static func _road(s: GDScript, c: Dictionary) -> Dictionary:
	var sh := HillShape.new()
	sh.radius = 3000.0
	sh.hills = float(c["params"].get("hills", 6.0))
	var step := CosmosRoads.STEP
	var n := 65
	var pts := PackedVector3Array()
	for i in n:
		var a := (i - n * 0.5) * step / sh.radius
		pts.append(Vector3(sin(a), cos(a), 0.12 * sin(a * 9.0)).normalized())   # (a gentle bend)
	var length := (n - 1) * step
	var paved := float(c["params"].get("paved", 120.0))
	var res: Array = s.call("build", int(c["seed"]), {"shape": sh, "pts": pts, "pave": Vector2(paved, -1.0), "length": length, "width": float(c["params"].get("width", 4.4)),
		"props": AssetProps.values(s, c["params"])})
	if res.is_empty():
		return {"error": "no road piece"}
	var centre: Vector3 = res[1]
	var L := FLORA_LOOK
	var gp := patch(sh.height, sh.radius, centre.normalized(), length * 1.05, 96)
	var gm := PlanetLook.terrain_material(L, "ocean", sh, null)
	gm.set_shader_parameter("planet_inv", Projection.IDENTITY)
	var gxf := Transform3D(Basis.IDENTITY, (gp[1] as Vector3) - centre)
	var xf := _stand(centre)
	return {"surfaces": sunlit([{"arrays": res[0], "material": func(): return s.call("material", L), "xform": Transform3D(xf.basis, Vector3.ZERO), "name": "Road", "part": "road"},
		{"arrays": gp[0], "material": gm, "format": CosmosPlanet.MORPH_FMT, "xform": Transform3D(xf.basis, Vector3.ZERO) * gxf,
			"instance": {"patch_info": Vector4((gp[1] as Vector3).x, (gp[1] as Vector3).y, (gp[1] as Vector3).z, 0.0)}, "name": "Ground"}]),
		"size": length * 0.4, "note": "%d m, paved %s" % [int(length), ("the first %d m" % int(paved)) if paved >= 0.0 else "nowhere"]}


static func _landing(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"])
	var kind := str(c["params"].get("kind", "city"))
	var seed := absi(int(c["seed"]))
	if kind == "village" and (seed / 7) % 2 == 0:
		seed += 7   # (a village with its pad: seed / 7 odd - CosmosLandingField.pads_of)
	var site := {"kind": kind, "seed": seed, "r": 420.0, "empire": emp}
	var d: Dictionary = s.call("build", seed, {"site": site, "props": AssetProps.values(s, c["params"]), "split": true})
	var sf: Array = []
	var box := AABB()
	var first := true
	for id: String in d["parts"]:   # (each part its own surfaces - a pad, a beacon, the tower: AssetParts)
		var pr: Array = d["parts"][id]
		if not (pr[0][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			sf.append({"arrays": pr[0], "material": "hull:" + emp, "name": id.capitalize(), "part": id})
			for p: Vector3 in pr[0][Mesh.ARRAY_VERTEX]:   # (framed on everything but its lamps, as the game's one deck mesh)
				box = AABB(p, Vector3.ZERO) if first else box.expand(p)
				first = false
		var la: Array = pr[1]
		if la[Mesh.ARRAY_VERTEX] != null and not (la[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			sf.append({"arrays": la, "material": func(): return CosmosTown.material(emp), "instance": {"lamp_lit": 1.0}, "name": id.capitalize() + " lamps", "part": id})
	if first:
		return {"error": "no pads on this town's ground (another seed)"}
	var off := -box.get_center() * Vector3(1, 0, 1)
	for e: Dictionary in sf:
		e["xform"] = Transform3D(Basis.IDENTITY, off)
	var joints: Array = []
	for j: Array in d["joints"]:
		joints.append([j[0], j[1], (j[2] as Vector3) + off, j[3], j[4]])
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(sf, "landing_field", Callable(), 400)
		if not tm.is_empty():
			return {"model": tm, "size": box.size.length() * 0.45, "note": "%d pads" % CosmosLandingField.pads_of(site).size()}
	return {"surfaces": sf, "size": box.size.length() * 0.45, "joints": joints,
		"note": "%d pads%s" % [CosmosLandingField.pads_of(site).size(), ", a control tower" if CosmosLandingField.tower_of(site) != null else ""]}


## A temple's god on its base (temple_statue_look.gd: draw into a town builder - the town's material, its slots).
static func _temple_statue(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp, "height": float(c["params"].get("height", 7.0))})
	var m: ArrayMesh = d["mesh"]
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of([{"mesh": m, "name": "Statue"}], "temple_statue")
		if not tm.is_empty():
			return {"model": tm, "size": m.get_aabb().size.length() * 0.6, "note": "%.1f m over its base" % (m.get_aabb().end.y - float(s.get("PLINTH")))}
	return {"surfaces": [{"mesh": m, "material": func(): return CosmosTown.material(emp), "name": "Statue"}], "size": m.get_aabb().size.length() * 0.6,
		"note": "%d triangles; %.1f m over its base" % [int(d["tris"]), m.get_aabb().end.y - float(s.get("PLINTH"))]}


static func _lamps(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"])
	var kind := str(c["params"].get("kind", "city"))
	var b := CosmosTown.Builder.new()
	b.rng.seed = int(c["seed"])
	b.emp = emp
	b.taper = float((CosmosTown.LOOKS.get(emp, CosmosTown.LOOKS[""]) as Array)[12])
	b.props = AssetProps.values(s, c["params"])
	b.split = true   # (each lamp a part of its own, each flame one on it: AssetParts)
	s.call("place", b, kind, emp)
	if b.verts.is_empty():
		return {"error": "no lamps"}
	var sf: Array = []
	var by: Dictionary = b.parts()
	for id: String in by:
		var e := {"arrays": by[id], "material": func(): return CosmosTown.material(emp), "instance": {"lamp_lit": 1.0}, "name": id.capitalize() if id != "" else "Lamps"}
		if id != "":
			e["part"] = id
		sf.append(e)
	var half: float = CosmosTown.layout(kind)["half"]
	if MorpheasAdapters.cage_wanted():   # (a lamp's posts all one object, its flames another: a street has hundreds)
		var tm := _cages_of(_joined_by(sf, func(e: Dictionary) -> String: return "Flames" if str(e.get("part", "")).begins_with("flames") else "Lamps"), "town_lamps")
		if not tm.is_empty():
			return {"model": tm, "size": half}
	return {"surfaces": sf, "joints": b.joints, "size": half, "note": "lit (as by night) - %d lamps" % sf.filter(func(e): return not str(e.get("part", "")).begins_with("flames")).size()}


static func _harbour(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var kind := str(c["params"].get("kind", "harbour"))
	var p := {"dir": Vector3.UP, "x": Vector3.RIGHT, "z": Vector3.BACK, "kind": kind, "run": float(c["params"].get("run", 20.0)), "empire": emp}
	var d: Dictionary = s.call("build", int(c["seed"]), {"port": p, "radius": 1.0e6, "empire": emp})
	var mat := func(): return CosmosTown.material(emp)
	var sf: Array = [{"arrays": d["arrays"], "material": mat, "instance": {"lamp_lit": 1.0}, "name": "Harbour"}]
	var crane: Array = s.call("crane", emp)
	var i := 0
	for cr: Array in d["cranes"]:
		sf.append({"arrays": crane, "material": mat, "name": "Crane %d" % (i + 1), "xform": Transform3D(Basis(Vector3.UP, PI * 0.5 * float(cr[1])), cr[0])})
		i += 1
	var head: float = SeaPorts.plan(p)["head"]
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(sf, "harbour")
		if not tm.is_empty():
			return {"model": tm, "size": head * 0.8, "note": "%s: %d cranes" % [kind, i]}
	return {"surfaces": sf, "size": head * 0.8, "note": "%s: %d triangles, %d cranes (lit, as by night)" % [kind, int(d["tris"]), i]}


## A look's output with its recorded cage model ("ecm" key, or its mesh's meta "ec_model") as the entry's result - or {}.
static func _ecm_result(m: Variant, size: float, note: String) -> Dictionary:
	if not MorpheasAdapters.cage_wanted() or not m is Dictionary or str((m as Dictionary).get("format", "")) != "ecm" or (m as Dictionary).get("layers", []).is_empty():
		return {}
	return {"model": m, "size": size, "note": note}


static func _loader(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp})
	var h := clampf(float(c["params"].get("lift", 0.0)), float(d["lift_min"]), float(d["lift_max"]))
	var k := 1.0 - clampf(float(c["params"].get("clamps", 1.0)), 0.0, 1.0)
	var up := Transform3D(Basis(), Vector3(0, h, 0))
	var co: Vector3 = d["clamp_open"]
	var cz: float = d["clamp_z"]
	var dz: float = d["deck_z"]
	var sf: Array = [{"mesh": d["body"], "material": "hull:" + emp, "name": "Hull", "xform": up},
		{"mesh": d["clamp"], "material": "hull:" + emp, "name": "Clamp (front)", "xform": up * Transform3D(Basis(), Vector3(0, 0, dz - cz) + co * k)},
		{"mesh": d["clamp"], "material": "hull:" + emp, "name": "Clamp (rear)", "xform": up * Transform3D(Basis(Vector3.UP, PI), Vector3(0, 0, dz + cz) + Basis(Vector3.UP, PI) * co * k)},
		{"mesh": d["plumes"], "material": func(): return s.call("plume_mat"), "name": "Plumes", "xform": up}]
	if bool(c["params"].get("container", true)):
		var cm: ArrayMesh = (load("res://scripts/world/looks/container_look.gd") as GDScript).call("mesh_of", int(c["seed"]))
		sf.append({"mesh": cm, "material": "hull:" + emp, "name": "Container (its load)", "xform": up * Transform3D(Basis(), Vector3(0, float(d["deck_h"]), dz))})
	if MorpheasAdapters.cage_wanted():
		for e: Dictionary in sf:
			e["layer"] = "Plumes" if str(e["name"]) == "Plumes" else ("Container" if str(e["name"]).begins_with("Container") else ("Clamps" if str(e["name"]).begins_with("Clamp") else "Hull"))
		var lm := _cages_of(sf, "loader", Callable(), 40)
		if not lm.is_empty():
			return {"model": lm, "size": 4.0, "note": "its deck %.1f m over its rest" % h}
	var tris := 0
	for key in ["body", "clamp"]:
		tris += (d[key] as ArrayMesh).get_faces().size() / 3
	return {"surfaces": sf, "size": 4.0, "note": "%d triangles; its deck %.1f m over its rest (%.1f .. %.1f)" % [tris, h, float(d["lift_min"]), float(d["lift_max"])]}


static func _container(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp})
	var m: ArrayMesh = d["mesh"]
	var sz: Vector3 = d["size"]
	var cm := MorpheasAdapters.model_result(d, 2.5, "%.1f x %.1f x %.1f m, %d units" % [sz.x, sz.y, sz.z, int(s.get("UNITS"))])
	if not cm.is_empty():
		return cm
	return {"surfaces": [{"mesh": m, "material": "hull:" + emp, "name": "Container"}], "size": 2.5,
		"note": "%d triangles; %.1f x %.1f x %.1f m, %d units (a box %d)" % [m.get_faces().size() / 3, sz.x, sz.y, sz.z, int(s.get("UNITS")), int(s.get("BOX_UNITS"))]}


## A station node's spline cages: the model its generator recorded (meta "ec_model" - StRec's quad cages, a layer a module),
## else its parts (each a mesh of its own, tagged) converted. Frees the node when it gives one; {} otherwise.
static func station_model(n: Node3D, c: Dictionary) -> Dictionary:
	var m: Variant = n.get_meta("ec_model") if n.has_meta("ec_model") else null
	var tm: Dictionary = {}
	if m is Dictionary and str((m as Dictionary).get("format", "")) == "ecm" and not (m as Dictionary).get("layers", []).is_empty():
		tm = m
	else:
		tm = _cages_of(_tag_parts(n, harvest(n)), "station", Callable(), 40)
	if not tm.is_empty():
		_drop(n)
	return tm


## A megaship: its station node's parts (each a mesh of its own, tagged) as one ECM of quad cages, a layer a part.
static func _megaship(s: GDScript, c: Dictionary) -> Dictionary:
	var n := MorpheasAdapters.station_node(s, c)
	var r := {"node": n, "size": float(n.get("reach")) if n.get("reach") != null else 2500.0, "joints": n.get("joints")}
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(_tag_parts(n, harvest(n)), "megaship", Callable(), 40)
		if not tm.is_empty():
			_drop(n)
			return {"model": tm, "size": r["size"], "note": "a megaship"}
	return r


static func _palace_station(s: GDScript, c: Dictionary) -> Dictionary:
	var d: Dictionary = s.call("build", int(c["seed"]), {})
	var P: Variant = d["plan"]
	var pm := _ecm_result(d.get("ecm"), float(d["reach"]), "%d pads, %d columns" % [P.pads.size(), P.columns.size()])
	if not pm.is_empty():
		return pm
	var n := {"s": 0, "m": 0, "l": 0}
	for pd: Dictionary in P.pads:
		var k := "s" if float(pd["size"]) < 100.0 else ("m" if float(pd["size"]) < 200.0 else "l")
		n[k] += 1
	return {"surfaces": [{"mesh": d["mesh"], "material": func() -> Material: return EmpireKit.mat("station", "minoa"), "name": "Station"}],
		"size": float(d["reach"]), "note": "%d triangles; %d pads (%d small, %d medium, %d large); %d columns, %d lamps" % [(d["mesh"] as ArrayMesh).get_faces().size() / 3,
			P.pads.size(), n["s"], n["m"], n["l"], P.columns.size(), P.lamps.values().reduce(func(t: int, a: Array) -> int: return t + a.size(), 0)]}


static func _warehouse(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp})
	var dk := clampf(float(c["params"].get("doors", 0.0)), 0.0, 1.0)
	var stock := clampf(float(c["params"].get("stock", 0.6)), 0.0, 1.0)
	var sf: Array = [{"mesh": d["shell"], "material": "hull:" + emp, "name": "Shell"}, {"mesh": d["rack"], "material": "hull:" + emp, "name": "Rack"}]
	for side in [-1.0, 1.0]:
		sf.append({"mesh": d["door"], "material": "hull:" + emp, "name": "Door (%s)" % ("left" if side < 0.0 else "right"), "xform": Transform3D(Basis(), s.call("leaf_at", side, dk))})
	var CL := load("res://scripts/world/looks/container_look.gd") as GDScript
	var n := int(s.get("COLS")) * int(s.get("LEVELS"))
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var shown := 0
	for k in n:
		if rng.randf() < stock:
			sf.append({"mesh": CL.call("mesh_of", k % 3), "material": "hull:" + emp, "name": "Container", "layer": "Containers", "xform": Transform3D(Basis(), s.call("slot_local", k))})
			shown += 1
	if MorpheasAdapters.cage_wanted():
		for e: Dictionary in sf:
			if str(e["name"]).begins_with("Door"):
				e["layer"] = "Doors"
		var wm := _cages_of(sf, "warehouse", Callable(), 8)   # (the containers: the first eight kept)
		if not wm.is_empty():
			return {"model": wm, "size": float(s.get("LEN")) * 0.6, "note": "%d of %d places full (8 shown)" % [shown, n]}
	var tris := 0
	for key in ["shell", "rack", "door"]:
		tris += (d[key] as ArrayMesh).get_faces().size() / 3
	return {"surfaces": sf, "size": float(s.get("LEN")) * 0.6, "note": "%d triangles; %d of %d places full; the doors %d%% open" % [tris, shown, n, roundi(dk * 100.0)]}


static func _sea_ship(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var kind := str(c["params"].get("kind", "merchant"))
	var d: Dictionary = s.call("build", int(c["seed"]), {"kind": kind, "empire": emp})
	var sf: Array = []
	var tris := 0
	var parts := [["hull", "Hull"], ["sail" if str(c["params"].get("sail", "set")) == "set" else "furled", "Sail"], ["lamps", "Lanterns"]]
	for k in (d["oars"] as Array).size():
		parts.append([k, "Oars " + ["port", "starboard"][k]])
	for pr: Array in parts:
		var arr: Array = d["oars"][pr[0]] if pr[0] is int else d[pr[0]]
		if arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var e := {"arrays": arr, "material": "hull:" + emp, "name": pr[1]}
		sf.append(e)
		tris += (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	var deck: Dictionary = d["deck"]
	var PE: GDScript = load("res://scripts/world/models/props_ec.gd")
	var rc: Dictionary = d.get("recs", {})
	if MorpheasAdapters.cage_wanted() and PE.is_rec(rc.get("hull")):   # (the cages the look laid - its own quads, not its mesh's)
		var ents: Array = [["body", "Hull", rc["hull"]], ["part:sail", "Sail", rc["sail" if str(c["params"].get("sail", "set")) == "set" else "furled"]],
			["part:lamps", "Lanterns", rc["lamps"]]]
		for k in (rc.get("oars", []) as Array).size():
			ents.append(["part:oars_" + ["port", "starboard"][k], "Oars " + ["port", "starboard"][k], rc["oars"][k]])
		var em: Dictionary = PE.model("sea_ship_" + kind, ents)
		if not (em.get("layers", []) as Array).is_empty():
			return {"model": em, "size": float(deck["len"]) * 0.7, "note": "%s: %.0f m (waterline at 0)" % [kind, float(deck["len"])]}
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(sf, "sea_ship_" + kind)
		if not tm.is_empty():
			return {"model": tm, "size": float(deck["len"]) * 0.7, "note": "%s: %.0f m (waterline at 0)" % [kind, float(deck["len"])]}
	return {"surfaces": sf, "size": float(deck["len"]) * 0.7, "note": "%s: %.0f m, %d triangles (waterline at 0)" % [kind, float(deck["len"]), tris]}


static func _river_barge(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var part := str(c["params"].get("part", "barge"))
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp, "part": part})
	var cm := MorpheasAdapters.model_result(d, 2.0 if part == "stop" else float(s.get("LEN")) * 0.6)
	if not cm.is_empty():
		return cm
	var body: Array = d["hull"] if part == "barge" else d["post"]
	var sf: Array = [{"arrays": body, "material": "hull:" + emp, "name": "Hull" if part == "barge" else "Sign"}]
	if bool(c["params"].get("glow", true)):
		sf.append({"arrays": d["glow"], "material": func(): return (load("res://scripts/world/sea/barge_meshes.gd") as GDScript).call("glow_mat"), "name": "Glow"})
	var tris := (body[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	if part == "stop":
		return {"surfaces": sf, "size": 2.0, "note": "a stop's sign: %d triangles" % tris}
	return {"surfaces": sf, "size": float(s.get("LEN")) * 0.6, "note": "%.1f m x %.1f m, hovering %.2f m, its deck %.2f m over the water; %d triangles" % [float(s.get("LEN")), float(s.get("BEAM")), float(s.get("HOVER")), float(s.get("DECK_Y")), tris]}


static func _hover_ship(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var kind := str(c["params"].get("kind", "merchant"))
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp, "kind": kind})
	var sf: Array = [{"arrays": d["hull"], "material": "hull:" + emp, "name": "Hull"}, {"arrays": d["lamps"], "material": "hull:" + emp, "name": "Lamps"}]
	if bool(c["params"].get("glow", true)):
		sf.append({"arrays": d["glow"], "material": func(): return (load("res://scripts/world/sea/barge_meshes.gd") as GDScript).call("glow_mat"), "name": "Glow"})
	var dk: Dictionary = d["deck"]
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(sf, "hover_ship_" + kind)
		if not tm.is_empty():
			return {"model": tm, "size": float(dk["len"]) * 0.6, "note": "%s: %.1f m x %.1f m" % [str(dk["title"]), float(dk["len"]), float(dk["beam"])]}
	var tris := (d["hull"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"surfaces": sf, "size": float(dk["len"]) * 0.6, "note": "%s: %.1f m x %.1f m, hovering %.2f m, its deck %.2f m over the water; %d crew places, %d seats; %d triangles" % [str(dk["title"]), float(dk["len"]), float(dk["beam"]), float(dk["hover"]), float(dk["y"]), (dk["crew"] as Array).size(), (dk["seats"] as Array).size(), tris]}


static func _farm_vehicle(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var kind := str(c["params"].get("kind", "tiller"))
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp, "kind": kind})
	var sf: Array = [{"arrays": d["hull"], "material": "hull:" + emp, "name": "Hull"}]
	var cm := MorpheasAdapters.model_result(d, float((d["deck"] as Dictionary)["len"]) * 0.6, str((d["deck"] as Dictionary)["title"]))
	if not cm.is_empty():
		return cm
	if bool(c["params"].get("glow", true)):
		sf.append({"arrays": d["glow"], "material": func(): return (load("res://scripts/world/sea/barge_meshes.gd") as GDScript).call("glow_mat"), "name": "Glow"})
	var dk: Dictionary = d["deck"]
	var tris := (d["hull"][Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return {"surfaces": sf, "size": float(dk["len"]) * 0.6, "note": "%s: %.1f m x %.1f m, hovering %.2f m over the ground, its deck %.2f m; %d triangles" % [str(dk["title"]), float(dk["len"]), float(dk["beam"]), float(dk["hover"]), float(dk["y"]), tris]}


## A nature cage model `m` (ECM, one layer "body") regrouped: a layer for each name `key` (Callable(object) -> layer id; the
## display name its id capitalised) gives, objects ids prefixed `pre` (several models joined: `more` - [model, prefix]...),
## scaled `k` about the origin and moved `at` (layers keep the object xf: baked into each object's own `xf`).
static func _nature_model(m: Dictionary, key: Callable, k := 1.0, pre := "", more := []) -> Dictionary:
	var ECMc: GDScript = load("res://scripts/world/ecurve/ec_model.gd")
	var layers := {}
	var order: Array = []
	var taken := {}
	var srcs: Array = [[m, pre]]
	srcs.append_array(more)
	for sr: Array in srcs:
		for L: Dictionary in (sr[0] as Dictionary).get("layers", []):
			for o: Dictionary in L["objects"]:
				var lid := str(key.call(o, str(sr[1])))
				if not layers.has(lid):
					layers[lid] = ECMc.call("layer", lid, lid.replace("_", " ").capitalize(), [])
					order.append(lid)
				var id := str(sr[1]) + str(o["id"]).get_file()
				var n := 2
				var base := id
				while taken.has(id):
					id = "%s.%d" % [base, n]
					n += 1
				taken[id] = true
				o["id"] = id
				o["name"] = id
				if k != 1.0:
					o["xf"] = Transform3D(Basis.from_scale(Vector3(k, k, k)), Vector3.ZERO) * (o["xf"] as Transform3D)
				(layers[lid]["objects"] as Array).append(o)
	var ls: Array = []
	for lid in order:
		ls.append(layers[lid])
	return ECMc.call("make", str(m.get("name", "")), ls)


## The layer a flora cage object goes in: its kind (id "body/<kind>[_loft<n>]"), wood for bark.
static func _flora_layer(o: Dictionary, pre := "") -> String:
	var kd := str(o["id"]).get_file().get_slice("_loft", 0)
	return pre + ("wood" if kd == "bark" else "leaves" if kd == "leaf" else "cards" if kd == "card" else kd)


## Surfaces `sf` (each {arrays | mesh, name, part?, xform?, layer?}) as one ECM of quad cages (TownEC.cages: flat quads at level 0, rings
## of the fewest points; a lone triangle three quads), a layer a `layer` / `part` / name, an object each surface, its `xform` baked in.
## `mat_of` (Callable(Color) -> material id) for a look with its own colour code; `cap` the most instances of one surface kept.
static func _cages_of(sf: Array, name: String, mat_of := Callable(), cap := 12) -> Dictionary:
	var TE: GDScript = load("res://scripts/world/life/town_ec.gd")
	var objs: Array = []
	var seen := {}
	var flat: Array = []
	for f: Dictionary in sf:
		if f.get("mesh") is ArrayMesh:
			for k in (f["mesh"] as ArrayMesh).get_surface_count():
				var g := f.duplicate()
				g["arrays"] = (f["mesh"] as ArrayMesh).surface_get_arrays(k)
				flat.append(g)
		else:
			flat.append(f)
	for f: Dictionary in flat:
		var arr: Variant = f.get("arrays")
		if not arr is Array or arr.size() < Mesh.ARRAY_MAX or arr[Mesh.ARRAY_VERTEX] == null or (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			continue
		var nm := str(f.get("name", "part"))
		seen[nm] = int(seen.get(nm, 0)) + 1
		if f.has("xform") and int(seen[nm]) > cap:
			continue
		var a: Array = (arr as Array).duplicate()
		if f.has("xform"):
			var xf: Transform3D = f["xform"]
			var vs: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
			for i in vs.size():
				vs[i] = xf * vs[i]
			a[Mesh.ARRAY_VERTEX] = vs
			if a[Mesh.ARRAY_NORMAL] != null:
				var ns: PackedVector3Array = (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).duplicate()
				var nb := xf.basis.inverse().transposed()
				for i in ns.size():
					ns[i] = (nb * ns[i]).normalized()
				a[Mesh.ARRAY_NORMAL] = ns
		var weld := PackedInt32Array()
		if a[Mesh.ARRAY_INDEX] == null:
			var ix := PackedInt32Array()
			for i in (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size():
				ix.append(i)
			a[Mesh.ARRAY_INDEX] = ix
			weld = _weld_of(a[Mesh.ARRAY_VERTEX])   # (each triangle its own corners: paired into quads by place, 2026-12-11)
		var lid := str(f.get("layer", f.get("part", nm))).validate_node_name().replace("#", "_")
		var oid := "%s.%d" % [nm.validate_node_name(), seen[nm]] if int(seen[nm]) > 1 else nm.validate_node_name()
		var o := {"name": oid, "threads": false, "game": false, "layer_of": func(_p: String) -> String: return "part:" + lid,
			"object_of": func(_p: String) -> String: return oid}
		if mat_of.is_valid():
			o["mat_of"] = mat_of
		if not weld.is_empty():
			o["weld"] = weld
		objs.append_array((TE.cages(a, [], o) as Dictionary)["objects"])
	return TE.call("model", objs, name) if not objs.is_empty() else {}


## Each vertex of `vs` -> the id of its place (welded on a 0.1 mm grid): a non-indexed mesh's shared corners found.
static func _weld_of(vs: PackedVector3Array) -> PackedInt32Array:
	var ids := {}
	var w := PackedInt32Array()
	w.resize(vs.size())
	for i in vs.size():
		var k := Vector3i((vs[i] * 1e4).round())
		var id: int = ids.get(k, -1)
		if id < 0:
			id = ids.size()
			ids[k] = id
		w[i] = id
	return w


## Surfaces `sf` joined into one a key `key` (Callable(surface) -> name) gives: their arrays appended (vertices, normals, colours, indices).
static func _joined_by(sf: Array, key: Callable) -> Array:
	var by := {}
	var order: Array = []
	for e: Dictionary in sf:
		var k := str(key.call(e))
		if not by.has(k):
			by[k] = {"arrays": [], "name": k}
			(by[k]["arrays"] as Array).resize(Mesh.ARRAY_MAX)
			by[k]["arrays"][Mesh.ARRAY_VERTEX] = PackedVector3Array()
			by[k]["arrays"][Mesh.ARRAY_NORMAL] = PackedVector3Array()
			by[k]["arrays"][Mesh.ARRAY_COLOR] = PackedColorArray()
			by[k]["arrays"][Mesh.ARRAY_INDEX] = PackedInt32Array()
			order.append(k)
		var a: Array = by[k]["arrays"]
		var src: Array = e["arrays"]
		var vs: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
		if vs.is_empty():
			continue
		var av: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base := av.size()
		av.append_array(vs)
		a[Mesh.ARRAY_VERTEX] = av
		var nn: PackedVector3Array = src[Mesh.ARRAY_NORMAL] if src[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
		nn = nn.duplicate()
		nn.resize(vs.size())
		var an: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		an.append_array(nn)
		a[Mesh.ARRAY_NORMAL] = an
		var cc: PackedColorArray = src[Mesh.ARRAY_COLOR] if src[Mesh.ARRAY_COLOR] != null else PackedColorArray()
		cc = cc.duplicate()
		cc.resize(vs.size())
		var ac: PackedColorArray = a[Mesh.ARRAY_COLOR]
		ac.append_array(cc)
		a[Mesh.ARRAY_COLOR] = ac
		var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var ai: PackedInt32Array = a[Mesh.ARRAY_INDEX]
		for i in ix:
			ai.append(i + base)
		a[Mesh.ARRAY_INDEX] = ai
	return order.map(func(k): return by[k])

## The farm shader's face kinds (COLOR.a * 8) as the building materials: a material a kind.
static func _farm_mat(col: Color) -> String:
	return (load("res://scripts/world/life/town_ec.gd") as GDScript).call("slot_mat", [0, 1, 2, 3, 4, 5, 6, 7, 2, 4, 2, 1, 7, 3, 7, 0][clampi(int(col.a * 16.0), 0, 15)])


## A tree's arrays for a place `t` that only its vertices are moved to: where its leaves grow from (CUSTOM0) moved too -
## else the shader draws every leaf from the asset's middle, in streaks.
static func _tree_at(arr: Array, t: Transform3D) -> Array:
	if not arr[Mesh.ARRAY_CUSTOM0] is PackedFloat32Array:
		return arr
	var out := arr.duplicate()
	var cu := PackedFloat32Array(arr[Mesh.ARRAY_CUSTOM0])
	for i in range(0, cu.size() - 3, 4):
		var p := t * Vector3(cu[i], cu[i + 1], cu[i + 2])
		cu[i] = p.x
		cu[i + 1] = p.y
		cu[i + 2] = p.z
	out[Mesh.ARRAY_CUSTOM0] = cu
	return out


static func _farmland(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var part := str(c["params"].get("part", "field"))
	var d: Dictionary = s.call("build", int(c["seed"]), {"empire": emp, "part": part, "crop": str(c["params"].get("crop", "wheat"))})
	if d.has("building") and MorpheasAdapters.cage_wanted():
		var tm := _cages_of([{"arrays": d["building"]["arrays"], "name": part.capitalize()}], part)
		if not tm.is_empty():
			return {"model": tm, "size": 9.0}
	if d.has("building"):
		var b: Dictionary = d["building"]
		var fsf: Array = [{"arrays": b["arrays"], "material": func(): return CosmosTown.material(emp), "name": part.capitalize()}]
		var yd: Dictionary = d.get("yard", {})
		if not yd.is_empty():   # (what stands about it - farm_yard.gd)
			fsf.append({"arrays": yd["arrays"], "material": func(): return (s.call("material") as Material), "name": "Yard"})
			for t: Transform3D in yd["trees"]:
				fsf.append({"arrays": _tree_at(s.call("olive_tree", str(yd["tree"])), t), "format": FloraLods.FMT, "custom": Color(60.0, 100000.0, 0.0, 0.0), "material": func(): return (s.call("tree_material") as Material), "xform": t, "name": "Tree"})
		return {"surfaces": fsf, "size": 9.0,
			"note": "%s: %d solid blocks, %d doors" % [part, (b["solids"] as Array).size(), (b["doors"] as Array).size()]}
	var mat := func(): return (s.call("material") as Material)
	var tmat := func(): return (s.call("tree_material") as Material)
	var sf: Array = [{"arrays": d["far"], "material": mat if part == "field" else tmat, "format": 0 if part == "field" else FloraLods.FMT, "name": "Field" if part == "field" else "Olive tree"}]
	if part != "field":
		sf[0]["custom"] = Color(60.0, 100000.0, 0.0, 0.0)   # (its size: its closest level from anywhere in the view)
	var nr: Array = d.get("near", [])
	if nr.size() == Mesh.ARRAY_MAX and not (nr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		sf.append({"arrays": nr, "material": mat, "name": "Walls and rows"})
	var tree: Array = s.call("olive_tree")
	for t: Transform3D in d.get("trees", []):
		sf.append({"arrays": _tree_at(tree, t), "format": FloraLods.FMT, "custom": Color(60.0, 100000.0, 0.0, 0.0), "material": tmat, "xform": t, "name": "Olive tree"})
	if MorpheasAdapters.cage_wanted():   # (cages: every face a quad of the farm's kinds; a sample of the trees and of each plant's rows)
		var cs: Array = []
		for e: Dictionary in sf:
			var e2 := e.duplicate()
			e2["layer"] = "olives" if str(e["name"]) == "Olive tree" else ("field" if str(e["name"]) in ["Field", "Walls and rows"] else str(e["name"]))
			cs.append(e2)
		for k in (d.get("canopy", []) as Array).size():
			cs.append({"arrays": d["canopy"][k], "name": "Canopy", "layer": "canopy"})
		for k in (d.get("hedges", []) as Array).size():
			cs.append({"arrays": d["hedges"][k], "name": "Hedges", "layer": "hedges"})
		for pl: Dictionary in d.get("plants", []):
			var blocks: Array = pl.get("blocks", [])
			var bf: PackedFloat32Array = blocks[0] if not blocks.is_empty() else PackedFloat32Array()
			for i in mini(bf.size() / 12, 12):
				var o := i * 12
				var xf := Transform3D(Basis(Vector3(bf[o], bf[o + 4], bf[o + 8]), Vector3(bf[o + 1], bf[o + 5], bf[o + 9]), Vector3(bf[o + 2], bf[o + 6], bf[o + 10])), Vector3(bf[o + 3], bf[o + 7], bf[o + 11]))
				cs.append({"arrays": (load("res://scripts/world/looks/farm_plants.gd") as GDScript).call("plant", str(pl["mesh"])), "xform": xf, "name": "Plant " + str(pl["mesh"]), "layer": "plants"})
		var tm := _cages_of(cs, "farmland", Callable(MorpheasAdaptersWorld, "_farm_mat"))
		if not tm.is_empty():
			return {"model": tm, "size": 40.0 if part == "field" else 3.0, "note": "%s: a sample of the plants and %d olive trees" % [part, mini(12, (d.get("trees", []) as Array).size())]}
	return {"surfaces": sf, "size": 40.0 if part == "field" else 3.0, "note": "%s: %d olive trees" % [part if part != "field" else str(c["params"].get("crop", "wheat")), (d.get("trees", []) as Array).size()]}

static func _farm_warehouse(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var kind := str(c["params"].get("kind", "warehouse"))
	var b: Dictionary = (s.call("build", int(c["seed"]), {"empire": emp, "kind": kind}) as Dictionary)["building"]
	var BX := load("res://scripts/world/looks/container_look.gd") as GDScript
	var sf: Array = [{"arrays": b["arrays"], "material": func(): return CosmosTown.material(emp), "name": "Warehouse" if kind == "warehouse" else "City warehouse"}]
	var stack: Array = b.get("stack", [])
	for i in stack.size():
		sf.append({"arrays": BX.call("arrays_of", int(b["styles"][i])), "material": func(): return BX.call("material"), "xform": stack[i], "name": "Container"})
	if MorpheasAdapters.cage_wanted():
		var cs: Array = []
		for e: Dictionary in sf:
			var e2 := e.duplicate()
			e2["layer"] = "containers" if str(e["name"]) == "Container" else "building"
			cs.append(e2)
		var tm := _cages_of(cs, "farm_warehouse", Callable(), 40)
		if not tm.is_empty():
			return {"model": tm, "size": 16.0 if kind == "warehouse" else 22.0, "note": "%s: %d containers in its yard" % [kind, stack.size()]}
	return {"surfaces": sf, "size": 16.0 if kind == "warehouse" else 22.0,
		"note": "%s: %d solid blocks, %d doors, %d containers in its yard" % [kind, (b["solids"] as Array).size(), (b["doors"] as Array).size(), stack.size()]}


static func _build_kit(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var tier := clampi(int(c["params"].get("tier", 1.0)), 0, 3)
	var want := str(c["params"].get("piece", "all"))
	var ids: Array = BuildKit.PIECES.keys() if want == "all" else [want]
	var b := CosmosTown.Builder.new()
	var v := AssetProps.values(s, c["params"])
	b.props = v
	b.split = true
	var cols := ceili(sqrt(float(ids.size())))
	var gap := 9.0
	var i := 0
	var wear: float = [1.0, 0.6, 0.4, 0.1][clampi(int(v.get("kit_wear", 0)), 0, 3)]
	for id in ids:
		var at := Vector3((i % cols) * gap - (cols - 1) * gap * 0.5, 0.0, (i / cols) * gap - (cols - 1) * gap * 0.5) if ids.size() > 1 else Vector3.ZERO
		var pc := {"t": id, "s": emp, "m": tier, "p": [at.x, 0.0, at.z], "c": int(v.get("kit_paint", 0)), "r": int(v.get("kit_turn", 0))}
		if wear < 1.0:   # (worn: its toughness part gone)
			pc["hp"] = BuildKit.hp_of(str(id), tier) * wear
		b.use("%s#%s" % [BuildKit.KIND_OF.get(str(BuildKit.info(str(id)).get("cat", "")), "furniture"), id])
		s.call("emit", b, pc, false, true)
		i += 1
	if b.verts.is_empty():
		return {"error": "%s made no faces" % want}
	var sf: Array = []
	var by: Dictionary = b.parts()
	for pid: String in by:
		sf.append({"arrays": by[pid], "material": func(): return CosmosTown.material(emp, true), "name": pid, "part": pid})
	if MorpheasAdapters.cage_wanted():
		var tm := MorpheasAdapters._town_cages(sf, emp)
		if not tm.is_empty():
			return {"model": tm, "size": (cols * gap * 0.6) if ids.size() > 1 else 5.0, "note": "%d piece(s), %s, tier %s" % [ids.size(), emp, str(tier)]}
	return {"surfaces": sf, "joints": [],
		"size": (cols * gap * 0.6) if ids.size() > 1 else 5.0, "note": "%d piece(s), %s, tier %s" % [ids.size(), emp, str(tier)]}


# --- Space ------------------------------------------------------------------------------

static func _star(s: GDScript, c: Dictionary) -> Dictionary:
	var kind := str(c["params"].get("star", "yellow"))
	var t: Dictionary = Galaxy.STARS.get(kind, Galaxy.STARS["yellow"])
	var radius := float(t["radius"]) * CosmosStar.SIZE_TO_R
	var root: Node3D = s.call("build", int(c["seed"]), {"radius": radius, "color": t["color"], "spec": {}, "noise": Cosmos.noise_ready(), "props": AssetProps.values(s, c["params"])})
	var sf := _tag_parts(root, harvest(root))
	_drop(root)
	return {"surfaces": sf, "size": radius * 1.6, "joints": s.call("joints"), "note": "%s, radius %d m" % [str(t["name"]), int(radius)]}


## A gas giant's air: a small giant's ball of it (GasSkyLook.build: its material, its shell's radius).
static func _gas_sky(s: GDScript, c: Dictionary) -> Dictionary:
	var r := float(c["params"].get("radius", 600.0))
	var d: Dictionary = s.call("build", int(c["seed"]), {"radius": r, "noise": Cosmos.noise_ready()})
	var sm := SphereMesh.new()
	sm.radius = 1.0
	sm.height = 2.0
	sm.radial_segments = 64
	sm.rings = 32
	var sh := float(d["shell"])
	return {"surfaces": [{"arrays": sm.get_mesh_arrays(), "material": d["material"], "name": "Air", "part": "air", "xform": Transform3D(Basis.from_scale(Vector3.ONE * sh), Vector3.ZERO)}],
		"size": sh * 1.2, "note": "radius %d m: tops, deck to %d m, safe to %d m, the cloud sea to %d m" % [int(r), int(r * GasGiants.DECK), int(r * GasGiants.SAFE), int(r * GasGiants.SEA)]}


## A gas giant's lightning as the game builds it (GasLightningLook.build): a unit bolt stretched to its length.
static func _gas_lightning(s: GDScript, c: Dictionary) -> Dictionary:
	var L := float(c["params"].get("length", 800.0))
	var d: Dictionary = s.call("build", int(c["seed"]), {"kind": str(c["params"].get("kind", "vertical"))})
	var a: Array = d["arrays"]
	var vs: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for i in vs.size():
		vs[i] *= L
	a[Mesh.ARRAY_VERTEX] = vs
	return {"surfaces": [{"arrays": a, "material": s.call("material"), "name": "Bolt", "part": "bolt"}],
		"size": L * 0.6, "note": "%d segments, %d branches" % [int(d["made"]["segments"]), int(d["made"]["branches"])]}


## Arachne as the game shows her (ArachneLook.build - the web - and .spider in a frame of her scuttle, at her hub): the
## shadow over the lit card behind it.
static func _arachne(s: GDScript, c: Dictionary) -> Dictionary:
	var W := float(c["params"].get("spider size", 450.0))
	var d: Dictionary = s.call("build", int(c["seed"]), {})
	var sp: Dictionary = s.call("spider", int(c["seed"]), {"frame": int(str(c["params"].get("frame", "0")))})
	if MorpheasAdapters.cage_wanted() and (d.get("ecm") as Dictionary).get("layers", []).size() > 0 and (sp.get("ecm") as Dictionary).get("layers", []).size() > 0:
		# Her cages and her web's (in spider units), her at her hub head down; the web a layer, she a layer a part.
		var her_xf := Transform3D(Basis(Vector3(0, 0, 1), PI), Vector3(ArachneLook.HUB_AT.x, ArachneLook.HUB_AT.y, 0.003))
		for L: Dictionary in sp["ecm"]["layers"]:
			for o: Dictionary in L["objects"]:
				o["xf"] = her_xf * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
		var silk: Array = []   # (the web's threads - thousands of one-quad-wide tubes: the valid ones, 500 of them evenly, the rest kept for the game)
		for o: Dictionary in _all_objects(d["ecm"]):
			if str(o["id"]).contains("silk") and load("res://scripts/world/ecurve/ec_object.gd").validate(o) == "":
				silk.append(o)
		var stride := maxi(1, ceili(silk.size() / 500.0))
		var kept: Array = []
		for L: Dictionary in d["ecm"]["layers"]:
			for o: Dictionary in L["objects"]:
				if not str(o["id"]).contains("silk"):
					kept.append(o)
		for i in range(0, silk.size(), stride):
			kept.append(silk[i])
		d["ecm"]["layers"][0]["objects"] = kept
		for k in range(1, (d["ecm"]["layers"] as Array).size()):
			d["ecm"]["layers"][k]["objects"] = []
		var wl := func(_o: Dictionary, _p: String) -> String: return "web"
		var am := _nature_model(d["ecm"], wl, 1.0, "web.", [[sp["ecm"], "spider."]])
		for L: Dictionary in am["layers"]:   # (nature_model's one key for both: her objects' ids start "spider.")
			if str(L["id"]) == "web":
				var keep: Array = []
				var herd: Array = []
				for o: Dictionary in L["objects"]:
					(herd if str(o["id"]).begins_with("spider.") else keep).append(o)
				L["objects"] = keep
				if not herd.is_empty():
					am["layers"].append(load("res://scripts/world/ecurve/ec_model.gd").call("layer", "spider", "Spider", herd))
				break
		if (am["layers"] as Array).size() > 0:
			return {"model": am, "size": ArachneLook.SPAN * 1.5, "note": "Arachne and her web, in cages (spider units)"}
	var noise := Cosmos.noise_ready()
	var n := Node3D.new()
	n.name = "Arachne"
	var web := MeshInstance3D.new()
	web.mesh = s.call("mesh_of", d["arrays"])
	web.material_override = s.call("material", noise)
	web.scale = Vector3.ONE * W
	web.set_instance_shader_parameter("shadow", clampf(float(c["params"].get("light", 1.0)) * 1.6, 0.0, 1.0))
	web.set_instance_shader_parameter("eyes", 0.0)
	var her := MeshInstance3D.new()
	her.mesh = s.call("mesh_of", sp["arrays"], 2.0)
	var smat: ShaderMaterial = s.call("material", noise)
	smat.render_priority += 1
	her.material_override = smat
	her.transform = Transform3D(Basis(Vector3(0, 0, 1), PI), Vector3(ArachneLook.HUB_AT.x, ArachneLook.HUB_AT.y, 0.003))   # (head down, at her hub)
	her.set_instance_shader_parameter("shadow", clampf(float(c["params"].get("light", 1.0)) * 1.6, 0.0, 1.0))
	her.set_instance_shader_parameter("eyes", float(c["params"].get("eyes", 1.0)))
	web.add_child(her)
	var glow := MeshInstance3D.new()
	glow.mesh = QuadMesh.new()
	glow.material_override = s.call("glow_material", noise)
	glow.scale = Vector3.ONE * W * ArachneLook.SPAN * 2.2
	glow.position = Vector3(0, 0, -W * 0.45)
	glow.set_instance_shader_parameter("flash", float(c["params"].get("light", 1.0)))
	n.add_child(glow)
	n.add_child(web)
	var m: Dictionary = d["made"]
	var sm: Dictionary = sp["made"]
	return {"node": n, "size": W * 2.0, "note": "%d threads, %d ships (%d wrapped), %d legs, %d eyes, %d + %d triangles" % [int(m["threads"]), int(m["ships"]), int(m["wrapped"]), int(sm["legs"]), int(sm["eyes"]), int(m["tris"]), int(sm["tris"])]}


## A patch of ring ice as the game builds a sector (RingIceLook.build): its rocks in multimeshes, the ice's materials.
static func _ring_ice(s: GDScript, c: Dictionary) -> Dictionary:
	var w := float(c["params"].get("patch", 400.0))
	var made: Array = s.call("meshes")
	if (made[0][0] as Mesh).has_meta("ec_model") and MorpheasAdapters.cage_wanted():   # (its rock kinds, side by side: each an object)
		var rocks: Array = []
		for k in made.size():
			var rm: Dictionary = (made[k][0] as Mesh).get_meta("ec_model").duplicate(true)
			for L: Dictionary in rm["layers"]:
				for o: Dictionary in L["objects"]:
					o["xf"] = Transform3D(Basis.IDENTITY, Vector3(float(k) * 2.6, 0, 0)) * (o["xf"] as Transform3D)
			rocks.append(rm)
		var one := func(_o: Dictionary, _p: String) -> String: return "ice"
		var mm := _nature_model(rocks[0], one, 6.0, "ice0.", rocks.slice(1).map(func(r: Dictionary) -> Array: return [r, "ice%d." % (rocks.find(r))]))
		return {"model": mm, "size": 20.0, "note": "the ring's %d rock shapes (the patch scatters them)" % made.size()}
	var d: Dictionary = s.call("build", int(c["seed"]), {"width": w, "length": w, "density": clampf(w * w / (RingIceLook.SECTOR * RingIceLook.SECTOR), 0.08, 1.0),
		"odd_share": float(c["params"].get("odd_share", RingIceLook.ODD_SHARE))})
	var n := Node3D.new()
	n.name = "RingIce"
	var noise := Cosmos.noise_ready()
	var mats := [s.call("material", noise), s.call("material", noise, true)]
	for k in (d["counts"] as Array).size():
		if int(d["counts"][k]) == 0:
			continue
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		MMC.prep(mm)
		mm.mesh = made[mini(k, made.size() - 1) if k < made.size() else 0][0]
		mm.instance_count = int(d["counts"][k])
		mm.buffer = MMC.buffer(d["buffers"][k])
		var mmi := MultiMeshInstance3D.new()
		mmi.multimesh = mm
		mmi.material_override = mats[1 if k >= made.size() else 0]
		n.add_child(mmi)
	return {"node": n, "size": w * 0.6, "note": "%d rocks, %d of another kind" % [(d["rocks"] as Array).size(), (d["odd"] as Dictionary).size()]}


## A sky whale as the game builds it (SkyWhaleLook.build), at its length.
## The tyrannosaur's look: its one mesh and its skin, at rest.
static func _trex(s: GDScript, _c: Dictionary) -> Dictionary:
	var d: Dictionary = s.call("build")
	var m: ArrayMesh = d["mesh"]
	var mat: Material = d["material"]
	var keep := (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT) | (Mesh.ARRAY_FORMAT_CUSTOM_MASK << Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT)
	var a := m.surface_get_arrays(0)
	a[Mesh.ARRAY_BONES] = null
	a[Mesh.ARRAY_WEIGHTS] = null
	return {"surfaces": [{"arrays": a, "material": func() -> Material: return mat, "format": m.surface_get_format(0) & keep, "name": "Skin"}],
		"size": (d["size"] as Vector3).length() * 0.5, "note": "%d triangles" % ((a[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3)}


static func _sky_whale(s: GDScript, c: Dictionary) -> Dictionary:
	var sp := maxi(["Cloud leviathan", "Lantern whale", "Veil drifter"].find(str(c["params"].get("species", ""))), 0)
	var L := float(c["params"].get("length", 240.0))
	var d: Dictionary = s.call("build", int(c["seed"]), {"species": sp})
	var er := _ecm_scaled(d.get("ecm"), L, L * 0.7, "%s, %d m - the cages (its sway is the shader's)" % [str(GasGiants.SPECIES[sp][0]), int(L)])
	if not er.is_empty():
		return er
	var mat: Material = s.call("material", d)
	var a: Array = d["arrays"]
	var vs: PackedVector3Array = (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).duplicate()
	for i in vs.size():
		vs[i] *= L
	a[Mesh.ARRAY_VERTEX] = vs
	var cu: PackedFloat32Array = (a[Mesh.ARRAY_CUSTOM0] as PackedFloat32Array).duplicate()
	for i in range(1, cu.size(), 4):
		cu[i] *= L   # (its sway, in lengths: in metres now)
	a[Mesh.ARRAY_CUSTOM0] = cu
	var made: Dictionary = d["made"]
	return {"surfaces": [{"arrays": a, "material": mat, "format": Mesh.ARRAY_CUSTOM_RGBA_FLOAT << Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, "name": "Body", "part": "body"}],
		"size": L * 0.7, "note": "%s, %d m - %d tentacles, %d triangles, built in %.0f ms" % [str(GasGiants.SPECIES[sp][0]), int(L), int(made["arms"]), int(made["tris"]), float(made["build_ms"])]}


## A catch as the game builds it (FishLook.build): the species, its size between its smallest and its biggest.
static func _fish(s: GDScript, c: Dictionary) -> Dictionary:
	var F: Dictionary = load("res://scripts/sim/fish.gd").SPECIES
	var sp := str(c["params"].get("species", "tsipoura"))
	if not F.has(sp):
		sp = "tsipoura"
	var L := lerpf(float(F[sp]["len"][0]), float(F[sp]["len"][1]), float(c["params"].get("size", 0.5)))
	var d: Dictionary = s.call("build", int(c["seed"]), {"species": sp, "length": L})
	var er := _ecm_scaled(d.get("ecm"), 1.0, maxf(L, 0.2) * 0.8, "%s (%s) - %.2f m, its cages" % [str(F[sp]["name"]), str(F[sp]["en"]), L])
	if not er.is_empty():
		return er
	return {"surfaces": [{"arrays": d["arrays"], "material": s.call("skin_material"), "name": "Body", "part": "body"}],
		"size": maxf(L, 0.2) * 0.8, "note": "%s (%s) - %.2f m, %d triangles, built in %.0f ms" % [str(F[sp]["name"]), str(F[sp]["en"]), L,
			int(d["made"]["tris"]), float(d["made"]["build_ms"])]}


## The giant squid as the game raises it (KrakenLook.build): its body, and each arm where it leaves the head, curled.
static func _kraken(s: GDScript, c: Dictionary) -> Dictionary:
	var d: Dictionary = s.call("build", int(c["seed"]), {})
	var curl := float(c["params"].get("curl", 0.6))
	var kr := _kraken_model(d)
	if not kr.is_empty():
		return kr
	var sf: Array = [{"arrays": d["body"], "material": s.call("material", "body"), "name": "Body", "part": "body"}]
	var roots: Array = d["roots"]
	for i in roots.size():
		var r: Array = roots[i]
		sf.append({"arrays": d["tentacle"] if r[3] else d["arm"], "material": s.call("material", "tentacle" if r[3] else "arm"),
			"xform": Transform3D(s.call("limb_basis", r[1], r[2]), r[0]), "name": ("Tentacle %d" % (i - 7)) if r[3] else "Arm %d" % (i + 1), "part": "arms",
			"instance": {"curl": curl, "writhe": float(c["params"].get("writhe", 1.0)), "phase": i * 1.37, "reach": 1.0, "flash": 0.0}})
	return {"surfaces": sf, "size": 9.0, "note": "Giant squid - %d triangles, built in %.0f ms" % [int(d["made"]["tris"]), float(d["made"]["build_ms"])]}


## A shipwreck as it lies on the sea floor (WreckLook.build): the broken hull, each loot piece and chest where it lies.
## The squid's cages (KrakenLook's recorder: body, one arm, one tentacle), the arm and the tentacle placed at each root, uncurled:
## layers body / arms / tentacles.
static func _kraken_model(d: Dictionary) -> Dictionary:
	var m: Variant = d.get("ecm")
	if not MorpheasAdapters.cage_wanted() or not m is Dictionary or (m as Dictionary).get("layers", []).is_empty():
		return {}
	var KL: GDScript = load("res://scripts/world/looks/kraken_look.gd")
	var objs: Array = []
	var roots: Array = d["roots"]
	for L: Dictionary in (m as Dictionary)["layers"]:
		for o: Dictionary in L["objects"]:
			var part := str(o.get("part", ""))
			if part == "":
				var b := (o as Dictionary).duplicate()
				b["part"] = "body"
				objs.append(b)
				continue
			for i in roots.size():
				var r: Array = roots[i]
				if (part == "tentacle") != bool(r[3]):
					continue
				var a := (o as Dictionary).duplicate()
				a["id"] = "%s %d/%s" % [part, i + 1, str(o["id"]).get_file()]
				a["part"] = part + "s"
				objs.append([a, Transform3D(KL.call("limb_basis", r[1], r[2]), r[0])])
	var CE: GDScript = load("res://scripts/world/life/creature_ec.gd")
	return {"model": CE.call("model", "kraken", objs, ["body"]), "size": 9.0, "note": "Giant squid - its cages, arms uncurled (the curl is the shader's)"}


static func _all_objects(m: Dictionary) -> Array:
	var out: Array = []
	for L: Dictionary in m.get("layers", []):
		out.append_array(L["objects"])
	return out


## A look's ECM `m` scaled `k` about the origin as the entry's result - or {}.
static func _ecm_scaled(m: Variant, k: float, size: float, note: String) -> Dictionary:
	var r := _ecm_result(m, size, note)
	if r.is_empty():
		return r
	if k != 1.0:
		for L: Dictionary in m["layers"]:
			for o: Dictionary in L["objects"]:
				o["xf"] = Transform3D(Basis.from_scale(Vector3(k, k, k)), Vector3.ZERO) * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
	return r


static func _wreck(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := str(c["emp"]) if str(c["emp"]) != "" else "minoa"
	var d: Dictionary = s.call("build", int(c["seed"]), {"kind": str(c["params"].get("kind", "merchant")), "empire": emp,
		"rich": bool(c["params"].get("rich", false)), "age": float(c["params"].get("age", 0.5))})
	var FL: GDScript = load("res://scripts/world/looks/fish_look.gd")
	var sf: Array = [{"arrays": d["hull"], "material": EmpireKit.mat("wreck", emp), "name": "Hull", "part": "hull"}]
	var lay: Dictionary = d["layout"]
	for i in (lay["pieces"] as Array).size():
		var pc: Dictionary = lay["pieces"][i]
		var lying := absf(float(pc["tilt"])) > 1.0 and str(pc["k"]) == "amphora"
		var xf := Transform3D(Basis(Vector3.UP, float(pc["yaw"])) * Basis(Vector3.RIGHT, float(pc["tilt"])), Vector3(float(pc["x"]), 0.17 if lying else 0.0, float(pc["z"])))
		sf.append({"arrays": d["loot"][pc["k"]], "material": FL.material(), "xform": xf, "name": "%s %d" % [str(pc["k"]).capitalize(), i + 1], "part": "loot"})
	for i in (lay["chests"] as Array).size():
		var ch: Dictionary = lay["chests"][i]
		var xf := Transform3D(Basis(Vector3.UP, float(ch["yaw"])), Vector3(float(ch["x"]), 0, float(ch["z"])))
		sf.append({"arrays": d["chest"]["body"], "material": FL.material(), "xform": xf, "name": "Chest %d" % (i + 1), "part": "chests"})
		sf.append({"arrays": d["chest"]["lid"], "material": FL.material(), "xform": xf * Transform3D(Basis(Vector3.RIGHT, -1.9 if i == 0 else 0.0), Vector3(0, 0.54, -0.3)), "name": "Chest %d lid" % (i + 1), "part": "chests"})
	var m: Dictionary = d["made"]
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(sf, "wreck", Callable(), 40)
		if not tm.is_empty():
			return {"model": tm, "size": 30.0, "note": "Wreck of a %s" % str(c["params"].get("kind", "merchant"))}
	return {"surfaces": sf, "size": 30.0, "note": "Wreck of a %s - %d triangles, %d pieces of loot, %d chests, built in %.0f ms" % [str(c["params"].get("kind", "merchant")),
		int(m["tris"]), int(m["pieces"]), int(m["chests"]), float(m["build_ms"])]}


## The hangar's ghost of a station mesh's material: the plain ghost, or (a material of one colour - the pads' decks, the
## lamps) the ghost tinted with it, lit ones brighter (`tints`: those made in this build, by material).
static func _ghost_of(m: Material, tints: Dictionary) -> Variant:
	if not m is StandardMaterial3D:
		return _ghost
	if not tints.has(m):
		var b := m as StandardMaterial3D
		var g := _ghost() as StandardMaterial3D
		var c := Color(0.6, 0.75, 0.9).lerp(b.albedo_color, 0.6)
		g.albedo_color = Color(c.r, c.g, c.b, 0.35 if b.emission_enabled else 0.12)
		tints[m] = g
	return tints[m]


## Surfaces `sf` harvested from `root` tagged with their parts (each mesh's meta "asset_part", by its node's name).
static func _tag_parts(root: Node3D, sf: Array) -> Array:
	var by := {}
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.has_meta("asset_part"):
			by[str(mi.name)] = str(mi.get_meta("asset_part"))
	for e: Dictionary in sf:
		var nm := str(e.get("name", ""))
		if not by.has(nm) and nm.contains(" "):
			nm = nm.get_slice(" ", 0)
		if by.has(nm):
			e["part"] = by[nm]
	return sf


static func _empire_kit(s: GDScript, c: Dictionary) -> Dictionary:
	var emp := _emp(c)
	var kind := str(c["params"].get("kind", "hull"))
	var e := emp if emp != "" else "minoa"
	var props := AssetProps.values(s, c["params"])
	var d: Dictionary = s.call("build", int(c["seed"]), {"props": props, "split": true, "kind": kind, "empire": e})
	var own: Variant = d.get("material")   # (a material of its own when a paint property moved; else the shared one)
	var sf: Array = []
	for p: Array in d["parts"]:
		sf.append({"arrays": p[1], "material": own if own != null else func(): return s.call("mat", kind, e), "name": "Board " + str(p[0]), "part": p[0]})
	if MorpheasAdapters.cage_wanted():
		var tm := _cages_of(sf, "empire_kit_" + kind)
		if not tm.is_empty():
			return {"model": tm, "size": 11.0 * float(props.get("board_scale", 1.0)), "note": "%s's look" % (emp if emp != "" else "the independents")}
	return {"surfaces": sf, "size": 11.0 * float(props.get("board_scale", 1.0)), "joints": d["joints"],
		"note": "%s's look, its %s material" % [emp if emp != "" else "the independents", kind]}


# --- Fauna, effects ---------------------------------------------------------------------

static func _creature(s: GDScript, c: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(c["seed"])
	var id := str(c["params"].get("species", "goat"))
	var k := CosmosFauna.species(id, rng)
	if str(k.get("model", "")) != "":
		return {"error": "the %s has a model of its own (its own entry)" % id}
	var root: Node3D = s.call("build", int(c["seed"]), {"kind": k, "props": AssetProps.values(s, c["params"])})
	for n: Node in [root] + root.find_children("*", "Node", true, false):
		if n.has_meta("ec_model"):
			var er := _ecm_result(n.get_meta("ec_model"), maxf(2.0, float(k.get("size", 1.0)) * 2.0), str(k.get("name", id)))
			if not er.is_empty():
				_drop(root)
				return er
	var sf := harvest(root)
	# (each surface its part - the meshes' "asset_part", in harvest's order - and where the parts meet)
	var i := 0
	var joints: Array = []
	for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not _shown(mi, root):
			continue
		for j in mi.mesh.get_surface_count():
			if i < sf.size() and mi.has_meta("asset_part"):
				sf[i]["part"] = str(mi.get_meta("asset_part"))
			i += 1
	for n: Node in root.find_children("*", "Node3D", true, false):
		if n.has_meta("asset_joints"):
			joints = n.get_meta("asset_joints")
	_drop(root)
	return {"surfaces": sf, "joints": joints, "size": maxf(2.0, float(k.get("size", 1.0)) * 2.0), "note": str(k.get("name", id))}


static func _fx(s: GDScript, c: Dictionary) -> Dictionary:
	var fx: Node3D = s.new()
	fx.set("effect", str(c["params"].get("effect", "explosion")))
	fx.set("keep", true)
	fx.set("attached", true)
	fx.set("props", s.call("moved", AssetProps.values(s, c["params"])))   # (its properties: the effect's look, moved)
	fx.name = "Fx"
	fx.call("rebuild")   # (its emitters made; started by its own _process once it's in the preview - off the tree they can't)
	fx.set("playing", true)
	return {"node": fx, "size": 3.0, "note": str(Fx.def(str(c["params"].get("effect", ""))).get("about", ""))}
