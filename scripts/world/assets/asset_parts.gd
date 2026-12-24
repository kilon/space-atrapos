class_name AssetParts
extends RefCounted
## A generated asset as parts: what its build makes, in pieces you can pick, shape and put together - a ship's hull,
## cockpit, wings, engines; an animal's body, head, legs, tail. A generator declares them (beside its PROPS):
##
##   const PARTS := [
##       ["hull", "Hull", "Ship hulls", [["Frame", [rows...]], ["Plating", [rows...]]]],   # [id, label, browser category, its own properties]
##       ["wings", "Wings", "Ship wings", [...]],
##   ]
##
## and tags what it builds with them: each surface's "part" (its id), each node's meta "asset_part"; and says where
## they meet - the result's "joints": [[parent id, child id, at, dir, up, mirror?]...] (the asset's space: `at` the
## point where the child sits on its parent, `dir` the way out of the parent into the child, `up` the child's up;
## `mirror`: the child is a pair either side of x = 0 - its two halves shaped as mirror images).
## Every part also has the shared properties (GENERIC: its shape and warp - keys "<part>.<key>"), done here on what
## was built (finish - a worker, after the generator): each part shaped about where it joins its parent, the parts
## on it carried along so nothing comes apart (no gaps). And each joint gives its two parts a socket ("sockets": a
## mount on the parent, a plug on the child - same point, same frame): a part dropped or moved near a socket of its
## kind snaps there (snap) - put together exactly as the generator put them.

## Each separate entity is a part of its own - an instance of its kind: id "<kind>#<name>" (a ship's "wings#L" and
## "wings#R", "emblem#top", "fittings#leg0"; a single one keeps the kind's id - "hull"): its own surfaces, its own
## joint, its own shape and warp ("<instance>.<key>"). The kind's own properties are the generator's (every instance of
## it); the kind's shape and warp ("<kind>.<key>") shape every instance of it, each instance's own on top. PARTS'
## optional fifth field: the entities' names the Parts browser lists (["leg", "thruster"...]: "fittings#leg...").

## Every part's shared properties (identity at their defaults: the part as the generator made it).
const GENERIC := [
	["Shape", [
		["size", 1.0, 0.25, 3.0, "The part's size (x its own), about where it joins."],
		["width", 1.0, 0.25, 3.0, "Its width (x its own)."],
		["height", 1.0, 0.25, 3.0, "Its height (x its own)."],
		["length", 1.0, 0.25, 3.0, "Its length, away from where it joins (x its own)."],
		["taper_width", 1.0, 0.0, 2.0, "Its width at its far end (x its own): narrower or flared."],
		["taper_height", 1.0, 0.0, 2.0, "Its height at its far end (x its own)."],
		["bulge", 0.0, -0.8, 0.8, "Fuller (over 0) or pinched (under 0) in its middle."],
		["top", 1.0, 0.25, 3.0, "Its upper half's height (x its own)."],
		["bottom", 1.0, 0.25, 3.0, "Its lower half's depth (x its own)."],
		["skew_side", 0.0, -1.0, 1.0, "Its far end moved sideways, as much of its length."],
		["skew_up", 0.0, -1.0, 1.0, "Its far end moved up or down, as much of its length."],
	]],
	["Warp", [
		["twist", 0.0, -180.0, 180.0, "Twisted along its length (degrees at its far end)."],
		["bend_up", 0.0, -90.0, 90.0, "Bent up or down along its length (degrees at its far end)."],
		["bend_side", 0.0, -90.0, 90.0, "Bent sideways along its length (degrees at its far end)."],
		["wave_up", 0.0, -0.3, 0.3, "A wave up and down along it (as much of its length)."],
		["wave_side", 0.0, -0.3, 0.3, "A wave from side to side along it (as much of its length)."],
		["ripple", 0.0, -0.2, 0.2, "Ripples round it, along its length."],
		["dents", 0.0, 0.0, 0.15, "Dents and knocks all over it."],
		["lumps", 0.0, 0.0, 0.3, "Broad lumps: an uneven, hand-made shape."],
		["rake", 0.0, -1.0, 1.0, "Its top leaning towards its far end (over 0) or back (under 0)."],
		["spread", 0.0, -1.0, 1.0, "Its sides splayed out (over 0) or drawn in, the further from its middle."],
	]],
]


