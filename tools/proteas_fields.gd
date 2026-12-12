extends SceneTree
## Makes data/proteas_fields.json: the member names Proteas reads as fields when written as unary messages (`ship velocity`
## is `ship.velocity`; any other `a b` is the call `a.b()`). A name is a field when the game's code reads it as one more
## often than it calls it, or it's an engine property / signal / a built-in type's member the code never calls.
##   godot --headless --path . -s tools/proteas_fields.gd
## Run it only on purpose: .cpc files compile by this table (a name moving sides changes what they mean).

const BUILTIN_MEMBERS := ["x", "y", "z", "w", "r", "g", "b", "a", "h", "s", "v", "r8", "g8", "b8", "a8", "ok_hsl_h",
	"ok_hsl_s", "ok_hsl_l", "position", "size", "end", "origin", "basis", "normal", "d", "x_axis", "y_axis", "z_axis",
	"w_axis"]


func _init() -> void:
	var field := {}
	var call := {}
	var files: Array = []
	_files("res://scripts", files)
	var re := RegEx.create_from_string("\\.([a-z_][a-zA-Z0-9_]*)(\\s*\\()?")
	for f in files:
		var src := FileAccess.get_file_as_string(f)
		for line in src.split("\n"):
			var t := line.strip_edges()
			if t.begins_with("#"):
				continue
			for m in re.search_all(line):
				var n := m.get_string(1)
				if m.get_string(2) != "":
					call[n] = int(call.get(n, 0)) + 1
				else:
					field[n] = int(field.get(n, 0)) + 1
	var out := {}
	for n in field:
		if int(field[n]) > int(call.get(n, 0)):
			out[n] = true
	var engine := {}
	for c in ClassDB.get_class_list():
		for p: Dictionary in ClassDB.class_get_property_list(c, true):
			engine[str(p["name"])] = true
		for s: Dictionary in ClassDB.class_get_signal_list(c, true):
			engine[str(s["name"])] = true
	for n in BUILTIN_MEMBERS:
		engine[n] = true
	for n in engine:
		var s := str(n)
		if s.is_valid_identifier() and not call.has(s) and s[0] == s[0].to_lower():
			out[s] = true
	var names := out.keys()
	names.sort()
	var fh := FileAccess.open("res://data/proteas_fields.json", FileAccess.WRITE)
	fh.store_string(JSON.stringify(names, "\t"))
	fh.close()
	print("proteas_fields: %d names" % names.size())
	quit()


func _files(d: String, out: Array) -> void:
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".gd"):
			out.append(d.path_join(f))
	for s in DirAccess.get_directories_at(d):
		_files(d.path_join(s), out)
