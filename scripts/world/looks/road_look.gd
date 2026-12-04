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

## Its properties (AssetProps: Morpheas's sliders - the defaults the road as the game lays it).
const PROPS := [
	["Course", [
		["road_offset", 0.0, -4.0, 4.0, "The road moved sideways off its line (m)."],
		["wander", 0.0, 0.0, 3.0, "How far it sways from side to side along its way (m)."],
		["bumps", 0.0, 0.0, 0.4, "Ups and downs along it (m): a rough, uneven track."],
		["levelling", 0.0, 0.0, 1.0, "How far it's levelled out of the ground's rises and dips, cut and filled (1: flat at its middle's height)."],
		["sag", 0.0, -2.0, 2.0, "Its middle sunk (under 0) or raised (over 0) over the stretch (m)."],
		["lift_ends", 0.0, 0.0, 2.0, "Its two ends raised off the ground (m), as onto a causeway's ramps."],
		["climb", 0.0, -3.0, 3.0, "Its far end raised over its start (m): a grade laid over the ground's."],
		["trim_start", 0.0, 0.0, 0.45, "How much of the stretch is left out at its start (of its length)."],
		["trim_end", 0.0, 0.0, 0.45, "How much of the stretch is left out at its end (of its length)."],
	]],
	["Paving", [
		["pave_reach", 0.0, -120.0, 300.0, "How much further out of the town it's paved (m; under 0 not as far)."],
		["pave_far", -1.0, -1.0, 400.0, "How far it's paved from its far end too (m; -1 not at all)."],
		["pave_fade", 1.0, 0.1, 4.0, "How long the paving takes to give way to earth (x its own 80 m)."],
		["pave_strength", 1.0, 0.0, 1.0, "How fully it's paved where it is: 1 whole flagstones, less worn through to the earth."],
		["wear", 0.0, 0.0, 1.0, "Worn patches in the paving: the earth showing through here and there."],
		["stone_patches", 0.0, 0.0, 1.0, "Patches of flagstones on the earth road, where it's been mended."],
		["centre_paving", 0, ["the design's own", "paved middle", "paved edges"], "A paved strip down its middle, or its edges kerbed in stone, all along it."],
		["verges", 0, ["the design's own", "none"], "Its grassy verges (the shader's), or none: stone or earth to its edge."],
		["verge_paving", 1.0, 0.0, 1.0, "How much of the paving reaches its shoulders (x its own)."],
		["track_paving", 1.0, 0.0, 1.0, "How much of the paving reaches its wheel tracks (x its own)."],
	]],
	["Mesh", [
		["rows_per_point", 2, 1, 4, "Its mesh's rows between two of the road's points (finer follows the ground closer)."],
		["extra_columns", 0, 0, 3, "Columns added between each two across it (a finer cross-section)."],
	]],
]

## Its parts (AssetParts): the ribbon, one piece.
const PARTS := [
	["road", "Road", "Roads", [
		["Cross-section", [
			["road_width", 1.0, 0.4, 2.5, "The road's width (x its own)."],
			["track_width", 1.0, 0.6, 1.3, "How far apart its wheel tracks run (x their own)."],
			["rut_spread", 1.0, 0.2, 2.0, "How far apart the ruts in its middle run (x their own)."],
			["shoulder_width", 1.0, 0.2, 3.0, "Its shoulders' width beyond the tracks (x their own)."],
			["asymmetry", 0.0, -0.6, 0.6, "One side wider than the other (over 0 its right, under 0 its left; of its half width)."],
			["taper", 1.0, 0.3, 2.0, "Its width at its far end (x its own): narrowing or widening along it."],
			["flare_ends", 0.0, 0.0, 1.5, "Its ends widened (x its width more), as where it meets a town's gate."],
		]],
		["Height", [
			["raise", 0.0, -0.05, 0.6, "The whole road raised over the ground (m)."],
			["crown_height", 1.0, 0.0, 5.0, "How high its middle stands (x its own): a crowned road sheds the rain."],
			["track_lift", 1.0, 0.0, 5.0, "How high its wheel tracks stand (x their own)."],
			["edge_lift", 1.0, 0.0, 6.0, "How high its outer edges stand over the ground (x their own)."],
			["kerb_height", 0.0, 0.0, 0.3, "Its tracks' outer line raised as a kerb (m)."],
			["ditch", 0.0, 0.0, 0.5, "Its outer edges sunk into ditches (m)."],
			["camber", 0.0, -0.4, 0.4, "Its right side raised over its left (m; under 0 the other way): banked."],
		]],
		["Edges", [
			["edge_ragged", 0.0, 0.0, 0.6, "Its edges broken and uneven: how far they wander in and out (m)."],
			["edge_wave", 0.0, 0.0, 0.8, "Its edges swelling in and out along it (m)."],
		]],
	]],
]