## The script's parts: [[id, label, category, schema]...] ([] - none).
static func of(s: Script) -> Array:
	var src := AssetProps.source_of(s)
	if src == null:
		return []
	var p: Variant = src.get_script_constant_map().get("PARTS", [])
	return p if p is Array else []


## Part `id`'s row of `parts` - its kind's, for an instance ([] - not one).
static func part(parts: Array, id: String) -> Array:
	var k := kind_of(id)
	for p in parts:
		if p is Array and p.size() >= 4 and str(p[0]) == k:
			return p
	return []


## An instance's kind ("wings#L" -> "wings"; "hull" -> "hull").
static func kind_of(id: String) -> String:
	return id.get_slice("#", 0)


## A part's name as shown: its kind's label, and which one ("Wings (L)").
static func label_of(parts: Array, id: String) -> String:
	if id.begins_with("armour#cowl"):   # (the shell round an engine: by what it is, not by the group it's filed in)
		return "Engine casing (%s)" % id.trim_prefix("armour#cowl")
	var p := part(parts, id)
	var lab := str(p[1]) if not p.is_empty() else kind_of(id).capitalize()
	return lab if not "#" in id else "%s (%s)" % [lab, id.get_slice("#", 1)]


## The shared properties of part `id`: GENERIC with its keys "<id>.<key>".
static func generic(id: String) -> Array:
	var out: Array = []
	for c: Array in GENERIC:
		var rows: Array = []
		for d: Array in c[1]:
			var e := d.duplicate()
			e[0] = id + "." + str(d[0])
			rows.append(e)
		out.append([str(c[0]), rows])
	return out


## Part `id`'s properties as the Properties tab shows them: its own, then the shared (shape, warp).
static func schema_of(parts: Array, id: String) -> Array:
	var p := part(parts, id)
	if p.is_empty():
		return []
	return (p[3] as Array) + generic(id)


## Every part's shared properties (the asset's values carry them too).
static func all_generic(parts: Array) -> Array:
	var out: Array = []
	for p in parts:
		if p is Array and p.size() >= 4:
			out.append_array(generic(str(p[0])))
	return out


# --- finish: the shared properties done on what was built; the sockets ---------------------------------

## (Worker) The build `r` of a script with PARTS, `vals` its values (AssetProps.values): each part shaped by its
## shared properties (none moved: untouched), the parts on it carried along; r["sockets"]: {part id: [socket...]}
## (the asset's space: {at, dir, up, kind (the child's id), plug (true: the child's end), mirror}).
static func finish(r: Dictionary, parts: Array, vals: Dictionary) -> void:
	if parts.is_empty():
		return
	var joints: Array = r.get("joints", [])
	if not _shaped(r, vals):
		var still := {}   # (nothing reshaped - an asset opened as its code makes it: every joint where it was built, no seam
		for jj: Array in joints:   # looked for among every vertex: 0.4 s for a ship)
			still[str(jj[1])] = jj[2]
		_sockets(r, joints, still)
		return
	var pieces := _pieces(r)
	var ids := {}   # (the instances built: from its pieces and its joints)
	for q in pieces:
		ids[q["part"]] = true
	for jj: Array in joints:
		ids[str(jj[0])] = true
		ids[str(jj[1])] = true
	var order := _order(ids.keys(), joints)
	var seam := {}   # child id -> its vertices on its parent's skin: [[piece, array index, PackedInt32Array]...] ([] none)
	for jj: Array in joints:
		seam[str(jj[1])] = _seam(pieces.filter(func(q): return q["part"] == str(jj[1])), pieces.filter(func(q): return q["part"] == str(jj[0])))
	# (each part's motion - what was done to its pieces, in order: ["off", v] or ["warp", frame, extent, values, mirror,
	# pins] - parents first: its parent's motion first (riding it when they share a skin, else carried by where its
	# joint went), then its own shaping, pinned where it meets its parent)
	var motion := {}
	var jat := {}    # child id -> its joint's point now
	for id: String in order:
		var mine := pieces.filter(func(q): return q["part"] == id)
		var j := _joint_of(joints, id)
		var ops: Array = []
		if not j.is_empty():
			var pid := str(j[0])
			var p0: Vector3 = j[2]
			var p1 := _apply_ops(motion.get(pid, []), p0)
			jat[id] = p1
			if not (seam.get(id, []) as Array).is_empty():
				ops = (motion.get(pid, []) as Array).duplicate()   # (one skin with its parent: shaped as it was)
			elif p1 != p0:
				ops = [["off", p1 - p0]]
		for op in ops:
			for q in mine:
				_op_pieces(q, op)
		var g := _generic_vals(id, vals)
		if not mine.is_empty():
			var fr := Transform3D.IDENTITY
			var mirror := false
			if j.is_empty():
				fr = Transform3D(Basis.IDENTITY, _bounds(mine).get_center())
			else:
				fr = _frame(jat[id], j[3], j[4])
				mirror = j.size() > 5 and bool(j[5])
			var ext := _extent(mine, fr, mirror)
			if not g.is_empty():
				var pins := _pins(seam.get(id, []), ext)
				var op := ["warp", fr, ext, g, mirror, pins]
				for q in mine:
					_op_pieces(q, op)
				ops.append(op)
		motion[id] = ops
	for q in pieces:
		_commit(q)
	_sockets(r, joints, jat)


