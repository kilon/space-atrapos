extends RefCounted
## The characters and their gear as ECurve quad cages (design §3.3 / §3.5 / §10 - track D7), beside the old meshes and
## switched off by default: `USE_EC` over the Engine meta "char_ec" (`on()`, `set_on(b)` - live: the built characters
## are dropped and made again). The kit (kit.gd / poly.gd / the skins / the weapons) builds every part as before; what
## build.gd drew from the merged PolyMeshes (Body, Detail, a gear's mesh) is recorded here as quad cages and meshed by
## the one shared mesher (ec_mesher.gd) - a drop-in at the very end, so every name the game counts on stays (bones,
## materials, nodes `<id> > Rig > Skeleton3D > Body (+Detail)`, clips, tracks) and nothing upstream changes.
## How a merged PolyMesh becomes quads (no n-gon, no triangle, no T-junction):
##   1. points that a face joins with a zero-length edge welded; degenerate faces dropped; a face that would make the
##      cage non-manifold (an edge a third time, wound against its neighbour) gets points of its own;
##   2. triangles paired into quads across the edges they share (same material and shading, flat enough, convex);
##   3. parity: an odd face (a lone triangle, a pentagon a bisect left) is joined to the nearest other odd face (or an
##      open rim) by a path across the faces between, each edge on the path split at its middle - every face then has an
##      even count of corners and the shared middles mean no T-junction;
##   4. each even face cut into quads: a strip of rungs across it (no new point), else a fan of quads round its middle.
## Shading as the old: an edge is sharp where it was (the kit's sharp edges), where a flat face meets another face, and
## smooth elsewhere; an object holding smooth faces is `smooth` (the cubic patches when its level is raised).
## Objects: each connected piece rigid on one bone goes into that bone's object (`bone`, weight 1), the rest (cloth on
## the chains, the bow's string) into one weighted object (`wb` / `ww` per point, 4 a point, summing to 1). Layers:
## "body" (Body), "detail" (Detail), one a gear ("part:<gear id>"); every object neutral.
## Materials: the face's slot keeps the kit's material name (the surfaces are named by it, drawn with the same
## StandardMaterial3D as before - the names contract); the ECO's `mats` carry the char.* ids (ec_materials) for the
## editor. Plain data; any thread. No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")

## Off by default: the user approves the cages first (Engine meta "char_ec" overrides it, live).
const USE_EC := false
## The level the cages are meshed at (0: the cage's own quads - the old shape exactly; 1+: subdivided, smooth objects
## rounded by the cubic patches).
const LEVEL := 0
## The layers a character's model may have (§10: ids; a trailing "*" any instance).
const LAYERS := [["body", "Body"], ["detail", "Detail"], ["part:*", "Gear"]]
const FLAT_DOT := 0.9998       # two flat triangles paired into one quad only when they lie in one plane (~1.1 deg)
const SMOOTH_DOT := 0.5        # smooth ones up to ~60 deg apart
const BEND := 0.08             # ... and only if the other diagonal is no more than this (of its length) off the shared one
const ONE := 0.999             # a point fully on one bone
## The scripts the cages depend on beyond the android kit (the EC signature hashes them).
const SOURCES := ["res://scripts/world/models/android/ec/char_ec.gd", "res://scripts/world/ecurve/ec_mesher.gd",
	"res://scripts/world/ecurve/ec_object.gd", "res://scripts/world/ecurve/ec_curve.gd"]


## The switch (USE_EC, else the Engine meta "char_ec").
static func on() -> bool:
	return bool(Engine.get_meta("char_ec", USE_EC))


## Switched live: the characters made the other way are dropped (Characters.stale() notices the mode and the people are
## remade by Stage3D.refresh).
static func set_on(b: bool) -> void:
	Engine.set_meta("char_ec", b)
	load("res://scripts/world/models/android/characters.gd").forget()


## The EC build's part of the characters' signature: a hash of SOURCES ("" when off).
static func signature() -> String:
	if not on():
		return ""
	if Engine.has_meta("char_ec_sig"):
		return str(Engine.get_meta("char_ec_sig"))
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_MD5)
	for f: String in SOURCES:
		ctx.update(FileAccess.get_file_as_bytes(f))
	ctx.update(("L%d" % LEVEL).to_utf8_buffer())
	var s := "ec" + ctx.finish().hex_encode().substr(0, 8)
	Engine.set_meta("char_ec_sig", s)
	return s


