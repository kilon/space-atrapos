class_name VoxelsLook
extends RefCounted
## Dug ground's look (CosmosVoxels keeps the chunks round you): where a planet's ground
## has been carved (digging, its caves), voxels - solid below the heightfield except
## inside the carves (PlanetShape.density), sampled every VOXEL m in CHUNK m cubes and
## meshed by surface nets (a vertex in each voxel the surface crosses, a quad across
## each crossed edge) - pits, trenches, tunnels, overhangs; only round the carves (the
## heightfield draws the rest). Drawn with the planet's own terrain material.
## Edited live in Morpheas (Talos): this file is the "Dug ground" entry's source.

const CHUNK := 8.0
const VOXEL := 0.5
const N := 16                   # voxels a chunk side
const RIM := 0.9                # m: a quad kept within this of a carve's sphere (past its roughest and the shader's cut: overlapping the heightfield)

## Morpheas's properties (AssetProps) for its preview's dig (plan) and the mesher - the game digs its own (no
## properties: its chunks as they are).
const PROPS := [
	["Dig", [
		["dig_size", 1.0, 0.4, 2.5, "Every carve of the dig wider or narrower (x its own)."],
		["dig_sink", 0.0, -4.0, 2.0, "The whole dig sunk deeper (under 0) or raised (m)."],
		["dig_tilt", 0.0, -45.0, 45.0, "The whole dig leaning over (degrees from straight down), about where it breaks the ground."],
		["dig_stretch", 1.0, 0.5, 2.0, "Every carve of the dig further apart (x their own), from where it breaks the ground."],
	]],
	["Voxels", [
		["voxel_size", 0.5, 0.25, 1.0, "How fine the voxels are (m): smoother walls (small) or blockier ones (big)."],
		["blocky", 0.0, 0.0, 1.0, "The walls' points pulled to their voxels' middles: smooth (0) or stepped like blocks (1)."],
	]],
]
## Its parts (AssetParts): the dig's mouth (its first carves, where it breaks the ground - the chunks at the ground's
## level) and its shaft (the rest, below them). Each part's properties shape its own carves.
const PARTS := [
	["mouth", "Mouth", "Dug ground", [
		["Carves", [
			["mouth_radius", 1.0, 0.4, 2.5, "How wide the mouth's carves are (x their own)."],
			["mouth_depth", 0.0, -4.0, 4.0, "The mouth sunk deeper (under 0) or raised (m)."],
			["mouth_shift_x", 0.0, -4.0, 4.0, "The mouth moved along the dig's line (m)."],
			["mouth_shift_z", 0.0, -4.0, 4.0, "The mouth moved across the dig's line (m)."],
			["mouth_spacing", 1.0, 0.3, 2.5, "How far the mouth's carves reach down from the ground (x their own)."],
			["mouth_extend", 0, 0, 6, "More carves continuing the mouth's line, as far apart as its last two."],
			["mouth_taper", 1.0, 0.3, 2.0, "Its carves narrower (under 1) or wider (over 1) towards the mouth's last."],
			["mouth_lean", 0.0, -2.0, 2.0, "Each carve of the mouth moved sideways a little more than the one above it (m a carve)."],
		]],
		["Detail", [
			["mouth_jitter", 0.0, 0.0, 1.5, "Its carves nudged about at random (m): a rougher, hand-dug look."],
			["mouth_wobble", 0.0, 0.0, 2.0, "The mouth's line swung from side to side (m)."],
			["mouth_split", 0.0, 0.0, 2.5, "Each carve of the mouth made two side by side, this far apart (m): wider and lobed."],
			["mouth_rough", 0.0, 0.0, 1.0, "Each carve of the mouth broken into a cluster of smaller ones: lumpy walls."],
			["mouth_bowl", 0.0, 0.0, 6.0, "A wide shallow bowl carved round the top of the mouth (its radius, m; 0 none)."],
			["mouth_niche", 0.0, 0.0, 3.0, "A pocket carved off the side of the mouth's last carve (its radius, m; 0 none)."],
			["mouth_steps", 0, 0, 6, "Steps carved down into the mouth from one side (how many)."],
		]],
	]],
	["shaft", "Shaft", "Dug ground", [
		["Carves", [
			["shaft_radius", 1.0, 0.4, 2.5, "How wide the shaft's carves are (x their own)."],
			["shaft_depth", 0.0, -4.0, 4.0, "The shaft sunk deeper (under 0) or raised (m)."],
			["shaft_shift_x", 0.0, -4.0, 4.0, "The shaft moved along the dig's line (m)."],
			["shaft_shift_z", 0.0, -4.0, 4.0, "The shaft moved across the dig's line (m)."],
			["shaft_spacing", 1.0, 0.3, 2.5, "How far the shaft's carves reach down from the ground (x their own)."],
			["shaft_extend", 0, 0, 6, "More carves continuing the shaft's line, as far apart as its last two."],
			["shaft_taper", 1.0, 0.3, 2.0, "Its carves narrower (under 1) or wider (over 1) towards the shaft's last."],
			["shaft_lean", 0.0, -2.0, 2.0, "Each carve of the shaft moved sideways a little more than the one above it (m a carve)."],
		]],
		["Detail", [
			["shaft_jitter", 0.0, 0.0, 1.5, "Its carves nudged about at random (m): a rougher, hand-dug look."],
			["shaft_wobble", 0.0, 0.0, 2.0, "The shaft's line swung from side to side (m)."],
			["shaft_split", 0.0, 0.0, 2.5, "Each carve of the shaft made two side by side, this far apart (m): wider and lobed."],
			["shaft_rough", 0.0, 0.0, 1.0, "Each carve of the shaft broken into a cluster of smaller ones: lumpy walls."],
			["shaft_bowl", 0.0, 0.0, 6.0, "A wide shallow bowl carved round the top of the shaft (its radius, m; 0 none)."],
			["shaft_niche", 0.0, 0.0, 3.0, "A pocket carved off the side of the shaft's last carve (its radius, m; 0 none)."],
			["shaft_steps", 0, 0, 6, "Steps carved down into the shaft from one side (how many)."],
		]],
	]],
]


