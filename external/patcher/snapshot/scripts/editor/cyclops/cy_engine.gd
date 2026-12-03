class_name CyEngine
## Cyclops's engine reference: what every engine class, method and global function is, in a sentence -
## data/cyclops/engine_docs.json, distilled from the class reference of the Godot the game runs on by
## tools/cyclops_docs.py (run it again after upgrading Godot: tests/test_cyclops.gd says when). CyGlossary's
## hand-made words come first; this answers for everything else, so new code is explained too.
## Read once, on first use, from any thread (lessons are made on workers).

const FILE := "res://data/cyclops/engine_docs.json"
## Where a method is looked for when the object's type isn't known (a name alone): the classes most code calls
## on, first - then any class that has it.
const USUAL := ["Object", "Node", "CanvasItem", "Control", "Node3D", "Node2D", "String", "StringName", "Array",
	"Dictionary", "PackedStringArray", "PackedVector3Array", "Vector2", "Vector3", "Vector2i", "Color", "Rect2",
	"Transform3D", "Basis", "Quaternion", "AABB", "Plane", "Image", "Texture2D", "Mesh", "ArrayMesh", "SurfaceTool",
	"MeshInstance3D", "GeometryInstance3D", "Material", "ShaderMaterial", "FileAccess", "DirAccess", "Input", "OS",
	"Engine", "Time", "ResourceLoader", "SceneTree", "Viewport", "Window", "Font", "TextEdit", "CodeEdit", "Tree",
	"TreeItem", "ItemList", "OptionButton", "PopupMenu", "Skeleton3D", "Animation", "Tween", "RandomNumberGenerator",
	"Callable", "Signal", "WorkerThreadPool", "Mutex", "RenderingServer", "DisplayServer", "Geometry2D", "Geometry3D"]

static var _data := {}
static var _owner := {}   # method -> the class its words come from (a name alone)
static var _lock := Mutex.new()


static func data() -> Dictionary:
	_lock.lock()
	if _data.is_empty():
		var d = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
		_data = d if d is Dictionary else {"version": "", "classes": {}, "inherits": {}, "methods": {}, "globals": {}}
		var order: Array = USUAL.duplicate()
		var rest: Array = (_data["methods"] as Dictionary).keys()
		rest.sort()
		order.append_array(rest)
		for c in order:
			for m in (_data["methods"] as Dictionary).get(c, {}):
				if not _owner.has(m):
					_owner[m] = c
	_lock.unlock()
	return _data


## The version of Godot the reference is for ("4.7.2").
static func version() -> String:
	return str(data().get("version", ""))


## A global function's words (@GlobalScope, @GDScript): "" if it has none.
static func func_about(nm: String) -> String:
	return str((data()["globals"] as Dictionary).get(nm, ""))


## A class's words (an engine class or a built-in type): "" if it has none.
static func class_about(nm: String) -> String:
	return str((data()["classes"] as Dictionary).get(nm, ""))


## A method's words: [what it does, the class it's of] - looked up on `cls` and its bases when the type is
## known, else on the classes most code calls on; [] if no engine class has it.
static func method_about(m: String, cls := "") -> Array:
	var d := data()
	var ms: Dictionary = d["methods"]
	var c := cls
	while c != "":
		if (ms.get(c, {}) as Dictionary).has(m):
			return [str(ms[c][m]), c]
		c = str((d["inherits"] as Dictionary).get(c, ""))
	if cls != "" and (d["classes"] as Dictionary).has(cls):
		return []   # (an engine class that hasn't it: not one of its - the game's own, likely)
	if _owner.has(m):
		return [str(ms[_owner[m]][m]), str(_owner[m])]
	return []
