extends RefCounted
## A city's farmland's look (town_farms.gd lays it out round each city and brings it in near you): its fields - each
## a plot between low dry-stone walls (a gateway in the wall towards the city), its ground draped over the world's
## (ploughed soil in furrows, a crop's rows mounded on the soil, a grass sward under the trees and the vines,
## stubble where it's been cut) and its crop: standing wheat or barley (a canopy of ears over the soil, green to gold
## by its ripeness), vines in rows (a leafy hedge on posts), olive groves (gnarled trunks, silvery crowns); the
## farmhouses (two storeys in the city's own building kit - CosmosTown.Builder - on a stone terrace, a hearth,
## a table, jars and sacks of the harvest in, a bed upstairs) and the farm market (a hall on a terrace, its
## awning over the door, a counter across it, racks of jars and crates, sacks and baskets of produce).
## The fields one material (farm.gdshader: each vertex its colour and its kind - COLOR.a); the buildings the
## town's (CosmosTown.material). Plain data: a worker builds it - `ground` the world's ground under a town-local
## point (x, z) as a town-local point, `c` the planet's middle (town-local: its up).
## No class name (the live-code rule): load("res://scripts/world/looks/farmland_look.gd").
## Edited live in Morpheas (Talos): this file is the "Farmland" entry's source.
##   build(seed, {empire, part, crop})   # part "field" (crop), "farmhouse", "market", "olive"
##   field(fd, ctx)                       # {far, near, trees} - fd {a0, a1, r0, r1, crop, ripe, seed, gate}, ctx {ground, c, soil, cold}
##   olive_tree()                         # mesh arrays (one tree: the groves' instances)
##   farmhouse(emp, seed, drop) / market(emp, seed, drop)   # {arrays, solids, doors, posts}

const SHADER := preload("res://shaders/world/farm.gdshader")
const CELL := 2.0              # m: the fields' ground mesh's cells (4 m let the world's ground show through: bumps up to 0.5 m over its chords)
const LIFT := 0.12             # m: a field's ground over the world's
const GRAIN_H := 0.85          # m: standing grain
const WALL_H := 0.55           # m: a field's wall (stepped over)
const WALL_W := 0.5
const WALL_IN := 0.6           # m: the walls in from a field's edge
const GATE := 6.0              # m: the gateway in a field's wall towards the city
const VINE_GAP := 3.2          # m between the vines' rows
const VINE_LO := 0.55          # m: a vine's leaves from this over the ground...
const VINE_HI := 1.6           # ...to this
const OLIVE_GAP := 8.0         # m between the olive trees
## The kinds of surface (the shader's COLOR.a * KINDS).
enum { SOIL, GRAIN, LEAF, STONE, WOOD, GRASS, ROWS, STUBBLE, VEIN, GLOW, GRAPEK, EAR, STRAWK, METAL, CLOTH, EARTHK }
const KINDS := 16.0
## Colours: the soil (tinted by the world's), wheat, barley, unripe grain, stubble, vines, olives' leaves, trunks,
## the sward, dry stone.
const SOIL_C := Color(0.42, 0.31, 0.21)
const WHEAT := Color(0.95, 0.72, 0.3)
const BARLEY := Color(0.95, 0.83, 0.5)
const GREEN := Color(0.42, 0.54, 0.2)
const STRAW := Color(0.72, 0.62, 0.4)
const VINE := Color(0.27, 0.4, 0.13)
const OLIVE_LEAF := Color(0.42, 0.47, 0.32)
const TRUNK := Color(0.36, 0.31, 0.26)
const SWARD := Color(0.38, 0.44, 0.22)
const DRY_STONE := Color(0.66, 0.62, 0.55)
const POST := Color(0.45, 0.34, 0.22)


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	load("res://scripts/world/looks/surface_tex.gd").ensure()   # (its walls' stones, its wood)
	m.set_shader_parameter("ground_tex", load("res://assets/textures/ground/ground_layers.png"))   # (its soil and turf: the ground's own)
	return m


## The groves' trees' material: the wild trees' (leaf_flora.gdshader).
static func tree_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	load("res://scripts/world/looks/surface_tex.gd").ensure()
	m.shader = load("res://shaders/world/leaf_flora.gdshader")
	return m


## The trees of an orchard: a field of the crop "olives" is olives, figs, pomegranates or almonds, by its seed.
const ORCHARDS := ["olive", "olive", "fig", "olive", "pomegranate", "almond"]
static func orchard(fd: Dictionary) -> String:
	return str(ORCHARDS[absi(int(fd.get("seed", 0)) / 7 + int(fd.get("k", 0))) % ORCHARDS.size()])


static func _fp() -> GDScript:
	return load("res://scripts/world/looks/farm_plants.gd")


# --- The mesh ---------------------------------------------------------------------------------------------------------

