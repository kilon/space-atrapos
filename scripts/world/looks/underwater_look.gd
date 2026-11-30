class_name UnderwaterLook
extends RefCounted
## The sea's life's look (CosmosUnderwater scatters, schools and steers it): from a
## sea world's seed and palette, its plants - kelp, sea grass, corals (branching,
## domes, fans), sponges, urchins - its boulders, three kinds of fish, a ray, an eel
## and a jellyfish, each a mesh (vertex colours; UV.x how supple or which part, UV.y
## the height up it, UV2.x its height) swaying in underwater_flora.gdshader or moved
## in underwater_life.gdshader.
## Edited live in Morpheas (Talos): this file is the "Sea life" entry's source.

const PLANTS := preload("res://shaders/world/underwater_flora.gdshader")
const LIFE := preload("res://shaders/world/underwater_life.gdshader")
const ROCK := preload("res://shaders/world/rock.gdshader")
const CELL := 24.0              # m: a scatter cell
const RANGE := 60.0             # m: the floor's things this far round the eye (the water's murk hides the edge)


## A sea world's life (design_of): params {shape (its PlanetShape - its look)}.
static func build(seed: int, params: Dictionary) -> Dictionary:
	return design_of(params["shape"], seed)


## (Worker) A sea world's undersea life, from its seed and palette: the
## plants' kinds (mesh arrays, how thick, how deep, how big, how clustered),
## the fish (three kinds), a ray, an eel, a jellyfish.
static func design_of(shape: PlanetShape, seed: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed * 53 + 17
	var L := shape.look
	var leaf: Color = L.get("land_mid", Color(0.3, 0.45, 0.25))
	if L.has("flora"):
		leaf = leaf.lerp(L["flora"], float(L.get("flora_k", 0.0)) * 0.6)
	var sand: Color = L.get("land_low", Color(0.7, 0.65, 0.5))
	var noise := FastNoiseLite.new()
	noise.seed = seed + 5
	noise.frequency = 1.0 / 70.0
	noise.fractal_octaves = 2
	var kelp_c := Color(0.42, 0.34, 0.12).lerp(leaf, 0.2)
	var grass_c := Color(0.22, 0.42, 0.18).lerp(leaf, 0.4)
	var plants: Array = []
	# [kind, arrays, per m^2, patchy 0..1, per cluster, spread m, min depth, max depth, size, height, solid]
	plants.append(_kind("kelp", _kelp(rng, kelp_c, 9.0), 0.015, 0.9, 14, 4.5, 4.0, 60.0, Vector2(0.6, 1.3), 9.0, 0.0))
	plants.append(_kind("seagrass", _seagrass(rng, grass_c), 0.09, 0.85, 30, 3.5, 0.5, 11.0, Vector2(0.7, 1.4), 1.0, 0.0, 44.0))
	plants.append(_kind("coral_branch", _coral_branch(rng, _vivid(rng)), 0.012, 0.95, 7, 2.5, 1.2, 18.0, Vector2(0.6, 1.5), 1.1, 0.4, 48.0))
	plants.append(_kind("coral_dome", _coral_dome(rng, _vivid(rng)), 0.008, 0.95, 5, 3.0, 1.0, 20.0, Vector2(0.5, 1.6), 0.6, 0.7, 48.0))
	plants.append(_kind("coral_fan", _coral_fan(rng, _vivid(rng)), 0.007, 0.9, 5, 3.0, 2.5, 26.0, Vector2(0.7, 1.4), 1.3, 0.0, 48.0))
	plants.append(_kind("sponge", _sponge(rng, _vivid(rng).lerp(Color(0.85, 0.6, 0.2), 0.4)), 0.007, 0.8, 4, 3.0, 3.0, 60.0, Vector2(0.6, 1.4), 0.9, 0.25, 56.0))
	plants.append(_kind("urchin", _urchin(rng, Color(0.12, 0.06, 0.12).lerp(_vivid(rng), 0.25)), 0.02, 0.7, 8, 2.0, 0.8, 40.0, Vector2(0.7, 1.3), 0.25, 0.0, 40.0))
	var fish: Array = []
	for i in 3:
		var hue := rng.randf()
		var back := Color.from_hsv(hue, rng.randf_range(0.3, 0.7), rng.randf_range(0.25, 0.5))
		var belly := Color(0.85, 0.88, 0.9).lerp(Color.from_hsv(hue, 0.3, 0.9), 0.3)
		var stripe := Color.from_hsv(fmod(hue + rng.randf_range(0.1, 0.5), 1.0), 0.8, 0.95)
		if i == 0:   # (one silver shoal fish, small and many)
			back = Color(0.2, 0.3, 0.38)
			belly = Color(0.88, 0.9, 0.92)
		var deep := rng.randf_range(1.0, 1.4) if i == 0 else rng.randf_range(1.5, 2.6)
		fish.append({"arrays": _fish(rng, back, belly, stripe, deep, i != 0), "size": rng.randf_range(0.16, 0.24) if i == 0 else rng.randf_range(0.25, 0.45),
			"n": 46 if i == 0 else rng.randi_range(14, 24), "spread": 3.5 if i == 0 else 2.2})
	var ray_c := Color.from_hsv(rng.randf_range(0.05, 0.6), rng.randf_range(0.2, 0.5), rng.randf_range(0.18, 0.32))
	var eel_c := Color.from_hsv(rng.randf_range(0.1, 0.4), rng.randf_range(0.4, 0.7), rng.randf_range(0.25, 0.45))
	var jelly_c := Color.from_hsv(rng.randf_range(0.45, 0.95), rng.randf_range(0.4, 0.8), 1.0)
	return {"seed": seed, "noise": noise, "plants": plants, "fish": fish,
		"rocks": 0.009, "rock_tone": sand.lerp(Color(0.32, 0.36, 0.3), 0.6).darkened(0.25),
		"ray": {"arrays": _ray(rng, ray_c), "size": 1.0},
		"eel": {"arrays": _eel(rng, eel_c, Color(0.75, 0.7, 0.45).lerp(eel_c, 0.3)), "size": rng.randf_range(3.5, 6.0)},
		"jelly": {"arrays": _jelly(rng, jelly_c), "size": rng.randf_range(0.28, 0.42), "glow": rng.randf_range(0.8, 1.6)}}


static func _kind(kind: String, arrays: Array, dens: float, patchy: float, per: int, spread: float, mn: float, mx: float, size: Vector2, h: float, solid: float, near := RANGE + CELL) -> Dictionary:
	return {"kind": kind, "arrays": arrays, "dens": dens, "patchy": patchy, "per": per, "spread": spread, "min": mn, "max": mx, "size": size, "h": h, "solid": solid, "near": near}


static func _vivid(rng: RandomNumberGenerator) -> Color:
	var hues := [0.0, 0.03, 0.08, 0.13, 0.55, 0.8, 0.88, 0.95]   # (reefs' reds, oranges, yellows, blues, purples, pinks)
	return Color.from_hsv(fmod(hues[rng.randi() % hues.size()] + rng.randf_range(-0.02, 0.02) + 1.0, 1.0), rng.randf_range(0.5, 0.85), rng.randf_range(0.6, 0.95))


## A boulder of the sea floor: a lumpy ball, fewer faces than the land's (many, in the murk).
static var _rock: Mesh


static func rock_mesh() -> Mesh:
	if _rock == null:
		var s := SphereMesh.new()
		s.radius = 1.0
		s.height = 2.0
		s.radial_segments = 12
		s.rings = 7
		var arr := s.get_mesh_arrays()
		var n := FastNoiseLite.new()
		n.seed = 31
		n.frequency = 0.9
		n.fractal_octaves = 3
		var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
		for i in verts.size():
			var v := verts[i]
			verts[i] = v * (1.0 + 0.35 * n.get_noise_3dv(v * 1.3)) * Vector3(1.0, 0.8, 0.92)
		arr[Mesh.ARRAY_VERTEX] = verts
		arr[Mesh.ARRAY_NORMAL] = null
		arr[Mesh.ARRAY_TANGENT] = null
		var st := SurfaceTool.new()
		st.create_from_arrays(arr)
		st.generate_normals()
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, st.commit_to_arrays())
		_rock = m
	return _rock