## The chunk at `params.corner` of params.shape's carved ground (its carves near it: shape.digs_near).
static func build(_seed: int, params: Dictionary) -> Array:
	var shape: PlanetShape = params["shape"]
	var o: Vector3 = params["corner"]
	return mesh_chunk(shape, o, shape.digs_near(o + Vector3.ONE * CHUNK * 0.5, CHUNK + 1.0))


## Morpheas's dig (its preview's): a `kind` ("pit", "trench", "tunnel") of carves `r` m wide on ground `radius` m
## round, `up` the ground's up, `along` its line - shaped by properties `P` (PROPS, PARTS'): {mouth: [[dir, r, top]...],
## shaft: [...]} (each carve: its direction, radius, its middle's height over the ground). Its parts' defaults: the dig
## as it was (a pit three carves down, a trench seven along, a tunnel nine sloping down).
static func plan(kind: String, r: float, radius: float, P: Dictionary, up := Vector3.UP, along := Vector3.RIGHT) -> Dictionary:
	var spots: Array = []   # [direction, its middle's height]
	match kind:
		"trench":
			for i in 7:
				spots.append([(up * radius + along * (i - 3) * r * 0.9).normalized(), -r * 0.4])
		"tunnel":
			for i in 9:
				spots.append([(up * radius + along * i * r * 0.8).normalized(), -r * 0.3 - i * r * 0.45])
		_:
			for i in 3:
				spots.append([up, -r * 0.5 - i * r * 0.8])
	var nm := maxi(int(ceil(spots.size() / 3.0)), 1)   # (its first third: the mouth; the rest its shaft)
	var rk := float(P.get("dig_size", 1.0))
	var sink := float(P.get("dig_sink", 0.0))
	var tilt := deg_to_rad(float(P.get("dig_tilt", 0.0)))
	var stretch := float(P.get("dig_stretch", 1.0))
	var side := up.cross(along).normalized()
	var out := {}
	var groups := {"mouth": spots.slice(0, nm), "shaft": spots.slice(nm)}
	for g: String in groups:
		var moved := rk != 1.0 or sink != 0.0 or tilt != 0.0 or stretch != 1.0
		for k in P:
			if str(k).begins_with(g + "_") and float(P[k]) != float(DEFAULTS.get(str(k).trim_prefix(g + "_"), 0.0)):
				moved = true
		if not moved:   # (as it was, exactly)
			out[g] = (groups[g] as Array).map(func(e): return [e[0], r, e[1]])
			continue
		var pts: Array = []   # [point, r]
		var g0 := up * radius   # (where it breaks the ground: the whole dig stretched and leant about it)
		for e: Array in groups[g]:
			var q := (e[0] as Vector3) * (radius + float(e[1]))
			q = g0 + ((q - g0) * stretch).rotated(side, tilt)
			pts.append([q, r * rk])
		out[g] = _group(pts, g, P, radius, up, along, side, sink, absi(hash(g)) % 1000 + 7)
	return out