## Faces gathered with their colour, kind and UV (metres), normals and tangents (the shader's relief).
class Faces:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var t := PackedFloat32Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()

	func _vert(p: Vector3, nn: Vector3, tan: Vector3, col: Color, u: Vector2) -> int:
		v.append(p)
		n.append(nn)
		var tt := (tan - nn * tan.dot(nn))
		tt = tt.normalized() if tt.length_squared() > 1e-8 else nn.cross(Vector3.RIGHT if absf(nn.x) < 0.9 else Vector3.FORWARD).normalized()
		t.append_array([tt.x, tt.y, tt.z, 1.0])
		c.append(col)
		uv.append(u)
		return v.size() - 1

	## A quad a b c d (round it) facing `out` (its normal flipped to it), its UVs, `col` with `kind` in its alpha.
	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2, col: Color, kind: int, out: Vector3, tan: Vector3) -> void:
		var nrm := (b - a).cross(cc - a)
		if nrm.length_squared() < 1e-12:
			nrm = (cc - a).cross(d - a)
		if nrm.length_squared() < 1e-12:
			return
		nrm = nrm.normalized()
		var flip := nrm.dot(out) < 0.0
		if flip:
			nrm = -nrm
		var k := Color(col.r, col.g, col.b, (kind + 0.25) / KINDS)
		var i0 := _vert(a, nrm, tan, k, ua)
		var i1 := _vert(b, nrm, tan, k, ub)
		var i2 := _vert(cc, nrm, tan, k, uc)
		var i3 := _vert(d, nrm, tan, k, ud)
		# (Godot's front faces wind clockwise seen from the front: (b-a)x(c-a) facing out - emitted a, c, b)
		if not flip:
			idx.append_array([i0, i2, i1, i0, i3, i2])
		else:
			idx.append_array([i0, i1, i2, i0, i2, i3])

	## A triangle lit as facing `nn` whatever its own facing (a leaf: drawn from both sides), its corners' colours.
	func tri(a: Vector3, b: Vector3, cc: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ca: Color, cb: Color, c2: Color, kind: int, nn: Vector3) -> void:
		var al := (kind + 0.25) / KINDS
		var tan := b - a
		var i0 := _vert(a, nn, tan, Color(ca.r, ca.g, ca.b, al), ua)
		_vert(b, nn, tan, Color(cb.r, cb.g, cb.b, al), ub)
		_vert(cc, nn, tan, Color(c2.r, c2.g, c2.b, al), uc)
		idx.append_array([i0, i0 + 1, i0 + 2])

	## A triangle of a solid thing: its corners `p`, UVs, normals `ns`, wound to face them.
	func tris(p: Array, u: Array, col: Color, kind: int, ns: Array) -> void:
		var k := Color(col.r, col.g, col.b, (kind + 0.25) / KINDS)
		var i0 := v.size()
		var tan: Vector3 = p[1] - p[0]
		for i in 3:
			_vert(p[i], ns[i], tan, k, u[i])
		var out := ((p[1] - p[0]) as Vector3).cross(p[2] - p[0]).dot((ns[0] as Vector3) + ns[1] + ns[2]) > 0.0
		idx.append_array([i0, i0 + 2, i0 + 1] if out else [i0, i0 + 1, i0 + 2])

	## A box between `a` and `b` (axis-aligned in the frame `xf`), its faces `kind`.
	func box(xf: Transform3D, a: Vector3, b: Vector3, col: Color, kind: int) -> void:
		var mn := a.min(b)
		var mx := a.max(b)
		var p := []
		for i in 8:
			p.append(xf * Vector3(mx.x if i & 1 else mn.x, mx.y if i & 2 else mn.y, mx.z if i & 4 else mn.z))
		var mid := xf * ((mn + mx) * 0.5)
		for f in [[0, 1, 3, 2], [4, 5, 7, 6], [0, 1, 5, 4], [2, 3, 7, 6], [0, 2, 6, 4], [1, 3, 7, 5]]:
			var q0: Vector3 = p[f[0]]
			var q1: Vector3 = p[f[1]]
			var q2: Vector3 = p[f[2]]
			var q3: Vector3 = p[f[3]]
			var s := (q1 - q0).length()
			var h := (q3 - q0).length()
			quad(q0, q1, q2, q3, Vector2(0, 0), Vector2(s, 0), Vector2(s, h), Vector2(0, h), col, kind, (q0 + q2) * 0.5 - mid, q1 - q0)

	func arrays() -> Array:
		var arr := []
		arr.resize(Mesh.ARRAY_MAX)
		arr[Mesh.ARRAY_VERTEX] = v
		arr[Mesh.ARRAY_NORMAL] = n
		arr[Mesh.ARRAY_TANGENT] = t
		arr[Mesh.ARRAY_COLOR] = c
		arr[Mesh.ARRAY_TEX_UV] = uv
		arr[Mesh.ARRAY_INDEX] = idx
		return arr

	func empty() -> bool:
		return v.is_empty()


## A mesh from `arr` (Faces.arrays) - an empty one if it has none. `lod`: on the automatic LOD system (LodKit - its
## chain made on a worker, put on when ready; the plants, walls, hedges and olives); off for a field's ground, which hugs
## the world's ground by LIFT and must keep every cell.
static func mesh_of(arr: Array, lod := true) -> ArrayMesh:
	var m := ArrayMesh.new()
	if arr.size() == Mesh.ARRAY_MAX and arr[Mesh.ARRAY_VERTEX] != null and not (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		if lod:
			var LK: GDScript = load("res://scripts/world/models/lod_kit.gd")
			if OS.get_thread_caller_id() == OS.get_main_thread_id():
				LK.call("later", m, [arr], 0)
			else:
				var lods: Dictionary = LK.call("lods", arr, 0)
				if not lods.is_empty():
					m = ArrayMesh.new()
					m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, [], lods)
	return m


# --- A field ----------------------------------------------------------------------------------------------------------

