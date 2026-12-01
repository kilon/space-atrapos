class_name TraderInteriorLook
extends RefCounted
## A trader's insides (CosmosNpcInterior lays them in, lights them, walks them): their layout,
## fitted to its hull - the hull sliced across every SLICE m, each slice's room as wide and as
## high as the hull leaves there (a little in from its skin), from the door at the top of its
## stern ramp forward: the cargo hold aft (crates along its sides), the crew's quarters (bunks),
## the bridge at the front (consoles, the pilot's seat) - and where its furniture stands. Their
## look is ECurve models (edited in Morpheas; baked once from the old build code -
## on 2026-12-01): each design's rooms at each size it flies at -
## art/models/interiors/traders/<design>_<kind>.glb (the walls, floors, ceilings, the doorways,
## the bridge's desk) - and the props' (InteriorModels: seats, consoles, bunks, crates), merged
## into one mesh on a worker in the empire's "inside" material.

const SLICE := 1.0
const DOOR_HW := 0.8          # the doorways between rooms (half width)
const DOOR_H := 2.3
const MAX_HW := 5.5
const HEAD := 3.0             # its rooms' height at most


## The kinds of ship a trader's rooms are made for (each design's model at each one's size: CosmosHull.size_of).
const KINDS := ["shuttle", "trader", "freighter", "hauler"]


## The rooms' model of a ship of design `design` (its hull model's name: EmpireHulls.model_path, "minoan_ship")
## flown as a `kind` (KINDS).
static func model_path(design: String, kind: String) -> String:
	return InteriorModels.DIR + "traders/%s_%s.glb" % [design, kind]


## (Any thread) The layout: {z_fore, z0, hws, ceils, walls, rooms, blocks, seat, pilot, tunnel, props} ({} no room).
static func make(args: Array) -> Dictionary:
	var src: PackedVector3Array = args[0]
	var xf: Transform3D = args[1]
	var hb: AABB = args[2]
	var sill: float = args[3]
	var z_aft: float = args[4]
	var rhw: float = args[5]
	var zs := hb.position.z
	var n := int(ceil((z_aft - zs) / SLICE))
	if n < 5:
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
		var w := snappedf(minf(near - 0.4, MAX_HW), 0.1) if near < INF else 0.0
		var over := INF
		var belly := false
		for p in pts:
			if p.x <= w + 0.2:
				if p.y > sill + 0.5:
					over = minf(over, p.y)
				elif p.y < sill - 0.05:
					belly = true
		var c := minf(sill + HEAD, over - 0.3)
		hw.append(w)
		ce.append(c)
		good.append(w >= 0.85 and c - sill >= 2.2 and belly)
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
		if e >= n - 1 - max_skip and e - j + 1 >= 5 and (best[0] < 0 or e - j > int(best[1]) - int(best[0])):
			best = [j, e]
		j = e + 1
	if best[0] < 0:
		return {}
	var i_fore: int = best[0]
	var i_aft: int = best[1]
	for i in range(i_aft + 1, n):   # (the passage: as wide as the ramp, door high)
		hw[i] = maxf(rhw + 0.15, 0.85)
		ce[i] = sill + DOOR_H + 0.15
	var z_fore := zs + i_fore * SLICE
	var tunnel := minf(zs + (i_aft + 1) * SLICE, z_aft)
	var hws := hw.slice(i_fore)
	var ceils := ce.slice(i_fore)
	# The rooms: the hold aft, the quarters, the bridge at the front.
	var L := tunnel - z_fore
	var rooms: Array = []
	if L < 7.0:
		rooms = [["Cabin", z_fore, tunnel]]
	elif L < 14.0:
		rooms = [["Bridge", z_fore, z_fore + L * 0.45], ["Cargo hold", z_fore + L * 0.45, tunnel]]
	else:
		rooms = [["Bridge", z_fore, z_fore + L * 0.28], ["Crew quarters", z_fore + L * 0.28, z_fore + L * 0.6], ["Cargo hold", z_fore + L * 0.6, tunnel]]
	var walls: Array = []
	for r in rooms.slice(1):
		walls.append(snappedf(float(r[1]), 0.01))
	if tunnel < z_aft - 0.5:   # (a passage through the tail: a door at its fore end too)
		walls.append(tunnel)
	var lay := {"z_fore": z_fore, "z0": z_fore, "hws": hws, "ceils": ceils, "walls": walls, "rooms": rooms, "blocks": [], "tunnel": tunnel, "props": []}
	furnish(lay, sill)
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




