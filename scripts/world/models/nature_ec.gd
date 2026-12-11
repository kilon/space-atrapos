extends RefCounted
## Nature as ECurve quad cages (design external/reports/ecurve_quads/design.md §3, §10 - track D5): the rocks (asteroids,
## the ring ice, the boulders on the ground), the mineral deposits, the veins' hologram and the plants (flora_ec.gd's
## recorder) - the game's own nature (no switch: the old meshes are gone).
## What's here, all plain data - any thread:
##   sphere_cage   - a lumpy ball (a rock, a deposit's lump): a quad cage over a cube or a rhombic dodecahedron, `k`
##                   faces along each base face's side, every point moved onto the surface `eval` gives; at level 1 each
##                   edge an arc through the surface at its middle (so the level's grid samples the surface as finely
##                   as the old sphere did, and its level LOD is the cage itself - design §2.3, in place of LodKit).
##   tube_cage     - a tube through rings of points (the veins' hologram): its rings' edges arcs, its lengthwise ones
##                   arcs through the Catmull-Rom curve's middles - level 1 doubles both.
##   mesh / model  - one object meshed by the shared mesher (ec_mesher) into an ArrayMesh with its level LODs; a model
##                   (ECM) of objects - layer "body" (§10: rocks and flora one layer; every object neutral).
## Material ids (data/ecurve/material_ids.json; ec_materials' "nature." / "flora." built-ins): MAT.
## No class_name (loaded by path - live code).

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")

## The layers a nature model may have (§10: rocks and flora one layer - "body").
const LAYERS := [["body", "Body"]]
## The materials (ids "<family>.<name>"): the old shaders still draw the game's meshes (rock.gdshader, deposit.gdshader,
## the flora shaders, vein_holo) - these name each face's stuff for the editor and the ECurve material table.
const MAT := {"rock": "nature.rock", "ice": "nature.ice", "ore": "nature.ore", "crystal": "nature.crystal",
	"vein": "nature.vein", "bark": "flora.bark", "leaf": "flora.leaf", "card": "flora.card", "grass": "flora.grass",
	"bloom": "flora.bloom", "glow": "flora.glow"}

## The rocks' cages: a rhombic dodecahedron's 12 faces each 2 x 2 (48 faces) at level 1 - 384 triangles, its LOD the
## cage (96); the old sphere: 20 x 10 (400, 40 of them at its poles degenerate).
const ROCK_BASE := "rd"
const ROCK_K := 2
const ROCK_LEVEL := 1
## A carved rock (mined): 12 x 4 x 4 faces at level 1 (1536 triangles; the old: 48 x 24 - 2304).
const CARVED_K := 4
## A deposit's lump: a cube's 6 faces each 2 x 2 at level 1 (192 triangles; the old 14 x 8 sphere: 224).
const LUMP_BASE := "cube"
const LUMP_K := 2


# --- balls ----------------------------------------------------------------------------------------------------------

## A base cage's faces: "cube" (6) or "rd" (a rhombic dodecahedron: 12 rhombs, 8 cube corners and 6 octahedron points) -
## [[4 corners (Vector3, any length - only their directions count), counter-clockwise from outside]...].
static func base_faces(kind: String) -> Array:
	var out: Array = []
	if kind == "cube":
		var v := func(i: int) -> Vector3: return Vector3(1.0 if i & 1 else -1.0, 1.0 if i & 2 else -1.0, 1.0 if i & 4 else -1.0)
		for q in [[1, 3, 7, 5], [0, 4, 6, 2], [2, 6, 7, 3], [0, 1, 5, 4], [4, 5, 7, 6], [0, 2, 3, 1]]:
			out.append(_outward([v.call(q[0]), v.call(q[1]), v.call(q[2]), v.call(q[3])]))
		return out
	for i in 3:
		for j in range(i + 1, 3):
			var k := 3 - i - j
			for si in [1.0, -1.0]:
				for sj in [1.0, -1.0]:
					var a := Vector3.ZERO
					a[i] = 2.0 * si
					var b := Vector3.ZERO
					b[j] = 2.0 * sj
					var cp := Vector3.ZERO
					cp[i] = si
					cp[j] = sj
					cp[k] = 1.0
					var cm := cp
					cm[k] = -1.0
					out.append(_outward([a, cp, b, cm]))
	return out


