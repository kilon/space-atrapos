class_name Recipes
extends RefCounted
## An asset's recipe: what you changed in Morpheas on a generated asset's ECurve model, kept beside it
## (<model file>.recipe.json; written through EditTarget, so a mod's asset keeps its recipe in the mod). Format 2 (since
## 2026-12-10, the quad-only ECurves - design external/reports/ecurve_quads/design.md §1.3, §1.4, §9.1):
##   {"format": 2, "asset": "<the look / generator id>",
##    "overrides": {object id: ECO json | null},        # an edited generated object, whole (for every seed); null: deleted
##    "added": [ECL json],                               # your layers (or objects joined to a layer of the same id)
##    "states": {object id: 0|1|2}, "levels": {object id: 0..4}, "mats": {object id: {slot: material id}},
##    "layers": {layer id: {"visible", "locked", "order"}}, "weights": {layer id: 0..1}}
## In memory (read / normalized) the objects and layers are ECO / ECL dictionaries (ec_io.gd's of_json); the game and
## Morpheas both apply it to the look's model on a worker: ec_model.gd apply_recipe(ecm, recipe) (apply_ecm here).
## Older records (format 1: a base + steps, a "layer" of taken / moved / mods / keys / layers with weights) are ignored:
## read() drops the file with a log line; the format-1 helpers that worked them (apply_layer, morph_part, modified,
## model_parts, build's base, the surface-level generator layers apply / apply_merged / has_layers) are harmless no-ops
## now - their callers keep running and get what they gave. The plain-part helpers (parts_of, merge_arrays, key_of,
## match_paths, modify, run_steps' "code" steps) work as before.
## Everything here runs on any thread (workers): plain data in, plain data out.

const SUFFIX := ".recipe.json"
const FORMAT := 2
const LAYERS_REGISTRY := "res://data/assets.json"
const ECIO := preload("res://scripts/world/ecurve/ec_io.gd")
const ECM := preload("res://scripts/world/ecurve/ec_model.gd")
## The generators a recipe can be a layer of (data/assets.json entries with "layer_for").
const LAYER_GENERATORS := {"ship": "EmpireHulls (every empire's ships)", "rock": "CosmosRocks (asteroid fields)", "loot": "CosmosLoot (the loot pouch)",
	"asset:*": "your assets (CustomAssets.spawn)"}
## A format-2 recipe's keys (and their empty values).
const KEYS := {"overrides": {}, "added": [], "states": {}, "levels": {}, "mats": {}, "layers": {}, "weights": {}}

## Where the layers are listed (the game's data/assets.json - a mod's copy over it; tests point it elsewhere).
static var registry := LAYERS_REGISTRY
static var _layers := {}           # generator / asset id -> [{path, recipe}]
static var _layers_read := false
static var _layer_cache := {}      # (format 1's; unused)
static var _model_parts := {}      # (format 1's; unused)
static var _lock := Mutex.new()


# --- The file ---------------------------------------------------------------------------------

## The recipe kept beside model `res_path` ({} - none, or an older format: dropped, logged). `file`: the file to read
## instead (a mod's, a variant's).
static func read(res_path: String, file := "") -> Dictionary:
	var f := (file if file != "" else EditTarget.read_path(res_path + SUFFIX).trim_suffix(SUFFIX)) + SUFFIX
	if not FileAccess.file_exists(f):
		return {}
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(f))
	if not d is Dictionary or int(d.get("format", 0)) != FORMAT:
		print("Recipes: an older recipe (format %s): dropped (%s)" % [str(d.get("format", "?")) if d is Dictionary else "?", f])
		return {}
	return normalized(d)


## Written beside model file `file` (an empty recipe: any old one removed). OK or an error.
static func write(file: String, recipe: Dictionary) -> int:
	var f := file + SUFFIX
	var r := normalized(recipe) if not recipe.is_empty() else {}
	if r.is_empty() or is_empty(r):
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(f)
		return OK
	var fa := FileAccess.open(f, FileAccess.WRITE)
	if fa == null:
		return FileAccess.get_open_error()
	fa.store_string(JSON.stringify(to_json(r), "\t") + "\n")
	fa.close()
	return OK


## Nothing changed in it (no override, addition, state, level, material, layer record or weight).
static func is_empty(r: Dictionary) -> bool:
	for k in KEYS:
		var v: Variant = r.get(k)
		if (v is Dictionary and not (v as Dictionary).is_empty()) or (v is Array and not (v as Array).is_empty()):
			return false
	return true


