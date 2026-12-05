class_name MorpheasInspect
extends VSplitContainer
## Morpheas's inspector: what the build made, as a tree - its nodes (mesh
## instances, multimeshes, an animal's parts, a station's), each mesh's surfaces
## and their materials - and the picked one's properties, live: its transform; its
## mesh (triangles, vertices, surfaces, levels of detail, bounds); its material (a
## shader's parameters, a standard material's colours and numbers); and the
## generator's own knobs - the adapter's params and the script's constants. Every
## value can be edited in place (Enter): a transform or a material applies to the
## preview at once (a material the game shares is copied first - the game's own
## stays as it is); a param rebuilds; a constant rewrites its literal in the code
## (one undo step - the code stays the truth) and so rebuilds. Ctrl+click a node
## or a surface: the line of code that made it (the build's trace). While the
## debugger is paused, the paused build's mesh so far is listed on top.
## The look is DevInspector's (the developer menu's Inspector): a node tree over a
## two-column property tree.
## A skeleton lists its bones (as their tree: each under its parent). A bone picked -
## here or by its joint in the preview - shows its name, its parent, its rest position
## (where the code's BONES has it: an edit rewrites that row - read-only for a model
## made in Blender) and its live pose (local and in the model, updated as it moves).

signal node_picked(n: Node)
signal param_edited(key: String, value: Variant)
signal const_edited(name: String, value: Variant)
signal jump_to_maker(n: Node, surface: int)
signal bone_selected(sk: Skeleton3D, bone: int)
signal bone_edited(sk: Skeleton3D, bone: int, rest: Vector3)
## A material's shader file, its texture shown in 2D, a texture to swap, a value to write back (MorpheasShader).
signal shader_open(path: String)
signal texture_view(tex: Texture, name: String, shader: String)
signal texture_swap(kind: String, name: String)
signal write_back(kind: String, name: String, value: Variant)

var view: MorpheasView
## The open ECurve model's root (ECurves' - Morpheas sets it): its solids listed too, not only a generator's build.
var model_of := Callable()
var nodes: Tree
var props: Tree
var target: Object = null          # the node (or material) inspected
var surface := -1                  # its surface, when a surface is picked
var _params: Dictionary = {}       # the adapter's knobs now
var _param_defs: Array = []
var _consts := {}                  # the compiled script's constants: name -> value
var _partial := {}                 # the paused build: {name, tris}
## The picked bone (of `target`, a Skeleton3D; -1 none).
var bone := -1
## Its rest position rewrites the code (the source has a BONES const).
var bones_editable := false
var _pose_items := {}              # the live pose's rows: key -> TreeItem
var _t_pose := 0.0
## Where a material's value is written back: (kind, name, material) -> [ok, where / why not] (Morpheas's).
var home_of: Callable
enum { BTN_SAVE = 1, BTN_VIEW, BTN_SWAP, BTN_OPEN }


func _ready() -> void:
	split_offset = 150
	nodes = Tree.new()
	nodes.name = "BuildTree"
	nodes.hide_root = true
	nodes.custom_minimum_size.y = 90
	nodes.add_theme_font_size_override("font_size", 14)
	nodes.add_theme_constant_override("v_separation", 0)
	nodes.add_theme_constant_override("item_margin", 12)
	nodes.tooltip_text = EditorIcons.tip("What was built", "Ctrl+click", "The preview's nodes, their meshes' surfaces and materials. Click one to inspect it;\nCtrl+click: the line of code that made it.")
	nodes.item_selected.connect(_on_node_selected)
	nodes.item_mouse_selected.connect(func(_p, _b):
		if Input.is_key_pressed(KEY_CTRL):
			_ctrl_pick())
	add_child(nodes)
	props = Tree.new()
	props.name = "Properties"
	props.columns = 2
	props.hide_root = true
	props.column_titles_visible = false   # (its sections say what's what: no header row)
	props.set_column_expand_ratio(0, 2)
	props.set_column_expand_ratio(1, 3)
	props.add_theme_font_size_override("font_size", 14)
	props.add_theme_font_size_override("title_button_font_size", 14)
	props.add_theme_constant_override("v_separation", 0)
	props.add_theme_constant_override("item_margin", 12)
	props.custom_minimum_size.y = 120
	props.tooltip_text = EditorIcons.tip("Properties", "Enter", "The picked node's transform, mesh and material, and the generator's knobs and constants.\nDouble-click a value to edit it: it applies at once (a constant is rewritten in the code).")
	props.item_edited.connect(_on_prop_edited)
	props.button_clicked.connect(_on_prop_button)
	props.item_activated.connect(func():
		var it := props.get_selected()
		if it and it.is_editable(1):
			props.edit_selected(true))
	add_child(props)


