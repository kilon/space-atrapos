class_name Recipes
extends RefCounted
## An asset's recipe: a stack of steps made in Morpheas, kept beside its saved model
## (<model file>.recipe.json - as ECurves keeps its curves in <model file>.curves.json; written through
## EditTarget, so a mod's asset keeps its recipe in the mod):
##   {"format": 1,
##    "base": {"kind": "code", "adapter": "ship", "label", "source", "seed", "emp", "params": var_to_str({...})}
##          | {"kind": "ecurve", "model": "res://models/x.glb", "variant": 0},
##    "steps": [{"kind": "layer", "on": true},                       # your ECurves layer (below)
##              {"kind": "code", "script": "res://scripts/world/assets/modifiers/x.gd", "params": var_to_str({...}), "on": true}],
##    "layer": {"taken": [part paths], "hidden": [...], "moved": {path: [12 numbers]}, "materials": [paths],
##              "mods": {path: [modifier...]},                       # base parts' modifier stacks (MeshMods; a boolean's
##                                                                   #  operand by name, placed by its "xf": [12 numbers])
##              "keys": {path: {"base", "nth", "si", "mat"}},         # what was done to the base's parts
##              "layers": {path: {"order": [names, bottom first - "" the base], "off": [names], "morph": 0..1}}},
##                                                                   # an object's layers (Morpheas's Layers tool): the
##                                                                   #  top one on shows; a morph under 1 mixes those on
##    "guides": {name: MorpheasGuides.to_json},                       # the named curves, sampled (for the game)
##    "layer_for": ""}                                                # a generator id: applied to all it builds
## The base is built (a generator's code again - its shaders and data intact - or an ECurve model's solids
## baked to plain meshes), then each step in order: "layer" - your solids, curves and taken parts (the
## model's own meshes, from its file) added, the hidden / taken / moved / re-materialled base parts done
## again (matched by name, then by order and kind - match_paths()), the modifier stacks worked out on the
## parts they're on (live: each build's own part cut - MeshMods.run_recorded, the operands from the model and
## the <file>.mods.scn beside it); "code" - a modifier:
##   const PARAMS := {...}       (knobs, as an asset's)
##   static func modify(parts: Array, seed: int, params: Dictionary, guides: Dictionary) -> Array
## where a part is a plain mesh's dictionary, as the generators' surfaces are: {arrays, material (a name -
## CustomAssets.MATERIALS -, a Material, or a Callable the main thread calls), name, xform (where it sits),
## format, custom, ...}; it returns the parts (changed, added to, fewer).
## Everything here runs on any thread (workers): plain data in, plain data out.
##
## In the game: a recipe asset listed in data/assets.json ({"id", "label", "recipe": model path}) spawns as
## your own assets do (CustomAssets.spawn) - built() on a worker. A recipe with "layer_for" is a generator
## layer: apply() / apply_merged() at a generator's entry point run its steps on everything that generator
## builds (EmpireHulls - "ship", CosmosRocks - "rock", the loot pouch - "loot", your assets - "asset:<id>").
## With no layer registered they return what they're given at once (one look-up: nothing else).

const SUFFIX := ".recipe.json"
const FORMAT := 1
const LAYERS_REGISTRY := "res://data/assets.json"
const MeshIO := preload("res://scripts/editor/mesh/mesh_io.gd")
## The generators a recipe can be a layer of (their game entry points call apply()).
const LAYER_GENERATORS := {"ship": "EmpireHulls (every empire's ships)", "rock": "CosmosRocks (asteroid fields)", "loot": "CosmosLoot (the loot pouch)",
	"asset:*": "your assets (CustomAssets.spawn)"}

## Where the layers are listed (the game's data/assets.json - a mod's copy over it; tests point it elsewhere).
static var registry := LAYERS_REGISTRY
static var _layers := {}           # adapter id -> [{path, recipe}]
static var _layers_read := false
static var _layer_cache := {}      # "id|seed|ctx" -> parts (a heavy layer's result, per seed)
static var _model_parts := {}      # model file -> {layer: [parts], base_mats: {path: Material}}
static var _lock := Mutex.new()


# --- The file ---------------------------------------------------------------------------------

## The recipe kept beside model `res_path` ({} - none). `file`: the file to read instead (a mod's, a variant's).
static func read(res_path: String, file := "") -> Dictionary:
	var f := (file if file != "" else EditTarget.read_path(res_path + SUFFIX).trim_suffix(SUFFIX)) + SUFFIX
	if not FileAccess.file_exists(f):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
	return normalized(d) if d is Dictionary else {}


