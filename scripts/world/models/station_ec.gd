extends RefCounted
## The stations, their ports, the ships' insides and the landing fields as spline cages (track S2 - always: the switch
## "station_ec" is gone, 2026-12-10). Every look of the family draws through EmpireKit.Mesher; `mesher(part)` gives one -
## ship_cage.gd's `Rec` (the ships' recorder: rings of 8 on arcs, sharp creases, poles as 2 x 2 grids, flat faces in a
## "flat" object at level 0, then meshed by the shared ECurve mesher into the very arrays the old Mesher gave, at
## ship_cage.GAME_LEVEL for the game). Only a split build (Morpheas's pieces cut by triangle) asks the plain Mesher
## (`ec` false). So every contract the game reads - pads, lifts, the solid parts (push_out / cam_hit), docking, rooms, doors, collision, sockets and joints
## - is the same data as before: only how the drawn mesh is made changes.
## Layers (§10): "body" the station's core (its hub) / a room-less shell, "part:<module>#n" each module, ring, arm,
## platform, pad, port...; the insides "part:rooms#<name>" one a room (the shell its own "body"); "glass".
## `model(name, recs)` gathers the recorders' objects into an ECM (`ecm`, kept beside the mesh as its meta "ec_model"
## or an "ecm" key in a look's output).
## Plain data; any thread. No class_name (loaded by path - live code).

const SHIP_EC := preload("res://scripts/world/models/ship_ec.gd")
const CAGE := preload("res://scripts/world/models/ship_cage.gd")
const EDITED := preload("res://scripts/world/ecurve/ec_edited.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")

## The layers a station's, a port's, an interior's or a landing field's model may have (§10: "the kit checks that
## every layer the build uses is listed"): ids, a trailing "*" any instance.
const LAYERS := [["body", "Body"], ["glass", "Glass"],
	["part:rooms#*", "Rooms"],
	["part:hub*", "Hub"], ["part:spire*", "Spire"], ["part:ring*", "Ring"], ["part:spokes*", "Spokes"],
	["part:platforms*", "Platforms"], ["part:pads*", "Pads"], ["part:port*", "Ports"], ["part:lamps*", "Lamps"],
	["part:emblems*", "Emblems"], ["part:decor*", "Decoration"], ["part:wings*", "Wings"], ["part:towers*", "Towers"],
	["part:domes*", "Domes"], ["part:arms*", "Arms"], ["part:fins*", "Fins"], ["part:turrets*", "Turrets"],
	["part:beacon*", "Beacon"], ["part:modules*", "Modules"], ["part:docks*", "Docks"], ["part:temple*", "Temple"],
	["part:palace*", "Palace"], ["part:stairs*", "Stairs"], ["part:columns*", "Columns"], ["part:hall*", "Hall"],
	["part:deck*", "Deck"], ["part:field*", "Landing field"], ["part:terminal*", "Terminal"], ["part:leaf*", "Leaves"],
	["part:gate*", "Gate"], ["part:beacons*", "Beacons"], ["part:masts*", "Masts"], ["part:tower*", "Tower"], ["part:markings*", "Markings"], ["part:cockpit*", "Cockpit"], ["part:cargo*", "Cargo"], ["part:lift*", "Lift"], ["part:door*", "Door"], ["part:", "Other parts"]]


## A Mesher for part `part` ("body" / "hull" / "": the body layer): a cage recorder - the plain Mesher only when `ec` is false
## (a split build: Morpheas's pieces cut by triangle).
static func mesher(part := "body", glass := false, ec: Variant = null) -> EmpireKit.Mesher:
	if ec != null and not bool(ec) or not EDITED.cages():   # (the game: the plain Mesher - cages only in Morpheas / an edited asset, ec_edited.gd)
		return EmpireKit.Mesher.new()
	var r: EmpireKit.Mesher = StRec.new(glass)
	r.set_meta("mesh_level", CAGE.GAME_LEVEL)   # (the game's meshes: LodKit decimates them from there)
	r.call("ec_part", part)
	return r


