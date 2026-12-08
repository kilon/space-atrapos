class_name MorpheasModel
extends RefCounted
## Morpheas's modelling: ECurves (the MeshEditor and its chain, hosted - `host` set) is a part of Morpheas.
## Its viewport is Morpheas's one viewport: what a generator builds is shown in it (MorpheasView, laid over
## it) as the open scene's **base** - a collection of plain mesh parts (meta "morpheas_part"), the
## generator's own materials, shaders and vertex data on them - beside whatever you model there (the
## **layer**: ECurve objects, edges, meshes you add). A rebuild replaces just the base. Its toolbar is that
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
##                    "moved": {path: the move on top of the generator's place}, "materials": {path: ...},
##                    "mods": {path: its modifier stack - booleans' operands placed by "xf"}} - a stack stays
##                    on the generator's part, live: every build's part worked out again
##   take_into_layer(ps, solids) base parts copied into the layer (whole - their materials and data - or,
##                    `solids`, as ECurve objects: lossy), the parts hidden ("taken"); an edit of a base
##                    part's geometry does this first, so the change is yours and stays (a modifier doesn't:
##                    its stack stays on the part, live - "mods")
##   make_editable(ps) take_into_layer(ps, true) - the generated half of the toolbar's Convert to ECurve objects
##   generate_into()  the generator's build added to the open model (its base from now on)
##   base_changed     emitted when a build's base is in (the new collection)
##
##   var mm := MorpheasModel.new()
##   mm.make(morpheas, viewport_box)       # the MeshEditor built in the viewport panel (in the tree)
##   mm.take_toolbar(row)                  # its pieces placed in Morpheas's panels