## Written beside model file `file` (a recipe with no base and no steps: any old one removed). OK or an error.
static func write(file: String, recipe: Dictionary) -> int:
	var f := file + SUFFIX
	if recipe.is_empty() or ((recipe.get("base", {}) as Dictionary).is_empty() and (recipe.get("steps", []) as Array).is_empty()):
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
		return OK
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa == null:
		return FileAccess.get_open_error()
	fa.store_string(JSON.stringify(to_json(recipe), "\t") + "\n")
	fa.close()
	return OK


## A recipe as the file keeps it: knobs as text (colours, vectors), moves as 12 numbers.
static func to_json(r: Dictionary) -> Dictionary:
	var base: Dictionary = (r.get("base", {}) as Dictionary).duplicate(true)
	if base.get("params") is Dictionary:
		base["params"] = var_to_str(base["params"])
	var steps: Array = []
	for s in r.get("steps", []):
		var e: Dictionary = (s as Dictionary).duplicate(true)
		if e.get("params") is Dictionary:
			e["params"] = var_to_str(e["params"])
		for k in ["src", "error", "id"]:
			e.erase(k)
		steps.append(e)
	var li: Dictionary = r.get("layer", {})
	var moved := {}
	for p in li.get("moved", {}):
		var t: Variant = li["moved"][p]
		moved[p] = xf_arr(t) if t is Transform3D else t
	var mats: Variant = li.get("materials", [])
	var layer := {"taken": (li.get("taken", []) as Array).duplicate(), "hidden": (li.get("hidden", []) as Array).duplicate(), "moved": moved,
		"materials": (mats as Dictionary).keys() if mats is Dictionary else mats, "keys": (li.get("keys", {}) as Dictionary).duplicate(true)}
	var mods := _mods_json(li.get("mods", {}), true)
	if not mods.is_empty():
		layer["mods"] = mods
	if li.get("layers") is Dictionary and not (li["layers"] as Dictionary).is_empty():
		layer["layers"] = (li["layers"] as Dictionary).duplicate(true)   # (each object's layers: order, eyes, morph)
	return {"format": FORMAT, "base": base, "steps": steps, "layer": layer, "guides": MorpheasGuides.to_json(r.get("guides", {})),
		"layer_for": str(r.get("layer_for", ""))}


## A recipe read back (or made): every field there, knobs as values, moves as transforms, guides as guides.
static func normalized(d: Dictionary) -> Dictionary:
	var base: Dictionary = (d.get("base", {}) as Dictionary).duplicate(true) if d.get("base") is Dictionary else {}
	if base.get("params") is String:
		var p: Variant = str_to_var(str(base["params"]))
		base["params"] = p if p is Dictionary else {}
	var steps: Array = []
	for s in d.get("steps", []):
		if not s is Dictionary or not str(s.get("kind", "")) in ["layer", "code"]:
			continue
		var e: Dictionary = (s as Dictionary).duplicate(true)
		e["on"] = bool(e.get("on", true))
		if e.get("params") is String:
			var p2: Variant = str_to_var(str(e["params"]))
			e["params"] = p2 if p2 is Dictionary else {}
		elif not e.get("params") is Dictionary:
			e["params"] = {}
		steps.append(e)
	var li: Dictionary = d.get("layer", {}) if d.get("layer") is Dictionary else {}
	var moved := {}
	for p in li.get("moved", {}):
		var t: Variant = li["moved"][p]
		moved[p] = t if t is Transform3D else xf_of(t)
	var g: Variant = d.get("guides", {})
	var guides: Dictionary = g if g is Dictionary and (g as Dictionary).values().all(func(x): return x is Dictionary and x.get("points") is PackedVector3Array) else MorpheasGuides.from_json(g)
	return {"format": int(d.get("format", FORMAT)), "base": base, "steps": steps,
		"layer": {"taken": (li.get("taken", []) as Array).duplicate(), "hidden": (li.get("hidden", []) as Array).duplicate(), "moved": moved,
			"materials": li.get("materials", []), "mods": _mods_json(li.get("mods", {}), false), "keys": (li.get("keys", {}) as Dictionary).duplicate(true),
			"layers": (li.get("layers", {}) as Dictionary).duplicate(true) if li.get("layers") is Dictionary else {}},
		"guides": guides, "layer_for": str(d.get("layer_for", ""))}


## A layer's modifier stacks ({path: [modifier...]}) with their booleans' "xf" as 12 numbers (`to_arr`, for the file) or
## as transforms.
static func _mods_json(mods: Variant, to_arr: bool) -> Dictionary:
	var out := {}
	if not mods is Dictionary:
		return out
	for path in mods:
		if not mods[path] is Array:
			continue
		var st: Array = []
		for m in mods[path]:
			if not m is Dictionary:
				continue
			var e: Dictionary = (m as Dictionary).duplicate(true)
			if e.has("xf"):
				var t: Variant = e["xf"]
				e["xf"] = (xf_arr(t) if t is Transform3D else t) if to_arr else (t if t is Transform3D else xf_of(t))
			st.append(e)
		out[str(path)] = st
	return out


