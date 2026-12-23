extends RefCounted
## An ECurve model (ECM) and its layers (ECL; design §1.2, §4.4, §9.1): layers are collections of ECurve objects
## (ec_object.gd), one mesh a layer, booleans only inside a layer.
##   ECM = {"format": "ecm", "v": 2, "name", "layers": [ECL...], "guides": [construction curves], "rig": {...}}
##   ECL = {"id" ("body" / "part:<instance>" / "glass"), "name", "visible", "locked", "xf": Transform3D, "part", "pivot": {},
##          "objects": [ECO...], "weight": 0..1 (optional, 1), "parent": a layer id (optional - a sub-layer)}
## Sub-layers (nested to any depth, listed in the same flat array; old files: no "parent", all at the top) organise:
## visibility, lock and weight cascade down; a sub-layer without a part of its own (or the parent's) is meshed - and
## takes part in booleans - with its nearest "unit" ancestor (a top layer, or one with a part of its own: a moving part).
## Here: making them, finding objects and layers, moving objects between layers (placed where they were), a recipe
## (format 2, Recipes) applied to a generator's model, the layer weights' blend, and the model flattened for the mesher.
## Plain data, any thread. No class name: `const ECM := preload("res://scripts/world/ecurve/ec_model.gd")`.
##
## Layer weights (§9.1): a layer's weight blends the objects under it toward its own, like shape keys - objects matched
## by id with the same cage (as many points, the same faces). For each id, its copies in the visible layers, bottom
## first: the bottom one is the base; a copy above with the same cage is a key at its layer's weight; one with another
## cage (no match) isn't blended - at weight >= 0.5 it takes the place of what's under it, else it's left out; an
## object with no copies at all shows when its layer's weight is >= 0.5. The keys stack as LayerMorph did (stack /
## coefficients): the highest key at 1 covers everything under it, each key moves the shape so far toward its own by
## its weight. The blend acts on cage points and edge controls; the mesher runs after.

## Where layers are made in the code (Morpheas's Code pane - ec_src.gd).
const EC_SRC := preload("res://scripts/world/ecurve/ec_src.gd")
const ECO := preload("res://scripts/world/ecurve/ec_object.gd")
const ECC := preload("res://scripts/world/ecurve/ec_curve.gd")
const V := 2
## A key at this weight or more covers what's under it.
const FULL := 0.999
## An object with no match shows from this weight.
const SHOWS := 0.5


# --- Making ---------------------------------------------------------------------------------------

## A new, empty model.
static func make(name := "", layers := []) -> Dictionary:
	return {"format": "ecm", "v": V, "name": name, "layers": layers, "guides": [], "rig": {}}


## A new layer (opts: visible, locked, xf, part, pivot, weight).
static func layer(id: String, name := "", objects := [], opts := {}) -> Dictionary:
	var l := {"id": id, "name": name if name != "" else id, "visible": bool(opts.get("visible", true)), "locked": bool(opts.get("locked", false)),
		"xf": opts.get("xf", Transform3D.IDENTITY), "part": str(opts.get("part", "")), "pivot": opts.get("pivot", {}), "objects": objects}
	if opts.has("weight"):
		l["weight"] = float(opts["weight"])
	if str(opts.get("parent", "")) != "":
		l["parent"] = str(opts["parent"])
	if EC_SRC.on:
		EC_SRC.stamp(l)   # (Morpheas's Code pane open: where the code made it)
	return l


## A deep copy.
static func copy(ecm: Dictionary) -> Dictionary:
	return ecm.duplicate(true)


# --- Finding --------------------------------------------------------------------------------------

## The index of layer `id` (-1: none).
static func layer_index(ecm: Dictionary, id: String) -> int:
	var ls: Array = ecm.get("layers", [])
	for i in ls.size():
		if str(ls[i].get("id", "")) == id:
			return i
	return -1


## Layer `id` ({} - none; the model's own dictionary: changes go into the model).
static func find_layer(ecm: Dictionary, id: String) -> Dictionary:
	var i := layer_index(ecm, id)
	return ecm["layers"][i] if i >= 0 else {}