## A field (fd: its sector of the ring round the city - a0..a1 radians, r0..r1 m from the city's middle; its crop,
## ripeness 0..1, seed, the gateway's side) on the ground (ctx: ground, c, soil, cold): {far: its ground and standing
## grain (seen from afar), near: its walls, vines and posts (near only), trees: [Transform3D] (its olive trees)}.
static func field(fd: Dictionary, ctx: Dictionary) -> Dictionary:
	var ground: Callable = ctx["ground"]
	var C: Vector3 = ctx.get("c", Vector3(0, -1e7, 0))
	var soil: Color = ctx.get("soil", SOIL_C)
	var a0 := float(fd["a0"])
	var a1 := float(fd["a1"])
	var r0 := float(fd["r0"])
	var r1 := float(fd["r1"])
	var crop := str(fd.get("crop", "fallow"))
	var ripe := float(fd.get("ripe", 1.0))
	var rm := (r0 + r1) * 0.5
	var na := maxi(2, ceili((a1 - a0) * rm / CELL))
	var nr := maxi(2, ceili((r1 - r0) / CELL))
	# The ground's points: a grid over the sector, each on the world's ground (and its up).
	var pts: Array = []
	var ups: Array = []
	for j in nr + 1:
		var r := lerpf(r0, r1, float(j) / nr)
		for i in na + 1:
			var a := lerpf(a0, a1, float(i) / na)
			var g: Vector3 = ground.call(cos(a) * r, sin(a) * r)
			pts.append(g)
			ups.append((g - C).normalized())
	var far := Faces.new()
	var kind := SOIL
	var col := soil
	match crop:
		"wheat", "barley":
			kind = SOIL
		"stubble":
			kind = STUBBLE
			col = STRAW.lerp(soil, 0.25)
		"greens":
			kind = ROWS
		"vines", "olives":
			kind = GRASS
			col = SWARD.lerp(soil, 0.3)
	var uvp := func(i: int, j: int) -> Vector2:   # (metres: across the rows (along the arc), along them (out from the city))
		return Vector2((lerpf(a0, a1, float(i) / na) - a0) * rm, lerpf(r0, r1, float(j) / nr) - r0)   # (from its corner: small numbers - at ~2000 m the shader's patterns lost precision, a texture each triangle)
	# (each point's own normal, from its neighbours: no facets)
	var nms: Array = []
	for j in nr + 1:
		for i in na + 1:
			var e: Vector3 = (pts[j * (na + 1) + mini(i + 1, na)] as Vector3) - (pts[j * (na + 1) + maxi(i - 1, 0)] as Vector3)
			var o: Vector3 = (pts[mini(j + 1, nr) * (na + 1) + i] as Vector3) - (pts[maxi(j - 1, 0) * (na + 1) + i] as Vector3)
			var nn := e.cross(o).normalized()
			nms.append(nn if nn.dot(ups[j * (na + 1) + i]) > 0.0 else -nn)
	var grid := func(f: Faces, lift: float, c: Color, k: int) -> void:
		var b0 := f.v.size()
		var kc := Color(c.r, c.g, c.b, (k + 0.25) / KINDS)
		for j in nr + 1:
			for i in na + 1:
				var q := j * (na + 1) + i
				f._vert((pts[q] as Vector3) + (ups[q] as Vector3) * lift, nms[q], (pts[j * (na + 1) + mini(i + 1, na)] as Vector3) - (pts[j * (na + 1) + maxi(i - 1, 0)] as Vector3), kc, uvp.call(i, j))
		for j in nr:
			for i in na:
				var q := b0 + j * (na + 1) + i
				var up2 := ((pts[q - b0 + 1] as Vector3) - (pts[q - b0] as Vector3)).cross((pts[q - b0 + na + 2] as Vector3) - (pts[q - b0] as Vector3)).dot(ups[q - b0]) > 0.0
				f.idx.append_array([q, q + na + 2, q + 1, q, q + na + 1, q + na + 2] if up2 else [q, q + 1, q + na + 2, q, q + na + 2, q + na + 1])
	# (a point on that ground at m across, m along: the plants stand on the mesh itself)
	var on := func(mx: float, my: float) -> Array:
		var fi := clampf(mx / ((a1 - a0) * rm), 0.0, 0.9999) * na
		var fj := clampf(my / (r1 - r0), 0.0, 0.9999) * nr
		var q := int(fj) * (na + 1) + int(fi)
		fi -= int(fi)
		fj -= int(fj)
		return [((pts[q] as Vector3).lerp(pts[q + 1], fi)).lerp((pts[q + na + 1] as Vector3).lerp(pts[q + na + 2], fi), fj), ups[q]]
	grid.call(far, LIFT, col, kind)
	var kof := func(mx: float, my: float) -> Vector2i:   # (the 16 m block a point's in: m across, m along)
		return Vector2i(floori(mx / BLADE_CHUNK), floori(my / BLADE_CHUNK))
	var canopy := {}   # (block -> Faces: the standing grain seen from afar - near you the plants themselves)
	if crop in ["wheat", "barley"]:
		# The standing grain from afar: a canopy of ears over the soil, its edges closed down to it, in blocks.
		var gc: Color = (WHEAT if crop == "wheat" else BARLEY)
		gc = GREEN.lerp(gc, clampf(ripe, 0.0, 1.0))
		var part := func(i: int, j: int) -> Faces:
			var key: Vector2i = kof.call((float(i) + 0.5) / na * (a1 - a0) * rm, (float(j) + 0.5) / nr * (r1 - r0))
			if not canopy.has(key):
				canopy[key] = Faces.new()
			return canopy[key]
		for j in nr:
			for i in na:
				var q := [j * (na + 1) + i, j * (na + 1) + i + 1, (j + 1) * (na + 1) + i + 1, (j + 1) * (na + 1) + i]
				var P: Array = []
				var up := Vector3.ZERO
				for e in q:
					P.append((pts[e] as Vector3) + (ups[e] as Vector3) * GRAIN_H)
					up += ups[e]
				(part.call(i, j) as Faces).quad(P[0], P[1], P[2], P[3], uvp.call(i, j), uvp.call(i + 1, j), uvp.call(i + 1, j + 1), uvp.call(i, j + 1), gc, GRAIN, up, (P[1] as Vector3) - (P[0] as Vector3))
		var edge := func(f: Faces, e0: int, e1: int, u0: Vector2, u1: Vector2, out: Vector3) -> void:
			var p0: Vector3 = pts[e0]
			var p1: Vector3 = pts[e1]
			var w0: Vector3 = ups[e0]
			var w1: Vector3 = ups[e1]
			f.quad(p0 + w0 * 0.05, p1 + w1 * 0.05, p1 + w1 * GRAIN_H, p0 + w0 * GRAIN_H, Vector2(u0.x + u0.y, 0), Vector2(u1.x + u1.y, 0), Vector2(u1.x + u1.y, GRAIN_H), Vector2(u0.x + u0.y, GRAIN_H), gc * 0.8, GRAIN, out, p1 - p0)
		var mid: Vector3 = pts[(nr / 2) * (na + 1) + na / 2]
		for i in na:
			for jj: int in [0, nr]:
				var e0 := jj * (na + 1) + i
				edge.call(part.call(i, mini(jj, nr - 1)), e0, e0 + 1, uvp.call(i, jj), uvp.call(i + 1, jj), (pts[e0] as Vector3) - mid)
		for j in nr:
			for ii: int in [0, na]:
				var e0 := j * (na + 1) + ii
				var e1 := (j + 1) * (na + 1) + ii
				edge.call(part.call(mini(ii, na - 1), j), e0, e1, uvp.call(ii, j), uvp.call(ii, j + 1), (pts[e0] as Vector3) - mid)
	# Near: the walls round it (a gateway towards the city), the vines' rows on their posts.
	var near := Faces.new()
	var at := func(a: float, r: float) -> Vector3:
		return ground.call(cos(a) * r, sin(a) * r)
	var up_at := func(p: Vector3) -> Vector3:
		return (p - C).normalized()
	var wall_line := func(pp: Array) -> void:
		for k in pp.size() - 1:
			_wall(near, pp[k], pp[k + 1], up_at.call(pp[k]), up_at.call(pp[k + 1]), k == 0, k == pp.size() - 2)
	var ri := r0 + WALL_IN
	var ro := r1 - WALL_IN
	var ai := a0 + WALL_IN / ri
	var aj := a1 - WALL_IN / ri
	var arc := func(r: float, from: float, to: float) -> Array:
		var n := maxi(1, ceili(absf(to - from) * r / 3.0))
		var out: Array = []
		for k in n + 1:
			out.append(at.call(lerpf(from, to, float(k) / n), r))
		return out
	var radial := func(a: float) -> Array:
		var n := maxi(1, ceili((ro - ri) / 3.0))
		var out: Array = []
		for k in n + 1:
			out.append(at.call(a, lerpf(ri, ro, float(k) / n)))
		return out
	wall_line.call(arc.call(ro, ai, aj))
	wall_line.call(radial.call(ai))
	wall_line.call(radial.call(aj))
	var am := (ai + aj) * 0.5
	var ga := GATE * 0.5 / ri
	wall_line.call(arc.call(ri, ai, am - ga))
	wall_line.call(arc.call(ri, am + ga, aj))
	var FP := _fp()
	var prng := RandomNumberGenerator.new()
	prng.seed = int(fd.get("seed", 1)) * 17 + 3
	var stand := func(a: float, r: float) -> Transform3D:   # (a frame on the ground there: y up, z out along the rows)
		var p: Vector3 = at.call(a, r)
		var u: Vector3 = up_at.call(p)
		var z := Vector3(cos(a), 0, sin(a))
		z = (z - u * z.dot(u)).normalized()
		return Transform3D(Basis(u.cross(z), u, z), p)
	for g: float in [am - ga, am + ga]:
		FP.call("pier", near, stand.call(g, ri), prng)
	match crop:
		"greens":
			FP.call("pump", near, stand.call(am + 5.5 / ri, ri + 2.6), prng)
			FP.call("scarecrow", near, stand.call(lerpf(ai, aj, 0.3), rm), prng)
		"wheat", "barley":
			if prng.randf() < 0.6:
				FP.call("scarecrow", near, stand.call(lerpf(ai, aj, prng.randf_range(0.3, 0.7)), lerpf(ri, ro, 0.3)), prng)
		"vines", "olives", "fallow":
			FP.call("hives", near, stand.call(ai + 2.2 / ri, ri + 5.0), prng)
	var hedges := {}   # (block -> Faces)
	if crop == "vines":
		var across := (a1 - a0) * rm
		var n_rows := maxi(1, floori((across - 4.0) / VINE_GAP))
		for k in n_rows:
			var s := (2.0 + VINE_GAP * 0.5 + k * VINE_GAP) / rm
			var a := a0 + s
			var line: Array = []
			var n := maxi(1, ceili((r1 - r0 - 6.0) / 3.0))
			for q in n + 1:
				line.append(at.call(a, lerpf(r0 + 3.0, r1 - 3.0, float(q) / n)))
			for q in line.size() - 1:   # (the leaves from afar, in blocks - near you the vines' own clumps)
				var key: Vector2i = kof.call(s * rm, 3.0 + (r1 - r0 - 6.0) * (q + 0.5) / n)
				if not hedges.has(key):
					hedges[key] = Faces.new()
				_hedge(hedges[key], line[q], line[q + 1], up_at.call(line[q]), up_at.call(line[q + 1]), q == 0, q == line.size() - 2)
			for q in range(0, line.size(), 2):
				var p: Vector3 = line[q]
				var u: Vector3 = up_at.call(p)
				var xf := Transform3D(Basis(u.cross(Vector3.FORWARD).normalized(), u, u.cross(Vector3.FORWARD).normalized().cross(u)), p)
				near.box(xf, Vector3(-0.045, -0.2, -0.045), Vector3(0.045, VINE_HI + 0.12, 0.045), POST * prng.randf_range(0.8, 1.15), WOOD)
			for q in line.size() - 1:   # (its wires)
				for wy: float in [0.84, 1.24, 1.62]:
					var wa: Vector3 = line[q] + up_at.call(line[q]) * wy
					var wb: Vector3 = line[q + 1] + up_at.call(line[q + 1]) * wy
					FP.call("_strip", near, [wa, wb], [0.004, 0.004], up_at.call(line[q]), up_at.call(line[q]), Color(0.3, 0.3, 0.3), Color(0.3, 0.3, 0.3), METAL)
	var trees: Array = []
	var YARD: GDScript = load("res://scripts/world/looks/farm_yard.gd")
	if crop == "olives":
		var rng := RandomNumberGenerator.new()
		rng.seed = int(fd.get("seed", 1))
		var r := r0 + 5.0
		while r < r1 - 4.0:
			var n := maxi(1, floori(((a1 - a0) * rm - 8.0) / OLIVE_GAP))   # (straight rows out from the city, the vehicles' lanes between them: FarmVehicle.lanes_of)
			for k in n:
				var a := a0 + (4.0 + OLIVE_GAP * (k + 0.5) + rng.randf_range(-0.3, 0.3)) / rm
				var p: Vector3 = at.call(a, r + rng.randf_range(-0.3, 0.3))
				var u: Vector3 = up_at.call(p)
				var x := u.cross(Vector3.FORWARD).normalized().rotated(u, rng.randf() * TAU)
				var s := rng.randf_range(0.8, 1.2)
				trees.append(Transform3D(Basis(x, u, x.cross(u)).scaled(Vector3(s, s * rng.randf_range(0.9, 1.1), s)), p - u * 0.05))
				YARD.under_tree(near, Transform3D(Basis(x, u, x.cross(u)), p), orchard(fd), rng, soil)
			r += OLIVE_GAP
	var blocks := func(d: Dictionary) -> Array:
		var out: Array = []
		for key in d:
			out.append((d[key] as Faces).arrays())
		return out
	return {"far": far.arrays(), "near": near.arrays(), "trees": trees, "canopy": blocks.call(canopy), "hedges": blocks.call(hedges),
		"plants": _plants(fd, crop, ripe, a0, a1, r0, r1, on)}


