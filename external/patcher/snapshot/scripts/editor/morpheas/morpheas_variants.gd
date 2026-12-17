extends VBoxContainer
## Tools > Variants (the user, 2026-12-17 - external/reports/variants/design.md): a generated asset's variants - one
## list (the user asked for the simpler form: "one list, the variants"). The asset's code is never changed here.
## The list is the kind shown (the entry plus its kind params: an Athenian fighter): the Original (the code as it is)
## and your variants. Each variant holds its own edits (a recipe of its own, saved as "v<id>" - never shown), its own
## knob values, In game or Stored, and a weight (several In game mix by weight: each copy in the world picks one).
## Buttons: New (from the Original), Save, Save as (asks for a name), Duplicate, Delete; renaming is the Name box itself
## (Enter, or leaving it - no Rename button: the user, 2026-12-17).
## Morpheas's Save (Ctrl+S) on a generated asset is this tab's Save. Made when missing by Morpheas (`ensure`); no
## class_name (live code).

const V := "res://scripts/world/assets/variants.gd"
const MECM := "res://scripts/editor/morpheas/morpheas_ecm.gd"
const FS := 14

var m: Node   # Morpheas
var _list: ItemList
var _name: LineEdit
var _ingame: CheckButton
var _weight: SpinBox
var _head: Label
var _note: Label
var _confirm := {}   # button -> msec its "confirm" lasts till
var _sel := 0        # the variant shown (0: the Original)
var _shown_key := ""


static func ensure(morpheas: Node) -> Node:
	var tabs := morpheas.find_child("ToolTabs", true, false) as TabContainer
	if tabs == null:
		return null
	var t := tabs.get_node_or_null("Variants")
	if t != null and (not ("_name" in t) or int(t.get_meta("layout_v", 0)) != 2):   # (a tab made by older code: made again)
		tabs.remove_child(t)
		t.queue_free()
		t = null
	if t == null:
		t = VBoxContainer.new()
		t.set_script(load("res://scripts/editor/morpheas/morpheas_variants.gd"))
		t.name = "Variants"
		t.set("m", morpheas)
		tabs.add_child(t)
		t.call("_build")
	var ti := t.get_index()
	if tabs.get_tab_title(ti) != "":   # (an icon, like every other tool's tab)
		tabs.set_tab_icon(ti, EditorIcons.get_icon("m_variants"))
		tabs.set_tab_title(ti, "")
		tabs.set_tab_tooltip(ti, EditorIcons.tip("Variants", "", "This asset's variants for the kind shown: each its own edits, In game or Stored, and a weight -\nthe game picks among the In game ones by weight. The code is never changed."))
	t.call("refresh")
	return t


# --- What's open -----------------------------------------------------------------------------------------------------

## The entry: the adapter's source file's name (what the game's builders call it), else its id.
func entry() -> String:
	var a: Dictionary = m.get("adapter") if m and m.get("adapter") is Dictionary else {}
	var src := str(a.get("source", ""))
	return src.get_file().get_basename() if src != "" else str(a.get("id", ""))


## The kind shown: the knobs the adapter's "kind" lists ("emp": its empire) - else the look's KIND_PARAMS - else every
## knob and the empire. The game's builder names the same kind (Variants.pick).
func kind() -> Dictionary:
	var a: Dictionary = m.adapter
	var p: Dictionary = (m.params as Dictionary).duplicate()
	if not (a.get("empires", []) as Array).is_empty():
		p["emp"] = str(m.emp)
	var kp: Variant = a.get("kind") if a.get("kind") is Array else null
	if kp == null and str(a.get("source", "")) != "" and ResourceLoader.exists(str(a["source"])):
		kp = (load(str(a["source"])) as Script).get_script_constant_map().get("KIND_PARAMS")
	return load(V).kind_of(p, kp)


## An asset open that its code makes (shown as the code makes it - no ECurve object needed: since 2026-12-17 the scene
## has none till a part is edited - the user: "the variants tab should never be empty when there is an asset loaded").
func generated() -> bool:
	if m == null or m.get("adapter") == null or (m.adapter as Dictionary).is_empty():
		return false
	var root: Node3D = load(MECM).root_of(m.model.ed) if m.model and m.model.ed else null
	if root != null and root.has_meta(load(MECM).GEN_META):
		return true
	var v: Variant = m.get("view")
	return v != null and is_instance_valid(v.get("root")) and (v.root as Node).has_meta(load(MECM).CODE_SRC)