# --- The tree of what was built -------------------------------------------------------------

## The build shown (its nodes again), the generator's knobs and constants.
func refresh(params: Dictionary, param_defs: Array, consts: Dictionary) -> void:
	_params = params
	_param_defs = param_defs
	_consts = consts
	nodes.clear()
	var r := nodes.create_item()
	if not _partial.is_empty():
		var p := nodes.create_item(r)
		p.set_text(0, "Paused build: %s, %d triangles so far" % [str(_partial.get("name", "")), int(_partial.get("tris", 0))])
		p.set_custom_color(0, EditorIcons.GREEN)
		p.set_metadata(0, null)
	var g := nodes.create_item(r)
	g.set_text(0, "Generator")
	g.set_custom_color(0, NeonTheme.HEAD)
	g.set_metadata(0, "generator")
	var mdl: Node = model_of.call() if model_of.is_valid() else null
	var gen_in := view != null and is_instance_valid(view.root) and (mdl == null or not is_instance_valid(mdl) or mdl.is_ancestor_of(view.root))
	g.visible = gen_in or mdl == null   # (a model of yours: no generator row)
	if gen_in:   # (a generator's build in the open model - not one left from before it opened)
		for c in view.root.get_children():
			if c.has_meta("morpheas_part"):   # (the generator's: not what you added to its collection)
				_add_node(r, c, 0)
	if mdl and is_instance_valid(mdl):
		for c in mdl.get_children():
			if view and c == view.root:
				continue   # (the generator's collection: listed above)
			if c is Node3D:
				_add_node(r, c, 0)   # (the model's own solids and collections)
	if (target == null or not is_instance_valid(target)) and g.visible:
		g.select(0)
	show_props()


func _add_node(parent: TreeItem, n: Node, depth: int) -> void:
	if depth > 6 or not is_instance_valid(n):
		return
	var it := nodes.create_item(parent)
	var label := "%s  · %s" % [str(n.name), n.get_class()]
	it.set_text(0, label)
	it.set_metadata(0, [n, -1])
	it.collapsed = depth > 0
	var mesh := _mesh_of(n)
	if mesh:
		for s in mesh.get_surface_count():
			var st := MorpheasView.mesh_surface_stats(mesh, s)
			var si := nodes.create_item(it)
			var mat := _mat_of(n, s)
			si.set_text(0, "surface %d - %d tris%s" % [s, st[0], ("  · " + _mat_name(mat)) if mat else ""])
			si.set_metadata(0, [n, s])
			si.set_custom_color(0, NeonTheme.INFO)
	if n is Skeleton3D:
		_add_bones(it, n as Skeleton3D)
	var kids := n.get_children()
	for c in kids.slice(0, 200):
		_add_node(it, c, depth + 1)
	if kids.size() > 200:
		nodes.create_item(it).set_text(0, "... %d more" % (kids.size() - 200))
	if target == n and surface < 0:
		it.select(0)


## A skeleton's bones under its item, each under its parent's.
func _add_bones(parent: TreeItem, sk: Skeleton3D) -> void:
	var items := {}
	var b := nodes.create_item(parent)
	b.set_text(0, "Bones (%d)" % sk.get_bone_count())
	b.set_custom_color(0, NeonTheme.HEAD)
	b.set_metadata(0, null)
	b.collapsed = false
	for i in sk.get_bone_count():
		var p := sk.get_bone_parent(i)
		var it := nodes.create_item(items.get(p, b))
		it.set_text(0, sk.get_bone_name(i))
		it.set_custom_color(0, NeonTheme.INFO)
		it.set_metadata(0, {"sk": sk, "bone": i})
		items[i] = it
		if target == sk and bone == i:
			it.select(0)


static func _mesh_of(n: Node) -> Mesh:
	if n is MeshInstance3D:
		return (n as MeshInstance3D).mesh
	if n is MultiMeshInstance3D and (n as MultiMeshInstance3D).multimesh:
		return (n as MultiMeshInstance3D).multimesh.mesh
	return null


