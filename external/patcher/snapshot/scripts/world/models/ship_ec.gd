extends RefCounted
## The ships as ECurve quad cages (design §3.3, §10 - track D1): `Rec`, a drop-in EmpireKit.Mesher that records every
## primitive the ship kits draw (ShipKit, EmpireHulls, MinoanShip, the sea / hover ship looks) as faces of ECurve
## objects (ec_object.gd: quads only, every object neutral) instead of triangles - and meshes them with the one shared
## mesher (ec_mesher.gd) when its arrays are asked for (`arrays()` / `commit()`: the very format the old Mesher gave -
## vertex, normal, colour, uv; no index - so every game contract reading them is unchanged: the Hull queries, the
## layout, the rooms' shell, the solid, LodKit, ShipRig).
## What a primitive becomes:
##   quad / quad_n          - one face, its points welded within its group (one box, one cylinder, one plate...);
##   tri / tri_n            - three quads (its corners, its sides' middles, its middle): never a triangle in a cage;
##   box / plate / panel    - quads; cyl - a ring of quads, its ends grid-filled (`ec_cap`); disc - ONE face, four arcs
##                            (a roundel: UV2 / its fuv 0..1 across the disc - the emblem's), level 3;
##   loft / round_loft      - bands, their ends capped; slab - its outline grid-filled top and bottom, quads round it.
## Shading as the old kit drew it: an edge is sharp where the two faces' normals at its ends differed (flat quads,
## a lathe's bands, a blade's bevels), smooth where they were one (a fuselage, a dome) - each face's corner normals are
## kept while recording (`_fn`) and turned into the edges' sharp flags when it's meshed.
## The zones (EmpireKit's 0..15) are per-face materials ("empire.<zone>": ec_materials.EMPIRE_ZONES) and the old
## vertex colour - (zone / 16, a lamp's flash, its tone) - goes to `fa` (the old shader reads it as it did).
## Parts (§10): `ec_part(id)` files what follows under a part (ShipKit.Design.use: "hull" -> layer "body",
## "engines#0" -> "part:engines#0"); `model(d)` gathers a design's recorders into an ECM (body, part:<id> layers,
## glass, the moving parts with their pivots).
## Plain data; any thread. No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")
const CACHE := preload("res://scripts/world/ecurve/ec_cache.gd")

const WELD := 1e4          # points welded on a 0.1 mm grid within a group
const CREASE := 0.9995     # corner normals less alike than this (cos ~1.8 deg): the edge is sharp
const DISC_LEVEL := 3      # a roundel's face: 8 x 8
## The layers a ship's model may have (§10 "the kit checks that every layer the build uses is listed"): ids, a
## trailing "*" any instance ("part:engines#*").
const LAYERS := [["body", "Hull"], ["glass", "Glass"], ["part:cockpit*", "Cockpit"], ["part:wings*", "Wings"],
	["part:engines*", "Engines"], ["part:emblem*", "Emblems"], ["part:plating*", "Plating"], ["part:spine*", "Spine"],
	["part:fittings*", "Fittings"], ["part:tail*", "Tail"], ["part:pods*", "Pods"], ["part:fins*", "Fins"],
	["part:guns*", "Guns"], ["part:cargo*", "Cargo"], ["part:horns*", "Horns"], ["part:rim*", "Rim"],
	["part:hoop*", "Hoops"], ["part:lamps*", "Lamps"], ["part:pylons*", "Pylons"], ["part:mast*", "Mast"],
	["part:sail*", "Sail"], ["part:hull*", "Hull parts"], ["part:", "Other parts"],
	["move:leg*", "Legs"], ["move:door*", "Door"], ["move:ramp*", "Ramp"], ["move:ram*", "Rams"], ["move:radar*", "Radar"],
	["move:", "Moving parts"]]

## A zone's material id (EmpireKit zone -> "empire.<zone>"; past the table - WOOD - its last).
static func zone_mat(zone: int) -> String:
	return Rec.zone_mat(zone)


## Whether `layer_id` is one LAYERS allows.
static func layer_allowed(layer_id: String) -> bool:
	for d: Array in LAYERS:
		var pat := str(d[0])
		if pat.ends_with("*") and layer_id.begins_with(pat.trim_suffix("*")) or layer_id == pat:
			return true
		if pat.ends_with(":") and layer_id.begins_with(pat):
			return true
	return false


