class_name TraderInteriorLook
extends RefCounted
## A trader's insides' look (CosmosNpcInterior lays them in, lights them, walks them):
## fitted to its hull - the hull sliced across every SLICE m, each slice's room as wide
## and as high as the hull leaves there (a little in from its skin), from the door at
## the top of its stern ramp forward: the cargo hold aft (crates along its sides), the
## crew's quarters (bunks), the bridge at the front (consoles, the pilot's seat) - one
## mesh in the empire's "inside" material, and its layout (the walker's deck).
## Edited live in Morpheas (Talos): this file is the "Traders' insides" entry's source.

const SLICE := 1.0
const DOOR_HW := 0.8          # the doorways between rooms (half width)
const DOOR_H := 2.3
const MAX_HW := 5.5
const HEAD := 3.0             # its rooms' height at most


## The insides of a hull: params {args - CosmosNpcInterior.args_of(ship, hull)} (any thread).
static func build(_seed: int, params: Dictionary) -> Dictionary:
	return make(params["args"])


## (Worker) The layout and the mesh: {mesh, z_fore, z0, hws, ceils, walls, rooms, blocks, seat, pilot, tunnel} ({} no room).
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
	var lay := {"z_fore": z_fore, "z0": z_fore, "hws": hws, "ceils": ceils, "walls": walls, "rooms": rooms, "blocks": [], "tunnel": tunnel}
	lay["mesh"] = _mesh(lay, sill, z_aft, rhw)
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


