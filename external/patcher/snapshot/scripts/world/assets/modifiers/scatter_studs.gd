extends RefCounted
## Scatter studs: a modifier (Morpheas's recipes - Recipes.run_steps). Small round studs (rivets, bosses)
## added as one new part: along a guide curve, evenly spaced (each standing off the guide's plane - draw the
## guide on a face and they sit on it), or over the surface, spread by area (each on its face, facing out).
## Their look: "hull" - the asset's own hull shader (its gold, steel... zone), else a plain material.
## Each stud: a short cylinder of quads and a domed top (quad rings to a small cap) - few triangles.

const PARAMS := {
	"over": ["guide", ["guide", "surface"]],
	"guide": ["studs"],
	"count": [48, 1, 4000],
	"size": [0.18, 0.005, 20.0],
	"height": [0.6, 0.1, 3.0],
	"look": ["hull", ["hull", "metal", "glow", "stone"]],
	"zone": ["gold", ["gold", "steel", "iron", "accent", "lamp"]],
	"tint": Color(0.78, 0.62, 0.32),
	"sides": [8, 4, 16],
}

const ZONES := {"gold": 13, "steel": 3, "iron": 2, "accent": 1, "lamp": 4}


static func modify(parts: Array, seed: int, params: Dictionary, guides: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 7919 + 17
	var places: Array = []   # [point, normal] (the asset's space)
	var n := int(params["count"])
	if str(params["over"]) == "guide":
		var g: Dictionary = guides.get(str(params["guide"]), {})
		if g.is_empty():
			return parts   # (no such guide: nothing to scatter along)
		var up: Vector3 = (g.get("n", Vector3.UP) as Vector3).normalized()
		var closed := bool(g.get("closed", false))
		for i in n:
			var t := (float(i) / n) if closed else (float(i) / maxf(n - 1, 1))
			places.append([(MorpheasGuides.at(g, t)[0] as Vector3), up])
	else:
		var tris := _faces(parts)
		if tris.is_empty():
			return parts
		var cum := PackedFloat32Array()
		var total := 0.0
		for f in tris:
			total += float(f[1])
			cum.append(total)
		for i in n:
			var k := cum.bsearch(rng.randf() * total)
			var f: Array = tris[mini(k, tris.size() - 1)]
			var a: Vector3 = f[0][0]
			var b: Vector3 = f[0][1]
			var c: Vector3 = f[0][2]
			var u := rng.randf()
			var v := rng.randf()
			if u + v > 1.0:
				u = 1.0 - u
				v = 1.0 - v
			places.append([a + (b - a) * u + (c - a) * v, f[2]])
	var look := str(params["look"])
	var mat: Variant = look
	if look == "hull":
		mat = _hull_of(parts)   # (the asset's hull look - an empire's - if it has one; else a plain metal)
		if mat == null:
			look = "metal"
			mat = "metal"
	var col: Color = Color(float(ZONES.get(str(params["zone"]), 13)) / 16.0, 0.0, 0.0, 1.0) if look == "hull" else params["tint"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := float(params["size"]) * 0.5
	var h := float(params["size"]) * float(params["height"])
	var sides := int(params["sides"])
	for pl in places:
		_stud(st, pl[0], pl[1], r, h, sides, col)
	var arrays := st.commit_to_arrays()
	parts.append({"arrays": arrays, "material": mat, "name": "Studs"})
	return parts


## The material of the parts' empire hull ("hull:<empire>", or the empire shader's material itself) - null: none.
static func _hull_of(parts: Array) -> Variant:
	for p in parts:
		var m: Variant = p.get("material")
		if m is String and str(m).begins_with("hull:"):
			return m
		if m is ShaderMaterial and (m as ShaderMaterial).shader and (m as ShaderMaterial).shader.resource_path.ends_with("empire.gdshader"):
			return m
	return null


## Every triangle of the parts: [[a, b, c], area, normal] (the asset's space).
static func _faces(parts: Array) -> Array:
	var out: Array = []
	for p in parts:
		if str(p.get("name", "")) == "Studs":
			continue
		var x: Transform3D = p["xform"] if p.get("xform") is Transform3D else Transform3D.IDENTITY
		var s := float(p.get("scale", 1.0))
		if s != 1.0:
			x = x.scaled_local(Vector3.ONE * s)
		var a: Array = p["arrays"]
		var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: Variant = a[Mesh.ARRAY_INDEX]
		var idx: PackedInt32Array = ix if ix is PackedInt32Array and not (ix as PackedInt32Array).is_empty() else PackedInt32Array(range(vs.size() - vs.size() % 3))
		for i in range(0, idx.size() - 2, 3):
			var p0 := x * vs[idx[i]]
			var p1 := x * vs[idx[i + 1]]
			var p2 := x * vs[idx[i + 2]]
			var cr := (p1 - p0).cross(p2 - p0)
			var ar := cr.length() * 0.5
			if ar < 1e-8:
				continue
			out.append([[p0, p1, p2], ar, -cr.normalized()])   # (Godot's front faces wind clockwise: the outward normal is the other way)
	return out


## One stud at `at` standing along `nrm`: a cylinder of `sides` quads, then two rings of quads closing to a
## small cap (a fan of its last ring). Faces wind as Godot's front faces do (clockwise from outside).
static func _stud(st: SurfaceTool, at: Vector3, nrm: Vector3, r: float, h: float, sides: int, col: Color) -> void:
	var up := nrm.normalized() if nrm.length_squared() > 1e-8 else Vector3.UP
	var u := up.cross(Vector3.RIGHT if absf(up.x) < 0.9 else Vector3.FORWARD).normalized()
	var v := up.cross(u)
	var rings: Array = [[r, -h * 0.25], [r, h * 0.55], [r * 0.82, h * 0.85], [r * 0.45, h]]   # (sunk a little: no gap on a curved face)
	var pts: Array = []
	for rg in rings:
		var ring: Array = []
		for k in sides:
			var a := TAU * k / sides
			ring.append(at + (u * cos(a) + v * sin(a)) * float(rg[0]) + up * float(rg[1]))
		pts.append(ring)
	var mid := at + up * h * 0.5
	for j in pts.size() - 1:
		for k in sides:
			var k2 := (k + 1) % sides
			_quad(st, pts[j][k], pts[j][k2], pts[j + 1][k2], pts[j + 1][k], mid, col)
	var top := at + up * (h * 1.02)
	var last: Array = pts[pts.size() - 1]
	for k in sides:
		_tri(st, last[k], last[(k + 1) % sides], top, mid, col)


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, inner: Vector3, col: Color) -> void:
	_tri(st, a, b, c, inner, col)
	_tri(st, a, c, d, inner, col)


static func _tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, inner: Vector3, col: Color) -> void:
	var nrm := (b - a).cross(c - a)
	if nrm.length_squared() < 1e-14:
		return
	nrm = nrm.normalized()
	var p := [a, b, c]
	if nrm.dot((a + b + c) / 3.0 - inner) < 0.0:
		nrm = -nrm
		p = [a, c, b]
	for k in [0, 2, 1]:
		st.set_color(col)
		st.set_normal(nrm)
		st.add_vertex(p[k])
