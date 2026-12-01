class_name MorpheasModel
extends RefCounted
## Morpheas's modelling: ECurves (the MeshEditor and its chain, hosted - `host` set) is a part of Morpheas.
## Its viewport is Morpheas's one viewport: what a generator builds is shown in it (MorpheasView, laid over
## it) as the open scene's **base** - a collection of plain mesh parts (meta "morpheas_part"), the
## generator's own materials, shaders and vertex data on them - beside whatever you model there (the
## **layer**: ECurve solids, edges, meshes you add). A rebuild replaces just the base. Its toolbar is that
## panel's row, its browser Morpheas's Assets panel (with the generators as a tab of their own, Code), its
## side panel a tab of the Tools panel (with the inspector, under the browser), its file actions in Morpheas's header. Undo,
## saving, variants and the tools are ECurves' own.
##
## The base and the layer (for a recipe of steps - a generated base, then edits - to build on):
##   base_root()      the scene's base collection (meta "morpheas_base": generator, label, source, seed,
##                    empire, knobs) - null: none
##   base_parts()     its parts (MeshInstance3Ds, meta "morpheas_part"); layer_parts(): everything else
##   is_base(n)       a node the generator made
##   layer_info()     the scene's own record of what was done to the base, put back on each rebuild (part
##                    paths from the collection): {"taken": [moved into the layer - hidden], "hidden": [...],
##                    "moved": {path: the move on top of the generator's place}, "materials": {path: ...}}
##   take_into_layer(ps, solids) base parts copied into the layer (whole - their materials and data - or,
##                    `solids`, as ECurve solids: lossy), the parts hidden ("taken"); a boolean or an edit
##                    of a base part's geometry does this first, so the change is yours and stays
##   make_editable(ps) take_into_layer(ps, true) - the toolbar's Make editable solids
##   generate_into()  the generator's build added to the open model (its base from now on)
##   base_changed     emitted when a build's base is in (the new collection)
##
##   var mm := MorpheasModel.new()
##   mm.make(morpheas, viewport_box)       # the MeshEditor built in the viewport panel (in the tree)
##   mm.take_toolbar(row)                  # its pieces placed in Morpheas's panels

const MeshEditorScript := preload("res://scripts/editor/mesh_editor.gd")
## Generators' categories' icons in the browser (the rest: Morpheas's own).
const CAT_ICONS := {"Ships": "ships", "Stations": "stations", "Monsters": "enemy", "Towns": "buildings", "Roads": "terrain",
	"Flora": "terrain", "Fauna": "zoo", "Characters": "characters", "Rocks": "asteroid", "Interiors": "building", "Planets": "planets",
	"Underwater": "planets", "Building": "wall", "Space": "suns", "Effects": "effects", "Items": "ui_cargo", "Minerals": "asteroid",
	"Textures": "paint", "Custom": "morpheas"}
## The most triangles the base parts made editable solids in one go may have (more: refused - each solid's
## conversion is a worker's minutes).
const CONVERT_MAX_TRIS := 400000
const BASE_META := "morpheas_base"
const PART_META := "morpheas_part"
const LAYER_META := "morpheas_layer"

signal base_changed(root: Node3D)

var m: Node                      # Morpheas
var ed: Control                  # the MeshEditor (ECurves)
## What's in focus: "code" (the generator - its code, the inspector) or "model" (modelling - ECurves'
## panel; the code and the dock closed). One viewport either way.
var stage := "code"
var gen_list: ItemList
var gen_search: LineEdit
var gen_cats: OptionButton
var gen_cat := "all"
var _quiet_note: Label           # (ECurves' notes while the build is shown: not over Morpheas's)
## The panels closed by modelling (the code, the debugger's dock) - not by you: opened again for a generator.
var _folded := {}
var _keep := {}                  # (a rebuild's) the base parts' state to put back: {hidden: [paths]}


## The MeshEditor made, hosted, in `into` (a container already in the tree: it builds there, once).
func make(host: Node, into: Container) -> Control:
	m = host
	ed = MeshEditorScript.new()
	ed.name = "ECurves"
	ed.embedded = true
	ed.host = host
	ed.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ed.size_flags_vertical = Control.SIZE_EXPAND_FILL
	ed.custom_minimum_size = Vector2(260, 200)
	ed.visible = true   # (the one viewport)
	# (ECurves freed on its own - a test done with it: Morpheas goes with it, nothing left running)
	ed.tree_exiting.connect(func():
		if ed.is_queued_for_deletion() and is_instance_valid(m) and not m.is_queued_for_deletion():
			m.queue_free())
	into.add_child(ed)
	_quiet_note = Label.new()
	_quiet_note.name = "ECurvesNote"
	_quiet_note.visible = false
	ed.add_child(_quiet_note)
	ed._note = _quiet_note
	return ed


