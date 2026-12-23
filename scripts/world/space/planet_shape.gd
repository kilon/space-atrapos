class_name PlanetShape
extends RefCounted
## A planet's ground in the 3D game (Cosmos): one height field over the whole
## sphere - `height(dir)` metres above (or below) its radius, the same for the
## planet seen from orbit and the ground under your feet (CosmosPlanet builds
## its terrain patches from it, finer as you come closer; the ship's and the
## walker's collisions read it too). Continents, ridged mountain ranges, long
## mountain chains, valleys and canyons, craters (moons) and a sea level, by the planet's type and its PlanetGen
## look (the 2D game's: the same colours, water level, ice, lava, clouds).
## Thread-safe: the noises are only read (patches are built on workers).

const NATIVE := preload("res://scripts/core/native.gd")
const PX_TO_M := 10.0       # the 2D map's units -> metres (orbits, stations)
const SIZE_TO_R := GasGiants.SIZE_TO_R      # a 2D planet's size (px across) -> its radius (m)

## Morpheas's properties for the "Planet ground" entry (AssetProps; done by shaped() after setup - the game never
## calls it: its worlds are their records' own). The whole world's here; the ground's and the sea's in PARTS.
const PROPS := [
	["World", [
		["world_size", 1.0, 0.4, 2.5, "The world's radius (x its own) - its relief grows with it."],
		["terrain_variant", 0, 0, 50, "Another lay of the land with the same settings (0: the world's own seed)."],
	]],
]
## Its parts (AssetParts): the ground (the height field) and its sea.
const PARTS := [
	["ground", "Ground", "Planet ground", [
		["Relief", [
			["relief", 1.0, 0.2, 3.0, "How high the land rises and how deep the sea floor sinks (x its own)."],
			["ridge_peaks", 0.0, -0.5, 1.0, "Ridged mountain ranges added (over 0) or worn down (under 0) inland."],
			["mountain_chains", 1.0, 0.0, 3.0, "How high the long belts of peaks stand (x their own; 0 none)."],
			["valley_depth", 1.0, 0.0, 3.0, "How deep the valleys cut into the high ground (x their own; 0 none)."],
			["canyon_depth", 1.0, 0.0, 3.0, "How deep the terraced canyons cut (x their own; 0 none)."],
			["crater_field", 0.0, 0.0, 1.5, "Craters pitted over the ground, rims and bowls (added to its own)."],
		]],
		["Continents", [
			["continent_scale", 1.0, 0.3, 3.0, "How many continents (over 1: more and smaller; under 1: fewer, broader)."],
			["continent_detail", 7, 1, 9, "Octaves of the continents' noise: smooth blobs (few) or ragged coasts (many)."],
			["continent_rough", 0.45, 0.2, 0.7, "How much each finer octave of the continents counts: rougher land over 0.45."],
			["coast_warp", 1.0, 0.0, 3.0, "How swirled and twisted the coastlines are (x their own)."],
			["warp_scale", 1.0, 0.3, 3.0, "How tight the coastlines' swirls are (over 1: smaller, more of them)."],
		]],
		["Detail", [
			["range_scale", 1.0, 0.3, 3.0, "How close together the ridged ranges run (x their own)."],
			["range_detail", 5, 1, 8, "Octaves of the ridged ranges: smooth humps (few) or jagged crests (many)."],
			["belt_scale", 1.0, 0.3, 3.0, "How often the mountain chains wind round the world (x their own)."],
			["valley_scale", 1.0, 0.3, 3.0, "How close together the valleys branch (x their own)."],
			["canyon_scale", 1.0, 0.3, 3.0, "How close together the canyons run (x their own)."],
			["canyon_winding", 1.0, 0.0, 3.0, "How much the canyons wind and meander (x their own)."],
			["hill_scale", 1.0, 0.3, 3.0, "How close together the hills between the big shapes are (x their own)."],
			["ground_grain", 1.0, 0.3, 3.0, "How fine the ground's grain underfoot is (x its own)."],
		]],
	]],
	["sea", "Sea", "Planet seas", [
		["Water", [
			["sea_level", 0.0, -0.6, 0.6, "The sea higher (over 0: more of the world drowned) or lower (under 0)."],
			["sea_kind", 0, ["the world's own", "water", "ice sheet", "lava", "none"], "What fills its basins: the world's own, water, ice, lava, or nothing."],
			["sea_murk", 1.0, 0.2, 4.0, "How murky the water is: its own colour scattered back (x its own)."],
			["sea_absorb", 1.0, 0.2, 4.0, "How fast the light fades into the water, reds first (x its own)."],
		]],
		["Abysses", [
			["abysses", 3, 0, 3, "The deep sinkholes in the sea floor (at most three)."],
			["abyss_size", 1.0, 0.4, 2.5, "How wide the abysses are (x their own)."],
			["abyss_depth", 1.0, 0.3, 2.5, "How deep the abysses' floors are (x their own)."],
		]],
		["Colour", [
			["shallow_hue", 0.0, -0.5, 0.5, "The shallows' hue turned round the colour wheel."],
			["shallow_sat", 1.0, 0.0, 2.0, "How vivid the shallows are (x their own)."],
			["shallow_light", 1.0, 0.3, 2.0, "How light the shallows are (x their own)."],
			["deep_hue", 0.0, -0.5, 0.5, "The deep water's hue turned round the colour wheel."],
			["deep_sat", 1.0, 0.0, 2.0, "How vivid the deep water is (x its own)."],
			["deep_light", 1.0, 0.3, 3.0, "How light the deep water is (x its own)."],
			["sky_hue", 0.0, -0.5, 0.5, "The sky the water mirrors: its hue turned round the colour wheel."],
			["sky_light", 1.0, 0.3, 2.0, "How bright the mirrored sky is (x its own)."],
		]],
	]],
]

var radius := 3000.0
var amp := 80.0             # the relief's scale (m): continents +-amp, ranges up to ~2 amp more
var sea := 0                # 0 none, 1 water, 2 ice sheet, 3 lava
var kind := "rocky"         # rocky / gas
var look := {}              # PlanetGen params (colours etc.)
var ridges := 0.5
var craters := 0.0
var shift := 0.0            # the continents' noise below this is under the sea
## The land's big shapes (x amp; by the planet's type - TERRAIN): mountain
## chains (long belts of high peaks), valleys (a branching network, deepest in
## the high ground), canyons (narrow terraced gorges in the basins between the
## chains; below the sea: rivers - water, ice or lava).
var mountains := 0.0
var valleys := 0.0
var canyons := 0.0
## The abysses (sea worlds): deep sinkholes in the sea floor, walls in ledges -
## each its middle's direction, the cos of its reach, its radius (m), its floor (m).
var _ab_dir := PackedVector3Array()
var _ab_cos := PackedFloat32Array()
var _ab_r := PackedFloat32Array()
var _ab_floor := PackedFloat32Array()
## The caves: tunnels carved into the ground (the carves, like digging - drawn
## by CosmosVoxels, walked, swum) from a mouth in a hillside or an abyss's wall,
## down and branching, opening into chambers - one world with the surface, no
## instance of its own. Each {mouth (planet-local: the entrance's floor), way
## (unit: in), under (an abyss's: flooded), seed, chambers [[centre, r]...],
## deepest (index)}. Made with the shape (its seed): not saved.
var caves: Array = []
var cave_n := 0             # (the caves' carves: their mouths', their skylights' tops, the dungeons' passages)
var world_type := "moon"    # (its record's type: the caves' kind by it)
## The caves' systems: all of them under their mouths - passages, chambers, great caverns - one field of air in the
## rock (PlanetCaves, grown with the caves on a worker). Set once, whole (merge_caves): then only read; null till
## then, and on a world with none.
var cav: PlanetCaves = null
var _cav_new: PlanetCaves = null
var _cave_new: Array = []   # (made, not yet merged: make_caves on a worker, merge_caves on the main thread)
## The dungeons: under a gateway on level ground, deep enough for the ground to
## roof them everywhere - each {mouth (planet-local: the gateway's ground), way
## (unit: the passage down, along its rooms' x), seed, frame (planet-local:
## CosmosDungeon's), dir}; their rooms and corridors carved out as boxes
## (CosmosDungeon.boxes_of), the passage down to them as carves.
var dungeons: Array = []
var _dg_new: Array = []
var _dg_inv: Array = []                  # (planet-local -> each dungeon's own)
var _dg_c := PackedVector3Array()        # (its middle)
var _dg_reach := PackedFloat32Array()    # (round it, all of it)
var _dg_box: Array = []                  # (its boxes: PackedVector3Array of [centre, half size] pairs)
const DUNGEONS := 2
const DUNGEON_ROCK := 4.0   # m of rock at least over a dungeon's roof
var _cave_dig_new := PackedFloat64Array()   # (their carves: dir x y z, r, top, the ground's height)
## Level ground for the towns (CosmosTown): set_flats() once, before any
## ground is built (then only read - by the workers too). Packed: height()
## runs hundreds of times a frame.
var flats: Array = []
var _fdir := PackedVector3Array()   # each town's direction
var _fin := PackedFloat32Array()    # cos of its level part's angle
var _fout := PackedFloat32Array()   # cos of where it's blended back
var _fh := PackedFloat32Array()     # radius + its height
var _fclear := PackedFloat32Array() # cos of where nothing grows
var _fdug: Array = []               # per town: [x axis, z axis, PackedFloat32Array of dug rects (town-local x0 z0 x1 z1), depth, out (its canals with their outlet: dug only on a world with rivers), cut (x0 z0 x1 z1 bed: the river's cut out of it), mouth (TownPlaces.ground's)] or null (TownPlaces.ground: its canals)
var _fround := PackedByteArray()    # 1: level round the world, at one height over its sea (a harbour's - SeaPorts); 0: a plane (a town's)