## A recipe as the file keeps it (format 2): objects and layers as ec_io.gd's JSON.
static func to_json(r: Dictionary) -> Dictionary:
	var n := normalized(r)
	var ov := {}
	for id in n["overrides"]:
		ov[id] = null if n["overrides"][id] == null else ECIO.to_json(n["overrides"][id])
	var added: Array = []
	for l in n["added"]:
		added.append(ECIO.layer_to_json(l))
	var mats := {}
	for id in n["mats"]:
		var m := {}
		for slot in n["mats"][id]:
			m[str(slot)] = str(n["mats"][id][slot])
		mats[id] = m
	return {"format": FORMAT, "asset": n["asset"], "overrides": ov, "added": added, "states": n["states"].duplicate(), "levels": n["levels"].duplicate(),
		"mats": mats, "layers": n["layers"].duplicate(true), "weights": n["weights"].duplicate()}


## A recipe read back (or made; format 2): every key there, objects as ECOs, layers as ECLs, numbers as numbers. A
## format-1 dictionary's own keys are ignored (it comes out empty). The older callers' keys ("base", "steps", "layer",
## "guides", "layer_for") are there, empty - nothing reads them now.
static func normalized(d: Dictionary) -> Dictionary:
	var ov := {}
	var dov: Variant = d.get("overrides", {})
	if dov is Dictionary:
		for id in dov:
			var o: Variant = dov[id]
			if o == null:
				ov[str(id)] = null
			elif o is Dictionary:
				ov[str(id)] = _eco(o)
	var added: Array = []
	for l in (d.get("added", []) if d.get("added") is Array else []):
		if l is Dictionary:
			added.append(_ecl(l))
	var states := {}
	var levels := {}
	var mats := {}
	var layers := {}
	var weights := {}
	for id in (d.get("states", {}) if d.get("states") is Dictionary else {}):
		states[str(id)] = clampi(int(d["states"][id]), 0, 2)
	for id in (d.get("levels", {}) if d.get("levels") is Dictionary else {}):
		levels[str(id)] = clampi(int(d["levels"][id]), 0, 4)
	for id in (d.get("mats", {}) if d.get("mats") is Dictionary else {}):
		if d["mats"][id] is Dictionary:
			var m := {}
			for slot in d["mats"][id]:
				m[int(slot)] = str(d["mats"][id][slot])
			mats[str(id)] = m
	for id in (d.get("layers", {}) if d.get("layers") is Dictionary else {}):
		var rec: Variant = d["layers"][id]
		if not rec is Dictionary:
			continue
		var e := {}
		for k in ["visible", "locked"]:
			if rec.has(k):
				e[k] = bool(rec[k])
		if rec.has("order"):
			e["order"] = int(rec["order"])
		layers[str(id)] = e
	for id in (d.get("weights", {}) if d.get("weights") is Dictionary else {}):
		weights[str(id)] = clampf(float(d["weights"][id]), 0.0, 1.0)
	return {"format": FORMAT, "asset": str(d.get("asset", "")), "overrides": ov, "added": added, "states": states, "levels": levels, "mats": mats,
		"layers": layers, "weights": weights,
		"base": {}, "steps": [], "layer": {}, "guides": {}, "layer_for": ""}


## An override as JSON or an ECO: an ECO.
static func _eco(o: Dictionary) -> Dictionary:
	return (o as Dictionary).duplicate(true) if o.get("p") is PackedVector3Array else ECIO.of_json(o)


static func _ecl(l: Dictionary) -> Dictionary:
	var objs: Array = l.get("objects", [])
	if objs.is_empty() or (objs[0] is Dictionary and (objs[0] as Dictionary).get("p") is PackedVector3Array):
		var c: Dictionary = l.duplicate(true)
		if not c.get("xf") is Transform3D:
			c["xf"] = xf_of(c.get("xf"))
		return c
	return ECIO.layer_of_json(l)


## Recipe `r` with object `o` (its id) kept whole as an override: an edit to a generated object.
static func set_override(r: Dictionary, o: Dictionary) -> void:
	if not r.get("overrides") is Dictionary:
		r["overrides"] = {}
	r["overrides"][str(o.get("id", ""))] = (o as Dictionary).duplicate(true)


## Recipe `r` with object `id` deleted (a generated object you took away).
static func set_deleted(r: Dictionary, id: String) -> void:
	if not r.get("overrides") is Dictionary:
		r["overrides"] = {}
	r["overrides"][id] = null


## "Revert to generated": object `id`'s override, state, level and materials taken out of `r`.
static func revert(r: Dictionary, id: String) -> void:
	for k in ["overrides", "states", "levels", "mats"]:
		if r.get(k) is Dictionary:
			(r[k] as Dictionary).erase(id)