## ECurves' header actions (new, import, save, save as, variants, undo, redo) moved into `into` (Morpheas's
## header): its header from then on.
func take_header(into: HBoxContainer) -> void:
	var h: HBoxContainer = ed._header
	if h == null or h == into:
		return
	for c in h.get_children():
		if c is Label:
			continue   # (its title and note: Morpheas's own)
		if c is Button and (c as Button).icon == EditorIcons.get_icon("docs"):
			continue   # (one docs button: Morpheas's - it opens the modelling chapter while modelling)
		h.remove_child(c)
		into.add_child(c)
		if c is Button and not c is OptionButton:
			EditorIcons.compact(c as Button, 2)
			(c as Button).custom_minimum_size = Vector2(28, 28)
		elif c is OptionButton:
			EditorIcons.compact(c as Button, 6)
			(c as Control).custom_minimum_size = Vector2(120, 28)
	h.queue_free()
	ed._header = into


## A piece of ECurves (its browser, its side panel) out of its screen, for a Morpheas panel.
static func detach(n: Control) -> Control:
	if n.get_parent():
		n.get_parent().remove_child(n)
	n.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	n.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return n


## ECurves' toolbar into `row` (the viewport panel's row), made compact: one row of small icons.
func take_toolbar(row: Container) -> void:
	var tb: HFlowContainer = ed._toolbar
	if tb.get_parent() != row:
		tb.get_parent().remove_child(tb)
		row.add_child(tb)
	tb.name = "ECurvesTools"
	tb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tb.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	tb.add_theme_constant_override("h_separation", 4)
	tb.add_theme_constant_override("v_separation", 4)
	for c in tb.get_children():
		if c is OptionButton:
			EditorIcons.compact(c as Button, 6)
			(c as Control).custom_minimum_size.y = 28
		elif c is Button:
			EditorIcons.compact(c as Button, 2)
			(c as Control).custom_minimum_size = Vector2(28, 28)
		elif c is SpinBox:
			EditorIcons.compact_field(c)
			(c as Control).custom_minimum_size.x = 64


# --- The browser: the generators' tab ------------------------------------------------------------

## The generators as a tab of ECurves' browser (Code): a search, their categories in a drop-down (as the
## models' are), the list - in ECurves' icons or details view. Double-click one: its code opens, it builds.
func build_gen_tab() -> void:
	var box := VBoxContainer.new()
	box.name = "Generators"
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	box.set_meta("list_view", true)   # (ECurves' icons / details buttons show for it too)
	gen_search = LineEdit.new()
	gen_search.name = "FindGenerator"
	gen_search.placeholder_text = "Find a generator..."
	gen_search.add_theme_font_size_override("font_size", 14)
	EditorIcons.compact_field(gen_search)
	gen_search.tooltip_text = EditorIcons.tip("Find a generator", "", "Narrows the list to the generators whose name, category or file has these words.")
	gen_search.text_changed.connect(func(_t): fill_gens())
	box.add_child(gen_search)
	gen_cats = EditorIcons.cat_drop("GenCats", EditorIcons.tip("Category", "", "Shows every generator, or one category's."), func(c):
		gen_cat = c
		fill_gens())
	box.add_child(gen_cats)
	gen_list = ItemList.new()
	gen_list.name = "GeneratorList"
	gen_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gen_list.focus_mode = Control.FOCUS_NONE
	gen_list.add_theme_font_size_override("font_size", 14)
	gen_list.tooltip_text = ""   # (each generator its own)
	gen_list.set_meta("tip_on_tab", "code")
	gen_list.item_activated.connect(func(i): m.select(str(gen_list.get_item_metadata(i))))
	box.add_child(gen_list)
	ed.add_left_tab("code", "morpheas", "Code", "The game's procedural generators - ships, stations, monsters, towns, plants, animals, rocks,\nplanets - by category, and your own assets (Custom). Double-click one: its code opens on the\nright, the viewport shows what it builds.", box, 1)
	list_view(str(ed.list_view))


