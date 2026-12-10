class_name HarbourLook
extends RefCounted
## A harbour's look (CosmosSea puts it beside its coastal town: SeaPorts finds where and lays
## it out - SeaPorts.plan): the stone quay along the shore and its piers out to deep water,
## flagged on top, their faces in the empire's cut stone down into the sea; bollards along
## the berths, steps down to the water (a swimmer's way out), the yard behind with its
## warehouses, the harbourmaster's office, stacked amphorae and crates where the ships load,
## benches where passengers wait, the lighthouse at the harbour's end (its flame lit by night),
## lamp posts along the quay, the gate and the paved way up to the town. In the town shader's
## palette (CosmosTown.material: each empire's stone, plaster, roofs, wood), one mesh.
## Laid out flat in SeaPorts' design space (x along the shore, y up from the quay's top, z
## out to sea) and wrapped onto the round world (its floor everywhere the same height over the
## sea). Its cranes are their own (CRANE: the jib swings when a ship loads - CosmosSea).
## Edited live in Morpheas (Talos): this file is the "Harbours" entry's source.
##   HarbourLook.build(seed, {port, radius, empire, way})   # {arrays, solids, cranes, lamps}

const KERB := 0.12              # m: the berths' edge stones over the quay
const FOOT := 12.0              # m: how deep the quay's and the piers' faces go into the sea
const LAMP_EVERY := 18.0        # m between the quay's lamp posts
const TOWER_H := 15.0           # the lighthouse's height to its lantern
const WAY_W := 4.2              # m: the paved way up to the town

enum { WALL, STONE, PALE, RED, BLACK, FRESCO, TRIM, DARK, HORNS, WOOD, JAR, ROOF }
const FLAME := 14


static func build(seed: int, params: Dictionary) -> Dictionary:
	var p: Dictionary = params.get("port", {"dir": Vector3.UP, "x": Vector3.RIGHT, "z": Vector3.BACK, "kind": "harbour", "run": 20.0})
	return make(p, float(params.get("radius", 1.0e7)), str(params.get("empire", p.get("empire", "minoa"))), seed, params.get("way", []))


