class_name CaveLook
extends RefCounted
## The caves' look (CosmosVoxels keeps the cells of rock round you, PlanetCaves shapes them): the rock by the cave's
## kind - wet bedded limestone (karst), blue ice, black basalt with glowing cracks (lava), dark rock veined with
## crystal (crystal), dry grey rock (dry) - all one shader (cave.gdshader); the dripstone: stalactites from finger-thin
## straws to spears metres long under the roofs (thickest under the roofs' highs and along their rifts, where the
## water comes through), stalagmites under them, columns where the two have met, draperies hung from sloping roofs,
## crystals on the crystal caves' floors and walls - a few shared meshes, instanced (MultiMesh), placed on a worker
## from a cell's own mesh (its roof's and floor's points) where they would grow; the lakes' water (or lava, or ice), a
## skylight's shaft of light. Edited live in Morpheas (Talos): this file is the "Caves" entry's source.

## Each kind: the rock's tones (shader parameters) and how much of each dripstone grows (a m² of roof / floor).
const KINDS := {
	"karst": {"rock_a": Color(0.6, 0.55, 0.47), "rock_b": Color(0.36, 0.32, 0.27), "floor_col": Color(0.25, 0.2, 0.15), "stain": Color(0.62, 0.42, 0.22),
		"wet": 0.8, "rough": 0.85, "beds": 1.0, "worms": 1.0, "drip": Color(0.86, 0.8, 0.68), "drip_b": Color(0.66, 0.55, 0.42),
		"roof": 0.3, "floor": 0.05, "curtain": 0.08, "gems": 0.0, "big": 1.0},
	"ice": {"rock_a": Color(0.55, 0.7, 0.8), "rock_b": Color(0.3, 0.45, 0.58), "floor_col": Color(0.85, 0.9, 0.95), "stain": Color(0.7, 0.82, 0.9),
		"wet": 0.3, "rough": 0.4, "beds": 0.4, "ice": 1.0, "drip": Color(0.75, 0.88, 0.96), "drip_b": Color(0.45, 0.65, 0.82), "drip_ice": 1.0,
		"roof": 0.5, "floor": 0.03, "curtain": 0.05, "gems": 0.0, "big": 0.8},
	"lava": {"rock_a": Color(0.2, 0.18, 0.17), "rock_b": Color(0.1, 0.09, 0.09), "floor_col": Color(0.16, 0.13, 0.12), "stain": Color(0.45, 0.25, 0.12),
		"wet": 0.0, "rough": 0.92, "beds": 0.35, "cracks": 1.0, "drip": Color(0.16, 0.14, 0.13), "drip_b": Color(0.08, 0.07, 0.07),
		"roof": 0.2, "floor": 0.04, "curtain": 0.0, "gems": 0.0, "big": 0.25},
	"crystal": {"rock_a": Color(0.36, 0.34, 0.4), "rock_b": Color(0.18, 0.17, 0.22), "floor_col": Color(0.2, 0.18, 0.22), "stain": Color(0.4, 0.5, 0.6),
		"wet": 0.4, "rough": 0.8, "beds": 0.6, "crystal": 1.0, "drip": Color(0.7, 0.72, 0.76), "drip_b": Color(0.45, 0.46, 0.52),
		"roof": 0.18, "floor": 0.03, "curtain": 0.02, "gems": 0.04, "big": 0.6},
	"dry": {"rock_a": Color(0.5, 0.47, 0.43), "rock_b": Color(0.3, 0.28, 0.26), "floor_col": Color(0.36, 0.33, 0.29), "stain": Color(0.45, 0.4, 0.34),
		"wet": 0.05, "rough": 0.95, "beds": 0.7, "drip": Color(0.62, 0.58, 0.52), "drip_b": Color(0.42, 0.39, 0.35),
		"roof": 0.08, "floor": 0.02, "curtain": 0.0, "gems": 0.0, "big": 0.5},
}
const CRYSTAL_COL := Color(0.45, 0.85, 1.0)   # (the crystals' glow; a world's own tint over it - CosmosVoxels)
const MOST := 400               # dripstones a cell at most
const SOLID_R := 0.28           # m: a dripstone this thick or more stops you and your bolts (PlanetCaves.drips)
const ROOF := -0.7              # (a point of a cell's mesh is roof where its normal's this far down, floor where it's FLOOR up)
const FLOOR := 0.75
const HEAD := 2.2               # m kept clear over a floor under most stalactites (you walk under them)