## The newest of SOURCES' modification times (Characters.stale()).
static func newest() -> int:
	var t := 0
	for f: String in SOURCES:
		t = maxi(t, FileAccess.get_modified_time(f))
	return t


static func forget_signature() -> void:
	if Engine.has_meta("char_ec_sig"):
		Engine.remove_meta("char_ec_sig")


## Whether `layer_id` is one LAYERS allows.
static func layer_allowed(layer_id: String) -> bool:
	for d: Array in LAYERS:
		var pat := str(d[0])
		if layer_id == pat or pat.ends_with("*") and layer_id.begins_with(pat.trim_suffix("*")):
			return true
	return false


# --- the cage ------------------------------------------------------------------------------------------------------

## The merged PolyMesh `pm` (Blender's space; `godot`: turned into Godot's as surfaces(godot) did) as quad cages:
## {objects: [ECO...], names: [PackedStringArray: each object's slot -> the kit's material name], stats}. `layer`: the
## objects' id prefix ("body", "detail", "part:rifle"); `bones`: the skeleton's bone names (a weight on any other
## bone is dropped - as surfaces() did; a point with none goes on the first).
static func cage(pm, layer: String, bones: PackedStringArray, godot := true) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var st := {"in_faces": pm.f.size(), "welded": 0, "dropped": 0, "unwelded": 0, "paired": 0, "odd": 0, "splits": 0,
		"strips": 0, "fans": 0, "bad": 0, "tjunctions": 0, "faces": 0, "points": 0, "objects": 0}
	var P := PackedVector3Array(pm.v)
	if godot:
		for i in P.size():
			var q := P[i]
			P[i] = Vector3(q.x, q.z, -q.y)
	# the weights: 4 a point (indices into `bones`), summing to 1
	var np := P.size()
	var WB := PackedInt32Array()
	var WW := PackedFloat32Array()
	WB.resize(np * 4)
	WW.resize(np * 4)
	_weights(pm, bones, np, WB, WW)
	# the faces
	var F: Array = []              # PackedInt32Array loops
	var FS := PackedByteArray()    # smooth
	var FM := PackedInt32Array()   # slot (the PolyMesh's)
	var FSRC := PackedInt32Array() # the source face (flat faces: its own pieces aren't creased against each other)
	var par := PackedInt32Array()
	par.resize(np)
	for i in np:
		par[i] = i
	var eps2 := 1e-14
	for fi in pm.f.size():
		var lp: PackedInt32Array = pm.f[fi]
		var k := lp.size()
		for j in k:
			var a := lp[j]
			var b := lp[(j + 1) % k]
			if a != b and P[a].distance_squared_to(P[b]) < eps2:
				_union(par, a, b)
				st["welded"] += 1
	var sharp := {}
	for key in pm.sharp:
		var a := _find(par, int(key) >> 32)
		var b := _find(par, int(key) & 0xFFFFFFFF)
		if a != b:
			sharp[_ek(a, b)] = true
	for fi in pm.f.size():
		var lp: PackedInt32Array = pm.f[fi]
		var out := PackedInt32Array()
		for x in lp:
			var r := _find(par, x)
			if out.is_empty() or out[out.size() - 1] != r:
				out.append(r)
		while out.size() > 1 and out[0] == out[out.size() - 1]:
			out.remove_at(out.size() - 1)
		var dup := false
		var seen := {}
		for x in out:
			if seen.has(x):
				dup = true
			seen[x] = true
		if out.size() < 3 or dup or _newell_of(P, out).length_squared() < 1e-20:
			st["dropped"] += 1
			continue
		F.append(out)
		FS.append(pm.fs[fi] if fi < pm.fs.size() else 0)
		FM.append(pm.fm[fi] if fi < pm.fm.size() else 0)
		FSRC.append(fi)
	# manifold, wound alike: a face that would break it gets points of its own
	var dir := {}
	var und := {}
	for fi in F.size():
		var lp: PackedInt32Array = F[fi]
		var k := lp.size()
		var bad := false
		for j in k:
			var a := lp[j]
			var b := lp[(j + 1) % k]
			if dir.has(Vector2i(a, b)) or int(und.get(_ek(a, b), 0)) >= 2:
				bad = true
				break
		if bad:
			st["unwelded"] += 1
			var fresh := PackedInt32Array()
			for x in lp:
				fresh.append(_copy_point(P, WB, WW, x))
			F[fi] = fresh
			lp = fresh
		for j in k:
			var a := lp[j]
			var b := lp[(j + 1) % k]
			dir[Vector2i(a, b)] = fi
			und[_ek(a, b)] = int(und.get(_ek(a, b), 0)) + 1
	# (2) triangles paired into quads
	_pair_triangles(P, F, FS, FM, FSRC, sharp, dir, st)
	# (3) parity: odd faces joined by split edges
	_parity(P, WB, WW, F, sharp, st)
	# (4) even faces cut into quads
	var Q := PackedInt32Array()     # 4 a quad
	var QS := PackedByteArray()
	var QM := PackedInt32Array()
	var QSRC := PackedInt32Array()
	for fi in F.size():
		var lp: PackedInt32Array = F[fi]
		var quads := _quadify(P, WB, WW, lp, st)
		for q: PackedInt32Array in quads:
			Q.append_array(q)
			QS.append(FS[fi])
			QM.append(FM[fi])
			QSRC.append(FSRC[fi])
	# the edges' shading: sharp where it was, where a flat face meets another (not its own pieces)
	var nq := Q.size() / 4
	var users := {}
	for qi in nq:
		for s in 4:
			var k := _ek(Q[qi * 4 + s], Q[qi * 4 + (s + 1) % 4])
			if users.has(k):
				users[k].append(qi)
			else:
				users[k] = PackedInt32Array([qi])
	var hard := {}
	for k: Vector2i in users:
		var us: PackedInt32Array = users[k]
		if us.size() < 2:
			continue
		var a := us[0]
		var b := us[1]
		if sharp.has(k) or ((QS[a] == 0 or QS[b] == 0) and QSRC[a] != QSRC[b]):
			hard[k] = true
	# (5) the objects: each connected piece on its bone, the weighted ones together
	var cp := PackedInt32Array()
	cp.resize(P.size())
	for i in P.size():
		cp[i] = i
	for qi in nq:
		for s in range(1, 4):
			_union(cp, Q[qi * 4], Q[qi * 4 + s])
	var rigid_of := {}   # component root -> bone index (or -1: weighted)
	var used_pt := PackedByteArray()
	used_pt.resize(P.size())
	for qi in nq:
		for s in 4:
			used_pt[Q[qi * 4 + s]] = 1
	for i in P.size():
		if not used_pt[i]:
			continue
		var r := _find(cp, i)
		var b := WB[i * 4] if WW[i * 4] >= ONE else -1
		if not rigid_of.has(r):
			rigid_of[r] = b
		elif int(rigid_of[r]) != b:
			rigid_of[r] = -1
	var groups := {}   # object key -> PackedInt32Array of quads
	for qi in nq:
		var b: int = rigid_of[_find(cp, Q[qi * 4])]
		var key := bones[b] if b >= 0 and b < bones.size() else "skinned"
		if not groups.has(key):
			groups[key] = PackedInt32Array()
		groups[key].append(qi)
	var objects: Array = []
	var names: Array = []
	var keys := groups.keys()
	keys.sort()
	for key: String in keys:
		var qs: PackedInt32Array = groups[key]
		var o := ECO.make("%s/%s" % [layer, key], key, PackedStringArray(), LEVEL)
		var remap := {}
		var p := PackedVector3Array()
		var f := PackedInt32Array()
		var fm := PackedInt32Array()
		var slot_of := {}
		var mn := PackedStringArray()
		var mids := PackedStringArray()
		var smooth := false
		var pts := PackedInt32Array()
		for qi in qs:
			for s in 4:
				var x := Q[qi * 4 + s]
				if not remap.has(x):
					remap[x] = p.size()
					p.append(P[x])
					pts.append(x)
				f.append(remap[x])
			var sl := QM[qi]
			if not slot_of.has(sl):
				slot_of[sl] = mn.size()
				var nm: String = pm.mats[sl] if sl < pm.mats.size() else "default"
				mn.append(nm)
				mids.append(mat_id(nm))
			fm.append(slot_of[sl])
			if QS[qi]:
				smooth = true
		var pf := PackedByteArray()
		pf.resize(p.size())
		o["p"] = p
		o["pf"] = pf
		o["f"] = f
		o["fm"] = fm
		o["mats"] = mids
		o["smooth"] = smooth
		o["split_material"] = false   # (normals shared across a change of material, as the old drew them)
		var e := {}
		for qi in qs:
			for s in 4:
				var a := Q[qi * 4 + s]
				var b := Q[qi * 4 + (s + 1) % 4]
				var k := _ek(a, b)
				if hard.has(k):
					var ra: int = remap[a]
					var rb: int = remap[b]
					e[Vector2i(mini(ra, rb), maxi(ra, rb))] = {"k": ECO.LINE, "c": PackedVector3Array(), "s": ECO.SHARP}
		o["e"] = e
		if key != "skinned":
			o["bone"] = key
		else:
			var wb := PackedInt32Array()
			var ww := PackedFloat32Array()
			wb.resize(p.size() * 4)
			ww.resize(p.size() * 4)
			for i in pts.size():
				for c in 4:
					wb[i * 4 + c] = WB[pts[i] * 4 + c]
					ww[i * 4 + c] = WW[pts[i] * 4 + c]
			o["wb"] = wb
			o["ww"] = ww
			o["bones"] = bones
		objects.append(o)
		names.append(mn)
		st["faces"] += qs.size()
		st["points"] += p.size()
	st["objects"] = objects.size()
	st["us"] = Time.get_ticks_usec() - t0
	return {"objects": objects, "names": names, "stats": st}


