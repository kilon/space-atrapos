extends RefCounted
## The animals, monsters and sea / sky creatures as ECurve objects BY PART on a skeleton, for editing in Morpheas and the
## Animation editor (2026-12-11; the plants' twin: plant_rig.gd). The game keeps drawing them as it does (pivot nodes swung
## by the gait, shaders swaying one mesh, the fox's and mammoth's skeletons); this is the edit view of the same creature -
## made from the very ECurve model Morpheas opens (creature_ec.gd: a layer a part, an object a loft), so nothing can drift.
##
## The rig of a model (`rig_model`, called on every creature entry's result through `rig_result` - one wrapper on the
## adapters, MorpheasAdapters.all): each PART is a unit (an object of the body's own layer too: wings and flukes are
## objects of it). A unit names its role (legs / wings / tail / neck / head / jaw / tentacles - by its part id; "head#eyeL"
## belongs to "head", "jaw#1t1L" to "jaw#1"), its bones follow its shape: a chain along it from where it meets the body
## (its end nearest the body's spine) to its tip, along the centres of its slices - a leg 2 bones, a wing 3, a tail 3, a
## tentacle 2 to 5, a long body (serpent, fish, whale) 3 to 6; a wide flat body (a ray) a centre and a chain each side.
## Every point is weighted to its chain's bones (two at most, blended over a joint); a part that is small or round sits on
## the nearest bone, rigid. A bone's parent is the nearest earlier bone. The fox and the mushroom mammoth keep their own
## skeletons (CosmosFox.BONES, CosmosMammoth.BONES - weights already in the model).
## Clips (`clips`): by the roles present - walk / run / idle (legs swung as CosmosCreature._gait swings them: same pace, same
## knee bend, a tail's sweep, a head's nod), fly / glide (wings), slither, swim, sway, bite - and for the fox and mammoth,
## their own Rig stepped over a cycle and recorded.
## No class_name: load by path.

const PR := preload("res://scripts/world/life/plant_rig.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
const MESH := preload("res://scripts/world/ecurve/ec_mesher.gd")

const BODY_IDS := ["", "body", "torso", "thorax", "disc", "hull"]
const FPS := 30.0
const RIG_PATH := "Rig/Skeleton3D"
const ADAPTERS := ["fauna", "creature", "fox", "mammoth", "dragonfly", "aeromanta", "monster", "fish", "kraken", "sky_whale", "arachne"]
const SKY_NAMES := ["Cloud leviathan", "Lantern whale", "Veil drifter"]
const FADE := 0.15              # the last share of a sampled loop blended into its first frames

static var _entries := {}
static var _cache := {}
static var _scenes := {}


# --- the creatures (ids for the Animation editor) -------------------------------------------------------------------

## id -> {adapter, params}: "creature_<species>" (every animal), "monster_<kind>", "sea_<fish species>" / "sea_kraken",
## "sky_<whale species>", "monster_arachne".
static func entries() -> Dictionary:
	if _entries.is_empty():
		for sp in CosmosFauna.SPECIES.keys():
			_entries["creature_" + str(sp)] = {"adapter": "fauna", "params": {"species": str(sp)}}
		for k in CosmosMonster.KINDS:
			_entries["monster_" + str(k)] = {"adapter": "monster", "params": {"kind": str(k)}}
		for sp in (load("res://scripts/sim/fish.gd") as GDScript).SPECIES.keys():
			_entries["sea_" + str(sp)] = {"adapter": "fish", "params": {"species": str(sp)}}
		_entries["sea_kraken"] = {"adapter": "kraken", "params": {}}
		for n in SKY_NAMES:
			_entries["sky_" + n.to_lower().replace(" ", "_")] = {"adapter": "sky_whale", "params": {"species": n}}
		_entries["monster_arachne"] = {"adapter": "arachne", "params": {"frame": "0"}}
	return _entries


static func ids() -> Array:
	var out: Array = entries().keys()
	out.sort()
	return out


static func is_creature(id: String) -> bool:
	return entries().has(id)


## The model (a Morpheas entry's, rigged) of creature `id`: {ecm, bones, hints, name, objects, faces, h}. Cached.
static func build(id: String) -> Dictionary:
	if _cache.has(id):
		return _cache[id]
	var e: Dictionary = entries().get(id, {})
	if e.is_empty():
		return {}
	var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), str(e["adapter"]))
	if a.is_empty():
		return {}
	var p := MorpheasAdapters.defaults(a)
	p.merge(e["params"], true)
	# (built with cages whatever the asset: the rig and its clips live on the cage model - since 0122 plain builds have none)
	var r: Dictionary = load("res://scripts/world/ecurve/ec_edited.gd").with_cages(func():
		return (a["build"] as Callable).call(load(str(a["source"])), {"emp": "", "seed": 1, "params": p}))
	if r.get("node") is Node:
		(r["node"] as Node).free()
	var d := from_model(r.get("model"), id)
	if not d.is_empty():
		_cache[id] = d
	return d


## A rigged model's summary ({} when it carries no rig).
static func from_model(m: Variant, id: String) -> Dictionary:
	if not m is Dictionary or not ((m as Dictionary).get("rig") is Dictionary):
		return {}
	var rig: Dictionary = m["rig"]
	if not (rig.get("bones") is Array) or (rig["bones"] as Array).is_empty():
		return {}
	var n := 0
	var faces := 0
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for L: Dictionary in m["layers"]:
		for o: Dictionary in L["objects"]:
			n += 1
			faces += ECO.face_count(o)
			var xf: Transform3D = o.get("xf", Transform3D.IDENTITY)
			for q: Vector3 in o["p"]:
				var w: Vector3 = xf * q
				lo = lo.min(w)
				hi = hi.max(w)
	return {"ecm": m, "bones": rig["bones"], "hints": rig.get("hints", {}), "name": id, "objects": n, "faces": faces, "h": maxf(hi.y, 0.3), "lo": lo, "hi": hi}


# --- the wrapper on the adapters -------------------------------------------------------------------------------------