static func is_rec(m: Variant) -> bool:
	return SHIP_EC.is_rec(m)


## What `m` draws from here is part `id`'s (nothing on the old Mesher).
static func part(m: Variant, id: String) -> void:
	if is_rec(m):
		(m as Object).call("ec_part", id)


## A new group of welded points on `m` (nothing on the old Mesher).
static func group(m: Variant) -> void:
	if is_rec(m):
		(m as Object).call("ec_group")


## The layer id a recorder's part goes to.
static func layer_of(pid: String) -> String:
	if pid in ["", "hull", "body", "hub"]:
		return "body"
	if pid == "glass":
		return "glass"
	return "part:" + pid


## Whether `layer_id` is one LAYERS allows.
static func layer_allowed(layer_id: String) -> bool:
	for d: Array in LAYERS:
		var pat := str(d[0])
		if layer_id == pat or pat.ends_with("*") and layer_id.begins_with(pat.trim_suffix("*")) or pat.ends_with(":") and layer_id.begins_with(pat):
			return true
	return false


## The recorders `recs` ([Rec | [Rec, {glass: bool, names: {part id: layer name}}]...]) as one ECM (§1.2, §10): a
## layer each part drawn ("body", "part:<id>", "glass"), every object neutral, ids unique.
static func model(name: String, recs: Array) -> Dictionary:
	var layers := {}
	var order: Array = []
	var taken := {}
	for e: Variant in recs:
		var r: Variant = e[0] if e is Array else e
		var opts: Dictionary = e[1] if e is Array and (e as Array).size() > 1 else {}
		if not is_rec(r):
			continue
		var names: Dictionary = opts.get("names", {})
		for o: Dictionary in (r as Object).call("ec_objects"):
			var pid := str(o["part"])
			var lid := "glass" if bool(opts.get("glass", false)) else layer_of(pid)
			if not layers.has(lid):
				var nm := str(names.get(pid, "Glass" if lid == "glass" else ("Body" if lid == "body" else pid.capitalize())))
				layers[lid] = ECM.layer(lid, nm, [], {"part": "" if lid in ["body", "glass"] else pid})
				order.append(lid)
			var id := str(o["id"])
			if lid == "glass" and not id.begins_with("glass/"):
				id = "glass/" + id.get_file()
			if taken.has(id):
				var k := 2
				while taken.has("%s.%d" % [id, k]):
					k += 1
				id = "%s.%d" % [id, k]
			taken[id] = true
			o["id"] = id
			o["state"] = ECO.NEUTRAL
			(layers[lid]["objects"] as Array).append(o)
	var ls: Array = []
	for lid in order:
		ls.append(layers[lid])
	return ECM.make(name, ls)


## A model's numbers: layers, objects, faces, points.
static func count(ecm: Dictionary) -> Dictionary:
	var n := {"layers": 0, "objects": 0, "faces": 0, "points": 0}
	for L: Dictionary in ecm.get("layers", []):
		n["layers"] += 1
		for o: Dictionary in L["objects"]:
			n["objects"] += 1
			n["faces"] += ECO.face_count(o)
			n["points"] += (o["p"] as PackedVector3Array).size()
	return n


## The recorders' meshing numbers (Rec.stats summed): faces, split triangles, caps, discs, µs meshing / wall.
static func stats(recs: Array) -> Dictionary:
	var st := {}
	for r: Variant in recs:
		if not is_rec(r):
			continue
		var s: Dictionary = (r as Object).get("stats")
		for k in s:
			st[k] = int(st.get(k, 0)) + int(s[k])
	return st


# --- small shared meshes (a pad's deck, its markings, a gateway's stones, the shutters' slats) ----------------------

## A box `s` (its middle at the origin) as a mesh: a 6-quad cage meshed; one a size, kept for
## the run on the main thread (Engine meta "station_ec_meshes").
static func box_mesh(s: Vector3) -> Mesh:
	return _kept("box|%s" % s, func() -> EmpireKit.Mesher:
		var m := mesher("body", false, true)
		m.box(s, Transform3D.IDENTITY, EmpireKit.MAIN)
		return m)