## Object `id`: {layer: its layer's index, index: its index there, object: the ECO (the model's own)} - {} none.
static func find(ecm: Dictionary, id: String) -> Dictionary:
	var ls: Array = ecm.get("layers", [])
	for li in ls.size():
		var objs: Array = ls[li].get("objects", [])
		for oi in objs.size():
			if str(objs[oi].get("id", "")) == id:
				return {"layer": li, "index": oi, "object": objs[oi]}
	return {}


## Every object of the model (layer by layer, bottom first).
static func objects(ecm: Dictionary) -> Array:
	var out: Array = []
	for l in ecm.get("layers", []):
		out.append_array(l.get("objects", []))
	return out


## Object `o` added to layer `layer_id` (the layer made, at the top, when missing).
static func add(ecm: Dictionary, layer_id: String, o: Dictionary) -> void:
	var l := find_layer(ecm, layer_id)
	if l.is_empty():
		l = layer(layer_id)
		(ecm["layers"] as Array).append(l)
	(l["objects"] as Array).append(o)


## Object `id` taken out of its layer (the ECO; {} - none).
static func remove(ecm: Dictionary, id: String) -> Dictionary:
	var h := find(ecm, id)
	if h.is_empty():
		return {}
	(ecm["layers"][h["layer"]]["objects"] as Array).remove_at(int(h["index"]))
	return h["object"]


## Object `id` moved into layer `layer_id` (made when missing), at the end; `keep_place`: its xf changed so it stays
## where it was (the layers' own xfs differ). False: no such object.
static func move_to_layer(ecm: Dictionary, id: String, layer_id: String, keep_place := true) -> bool:
	var h := find(ecm, id)
	if h.is_empty():
		return false
	var from: Dictionary = ecm["layers"][h["layer"]]
	if str(from.get("id", "")) == layer_id:
		return true
	var o: Dictionary = remove(ecm, id)
	var to := find_layer(ecm, layer_id)
	if to.is_empty():
		to = layer(layer_id)
		(ecm["layers"] as Array).append(to)
	if keep_place:
		o["xf"] = (to.get("xf", Transform3D.IDENTITY) as Transform3D).affine_inverse() * (from.get("xf", Transform3D.IDENTITY) as Transform3D) * (o.get("xf", Transform3D.IDENTITY) as Transform3D)
	(to["objects"] as Array).append(o)
	return true


## What's wrong with the model ("" - valid): every object valid (ec_object.gd validate), object ids unique in the model,
## layer ids unique.
static func validate(ecm: Dictionary) -> String:
	if str(ecm.get("format", "")) != "ecm" or int(ecm.get("v", 0)) != V:
		return "not an ECM v%d" % V
	var seen := {}
	var lseen := {}
	for l in ecm.get("layers", []):
		var lid := str(l.get("id", ""))
		if lseen.has(lid):
			return "layer \"%s\" twice" % lid
		lseen[lid] = true
		for o in l.get("objects", []):
			var oid := str(o.get("id", ""))
			if seen.has(oid):
				return "object \"%s\" twice" % oid
			seen[oid] = true
			var err := ECO.validate(o)
			if err != "":
				return "%s: %s" % [oid, err]
	return ""


# --- A recipe (format 2) --------------------------------------------------------------------------