## An adapter's result `r` (adapter `aid`, build context `c`) with its model rigged - or `r` as it is.
static func rig_result(aid: String, c: Dictionary, r: Dictionary) -> Dictionary:
	if not r.get("model") is Dictionary:
		return r
	var m: Dictionary = r["model"]
	if (m.get("rig", {}) as Dictionary).has("bones") or m.get("layers", []).is_empty():
		return r
	var h := hints_for(aid, c.get("params", {}), int(c.get("seed", 1)))
	if h.is_empty():
		return r
	var rig := rig_model(m, h)
	if not rig.is_empty():
		r["note"] = "%s - %d bones; the Animation editor's \"%s\" has its clips" % [str(r.get("note", "")), (rig["bones"] as Array).size(), str(h.get("id", ""))]
	return r


## What the clips need to know of the creature (from the game's own species data).
static func hints_for(aid: String, params: Dictionary, seed: int) -> Dictionary:
	var species := ""
	match aid:
		"fauna", "creature":
			species = str(params.get("species", "goat"))
		"fox":
			species = "fox"
		"mammoth":
			species = "mykelephas"
		"dragonfly":
			species = "dragonfly"
		"aeromanta":
			species = "aeromanta"
		"monster":
			return {"family": "monster", "id": "monster_" + str(params.get("kind", "cetus")), "kind": str(params.get("kind", "cetus"))}
		"fish":
			return {"family": "sea", "id": "sea_" + str(params.get("species", "tsipoura")), "species": str(params.get("species", "")), "wave": 0.32}
		"kraken":
			return {"family": "sea", "id": "sea_kraken", "species": "kraken", "wave": 0.2}
		"sky_whale":
			return {"family": "sky", "id": "sky_" + str(params.get("species", SKY_NAMES[0])).to_lower().replace(" ", "_"), "vertical": true, "wave": 0.12}
		"arachne":
			return {"family": "arachne", "id": "monster_arachne", "only_layer": "spider"}
		_:
			return {}
	if not CosmosFauna.SPECIES.has(species):
		return {}
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var k: Dictionary = CosmosFauna.shaped(species, rng, {})
	var h := {"family": "fauna", "id": "creature_" + species, "species": species, "plan": CreatureLook.plan_of(k), "walk": float(k.get("walk", 1.0)), "run": float(k.get("run", 2.0)),
		"size": float(k.get("size", 1.0)) * float(k.get("scale", 1.0)), "leg_len": float(k.get("leg_len", 0.6)), "body": k.get("body", Vector3(0.6, 0.6, 1.2)),
		"splay": bool(k.get("splay", false)), "dragon": int(k.get("dragon", 0)), "flies": float(k.get("alt", 0.0)) > 0.0,
		"tint": k.get("c1", Color(0.55, 0.5, 0.45))}
	match str(k.get("model", "")):
		"fox":
			h["own"] = "res://scripts/world/life/cosmos_fox.gd"
		"mammoth":
			h["own"] = "res://scripts/world/life/cosmos_mammoth.gd"
	if CosmosCreature.RIGGED.has(str(k.get("model", ""))):   # (a dinosaur: its own skeleton and Rig)
		h["own"] = CosmosCreature.RIGGED[str(k["model"])]
	return h


# --- geometry helpers --------------------------------------------------------------------------------------------------

static func _world(o: Dictionary) -> PackedVector3Array:
	var xf: Transform3D = o.get("xf", Transform3D.IDENTITY)
	var out := PackedVector3Array()
	for q: Vector3 in o["p"]:
		out.append(xf * q)
	return out


static func _bounds(pts: PackedVector3Array) -> Array:
	var lo := Vector3(1e9, 1e9, 1e9)
	var hi := -lo
	for p in pts:
		lo = lo.min(p)
		hi = hi.max(p)
	return [lo, hi]


static func _dims(lo: Vector3, hi: Vector3) -> Array:   # [longest, second, third] extents
	var d := [hi.x - lo.x, hi.y - lo.y, hi.z - lo.z]
	d.sort()
	d.reverse()
	return d


## The polyline through the centres of `pts`'s slices between `start` and `tip` (arc lengths cl).
static func _centre_line(pts: PackedVector3Array, start: Vector3, tip: Vector3, slices: int) -> PackedVector3Array:
	var axis := tip - start
	var L := axis.length()
	var out := PackedVector3Array([start])
	if L < 1e-6:
		out.append(tip + Vector3(0, 1e-3, 0))
		return out
	var dir := axis / L
	var sum: Array = []
	var cnt: Array = []
	for i in slices:
		sum.append(Vector3.ZERO)
		cnt.append(0)
	for p in pts:
		var s := clampf((p - start).dot(dir) / L, 0.0, 0.9999)
		var i := int(s * slices)
		sum[i] += p
		cnt[i] += 1
	for i in slices:
		if cnt[i] > 0:
			var c: Vector3 = sum[i] / float(cnt[i])
			if c.distance_to(out[out.size() - 1]) > L * 0.02 and c.distance_to(tip) > L * 0.02:
				out.append(c)
	out.append(tip)
	return out


static func _lengths(c: PackedVector3Array) -> PackedFloat32Array:
	var cl := PackedFloat32Array([0.0])
	for i in range(1, c.size()):
		cl.append(cl[i - 1] + c[i].distance_to(c[i - 1]))
	return cl


static func _role(key: String) -> String:
	var b := key.get_slice("#", 0).to_lower()
	var s := key.get_slice("#", 1).to_lower() if key.contains("#") else ""
	if b.begins_with("legs") or b == "leg":
		return "wing" if s.begins_with("wing") else ("tentacle" if s.begins_with("tentacle") else "leg")
	if b.begins_with("wing"):
		return "wing"
	if b.begins_with("tail"):
		return "tail"
	if b.begins_with("neck"):
		return "neck"
	if b.begins_with("head"):
		return "head"
	if b.begins_with("jaw"):
		return "jaw"
	if b.begins_with("arm") or b.begins_with("tentacle"):
		return "tentacle"
	return "part"


## The part a placed object belongs to: its id up to the "/" (ec_model puts one there), else the whole id.
static func _unit_of(o: Dictionary) -> String:
	var id := str(o["id"])
	return id.get_slice("/", 0) if id.contains("/") else id


static func _clean(s: String) -> String:
	return s.replace("#", "_").replace(" ", "_").replace("/", "_").replace(":", "_").replace(".", "_")


# --- the rig ----------------------------------------------------------------------------------------------------------