static func life_material(kind: int, size: float, spread: float) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = LIFE
	m.set_shader_parameter("kind", kind)
	m.set_shader_parameter("size", size)
	m.set_shader_parameter("spread", spread)
	return m


# --- Meshes ------------------------------------------------------------------------------------

## A mesh being made: vertex colours; UV.x how supple (plants) or which part
## (animals), UV.y the height up the thing (0..1 of `h`), UV2.x `h`.
class Kit:
	var st := SurfaceTool.new()
	var flex := 0.0
	var h := 1.0

	func _init(height := 1.0) -> void:
		h = height
		st.begin(Mesh.PRIMITIVE_TRIANGLES)

	func v(p: Vector3, c: Color) -> void:
		st.set_color(c)
		st.set_uv(Vector2(flex, p.y / h))
		st.set_uv2(Vector2(h, 0.0))
		st.add_vertex(p)

	## One triangle, its front facing `out` (Godot's: clockwise).
	func tri(a: Vector3, b: Vector3, c: Vector3, out: Vector3, ca: Color, cb: Color, cc: Color) -> void:
		if (c - a).cross(b - a).dot(out) >= 0.0:
			v(a, ca); v(b, cb); v(c, cc)
		else:
			v(a, ca); v(c, cc); v(b, cb)

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, out: Vector3, ca: Color, cb: Color) -> void:
		tri(a, b, c, out, ca, cb, cb)
		tri(a, c, d, out, ca, cb, ca)

	## A tapered tube from `a` to `b` (radii ra, rb), n sides; open ends.
	func tube(a: Vector3, b: Vector3, ra: float, rb: float, n: int, ca: Color, cb: Color) -> void:
		var ax := (b - a).normalized()
		var p := ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.FORWARD).normalized()
		var q := ax.cross(p)
		for i in n:
			var a0 := TAU * i / n
			var a1 := TAU * (i + 1) / n
			var d0 := p * cos(a0) + q * sin(a0)
			var d1 := p * cos(a1) + q * sin(a1)
			var out := (d0 + d1).normalized()
			tri(a + d0 * ra, b + d0 * rb, b + d1 * rb, out, ca, cb, cb)
			tri(a + d0 * ra, b + d1 * rb, a + d1 * ra, out, ca, cb, ca)

	## A ribbon (a blade, a fin) along `pts`, `w` wide at each, across `side`.
	func ribbon(pts: Array, w: Array, side: Vector3, ca: Color, cb: Color) -> void:
		for i in pts.size() - 1:
			var a: Vector3 = pts[i]
			var b: Vector3 = pts[i + 1]
			var out := side.cross(b - a).normalized()
			var t0 := float(i) / (pts.size() - 1)
			var t1 := float(i + 1) / (pts.size() - 1)
			var c0 := ca.lerp(cb, t0)
			var c1 := ca.lerp(cb, t1)
			var wa: float = w[i]
			var wb: float = w[i + 1]
			tri(a - side * wa, a + side * wa, b + side * wb, out, c0, c0, c1)
			tri(a - side * wa, b + side * wb, b - side * wb, out, c0, c1, c1)

	## A lumpy ball, centre `c`, radii `r`; `shade` darkens it to its foot; `grooves` (a brain coral's).
	func lump(rng: RandomNumberGenerator, c: Vector3, r: Vector3, col: Color, seg := 6, grooves := 0.0, half := false) -> void:
		var bumps := [rng.randf() * TAU, rng.randf() * TAU, rng.randf_range(0.06, 0.18)]
		var rows := seg if not half else seg / 2 + 1
		var pts: Array = []
		var cols: Array = []
		for j in rows + 1:
			var row: Array = []
			var crow: Array = []
			var th := PI * j / seg
			for i in seg * 2:
				var ph := TAU * i / (seg * 2)
				var d := Vector3(sin(th) * cos(ph), cos(th), sin(th) * sin(ph))
				var k: float = 1.0 + bumps[2] * sin(ph * 3.0 + bumps[0]) * sin(th * 2.0 + bumps[1])
				row.append(c + d * r * k)
				var shade := 0.72 + 0.32 * (1.0 - float(j) / seg)
				if grooves > 0.0:
					shade *= 1.0 - grooves * (0.5 + 0.5 * sin(th * 17.0 + sin(ph * 5.0) * 2.0) * sin(ph * 11.0 + th * 3.0))
				crow.append(col * Color(shade, shade, shade))
			pts.append(row)
			cols.append(crow)
		for j in rows:
			for i in seg * 2:
				var i2 := (i + 1) % (seg * 2)
				var out: Vector3 = (pts[j][i] + pts[j + 1][i2]) * 0.5 - c
				tri(pts[j][i], pts[j][i2], pts[j + 1][i2], out, cols[j][i], cols[j][i2], cols[j + 1][i2])
				tri(pts[j][i], pts[j + 1][i2], pts[j + 1][i], out, cols[j][i], cols[j + 1][i2], cols[j + 1][i])

	func done(smooth := false) -> Array:
		if smooth:
			st.index()
		st.generate_normals()
		return st.commit_to_arrays()


