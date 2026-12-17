class_name MorpheasNew
extends RefCounted
## Morpheas's new assets: "New asset" writes a generator from the template (the
## CustomAssets contract: PARAMS and a static build(seed, params) returning mesh
## arrays) into scripts/world/assets/<id>.gd and lists it in data/assets.json -
## through EditTarget: the game's folder, or the mod being made (its files are laid
## out like the game's). "Duplicate as new asset" copies a generator of the game:
## its code as a kit of your own (<id>_kit.gd - the class_name taken off, its
## references to itself made its own) and an asset script that builds it the way
## Morpheas previews the original (MorpheasAdapters.run) - edit the kit and it's
## yours; the original is never touched.

const TEMPLATE := """extends RefCounted
## {LABEL}: a procedural asset of your own (Morpheas). build() runs on a worker:
## it returns plain mesh arrays - never nodes - and the game makes the meshes.
## PARAMS are its knobs (name: [default, min, max] / a colour / a bool /
## [default, [options]]): Morpheas shows them; the inspector edits their defaults here.

const PARAMS := {
	"size": [4.0, 0.5, 40.0],
	"segments": [12, 3, 48],
	"twist": [0.4, 0.0, 3.0],
	"empire": ["minoa", ["minoa", "athens", "sparta", "mycenae", "ionia", "cyclades", "pirates"]],
}


static func build(seed: int, params: Dictionary) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed
	var m := EmpireKit.Mesher.new()   # (faces in an empire's zones: its colours come from the material)
	var size: float = params["size"]
	var n: int = params["segments"]
	var h := size * rng.randf_range(1.6, 2.4)
	# A twisted spire of stacked blocks on a base.
	m.box(Vector3(size, size * 0.2, size), Transform3D(Basis.IDENTITY, Vector3(0, size * 0.1, 0)), EmpireKit.IRON)
	for i in n:
		var t := float(i) / n
		var w := size * lerpf(0.7, 0.2, t)
		var b := Basis(Vector3.UP, t * float(params["twist"]) * TAU)
		var zone := EmpireKit.ACCENT if i % 3 == 2 else EmpireKit.MAIN
		m.box(Vector3(w, h / n * 0.9, w), Transform3D(b, Vector3(0, size * 0.2 + h * (t + 0.5 / n), 0)), zone)
	m.cyl(Vector3(0, size * 0.2 + h, 0), Vector3(0, size * 0.2 + h + size * 0.5, 0), size * 0.08, 0.0, EmpireKit.LAMP, 8)
	return {"surfaces": [{"arrays": m.arrays(), "material": "hull:" + str(params["empire"])}], "size": h}
"""

const ASSET_OF_KIT := """extends RefCounted
## {LABEL}: a copy of the game's {FROM} ({SOURCE}) - its code is the kit beside
## this ({KIT}), yours to change; this builds it as Morpheas previews the original.

const KIT := preload("{KIT}")
const FROM := "{ADAPTER}"
const PARAMS := {PARAMS}


static func build(seed: int, params: Dictionary) -> Dictionary:
	return MorpheasAdapters.run(FROM, KIT, {"seed": seed, "emp": str(params.get("empire", "")), "params": params})
"""


## Morpheas's Generator: an asset made by a game generator's code with its inputs fixed (no copy of the code).
const GENERATED_OF_CODE := """extends RefCounted
## {LABEL}: generated from {FROM_LABEL} (seed {SEED}) by Morpheas's Generator - the game's code ({SOURCE}),
## called with these inputs fixed; the knobs are PARAMS (their defaults the chosen values), BAKED the properties.

const FROM := "{FROM}"
const SOURCE := "{SOURCE}"
const SEED := {SEED}
const BAKED := {BAKED}
const PARAMS := {PARAMS}


static func build(seed: int, params: Dictionary) -> Dictionary:
	var p: Dictionary = BAKED.duplicate()
	p.merge(params, true)
	return MorpheasAdapters.run(FROM, load(SOURCE), {"seed": SEED if seed == 0 else seed, "emp": str(p.get("empire", "")), "params": p})
"""

## The same over one of your own assets: its script's build, called with these inputs fixed.
const GENERATED_OF_ASSET := """extends RefCounted
## {LABEL}: generated from {FROM_LABEL} (seed {SEED}) by Morpheas's Generator - that asset's code ({SOURCE}),
## called with these inputs fixed; the knobs are PARAMS (their defaults the chosen values), BAKED the properties.

const FROM := "{FROM}"
const SOURCE := "{SOURCE}"
const SEED := {SEED}
const BAKED := {BAKED}
const PARAMS := {PARAMS}


static func build(seed: int, params: Dictionary) -> Dictionary:
	var base: Script = load(SOURCE)
	var p: Dictionary = CustomAssets.defaults(base)
	p.merge(BAKED, true)
	p.merge(params, true)
	return base.call("build", SEED if seed == 0 else seed, p)
"""