## ECM `ecm` rigged in place (objects bound to bones, ecm["rig"] = {bones, hints}); the rig's dictionary, {} if none.
static func rig_model(ecm: Dictionary, hints: Dictionary) -> Dictionary:
	var rig: Dictionary = _own_rig(ecm, hints) if str(hints.get("own", "")) != "" else _auto_rig(ecm, hints)
	if rig.is_empty():
		return {}
	rig["hints"] = hints
	ecm["rig"] = rig
	return rig


## The fox's / mushroom mammoth's skeleton: bones of the script's BONES, the model's weights already on them.
static func _own_rig(ecm: Dictionary, hints: Dictionary) -> Dictionary:
	var sc: GDScript = load(str(hints["own"]))
	var table: Array = sc.get_script_constant_map()["BONES"]
	var bones: Array = []
	var kids := {}
	for i in table.size():
		var p := int(table[i][1])
		kids[p] = int(kids.get(p, 0)) + 1
	for i in table.size():
		var b: Array = table[i]
		var head: Vector3 = b[2]
		var tail := head
		var n := 0
		var sum := Vector3.ZERO
		for j in table.size():
			if int(table[j][1]) == i:
				sum += table[j][2]
				n += 1
		if n > 0:
			tail = sum / float(n)
		elif int(b[1]) >= 0:
			tail = head + (head - (table[int(b[1])][2] as Vector3)).normalized() * 0.08
		else:
			tail = head + Vector3(0, 0.1, 0)
		bones.append({"name": str(b[0]), "parent": int(b[1]), "head": head, "tail": tail, "role": _own_role(str(b[0])), "side": -1.0 if str(b[0]).contains("_l") or str(b[0]).begins_with("fl") or str(b[0]).begins_with("hl") else 1.0, "idx": 0, "unit": str(b[0]), "k": 0})
	return {"bones": bones, "own": str(hints["own"]), "plain": true}


static func _own_role(n: String) -> String:
	if n.begins_with("tail"):
		return "tail"
	if n.begins_with("head"):
		return "head"
	if n.begins_with("neck"):
		return "neck"
	if n.begins_with("pelvis") or n.begins_with("chest") or n.begins_with("spine"):
		return "spine"
	return "own"


