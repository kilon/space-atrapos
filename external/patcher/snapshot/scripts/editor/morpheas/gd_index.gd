class_name GdIndex
extends RefCounted
## Morpheas's map of the project's scripts, for completion and go-to-definition:
## every res://scripts/**.gd read (on a worker - build()) into its class_name,
## base, and members - funcs (with their signatures), vars, consts, signals, enums,
## inner classes with their own - each with its line. One file is read again as
## it's edited (scan()). Plain text, regular expressions: fast, and it never runs
## the code.
##   var idx := GdIndex.new(); idx.build()            # (a worker)
##   idx.classes["CosmosTown"]  -> "res://scripts/world/life/cosmos_town.gd"
##   idx.members(path)          -> [{name, kind, line, sig, static, cls}]

const ROOTS := ["res://scripts"]
const KEYWORDS := ["if", "elif", "else", "for", "while", "match", "when", "break", "continue", "pass", "return", "class", "class_name",
	"extends", "is", "in", "as", "self", "super", "signal", "func", "static", "const", "enum", "var", "breakpoint", "preload", "await",
	"yield", "assert", "void", "not", "and", "or", "true", "false", "null", "PI", "TAU", "INF", "NAN", "load", "get_node"]
const TYPES := ["bool", "int", "float", "String", "StringName", "NodePath", "Vector2", "Vector2i", "Vector3", "Vector3i", "Vector4", "Vector4i",
	"Rect2", "Rect2i", "Transform2D", "Transform3D", "Basis", "Quaternion", "Plane", "AABB", "Projection", "Color", "RID", "Callable", "Signal",
	"Dictionary", "Array", "PackedByteArray", "PackedInt32Array", "PackedInt64Array", "PackedFloat32Array", "PackedFloat64Array",
	"PackedStringArray", "PackedVector2Array", "PackedVector3Array", "PackedVector4Array", "PackedColorArray", "Variant"]
## @GlobalScope's and GDScript's own functions (completion; they have no class to look in).
const GLOBAL_FUNCS := ["abs", "absf", "absi", "acos", "asin", "atan", "atan2", "ceil", "ceilf", "ceili", "clamp", "clampf", "clampi", "cos", "deg_to_rad",
	"exp", "floor", "floorf", "floori", "fmod", "fposmod", "hash", "instance_from_id", "inverse_lerp", "is_equal_approx", "is_instance_valid",
	"is_zero_approx", "lerp", "lerpf", "lerp_angle", "log", "max", "maxf", "maxi", "min", "minf", "mini", "move_toward", "posmod", "pow",
	"print", "print_rich", "printerr", "prints", "push_error", "push_warning", "rad_to_deg", "randf", "randf_range", "randfn", "randi",
	"randi_range", "range", "remap", "round", "roundf", "roundi", "seed", "sign", "signf", "signi", "sin", "smoothstep", "snapped", "snappedf",
	"sqrt", "str", "str_to_var", "tan", "type_string", "typeof", "var_to_str", "weakref", "wrap", "wrapf", "wrapi", "len", "char", "type_exists",
	"get_stack", "inst_to_dict", "dict_to_inst", "is_instance_of", "print_debug", "print_stack", "convert", "Color8"]

## class_name -> its file.
var classes := {}
## file -> [{name, kind (func/var/const/signal/enum/class), line, sig, static, cls ("" the file's own, else its inner class)}]
var files := {}
## file -> its base (`extends ...`: a class name or a path).
var bases := {}
var _lock := Mutex.new()

static var _re_member: RegEx
static var _re_class: RegEx


static func _res() -> void:
	if _re_member != null:
		return
	_re_member = RegEx.create_from_string("^(\\t*)(static\\s+)?(func|var|const|signal|enum|class)\\s+([A-Za-z_]\\w*)(.*)$")
	_re_class = RegEx.create_from_string("^class_name\\s+([A-Za-z_]\\w*)")


## Every script of the project read (a worker: a few hundred files, a fraction of a second).
func build() -> void:
	for r in ROOTS:
		_walk(r)


func _walk(dir: String) -> void:
	var d := DirAccess.open(dir)
	if d == null:
		return
	for f in d.get_files():
		if f.ends_with(".gd"):
			var p := dir.path_join(f)
			scan(p, FileAccess.get_file_as_string(p))
	for sub in d.get_directories():
		if not sub.begins_with("."):
			_walk(dir.path_join(sub))


