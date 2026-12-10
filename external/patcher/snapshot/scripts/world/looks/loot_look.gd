class_name LootLook
extends RefCounted
## The loot pouch's look (CosmosLoot drops one by every body): a lathed leather
## sack, lumpy, tied at the neck with cord, its mouth flared, a bronze clasp on
## the cord - ~0.36 m across; loot.gdshader (the clasp's glint: its colour's alpha).
## build() is the pouch's mesh arrays (the game makes one mesh of them, shared).
## Edited live in Morpheas (Talos): this file is the "Loot pouch" entry's source.
## Its properties (AssetProps: Morpheas's Properties tab) and parts (AssetParts: the sack, the clasp) - each
## at a default that is the pouch as the game makes it (the game passes none).

const SHADER := preload("res://shaders/world/loot.gdshader")
const LEATHER := Color(0.36, 0.22, 0.12, 1.0)
const CORD := Color(0.62, 0.52, 0.36, 0.5)      # (alpha: the shader's cord)
const BRONZE := Color(0.62, 0.42, 0.16, 0.0)    # (alpha 0: the clasp - it glints)
const SEGS := 14                                # round the sack
const DYES := [Color(0.36, 0.22, 0.12), Color(0.08, 0.07, 0.07), Color(0.34, 0.08, 0.07), Color(0.16, 0.24, 0.12), Color(0.62, 0.5, 0.36)]
const DUST := Color(0.5, 0.46, 0.4)
const VERDIGRIS := Color(0.3, 0.55, 0.45)
## (ECurves - props_ec.gd: off until approved) Its ECM's layers: the sack (cord and mouth with it), the clasp.
const PEC := "res://scripts/world/models/props_ec.gd"
const LAYERS := [["body", "Sack"], ["part:clasp", "Clasp"]]

## The whole pouch's properties (each part's own: PARTS).
const PROPS := [
	["Pouch", [
		["pouch_size", 1.0, 0.5, 2.0, "The whole pouch's size, sack and clasp together (x its own)."],
		["squat", 1.0, 0.6, 1.5, "The whole pouch squatter (under 1) or taller (over 1)."],
		["slump", 0.0, -0.4, 0.4, "The pouch slumped to one side: its top leaning over (m for every metre up)."],
	]],
	["Wear", [
		["wear", 0.0, 0.0, 1.0, "How worn it is: the leather and the bronze faded towards the dust of the road."],
		["soak", 0.0, 0.0, 1.0, "How wet it is: the leather and the cord darkened as if soaked."],
	]],
]