static func _auto_rig(ecm: Dictionary, hints: Dictionary) -> Dictionary:
	# (1) the units: objects grouped by part
	var units := {}
	var order: Array = []
	var only := str(hints.get("only_layer", ""))
	for L: Dictionary in ecm["layers"]:
		for o: Dictionary in L["objects"]:
			var key := _unit_of(o)
			if only != "" and str(L["id"]) != only:
				key = "static"
			elif key in BODY_IDS:
				key = "body|" + str(o["id"])
			if not units.has(key):
				units[key] = {"key": key, "objs": [], "pts": PackedVector3Array()}
				order.append(key)
			var U: Dictionary = units[key]
			U["objs"].append(o)
			U["pts"].append_array(_world(o))
	if units.is_empty():
		return {}
	var all_lo := Vector3(1e9, 1e9, 1e9)
	var all_hi := -all_lo
	var main := ""
	var main_v := -1.0
	for key: String in order:
		var U: Dictionary = units[key]
		var bb := _bounds(U["pts"])
		U["lo"] = bb[0]
		U["hi"] = bb[1]
		U["dims"] = _dims(bb[0], bb[1])
		U["centre"] = ((bb[0] as Vector3) + (bb[1] as Vector3)) * 0.5
		U["role"] = _role(key) if not key.begins_with("body|") else "body"
		all_lo = all_lo.min(bb[0])
		all_hi = all_hi.max(bb[1])
		if key.begins_with("body|"):
			var d: Array = U["dims"]
			var vol: float = float(d[0]) * maxf(float(d[1]), 1e-3) * maxf(float(d[2]), 1e-3)
			if vol > main_v:
				main_v = vol
				main = key
	if main == "":   # (a model with no body layer: the biggest unit)
		for key: String in order:
			var d: Array = units[key]["dims"]
			var vol: float = float(d[0]) * maxf(float(d[1]), 1e-3) * maxf(float(d[2]), 1e-3)
			if vol > main_v:
				main_v = vol
				main = key
		units[main]["role"] = "body"
	var M: Dictionary = units[main]
	var S: float = float((M["dims"] as Array)[0])
	var C: Vector3 = M["centre"]
	var has_legs := false
	for key: String in order:
		has_legs = has_legs or str(units[key]["role"]) == "leg"
	var bones: Array = []
	var root_head := Vector3(C.x, all_lo.y, C.z)
	PR._bone(bones, "root", -1, root_head, root_head + Vector3(0, 0.1 * S, 0), "")
	bones[0].merge({"role": "root", "side": 0.0, "idx": 0, "unit": "root", "k": 0})
	# (2) the body: a spine (long), a centre and a chain each side (wide and flat), or one bone
	var md: Array = M["dims"]
	var ext: Vector3 = (M["hi"] as Vector3) - (M["lo"] as Vector3)
	var span := ext.x >= ext.z * 1.6 and ext.x >= ext.y * 3.0
	var along: Vector3 = Vector3(1, 0, 0) if span else (Vector3(0, 1, 0) if ext.y > ext.z * 1.3 and ext.y > ext.x else Vector3(0, 0, 1))
	var ratio: float = float(md[0]) / maxf(float(md[1]), 1e-3)
	var main_bones: Array = []
	var side_chains := {}   # span body: side -> bone indices
	var bounds := PackedFloat32Array()
	if span:
		var half := ext.x * 0.5
		var cb := PR._bone(bones, "body", 0, Vector3(C.x - half * 0.15, C.y, C.z), Vector3(C.x + half * 0.15, C.y, C.z), "")
		bones[cb].merge({"role": "spine", "side": 0.0, "idx": 0, "unit": main, "k": 0})
		main_bones = [cb]
		for sd in [-1.0, 1.0]:
			var pts := PackedVector3Array()
			for p in M["pts"]:
				if p.x * sd > half * 0.12:
					pts.append(p)
			var a := Vector3(C.x + sd * half * 0.15, C.y, C.z)
			var b := Vector3(C.x + sd * half, C.y, C.z)
			var cl2 := _centre_line(pts, a, b, 6) if pts.size() > 3 else PackedVector3Array([a, b])
			var cls := _lengths(cl2)
			var chain: Array = []
			var prev := cb
			for k in 2:
				var nm := "wing_%s%s" % ["L" if sd < 0 else "R", "" if k == 0 else ".1"]
				prev = PR._bone(bones, nm, prev, PR._at(cl2, cls, float(k) / 2.0), PR._at(cl2, cls, float(k + 1) / 2.0), "")
				bones[prev].merge({"role": "wing", "side": sd, "idx": 0, "unit": main, "k": k})
				chain.append(prev)
			side_chains[sd] = {"bones": chain, "line": cl2, "cl": cls}
	else:
		var K := 1
		if ratio >= 1.8:
			K = 2 if (has_legs and ratio < 3.2) else clampi(roundi(ratio * 1.2) + 2, 3, 6)
		# (the spine's ends: the body's extreme points along `along`, through its middle)
		var lo_p := C
		var hi_p := C
		var best_lo := 1e9
		var best_hi := -1e9
		for p in M["pts"]:
			var s: float = (p as Vector3).dot(along)
			if s < best_lo:
				best_lo = s
			if s > best_hi:
				best_hi = s
		lo_p = C + along * (best_lo - C.dot(along))
		hi_p = C + along * (best_hi - C.dot(along))
		var line := _centre_line(M["pts"], lo_p, hi_p, maxi(6, K * 3)) if K > 1 else PackedVector3Array([lo_p, hi_p])   # (a creature faces -z: it starts at the head end)
		var cl := _lengths(line)
		var prev := 0
		for k in K:
			var nm := "body" if K == 1 else ("body.%d" % k if k > 0 else "body")
			prev = PR._bone(bones, nm, prev, PR._at(line, cl, float(k) / K), PR._at(line, cl, float(k + 1) / K), "")
			bones[prev].merge({"role": "spine", "side": 0.0, "idx": k, "unit": main, "k": k})
			main_bones.append(prev)
		M["line"] = line
		M["cl"] = cl
	M["bones"] = main_bones
	# the body's spine segment (where limbs meet it)
	var sp_a: Vector3 = bones[main_bones[0]]["head"]
	var sp_b: Vector3 = bones[main_bones[main_bones.size() - 1]]["tail"]
	if span:
		sp_a = Vector3(C.x - 0.01, C.y, C.z)
		sp_b = Vector3(C.x + 0.01, C.y, C.z)
	# (3) the other units, nearest the body first
	var rest: Array = []
	for key: String in order:
		if key != main:
			rest.append(key)
	for key: String in rest:
		var U: Dictionary = units[key]
		var best := INF
		for p in U["pts"]:
			best = minf(best, PR._seg_dist(p, sp_a, sp_b))
		U["near"] = best
	for key: String in rest:   # (a part of another unit: "head#hair1" of "head", "jaw#1t1L" of "jaw#1" - the longest unit its id begins with)
		var sub_of := ""
		for other: String in rest:
			if other != key and not other.begins_with("body|") and key.begins_with(other) and other.length() > sub_of.length() and str(units[key]["role"]) != "tentacle":
				sub_of = other
		units[key]["sub_of"] = sub_of
	rest.sort_custom(func(x, y):
		var sx := 1 if str(units[x]["sub_of"]) != "" else 0
		var sy := 1 if str(units[y]["sub_of"]) != "" else 0
		return [sx, float(units[x]["near"])] < [sy, float(units[y]["near"])])
	var legs: Array = []
	var tent_n := 0
	var rigid_later: Array = []
	var by_name := {}
	for key: String in rest:
		var U: Dictionary = units[key]
		var role: String = str(U["role"])
		var d: Array = U["dims"]
		var d0 := float(d[0])
		var sub_of: String = str(U["sub_of"])
		var chain_it := false
		var K := 1
		if key == "static":
			chain_it = false
		elif sub_of != "":   # (a part of another: rigid on it - unless it's a long thing of its own, a lock of hair, a spine)
			chain_it = role in ["part", "head", "neck"] and d0 >= 0.25 * S and d0 >= 2.0 * maxf(float(d[1]), 1e-3)
			K = 3 if d0 >= 0.4 * S else 2
		elif role == "part" or role == "body":
			chain_it = d0 >= 0.18 * S and d0 >= 2.0 * maxf(float(d[1]), 1e-3)
			K = 2 if d0 >= 0.4 * S else 1
		else:
			chain_it = true
			match role:
				"leg":
					K = 2 if d0 > 0.1 * S else 1
				"wing":
					K = 3 if d0 > 0.12 * S else 2
				"tail":
					K = 3 if d0 >= 0.15 * S else (2 if d0 >= 0.07 * S else 1)
				"neck":
					K = 2 if d0 > 0.12 * S else 1
				"tentacle":
					K = clampi(roundi(d0 / maxf(S, 1e-3) * 2.0) + 1, 2, 5)
				_:
					K = 1
		if not chain_it:
			rigid_later.append(key)
			continue
		# its chain: from where it meets the spine to its tip
		var pts: PackedVector3Array = U["pts"]
		var start := pts[0]
		var sd := INF
		for p in pts:
			var dd := PR._seg_dist(p, sp_a, sp_b)
			if dd < sd:
				sd = dd
				start = p
		var tip := start
		for p in pts:
			if p.distance_to(start) > tip.distance_to(start):
				tip = p
		var line := _centre_line(pts, start, tip, maxi(6, K * 3))
		var cl := _lengths(line)
		var side := 0.0 if absf((U["centre"] as Vector3).x - C.x) < 0.04 * S else signf((U["centre"] as Vector3).x - C.x)
		# (its first bone's parent: the nearest earlier bone, the root excluded)
		var pb := 0
		var pd := INF
		var cands: Array = range(1, bones.size())
		if sub_of != "" and units[sub_of].has("bones"):
			cands = units[sub_of]["bones"]
		for bi: int in cands:
			var dd := PR._seg_dist(start, bones[bi]["head"], bones[bi]["tail"])
			if dd < pd:
				pd = dd
				pb = bi
		var base := _clean(key.trim_prefix("body|"))
		if by_name.has(base):
			base += "_%d" % by_name.size()
		by_name[base] = true
		var idx := 0
		match role:
			"leg":
				legs.append(key)
			"tentacle":
				tent_n += 1
				idx = tent_n - 1
		U["side"] = side
		var chain: Array = []
		var prev := pb
		for k in K:
			var nm := base if k == 0 else "%s.%d" % [base, k]
			prev = PR._bone(bones, nm, prev, PR._at(line, cl, float(k) / K), PR._at(line, cl, float(k + 1) / K), "")
			bones[prev].merge({"role": "part" if (role == "body" or sub_of != "") else role, "side": side, "idx": idx, "unit": key, "k": k})
			chain.append(prev)
		U["bones"] = chain
		U["line"] = line
		U["cl"] = cl
	# the legs' pair numbers (front to hind, per side) and the tentacles' count
	for sd in [-1.0, 0.0, 1.0]:
		var mine: Array = legs.filter(func(k): return float(units[k]["side"]) == sd)
		mine.sort_custom(func(x, y): return (units[x]["centre"] as Vector3).z < (units[y]["centre"] as Vector3).z)
		for i in mine.size():
			for bi: int in units[mine[i]]["bones"]:
				bones[bi]["idx"] = i
	for U: Dictionary in units.values():
		if U.has("bones") and str(U["role"]) == "tentacle":
			for bi: int in U["bones"]:
				bones[bi]["count"] = tent_n
	# (4) the bindings
	var names := PackedStringArray()
	for b: Dictionary in bones:
		names.append(b["name"])
	var tint_i := 0
	for key: String in order:
		var U: Dictionary = units[key]
		for o: Dictionary in U["objs"]:
			o["tint_i"] = tint_i
			tint_i += 1
			var chain: Array = U.get("bones", [])
			if key == "static":
				_rigid(o, names[0])
			elif span and key == main:
				_bind_span(o, bones, main_bones[0], side_chains, ext.x * 0.5, C.x)
			elif not chain.is_empty():
				_bind_chain(o, bones, chain, U["line"], U["cl"])
			elif rigid_later.has(key):
				var so: String = str(U.get("sub_of", ""))
				var cand: Array = units[so]["bones"] if so != "" and units[so].has("bones") else []
				_rigid(o, names[_nearest_bone(bones, U["centre"], 1, cand)])
	var bd: Array = []
	for b: Dictionary in bones:
		bd.append(b)
	return {"bones": bd}


