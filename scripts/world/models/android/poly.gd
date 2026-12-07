extends RefCounted
## PolyMesh: a polygon mesh in the manner of Blender's bmesh - what the android kit (kit.gd) builds every part from - and
## the bmesh operators and modifiers the characters' makers used: create_cube / create_uvsphere, transform, translate,
## scale, recalc_face_normals, reverse_faces, triangulate, subdivide_edges, bisect_plane, split_edges, delete; the
## modifiers Bevel (width, 2 segments, limit by angle), Solidify, Shrinkwrap (project) and Edge Split (as sharp edges);
## and its output: per material, triangle arrays with normals (smooth fans split at sharp edges and flat faces, as
## Blender's glTF export did) and bone weights.
##
## Blender space (Z up, the character faces -Y), faces counter-clockwise seen from outside (Blender's winding).
## Loaded by path (no class name): const PolyMesh := preload("res://scripts/world/models/android/poly.gd")

var v := PackedVector3Array()        # vertex positions
var f: Array = []                    # faces: a PackedInt32Array of vertex indices each
var fm := PackedInt32Array()         # each face's material slot (index into mats)
var fs := PackedByteArray()          # each face: 1 smooth, 0 flat
var mats := PackedStringArray()      # the material slots (the kit's material keys: "armor", "glow" ...)
var sharp := {}                      # edge key (ek) -> true: edges kept hard (bmesh's edge.smooth = False)
var groups := {}                     # vertex groups: bone name -> PackedFloat32Array (a weight a vertex, 0 = none)


## An edge's key: its two vertices, either way round.
static func ek(a: int, b: int) -> int:
	return (mini(a, b) << 32) | maxi(a, b)


## A new empty mesh (of this script).
func blank():
	return get_script().new()


func copy():
	var m = blank()
	m.v = v.duplicate()
	for p in f:
		m.f.append((p as PackedInt32Array).duplicate())
	m.fm = fm.duplicate()
	m.fs = fs.duplicate()
	m.mats = mats.duplicate()
	m.sharp = sharp.duplicate()
	for g in groups:
		m.groups[g] = (groups[g] as PackedFloat32Array).duplicate()
	return m


func add_vert(p: Vector3) -> int:
	v.append(p)
	for g in groups:
		(groups[g] as PackedFloat32Array).append(0.0)
	return v.size() - 1


func add_face(idx: PackedInt32Array, mat := 0, smooth := false) -> int:
	f.append(idx)
	fm.append(mat)
	fs.append(1 if smooth else 0)
	return f.size() - 1


func set_smooth(on: bool) -> void:
	fs.fill(1 if on else 0)


# ---------------------------------------------------------------- primitives

## bmesh.ops.create_cube(size): a cube of edge `size` round the origin, faces outward.
func create_cube(size := 1.0) -> void:
	var h := size * 0.5
	var b := v.size()
	for i in 8:
		v.append(Vector3(h if i & 1 else -h, h if i & 2 else -h, h if i & 4 else -h))
	for q in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
		add_face(PackedInt32Array([b + q[0], b + q[1], b + q[2], b + q[3]]))


## bmesh.ops.create_uvsphere(u_segments, v_segments, radius): meridians from +Y round -Z-wise, poles on Z.
func create_uvsphere(u_seg: int, v_seg: int, r: float) -> void:
	var b := v.size()
	var top := b
	v.append(Vector3(0, 0, r))
	for k in u_seg:
		var th := PI * 0.5 - TAU * k / u_seg
		var c := cos(th)
		var s := sin(th)
		for a in range(1, v_seg):
			var phi := PI * float(a) / v_seg
			v.append(Vector3(r * sin(phi) * c, r * sin(phi) * s, r * cos(phi)))
	var bot := v.size()
	v.append(Vector3(0, 0, -r))
	var rings := v_seg - 1
	for k in u_seg:
		var k2 := (k + 1) % u_seg
		var c0 := b + 1 + k * rings
		var c1 := b + 1 + k2 * rings
		add_face(PackedInt32Array([top, c0, c1]))
		for a in rings - 1:
			add_face(PackedInt32Array([c0 + a, c0 + a + 1, c1 + a + 1, c1 + a]))
		add_face(PackedInt32Array([c0 + rings - 1, bot, c1 + rings - 1]))


# ---------------------------------------------------------------- transforms

func transform(t: Transform3D) -> void:
	for i in v.size():
		v[i] = t * v[i]


func translate(d: Vector3) -> void:
	for i in v.size():
		v[i] += d


func scale(s: Vector3) -> void:
	for i in v.size():
		v[i] *= s


# ---------------------------------------------------------------- faces

## The face's normal (Newell's: right for any polygon, planar or not). Zero for a degenerate face.
func face_normal(i: int) -> Vector3:
	var p: PackedInt32Array = f[i]
	var k := p.size()
	var n := Vector3()
	var a := v[p[k - 1]]
	for j in k:
		var b := v[p[j]]
		n.x += (a.y - b.y) * (a.z + b.z)
		n.y += (a.z - b.z) * (a.x + b.x)
		n.z += (a.x - b.x) * (a.y + b.y)
		a = b
	return n.normalized() if n.length_squared() > 1e-30 else Vector3()


## Its vertices' mean (bmesh's calc_center_median).
func face_center(i: int) -> Vector3:
	var p: PackedInt32Array = f[i]
	var c := Vector3()
	for j in p:
		c += v[j]
	return c / p.size()


func face_area(i: int) -> float:
	var p: PackedInt32Array = f[i]
	var k := p.size()
	var n := Vector3()
	var a := v[p[k - 1]]
	for j in k:
		var b := v[p[j]]
		n.x += (a.y - b.y) * (a.z + b.z)
		n.y += (a.z - b.z) * (a.x + b.x)
		n.z += (a.x - b.x) * (a.y + b.y)
		a = b
	return n.length() * 0.5


func reverse_face(i: int) -> void:
	var p: PackedInt32Array = f[i]
	p.reverse()
	f[i] = p


## bmesh.ops.reverse_faces (all faces, or those listed).
func reverse_faces(which: Variant = null) -> void:
	for i in (range(f.size()) if which == null else which):
		reverse_face(i)


## Edge key -> the faces using it.
func edge_faces() -> Dictionary:
	var out := {}
	for i in f.size():
		var p: PackedInt32Array = f[i]
		var k := p.size()
		for j in k:
			var key := ek(p[j], p[(j + 1) % k])
			if out.has(key):
				(out[key] as Array).append(i)
			else:
				out[key] = [i]
	return out


## The angle (radians) between the normals of the edge's two faces (bmesh's calc_face_angle): `fallback` if it hasn't two.
func edge_angle(a: int, b: int, ef: Dictionary = {}, fallback := 0.0) -> float:
	if ef.is_empty():
		ef = edge_faces()
	var fl: Array = ef.get(ek(a, b), [])
	if fl.size() != 2:
		return fallback
	return face_normal(fl[0]).angle_to(face_normal(fl[1]))


## Every edge sharper than `deg` marked hard (Blender's Edge Split modifier by angle; the minoan's crease()).
func mark_sharp_by_angle(deg: float) -> void:
	var lim := deg_to_rad(deg)
	var nr := PackedVector3Array()
	for i in f.size():
		nr.append(face_normal(i))
	var ef := edge_faces()
	for key in ef:
		var fl: Array = ef[key]
		if fl.size() == 2 and nr[fl[0]].angle_to(nr[fl[1]]) > lim:
			sharp[key] = true


## bmesh.ops.recalc_face_normals: each connected piece's faces turned one way, then outward (the face furthest from
## the piece's middle facing away from it).
func recalc_face_normals() -> void:
	var nf := f.size()
	if nf == 0:
		return
	var dmap := {}          # directed edge (a << 32 | b) -> face
	for i in nf:
		var p: PackedInt32Array = f[i]
		var k := p.size()
		for j in k:
			dmap[(p[j] << 32) | p[(j + 1) % k]] = i
	var ef := edge_faces()
	var seen := PackedByteArray()
	seen.resize(nf)
	for s in nf:
		if seen[s]:
			continue
		var comp := [s]
		seen[s] = 1
		var qi := 0
		while qi < comp.size():
			var i: int = comp[qi]
			qi += 1
			var p: PackedInt32Array = f[i]
			var k := p.size()
			for j in k:
				var a := p[j]
				var b := p[(j + 1) % k]
				for o in ef[ek(a, b)]:
					if seen[o]:
						continue
					seen[o] = 1
					# (a neighbour going the same way along the shared edge is turned)
					if dmap.get((a << 32) | b, -1) == o or _has_dir(o, a, b):
						reverse_face(o)
						var q: PackedInt32Array = f[o]
						var kk := q.size()
						for jj in kk:
							dmap[(q[jj] << 32) | q[(jj + 1) % kk]] = o
					comp.append(o)
		var cent := Vector3()
		var tot := 0.0
		for i in comp:
			var ar := maxf(face_area(i), 1e-12)
			cent += face_center(i) * ar
			tot += ar
		cent /= tot
		var best := -1.0
		var bi: int = comp[0]
		for i in comp:
			var d := face_center(i).distance_squared_to(cent)
			if d > best:
				best = d
				bi = i
		if face_normal(bi).dot(face_center(bi) - cent) < 0.0:
			for i in comp:
				reverse_face(i)