## One part's carves (`pts`: [point, r] each) shaped by its properties (`g`: "mouth" / "shaft") - [dir, r, top] each.
static func _group(pts: Array, g: String, P: Dictionary, radius: float, up: Vector3, along: Vector3, side: Vector3, sink: float, seed: int) -> Array:
	if pts.is_empty():
		return []
	var n0 := pts.size()
	var ext := int(P.get(g + "_extend", 0))
	if ext > 0:   # (more along its line: as far apart as its last two - or straight down)
		var step: Vector3 = (pts[n0 - 1][0] - pts[n0 - 2][0]) if n0 > 1 else -up * float(pts[0][1]) * 0.8
		for k in ext:
			pts.append([(pts[pts.size() - 1][0] as Vector3) + step, pts[n0 - 1][1]])
	var first: Vector3 = (pts[0][0] as Vector3).normalized() * radius   # (the ground over its first: spaced from there)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var out: Array = []
	var n := pts.size()
	for i in n:
		var p: Vector3 = pts[i][0]
		var rr := float(pts[i][1]) * _gv(P, g, "radius", 1.0)
		var t := float(i + 1) / n
		p = first + (p - first) * _gv(P, g, "spacing", 1.0)
		p += up * (_gv(P, g, "depth", 0.0) + sink) + along * _gv(P, g, "shift_x", 0.0) + side * (_gv(P, g, "shift_z", 0.0) + _gv(P, g, "lean", 0.0) * (i + 1))
		rr *= lerpf(1.0, _gv(P, g, "taper", 1.0), t)
		if _gv(P, g, "wobble", 0.0) != 0.0:
			p += side * _gv(P, g, "wobble", 0.0) * sin((i + 1) * 1.7)
		if _gv(P, g, "jitter", 0.0) != 0.0:
			p += Vector3(rng.randf_range(-1, 1), rng.randf_range(-1, 1), rng.randf_range(-1, 1)) * _gv(P, g, "jitter", 0.0)
		var split := _gv(P, g, "split", 0.0)
		var rough := _gv(P, g, "rough", 0.0)
		var at: Array = [p] if split == 0.0 else [p - along * split * 0.5, p + along * split * 0.5]
		for q: Vector3 in at:
			if rough > 0.0:   # (a cluster of smaller carves in its place)
				for k in 4:
					var o := Vector3(cos(k * TAU / 4.0), (k % 2) * 0.6 - 0.3, sin(k * TAU / 4.0))
					out.append(_carve(q + o * rr * rough * 0.45, rr * (1.0 - rough * 0.35), radius))
			else:
				out.append(_carve(q, rr, radius))
	var top_p: Vector3 = pts[0][0] + up * (_gv(P, g, "depth", 0.0) + sink)
	if _gv(P, g, "bowl", 0.0) > 0.0:   # (a wide shallow bowl round its top)
		var bw := _gv(P, g, "bowl", 0.0)
		out.append(_carve(top_p + up * (float(pts[0][1]) * 0.5 - bw * 0.35), bw, radius))
	var last: Vector3 = out[out.size() - 1][0] * (radius + float(out[out.size() - 1][2]))
	if _gv(P, g, "niche", 0.0) > 0.0:   # (a pocket off its last carve's side)
		var nr := _gv(P, g, "niche", 0.0)
		out.append(_carve(last + side * (float(pts[n - 1][1]) + nr * 0.5), nr, radius))
	for k in int(P.get(g + "_steps", 0)):   # (steps down into it from one side)
		var sr := float(pts[0][1]) * 0.45
		out.append(_carve(top_p - side * (float(pts[0][1]) + sr * (1.6 + k * 1.4)) + up * (sr * 0.2 - k * sr * 0.5), sr, radius))
	return out