static func _nearest_bone(bones: Array, p: Vector3, from: int, cand := []) -> int:
	var best := mini(from, bones.size() - 1)
	var bd := INF
	for i: int in (cand if not cand.is_empty() else range(from, bones.size())):
		var d := PR._seg_dist(p, bones[i]["head"], bones[i]["tail"])
		if d < bd:
			bd = d
			best = i
	return best


static func _rigid(o: Dictionary, bone: String) -> void:
	o["bone"] = bone
	o.erase("wb")
	o.erase("ww")
	o.erase("bones")


## Weights of arc fraction `t` over `n` equal segments (bones `chain[0..n-1]`): the two bones it blends, over a joint.
static func _w(t: float, n: int) -> Array:
	var u := t * n
	var j := clampi(roundi(u), 0, n)
	if n == 1 or j <= 0 or j >= n:
		return [clampi(floori(u), 0, n - 1), 0, 1.0, 0.0]
	var wj := smoothstep(-0.3, 0.3, u - j)
	return [j - 1, j, 1.0 - wj, wj]


static func _bind(o: Dictionary, pick: Callable) -> void:
	var local: Array = []
	var wb := PackedInt32Array()
	var ww := PackedFloat32Array()
	var xf: Transform3D = o.get("xf", Transform3D.IDENTITY)
	var lidx := func(nm: String) -> int:
		var i := local.find(nm)
		if i < 0:
			local.append(nm)
			i = local.size() - 1
		return i
	for q: Vector3 in o["p"]:
		var r: Array = pick.call(xf * q)   # [bone name a, bone name b, wa, wb]
		var a: int = lidx.call(r[0])
		var b: int = lidx.call(r[1]) if float(r[3]) > 0.0 else 0
		wb.append_array(PackedInt32Array([a, b, 0, 0]))
		ww.append_array(PackedFloat32Array([r[2], r[3], 0.0, 0.0]))
	if local.size() == 1:
		_rigid(o, local[0])
		return
	o["bone"] = ""
	o["bones"] = PackedStringArray(local)
	o["wb"] = wb
	o["ww"] = ww


static func _bind_chain(o: Dictionary, bones: Array, chain: Array, line: PackedVector3Array, cl: PackedFloat32Array) -> void:
	var n := chain.size()
	if n == 1:
		_rigid(o, bones[chain[0]]["name"])
		return
	var pick := func(p: Vector3) -> Array:
		var t := float(PR._near(line, cl, p)[1])
		var w := _w(t, n)
		return [bones[chain[int(w[0])]]["name"], bones[chain[int(w[1])]]["name"], w[2], w[3]]
	_bind(o, pick)


## A wide flat body: the centre bone near the middle, each side's chain outward by |x| (two bones a side).
static func _bind_span(o: Dictionary, bones: Array, centre: int, sides: Dictionary, half: float, cx: float) -> void:
	var pick := func(p: Vector3) -> Array:
		var u := clampf(absf(p.x - cx) / maxf(half, 1e-6), 0.0, 1.0)
		var sd := -1.0 if p.x < cx else 1.0
		var ch: Array = sides[sd]["bones"]
		var cn: String = bones[centre]["name"]
		if u < 0.12:
			return [cn, cn, 1.0, 0.0]
		if u < 0.24:
			var w := smoothstep(0.12, 0.24, u)
			return [cn, bones[ch[0]]["name"], 1.0 - w, w]
		var t := (u - 0.24) / 0.76
		var w2 := _w(t, 2)
		return [bones[ch[int(w2[0])]]["name"], bones[ch[int(w2[1])]]["name"], w2[2], w2[3]]
	_bind(o, pick)


# --- the clips ---------------------------------------------------------------------------------------------------------

static func _rest_basis(b: Dictionary, plain: bool) -> Basis:
	return Basis() if plain else PR._basis_along((b["tail"] as Vector3) - (b["head"] as Vector3))