## The steps a new recipe starts with: your layer.
static func default_steps() -> Array:
	return [{"kind": "layer", "on": true}]


# --- Parts ---------------------------------------------------------------------------------

## A generator's surfaces as parts: each with its arrays (a mesh's taken out of it), its name unique
## among them (as Morpheas names the base's parts - the layer's records point at these).
static func parts_of(surfaces: Array) -> Array:
	var out: Array = []
	var used := {}
	var si := 0
	for sf in surfaces:
		if not sf is Dictionary:
			continue
		var p: Dictionary = (sf as Dictionary).duplicate()
		if p.get("mesh") is Mesh and not p.get("arrays") is Array:
			var m: Mesh = p["mesh"]
			if m.get_surface_count() == 0:
				continue
			p["arrays"] = m.surface_get_arrays(0)
			if m is ArrayMesh and not p.has("format"):
				p["format"] = (m as ArrayMesh).surface_get_format(0) & _keep_format()
			if m.get_surface_count() > 1:   # (its other surfaces: parts of their own)
				for k in range(1, m.get_surface_count()):
					var q := p.duplicate()
					q["arrays"] = m.surface_get_arrays(k)
					q["name"] = "%s %d" % [str(p.get("name", "Surface")), k]
					q.erase("mesh")
					q["si"] = si
					q["path"] = unique_name(str(q["name"]), used)
					out.append(q)
			p.erase("mesh")
		if not p.get("arrays") is Array:
			continue
		p["si"] = si
		p["path"] = unique_name(str(p.get("name", "Surface")), used)
		out.append(p)
		si += 1
	return out


## A part's node name as Morpheas gives it (spaces and dots made "_"), made unique among `used` ("Hull_2").
static func unique_name(n: String, used: Dictionary) -> String:
	var s := n.replace(" ", "_").replace(".", "_").validate_node_name()
	if s == "":
		s = "Surface"
	var out := s
	var k := 2
	while used.has(out):
		out = "%s_%d" % [s, k]
		k += 1
	used[out] = true
	return out


## Copies a step can change freely: each part's dictionary and its arrays' list (the arrays themselves are
## copied when written to).
static func copy_parts(parts: Array) -> Array:
	var out: Array = []
	for p in parts:
		var q: Dictionary = (p as Dictionary).duplicate()
		if q.get("arrays") is Array:
			q["arrays"] = (q["arrays"] as Array).duplicate()
		out.append(q)
	return out


## Every part's arrays as one surface (each placed by its xform): what one shared mesh with one material
## takes (a rock, the loot pouch). Channels: points, normals, colours, UVs (a part without one: filled).
static func merge_arrays(parts: Array) -> Array:
	var vs := PackedVector3Array()
	var ns := PackedVector3Array()
	var cs := PackedColorArray()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var ix := PackedInt32Array()
	var want_n := false
	var want_c := false
	var want_uv := false
	var want_uv2 := false
	for p in parts:
		var a: Array = p.get("arrays", [])
		if a.size() == Mesh.ARRAY_MAX:
			want_n = want_n or a[Mesh.ARRAY_NORMAL] != null
			want_c = want_c or a[Mesh.ARRAY_COLOR] != null
			want_uv = want_uv or a[Mesh.ARRAY_TEX_UV] != null
			want_uv2 = want_uv2 or a[Mesh.ARRAY_TEX_UV2] != null
	for p in parts:
		var a: Array = p.get("arrays", [])
		if a.size() != Mesh.ARRAY_MAX or not a[Mesh.ARRAY_VERTEX] is PackedVector3Array:
			continue
		var x: Transform3D = p.get("xform", Transform3D.IDENTITY) if p.get("xform") is Transform3D else Transform3D.IDENTITY
		var sc := float(p.get("scale", 1.0))
		if sc != 1.0:
			x = x.scaled_local(Vector3.ONE * sc)
		var nb := x.basis.inverse().transposed()
		var pv: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var base := vs.size()
		var n := pv.size()
		for i in n:
			vs.append(x * pv[i])
		if want_n:
			var pn: Variant = a[Mesh.ARRAY_NORMAL]
			for i in n:
				ns.append((nb * (pn as PackedVector3Array)[i]).normalized() if pn is PackedVector3Array and i < (pn as PackedVector3Array).size() else Vector3.UP)
		if want_c:
			var pc: Variant = a[Mesh.ARRAY_COLOR]
			for i in n:
				cs.append((pc as PackedColorArray)[i] if pc is PackedColorArray and i < (pc as PackedColorArray).size() else Color.WHITE)
		if want_uv:
			var pu: Variant = a[Mesh.ARRAY_TEX_UV]
			for i in n:
				uv.append((pu as PackedVector2Array)[i] if pu is PackedVector2Array and i < (pu as PackedVector2Array).size() else Vector2.ZERO)
		if want_uv2:
			var pu2: Variant = a[Mesh.ARRAY_TEX_UV2]
			for i in n:
				uv2.append((pu2 as PackedVector2Array)[i] if pu2 is PackedVector2Array and i < (pu2 as PackedVector2Array).size() else Vector2.ZERO)
		var pi: Variant = a[Mesh.ARRAY_INDEX]
		if pi is PackedInt32Array and not (pi as PackedInt32Array).is_empty():
			for k in (pi as PackedInt32Array):
				ix.append(base + k)
		else:
			for k in n - n % 3:
				ix.append(base + k)
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = vs
	if want_n:
		out[Mesh.ARRAY_NORMAL] = ns
	if want_c:
		out[Mesh.ARRAY_COLOR] = cs
	if want_uv:
		out[Mesh.ARRAY_TEX_UV] = uv
	if want_uv2:
		out[Mesh.ARRAY_TEX_UV2] = uv2
	out[Mesh.ARRAY_INDEX] = ix
	return out


