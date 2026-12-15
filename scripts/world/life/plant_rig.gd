extends RefCounted
## A plant as ECurve objects BY PART on a skeleton, for editing in Morpheas and the Animation editor (2026-12-11).
## The game still draws its plants from the flora makers' arrays (MultiMeshes, wind in flora.gdshaderinc); this is the
## edit view of the very same plant - made from CosmosFlora's own recorded build (FRec: the tubes it lofted, the faces
## it put down, the random draws already taken), so nothing can drift from it.
##
## Parts: each tube / lathe the maker lofted is a limb; a limb starts on the nearest earlier limb (the trunk's the first
## with nothing under it) - that's the skeleton's tree. A "main branch" is a limb that grows from a trunk; its twigs and
## theirs belong to it. Layers (collections): one a trunk ("Trunk"), one a main branch ("Branch 1"...), each with its
## objects - the wood ("Branch 1": the limb and its twigs), the leaves ("Branch 1 Leaves": the clumps and fronds that
## sit on it), the leaf cards ("Branch 1 Cards"). A plant without limbs (grass, mounds) is a few tufts.
## Bones: a root, then a chain a long limb (1 to 4 bones), a bone a big hanging frond; every point is weighted to the bones
## (two at most, blended over a joint) or rigid on one - leaves follow their branch, nothing tears.
## The "wind" clip bends the bones as the shader's sway does (flora.gdshaderinc vertex(): k = wind x 0.04 x (height above
## `stiff` x `sway`)^1.3 to one side, 0.7 of it to the other, a breeze of 0.5).
## No class_name: load by path.

const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const NEC := preload("res://scripts/world/models/nature_ec.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")

const FLORA_LOOK := {"land_mid": Color(0.36, 0.42, 0.24)}
const PREFIX := "plant_"
const MAIN_MAX := 12            # main branches kept apart (more share objects)
const BIG_LEAF := 1.0           # m: a leaf piece this long gets a bone of its own
const WIND := 0.5               # the clip's wind (0 calm .. 1 a gale)
const LOOP_S := 6.0             # the clip's length (s)
const FPS := 30.0
const FRAMES_A_KEY := 2           # a key every this many frames
const RIG_PATH := "Rig/Skeleton3D"
const LABELS := {"tree": ["Trunk", "Branch"], "spire": ["Trunk", "Branch"], "bush": ["Stem", "Branch"], "grass": ["Reed", "Blade"],
	"flower": ["Stem", "Branch"], "crystal": ["Crystal", "Facet"], "fungus": ["Stem", "Branch"], "cactus": ["Body", "Arm"]}
const SUFFIX := {"bark": "", "leaf": " Leaves", "card": " Cards", "glow": " Glow", "grass": " Blades"}

static var _cache := {}


# --- the plants (ids for the Animation editor) --------------------------------------------------------------------

static func species() -> Array:
	return CosmosFlora.KIND_OF.keys()


## "plant_<species>" for each species.
static func ids() -> Array:
	var out: Array = []
	for k in species():
		out.append(PREFIX + str(k))
	return out


static func is_plant(id: String) -> bool:
	return id.begins_with(PREFIX) and CosmosFlora.KIND_OF.has(id.trim_prefix(PREFIX))