## An Animation of `length` s: each bone `i` turned at time t by fn.call(i, t) - a world-frame turn relative to its
## parent's - written as the bone's local rotation. `key` frames a key.
static func _clip(bones: Array, length: float, fn: Callable, plain := false, key := 2) -> Animation:
	var a := Animation.new()
	a.length = length
	a.loop_mode = Animation.LOOP_LINEAR
	a.step = 1.0 / FPS
	var frames := maxi(int(round(length * FPS)) / key, 2)
	var q: Array = []
	for i in bones.size():
		q.append([])
	for f in frames:
		var t := length * float(f) / float(frames)
		for i in bones.size():
			q[i].append(fn.call(i, t) if i > 0 else Quaternion.IDENTITY)
	for i in range(1, bones.size()):
		var live := false
		for r: Quaternion in q[i]:
			live = live or r.get_angle() > 1e-5
		if not live:
			continue
		var tr := a.add_track(Animation.TYPE_ROTATION_3D)
		a.track_set_path(tr, NodePath("%s:%s" % [RIG_PATH, bones[i]["name"]]))
		var rb := _rest_basis(bones[i], plain)
		var rl := _rest_basis(bones[int(bones[i]["parent"])], plain).inverse() * rb   # (a pose is the bone's whole local turn - Godot's rest is only where it starts)
		for f in frames:
			var ql := rl * (rb.inverse() * Basis(q[i][f]) * rb)
			a.rotation_track_insert_key(tr, length * float(f) / float(frames), ql.get_rotation_quaternion())
	return a


static func _bones_of(bones: Array, role: String) -> Array:
	var out: Array = []
	for i in bones.size():
		if str(bones[i].get("role", "")) == role:
			out.append(i)
	return out


## How many bones deep into the spine / tail chain bone `i` is (the swim wave's lag).
static func _depth(bones: Array, i: int) -> int:
	var d := 0
	var p: int = bones[i]["parent"]
	while p > 0:
		if str(bones[p].get("role", "")) in ["spine", "tail", "neck"]:
			d += 1
		p = bones[p]["parent"]
	return d


## {rate: stride phase a second, swing, period} of a walking creature at `v` m/s (CosmosCreature._gait's own arithmetic).
static func gait(h: Dictionary, v: float) -> Dictionary:
	var size := maxf(float(h.get("size", 1.0)), 0.05)
	var swing := clampf(v / maxf(float(h.get("walk", 1.0)), 0.5), 0.0, 1.6) * 0.45
	var b: Vector3 = h.get("body", Vector3(0.6, 0.6, 1.2))
	var reach_m := 2.0 * (float(h.get("leg_len", 0.6)) + b.y * 0.35) * size * sin(swing)
	var rate := clampf(v * PI / maxf(reach_m, 0.05), 2.0, 26.0) if v > 0.05 else 2.0
	return {"rate": rate, "swing": swing}


## Every clip a creature with these bones has: {name: Animation}.
static func clips(bones: Array, h: Dictionary) -> Dictionary:
	var out := {}
	if bones.is_empty():
		return out
	if h.has("own"):
		return _own_clips(bones, h)
	var legs := _bones_of(bones, "leg")
	var wings := _bones_of(bones, "wing")
	var tents := _bones_of(bones, "tentacle")
	var jaws := _bones_of(bones, "jaw")
	var heads := _bones_of(bones, "head")
	var tails := _bones_of(bones, "tail")
	var spine := _bones_of(bones, "spine")
	var long_body := spine.size() >= 3
	var fam := str(h.get("family", ""))
	var splay := bool(h.get("splay", false))
	var dragon := int(h.get("dragon", 0)) > 0
	# the legged: walk, run
	if not legs.is_empty():
		for gname in ["walk", "run"]:
			var v := float(h.get("walk", 1.0)) if gname == "walk" else float(h.get("run", 2.0))
			var g := gait(h, v)
			var rate := float(g["rate"])
			var swing := float(g["swing"])
			var length := 2.0 * TAU / rate
			out[gname] = _clip(bones, length, func(i: int, t: float) -> Quaternion:
				return _walk_pose(bones, i, rate * t, swing, splay, true), false, 1 if length < 1.5 else 2)
	# the winged: fly / glide
	if not wings.is_empty():
		var beat := 3.0 if fam == "fauna" and str(h.get("plan", "")) == "bird" else (5.0 if str(h.get("species", "")) in ["dragonfly", "firefly", "moth"] else 1.2)
		if str(h.get("species", "")) == "aeromanta":
			beat = 0.6
		var amp := 0.6 if beat > 1.0 else 0.28
		var per := 1.0 / beat
		var flen := maxf(per, 0.5) if beat > 1.0 else 2.0 / beat
		flen = ceilf(flen / per) * per
		out["fly"] = _clip(bones, flen, func(i: int, t: float) -> Quaternion:
			return _wing_pose(bones, i, TAU * beat * t, amp), false, 1)
		out["glide"] = _clip(bones, 4.0, func(i: int, t: float) -> Quaternion:
			return _wing_pose(bones, i, TAU * t / 4.0 * 1.0, amp * 0.18), false, 2)
	# the long bodied (serpents, fish, whales, monsters): slither / swim / sway
	if long_body or dragon or fam in ["sea", "sky", "monster"]:
		var wave := float(h.get("wave", 0.2))
		var vertical := bool(h.get("vertical", false))
		var per := 1.6 if fam != "sky" else 6.0
		var name := "slither" if dragon else ("sway" if fam == "monster" else "swim")
		per = 4.0 if fam == "monster" else per
		if fam == "monster":
			wave = 0.1
		out[name] = _clip(bones, per, func(i: int, t: float) -> Quaternion:
			return _swim_pose(bones, i, TAU * t / per, wave, vertical, dragon), false, 2)
	if not tents.is_empty():
		var per2 := 4.0
		out["sway"] = _clip(bones, per2, func(i: int, t: float) -> Quaternion:
			return _tentacle_pose(bones, i, TAU * t / per2), false, 2)
	if not jaws.is_empty():
		out["bite"] = _clip(bones, 3.0, func(i: int, t: float) -> Quaternion:
			return _jaw_pose(bones, i, t / 3.0), false, 2)
	# always an idle: breathing, the head's nod, the tail's sway, wings folded
	var per3 := 4.0
	out["idle"] = _clip(bones, per3, func(i: int, t: float) -> Quaternion:
		return _idle_pose(bones, i, TAU * t / per3, str(h.get("plan", ""))), false, 2)
	return out