## The parts' arrays as one surface: one part where it was made - its own arrays, every channel kept -
## else merged (merge_arrays).
static func arrays_of(parts: Array) -> Array:
	if parts.size() == 1 and float(parts[0].get("scale", 1.0)) == 1.0 and (not parts[0].get("xform") is Transform3D or (parts[0]["xform"] as Transform3D).is_equal_approx(Transform3D.IDENTITY)):
		return parts[0]["arrays"]
	return merge_arrays(parts)


static func _keep_format() -> int:
	var k := Mesh.ARRAY_FLAG_USE_8_BONE_WEIGHTS
	for c in 4:
		k |= Mesh.ARRAY_FORMAT_CUSTOM_MASK << (Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + c * Mesh.ARRAY_FORMAT_CUSTOM_BITS)
	return k


# --- Matching the base's parts across builds ---------------------------------------------------

## A part's key (to find it again in another build): its name without the "_2", which of that name it is,
## its surface's index and its material's kind.
static func key_of(path: String, si: int, mat: Variant) -> Dictionary:
	var leaf := path.get_file()
	var base := leaf
	var nth := 0
	var re := RegEx.create_from_string("^(.*)_(\\d+)$")
	var m := re.search(leaf)
	if m:
		base = m.get_string(1)
		nth = int(m.get_string(2)) - 1
	return {"base": base, "nth": nth, "si": si, "mat": mat_kind(mat)}


## A material's kind, as a key ("hull:athens", a shader's file, a class).
static func mat_kind(mat: Variant) -> String:
	if mat is String:
		return mat
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		return (mat as ShaderMaterial).shader.resource_path.get_file()
	if mat is Material:
		return (mat as Material).get_class()
	return "code" if mat is Callable else ""


## Recorded paths (`keys`: path -> key) found among the parts of a new build (`now`: [{path, key}]):
## {recorded path: path now}. The same path with the same name first, then the same name (which one of it),
## then - the name gone (a reroll, an edit of the code renamed it) - the same surface of the same material.
## Paths matched by none aren't in it (kept in the record: a later build that has them gets them again).
static func match_paths(keys: Dictionary, now: Array) -> Dictionary:
	var out := {}
	var taken := {}
	var by_path := {}
	for e in now:
		by_path[str(e["path"])] = e
	var rest: Array = []
	for p in keys:
		var k: Dictionary = keys[p]
		if by_path.has(p) and str((by_path[p]["key"] as Dictionary).get("base", "")) == str(k.get("base", "")):
			out[p] = p
			taken[p] = true
		else:
			rest.append(p)
	var later: Array = []
	for p in rest:
		var k: Dictionary = keys[p]
		var same: Array = now.filter(func(e): return str(e["key"]["base"]) == str(k.get("base", "")) and not taken.has(str(e["path"])))
		if same.is_empty():
			later.append(p)
			continue
		var pick: Dictionary = {}
		for e in same:
			if int(e["key"]["nth"]) == int(k.get("nth", 0)):
				pick = e
		if pick.is_empty():
			later.append(p)   # (fewer of that name now: this one isn't there)
			continue
		out[p] = str(pick["path"])
		taken[str(pick["path"])] = true
	for p in later:
		var k: Dictionary = keys[p]
		if (now.filter(func(e): return str(e["key"]["base"]) == str(k.get("base", ""))) as Array).size() > 0:
			continue   # (its name is there - just not this many of it: not another part in its place)
		for e in now:
			if taken.has(str(e["path"])):
				continue
			if int(e["key"]["si"]) == int(k.get("si", -1)) and str(e["key"]["mat"]) == str(k.get("mat", "")):
				out[p] = str(e["path"])
				taken[str(e["path"])] = true
				break
	return out


# --- Running the steps --------------------------------------------------------------------