class Rec extends EmpireKit.Mesher:
	static var _zone_ids: Array = []

	static func zone_mat(zone: int) -> String:
		if _zone_ids.is_empty():
			var s: GDScript = load("res://scripts/world/ecurve/ec_materials.gd")
			_zone_ids = s.get_script_constant_map()["EMPIRE_ZONES"] if s else ["default"]
		return str(_zone_ids[clampi(zone, 0, _zone_ids.size() - 1)])

	var objs: Array = []        # every object made (ECOs + "_fn" corner normals, "_sg" smooth groups, "_dir", "_part")
	var mains := {}             # part id -> index in objs of its own loose object
	var part := "hull"
	var glassy := false         # a glass recorder: its faces "empire.glass"
	var cur := -1               # the object faces go to (-1: the part's loose one)
	var weld := {}              # Vector3i -> point index, in objs[cur] (this group's)
	var sg := 0                 # smooth groups made
	var stats := {"faces": 0, "split_tris": 0, "unwelded": 0, "caps": 0, "discs": 0, "mesh_us": 0, "fin_us": 0, "out_us": 0}
	var ranges: Array = []      # after arrays(): [object index, first triangle, end, faces (PackedInt32Array per triangle)]
	var _out: Array = []        # arrays() made (cleared by any change)

	func _init(glass := false) -> void:
		glassy = glass

	# --- where faces go --------------------------------------------------------------------------------------------

	## What's drawn from here is part `id`'s (ShipKit.Design.use).
	func ec_part(id: String) -> void:
		if id != part:
			part = id
			cur = -1
			weld = {}

	## A new group: nothing from here welds onto what came before.
	func ec_group() -> void:
		weld = {}
		# (meta "ec_chunk" n - props_ec: the part's loose object closed once it holds n faces, the next group a new one -
		# objects meshed on workers side by side; never set for the ships)
		if cur < 0 and mains.has(part) and has_meta("ec_chunk") \
				and (objs[mains[part]]["f"] as PackedInt32Array).size() >= 4 * int(get_meta("ec_chunk")):
			mains.erase(part)

	## Faces into an object of their own (named `name`, at `level`) until ec_end_object: its index.
	func ec_begin_object(name: String, level := 0) -> int:
		objs.append(_new_obj(name, level))
		cur = objs.size() - 1
		weld = {}
		return cur

	func ec_end_object() -> void:
		cur = -1
		weld = {}

	func _new_obj(name: String, level := 0) -> Dictionary:
		var o := ECO.make(part + "/" + name, name, PackedStringArray(), level)
		o["split_material"] = false   # (smooth across its paint, as the old kit drew it: ec_mesher.object_opts)
		o["mats"] = PackedStringArray()
		o["fa"] = PackedColorArray()
		o["_fn"] = PackedVector3Array()
		o["_sg"] = PackedInt32Array()
		o["_dir"] = {}
		o["_slots"] = {}
		o["_part"] = part
		return o

	func _obj() -> Dictionary:
		if cur >= 0:
			return objs[cur]
		if not mains.has(part):
			objs.append(_new_obj("hull" if part == "hull" else part.get_slice("#", 0)))
			mains[part] = objs.size() - 1
			weld = {}
		cur = -1
		return objs[mains[part]]

	func _slot(o: Dictionary, zone: int) -> int:
		var id := "empire.glass" if glassy else zone_mat(zone)
		var sl: Dictionary = o["_slots"]
		if not sl.has(id):
			var m: PackedStringArray = o["mats"]
			m.append(id)
			o["mats"] = m
			sl[id] = m.size() - 1
		return sl[id]

	func _pt(o: Dictionary, q: Vector3, fresh: bool) -> int:
		var k := Vector3i(roundi(q.x * WELD), roundi(q.y * WELD), roundi(q.z * WELD))
		if not fresh and weld.has(k):
			return weld[k]
		var p: PackedVector3Array = o["p"]
		var pf: PackedByteArray = o["pf"]
		p.append(q)
		pf.append(0)
		if not fresh:
			weld[k] = p.size() - 1
		return p.size() - 1

	## A face on `ps` (4 positions, counter-clockwise seen from outside), its corner normals `ns`, zone (and the lamp's
	## flash `g`, this recorder's tone), smooth group `group` (0: none). Points welded in the group; a face that would
	## make the cage non-manifold (an edge a third time, wound against its neighbour) gets points of its own.
	func ec_face(ps: Array, ns: Array, zone: int, g := 0.0, group := 0) -> void:
		_out = []
		var o := _obj()
		var ix: Array = []
		var keep: Array = []
		for k in 4:
			var i := _pt(o, ps[k], false)
			if not ix.has(i):
				ix.append(i)
				keep.append(k)
		if ix.size() < 3:
			return
		if ix.size() == 3:
			var a: int = keep[0]
			var b: int = keep[1]
			var c: int = keep[2]
			_tri3(ps[a], ps[b], ps[c], ns[a], ns[b], ns[c], zone, g)
			return
		var dir: Dictionary = o["_dir"]
		var bad := false
		for k in 4:
			if dir.has(Vector2i(ix[k], ix[(k + 1) % 4])):
				bad = true
		if bad:
			stats["unwelded"] += 1
			ix = []
			for k in 4:
				ix.append(_pt(o, ps[k], true))
		for k in 4:
			dir[Vector2i(ix[k], ix[(k + 1) % 4])] = true
		var f: PackedInt32Array = o["f"]
		f.append_array(PackedInt32Array([ix[0], ix[1], ix[2], ix[3]]))
		var fm: PackedInt32Array = o["fm"]
		fm.append(_slot(o, zone))
		var fa: PackedColorArray = o["fa"]
		fa.append(Color(zone / 16.0, g, tone, 1.0))
		var fn: PackedVector3Array = o["_fn"]
		for k in 4:
			fn.append(ns[k])
		var sgs: PackedInt32Array = o["_sg"]
		sgs.append(group)
		n += 2
		stats["faces"] += 1

	## A triangle as three quads (its corners, its sides' middles, its middle) - wound as a, b, c.
	func _tri3(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, zone: int, g := 0.0) -> void:
		if (b - a).cross(c - a).length_squared() < 1e-14:
			return
		stats["split_tris"] += 1
		var ab := (a + b) * 0.5
		var bc := (b + c) * 0.5
		var ca := (c + a) * 0.5
		var m := (a + b + c) / 3.0
		var nab := (na + nb).normalized()
		var nbc := (nb + nc).normalized()
		var nca := (nc + na).normalized()
		var nm := (na + nb + nc).normalized()
		ec_face([a, ab, m, ca], [na, nab, nm, nca], zone, g)
		ec_face([b, bc, m, ab], [nb, nbc, nm, nab], zone, g)
		ec_face([c, ca, m, bc], [nc, nca, nm, nbc], zone, g)

	static func _newell(q: Array) -> Vector3:
		var nr := Vector3.ZERO
		for i in q.size():
			var a: Vector3 = q[i]
			var b: Vector3 = q[(i + 1) % q.size()]
			nr += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		return nr

	## A flat face on `ps` facing away from `inner` (wound to suit).
	func _flat(ps: Array, zone: int, inner: Vector3, g := 0.0, group := 0) -> void:
		var nr := _newell(ps)
		if nr.length_squared() < 1e-16:
			return
		var mid := Vector3.ZERO
		for q: Vector3 in ps:
			mid += q
		mid /= ps.size()
		if nr.dot(mid - inner) < 0.0:
			ps = [ps[0], ps[3], ps[2], ps[1]]
			nr = -nr
		nr = nr.normalized()
		ec_face(ps, [nr, nr, nr, nr], zone, g, group)

	# --- the Mesher's primitives, as quads ------------------------------------------------------------------------

	func tri(a: Vector3, b: Vector3, c: Vector3, zone: int, inner: Vector3, _uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g := 0.0) -> void:
		var nrm := (b - a).cross(c - a)
		if nrm.length_squared() < 1e-12:
			return
		nrm = nrm.normalized()
		if nrm.dot((a + b + c) / 3.0 - inner) < 0.0:
			nrm = -nrm
			var t := b
			b = c
			c = t
		_tri3(a, b, c, nrm, nrm, nrm, zone, g)

	func tri_n(a: Vector3, b: Vector3, c: Vector3, na: Vector3, nb: Vector3, nc: Vector3, zone: int, _uv := [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g := 0.0) -> void:
		var nrm := (b - a).cross(c - a)
		if nrm.length_squared() < 1e-12:
			return
		if nrm.dot(na + nb + nc) < 0.0:
			_tri3(a, c, b, na, nc, nb, zone, g)
		else:
			_tri3(a, b, c, na, nb, nc, zone, g)

	func quad_n(a: Vector3, b: Vector3, c: Vector3, d: Vector3, na: Vector3, nb: Vector3, nc: Vector3, nd: Vector3, zone: int, g := 0.0) -> void:
		if _newell([a, b, c, d]).dot(na + nb + nc + nd) < 0.0:
			ec_face([a, d, c, b], [na, nd, nc, nb], zone, g)
		else:
			ec_face([a, b, c, d], [na, nb, nc, nd], zone, g)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, zone: int, inner: Vector3, g := 0.0) -> void:
		_flat([a, b, c, d], zone, inner, g)

	func plate(a: Vector3, b: Vector3, c: Vector3, d: Vector3, h: float, zone: int, inner: Vector3) -> void:
		ec_group()
		super.plate(a, b, c, d, h, zone, inner)
		ec_group()

	func box(size: Vector3, xf: Transform3D, zone: int) -> void:
		ec_group()
		super.box(size, xf, zone)
		ec_group()

	func panel(mid: Vector3, right: Vector3, down: Vector3, zone: int, facing: Vector3, g := 0.0) -> void:
		ec_group()
		_flat([mid - right - down, mid + right - down, mid + right + down, mid - right + down], zone, mid - facing, g)
		ec_group()

	## A roundel: one face, four arcs round it (its UV2 - and its fuv, the old disc's UV - 0..1 across it), an object of
	## its own at DISC_LEVEL.
	func disc(mid: Vector3, normal: Vector3, up: Vector3, r: float, zone: int, _seg := 32) -> void:
		_out = []
		var right := up.cross(normal).normalized() * r
		var u2 := normal.cross(right).normalized() * r
		var was := cur
		var i := ec_begin_object("roundel", DISC_LEVEL)
		var o: Dictionary = objs[i]
		var cs: Array = []
		var uv := PackedFloat32Array()
		for k in 4:
			var a := TAU * (k + 0.5) / 4.0
			cs.append(mid + right * cos(a) + u2 * sin(a))
			uv.append_array(PackedFloat32Array([0.5 + 0.5 * cos(a), 0.5 - 0.5 * sin(a)]))
		var nrm := normal.normalized()
		var flip := _newell(cs).dot(nrm) < 0.0
		var order := [0, 3, 2, 1] if flip else [0, 1, 2, 3]
		var ps: Array = []
		var fuv := PackedFloat32Array()
		for k: int in order:
			ps.append(cs[k])
			fuv.append_array(PackedFloat32Array([uv[k * 2], uv[k * 2 + 1]]))
		ec_face(ps, [nrm, nrm, nrm, nrm], zone)
		o["fuv"] = fuv
		o["_disc"] = [mid, right / (r * r), u2 / (r * r)]   # (its emblem's UV from each point's place on it, as the old fan's: arrays())
		var f: PackedInt32Array = o["f"]
		var p: PackedVector3Array = o["p"]
		for k in 4:
			var ia := f[k]
			var ib := f[(k + 1) % 4]
			var mm := (p[ia] + p[ib]) * 0.5 - mid
			ECO.set_edge(o, ia, ib, ECO.ARC, PackedVector3Array([mid + mm.normalized() * r]), 0)
		stats["discs"] += 1
		ec_end_object()
		cur = was

	func cyl(a: Vector3, b: Vector3, ra: float, rb: float, zone: int, seg := 12, caps := true, phase := 0.0) -> void:
		if a.distance_squared_to(b) < 1e-8:
			return
		ec_group()
		var ax := (b - a).normalized()
		var side := ax.cross(Vector3.UP if absf(ax.y) < 0.9 else Vector3.RIGHT).normalized()
		var up := ax.cross(side)
		var ring_a: Array = []
		var ring_b: Array = []
		for i in seg:
			var t := TAU * i / seg + phase
			var dd := side * cos(t) + up * sin(t)
			ring_a.append(a + dd * ra)
			ring_b.append(b + dd * rb)
		for i in seg:
			var j := (i + 1) % seg
			_flat([ring_a[i], ring_a[j], ring_b[j], ring_b[i]], zone, (a + b) * 0.5)
		if caps:
			if ra > 1e-5:
				ec_cap(ring_a, zone, -ax)
			if rb > 1e-5:
				ec_cap(ring_b, zone, ax)
		ec_group()

	## A ring of points (in order round it; welded onto what's drawn in this group) filled with a grid of quads facing
	## `out` (an even count: 2(a + b) points, a = count / 4; odd: a fan of split triangles). `apex`: its middle lifted
	## there (a cone, a nozzle's spike) - else flat (the ring's own Coons patch). Smooth inside.
	func ec_cap(ring: Array, zone: int, out: Vector3, apex: Variant = null, g := 0.0) -> void:
		var nn := ring.size()
		if nn < 3:
			return
		var c := Vector3.ZERO
		for q: Vector3 in ring:
			c += q
		c /= nn
		if nn % 2 != 0 or nn < 4:
			for i in nn:
				tri(apex if apex is Vector3 else c, ring[i], ring[(i + 1) % nn], zone, c - out * 10.0, [Vector2.ZERO, Vector2.ZERO, Vector2.ZERO], g)
			return
		stats["caps"] += 1
		var a := maxi(1, nn / 4) if apex is Vector3 else 1   # (flat: one row of quads across it - fewer faces; a cone: a grid)
		var b := nn / 2 - a
		var rr := 0.0
		for q: Vector3 in ring:
			rr += q.distance_to(c)
		rr /= nn
		var P := func(k: int) -> Vector3: return ring[k % nn]
		var gr: Array = []
		for i in a + 1:
			var col: Array = []
			for j in b + 1:
				if j == 0:
					col.append(ring[i])
				elif i == a:
					col.append(ring[a + j])
				elif j == b:
					col.append(ring[a + b + (a - i)])
				elif i == 0:
					col.append(ring[(nn - j) % nn])
				else:
					var u := float(i) / a
					var v := float(j) / b
					var q: Vector3 = (1.0 - v) * (P.call(i) as Vector3) + v * (P.call(a + b + (a - i)) as Vector3) \
						+ (1.0 - u) * (P.call(nn - j) as Vector3) + u * (P.call(a + j) as Vector3) \
						- ((1.0 - u) * (1.0 - v) * (P.call(0) as Vector3) + u * (1.0 - v) * (P.call(a) as Vector3) \
						+ u * v * (P.call(a + b) as Vector3) + (1.0 - u) * v * (P.call(2 * a + b) as Vector3))
					if apex is Vector3 and rr > 1e-6:
						q += ((apex as Vector3) - c) * clampf(1.0 - q.distance_to(c) / rr, 0.0, 1.0)
					col.append(q)
			gr.append(col)
		sg += 1
		var grp := sg
		var outn := out.normalized()
		for i in a:
			for j in b:
				var ps := [gr[i][j], gr[i + 1][j], gr[i + 1][j + 1], gr[i][j + 1]]
				var nr := _newell(ps)
				if nr.length_squared() < 1e-16:
					continue
				if nr.dot(outn) < 0.0:
					ps = [ps[0], ps[3], ps[2], ps[1]]
					nr = -nr
				nr = nr.normalized()
				ec_face(ps, [nr, nr, nr, nr], zone, g, grp)

	## The lathe round z (EmpireKit's: flat bands) - its ends' poles capped.
	func lathe(x: float, y: float, prof: Array, seg := 16) -> void:
		ec_group()
		super.lathe(x, y, prof, seg)
		ec_group()

	func loft(sections: Array, zone_of: Callable, cap_front := true, cap_back := true) -> void:
		ec_group()
		var rings: Array = []
		for s in sections:
			rings.append(EmpireKit.Mesher.ring(s))
		for k in sections.size() - 1:
			var inner := Vector3(0, (float(sections[k][2]) + float(sections[k][3])) * 0.5, (float(sections[k][0]) + float(sections[k + 1][0])) * 0.5)
			for f in 8:
				var z: int = zone_of.call(k, f)
				if z < 0:
					continue
				var j: int = (f + 1) % 8
				quad(rings[k][f], rings[k][j], rings[k + 1][j], rings[k + 1][f], z, inner)
		for e in ([0] if cap_front else []) + ([sections.size() - 1] if cap_back else []):
			ec_cap(rings[e], EmpireKit.IRON if e > 0 else maxi(int(zone_of.call(0, 2)), 0), Vector3(0, 0, -1.0 if e == 0 else 1.0))
		ec_group()

	func round_loft(sections: Array, seg: int, zone_of: Callable) -> void:
		ec_group()
		var rings: Array = []
		for s in sections:
			var ring: Array = []
			for i in seg:
				var a := TAU * i / seg
				ring.append(Vector3(cos(a) * float(s[1]), sin(a) * float(s[2]) + float(s[3]), float(s[0])))
			rings.append(ring)
		for k in sections.size() - 1:
			var inner := Vector3(0, (float(sections[k][3]) + float(sections[k + 1][3])) * 0.5, (float(sections[k][0]) + float(sections[k + 1][0])) * 0.5)
			for i in seg:
				var j: int = (i + 1) % seg
				quad(rings[k][i], rings[k][j], rings[k + 1][j], rings[k + 1][i], int(zone_of.call(k, i)), inner)
		for e in [0, sections.size() - 1]:
			ec_cap(rings[e], int(zone_of.call(mini(e, sections.size() - 2), 0)), Vector3(0, 0, -1.0 if e == 0 else 1.0))
		ec_group()

	## A slab cut to an outline: its top and bottom grid-filled (an odd outline gets a point in its longest side's
	## middle), quads round its rim.
	func slab(pts: PackedVector2Array, xf: Transform3D, t: float, zone: int, edge: int) -> void:
		ec_group()
		if Geometry2D.convex_hull(pts).size() < pts.size() + 1:   # (a ragged outline - a tattered sail: its faces from its triangles, each 3 quads)
			var idx := Geometry2D.triangulate_polygon(pts)
			var u := xf.basis.y.normalized() * t * 0.5
			var p3: Array = []
			var c := Vector3.ZERO
			for q in pts:
				p3.append(xf * Vector3(q.x, 0, q.y))
				c += p3[p3.size() - 1]
			c /= maxf(1.0, pts.size())
			for i in range(0, idx.size(), 3):
				var a: Vector3 = p3[idx[i]]
				var b: Vector3 = p3[idx[i + 1]]
				var e: Vector3 = p3[idx[i + 2]]
				var m3 := (a + b + e) / 3.0
				tri(a + u, b + u, e + u, zone, m3 - u)
				tri(a - u, b - u, e - u, zone, m3 + u)
			for i in pts.size():
				var a: Vector3 = p3[i]
				var b: Vector3 = p3[(i + 1) % pts.size()]
				quad(a - u, b - u, b + u, a + u, edge, c)
			ec_group()
			return
		var ol := PackedVector2Array(pts)
		if ol.size() % 2 != 0:
			var best := 0
			for i in ol.size():
				if ol[i].distance_to(ol[(i + 1) % ol.size()]) > ol[best].distance_to(ol[(best + 1) % ol.size()]):
					best = i
			ol.insert(best + 1, (ol[best] + ol[(best + 1) % ol.size()]) * 0.5)
		var up := xf.basis.y.normalized() * t * 0.5
		var lo: Array = []
		var hi: Array = []
		var mid := Vector3.ZERO
		for q in ol:
			var v := xf * Vector3(q.x, 0, q.y)
			lo.append(v - up)
			hi.append(v + up)
			mid += v
		mid /= maxf(1.0, ol.size())
		ec_cap(hi, zone, up)
		ec_cap(lo, zone, -up)
		for i in ol.size():
			var j := (i + 1) % ol.size()
			quad(lo[i], lo[j], hi[j], hi[i], edge, mid)
		ec_group()

	# --- out --------------------------------------------------------------------------------------------------------

	## Each object's edges made sharp where its faces' normals met unlike (the old kit's shading), once.
	func _finalize(o: Dictionary) -> void:
		if o.get("_done", false):
			return
		o["_done"] = true
		var f: PackedInt32Array = o["f"]
		var fn: PackedVector3Array = o["_fn"]
		var sgs: PackedInt32Array = o["_sg"]
		var seen := {}
		for fi in f.size() / 4:
			for s in 4:
				var a := f[fi * 4 + s]
				var b := f[fi * 4 + (s + 1) % 4]
				var k := Vector2i(mini(a, b), maxi(a, b))
				if not seen.has(k):
					seen[k] = [fi, s]
					continue
				var o2: Array = seen[k]
				var fj: int = o2[0]
				var sj: int = o2[1]
				if sgs[fi] != 0 and sgs[fi] == sgs[fj]:
					continue
				# (the other face runs b -> a: its corner at a is sj + 1, at b sj)
				var na_i := fn[fi * 4 + s]
				var nb_i := fn[fi * 4 + (s + 1) % 4]
				var nb_j := fn[fj * 4 + sj]
				var na_j := fn[fj * 4 + (sj + 1) % 4]
				if na_i.dot(na_j) < CREASE or nb_i.dot(nb_j) < CREASE:
					var e := ECO.edge(o, k.x, k.y)
					ECO.set_edge(o, k.x, k.y, int(e["k"]), e["c"], int(e["s"]) | ECO.SHARP)

	## The objects, clean (no recording keys): [ECO...] with their parts (`_part` kept as "part").
	func ec_objects() -> Array:
		var out: Array = []
		for o: Dictionary in objs:
			if (o["f"] as PackedInt32Array).is_empty():
				continue
			_finalize(o)
			out.append(clean(o))
		return out

	static func clean(o: Dictionary) -> Dictionary:
		var c := {}
		for k in o:
			if not str(k).begins_with("_"):
				c[k] = o[k]
		c["part"] = str(o.get("_part", ""))
		return c

	## Faces `drop` ({object index: {face: true}}) taken out of the cages (a cargo hatch's way cleared).
	func ec_drop(drop: Dictionary) -> void:
		for oi: int in drop:
			var o: Dictionary = objs[oi]
			var gone: Dictionary = drop[oi]
			var f: PackedInt32Array = o["f"]
			var nf := PackedInt32Array()
			var keys := ["fm", "fa", "_sg"]
			var kept := {"fm": PackedInt32Array(), "fa": PackedColorArray(), "_sg": PackedInt32Array()}
			var fn := PackedVector3Array()
			var fuv := PackedFloat32Array()
			var has_uv := o.get("fuv") is PackedFloat32Array
			for fi in f.size() / 4:
				if gone.has(fi):
					continue
				nf.append_array(f.slice(fi * 4, fi * 4 + 4))
				for k: String in keys:
					kept[k].append(o[k][fi])
				fn.append_array((o["_fn"] as PackedVector3Array).slice(fi * 4, fi * 4 + 4))
				if has_uv:
					fuv.append_array((o["fuv"] as PackedFloat32Array).slice(fi * 8, fi * 8 + 8))
			o["f"] = nf
			for k: String in keys:
				o[k] = kept[k]
			o["_fn"] = fn
			if has_uv:
				o["fuv"] = fuv
			var e: Dictionary = o["e"]
			var used := {}
			for fi in nf.size() / 4:
				for s in 4:
					var a := nf[fi * 4 + s]
					var b := nf[fi * 4 + (s + 1) % 4]
					used[Vector2i(mini(a, b), maxi(a, b))] = true
			for k: Vector2i in e.keys():
				if not used.has(k):
					e.erase(k)
			var dir := {}
			for fi in nf.size() / 4:
				for s in 4:
					dir[Vector2i(nf[fi * 4 + s], nf[fi * 4 + (s + 1) % 4])] = true
			o["_dir"] = dir
			_loose_off(o)
		_out = []

	## Object o's points no face has any more taken out (after ec_drop: none left floating in Edit mode).
	func _loose_off(o: Dictionary) -> void:
		var p: PackedVector3Array = o["p"]
		var f: PackedInt32Array = o["f"]
		var map := PackedInt32Array()
		map.resize(p.size())
		map.fill(-1)
		for i in f:
			map[i] = 0
		var np := PackedVector3Array()
		var npf := PackedByteArray()
		var pf: PackedByteArray = o.get("pf", PackedByteArray())
		for i in p.size():
			if map[i] == 0:
				map[i] = np.size()
				np.append(p[i])
				if i < pf.size():
					npf.append(pf[i])
		if np.size() == p.size():
			return
		for i in f.size():
			f[i] = map[f[i]]
		o["p"] = np
		o["pf"] = npf
		o["f"] = f
		var e := {}   # (their order kept: an edge's controls run the same way)
		for k: Vector2i in o["e"]:
			e[Vector2i(map[k.x], map[k.y])] = o["e"][k]
		o["e"] = e
		var dir := {}
		for k: Vector2i in o["_dir"]:
			dir[Vector2i(map[k.x], map[k.y])] = true
		o["_dir"] = dir

	## The whole as the old Mesher's arrays (triangles, no index: vertex, normal, colour - the face's `fa` - and uv: the
	## face's 0..1, a roundel's its disc's), meshed by the shared mesher. `ranges` tells which object's (and face's)
	## each triangle is.
	func arrays() -> Array:
		if not _out.is_empty():
			return _out
		var tA := Time.get_ticks_usec()
		var V := PackedVector3Array()
		var N := PackedVector3Array()
		var C := PackedColorArray()
		var U := PackedVector2Array()
		ranges = []
		if not has_meta("primed"):   # (else prime() met them: ONE group over every recorder's objects - a group a recorder, waited on inside the pool, starved it)
			_mesh_objects()
		var res: Array = get_meta("res")
		remove_meta("res")
		remove_meta("primed")
		stats["wall_us"] = Time.get_ticks_usec() - tA
		for oi in objs.size():
			if res[oi] == null:
				continue
			var o: Dictionary = objs[oi]
			var r: Dictionary = res[oi][0]
			stats["fin_us"] += int(res[oi][1])
			stats["mesh_us"] += int(res[oi][2])
			for pk in (r["stats"].get("parts", {}) as Dictionary):
				stats["m_" + str(pk)] = int(stats.get("m_" + str(pk), 0)) + int(r["stats"]["parts"][pk])
			if str(r.get("error", "")) != "":
				push_error("ship_ec: %s: %s" % [o["id"], r["error"]])
				continue
			var t0 := V.size() / 3
			var tf := PackedInt32Array()
			var per := 2 << (2 * int(r["stats"]["level"]))   # (triangles a face: 2 * 4^level)
			var own_uv := o.get("fuv") is PackedFloat32Array
			for s: Dictionary in r["surfaces"]:
				var arr: Array = s["arrays"]
				var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
				var vn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
				var vc: PackedColorArray = arr[Mesh.ARRAY_COLOR]
				var vu: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV] if own_uv else arr[Mesh.ARRAY_TEX_UV2]
				var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
				var faces: PackedInt32Array = s["faces"]
				var base := V.size()
				V.resize(base + idx.size())
				N.resize(base + idx.size())
				C.resize(base + idx.size())
				U.resize(base + idx.size())
				for k in idx.size():
					var q := idx[k]
					V[base + k] = vp[q]
					N[base + k] = vn[q]
					C[base + k] = vc[q]
					U[base + k] = vu[q]
				if o.has("_disc"):   # (a roundel: UV polar-true - the patch's own bends the emblem near its rim)
					var dm: Vector3 = o["_disc"][0]
					var dr: Vector3 = o["_disc"][1]
					var du: Vector3 = o["_disc"][2]
					for k in idx.size():
						var w := V[base + k] - dm
						U[base + k] = Vector2(0.5 + 0.5 * w.dot(dr), 0.5 - 0.5 * w.dot(du))
				for t in idx.size() / 3:
					tf.append(faces[t / per])
			ranges.append([oi, t0, V.size() / 3, tf])
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		out[Mesh.ARRAY_VERTEX] = V
		out[Mesh.ARRAY_NORMAL] = N
		out[Mesh.ARRAY_COLOR] = C
		out[Mesh.ARRAY_TEX_UV] = U
		_out = out
		stats["out_us"] += Time.get_ticks_usec() - tA
		return out

	## Every object finalized and meshed, on the workers (the results in meta "res": [result, finalize µs, mesh µs] each).
	func _mesh_objects() -> void:
		var res: Array = []
		res.resize(objs.size())
		set_meta("res", res)
		var salt := _salt()
		var jobs: Array = []
		for oi in objs.size():
			if not (objs[oi]["f"] as PackedInt32Array).is_empty():
				jobs.append(oi)
		var one := func(i: int) -> void:
			_mesh_one(int(jobs[i]), res, salt)
		CACHE.busy()
		if jobs.size() > 1 and OS.get_thread_caller_id() == OS.get_main_thread_id():
			WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, jobs.size(), -1, true, "Ship cages"))
		else:   # (on a worker: one after another - a Jobs task waiting on a group inside the pool starved it)
			for i in jobs.size():
				one.call(i)

	## The versions a mesh's cache key holds (read on the calling thread: a worker's load() of a script deadlocked).
	static func _salt() -> String:
		return "%d|%d" % [ECO.mesher_v(), MESH.table_version()]

	func _mesh_one(oi: int, res: Array, salt: String) -> void:
		var o: Dictionary = objs[oi]
		var tF := Time.get_ticks_usec()
		_finalize(o)
		var tM := Time.get_ticks_usec()
		res[oi] = [_meshed(o, _mesh_level(o), salt), tM - tF, Time.get_ticks_usec() - tM]

	## The level object `o` is drawn at (-1: its own): the game's meshes (meta "mesh_level" - ShipKit.finish, ec_rec) of level-2
	## objects are coarser than the cages they come from; Morpheas's are not.
	func _mesh_level(o: Dictionary) -> int:
		return int(get_meta("mesh_level")) if has_meta("mesh_level") and int(o.get("level", 0)) == 2 else -1

	## The object meshed - from the ECurve cache (ec_cache.gd, memory: an object of the same make - a leg, an engine, any
	## design built twice - is meshed once) else made and kept. Any thread; the dictionary is only read.
	static func _meshed(o: Dictionary, level: int, salt: String) -> Dictionary:
		var opts := {"lods": false, "split_material": false}
		if level >= 0:
			opts["level"] = level
		var ctx := HashingContext.new()   # (ECO.key's, with the versions given: nothing loaded on a worker)
		ctx.start(HashingContext.HASH_MD5)
		ctx.update(var_to_bytes(ECO.canonical(o)))
		ctx.update(("|%s|%d" % [salt, level]).to_utf8_buffer())
		var key := ctx.finish().hex_encode()
		var hit: Resource = CACHE.peek(key)
		if hit != null:
			return hit.get_meta("r")
		var made: Dictionary = MESH.mesh_object(o, opts)
		if str(made.get("error", "")) == "":
			var r := Resource.new()
			r.set_meta("r", made)
			CACHE.put(key, r, false)
		return made

	## Part `id`'s own arrays (Morpheas's split build: each part's).
	func part_arrays(id: String) -> Array:
		var whole := arrays()
		var list: Array = []
		for r: Array in ranges:
			if str((objs[int(r[0])] as Dictionary)["_part"]) == id:
				list.append([int(r[1]), int(r[2])])
		return slice(whole, list)

	## The part ids drawn.
	func part_ids() -> Array:
		var seen := {}
		for o: Dictionary in objs:
			if not (o["f"] as PackedInt32Array).is_empty():
				seen[str(o["_part"])] = true
		return seen.keys()

	static func slice(a: Array, spans: Array) -> Array:
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR, Mesh.ARRAY_TEX_UV]:
			var src: Variant = a[ch]
			if src == null:
				continue
			var dst: Variant = src.duplicate()
			dst.resize(0)
			for sp: Array in spans:
				dst.append_array(src.slice(int(sp[0]) * 3, int(sp[1]) * 3))
			out[ch] = dst
		return out

	func commit() -> ArrayMesh:
		var a := arrays()
		var m := ArrayMesh.new()
		if not (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m


## Triangles [from, to) ranges of the arrays `a` joined in order.
static func _slice(a: Array, spans: Array) -> Array:
	return Rec.slice(a, spans)


## The recorders `recs` meshed at once: every object of every recorder in ONE group over the workers (a group each,
## waited on inside the pool, starved it), their arrays() then only assembled.
static func prime(recs: Array) -> void:
	var rs := recs.filter(func(r): return is_rec(r) and (r as Object).get("_out").is_empty())
	var jobs: Array = []   # [recorder, object index]
	var salt := Rec._salt()
	for r: Object in rs:
		var res: Array = []
		res.resize(r.objs.size())
		r.set_meta("res", res)
		r.set_meta("primed", true)
		for oi in r.objs.size():
			if not (r.objs[oi]["f"] as PackedInt32Array).is_empty():
				jobs.append([r, oi])
	var one := func(i: int) -> void:
		var j: Array = jobs[i]
		j[0]._mesh_one(int(j[1]), j[0].get_meta("res"), salt)
	CACHE.busy()
	if jobs.size() > 1 and OS.get_thread_caller_id() == OS.get_main_thread_id():   # (on a worker: serial - a group waited on inside the pool starved it)
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(one, jobs.size(), -1, true, "Ship cages"))
	else:
		for i in jobs.size():
			one.call(i)


