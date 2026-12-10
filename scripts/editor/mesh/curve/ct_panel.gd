@abstract
extends "res://scripts/editor/mesh/curve/ct_view.gd"
## CurveTools 6/6 - the ECurves tab (what's selected, in words; the tools are on the toolbar - ec_actions' registry),
## parts (groups) and renaming (Morpheas's Tools > Layers holds the model's tree since 2026-12-10).


## (gone 2026-12-10: the overview's tree - Morpheas's Tools > Layers shows the model's layers and objects; a no-op for
## its callers till they're gone)
func _fill_tree() -> void:
	pass


## The model's parts (groups), in tree order.
func groups() -> Array:
	if ed == null or ed.model == null:
		return []
	return ed.model.find_children("*", "Node3D", true, false).filter(func(n): return is_group(n))


## F2: the selected layer's or object's row renamed - in Morpheas's Tools > Layers (the overview is gone, 2026-12-10).
func rename_selected() -> void:
	var lt: Node = ed.host.find_child("Layers", true, false) if ed and ed.host else null
	if lt and lt.has_method("rename_selected"):
		lt.call("rename_selected")


## The ECurves tab's contents: what's selected and what the mouse does with it (the tools: the toolbar's buttons,
## their keys - ec_actions.gd).
func build_panel(box: VBoxContainer) -> void:
	box.add_child(EditorIcons.tipped(UI.section("ECURVES"), EditorIcons.tip("ECurves", "", "ECurve objects: every face a quad, every edge a curve (straight, arc, Bezier, auto-smooth).\nTab: Edit mode (1 / 2 / 3 / 4: vertices, edges, faces, auto). The tools are on the toolbar.")))
	_info = UI.label("", 14, UI.TEXT_DIM)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	box.add_child(_info)
	_panel_btns["w_info"] = _info
	_refresh_panel()