## [unit dir, cos in, cos out, height, cos clear, (a sixth: its canals' dug ground - TownPlaces.ground - or true: level round the world, a harbour's quay)] per town.
func set_flats(list: Array) -> void:
	# (built in locals and put in place at the end: workers read these while a planet's flats change - a grid half
	# filled, or emptied, read out of bounds)
	var fdir := PackedVector3Array()
	var fin := PackedFloat32Array()
	var fout := PackedFloat32Array()
	var fh := PackedFloat32Array()
	var fclear := PackedFloat32Array()
	var fdug: Array = []
	var fround := PackedByteArray()
	for f in list:
		fdir.append(f[0])
		fin.append(float(f[1]))
		fout.append(float(f[2]))
		fh.append(radius + float(f[3]))
		fclear.append(float(f[4]))
		var g: Variant = f[5] if f.size() > 5 else null
		fdug.append([g["x"], g["z"], g["dug"], float(g["depth"]), g.get("out", PackedFloat32Array()), g.get("cut", PackedFloat32Array()), g.get("mouth", [])] if g is Dictionary else null)
		fround.append(1 if g is bool and g else 0)
	var grid: Array = []
	if not fdir.is_empty():
		# (a grid of the directions' cube: each cell the flats that can reach it - height() checks those, not every town and harbour)
		grid.resize(FGRID * FGRID * FGRID)
		var cell := 2.0 / FGRID
		for i in fdir.size():
			var reach := 2.0 * sin(acos(clampf(minf(fout[i], fclear[i]), -1.0, 1.0)) * 0.5) + cell * 0.87
			var c0: Vector3 = fdir[i]
			var lo := Vector3i(((c0 - Vector3.ONE * reach + Vector3.ONE) / cell).floor()).clamp(Vector3i.ZERO, Vector3i.ONE * (FGRID - 1))
			var hi := Vector3i(((c0 + Vector3.ONE * reach + Vector3.ONE) / cell).floor()).clamp(Vector3i.ZERO, Vector3i.ONE * (FGRID - 1))
			for x in range(lo.x, hi.x + 1):
				for y in range(lo.y, hi.y + 1):
					for z in range(lo.z, hi.z + 1):
						var mid := Vector3(x + 0.5, y + 0.5, z + 0.5) * cell - Vector3.ONE
						if mid.distance_to(c0) > reach:
							continue
						var k := (x * FGRID + y) * FGRID + z
						var l: PackedInt32Array = grid[k] if grid[k] != null else PackedInt32Array()
						l.append(i)
						grid[k] = l   # (a packed array is a value: put back)
	# (the lists first, the grid last: flats only grow on a world - towns, then their harbours after - so a reader on the
	# old grid still finds its indices in the new lists. The old ones are kept, never freed: a worker copying one as it's
	# replaced would take up a freed array - a crash)
	var kept: Array = get_meta("flats_kept", [])
	kept.append([flats, _fdir, _fin, _fout, _fh, _fclear, _fdug, _fround, _fgrid])
	set_meta("flats_kept", kept)
	flats = list
	_fdir = fdir
	_fin = fin
	_fout = fout
	_fh = fh
	_fclear = fclear
	_fdug = fdug
	_fround = fround
	_fgrid = grid
	if _nat != null:
		_native_flats()
	crags_clear()


const FGRID := 24
var _fgrid: Array = []              # per cell of the unit cube (FGRID^3): PackedInt32Array of the flats reaching it, or null


## The flats that can reach direction `d` (indices, in order) - or null: none.
func _flats_at(d: Vector3) -> Variant:
	var grid := _fgrid   # (one read: set_flats may swap it meanwhile, on another thread)
	if grid.size() != FGRID * FGRID * FGRID:
		return null
	var x := clampi(int((d.x + 1.0) * 0.5 * FGRID), 0, FGRID - 1)
	var y := clampi(int((d.y + 1.0) * 0.5 * FGRID), 0, FGRID - 1)
	var z := clampi(int((d.z + 1.0) * 0.5 * FGRID), 0, FGRID - 1)
	return grid[(x * FGRID + y) * FGRID + z]


var _cont := FastNoiseLite.new()
var _ridge := FastNoiseLite.new()
var _mid := FastNoiseLite.new()
var _fine := FastNoiseLite.new()
var _crater := FastNoiseLite.new()
var _crumble := FastNoiseLite.new()   # (the carves' walls: rough, not a sphere's)
var _belt := FastNoiseLite.new()      # mountain chains along its zero lines; basins far from them
var _valley := FastNoiseLite.new()    # (metres) valleys along its zero lines
var _canyon := FastNoiseLite.new()    # (metres, warped: winding) canyons along its zero lines

## [mountains, valleys, canyons] by planet type: the sea worlds green valleys
## between high ranges, the ice worlds deep glacial valleys, the volcanic ones
## jagged chains and lava gorges, the moons low ranges and long rilles.
const TERRAIN := {"ocean": [1.0, 1.0, 0.45], "ice": [0.9, 1.2, 0.4], "volcanic": [1.2, 0.5, 1.0], "moon": [0.55, 0.35, 0.8]}
const CANYON_W := 0.045     # a canyon's half-width in its noise (~25-35 m)
const LAND_CAVES := 3       # caves into the hillsides of a rocky world
const ABYSSES := 3          # abysses on a sea world's floor (a cave in the wall of each)
const CAVE_CARVES := 6000   # (the caves' carves at most)
const VALLEY_W := 0.11      # a valley's (~150 m)
const SHELF := 0.21         # a sea's floor: how fast it drops off away from its shores (x the noise's depth squared)


## The shape of a planet record ({type, template, variant, size, seed}).
static func of(rec: Dictionary, with_caves := true) -> PlanetShape:
	var s := PlanetShape.new()
	s.setup(rec, with_caves)
	return s


## Its ground from a planet record (of): the noises seeded and tuned by its type and look
## (Morpheas's "Planet ground" entry makes a copy's own with this).
func setup(rec: Dictionary, with_caves := true) -> void:
	look = PlanetGen.generate(str(rec.get("template", "barren")), int(rec.get("variant", 0)))
	_empire_tint(look, Galaxy.owner_of(str(rec.get("system", Galaxy.HOME))), str(rec.get("type", "moon")))
	radius = float(rec.get("size", 500.0)) * SIZE_TO_R
	var type := str(rec.get("type", "moon"))
	world_type = type
	kind = "gas" if int(look.get("mode", 0)) == 1 or type == "gas_giant" else "rocky"
	var seed := int(rec.get("seed", 1))
	var ts := float(look.get("terrain_scale", 2.2))
	ridges = float(look.get("ridges", 0.5))
	craters = float(look.get("craters", 0.0))
	amp = radius * (0.022 + 0.012 * ridges)
	var wl := float(look.get("water_level", -1.0))
	match type:
		"ocean":
			sea = 1
		"ice":
			sea = 2
		"volcanic":
			sea = 3
			wl = 0.42
		_:
			sea = 1 if wl > 0.0 else 0
	shift = (wl - 0.5) * 0.9 if sea > 0 else -0.25
	var tk: Array = TERRAIN.get(type, [0.8, 0.8, 0.6])
	mountains = float(tk[0]) * (0.75 + 0.5 * ridges)
	valleys = float(tk[1])
	canyons = float(tk[2])
	for n: FastNoiseLite in [_cont, _ridge, _mid, _fine, _crater, _belt, _valley, _canyon]:
		n.seed = seed
		seed = seed * 7919 + 13
	_cont.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_cont.frequency = ts * 0.5
	_cont.fractal_type = FastNoiseLite.FRACTAL_FBM
	_cont.fractal_octaves = 7
	_cont.fractal_gain = 0.45
	_cont.domain_warp_enabled = true
	_cont.domain_warp_amplitude = 0.08 + 0.18 * float(look.get("warp", 0.5))
	_cont.domain_warp_frequency = ts * 0.35
	# (the warp's own octaves: two, doubling - its defaults, five at x6 each,
	# warp the ground by tens of metres every 17 m: a field of needles)
	_cont.domain_warp_fractal_octaves = 2
	_cont.domain_warp_fractal_lacunarity = 2.0
	_cont.domain_warp_fractal_gain = 0.5
	_ridge.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_ridge.frequency = ts * 0.8
	_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED
	_ridge.fractal_octaves = 5
	_ridge.fractal_gain = 0.45
	_mid.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_mid.frequency = 1.0 / 240.0          # (metres) hills between the big octaves
	_mid.fractal_type = FastNoiseLite.FRACTAL_FBM
	_mid.fractal_octaves = 3
	_fine.noise_type = FastNoiseLite.TYPE_SIMPLEX
	_fine.frequency = 1.0 / 18.0          # (metres) the ground underfoot
	_fine.fractal_type = FastNoiseLite.FRACTAL_FBM
	_fine.fractal_octaves = 2
	_crater.noise_type = FastNoiseLite.TYPE_CELLULAR
	_crater.cellular_return_type = FastNoiseLite.RETURN_DISTANCE
	_crater.cellular_distance_function = FastNoiseLite.DISTANCE_EUCLIDEAN
	_crater.cellular_jitter = 0.85
	_crater.frequency = float(look.get("crater_scale", 2.5)) * 2.2
	_crater.fractal_type = FastNoiseLite.FRACTAL_NONE
	_crumble.seed = _crater.seed + 7
	_belt.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_belt.frequency = ts * 0.42
	_belt.fractal_type = FastNoiseLite.FRACTAL_FBM
	_belt.fractal_octaves = 2
	_belt.fractal_gain = 0.35
	_valley.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_valley.frequency = 1.0 / 1500.0
	_valley.fractal_type = FastNoiseLite.FRACTAL_FBM
	_valley.fractal_octaves = 3
	_valley.fractal_gain = 0.4
	_canyon.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	_canyon.frequency = 1.0 / 1100.0
	_canyon.fractal_type = FastNoiseLite.FRACTAL_FBM
	_canyon.fractal_octaves = 2
	_canyon.fractal_gain = 0.3
	_canyon.domain_warp_enabled = true
	_canyon.domain_warp_amplitude = 160.0
	_canyon.domain_warp_frequency = 1.0 / 700.0
	_canyon.domain_warp_fractal_octaves = 1
	_crumble.frequency = 0.55
	_crumble.fractal_octaves = 2
	_native_up()
	if kind == "rocky":
		_make_abysses(int(rec.get("seed", 1)) * 13 + 5)
		_native_up()   # (with its abysses)
		cave_seed = int(rec.get("seed", 1)) * 29 + 11
		dungeon_seed = int(rec.get("seed", 1)) * 17 + 3   # (the old sites' seed: Cosmos.dungeons_of's)
		labyrinth_here = bool(rec.get("labyrinth", false))
		if with_caves:   # (else: make_caves on a worker - CosmosPlanet; its lakes and rivers first, PlanetWater)
			var me: Variant = self   # (untyped: Morpheas's copy of this class isn't a PlanetShape)
			water = PlanetWater.make(me)
			make_caves()
			merge_caves()