## The layer's record done to `parts` (a generator's, with their paths): the taken and hidden left out,
## the moved moved, the re-materialled given theirs (`mats`: path -> Material, from the saved model); then
## `own` (your layer's parts) added. {parts, unmatched: [paths]}.
static func apply_layer(parts: Array, layer: Dictionary, mats: Dictionary, own: Array, operands := {}, all_own := []) -> Dictionary:
	var now: Array = []
	for p in parts:
		if p.has("path"):
			now.append({"path": str(p["path"]), "key": key_of(str(p["path"]), int(p.get("si", -1)), p.get("material"))})
	var keys: Dictionary = (layer.get("keys", {}) as Dictionary).duplicate()
	var recorded: Array = []
	for k in ["taken", "hidden"]:
		recorded.append_array(layer.get(k, []))
	recorded.append_array((layer.get("moved", {}) as Dictionary).keys())
	var mods: Dictionary = layer.get("mods", {}) if layer.get("mods") is Dictionary else {}
	recorded.append_array(mods.keys())
	var lm: Variant = layer.get("materials", [])
	recorded.append_array((lm as Dictionary).keys() if lm is Dictionary else lm)
	if layer.get("layers") is Dictionary:
		recorded.append_array((layer["layers"] as Dictionary).keys())   # (morphed objects: found as the rest)
	for p in recorded:
		if not keys.has(p):
			keys[p] = key_of(str(p), -1, "")
	var found := match_paths(keys, now)
	var gone := {}
	var errors: Array = []
	for k in ["taken", "hidden"]:
		for p in layer.get(k, []):
			if found.has(p):
				gone[found[p]] = true
	var moved: Dictionary = layer.get("moved", {})
	var out: Array = []
	for p in parts:
		var path := str(p.get("path", ""))
		if gone.has(path):
			continue
		var q: Dictionary = p
		for rp in moved:
			if found.get(rp, "") == path and path != "":
				var t: Variant = moved[rp]
				q = q.duplicate()
				q["xform"] = (t if t is Transform3D else xf_of(t)) * (q.get("xform", Transform3D.IDENTITY) if q.get("xform") is Transform3D else Transform3D.IDENTITY)
		for rp in mats:
			if found.get(rp, "") == path and path != "" and mats[rp] is Material:
				q = q.duplicate()
				q["material"] = mats[rp]
		var st: Array = []
		for rp in mods:
			if found.get(rp, "") == path and path != "":
				st = mods[rp]
		if st.is_empty():
			out.append(q)
			continue
		var r := modified(q, st, operands)
		out.append_array(r["parts"])
		for e in r["errors"]:
			errors.append("%s: %s" % [path, e])
	for p in own:
		out.append((p as Dictionary).duplicate())
	var lay: Variant = layer.get("layers", {})
	if lay is Dictionary:
		for bp in lay:
			var mp := morph_part(parts, str(found.get(bp, bp)), lay[bp], all_own)
			if not mp.is_empty():
				out.append_array(mp)
	var unmatched: Array = recorded.filter(func(p): return not found.has(p))
	return {"parts": out, "unmatched": unmatched, "errors": errors}


## An object's layers morphed (its record `rec`: {order, off, morph} - Morpheas's Layers tool): with two or more layers
## on and a morph under 1, the bottom one's surfaces (the base part at `path` in `parts`, or your copy in `all_own`, by
## name) moved toward the ones above it (LayerMorph) - [] when there's no morph to make.
static func morph_part(parts: Array, path: String, rec: Variant, all_own: Array) -> Array:
	if not rec is Dictionary:
		return []
	var on: Array = ((rec as Dictionary).get("order", []) as Array).filter(func(n): return not str(n) in (rec as Dictionary).get("off", []))
	var s := float((rec as Dictionary).get("morph", 1.0))
	if on.size() < 2 or s >= 0.999:
		return []
	var of := func(n: String) -> Array:
		var got: Array = []
		if n == "":
			for p in parts:
				if str(p.get("path", "")) == path:
					got.append(p)
		else:
			for p in all_own:
				var pn := str(p.get("name", ""))
				if pn == n or pn.begins_with(n + " "):
					got.append(p)
		return got
	var bottom: Array = of.call(str(on[0]))
	if bottom.is_empty():
		return []
	var LM: GDScript = load("res://scripts/world/assets/layer_morph.gd")
	var bxf: Transform3D = bottom[0].get("xform") if bottom[0].get("xform") is Transform3D else Transform3D.IDENTITY
	var layer_tris: Array = []
	for i in range(1, on.size()):
		var t := PackedVector3Array()
		for q in of.call(str(on[i])):
			var qxf: Transform3D = q.get("xform") if q.get("xform") is Transform3D else Transform3D.IDENTITY
			t.append_array(LM.tris_of(q["arrays"], bxf.affine_inverse() * qxf))
		layer_tris.append(t)
	var out: Array = []
	for b in bottom:
		var q: Dictionary = (b as Dictionary).duplicate()
		q["arrays"] = LM.morphed_arrays(b["arrays"], layer_tris, s)
		q.erase("path")   # (not a base part any more: no record matches it)
		q["name"] = str(b.get("name", "Morph")) + " morph"
		out.append(q)
	return out