## A stretch of road: params {shape, pts (unit dirs, CosmosRoads.STEP apart), pave, length, width, props (its
## properties' values - AssetProps.values; none: the game's road)} (any thread).
static func build(_seed: int, params: Dictionary) -> Array:
	var pts: PackedVector3Array = params["pts"]
	return piece_mesh(params["shape"], pts, 0, pts.size(), 0.0, params.get("pave", Vector2(-1.0, -1.0)), float(params.get("length", 0.0)), float(params.get("width", CosmosRoads.WIDTH)),
		PackedFloat32Array(), params.get("props", {}))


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
## `length` the whole road's. `v`: its properties' values (PROPS, PARTS - AssetProps.values; {} the game's: its own).
static func piece_mesh(shape: PlanetShape, pts: PackedVector3Array, i0: int, i1: int, s0: float, pave := Vector2(-1.0, -1.0), length := 0.0, width := CosmosRoads.WIDTH, deck := PackedFloat32Array(), v := {}) -> Array:
	var R := shape.radius
	var np := i1 - i0
	if np < 2:
		return []
	var sub: int = v.get("rows_per_point", SUB)
	var n := (np - 1) * sub + 1   # (rows: SUB a point - as fine as the ground's mesh, no crest between them over it)
	var cols: Array = COLS
	var lift: Array = LIFT
	var kinds: Array = []   # (each column's: 0 the middle, 1 a track, 2 an edge - what its properties move)
	for o: float in COLS:
		kinds.append(0 if absf(o) < 0.5 else (1 if absf(o) < 1.0 else 2))
	if not v.is_empty():
		cols = []
		lift = []
		for c in COLS.size():
			var o: float = COLS[c]
			var a := absf(o)
			var k: int = kinds[c]
			# (each column out by its band's width - added on, so the defaults move nothing)
			if k == 0:
				a += a * (float(v["rut_spread"]) - 1.0)
			elif k == 1:
				a += a * (float(v["track_width"]) - 1.0)
			else:
				a += 0.9 * (float(v["track_width"]) - 1.0) + (a - 0.9) * (float(v["shoulder_width"]) - 1.0)
			a += a * float(v["asymmetry"]) * signf(o)
			cols.append(a * signf(o))
			var L: float = LIFT[c] * float(v[["crown_height", "track_lift", "edge_lift"][k]])
			L += float(v["raise"]) + (float(v["kerb_height"]) if k == 1 else 0.0) - (float(v["ditch"]) if k == 2 else 0.0)
			L += float(v["camber"]) * o / 2.5
			lift.append(L)
		var extra: int = v["extra_columns"]
		if extra > 0:   # (columns between each two: their places and heights between theirs)
			var c2: Array = []
			var l2: Array = []
			var k2: Array = []
			for c in cols.size():
				if c > 0:
					for e in extra:
						var f := float(e + 1) / (extra + 1)
						c2.append(lerpf(cols[c - 1], cols[c], f))
						l2.append(lerpf(lift[c - 1], lift[c], f))
						k2.append(mini(kinds[c - 1], kinds[c]))
				c2.append(cols[c])
				l2.append(lift[c])
				k2.append(kinds[c])
			cols = c2
			lift = l2
			kinds = k2
	var half := width * 0.5
	var mid := pts[i0 + np / 2]
	var centre := mid * (R + maxf(shape.surface(mid), 0.0))
	# (its course's properties: none moved - nothing done)
	var W := 1.0 if v.is_empty() else float(v["road_width"])
	var r0 := 0 if v.is_empty() else int(float(v["trim_start"]) * (n - 1))
	var r1 := n - 1 if v.is_empty() else (n - 1) - int(float(v["trim_end"]) * (n - 1))
	var h_mid := 0.0
	if not v.is_empty() and float(v["levelling"]) > 0.0:
		h_mid = shape.surface(mid)
	var nr := r1 - r0 + 1
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var nor := PackedVector3Array()
	var tan := PackedFloat32Array()
	var vc := PackedColorArray()
	var C := cols.size()
	vc.resize(nr * C)
	verts.resize(nr * C)
	uvs.resize(nr * C)
	nor.resize(nr * C)
	tan.resize(nr * C * 4)
	var sides := PackedVector3Array()
	sides.resize(nr)
	for rr in nr:
		var r := r0 + rr
		var i := i0 + r / sub
		var t := float(r % sub) / sub
		var d := pts[i] if t == 0.0 else pts[i].slerp(pts[i + 1], t).normalized()
		var fwd := pts[mini(i + 1, pts.size() - 1)] - pts[maxi(i - 1, 0)]
		var side := d.cross(fwd).normalized()
		sides[rr] = side
		var along := s0 + float(r) * CosmosRoads.STEP / sub
		var pv := 0.0   # (paved: near a city's end, worn into earth further out)
		var fade := 40.0 if v.is_empty() else 40.0 * float(v["pave_fade"])
		var px := pave.x if v.is_empty() or pave.x < 0.0 else pave.x + float(v["pave_reach"])
		var py := pave.y if v.is_empty() or float(v["pave_far"]) < 0.0 else maxf(pave.y, float(v["pave_far"]))
		if px >= 0.0:
			pv = maxf(pv, smoothstep(px + fade, px - fade, along))
		if py >= 0.0:
			pv = maxf(pv, smoothstep(py + fade, py - fade, length - along))
		var dk := -INF   # (on a bridge - `deck`, Bridges.decks: laid on its deck, level across, paved)
		if not deck.is_empty():
			var da := deck[r / sub]
			var db := deck[mini(r / sub + 1, np - 1)]
			if da > -INF and (db > -INF or t == 0.0):
				dk = lerpf(da, db, t) if db > -INF else da
		var cw := 0.0   # (over the sea's edge: a causeway - its paved top 1.1 m over the water, its sides sloping into it)
		if dk > -INF:
			pv = 1.0
		elif shape.sea in [1, 3]:
			cw = smoothstep(0.8, -0.3, shape.height(d))
			pv = maxf(pv, cw)
		# (the course's: how wide here, how far off its line, how high over the ground)
		var u := float(r) / maxf(n - 1, 1)
		var wr := W
		var shift := 0.0
		var hadd := 0.0
		if not v.is_empty():
			var ends := pow(1.0 - sin(PI * u), 2.0)
			wr *= 1.0 + (float(v["taper"]) - 1.0) * u + float(v["flare_ends"]) * ends
			shift = float(v["road_offset"]) + float(v["wander"]) * sin(along / 23.0)
			hadd = float(v["bumps"]) * sin(along / 3.7) * cos(along / 9.1) + float(v["sag"]) * sin(PI * u) + float(v["lift_ends"]) * ends + float(v["climb"]) * u
			pv *= float(v["pave_strength"])
			if float(v["wear"]) > 0.0:
				pv *= 1.0 - float(v["wear"]) * _n01(along / 9.0)
			if float(v["stone_patches"]) > 0.0 and _n01(along / 13.0 + 50.0) < float(v["stone_patches"]) * 0.6:
				pv = 1.0
		for c in C:
			var pc := pv
			var vg := 1.0 if dk > -INF else 0.0
			if not v.is_empty():
				if kinds[c] == 2:
					pc *= float(v["verge_paving"])
				elif kinds[c] == 1:
					pc *= float(v["track_paving"])
				if int(v["centre_paving"]) == kinds[c] + 1 and kinds[c] < 2:
					pc = 1.0   # (a paved middle strip, or kerbed edges)
				if int(v["verges"]) == 1:
					vg = 1.0
			vc[rr * C + c] = Color(pc, vg, 0, 1)   # (g: on a bridge - the shader's verge off)
			var off: float = cols[c] * half * wr
			if dk > -INF and (c == 0 or c == C - 1):
				off = signf(cols[c]) * (half + Bridges.KERB)   # (its deck paved to the parapets)
			if not v.is_empty() and kinds[c] == 2:
				off += signf(cols[c]) * (float(v["edge_ragged"]) * (_n01(along * 0.71 + c * 17.0) - 0.5) * 2.0 + float(v["edge_wave"]) * sin(along / 11.0 + c))
			var q := (d * R + side * (off + shift)).normalized()
			var h := dk if dk > -INF else shape.surface(q)
			if cw > 0.0:
				h = maxf(h, 1.1 * cw * (1.0 if c > 0 and c < C - 1 else 0.15))
			if not v.is_empty():
				h = lerpf(h, h_mid, float(v["levelling"])) + hadd
			verts[rr * C + c] = q * (R + h + float(lift[c])) - centre
			uvs[rr * C + c] = Vector2(off / half, along)
	n = nr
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


## A smooth noise in 0..1 along one line (the same everywhere: a road's wear doesn't move with its seed).
static func _n01(x: float) -> float:
	var i := floorf(x)
	var f := x - i
	var a := fposmod(sin(i * 12.9898) * 43758.5453, 1.0)
	var b := fposmod(sin((i + 1.0) * 12.9898) * 43758.5453, 1.0)
	return lerpf(a, b, f * f * (3.0 - 2.0 * f))