## Morpheas's properties: the kind shown, and how much of each grows (x its own).
const PROPS := [
	["Dripstone", [
		["kind", 0, ["karst", "ice", "lava", "crystal", "dry"], "The kind of cave: limestone, ice, a lava tube, crystal, dry rock."],
		["many", 1.0, 0.0, 4.0, "How many dripstones grow (x the kind's own)."],
		["long", 1.0, 0.3, 2.5, "How long the stalactites hang (x their own)."],
	]],
]

const STONES := {"karst": 1, "ice": 0, "lava": 3, "crystal": 4, "dry": 2}   # (each kind's stone: rock_tex.gdshaderinc's layers)

static var _meshes := {}


## The rock of a cave of `kind` on a world `radius` m round (`noise`: the shared 3D noise).
static func rock_material(kind: String, radius: float, noise: Texture3D) -> ShaderMaterial:
	var K: Dictionary = KINDS.get(kind, KINDS["dry"])
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world/cave.gdshader")
	m.set_shader_parameter("noise_tex", noise)
	(load("res://scripts/world/looks/surface_tex.gd") as GDScript).call("ensure")
	m.set_shader_parameter("stone", int(STONES.get(kind, 2)))
	m.set_shader_parameter("radius", radius)
	m.set_shader_parameter("planet_inv", Projection.IDENTITY)
	for k in ["rock_a", "rock_b", "floor_col", "stain"]:
		m.set_shader_parameter(k, K[k])
	for k in ["wet", "rough", "beds", "ice", "cracks", "crystal", "worms"]:
		m.set_shader_parameter(k, float(K.get(k, 0.0)))
	m.set_shader_parameter("crystal_col", CRYSTAL_COL)
	return m


## The dripstone of a cave of `kind`: smooth, wet calcite (paler at the tips), ice, basalt - one shader with the rock's.
static func drip_material(kind: String, radius: float, noise: Texture3D) -> ShaderMaterial:
	var K: Dictionary = KINDS.get(kind, KINDS["dry"])
	var m := rock_material(kind, radius, noise)
	m.set_shader_parameter("rock_a", K["drip"])
	m.set_shader_parameter("rock_b", K["drip_b"])
	m.set_shader_parameter("floor_col", K["drip"])
	m.set_shader_parameter("beds", 0.0)
	m.set_shader_parameter("worms", 0.0)
	m.set_shader_parameter("crystal", 0.0)
	m.set_shader_parameter("cracks", float(K.get("cracks", 0.0)) * 0.3)
	m.set_shader_parameter("ice", float(K.get("drip_ice", 0.0)))
	m.set_shader_parameter("wet", maxf(float(K["wet"]), 0.2) + 0.15)
	m.set_shader_parameter("drip", 1.0)
	m.set_shader_parameter("sky_k", 0.0)
	return m


## The crystals: clear, glowing from within.
static func gem_material(radius: float, noise: Texture3D, col := CRYSTAL_COL) -> ShaderMaterial:
	var m := rock_material("crystal", radius, noise)
	m.set_shader_parameter("gem", 1.0)
	m.set_shader_parameter("crystal_col", col)
	m.set_shader_parameter("sky_k", 0.0)
	return m


## A lake's surface: still dark water, lava's crust, ice.
static func water_material(kind: String) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world/cave_water.gdshader")
	m.set_shader_parameter("mode", 1 if kind == "lava" else (2 if kind == "ice" else 0))
	return m


## A skylight's shaft of daylight: a soft beam, dust in it.
static func shaft_material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/world/light_shaft.gdshader")
	return m


# --- The meshes (shared) -------------------------------------------------------------------