## A cylinder / cone along y (its middle at the origin: `top` radius at +h/2, `bottom` at -h/2), `seg` round, capped.
static func cyl_mesh(top: float, bottom: float, h: float, seg: int) -> Mesh:
	return _kept("cyl|%s|%s|%s|%d" % [top, bottom, h, seg], func() -> EmpireKit.Mesher:
		var m := mesher("body", false, true)
		m.cyl(Vector3(0, -h * 0.5, 0), Vector3(0, h * 0.5, 0), bottom, top, EmpireKit.MAIN, seg)
		return m)


## A flat pane `size` across x, y facing +z (a QuadMesh's place: a window's glass) - one quad.
static func quad_mesh(size: Vector2) -> Mesh:
	return _kept("quad|%s" % size, func() -> EmpireKit.Mesher:
		var m := mesher("glass", true, true)
		m.panel(Vector3.ZERO, Vector3(size.x * 0.5, 0, 0), Vector3(0, size.y * 0.5, 0), EmpireKit.MAIN, Vector3(0, 0, 1))
		return m)


## `make` (-> Mesh) made once a `key` (kept for the run on the main thread: a lift's platform, a door, its leaves - a
## cage costs ~10x the old mesh to make); off the main thread: made every time.
static func cached(key: String, make: Callable) -> Mesh:
	if OS.get_thread_caller_id() != OS.get_main_thread_id():
		return make.call()
	key += EDITED.tag()
	var cache: Dictionary = Engine.get_meta("station_ec_meshes", {})
	if not cache.has(key):
		if cache.size() > 2000:
			cache.clear()
		cache[key] = make.call()
		Engine.set_meta("station_ec_meshes", cache)
	return cache[key]


static func _kept(key: String, make: Callable) -> Mesh:
	key += EDITED.tag()   # (plain and cage builds never serve one another)
	var main := OS.get_thread_caller_id() == OS.get_main_thread_id()
	if main:
		var cache: Dictionary = Engine.get_meta("station_ec_meshes", {})
		if cache.has(key):
			return cache[key]
	var m: EmpireKit.Mesher = make.call()
	var mesh: Mesh = m.commit()
	if main:
		var cache: Dictionary = Engine.get_meta("station_ec_meshes", {})
		if cache.size() > 2000:
			cache.clear()
		cache[key] = mesh
		Engine.set_meta("station_ec_meshes", cache)
	return mesh


## The stations' recorder: ship_cage.gd's Rec, its parts' loose objects kept to ~1200 faces each, and a concave outline's slab (a palace's horns of consecration) drawn as
## its triangulation's triangles paired into convex quads (one face each; a triangle left over 3 quads) - not every
## triangle 3 quads: about a quarter of the faces.
const BUDGET_FACES := 6000

