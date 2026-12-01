class_name FloraLook
extends RefCounted
## The plants' look: every species a fixed set of ECurve models (art/models/flora/<design>[_<n>].glb - MODELS), made in
## Morpheas's ECurves, read here as the game needs them, and the finishes their solids are made with (kept in the
## models: ECurves makes a solid again with its finish after an edit, the game reads what it saved).
##
## A model's solids and what they are to the game (its finish's arguments - "part"):
##   - wood (wood()): a stem, trunk, limb or twig - a loft through circles (its sections, each its radius); lobed and
##     twisted where gnarled, its bark streaked or mottled. "body" (the trunk, the big limbs), "branch" (a small limb -
##     depth 0 or 1: it goes with distance), "twig" (in a clump of leaves - "clump" names it).
##   - crown clumps (clump()): an ellipse's half revolved - lumpy, shaded as one crown ("cc", "cr": the crown's centre
##     and radii). "clump": the far crown's clumps (they grow as the leaves go), else part of the body (a shrub's mounds).
##   - leaf cards (cards()): rectangles filled - each one cut into leaves by the shader (its type: CARD_*). "cards": each
##     card a part of its own (it goes with its twig - the nearest of its clump's).
##   - flat leafy bits (leaves()): blades, low leaves, sprays, petals, fronds - filled outlines or lofted strips.
##   - a cup of petals (cup(): a cone revolved, notched), a spire's column (lathe(): a profile revolved, ruffled, leaning).
## The vertex data flora.gdshaderinc reads: COLOR (sRGB), UV.x the glow (> 0.9: rigid), UV.y how far it sways, UV2.x 1
## on leaves (3 + u / 5 + u a card - pale beneath -, UV2.y -(1 + 2 type + v)), UV2.y > 0 a fade distance.
## Paints: a solid whose arguments say "paint" ("leaf" / "bark") and its "base" colour is recoloured for the planet it
## grows on (CosmosFlora: Greece's tint, an alien world's hue) - its shading kept (recoloured()).
##   var p := FloraLook.plant("olive", 0)   # (any thread) {arrays, el, els, paints, cards, glow}

const DIR := "res://art/models/flora/"
## Each design's models (how many variants): a planet picks one of each species it grows.
const MODELS := {
	"olive": 2, "cypress": 2, "stone_pine": 2, "aleppo_pine": 2, "plane": 2, "oak": 2, "carob": 2, "fig": 2, "fir": 2,
	"fir_frost": 1, "palm": 2, "snag": 2, "glowtree": 2, "fungustree": 2, "crystaltree": 2,
	"maquis": 2, "phrygana": 2, "broom": 1, "oleander": 3, "rockrose": 2,
	"turf": 1, "golden": 1, "tuft": 1, "reeds": 1,
	"poppy": 1, "daisy": 1, "asphodel": 1, "anemone": 3, "thistle": 1,
	"crystal": 2, "fungus": 2, "cactus": 2,
}
const CARD_LANCE := 0     # (the leaf cards' shapes - flora.gdshaderinc cuts them)
const CARD_OVAL := 1
const CARD_BROAD := 2
const CARD_NEEDLES := 3
const CARD_FAN := 4
const ME := "res://scripts/world/looks/flora_look.gd"

static var _cache := {}       # path -> plant()'s dictionary
static var _lock := Mutex.new()


## Model `v` (0-based, wrapped) of design `dname`.
static func path_of(dname: String, v: int) -> String:
	var n := int(MODELS.get(dname, 1))
	if n <= 1:
		return DIR + dname + ".glb"
	return DIR + "%s_%d.glb" % [dname, posmod(v, n) + 1]


## Every model's path.
static func all_paths() -> Array:
	var out: Array = []
	for d in MODELS:
		for v in int(MODELS[d]):
			out.append(path_of(d, v))
	return out


# --- Reading a model ----------------------------------------------------------------------------------------------

## (Any thread) Design `dname`'s model `v` read as the game uses it (cached - read-only: copy before changing):
##   arrays: its solids merged (vertex, normal, colour, UV, UV2, index - each where the model has it);
##   el: each vertex's part (-1 the body), els: the parts [{kind: branch / twig / card / clump, at, ...}] (FloraLods);
##   paints: [[first vertex, end, "leaf" / "bark", base colour]...]; cards: it has leaf cards; glow: its greatest glow.
## Read as a glTF file (its own data - no renderer asked), the active variant if Morpheas saved one (ModelOverride).
static func plant(dname: String, v: int) -> Dictionary:
	return read(path_of(dname, v))


static func read(path: String) -> Dictionary:
	_lock.lock()
	var hit: Variant = _cache.get(path)
	_lock.unlock()
	if hit is Dictionary:
		return hit
	var d := _read(path)
	_lock.lock()
	_cache[path] = d
	_lock.unlock()
	return d