const MeshEditorScript := preload("res://scripts/editor/mesh_editor.gd")
## Generators' categories' icons in the browser (the rest: Morpheas's own).
const CAT_ICONS := {"Ships": "ships", "Stations": "stations", "Monsters": "enemy", "Towns": "buildings", "Roads": "terrain",
	"Flora": "terrain", "Fauna": "zoo", "Characters": "characters", "Weapons": "enemy", "Rocks": "asteroid", "Interiors": "building", "Planets": "planets",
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
var gen_emp := "all"            # the Generated tab's empire subtab: "all", an empire's id, "common" (no empire's)
var gen_emps: TabBar
## The empire subtabs, in order: [id, its title].
const EMP_TABS := [["all", "All"], ["minoa", "Minoan"], ["athens", "Athenian"], ["sparta", "Spartan"], ["mycenae", "Mycenaean"],
	["ionia", "Ionian"], ["cyclades", "Cycladic"], ["pirates", "Sea People"], ["", "Independent"], ["common", "Common"]]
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


# --- The browser: the Generated tab ------------------------------------------------------------

## A generator's knob that picks what it makes - its type or its size: one entry a value in the Generated
## tab. The first knob with a list of choices, but not one that only poses or frames what's made - or who
## wears it (a piece of armour or a weapon is one entry, its wearer a knob).
const NOT_TYPES := ["pose", "view", "look", "cutaway", "wearer"]
## (Ship sizes in Morpheas's own scale - small / big - not entries: the classes at their true size are; nor a
## lineup of every piece - "all" - each piece is an entry of its own.)
const NOT_ENTRIES := {"ship": ["small", "big"], "sea_life": ["all"], "build_kit": ["all"]}
## Whether type `v` of generator `id` is an entry of the Generated tab: not in NOT_ENTRIES, and - the plants' levels
## of detail - a plant with a chain of levels (the grasses and flowers fade out instead: nothing to show).
static func _entry(id: String, v: Variant) -> bool:
	if str(v) in NOT_ENTRIES.get(id, []):
		return false
	if id == "flora_lods":
		return FloraLods.is_stand({"kind": CosmosFlora.KIND_OF.get(str(v), "")})
	return true


## A generator's insides, an entry of its own under each of its entries: [the insides' generator, the knob
## its entry's value goes to] ("": none - one inside for all).
const INSIDES := {"ship": ["trader_interior", "hull"], "minoan_ship": ["ship_interior", ""], "station": ["hangar", ""]}
## Not in the Generated tab: the insides (each under the asset it's the inside of).
const NOT_GENERATED := ["trader_interior", "ship_interior", "hangar"]
## Interiors: previewed from inside (the build's "eye" - you standing in it), so with their ceilings on.
const INTERIORS := ["dungeon", "hangar", "ship_interior", "trader_interior"]


## Whose an asset is, in its name: the empire's adjective ("Minoan"; "" - the independents).
static func whose(emp: String) -> String:
	if emp == "":
		return "Independent"
	return str(Galaxy.EMPIRES.get(emp, {}).get("short", emp.capitalize()))


## An asset's name: its empire's (if its generator makes one an empire), what it is (the generator's label - an
## empire's ships just "ships"), its type or size (`v`, null: none) - "Minoan ships - Fighter", "Plants - Olive";
## an inside: "Minoan fighter inside", "Minoan space stations inside".
static func asset_name(a: Dictionary, emp: Variant, v: Variant, inside := false) -> String:
	var what := str(a["label"])
	if emp != null:
		what = what.trim_prefix("Empire ")
		what = what.left(1).to_lower() + what.substr(1) if not what.begins_with("Your") else what
	var kind := str(v).capitalize() if v != null else ""
	var name := ""
	if inside:
		name = "%s inside" % (kind.to_lower() if kind != "" else what)
	else:
		name = what if kind == "" else "%s - %s" % [what, kind]
	if emp != null:
		name = "%s %s" % [whose(str(emp)), name]
	return name.left(1).to_upper() + name.substr(1)


## The name of what the viewport shows now (the generator, its empire, its type knob's value).
func current_name() -> String:
	var a: Dictionary = m.adapter
	if a.is_empty():
		return ""
	var host := a
	var inside := false
	for owner in INSIDES:   # (an inside: named after its asset)
		if str(INSIDES[owner][0]) == str(a["id"]):
			var oa := MorpheasAdapters.find(m.adapters, str(owner))
			if not oa.is_empty():
				host = oa
				inside = true
	var v: Variant = null
	var k := type_knob(a)
	if not k.is_empty():
		v = m.params.get(str(k[0]))
	var emp: Variant = m.emp if not (a.get("empires", []) as Array).is_empty() else null
	return asset_name(host, emp, v, inside)


## Where the viewport's Inside / Outside button goes from what it shows now: an asset with insides - its insides
## (its type or size handed on: a Minoan fighter's own rooms); an inside - the asset it's the inside of (the same type
## back) - {id, set, emp, inside: going in}; {} when it has neither.
func inside_target() -> Dictionary:
	var a: Dictionary = m.adapter
	var id := str(a.get("id", ""))
	if id == "":
		return {}
	if INSIDES.has(id):
		var ins: Array = INSIDES[id]
		var k := type_knob(a)
		var v: Variant = m.params.get(str(k[0])) if not k.is_empty() else null
		if MorpheasAdapters.find(m.adapters, str(ins[0])).is_empty():
			return {}
		return {"id": str(ins[0]), "set": _inside_set(str(ins[0]), {} if str(ins[1]) == "" or v == null else {str(ins[1]): v}), "emp": m.emp, "inside": true}
	for owner in INSIDES:
		if str(INSIDES[owner][0]) == id:
			var oa := MorpheasAdapters.find(m.adapters, str(owner))
			if oa.is_empty():
				return {}
			var set := {}
			var k := type_knob(oa)
			var via := str(INSIDES[owner][1])
			if via != "" and not k.is_empty() and m.params.has(via):
				set[str(k[0])] = m.params[via]
			return {"id": str(owner), "set": set, "emp": m.emp, "inside": false}
	return {}


## The viewport's button to the asset's insides, or out of them to the asset (top middle of the view; made when
## missing - a child of the view found by its name, InsideOutside): shown only when there's somewhere to go.
func inside_button() -> void:
	var v: Control = m.get("view")
	if v == null:
		return
	var b := v.get_node_or_null("InsideOutside") as Button
	var to := {} if not scene_is_gen() else inside_target()
	if b == null:
		if to.is_empty():
			return
		b = m._btn("Inside", "building", "", "", func():
			var t := inside_target()
			if not t.is_empty():
				m.select(str(t["id"]), t["set"], t["emp"]), "Inside")
		b.name = "InsideOutside"
		v.add_child(b)
		var place := func():
			if is_instance_valid(b):
				b.position = Vector2(roundf((v.size.x - b.size.x) * 0.5), 8)
		v.resized.connect(place)
		b.resized.connect(place)
	b.visible = not to.is_empty()
	if to.is_empty():
		return
	var going_in := bool(to["inside"])
	EditorIcons.dress(b, "building" if going_in else "exit", EditorIcons.tip("Go inside" if going_in else "Go outside", "",
		"Opens this asset's insides (its rooms, its port), the same type and empire." if going_in else "Back out to the asset these are the insides of, the same type and empire."), "Inside" if going_in else "Outside")
	b.position = Vector2(roundf((v.size.x - b.size.x) * 0.5), 8)


## An entry's knobs, an interior's with its ceiling on (no cutaway: you're put inside it).
static func _inside_set(id: String, set: Dictionary) -> Dictionary:
	if id in INTERIORS:
		set["cutaway"] = false
	return set


## A generator's type or size knob ([name, default, choices]) - [] none.
static func type_knob(a: Dictionary) -> Array:
	for d in a.get("params", []):
		if d.size() >= 3 and d[2] is Array and not str(d[0]) in NOT_TYPES:
			return d
	return []


## The Generated tab's entries: one an asset type or size of each generator (its type knob's every value) and,
## for a generator that makes an empire's, each empire's - each followed by its insides if it has some -
## [{id, set: {knob: value}, emp, label, cat, about, inside}].
func entries() -> Array:
	var out: Array = []
	for a in m.adapters:
		var id := str(a["id"])
		if id in NOT_GENERATED:
			continue
		var knob := type_knob(a)
		var values: Array = (knob[2] as Array).filter(func(x): return _entry(id, x)) if not knob.is_empty() else [null]
		var emps: Array = a.get("empires", [])
		for e_id in (emps if not emps.is_empty() else [null]):
			for v in values:
				var e := {"id": id, "set": _inside_set(id, {} if v == null else {str(knob[0]): v}), "emp": e_id, "cat": str(a["category"]), "about": str(a.get("about", "")),
					"label": asset_name(a, e_id, v), "custom": a.get("custom", false), "source": str(a["source"])}
				out.append(e)
				if INSIDES.has(id):
					var ins: Array = INSIDES[id]
					var ia := MorpheasAdapters.find(m.adapters, str(ins[0]))
					var ie: Array = ia.get("empires", [])
					if not ia.is_empty() and (e_id == null or ie.is_empty() or e_id in ie):
						out.append({"id": str(ins[0]), "set": _inside_set(str(ins[0]), {} if str(ins[1]) == "" or v == null else {str(ins[1]): v}), "emp": e_id, "cat": e["cat"], "inside": true,
							"about": str(ia.get("about", "")), "label": asset_name(a, e_id, v, true), "custom": false, "source": str(ia["source"])})
	return out


## The Generated tab: a search, the categories in a drop-down (as the Static tab's), its entries - in the
## icons or details view. Double-click one: its generator's code opens, it builds that type or size.
func build_gen_tab() -> void:
	var box := VBoxContainer.new()
	box.name = "Generators"
	box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 3)
	box.set_meta("list_view", true)   # (ECurves' icons / details buttons show for it too)
	gen_search = LineEdit.new()
	gen_search.name = "FindGenerator"
	gen_search.placeholder_text = "Find an asset..."
	gen_search.add_theme_font_size_override("font_size", 14)
	EditorIcons.compact_field(gen_search)
	gen_search.tooltip_text = EditorIcons.tip("Find an asset", "", "Narrows the list to the assets whose name, type, category or file has these words.")
	gen_search.text_changed.connect(func(_t): fill_gens())
	box.add_child(gen_search)
	gen_emps = TabBar.new()   # (a subtab each empire - its ships, stations, towns...; Common: what's no empire's)
	gen_emps.name = "EmpireTabs"
	gen_emps.clip_tabs = true   # (as narrow as the panel: its tabs scroll - the arrows at its end - not the panel made as wide as all of them)
	gen_emps.scrolling_enabled = true
	gen_emps.custom_minimum_size.x = 0
	gen_emps.focus_mode = Control.FOCUS_NONE
	gen_emps.add_theme_font_size_override("font_size", 14)
	for t in EMP_TABS:
		gen_emps.add_tab(str(t[1]))
		gen_emps.set_tab_tooltip(gen_emps.tab_count - 1, EditorIcons.tip(str(t[1]), "", "Every generated asset." if t[0] == "all" else ("The assets no empire has (plants, animals, planets, effects...)." if t[0] == "common" else "The %s assets: their ships, stations, towns and the rest." % str(t[1]))))
	gen_emps.tab_changed.connect(func(i):
		gen_emp = str(EMP_TABS[i][0])
		fill_gens())
	box.add_child(gen_emps)
	gen_cats = EditorIcons.cat_drop("GenCats", EditorIcons.tip("Category", "", "Shows every generated asset, or one category's."), func(c):
		gen_cat = c
		fill_gens())
	box.add_child(gen_cats)
	gen_list = ItemList.new()
	gen_list.name = "GeneratorList"
	gen_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	gen_list.focus_mode = Control.FOCUS_NONE
	gen_list.add_theme_font_size_override("font_size", 14)
	gen_list.tooltip_text = ""   # (each entry its own)
	gen_list.set_meta("tip_on_tab", "code")
	gen_list.item_activated.connect(func(i):
		var e: Dictionary = gen_list.get_item_metadata(i)
		m.select(str(e["id"]), e["set"], e.get("emp")))
	box.add_child(gen_list)
	ed.add_left_tab("code", "generated", "Generated", "The assets made by code, procedurally - ships, stations, monsters, towns, plants, animals, rocks,\nplanets, effects - one entry each type or size, its insides under it (a ship's rooms, a station's\nport), and your own (Custom). Double-click one: its code opens on the right, the viewport\nshows what it builds.", box, 1)
	_static_tab()
	list_view(str(ed.list_view))