## The edits on the scene now (a recipe; {} - none).
func edits() -> Dictionary:
	var root: Node3D = load(MECM).root_of(m.model.ed) if m and m.model and m.model.ed else null
	return load(MECM).recipe_of(root) if root else {}


func _list_now() -> Dictionary:
	return load(V).list(entry(), kind())


## A variant's own recipe's name (its edits, never shown: one a variant).
static func _own(id: int) -> String:
	return "v%d" % id


# --- The UI ----------------------------------------------------------------------------------------------------------

func _build() -> void:
	add_theme_constant_override("separation", 6)
	set_meta("layout_v", 2)   # (ensure: a tab of an older layout made again - live code)
	visibility_changed.connect(func(): if is_visible_in_tree(): refresh())   # (shown: up to date)
	_head = _label("", true)
	_head.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_head)
	_list = ItemList.new()
	_list.add_theme_font_size_override("font_size", FS)
	_list.custom_minimum_size = Vector2(0, 160)
	_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_list.tooltip_text = "This kind's Original (the code) and your variants. Pick one to load it. In game ones mix by weight: each copy in the world picks one (always the same one)."
	_list.item_selected.connect(func(i): _pick(int(_list.get_item_metadata(i))))
	add_child(_list)
	var g := GridContainer.new()
	g.columns = 2
	g.add_child(_label("Name"))
	_name = LineEdit.new()
	_name.add_theme_font_size_override("font_size", FS)
	_name.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_name.tooltip_text = "The variant's name. Type a new one: Enter (or clicking away) renames it."
	_name.text_submitted.connect(func(_t): _rename())
	_name.focus_exited.connect(_rename)   # (left with a new name typed: renamed - nothing to do if it's the same)
	g.add_child(_name)
	g.add_child(_label("In game"))
	_ingame = CheckButton.new()
	_ingame.add_theme_font_size_override("font_size", FS)
	_ingame.tooltip_text = "On: used in the game (mixed by weight with the others In game). Off: Stored - kept for later."
	_ingame.toggled.connect(func(on): _set_field("state", "game" if on else "stored"))
	g.add_child(_ingame)
	g.add_child(_label("Weight"))
	_weight = SpinBox.new()
	_weight.min_value = 0.0
	_weight.max_value = 100.0
	_weight.step = 0.1
	_weight.value = 1.0
	_weight.tooltip_text = "How often it's picked against the others In game (2 = twice as often as 1; 0 = never)."
	_weight.value_changed.connect(func(v): _set_field("weight", v))
	g.add_child(_weight)
	add_child(g)
	add_child(_row([
		_button("New", "A new variant from the Original (the code's own objects).", _new),
		_button("Save", "Saves the variant picked: your edits and its knobs. On the Original: a new variant.", save_main),
		_button("Save as", "Your edits and knobs as a new variant - asks for its name.", _save_as_ask)]))
	add_child(_row([
		_button("Duplicate", "A copy of the variant picked (Stored).", _duplicate),
		_button("Delete", "Deletes the variant picked (press twice).", _delete)]))
	_note = _label("")
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(_note)