## The generators' list as ECurves' models list is: "icons" (big icons, the name under) or "details".
func list_view(v: String) -> void:
	if gen_list == null:
		return
	if v == "icons":
		gen_list.icon_mode = ItemList.ICON_MODE_TOP
		gen_list.max_columns = 0
		gen_list.fixed_icon_size = Vector2i(40, 40)
		gen_list.fixed_column_width = 84
		gen_list.same_column_width = true
	else:
		gen_list.icon_mode = ItemList.ICON_MODE_LEFT
		gen_list.max_columns = 1
		gen_list.fixed_icon_size = Vector2i(20, 20)
		gen_list.fixed_column_width = 0
		gen_list.same_column_width = false
	fill_gens()


func fill_gens() -> void:
	if gen_list == null:
		return
	_gen_cats_bar()
	gen_list.clear()
	var words := gen_search.text.to_lower().split(" ", false)
	var icons := str(ed.list_view) == "icons"
	for a in m.adapters:
		var c := str(a["category"])
		if gen_cat != "all" and c != gen_cat:
			continue
		var hay := ("%s %s %s" % [a["label"], c, a["source"]]).to_lower()
		var ok := true
		for w in words:
			if not hay.contains(w):
				ok = false
		if not ok:
			continue
		var label := str(a["label"])
		var i := gen_list.add_item(label if icons else "%s  ·  %s" % [label, c], EditorIcons.get_icon(str(CAT_ICONS.get(c, "morpheas"))))
		gen_list.set_item_metadata(i, str(a["id"]))
		gen_list.set_item_tooltip(i, EditorIcons.tip(label, "double-click", "%s\n%s - %s" % [a.get("about", ""), c, a["source"]]))
		if a.get("custom", false):
			gen_list.set_item_custom_fg_color(i, Color(0.55, 1.0, 0.6))   # (yours)
		if str(a["id"]) == str(m.adapter.get("id", "")):
			gen_list.select(i)


## The categories' drop-down over the generators (All, then each with its count).
func _gen_cats_bar() -> void:
	var counts := {}
	var order := []
	for a in m.adapters:
		var c := str(a["category"])
		if not counts.has(c):
			order.append(c)
		counts[c] = int(counts.get(c, 0)) + 1
	if not gen_cat in order:
		gen_cat = "all"
	var items: Array = [["all", "All %d" % m.adapters.size(), false, "Every generator."]]
	for c in order:
		items.append([c, "%s %d" % [c, int(counts[c])], false, "The %s generators." % str(c).to_lower()])
	EditorIcons.fill_drop(gen_cats, items, gen_cat)


# --- The focus ---------------------------------------------------------------------------------

## "code" - the generator (its code, the inspector, Morpheas's note) or "model" - modelling (ECurves'
## panel and note; the code and the dock closed, back for the generator unless you closed them).
## The viewport is ECurves' either way.
func set_stage(s: String) -> void:
	if ed == null:
		return
	stage = s
	var model := s == "model"
	ed._note = m._note if model else _quiet_note
	var tabs := m.find_child("ToolTabs", true, false) as TabContainer
	if tabs:
		tabs.current_tab = 0 if model else 1
	var P: MorpheasPanels = m.panels
	for id in ["code", "dock"]:
		if not P.panels.has(id):
			continue
		if model and P.state(id) == "normal" and P.maxed == "":
			P.close(id)
			_folded[id] = true
		elif not model and _folded.get(id, false):
			if P.state(id) == "closed":
				P.open(id)
			_folded.erase(id)
	shown_tools()
	if model:
		ed._say("%s - ECurves." % (ed.path.get_file() if ed.path != "" else "A new model"))
	else:
		m._say("")


## The generator's controls shown while the scene is its (its seed, empire, knobs, bones); "Add the
## generator" while it isn't.
func shown_tools() -> void:
	var gen := scene_is_gen()
	for n in ["Seed", "Reroll", "Empire", "ParamsButton", "MakeEditable"]:   # (Bones: always - a model's rig too)
		var c: Control = m.find_child(n, true, false)
		if c and c.visible != (gen and (n != "Empire" or c.get_meta("has_empires", true))):
			c.visible = gen and (n != "Empire" or c.get_meta("has_empires", true))
	var add: Control = m.find_child("GenerateInto", true, false)
	if add:
		add.visible = not gen and not m.adapter.is_empty()


## A model opened from the browser (double-click) or asked for (F6, the Mod Editor): modelling in focus.
func open_model(res_path: String) -> void:
	set_stage("model")
	if res_path != "":
		ed.open(res_path)