## Model `ecm` (a look's) with recipe `r` (Recipes format 2, normalized) done to it - the same on a worker in the game
## and in Morpheas: overrides (an object replaced whole - for every seed; null: deleted; an id the model doesn't have:
## left for a build that has it), added layers (a layer with an id already there: its objects joined to it, same ids
## replaced), states, levels, material slots, the layers' eye / lock / order, their weights. A copy.
static func apply_recipe(ecm: Dictionary, r: Dictionary) -> Dictionary:
	var out := copy(ecm)
	if r.is_empty():
		return out
	var ov: Dictionary = r.get("overrides", {}) if r.get("overrides") is Dictionary else {}
	for l in out["layers"]:
		var objs: Array = l.get("objects", [])
		var kept: Array = []
		for o in objs:
			var oid := str(o.get("id", ""))
			if ov.has(oid):
				if ov[oid] == null:
					continue
				var n: Dictionary = (ov[oid] as Dictionary).duplicate(true)
				n["id"] = oid
				kept.append(n)
			else:
				kept.append(o)
		l["objects"] = kept
	for al in r.get("added", []):
		if not al is Dictionary:
			continue
		var add_l: Dictionary = (al as Dictionary).duplicate(true)
		var have := find_layer(out, str(add_l.get("id", "")))
		if have.is_empty():
			(out["layers"] as Array).append(add_l)
			continue
		for o in add_l.get("objects", []):
			var h := find(out, str(o.get("id", "")))
			if not h.is_empty():
				(out["layers"][h["layer"]]["objects"] as Array).remove_at(int(h["index"]))
			(have["objects"] as Array).append(o)
	for oid in r.get("states", {}):
		var h := find(out, str(oid))
		if not h.is_empty():
			h["object"]["state"] = clampi(int(r["states"][oid]), ECO.NEUTRAL, ECO.NEGATIVE)
	for oid in r.get("levels", {}):
		var h := find(out, str(oid))
		if not h.is_empty():
			h["object"]["level"] = clampi(int(r["levels"][oid]), 0, ECO.MAX_LEVEL)
	for oid in r.get("mats", {}):
		var h := find(out, str(oid))
		if h.is_empty() or not r["mats"][oid] is Dictionary:
			continue
		var mats := PackedStringArray(h["object"].get("mats", PackedStringArray()))
		for slot in r["mats"][oid]:
			var si := int(slot)
			if si < 0:
				continue
			while mats.size() <= si:
				mats.append("default")
			mats[si] = str(r["mats"][oid][slot])
		h["object"]["mats"] = mats
	var lay: Dictionary = r.get("layers", {}) if r.get("layers") is Dictionary else {}
	var ls: Array = out["layers"]
	for i in ls.size():
		var rec: Variant = lay.get(str(ls[i].get("id", "")))
		if rec is Dictionary:
			if rec.has("visible"):
				ls[i]["visible"] = bool(rec["visible"])
			if rec.has("locked"):
				ls[i]["locked"] = bool(rec["locked"])
			if rec.has("parent"):   # (nested or taken out by hand: "" the top)
				if str(rec["parent"]) == "":
					ls[i].erase("parent")
				else:
					ls[i]["parent"] = str(rec["parent"])
	var ws: Dictionary = r.get("weights", {}) if r.get("weights") is Dictionary else {}
	for l in ls:
		if ws.has(str(l.get("id", ""))):
			l["weight"] = clampf(float(ws[str(l["id"])]), 0.0, 1.0)
	# (the order: a layer with an "order" sorts by it, the rest keep their places)
	if lay.values().any(func(x): return x is Dictionary and x.has("order")):
		var keyed: Array = []
		for i in ls.size():
			var rec2: Variant = lay.get(str(ls[i].get("id", "")))
			keyed.append([float(rec2["order"]) if rec2 is Dictionary and rec2.has("order") else float(i), i, ls[i]])
		keyed.sort_custom(func(x, y): return x[0] < y[0] or (x[0] == y[0] and x[1] < y[1]))
		out["layers"] = keyed.map(func(x): return x[2])
	return out


# --- Layer weights --------------------------------------------------------------------------------

## Layer `l`'s weight (`weights` - {layer id: w} - first, then its own; 1 when neither).
static func weight_of(l: Dictionary, weights := {}) -> float:
	var id := str(l.get("id", ""))
	return clampf(float(weights[id]) if weights.has(id) else float(l.get("weight", 1.0)), 0.0, 1.0)


## A stack's weights `w` (the bottom one's first, its own ignored: always 1) from the highest one at 1 up: [start, w
## from there] - what's under a key at 1 doesn't show (LayerMorph.stack's rule).
static func stack_start(w: PackedFloat32Array) -> int:
	for i in range(w.size() - 1, 0, -1):
		if w[i] >= FULL:
			return i
	return 0


## How much of each of a stack's shapes is in the result (weights `w`, the bottom one first): key k moves the shape so
## far toward its own by w[k] - its share is w[k] times what each key above it leaves (1 - w), the bottom one's what's
## left of all of them. They add up to 1. (LayerMorph.coefficients' maths.)
static func coefficients(w: PackedFloat32Array) -> PackedFloat32Array:
	var c := PackedFloat32Array()
	c.resize(w.size())
	var left := 1.0
	for k in range(w.size() - 1, 0, -1):
		var wk := clampf(w[k], 0.0, 1.0)
		c[k] = wk * left
		left *= 1.0 - wk
	if w.size() > 0:
		c[0] = left
	return c


