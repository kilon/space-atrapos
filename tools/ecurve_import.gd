@tool
extends EditorScenePostImport
## (The importer - a model's .import: import_script/path) Each part's mesh keeps its surface's arrays on it (meta
## "arrays" - ECurveKit.arrays_of reads them on any thread): a game that merges a model's parts into one mesh (the
## space monsters, the deposits, the loot pouch's levels) does it on a worker, never asking the renderer for them.
## Set on art/models/monsters/*, deposits/*, loot/*.


func _post_import(scene: Node) -> Object:
	for mi: MeshInstance3D in scene.find_children("*", "MeshInstance3D", true, false):
		var m := mi.mesh as ArrayMesh
		if m and m.get_surface_count() > 0:
			m.set_meta("arrays", m.surface_get_arrays(0))
	return scene
