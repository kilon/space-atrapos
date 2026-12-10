class_name CustomAssets
extends RefCounted
## Assets of your own, made in Morpheas (Talos > Morpheas): each a generator script
## in scripts/world/assets/ (a mod's: its files laid out the same way) keeping one
## contract -
##   const PARAMS := {"height": [3.0, 0.5, 12.0], "tint": Color(...), "kind": ["a", ["a", "b"]]}
##       # its knobs: name -> [default, min, max] / a colour / a bool / [default, [options]]
##   static func build(seed: int, params: Dictionary) -> Dictionary
##       # called on a worker: plain data, never nodes -
##       # {"surfaces": [{"arrays": <mesh arrays>, "material": "stone"}], "size": 6.0}
##       # - or {"model": <ECM>, "size": 6.0} (ECurve objects - design §3.2: meshed by ec_mesher, model_surfaces)
## - and listed in data/assets.json ({"assets": [{id, label, category, script, about}]}),
## so the game knows them: list() / info(), built (make() on a worker, node() makes the
## meshes on the main thread) and placed - spawn(id, parent, transform), or the hook
## spawn_near(tree, id): one in front of you (your ship in space, you on foot on a
## planet), built in the background, removed with clear(). Materials by name (MATERIALS):
## plain PBR from the vertex colours, or an empire's ship / station / town look.
##   live.py run 'CustomAssets.spawn_near(tree, "waystone")'

const MMC := preload("res://scripts/world/models/mm_compat.gd")   # (MultiMeshes with custom data in the web's renderer: white colours too)
const REGISTRY := "res://data/assets.json"
const DIR := "res://scripts/world/assets/"
const GROUP := "custom_assets"
## The materials a surface can ask for ("hull:athens" - an empire's).
const MATERIALS := ["plain", "stone", "metal", "glow", "glass", "hull:<empire>", "station:<empire>", "town:<empire>"]

static var _mats := {}


## Every asset listed: [{id, label, category, script, about}] (the registry as `path` has it);
## `recipes`: the recipe assets and generator layers too ({id, label, recipe, layer_for}).
static func list(path := REGISTRY, recipes := false) -> Array:
	if not FileAccess.file_exists(path):
		return []
	var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if not d is Dictionary or not d.get("assets") is Array:
		return []
	var out: Array = []
	for a in d["assets"]:
		if a is Dictionary and str(a.get("id", "")) != "" and (str(a.get("script", "")) != "" or (recipes and str(a.get("recipe", "")) != "")):
			out.append(a)
	return out


static func info(id: String, path := REGISTRY) -> Dictionary:
	for a in list(path, true):
		if str(a["id"]) == id:
			return a
	return {}


## Its knobs (PARAMS) with their defaults: name -> value.
static func defaults(s: Script) -> Dictionary:
	var out := {}
	var p: Variant = s.get_script_constant_map().get("PARAMS", {}) if s else {}
	if p is Dictionary:
		for k in p:
			var v: Variant = p[k]
			out[k] = v[0] if v is Array and not v.is_empty() else v
	return out


