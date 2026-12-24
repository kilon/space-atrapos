class_name TraderInteriorLook
extends RefCounted
## A ship's insides' look (CosmosNpcInterior lays them in, lights them, walks them):
## fitted to its hull - its fuselage sliced across every SLICE m, each slice's room as
## wide and as high as the hull leaves there (a little in from its skin), from the door
## at the top of its stern ramp forward. Two decks where the hull's tall enough for a
## storey over the door's: the lower one the ship's works - the boarding bay at the door
## (an airlock: suit lockers, a bench, its controls, hazard lines at both thresholds, a
## warning light, an inner door that slides open before you), the engine room (its reactor,
## pipes, a console) and the cargo hold forward (most of it the containers' places by the cargo hatch - stacked where
## it's high enough: a big freighter's rises through the decks between to the bridge's floor, _tall_hold - the rest
## boxes on racks by its way aft - _cargo_hold, _slots); a stair up its
## port side and a lift beside it to the upper deck - the crew's quarters (cabins either
## side of a corridor, the captain's the largest; the lounge aft of them: its windows, its
## bar and its tables) and the bridge at the front (consoles, the pilot's seat). One deck (a hull too low for two):
## the bay, the hold, the quarters and the bridge in a row - a small ship: its cockpit and
## its boarding bay. One mesh in the empire's "inside" material, and its layout (the
## walker's decks).
## Edited live in Morpheas (Talos): this file is the "Traders' insides" entry's source.

## Its properties are the ship's (EmpireHulls: its hull, its parts, what the rooms need of it - one set for the
## two: what's changed on the ship is changed in here, and back) and its own below (PROPS).
## As ECurve quad cages (station_ec.gd - track S2, always): the shell "body", each room's furniture a layer of its
## own ("part:rooms#<room><deck>_<n>"; the mesh's meta "ec_model"); the layout - rooms, walls, blocks, doors - the same data.
const SEC := preload("res://scripts/world/models/station_ec.gd")
const PROPS_FROM := "res://scripts/world/models/empire_hulls.gd"

const SLICE := 1.0
const DOOR_HW := 0.8          # the doorways between rooms (half width)
const DOOR_H := 2.3
const MAX_HW := 5.5
const HEAD := 3.0             # its rooms' height at most
const DECK := 2.6                       # two decks: the upper's floor this high over the lower's (2.4 m under its slab)
const SLAB := ShipInteriorLook.SLAB     # the floor between them (the lower's ceiling its underside)
const STAIR_RUN := 4.4        # the stair's length along the ship (its foot aft, its top forward)
const STAIR_W := 1.1          # its width
const LIFT_W := 1.4           # the lift's shaft across the ship
const LIFT_D := 1.5           # and along it
const PLAN := "tall holds, container slots 2, wide halls, one bridge, shaped hulls, stair landings"   # (what its insides are made by: changed, the ships' insides made already are made again - CosmosNpcInterior)
const HALL := 1.05            # the corridor between the cabins (its half width: two abreast - 2 m clear past the doorways' frames)
const CABIN_DOOR := 0.45      # their doorways (half width) - near their aft ends
const CABIN_DOOR_H := 2.1
const CAP_MIN := 3.0          # the captain's cabin at the least (m along the ship)
const LOUNGE_MIN := 3.6       # the lounge at the least
const CREW := [0, 2, 3, 4, 6]   # its crew by its decks (ShipCrew.COUNT: a bunk each - the barman's besides)
const UPPER_MIN := 9.0        # the upper deck's length at the least (m) - else one deck
const QUARTERS_MIN := 12.0    # m: the crew's quarters' deck forward of the lift at the least (over a tall hold: else up with the bridge)
const TALL_MIN := 8.0         # a hold rising through the decks between (three decks or more): this long at the least (m)
const SLOT_GAP := 0.05        # m between a container's place and anything else (another's, a wall's bay margin, the aisle)
const LEVEL := 1.95           # m: a stack's levels apart (a container 1.9 high and the gap)
const RIG := 0.4              # m: the cargo arm's spreader and trolley over a container it carries (cargo_arm.gd)
const CARRY := 0.08           # m: a container carried this high over the place it's set down in
const HATCH_PASS := 2.30      # m: the hatch's height a container passes through, over its bottom (1.9, CARRY, the arm's spreader under its trolleys)
const AISLE := 3.6            # m: the arm's way along the hold at the least (a container's length across the ship, 0.3 either side)
const SEATED_EYE := 1.25      # m: a seated pilot's eyes over his seat's foot (the top of the dais it stands on)
const LIFT_MAX := 1.1         # m: the cockpit's dais at the highest (more: the cockpit's floor raised, a stair up to it from the bridge)
const PASS_CLEAR := 0.5        # m: the way down the bridge's middle into the cockpit kept clear of the passenger's seat (either side)
const NOSE_HEAD := 2.05       # m: standing room in the cockpit behind the seats and along the way in
const BRIDGE_MAX := 9.0       # m: a bridge with its deck to itself this long at the most - a hall aft of it, the bridge's door between

## The insides' own properties (AssetProps; the ship's come first - PROPS_FROM): how the rooms are laid out in the
## hull, the shell, the furnishing room by room. Each default is the insides as the game makes them.
const PROPS := [
	["Layout", [
		["airlock_length", 1.0, 0.5, 2.0, "The boarding bay at the door longer or shorter (x its own)."],
		["bridge_share", 0.28, 0.15, 0.45, "How much of the length before the boarding bay the bridge takes."],
		["quarters_share", 0.32, 0.1, 0.5, "How much of the length before the boarding bay the crew's quarters take."],
		["wall_inset", 0.4, 0.15, 1.0, "How far in from the hull's skin the rooms' walls stand (m)."],
		["room_width_max", 5.5, 2.5, 8.0, "The widest the rooms get (their half width at most, m)."],
		["room_height_max", 3.0, 2.3, 4.5, "The tallest the rooms get (m over the deck at most)."],
		["decks", 0, ["as many as its size calls for", "one", "two", "three", "four"], "Decks over the engine room and the hold (the quarters, a workshop, the bridge on top), a stair up to each and a lift through them all - as many as its length calls for (up to 2 under 50 m, 3 under 75 m, else 4) where the hull's tall enough, or at most these."],
	]],
	["Doors and shell", [
		["inner_door_width", 0.8, 0.5, 1.4, "The doorways between the rooms (their half width, m) - the boarding bay's inner door too."],
		["inner_door_height", 2.3, 1.9, 3.0, "The doorways between the rooms (their height, m)."],
		["door_frame_size", 1.0, 0.3, 3.0, "How heavy the doorways' frames are (x their own)."],
		["wall_thickness", 0.12, 0.05, 0.4, "How thick the walls are (m)."],
		["deck_thickness", 0.12, 0.04, 0.4, "How thick the deck and the ceilings are (m)."],
		["wall_rail_height", 0.9, 0.4, 1.6, "How high the rail along the walls runs (m over the deck)."],
		["wall_rail_size", 1.0, 0.0, 3.0, "The rail along the walls (x its own; 0 none)."],
		["lamp_every", 2, 1, 6, "A lamp in the ceiling every so many metres."],
		["ceiling_lamp_width", 0.24, 0.05, 1.0, "How wide the ceiling's lamps are (m)."],
		["ceiling_lamp_length", 0.8, 0.2, 1.0, "How much of each metre of ceiling its lamp runs."],
		["wall_paint", 0, ["the empire's own", "steel", "accent", "iron"], "The walls' paint."],
	]],
	["Bridge", [
		["bridge_console_width", 1.0, 0.4, 1.4, "A hull without glass: the console across the bridge's front (x its width). Under a canopy the cockpit's console is the ship's (Console)."],
		["bridge_console_height", 1.0, 0.6, 1.4, "A hull without glass: the console's height (x its own)."],
		["bridge_screen", 1.0, 0.3, 2.0, "A hull without glass: the screen over the console (x its own)."],
		["side_consoles", 0, ["the design's own", "none"], "The consoles along the bridge's walls, where there's room for them."],
	]],
	["Crew quarters", [
		["bunk_tiers", 2, 1, 2, "The bunks stacked one over another at most, where the crew outnumber the cabins."],
		["bunk_length", 2.0, 1.6, 2.2, "How long the bunks are (m)."],
		["bunk_width", 0.9, 0.6, 1.4, "How wide the bunks are (m)."],
		["bunk_pitch", 2.5, 2.4, 4.0, "How long each crewman's cabin is along the ship (m)."],
		["bunk_pillows", 0, ["the design's own", "none"], "The pillows on the bunks."],
		["captain_cabin", 4.6, 3.0, 6.0, "How long the captain's cabin is along the ship at most (m)."],
		["lounge_length", 4.8, 3.6, 8.0, "How long the lounge aft of the cabins is at the least (m) - longer to take in the windows."],
	]],
	["Cargo hold", [
		["container_share", 0.62, 0.3, 0.8, "How much of the hold's length, from its fore end, is the container area by the cargo hatch (the rest, aft by its way in, the boxes')."],
		["container_rows", 0, 0, 12, "The container bays' rows along the ship (0: as many as the area holds)."],
		["containers_filled", 0.7, 0.0, 1.0, "How many of the bays have a container standing in them."],
		["crate_pitch", 1.5, 1.0, 3.0, "How far apart the crates along the quarters' stores are (m)."],
		["crate_size", 1.0, 0.5, 1.6, "The crates' size (x their own)."],
		["crate_height", 1.0, 0.5, 2.0, "How tall the crates are (x their own)."],
		["crate_inset", 0.65, 0.4, 1.5, "How far from the walls the crates stand (m to their middles)."],
		["red_crates", 4, 0, 8, "Every so many crates is red (0: none)."],
	]],
	["Boarding bay", [
		["locker_pitch", 0.62, 0.45, 1.0, "How wide each suit locker is (m)."],
		["locker_height", 1.9, 1.4, 2.3, "How tall the suit lockers are (m)."],
		["helmets", 0, ["on the shelf", "none"], "The helmets on the shelf over the suit lockers."],
		["bench_length", 2.6, 1.0, 4.0, "How long the bench along the wall is at most (m)."],
		["handrail_height", 1.05, 0.7, 1.5, "How high the handrails along the walls are (m)."],
		["hazard_width", 0.36, 0.1, 0.8, "How wide the hazard stripes at the thresholds are (m)."],
		["warning_lights", 1.0, 0.0, 3.0, "The red warning lights over the doors (x their own; 0 none)."],
	]],
]


## The insides of a hull: params {args - CosmosNpcInterior.args_of(ship, hull), props - the values (AssetProps; none:
## the game's)} (any thread).
static func build(_seed: int, params: Dictionary) -> Dictionary:
	return make(params["args"], params.get("props", {}), true)


## Its own properties' values: the defaults, `props` over them.
static func values(props := {}) -> Dictionary:
	var out := {}
	for c: Array in PROPS:
		for r: Array in c[1]:
			out[r[0]] = r[1]
	out.merge(props, true)
	return out


## (Worker) The layout and the mesh: {mesh, z_fore, z0, hws, ceils, walls, rooms, blocks, seat, pilot, tunnel,
## lock (the inner door's z), leaf (its leaves' mesh)} ({} no room). `args`: [the fuselage's triangles, their
## frame in the ship's, the hull's box, the sill, the door's z, its half width, its height]; `props`: its own
## properties' values (PROPS - none: the game's); `preview`: its holds' containers drawn in the mesh (Morpheas's - the
## game's drawn by CosmosNpcInterior, as many as the ship holds). A hold's containers' places: lay["holds"] (_slots).
## args[9]: its canopy (EmpireHulls' lay "canopy" - none: a hull without glass) - the bridge's cockpit under it
## (lay "nose": _nose), the pilot's eyes ("eye"). `plan_only`: the layout without its mesh (EmpireHulls._bridge).
static func make(args: Array, props := {}, preview := false, plan_only := false) -> Dictionary:
	var v := values(props)
	if args.size() > 9 and args[9] is Dictionary and not (args[9] as Dictionary).is_empty():
		v["_seats"] = args[9]   # (the ship's own "Seats" and "Console": the cockpit's - one set)
	var src: PackedVector3Array = args[0]
	var xf: Transform3D = args[1]
	var hb: AABB = args[2]
	var sill: float = args[3]
	var z_aft: float = args[4]
	var rhw: float = args[5]
	var door_h: float = args[6] if args.size() > 6 else DOOR_H
	var hatch: Dictionary = args[7] if args.size() > 7 else {}   # (its cargo hatch in the starboard flank: ShipKit's lay "hatch")
	var ports: Array = args[8] if args.size() > 8 else []   # (its windows in both flanks: ShipKit's lay "ports" - the lounge's)
	var zs := hb.position.z
	var n := int(ceil((z_aft - zs) / SLICE))
	if n < 4:
		return {}
	# Each slice's cross-section through its middle: the hull's triangles cut by
	# that plane, the cut lines sampled every 0.4 m - as (|x|, y) points.
	var sec: Array = []
	for i in n:
		sec.append(PackedVector2Array())
	var k := 0
	while k + 2 < src.size():
		var a: Vector3 = xf * src[k]
		var b: Vector3 = xf * src[k + 1]
		var c: Vector3 = xf * src[k + 2]
		k += 3
		var lo := minf(a.z, minf(b.z, c.z))
		var hi := maxf(a.z, maxf(b.z, c.z))
		var i0 := maxi(int(ceil((lo - zs) / SLICE - 0.5)), 0)
		var i1 := mini(int(floor((hi - zs) / SLICE - 0.5)), n - 1)
		for i in range(i0, i1 + 1):
			var zm := zs + (i + 0.5) * SLICE
			var cut: Array = []
			for e in [[a, b], [b, c], [c, a]]:
				var p: Vector3 = e[0]
				var q: Vector3 = e[1]
				if (p.z - zm) * (q.z - zm) <= 0.0 and absf(q.z - p.z) > 1e-6:
					cut.append(p.lerp(q, (zm - p.z) / (q.z - p.z)))
			if cut.size() >= 2:
				var p0: Vector3 = cut[0]
				var p1: Vector3 = cut[1]
				var steps := maxi(1, int(p0.distance_to(p1) / 0.4))
				for st in steps + 1:
					var p := p0.lerp(p1, float(st) / steps)
					sec[i].append(Vector2(absf(p.x), p.y))
	# The rooms' width (to the nearest skin at standing height, a little in from it) and
	# height (to the lowest skin over them) per slice - standing room where there's enough,
	# and the hull closed under its floor.
	var hw: Array = []
	var ce: Array = []
	var good: Array = []
	for i in n:
		var pts: PackedVector2Array = sec[i]
		var near := INF
		for p in pts:
			if p.y > sill + 0.1 and p.y < sill + 2.2:
				near = minf(near, p.x)
		var w := snappedf(minf(near - float(v["wall_inset"]), float(v["room_width_max"])), 0.1) if near < INF else 0.0
		var over := INF
		var belly := false
		for p in pts:
			if p.x <= w + 0.2:
				if p.y > sill + 0.5:
					over = minf(over, p.y)
				elif p.y < sill - 0.05:
					belly = true
		var c := minf(sill + float(v["room_height_max"]), over - 0.3)
		hw.append(w)
		ce.append(c)
		good.append(w >= 0.85 and c - sill >= 2.15 and belly)
	# The rooms: the longest stretch with standing room that reaches near the stern;
	# from its aft end to the door a corridor (through whatever's there: the doorway
	# cut in the hull runs its length).
	var max_skip := maxi(7, int(n * 0.4))
	var best := [-1, -1]
	var j := 0
	while j < n:
		if not good[j]:
			j += 1
			continue
		var e := j
		while e + 1 < n and good[e + 1]:
			e += 1
		if e >= n - 1 - max_skip and e - j + 1 >= 4 and (best[0] < 0 or e - j > int(best[1]) - int(best[0])):
			best = [j, e]
		j = e + 1
	if best[0] < 0:
		return {}
	var i_fore: int = best[0]
	var i_aft: int = best[1]
	for i in range(i_aft + 1, n):   # (the passage: as wide as the ramp, door high)
		hw[i] = maxf(rhw + 0.15, 0.85)
		ce[i] = sill + door_h + 0.15
	var z_fore := zs + i_fore * SLICE
	var tunnel := minf(zs + (i_aft + 1) * SLICE, z_aft)
	var hws := hw.slice(i_fore)
	var ceils := ce.slice(i_fore)
	# The rooms: the boarding bay at the door, the hold, the quarters, the bridge at the front.
	var L := z_aft - z_fore
	var la := clampf(L * 0.2, 2.4, 4.2) * float(v["airlock_length"]) + (z_aft - tunnel)   # (the bay: with the passage through the tail, if there's one)
	var lock := z_aft - la
	var rest := lock - z_fore
	var rooms: Array = []
	if rest < 2.6:
		rooms = [["Cabin", z_fore, z_aft]]   # (too short for two: one cabin, the door at its end)
		lock = INF
	elif rest < 6.5:
		rooms = [["Cockpit", z_fore, lock]]
	elif rest < 13.0:
		rooms = [["Bridge", z_fore, z_fore + rest * 0.45], ["Cargo hold", z_fore + rest * 0.45, lock]]
	else:
		var bs := float(v["bridge_share"])
		var qe := 0.6 if bs == 0.28 and float(v["quarters_share"]) == 0.32 else bs + float(v["quarters_share"])
		rooms = [["Bridge", z_fore, z_fore + rest * bs], ["Crew quarters", z_fore + rest * bs, z_fore + rest * qe], ["Cargo hold", z_fore + rest * qe, lock]]
	# Decks over the lower one where there's room - as many as its size calls for: the quarters, the bridge on top
	# (two decks: both up there); the works under them.
	var want := 2 if hb.size.z < 50.0 else (3 if hb.size.z < 75.0 else 4)
	if int(v["decks"]) > 0:
		want = mini(want, int(v["decks"]))
	var decks: Array = []
	if lock < INF and rest >= UPPER_MIN and want > 1:
		decks = _decks(sec, hw, i_fore, zs, lock, sill, v, want)
	var up: Dictionary = decks[0] if not decks.is_empty() else {}
	if not up.is_empty():
		var lf: Array = up["lift"]
		var zp := float(lf[2]) - 0.7   # (the hold / engine room partition: forward of the lift)
		rooms = [["Engine room", z_fore, lock]] if zp - z_fore < 2.5 else [["Cargo hold", z_fore, zp], ["Engine room", zp, lock]]
		var tall := float(up.get("tall_to", -INF))   # (a tall hold forward of there: up to the top deck's floor - _tall_hold)
		var top_c := float((decks.back() as Dictionary)["y"]) - SLAB
		for i in ceils.size():
			if z_fore + (i + 0.5) * SLICE < tall:
				ceils[i] = _under_skin(sec[i_fore + i], float(hws[i]), sill, top_c)
			else:
				ceils[i] = minf(float(ceils[i]), float(up["y"]) - SLAB)
		for dk in decks.size() - 1:   # (each deck's ceiling under the floor of the one over it)
			var d: Dictionary = decks[dk]
			var o: Dictionary = decks[dk + 1]
			for i in (d["ceils"] as Array).size():
				var zm := float(d["z0"]) + (i + 0.5) * SLICE
				if zm > float(o["z0"]) and zm < float(o["z1"]):
					d["ceils"][i] = minf(float(d["ceils"][i]), float(o["y"]) - SLAB)
	if lock < INF:
		rooms.append(["Boarding bay", lock, z_aft])
	var walls: Array = []
	for r in rooms.slice(1):
		walls.append(snappedf(float(r[1]), 0.01))
	var lay := {"z_fore": z_fore, "z0": z_fore, "hws": hws, "ceils": ceils, "walls": walls, "rooms": rooms, "blocks": [], "tunnel": tunnel,
		"lock": snappedf(lock, 0.01) if lock < INF else INF, "up": up, "decks": decks, "hatch": [], "posts": [], "ports": ports, "cabins": []}
	if not hatch.is_empty() and lock < INF:   # (the cargo hatch's doorway through the starboard wall of whatever room's there - the hold's, mostly)
		var hz := (float(hatch["z0"]) + float(hatch["z1"])) * 0.5
		if hz > z_fore + 1.6 and hz < lock - 1.6:
			var hw0: float = hws[clampi(int((hz - z_fore) / SLICE), 0, hws.size() - 1)]
			var y0 := float(hatch["y0"])   # (its opening: as tall as ShipKit makes it - the hull's hole - under the ceiling there)
			var hh := minf(minf(ShipKit.HATCH_H, float(hatch["y1"]) - y0), _c_min(ceils, z_fore, float(hatch["z0"]), float(hatch["z1"])) - y0 - 0.1)
			lay["hatch"] = [float(hatch["z0"]), float(hatch["z1"]), y0, y0 + hh, hw0 + 0.2, float(hatch.get("xs", float(hatch["x"]) + 0.05)) - 0.05]   # (its passage out to the skin's innermost round the hole: the hull's frame lines it from there - ShipKit._hatch_frame)
			lay["hatch_hull"] = float(hatch["y1"])   # (the hull's hole's top: over the opening, a lintel up to it - _mesh)
	if v.has("_seats"):
		_nose(lay, sec, zs, sill, v["_seats"])
	if plan_only:
		return lay
	lay["preview"] = preview
	lay["_sec"] = sec   # (the cockpit's shell: the hull's sections round it - _nose_shell)
	lay["_zs"] = zs
	lay["mesh"] = _mesh(lay, sill, z_aft, rhw, door_h, v)
	lay.erase("preview")
	lay.erase("_sec")
	lay.erase("_zs")
	lay["leaf"] = _leaf_mesh(minf(sill + float(v["inner_door_height"]), float(ceils[clampi(int((lock - z_fore) / SLICE), 0, ceils.size() - 1)])) - sill, float(v["inner_door_width"])) if lock < INF else null
	return lay