## The plant `name` made: {ecm, bones, name, h, clip, kind, objects, mesh_data}. Cached for the default look.
static func build(name: String, seed := 1, world := "ocean", props := {}) -> Dictionary:
	var key := "%s|%d|%s" % [name, seed, world]
	if props.is_empty() and _cache.has(key):
		return _cache[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var was: Variant = [Engine.get_meta("nature_ec_cages", false), Engine.get_meta("plant_rig", false)]
	Engine.set_meta("nature_ec_cages", true)
	Engine.set_meta("plant_rig", true)
	var sp: Dictionary = CosmosFlora._species(name, rng, FLORA_LOOK, world, props)
	Engine.set_meta("nature_ec_cages", was[0])
	Engine.set_meta("plant_rig", was[1])
	var d := from_species(sp, name)
	if props.is_empty() and not d.is_empty():
		_cache[key] = d
	return d


## The rig of a species dictionary (CosmosFlora._species' with "plant_rig" on: its "rec0" / "rec1" recorders). {} - none.
static func from_species(sp: Dictionary, name: String) -> Dictionary:
	var rec: Variant = sp.get("rec0", sp.get("rec1", sp.get("rec2")))
	if rec == null or not (rec as Object).has_method("_loft_cage"):
		return {}
	return _rig(rec, name, str(sp.get("kind", "tree")))


# --- geometry helpers ---------------------------------------------------------------------------------------------

## [distance, arc fraction 0..1] of the nearest point of the polyline `c` (cumulative lengths `cl`) to `p`.
static func _near(c: PackedVector3Array, cl: PackedFloat32Array, p: Vector3) -> Array:
	var best := INF
	var bt := 0.0
	var total := maxf(cl[cl.size() - 1], 1e-6)
	for i in c.size() - 1:
		var a := c[i]
		var ab := c[i + 1] - a
		var l2 := ab.length_squared()
		var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 1e-12 else 0.0
		var d := p.distance_to(a + ab * t)
		if d < best:
			best = d
			bt = (cl[i] + (cl[i + 1] - cl[i]) * t) / total
	return [best, bt]


static func _at(c: PackedVector3Array, cl: PackedFloat32Array, t: float) -> Vector3:
	var s := t * cl[cl.size() - 1]
	for i in c.size() - 1:
		if s <= cl[i + 1] or i == c.size() - 2:
			var l := cl[i + 1] - cl[i]
			return c[i].lerp(c[i + 1], clampf((s - cl[i]) / l, 0.0, 1.0) if l > 1e-9 else 0.0)
	return c[0]


static func _seg_dist(p: Vector3, a: Vector3, b: Vector3) -> float:
	var ab := b - a
	var l2 := ab.length_squared()
	var t := clampf((p - a).dot(ab) / l2, 0.0, 1.0) if l2 > 1e-12 else 0.0
	return p.distance_to(a + ab * t)


static func _find(par: PackedInt32Array, x: int) -> int:
	while par[x] != x:
		par[x] = par[par[x]]
		x = par[x]
	return x


## Rest orientation of a bone pointing along `dir` (its +Y).
static func _basis_along(dir: Vector3) -> Basis:
	var d := dir.normalized() if dir.length() > 1e-6 else Vector3.UP
	if d.dot(Vector3.UP) < -0.9999:
		return Basis(Vector3.RIGHT, PI)
	return Basis(Quaternion(Vector3.UP, d))


# --- the rig ------------------------------------------------------------------------------------------------------

static func _bone(bones: Array, name: String, parent: int, head: Vector3, tail: Vector3, grp: String) -> int:
	bones.append({"name": name, "parent": parent, "head": head, "tail": tail, "grp": grp})
	return bones.size() - 1


static func _rig(m: Object, name: String, kind: String) -> Dictionary:
	var lab: Array = LABELS.get(kind, ["Stem", "Branch"])
	var v: PackedVector3Array = m.get("v")
	var bones: Array = []
	_bone(bones, "root", -1, Vector3.ZERO, Vector3(0, 0.2, 0), "")
	# (1) the limbs: each loft with its centre line
	var lofts: Array = []
	for lf: Array in m.get("lofts"):
		var o: Dictionary = m.call("_loft_cage", lf, lofts.size())
		if o.is_empty():
			continue
		var base: int = lf[0]
		var n: int = lf[1]
		var sides: int = lf[2]
		var cs := PackedVector3Array()
		var rs := PackedFloat32Array()
		var cl := PackedFloat32Array([0.0])
		for i in n:
			var cen := Vector3.ZERO
			for s in sides:
				cen += v[base + i * sides + s] / sides
			var r := 0.0
			for s in sides:
				r += cen.distance_to(v[base + i * sides + s]) / sides
			cs.append(cen)
			rs.append(r)
			if i > 0:
				cl.append(cl[i - 1] + cs[i].distance_to(cs[i - 1]))
		lofts.append({"o": o, "kind": m.call("_kind_of", base), "c": cs, "r": rs, "cl": cl, "par": -1, "depth": 0, "bones": [], "grp": ""})
	for j in lofts.size():   # (a limb starts on the nearest earlier limb it's inside of, else on the ground)
		var L: Dictionary = lofts[j]
		var s: Vector3 = (L["c"] as PackedVector3Array)[0]
		var best := INF
		for i in j:
			var P: Dictionary = lofts[i]
			var nr := _near(P["c"], P["cl"], s)
			var rad := _radius_at(P, float(nr[1]))
			if float(nr[0]) <= rad * 1.4 + 0.04 and float(nr[0]) - rad < best:
				best = float(nr[0]) - rad
				L["par"] = i
		if int(L["par"]) < 0 and j > 0 and kind in ["tree", "spire", "bush", "cactus"]:
			# (a small tube with nothing under it - a twig inside a leaf cloud - goes on the nearest limb; a trunk, one as stout as the first, stays a root)
			var r0: float = (lofts[0]["r"] as PackedFloat32Array)[2] if (lofts[0]["r"] as PackedFloat32Array).size() > 2 else 0.1
			var rj: float = (L["r"] as PackedFloat32Array)[mini(2, (L["r"] as PackedFloat32Array).size() - 1)]
			if rj < r0 * 0.5:
				var nd := INF
				for i in j:
					var dd := float(_near(lofts[i]["c"], lofts[i]["cl"], s)[0])
					if dd < nd:
						nd = dd
						L["par"] = i
		L["depth"] = 0 if int(L["par"]) < 0 else int(lofts[int(L["par"])]["depth"]) + 1
	# (2) the groups: a trunk (depth 0) or a main branch (depth 1; its twigs with it)
	var groups: Array = []   # {key, role: "R" / "B", n, pieces: []}
	var nb := 0
	for L: Dictionary in lofts:
		nb += 1 if int(L["depth"]) == 1 else 0
	var seen_b := 0
	var roots := 0
	var gby := {}
	for j in lofts.size():
		var L: Dictionary = lofts[j]
		if int(L["depth"]) == 0:
			roots += 1
			L["grp"] = "R%d" % roots
			gby[L["grp"]] = groups.size()
			groups.append({"key": L["grp"], "role": "R", "n": roots, "main": str(L["kind"]), "pieces": []})
		elif int(L["depth"]) == 1:
			var gi := seen_b * mini(MAIN_MAX, nb) / maxi(nb, 1)
			seen_b += 1
			L["grp"] = "B%d" % (gi + 1)
			if not gby.has(L["grp"]):
				gby[L["grp"]] = groups.size()
				groups.append({"key": L["grp"], "role": "B", "n": gi + 1, "main": str(L["kind"]), "pieces": []})
		else:
			L["grp"] = lofts[int(L["par"])]["grp"]
	# (3) the bones: a chain a limb
	var child_n := {}
	var names: Array = []
	for j in lofts.size():
		var L: Dictionary = lofts[j]
		var par := int(L["par"])
		var nm := ""
		var parent_bone := 0
		if par < 0:
			nm = "trunk" if int(L["grp"].substr(1)) == 1 else "trunk%d" % int(L["grp"].substr(1))
		elif int(L["depth"]) == 1:
			nm = "b" + str(L["grp"]).substr(1)
			if bones.any(func(b): return b["name"] == nm):
				nm += "_%d" % j
		else:
			child_n[par] = int(child_n.get(par, 0)) + 1
			nm = "%s.%d" % [names[par], child_n[par]]
		names.append(nm)
		var c: PackedVector3Array = L["c"]
		var cl: PackedFloat32Array = L["cl"]
		var len: float = cl[cl.size() - 1]
		var K := 1
		var dpt := int(L["depth"])
		if dpt <= 1:
			K = clampi(int(len / 1.2) + 1, 1, 4)
		elif dpt == 2:
			K = clampi(int(len / 2.0) + 1, 1, 2)
		if par >= 0:   # (the parent's bone this one leaves from)
			var P: Dictionary = lofts[par]
			var t := float(_near(P["c"], P["cl"], c[0])[1])
			var pb: Array = P["bones"]
			parent_bone = pb[clampi(int(t * pb.size()), 0, pb.size() - 1)]
		var prev := parent_bone
		for k in K:
			var bn := nm if k == 0 else "%s_s%d" % [nm, k]
			prev = _bone(bones, bn, prev, _at(c, cl, float(k) / K), _at(c, cl, float(k + 1) / K), str(L["grp"]))
			(L["bones"] as Array).append(prev)
		groups[gby[L["grp"]]]["pieces"].append({"lofts": j})
	# (4) the faces that aren't tubes: components of shared corners (a clump, a frond, a card, a blade)
	var qf: PackedInt32Array = m.get("qf")
	var nf := qf.size() / 4
	var par_uf := PackedInt32Array()
	par_uf.resize(v.size())
	for i in v.size():
		par_uf[i] = i
	for fi in nf:
		for s in 3:
			var a := _find(par_uf, qf[fi * 4])
			var b := _find(par_uf, qf[fi * 4 + 1 + s])
			if a != b:
				par_uf[a] = b
	var comps := {}
	for fi in nf:
		var r := _find(par_uf, qf[fi * 4])
		if not comps.has(r):
			comps[r] = {"faces": [], "kind": m.call("_kind_of", qf[fi * 4]), "sum": Vector3.ZERO, "cnt": 0, "lo": Vector3(1e9, 1e9, 1e9), "hi": Vector3(-1e9, -1e9, -1e9)}
		var C: Dictionary = comps[r]
		C["faces"].append(fi)
		for s in 4:
			var p: Vector3 = v[qf[fi * 4 + s]]
			C["sum"] += p
			C["cnt"] += 1
			C["lo"] = (C["lo"] as Vector3).min(p)
			C["hi"] = (C["hi"] as Vector3).max(p)
	var clist: Array = comps.values()
	for C: Dictionary in clist:
		C["centre"] = (C["sum"] as Vector3) / float(C["cnt"])
	var limb_bones: Array = []
	for i in range(1, bones.size()):
		limb_bones.append(i)
	if limb_bones.is_empty():
		_tufts(bones, clist, gby, groups, kind)
	else:
		var hang := 0
		for C: Dictionary in clist:
			var ctr: Vector3 = C["centre"]
			var best := -1
			var bd := INF
			for bi: int in limb_bones:
				var d := _seg_dist(ctr, bones[bi]["head"], bones[bi]["tail"])
				if d < bd:
					bd = d
					best = bi
			var big := ((C["hi"] as Vector3) - (C["lo"] as Vector3)).length() > BIG_LEAF and str(C["kind"]) in ["leaf", "grass"]
			if big:   # (a frond: a bone of its own, from where it's nearest the limb to its far end)
				var vs: Array = _comp_points(C, v, qf)
				var head: Vector3 = vs[0]
				var hd := INF
				for p: Vector3 in vs:
					var d := _seg_dist(p, bones[best]["head"], bones[best]["tail"])
					if d < hd:
						hd = d
						head = p
				var tail := head
				for p: Vector3 in vs:
					if p.distance_to(head) > tail.distance_to(head):
						tail = p
				hang += 1
				C["bone"] = _bone(bones, "%s.f%d" % [bones[best]["name"], hang], best, head, tail, str(bones[best]["grp"]))
			else:
				C["bone"] = best
	# (5) the objects: a group's wood, leaves, cards... each its kind's one object
	var all_objs: Array = []
	for C: Dictionary in clist:
		var g := str(bones[int(C["bone"])]["grp"])
		C["grp"] = g
		if not gby.has(g):
			gby[g] = groups.size()
			groups.append({"key": g, "role": "R", "n": groups.size() + 1, "main": str(C["kind"]), "pieces": []})
		groups[gby[g]]["pieces"].append({"comp": C})
	# group names
	var nr_roots := 0
	for G: Dictionary in groups:
		nr_roots += 1 if G["role"] == "R" else 0
	for G: Dictionary in groups:
		if G["role"] == "R":
			var lb: String = G.get("label", lab[0])
			G["name"] = lb if nr_roots == 1 else "%s %d" % [lb, int(G["n"])]
		else:
			G["name"] = "%s %d" % [lab[1], int(G["n"])]
	var layers: Array = []
	var bone_names := PackedStringArray()
	for b: Dictionary in bones:
		bone_names.append(b["name"])
	var total_faces := 0
	for G: Dictionary in groups:
		var by_kind := {}
		for pc: Dictionary in G["pieces"]:
			var kd := str(lofts[int(pc["lofts"])]["kind"]) if pc.has("lofts") else str(pc["comp"]["kind"])
			if not by_kind.has(kd):
				by_kind[kd] = []
			by_kind[kd].append(pc)
		var main := str(G["main"])
		var objs: Array = []
		var kinds: Array = by_kind.keys()
		kinds.sort_custom(func(a, b): return [0 if a == main else 1, a] < [0 if b == main else 1, b])
		for kd: String in kinds:
			var nm: String = str(G["name"]) + ("" if kd == main else str(SUFFIX.get(kd, " " + kd)))
			var o := _object(nm, kd, by_kind[kd], lofts, bones, m)
			if o.is_empty():
				continue
			total_faces += ECO.face_count(o)
			objs.append(o)
			all_objs.append(o)
		if not objs.is_empty():
			layers.append(ECM.layer(str(G["name"]).to_lower().replace(" ", "_"), str(G["name"]), objs))
	var ecm := ECM.make(name, layers)
	var bd: Array = []
	for b: Dictionary in bones:
		bd.append({"name": b["name"], "parent": b["parent"], "head": b["head"], "tail": b["tail"]})
	ecm["rig"] = {"bones": bd, "plant": name}
	var top := 0.0
	for p in v:
		top = maxf(top, p.y)
	return {"ecm": ecm, "bones": bd, "name": name, "h": maxf(top, 0.3), "kind": kind, "objects": all_objs.size(), "faces": total_faces,
		"sway": float(m.get("sway")), "stiff": float(m.get("stiff"))}


static func _radius_at(L: Dictionary, t: float) -> float:
	var rs: PackedFloat32Array = L["r"]
	var f := t * (rs.size() - 1)
	var i := clampi(int(f), 0, rs.size() - 2) if rs.size() > 1 else 0
	return lerpf(rs[i], rs[mini(i + 1, rs.size() - 1)], f - i)


static func _comp_points(C: Dictionary, v: PackedVector3Array, qf: PackedInt32Array) -> Array:
	var seen := {}
	var out: Array = []
	for fi: int in C["faces"]:
		for s in 4:
			var i := qf[fi * 4 + s]
			if not seen.has(i):
				seen[i] = true
				out.append(v[i])
	return out


## A plant with no limbs (grass, mounds): its pieces grouped into a few tufts, a bone each from the ground up.
static func _tufts(bones: Array, clist: Array, gby: Dictionary, groups: Array, kind: String) -> void:
	var n := clist.size()
	if n == 0:
		return
	var G := clampi(int(ceil(n / 10.0)), 1, 6)
	var seeds: Array = [0]
	while seeds.size() < G:   # (far apart: the next the piece farthest from the chosen)
		var far := -1
		var fd := -1.0
		for i in n:
			var md := INF
			for s: int in seeds:
				var a: Vector3 = clist[i]["centre"]
				var b: Vector3 = clist[s]["centre"]
				md = minf(md, Vector2(a.x - b.x, a.z - b.z).length())
			if md > fd:
				fd = md
				far = i
		seeds.append(far)
	var cen: Array = []
	for s: int in seeds:
		cen.append(clist[s]["centre"])
	for it in 3:
		var sums: Array = []
		var cnt: Array = []
		for k in G:
			sums.append(Vector3.ZERO)
			cnt.append(0)
		for C: Dictionary in clist:
			var k := _closest(cen, C["centre"])
			C["tuft"] = k
			sums[k] += C["centre"]
			cnt[k] += 1
		for k in G:
			if cnt[k] > 0:
				cen[k] = sums[k] / float(cnt[k])
	var lo: Array = []
	var hi: Array = []
	for k in G:
		lo.append(1e9)
		hi.append(-1e9)
	for C: Dictionary in clist:
		var k: int = C["tuft"]
		lo[k] = minf(lo[k], (C["lo"] as Vector3).y)
		hi[k] = maxf(hi[k], (C["hi"] as Vector3).y)
	var made := {}
	var order := 0
	var lab: Array = LABELS.get(kind, ["Stem", "Branch"])
	for C: Dictionary in clist:
		var k: int = C["tuft"]
		if not made.has(k):
			order += 1
			var key := "R%d" % order
			var head := Vector3(cen[k].x, minf(lo[k], 0.0), cen[k].z)
			made[k] = _bone(bones, "tuft%d" % order, 0, head, Vector3(cen[k].x, maxf(hi[k], head.y + 0.1), cen[k].z), key)
			gby[key] = groups.size()
			groups.append({"key": key, "role": "R", "n": order, "main": str(C["kind"]), "pieces": [], "label": "Tuft" if kind == "grass" else "Clump"})
		C["bone"] = made[k]


static func _closest(cen: Array, p: Vector3) -> int:
	var best := 0
	var bd := INF
	for k in cen.size():
		var d := Vector2(cen[k].x - p.x, cen[k].z - p.z).length_squared()
		if d < bd:
			bd = d
			best = k
	return best


## The object of one group's one kind: its limb cages and its leaf pieces, every point weighted.
static func _object(name: String, kind: String, pieces: Array, lofts: Array, bones: Array, m: Object) -> Dictionary:
	var o := ECO.make(name.to_lower().replace(" ", "_"), name, PackedStringArray([NEC.MAT.get(kind, NEC.MAT["leaf"])]), 1)
	o["fa"] = PackedColorArray()
	o["gen"] = "plant"
	var local: Array = []   # (the object's bones: its wb indices)
	var wb := PackedInt32Array()
	var ww := PackedFloat32Array()
	var lidx := func(gb: int) -> int:
		var nm: String = bones[gb]["name"]
		var i := local.find(nm)
		if i < 0:
			local.append(nm)
			i = local.size() - 1
		return i
	var v: PackedVector3Array = m.get("v")
	var qf: PackedInt32Array = m.get("qf")
	var c: PackedColorArray = m.get("c")
	for pc: Dictionary in pieces:
		if pc.has("lofts"):
			var L: Dictionary = lofts[int(pc["lofts"])]
			var src: Dictionary = L["o"]
			var off := (o["p"] as PackedVector3Array).size()
			var sp: PackedVector3Array = src["p"]
			var chain: Array = L["bones"]
			var K := chain.size()
			var p2 := o["p"] as PackedVector3Array
			var pf2 := o["pf"] as PackedByteArray
			for i in sp.size():
				p2.append(sp[i])
				pf2.append((src["pf"] as PackedByteArray)[i])
				var t := float(_near(L["c"], L["cl"], sp[i])[1])
				var u := t * K
				var j := clampi(roundi(u), 0, K)
				var bi := [0, 0, 0, 0]
				var bw := [1.0, 0.0, 0.0, 0.0]
				if K == 1 or j <= 0 or j >= K:
					bi[0] = lidx.call(chain[clampi(floori(u), 0, K - 1)])
				else:
					var wj := smoothstep(-0.3, 0.3, u - j)
					bi[0] = lidx.call(chain[j - 1])
					bi[1] = lidx.call(chain[j])
					bw = [1.0 - wj, wj, 0.0, 0.0]
				for s in 4:
					wb.append(bi[s])
					ww.append(bw[s])
			o["p"] = p2
			o["pf"] = pf2
			var f: PackedInt32Array = o["f"]
			var fm: PackedInt32Array = o["fm"]
			var fa: PackedColorArray = o["fa"]
			var sf: PackedInt32Array = src["f"]
			for i in sf.size():
				f.append(sf[i] + off)
			for i in sf.size() / 4:
				fm.append(0)
				fa.append((src["fa"] as PackedColorArray)[i] if src.get("fa") is PackedColorArray else Color.WHITE)
			o["f"] = f
			o["fm"] = fm
			o["fa"] = fa
			for k: Vector2i in (src["e"] as Dictionary):
				var r: Dictionary = src["e"][k]
				ECO.set_edge(o, k.x + off, k.y + off, int(r.get("k", 0)), r.get("c", PackedVector3Array()), int(r.get("s", 0)))
		else:
			var C: Dictionary = pc["comp"]
			var bi0: int = lidx.call(int(C["bone"]))
			var mp := {}
			for fi: int in C["faces"]:
				var q := PackedInt32Array()
				var col := Color(0, 0, 0, 0)
				for s in 4:
					var i := qf[fi * 4 + s]
					var wk := Vector3i(roundi(v[i].x * 2e3), roundi(v[i].y * 2e3), roundi(v[i].z * 2e3))
					if not mp.has(wk):
						mp[wk] = ECO.add_point(o, v[i])
						wb.append_array(PackedInt32Array([bi0, 0, 0, 0]))
						ww.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
					q.append(mp[wk])
					col += c[i] * 0.25
				var bad := false
				for s in 4:
					bad = bad or q[s] == q[(s + 1) % 4] or q[s] == q[(s + 2) % 4]
				if bad:
					continue
				ECO.add_face(o, q[0], q[1], q[2], q[3])
				var fa2: PackedColorArray = o["fa"]
				fa2[fa2.size() - 1] = col
				o["fa"] = fa2
	if ECO.face_count(o) == 0:
		return {}
	if local.size() == 1:
		o["bone"] = local[0]   # (all on one bone: rigid)
	else:
		o["bones"] = PackedStringArray(local)
		o["wb"] = wb
		o["ww"] = ww
	return o


# --- the wind clip -------------------------------------------------------------------------------------------------

## The shader's sway of height `y` (m): its horizontal displacement at time `t` (the shader's two frequencies - to whole
## turns of the loop).
static func sway_at(y: float, t: float, stiff: float, sway: float) -> Vector3:
	var wk := smoothstep(0.06, 0.7, WIND) * 1.5
	var k := wk * 0.04 * pow(maxf(maxf(y - stiff, 0.0) * sway, 0.0), 1.3)
	var w0 := TAU / LOOP_S
	var wx := roundf(1.7 / w0) * w0
	var wz := roundf(1.3 / w0) * w0
	return Vector3(sin(wx * t) * k, 0.0, cos(wz * t) * k * 0.7)


## A looping "wind" Animation for `bones` ([{name, parent, head, tail}]): each bone turned as the sway's slope along it.
static func wind_clip(bones: Array, stiff: float, sway: float) -> Animation:
	var a := Animation.new()
	a.length = LOOP_S
	a.loop_mode = Animation.LOOP_LINEAR
	a.step = 1.0 / FPS
	var rest: Array = []   # rest rotations (world)
	for b: Dictionary in bones:
		rest.append(_basis_along((b["tail"] as Vector3) - (b["head"] as Vector3)))
	var frames := int(LOOP_S * FPS) / FRAMES_A_KEY
	var absq: Array = []   # per bone, per key: the world turn
	for i in bones.size():
		absq.append([])
	for f in frames:
		var t := float(f * FRAMES_A_KEY) / FPS
		for i in bones.size():
			var b: Dictionary = bones[i]
			var h: Vector3 = b["head"]
			var e: Vector3 = b["tail"]
			var dir := e - h
			var l := dir.length()
			var q := Quaternion.IDENTITY
			if l > 1e-4 and i > 0:
				var du := sway_at(e.y, t, stiff, sway) - sway_at(h.y, t, stiff, sway)
				var nd := dir + du
				if nd.length() > 1e-6:
					q = Quaternion(dir.normalized(), nd.normalized())
			absq[i].append(q)
	for i in range(1, bones.size()):
		var live := false
		for q: Quaternion in absq[i]:
			live = live or q.get_angle() > 1e-5
		if not live:
			continue
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath("%s:%s" % [RIG_PATH, bones[i]["name"]]))
		var pr: int = bones[i]["parent"]
		var rb: Basis = rest[i]
		for f in frames:
			var qa: Quaternion = absq[i][f]
			var qp: Quaternion = absq[pr][f] if pr > 0 else Quaternion.IDENTITY
			var rl: Basis = (rest[pr] as Basis).inverse() * rb   # (the bone's rest, local: a pose is its whole local turn)
			var ql := rl * (rb.inverse() * Basis(qp.inverse() * qa) * rb)   # (local = rest^-1 * parentTurn^-1 * turn * rest)
			a.rotation_track_insert_key(tr, float(f * FRAMES_A_KEY) / FPS, ql.get_rotation_quaternion())
	return a


