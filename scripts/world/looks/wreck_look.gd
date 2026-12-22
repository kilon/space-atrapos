extends RefCounted
## A shipwreck's look (sea_wrecks.gd lays them on the sea floor; Morpheas: Ships > Shipwreck): a sea ship's own hull
## (SeaShipLook.make - its kind, its empire) broken where it struck the bottom - the bow half heeled over and dug into
## the sand, the stern half torn away beside it, slewed round and on its beam ends, the mast and its yard fallen across
## the floor - one mesh in the empire's material (EmpireKit "hull"). And the loot strewn round it (`loot`: each kind one
## mesh in vertex colours - FishLook's material - for a MultiMesh): amphorae of wine and oil, crates, copper ingots,
## spilled coins; its treasure chests (a body and a lid hinged at its back).
## Wreck-local: y up (0 the floor), -z where its bow pointed. build(seed, params) - plain data (any thread):
## {hull (arrays), loot {kind: arrays}, chest {body, lid}, layout {pieces [{k, x, z, yaw, tilt}], chests [{x, z, yaw}]},
## made}. No class_name (loaded by path - live code).

const FL := preload("res://scripts/world/looks/fish_look.gd")
const BURY := 0.55             # x its draft: how deep its halves lie in the sand
const SPREAD := 26.0           # m: the loot field's reach round it
const PIECES := {"normal": 22, "rich": 38}
const KINDS := ["amphora", "crate", "ingot", "coins"]
const WEIGHTS := [0.45, 0.25, 0.12, 0.18]
const CLAY := Color(0.62, 0.34, 0.2)
const WOOD := Color(0.36, 0.26, 0.17)
const BRONZE := Color(0.62, 0.42, 0.18)
const GOLD := Color(0.88, 0.68, 0.26)
const COPPER := Color(0.5, 0.3, 0.2)
const GROWTH := Color(0.33, 0.4, 0.26)   # (weed and crust on what's lain there a while)


## params: kind (merchant / ferry / fisher), empire, rich (bool: more loot, three chests), age (0 new .. 1 old: grown over).
static func build(seed: int, params := {}) -> Dictionary:
	var t0 := Time.get_ticks_usec()
	var kind := str(params.get("kind", "merchant"))
	var emp := str(params.get("empire", "minoa"))
	var rich := bool(params.get("rich", false))
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var ship: Dictionary = SeaShipLook.make(kind, emp, seed)
	var hull := _broken(ship["hull"], ship["deck"], kind, rng)
	var loot := {}
	for k: String in KINDS:
		loot[k] = _piece(k, float(params.get("age", 0.5)))
	var chest := _chest()
	var lay := layout(seed, rich, float(ship["deck"]["len"]))
	return {"hull": hull, "loot": loot, "chest": chest, "layout": lay, "deck": ship["deck"],
		"made": {"tris": _tris(hull), "pieces": (lay["pieces"] as Array).size(), "chests": (lay["chests"] as Array).size(), "build_ms": (Time.get_ticks_usec() - t0) / 1000.0}}


## Where the loot lies round a wreck of length `L` (wreck-local x, z on the floor): each piece's kind, place, its turn
## and how it lies (tilt: an amphora on its side); its chests (one, three when it was rich) - the same for its seed.
static func layout(seed: int, rich: bool, L: float) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 31 + 7
	var pieces: Array = []
	for i in int(PIECES["rich" if rich else "normal"]):
		var r := rng.randf()
		var k := 0
		var acc := 0.0
		for j in WEIGHTS.size():
			acc += float(WEIGHTS[j])
			if r <= acc:
				k = j
				break
		# (most along the line it sank on, thinning out round it)
		var z := rng.randf_range(-L * 0.6, L * 0.8) + rng.randfn(0.0, 3.0)
		var x := rng.randfn(0.0, SPREAD * 0.35)
		x = clampf(x, -SPREAD, SPREAD) + (signf(x) * 2.5 if absf(x) < 2.5 else 0.0)
		pieces.append({"k": KINDS[k], "x": x, "z": z, "yaw": rng.randf() * TAU, "tilt": (PI * 0.5 if KINDS[k] == "amphora" and rng.randf() < 0.7 else rng.randf_range(-0.2, 0.2))})
	var chests: Array = []
	for i in (3 if rich else 1 + int(rng.randf() < 0.4)):
		var a := rng.randf() * TAU
		var d := rng.randf_range(5.0, 13.0)
		chests.append({"x": cos(a) * d, "z": sin(a) * d + L * 0.15, "yaw": rng.randf() * TAU})
	return {"pieces": pieces, "chests": chests}