static func is_rec(m: Variant) -> bool:
	return m is Object and (m as Object).has_method("ec_part")


# --- the fuselage's skin as a cage (ShipKit.fuselage's, when its design records ECurves) -------------------------

## The skin through `rings` (ShipKit.fuselage's stations' rings, `norms` their normals) as ONE quad object in the core
## (its glass another in the glass recorder): the cargo hatch's opening and the lounge's windows built into it - the
## ring points nearest their edges slid along the skin onto them (the opening's sill and lintel, the windows' glass and
## frame: level, as cut), the faces between left out or glazed - no clipping, no triangles; the nose's tip and the
## transom grid-filled, the stern's doorway a ring of quads round it (the doors-fit rule: nothing cut, no hole left).
## Sets the design's meta "hatch_skin" (["ec", the skin object's index]).
static func fuselage(d: Object, h: Object, rings: Array, norms: Array, hatch: Array, ports: Array, zone_of: Callable, flat: bool, opts: Dictionary) -> void:
	var n: int = h.n
	var S: float = d.S
	var core: Rec = d.core
	var gl: Rec = d.glass
	var R: Array = []
	var NR: Array = []
	for i in rings.size():
		R.append((rings[i] as PackedVector3Array).duplicate())
		NR.append((norms[i] as PackedVector3Array).duplicate())
	var hole := {}
	var fz := {}
	var nfz := 0
	if not hatch.is_empty():
		var js := _snap(h, R, NR, float(hatch[0]), float(hatch[1]), [float(hatch[3]), float(hatch[2])], false)
		if js.size() == 2:
			for i in R.size() - 1:
				var zm := (float(h.st[i]["z"]) + float(h.st[i + 1]["z"])) * 0.5
				if zm > float(hatch[0]) and zm < float(hatch[1]):
					for j in range(js[0], js[1]):
						hole[Vector2i(i, j)] = true
	for pt: Array in ports:
		var y0 := float(pt[2])
		var y1 := float(pt[3])
		var pf: float = ShipKit.PORT_FRAME
		var js := _snap(h, R, NR, float(pt[0]), float(pt[1]), [y1 + pf, y1, y0, y0 - pf], true)
		if js.size() != 4:
			continue
		var posts: Array = ShipKit._mullions(pt)
		for i in R.size() - 1:
			var zm := (float(h.st[i]["z"]) + float(h.st[i + 1]["z"])) * 0.5
			if zm <= float(pt[0]) or zm >= float(pt[1]):
				continue
			var post := false
			for zk: float in posts:
				post = post or absf(zm - zk) < ShipKit.PORT_MULLION
			for j in range(js[0], js[3]):
				var zone: int = EmpireKit.STEEL if j < js[1] or j >= js[2] or post else -2
				fz[Vector2i(i, j)] = zone
				fz[Vector2i(i, n - 1 - j)] = zone
				nfz += 2
	# the skin
	var skin := core.ec_begin_object("skin")
	gl.ec_begin_object("skin_glass")
	for i in R.size() - 1:
		var zm := (float(h.st[i]["z"]) + float(h.st[i + 1]["z"])) * 0.5
		var inner := Vector3(0, (float(h.st[i]["mid"]) + float(h.st[i + 1]["mid"])) * 0.5, zm)
		for j in n:
			var key := Vector2i(i, j)
			if hole.has(key):
				continue
			var j1 := (j + 1) % n
			var a: Vector3 = R[i][j]
			var b: Vector3 = R[i][j1]
			var c: Vector3 = R[i + 1][j1]
			var e: Vector3 = R[i + 1][j]
			var zone: int = fz[key] if fz.has(key) else int(zone_of.call(zm / S, (j + 0.5) / n, (a.y + b.y + c.y + e.y) * 0.25))
			if zone == -1:
				continue
			var rec: Rec = gl if zone == -2 else core
			if flat and zone != -2:
				rec._flat([a, b, c, e], zone, inner)
			else:
				rec.quad_n(a, b, c, e, NR[i][j], NR[i][j1], NR[i + 1][j1], NR[i + 1][j], maxi(zone, 0))
	# the nose's tip: its ring grid-filled (glass where the paint says)
	var s0: Dictionary = h.st[0]
	var r0: Array = Array(R[0])
	for q: Array in cap_quads(r0, Vector3(0, 0, -1)):
		var mid: Vector3 = (q[0][0] + q[0][1] + q[0][2] + q[0][3]) * 0.25
		var t := fposmod(atan2(mid.x, mid.y - float(s0["mid"])) / TAU, 1.0)
		var zone := int(zone_of.call(float(s0["z"]) / S, t, float(s0["mid"])))
		var rec: Rec = gl if zone == -2 else core
		var nr: Vector3 = q[1]
		rec.ec_face(q[0], [nr, nr, nr, nr], maxi(zone, 0), 0.0, 1 << 20)
	# the transom: grid-filled, or a ring of quads round its doorway
	var last: Array = Array(R[R.size() - 1])
	var sl: Dictionary = h.st[h.st.size() - 1]
	var end := Vector3(0, sl["mid"], sl["z"])
	var door: Array = opts.get("door", [])
	var tz := int(opts.get("transom", EmpireKit.IRON))
	if door.is_empty():
		for q: Array in cap_quads(last, Vector3(0, 0, 1)):
			var nr: Vector3 = q[1]
			core.ec_face(q[0], [nr, nr, nr, nr], tz, 0.0, (1 << 20) + 1)
	else:
		for q: Array in door_ring(last, float(door[0]), float(door[2]), float(door[2]) + float(door[1]), end.z):
			core._flat(q, tz, end - Vector3(0, 0, 1))
	core.ec_end_object()
	gl.ec_end_object()
	if not hatch.is_empty():
		d.set_meta("hatch_skin", [core.get_instance_id(), "ec", skin])
	d.set_meta("ec_skin", {"hole": hole.size(), "ported": nfz})