## No Static tab in Morpheas (since 2026-12-07 every asset is made by code - no model files): the browser's models tab
## taken away, Generated first and the one opened.
func _static_tab() -> void:
	var tb: Button = ed._tab_btns.get("models")
	if tb and is_instance_valid(tb):
		ed._tab_btns.erase("models")
		tb.get_parent().remove_child(tb)
		tb.queue_free()
	var gb: Button = ed._tab_btns.get("code")
	if gb and is_instance_valid(gb):
		gb.get_parent().move_child(gb, 0)
	ed._models_box.visible = false
	if ed.left_tab == "models" or not ed._tab_btns.has(ed.left_tab):
		ed.set_left_tab("code")


## The Generated list: "icons" (big icons, the name under) or "details".
func list_view(v: String) -> void:
	if gen_list == null:
		return
	if v == "icons":
		gen_list.icon_mode = ItemList.ICON_MODE_TOP
		gen_list.max_columns = 0
		gen_list.fixed_icon_size = Vector2i(72, 72)   # (its turntable, big)
		gen_list.fixed_column_width = 128
		gen_list.same_column_width = true
		gen_list.max_text_lines = 3   # (the generator's name and the type or size under it: wrapped, not cut)
	else:
		gen_list.icon_mode = ItemList.ICON_MODE_LEFT
		gen_list.max_columns = 1
		gen_list.fixed_icon_size = Vector2i(20, 20)
		gen_list.fixed_column_width = 0
		gen_list.same_column_width = false
		gen_list.max_text_lines = 1
	fill_gens()