## Is any part of this build reshaped by its properties? (Its parts' names alone looked at: its pieces' vertices read
## back from the renderer were 0.75 s for a station.)
static func _shaped(r: Dictionary, vals: Dictionary) -> bool:
	var ids := {}
	for sf in r.get("surfaces", []):
		if sf is Dictionary and sf.has("part"):
			ids[str(sf["part"])] = true
	if r.get("node") is Node3D:
		for mi: Node in (r["node"] as Node).find_children("*", "MeshInstance3D", true, false):
			if mi.has_meta("asset_part"):
				ids[str(mi.get_meta("asset_part"))] = true
	for id: String in ids:
		if not _generic_vals(id, vals).is_empty():
			return true
	return false


## The sockets: each joint's two ends where they are now (`jat`: child id -> its joint's point).
static func _sockets(r: Dictionary, joints: Array, jat: Dictionary) -> void:
	var socks := {}
	for jj: Array in joints:
		var at: Vector3 = jat.get(str(jj[1]), jj[2])
		var mir := jj.size() > 5 and bool(jj[5])
		var base := {"at": at, "dir": (jj[3] as Vector3).normalized(), "up": (jj[4] as Vector3).normalized(), "kind": kind_of(str(jj[1])), "mirror": mir}
		var mount := base.duplicate()
		mount["plug"] = false
		var plug := base.duplicate()
		plug["plug"] = true
		if not socks.has(str(jj[0])):
			socks[str(jj[0])] = []
		if not socks.has(str(jj[1])):
			socks[str(jj[1])] = []
		socks[str(jj[0])].append(mount)
		socks[str(jj[1])].append(plug)
	r["sockets"] = socks


## A point moved as a part's motion moved its pieces.
static func _apply_ops(ops: Array, p: Vector3) -> Vector3:
	for op: Array in ops:
		if str(op[0]) == "off":
			p += op[1] as Vector3
		else:
			p = _warp_at(op, p, Vector3.ZERO)
	return p


## One step of a motion on point `p` (a warp: in its frame, pinned near the seam).
static func _warp_at(op: Array, p: Vector3, n: Vector3) -> Vector3:
	var fr: Transform3D = op[1]
	var lp := fr.affine_inverse() * p
	var q := fr * _warp(lp, op[2], op[3], op[4], fr.affine_inverse().basis * n)
	var w := _pin_w(op[5], p)
	return p.lerp(q, w) if w < 1.0 else q


static func _op_pieces(q: Dictionary, op: Array) -> void:
	if str(op[0]) == "off":
		_move(q, op[1])
	else:
		_deform(q, op)


## Where a child's vertices lie on its parent's (the same point, to a millimetre): its seam - kept there.
static func _seam(child: Array, parent: Array) -> Array:
	if child.is_empty() or parent.is_empty():
		return []
	var grid := {}
	for q in parent:
		for a: Array in q["arrays"]:
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				grid[Vector3i((v * 1000.0).round())] = true
	var out: Array = []
	for q in child:
		for ai in (q["arrays"] as Array).size():
			var vs: PackedVector3Array = q["arrays"][ai][Mesh.ARRAY_VERTEX]
			var idx := PackedInt32Array()
			for i in vs.size():
				if grid.has(Vector3i((vs[i] * 1000.0).round())):
					idx.append(i)
			if not idx.is_empty():
				out.append([q, ai, idx])
	return out