## (Morpheas only - the game never calls it) Its ground shaped by properties `P` (PROPS and PARTS' keys; any missing:
## its own) after setup(rec, false): the noises and the relief's numbers, its sea, its abysses made again on that
## ground. All at their defaults: the very ground setup made.
func shaped(rec: Dictionary, P: Dictionary) -> void:
	_nat = null   # (its numbers change: the scripts' till they're set)
	var ws := float(P.get("world_size", 1.0))
	radius *= ws
	amp *= ws * float(P.get("relief", 1.0))
	ridges += float(P.get("ridge_peaks", 0.0))
	mountains *= float(P.get("mountain_chains", 1.0))
	valleys *= float(P.get("valley_depth", 1.0))
	canyons *= float(P.get("canyon_depth", 1.0))
	craters += float(P.get("crater_field", 0.0))
	var tv := int(P.get("terrain_variant", 0))
	if tv != 0:   # (every noise seeded afresh: another lay of the land)
		var sd := int(rec.get("seed", 1)) + tv * 104729
		for n: FastNoiseLite in [_cont, _ridge, _mid, _fine, _crater, _belt, _valley, _canyon]:
			n.seed = sd
			sd = sd * 7919 + 13
		_crumble.seed = _crater.seed + 7
	_cont.frequency *= float(P.get("continent_scale", 1.0))
	_cont.fractal_octaves = int(P.get("continent_detail", 7))
	_cont.fractal_gain = float(P.get("continent_rough", 0.45))
	_cont.domain_warp_amplitude *= float(P.get("coast_warp", 1.0))
	_cont.domain_warp_frequency *= float(P.get("warp_scale", 1.0))
	_ridge.frequency *= float(P.get("range_scale", 1.0))
	_ridge.fractal_octaves = int(P.get("range_detail", 5))
	_belt.frequency *= float(P.get("belt_scale", 1.0))
	_valley.frequency *= float(P.get("valley_scale", 1.0))
	_canyon.frequency *= float(P.get("canyon_scale", 1.0))
	_canyon.domain_warp_amplitude *= float(P.get("canyon_winding", 1.0))
	_mid.frequency *= float(P.get("hill_scale", 1.0))
	_fine.frequency *= float(P.get("ground_grain", 1.0))
	match int(P.get("sea_kind", 0)):
		1: sea = 1
		2: sea = 2
		3: sea = 3
		4:
			sea = 0
			shift = -0.25
	shift += float(P.get("sea_level", 0.0))
	# (its abysses found again on the ground as it is now - the same ones when nothing's moved)
	_ab_dir.clear()
	_ab_cos.clear()
	_ab_r.clear()
	_ab_floor.clear()
	if kind == "rocky":
		_make_abysses(int(rec.get("seed", 1)) * 13 + 5)
	var keep := mini(int(P.get("abysses", ABYSSES)), _ab_dir.size())
	_ab_dir.resize(keep)
	_ab_cos.resize(keep)
	_ab_r.resize(keep)
	_ab_floor.resize(keep)
	var ak := float(P.get("abyss_size", 1.0))
	var dk := float(P.get("abyss_depth", 1.0))
	for i in keep:
		if ak != 1.0:
			_ab_r[i] *= ak
			_ab_cos[i] = cos(_ab_r[i] * 1.3 / radius)
		_ab_floor[i] *= dk
	_native_up()


## (Morpheas) Look `L` with the sea's colour properties `P` done (a copy; `L` itself at their defaults).
static func look_shaped(L: Dictionary, P: Dictionary) -> Dictionary:
	var moved := false
	for k in ["shallow_hue", "deep_hue", "sky_hue"]:
		moved = moved or float(P.get(k, 0.0)) != 0.0
	for k in ["shallow_sat", "shallow_light", "deep_sat", "deep_light", "sky_light"]:
		moved = moved or float(P.get(k, 1.0)) != 1.0
	if not moved:
		return L
	var o := L.duplicate()
	o["water_shallow"] = _hsv(o.get("water_shallow", Color(0.12, 0.5, 0.6)), float(P.get("shallow_hue", 0.0)), float(P.get("shallow_sat", 1.0)), float(P.get("shallow_light", 1.0)))
	o["water_deep"] = _hsv(o.get("water_deep", Color(0.03, 0.12, 0.3)), float(P.get("deep_hue", 0.0)), float(P.get("deep_sat", 1.0)), float(P.get("deep_light", 1.0)))
	o["atmosphere"] = _hsv(o.get("atmosphere", Color(0.5, 0.75, 1.0)), float(P.get("sky_hue", 0.0)), 1.0, float(P.get("sky_light", 1.0)))
	return o


## (Morpheas) A water material's murk and light's fading by properties `P` (left as made at their defaults).
static func sea_tuned(m: Material, P: Dictionary) -> void:
	if not m is ShaderMaterial:
		return
	var mk := float(P.get("sea_murk", 1.0))
	if mk != 1.0:
		var mv: Variant = (m as ShaderMaterial).get_shader_parameter("murk")
		(m as ShaderMaterial).set_shader_parameter("murk", (float(mv) if mv != null else 0.06) * mk)
	var ab := float(P.get("sea_absorb", 1.0))
	if ab != 1.0:
		var av: Variant = (m as ShaderMaterial).get_shader_parameter("absorb")
		(m as ShaderMaterial).set_shader_parameter("absorb", (av as Vector3 if av is Vector3 else Vector3(0.32, 0.07, 0.045)) * ab)


static func _hsv(c: Color, dh: float, ks: float, kv: float) -> Color:
	return Color.from_hsv(fposmod(c.h + dh, 1.0), clampf(c.s * ks, 0.0, 1.0), clampf(c.v * kv, 0.0, 1.0), c.a)


# --- Abysses and caves --------------------------------------------------------------------

func _make_abysses(seed: int) -> void:
	if sea != 1:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var tries := 0
	while _ab_dir.size() < ABYSSES and tries < 300:
		tries += 1
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h := raw_height(d)
		if h > -amp * 0.3:
			continue   # (out in the deep sea)
		var r := rng.randf_range(55.0, 85.0)
		var ok := true
		for i in _ab_dir.size():
			if _ab_dir[i].dot(d) > cos(600.0 / radius):
				ok = false
		if not ok:
			continue
		_ab_dir.append(d)
		_ab_cos.append(cos(r * 1.3 / radius))
		_ab_r.append(r)
		var fl := -amp * rng.randf_range(1.8, 2.3)
		var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		for k in 8:   # (well below the sea floor round it, however deep that is)
			fl = minf(fl, raw_height((d + t1.rotated(d, k * TAU / 8.0) * (r * 1.8 / radius)).normalized()) - amp * 1.1)
		_ab_floor.append(fl)


var cave_seed := 0


## (Worker-safe: reads only the noises) The caves made - LAND_CAVES into
## hillsides (dry: above the sea), one into each abyss's wall - kept aside till
## merge_caves (the main thread) carves them. Their mouths are where the old caves' were (the same seed's, found
## the same way - _cave walks the old tunnels for nothing but that); what's under each is PlanetCaves' to grow.
func make_caves() -> void:
	if kind != "rocky":
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = cave_seed
	var tries := 0
	var land := 0
	var dry := radius + 3.0 if sea in [1, 3] else -INF   # (a sea world's caves kept above its sea level)
	while land < LAND_CAVES and tries < 400:
		tries += 1
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h := raw_height(d)
		if sea > 0 and h < 22.0:
			continue
		var t1 := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		var t2 := d.cross(t1)
		var e := 12.0 / radius
		var g := t1 * (raw_height((d + t1 * e).normalized()) - raw_height((d - t1 * e).normalized())) / 24.0 \
			+ t2 * (raw_height((d + t2 * e).normalized()) - raw_height((d - t2 * e).normalized())) / 24.0
		if g.length() < 0.3 or g.length() > 1.2:
			continue   # (a hillside: into it, level at first)
		var ok := true
		for c in _cave_new:
			if (c["mouth"] as Vector3).normalized().dot(d) > cos(500.0 / radius):
				ok = false
		if not ok:
			continue
		_cave(rng, d * (radius + h + 0.3), g.normalized(), false, dry)
		land += 1
	_make_dungeons()
	var lab := {}
	if labyrinth_here:
		lab = _make_labyrinth()
	for i in _ab_dir.size():   # (in the abyss's wall, down by its floor: out under the sea floor)
		var a := _ab_dir[i]
		var t1 := a.cross(Vector3.UP if absf(a.y) < 0.9 else Vector3.RIGHT).normalized().rotated(a, rng.randf() * TAU)
		var d := (a + t1 * (_ab_r[i] * 0.55 / radius)).normalized()
		_cave(rng, d * (radius + raw_height(d) + 2.5), t1, true, -INF)
	if not lab.is_empty():
		_cave_new.append(lab)   # (its great cavern: a cave of its own - last, the others' order as it was)
	var me: Variant = self   # (untyped: Morpheas's copy of this class isn't a PlanetShape)
	_cav_new = PlanetCaves.grow(me, _cave_new, cave_seed, world_type)


## The dungeons' sites: level, dry ground away from the towns (the old
## sites' seed: the same places as before), each laid out (CosmosDungeon) and
## sunk under its gateway, the ground over all of it DUNGEON_ROCK thick at least.
func _make_dungeons() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = dungeon_seed
	var tries := 0
	var k := 0
	var DG: GDScript = load("res://scripts/world/life/cosmos_dungeon.gd")
	while _dg_new.size() < DUNGEONS and tries < 600:
		tries += 1
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h := _plain(d)
		if sea > 0 and h < 2.0 or cleared(d):
			continue
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		if absf(_plain((d * radius + t * 10.0).normalized()) - h) > 2.5:
			continue
		var site_seed := rng.randi()
		k += 1
		if k % 2 == 1:
			continue   # (the old sites alternated with caves - in the ground now, their own)
		var way := t.rotated(d, rng.randf() * TAU)
		var dg := _sink(DG, d, h, way, site_seed)
		if not dg.is_empty():
			_dg_new.append(dg)


