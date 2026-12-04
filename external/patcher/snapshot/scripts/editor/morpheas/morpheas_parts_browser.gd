class_name MorpheasPartsBrowser
extends VBoxContainer
## The asset browser's Parts tab: every generated asset's parts (AssetParts - a ship's hull, cockpit, wings,
## engines; an animal's body, head, legs...) one by one, by category (the drop-down; a search), to put together
## freely: double-click one to add it to the scene, or drag it into the view - where it's dropped, snapped onto a
## socket of its kind if one's near (AssetParts.snap: its joint onto theirs, no gap). Each is made by its asset's
## generator (on a worker) and keeps its own properties (the Properties tab, when it's selected).

signal add_part(entry: Dictionary, at: Vector3)

var _cat: OptionButton
var _find: LineEdit
var list: ItemList
var _all: Array = []          # [{adapter, source, part, label, category, asset}]
var _adapters: Array = []
var thumbs: MorpheasThumbs    # (each part's turntable: MorpheasParts sets it)


func _init() -> void:
	name = "PartsBrowser"
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 3)
	var row := HBoxContainer.new()
	_cat = OptionButton.new()
	_cat.name = "Category"
	_cat.focus_mode = Control.FOCUS_NONE
	_cat.add_theme_font_size_override("font_size", 14)
	_cat.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cat.tooltip_text = EditorIcons.tip("Category", "", "The kind of part shown: a ship's wings, an animal's legs... or every part.")
	_cat.item_selected.connect(func(_i): _fill())
	row.add_child(_cat)
	add_child(row)
	_find = LineEdit.new()
	_find.placeholder_text = "Find a part..."
	_find.add_theme_font_size_override("font_size", 14)
	_find.tooltip_text = EditorIcons.tip("Find a part", "", "Narrows the list to the parts whose name or asset has these words.")
	_find.text_changed.connect(func(_t): _fill())
	add_child(_find)
	list = ItemList.new()
	list.name = "Parts"
	list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	list.focus_mode = Control.FOCUS_NONE
	list.add_theme_font_size_override("font_size", 14)
	list.fixed_icon_size = Vector2i(56, 56)   # (its turntable, as the Generated tab's)
	list.item_activated.connect(func(i): add_part.emit(_all[int(list.get_item_metadata(i))], Vector3.INF))
	list.set_drag_forwarding(func(at: Vector2) -> Variant:
		var i := list.get_item_at_position(at, true)
		if i < 0:
			return null
		var lb := Label.new()
		lb.text = list.get_item_text(i)
		list.set_drag_preview(lb)
		return {"asset_part": _all[int(list.get_item_metadata(i))]}, Callable(), Callable())
	add_child(list)


## The parts of `adapters` (Morpheas's assets: those whose generator has PARTS).
func set_adapters(adapters: Array) -> void:
	_adapters = adapters
	_all.clear()
	var cats := {}
	for a: Dictionary in adapters:
		var src := str(a.get("source", ""))
		if src == "" or not ResourceLoader.exists(src) or a.get("custom", false):
			continue
		var s: Variant = load(src)
		if not s is Script:
			continue
		var own: Variant = AssetProps.source_of(s)
		if own is Script and (own as Script).resource_path != src:
			continue   # (parts borrowed - a ship's insides have its hull's: listed under the asset they're of)
		for p in AssetParts.of(s):
			if not (p is Array and p.size() >= 4):
				continue
			var ents: Array = p[4] if p.size() > 4 and p[4] is Array else []
			if ents.is_empty():
				_all.append({"adapter": str(a["id"]), "source": src, "part": str(p[0]), "label": str(p[1]), "category": str(p[2]), "asset": str(a.get("label", a["id"]))})
			for en in ents:   # (a kind of several entities: each kind of entity its own entry - "Fittings: leg")
				_all.append({"adapter": str(a["id"]), "source": src, "part": "%s#%s" % [str(p[0]), str(en)], "label": "%s: %s" % [str(p[1]), str(en)], "category": str(p[2]), "asset": str(a.get("label", a["id"]))})
			cats[str(p[2])] = true
	var was := _cat.get_item_text(_cat.selected) if _cat.selected >= 0 else ""
	_cat.clear()
	_cat.add_item("Every part")
	var names := cats.keys()
	names.sort()
	for c in names:
		_cat.add_item(c)
	for i in _cat.item_count:
		if _cat.get_item_text(i) == was:
			_cat.select(i)
	_fill()


## Entry `e`'s turntable's key.
static func key_of(e: Dictionary) -> String:
	return "part|%s|%s|%s" % [str(e["adapter"]), str(e["part"]), MorpheasThumbs.stamp(str(e["source"]))]


func _fill() -> void:
	if thumbs and not list.has_meta("turntables"):
		list.set_meta("turntables", true)
		thumbs.attach(list, func(i): return key_of(_all[int(i)]) if i != null and int(i) < _all.size() else "")
	if thumbs:
		thumbs.clear_queue(list)
	list.clear()
	var cat := _cat.get_item_text(_cat.selected) if _cat.selected > 0 else ""
	var words := _find.text.strip_edges().to_lower()
	for i in _all.size():
		var e: Dictionary = _all[i]
		if cat != "" and str(e["category"]) != cat:
			continue
		var txt := "%s - %s" % [str(e["label"]), str(e["asset"])]
		if words != "" and not words in txt.to_lower():
			continue
		var k := list.add_item(txt, EditorIcons.get_icon("generated"))
		list.set_item_metadata(k, i)
		var ad := MorpheasAdapters.find(_adapters, str(e["adapter"]))
		if thumbs and not ad.is_empty():   # (that part alone, turning)
			var pid := str(e["part"])
			thumbs.icon(list, k, key_of(e), func(): return MorpheasThumbs.make(ad, null, {}, pid))
		list.set_item_tooltip(k, EditorIcons.tip(txt, "double-click / drag", "A part of %s (%s): drag it into the view - it snaps onto a socket of its kind there -\nor double-click it to add it. Selected, its properties are in the Properties tab." % [str(e["asset"]), str(e["category"])]))


func count() -> int:
	return list.item_count