static func _walk_pose(bones: Array, i: int, ph: float, swing: float, splay: bool, folded: bool) -> Quaternion:
	var b: Dictionary = bones[i]
	var role := str(b["role"])
	var k := int(b["k"])
	match role:
		"leg":
			var side := float(b["side"])
			var idx := int(b["idx"])
			var off := (0.0 if side < 0 else PI) + idx * PI * 0.5
			if splay:
				off = PI * ((idx + (1 if side > 0.0 else 0)) % 2)
				if k == 0:
					return Quaternion(Vector3.UP, side * sin(ph + off) * swing * 0.9)
				return Quaternion.IDENTITY
			if k == 0:
				return Quaternion(Vector3.RIGHT, sin(ph + off) * swing)
			if k == 1:
				return Quaternion(Vector3.RIGHT, -maxf(0.0, cos(ph + off)) * swing * 1.5)
		"tail":
			return Quaternion(Vector3.UP, sin(ph * 0.5) * 0.4 / float(maxi(_chain_len(bones, b), 1)))
		"head":
			return Quaternion(Vector3.RIGHT, sin(ph * 0.5) * 0.08)
		"wing":
			if folded and k == 0:
				var s := float(b["side"])
				return Quaternion.from_euler(Vector3(1.2, -s * 1.35, s * 0.12))
	return Quaternion.IDENTITY


static func _chain_len(bones: Array, b: Dictionary) -> int:
	var n := 0
	for o: Dictionary in bones:
		if o["unit"] == b["unit"]:
			n += 1
	return n


static func _wing_pose(bones: Array, i: int, ph: float, amp: float) -> Quaternion:
	var b: Dictionary = bones[i]
	if str(b["role"]) != "wing":
		if str(b["role"]) == "tail":
			return Quaternion(Vector3.RIGHT, sin(ph - 1.0) * 0.06)
		return Quaternion.IDENTITY
	var k := int(b["k"])
	var s := float(b["side"])
	if s == 0.0:
		s = 1.0
	var lead := PI if int(b["idx"]) % 2 == 1 else 0.0   # (a second pair beats against the first - a dragonfly's)
	var ang := amp * sin(ph - 0.5 * k + lead) * (1.0 if k == 0 else 0.55)
	return Quaternion(Vector3(0, 0, 1), s * ang)


static func _swim_pose(bones: Array, i: int, ph: float, amp: float, vertical: bool, dragon: bool) -> Quaternion:
	var b: Dictionary = bones[i]
	var role := str(b["role"])
	if role not in ["spine", "tail", "neck", "part", "fin"]:
		return Quaternion.IDENTITY
	var d := _depth(bones, i)
	var a := amp * (0.45 + 0.2 * d) * sin(ph - d * (1.1 if not dragon else 1.7))
	if role == "part":
		a *= 0.6
	return Quaternion(Vector3.RIGHT if vertical else Vector3.UP, a)


static func _tentacle_pose(bones: Array, i: int, ph: float) -> Quaternion:
	var b: Dictionary = bones[i]
	if str(b["role"]) != "tentacle":
		return Quaternion.IDENTITY
	var n := maxi(int(b.get("count", 1)), 1)
	var a := TAU * float(b["idx"]) / float(n)
	var k := int(b["k"])
	var f := 1.0 if k == 0 else 0.6
	return Quaternion(Vector3.RIGHT, sin(ph * 0.8 - 0.6 * k + a) * 0.3 * f) * Quaternion(Vector3(0, 0, 1), cos(ph * 0.7 - 0.6 * k + a) * 0.3 * f)


static func _jaw_pose(bones: Array, i: int, u: float) -> Quaternion:
	if str(bones[i]["role"]) != "jaw":
		return Quaternion.IDENTITY
	var open := smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.3, 0.45, u))
	return Quaternion(Vector3.RIGHT, -0.6 * open)


static func _idle_pose(bones: Array, i: int, ph: float, plan: String) -> Quaternion:
	var b: Dictionary = bones[i]
	match str(b["role"]):
		"spine":
			return Quaternion(Vector3.RIGHT, sin(ph) * 0.012)
		"head":
			return Quaternion(Vector3.RIGHT, sin(ph) * 0.08 + 0.0)
		"tail":
			return Quaternion(Vector3.UP, sin(ph) * 0.2 / float(maxi(_chain_len(bones, b), 1)))
		"tentacle":
			return _tentacle_pose(bones, i, ph)
		"wing":
			if int(b["k"]) == 0:
				var s := float(b["side"])
				return Quaternion.from_euler(Vector3(1.2, -s * 1.35, s * (0.12 + sin(ph) * 0.02))) if plan in ["bird", "flyer"] else Quaternion(Vector3(0, 0, 1), s * sin(ph) * 0.04)
	return Quaternion.IDENTITY


## The fox's / mammoth's own Rig stepped through a cycle and recorded: walk, run, idle.
static func _own_clips(bones: Array, h: Dictionary) -> Dictionary:
	var sc: GDScript = load(str(h["own"]))
	var out := {}
	for spec in [["walk", float(h.get("walk", 1.0)), false], ["run", float(h.get("run", 2.0)), false], ["idle", 0.0, true]]:
		var sk: Skeleton3D = sc.call("skeleton")
		var rig: Variant = sc.call("rig", sk, 1)
		var dt := 1.0 / FPS
		var size := float(h.get("size", 1.0))
		for i in 150:   # (settle into the gait)
			rig.step(dt, float(spec[1]), size, bool(spec[2]), false)
		var frames: Array = []   # per frame: [rotations, positions]
		var prev := float(rig.phase)
		var wraps := 0
		var n := 0
		var limit := 90 if bool(spec[2]) else 360
		while n < limit:
			rig.step(dt, float(spec[1]), size, bool(spec[2]), false)
			var ph := float(rig.phase)
			if not bool(spec[2]) and ph < prev:
				wraps += 1
				if wraps == 1:
					frames.clear()
				elif wraps >= 2:
					break
			prev = ph
			if bool(spec[2]) or wraps >= 1:
				var rot: Array = []
				var pos: Array = []
				for bi in sk.get_bone_count():
					rot.append(sk.get_bone_pose_rotation(bi))
					pos.append(sk.get_bone_pose_position(bi))
				frames.append([rot, pos])
			n += 1
		sk.free()
		if frames.size() < 4:
			continue
		out[str(spec[0])] = _recorded(bones, frames)
	# Its moves (the script's MOVES: [method, name, seconds] - a dinosaur's roar, bite, stomp...): each called on a
	# settled rig and recorded through.
	var moves: Variant = sc.get_script_constant_map().get("MOVES")
	if moves is Array:
		for mv: Array in moves:
			var sk2: Skeleton3D = sc.call("skeleton")
			var rig2: Variant = sc.call("rig", sk2, 1)
			var dt2 := 1.0 / FPS
			var size2 := float(h.get("size", 1.0))
			for i in 60:
				rig2.step(dt2, 0.0, size2, false, true)
			if not rig2.has_method(str(mv[0])):
				sk2.free()
				continue
			rig2.call(str(mv[0]))
			var frames2: Array = []
			for i in int(float(mv[2]) * FPS) + 6:
				rig2.step(dt2, 0.0, size2, false, true)
				var rot2: Array = []
				var pos2: Array = []
				for bi in sk2.get_bone_count():
					rot2.append(sk2.get_bone_pose_rotation(bi))
					pos2.append(sk2.get_bone_pose_position(bi))
				frames2.append([rot2, pos2])
			sk2.free()
			if frames2.size() >= 4:
				out[str(mv[0])] = _recorded(bones, frames2)
	return out