## Faces gathered in design space (the town shader's vertex colours), and the solids.
class _B:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var c := PackedColorArray()
	var ix := PackedInt32Array()
	var solids: Array = []          # [AABB] (design space)
	var rng := RandomNumberGenerator.new()

	func quad(a: Vector3, b: Vector3, cc: Vector3, d: Vector3, nrm: Vector3, col: Color) -> void:
		var i := v.size()
		v.append_array([a, b, cc, d])
		for k in 4:
			n.append(nrm)
			c.append(col)
		if (b - a).cross(cc - a).dot(nrm) > 0.0:
			ix.append_array([i, i + 2, i + 1, i, i + 3, i + 2])
		else:
			ix.append_array([i, i + 1, i + 2, i, i + 2, i + 3])

	func col(slot: int, y := 0.0) -> Color:
		return Color(slot / 255.0, rng.randf(), fposmod(y, 8.0) / 8.0)

	## A box from `a` to `b` (any corners): its top `top_slot` (-1: the sides'), `solid` a solid.
	func box(a: Vector3, b: Vector3, slot: int, top_slot := -1, solid := true, bottom := false) -> void:
		var mn := a.min(b)
		var mx := a.max(b)
		var cs := col(slot, mn.y)
		var ct := col(top_slot if top_slot >= 0 else slot, mn.y)
		var p := [Vector3(mn.x, mn.y, mn.z), Vector3(mx.x, mn.y, mn.z), Vector3(mx.x, mn.y, mx.z), Vector3(mn.x, mn.y, mx.z),
			Vector3(mn.x, mx.y, mn.z), Vector3(mx.x, mx.y, mn.z), Vector3(mx.x, mx.y, mx.z), Vector3(mn.x, mx.y, mx.z)]
		quad(p[4], p[5], p[6], p[7], Vector3.UP, ct)
		if bottom:
			quad(p[0], p[3], p[2], p[1], Vector3.DOWN, cs)
		quad(p[0], p[1], p[5], p[4], Vector3.FORWARD, cs)
		quad(p[2], p[3], p[7], p[6], Vector3.BACK, cs)
		quad(p[1], p[2], p[6], p[5], Vector3.RIGHT, cs)
		quad(p[3], p[0], p[4], p[7], Vector3.LEFT, cs)
		if solid:
			solids.append(AABB(mn, mx - mn))

	## A round post (a lathe round y): `prof` [Vector2(r, y)...] from its foot.
	func lathe(at: Vector3, prof: Array, seg: int, slot: int) -> void:
		var cl := col(slot, at.y)
		for k in prof.size() - 1:
			var p0: Vector2 = prof[k]
			var p1: Vector2 = prof[k + 1]
			for i in seg:
				var a0 := TAU * i / seg
				var a1 := TAU * (i + 1) / seg
				var d0 := Vector3(cos(a0), 0, sin(a0))
				var d1 := Vector3(cos(a1), 0, sin(a1))
				var slope := Vector2(p1.y - p0.y, -(p1.x - p0.x)).normalized()
				var nm := ((d0 + d1).normalized() * slope.x + Vector3.UP * slope.y).normalized()
				quad(at + d0 * p0.x + Vector3(0, p0.y, 0), at + d1 * p0.x + Vector3(0, p0.y, 0), at + d1 * p1.x + Vector3(0, p1.y, 0), at + d0 * p1.x + Vector3(0, p1.y, 0), nm, cl)
			if p1.x < 0.001:
				break

	## A gable roof over the box mn..mx (its ridge along `along_x`), overhanging `o`.
	func gable(mn: Vector3, mx: Vector3, rise: float, along_x: bool, o := 0.4) -> void:
		var y := mx.y
		var cr := col(ROOF, y)
		var cw := col(WALL, y)
		if along_x:
			var zm := (mn.z + mx.z) * 0.5
			var a := Vector3(mn.x - o, y, mn.z - o)
			var b := Vector3(mx.x + o, y, mn.z - o)
			var r0 := Vector3(mn.x - o, y + rise, zm)
			var r1 := Vector3(mx.x + o, y + rise, zm)
			var c2 := Vector3(mx.x + o, y, mx.z + o)
			var d := Vector3(mn.x - o, y, mx.z + o)
			quad(a, b, r1, r0, Vector3(0, mx.z - mn.z, -2.0 * rise).normalized(), cr)
			quad(d, c2, r1, r0, Vector3(0, mx.z - mn.z, 2.0 * rise).normalized(), cr)
			for e: Array in [[mn.x, -1.0], [mx.x, 1.0]]:
				var x := float(e[0])
				_tri(Vector3(x, y, mn.z), Vector3(x, y, mx.z), Vector3(x, y + rise, zm), Vector3(float(e[1]), 0, 0), cw)
		else:
			var xm := (mn.x + mx.x) * 0.5
			var a := Vector3(mn.x - o, y, mn.z - o)
			var b := Vector3(mn.x - o, y, mx.z + o)
			var r0 := Vector3(xm, y + rise, mn.z - o)
			var r1 := Vector3(xm, y + rise, mx.z + o)
			var c2 := Vector3(mx.x + o, y, mx.z + o)
			var d := Vector3(mx.x + o, y, mn.z - o)
			quad(a, b, r1, r0, Vector3(-2.0 * rise, mx.x - mn.x, 0).normalized(), cr)
			quad(d, c2, r1, r0, Vector3(2.0 * rise, mx.x - mn.x, 0).normalized(), cr)
			for e: Array in [[mn.z, -1.0], [mx.z, 1.0]]:
				var z := float(e[0])
				_tri(Vector3(mn.x, y, z), Vector3(mx.x, y, z), Vector3(xm, y + rise, z), Vector3(0, 0, float(e[1])), cw)

	func _tri(a: Vector3, b: Vector3, cc: Vector3, nrm: Vector3, col: Color) -> void:
		var i := v.size()
		v.append_array([a, b, cc])
		for k in 3:
			n.append(nrm)
			c.append(col)
		if (b - a).cross(cc - a).dot(nrm) > 0.0:
			ix.append_array([i, i + 2, i + 1])
		else:
			ix.append_array([i, i + 1, i + 2])

	## A lamp's flame (the town shader's lamp slot: swaying, sunk by day - lamp_lit).
	func flame(at: Vector3, h: float, r: float) -> void:
		for k in 4:
			var a0 := TAU * k / 4.0
			var a1 := TAU * (k + 1) / 4.0
			var p0 := at + Vector3(cos(a0), 0, sin(a0)) * r
			var p1 := at + Vector3(cos(a1), 0, sin(a1)) * r
			var top := at + Vector3(0, h, 0)
			var bot := at
			var nm := (Vector3(cos(a0) + cos(a1), 0.4, sin(a0) + sin(a1))).normalized()
			var i := v.size()
			v.append_array([bot + Vector3(0, 0.0, 0), p0 + Vector3(0, h * 0.3, 0), p1 + Vector3(0, h * 0.3, 0), top])
			for g: float in [0.0, 0.3, 0.3, 1.0]:
				n.append(nm)
				c.append(Color(FLAME / 255.0, g, h))
			ix.append_array([i, i + 2, i + 1, i + 1, i + 2, i + 3])