func fill_gens() -> void:
	if gen_list == null:
		return
	var all := entries().filter(func(e): return gen_emp == "all" or (gen_emp == "common" and e.get("emp") == null) or (e.get("emp") != null and str(e["emp"]) == gen_emp))
	_gen_cats_bar(all)
	var th: MorpheasThumbs = m.gen_thumbs()
	if not gen_list.has_meta("turntables"):
		gen_list.set_meta("turntables", true)
		th.attach(gen_list, func(e): return gen_key(e) if e is Dictionary else "")
	th.clear_queue(gen_list)
	gen_list.clear()
	var words := gen_search.text.to_lower().split(" ", false)
	var icons := str(ed.list_view) == "icons"
	for e in all:
		var c := str(e["cat"])
		if gen_cat != "all" and c != gen_cat:
			continue
		var hay := ("%s %s %s" % [e["label"], c, e["source"]]).to_lower()
		var ok := true
		for w in words:
			if not hay.contains(w):
				ok = false
		if not ok:
			continue
		var label := str(e["label"])
		var icon := "building" if e.get("inside", false) else str(CAT_ICONS.get(c, "morpheas"))
		var i := gen_list.add_item(_wrapped(label, 13) if icons else "%s  ·  %s" % [label, c], EditorIcons.get_icon(icon))
		gen_list.set_item_metadata(i, e)
		var ad := MorpheasAdapters.find(m.adapters, str(e["id"]))
		if not ad.is_empty():   # (its turntable: built as this entry builds it, in the background)
			var emp: Variant = e.get("emp")
			var st: Dictionary = e["set"]
			th.icon(gen_list, i, gen_key(e), func(): return MorpheasThumbs.make(ad, emp, st))
		gen_list.set_item_tooltip(i, EditorIcons.tip(label, "double-click", "%s\n%s - %s" % [e["about"], c, e["source"]]))
		if e.get("custom", false):
			gen_list.set_item_custom_fg_color(i, Color(0.55, 1.0, 0.6))   # (yours)
		elif e.get("inside", false):
			gen_list.set_item_custom_fg_color(i, Color(0.62, 0.86, 1.0))   # (an inside)
		if is_current(e):
			gen_list.select(i)
			gen_list.ensure_current_is_visible.call_deferred()   # (scrolled to: the row of what the viewport shows)