# --- The green rows' blades of grass ------------------------------------------------------------------------------

const ROW_GAP := 1.5           # m between a crop's rows (farm.gdshader's row_gap)
const BLADE_STEP := 0.28       # m between the tufts along a row
const BLADE_CHUNK := 16.0      # m: the tufts gathered in blocks this size (each shown near you only - farm_site)

## What grows on a field, near you: rows of plants (parallel, along the field - out from the city) over its soil, each
## crop its own (farm_plants.gd's). [{mesh: a key (a "~" at its end: the mid one, from a few triangles), from, vis: m it's
## seen from and to, sway: its wind, blocks: [MultiMesh buffer (3D transforms)...] (16 m blocks)}...], in the farm's frame.
static func _plants(fd: Dictionary, crop: String, ripe: float, a0: float, a1: float, r0: float, r1: float, on: Callable) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(fd.get("seed", 1)) * 31 + 7
	var across := (a1 - a0) * (r0 + r1) * 0.5
	var along := r1 - r0
	var out: Array = []
	var put := func(key: String, g: Dictionary, near_to: float, vis: float, sway := 0) -> void:
		var bl := _buffers(g)
		if bl.is_empty():
			return
		out.append({"mesh": key, "from": 0.0, "vis": near_to, "blocks": bl, "sway": sway})
		if vis > near_to:
			out.append({"mesh": key + "~", "from": near_to, "vis": vis, "blocks": bl, "sway": sway})
	var all := func(_x: float, _y: float) -> float: return 1.0
	var gone := func(mx: float, my: float) -> float: return smoothstep(0.35, 0.7, noise2(Vector2(mx, my) * 0.16)) * 0.8   # (wild ones: in drifts)
	match crop:
		"greens":   # (beds: four rows of each vegetable, turn about)
			var beds: Array = ["cabbage", "leek", "bean", "pumpkin", "cabbage", "leek"]
			var first := int(rng.randi() % 4)
			var x := 1.6
			var k := 0
			while x < across - 1.6:
				var key: String = beds[(first + k) % beds.size()]
				var gap: float = {"cabbage": 0.75, "leek": 0.5, "bean": 1.5, "pumpkin": 1.5}[key]
				var step: float = {"cabbage": 0.58, "leek": 0.42, "bean": 1.1, "pumpkin": 1.0}[key]
				var w := minf(6.0, across - 1.6 - x)
				var g := _rows(rng, on, x + w, along, gap, x + gap * 0.5, step, 0.05, 1.6, func(_x, _y): return 0.94, Vector2(0.8, 1.15), key != "leek")
				put.call(key, g, 26.0, 90.0, 0 if key in ["cabbage", "pumpkin"] else 3)
				x += 6.75
				k += 1
		"wheat", "barley":
			var g := _rows(rng, on, across - 0.7, along, 0.375, 0.9, 0.3, 0.07, 0.9, all, Vector2(0.88, 1.12))
			put.call("%s|%.2f" % [crop, snappedf(clampf(ripe, 0.0, 1.0), 0.25)], g, 17.0, 60.0, 2)
			put.call("poppy", _rows(rng, on, across - 0.7, along, 1.1, 1.0, 0.9, 0.5, 0.9, func(x, y): return gone.call(x, y) * 0.5, Vector2(1.0, 1.45)), 24.0, 60.0, 2)
			put.call("cornflower", _rows(rng, on, across - 0.7, along, 1.3, 1.0, 1.2, 0.6, 0.9, func(x, y): return gone.call(x + 90.0, y) * 0.35, Vector2(0.9, 1.4)), 24.0, 60.0, 2)
		"stubble":
			put.call("stubble", _rows(rng, on, across - 0.7, along, 0.375, 0.9, 0.42, 0.03, 0.9, all, Vector2(0.8, 1.2), false), 18.0, 50.0)
			put.call("stook", _rows(rng, on, across - 4.0, along, 8.0, 5.0, 7.0, 0.7, 5.0, func(_x, _y): return 0.92, Vector2(0.92, 1.12)), 45.0, 400.0)
		"fallow":
			put.call("sward", _rows(rng, on, across - 0.7, along, 0.8, 0.9, 0.7, 0.3, 0.9, func(x, y): return 0.3 + gone.call(x, y), Vector2(0.6, 1.5)), 24.0, 60.0, 2)
			put.call("poppy", _rows(rng, on, across - 0.7, along, 1.2, 1.0, 1.1, 0.5, 0.9, func(x, y): return gone.call(x + 40.0, y) * 0.6, Vector2(0.6, 1.0)), 24.0, 60.0, 2)
		"vines", "olives":
			if crop == "vines":
				put.call("vine", _rows(rng, on, across - 2.0, along, VINE_GAP, 2.0 + VINE_GAP * 0.5, 1.0, 0.03, 3.4, all, Vector2(0.9, 1.12), false), 24.0, 110.0, 3)
			put.call("sward", _rows(rng, on, across - 0.7, along, 0.62, 0.9, 0.55, 0.3, 0.9, func(x, y): return 0.35 + gone.call(x, y), Vector2(0.6, 1.2)), 22.0, 55.0, 2)
			put.call("poppy", _rows(rng, on, across - 0.7, along, 1.3, 1.0, 1.2, 0.6, 0.9, func(x, y): return gone.call(x + 40.0, y) * 0.7, Vector2(0.6, 0.95)), 24.0, 60.0, 2)
			put.call("cornflower", _rows(rng, on, across - 0.7, along, 1.6, 1.0, 1.4, 0.6, 0.9, func(x, y): return gone.call(x + 90.0, y) * 0.5, Vector2(0.5, 0.9)), 24.0, 60.0, 2)
	return out