class StRec extends "res://scripts/world/models/ship_cage.gd".Rec:
	## Every object meshed - one after another when this runs on a worker (a station's bake, the insides' dress: a Jobs task waiting
	## on a group of its own inside the pool starved it - the first Cosmos build never ended); on the main thread, over the workers.
	func _mesh_objects() -> void:
		if OS.get_thread_caller_id() == OS.get_main_thread_id():
			super._mesh_objects()
			return
		var res: Array = []
		res.resize(objs.size())
		set_meta("res", res)
		var salt := _salt()
		for oi in objs.size():
			if not (objs[oi]["f"] as PackedInt32Array).is_empty():
				_mesh_one(oi, res, salt)

	## The game's level for a level-2 object: ship_cage.GAME_LEVEL, but a huge build (a palace station: > BUDGET_FACES
	## level-2 faces in all) one level lower - its LodKit chain took minutes at 360k vertices.
	func _mesh_level(o: Dictionary) -> int:
		var lv := super._mesh_level(o)
		if lv < 1:
			return lv
		if not has_meta("l2_faces"):
			var n := 0
			for q: Dictionary in objs:
				if int(q.get("level", 0)) == 2:
					n += (q["f"] as PackedInt32Array).size() / 4
			set_meta("l2_faces", n)
		return lv - 1 if int(get_meta("l2_faces")) > BUDGET_FACES else lv

	## A new group; a part's loose object past ~1200 faces closed - the next its own (the objects meshed a worker each:
	## a palace's sections no longer one long task).
	func ec_group() -> void:
		super.ec_group()
		if cur < 0 and mains.has(part) and (objs[mains[part]]["f"] as PackedInt32Array).size() > 4 * 1200:
			mains.erase(part)

	func slab(pts: PackedVector2Array, xf: Transform3D, t: float, zone: int, edge: int) -> void:
		if pts.size() < 4 or Geometry2D.convex_hull(pts).size() >= pts.size() + 1:
			super.slab(pts, xf, t, zone, edge)
			return
		var idx := Geometry2D.triangulate_polygon(pts)
		if idx.is_empty():
			super.slab(pts, xf, t, zone, edge)
			return
		ec_group()
		var up := xf.basis.y.normalized() * t * 0.5
		var mid := Vector3.ZERO
		for q in pts:
			mid += xf * Vector3(q.x, 0, q.y)
		mid /= pts.size()
		var nt := idx.size() / 3
		var by_edge := {}
		for ti in nt:
			for k in 3:
				var a := idx[ti * 3 + k]
				var b := idx[ti * 3 + (k + 1) % 3]
				var key := Vector2i(mini(a, b), maxi(a, b))
				if not by_edge.has(key):
					by_edge[key] = []
				(by_edge[key] as Array).append(ti)
		var used := {}
		var P := func(i: int) -> Vector3: return xf * Vector3(pts[i].x, 0, pts[i].y)
		for ti in nt:
			if used.has(ti):
				continue
			var done := false
			for k in 3:
				var a := idx[ti * 3 + k]
				var b := idx[ti * 3 + (k + 1) % 3]
				var c := idx[ti * 3 + (k + 2) % 3]
				for tj: int in by_edge[Vector2i(mini(a, b), maxi(a, b))]:
					if tj == ti or used.has(tj):
						continue
					var l := idx[tj * 3] + idx[tj * 3 + 1] + idx[tj * 3 + 2] - a - b
					var q := [pts[a], pts[l], pts[b], pts[c]]
					var sgn := 0.0
					var convex := true
					for m in 4:
						var e1: Vector2 = q[(m + 1) % 4] - q[m]
						var e2: Vector2 = q[(m + 2) % 4] - q[(m + 1) % 4]
						var cr := e1.cross(e2)
						if absf(cr) < 1e-9 or sgn != 0.0 and signf(cr) != sgn:
							convex = false
							break
						sgn = signf(cr)
					if not convex:
						continue
					var ps := [P.call(a), P.call(l), P.call(b), P.call(c)]
					var cm: Vector3 = (ps[0] + ps[1] + ps[2] + ps[3]) * 0.25
					_flat([ps[0] + up, ps[1] + up, ps[2] + up, ps[3] + up], zone, cm - up)
					_flat([ps[0] - up, ps[1] - up, ps[2] - up, ps[3] - up], zone, cm + up)
					used[ti] = true
					used[tj] = true
					done = true
					break
				if done:
					break
			if not done:
				used[ti] = true
				var ta: Vector3 = P.call(idx[ti * 3])
				var tb: Vector3 = P.call(idx[ti * 3 + 1])
				var tc: Vector3 = P.call(idx[ti * 3 + 2])
				var m3 := (ta + tb + tc) / 3.0
				tri(ta + up, tb + up, tc + up, zone, m3 - up)
				tri(ta - up, tb - up, tc - up, zone, m3 + up)
		for i in pts.size():
			var a := xf * Vector3(pts[i].x, 0, pts[i].y)
			var b := xf * Vector3(pts[(i + 1) % pts.size()].x, 0, pts[(i + 1) % pts.size()].y)
			quad(a - up, b - up, b + up, a + up, edge, mid)
		ec_group()