## A kit material's char.* id (ec_materials' table; "default" for one it doesn't know - never a new number made here).
static func mat_id(name: String) -> String:
	var low := name.to_lower()
	var t: Dictionary = _char_names()
	return "char." + low if t.has(low) else "default"


static func _char_names() -> Dictionary:
	if Engine.has_meta("char_ec_names"):
		return Engine.get_meta("char_ec_names")
	var out := {}
	var path := "res://data/ecurve/char_materials.json"
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else null
	if d is Dictionary:
		for k: String in ((d as Dictionary).get("materials", {}) as Dictionary):
			out[k.to_lower()] = true
	Engine.set_meta("char_ec_names", out)
	return out


static func _weights(pm, bones: PackedStringArray, np: int, WB: PackedInt32Array, WW: PackedFloat32Array) -> void:
	var gi: Array = []      # [bone index, PackedFloat32Array]
	for g in pm.groups:
		var bi := bones.find(str(g))
		if bi >= 0:
			gi.append([bi, pm.groups[g]])
	for i in np:
		var ws: Array = []
		for gw: Array in gi:
			var arr: PackedFloat32Array = gw[1]
			if i < arr.size() and arr[i] > 1e-6:
				ws.append([arr[i], gw[0]])
		if ws.size() > 1:
			ws.sort_custom(func(x, y): return x[0] > y[0])
		var tot := 0.0
		for c in mini(4, ws.size()):
			tot += float(ws[c][0])
		for c in 4:
			if c < ws.size() and tot > 0.0:
				WB[i * 4 + c] = int(ws[c][1])
				WW[i * 4 + c] = float(ws[c][0]) / tot
			else:
				WB[i * 4 + c] = 0
				WW[i * 4 + c] = 0.0
		if ws.is_empty():
			WW[i * 4] = 1.0