## Objects `objs` (the same cage; each in its own space `spaces[i]` - its layer's xf times its own) blended with
## coefficients `c`: a copy of objs[0] (its id, place, faces, materials, flags) whose points and edge controls are the
## mix, all taken into objs[0]'s space. Edges of different kinds become Bezier paths first, with as many spans each (the
## longest split: ec_curve.gd with_spans); an auto edge takes the edge of the shape with the largest share.
static func blend_objects(objs: Array, spaces: Array, c: PackedFloat32Array) -> Dictionary:
	var out := ECO.copy(objs[0])
	var inv: Transform3D = (spaces[0] as Transform3D).affine_inverse()
	var tos: Array = []
	for i in objs.size():
		tos.append(inv * (spaces[i] as Transform3D))
	var use: Array = []
	var top := 0
	for i in objs.size():
		if c[i] > 0.0:
			use.append(i)
		if c[i] > c[top]:
			top = i
	var pts: Array = []
	for i in objs.size():
		var q := PackedVector3Array(objs[i]["p"])
		var t: Transform3D = tos[i]
		for j in q.size():
			q[j] = t * q[j]
		pts.append(q)
	var p := PackedVector3Array()
	p.resize((pts[0] as PackedVector3Array).size())
	for j in p.size():
		var s := Vector3.ZERO
		for i in use:
			s += (pts[i] as PackedVector3Array)[j] * c[i]
		p[j] = s
	out["p"] = p
	var keys := {}
	for i in use:
		for k in (objs[i]["e"] as Dictionary):
			keys[k] = true
	var e := {}
	for k: Vector2i in keys:
		var es: Array = []
		for i in objs.size():
			var ed := ECO.edge(objs[i], k.x, k.y)
			var cc: PackedVector3Array = ed["c"]
			for j in cc.size():
				cc[j] = (tos[i] as Transform3D) * cc[j]
			ed["c"] = cc
			es.append(ed)
		var dom: Dictionary = es[top]
		var sig := {}
		var auto := false
		for i in use:
			sig[[int(es[i]["k"]), (es[i]["c"] as PackedVector3Array).size()]] = true
			auto = auto or (int(es[i]["s"]) & ECO.AUTO) != 0
		var res: Dictionary = dom
		if not auto:
			if sig.size() > 1:
				var most := 1
				for i in use:
					es[i] = ECC.to_bezier(es[i], (pts[i] as PackedVector3Array)[k.x], (pts[i] as PackedVector3Array)[k.y])
					most = maxi(most, ((es[i]["c"] as PackedVector3Array).size() + 1) / 3)
				for i in use:
					es[i] = ECC.with_spans(es[i], (pts[i] as PackedVector3Array)[k.x], (pts[i] as PackedVector3Array)[k.y], most)
			var n := (es[use[0]]["c"] as PackedVector3Array).size()
			if use.all(func(i): return (es[i]["c"] as PackedVector3Array).size() == n):
				var mix := PackedVector3Array()
				mix.resize(n)
				for j in n:
					var s := Vector3.ZERO
					for i in use:
						s += (es[i]["c"] as PackedVector3Array)[j] * c[i]
					mix[j] = s
				res = {"k": int(es[use[0]]["k"]), "c": mix, "s": int(dom["s"])}
		if int(res["k"]) == ECO.LINE and int(res["s"]) == 0:
			continue
		e[k] = {"k": int(res["k"]), "c": PackedVector3Array(res["c"]), "s": int(res["s"])}   # (k.x -> k.y: min -> max, as kept)
	out["e"] = e
	return out


