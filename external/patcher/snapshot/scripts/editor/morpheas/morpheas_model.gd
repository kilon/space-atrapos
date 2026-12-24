class_name MorpheasModel
extends RefCounted
## Morpheas's modelling: ECurves (the MeshEditor and its chain, hosted - `host` set) is a part of Morpheas.
## Its viewport is Morpheas's one viewport: what a generator builds is shown in it (MorpheasView, laid over
## it). Its toolbar is that panel's row, its browser Morpheas's Assets panel (with the generators as a tab of their own,
## Code), its side panel a tab of the Tools panel (with the inspector, under the browser), its file actions in Morpheas's
## header. Undo, saving, variants and the tools are ECurves' own.
##
## The open scene IS an ECurve model (since 2026-12-10, the quad-only ECurves - design external/reports/ecurve_quads
## §4.3; morpheas_ecm.gd keeps it): a ported look's build is its ECM - layers (Node3Ds, meta "ec_layer") of ECurve
## objects (MeshInstance3Ds, meta "eco"), every object carrying `gen`; your edits to them become the recipe's overrides
## (format 2 - for every seed: morpheas_ecm.gd recipe_of), worked out from the scene when it's saved or rebuilt, applied
## to the look's next build. A look not ported yet: its meshes are reference objects in a "reference" layer - shown, never
## edited. Layers (Tools > Layers, morpheas_layers.gd) shows and changes them.
##   base_root()      the scene's base collection (meta "morpheas_base": generator, label, source, seed,
##                    empire, knobs) - null: none; a ported look's ECM root (ecm_root())
##   base_parts()     the reference objects (MeshInstance3Ds, meta "morpheas_part"); layer_parts(): everything else
##   is_base(n)       a node the generator made (a reference object)
##   generate_into()  the generator's build added to the open model (its base from now on)
##   revert_asset()   the header's Revert: every override dropped - the asset as its look makes it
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
const CONVERT_MAX_TRIS := 400000   # (unused since 2026-12-10: nothing is converted)
const MECM_PATH := "res://scripts/editor/morpheas/morpheas_ecm.gd"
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
		if c is Label or str(c.name) in ["TalosExit", "TalosTitle", "TalosUndo", "TalosRedo", "TalosUndoTick"]:
			continue   # (its title, X, Undo / Redo and note: Morpheas's own - its Undo / Redo act on ECurves' history)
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


## The toolbar's Inside / Outside toggle (since 2026-12-09 on the viewport's toolbar, after Assets - no longer floating
## over the view; made when missing, found by its name, InsideOutside): pressed while the insides show, shown only when
## there's somewhere to go - the asset's insides, or out of them to the asset.
func inside_button() -> void:
	var v: Control = m.get("view")
	if v == null:
		return
	var old := v.get_node_or_null("InsideOutside")
	if old:   # (one made floating over the view before: gone)
		v.remove_child(old)
		old.queue_free()
	var row := m.find_child("PreviewTools", true, false) as Container
	if row == null:
		return
	var b := row.get_node_or_null("InsideOutside") as Button
	var to := {} if not scene_is_gen() else inside_target()
	if b == null:
		b = Button.new()
		b.name = "InsideOutside"
		b.toggle_mode = true
		b.focus_mode = Control.FOCUS_NONE
		b.pressed.connect(func():
			var t := inside_target()
			if not t.is_empty():
				m.select(str(t["id"]), t["set"], t["emp"])
			inside_button())
		EditorIcons.small(b, "building", "")
		row.add_child(b)
		var ab := row.get_node_or_null("AssetBrowserButton")
		row.move_child(b, ab.get_index() + 1 if ab else 0)
	b.visible = not to.is_empty()
	if to.is_empty():
		return
	var going_in := bool(to["inside"])
	b.set_pressed_no_signal(not going_in)   # (lit: you're inside)
	b.icon = EditorIcons.get_icon("building" if going_in else "exit")
	b.remove_meta("tip")
	b.tooltip_text = EditorIcons.tip("Go inside" if going_in else "Go outside", "",
		"Opens this asset's insides (its rooms, its port), the same type and empire." if going_in else "Back out to the asset these are the insides of, the same type and empire.")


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
	if gen_list == null or m.has_meta("filling"):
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
		var want := tabs.get_node_or_null("Object" if model else "Properties")   # (modelling: the objects; a generator: its knobs)
		if want:
			tabs.current_tab = want.get_index()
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


# --- A ported look's ECurve model: the scene -----------------------------------------------------

## The scene's ECurve model's root (null: none - a look not ported shows reference objects; nothing open).
func ecm_root() -> Node3D:
	return load(MECM_PATH).root_of(ed) if ed else null