static func _mat_of(n: Node, s: int) -> Material:
	var g := n as GeometryInstance3D
	if g == null:
		return null
	if g.material_override:
		return g.material_override
	if g is MeshInstance3D and (g as MeshInstance3D).get_surface_override_material(s):
		return (g as MeshInstance3D).get_surface_override_material(s)
	var m := _mesh_of(n)
	return m.surface_get_material(s) if m and s < m.get_surface_count() else null


static func _mat_name(m: Material) -> String:
	if m is ShaderMaterial and (m as ShaderMaterial).shader:
		return str(m.get_meta("morpheas_shader_path", (m as ShaderMaterial).shader.resource_path)).get_file()
	return m.get_class()


func _on_node_selected() -> void:
	var it := nodes.get_selected()
	if it == null:
		return
	var md: Variant = it.get_metadata(0)
	if view and is_instance_valid(target) and target is Node:
		view.outline(target, false)
	bone = -1
	if (md is Dictionary and not is_instance_valid(md.get("sk"))) or (md is Array and not is_instance_valid(md[0])):
		md = null   # (a row of a scene gone since - the model opened again: nothing picked)
	if md is Dictionary:   # (a bone)
		target = md["sk"]
		surface = -1
		bone = int(md["bone"])
		bone_selected.emit(target, bone)
	elif md is Array:
		target = md[0]
		surface = int(md[1])
		if view:
			view.outline(target, true)
		node_picked.emit(target)
	else:
		target = null
		surface = -1
	show_props()


## A node picked in the preview: selected here too.
func select(n: Node, s := -1) -> void:
	target = n
	surface = s
	bone = -1
	_select_item(nodes.get_root(), n, s)
	show_props()


## A bone picked (its joint in the preview): selected here, its properties shown.
func select_bone(sk: Skeleton3D, i: int) -> void:
	target = sk
	surface = -1
	bone = i
	_select_bone_item(nodes.get_root(), sk, i)
	show_props()


func _select_bone_item(it: TreeItem, sk: Skeleton3D, i: int) -> bool:
	if it == null:
		return false
	var md: Variant = it.get_metadata(0)
	if md is Dictionary and md.get("sk") == sk and int(md.get("bone", -1)) == i:
		nodes.set_block_signals(true)
		var p := it.get_parent()
		while p:
			p.collapsed = false
			p = p.get_parent()
		it.select(0)
		nodes.scroll_to_item(it)
		nodes.set_block_signals(false)
		return true
	for c in it.get_children():
		if _select_bone_item(c, sk, i):
			return true
	return false


func _select_item(it: TreeItem, n: Node, s: int) -> bool:
	if it == null:
		return false
	var md: Variant = it.get_metadata(0)
	if md is Array and md[0] == n and int(md[1]) == s:
		nodes.set_block_signals(true)
		var p := it.get_parent()
		while p:
			p.collapsed = false
			p = p.get_parent()
		it.select(0)
		nodes.scroll_to_item(it)
		nodes.set_block_signals(false)
		return true
	for c in it.get_children():
		if _select_item(c, n, s):
			return true
	return false


func _ctrl_pick() -> void:
	var it := nodes.get_selected()
	if it and it.get_metadata(0) is Array:
		var md: Array = it.get_metadata(0)
		jump_to_maker.emit(md[0], int(md[1]))


## The paused build's partial state on top of the tree ({} none).
func set_partial(info: Dictionary) -> void:
	_partial = info
	refresh(_params, _param_defs, _consts)


# --- Properties ----------------------------------------------------------------------------

func show_props() -> void:
	props.clear()
	_pose_items.clear()
	var r := props.create_item()
	if is_instance_valid(target) and target is Skeleton3D and bone >= 0 and bone < (target as Skeleton3D).get_bone_count():
		_bone_props(r, target, bone)
	if is_instance_valid(target) and target is Node:
		_node_props(r, target)
	_generator_props(r)


## A bone's name, parent, rest position (editable where the code has it) and live pose.
func _bone_props(r: TreeItem, sk: Skeleton3D, i: int) -> void:
	var s := _section(r, "Bone: %s" % sk.get_bone_name(i) + ("" if bones_editable else "  (made in Blender: read-only)"))
	_prop(s, "name", sk.get_bone_name(i), null, false)
	_prop(s, "index", i, null, false)
	var p := sk.get_bone_parent(i)
	_prop(s, "parent", sk.get_bone_name(p) if p >= 0 else "(none: the root)", null, false)
	_prop(s, "rest position (BONES)" if bones_editable else "rest position", sk.get_bone_global_rest(i).origin, ["bone_rest", i], bones_editable)
	_prop(s, "rest (from its parent)", sk.get_bone_rest(i).origin, null, false)
	var l := _section(r, "Pose now")
	for k in ["position", "rotation_degrees", "in the model"]:
		_pose_items[k] = _prop(l, k, _pose_value(sk, i, k), null, false)


