extends Node
## Morpheas's Code pane following the selection (a node of Morpheas's, "CodeSync" - of(), made when the pane opens): an
## ECurve object or a layer selected in the viewport or the Layers tree selects, in the pane, the code that made it - the
## whole statement at the line its "src" names (ec_src.gd; the asset's own file preferred, else the innermost script
## outside the editor, opened in the pane). The selection's focus stays where it was (the viewport keeps its keys).
## While the pane shows, ec_src records (EC_SRC.on); a selection made before that (no "src") builds the asset again once.
## The other way too: the caret put on a function in the pane (its name where it's called or defined, its `func` line, its
## entry in the Structure) by you - the pane's editor focused - selects in the viewport every object made while that
## function ran (a frame of its "src" inside the function's lines).
## No class name: loaded by path.
##   load("res://scripts/editor/morpheas/morpheas_code_sync.gd").of(morpheas)

const SELF := "res://scripts/editor/morpheas/morpheas_code_sync.gd"
const EC_SRC := preload("res://scripts/world/ecurve/ec_src.gd")
const MECM_PATH := "res://scripts/editor/morpheas/morpheas_ecm.gd"
const EVERY := 0.15
const MAX_LINES := 60

var m: Control
var _t := 0.0
var _sig := ""
var _rebuilt := ""


## Morpheas `host`'s (made the first time).
static func of(host: Control) -> Node:
	var n := host.get_node_or_null("CodeSync")
	if n == null:
		n = (load(SELF) as GDScript).new()
		n.name = "CodeSync"
		host.add_child(n)
	n.m = host
	return n


func _process(delta: float) -> void:
	var pane := _pane()
	var showing := pane != null and pane.visible and m.is_visible_in_tree()
	EC_SRC.on = showing
	if not showing:
		_sig = ""
		set_meta("was_showing", false)
		return
	if not bool(get_meta("was_showing", false)):
		set_meta("was_showing", true)   # (just shown: objects built while it was closed don't know their code - built again)
		_rebuilt = ""
		if not m._want and m._task < 0 and _unrecorded():
			m.request_build(0.0)
	_t += delta
	if _t < EVERY:
		return
	_t = 0.0
	_reverse(pane)
	var pick := picked()
	var sig := str(pick.get("node").get_instance_id()) + "|" + str(pick.get("kind")) if pick.has("node") else ""
	if sig == _sig:
		return
	_sig = sig
	if sig != "":
		show_code(pick)


func _exit_tree() -> void:
	EC_SRC.on = false


func _pane() -> Control:
	return m.find_child("CodePane", true, false) as Control if m else null


## What's selected: {kind: "layer" | "object", node} - a layer row first in the Layers tree's selection, else the active
## object (the last picked). {} when nothing.
func picked() -> Dictionary:
	var lt := m.find_child("Layers", true, false)
	var tree: Tree = lt.get("tree") if lt and "tree" in lt else null
	if tree:
		var it := tree.get_next_selected(null)
		if it:
			var d: Variant = it.get_metadata(0)
			if d is Dictionary and str(d.get("kind", "")) == "layer" and is_instance_valid(d.get("node")):
				return {"kind": "layer", "node": d["node"]}
	var ed: Variant = m.model.ed if m.model else null
	if ed == null or not is_instance_valid(ed):
		return {}
	var sel: Array = ed.selected_parts()
	if sel.is_empty():
		return {}
	return {"kind": "object", "node": sel.back()}


## The "src" of a pick: an object's ECO's; a layer's own, else its parent layer's, else its first object's.
static func src_of(pick: Dictionary) -> Variant:
	var MECM: GDScript = load(MECM_PATH)
	var n: Node = pick.get("node")
	if n == null or not is_instance_valid(n):
		return null
	if pick.get("kind") == "object":
		return MECM.eco(n).get("src")
	var ln: Node = n
	while ln != null:
		var s: Variant = MECM.info(ln).get("src")
		if s is Array and not (s as Array).is_empty():
			return s
		ln = MECM.parent_layer(ln)
	for o in MECM.objects(n):
		var s2: Variant = MECM.eco(o).get("src")
		if s2 is Array:
			return s2
	return null


## The code of `pick` selected in the pane. Its [path, first line, last line], or [] (not known).
func show_code(pick: Dictionary) -> Array:
	var pane := _pane()
	var src := str(m.adapter.get("source", ""))
	var s: Variant = src_of(pick)
	if not s is Array:
		if _rebuilt != src and src != "":
			_rebuilt = src   # (built before the pane was open: once again, recording)
			_sig = ""
			m.request_build(0.0)
		return []
	var f := EC_SRC.pick(s, src)
	if f.is_empty() or (str(f[0]) != src and str(f[0]).begins_with("res://scripts/editor/")):
		for g: Array in s:   # (the asset's file isn't in it: the innermost script outside the editor)
			if not str(g[0]).begins_with("res://scripts/editor/"):
				f = g
				break
	if f.is_empty() or str(f[0]).begins_with("res://scripts/editor/") or not FileAccess.file_exists(str(f[0])):
		return []
	var path := str(f[0])
	if pane.current() != path:
		pane.open_file(path)
	var c: CodeEdit = pane.code.edit()
	if c == null:
		return []
	var a := clampi(int(f[1]) - 1, 0, c.get_line_count() - 1)
	var b := statement_end(c, a)
	c.unfold_line(a)
	c.deselect()
	c.select(a, c.get_line(a).length() - c.get_line(a).lstrip("\t ").length(), b, c.get_line(b).length())
	c.set_caret_line(b, false)
	c.set_caret_column(c.get_line(b).length(), false)
	c.set_line_as_center_visible(a)
	return [path, a + 1, b + 1]