## A dungeon laid out under the gateway at `d` (its ground `h`), its passage
## down along `way`: its frame, its boxes - {} if it can't be (the sea over it).
func _sink(DG: GDScript, d: Vector3, h: float, way: Vector3, seed: int, maze := false) -> Dictionary:
	var L: Dictionary = DG.layout(seed, maze)
	var door: Vector3 = L["door"]
	var W: float = float(L.get("w", DG.CELL * float(L["n"])))
	var mouth := d * (radius + h)
	var floor_h := h - (1.5 if maze else 12.0)   # (the Labyrinth: in at the mountain's foot - level, if its rock's thick enough)
	var xf := Transform3D()
	for pass_ in 3:   # (deep enough under all of it: looked at again where it lands)
		var drop := h - floor_h
		var run := drop * 1.73 + (24.0 if maze else 6.0)   # (down at 30 degrees, the last 6 m level - the Labyrinth's cave deeper in)
		var door_at := mouth + way * run
		door_at = door_at.normalized() * (radius + floor_h)
		var u := door_at.normalized()
		var f := (way - u * way.dot(u)).normalized()
		var bas := Basis(f, u, f.cross(u))
		xf = Transform3D(bas, door_at - bas * door)
		var low := INF
		for i in 6:
			for j in 6:
				var q := xf * Vector3(-2.0 + (W + 4.0) * i / 5.0, 0.0, -2.0 + (W + 4.0) * j / 5.0)
				low = minf(low, _plain(q.normalized()))
		if sea > 0 and low < 2.0:
			return {}   # (the sea over it)
		var want := minf(low - DG.H - 0.6 - DUNGEON_ROCK, h - (1.5 if maze else 8.0))
		if sea > 0 and want < 1.0:
			return {}   # (its floor under the sea's level: the sea's face would cut through its rooms)
		if want >= floor_h - 0.5:
			break
		floor_h = want
	# The passage: from the gateway down to the doorway (2 m wide carves, floor at their bottom) - the Labyrinth's a
	# great cave mouth in the slope, its passage narrowing to the doorway.
	var door_w := xf * door
	var u0 := door_w.normalized()
	var level := door_w - (xf.basis.x * (24.0 if maze else 6.0))
	var r := 2.0
	var a := mouth - d * 0.5
	if maze:   # (a great cave from the slope's face all the way in, narrowing only at the maze's doorway)
		a = mouth - d * 1.0 - way * LABYRINTH_MOUTH * 0.6
		var n := int(ceil(a.distance_to(door_w) / 1.5))
		for i in n + 1:
			var f := float(i) / n
			var p := a.lerp(door_w, f)
			var rr := lerpf(LABYRINTH_MOUTH, 3.0, smoothstep(0.6, 1.0, f))
			_cave_dig(p + p.normalized() * rr * 0.75, rr)
	var steps := int(ceil(a.distance_to(level) / 1.0)) if not maze else -1
	for i in steps + 1:
		var p := a.lerp(level, float(i) / steps)
		_cave_dig(p + p.normalized() * r, r)
	for i in (7 if not maze else 0):
		var p := level.lerp(door_w, i / 6.0)
		_cave_dig(p + u0 * r, r)
	var boxes := PackedVector3Array()
	for b: AABB in DG.boxes_of(seed, maze):
		boxes.append(b.get_center())
		boxes.append(b.size * 0.5)
	var centre := xf * Vector3(W * 0.5, DG.H * 0.5, W * 0.5)
	return {"mouth": mouth, "way": way, "seed": seed, "frame": xf, "dir": d, "boxes": boxes, "centre": centre, "reach": W * 0.75 + 6.0, "maze": maze,
		"door_at": door_w}   # (where its passage meets its doorway: the Labyrinth's plan laid behind it - Cosmos.maze_frame)


var dungeon_seed := 0
var labyrinth_here := false   # (its record's "labyrinth": the Labyrinth in one of its mountains)
## The Labyrinth's mountain (`bluff`, _plain()): its front raised into a cliff from its foot (BLUFF_X in) to `top`
## (the mountain's height behind it), BLUFF_W either side of its axis, falling away past that, blended back into the
## mountain far behind - its face wavering. In it a great cavern (PlanetCaves.grow: a cave of its own, `lab_cave`):
## a dome LAB_RH m round, its middle LAB_IN in from the cliff's foot, its floor the foot's level, its crown LAB_COVER
## under the top - its mouth the dome's cut through the cliff (the terrain shader's portal), from the floor most of
## the way up; at its back a way on to the maze's doorway.
const BLUFF_X := 4.0          # m: the cliff's foot in from the mountain's foot
const BLUFF_FACE := 9.0       # m: the cliff's face, foot to top (steep: ~85 degrees)
const BLUFF_W := 120.0        # m: its full height either side of its axis (the maze's width under it, and more) ...
const BLUFF_SIDE := 45.0      # ... falling away over this
const BLUFF_BACK := 340.0     # m: blended back into the mountain past this (the maze's far end under it)
const LAB_IN := 30.0          # m: the cavern's middle in from the cliff's foot
const LAB_RH := 58.0          # m: its dome's half-width
const LAB_MID := 6.0          # m: its middle over its floor
const LAB_LIP_X := 3.0        # m along its way: its dome's air reaches its floor from here in (before it, none - the meadow whole)
const LAB_LIP_T := 2.0        # m further out for each metre up: the floor ramps up to the meadow at its mouth, no step under its edge


## The plane its dome's air is clipped by at its mouth (and the terrain shader's cut of the ground's face, and the
## voxels' share of it - VoxelsLook.lab_cut - the same plane): Vector4(normal, offset) - air only where p.dot(normal) >
## offset (p planet-local, not warped: all three agree to the millimetre). Its floor's air from LAB_LIP_X along `way` from
## the foot `d`, and LAB_LIP_T m further out for each metre up: a ramp up to the meadow, not a step with air under its edge.
static func lab_clip(d: Vector3, way: Vector3, hf: float, R: float) -> Vector4:
	var n := (way + d * LAB_LIP_T).normalized()
	var k := (LAB_LIP_X + LAB_LIP_T * (R + hf)) / sqrt(1.0 + LAB_LIP_T * LAB_LIP_T)
	return Vector4(n.x, n.y, n.z, k)
const LAB_COVER := 14.0       # m of rock over its crown
const LAB_LOW := 0.7          # its dome's height, of what the mountain would hold
const LAB_GEN := 4            # the Labyrinth's making: a world made by an older one grows it again, live (LabyrinthRegrow)
const LABYRINTH_MOUTH := 9.0  # m: (the old site's - _sink's maze way: a cave mouth's radius)
## [foot dir (3), way (3), side (3), foot's height, top, cos reach, phase] - or empty.
var bluff := PackedFloat64Array():
	set(v):
		bluff = v
		if _nat != null:
			_nat.set_bluff(v)
var _bluff_new := PackedFloat64Array()  # (made on the caves' worker; in with merge_caves)
var lab_cave := {}                      # its cavern: {c (its middle), up, rh, rv, floor (m over its middle), way (in)} - CosmosPlanet's portal
var _lab_cave_new := {}


## The Labyrinth (a world whose record says so - Amnissos): at the foot of a mountain - the most mountainous slope
## its seed's search finds, followed down to where it levels out - its front made a cliff (`bluff`), a great cavern in
## it (the cave site returned: PlanetShape.caves' last), the maze behind the cavern, its floor the cavern's.
func _make_labyrinth() -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = dungeon_seed * 7 + 41
	var DG: GDScript = load("res://scripts/world/life/cosmos_dungeon.gd")
	var seed := rng.randi()
	var L: Dictionary = DG.layout(seed, true)
	var W: float = L["w"]
	var found: Array = []   # [rise, d, h, way]
	for i in 700:
		var d := Vector3(rng.randfn(), rng.randfn(), rng.randfn()).normalized()
		var h := _plain(d, false)
		if h < 6.0 or cleared(d) or (sea > 0 and water_level(d) > h - 1.0):
			continue
		var t := d.cross(Vector3.UP if absf(d.y) < 0.9 else Vector3.RIGHT).normalized()
		for k in 6:   # (uphill: the way into the mountain)
			var way := t.rotated(d, TAU * k / 6.0)
			var rise := 1e9
			for j in 4:   # (the mountain over its footprint: the least of it)
				for m in 3:
					var q := (d * (radius + h) + way * (20.0 + (W + 10.0) * j / 3.0) + way.cross(d).normalized() * (W * 0.5) * (m - 1)).normalized()
					rise = minf(rise, _plain(q, false) - h)
			found.append([rise, d, h, way])
	found.sort_custom(func(a, b): return float(a[0]) > float(b[0]))
	for f in found.slice(0, 12):   # (the steepest slopes first: the first that takes it)
		var ft := _foot(f[1], f[3])
		if ft.is_empty():
			continue
		var got := _labyrinth_at(DG, ft[0], ft[1], ft[2], seed)
		if not got.is_empty():
			return got
	return {}


## Down the slope from `d` (against `way`) to the mountain's foot - where it levels out (or the water's near):
## [its direction, its height, the way in] - or [] (in the water).
func _foot(d: Vector3, way: Vector3) -> Array:
	var h := _plain(d, false)
	var w := (way - d * way.dot(d)).normalized()
	for i in 80:
		var q := (d * radius - w * 5.0).normalized()
		var hq := _plain(q, false)
		if hq > h - 0.35 or cleared(q) or (sea > 0 and water_level(q) > hq - 2.5):
			break
		d = q
		h = hq
		w = (w - d * w.dot(d)).normalized()
	if sea > 0 and water_level(d) > h - 2.0:
		return []
	return [d, h, w]


## The cliff's height at `d` (m over the radius) by its numbers `B` - -INF away from it.
func _bluff_of(d: Vector3, B: PackedFloat64Array) -> float:
	var c := d.dot(Vector3(B[0], B[1], B[2]))
	if c < B[11]:
		return -INF
	var x := radius * d.dot(Vector3(B[3], B[4], B[5])) / c
	var s := radius * d.dot(Vector3(B[6], B[7], B[8])) / c
	if x < 0.0:
		return -INF
	var ph := B[12]
	var xf := BLUFF_X + 3.5 * sin(s * 0.083 + ph) * smoothstep(LAB_RH * 0.6, LAB_RH + 10.0, absf(s)) + 1.5 * sin(s * 0.21 + ph * 2.3)   # (its foot's line wavering - straight across its cavern's mouth)
	var k := smoothstep(xf - 1.0, xf + BLUFF_FACE, x)
	k *= 1.0 - smoothstep(BLUFF_W + 10.0 * sin(x * 0.05 + ph), BLUFF_W + BLUFF_SIDE, absf(s))
	k *= 1.0 - smoothstep(BLUFF_BACK, BLUFF_BACK + 120.0, x)
	if k <= 0.0:
		return -INF
	var top := B[10] + 4.0 * sin(s * 0.05 + x * 0.04 + ph) + 2.0 * sin(s * 0.13 - x * 0.09)
	return B[9] + (top - B[9]) * k