## (A model saved in Morpheas - me_files._forget_game) Read again next time ("" - all).
static func forget(path := "") -> void:
	_lock.lock()
	if path == "":
		_cache.clear()
	else:
		_cache.erase(path)
	_lock.unlock()


static func _read(path: String) -> Dictionary:
	var file: String = preload("res://scripts/world/models/model_override.gd").read(path)
	var arr := _empty()
	var out := {"arrays": arr, "el": PackedInt32Array(), "els": [], "paints": [], "cards": false, "glow": 0.0, "path": path}
	var doc := GLTFDocument.new()
	var st := GLTFState.new()
	if not FileAccess.file_exists(file) or doc.append_from_file(file, st) != OK:
		push_error("FloraLook: no model at " + file)
		return out
	var nodes := st.get_nodes()
	var meshes := st.get_meshes()
	var el := PackedInt32Array()
	var els: Array = []
	var named := {}       # solid name -> its part (a clump, a twig)
	var twigs := {}       # clump name -> [[part, from, to]...]
	var cards: Array = [] # [first vertex, end, clump name, args] - each card a part, after the twigs are known
	for i in nodes.size():
		var n: GLTFNode = nodes[i]
		if n.mesh < 0 or n.mesh >= meshes.size():
			continue
		var xf := Transform3D.IDENTITY
		var k := i
		while k >= 0:
			xf = (nodes[k] as GLTFNode).xform * xf
			k = (nodes[k] as GLTFNode).parent
		var ex: Dictionary = n.get_meta("extras", {}) if n.get_meta("extras", {}) is Dictionary else {}
		var args := _args(ex)
		var im: ImporterMesh = (meshes[n.mesh] as GLTFMesh).mesh
		var from := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		for s in im.get_surface_count():
			if im.get_surface_primitive_type(s) == Mesh.PRIMITIVE_TRIANGLES:
				_append(arr, _welded(im.get_surface_arrays(s)), xf)
		var to := (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
		if to == from:
			continue
		var nm := str(n.original_name)
		var part := -1
		match str(args.get("part", "body")):
			"branch":
				part = els.size()
				els.append({"kind": "branch", "at": xf * (args.get("at", Vector3.ZERO) as Vector3), "depth": int(args.get("depth", 1)), "len": float(args.get("len", 1.0))})
			"twig":
				part = els.size()
				var a: Vector3 = xf * (args.get("at", Vector3.ZERO) as Vector3)
				var tip: Vector3 = xf * (args.get("tip", a) as Vector3)
				els.append({"kind": "twig", "at": a, "tip": tip, "clump": str(args.get("clump", ""))})
				var l: Array = twigs.get(str(args.get("clump", "")), [])
				l.append(part)
				twigs[str(args.get("clump", ""))] = l
			"clump":
				part = els.size()
				els.append({"kind": "clump", "at": xf * (args.get("c", Vector3.ZERO) as Vector3), "r": (args.get("r", Vector3.ONE) as Vector3) * xf.basis.get_scale()})
				named[nm] = part
			"cards":
				cards.append([from, to, str(args.get("clump", ""))])
		for q in to - from:
			el.append(part)
		if args.has("paint") and args.get("base") is Color:
			(out["paints"] as Array).append([from, to, str(args["paint"]), args["base"]])
		out["glow"] = maxf(float(out["glow"]), float(args.get("glow", 0.0)))
	# (the twigs' and cards' clumps by index; each card a part of its own - on its clump's nearest twig)
	for e: Dictionary in els:
		if e["kind"] == "twig":
			e["clump"] = int(named.get(e["clump"], -1))
	var vs: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var u2: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	var ix: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	for c: Array in cards:
		out["cards"] = true
		var cl := int(named.get(c[2], -1))
		var mine: Array = twigs.get(c[2], [])
		for g: PackedInt32Array in _groups(ix, int(c[0]), int(c[1])):
			var base := Vector3.ZERO
			var nb := 0
			var lo := Vector3(INF, INF, INF)
			var hi := -lo
			for vi in g:
				var t := _card_t(u2[vi])
				if t < 0.5:
					base += vs[vi]
					nb += 1
				lo = lo.min(vs[vi])
				hi = hi.max(vs[vi])
			base /= maxf(nb, 1)
			var tw := -1
			var best := INF
			for p: int in mine:
				var d := _seg_dist(base, els[p]["at"], els[p]["tip"])
				if d < best:
					best = d
					tw = p
			var part := els.size()
			els.append({"kind": "card", "at": base, "twig": tw, "clump": cl, "area": (hi - lo).length_squared() * 0.5})
			for vi in g:
				el[vi] = part
	out["el"] = el
	out["els"] = els
	return out


## A card's v (0 at its foot, 1 its tip) from its UV2.y: -(1 + 2 type + v).
static func _card_t(u: Vector2) -> float:
	var q := -u.y - 1.0
	return q - 2.0 * floorf(q / 2.0 + 0.0001) if u.x > 2.5 and u.x < 6.5 else 0.0


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var f := clampf((p - a).dot(ab) / maxf(ab.length_squared(), 1e-9), 0.0, 1.0)
	return p.distance_squared_to(a + ab * f)


## The pieces (vertices joined by triangles) of vertices [from, to): each a PackedInt32Array.
static func _groups(ix: PackedInt32Array, from: int, to: int) -> Array:
	var up: Array = range(to - from)   # (an Array: shared by reference with _root)
	for t in range(0, ix.size(), 3):
		var a := ix[t]
		if a < from or a >= to:
			continue
		for q in [ix[t + 1], ix[t + 2]]:
			var ra := _root(up, a - from)
			var rb := _root(up, int(q) - from)
			if rb != ra:
				up[maxi(ra, rb)] = mini(ra, rb)
	var at := {}
	var out: Array = []
	for i in up.size():
		var r := _root(up, i)
		if not at.has(r):
			at[r] = out.size()
			out.append([])
		(out[at[r]] as Array).append(from + i)
	return out.map(func(g): return PackedInt32Array(g))


static func _root(up: Array, x: int) -> int:
	while int(up[x]) != x:
		up[x] = up[int(up[x])]
		x = int(up[x])
	return x


## A solid's finish's arguments (its extras' "atrapos_ecurve").
static func _args(ex: Dictionary) -> Dictionary:
	var e = ex.get("atrapos_ecurve")
	if e is Dictionary and (e as Dictionary).get("finish") is Array and (e["finish"] as Array).size() > 2:
		var d = str_to_var(str(e["finish"][2]))
		if d is Dictionary:
			return d
	return {}


static func _empty() -> Array:
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	a[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	a[Mesh.ARRAY_COLOR] = PackedColorArray()
	a[Mesh.ARRAY_TEX_UV] = PackedVector2Array()
	a[Mesh.ARRAY_TEX_UV2] = PackedVector2Array()
	a[Mesh.ARRAY_INDEX] = PackedInt32Array()
	return a


## A surface with its alike points as one (ECurves' builders split a point along a seam - its UVs - and a finish
## gives both copies the same data: one again, so the body simplifies as one surface - FloraLods' levels).
static func _welded(a: Array) -> Array:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
	var u1: PackedVector2Array = a[Mesh.ARRAY_TEX_UV] if a[Mesh.ARRAY_TEX_UV] is PackedVector2Array else PackedVector2Array()
	var u2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2] if a[Mesh.ARRAY_TEX_UV2] is PackedVector2Array else PackedVector2Array()
	var n := vs.size()
	if ns.size() != n or cs.size() != n or u1.size() != n or u2.size() != n:
		return a
	var at := {}
	var remap := PackedInt32Array()
	remap.resize(n)
	var keep := PackedInt32Array()
	for i in n:
		var k := [_key(vs[i]), Vector3i((ns[i] * 1000.0).round()), cs[i].to_rgba32(), Vector2i((u1[i] * 10000.0).round()), Vector2i((u2[i] * 10000.0).round())]
		var j: Variant = at.get(k)
		if j == null:
			j = keep.size()
			at[k] = j
			keep.append(i)
		remap[i] = j
	if keep.size() == n:
		return a
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	for i in keep:
		V.append(vs[i])
		N.append(ns[i])
		C.append(cs[i])
		U.append(u1[i])
		U2.append(u2[i])
	var ix: PackedInt32Array = (a[Mesh.ARRAY_INDEX] as PackedInt32Array).duplicate() if a[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(n))
	for t in ix.size():
		ix[t] = remap[ix[t]]
	o[Mesh.ARRAY_VERTEX] = V
	o[Mesh.ARRAY_NORMAL] = N
	o[Mesh.ARRAY_COLOR] = C
	o[Mesh.ARRAY_TEX_UV] = U
	o[Mesh.ARRAY_TEX_UV2] = U2
	o[Mesh.ARRAY_INDEX] = ix
	return o


## A surface's triangles after `to`'s, moved by `xf` (what it lacks filled in: white, no glow, no leaf).
static func _append(to: Array, a: Array, xf: Transform3D) -> void:
	var vs: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var nv := vs.size()
	var base := (to[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var ov: PackedVector3Array = to[Mesh.ARRAY_VERTEX]
	ov.append_array(xf * vs)
	to[Mesh.ARRAY_VERTEX] = ov
	var nb := Basis(xf.basis).inverse().transposed()
	var ns: PackedVector3Array = a[Mesh.ARRAY_NORMAL] if a[Mesh.ARRAY_NORMAL] is PackedVector3Array else PackedVector3Array()
	var on: PackedVector3Array = to[Mesh.ARRAY_NORMAL]
	for i in nv:
		on.append((nb * ns[i]).normalized() if i < ns.size() else Vector3.UP)
	to[Mesh.ARRAY_NORMAL] = on
	var cs: PackedColorArray = a[Mesh.ARRAY_COLOR] if a[Mesh.ARRAY_COLOR] is PackedColorArray else PackedColorArray()
	var oc: PackedColorArray = to[Mesh.ARRAY_COLOR]
	for i in nv:
		var c: Color = cs[i] if i < cs.size() else Color.WHITE
		c.a = 1.0
		oc.append(c)
	to[Mesh.ARRAY_COLOR] = oc
	for k in [Mesh.ARRAY_TEX_UV, Mesh.ARRAY_TEX_UV2]:
		var u: PackedVector2Array = a[k] if a[k] is PackedVector2Array else PackedVector2Array()
		var ou: PackedVector2Array = to[k]
		if u.size() == nv:
			ou.append_array(u)
		else:
			for i in nv:
				ou.append(Vector2.ZERO)
		to[k] = ou
	var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range(nv))
	var oi: PackedInt32Array = to[Mesh.ARRAY_INDEX]
	for i in ix:
		oi.append(base + i)
	to[Mesh.ARRAY_INDEX] = oi


## (Any thread) Its arrays with its paints recoloured: `to` - {"leaf": Color, "bark": Color} - each vertex of a painted
## solid times (its paint's colour / the solid's base colour), channel by channel: its shading, flecks and streaks kept
## (and what's near white left white: frost, white flowers).
static func recoloured(p: Dictionary, to: Dictionary) -> Array:
	var a: Array = (p["arrays"] as Array).duplicate()
	var cs: PackedColorArray = (a[Mesh.ARRAY_COLOR] as PackedColorArray).duplicate()
	for pt: Array in p["paints"]:
		if not to.has(pt[2]):
			continue
		var b: Color = pt[3]
		var t: Color = to[pt[2]]
		var k := Color(t.r / maxf(b.r, 0.02), t.g / maxf(b.g, 0.02), t.b / maxf(b.b, 0.02))
		for i in range(int(pt[0]), int(pt[1])):
			var c := cs[i]
			if minf(c.r, minf(c.g, c.b)) > 0.8:
				continue
			cs[i] = Color(clampf(c.r * k.r, 0.0, 1.0), clampf(c.g * k.g, 0.0, 1.0), clampf(c.b * k.b, 0.0, 1.0), 1.0)
	a[Mesh.ARRAY_COLOR] = cs
	return a


## (CosmosWarm) A stand-in for the shaders' first draw at the title (not a plant): a quad of every leaf card's shape
## and a plain one, in the plants' vertex layout.
static func warm_arrays() -> Array:
	var a := _empty()
	var V: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var N: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
	var C: PackedColorArray = a[Mesh.ARRAY_COLOR]
	var U: PackedVector2Array = a[Mesh.ARRAY_TEX_UV]
	var U2: PackedVector2Array = a[Mesh.ARRAY_TEX_UV2]
	var I: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in 6:
		var base := V.size()
		for q in 4:
			var u := float(q == 1 or q == 2)
			var v := float(q >= 2)
			V.append(Vector3(t * 0.3 - 0.8 + u * 0.3, v * 0.3, 0))
			N.append(Vector3.BACK)
			C.append(Color(0.3, 0.45, 0.2))
			U.append(Vector2(0.0, v))
			U2.append(Vector2(0.0, 0.0) if t == 5 else Vector2((5.0 if t == 0 else 3.0) + u * 0.999, -(1.0 + 2.0 * t + v * 0.999)))
		I.append_array([base, base + 1, base + 2, base, base + 2, base + 3])
	a[Mesh.ARRAY_VERTEX] = V
	a[Mesh.ARRAY_NORMAL] = N
	a[Mesh.ARRAY_COLOR] = C
	a[Mesh.ARRAY_TEX_UV] = U
	a[Mesh.ARRAY_TEX_UV2] = U2
	a[Mesh.ARRAY_INDEX] = I
	return a


# --- The finishes (a solid's curves made into its mesh by ECurves' builders, then these) --------------------------

## A hash of `k` as 0..1 (the same every build: each vertex's own random - its place, its part's seed).
static func _h(k: Variant) -> float:
	return float(hash(k) & 0xffffff) / float(0xffffff)


## A place rounded to a millimetre (the copies of a point ECurves splits - a seam, a crease - alike).
static func _key(p: Vector3) -> Vector3i:
	return Vector3i(roundi(p.x * 1000.0), roundi(p.y * 1000.0), roundi(p.z * 1000.0))


static func _perp(ax: Vector3) -> Vector3:
	return ax.cross(Vector3.RIGHT if absf(ax.x) < 0.9 else Vector3.FORWARD).normalized()


## The arrays a finish gives back: the plants' layout (vertex, normal, colour, UV, UV2, index).
static func _out(v: PackedVector3Array, n: PackedVector3Array, c: PackedColorArray, uv: PackedVector2Array, uv2: PackedVector2Array, ix: PackedInt32Array) -> Array:
	var o := []
	o.resize(Mesh.ARRAY_MAX)
	o[Mesh.ARRAY_VERTEX] = v
	o[Mesh.ARRAY_NORMAL] = n
	o[Mesh.ARRAY_COLOR] = c
	o[Mesh.ARRAY_TEX_UV] = uv
	o[Mesh.ARRAY_TEX_UV2] = uv2
	o[Mesh.ARRAY_INDEX] = ix
	return o


static func _index(a: Array) -> PackedInt32Array:
	return a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] is PackedInt32Array else PackedInt32Array(range((a[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()))


## (Finish) Wood: a loft through circles along "pts" (its sections' centres) made a stem - lobes twisting up it ("lobe",
## "twist", "ph": a gnarled trunk's ridges), its bark streaked side by side and mottled ("mottle": the share in "patch"'s
## colour), "col" its colour; UV.y its height x "sway", UV.x "glow", UV2.y "fade".
static func wood(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var pts := PackedVector3Array(a.get("pts", []))
	var np := pts.size()
	var col: Color = a.get("col", Color(0.35, 0.3, 0.25))
	var patch: Color = a.get("patch", col)
	var lobe := float(a.get("lobe", 0.0))
	var twist := float(a.get("twist", 0.0))
	var ph := float(a.get("ph", 0.0))
	var mottle := float(a.get("mottle", 0.0))
	var sides := maxi(int(a.get("sides", 6)), 3)
	var seed := int(a.get("seed", 0))
	var sway := float(a.get("sway", 0.0))
	var glow := float(a.get("glow", 0.0))
	var fade := float(a.get("fade", 0.0))
	# (each section's frame, carried up the stem without turning: the lobes' angles)
	var fr := PackedVector3Array()
	if np >= 2:
		var p := _perp((pts[1] - pts[0]).normalized())
		for i in np:
			var tan := (pts[mini(i + 1, np - 1)] - pts[maxi(i - 1, 0)]).normalized()
			p = (p - tan * p.dot(tan)).normalized()
			fr.append(p)
	var V := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	for q in src:
		var p := q
		var cc := col
		if np >= 2:
			var best := INF
			var bi := 0
			var bf := 0.0
			for i in np - 1:
				var ab := pts[i + 1] - pts[i]
				var f := clampf((q - pts[i]).dot(ab) / maxf(ab.length_squared(), 1e-12), 0.0, 1.0)
				var d := q.distance_squared_to(pts[i] + ab * f)
				if d < best:
					best = d
					bi = i
					bf = f
			var c := pts[bi].lerp(pts[bi + 1], bf)
			var tn := (pts[bi + 1] - pts[bi]).normalized()
			var d := q - c
			var along := tn * d.dot(tn)
			d -= along
			var e1 := fr[bi].lerp(fr[bi + 1], bf)
			e1 = (e1 - tn * e1.dot(tn)).normalized()
			var e2 := tn.cross(e1)
			var ang := atan2(d.dot(e2), d.dot(e1))
			var tt := (bi + bf) / (np - 1)
			var k := 1.0 + lobe * sin(3.0 * ang + twist * tt + ph) + lobe * 0.5 * sin(5.0 * ang - twist * tt * 1.3)
			p = c + along + d * k
			var s := posmod(roundi(ang / TAU * sides), sides)
			var ring := roundi(tt * (np - 1))
			cc = col * ((0.78 + 0.34 * _h([seed, s])) * (0.92 + 0.13 * _h([seed, s, ring])))
			if mottle > 0.0 and _h([seed, s, ring, 7]) < mottle:
				cc = patch * (0.9 + 0.18 * _h([seed, s, ring, 9]))
		cc.a = 1.0
		V.append(p)
		C.append(cc)
		U.append(Vector2(glow, maxf(p.y, 0.0) * sway))
		U2.append(Vector2(0.0, fade))
	return _out(V, arr[Mesh.ARRAY_NORMAL], C, U, U2, _index(arr))


## (Finish) A foliage clump: the revolved half ellipse about "c" (radii "r") made lumpy ("lumpy", "ph"), its normals
## bent toward the crown's (centre "cc", radii "cr" - the crown shaded as one), darker inside and below; "fleck" of its
## points in "fleck_col" (flowers, a silver sheen). Leaves (UV2.x 1).
static func clump(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c: Vector3 = a.get("c", Vector3.ZERO)
	var r: Vector3 = a.get("r", Vector3.ONE)
	var cc: Vector3 = a.get("cc", c)
	var cr: Vector3 = a.get("cr", r)
	var col: Color = a.get("col", Color(0.3, 0.45, 0.2))
	var ph: Vector3 = a.get("ph", Vector3.ZERO)
	var lumpy := float(a.get("lumpy", 0.2))
	var fleck := float(a.get("fleck", 0.0))
	var fcol: Color = a.get("fleck_col", col)
	var seed := int(a.get("seed", 0))
	var sway := float(a.get("sway", 0.0))
	var glow := float(a.get("glow", 0.0))
	var fade := float(a.get("fade", 0.0))
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	for q in src:
		var u := ((q - c) / r)
		u = u.normalized() if u.length() > 1e-5 else Vector3.UP
		var k := 1.0 + lumpy * (sin(u.x * 3.1 + ph.x) * sin(u.y * 2.7 + ph.y) + 0.6 * sin(u.z * 4.3 + ph.z + u.x * 2.0))
		var p := c + u * r * k
		var own := (u / r).normalized()
		var cn := (p - cc) / cr
		var depth := clampf(cn.length(), 0.0, 1.2)
		var n := own.lerp(cn.normalized() if cn.length() > 1e-5 else own, 0.55).normalized()
		var hy := clampf((p.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
		var shade := (0.45 + 0.45 * pow(hy, 0.8)) * (0.7 + 0.32 * minf(depth, 1.0)) * (0.92 + 0.16 * clampf(u.y, -1.0, 1.0))
		var cl := col * shade
		if fleck > 0.0 and _h([seed, _key(q)]) < fleck:
			cl = fcol * (0.85 + 0.2 * hy)
		cl.a = 1.0
		V.append(p)
		N.append(n)
		C.append(cl)
		U.append(Vector2(glow, maxf(p.y, 0.0) * sway))
		U2.append(Vector2(1.0, fade))
	return _out(V, N, C, U, U2, _index(arr))


## (Finish) Leaf cards: filled rectangles (each drawn foot, tip, tip, foot) the shader cuts into leaves of "type"
## (CARD_*; "silver": pale beneath) - each card its own shade, lighter toward its tip, darker inside the crown (centre
## "cc", radii "cr") and below, "fleck" of them toward "fleck_col"; their normals out of the crown, a little up.
static func cards(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var uv0: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV]
	var ix := _index(arr)
	var cc: Vector3 = a.get("cc", Vector3.ZERO)
	var cr: Vector3 = (a.get("cr", Vector3.ONE) as Vector3).max(Vector3.ONE * 0.05)
	var col: Color = a.get("col", Color(0.3, 0.45, 0.2))
	var type := int(a.get("type", CARD_OVAL))
	var ux := 5.0 if bool(a.get("silver", false)) else 3.0
	var fleck := float(a.get("fleck", 0.0))
	var fcol: Color = a.get("fleck_col", col)
	var seed := int(a.get("seed", 0))
	var sway := float(a.get("sway", 0.0))
	var glow := float(a.get("glow", 0.0))
	var spire := bool(a.get("spire", false))   # (a spire's sprays: shaded by their height up it)
	var nv := src.size()
	var N := PackedVector3Array()
	N.resize(nv)
	var C := PackedColorArray()
	C.resize(nv)
	var U := PackedVector2Array()
	U.resize(nv)
	var U2 := PackedVector2Array()
	U2.resize(nv)
	var gi := 0
	for g: PackedInt32Array in _groups(ix, 0, nv):
		# (its foot to its tip: the builder's u runs along its first side - foot to tip -, its v across)
		var lo := Vector2(INF, INF)
		var hi := -lo
		var ctr := Vector3.ZERO
		for vi in g:
			lo = lo.min(uv0[vi])
			hi = hi.max(uv0[vi])
			ctr += src[vi]
		ctr /= g.size()
		var cn := (ctr - cc) / cr
		var hy := clampf((ctr.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
		var shade := (0.6 + 0.5 * hy) if spire else (0.55 + 0.55 * pow(hy, 0.8)) * (0.72 + 0.32 * minf(cn.length(), 1.0))
		var lc := col * shade * (0.88 + 0.24 * _h([seed, gi]))
		if fleck > 0.0 and _h([seed, gi, 3]) < fleck * 0.5:
			lc = lc.lerp(fcol, 0.4)
		var nrm := (cn.normalized() if cn.length() > 1e-5 else Vector3.UP).lerp(Vector3.UP, 0.25).normalized()
		for vi in g:
			var t := clampf((uv0[vi].x - lo.x) / maxf(hi.x - lo.x, 1e-6), 0.0, 1.0)
			var u := clampf((uv0[vi].y - lo.y) / maxf(hi.y - lo.y, 1e-6), 0.0, 1.0)
			var c := lc * (0.8 + 0.25 * t)
			c.a = 1.0
			N[vi] = nrm
			C[vi] = c
			U[vi] = Vector2(glow, maxf(src[vi].y, 0.0) * sway)
			U2[vi] = Vector2(ux + u * 0.999, -(1.0 + 2.0 * type + t * 0.999))
		gi += 1
	return _out(src, N, C, U, U2, ix)


## (Finish) Flat leafy bits - blades, low leaves, sprays, petals, fronds (each piece its own shade: "vary" lighter or
## darker, "dry" of them toward "dry_col", "fleck" of them "fleck_col"), darker at their foot ("lo" there, "hi" at their
## tip - or along from "root" to "len" away: a frond); in a crown ("cc", "cr") shaded as it; their normals "up" of the way
## to straight up (lit as the ground under them). Leaves (UV2.x 1).
static func leaves(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n0: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var ix := _index(arr)
	var col: Color = a.get("col", Color(0.3, 0.45, 0.2))
	var vary := float(a.get("vary", 0.0))
	var dry := float(a.get("dry", 0.0))
	var dcol: Color = a.get("dry_col", Color(0.72, 0.64, 0.36))
	var lo_k := float(a.get("lo", 1.0))
	var hi_k := float(a.get("hi", 1.0))
	var up := float(a.get("up", 0.0))
	var fleck := float(a.get("fleck", 0.0))
	var fcol: Color = a.get("fleck_col", col)
	var root: Variant = a.get("root")
	var span := maxf(float(a.get("len", 1.0)), 1e-4)
	var crown := a.has("cc")
	var cc: Vector3 = a.get("cc", Vector3.ZERO)
	var cr: Vector3 = (a.get("cr", Vector3.ONE) as Vector3).max(Vector3.ONE * 0.05)
	var seed := int(a.get("seed", 0))
	var sway := float(a.get("sway", 0.0))
	var glow := float(a.get("glow", 0.0))
	var fade := float(a.get("fade", 0.0))
	var nv := src.size()
	var N := PackedVector3Array()
	N.resize(nv)
	var C := PackedColorArray()
	C.resize(nv)
	var U := PackedVector2Array()
	U.resize(nv)
	var U2 := PackedVector2Array()
	U2.resize(nv)
	var gi := 0
	for g: PackedInt32Array in _groups(ix, 0, nv):
		var y0 := INF
		var y1 := -INF
		var ctr := Vector3.ZERO
		for vi in g:
			y0 = minf(y0, src[vi].y)
			y1 = maxf(y1, src[vi].y)
			ctr += src[vi]
		ctr /= g.size()
		var gc := col.lightened(vary * (2.0 * _h([seed, gi]) - 1.0)) if vary > 0.0 else col
		if dry > 0.0 and _h([seed, gi, 5]) < dry:
			gc = gc.lerp(dcol, 0.5)
		if fleck > 0.0 and _h([seed, gi, 6]) < fleck:
			gc = fcol
		if crown:
			var hy := clampf((ctr.y - (cc.y - cr.y)) / (2.0 * cr.y), 0.0, 1.0)
			gc = gc * ((0.55 + 0.55 * hy) * (0.85 + 0.3 * _h([seed, gi, 2])))
		for vi in g:
			var f := clampf((src[vi].y - y0) / maxf(y1 - y0, 1e-5), 0.0, 1.0)
			if root is Vector3:
				f = clampf(src[vi].distance_to(root) / span, 0.0, 1.0)
			var c := gc * lerpf(lo_k, hi_k, f)
			c.a = 1.0
			var n := n0[vi] if vi < n0.size() else Vector3.UP
			if n.y < 0.0:
				n = -n
			N[vi] = n.lerp(Vector3.UP, up).normalized()
			C[vi] = c
			U[vi] = Vector2(glow, maxf(src[vi].y, 0.0) * sway)
			U2[vi] = Vector2(1.0, fade)
		gi += 1
	return _out(src, N, C, U, U2, ix)


## (Finish) A cup of petals: a cone revolved from its eye ("c", on its axis) out to its rim, every other step of it
## drawn in (its petals: "petals" of them); the eye "eye_col", the petals "col". Leaves (UV2.x 1).
static func cup(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var c: Vector3 = a.get("c", Vector3.ZERO)
	var petals := maxi(int(a.get("petals", 5)), 2)
	var col: Color = a.get("col", Color(0.85, 0.08, 0.05))
	var eye: Color = a.get("eye_col", Color(0.08, 0.06, 0.06))
	var sway := float(a.get("sway", 0.0))
	var fade := float(a.get("fade", 0.0))
	var V := PackedVector3Array()
	var N := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	for q in src:
		var d := q - c
		var hz := Vector2(d.x, d.z)
		var p := q
		var cl := col
		var n := Vector3.UP
		if hz.length() < 1e-4:
			cl = eye
		else:
			var ang := atan2(d.z, d.x)
			var sector := posmod(roundi(ang / (TAU / (petals * 2.0))), 2)
			var rr := 1.0 if sector == 0 else 0.7
			p = c + Vector3(d.x * rr, d.y, d.z * rr)
			n = Vector3(cos(ang), 1.5, sin(ang)).normalized()
		cl.a = 1.0
		V.append(p)
		N.append(n)
		C.append(cl)
		U.append(Vector2(0.0, maxf(p.y, 0.0) * sway))
		U2.append(Vector2(1.0, fade))
	return _out(V, N, C, U, U2, _index(arr))


## (Finish) A spire's column - a profile revolved about the Y axis from "at" up "h": ruffled ("ruffle", "ph", "ph2"),
## leaning ("lean") and bending a little ("bend"); darker below, lighter up; "frost" whitening its tops. Leaves (UV2.x 1).
static func lathe(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n0: PackedVector3Array = arr[Mesh.ARRAY_NORMAL]
	var at: Vector3 = a.get("at", Vector3.ZERO)
	var h := maxf(float(a.get("h", 1.0)), 0.01)
	var lean: Vector3 = a.get("lean", Vector3.ZERO)
	var bend := float(a.get("bend", 0.0))
	var ph := float(a.get("ph", 0.0))
	var ph2 := float(a.get("ph2", 0.0))
	var ruffle := float(a.get("ruffle", 0.0))
	var frost := float(a.get("frost", 0.0))
	var col: Color = a.get("col", Color(0.1, 0.17, 0.08))
	var seed := int(a.get("seed", 0))
	var sway := float(a.get("sway", 0.0))
	var V := PackedVector3Array()
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	for i in src.size():
		var q := src[i]
		var t := clampf((q.y - at.y) / h, 0.0, 1.0)
		var d := Vector3(q.x - at.x, 0.0, q.z - at.z)
		var ang := atan2(d.z, d.x)
		var kk := _key(q)
		var k := 1.0 + ruffle * (sin(ang * 5.0 + t * 23.0 + ph) * 0.6 + sin(ang * 9.0 - t * 41.0 + ph2) * 0.4) + (2.0 * _h([seed, kk]) - 1.0) * ruffle * 0.5
		var axis := lean * h * t + Vector3(sin(t * 3.0 + ph) * 0.12, 0, cos(t * 2.0 + ph) * 0.12) * bend
		var p := Vector3(at.x, q.y, at.z) + axis + d * k
		var n := n0[i] if i < n0.size() else Vector3.UP
		var slope := clampf(n.y / maxf(Vector2(n.x, n.z).length(), 0.05), -1.0, 2.0)
		var shade := (0.55 + 0.55 * pow(t, 0.6)) * (0.8 + 0.3 * clampf(k - 0.9, 0.0, 1.0)) * (0.9 + 0.2 * _h([seed, kk, 1]))
		var cl := col * shade
		if frost > 0.0 and _h([seed, kk, 2]) < frost * (0.4 + 0.6 * clampf(slope, 0.0, 1.0)):
			cl = Color(0.86, 0.9, 0.95)
		cl.a = 1.0
		V.append(p)
		C.append(cl)
		U.append(Vector2(0.0, maxf(p.y, 0.0) * sway))
		U2.append(Vector2(1.0, 0.0))
	return _out(V, n0, C, U, U2, _index(arr))


## (Finish) One colour ("col"; "tip": lighter by that much at its top), its glow, sway and fade; "leaf" its UV2.x.
static func plain(m: ArrayMesh, a: Dictionary) -> Array:
	var arr := ECurveKit.arrays_of(m)
	var src: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var col: Color = a.get("col", Color.WHITE)
	var tip := float(a.get("tip", 0.0))
	var sway := float(a.get("sway", 0.0))
	var glow := float(a.get("glow", 0.0))
	var fade := float(a.get("fade", 0.0))
	var leaf := float(a.get("leaf", 0.0))
	var y0 := INF
	var y1 := -INF
	for q in src:
		y0 = minf(y0, q.y)
		y1 = maxf(y1, q.y)
	var C := PackedColorArray()
	var U := PackedVector2Array()
	var U2 := PackedVector2Array()
	for q in src:
		var c := col.lightened(tip * clampf((q.y - y0) / maxf(y1 - y0, 1e-5), 0.0, 1.0)) if tip > 0.0 else col
		c.a = 1.0
		C.append(c)
		U.append(Vector2(glow, maxf(q.y, 0.0) * sway))
		U2.append(Vector2(leaf, fade))
	return _out(src, arr[Mesh.ARRAY_NORMAL], C, U, U2, _index(arr))