## Part `q` with modifier stack `st` worked out on it (MeshMods.run_recorded; `operands`: name -> Mesh): {parts (its
## result's surfaces, each a part where it was, with its material - the first keeps its path), errors: [text]}.
static func modified(q: Dictionary, st: Array, operands: Dictionary) -> Dictionary:
	var base := ArrayMesh.new()
	base.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, q["arrays"], [], {}, int(q.get("format", 0)))
	var r := MeshMods.run_recorded(base, st, operands, str(q.get("name", q.get("path", "the part"))))
	var errs: Array = (r["errors"] as Dictionary).values()
	var m: Mesh = r["mesh"]
	if m == base or m == null:
		return {"parts": [q], "errors": errs}
	var out: Array = []
	for k in m.get_surface_count():
		var e := q.duplicate()
		e["arrays"] = m.surface_get_arrays(k)
		e["format"] = (m as ArrayMesh).surface_get_format(k) & _keep_format() if m is ArrayMesh else 0   # (the result's own channels)
		if k > 0:
			e["name"] = "%s %d" % [str(q.get("name", "Surface")), k]
			e.erase("path")
		out.append(e)
	return {"parts": out, "errors": errs}


## Modifier `s` run on `parts`: [parts, error ("" none)]. Its PARAMS' defaults under `params`; it gets
## copies (whatever it does to them, the parts given stay as they were).
static func modify(s: Script, parts: Array, seed: int, params: Dictionary, guides: Dictionary) -> Array:
	if s == null:
		return [parts, "no script"]
	if not s.get_script_method_list().any(func(f): return str(f["name"]) == "modify"):
		return [parts, "no modify(parts, seed, params, guides)"]
	var p := CustomAssets.defaults(s)
	p.merge(params, true)
	var r: Variant = s.call("modify", copy_parts(parts), seed, p, guides)
	if not r is Array:
		return [parts, "modify() returned %s, not the parts (an Array)" % type_string(typeof(r))]
	var good: Array = []
	for q in r:
		if q is Dictionary and q.get("arrays") is Array and (q["arrays"] as Array).size() == Mesh.ARRAY_MAX and q["arrays"][Mesh.ARRAY_VERTEX] is PackedVector3Array:
			good.append(q)
	return [good, ""]


## The steps `steps` run in order on `parts` (each on: a "code" step's script from `scripts` - the edited
## copies, path -> Script - or loaded; a "layer" step: `layer` {record, mats, own}). `cache` (optional,
## kept between runs): each step's result by what went into it - a run starts again from the first step
## whose input, code or knobs changed. {parts, errors: [[step index, message]], unmatched, ran: [indices]}.
static func run_steps(parts: Array, steps: Array, seed: int, guides: Dictionary, scripts := {}, layer := {}, cache := {}, input_key := 0) -> Dictionary:
	var errors: Array = []
	var unmatched: Array = []
	var ran: Array = []
	var key := input_key
	for i in steps.size():
		var st: Dictionary = steps[i]
		if not bool(st.get("on", true)):
			continue
		match str(st.get("kind", "")):
			"layer":
				if layer.is_empty():
					continue
				key = hash([key, "layer", layer.get("sig", 0)])
				var r := apply_layer(parts, layer.get("record", {}), layer.get("mats", {}), layer.get("own", []), layer.get("ops", {}), layer.get("own_all", []))
				parts = r["parts"]
				unmatched = r["unmatched"]
				for e in r["errors"]:
					errors.append([i, e])
			"code":
				var path := str(st.get("script", ""))
				key = hash([key, path, st.get("src_hash", 0), var_to_str(st.get("params", {})), seed, _guides_sig(guides)])
				var hit: Dictionary = cache.get(i, {})
				if not cache.is_empty() and int(hit.get("key", -1)) == key:
					parts = hit["parts"]
					if str(hit.get("error", "")) != "":
						errors.append([i, hit["error"]])
					continue
				var s: Script = scripts.get(path) if scripts.has(path) else (load(path) if ResourceLoader.exists(path) else null)
				var r2 := modify(s, parts, seed, st.get("params", {}), guides)
				parts = r2[0]
				if str(r2[1]) != "":
					errors.append([i, r2[1]])
				cache[i] = {"key": key, "parts": parts, "error": r2[1]}
				ran.append(i)
	return {"parts": parts, "errors": errors, "unmatched": unmatched, "ran": ran}


