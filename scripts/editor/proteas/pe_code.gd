extends MorpheasCode
## Proteas's source editor: Morpheas's code editor (tabs, GDScript colours, line numbers, folding, the current line,
## breakpoints, find / replace, completion of the engine's classes and the project's scripts, Ctrl+click and F12 to a
## definition) with Proteas's own Code Insight on top: `Game.` completes the Game API (pt_game.gd), a name whose
## type is known completes its class's members, and the call the caret is in shows its parameters (a hint over the
## line). .cpc files are coloured and completed as the GDScript they are. No class_name (load by path).

const GAME := "res://scripts/proteas/pt_game.gd"


## [name, kind] of what `chain` has - Game's functions for `Game`, else Morpheas's look-up (classes, typed locals).
func members_of(path: String, text: String, chain: String, line: int) -> Array:
	if chain == "Game":
		var out: Array = []
		for m in game_api():
			out.append([m["name"], "func"])
		return out
	return super.members_of(path, text, chain, line)


## The Game API: [{name, args: [names]}...] (its public static functions, in the file's order).
static func game_api() -> Array:
	var s: GDScript = load(GAME)
	var out: Array = []
	for m: Dictionary in s.get_script_method_list():
		var n := str(m["name"])
		if n.begins_with("_") or out.any(func(x): return x["name"] == n):
			continue
		out.append({"name": n, "args": (m["args"] as Array).map(func(a): return str(a["name"]))})
	return out


func _make_edit(path: String) -> CodeEdit:
	var c := super._make_edit(path)
	c.caret_changed.connect(func(): _hint(c, path))
	return c


## The parameters of the call the caret is in (Game's, the engine's, this file's and the project's functions) - a
## hint over the line; none outside a call.
func _hint(c: CodeEdit, path: String) -> void:
	var sig := call_at(c.get_line(c.get_caret_line()), c.get_caret_column(), path, c.text, c.get_caret_line())
	c.set_code_hint(sig)
	c.set_code_hint_draw_below(true)


## The signature of the function whose call is open at `col` of `line` ("" none): "name(a, b)".
func call_at(line: String, col: int, path: String, text: String, at_line: int) -> String:
	var depth := 0
	var i := mini(col, line.length()) - 1
	while i >= 0:
		var ch := line[i]
		if ch == ")":
			depth += 1
		elif ch == "(":
			if depth == 0:
				break
			depth -= 1
		i -= 1
	if i <= 0:
		return ""
	var e := i
	var s := e
	while s > 0 and (line[s - 1] == "_" or line[s - 1].is_valid_identifier() or line[s - 1].is_valid_int()):
		s -= 1
	var fname := line.substr(s, e - s)
	if fname == "":
		return ""
	var chain := MorpheasCode._chain_before(line, e)
	return signature_of(fname, chain, path, text, at_line)


func signature_of(fname: String, chain: String, path: String, text: String, at_line: int) -> String:
	if chain == "Game":
		for m in game_api():
			if m["name"] == fname:
				return "%s(%s)" % [fname, ", ".join(m["args"])]
		return ""
	var t := _type_of(text, chain, at_line) if chain != "" else ""
	var cls := t if t != "" else chain
	if cls != "" and ClassDB.class_exists(cls) and ClassDB.class_has_method(cls, fname):
		for m: Dictionary in ClassDB.class_get_method_list(cls):
			if m["name"] == fname:
				return "%s(%s)" % [fname, ", ".join((m["args"] as Array).map(func(a): return "%s: %s" % [a["name"], type_string(int(a["type"]))]))]
	var where := path if chain == "" else (index.path_of(cls) if index and cls != "" else "")
	if index and where != "":
		for m in index.members(where):
			if m["kind"] == "func" and m["name"] == fname:
				return fname + str(m["sig"])
	if chain == "":
		var tmp := GdIndex.new()
		tmp.scan(path, text)
		for m in tmp.members(path):
			if m["kind"] == "func" and m["name"] == fname:
				return fname + str(m["sig"])
	return ""