## Plants along rows `gap` m apart (the first `first` m in from the field's corner, across, to `across`), one every `step`
## m along each (jittered `jx` across), from `inset` m in at either end; each kept where rng < mask(mx, my) (0..1), scaled
## `sc` (x..y), turned any way (`spin`) or along its row, on the ground `on` gives. {block (Vector2i) -> [Transform3D]}.
static func _rows(rng: RandomNumberGenerator, on: Callable, across: float, along: float, gap: float, first: float, step: float, jx: float,
		inset: float, mask: Callable, sc: Vector2, spin := true) -> Dictionary:
	var blocks := {}
	var row := first
	while row < across:
		var y := inset
		while y < along - inset:
			var mx := row + rng.randf_range(-jx, jx)
			var my := y + rng.randf_range(-step * 0.3, step * 0.3)
			if rng.randf() < float(mask.call(mx, my)):
				var pu: Array = on.call(mx, my)
				var p: Vector3 = pu[0]
				var u: Vector3 = pu[1]
				var ahead: Vector3 = (on.call(mx, my + 0.5) as Array)[0] - p if not spin and my < along - 1.0 else Vector3.FORWARD
				var x := u.cross(ahead).normalized()
				x = x.rotated(u, rng.randf() * TAU) if spin else (x.rotated(u, PI) if rng.randf() < 0.5 else x)
				var k := lerpf(sc.x, sc.y, rng.randf())
				var xf := Transform3D(Basis(x, u, x.cross(u)).scaled(Vector3(k, k * rng.randf_range(0.9, 1.12), k)), p + u * (LIFT - 0.02))
				var key := Vector2i(floori(mx / BLADE_CHUNK), floori(my / BLADE_CHUNK))
				if not blocks.has(key):
					blocks[key] = []
				(blocks[key] as Array).append(xf)
			y += step
		row += gap
	return blocks