# --- the scene (the Animation editor's model) -----------------------------------------------------------------------

## The rig as a scene: `<id> > Rig > Skeleton3D > Body`, an AnimationPlayer with "wind".
static func scene_of(id: String, d: Dictionary) -> PackedScene:
	var root := Node3D.new()
	root.name = id
	var rig := Node3D.new()
	rig.name = "Rig"
	root.add_child(rig)
	var sk := Skeleton3D.new()
	sk.name = "Skeleton3D"
	rig.add_child(sk)
	var bones: Array = d["bones"]
	var gr: Array = []
	var names := PackedStringArray()
	for i in bones.size():
		var b: Dictionary = bones[i]
		names.append(b["name"])
		sk.add_bone(b["name"])
		sk.set_bone_parent(i, int(b["parent"]))
		var g := Transform3D(_basis_along((b["tail"] as Vector3) - (b["head"] as Vector3)), b["head"])
		gr.append(g)
		var pr: int = b["parent"]
		sk.set_bone_rest(i, (gr[pr] as Transform3D).affine_inverse() * g if pr >= 0 else g)
	sk.reset_bone_poses()
	var skin := Skin.new()
	for i in bones.size():
		skin.add_bind(i, (gr[i] as Transform3D).affine_inverse())
		skin.set_bind_name(i, bones[i]["name"])
	var mi := MeshInstance3D.new()
	mi.name = "Body"
	mi.mesh = skinned_mesh(d["ecm"], names)
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	lib.add_animation("wind", wind_clip(bones, float(d["stiff"]), float(d["sway"])))
	ap.add_animation_library("", lib)
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