## The seam's points now, in a grid to find the nearest fast: {cell, pts, reach} ({} - no seam: nothing pinned).
static func _pins(seam: Array, ext: Array) -> Dictionary:
	if seam.is_empty():
		return {}
	var reach := maxf(0.3 * maxf(float(ext[1]) - float(ext[0]), maxf(float(ext[2]), float(ext[3]))), 0.05)
	var grid := {}
	for e: Array in seam:
		var vs: PackedVector3Array = e[0]["arrays"][int(e[1])][Mesh.ARRAY_VERTEX]
		for i: int in e[2]:
			var c := Vector3i((vs[i] / reach).floor())
			if not grid.has(c):
				grid[c] = PackedVector3Array()
			grid[c].append(vs[i])
	return {"grid": grid, "reach": reach}


## How much of a warp a point gets: none on the seam, all of it `reach` from it (smoothly between).
static func _pin_w(pins: Dictionary, p: Vector3) -> float:
	if pins.is_empty():
		return 1.0
	var reach: float = pins["reach"]
	var c := Vector3i((p / reach).floor())
	var best := reach
	for dx in [-1, 0, 1]:
		for dy in [-1, 0, 1]:
			for dz in [-1, 0, 1]:
				var cell: Variant = pins["grid"].get(c + Vector3i(dx, dy, dz))
				if cell == null:
					continue
				for v: Vector3 in cell:
					best = minf(best, v.distance_to(p))
	return smoothstep(0.0, 1.0, best / reach)


static func _order(ids: Array, joints: Array) -> Array:
	var parent := {}
	for jj: Array in joints:
		parent[str(jj[1])] = str(jj[0])
	var out: Array = []
	var guard := 0
	while out.size() < ids.size() and guard < 64:
		guard += 1
		for id in ids:
			if id in out:
				continue
			if not parent.has(id) or parent[id] in out or not parent[id] in ids:
				out.append(id)
	return out


static func _joint_of(joints: Array, id: String) -> Array:
	for jj: Array in joints:
		if str(jj[1]) == id:
			return jj
	return []


## Part `id`'s shared properties not at their defaults ({} - all are: nothing to do): an instance's - its kind's with
## its own on top (a factor: times; an offset or angle: plus).
static func _generic_vals(id: String, vals: Dictionary) -> Dictionary:
	var out := {}
	var moved := false
	var k := kind_of(id)
	for c: Array in GENERIC:
		for d: Array in c[1]:
			var def := float(d[1])
			var v := float(vals.get(k + "." + str(d[0]), def))
			if k != id:
				var own := float(vals.get(id + "." + str(d[0]), def))
				v = v * own if def == 1.0 else v + own
			out[str(d[0])] = v
			if v != def:
				moved = true
	return out if moved else {}


## A part's frame: at the joint, z out along `dir`, y its `up`.
static func _frame(at: Vector3, dir: Vector3, up: Vector3) -> Transform3D:
	var z := dir.normalized()
	if z == Vector3.ZERO:
		z = Vector3.BACK
	var y := (up - z * up.dot(z)).normalized()
	if y.length() < 0.5:
		y = Vector3.UP if absf(z.y) < 0.9 else Vector3.RIGHT
		y = (y - z * y.dot(z)).normalized()
	var x := y.cross(z).normalized()
	return Transform3D(Basis(x, y, z), at)


## A socket's frame (its point, z along its dir, y its up).
static func socket_frame(s: Dictionary) -> Transform3D:
	return _frame(s["at"], s["dir"], s["up"])