## {block -> [Transform3D]} as MultiMesh buffers (12 floats a plant), a buffer a block.
static func _buffers(blocks: Dictionary) -> Array:
	var out: Array = []
	for key in blocks:
		var xfs: Array = blocks[key]
		var buf := PackedFloat32Array()
		buf.resize(xfs.size() * 12)
		for i in xfs.size():
			var t: Transform3D = xfs[i]
			var b := t.basis
			var o := i * 12
			buf[o] = b.x.x; buf[o + 1] = b.y.x; buf[o + 2] = b.z.x; buf[o + 3] = t.origin.x
			buf[o + 4] = b.x.y; buf[o + 5] = b.y.y; buf[o + 6] = b.z.y; buf[o + 7] = t.origin.y
			buf[o + 8] = b.x.z; buf[o + 9] = b.y.z; buf[o + 10] = b.z.z; buf[o + 11] = t.origin.z
		out.append(buf)
	return out


## relief.gdshaderinc's rl_noise2 (value noise from integer hashes), the same numbers here as on the GPU: x 0..1.
static func noise2(x: Vector2) -> float:
	var i := x.floor()
	var f := x - i
	var u := f * f * f * (f * (f * 6.0 - Vector2(15, 15)) + Vector2(10, 10))
	var a := _hash2(int(i.x), int(i.y))
	var b := _hash2(int(i.x) + 1, int(i.y))
	var c := _hash2(int(i.x), int(i.y) + 1)
	var d := _hash2(int(i.x) + 1, int(i.y) + 1)
	return a + (b - a) * u.x + (c - a) * u.y + (a - b - c + d) * u.x * u.y


static func _hash2(ix: int, iy: int) -> float:   # (rl_hash3(vec3(p, 17)): rl_mix in 32-bit unsigned)
	const M := 0xFFFFFFFF
	var qx := ((ix + 65536) & M) * 1597334677 & M
	var qy := ((iy + 65536) & M) * 3812015801 & M
	var qz := ((17 + 65536) & M) * 2798796415 & M
	var h := ((qx ^ qy ^ qz) * 1597334677) & M
	h ^= h >> 16
	h = (h * 2246822519) & M
	h ^= h >> 13
	return float(h) / 4294967295.0


## A stretch of dry-stone wall from `p` to `q` (on the ground; `u`, `w` their ups): its top, its two faces, its ends
## where it starts and stops.
static func _wall(f: Faces, p: Vector3, q: Vector3, u: Vector3, w: Vector3, first: bool, last: bool) -> void:
	_prism(f, p, q, u, w, WALL_W * 0.46, -0.15, WALL_H - 0.06, DRY_STONE, STONE, first, last)
	# (its cope: rough slabs laid across it, each its own size and slant)
	var L := p.distance_to(q)
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(Vector2i(roundi(p.x * 10.0), roundi(p.z * 10.0)))
	var z := (q - p).normalized()
	var x := u.cross(z).normalized()
	var d := 0.0
	while d < L - 0.08:
		var l := minf(rng.randf_range(0.26, 0.6), L - d)
		if L - d - l < 0.15:
			l = L - d
		var c := p.lerp(q, (d + l * 0.5) / L) + u * (WALL_H - 0.02)
		var fr := Transform3D(Basis(x, u, x.cross(u)) * Basis.from_euler(Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.1, 0.1), rng.randf_range(-0.09, 0.09))), c)
		var hw := WALL_W * 0.5 * rng.randf_range(0.94, 1.18)
		var h := rng.randf_range(0.07, 0.15)
		f.box(fr, Vector3(-hw, -0.06, -l * 0.5 + 0.008), Vector3(hw * rng.randf_range(0.9, 1.1), h, l * 0.5 - 0.008), DRY_STONE * rng.randf_range(0.82, 1.1), STONE)
		d += l


## A stretch of a vine's leafy row (its leaves from VINE_LO to VINE_HI over the ground).
static func _hedge(f: Faces, p: Vector3, q: Vector3, u: Vector3, w: Vector3, first: bool, last: bool) -> void:
	_prism(f, p, q, u, w, 0.32, VINE_LO, VINE_HI, VINE, LEAF, first, last)


static func _prism(f: Faces, p: Vector3, q: Vector3, u: Vector3, w: Vector3, hw: float, lo: float, hi: float, col: Color, kind: int, first: bool, last: bool) -> void:
	var along := q - p
	var L := along.length()
	if L < 0.01:
		return
	var sp := along.cross(u).normalized() * hw
	var sq := along.cross(w).normalized() * hw
	var a0 := p + sp + u * lo
	var a1 := p - sp + u * lo
	var b0 := q + sq + w * lo
	var b1 := q - sq + w * lo
	var a2 := p - sp + u * hi
	var a3 := p + sp + u * hi
	var b2 := q - sq + w * hi
	var b3 := q + sq + w * hi
	var mid := (p + q) * 0.5 + (u + w) * 0.5 * (lo + hi) * 0.5
	var hh := hi - lo
	f.quad(a3, a2, b2, b3, Vector2(0, 0), Vector2(hw * 2.0, 0), Vector2(hw * 2.0, L), Vector2(0, L), col, kind, u + w, along)
	f.quad(a0, b0, b3, a3, Vector2(0, 0), Vector2(L, 0), Vector2(L, hh), Vector2(0, hh), col * 0.92, kind, sp, along)
	f.quad(a1, b1, b2, a2, Vector2(0, 0), Vector2(L, 0), Vector2(L, hh), Vector2(0, hh), col * 0.92, kind, -sp, along)
	if lo > 0.0:
		f.quad(a0, a1, b1, b0, Vector2(0, 0), Vector2(hw * 2.0, 0), Vector2(hw * 2.0, L), Vector2(0, L), col * 0.6, kind, -(u + w), along)
	if first:
		f.quad(a0, a1, a2, a3, Vector2(0, 0), Vector2(hw * 2.0, 0), Vector2(hw * 2.0, hh), Vector2(0, hh), col * 0.9, kind, -along, sp)
	if last:
		f.quad(b0, b1, b2, b3, Vector2(0, 0), Vector2(hw * 2.0, 0), Vector2(hw * 2.0, hh), Vector2(0, hh), col * 0.9, kind, along, sp)
	var _m := mid