# --- The base: the generator's build in the scene ----------------------------------------------

## A node the generator made.
static func is_base(n: Node) -> bool:
	return n != null and is_instance_valid(n) and n.has_meta(PART_META)


## The open scene's base collection (null: none).
func base_root() -> Node3D:
	if ed == null or ed.model == null:
		return null
	for c in ed.model.get_children():
		if c is Node3D and c.has_meta(BASE_META) and not c.is_queued_for_deletion():
			return c
	return null


## The base's info: {adapter, label, source, seed, emp, params} ({} - no base).
func base_info() -> Dictionary:
	var r := base_root()
	return r.get_meta(BASE_META, {}) if r else {}


## The base's parts (ECurves' parts the generator made).
func base_parts() -> Array:
	return ed.parts().filter(func(p): return is_base(p)) if ed else []


## The layer: ECurves' parts that aren't the generator's.
func layer_parts() -> Array:
	return ed.parts().filter(func(p): return not is_base(p)) if ed else []


## The scene's record of what was done to its base, kept across rebuilds: {taken: [...], hidden: [...]}
## (paths of base parts from the collection).
func layer_info() -> Dictionary:
	if ed == null or ed.model == null:
		return {}
	if not ed.model.has_meta(LAYER_META):
		ed.model.set_meta(LAYER_META, {"taken": [], "hidden": [], "moved": {}, "materials": {}, "keys": {}})
	var li: Dictionary = ed.model.get_meta(LAYER_META)
	_keep_curve_edits(li)
	return li


# --- A generator's ECurve solids (ECurveKit), live ---------------------------------------------

## The build's ECurve solids made live in ECurves: each part's curves added to its scene (ids of its own, each
## tagged "gen": "<part>/<curve>" - its points as the generator drew them in "orig"; a revolve's axis a line of its
## own), its recipe as ECurves keeps a solid's (curve_solid) - drag their edges as your own objects'. The build
## made your edits already (ECurveKit.part, from the asset's edits).
func link_ecurves() -> void:
	var ct = ed.curve_tools if ed else null
	if ct == null:
		return
	_drop_gen_curves(ct)
	for p in base_parts():
		if not (p is MeshInstance3D) or not p.has_meta(ECurveKit.META):
			continue
		var rec: Dictionary = p.get_meta(ECurveKit.META)
		var ids := []
		var nid: int = ct._nid()
		for c in rec.get("curves", []):
			var d: Dictionary = (c as Dictionary).duplicate(true)
			d["gen"] = "%s/%s" % [str(rec.get("name", p.name)), str(d.get("name", ""))]
			d["id"] = nid
			nid += 1
			ct.curves.append(d)
			ids.append(d["id"])
		var axis := -1
		var ax: Array = rec.get("axis", [])
		if ax.size() >= 2:
			var o: Vector3 = ax[0]
			var dv: Vector3 = (ax[1] as Vector3).normalized()
			var n := dv.cross(Vector3.UP if absf(dv.y) < 0.9 else Vector3.RIGHT).normalized()
			ct.curves.append({"kind": "line", "name": "Axis", "ctrl": PackedVector3Array([o, o + dv * 10.0]), "closed": false, "n": n,
				"id": nid, "gen": "%s/Axis" % str(rec.get("name", p.name)), "orig": PackedVector3Array([o, o + dv * 10.0]), "hidden": true})
			axis = nid
			nid += 1
		ct._set_nid(nid)
		var spec := {"kind": rec.get("kind", ""), "ids": ids, "value": float(rec.get("value", 0.0)), "segs": int(rec.get("segs", 48)), "axis": axis}
		if bool(rec.get("both", false)):
			spec["both"] = true
		p.set_meta("curve_solid", spec)
		p.set_meta("curve_solid_key", ct._solid_key(spec))
	ct.refresh_solids()


## (a new build's coming) Your edits to the build's ECurve solids kept (the asset's: the next build makes them
## again), their curves taken out of ECurves' scene.
func unlink_ecurves() -> void:
	var ct = ed.curve_tools if ed else null
	if ct == null:
		return
	if ed.model:
		layer_info()   # (the edits into your layer's record - and the asset's edits)
	_drop_gen_curves(ct)


func _drop_gen_curves(ct) -> void:
	var keep: Array = []
	var gone := false
	for c in ct.curves:
		if (c as Dictionary).has("gen"):
			gone = true
		else:
			keep.append(c)
	if gone:
		ct.curves = keep
		ct.sel = []