func _has_dir(i: int, a: int, b: int) -> bool:
	var p: PackedInt32Array = f[i]
	var k := p.size()
	for j in k:
		if p[j] == a and p[(j + 1) % k] == b:
			return true
	return false


## A polygon's triangles (vertex indices, 3 a triangle) as Blender's mesh tessellation makes them (the exporter's): a
## quad split 0-2, an n-gon by BLI_polyfill_calc (ear clipping), no beautify.
func face_tris(i: int) -> PackedInt32Array:
	var p: PackedInt32Array = f[i]
	var k := p.size()
	if k == 3:
		return p.duplicate()
	if k == 4:
		return PackedInt32Array([p[0], p[1], p[2], p[0], p[2], p[3]])
	return _ngon_tris(i, false)


## An n-gon's triangles by Blender's polyfill: projected along its normal negated (axis_dominant_v3_to_m3_negate: the
## polygon turning clockwise), ears clipped evenly back and forth (USE_CLIP_EVEN, USE_CLIP_SWEEP); `beauty`: then the
## inner edges rotated, the best first, by area over perimeter (BLI_polyfill_beautify). `fresh`: a face just made by
## bm.faces.new, whose normal Blender hasn't worked out yet (zero): projected onto X, Y as it stands, whichever way it
## turns (a decal's polygon, laid in X, Z, then falls on a line: its ears clipped in polyfill's last-resort order).
func _ngon_tris(i: int, beauty: bool, fresh := false) -> PackedInt32Array:
	var p: PackedInt32Array = f[i]
	var k := p.size()
	var n := Vector3() if fresh else -face_normal(i)
	var n1: Vector3
	var n2: Vector3
	var l2 := n.x * n.x + n.y * n.y
	if l2 > 1.1920929e-7:
		n1 = Vector3(n.y, -n.x, 0.0) / sqrt(l2)
		n2 = n.cross(n1)
	else:
		n1 = Vector3(-1.0 if n.z < 0.0 else 1.0, 0, 0)
		n2 = Vector3(0, 1, 0)
	var co := PackedVector2Array()
	for j in p:
		co.append(Vector2(n1.dot(v[j]), n2.dot(v[j])))
	var tri := _polyfill(co)
	if beauty:
		tri = _beautify(co, tri)
	var out := PackedInt32Array()
	for t in tri:
		out.append(p[t])
	return out


## (polyfill's sign of a corner: CONVEX 1 for a clockwise turn, 0 tangential, CONCAVE -1)
static func _pf_sign(a: Vector2, b: Vector2, c: Vector2) -> int:
	var x := (b.x - c.x) * (a.y - c.y) - (a.x - c.x) * (b.y - c.y)
	return 1 if x > 0.0 else (0 if x == 0.0 else -1)


## BLI_polyfill_calc (coords_sign 1: the polygon turning clockwise): triangles as indices into co.
static func _polyfill(co: PackedVector2Array) -> PackedInt32Array:
	var n := co.size()
	var nxt := PackedInt32Array()
	var prv := PackedInt32Array()
	var sg := PackedInt32Array()
	nxt.resize(n)
	prv.resize(n)
	sg.resize(n)
	for i in n:
		nxt[i] = (i + 1) % n
		prv[i] = (i - 1 + n) % n
	var concave := 0
	for i in n:
		sg[i] = _pf_sign(co[prv[i]], co[i], co[nxt[i]])
		if sg[i] != 1:
			concave += 1
	var tris := PackedInt32Array()
	var count := n
	var head := 0
	var init := 0
	var reverse := false
	while count > 3:
		# (find an ear: convex ones first, then tangential, then any not concave)
		var ear := -1
		for accept in [1, 0]:
			var e := init
			for _c in count:
				if _pf_ear(co, nxt, prv, sg, e, accept, concave):
					ear = e
					break
				e = prv[e] if reverse else nxt[e]
			if ear >= 0:
				break
		if ear < 0:
			var e := init
			for _c in count:
				if sg[e] != -1:
					break
				e = nxt[e]
			ear = e
		if sg[ear] != 1:
			concave -= 1
		var pp := prv[ear]
		var nn := nxt[ear]
		tris.append_array([pp, ear, nn])
		nxt[pp] = nn
		prv[nn] = pp
		if head == ear:
			head = nn
		count -= 1
		if sg[pp] != 1:
			sg[pp] = _pf_sign(co[prv[pp]], co[pp], co[nxt[pp]])
			if sg[pp] == 1:
				concave -= 1
		if sg[nn] != 1:
			sg[nn] = _pf_sign(co[prv[nn]], co[nn], co[nxt[nn]])
			if sg[nn] == 1:
				concave -= 1
		init = prv[pp] if reverse else nxt[nn]
		if sg[init] != 1:
			init = prv[init] if reverse else nxt[init]
			reverse = not reverse
	if count == 3:
		tris.append_array([head, nxt[head], nxt[nxt[head]]])
	return tris


static func _pf_ear(co: PackedVector2Array, nxt: PackedInt32Array, prv: PackedInt32Array, sg: PackedInt32Array, e: int,
		accept: int, concave: int) -> bool:
	if concave == 0:
		return true
	if sg[e] != accept:
		return false
	var v1 := co[prv[e]]
	var v2 := co[e]
	var v3 := co[nxt[e]]
	var c := nxt[nxt[e]]
	var checked := 0
	while c != prv[e]:
		if sg[c] != 1:
			var q := co[c]
			if _pf_sign(v3, v1, q) != -1 and _pf_sign(v1, v2, q) != -1 and _pf_sign(v2, v3, q) != -1:
				return false
			checked += 1
			if checked == concave:
				break
		c = nxt[c]
	return true


static func _cross_tri2(a: Vector2, b: Vector2, c: Vector2) -> float:
	return (a.x - b.x) * (b.y - c.y) + (a.y - b.y) * (c.x - b.x)


## BLI_polyfill_beautify_quad_rotate_calc_ex: negative when the edge 1-3 beats 2-4.
static func _quad_beauty(v1: Vector2, v2: Vector2, v3: Vector2, v4: Vector2, lock: bool) -> Array:
	var a234 := _cross_tri2(v2, v3, v4)
	var a241 := _cross_tri2(v2, v4, v1)
	var a123 := _cross_tri2(v1, v2, v3)
	var a134 := _cross_tri2(v1, v3, v4)
	var area := (absf(a234) + absf(a241) + absf(a123) + absf(a134)) / 8.0
	const BIG := 3.4028234e38
	if (a123 >= 0.0) != (a134 >= 0.0) or absf(a123) <= 1e-12 or absf(a134) <= 1e-12:
		return [BIG, area]
	if (a234 >= 0.0) != (a241 >= 0.0):
		return [BIG if lock else -BIG, area]
	if absf(a234) <= 1e-12 or absf(a241) <= 1e-12:
		return [-BIG, area]
	var l12 := v1.distance_to(v2)
	var l23 := v2.distance_to(v3)
	var l34 := v3.distance_to(v4)
	var l41 := v4.distance_to(v1)
	var l13 := v1.distance_to(v3)
	var l24 := v2.distance_to(v4)
	var f24 := absf(a234) / (l23 + l34 + l24) + absf(a241) / (l41 + l12 + l24)
	var f13 := absf(a123) / (l12 + l23 + l13) + absf(a134) / (l34 + l41 + l13)
	return [f24 - f13, area]