## (Any thread) Built: {"surfaces": [{arrays, material, format}], "size"} - or {"error": why}.
static func make(s: Script, seed: int, params := {}) -> Dictionary:
	if s == null or not s.has_method("build") and not _has_static(s, "build"):
		return {"error": "no build(seed, params)"}
	var p := defaults(s)
	p.merge(params, true)
	var r: Variant = s.call("build", seed, p)
	if r is Array:
		r = {"surfaces": [{"arrays": r}]}
	if not r is Dictionary:
		return {"error": "build() returned %s, not {surfaces: [...]}" % type_string(typeof(r))}
	if r.has("error"):
		return {"error": str(r["error"])}
	if r.get("node") is Node3D:
		return {"node": r["node"], "surfaces": [], "size": float(r.get("size", 0.0))}
	if r.get("model") is Dictionary and (r.get("surfaces", []) as Array).is_empty():
		r["surfaces"] = model_surfaces(r["model"], r)   # (the look contract, design §3.2: an ECM, meshed here on the worker)
	var out: Array = []
	for sf in r.get("surfaces", []):
		if sf is Dictionary and sf.get("mesh") is Mesh:
			out.append(sf)
		elif sf is Dictionary and sf.get("arrays") is Array and (sf["arrays"] as Array).size() == Mesh.ARRAY_MAX \
				and sf["arrays"][Mesh.ARRAY_VERTEX] is PackedVector3Array and not (sf["arrays"][Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
			out.append(sf)
	if out.is_empty():
		return {"error": "no surfaces: build() must return {\"surfaces\": [{\"arrays\": ...}]}"}
	var made := {"surfaces": out, "size": float(r.get("size", 0.0))}
	if r.get("joints") is Array:
		made["joints"] = r["joints"]   # (built in its parts: where they meet - AssetParts)
	if r.get("model") is Dictionary:
		made["model"] = r["model"]   # (its ECurve objects: Morpheas's layers)
	return made


## (Any thread) An ECM's surfaces (design §3.2 - a build() returning {"model": ECM}): its static layers merged into one
## surface a family, each moving layer its own placed by its xf ("part": the layer's part) - ec_mesher's arrays
## (CUSTOM0 the material number: the ECurve material - ec_materials.palette_mat(r.palette or the empire, "hull" or
## "glass"), unless r.material names one).
static func model_surfaces(ecm: Dictionary, r := {}) -> Array:
	var M: GDScript = load("res://scripts/world/ecurve/ec_mesher.gd")
	var res: Dictionary = M.call("mesh_model", ecm, {"lods": false})
	var pal := str(r.get("palette", str(r.get("empire", "minoa"))))
	var mat_of := func(family: String) -> Variant:
		if r.has("material"):
			return r["material"]
		return func() -> Material: return load("res://scripts/world/ecurve/ec_materials.gd").call("palette_mat", pal, "glass" if family == "glass" else "hull")
	var out: Array = []
	for sf: Dictionary in (res.get("merged", {}) as Dictionary).get("surfaces", []):
		out.append({"arrays": sf["arrays"], "format": int(sf.get("format", M.get("FORMAT"))), "material": mat_of.call(str(sf.get("family", "opaque")))})
	for L: Dictionary in res.get("layers", []):
		if str(L.get("part", "")) == "":
			continue
		for sf: Dictionary in L.get("surfaces", []):
			out.append({"arrays": sf["arrays"], "format": int(sf.get("format", M.get("FORMAT"))), "material": mat_of.call(str(sf.get("family", "opaque"))),
				"xform": L.get("xf", Transform3D.IDENTITY), "part": str(L["part"])})
	return out


static func _has_static(s: Script, m: String) -> bool:
	for f in s.get_script_method_list():
		if str(f["name"]) == m:
			return true
	return false


## (Main thread) The meshes of what make() built, under one node.
static func node(made: Dictionary) -> Node3D:
	var root := Node3D.new()
	root.name = "CustomAsset"
	if made.get("node") is Node3D:
		root.add_child(made["node"])
	for sf: Dictionary in made.get("surfaces", []):
		var m: Mesh = sf.get("mesh")
		if m == null:
			var am := ArrayMesh.new()
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, sf["arrays"], [], {}, int(sf.get("format", 0)))
			m = am
		var mi := MeshInstance3D.new()
		mi.mesh = m
		var mt: Variant = sf.get("material", "plain")
		mi.material_override = (mt as Callable).call() if mt is Callable else (mt if mt is Material else material(str(mt)))
		if sf.get("xform") is Transform3D:   # (placed: a part of a recipe's build)
			mi.transform = sf["xform"]
		if sf.has("custom"):   # (a shader that reads its instance's data: one instance of it)
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.use_custom_data = true
			MMC.prep(mm)
			mm.mesh = m
			mm.instance_count = 1
			mm.set_instance_transform(0, mi.transform * Transform3D(Basis.IDENTITY.scaled(Vector3.ONE * float(sf.get("scale", 1.0))), Vector3.ZERO))
			mm.set_instance_custom_data(0, sf["custom"])
			MMC.white(mm)
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.material_override = mi.material_override
			mi.free()
			root.add_child(mmi)
			continue
		if float(sf.get("scale", 1.0)) != 1.0:
			mi.scale *= float(sf.get("scale", 1.0))
		root.add_child(mi)
	return root


## A material by name (MATERIALS).
static func material(key: String) -> Material:
	var k := key.split(":")
	var emp := k[1] if k.size() > 1 else "minoa"
	match k[0]:
		"hull", "station", "inside":
			return EmpireKit.mat(k[0], emp)
		"town":
			return CosmosTown.material(emp)
		"glass":
			return EmpireKit.glass()
		"flora":   # (a plant's shaders: "flora:leaf" its leaf cards, "flora:plain" the rest)
			if not _mats.has(key):
				var sm := ShaderMaterial.new()
				sm.shader = load("res://shaders/world/leaf_flora.gdshader" if emp == "leaf" else "res://shaders/world/flora.gdshader")
				sm.set_shader_parameter("lod_detail", 1.0)
				_mats[key] = sm
			return _mats[key]
	if _mats.has(k[0]):
		return _mats[k[0]]
	var m := StandardMaterial3D.new()
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	match k[0]:
		"stone":
			m.roughness = 0.92
		"metal":
			m.metallic = 0.85
			m.roughness = 0.32
		"glow":
			m.emission_enabled = true
			m.emission = Color(1.0, 0.6, 0.25)
			m.emission_energy_multiplier = 2.0
			m.roughness = 0.5
		_:
			m.roughness = 0.7
	_mats[k[0]] = m
	return m


## The plain materials (CosmosWarm draws each once at the title).
static func plain_materials() -> Array:
	return ["plain", "stone", "metal", "glow"].map(func(n): return material(n))


## Asset `id` placed under `parent` at `xf`, built in the background (its node at once; its
## meshes when the build's done). null: no such asset (or its script doesn't load).
static func spawn(id: String, parent: Node, xf := Transform3D.IDENTITY, seed := 0, params := {}) -> Node3D:
	var a := info(id)
	if a.is_empty():
		return null
	var h := Holder.new()
	h.name = "Asset_" + id
	h.transform = xf
	h.add_to_group(GROUP)
	if str(a.get("recipe", "")) != "":   # (a recipe asset: built from its recipe - seed 0, the recipe's own)
		parent.add_child(h)
		h.begin_recipe(str(a["recipe"]), seed if seed != 0 else -1)
		return h
	if not ResourceLoader.exists(str(a.get("script", ""))):
		h.free()
		return null
	var s: Script = load(str(a["script"]))
	if s == null:
		h.free()
		return null
	parent.add_child(h)
	h.begin(s, seed, params, id)
	return h


## The hook: asset `id` in front of you in the running game - your ship's nose in
## space, a few steps ahead of you on foot (upright on the ground). null if no game.
static func spawn_near(tree: SceneTree, id: String, seed := 0, params := {}) -> Node3D:
	var cosmos: Node = null
	for c in [tree.current_scene] + tree.root.get_children():
		if c != null and c.has_method("focus") and c.get("world") is Node3D:
			cosmos = c
			break
	if cosmos == null:
		return null
	var f: Node3D = cosmos.call("focus")
	if f == null:
		return null
	var b := f.global_basis.orthonormalized()
	var on_foot: bool = cosmos.get("walker") != null and f == cosmos.get("walker")
	var at := f.global_position - b.z * (6.0 if on_foot else 60.0)
	if on_foot:
		at -= b.y * 0.9   # (down to the feet)
	var w: Node3D = cosmos.get("world")
	return spawn(id, w, Transform3D(b, w.to_local(at)), seed, params)


## Every spawned asset removed.
static func clear(tree: SceneTree) -> void:
	for n in tree.get_nodes_in_group(GROUP):
		n.queue_free()


## A spawned asset: its build on a worker, its meshes added when done (waited for if it goes first).
class Holder:
	extends Node3D
	var _task := -1
	var _out := {}

	func begin(s: Script, seed: int, params: Dictionary, id := "") -> void:
		var out := _out
		var work := func():
			out.merge(CustomAssets.make(s, seed, params))
			if id != "" and out.get("surfaces") is Array and Recipes.has_layers("asset:" + id):
				out["surfaces"] = Recipes.apply("asset:" + id, out["surfaces"], seed)   # (generator layers on your asset)
		_task = WorkerThreadPool.add_task(work, false, "custom asset")
		set_process(true)

	## A recipe asset: its model's recipe built (Recipes.build: the generator's code again, then the steps).
	func begin_recipe(model: String, seed: int) -> void:
		var out := _out
		_task = WorkerThreadPool.add_task(func(): out.merge(Recipes.build(model, seed)), false, "recipe asset")
		set_process(true)

	func _process(_d: float) -> void:
		if _task < 0 or not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		set_process(false)
		if _out.has("error"):
			push_warning("custom asset %s: %s" % [name, _out["error"]])
			return
		add_child(CustomAssets.node(_out))

	func _exit_tree() -> void:
		if _task >= 0:
			WorkerThreadPool.wait_for_task_completion(_task)
			_task = -1