## The last line of the statement starting at line `a` (its brackets closed; strings and comments skipped).
static func statement_end(c: TextEdit, a: int) -> int:
	var depth := 0
	var l := a
	while l < c.get_line_count() and l < a + MAX_LINES:
		var t := c.get_line(l)
		var q := ""
		var i := 0
		while i < t.length():
			var ch := t[i]
			if q != "":
				if ch == "\\":
					i += 1
				elif ch == q:
					q = ""
			elif ch == "\"" or ch == "'":
				q = ch
			elif ch == "#":
				break
			elif ch in "([{":
				depth += 1
			elif ch in ")]}":
				depth -= 1
			i += 1
		if depth <= 0:
			return l
		l += 1
	return a


# --- The other way: the code's function -> its objects ---------------------------------------------------------------

## The caret moved by you onto a function of the file in the pane: its objects selected in the viewport (once a place).
func _reverse(pane: Control) -> void:
	var c: CodeEdit = pane.code.edit() if pane.code else null
	if c == null or not c.has_focus():
		return
	var path := str(pane.current())
	var key := "%s|%d|%d" % [path, c.get_caret_line(), c.get_caret_column()]
	if key == str(get_meta("rev_key", "")):
		return
	set_meta("rev_key", key)
	var fn := function_at(c, c.get_caret_line(), c.get_caret_column())
	if fn.is_empty():
		return
	select_made_by(path, int(fn["from"]), int(fn["to"]))


## The function of file text `c` the caret at (line, col) names: the line a `func` line, else the word there a function
## defined in the file. {name, from, to} (1-based lines, its body included) or {}.
static func function_at(c: TextEdit, line: int, col: int) -> Dictionary:
	var re := RegEx.new()
	re.compile("^\\s*(?:static\\s+)?func\\s+([A-Za-z_]\\w*)")
	var m := re.search(c.get_line(line))
	var name := m.get_string(1) if m else ""
	if name == "":
		var t := c.get_line(line)
		var a := clampi(col, 0, t.length())
		var b := a
		while a > 0 and _ident(t[a - 1]):
			a -= 1
		while b < t.length() and _ident(t[b]):
			b += 1
		name = t.substr(a, b - a)
		if name == "" or not _ident(name[0]) or name[0] in "0123456789":
			return {}
	for i in c.get_line_count():
		var d := re.search(c.get_line(i))
		if d and d.get_string(1) == name:
			return {"name": name, "from": i + 1, "to": _body_end(c, i) + 1}
	return {}


static func _ident(ch: String) -> bool:
	return ch == "_" or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or (ch >= "0" and ch <= "9")


## The last line of the function defined at line `i` (0-based): before the next line indented as little as its `func`.
static func _body_end(c: TextEdit, i: int) -> int:
	var head := c.get_line(i)
	var ind := head.length() - head.lstrip("\t ").length()
	var last := i
	for l in range(i + 1, c.get_line_count()):
		var t := c.get_line(l)
		var st := t.strip_edges()
		if st == "":
			continue
		if t.length() - t.lstrip("\t ").length() <= ind and not st.begins_with("#"):
			break
		last = l
	return last


## Every object of the scene made while lines from..to of `path` ran selected in the viewport (the forward sync told
## it's yours, so it doesn't jump the code back). How many.
func select_made_by(path: String, from: int, to: int) -> int:
	var MECM: GDScript = load(MECM_PATH)
	var ed: Variant = m.model.ed if m.model else null
	if ed == null or not is_instance_valid(ed) or MECM.root_of(ed) == null:
		return 0
	var hits: Array = []
	for ln in MECM.tree_layers(MECM.root_of(ed)):
		for o in MECM.objects(ln):
			var s: Variant = MECM.eco(o).get("src")
			if not s is Array:
				continue
			for f: Array in s:
				if str(f[0]) == path and int(f[1]) >= from and int(f[1]) <= to:
					hits.append(o)
					break
	if hits.is_empty():
		return 0
	ed.select_parts(hits)
	var pick := picked()
	_sig = str(pick.get("node").get_instance_id()) + "|" + str(pick.get("kind")) if pick.has("node") else ""
	return hits.size()


## Whether the scene has ECurve objects with no "src" (built while the pane was closed).
func _unrecorded() -> bool:
	var MECM: GDScript = load(MECM_PATH)
	var ed: Variant = m.model.ed if m.model else null
	if ed == null or not is_instance_valid(ed) or MECM.root_of(ed) == null:
		return false
	for ln in MECM.tree_layers(MECM.root_of(ed)):
		for o in MECM.objects(ln):
			if MECM.eco(o).has("p") and not MECM.eco(o).has("src"):
				return true
	return false