## The ring points of the rings in z0..z1 nearest the heights `ys` (top down) slid along the skin onto them - the same
## points (ring indices) in each, ordered; `both`: the port flank's too (mirrored). The indices (one a height), or [].
static func _snap(h: Object, R: Array, NR: Array, z0: float, z1: float, ys: Array, both: bool) -> Array:
	var n: int = h.n
	var rs: Array = []
	for i in R.size():
		var z := float(h.st[i]["z"])
		if z >= z0 - 0.001 and z <= z1 + 0.001:
			rs.append(i)
	if rs.is_empty():
		return []
	var zm := float(h.st[rs[rs.size() / 2]]["z"])
	var js: Array = []
	var prev := 0
	for y: float in ys:
		var j := clampi(roundi(float(h.t_at(zm, y)) * n), prev + 1, n / 2 - 1)
		js.append(j)
		prev = j
	for i: int in rs:
		var s: Dictionary = h.st[i]
		var z := float(s["z"])
		for k in ys.size():
			var t := float(h.t_at(z, ys[k]))
			R[i][js[k]] = ShipKit.Hull.at(s, t)
			NR[i][js[k]] = h.nrm(z, t)
			if both:
				R[i][n - js[k]] = ShipKit.Hull.at(s, 1.0 - t)
				NR[i][n - js[k]] = h.nrm(z, 1.0 - t)
	return js


