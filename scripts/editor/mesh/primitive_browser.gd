extends VBoxContainer
## The ECurves editor's Primitives tab: two subtabs of icons - **ECurves** (CurveTools.CURVE_PRIMS: ECurve
## solids, each made of its edges) and **Mesh** (MeshEditor.MESH_PRIMS: mesh objects, edited as meshes - Tab:
## their vertices, edges and faces). Double-click one to add it to the open object, or drag it into the view
## (where it's dropped).

var ct: Node   # the curve tools
var list: ItemList        # the ECurve primitives
var mesh_list: ItemList   # the mesh primitives
var tabs: TabBar


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	tabs = TabBar.new()
	tabs.name = "PrimTabs"
	tabs.focus_mode = Control.FOCUS_NONE
	tabs.clip_tabs = true
	tabs.add_theme_font_size_override("font_size", 14)
	tabs.add_tab("ECurves")
	tabs.add_tab("Mesh")
	tabs.set_tab_tooltip(0, "ECurve objects: each made of its edges - reshape them and it follows.")
	tabs.set_tab_tooltip(1, "Mesh objects: edited as meshes - Tab: their vertices, edges and faces (extrude, inset, knife...).")
	add_child(tabs)
	list = _list("Primitives", ct.CURVE_PRIMS, false)
	mesh_list = _list("MeshPrimitives", ct.ed.MESH_PRIMS, true)
	tabs.tab_changed.connect(func(i): show_sub(i))
	show_sub(0)


## The subtab shown: 0 ECurves, 1 Mesh.
func show_sub(i: int) -> void:
	if tabs.current_tab != i:
		tabs.current_tab = i
	list.visible = i == 0
	mesh_list.visible = i == 1


func _list(nm: String, prims: Array, meshes: bool) -> ItemList:
	var l := ItemList.new()
	l.name = nm
	l.size_flags_vertical = Control.SIZE_EXPAND_FILL
	l.focus_mode = Control.FOCUS_NONE
	l.max_columns = 0
	l.icon_mode = ItemList.ICON_MODE_TOP
	l.fixed_column_width = 96
	l.fixed_icon_size = Vector2i(40, 40)
	l.add_theme_font_size_override("font_size", 14)
	l.tooltip_text = ""
	add_child(l)
	for d in prims:
		var i := l.add_item(str(d[2]), EditorIcons.get_icon(str(d[1])))
		l.set_item_metadata(i, str(d[0]))
		l.set_item_tooltip(i, EditorIcons.tip(str(d[2]), "double-click / drag", str(d[3]) + ("\nA mesh object: Tab edits its vertices, edges and faces - extrude, inset, knife..." if meshes else "\nAn ECurve object: reshape its edges and it follows.")))
	l.item_activated.connect(func(i):
		var k := str(l.get_item_metadata(i))
		if meshes:
			ct.ed.add_primitive(k, Vector3.ZERO)   # (on the ground at the middle, as the ECurve primitives)
		else:
			ct.add_curve_primitive(k))
	l.set_drag_forwarding(func(at: Vector2) -> Variant:
		var i := l.get_item_at_position(at, true)
		if i < 0:
			return null
		var lb := Label.new()
		lb.text = l.get_item_text(i)
		l.set_drag_preview(lb)
		return {("mesh_prim" if meshes else "ecurve_prim"): str(l.get_item_metadata(i))}, Callable(), Callable())
	return l