## A harbour's mesh and solids: `p` its site (SeaPorts.sites), `radius` its world's, `way` the
## paved way's points up to the town (design space, on the ground). {arrays (node-local: its
## frame SeaPorts.frame), solids [AABB] (design space), cranes [[at (design), side]], lamps
## [design points]}.
static func make(p: Dictionary, radius: float, empire: String, seed: int, way: Array = []) -> Dictionary:
	var P := SeaPorts.plan(p)
	var b := _B.new()
	b.rng.seed = seed
	var hw := float(P["hw"])
	var head := float(P["head"])
	var front := SeaPorts.FRONT_Z
	var deep := -SeaPorts.QUAY_H - FOOT
	# The yard's flags and the quay: stone faces down into the sea, flagged on top.
	b.box(Vector3(-hw - 6.0, -2.6, -70.0), Vector3(hw + 6.0, 0.0, SeaPorts.APRON_Z), STONE, PALE)
	b.box(Vector3(-hw, deep, SeaPorts.APRON_Z), Vector3(hw, 0.0, front), STONE, PALE)
	var cranes: Array = []
	var lamps: Array = []
	for px: float in P["piers"]:
		var x0 := px - SeaPorts.PIER_W * 0.5
		var x1 := px + SeaPorts.PIER_W * 0.5
		b.box(Vector3(x0, deep, front), Vector3(x1, 0.0, head), STONE, PALE)
		b.box(Vector3(x0 - 0.3, deep, head), Vector3(x1 + 0.3, 0.25, head + 1.2), STONE)   # (the pier head's coping)
		for side: float in [-1.0, 1.0]:
			var ex := px + side * SeaPorts.PIER_W * 0.5
			b.box(Vector3(ex - side * 0.35, 0.0, front + 0.5), Vector3(ex, KERB, head), TRIM, -1, false)   # (the edge stones)
			var z := front + 6.0
			while z < head - 2.0:   # (bollards)
				b.lathe(Vector3(ex - side * 0.6, 0.0, z), [Vector2(0.24, 0.0), Vector2(0.2, 0.5), Vector2(0.3, 0.6), Vector2(0.3, 0.72), Vector2(0.0, 0.74)], 10, DARK)
				b.solids.append(AABB(Vector3(ex - side * 0.6 - 0.28, 0.0, z - 0.28), Vector3(0.56, 0.74, 0.56)))
				z += 9.0
		for be: Dictionary in P["berths"]:
			if float(be["edge"]) < x0 - 0.1 or float(be["edge"]) > x1 + 0.1:
				continue
			var side := float(be["side"])
			cranes.append([Vector3(px + side * 1.3, 0.0, float(be["z"]) - 7.0), side])
		lamps.append(Vector3(px, 0.0, head - 1.0))
		var lz := front + LAMP_EVERY * 0.5
		while lz < head - 6.0:
			lamps.append(Vector3(px, 0.0, lz))
			lz += LAMP_EVERY
	for c: Array in cranes:   # (each crane's footing: its stone block - the crane itself, CRANE)
		var at: Vector3 = c[0]
		b.box(at + Vector3(-0.9, 0.0, -0.9), at + Vector3(0.9, 0.7, 0.9), STONE)
	# Steps down to the water at the quay's front (out of the sea onto the quay).
	var st: Vector3 = P["steps"]
	for k in 7:
		var top := -0.32 * (k + 1)
		b.box(Vector3(st.x - 1.3, deep, front + k * 0.45), Vector3(st.x + 1.3, top, front + (k + 1) * 0.45), STONE, PALE)
	# Warehouses: plastered walls on a stone plinth, a gable roof, the big doors to the quay.
	for r: Array in P["stores"]:
		var mn := Vector3((r[0] as Vector2).x, 0.0, (r[0] as Vector2).y)
		var mx := Vector3((r[1] as Vector2).x, 5.2, (r[1] as Vector2).y)
		b.box(mn - Vector3(0.3, 0.6, 0.3), Vector3(mx.x + 0.3, 0.6, mx.z + 0.3), STONE)
		b.box(mn + Vector3(0, 0.6, 0), mx, WALL)
		b.box(Vector3(mn.x - 0.1, mx.y - 0.45, mn.z - 0.1), Vector3(mx.x + 0.1, mx.y, mx.z + 0.1), TRIM, -1, false)
		b.gable(mn, mx, 2.2, (mx.x - mn.x) > (mx.z - mn.z))
		var dx := (mn.x + mx.x) * 0.5
		b.box(Vector3(dx - 1.8, 0.6, mx.z), Vector3(dx + 1.8, 3.8, mx.z + 0.08), WOOD, -1, false)   # (its doors)
		b.box(Vector3(dx - 2.1, 3.8, mx.z), Vector3(dx + 2.1, 4.1, mx.z + 0.2), TRIM, -1, false)
		for k in 3:   # (amphorae by its doors)
			_jar(b, Vector3(dx + 2.8 + k * 0.7, 0.0, mx.z + 0.9), 1.0)
	# The harbourmaster's office: a small house, its counter's window to the quay.
	var o: Array = P["office"]
	var omn := Vector3((o[0] as Vector2).x, 0.0, (o[0] as Vector2).y)
	var omx := Vector3((o[1] as Vector2).x, 3.6, (o[1] as Vector2).y)
	b.box(omn - Vector3(0.2, 0.4, 0.2), Vector3(omx.x + 0.2, 0.3, omx.z + 0.2), STONE)
	b.box(omn + Vector3(0, 0.3, 0), omx, WALL)
	b.box(Vector3(omn.x - 0.1, omx.y - 0.3, omn.z - 0.1), Vector3(omx.x + 0.1, omx.y, omx.z + 0.1), RED, -1, false)
	b.gable(omn, omx, 1.4, false, 0.5)
	var ms: Vector3 = P["master"]
	b.box(Vector3(omn.x - 0.02, 1.1, ms.z - 1.2), Vector3(omn.x, 2.4, ms.z + 1.2), DARK, -1, false)   # (the window)
	b.box(Vector3(omn.x - 0.7, 0.0, ms.z - 1.4), Vector3(omn.x - 0.05, 1.05, ms.z + 1.4), WOOD)   # (the counter)
	b.box(Vector3(omn.x - 0.5, 2.5, ms.z - 1.6), Vector3(omn.x, 2.6, ms.z + 1.6), TRIM, -1, false)
	b.box(Vector3(omn.x - 1.8, 2.75, ms.z - 1.8), Vector3(omn.x, 2.85, ms.z + 1.8), WOOD, -1, false)   # (its awning)
	# Where the cargo's stacked (a berth each): amphorae in rows, crates.
	for sp: Vector3 in P["stacks"]:
		for k in 6:
			_jar(b, sp + Vector3((k % 3) * 0.75 - 0.75, 0.0, (k / 3) * 0.75), 0.95)
		b.box(sp + Vector3(1.6, 0.0, -0.6), sp + Vector3(2.8, 1.0, 0.6), WOOD)
		b.box(sp + Vector3(1.7, 1.0, -0.4), sp + Vector3(2.6, 1.8, 0.4), WOOD)
	# Benches where the passengers wait.
	for w: Vector3 in P["wait"]:
		b.box(w + Vector3(-1.6, 0.0, -0.25), w + Vector3(1.6, 0.45, 0.25), WOOD)
		b.box(w + Vector3(-1.6, 0.45, 0.25), w + Vector3(1.6, 0.95, 0.35), WOOD, -1, false)
	# The fishing boats' mooring posts.
	for bt: Array in P["boats"]:
		var at: Vector3 = bt[0]
		b.lathe(Vector3(at.x, 0.0, front - 0.6), [Vector2(0.2, 0.0), Vector2(0.18, 0.6), Vector2(0.0, 0.7)], 8, WOOD)
	# The lighthouse: a stone tower on its platform, tapering, a gallery, the lantern, a cap.
	var lt: Vector3 = P["light"]
	b.box(lt + Vector3(-4.0, deep, -4.0), lt + Vector3(4.0, 0.3, 4.0), STONE, PALE)
	b.lathe(lt + Vector3(0, 0.3, 0), [Vector2(2.6, 0.0), Vector2(2.4, 1.2), Vector2(1.9, TOWER_H * 0.6), Vector2(1.7, TOWER_H - 0.4)], 16, STONE)
	b.lathe(lt + Vector3(0, TOWER_H - 0.1, 0), [Vector2(2.4, 0.0), Vector2(2.4, 0.35)], 16, TRIM)
	b.lathe(lt + Vector3(0, TOWER_H + 0.25, 0), [Vector2(0.0, 0.0), Vector2(2.35, 0.0)], 16, TRIM)
	for k in 6:   # (the lantern's pillars, the fire between them)
		var a := TAU * k / 6.0
		var at := lt + Vector3(cos(a) * 1.3, TOWER_H + 0.25, sin(a) * 1.3)
		b.box(at - Vector3(0.12, 0, 0.12), at + Vector3(0.12, 2.4, 0.12), TRIM, -1, false)
	b.lathe(lt + Vector3(0, TOWER_H + 0.25, 0), [Vector2(0.9, 0.0), Vector2(1.0, 0.55), Vector2(0.0, 0.6)], 12, BLACK)   # (the brazier)
	b.flame(lt + Vector3(0, TOWER_H + 0.8, 0), 1.6, 0.75)
	b.lathe(lt + Vector3(0, TOWER_H + 2.65, 0), [Vector2(1.9, 0.0), Vector2(0.0, 1.8)], 12, ROOF)
	b.solids.append(AABB(lt + Vector3(-2.6, 0.0, -2.6), Vector3(5.2, TOWER_H + 4.0, 5.2)))
	# Lamp posts along the quay's front and the piers.
	var lx := -hw + 4.0
	while lx <= hw - 3.9:
		lamps.append(Vector3(lx, 0.0, front - 1.4))
		lx += LAMP_EVERY
	for at: Vector3 in lamps:
		b.lathe(at, [Vector2(0.22, 0.0), Vector2(0.09, 0.3), Vector2(0.07, 3.2), Vector2(0.28, 3.3), Vector2(0.22, 3.5), Vector2(0.0, 3.52)], 8, BLACK)
		b.flame(at + Vector3(0, 3.5, 0), 0.5, 0.17)
		b.solids.append(AABB(at - Vector3(0.22, 0, 0.22), Vector3(0.44, 3.5, 0.44)))
	# The gate: two piers and a lintel where the paved way comes in.
	var gt: Vector3 = P["gate"]
	for side: float in [-1.0, 1.0]:
		var at := gt + Vector3(side * (WAY_W * 0.5 + 0.9), 0.0, 0.0)
		b.box(at - Vector3(0.7, 2.0, 0.7), at + Vector3(0.7, 4.6, 0.7), STONE)
		b.box(at - Vector3(0.85, -4.6, 0.85), at + Vector3(0.85, 4.95, 0.85), TRIM, -1, false)
	b.box(gt + Vector3(-WAY_W * 0.5 - 1.7, 4.95, -0.5), gt + Vector3(WAY_W * 0.5 + 1.7, 5.55, 0.5), STONE, -1, false)
	# The paved way: flagstones draped on the ground from the gate up to the town.
	_way(b, way)
	# Wrapped onto the round world: each vertex to its place, its normal turned with the ground there.
	var R := radius
	var inv := SeaPorts.frame(p, R).affine_inverse()
	var vv := PackedVector3Array()
	var nn := PackedVector3Array()
	vv.resize(b.v.size())
	nn.resize(b.n.size())
	for i in b.v.size():
		var d := b.v[i]
		var w := SeaPorts.to_world(p, R, d)
		var up := w.normalized()
		var xa := (p["x"] as Vector3)
		xa = (xa - up * xa.dot(up)).normalized()
		var za := xa.cross(up)
		var nm := b.n[i]
		vv[i] = inv * w
		nn[i] = (inv.basis * (xa * nm.x + up * nm.y + za * nm.z)).normalized()
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vv
	arr[Mesh.ARRAY_NORMAL] = nn
	arr[Mesh.ARRAY_COLOR] = b.c
	arr[Mesh.ARRAY_INDEX] = b.ix
	arr = load("res://scripts/world/life/town_ec.gd").look_arrays(arr, {}, "harbour")   # (as ECurve cages when CosmosTown.use_ec - track D3)
	return {"arrays": arr, "solids": b.solids, "cranes": cranes, "lamps": lamps, "tris": (arr[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3}


static func _jar(b: _B, at: Vector3, h: float) -> void:
	b.lathe(at, [Vector2(0.06, 0.0) * h, Vector2(0.2, 0.15) * h, Vector2(0.3, 0.45) * h, Vector2(0.25, 0.75) * h, Vector2(0.1, 0.86) * h, Vector2(0.09, 1.0) * h, Vector2(0.0, 1.0) * h], 9, JAR)
	b.solids.append(AABB(at - Vector3(0.3, 0, 0.3) * h, Vector3(0.6, 1.0, 0.6) * h))


## The paved way's strip along `way` (design points on the ground), its kerbs.
static func _way(b: _B, way: Array) -> void:
	if way.size() < 2:
		return
	var cp := b.col(PALE)
	var ck := b.col(STONE)
	for i in way.size() - 1:
		var a: Vector3 = way[i]
		var c: Vector3 = way[i + 1]
		var t := Vector3(c.x - a.x, 0, c.z - a.z).normalized()
		var s := Vector3(t.z, 0, -t.x) * WAY_W * 0.5
		var lift := Vector3(0, 0.08, 0)
		b.quad(a - s + lift, a + s + lift, c + s + lift, c - s + lift, Vector3.UP, cp)
		for side: float in [-1.0, 1.0]:   # (its kerbs: down into the ground either side)
			var e0 := a + s * side + lift
			var e1 := c + s * side + lift
			b.quad(e0, e1, e1 - Vector3(0, 0.6, 0), e0 - Vector3(0, 0.6, 0), s.normalized() * side, ck)


## A crane's mesh (shared: every harbour's of an empire): its post on the footing, the jib out
## along +z (swung by its node's turn round y), the rope and hook hanging from the jib's end.
static func crane(empire: String) -> Array:
	var b := _B.new()
	b.rng.seed = hash(empire)
	b.lathe(Vector3(0, 0.7, 0), [Vector2(0.32, 0.0), Vector2(0.26, 6.6), Vector2(0.36, 6.8), Vector2(0.0, 7.0)], 10, WOOD)
	b.box(Vector3(-0.18, 6.0, -1.6), Vector3(0.18, 6.4, 7.5), WOOD, -1, false)   # (the jib)
	b.box(Vector3(-0.12, 5.2, -1.6), Vector3(0.12, 6.0, -0.9), STONE, -1, false)   # (its counterweight)
	b.box(Vector3(-0.03, 2.4, 7.1), Vector3(0.03, 6.0, 7.16), BLACK, -1, false)   # (the rope)
	b.box(Vector3(-0.16, 2.1, 6.98), Vector3(0.16, 2.4, 7.28), DARK, -1, false)   # (the hook block)
	var arr: Array = []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = b.v
	arr[Mesh.ARRAY_NORMAL] = b.n
	arr[Mesh.ARRAY_COLOR] = b.c
	arr[Mesh.ARRAY_INDEX] = b.ix
	return load("res://scripts/world/life/town_ec.gd").look_arrays(arr, {}, "crane")   # (as an ECurve cage when CosmosTown.use_ec - track D3)