## The model's objects meshed on the skeleton's bone order, one surface (vertex colours).
static func skinned_mesh(ecm: Dictionary, bone_names: PackedStringArray) -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var ix := PackedInt32Array()
	for o: Dictionary in ECM.objects(ecm):
		var r: Dictionary = MESH.mesh_object(o, {"lods": false, "bones": bone_names, "split_material": false})
		if str(r.get("error", "")) != "":
			continue
		var remap := PackedInt32Array()
		for b in r["bones"]:
			remap.append(maxi(bone_names.find(b), 0))
		for s: Dictionary in r["surfaces"]:
			var a: Array = s["arrays"]
			var base := vs.size()
			var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			vs.append_array(vp)
			ns.append_array(a[Mesh.ARRAY_NORMAL])
			if a[Mesh.ARRAY_COLOR] != null:
				cs.append_array(a[Mesh.ARRAY_COLOR])
			else:
				for i in vp.size():
					cs.append(Color(0.4, 0.5, 0.3))
			if a[Mesh.ARRAY_BONES] != null:
				var bo: PackedInt32Array = a[Mesh.ARRAY_BONES]
				for i in bo.size():
					bs.append(remap[bo[i]] if bo[i] < remap.size() else 0)
				ws.append_array(a[Mesh.ARRAY_WEIGHTS])
			else:
				for i in vp.size():
					bs.append_array(PackedInt32Array([0, 0, 0, 0]))
					ws.append_array(PackedFloat32Array([1.0, 0.0, 0.0, 0.0]))
			for i: int in a[Mesh.ARRAY_INDEX]:
				ix.append(i + base)
	var am := ArrayMesh.new()
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = vs
	arr[Mesh.ARRAY_NORMAL] = ns
	arr[Mesh.ARRAY_COLOR] = cs
	arr[Mesh.ARRAY_BONES] = bs
	arr[Mesh.ARRAY_WEIGHTS] = ws
	arr[Mesh.ARRAY_INDEX] = ix
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mat := StandardMaterial3D.new()
	mat.vertex_color_use_as_albedo = true
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.roughness = 0.9
	am.surface_set_material(0, mat)
	return am


## id -> scene (made once).
static var _scenes := {}


static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		var d := build(id.trim_prefix(PREFIX))
		if d.is_empty():
			return null
		_scenes[id] = scene_of(id, d)
	return _scenes[id]


## What Stage3D.info gives: fps, the clips, no materials.
static func info(id: String) -> Dictionary:
	var d := build(id.trim_prefix(PREFIX))
	return {"fps": FPS, "clips": {"wind": {"n": int(LOOP_S * FPS), "loop": true}}, "materials": {}, "stand_m": float(d.get("h", 2.0)) if not d.is_empty() else 2.0}