## Where its furniture stands (the rooms' models hold the rest): the bridge's seats (the pilot's - CosmosNpc.board_ride
## walks him to it - and a passenger's beside it) and consoles, the quarters' bunks, the hold's crates - their props
## and footprints (lay's "props", "blocks", "pilot", "seat").
static func furnish(lay: Dictionary, sill: float) -> void:
	var hws: Array = lay["hws"]
	var ceils: Array = lay["ceils"]
	var z0: float = lay["z0"]
	var blocks: Array = lay["blocks"]
	var props: Array = lay["props"]
	var n := hws.size()
	var put := func(id: String, at: Vector3, b := Basis.IDENTITY) -> void:
		props.append([id, Transform3D(b, at)])
	for r in lay["rooms"]:
		var ra: float = r[1]
		var rb: float = r[2]
		match str(r[0]):
			"Bridge":
				var w: float = hws[clampi(int((ra + 1.5 - z0) / SLICE), 0, n - 1)]
				var cw := minf(w * 2.0 - 0.6, 3.2)
				blocks.append([-cw * 0.5, ra, cw * 0.5, ra + 0.75])
				put.call("seat_crest", Vector3(0, sill, ra + 1.9), Basis.from_scale(Vector3.ONE * 0.85))
				blocks.append([-0.5, ra + 1.4, 0.5, ra + 2.4])
				lay["pilot"] = Vector3(0, sill, ra + 1.92)
				if w >= 2.1:   # (the passenger seat beside it)
					put.call("seat", Vector3(1.35, sill, ra + 1.9), Basis.from_scale(Vector3.ONE * 0.85))
					lay["seat"] = Vector3(1.35, sill, ra + 1.92)
				if w >= 1.8 and rb - ra > 4.5:
					for sx in [-1.0, 1.0]:   # (a console against each wall: its model faces in from +x's - turned for -x's)
						put.call("console", Vector3(sx * (w - 0.45), sill, ra + 3.2), Basis.IDENTITY if sx > 0.0 else Basis(Vector3.UP, PI))
						blocks.append([sx * (w - 0.45) - 0.45, ra + 2.45, sx * (w - 0.45) + 0.45, ra + 3.95])
			"Crew quarters":
				var z := ra + 0.4
				while z + 2.1 < rb - 0.4:
					var w: float = minf(float(hws[clampi(int((z - z0) / SLICE), 0, n - 1)]), float(hws[clampi(int((z + 2.0 - z0) / SLICE), 0, n - 1)]))
					if w >= 1.8:
						for sx in [-1.0, 1.0]:
							var x: float = sx * (w - 0.5)
							put.call("bunk", Vector3(x, sill, z))
							blocks.append([x - 0.45, z - 0.05, x + 0.45, z + 2.0])
					z += 2.4
			_:   # (the hold - a cabin too: crates along its sides)
				var z := rb - 1.0
				var k := 0
				while z > ra + 0.9:
					var w: float = float(hws[clampi(int((z - z0) / SLICE), 0, n - 1)])
					if w >= 2.0:
						for sx in [-1.0, 1.0]:
							var x: float = sx * (w - 0.65)
							var h := 1.0 + 0.15 * float((k + int(sx)) % 3)
							var red := (k + int(sx)) % 4 == 0
							put.call("crate_red" if red else "crate", Vector3(x, sill, z), Basis.from_scale(Vector3(1.1 / 1.2, h / 0.88, 1.2 / 1.3)))
							if float(ceils[clampi(int((z - z0) / SLICE), 0, n - 1)]) - sill > 2.8 and k % 2 == 0:
								put.call("crate", Vector3(x, sill + h, z), Basis(Vector3.UP, 0.15) * Basis.from_scale(Vector3(1.0 / 1.2, 0.9 / 0.88, 1.1 / 1.3)))
							blocks.append([x - 0.6, z - 0.65, x + 0.6, z + 0.65])
					z -= 1.5
					k += 1