static func _mesh(lay: Dictionary, sill: float, z_aft: float, rhw: float) -> ArrayMesh:
	var m := EmpireKit.Mesher.new()
	var hws: Array = lay["hws"]
	var ceils: Array = lay["ceils"]
	var z0: float = lay["z0"]
	var blocks: Array = lay["blocks"]
	var wall := EmpireKit.MAIN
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
		m.boxat(Vector3(w * 2.0 + 0.24, 0.12, len), Vector3(0, sill - 0.06, mid), EmpireKit.STEEL)
		m.boxat(Vector3(w * 2.0 + 0.24, 0.12, len), Vector3(0, c + 0.06, mid), EmpireKit.IRON)
		for sx in [-1.0, 1.0]:
			m.boxat(Vector3(0.12, c - sill, len), Vector3(sx * (w + 0.06), (sill + c) * 0.5, mid), wall)
			m.boxat(Vector3(0.05, 0.08, len), Vector3(sx * (w - 0.02), sill + 0.9, mid), EmpireKit.ACCENT)   # (a rail along its walls)
		if i % 2 == 0:
			m.boxat(Vector3(0.24, 0.04, len * 0.8), Vector3(0, c - 0.02, mid), EmpireKit.LAMP)
		if i + 1 < n:   # (steps in the walls and the ceiling where the hull narrows)
			var w2: float = hws[i + 1]
			var c2: float = ceils[i + 1]
			if absf(w2 - w) > 0.01:
				var lo := minf(w, w2)
				var hi := maxf(w, w2)
				for sx in [-1.0, 1.0]:
					m.boxat(Vector3(hi - lo + 0.12, maxf(c, c2) - sill, 0.12), Vector3(sx * (lo + hi) * 0.5, (sill + maxf(c, c2)) * 0.5, zb), wall)
			if absf(c2 - c) > 0.01:
				m.boxat(Vector3(minf(w, w2) * 2.0, absf(c2 - c) + 0.12, 0.12), Vector3(0, (c + c2) * 0.5, zb), EmpireKit.IRON)
	# The fore wall; the aft one round the door; the partitions with their doorways.
	var zf: float = lay["z_fore"]
	m.boxat(Vector3(float(hws[0]) * 2.0 + 0.24, float(ceils[0]) - sill, 0.12), Vector3(0, (sill + float(ceils[0])) * 0.5, zf - 0.06), wall)
	_door_wall(m, z_aft, float(hws[n - 1]), float(ceils[n - 1]), sill, rhw, wall)
	for wz: float in lay["walls"]:
		var i := clampi(int(floor((wz - z0) / SLICE)), 0, n - 1)
		_door_wall(m, wz, float(hws[i]), float(ceils[i]), sill, DOOR_HW, wall)
	# Their furniture.
	for r in lay["rooms"]:
		var ra: float = r[1]
		var rb: float = r[2]
		match str(r[0]):
			"Bridge":
				var w: float = hws[clampi(int((ra + 1.5 - z0) / SLICE), 0, n - 1)]
				var cw := minf(w * 2.0 - 0.6, 3.2)
				m.boxat(Vector3(cw, 1.0, 0.6), Vector3(0, sill + 0.5, ra + 0.4), EmpireKit.STEEL)
				m.boxat(Vector3(cw + 0.04, 0.06, 0.64), Vector3(0, sill + 1.03, ra + 0.4), EmpireKit.IRON)
				m.panel(Vector3(0, sill + 1.45, ra + 0.2), Vector3(cw * 0.4, 0, 0), Vector3(0, -0.35, 0.1), EmpireKit.SCREEN, Vector3(0, 0.3, 1))
				blocks.append([-cw * 0.5, ra, cw * 0.5, ra + 0.75])
				ShipInteriorLook._chair(m, Vector3(0, sill, ra + 1.9), 0.85, true)
				blocks.append([-0.5, ra + 1.4, 0.5, ra + 2.4])
				lay["pilot"] = Vector3(0, sill, ra + 1.92)   # (its pilot's: CosmosNpc.board_ride walks him to it)
				if w >= 2.1:   # (the passenger seat beside it)
					ShipInteriorLook._chair(m, Vector3(1.35, sill, ra + 1.9), 0.85)
					lay["seat"] = Vector3(1.35, sill, ra + 1.92)
				if w >= 1.8 and rb - ra > 4.5:
					for sx in [-1.0, 1.0]:
						ShipInteriorLook._console(m, Vector3(sx * (w - 0.45), sill, ra + 3.2), sx)
						blocks.append([sx * (w - 0.45) - 0.45, ra + 2.45, sx * (w - 0.45) + 0.45, ra + 3.95])
			"Crew quarters":
				var z := ra + 0.4
				while z + 2.1 < rb - 0.4:
					var w: float = minf(float(hws[clampi(int((z - z0) / SLICE), 0, n - 1)]), float(hws[clampi(int((z + 2.0 - z0) / SLICE), 0, n - 1)]))
					if w >= 1.8:
						for sx in [-1.0, 1.0]:
							var x: float = sx * (w - 0.5)
							for tier in [0.45, 1.45]:
								m.boxat(Vector3(0.9, 0.3, 2.0), Vector3(x, sill + tier, z + 1.0), EmpireKit.STEEL)
								m.boxat(Vector3(0.84, 0.14, 1.9), Vector3(x, sill + tier + 0.22, z + 1.0), EmpireKit.LEATHER)
								m.boxat(Vector3(0.5, 0.12, 0.36), Vector3(x, sill + tier + 0.34, z + 0.25), EmpireKit.CLOTH)
							m.boxat(Vector3(0.9, 2.0, 0.08), Vector3(x, sill + 1.0, z), EmpireKit.STEEL)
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
							EmpireKit.crate(m, Vector3(x, sill, z), Vector3(1.1, h, 1.2), (k + int(sx)) % 4 == 0)
							if float(ceils[clampi(int((z - z0) / SLICE), 0, n - 1)]) - sill > 2.8 and k % 2 == 0:
								EmpireKit.crate(m, Vector3(x, sill + h, z), Vector3(1.0, 0.9, 1.1), false, 0.15)
							blocks.append([x - 0.6, z - 0.65, x + 0.6, z + 0.65])
					z -= 1.5
					k += 1
	return m.commit()


## A wall across at `z` with a doorway `dhw` wide (half) in its middle, a lintel over it, a frame round it.
static func _door_wall(m: EmpireKit.Mesher, z: float, hw: float, c: float, sill: float, dhw: float, wall: int) -> void:
	var side := hw - dhw
	if side > 0.02:
		for sx in [-1.0, 1.0]:
			m.boxat(Vector3(side, c - sill, 0.12), Vector3(sx * (dhw + side * 0.5), (sill + c) * 0.5, z), wall)
	var top := minf(sill + DOOR_H, c)
	if c - top > 0.02:
		m.boxat(Vector3(dhw * 2.0, c - top, 0.12), Vector3(0, (top + c) * 0.5, z), wall)
	for sx in [-1.0, 1.0]:   # (the frame)
		m.boxat(Vector3(0.1, top - sill, 0.2), Vector3(sx * (dhw + 0.05), (sill + top) * 0.5, z), EmpireKit.STEEL)
	m.boxat(Vector3(dhw * 2.0 + 0.2, 0.1, 0.2), Vector3(0, top - 0.05, z), EmpireKit.STEEL)