## The Labyrinth at the foot `d` (its height `hf`), into the mountain along `way`: its cliff, its cavern, the maze -
## the cavern's cave site, or {} (a town in the way).
func _labyrinth_at(DG: GDScript, d: Vector3, hf: float, way: Vector3, seed: int) -> Dictionary:
	var side := way.cross(d).normalized()
	var at := func(x: float, s: float, a: float) -> Vector3: return (d * radius + way * x + side * s).normalized() * (radius + a)
	var peak := hf
	for i in 35:   # (the mountain behind: as high as the cliff goes)
		peak = maxf(peak, _plain((d * radius + way * (i * 10.0)).normalized(), false))
	var top := hf + clampf(peak - hf - 6.0, 70.0, 140.0)
	for i in 7:   # (no town under it)
		for j in 5:
			if cleared((at.call(i * 55.0, (j - 2) * 75.0, 0.0) as Vector3).normalized()):
				return {}
	var B := PackedFloat64Array([d.x, d.y, d.z, way.x, way.y, way.z, side.x, side.y, side.z, hf, top,
		cos((BLUFF_BACK + 150.0) / radius), float(seed % 1000) * 0.37])
	var rv := (top - hf - LAB_COVER - LAB_MID - 4.0) * LAB_LOW   # (its dome's half-height: its crown well under the top's lowest)
	var xc := BLUFF_X + LAB_IN
	var x_door := xc + LAB_RH + 6.0
	var L: Dictionary = DG.layout(seed, true)
	var door: Vector3 = L["door"]
	var W: float = L["w"]
	var fl := hf
	var xf := Transform3D()
	var door_w := Vector3.ZERO
	for pass_ in 3:   # (rock enough over the maze: its floor lower if not)
		door_w = at.call(x_door, 0.0, fl)
		var u := door_w.normalized()
		var f := (way - u * way.dot(u)).normalized()
		var bas := Basis(f, u, f.cross(u))
		xf = Transform3D(bas, door_w - bas * door)
		var low := INF
		for i in 6:
			for j in 6:
				var q := (xf * Vector3(-2.0 + (W + 4.0) * i / 5.0, 0.0, -2.0 + (W + 4.0) * j / 5.0)).normalized()
				low = minf(low, maxf(_plain(q, false), _bluff_of(q, B)))
		var want: float = low - float(DG.MAZE_H) - 0.6 - DUNGEON_ROCK
		if want >= fl - 0.5:
			break
		fl = want
	if sea > 0 and fl < 1.0:
		return {}
	var boxes := PackedVector3Array()
	for b: AABB in DG.boxes_of(seed, true):
		boxes.append(b.get_center())
		boxes.append(b.size * 0.5)
	_dg_new.append({"mouth": at.call(0.0, 0.0, hf), "way": way, "seed": seed, "frame": xf, "dir": d, "boxes": boxes,
		"centre": xf * Vector3(W * 0.5, DG.MAZE_H * 0.5, W * 0.5), "reach": W * 0.75 + 6.0, "maze": true,
		"door_at": door_w, "gate_at": at.call(x_door - 9.0, 0.0, fl)})   # (its gate: in the way on, before its doorway)
	_bluff_new = B
	var ctr: Vector3 = at.call(xc, 0.0, hf + LAB_MID)
	_lab_cave_new = {"c": ctr, "up": ctr.normalized(), "rh": LAB_RH, "rv": rv, "floor": -LAB_MID, "way": way,
		"cut": lab_clip(d, way, hf, radius)}
	return {"mouth": at.call(0.0, 0.0, hf + 0.3), "way": way, "under": false, "seed": seed ^ 0x5a5a, "dry": -INF,
		"chambers": [], "labyrinth": true, "hall": {"d": d, "way": way, "side": side, "hf": hf, "xc": xc, "rh": LAB_RH,
		"rv": rv, "mid": LAB_MID, "x_door": x_door, "door_floor": fl, "face": BLUFF_X + BLUFF_FACE, "top": top}}


## (Main thread) The caves made carved into the ground.
func merge_caves() -> void:
	var a := _cave_dig_new
	for i in range(0, a.size(), 6):
		add_dig(Vector3(a[i], a[i + 1], a[i + 2]), a[i + 3], a[i + 4], a[i + 5])
		_digs[_digs.size() - 1] += 2.0   # (a cave's own carve - 2 more: its walls the cave's rock, VoxelsLook)
	cave_n += a.size() / 6
	caves.append_array(_cave_new)
	_cave_new = []
	_cave_dig_new = PackedFloat64Array()
	if not _bluff_new.is_empty():   # (the Labyrinth's cliff, its cavern: the ground's height from now on)
		bluff = _bluff_new
		lab_cave = _lab_cave_new
		_bluff_new = PackedFloat64Array()
	if _cav_new != null:
		cav = _cav_new
		_cav_new = null
	if not _dg_new.is_empty():   # (the dungeons' boxes: new lists, whole - the workers read the old ones meanwhile)
		var inv := _dg_inv.duplicate()
		var cs := _dg_c.duplicate()
		var rs := _dg_reach.duplicate()
		var bx := _dg_box.duplicate()
		for dg in _dg_new:
			inv.append((dg["frame"] as Transform3D).affine_inverse())
			cs.append(dg["centre"])
			rs.append(dg["reach"])
			bx.append(dg["boxes"])
		_dg_box = bx
		_dg_inv = inv
		_dg_reach = rs
		_dg_c = cs
		dungeons.append_array(_dg_new)
		_dg_new = []
	crags_clear()


## A cave's site kept ({mouth, way, under, seed, dry} - PlanetCaves grows the rest). The old caves' tunnels are
## still walked here, carving nothing: the next site's draws come after theirs, so every mouth stays where the old
## saves know it (and each cave's seed: its chest's key).
func _cave(rng: RandomNumberGenerator, at: Vector3, way: Vector3, under: bool, dry: float) -> void:
	var cave := {"mouth": at, "way": way, "under": under, "seed": rng.randi(), "dry": dry, "chambers": []}
	_tunnel(rng, at, way, rng.randf_range(140.0, 220.0), 2.8, 3, dry)
	for k in 5:   # (the old hall's draws)
		rng.randf()
		rng.randf_range(0.0, 2.0)
		rng.randf_range(0.8, 1.0)
	_cave_new.append(cave)


## (The old caves' walk, for its draws alone: a winding passage from `p` along `dir`, `branches` side passages
## off it, a chamber at its end - nothing carved.)
func _tunnel(rng: RandomNumberGenerator, p: Vector3, dir: Vector3, length: float, r: float, branches: int, dry: float) -> void:
	var went := 0.0
	var pitch := 0.0
	while went < length:
		var u := p.normalized()
		var gh := raw_height(u)
		var depth := radius + gh - p.length()
		var want := 0.0
		if went > 10.0:
			want = -0.45 if depth < r + 6.0 else (-0.2 if depth < 28.0 else rng.randf_range(-0.12, 0.08))
		if p.length() - r < dry:
			want = 0.2
		pitch = lerpf(pitch, want, 0.25)
		var f := (dir - u * dir.dot(u)).normalized().rotated(u, rng.randfn(0.0, 0.09))
		dir = f
		var step := r * 0.55
		p += (f * cos(pitch) + u * sin(pitch)) * step
		r = clampf(r + rng.randfn(0.0, 0.12), 2.4, 3.4)
		went += step
		if branches > 0 and went > 25.0 and rng.randf() < step / 55.0:
			branches -= 1
			var turn := rng.randf_range(0.6, 1.3) * (1.0 if rng.randf() < 0.5 else -1.0)
			_tunnel(rng, p, f.rotated(u, turn), length * rng.randf_range(0.3, 0.55), r, 0, dry)
	rng.randf_range(5.0, 7.5)
	for k in 3:
		rng.randf()
		rng.randf_range(0.5, 0.8)
		rng.randf_range(-0.5, 1.5)
		rng.randf_range(0.6, 0.85)


func _cave_dig(p: Vector3, r: float, ground := NAN) -> void:
	var d := p.normalized()
	_cave_dig_new.append_array([d.x, d.y, d.z, r, p.length() - radius, raw_height(d) if is_nan(ground) else ground])


# --- Each empire's worlds -----------------------------------------------------------------
## The land of each empire's systems, a nudge on the planet type's own colours
## (PlanetGen's): soil and rock, the green lowlands (and the plants: `flora`,
## CosmosFlora), the beaches, the sea's shallows and deeps, the air. Minoa warm
## ochre and lush green over turquoise shallows; Athens pale limestone and
## silver-green olive by clear blue seas; Sparta rust-red earth, khaki grass,
## dark seas; Mycenae golden-brown and amber grass; Ionia dark soil, emerald,
## lapis seas; the Cyclades white-grey rock, dry scrub, aquamarine shallows;
## the Sea Peoples' ashen, scorched worlds.
const EMPIRE_LAND := {
	"minoa": {"soil": Color(0.64, 0.45, 0.22), "green": Color(0.12, 0.42, 0.14), "sand": Color(0.86, 0.73, 0.5),
		"shallow": Color(0.08, 0.74, 0.7), "deep": Color(0.02, 0.2, 0.34), "air": Color(0.45, 0.8, 1.0), "flora": Color(0.1, 0.44, 0.12)},
	"athens": {"soil": Color(0.78, 0.76, 0.7), "green": Color(0.44, 0.52, 0.4), "sand": Color(0.9, 0.88, 0.82),
		"shallow": Color(0.2, 0.56, 0.9), "deep": Color(0.03, 0.15, 0.46), "air": Color(0.5, 0.75, 1.0), "flora": Color(0.5, 0.58, 0.46)},
	"sparta": {"soil": Color(0.58, 0.24, 0.12), "green": Color(0.48, 0.45, 0.22), "sand": Color(0.72, 0.5, 0.34),
		"shallow": Color(0.08, 0.32, 0.42), "deep": Color(0.01, 0.05, 0.14), "air": Color(0.6, 0.66, 0.85), "flora": Color(0.5, 0.47, 0.22)},
	"mycenae": {"soil": Color(0.6, 0.44, 0.22), "green": Color(0.6, 0.5, 0.18), "sand": Color(0.88, 0.72, 0.42),
		"shallow": Color(0.16, 0.52, 0.58), "deep": Color(0.04, 0.13, 0.28), "air": Color(0.66, 0.74, 0.92), "flora": Color(0.66, 0.5, 0.16)},
	"ionia": {"soil": Color(0.22, 0.15, 0.1), "green": Color(0.05, 0.44, 0.22), "sand": Color(0.6, 0.54, 0.42),
		"shallow": Color(0.08, 0.32, 0.74), "deep": Color(0.03, 0.05, 0.34), "air": Color(0.42, 0.6, 1.0), "flora": Color(0.04, 0.48, 0.24)},
	"cyclades": {"soil": Color(0.86, 0.85, 0.82), "green": Color(0.52, 0.5, 0.34), "sand": Color(0.95, 0.93, 0.87),
		"shallow": Color(0.12, 0.84, 0.8), "deep": Color(0.02, 0.28, 0.42), "air": Color(0.55, 0.84, 1.0), "flora": Color(0.54, 0.52, 0.32)},
	"pirates": {"soil": Color(0.19, 0.17, 0.16), "green": Color(0.27, 0.25, 0.19), "sand": Color(0.4, 0.37, 0.34),
		"shallow": Color(0.16, 0.28, 0.3), "deep": Color(0.03, 0.06, 0.09), "air": Color(0.62, 0.58, 0.55), "flora": Color(0.25, 0.22, 0.16)},
}
## How far each planet type leans to its empire's land (an ice world stays
## icy, a volcanic one volcanic; the moons a faint touch, the giants none).
const EMPIRE_LEAN := {"ocean": 0.4, "ice": 0.18, "volcanic": 0.15, "moon": 0.07}