## The model with its layer weights worked out (`weights`: {layer id: w} over the layers' own): see the header. Only
## visible layers take part (hidden ones are kept, untouched); a blended object stays in its stack's bottom layer, its
## keys leave theirs; objects left out (no match, weight under 0.5) leave too. A copy.
static func blend(ecm: Dictionary, weights := {}) -> Dictionary:
	var out := cascaded(ecm, weights)
	weights = {}
	var ls: Array = out["layers"]
	var occ := {}   # id -> [[layer index, object index]...], bottom first
	var order: Array = []
	for li in ls.size():
		if not bool(ls[li].get("visible", true)):
			continue
		var objs: Array = ls[li].get("objects", [])
		for oi in objs.size():
			var oid := str(objs[oi].get("id", ""))
			if not occ.has(oid):
				occ[oid] = []
				order.append(oid)
			(occ[oid] as Array).append([li, oi])
	var drop := {}      # Vector2i(layer, object) -> true
	var put := {}       # Vector2i(layer, object) -> blended ECO
	for oid in order:
		var at: Array = occ[oid]
		var obj := func(x: Array) -> Dictionary: return ls[x[0]]["objects"][x[1]]
		var wt := func(x: Array) -> float: return weight_of(ls[x[0]], weights)
		var base: Array = at[0]
		var keys: Array = []
		for k in range(1, at.size()):
			if ECO.same_cage(obj.call(base), obj.call(at[k])):
				keys.append(at[k])
			elif float(wt.call(at[k])) >= SHOWS:
				for x in [base] + keys:
					drop[Vector2i(x[0], x[1])] = true
				base = at[k]
				keys = []
			else:
				drop[Vector2i(at[k][0], at[k][1])] = true
		if keys.is_empty():
			if float(wt.call(base)) < SHOWS:
				drop[Vector2i(base[0], base[1])] = true
			continue
		var w := PackedFloat32Array([1.0])
		for k in keys:
			w.append(float(wt.call(k)))
		var stack: Array = [base] + keys
		var st := stack_start(w)
		for i in st:
			drop[Vector2i(stack[i][0], stack[i][1])] = true
		stack = stack.slice(st)
		w = w.slice(st)
		w[0] = 1.0
		for i in range(1, stack.size()):
			drop[Vector2i(stack[i][0], stack[i][1])] = true
		if stack.size() == 1:
			continue   # (a key at 1 at the top: it alone, as it is)
		var objs: Array = []
		var spaces: Array = []
		for x in stack:
			var o: Dictionary = obj.call(x)
			objs.append(o)
			spaces.append((ls[x[0]].get("xf", Transform3D.IDENTITY) as Transform3D) * (o.get("xf", Transform3D.IDENTITY) as Transform3D))
		put[Vector2i(stack[0][0], stack[0][1])] = blend_objects(objs, spaces, coefficients(w))
	for li in ls.size():
		var objs: Array = ls[li].get("objects", [])
		var kept: Array = []
		for oi in objs.size():
			var k := Vector2i(li, oi)
			if drop.has(k):
				continue
			kept.append(put.get(k, objs[oi]))
		ls[li]["objects"] = kept
	return out


# --- For the mesher -------------------------------------------------------------------------------

## The model as the mesher takes it: the visible layers, weights worked out (blend), hidden objects left out (`mirror`
## true: mirrors made real - ec_object.gd mirrored). [{id, name, part, pivot, xf, objects: [ECO]}] bottom first.
static func flatten(ecm: Dictionary, opts := {}) -> Array:
	var b := blend(ecm, opts.get("weights", {}))
	var out: Array = []
	var at := {}   # unit id -> index in out
	for l in b["layers"]:
		var u := unit_of(b, str(l.get("id", "")))
		var ul: Dictionary = find_layer(b, u)
		if not at.has(u):
			if not bool(ul.get("visible", true)):
				continue
			at[u] = out.size()
			out.append({"id": u, "name": str(ul.get("name", "")), "part": str(ul.get("part", "")), "pivot": ul.get("pivot", {}),
				"xf": ul.get("xf", Transform3D.IDENTITY), "objects": []})
		if not bool(l.get("visible", true)):
			continue
		var rel := rel_xf(b, str(l.get("id", "")), u)   # (a sub-layer's own place, under its unit's)
		var objs: Array = out[at[u]]["objects"]
		for o in l.get("objects", []):
			if bool(o.get("hidden", false)):
				continue
			var q: Dictionary = ECO.mirrored(o) if bool(opts.get("mirror", false)) and int(o.get("mirror", 0)) != 0 else o
			if rel != Transform3D.IDENTITY:
				q = q.duplicate()
				q["xf"] = rel * (q.get("xf", Transform3D.IDENTITY) as Transform3D)
			objs.append(q)
	# (an empty group layer - only organising - isn't a layer of the mesh; an empty top layer is, as ever)
	return out.filter(func(L): return not (L["objects"] as Array).is_empty() or (str(find_layer(b, str(L["id"])).get("parent", "")) == "" and not str(L["id"]).begins_with("group:")))