## (a new build's coming - MorpheasView.clearing) The scene's ECurve model: what you changed on the look's objects kept
## as its recipe (format 2 - for the next build: every seed), its layers taken away (with the undo steps made on them).
func unlink_ecurves() -> void:
	var MECM: GDScript = load(MECM_PATH)
	var v: MorpheasView = m.view if m else null
	if ed == null or v == null or not v.placed():
		return
	MECM.drop(ed)   # (the jobs of the scene going: let go - waiting here could hang on a worker needing this thread)
	var r: Node3D = v.root
	if ed.model.has_meta("ec_recipe_load"):   # (a recipe or variant picked in Tools > Variants: it, not what's on the scene now)
		ed.model.set_meta("ec_recipe_keep", ed.model.get_meta("ec_recipe_load"))
		ed.model.remove_meta("ec_recipe_load")
	elif r.has_meta(MECM.GEN_META) and _same_build(r):
		ed.model.set_meta("ec_recipe_keep", MECM.recipe_of(r))   # (the same asset and kind rebuilt - a knob turned: your edits kept;
		# another asset or kind loaded starts from scratch - nothing of yours carried over)
	var tabbed: Node3D = MECM.root_of(ed)   # (the ECurve objects Tab made of the code's parts - their own model root: morpheas_ecm.gd adopt_code)
	if tabbed != null and tabbed != r and tabbed.has_meta(MECM.CODE_SRC):
		if not ed.model.has_meta("ec_recipe_keep") and tabbed.has_meta(MECM.GEN_META) and str(r.get_meta("ec_kind_key", "")) == kind_key():
			ed.model.set_meta("ec_recipe_keep", MECM.recipe_of(tabbed))   # (put back on the new build's parts: readopt)
		MECM.free_twins(tabbed)   # (plain pieces Tab set aside: the build they were from is going)
		var tl: Array = tabbed.get_children().filter(func(c): return MECM.is_layer(c))
		ed.base_parts_gone(tl)
		for c in tl:
			tabbed.remove_child(c)
			c.queue_free()
		tabbed.get_parent().remove_child(tabbed)
		tabbed.queue_free()
	var gone: Array = r.get_children().filter(func(c): return MECM.is_layer(c))
	if not gone.is_empty():
		ed.base_parts_gone(gone)
		ed._drop_entries(ed._undo)
		ed._drop_entries(ed._redo)
		ed._undo.clear()
		ed._redo.clear()
	for c in gone:
		r.remove_child(c)
		c.queue_free()
	for k in [MECM.ROOT_META, MECM.GEN_META, MECM.ASSET_META, MECM.LAYER_META]:
		r.remove_meta(k)


## Which asset and kind is picked now - the entry and the knobs that say what it is (Tools > Variants' kind: a ship's
## empire, size and design): edits carry over a rebuild only within the same.
func kind_key() -> String:
	var id := str(m.adapter.get("id", "")) if m else ""
	var vt: Node = m.find_child("ToolTabs", true, false) if m else null
	vt = vt.get_node_or_null("Variants") if vt else null
	if vt != null and vt.has_method("kind"):
		return id + "|" + str(load("res://scripts/world/assets/variants.gd").slug(vt.call("kind")))
	return id


## Whether the build on `r` is of the asset and kind picked now (built before the kind was noted: the asset alone).
func _same_build(r: Node3D) -> bool:
	var built := str(r.get_meta("ec_kind_key", ""))
	if built != "":
		return built == kind_key()
	return str(r.get_meta(load(MECM_PATH).ASSET_META, "")) == str(m.adapter.get("id", ""))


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
	if not is_instance_valid(v.root) or v.root.is_queued_for_deletion():
		v.place_in(ed.model)   # (the old root freed with the scene - a new model, cages replacing the base: a new one)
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


## (a build in, about to replace the base) What's picked noted, to pick again on the new build (your changes to a
## ported look's objects are kept as the scene's recipe: unlink_ecurves, as the view clears).
func before_rebuild() -> void:
	m.view.base_info = info_now()
	# (the generator's parts picked now: picked again on the new build - a property changed keeps them. Nothing picked
	# now while the last build's picks still wait - a drag's builds overlapping, the parts not back yet: those kept)
	var now: Array = []
	if ed and ed.has_method("selected_parts") and m.view.placed():
		for p in ed.selected_parts():
			if is_instance_valid(p) and (p as Node).has_meta(PART_META) and m.view.root.is_ancestor_of(p):
				now.append([str(m.view.root.get_path_to(p)), str((p as Node).get_meta("asset_part", ""))])
			elif is_instance_valid(p) and (p as Node).has_meta("eco") and m.view.root.is_ancestor_of(p):
				now.append(["eco", str(((p as Node).get_meta("eco") as Dictionary).get("id", ""))])   # (an object of the look's: by its id)
	if not now.is_empty() or not picks_pending():
		_was_picked = now