## Its parts (AssetParts): the leather sack (its cord and mouth with it) and the bronze clasp on the cord.
const PARTS := [
	["sack", "Sack", "Loot sacks", [
		["Body", [
			["base_width", 1.0, 0.4, 1.8, "How wide the sack is just over its bottom (x its own)."],
			["belly_width", 1.0, 0.5, 1.8, "How wide its belly is (x its own)."],
			["shoulder_width", 1.0, 0.5, 1.8, "How wide it is under the cord, at its shoulders (x its own)."],
			["belly_height", 1.0, 0.5, 1.8, "How tall the sack is up to the cord (x its own)."],
			["depth", 0.88, 0.4, 1.3, "How deep it is front to back, as much of its width (a flat purse .. a round sack)."],
			["sag", 0.0, -0.05, 0.08, "Its belly hanging low (m): full of coins (over 0), or drawn up (under 0)."],
			["lumps", 1.0, 0.0, 3.0, "How lumpy the leather is, whatever's inside pushing at it (x its own)."],
			["lump_count", 3, 1, 9, "The lumps round the sack."],
		]],
		["Neck", [
			["neck_width", 1.0, 0.4, 2.0, "How tightly the cord draws the neck in (x its width: under 1 tighter)."],
			["neck_height", 0.0, -0.06, 0.1, "The neck and the mouth raised (m) - a longer neck over the belly."],
			["cord_width", 1.0, 0.3, 3.0, "How wide a band the cord makes round the neck (x its own)."],
			["mouth_flare", 1.0, 0.3, 2.0, "How wide the mouth opens over the cord (x its own)."],
			["mouth_height", 0.0, -0.03, 0.08, "The mouth's frill standing taller (m)."],
			["frill", 0.0, 0.0, 0.3, "How deeply the mouth's frill is folded (its folds' depth, as much of its width)."],
			["ruffle_folds", 7, 3, 15, "The folds round the mouth's frill."],
		]],
		["Leather", [
			["dye", 0, ["the design's own", "black", "oxblood", "green", "undyed"], "The leather's dye."],
			["leather_tone", 0.0, -0.5, 0.5, "The leather lighter (over 0) or darker (under 0)."],
			["cord_tone", 0.0, -0.5, 0.5, "The cord lighter (over 0) or darker (under 0)."],
			["segments", SEGS, 6, 32, "The sides round the sack: smooth, or a few flat panels sewn together."],
		]],
	]],
	["clasp", "Clasp", "Loot clasps", [
		["Block", [
			["clasp_shape", 0, ["the design's own (a block)", "a bar", "a disc", "a wedge"], "The clasp's shape."],
			["clasp_width", 1.0, 0.3, 3.0, "The clasp's width (x its own)."],
			["clasp_height", 1.0, 0.3, 3.0, "The clasp's height (x its own)."],
			["clasp_depth", 1.0, 0.3, 3.0, "How thick the clasp is, out from the cord (x its own)."],
			["clasp_taper", 1.0, 0.2, 2.0, "Its top narrower (under 1) or wider (over 1) than its bottom."],
			["clasp_lean", 0.0, -1.0, 1.0, "Its top leaning out (over 0) or in (under 0), as much of its thickness."],
			["clasp_foot", 0.0, -1.0, 1.0, "Its bottom jutting out (over 0) or tucked in (under 0), as much of its thickness."],
		]],
		["Place", [
			["clasp_turn", 0.0, -180.0, 180.0, "Where round the sack the clasp sits (degrees from the front)."],
			["clasp_drop", 0.0, -0.05, 0.05, "The clasp moved up (over 0) or down (under 0) the cord (m)."],
			["clasp_out", 0.0, -0.01, 0.04, "The clasp standing off the cord (m)."],
			["clasp_tilt", 0.0, -60.0, 60.0, "The clasp tipped forward or back (degrees)."],
			["clasp_roll", 0.0, -90.0, 90.0, "The clasp turned on the cord, a corner up (degrees)."],
		]],
		["Metal", [
			["clasp_tone", 0.0, -0.5, 0.5, "The bronze lighter (over 0) or darker (under 0)."],
			["patina", 0.0, 0.0, 1.0, "The bronze gone green with age."],
			["pin", 0.0, 0.0, 0.08, "A pin through the clasp, sticking out either side (m; 0 none)."],
		]],
	]],
]