## Look model `ecm` with recipe `r` applied (ec_model.gd apply_recipe: any thread; a copy).
static func apply_ecm(ecm: Dictionary, r: Dictionary) -> Dictionary:
	return ECM.apply_recipe(ecm, normalized(r) if not r.is_empty() else {})


## (Format 1's steps; kept for the editor's step list until it's rewritten.)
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

## (Format 1's layer record - taken / hidden / moved / re-materialled base parts, modifier stacks, morphed layers: ignored
## since format 2.) `parts` as given with `own` (your parts) added. {parts, unmatched: [], errors: []}.
static func apply_layer(parts: Array, _layer: Dictionary, _mats: Dictionary, own: Array, _operands := {}, _all_own := []) -> Dictionary:
	var out: Array = parts.duplicate()
	for p in own:
		out.append((p as Dictionary).duplicate())
	return {"parts": out, "unmatched": [], "errors": []}


## (Format 1's morphed layers - LayerMorph, retired: layer weights now blend ECurve objects, ec_model.gd blend.) [].
static func morph_part(_parts: Array, _path: String, _rec: Variant, _all_own: Array) -> Array:
	return []


## (Format 1's modifier stacks - MeshMods, retired.) Part `q` as it is: {parts: [q], errors: []}.
static func modified(q: Dictionary, _st: Array, _operands: Dictionary) -> Dictionary:
	return {"parts": [q], "errors": []}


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

## (Any thread; format 1's recipe assets - a base made again, then steps.) A format-2 recipe is applied to its look's
## model by ec_build.gd (ECurve models are meshed there): {error} here, said plainly - CustomAssets shows nothing for it.
static func build(res_path: String, _seed := -1, file := "") -> Dictionary:
	var r := read(res_path, file)
	if r.is_empty():
		return {"error": "no recipe beside " + res_path}
	return {"error": "a format-2 recipe (%s): built through ec_build, not here" % str(r.get("asset", ""))}


## (Format 1's saved model parts; retired.) Nothing: {layer: [], all: [], own_all: [], base_mats: {}, operands: {}}.
static func model_parts(_file: String) -> Dictionary:
	return {"layer": [], "all": [], "own_all": [], "base_mats": {}, "operands": {}}


# --- Generator layers: recipes registered for a generator or an asset ------------------------------

## The format-2 recipes registered for generator / asset `id` (data/assets.json entries with "recipe" and "layer_for",
## or whose recipe's "asset" is `id`; "asset:*" - every asset of yours): [{path, recipe}].
static func layers_for(id: String) -> Array:
	if not _layers_read:
		_read_layers()
	if _layers.is_empty():
		return []
	var out: Array = _layers.get(id, [])
	if id.begins_with("asset:") and _layers.has("asset:*"):
		out = out + _layers["asset:*"]
	return out


## The recipe the game applies to `id`'s model (ec_build): the registered ones merged in order (a later one's records
## over an earlier one's; added layers joined). {} - none.
static func for_asset(id: String) -> Dictionary:
	var ls := layers_for(id)
	if ls.is_empty():
		return {}
	var out := normalized({"asset": id})
	for e in ls:
		var r: Dictionary = e["recipe"]
		for k in ["overrides", "states", "levels", "mats", "layers", "weights"]:
			(out[k] as Dictionary).merge(r.get(k, {}), true)
		(out["added"] as Array).append_array(r.get("added", []))
	return out


## (Format 1's surface-level generator layers: gone - format-2 recipes apply to ECurve models, for_asset + apply_ecm.)
## False: the game's surface generators (EmpireHulls, CosmosRocks, the loot pouch) skip their layer step.
static func has_layers(_id: String) -> bool:
	return false


static func _read_layers() -> void:
	_lock.lock()
	if _layers_read:
		_lock.unlock()
		return
	var found := {}
	for a in CustomAssets.list(registry, true):
		var rp := str(a.get("recipe", ""))
		if rp == "":
			continue
		var r := read(rp)
		if r.is_empty():
			continue
		var gen := str(a.get("layer_for", ""))
		if gen == "":
			gen = str(r.get("asset", ""))
		if gen == "":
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


## The registry changed (Morpheas registered or took off a recipe): read again.
static func reload() -> void:
	_lock.lock()
	_layers = {}
	_layers_read = false
	_layer_cache = {}
	_model_parts = {}
	_lock.unlock()


## (Format 1's surface-level layers: gone.) `parts` as given.
static func apply(_id: String, parts: Array, _seed: int, _ctx := {}) -> Array:
	return parts


## (Format 1's surface-level layers: gone.) `arrays` as given.
static func apply_merged(_id: String, arrays: Array, _seed: int, _name := "Surface", _material: Variant = "plain") -> Array:
	return arrays


static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))