## A rebuild's picks still to be made again (its parts not all back yet).
func picks_pending() -> bool:
	return not _was_picked.is_empty() and (m.view.busy() or m._task >= 0 or m._want)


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
	var by_id := {}
	for p in v.root.find_children("*", "MeshInstance3D", true, false):
		if p.has_meta("eco"):
			by_id[str((p.get_meta("eco") as Dictionary).get("id", ""))] = p
	for w: Array in _was_picked:
		if str(w[0]) == "eco":
			if by_id.has(str(w[1])) and not by_id[str(w[1])] in got:
				got.append(by_id[str(w[1])])
			continue
		var n := v.root.get_node_or_null(NodePath(str(w[0])))
		if not (n is MeshInstance3D and n.has_meta(PART_META) and str(n.get_meta("asset_part", "")) == str(w[1])):
			n = by_part.get(str(w[1])) if str(w[1]) != "" else null
		if n is MeshInstance3D and not n in got:
			got.append(n)
	_was_picked = []
	if not got.is_empty():
		ed.select_parts(got)


## (the build's base is in) A ported look's ECurve model made the scene (MorpheasView left it in meta "ec_pending"): your
## recipe (the scene's before the rebuild, or the file's) applied to the look's model, its layers and objects put under
## the base root (morpheas_ecm.gd build - every object neutral unless the look says so). A look not ported: its meshes
## are reference objects in a "reference" layer (shown, never edited). The picks before the rebuild picked again.
func after_rebuild() -> void:
	var v: MorpheasView = m.view
	if not v.placed():
		return
	var MECM: GDScript = load(MECM_PATH)
	var r: Node3D = v.root
	r.remove_meta("morpheas_loaded")
	var pend: Variant = r.get_meta("ec_pending") if r.has_meta("ec_pending") else null
	r.remove_meta("ec_pending")
	if pend is Dictionary and (pend as Dictionary).get("model") is Dictionary:
		var gen: Dictionary = MECM.stamp_gen(pend["model"], str(m.adapter.get("id", "")))
		load("res://scripts/world/ecurve/ec_model.gd").group_by_kind(gen, current_name())   # (sub-layers of like objects: every look's model)
		var rec: Dictionary = ed.model.get_meta("ec_recipe_keep", {})
		ed.model.remove_meta("ec_recipe_keep")
		r.remove_meta(MECM.LAYER_META)
		var ecm: Dictionary = Recipes.apply_ecm(gen, rec) if not rec.is_empty() else load("res://scripts/world/ecurve/ec_model.gd").copy(gen)
		r.set_meta(MECM.GEN_META, gen)
		r.set_meta(MECM.ASSET_META, str(m.adapter.get("id", "")))
		r.set_meta("ec_kind_key", kind_key())   # (what this build is: unlink_ecurves keeps your edits only for the same)
		var made_cages := bool(ecm.get("cage_made", false))
		ecm.erase("cage_made")
		MECM.build(r, ecm, pend.get("meshes", {}), m.emp if str(m.emp) != "" else "minoa", bool(pend.get("light", false)))
		if made_cages:
			r.set_meta("ec_cage_made", true)   # (the ship's spline cages made on the build's worker: no second design - morpheas.gd _cage_after_build)
		else:
			r.remove_meta("ec_cage_made")
	elif r.get_children().any(func(c): return c.has_meta(PART_META)):
		# (as its code makes it - the user, 2026-12-17: no ECurves till a part's edited: Tab on one makes its ECurve objects -
		# morpheas_ecm.gd adopt_code)
		r.set_meta("ec_kind_key", kind_key())
		MECM.code_scene(r, {"id": str(m.adapter.get("id", "")), "seed": m.seed, "emp": m.emp, "params": (m.params as Dictionary).duplicate(true),
			"title": current_name()})
		var keep: Dictionary = ed.model.get_meta("ec_recipe_keep", {})   # (your edits - kept over a knob turned, or a recipe / variant loaded:
		ed.model.remove_meta("ec_recipe_keep")                             # only the parts they touch made ECurve objects again)
		if not Recipes.is_empty(keep):
			MECM.readopt(MECM.ensure_root(ed), r, keep)
	ed._fill_parts()
	_pick_again()
	base_changed.emit(v.root)