## The ceiling of a tall hold's slice (its cross-section's points `pts`, |x| and y): `cap` (under the top deck's floor),
## or lower - 0.3 m under the hull's skin over its width `w` (with its walls a little in from it).
static func _under_skin(pts: PackedVector2Array, w: float, sill: float, cap: float) -> float:
	var over := INF
	for p in pts:
		if p.x <= w + 0.2 and p.y > sill + 0.5:
			over = minf(over, p.y)
	return minf(cap, over - 0.3)


## (Worker) The decks over the lower one (its slices `sec`, the lower's widths `lo_hw`; its rooms from slice `i_fore`,
## the boarding bay's inner door at `lock`): up to `want` of them, each a storey over the one under it - each slice's
## room as wide and as high as the hull leaves there. The first: the longest stretch with standing room forward of the
## bay; its stair up from the lower deck at its aft end (port), the lift's shaft forward of that (starboard) - through
## every deck. Each deck over it: its stair a little forward of the last one's top, its stretch where the hull still
## stands it (the stair's well, its landing, the lift in it) - none past the first that doesn't fit. [] none; else
## [{y (its floor), z0, z1, hws, ceils (each slice's from z0), walls, rooms, blocks, stair (to it from the deck under:
## the walker's form - [x from, x to, z top, z foot, y foot, y top]), lift ([x from, x to, z from, z to, y lowest, y
## highest, its open side, every deck's y])}...] - its rooms: the top deck's the bridge; under it the crew's quarters
## (cabins, the lounge - _quarters), a fourth's workshop (benches, panels to mend).
static func _decks(sec: Array, lo_hw: Array, i_fore: int, zs: float, lock: float, sill: float, v: Dictionary, want: int) -> Array:
	var i_end := mini(int(floor((lock - 1.2 - zs) / SLICE)), sec.size())
	if i_end - i_fore < int(UPPER_MIN):
		return []
	var levels: Array = []   # (each deck's slices: [hws, ceils, good] from i_fore)
	for k in range(1, want):
		var y := sill + DECK * k
		var wu: Array = []
		var cu: Array = []
		var gu: Array = []
		for i in range(i_fore, i_end):
			var pts: PackedVector2Array = sec[i]
			var near := INF
			for p in pts:
				if p.y > y + 0.1 and p.y < y + 2.2:
					near = minf(near, p.x)
			var w := snappedf(minf(near - float(v["wall_inset"]), float(v["room_width_max"])), 0.1) if near < INF else 0.0
			var c := y
			while w >= 1.6:   # (as wide as leaves standing room under the hull's curve over it - narrower where it doesn't)
				var over := INF
				for p in pts:
					if p.x <= w + 0.2 and p.y > y + 0.5:
						over = minf(over, p.y)
				c = minf(y + float(v["room_height_max"]), over - 0.3)
				if c - y >= 2.3:
					break
				w -= 0.3
			wu.append(w)
			cu.append(c)
			gu.append(w >= 1.6 and c - y >= 2.15 and float(lo_hw[i]) >= 1.6)
		levels.append([wu, cu, gu])
	if levels.is_empty():
		return []
	var run_at := func(g: Array, za: float, zb: float) -> Array:   # (the stretch of good slices holding za .. zb: [first, last] - [] none)
		var a := int(floor((za - zs) / SLICE)) - i_fore
		var b := int(floor((zb - zs) / SLICE)) - i_fore
		if a < 0 or b >= g.size() or a > b:
			return []
		for i in range(a, b + 1):
			if not g[i]:
				return []
		while a > 0 and g[a - 1]:
			a -= 1
		while b + 1 < g.size() and g[b + 1]:
			b += 1
		return [a, b]
	# The first deck: the longest stretch; its stair at its aft end, the lift forward of it.
	var g0: Array = levels[0][2]
	var best := [-1, -1]
	var j := 0
	while j < g0.size():
		if not g0[j]:
			j += 1
			continue
		var e := j
		while e + 1 < g0.size() and g0[e + 1]:
			e += 1
		if best[0] < 0 or e - j > int(best[1]) - int(best[0]):
			best = [j, e]
		j = e + 1
	if best[0] < 0 or (int(best[1]) - int(best[0]) + 1) * SLICE < UPPER_MIN:
		return []
	var zf1 := zs + (i_fore + int(best[1]) + 1) * SLICE - 0.15
	var lz1 := zf1 - STAIR_RUN - 0.4
	var lz0 := lz1 - LIFT_D
	var narrow := func(k: int, za: float, zb: float) -> float:   # (the narrower of deck k's and the one under it from za to zb)
		var w := INF
		for i in range(int(floor((za - zs) / SLICE)), int(ceil((zb - zs) / SLICE))):
			var r := clampi(i - i_fore, 0, (levels[0][0] as Array).size() - 1)
			w = minf(w, float(lo_hw[clampi(i, 0, lo_hw.size() - 1)]) if k == 0 else float(levels[k - 1][0][r]))
			w = minf(w, float(levels[k][0][r]))
		return w
	var out: Array = []
	var lx1 := INF
	for k in levels.size():
		var y := sill + DECK * (k + 1)
		var zf := zf1 - k * (STAIR_RUN + 2.6)
		var zt := zf - STAIR_RUN
		# (it holds its stair's well and its landing, the lift's shaft - and the next stair's foot, if there's a deck over it)
		var need0 := minf(zt - 1.2, lz0 - 0.6)
		var need1 := maxf(zf, lz1 + 0.6)
		var run: Array = [best[0], best[1]] if k == 0 else run_at.call(levels[k][2], need0, need1)
		if run.is_empty() or zs + (i_fore + int(run[0])) * SLICE > need0 or zs + (i_fore + int(run[1]) + 1) * SLICE < need1:
			break
		if k > 0:   # (the deck under it holds this stair's foot and its footprint)
			var under: Dictionary = out[k - 1]
			if float(under["z0"]) > zt - 0.6 or float(under["z1"]) < zf + 1.2:
				break
		lx1 = minf(lx1, float(narrow.call(k, lz0, lz1)) - 0.03)
		if lx1 - LIFT_W < 0.15:
			break
		# (its landings - its foot's aft of it on the deck under, its top's forward of it on its own deck: each walked onto
		# down its middle - a hull narrowing there, the stair in from the wall as far as those decks' widths at its landings
		# leave its middle a body's breadth in)
		var land := INF
		var nr := (levels[0][0] as Array).size()
		for i in range(int(floor((zf - zs) / SLICE)), int(ceil((zf + 1.2 - zs) / SLICE))):
			land = minf(land, float(lo_hw[clampi(i, 0, lo_hw.size() - 1)]) if k == 0 else float(levels[k - 1][0][clampi(i - i_fore, 0, nr - 1)]))
		for i in range(int(floor((zt - 1.2 - zs) / SLICE)), int(ceil((zt - zs) / SLICE))):
			land = minf(land, float(levels[k][0][clampi(i - i_fore, 0, nr - 1)]))
		var sx0: float = -minf(float(narrow.call(k, zt, zf)), land + 0.05) + 0.03
		var a: int = run[0]
		var b: int = run[1]
		out.append({"y": y, "z0": zs + (i_fore + a) * SLICE, "z1": zs + (i_fore + b + 1) * SLICE, "hws": (levels[k][0] as Array).slice(a, b + 1),
			"ceils": (levels[k][1] as Array).slice(a, b + 1), "walls": [], "rooms": [], "blocks": [], "stair": [sx0, sx0 + STAIR_W, zt, zf, y - DECK, y]})
	if out.is_empty():
		return []
	var ys: Array = [sill]
	for d: Dictionary in out:
		ys.append(d["y"])
	for d: Dictionary in out:   # (the lift: through them all, as narrow as the narrowest)
		d["lift"] = [lx1 - LIFT_W, lx1, lz0, lz1, sill, ys.back(), -1.0, ys]
	_tall_hold(out, zs, zs + i_fore * SLICE)
	# Their rooms: the top deck's the bridge; under it the quarters; a fourth's workshop. Two decks: the bridge and
	# the quarters both up there.
	var top: Dictionary = out.back()
	if out.size() == 1:
		var z0: float = top["z0"]
		var zb := snappedf(z0 + clampf((lz0 - z0) * 0.4, 3.8, 9.0), 0.01)
		top["rooms"] = [["Bridge", z0, top["z1"]]]
		if zb <= lz0 - 2.4:
			top["rooms"] = [["Bridge", z0, zb], ["Crew quarters", zb, top["z1"]]]
			top["walls"] = [zb]
	else:
		top["rooms"] = [["Bridge", top["z0"], top["z1"]]]
		out[0]["rooms"] = [["Crew quarters", out[0]["z0"], out[0]["z1"]]]
		if out.size() >= 3:
			out[1]["rooms"] = [["Workshop", out[1]["z0"], out[1]["z1"]]]
		if out[0].has("tall_to") and lz0 - float(out[0]["z0"]) < QUARTERS_MIN:   # (cut back over a tall hold too short for the
			out[0]["rooms"] = [["Lounge", out[0]["z0"], out[0]["z1"]]]             # quarters: the lounge - its windows - the cabins up with the bridge)
			var z0: float = top["z0"]
			var zb := snappedf(z0 + clampf((lz0 - z0) * 0.4, 3.8, 9.0), 0.01)
			if zb <= lz0 - 2.4:
				top["rooms"] = [["Bridge", z0, zb], ["Crew quarters", zb, top["z1"]]]
				top["walls"] = [zb]
	return out


## (Three decks or more: `out` - _decks') The hold rises through the decks between the lower one and the top one, up
## to the top one's floor: those decks cut back aft of it (from a little aft of the foot of the stair up to the top
## deck - their stairs and the lift all aft of there), the top one (the bridge) over it whole. Its fore end noted in the
## first deck's "tall_to" (none: too short a stretch forward of them - the hold as it was, a deck high). `z_fore`: the
## lower deck's fore end; `zs` slice 0's.
static func _tall_hold(out: Array, zs: float, z_fore: float) -> void:
	if out.size() < 2:
		return
	var st: Array = (out.back() as Dictionary)["stair"]
	var zh := zs + floorf((float(st[2]) - 1.0 - zs) / SLICE) * SLICE
	if zh - z_fore < TALL_MIN:
		return
	for d: Dictionary in out.slice(0, out.size() - 1):
		var a := roundi((zh - float(d["z0"])) / SLICE)
		if a > 0:
			d["hws"] = (d["hws"] as Array).slice(a)
			d["ceils"] = (d["ceils"] as Array).slice(a)
			d["z0"] = float(d["z0"]) + a * SLICE
	out[0]["tall_to"] = zh


# --- The bridge's cockpit under the canopy -------------------------------------------------------------------------

