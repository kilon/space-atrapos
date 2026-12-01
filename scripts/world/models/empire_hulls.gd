class_name EmpireHulls
extends RefCounted
## The empires' ships (the 3D game's other ships: traders, patrols, raiders),
## each empire's from its reference sheet (external/images/<empire>_ships_1.png)
## in its look (EmpireKit: colours, emblem, frieze):
##   Athens - marble and navy, scythe wings curving forward, the owl; the big
##     ones carry a temple's colonnade;
##   Sparta - an iron frame under cream and crimson plates, the lambda on an
##     eight-sided shield, swept wings, guns along its sides;
##   Minoa - cream and red, twin prow horns, the double axe's blades for wings
##     (its haulers: your ship's kind - MinoanShip);
##   Mycenae - blocks of stone banded in gold, boar's tusks at the bow, a gold
##     dome with the rosette;
##   Ionia - marble and lapis, an Ionic column across the hull, volutes at the
##     tips of its curling wings;
##   the Cyclades - one smooth piece of white marble, a curled prow, oars of
##     ribs, the spiral;
##   the Sea Peoples - dark iron and red, scythes, bone spikes, a tattered sail,
##     the skull; and the independents' plain grey hulls.
## A design is small ("fighter", "patrol", "pirate") or big (the traders), in
## two variants; each is an ECurve model (art/models/ships/<empire>_<small|big>_v<n>.glb
## - modelled in Morpheas: its solids made of its own curves, its finish zoning their
## faces in EmpireKit's paint - `zoned`), read on a worker (`warm`) into one mesh (+ its
## glass: the parts named "Glass..."), shared by every ship of its kind and scaled to the
## ship. Its nose at -z, its nozzles at +z; its size the nominal half length (SMALL / BIG).
## (The models were baked once from the old build code: on 2026-12-01.)

const SELF := "res://scripts/world/models/empire_hulls.gd"   # (the solids' finish step: zoned)
const DIR := "res://art/models/ships/"
const SMALL := 13.0            # the nominal half length (m) a design's model is made at
const BIG := 40.0
const VARIANTS := 2

static var _cache := {}        # key -> {task, out: [arrays...], mesh, glass}


static func _key(emp: String, big: bool, v: int) -> String:
	return "%s|%d|%d" % [emp, int(big), v]


static func _emp(empire: String) -> String:
	return empire if EmpireKit.LOOKS.has(empire) else ""


## A design's model file: art/models/ships/<empire, "independent" for ""><_small|_big>_v<1, 2>.glb.
static func model_path(emp: String, big: bool, v: int) -> String:
	return DIR + "%s_%s_v%d.glb" % [emp if emp != "" else "independent", "big" if big else "small", v + 1]


## Starts the reads of an empire's ships' models (and the raiders', the independents') on workers.
static func warm(empires: Array) -> void:
	for e in empires:
		var emp := _emp(str(e))
		for big in [false, true]:
			if big and emp == Galaxy.HOME_EMPIRE:
				continue   # (the Minoan haulers: MinoanShip)
			for v in VARIANTS:
				if OS.has_feature("web"):
					_later.append([emp, big, v])   # (a browser: one at a time once the game's in - pump; a dozen at once held its main thread back)
				else:
					_start(emp, big, v)


static var _later: Array = []
static var _pumped := -1


## (A browser; Cosmos, a few times a second once it's built) The next queued design
## started when the last is done - unless something has asked for it already.
static func pump() -> void:
	if _pumped >= 0 and not Jobs.done(_pumped):
		return
	_pumped = -1
	while not _later.is_empty():
		var q: Array = _later.pop_front()
		if _cache.has(_key(q[0], q[1], q[2])):
			continue
		_pumped = int(_start(q[0], q[1], q[2])["task"])
		return


static func _start(emp: String, big: bool, v: int) -> Dictionary:
	var k := _key(emp, big, v)
	if _cache.has(k):
		return _cache[k]
	var entry := {"task": -1, "out": [], "mesh": null, "glass": null}
	_cache[k] = entry
	var out: Array = entry["out"]
	entry["task"] = Jobs.add(func(): out.append_array(read(emp, big, v)), false, "ship design")
	return entry