## Entry `e`'s turntable's key (its generator, empire, type; its file's time).
static func gen_key(e: Dictionary) -> String:
	return "gen|%s|%s|%s|%s" % [str(e["id"]), str(e.get("emp")), var_to_str(e.get("set", {})), MorpheasThumbs.stamp(str(e["source"]))]


## `t` broken into lines of about `n` characters at its spaces (the icons view: the list's own wrapping cuts
## words in two).
static func _wrapped(t: String, n: int) -> String:
	var lines: Array = []
	var line := ""
	for w in t.split(" ", false):
		if line != "" and (line + " " + w).length() > n:
			lines.append(line)
			line = w
		else:
			line = w if line == "" else line + " " + w
	if line != "":
		lines.append(line)
	return "\n".join(lines)


## Is entry `e` what Morpheas shows now (its generator, its knob at its value)?
func is_current(e: Dictionary) -> bool:
	if str(e["id"]) != str(m.adapter.get("id", "")):
		return false
	if e.get("emp") != null and str(e["emp"]) != str(m.emp):
		return false
	for k in e["set"]:
		if m.params.get(k) != e["set"][k]:
			return false
	return true


## The categories' drop-down over the Generated tab's entries (All, then each with its count).
func _gen_cats_bar(all: Array) -> void:
	var counts := {}
	var order := []
	for e in all:
		var c := str(e["cat"])
		if not counts.has(c):
			order.append(c)
		counts[c] = int(counts.get(c, 0)) + 1
	if not gen_cat in order:
		gen_cat = "all"
	var items: Array = [["all", "All %d" % all.size(), false, "Every generated asset."]]
	for c in order:
		items.append([c, "%s %d" % [c, int(counts[c])], false, "The %s." % str(c).to_lower()])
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
	inside_button()   # (the view's Inside / Outside: where the asset has insides, or is one)


## The generator's controls shown while the scene is its (its seed, empire, knobs, bones); "Add the
## generator" while it isn't.
func shown_tools() -> void:
	var gen := scene_is_gen()
	for n in ["Seed", "Reroll", "Empire", "ParamsButton"]:   # (Bones: always - a model's rig too)
		var c: Control = m.find_child(n, true, false)
		if c and c.visible != (gen and (n != "Empire" or c.get_meta("has_empires", true))):
			c.visible = gen and (n != "Empire" or c.get_meta("has_empires", true))
	var add: Control = m.find_child("GenerateInto", true, false)
	if add:
		add.visible = not gen and not m.adapter.is_empty()
	var mine := stage == "model" or not gen   # (the header's actions: the generator's code's, or the model's - save, save as, variants, undo)
	for g in [["CodeActions", not mine], ["ModelActions", mine]]:
		var acts := m.find_child(g[0], true, false) as Control
		if acts and acts.visible != g[1]:
			acts.visible = g[1]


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


# --- A generator's ECurve objects (ECurveKit), live ---------------------------------------------

## The build's ECurve objects made live in ECurves: each part's curves added to its scene (ids of its own, each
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


## (a new build's coming) Your edits to the build's ECurve objects kept (the asset's: the next build makes them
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