## A ring's grid fill (2(a + b) points, a = count / 4): [[4 positions, wound to face `out`], normal]... (`apex`: its
## middle lifted there). Empty for an odd ring.
static func cap_quads(ring: Array, out: Vector3, apex: Variant = null) -> Array:
	var nn := ring.size()
	var res: Array = []
	if nn < 4 or nn % 2 != 0:
		return res
	var c := Vector3.ZERO
	for q: Vector3 in ring:
		c += q
	c /= nn
	var rr := 0.0
	for q: Vector3 in ring:
		rr += q.distance_to(c)
	rr /= nn
	var a := maxi(1, nn / 4)
	var b := nn / 2 - a
	var P := func(k: int) -> Vector3: return ring[k % nn]
	var gr: Array = []
	for i in a + 1:
		var col: Array = []
		for j in b + 1:
			if j == 0:
				col.append(ring[i])
			elif i == a:
				col.append(ring[a + j])
			elif j == b:
				col.append(ring[a + b + (a - i)])
			elif i == 0:
				col.append(ring[(nn - j) % nn])
			else:
				var u := float(i) / a
				var v := float(j) / b
				var q: Vector3 = (1.0 - v) * (P.call(i) as Vector3) + v * (P.call(a + b + (a - i)) as Vector3) \
					+ (1.0 - u) * (P.call(nn - j) as Vector3) + u * (P.call(a + j) as Vector3) \
					- ((1.0 - u) * (1.0 - v) * (P.call(0) as Vector3) + u * (1.0 - v) * (P.call(a) as Vector3) \
					+ u * v * (P.call(a + b) as Vector3) + (1.0 - u) * v * (P.call(2 * a + b) as Vector3))
				if apex is Vector3 and rr > 1e-6:
					q += ((apex as Vector3) - c) * clampf(1.0 - q.distance_to(c) / rr, 0.0, 1.0)
				col.append(q)
		gr.append(col)
	var on := out.normalized()
	for i in a:
		for j in b:
			var ps := [gr[i][j], gr[i + 1][j], gr[i + 1][j + 1], gr[i][j + 1]]
			var nr := Rec._newell(ps)
			if nr.length_squared() < 1e-16:
				continue
			if nr.dot(on) < 0.0:
				ps = [ps[0], ps[3], ps[2], ps[1]]
				nr = -nr
			res.append([ps, nr.normalized()])
	return res


