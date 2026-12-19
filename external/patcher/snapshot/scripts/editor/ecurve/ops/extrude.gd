extends RefCounted
## Extrude faces (E; a double-click on already selected faces, then drag - design §4.7): the selected faces pushed out
## `depth` metres, region by region (faces joined by edges move together; mode "individual": each face on its own) -
## each region's rim edge gets a side quad (corner 0 at the old rim, so its v runs up the side), rim edges' shapes
## copied onto the new rim, sharp flags kept, the sides in the material of the face they rose from. The sides are quads;
## triangles and n-gons are extruded too (since 2026-12-18: _extrude_any - their tops keep their corner count).
## Refused: nothing selected; a positive / negative object left open by it (a neutral one may be open).
##   run(o, sel, {depth: float, mode: "region" | "individual"}) -> {o, sel, error}

const U := preload("res://scripts/editor/ecurve/ops/op_util.gd")
const ECO := U.ECO
const K := U.K


static func run(o: Dictionary, sel: Dictionary, args := {}) -> Dictionary:
	var faces := U.faces_of(o, sel)
	if faces.is_empty():
		return U.fail(o, sel, "Extrude: select faces first")
	var d := float(args.get("depth", 0.1))
	var w := ECO.copy(o)
	if faces.size() > 0 and Array(faces).max() >= ECO.face_count(o):
		var groups: Array = []
		if str(args.get("mode", "region")) == "individual":
			for fi in faces:
				groups.append([fi])
		else:
			groups = U.regions(w, faces)
		var got := _extrude_any(w, groups, d)
		var out0 := U.checked(w, U.faces_sel(w, got), o, sel, "Extrude")
		if out0["error"] == "" and int(o.get("state", 0)) != ECO.NEUTRAL and not ECO.is_closed(w):
			return U.fail(o, sel, "Extrude: refused - a %s object must stay closed" % ("positive" if int(o["state"]) == ECO.POSITIVE else "negative"))
		return out0
	if str(args.get("mode", "region")) == "individual":
		for fi in faces:
			K._extrude_region(w, [fi], d)
		K._compact(w)
	else:
		K.extrude_faces(w, faces, d)
	var out := U.checked(w, U.faces_sel(w, faces), o, sel, "Extrude")
	if out["error"] == "" and int(o.get("state", 0)) != ECO.NEUTRAL and not ECO.is_closed(w):
		return U.fail(o, sel, "Extrude: refused - a %s object must stay closed" % ("positive" if int(o["state"]) == ECO.POSITIVE else "negative"))
	return out


## Regions of faces of any corner count pushed out `d` along their normals (one pass - face indices change once):
## each region's points moved up (new points), its rim's sides quads from the old rim to the new, interior edge records
## moving with their points, rim ones copied up. The extruded faces' new indices.
static func _extrude_any(o: Dictionary, groups: Array, d: float) -> PackedInt32Array:
	var all := ECO.rings(o)
	var change := {}
	var added: Array = []
	var recs: Array = []
	var e: Dictionary = o["e"]
	for rf: Array in groups:
		var p: PackedVector3Array = o["p"]
		var nrm := {}
		var uses := {}
		for fi: int in rf:
			var n := U.normal(o, fi).normalized()
			var c: PackedInt32Array = all[fi]
			for s in c.size():
				nrm[c[s]] = (nrm.get(c[s], Vector3.ZERO) as Vector3) + n
				var k := ECO.ekey(c[s], c[(s + 1) % c.size()])
				uses[k] = int(uses.get(k, 0)) + 1
		var moved := {}
		for q: int in nrm:
			moved[q] = ECO.add_point(o, p[q] + (nrm[q] as Vector3).normalized() * d)
		p = o["p"]
		for k: Vector2i in e.keys():
			if uses.has(k):
				var r: Dictionary = e[k]
				var off := (p[moved[k.x]] - p[k.x] + p[moved[k.y]] - p[k.y]) * 0.5
				var cc := PackedVector3Array()
				for q in (r.get("c", PackedVector3Array()) as PackedVector3Array):
					cc.append(q + off)
				recs.append([moved[k.x], moved[k.y], int(r.get("k", 0)), cc, int(r.get("s", 0))])
				if int(uses[k]) != 1:
					e.erase(k)
		for fi: int in rf:
			var c: PackedInt32Array = all[fi]
			var r := PackedInt32Array()
			for q in c:
				r.append(moved[q])
			change[fi] = r
			for s in c.size():
				var a := c[s]
				var b := c[(s + 1) % c.size()]
				if int(uses[ECO.ekey(a, b)]) == 1:
					added.append([PackedInt32Array([a, b, moved[b], moved[a]]), ECO.face_slot(o, fi)])
	for m: Array in recs:
		ECO.set_edge(o, m[0], m[1], m[2], m[3], m[4])
	var map: PackedInt32Array = U.set_faces(o, change, added)["map"]
	var out := PackedInt32Array()
	for rf: Array in groups:
		for fi: int in rf:
			out.append(map[fi])
	U.compact(o)
	return out