## Your edits to the generator's ECurve objects, as they are now: each curve whose points aren't the generator's -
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
	_was_picked = []   # (the generator's parts picked now: picked again on the new build - a property changed keeps them)
	if ed and ed.has_method("selected_parts") and m.view.placed():
		for p in ed.selected_parts():
			if is_instance_valid(p) and (p as Node).has_meta(PART_META) and m.view.root.is_ancestor_of(p):
				_was_picked.append([str(m.view.root.get_path_to(p)), str((p as Node).get_meta("asset_part", ""))])


var _was_picked: Array = []   # [[path, asset_part]...] - the base parts picked before a rebuild


## The base parts picked before the rebuild, on the new one: the same path, else the same part (its id).
func _pick_again() -> void:
	var v: MorpheasView = m.view
	if _was_picked.is_empty() or ed == null or not ed.has_method("select_parts"):
		return
	var by_part := {}
	for p in v.root.find_children("*", "MeshInstance3D", true, false):
		if p.has_meta(PART_META) and p.has_meta("asset_part") and not by_part.has(str(p.get_meta("asset_part"))):
			by_part[str(p.get_meta("asset_part"))] = p
	var got: Array = []
	for w: Array in _was_picked:
		var n := v.root.get_node_or_null(NodePath(str(w[0])))
		if not (n is MeshInstance3D and n.has_meta(PART_META) and str(n.get_meta("asset_part", "")) == str(w[1])):
			n = by_part.get(str(w[1])) if str(w[1]) != "" else null
		if n is MeshInstance3D and not n in got:
			got.append(n)
	_was_picked = []
	if not got.is_empty():
		ed.select_parts(got)


## What you did to the base's parts now, into the scene's record (layer_info) - before a rebuild, and
## when the model's saved (its recipe keeps it).
func record_layer() -> void:
	var v: MorpheasView = m.view
	if not v.placed() or v.root.get_child_count() == 0 or v.root.has_meta("morpheas_loaded") or not m.recipe.layer_on():
		return
	if str(v.root.get_meta("morpheas_built", m.adapter.get("id", ""))) != str(m.adapter.get("id", "")):
		return   # (the last generator's build still in the view - another asset picked: nothing of it is this scene's)
	var hidden: Array = []
	var moved := {}
	var mats := {}
	var mods := {}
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
		if p is MeshInstance3D and not MeshMods.stack_of(p).is_empty():
			mods[path] = _mods_record(p as MeshInstance3D)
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
	for path in hidden + moved.keys() + mats.keys() + mods.keys():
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
		if (li.get("mods", {}) as Dictionary).has(path) and not mods.has(path):
			mods[path] = li["mods"][path]
	li["hidden"] = hidden
	li["moved"] = moved
	li["materials"] = mats
	li["mods"] = mods
	li["keys"] = keys


## A base part's modifier stack as the record keeps it: each boolean with its operand's place in the part's space
## ("xf" - the game puts the operand there on every build of it).
func _mods_record(p: MeshInstance3D) -> Array:
	var st: Array = MeshMods.stack_of(p).duplicate(true)
	for e: Dictionary in st:
		if str(e.get("type", "")) == "boolean":
			var q: MeshInstance3D = ed.mods.operand_named(p, str(e.get("object", "")))
			if q and q.is_inside_tree() and p.is_inside_tree():
				e["xf"] = p.global_transform.affine_inverse() * q.global_transform
	return st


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
	paths.append_array((li.get("mods", {}) as Dictionary).keys())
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
		_pick_again()
		base_changed.emit(v.root)
		return
	var keys: Dictionary = (li.get("keys", {}) as Dictionary).duplicate()
	var recorded: Array = []
	for k in ["taken", "hidden"]:
		recorded.append_array(li.get(k, []))
	recorded.append_array((li.get("moved", {}) as Dictionary).keys())
	recorded.append_array((li.get("materials", {}) as Dictionary).keys())
	recorded.append_array((li.get("mods", {}) as Dictionary).keys())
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
	var mods: Dictionary = li.get("mods", {})
	for path in mods:   # (each stack on the part that is it now: worked out again on the new build - MeshMods sees it)
		var mi := at.call(str(path)) as MeshInstance3D
		if mi == null:
			missed[path] = true
			continue
		var st: Array = []
		for e: Dictionary in mods[path]:
			var c := e.duplicate(true)
			c.erase("xf")   # (the editor places the operand where it is)
			st.append(c)
		mi.set_meta(MeshMods.META, st)
		MeshMods.sync_mirror(mi)
	m.recipe.unmatched = missed.keys()
	if not missed.is_empty():
		m._say("%d of your changes to the build found no part in it now (kept: a build that has it gets it back): %s" % [missed.size(), ", ".join(missed.keys().slice(0, 4))])
	ed._fill_parts()
	_pick_again()
	base_changed.emit(v.root)


