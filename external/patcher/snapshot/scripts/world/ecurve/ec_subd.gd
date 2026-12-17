extends RefCounted
## Catmull-Clark subdivision of a mesh object's polygons (Morpheas's mesh objects - morpheas_mesh_obj.gd: an ECO tagged
## "mesh", its cage a plain polygon mesh; the mesher subdivides it here when Smooth is on, `level` times - Blender's
## Subdivision Surface): each face split into quads round its middle, every point moved to the smooth surface's place.
## Sharp edges (and open rims) are creases: their new points on the line, a point on two of them slides along them, on
## more stays a corner. Faces keep their material slot; quads and n-gons in, quads out. Any thread. No class name:
## `const SUBD := preload("res://scripts/world/ecurve/ec_subd.gd")`.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")


## `o` subdivided `levels` times (a copy: level 0, n-gons gone, every face a quad).
static func catmull_clark(o: Dictionary, levels: int) -> Dictionary:
	var P: PackedVector3Array = o.get("p", PackedVector3Array())
	var faces: Array = []   # PackedInt32Array corners
	var slots := PackedInt32Array()
	var F: PackedInt32Array = o.get("f", PackedInt32Array())
	var FM: PackedInt32Array = o.get("fm", PackedInt32Array())
	for q in F.size() / 4:
		faces.append(F.slice(q * 4, q * 4 + 4))
		slots.append(FM[q] if q < FM.size() else 0)
	var NG: PackedInt32Array = o.get("ng", PackedInt32Array())
	var NGC: PackedInt32Array = o.get("ngc", PackedInt32Array())
	var NGM: PackedInt32Array = o.get("ngm", PackedInt32Array())
	var s := 0
	for i in NGC.size():
		faces.append(NG.slice(s, s + NGC[i]))
		slots.append(NGM[i] if i < NGM.size() else 0)
		s += NGC[i]
	var sharp := {}
	for k: Vector2i in (o.get("e", {}) as Dictionary):
		if int((o["e"][k] as Dictionary).get("s", 0)) & ECO.SHARP:
			sharp[k] = true
	for _l in levels:
		var r := _step(P, faces, slots, sharp)
		P = r[0]
		faces = r[1]
		slots = r[2]
		sharp = r[3]
	var out := ECO.copy(o)
	out["p"] = P
	var pf := PackedByteArray()
	pf.resize(P.size())
	out["pf"] = pf
	var nf := PackedInt32Array()
	for c: PackedInt32Array in faces:
		nf.append_array(c)
	out["f"] = nf
	out["fm"] = slots
	out.erase("ng")
	out.erase("ngc")
	out.erase("ngm")
	out.erase("fuv")
	out.erase("fa")
	var e := {}
	for k: Vector2i in sharp:
		e[k] = {"k": ECO.LINE, "c": PackedVector3Array(), "s": ECO.SHARP}
	out["e"] = e
	out["level"] = 0
	return out


## One step: [points, faces (quads), their slots, sharp edges].
static func _step(P: PackedVector3Array, faces: Array, slots: PackedInt32Array, sharp: Dictionary) -> Array:
	var np := P.size()
	var nf := faces.size()
	# face points
	var fp := PackedVector3Array()
	fp.resize(nf)
	for f in nf:
		var c: PackedInt32Array = faces[f]
		var sum := Vector3.ZERO
		for v in c:
			sum += P[v]
		fp[f] = sum / c.size()
	# edges: key -> index; their faces
	var eidx := {}
	var ekeys: Array = []
	var efaces: Array = []
	for f in nf:
		var c: PackedInt32Array = faces[f]
		for i in c.size():
			var k := ECO.ekey(c[i], c[(i + 1) % c.size()])
			var ei: int = eidx.get(k, -1)
			if ei < 0:
				ei = ekeys.size()
				eidx[k] = ei
				ekeys.append(k)
				efaces.append([])
			(efaces[ei] as Array).append(f)
	var ne := ekeys.size()
	var crease := PackedByteArray()
	crease.resize(ne)
	var ep := PackedVector3Array()
	ep.resize(ne)
	for ei in ne:
		var k: Vector2i = ekeys[ei]
		var fs: Array = efaces[ei]
		var mid := (P[k.x] + P[k.y]) * 0.5
		if fs.size() != 2 or sharp.has(k):
			crease[ei] = 1
			ep[ei] = mid
		else:
			ep[ei] = (P[k.x] + P[k.y] + fp[fs[0]] + fp[fs[1]]) * 0.25
	# per point: its faces, its edges
	var vf: Array = []
	var ve: Array = []
	vf.resize(np)
	ve.resize(np)
	for v in np:
		vf[v] = []
		ve[v] = []
	for f in nf:
		for v in (faces[f] as PackedInt32Array):
			(vf[v] as Array).append(f)
	for ei in ne:
		var k: Vector2i = ekeys[ei]
		(ve[k.x] as Array).append(ei)
		(ve[k.y] as Array).append(ei)
	var vp := PackedVector3Array()
	vp.resize(np)
	for v in np:
		var es: Array = ve[v]
		var n := es.size()
		if n == 0:
			vp[v] = P[v]
			continue
		var cr: Array = []
		for ei: int in es:
			if crease[ei]:
				cr.append(ei)
		if cr.size() > 2:
			vp[v] = P[v]   # (a corner)
		elif cr.size() == 2:
			var a: Vector2i = ekeys[cr[0]]
			var b: Vector2i = ekeys[cr[1]]
			var pa := P[a.y if a.x == v else a.x]
			var pb := P[b.y if b.x == v else b.x]
			vp[v] = (P[v] * 6.0 + pa + pb) / 8.0
		else:
			var fs: Array = vf[v]
			var favg := Vector3.ZERO
			for f in fs:
				favg += fp[f]
			favg /= maxi(fs.size(), 1)
			var ravg := Vector3.ZERO
			for ei in es:
				var k: Vector2i = ekeys[ei]
				ravg += (P[k.x] + P[k.y]) * 0.5
			ravg /= n
			vp[v] = (favg + ravg * 2.0 + P[v] * (n - 3)) / n
	# new points: the old ones moved, then the edges', then the faces'
	var out := PackedVector3Array()
	out.append_array(vp)
	out.append_array(ep)
	out.append_array(fp)
	var nfaces: Array = []
	var nslots := PackedInt32Array()
	var nsharp := {}
	for f in nf:
		var c: PackedInt32Array = faces[f]
		var m := c.size()
		var fi := np + ne + f
		for i in m:
			var v := c[i]
			var e_next: int = np + int(eidx[ECO.ekey(v, c[(i + 1) % m])])
			var e_prev: int = np + int(eidx[ECO.ekey(c[(i - 1 + m) % m], v)])
			nfaces.append(PackedInt32Array([v, e_next, fi, e_prev]))
			nslots.append(slots[f] if f < slots.size() else 0)
	for ei in ne:
		if crease[ei] and sharp.has(ekeys[ei]):
			var k: Vector2i = ekeys[ei]
			nsharp[ECO.ekey(k.x, np + ei)] = true
			nsharp[ECO.ekey(np + ei, k.y)] = true
	return [out, nfaces, nslots, nsharp]