## The dripstone's shared meshes (made once): "cone" (a stalactite or stalagmite - its base round y 0, radius 1, its
## tip at y 1), "column" (y 0 to 1, flared at both ends), "curtain" (a folded sheet hung from y 0 down to y 1), "gem"
## (a six-sided crystal, its point at y 1).
static func meshes() -> Dictionary:
	if _meshes.is_empty():
		_meshes = {"cone": _lathe(func(t: float) -> float: return pow(1.0 - t, 1.25) * (1.0 + 0.1 * sin(t * 37.0)) + 0.012, 10, 12),
			"column": _lathe(func(t: float) -> float: return 0.42 + 0.58 * pow(absf(2.0 * t - 1.0), 2.5) + 0.06 * sin(t * 29.0), 10, 12),
			"curtain": _curtain(), "gem": _gem()}
	return _meshes


## A round shape about y (`prof`: its radius at height t, 0..1), lumpy (rings of growth, a little off round).
static func _lathe(prof: Callable, sides: int, rings: int) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pts: Array = []
	for j in rings + 1:
		var t := float(j) / rings
		var r: float = prof.call(t)
		var row := PackedVector3Array()
		for i in sides:
			var a := TAU * i / sides
			var wob := 1.0 + 0.09 * sin(a * 3.0 + t * 7.0) + 0.05 * sin(a * 5.0 - t * 11.0)
			row.append(Vector3(cos(a) * r * wob, t, sin(a) * r * wob))
		pts.append(row)
	for j in rings:
		for i in sides:
			var i2 := (i + 1) % sides
			var a: Vector3 = pts[j][i]
			var b: Vector3 = pts[j][i2]
			var c: Vector3 = pts[j + 1][i2]
			var d: Vector3 = pts[j + 1][i]
			for v: Vector3 in [a, b, c, a, c, d]:   # (Godot's front faces wind clockwise)
				st.set_uv(Vector2(float(i) / sides, v.y))
				st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _curtain() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 14
	var ny := 6
	var th := 0.035
	var at := func(i: int, j: int, side: float) -> Vector3:
		var x := float(i) / nx - 0.5
		var bottom := 0.55 + 0.3 * sin(x * 11.0 + 0.7) * sin(x * 4.0) + 0.15 * cos(x * 23.0)
		var y := float(j) / ny * bottom
		var fold := 0.09 * sin(x * TAU * 3.0) * (0.4 + y)
		return Vector3(x, y, fold + side * th * (1.0 - y * 0.6))
	for side in [1.0, -1.0]:
		for j in ny:
			for i in nx:
				var a: Vector3 = at.call(i, j, side)
				var b: Vector3 = at.call(i + 1, j, side)
				var c: Vector3 = at.call(i + 1, j + 1, side)
				var d: Vector3 = at.call(i, j + 1, side)
				var tri: Array = [a, c, b, a, d, c] if side > 0.0 else [a, b, c, a, c, d]
				for v: Vector3 in tri:
					st.set_uv(Vector2(v.x + 0.5, v.y))
					st.add_vertex(v)
	for i in nx:   # (its fringe: the hem between its faces)
		var a: Vector3 = at.call(i, ny, 1.0)
		var b: Vector3 = at.call(i + 1, ny, 1.0)
		var c: Vector3 = at.call(i + 1, ny, -1.0)
		var d: Vector3 = at.call(i, ny, -1.0)
		for v: Vector3 in [a, b, c, a, c, d]:
			st.set_uv(Vector2(v.x + 0.5, v.y))
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


static func _gem() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring := func(y: float, r: float) -> PackedVector3Array:
		var out := PackedVector3Array()
		for i in 6:
			var a := TAU * i / 6.0
			out.append(Vector3(cos(a) * r, y, sin(a) * r))
		return out
	var r0: PackedVector3Array = ring.call(0.0, 1.0)
	var r1: PackedVector3Array = ring.call(0.72, 0.9)
	var tip := Vector3(0.05, 1.0, 0.0)
	for i in 6:
		var i2 := (i + 1) % 6
		for v: Vector3 in [r0[i], r0[i2], r1[i2], r0[i], r1[i2], r1[i], r1[i], r1[i2], tip]:
			st.add_vertex(v)
	st.generate_normals()
	return st.commit()