## Nudges PlanetGen look `L` (in place) towards `empire`'s land, by `type`.
static func _empire_tint(L: Dictionary, empire: String, type: String) -> void:
	var E: Dictionary = EMPIRE_LAND.get(empire, {})
	var k := float(EMPIRE_LEAN.get(type, 0.0))
	if E.is_empty() or k <= 0.0 or int(L.get("mode", 0)) == 1:
		return
	var green := type == "ocean"   # (the lowlands green: the sea worlds; the others' land is bare)
	var pairs := {"land_low": ["sand" if green else "soil", k * 0.9], "land_mid": ["green" if green else "soil", k],
		"land_high": ["soil", k], "land_peak": ["soil", k * 0.25], "biome_color": ["green" if green else "soil", k]}
	if type == "ocean":
		pairs["water_shallow"] = ["shallow", k * 1.1]
		pairs["water_deep"] = ["deep", k]
	for key in pairs:
		if L.has(key):
			L[key] = (L[key] as Color).lerp(E[pairs[key][0]], pairs[key][1])
	if L.has("atmosphere") and type != "volcanic":
		L["atmosphere"] = (L["atmosphere"] as Color).lerp(E["air"], k * 0.7)
	L["flora"] = E["flora"]
	L["flora_k"] = k * 1.3


## Metres above the radius at unit direction `d` (from the planet's centre) -
## the ground as it was made (what's dug out of it: the carves, `density`). `cliff` false: without the Labyrinth's
## mountain (its site looked for - the same whether it's made yet or not).
func height(d: Vector3, cliff := true) -> float:
	var n := _nat
	if n != null:
		return n.height(d, 7 if cliff else 6)
	return _ground(d, cliff, water, true)


## The ground without its crags: what its caves', dungeons' and the Labyrinth's sites are chosen by (as raw_height is the
## towns', the harbours' and the sea lanes') - so they're where every save knows them, whatever the crags are made like.
func _plain(d: Vector3, cliff := true) -> float:
	var n := _nat
	if n != null:
		return n.height(d, 3 if cliff else 2)
	return _ground(d, cliff, water)


## The ground at `d` without its lakes' bowls and its rivers' beds (PlanetWater's own look at the land - its
## water made again live: river_traffic.gd).
func height_dry(d: Vector3) -> float:
	var n := _nat
	if n != null:
		return n.height(d, 1)
	return _ground(d, true, null)


func _ground(d: Vector3, cliff: bool, wt: PlanetWater, crags := false) -> float:
	var h := raw_height(d)
	if crags:
		h += crag(d, h)
	if wt != null:   # (its lakes' bowls, its rivers' beds)
		h = wt.carve(d, h)
	var bl := bluff
	if cliff and not bl.is_empty():   # (the Labyrinth's mountain: its front a cliff)
		h = maxf(h, _bluff_of(d, bl))
	var near: Variant = _flats_at(d)
	if near == null:
		return h
	var fdir := _fdir   # (each list read once: set_flats may swap them meanwhile, on the main thread)
	var fout := _fout
	var fin := _fin
	var fh := _fh
	var fround := _fround
	var fdug := _fdug
	for i: int in near:
		if i >= fdir.size() or i >= fout.size() or i >= fh.size() or i >= fdug.size() or i >= fround.size() or i >= fin.size():
			continue   # (an old grid's index past fewer flats: a world's harbours made again)
		var c := d.dot(fdir[i])
		if c > fout[i]:   # (the town's plane, through its middle, flat - not round; a harbour's: round, level with its sea)
			h = lerpf(h, (fh[i] if fround[i] == 1 else fh[i] / c) - radius, smoothstep(fout[i], fin[i], c))
			if fdug[i] != null:   # (its canals: the ground dug out under them)
				var g: Array = fdug[i]
				var k := fh[i] / c
				var lx := d.dot(g[0]) * k
				var lz := d.dot(g[1]) * k
				if c > fin[i]:
					var r: PackedFloat32Array = g[2]
					for j in range(0, r.size(), 4):
						if lx > r[j] and lz > r[j + 1] and lx < r[j + 2] and lz < r[j + 3]:
							h -= float(g[3])
							break
				if sea == 1 and g.size() > 5:   # (a world with rivers: a Minoan city's outlet - TownCanal - and the river's cut on from it)
					var o: PackedFloat32Array = g[4]
					if c > fin[i]:
						for j in range(0, o.size(), 4):
							if lx > o[j] and lz > o[j + 1] and lx < o[j + 2] and lz < o[j + 3]:
								h = minf(h, fh[i] / c - radius - float(g[3]))
								break
					var q: PackedFloat32Array = g[5]
					if q.size() == 5 and lx > q[0] and lz > q[1] and lx < q[2] and lz < q[3]:
						h = minf(h, q[4])
						if wt != null:   # (its bed under its water where it steps down past the town - the town's blend over the carve: carved again)
							h = wt.carve(d, h)
	return h


# --- Dug ground: the carves --------------------------------------------------------------
## Digging (CosmosDeposits) carves spheres out of the solid ground - true 3D:
## pits, trenches, tunnels, overhangs. The ground is solid below the
## heightfield (height()) except inside a carve: `density` (> 0 air, < 0
## solid). Where they are, the ground's drawn by CosmosVoxels (its voxels
## meshed round the carves) and the heightfield isn't drawn inside them (the
## terrain shader's `cuts`). Each carve: its middle `top` m above the radius in
## direction `d`, `r` wide; kept per planet in the save (CosmosGame.extra
## "digs": [x, y, z, r, top] each - `saved`, the same Array, appended to).
## Looked up on the main thread through a hash of DIG_CELL cells (by their
## direction); the workers get snapshots (digs_near).
const DIG_CELL := 16.0
const DIG_MAX := 8000
const CRUMBLE := 0.35       # m: a carve's wall rough by up to this
var dig_n := 0
var _digs := PackedFloat64Array()    # per carve (6 floats): dir x y z, radius m, its middle's height m, (spare)
var _dig_hash := {}                  # Vector3i -> PackedInt32Array of carves
var saved: Array = []                # (the save's list)


## Carve a sphere `r` wide at `d` (unit), its middle `top` m above the radius -
## unless one's already within a fifth of `r` of it. Its index, or -1.
func dig(d: Vector3, r: float, top: float) -> int:
	var p := d * (radius + top)
	for k in _cell_digs(p):
		if _centre(k).distance_to(p) < r * 0.2:
			return -1
	if dig_n - cave_n >= DIG_MAX:
		return -1
	add_dig(d, r, top)
	saved.append([snappedf(d.x, 0.000001), snappedf(d.y, 0.000001), snappedf(d.z, 0.000001), snappedf(r, 0.01), snappedf(top, 0.01)])
	return dig_n - 1


## A carve added as it is (loading the save).
func add_dig(d: Vector3, r: float, top: float, ground := NAN) -> void:
	var opens := 1.0 if top + r + CRUMBLE + 0.6 > (height(d) if is_nan(ground) else ground) else 0.0   # (it breaks the ground's face: the heightfield cut there)
	_digs.append_array([d.x, d.y, d.z, r, top, opens])
	var k := dig_n
	dig_n += 1
	var p := d * radius
	var lo := ((p - Vector3.ONE * (r + 2.0)) / DIG_CELL).floor()
	var hi := ((p + Vector3.ONE * (r + 2.0)) / DIG_CELL).floor()
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var key := Vector3i(x, y, z)
				var l: PackedInt32Array = _dig_hash.get(key, PackedInt32Array())
				l.append(k)
				_dig_hash[key] = l


## Carve `k`'s middle (planet-local).
func _centre(k: int) -> Vector3:
	return Vector3(_digs[k * 6], _digs[k * 6 + 1], _digs[k * 6 + 2]) * (radius + _digs[k * 6 + 4])


func _cell_digs(p: Vector3) -> PackedInt32Array:
	var c := (p.normalized() * radius / DIG_CELL).floor()
	return _dig_hash.get(Vector3i(int(c.x), int(c.y), int(c.z)), PackedInt32Array())


## Any carve near planet-local `p` (main thread)?
func carved_near(p: Vector3) -> bool:
	for i in _dg_c.size():   # (a dungeon's rooms)
		if p.distance_to(_dg_c[i]) < _dg_reach[i]:
			return true
	if dig_n > 0 and not _cell_digs(p).is_empty():
		return true
	var cv := cav
	return cv != null and cv.near(p)   # (a cave's passages, its caverns)


## The carves near planet-local `p`, packed (6 floats each) - the main thread's lookup.
func _near_digs(p: Vector3) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	for k in _cell_digs(p):
		out.append_array(_digs.slice(k * 6, k * 6 + 6))
	return out


## A snapshot of the carves within `reach` m of planet-local `p`, packed - for a
## worker (`opening`: only those that break the ground's face - a patch's). From
## the hash's cells round it (thousands of carves: the caves).
func digs_near(p: Vector3, reach: float, opening := false) -> PackedFloat64Array:
	var out := PackedFloat64Array()
	if dig_n == 0:
		return out
	var q := p.normalized() * radius
	var lo := ((q - Vector3.ONE * reach) / DIG_CELL).floor()
	var hi := ((q + Vector3.ONE * reach) / DIG_CELL).floor()
	var seen := {}
	for x in range(int(lo.x), int(hi.x) + 1):
		for y in range(int(lo.y), int(hi.y) + 1):
			for z in range(int(lo.z), int(hi.z) + 1):
				var l = _dig_hash.get(Vector3i(x, y, z))
				if l == null:
					continue
				for k: int in l:
					if seen.has(k):
						continue
					seen[k] = true
					if opening and fmod(_digs[k * 6 + 5], 2.0) < 0.5:
						continue
					if _centre(k).distance_to(p) < reach + _digs[k * 6 + 3]:
						out.append_array(_digs.slice(k * 6, k * 6 + 6))
	return out


## Every carve within `reach` of `p`: [distance, centre, r], nearest first, `most`
## of them (`opening`: only those breaking the ground's face - the terrain shader's cuts).
func cuts_near(p: Vector3, reach: float, most: int, opening := false) -> Array:
	var out := []
	for k in dig_n:
		if opening and fmod(_digs[k * 6 + 5], 2.0) < 0.5:
			continue
		var c := _centre(k)
		var dd := c.distance_to(p)
		if dd < reach:
			out.append([dd, c, _digs[k * 6 + 3]])
	out.sort_custom(func(a, b): return a[0] < b[0])
	return out.slice(0, most)