## One file (its text as it is now - an edited one's, unsaved).
func scan(path: String, src: String) -> void:
	_res()
	var out: Array = []
	var own := ""
	var base := ""
	var cls_stack: Array = []   # [indent, name]
	var lines := src.split("\n")
	for i in lines.size():
		var l: String = lines[i]
		if l.begins_with("class_name "):
			var m := _re_class.search(l)
			if m:
				own = m.get_string(1)
			continue
		if l.begins_with("extends "):
			base = l.trim_prefix("extends ").strip_edges()
			continue
		var mm := _re_member.search(l)
		if mm == null:
			continue
		var ind := mm.get_string(1).length()
		while not cls_stack.is_empty() and int(cls_stack[-1][0]) >= ind:
			cls_stack.pop_back()
		if not cls_stack.is_empty() and ind != int(cls_stack[-1][0]) + 1:
			continue   # (inside a function: a local)
		if cls_stack.is_empty() and ind != 0:
			continue
		var kind := mm.get_string(3)
		var name := mm.get_string(4)
		var rest := mm.get_string(5)
		var cls: String = cls_stack[-1][1] if not cls_stack.is_empty() else ""
		var sig := ""
		if kind == "func":
			sig = rest.split(":")[0] if not rest.contains("->") else rest.substr(0, rest.rfind(":"))
		elif kind in ["var", "const"]:
			sig = rest.strip_edges().left(60)
		out.append({"name": name, "kind": kind, "line": i + 1, "sig": sig.strip_edges(), "static": mm.get_string(2) != "", "cls": cls})
		if kind == "class":
			cls_stack.append([ind, name])
	_lock.lock()
	files[path] = out
	bases[path] = base
	if own != "":
		classes[own] = path
	_lock.unlock()


## A file's members (of its inner class `cls`; "" its own).
func members(path: String, cls := "") -> Array:
	_lock.lock()
	var all: Array = files.get(path, [])
	_lock.unlock()
	return all.filter(func(m): return str(m["cls"]) == cls)


func path_of(cls_name: String) -> String:
	_lock.lock()
	var p: String = classes.get(cls_name, "")
	_lock.unlock()
	return p


func class_names() -> Array:
	_lock.lock()
	var k := classes.keys()
	_lock.unlock()
	return k


## Where `name` is defined, seen from file `from` (its own members, its bases', a class_name,
## `Class.member`, `Class.Inner.member`): [path, line] or [].
func definition(from: String, word: String) -> Array:
	var parts := word.split(".")
	if parts.size() == 1:
		var own := _member_in(from, "", word)
		if not own.is_empty():
			return own
		var p := path_of(word)
		if p != "":
			return [p, _class_line(p)]
		return []
	# X.y / X.Inner.y: X a class_name (or the file's inner class)
	var path := path_of(parts[0])
	var cls := ""
	var i := 1
	if path == "":
		path = from
		cls = parts[0]
		if _member_in(from, "", cls).is_empty():
			return []
	while i < parts.size() - 1:
		cls = parts[i]
		i += 1
	var hit := _member_in(path, cls, parts[parts.size() - 1])
	if not hit.is_empty():
		return hit
	if parts.size() == 2:
		var inner := _member_in(path, "", parts[1])
		if not inner.is_empty():
			return inner
	return [path, _class_line(path)] if cls == "" else []


func _member_in(path: String, cls: String, name: String) -> Array:
	for m in members(path, cls):
		if str(m["name"]) == name:
			return [path, int(m["line"])]
	# its base (a class_name): inherited members
	_lock.lock()
	var b: String = bases.get(path, "")
	_lock.unlock()
	if cls == "" and b != "":
		var bp := path_of(b) if not b.begins_with("\"") else b.trim_prefix("\"").trim_suffix("\"")
		if bp != "" and bp != path:
			return _member_in(bp, "", name)
	return []


func _class_line(path: String) -> int:
	var src := FileAccess.get_file_as_string(path)
	var i := 1
	for l in src.split("\n"):
		if l.begins_with("class_name "):
			return i
		i += 1
	return 1