static func _pose_value(sk: Skeleton3D, i: int, k: String) -> Variant:
	match k:
		"position":
			return sk.get_bone_pose_position(i)
		"rotation_degrees":
			var e := sk.get_bone_pose_rotation(i).get_euler()
			return Vector3(rad_to_deg(e.x), rad_to_deg(e.y), rad_to_deg(e.z))
	return sk.get_bone_global_pose(i).origin


func _process(delta: float) -> void:
	_t_pose -= delta
	if _t_pose > 0.0 or _pose_items.is_empty() or not is_visible_in_tree():
		return
	_t_pose = 0.15   # (the live pose's rows, a few times a second - edited in place, nothing rebuilt)
	if not is_instance_valid(target) or not target is Skeleton3D or bone < 0:
		return
	for k in _pose_items:
		var it: TreeItem = _pose_items[k]
		it.set_text(1, _text(_pose_value(target, bone, k)))


func _section(r: TreeItem, title: String) -> TreeItem:
	var s := props.create_item(r)
	s.set_text(0, title)
	s.set_custom_color(0, NeonTheme.HEAD)
	s.set_selectable(1, false)
	s.set_expand_right(0, true)   # (its title runs on over the empty value column)
	return s


func _prop(parent: TreeItem, name: String, v: Variant, md: Variant, editable := true) -> TreeItem:
	var it := props.create_item(parent)
	it.set_text(0, name)
	it.set_text(1, _text(v))
	it.set_metadata(0, md)
	it.set_metadata(1, v)
	var ok := editable and typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_STRING_NAME, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3, TYPE_VECTOR2I, TYPE_VECTOR3I]
	it.set_editable(1, ok)
	it.set_custom_color(1, NeonTheme.INFO if typeof(v) in [TYPE_INT, TYPE_FLOAT] else (v if v is Color else NeonTheme.TEXT))
	if v is Color:
		it.set_custom_color(1, (v as Color).lerp(Color.WHITE, 0.2))
	return it


static func _text(v: Variant) -> String:
	match typeof(v):
		TYPE_FLOAT:
			return str(snappedf(v, 0.0001))
		TYPE_VECTOR3:
			return "(%s, %s, %s)" % [snappedf(v.x, 0.001), snappedf(v.y, 0.001), snappedf(v.z, 0.001)]
		TYPE_COLOR:
			var c: Color = v
			return "(%s, %s, %s, %s)" % [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001), snappedf(c.a, 0.001)]
		TYPE_STRING:
			return "\"%s\"" % v
	return MorpheasDebugPanel.brief(v)


func _node_props(r: TreeItem, n: Node) -> void:
	var s := _section(r, "Node: %s" % n.name)
	_prop(s, "class", n.get_class(), null, false)
	if n is Node3D:
		var n3 := n as Node3D
		_prop(s, "position", n3.position, ["node", "position"])
		_prop(s, "rotation_degrees", n3.rotation_degrees, ["node", "rotation_degrees"])
		_prop(s, "scale", n3.scale, ["node", "scale"])
		_prop(s, "visible", n3.visible, ["node", "visible"])
	var mesh := _mesh_of(n)
	if mesh:
		var ms := _section(r, "Mesh")
		var tris := 0
		var verts := 0
		var lods := 0
		for i in mesh.get_surface_count():
			var st := MorpheasView.mesh_surface_stats(mesh, i)
			tris += st[0]
			verts += st[1]
			var d := RenderingServer.mesh_get_surface(mesh.get_rid(), i)
			lods = maxi(lods, (d.get("lods", []) as Array).size())
		_prop(ms, "triangles", tris, null, false)
		_prop(ms, "vertices", verts, null, false)
		_prop(ms, "surfaces", mesh.get_surface_count(), null, false)
		_prop(ms, "levels of detail", lods, null, false)
		var b := mesh.get_aabb()
		_prop(ms, "bounds (size)", b.size, null, false)
		_prop(ms, "bounds (from)", b.position, null, false)
		var dn: Node = n.get_meta("morpheas_draw") if n.has_meta("morpheas_draw") and is_instance_valid(n.get_meta("morpheas_draw")) else n
		if dn is MultiMeshInstance3D:   # (a part carried: its one-instance MultiMesh's data)
			var mm := (dn as MultiMeshInstance3D).multimesh
			_prop(ms, "instances", mm.instance_count, null, false)
			if mm.use_custom_data and mm.instance_count > 0:
				_prop(ms, "instance custom", mm.get_instance_custom_data(0), ["custom"])
		var mat := _mat_of(n, maxi(surface, 0))
		if mat:
			_material_props(r, mat)


