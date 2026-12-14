extends RefCounted
## Morpheas's annotations - notes drawn in the view with the mouse, like a pen over the model (TODO 14): Annotate on
## (Ctrl+Shift+D, the right-click menu's View row), a left-drag draws a stroke, a right-drag erases the strokes it
## touches, Esc (or the key again) stops. A stroke lies on the plane facing the camera through the surface point it
## starts on (else the view's centre) - it stays put in 3D as the view turns; it's drawn on top of everything, in a
## colour of your choosing, a ribbon as wide on screen as when drawn. Kept in the model (the ECM root's "notes"; saved
## with it - ec_io), one undo step a stroke, an erase, a clear. Loaded by path (no class_name); state in metas.

const MECM := "res://scripts/editor/morpheas/morpheas_ecm.gd"
const COLOR := Color(0.25, 0.9, 1.0)
const WIDTH_PX := 3.0
const STEP_PX := 3.0   # (a point added each this many pixels the mouse moves)
const ERASE_PX := 10.0


static func is_on(ed: Node) -> bool:
	return ed != null and bool(ed.get_meta("annotate_on", false))


static func set_on(ed: Node, on: bool) -> void:
	ed.set_meta("annotate_on", on)
	ed.remove_meta("ann_draw")
	ed.remove_meta("ann_erase")
	ed.remove_meta("ann_erase_at")
	if ed.has_method("_say"):
		ed.call("_say", "Annotate: left-drag draws, right-drag erases (Esc stops)." if on else "Annotate off.")
	var v: Variant = ed.get("view")
	if v is CanvasItem:
		(v as CanvasItem).queue_redraw()


static func toggle(ed: Node) -> void:
	set_on(ed, not is_on(ed))


static func color_of(ed: Node) -> Color:
	return ed.get_meta("ann_color", COLOR) if ed != null else COLOR


# --- The strokes: [{pts: PackedVector3Array, n: Vector3, w: float, c: html}] ---------------------------------------------

## Where the strokes live: the ECM root's own record (saved with the model), else the editor (a generated asset: not saved).
static func strokes(ed: Node) -> Array:
	var r: Node3D = load(MECM).root_of(ed)
	if r != null:
		return ((r.get_meta(load(MECM).ROOT_META, {}) as Dictionary).get("notes", []) as Array).duplicate(true)
	return (ed.get_meta("ann_loose", []) as Array).duplicate(true)


static func put(ed: Node, list: Array) -> void:
	var r: Node3D = load(MECM).root_of(ed)
	if r != null:
		var own: Dictionary = (r.get_meta(load(MECM).ROOT_META, {}) as Dictionary).duplicate(true)
		if list.is_empty():
			own.erase("notes")
		else:
			own["notes"] = list.duplicate(true)
		r.set_meta(load(MECM).ROOT_META, own)
	else:
		ed.set_meta("ann_loose", list.duplicate(true))
	ed.set_meta("ann_sig", -1)   # (drawn again)


## `list` set as one undo step named `title`.
static func change(ed: Node, title: String, list: Array) -> void:
	var was := strokes(ed)
	put(ed, list)
	if ed.has_method("_push"):
		ed.call("_push", title, func(): put(ed, was), func(): put(ed, list))


static func clear(ed: Node) -> void:
	if strokes(ed).is_empty():
		return
	change(ed, "Clear annotations", [])
	if ed.has_method("_say"):
		ed.call("_say", "Annotations cleared.")


# --- The mouse ---------------------------------------------------------------------------------------------------------