## Kelp: two or three stipes from a holdfast up to ~`tall` m, long wrinkled
## blades on short stalks all the way up, drooping - supple all through.
static func _kelp(rng: RandomNumberGenerator, col: Color, tall: float) -> Array:
	var k := Kit.new(tall)
	k.lump(rng, Vector3(0, 0.05, 0), Vector3(0.24, 0.14, 0.24), col.darkened(0.5), 4)
	k.flex = 1.0
	for s in rng.randi_range(2, 3):
		var hs := tall * rng.randf_range(0.7, 1.0)
		var a := rng.randf() * TAU
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.14)
		var segs := 6
		var pts: Array = []
		for i in segs + 1:
			var y := hs * i / segs
			pts.append(lean * y + Vector3(sin(i * 0.9 + a) * 0.12, y, cos(i * 0.7 + a) * 0.12) + Vector3(cos(a), 0, sin(a)) * 0.1)
		var stem := col.darkened(0.4)
		for i in segs:
			k.tube(pts[i], pts[i + 1], 0.035, 0.03, 3, stem, stem)
		var blades := int(hs / 0.55)
		for i in blades:
			var f := (i + 0.7) / blades
			var seg := mini(int(f * segs), segs - 1)
			var base: Vector3 = (pts[seg] as Vector3).lerp(pts[seg + 1], f * segs - seg)
			var ang := a + i * 2.39996
			var out := Vector3(cos(ang), 0.0, sin(ang))
			var len := rng.randf_range(0.7, 1.15) * lerpf(0.8, 1.2, f)
			var dir := (out * 0.8 + Vector3(0, rng.randf_range(0.25, 0.7), 0)).normalized()
			var side := dir.cross(Vector3.UP).normalized().rotated(dir, rng.randf_range(-0.5, 0.5))
			var bl: Array = []
			var ws: Array = []
			for j in 5:
				var g := j / 4.0
				bl.append(base + dir * len * g + Vector3(0, -0.3 * g * g * len, 0) + side * sin(g * 9.0 + ang) * 0.03)
				ws.append(lerpf(0.02, 0.11, sin(minf(g * 1.4, 1.0) * PI * 0.5)) * (1.0 - g * 0.55) if j < 4 else 0.012)
			var c0 := col.lerp(Color(0.62, 0.48, 0.14), rng.randf_range(0.0, 0.35))
			k.ribbon(bl, ws, side, c0.darkened(0.25), c0.lightened(0.08))
	return k.done(true)