## {arrays} - the pouch (any thread); `p` its properties (AssetProps.values - none: as the game makes it).
## Also "clasp_from": the first vertex of the clasp (the sack's before it - Morpheas's parts), "joint": where
## the clasp sits on the cord, and "out": the way out of the sack there, a little up (the clasp's frame across
## its corners: its shape's properties reach all of it).
static func build(_seed := 0, p := {}) -> Dictionary:
	var dye := int(p.get("dye", 0))
	var leather := LEATHER if dye == 0 else Color(DYES[dye].r, DYES[dye].g, DYES[dye].b, 1.0)
	var cord := CORD
	var lt := float(p.get("leather_tone", 0.0))
	if lt != 0.0:
		leather = leather.lightened(lt) if lt > 0.0 else leather.darkened(-lt)
	var ct := float(p.get("cord_tone", 0.0))
	if ct != 0.0:
		cord = cord.lightened(ct) if ct > 0.0 else cord.darkened(-ct)
	# [radius, height, colour]
	var prof := [[0.0, 0.0, leather], [0.11, 0.008, leather], [0.165, 0.05, leather], [0.18, 0.11, leather], [0.16, 0.175, leather],
		[0.1, 0.225, leather], [0.062, 0.245, cord], [0.06, 0.262, cord], [0.075, 0.28, leather], [0.112, 0.312, leather],
		[0.09, 0.322, leather], [0.0, 0.3, leather]]
	_shape_profile(prof, p)
	var segs := int(p.get("segments", SEGS))
	var flat := float(p.get("depth", 0.88))
	var lumps := float(p.get("lumps", 1.0))
	var lump_n := float(p.get("lump_count", 3))
	var frill := float(p.get("frill", 0.0))
	var folds := float(p.get("ruffle_folds", 7))
	var verts := PackedVector3Array()
	var cols := PackedColorArray()
	var nors := PackedVector3Array()
	var rows := prof.size()
	for r in rows:
		for s in segs + 1:
			var a := TAU * s / segs
			var lump := 1.0 + 0.07 * lumps * sin(a * lump_n + r * 1.3) + 0.04 * lumps * sin(a * 5.0 - r)   # (a sack, not a vase)
			if r >= 8:
				lump += 0.12 * sin(a * folds) + frill * cos(a * folds)   # (its mouth's ruffle)
			var rad: float = float(prof[r][0]) * lump
			verts.append(Vector3(cos(a) * rad, float(prof[r][1]), sin(a) * rad * flat))
			cols.append(prof[r][2])
	for r in rows:   # (normals: across the profile and round it)
		for s in segs + 1:
			var up := verts[mini(r + 1, rows - 1) * (segs + 1) + s] - verts[maxi(r - 1, 0) * (segs + 1) + s]
			var a := TAU * s / segs
			var round := Vector3(-sin(a), 0, cos(a))
			var n := up.cross(round).normalized()
			if n.dot(Vector3(cos(a), 0, sin(a))) < 0.0 and r > 0 and r < rows - 1:
				n = -n
			if r == 0:
				n = Vector3.DOWN
			elif r == rows - 1:
				n = Vector3.UP
			nors.append(n)
	var idx := PackedInt32Array()
	for r in rows - 1:
		for s in segs:
			var a := r * (segs + 1) + s
			var b := a + 1
			var c := a + segs + 1
			var d := c + 1
			idx.append_array([a, b, c, b, d, c])
	# The clasp: a bronze block on the cord at the front.
	var base := verts.size()
	var bronze := BRONZE
	var bt := float(p.get("clasp_tone", 0.0))
	if bt != 0.0:
		bronze = bronze.lightened(bt) if bt > 0.0 else bronze.darkened(-bt)
	var pat := float(p.get("patina", 0.0))
	if pat > 0.0:
		bronze = Color(lerpf(bronze.r, VERDIGRIS.r, pat), lerpf(bronze.g, VERDIGRIS.g, pat), lerpf(bronze.b, VERDIGRIS.b, pat), bronze.a)
	var cs := Vector3(0.03, 0.026, 0.014) * Vector3(float(p.get("clasp_width", 1.0)), float(p.get("clasp_height", 1.0)), float(p.get("clasp_depth", 1.0)))
	var cord_y := (float(prof[6][1]) + float(prof[7][1])) * 0.5 + 0.0005
	var cord_r := float(prof[6][0]) * flat
	var cc := Vector3(0, 0.254, 0.062 * 0.88 + 0.012) if p.is_empty() else Vector3(0, cord_y + float(p.get("clasp_drop", 0.0)), cord_r + 0.012 * float(p.get("clasp_depth", 1.0)) + float(p.get("clasp_out", 0.0)))
	var centres: Array = []   # [first vertex, centre] of each block (the winding below)
	var turn := deg_to_rad(float(p.get("clasp_turn", 0.0)))
	var tilt := Basis.from_euler(Vector3(deg_to_rad(float(p.get("clasp_tilt", 0.0))), 0.0, deg_to_rad(float(p.get("clasp_roll", 0.0)))))
	var place := func(q: Vector3) -> Vector3:   # (a point of the clasp, from its centre: tipped, then turned round the sack)
		var w := cc + (tilt * q if tilt != Basis.IDENTITY else q)
		return w.rotated(Vector3.UP, turn) if turn != 0.0 else w
	centres.append([base, place.call(Vector3.ZERO)])
	var shape := int(p.get("clasp_shape", 0))
	var taper := float(p.get("clasp_taper", 1.0))
	var lean := float(p.get("clasp_lean", 0.0))
	var foot := float(p.get("clasp_foot", 0.0))
	if shape == 2:   # (a disc: eight sides round, facing out)
		_prism(verts, cols, nors, idx, place, 8, Vector2(cs.x, cs.y), cs.z, bronze, taper, lean, foot)
	else:
		var bs := cs
		if shape == 1:
			bs = cs * Vector3(2.2, 0.45, 1.0)
		for z in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for x in [-1.0, 1.0]:
					var q := Vector3(x, y, z) * bs
					if taper != 1.0:
						q.x *= lerpf(1.0, taper, (y + 1.0) * 0.5)
					if lean != 0.0 and y > 0.0:
						q.z += lean * bs.z
					if foot != 0.0 and y < 0.0:
						q.z += foot * bs.z
					if shape == 3 and y > 0.0 and z > 0.0:
						q.z -= bs.z * 1.6   # (a wedge: its top's front edge drawn back)
					verts.append(place.call(q))
					cols.append(bronze)
					nors.append(Vector3(x, y, z).normalized())
		for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6]]:
			idx.append_array([base + q[0], base + q[1], base + q[2], base + q[0], base + q[2], base + q[3]])
	var pin := float(p.get("pin", 0.0))
	if pin > 0.0:   # (a pin through the clasp, across it)
		var b1 := verts.size()
		var half := cs.x + pin
		centres.append([b1, place.call(Vector3.ZERO)])
		for z in [-1.0, 1.0]:
			for y in [-1.0, 1.0]:
				for x in [-1.0, 1.0]:
					verts.append(place.call(Vector3(x * half, y * 0.003, z * 0.003)))
					cols.append(bronze)
					nors.append(Vector3(x, y, z).normalized())
		for q in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6]]:
			idx.append_array([b1 + q[0], b1 + q[1], b1 + q[2], b1 + q[0], b1 + q[2], b1 + q[3]])
	# (every triangle wound to face out: front faces clockwise seen from outside)
	var mid := Vector3(0, 0.16, 0)
	for k in range(0, idx.size(), 3):
		var p0 := verts[idx[k]]
		var p1 := verts[idx[k + 1]]
		var p2 := verts[idx[k + 2]]
		var cen := (p0 + p1 + p2) / 3.0
		var from := mid
		if idx[k] >= base:
			for e: Array in centres:
				if idx[k] >= int(e[0]):
					from = e[1]
		var out_dir := cen - from
		if (p1 - p0).cross(p2 - p0).dot(out_dir) > 0.0:
			var t := idx[k + 1]
			idx[k + 1] = idx[k + 2]
			idx[k + 2] = t
	_whole(verts, nors, cols, p)
	if load(PEC).call("use_ec"):
		return _ec(verts, nors, cols, base, centres, segs, rows, shape, pin > 0.0, cord_y, cord_r, turn, p)
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nors
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var j_at := Vector3(0, cord_y + float(p.get("clasp_drop", 0.0)), cord_r)
	var j_out := Vector3(0, 0.5, 1).normalized()
	if turn != 0.0:
		j_at = j_at.rotated(Vector3.UP, turn)
		j_out = j_out.rotated(Vector3.UP, turn)
	var j := PackedVector3Array([j_at, j_at + j_out * 0.01])
	_whole(j, PackedVector3Array(), PackedColorArray(), p)
	return {"arrays": arr, "clasp_from": base, "joint": j[0], "out": (j[1] - j[0]).normalized()}