# (the pieces of a build: each a part's arrays in the asset's space, to shape and put back)
static func _pieces(r: Dictionary) -> Array:
	var out: Array = []
	for sf in r.get("surfaces", []):
		if not sf is Dictionary or not sf.has("part"):
			continue
		var xf := Transform3D.IDENTITY
		if sf.get("xform") is Transform3D:
			xf = sf["xform"]
		xf = xf * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(sf.get("scale", 1.0))), Vector3.ZERO)
		if sf.get("arrays") is Array:
			out.append({"part": str(sf["part"]), "sf": sf, "key": "arrays", "xf": xf, "arrays": [_to_space(sf["arrays"], xf)]})
		elif sf.get("mesh") is Mesh:
			var m: Mesh = sf["mesh"]
			var arrs: Array = []
			for i in m.get_surface_count():
				arrs.append(_to_space(m.surface_get_arrays(i), xf))
			out.append({"part": str(sf["part"]), "sf": sf, "key": "mesh", "xf": xf, "arrays": arrs})
	var n: Variant = r.get("node")
	if n is Node3D:
		for mi: MeshInstance3D in (n as Node).find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta("asset_part") or mi.mesh == null:
				continue
			var xf := _to_root(mi, n)
			var arrs: Array = []
			for i in mi.mesh.get_surface_count():
				arrs.append(_to_space(mi.mesh.surface_get_arrays(i), xf))
			out.append({"part": str(mi.get_meta("asset_part")), "node": mi, "key": "node", "xf": xf, "arrays": arrs})
	return out


static func _to_root(n: Node3D, root: Node) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var c: Node = n
	while c != null and c != root:
		if c is Node3D:
			xf = (c as Node3D).transform * xf
		c = c.get_parent()
	return xf


static func _to_space(a: Array, xf: Transform3D) -> Array:
	var b := a.duplicate()
	if xf == Transform3D.IDENTITY:
		return b
	b[Mesh.ARRAY_VERTEX] = xf * (a[Mesh.ARRAY_VERTEX] as PackedVector3Array)
	if a[Mesh.ARRAY_NORMAL] is PackedVector3Array:
		var nb := xf.basis.inverse().transposed()
		var ns := PackedVector3Array(a[Mesh.ARRAY_NORMAL])
		for i in ns.size():
			ns[i] = (nb * ns[i]).normalized()
		b[Mesh.ARRAY_NORMAL] = ns
	return b


static func _bounds(mine: Array) -> AABB:
	var b := AABB()
	var first := true
	for q in mine:
		for a: Array in q["arrays"]:
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				if first:
					b = AABB(v, Vector3.ZERO)
					first = false
				else:
					b = b.expand(v)
	return b


static func _move(q: Dictionary, off: Vector3) -> void:
	for a: Array in q["arrays"]:
		var vs := PackedVector3Array(a[Mesh.ARRAY_VERTEX])
		for i in vs.size():
			vs[i] += off
		a[Mesh.ARRAY_VERTEX] = vs
	q["dirty"] = true


## The part's extent in its frame: [z min, z max, half width, half height].
static func _extent(mine: Array, fr: Transform3D, mirror: bool) -> Array:
	var inv := fr.affine_inverse()
	var z0 := INF
	var z1 := -INF
	var w := 0.0
	var h := 0.0
	for q in mine:
		for a: Array in q["arrays"]:
			for v: Vector3 in a[Mesh.ARRAY_VERTEX]:
				var p := inv * v
				if mirror:
					p.z = absf(p.z)
				z0 = minf(z0, p.z)
				z1 = maxf(z1, p.z)
				w = maxf(w, absf(p.x))
				h = maxf(h, absf(p.y))
	if z0 > z1:
		return [0.0, 1.0, 1.0, 1.0]
	if mirror:
		z0 = 0.0
	return [z0, maxf(z1, z0 + 1e-3), maxf(w, 1e-3), maxf(h, 1e-3)]