# --- An olive tree ----------------------------------------------------------------------------------------------------

## One olive tree (its foot at the origin, y up), every branch and leaf: the wild olive's near mesh (farm_plants.gd
## olives - the groves draw its levels of detail), in tree_material().
static func olive_tree(kind := "olive") -> Array:
	return ((_fp().call("groves", kind)[0] as Dictionary)["lods"][0] as Array)[0]   # (the level the groves draw close by, its leaves' twigs with it)


# --- The buildings (the city's building kit: CosmosTown.Builder) ------------------------------------------------------

## A farmhouse (building-local: y up, its door in its +x wall, the terrace's top at 0 - CosmosTown.FLOOR under its
## floor): two storeys 12 x 8 m on a stone terrace `drop` m deep (the ground under it no lower), its door onto the
## terrace and steps down from it; inside a hearth, a table and benches, jars of oil, sacks and crates of the
## harvest, a bed upstairs. {arrays, solids, doors, posts: {door, inside, yard}}.
static func farmhouse(emp: String, seed: int, drop := 1.0) -> Dictionary:
	var b := _builder(emp, seed)
	var mn := Vector2(-6, -4)
	var mx := Vector2(6, 4)
	_terrace(b, mn, mx, drop)
	var top := b.block(mn, mx, 2, 0.0, 1, emp in ["minoa", "mycenae"], false, "farmhouse", 0.5)
	_roof(b, emp, mn, mx, top)
	var y := CosmosTown.FLOOR
	var T := BuildKit.WALL_T + 0.05
	b.box(Vector3(-2.2, y, mx.y - T - 1.0), Vector3(-0.8, y + 0.55, mx.y - T), CosmosTown.STONE)   # (the hearth)
	b.box(Vector3(-1.8, y + 0.55, mx.y - T - 0.6), Vector3(-1.2, y + 0.6, mx.y - T - 0.4), CosmosTown.RED, false)
	b.box(Vector3(0.5, y, -1.0), Vector3(2.9, y + 0.78, 0.4), CosmosTown.WOOD)   # (the table)
	for sz: float in [-1.0, 1.0]:
		b.box(Vector3(0.6, y, -0.3 + sz * 1.15 - 0.22), Vector3(2.8, y + 0.45, -0.3 + sz * 1.15 + 0.22), CosmosTown.WOOD)   # (its benches)
	var dz: float = (b.doors[0][0] as Vector3).z if not b.doors.is_empty() else 0.0
	var js := -1.0 if dz > 0.0 else 1.0   # (jars of oil along the wall beside the door - the side away from it)
	for k in 3:
		b._jar(Vector3(mx.x - T - 0.6, y, js * (mx.y - T - 0.7 - k * 1.1)))
	for k in 2:   # (crates of the harvest along the far wall, clear of the stairs' cell)
		b._crate(Vector3(0.6 + k * 0.9, y, mn.y + T + 0.5), Vector3(0.7, 0.6, 0.7), true)
	var ys := y + BuildKit.WALL_H
	b.box(Vector3(mx.x - T - 2.2, ys, mx.y - T - 1.2), Vector3(mx.x - T, ys + 0.45, mx.y - T), CosmosTown.WOOD)   # (a bed upstairs)
	b.box(Vector3(mx.x - T - 2.15, ys + 0.45, mx.y - T - 1.15), Vector3(mx.x - T - 0.05, ys + 0.55, mx.y - T - 0.05), CosmosTown.PALE, false)
	var door: Vector3 = (b.doors[0][0] as Vector3) if not b.doors.is_empty() else Vector3(mx.x, y, 0)
	return {"arrays": _arrays_of(b), "solids": b.solids, "doors": b.doors, "posts": {"door": door + Vector3(2.0, 0, 0), "inside": door + Vector3(-2.2, 0, 0),
		"yard": Vector3(mx.x + 4.0, 0, mn.y - 2.5)}, "foot": Rect2(mn - Vector2(1.5, 1.5), mx - mn + Vector2(5.5, 3.0))}


## The farm market (building-local, as the farmhouse): one storey 12 x 8 m on its terrace, its door in its +x wall
## under a striped awning; inside, a counter across it before the back wall (its keeper behind it), racks of jars and
## crates along the walls, sacks of grain and baskets of produce before the counter. {arrays, solids, doors, posts:
## {keeper, buyer, door}}.
static func market(emp: String, seed: int, drop := 1.0) -> Dictionary:
	var b := _builder(emp, seed)
	var mn := Vector2(-6, -4)
	var mx := Vector2(6, 4)
	_terrace(b, mn, mx, drop)
	var top := b.block(mn, mx, 1, 0.0, 1, false, false, "farm_market", 0.5)
	_roof(b, emp, mn, mx, top)
	var y := CosmosTown.FLOOR
	var T := BuildKit.WALL_T + 0.05
	# The counter: across the hall 2.6 m in from its back wall, a gap at its end to come round it.
	var cx := mn.x + T + 2.6
	b.box(Vector3(cx - 0.35, y, mn.y + T + 1.3), Vector3(cx + 0.35, y + 1.0, mx.y - T), CosmosTown.STONE)
	b.box(Vector3(cx - 0.45, y + 1.0, mn.y + T + 1.2), Vector3(cx + 0.45, y + 1.08, mx.y - T), CosmosTown.WOOD, false)
	for k in 3:   # (its wares on it: jars, a basket of figs, a crate)
		b._jar(Vector3(cx, y + 1.08, mn.y + T + 2.2 + k * 1.6))
	b._rack(mn.x + T + 0.3, cx - 0.55, mx.y - T - 0.5, y)   # (a rack of shelves behind the keeper, against the side wall)
	for k in 4:   # (jars along the back wall behind him)
		b._jar(Vector3(mn.x + T + 0.45, y, mn.y + T + 1.8 + k * 1.1))
	for k in 4:   # (sacks and crates of the harvest before the counter, along the side walls)
		b._crate(Vector3(mn.x + 5.0 + k * 1.3, y, mn.y + T + 0.45), Vector3(0.8, 0.65, 0.7), true)
		b._crate(Vector3(mn.x + 5.0 + k * 1.3, y, mx.y - T - 0.45), Vector3(0.8, 0.65, 0.7), true)
	for k in 3:
		b._jar(Vector3(mx.x - T - 0.6, y, mn.y + T + 0.8 + k * 1.0))
	var door: Vector3 = (b.doors[0][0] as Vector3) if not b.doors.is_empty() else Vector3(mx.x, y, 0)
	b.awning(Vector3(mx.x + BuildKit.WALL_T * 0.5, y + BuildKit.DOOR_H + 0.55, door.z), Vector3.RIGHT, 3.4, 1.8)
	return {"arrays": _arrays_of(b), "solids": b.solids, "doors": b.doors, "posts": {"keeper": Vector3(cx - 1.0, y, (mn.y + mx.y) * 0.5 + 0.6),
		"buyer": Vector3(cx + 1.1, y, (mn.y + mx.y) * 0.5 + 0.6), "door": door + Vector3(2.0, 0, 0)}, "foot": Rect2(mn - Vector2(1.5, 1.5), mx - mn + Vector2(5.5, 3.0))}