## (Worker) The cockpit under the canopy's glass (`ck`: the hull's lay "canopy" - the glass's reach a..b, its lower edge
## along it, the "Seats" and "Console" values), the bridge's front: one bridge, walked into from the deck the bridge is
## on (the top one; one deck: the lower) and flown from. Its floor (`y`) where a seated pilot on a dais of no more than
## LIFT_MAX has his eyes up under the glass, over its lower edge, with standing room behind the seats - the bridge's own
## deck's floor if it can be (the room simply goes on forward under the glass), else as near it as it can be and a stair
## between (up or down, as steep as the decks' stairs: lay "nose" "stair", the walker's form). The rooms under it kept
## under its floor. Noted: lay["nose"] - {k (the deck it opens off), y, yb (that deck's floor), z0 .. z1 (its front ..
## the deck's front, where the bridge's room opens into it), hws / ceils / floors (its slices' widths, ceilings - open to
## the glass - and floor slabs' half widths, SLICE apart from z0), stair, glass [a, b], walls ([z, y top] its walls' tops
## - the glass's edge - per slice), seats (each seat's foot: the pilot's first), lift, eye, console [z, top, width, size,
## tilt], blocks, ss, recline, headrest, lamp}; lay["pilot"] (his seat's foot), lay["seat"] (the passenger's - beside
## the pilot's where it's wide enough, else in the bridge's room: _furnish), lay["eye"]. None fits: no "nose" (the
## bridge as a hull without glass has it).
static func _nose(lay: Dictionary, sec: Array, zs: float, sill: float, ck: Dictionary) -> void:
	var ds: Array = lay["decks"]
	var kb := ds.size()
	var dk: Dictionary = ds.back() if kb > 0 else {}
	var yb: float = sill if kb == 0 else float(dk["y"])
	var zb: float = float(lay["z_fore"]) if kb == 0 else float(dk["z0"])
	var a := float(ck["a"])
	var b := float(ck["b"])
	var ss := float(ck.get("seat_size", 1.0))
	var ib := roundi((zb - zs) / SLICE)
	if ib < 2:
		lay["nose_why"] = "no deck"
		return
	var at := func(z: float) -> PackedVector2Array: return sec[clampi(int(floor((z - zs) / SLICE)), 0, sec.size() - 1)]
	# The seat where it wants to be under the glass - no further aft than leaves standing room behind it (the bridge's
	# room itself, the floor level with it; else before the stair), nor so far forward there's no floor for the console.
	var fit := func(z: float, strict: bool) -> Array:   # ([its floor, the stair's run, the eyes' height, fits] for the seat at z)
		var ps: PackedVector2Array = at.call(z)
		var eye_hi := _crown(ps, 0.35) - 0.3 * ss
		if ck.has("top"):   # (the glass itself over his head - under the spine rib the crown's measured to)
			eye_hi = minf(eye_hi, _edge_at(ck, z, "top") - 0.3 * ss)
		var eye_lo := minf(eye_hi, _edge_at(ck, z) + 1.0)
		var stand := INF
		for dz: float in [0.6, 1.1, 1.6]:
			if z + dz < zb and strict:
				stand = minf(stand, _crown(at.call(z + dz), 0.5) - NOSE_HEAD)
		var lo := maxf(eye_lo - SEATED_EYE - LIFT_MAX, _keel(ps, 0.6) + 0.3)
		var hi := minf(eye_hi - SEATED_EYE, stand)
		if z > zb - 0.3:   # (in the bridge's room itself, under the glass: on its floor)
			return [yb, 0.0, minf(eye_hi, yb + SEATED_EYE + LIFT_MAX), yb >= lo - 0.01 and yb <= eye_hi - SEATED_EYE + 0.01]
		var y := clampf(yb, lo, maxf(hi, lo))
		if absf(y - yb) < 0.1:
			y = yb
		var r := 0.0 if y == yb else maxf(absf(y - yb) * STAIR_RUN / DECK, 0.8)
		return [y, r, minf(eye_hi, y + SEATED_EYE + LIFT_MAX), eye_hi - y >= SEATED_EYE - 0.01]   # (seated, his head under the glass)
	var front := func(y: float) -> float:   # (its front: as far forward as there's a floor's width under the glass)
		var i := int(floor((a - zs) / SLICE))
		while i < ib:
			var ps: PackedVector2Array = sec[clampi(i, 0, sec.size() - 1)]
			if _skin_x(ps, y + 0.1, y + 0.9) >= 0.5 and _crown(ps, 0.4) - y >= 1.0:
				break
			i += 1
		return zs + i * SLICE
	var room0: Array = (lay["rooms"] if kb == 0 else dk["rooms"])[0]
	var zmax := maxf(minf(b - 0.5, float(room0[2]) - 1.6), zb - 0.3)
	var want := minf(lerpf(a, b, float(ck.get("seat_position", 0.52))), zmax)
	var sz := INF
	var f: Array = []
	var walk := true   # (standing room in it: walked into - else too low, a seat reached from the bridge's room)
	for strict: bool in [true, false]:
		var zc := snappedf(zmax, 0.25)
		while zc > a + 0.4:   # (of the places that fit, the nearest the one it wants)
			var g: Array = fit.call(zc, strict)
			var room: float = zmax if float(g[1]) == 0.0 else zb - float(g[1]) - (1.2 if strict else 0.6)
			if bool(g[3]) and zc <= room + 0.01 and zc >= minf(float(front.call(float(g[0]))), zb) + 0.7 and absf(zc - want) < absf(sz - want) \
					and (strict or _ok_low(sec, zs, zc, zb, g)):
				sz = zc
				f = g
			zc -= 0.25
		if not f.is_empty():
			walk = strict
			break
	if f.is_empty():
		lay["nose_why"] = "no room for the seat (zb %.1f yb %.2f)" % [zb, yb]
		return
	var yc: float = f[0]
	var run: float = f[1]
	var eye_y: float = f[2]
	var z0: float = minf(front.call(yc), zb)
	var i0 := roundi((z0 - zs) / SLICE)
	var lift := maxf(eye_y - SEATED_EYE - yc + float(ck.get("seat_height", 0.0)), 0.0)
	var st: Array = []
	var zt := zb - run   # (the stair's forward end - its top going up, its foot going down)
	var floor_at := func(z: float) -> float:
		return yc if z <= zt else lerpf(yc, yb, clampf((z - zt) / maxf(run, 0.01), 0.0, 1.0))
	var hws: Array = []
	var ceils: Array = []
	var heads: Array = []   # (the walker's: CosmosNpcInterior.ceiling_y)
	var floors: Array = []
	var walls: Array = []
	for i in range(i0, ib):
		var za := zs + i * SLICE
		var zm := za + SLICE * 0.5
		var pts: PackedVector2Array = sec[clampi(i, 0, sec.size() - 1)]
		var fl := minf(floor_at.call(za), floor_at.call(za + SLICE))
		var fh := maxf(floor_at.call(za), floor_at.call(za + SLICE))
		var near := _skin_x(pts, fl + 0.1, fh + 1.5)
		var w := clampf(near - 0.12, 0.0, MAX_HW) if near < INF else 0.3
		var c := _crown(pts, maxf(w, 0.3)) - 0.05
		var hd := _crown(pts, clampf(w, 0.3, 0.75)) - 0.05   # (the headroom along its middle - under the glass, the glass's)
		if zm >= a and zm <= b and ck.has("top"):
			hd = maxf(hd, _edge_at(ck, zm, "top") - 0.05)
		for d: Dictionary in ds:   # (a deck over it: its floor's underside the ceiling)
			if zm > float(d["z0"]) and zm < float(d["z1"]) and float(d["y"]) > fh + 0.5:
				c = minf(c, float(d["y"]) - SLAB)
				hd = minf(hd, float(d["y"]) - SLAB)
		var fx := _skin_x(pts, fl - 0.15, fl + 0.15)
		floors.append(minf(fx if fx < INF else w + 0.12, MAX_HW + 0.4))
		hws.append(w)
		ceils.append(c)
		heads.append(maxf(hd, c))
		# (its walls up to the glass's lower edge - glass over them; aft of the glass up to its ceiling, closed)
		walls.append(_edge_at(ck, zm) - 0.03 if zm >= a and zm <= b else c)
		if walk and zm > sz + 0.4 and (_crown(pts, 0.6) - fh < NOSE_HEAD - 0.2 or w < 0.5):
			walk = false   # (no standing room along the way in: a seat reached from the bridge's room)
	if hws.is_empty():
		lay["nose_why"] = "no cockpit forward of the bridge's room (its glass over the room itself)"
		return
	if run > 0.0:
		var wst := INF
		for i in range(maxi(int(floor((zt - z0) / SLICE)), 0), hws.size()):
			wst = minf(wst, float(hws[i]))
		st = [-wst, wst, zt, zb, yb, yc]
	# The rooms under it kept under its floor (a hold's ceiling lowered there), standing room left in them.
	# (the lower deck's front cut back from under it where there's no standing room left there)
	var lows: Array = [[lay, sill]]
	for d: Dictionary in ds:
		lows.append([d, float(d["y"])])
	var caps: Array = []
	var cut := 0
	for li in lows.size():
		var e: Array = lows[li]
		var d: Dictionary = e[0]
		var dy: float = e[1]
		if dy >= minf(yc, yb) - 0.3:
			continue
		var dz0: float = d["z0"]
		var dc: Array = d["ceils"]
		for i in dc.size():
			var za := dz0 + i * SLICE
			if za + SLICE <= z0 or za >= zb:
				continue
			var cap := minf(floor_at.call(za), floor_at.call(minf(za + SLICE, zb))) - SLAB
			if float(dc[i]) > cap:
				if cap - dy < 2.15:
					if li > 0:
						lay["nose_why"] = "no room under it at z %.1f (deck %.2f, cap %.2f)" % [za, dy, cap]
						return   # (no room for both)
					cut = maxi(cut, i + 1)
				else:
					caps.append([li, i, cap])
	if cut > 0:
		var nz := float(lay["z0"]) + cut * SLICE
		var r0: Array = lay["rooms"][0]
		var hc: Array = lay["hatch"]
		if float(r0[2]) - nz < 3.0 or (not hc.is_empty() and float(hc[0]) < nz + 0.5) or kb == 0:
			lay["nose_why"] = "no room under it (the lower deck cut back to %.1f)" % nz
			return
		lay["z0"] = nz
		lay["z_fore"] = nz
		lay["hws"] = (lay["hws"] as Array).slice(cut)
		lay["ceils"] = (lay["ceils"] as Array).slice(cut)
		r0[1] = nz
	for c: Array in caps:
		var li: int = c[0]
		var i: int = int(c[1]) - (cut if li == 0 else 0)
		if i >= 0:
			((lay if li == 0 else lows[li][0])["ceils"] as Array)[i] = c[2]
	# The seats: the pilot's (port) and a passenger's beside it where it's wide enough - else the passenger's in the
	# bridge's room behind (_furnish); both on the dais; the console low before them.
	var ws: float = hws[clampi(int(floor((sz - z0) / SLICE)), 0, hws.size() - 1)]
	var two := int(ck.get("seats", 1)) >= 2 and ws >= 1.15
	var px := -clampf(ws * 0.45, 0.42, 0.7) if two else 0.0
	var seats: Array = [Vector3(px, yc + lift, sz)]
	if two:
		seats.append(Vector3(-px, yc + lift, sz))
	var eye := Vector3(px, yc + lift + SEATED_EYE, sz)
	var cs := float(ck.get("console_size", 1.0))
	var cz := maxf(sz - (0.75 + 0.5 * float(ck.get("console_position", 0.2))) * ss, z0 + 0.3)
	var ct := eye.y - 0.62 * ss   # (its top: ~35 degrees under the eyes)
	var wc: float = hws[clampi(int(floor((cz - z0) / SLICE)), 0, hws.size() - 1)]
	var cw := clampf(minf(ws * 1.5, wc * 1.7), 0.8, 3.6)
	var blocks: Array = [[-cw * 0.5, cz - 0.3 * cs, cw * 0.5, cz + 0.3 * cs]]
	for s3: Vector3 in seats:
		blocks.append([s3.x - 0.36 * ss, sz - 0.42 * ss, s3.x + 0.36 * ss, sz + 0.5 * ss])
	# The bridge's room under the glass where it reaches over it: open overhead to the glass, its walls up to the
	# glass's edge (_mesh, _upper_shell: "open" - [slice, the edge's height] of that deck's).
	var open: Array = []
	var dz0: float = lay["z0"] if kb == 0 else float(dk["z0"])
	var dce: Array = lay["ceils"] if kb == 0 else dk["ceils"]
	var dhw: Array = lay["hws"] if kb == 0 else dk["hws"]
	for i in dce.size():
		var zm := dz0 + (i + 0.5) * SLICE
		if zm < a or zm > b:
			continue
		var c := _crown(at.call(zm), maxf(float(dhw[i]), 0.3)) - 0.05
		if c > float(dce[i]):
			dce[i] = c
			open.append([i, _edge_at(ck, zm) - 0.03])
	lay["nose"] = {"open": open, "walk": walk, "k": kb, "y": yc, "yb": yb, "z0": z0, "z1": zb, "hws": hws, "ceils": ceils, "heads": heads, "floors": floors, "walls": walls, "stair": st,
		"glass": [a, b], "seats": seats, "lift": lift, "eye": eye, "console": [cz, ct, cw, cs, float(ck.get("console_tilt", -0.5))], "blocks": blocks,
		"ss": ss, "recline": float(ck.get("seat_recline", 0.0)), "headrest": float(ck.get("headrest_size", 1.0)), "lamp": float(ck.get("cockpit_lamp", 1.0))}
	lay["pilot"] = seats[0]
	lay["eye"] = eye
	if two:
		lay["seat"] = seats[1]
	if kb > 0:   # (a bridge with the top deck to itself: a hall aft of it, the bridge's door between)
		var rs: Array = dk["rooms"]
		if rs.size() == 1 and str(rs[0][0]) == "Bridge":
			var zh := snappedf(zb + BRIDGE_MAX, SLICE)
			var lf: Array = dk.get("lift", [])
			var stt: Array = dk["stair"]
			if zh < float(stt[2]) - 1.5 and (lf.is_empty() or zh < float(lf[2]) - 1.5) and zh < float(dk["z1"]) - 4.0:
				dk["rooms"] = [["Bridge", zb, zh], ["Hall", zh, float(dk["z1"])]]
				dk["walls"] = [zh]


## (_nose) A cockpit too low to stand in (`g`: its floor, stair's run, eyes - the seat at `z`, the bridge's room from `zb`):
## still a seat to sit in - the eyes under the glass over a floor, room for the seat's back before the room.
static func _ok_low(sec: Array, zs: float, z: float, zb: float, g: Array) -> bool:
	var ps: PackedVector2Array = sec[clampi(int(floor((z - zs) / SLICE)), 0, sec.size() - 1)]
	return _crown(ps, 0.35) - float(g[2]) >= 0.15 and float(g[2]) - float(g[0]) >= SEATED_EYE - 0.01


## The bridge's room's slice `i` on deck `k` open overhead to the canopy's glass: its walls' top (the glass's lower
## edge) - INF: not (a ceiling over it).
static func _open_at(lay: Dictionary, k: int, i: int) -> float:
	var n: Dictionary = lay.get("nose", {})
	if n.is_empty() or int(n["k"]) != k:
		return INF
	for e: Array in n["open"]:
		if int(e[0]) == i:
			return float(e[1])
	return INF


## (A mesh) Round the bridge's room's opening to the glass, at its slice `i`'s ends (deck `k`, its floor `y`, width `w`,
## ceiling `c` - and its neighbours' `c0` aft, `c2` forward): the walls' sill out to the skin; where it ends, a bulkhead
## from the room's ceiling up to the skin - nothing seen past it into the hull.
static func _open_trim(m: EmpireKit.Mesher, lay: Dictionary, k: int, i: int, z0: float, w: float, y: float, c: float, edge: float, wall: int, wt: float) -> void:
	if not lay.has("_sec"):
		return
	var sec: Array = lay["_sec"]
	var zs: float = lay["_zs"]
	var mid := z0 + (i + 0.5) * SLICE
	var ps: PackedVector2Array = sec[clampi(int(floor((mid - zs) / SLICE)), 0, sec.size() - 1)]
	if edge > y + 0.15:
		var ox := _skin_x(ps, edge - 0.2, edge + 0.2) - 0.02
		if ox < MAX_HW + 1.0 and ox > w + wt:
			for sx in [-1.0, 1.0]:
				m.boxat(Vector3(ox - w - wt, 0.05, SLICE), Vector3(sx * (w + wt + ox) * 0.5, edge + 0.025, mid), EmpireKit.STEEL)
	for e: Array in [[i - 1, z0 + i * SLICE], [i + 1, z0 + (i + 1) * SLICE]]:   # (its neighbours closed overhead: the bulkhead between)
		var j: int = e[0]
		var hs: Array = lay["hws"] if k == 0 else lay["decks"][k - 1]["hws"]
		var cs: Array = lay["ceils"] if k == 0 else lay["decks"][k - 1]["ceils"]
		if j < 0 or j >= cs.size() or _open_at(lay, k, j) < INF:
			continue
		var lo := minf(edge, float(cs[j]))
		_bulkhead(m, sec, zs, float(e[1]), lo, minf(w, float(hs[j])), lo - 1.0, float(cs[j]), wall, wt)


## The glass's lower edge at `z` (the canopy's "edge": [Vector2(z, y)...], half a metre apart).
static func _edge_at(ck: Dictionary, z: float, key := "edge") -> float:
	var e: Array = ck.get(key, [])
	if e.is_empty():
		return -INF
	if z <= (e[0] as Vector2).x:
		return (e[0] as Vector2).y
	for i in e.size() - 1:
		var p: Vector2 = e[i]
		var q: Vector2 = e[i + 1]
		if z <= q.x:
			return lerpf(p.y, q.y, (z - p.x) / maxf(q.x - p.x, 1e-4))
	return (e.back() as Vector2).y


## A section's (`pts`: |x|, y) top skin's lowest within `w` of the middle (its crown over a width).
static func _crown(pts: PackedVector2Array, w: float) -> float:
	var lo := INF
	var hi := -INF
	for p in pts:
		if p.x <= w:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
	if lo == INF:
		return -INF
	var mid := (lo + hi) * 0.5
	var c := INF
	for p in pts:
		if p.x <= w and p.y > mid:
			c = minf(c, p.y)
	return c if c < INF else hi


## Its keel's highest within `w` of the middle.
static func _keel(pts: PackedVector2Array, w: float) -> float:
	var lo := INF
	var hi := -INF
	for p in pts:
		if p.x <= w:
			lo = minf(lo, p.y)
			hi = maxf(hi, p.y)
	if lo == INF:
		return INF
	var mid := (lo + hi) * 0.5
	var c := -INF
	for p in pts:
		if p.x <= w and p.y < mid:
			c = maxf(c, p.y)
	return c if c > -INF else lo


## The skin's nearest to the middle between heights `y0` and `y1` (INF: none there).
static func _skin_x(pts: PackedVector2Array, y0: float, y1: float) -> float:
	var near := INF
	for p in pts:
		if p.y > y0 and p.y < y1:
			near = minf(near, p.x)
	return near


## The cockpit's floor at `z` (its stair's slope where it's on it) - `n` lay "nose".
static func nose_floor(n: Dictionary, z: float) -> float:
	var st: Array = n.get("stair", [])
	if not st.is_empty() and z >= float(st[2]):
		return ShipInteriorLook.stair_y(st, z)
	return float(n["y"])


## (A mesh) The cockpit's shell (lay "nose"): its floor out to the skin (the stair's treads where it climbs or drops to
## the bridge's deck), walls up to the glass's lower edge (a sill out to it), aft of the glass walls and a ceiling; the
## bulkhead where the bridge's room opens into it (`sec` its hull's sections, `zs` slice 0's z).
static func _nose_shell(m: EmpireKit.Mesher, lay: Dictionary, sec: Array, zs: float, v: Dictionary, wall: int) -> void:
	var n: Dictionary = lay["nose"]
	var z0: float = n["z0"]
	var hws: Array = n["hws"]
	var wt := float(v["wall_thickness"])
	var dt := float(v["deck_thickness"])
	var st: Array = n["stair"]
	for i in hws.size():
		var za := z0 + i * SLICE
		var zb := za + SLICE
		var mid := (za + zb) * 0.5
		var w: float = hws[i]
		var fw: float = n["floors"][i]
		var c: float = n["ceils"][i]
		var top: float = n["walls"][i]
		var fy := nose_floor(n, mid)
		if st.is_empty() or zb <= float(st[2]):
			m.boxat(Vector3(fw * 2.0, dt, SLICE), Vector3(0, fy - dt * 0.5, mid), EmpireKit.STEEL)
		else:   # (the stair's treads across its width, each from the floor under it)
			var k := 4
			for j in k:
				var z1 := za + SLICE * j / k
				var z2 := z1 + SLICE / k
				if z2 <= float(st[2]):
					m.boxat(Vector3(fw * 2.0, dt, SLICE / k), Vector3(0, float(n["y"]) - dt * 0.5, (z1 + z2) * 0.5), EmpireKit.STEEL)
					continue
				var ty := ShipInteriorLook.stair_y(st, (z1 + z2) * 0.5)
				var base := minf(float(n["y"]), float(n["yb"])) - dt
				m.boxat(Vector3(fw * 2.0, ty - base, SLICE / k), Vector3(0, (ty + base) * 0.5, (z1 + z2) * 0.5), EmpireKit.STEEL)
				m.boxat(Vector3(fw * 2.0 - 0.1, 0.02, 0.04), Vector3(0, ty + 0.01, z1 + 0.03), EmpireKit.HAZARD)   # (each tread's nosing)
		var fl := minf(fy, nose_floor(n, za))
		if top > fl + 0.15:   # (its walls - in from the skin - up to the glass's edge; a sill out to the skin)
			var wx := w + 0.06
			for sx in [-1.0, 1.0]:
				m.boxat(Vector3(wt, top - fl, SLICE), Vector3(sx * (wx + wt * 0.5), (fl + top) * 0.5, mid), wall)
				var ox: float = maxf(_skin_x(sec[clampi(int(floor((mid - zs) / SLICE)), 0, sec.size() - 1)], top - 0.2, top + 0.2) - 0.02, wx + wt)
				if ox < MAX_HW + 1.0:
					m.boxat(Vector3(ox - wx, 0.05, SLICE), Vector3(sx * (wx + ox) * 0.5, top + 0.025, mid), EmpireKit.STEEL)
		if mid > float(n["glass"][1]):   # (aft of the glass: a ceiling)
			m.boxat(Vector3(w * 2.0 + wt * 2.0, dt, SLICE), Vector3(0, c + dt * 0.5, mid), EmpireKit.IRON)
			if i % 2 == 0:
				m.boxat(Vector3(0.24, 0.04, SLICE * 0.8), Vector3(0, c - 0.02, mid), EmpireKit.LAMP)
		if i + 1 < hws.size() and absf(float(hws[i + 1]) - w) > 0.01 and top > fl + 0.15:   # (steps in its walls where the hull narrows)
			var lo := minf(w, float(hws[i + 1])) + 0.06
			var hi := maxf(w, float(hws[i + 1])) + 0.06
			var tp := minf(top, float(n["walls"][i + 1]))
			for sx in [-1.0, 1.0]:
				m.boxat(Vector3(hi - lo + wt, tp - fl, wt), Vector3(sx * (lo + hi + wt) * 0.5, (fl + tp) * 0.5, zb), wall)
	# The bulkhead where the bridge's room opens into it: the hull's section filled round the opening (the room's width,
	# from its floor to its ceiling) - the room going on forward, nothing seen past it into the hull.
	var zf: float = n["z1"]
	var k := int(n["k"])
	var rw: float
	var rc: float
	if k == 0:
		rw = float(lay["hws"][0])
		rc = float(lay["ceils"][0])
	else:
		var d: Dictionary = lay["decks"][k - 1]
		rw = float(d["hws"][0])
		rc = float(d["ceils"][0])
	var ow := minf(rw, float(hws.back()))
	var yb: float = n["yb"]
	_bulkhead(m, sec, zs, zf, minf(float(n["y"]), yb) - dt, ow, yb, rc, wall, wt)