## BLI_polyfill_beautify over polyfill's triangles (indices into co), with Blender's heap (its ties broken alike).
static func _beautify(co: PackedVector2Array, tris: PackedInt32Array) -> PackedInt32Array:
	var n := co.size()
	var nt := n - 2
	var ne := nt * 3
	var hv := PackedInt32Array()       # half edge: its vertex, next, radial, base index
	var hn := PackedInt32Array()
	var hr := PackedInt32Array()
	var hb := PackedInt32Array()
	hv.resize(ne)
	hn.resize(ne)
	hr.resize(ne)
	hb.resize(ne)
	var order: Array = []
	for i in nt:
		for jc in 3:
			var jp := (jc + 2) % 3
			var ep := i * 3 + jp
			hv[ep] = tris[i * 3 + jp]
			hn[ep] = i * 3 + jc
			hr[ep] = -1
			hb[ep] = -1
			var a := mini(tris[i * 3 + jp], tris[i * 3 + jc])
			var b := maxi(tris[i * 3 + jp], tris[i * 3 + jc])
			if not (a + 1 == b or (a == 0 and b == n - 1)):
				order.append([a, b, ep])
	order.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and (x[1] < y[1] or (x[1] == y[1] and x[2] < y[2]))))
	var base := 0
	for i in range(0, order.size(), 2):
		var ea: int = order[i][2]
		var eb: int = order[i + 1][2]
		hr[ea] = eb
		hr[eb] = ea
		hb[ea] = base
		hb[eb] = base
		base += 1
	# the heap: node -> value, half edge, place; the tree of nodes; base index -> node
	var nval := PackedFloat64Array()
	var nptr := PackedInt32Array()
	var nidx := PackedInt32Array()
	var tree := PackedInt32Array()
	var table := PackedInt32Array()
	table.resize(maxi(base, 1))
	table.fill(-1)
	for i in ne:
		if hr[i] >= 0 and hr[i] < i:
			var c: float = _he_cost(co, hv, hn, hr, i)[0]
			if c < 0.0:
				table[hb[i]] = _heap_insert(nval, nptr, nidx, tree, c, i)
	while not tree.is_empty():
		var e := _heap_pop(nval, nptr, nidx, tree)
		table[hb[e]] = -1
		# (rotate the edge: polyedge_rotate)
		var ed := PackedInt32Array([e, hn[e], hn[hn[e]], hr[e], hn[hr[e]], hn[hn[hr[e]]]])
		hn[ed[0]] = ed[2]
		hn[ed[1]] = ed[3]
		hn[ed[2]] = ed[4]
		hn[ed[3]] = ed[5]
		hn[ed[4]] = ed[0]
		hn[ed[5]] = ed[1]
		hv[ed[0]] = hv[ed[5]]
		hv[ed[3]] = hv[ed[2]]
		var arr := [hn[e], hn[hn[e]], hn[hr[e]], hn[hn[hr[e]]]]
		for x: int in arr:
			if hb[x] < 0:
				continue
			var cr: Array = _he_cost(co, hv, hn, hr, x)
			var cost: float = cr[0]
			if cost < -1e-6 * maxf(cr[1], 1.0):
				if table[hb[x]] < 0:
					table[hb[x]] = _heap_insert(nval, nptr, nidx, tree, cost, x)
				else:
					var nd := table[hb[x]]
					nptr[nd] = x
					if cost < nval[nd]:
						nval[nd] = cost
						_heap_up(nval, nidx, tree, nidx[nd])
					elif cost > nval[nd]:
						nval[nd] = cost
						_heap_down(nval, nidx, tree, nidx[nd])
			elif table[hb[x]] >= 0:
				_heap_remove(nval, nptr, nidx, tree, table[hb[x]])
				table[hb[x]] = -1
	var out := PackedInt32Array()
	for i in ne:
		if hv[i] < 0:
			continue
		var e := i
		for _t in 3:
			out.append(hv[e])
			hv[e] = -1
			e = hn[e]
	return out


static func _he_cost(co: PackedVector2Array, hv: PackedInt32Array, hn: PackedInt32Array, hr: PackedInt32Array, e: int) -> Array:
	var b := hr[e]
	return _quad_beauty(co[hv[hn[hn[e]]]], co[hv[e]], co[hv[hn[hn[b]]]], co[hv[b]], false)


static func _heap_swap(nidx: PackedInt32Array, tree: PackedInt32Array, i: int, j: int) -> void:
	var pi := tree[i]
	var pj := tree[j]
	nidx[pi] = j
	tree[j] = pi
	nidx[pj] = i
	tree[i] = pj


static func _heap_up(nval: PackedFloat64Array, nidx: PackedInt32Array, tree: PackedInt32Array, i: int) -> void:
	while i > 0:
		var p := (i - 1) >> 1
		if nval[tree[p]] < nval[tree[i]]:
			break
		_heap_swap(nidx, tree, p, i)
		i = p


static func _heap_down(nval: PackedFloat64Array, nidx: PackedInt32Array, tree: PackedInt32Array, i: int) -> void:
	var size := tree.size()
	while true:
		var l := i * 2 + 1
		var r := i * 2 + 2
		var sm := i
		if l < size and nval[tree[l]] < nval[tree[sm]]:
			sm = l
		if r < size and nval[tree[r]] < nval[tree[sm]]:
			sm = r
		if sm == i:
			break
		_heap_swap(nidx, tree, i, sm)
		i = sm


static func _heap_insert(nval: PackedFloat64Array, nptr: PackedInt32Array, nidx: PackedInt32Array, tree: PackedInt32Array,
		value: float, ptr: int) -> int:
	var nd := nval.size()
	nval.append(value)
	nptr.append(ptr)
	nidx.append(tree.size())
	tree.append(nd)
	_heap_up(nval, nidx, tree, tree.size() - 1)
	return nd


static func _heap_pop(nval: PackedFloat64Array, nptr: PackedInt32Array, nidx: PackedInt32Array, tree: PackedInt32Array) -> int:
	var ptr := nptr[tree[0]]
	var last := tree.size() - 1
	if last > 0:
		_heap_swap(nidx, tree, 0, last)
		tree.resize(last)
		_heap_down(nval, nidx, tree, 0)
	else:
		tree.resize(0)
	return ptr


static func _heap_remove(nval: PackedFloat64Array, nptr: PackedInt32Array, nidx: PackedInt32Array, tree: PackedInt32Array, nd: int) -> void:
	var i := nidx[nd]
	while i > 0:
		var p := (i - 1) >> 1
		_heap_swap(nidx, tree, p, i)
		i = p
	_heap_pop(nval, nptr, nidx, tree)


## Blender's BEAUTY split of a quad (BM_face_triangulate): its corners [a, b, c] twice.
func _quad_tris(p: PackedInt32Array) -> PackedInt32Array:
	var v1 := v[p[1]]
	var v2 := v[p[2]]
	var v3 := v[p[3]]
	var v4 := v[p[0]]
	var split24: bool
	# (is_quad_flip_v3: concave on either diagonal)
	var d12 := v1 - v2
	var d23 := v2 - v3
	var d34 := v3 - v4
	var d41 := v4 - v1
	if d12.cross(d23).dot(d34.cross(d41)) < 0.0:
		split24 = true
	elif d23.cross(d34).dot(d41.cross(d12)) < 0.0:
		split24 = false
	else:
		split24 = _rotate_beauty3(v1, v2, v3, v4) > 0.0
	if split24:
		return PackedInt32Array([p[0], p[1], p[2], p[0], p[2], p[3]])
	return PackedInt32Array([p[1], p[2], p[3], p[1], p[3], p[0]])