static func _guides_sig(g: Dictionary) -> int:
	var h := 0
	for k in g:
		h = hash([h, k, (g[k] as Dictionary).get("points", PackedVector3Array())])
	return h


# --- In the game: a recipe asset built -------------------------------------------------------

## (Any thread) The asset whose model is `res_path` built from its recipe: its base made again (the
## generator's code - shaders and all - or the ECurve model's meshes), its steps run. `seed` < 0: the
## recipe's own. {surfaces (CustomAssets.node takes them), size, note} or {error}.
static func build(res_path: String, seed := -1, file := "") -> Dictionary:
	var r := read(res_path, file)
	if r.is_empty():
		return {"error": "no recipe beside " + res_path}
	var base: Dictionary = r["base"]
	var sd := int(base.get("seed", 0)) if seed < 0 else seed
	var parts: Array = []
	var size := 0.0
	var mp := model_parts(file if file != "" else EditTarget.read_path(res_path))
	match str(base.get("kind", "")):
		"code":
			var a := MorpheasAdapters.find(MorpheasAdapters.all_builtin(), str(base.get("adapter", "")))
			if a.is_empty():
				return {"error": "no generator " + str(base.get("adapter", ""))}
			var src := str(a["source"])
			var s: Script = load(src) if ResourceLoader.exists(src) else null
			var p := MorpheasAdapters.defaults(a)
			p.merge(base.get("params", {}), true)
			MorpheasGuides.begin(r["guides"])
			var res: Variant = (a["build"] as Callable).call(s, {"seed": sd, "emp": str(base.get("emp", "")), "params": p})
			MorpheasGuides.end()
			if not res is Dictionary or (res as Dictionary).has("error"):
				return {"error": str(res.get("error", "the generator failed")) if res is Dictionary else "the generator failed"}
			var surfaces: Array = res.get("surfaces", [])
			if res.get("node") is Node3D:
				surfaces = surfaces + MorpheasAdaptersWorld.harvest(res["node"])   # (a node-built base: its meshes, still)
				(res["node"] as Node).free()
			parts = parts_of(surfaces)
			size = float(res.get("size", 0.0))
		"ecurve":
			var own_file := str(base.get("model", res_path))
			parts = (model_parts(EditTarget.read_path(own_file)) if own_file != res_path else mp).get("all", []).duplicate()
	var layer := {"record": r["layer"], "mats": mp.get("base_mats", {}), "own": mp.get("layer", []), "ops": mp.get("operands", {}), "sig": 1, "own_all": mp.get("own_all", [])}
	if str(base.get("kind", "")) == "ecurve":
		layer = {}   # (an ECurve model is its own base: there's no generated base for a layer over it)
	var run := run_steps(parts, r["steps"], sd, r["guides"], {}, layer)
	var out: Array = run["parts"]
	if out.is_empty():
		return {"error": "the recipe built nothing"}
	if size <= 0.0:
		size = 4.0
	return {"surfaces": out, "size": size, "errors": run["errors"]}


