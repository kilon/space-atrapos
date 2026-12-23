extends RefCounted
## The exit: what the scripts keep in static variables - meshes, materials, textures, skins - let go while the renderer is
## still there (Settings._exit_tree, last). Left to the engine, they were freed after it: "RenderingServer::get_singleton()
## is null", then a crash as the game closed (2026-12-23). Every script loaded is looked at, so a new static needs no entry.
## No class name: preload it.

const VARIABLE := 4096   # (PROPERTY_USAGE_SCRIPT_VARIABLE: a script's own statics, in its property list)


static func let_go() -> int:
	var n := 0
	var seen := {}
	var dirs := ["res://scripts"]
	while not dirs.is_empty():
		var d: String = dirs.pop_back()
		for f in ResourceLoader.list_directory(d):   # (an export's too: the scripts by their own names)
			if f.ends_with("/"):
				dirs.append(d + "/" + f.trim_suffix("/"))
			elif f.ends_with(".gd") and ResourceLoader.has_cached(d + "/" + f):
				var s: Variant = load(d + "/" + f)
				if s is GDScript:
					n += _of(s, seen)
	return n


## `s`'s statics, and its inner classes'.
static func _of(s: GDScript, seen: Dictionary) -> int:
	if seen.has(s):
		return 0
	seen[s] = true
	var n := 0
	for p in s.get_property_list():
		if int(p.usage) & VARIABLE == 0:
			continue
		var v: Variant = s.get(p.name)
		match typeof(v):
			TYPE_OBJECT:
				if v is RefCounted:
					s.set(p.name, null)
					n += 1
			TYPE_ARRAY, TYPE_DICTIONARY:
				if not v.is_empty():
					var e: Variant = v.duplicate()   # (empty, of its own type; the old one's left as it is: another may hold it)
					e.clear()
					s.set(p.name, e)
					n += 1
			TYPE_CALLABLE:
				s.set(p.name, Callable())
	var inner := s.get_script_constant_map()
	for k in inner:
		if inner[k] is GDScript and (inner[k] as GDScript).resource_path == "":
			n += _of(inner[k], seen)
	return n