# --- Sub-layers -----------------------------------------------------------------------------------

## Layer `id`'s parent id ("" - a top layer, or none such).
static func parent_of(ecm: Dictionary, id: String) -> String:
	var p := str(find_layer(ecm, id).get("parent", ""))
	return p if p != id and not find_layer(ecm, p).is_empty() else ""


## The layer `id` is meshed with: itself if it's a top layer or has a part of its own, else its parent's unit.
static func unit_of(ecm: Dictionary, id: String) -> String:
	var cur := id
	for i in 64:   # (a cycle in a hand-edited file: cut)
		var p := parent_of(ecm, cur)
		if p == "":
			return cur
		var part := str(find_layer(ecm, cur).get("part", ""))
		if p.begins_with("group:") or (part != "" and part != str(find_layer(ecm, p).get("part", ""))):
			return cur   # (a group's layers each their own; a sub-layer of a part of its own: a moving part)
		cur = p
	return cur


## Layer `id`'s place relative to its ancestor `top` (the sub-layers' xf between them).
static func rel_xf(ecm: Dictionary, id: String, top: String) -> Transform3D:
	var t := Transform3D.IDENTITY
	var cur := id
	for i in 64:
		if cur == top or cur == "":
			break
		t = (find_layer(ecm, cur).get("xf", Transform3D.IDENTITY) as Transform3D) * t
		cur = parent_of(ecm, cur)
	return t


## A copy with visibility, lock and weight cascaded down the sub-layers (`weights` - {layer id: w} - applied first).
static func cascaded(ecm: Dictionary, weights := {}) -> Dictionary:
	var out := copy(ecm)
	var eff := {}
	var walk := func(id: String, f: Callable) -> Array:
		if eff.has(id):
			return eff[id]
		var l := find_layer(out, id)
		eff[id] = [true, false, 1.0]   # (a cycle: stops here)
		var p := parent_of(out, id)
		var up: Array = f.call(p, f) if p != "" else [true, false, 1.0]
		var r := [bool(up[0]) and bool(l.get("visible", true)), bool(up[1]) or bool(l.get("locked", false)), float(up[2]) * weight_of(l, weights)]
		eff[id] = r
		return r
	for l in out["layers"]:
		var r: Array = walk.call(str(l.get("id", "")), walk)
		l["visible"] = r[0]
		l["locked"] = r[1]
		if r[2] != 1.0 or l.has("weight"):
			l["weight"] = r[2]
	return out


## An object's kind from its name or a layer's id: numbers, sides (L / R, _l / _r, left / right), indices ("#2", ".3")
## and paths stripped, plural - "part:fins#L" and "fin_2_r" are both "fins".
static func kind_of(name: String) -> String:
	var s := name.to_lower().trim_prefix("part:").trim_prefix("group:").get_slice("#", 0).get_file()
	var keep: PackedStringArray = []
	for t in s.replace("-", "_").replace(".", "_").replace(" ", "_").replace("(", "_").replace(")", "_").split("_", false):
		var w := t.rstrip("0123456789")
		if w == "" or w in ["l", "r", "left", "right", "port", "starboard"]:
			continue
		keep.append(w)
	if keep.is_empty():
		return ""
	var k := "_".join(keep)
	if k.ends_with("s") or (k.ends_with("ing") and k.length() >= 6 and not k.ends_with("wing") and not k.ends_with("spring") and not k.ends_with("string")) or k.ends_with("glass") or k.ends_with("armour") or k.ends_with("armor"):
		return k
	if k.ends_with("x") or k.ends_with("ch") or k.ends_with("sh"):
		return k + "es"
	if k.ends_with("y") and k.length() > 1 and not k[k.length() - 2] in "aeiou":
		return k.left(-1) + "ies"
	return k + "s"