## A point `p` (the part's frame) shaped: the shared properties `g`, `n` its normal (for dents and lumps).
static func _warp(p: Vector3, ext: Array, g: Dictionary, mirror: bool, n: Vector3) -> Vector3:
	var flip := mirror and p.z < 0.0
	if flip:
		p.z = -p.z
		n.z = -n.z
	var z0: float = ext[0]
	var L: float = float(ext[1]) - z0
	var W: float = ext[2]
	var H: float = ext[3]
	var R := maxf(W, H)
	var gz := clampf((p.z - z0) / L, 0.0, 1.0)
	var s: float = g["size"]
	var x := p.x * s * float(g["width"])
	var y := p.y * s * float(g["height"]) * (float(g["top"]) if p.y > 0.0 else float(g["bottom"]))
	var z := p.z * s * float(g["length"])
	x *= lerpf(1.0, float(g["taper_width"]), gz)
	y *= lerpf(1.0, float(g["taper_height"]), gz)
	var bu := 1.0 + float(g["bulge"]) * sin(PI * gz)
	x *= bu
	y *= bu
	x *= 1.0 + float(g["spread"]) * absf(p.x) / W
	var rp := 1.0 + float(g["ripple"]) * sin(TAU * gz * 6.0)
	x *= rp
	y *= rp
	var dz := (p.z - z0) * s * float(g["length"])
	x += float(g["skew_side"]) * dz
	y += float(g["skew_up"]) * dz
	z += float(g["rake"]) * p.y
	x += float(g["wave_side"]) * L * sin(TAU * gz * 1.5)
	y += float(g["wave_up"]) * L * sin(TAU * gz * 1.5)
	if float(g["dents"]) > 0.0 or float(g["lumps"]) > 0.0:
		var nn := n if n != Vector3.ZERO else Vector3(p.x, p.y, 0.0).normalized()
		var k := float(g["dents"]) * R * _noise(p * (7.0 / R)) + float(g["lumps"]) * R * _noise(p * (1.6 / R) + Vector3(17.0, 3.0, 5.0))
		x += nn.x * k
		y += nn.y * k
		z += nn.z * k
	var q := Vector3(x, y, z)
	var tw := deg_to_rad(float(g["twist"])) * gz
	if tw != 0.0:
		q = Vector3(q.x * cos(tw) - q.y * sin(tw), q.x * sin(tw) + q.y * cos(tw), q.z)
	var zb := z0 * s * float(g["length"])
	var bu_a := deg_to_rad(float(g["bend_up"])) * gz
	if bu_a != 0.0:
		var rz := q.z - zb
		q = Vector3(q.x, q.y * cos(bu_a) + rz * sin(bu_a), zb - q.y * sin(bu_a) + rz * cos(bu_a))
	var bs_a := deg_to_rad(float(g["bend_side"])) * gz
	if bs_a != 0.0:
		var rz2 := q.z - zb
		q = Vector3(q.x * cos(bs_a) + rz2 * sin(bs_a), q.y, zb - q.x * sin(bs_a) + rz2 * cos(bs_a))
	if flip:
		q.z = -q.z
	return q


## A smooth noise in -1..1 (value noise on a lattice; the same everywhere: a part's dents don't move with its seed).
static func _noise(p: Vector3) -> float:
	var i := p.floor()
	var f := p - i
	f = f * f * (Vector3(3, 3, 3) - 2.0 * f)
	var out := 0.0
	for c in 8:
		var o := Vector3(c & 1, (c >> 1) & 1, (c >> 2) & 1)
		var w := (f.x if o.x > 0.0 else 1.0 - f.x) * (f.y if o.y > 0.0 else 1.0 - f.y) * (f.z if o.z > 0.0 else 1.0 - f.z)
		var hh := hash(Vector3i(i + o))
		out += w * (float(hh & 0xffff) / 32767.5 - 1.0)
	return out


static func _deform(q: Dictionary, op: Array) -> void:
	var e := 1e-3 * maxf(float(op[2][1]) - float(op[2][0]), 0.01)
	for a: Array in q["arrays"]:
		var vs := PackedVector3Array(a[Mesh.ARRAY_VERTEX])
		var has_n: bool = a[Mesh.ARRAY_NORMAL] is PackedVector3Array and (a[Mesh.ARRAY_NORMAL] as PackedVector3Array).size() == vs.size()
		var ns := PackedVector3Array(a[Mesh.ARRAY_NORMAL]) if has_n else PackedVector3Array()
		for i in vs.size():
			var p := vs[i]
			var n := ns[i] if has_n else Vector3.ZERO
			var p1 := _warp_at(op, p, n)
			if has_n:
				# (its normal by the shaping's local Jacobian: the inverse transpose)
				# (as its cofactors - the columns' cross products: no inverse to fail where the shaping flattens it)
				var ja := (_warp_at(op, p + Vector3(e, 0, 0), n) - p1) / e
				var jb := (_warp_at(op, p + Vector3(0, e, 0), n) - p1) / e
				var jc := (_warp_at(op, p + Vector3(0, 0, e), n) - p1) / e
				var nn := jb.cross(jc) * n.x + jc.cross(ja) * n.y + ja.cross(jb) * n.z
				if ja.dot(jb.cross(jc)) < 0.0:
					nn = -nn
				if nn.length_squared() > 1e-20:
					ns[i] = nn.normalized()
			vs[i] = p1
		a[Mesh.ARRAY_VERTEX] = vs
		if has_n:
			a[Mesh.ARRAY_NORMAL] = ns
		if a[Mesh.ARRAY_TANGENT] is PackedFloat32Array:
			a[Mesh.ARRAY_TANGENT] = null   # (stale: the generated looks don't use them)
	q["dirty"] = true