## (A mesh) A bulkhead across the hull at `z`: its section (`sec`, from `zs`) over `y_lo`, a little in from the skin, but
## for the opening |x| < `ow`, `y0` .. `y1`.
static func _bulkhead(m: EmpireKit.Mesher, sec: Array, zs: float, z: float, y_lo: float, ow: float, y0: float, y1: float, wall: int, wt: float) -> void:
	var i := int(round((z - zs) / SLICE))
	var pa: PackedVector2Array = sec[clampi(i - 1, 0, sec.size() - 1)]
	var pb: PackedVector2Array = sec[clampi(i, 0, sec.size() - 1)]
	var top_at := func(x: float) -> float:   # (the skin's top at |x|: the lower of the two sections round z)
		var t := INF
		for ps: PackedVector2Array in [pa, pb]:
			var best := -INF
			for p in ps:
				if absf(p.x - x) < 0.16:
					best = maxf(best, p.y)
			t = minf(t, best)
		return t
	var X := INF
	for ps: PackedVector2Array in [pa, pb]:
		var far := 0.0
		for p in ps:
			if p.y > y_lo:
				far = maxf(far, p.x)
		X = minf(X, far)
	if X == INF or X < 0.3:
		return
	X *= 0.97
	var outline := PackedVector2Array()
	var steps := maxi(8, int(X * 2.0 / 0.1))
	for s in steps + 1:
		var x := lerpf(-X, X, float(s) / steps)
		var t: float = top_at.call(absf(x))
		if t == -INF or t < y_lo:
			t = y_lo
		outline.append(Vector2(x, maxf(t - 0.03, y_lo)))
	outline.append(Vector2(X, y_lo))
	outline.append(Vector2(-X, y_lo))
	var big := 1000.0
	var cuts := [PackedVector2Array([Vector2(-big, -big), Vector2(-ow, -big), Vector2(-ow, big), Vector2(-big, big)]),
		PackedVector2Array([Vector2(ow, -big), Vector2(big, -big), Vector2(big, big), Vector2(ow, big)]),
		PackedVector2Array([Vector2(-ow, y1), Vector2(ow, y1), Vector2(ow, big), Vector2(-ow, big)]),
		PackedVector2Array([Vector2(-ow, -big), Vector2(ow, -big), Vector2(ow, y0), Vector2(-ow, y0)])]
	var xf := Transform3D(Basis(Vector3(1, 0, 0), Vector3(0, 0, 1), Vector3(0, 1, 0)), Vector3(0, 0, z - wt * 0.5))
	for c: PackedVector2Array in cuts:
		for poly: PackedVector2Array in Geometry2D.intersect_polygons(outline, c):
			if poly.size() >= 3 and Geometry2D.triangulate_polygon(poly).size() >= 3:
				m.slab(poly, xf, wt, wall, wall)


## The cockpit's furniture (lay "nose" `n`): the arrays of one mesh - EmpireHulls' "cockpit", the ship's own part
## (seen through its glass flying, walked round aboard).
static func cockpit_arrays(n: Dictionary) -> Array:
	var m := SEC.mesher("cockpit")
	_cockpit(m, n)
	return m.arrays()


## (A mesh) The cockpit's furniture: the seats on their dais (its lit rim, a step up aft), the console before them -
## lying back to them, a row of small displays sunk into it in bezels (the outer ones turned in), a lit lip, its lamp.
static func _cockpit(m: EmpireKit.Mesher, n: Dictionary) -> void:
	var ss: float = n["ss"]
	var y: float = n["y"]
	var lift: float = n["lift"]
	for s3: Vector3 in n["seats"]:
		if lift > 0.02:
			m.boxat(Vector3(0.72, lift, 0.92) * Vector3(ss, 1.0, ss), Vector3(s3.x, y + lift * 0.5, s3.z + 0.04 * ss), EmpireKit.STEEL)
			m.boxat(Vector3(0.74 * ss, 0.03, 0.03), Vector3(s3.x, y + lift - 0.04, s3.z + 0.5 * ss), EmpireKit.LAMP)
			if lift > 0.3:   # (a step up onto it, aft)
				m.boxat(Vector3(0.6 * ss, lift * 0.5, 0.26), Vector3(s3.x, y + lift * 0.25, s3.z + 0.63 * ss), EmpireKit.IRON)
		_seat(m, s3, ss, float(n["recline"]), float(n["headrest"]))
	var c: Array = n["console"]
	var cz: float = c[0]
	var ct: float = c[1]
	var cw: float = c[2]
	var cs: float = c[3]
	var tilt := Basis(Vector3.RIGHT, float(c[4]) * 0.6)
	m.boxat(Vector3(cw, ct - y - 0.04, 0.32 * cs), Vector3(0, (ct + y) * 0.5 - 0.02, cz), EmpireKit.STEEL)
	m.box(Vector3(cw + 0.04, 0.05, 0.42 * cs), Transform3D(tilt, Vector3(0, ct, cz + 0.02)), EmpireKit.IRON)
	var nd := 5
	for kx: int in nd:
		var f := float(kx) / (nd - 1) * 2.0 - 1.0
		var sb := Basis(Vector3.UP, -0.3 * f) * tilt
		var p := Vector3(cw * 0.4 * f, ct + 0.03, cz + 0.02 + 0.04 * absf(f))
		var sw := cw * 0.07 * cs
		m.panel(p, sb * Vector3(sw, 0, 0), sb * Vector3(0, 0, 0.09 * cs), EmpireKit.SCREEN, sb * Vector3.UP, EmpireKit.scr(EmpireKit.SCR.SYSTEMS if f < 0.0 else EmpireKit.SCR.FLOWS))
		for bx in [-1.0, 1.0]:   # (its bezel: the display sunk between)
			m.box(Vector3(0.025, 0.05, 0.2 * cs), Transform3D(sb, p + sb * Vector3(bx * (sw + 0.02), 0.0, 0.0)), EmpireKit.IRON)
	m.boxat(Vector3(cw * 0.94, 0.025, 0.03), Vector3(0, ct - 0.05, cz + 0.17 * cs), EmpireKit.LAMP)
	if float(n["lamp"]) > 0.0:
		ShipKit.lamp(m, Vector3(0, ct - 0.12, cz + 0.17 * cs), 0.04 * float(n["lamp"]))


## (A mesh) A cockpit's seat at `at` (its foot), facing forward (-z): its pedestal, the pan and its cushion, armrests,
## the back (leaning back `recline` more), the headrest (x `head`; 0 none) - `k` its size.
static func _seat(m: EmpireKit.Mesher, at: Vector3, k: float, recline: float, head: float) -> void:
	var b := func(size: Vector3, p: Vector3, zone: int, tilt: float) -> void:
		m.box(size * k, Transform3D(Basis(Vector3.RIGHT, tilt), at + p * k), zone)
	m.cyl(at, at + Vector3(0, 0.34 * k, 0), 0.26 * k, 0.2 * k, EmpireKit.STEEL, 12)
	b.call(Vector3(0.6, 0.12, 0.62), Vector3(0, 0.42, -0.02), EmpireKit.STEEL, 0.0)
	b.call(Vector3(0.52, 0.12, 0.56), Vector3(0, 0.53, -0.04), EmpireKit.LEATHER, 0.0)
	for sx in [-1.0, 1.0]:
		b.call(Vector3(0.08, 0.06, 0.5), Vector3(sx * 0.31, 0.74, -0.04), EmpireKit.LEATHER, 0.0)
		b.call(Vector3(0.06, 0.24, 0.08), Vector3(sx * 0.31, 0.6, 0.14), EmpireKit.STEEL, 0.0)
	var back := 0.16 + recline
	var bb := Basis(Vector3.RIGHT, back)
	m.box(Vector3(0.54, 0.86, 0.12) * k, Transform3D(bb, at + Vector3(0, 0.98, 0.3) * k), EmpireKit.LEATHER)
	m.box(Vector3(0.58, 0.9, 0.06) * k, Transform3D(bb, at + Vector3(0, 0.98, 0.38) * k), EmpireKit.STEEL)
	if head > 0.0:
		m.box(Vector3(0.36, 0.22, 0.14) * k * head, Transform3D(bb, at + Vector3(0, 1.5, 0.38) * k + bb * Vector3(0, 0, 0.02)), EmpireKit.CLOTH)


## Unknown entries (`gap`) from their nearest known neighbour.
static func _fill(a: Array, gap := -1.0) -> void:
	for i in a.size():
		if a[i] != gap:
			continue
		for d in range(1, a.size()):
			if i - d >= 0 and a[i - d] != gap:
				a[i] = a[i - d]
				break
			if i + d < a.size() and a[i + d] != gap:
				a[i] = a[i + d]
				break


static func _mesh(lay: Dictionary, sill: float, z_aft: float, rhw: float, door_h := DOOR_H, v := {}) -> ArrayMesh:
	v = values(v)
	var m := SEC.mesher("body")
	var hws: Array = lay["hws"]
	var ceils: Array = lay["ceils"]
	var z0: float = lay["z0"]
	var blocks: Array = lay["blocks"]
	var wall: int = [EmpireKit.MAIN, EmpireKit.STEEL, EmpireKit.ACCENT, EmpireKit.IRON][int(v["wall_paint"])]
	var wt := float(v["wall_thickness"])
	var dt := float(v["deck_thickness"])
	var rs := float(v["wall_rail_size"])
	var dhw := float(v["inner_door_width"])
	var dh := float(v["inner_door_height"])
	var fk := float(v["door_frame_size"])
	var n := hws.size()
	var up: Dictionary = lay.get("up", {})
	for i in n:
		var za := z0 + i * SLICE
		var zb := minf(za + SLICE, z_aft)
		if zb <= za:
			break
		var w: float = hws[i]
		var c: float = ceils[i]
		var mid := (za + zb) * 0.5
		var len := zb - za
		m.boxat(Vector3(w * 2.0 + wt * 2.0, dt, len), Vector3(0, sill - dt * 0.5, mid), EmpireKit.STEEL)
		var edge := _open_at(lay, 0, i)   # (under the canopy's glass: open overhead, its walls up to the glass's edge)
		var top := minf(c, edge)
		if edge < INF:
			_open_trim(m, lay, 0, i, z0, w, sill, c, edge, wall, wt)
		elif not _slab_over(lay, mid, c):   # (under the next deck: its floor's slab - _upper_shell)
			m.boxat(Vector3(w * 2.0 + wt * 2.0, dt, len), Vector3(0, c + dt * 0.5, mid), EmpireKit.IRON)
		for sx in [-1.0, 1.0]:
			var cut: Array = lay["hatch"] if sx > 0.0 else []
			if top > sill + 0.15:
				ShipInteriorLook._cut_box(m, Vector3(wt, top - sill, len), Vector3(sx * (w + wt * 0.5), (sill + top) * 0.5, mid), wall, cut)
			if rs > 0.0 and top > sill + float(v["wall_rail_height"]) + 0.1:
				ShipInteriorLook._cut_box(m, Vector3(0.05 * rs, 0.08 * rs, len), Vector3(sx * (w - 0.02 * rs), sill + float(v["wall_rail_height"]), mid), EmpireKit.ACCENT, cut)   # (a rail along its walls)
		if i % int(v["lamp_every"]) == 0 and edge == INF:
			m.boxat(Vector3(float(v["ceiling_lamp_width"]), 0.04, len * float(v["ceiling_lamp_length"])), Vector3(0, c - 0.02, mid), EmpireKit.LAMP)
		if i + 1 < n:   # (steps in the walls and the ceiling where the hull narrows)
			var w2: float = hws[i + 1]
			var c2: float = ceils[i + 1]
			var e2 := _open_at(lay, 0, i + 1)
			var ct := maxf(c, c2)   # (the step's height: the walls' - under the glass up to its edge)
			if edge < INF and e2 < INF:
				ct = minf(edge, e2)
			elif edge < INF or e2 < INF:
				ct = minf(c, c2)
			if absf(w2 - w) > 0.01 and ct > sill + 0.15:
				var lo := minf(w, w2)
				var hi := maxf(w, w2)
				for sx in [-1.0, 1.0]:
					m.boxat(Vector3(hi - lo + wt, ct - sill, wt), Vector3(sx * (lo + hi) * 0.5, (sill + ct) * 0.5, zb), wall)
			if absf(c2 - c) > 0.01 and edge == INF and e2 == INF:
				m.boxat(Vector3(minf(w, w2) * 2.0, absf(c2 - c) + dt, wt), Vector3(0, (c + c2) * 0.5, zb), EmpireKit.IRON)
	if not (lay["hatch"] as Array).is_empty():
		var hc: Array = lay["hatch"]
		ShipInteriorLook.hatch_passage(m, hc)
		var hy := float(lay.get("hatch_hull", hc[3]))
		if hy > float(hc[3]) + 0.01:   # (the hull's hole higher than the opening: a lintel closing it - no view into the hull)
			var xa := float(hc[4]) - 0.2 + wt * 0.5
			var xb := float(hc[5]) - 0.03
			m.boxat(Vector3(xb - xa, hy - float(hc[3]) + 0.12, float(hc[1]) - float(hc[0]) + 0.04), Vector3((xa + xb) * 0.5, (float(hc[3]) + hy + 0.12) * 0.5, (float(hc[0]) + float(hc[1])) * 0.5), wall)
	# The fore wall; the aft one round the door; the partitions with their doorways.
	var zf: float = lay["z_fore"]
	var nose: Dictionary = lay.get("nose", {})
	if nose.is_empty() or int(nose["k"]) != 0:   # (else open forward: the cockpit - _nose_shell's bulkhead round it)
		m.boxat(Vector3(float(hws[0]) * 2.0 + wt * 2.0, float(ceils[0]) - sill, wt), Vector3(0, (sill + float(ceils[0])) * 0.5, zf - wt * 0.5), wall)
	_door_wall(m, z_aft - 0.07, float(hws[n - 1]), float(ceils[n - 1]), sill, rhw, wall, door_h, wt, fk)
	for wz: float in lay["walls"]:
		var i := clampi(int(floor((wz - z0) / SLICE)), 0, n - 1)
		_door_wall(m, wz, float(hws[i]), float(ceils[i]), sill, dhw, wall, dh, wt, fk)
	for k in (lay.get("decks", []) as Array).size():
		var d: Dictionary = lay["decks"][k]
		d["win"] = lounge_window(lay, d["rooms"], d["hws"], d["ceils"], d["z0"], d["y"], v)
		_upper_shell(m, lay, v, wall, k)
	if not nose.is_empty():   # (the bridge's cockpit under the glass: its shell - its furniture's the ship's own, EmpireHulls' "Cockpit")
		_nose_shell(m, lay, lay["_sec"], float(lay["_zs"]), v, wall)
		if bool(lay.get("preview", false)):
			_cockpit(m, nose)
	# Their furniture, deck by deck.
	lay["level"] = 0
	_furnish(m, lay, lay["rooms"], hws, ceils, z0, sill, blocks, rhw, v)
	for k in (lay.get("decks", []) as Array).size():
		var d: Dictionary = lay["decks"][k]
		lay["level"] = k + 1
		_furnish(m, lay, d["rooms"], d["hws"], d["ceils"], d["z0"], d["y"], d["blocks"], rhw, v)
	lay.erase("level")
	lay.erase("bar")
	var mesh := m.commit()
	if SEC.is_rec(m):
		mesh.set_meta("ec_model", SEC.model("Ship's insides", [m]))
	return mesh


## (A mesh) Deck `k`'s shell (lay["decks"][k], over the lower deck): its floor - a slab as wide as it or the room
## under it, cut round its stairwell and the lift's shaft - its walls and ceiling slice by slice (where a deck's over
## it, that deck's floor its ceiling), its end walls, its partitions; the stair up to it from the deck under, the railing
## round its well; the top deck: the lift's shaft through them all.
static func _upper_shell(m: EmpireKit.Mesher, lay: Dictionary, v: Dictionary, wall: int, k: int) -> void:
	var decks: Array = lay["decks"]
	var up: Dictionary = decks[k]
	var y: float = up["y"]
	var hws: Array = up["hws"]
	var ceils: Array = up["ceils"]
	var z0: float = up["z0"]
	var z1: float = up["z1"]
	var over: Dictionary = decks[k + 1] if k + 1 < decks.size() else {}
	var wt := float(v["wall_thickness"])
	var dt := float(v["deck_thickness"])
	var rs := float(v["wall_rail_size"])
	var st: Array = up["stair"]
	var lf: Array = up["lift"]
	var holes := [[st[0], st[1], st[2], st[3]], [lf[0], lf[1], lf[2], lf[3]]]
	var win: Array = up.get("win", [])
	var n := hws.size()
	for i in n:
		var za := z0 + i * SLICE
		var zb := minf(za + SLICE, z1)
		var w: float = hws[i]
		var c: float = ceils[i]
		var mid := (za + zb) * 0.5
		var len := zb - za
		ShipInteriorLook.slab(m, maxf(w, _w_under(lay, k, mid)) + wt, za, zb, y, SLAB, EmpireKit.STEEL, holes)
		var edge := _open_at(lay, k + 1, i)   # (under the canopy's glass: open overhead, its walls up to the glass's edge)
		var top := minf(c, edge)
		if edge < INF:
			_open_trim(m, lay, k + 1, i, z0, w, y, c, edge, wall, wt)
		elif over.is_empty() or mid < float(over["z0"]) or mid > float(over["z1"]):
			m.boxat(Vector3(w * 2.0 + wt * 2.0, dt, len), Vector3(0, c + dt * 0.5, mid), EmpireKit.IRON)
		for sx in [-1.0, 1.0]:   # (cut where the lounge's windows are, both sides)
			if top > y + 0.15:
				ShipInteriorLook._cut_box(m, Vector3(wt, top - y, len), Vector3(sx * (w + wt * 0.5), (y + top) * 0.5, mid), wall, win)
			if rs > 0.0 and top > y + float(v["wall_rail_height"]) + 0.1:
				ShipInteriorLook._cut_box(m, Vector3(0.05 * rs, 0.08 * rs, len), Vector3(sx * (w - 0.02 * rs), y + float(v["wall_rail_height"]), mid), EmpireKit.ACCENT, win)
		if i % int(v["lamp_every"]) == 0 and edge == INF:
			m.boxat(Vector3(float(v["ceiling_lamp_width"]), 0.04, len * float(v["ceiling_lamp_length"])), Vector3(0, c - 0.02, mid), EmpireKit.LAMP)
		if i + 1 < n:
			var w2: float = hws[i + 1]
			var c2: float = ceils[i + 1]
			var e2 := _open_at(lay, k + 1, i + 1)
			var ct := maxf(c, c2)   # (the step's height: the walls' - under the glass up to its edge)
			if edge < INF and e2 < INF:
				ct = minf(edge, e2)
			elif edge < INF or e2 < INF:
				ct = minf(c, c2)
			if absf(w2 - w) > 0.01 and ct > y + 0.15:
				var lo := minf(w, w2)
				var hi := maxf(w, w2)
				for sx in [-1.0, 1.0]:
					m.boxat(Vector3(hi - lo + wt, ct - y, wt), Vector3(sx * (lo + hi) * 0.5, (y + ct) * 0.5, zb), wall)
			if absf(c2 - c) > 0.01 and edge == INF and e2 == INF:
				m.boxat(Vector3(minf(w, w2) * 2.0, absf(c2 - c) + dt, wt), Vector3(0, (c + c2) * 0.5, zb), EmpireKit.IRON)
	if not win.is_empty():   # (the lounge's windows: their bays out to the hull's glass)
		for sx in [-1.0, 1.0]:
			ShipInteriorLook.window_bay(m, win, sx)
	# (its ends: closed walls fore and aft; its partition with its doorway)
	var open_fore := lay.has("nose") and int(lay["nose"]["k"]) == k + 1   # (the bridge's deck: open forward into the cockpit)
	for ei in 2:
		if open_fore and ei == 0:
			continue
		var e: Array = [[z0 - wt * 0.5, 0], [z1 + wt * 0.5, n - 1]][ei]
		var w: float = hws[e[1]]
		var c: float = ceils[e[1]]
		m.boxat(Vector3(w * 2.0 + wt * 2.0, c - y, wt), Vector3(0, (y + c) * 0.5, float(e[0])), wall)
	for wz: float in up["walls"]:
		var i := clampi(int(floor((wz - z0) / SLICE)), 0, n - 1)
		_door_wall(m, wz, float(hws[i]), float(ceils[i]), y, float(v["inner_door_width"]), wall, float(v["inner_door_height"]), wt, float(v["door_frame_size"]))
	# The stair up to it (forward, along the port wall), a railing round its well; the top deck: the lift's shaft.
	ShipInteriorLook.stairs(m, st, 16, 1.0)
	ShipInteriorLook.railing(m, Vector2(float(st[1]) + 0.04, float(st[2]) + 0.5), Vector2(float(st[1]) + 0.04, float(st[3]) + 0.04), y)
	if float(st[3]) < z1 - 0.3:
		ShipInteriorLook.railing(m, Vector2(float(st[0]), float(st[3]) + 0.04), Vector2(float(st[1]) + 0.04, float(st[3]) + 0.04), y)
	if k == decks.size() - 1:
		var top := INF
		for i in range(clampi(int((float(lf[2]) - z0) / SLICE), 0, n - 1), clampi(int(ceil((float(lf[3]) - z0) / SLICE)), 1, n)):
			top = minf(top, float(ceils[i]))
		ShipInteriorLook.lift_shaft(m, lf, top)