## The groups an object's name puts it in, outer first: "Fittings_(thruster3)" -> ["Fittings", "Thrusters"],
## "Plating_(rimR)" -> ["Plating", "Rims"], "Fins_(L)" / "fin_2_r" -> ["Fins"], "Hull" -> ["Hulls"]; [] - no name.
static func group_path(name: String) -> PackedStringArray:
	var s := name.trim_prefix("part:").trim_prefix("group:").get_slice("#", 0).get_file()
	var outer := s
	var inner := ""
	var a := s.find("(")
	if a >= 0:
		outer = s.left(a)
		inner = s.substr(a + 1).replace(")", "")
	var ko := kind_of(_unside(outer))
	var ki := kind_of(_unside(inner)) if inner != "" else ""
	var out: PackedStringArray = []
	if ko != "":
		out.append(ko.capitalize())
	if ki != "" and ki != ko:
		out.append(ki.capitalize())
	return out


## A side glued on after a lowercase letter or a digit taken off ("rimR", "lamps2L", "backR0" -> "rim", "lamps2", "back").
static func _unside(s: String) -> String:
	var r := RegEx.new()
	r.compile("(?<=[a-z0-9])[LR][0-9]*$")
	return r.sub(s.strip_edges().trim_suffix("_"), "")


## `ecm` grouped (one helper for every look's model - Morpheas shows every port so): one top layer named after the
## asset (`title`; id "asset") holding the look's layers; in each layer every object in a sub-layer of its group
## ("<layer>/<group>", nested: Fittings > Thrusters - group_path), the layer's part kept; top layers of one kind
## ("part:fins#L", "part:fins#R") under a group layer "group:fins". Objects keep their ids (recipes find them
## anywhere). In place; returns it.
static func group_by_kind(ecm: Dictionary, title := "") -> Dictionary:
	var ls: Array = ecm.get("layers", [])
	if not find_layer(ecm, "asset").is_empty():
		return ecm   # (grouped already)
	var out: Array = []
	var has_kids := {}
	for l in ls:
		if str(l.get("parent", "")) != "":
			has_kids[str(l["parent"])] = true
	# every object of each layer (not one nested by hand) in its group's sub-layer
	for l: Dictionary in ls:
		out.append(l)
		var lid := str(l.get("id", ""))
		if has_kids.has(lid):
			continue
		var made := {}
		var keep: Array = []
		for o in l.get("objects", []):
			var gp := group_path(str(o.get("name", o.get("id", ""))))
			if gp.is_empty():
				keep.append(o)
				continue
			var parent := lid
			var at := lid
			for g in gp:
				at += "/" + g.to_lower().replace(" ", "_")
				if not made.has(at):
					made[at] = layer(at, g, [], {"part": str(l.get("part", "")), "parent": parent})
					out.append(made[at])
				parent = at
			(made[at]["objects"] as Array).append(o)
		l["objects"] = keep
	# top layers of one kind under a group
	var tops := {}
	for l in out:
		if str(l.get("parent", "")) != "" or str(l.get("id", "")) in ["body", "glass"]:
			continue
		var k := kind_of(str(l.get("id", "")))
		if k != "":
			if not tops.has(k):
				tops[k] = []
			(tops[k] as Array).append(l)
	var final: Array = []
	var placed := {}
	if title != "":
		final.append(layer("asset", title, [], {}))
	for l in out:
		var lid := str(l.get("id", ""))
		var top := str(l.get("parent", "")) == ""
		var k := kind_of(lid) if top else ""
		if k != "" and tops.has(k) and (tops[k] as Array).size() >= 2 and l in tops[k]:
			var gid := "group:" + k
			if not placed.has(gid) and find_layer({"layers": out}, gid).is_empty():
				placed[gid] = true
				final.append(layer(gid, k.capitalize(), [], {"parent": "asset"} if title != "" else {}))
			l["parent"] = gid
		elif top and title != "":
			l["parent"] = "asset"
		final.append(l)
	ecm["layers"] = final
	return ecm