## Sea grass: a tuft of long supple blades.
static func _seagrass(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(1.0)
	k.flex = 1.0
	for i in rng.randi_range(9, 15):
		var a := rng.randf() * TAU
		var dir := Vector3(cos(a), 0, sin(a))
		var base := dir * rng.randf_range(0.0, 0.2)
		var h := rng.randf_range(0.45, 1.0)
		var lean := rng.randf_range(0.05, 0.3)
		var side := Vector3(-sin(a), 0, cos(a))
		var pts: Array = []
		for j in 4:
			var f := j / 3.0
			pts.append(base + dir * lean * f * f + Vector3(0, h * f, 0))
		var c := col.lightened(rng.randf_range(-0.12, 0.1))
		k.ribbon(pts, [0.022, 0.02, 0.016, 0.004], side, c.darkened(0.35), c.lightened(0.1))
	return k.done(true)


## A branching coral (staghorn): stone, a few stems forking up and out, paler tips.
static func _coral_branch(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(1.1)
	for i in 3:
		var a := TAU * i / 3.0 + rng.randf() * 0.8
		var dir := (Vector3(cos(a) * 0.45, 1.0, sin(a) * 0.45)).normalized()
		_branch(k, rng, Vector3(cos(a), 0, sin(a)) * 0.05, dir, rng.randf_range(0.28, 0.38), 0.06, 2, col)
	k.lump(rng, Vector3(0, 0.02, 0), Vector3(0.18, 0.08, 0.18), col.darkened(0.35), 4)
	return k.done(true)


static func _branch(k: Kit, rng: RandomNumberGenerator, at: Vector3, dir: Vector3, len: float, r: float, depth: int, col: Color) -> void:
	var end := at + dir * len
	var tip := col.lightened(0.35) if depth == 0 else col
	k.tube(at, end, r, r * 0.75, 4, col.darkened(0.1 * depth), tip)
	if depth == 0:
		k.tube(end, end + dir * r * 1.4, r * 0.75, 0.0, 4, tip, tip.lightened(0.15))   # (a blunt tip)
		return
	for i in 2:
		var side := dir.cross(Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1))).normalized()
		var nd := (dir.rotated(side, rng.randf_range(0.35, 0.7)) + Vector3.UP * 0.3).normalized()
		_branch(k, rng, end, nd, len * rng.randf_range(0.7, 0.9), r * 0.75, depth - 1, col)