## BLI_polyfill_edge_calc_rotate_beauty__area (3D, degenerate not locked), worked in single precision step by step as
## Blender does: a rectangle's two diagonals tie, and which wins is down to its rounding.
static func _rotate_beauty3(v1: Vector3, v2: Vector3, v3: Vector3, v4: Vector3) -> float:
	v1 = _f3(v1)
	v2 = _f3(v2)
	v3 = _f3(v3)
	v4 = _f3(v4)
	var no := _f3add(_f3cross_tri(v2, v3, v4), _f3cross_tri(v2, v4, v1))
	var d := _f(_f(_f(no.x * no.x) + _f(no.y * no.y)) + _f(no.z * no.z))
	if not d > 1e-35:
		return 3.4028234e38
	var sc := _f(sqrt(d))
	var inv := _f(1.0 / sc)
	no = Vector3(_f(no.x * inv), _f(no.y * inv), _f(no.z * inv))
	var n1: Vector3
	var n2: Vector3
	var l2 := _f(_f(no.x * no.x) + _f(no.y * no.y))
	if l2 > 1.1920929e-7:
		var dd := _f(1.0 / _f(sqrt(l2)))
		n1 = Vector3(_f(no.y * dd), _f(-no.x * dd), 0.0)
		n2 = Vector3(_f(_f(no.y * n1.z) - _f(no.z * n1.y)), _f(_f(no.z * n1.x) - _f(no.x * n1.z)), _f(_f(no.x * n1.y) - _f(no.y * n1.x)))
	else:
		n1 = Vector3(-1.0 if no.z < 0.0 else 1.0, 0, 0)
		n2 = Vector3(0, 1, 0)
	var a := Vector2(_fdot(n1, v1), _fdot(n2, v1))
	var b := Vector2(_fdot(n1, v2), _fdot(n2, v2))
	var c := Vector2(_fdot(n1, v3), _fdot(n2, v3))
	var e := Vector2(_fdot(n1, v4), _fdot(n2, v4))
	var s1 := _sgn_eps(_f(_fcross2(b, c, e) / sc), 1e-5)
	var s2 := _sgn_eps(_f(_fcross2(b, e, a) / sc), 1e-5)
	if s1 + s2 == 0:
		return 3.4028234e38
	var a234 := _fcross2(b, c, e)
	var a241 := _fcross2(b, e, a)
	var a123 := _fcross2(a, b, c)
	var a134 := _fcross2(a, c, e)
	if (a123 >= 0.0) != (a134 >= 0.0) or absf(a123) <= 1e-12 or absf(a134) <= 1e-12:
		return 3.4028234e38
	if (a234 >= 0.0) != (a241 >= 0.0) or absf(a234) <= 1e-12 or absf(a241) <= 1e-12:
		return -3.4028234e38
	var l12 := _flen(a, b)
	var l23 := _flen(b, c)
	var l34 := _flen(c, e)
	var l41 := _flen(e, a)
	var l13 := _flen(a, c)
	var l24 := _flen(b, e)
	var f24 := _f(_f(absf(a234) / _f(_f(l23 + l34) + l24)) + _f(absf(a241) / _f(_f(l41 + l12) + l24)))
	var f13 := _f(_f(absf(a123) / _f(_f(l12 + l23) + l13)) + _f(absf(a134) / _f(_f(l34 + l41) + l13)))
	return _f(f24 - f13)


## (single-precision helpers: each operation rounded as a float would be)
static func _f(x: float) -> float:
	return PackedFloat32Array([x])[0]


static func _f3(p: Vector3) -> Vector3:
	return Vector3(_f(p.x), _f(p.y), _f(p.z))


static func _f3add(p: Vector3, q: Vector3) -> Vector3:
	return Vector3(_f(p.x + q.x), _f(p.y + q.y), _f(p.z + q.z))


static func _f3cross_tri(a: Vector3, b: Vector3, c: Vector3) -> Vector3:
	var n1 := Vector3(_f(a.x - b.x), _f(a.y - b.y), _f(a.z - b.z))
	var n2 := Vector3(_f(b.x - c.x), _f(b.y - c.y), _f(b.z - c.z))
	return Vector3(_f(_f(n1.y * n2.z) - _f(n1.z * n2.y)), _f(_f(n1.z * n2.x) - _f(n1.x * n2.z)), _f(_f(n1.x * n2.y) - _f(n1.y * n2.x)))


static func _fdot(n: Vector3, p: Vector3) -> float:
	return _f(_f(_f(n.x * p.x) + _f(n.y * p.y)) + _f(n.z * p.z))


static func _fcross2(a: Vector2, b: Vector2, c: Vector2) -> float:
	return _f(_f(_f(a.x - b.x) * _f(b.y - c.y)) + _f(_f(a.y - b.y) * _f(c.x - b.x)))


static func _flen(a: Vector2, b: Vector2) -> float:
	var dx := _f(a.x - b.x)
	var dy := _f(a.y - b.y)
	return _f(sqrt(_f(_f(dx * dx) + _f(dy * dy))))


static func _sgn_eps(x: float, eps: float) -> int:
	return 1 if x > eps else (-1 if x < -eps else 0)


## bmesh.ops.triangulate (all faces, or those listed) with its defaults: quads and n-gons both BEAUTY. (The kit's
## callers triangulate faces just made: an n-gon is taken as Blender takes a new face, its normal still zero.)
func triangulate(which: Variant = null) -> void:
	var sel = range(f.size()) if which == null else which
	var nf: Array = []
	var nm := PackedInt32Array()
	var ns := PackedByteArray()
	var pick := {}
	for i in sel:
		pick[i] = true
	for i in f.size():
		var k := (f[i] as PackedInt32Array).size()
		if not pick.has(i) or k == 3:
			nf.append(f[i])
			nm.append(fm[i])
			ns.append(fs[i])
			continue
		var t := _quad_tris(f[i]) if k == 4 else _ngon_tris(i, true, true)
		for j in range(0, t.size(), 3):
			nf.append(PackedInt32Array([t[j], t[j + 1], t[j + 2]]))
			nm.append(fm[i])
			ns.append(fs[i])
	f = nf
	fm = nm
	fs = ns


## bmesh.ops.subdivide_edges(edges=all, cuts=1, use_grid_fill=True) on a mesh of triangles and quads: every edge cut
## in half - a triangle into 4, a quad into 4 round a middle vertex.
func subdivide_edges() -> void:
	var mid := {}
	var nf: Array = []
	var nm := PackedInt32Array()
	var ns := PackedByteArray()
	for i in f.size():
		var p: PackedInt32Array = f[i]
		var k := p.size()
		var m := PackedInt32Array()
		for j in k:
			var a := p[j]
			var b := p[(j + 1) % k]
			var key := ek(a, b)
			if not mid.has(key):
				mid[key] = _interp_vert(a, b, 0.5)
				if sharp.has(key):
					sharp[ek(a, mid[key])] = true
					sharp[ek(mid[key], b)] = true
			m.append(mid[key])
		var parts: Array = []
		if k == 3:
			parts = [[p[0], m[0], m[2]], [m[0], p[1], m[1]], [m[2], m[1], p[2]], [m[0], m[1], m[2]]]
		elif k == 4:
			var c := add_vert(face_center(i))
			parts = [[p[0], m[0], c, m[3]], [m[0], p[1], m[1], c], [c, m[1], p[2], m[2]], [m[3], c, m[2], p[3]]]
		else:
			var q := PackedInt32Array()
			for j in k:
				q.append(p[j])
				q.append(m[j])
			parts = [q]
		for q in parts:
			nf.append(PackedInt32Array(q))
			nm.append(fm[i])
			ns.append(fs[i])
	f = nf
	fm = nm
	fs = ns


## A new vertex between a and b (at t), its group weights mixed.
func _interp_vert(a: int, b: int, t: float) -> int:
	v.append(v[a].lerp(v[b], t))
	for g in groups:
		var w: PackedFloat32Array = groups[g]
		w.append(lerpf(w[a], w[b], t))
		groups[g] = w
	return v.size() - 1


## bmesh.ops.delete(context="VERTS"): the vertices and every face using them gone.
func delete_verts(idx) -> void:
	var gone := PackedByteArray()
	gone.resize(v.size())
	for i in idx:
		gone[i] = 1
	var keep: Array = []
	for i in f.size():
		var ok := true
		for j in (f[i] as PackedInt32Array):
			if gone[j]:
				ok = false
				break
		if ok:
			keep.append(i)
	_keep_faces(keep)
	_compact(gone)


## bmesh.ops.delete(context="FACES"): the faces gone (and vertices left with none).
func delete_faces(idx) -> void:
	var gone := {}
	for i in idx:
		gone[i] = true
	var keep: Array = []
	for i in f.size():
		if not gone.has(i):
			keep.append(i)
	_keep_faces(keep)
	remove_loose()


func _keep_faces(keep: Array) -> void:
	var nf: Array = []
	var nm := PackedInt32Array()
	var ns := PackedByteArray()
	for i in keep:
		nf.append(f[i])
		nm.append(fm[i])
		ns.append(fs[i])
	f = nf
	fm = nm
	fs = ns


## Vertices no face uses removed.
func remove_loose() -> void:
	var used := PackedByteArray()
	used.resize(v.size())
	for p in f:
		for j in (p as PackedInt32Array):
			used[j] = 1
	var gone := PackedByteArray()
	gone.resize(v.size())
	for i in v.size():
		gone[i] = 1 - used[i]
	_compact(gone)


