class_name RoadLook
extends RefCounted
## The roads' look (CosmosRoads lays out the network and streams the pieces in): a
## road's stretch as a ribbon draped on the ground - six columns across (its four, and
## its shoulders the shader cuts ragged), SUB rows a point, paved near a city (its
## vertices' red: road.gdshader's flagstones), laid level on a bridge's deck, a
## causeway over the sea's edge - and the material in a world's soil colours.
## Edited live in Morpheas (Talos): this file is the "Roads" entry's source.

const SHADER := preload("res://shaders/world/road.gdshader")
const Bridges := preload("res://scripts/world/life/road_bridges.gd")
const SUB := 2                  # a piece's mesh rows a point (1.5 m apart: the ground's finest quads are ~1.4 m)
const COLS := [-1.25, -0.9, -0.35, 0.35, 0.9, 1.25]   # its columns across (x half its width)
const LIFT := [0.03, 0.07, 0.09, 0.09, 0.07, 0.03]    # each one's height over the ground (m)
const SOIL := Color(0.46, 0.36, 0.26)
const VERGE := Color(0.32, 0.35, 0.2)
const STONE := Color(0.62, 0.59, 0.54)


## A stretch of road: params {shape, pts (unit dirs, CosmosRoads.STEP apart), pave, length, width} (any thread).
static func build(_seed: int, params: Dictionary) -> Array:
	var pts: PackedVector3Array = params["pts"]
	return piece_mesh(params["shape"], pts, 0, pts.size(), 0.0, params.get("pave", Vector2(-1.0, -1.0)), float(params.get("length", 0.0)), float(params.get("width", CosmosRoads.WIDTH)))


## The road material in a world's soil (its look: PlanetGen's).
static func material(L: Dictionary) -> ShaderMaterial:
	var low: Color = L.get("land_low", Color(0.45, 0.36, 0.27))
	var mid: Color = L.get("land_mid", Color(0.4, 0.42, 0.25))
	var m := ShaderMaterial.new()
	m.shader = SHADER
	m.set_shader_parameter("soil", low.lerp(SOIL, 0.6))
	m.set_shader_parameter("verge", mid.lerp(VERGE, 0.4))
	m.set_shader_parameter("stone", STONE.lerp(low, 0.15))
	return m


## Points i0..i1 of a road as a ribbon on the ground: [ArrayMesh, its centre
## (planet-local)]; `s0` its first point's distance along (the shader's UV.y).
## Six columns across: the road's four, and its shoulders (cut out by the
## shader - its edge ragged). `pave`: how far from its a and b ends it's paved
## (a city's: PAVED m; -1 not) - in its vertices' red, the shader's flagstones;
## `length` the whole road's.
static func piece_mesh(shape: PlanetShape, pts: PackedVector3Array, i0: int, i1: int, s0: float, pave := Vector2(-1.0, -1.0), length := 0.0, width := CosmosRoads.WIDTH, deck := PackedFloat32Array()) -> Array:
	var R := shape.radius
	var np := i1 - i0
	if np < 2:
		return []
	var n := (np - 1) * SUB + 1   # (rows: SUB a point - as fine as the ground's mesh, no crest between them over it)
	var cols := COLS
	var lift := LIFT
	var half := width * 0.5
	var mid := pts[i0 + np / 2]
	var centre := mid * (R + maxf(shape.surface(mid), 0.0))
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var nor := PackedVector3Array()
	var tan := PackedFloat32Array()
	var vc := PackedColorArray()
	var C := cols.size()
	vc.resize(n * C)
	verts.resize(n * C)
	uvs.resize(n * C)
	nor.resize(n * C)
	tan.resize(n * C * 4)
	var sides := PackedVector3Array()
	sides.resize(n)
	for r in n:
		var i := i0 + r / SUB
		var t := float(r % SUB) / SUB
		var d := pts[i] if t == 0.0 else pts[i].slerp(pts[i + 1], t).normalized()
		var fwd := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var side := d.cross(fwd).normalized()
		sides[r] = side
		var along := s0 + float(r) * CosmosRoads.STEP / SUB
		var pv := 0.0   # (paved: near a city's end, worn into earth further out)
		if pave.x >= 0.0:
			pv = maxf(pv, smoothstep(pave.x + 40.0, pave.x - 40.0, along))
		if pave.y >= 0.0:
			pv = maxf(pv, smoothstep(pave.y + 40.0, pave.y - 40.0, length - along))
		var dk := -INF   # (on a bridge - `deck`, Bridges.decks: laid on its deck, level across, paved)
		if not deck.is_empty():
			var da := deck[r / SUB]
			var db := deck[mini(r / SUB + 1, np - 1)]
			if da > -INF and (db > -INF or t == 0.0):
				dk = lerpf(da, db, t) if db > -INF else da
		var cw := 0.0   # (over the sea's edge: a causeway - its paved top 1.1 m over the water, its sides sloping into it)
		if dk > -INF:
			pv = 1.0
		elif shape.sea in [1, 3]:
			cw = smoothstep(0.8, -0.3, shape.height(d))
			pv = maxf(pv, cw)
		for c in C:
			vc[r * C + c] = Color(pv, 1.0 if dk > -INF else 0.0, 0, 1)   # (g: on a bridge - the shader's verge off)
			var off: float = cols[c] * half
			if dk > -INF and (c == 0 or c == C - 1):
				off = signf(cols[c]) * (half + Bridges.KERB)   # (its deck paved to the parapets)
			var q := (d * R + side * off).normalized()
			var h := dk if dk > -INF else shape.surface(q)
			if cw > 0.0:
				h = maxf(h, 1.1 * cw * (1.0 if c > 0 and c < C - 1 else 0.15))
			verts[r * C + c] = q * (R + h + float(lift[c])) - centre
			uvs[r * C + c] = Vector2(off / half, along)
	for r in n:
		for c in C:
			var k := r * C + c
			var ra := maxi(r - 1, 0)
			var rb := mini(r + 1, n - 1)
			var ca := maxi(c - 1, 0)
			var cb := mini(c + 1, C - 1)
			var ax := verts[rb * C + c] - verts[ra * C + c]
			var cx := verts[r * C + cb] - verts[r * C + ca]
			var nn := cx.cross(ax).normalized()
			var up := (verts[k] + centre).normalized()
			if nn.dot(up) < 0.0:
				nn = -nn
			nor[k] = nn
			var t := (cx - nn * cx.dot(nn)).normalized()
			tan[k * 4] = t.x
			tan[k * 4 + 1] = t.y
			tan[k * 4 + 2] = t.z
			tan[k * 4 + 3] = 1.0 if nn.cross(t).dot(ax) >= 0.0 else -1.0
	var idx := PackedInt32Array()
	for r in n - 1:
		for c in C - 1:
			var a := r * C + c
			var b := a + 1
			var e := a + C
			var f := e + 1
			# (wound so its top faces up: side x forward is the ground's up)
			idx.append_array([a, e, b, b, e, f])
	# (the winding checked against the ground's up: flipped if it came out facing down)
	var t0 := (verts[idx[1]] - verts[idx[0]]).cross(verts[idx[2]] - verts[idx[0]])
	if t0.dot((verts[idx[0]] + centre).normalized()) > 0.0:
		for k in range(0, idx.size(), 3):
			var tmp := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = tmp
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nor
	arr[Mesh.ARRAY_TANGENT] = tan
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_COLOR] = vc
	arr[Mesh.ARRAY_INDEX] = idx
	return [arr, centre]   # (the arrays: its mesh made on the main thread - meshes made on many workers at once race in the renderer)