## Your edits to the generator's ECurve solids, as they are now: each curve whose points aren't the generator's -
## into your layer's record ("curves") and the asset's edits (ECurveKit: its next builds make them).
func _keep_curve_edits(li: Dictionary) -> void:
	var ct = ed.curve_tools if ed else null
	if ct == null or m == null or m.adapter.is_empty():
		return
	var any_gen := false
	var cv := {}
	for c in ct.curves:
		var d := c as Dictionary
		if not d.has("gen"):
			continue
		any_gen = true
		var now: PackedVector3Array = d.get("ctrl", PackedVector3Array())
		var orig: PackedVector3Array = d.get("orig", now)
		if now != orig:
			cv[str(d["gen"])] = ECurveKit.points_json(now)
	if not any_gen and not li.has("curves"):
		return
	if any_gen:
		if cv.is_empty():
			li.erase("curves")
		else:
			li["curves"] = cv
	var packed := {}
	for k in li.get("curves", {}):
		packed[k] = ECurveKit.points_of(li["curves"][k])
	ECurveKit.set_edits(str(m.adapter.get("id", "")), packed)


## The open scene is the picked generator's (its base there - the collection, if no build is in yet).
func scene_is_gen() -> bool:
	if m == null or m.adapter.is_empty():
		return false
	var r := base_root()
	return r != null and str((r.get_meta(BASE_META, {}) as Dictionary).get("adapter", "")) == str(m.adapter["id"])


## The base's info for the generator as it's set now.
func info_now() -> Dictionary:
	return {"adapter": str(m.adapter.get("id", "")), "label": str(m.adapter.get("label", "")), "source": str(m.adapter.get("source", "")),
		"seed": m.seed, "emp": m.emp, "params": (m.params as Dictionary).duplicate(true)}


## The generator picked (Morpheas.select): the scene it builds into - this one if it's already its (a saved
## one opened again too: its stored parts replaced by the build), or a new one (the open model asked about
## first if it has unsaved changes; an untouched new one is used as it is).
func open_generator() -> void:
	if ed == null:
		return
	var v: MorpheasView = m.view
	v.base_info = info_now()
	if scene_is_gen():
		_adopt(base_root())
		return
	var pristine: bool = ed.path == "" and not ed.dirty and ed.parts().is_empty()
	if pristine:
		_adopt(null)
		return
	ed.guard(func():
		ed.new_model(true)
		_adopt(null)
		set_stage("code"))


## The view's collection put in the scene (`r`: the scene's own, opened from a file - taken over).
func _adopt(r: Node3D) -> void:
	var v: MorpheasView = m.view
	if r != null and r != v.root:
		if is_instance_valid(v.root) and v.root.get_parent() == null:
			v.root.free()
		v.root = r
		v.parts.clear()
	v.root.set_meta(BASE_META, v.base_info.duplicate(true))
	v.place_in(ed.model)
	shown_tools()
	m.show_held()


## The generator's build added to the open model (an ECurve model of yours: the build its base from now on -
## a rebuild replaces it, your solids stay).
func generate_into() -> void:
	if ed == null or m.adapter.is_empty():
		return
	var v: MorpheasView = m.view
	v.base_info = info_now()
	_adopt(base_root())
	set_stage("code")
	m.request_build(0.0)


## (a build in, about to replace the base) What you did to the base parts noted, to put back: those you
## hid, moved (on top of where the generator put them) or gave materials. Kept as it is when the parts are
## the saved copies of a model opened again (the record read with its recipe) or your layer is off; records
## the last build had no part for are kept too (a later build that has it gets it back).
func before_rebuild() -> void:
	m.view.base_info = info_now()
	record_layer()