## An id from a name: lower case, words joined by "_" (letters, digits).
static func id_for(label: String) -> String:
	var out := ""
	for ch in label.strip_edges().to_lower():
		if (ch >= "a" and ch <= "z") or (ch >= "0" and ch <= "9"):
			out += ch
		elif not out.ends_with("_") and out != "":
			out += "_"
	out = out.trim_suffix("_")
	if out == "" or out[0] >= "0" and out[0] <= "9":
		out = "asset_" + out
	return out


## An id not taken yet (in the registry `reg` or on disk).
static func free_id(base: String, reg := CustomAssets.REGISTRY) -> String:
	var id := base
	var k := 2
	while not CustomAssets.info(id, EditTarget.read_path(reg)).is_empty() or FileAccess.file_exists(EditTarget.read_path(CustomAssets.DIR + id + ".gd")):
		id = "%s_%d" % [base, k]
		k += 1
	return id


## A new asset from the template: {id, path} or {error}.
static func create(label: String, category := "Custom") -> Dictionary:
	if not EditTarget.writable():
		return {"error": "nowhere to save (an exported game: make a mod)"}
	var id := free_id(id_for(label))
	var path := CustomAssets.DIR + id + ".gd"
	if not _write(path, TEMPLATE.replace("{LABEL}", label.strip_edges())):
		return {"error": "couldn't write " + path}
	var entry := {"id": id, "label": label.strip_edges(), "category": category, "script": path, "about": "An asset of your own (Morpheas)."}
	if not register(entry):
		return {"error": "couldn't write the registry (data/assets.json)"}
	return {"id": id, "path": path}


## A copy of adapter `a` (a game's generator) as an asset of your own: {id, path, kit} or {error}.
static func duplicate_adapter(a: Dictionary, label: String, emp := "", params := {}) -> Dictionary:
	if not EditTarget.writable():
		return {"error": "nowhere to save (an exported game: make a mod)"}
	if a.get("custom", false):
		return duplicate_asset(a, label)
	var id := free_id(id_for(label))
	var kit := CustomAssets.DIR + id + "_kit.gd"
	var path := CustomAssets.DIR + id + ".gd"
	var src := FileAccess.get_file_as_string(str(a["source"]))
	var head := "## (Morpheas: a copy of %s - the class_name taken off, its references to itself its own.)\n" % str(a["source"])
	if not _write(kit, head + MorpheasCompile.trial_source(src, true)):
		return {"error": "couldn't write " + kit}
	var p := {}
	if not (a.get("empires", []) as Array).is_empty():
		p["empire"] = [emp, a["empires"]]
	for d in a.get("params", []):
		var v: Variant = params.get(d[0], d[1])
		p[d[0]] = [v, d[2]] if d.size() == 3 and d[2] is Array else ([v, d[2], d[3]] if d.size() >= 4 else [v])
	var text := ASSET_OF_KIT.replace("{LABEL}", label.strip_edges()).replace("{FROM}", str(a["label"])).replace("{SOURCE}", str(a["source"])) \
		.replace("{KIT}", kit).replace("{ADAPTER}", str(a["id"])).replace("{PARAMS}", var_to_str(p))
	if not _write(path, text):
		return {"error": "couldn't write " + path}
	var entry := {"id": id, "label": label.strip_edges(), "category": str(a.get("category", "Custom")), "script": path, "kit": kit,
		"from": str(a["id"]), "about": "A copy of %s (Morpheas)." % str(a["label"])}
	if not register(entry):
		return {"error": "couldn't write the registry (data/assets.json)"}
	return {"id": id, "path": path, "kit": kit}