static func _meshes(emp: String, big: bool, v: int) -> Array:
	var e := _start(emp, big, v)
	if int(e["task"]) >= 0:
		Jobs.wait(int(e["task"]))
		e["task"] = -1
	if e["mesh"] == null:
		var out: Array = e["out"]
		var m := ArrayMesh.new()
		if not (out[0][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[0])
			m.set_meta("verts", out[0][Mesh.ARRAY_VERTEX])   # (its shape, for the rooms inside it: CosmosNpcInterior)
			m.set_meta("design", model_path(emp, big, v).get_file().get_basename())   # (which rooms' model fits it: TraderInteriorLook)
			LodKit.later(m, [out[0]], 0, true)   # (its levels of detail, morphing - LodKit, LodMorph)
		e["mesh"] = m
		if not (out[1][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			var g := ArrayMesh.new()
			g.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, out[1])
			g.set_meta("hull_verts", out[1][Mesh.ARRAY_VERTEX])   # (its canopy solid too: CosmosHullGrid)
			e["glass"] = g
	return [e["mesh"], e["glass"]]


## True once every design a ship of `empire` and `kind` could wear is read
## (else their reads are started): a ship is launched when its hull is ready,
## not waited for.
static func ready(empire: String, kind: String) -> bool:
	var emp := _emp(empire)
	var big := kind in ["trader", "freighter", "hauler"]
	var ok := true
	for v in VARIANTS:
		var e := _start(emp, big, v)
		if int(e["task"]) >= 0 and not Jobs.done(int(e["task"])):
			ok = false
	return ok


## (Morpheas saved a ship's model - `path`) The ships' designs read again for the next ships made (your ship's too).
static func forget(path: String) -> void:
	if not path.begins_with(DIR):
		return
	finish()
	_cache.clear()
	if path == MinoanShip.MODEL:
		MinoanShip.forget()


## Every read done (tests, leaving the game: no task left running).
static func finish() -> void:
	for k in _cache:
		if int(_cache[k]["task"]) >= 0:
			Jobs.wait(int(_cache[k]["task"]))
			_cache[k]["task"] = -1


## A ship of `empire` ("pirates": a raider's) into `root`, `reach` its half
## length (m): the nozzles' places, for their glows.
static func place(root: Node3D, empire: String, kind: String, reach: float, seed: int) -> Array:
	var emp := _emp(empire)
	var big := kind in ["trader", "freighter", "hauler"]
	var v := absi(seed) % VARIANTS
	var ms := _meshes(emp, big, v)
	var nominal := BIG if big else SMALL
	var holder := Node3D.new()
	holder.name = "Hull"
	holder.scale = Vector3.ONE * (reach / nominal)
	root.add_child(holder)
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = ms[0]
	body.material_override = EmpireKit.mat("hull", emp)
	holder.add_child(body)
	LodDriver.bind(body)   # (its levels' slide measured from its box)
	if ms[1] != null:
		var gl := MeshInstance3D.new()
		gl.mesh = ms[1]
		gl.material_override = EmpireKit.glass()
		gl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		holder.add_child(gl)
	var out: Array = []
	for e in engines(emp, big, v):
		out.append(Vector3(e[0], e[1], 1.02) * reach)
	return out


## Where a design's engines are (unit space - its half length 1): [x, y, radius].
static func engines(emp: String, big: bool, v: int) -> Array:
	var r := 0.085 if big else 0.07
	match emp:
		"sparta", "pirates":
			return [[-0.2, 0.0, r], [0.0, 0.02, r * 1.1], [0.2, 0.0, r]] if not big else [[-0.26, 0.0, r], [-0.09, 0.0, r], [0.09, 0.0, r], [0.26, 0.0, r]]
		"cyclades":
			return [[-0.11, -0.01, r * 0.8], [0.0, 0.03, r * 0.8], [0.11, -0.01, r * 0.8]]
		"mycenae":
			return [[-0.17, 0.0, r * 1.15], [0.17, 0.0, r * 1.15]] if not big else [[-0.24, 0.0, r * 1.1], [0.0, 0.0, r * 1.1], [0.24, 0.0, r * 1.1]]
	if big:
		return [[-0.24, 0.0, r], [0.0, 0.04, r], [0.24, 0.0, r]]
	return [[-0.17, 0.0, r], [0.17, 0.0, r]] if v == 0 else [[-0.19, 0.0, r * 0.9], [0.0, 0.03, r * 0.9], [0.19, 0.0, r * 0.9]]


# --- The models ----------------------------------------------------------------------

## (Any thread) A design's [hull arrays, glass arrays] (metres, at its nominal size), read from its model: every
## part's faces (a triangle list: positions, normals, zones in the colour, UVs) - the parts named "Glass..." the glass.
static func read(emp: String, big: bool, v: int) -> Array:
	var p := model_path(emp, big, v)
	if big and not FileAccess.file_exists(p):
		p = model_path(emp, false, v)   # (no big design of its own: the small one's, scaled)
	var d := model_arrays(p)
	return [d["hull"], d["glass"]]


## (Any thread) An ECurve model's faces as two triangle lists - {hull, glass} (the parts named "Glass..." the
## glass): each part's surfaces placed where the model has them. Read as a glTF file (its own data - no renderer
## asked: a worker's), the active variant if Morpheas saved one (ModelOverride), a mod's over the game's.
static func model_arrays(path: String) -> Dictionary:
	var out := {"hull": _empty(), "glass": _empty()}
	var file: String = preload("res://scripts/world/models/model_override.gd").read(path)
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if not FileAccess.file_exists(file) or doc.append_from_file(file, st) != OK:
		push_error("EmpireHulls: no model at " + file)
		return out
	var nodes := st.get_nodes()
	var meshes := st.get_meshes()
	for i in nodes.size():
		var n: GLTFNode = nodes[i]
		if n.mesh < 0 or n.mesh >= meshes.size():
			continue
		var xf := Transform3D.IDENTITY
		var k := i
		while k >= 0:
			xf = (nodes[k] as GLTFNode).xform * xf
			k = (nodes[k] as GLTFNode).parent
		var im: ImporterMesh = (meshes[n.mesh] as GLTFMesh).mesh
		var to: Array = out["glass"] if str(n.original_name).begins_with("Glass") else out["hull"]
		for s in im.get_surface_count():
			if im.get_surface_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
				_append(to, im.get_surface_arrays(s), xf)
	return out


static func _empty() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	a[Mesh.ARRAY_COLOR] = PackedColorArray()
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	return a


## A surface's triangles (indexed or not) after `to`'s, moved by `xf`.
static func _append(to: Array, a: Array, xf: Transform3D) -> void:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] != null else PackedColorArray()
	var uv: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	var n := ix.size() if not ix.is_empty() else vs.size()
	var ov: PackedVector3Array = to[Mesh.ARRAY_VERTEX]
	var on: PackedVector3Array = to[Mesh.ARRAY_NORMAL]
	var oc: PackedColorArray = to[Mesh.ARRAY_COLOR]
	var ou: PackedVector2Array = to[Mesh.ARRAY_TEX_UV]
	var nb := xf.basis.inverse().transposed()
	for t in n:
		var i := ix[t] if not ix.is_empty() else t
		ov.append(xf * vs[i])
		on.append((nb * ns[i]).normalized() if i < ns.size() else Vector3.UP)
		oc.append(cs[i] if i < cs.size() else Color(0, 0, 0, 1))
		ou.append(uv[i] if i < uv.size() else Vector2.ZERO)
	to[Mesh.ARRAY_VERTEX] = ov   # (packed arrays are values: put back)
	to[Mesh.ARRAY_NORMAL] = on
	to[Mesh.ARRAY_COLOR] = oc
	to[Mesh.ARRAY_TEX_UV] = ou


# --- Zones: each face of a solid its paint (EmpireKit's zones, in the vertex colour) ---------------------

## (The solids' finish step - ECurveKit: any thread) A solid's mesh, each triangle given its zone by `a`:
##   mode "faces" - an armoured loft: by its segment (zs: the sections' z) and which of the eight faces round it it
##     looks out of (table[segment][face]), its ends' caps (caps: [front, back]);
##   mode "around" - a round loft: by its segment and where round the section it is (bins of `bins`, from +x
##     towards the top; rx, ry: the sections' half width and height);
##   mode "lathe" - a revolved profile (o: its axis's x, y): the zone of the profile's span nearest (prof [[z, r,
##     zone]...] - each span the zone of its far point, as EmpireKit's lathe);
##   mode "slab" - an extruded outline: its faces (looking along one of ns) `face`, its rim `edge`;
##   mode "one" - all `zone`.
## flat: each triangle its own face's normal (the armoured hulls' facets), else the builder's.
static func zoned(mesh: ArrayMesh, a: Dictionary) -> Variant:
	var src := ECurveKit.arrays_of(mesh)   # (any thread: the builder's own data, not the renderer's)
	if src.size() < Mesh.ARRAY_MAX:
		return mesh
	var vs: PackedVector3Array = src[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = src[Mesh.ARRAY_NORMAL] if src[Mesh.ARRAY_NORMAL] != null else PackedVector3Array()
	var uv: PackedVector2Array = src[Mesh.ARRAY_TEX_UV] if src[Mesh.ARRAY_TEX_UV] != null else PackedVector2Array()
	var ix: PackedInt32Array = src[Mesh.ARRAY_INDEX] if src[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
	if ix.is_empty():
		for i in vs.size():
			ix.append(i)
	if bool(a.get("thin", false)):
		var th := _thin(vs, ns, a)
		if not th.is_empty():
			return th
	var flat := bool(a.get("flat", false))
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var ou := PackedVector2Array()
	var wind := 0.0   # (how the builder winds a face seen from outside: the caps added below wound the same)
	var close := bool(a.get("close", false))
	for t in range(0, ix.size() - 2, 3):
		var tri := [ix[t], ix[t + 1], ix[t + 2]]
		var p0 := vs[tri[0]]
		var p1 := vs[tri[1]]
		var p2 := vs[tri[2]]
		var fn := (p1 - p0).cross(p2 - p0)
		if fn.length_squared() < 1e-14:
			continue
		fn = fn.normalized()
		if close and _at_end(a, (p0 + p1 + p2) / 3.0, fn):
			continue   # (the builder's own caps: made again below)
		if not ns.is_empty() and fn.dot(ns[tri[0]] + ns[tri[1]] + ns[tri[2]]) < 0.0:
			fn = -fn
			wind -= 1.0
		else:
			wind += 1.0
		var col := Color(_zone(a, p0, p1, p2, fn) / 16.0, 0.0, 0.0, 1.0)
		for i: int in tri:
			ov.append(vs[i])
			on.append(fn if flat or ns.is_empty() else ns[i])
			oc.append(col)
			ou.append(uv[i] if i < uv.size() else Vector2.ZERO)
	if close:
		# (a loft through straight-sided sections: its caps come out facing in - each end closed here instead,
		# a fan from its middle, facing out)
		for loop: PackedVector3Array in _open_loops(ov):
			var mid := Vector3.ZERO
			for q in loop:
				mid += q
			mid /= loop.size()
			for i in loop.size():
				var pa := loop[i]
				var pb := loop[(i + 1) % loop.size()]
				var fn := (pa - pb).cross(mid - pb) * signf(wind if wind != 0.0 else 1.0)
				if fn.length_squared() < 1e-14:
					continue
				fn = fn.normalized()
				var col := Color(_zone(a, pb, pa, mid, fn) / 16.0, 0.0, 0.0, 1.0)
				for q in [pb, pa, mid]:
					ov.append(q)
					on.append(fn)
					oc.append(col)
					ou.append(Vector2.ZERO)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = ov
	arr[Mesh.ARRAY_NORMAL] = on
	arr[Mesh.ARRAY_COLOR] = oc
	arr[Mesh.ARRAY_TEX_UV] = ou
	return arr if not ov.is_empty() else ArrayMesh.new()   # (arrays: the kit makes the mesh, keeping them on it)


## (An armoured loft: ECurves' loft makes 48 points round each section - most of them in line along its flat
## sides) The loft with the columns of points in line on every section left out (the same shape, its corners
## kept - a sixth of the triangles), flat faces, zoned, its ends closed facing out. Null if the mesh isn't laid out
## as a loft's (its grid first: 49 columns of a point a section) - then zoned as it is. Its surface's arrays.
static func _thin(vs: PackedVector3Array, ns: PackedVector3Array, a: Dictionary) -> Array:
	var rows: int = (a["zs"] as Array).size()
	var cols := 49
	if vs.size() < cols * rows or ns.size() != vs.size():
		return []
	var box := AABB(vs[0], Vector3.ZERO)
	for i in cols * rows:
		box = box.expand(vs[i])
	var tol := maxf(box.size.length() * 1e-4, 1e-6)
	for r in rows:
		if vs[r].distance_to(vs[(cols - 1) * rows + r]) > tol:
			return []   # (not a loft's grid: its seam's columns aren't one)
	# (a column kept unless, on every section, its point lies on the line from the last kept column's to the next's)
	var keep := PackedInt32Array([0])
	for j in range(1, cols - 1):
		var last := keep[keep.size() - 1]
		var drop := true
		for k in range(last + 1, j + 1):
			for r in rows:
				var p := vs[k * rows + r]
				if Geometry3D.get_closest_point_to_segment(p, vs[last * rows + r], vs[(j + 1) * rows + r]).distance_to(p) > tol:
					drop = false
					break
			if not drop:
				break
		if not drop:
			keep.append(j)
	keep.append(cols - 1)
	var ov := PackedVector3Array()
	var on := PackedVector3Array()
	var oc := PackedColorArray()
	var tris: Array = []   # [p0, p1, p2, outward]
	for q in keep.size() - 1:
		var c0 := keep[q]
		var c1 := keep[q + 1]
		for r in rows - 1:
			var p00 := vs[c0 * rows + r]
			var p01 := vs[c0 * rows + r + 1]
			var p10 := vs[c1 * rows + r]
			var p11 := vs[c1 * rows + r + 1]
			var out := ns[c0 * rows + r] + ns[c0 * rows + r + 1] + ns[c1 * rows + r] + ns[c1 * rows + r + 1]
			tris.append([p00, p10, p11, out])
			tris.append([p00, p11, p01, out])
	var first := Vector3.ZERO
	var last_mid := Vector3.ZERO
	for q in keep.size() - 1:
		first += vs[keep[q] * rows]
		last_mid += vs[keep[q] * rows + rows - 1]
	first /= keep.size() - 1
	last_mid /= keep.size() - 1
	var along := (last_mid - first).normalized()
	for q in keep.size() - 1:
		tris.append([first, vs[keep[q] * rows], vs[keep[q + 1] * rows], -along])
		tris.append([last_mid, vs[keep[q] * rows + rows - 1], vs[keep[q + 1] * rows + rows - 1], along])
	for t: Array in tris:
		var p0: Vector3 = t[0]
		var p1: Vector3 = t[1]
		var p2: Vector3 = t[2]
		var fn := (p1 - p0).cross(p2 - p0)
		if fn.length_squared() < 1e-14:
			continue
		fn = fn.normalized()
		if fn.dot(t[3]) > 0.0:
			var x := p1   # (Godot's front faces wind clockwise seen from the front)
			p1 = p2
			p2 = x
		else:
			fn = -fn
		var col := Color(_zone(a, p0, p1, p2, fn) / 16.0, 0.0, 0.0, 1.0)
		for p in [p0, p1, p2]:
			ov.append(p)
			on.append(fn)
			oc.append(col)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = ov
	arr[Mesh.ARRAY_NORMAL] = on
	arr[Mesh.ARRAY_COLOR] = oc
	var uv := PackedVector2Array()
	uv.resize(ov.size())
	arr[Mesh.ARRAY_TEX_UV] = uv
	return arr if not ov.is_empty() else []


## A face of a loft's end caps (facing along the loft, at its first or last section)?
static func _at_end(a: Dictionary, c: Vector3, fn: Vector3) -> bool:
	if not a.has("zs") or absf(fn.z) <= 0.9:
		return false
	var zs: Array = a["zs"]
	var z0 := float(zs[0])
	var z1 := float(zs[zs.size() - 1])
	return c.z < z0 + (z1 - z0) * 0.02 or c.z > z1 - (z1 - z0) * 0.02


## The open ends of triangles `tv` (three points each): the loops of edges only one triangle has, each in the
## way its triangle runs it.
static func _open_loops(tv: PackedVector3Array) -> Array:
	var key := func(p: Vector3) -> Vector3i: return Vector3i(roundi(p.x * 1e4), roundi(p.y * 1e4), roundi(p.z * 1e4))
	var edges := {}
	var at := {}
	for t in range(0, tv.size(), 3):
		for e in 3:
			var ka: Vector3i = key.call(tv[t + e])
			var kb: Vector3i = key.call(tv[t + (e + 1) % 3])
			at[ka] = tv[t + e]
			edges[[ka, kb]] = int(edges.get([ka, kb], 0)) + 1
	var nxt := {}
	for e: Array in edges:
		if not edges.has([e[1], e[0]]):
			nxt[e[0]] = e[1]
	var out: Array = []
	while not nxt.is_empty():
		var k0: Vector3i = nxt.keys()[0]
		var loop := PackedVector3Array()
		var k := k0
		while nxt.has(k):
			loop.append(at[k])
			var n: Vector3i = nxt[k]
			nxt.erase(k)
			k = n
		if loop.size() >= 3:
			out.append(loop)
	return out


static func _zone(a: Dictionary, p0: Vector3, p1: Vector3, p2: Vector3, fn: Vector3) -> int:
	match str(a.get("mode", "one")):
		"slab":
			for n: Vector3 in a["ns"]:
				if absf(fn.dot(n)) > 0.7:
					return int(a["face"])
			return int(a["edge"])
		"lathe":
			var o: Vector2 = a["o"]
			var q := Vector2.ZERO
			for p in [p0, p1, p2]:
				q += Vector2(p.z, Vector2(p.x - o.x, p.y - o.y).length())
			q /= 3.0
			var prof: Array = a["prof"]
			var best := 0
			var bd := INF
			for k in prof.size() - 1:
				var d := Geometry2D.get_closest_point_to_segment(q, Vector2(prof[k][0], prof[k][1]), Vector2(prof[k + 1][0], prof[k + 1][1])).distance_squared_to(q)
				if d < bd:
					bd = d
					best = k
			return int(prof[best + 1][2])
		"faces", "around":
			var c := (p0 + p1 + p2) / 3.0
			var zs: Array = a["zs"]
			if _at_end(a, c, fn):
				return int(a["caps"][0 if c.z < (float(zs[0]) + float(zs[zs.size() - 1])) * 0.5 else 1])
			var k := 0
			while k < zs.size() - 2 and c.z > float(zs[k + 1]):
				k += 1
			var row: Array = a["table"][k]
			if str(a["mode"]) == "faces":
				return int(row[posmod(roundi(atan2(fn.x, fn.y) / (PI / 4.0)), 8)])
			var f := clampf((c.z - float(zs[k])) / maxf(float(zs[k + 1]) - float(zs[k]), 1e-6), 0.0, 1.0)
			var rx := lerpf(float(a["rx"][k]), float(a["rx"][k + 1]), f)
			var ry := lerpf(float(a["ry"][k]), float(a["ry"][k + 1]), f)
			var ang := fposmod(atan2(c.y / maxf(ry, 1e-6), c.x / maxf(rx, 1e-6)), TAU)
			return int(row[mini(int(ang / TAU * row.size()), row.size() - 1)])
	return int(a.get("zone", 0))