static func _copy_point(P: PackedVector3Array, WB: PackedInt32Array, WW: PackedFloat32Array, x: int) -> int:
	P.append(P[x])
	for c in 4:
		WB.append(WB[x * 4 + c])
		WW.append(WW[x * 4 + c])
	return P.size() - 1


## A new point half way along a -> b, its weights the two's averaged (the 4 strongest, summing to 1).
static func _mid_point(P: PackedVector3Array, WB: PackedInt32Array, WW: PackedFloat32Array, pts: Array) -> int:
	var c := Vector3.ZERO
	var acc := {}
	for x: int in pts:
		c += P[x]
		for q in 4:
			var w := WW[x * 4 + q]
			if w > 0.0:
				acc[WB[x * 4 + q]] = float(acc.get(WB[x * 4 + q], 0.0)) + w
	P.append(c / pts.size())
	var ks := acc.keys()
	ks.sort_custom(func(x, y): return acc[x] > acc[y])
	var tot := 0.0
	for q in mini(4, ks.size()):
		tot += acc[ks[q]]
	for q in 4:
		if q < ks.size() and tot > 0.0:
			WB.append(int(ks[q]))
			WW.append(float(acc[ks[q]]) / tot)
		else:
			WB.append(0)
			WW.append(1.0 if q == 0 and ks.is_empty() else 0.0)
	return P.size() - 1