static func _outward(q: Array) -> Array:
	var c: Vector3 = (q[0] + q[1] + q[2] + q[3]) * 0.25
	return q if newell(q).dot(c) >= 0.0 else [q[0], q[3], q[2], q[1]]


static func newell(q: Array) -> Vector3:
	var nr := Vector3.ZERO
	for i in q.size():
		var a: Vector3 = q[i]
		var b: Vector3 = q[(i + 1) % q.size()]
		nr += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
	return nr


## A ball's cage: base `kind`'s faces each cut `k` x `k`, every point moved onto the surface - `eval` takes the unit
## directions (a PackedVector3Array) and gives their surface points (all at once: a rock's marks are set up once). At
## `level` >= 1 each edge is an arc through the surface point at its middle (fit_edge).
## opts: mats (PackedStringArray; default nature.rock), slot_of (Callable(face centre direction) -> slot), fa_of
## (Callable(face index, centre direction) -> Color: the face's aux colour). Faces counter-clockwise from outside.
static func sphere_cage(id: String, kind: String, k: int, level: int, eval: Callable, opts := {}) -> Dictionary:
	var mats: PackedStringArray = opts.get("mats", PackedStringArray([MAT["rock"]]))
	var o := ECO.make(id, id.get_file(), mats, level)
	var fit := level >= 1
	var F := k * 2 if fit else k      # (the lattice the surface is sampled on: the cage's every other point when fitted)
	var step := 2 if fit else 1
	var faces := base_faces(kind)
	var dirs := PackedVector3Array()
	var key_of := {}                   # (a direction's weld key -> its index in dirs)
	var lat: Array = []                # per base face: (F+1)^2 indices into dirs
	for q: Array in faces:
		var ids := PackedInt32Array()
		ids.resize((F + 1) * (F + 1))
		for j in F + 1:
			var v := float(j) / F
			for i in F + 1:
				var u := float(i) / F
				var d: Vector3 = ((q[0] as Vector3) * ((1.0 - u) * (1.0 - v)) + (q[1] as Vector3) * (u * (1.0 - v))
					+ (q[2] as Vector3) * (u * v) + (q[3] as Vector3) * ((1.0 - u) * v)).normalized()
				var kk := Vector3i(roundi(d.x * 1e4), roundi(d.y * 1e4), roundi(d.z * 1e4))
				if not key_of.has(kk):
					key_of[kk] = dirs.size()
					dirs.append(d)
				ids[j * (F + 1) + i] = key_of[kk]
		lat.append(ids)
	var pos: PackedVector3Array = eval.call(dirs)
	# the cage: the lattice's even points
	var pidx := {}   # dirs index -> point index
	var pts := PackedVector3Array()
	var fl := PackedInt32Array()
	var fm := PackedInt32Array()
	var fa := PackedColorArray()
	var slot_of: Variant = opts.get("slot_of")
	var fa_of: Variant = opts.get("fa_of")
	var mids: Array = []   # [a, b, mid position] per face side (fitted)
	for fi in faces.size():
		var ids: PackedInt32Array = lat[fi]
		for j in range(0, F, step):
			for i in range(0, F, step):
				var cs := [ids[j * (F + 1) + i], ids[j * (F + 1) + i + step], ids[(j + step) * (F + 1) + i + step], ids[(j + step) * (F + 1) + i]]
				var pi: Array = []
				for c: int in cs:
					if not pidx.has(c):
						pidx[c] = pts.size()
						pts.append(pos[c])
					pi.append(pidx[c])
				fl.append_array(PackedInt32Array(pi))
				var cd := (dirs[cs[0]] + dirs[cs[1]] + dirs[cs[2]] + dirs[cs[3]]).normalized()
				fm.append(int(slot_of.call(cd)) if slot_of is Callable else 0)
				if fa_of is Callable:
					fa.append(fa_of.call(fm.size() - 1, cd))
				if fit:
					var h := step / 2
					var sm := [ids[j * (F + 1) + i + h], ids[(j + h) * (F + 1) + i + step], ids[(j + step) * (F + 1) + i + h], ids[(j + h) * (F + 1) + i]]
					for s in 4:
						mids.append([pi[s], pi[(s + 1) % 4], pos[sm[s]]])
	o["p"] = pts
	var pf := PackedByteArray()
	pf.resize(pts.size())
	o["pf"] = pf
	o["f"] = fl
	o["fm"] = fm
	if fa_of is Callable:
		o["fa"] = fa
	for m: Array in mids:
		fit_edge(o, int(m[0]), int(m[1]), m[2])
	return o