func _label(t: String, head := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", FS)
	if head:
		l.add_theme_color_override("font_color", NeonTheme.HEAD)
	return l


func _row(bs: Array) -> HBoxContainer:
	var h := HBoxContainer.new()
	for b: Button in bs:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		h.add_child(b)
	return h


func _button(t: String, tip: String, f: Callable) -> Button:
	var b := Button.new()
	b.text = t
	b.tooltip_text = tip
	b.add_theme_font_size_override("font_size", FS)
	b.pressed.connect(f)
	return b


func _say(t: String) -> void:
	if _note:
		_note.text = t
	if m and m.has_method("_say"):
		m.call("_say", t)


## Shown again: the kind's list (kept on the variant picked while it's the same kind).
func refresh() -> void:
	if _list == null or m == null:
		return
	var on := generated()
	for c in get_children():
		if c != _head and c != _note:
			(c as Control).visible = on
	if not on:
		_head.text = "Open a generated asset (Assets) to make its variants."
		return
	var key := entry() + "|" + str(load(V).slug(kind()))
	if key != _shown_key:
		_shown_key = key
		_sel = 0
	var k := kind()
	_head.text = "%s - %s" % [str(m.adapter.get("label", entry())), ", ".join(k.keys().map(func(x): return "%s %s" % [x, k[x]])) if not k.is_empty() else "every kind"]
	var l := _list_now()
	_list.clear()
	_list.add_item("Original (the code)  -  %s" % _state_text(l["original"]))
	_list.set_item_metadata(0, 0)
	for v: Dictionary in l["variants"]:
		_list.add_item("%s  -  %s" % [v["name"], _state_text(v)])
		_list.set_item_metadata(_list.item_count - 1, int(v["id"]))
	for i in _list.item_count:
		if int(_list.get_item_metadata(i)) == _sel:
			_list.select(i)
	_show(l)


func _state_text(v: Dictionary) -> String:
	return ("In game x%s" % str(snappedf(float(v["weight"]), 0.1))) if str(v["state"]) == "game" else "Stored"


## (An action - a pick, New, Save as, Duplicate, Delete) the box let go: the variant picked now's name in it.
func _shown_name() -> void:
	if _name and _name.has_focus():
		_name.release_focus()


func _show(l: Dictionary) -> void:
	var v: Dictionary = l["original"] if _sel == 0 else load(V).find(l, _sel)
	if v.is_empty():
		_sel = 0
		v = l["original"]
	_ingame.set_block_signals(true)
	_weight.set_block_signals(true)
	_ingame.button_pressed = str(v["state"]) == "game"
	_weight.value = float(v["weight"])
	var nm := "Original" if _sel == 0 else str(v["name"])
	if not _name.has_focus() and _name.text != nm:   # (never under your typing: the caret and what you typed kept)
		_name.text = nm
	_name.editable = _sel != 0
	_ingame.set_block_signals(false)
	_weight.set_block_signals(false)


## A press that must come twice within 3 s (deleting).
func _twice(t: String) -> bool:
	var now := Time.get_ticks_msec()
	if int(_confirm.get(t, 0)) > now:
		_confirm.erase(t)
		return true
	_confirm[t] = now + 3000
	_say("Press %s again to confirm." % t)
	return false


## The asset built again with recipe `r` on the code's objects ({} - the code's own).
func _load(r: Dictionary) -> void:
	if m == null or m.model == null or m.model.ed == null:
		return
	m.model.ed.model.set_meta("ec_recipe_load", r)
	m.call("request_build", 0.05)


## The knobs that aren't the kind's (a variant's own).
func _own_params() -> Dictionary:
	var k := kind()
	var out := {}
	for p in m.params:
		if not k.has(str(p)) and not str(p) in ["seed", "pose"]:
			out[p] = m.params[p]
	return out


func _saved_scene() -> void:
	if m and m.model and m.model.ed:
		m.model.ed.dirty = false


# --- The variants ----------------------------------------------------------------------------------------------------

## Variant `id` shown: its knobs set, its edits loaded (0: the Original - the code's own objects).
func _pick(id: int) -> void:
	_shown_name()
	_sel = id
	var l := _list_now()
	_show(l)
	var v: Dictionary = load(V).find(l, id) if id != 0 else {}
	var vp: Dictionary = v.get("params", {})
	for k in vp:
		m.params[k] = vp[k]
	if not vp.is_empty() and m.has_method("_set_param"):
		var k0: String = vp.keys()[0]
		m.call("_set_param", k0, vp[k0])   # (the knobs shown again)
	_load(load(V).recipe(entry(), str(v.get("recipe", ""))) if not v.is_empty() else {})
	_say("Loaded %s." % ("the Original" if id == 0 else str(v["name"])))


## A setting of the variant shown, saved at once (the Original: its state and weight).
func _set_field(key: String, value: Variant) -> void:
	var l := _list_now()
	var v: Dictionary = l["original"] if _sel == 0 else load(V).find(l, _sel)
	if v.is_empty():
		return
	v[key] = value
	load(V).save_list(l)
	refresh()


func _new() -> void:
	_shown_name()
	var l := _list_now()
	var id: int = load(V).add(l, "", "", {})
	load(V).save_list(l)
	_sel = id
	refresh()
	_load({})
	var v: Dictionary = load(V).find(l, id)
	_say("New variant %s, from the Original%s." % [v["name"], " - in the game in its place" if str(v["state"]) == "game" else " (Stored)"])


## Saves the variant shown - your edits (its own recipe) and its knobs. On the Original with edits: a new variant.
## Morpheas's Save (Ctrl+S) on a generated asset comes here.
func save_main() -> void:
	var l := _list_now()
	var r := edits()
	if _sel == 0:
		if Recipes.is_empty(r):
			_say("Nothing changed on the Original to save.")
			return
		_save_as()
		return
	var v: Dictionary = load(V).find(l, _sel)
	if v.is_empty():
		return
	if str(v.get("recipe", "")) == "":
		v["recipe"] = _own(_sel)   # (one saved before keeps its recipe's name)
	load(V).save_recipe(entry(), str(v["recipe"]), r)
	v["params"] = _own_params()
	load(V).save_list(l)
	_saved_scene()
	refresh()
	_say("Saved %s." % v["name"])


## Save as: a small panel asking for the new variant's name (the one shown's + " copy"; Enter / Save, Esc / Cancel).
func _save_as_ask() -> void:
	var l := _list_now()
	var v: Dictionary = load(V).find(l, _sel) if _sel != 0 else {}
	var fill := (str(v["name"]) + " copy") if not v.is_empty() else str(m.adapter.get("label", "Variant")) + " variant"
	var pp := PopupPanel.new()
	pp.name = "VariantNameDialog"
	pp.theme = NeonTheme.build()
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	pp.add_child(box)
	box.add_child(_label("Save as a new variant", true))
	var le := LineEdit.new()
	le.text = fill
	le.custom_minimum_size.x = 360
	le.add_theme_font_size_override("font_size", 16)
	le.tooltip_text = "The new variant's name."
	box.add_child(le)
	var row := HBoxContainer.new()
	var ok := func():
		var t := le.text.strip_edges()
		pp.hide()
		pp.queue_free()
		if t != "":
			_save_as.call_deferred(t)   # (after the panel's gone: the box's name shown, not the focus it gives back)
	var cancel := func():
		pp.hide()
		pp.queue_free()
	le.text_submitted.connect(func(_t): ok.call())
	var bs := _button("Save", "Saves your edits and knobs as a new variant with this name.", ok)
	var bc := _button("Cancel", "Saves nothing.", cancel)
	row.add_child(bs)
	row.add_child(bc)
	box.add_child(row)
	pp.popup_hide.connect(func(): if is_instance_valid(pp): pp.queue_free())
	add_child(pp)
	pp.popup_centered()
	le.grab_focus()
	le.select_all()


func _save_as(nm := "") -> void:
	_shown_name()
	var l := _list_now()
	var id: int = load(V).add(l, nm, "", _own_params())
	var v: Dictionary = load(V).find(l, id)
	v["recipe"] = _own(id)
	load(V).save_recipe(entry(), _own(id), edits())
	load(V).save_list(l)
	_sel = id
	_saved_scene()
	refresh()
	_say("Saved as %s%s." % [v["name"], " - in the game in the Original's place" if str(v["state"]) == "game" else " (Stored)"])


func _duplicate() -> void:
	_shown_name()
	if _sel == 0:
		_say("The Original is the code itself: New makes a variant from it.")
		return
	var l := _list_now()
	var from: Dictionary = load(V).find(l, _sel)
	var id: int = load(V).duplicate_variant(l, _sel)
	var v: Dictionary = load(V).find(l, id)
	v["recipe"] = _own(id)
	load(V).save_recipe(entry(), _own(id), load(V).recipe(entry(), str(from.get("recipe", ""))))   # (its own copy of the edits)
	load(V).save_list(l)
	_sel = id
	refresh()
	_say("Duplicated as %s (Stored)." % v["name"])


func _rename() -> void:
	var to := _name.text.strip_edges()
	var l := _list_now()
	if _sel == 0 or to == "" or to == str(load(V).find(l, _sel).get("name", "")):
		return   # (nothing typed - or the Original: not renamed, its box isn't editable)
	load(V).rename_variant(l, _sel, to)
	load(V).save_list(l)
	refresh()
	_say("Renamed to %s." % load(V).find(l, _sel)["name"])


func _delete() -> void:
	_shown_name()
	if _sel == 0:
		_say("The Original is the code itself: it can't be deleted (switch In game off to keep it out of the game).")
		return
	if not _twice("Delete"):
		return
	var l := _list_now()
	var v: Dictionary = load(V).find(l, _sel)
	var n := str(v["name"])
	load(V).delete_variant(l, _sel)
	load(V).save_list(l)
	if str(v.get("recipe", "")) != "":
		load(V).delete_recipe(entry(), str(v["recipe"]))
	_sel = 0
	refresh()
	_load({})
	_say("Deleted %s." % n)