## The vertices flagged in `gone` removed (no face may use them), the rest renumbered.
func _compact(gone: PackedByteArray) -> void:
	var remap := PackedInt32Array()
	remap.resize(v.size())
	var nv := PackedVector3Array()
	var ng := {}
	for g in groups:
		ng[g] = PackedFloat32Array()
	for i in v.size():
		if gone[i]:
			remap[i] = -1
			continue
		remap[i] = nv.size()
		nv.append(v[i])
		for g in groups:
			(ng[g] as PackedFloat32Array).append((groups[g] as PackedFloat32Array)[i])
	v = nv
	groups = ng
	for i in f.size():
		var p: PackedInt32Array = f[i]
		for j in p.size():
			p[j] = remap[p[j]]
		f[i] = p
	var ns := {}
	for key in sharp:
		var a: int = remap[key >> 32]
		var b: int = remap[key & 0xFFFFFFFF]
		if a >= 0 and b >= 0:
			ns[ek(a, b)] = true
	sharp = ns


## bmesh.ops.bisect_plane(geom=everything, dist, plane_co, plane_no): every face crossing the plane cut along it (new
## vertices on the edges it crosses, their weights mixed).
func bisect_plane(co: Vector3, no: Vector3, dist := 1e-5) -> void:
	var nv := v.size()
	var d := PackedFloat32Array()
	d.resize(nv)
	var side := PackedInt32Array()
	side.resize(nv)
	for i in nv:
		var x := (v[i] - co).dot(no)
		d[i] = x
		side[i] = 0 if absf(x) < dist else (1 if x > 0.0 else -1)
	var cut := {}
	var nf := f.size()
	for i in nf:
		var p: PackedInt32Array = f[i]
		var k := p.size()
		var loop := PackedInt32Array()
		var on := PackedByteArray()
		for j in k:
			var a := p[j]
			var b := p[(j + 1) % k]
			loop.append(a)
			on.append(1 if side[a] == 0 else 0)
			if side[a] * side[b] < 0:
				var key := ek(a, b)
				if not cut.has(key):
					var m := _interp_vert(a, b, d[a] / (d[a] - d[b]))
					cut[key] = m
					if sharp.has(key):
						sharp[ek(a, m)] = true
						sharp[ek(m, b)] = true
				loop.append(cut[key])
				on.append(1)
		var ons := PackedInt32Array()
		for j in loop.size():
			if on[j]:
				ons.append(j)
		if ons.size() == 2 and (ons[1] - ons[0]) > 1 and (ons[1] - ons[0]) < loop.size() - 1:
			var f1 := loop.slice(ons[0], ons[1] + 1)
			var f2 := loop.slice(ons[1])
			f2.append_array(loop.slice(0, ons[0] + 1))
			f[i] = f1
			add_face(f2, fm[i], fs[i] == 1)
		else:
			f[i] = loop


## bmesh.ops.split_edges: the edges' vertices doubled so each side of the edges has its own (the edges become seams).
func split_edges(keys) -> void:
	var cutk := {}
	for key in keys:
		cutk[key] = true
	var touched := {}
	for key in cutk:
		touched[key >> 32] = true
		touched[key & 0xFFFFFFFF] = true
	# (each touched vertex: its face corners grouped by the faces' edges not being cut - each group its own copy)
	var corners := {}         # vertex -> [[face, slot] ...]
	for i in f.size():
		var p: PackedInt32Array = f[i]
		for j in p.size():
			if touched.has(p[j]):
				if not corners.has(p[j]):
					corners[p[j]] = []
				(corners[p[j]] as Array).append(Vector2i(i, j))
	for vi in corners:
		var cs: Array = corners[vi]
		var par := range(cs.size())
		for x in cs.size():
			for y in range(x + 1, cs.size()):
				if _corners_joined(cs[x], cs[y], vi, cutk):
					var rx := _uf(par, x)
					var ry := _uf(par, y)
					if rx != ry:
						par[rx] = ry
		var copy_of := {}
		for x in cs.size():
			var r := _uf(par, x)
			if copy_of.is_empty():
				copy_of[r] = vi
			elif not copy_of.has(r):
				copy_of[r] = _interp_vert(vi, vi, 0.0)
			var c: Vector2i = cs[x]
			var p: PackedInt32Array = f[c.x]
			p[c.y] = copy_of[r]
			f[c.x] = p