## Edge a - b made an arc through `mid` (exact; the mesher samples an arc without measuring a curve - half the cost
## of a Bezier through it, the same fit: tests/test_ec_nature) - once (a shared edge keeps the first). A middle on the
## chord: left a line.
static func fit_edge(o: Dictionary, a: int, b: int, mid: Vector3) -> void:
	var e: Dictionary = o["e"]
	if e.has(ECO.ekey(a, b)):
		return
	var p: PackedVector3Array = o["p"]
	if mid.distance_squared_to((p[a] + p[b]) * 0.5) < 1e-12:
		return
	ECO.set_edge(o, a, b, ECO.ARC, PackedVector3Array([mid]), 0)


# --- tubes ----------------------------------------------------------------------------------------------------------

## A tube through `rings` (each a PackedVector3Array of the same even count, in order round it; consecutive rings
## matched point by point), open at its ends. Its ring edges arcs through `arc_mids` (per ring, the points between each
## two - [] for straight), its lengthwise edges arcs through a Catmull-Rom curve's middles (the curve through the rings). opts: mats, slot, fa (a Color
## for every face), level.
static func tube_cage(id: String, rings: Array, arc_mids: Array, opts := {}) -> Dictionary:
	var mats: PackedStringArray = opts.get("mats", PackedStringArray(["default"]))
	var o := ECO.make(id, id.get_file(), mats, int(opts.get("level", 1)))
	var n: int = (rings[0] as PackedVector3Array).size()
	var pts := PackedVector3Array()
	for r: PackedVector3Array in rings:
		pts.append_array(r)
	o["p"] = pts
	var pf := PackedByteArray()
	pf.resize(pts.size())
	o["pf"] = pf
	var fl := PackedInt32Array()
	var fm := PackedInt32Array()
	var fa := PackedColorArray()
	var slot := int(opts.get("slot", 0))
	for i in rings.size() - 1:
		for s in n:
			var a := i * n + s
			var b := i * n + (s + 1) % n
			fl.append_array(PackedInt32Array([a, b, b + n, a + n]))
			fm.append(slot)
			fa.append(opts.get("fa", Color.WHITE))
	o["f"] = fl
	o["fm"] = fm
	if opts.has("fa"):
		o["fa"] = fa
	for i in rings.size():
		if i < arc_mids.size() and (arc_mids[i] as PackedVector3Array).size() == n:
			for s in n:
				ECO.set_edge(o, i * n + s, i * n + (s + 1) % n, ECO.ARC, PackedVector3Array([arc_mids[i][s]]), 0)
	var m := rings.size()
	for i in m - 1:
		for s in n:
			var p0: Vector3 = rings[maxi(i - 1, 0)][s]
			var p1: Vector3 = rings[i][s]
			var p2: Vector3 = rings[i + 1][s]
			var p3: Vector3 = rings[mini(i + 2, m - 1)][s]
			fit_edge(o, i * n + s, (i + 1) * n + s, (p1 + p2) * 0.5625 - (p0 + p3) * 0.0625)   # (Catmull-Rom at its middle)
	return o


# --- meshing --------------------------------------------------------------------------------------------------------

## `o` meshed (its level; with its level LODs) - [ArrayMesh, the mesher's result].
static func mesh(o: Dictionary, opts := {}) -> Array:
	var r := MESH.mesh_object(o, opts)
	if str(r.get("error", "")) != "":
		push_error("nature_ec: %s: %s" % [o.get("id", "?"), r["error"]])
	return [MESH.to_mesh(r["surfaces"]), r]