## A new asset of the same type as `a` made by its code with these inputs fixed (Morpheas's Generator): no copy of
## the code - the script calls the original's (`FROM` / `SOURCE`; one of yours: its script) with `seed`, the empire
## and every knob and property as given ({id, path} or {error}). Its PARAMS are the knobs at the chosen values, so
## Morpheas shows them and the game builds exactly this; the properties travel in BAKED.
static func generate_asset(a: Dictionary, label: String, seed: int, emp: String, params: Dictionary) -> Dictionary:
	if not EditTarget.writable():
		return {"error": "nowhere to save (an exported game: make a mod)"}
	if a.is_empty() or label.strip_edges() == "":
		return {"error": "no asset open, or no name"}
	var mine: bool = a.get("custom", false)
	var id := free_id(id_for(label))
	var path := CustomAssets.DIR + id + ".gd"
	var p := {}
	var knobs := {}
	var es: Array = a.get("empires", [])
	if not es.is_empty():
		p["empire"] = [emp, es]
		knobs["empire"] = true
	for d in a.get("params", []):
		var v: Variant = params.get(d[0], d[1])
		p[d[0]] = [v, d[2]] if d.size() == 3 and d[2] is Array else ([v, d[2], d[3]] if d.size() >= 4 else [v])
		knobs[str(d[0])] = true
	var baked := {}
	for k in params:
		if not knobs.has(str(k)) and (params[k] is int or params[k] is float or params[k] is bool or params[k] is String or params[k] is Color \
				or params[k] is Vector2 or params[k] is Vector3 or params[k] is Array or params[k] is Dictionary):
			baked[k] = params[k]
	var base_from := str(a["asset"]) if mine else str(a["id"])
	var base_src := str(a.get("script", a["source"])) if mine else str(a["source"])
	var text := (GENERATED_OF_ASSET if mine else GENERATED_OF_CODE).replace("{LABEL}", label.strip_edges()).replace("{FROM_LABEL}", str(a["label"])) \
		.replace("{FROM}", base_from).replace("{SOURCE}", base_src).replace("{SEED}", str(seed)) \
		.replace("{BAKED}", var_to_str(baked)).replace("{PARAMS}", var_to_str(p))
	if not _write(path, text):
		return {"error": "couldn't write " + path}
	var entry := {"id": id, "label": label.strip_edges(), "category": str(a.get("category", "Custom")), "script": path,
		"from": base_from, "about": "Generated from %s (seed %d) - Morpheas's Generator." % [str(a["label"]), seed]}
	if not register(entry):
		return {"error": "couldn't write the registry (data/assets.json)"}
	return {"id": id, "path": path}


## A copy of one of your own assets (its script, and its kit if it has one).
static func duplicate_asset(a: Dictionary, label: String) -> Dictionary:
	var info := CustomAssets.info(str(a.get("asset", "")), EditTarget.read_path(CustomAssets.REGISTRY))
	if info.is_empty():
		return {"error": "no such asset"}
	var id := free_id(id_for(label))
	var path := CustomAssets.DIR + id + ".gd"
	var text := FileAccess.get_file_as_string(EditTarget.read_path(str(info["script"])))
	var entry := info.duplicate()
	entry["id"] = id
	entry["label"] = label.strip_edges()
	entry["script"] = path
	if info.has("kit"):
		var kit := CustomAssets.DIR + id + "_kit.gd"
		if not _write(kit, FileAccess.get_file_as_string(EditTarget.read_path(str(info["kit"])))):
			return {"error": "couldn't write " + kit}
		text = text.replace(str(info["kit"]), kit)
		entry["kit"] = kit
	if not _write(path, text):
		return {"error": "couldn't write " + path}
	if not register(entry):
		return {"error": "couldn't write the registry"}
	return {"id": id, "path": path}


## Adds (or replaces) an entry of the registry, through EditTarget.
static func register(entry: Dictionary) -> bool:
	var rp := EditTarget.read_path(CustomAssets.REGISTRY)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(rp)) if FileAccess.file_exists(rp) else null
	if not d is Dictionary:
		d = {"assets": []}
	var list: Array = d.get("assets", [])
	list = list.filter(func(x): return x is Dictionary and str(x.get("id", "")) != str(entry["id"]))
	list.append(entry)
	d["assets"] = list
	var f := FileAccess.open(EditTarget.write_path(CustomAssets.REGISTRY), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, " ", false) + "\n")
	f.close()
	return true


## Takes an entry out of the registry (its files stay).
static func unregister(id: String) -> bool:
	var rp := EditTarget.read_path(CustomAssets.REGISTRY)
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(rp)) if FileAccess.file_exists(rp) else null
	if not d is Dictionary:
		return false
	d["assets"] = (d.get("assets", []) as Array).filter(func(x): return x is Dictionary and str(x.get("id", "")) != id)
	var f := FileAccess.open(EditTarget.write_path(CustomAssets.REGISTRY), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d, " ", false) + "\n")
	f.close()
	return true


static func _write(path: String, text: String) -> bool:
	var p := EditTarget.write_path(path)
	DirAccess.make_dir_recursive_absolute(p.get_base_dir())
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(text)
	f.close()
	return true