## The transom's quads round a doorway `dw` half wide, from `y0` (its sill) to `y1`, at z: each ring point joined to
## where the line to it from the doorway's middle leaves the doorway - its four corners taken by the ring points nearest
## them (a square opening). [[a, b, c, d]...].
static func door_ring(ring: Array, dw: float, y0: float, y1: float, z: float) -> Array:
	var nn := ring.size()
	var c := Vector3(0, (y0 + y1) * 0.5, z)
	var q: Array = []
	for p: Vector3 in ring:
		var dir := p - c
		var tx := dw / maxf(absf(dir.x), 1e-6)
		var ty := (y1 - y0) * 0.5 / maxf(absf(dir.y), 1e-6)
		q.append(c + dir * minf(tx, ty))
	var taken := {}
	for k: Vector3 in [Vector3(dw, y1, z), Vector3(-dw, y1, z), Vector3(-dw, y0, z), Vector3(dw, y0, z)]:
		var best := -1
		var ang := INF
		for j in nn:
			if taken.has(j):
				continue
			var a := Vector2((ring[j] as Vector3).x - c.x, (ring[j] as Vector3).y - c.y).angle_to(Vector2(k.x - c.x, k.y - c.y))
			if absf(a) < ang:
				ang = absf(a)
				best = j
		taken[best] = true
		q[best] = k
	var out: Array = []
	for j in nn:
		var j1 := (j + 1) % nn
		out.append([ring[j], ring[j1], q[j1], q[j]])
	return out