## The game's chain of detail on a nature mesh (the mesher's own level LOD is one step: LodKit's automatic decimation gives
## the rest - the user, 2026-12-10: game meshes always go through LOD). On the main thread LodKit.later (a worker makes it,
## the surfaces swapped in a few frames on; `m` itself returned); on a worker the chain is made now and a mesh with it
## returned (meta kept). Once per mesh.
static func chain(m: ArrayMesh) -> ArrayMesh:
	var surfaces: Array = []
	for i in m.get_surface_count():
		surfaces.append(m.surface_get_arrays(i))
	if surfaces.is_empty():
		return m
	var LK: GDScript = load("res://scripts/world/models/lod_kit.gd")
	if OS.get_thread_caller_id() == OS.get_main_thread_id():
		LK.call("later", m, surfaces, MESH.FORMAT)
		return m
	var out := ArrayMesh.new()
	for k in m.get_meta_list():
		out.set_meta(k, m.get_meta(k))
	for i in surfaces.size():
		var lods: Dictionary = LK.call("lods", surfaces[i], MESH.FORMAT)
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, surfaces[i], [], lods, MESH.FORMAT)
		out.surface_set_name(i, m.surface_get_name(i))
	return out


## Mesher results (mesh_object's, object space) joined into one ArrayMesh, a surface a family: its LODs each piece's
## at that step (a piece with fewer - a level-0 crystal - its finest; the error the largest of them).
static func merged_mesh(results: Array) -> ArrayMesh:
	var am := ArrayMesh.new()
	for fam in [MESH.OPAQUE, MESH.GLASS]:
		var parts: Array = []
		var most := 0
		for r: Dictionary in results:
			for sf: Dictionary in r.get("surfaces", []):
				if str(sf["family"]) == fam:
					parts.append(sf)
					most = maxi(most, (sf["lods"] as Dictionary).size())
		if parts.is_empty():
			continue
		var out := []
		out.resize(Mesh.ARRAY_MAX)
		var chans := [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_COLOR, Mesh.ARRAY_CUSTOM0]
		for ch in chans:
			out[ch] = (parts[0]["arrays"] as Array)[ch].duplicate()
			out[ch].resize(0)
		var idx := PackedInt32Array()
		var lods: Array = []   # per step: [error, indices]
		for k in most:
			lods.append([0.0, PackedInt32Array()])
		for sf: Dictionary in parts:
			var a: Array = sf["arrays"]
			var base: int = (out[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
			for ch in chans:
				out[ch].append_array(a[ch])
			var full: PackedInt32Array = a[Mesh.ARRAY_INDEX]
			for i in full:
				idx.append(i + base)
			var errs: Array = (sf["lods"] as Dictionary).keys()
			errs.sort()
			for k in most:
				var li: PackedInt32Array = sf["lods"][errs[k]] if k < errs.size() else full
				if k < errs.size():
					lods[k][0] = maxf(float(lods[k][0]), float(errs[k]))
				var dst: PackedInt32Array = lods[k][1]
				for i in li:
					dst.append(i + base)
				lods[k][1] = dst
		out[Mesh.ARRAY_INDEX] = idx
		var ld := {}
		var prev := 0.0
		for k in most:
			var e := maxf(float(lods[k][0]), prev * 1.001 + 1e-6)
			prev = e
			ld[e] = lods[k][1]
		am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out, [], ld, MESH.FORMAT)
		am.surface_set_name(am.get_surface_count() - 1, fam)
	return am


## Objects as a model (layer "body", every object neutral, `gen` the asset's id).
static func model(name: String, objects: Array, gen := "") -> Dictionary:
	for o: Dictionary in objects:
		o["state"] = ECO.NEUTRAL
		if gen != "":
			o["gen"] = gen
	return ECM.make(name, [ECM.layer("body", "Body", objects)])


## The triangles a mesh draws at its finest (every surface).
static func tris_of(m: Mesh) -> int:
	var t := 0
	if m is ArrayMesh:
		for s in (m as ArrayMesh).get_surface_count():
			var a := (m as ArrayMesh).surface_get_arrays(s)
			var ix: Variant = a[Mesh.ARRAY_INDEX]
			t += (ix as PackedInt32Array).size() / 3 if ix is PackedInt32Array and not (ix as PackedInt32Array).is_empty() \
				else (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size() / 3
	return t