## A lake's surface: a flat disc `r` m round (its edge under the rock: the bowl's).
static func lake_mesh(r: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 40
	for i in n:
		var a := TAU * i / n
		var b := TAU * (i + 1) / n
		for v: Vector3 in [Vector3.ZERO, Vector3(cos(b), 0, sin(b)) * r, Vector3(cos(a), 0, sin(a)) * r]:
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(v.x, v.z))
			st.add_vertex(v)
	return st.commit()


## A skylight's beam: an open tube `len` m from y 0 (the sky) down, `r` m round, wider at its foot (UV.y 0 top, 1 foot).
static func shaft_mesh(r: float, len: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := 16
	var rings := 6
	for j in rings:
		for i in n:
			var quad: Array = []
			for c in [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]]:
				var a := TAU * float(c[0]) / n
				var t := float(c[1]) / rings
				var rr := r * lerpf(0.8, 1.35, t)
				quad.append(Vector3(cos(a) * rr, -len * t, sin(a) * rr))
			for k in [0, 1, 2, 0, 2, 3]:
				var v: Vector3 = quad[k]
				st.set_uv(Vector2(atan2(v.z, v.x) / TAU + 0.5, -v.y / len))
				st.add_vertex(v)
	return st.commit()


# --- Where they grow (a worker's) -----------------------------------------------------------

## (Worker) The dripstone of one cell of a cave (`o` its corner; `verts`, `norms` its rock mesh's points - local to `o`,
## `vox` m apart) of `kind` (`cv` the planet's PlanetCaves: the floors under the stalactites looked up in it): each mesh's
## MultiMesh buffer (12 floats an instance, local to `o`), and the big ones' solids [a (3), b (3), radius] (planet-local).
## The same cell always grows the same: every choice a hash of the point it's made at.
static func place(cv: PlanetCaves, o: Vector3, vox: float, verts: PackedVector3Array, norms: PackedVector3Array, kind: String, many := 1.0, long := 1.0) -> Dictionary:
	var K: Dictionary = KINDS.get(kind, KINDS["dry"])
	var out := {"cone": PackedFloat32Array(), "column": PackedFloat32Array(), "curtain": PackedFloat32Array(), "gem": PackedFloat32Array(), "solids": PackedFloat32Array()}
	var area := vox * vox
	var n_all := 0
	for vi in verts.size():
		if n_all >= MOST:
			break
		var lp := verts[vi]
		var p := o + lp
		var up := p.normalized()
		var nrm := norms[vi]
		var ny := nrm.dot(up)
		var h0 := _h(p, 1)
		# (where the water comes through: in patches - the roof's highs, its rifts - most of them)
		var patch := clampf(0.5 + cv._rough.get_noise_3dv(p * 0.3) * 1.3, 0.0, 1.0)
		if ny < ROOF:
			var rate := float(K["roof"]) * many * area * (0.06 + 3.0 * patch * patch * patch * patch)   # (groves, bare rock between)
			if h0 >= rate:
				continue
			n_all += _stalactite(cv, out, p, lp, up, K, long, patch)
		elif ny < -0.3:
			if h0 < float(K["curtain"]) * many * area * patch * 2.0:   # (a drapery under a sloping roof, along its slope)
				var down := (-nrm - up * (-nrm).dot(up))
				if down.length() < 0.05:
					continue
				down = down.normalized()
				var w := lerpf(0.6, 2.4, _h(p, 3)) * long
				var hh := lerpf(0.3, 1.4, _h(p, 4)) * long
				var side := down.cross(up).normalized()   # (its sheet: down the slope and down; its width along the slope)
				_put(out["curtain"], Basis(down * w, -up * hh, side * w * 0.9), lp + up * 0.08)
				n_all += 1
		elif ny > FLOOR:
			if h0 < float(K["floor"]) * many * area * (0.1 + 2.0 * patch * patch) * (1.0 if vox < 0.75 else 0.35):   # (a lone stalagmite, its stalactite long gone - fewer on a great cavern's floor)
				var hgt := lerpf(0.15, 1.3, pow(_h(p, 5), 2.0)) * long
				var r := hgt * lerpf(0.13, 0.26, _h(p, 6)) + 0.03
				_mite(out, p, lp, up, hgt, r)
				n_all += 1
			elif h0 < (float(K["floor"]) + float(K["gems"]) * 4.0) * many * area and float(K["gems"]) > 0.0:
				n_all += _gems(out, lp, up, nrm, p)
		elif absf(ny) < 0.5 and float(K["gems"]) > 0.0 and h0 < float(K["gems"]) * many * area * patch * 2.0:
			n_all += _gems(out, lp, up, nrm, p)
	return out