## The width (half) of the room under deck `k` at `z` (the lower deck's under the first; over a tall hold - _tall_hold -
## the hold's) - 0 none there.
static func _w_under(lay: Dictionary, k: int, z: float) -> float:
	if k > 0 and z < float((lay["decks"][0] as Dictionary).get("tall_to", -INF)):
		k = 0
	var hws: Array = lay["hws"] if k == 0 else lay["decks"][k - 1]["hws"]
	var z0: float = lay["z0"] if k == 0 else lay["decks"][k - 1]["z0"]
	var i := int(floor((z - z0) / SLICE))
	return float(hws[i]) if i >= 0 and i < hws.size() else 0.0


## A deck's floor over the lower deck's slice at `z` (its ceiling `c`) - the slab its ceiling (none drawn): the first
## deck's anywhere over it, the top one's over a tall hold where the ceiling's right under it.
static func _slab_over(lay: Dictionary, z: float, c: float) -> bool:
	var ds: Array = lay.get("decks", [])
	if ds.is_empty():
		return false
	var up: Dictionary = ds[0]
	if z >= float(up["z0"]) and z <= float(up["z1"]):
		return true
	var top: Dictionary = ds.back()
	return z < float(up.get("tall_to", -INF)) and z >= float(top["z0"]) and z <= float(top["z1"]) and absf(float(top["y"]) - SLAB - c) < 0.02


## (A mesh) The engine room from `ra` to `rb` (on the lower deck at `sill`): the reactor - a drum along the starboard
## side aft of the lift, rings round it glowing, its domed ends in cradles - pipes up from it into the deck over it, a
## console forward of it, hazard lines round it, a grating down the way through.
static func _engine_room(m: EmpireKit.Mesher, lay: Dictionary, ra: float, rb: float, sill: float, hws: Array, ceils: Array, z0: float, blocks: Array) -> void:
	var n := hws.size()
	var up: Dictionary = lay.get("up", {})
	var za := ra + 0.8
	if not up.is_empty():
		za = maxf(za, float(up["lift"][3]) + 0.6)
	var zb := rb - 0.6
	if zb - za < 1.6:
		return
	var w := INF
	var c := INF
	for i in range(clampi(int((za - z0) / SLICE), 0, n - 1), clampi(int(ceil((zb - z0) / SLICE)), 1, n)):
		w = minf(w, float(hws[i]))
		c = minf(c, float(ceils[i]))
	var sw := 0.0 if up.is_empty() else STAIR_W + 0.05   # (the way through beside it left clear: two abreast - past the stair's foot)
	var rr := minf(clampf(minf((c - sill) * 0.3, w * 0.32), 0.45, 0.8), (w * 2.0 - 2.4 - sw) * 0.5)
	if rr < 0.3:
		return
	var x := w - rr - 0.25
	var cy := sill + 0.15 + rr + 0.08
	m.cyl(Vector3(x, cy, za), Vector3(x, cy, zb), rr, rr, EmpireKit.STEEL, 20)
	for e: float in [za, zb]:
		var dir := 1.0 if e == zb else -1.0
		ShipKit.dome(m, Vector3(x, cy, e), rr * 0.92, EmpireKit.IRON, Vector3(0, 0, dir), 0.45, 12)
		m.cyl(Vector3(x, cy, e - dir * 0.08), Vector3(x, cy, e + dir * 0.04), rr * 1.08, rr * 1.08, EmpireKit.ACCENT, 20)
	var nr := maxi(1, int((zb - za) / 1.2))
	m.tone = EmpireKit.LAMP_BLUE
	for k in nr + 1:
		var z := lerpf(za + 0.3, zb - 0.3, float(k) / nr)
		m.cyl(Vector3(x, cy, z - 0.05), Vector3(x, cy, z + 0.05), rr * 1.04, rr * 1.04, EmpireKit.LAMP, 20, false)
	m.boxat(Vector3(0.06, rr * 0.45, zb - za - 0.6), Vector3(x - rr * 0.97, cy, (za + zb) * 0.5), EmpireKit.LAMP)   # (its core's window, facing the walkway)
	m.tone = 0.0
	for k in 2:
		var z := lerpf(za + 0.5, zb - 0.5, float(k))
		m.boxat(Vector3(rr * 2.1, cy - sill - rr * 0.6, 0.3), Vector3(x, sill + (cy - sill - rr * 0.6) * 0.5, z), EmpireKit.IRON)
	for k in 2:   # (pipes up from it into the deck over it)
		var z := lerpf(za + 0.6, zb - 0.6, float(k))
		m.cyl(Vector3(x - rr * 0.2, cy + rr * 0.9, z), Vector3(x - rr * 0.2, c, z), 0.11, 0.11, EmpireKit.STEEL, 8)
		m.cyl(Vector3(x - rr * 0.2, cy + rr * 0.95, z), Vector3(x - rr * 0.2, cy + rr * 1.1, z), 0.16, 0.16, EmpireKit.ACCENT, 8)
	m.boxat(Vector3(0.12, 0.02, zb - za + 0.4), Vector3(x - rr - 0.35, sill + 0.01, (za + zb) * 0.5), EmpireKit.HAZARD)
	blocks.append([x - rr - 0.15, za - rr * 0.5, w, zb + rr * 0.5])
	var px := x - rr - 0.65   # (its crew's: one at its core's window, watching it; one at its pipes, mending)
	if px > -w + 0.5:
		_post(lay, "engine", Vector3(px, sill, (za + zb) * 0.5), Vector3(1, 0, 0), "console")
		_post(lay, "repair", Vector3(px, sill, za + 0.6), Vector3(1, 0, 0), "console")
	for k in int((rb - ra) / 0.5):   # (a grating down the way through)
		m.boxat(Vector3(1.2, 0.012, 0.05), Vector3(0, sill + 0.006, ra + 0.25 + k * 0.5), EmpireKit.IRON)


## (A mesh) The furniture of the rooms `rooms` ([name, z fore, z aft]...) on a deck at `fy` - its slices' widths `hws`
## and ceilings `ceils` from `z0`; what's in the way added to `blocks`.
static func _furnish(m: EmpireKit.Mesher, lay: Dictionary, rooms: Array, hws: Array, ceils: Array, z0: float, sill: float, blocks: Array, rhw: float, v: Dictionary) -> void:
	var n := hws.size()
	var nose: Dictionary = lay.get("nose", {})
	for ri in rooms.size():
		var r: Array = rooms[ri]
		SEC.part(m, "rooms#%s%d_%d" % [str(r[0]).to_snake_case(), int(lay.get("level", 0)), ri])
		var ra: float = r[1]
		var rb: float = r[2]
		var cockpit: bool = not nose.is_empty() and int(nose["k"]) == int(lay.get("level", 0)) and r == rooms[0]   # (the room the cockpit opens off)
		match str(r[0]):
			"Boarding bay":
				_bay(m, lay, ra, rb, sill, rhw, v)
			"Cockpit" when cockpit:
				# (a small ship's: its seats under the glass forward - the cockpit; the passenger's here if not there)
				var w: float = hws[clampi(int((ra + 1.0 - z0) / SLICE), 0, n - 1)]
				_passenger(m, lay, w, ra, sill, blocks)
			"Bridge" when cockpit:
				# (its seats and console forward under the glass - the cockpit; here its crew's stations, the passenger's
				# seat if there was no room for it beside the pilot's)
				var w: float = hws[clampi(int((ra + 1.5 - z0) / SLICE), 0, n - 1)]
				_passenger(m, lay, w, ra, sill, blocks)
				if w >= 1.3:   # (the helm's: at the bridge's front, port side - the cockpit before him)
					_post(lay, "helm", Vector3(-(w - 0.6), sill, ra + 0.8), Vector3(0, 0, -1), "console")
				if w >= 1.8 and rb - ra > 3.4 and int(v["side_consoles"]) == 0:
					for sx in [-1.0, 1.0]:
						ShipInteriorLook._console(m, Vector3(sx * (w - 0.45), sill, ra + 2.3), sx)
						blocks.append([sx * (w - 0.45) - 0.45, ra + 1.55, sx * (w - 0.45) + 0.45, ra + 3.05])
						if w - 1.05 >= 0.6:   # (its crew's stations: sensors to port, the comms to starboard)
							_post(lay, "sensors" if sx < 0.0 else "comms", Vector3(sx * (w - 1.05), sill, ra + 2.3), Vector3(sx, 0, 0), "console")
			"Hall":
				pass   # (the top deck aft of the bridge: its stair, its lift)
			"Cockpit":
				# (a small ship's: the pilot's seat at its console, a passenger's beside it if there's room)
				var w: float = hws[clampi(int((ra + 1.0 - z0) / SLICE), 0, n - 1)]
				var cw := minf(w * 2.0 - 0.3, 2.6)
				m.boxat(Vector3(cw, 0.95, 0.5), Vector3(0, sill + 0.475, ra + 0.33), EmpireKit.STEEL)
				m.boxat(Vector3(cw + 0.04, 0.05, 0.54), Vector3(0, sill + 0.975, ra + 0.33), EmpireKit.IRON)
				for sx in [-1.0, 1.0]:   # (two displays side by side)
					m.panel(Vector3(0, sill + 1.36, ra + 0.16) + Vector3(sx * cw * 0.42 * 0.505, 0, 0), Vector3(cw * 0.42 * 0.495, 0, 0), Vector3(0, -0.3, 0.09), EmpireKit.SCREEN, Vector3(0, 0.3, 1), EmpireKit.scr(EmpireKit.SCR.SYSTEMS if sx < 0.0 else EmpireKit.SCR.STAR_MAP))
				m.boxat(Vector3(cw * 0.9, 0.04, 0.04), Vector3(0, sill + 0.2, ra + 0.6), EmpireKit.LAMP)
				blocks.append([-cw * 0.5, ra, cw * 0.5, ra + 0.62])
				var two := w >= 1.25
				var px := -0.55 if two else 0.0
				ShipInteriorLook._chair(m, Vector3(px, sill, ra + 1.5), 0.8, true)
				blocks.append([px - 0.42, ra + 1.1, px + 0.42, ra + 1.95])
				lay["pilot"] = Vector3(px, sill, ra + 1.52)
				if two:
					ShipInteriorLook._chair(m, Vector3(0.55, sill, ra + 1.5), 0.8)
					lay["seat"] = Vector3(0.55, sill, ra + 1.52)
			"Bridge":
				var w: float = hws[clampi(int((ra + 1.5 - z0) / SLICE), 0, n - 1)]
				var cw := minf(w * 2.0 - 0.6, 3.2) * float(v["bridge_console_width"])
				var ch := float(v["bridge_console_height"])
				var sc := float(v["bridge_screen"])
				var pz := 0.0
				var ps := 0.85
				m.boxat(Vector3(cw, 1.0 * ch, 0.6), Vector3(0, sill + 0.5 * ch, ra + 0.4), EmpireKit.STEEL)
				m.boxat(Vector3(cw + 0.04, 0.06, 0.64), Vector3(0, sill + 1.03 * ch, ra + 0.4), EmpireKit.IRON)
				for sx in [-1.0, 1.0]:   # (two displays side by side)
					m.panel(Vector3(0, sill + 1.45 * ch, ra + 0.2) + Vector3(sx * cw * 0.4 * sc * 0.505, 0, 0), Vector3(cw * 0.4 * sc * 0.495, 0, 0), Vector3(0, -0.35 * sc, 0.1 * sc), EmpireKit.SCREEN, Vector3(0, 0.3, 1), EmpireKit.scr(EmpireKit.SCR.SYSTEMS if sx < 0.0 else EmpireKit.SCR.STAR_MAP))
				blocks.append([-cw * 0.5, ra, cw * 0.5, ra + 0.75])
				ShipInteriorLook._chair(m, Vector3(0, sill, ra + 1.9 + pz), ps, true)
				blocks.append([-0.5, ra + 1.4 + pz, 0.5, ra + 2.4 + pz])
				lay["pilot"] = Vector3(0, sill, ra + 1.92 + pz)   # (its pilot's: CosmosNpc.board_ride walks him to it)
				if w >= 2.1:   # (the passenger seat beside it)
					ShipInteriorLook._chair(m, Vector3(1.35, sill, ra + 1.9 + pz), ps)
					lay["seat"] = Vector3(1.35, sill, ra + 1.92 + pz)
				if w >= 1.8 and rb - ra > 4.5 and int(v["side_consoles"]) == 0:
					for sx in [-1.0, 1.0]:
						ShipInteriorLook._console(m, Vector3(sx * (w - 0.45), sill, ra + 3.2), sx)
						blocks.append([sx * (w - 0.45) - 0.45, ra + 2.45, sx * (w - 0.45) + 0.45, ra + 3.95])
						if w - 1.05 >= 0.6:   # (its crew's stations: sensors to port, the comms to starboard)
							_post(lay, "sensors" if sx < 0.0 else "comms", Vector3(sx * (w - 1.05), sill, ra + 3.2), Vector3(sx, 0, 0), "console")
				var hx := minf(cw * 0.5 - 0.45, w - 0.5)
				if hx >= 0.85:   # (the helm's: at the console beside the pilot's seat, port side)
					_post(lay, "helm", Vector3(-hx, sill, ra + 1.1), Vector3(0, 0, -1), "console")
			"Engine room":
				_engine_room(m, lay, ra, rb, sill, hws, ceils, z0, blocks)
			"Lounge":   # (a deck of its own: the crew's quarters' cabins elsewhere - _quarters)
				lay["bar"] = _lounge(m, lay, ra, _quarters_end(lay, rooms, rb), hws, z0, sill, blocks, v)
			"Crew quarters":
				_quarters(m, lay, ra, _quarters_end(lay, rooms, rb), hws, ceils, z0, sill, blocks, v)
			"Workshop":
				_workshop(m, lay, ra, rb, hws, z0, sill, blocks)
			_:   # (the hold - a cabin too: containers by the cargo hatch, boxes on racks by its way aft)
				_cargo_hold(m, lay, str(r[0]), ra, rb, hws, ceils, z0, sill, blocks, v, rooms == lay["rooms"])


## (A mesh) The passenger's seat in the room the cockpit opens off (from `ra`, `w` its half width there, its floor `sill`)
## if there was no room for it beside the pilot's: against its starboard wall at its front, facing forward to the glass -
## none where it would stand in the way down the room's middle into the cockpit (a body's breadth, either side of it).
static func _passenger(m: EmpireKit.Mesher, lay: Dictionary, w: float, ra: float, sill: float, blocks: Array) -> void:
	var x := w - 0.48
	if lay.has("seat") or x - 0.42 < PASS_CLEAR:
		return
	ShipInteriorLook._chair(m, Vector3(x, sill, ra + 1.0), 0.8)
	blocks.append([x - 0.42, ra + 0.6, x + 0.42, ra + 1.45])
	lay["seat"] = Vector3(x, sill, ra + 1.02)