## The profile's rows moved by the sack's properties (the defaults: as drawn).
static func _shape_profile(prof: Array, p: Dictionary) -> void:
	if p.is_empty():
		return
	var bh := float(p.get("belly_height", 1.0))
	var lift := 0.225 * (bh - 1.0) + float(p.get("neck_height", 0.0))
	var sag := float(p.get("sag", 0.0))
	var cw := float(p.get("cord_width", 1.0))
	var mh := float(p.get("mouth_height", 0.0))
	var mul := {1: "base_width", 2: "belly_width", 3: "belly_width", 4: "shoulder_width", 5: "shoulder_width", 6: "neck_width", 7: "neck_width",
		8: "mouth_flare", 9: "mouth_flare", 10: "mouth_flare"}
	for r in prof.size():
		var row: Array = prof[r]
		if mul.has(r):
			row[0] = float(row[0]) * float(p.get(mul[r], 1.0))
		var h := float(row[1])
		if r <= 5:
			h *= bh
			if r >= 1 and r <= 4:
				h -= sag * sin(PI * r / 5.0)
		else:
			h += lift
			if r == 6 or r == 7:
				h = 0.2535 + lift + (h - 0.2535 - lift) * cw
			if r >= 8:
				h += mh * (r - 7) / 4.0
		row[1] = h


