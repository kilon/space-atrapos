class_name TraderInteriorLook
extends RefCounted
## A ship's insides' look (CosmosNpcInterior lays them in, lights them, walks them):
## fitted to its hull - its fuselage sliced across every SLICE m, each slice's room as
## wide and as high as the hull leaves there (a little in from its skin), from the door
## at the top of its stern ramp forward: the boarding bay at the door (an airlock: suit
## lockers, a bench, its controls, hazard lines at both thresholds, a warning light, an
## inner door that slides open before you), the cargo hold (crates along its sides), the
## crew's quarters (bunks), the bridge at the front (consoles, the pilot's seat) - a small
## ship: its cockpit and its boarding bay - one mesh in the empire's "inside" material,
## and its layout (the walker's deck).
## Edited live in Morpheas (Talos): this file is the "Traders' insides" entry's source.

## Its properties are the ship's (EmpireHulls: its hull, its parts, what the rooms need of it - one set for the
## two: what's changed on the ship is changed in here, and back) and its own below (PROPS).
const PROPS_FROM := "res://scripts/world/models/empire_hulls.gd"

const SLICE := 1.0
const DOOR_HW := 0.8          # the doorways between rooms (half width)
const DOOR_H := 2.3
const MAX_HW := 5.5
const HEAD := 3.0             # its rooms' height at most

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
		["bridge_console_width", 1.0, 0.4, 1.4, "The console across the bridge's front (x its width)."],
		["bridge_console_height", 1.0, 0.6, 1.4, "The console's height (x its own)."],
		["bridge_screen", 1.0, 0.3, 2.0, "The screen over the console (x its own)."],
		["pilot_seat_size", 0.85, 0.5, 1.3, "The pilot's seat (its size)."],
		["pilot_seat_position", 1.9, 1.2, 3.0, "How far back from the bridge's front the pilot sits (m)."],
		["passenger_seat", 0, ["the design's own", "none"], "The seat beside the pilot's, where there's room for it."],
		["side_consoles", 0, ["the design's own", "none"], "The consoles along the bridge's walls, where there's room for them."],
	]],
	["Crew quarters", [
		["bunk_tiers", 2, 1, 3, "The bunks stacked one over another."],
		["bunk_length", 2.0, 1.6, 2.6, "How long the bunks are (m)."],
		["bunk_width", 0.9, 0.6, 1.4, "How wide the bunks are (m)."],
		["bunk_pitch", 2.4, 2.0, 4.0, "How far apart the bunks are along the quarters (m)."],
		["bunk_pillows", 0, ["the design's own", "none"], "The pillows on the bunks."],
	]],
	["Cargo hold", [
		["crate_pitch", 1.5, 1.0, 3.0, "How far apart the crates along the hold's sides are (m)."],
		["crate_size", 1.0, 0.5, 1.6, "The crates' size (x their own)."],
		["crate_height", 1.0, 0.5, 2.0, "How tall the crates are (x their own)."],
		["crate_inset", 0.65, 0.4, 1.5, "How far from the walls the crates stand (m to their middles)."],
		["red_crates", 4, 0, 8, "Every so many crates is red (0: none)."],
		["crate_stacks", 0, ["the design's own", "none", "every one"], "Crates stacked on the crates, where there's headroom."],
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
	return make(params["args"], params.get("props", {}))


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
## properties' values (PROPS - none: the game's).
static func make(args: Array, props := {}) -> Dictionary:
	var v := values(props)
	var src: PackedVector3Array = args[0]
	var xf: Transform3D = args[1]
	var hb: AABB = args[2]
	var sill: float = args[3]
	var z_aft: float = args[4]
	var rhw: float = args[5]
	var door_h: float = args[6] if args.size() > 6 else DOOR_H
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
	if lock < INF:
		rooms.append(["Boarding bay", lock, z_aft])
	var walls: Array = []
	for r in rooms.slice(1):
		walls.append(snappedf(float(r[1]), 0.01))
	var lay := {"z_fore": z_fore, "z0": z_fore, "hws": hws, "ceils": ceils, "walls": walls, "rooms": rooms, "blocks": [], "tunnel": tunnel,
		"lock": snappedf(lock, 0.01) if lock < INF else INF}
	lay["mesh"] = _mesh(lay, sill, z_aft, rhw, door_h, v)
	lay["leaf"] = _leaf_mesh(minf(sill + float(v["inner_door_height"]), float(ceils[clampi(int((lock - z_fore) / SLICE), 0, ceils.size() - 1)])) - sill, float(v["inner_door_width"])) if lock < INF else null
	return lay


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
	var m := EmpireKit.Mesher.new()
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
		m.boxat(Vector3(w * 2.0 + wt * 2.0, dt, len), Vector3(0, c + dt * 0.5, mid), EmpireKit.IRON)
		for sx in [-1.0, 1.0]:
			m.boxat(Vector3(wt, c - sill, len), Vector3(sx * (w + wt * 0.5), (sill + c) * 0.5, mid), wall)
			if rs > 0.0:
				m.boxat(Vector3(0.05 * rs, 0.08 * rs, len), Vector3(sx * (w - 0.02 * rs), sill + float(v["wall_rail_height"]), mid), EmpireKit.ACCENT)   # (a rail along its walls)
		if i % int(v["lamp_every"]) == 0:
			m.boxat(Vector3(float(v["ceiling_lamp_width"]), 0.04, len * float(v["ceiling_lamp_length"])), Vector3(0, c - 0.02, mid), EmpireKit.LAMP)
		if i + 1 < n:   # (steps in the walls and the ceiling where the hull narrows)
			var w2: float = hws[i + 1]
			var c2: float = ceils[i + 1]
			if absf(w2 - w) > 0.01:
				var lo := minf(w, w2)
				var hi := maxf(w, w2)
				for sx in [-1.0, 1.0]:
					m.boxat(Vector3(hi - lo + wt, maxf(c, c2) - sill, wt), Vector3(sx * (lo + hi) * 0.5, (sill + maxf(c, c2)) * 0.5, zb), wall)
			if absf(c2 - c) > 0.01:
				m.boxat(Vector3(minf(w, w2) * 2.0, absf(c2 - c) + dt, wt), Vector3(0, (c + c2) * 0.5, zb), EmpireKit.IRON)
	# The fore wall; the aft one round the door; the partitions with their doorways.
	var zf: float = lay["z_fore"]
	m.boxat(Vector3(float(hws[0]) * 2.0 + wt * 2.0, float(ceils[0]) - sill, wt), Vector3(0, (sill + float(ceils[0])) * 0.5, zf - wt * 0.5), wall)
	_door_wall(m, z_aft - 0.07, float(hws[n - 1]), float(ceils[n - 1]), sill, rhw, wall, door_h, wt, fk)
	for wz: float in lay["walls"]:
		var i := clampi(int(floor((wz - z0) / SLICE)), 0, n - 1)
		_door_wall(m, wz, float(hws[i]), float(ceils[i]), sill, dhw, wall, dh, wt, fk)
	# Their furniture.
	for r in lay["rooms"]:
		var ra: float = r[1]
		var rb: float = r[2]
		match str(r[0]):
			"Boarding bay":
				_bay(m, lay, ra, rb, sill, rhw, v)
			"Cockpit":
				# (a small ship's: the pilot's seat at its console, a passenger's beside it if there's room)
				var w: float = hws[clampi(int((ra + 1.0 - z0) / SLICE), 0, n - 1)]
				var cw := minf(w * 2.0 - 0.3, 2.6)
				m.boxat(Vector3(cw, 0.95, 0.5), Vector3(0, sill + 0.475, ra + 0.33), EmpireKit.STEEL)
				m.boxat(Vector3(cw + 0.04, 0.05, 0.54), Vector3(0, sill + 0.975, ra + 0.33), EmpireKit.IRON)
				m.panel(Vector3(0, sill + 1.36, ra + 0.16), Vector3(cw * 0.42, 0, 0), Vector3(0, -0.3, 0.09), EmpireKit.SCREEN, Vector3(0, 0.3, 1))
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
				var pz := float(v["pilot_seat_position"]) - 1.9   # (the seats moved back)
				var ps := float(v["pilot_seat_size"])
				m.boxat(Vector3(cw, 1.0 * ch, 0.6), Vector3(0, sill + 0.5 * ch, ra + 0.4), EmpireKit.STEEL)
				m.boxat(Vector3(cw + 0.04, 0.06, 0.64), Vector3(0, sill + 1.03 * ch, ra + 0.4), EmpireKit.IRON)
				m.panel(Vector3(0, sill + 1.45 * ch, ra + 0.2), Vector3(cw * 0.4 * sc, 0, 0), Vector3(0, -0.35 * sc, 0.1 * sc), EmpireKit.SCREEN, Vector3(0, 0.3, 1))
				blocks.append([-cw * 0.5, ra, cw * 0.5, ra + 0.75])
				ShipInteriorLook._chair(m, Vector3(0, sill, ra + 1.9 + pz), ps, true)
				blocks.append([-0.5, ra + 1.4 + pz, 0.5, ra + 2.4 + pz])
				lay["pilot"] = Vector3(0, sill, ra + 1.92 + pz)   # (its pilot's: CosmosNpc.board_ride walks him to it)
				if w >= 2.1 and int(v["passenger_seat"]) == 0:   # (the passenger seat beside it)
					ShipInteriorLook._chair(m, Vector3(1.35, sill, ra + 1.9 + pz), ps)
					lay["seat"] = Vector3(1.35, sill, ra + 1.92 + pz)
				if w >= 1.8 and rb - ra > 4.5 and int(v["side_consoles"]) == 0:
					for sx in [-1.0, 1.0]:
						ShipInteriorLook._console(m, Vector3(sx * (w - 0.45), sill, ra + 3.2), sx)
						blocks.append([sx * (w - 0.45) - 0.45, ra + 2.45, sx * (w - 0.45) + 0.45, ra + 3.95])
			"Crew quarters":
				var bl := float(v["bunk_length"])
				var bw := float(v["bunk_width"])
				var tiers: Array = [0.45, 1.45]
				if int(v["bunk_tiers"]) != 2:
					tiers = range(int(v["bunk_tiers"])).map(func(t: int) -> float: return 0.45 + t * 1.0)
				var z := ra + 0.4
				while z + 2.1 + (bl - 2.0) < rb - 0.4:
					var w: float = minf(float(hws[clampi(int((z - z0) / SLICE), 0, n - 1)]), float(hws[clampi(int((z + bl - z0) / SLICE), 0, n - 1)]))
					if w >= 1.8:
						for sx in [-1.0, 1.0]:
							var x: float = sx * (w - 0.5 - (bw - 0.9) * 0.5)
							for tier: float in tiers:
								m.boxat(Vector3(bw, 0.3, bl), Vector3(x, sill + tier, z + bl * 0.5), EmpireKit.STEEL)
								m.boxat(Vector3(0.84 + (bw - 0.9), 0.14, 1.9 + (bl - 2.0)), Vector3(x, sill + tier + 0.22, z + bl * 0.5), EmpireKit.LEATHER)
								if int(v["bunk_pillows"]) == 0:
									m.boxat(Vector3(0.5, 0.12, 0.36), Vector3(x, sill + tier + 0.34, z + 0.25), EmpireKit.CLOTH)
							m.boxat(Vector3(bw, 2.0, 0.08), Vector3(x, sill + 1.0, z), EmpireKit.STEEL)
							blocks.append([x - bw * 0.5, z - 0.05, x + bw * 0.5, z + bl])
					z += float(v["bunk_pitch"])
			_:   # (the hold - a cabin too: crates along its sides)
				var cs := float(v["crate_size"])
				var stack := int(v["crate_stacks"])
				var z := rb - 1.0
				var k := 0
				while z > ra + 0.9:
					var w: float = float(hws[clampi(int((z - z0) / SLICE), 0, n - 1)])
					if w >= 2.0:
						for sx in [-1.0, 1.0]:
							var x: float = sx * (w - float(v["crate_inset"]))
							var h := (1.0 + 0.15 * float((k + int(sx)) % 3)) * float(v["crate_height"])
							EmpireKit.crate(m, Vector3(x, sill, z), Vector3(1.1 * cs, h, 1.2 * cs), int(v["red_crates"]) > 0 and (k + int(sx)) % int(v["red_crates"]) == 0)
							if float(ceils[clampi(int((z - z0) / SLICE), 0, n - 1)]) - sill > 2.8 and (k % 2 == 0 if stack == 0 else stack == 2):
								EmpireKit.crate(m, Vector3(x, sill + h, z), Vector3(1.0 * cs, 0.9, 1.1 * cs), false, 0.15)
							blocks.append([x - 0.6 * cs, z - 0.65 * cs, x + 0.6 * cs, z + 0.65 * cs])
					z -= float(v["crate_pitch"])
					k += 1
	return m.commit()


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
	m.panel(Vector3(px, sill + 1.34, ra + 0.135), Vector3(-0.11, 0, 0), Vector3(0, -0.12, 0), EmpireKit.SCREEN, Vector3(0, 0, 1))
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
	var m := EmpireKit.Mesher.new()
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