## What you did to the base's parts now, into the scene's record (layer_info) - before a rebuild, and
## when the model's saved (its recipe keeps it).
func record_layer() -> void:
	var v: MorpheasView = m.view
	if not v.placed() or v.root.get_child_count() == 0 or v.root.has_meta("morpheas_loaded") or not m.recipe.layer_on():
		return
	var hidden: Array = []
	var moved := {}
	var mats := {}
	var li := layer_info()
	var keys: Dictionary = li.get("keys", {})
	for p in v.root.find_children("*", "Node3D", true, false):
		if not p.has_meta(PART_META) or p.has_meta("morpheas_taken"):
			continue
		var path := str(v.root.get_path_to(p))
		if not (p as Node3D).visible:
			hidden.append(path)
		if p.has_meta("morpheas_xf") and not (p as Node3D).transform.is_equal_approx(p.get_meta("morpheas_xf")):
			moved[path] = (p as Node3D).transform * (p.get_meta("morpheas_xf") as Transform3D).affine_inverse()
		var mo: Material = (p as GeometryInstance3D).material_override if p is GeometryInstance3D else null
		if mo and mo.has_meta("morpheas_copy"):
			continue   # (the inspector's live copy: the generator's material being tried, not yours)
		if p is MeshInstance3D and (mo != p.get_meta("morpheas_mat", null) or p.has_meta("own_mesh")):
			var mi := p as MeshInstance3D
			var sm: Array = []
			if p.has_meta("own_mesh") and mi.mesh:
				for i in mi.mesh.get_surface_count():
					sm.append(mi.mesh.surface_get_material(i))
			mats[path] = {"override": mi.material_override, "surfaces": sm}
	for path in hidden + moved.keys() + mats.keys():
		var n := v.root.get_node_or_null(NodePath(str(path)))
		if n:
			keys[path] = _key(v.root, n)
	# (the last build's unmatched records: kept)
	for path in m.recipe.unmatched:
		if path in li.get("hidden", []) and not path in hidden:
			hidden.append(path)
		if (li.get("moved", {}) as Dictionary).has(path) and not moved.has(path):
			moved[path] = li["moved"][path]
		if (li.get("materials", {}) as Dictionary).has(path) and not mats.has(path):
			mats[path] = li["materials"][path]
	li["hidden"] = hidden
	li["moved"] = moved
	li["materials"] = mats
	li["keys"] = keys


## A base part's key (Recipes.key_of: its name, which of that name, its surface, its material's kind).
static func _key(root: Node, n: Node) -> Dictionary:
	return Recipes.key_of(str(root.get_path_to(n)), int(n.get_meta("morpheas_surface", -1)), str(n.get_meta("morpheas_mat_key", "")))


## The keys of every recorded path whose part is there now (saving: the record's keys up to date).
func record_keys() -> void:
	var v: MorpheasView = m.view
	if not v.placed():
		return
	var li := layer_info()
	if not li.has("keys"):
		li["keys"] = {}
	var paths: Array = []
	for k in ["taken", "hidden"]:
		paths.append_array(li.get(k, []))
	paths.append_array((li.get("moved", {}) as Dictionary).keys())
	paths.append_array((li.get("materials", {}) as Dictionary).keys())
	for path in paths:
		if (li["keys"] as Dictionary).has(path):
			continue
		var n := v.root.get_node_or_null(NodePath(str(path)))
		if n:
			li["keys"][path] = _key(v.root, n)


## (the build's base is in) What you did to the base put back - each record on the part it was made on, or,
## the build changed (a reroll, an edit of the code), the part that is it now (Recipes.match_paths: the same
## name, which of that name; else the same surface of the same material): the parts taken into your layer
## and those you hid hidden, those you moved moved as much, your materials on them. Records no part matches
## kept (recipe.unmatched - named in the note).
func after_rebuild() -> void:
	var v: MorpheasView = m.view
	if not v.placed():
		return
	link_ecurves()
	v.root.remove_meta("morpheas_loaded")
	var now: Array = []
	for p in v.root.find_children("*", "Node3D", true, false):
		if p.has_meta(PART_META):
			p.set_meta("morpheas_xf", (p as Node3D).transform)   # (where the generator put it: a move is on top of this)
			if p is GeometryInstance3D:
				p.set_meta("morpheas_mat", (p as GeometryInstance3D).material_override)
			if p is MeshInstance3D and p.has_meta("morpheas_surface"):
				now.append({"path": str(v.root.get_path_to(p)), "key": _key(v.root, p)})
	var li := layer_info()
	m.recipe.unmatched = []
	if not m.recipe.layer_on():
		ed._fill_parts()
		base_changed.emit(v.root)
		return
	var keys: Dictionary = (li.get("keys", {}) as Dictionary).duplicate()
	var recorded: Array = []
	for k in ["taken", "hidden"]:
		recorded.append_array(li.get(k, []))
	recorded.append_array((li.get("moved", {}) as Dictionary).keys())
	recorded.append_array((li.get("materials", {}) as Dictionary).keys())
	for path in recorded:
		if not keys.has(path):
			keys[path] = Recipes.key_of(str(path), -1, "")
	var found := Recipes.match_paths(keys, now) if not now.is_empty() else {}
	var at := func(path: String) -> Node3D:
		if found.has(path):
			return v.root.get_node_or_null(NodePath(str(found[path]))) as Node3D
		return v.root.get_node_or_null(NodePath(path)) as Node3D if now.is_empty() else null   # (a node-built base: by its path)
	var missed := {}
	for k in ["taken", "hidden"]:
		for path in li.get(k, []):
			var n: Node3D = at.call(str(path))
			if n:
				n.visible = false
				if k == "taken":
					n.set_meta("morpheas_taken", true)
			else:
				missed[path] = true
	var moved: Dictionary = li.get("moved", {})
	for path in moved:
		var n: Node3D = at.call(str(path))
		if n:
			n.transform = (moved[path] as Transform3D) * n.transform
		else:
			missed[path] = true
	var mats: Dictionary = li.get("materials", {})
	for path in mats:
		var mi := at.call(str(path)) as MeshInstance3D
		if mi == null or mi.mesh == null:
			missed[path] = true
			continue
		var e: Dictionary = mats[path]
		var sm: Array = e.get("surfaces", [])
		if not sm.is_empty() and sm.size() == mi.mesh.get_surface_count():
			mi.mesh = mi.mesh.duplicate()
			mi.set_meta("own_mesh", true)
			for i in sm.size():
				mi.mesh.surface_set_material(i, sm[i])
		mi.material_override = e.get("override")
	m.recipe.unmatched = missed.keys()
	if not missed.is_empty():
		m._say("%d of your changes to the build found no part in it now (kept: a build that has it gets it back): %s" % [missed.size(), ", ".join(missed.keys().slice(0, 4))])
	ed._fill_parts()
	base_changed.emit(v.root)