## The ground at planet-local `p`: > 0 air (m to the surface, roughly), < 0
## solid - the heightfield's, then the carves `pk` (a worker's snapshot; none
## given: looked up here, main thread).
func density(p: Vector3, pk: Variant = null) -> float:
	var r0 := p.length()
	var cv := cav
	var dn := -1000.0   # (deep in a cave's rock: the ground's face far overhead - its height not looked up)
	if cv == null or not cv.deep(p):
		dn = r0 - (radius + height(p / r0))
	var k: PackedFloat64Array = pk if pk != null else _near_digs(p)
	return carve(p, dn, k)


## Density `dn` at `p` with the carves `pk` cut out of it.
## A carve's wall in and out by up to CRUMBLE (a noise): rough, crumbled
## edges, not a ball's - the same for the voxels, the walker, the shader (its
## cut reaches CRUMBLE further).
## `cand`: a chunk's own shapes of the caves (PlanetCaves.shapes_in - a worker's); none given: looked up.
func carve(p: Vector3, dn: float, pk: PackedFloat64Array, cand: Variant = null) -> float:
	var cv := cav
	if cv != null:   # (the caves: their passages, their caverns - and their big dripstones, the main thread's)
		var a := cv.air(p, cand)
		if a > dn:
			dn = a
			if cand == null and not cv.drips.is_empty():
				dn = minf(dn, cv.drip(p))
	var cs := _dg_c   # (the dungeons' boxes: straight-walled, no crumble)
	for i in cs.size():
		if p.distance_to(cs[i]) < _dg_reach[i]:
			var l: Vector3 = (_dg_inv[i] as Transform3D) * p
			var bx: PackedVector3Array = _dg_box[i]
			for j in range(0, bx.size(), 2):
				var q := (l - bx[j]).abs() - bx[j + 1]
				var sd := Vector3(maxf(q.x, 0.0), maxf(q.y, 0.0), maxf(q.z, 0.0)).length() + minf(maxf(q.x, maxf(q.y, q.z)), 0.0)
				dn = maxf(dn, -sd)
	var nz := INF
	for i in range(0, pk.size(), 6):
		var c := Vector3(pk[i], pk[i + 1], pk[i + 2]) * (radius + pk[i + 4])
		var gap := pk[i + 3] + CRUMBLE - p.distance_to(c)
		if gap <= dn:
			continue   # (can't beat what's there even at its roughest)
		if nz == INF:
			nz = _crumble.get_noise_3dv(p) * CRUMBLE
		dn = maxf(dn, gap - CRUMBLE + nz)
	return dn


## The floor under planet-local `p` (m above the radius): down from a little
## over `p` to the first solid ground - into a pit, along a tunnel's floor;
## from inside the solid, up to where it ends (main thread).
func floor_below(p: Vector3) -> float:
	var u := p.normalized()
	var hg := height(u)
	if p.length() > radius + hg + 0.6:
		p = u * (radius + hg)   # (high above: looked for from the ground's face down - a pit's floor; not 24 m under you in the air)
	var pk := _near_digs(p)
	var at := p + u * 0.6
	if density(at, pk) < 0.0:
		for k in 12:   # (in the rock: up out of it)
			at += u * 0.25
			if density(at, pk) >= 0.0:
				break
		return at.length() - radius
	var step := 0.3
	var lo := at
	for k in 80:
		var nx := lo - u * step
		if density(nx, pk) < 0.0:
			var hi := nx
			for q in 6:
				var mid := (lo + hi) * 0.5
				if density(mid, pk) < 0.0:
					hi = mid
				else:
					lo = mid
			return lo.length() - radius
		lo = nx
	return lo.length() - radius


## Planet-local `p` pushed out of the solid ground (along the way to air), `m` clear.
func push_out(p: Vector3, m: float) -> Vector3:
	var pk := _near_digs(p)
	for k in 6:
		var dn := density(p, pk)
		if dn >= m:
			return p
		var e := 0.15
		var g := Vector3(density(p + Vector3(e, 0, 0), pk) - density(p - Vector3(e, 0, 0), pk),
			density(p + Vector3(0, e, 0), pk) - density(p - Vector3(0, e, 0), pk),
			density(p + Vector3(0, 0, e), pk) - density(p - Vector3(0, 0, e), pk))
		if g.length() < 0.0001:
			g = p
		p += g.normalized() * (m - dn + 0.02)
	return p


## (Worker) Whether the carves `pk` cut the ground at `d` (its plants and boulders go).
func dug_here(d: Vector3, pk: PackedFloat64Array) -> bool:
	if pk.is_empty():
		return false
	var g := d * (radius + height(d))
	for i in range(0, pk.size(), 6):
		var c := Vector3(pk[i], pk[i + 1], pk[i + 2]) * (radius + pk[i + 4])
		if g.distance_to(c) < pk[i + 3] + CRUMBLE + 0.3:
			return true
	return false


## Ground built over (CosmosStructure: foundations, furniture set on the ground) -
## no boulders or plants: owner -> [cap dir, cap cos, dirs, cos each].
var _bare := {}
var _bare_list: Array = []


func set_bare(owner: String, dirs: PackedVector3Array, coss: PackedFloat32Array) -> void:
	if dirs.is_empty():
		_bare.erase(owner)
	else:
		var c := Vector3.ZERO
		for d in dirs:
			c += d
		c = c.normalized()
		var lo := 1.0
		for i in dirs.size():
			lo = minf(lo, cos(acos(clampf(c.dot(dirs[i]), -1.0, 1.0)) + acos(clampf(coss[i], -1.0, 1.0))))
		_bare[owner] = [c, lo, dirs, coss]
	# (a new list: the workers reading the old one keep it - and the last few kept alive here: a worker taking hold of
	# the old one just as it's swapped out would take hold of a freed list - the roads set dozens as a world comes in)
	var old: Array = get_meta("bare_old", [])
	old.append(_bare_list)
	if old.size() > 16:
		old.pop_front()
	set_meta("bare_old", old)
	_bare_list = _bare.values()


func bare(d: Vector3) -> bool:
	var l: Array = _bare_list   # (once: set_bare swaps it on the main thread)
	for b in l:
		if d.dot(b[0]) < b[1]:
			continue
		var dirs: PackedVector3Array = b[2]
		var coss: PackedFloat32Array = b[3]
		for i in dirs.size():
			if d.dot(dirs[i]) > coss[i]:
				return true
	return false


## True where a town stands (no boulders or plants).
func cleared(d: Vector3) -> bool:
	var near: Variant = _flats_at(d)
	if near != null:
		var fdir := _fdir
		var fclear := _fclear
		for i: int in near:
			if i < fdir.size() and i < fclear.size() and d.dot(fdir[i]) > fclear[i]:
				return true
	var wt := water
	return wt != null and wt.covered(d)   # (and its lakes and rivers, their very edges)


## Its lakes and rivers (sea worlds: PlanetWater.make - a worker's, at the planet's
## setup; null till then, and on the other worlds). Set once, whole: then only read.
var water: PlanetWater = null:
	set(w):
		if water != null and w != water:   # (kept: a worker may be reading it)
			set_meta("water_kept", get_meta("water_kept", []) + [water])
		water = w
		if _nat != null:
			_native_water()


## The water's surface at `d` (m above the radius): the sea's (0), a lake's or a
## river's where one is - the highest of them - else -INF (no water: the ground's
## the thing; where the ground's over it, it's dry land).
func water_level(d: Vector3) -> float:
	var lv := 0.0 if sea == 1 else -INF
	var wt := water
	if wt != null:
		lv = maxf(lv, wt.level(d))
	return lv


## The current at `d` (m/s, planet-local, along the ground): a river's, a lake's drift.
func water_flow(d: Vector3) -> Vector3:
	var wt := water
	return wt.flow(d) if wt != null else Vector3.ZERO


## The land as the noises make it (before the towns' levelling).
func raw_height(d: Vector3) -> float:
	var nat := _nat
	if nat != null:
		return nat.raw(d)
	if kind == "gas":
		return 0.0
	var e := _cont.get_noise_3dv(d) - shift
	var m := _ridge.get_noise_3dv(d) * 0.5 + 0.5
	var h := e * amp
	var land := smoothstep(-0.02, 0.3, e)
	# Mountain ranges on land, rising from the coasts inland.
	h += ridges * amp * 1.6 * m * m * m * land
	var p := d * radius
	var mid := _mid.get_noise_3dv(p)
	# Mountain chains: long belts along the belt noise's zero lines, ridged
	# peaks on a broad rise - inland, the coasts left low (the towns' ground).
	var bn := _belt.get_noise_3dv(d)
	var belt := smoothstep(0.5, 0.92, 1.0 - absf(bn) * 3.2) * smoothstep(0.12, 0.42, e)
	if belt > 0.0:
		h += mountains * amp * belt * (0.5 + 2.6 * m * m + 0.35 * mid)
	# Valleys: wide U-shaped troughs, cut deepest into the high ground; dry
	# on the sea worlds (their floors kept above the shore).
	if valleys > 0.0 and h > 0.0:
		var v := absf(_valley.get_noise_3dv(p))
		if v < VALLEY_W:
			var u := smoothstep(VALLEY_W, VALLEY_W * 0.2, v)
			var cut := valleys * u * (amp * 0.05 + 0.72 * maxf(h - amp * 0.15, 0.0))   # (shallow in the lowlands, deep in the heights)
			h = maxf(h - cut, minf(h, 4.0)) if sea > 0 else h - cut
	# Canyons: narrow, winding, steep walls in ledges, flat floors - in the
	# basins between the chains; their floors below the sea: rivers.
	var cm := canyons * land * smoothstep(0.3, 0.55, absf(bn)) * (1.0 - belt)
	if sea == 1 and e < 0.0:   # (and on the sea floor: trenches out across it)
		cm = maxf(cm, canyons * smoothstep(0.0, -0.12, e) * smoothstep(0.2, 0.45, absf(bn)) * 1.2)
	if cm > 0.0:
		var c := absf(_canyon.get_noise_3dv(p))
		if c < CANYON_W:
			var t := clampf((CANYON_W - c) / (CANYON_W * 0.75), 0.0, 1.0)   # 0 at the rim, 1 on the floor
			var k := t * 3.0
			var f := minf(floorf(k), 2.0)
			var step := (f + smoothstep(0.35, 1.0, k - f)) / 3.0             # (ledges)
			var cut := cm * step * (amp * 0.7 + 0.5 * maxf(h, 0.0))
			h = maxf(h - cut, minf(h, -amp * 0.06)) if sea > 0 and h > -amp * 0.06 else h - cut   # (on land a river's depth; the sea floor's: all of it)
	if craters > 0.0:
		var c := _crater.get_noise_3dv(d) * 0.5 + 0.5      # 0 at a crater's middle
		var bowl := smoothstep(0.05, 0.45, c) - 1.0
		var rim := exp(-pow((c - 0.47) * 9.0, 2.0)) * 0.45
		h += craters * amp * 0.9 * (bowl + rim)
	h += mid * (2.5 + amp * 0.035)
	h += _fine.get_noise_3dv(p) * 1.4
	if sea == 1 and h < 0.0:
		# (a sea of water: shallow only by its shores - a beach a few tens of metres out -
		# then shelving down ever steeper to the deep, a few hundred metres at most)
		var x := -h
		var dd := 0.55 * x + SHELF * x * x
		h = -dd / (1.0 + dd / (amp * 5.0))   # (eased off: never past ~5 amp)
	elif sea > 0 and h < 0.0:
		h *= 0.55          # (gentler sea floors)
	elif sea > 0 and h < amp * 0.05:
		h *= lerpf(0.4, 1.0, h / (amp * 0.05))   # (beaches: flat near the shore)
	for i in _ab_dir.size():   # (the abysses: down in ledges to their floors, a low lip round them)
		if d.dot(_ab_dir[i]) > _ab_cos[i]:
			var t := (d - _ab_dir[i]).length() * radius / _ab_r[i]   # (0 its middle, 1 its rim)
			var k := clampf((1.0 - t) / 0.35, 0.0, 1.0) * 4.0
			var f := minf(floorf(k), 3.0)
			var step := (f + smoothstep(0.4, 1.0, k - f)) / 4.0
			var lip := exp(-pow((t - 1.06) * 7.0, 2.0)) * amp * 0.06
			h = lerpf(h + lip, _ab_floor[i] + mid * amp * 0.03, step)
	return h


