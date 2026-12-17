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
## read() drops the file with a log line.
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
## format-1 dictionary's own keys are ignored (it comes out empty).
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
		"layers": layers, "weights": weights}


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


## A material's kind, as a key ("hull:athens", a shader's file, a class).
static func mat_kind(mat: Variant) -> String:
	if mat is String:
		return mat
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		return (mat as ShaderMaterial).shader.resource_path.get_file()
	if mat is Material:
		return (mat as Material).get_class()
	return "code" if mat is Callable else ""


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
	_lock.unlock()


static func xf_arr(t: Transform3D) -> Array:
	return [t.basis.x.x, t.basis.x.y, t.basis.x.z, t.basis.y.x, t.basis.y.y, t.basis.y.z, t.basis.z.x, t.basis.z.y, t.basis.z.z, t.origin.x, t.origin.y, t.origin.z]


static func xf_of(a: Variant) -> Transform3D:
	if not a is Array or (a as Array).size() < 12:
		return Transform3D()
	return Transform3D(Basis(Vector3(a[0], a[1], a[2]), Vector3(a[3], a[4], a[5]), Vector3(a[6], a[7], a[8])), Vector3(a[9], a[10], a[11]))