## The whole pouch's properties on what's built (size, squat, slump; wear and soak on its colours).
static func _whole(verts: PackedVector3Array, nors: PackedVector3Array, cols: PackedColorArray, p: Dictionary) -> void:
	var size := float(p.get("pouch_size", 1.0))
	var squat := float(p.get("squat", 1.0))
	var slump := float(p.get("slump", 0.0))
	if size != 1.0 or squat != 1.0 or slump != 0.0:
		var m := Basis(Vector3(1, 0, 0), Vector3(slump, squat, 0), Vector3(0, 0, 1)).scaled(Vector3.ONE * size)
		var nb := m.inverse().transposed()
		for i in verts.size():
			verts[i] = m * verts[i]
		for i in nors.size():
			nors[i] = (nb * nors[i]).normalized()
	var wear := float(p.get("wear", 0.0))
	var soak := float(p.get("soak", 0.0))
	if wear > 0.0 or soak > 0.0:
		for i in cols.size():
			var c := cols[i]
			var o := Color(lerpf(c.r, DUST.r, wear * 0.6), lerpf(c.g, DUST.g, wear * 0.6), lerpf(c.b, DUST.b, wear * 0.6), c.a)
			if c.a > 0.25:   # (leather and cord soak it up; bronze doesn't)
				o = o.darkened(soak * 0.45)
			cols[i] = o


## A prism of `n` sides (half sizes `hs`, `hd` thick) facing out of the sack at its centre - its points `place`d.
static func _prism(verts: PackedVector3Array, cols: PackedColorArray, nors: PackedVector3Array, idx: PackedInt32Array, place: Callable,
		n: int, hs: Vector2, hd: float, col: Color, taper: float, lean: float, foot: float) -> void:
	var b := verts.size()
	for z in [-1.0, 1.0]:
		for k in n:
			var a := TAU * k / n
			var q := Vector3(cos(a) * hs.x, sin(a) * hs.y, z * hd)
			q.x *= lerpf(1.0, taper, (sin(a) + 1.0) * 0.5)
			if q.y > 0.0:
				q.z += lean * hd * sin(a)
			else:
				q.z -= foot * hd * sin(a)
			verts.append(place.call(q))
			cols.append(col)
			nors.append(Vector3(cos(a), sin(a), z).normalized())
	for k in n:
		var k1 := (k + 1) % n
		idx.append_array([b + k, b + k1, b + n + k1, b + k, b + n + k1, b + n + k])
	for k in range(1, n - 1):
		idx.append_array([b, b + k, b + k + 1, b + n, b + n + k + 1, b + n + k])


static func material() -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = SHADER
	return m