## A farm building's roof over its flat one (2026-12-23): tiles in the empire's own curve; the Minoans' and the Cyclades' a
## vault to one side of the terrace, Mycenae's a beehive of stone (town_form.gd).
static func _roof(b: CosmosTown.Builder, emp: String, mn: Vector2, mx: Vector2, top: float) -> void:
	var F := load("res://scripts/world/looks/town_form.gd") as GDScript
	var o := Vector2(BuildKit.WALL_T, BuildKit.WALL_T) * 0.5
	match emp:
		"athens": F.gable(b, mn - o, mx + o, top + 0.55, 1.9, "sweep")
		"ionia": F.gable(b, mn - o, mx + o, top + 0.55, 2.1, "bell", CosmosTown.JAR, CosmosTown.PALE, CosmosTown.BLACK)
		"sparta": F.gable(b, mn - o, mx + o, top + 0.55, 1.6, "barrel", CosmosTown.JAR, CosmosTown.STONE, CosmosTown.TRIM, 0.35)
		"mycenae": F.beehive(b, Vector3(1.6, top, 0.0), 2.9, 3.1, CosmosTown.STONE, CosmosTown.TRIM)
		_:
			var w := CosmosTown.WALL if emp == "cyclades" else CosmosTown.JAR
			F.gable(b, mn + Vector2(4.6, 0.9), mx - Vector2(0.9, 0.9), top, 1.7, "barrel", w, CosmosTown.WALL, w if emp == "cyclades" else CosmosTown.RED, 0.15, 0, emp != "cyclades")
			b.solids.append(AABB(Vector3(mn.x + 4.6, top, mn.y + 0.9), Vector3(6.5, 1.3, 6.2)))


static func _builder(emp: String, seed: int) -> CosmosTown.Builder:
	var b := CosmosTown.Builder.new()
	b.rng.seed = seed
	b.emp = emp
	b.taper = float((CosmosTown.LOOKS.get(emp, CosmosTown.LOOKS[""]) as Array)[12])
	return b


## A stone terrace under a building (its walls' footprint mn..mx, 1.5 m round, 4 m more before its door - +x - and
## steps down from that): `drop` m of it under its top (0) - into the ground on the low side.
static func _terrace(b: CosmosTown.Builder, mn: Vector2, mx: Vector2, drop: float) -> void:
	var d := maxf(drop, 0.3) + 0.6
	b.box(Vector3(mn.x - 1.5, -d, mn.y - 1.5), Vector3(mx.x + 4.0, 0.0, mx.y + 1.5), CosmosTown.STONE)
	b.box(Vector3(mn.x - 1.55, -0.12, mn.y - 1.55), Vector3(mx.x + 4.05, 0.02, mx.y + 1.55), CosmosTown.PALE, false, 2)
	var n := clampi(ceili(drop / 0.2), 0, 26)
	if n > 0:   # (steps down from the terrace's front, the way to the door: each a block walked up onto)
		for i in n:
			var top := -0.2 * (i + 1)
			b.box(Vector3(mx.x + 4.0 + i * 0.4, -d, -1.4), Vector3(mx.x + 4.4 + i * 0.4, top, 1.4), CosmosTown.STONE)


## The builder's faces as one mesh's arrays (the building shader's: COLOR.r its slot).
static func _arrays_of(b: CosmosTown.Builder) -> Array:
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.verts
	arr[Mesh.ARRAY_NORMAL] = b.norms
	arr[Mesh.ARRAY_COLOR] = b.cols
	arr[Mesh.ARRAY_INDEX] = b.idx
	return load("res://scripts/world/life/town_ec.gd").look_arrays(arr, {}, "%s" % b.emp)   # (as ECurve cages - town_ec.gd)


## A farm building's yard on level ground, 0.6 m under its terrace's top (farm_yard.gd - Morpheas).
static func flat_yard(b: Dictionary, seed: int, market_: bool) -> Dictionary:
	return (load("res://scripts/world/looks/farm_yard.gd") as GDScript).call("yard", func(lx: float, lz: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(lx, -0.6, lz)),
		Transform3D.IDENTITY, Vector3(0, -1e7, 0), seed, door_z(b), market_)


static func door_z(b: Dictionary) -> float:
	var ds: Array = b.get("doors", [])
	return (ds[0][0] as Vector3).z if not ds.is_empty() else 0.0


# --- Morpheas ---------------------------------------------------------------------------------------------------------

## (Morpheas) A piece on level ground: a field of `crop` (a sector 70 m across, 64 m deep), a farmhouse, the market,
## an olive tree - {arrays (the field's far and near merged), trees, building (arrays: CosmosTown.material)}.
static func build(seed := 0, params := {}) -> Dictionary:
	var emp := str(params.get("empire", "minoa"))
	match str(params.get("part", "field")):
		"farmhouse":
			var h := farmhouse(emp, seed, 0.6)
			return {"building": h, "yard": flat_yard(h, seed, false)}
		"market":
			var h := market(emp, seed, 0.6)
			return {"building": h, "yard": flat_yard(h, seed, true)}
		"olive":
			return {"far": olive_tree(str(params.get("tree", "olive"))), "near": [], "trees": []}
	var r0 := 40.0
	var fd := {"a0": -0.55, "a1": 0.55, "r0": r0, "r1": r0 + 64.0, "crop": str(params.get("crop", "wheat")), "ripe": float(params.get("ripe", 0.9)), "seed": seed}
	var ctx := {"ground": func(x: float, z: float) -> Vector3: return Vector3(x - r0 - 32.0, 0.0, z), "c": Vector3(0, -1e7, 0)}
	return field(fd, ctx)