## The shaped pieces put back where the build had them (their own space again).
static func _commit(q: Dictionary) -> void:
	if not q.get("dirty", false):
		return
	var back: Transform3D = (q["xf"] as Transform3D).affine_inverse()
	var arrs: Array = (q["arrays"] as Array).map(func(a): return _to_space(a, back))
	match str(q["key"]):
		"arrays":
			q["sf"]["arrays"] = arrs[0]
		"mesh":
			var old: Mesh = q["sf"]["mesh"]
			var m := ArrayMesh.new()
			for i in arrs.size():
				m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs[i], [], {}, _custom_flags(old, i))
				m.surface_set_material(i, old.surface_get_material(i))
			for k in old.get_meta_list():
				m.set_meta(k, old.get_meta(k))
			q["sf"]["mesh"] = m
		"node":
			var mi: MeshInstance3D = q["node"]
			var old2: Mesh = mi.mesh
			var m2 := ArrayMesh.new()
			for i in arrs.size():
				m2.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs[i], [], {}, _custom_flags(old2, i))
				m2.surface_set_material(i, old2.surface_get_material(i))
			mi.mesh = m2


## What a surface's custom channels hold (their formats): kept when its arrays are put back - an animal's resting
## places (CreatureMesh: floats) stay what they were.
static func _custom_flags(m: Mesh, i: int) -> int:
	if not m is ArrayMesh:
		return 0
	var keep := 0
	for sh: int in [Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM1_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM2_SHIFT, Mesh.ARRAY_FORMAT_CUSTOM3_SHIFT]:
		keep |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << sh
	return (m as ArrayMesh).surface_get_format(i) & keep


## Sockets `socks` (the asset's space) in the space of a node placed at `xf` in it.
static func local_sockets(socks: Array, xf: Transform3D) -> Array:
	var inv := xf.affine_inverse()
	var out: Array = []
	for sk: Dictionary in socks:
		var e := sk.duplicate()
		e["at"] = inv * (sk["at"] as Vector3)
		e["dir"] = (inv.basis * (sk["dir"] as Vector3)).normalized()
		e["up"] = (inv.basis * (sk["up"] as Vector3)).normalized()
		out.append(e)
	return out


## (Worker) An asset's build `r` (from script `s`, its knobs `params`) with its parts shaped and socketed (finish).
static func after_build(s: Script, r: Variant, params: Dictionary) -> void:
	if not r is Dictionary or (r as Dictionary).has("error"):
		return
	var parts := of(s)
	if not parts.is_empty():
		finish(r, parts, AssetProps.values(s, params))


# --- Snapping ---------------------------------------------------------------------------------------

## Where `node` (sockets in its own space: meta "asset_sockets") snaps to among `others` (Node3Ds with theirs) -
## a plug onto a mount of its kind (or a mount under a plug), the nearest within `reach` (m, the scene's space):
## {xform (the node's new global transform), to (the other node), kind} or {} (none near).
static func snap(node: Node3D, others: Array, reach := 1.5) -> Dictionary:
	var mine: Array = node.get_meta("asset_sockets", [])
	if mine.is_empty():
		return {}
	var best := {}
	var bd := reach
	var gx := node.global_transform
	for o in others:
		if not o is Node3D or o == node or not (o as Node).has_meta("asset_sockets"):
			continue
		var ox := (o as Node3D).global_transform
		for a: Dictionary in mine:
			for b: Dictionary in (o as Node).get_meta("asset_sockets", []):
				if str(a["kind"]) != str(b["kind"]) or bool(a["plug"]) == bool(b["plug"]):
					continue
				var d := (gx * (a["at"] as Vector3)).distance_to(ox * (b["at"] as Vector3))
				if d < bd:
					bd = d
					# (its socket's frame onto theirs: the two frames made one - exactly as the build had them)
					var x := ox * socket_frame(b) * socket_frame(a).affine_inverse()
					best = {"xform": x, "to": o, "kind": str(a["kind"]), "dist": d}
	return best