# --- the design's model --------------------------------------------------------------------------------------------

## A finished design's ECM (§1.2, §10): layer "body" (the hull's part), "part:<id>" a layer each of the others drawn on
## it (engines#0, wings#L, emblem#2...), "glass", and its moving parts ("part:legs#0", "part:door", "part:ramp",
## "part:rams#0", "part:radar") with their pivots ({at, moves, parent}: ShipRig's) placed at rest. Every object neutral.
static func model(d: Object, name := "ship") -> Dictionary:
	var layers := {}
	var order: Array = []
	var stowed: Array = []
	var of := {}      # (a moving part's recorders: the part it's shown with - [its id, folded away in flight])
	for p: Dictionary in d.parts:
		of[p["skin"]] = [str(p.get("of", "hull")), false]
		of[p["m"]] = [str(p.get("of", "hull")), true]
	for w: Array in walk(d):
		var r: Rec = w[0]
		var o0: Dictionary = r.objs[int(w[1])]
		r._finalize(o0)
		var o := Rec.clean(o0)
		if of.has(r):
			o["part"] = of[r][0]
			if of[r][1]:
				stowed.append(str(w[5]))
		var lid: String = w[2]
		if not layers.has(lid):
			var o2: Dictionary = (w[4] as Dictionary).duplicate()
			if not o2.has("part"):
				o2["part"] = "" if lid == "body" or lid == "glass" else lid.trim_prefix("part:")
			layers[lid] = ECM.layer(lid, str(w[3]), [], o2)
			order.append(lid)
		o["id"] = str(w[5])
		o["state"] = ECO.NEUTRAL
		(layers[lid]["objects"] as Array).append(o)
	var ls: Array = []
	for lid in order:
		ls.append(layers[lid])
	var out := ECM.make(name, ls)
	out["stowed"] = stowed   # (objects a ship in flight doesn't show: its legs, ramp, door folded away)
	return out