func _material_props(r: TreeItem, mat: Material) -> void:
	var s := _section(r, "Material: " + _mat_name(mat) + ("  (a copy for the preview)" if mat.has_meta("morpheas_copy") else ""))
	if mat is ShaderMaterial and (mat as ShaderMaterial).shader:
		var sm := mat as ShaderMaterial
		var path := str(sm.get_meta("morpheas_shader_path", sm.shader.resource_path))
		if path != "":   # (its shader file: opens in the code editor, live)
			var f := _prop(s, "shader", path.trim_prefix("res://"), null, false)
			f.set_custom_color(1, NeonTheme.HEAD)
			f.add_button(1, EditorIcons.get_icon("open"), BTN_OPEN, false, EditorIcons.tip("Open the shader", "", "Its code in the editor: edits apply to the preview live."))
			f.set_metadata(1, path)
		for u in sm.shader.get_shader_uniform_list():
			var name := str(u["name"])
			var v: Variant = sm.get_shader_parameter(name)
			if v == null:
				v = RenderingServer.shader_get_parameter_default(sm.shader.get_rid(), name)
			var it := _prop(s, name, v, ["shader", name], typeof(v) != TYPE_OBJECT)
			_value_buttons(it, "shader", name, v, int(u.get("type", 0)) == TYPE_OBJECT, mat)
	elif mat is BaseMaterial3D:
		for k in ["albedo_color", "albedo_texture", "metallic", "roughness", "emission_enabled", "emission", "emission_energy_multiplier", "vertex_color_use_as_albedo", "transparency"]:
			var it := _prop(s, k, mat.get(k), ["std", k])
			_value_buttons(it, "std", k, mat.get(k), k.ends_with("_texture"), mat)


## A material's row: a texture's thumbnail, and its buttons - look at it in 2D, swap it; write the
## value back where it comes from (or, greyed, why it can't be: live only).
func _value_buttons(it: TreeItem, kind: String, name: String, v: Variant, sampler: bool, mat: Material) -> void:
	if sampler or v is Texture:
		it.set_text(1, _tex_text(v))
		if v is Texture2D:
			it.set_icon(1, v)
			it.set_icon_max_width(1, 40)
		if v is Texture:
			it.add_button(1, EditorIcons.get_icon("visible"), BTN_VIEW, false, EditorIcons.tip("Look at it", "", "The texture in the 2D preview: zoom, tiling, channels."))
		it.add_button(1, EditorIcons.get_icon("picker"), BTN_SWAP, false, EditorIcons.tip("Swap the texture", "", "Another of the project's textures, or a procedural one, on the preview's copy."))
	var home: Array = home_of.call(kind, name, mat) if home_of.is_valid() else [false, "nothing to write into"]
	it.add_button(1, EditorIcons.get_icon("save"), BTN_SAVE, not bool(home[0]), EditorIcons.tip("Write it back" if home[0] else "Live only", "",
		("Writes the value now into %s (one undo step)." % home[1]) if home[0] else "Not saved: %s." % home[1]))
	if not home[0]:
		it.set_custom_color(0, Color(UI.TEXT_DIM, 0.75))


static func _tex_text(v: Variant) -> String:
	if v is Texture3D:
		return "3D %d x %d x %d" % [(v as Texture3D).get_width(), (v as Texture3D).get_height(), (v as Texture3D).get_depth()]
	if v is Texture2D:
		var p := (v as Texture).resource_path
		return "%d x %d%s" % [(v as Texture2D).get_width(), (v as Texture2D).get_height(), ("  " + p.get_file()) if p != "" and not p.contains("::") else ""]
	return "none"