func _uf(par: Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


func _corners_joined(a: Vector2i, b: Vector2i, vi: int, cutk: Dictionary) -> bool:
	var pa: PackedInt32Array = f[a.x]
	var pb: PackedInt32Array = f[b.x]
	var na := [pa[(a.y + 1) % pa.size()], pa[(a.y - 1 + pa.size()) % pa.size()]]
	var nb := [pb[(b.y + 1) % pb.size()], pb[(b.y - 1 + pb.size()) % pb.size()]]
	for x in na:
		if x in nb and not cutk.has(ek(vi, x)):
			return true
	return false


## Joins `o` into this mesh (its material slots matched by key, added if new; its groups kept).
func append(o) -> void:
	var base := v.size()
	var slot := PackedInt32Array()
	for m in o.mats:
		var at := mats.find(m)
		if at < 0:
			mats.append(m)
			at = mats.size() - 1
		slot.append(at)
	for g in o.groups:
		if not groups.has(g):
			var w := PackedFloat32Array()
			w.resize(base)
			groups[g] = w
	v.append_array(o.v)
	for g in groups:
		var w: PackedFloat32Array = groups[g]
		if o.groups.has(g):
			w.append_array(o.groups[g])
		else:
			var z := PackedFloat32Array()
			z.resize(o.v.size())
			w.append_array(z)
		groups[g] = w
	for i in o.f.size():
		var p: PackedInt32Array = (o.f[i] as PackedInt32Array).duplicate()
		for j in p.size():
			p[j] += base
		f.append(p)
		fm.append(slot[o.fm[i]] if o.fm[i] < slot.size() else 0)
		fs.append(o.fs[i])
	for key in o.sharp:
		sharp[ek((key >> 32) + base, (key & 0xFFFFFFFF) + base)] = true


## Every vertex in the group `name` at weight w (made if missing).
func set_group(name: String, w: float) -> void:
	var a := PackedFloat32Array()
	a.resize(v.size())
	a.fill(w)
	groups[name] = a


# ---------------------------------------------------------------- vertex normals

## Each vertex's normal: its faces' normals weighted by their corners' angles (Blender's vertex normals).
func vert_normals() -> PackedVector3Array:
	var out := PackedVector3Array()
	out.resize(v.size())
	for i in f.size():
		var n := face_normal(i)
		var p: PackedInt32Array = f[i]
		var k := p.size()
		for j in k:
			var a := v[p[(j - 1 + k) % k]]
			var b := v[p[j]]
			var c := v[p[(j + 1) % k]]
			out[p[j]] += n * (a - b).angle_to(c - b)
	for i in out.size():
		out[i] = out[i].normalized()
	return out


# ---------------------------------------------------------------- modifiers

## The Solidify modifier (simple, rim on): the surface given thickness `thick` - `offset` -1 inward (against the
## normals) .. 0 centred .. 1 outward; the other side's faces turned, their material slot moved by `mat_offset`.
func solidify(thick: float, offset := -1.0, mat_offset := 0, rim := true):
	var vn := vert_normals()
	var n := v.size()
	var out = blank()
	out.mats = mats.duplicate()
	var hi := thick * (offset + 1.0) * 0.5
	var lo := thick * (offset - 1.0) * 0.5
	for i in n:
		out.v.append(v[i] + vn[i] * hi)
	for i in n:
		out.v.append(v[i] + vn[i] * lo)
	for g in groups:
		var w: PackedFloat32Array = (groups[g] as PackedFloat32Array).duplicate()
		w.append_array(groups[g])
		out.groups[g] = w
	var top_mat := mats.size() - 1
	for i in f.size():
		out.add_face((f[i] as PackedInt32Array).duplicate(), fm[i], fs[i] == 1)
	for i in f.size():
		var p: PackedInt32Array = (f[i] as PackedInt32Array).duplicate()
		p.reverse()
		for j in p.size():
			p[j] += n
		out.add_face(p, mini(fm[i] + mat_offset, top_mat), fs[i] == 1)
	for key in sharp:
		out.sharp[key] = true
		out.sharp[ek((key >> 32) + n, (key & 0xFFFFFFFF) + n)] = true
	if rim:
		var ef := edge_faces()
		for i in f.size():
			var p: PackedInt32Array = f[i]
			var k := p.size()
			for j in k:
				var a := p[j]
				var b := p[(j + 1) % k]
				if (ef[ek(a, b)] as Array).size() == 1:
					out.add_face(PackedInt32Array([b, a, a + n, b + n]), fm[i], fs[i] == 1)
	return out


## The Bevel modifier (offset width, `seg` segments 1 or 2, a round profile; edges whose faces meet at more than
## `angle_deg` bevelled; overlaps clamped): on a closed mesh of vertices with 3 edges each - boxes, plates. Returns a
## new mesh. Where 2 of a vertex's 3 edges are bevelled their profiles are welded; where 1, the others are slid along.
func bevel(width: float, seg := 2, angle_deg := 35.0):
	var nf := f.size()
	var fn := PackedVector3Array()
	for i in nf:
		fn.append(face_normal(i))
	var ef := edge_faces()
	var lim := deg_to_rad(angle_deg)
	var bev := {}
	for key in ef:
		var fl: Array = ef[key]
		if fl.size() == 2 and fn[fl[0]].angle_to(fn[fl[1]]) > lim:
			bev[key] = true
	if bev.is_empty() or width <= 0.0:
		return copy()
	var nv := v.size()
	# the vertices' faces (corners): vertex -> [Vector2i(face, slot)]
	var vc: Array = []
	vc.resize(nv)
	for i in nv:
		vc[i] = []
	for i in nf:
		var p: PackedInt32Array = f[i]
		for j in p.size():
			(vc[p[j]] as Array).append(Vector2i(i, j))
	var bevv := PackedByteArray()
	bevv.resize(nv)
	for key in bev:
		bevv[key >> 32] = 1
		bevv[key & 0xFFFFFFFF] = 1
	# (clamp: no more than half any edge at a bevelled vertex)
	var w := width
	for key in ef:
		var a: int = key >> 32
		var b: int = key & 0xFFFFFFFF
		if bevv[a] or bevv[b]:
			w = minf(w, v[a].distance_to(v[b]) * 0.5)
	var out = blank()
	out.mats = mats.duplicate()
	out.v = v.duplicate()
	var ok := PackedByteArray()      # (a vertex the bevel handles: 3 faces, closed round it)
	ok.resize(nv)
	for i in nv:
		ok[i] = 1 if bevv[i] and (vc[i] as Array).size() == 3 else 0
	var cpt := {}                    # Vector2i(face, slot) -> the corner's new vertex
	var epts := {}                   # directed (v << 32 | other) -> [sum, count, index] for points slid along an edge
	for i in nv:
		if not bevv[i]:
			continue
		for c in vc[i]:
			var p: PackedInt32Array = f[c.x]
			var k := p.size()
			var pv := p[(c.y - 1 + k) % k]
			var nx := p[(c.y + 1) % k]
			if not ok[i]:
				cpt[c] = i
				continue
			var bi := bev.has(ek(pv, i))
			var bo := bev.has(ek(i, nx))
			var n := fn[c.x]
			var dP := (v[pv] - v[i]).normalized()
			var dN := (v[nx] - v[i]).normalized()
			var in_out := n.cross(dN)
			var in_in := n.cross(-dP)
			if bi and bo:
				var s := w / _nz(dP.dot(in_out))
				var t := w / _nz(dN.dot(in_in))
				cpt[c] = out.add_vert(v[i] + dP * s + dN * t)
			elif bo:
				_edge_pt(epts, i, pv, v[i] + dP * (w / _nz(dP.dot(in_out))))
			elif bi:
				_edge_pt(epts, i, nx, v[i] + dN * (w / _nz(dN.dot(in_in))))
	for key in epts:
		var e: Array = epts[key]
		e[2] = out.add_vert(e[0] / e[1])
	for i in nv:
		if not ok[i]:
			continue
		for c in vc[i]:
			if cpt.has(c):
				continue
			var p: PackedInt32Array = f[c.x]
			var k := p.size()
			var pv := p[(c.y - 1 + k) % k]
			var nx := p[(c.y + 1) % k]
			if bev.has(ek(i, nx)):
				cpt[c] = epts[(i << 32) | pv][2]
			elif bev.has(ek(pv, i)):
				cpt[c] = epts[(i << 32) | nx][2]
	# the profiles' middles (2 segments): between two corner points at a vertex, round the corner of the edge
	var mids := {}                   # ek(pointA, pointB) -> [sum, count, index]
	var strips: Array = []           # [face A corner a, A b, B a, B b, edge a, edge b, face A]
	var dmap := {}
	for i in nf:
		var p: PackedInt32Array = f[i]
		var k := p.size()
		for j in k:
			dmap[(p[j] << 32) | p[(j + 1) % k]] = Vector2i(i, j)
	for key in bev:
		var a: int = key >> 32
		var b: int = key & 0xFFFFFFFF
		var ca: Vector2i = dmap[(a << 32) | b]          # face A: a -> b
		var cb: Vector2i = dmap[(b << 32) | a]          # face B: b -> a
		var pa := f[ca.x] as PackedInt32Array
		var pb := f[cb.x] as PackedInt32Array
		var la: int = cpt.get(ca, a)
		var lb: int = cpt.get(Vector2i(ca.x, (ca.y + 1) % pa.size()), b)
		var rb: int = cpt.get(cb, b)
		var ra: int = cpt.get(Vector2i(cb.x, (cb.y + 1) % pb.size()), a)
		if seg >= 2:
			_mid(mids, out, la, ra, v[a], v[b])
			_mid(mids, out, lb, rb, v[b], v[a])
		strips.append([la, lb, ra, rb, ca.x])
	for key in mids:
		var m: Array = mids[key]
		out.v[m[2]] = m[0] / m[1]
	# the faces: the old ones with their corners moved in
	for i in nf:
		var p: PackedInt32Array = f[i]
		var k := p.size()
		var q := PackedInt32Array()
		for j in k:
			var c := Vector2i(i, j)
			if cpt.has(c):
				q.append(cpt[c])
			elif bevv[p[j]] and ok[p[j]]:
				# (the face across a vertex with one bevelled edge: the profile's end runs through it)
				var pv := p[(j - 1 + k) % k]
				var nx := p[(j + 1) % k]
				var e0: int = epts[(p[j] << 32) | pv][2]
				var e1: int = epts[(p[j] << 32) | nx][2]
				q.append(e0)
				if mids.has(ek(e0, e1)):
					q.append(mids[ek(e0, e1)][2])
				q.append(e1)
			else:
				q.append(p[j])
		_add_clean(out, q, fm[i], fs[i] == 1)
	# the strips along the bevelled edges
	for s in strips:
		var la: int = s[0]
		var lb: int = s[1]
		var ra: int = s[2]
		var rb: int = s[3]
		var fi: int = s[4]
		if seg >= 2:
			var ma: int = mids[ek(la, ra)][2] if mids.has(ek(la, ra)) else la
			var mb: int = mids[ek(lb, rb)][2] if mids.has(ek(lb, rb)) else lb
			_add_clean(out, PackedInt32Array([lb, la, ma, mb]), fm[fi], fs[fi] == 1)
			_add_clean(out, PackedInt32Array([mb, ma, ra, rb]), fm[fi], fs[fi] == 1)
		else:
			_add_clean(out, PackedInt32Array([lb, la, ra, rb]), fm[fi], fs[fi] == 1)
	# the corners where three bevelled edges meet
	for i in nv:
		if not ok[i]:
			continue
		var cs: Array = vc[i]
		var all3 := true
		for c in cs:
			var p: PackedInt32Array = f[c.x]
			var k := p.size()
			if not (bev.has(ek(p[(c.y - 1 + k) % k], i)) and bev.has(ek(i, p[(c.y + 1) % k]))):
				all3 = false
		if not all3:
			continue
		if seg >= 2:
			# Blender's corner: when it passes for a cube's (tri_corner_test), the unit cube's corner - a sphere's eighth -
			# mapped onto the three corner points and the vertex (make_unit_cube_map); else the centre pulled from the
			# corner points' centroid towards the vertex by the profile's fullness (adj_vmesh, 0.559 for 2 segments)
			var cube := _tri_corner(i, cs, fn, ef)
			var csum := Vector3()
			for c in cs:
				csum += out.v[cpt[c]]
			var vd := v[i]
			var ctr: Vector3
			if cube:
				ctr = csum * (0.5 - 0.5 / sqrt(3.0)) + vd * (0.5 * sqrt(3.0) - 0.5)
			else:
				var cen := csum / 3.0
				ctr = cen + (vd - cen) * 0.559
			var x: int = out.add_vert(ctr)
			for c in cs:
				var p: PackedInt32Array = f[c.x]
				var k := p.size()
				var pv := p[(c.y - 1 + k) % k]
				var nx := p[(c.y + 1) % k]
				var cp: int = cpt[c]
				# (the corner point's neighbours: across its out edge and its in edge)
				var c_out: Vector2i = dmap[(nx << 32) | i]
				var c_in: Vector2i = dmap[(i << 32) | pv]
				var po := f[c_out.x] as PackedInt32Array
				var m_out: int = mids[ek(cp, cpt[Vector2i(c_out.x, (c_out.y + 1) % po.size())])][2]
				var m_in: int = mids[ek(cp, cpt[c_in])][2]
				if cube:
					# (the profile's middle from the cube's map too: (vd - the third point) / sqrt 2 + (sum - vd) / 2)
					var third: Vector3 = csum - out.v[cp] - out.v[cpt[c_in]]
					out.v[m_in] = (vd - third) / sqrt(2.0) + (csum - vd) * 0.5
				_add_clean(out, PackedInt32Array([cp, m_in, x, m_out]), fm[c.x], fs[c.x] == 1)
		else:
			# (one segment: a triangle of the corner points, each face then the one across its in edge)
			var tri := PackedInt32Array()
			var c: Vector2i = cs[0]
			for _n in 3:
				tri.append(cpt[c])
				var p: PackedInt32Array = f[c.x]
				var pv := p[(c.y - 1 + p.size()) % p.size()]
				c = dmap[(i << 32) | pv]
			_add_clean(out, tri, fm[cs[0].x], fs[cs[0].x] == 1)
	out.remove_loose()
	return out


## bmesh_bevel's tri_corner_test for a vertex of three bevelled edges: the faces' angles across them (signed: concave
## negative) none under 45 or over 135 degrees, and summing to within 45 degrees of 270.
func _tri_corner(i: int, cs: Array, fn: PackedVector3Array, ef: Dictionary) -> bool:
	var tot := 0.0
	for c in cs:
		var p: PackedInt32Array = f[c.x]
		var nx := p[(c.y + 1) % p.size()]
		var fl: Array = ef[ek(i, nx)]
		var a := fn[fl[0]].angle_to(fn[fl[1]])
		if (face_center(fl[1]) - face_center(fl[0])).dot(fn[fl[0]]) > 0.0:
			a = -a
		if absf(a) <= PI / 4.0 or absf(a) >= 3.0 * PI / 4.0:
			return false
		tot += a
	return absf(absf(tot) - 1.5 * PI) <= PI / 4.0


static func _nz(x: float) -> float:
	return x if absf(x) > 1e-6 else (1e-6 if x >= 0.0 else -1e-6)


func _edge_pt(epts: Dictionary, i: int, other: int, p: Vector3) -> void:
	var key := (i << 32) | other
	if epts.has(key):
		var e: Array = epts[key]
		e[0] += p
		e[1] += 1
	else:
		epts[key] = [p, 1, -1]


## The middle of the round profile from corner point a to b at the vertex `at` (the edge running on to `to`): an arc
## tangent to both faces (a quarter of a superellipse in the parallelogram a - corner - b).
func _mid(mids: Dictionary, out, a: int, b: int, at: Vector3, to: Vector3) -> void:
	if a == b:
		return
	var pa: Vector3 = out.v[a]
	var pb: Vector3 = out.v[b]
	var d := (to - at).normalized()
	var m := (pa + pb) * 0.5
	var corner := at + d * (m - at).dot(d)
	var o := pa + pb - corner
	var p := o + ((pa - o) + (pb - o)) * (1.0 / sqrt(2.0))
	var key := ek(a, b)
	if mids.has(key):
		var e: Array = mids[key]
		e[0] += p
		e[1] += 1
	else:
		mids[key] = [p, 1, out.add_vert(p)]


func _add_clean(out, q: PackedInt32Array, mat: int, smooth: bool) -> void:
	var r := PackedInt32Array()
	for x in q:
		if r.is_empty() or r[r.size() - 1] != x:
			r.append(x)
	while r.size() > 1 and r[0] == r[r.size() - 1]:
		r.remove_at(r.size() - 1)
	if r.size() >= 3:
		out.add_face(r, mat, smooth)


## The Shrinkwrap modifier (project, along the object's local `axis` both ways, onto `target` - a mesh in world space;
## on its surface, `offset` back toward where each vertex came from). This mesh is in its object's space, `xf` its
## matrix. Moves the vertices that hit; returns the ones that missed.
func shrinkwrap_project(xf: Transform3D, axis: Vector3, target, offset: float) -> PackedInt32Array:
	var dir := (xf.basis * axis).normalized()
	var ax := dir.cross(Vector3(1, 0, 0) if absf(dir.x) < 0.9 else Vector3(0, 1, 0)).normalized()
	var ay := dir.cross(ax)
	var inv := xf.affine_inverse()
	var n := v.size()
	var wp := PackedVector3Array()
	wp.resize(n)
	var lo := Vector2(INF, INF)
	var hi := Vector2(-INF, -INF)
	for i in n:
		var p := xf * v[i]
		wp[i] = p
		var q := Vector2(p.dot(ax), p.dot(ay))
		lo = lo.min(q)
		hi = hi.max(q)
	lo -= Vector2(1e-4, 1e-4)
	hi += Vector2(1e-4, 1e-4)
	# the target's triangles, seen along the ray: those over the vertices' box, in a grid
	var G := 12
	var cell := (hi - lo) / G
	cell = cell.max(Vector2(1e-6, 1e-6))
	var grid: Array = []
	grid.resize(G * G)
	for i in G * G:
		grid[i] = PackedInt32Array()
	var t2 := PackedVector2Array()
	var td := PackedFloat32Array()
	var tc := 0
	for i in target.f.size():
		var tri: PackedInt32Array = target.face_tris(i)
		for j in range(0, tri.size(), 3):
			var a: Vector3 = target.v[tri[j]]
			var b: Vector3 = target.v[tri[j + 1]]
			var c: Vector3 = target.v[tri[j + 2]]
			var qa := Vector2(a.dot(ax), a.dot(ay))
			var qb := Vector2(b.dot(ax), b.dot(ay))
			var qc := Vector2(c.dot(ax), c.dot(ay))
			var mn := qa.min(qb).min(qc)
			var mx := qa.max(qb).max(qc)
			if mx.x < lo.x or mx.y < lo.y or mn.x > hi.x or mn.y > hi.y:
				continue
			t2.append_array([qa, qb, qc])
			td.append_array([a.dot(dir), b.dot(dir), c.dot(dir)])
			var x0 := clampi(int((mn.x - lo.x) / cell.x), 0, G - 1)
			var x1 := clampi(int((mx.x - lo.x) / cell.x), 0, G - 1)
			var y0 := clampi(int((mn.y - lo.y) / cell.y), 0, G - 1)
			var y1 := clampi(int((mx.y - lo.y) / cell.y), 0, G - 1)
			for gy in range(y0, y1 + 1):
				for gx in range(x0, x1 + 1):
					var gl: PackedInt32Array = grid[gy * G + gx]
					gl.append(tc)
					grid[gy * G + gx] = gl
			tc += 1
	var missed := PackedInt32Array()
	for i in n:
		var p := wp[i]
		var q := Vector2(p.dot(ax), p.dot(ay))
		var pd := p.dot(dir)
		var gx := clampi(int((q.x - lo.x) / cell.x), 0, G - 1)
		var gy := clampi(int((q.y - lo.y) / cell.y), 0, G - 1)
		var best := INF
		var bd := 0.0
		for t in (grid[gy * G + gx] as PackedInt32Array):
			var a := t2[t * 3]
			var b := t2[t * 3 + 1]
			var c := t2[t * 3 + 2]
			var den := (b - a).cross(c - a)
			if absf(den) < 1e-18:
				continue
			var l1 := (q - a).cross(c - a) / den
			var l2 := (b - a).cross(q - a) / den
			var l0 := 1.0 - l1 - l2
			if l0 < -1e-7 or l1 < -1e-7 or l2 < -1e-7:
				continue
			var hd := td[t * 3] * l0 + td[t * 3 + 1] * l1 + td[t * 3 + 2] * l2
			if absf(hd - pd) < best:
				best = absf(hd - pd)
				bd = hd
		if best == INF:
			missed.append(i)
			continue
		var hit := p + dir * (bd - pd)
		var back := p - hit
		var np := hit + (back / back.length() * offset if back.length() > 1e-7 else -dir * offset)
		v[i] = inv * np
	return missed


# ---------------------------------------------------------------- output

## The mesh as the game draws it: {material slot key: {"vertex", "normal", "index", "bones", "weights"}} - smooth
## faces sharing a vertex where they meet (their normals angle-weighted, split at sharp edges and at flat faces), flat
## faces a vertex a corner each (as Blender's glTF export wrote them). `bone_index` (bone name -> skeleton index):
## each vertex's 4 heaviest groups, normalised (none if empty). `godot`: in Godot's axes ((x, y, z) -> (x, z, -y)) and
## winding (clockwise front faces).
func surfaces(bone_index: Dictionary = {}, godot := false) -> Dictionary:
	var nf := f.size()
	var nv := v.size()
	var fn := PackedVector3Array()
	fn.resize(nf)
	for i in nf:
		fn[i] = face_normal(i)
	# which vertices need their corners grouped into fans (a sharp edge, or flat and smooth faces both)
	var has_s := PackedByteArray()
	has_s.resize(nv)
	var has_f := PackedByteArray()
	has_f.resize(nv)
	for i in nf:
		var p: PackedInt32Array = f[i]
		if fs[i]:
			for j in p:
				has_s[j] = 1
		else:
			for j in p:
				has_f[j] = 1
	var cx := PackedByteArray()
	cx.resize(nv)
	for i in nv:
		cx[i] = 1 if has_s[i] and has_f[i] else 0
	for key in sharp:
		cx[key >> 32] = 1
		cx[key & 0xFFFFFFFF] = 1
	# corners
	var fstart := PackedInt32Array()
	fstart.resize(nf + 1)
	var nc := 0
	for i in nf:
		fstart[i] = nc
		nc += (f[i] as PackedInt32Array).size()
	fstart[nf] = nc
	var fan := PackedInt32Array()       # each corner's normal group: smooth corners of a simple vertex: the vertex
	fan.resize(nc)
	var cw := PackedFloat32Array()       # each corner's angle
	cw.resize(nc)
	var dmap := {}
	var flat_of := {}
	for i in nf:
		var p: PackedInt32Array = f[i]
		var k := p.size()
		var b0 := fstart[i]
		for j in k:
			var a := v[p[(j - 1 + k) % k]]
			var b := v[p[j]]
			var c := v[p[(j + 1) % k]]
			cw[b0 + j] = (a - b).angle_to(c - b)
			if fs[i]:
				fan[b0 + j] = p[j]
				if cx[p[j]] or cx[p[(j + 1) % k]]:
					dmap[(p[j] << 32) | p[(j + 1) % k]] = b0 + j
			else:
				# flat: the face's normal; corners of one vertex with the same normal (rounded to 4 digits, as the
				# exporter does) share a vertex, else each its own
				var fk := Vector4i(p[j], roundi(fn[i].x * 10000.0), roundi(fn[i].y * 10000.0), roundi(fn[i].z * 10000.0))
				var fg: int = flat_of.get(fk, -1)
				if fg < 0:
					fg = nv + b0 + j
					flat_of[fk] = fg
				fan[b0 + j] = fg
	# complex vertices: smooth corners joined across their edges that aren't sharp (union-find over corners)
	if not dmap.is_empty():
		var par := PackedInt32Array()
		par.resize(nc)
		for c in nc:
			par[c] = c
		for i in nf:
			if not fs[i]:
				continue
			var p: PackedInt32Array = f[i]
			var k := p.size()
			var b0 := fstart[i]
			for j in k:
				var a := p[j]
				if not cx[a]:
					continue
				var b := p[(j + 1) % k]
				if sharp.has(ek(a, b)):
					continue
				var o: int = dmap.get((b << 32) | a, -1)      # the corner of b in the face across a -> b
				if o < 0:
					continue
				# that face's corner at a: the one after o
				var of := _face_of(fstart, o)
				var ok := fstart[of + 1] - fstart[of]
				var oa := fstart[of] + (o - fstart[of] + 1) % ok
				var r1 := _ufp(par, b0 + j)
				var r2 := _ufp(par, oa)
				if r1 != r2:
					par[r1] = r2
		for i in nf:
			if not fs[i]:
				continue
			var p: PackedInt32Array = f[i]
			var b0 := fstart[i]
			for j in p.size():
				if cx[p[j]]:
					fan[b0 + j] = nv + nc + _ufp(par, b0 + j)
	# each group's normal
	var gn := {}
	var vn := PackedVector3Array()
	vn.resize(nv)
	for i in nf:
		var b0 := fstart[i]
		var p: PackedInt32Array = f[i]
		for j in p.size():
			var g := fan[b0 + j]
			if g < nv:
				vn[g] += fn[i] * cw[b0 + j]
			elif fs[i]:
				gn[g] = gn.get(g, Vector3()) + fn[i] * cw[b0 + j]
	# the surfaces
	var out := {}
	var idx_of := {}          # (group, slot) -> output index
	var bone_cache := {}
	var gnames: Array = groups.keys()
	for i in nf:
		var slot := fm[i]
		var key: String = mats[slot] if slot < mats.size() else ""
		if not out.has(key):
			out[key] = {"vertex": PackedVector3Array(), "normal": PackedVector3Array(), "index": PackedInt32Array(),
				"bones": PackedInt32Array(), "weights": PackedFloat32Array()}
		var s: Dictionary = out[key]
		var p: PackedInt32Array = f[i]
		var b0 := fstart[i]
		var loc := PackedInt32Array()
		for j in p.size():
			var g := fan[b0 + j]
			var gk := g * 64 + slot
			var oi: int = idx_of.get(gk, -1)
			if oi < 0:
				var nr: Vector3
				if g < nv:
					nr = vn[g].normalized()
				elif fs[i]:
					nr = (gn[g] as Vector3).normalized()
				else:
					nr = fn[i]
				var pos := v[p[j]]
				if godot:
					pos = Vector3(pos.x, pos.z, -pos.y)
					nr = Vector3(nr.x, nr.z, -nr.y)
				oi = (s["vertex"] as PackedVector3Array).size()
				s["vertex"].append(pos)
				s["normal"].append(nr)
				if not bone_index.is_empty():
					var bw: Array = bone_cache.get(p[j], [])
					if bw.is_empty():
						bw = _bone_weights(p[j], gnames, bone_index)
						bone_cache[p[j]] = bw
					s["bones"].append_array(bw[0])
					s["weights"].append_array(bw[1])
				idx_of[gk] = oi
			loc.append(oi)
		var tri := face_tris(i)
		# (face_tris gives vertex indices: map them through the face's corners)
		var at := {}
		for j in p.size():
			at[p[j]] = loc[j]
		var ind: PackedInt32Array = s["index"]
		for t in range(0, tri.size(), 3):
			if godot:
				ind.append_array([at[tri[t]], at[tri[t + 2]], at[tri[t + 1]]])
			else:
				ind.append_array([at[tri[t]], at[tri[t + 1]], at[tri[t + 2]]])
		s["index"] = ind
	return out


func _face_of(fstart: PackedInt32Array, c: int) -> int:
	return fstart.bsearch(c, false) - 1


static func _ufp(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


func _bone_weights(vi: int, gnames: Array, bone_index: Dictionary) -> Array:
	var ws: Array = []
	for g in gnames:
		if not bone_index.has(g):
			continue
		var w: float = (groups[g] as PackedFloat32Array)[vi]
		if w > 1e-6:
			ws.append([w, bone_index[g]])
	ws.sort_custom(func(a, b): return a[0] > b[0])
	var bo := PackedInt32Array([0, 0, 0, 0])
	var we := PackedFloat32Array([0.0, 0.0, 0.0, 0.0])
	var tot := 0.0
	for k in mini(4, ws.size()):
		tot += ws[k][0]
	for k in mini(4, ws.size()):
		bo[k] = ws[k][1]
		we[k] = ws[k][0] / tot
	if ws.is_empty():
		we[0] = 1.0
	return [bo, we]


## Its corners' box: [min, max] (only the vertices faces use).
func bounds() -> AABB:
	var first := true
	var box := AABB()
	for p in f:
		for j in (p as PackedInt32Array):
			if first:
				box = AABB(v[j], Vector3())
				first = false
			else:
				box = box.expand(v[j])
	return box