## Boulder corals: a cluster of squat lumpy heads, grooved.
static func _coral_dome(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(0.6)
	k.lump(rng, Vector3(0, 0.1, 0), Vector3(0.5, 0.42, 0.46), col, 7, 0.4, true)
	for i in rng.randi_range(1, 3):
		var a := rng.randf() * TAU
		var r := rng.randf_range(0.18, 0.3)
		k.lump(rng, Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.45, 0.6) + Vector3(0, 0.04, 0), Vector3(r, r * 0.8, r), col.lerp(Color.from_hsv(col.h + 0.08, col.s, col.v), 0.5), 5, 0.35, true)
	return k.done(true)


## A sea fan (gorgonian): a flat lace of thin branches in one plane, swaying a little.
static func _coral_fan(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(1.3)
	k.flex = 0.3
	_fan(k, rng, Vector3.ZERO, Vector3.UP, 0.32, 0.028, 5, col)
	return k.done(true)


static func _fan(k: Kit, rng: RandomNumberGenerator, at: Vector3, dir: Vector3, len: float, r: float, depth: int, col: Color) -> void:
	var end := at + dir * len
	k.tube(at, end, r, r * 0.8, 3, col.darkened(0.2), col.lightened(0.08 * (5 - depth)))
	if depth == 0:
		return
	for s: float in [-1.0, 1.0]:
		var nd := dir.rotated(Vector3.BACK, s * rng.randf_range(0.3, 0.75)).normalized()
		nd = (nd + Vector3.UP * 0.2).normalized()
		_fan(k, rng, end, nd, len * rng.randf_range(0.65, 0.85), r * 0.8, depth - 1, col)


## Barrel and tube sponges: a cluster of open tubes, bulging, a lip at the
## rim (their insides darker - the shader's back faces).
static func _sponge(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(0.9)
	for i in rng.randi_range(3, 5):
		var at := Vector3(rng.randf_range(-0.25, 0.25), 0, rng.randf_range(-0.25, 0.25))
		var h := rng.randf_range(0.35, 0.85)
		var r := rng.randf_range(0.08, 0.15)
		var tilt := Vector3(at.x, 0, at.z) * 0.5
		var c := col.lerp(Color.from_hsv(fmod(col.h + 0.06, 1.0), col.s, col.v), rng.randf()).lightened(rng.randf_range(-0.1, 0.12))
		var mid := at + (Vector3(0, h, 0) + tilt) * 0.45
		var top := at + Vector3(0, h, 0) + tilt
		k.tube(at, mid, r * 0.75, r * 1.2, 7, c.darkened(0.35), c)
		k.tube(mid, top, r * 1.2, r * 1.0, 7, c, c.lightened(0.1))
		k.tube(top, top + (top - mid).normalized() * 0.03, r * 1.0, r * 1.12, 7, c.lightened(0.1), c.lightened(0.2))
	return k.done(true)


## A sea urchin: a dark ball of spines.
static func _urchin(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(0.25)
	k.lump(rng, Vector3(0, 0.1, 0), Vector3(0.12, 0.09, 0.12), col, 5)
	for i in 18:
		var y := 1.0 - (i + 0.5) / 18.0 * 1.3
		var rr := sqrt(maxf(1.0 - y * y, 0.0))
		var a := i * 2.39996
		var d := Vector3(cos(a) * rr, y, sin(a) * rr).normalized()
		if d.y < -0.3:
			continue
		var base := Vector3(0, 0.1, 0) + d * 0.09
		k.tube(base, base + d * rng.randf_range(0.12, 0.2), 0.012, 0.0, 3, col, col.lightened(0.25))
	return k.done(true)


## A fish, a metre long (scaled): a lofted body, nose to -z, darker back,
## pale belly, a stripe along its flank, a forked tail, fins, eyes.
static func _fish(rng: RandomNumberGenerator, back: Color, belly: Color, stripe: Color, deep: float, striped: bool) -> Array:
	var k := Kit.new(1.0)
	k.flex = 1.0   # (the body: silvery)
	var zs := [-0.5, -0.45, -0.36, -0.22, -0.05, 0.12, 0.25, 0.33]
	var rs := [0.0, 0.04, 0.07, 0.085, 0.082, 0.062, 0.035, 0.016]
	var n := 8
	var rings: Array = []
	var cols: Array = []
	for j in zs.size():
		var row: Array = []
		var crow: Array = []
		for i in n:
			var a := TAU * i / n
			var s := sin(a)
			row.append(Vector3(cos(a) * rs[j], s * rs[j] * deep, zs[j]))
			var c: Color = belly.lerp(back, smoothstep(-0.3, 0.5, s))
			if striped and absf(s) < 0.28 and j > 1 and j < 6:
				c = c.lerp(stripe, 0.75)
			crow.append(c)
		rings.append(row)
		cols.append(crow)
	for j in zs.size() - 1:
		for i in n:
			var i2 := (i + 1) % n
			var out: Vector3 = (rings[j][i] + rings[j + 1][i2]) * 0.5 - Vector3(0, 0, (zs[j] + zs[j + 1]) * 0.5)
			k.tri(rings[j][i], rings[j][i2], rings[j + 1][i2], out, cols[j][i], cols[j][i2], cols[j + 1][i2])
			k.tri(rings[j][i], rings[j + 1][i2], rings[j + 1][i], out, cols[j][i], cols[j + 1][i2], cols[j + 1][i])
	k.flex = 0.0   # (fins)
	var fin := back.darkened(0.15)
	var tailc := fin.lerp(stripe, 0.4 if striped else 0.1)
	var t0 := Vector3(0, 0, 0.31)
	k.tri(t0, Vector3(0, 0.16 * deep, 0.52), Vector3(0, 0.02, 0.44), Vector3.RIGHT, fin, tailc, tailc)
	k.tri(t0, Vector3(0, -0.16 * deep, 0.52), Vector3(0, -0.02, 0.44), Vector3.RIGHT, fin, tailc, tailc)
	var ry := 0.085 * deep
	k.tri(Vector3(0, ry * 0.95, -0.16), Vector3(0, ry + 0.08 * deep, -0.02), Vector3(0, ry * 0.8, 0.12), Vector3.RIGHT, fin, tailc, fin)
	k.tri(Vector3(0, -ry * 0.9, 0.02), Vector3(0, -ry - 0.04 * deep, 0.12), Vector3(0, -ry * 0.6, 0.18), Vector3.RIGHT, fin, fin, fin)
	for s: float in [-1.0, 1.0]:
		k.tri(Vector3(s * 0.07, -0.02, -0.2), Vector3(s * 0.16, -0.06, -0.08), Vector3(s * 0.07, -0.04, -0.1), Vector3.UP, fin, tailc, fin)
		k.lump(rng, Vector3(s * 0.042, 0.022 * deep, -0.4), Vector3.ONE * 0.016, Color(0.02, 0.02, 0.03), 3)
	return k.done(true)


## A ray: a broad flat diamond of wings (span x -1..1, swept back), a pale
## belly, spots on its back, a long thin tail, its eyes on top.
static func _ray(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(1.0)
	var nu := 16
	var ns := 6
	var belly := Color(0.85, 0.84, 0.8)
	var spots := rng.randf() < 0.7
	for side: float in [1.0, -1.0]:   # (top, bottom)
		var grid: Array = []
		var cg: Array = []
		for i in nu + 1:
			var u := -1.0 + 2.0 * i / nu
			var au := absf(u)
			var chord := 1.15 * pow(1.0 - au, 0.75) + 0.04
			var lead := -0.5 + 0.42 * au
			var row: Array = []
			var crow: Array = []
			for j in ns + 1:
				var s := float(j) / ns
				var th := 0.1 * pow(1.0 - au, 1.5) * sin(PI * s)
				var p := Vector3(u, side * th * (1.0 if side > 0 else 0.55), lead + chord * s)
				row.append(p)
				var c := col
				if side < 0:
					c = belly
				elif spots and fmod(absf(sin(u * 37.0 + s * 19.0) * 43758.5), 1.0) > 0.78:
					c = col.lightened(0.45)
				crow.append(c)
			grid.append(row)
			cg.append(crow)
		var out := Vector3.UP * side
		for i in nu:
			for j in ns:
				k.tri(grid[i][j], grid[i + 1][j], grid[i + 1][j + 1], out, cg[i][j], cg[i + 1][j], cg[i + 1][j + 1])
				k.tri(grid[i][j], grid[i + 1][j + 1], grid[i][j + 1], out, cg[i][j], cg[i + 1][j + 1], cg[i][j + 1])
	k.tube(Vector3(0, 0, 0.6), Vector3(0, 0.0, 1.9), 0.03, 0.004, 4, col, col.darkened(0.3))
	for s: float in [-1.0, 1.0]:
		k.lump(rng, Vector3(s * 0.12, 0.07, -0.32), Vector3.ONE * 0.025, Color(0.03, 0.03, 0.03), 3)
		k.tri(Vector3(s * 0.08, 0.0, -0.46), Vector3(s * 0.16, -0.01, -0.62), Vector3(s * 0.2, 0.0, -0.42), Vector3.UP, col, col.darkened(0.2), col)
	return k.done(true)


## An eel (or a sea serpent, the big ones): a long body, a metre (scaled),
## head at -z, mottled, a fin ribbon down its back.
static func _eel(rng: RandomNumberGenerator, col: Color, belly: Color) -> Array:
	var k := Kit.new(1.0)
	var n := 28
	var sides := 7
	var rings: Array = []
	var cols: Array = []
	for j in n + 1:
		var f := float(j) / n
		var z := -0.5 + f
		var r := 0.032 * (0.75 + 0.25 * sin(minf(f * 6.0, PI * 0.5))) * (1.0 - pow(f, 2.2) * 0.9)
		if f < 0.04:
			r *= f / 0.04 * 0.7 + 0.3
		var row: Array = []
		var crow: Array = []
		for i in sides:
			var a := TAU * i / sides
			row.append(Vector3(cos(a) * r, sin(a) * r * 1.15, z))
			var c: Color = belly.lerp(col, smoothstep(-0.4, 0.3, sin(a)))
			if fmod(absf(sin(f * 91.0 + a * 3.0) * 43758.5), 1.0) > 0.8:
				c = c.darkened(0.35)
			crow.append(c)
		rings.append(row)
		cols.append(crow)
	for j in n:
		for i in sides:
			var i2 := (i + 1) % sides
			var out: Vector3 = (rings[j][i] + rings[j + 1][i2]) * 0.5 - Vector3(0, 0, -0.5 + (j + 0.5) / n)
			k.tri(rings[j][i], rings[j][i2], rings[j + 1][i2], out, cols[j][i], cols[j][i2], cols[j + 1][i2])
			k.tri(rings[j][i], rings[j + 1][i2], rings[j + 1][i], out, cols[j][i], cols[j + 1][i2], cols[j + 1][i])
	var fin: Array = []
	var ws: Array = []
	for j in range(4, n + 1, 3):
		var f := float(j) / n
		fin.append(Vector3(0, 0.03 * (1.0 - f * 0.8) + 0.006, -0.5 + f))
		ws.append(0.0)
	# (the fin: a ribbon standing up - its "width" upward)
	for j in fin.size() - 1:
		var a: Vector3 = fin[j]
		var b: Vector3 = fin[j + 1]
		var hgt := 0.014
		k.quad(a, a + Vector3(0, hgt, 0), b + Vector3(0, hgt, 0), b, Vector3.RIGHT, col.darkened(0.2), col.lightened(0.1))
	for s: float in [-1.0, 1.0]:
		k.lump(rng, Vector3(s * 0.02, 0.016, -0.475), Vector3.ONE * 0.007, Color(0.85, 0.75, 0.2), 3)
	return k.done(true)


## A jellyfish (unit, scaled): a domed bell open beneath (UV.x 0), trailing
## tentacles and frilled arms (UV.x 1); its glow is the shader's.
static func _jelly(rng: RandomNumberGenerator, col: Color) -> Array:
	var k := Kit.new(1.0)
	var sides := 14
	var rows := 5
	var pts: Array = []
	for j in rows + 1:
		var th := (PI * 0.5) * j / rows
		var row: Array = []
		for i in sides:
			var a := TAU * i / sides
			var r := sin(th) * (1.0 + 0.06 * sin(a * 7.0) * float(j) / rows)
			row.append(Vector3(cos(a) * r, cos(th) * 0.75 - 0.1 * pow(float(j) / rows, 3.0), sin(a) * r))
		pts.append(row)
	for j in rows:
		for i in sides:
			var i2 := (i + 1) % sides
			var out: Vector3 = (pts[j][i] + pts[j + 1][i2]) * 0.5
			var c0 := col.lightened(0.3 * (1.0 - float(j) / rows))
			var c1 := col.lightened(0.3 * (1.0 - float(j + 1) / rows))
			k.tri(pts[j][i], pts[j][i2], pts[j + 1][i2], out, c0, c0, c1)
			k.tri(pts[j][i], pts[j + 1][i2], pts[j + 1][i], out, c0, c1, c1)
	k.flex = 1.0
	for i in 10:
		var a := TAU * (i + 0.5) / 10.0
		var top := Vector3(cos(a) * 0.92, -0.08, sin(a) * 0.92)
		var len := rng.randf_range(1.6, 2.8)
		var pts2: Array = []
		for j in 6:
			pts2.append(top + Vector3(0, -len * j / 5.0, 0) - Vector3(cos(a), 0, sin(a)) * 0.15 * j / 5.0)
		k.ribbon(pts2, [0.025, 0.02, 0.016, 0.012, 0.008, 0.002], Vector3(-sin(a), 0, cos(a)), col, col.darkened(0.3))
	for i in 4:
		var a := TAU * i / 4.0 + 0.4
		var pts3: Array = []
		var ws: Array = []
		for j in 6:
			var f := j / 5.0
			pts3.append(Vector3(cos(a) * 0.12, -0.05 - 1.1 * f, sin(a) * 0.12) + Vector3(sin(f * 9.0 + a) * 0.06, 0, cos(f * 7.0 + a) * 0.06))
			ws.append(0.09 * (1.0 - f * 0.6))
		k.ribbon(pts3, ws, Vector3(-sin(a), 0, cos(a)), col.lightened(0.25), col)
	return k.done()
