extends RefCounted
## Object view (the right-click menu's row - Blender's per-object "Display as"): how each ECurve object is drawn in the
## viewport, whatever the view's own shading - its ECO's "display": "" rendered (its materials; the default), "solid"
## (a plain white copy, under the same lights), "wire" (only its quad lines, seen through; its "wire_color" when it has
## one, the selected ones amber). Editor only: the game draws every object rendered. The object itself stays where it
## is (picked, selected, edited as ever) - only its surface is masked (morpheas_ecm.gd apply_mask).
## Each frame, cheap: rebuilt only when what it draws changed (a signature). No class name (live reload):
## `load("res://scripts/editor/mesh/object_display.gd").update(ed)`.

const MECM_PATH := "res://scripts/editor/morpheas/morpheas_ecm.gd"
const MODES := ["rendered", "solid", "wire"]
const WIRE := Color(0.9, 0.92, 1.0)
const WIRE_SELECTED := Color(1.0, 0.62, 0.2)


## A plain part's (made by code - no ECO) view: {display, wire_color} on it, the editor's only (never saved).
const PLAIN := "obj_display"


## What an object's view is read from: its ECO, or a plain part's own meta.
static func _rec(n: Node) -> Variant:
	if n == null or not is_instance_valid(n):
		return {}
	return n.get_meta("eco") if n.has_meta("eco") else n.get_meta(PLAIN, {})


## An object's display ("rendered" / "solid" / "wire").
static func mode_of(n: Node) -> String:
	var o: Variant = _rec(n)
	var d := str((o as Dictionary).get("display", "")) if o is Dictionary else ""
	return d if d in MODES else "rendered"


## Its wire colour (the default when it has none).
static func wire_color_of(n: Node) -> Color:
	var o: Variant = _rec(n)
	var c: Variant = (o as Dictionary).get("wire_color") if o is Dictionary else null
	if c is Color:
		return c
	if c is String and Color.html_is_valid(c):
		return Color.html(c)
	return WIRE


static func update(ed: Node) -> void:
	if ed == null or not is_instance_valid(ed) or ed.get("view") == null or ed.get("model") == null:
		return
	var view: Node = ed.get("view")
	var sv: Node = view.get("sv")
	if sv == null:
		return
	var holder := sv.get_node_or_null("ObjectDisplay") as Node3D
	var parts: Array = ed.call("parts") if ed.has_method("parts") else []
	var sel: Array = ed.call("selected_parts") if ed.has_method("selected_parts") else []
	var shown: Array = []   # [part, mode]
	var sig_parts: Array = []
	for p in parts:
		if not (p is MeshInstance3D) or not (p.has_meta("eco") or p.has_meta(PLAIN)):
			continue
		var m := mode_of(p)
		var was := str(p.get_meta("ec_display", ""))
		var want := "" if m == "rendered" else m
		if was != want:
			if want == "":
				p.remove_meta("ec_display")
			else:
				p.set_meta("ec_display", want)
			load(MECM_PATH).apply_mask(p)
		if want != "" and (p as Node3D).is_visible_in_tree() and (p as MeshInstance3D).mesh != null:
			shown.append([p, want])
			sig_parts.append([p.get_instance_id(), want, (p as MeshInstance3D).mesh.get_instance_id(), (p as Node3D).global_transform,
				wire_color_of(p), p in sel, (p as MeshInstance3D).material_overlay])
	if shown.is_empty():
		if holder:
			holder.queue_free()
			holder.name = "ObjectDisplayGone"
			view.call("request")
		return
	var sig := hash(sig_parts)
	if holder and int(holder.get_meta("sig", 0)) == sig:
		return
	if holder == null:
		holder = Node3D.new()
		holder.name = "ObjectDisplay"
		sv.add_child(holder)
	holder.set_meta("sig", sig)
	# solid: a white copy each (sharing the mesh; the selection's outline kept)
	var mat: StandardMaterial3D = holder.get_meta("mat") if holder.has_meta("mat") else null
	if mat == null:
		mat = StandardMaterial3D.new()
		mat.albedo_color = Color(0.78, 0.78, 0.8)
		mat.roughness = 0.65
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		holder.set_meta("mat", mat)
	var keep := {"Wire": true}
	var pts := PackedVector3Array()
	var idx := PackedInt32Array()
	var col := PackedColorArray()
	for it in shown:
		var p: MeshInstance3D = it[0]
		if it[1] == "solid":
			var k := "s%d" % p.get_instance_id()
			keep[k] = true
			var c := holder.get_node_or_null(k) as MeshInstance3D
			if c == null:
				c = MeshInstance3D.new()
				c.name = k
				c.material_override = mat
				holder.add_child(c)
			c.layers = p.layers
			c.mesh = p.mesh
			c.global_transform = p.global_transform
			c.material_overlay = p.material_overlay
		elif ed.has_method("_part_wire"):
			var n0 := pts.size()
			var r: Array = ed.call("_part_wire", p, pts, idx)
			pts = r[0]
			idx = r[1]
			var tint := WIRE_SELECTED if p in sel else wire_color_of(p)
			for i in pts.size() - n0:
				col.append(tint)
	for c in holder.get_children():
		if not keep.has(str(c.name)):
			c.queue_free()
	var w := holder.get_node_or_null("Wire") as MeshInstance3D
	if w == null:
		w = view.call("_overlay", Color(1, 1, 1, 0.95), 0.0, true, 2)
		w.name = "Wire"
		w.get_parent().remove_child(w)
		holder.add_child(w)
	view.call("_surface", w.mesh as ArrayMesh, Mesh.PRIMITIVE_LINES, pts, idx, col)
	w.visible = not idx.is_empty()
	view.call("request")