static func _newell_of(P: PackedVector3Array, lp: PackedInt32Array) -> Vector3:
	var n := Vector3.ZERO
	var k := lp.size()
	for j in k:
		var a := P[lp[j]]
		var b := P[lp[(j + 1) % k]]
		n += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return n


static func _ek(a: int, b: int) -> Vector2i:
	return Vector2i(mini(a, b), maxi(a, b))


static func _find(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


static func _union(par: PackedInt32Array, a: int, b: int) -> void:
	var ra := _find(par, a)
	var rb := _find(par, b)
	if ra != rb:
		par[maxi(ra, rb)] = mini(ra, rb)


## (2) Triangles sharing an edge (not sharp; same material and shading) made one quad, best pairs first.
static func _pair_triangles(P: PackedVector3Array, F: Array, FS: PackedByteArray, FM: PackedInt32Array, FSRC: PackedInt32Array,
		sharp: Dictionary, dir: Dictionary, st: Dictionary) -> void:
	var cand: Array = []   # [score, face a, face b, quad]
	for fi in F.size():
		var lp: PackedInt32Array = F[fi]
		if lp.size() != 3:
			continue
		for j in 3:
			var x := lp[j]
			var y := lp[(j + 1) % 3]
			var gi: int = dir.get(Vector2i(y, x), -1)
			if gi <= fi or (F[gi] as PackedInt32Array).size() != 3:
				continue
			if FM[gi] != FM[fi] or FS[gi] != FS[fi] or sharp.has(_ek(x, y)):
				continue
			var p := lp[(j + 2) % 3]
			var g: PackedInt32Array = F[gi]
			var q := -1
			for t in 3:
				if g[t] != x and g[t] != y:
					q = g[t]
			if q < 0:
				continue
			var na := _newell_of(P, lp).normalized()
			var nb := _newell_of(P, g).normalized()
			var d := na.dot(nb)
			if d < (SMOOTH_DOT if FS[fi] else FLAT_DOT):
				continue
			var quad := PackedInt32Array([x, q, y, p])
			var nn := (na + nb).normalized()
			if not _convex(P, quad, nn):
				continue
			# (the mesher cuts a quad along its shorter diagonal: the shape kept only if that's x-y or the two agree)
			var dxy := P[x].distance_to(P[y])
			var dpq := P[p].distance_to(P[q])
			if dpq < dxy:
				var off := ((P[x] + P[y]) * 0.5).distance_to((P[p] + P[q]) * 0.5)
				if off > BEND * dpq:
					continue
			cand.append([d + _square(P, quad), fi, gi, quad])
	cand.sort_custom(func(a, b): return a[0] > b[0])
	var taken := {}
	var gone := {}
	for c: Array in cand:
		var a: int = c[1]
		var b: int = c[2]
		if taken.has(a) or taken.has(b):
			continue
		taken[a] = true
		taken[b] = true
		F[a] = c[3]
		gone[b] = true
		st["paired"] += 1
	if gone.is_empty():
		return
	var nf: Array = []
	var ns := PackedByteArray()
	var nm := PackedInt32Array()
	var nsrc := PackedInt32Array()
	for fi in F.size():
		if gone.has(fi):
			continue
		nf.append(F[fi])
		ns.append(FS[fi])
		nm.append(FM[fi])
		nsrc.append(FSRC[fi])
	F.assign(nf)
	FSRC.resize(0)
	FSRC.append_array(nsrc)
	FS.resize(0)
	FS.append_array(ns)
	FM.resize(0)
	FM.append_array(nm)


## How square a quad is (0..1: its corners' sines, the worst).
static func _square(P: PackedVector3Array, q: PackedInt32Array) -> float:
	var worst := 1.0
	for k in 4:
		var a := P[q[(k + 3) % 4]]
		var b := P[q[k]]
		var c := P[q[(k + 1) % 4]]
		var u := (a - b)
		var v := (c - b)
		var l := u.length() * v.length()
		if l < 1e-20:
			return 0.0
		worst = minf(worst, u.cross(v).length() / l)
	return worst


## The loop `lp` (any size) convex and wound with `n` (a straight corner - a split edge's middle - allowed).
static func _convex(P: PackedVector3Array, lp: PackedInt32Array, n: Vector3) -> bool:
	var k := lp.size()
	for j in k:
		var a := P[lp[(j + k - 1) % k]]
		var b := P[lp[j]]
		var c := P[lp[(j + 1) % k]]
		var u := b - a
		var v := c - b
		var cr := u.cross(v).dot(n)
		if cr < -1e-4 * u.length() * v.length():
			return false
	return true


## (3) Every odd face joined to the nearest other (or to an open rim) by a path of split edges.
static func _parity(P: PackedVector3Array, WB: PackedInt32Array, WW: PackedFloat32Array, F: Array, sharp: Dictionary, st: Dictionary) -> void:
	var users := {}   # edge -> PackedInt32Array faces
	for fi in F.size():
		var lp: PackedInt32Array = F[fi]
		var k := lp.size()
		for j in k:
			var e := _ek(lp[j], lp[(j + 1) % k])
			if users.has(e):
				users[e].append(fi)
			else:
				users[e] = PackedInt32Array([fi])
	var odd := {}
	for fi in F.size():
		if (F[fi] as PackedInt32Array).size() % 2 == 1:
			odd[fi] = true
	st["odd"] = odd.size()
	if odd.is_empty():
		return
	var split := {}   # edge -> true (XOR of the paths)
	var order: Array = odd.keys()
	order.sort()
	for s: int in order:
		if not odd.has(s):
			continue
		odd.erase(s)
		# BFS over the faces from s: the first odd face, or a face with an open rim
		var prev := {s: [-1, Vector2i()]}
		var queue := [s]
		var head := 0
		var end := -1
		var rim := Vector2i(-1, -1)
		while head < queue.size():
			var fi: int = queue[head]
			head += 1
			var lp: PackedInt32Array = F[fi]
			var k := lp.size()
			for j in k:
				var e := _ek(lp[j], lp[(j + 1) % k])
				var us: PackedInt32Array = users[e]
				if us.size() == 1:
					end = fi
					rim = e
					break
				var g := us[0] if us[0] != fi else us[1]
				if prev.has(g):
					continue
				prev[g] = [fi, e]
				if odd.has(g):
					end = g
					break
				queue.append(g)
			if end >= 0:
				break
		if end < 0:
			continue   # (no partner: left odd - _quadify falls back)
		if rim.x >= 0:
			split[rim] = not split.get(rim, false)
		else:
			odd.erase(end)
		var at := end
		while at != s:
			var pv: Array = prev[at]
			var e: Vector2i = pv[1]
			split[e] = not split.get(e, false)
			at = pv[0]
	# the splits: a middle point each, put into both faces' loops
	for e: Vector2i in split:
		if not split[e]:
			continue
		var m := _mid_point(P, WB, WW, [e.x, e.y])
		st["splits"] += 1
		if sharp.has(e):
			sharp[_ek(e.x, m)] = true
			sharp[_ek(m, e.y)] = true
		for fi: int in users[e]:
			var lp: PackedInt32Array = F[fi]
			var k := lp.size()
			for j in k:
				var a := lp[j]
				var b := lp[(j + 1) % k]
				if _ek(a, b) == e:
					lp.insert(j + 1, m)
					break
			F[fi] = lp


## (4) A loop of an even count of points as quads (wound as it): a strip of rungs across it, else a fan round its middle.
static func _quadify(P: PackedVector3Array, WB: PackedInt32Array, WW: PackedFloat32Array, lp: PackedInt32Array, st: Dictionary) -> Array:
	var k := lp.size()
	if k == 4:
		return [lp]
	var n := _newell_of(P, lp).normalized()
	if k % 2 == 0:
		var best: Array = []
		var score := -1.0
		for r in k / 2:
			var qs: Array = []
			var ok := true
			var worst := 1.0
			for i in k / 2 - 1:
				var q := PackedInt32Array([lp[(r + i) % k], lp[(r + i + 1) % k], lp[(r + k - 2 - i) % k], lp[(r + k - 1 - i) % k]])
				if not _convex(P, q, n):
					ok = false
					break
				worst = minf(worst, _square(P, q) + 0.0)
				qs.append(q)
			if ok and worst > score:
				score = worst
				best = qs
		if not best.is_empty() and score > 0.02:
			st["strips"] += 1
			return best
		# a fan of quads round its middle (every other point a spoke)
		var c := _mid_point(P, WB, WW, Array(lp))
		for r in 2:
			var qs: Array = []
			var ok := true
			for i in k / 2:
				var q := PackedInt32Array([c, lp[(r + 2 * i) % k], lp[(r + 2 * i + 1) % k], lp[(r + 2 * i + 2) % k]])
				if not _convex(P, q, n):
					ok = false
					break
				qs.append(q)
			if ok:
				st["fans"] += 1
				return qs
		if not best.is_empty():
			st["strips"] += 1
			return best
		st["bad"] += 1
		var qs: Array = []
		for i in k / 2:
			qs.append(PackedInt32Array([c, lp[(2 * i) % k], lp[(2 * i + 1) % k], lp[(2 * i + 2) % k]]))
		return qs
	# odd and left so (no partner): each corner a quad round the middle, the sides' middles new (T-junctions)
	st["tjunctions"] += 1
	var c := _mid_point(P, WB, WW, Array(lp))
	var mids := PackedInt32Array()
	for j in k:
		mids.append(_mid_point(P, WB, WW, [lp[j], lp[(j + 1) % k]]))
	var out: Array = []
	for j in k:
		out.append(PackedInt32Array([lp[j], mids[j], c, mids[(j + k - 1) % k]]))
	return out


# --- meshing -------------------------------------------------------------------------------------------------------

## The cage `cg` (cage()'s) meshed by the shared mesher (a worker an object) into per-material surfaces as the old
## mesh_node drew them - named by the kit's material, in `order` (the PolyMesh's slots), each vertex's place, normal,
## 4 bones and weights (identical vertices shared): {surfaces: {name: {vertex, normal, bones, weights, index}}, tris, us}.
static func surfaces(cg: Dictionary, bones: PackedStringArray) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var objs: Array = cg["objects"]
	var res: Array = []
	res.resize(objs.size())
	# (the material registry's tables made here first: ec_materials fills Engine metas on first use - not safe from
	# several workers at once)
	var primed := {}
	for o: Dictionary in objs:
		for mid: String in (o["mats"] as PackedStringArray):
			if not primed.has(mid):
				primed[mid] = true
				MESH.number_of(mid)
				MESH.family_of(mid)
	MESH.table_version()
	var one := func(i: int) -> void:
		res[i] = MESH.mesh_object(objs[i], {"lods": false, "bones": bones, "split_material": false})
	if objs.size() > 1:
		var gid := WorkerThreadPool.add_group_task(one, objs.size(), -1, false, "Character cages")
		WorkerThreadPool.wait_for_group_task_completion(gid)
	else:
		for i in objs.size():
			one.call(i)
	var t1 := Time.get_ticks_usec()
	var out := {}
	var welds := {}
	var tris := 0
	for i in objs.size():
		var r: Dictionary = res[i]
		if str(r.get("error", "")) != "":
			push_error("char_ec: %s: %s" % [objs[i]["id"], r["error"]])
			continue
		var o: Dictionary = objs[i]
		var names: PackedStringArray = cg["names"][i]
		var fm: PackedInt32Array = o["fm"]
		var lv := int(r["stats"]["level"])
		var nn := 1 << lv
		var V := (nn + 1) * (nn + 1)
		var per := nn * nn * 6
		var bout: PackedStringArray = r["bones"]
		var bremap := PackedInt32Array()   # (a bone past the skeleton's - none expected - goes on the first)
		for b in bout:
			var x := bones.find(b)
			bremap.append(x if x >= 0 else 0)
		for s: Dictionary in r["surfaces"]:
			var arr: Array = s["arrays"]
			var vp: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
			var vn: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
			var bo: PackedInt32Array = arr[Mesh.ARRAY_BONES] if arr[Mesh.ARRAY_BONES] != null else PackedInt32Array()
			var wo: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS] if arr[Mesh.ARRAY_WEIGHTS] != null else PackedFloat32Array()
			var idx: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
			var faces: PackedInt32Array = s["faces"]
			for fi in faces.size():
				var nm: String = names[fm[faces[fi]]]
				if not out.has(nm):
					out[nm] = {"vertex": PackedVector3Array(), "normal": PackedVector3Array(), "index": PackedInt32Array(),
						"bones": PackedInt32Array(), "weights": PackedFloat32Array()}
					welds[nm] = {}
				var sd: Dictionary = out[nm]
				var wd: Dictionary = welds[nm]
				var loc := PackedInt32Array()
				loc.resize(V)
				for g in V:
					var vi := fi * V + g
					var b4 := PackedInt32Array([0, 0, 0, 0])
					var w4 := PackedFloat32Array([1.0, 0.0, 0.0, 0.0])
					if bo.size() >= (vi + 1) * 4:
						for c in 4:
							b4[c] = bremap[bo[vi * 4 + c]] if bo[vi * 4 + c] < bremap.size() else 0
							w4[c] = wo[vi * 4 + c]
					var key := [vp[vi], vn[vi], b4, w4]
					var at: int = wd.get(key, -1)
					if at < 0:
						at = (sd["vertex"] as PackedVector3Array).size()
						sd["vertex"].append(vp[vi])
						sd["normal"].append(vn[vi])
						sd["bones"].append_array(b4)
						sd["weights"].append_array(w4)
						wd[key] = at
					loc[g] = at
				var ind: PackedInt32Array = sd["index"]
				var base := fi * V
				for t in per:
					ind.append(loc[idx[fi * per + t] - base])
				sd["index"] = ind
				tris += per / 3
	return {"surfaces": out, "tris": tris, "mesh_us": t1 - t0, "us": Time.get_ticks_usec() - t0}