## (Any thread; cached a model file) A saved model's meshes as parts: "layer" - yours (not a generator's),
## "all" - every one, "base_mats" - the generator's parts' materials by path (those you gave them), "operands" -
## the meshes a modifier stack can name, by name: yours in the model and the hidden operands beside it
## (<file>.mods.scn - MeshMods keeps them there).
static func model_parts(file: String) -> Dictionary:
	_lock.lock()
	var hit: Variant = _model_parts.get(file)
	_lock.unlock()
	if hit is Dictionary:
		return hit
	var out := {"layer": [], "all": [], "own_all": [], "base_mats": {}, "operands": {}}
	var root: Node3D = MeshIO.read(file) if file != "" and (FileAccess.file_exists(file) or ResourceLoader.exists(file)) else null
	if root:
		for mi: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if mi.mesh == null or mi.mesh.get_surface_count() == 0:
				continue
			var ex: Variant = mi.get_meta("extras", {})
			var gen: bool = ex is Dictionary and bool((ex as Dictionary).get("morpheas_part", false))
			var xf := _rel(mi, root)
			if not gen:
				out["operands"][str(mi.name)] = mi.mesh
			if gen:
				var coll := mi.get_parent()
				var path := str(coll.get_path_to(mi)) if coll else str(mi.name)
				var mat: Material = mi.material_override if mi.material_override else mi.mesh.surface_get_material(0)
				if mat:
					out["base_mats"][path] = mat
			for k in mi.mesh.get_surface_count():
				if mi.mesh.surface_get_primitive_type(k) != Mesh.PRIMITIVE_TRIANGLES:
					continue
				var a := mi.mesh.surface_get_arrays(k)
				for c in [Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
					a[c] = null   # (a still part: no skin)
				var p := {"arrays": a, "material": mi.material_override if mi.material_override else mi.mesh.surface_get_material(k),
					"xform": xf, "name": str(mi.name) if mi.mesh.get_surface_count() == 1 else "%s %d" % [mi.name, k]}
				if p["material"] == null:
					p["material"] = "plain"
				(out["all"] as Array).append(p)
				if not gen and mi.visible:
					(out["layer"] as Array).append(p)
				if not gen:
					(out["own_all"] as Array).append(p)   # (hidden ones too: a morph's layers)
		root.free()
	var side := file + MeshMods.SIDE
	if file != "" and (FileAccess.file_exists(side) or ResourceLoader.exists(side)):
		var ps := ResourceLoader.load(side, "", ResourceLoader.CACHE_MODE_IGNORE) as PackedScene
		var sr: Node = ps.instantiate() if ps else null
		if sr:
			for q in sr.get_children():
				if q is MeshInstance3D and q.has_meta("operand_in") and (q as MeshInstance3D).mesh:
					out["operands"][str(q.name)] = (q as MeshInstance3D).mesh
			sr.free()
	_lock.lock()
	_model_parts[file] = out
	_lock.unlock()
	return out


static func _rel(n: Node3D, root: Node) -> Transform3D:
	var t := n.transform
	var p := n.get_parent()
	while p != null and p != root:
		if p is Node3D:
			t = (p as Node3D).transform * t
		p = p.get_parent()
	return t


# --- Generator layers: a recipe applied wherever the game builds a generator ----------------------

## The recipes registered as layers of generator `id` (data/assets.json entries with "recipe" and
## "layer_for"; "asset:*" - every asset of yours).
static func layers_for(id: String) -> Array:
	if not _layers_read:
		_read_layers()
	if _layers.is_empty():
		return []
	var out: Array = _layers.get(id, [])
	if id.begins_with("asset:") and _layers.has("asset:*"):
		out = out + _layers["asset:*"]
	return out


## Any layer registered for generator `id`? (The game's entry points ask this first: false - nothing else done.)
static func has_layers(id: String) -> bool:
	if _layers_read and _layers.is_empty():
		return false
	return not layers_for(id).is_empty()


static func _read_layers() -> void:
	_lock.lock()
	if _layers_read:
		_lock.unlock()
		return
	var found := {}
	for a in CustomAssets.list(registry, true):
		var gen := str(a.get("layer_for", ""))
		var rp := str(a.get("recipe", ""))
		if gen == "" or rp == "":
			continue
		var r := read(rp)
		if r.is_empty():
			continue
		if not found.has(gen):
			found[gen] = []
		(found[gen] as Array).append({"path": rp, "recipe": r})
	_layers = found
	_layers_read = true
	_lock.unlock()


## The layers read from registry `path` from now on (tests: a mod's), read again.
static func use_registry(path: String) -> void:
	registry = path
	reload()


## The registry changed (Morpheas registered or took off a layer): read again, the cached results let go.
static func reload() -> void:
	_lock.lock()
	_layers = {}
	_layers_read = false
	_layer_cache = {}
	_model_parts = {}
	_lock.unlock()


## (Any thread) Generator `id`'s parts (`parts`: its surfaces' dictionaries, as its Morpheas adapter makes
## them - their names the base's paths) with every layer registered for it applied: each recipe's steps
## (your layer's parts added, your hidden / moved / re-materialled base parts done again, its modifiers).
## Cached by `seed` and `ctx` (the same design asked again: the same parts). No layer: `parts`, untouched.
static func apply(id: String, parts: Array, seed: int, ctx := {}) -> Array:
	if not has_layers(id):
		return parts
	var ck := "%s|%d|%s" % [id, seed, var_to_str(ctx)]
	_lock.lock()
	var hit: Variant = _layer_cache.get(ck)
	_lock.unlock()
	if hit is Array:
		return copy_parts(hit)
	var out := parts_of(parts)
	for e in layers_for(id):
		var r: Dictionary = e["recipe"]
		var mp := model_parts(EditTarget.read_path(str(e["path"])))
		var layer := {"record": r["layer"], "mats": mp.get("base_mats", {}), "own": mp.get("layer", []), "ops": mp.get("operands", {}), "sig": 1, "own_all": mp.get("own_all", [])}
		out = run_steps(out, r["steps"], seed, r["guides"], {}, layer)["parts"]
	_lock.lock()
	_layer_cache[ck] = out
	_lock.unlock()
	return copy_parts(out)


## apply() for a generator that makes one shared surface (a rock, the pouch): its arrays in, the layers'
## parts merged back into one surface out (all drawn with its material). No layer: `arrays`, untouched.
static func apply_merged(id: String, arrays: Array, seed: int, name := "Surface", material: Variant = "plain") -> Array:
	if not has_layers(id):
		return arrays
	return arrays_of(apply(id, [{"arrays": arrays, "name": name, "material": material}], seed))


static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))