## (A mesh) A hold (`name`: "Cargo hold", or a small ship's "Cabin") from `ra` to `rb` on the deck at `sill` (its
## slices' widths `hws`, ceilings `ceils` from `z0`; `lower` - the lower deck's, where the cargo hatch is): its container
## area forward, round the hatch (a tall hold's: under its high ceiling - TALL_MIN), its containers' places (_slots: in
## columns against its walls either side of the arm's aisle, stacked as high as the hatch and the ceiling let them - a
## bay painted out for each on the floor) and the boxes' racks aft, by its way in from the rest of the ship (the boxes
## carried by hand). No room for containers (or no hatch into it): boxes only. The containers themselves aren't in the
## mesh (CosmosNpcInterior draws as many as the ship's "hold_count" - the arm sets them down and takes them out) but in
## a preview (Morpheas: lay "preview"). Its plan noted in lay["holds"] ({room, slots, bays, levels, count, aisle, lane,
## racks} each).
static func _cargo_hold(m: EmpireKit.Mesher, lay: Dictionary, name: String, ra: float, rb: float, hws: Array, ceils: Array, z0: float, sill: float, blocks: Array, v: Dictionary, lower: bool) -> void:
	var C := ShipInteriorLook.CONTAINER
	var hc: Array = lay.get("hatch", []) if lower else []
	if not hc.is_empty() and (float(hc[1]) < ra or float(hc[0]) > rb):
		hc = []
	var plan := {"room": name, "slots": [], "bays": [], "levels": 0, "count": 0, "aisle": {}, "lane": [], "racks": []}
	# The boxes' area aft (by the way in), the containers' forward of it - a tall hold's: under its high ceiling.
	var box_len := clampf((rb - ra) * (1.0 - float(v["container_share"])), 1.6, 4.2)
	var zc_end := rb - box_len
	var tall := float((lay.get("up", {}) as Dictionary).get("tall_to", -INF))
	if tall > ra + C.x + 1.0 and tall < rb:
		zc_end = tall - 0.3
	if not hc.is_empty() and zc_end - ra >= C.x + 1.0:
		_slots(lay, plan, ra, zc_end, hws, ceils, z0, sill, hc, v)
	var slots: Array = plan["slots"]
	if slots.is_empty():
		zc_end = ra - 0.4   # (no containers: the room's all boxes)
	else:
		for bp: Vector3 in plan["bays"]:   # (their bays painted out on the floor; a preview's containers in them)
			ShipInteriorLook._bay(m, bp)
		if lay.get("preview", false):
			for k in int(plan["count"]):
				ShipInteriorLook.container(m, slots[k], PI * 0.5, (k * 3) % 4 == 1)
		var lane: Array = plan["lane"]
		var hz := (float(hc[0]) + float(hc[1])) * 0.5
		if float(lane[2]) - float(lane[0]) >= 1.4:   # (the way in from the hatch: chevrons to the aisle)
			for j in 3:
				var x := lerpf(float(lane[2]) - 0.5, float(lane[0]) + 0.5, (j + 0.5) / 3.0)
				for sz: float in [-1.0, 1.0]:
					m.boxat(Vector3(0.7, 0.014, 0.16), Vector3(x + 0.12, sill + 0.007, hz + sz * 0.3), EmpireKit.HAZARD, sz * 0.55)
		var ww := _w_min(hws, z0, zc_end, zc_end + 0.4)
		m.boxat(Vector3(ww * 2.0 - 0.4, 0.02, 0.12), Vector3(0, sill + 0.01, zc_end + 0.15), EmpireKit.HAZARD)   # (the line between the two areas)
	# The boxes' racks: along both walls of its aft end (clear of the hatch's way, the stairs, the lift), boxes on them.
	var cs := float(v["crate_size"])
	var red := int(v["red_crates"])
	var za := maxf(zc_end + 0.4, ra + 0.3)
	var zb := rb - 0.4
	var post_z := INF
	var post_w := 0.0
	for sx: float in [-1.0, 1.0]:
		var w := _w_min(hws, z0, za, zb)
		if w < 1.0 or zb - za < ShipInteriorLook.SHELF_PITCH * 2.0:
			continue
		var x := sx * (w - 0.02 - ShipInteriorLook.RACK_D * 0.5)
		var r0 := za
		var r1 := zb
		if sx > 0.0 and not hc.is_empty() and r0 < float(hc[1]) + 1.0 and r1 > float(hc[0]) - 1.0:
			r0 = maxf(r0, float(hc[1]) + 1.0)   # (none before the cargo hatch)
		while r1 - r0 >= ShipInteriorLook.SHELF_PITCH * 2.0 and not _clear_of(lay, sill, x - 0.4, r0, x + 0.4, r1):
			r1 -= 0.5
		if r1 - r0 < ShipInteriorLook.SHELF_PITCH * 2.0:
			continue
		var rk := [x - ShipInteriorLook.RACK_D * 0.5, r0, x + ShipInteriorLook.RACK_D * 0.5, r1, sx]
		ShipInteriorLook._box_rack(m, rk, sill)
		(plan["racks"] as Array).append(rk)
		blocks.append([rk[0], r0, rk[2], r1])
		var n := int((r1 - r0 - 0.1) / ShipInteriorLook.SHELF_PITCH)
		var shelves := 3 if _c_min(ceils, z0, r0, r1) - sill > 2.4 else 2
		for s in shelves:
			for j in n:
				if (j * 5 + s * 3 + int(sx)) % 7 >= 5:
					continue   # (a gap here and there)
				var bz := r0 + 0.05 + (j + 0.5) * (r1 - r0 - 0.1) / n
				var bs := ShipInteriorLook.BOX_SCALE * Vector3(cs, float(v["crate_height"]), cs)
				EmpireKit.crate(m, Vector3(x, sill + float(ShipInteriorLook.SHELF_Y[s]), bz), Vector3(1.2, 0.88, 1.3) * bs, red > 0 and (j + s) % red == 0, sin(j * 1.7) * 0.06)
		if sx < 0.0:
			post_z = (r0 + r1) * 0.5
			post_w = w
	if name == "Cargo hold" and post_z < INF and post_w >= 2.0:   # (a hand checking the stores: before the boxes' rack to port)
		_post(lay, "hold", Vector3(-(post_w - ShipInteriorLook.RACK_D - 0.5), sill, post_z), Vector3(-1, 0, 0), "console")
	if not lay.has("holds"):
		lay["holds"] = []
	(lay["holds"] as Array).append(plan)


## (A hold's `plan` - _cargo_hold) Its containers' places from `ra` to `zb` (the hatch `hc` - lay "hatch" - opening into
## that stretch): each a container's bottom middle, its length across the ship - in two columns against its walls, the
## arm's aisle between them (AISLE wide at the least, along the ship, clear floor to ceiling), or one to port with the
## aisle beside it to starboard where it's narrower - none narrower still. Each column's rows along the stretch as wide
## as that round the hatch; none in the way in from the hatch (the lane: from the starboard wall across to the aisle, the
## hatch's width - clear floor to ceiling), the stairs', the lift's, a post's. Stacked: level k where a container passes
## through the hatch that high (HATCH_PASS) and the arm carries it under the ceiling over its place (RIG). In the order
## they fill: the lowest level first, nearest the hatch first - a stack fills from the bottom, empties from the top.
## plan: slots, bays (the lowest level's: painted out), levels, count (the containers_filled share - a ship's own
## till the arm changes it: CosmosNpcInterior), aisle ({x, x0, x1, z0, z1, floor, ceiling - the lowest over the area
## and the lane, hatch_z, hatch_h, wall0, wall1 - the walls' x, port and starboard, the narrowest along it}), lane
## ([x0, z0, x1, z1]).
static func _slots(lay: Dictionary, plan: Dictionary, ra: float, zb: float, hws: Array, ceils: Array, z0: float, sill: float, hc: Array, v: Dictionary) -> void:
	var C := ShipInteriorLook.CONTAINER
	var wt := ShipInteriorLook.BAY_WALL
	var hz0 := float(hc[0])
	var hz1 := float(hc[1])
	var hh := float(hc[3]) - float(hc[2])
	if hz0 < ra + 0.3 or hz1 > zb or hh < HATCH_PASS:
		return
	var need2 := wt + C.z + SLOT_GAP + AISLE * 0.5   # (two columns and the aisle between: the half width they take)
	var need1 := (wt + C.z + SLOT_GAP + AISLE + 0.15) * 0.5   # (one, the aisle beside it - a little in from the wall)
	var wh := _w_min(hws, z0, hz0 - 0.5, hz1 + 0.5)
	var two := wh >= need2
	if not two and wh < need1:
		return
	var need := need2 if two else need1
	# (the stretch as wide as that, round the hatch)
	var n := hws.size()
	var i0 := clampi(int(floor((hz0 - z0) / SLICE)), 0, n - 1)
	var i1 := clampi(int(floor((hz1 - z0) / SLICE)), 0, n - 1)
	while i0 > 0 and float(hws[i0 - 1]) >= need and z0 + i0 * SLICE > ra + 0.01:
		i0 -= 1
	while i1 + 1 < n and float(hws[i1 + 1]) >= need and z0 + (i1 + 1) * SLICE < zb - 0.01:
		i1 += 1
	var a0 := maxf(z0 + i0 * SLICE + 0.15, ra + wt)   # (clear of the steps in the walls where the hull narrows)
	var a1 := minf(z0 + (i1 + 1) * SLICE - 0.15, zb)
	var wn := _w_min(hws, z0, a0, a1)
	var xs: Array = [wn - wt - C.z * 0.5, -(wn - wt - C.z * 0.5)] if two else [-(wn - wt - C.z * 0.5)]
	var x0 := -(wn - wt - C.z) + SLOT_GAP
	var x1 := (wn - wt - C.z) - SLOT_GAP if two else wn - 0.15
	var lane := [x1, hz0, _w_min(hws, z0, hz0, hz1), hz1]
	var posts: Array = lay.get("posts", [])
	var places: Array = []   # ([x, z, levels])
	var zc := a0 + C.x * 0.5
	var pitch := C.x + ShipInteriorLook.BAY_GAP
	while zc + C.x * 0.5 <= a1 + 0.001:
		for x: float in xs:
			var r := [x - C.z * 0.5, zc - C.x * 0.5, x + C.z * 0.5, zc + C.x * 0.5]
			if x > 0.0 and float(r[1]) < hz1 + SLOT_GAP and float(r[3]) > hz0 - SLOT_GAP:
				continue   # (the way in from the hatch: kept clear)
			if not _clear_of(lay, sill, r[0] - SLOT_GAP, r[1] - SLOT_GAP, r[2] + SLOT_GAP, r[3] + SLOT_GAP):
				continue
			if posts.any(func(q): return absf((q[1] as Vector3).y - sill) < 0.3 and Rect2(r[0] - 0.4, r[1] - 0.4, C.z + 0.8, C.x + 0.8).has_point(Vector2((q[1] as Vector3).x, (q[1] as Vector3).z))):
				continue
			var cs := _c_min(ceils, z0, float(r[1]) - SLOT_GAP, float(r[3]) + SLOT_GAP)
			var k := 0
			while k * LEVEL + HATCH_PASS <= hh + 0.001 and sill + k * LEVEL + C.y + RIG <= cs + 0.001:
				k += 1
			if k > 0:
				places.append([x, zc, k])
		zc += pitch
	if places.is_empty():
		return
	var hz := (hz0 + hz1) * 0.5
	places.sort_custom(func(p: Array, q: Array) -> bool:   # (nearest the hatch first; starboard first)
		var dp := absf(float(p[1]) - hz)
		var dq := absf(float(q[1]) - hz)
		return dp < dq - 0.01 or (absf(dp - dq) <= 0.01 and float(p[0]) > float(q[0])))
	var top := 0
	for p: Array in places:
		top = maxi(top, int(p[2]))
	var slots: Array = []
	for k in top:
		for p: Array in places:
			if int(p[2]) > k:
				slots.append(Vector3(float(p[0]), sill + k * LEVEL, float(p[1])))
	var za := minf(a0, hz0)
	var zz := maxf(a1, hz1)
	plan["slots"] = slots
	plan["bays"] = places.map(func(p: Array) -> Vector3: return Vector3(float(p[0]), sill, float(p[1])))
	plan["levels"] = top
	plan["count"] = clampi(roundi(float(v["containers_filled"]) * slots.size()), 0, slots.size())
	plan["lane"] = lane
	plan["aisle"] = {"x": (x0 + x1) * 0.5, "x0": x0, "x1": x1, "z0": za, "z1": zz, "floor": sill,
		"ceiling": minf(_c_min(ceils, z0, za, zz), _c_min(ceils, z0, hz0, hz1)), "hatch_z": hz, "hatch_h": hh, "wall0": -wn, "wall1": wn}


## A crew's station (where one of them works, rests or sleeps - ShipCrew): `kind` (helm, sensors, comms, engine, repair,
## hold, rest, bar, bed), standing (sitting, lying) at `at` facing `face`, its clip `clip`; `via` - the way in to it from
## the deck's middle (none: straight).
static func _post(lay: Dictionary, kind: String, at: Vector3, face: Vector3, clip: String, via := []) -> void:
	if not lay.has("posts"):
		lay["posts"] = []
	(lay["posts"] as Array).append([kind, at, face, clip] if via.is_empty() else [kind, at, face, clip, via])


## Clear of the stairs and the lift on the deck at `y` (their footprints, the ways onto them): the rectangle x `x0`..`x1`,
## z `z0`..`z1`.
static func _clear_of(lay: Dictionary, y: float, x0: float, z0: float, x1: float, z1: float) -> bool:
	var ds: Array = lay.get("decks", [])
	var r := Rect2(x0, z0, x1 - x0, z1 - z0)
	for d: Dictionary in ds:
		var st: Array = d["stair"]
		if absf(float(st[5]) - y) < 0.1 or absf(float(st[4]) - y) < 0.1:
			# (its footprint, and its landings either end - 0.7 m off it, where the crew step on and off: a body's breadth round them)
			if r.intersects(Rect2(float(st[0]) - 0.3, float(st[2]) - 1.25, float(st[1]) - float(st[0]) + 0.6, float(st[3]) - float(st[2]) + 2.5)):
				return false
	if not ds.is_empty():
		var lf: Array = ds[0]["lift"]
		if r.intersects(Rect2(float(lf[0]) - 1.1, float(lf[2]) - 0.3, float(lf[1]) - float(lf[0]) + 1.3, float(lf[3]) - float(lf[2]) + 0.6)):
			return false
	return true


## The narrowest of the slices (`hws` from `z0`) from `za` to `zb`.
static func _w_min(hws: Array, z0: float, za: float, zb: float) -> float:
	var n := hws.size()
	var w := INF
	for i in range(clampi(int((za - z0) / SLICE), 0, n - 1), clampi(int(ceil((zb - z0) / SLICE)), 1, n)):
		w = minf(w, float(hws[i]))
	return w


## The lowest of the ceilings (`ceils` from `z0`) from `za` to `zb`.
static func _c_min(ceils: Array, z0: float, za: float, zb: float) -> float:
	var n := ceils.size()
	var c := INF
	for i in range(clampi(int((za - z0) / SLICE), 0, n - 1), clampi(int(ceil((zb - z0) / SLICE)), 1, n)):
		c = minf(c, float(ceils[i]))
	return c


## The crew's quarters' aft end (`rb` the room's): on a deck over the lower one, forward of the lift and the stair.
static func _quarters_end(lay: Dictionary, rooms: Array, rb: float) -> float:
	for d: Dictionary in lay.get("decks", []):
		if rooms == d["rooms"]:
			return minf(rb, float(d["lift"][2]) - 0.1)
	return rb


## Where the lounge starts in the quarters `ra`..`rb` (a deck at `sill`): aft, lounge_length long at the least - from a
## little forward of the windows (the ship's lay "ports") where they're on that deck; the captain's cabin's room before it.
static func lounge_from(lay: Dictionary, sill: float, ra: float, rb: float, v: Dictionary) -> float:
	var zl := rb - float(v["lounge_length"])
	for p: Dictionary in lay.get("ports", []):
		if float(p["y0"]) > sill + 0.4 and float(p["y0"]) < sill + 1.6 and float(p["z1"]) > ra and float(p["z0"]) < rb:
			zl = minf(zl, float(p["z0"]) - 0.6)
	if rb - ra < CAP_MIN + LOUNGE_MIN:
		return ra + (rb - ra) * 0.5
	return clampf(zl, ra + CAP_MIN, rb - LOUNGE_MIN)


## The lounge's windows on the deck at `y` (its `rooms`, slices `hws` / `ceils` from `z0`), in ShipInteriorLook.window_bay's
## form - [z from, z to, y from, y to, x of the walls' inner face, x of the hull's skin] - where the ship's windows (lay
## "ports") open on its lounge; [] none.
static func lounge_window(lay: Dictionary, rooms: Array, hws: Array, ceils: Array, z0: float, y: float, v: Dictionary) -> Array:
	for r: Array in rooms:
		if str(r[0]) != "Crew quarters" and str(r[0]) != "Lounge":
			continue
		var rb := _quarters_end(lay, rooms, float(r[2]))
		var zl := lounge_from(lay, y, float(r[1]), rb, v) if str(r[0]) != "Lounge" else float(r[1])
		for p: Dictionary in lay.get("ports", []):
			if float(p["y0"]) < y + 0.4 or float(p["y0"]) > y + 1.6:
				continue
			var za := maxf(float(p["z0"]), zl + 0.3)
			var zb := minf(float(p["z1"]), rb - 0.3)
			if zb - za < 1.0:
				continue
			var y1 := minf(float(p["y1"]), _c_min(ceils, z0, za, zb) - 0.2)
			return [za, zb, float(p["y0"]), y1, _w_min(hws, z0, za, zb), float(p["x"])]
	return []


## (A mesh) The crew's quarters from `ra` to `rb` (a deck at `sill`): the lounge aft (lounge_from - its windows, its bar,
## its tables), the cabins forward of it either side of a corridor down the middle (_cabins).
static func _quarters(m: EmpireKit.Mesher, lay: Dictionary, ra: float, rb: float, hws: Array, ceils: Array, z0: float, sill: float, blocks: Array, v: Dictionary) -> void:
	if lay.has("bar"):   # (the lounge a deck of its own, furnished already: cabins only - the barman's bunk if it has its bar)
		_cabins(m, lay, ra, rb, hws, ceils, z0, sill, blocks, v, bool(lay["bar"]))
		return
	var zl := lounge_from(lay, sill, ra, rb, v)
	var bar := _lounge(m, lay, zl, rb, hws, z0, sill, blocks, v)
	_cabins(m, lay, ra, zl, hws, ceils, z0, sill, blocks, v, bar)


