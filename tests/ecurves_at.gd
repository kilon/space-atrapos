extends RefCounted
## ECurves - Morpheas's modelling (MorpheasModel) - opened for a test: Morpheas made on modelling (no generator
## built), added to the tree, its MeshEditor returned. Freeing that frees Morpheas too.
##   const ECurvesAt := preload("res://tests/ecurves_at.gd")
##   var ed: Control = ECurvesAt.open(tree)

const SCENE := "res://scenes/editor/morpheas.tscn"


static func open(tree: SceneTree, embedded := false) -> Control:
	var m: Control = load(SCENE).instantiate()
	m.set("start_on", "model")
	m.set("embedded", embedded)
	tree.root.add_child(m)
	return m.get("model").ed