# --- Base parts made editable solids -------------------------------------------------------------

## Base parts `ps` (none given: the selected ones, else every one shown) copied into the layer and made ECurve
## solids there in the background (ECurves' tools work on those) - lossy: plain meshes (each part's
## material on its surfaces; per-instance data, skins and custom channels dropped). The parts themselves
## hidden, noted in the scene (layer_info().taken) so a rebuild hides them too. One undo step. False (and
## why, in the note) when there's nothing to make solids of.
func make_editable(ps: Array = []) -> bool:
	if ed == null or m.view.busy() or m._task >= 0:
		m._say("wait for the build: then Make editable solids")
		return false
	if ps.is_empty():
		ps = ed.selected_parts().filter(func(p): return is_base(p))
	if ps.is_empty():
		ps = base_parts().filter(func(p): return (p as Node3D).is_visible_in_tree())
	ps = ps.filter(func(p): return is_base(p) and (p as MeshInstance3D).mesh != null)
	if ps.is_empty():
		m._say("nothing to make solids of: the generator built no meshes here")
		return false
	var tris := 0
	for p in ps:
		tris += _tris((p as MeshInstance3D).mesh)
	if tris > CONVERT_MAX_TRIS:
		m._say("too big to make solids of in one go (%d triangles, at most %d): select fewer parts" % [tris, CONVERT_MAX_TRIS])
		return false
	var nodes := take_into_layer(ps, true)
	if nodes.is_empty():
		return false
	ed.select_parts(nodes)
	var n := nodes.size()
	ed._say("%d part%s of %s made editable solids (being made ECurve solids) - plain meshes: the generator's shaders and data left behind." % [n, "" if n == 1 else "s", str(m.adapter.get("label", ""))])
	m._say("%d part%s made editable solids" % [n, "" if n == 1 else "s"])
	return true