## Every drawn object of design `d` as the model names it: [[recorder, index in its objs, layer id, layer name, layer
## opts, object id]...] - model() gathers the ECM by it and apply_recipe() finds a recipe's objects by it (the same ids
## Morpheas shows: a variant made there meets the game's objects).
static func walk(d: Object) -> Array:
	var out: Array = []
	var taken := {}
	var put := func(r: Rec, oi: int, lid: String, lname: String, id: String, opts: Dictionary) -> void:
		if taken.has(id):
			var k := 2
			while taken.has("%s.%d" % [id, k]):
				k += 1
			id = "%s.%d" % [id, k]
		taken[id] = true
		out.append([r, oi, lid, lname, opts, id])
	var drawn := func(r: Rec) -> Array:
		var idx: Array = []
		for oi in r.objs.size():
			if not (r.objs[oi]["f"] as PackedInt32Array).is_empty():
				idx.append(oi)
		return idx
	var recs: Array = [d.core]
	if d.has_meta("ec_frame"):
		recs.append(d.get_meta("ec_frame"))
	for r: Rec in recs:
		for oi: int in drawn.call(r):
			var o: Dictionary = r.objs[oi]
			var pid := str(o.get("_part", ""))
			if pid == "hull" or pid == "":
				put.call(r, oi, "body", "Hull", str(o["id"]), {})
			else:
				put.call(r, oi, "part:" + pid, pid, str(o["id"]), {})
	for oi: int in drawn.call(d.glass as Rec):
		put.call(d.glass, oi, "glass", "Glass", "glass/" + str((d.glass as Rec).objs[oi]["id"]).get_file(), {"part": ""})
	var f0: Array = ShipKit.frames(d.parts, {})
	var lids: Array = []
	var count := {}
	for p: Dictionary in d.parts:
		var nm := str(p["name"])
		var kind := {"Leg": "legs", "Ram": "rams"}.get(nm.rstrip("0123456789"), nm.to_lower()) as String
		count[kind] = int(count.get(kind, 0)) + 1
		lids.append(kind)
	var seen := {}
	for i in d.parts.size():
		var p: Dictionary = d.parts[i]
		var kind: String = lids[i]
		var inst := kind if int(count[kind]) == 1 else "%s#%d" % [kind, int(seen.get(kind, 0))]
		seen[kind] = int(seen.get(kind, 0)) + 1
		lids[i] = "part:" + inst
		var par := int(p["parent"])
		var pivot := {"at": p["at"], "moves": p["moves"], "parent": lids[par] if par >= 0 and par < i else ""}
		for r: Rec in [p["skin"], p["m"]]:
			for oi: int in drawn.call(r):
				put.call(r, oi, lids[i], str(p["name"]), inst + "/" + str(r.objs[oi]["id"]).get_file(), {"part": inst, "pivot": pivot, "xf": f0[i]})
	return out


## A variant's recipe (Recipes format 2 - scripts/world/assets/variants.gd) laid on design `d`'s recorders before they're
## meshed (ShipKit.finish): an object it deletes is drawn no more, one it edits is drawn as edited (its cage whole, in
## the part's space), the objects of layers it adds are drawn with the layer of the same id (a new one: the body). The
## code's own build is untouched - the recipe is on top of it.
static func apply_recipe(d: Object, r: Dictionary) -> void:
	if r.is_empty():
		return
	var ov: Dictionary = r.get("overrides", {}) if r.get("overrides") is Dictionary else {}
	var by_layer := {}   # layer id -> a recorder of it (where added objects go)
	for w: Array in walk(d):
		var rec: Rec = w[0]
		if not by_layer.has(str(w[2])):
			by_layer[str(w[2])] = rec
		var id := str(w[5])
		if not ov.has(id):
			continue
		var o: Dictionary = rec.objs[int(w[1])]
		if ov[id] == null:
			o["f"] = PackedInt32Array()   # (deleted: drawn no more - meshing and the model pass empty objects by)
			continue
		rec.objs[int(w[1])] = _as_rec_obj(ov[id], o)
	for al in r.get("added", []):
		if not al is Dictionary:
			continue
		var lid := str(al.get("id", ""))
		var rec: Rec = by_layer.get(lid, d.core)
		for o in al.get("objects", []):
			if o is Dictionary:
				rec.objs.append(_as_rec_obj(o, {"_part": rec.part}))
	for oid in r.get("levels", {}):
		for w: Array in walk(d):
			if str(w[5]) == str(oid):
				(w[0] as Rec).objs[int(w[1])]["level"] = clampi(int(r["levels"][oid]), 0, ECO.MAX_LEVEL)


## An ECurve object from a recipe as a recorder's (its part kept from `was`; finished - no recording left to do).
static func _as_rec_obj(o: Dictionary, was: Dictionary) -> Dictionary:
	var n: Dictionary = (o as Dictionary).duplicate(true)
	n.erase("part")
	n["_part"] = str(was.get("_part", "hull"))
	n["_done"] = true
	n["_fn"] = PackedVector3Array()
	n["_sg"] = PackedInt32Array()
	n["_dir"] = {}
	n["_slots"] = {}
	if not n.has("split_material"):
		n["split_material"] = false
	return n


## A design's numbers (the report's): objects, faces, points, split triangles, caps, discs.
static func stats(d: Object) -> Dictionary:
	var st := {"objects": 0, "faces": 0, "split_tris": 0, "unwelded": 0, "caps": 0, "discs": 0, "mesh_us": 0, "fin_us": 0, "out_us": 0}
	var recs: Array = [d.core, d.glass]
	if d.has_meta("ec_frame"):
		recs.append(d.get_meta("ec_frame"))
	for p: Dictionary in d.parts:
		recs.append(p["skin"])
		recs.append(p["m"])
	for r: Rec in recs:
		for o: Dictionary in r.objs:
			if not (o["f"] as PackedInt32Array).is_empty():
				st["objects"] += 1
		for k in r.stats:
			st[k] = int(st.get(k, 0)) + int(r.stats[k])
	return st
