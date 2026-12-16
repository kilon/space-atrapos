extends RefCounted
## Auto-completion for the console's Proteas tab (TODO Proteas 4): what can follow the text before the caret.
##   options(before) -> {prefix, items: [[name, kind]...]}   kind: "func", "var", "class", "keyword"
## After `Game.`: Game's functions and objects; after `Game.Player.` (any chain of Game's objects): that class's
## members (the IDE's Code Insight - editor/proteas/pe_code.gd); after a workspace variable (`var p = ...` from an earlier
## line) or an engine singleton / class: its members, read off the live value; with no dot: the workspace's variables,
## Game, the engine's classes and singletons, the language's words. No class_name (load by path).

const PE := "res://scripts/editor/proteas/pe_code.gd"
const RUN := "res://scripts/proteas/pt_run.gd"
const MOST := 80
const WORDS := ["var", "const", "func", "if", "elif", "else", "for", "while", "match", "return", "pass", "break",
	"continue", "await", "and", "or", "not", "in", "is", "as", "true", "false", "null", "self", "super", "load",
	"preload", "print", "range", "len", "str", "int", "float", "bool", "Vector2", "Vector3", "Color", "Array",
	"Dictionary", "Transform3D", "Basis", "Quaternion", "PackedVector3Array", "PackedFloat32Array", "INF", "PI", "TAU"]
const SINGLETONS := ["Galaxy", "Settings", "SaveGame", "Keybinds", "LiveLink", "Fleets", "People", "Sfx", "Music",
	"Input", "Engine", "OS", "Time", "ProjectSettings", "ResourceLoader", "ClassDB", "RenderingServer", "DisplayServer"]


static func options(before: String) -> Dictionary:
	var re := RegEx.create_from_string("((?:[A-Za-z_][A-Za-z_0-9]*\\.)*)([A-Za-z_][A-Za-z_0-9]*)?$")
	var m := re.search(before)
	var chain := ""
	var prefix := ""
	if m:
		chain = m.get_string(1).trim_suffix(".")
		prefix = m.get_string(2)
	# (inside a string or after a non-name: nothing)
	if before.count("\"") % 2 == 1:
		return {"prefix": prefix, "items": []}
	var all := members(chain)
	var low := prefix.to_lower()
	var items: Array = all.filter(func(it): return low == "" or str(it[0]).to_lower().begins_with(low))
	items.sort_custom(func(a, b): return _rank(a, prefix) < _rank(b, prefix) or _rank(a, prefix) == _rank(b, prefix) and str(a[0]).naturalnocasecmp_to(str(b[0])) < 0)
	return {"prefix": prefix, "items": items.slice(0, MOST)}


## Which come first ("ga": Game before Galaxy): the case typed, then Game, then your workspace's variables, the rest.
static func _rank(it: Array, prefix: String) -> int:
	var n := str(it[0])
	var r := 0 if prefix != "" and n.begins_with(prefix) else 10
	if n == "Game":
		return r
	return r + (1 if it[1] == "var" else 2)


## [name, kind] of what can follow `chain` + "." ("" chain: what can start a name).
static func members(chain: String) -> Array:
	var PC: GDScript = load(PE)
	if chain == "":
		var out: Array = [["Game", "class"]]
		for k in (load(RUN) as GDScript).get("env").keys():
			out.append([str(k), "var"])
		for k: String in (load(RUN) as GDScript).call("shortcuts"):   # (Game's names without Game.: credits(), Hull)
			out.append([k, "func" if (load(RUN) as GDScript).call("shortcuts")[k][1] else "var"])
		for s in SINGLETONS:
			out.append([s, "class"])
		for w in WORDS:
			out.append([w, "keyword"])
		return out
	if chain == "Game":
		var out: Array = []
		for f in PC.game_api():
			out.append([f["name"], "func"])
		for k in (load("res://scripts/proteas/pt_game.gd") as GDScript).get_script_constant_map().get("OBJECTS", {}):
			out.append([k, "var"])
		return out
	if chain.begins_with("Game."):
		var cls: String = PC.api_class(chain)
		return PC.api_members(cls) if cls != "" else []
	var parts := chain.split(".")
	var env: Dictionary = (load(RUN) as GDScript).get("env")
	var v: Variant = null
	if env.has(parts[0]):
		v = env[parts[0]]
	elif parts[0] in SINGLETONS and Engine.has_singleton(parts[0]):
		v = Engine.get_singleton(parts[0])
	elif parts[0] in SINGLETONS and Engine.get_main_loop() is SceneTree and (Engine.get_main_loop() as SceneTree).root.has_node(parts[0]):
		v = (Engine.get_main_loop() as SceneTree).root.get_node(parts[0])
	elif parts.size() == 1 and ClassDB.class_exists(parts[0]):
		return _class_members(parts[0], true)
	else:
		return []
	for i in range(1, parts.size()):
		if not v is Object or not (parts[i] in v):
			return []
		v = (v as Object).get(parts[i])
	return of_value(v)


## [name, kind] of a value's members: an API object's documented ones, a script's, its engine class's.
static func of_value(v: Variant) -> Array:
	if not v is Object or v == null:
		return []
	var o := v as Object
	var out: Array = []
	var s: Script = o.get_script()
	if s is GDScript and (s as GDScript).get_script_constant_map().has("HELP") and str((s as GDScript).resource_path).begins_with("res://scripts/proteas/api/"):
		var cls := (s as GDScript).resource_path.get_file().get_basename()
		return (load(PE) as GDScript).api_members(cls)
	if s:
		for m: Dictionary in s.get_script_method_list():
			if not str(m["name"]).begins_with("_"):
				out.append([str(m["name"]), "func"])
		for p: Dictionary in s.get_script_property_list():
			if not str(p["name"]).begins_with("_") and int(p["usage"]) & PROPERTY_USAGE_SCRIPT_VARIABLE:
				out.append([str(p["name"]), "var"])
	out.append_array(_class_members(o.get_class(), false))
	var seen := {}
	return out.filter(func(it):
		if seen.has(it[0]):
			return false
		seen[it[0]] = true
		return true)


static func _class_members(cls: String, statics_too: bool) -> Array:
	var out: Array = []
	for m: Dictionary in ClassDB.class_get_method_list(cls):
		if not str(m["name"]).begins_with("_"):
			out.append([str(m["name"]), "func"])
	for p: Dictionary in ClassDB.class_get_property_list(cls):
		if not int(p["usage"]) & (PROPERTY_USAGE_CATEGORY | PROPERTY_USAGE_GROUP | PROPERTY_USAGE_SUBGROUP) and not str(p["name"]).begins_with("_") and not str(p["name"]).contains("/"):
			out.append([str(p["name"]), "var"])
	if statics_too:
		for c in ClassDB.class_get_integer_constant_list(cls, true):
			out.append([str(c), "var"])
	return out