## Base parts `ps` copied into the layer - whole (each part's mesh, material, skin and data as they are), or
## `solids`: made ECurve solids there in the background (lossy) - the parts hidden and noted in the scene
## (layer_info().taken), so a rebuild hides them too. One undo step (dropped by a rebuild). The copies
## ([] - none: refused, and why in the note).
func take_into_layer(ps: Array, solids := false) -> Array:
	ps = ps.filter(func(p): return is_base(p) and p is MeshInstance3D and (p as MeshInstance3D).mesh != null)
	if ps.is_empty() or ed == null:
		return []
	var v: MorpheasView = m.view
	var copies: Array = []
	var paths: Array = []
	for p: MeshInstance3D in ps:
		var mi := MeshInstance3D.new()
		mi.name = ed._unique(str(p.name))
		if solids:
			var out := _copy_meshes([[p.mesh, Transform3D.IDENTITY, p.material_override, str(p.name)]])
			if out.is_empty():
				continue
			mi.mesh = out[0][0]
		else:
			mi.mesh = p.mesh if p.mesh is ArrayMesh else _as_array_mesh(p.mesh)   # (a primitive: arrays ECurves' tools can work on)
			mi.material_override = p.material_override
			if p.has_meta("morpheas_draw"):   # (a carried part: its look, a plain mesh's - per-instance data left)
				mi.material_override = (p.get_meta("morpheas_draw") as GeometryInstance3D).material_override
		copies.append([mi, p.global_transform, p])
		paths.append(str(v.root.get_path_to(p)) if v.placed() and v.root.is_ancestor_of(p) else "")
	if copies.is_empty():
		return []
	var li := layer_info()
	var model: Node3D = ed.model
	var nodes := copies.map(func(c): return c[0])
	var do_it := func():
		for i in copies.size():
			var c: MeshInstance3D = copies[i][0]
			if c.get_parent() == null:
				model.add_child(c)
				c.global_transform = copies[i][1]
			var src: Node3D = copies[i][2]
			if is_instance_valid(src):
				src.visible = false
				src.set_meta("morpheas_taken", true)
			if paths[i] != "" and not paths[i] in li["taken"]:
				(li["taken"] as Array).append(paths[i])
				if is_instance_valid(src) and v.placed() and v.root.is_ancestor_of(src):
					if not li.has("keys"):
						li["keys"] = {}
					li["keys"][paths[i]] = _key(v.root, src)
		ed._fill_parts()
		ed.view.request()
	var undo_it := func():
		for i in copies.size():
			var c: MeshInstance3D = copies[i][0]
			if c.get_parent():
				c.get_parent().remove_child(c)
			var src: Node3D = copies[i][2]
			if is_instance_valid(src):
				src.visible = true
				src.remove_meta("morpheas_taken")
			(li["taken"] as Array).erase(paths[i])
		ed._fill_parts()
		ed.view.request()
	ed._do("Take into your layer" if not solids else "Make editable solids", do_it, undo_it, nodes)
	if solids:
		ed.curve_tools.convert_parts(nodes)   # (in the background, as an imported model's)
	return nodes


## (the old name) Every shown base part made editable solids.
func to_ecurves() -> bool:
	return make_editable()


## A mesh's surfaces as an ArrayMesh (a primitive's, for the tools that read arrays).
static func _as_array_mesh(src: Mesh) -> ArrayMesh:
	var am := ArrayMesh.new()
	for i in src.get_surface_count():
		am.add_surface_from_arrays(LodKit.prim(src, i), src.surface_get_arrays(i))
		if src.surface_get_material(i):
			am.surface_set_material(i, src.surface_get_material(i))
	return am


static func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += int(MorpheasView.mesh_surface_stats(mesh, s)[0])
	return n


## Each [mesh, transform, material, name] as a plain mesh of its own: its triangle surfaces' points,
## normals, UVs and colours, the material on each surface. [[ArrayMesh, transform, name]...].
static func _copy_meshes(items: Array) -> Array:
	var res := []
	for it in items:
		var src: Mesh = it[0]
		var am := ArrayMesh.new()
		for s in src.get_surface_count():
			if LodKit.prim(src, s) != Mesh.PRIMITIVE_TRIANGLES:
				continue
			var a := src.surface_get_arrays(s)
			for k in [Mesh.ARRAY_TANGENT, Mesh.ARRAY_TEX_UV2, Mesh.ARRAY_CUSTOM0, Mesh.ARRAY_CUSTOM1, Mesh.ARRAY_CUSTOM2, Mesh.ARRAY_CUSTOM3, Mesh.ARRAY_BONES, Mesh.ARRAY_WEIGHTS]:
				a[k] = null   # (skins and custom data: the generator's own - an ECurve solid is plain)
			if a[Mesh.ARRAY_VERTEX] == null or (a[Mesh.ARRAY_VERTEX] as PackedVector3Array).is_empty():
				continue
			am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
			var mat: Material = it[2] if it[2] != null else src.surface_get_material(s)
			if mat:
				am.surface_set_material(am.get_surface_count() - 1, mat)
		if am.get_surface_count() > 0:
			res.append([am, it[1], it[3]])
	return res


## (each frame) Nothing waits now (kept for Morpheas's poll).
func poll() -> void:
	pass


## Waited for (Morpheas leaving).
func stop() -> void:
	pass