## A view event while annotating: true when it was the pen's (left: draw; right: erase). The wheel and the rest go on.
static func view_input(ed: Node, e: InputEvent) -> bool:
	if not is_on(ed):
		return false
	var view: Node = ed.get("view")
	var mb := e as InputEventMouseButton
	if mb and mb.button_index == MOUSE_BUTTON_LEFT:
		if mb.pressed:
			var first: Vector3 = ed.call("_zoom_point", mb.position) if ed.has_method("_zoom_point") else view.call("on_view_plane", mb.position, view.get("target"))
			var cam: Camera3D = view.get("cam")
			var n := cam.global_basis.z
			first += n * _px_size(view, first) * 2.0   # (a hair towards the camera: never inside the surface)
			ed.set_meta("ann_draw", {"pts": PackedVector3Array([first]), "n": n, "w": WIDTH_PX * _px_size(view, first),
				"c": color_of(ed).to_html(false), "last": mb.position})
		elif ed.has_meta("ann_draw"):
			var d: Dictionary = ed.get_meta("ann_draw")
			ed.remove_meta("ann_draw")
			var pts: PackedVector3Array = d["pts"]
			if pts.size() == 1:
				pts.append(pts[0] + (view.get("cam") as Camera3D).global_basis.x * float(d["w"]))   # (a click: a dot)
			d.erase("last")
			d["pts"] = pts
			var list := strokes(ed)
			list.append(d)
			change(ed, "Annotate", list)
		ed.set_meta("ann_sig", -1)
		return true
	if mb and mb.button_index == MOUSE_BUTTON_RIGHT:
		if mb.pressed:
			ed.set_meta("ann_erase", strokes(ed))
			ed.set_meta("ann_erase_at", mb.position)
			_erase_at(ed, mb.position, mb.position)
		elif ed.has_meta("ann_erase"):
			var was: Array = ed.get_meta("ann_erase")
			ed.remove_meta("ann_erase")
			ed.remove_meta("ann_erase_at")
			var now := strokes(ed)
			if now.size() != was.size():
				put(ed, was)
				change(ed, "Erase annotations", now)
		return true
	var mm := e as InputEventMouseMotion
	if mm:
		if ed.has_meta("ann_draw"):
			var d: Dictionary = ed.get_meta("ann_draw")
			if (mm.position - (d["last"] as Vector2)).length() >= STEP_PX:
				var pts: PackedVector3Array = d["pts"]
				var p: Variant = view.call("on_plane", mm.position, pts[0], d["n"])
				if p != null:
					pts.append(p)
					d["pts"] = pts
					d["last"] = mm.position
					ed.set_meta("ann_draw", d)
					ed.set_meta("ann_sig", -1)
			return true
		if ed.has_meta("ann_erase"):
			_erase_at(ed, ed.get_meta("ann_erase_at", mm.position), mm.position)
			ed.set_meta("ann_erase_at", mm.position)
			return true
	return false


## The strokes passing within ERASE_PX of the mouse's path from `from` to `at` on screen dropped (not yet an undo step:
## the right-drag's end makes one).
static func _erase_at(ed: Node, from: Vector2, at: Vector2) -> void:
	var view: Node = ed.get("view")
	var list := strokes(ed)
	var keep: Array = []
	for s in list:
		if not _near(view, s["pts"], from, at):
			keep.append(s)
	if keep.size() != list.size():
		put(ed, keep)


static func _near(view: Node, pts: PackedVector3Array, from: Vector2, at: Vector2) -> bool:
	var prev := Vector2.INF
	for p in pts:
		if bool(view.call("behind", p)):
			prev = Vector2.INF
			continue
		var q: Vector2 = view.call("project", p)
		if Geometry2D.get_closest_point_to_segment(q, from, at).distance_to(q) <= ERASE_PX:
			return true
		if prev != Vector2.INF:
			var cp := Geometry2D.get_closest_points_between_segments(from, at, prev, q)
			if cp[0].distance_to(cp[1]) <= ERASE_PX:
				return true
		prev = q
	return false


## The world size of a screen pixel at `p`.
static func _px_size(view: Node, p: Vector3) -> float:
	var cam: Camera3D = view.get("cam")
	var sv: SubViewport = view.get("sv")
	var h := float(maxi(sv.size.y, 1)) if sv else 600.0
	if cam.projection == Camera3D.PROJECTION_ORTHOGONAL:
		return cam.size / h
	var depth := maxf((p - cam.global_position).dot(-cam.global_basis.z), cam.near)
	return 2.0 * depth * tan(deg_to_rad(cam.fov) * 0.5) / h