# --- Base parts made editable solids -------------------------------------------------------------

## Base parts `ps` (none given: the selected ones, else every one shown) copied into the layer and made ECurve
## objects there in the background (ECurves' tools work on those) - lossy: plain meshes (each part's
## material on its surfaces; per-instance data, skins and custom channels dropped). The parts themselves
## hidden, noted in the scene (layer_info().taken) so a rebuild hides them too. One undo step. False (and
## why, in the note) when there's nothing to convert.
func make_editable(ps: Array = []) -> bool:
	if ed == null or m.view.busy() or m._task >= 0:
		m._say("wait for the build: then Convert to ECurve objects")
		return false
	if ps.is_empty():
		ps = ed.selected_parts().filter(func(p): return is_base(p))
	if ps.is_empty():
		ps = base_parts().filter(func(p): return (p as Node3D).is_visible_in_tree())
	ps = ps.filter(func(p): return is_base(p) and (p as MeshInstance3D).mesh != null)
	if ps.is_empty():
		m._say("nothing to make ECurve objects of: the generator built no meshes here")
		return false
	var tris := 0
	for p in ps:
		tris += _tris((p as MeshInstance3D).mesh)
	if tris > CONVERT_MAX_TRIS:
		m._say("too big to make ECurve objects of in one go (%d triangles, at most %d): select fewer parts" % [tris, CONVERT_MAX_TRIS])
		return false
	var nodes := take_into_layer(ps, true)
	if nodes.is_empty():
		return false
	ed.select_parts(nodes)
	var n := nodes.size()
	ed._say("%d part%s of %s being made ECurve objects - plain meshes: the generator's shaders and data left behind." % [n, "" if n == 1 else "s", str(m.adapter.get("label", ""))])
	m._say("%d part%s being made ECurve objects" % [n, "" if n == 1 else "s"])
	return true


## Base parts `ps` copied into the layer - whole (each part's mesh, material, skin and data as they are), or
## `solids`: made ECurve objects there in the background (lossy) - the parts hidden and noted in the scene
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
			var src = copies[i][2]   # (untyped: a build may have freed it)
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
			var src = copies[i][2]   # (untyped: a build may have freed it)
			if is_instance_valid(src):
				src.visible = true
				src.remove_meta("morpheas_taken")
			(li["taken"] as Array).erase(paths[i])
		ed._fill_parts()
		ed.view.request()
	ed._do("Take into your layer" if not solids else "Convert to ECurve objects", do_it, undo_it, nodes)
	if solids:
		ed.curve_tools.convert_parts(nodes)   # (in the background, as an imported model's)
	return nodes


## The toolbar's one Convert to ECurve objects: the selected parts - none selected: all of them - made ECurve
## objects: a generator's parts copied into your layer as ECurve objects (make_editable), mesh objects converted where
## they are (CurveTools.convert_to_ecurves). False when there was nothing to convert (said so).
func convert_to_ecurves() -> bool:
	if ed == null:
		return false
	var sel: Array = ed.selected_parts()
	var gen: Array = sel.filter(func(p): return is_base(p))
	var meshes: Array = sel.filter(func(p): return ed.is_mesh_object(p))
	if sel.is_empty():
		gen = base_parts().filter(func(p): return (p as Node3D).is_visible_in_tree() and (p as MeshInstance3D).mesh != null) if scene_is_gen() else []
		meshes = ed.parts().filter(func(p): return ed.is_mesh_object(p))
	if gen.is_empty() and meshes.is_empty():
		ed._say("Nothing to convert: %s." % ("the selection is ECurve objects already" if not sel.is_empty() else "no mesh objects or generated parts here"))
		return false
	var ok := true
	if not gen.is_empty():
		ok = make_editable(gen)
	if not meshes.is_empty():
		ed.curve_tools.convert_to_ecurves(meshes)
	return ok


## (the old name) The toolbar's Convert to ECurve objects.
func to_ecurves() -> bool:
	return convert_to_ecurves()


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
				a[k] = null   # (skins and custom data: the generator's own - an ECurve object is plain)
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