## (ECurves) The pouch as quad cages from the very points drawn (`verts` / `nors` / `cols` as built, `base` the
## clasp's first): the sack's rows of quads (its bottom and top - points all in one - fans of split triangles), the clasp
## a box (or a prism: its sides quads, its faces split triangles), the pin - each wound to face out. The same keys out;
## "arrays" meshed by the shared mesher; "model" its ECM.
static func _ec(verts: PackedVector3Array, nors: PackedVector3Array, cols: PackedColorArray, base: int, centres: Array,
		segs: int, rows: int, shape: int, pin: bool, cord_y: float, cord_r: float, turn: float, p: Dictionary) -> Dictionary:
	var PE: GDScript = load(PEC)
	var Q: GDScript = PE.get_script_constant_map()["Quads"]
	var sack: Object = Q.new("sack")
	var clasp: Object = Q.new("clasp")
	sack.set("own_normals", true)   # (the sack's normals as drawn before - its mouth folds back on itself)
	var put := func(q: Object, ids: Array, from: Vector3, mat: String, grp: int) -> void:
		var ps: Array = []
		var ns: Array = []
		var cs: Array = []
		var xs: Array = []
		var c := Vector3.ZERO
		for i: int in ids:
			ps.append(verts[i])
			ns.append(nors[i])
			cs.append(cols[i])
			xs.append(Color(0, 0, 0, 0))
			c += verts[i]
		c /= ids.size()
		var nr := Vector3.ZERO   # (Newell: wound counter-clockwise seen from outside - away from `from`)
		for k in ps.size():
			var a: Vector3 = ps[k]
			var b: Vector3 = ps[(k + 1) % ps.size()]
			nr += Vector3((a.y - b.y) * (a.z + b.z), (a.z - b.z) * (a.x + b.x), (a.x - b.x) * (a.y + b.y))
		if nr.dot(c - from) < 0.0:
			ps.reverse()
			ns.reverse()
			cs.reverse()
		if ps.size() == 3:
			q.call("tri", ps, ns, cs, [xs[0], xs[0], xs[0]], mat, grp)
		else:
			q.call("face", ps, ns, cs, xs, mat, grp)
	var mid := Vector3(0, 0.16, 0)
	var g: int = sack.call("smooth_group")
	for r in rows - 1:
		for sgi in segs:
			var a := r * (segs + 1) + sgi
			var mat := "loot.cord" if r == 6 else "loot.leather"
			put.call(sack, [a, a + 1, a + segs + 2, a + segs + 1], mid, mat, g)
	var cmid: Vector3 = centres[0][1]
	if shape == 2:
		var n := 8
		for k in n:
			var k1 := (k + 1) % n
			put.call(clasp, [base + k, base + k1, base + n + k1, base + n + k], cmid, "loot.bronze", 0)
		for k in range(1, n - 1):
			put.call(clasp, [base, base + k, base + k + 1], cmid, "loot.bronze", 0)
			put.call(clasp, [base + n, base + n + k + 1, base + n + k], cmid, "loot.bronze", 0)
	else:
		for q4 in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6]]:
			put.call(clasp, [base + q4[0], base + q4[1], base + q4[2], base + q4[3]], cmid, "loot.bronze", 0)
	if pin:
		var b1: int = centres[1][0]
		clasp.call("group")
		for q4 in [[0, 1, 3, 2], [4, 6, 7, 5], [0, 2, 6, 4], [1, 5, 7, 3], [0, 4, 5, 1], [2, 3, 7, 6]]:
			put.call(clasp, [b1 + q4[0], b1 + q4[1], b1 + q4[2], b1 + q4[3]], centres[1][1], "loot.bronze", 0)
	var a1: Array = sack.call("arrays")
	var a2: Array = clasp.call("arrays")
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	var from := (a1[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	for ch in [Mesh.ARRAY_VERTEX, Mesh.ARRAY_NORMAL, Mesh.ARRAY_COLOR]:
		var v: Variant = a1[ch].duplicate()
		v.append_array(a2[ch])
		arr[ch] = v
	var idx: PackedInt32Array = (a1[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate()
	for i: int in a2[Mesh.ARRAY_INDEX]:
		idx.append(from + i)
	arr[Mesh.ARRAY_INDEX] = idx
	var j_at := Vector3(0, cord_y + float(p.get("clasp_drop", 0.0)), cord_r)
	var j_out := Vector3(0, 0.5, 1).normalized()
	if turn != 0.0:
		j_at = j_at.rotated(Vector3.UP, turn)
		j_out = j_out.rotated(Vector3.UP, turn)
	var j := PackedVector3Array([j_at, j_at + j_out * 0.01])
	_whole(j, PackedVector3Array(), PackedColorArray(), p)
	var model: Dictionary = PE.call("model", "loot", [["body", "Sack", sack], ["part:clasp", "Clasp", clasp,
		{"pivot": {"at": j[0], "out": (j[1] - j[0]).normalized()}}]])
	return {"arrays": arr, "clasp_from": from, "joint": j[0], "out": (j[1] - j[0]).normalized(), "model": model}