## A stalactite at roof point `p` (`lp` local) - from a soda straw to a spear metres long; under it, if there's floor,
## its stalagmite; where they'd meet, a column. How many it made.
static func _stalactite(cv: PlanetCaves, out: Dictionary, p: Vector3, lp: Vector3, up: Vector3, K: Dictionary, long: float, patch: float) -> int:
	var u := _h(p, 7)
	var len := 0.0
	var r := 0.0
	if u < 0.5:   # (straws and fingers)
		len = lerpf(0.08, 0.45, _h(p, 8))
		r = lerpf(0.012, 0.035, _h(p, 9))
	elif u < 0.88:
		len = lerpf(0.4, 1.6, _h(p, 8))
		r = len * lerpf(0.055, 0.11, _h(p, 9))
	else:   # (the great ones: under the roof's highs most)
		len = lerpf(1.5, 5.5, pow(_h(p, 8), 1.5)) * float(K["big"]) * (0.5 + patch)
		r = len * lerpf(0.07, 0.13, _h(p, 9))
	len *= long
	var gap := _floor_gap(cv, p - up * 0.05, 40.0)
	if gap < INF and gap > 6.0 and _h(p, 14) > 5.0 / (5.0 + gap):
		return 0   # (a high roof: fewer of them - the water gathers into fewer, bigger ones)
	var made := 0
	if gap < INF and gap < 6.5 and u > 0.8 and _h(p, 10) < 0.5 and gap > 1.0:   # (they've met: a column floor to roof)
		var cr := clampf(gap * 0.09, 0.22, 0.8)
		var c1 := _side(up, p)
		_put(out["column"], Basis(c1 * cr, -up * (gap + 0.25), up.cross(c1) * cr), lp + up * 0.1)
		_solid(out, p - up * gap, p, cr * 0.85)
		return 1
	if gap < INF:
		var room := gap - HEAD if gap > HEAD + 0.6 else gap * 0.35
		if len > room:
			len = maxf(room, 0.05)
			r = minf(r, len * 0.2 + 0.012)
	var t1 := _side(up, p)
	_put(out["cone"], Basis(t1 * r, -up * len, up.cross(t1) * r), lp + up * minf(r * 0.6, 0.15))
	made += 1
	if r >= SOLID_R:
		_solid(out, p - up * len * 0.7, p, r * 0.6)
	if gap < INF and len > 0.35 and _h(p, 11) < 0.4:   # (its stalagmite, under it: stubbier)
		var hgt := minf(gap * 0.5, len * lerpf(0.4, 1.1, _h(p, 12)) + 0.1)
		if gap - len - hgt > 0.25:
			_mite(out, p - up * gap, lp - up * gap, up, hgt, minf(r * 1.4 + 0.04, hgt * 0.3))
			made += 1
	return made


static func _mite(out: Dictionary, p: Vector3, lp: Vector3, up: Vector3, hgt: float, r: float) -> void:
	var t1 := _side(up, p)
	_put(out["cone"], Basis(t1 * r, up * hgt, -up.cross(t1) * r), lp - up * minf(r * 0.5, 0.2))
	if r >= SOLID_R:
		_solid(out, p, p + up * hgt * 0.6, r * 0.7)