## A skinned MeshInstance3D of the cage (build.gd mesh_node's twin): a surface a material in `order`, the same
## StandardMaterial3D (`mat_of`: Callable(name) -> Material).
static func mesh_node(name: String, mesh_name: String, cg: Dictionary, bones: PackedStringArray, skn: Skin, order: PackedStringArray,
		mat_of: Callable) -> MeshInstance3D:
	var sf := surfaces(cg, bones)
	var surfs: Dictionary = sf["surfaces"]
	var am := ArrayMesh.new()
	am.resource_name = mesh_name
	for mname in order:
		if not surfs.has(mname):
			continue
		var s: Dictionary = surfs[mname]
		if (s["index"] as PackedInt32Array).is_empty():
			continue
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = s["vertex"]
		arr[Mesh.ARRAY_NORMAL] = s["normal"]
		arr[Mesh.ARRAY_BONES] = s["bones"]
		arr[Mesh.ARRAY_WEIGHTS] = s["weights"]
		arr[Mesh.ARRAY_INDEX] = s["index"]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		var si := am.get_surface_count() - 1
		am.surface_set_name(si, mname)
		am.surface_set_material(si, mat_of.call(mname))
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = am
	mi.skin = skn
	mi.skeleton = NodePath("..")
	mi.set_meta("ec_tris", int(sf["tris"]))
	mi.set_meta("ec_us", [int(sf["mesh_us"]), int(sf["us"])])
	return mi


## The model (ECM) of a character's or a gear's cages: `layers` [[layer id, name, cage(), part]...].
static func model(id: String, layers: Array, rig := {}) -> Dictionary:
	var ls: Array = []
	for d: Array in layers:
		var cg: Dictionary = d[2]
		var objs: Array = []
		for o: Dictionary in cg["objects"]:
			var c := o.duplicate()
			c["gen"] = id
			c["part"] = str(d[3]) if d.size() > 3 else ""
			objs.append(c)
		ls.append(ECM.layer(str(d[0]), str(d[1]), objs, {"part": str(d[3]) if d.size() > 3 else ""}))
	var m := ECM.make(id, ls)
	m["rig"] = rig
	return m
