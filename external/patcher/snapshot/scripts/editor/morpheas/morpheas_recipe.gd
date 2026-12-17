class_name MorpheasRecipe
extends RefCounted
## Morpheas's recipes: the open asset's changes, kept beside its model (Recipes - the format 2 file,
## <model file>.recipe.json). Saving the model writes the recipe (saved), opening it reads it back (opened) and
## builds the generator it names again into the scene.

var m: Node                      # Morpheas


func _init(host: Node) -> void:
	m = host


func ed() -> Control:
	if m == null or not is_instance_valid(m) or m.model == null or not is_instance_valid(m.model.ed):
		return null   # (Morpheas or ECurves gone - being freed)
	return m.model.ed


## The whole recipe as Recipes writes it (format 2: what's changed on a ported look's objects - morpheas_ecm.gd recipe_of;
## {} - nothing to keep: not a ported look's scene, or nothing changed).
func full() -> Dictionary:
	var e := ed()
	var MECM: GDScript = load("res://scripts/editor/morpheas/morpheas_ecm.gd")
	var root: Node3D = MECM.root_of(e) if e else null
	if root == null or not root.has_meta(MECM.GEN_META):
		return {}
	var r: Dictionary = MECM.recipe_of(root)
	return {} if Recipes.is_empty(r) else r


## (ECurves saved the model to `file` - its own path `res_path`) The recipe written beside it (none: any old one removed).
func saved(_res_path: String, file: String) -> void:
	Recipes.write(file, full())


## (ECurves opened `res_path`) Its recipe read (format 2; an older one dropped - Recipes.read logs it) and kept for the
## look's next build (MorpheasModel.after_rebuild applies it); a generated asset's scene (its base's info in the file)
## has its generator picked again and rebuilt into it.
func opened(res_path: String) -> void:
	var e := ed()
	if e == null or e.model == null or res_path == "":
		return
	var f: String = e._read_source(res_path, res_path.get_file() + Recipes.SUFFIX)
	var r := Recipes.read(res_path, f.trim_suffix(Recipes.SUFFIX))
	if not r.is_empty() and not Recipes.is_empty(r):
		e.model.set_meta("ec_recipe_keep", r)
	var bi: Dictionary = m.model.base_info()
	if bi.is_empty() or str(bi.get("adapter", "")) == "":
		return
	var b := bi.duplicate(true)
	if b.get("params") is String:
		b["params"] = str_to_var(b["params"])
	b["kind"] = "code"
	m.open_recipe(b)