## The header's Revert: the asset as its look makes it, one undo step - every object of the look's put back as
## generated (its override gone: cage, place, state, level), your own objects and layers taken away, the layers' eyes,
## locks, order and weights as the look has them. Which asset it is - its empire, its seed - stays. How many things it put
## back (0: nothing to revert).
func revert_asset() -> int:
	var MECM: GDScript = load(MECM_PATH)
	var r: Node3D = ecm_root()
	if ed == null:
		return 0
	# (the code's own parts moved, turned, scaled or hidden in Object mode: put back where it built them - the user,
	# 2026-12-18: "revert should actually completely revert the asset back to its initial state")
	var n_plain := _revert_code_parts()
	if r == null:
		return n_plain
	if r.has_meta(MECM.CODE_SRC):   # (an asset shown as its code makes it: every part Tab made ECurves made plain again - a build with no recipe)
		var n_conv := 0
		for l in MECM.tree_layers(r):
			n_conv += MECM.objects(l).size()
		if n_conv == 0:
			return n_plain
		var ct: Variant = ed.get("curve_tools")
		if ct != null and ct.get("ec_edit"):
			ct.set_edit_mode(false)
		ed.select_parts([])
		ed.model.set_meta("ec_recipe_load", {})
		m.request_build(0.0)
		return n_conv + n_plain
	if not r.has_meta(MECM.GEN_META):
		return 0
	var rec: Dictionary = MECM.recipe_of(r)
	var n := 0
	for k in ["overrides", "states", "levels", "layers", "weights"]:
		n += (rec.get(k, {}) as Dictionary).size()
	for l in rec.get("added", []):
		n += maxi(1, (l.get("objects", []) as Array).size())
	if n == 0:
		return 0
	var before: Dictionary = MECM.to_ecm(r)
	var gen: Dictionary = r.get_meta(MECM.GEN_META)
	var put := func(ecm: Dictionary):
		var gone: Array = r.get_children().filter(func(c): return MECM.is_layer(c))
		ed.base_parts_gone(gone)
		MECM.build(r, ecm, {}, str(r.get_meta("ec_palette", "minoa")))
		ed.part = null
		ed._fill_parts()
		ed.view.request()
	ed._do("Revert the asset", put.bind(load("res://scripts/world/ecurve/ec_model.gd").copy(gen)), put.bind(before))
	return n


## The code's plain parts ("Made by code") that were moved, turned, scaled or hidden: back as the build made them (their
## CODE_XF), one undo step. A build from before they kept it: made again from the code. How many were put back.
func _revert_code_parts() -> int:
	var MECM: GDScript = load(MECM_PATH)
	if ed == null or ed.model == null:
		return 0
	var items: Array = []
	var unknown := false
	for c in ed.model.find_children("*", "Node3D", true, false):
		if not c.has_meta(MECM.CODE_SRC) or c.is_queued_for_deletion():
			continue
		for mi in (c as Node).find_children("*", "MeshInstance3D", true, false):
			if not mi.has_meta(MECM.CODE_ORDER) or mi.has_meta(MECM.OBJ_META):
				continue
			if not mi.has_meta(MECM.CODE_XF):
				unknown = true
				continue
			var was: Array = mi.get_meta(MECM.CODE_XF)
			if not (mi as Node3D).transform.is_equal_approx(was[0]) or (mi as Node3D).visible != bool(was[1]):
				items.append([mi, (mi as Node3D).transform, (mi as Node3D).visible, was[0], bool(was[1])])
	if items.is_empty():
		if unknown and m != null:   # (built before the parts kept their places: the code builds it again)
			m.request_build(0.0)
			return 1
		return 0
	var put := func(back: bool):
		for it: Array in items:
			var mi: Node3D = it[0]
			if is_instance_valid(mi):
				mi.transform = it[3] if back else it[1]
				mi.visible = it[4] if back else it[2]
		if ed.has_method("_sync_gizmo"):
			ed.call_deferred("_sync_gizmo")
		ed.view.request()
	ed._do("Revert the asset", put.bind(true), put.bind(false), items.map(func(it): return it[0]))
	return items.size()


static func _tris(mesh: Mesh) -> int:
	var n := 0
	for s in mesh.get_surface_count():
		n += int(MorpheasView.mesh_surface_stats(mesh, s)[0])
	return n


## (each frame) The scene's ECurve objects kept meshed as they're edited (morpheas_ecm.gd poll: their jobs in, edits
## noticed - a little at a time).
func poll() -> void:
	if ed != null and is_instance_valid(ed):
		load(MECM_PATH).poll(ed)


## Waited for (Morpheas leaving): the meshing jobs.
func stop() -> void:
	if ed != null and is_instance_valid(ed):
		load(MECM_PATH).drop(ed)