## An Animation of recorded `frames` ([rotations, positions] a frame), its last part blended into its first.
static func _recorded(bones: Array, frames: Array) -> Animation:
	var a := Animation.new()
	var n := frames.size()
	a.length = float(n) / FPS
	a.loop_mode = Animation.LOOP_LINEAR
	a.step = 1.0 / FPS
	var fade := maxi(int(n * FADE), 0)
	for bi in bones.size():
		var rot_live := false
		var pos_live := false
		var r0: Quaternion = frames[0][0][bi]
		var p0: Vector3 = frames[0][1][bi]
		for f in n:
			rot_live = rot_live or (frames[f][0][bi] as Quaternion).angle_to(r0) > 1e-4
			pos_live = pos_live or (frames[f][1][bi] as Vector3).distance_to(p0) > 1e-4
		if rot_live or (frames[0][0][bi] as Quaternion).get_angle() > 1e-4:
			var tr := a.add_track(Animation.TYPE_ROTATION_3D)
			a.track_set_path(tr, NodePath("%s:%s" % [RIG_PATH, bones[bi]["name"]]))
			for f in n:
				var q: Quaternion = frames[f][0][bi]
				if f >= n - fade and fade > 0:
					q = q.slerp(r0, float(f - (n - fade) + 1) / float(fade + 1))
				a.rotation_track_insert_key(tr, float(f) / FPS, q)
		if pos_live:
			var tp := a.add_track(Animation.TYPE_POSITION_3D)
			a.track_set_path(tp, NodePath("%s:%s" % [RIG_PATH, bones[bi]["name"]]))
			for f in n:
				var p: Vector3 = frames[f][1][bi]
				if f >= n - fade and fade > 0:
					p = p.lerp(p0, float(f - (n - fade) + 1) / float(fade + 1))
				a.position_track_insert_key(tp, float(f) / FPS, p)
	return a


# --- the scene (the Animation editor's model) -------------------------------------------------------------------------

## The rig as a scene: `<id> > Rig > Skeleton3D > Body`, an AnimationPlayer with its clips.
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
	var plain := bool((d["ecm"]["rig"] as Dictionary).get("plain", false))
	var gr: Array = []
	var names := PackedStringArray()
	for i in bones.size():
		var b: Dictionary = bones[i]
		names.append(b["name"])
		sk.add_bone(b["name"])
		sk.set_bone_parent(i, int(b["parent"]))
		var g := Transform3D(_rest_basis(b, plain), b["head"])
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
	mi.mesh = skinned_mesh(d["ecm"], names, (d["hints"] as Dictionary).get("tint", Color(0.55, 0.5, 0.45)))
	mi.skin = skin
	sk.add_child(mi)
	mi.skeleton = NodePath("..")
	var ap := AnimationPlayer.new()
	ap.name = "AnimationPlayer"
	root.add_child(ap)
	var lib := AnimationLibrary.new()
	var cl := clips(bones, d["hints"])
	for n in cl:
		lib.add_animation(n, cl[n])
	ap.add_animation_library("", lib)
	for n in root.find_children("*", "", true, false):
		n.owner = root
	var ps := PackedScene.new()
	ps.pack(root)
	root.free()
	return ps


## The model's objects meshed (each placed by its xf) on the skeleton's bone order: one surface, a flat tint a little
## different from one part to the next (the kit's own colours are its shader's data, not paint).
static func skinned_mesh(ecm: Dictionary, bone_names: PackedStringArray, tint: Color) -> ArrayMesh:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var bs := PackedInt32Array()
	var ws := PackedFloat32Array()
	var ix := PackedInt32Array()
	var oi := 0
	for o: Dictionary in ECM.objects(ecm):
		oi += 1
		var r: Dictionary = MESH.mesh_object(o, {"lods": false, "bones": bone_names, "split_material": false, "xf": o.get("xf", Transform3D.IDENTITY)})
		if str(r.get("error", "")) != "":
			continue
		var remap := PackedInt32Array()
		for b in r["bones"]:
			remap.append(maxi(bone_names.find(b), 0))
		var col := tint.lightened(0.0).darkened(0.12 * float(oi % 3)) if oi % 2 == 0 else tint.lightened(0.06 * float(oi % 3))
		for s: Dictionary in r["surfaces"]:
			var a: Array = s["arrays"]
			var base := vs.size()
			var vp: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			vs.append_array(vp)
			ns.append_array(a[Mesh.ARRAY_NORMAL])
			for i in vp.size():
				cs.append(col)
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
	mat.roughness = 0.8
	am.surface_set_material(0, mat)
	return am


static func scene(id: String) -> PackedScene:
	if not _scenes.has(id):
		var d := build(id)
		if d.is_empty():
			return null
		_scenes[id] = scene_of(id, d)
	return _scenes[id]


## What Stage3D.info gives: fps, the clips (names and lengths), no materials.
static func info(id: String) -> Dictionary:
	var d := build(id)
	if d.is_empty():
		return {"fps": FPS, "clips": {}, "materials": {}, "stand_m": 1.0}
	var cl := {}
	var sc := scene(id)
	if sc != null:
		var m: Node = sc.instantiate()
		var ap: AnimationPlayer = m.find_child("AnimationPlayer", true, false)
		for n in ap.get_animation_list():
			var an := ap.get_animation(n)
			cl[str(n)] = {"n": int(round(an.length * FPS)), "loop": true}
		m.free()
	return {"fps": FPS, "clips": cl, "materials": {}, "stand_m": float(d.get("h", 1.0))}