## (A mesh) The lounge from `za` to `zb` (a deck at `sill`): the bar along the starboard wall forward (its counter, the
## barman's place behind it, the shelves of bottles on the wall, stools before it), a sofa under the port windows, tables
## with a chair either end down the port side aft of it, a plant. True: the bar's there (room for it).
static func _lounge(m: EmpireKit.Mesher, lay: Dictionary, za: float, zb: float, hws: Array, z0: float, sill: float, blocks: Array, v: Dictionary) -> bool:
	if zb - za < 2.4:
		return false
	var w := _w_min(hws, z0, za, zb)
	var bar := false
	var bl := minf(zb - za - 1.6, 2.6)
	if w >= 2.5 and bl >= 1.4 and _clear_of(lay, sill, w - 2.3, za + 0.3, w, za + 0.5 + bl + 0.9):
		bar = true
		var b0 := za + 0.4
		var bz := b0 + bl * 0.5
		var cx := w - 1.25   # (the counter: its middle)
		m.boxat(Vector3(0.6, 1.02, bl), Vector3(cx, sill + 0.51, bz), EmpireKit.STEEL)
		m.boxat(Vector3(0.02, 0.8, bl - 0.1), Vector3(cx - 0.31, sill + 0.5, bz), EmpireKit.MAIN)   # (its front: a panel, a band)
		m.boxat(Vector3(0.025, 0.1, bl - 0.1), Vector3(cx - 0.315, sill + 0.78, bz), EmpireKit.ACCENT)
		m.boxat(Vector3(0.05, 0.04, bl - 0.2), Vector3(cx - 0.32, sill + 0.08, bz), EmpireKit.LAMP)   # (lit at its foot)
		m.boxat(Vector3(0.78, 0.06, bl + 0.1), Vector3(cx - 0.06, sill + 1.05, bz), EmpireKit.IRON)   # (its top)
		m.boxat(Vector3(0.1, 0.05, bl + 0.1), Vector3(cx - 0.4, sill + 1.06, bz), EmpireKit.LEATHER)   # (its rail)
		for k in 3:   # (glasses and a jug on it)
			var at := Vector3(cx - 0.15 + 0.12 * (k % 2), sill + 1.08, b0 + 0.4 + k * bl / 3.4)
			m.cyl(at, at + Vector3(0, 0.12 + 0.1 * float(k == 1), 0), 0.04 + 0.03 * float(k == 1), 0.035, EmpireKit.GOLD if k == 1 else EmpireKit.STEEL, 8)
		var kx := w - 0.27   # (the back counter against the wall, its tap; the shelves of bottles over it)
		m.boxat(Vector3(0.5, 0.95, bl), Vector3(kx, sill + 0.475, bz), EmpireKit.STEEL)
		m.boxat(Vector3(0.54, 0.05, bl + 0.04), Vector3(kx - 0.02, sill + 0.97, bz), EmpireKit.IRON)
		m.boxat(Vector3(0.02, 0.75, bl - 0.1), Vector3(kx - 0.26, sill + 0.45, bz), EmpireKit.MAIN)
		m.cyl(Vector3(kx - 0.1, sill + 0.99, bz), Vector3(kx - 0.1, sill + 1.3, bz), 0.035, 0.035, EmpireKit.GOLD, 8)
		for k in 2:
			var y := sill + 1.4 + k * 0.42
			m.boxat(Vector3(0.28, 0.04, bl), Vector3(kx + 0.11, y, bz), EmpireKit.STEEL)
			m.boxat(Vector3(0.03, 0.02, bl - 0.2), Vector3(kx - 0.01, y - 0.03, bz), EmpireKit.LAMP)
			for j in int((bl - 0.3) / 0.22):
				var at := Vector3(kx + 0.12, y + 0.02, b0 + 0.25 + j * 0.22)
				var tall := 0.22 + 0.08 * float((j + k) % 3)
				var zone: int = [EmpireKit.ACCENT, EmpireKit.GOLD, EmpireKit.LEAVES, EmpireKit.IRON][(j * 3 + k) % 4]
				m.cyl(at, at + Vector3(0, tall, 0), 0.05, 0.05, zone, 8)
				m.cyl(at + Vector3(0, tall, 0), at + Vector3(0, tall + 0.08, 0), 0.05, 0.018, zone, 8)
		blocks.append([cx - 0.35, b0 - 0.05, w, b0 + bl + 0.05])
		var bw := w - 0.68   # (the barman's place: behind it, in from its aft end)
		_post(lay, "bar", Vector3(bw, sill, bz), Vector3(-1, 0, 0), "console", [Vector3(0, sill, b0 + bl + 0.6), Vector3(bw, sill, b0 + bl + 0.6)])
		var sx := cx - 0.75   # (the stools before it)
		for k in int(bl / 0.85):
			var sz := b0 + 0.45 + k * 0.85
			ShipInteriorLook._stool(m, Vector3(sx, sill, sz))
			blocks.append([sx - 0.2, sz - 0.2, sx + 0.2, sz + 0.2])
			_post(lay, "rest", Vector3(sx, sill, sz), Vector3(1, 0, 0), "stool")
	var z := za + 0.4   # (down the port side: the sofa under the windows, then the tables)
	if w >= 3.2 and zb - za >= 4.4 and _clear_of(lay, sill, -w, z, -w + 1.0, z + 2.0):
		var at := Vector3(-w + 0.5, sill, z + 1.0)
		ShipInteriorLook._sofa(m, at, 2.0, 1.0)
		blocks.append([-w, z, -w + 0.95, z + 2.0])
		for sz in [-0.45, 0.45]:
			_post(lay, "rest", Vector3(-w + 0.55, sill, at.z + sz), Vector3(1, 0, 0), "sit")
		z += 2.3
	var tx := -maxf(w - (2.2 if w >= 3.2 else 1.1), 0.8)
	while z + 2.0 <= zb - 0.2:
		var tz := z + 1.0
		if _clear_of(lay, sill, tx - 0.6, z, tx + 0.6, z + 2.0):
			ShipInteriorLook._round_table(m, Vector3(tx, sill, tz), 0.42)
			blocks.append([tx - 0.45, tz - 0.45, tx + 0.45, tz + 0.45])
			for e in [-1.0, 1.0]:
				var c := Vector3(tx, sill, tz + e * 0.72)
				ShipInteriorLook._side_chair(m, c, Vector3(0, 0, -e))
				blocks.append([tx - 0.25, c.z - 0.25, tx + 0.25, c.z + 0.25])
				_post(lay, "rest", c, Vector3(0, 0, -e), "sit")
		z += 2.2
	if bar and _clear_of(lay, sill, w - 0.9, zb - 1.0, w, zb):   # (a plant in the aft corner by the bar)
		ShipInteriorLook._plant(m, Vector3(w - 0.45, sill, zb - 0.5), 0.8)
	return bar


## (A mesh) The cabins from `za` to `zb` (a deck at `sill`), either side of a corridor (HALL) down the middle, each a door
## off it near its aft end: the captain's first to port, the largest (captain_cabin long: a wide bed, a desk, a galley);
## the crew's after it to port and from the front to starboard - bunk_pitch long, a bunk each along the hull (two-high
## where the crew - CREW by its decks, the barman's besides - outnumber them), a locker by the door, a lamp (each in lay
## "cabins": [kind - captain / crew, x0, z0, x1, z1, deck]). Their walls in
## `blocks` (you - and the camera, through CosmosNpcInterior.confine - on your side of them);
## a bed post each bunk (ShipCrew: a crewman off his watch asleep on it).
static func _cabins(m: EmpireKit.Mesher, lay: Dictionary, za: float, zb: float, hws: Array, ceils: Array, z0: float, sill: float, blocks: Array, v: Dictionary, bar: bool) -> void:
	if zb - za < CAP_MIN - 0.01:
		return
	var cl := float(v["bunk_pitch"])
	var cap := minf(maxf((zb - za) * 0.4, CAP_MIN), float(v["captain_cabin"]))
	var cz := za   # (the captain's: as far forward as the hull's wide enough for it beside the corridor)
	while cz + cap <= zb + 0.01 and _w_min(hws, z0, cz, cz + cap) - HALL < 1.6:
		cz += 0.5
	if cz + cap > zb + 0.01:
		cz = za
	var slots: Array = []   # ([side, from, to])
	var zs := za
	while zs + cl <= zb + 0.01:
		slots.append([1.0, zs, zs + cl])
		zs += cl
	zs = za
	while zs + cl <= cz + 0.01:   # (to port: forward of the captain's, then aft of it)
		slots.append([-1.0, zs, zs + cl])
		zs += cl
	zs = cz + cap
	while zs + cl <= zb + 0.01:
		slots.append([-1.0, zs, zs + cl])
		zs += cl
	slots = slots.filter(func(sl: Array) -> bool: return _w_min(hws, z0, sl[1], sl[2]) - HALL >= 1.3 and _clear_of(lay, sill, minf(0.0, float(sl[0]) * 9.0), float(sl[1]), maxf(0.0, float(sl[0]) * 9.0), float(sl[2])))
	slots.sort_custom(func(a: Array, b: Array) -> bool: return float(a[1]) < float(b[1]) or (float(a[1]) == float(b[1]) and float(a[0]) > float(b[0])))
	var decks := 1 + (lay.get("decks", []) as Array).size()
	var want: int = CREW[clampi(decks, 0, CREW.size() - 1)] + (1 if bar else 0)
	var tiers := 2 if slots.size() < want and int(v["bunk_tiers"]) >= 2 else 1
	slots = slots.slice(0, want if tiers == 1 else (want + 1) / 2)   # (as many as the crew need - forward first)
	var done := {}   # (the walls across built already: side * 1000 + z)
	var wc := _w_min(hws, z0, cz, cz + cap)
	if wc - HALL >= 1.6 and _clear_of(lay, sill, -9.0, cz, 0.0, cz + cap):
		_cabin_walls(m, lay, -1.0, cz, cz + cap, hws, ceils, z0, sill, blocks, v, done)
		_captain(m, cz, cz + cap, wc, sill, blocks)
		(lay["cabins"] as Array).append(["captain", -wc, cz, -HALL, cz + cap, int(lay.get("level", 0))])
	var beds := 0
	var end := cz + cap
	for sl: Array in slots:
		var side: float = sl[0]
		var ca: float = sl[1]
		var cb: float = sl[2]
		_cabin_walls(m, lay, side, ca, cb, hws, ceils, z0, sill, blocks, v, done)
		var w := _w_min(hws, z0, ca, cb)
		var hd := _c_min(ceils, z0, ca, cb) - sill
		var two: Array = []
		if tiers == 2 and beds + 1 < want and hd >= 2.1:
			two = [0.45, 1.5] if hd >= 2.45 else [0.3, 1.2]   # (the upper: under a low ceiling, both lower)
		beds += _bunk(m, lay, side, ca, cb, w, sill, blocks, v, two)
		(lay["cabins"] as Array).append(["crew", minf(side * HALL, side * w), ca, maxf(side * HALL, side * w), cb, int(lay.get("level", 0))])
		end = maxf(end, cb)
	_stores(m, lay, end + 0.3, zb - 0.3, hws, z0, sill, blocks, v)


## (A mesh) The quarters' stores from `za` to `zb` (between the cabins and the lounge, on a long deck): crates along both
## walls, lockers by them.
static func _stores(m: EmpireKit.Mesher, lay: Dictionary, za: float, zb: float, hws: Array, z0: float, sill: float, blocks: Array, v: Dictionary) -> void:
	var cs := float(v["crate_size"])
	var z := za + 0.7
	var k := 0
	while z < zb - 0.7:
		var w := _w_min(hws, z0, z - 0.7, z + 0.7)
		if w >= 2.0 and _clear_of(lay, sill, -w, z - 0.7, w, z + 0.7):
			for sx in [-1.0, 1.0]:
				var x: float = sx * (w - float(v["crate_inset"]))
				var h := (1.0 + 0.15 * float((k + int(sx)) % 3)) * float(v["crate_height"])
				EmpireKit.crate(m, Vector3(x, sill, z), Vector3(1.1 * cs, h, 1.2 * cs), int(v["red_crates"]) > 0 and (k + int(sx)) % int(v["red_crates"]) == 0)
				blocks.append([x - 0.6 * cs, z - 0.65 * cs, x + 0.6 * cs, z + 0.65 * cs])
		z += float(v["crate_pitch"]) * 1.6
		k += 1


## (A mesh) A cabin's walls (`side` -1 port, 1 starboard; from `ca` to `cb`): along the corridor (HALL) but for its door
## near its aft end (a lintel over it, a steel frame round it), across at its ends out to the hull's wall (`done`: those
## built already - a wall between two cabins once).
static func _cabin_walls(m: EmpireKit.Mesher, lay: Dictionary, side: float, ca: float, cb: float, hws: Array, ceils: Array, z0: float, sill: float, blocks: Array, v: Dictionary, done: Dictionary) -> void:
	var wt := float(v["wall_thickness"])
	var dt := float(v["deck_thickness"])
	var n := hws.size()
	var dz := cb - 0.25 - CABIN_DOOR   # (the door's middle)
	var hx := side * (HALL + wt * 0.5)
	var e: Array = [[ca, dz - CABIN_DOOR], [dz + CABIN_DOOR, cb]]
	for seg: Array in e:   # (along the corridor: slice by slice, up into each one's ceiling)
		var a: float = seg[0]
		while a < float(seg[1]) - 0.005:
			var i := clampi(int(floor((a - z0) / SLICE + 0.001)), 0, n - 1)
			var b := minf(float(seg[1]), z0 + (i + 1) * SLICE)
			if b <= a + 0.005:
				b = float(seg[1])
			var c: float = ceils[i]
			m.boxat(Vector3(wt, c - sill + dt * 0.5, b - a), Vector3(hx, sill + (c - sill + dt * 0.5) * 0.5, (a + b) * 0.5), EmpireKit.MAIN)
			a = b
		blocks.append([HALL if side > 0.0 else -HALL - wt, seg[0], HALL + wt if side > 0.0 else -HALL, seg[1]])
	var cd: float = ceils[clampi(int((dz - z0) / SLICE), 0, n - 1)]
	m.boxat(Vector3(wt, cd - sill - CABIN_DOOR_H + dt * 0.5, CABIN_DOOR * 2.0 + 0.02), Vector3(hx, (sill + CABIN_DOOR_H + cd + dt * 0.5) * 0.5, dz), EmpireKit.MAIN)   # (its lintel)
	for ez in [dz - CABIN_DOOR, dz + CABIN_DOOR]:   # (its frame: steel posts proud of the wall either side, a head)
		m.boxat(Vector3(wt + 0.06, CABIN_DOOR_H, 0.08), Vector3(hx, sill + CABIN_DOOR_H * 0.5, ez), EmpireKit.STEEL)
	m.boxat(Vector3(wt + 0.06, 0.08, CABIN_DOOR * 2.0 + 0.08), Vector3(hx, sill + CABIN_DOOR_H + 0.04, dz), EmpireKit.STEEL)
	m.boxat(Vector3(0.03, 0.12, 0.12), Vector3(hx - side * (wt * 0.5 + 0.02), sill + 1.75, dz - CABIN_DOOR - 0.2), EmpireKit.LAMP)   # (a lit plate beside it)
	for z: float in [ca, cb]:   # (across at its ends, out into the hull's wall)
		var key := snappedi(side * 1000.0 + z * 10.0, 1)
		if done.has(key):
			continue
		done[key] = true
		var i := clampi(int((z - z0) / SLICE), 0, n - 1)
		var w: float = minf(float(hws[i]), float(hws[clampi(int((z - 0.01 - z0) / SLICE), 0, n - 1)]))
		var c: float = minf(float(ceils[i]), float(ceils[clampi(int((z - 0.01 - z0) / SLICE), 0, n - 1)]))
		var x0 := HALL + wt * 0.5
		var x1 := w + wt * 0.5
		m.boxat(Vector3(x1 - x0, c - sill + dt * 0.5, wt), Vector3(side * (x0 + x1) * 0.5, sill + (c - sill + dt * 0.5) * 0.5, z), EmpireKit.MAIN)
		blocks.append([minf(side * x0, side * x1), z - wt * 0.5, maxf(side * x0, side * x1), z + wt * 0.5])


## (A mesh) A crewman's bunk in his cabin (`side`; `ca`..`cb`, the hull's wall at `w`): along the hull, its head forward
## (a headboard, the pillow, a blanket) - two-high (`two`: a ladder, the upper's rail); a locker by the door where there's
## room, a lamp at its head, a mat. Its bed posts (ShipCrew: a crewman asleep on it - in by the door, beside it); how
## many beds.
static func _bunk(m: EmpireKit.Mesher, lay: Dictionary, side: float, ca: float, cb: float, w: float, sill: float, blocks: Array, v: Dictionary, two: Array) -> int:
	var bl := float(v["bunk_length"])
	var bw := float(v["bunk_width"])
	var x := side * (w - 0.05 - bw * 0.5)
	var b0 := ca + 0.12
	var bz := b0 + bl * 0.5
	var tiers: Array = [0.45] if two.is_empty() else two
	for t: float in tiers:
		m.boxat(Vector3(bw, 0.3, bl), Vector3(x, sill + t, bz), EmpireKit.STEEL)
		m.boxat(Vector3(bw - 0.06, 0.14, bl - 0.1), Vector3(x, sill + t + 0.22, bz), EmpireKit.LEATHER)
		m.boxat(Vector3(bw - 0.02, 0.05, bl * 0.55), Vector3(x, sill + t + 0.315, bz + bl * 0.18), EmpireKit.CLOTH)   # (the blanket)
		if int(v["bunk_pillows"]) == 0:
			m.boxat(Vector3(0.5, 0.12, 0.36), Vector3(x, sill + t + 0.35, b0 + 0.3), EmpireKit.CLOTH)
		m.boxat(Vector3(0.08, 0.16, 0.16), Vector3(x - side * (bw * 0.5 - 0.1), sill + t + 0.75, b0 + 0.12), EmpireKit.LAMP)   # (a lamp at its head)
	var top: float = tiers.back()
	m.boxat(Vector3(bw, top + 0.45, 0.08), Vector3(x, sill + (top + 0.45) * 0.5, b0 + 0.02), EmpireKit.STEEL)   # (its headboard)
	if tiers.size() > 1:
		m.boxat(Vector3(0.04, 0.18, bl - 0.4), Vector3(x - side * (bw * 0.5 - 0.02), sill + top + 0.32, bz + 0.1), EmpireKit.ACCENT)   # (the upper's rail)
		for k in 2:   # (its ladder at the foot)
			m.boxat(Vector3(0.04, top - 0.1, 0.04), Vector3(x - side * (bw * 0.5 + 0.02), sill + (top - 0.1) * 0.5 + 0.1, b0 + bl - 0.15 - k * 0.4), EmpireKit.STEEL)
		for k in 3:
			m.boxat(Vector3(0.04, 0.04, 0.44), Vector3(x - side * (bw * 0.5 + 0.02), sill + 0.3 + (k + 1) * (top - 0.2) / 4.0, b0 + bl - 0.35), EmpireKit.STEEL)
	blocks.append([minf(x - bw * 0.5, x + bw * 0.5), b0, maxf(x - bw * 0.5, x + bw * 0.5), b0 + bl])
	var inner := absf(x) - bw * 0.5   # (the floor beside it: out to the corridor's wall)
	if inner - HALL >= 1.35:   # (a locker by the corridor's wall, forward)
		var lx := side * (HALL + 0.12 + 0.3)
		m.boxat(Vector3(0.58, 1.9, 0.55), Vector3(lx, sill + 0.95, ca + 0.4), EmpireKit.STEEL)
		m.boxat(Vector3(0.54, 1.7, 0.02), Vector3(lx, sill + 0.95, ca + 0.685), EmpireKit.MAIN)
		m.boxat(Vector3(0.54, 0.08, 0.025), Vector3(lx, sill + 1.5, ca + 0.69), EmpireKit.ACCENT)
		blocks.append([minf(lx - 0.3, lx + 0.3), ca, maxf(lx - 0.3, lx + 0.3), ca + 0.7])
	m.panel(Vector3(side * (inner - 0.35), sill + 0.012, bz), Vector3(0.3, 0, 0), Vector3(0, 0, 0.6), EmpireKit.CLOTH, Vector3.UP, 1.0)   # (a mat)
	var dz := cb - 0.25 - CABIN_DOOR
	var fx := side * maxf(inner - 0.35, HALL + 0.4)
	for t: float in tiers:
		_post(lay, "bed", Vector3(x, sill + t + 0.29, b0 + 0.3 + 0.85), Vector3(0, 0, 1), "sleep", [Vector3(0, sill, dz), Vector3(side * (HALL + 0.4), sill, dz), Vector3(fx, sill, bz + 0.2)])
	return tiers.size()