# --- Drawing -----------------------------------------------------------------------------------------------------------

## The strokes' mesh made again when they've changed (called each frame by the editor: cheap when nothing has).
static func update(ed: Node) -> void:
	if ed == null or not is_instance_valid(ed) or ed.get("view") == null:
		return
	var sv: Node = (ed.get("view") as Object).get("sv")
	if sv == null:
		return
	var list := strokes(ed)
	if ed.has_meta("ann_draw"):
		list.append(ed.get_meta("ann_draw"))
	var mi := sv.get_node_or_null("Annotations") as MeshInstance3D
	if list.is_empty():
		if mi:
			mi.queue_free()
		ed.set_meta("ann_sig", 0)
		return
	var sig := hash(list) ^ (1 if mi != null else 0)
	if mi != null and int(ed.get_meta("ann_sig", 0)) == sig:
		return
	ed.set_meta("ann_sig", sig)
	if mi == null:
		mi = MeshInstance3D.new()
		mi.name = "Annotations"
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.vertex_color_use_as_albedo = true
		m.no_depth_test = true
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		m.render_priority = 10
		mi.material_override = m
		sv.add_child(mi)
	mi.mesh = ribbons(list)


## The strokes as ribbons of triangles in their planes (each as wide as it was drawn), vertex-coloured; null: none.
static func ribbons(list: Array) -> ArrayMesh:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	for s in list:
		var pts: PackedVector3Array = s["pts"]
		if pts.size() < 2:
			continue
		var n: Vector3 = s["n"]
		var hw := float(s["w"]) * 0.5
		var col := Color.html(str(s["c"]))
		for i in pts.size() - 1:
			var a := pts[i]
			var b := pts[i + 1]
			var side := n.cross(b - a).normalized() * hw
			if side == Vector3.ZERO:
				continue
			v.append_array([a - side, a + side, b + side, a - side, b + side, b - side])
			for k in 6:
				c.append(col)
		for p in pts:   # (round joints: a small square at each point, turned 45° - no gaps at the bends)
			var u := n.cross(Vector3.UP if absf(n.y) < 0.9 else Vector3.RIGHT).normalized() * hw
			var w := n.cross(u).normalized() * hw
			v.append_array([p + u, p + w, p - u, p + u, p - u, p - w])
			for k in 6:
				c.append(col)
	if v.is_empty():
		return null
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = v
	arr[Mesh.ARRAY_COLOR] = c
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m


# --- The colour --------------------------------------------------------------------------------------------------------

## A colour picker for the next strokes (and the ones already drawn when "Recolour all" is pressed).
static func pick_color(ed: Control) -> void:
	var pop := PopupPanel.new()
	pop.name = "AnnotationColour"
	var box := VBoxContainer.new()
	pop.add_child(box)
	var lab := Label.new()
	lab.text = "Annotation colour"
	lab.add_theme_font_size_override("font_size", 16)
	box.add_child(lab)
	var cp := ColorPicker.new()
	cp.name = "Picker"
	cp.color = color_of(ed)
	cp.edit_alpha = false
	cp.tooltip_text = "The colour the next annotation strokes are drawn in."
	cp.add_theme_font_size_override("font_size", 14)
	box.add_child(cp)
	var all := Button.new()
	all.text = "Recolour all"
	all.tooltip_text = "Every annotation stroke already drawn in this colour too (one undo step)."
	all.add_theme_font_size_override("font_size", 14)
	box.add_child(all)
	cp.color_changed.connect(func(col: Color): ed.set_meta("ann_color", col))
	all.pressed.connect(func():
		var list := strokes(ed)
		for s in list:
			s["c"] = color_of(ed).to_html(false)
		change(ed, "Recolour annotations", list)
		pop.hide())
	pop.popup_hide.connect(pop.queue_free)
	ed.add_child(pop)
	pop.popup(Rect2i(Vector2i(ed.get_global_mouse_position()), Vector2i.ZERO))