# --- the broken hull ----------------------------------------------------------------------------------------------

## The ship's hull arrays broken in three: bow, stern and the mast (with its yard) - each moved to where it came to lie.
static func _broken(arr: Array, deck: Dictionary, kind: String, rng: RandomNumberGenerator) -> Array:
	var K: Dictionary = SeaShipLook.KINDS.get(kind, SeaShipLook.KINDS["merchant"])
	var L := float(deck["len"])
	var B := float(deck["beam"])
	var draft := float(deck["draft"])
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX] if arr[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if ix.is_empty():
		ix.resize(vs.size())
		for i in vs.size():
			ix[i] = i
	var cut := L * rng.randf_range(-0.05, 0.12)
	var mast_y := float(K["deck"]) + float(K["rail"]) + 0.8
	var t_bow := PackedInt32Array()
	var t_stern := PackedInt32Array()
	var t_mast := PackedInt32Array()
	for t in range(0, ix.size(), 3):
		var c := (vs[ix[t]] + vs[ix[t + 1]] + vs[ix[t + 2]]) / 3.0
		var tri := [ix[t], ix[t + 1], ix[t + 2]]
		var lo := minf(vs[ix[t]].y, minf(vs[ix[t + 1]].y, vs[ix[t + 2]].y))
		var hi := maxf(vs[ix[t]].y, maxf(vs[ix[t + 1]].y, vs[ix[t + 2]].y))
		var mz := float(K["mast_z"])
		var pole := true   # (the mast itself: every corner on its axis)
		for v: int in tri:
			pole = pole and absf(vs[v].x) < 0.4 and absf(vs[v].z - mz) < 0.4
		if pole and hi > mast_y + 1.0:
			t_mast.append_array(tri)
			continue
		if hi > mast_y + 1.0 and hi - lo > float(K["mast_h"]) * 0.3:
			continue   # (the stays, shrouds and braces from the masthead down: parted)
		if c.y > mast_y and absf(c.z - mz) < 1.5 and (c.y > mast_y + 2.5 or absf(c.x) < 0.5):   # (the mast and its yard - not an awning, a cabin, a sternpost)
			t_mast.append_array(tri)
		elif c.z < cut:
			t_bow.append_array(tri)
		else:
			t_stern.append_array(tri)
	var tris := [t_bow, t_stern, t_mast]   # (packed arrays: filled first, then listed - a copy out of an Array doesn't write back)
	var down := draft * BURY
	var bow := Transform3D(Basis(Vector3(0, 0, 1), rng.randf_range(0.35, 0.55)) * Basis(Vector3(1, 0, 0), rng.randf_range(-0.12, -0.05)), Vector3(0, draft - down, -1.0))
	var stern := Transform3D(Basis(Vector3(0, 1, 0), rng.randf_range(0.25, 0.5)) * Basis(Vector3(0, 0, 1), -rng.randf_range(0.6, 0.9)), Vector3(B * 0.35, draft - down * 0.8, 3.5))
	var base := Vector3(0, float(K["deck"]), float(K["mast_z"]))
	var mast := Transform3D(Basis(Vector3(0, 1, 0), rng.randf_range(-0.4, 0.4)) * Basis(Vector3(0, 0, 1), -1.565) * Basis(Vector3(0, 1, 0), PI * 0.5), Vector3(B * 0.6, 0.3, float(K["mast_z"]) - 1.0)) * Transform3D(Basis(), -base)
	var out: Array = []
	for p in 3:
		if (tris[p] as PackedInt32Array).is_empty():
			continue
		var part := _subset(arr, tris[p], [bow, stern, mast][p])
		out = part if out.is_empty() else _merge(out, part)
	return out


## The triangles `tri` (indices into `arr`) as arrays of their own, moved by `xf` (every per-vertex array carried).
static func _subset(arr: Array, tri: PackedInt32Array, xf: Transform3D) -> Array:
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var nv := vs.size()
	var remap := {}
	var order := PackedInt32Array()
	var nix := PackedInt32Array()
	nix.resize(tri.size())
	for i in tri.size():
		var v := tri[i]
		if not remap.has(v):
			remap[v] = order.size()
			order.append(v)
		nix[i] = remap[v]
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if k == Mesh.ARRAY_INDEX or arr[k] == null:
			continue
		var src = arr[k]
		var stride: int = src.size() / nv if nv > 0 else 0
		if stride <= 0 or src.size() != stride * nv:
			continue
		var dst = src.duplicate()
		dst.resize(order.size() * stride)
		for j in order.size():
			for s in stride:
				dst[j * stride + s] = src[order[j] * stride + s]
		out[k] = dst
	var ov: PackedVector3Array = out[Mesh.ARRAY_VERTEX]
	for j in ov.size():
		ov[j] = xf * ov[j]
	out[Mesh.ARRAY_VERTEX] = ov
	if out[Mesh.ARRAY_NORMAL] != null:
		var on: PackedVector3Array = out[Mesh.ARRAY_NORMAL]
		for j in on.size():
			on[j] = (xf.basis * on[j]).normalized()
		out[Mesh.ARRAY_NORMAL] = on
	if out[Mesh.ARRAY_TANGENT] != null:
		var tg: PackedFloat32Array = out[Mesh.ARRAY_TANGENT]
		for j in range(0, tg.size(), 4):
			var v := (xf.basis * Vector3(tg[j], tg[j + 1], tg[j + 2])).normalized()
			tg[j] = v.x
			tg[j + 1] = v.y
			tg[j + 2] = v.z
		out[Mesh.ARRAY_TANGENT] = tg
	out[Mesh.ARRAY_INDEX] = nix
	return out


## Two parts' arrays as one (the same arrays present in both).
static func _merge(a: Array, b: Array) -> Array:
	var n := (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	for k in Mesh.ARRAY_MAX:
		if a[k] == null or b[k] == null:
			continue
		if k == Mesh.ARRAY_INDEX:
			var ix: PackedInt32Array = (a[k] as PackedInt32Array).duplicate()
			for v in (b[k] as PackedInt32Array):
				ix.append(v + n)
			out[k] = ix
		else:
			var x = a[k].duplicate()
			x.append_array(b[k])
			out[k] = x
	return out


static func _tris(arr: Array) -> int:
	if arr.is_empty():
		return 0
	return (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3 if arr[Mesh.ARRAY_INDEX] != null else (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3


# --- the loot -----------------------------------------------------------------------------------------------------

static func _m() -> Dictionary:
	return {"v": PackedVector3Array(), "c": PackedColorArray(), "i": PackedInt32Array(), "L": {}, "rng": RandomNumberGenerator.new()}


## A box (centre, size), coloured `c` - its faces wound as FishLook's makers wind theirs (turned round at the end).
static func _box(m: Dictionary, at: Vector3, size: Vector3, c: Color) -> void:
	var vs: PackedVector3Array = m["v"]
	var cs: PackedColorArray = m["c"]
	var ix: PackedInt32Array = m["i"]
	var h := size * 0.5
	for f in 6:
		var ax := f % 3
		var sg := 1.0 if f < 3 else -1.0
		var n := Vector3.ZERO
		n[ax] = sg
		var u := Vector3.ZERO
		u[(ax + 1) % 3] = 1.0
		var v := n.cross(u)
		var base := vs.size()
		for q: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			vs.append(at + (n + u * q.x + v * q.y) * h)
			cs.append(c)
		ix.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	m["v"] = vs
	m["c"] = cs
	m["i"] = ix


## A loot piece's mesh: an amphora (on its foot, its neck up +y), a crate, an oxhide ingot, a heap of coins - grown
## over by `age`.
static func _piece(k: String, age: float) -> Array:
	var m := _m()
	var crust := func(c: Color, p: Vector3) -> Color:
		var g := 0.5 + 0.5 * sin(p.x * 23.0 + p.y * 17.0) * sin(p.z * 19.0 - p.y * 11.0)
		return c.lerp(GROWTH, clampf(g * age * 0.7, 0.0, 0.6))
	match k:
		"amphora":
			var spine: Array = []
			var rad: Array = []
			var prof := [[0.0, 0.02], [0.06, 0.05], [0.2, 0.15], [0.38, 0.19], [0.55, 0.17], [0.68, 0.09], [0.74, 0.055], [0.86, 0.05], [0.9, 0.065]]
			for p: Array in prof:
				spine.append(Vector3(0, p[0], 0))
				rad.append(Vector2(p[1], p[1]))
			FL._tube(m, spine, rad, 16, func(p, t, _a, _n): return crust.call(CLAY.darkened(0.25) if absf(t - 0.45) < 0.04 else CLAY, p), Vector3(0, 0, 1), true)
			for sd: float in [1.0, -1.0]:
				FL._limb(m, [Vector3(sd * 0.05, 0.82, 0), Vector3(sd * 0.13, 0.84, 0), Vector3(sd * 0.16, 0.74, 0), Vector3(sd * 0.12, 0.62, 0)], 0.018, 0.018, CLAY.darkened(0.08), null, 6)
		"crate":
			_box(m, Vector3(0, 0.28, 0), Vector3(0.8, 0.56, 0.6), crust.call(WOOD, Vector3(0.1, 0.2, 0.3)))
			for x: float in [-0.3, 0.3]:
				_box(m, Vector3(x, 0.28, 0), Vector3(0.07, 0.58, 0.62), crust.call(WOOD.darkened(0.35), Vector3(x, 0.5, 0.1)))
		"ingot":
			_box(m, Vector3(0, 0.03, 0), Vector3(0.6, 0.06, 0.38), crust.call(COPPER, Vector3(0.2, 0.1, 0.4)))
			for x: float in [-0.27, 0.27]:
				for z: float in [-0.17, 0.17]:
					_box(m, Vector3(x, 0.03, z), Vector3(0.12, 0.062, 0.1), crust.call(COPPER.darkened(0.1), Vector3(x, 0.2, z)))
		"coins":
			var rng := RandomNumberGenerator.new()
			rng.seed = 5
			for i in 34:
				var a := rng.randf() * TAU
				var r := sqrt(rng.randf()) * 0.24
				var y := 0.004 + maxf(0.0, 0.07 - r * 0.3) * rng.randf()
				var c := GOLD if rng.randf() < 0.7 else Color(0.75, 0.75, 0.72)
				var at := Vector3(cos(a) * r, y, sin(a) * r)
				var tilt := Vector3(rng.randf_range(-0.002, 0.002), 0.004, rng.randf_range(-0.002, 0.002))
				FL._tube(m, [at, at + tilt], [Vector2(0.022, 0.022), Vector2(0.022, 0.022)], 10,
					func(_p, _t, _a, _n): return c, Vector3(1, 0, 0), true)
	return _done(m)


## A treasure chest: its body (on the floor, y up) and its lid (hinged along its back edge at the origin, closed
## lying over +z... turned about x to open).
static func _chest() -> Dictionary:
	var b := _m()
	_box(b, Vector3(0, 0.27, 0), Vector3(0.95, 0.54, 0.6), WOOD.darkened(0.1))
	for x: float in [-0.4, 0.0, 0.4]:
		_box(b, Vector3(x, 0.27, 0), Vector3(0.07, 0.56, 0.62), BRONZE)
	_box(b, Vector3(0, 0.36, 0.305), Vector3(0.12, 0.14, 0.03), GOLD)
	FL._ball(b, Vector3(0, 0.53, 0), Vector3(0.38, 0.03, 0.22), GOLD, 4, 10)   # (its gold, heaped inside)
	var l := _m()
	_box(l, Vector3(0, 0.07, 0.3), Vector3(0.97, 0.14, 0.62), WOOD.darkened(0.05))
	for x: float in [-0.4, 0.0, 0.4]:
		_box(l, Vector3(x, 0.07, 0.3), Vector3(0.07, 0.16, 0.64), BRONZE)
	return {"body": _done(b), "lid": _done(l)}


static func _done(m: Dictionary) -> Array:
	var vs: PackedVector3Array = m["v"]
	var ix: PackedInt32Array = m["i"]
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vs
	arrays[Mesh.ARRAY_NORMAL] = FL._normals(vs, ix)
	for t in range(0, ix.size(), 3):
		var k := ix[t + 1]
		ix[t + 1] = ix[t + 2]
		ix[t + 2] = k
	arrays[Mesh.ARRAY_COLOR] = m["c"]
	arrays[Mesh.ARRAY_INDEX] = ix
	return arrays