## A cluster of crystals out of the rock at `lp` (normal `nrm`).
static func _gems(out: Dictionary, lp: Vector3, up: Vector3, nrm: Vector3, p: Vector3) -> int:
	var n := 2 + int(_h(p, 13) * 4.0)
	for k in n:
		var axis := (nrm + Vector3(_h(p, 20 + k) - 0.5, _h(p, 30 + k) - 0.5, _h(p, 40 + k) - 0.5) * 1.1).normalized()
		var len := lerpf(0.2, 1.1, pow(_h(p, 50 + k), 1.6))
		var r := len * lerpf(0.12, 0.2, _h(p, 60 + k))
		var t1 := _side(axis, p)
		_put(out["gem"], Basis(t1 * r, axis * len, axis.cross(t1) * -r), lp - axis * 0.06)
	return n


## Down from `p` to the floor (the caves' air ends): m, or INF (none within `most`).
static func _floor_gap(cv: PlanetCaves, p: Vector3, most: float) -> float:
	var up := p.normalized()
	var d := 0.0
	while d < most:
		d += 0.5
		if cv.air(p - up * d) < 0.0:
			var lo := d - 0.5
			var hi := d
			for k in 4:
				var mid := (lo + hi) * 0.5
				if cv.air(p - up * mid) < 0.0:
					hi = mid
				else:
					lo = mid
			return lo
	return INF


static func _side(up: Vector3, p: Vector3) -> Vector3:
	var t := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	return t.rotated(up, _h(p, 2) * TAU)


## An instance into a MultiMesh buffer (its rows: 3 x 4) - turned right way out (its axes right-handed).
static func _put(buf: PackedFloat32Array, b: Basis, at: Vector3) -> void:
	if b.determinant() < 0.0:
		b.x = -b.x
	buf.append_array(PackedFloat32Array([b.x.x, b.y.x, b.z.x, at.x, b.x.y, b.y.y, b.z.y, at.y, b.x.z, b.y.z, b.z.z, at.z]))


static func _solid(out: Dictionary, a: Vector3, b: Vector3, r: float) -> void:
	var buf: PackedFloat32Array = out["solids"]   # (a packed array's passed by reference: this one's out's own)
	_add(buf, PackedFloat32Array([a.x, a.y, a.z, b.x, b.y, b.z, r]))


static func _add(buf: PackedFloat32Array, v: PackedFloat32Array) -> void:
	buf.append_array(v)


## A hash of point `p` (its 2 cm cell) and `salt`: 0..1 - the same wherever, whenever it's looked at.
static func _h(p: Vector3, salt: int) -> float:
	var q := Vector3i((p * 50.0).round())
	var x := hash(q.x * 73856093 ^ q.y * 19349663 ^ q.z * 83492791 ^ salt * 2654435761)
	return float(x & 0xFFFFFF) / 16777216.0


# --- Morpheas -------------------------------------------------------------------------------

## A showcase of a kind's dripstone (Morpheas's): its rock as a floor and a roof 6 m over it, a cell's dripstone
## grown between them - {kind, roof (ArrayMesh arrays), floor, instances: {mesh name: buffer}}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	var P: Dictionary = params.get("props", {})
	var kinds := ["karst", "ice", "lava", "crystal", "dry"]
	var kind: String = kinds[clampi(int(P.get("kind", 0)), 0, 4)] if not params.has("kind") else str(params["kind"])
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var R := 3000.0
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var cv := PlanetCaves.new()
	cv.radius = R
	var c := Vector3(0, R, 0)
	cv._tube(c + Vector3(-12, 0, 0), c + Vector3(12, 0, 0), 8.0, 8.0, 0.45, 0.4, 0)
	cv._index(null)
	for x in range(-20, 21):
		for z in range(-20, 21):
			var off := Vector3(x * 0.25 + rng.randf() * 0.1, 0.0, z * 0.25 + rng.randf() * 0.1)
			verts.append(Vector3(off.x, 3.6, off.z))
			norms.append(Vector3.DOWN)
			verts.append(Vector3(off.x, -3.2, off.z))
			norms.append(Vector3.UP)
	var got := place(cv, c, 0.25, verts, norms, kind, float(P.get("many", 1.0)) * 4.0, float(P.get("long", 1.0)))
	return {"kind": kind, "instances": got, "origin": c}