## The crags: what the weather's made of the high ground `h` (raw_height) at `d` - m to add to it. Ribs and gullies
## down the mountains' sides, cliffs in bands with ledges between them, tors breaking out; on the worlds without a sea
## small craters among the big ones. Only on the high ground (the towns, the harbours, the rivers' plains and the
## shores as they were), none over a cave, a dungeon or the Labyrinth (crags_clear) - and on a world with a sea it's
## only ever rock added: nothing standing or flowing there is left in the air.
func crag(d: Vector3, h: float) -> float:
	var nat := _nat
	if nat != null:
		return nat.crag(d, h)
	if kind == "gas":
		return 0.0
	var wild := sea == 0 or sea == 3     # (nobody's towns: rugged lower down)
	var k := smoothstep(amp * 0.04, amp * 0.35, h) if wild else smoothstep(amp * 0.34, amp * 0.85, h)
	var pits := craters > 0.0 and sea == 0
	if k <= 0.0 and not pits:
		return 0.0
	var clear := 1.0
	var off: Variant = null
	if has_meta(&"crag_off"):
		var slots: Array = get_meta(&"crag_off")
		off = slots[int(slots[0])]
	if off != null:
		for o: Vector4 in off:
			var c := d.x * o.x + d.y * o.y + d.z * o.z
			if c > o.w:   # (o.w the cos of its reach: CRAG_BARE of it bare, then growing back)
				clear = minf(clear, smoothstep(CRAG_BARE * CRAG_BARE, 1.0, (1.0 - c) / (1.0 - o.w)))
		if clear <= 0.0:
			return 0.0
	var p := d * radius
	var out := 0.0
	if k > 0.0:
		var bold := clampf(mountains, 0.4, 1.3)
		var g := clampf(_ridge.get_noise_3dv(p * CRAG_RIB) * 0.5 + 0.5, 0.0, 1.0)
		out = g * g * amp * 0.30 * bold * k
		var where := _mid.get_noise_3dv(p * 0.19 + Vector3(31.0, 7.0, 13.0))
		var bands := smoothstep(-0.08, 0.14, where) * k
		if bands > 0.0:   # (each band's foot a cliff, its top a ledge)
			var q := (h + out) / CRAG_BAND + where * 2.0
			var f := q - floorf(q)
			out += maxf(smoothstep(0.0, 0.42, f) - f, 0.0) * CRAG_BAND * bands
		var tw := smoothstep(0.02, 0.24, -where) * k
		if tw > 0.0:
			var t := clampf(_ridge.get_noise_3dv(p * CRAG_TOR) * 0.5 + 0.5, 0.0, 1.0)
			out += smoothstep(0.62, 0.95, t) * 6.5 * tw
	if pits:
		for m: float in [2.3, 5.1]:
			var c := _crater.get_noise_3dv(d * m + Vector3(m, 0.0, 0.0)) * 0.5 + 0.5
			out += craters * amp * 0.55 / m * (smoothstep(0.05, 0.34, c) - 1.0 + exp(-pow((c - 0.36) * 11.0, 2.0)) * 0.5) * smoothstep(0.62, 0.3, c)
	return out * clear


const CRAG_RIB := 1.0 / 640.0    # (the ridges' noise again, metres in: ribs ~350 m apart, their own down to ~20 m)
const CRAG_TOR := 1.0 / 58.0     # (tors ~30 m apart)
const CRAG_BAND := 19.0          # m: a cliff band and its ledge
const CRAG_BARE := 0.75          # (of a site's reach: no crags at all)
const CRAG_FARMS := 440.0        # m out from a city: its farmland's rings (town_farms.gd RING0 + RINGS x (RING_D + RING_GAP))


## Round its towns and their farmland (set_flats), its caves, its dungeons and the Labyrinth no crags (merge_caves: their ground as they were made for). Whole new
## each time, put in place at the end: the workers read it meanwhile.
func crags_clear() -> void:
	var a := PackedVector4Array()
	for c in crag_sites():
		var d: Vector3 = c[0]
		a.append(Vector4(d.x, d.y, d.z, cos(float(c[1]) / radius)))
	# (kept by each world itself, in slots taken in turn - [which one now, slot...]: the workers may be reading the last one
	# meanwhile, so it's never written over. One table for every world, swapped under them, crashed)
	if _nat != null:
		_nat.set_crags_off(a)
	if not has_meta(&"crag_off"):
		var made := []
		made.resize(9)
		made[1] = a
		made[0] = 1
		set_meta(&"crag_off", made)
		return
	var slots: Array = get_meta(&"crag_off")
	var i := int(slots[0]) % 8 + 1
	slots[i] = a
	slots[0] = i


## What stands clear of the crags: [direction, reach (m)] each.
func crag_sites() -> Array:
	var out: Array = []
	for c in caves:
		if not c.get("under", false):
			out.append([(c["mouth"] as Vector3).normalized(), 620.0 if c.get("labyrinth", false) else 340.0])
	for f in flats:   # (the towns: a city's fields and farms round it as they were laid out)
		if f.size() > 5 and f[5] is bool:
			continue   # (a harbour's yard)
		var fr := acos(clampf(float(f[1]), -1.0, 1.0)) * radius
		out.append([(f[0] as Vector3).normalized(), (fr + (CRAG_FARMS if fr > 120.0 else 90.0)) / CRAG_BARE])
	for g in dungeons:
		out.append([(g["centre"] as Vector3).normalized(), float(g["reach"]) + 160.0])
	return out


# --- The same, native ----------------------------------------------------------------------

## The ground worked out in C++ (native/src/ground.cpp: raw_height, crag, _ground - the functions above, step by step), or
## null: the library's not there, a gas giant, a shape of its own (Morpheas's stand-ins). What it reads is given to it
## whole whenever it changes: _native_up (the numbers), set_flats, crags_clear, the setters of `water` and `bluff`.
## A formula changed here is changed there too (tests/test_native_ground.gd).
var _nat: RefCounted = null


func _native_up() -> void:
	if kind == "gas" or (get_script() as Script).resource_path != "res://scripts/world/space/planet_shape.gd":
		return
	var n := NATIVE.make(&"AtrGround")
	if n == null:
		return
	n.setup([PackedFloat64Array([radius, amp, ridges, craters, shift, mountains, valleys, canyons, float(sea)]),
		[_cont, _ridge, _mid, _fine, _crater, _belt, _valley, _canyon], _ab_dir, _ab_cos, _ab_r, _ab_floor])
	_nat = n
	n.set_bluff(bluff)
	if water != null:
		_native_water()
	if not _fgrid.is_empty():
		_native_flats()
	if has_meta(&"crag_off"):
		var slots: Array = get_meta(&"crag_off")
		n.set_crags_off(slots[int(slots[0])])


func _native_water() -> void:
	var w: RefCounted = water.native() if water != null else null
	if water != null and w == null:
		_nat = null   # (a water it can't be given: the scripts' ground)
		return
	_nat.set_water(w.handle() if w != null else 0)


func _native_flats() -> void:
	var from := PackedInt32Array()   # (per cell where its flats begin in the list; one more: its end)
	var list := PackedInt32Array()
	from.resize(_fgrid.size() + 1 if not _fgrid.is_empty() else 0)
	for k in _fgrid.size():
		from[k] = list.size()
		if _fgrid[k] != null:
			list.append_array(_fgrid[k])
	if not _fgrid.is_empty():
		from[_fgrid.size()] = list.size()
	var dug := PackedFloat64Array()
	var part := PackedInt32Array()
	var rects := PackedFloat32Array()
	for g in _fdug:
		if g == null:
			dug.append_array([0, 0, 0, 0, 0, 0, 0, 0])
			part.append_array([0, 0, 0, 0, 0, 0])
			continue
		var x: Vector3 = g[0]
		var z: Vector3 = g[1]
		dug.append_array([1.0, x.x, x.y, x.z, z.x, z.y, z.z, float(g[3])])
		for q: int in [2, 4, 5]:
			part.append(rects.size())
			part.append((g[q] as PackedFloat32Array).size())
			rects.append_array(g[q])
	_nat.set_flats([_fdir, _fin, _fout, _fh, _fround, from, list, dug, part, rects, _fclear])


## The ground's height at `d`, or the sea's (0) if that's above it.
func surface(d: Vector3) -> float:
	var h := height(d)
	return maxf(h, 0.0) if sea > 0 else h


## The highest the ground gets (m above the radius) - bounds, horizons.
func top() -> float:
	return amp * (1.0 + ridges * 1.7 + mountains * 3.1 + 0.4) + 36.0


## Unit cube face `f`'s axes: normal n, and u, v across it (u x v = n).
static func face_axes(f: int) -> Array:
	var n: Vector3 = [Vector3.RIGHT, Vector3.LEFT, Vector3.UP, Vector3.DOWN, Vector3.BACK, Vector3.FORWARD][f]
	var u := Vector3(n.y, n.z, n.x)
	return [n, u, n.cross(u)]


## The direction of cube face point (a, b) in [-1, 1]^2 (the tangent warp
## evens the patches' sizes over the face).
static func face_dir(n: Vector3, u: Vector3, v: Vector3, a: float, b: float) -> Vector3:
	return (n + u * tan(a * PI * 0.25) + v * tan(b * PI * 0.25)).normalized()