## Part `g`'s property `k` (its default `d`).
static func _gv(P: Dictionary, g: String, k: String, d: float) -> float:
	return float(P.get(g + "_" + k, d))


## Each part's properties' defaults (their keys less the part's).
const DEFAULTS := {"radius": 1.0, "spacing": 1.0, "taper": 1.0}


static func _carve(p: Vector3, r: float, radius: float) -> Array:
	return [p.normalized(), r, p.length() - radius]


## (Worker) A chunk's mesh arrays (vertices relative to its corner `o`), [] if
## nothing of it's drawn: the density on its grid (and a voxel round it, for
## the seams), the heights from a grid of their own over its patch of ground.
## (`vox`, `blocky`: Morpheas's - the voxels' size, how far each point's pulled to its voxel's middle; the game's VOXEL, 0.)
static func mesh_chunk(shape: PlanetShape, o: Vector3, pk: PackedFloat64Array, vox := VOXEL, blocky := 0.0) -> Array:
	var R := shape.radius
	var nn := int(round(CHUNK / vox))
	var S := nn + 3                   # samples a side: -1 .. nn + 1
	# The ground's heights: on the chunk's tangent plane, every half voxel's
	# worth, bilinear between (a cube's few metres of ground: smooth enough).
	var cc := o + Vector3.ONE * CHUNK * 0.5
	var up := cc.normalized()
	var t1 := up.cross(Vector3.UP if absf(up.y) < 0.9 else Vector3.RIGHT).normalized()
	var t2 := up.cross(t1)
	var HS := vox
	var half := CHUNK * 0.95 + 1.5
	var HN := int(ceil(half * 2.0 / HS)) + 1
	var hg := PackedFloat32Array()
	hg.resize(HN * HN)
	var base := cc.normalized() * R
	for j in HN:
		for i in HN:
			var q := base + t1 * (-half + i * HS) + t2 * (-half + j * HS)
			hg[j * HN + i] = shape.height(q.normalized())
	var dens := PackedFloat32Array()
	dens.resize(S * S * S)
	for k in S:
		for j in S:
			for i in S:
				var p := o + Vector3(i - 1, j - 1, k - 1) * vox
				var r0 := p.length()
				var d := p / r0 * R
				var a := clampf(((d - base).dot(t1) + half) / HS, 0.0, HN - 1.001)
				var b := clampf(((d - base).dot(t2) + half) / HS, 0.0, HN - 1.001)
				var ia := int(a)
				var ib := int(b)
				var fa := a - ia
				var fb := b - ib
				var h := lerpf(lerpf(hg[ib * HN + ia], hg[ib * HN + ia + 1], fa), lerpf(hg[(ib + 1) * HN + ia], hg[(ib + 1) * HN + ia + 1], fa), fb)
				dens[(k * S + j) * S + i] = shape.carve(p, r0 - (R + h), pk)
	# Surface nets: a vertex in each cell (cells -1 .. nn) the surface crosses.
	var C := S - 1
	var vid := PackedInt32Array()
	vid.resize(C * C * C)
	vid.fill(-1)
	var verts := PackedVector3Array()
	var norms := PackedVector3Array()
	var uvs := PackedVector2Array()
	var corner := [Vector3i(0, 0, 0), Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(1, 1, 0), Vector3i(0, 0, 1), Vector3i(1, 0, 1), Vector3i(0, 1, 1), Vector3i(1, 1, 1)]
	var edges := [[0, 1], [2, 3], [4, 5], [6, 7], [0, 2], [1, 3], [4, 6], [5, 7], [0, 4], [1, 5], [2, 6], [3, 7]]
	for k in C:
		for j in C:
			for i in C:
				var v := PackedFloat32Array()
				v.resize(8)
				var inside := 0
				for q in 8:
					var cq: Vector3i = corner[q]
					v[q] = dens[((k + cq.z) * S + j + cq.y) * S + i + cq.x]
					if v[q] < 0.0:
						inside += 1
				if inside == 0 or inside == 8:
					continue
				var sum := Vector3.ZERO
				var n := 0
				for e in edges:
					var a: float = v[e[0]]
					var b: float = v[e[1]]
					if (a < 0.0) != (b < 0.0):
						var t := a / (a - b)
						sum += Vector3(corner[e[0]]).lerp(Vector3(corner[e[1]]), t)
						n += 1
				var lp := (Vector3(i - 1, j - 1, k - 1) + sum / n) * vox
				if blocky != 0.0:
					lp = (Vector3(i - 1, j - 1, k - 1) + (sum / n).lerp(Vector3.ONE * 0.5, blocky)) * vox
				# (its normal: the density's slope across the cell - out to the air)
				var g := Vector3((v[1] + v[3] + v[5] + v[7]) - (v[0] + v[2] + v[4] + v[6]),
					(v[2] + v[3] + v[6] + v[7]) - (v[0] + v[1] + v[4] + v[5]),
					(v[4] + v[5] + v[6] + v[7]) - (v[0] + v[1] + v[2] + v[3]))
				vid[(k * C + j) * C + i] = verts.size()
				verts.append(lp)
				norms.append(g.normalized() if g.length() > 0.0001 else (o + lp).normalized())
				uvs.append(Vector2((o + lp).length() - R, 1.0))   # (y 1: the carved ground - terrain.gdshader shows a vein's ore in it)
	# Quads: across each crossed edge this chunk owns (from samples 0 .. nn-1 of it).
	var idx := PackedInt32Array()
	var near_carve := func(p: Vector3) -> bool:
		for c in range(0, pk.size(), 6):
			var m := Vector3(pk[c], pk[c + 1], pk[c + 2]) * (R + pk[c + 4])
			if p.distance_to(m) < pk[c + 3] + RIM:
				return true
		return false
	for k in range(1, nn + 1):
		for j in range(1, nn + 1):
			for i in range(1, nn + 1):
				var d0 := dens[(k * S + j) * S + i]
				for ax in 3:
					var s1: Vector3i = Vector3i(i, j, k) + [Vector3i(1, 0, 0), Vector3i(0, 1, 0), Vector3i(0, 0, 1)][ax]
					var d1 := dens[(s1.z * S + s1.y) * S + s1.x]
					if (d0 < 0.0) == (d1 < 0.0):
						continue
					# (the four cells round the edge: the cell index = the sample's, less one along the other two axes)
					var cs: Array
					match ax:
						0: cs = [Vector3i(i, j - 1, k - 1), Vector3i(i, j, k - 1), Vector3i(i, j, k), Vector3i(i, j - 1, k)]
						1: cs = [Vector3i(i - 1, j, k - 1), Vector3i(i - 1, j, k), Vector3i(i, j, k), Vector3i(i, j, k - 1)]
						_: cs = [Vector3i(i - 1, j - 1, k), Vector3i(i, j - 1, k), Vector3i(i, j, k), Vector3i(i - 1, j, k)]
					var q4 := PackedInt32Array()
					for c: Vector3i in cs:
						q4.append(vid[(c.z * C + c.y) * C + c.x])
					if q4.has(-1):
						continue
					var mid := (verts[q4[0]] + verts[q4[1]] + verts[q4[2]] + verts[q4[3]]) * 0.25
					if not near_carve.call(o + mid):
						continue   # (the ground as it was: the heightfield's)
					var tri := [q4[0], q4[1], q4[2], q4[0], q4[2], q4[3]]
					var fn := (verts[q4[1]] - verts[q4[0]]).cross(verts[q4[2]] - verts[q4[0]])
					if fn.dot(norms[q4[0]] + norms[q4[2]]) > 0.0:
						tri = [q4[0], q4[2], q4[1], q4[0], q4[3], q4[2]]   # (Godot's front faces wind clockwise)
					idx.append_array(tri)
	if idx.is_empty():
		return []
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_INDEX] = idx
	return arr