func _on_prop_button(it: TreeItem, _col: int, id: int, _mb: int) -> void:
	var md: Variant = it.get_metadata(0)
	match id:
		BTN_OPEN:
			shader_open.emit(str(it.get_metadata(1)))
		BTN_VIEW:
			if it.get_metadata(1) is Texture and md is Array:
				var m := _mat_of(target, maxi(surface, 0)) if is_instance_valid(target) and target is Node else null
				var sp := str(m.get_meta("morpheas_shader_path", (m as ShaderMaterial).shader.resource_path)) if m is ShaderMaterial and (m as ShaderMaterial).shader else ""
				texture_view.emit(it.get_metadata(1), str(md[1]), sp)
		BTN_SWAP:
			if md is Array:
				texture_swap.emit(str(md[0]), str(md[1]))
		BTN_SAVE:
			if md is Array:
				write_back.emit(str(md[0]), str(md[1]), it.get_metadata(1))


func _generator_props(r: TreeItem) -> void:
	if not _param_defs.is_empty():
		var s := _section(r, "Generator's params")
		for d in _param_defs:
			var k := str(d[0])
			var it := _prop(s, k, _params.get(k, d[1]), ["param", k])
			if d.size() >= 3 and d[2] is Array:
				it.set_tooltip_text(1, "one of: " + ", ".join((d[2] as Array).map(func(x): return str(x))))
	if not _consts.is_empty():
		var c := _section(r, "Script's constants (edits rewrite the code)")
		for k in _consts:
			var v: Variant = _consts[k]
			if typeof(v) in [TYPE_INT, TYPE_FLOAT, TYPE_BOOL, TYPE_STRING, TYPE_COLOR, TYPE_VECTOR2, TYPE_VECTOR3]:
				_prop(c, str(k), v, ["const", str(k)])


func _on_prop_edited() -> void:
	var it := props.get_edited()
	if it == null or not it.get_metadata(0) is Array:
		return
	var md: Array = it.get_metadata(0)
	var old: Variant = it.get_metadata(1)
	var nv: Variant = parse(it.get_text(1), old)
	if nv == null:
		it.set_text(1, _text(old))
		return
	it.set_metadata(1, nv)
	it.set_text(1, _text(nv))
	apply(md, nv)


## One edited value applied: [kind, key] (node, shader, std, custom, param, const).
func apply(md: Array, v: Variant) -> void:
	match str(md[0]):
		"node":
			if is_instance_valid(target) and target is Node:
				target.set(md[1], v)
		"shader", "std":
			var mat := _own_material()
			if mat is ShaderMaterial:
				(mat as ShaderMaterial).set_shader_parameter(md[1], v)
			elif mat:
				mat.set(md[1], v)
		"custom":
			var dt: Node = target.get_meta("morpheas_draw") if target is Node and target.has_meta("morpheas_draw") else target
			if dt is MultiMeshInstance3D:
				(dt as MultiMeshInstance3D).multimesh.set_instance_custom_data(0, v)
		"param":
			_params[md[1]] = v
			param_edited.emit(str(md[1]), v)
		"const":
			_consts[md[1]] = v
			const_edited.emit(str(md[1]), v)
		"bone_rest":
			if is_instance_valid(target) and target is Skeleton3D:
				bone_edited.emit(target, int(md[1]), v)


## The inspected node's material, made the preview's own (a copy) before it's edited:
## the game's shared materials stay as they are.
func _own_material() -> Material:
	if not is_instance_valid(target) or not target is GeometryInstance3D:
		return null
	var g := target as GeometryInstance3D
	var m := _mat_of(g, maxi(surface, 0))
	if m == null:
		return null
	if m.has_meta("morpheas_copy"):
		return m
	var c := m.duplicate() as Material
	c.set_meta("morpheas_copy", true)
	c.set_meta("morpheas_orig", m)   # (where its values came from: MorpheasShader's write back)
	if view:
		for n in view.root.find_children("*", "GeometryInstance3D", true, false):
			if (n as GeometryInstance3D).material_override == m:
				(n as GeometryInstance3D).material_override = c
	if g.material_override != c:
		g.material_override = c
	return c