## (A mesh) The captain's cabin (port, `ca`..`cb`, the hull's wall at `w`): the widest bed along the hull (a headboard,
## pillows, a cover, lamps either side), a desk with its chair and shelves over it, a galley (its counter, a stove, a basin,
## cupboards over it), a rug.
static func _captain(m: EmpireKit.Mesher, ca: float, cb: float, w: float, sill: float, blocks: Array) -> void:
	var bw := minf(1.6, w - HALL - 0.9)   # (the bed: as wide as leaves a way beside it)
	var bx := -(w - 0.05 - bw * 0.5)
	var b0 := ca + 0.12
	var bz := b0 + 1.08
	m.boxat(Vector3(bw, 0.4, 2.15), Vector3(bx, sill + 0.2, bz), EmpireKit.STEEL)
	m.boxat(Vector3(bw - 0.08, 0.18, 2.05), Vector3(bx, sill + 0.49, bz), EmpireKit.LEATHER)
	m.boxat(Vector3(bw - 0.02, 0.05, 1.3), Vector3(bx, sill + 0.6, bz + 0.38), EmpireKit.ACCENT)   # (its cover)
	for k in 2:
		m.boxat(Vector3(bw * 0.4, 0.13, 0.34), Vector3(bx + (k - 0.5) * bw * 0.48, sill + 0.645, b0 + 0.32), EmpireKit.CLOTH)
	m.boxat(Vector3(bw + 0.1, 1.15, 0.1), Vector3(bx, sill + 0.575, b0 + 0.0), EmpireKit.STEEL)   # (the headboard)
	m.boxat(Vector3(bw + 0.12, 0.07, 0.12), Vector3(bx, sill + 1.15, b0 + 0.0), EmpireKit.GOLD)
	m.boxat(Vector3(0.12, 0.1, 0.12), Vector3(bx + bw * 0.5 + 0.25, sill + 0.65, b0 + 0.2), EmpireKit.LAMP)   # (a lamp on a stand by it)
	m.boxat(Vector3(0.4, 0.6, 0.4), Vector3(bx + bw * 0.5 + 0.25, sill + 0.3, b0 + 0.2), EmpireKit.STEEL)
	blocks.append([bx - bw * 0.5, b0 - 0.05, bx + bw * 0.5 + 0.45, b0 + 2.2])
	# Aft of the bed along the hull: the desk (its chair, shelves over it), then the galley - or the galley along the
	# corridor's wall forward where the cabin's deep enough.
	var z := b0 + 2.35
	var deep := w - HALL >= 3.3
	var dz := cb - 0.25 - CABIN_DOOR
	if cb - z >= 1.3:
		var dx := -(w - 0.35)
		var zc := z + 0.6
		m.boxat(Vector3(0.6, 0.05, 1.2), Vector3(dx, sill + 0.76, zc), EmpireKit.IRON)   # (the desk)
		m.boxat(Vector3(0.56, 0.72, 0.05), Vector3(dx, sill + 0.37, zc - 0.55), EmpireKit.STEEL)
		m.boxat(Vector3(0.56, 0.72, 0.4), Vector3(dx, sill + 0.37, zc + 0.37), EmpireKit.STEEL)   # (its drawers)
		m.boxat(Vector3(0.02, 0.05, 0.3), Vector3(dx + 0.29, sill + 0.55, zc + 0.37), EmpireKit.GOLD)
		m.boxat(Vector3(0.3, 0.2, 0.25), Vector3(dx, sill + 0.89, zc - 0.25), EmpireKit.STEEL)   # (a lamp, papers)
		m.boxat(Vector3(0.12, 0.06, 0.12), Vector3(dx + 0.05, sill + 1.02, zc - 0.25), EmpireKit.LAMP)
		m.boxat(Vector3(0.24, 0.02, 0.32), Vector3(dx + 0.05, sill + 0.79, zc + 0.15), EmpireKit.CLOTH)
		for k in 2:   # (the shelves over it, books on them)
			var y := sill + 1.35 + k * 0.4
			m.boxat(Vector3(0.28, 0.04, 1.2), Vector3(-(w - 0.14), y, zc), EmpireKit.STEEL)
			for j in 5:
				m.boxat(Vector3(0.2, 0.22 + 0.04 * float((j + k) % 3), 0.07), Vector3(-(w - 0.15), y + 0.14, zc - 0.45 + j * 0.2), [EmpireKit.ACCENT, EmpireKit.LEATHER, EmpireKit.MAIN, EmpireKit.GOLD][(j + k) % 4])
		ShipInteriorLook._side_chair(m, Vector3(dx + 0.75, sill, zc), Vector3(-1, 0, 0))
		blocks.append([-w, z, dx + 0.3, z + 1.2])
		z += 1.4
	var gz := z   # (the galley: along the hull aft of the desk, else along the corridor's wall forward of the door)
	var gx := -(w - 0.32)
	var gn := Vector3(1, 0, 0)
	var gl := minf(cb - z - 0.15, 1.6)
	if deep or gl < 1.2:
		gz = b0 + 0.1
		gx = -(HALL + 0.12 + 0.32)
		gn = Vector3(-1, 0, 0)
		gl = minf(dz - CABIN_DOOR - 0.3 - gz, 1.8)
	if gl >= 1.0:
		var gm := gz + gl * 0.5
		m.boxat(Vector3(0.6, 0.88, gl), Vector3(gx, sill + 0.44, gm), EmpireKit.STEEL)   # (the counter, its cupboards' doors)
		m.boxat(Vector3(0.64, 0.05, gl + 0.04), Vector3(gx + gn.x * 0.02, sill + 0.905, gm), EmpireKit.IRON)
		m.boxat(Vector3(0.02, 0.7, gl - 0.1), Vector3(gx + gn.x * 0.31, sill + 0.44, gm), EmpireKit.MAIN)
		for k in 2:   # (the stove: two rings, glowing)
			m.cyl(Vector3(gx, sill + 0.93, gz + 0.3 + k * 0.32), Vector3(gx, sill + 0.945, gz + 0.3 + k * 0.32), 0.11, 0.11, EmpireKit.IRON, 12)
		m.tone = EmpireKit.LAMP_RED
		for k in 2:
			m.cyl(Vector3(gx, sill + 0.945, gz + 0.3 + k * 0.32), Vector3(gx, sill + 0.95, gz + 0.3 + k * 0.32), 0.08, 0.08, EmpireKit.LAMP, 12, false)
		m.tone = 0.0
		m.boxat(Vector3(0.34, 0.02, 0.4), Vector3(gx, sill + 0.935, gz + gl - 0.35), EmpireKit.STEEL)   # (its basin)
		m.cyl(Vector3(gx - gn.x * 0.2, sill + 0.93, gz + gl - 0.35), Vector3(gx - gn.x * 0.2, sill + 1.2, gz + gl - 0.35), 0.02, 0.02, EmpireKit.GOLD, 6)
		m.boxat(Vector3(0.36, 0.6, gl), Vector3(gx - gn.x * 0.12, sill + 1.75, gm), EmpireKit.STEEL)   # (the cupboards over it)
		m.boxat(Vector3(0.02, 0.5, gl - 0.1), Vector3(gx + gn.x * 0.07, sill + 1.75, gm), EmpireKit.MAIN)
		blocks.append([minf(gx - 0.3, gx + 0.3), gz, maxf(gx - 0.3, gx + 0.3), gz + gl])
	m.panel(Vector3(-(HALL + (w - HALL) * 0.5), sill + 0.012, (ca + cb) * 0.5 + 0.4), Vector3(0.6, 0, 0), Vector3(0, 0, 0.8), EmpireKit.CLOTH, Vector3.UP, 1.0)   # (a rug)


## (A mesh) The workshop from `ra` to `rb` (a deck at `sill`): workbenches along the starboard wall (vices, tools, a lamp
## over them), the ship's systems' panels along the port one - one open, its wiring out, its pipes - where the crew mend
## things.
static func _workshop(m: EmpireKit.Mesher, lay: Dictionary, ra: float, rb: float, hws: Array, z0: float, sill: float, blocks: Array) -> void:
	var n := hws.size()
	var z := ra + 0.5
	var k := 0
	while z + 2.4 < rb - 0.3:
		var w := minf(float(hws[clampi(int((z - z0) / SLICE), 0, n - 1)]), float(hws[clampi(int((z + 2.4 - z0) / SLICE), 0, n - 1)]))
		if w < 1.9 or not _clear_of(lay, sill, -w, z, w, z + 2.4):
			z += 1.0
			continue
		var zm := z + 1.2
		var bx := w - 0.4
		m.boxat(Vector3(0.75, 0.9, 2.2), Vector3(bx, sill + 0.45, zm), EmpireKit.STEEL)   # (the bench)
		m.boxat(Vector3(0.8, 0.06, 2.3), Vector3(bx, sill + 0.93, zm), EmpireKit.IRON)
		m.boxat(Vector3(0.18, 0.16, 0.22), Vector3(bx - 0.15, sill + 1.04, zm - 0.6), EmpireKit.ACCENT)   # (a vice)
		m.boxat(Vector3(0.3, 0.05, 0.5), Vector3(bx, sill + 0.985, zm + 0.3), EmpireKit.LEATHER)   # (a tool roll)
		m.boxat(Vector3(0.04, 0.9, 2.0), Vector3(w - 0.03, sill + 1.6, zm), EmpireKit.IRON)   # (a tool board over it, its tools)
		for j in 5:
			m.boxat(Vector3(0.03, 0.22 + 0.06 * (j % 3), 0.05), Vector3(w - 0.07, sill + 1.6, zm - 0.7 + j * 0.35), EmpireKit.STEEL if j % 2 == 0 else EmpireKit.ACCENT)
		m.boxat(Vector3(0.3, 0.04, 1.6), Vector3(bx, sill + 2.15, zm), EmpireKit.LAMP)
		blocks.append([bx - 0.4, z, w, z + 2.4])
		_post(lay, "repair", Vector3(bx - 0.75, sill, zm), Vector3(1, 0, 0), "console")
		# (across the way: the ship's systems' panel, open)
		var px := -w
		m.boxat(Vector3(0.12, 1.8, 1.6), Vector3(px + 0.06, sill + 1.1, zm), EmpireKit.STEEL)
		m.boxat(Vector3(0.04, 1.3, 1.1), Vector3(px + 0.14, sill + 1.15, zm), EmpireKit.IRON)
		for j in 4:   # (its wiring, its pipes)
			m.cyl(Vector3(px + 0.18, sill + 0.4, zm - 0.45 + j * 0.3), Vector3(px + 0.18, sill + 1.75, zm - 0.45 + j * 0.3), 0.025, 0.025, [EmpireKit.ACCENT, EmpireKit.LAMP, EmpireKit.GOLD, EmpireKit.STEEL][j], 6)
		m.boxat(Vector3(0.6, 1.2, 0.05), Vector3(px + 0.45, sill + 1.1, zm + 0.85), EmpireKit.MAIN)   # (its cover, swung open)
		m.tone = EmpireKit.LAMP_RED
		m.boxat(Vector3(0.03, 0.08, 0.08), Vector3(px + 0.2, sill + 1.85, zm - 0.6), EmpireKit.LAMP)
		m.tone = 0.0
		blocks.append([px, zm - 0.8, px + 0.25, zm + 0.9])
		if k % 2 == 0:
			_post(lay, "repair", Vector3(px + 0.75, sill, zm), Vector3(-1, 0, 0), "console")
		z += 2.9
		k += 1


## The boarding bay (the airlock at the door) from `ra` to `rb`: hazard lines at both thresholds, a warning
## light over each door, the inner door's controls, handrails; with room, suit lockers along one wall and
## a bench along the other.
static func _bay(m: EmpireKit.Mesher, lay: Dictionary, ra: float, rb: float, sill: float, rhw: float, v := {}) -> void:
	v = values(v)
	var hws: Array = lay["hws"]
	var ceils: Array = lay["ceils"]
	var z0: float = lay["z0"]
	var blocks: Array = lay["blocks"]
	var n := hws.size()
	var tunnel: float = lay["tunnel"]
	var zb := minf(rb, tunnel)   # (its roomy part: not the passage through the tail)
	var w := INF
	var c := INF
	for i in range(clampi(int((ra - z0) / SLICE), 0, n - 1), clampi(int(ceil((zb - z0) / SLICE)), 1, n)):
		w = minf(w, float(hws[i]))
		c = minf(c, float(ceils[i]))
	for z in [ra + 0.3, rb - 0.32]:   # (the thresholds; the lights over the doors: red, flashing)
		m.boxat(Vector3(minf(w, rhw + 0.6) * 2.0, 0.02, float(v["hazard_width"])), Vector3(0, sill + 0.011, z), EmpireKit.HAZARD)
	var wl := float(v["warning_lights"])
	if wl > 0.0:
		m.tone = EmpireKit.LAMP_RED
		for z in [ra + 0.14, rb - 0.2]:
			ShipKit._box_col(m, Vector3(0.5, 0.1, 0.1) * wl, Transform3D(Basis.IDENTITY, Vector3(0, minf(sill + float(v["inner_door_height"]), c) + 0.02, z)), m._c(EmpireKit.LAMP, 0.5))
		m.tone = 0.0
	# (the inner door's controls: a panel beside it, lit)
	var px := minf(float(v["inner_door_width"]) + 0.35, w - 0.12)
	m.boxat(Vector3(0.3, 0.42, 0.06), Vector3(px, sill + 1.3, ra + 0.1), EmpireKit.IRON)
	m.panel(Vector3(px, sill + 1.34, ra + 0.135), Vector3(-0.11, 0, 0), Vector3(0, -0.12, 0), EmpireKit.SCREEN, Vector3(0, 0, 1), EmpireKit.scr(EmpireKit.SCR.RADAR))
	m.tone = EmpireKit.LAMP_GREEN
	m.boxat(Vector3(0.06, 0.06, 0.03), Vector3(px, sill + 1.14, ra + 0.14), EmpireKit.LAMP)
	m.tone = 0.0
	var len := zb - ra
	if len < 1.6:
		return
	var rh := float(v["handrail_height"])
	for sx in [-1.0, 1.0]:   # (handrails along both walls)
		m.cyl(Vector3(sx * (w - 0.09), sill + rh, ra + 0.5), Vector3(sx * (w - 0.09), sill + rh, zb - 0.4), 0.025, 0.025, EmpireKit.STEEL, 6)
		for z in [ra + 0.5, zb - 0.4]:
			m.cyl(Vector3(sx * (w - 0.09), sill + rh, z), Vector3(sx * w, sill + rh, z), 0.02, 0.02, EmpireKit.STEEL, 6)
	if w < rhw + 0.75:
		return   # (no room beside the way through for more)
	# Suit lockers along the left wall: tall steel doors, a band of the accent, a light each; helmets on the shelf over them.
	var lp := float(v["locker_pitch"])
	var lh := float(v["locker_height"])
	var dp := lp - 0.62   # (each wider or narrower)
	var up := lh - 1.9    # (taller or shorter)
	var k := int((len - 0.8) / lp)
	for i in k:
		var z := ra + 0.55 + (i + 0.5) * lp
		var x := -(w - 0.24)
		m.boxat(Vector3(0.46, lh, 0.58 + dp), Vector3(x, sill + lh * 0.5, z), EmpireKit.STEEL)
		m.boxat(Vector3(0.02, 1.7 + up, 0.5 + dp), Vector3(x + 0.235, sill + lh * 0.5, z), EmpireKit.MAIN)
		m.boxat(Vector3(0.025, 0.12, 0.5 + dp), Vector3(x + 0.24, sill + 1.45 + up, z), EmpireKit.ACCENT)
		m.boxat(Vector3(0.03, 0.2, 0.04), Vector3(x + 0.25, sill + 1.0, z + 0.18), EmpireKit.IRON)
		m.tone = EmpireKit.LAMP_GREEN if i % 3 != 1 else EmpireKit.LAMP_RED
		m.boxat(Vector3(0.02, 0.04, 0.04), Vector3(x + 0.25, sill + 1.7 + up, z - 0.18), EmpireKit.LAMP)
		m.tone = 0.0
		if c - sill > 2.5 + up and int(v["helmets"]) == 0:
			ShipKit.dome(m, Vector3(x, sill + 1.92 + up, z), 0.17, EmpireKit.LEATHER if i % 2 == 0 else EmpireKit.STEEL, Vector3.UP, 1.0, 8)
	if k > 0:
		blocks.append([-w, ra + 0.5, -(w - 0.5), ra + 0.6 + k * lp])
	# A bench along the right wall, its cushion; packs under it.
	if w >= rhw + 1.05:
		var bl := minf(len - 1.0, float(v["bench_length"]))
		var bz := ra + 0.6 + bl * 0.5
		var bx := w - 0.26
		m.boxat(Vector3(0.44, 0.08, bl), Vector3(bx, sill + 0.44, bz), EmpireKit.STEEL)
		m.boxat(Vector3(0.4, 0.08, bl - 0.06), Vector3(bx, sill + 0.51, bz), EmpireKit.LEATHER)
		for e in [-1.0, 1.0]:
			m.boxat(Vector3(0.4, 0.42, 0.06), Vector3(bx, sill + 0.21, bz + e * (bl * 0.5 - 0.08)), EmpireKit.STEEL)
		m.boxat(Vector3(0.3, 0.26, 0.42), Vector3(bx, sill + 0.13, bz - bl * 0.2), EmpireKit.CLOTH)
		m.boxat(Vector3(0.3, 0.22, 0.36), Vector3(bx, sill + 0.11, bz + bl * 0.22), EmpireKit.LEATHER)
		blocks.append([w - 0.5, bz - bl * 0.5, w, bz + bl * 0.5])


## One leaf of the inner door (half the doorway wide, `ht` high; its inner edge at x 0, along +x): steel, a
## band of the accent, a small window, a handle.
static func _leaf_mesh(ht: float, w := DOOR_HW) -> ArrayMesh:
	return SEC.cached("til_leaf|%s" % [[ht, w]], func() -> Mesh: return _leaf_mesh_made(ht, w)) as ArrayMesh


static func _leaf_mesh_made(ht: float, w := DOOR_HW) -> ArrayMesh:
	var m := SEC.mesher("leaf")
	m.boxat(Vector3(w, ht, 0.07), Vector3(w * 0.5, ht * 0.5, 0), EmpireKit.STEEL)
	for sz in [-1.0, 1.0]:
		m.boxat(Vector3(w - 0.1, ht * 0.14, 0.012), Vector3(w * 0.5, ht * 0.32, sz * 0.04), EmpireKit.ACCENT)
		m.boxat(Vector3(w * 0.5, ht * 0.16, 0.012), Vector3(w * 0.42, ht * 0.68, sz * 0.04), EmpireKit.LAMP)
		m.boxat(Vector3(0.05, 0.3, 0.05), Vector3(0.1, ht * 0.5, sz * 0.05), EmpireKit.IRON)
	m.boxat(Vector3(0.03, ht, 0.09), Vector3(0.015, ht * 0.5, 0), EmpireKit.HAZARD)
	return m.commit()


## A wall across at `z` with a doorway `dhw` wide (half) in its middle, a lintel over it, a frame round it (`wt` the
## wall's thickness, `fk` the frame's - x its own).
static func _door_wall(m: EmpireKit.Mesher, z: float, hw: float, c: float, sill: float, dhw: float, wall: int, dh := DOOR_H, wt := 0.12, fk := 1.0) -> void:
	var side := hw - dhw
	if side > 0.02:
		for sx in [-1.0, 1.0]:
			m.boxat(Vector3(side, c - sill, wt), Vector3(sx * (dhw + side * 0.5), (sill + c) * 0.5, z), wall)
	var top := minf(sill + dh, c)
	if c - top > 0.02:
		m.boxat(Vector3(dhw * 2.0, c - top, wt), Vector3(0, (top + c) * 0.5, z), wall)
	for sx in [-1.0, 1.0]:   # (the frame)
		m.boxat(Vector3(0.1 * fk, top - sill, 0.2 * fk), Vector3(sx * (dhw + 0.05 * fk), (sill + top) * 0.5, z), EmpireKit.STEEL)
	m.boxat(Vector3(dhw * 2.0 + 0.2 * fk, 0.1 * fk, 0.2 * fk), Vector3(0, top - 0.05 * fk, z), EmpireKit.STEEL)