## Typed text -> a value of the old one's type (null: it doesn't read as one).
static func parse(s: String, old: Variant) -> Variant:
	s = s.strip_edges()
	match typeof(old):
		TYPE_VECTOR3, TYPE_VECTOR3I:
			var p := s.trim_prefix("Vector3").trim_prefix("(").trim_suffix(")").split(",")
			if p.size() != 3:
				return null
			for x in p:
				if not x.strip_edges().is_valid_float():
					return null
			var v := Vector3(float(p[0]), float(p[1]), float(p[2]))
			return v if typeof(old) == TYPE_VECTOR3 else Vector3i(v)
		TYPE_COLOR:
			var q := s.trim_prefix("Color").trim_prefix("(").trim_suffix(")").split(",")
			if q.size() in [3, 4]:
				for x in q:
					if not x.strip_edges().is_valid_float():
						return null
				return Color(float(q[0]), float(q[1]), float(q[2]), float(q[3]) if q.size() == 4 else 1.0)
			return Color.from_string(s, old) if Color.html_is_valid(s) else null
	return load("res://scripts/core/dev_inspector.gd").parse_value(s, old)


## A value as GDScript source (a constant's new literal).
static func literal(v: Variant) -> String:
	match typeof(v):
		TYPE_FLOAT:
			var t := str(snappedf(v, 0.00001))
			return t if t.contains(".") or t.contains("e") else t + ".0"
		TYPE_INT, TYPE_BOOL:
			return str(v).to_lower() if v is bool else str(v)
		TYPE_STRING:
			return "\"%s\"" % str(v).c_escape()
		TYPE_COLOR:
			var c: Color = v
			return "Color(%s, %s, %s%s)" % [snappedf(c.r, 0.001), snappedf(c.g, 0.001), snappedf(c.b, 0.001), (", %s" % snappedf(c.a, 0.001)) if c.a < 1.0 else ""]
		TYPE_VECTOR2:
			return "Vector2(%s, %s)" % [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001)]
		TYPE_VECTOR3:
			return "Vector3(%s, %s, %s)" % [snappedf(v.x, 0.0001), snappedf(v.y, 0.0001), snappedf(v.z, 0.0001)]
	return var_to_str(v)


## The line (1-based) declaring constant `name` in `src` and that line with its value now `v`;
## [] if it isn't one line with a plain literal.
static func rewrite_const(src: String, name: String, v: Variant) -> Array:
	var re := RegEx.create_from_string("^(\\s*(?:static\\s+)?const\\s+" + name + "\\s*(?::\\s*[A-Za-z_][\\w.]*\\s*)?:?=\\s*)(.+?)(\\s*(?:#.*)?)$")
	var lines := src.split("\n")
	for i in lines.size():
		var m := re.search(lines[i])
		if m:
			var old := m.get_string(2)
			var opens := old.count("(") + old.count("[") + old.count("{") - old.count(")") - old.count("]") - old.count("}")
			if opens != 0:
				return []   # (spans several lines: not a plain literal)
			return [i + 1, m.get_string(1) + literal(v) + m.get_string(3)]
	return []


## The row of bone `name` in the source's `const BONES := [...]` ([name, parent, Vector3(...)])
## with its rest position now `v`: [line, text] or [] (no such row, or not on one line).
static func rewrite_bone(src: String, name: String, v: Vector3) -> Array:
	var lines := src.split("\n")
	var inside := false
	var row := RegEx.create_from_string("^(\\s*\\[\\s*\"" + name + "\"\\s*,\\s*-?\\d+\\s*,\\s*)Vector3\\([^)]*\\)(.*)$")
	for i in lines.size():
		var l: String = lines[i]
		if RegEx.create_from_string("^\\s*(?:static\\s+)?const\\s+BONES\\b").search(l):
			inside = true
		elif inside and l.strip_edges().begins_with("]"):
			return []
		if inside:
			var m := row.search(l)
			if m:
				return [i + 1, m.get_string(1) + literal(v) + m.get_string(2)]
	return []


## The source declares its bones (a BONES const Morpheas edits).
static func has_bones(src: String) -> bool:
	return RegEx.create_from_string("(?m)^\\s*(?:static\\s+)?const\\s+BONES\\b").search(src) != null


## An asset's PARAMS entry `"key": [default, ...]` with its default now `v`: [line, text] or [].
static func rewrite_param(src: String, key: String, v: Variant) -> Array:
	var re := RegEx.create_from_string("^(\\s*\"" + key + "\"\\s*:\\s*\\[\\s*)([^,\\]]+)(.*)$")
	var lines := src.split("\n")
	for i in lines.size():
		var m := re.search(lines[i])
		if m:
			return [i + 1, m.get_string(1) + literal(v) + m.get_string(3)]
	return []
